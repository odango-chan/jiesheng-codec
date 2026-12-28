package baseline

import (
	"fmt"
	"sort"

	"google.golang.org/protobuf/proto"
	"google.golang.org/protobuf/reflect/protoreflect"
	"google.golang.org/protobuf/reflect/protoregistry"
	"google.golang.org/protobuf/types/dynamicpb"
	"google.golang.org/protobuf/encoding/protowire"
)

type fixedHeaderField struct {
	desc      protoreflect.FieldDescriptor
	bitOffset int
	bitWidth  int
	order     uint32
	minValue  *uint64
	maxValue  *uint64
}

type fixedHeaderPlan struct {
	desc   protoreflect.MessageDescriptor
	fields []fixedHeaderField
	octets int
}

func optionUint(md protoreflect.Message, name protoreflect.Name) (uint64, bool) {
	fd := md.Descriptor().Fields().ByName(name)
	if fd == nil || !md.Has(fd) { return 0, false }
	return md.Get(fd).Uint(), true
}

func optionEnum(md protoreflect.Message, name protoreflect.Name) (int32, bool) {
	fd := md.Descriptor().Fields().ByName(name)
	if fd == nil || !md.Has(fd) { return 0, false }
	return int32(md.Get(fd).Enum()), true
}

func decodeNasFieldMetadata(files *protoregistry.Files, fd protoreflect.FieldDescriptor) (protoreflect.Message, bool, error) {
	desc, err := files.FindDescriptorByName("nascodec.v1.NasFieldMetadata")
	if err != nil { return nil, false, err }
	unknown := fd.Options().ProtoReflect().GetUnknown()
	for len(unknown) > 0 {
		number, wireType, n := protowire.ConsumeTag(unknown)
		if n < 0 { return nil, false, protowire.ParseError(n) }
		unknown = unknown[n:]
		if number == 52213 {
			if wireType != protowire.BytesType { return nil, false, fmt.Errorf("nas option has wire type %v", wireType) }
			payload, m := protowire.ConsumeBytes(unknown)
			if m < 0 { return nil, false, protowire.ParseError(m) }
			metadata := dynamicpb.NewMessage(desc.(protoreflect.MessageDescriptor))
			if err := proto.Unmarshal(payload, metadata); err != nil { return nil, false, err }
			return metadata, true, nil
		}
		m := protowire.ConsumeFieldValue(number, wireType, unknown)
		if m < 0 { return nil, false, protowire.ParseError(m) }
		unknown = unknown[m:]
	}
	return nil, false, nil
}

func compileFixedHeaderPlan(files *protoregistry.Files, messageName string) (*fixedHeaderPlan, error) {
	d, err := files.FindDescriptorByName(protoreflect.FullName(messageName))
	if err != nil { return nil, err }
	md := d.(protoreflect.MessageDescriptor)
	type rawField struct {
		desc protoreflect.FieldDescriptor
		order uint32
		role int32
		format int32
		bitOctet, bitMSB, bitWidth uint64
		hasOctet, hasMSB, hasWidth bool
		minOctets, maxOctets uint64
		hasMinOctets, hasMaxOctets bool
		minValue, maxValue *uint64
	}
	var rawFields []rawField
	orders := map[uint32]bool{}
	for i := 0; i < md.Fields().Len(); i++ {
		fd := md.Fields().Get(i)
		meta, ok, err := decodeNasFieldMetadata(files, fd)
		if err != nil { return nil, fmt.Errorf("%s.%s metadata: %w", messageName, fd.Name(), err) }
		if !ok { continue }
		role, _ := optionEnum(meta, "wire_role")
		format, _ := optionEnum(meta, "format")
		orderValue, hasOrder := optionUint(meta, "encoding_order")
		if !hasOrder || orderValue == 0 { return nil, fmt.Errorf("%s.%s has no encoding_order", messageName, fd.Name()) }
		order := uint32(orderValue)
		if orders[order] { return nil, fmt.Errorf("duplicate fixed-header encoding_order %d", order) }
		orders[order] = true
		octet, hasOctet := optionUint(meta, "bit_octet")
		msb, hasMSB := optionUint(meta, "bit_msb")
		width, hasWidth := optionUint(meta, "bit_width")
		minOctets, hasMin := optionUint(meta, "value_min_octets")
		maxOctets, hasMax := optionUint(meta, "value_max_octets")
		field := rawField{desc:fd, order:order, role:role, format:format, bitOctet:octet, bitMSB:msb, bitWidth:width,
			hasOctet:hasOctet, hasMSB:hasMSB, hasWidth:hasWidth, minOctets:minOctets, maxOctets:maxOctets,
			hasMinOctets:hasMin, hasMaxOctets:hasMax}
		if value, ok := optionUint(meta, "value_min"); ok { field.minValue = &value }
		if value, ok := optionUint(meta, "value_max"); ok { field.maxValue = &value }
		rawFields = append(rawFields, field)
	}
	sort.Slice(rawFields, func(i, j int) bool { return rawFields[i].order < rawFields[j].order })
	headerFields := rawFields[:0]
	for _, field := range rawFields {
		if field.role != 1 && field.role != 2 && !(field.role == 3 && field.format == 1) { break }
		headerFields = append(headerFields, field)
	}
	rawFields = headerFields
	if len(rawFields) == 0 { return nil, fmt.Errorf("message %s has no leading fixed-header fields", messageName) }

	plan := &fixedHeaderPlan{desc: md}
	cursor := 0
	for _, raw := range rawFields {
		var start, width int
		if raw.hasOctet && raw.hasWidth {
			msb := uint64(8)
			if raw.hasMSB { msb = raw.bitMSB }
			if raw.bitOctet == 0 || msb == 0 || msb > 8 || raw.bitWidth == 0 || raw.bitWidth > 64 {
				return nil, fmt.Errorf("%s.%s has invalid bit coordinates", messageName, raw.desc.Name())
			}
			start, width = int((raw.bitOctet-1)*8+(8-msb)), int(raw.bitWidth)
		} else if !raw.hasOctet && !raw.hasWidth {
			if !raw.hasMinOctets { return nil, fmt.Errorf("%s.%s has no fixed width", messageName, raw.desc.Name()) }
			max := raw.minOctets
			if raw.hasMaxOctets { max = raw.maxOctets }
			if raw.minOctets == 0 || raw.minOctets != max || raw.minOctets > 8 {
				return nil, fmt.Errorf("%s.%s is not a fixed scalar width", messageName, raw.desc.Name())
			}
			start, width = cursor, int(raw.minOctets*8)
		} else {
			return nil, fmt.Errorf("%s.%s has incomplete bit coordinates", messageName, raw.desc.Name())
		}
		switch raw.desc.Kind() {
		case protoreflect.EnumKind, protoreflect.Uint32Kind, protoreflect.Uint64Kind:
		default: return nil, fmt.Errorf("%s.%s has unsupported fixed-header kind %v", messageName, raw.desc.Name(), raw.desc.Kind())
		}
		end := start + width
		if end < start { return nil, fmt.Errorf("%s.%s bit range overflow", messageName, raw.desc.Name()) }
		if end > cursor { cursor = end }
		plan.fields = append(plan.fields, fixedHeaderField{desc:raw.desc, bitOffset:start, bitWidth:width, order:raw.order, minValue:raw.minValue, maxValue:raw.maxValue})
	}
	plan.octets = (cursor + 7) / 8
	occupied := make([]bool, plan.octets*8)
	for _, field := range plan.fields {
		for bit := field.bitOffset; bit < field.bitOffset+field.bitWidth; bit++ {
			if bit < 0 || bit >= len(occupied) { return nil, fmt.Errorf("%s.%s exceeds header capacity", messageName, field.desc.Name()) }
			if occupied[bit] { return nil, fmt.Errorf("fixed-header bit overlap at bit %d", bit) }
			occupied[bit] = true
		}
	}
	for bit, present := range occupied {
		if !present { return nil, fmt.Errorf("message %s fixed header has unmapped bit %d", messageName, bit) }
	}
	return plan, nil
}

func writeHeaderBits(data []byte, start, width int, value uint64) {
	for i := 0; i < width; i++ {
		absolute := start + i
		mask := byte(1 << uint(7-(absolute%8)))
		if (value>>uint(width-1-i))&1 == 1 { data[absolute/8] |= mask } else { data[absolute/8] &^= mask }
	}
}

func readHeaderBits(data []byte, start, width int) uint64 {
	var value uint64
	for i := 0; i < width; i++ {
		absolute := start + i
		if data[absolute/8]&(1<<uint(7-(absolute%8))) != 0 { value |= 1 << uint(width-1-i) }
	}
	return value
}

func headerFieldValue(msg protoreflect.Message, fd protoreflect.FieldDescriptor) (uint64, error) {
	value := msg.Get(fd)
	switch fd.Kind() {
	case protoreflect.EnumKind: return uint64(value.Enum()), nil
	case protoreflect.Uint32Kind, protoreflect.Uint64Kind: return value.Uint(), nil
	default: return 0, fmt.Errorf("unsupported field kind %v", fd.Kind())
	}
}

func (p *fixedHeaderPlan) Encode(msg protoreflect.Message) ([]byte, error) {
	if msg.Descriptor().FullName() != p.desc.FullName() { return nil, fmt.Errorf("message descriptor does not match fixed-header plan") }
	out := make([]byte, p.octets)
	for _, field := range p.fields {
		value, err := headerFieldValue(msg, field.desc)
		if err != nil { return nil, err }
		if field.bitWidth < 64 && value >= uint64(1)<<uint(field.bitWidth) { return nil, fmt.Errorf("%s value does not fit %d bits", field.desc.Name(), field.bitWidth) }
		if field.minValue != nil && value < *field.minValue || field.maxValue != nil && value > *field.maxValue {
			return nil, fmt.Errorf("%s value outside declared range", field.desc.Name())
		}
		writeHeaderBits(out, field.bitOffset, field.bitWidth, value)
	}
	return out, nil
}

func (p *fixedHeaderPlan) Decode(data []byte) (protoreflect.Message, error) {
	if len(data) != p.octets { return nil, fmt.Errorf("fixed header requires %d octets, got %d", p.octets, len(data)) }
	msg := dynamicpb.NewMessage(p.desc)
	for _, field := range p.fields {
		value := readHeaderBits(data, field.bitOffset, field.bitWidth)
		if field.minValue != nil && value < *field.minValue || field.maxValue != nil && value > *field.maxValue {
			return nil, fmt.Errorf("%s decoded value outside declared range", field.desc.Name())
		}
		switch field.desc.Kind() {
		case protoreflect.EnumKind: msg.Set(field.desc, protoreflect.ValueOfEnum(protoreflect.EnumNumber(value)))
		case protoreflect.Uint32Kind: msg.Set(field.desc, protoreflect.ValueOfUint32(uint32(value)))
		case protoreflect.Uint64Kind: msg.Set(field.desc, protoreflect.ValueOfUint64(value))
		}
	}
	return msg, nil
}
