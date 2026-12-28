package baseline

import (
	"testing"

	"google.golang.org/protobuf/reflect/protoreflect"
	"google.golang.org/protobuf/types/dynamicpb"
)

func authenticationRejectFixedHeaderMessage(t testing.TB, plan *fixedHeaderPlan) protoreflect.Message {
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
	setEnum("message_type", 88)
	return msg
}

func loadAuthenticationRejectFixedHeaderPlan(b testing.TB) *fixedHeaderPlan {
	b.Helper()
	files, err := loadFiles(nasDescriptorBytes(b))
	if err != nil { b.Fatalf("load NAS descriptor: %v", err) }
	plan, err := compileFixedHeaderPlan(files, "ca.protocol.nas.v1.AuthenticationReject")
	if err != nil { b.Fatalf("compile fixed header: %v", err) }
	return plan
}

func TestGenericNasAuthenticationRejectFixedHeader(t *testing.T) {
	plan := loadAuthenticationRejectFixedHeaderPlan(t)
	if plan.octets != 3 { t.Fatalf("fixed header octets = %d, want 3", plan.octets) }
	message := authenticationRejectFixedHeaderMessage(t, plan)
	encoded, err := plan.Encode(message)
	if err != nil { t.Fatal(err) }
	want := []byte{0x7e, 0x00, 0x58}
	if string(encoded) != string(want) { t.Fatalf("encoded header = %x, want %x", encoded, want) }

	decoded, err := plan.Decode(want)
	if err != nil { t.Fatal(err) }
	for name, want := range map[string]uint64{
		"extended_protocol_discriminator": 126,
		"security_header_type": 0,
		"spare_half_octet": 0,
		"message_type": 91,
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

func BenchmarkNasFixedHeaderEncode(b *testing.B) {
	plan := loadAuthenticationRejectFixedHeaderPlan(b)
	message := authenticationRejectFixedHeaderMessage(b, plan)
	b.ReportAllocs()
	b.ResetTimer()
	for i := 0; i < b.N; i++ {
		out, err := plan.Encode(message)
		if err != nil { b.Fatal(err) }
		bytesSink = out
	}
}

func BenchmarkNasFixedHeaderDecode(b *testing.B) {
	plan := loadAuthenticationRejectFixedHeaderPlan(b)
	wire := []byte{0x7e, 0x00, 0x58}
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
