package baseline

import (
	"bytes"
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
	reencoded, err := schema.Encode(decoded.Message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("production re-Encode: %v", err) }
	if !bytes.Equal(reencoded, want) {
		t.Fatalf("production Decode/Encode = %x, want %x", reencoded, want)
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


func buildIdentityRequest(t testing.TB, schema *nascodec.Schema) *dynamicpb.Message {
	t.Helper()
	mt, ok := schema.MessageByFullName("ca.protocol.nas.v1.IdentityRequest")
	if !ok { t.Fatal("IdentityRequest not found in loaded production NAS schema") }
	msg := dynamicpb.NewMessage(mt.Desc)
	setAuthEnum(t, msg, "extended_protocol_discriminator", 126)
	setAuthEnum(t, msg, "security_header_type", 0)
	setAuthEnum(t, msg, "message_type", 91)
	setAuthEnum(t, msg, "identity_type", 1) // SUCI
	for _, name := range []string{"spare_half_octet", "spare_half_octet_2"} {
		fd := mt.Desc.Fields().ByName(protoreflect.Name(name))
		if fd == nil { t.Fatalf("%s missing", name) }
		msg.Set(fd, protoreflect.ValueOfUint32(0))
	}
	return msg
}

func TestProductionNasCodecIdentityRequest(t *testing.T) {
	schema, _ := loadProductionNasSchema(t)
	message := buildIdentityRequest(t, schema)
	want := []byte{0x7e, 0x00, 0x5b, 0x01}
	encoded, err := schema.Encode(message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("production IdentityRequest Encode: %v", err) }
	if !bytes.Equal(encoded, want) { t.Fatalf("IdentityRequest Encode = %x, want %x", encoded, want) }
	decoded, err := schema.Decode(want, nascodec.DecodeOptions{})
	if err != nil { t.Fatalf("production IdentityRequest Decode: %v", err) }
	if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.IdentityRequest" {
		t.Fatalf("decoded message type = %s", decoded.MessageType.Desc.FullName())
	}
	reencoded, err := schema.Encode(decoded.Message, nascodec.EncodeOptions{})
	if err != nil { t.Fatalf("IdentityRequest re-Encode: %v", err) }
	if !bytes.Equal(reencoded, want) { t.Fatalf("IdentityRequest re-Encode = %x, want %x", reencoded, want) }
}

func BenchmarkProductionNasIdentityRequestDecode(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	wire := []byte{0x7e, 0x00, 0x5b, 0x01}
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		decoded, err := schema.Decode(wire, nascodec.DecodeOptions{})
		if err != nil { b.Fatal(err) }
		if decoded.MessageType.Desc.FullName() != "ca.protocol.nas.v1.IdentityRequest" { b.Fatal("unexpected decoded message type") }
	}
}

func BenchmarkProductionNasIdentityRequestEncode(b *testing.B) {
	schema, _ := loadProductionNasSchema(b)
	message := buildIdentityRequest(b, schema)
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		wire, err := schema.Encode(message, nascodec.EncodeOptions{})
		if err != nil { b.Fatal(err) }
		bytesSink = wire
	}
}
