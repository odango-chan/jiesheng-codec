package baseline

import (
	"testing"

	"google.golang.org/protobuf/reflect/protoreflect"
	"google.golang.org/protobuf/types/dynamicpb"
)

func identityRequestFixedVMessage(t testing.TB, plan *fixedHeaderPlan) protoreflect.Message {
	t.Helper()
	msg := dynamicpb.NewMessage(plan.desc)
	setEnum := func(name string, value int32) {
		fd := plan.desc.Fields().ByName(protoreflect.Name(name))
		if fd == nil { t.Fatalf("field %s missing", name) }
		msg.Set(fd, protoreflect.ValueOfEnum(protoreflect.EnumNumber(value)))
	}
	setEnum("extended_protocol_discriminator", 126)
	setEnum("security_header_type", 0)
	spare := plan.desc.Fields().ByName("spare_half_octet")
	if spare == nil { t.Fatal("spare_half_octet field missing") }
	msg.Set(spare, protoreflect.ValueOfUint32(0))
	setEnum("message_type", 91)
	setEnum("identity_type", 1)
	spare2 := plan.desc.Fields().ByName("spare_half_octet_2")
	if spare2 == nil { t.Fatal("spare_half_octet_2 field missing") }
	msg.Set(spare2, protoreflect.ValueOfUint32(0))
	return msg
}

func loadIdentityRequestFixedVPlan(b testing.TB) *fixedHeaderPlan {
	b.Helper()
	files, err := loadFiles(nasDescriptorBytes(b))
	if err != nil { b.Fatalf("load NAS descriptor: %v", err) }
	plan, err := compileFixedHeaderPlan(files, "ca.protocol.nas.v1.IdentityRequest")
	if err != nil { b.Fatalf("compile fixed header: %v", err) }
	return plan
}

func TestGenericNasFixedVMessagePlan(t *testing.T) {
	plan := loadIdentityRequestFixedVPlan(t)
	if plan.octets != 4 { t.Fatalf("fixed V prefix octets = %d, want 4", plan.octets) }
	message := identityRequestFixedVMessage(t, plan)
	encoded, err := plan.Encode(message)
	if err != nil { t.Fatal(err) }
	want := []byte{0x7e, 0x00, 0x5b, 0x01}
	if string(encoded) != string(want) { t.Fatalf("encoded header = %x, want %x", encoded, want) }

	decoded, err := plan.Decode(want)
	if err != nil { t.Fatal(err) }
	for name, want := range map[string]uint64{
		"extended_protocol_discriminator": 126,
		"security_header_type": 0,
		"spare_half_octet": 0,
		"message_type": 91,
		"identity_type": 1,
		"spare_half_octet_2": 0,
	} {
		fd := plan.desc.Fields().ByName(protoreflect.Name(name))
		var got uint64
		if fd.Kind() == protoreflect.EnumKind {
			got = uint64(decoded.Get(fd).Enum())
		} else {
			got = decoded.Get(fd).Uint()
		}
		if got != want { t.Fatalf("%s = %d, want %d", name, got, want) }
	}
	if _, err := plan.Decode(want[:2]); err == nil { t.Fatal("truncated fixed header was accepted") }
}

func BenchmarkNasFixedVMessageEncode(b *testing.B) {
	plan := loadIdentityRequestFixedVPlan(b)
	message := identityRequestFixedVMessage(b, plan)
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		out, err := plan.Encode(message)
		if err != nil { b.Fatal(err) }
		bytesSink = out
	}
}

func BenchmarkNasFixedVMessageDecode(b *testing.B) {
	plan := loadIdentityRequestFixedVPlan(b)
	wire := []byte{0x7e, 0x00, 0x5b, 0x01}
	messageType := plan.desc.Fields().ByName("message_type")
	if messageType == nil { b.Fatal("message_type field missing") }
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		msg, err := plan.Decode(wire)
		if err != nil { b.Fatal(err) }
		bitSink = uint64(msg.Get(messageType).Enum())
	}
}
