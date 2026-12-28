use jiesheng_codec_poc::{load_descriptor_set, NasDispatchPlan};
use prost_reflect::{DynamicMessage, Kind, ReflectMessage, Value};
use std::{env, fs, hint::black_box, time::Instant};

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
    let dispatch = NasDispatchPlan::compile(
        &pool,
        &["ca.protocol.nas.v1.AuthenticationReject", "ca.protocol.nas.v1.AuthenticationFailure", "ca.protocol.nas.v1.AuthenticationRequest"],
        "nascodec.v1.nas",
        "nascodec.v1.nas_message",
    ).expect("compile metadata-driven NAS dispatch");

    let descriptor = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationRequest")
        .expect("AuthenticationRequest descriptor");
    let mut message = DynamicMessage::new(descriptor.clone());
    for (name, value) in [
        ("extended_protocol_discriminator", 126),
        ("security_header_type", 0),
        ("message_type", 86),
    ] {
        let field = descriptor.get_field_by_name(name).expect("header field exists");
        message.set_field(&field, Value::EnumNumber(value));
    }
    let spare = descriptor.get_field_by_name("spare_half_octet").expect("spare field exists");
    message.set_field(&spare, Value::U32(0));
    for name in ["spare_half_octet", "spare_half_octet_2"] {
        let field = descriptor.get_field_by_name(name).expect("second spare half-octet exists");
        message.set_field(&field, Value::U32(0));
    }
    let ng_field = descriptor.get_field_by_name("ng_ksi").expect("NG-KSI field exists");
    let ng_descriptor = match ng_field.kind() {
        Kind::Message(value) => value,
        other => panic!("unexpected NG-KSI kind {other:?}"),
    };
    let mut ng = DynamicMessage::new(ng_descriptor);
    let key_set = ng.descriptor().get_field_by_name("nas_key_set_identifier").expect("NG-KSI subfield exists");
    let tsc = ng.descriptor().get_field_by_name("tsc").expect("TSC subfield exists");
    ng.set_field(&key_set, Value::U32(0));
    ng.set_field(&tsc, Value::Bool(false));
    message.set_field(&ng_field, Value::Message(ng));

    let abba_field = descriptor.get_field_by_name("abba").expect("ABBA field exists");
    let abba_descriptor = match abba_field.kind() {
        Kind::Message(value) => value,
        other => panic!("unexpected ABBA kind {other:?}"),
    };
    let mut abba = DynamicMessage::new(abba_descriptor);
    let abba_value = abba.descriptor().get_field_by_name("value").expect("ABBA value exists");
    abba.set_field(&abba_value, Value::Bytes(vec![0x00, 0x00].into()));
    message.set_field(&abba_field, Value::Message(abba));

    let mut benchmark_case = |name: &str, message: &DynamicMessage, expected: &[u8]| {
        let encoded = dispatch.encode(message).unwrap_or_else(|e| panic!("{name} encode: {e}"));
        assert_eq!(encoded, expected, "{name} exact protocol vector");
        let decoded = dispatch.decode(expected).unwrap_or_else(|e| panic!("{name} decode: {e}"));
        assert_eq!(decoded.descriptor().full_name(), message.descriptor().full_name());
        assert_eq!(dispatch.encode(&decoded).unwrap_or_else(|e| panic!("{name} re-encode: {e}")), expected);

        for _ in 0..20_000 {
            black_box(dispatch.encode(black_box(message)).expect("warm-up encode"));
            black_box(dispatch.decode(black_box(expected)).expect("warm-up decode"));
        }
        let mut encode_samples = Vec::with_capacity(samples);
        let mut decode_samples = Vec::with_capacity(samples);
        let mut checksum = 0u64;
        for _ in 0..samples {
            let start = Instant::now();
            for _ in 0..iterations {
                let out = dispatch.encode(black_box(message)).expect("encode");
                checksum = checksum.wrapping_add(out.len() as u64);
                black_box(out);
            }
            encode_samples.push(start.elapsed().as_nanos() / iterations as u128);

            let start = Instant::now();
            for _ in 0..iterations {
                let out = dispatch.decode(black_box(expected)).expect("decode");
                checksum = checksum.wrapping_add(out.descriptor().full_name().len() as u64);
                black_box(out);
            }
            decode_samples.push(start.elapsed().as_nanos() / iterations as u128);
        }
        println!("nas_dispatch_message: name={} bytes={:02x?} PASS", name, expected);
        println!("nas_dispatch_message_encode: name={} samples={} iterations={} median_ns_op={} checksum={}",
            name, samples, iterations, median(&mut encode_samples), checksum);
        println!("nas_dispatch_message_decode: name={} samples={} iterations={} median_ns_op={} checksum={}",
            name, samples, iterations, median(&mut decode_samples), checksum);
    };

    let request_wire = [0x7e, 0x00, 0x56, 0x00, 0x02, 0x00, 0x00];
    benchmark_case("AuthenticationRequest", &message, &request_wire);

    let reject_desc = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationReject").unwrap();
    let mut reject = DynamicMessage::new(reject_desc.clone());
    for (name, value) in [("extended_protocol_discriminator", 126), ("security_header_type", 0), ("message_type", 88)] {
        let field = reject_desc.get_field_by_name(name).unwrap();
        reject.set_field(&field, Value::EnumNumber(value));
    }
    let reject_spare = reject_desc.get_field_by_name("spare_half_octet").unwrap();
    reject.set_field(&reject_spare, Value::U32(0));
    benchmark_case("AuthenticationReject", &reject, &[0x7e, 0x00, 0x58]);

    let failure_desc = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationFailure").unwrap();
    let mut failure = DynamicMessage::new(failure_desc.clone());
    for (name, value) in [("extended_protocol_discriminator", 126), ("security_header_type", 0), ("message_type", 89)] {
        let field = failure_desc.get_field_by_name(name).unwrap();
        failure.set_field(&field, Value::EnumNumber(value));
    }
    let failure_spare = failure_desc.get_field_by_name("spare_half_octet").unwrap();
    failure.set_field(&failure_spare, Value::U32(0));
    let cause_field = failure_desc.get_field_by_name("five_gmm_cause").unwrap();
    let cause_desc = match cause_field.kind() {
        Kind::Message(value) => value,
        other => panic!("unexpected FiveGmmCause kind {other:?}"),
    };
    let mut cause = DynamicMessage::new(cause_desc);
    let cause_value = cause.descriptor().get_field_by_name("cause_value").unwrap();
    cause.set_field(&cause_value, Value::EnumNumber(20));
    failure.set_field(&cause_field, Value::Message(cause));
    benchmark_case("AuthenticationFailure", &failure, &[0x7e, 0x00, 0x59, 0x14]);
}
}
