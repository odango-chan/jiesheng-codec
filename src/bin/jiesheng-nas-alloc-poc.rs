use jiesheng_codec_poc::{load_descriptor_set, NasDispatchPlan};
use prost_reflect::{DynamicMessage, Kind, ReflectMessage, Value};
use std::{alloc::{GlobalAlloc, Layout, System}, env, fs, hint::black_box, sync::atomic::{AtomicBool, AtomicUsize, Ordering}};

struct CountingAllocator;
static COUNTING: AtomicBool = AtomicBool::new(false);
static ALLOCATIONS: AtomicUsize = AtomicUsize::new(0);
static ALLOCATED_BYTES: AtomicUsize = AtomicUsize::new(0);

unsafe impl GlobalAlloc for CountingAllocator {
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        let ptr = System.alloc(layout);
        if !ptr.is_null() && COUNTING.load(Ordering::Relaxed) {
            ALLOCATIONS.fetch_add(1, Ordering::Relaxed);
            ALLOCATED_BYTES.fetch_add(layout.size(), Ordering::Relaxed);
        }
        ptr
    }
    unsafe fn dealloc(&self, ptr: *mut u8, layout: Layout) { System.dealloc(ptr, layout); }
    unsafe fn realloc(&self, ptr: *mut u8, layout: Layout, new_size: usize) -> *mut u8 {
        let next = System.realloc(ptr, layout, new_size);
        if !next.is_null() && COUNTING.load(Ordering::Relaxed) {
            ALLOCATIONS.fetch_add(1, Ordering::Relaxed);
            ALLOCATED_BYTES.fetch_add(new_size, Ordering::Relaxed);
        }
        next
    }
}
#[global_allocator]
static GLOBAL: CountingAllocator = CountingAllocator;

fn count_allocations<F: FnMut()>(iterations: usize, mut operation: F) -> (f64, f64) {
    ALLOCATIONS.store(0, Ordering::Relaxed);
    ALLOCATED_BYTES.store(0, Ordering::Relaxed);
    COUNTING.store(true, Ordering::SeqCst);
    for _ in 0..iterations { operation(); }
    COUNTING.store(false, Ordering::SeqCst);
    (ALLOCATIONS.load(Ordering::Relaxed) as f64 / iterations as f64,
     ALLOCATED_BYTES.load(Ordering::Relaxed) as f64 / iterations as f64)
}

fn measure_case(dispatch: &NasDispatchPlan, name: &str, message: &DynamicMessage, wire: &[u8], iterations: usize) {
    assert_eq!(dispatch.encode(message).expect("encode"), wire, "exact {name} vector");
    let decoded = dispatch.decode(wire).expect("decode");
    assert_eq!(decoded.descriptor().full_name(), message.descriptor().full_name());
    assert_eq!(dispatch.encode(&decoded).expect("re-encode"), wire);
    for _ in 0..20_000 {
        black_box(dispatch.encode(black_box(message)).expect("warm-up encode"));
        black_box(dispatch.decode(black_box(wire)).expect("warm-up decode"));
    }
    let (ea, eb) = count_allocations(iterations, || {
        black_box(dispatch.encode(black_box(message)).expect("encode"));
    });
    let (da, db) = count_allocations(iterations, || {
        black_box(dispatch.decode(black_box(wire)).expect("decode"));
    });
    println!("nas_dispatch_allocation_message: name={} wire_len={} encode_allocs_op={:.3} encode_bytes_op={:.1} decode_allocs_op={:.3} decode_bytes_op={:.1}",
        name, wire.len(), ea, eb, da, db);
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let path = args.iter().position(|a| a == "--descriptor").and_then(|i| args.get(i + 1))
        .cloned().unwrap_or_else(|| "fixtures/nas_schema.descriptor.pb".to_string());
    let iterations: usize = args.iter().position(|a| a == "--iterations").and_then(|i| args.get(i + 1))
        .and_then(|s| s.parse().ok()).unwrap_or(1_000_000).min(2_000_000);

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
    for (name, value) in [("extended_protocol_discriminator",126),("security_header_type",0),("message_type",86)] {
        let field = descriptor.get_field_by_name(name).expect("header field exists");
        message.set_field(&field, Value::EnumNumber(value));
    }
    for name in ["spare_half_octet", "spare_half_octet_2"] {
        let field = descriptor.get_field_by_name(name).expect("spare field exists");
        message.set_field(&field, Value::U32(0));
    }
    let ng_field = descriptor.get_field_by_name("ng_ksi").expect("NG-KSI field exists");
    let ng_descriptor = match ng_field.kind() { Kind::Message(value)=>value, other=>panic!("unexpected NG-KSI kind {other:?}") };
    let mut ng = DynamicMessage::new(ng_descriptor);
    let key_set = ng.descriptor().get_field_by_name("nas_key_set_identifier").unwrap();
    let tsc = ng.descriptor().get_field_by_name("tsc").unwrap();
    ng.set_field(&key_set, Value::U32(0));
    ng.set_field(&tsc, Value::Bool(false));
    message.set_field(&ng_field, Value::Message(ng));

    let abba_field = descriptor.get_field_by_name("abba").expect("ABBA field exists");
    let abba_descriptor = match abba_field.kind() { Kind::Message(value)=>value, other=>panic!("unexpected ABBA kind {other:?}") };
    let abba_value = abba_descriptor.get_field_by_name("value").expect("ABBA value exists");

    println!("nas_dispatch_allocation: message=AuthenticationRequest iterations={} allocator=System counted_alloc_and_realloc=true",iterations);
    for payload_len in [2usize,16,64,255] {
        let payload = vec![0xa5; payload_len];
        let mut abba = DynamicMessage::new(abba_descriptor.clone());
        abba.set_field(&abba_value, Value::Bytes(payload.clone().into()));
        message.set_field(&abba_field, Value::Message(abba));
        let mut expected = vec![0x7e,0x00,0x56,0x00,payload_len as u8];
        expected.extend_from_slice(&payload);
        assert_eq!(dispatch.encode(&message).expect("encode"),expected);
        let decoded = dispatch.decode(&expected).expect("decode");
        assert_eq!(dispatch.encode(&decoded).expect("re-encode"),expected);

        measure_case(&dispatch, &format!("AuthenticationRequest_ABBA_{payload_len}"), &message, &expected, iterations);
    }

    let reject_desc = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationReject").unwrap();
    let mut reject = DynamicMessage::new(reject_desc.clone());
    for (name, value) in [("extended_protocol_discriminator",126),("security_header_type",0),("message_type",88)] {
        let field = reject_desc.get_field_by_name(name).unwrap();
        reject.set_field(&field, Value::EnumNumber(value));
    }
    let reject_spare = reject_desc.get_field_by_name("spare_half_octet").unwrap();
    reject.set_field(&reject_spare, Value::U32(0));
    measure_case(&dispatch, "AuthenticationReject", &reject, &[0x7e,0x00,0x58], iterations);

    let failure_desc = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationFailure").unwrap();
    let mut failure = DynamicMessage::new(failure_desc.clone());
    for (name, value) in [("extended_protocol_discriminator",126),("security_header_type",0),("message_type",89)] {
        let field = failure_desc.get_field_by_name(name).unwrap();
        failure.set_field(&field, Value::EnumNumber(value));
    }
    let failure_spare = failure_desc.get_field_by_name("spare_half_octet").unwrap();
    failure.set_field(&failure_spare, Value::U32(0));
    let cause_field = failure_desc.get_field_by_name("five_gmm_cause").unwrap();
    let cause_desc = match cause_field.kind() { Kind::Message(value)=>value, other=>panic!("unexpected FiveGmmCause kind {other:?}") };
    let mut cause = DynamicMessage::new(cause_desc);
    let cause_value = cause.descriptor().get_field_by_name("cause_value").unwrap();
    cause.set_field(&cause_value, Value::EnumNumber(20));
    failure.set_field(&cause_field, Value::Message(cause));
    measure_case(&dispatch, "AuthenticationFailure", &failure, &[0x7e,0x00,0x59,0x14], iterations);
}
