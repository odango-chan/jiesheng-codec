use jiesheng_codec_poc::{load_descriptor_set, FixedHeaderPlan};
use prost_reflect::{DynamicMessage, ReflectMessage, Value};
use std::{env, fs, hint::black_box, time::Instant};

fn set_enum(message: &mut DynamicMessage, name: &str, value: i32) {
    let field = message.descriptor().get_field_by_name(name).expect("enum field exists");
    message.set_field(&field, Value::EnumNumber(value));
}

fn set_u32(message: &mut DynamicMessage, name: &str, value: u32) {
    let field = message.descriptor().get_field_by_name(name).expect("uint32 field exists");
    message.set_field(&field, Value::U32(value));
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let path = args.iter().position(|a| a == "--descriptor").and_then(|i| args.get(i + 1))
        .cloned().unwrap_or_else(|| "fixtures/nas_schema.descriptor.pb".to_string());
    let iterations: u64 = args.iter().position(|a| a == "--iterations").and_then(|i| args.get(i + 1))
        .and_then(|s| s.parse().ok()).unwrap_or(200_000);
    let bytes = fs::read(path).expect("read pinned NAS DescriptorSet");
    let pool = load_descriptor_set(&bytes).expect("load real NAS DescriptorSet");
    let plan = FixedHeaderPlan::compile(
        &pool,
        "ca.protocol.nas.v1.AuthenticationRequest",
        "nascodec.v1.nas",
    ).expect("compile generic fixed-header plan");

    let mut message = DynamicMessage::new(plan.message_descriptor().clone());
    set_enum(&mut message, "extended_protocol_discriminator", 126);
    set_enum(&mut message, "security_header_type", 0);
    set_u32(&mut message, "spare_half_octet", 0);
    set_enum(&mut message, "message_type", 86);

    let expected = [0x7e, 0x00, 0x56];
    assert_eq!(plan.octets(), expected.len());
    let encoded = plan.encode(&message).expect("encode generic header");
    assert_eq!(encoded, expected, "field metadata must produce the independently specified header bytes");

    let decoded = plan.decode(&expected).expect("decode generic header");
    let desc = plan.message_descriptor();
    assert_eq!(decoded.get_field(&desc.get_field_by_name("extended_protocol_discriminator").unwrap()).as_ref(), &Value::EnumNumber(126));
    assert_eq!(decoded.get_field(&desc.get_field_by_name("security_header_type").unwrap()).as_ref(), &Value::EnumNumber(0));
    assert_eq!(decoded.get_field(&desc.get_field_by_name("spare_half_octet").unwrap()).as_ref(), &Value::U32(0));
    assert_eq!(decoded.get_field(&desc.get_field_by_name("message_type").unwrap()).as_ref(), &Value::EnumNumber(86));
    assert!(plan.decode(&expected[..2]).is_err(), "truncated header must fail");

    let start = Instant::now();
    let mut checksum = 0u64;
    for _ in 0..iterations {
        let out = plan.encode(black_box(&message)).expect("warm encode");
        checksum = checksum.wrapping_add(out[0] as u64);
        black_box(out);
    }
    let encode_ns = start.elapsed().as_nanos() / iterations as u128;

    let start = Instant::now();
    for _ in 0..iterations {
        let out = plan.decode(black_box(&expected)).expect("warm decode");
        match out.get_field(&desc.get_field_by_name("message_type").unwrap()).as_ref() {
            Value::EnumNumber(value) => checksum = checksum.wrapping_add(*value as u64),
            other => panic!("unexpected message type value: {other:?}"),
        }
        black_box(out);
    }
    let decode_ns = start.elapsed().as_nanos() / iterations as u128;

    println!("nas_fixed_header: message=AuthenticationRequest bytes={:02x?} fields=4 PASS", expected);
    println!("nas_fixed_header_encode: iterations={} medianless_ns_op={} checksum={}", iterations, encode_ns, checksum);
    println!("nas_fixed_header_decode: iterations={} medianless_ns_op={} checksum={}", iterations, decode_ns, checksum);
}
