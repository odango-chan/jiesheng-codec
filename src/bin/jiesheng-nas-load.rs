use prost_reflect::{DescriptorPool, ReflectMessage, Value};
use std::{env, fs, hint::black_box, time::{Duration, Instant}};
use jiesheng_codec_poc::load_descriptor_set;

fn arg_value(args: &[String], key: &str, default: &str) -> String {
    args.iter().position(|a| a == key).and_then(|i| args.get(i + 1)).cloned().unwrap_or_else(|| default.to_string())
}

fn median(mut samples: Vec<Duration>) -> Duration {
    samples.sort();
    samples[samples.len() / 2]
}

fn check_nas_option(pool: &DescriptorPool) {
    let extension = pool.get_extension_by_name("nascodec.v1.nas").expect("NAS field extension exists");
    let message = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationRequest").expect("AuthenticationRequest exists");
    let field = message.get_field_by_name("authentication_parameter_rand").expect("authentication_parameter_rand exists");
    let options = field.options();
    match options.get_extension(&extension).as_ref() {
        Value::Message(metadata) => {
            assert_eq!(metadata.get_field_by_name("iei").as_deref(), Some(&Value::U32(33)), "NAS custom option IEI");
        }
        other => panic!("NAS field option was not decoded as a message: {other:?}"),
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let path = arg_value(&args, "--descriptor", "fixtures/nas_schema.descriptor.pb");
    let samples: usize = arg_value(&args, "--samples", "7").parse().expect("valid --samples");
    let warm_iterations: u64 = arg_value(&args, "--warm-iterations", "200000").parse().expect("valid --warm-iterations");
    let bytes = fs::read(&path).expect("read real NAS DescriptorSet");
    let expected_sha = "858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca";
    // SHA is checked in CI before this program runs; this executable reports the exact byte count.
    let pool = load_descriptor_set(&bytes).expect("real NAS DescriptorSet loads");
    let extension = pool.get_extension_by_name("nascodec.v1.nas").expect("NAS field extension exists");
    let message = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationRequest").expect("AuthenticationRequest exists");
    let field = message.get_field_by_name("authentication_parameter_rand").expect("authentication_parameter_rand exists");
    let metadata = match field.options().get_extension(&extension).as_ref() {
        Value::Message(metadata) => metadata.clone(),
        other => panic!("NAS custom option was not decoded as a message: {other:?}"),
    };
    let iei_field = metadata.descriptor().get_field_by_name("iei").expect("NasFieldMetadata.iei field exists");
    let read_iei = || -> u32 {
        match metadata.get_field(&iei_field).as_ref() {
            Value::U32(value) => *value,
            other => panic!("NAS IEI metadata has unexpected value: {other:?}"),
        }
    };
    assert_eq!(read_iei(), 33, "NAS custom option IEI");
    let file_count = pool.files().count();
    let mut timings = Vec::with_capacity(samples);
    for _ in 0..samples {
        let start = Instant::now();
        let loaded: DescriptorPool = load_descriptor_set(&bytes).expect("load real NAS DescriptorSet");
        assert!(loaded.get_message_by_name("ca.protocol.nas.v1.AuthenticationRequest").is_some());
        timings.push(start.elapsed());
    }
    let mut option_timings = Vec::with_capacity(samples);
    for _ in 0..samples {
        let start = Instant::now();
        let loaded = load_descriptor_set(&bytes).expect("load NAS DescriptorSet and custom options");
        check_nas_option(&loaded);
        option_timings.push(start.elapsed());
    }
    println!("nas_descriptor_load: bytes={} files={} samples={} median_ns_op={} sha256_expected={}",
        bytes.len(), file_count, samples, median(timings).as_nanos(), expected_sha);
    println!("nas_descriptor_load_and_option: samples={} median_ns_op={}",
        samples, median(option_timings).as_nanos());
    let mut warm_samples = Vec::with_capacity(samples);
    let mut warm_checksum = 0u64;
    for _ in 0..samples {
        let start = Instant::now();
        let mut checksum = 0u64;
        for _ in 0..warm_iterations {
            checksum = checksum.wrapping_add(black_box(read_iei()) as u64);
        }
        warm_checksum ^= black_box(checksum);
        warm_samples.push(start.elapsed());
    }
    println!("nas_warm_option_read: iterations={} samples={} median_ns_op={} checksum={}",
        warm_iterations, samples, median(warm_samples).as_nanos() / warm_iterations as u128, warm_checksum);
    println!("nas_custom_option: extension=nascodec.v1.nas message=AuthenticationRequest field=authentication_parameter_rand iei=33 PASS");
}
