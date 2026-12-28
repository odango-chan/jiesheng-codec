package baseline

import (
	"os"
	"testing"

	"google.golang.org/protobuf/proto"
	"google.golang.org/protobuf/encoding/protowire"
	"google.golang.org/protobuf/reflect/protodesc"
	"google.golang.org/protobuf/reflect/protoreflect"
	"google.golang.org/protobuf/reflect/protoregistry"
	"google.golang.org/protobuf/types/descriptorpb"
	"google.golang.org/protobuf/types/dynamicpb"
)

var bitFields = [...]struct{ start, width int }{
	{0, 3}, {3, 5}, {8, 6}, {14, 10}, {24, 12}, {36, 16},
	{52, 24}, {76, 32}, {108, 7}, {115, 9}, {124, 11}, {135, 13},
}

var sampleWire = []byte{0x08, 0x96, 0x01, 0x12, 0x04, 0x01, 0x02, 0x03, 0x04, 0x1A, 0x03, 0x01, 0x02, 0x03}
var bitSink uint64
var bytesSink []byte

func writeBits(data []byte, start, width int, value uint64) bool {
	if start < 0 || width < 0 || width > 64 || start > len(data)*8-width {
		return false
	}
	for bit := 0; bit < width; bit++ {
		absolute := start + bit
		mask := byte(1 << uint(7-(absolute%8)))
		sourceBit := (value >> uint(width-1-bit)) & 1
		if sourceBit == 1 {
			data[absolute/8] |= mask
		} else {
			data[absolute/8] &^= mask
		}
	}
	return true
}

func readBits(data []byte, start, width int) (uint64, bool) {
	if start < 0 || width < 0 || width > 64 || start > len(data)*8-width {
		return 0, false
	}
	var value uint64
	for bit := 0; bit < width; bit++ {
		absolute := start + bit
		if data[absolute/8]&(1<<uint(7-(absolute%8))) != 0 {
			value |= 1 << uint(width-1-bit)
		}
	}
	return value, true
}

func runBitWorkload(iterations uint64) uint64 {
	var checksum uint64
	for round := uint64(0); round < iterations; round++ {
		var frame [24]byte
		for index, field := range bitFields {
			raw := rotateLeft(round*0x9E3779B97F4A7C15, uint(index*7)%64) ^
				uint64(index)*0xD6E8FEB86659FD93
			mask := uint64(1<<uint(field.width)) - 1
			value := raw & mask
			if !writeBits(frame[:], field.start, field.width, value) {
				panic("bit write out of bounds")
			}
		}
		for index, field := range bitFields {
			value, ok := readBits(frame[:], field.start, field.width)
			if !ok {
				panic("bit read out of bounds")
			}
			checksum = rotateLeft(checksum, 5) ^ value ^ uint64(index)
		}
	}
	return checksum
}

func rotateLeft(v uint64, n uint) uint64 {
	if n == 0 {
		return v
	}
	return (v << n) | (v >> (64 - n))
}

func descriptorBytes(b testing.TB) []byte {
	b.Helper()
	path := os.Getenv("JIESHENG_DESCRIPTOR")
	if path == "" {
		path = "../../fixtures/demo.descriptor.pb"
	}
	data, err := os.ReadFile(path)
	if err != nil {
		b.Fatalf("read descriptor set %q (run protoc first): %v", path, err)
	}
	return data
}

func loadFiles(data []byte) (*protoregistry.Files, error) {
	var set descriptorpb.FileDescriptorSet
	if err := proto.Unmarshal(data, &set); err != nil {
		return nil, err
	}
	files, err := protodesc.NewFiles(&set)
	if err != nil {
		return nil, err
	}
	return files, nil
}

func sampleDescriptor(b testing.TB, data []byte) protoreflect.MessageDescriptor {
	b.Helper()
	files, err := loadFiles(data)
	if err != nil {
		b.Fatal(err)
	}
	desc, err := files.FindDescriptorByName("jiesheng.poc.Sample")
	if err != nil {
		b.Fatal(err)
	}
	return desc.(protoreflect.MessageDescriptor)
}

func BenchmarkBitWriteRead(b *testing.B) {
	b.ReportAllocs()
	b.ResetTimer()
	bitSink = runBitWorkload(uint64(b.N))
}

func BenchmarkDescriptorLoad(b *testing.B) {
	data := descriptorBytes(b)
	b.ReportAllocs()
	b.ResetTimer()
	var checksum uint64
	for i := 0; i < b.N; i++ {
		files, err := loadFiles(data)
		if err != nil {
			b.Fatal(err)
		}
		if files == nil { b.Fatal("descriptor pool is nil") }
		checksum ^= uint64(i + 1)
	}
	bitSink = checksum
}

func BenchmarkDynamicProtobufDecodeEncode(b *testing.B) {
	data := descriptorBytes(b)
	desc := sampleDescriptor(b, data)
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		message := dynamicpb.NewMessage(desc)
		if err := proto.Unmarshal(sampleWire, message); err != nil {
			b.Fatal(err)
		}
		encoded, err := proto.Marshal(message)
		if err != nil {
			b.Fatal(err)
		}
		bytesSink = encoded
	}
}

func TestBitFieldRoundTrip(t *testing.T) {
	var frame [24]byte
	for index, field := range bitFields {
		mask := uint64(1<<uint(field.width)) - 1
		value := (uint64(0x123456789ABCDEF0) ^ uint64(index)*0xD6E8FEB86659FD93) & mask
		if !writeBits(frame[:], field.start, field.width, value) {
			t.Fatalf("field %d: write out of bounds", index)
		}
		got, ok := readBits(frame[:], field.start, field.width)
		if !ok || got != value {
			t.Fatalf("field %d: got %x want %x", index, got, value)
		}
	}
}
func TestDynamicProtobufRoundTrip(t *testing.T) {
    data := descriptorBytes(t)
    desc := sampleDescriptor(t, data)
    idField := desc.Fields().ByName("id")
    if idField == nil || len(idField.Options().ProtoReflect().GetUnknown()) == 0 {
        t.Fatal("custom FieldOptions extension bytes were not retained")
    }
    message := dynamicpb.NewMessage(desc)
    if err := proto.Unmarshal(sampleWire, message); err != nil {
        t.Fatal(err)
    }
    encoded, err := proto.Marshal(message)
    if err != nil {
        t.Fatal(err)
    }
    roundTrip := dynamicpb.NewMessage(desc)
    if err := proto.Unmarshal(encoded, roundTrip); err != nil {
        t.Fatal(err)
    }
    if !proto.Equal(message, roundTrip) {
        t.Fatalf("semantic round trip changed message: got %v want %v", roundTrip, message)
    }
}

func TestBitWorkloadChecksumMatchesRust(t *testing.T) {
    const want uint64 = 0x456fb17a54ed4a32
    if got := runBitWorkload(200000); got != want {
        t.Fatalf("workload checksum got %016x want %016x", got, want)
    }
}

func nasDescriptorBytes(b testing.TB) []byte {
    b.Helper()
    path := os.Getenv("JIESHENG_NAS_DESCRIPTOR")
    if path == "" {
        b.Skip("JIESHENG_NAS_DESCRIPTOR is not set")
    }
    data, err := os.ReadFile(path)
    if err != nil { b.Fatalf("read NAS DescriptorSet %q: %v", path, err) }
    return data
}

func validateNasDescriptor(t testing.TB, data []byte) {
    t.Helper()
    files, err := loadFiles(data)
    if err != nil { t.Fatalf("load NAS DescriptorSet: %v", err) }
    extDesc, err := files.FindDescriptorByName("nascodec.v1.nas")
    if err != nil { t.Fatalf("find nas field option extension: %v", err) }
    if _, ok := extDesc.(protoreflect.ExtensionDescriptor); !ok {
        t.Fatal("nascodec.v1.nas is not an extension descriptor")
    }
    messageDesc, err := files.FindDescriptorByName("ca.protocol.nas.v1.AuthenticationRequest")
    if err != nil { t.Fatalf("find AuthenticationRequest: %v", err) }
    field := messageDesc.(protoreflect.MessageDescriptor).Fields().ByName("authentication_parameter_rand")
    if field == nil { t.Fatal("AuthenticationRequest.authentication_parameter_rand missing") }
    if len(field.Options().ProtoReflect().GetUnknown()) == 0 {
        t.Fatal("NAS custom field option bytes were not retained")
    }
}


func resolveNasOptionReader(t testing.TB, files *protoregistry.Files) func() uint64 {
    t.Helper()
    messageDesc, err := files.FindDescriptorByName("ca.protocol.nas.v1.AuthenticationRequest")
    if err != nil { t.Fatalf("find AuthenticationRequest: %v", err) }
    field := messageDesc.(protoreflect.MessageDescriptor).Fields().ByName("authentication_parameter_rand")
    if field == nil { t.Fatal("AuthenticationRequest.authentication_parameter_rand missing") }
    metadataDesc, err := files.FindDescriptorByName("nascodec.v1.NasFieldMetadata")
    if err != nil { t.Fatalf("find NasFieldMetadata: %v", err) }
    metadata := dynamicpb.NewMessage(metadataDesc.(protoreflect.MessageDescriptor))

    raw := field.Options().ProtoReflect().GetUnknown()
    found := false
    for len(raw) > 0 {
        number, wireType, n := protowire.ConsumeTag(raw)
        if n < 0 { t.Fatalf("parse FieldOptions tag: %v", protowire.ParseError(n)) }
        raw = raw[n:]
        if number == 52213 {
            if wireType != protowire.BytesType { t.Fatalf("nas extension wire type = %v, want bytes", wireType) }
            payload, m := protowire.ConsumeBytes(raw)
            if m < 0 { t.Fatalf("parse nas extension payload: %v", protowire.ParseError(m)) }
            if err := proto.Unmarshal(payload, metadata); err != nil { t.Fatalf("decode NasFieldMetadata: %v", err) }
            found = true
            break
        }
        m := protowire.ConsumeFieldValue(number, wireType, raw)
        if m < 0 { t.Fatalf("skip unknown FieldOptions field: %v", protowire.ParseError(m)) }
        raw = raw[m:]
    }
    if !found { t.Fatal("nas extension 52213 not present in AuthenticationRequest field options") }
    ieiField := metadataDesc.(protoreflect.MessageDescriptor).Fields().ByName("iei")
    if ieiField == nil { t.Fatal("NasFieldMetadata.iei missing") }
    if !metadata.Has(ieiField) { t.Fatal("NasFieldMetadata.iei is absent") }
    return func() uint64 { return metadata.Get(ieiField).Uint() }
}

func assertNasFieldOption(t testing.TB, files *protoregistry.Files) {
    t.Helper()
    readIEI := resolveNasOptionReader(t, files)
    if got := readIEI(); got != 33 { t.Fatalf("NAS IEI = %d, want 33", got) }
}

func TestRealNasDescriptorLoadsAndReadsOptions(t *testing.T) {
    data := nasDescriptorBytes(t)
    validateNasDescriptor(t, data)
    files, err := loadFiles(data)
    if err != nil { t.Fatal(err) }
    assertNasFieldOption(t, files)
}

func BenchmarkNasDescriptorLoad(b *testing.B) {
    data := nasDescriptorBytes(b)
    b.ReportAllocs()
    b.ResetTimer()
    for i := 0; i < b.N; i++ {
        files, err := loadFiles(data)
        if err != nil { b.Fatal(err) }
        if _, err := files.FindDescriptorByName("ca.protocol.nas.v1.AuthenticationRequest"); err != nil {
            b.Fatal(err)
        }
    }
}
 
func BenchmarkNasDescriptorLoadAndDecodeOption(b *testing.B) {
    data := nasDescriptorBytes(b)
    b.ReportAllocs()
    b.ResetTimer()
    for i := 0; i < b.N; i++ {
        files, err := loadFiles(data)
        if err != nil { b.Fatal(err) }
        assertNasFieldOption(b, files)
    }
}

func BenchmarkNasWarmOptionRead(b *testing.B) {
    data := nasDescriptorBytes(b)
    files, err := loadFiles(data)
    if err != nil { b.Fatal(err) }
    readIEI := resolveNasOptionReader(b, files)
    b.ReportAllocs()
    b.ResetTimer()
    var checksum uint64
    for i := 0; i < b.N; i++ {
        checksum += readIEI()
    }
    bitSink = checksum
}
