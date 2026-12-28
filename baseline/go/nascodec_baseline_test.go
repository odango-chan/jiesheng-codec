package baseline

import (
	"bytes"
	"fmt"
	"testing"

	nascodec "github.com/odango-chan/nas-codec"
	"google.golang.org/protobuf/reflect/protoreflect"
	"google.golang.org/protobuf/types/dynamicpb"
)

const authRequestVectorHex = "7e005600020000"

func loadProductionNasSchema(b testing.TB) (*nascodec.Schema, []byte) {
	b.Helper()
	data := nasDescriptorBytes(b)
	schema, err := nascodec.Load(data)
	if err != nil {
		b.Fatalf("production nas-codec Load: %v", err)
	}
	return schema, data
}

func setAuthEnum(t testing.TB, msg *dynamicpb.Message, name string, value int32) {
	t.Helper()
	fd := msg.Descriptor().Fields().ByName(protoreflect.Name(name))
	if fd == nil {
		t.Fatalf("field %s missing", name)
	}
	msg.Set(fd, protoreflect.ValueOfEnum(protoreflect.EnumNumber(value)))
}

func buildAuthenticationRequest(t testing.TB, schema *nascodec.Schema) *dynamicpb.Message {
	t.Helper()
	mt, ok := schema.MessageByFullName("ca.protocol.nas.v1.AuthenticationRequest")
	if !ok {
		t.Fatal("AuthenticationRequest not found in loaded production NAS schema")
	}
	msg := dynamicpb.NewMessage(mt.Desc)
	setAuthEnum(t, msg, "extended_protocol_discriminator", 126)
	setAuthEnum(t, msg, "security_header_type", 0)
	setAuthEnum(t, msg, "message_type", 86)

	spare := mt.Desc.Fields().ByName("spare_half_octet")
	if spare == nil { t.Fatal("spare_half_octet missing") }
	msg.Set(spare, protoreflect.ValueOfUint32(0))

	ngField := mt.Desc.Fields().ByName("ng_ksi")
	if ngField == nil { t.Fatal("ng_ksi missing") }
	ng := dynamicpb.NewMessage(ngField.Message())
	keySet := ng.Descriptor().Fields().ByName("nas_key_set_identifier")
	tsc := ng.Descriptor().Fields().ByName("tsc")
	if keySet == nil || tsc == nil { t.Fatal("NAS key set identifier subfields missing") }
	ng.Set(keySet, protoreflect.ValueOfUint32(0))
	ng.Set(tsc, protoreflect.ValueOfBool(false))
	msg.Set(ngField, protoreflect.ValueOfMessage(ng))

	spare2 := mt.Desc.Fields().ByName("spare_half_octet_2")
	if spare2 == nil { t.Fatal("spare_half_octet_2 missing") }
	msg.Set(spare2, protoreflect.ValueOfUint32(0))

	abbaField := mt.Desc.Fields().ByName("abba")
	if abbaField == nil { t.Fatal("abba missing") }
	abba := dynamicpb.NewMessage(abbaField.Message())
	abbaValue := abba.Descriptor().Fields().ByName("value")
	if abbaValue == nil { t.Fatal("ABBA value missing") }
	abba.Set(abbaValue, protoreflect.ValueOfBytes([]byte{0x00, 0x00}))
	msg.Set(abbaField, protoreflect.ValueOfMessage(abba))
	return msg
}

func TestProductionNasCodecAuthenticationRequest(t *testing.T) {
	schema, _ := loadProductionNasSchema(t)
	message := buildAuthenticationRequest(t, schema)
	want := []byte{0x7e, 0x00, 0x56, 0x00, 0x02, 0x00, 0x00}

	encoded, err := schema.Encode(message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("production Encode: %v", err) }
	if !bytes.Equal(encoded, want) {
		t.Fatalf("production Encode = %x, want protocol-derived vector %x", encoded, want)
	}

	decoded, err := schema.Decode(want, nascodec.DecodeOptions{})
	if err != nil { t.Fatalf("production Decode: %v", err) }
	if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.AuthenticationRequest" {
		t.Fatalf("decoded message type = %s", decoded.MessageType.Desc.FullName())
	}

	decodedMessage := decoded.Message.ProtoReflect()
	ngField := decoded.MessageType.Desc.Fields().ByName("ng_ksi")
	if ngField == nil { t.Fatal("decoded ng_ksi field missing") }
	ng := decodedMessage.Get(ngField).Message()
	keySet := ng.Descriptor().Fields().ByName("nas_key_set_identifier")
	tsc := ng.Descriptor().Fields().ByName("tsc")
	if keySet == nil || tsc == nil { t.Fatal("decoded NG-KSI subfields missing") }
	if got := ng.Get(keySet).Uint(); got != 0 { t.Fatalf("decoded NG-KSI = %d, want 0", got) }
	if got := ng.Get(tsc).Bool(); got { t.Fatal("decoded TSC = true, want false") }

	spare2 := decoded.MessageType.Desc.Fields().ByName("spare_half_octet_2")
	if spare2 == nil { t.Fatal("decoded spare_half_octet_2 field missing") }
	if got := decodedMessage.Get(spare2).Uint(); got != 0 { t.Fatalf("decoded spare half-octet = %d, want 0", got) }

	abbaField := decoded.MessageType.Desc.Fields().ByName("abba")
	if abbaField == nil { t.Fatal("decoded ABBA field missing") }
	abba := decodedMessage.Get(abbaField).Message()
	abbaValue := abba.Descriptor().Fields().ByName("value")
	if abbaValue == nil { t.Fatal("decoded ABBA value field missing") }
	if got := abba.Get(abbaValue).Bytes(); !bytes.Equal(got, []byte{0x00, 0x00}) {
		t.Fatalf("decoded ABBA value = %x, want 0000", got)
	}

	reencoded, err := schema.Encode(decoded.Message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("production re-Encode: %v", err) }
	if !bytes.Equal(reencoded, want) {
		t.Fatalf("production Decode/Encode = %x, want %x", reencoded, want)
	}
}

func TestProductionNasCodecAuthenticationRequestRejectsMalformedLength(t *testing.T) {
	schema, _ := loadProductionNasSchema(t)
	cases := []struct {
		name string
		wire []byte
	}{
		{name: "truncated length", wire: []byte{0x7e, 0x00, 0x56, 0x00}},
		{name: "zero length", wire: []byte{0x7e, 0x00, 0x56, 0x00, 0x00}},
		{name: "undersized length", wire: []byte{0x7e, 0x00, 0x56, 0x00, 0x01, 0xff}},
		{name: "declared length exceeds remaining bytes", wire: []byte{0x7e, 0x00, 0x56, 0x00, 0x02, 0xff}},
		{name: "trailing octet", wire: []byte{0x7e, 0x00, 0x56, 0x00, 0x02, 0x00, 0x00, 0x00}},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if _, err := schema.Decode(tc.wire, nascodec.DecodeOptions{}); err == nil {
				t.Fatalf("Decode(%x) unexpectedly succeeded", tc.wire)
			}
		})
	}
}

func BenchmarkProductionNasSchemaLoad(b *testing.B) {
	data := nasDescriptorBytes(b)
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		schema, err := nascodec.Load(data)
		if err != nil { b.Fatal(err) }
		if schema == nil { b.Fatal("loaded schema is nil") }
	}
}

func BenchmarkProductionNasAuthenticationRequestDecode(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	wire := []byte{0x7e, 0x00, 0x56, 0x00, 0x02, 0x00, 0x00}
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		decoded, err := schema.Decode(wire, nascodec.DecodeOptions{})
		if err != nil { b.Fatal(err) }
		if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.AuthenticationRequest" {
			b.Fatal("unexpected decoded message type")
		}
	}
}

func BenchmarkProductionNasAuthenticationRequestEncode(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	message := buildAuthenticationRequest(b, schema)
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		wire, err := schema.Encode(message, nascodec.EncodeOptions{})
		if err != nil { b.Fatal(err) }
		bytesSink = wire
	}
}


func buildAuthenticationReject(t testing.TB, schema *nascodec.Schema) *dynamicpb.Message {
	t.Helper()
	mt, ok := schema.MessageByFullName("ca.protocol.nas.v1.AuthenticationReject")
	if !ok { t.Fatal("AuthenticationReject not found in loaded production NAS schema") }
	msg := dynamicpb.NewMessage(mt.Desc)
	setAuthEnum(t, msg, "extended_protocol_discriminator", 126)
	setAuthEnum(t, msg, "security_header_type", 0)
	setAuthEnum(t, msg, "message_type", 88)
	spare := mt.Desc.Fields().ByName("spare_half_octet")
	if spare == nil { t.Fatal("spare_half_octet missing") }
	msg.Set(spare, protoreflect.ValueOfUint32(0))
	return msg
}

func TestProductionNasCodecAuthenticationReject(t *testing.T) {
	schema, _ := loadProductionNasSchema(t)
	message := buildAuthenticationReject(t, schema)
	want := []byte{0x7e, 0x00, 0x58}
	encoded, err := schema.Encode(message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("production AuthenticationReject Encode: %v", err) }
	if !bytes.Equal(encoded, want) { t.Fatalf("AuthenticationReject Encode = %x, want %x", encoded, want) }
	decoded, err := schema.Decode(want, nascodec.DecodeOptions{})
	if err != nil { t.Fatalf("production AuthenticationReject Decode: %v", err) }
	if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.AuthenticationReject" {
		t.Fatalf("decoded message type = %s", decoded.MessageType.Desc.FullName())
	}
	reencoded, err := schema.Encode(decoded.Message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("AuthenticationReject re-Encode: %v", err) }
	if !bytes.Equal(reencoded, want) { t.Fatalf("AuthenticationReject re-Encode = %x, want %x", reencoded, want) }
}

func BenchmarkProductionNasAuthenticationRejectDecode(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	wire := []byte{0x7e, 0x00, 0x58}
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		decoded, err := schema.Decode(wire, nascodec.DecodeOptions{})
		if err != nil { b.Fatal(err) }
		if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.AuthenticationReject" { b.Fatal("unexpected decoded message type") }
	}
}

func BenchmarkProductionNasAuthenticationRejectEncode(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	message := buildAuthenticationReject(b, schema)
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		wire, err := schema.Encode(message, nascodec.EncodeOptions{})
		if err != nil { b.Fatal(err) }
		bytesSink = wire
	}
}


func buildAuthenticationFailure(t testing.TB, schema *nascodec.Schema) *dynamicpb.Message {
	t.Helper()
	mt, ok := schema.MessageByFullName("ca.protocol.nas.v1.AuthenticationFailure")
	if !ok { t.Fatal("AuthenticationFailure not found in loaded production NAS schema") }
	msg := dynamicpb.NewMessage(mt.Desc)
	setAuthEnum(t, msg, "extended_protocol_discriminator", 126)
	setAuthEnum(t, msg, "security_header_type", 0)
	setAuthEnum(t, msg, "message_type", 89)
	spare := mt.Desc.Fields().ByName("spare_half_octet")
	if spare == nil { t.Fatal("spare_half_octet missing") }
	msg.Set(spare, protoreflect.ValueOfUint32(0))
	causeField := mt.Desc.Fields().ByName("five_gmm_cause")
	if causeField == nil { t.Fatal("five_gmm_cause missing") }
	cause := dynamicpb.NewMessage(causeField.Message())
	causeValue := cause.Descriptor().Fields().ByName("cause_value")
	if causeValue == nil { t.Fatal("cause_value missing") }
	cause.Set(causeValue, protoreflect.ValueOfEnum(protoreflect.EnumNumber(20)))
	msg.Set(causeField, protoreflect.ValueOfMessage(cause))
	return msg
}

func TestProductionNasCodecAuthenticationFailure(t *testing.T) {
	schema, _ := loadProductionNasSchema(t)
	message := buildAuthenticationFailure(t, schema)
	want := []byte{0x7e, 0x00, 0x59, 0x14}
	encoded, err := schema.Encode(message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("AuthenticationFailure Encode: %v", err) }
	if !bytes.Equal(encoded, want) { t.Fatalf("AuthenticationFailure Encode = %x, want %x", encoded, want) }
	decoded, err := schema.Decode(want, nascodec.DecodeOptions{})
	if err != nil { t.Fatalf("AuthenticationFailure Decode: %v", err) }
	if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.AuthenticationFailure" {
		t.Fatalf("decoded message type = %s", decoded.MessageType.Desc.FullName())
	}
	causeField := decoded.MessageType.Desc.Fields().ByName("five_gmm_cause")
	cause := decoded.Message.ProtoReflect().Mutable(causeField).Message()
	causeValue := cause.Descriptor().Fields().ByName("cause_value")
	if got := cause.Get(causeValue).Enum(); got != 20 { t.Fatalf("decoded cause = %d, want 20", got) }
	reencoded, err := schema.Encode(decoded.Message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("AuthenticationFailure re-Encode: %v", err) }
	if !bytes.Equal(reencoded, want) { t.Fatalf("AuthenticationFailure re-Encode = %x, want %x", reencoded, want) }
}

func BenchmarkProductionNasAuthenticationFailureDecode(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	wire := []byte{0x7e, 0x00, 0x59, 0x14}
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		decoded, err := schema.Decode(wire, nascodec.DecodeOptions{})
		if err != nil { b.Fatal(err) }
		if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.AuthenticationFailure" { b.Fatal("unexpected decoded message type") }
	}
}

func BenchmarkProductionNasAuthenticationFailureEncode(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	message := buildAuthenticationFailure(b, schema)
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		wire, err := schema.Encode(message, nascodec.EncodeOptions{})
		if err != nil { b.Fatal(err) }
		bytesSink = wire
	}
}


func setAuthenticationRequestABBA(t testing.TB, schema *nascodec.Schema, payload []byte) *dynamicpb.Message {
	t.Helper()
	message := buildAuthenticationRequest(t, schema)
	abbaField := message.Descriptor().Fields().ByName("abba")
	abba := message.Mutable(abbaField).Message()
	valueField := abba.Descriptor().Fields().ByName("value")
	abba.Set(valueField, protoreflect.ValueOfBytes(payload))
	return message
}

func BenchmarkProductionNasAuthenticationRequestDecodePayloadSizes(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	for _, size := range []int{2, 16, 64, 255} {
		b.Run(fmt.Sprintf("ABBA_%d", size), func(b *testing.B) {
			payload := bytes.Repeat([]byte{0xa5}, size)
			message := setAuthenticationRequestABBA(b, schema, payload)
			wire, err := schema.Encode(message, nascodec.EncodeOptions{})
			if err != nil { b.Fatal(err) }
			b.ReportAllocs()
			b.SetBytes(int64(len(wire)))
			b.ResetTimer()
			for i := 0; i < b.N; i++ {
				decoded, err := schema.Decode(wire, nascodec.DecodeOptions{})
				if err != nil { b.Fatal(err) }
				if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.AuthenticationRequest" {
					b.Fatal("unexpected decoded message type")
				}
			}
		})
	}
}

func BenchmarkProductionNasAuthenticationRequestEncodePayloadSizes(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	for _, size := range []int{2, 16, 64, 255} {
		b.Run(fmt.Sprintf("ABBA_%d", size), func(b *testing.B) {
			message := setAuthenticationRequestABBA(b, schema, bytes.Repeat([]byte{0xa5}, size))
			b.ReportAllocs()
			b.SetBytes(int64(size + 5))
			b.ResetTimer()
			for i := 0; i < b.N; i++ {
				wire, err := schema.Encode(message, nascodec.EncodeOptions{})
				if err != nil { b.Fatal(err) }
				bytesSink = wire
			}
		})
	}
}
