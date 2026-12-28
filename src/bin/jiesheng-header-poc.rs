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

fn median(values: &mut [u128]) -> u128 {
    values.sort_unstable();
    values[values.len() / 2]
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let path = args.iter().position(|a| a == "--descriptor").and_then(|i| args.get(i + 1))
        .cloned().unwrap_or_else(|| "fixtures/nas_schema.descriptor.pb".to_string());
    let iterations: u64 = args.iter().position(|a| a == "--iterations").and_then(|i| args.get(i + 1))
        .and_then(|s| s.parse().ok()).unwrap_or(1_000_000);
    let samples: usize = args.iter().position(|a| a == "--samples").and_then(|i| args.get(i + 1))
        .and_then(|s| s.parse().ok()).unwrap_or(7);

    let bytes = fs::read(path).expect("read pinned NAS DescriptorSet");
    let pool = load_descriptor_set(&bytes).expect("load real NAS DescriptorSet");
    let plan = FixedHeaderPlan::compile(
        &pool,
        "ca.protocol.nas.v1.IdentityRequest",
        "nascodec.v1.nas",
    ).expect("compile generic fixed-header plan");

    let mut message = DynamicMessage::new(plan.message_descriptor().clone());
    set_enum(&mut message, "extended_protocol_discriminator", 126);
    set_enum(&mut message, "security_header_type", 0);
    set_u32(&mut message, "spare_half_octet", 0);
    set_enum(&mut message, "message_type", 91);
    set_enum(&mut message, "identity_type", 1);
    set_u32(&mut message, "spare_half_octet_2", 0);

    let expected = [0x7e, 0x00, 0x5b, 0x01];
    assert_eq!(plan.octets(), expected.len());
    let encoded = plan.encode(&message).expect("encode generic header");
    assert_eq!(encoded, expected, "metadata-driven header must match independent bytes");

    let decoded = plan.decode(&expected).expect("decode generic header");
    let desc = plan.message_descriptor();
    let epd_field = desc.get_field_by_name("extended_protocol_discriminator").unwrap();
    let security_field = desc.get_field_by_name("security_header_type").unwrap();
    let spare_field = desc.get_field_by_name("spare_half_octet").unwrap();
    let message_type_field = desc.get_field_by_name("message_type").unwrap();
    let identity_type_field = desc.get_field_by_name("identity_type").unwrap();
    let spare2_field = desc.get_field_by_name("spare_half_octet_2").unwrap();
    assert_eq!(decoded.get_field(&epd_field).as_ref(), &Value::EnumNumber(126));
    assert_eq!(decoded.get_field(&security_field).as_ref(), &Value::EnumNumber(0));
    assert_eq!(decoded.get_field(&spare_field).as_ref(), &Value::U32(0));
    assert_eq!(decoded.get_field(&message_type_field).as_ref(), &Value::EnumNumber(91));
    assert_eq!(decoded.get_field(&identity_type_field).as_ref(), &Value::EnumNumber(1));
    assert_eq!(decoded.get_field(&spare2_field).as_ref(), &Value::U32(0));
    assert!(plan.decode(&expected[..2]).is_err(), "truncated header must fail");

    // Warm up before collecting seven independent samples. Descriptor loading,
    // plan compilation, and field-name resolution are outside the timed region.
    for _ in 0..20_000 {
        black_box(plan.encode(black_box(&message)).expect("warm-up encode"));
        black_box(plan.decode(black_box(&expected)).expect("warm-up decode"));
    }

    let mut encode_samples = Vec::with_capacity(samples);
    let mut decode_samples = Vec::with_capacity(samples);
    let mut checksum = 0u64;
    for _ in 0..samples {
        let start = Instant::now();
        for _ in 0..iterations {
            let out = plan.encode(black_box(&message)).expect("warm encode");
            checksum = checksum.wrapping_add(out[0] as u64);
            black_box(out);
        }
        encode_samples.push(start.elapsed().as_nanos() / iterations as u128);

        let start = Instant::now();
        for _ in 0..iterations {
            let out = plan.decode(black_box(&expected)).expect("warm decode");
            match out.get_field(&message_type_field).as_ref() {
                Value::EnumNumber(value) => checksum = checksum.wrapping_add(*value as u64),
                other => panic!("unexpected message type value: {other:?}"),
            }
            black_box(out);
        }
        decode_samples.push(start.elapsed().as_nanos() / iterations as u128);
    }

    println!("nas_fixed_header: message=IdentityRequest fixed-V bytes={:02x?} fields=6 PASS", expected);
    println!("nas_fixed_header_encode: samples={} iterations={} median_ns_op={} checksum={}",
        samples, iterations, median(&mut encode_samples), checksum);
    println!("nas_fixed_header_decode: samples={} iterations={} median_ns_op={} checksum={}",
        samples, iterations, median(&mut decode_samples), checksum);
}
