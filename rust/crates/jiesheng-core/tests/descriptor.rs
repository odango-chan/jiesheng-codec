//! Reader D structural checks against protoc 37.1 output from pinned sources.
//!
//! Complete read diagnostics stay inline on the allocation-free failure path.
#![allow(clippy::result_large_err)]
// Nested option inspection is written as direct matches on the decoded shape.
#![allow(clippy::collapsible_if)]
use jiesheng_core::BitOffset;
use jiesheng_core::budget::{Dimension, Limits};
use jiesheng_core::contract::{ContractGeneration, SourceContract, TypeRef};
use jiesheng_core::delegate::{
    DelegateBinding, DelegateBindings, DelegateHost, DelegateLimits, DelegateOutcome,
    DelegateReply, DelegateRequest, DelegateRetention, DelegateTransaction, DelegateUsage,
    DelegateValueType,
};
use jiesheng_core::descriptor::{
    DecodedValue, DescriptorGeneration, DescriptorLimits, FieldDescriptor, FieldKind,
    FileDescriptor, Label, MessageDescriptor, PresenceKind, Syntax, read_descriptor,
};
use jiesheng_core::error::{Code, Operation, Phase};
use jiesheng_core::execute::{
    EncodeInput, decode_plan, decode_plan_in_region, decode_plan_with_delegate, encode_plan,
    encode_plan_at, encode_plan_with_delegate,
};
use jiesheng_core::ir::{PrimitiveType, SequenceTail};
use jiesheng_core::plan::{NodeId, PlanNode, PlanStore, ProfilePlan};
use jiesheng_core::value::{FieldId, FieldMap, MessageId, Presence, Value};
use jiesheng_core::wire::{BitPos, Region};
use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::OnceLock;
use std::sync::atomic::{AtomicUsize, Ordering};

static COUNTER: AtomicUsize = AtomicUsize::new(0);

fn protoc() -> PathBuf {
    PathBuf::from(
        std::env::var_os("PROTOC")
            .expect("descriptor tests require the pinned protoc 37.1 via PROTOC"),
    )
}

fn protoc_include() -> PathBuf {
    PathBuf::from(
        std::env::var_os("PROTOC_INCLUDE")
            .expect("descriptor tests require the matching include tree via PROTOC_INCLUDE"),
    )
}

fn temp_dir(label: &str) -> PathBuf {
    let id = COUNTER.fetch_add(1, Ordering::Relaxed);
    let dir = std::env::temp_dir().join(format!(
        "jiesheng-descriptor-{}-{}-{}",
        std::process::id(),
        label,
        id
    ));
    fs::create_dir_all(&dir).expect("create temporary descriptor directory");
    dir
}

fn run_protoc(includes: &[PathBuf], sources: &[String], output: &Path) {
    let version = Command::new(protoc())
        .arg("--version")
        .output()
        .expect("run pinned protoc");
    assert!(version.status.success());
    let text = String::from_utf8_lossy(&version.stdout);
    assert!(
        text.contains("libprotoc 37.1"),
        "descriptor tests require libprotoc 37.1, found {text:?}"
    );
    let mut command = Command::new(protoc());
    for include in includes {
        command.arg(format!("-I{}", include.display()));
    }
    command.arg(format!("-I{}", protoc_include().display()));
    command.arg("--include_imports");
    command.arg(format!("--descriptor_set_out={}", output.display()));
    for source in sources {
        command.arg(source);
    }
    let status = command.status().expect("run protoc");
    assert!(status.success(), "protoc failed for {sources:?}");
}

fn compile_inline(sources: &[(&str, &str)], top: &[&str]) -> Vec<u8> {
    let dir = temp_dir("inline");
    let src = dir.join("src");
    fs::create_dir_all(&src).unwrap();
    for (name, text) in sources {
        let path = src.join(name);
        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent).unwrap();
        }
        fs::write(path, text).unwrap();
    }
    let output = dir.join("out.pb");
    let includes = vec![src.clone()];
    let top: Vec<String> = top.iter().map(|name| (*name).to_string()).collect();
    run_protoc(&includes, &top, &output);
    let bytes = fs::read(&output).unwrap();
    let _ = fs::remove_dir_all(&dir);
    bytes
}

fn repo_root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .expect("repository root")
}

fn nas_descriptor() -> &'static [u8] {
    static BYTES: OnceLock<Vec<u8>> = OnceLock::new();
    BYTES.get_or_init(|| {
        let root = repo_root();
        let schema = root.join("tests/fixtures/upstream/NAS/schema");
        let root_dir = root.join("tests/fixtures/upstream/NAS");
        let dir = temp_dir("nas");
        let output = dir.join("nas.pb");
        let includes = vec![schema, root_dir];
        let sources = [
            "nas_5gsm.proto",
            "nas_5gmm_common.proto",
            "nas_5gsm_ies.proto",
            "nas_5gmm_ies.proto",
            "nas_5gmm.proto",
            "nas_5gsm_common.proto",
            "nas_rules.proto",
            "nas_common_ies.proto",
            "nascodec/v1/nas_options.proto",
        ]
        .map(str::to_string);
        run_protoc(&includes, &sources, &output);
        let bytes = fs::read(&output).unwrap();
        let _ = fs::remove_dir_all(&dir);
        bytes
    })
}

fn roomy_limits(bytes: usize) -> Limits {
    let n = u64::try_from(bytes).unwrap();
    let big = n + 10_000_000;
    let mut limits = Limits::ZERO;
    for dimension in Dimension::ALL {
        limits.set(dimension, big);
    }
    limits
}

fn read_lenient(
    bytes: &[u8],
) -> Result<jiesheng_core::descriptor::DescriptorSet, jiesheng_core::descriptor::DescriptorError> {
    read_descriptor(
        "test.descriptor.pb",
        bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
}

#[derive(Default, Debug)]
struct Counts {
    fields: u64,
    messages: u64,
    oneofs: u64,
    nested_messages: u64,
    proto3_optional: u64,
    real_oneof_fields: u64,
}

fn count_message(message: &MessageDescriptor, counts: &mut Counts) {
    counts.messages += 1;
    counts.fields += message.fields.len() as u64;
    counts.oneofs += message.oneofs.len() as u64;
    counts.proto3_optional += message
        .fields
        .iter()
        .filter(|field| field.proto3_optional)
        .count() as u64;
    counts.real_oneof_fields += message
        .fields
        .iter()
        .filter(|field| field.real_oneof.is_some())
        .count() as u64;
    for nested in &message.nested_messages {
        counts.nested_messages += 1;
        count_message(nested, counts);
    }
}

fn count_file(file: &FileDescriptor) -> Counts {
    let mut counts = Counts::default();
    for message in &file.messages {
        count_message(message, &mut counts);
    }
    counts
}

fn find_message<'a>(file: &'a FileDescriptor, name: &str) -> Option<&'a MessageDescriptor> {
    file.messages.iter().find(|message| message.name == name)
}

#[test]
fn real_nas_descriptor_preserves_counts_order_spans_and_options() {
    let bytes = nas_descriptor();
    let set = read_lenient(bytes).unwrap();
    assert_eq!(set.files.len(), 10);
    let names: Vec<&str> = set.files.iter().map(|file| file.name.as_str()).collect();
    assert!(names.contains(&"google/protobuf/descriptor.proto"));
    assert!(names.contains(&"nascodec/v1/nas_options.proto"));
    assert!(names.contains(&"nas_5gmm.proto"));
    assert!(names.contains(&"nas_rules.proto"));
    assert_eq!(names[0], "google/protobuf/descriptor.proto");

    let mut nas = Counts::default();
    let mut top_level_messages = 0u64;
    let mut enums = 0u64;
    for file in &set.files {
        if file.name.starts_with("nas_") {
            let counts = count_file(file);
            nas.fields += counts.fields;
            nas.messages += counts.messages;
            nas.oneofs += counts.oneofs;
            nas.nested_messages += counts.nested_messages;
            nas.proto3_optional += counts.proto3_optional;
            nas.real_oneof_fields += counts.real_oneof_fields;
            top_level_messages += file.messages.len() as u64;
            enums += file.enums.len() as u64;
            for message in &file.messages {
                enums += count_enums(message);
            }
        }
    }
    assert_eq!(nas.fields, 1_930, "NAS field declarations");
    assert_eq!(nas.messages, 461, "NAS message-type definitions");
    assert_eq!(top_level_messages, 461, "NAS top-level message entries");
    assert_eq!(nas.proto3_optional, 579, "explicit proto3-optional fields");
    assert_eq!(nas.oneofs, 614, "declared oneofs including synthetic ones");
    assert_eq!(nas.real_oneof_fields, 154, "real oneof member fields");
    assert!(enums > 0);

    // The top-level envelope's file spans are independently recoverable.
    let spans = top_level_file_spans(bytes);
    assert_eq!(spans.len(), set.files.len());
    for (span, file) in spans.iter().zip(&set.files) {
        assert_eq!(*span, (file.span.start as usize, file.span.end as usize));
        assert_eq!(
            set.raw(file.span).unwrap(),
            &bytes[span.0..span.1],
            "file span must select the exact original bytes"
        );
    }
    assert!(spans.windows(2).all(|pair| pair[0].1 <= pair[1].0));

    // Option envelopes keep their raw spans, field numbers and order.
    let mut custom_options = 0usize;
    for file in &set.files {
        for occurrence in &file.options.occurrences {
            let raw = set.raw(occurrence.value_span).unwrap();
            assert!(!raw.is_empty());
            assert!(occurrence.key_span.end <= occurrence.value_span.start);
            assert!(occurrence.value_span.start >= file.span.start);
            assert!(occurrence.value_span.end <= file.span.end);
            if occurrence.number == 52210 {
                custom_options += 1;
            }
        }
        assert!(
            file.options
                .occurrences
                .windows(2)
                .all(|pair| pair[0].key_span.start < pair[1].key_span.start)
        );
    }
    assert!(
        custom_options > 0,
        "NAS file metadata option must be retained"
    );
    let mut presence = [0usize; 4];
    for file in &set.files {
        if !file.name.starts_with("nas_") {
            continue;
        }
        let mut fields = Vec::new();
        walk_fields(&file.messages, &mut fields);
        for field in fields {
            match field.presence {
                PresenceKind::Implicit => presence[0] += 1,
                PresenceKind::Explicit => presence[1] += 1,
                PresenceKind::LegacyRequired => presence[2] += 1,
                PresenceKind::Repeated => presence[3] += 1,
            }
        }
    }
    assert_eq!(presence, [994, 842, 0, 94], "declared presence partition");
    assert_eq!(
        set.budget.usage().get(Dimension::DescriptorBytesScanned),
        bytes.len() as u64
    );
    assert_eq!(
        set.budget.usage().get(Dimension::EvaluationSteps),
        bytes.len() as u64 + 1
    );
}

fn count_enums(message: &MessageDescriptor) -> u64 {
    let mut count = message.nested_enums.len() as u64;
    for nested in &message.nested_messages {
        count += count_enums(nested);
    }
    count
}

fn top_level_file_spans(bytes: &[u8]) -> Vec<(usize, usize)> {
    fn varint(bytes: &[u8], pos: &mut usize) -> u64 {
        let mut value = 0u64;
        for index in 0..10u32 {
            let byte = bytes[*pos];
            *pos += 1;
            value |= u64::from(byte & 0x7F) << (7 * index);
            if byte & 0x80 == 0 {
                return value;
            }
        }
        panic!("bad varint");
    }
    let mut pos = 0usize;
    let mut spans = Vec::new();
    while pos < bytes.len() {
        let key = varint(bytes, &mut pos);
        assert_eq!(key & 7, 2);
        assert_eq!(key >> 3, 1);
        let length = varint(bytes, &mut pos);
        let start = pos;
        let end = start + usize::try_from(length).unwrap();
        spans.push((start, end));
        pos = end;
    }
    spans
}

#[test]
fn features_and_presence_follow_syntax_editions_and_inheritance() {
    let sources = [
        (
            "p2.proto",
            r#"syntax = "proto2";
package p2;
message P2 {
  optional int32 explicit_default = 1 [default = 7];
  optional string empty_default = 2 [default = ""];
  required int32 required = 3;
  repeated int32 repeated = 4;
  optional P2_M message = 5;
  message P2_M { optional int32 x = 1; }
  oneof real { int32 one = 6; string two = 7; }
}
"#,
        ),
        (
            "p3.proto",
            r#"syntax = "proto3";
package p3;
message P3 {
  int32 implicit = 1;
  optional int32 explicit = 2;
  P3_M message = 3;
  repeated int32 repeated = 4;
  oneof real { int32 one = 5; string two = 6; }
  message P3_M { int32 x = 1; }
}
"#,
        ),
        (
            "pe.proto",
            r#"edition = "2023";
package pe;
option features.field_presence = IMPLICIT;
message PE {
  int32 implicit_by_file = 1;
  int32 explicit_by_field = 2 [features.field_presence = EXPLICIT];
  int32 legacy_by_field = 3 [features.field_presence = LEGACY_REQUIRED];
  PE_M message = 4;
  repeated int32 repeated = 5;
  oneof real { int32 one = 6; string two = 7; }
  message PE_M { int32 x = 1; }
}
"#,
        ),
    ];
    let bytes = compile_inline(&sources, &["p2.proto", "p3.proto", "pe.proto"]);
    let set = read_lenient(&bytes).unwrap();
    let p2 = set.file("p2.proto").unwrap();
    let p3 = set.file("p3.proto").unwrap();
    let pe = set.file("pe.proto").unwrap();
    assert_eq!(p2.syntax, Syntax::Proto2);
    assert_eq!(p3.syntax, Syntax::Proto3);
    assert_eq!(pe.syntax, Syntax::Editions(1000));

    let p2m = find_message(p2, "P2").unwrap();
    let field = |name: &str| p2m.fields.iter().find(|f| f.name == name).unwrap();
    assert_eq!(field("explicit_default").presence, PresenceKind::Explicit);
    assert_eq!(
        field("explicit_default").default_value.as_deref(),
        Some("7")
    );
    assert_eq!(field("empty_default").default_value.as_deref(), Some(""));
    assert_eq!(field("required").presence, PresenceKind::LegacyRequired);
    assert_eq!(field("required").label, Label::Required);
    assert_eq!(field("required").default_value, None);
    assert_eq!(field("repeated").presence, PresenceKind::Repeated);
    assert_eq!(field("message").presence, PresenceKind::Explicit);
    assert_eq!(field("message").kind, FieldKind::Message);
    assert_eq!(field("one").real_oneof, Some(0));
    assert_eq!(field("two").real_oneof, Some(0));
    let p2m_message = p2m
        .nested_messages
        .iter()
        .find(|message| message.name == "P2_M")
        .unwrap();
    assert_eq!(p2m_message.full_name, "p2.P2.P2_M");

    let p3m = find_message(p3, "P3").unwrap();
    let field = |name: &str| p3m.fields.iter().find(|f| f.name == name).unwrap();
    assert_eq!(field("implicit").presence, PresenceKind::Implicit);
    assert_eq!(field("explicit").presence, PresenceKind::Explicit);
    assert!(field("explicit").proto3_optional);
    assert_eq!(field("explicit").real_oneof, None);
    assert_eq!(field("message").presence, PresenceKind::Explicit);
    assert_eq!(field("repeated").presence, PresenceKind::Repeated);
    assert_eq!(field("one").presence, PresenceKind::Explicit);
    assert_eq!(field("one").real_oneof, Some(0));
    assert!(p3m.oneofs.iter().any(|oneof| oneof.synthetic));
    assert_eq!(
        p3m.oneofs.iter().filter(|oneof| !oneof.synthetic).count(),
        1
    );

    let pem = find_message(pe, "PE").unwrap();
    assert_eq!(
        pe.effective_features.field_presence,
        Some(jiesheng_core::descriptor::FieldPresence::Implicit)
    );
    assert_eq!(
        pem.effective_features.field_presence,
        Some(jiesheng_core::descriptor::FieldPresence::Implicit)
    );
    let field = |name: &str| pem.fields.iter().find(|f| f.name == name).unwrap();
    assert_eq!(field("implicit_by_file").presence, PresenceKind::Implicit);
    assert_eq!(field("explicit_by_field").presence, PresenceKind::Explicit);
    assert_eq!(
        field("legacy_by_field").presence,
        PresenceKind::LegacyRequired
    );
    assert_eq!(field("message").presence, PresenceKind::Explicit);
    assert_eq!(field("repeated").presence, PresenceKind::Repeated);
    assert_eq!(field("one").real_oneof, Some(0));
    assert_eq!(
        field("explicit_by_field").effective_features.field_presence,
        Some(jiesheng_core::descriptor::FieldPresence::Explicit)
    );
}

#[test]
fn read_budget_stops_at_exact_n_minus_one_zero_and_simultaneous_deficits() {
    let bytes = compile_inline(
        &[(
            "b.proto",
            "syntax = \"proto3\"; package b; message B { int32 x = 1; }\n",
        )],
        &["b.proto"],
    );
    let n = bytes.len() as u64;
    let mut limits = Limits::ZERO;
    limits.set(Dimension::EvaluationSteps, n + 100);
    limits.set(Dimension::CumulativeAllocatedBytes, 4_096 + n + 100);
    limits.set(Dimension::PeakLiveBytes, 4_096 + n + 100);

    let mut exact = limits;
    exact.set(Dimension::DescriptorBytesScanned, n);
    let set = read_descriptor("b.pb", &bytes, exact, DescriptorLimits::default()).unwrap();
    assert_eq!(set.budget.usage().get(Dimension::DescriptorBytesScanned), n);
    assert_eq!(set.budget.usage().get(Dimension::EvaluationSteps), n + 1);
    assert_eq!(
        set.budget.usage().get(Dimension::CumulativeAllocatedBytes),
        4_096 + n
    );
    assert_eq!(set.budget.live().get(Dimension::PeakLiveBytes), 4_096 + n);
    assert_eq!(set.budget.holds().get(Dimension::PeakLiveBytes), 0);

    let mut short = limits;
    short.set(Dimension::DescriptorBytesScanned, n - 1);
    let error = read_descriptor("b.pb", &bytes, short, DescriptorLimits::default()).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::DescriptorBytesScanned));
    assert_eq!(error.byte_offset, Some(n - 1));
    assert_eq!(error.phase, Phase::Index);
    assert_eq!(
        error.budget.usage().get(Dimension::DescriptorBytesScanned),
        n - 1
    );
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), n);
    assert_eq!(
        error.budget.live().get(Dimension::PeakLiveBytes),
        4_096 + n - 1
    );

    let mut zero = limits;
    zero.set(Dimension::DescriptorBytesScanned, 0);
    let error = read_descriptor("b.pb", &bytes, zero, DescriptorLimits::default()).unwrap_err();
    assert_eq!(error.dimension, Some(Dimension::DescriptorBytesScanned));
    assert_eq!(error.byte_offset, Some(0));
    assert_eq!(
        error.budget.usage().get(Dimension::DescriptorBytesScanned),
        0
    );
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 1);

    let mut both = limits;
    both.set(Dimension::DescriptorBytesScanned, n - 1);
    both.set(Dimension::EvaluationSteps, n);
    let error = read_descriptor("b.pb", &bytes, both, DescriptorLimits::default()).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::DescriptorBytesScanned));
    assert_eq!(error.byte_offset, Some(n - 1));

    let mut entry = limits;
    entry.set(Dimension::EvaluationSteps, 0);
    let error = read_descriptor("b.pb", &bytes, entry, DescriptorLimits::default()).unwrap_err();
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
    assert_eq!(error.byte_offset, None);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 0);
}

fn varint(mut value: u64) -> Vec<u8> {
    let mut out = Vec::new();
    while value >= 0x80 {
        out.push((value as u8 & 0x7F) | 0x80);
        value >>= 7;
    }
    out.push(value as u8);
    out
}

fn key(number: u32, wire_type: u8) -> Vec<u8> {
    varint(u64::from(number) << 3 | u64::from(wire_type))
}

fn length_field(number: u32, payload: &[u8]) -> Vec<u8> {
    let mut out = key(number, 2);
    out.extend(varint(payload.len() as u64));
    out.extend(payload);
    out
}

fn string_field(number: u32, value: &str) -> Vec<u8> {
    length_field(number, value.as_bytes())
}

fn varint_field(number: u32, value: u64) -> Vec<u8> {
    let mut out = key(number, 0);
    out.extend(varint(value));
    out
}

fn file_proto(
    name: &str,
    syntax: &str,
    edition: Option<u64>,
    dependencies: &[&str],
    options: &[u8],
) -> Vec<u8> {
    let mut out = string_field(1, name);
    for dependency in dependencies {
        out.extend(string_field(3, dependency));
    }
    if !options.is_empty() {
        out.extend(length_field(8, options));
    }
    out.extend(string_field(12, syntax));
    if let Some(edition) = edition {
        out.extend(varint_field(14, edition));
    }
    out
}

fn descriptor_set(files: &[Vec<u8>]) -> Vec<u8> {
    let mut out = Vec::new();
    for file in files {
        out.extend(length_field(1, file));
    }
    out
}

#[test]
fn malformed_inputs_and_source_rejections_are_distinct() {
    let file = file_proto("a.proto", "proto3", None, &[], &[]);
    let bytes = descriptor_set(&[file]);
    let set = read_lenient(&bytes).unwrap();
    assert_eq!(set.files.len(), 1);

    let mut truncated = bytes.clone();
    truncated.pop();
    let error = read_lenient(&truncated).unwrap_err();
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Reader);
    assert_eq!(error.code, Code::InvalidSource);

    let malicious = {
        let mut out = key(1, 2);
        out.extend(varint(u64::MAX));
        out
    };
    let error = read_lenient(&malicious).unwrap_err();
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Reader);
    assert_eq!(error.code, Code::InvalidSource);

    let unsupported_edition =
        descriptor_set(&[file_proto("e.proto", "editions", Some(9999), &[], &[])]);
    let error = read_lenient(&unsupported_edition).unwrap_err();
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Source);
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert!(error.path.ends_with(".edition"));

    // Two source errors in declaration order: the first file wins.
    let ordered = descriptor_set(&[
        file_proto("first.proto", "editions", Some(9999), &[], &[]),
        file_proto("second.proto", "editions", Some(9998), &[], &[]),
    ]);
    let error = read_lenient(&ordered).unwrap_err();
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Source);
    assert!(error.path.contains("file[0]"), "path was {}", error.path);

    // An unknown feature inside a known option is a source rejection, not
    // malformed reader input.
    let mut features = varint_field(99, 1);
    features.shrink_to_fit();
    let options = length_field(50, &features);
    let unknown_feature = descriptor_set(&[file_proto("f.proto", "proto3", None, &[], &options)]);
    let error = read_lenient(&unknown_feature).unwrap_err();
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Source);
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert!(error.path.contains("features"));

    // A duplicated singular features option is contradictory.
    let feature_set = varint_field(1, 2);
    let mut duplicate_options = length_field(50, &feature_set);
    duplicate_options.extend(length_field(50, &feature_set));
    let duplicate = descriptor_set(&[file_proto(
        "d.proto",
        "proto3",
        None,
        &[],
        &duplicate_options,
    )]);
    let error = read_lenient(&duplicate).unwrap_err();
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Source);
    assert_eq!(error.code, Code::ContradictoryOption);
}

#[test]
fn import_closure_preserves_declared_order_and_failed_generation_keeps_previous() {
    let bytes = descriptor_set(&[
        file_proto("a.proto", "proto3", None, &["b.proto"], &[]),
        file_proto("b.proto", "proto3", None, &["c.proto"], &[]),
        file_proto("c.proto", "proto3", None, &[], &[]),
    ]);
    let set = read_lenient(&bytes).unwrap();
    let closure = set.import_closure("a.proto").unwrap();
    assert_eq!(closure.files, ["a.proto", "b.proto", "c.proto"]);
    let error = set.import_closure("missing.proto").unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);

    let mut generation = DescriptorGeneration::default();
    generation.replace(Ok(set.clone())).unwrap();
    let before = generation.current().unwrap().files.len();
    let failed = read_lenient(&malicious_bytes());
    assert!(failed.is_err());
    assert_eq!(
        generation.replace(failed).unwrap_err().code,
        Code::InvalidSource
    );
    assert_eq!(generation.current().unwrap().files.len(), before);
    assert_eq!(generation.current().unwrap().artifact, set.artifact);

    let missing_import = descriptor_set(&[
        file_proto("a.proto", "proto3", None, &["missing.proto"], &[]),
        file_proto("b.proto", "proto3", None, &["also-missing.proto"], &[]),
    ]);
    let set = read_lenient(&missing_import).unwrap();
    let error = set.import_closure("a.proto").unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
    assert!(error.path.contains("file[a.proto].dependency[0]"));
}

fn malicious_bytes() -> Vec<u8> {
    let mut out = key(1, 2);
    out.extend(varint(u64::MAX));
    out
}

#[test]
fn doc_defaults_are_not_conflated_with_presence() {
    // The proto2 field with an explicit empty-string default is distinct from
    // a missing default and from a present empty string in the value model.
    let bytes = compile_inline(
        &[(
            "d.proto",
            "syntax = \"proto2\"; package d; message D { optional string empty = 1 [default = \"\"]; optional string missing = 2; }\n",
        )],
        &["d.proto"],
    );
    let set = read_lenient(&bytes).unwrap();
    let message = find_message(set.file("d.proto").unwrap(), "D").unwrap();
    assert_eq!(message.fields[0].default_value.as_deref(), Some(""));
    assert_eq!(message.fields[1].default_value, None);
    assert_eq!(message.fields[0].presence, PresenceKind::Explicit);
}

fn walk_fields<'a>(messages: &'a [MessageDescriptor], out: &mut Vec<&'a FieldDescriptor>) {
    for message in messages {
        out.extend(message.fields.iter());
        walk_fields(&message.nested_messages, out);
    }
}

fn all_fields(set: &jiesheng_core::descriptor::DescriptorSet) -> Vec<&FieldDescriptor> {
    let mut fields = Vec::new();
    for file in &set.files {
        walk_fields(&file.messages, &mut fields);
    }
    fields
}

fn presence_of(
    field: &FieldDescriptor,
) -> Option<(i32, Option<String>, jiesheng_core::descriptor::Span)> {
    for option in &field.options.decoded {
        if option.extension.ends_with(".nas") {
            if let DecodedValue::Message { fields, .. } = &option.value {
                for nested in fields {
                    if nested.name == "presence" {
                        if let DecodedValue::Enum { number, name, .. } = &nested.value {
                            return Some((*number, name.clone(), nested.span));
                        }
                    }
                }
            }
        }
    }
    None
}

#[test]
fn typed_nas_presence_options_keep_m_o_values_and_their_artifact_bytes() {
    let bytes = nas_descriptor();
    let set = read_lenient(bytes).unwrap();
    let mut mandatory = None;
    let mut optional = None;
    for field in all_fields(&set) {
        if let Some((number, name, span)) = presence_of(field) {
            match number {
                1 if mandatory.is_none() => mandatory = Some((field.full_name.clone(), name, span)),
                2 if optional.is_none() => optional = Some((field.full_name.clone(), name, span)),
                _ => {}
            }
            if mandatory.is_some() && optional.is_some() {
                break;
            }
        }
    }
    let (mandatory_name, mandatory_name_text, mandatory_span) = mandatory.expect("M option");
    let (optional_name, optional_name_text, optional_span) = optional.expect("O option");
    assert_eq!(
        mandatory_name_text.as_deref(),
        Some("NAS_IE_PRESENCE_MANDATORY")
    );
    assert_eq!(
        optional_name_text.as_deref(),
        Some("NAS_IE_PRESENCE_OPTIONAL")
    );
    assert_eq!(span_len(mandatory_span), 1);
    assert_eq!(span_len(optional_span), 1);
    assert_eq!(bytes[mandatory_span.start as usize], 1);
    assert_eq!(bytes[optional_span.start as usize], 2);

    let mut swapped = bytes.to_vec();
    swapped.swap(mandatory_span.start as usize, optional_span.start as usize);
    let swapped_set = read_lenient(&swapped).unwrap();
    let swapped_fields = all_fields(&swapped_set);
    let find = |name: &str| {
        swapped_fields
            .iter()
            .find(|field| field.full_name == name)
            .copied()
            .unwrap()
    };
    let (number, name, _) = presence_of(find(&mandatory_name)).unwrap();
    assert_eq!(number, 2);
    assert_eq!(name.as_deref(), Some("NAS_IE_PRESENCE_OPTIONAL"));
    let (number, name, _) = presence_of(find(&optional_name)).unwrap();
    assert_eq!(number, 1);
    assert_eq!(name.as_deref(), Some("NAS_IE_PRESENCE_MANDATORY"));
}

fn span_len(span: jiesheng_core::descriptor::Span) -> u64 {
    span.end - span.start
}

fn examples_nas_descriptor() -> &'static [u8] {
    static BYTES: OnceLock<Vec<u8>> = OnceLock::new();
    BYTES.get_or_init(|| {
        let root = repo_root().join("examples/NAS");
        let dir = temp_dir("examples-nas");
        let output = dir.join("nas.pb");
        let mut sources = Vec::new();
        fn walk(dir: &Path, root: &Path, out: &mut Vec<String>) {
            let mut entries: Vec<PathBuf> = fs::read_dir(dir)
                .unwrap()
                .map(|entry| entry.unwrap().path())
                .collect();
            entries.sort();
            for entry in entries {
                if entry.is_dir() {
                    walk(&entry, root, out);
                } else if entry.extension().and_then(|value| value.to_str()) == Some("proto") {
                    out.push(
                        entry
                            .strip_prefix(root)
                            .unwrap()
                            .to_string_lossy()
                            .replace('\\', "/"),
                    );
                }
            }
        }
        walk(&root, &root, &mut sources);
        assert_eq!(sources.len(), 69);
        run_protoc(&[root], &sources, &output);
        let bytes = fs::read(&output).unwrap();
        let _ = fs::remove_dir_all(&dir);
        bytes
    })
}

fn send_codes(field: &FieldDescriptor) -> Vec<u32> {
    let mut codes = Vec::new();
    for option in &field.options.decoded {
        if option.extension.ends_with(".SEND") {
            if let DecodedValue::Message { fields, .. } = &option.value {
                if let Some(code) = fields.iter().find(|nested| nested.name == "code") {
                    if let DecodedValue::Uint32(value) = code.value {
                        codes.push(value);
                    }
                }
            }
        }
    }
    codes
}

fn send_presents(field: &FieldDescriptor) -> Vec<String> {
    let mut presents = Vec::new();
    for option in &field.options.decoded {
        if option.extension.ends_with(".SEND") {
            if let DecodedValue::Message { fields, .. } = &option.value {
                for nested in fields {
                    if nested.name == "present" {
                        if let DecodedValue::String(value) = &nested.value {
                            presents.push(value.clone());
                        }
                    }
                }
            }
        }
    }
    presents
}

#[test]
fn repeated_send_options_preserve_declared_order() {
    let bytes = examples_nas_descriptor();
    let set = read_lenient(bytes).unwrap();
    assert!(set.files.len() > 60);
    let all = all_fields(&set);
    eprintln!(
        "presence counts: explicit={} implicit={} legacy={} repeated={}",
        all.iter()
            .filter(|f| f.presence == PresenceKind::Explicit)
            .count(),
        all.iter()
            .filter(|f| f.presence == PresenceKind::Implicit)
            .count(),
        all.iter()
            .filter(|f| f.presence == PresenceKind::LegacyRequired)
            .count(),
        all.iter()
            .filter(|f| f.presence == PresenceKind::Repeated)
            .count()
    );
    let field = all_fields(&set)
        .into_iter()
        .find(|field| field.name == "non_imeisv_pei")
        .expect("non_imeisv_pei field");
    assert_eq!(send_codes(field), vec![6, 7]);
    assert_eq!(
        send_presents(field),
        vec!["mac_address".to_string(), "eui64".to_string()]
    );
    let send_options: Vec<_> = field
        .options
        .decoded
        .iter()
        .filter(|option| option.extension.ends_with(".SEND"))
        .collect();
    assert_eq!(send_options.len(), 2);
    assert!(send_options[0].key_span.start < send_options[1].key_span.start);
}

fn field_descriptor(
    name: &str,
    number: u32,
    label: u64,
    kind: u64,
    type_name: Option<&str>,
    extendee: Option<&str>,
    options: Option<&[u8]>,
) -> Vec<u8> {
    let mut out = string_field(1, name);
    if let Some(extendee) = extendee {
        out.extend(string_field(2, extendee));
    }
    out.extend(varint_field(3, u64::from(number)));
    out.extend(varint_field(4, label));
    out.extend(varint_field(5, kind));
    if let Some(type_name) = type_name {
        out.extend(string_field(6, type_name));
    }
    if let Some(options) = options {
        out.extend(length_field(8, options));
    }
    out
}

fn message_descriptor(name: &str, fields: &[Vec<u8>]) -> Vec<u8> {
    let mut out = string_field(1, name);
    for field in fields {
        out.extend(length_field(2, field));
    }
    out
}

fn handcrafted_file(fields: &[(&str, Vec<u8>)]) -> Vec<u8> {
    let mut out = string_field(1, "u.proto");
    out.extend(string_field(2, "u"));
    out.extend(string_field(12, "proto3"));
    out.extend(length_field(
        4,
        &message_descriptor(
            "Opt",
            &[field_descriptor("known", 1, 1, 5, None, None, None)],
        ),
    ));
    for (name, options) in fields {
        out.extend(length_field(
            4,
            &message_descriptor(
                name,
                &[field_descriptor("x", 1, 1, 5, None, None, Some(options))],
            ),
        ));
    }
    out.extend(length_field(
        7,
        &field_descriptor(
            "opt",
            50_001,
            1,
            11,
            Some(".u.Opt"),
            Some(".google.protobuf.FieldOptions"),
            None,
        ),
    ));
    out
}

fn descriptor_proto_set() -> Vec<u8> {
    compile_inline(
        &[(
            "base.proto",
            "syntax = \"proto3\"; import \"google/protobuf/descriptor.proto\"; package base; message Base { int32 x = 1; }\n",
        )],
        &["base.proto"],
    )
}

fn append_file(set: &mut Vec<u8>, file: &[u8]) {
    set.extend(length_field(1, file));
}

fn option_message<'a>(
    field: &'a FieldDescriptor,
    extension: &str,
) -> Option<&'a [jiesheng_core::descriptor::DecodedField]> {
    field.options.decoded.iter().find_map(|option| {
        if option.extension == extension {
            if let DecodedValue::Message { fields, .. } = &option.value {
                return Some(fields.as_slice());
            }
        }
        None
    })
}

#[test]
fn typed_custom_options_keep_explicit_zero_and_reject_unknown_nested_fields() {
    let base = descriptor_proto_set();
    let zero_payload = varint_field(1, 0);
    let empty_payload = Vec::new();
    let field_options = |name: &str| -> Vec<u8> {
        if name == "Mzero" {
            length_field(50_001, &zero_payload)
        } else {
            length_field(50_001, &empty_payload)
        }
    };
    let file = handcrafted_file(&[
        ("Mzero", field_options("Mzero")),
        ("Mabsent", field_options("Mabsent")),
    ]);
    let mut bytes = base.clone();
    append_file(&mut bytes, &file);
    let set = read_lenient(&bytes).unwrap();
    let fields = all_fields(&set);
    let zero = fields
        .iter()
        .find(|field| field.name == "x" && field.full_name.starts_with("u.Mzero"))
        .unwrap();
    let absent = fields
        .iter()
        .find(|field| field.name == "x" && field.full_name.starts_with("u.Mabsent"))
        .unwrap();
    let zero_fields = option_message(zero, "u.opt").unwrap();
    assert_eq!(zero_fields.len(), 1);
    assert_eq!(zero_fields[0].name, "known");
    assert_eq!(zero_fields[0].value, DecodedValue::Int32(0));
    let absent_fields = option_message(absent, "u.opt").unwrap();
    assert!(absent_fields.is_empty());

    let unknown_payload = varint_field(99, 1);
    let unknown_options = length_field(50_001, &unknown_payload);
    let unknown_file = handcrafted_file(&[("Munknown", unknown_options)]);
    let mut unknown = base;
    append_file(&mut unknown, &unknown_file);
    let error = read_lenient(&unknown).unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Source);
    assert!(error.path.contains("u.Opt"));
    assert!(error.path.contains("99"));
}

#[test]
fn duplicated_singular_custom_options_are_contradictory() {
    let base = descriptor_proto_set();
    let payload = varint_field(1, 3);
    let mut options = length_field(50_001, &payload);
    options.extend(length_field(50_001, &payload));
    // Duplicate at the FieldDescriptorProto field-options level.
    let file = {
        let mut out = string_field(1, "d.proto");
        out.extend(string_field(2, "d"));
        out.extend(string_field(12, "proto3"));
        out.extend(length_field(
            4,
            &message_descriptor(
                "Opt",
                &[field_descriptor("known", 1, 1, 5, None, None, None)],
            ),
        ));
        out.extend(length_field(
            7,
            &field_descriptor(
                "opt",
                50_001,
                1,
                11,
                Some(".d.Opt"),
                Some(".google.protobuf.FieldOptions"),
                None,
            ),
        ));
        out.extend(length_field(
            4,
            &message_descriptor(
                "M",
                &[field_descriptor("x", 1, 1, 5, None, None, Some(&options))],
            ),
        ));
        out
    };
    let mut bytes = base;
    append_file(&mut bytes, &file);
    let error = read_lenient(&bytes).unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Source);
}

fn generic_file(
    name: &str,
    package: &str,
    messages: &[(&str, Vec<Vec<u8>>)],
    enums: &[(&str, Vec<(String, i32)>)],
) -> Vec<u8> {
    let mut out = string_field(1, name);
    out.extend(string_field(2, package));
    out.extend(string_field(12, "proto3"));
    for (enum_name, values) in enums {
        let mut enumeration = string_field(1, enum_name);
        for (value_name, number) in values {
            let mut value = string_field(1, value_name);
            value.extend(varint_field(2, *number as i64 as u64));
            enumeration.extend(length_field(2, &value));
        }
        out.extend(length_field(5, &enumeration));
    }
    for (message_name, fields) in messages {
        let mut message = string_field(1, message_name);
        for field in fields {
            message.extend(length_field(2, field));
        }
        out.extend(length_field(4, &message));
    }
    out
}

fn type_field(name: &str, number: u32, kind: u64, type_name: &str) -> Vec<u8> {
    field_descriptor(name, number, 1, kind, Some(type_name), None, None)
}

#[test]
fn source_contract_resolves_real_nas_types_and_reference_graph() {
    let bytes = nas_descriptor();
    let set = read_lenient(bytes).unwrap();
    let artifact = set.artifact.clone();
    let before = set.budget;
    let contract = SourceContract::build(set).unwrap();
    assert_eq!(contract.artifact, artifact);
    assert!(contract.messages.len() > 461);
    assert!(
        contract
            .message("ca.protocol.nas.v1.AuthenticationRequest")
            .is_some()
    );
    assert!(
        contract
            .message("google.protobuf.FileDescriptorSet")
            .is_some()
    );
    assert!(
        contract.references.recursive,
        "descriptor.proto metadata is recursive"
    );
    assert_eq!(
        contract.root_is_acyclic("ca.protocol.nas.v1.AuthenticationRequest"),
        Some(true)
    );
    assert!(
        contract
            .references
            .edges
            .values()
            .any(|targets| !targets.is_empty())
    );
    assert!(
        contract.imports["nas_5gmm.proto"].contains(&"nascodec/v1/nas_options.proto".to_string())
    );
    assert!(
        contract.budget.usage().get(Dimension::EvaluationSteps)
            > before.usage().get(Dimension::EvaluationSteps)
    );
    assert_eq!(
        contract.budget.live().get(Dimension::PeakLiveBytes),
        before.live().get(Dimension::PeakLiveBytes),
        "transient resolve records are released at publish"
    );
    assert!(
        contract.budget.high_water().get(Dimension::PeakLiveBytes)
            > before.high_water().get(Dimension::PeakLiveBytes)
    );
    assert!(!contract.extensions.is_empty());
    for extension in &contract.extensions {
        assert!(contract.message_by_id(extension.extendee).is_some());
    }
    for message in &contract.messages {
        for field in &message.fields {
            if matches!(
                field.kind,
                FieldKind::Message | FieldKind::Group | FieldKind::Enum
            ) {
                assert!(field.type_ref.is_some(), "{} unresolved", field.full_name);
            }
            if let Some(TypeRef::Enum(id)) = field.type_ref {
                assert!(contract.enum_by_id(id).is_some());
            }
            if let Some(TypeRef::Message(id)) = field.type_ref {
                assert!(contract.message_by_id(id).is_some());
            }
        }
    }
}

#[test]
fn source_contract_rejects_unresolved_references_and_recursive_schemas() {
    let unresolved_file = generic_file(
        "u.proto",
        "p",
        &[("A", vec![type_field("missing", 1, 11, ".p.Missing")])],
        &[("E", vec![("ZERO".to_string(), 0)])],
    );
    let bytes = descriptor_set(&[unresolved_file]);
    let set = read_lenient(&bytes).unwrap();
    let error = SourceContract::build(set).unwrap_err();
    assert_eq!(error.code, Code::UnresolvedReference);
    assert_eq!(error.origin, jiesheng_core::descriptor::Origin::Source);
    assert!(error.path.ends_with("type_name"));

    let recursive = generic_file(
        "r.proto",
        "p",
        &[
            ("A", vec![type_field("b", 1, 11, ".p.B")]),
            ("B", vec![type_field("a", 1, 11, ".p.A")]),
        ],
        &[],
    );
    let bytes = descriptor_set(&[recursive]);
    let set = read_lenient(&bytes).unwrap();
    let contract = SourceContract::build(set).unwrap();
    assert!(contract.references.recursive);
    assert_eq!(contract.root_is_acyclic("p.A"), Some(false));

    let enum_file = generic_file(
        "e.proto",
        "p",
        &[("C", vec![type_field("e", 1, 14, ".p.E")])],
        &[("E", vec![("ZERO".to_string(), 0)])],
    );
    let bytes = descriptor_set(&[enum_file]);
    let set = read_lenient(&bytes).unwrap();
    let contract = SourceContract::build(set).unwrap();
    assert!(!contract.references.recursive);
    assert_eq!(
        contract.references.topological_order.len(),
        contract.messages.len()
    );
    let message = contract.message("p.C").unwrap();
    let TypeRef::Enum(id) = message.fields[0].type_ref.unwrap() else {
        panic!("enum reference expected");
    };
    assert_eq!(contract.enum_by_id(id).unwrap().full_name, "p.E");
}

#[test]
fn source_contract_budget_denial_is_atomic_and_fails_generation_replace() {
    let bytes = compile_inline(
        &[(
            "b.proto",
            "syntax = \"proto3\"; package b; message B { int32 x = 1; }\n",
        )],
        &["b.proto"],
    );
    let n = bytes.len() as u64;
    let mut limits = Limits::ZERO;
    limits.set(Dimension::EvaluationSteps, n + 1);
    limits.set(Dimension::DescriptorBytesScanned, n);
    limits.set(Dimension::CumulativeAllocatedBytes, 1_000_000);
    limits.set(Dimension::PeakLiveBytes, 1_000_000);
    let set = read_descriptor("b.pb", &bytes, limits, DescriptorLimits::default()).unwrap();
    assert_eq!(set.budget.usage().get(Dimension::EvaluationSteps), n + 1);
    let error = SourceContract::build(set).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
    assert_eq!(error.phase, jiesheng_core::error::Phase::Resolve);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), n + 1);

    let roomy = read_lenient(&bytes).unwrap();
    let good = SourceContract::build(roomy).unwrap();
    let mut generation = ContractGeneration::default();
    generation.replace(Ok(good)).unwrap();
    let before = generation.current().unwrap().messages.len();
    let failed_set = read_descriptor("b.pb", &bytes, limits, DescriptorLimits::default()).unwrap();
    let failed = SourceContract::build(failed_set);
    assert!(failed.is_err());
    assert_eq!(
        generation.replace(failed).unwrap_err().code,
        Code::ResourceExhausted
    );
    assert_eq!(generation.current().unwrap().messages.len(), before);
}

fn compile_authoring(source: &str) -> Vec<u8> {
    let dir = temp_dir("authoring");
    let src = dir.join("src");
    fs::create_dir_all(&src).unwrap();
    fs::write(src.join("pair.proto"), source).unwrap();
    let output = dir.join("pair.pb");
    run_protoc(
        &[src, repo_root().join("examples/NAS")],
        &["pair.proto".to_string()],
        &output,
    );
    let bytes = fs::read(&output).unwrap();
    let _ = fs::remove_dir_all(&dir);
    bytes
}

fn pair_source() -> &'static str {
    r#"edition = "2023";
package p;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".p.Pair" };
message Pair {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 3];
  uint32 b = 2 [(codec.BITS) = 5];
}
"#
}

#[test]
fn minimal_authoring_load_builds_c1_c2_plan_and_generations() {
    let bytes = compile_authoring(pair_source());
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "pair.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    assert_eq!(plan.generation, 0);
    assert_eq!(plan.identity.version, "RC1");
    assert_eq!(plan.identity.root, ".p.Pair");
    assert_eq!(plan.entry.full_name, "p.Pair");
    assert_eq!(plan.nodes.len(), 3);
    let root = plan.root;
    let children = match &plan.nodes[root.0 as usize] {
        PlanNode::Sequence {
            children,
            tail,
            checks: _,
        } => {
            assert_eq!(*tail, SequenceTail::Exact);
            children.clone()
        }
        other => panic!("expected sequence, got {other:?}"),
    };
    assert_eq!(children.len(), 2);
    let first = match &plan.nodes[children[0].0 as usize] {
        PlanNode::Primitive(spec) => spec.clone(),
        other => panic!("expected primitive, got {other:?}"),
    };
    let second = match &plan.nodes[children[1].0 as usize] {
        PlanNode::Primitive(spec) => spec.clone(),
        other => panic!("expected primitive, got {other:?}"),
    };
    assert_eq!(first.width, 3);
    assert_eq!(second.width, 5);
    assert_eq!(first.primitive, PrimitiveType::Unsigned);
    assert_eq!(first.name, "p.Pair.a");
    assert_eq!(second.name, "p.Pair.b");
    assert_eq!(
        plan.contract.budget.live().get(Dimension::PeakLiveBytes),
        4_096 + bytes.len() as u64
    );
    assert!(
        plan.contract
            .budget
            .high_water()
            .get(Dimension::PeakLiveBytes)
            > 4_096 + bytes.len() as u64
    );

    let old = plan.clone();
    let new = store
        .load(
            "pair.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    assert_eq!(new.generation, 1);
    assert_eq!(old.generation, 0);
    assert!(!std::sync::Arc::ptr_eq(&old, &new));
    assert_eq!(store.current().unwrap().generation, 1);

    let failed_bytes = compile_authoring(
        r#"edition = "2023";
package p;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".p.Pair" };
message Pair {
  option (codec.SEQUENCE) = true;
  uint32 a = 1;
}
"#,
    );
    let current = store.current().unwrap().clone();
    let error = store
        .load(
            "unsupported.pb",
            &failed_bytes,
            roomy_limits(failed_bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert!(std::sync::Arc::ptr_eq(store.current().unwrap(), &current));
    assert_eq!(store.current().unwrap().generation, 1);
    let after = store
        .load(
            "pair.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    assert_eq!(after.generation, 2);
}

fn pair_plan() -> (Vec<u8>, std::sync::Arc<jiesheng_core::plan::ProfilePlan>) {
    let bytes = compile_authoring(pair_source());
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "pair.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    (bytes, plan)
}

fn pair_fields(
    plan: &jiesheng_core::plan::ProfilePlan,
) -> (jiesheng_core::value::FieldId, jiesheng_core::value::FieldId) {
    let message = plan.contract.message("p.Pair").unwrap();
    (message.fields[0].id, message.fields[1].id)
}

fn roomy_call(bytes: usize) -> Limits {
    let mut limits = roomy_limits(bytes);
    limits.set(Dimension::InputOctetsConsumed, 8);
    limits.set(Dimension::OutputOctetsWritten, 8);
    for dimension in Dimension::ALL {
        if limits.get(dimension) < 1000 {
            limits.set(dimension, 1000);
        }
    }
    limits
}

#[test]
fn real_load_decode_and_encode_rv01_3_plus_5_bits() {
    let (bytes, plan) = pair_plan();
    let (a, b) = pair_fields(&plan);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xA3], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("decoded root must be a message value");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt { width: 3, value: 5 }))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt { width: 5, value: 3 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 14);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        1
    );
    assert_eq!(
        decoded.budget.usage().get(Dimension::OutputOctetsWritten),
        0
    );
    assert_eq!(
        decoded
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_224
    );
    assert_eq!(decoded.budget.live().get(Dimension::PeakLiveBytes), 0);
    assert_eq!(
        decoded.budget.high_water().get(Dimension::PeakLiveBytes),
        4_224
    );

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(3, 5).unwrap());
    input.insert(b, Value::uint(5, 3).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA3]);
    assert_eq!(encoded.extent, BitOffset(8));
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 17);
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        1
    );
    assert_eq!(
        encoded.budget.usage().get(Dimension::InputOctetsConsumed),
        0
    );
    assert_eq!(encoded.budget.live().get(Dimension::PeakLiveBytes), 0);
    assert_eq!(
        encoded.budget.high_water().get(Dimension::PeakLiveBytes),
        4_418
    );
}

#[test]
fn rv01_high_three_bits_value_8_is_rejected_before_any_output() {
    let (bytes, plan) = pair_plan();
    let (a, b) = pair_fields(&plan);
    let mut input = EncodeInput::new();
    input.insert(a, Value::UInt { width: 3, value: 8 });
    input.insert(b, Value::uint(5, 3).unwrap());
    let error = encode_plan(&plan, &input, roomy_call(bytes.len())).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.operation, Operation::Encode);
    assert_eq!(error.path, "p.Pair.a");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
    assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);
    assert_eq!(error.budget.live().get(Dimension::PeakLiveBytes), 4_224);
}

#[test]
fn c2_tail_and_c1_containment_report_truncation_trailing_and_budget_denial() {
    let (bytes, plan) = pair_plan();
    let limits = roomy_call(bytes.len());
    let error = decode_plan(&plan, &[], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.operation, Operation::Decode);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);

    let error = decode_plan(&plan, &[0xA3, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::TrailingInput);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
    assert_eq!(error.budget.usage().get(Dimension::InputOctetsConsumed), 1);

    let mut tight = limits;
    tight.set(Dimension::EvaluationSteps, 2);
    let error = decode_plan(&plan, &[0xA3], tight).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 2);

    let (a, b) = pair_fields(&plan);
    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(3, 5).unwrap());
    input.insert(b, Value::uint(5, 3).unwrap());
    let mut no_output = limits;
    no_output.set(Dimension::OutputOctetsWritten, 0);
    let error = encode_plan(&plan, &input, no_output).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::OutputOctetsWritten));
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);
}

fn authoring_plan(source: &str) -> (Vec<u8>, std::sync::Arc<jiesheng_core::plan::ProfilePlan>) {
    let bytes = compile_authoring(source);
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "schema.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    (bytes, plan)
}

fn grouped_source(kind_bits: u32, flags_bits: u32) -> String {
    format!(
        r#"syntax = "proto3";
package pg;
import "core/options.proto";
option (codec.PROFILE) = {{ VERSION: "RC1" ROOT: ".pg.Pair" }};
message Pair {{
  option (codec.SEQUENCE) = true;
  uint32 kind = 9 [(codec.BITS) = {kind_bits}, (codec.LAYOUT).GROUP_BITS = 8];
  uint32 flags = 2 [(codec.BITS) = {flags_bits}];
}}
"#
    )
}

fn independent_source(a_bits: u32, b_bits: u32) -> String {
    format!(
        r#"syntax = "proto3";
package pi;
import "core/options.proto";
option (codec.PROFILE) = {{ VERSION: "RC1" ROOT: ".pi.Pair" }};
message Pair {{
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = {a_bits}];
  uint32 b = 2 [(codec.BITS) = {b_bits}];
}}
"#
    )
}

fn first_group(
    plan: &jiesheng_core::plan::ProfilePlan,
) -> (Vec<jiesheng_core::ir::PrimitiveSpec>, u64) {
    let PlanNode::Sequence { children, .. } = &plan.nodes[plan.root.0 as usize] else {
        panic!("root must be a sequence");
    };
    assert_eq!(children.len(), 1);
    let PlanNode::AtomicGroup { members, width } = &plan.nodes[children[0].0 as usize] else {
        panic!("child must be an atomic group");
    };
    (members.clone(), *width)
}

#[test]
fn atomic_group_3_plus_5_reads_and_writes_once() {
    let (bytes, plan) = authoring_plan(&grouped_source(3, 5));
    let (members, width) = first_group(&plan);
    assert_eq!(width, 8);
    assert_eq!(members.len(), 2);
    assert_eq!(members[0].width, 3);
    assert_eq!(members[1].width, 5);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xA3], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    let (kind, flags) = (members[0].field, members[1].field);
    assert_eq!(
        fields.get(kind),
        Some(&Presence::Present(Value::UInt { width: 3, value: 5 }))
    );
    assert_eq!(
        fields.get(flags),
        Some(&Presence::Present(Value::UInt { width: 5, value: 3 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 15);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        1
    );

    let (kind, flags) = (members[0].field, members[1].field);
    let mut input = EncodeInput::new();
    input.insert(kind, Value::uint(3, 5).unwrap());
    input.insert(flags, Value::uint(5, 3).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA3]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 18);
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        1
    );

    let mut bad = EncodeInput::new();
    bad.insert(kind, Value::UInt { width: 3, value: 8 });
    bad.insert(flags, Value::uint(5, 3).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);
    assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);
}

#[test]
fn atomic_group_4_plus_4_differs_from_two_independent_fields() {
    let (group_bytes, group) = authoring_plan(&grouped_source(4, 4));
    let (members, width) = first_group(&group);
    assert_eq!(width, 8);
    assert_eq!(members.len(), 2);
    let group_limits = roomy_call(group_bytes.len());
    let group_decoded = decode_plan(&group, &[0xE0], group_limits).unwrap();
    let Value::Message { fields, .. } = &group_decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(members[0].field),
        Some(&Presence::Present(Value::UInt {
            width: 4,
            value: 14
        }))
    );
    assert_eq!(
        fields.get(members[1].field),
        Some(&Presence::Present(Value::UInt { width: 4, value: 0 }))
    );
    assert_eq!(
        group_decoded.budget.usage().get(Dimension::EvaluationSteps),
        15
    );

    let (plain_bytes, plain) = authoring_plan(&independent_source(4, 4));
    let plain_limits = roomy_call(plain_bytes.len());
    let plain_decoded = decode_plan(&plain, &[0xE0], plain_limits).unwrap();
    let Value::Message { fields, .. } = &plain_decoded.value else {
        panic!("message expected");
    };
    let pmessage = plain.contract.message("pi.Pair").unwrap();
    assert_eq!(
        fields.get(pmessage.fields[0].id),
        Some(&Presence::Present(Value::UInt {
            width: 4,
            value: 14
        }))
    );
    assert_eq!(
        fields.get(pmessage.fields[1].id),
        Some(&Presence::Present(Value::UInt { width: 4, value: 0 }))
    );
    assert_eq!(
        plain_decoded.budget.usage().get(Dimension::EvaluationSteps),
        14
    );

    let (a, b) = (pmessage.fields[0].id, pmessage.fields[1].id);
    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(4, 14).unwrap());
    input.insert(b, Value::uint(4, 0).unwrap());
    let encoded = encode_plan(&plain, &input, plain_limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xE0]);
    let mut bad_group = EncodeInput::new();
    bad_group.insert(
        members[0].field,
        Value::UInt {
            width: 4,
            value: 16,
        },
    );
    bad_group.insert(members[1].field, Value::uint(4, 0).unwrap());
    let error = encode_plan(&group, &bad_group, group_limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);
    assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);

    let mut bad_plain = EncodeInput::new();
    bad_plain.insert(a, Value::uint(4, 0).unwrap());
    bad_plain.insert(
        b,
        Value::UInt {
            width: 4,
            value: 16,
        },
    );
    let error = encode_plan(&plain, &bad_plain, plain_limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(4)));
    assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);

    let bytes = compile_authoring(&grouped_source(3, 4));
    let mut store = PlanStore::default();
    let error = store
        .load(
            "hole.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

fn octet_source() -> &'static str {
    r#"syntax = "proto3";
package po;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".po.Item" };
message Item {
  option (codec.SEQUENCE) = true;
  bytes data = 1 [(codec.OCTET_STRING) = { SIZE: { FIXED: 2 } }];
}
"#
}

fn unaligned_octet_source() -> &'static str {
    r#"syntax = "proto3";
package pu;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pu.Item" };
message Item {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 3];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { FIXED: 2 } }];
  uint32 flags = 3 [(codec.BITS) = 5];
}
"#
}

#[test]
fn fixed_octet_span_charges_octets_and_preserves_byte_order() {
    let (bytes, plan) = authoring_plan(octet_source());
    let message = plan.contract.message("po.Item").unwrap();
    let data = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::Bytes(vec![0x12, 0x34])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 7);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        2
    );

    let mut input = EncodeInput::new();
    input.insert(data, Value::Bytes(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x12, 0x34]);
    assert_eq!(encoded.extent, BitOffset(16));
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 9);
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        2
    );

    let mut short = EncodeInput::new();
    short.insert(data, Value::Bytes(vec![0x12]));
    let error = encode_plan(&plan, &short, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
    assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);
}

#[test]
fn unaligned_octet_span_matches_independent_bits() {
    let (bytes, plan) = authoring_plan(unaligned_octet_source());
    let message = plan.contract.message("pu.Item").unwrap();
    let kind = message.fields[0].id;
    let data = message.fields[1].id;
    let flags = message.fields[2].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xA2, 0x46, 0x83], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(kind),
        Some(&Presence::Present(Value::UInt { width: 3, value: 5 }))
    );
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::Bytes(vec![0x12, 0x34])))
    );
    assert_eq!(
        fields.get(flags),
        Some(&Presence::Present(Value::UInt { width: 5, value: 3 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 17);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        3
    );

    let mut input = EncodeInput::new();
    input.insert(kind, Value::uint(3, 5).unwrap());
    input.insert(data, Value::Bytes(vec![0x12, 0x34]));
    input.insert(flags, Value::uint(5, 3).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA2, 0x46, 0x83]);
    assert_eq!(encoded.extent, BitOffset(24));
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        3
    );
}

fn prefixed_octet_source() -> &'static str {
    r#"syntax = "proto3";
package pp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pp.Item" };
message Item {
  option (codec.SEQUENCE) = true;
  bytes data = 1 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#
}

#[test]
fn c3_prefix_octets_reads_length_then_payload_and_resumes() {
    let (bytes, plan) = authoring_plan(prefixed_octet_source());
    let message = plan.contract.message("pp.Item").unwrap();
    let data = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::Bytes(vec![0x12, 0x34])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 16);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        3
    );

    let mut input = EncodeInput::new();
    input.insert(data, Value::Bytes(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x12, 0x34]);
    assert_eq!(encoded.extent, BitOffset(24));
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 18);
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        3
    );

    let error = decode_plan(&plan, &[0x00, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 13);

    let mut too_long = EncodeInput::new();
    too_long.insert(data, Value::Bytes(vec![1, 2, 3, 4, 5]));
    let error = encode_plan(&plan, &too_long, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
    assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);
}

fn nested_source() -> &'static str {
    r#"syntax = "proto3";
package pn;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pn.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 header = 1 [(codec.BITS) = 8];
  Inner inner = 2 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn fixed_nested_message_call_has_its_own_frame_and_returns_to_parent() {
    let (bytes, plan) = authoring_plan(nested_source());
    let outer = plan.contract.message("pn.Outer").unwrap();
    let inner = plan.contract.message("pn.Inner").unwrap();
    let (header, child_field) = (outer.fields[0].id, outer.fields[1].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(header),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAB
        }))
    );
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x12
        }))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x34
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 36);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        3
    );
    assert_eq!(
        decoded
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_224 + 128
    );
    assert_eq!(decoded.budget.live().get(Dimension::PeakLiveBytes), 0);
    assert_eq!(
        decoded.budget.high_water().get(Dimension::PeakLiveBytes),
        4_352
    );

    let mut input = EncodeInput::new();
    input.insert(header, Value::uint(8, 0xAB).unwrap());
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        3
    );
    assert_eq!(encoded.budget.live().get(Dimension::PeakLiveBytes), 0);
    let _ = child_field;
}

fn rv02_source() -> &'static str {
    r#"syntax = "proto3";
package prv;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prv.Root" };
message Root {
  option (codec.SEQUENCE) = true;
  uint32 prefix = 1 [(codec.BITS) = 8];
  Parent parent = 2 [(codec.FRAME) = { FIXED: 32 UNIT: BITS }];
}
message Parent {
  option (codec.SEQUENCE) = true;
  uint32 header = 1 [(codec.BITS) = 16];
  Child child = 2 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
}
message Child {
  option (codec.SEQUENCE) = true;
  uint32 first = 1 [(codec.BITS) = 8];
  uint32 at = 2 [(codec.BITS) = 8, (codec.LAYOUT).AT_BIT = 8];
}
"#
}

#[test]
fn rv02_at_bit_asserts_against_the_child_origin() {
    let (bytes, plan) = authoring_plan(rv02_source());
    let root_message = plan.contract.message("prv.Root").unwrap();
    let parent_message = plan.contract.message("prv.Parent").unwrap();
    let child_message = plan.contract.message("prv.Child").unwrap();
    let (prefix, parent) = (root_message.fields[0].id, root_message.fields[1].id);
    let (header, child) = (parent_message.fields[0].id, parent_message.fields[1].id);
    let (first, at) = (child_message.fields[0].id, child_message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA, 0x12, 0x34, 0x56, 0x78], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(prefix),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    assert_eq!(
        fields.get(header),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0x1234
        }))
    );
    assert_eq!(
        fields.get(first),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x56
        }))
    );
    assert_eq!(
        fields.get(at),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x78
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 59);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        5
    );
    assert_eq!(
        decoded
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_224 + 128 + 128
    );
    assert_eq!(
        decoded.budget.high_water().get(Dimension::PeakLiveBytes),
        4_224 + 128 + 128
    );

    let mut input = EncodeInput::new();
    input.insert(prefix, Value::uint(8, 0xAA).unwrap());
    input.insert(header, Value::uint(16, 0x1234).unwrap());
    input.insert(first, Value::uint(8, 0x56).unwrap());
    input.insert(at, Value::uint(8, 0x78).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA, 0x12, 0x34, 0x56, 0x78]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 66);
    let _ = (parent, child);
}

fn rv02_child_source() -> &'static str {
    r#"syntax = "proto3";
package prvc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prvc.Child" };
message Child {
  option (codec.SEQUENCE) = true;
  uint32 first = 1 [(codec.BITS) = 8];
  uint32 at = 2 [(codec.BITS) = 8, (codec.LAYOUT).AT_BIT = 8];
}
"#
}

#[test]
fn rv02_same_child_plan_reuses_two_frame_origins() {
    let (bytes, plan) = authoring_plan(rv02_child_source());
    let child = plan.contract.message("prvc.Child").unwrap();
    let (first, at) = (child.fields[0].id, child.fields[1].id);
    let limits = roomy_call(bytes.len());
    let mut input = EncodeInput::new();
    input.insert(first, Value::uint(8, 0x56).unwrap());
    input.insert(at, Value::uint(8, 0x78).unwrap());

    let low = decode_plan_in_region(
        &plan,
        &[0x00, 0x00, 0x00, 0x56, 0x78],
        Region::new(BitPos(24), BitPos(40)).unwrap(),
        limits,
    )
    .unwrap();
    assert_eq!(low.end, BitOffset(40));
    let Value::Message { fields, .. } = &low.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(first),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x56
        }))
    );
    assert_eq!(
        fields.get(at),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x78
        }))
    );
    let low_encoded = encode_plan_at(&plan, &input, BitPos(24), limits).unwrap();
    assert_eq!(low_encoded.extent, BitOffset(40));
    assert_eq!(low_encoded.bytes.len(), 5);
    assert_eq!(&low_encoded.bytes[3..], &[0x56, 0x78]);

    let high = decode_plan_in_region(
        &plan,
        &[0, 0, 0, 0, 0, 0, 0x56, 0x78],
        Region::new(BitPos(48), BitPos(64)).unwrap(),
        limits,
    )
    .unwrap();
    assert_eq!(high.end, BitOffset(64));
    let Value::Message { fields, .. } = &high.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(at),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x78
        }))
    );
    let high_encoded = encode_plan_at(&plan, &input, BitPos(48), limits).unwrap();
    assert_eq!(high_encoded.extent, BitOffset(64));
    assert_eq!(high_encoded.bytes.len(), 8);
    assert_eq!(&high_encoded.bytes[6..], &[0x56, 0x78]);
}

fn prefixed_message_source() -> &'static str {
    r#"syntax = "proto3";
package ppm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".ppm.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Inner inner = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn prefixed_nested_message_reads_length_and_enters_child_frame() {
    let (bytes, plan) = authoring_plan(prefixed_message_source());
    let outer = plan.contract.message("ppm.Outer").unwrap();
    let inner = plan.contract.message("ppm.Inner").unwrap();
    let child_field = outer.fields[0].id;
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x12
        }))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x34
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 35);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        3
    );
    assert_eq!(
        decoded
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_224 + 128
    );
    assert_eq!(decoded.budget.live().get(Dimension::PeakLiveBytes), 0);

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x12, 0x34]);
    assert_eq!(encoded.extent, BitOffset(24));
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 39);
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        3
    );

    let error = decode_plan(&plan, &[0x01, 0x12, 0x34], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 13);
    let _ = child_field;
}

fn span_subset_source() -> &'static str {
    r#"syntax = "proto3";
package ps;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".ps.Span" };
message Span {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  bytes body = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#
}

#[test]
fn derive_measure_octets_asserts_owned_span_and_derives_on_send() {
    let (bytes, plan) = authoring_plan(span_subset_source());
    let message = plan.contract.message("ps.Span").unwrap();
    let (n, body) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(n),
        Some(&Presence::Present(Value::UInt { width: 8, value: 3 }))
    );
    assert_eq!(
        fields.get(body),
        Some(&Presence::Present(Value::Bytes(vec![0x12, 0x34])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        4
    );

    let mut derived = EncodeInput::new();
    derived.insert(body, Value::Bytes(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &derived, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x02, 0x12, 0x34]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 27);
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        4
    );

    let mut stale = EncodeInput::new();
    stale.insert(n, Value::uint(8, 2).unwrap());
    stale.insert(body, Value::Bytes(vec![0x12, 0x34]));
    let error = encode_plan(&plan, &stale, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);

    let error = decode_plan(&plan, &[0x02, 0x02, 0x12, 0x34], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 24);

    let error = decode_plan(&plan, &[0x03, 0x05, 0x12, 0x34], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 21);
}

fn span_case_source() -> &'static str {
    r#"syntax = "proto3";
package psc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psc.SpanCase" };
message SpanCase {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  uint32 body = 2 [(codec.BITS) = 8, (codec.FRAME) = { PREFIX_BITS: 8 IGNORE_SUFFIX: true }];
}
"#
}

#[test]
fn span_case_af2_accepts_rejects_and_derives_assertions() {
    let (bytes, plan) = authoring_plan(span_case_source());
    let message = plan.contract.message("psc.SpanCase").unwrap();
    let (n, body) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x07, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(n),
        Some(&Presence::Present(Value::UInt { width: 8, value: 3 }))
    );
    assert_eq!(
        fields.get(body),
        Some(&Presence::Present(Value::UInt { width: 8, value: 7 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 32);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        4
    );

    let error = decode_plan(&plan, &[0x02, 0x02, 0x07, 0xFF], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 31);

    let decoded = decode_plan(&plan, &[0x02, 0x01, 0x07], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 31);

    let error = decode_plan(&plan, &[0x03], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);

    let error = decode_plan(&plan, &[0x02, 0x02, 0x07], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 21);

    let mut input = EncodeInput::new();
    input.insert(body, Value::uint(8, 7).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x07]);
    assert_eq!(encoded.extent, BitOffset(24));
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 33);

    let mut stale = EncodeInput::new();
    stale.insert(n, Value::uint(8, 3).unwrap());
    stale.insert(body, Value::uint(8, 7).unwrap());
    let error = encode_plan(&plan, &stale, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
}

fn ordered_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package pbo;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pbo.Order" };
message Order {
  option (codec.SEQUENCE) = true;
  uint32 little = 1 [(codec.BITS) = 16, (codec.LAYOUT) = { LITTLE_ENDIAN: true }];
  uint32 lsb = 2 [(codec.BITS) = 5, (codec.LAYOUT) = { LSB_FIRST: true }];
  uint32 spare = 3 [(codec.BITS) = 3];
}
"#
}

#[test]
fn c1_little_endian_and_lsb_first_use_wire_orders() {
    let (bytes, plan) = authoring_plan(ordered_scalar_source());
    let message = plan.contract.message("pbo.Order").unwrap();
    let (little, lsb, spare) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x34, 0x12, 0x68], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(little),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0x1234
        }))
    );
    assert_eq!(
        fields.get(lsb),
        Some(&Presence::Present(Value::UInt {
            width: 5,
            value: 22
        }))
    );
    assert_eq!(
        fields.get(spare),
        Some(&Presence::Present(Value::UInt { width: 3, value: 0 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 31);
    assert_eq!(
        decoded.budget.usage().get(Dimension::InputOctetsConsumed),
        3
    );

    let mut input = EncodeInput::new();
    input.insert(little, Value::uint(16, 0x1234).unwrap());
    input.insert(lsb, Value::uint(5, 22).unwrap());
    input.insert(spare, Value::uint(3, 0).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x34, 0x12, 0x68]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 35);
    assert_eq!(
        encoded.budget.usage().get(Dimension::OutputOctetsWritten),
        3
    );

    let invalid = compile_authoring(
        r#"syntax = "proto3";
package pbi;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pbi.Bad" };
message Bad {
  option (codec.SEQUENCE) = true;
  uint32 x = 1 [(codec.BITS) = 5, (codec.LAYOUT) = { LITTLE_ENDIAN: true }];
}
"#,
    );
    let mut store = PlanStore::default();
    let error = store
        .load(
            "bad.pb",
            &invalid,
            roomy_limits(invalid.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

fn span_case_no_ignore_source() -> &'static str {
    r#"syntax = "proto3";
package psc2;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psc2.SpanCase" };
message SpanCase {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  uint32 body = 2 [(codec.BITS) = 8, (codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#
}

#[test]
fn span_case_without_ignore_suffix_rejects_tail_before_assertion() {
    let (bytes, plan) = authoring_plan(span_case_no_ignore_source());
    let message = plan.contract.message("psc2.SpanCase").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0x01, 0x07], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let error = decode_plan(&plan, &[0x02, 0x02, 0x07, 0xFF], limits).unwrap_err();
    assert_eq!(error.code, Code::TrailingInput);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 29);
    let mut input = EncodeInput::new();
    input.insert(body, Value::uint(8, 7).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x07]);
}

fn inline_choice_source(bit_offset: u32) -> String {
    format!(
        r#"syntax = "proto3";
package pic;
import "core/options.proto";
option (codec.PROFILE) = {{ VERSION: "RC1" ROOT: ".pic.Shared" }};
message Shared {{
  option (codec.SEQUENCE) = true;
  oneof body {{
    option (codec.CHOICE) = {{ BIT_OFFSET: {bit_offset} BIT_WIDTH: 4 }};
    uint32 a = 1 [(codec.CASE) = 10, (codec.BITS) = 8];
    uint32 b = 2 [(codec.CASE) = 11, (codec.BITS) = 8];
  }}
  uint32 next = 3 [(codec.BITS) = 8];
}}
"#
    )
}

#[test]
fn c4_inline_choice_selects_one_arm_and_derives_selected_bits() {
    let source = inline_choice_source(0);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pic.Shared").unwrap();
    let (a, b, next) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    for (wire, chosen, other, value, decode_steps) in [
        ([0xAF, 0x42], a, b, 175u64, 27),
        ([0xB2, 0x42], b, a, 178u64, 28),
    ] {
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(16));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(chosen),
            Some(&Presence::Present(Value::UInt { width: 8, value }))
        );
        assert_eq!(fields.get(other), None);
        assert_eq!(
            fields.get(next),
            Some(&Presence::Present(Value::UInt {
                width: 8,
                value: 0x42
            }))
        );
        assert_eq!(
            decoded.budget.usage().get(Dimension::EvaluationSteps),
            decode_steps
        );
        assert_eq!(
            decoded.budget.usage().get(Dimension::InputOctetsConsumed),
            2
        );

        let mut input = EncodeInput::new();
        input.insert(chosen, Value::uint(8, value).unwrap());
        input.insert(next, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire.to_vec());
        assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 26);
        assert_eq!(
            encoded.budget.usage().get(Dimension::OutputOctetsWritten),
            2
        );
    }
}

#[test]
fn c4_inline_choice_rejects_invalid_selection_supply_and_key_bits() {
    let source = inline_choice_source(0);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pic.Shared").unwrap();
    let (a, b, next) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let error = decode_plan(&plan, &[0xCF, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 10);

    let mut missing = EncodeInput::new();
    missing.insert(next, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(0)));

    let mut both = EncodeInput::new();
    both.insert(a, Value::uint(8, 0xAF).unwrap());
    both.insert(b, Value::uint(8, 0xB2).unwrap());
    both.insert(next, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &both, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));

    let mut stale = EncodeInput::new();
    stale.insert(a, Value::uint(8, 0x3F).unwrap());
    stale.insert(next, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &stale, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));

    let mut out_of_range = EncodeInput::new();
    out_of_range.insert(
        b,
        Value::UInt {
            width: 8,
            value: 0x100,
        },
    );
    out_of_range.insert(next, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &out_of_range, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
}

#[test]
fn c4_inline_choice_selects_at_bit_offset_inside_arm_word() {
    let source = inline_choice_source(2);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pic.Shared").unwrap();
    let b = message.fields[1].id;
    let next = message.fields[2].id;
    let limits = roomy_call(bytes.len());
    let wire = [0x2C, 0x42];

    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x2C
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(b, Value::uint(8, 0x2C).unwrap());
    input.insert(next, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire.to_vec());

    let mut stale = EncodeInput::new();
    stale.insert(b, Value::uint(8, 0x28).unwrap());
    stale.insert(next, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &stale, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
}

fn inline_choice_variant(choice: &str, arms: &str) -> String {
    format!(
        r#"syntax = "proto3";
package picr;
import "core/options.proto";
option (codec.PROFILE) = {{ VERSION: "RC1" ROOT: ".picr.Shared" }};
message Shared {{
  option (codec.SEQUENCE) = true;
  oneof body {{
    option (codec.CHOICE) = {{ {choice} }};
    {arms}
  }}
  uint32 next = 9 [(codec.BITS) = 8];
}}
"#
    )
}

#[test]
fn c4_inline_choice_rejects_unsupported_shapes_at_load() {
    let cases = [
        (
            inline_choice_variant(
                r#"TABLE: "units" KEY: { REF: "key" }"#,
                r#"uint32 a = 1 [(codec.CASE) = 10, (codec.BITS) = 8];
    uint32 b = 2 [(codec.CASE) = 11, (codec.BITS) = 8];"#,
            ),
            Code::UnresolvedReference,
        ),
        (
            inline_choice_variant(
                "BIT_OFFSET: 0 BIT_WIDTH: 4 PREFIX_BITS: 4",
                r#"uint32 a = 1 [(codec.CASE) = 10, (codec.BITS) = 8];
    uint32 b = 2 [(codec.CASE) = 11, (codec.BITS) = 8];"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            inline_choice_variant(
                "BIT_OFFSET: 0 BIT_WIDTH: 4",
                r#"uint32 a = 1 [(codec.CASE) = 10, (codec.BITS) = 8];
    uint32 b = 2 [(codec.CASE) = 11, (codec.BITS) = 16];"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            inline_choice_variant(
                "BIT_OFFSET: 0 BIT_WIDTH: 4",
                r#"uint32 a = 1 [(codec.CASE) = 10, (codec.BITS) = 8];
    uint32 b = 2 [(codec.CASE) = 10, (codec.BITS) = 8];"#,
            ),
            Code::InvalidSource,
        ),
        (
            inline_choice_variant(
                "BIT_OFFSET: 0 BIT_WIDTH: 4",
                r#"uint32 a = 1 [(codec.BITS) = 8];
    uint32 b = 2 [(codec.CASE) = 11, (codec.BITS) = 8];"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn guarded_scalar_source() -> String {
    r#"syntax = "proto3";
package pgd;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgd.Guarded" };
message Guarded {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 3, (codec.LAYOUT).GROUP_BITS = 8];
  uint32 flags = 2 [(codec.BITS) = 5];
  optional uint32 extra = 3 [(codec.BITS) = 8, (codec.WHEN) = { SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
"#
    .to_string()
}

#[test]
fn c5_direct_guard_controls_presence_without_consuming_when_false() {
    let source = guarded_scalar_source();
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(
        fields.get(flags),
        Some(&Presence::Present(Value::UInt { width: 5, value: 1 }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let decoded = decode_plan(&plan, &[0x23, 0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(kind),
        Some(&Presence::Present(Value::UInt { width: 3, value: 1 }))
    );
    assert_eq!(
        fields.get(flags),
        Some(&Presence::Present(Value::UInt { width: 5, value: 3 }))
    );
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::UInt { width: 8, value: 0 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 36);

    let mut absent = EncodeInput::new();
    absent.insert(kind, Value::uint(3, 0).unwrap());
    absent.insert(flags, Value::uint(5, 1).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 31);

    let mut explicit_zero = EncodeInput::new();
    explicit_zero.insert(kind, Value::uint(3, 1).unwrap());
    explicit_zero.insert(flags, Value::uint(5, 3).unwrap());
    explicit_zero.insert(extra, Value::uint(8, 0).unwrap());
    explicit_zero.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &explicit_zero, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);
}

#[test]
fn c5_direct_guard_rejects_wrong_supply_and_truncation() {
    let source = guarded_scalar_source();
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let mut forbidden = EncodeInput::new();
    forbidden.insert(kind, Value::uint(3, 0).unwrap());
    forbidden.insert(flags, Value::uint(5, 1).unwrap());
    forbidden.insert(extra, Value::uint(8, 0).unwrap());
    forbidden.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &forbidden, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);

    let mut missing = EncodeInput::new();
    missing.insert(kind, Value::uint(3, 1).unwrap());
    missing.insert(flags, Value::uint(5, 3).unwrap());
    missing.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);

    let error = decode_plan(&plan, &[0x23], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);
    assert_eq!(error.bit, Some(BitOffset(8)));
}

#[test]
fn c5_direct_guard_rejects_unsupported_conditions_at_load() {
    let base = guarded_scalar_source();
    let receive = "RECEIVE: { OP: EQ ARG: { REF: \"flags\" } ARG: { U: 3 } }";
    let cases = [
        (
            base.replace("OP: EQ", "OP: IF"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                r#"OP: EQ ARG: { REF: "flags" } ARG: { U: 3 }"#,
                r#"OP: IF ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } ARG: { REF: "flags" } ARG: { REF: "flags" }"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("REF: \"flags\"", "REF: \"tail\""),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(receive, ""),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                r#"SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }"#,
                r#"SEND: { PRESENT: "tail" }"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn table_unit_source() -> &'static str {
    r#"syntax = "proto3";
package ptc;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ptc.UnitCase"
  SET: {
    NAME: "units" WIDTH: 8
    ROW: { ID: "zero" KEY: 0 ACTION: EMPTY }
    ROW: { ID: "data" KEY: 1 MEMBER: 2 }
    ROW: { ID: "legacy" KEY: 2 ACTION: EMPTY RECEIVE_ONLY: true }
  }
};
message UnitCase {
  option (codec.SEQUENCE) = true;
  optional uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "units" KEY: { REF: "key" } };
    uint32 value = 2 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_table_choice_empty_explicit_zero_and_receive_only() {
    let (bytes, plan) = authoring_plan(table_unit_source());
    let message = plan.contract.message("ptc.UnitCase").unwrap();
    let (key, value) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(key),
        Some(&Presence::Present(Value::UInt { width: 8, value: 0 }))
    );
    assert_eq!(fields.get(value), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 16);

    let decoded = decode_plan(&plan, &[0x01, 0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt { width: 8, value: 0 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);

    let decoded = decode_plan(&plan, &[0x02], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(value), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 18);

    let mut empty = EncodeInput::new();
    empty.insert(key, Value::uint(8, 0).unwrap());
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 20);

    let mut data = EncodeInput::new();
    data.insert(key, Value::uint(8, 1).unwrap());
    data.insert(value, Value::uint(8, 0).unwrap());
    let encoded = encode_plan(&plan, &data, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x00]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 30);
}

#[test]
fn c4_table_choice_rejects_unknown_keys_and_invalid_supply() {
    let (bytes, plan) = authoring_plan(table_unit_source());
    let message = plan.contract.message("ptc.UnitCase").unwrap();
    let (key, value) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let error = decode_plan(&plan, &[0x03], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 17);

    let error = decode_plan(&plan, &[0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 17);

    let mut receive_only = EncodeInput::new();
    receive_only.insert(key, Value::uint(8, 2).unwrap());
    let error = encode_plan(&plan, &receive_only, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 10);

    let mut empty_with_value = EncodeInput::new();
    empty_with_value.insert(key, Value::uint(8, 0).unwrap());
    empty_with_value.insert(value, Value::uint(8, 0).unwrap());
    let error = encode_plan(&plan, &empty_with_value, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);

    let mut missing = EncodeInput::new();
    missing.insert(key, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);

    let mut unknown = EncodeInput::new();
    unknown.insert(key, Value::uint(8, 3).unwrap());
    let error = encode_plan(&plan, &unknown, limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 10);
}

#[test]
fn c4_table_choice_rejects_unsupported_table_shapes_at_load() {
    let base = table_unit_source();
    let cases = [
        (
            base.replace("TABLE: \"units\"", "TABLE: \"missing\""),
            Code::UnresolvedReference,
        ),
        (
            base.replace("KEY: 1 MEMBER: 2", "KEY: 0 MEMBER: 2"),
            Code::InvalidSource,
        ),
        (
            base.replace("MEMBER: 2", "MEMBER: 9"),
            Code::UnresolvedReference,
        ),
        (
            base.replace(
                "ROW: { ID: \"legacy\" KEY: 2 ACTION: EMPTY RECEIVE_ONLY: true }",
                "ROW: { ID: \"legacy\" KEY: 2 ACTION: EMPTY RECEIVE_ONLY: true FRAME: { PREFIX_BITS: 8 } }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("NAME: \"units\" WIDTH: 8", "NAME: \"units\" WIDTH: 4"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "option (codec.CHOICE) = { TABLE: \"units\" KEY: { REF: \"key\" } };",
                "option (codec.CHOICE) = { TABLE: \"units\" KEY: { REF: \"key\" } BIT_WIDTH: 4 };",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "ROW: { ID: \"legacy\" KEY: 2 ACTION: EMPTY RECEIVE_ONLY: true }",
                "ROW: { ID: \"other\" OTHERWISE: true KEY: 2 ACTION: EMPTY }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "ROW: { ID: \"legacy\" KEY: 2 ACTION: EMPTY RECEIVE_ONLY: true }",
                "ROW: { ID: \"other\" OTHERWISE: true ACTION: EMPTY } ROW: { ID: \"other2\" OTHERWISE: true ACTION: EMPTY }",
            ),
            Code::InvalidSource,
        ),
        (
            base.replace(
                "ROW: { ID: \"legacy\" KEY: 2 ACTION: EMPTY RECEIVE_ONLY: true }",
                "ROW: { ID: \"legacy\" KEY: 2 ACTION: SKIP }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "ROW: { ID: \"data\" KEY: 1 MEMBER: 2 }",
                "ROW: { ID: \"data\" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 UNIT: BITS } }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn table_complement_source() -> String {
    table_unit_source().replace(
        "ROW: { ID: \"legacy\" KEY: 2 ACTION: EMPTY RECEIVE_ONLY: true }",
        "ROW: { ID: \"other\" OTHERWISE: true ACTION: EMPTY }",
    )
}

#[test]
fn c4_table_otherwise_completes_unmatched_keys_without_extra_probe() {
    let source = table_complement_source();
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("ptc.UnitCase").unwrap();
    let (key, value) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(key),
        Some(&Presence::Present(Value::UInt { width: 8, value: 2 }))
    );
    assert_eq!(fields.get(value), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 17);

    let mut complement = EncodeInput::new();
    complement.insert(key, Value::uint(8, 2).unwrap());
    let encoded = encode_plan(&plan, &complement, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 21);

    let mut with_value = EncodeInput::new();
    with_value.insert(key, Value::uint(8, 2).unwrap());
    with_value.insert(value, Value::uint(8, 0).unwrap());
    let error = encode_plan(&plan, &with_value, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

#[test]
fn c4_table_otherwise_value_arm_selects_only_after_a_complete_fact_key_miss() {
    let source = r#"syntax = "proto3";
package ptcv;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ptcv.ComplementValue"
  SET: {
    NAME: "values" WIDTH: 8
    ROW: { ID: "one" KEY: 1 MEMBER: 2 }
    ROW: { ID: "other" OTHERWISE: true MEMBER: 3 }
  }
};
message ComplementValue {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "values" KEY: { REF: "key" } };
    uint32 known = 2 [(codec.BITS) = 8];
    uint32 fallback = 3 [(codec.BITS) = 8];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("ptcv.ComplementValue").unwrap();
    let (key, known, fallback) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xAA], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(known),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    assert_eq!(fields.get(fallback), None);

    let decoded = decode_plan(&plan, &[0x02, 0xBB], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(known), None);
    assert_eq!(
        fields.get(fallback),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xBB
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(fallback, Value::uint(8, 0xBB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xBB]);

    let mut crossed = EncodeInput::new();
    crossed.insert(key, Value::uint(8, 1).unwrap());
    crossed.insert(fallback, Value::uint(8, 0xBB).unwrap());
    let error = encode_plan(&plan, &crossed, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    let mut reverse_crossed = EncodeInput::new();
    reverse_crossed.insert(key, Value::uint(8, 2).unwrap());
    reverse_crossed.insert(known, Value::uint(8, 0xAA).unwrap());
    let error = encode_plan(&plan, &reverse_crossed, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
}

fn table_priority_source() -> &'static str {
    r#"syntax = "proto3";
package ptp;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ptp.PriorityCase"
  SET: {
    NAME: "prio" WIDTH: 8
    ROW: { ID: "wide" KEY: 160 MASK: 240 PRIORITY: 20 MEMBER: 2 }
    ROW: { ID: "exact" KEY: 163 PRIORITY: 10 MEMBER: 3 }
  }
};
message PriorityCase {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "prio" KEY: { REF: "key" } };
    uint32 a = 2 [(codec.BITS) = 8];
    uint32 b = 3 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_table_priority_orders_masked_rows_before_send_and_receive_choice() {
    let (bytes, plan) = authoring_plan(table_priority_source());
    let message = plan.contract.message("ptp.PriorityCase").unwrap();
    let (key, a, b) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xA3, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(a), None);
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);

    let decoded = decode_plan(&plan, &[0xA4, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    assert_eq!(fields.get(b), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);

    let mut exact = EncodeInput::new();
    exact.insert(key, Value::uint(8, 163).unwrap());
    exact.insert(b, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &exact, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA3, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);

    let mut wide = EncodeInput::new();
    wide.insert(key, Value::uint(8, 164).unwrap());
    wide.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &wide, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA4, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 30);

    let mut conflict = EncodeInput::new();
    conflict.insert(key, Value::uint(8, 163).unwrap());
    conflict.insert(a, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &conflict, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);

    let error = decode_plan(&plan, &[0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 16);
}

#[test]
fn c4_table_priority_and_masks_reject_invalid_load_shapes() {
    let base = table_priority_source();
    let cases = [
        (
            base.replace("KEY: 163 PRIORITY: 10", "KEY: 163"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("PRIORITY: 20", "PRIORITY: 10"),
            Code::InvalidSource,
        ),
        (
            base.replace(" PRIORITY: 20", "")
                .replace(" PRIORITY: 10", ""),
            Code::InvalidSource,
        ),
        (
            base.replace("KEY: 160 MASK: 240", "KEY: 161 MASK: 240"),
            Code::InvalidSource,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn check_pair_source() -> &'static str {
    r#"syntax = "proto3";
package pch;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pch.Pair" };
message Pair {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "equal" TEST_EXPR: { OP: EQ ARG: { REF: "a" } ARG: { REF: "b" } } };
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_exit_check_runs_after_tail_and_preserves_paid_failure() {
    let (bytes, plan) = authoring_plan(check_pair_source());
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xA3, 0xA3], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xA3
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);

    let error = decode_plan(&plan, &[0xA3, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.path, "pch.Pair.CHECK[equal]");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 25);

    let mut good = EncodeInput::new();
    good.insert(a, Value::uint(8, 0xA3).unwrap());
    good.insert(b, Value::uint(8, 0xA3).unwrap());
    let encoded = encode_plan(&plan, &good, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA3, 0xA3]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let mut bad = EncodeInput::new();
    bad.insert(a, Value::uint(8, 0xA3).unwrap());
    bad.insert(b, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.path, "pch.Pair.CHECK[equal]");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

fn check_phase_source(phase: &str) -> String {
    format!(
        r#"syntax = "proto3";
package pcp;
import "core/options.proto";
option (codec.PROFILE) = {{ VERSION: "RC1" ROOT: ".pcp.Value" }};
message Value {{
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {{ ID: "send_only" PHASE: {phase} TEST_EXPR: {{ OP: EQ ARG: {{ REF: "value" }} ARG: {{ U: 3 }} }} }};
  uint32 value = 1 [(codec.BITS) = 8];
}}
"#
    )
}

#[test]
fn c2_exit_check_honors_send_and_receive_phases() {
    for (phase, decode_rejects) in [("SEND", false), ("RECEIVE", true)] {
        let source = check_phase_source(phase);
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("pcp.Value").unwrap();
        let value = message.fields[0].id;
        let limits = roomy_call(bytes.len());

        if decode_rejects {
            let error = decode_plan(&plan, &[0x04], limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            assert_eq!(error.bit, Some(BitOffset(8)));
            assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 15);
            let decoded = decode_plan(&plan, &[0x03], limits).unwrap();
            assert_eq!(decoded.end, BitOffset(8));
            assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 15);
        } else {
            let decoded = decode_plan(&plan, &[0x04], limits).unwrap();
            assert_eq!(decoded.end, BitOffset(8));
            assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 13);
        }

        let mut input = EncodeInput::new();
        input.insert(value, Value::uint(8, 4).unwrap());
        let result = encode_plan(&plan, &input, limits);
        if decode_rejects {
            let encoded = result.unwrap();
            assert_eq!(encoded.bytes, vec![0x04]);
            assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 15);
        } else {
            let error = result.unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            assert_eq!(error.bit, Some(BitOffset(8)));
            assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
        }
    }
}

#[test]
fn c2_exit_check_rejects_unsupported_shapes_at_load() {
    let base = check_pair_source();
    let equal = r#"option (codec.CHECK) = { ID: "equal" TEST_EXPR: { OP: EQ ARG: { REF: "a" } ARG: { REF: "b" } } };"#;
    let cases = [
        (
            base.replace("OP: EQ", "OP: IF"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
                r#"OP: IF ARG: { OP: EQ ARG: { REF: "a" } ARG: { U: 1 } } ARG: { REF: "a" } ARG: { REF: "b" }"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
                r#"OP: IF ARG: { REF: "a" } ARG: { OP: EQ ARG: { REF: "a" } ARG: { U: 1 } } ARG: { OP: EQ ARG: { REF: "a" } ARG: { U: 2 } }"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
                r#"OP: IF ARG: { OP: EQ ARG: { REF: "a" } ARG: { U: 1 } } ARG: { OP: EQ ARG: { REF: "a" } ARG: { U: 1 } } ARG: { REF: "b" }"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
                r#"OP: IF ARG: { REF: "a" } ARG: { REF: "a" } ARG: { REF: "b" }"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                r#"ARG: { REF: "b" }"#,
                r#"ARG: { U: 256 }"#,
            ),
            Code::InvalidSource,
        ),
        (
            base.replace(
                "uint32 b = 2 [(codec.BITS) = 8];",
                "sint32 b = 2 [(codec.BITS) = 8];",
            ),
            Code::InvalidSource,
        ),
        (
            base.replace(
                equal,
                r#"option (codec.CHECK) = { ID: "equal" KIND: AT_MOST_ONE TEST_EXPR: { OP: EQ ARG: { REF: "a" } ARG: { REF: "b" } } };"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                equal,
                r#"option (codec.CHECK) = { ID: "equal" TEST_EXPR: { OP: EQ ARG: { REF: "a" } ARG: { REF: "b" } } SLOT: "a" };"#,
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                equal,
                &format!("{equal}\n  {equal}").replace("option (codec.CHECK) = ", "option (codec.CHECK) = "),
            ),
            Code::InvalidSource,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn at_most_one_source() -> &'static str {
    r#"syntax = "proto3";
package patm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".patm.AtMost" };
message AtMost {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "at_most_one" KIND: AT_MOST_ONE SLOT: "extra" SLOT: "a"
  };
  uint32 flags = 1 [(codec.BITS) = 8];
  optional uint32 extra = 2 [(codec.BITS) = 8, (codec.WHEN) = { SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } }];
  oneof body {
    option (codec.CHOICE) = { BIT_OFFSET: 0 BIT_WIDTH: 4 };
    uint32 a = 3 [(codec.CASE) = 10, (codec.BITS) = 8];
    uint32 b = 4 [(codec.CASE) = 11, (codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c2_at_most_one_presence_check_runs_at_exit_in_both_directions() {
    let (bytes, plan) = authoring_plan(at_most_one_source());
    let message = plan.contract.message("patm.AtMost").unwrap();
    let (flags, extra, a) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xAF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAF
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 33);

    let error = decode_plan(&plan, &[0x03, 0x00, 0xAF], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.path, "patm.AtMost.CHECK[at_most_one]");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 42);

    let mut pass = EncodeInput::new();
    pass.insert(flags, Value::uint(8, 1).unwrap());
    pass.insert(a, Value::uint(8, 0xAF).unwrap());
    let encoded = encode_plan(&plan, &pass, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAF]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 32);

    let mut fail = EncodeInput::new();
    fail.insert(flags, Value::uint(8, 3).unwrap());
    fail.insert(extra, Value::uint(8, 0).unwrap());
    fail.insert(a, Value::uint(8, 0xAF).unwrap());
    let error = encode_plan(&plan, &fail, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.path, "patm.AtMost.CHECK[at_most_one]");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
}

#[test]
fn c2_at_most_one_rejects_bad_slot_sets_at_load() {
    let base = at_most_one_source();
    let check = r#"option (codec.CHECK) = {
    ID: "at_most_one" KIND: AT_MOST_ONE SLOT: "extra" SLOT: "a"
  };"#;
    let cases = [
        (
            base.replace(check, r#"option (codec.CHECK) = { ID: "at_most_one" KIND: AT_MOST_ONE SLOT: "extra" SLOT: "extra" };"#),
            Code::InvalidSource,
        ),
        (
            base.replace(check, r#"option (codec.CHECK) = { ID: "at_most_one" KIND: AT_MOST_ONE SLOT: "extra" SLOT: "missing" };"#),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(check, r#"option (codec.CHECK) = { ID: "at_most_one" KIND: AT_MOST_ONE SLOT: "extra" SLOT: "a" TEST_EXPR: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } };"#),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

#[test]
fn c2_at_most_one_admits_empty_and_single_slot_sets() {
    let source = r#"syntax = "proto3";
package pats;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pats.AtMostSmall" };
message AtMostSmall {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "empty" KIND: AT_MOST_ONE };
  option (codec.CHECK) = { ID: "one" KIND: AT_MOST_ONE SLOT: "flags" };
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 tail = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pats.AtMostSmall").unwrap();
    let (flags, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x05, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 25);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 5).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x05, 0x42]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 28);

    let baseline = source.replace(
        "  option (codec.CHECK) = { ID: \"empty\" KIND: AT_MOST_ONE };\n  option (codec.CHECK) = { ID: \"one\" KIND: AT_MOST_ONE SLOT: \"flags\" };\n",
        "",
    );
    let (base_bytes, base_plan) = authoring_plan(&baseline);
    let limits = roomy_call(base_bytes.len());
    let decoded = decode_plan(&base_plan, &[0x05, 0x42], limits).unwrap();
    let baseline_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(baseline_decode_steps, 22);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 5).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&base_plan, &input, limits).unwrap();
    let baseline_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(baseline_encode_steps, 25);
}

fn directional_guard_source() -> String {
    guarded_scalar_source().replace(
        "RECEIVE: { OP: EQ ARG: { REF: \"flags\" } ARG: { U: 3 } }",
        "RECEIVE: { OP: EQ ARG: { REF: \"flags\" } ARG: { U: 1 } }",
    )
}

#[test]
fn c5_direction_specific_guards_use_receive_on_decode_and_send_on_encode() {
    let source = directional_guard_source();
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x55, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x55
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 36);

    let decoded = decode_plan(&plan, &[0x03, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let mut send_absent = EncodeInput::new();
    send_absent.insert(kind, Value::uint(3, 0).unwrap());
    send_absent.insert(flags, Value::uint(5, 1).unwrap());
    send_absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &send_absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 31);

    let mut send_present = EncodeInput::new();
    send_present.insert(kind, Value::uint(3, 1).unwrap());
    send_present.insert(flags, Value::uint(5, 3).unwrap());
    send_present.insert(extra, Value::uint(8, 0x55).unwrap());
    send_present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &send_present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x55, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);

    let mut forbidden = EncodeInput::new();
    forbidden.insert(kind, Value::uint(3, 0).unwrap());
    forbidden.insert(flags, Value::uint(5, 1).unwrap());
    forbidden.insert(extra, Value::uint(8, 0).unwrap());
    forbidden.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &forbidden, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);

    let mut missing = EncodeInput::new();
    missing.insert(kind, Value::uint(3, 1).unwrap());
    missing.insert(flags, Value::uint(5, 3).unwrap());
    missing.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

fn guarded_bytes_source() -> &'static str {
    r#"syntax = "proto3";
package pgb;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgb.GuardedBytes" };
message GuardedBytes {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  bytes body = 2 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 1 MAX: 4 },
    (codec.FRAME).PREFIX_BITS = 8,
    (codec.WHEN) = { SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }
                     RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } } }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_guarded_bytes_execute_prefixed_octet_child_only_when_present() {
    let (bytes, plan) = authoring_plan(guarded_bytes_source());
    let message = plan.contract.message("pgb.GuardedBytes").unwrap();
    let (flags, body, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x12, 0x34, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(body),
        Some(&Presence::Present(Value::Bytes(vec![0x12, 0x34])))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 37);

    let decoded = decode_plan(&plan, &[0x03, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(body), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);

    let mut send_absent = EncodeInput::new();
    send_absent.insert(flags, Value::uint(8, 1).unwrap());
    send_absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &send_absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let mut send_present = EncodeInput::new();
    send_present.insert(flags, Value::uint(8, 3).unwrap());
    send_present.insert(body, Value::Bytes(vec![0x12, 0x34]));
    send_present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &send_present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x02, 0x12, 0x34, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);

    let mut forbidden = EncodeInput::new();
    forbidden.insert(flags, Value::uint(8, 1).unwrap());
    forbidden.insert(body, Value::Bytes(vec![0x12]));
    forbidden.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &forbidden, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);

    let mut missing = EncodeInput::new();
    missing.insert(flags, Value::uint(8, 3).unwrap());
    missing.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
}

fn constrained_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package pcs;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pcs.Constrained" };
message Constrained {
  option (codec.SEQUENCE) = true;
  uint32 exact = 1 [(codec.BITS) = 8, (codec.INTEGER).UNSIGNED_VALUE = 5];
  uint32 limited = 2 [(codec.BITS) = 8, (codec.INTEGER).UNSIGNED_RANGE = { MAX: 7 }];
  sint32 signed = 3 [(codec.BITS) = 8, (codec.INTEGER).SIGNED_RANGE = { MIN: -2 MAX: 2 }];
  bool enabled = 4 [(codec.BITS) = 1, (codec.BOOLEAN).VALUE = true];
  uint32 tail = 5 [(codec.BITS) = 7];
}
"#
}

#[test]
fn c1_integer_and_boolean_constraints_validate_both_directions() {
    let (bytes, plan) = authoring_plan(constrained_scalar_source());
    let message = plan.contract.message("pcs.Constrained").unwrap();
    let (exact, limited, signed, enabled, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
        message.fields[4].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x05, 0x07, 0xFE, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(exact),
        Some(&Presence::Present(Value::UInt { width: 8, value: 5 }))
    );
    assert_eq!(
        fields.get(limited),
        Some(&Presence::Present(Value::UInt { width: 8, value: 7 }))
    );
    assert_eq!(
        fields.get(signed),
        Some(&Presence::Present(Value::SInt {
            width: 8,
            value: -2
        }))
    );
    assert_eq!(
        fields.get(enabled),
        Some(&Presence::Present(Value::Bool(true)))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 7,
            value: 0x7F
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 41);

    for (wire, code, bit, steps) in [
        (
            [0x06, 0x07, 0xFE, 0xFF],
            Code::InvalidStructuredValue,
            0,
            12,
        ),
        (
            [0x05, 0x08, 0xFE, 0xFF],
            Code::InvalidStructuredValue,
            8,
            21,
        ),
        (
            [0x05, 0x07, 0x03, 0xFF],
            Code::InvalidStructuredValue,
            16,
            30,
        ),
        (
            [0x05, 0x07, 0xFE, 0x7F],
            Code::InvalidStructuredValue,
            24,
            32,
        ),
    ] {
        let error = decode_plan(&plan, &wire, limits).unwrap_err();
        assert_eq!(error.code, code);
        assert_eq!(error.bit, Some(BitOffset(bit)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), steps);
    }

    let mut good = EncodeInput::new();
    good.insert(exact, Value::uint(8, 5).unwrap());
    good.insert(limited, Value::uint(8, 7).unwrap());
    good.insert(signed, Value::sint(8, -2).unwrap());
    good.insert(enabled, Value::Bool(true));
    good.insert(tail, Value::uint(7, 0x7F).unwrap());
    let encoded = encode_plan(&plan, &good, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x05, 0x07, 0xFE, 0xFF]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 47);

    for (field, value, bit, steps) in [
        (exact, Value::uint(8, 6).unwrap(), 0, 4),
        (limited, Value::uint(8, 8).unwrap(), 8, 13),
        (signed, Value::sint(8, 3).unwrap(), 16, 22),
        (enabled, Value::Bool(false), 24, 31),
    ] {
        let mut input = good.clone();
        input.insert(field, value);
        let error = encode_plan(&plan, &input, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidStructuredValue);
        assert_eq!(error.bit, Some(BitOffset(bit)));
        assert!(
            error.budget.usage().get(Dimension::EvaluationSteps) > 0
                && error.budget.usage().get(Dimension::EvaluationSteps) <= steps
        );
    }
}

#[test]
fn c1_integer_and_boolean_constraints_reject_bad_load_shapes() {
    let base = constrained_scalar_source();
    let cases = [
        (
            base.replace(
                "UNSIGNED_RANGE = { MAX: 7 }",
                "UNSIGNED_RANGE = { MAX: 256 }",
            ),
            Code::InvalidSource,
        ),
        (
            base.replace("MIN: -2 MAX: 2", "MIN: -200 MAX: 2"),
            Code::InvalidSource,
        ),
        (
            base.replace("MIN: -2 MAX: 2", "MIN: 2 MAX: -2"),
            Code::InvalidSource,
        ),
        (
            base.replace(
                "(codec.INTEGER).UNSIGNED_VALUE = 5",
                "(codec.BOOLEAN).VALUE = true",
            ),
            Code::InvalidSource,
        ),
        (
            base.replace(
                "(codec.BOOLEAN).VALUE = true",
                "(codec.INTEGER).UNSIGNED_VALUE = 1",
            ),
            Code::InvalidSource,
        ),
        (
            base.replace(
                "(codec.INTEGER).UNSIGNED_VALUE = 5",
                "(codec.INTEGER).UNSIGNED_VALUE = 5, (codec.BOOLEAN).VALUE = false",
            ),
            Code::InvalidSource,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn enum_mapping_source() -> &'static str {
    r#"syntax = "proto3";
package pje;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pje.EnumCase" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message EnumCase {
  option (codec.SEQUENCE) = true;
  Color color = 1 [(codec.BITS) = 4];
  uint32 tail = 2 [(codec.BITS) = 4];
}
"#
}

#[test]
fn c1_enum_requires_reject_unknown_and_explicit_wire_bijection() {
    let (bytes, plan) = authoring_plan(enum_mapping_source());
    let message = plan.contract.message("pje.EnumCase").unwrap();
    let color_id = plan.contract.enum_by_name("pje.Color").unwrap().id;
    let (color, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x5A], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(color),
        Some(&Presence::Present(Value::Enum {
            enum_id: color_id,
            number: 1
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 4,
            value: 0x0A
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 14);

    let decoded = decode_plan(&plan, &[0x7A], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(color),
        Some(&Presence::Present(Value::Enum {
            enum_id: color_id,
            number: 2
        }))
    );

    let error = decode_plan(&plan, &[0x6A], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);

    let mut input = EncodeInput::new();
    input.insert(
        color,
        Value::Enum {
            enum_id: color_id,
            number: 1,
        },
    );
    input.insert(tail, Value::uint(4, 0x0A).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x5A]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 17);

    let mut unknown = EncodeInput::new();
    unknown.insert(
        color,
        Value::Enum {
            enum_id: color_id,
            number: 99,
        },
    );
    unknown.insert(tail, Value::uint(4, 0x0A).unwrap());
    let error = encode_plan(&plan, &unknown, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
}

#[test]
fn c1_enum_rejects_missing_policy_mapping_and_range_at_load() {
    let base = enum_mapping_source();
    let cases = [
        (
            base.replace(
                "  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };\n",
                "",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("  GREEN = 2 [(codec.WIRE_VALUE) = 7];", "  GREEN = 2;"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "RED = 1 [(codec.WIRE_VALUE) = 5]",
                "RED = 1 [(codec.WIRE_VALUE) = 16]",
            ),
            Code::InvalidSource,
        ),
        (
            base.replace(
                "GREEN = 2 [(codec.WIRE_VALUE) = 7]",
                "GREEN = 2 [(codec.WIRE_VALUE) = 5]",
            ),
            Code::InvalidSource,
        ),
        (
            base.replace("Color color = 1 [(codec.BITS) = 4]", "Color color = 1"),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn fixed_bits_source() -> &'static str {
    r#"syntax = "proto3";
package pbs;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pbs.BitsCase" };
message BitsCase {
  option (codec.SEQUENCE) = true;
  bytes bits = 1 [(codec.BIT_STRING).SIZE.FIXED = 3];
}
"#
}

#[test]
fn c1_fixed_bit_string_checks_length_and_low_padding_bits() {
    let (bytes, plan) = authoring_plan(fixed_bits_source());
    let message = plan.contract.message("pbs.BitsCase").unwrap();
    let bits = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xA0], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(bits),
        Some(&Presence::Present(Value::Bits {
            length: 3,
            bytes: vec![0xA0]
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 6);

    let error = decode_plan(&plan, &[0xA1], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);

    let mut input = EncodeInput::new();
    input.insert(
        bits,
        Value::Bits {
            length: 3,
            bytes: vec![0xA0],
        },
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA0]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 8);

    for (value, steps) in [
        (
            Value::Bits {
                length: 3,
                bytes: vec![0xA1],
            },
            4,
        ),
        (
            Value::Bits {
                length: 2,
                bytes: vec![0xA0],
            },
            4,
        ),
        (Value::Bytes(vec![0xA0]), 4),
    ] {
        let mut bad = EncodeInput::new();
        bad.insert(bits, value);
        let error = encode_plan(&plan, &bad, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidStructuredValue);
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), steps);
    }
}

#[test]
fn c1_fixed_bit_string_rejects_unsupported_shapes_at_load() {
    let base = fixed_bits_source();
    let cases = [
        (
            base.replace(
                "(codec.BIT_STRING).SIZE.FIXED = 3",
                "(codec.BIT_STRING).SIZE.RANGE = { MIN: 1 MAX: 8 }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "bytes bits = 1 [(codec.BIT_STRING).SIZE.FIXED = 3];",
                "uint32 bits = 1 [(codec.BIT_STRING).SIZE.FIXED = 3];",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("SIZE.FIXED = 3", "SIZE.FIXED = 0"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "(codec.BIT_STRING).SIZE.FIXED = 3",
                "(codec.BIT_STRING).SIZE.FIXED = 3, (codec.OCTET_STRING).SIZE.FIXED = 1",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn guarded_message_source() -> &'static str {
    r#"syntax = "proto3";
package pgm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgm.GuardedMessage" };
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
message GuardedMessage {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  Inner child = 2 [(codec.FRAME).PREFIX_BITS = 8,
    (codec.WHEN) = { SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }
                     RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } } }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_guarded_message_child_runs_only_when_direction_present() {
    let (bytes, plan) = authoring_plan(guarded_message_source());
    let root = plan.contract.message("pgm.GuardedMessage").unwrap();
    let inner = plan.contract.message("pgm.Inner").unwrap();
    let (flags, tail) = (root.fields[0].id, root.fields[2].id);
    let value = inner.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x01, 0x55, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 47);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x55
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );

    let decoded = decode_plan(&plan, &[0x03, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(value), None);

    let mut send_absent = EncodeInput::new();
    send_absent.insert(flags, Value::uint(8, 1).unwrap());
    send_absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &send_absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let mut send_present = EncodeInput::new();
    send_present.insert(flags, Value::uint(8, 3).unwrap());
    send_present.insert(value, Value::uint(8, 0x55).unwrap());
    send_present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &send_present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x01, 0x55, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 52);

    let mut forbidden = EncodeInput::new();
    forbidden.insert(flags, Value::uint(8, 1).unwrap());
    forbidden.insert(value, Value::uint(8, 0x55).unwrap());
    forbidden.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &forbidden, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);

    let mut missing = EncodeInput::new();
    missing.insert(flags, Value::uint(8, 3).unwrap());
    missing.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
}

fn known_flags_source() -> &'static str {
    r#"syntax = "proto3";
package pkl;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pkl.FlagsCase" };
message FlagsCase {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "known-flags" PHASE: BOTH KIND: TEST
    TEST_EXPR: { OP: OR
      ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 0 } }
      ARG: { OP: OR
        ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 2 } }
        ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 4 } }
      }
    }
  };
  uint32 flags = 1 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_or_check_short_circuits_and_flattens_nested_or() {
    let (bytes, plan) = authoring_plan(known_flags_source());
    let message = plan.contract.message("pkl.FlagsCase").unwrap();
    let flags = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    for (wire, steps) in [([0x00u8], 15u64), ([0x02], 17), ([0x04], 19)] {
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(8));
        assert_eq!(
            decoded.budget.usage().get(Dimension::EvaluationSteps),
            steps
        );
        let mut input = EncodeInput::new();
        input.insert(flags, Value::uint(8, u64::from(wire[0])).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![wire[0]]);
        assert!(encoded.budget.usage().get(Dimension::EvaluationSteps) >= steps);
    }

    let error = decode_plan(&plan, &[0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 19);
    assert_eq!(error.path, "pkl.FlagsCase.CHECK[known-flags]");

    let mut bad = EncodeInput::new();
    bad.insert(flags, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 11);
}

fn and_check_source() -> &'static str {
    r#"syntax = "proto3";
package pan;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pan.AndCheck" };
message AndCheck {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "and-check" TEST_EXPR: { OP: AND
    ARG: { OP: EQ ARG: { REF: "a" } ARG: { U: 1 } }
    ARG: { OP: EQ ARG: { REF: "b" } ARG: { U: 2 } }
  } };
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_and_check_short_circuits_left_to_right() {
    let (bytes, plan) = authoring_plan(and_check_source());
    let message = plan.contract.message("pan.AndCheck").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 1).unwrap());
    input.insert(b, Value::uint(8, 2).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);

    let error = decode_plan(&plan, &[0x01, 0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);

    let error = decode_plan(&plan, &[0x00, 0x02], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 24);
}

fn not_check_source() -> &'static str {
    r#"syntax = "proto3";
package pnot;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pnot.NotCase" };
message NotCase {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "not-one" TEST_EXPR: { OP: NOT
    ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  } };
  uint32 flags = 1 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_not_check_inverts_one_comparison() {
    let (bytes, plan) = authoring_plan(not_check_source());
    let message = plan.contract.message("pnot.NotCase").unwrap();
    let flags = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 15);
    let error = decode_plan(&plan, &[0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 15);

    let mut good = EncodeInput::new();
    good.insert(flags, Value::uint(8, 2).unwrap());
    let encoded = encode_plan(&plan, &good, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 17);

    let mut bad = EncodeInput::new();
    bad.insert(flags, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
}

fn compound_guard_source() -> &'static str {
    r#"syntax = "proto3";
package pgc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgc.CompoundGuard" };
message CompoundGuard {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  optional uint32 extra = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: OR
      ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }
      ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 4 } }
    }
    RECEIVE: { OP: AND
      ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_compound_guard_short_circuits_and_controls_presence() {
    let (bytes, plan) = authoring_plan(compound_guard_source());
    let message = plan.contract.message("pgc.CompoundGuard").unwrap();
    let (flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x77, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x77
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 36);

    let decoded = decode_plan(&plan, &[0x02, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);

    for (flags_value, steps) in [(3u64, 34usize), (4, 36)] {
        let mut input = EncodeInput::new();
        input.insert(flags, Value::uint(8, flags_value).unwrap());
        input.insert(extra, Value::uint(8, 0x77).unwrap());
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![flags_value as u8, 0x77, 0x42]);
        assert!(encoded.budget.usage().get(Dimension::EvaluationSteps) >= steps as u64);
    }

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 30);

    let mut forbidden = EncodeInput::new();
    forbidden.insert(flags, Value::uint(8, 0).unwrap());
    forbidden.insert(extra, Value::uint(8, 0x77).unwrap());
    forbidden.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &forbidden, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

fn prefixed_table_source() -> &'static str {
    r#"syntax = "proto3";
package ppt;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ppt.PrefixedTable"
  SET: {
    NAME: "prefixed" WIDTH: 8
    ROW: { ID: "a" KEY: 3 MEMBER: 2 }
    ROW: { ID: "b" KEY: 7 MEMBER: 3 }
  }
};
message PrefixedTable {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "prefixed" PREFIX_BITS: 8 };
    uint32 a = 2 [(codec.BITS) = 8];
    uint32 b = 3 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_prefixed_table_reads_key_from_wire_and_inverts_unique_member() {
    let (bytes, plan) = authoring_plan(prefixed_table_source());
    let message = plan.contract.message("ppt.PrefixedTable").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    assert_eq!(fields.get(b), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 23);

    let decoded = decode_plan(&plan, &[0x07, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 24);

    let error = decode_plan(&plan, &[0x09, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);

    let mut first = EncodeInput::new();
    first.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &first, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 26);

    let mut second = EncodeInput::new();
    second.insert(b, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &second, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x07, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let empty = EncodeInput::new();
    let error = encode_plan(&plan, &empty, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);

    let mut both = EncodeInput::new();
    both.insert(a, Value::uint(8, 0x42).unwrap());
    both.insert(b, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &both, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
}

#[test]
fn c4_prefixed_table_rejects_unsupported_shapes_at_load() {
    let base = prefixed_table_source();
    let cases = [
        (
            base.replace(
                "ROW: { ID: \"b\" KEY: 7 MEMBER: 3 }",
                "ROW: { ID: \"b\" KEY: 7 PRIORITY: 1 MEMBER: 3 }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "ROW: { ID: \"b\" KEY: 7 MEMBER: 3 }",
                "ROW: { ID: \"b\" KEY: 7 MEMBER: 2 }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "ROW: { ID: \"b\" KEY: 7 MEMBER: 3 }",
                "ROW: { ID: \"other\" OTHERWISE: true MEMBER: 3 }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "option (codec.CHOICE) = { TABLE: \"prefixed\" PREFIX_BITS: 8 };",
                "option (codec.CHOICE) = { TABLE: \"prefixed\" PREFIX_BITS: 8 KEY: { REF: \"a\" } };",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("PREFIX_BITS: 8 };", "PREFIX_BITS: 7 };"),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn prefix_skip_source() -> &'static str {
    r#"syntax = "proto3";
package pps;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pps.PrefixSkip"
  SET: {
    NAME: "skipframes" WIDTH: 8
    ROW: { ID: "a" KEY: 3 MEMBER: 2 }
    ROW: { ID: "skip4" KEY: 4 ACTION: SKIP FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "other" OTHERWISE: true ACTION: SKIP FRAME: { PREFIX_BITS: 8 } }
  }
};
message PrefixSkip {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "skipframes" PREFIX_BITS: 8 };
    uint32 a = 2 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_prefix_table_skip_row_consumes_only_its_framed_span() {
    let (bytes, plan) = authoring_plan(prefix_skip_source());
    let message = plan.contract.message("pps.PrefixSkip").unwrap();
    let a = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 23);

    for wire in [vec![0x04, 0x01, 0xF0], vec![0x09, 0x01, 0xF0]] {
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(24));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(fields.get(a), None);
        assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 32);
    }

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 26);
}

fn fact_skip_source() -> &'static str {
    r#"syntax = "proto3";
package pfs;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pfs.FactSkip"
  SET: {
    NAME: "skiptable" WIDTH: 8
    ROW: { ID: "skip" KEY: 1 ACTION: SKIP FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "data" KEY: 2 MEMBER: 2 }
  }
};
message FactSkip {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "skiptable" KEY: { REF: "key" } };
    uint32 value = 2 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_fact_table_skip_row_decodes_but_has_no_send_inverse() {
    let (bytes, plan) = authoring_plan(fact_skip_source());
    let message = plan.contract.message("pfs.FactSkip").unwrap();
    let (key, value) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x01, 0xF0], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(value), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 33);

    let decoded = decode_plan(&plan, &[0x02, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );

    let mut good = EncodeInput::new();
    good.insert(key, Value::uint(8, 2).unwrap());
    good.insert(value, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &good, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x42]);

    let mut skip = EncodeInput::new();
    skip.insert(key, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &skip, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);
}

fn framed_value_source() -> &'static str {
    r#"syntax = "proto3";
package pfv;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pfv.FramedValue"
  SET: {
    NAME: "framed" WIDTH: 8
    ROW: { ID: "data" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
message FramedValue {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "framed" KEY: { REF: "key" } };
    uint32 value = 2 [(codec.BITS) = 16];
  }
}
"#
}

#[test]
fn c4_value_row_frame_checks_static_octet_length_before_arm() {
    let (bytes, plan) = authoring_plan(framed_value_source());
    let message = plan.contract.message("pfv.FramedValue").unwrap();
    let (key, value) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0x1234
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 42);

    let error = decode_plan(&plan, &[0x01, 0x01, 0x12, 0x34], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 24);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(value, Value::uint(16, 0x1234).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x12, 0x34]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 46);
}

#[test]
fn c4_value_row_frame_rejects_unrepresentable_static_lengths_at_load() {
    let base = framed_value_source();
    let cases = [
        (
            base.replace("(codec.BITS) = 16", "(codec.BITS) = 12"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("FRAME: { PREFIX_BITS: 8 }", "FRAME: { PREFIX_BITS: 1 }"),
            Code::InvalidSource,
        ),
        (
            base.replace("FRAME: { PREFIX_BITS: 8 }", "FRAME: { PREFIX_BITS: 0 }"),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn repeated_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package prs;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prs.RepeatCase" };
message RepeatCase {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4
  }];
  uint32 tail = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c6_count_prefixed_repeated_scalar_decodes_and_encodes() {
    let (bytes, plan) = authoring_plan(repeated_scalar_source());
    let message = plan.contract.message("prs.RepeatCase").unwrap();
    let (values, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x33
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 40);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let decoded = decode_plan(&plan, &[0x00, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: Vec::new()
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 22);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 0);

    let error = decode_plan(&plan, &[0x05, 0x11], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);

    let error = decode_plan(&plan, &[0x02, 0x11], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 22);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11, 0x22, 0x33]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 43);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let mut empty = EncodeInput::new();
    empty.insert(values, Value::repeated(values, Vec::new()));
    empty.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x33]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 25);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 0);

    let mut excess = EncodeInput::new();
    excess.insert(
        values,
        Value::repeated(
            values,
            (0..5).map(|value| Value::uint(8, value).unwrap()).collect(),
        ),
    );
    excess.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &excess, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
}

#[test]
fn c6_repeated_scalar_rejects_unsupported_forms_at_load() {
    let base = repeated_scalar_source();
    let cases = [
        (
            base.replace(" COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4", " COUNT: { PREFIX_BITS: 64 }"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("COUNT: { PREFIX_BITS: 8 }", "COUNT: { FIELD_REF: \"tail\" }"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4",
                "MARKER: { WIDTH: 8 VALUE: 255 PARENT: true } MAX_PHYSICAL: 4",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "(codec.BITS) = 8, (codec.SEQUENCE_OF)",
                "(codec.BITS) = 8, (codec.INTEGER).SIGNED_RANGE = { MIN: -2 MAX: 2 }, (codec.SEQUENCE_OF)",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "repeated uint32 values = 1 [(codec.BITS) = 8,",
                "repeated uint32 values = 1 [",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn marker_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package prm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prm.MarkerCase" };
message MarkerCase {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    MARKER: { WIDTH: 16 VALUE: 65535 } MAX_PHYSICAL: 3
  }];
}
"#
}

#[test]
fn c6_marker_windows_terminate_and_guard_against_early_matches() {
    let (bytes, plan) = authoring_plan(marker_scalar_source());
    let message = plan.contract.message("prm.MarkerCase").unwrap();
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x11, 0x22, 0xFF, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 87);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let decoded = decode_plan(&plan, &[0xFF, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: Vec::new()
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 37);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 0);

    let error = decode_plan(&plan, &[0x11, 0x22, 0x33, 0xAA, 0xBB], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 95);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 3);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0x22, 0xFF, 0xFF]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 89);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let mut empty = EncodeInput::new();
    empty.insert(values, Value::repeated(values, Vec::new()));
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xFF, 0xFF]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 39);

    let mut early = EncodeInput::new();
    early.insert(
        values,
        Value::repeated(values, vec![Value::uint(8, 0xFF).unwrap()]),
    );
    let error = encode_plan(&plan, &early, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 20);

    let mut late = EncodeInput::new();
    late.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0xFF).unwrap()],
        ),
    );
    let error = encode_plan(&plan, &late, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 36);
}

#[test]
fn c6_marker_rejects_bad_marker_shapes_at_load() {
    let base = marker_scalar_source();
    let cases = [
        (
            base.replace(
                "WIDTH: 16 VALUE: 65535",
                "WIDTH: 16 VALUE: 65535 PARENT: true",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("WIDTH: 16 VALUE: 65535", "VALUE: 65535"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("WIDTH: 16 VALUE: 65535", "WIDTH: 16"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("WIDTH: 16 VALUE: 65535", "WIDTH: 16 VALUE: 65536"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(" MAX_PHYSICAL: 3", ""),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn end_repeated_source() -> &'static str {
    r#"syntax = "proto3";
package pre;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pre.EndCase" };
message EndCase {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    END: true MAX_PHYSICAL: 3
  }];
}
"#
}

#[test]
fn c6_end_termination_consumes_exact_region_with_positive_progress() {
    let (bytes, plan) = authoring_plan(end_repeated_source());
    let message = plan.contract.message("pre.EndCase").unwrap();
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![
                Value::uint(8, 0x11).unwrap(),
                Value::uint(8, 0x22).unwrap(),
                Value::uint(8, 0x33).unwrap()
            ]
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 32);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 3);

    let decoded = decode_plan(&plan, &[], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(0));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: Vec::new()
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 5);

    let error = decode_plan(&plan, &[0x11, 0x22, 0x33, 0x44], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 31);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 3);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::uint(8, 0x11).unwrap(),
                Value::uint(8, 0x22).unwrap(),
                Value::uint(8, 0x33).unwrap(),
            ],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0x22, 0x33]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 34);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 3);

    let mut empty = EncodeInput::new();
    empty.insert(values, Value::repeated(values, Vec::new()));
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert!(encoded.bytes.is_empty());
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 7);

    let mut excess = EncodeInput::new();
    excess.insert(
        values,
        Value::repeated(
            values,
            (0..4).map(|value| Value::uint(8, value).unwrap()).collect(),
        ),
    );
    let error = encode_plan(&plan, &excess, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
}

#[test]
fn c6_end_termination_rejects_bad_shapes_at_load() {
    let base = end_repeated_source();
    let cases = [
        (
            base.replace("END: true", "END: false"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(" END: true MAX_PHYSICAL: 3", " END: true"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "  }];\n}\n",
                "  }];\n  uint32 tail = 2 [(codec.BITS) = 8];\n}\n",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn parent_marker_source() -> &'static str {
    r#"syntax = "proto3";
package prp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prp.ParentMarkerCase" };
message ParentMarkerCase {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    MARKER: { WIDTH: 16 VALUE: 65535 PARENT: true } MAX_PHYSICAL: 3
  }];
  uint32 end = 2 [(codec.BITS) = 16, (codec.INTEGER).UNSIGNED_VALUE = 65535];
}
"#
}

#[test]
fn c6_parent_marker_hands_the_marker_to_its_successor() {
    let (bytes, plan) = authoring_plan(parent_marker_source());
    let message = plan.contract.message("prp.ParentMarkerCase").unwrap();
    let (values, end) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x11, 0x22, 0xFF, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );
    assert_eq!(
        fields.get(end),
        Some(&Presence::Present(Value::uint(16, 0xFFFF).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 88);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let decoded = decode_plan(&plan, &[0xFF, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: Vec::new()
        }))
    );
    assert_eq!(
        fields.get(end),
        Some(&Presence::Present(Value::uint(16, 0xFFFF).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 38);

    let error = decode_plan(&plan, &[0x11, 0x22, 0x33, 0xAA, 0xBB], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 95);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 3);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    input.insert(end, Value::uint(16, 0xFFFF).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0x22, 0xFF, 0xFF]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 91);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let mut empty = EncodeInput::new();
    empty.insert(values, Value::repeated(values, Vec::new()));
    empty.insert(end, Value::uint(16, 0xFFFF).unwrap());
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xFF, 0xFF]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);

    let mut early = EncodeInput::new();
    early.insert(end, Value::uint(16, 0xFFFF).unwrap());
    early.insert(
        values,
        Value::repeated(values, vec![Value::uint(8, 0xFF).unwrap()]),
    );
    let error = encode_plan(&plan, &early, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 20);

    let mut late = EncodeInput::new();
    late.insert(end, Value::uint(16, 0xFFFF).unwrap());
    late.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0xFF).unwrap()],
        ),
    );
    let error = encode_plan(&plan, &late, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 36);

    let mut wrong_successor = EncodeInput::new();
    wrong_successor.insert(values, Value::repeated(values, Vec::new()));
    wrong_successor.insert(end, Value::uint(16, 0xFFFE).unwrap());
    let error = encode_plan(&plan, &wrong_successor, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
}

#[test]
fn c6_parent_marker_requires_a_matching_fixed_successor_at_load() {
    let base = parent_marker_source();
    let cases = [
        (
            base.replace("UNSIGNED_VALUE = 65535", "UNSIGNED_VALUE = 65534"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(", (codec.INTEGER).UNSIGNED_VALUE = 65535", ""),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("(codec.BITS) = 16", "(codec.BITS) = 24"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "  uint32 end = 2 [(codec.BITS) = 16, (codec.INTEGER).UNSIGNED_VALUE = 65535];\n",
                "",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn fixed_count_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package prf;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prf.FixedCase" };
message FixedCase {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF).COUNT.FIXED = 2];
  uint32 tail = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c6_fixed_count_repeated_scalar_decodes_and_encodes_exact_items() {
    let (bytes, plan) = authoring_plan(fixed_count_scalar_source());
    let message = plan.contract.message("prf.FixedCase").unwrap();
    let (values, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::uint(8, 0x33).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 32);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let error = decode_plan(&plan, &[0x11], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 2);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0x22, 0x33]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 35);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);

    for items in [1usize, 3] {
        let mut wrong = EncodeInput::new();
        wrong.insert(
            values,
            Value::repeated(
                values,
                (0..items)
                    .map(|value| Value::uint(8, value as u64).unwrap())
                    .collect(),
            ),
        );
        wrong.insert(tail, Value::uint(8, 0x33).unwrap());
        let error = encode_plan(&plan, &wrong, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidStructuredValue);
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
    }
}

#[test]
fn c6_fixed_count_rejects_bad_shapes_and_conflicting_max_at_load() {
    let base = fixed_count_scalar_source();
    let allowed = base.replace(
        "(codec.SEQUENCE_OF).COUNT.FIXED = 2",
        "(codec.SEQUENCE_OF) = { COUNT: { FIXED: 2 } MAX_PHYSICAL: 3 }",
    );
    let bytes = compile_authoring(&allowed);
    PlanStore::default()
        .load(
            "allowed.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let cases = [
        (
            base.replace(
                "(codec.SEQUENCE_OF).COUNT.FIXED = 2",
                "(codec.SEQUENCE_OF) = { COUNT: { FIXED: 0 } SIZE: { FIXED: 1 } }",
            ),
            Code::ContradictoryOption,
        ),
        (
            base.replace(
                "(codec.SEQUENCE_OF).COUNT.FIXED = 2",
                "(codec.SEQUENCE_OF) = { COUNT: { FIXED: 2 } MAX_PHYSICAL: 1 }",
            ),
            Code::ContradictoryOption,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn fixed_count_nested_source() -> &'static str {
    r#"syntax = "proto3";
package prn;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prn.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 header = 1 [(codec.BITS) = 8];
  Inner inner = 2 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  repeated uint32 xs = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF).COUNT.FIXED = 2];
}
"#
}

#[test]
fn c6_fixed_count_list_inside_a_fixed_nested_body() {
    let bytes = compile_authoring(fixed_count_nested_source());
    let plan = PlanStore::default()
        .load(
            "fixed-nested.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let outer = plan.contract.message("prn.Outer").unwrap();
    let inner = plan.contract.message("prn.Inner").unwrap();
    let (header, xs) = (outer.fields[0].id, inner.fields[0].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAB, 0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(header),
        Some(&Presence::Present(Value::uint(8, 0xAB).unwrap()))
    );
    assert_eq!(
        fields.get(xs),
        Some(&Presence::Present(Value::Repeated {
            field: xs,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(header, Value::uint(8, 0xAB).unwrap());
    input.insert(
        xs,
        Value::repeated(
            xs,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x11, 0x22]);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let mut short = EncodeInput::new();
    short.insert(header, Value::uint(8, 0xAB).unwrap());
    short.insert(xs, Value::repeated(xs, vec![Value::uint(8, 0x11).unwrap()]));
    let error = encode_plan(&plan, &short, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
}

fn referenced_count_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package prr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prr.RefCase" };
message RefCase {
  option (codec.SEQUENCE) = true;
  uint32 count = 1 [(codec.BITS) = 8];
  repeated uint32 values = 2 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { FIELD_REF: "count" } MAX_PHYSICAL: 4
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c6_field_ref_count_reads_and_asserts_an_earlier_unsigned_scalar() {
    let (bytes, plan) = authoring_plan(referenced_count_scalar_source());
    let message = plan.contract.message("prr.RefCase").unwrap();
    let (count_field, values, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(count_field),
        Some(&Presence::Present(Value::uint(8, 2).unwrap()))
    );
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::uint(8, 0x33).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 41);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let error = decode_plan(&plan, &[0x05], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 13);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 0);

    let mut input = EncodeInput::new();
    input.insert(count_field, Value::uint(8, 2).unwrap());
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11, 0x22, 0x33]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 45);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let mut mismatch = EncodeInput::new();
    mismatch.insert(count_field, Value::uint(8, 3).unwrap());
    mismatch.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    mismatch.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);
}

#[test]
fn c6_field_ref_count_rejects_unavailable_and_non_integer_references_at_load() {
    let base = referenced_count_scalar_source();
    let cases = [
        (
            base.replace("FIELD_REF: \"count\"", "FIELD_REF: \"tail\""),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "uint32 count = 1 [(codec.BITS) = 8];",
                "bool count = 1 [(codec.BITS) = 1];",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "uint32 count = 1 [(codec.BITS) = 8];",
                "bytes count = 1 [(codec.OCTET_STRING).SIZE.FIXED = 1];",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn sized_count_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package prz;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prz.SizedCase" };
message SizedCase {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 SIZE: { RANGE: { MIN: 1 MAX: 2 } }
  }];
  uint32 tail = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c6_size_constraint_bounds_counted_scalar_lists_before_iteration() {
    let (bytes, plan) = authoring_plan(sized_count_scalar_source());
    let message = plan.contract.message("prz.SizedCase").unwrap();
    let (values, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 40);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);

    for input in [&[0x00u8, 0x33][..], &[0x03, 0x11, 0x22, 0x33][..]] {
        let error = decode_plan(&plan, input, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidCount);
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);
        assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 0);
    }

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11, 0x22, 0x33]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 43);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);

    for items in [0usize, 3] {
        let mut wrong = EncodeInput::new();
        wrong.insert(
            values,
            Value::repeated(
                values,
                (0..items)
                    .map(|value| Value::uint(8, value as u64).unwrap())
                    .collect(),
            ),
        );
        wrong.insert(tail, Value::uint(8, 0x33).unwrap());
        let error = encode_plan(&plan, &wrong, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidCount);
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
        assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 0);
    }
}

#[test]
fn c6_size_constraint_rejects_bad_and_conflicting_shapes_at_load() {
    let base = sized_count_scalar_source();
    let fixed = base.replace("SIZE: { RANGE: { MIN: 1 MAX: 2 } }", "SIZE: { FIXED: 2 }");
    let bytes = compile_authoring(&fixed);
    PlanStore::default()
        .load(
            "fixed-size.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let cases = [
        (
            base.replace(
                "SIZE: { RANGE: { MIN: 1 MAX: 2 } }",
                "SIZE: { RANGE: { MIN: 3 MAX: 2 } }",
            ),
            Code::InvalidSource,
        ),
        (
            fixed_count_scalar_source().replace(
                "(codec.SEQUENCE_OF).COUNT.FIXED = 2",
                "(codec.SEQUENCE_OF) = { COUNT: { FIXED: 1 } SIZE: { FIXED: 2 } }",
            ),
            Code::ContradictoryOption,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn sized_marker_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package przm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".przm.SizedMarker" };
message SizedMarker {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    MARKER: { WIDTH: 16 VALUE: 65535 } MAX_PHYSICAL: 3 SIZE: { RANGE: { MIN: 1 MAX: 2 } }
  }];
}
"#
}

fn sized_end_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package prza;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prza.SizedEnd" };
message SizedEnd {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    END: true MAX_PHYSICAL: 3 SIZE: { RANGE: { MIN: 1 MAX: 2 } }
  }];
}
"#
}

#[test]
fn c6_size_bounds_marker_and_end_lists_after_termination() {
    let (bytes, marker_plan) = authoring_plan(sized_marker_scalar_source());
    let marker_message = marker_plan.contract.message("przm.SizedMarker").unwrap();
    let marker_values = marker_message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&marker_plan, &[0x11, 0xFF, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(marker_values),
        Some(&Presence::Present(Value::Repeated {
            field: marker_values,
            items: vec![Value::uint(8, 0x11).unwrap()]
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 62);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 1);

    let error = decode_plan(&marker_plan, &[0xFF, 0xFF], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 36);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 0);

    let error = decode_plan(&marker_plan, &[0x11, 0x22, 0x33, 0xFF, 0xFF], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(40)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 111);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 3);

    let mut input = EncodeInput::new();
    input.insert(
        marker_values,
        Value::repeated(marker_values, vec![Value::uint(8, 0x11).unwrap()]),
    );
    let encoded = encode_plan(&marker_plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0xFF, 0xFF]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 64);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 1);

    for items in [0usize, 3] {
        let mut wrong = EncodeInput::new();
        wrong.insert(
            marker_values,
            Value::repeated(
                marker_values,
                (0..items)
                    .map(|value| Value::uint(8, value as u64).unwrap())
                    .collect(),
            ),
        );
        let error = encode_plan(&marker_plan, &wrong, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidCount);
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
        assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 0);
    }

    let (bytes, end_plan) = authoring_plan(sized_end_scalar_source());
    let end_message = end_plan.contract.message("prza.SizedEnd").unwrap();
    let end_values = end_message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&end_plan, &[0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(end_values),
        Some(&Presence::Present(Value::Repeated {
            field: end_values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 23);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let error = decode_plan(&end_plan, &[], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 0);

    let error = decode_plan(&end_plan, &[0x11, 0x22, 0x33], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 31);
    assert_eq!(error.budget.usage().get(Dimension::RepeatInstances), 3);

    let mut input = EncodeInput::new();
    input.insert(
        end_values,
        Value::repeated(
            end_values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    let encoded = encode_plan(&end_plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0x22]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 25);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);
}

fn followed_by_list_source() -> &'static str {
    r#"syntax = "proto3";
package pord;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pord.Ordered" };
message Ordered {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "follow" KIND: FOLLOWED_BY SLOT: "xs" A: 1 B: 2 };
  repeated uint32 xs = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4
  }];
}
"#
}

fn adjacent_pair_list_source() -> &'static str {
    r#"syntax = "proto3";
package pord;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pord.Ordered" };
message Ordered {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "adjacent" KIND: ADJACENT_PAIRS SLOT: "xs" A: 1 B: 2 PHYSICAL: true
  };
  repeated uint32 xs = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4
  }];
}
"#
}

#[test]
fn c2_followed_by_and_adjacent_pairs_check_repeated_scalar_keys() {
    let (bytes, plan) = authoring_plan(followed_by_list_source());
    let message = plan.contract.message("pord.Ordered").unwrap();
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x01, 0x02, 0x02], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![
                Value::uint(8, 1).unwrap(),
                Value::uint(8, 2).unwrap(),
                Value::uint(8, 2).unwrap()
            ]
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 44);

    let error = decode_plan(&plan, &[0x02, 0x01, 0x03], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 34);
    assert_eq!(error.path, "pord.Ordered.CHECK[follow]");

    let error = decode_plan(&plan, &[0x02, 0x02, 0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 34);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::uint(8, 1).unwrap(),
                Value::uint(8, 2).unwrap(),
                Value::uint(8, 2).unwrap(),
            ],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x01, 0x02, 0x02]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 46);

    let mut bad = EncodeInput::new();
    bad.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 1).unwrap(), Value::uint(8, 3).unwrap()],
        ),
    );
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 10);

    let (bytes, plan) = authoring_plan(adjacent_pair_list_source());
    let message = plan.contract.message("pord.Ordered").unwrap();
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x04, 0x01, 0x02, 0x01, 0x02], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: [1u64, 2, 1, 2]
                .into_iter()
                .map(|value| Value::uint(8, value).unwrap())
                .collect()
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 54);

    let error = decode_plan(&plan, &[0x02, 0x02, 0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 33);
    assert_eq!(error.path, "pord.Ordered.CHECK[adjacent]");

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::uint(8, 1).unwrap(),
                Value::uint(8, 2).unwrap(),
                Value::uint(8, 1).unwrap(),
                Value::uint(8, 2).unwrap(),
            ],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x04, 0x01, 0x02, 0x01, 0x02]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 56);
}

#[test]
fn c2_ordered_list_checks_reject_bad_shapes_at_load() {
    let base = followed_by_list_source();
    let cases = [
        (
            base.replace(" SLOT: \"xs\"", " SLOT: \"xs\" SLOT: \"xs\""),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(" A: 1 B: 2", " B: 2"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(" A: 1 B: 2", " A: 1"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(" A: 1 B: 2", " A: 2 B: 2"),
            Code::InvalidSource,
        ),
        (
            base.replace(" A: 1 B: 2", " A: 256 B: 2"),
            Code::InvalidSource,
        ),
        (
            base.replace(" SLOT: \"xs\"", " SLOT: \"missing\""),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace(
                "SLOT: \"xs\" A: 1 B: 2",
                "SLOT: \"xs\" A: 1 B: 2 TEST_EXPR: { OP: EQ ARG: { U: 1 } ARG: { U: 2 } }",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

#[test]
fn c2_less_than_check_compares_unsigned_scalars() {
    let source = check_pair_source().replace("OP: EQ", "OP: LT");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);

    for input in [[0x02u8, 0x02], [0x03, 0x02]] {
        let error = decode_plan(&plan, &input, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(16)));
        assert_eq!(error.path, "pch.Pair.CHECK[equal]");
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 25);
    }

    let mut good = EncodeInput::new();
    good.insert(a, Value::uint(8, 1).unwrap());
    good.insert(b, Value::uint(8, 2).unwrap());
    let encoded = encode_plan(&plan, &good, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let mut bad = EncodeInput::new();
    bad.insert(a, Value::uint(8, 2).unwrap());
    bad.insert(b, Value::uint(8, 2).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

#[test]
fn c5_less_than_guard_controls_presence_in_both_directions() {
    let source = guarded_scalar_source()
        .replace("OP: EQ", "OP: LT")
        .replace("U: 3", "U: 4");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x23, 0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 36);

    let decoded = decode_plan(&plan, &[0x24, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let mut present = EncodeInput::new();
    present.insert(kind, Value::uint(3, 1).unwrap());
    present.insert(flags, Value::uint(5, 3).unwrap());
    present.insert(extra, Value::uint(8, 0).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);

    let mut absent = EncodeInput::new();
    absent.insert(kind, Value::uint(3, 1).unwrap());
    absent.insert(flags, Value::uint(5, 4).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x24, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 31);
}

fn mixed_check_source() -> &'static str {
    r#"syntax = "proto3";
package pmix;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmix.Mixed" };
message Mixed {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "mix" TEST_EXPR: {
      OP: AND
      ARG: { OP: OR
        ARG: { OP: EQ ARG: { REF: "a" } ARG: { U: 1 } }
        ARG: { OP: EQ ARG: { REF: "b" } ARG: { U: 2 } }
      }
      ARG: { OP: EQ ARG: { REF: "c" } ARG: { U: 3 } }
    }
  };
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
  uint32 c = 3 [(codec.BITS) = 8];
}
"#
}

fn mixed_guard_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package pmg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmg.MixedGuard" };
message MixedGuard {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 3, (codec.LAYOUT).GROUP_BITS = 8];
  uint32 flags = 2 [(codec.BITS) = 5];
  optional uint32 extra = 3 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: AND
      ARG: { OP: OR
        ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }
        ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      }
      ARG: { OP: EQ ARG: { REF: "kind" } ARG: { U: 1 } }
    }
    RECEIVE: { OP: AND
      ARG: { OP: OR
        ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }
        ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      }
      ARG: { OP: EQ ARG: { REF: "kind" } ARG: { U: 1 } }
    }
  }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_mixed_boolean_tree_short_circuits_with_exact_charging() {
    let (bytes, plan) = authoring_plan(mixed_check_source());
    let message = plan.contract.message("pmix.Mixed").unwrap();
    let (a, b, c) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[1, 0, 3], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 35);

    let decoded = decode_plan(&plan, &[2, 2, 3], limits).unwrap();
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 37);

    let error = decode_plan(&plan, &[2, 1, 3], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.path, "pmix.Mixed.CHECK[mix]");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 35);

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 1).unwrap());
    input.insert(b, Value::uint(8, 0).unwrap());
    input.insert(c, Value::uint(8, 3).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![1, 0, 3]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 39);

    let mut bad = EncodeInput::new();
    bad.insert(a, Value::uint(8, 2).unwrap());
    bad.insert(b, Value::uint(8, 1).unwrap());
    bad.insert(c, Value::uint(8, 3).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 11);
}

#[test]
fn c5_mixed_boolean_guard_controls_presence_and_short_circuits() {
    let (bytes, plan) = authoring_plan(mixed_guard_scalar_source());
    let message = plan.contract.message("pmg.MixedGuard").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x23, 0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 38);

    let decoded = decode_plan(&plan, &[0x24, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 29);

    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 31);

    let mut present = EncodeInput::new();
    present.insert(kind, Value::uint(3, 1).unwrap());
    present.insert(flags, Value::uint(5, 3).unwrap());
    present.insert(extra, Value::uint(8, 0).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 43);

    let mut absent = EncodeInput::new();
    absent.insert(kind, Value::uint(3, 1).unwrap());
    absent.insert(flags, Value::uint(5, 4).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x24, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 33);
}

#[test]
fn c4_prefix_table_receive_only_row_decodes_but_cannot_send() {
    let source = prefixed_table_source().replace(
        "ROW: { ID: \"b\" KEY: 7 MEMBER: 3 }",
        "ROW: { ID: \"b\" KEY: 7 MEMBER: 3 RECEIVE_ONLY: true }",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("ppt.PrefixedTable").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x07, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 24);

    let mut first = EncodeInput::new();
    first.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &first, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 26);

    let mut second = EncodeInput::new();
    second.insert(b, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &second, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
}

#[test]
fn c2_cross_width_unsigned_references_compare_after_numeric_promotion() {
    let source = check_pair_source().replace(
        "uint32 b = 2 [(codec.BITS) = 8];",
        "uint32 b = 2 [(codec.BITS) = 16];",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x12, 0x00, 0x12], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x12).unwrap()))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(16, 0x12).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 33);

    let error = decode_plan(&plan, &[0x12, 0x01, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 33);

    let mut equal = EncodeInput::new();
    equal.insert(a, Value::uint(8, 0x12).unwrap());
    equal.insert(b, Value::uint(16, 0x12).unwrap());
    let encoded = encode_plan(&plan, &equal, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x12, 0x00, 0x12]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 36);

    let mut different = EncodeInput::new();
    different.insert(a, Value::uint(8, 0x12).unwrap());
    different.insert(b, Value::uint(16, 0x0100).unwrap());
    let error = encode_plan(&plan, &different, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

fn cross_width_guard_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package pcw;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pcw.CrossGuard" };
message CrossGuard {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 3, (codec.LAYOUT).GROUP_BITS = 8];
  uint32 flags = 2 [(codec.BITS) = 5];
  optional uint32 extra = 3 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: LT ARG: { REF: "flags" } ARG: { REF: "kind" } }
    RECEIVE: { OP: LT ARG: { REF: "flags" } ARG: { REF: "kind" } }
  }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_cross_width_guard_compares_unsigned_fields_after_promotion() {
    let (bytes, plan) = authoring_plan(cross_width_guard_scalar_source());
    let message = plan.contract.message("pcw.CrossGuard").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x41, 0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 37);

    let decoded = decode_plan(&plan, &[0x42, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let mut present = EncodeInput::new();
    present.insert(kind, Value::uint(3, 2).unwrap());
    present.insert(flags, Value::uint(5, 1).unwrap());
    present.insert(extra, Value::uint(8, 0).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x41, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 42);

    let mut absent = EncodeInput::new();
    absent.insert(kind, Value::uint(3, 2).unwrap());
    absent.insert(flags, Value::uint(5, 2).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x42, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 32);
}

fn fixed_zero_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package prz0;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prz0.ZeroCase" };
message ZeroCase {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF).COUNT.FIXED = 0];
}
"#
}

#[test]
fn c6_fixed_zero_count_is_an_explicit_empty_repeated_value() {
    let (bytes, plan) = authoring_plan(fixed_zero_scalar_source());
    let message = plan.contract.message("prz0.ZeroCase").unwrap();
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(0));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: Vec::new()
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 5);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 0);

    let mut input = EncodeInput::new();
    input.insert(values, Value::repeated(values, Vec::new()));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert!(encoded.bytes.is_empty());
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 7);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 0);

    let error = encode_plan(&plan, &EncodeInput::new(), limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(0)));
}

#[test]
fn c6_allow_empty_is_a_no_op_for_positive_width_scalar_elements() {
    for value in ["true", "false"] {
        let source = repeated_scalar_source().replace(
            "COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4",
            &format!("COUNT: {{ PREFIX_BITS: 8 }} MAX_PHYSICAL: 4 ALLOW_EMPTY: {value}"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("prs.RepeatCase").unwrap();
        let values = message.fields[0].id;
        let limits = roomy_call(bytes.len());

        let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22, 0x33], limits).unwrap();
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(values),
            Some(&Presence::Present(Value::Repeated {
                field: values,
                items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
            }))
        );
        assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 40);
        assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);
    }
}

fn prefix_masked_table_source() -> &'static str {
    r#"syntax = "proto3";
package ppm;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ppm.MaskedPrefix"
  SET: {
    NAME: "masked" WIDTH: 8
    ROW: { ID: "a" KEY: 3 MASK: 7 MEMBER: 2 }
    ROW: { ID: "b" KEY: 4 MASK: 7 MEMBER: 3 }
  }
};
message MaskedPrefix {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "masked" PREFIX_BITS: 8 };
    uint32 a = 2 [(codec.BITS) = 8];
    uint32 b = 3 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_prefix_table_masked_rows_select_unique_domains_and_encode_canonically() {
    let (bytes, plan) = authoring_plan(prefix_masked_table_source());
    let message = plan.contract.message("ppm.MaskedPrefix").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x0B, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 23);

    let decoded = decode_plan(&plan, &[0x14, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 24);

    let error = decode_plan(&plan, &[0x05, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(error.bit, Some(BitOffset(0)));

    let mut first = EncodeInput::new();
    first.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &first, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 26);

    let mut second = EncodeInput::new();
    second.insert(b, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &second, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x04, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 27);
}

#[test]
fn c6_size_range_defaults_missing_bounds() {
    let base = sized_count_scalar_source();
    let max_only = base.replace(
        "SIZE: { RANGE: { MIN: 1 MAX: 2 } }",
        "SIZE: { RANGE: { MAX: 2 } }",
    );
    let (bytes, plan) = authoring_plan(&max_only);
    let message = plan.contract.message("prz.SizedCase").unwrap();
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x00, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(values, Vec::new())))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 22);

    let error = decode_plan(&plan, &[0x03, 0x11, 0x22, 0x33], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);

    let min_only = base.replace(
        "SIZE: { RANGE: { MIN: 1 MAX: 2 } }",
        "SIZE: { RANGE: { MIN: 2 } }",
    );
    let (bytes, plan) = authoring_plan(&min_only);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 40);

    let error = decode_plan(&plan, &[0x01, 0x11, 0x33], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);
}

fn multi_key_table_source() -> &'static str {
    r#"syntax = "proto3";
package pmk;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmk.MultiKey"
  SET: {
    NAME: "twokey" WIDTH: 4 WIDTH: 4
    ROW: { ID: "a" KEY: 1 KEY: 2 MEMBER: 3 }
    ROW: { ID: "b" KEY: 3 KEY: 4 MEMBER: 4 }
  }
};
message MultiKey {
  option (codec.SEQUENCE) = true;
  uint32 x = 1 [(codec.BITS) = 4];
  uint32 y = 2 [(codec.BITS) = 4];
  oneof body {
    option (codec.CHOICE) = {
      TABLE: "twokey" KEY: { REF: "x" } KEY: { REF: "y" }
    };
    uint32 a = 3 [(codec.BITS) = 8];
    uint32 b = 4 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_multi_column_ref_key_packs_columns_and_inverts_unique_rows() {
    let (bytes, plan) = authoring_plan(multi_key_table_source());
    let message = plan.contract.message("pmk.MultiKey").unwrap();
    let (x, y, a, b) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x12, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(x),
        Some(&Presence::Present(Value::uint(4, 1).unwrap()))
    );
    assert_eq!(
        fields.get(y),
        Some(&Presence::Present(Value::uint(4, 2).unwrap()))
    );
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let decoded = decode_plan(&plan, &[0x34, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let error = decode_plan(&plan, &[0x56, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 18);

    let mut first = EncodeInput::new();
    first.insert(x, Value::uint(4, 1).unwrap());
    first.insert(y, Value::uint(4, 2).unwrap());
    first.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &first, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x12, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 32);

    let mut second = EncodeInput::new();
    second.insert(x, Value::uint(4, 3).unwrap());
    second.insert(y, Value::uint(4, 4).unwrap());
    second.insert(b, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &second, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x34, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 33);
}

#[test]
fn c4_multi_column_ref_key_rejects_bad_arity_and_width_at_load() {
    let base = multi_key_table_source();
    let cases = [
        (
            base.replace(" KEY: { REF: \"y\" }", ""),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("WIDTH: 4 WIDTH: 4", "WIDTH: 60 WIDTH: 8"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("KEY: 1 KEY: 2", "KEY: 1"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("KEY: 1 KEY: 2 MEMBER: 3", "KEY: 1 KEY: 2 MASK: 7 MEMBER: 3"),
            Code::UnsupportedRequiredConstruct,
        ),
        (
            base.replace("KEY: 1 KEY: 2", "KEY: 16 KEY: 2"),
            Code::InvalidSource,
        ),
        (
            base.replace(
                "uint32 x = 1 [(codec.BITS) = 4];",
                "uint32 x = 1 [(codec.BITS) = 5];",
            ),
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (source, expected) in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

fn masked_check_source() -> String {
    check_pair_source().replace(
        r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
        r#"OP: EQ ARG: { OP: MASK ARG: { REF: "a" } ARG: { U: 7 } } ARG: { U: 3 }"#,
    )
}

fn masked_guard_scalar_source() -> String {
    guarded_scalar_source()
        .replace(
            r#"SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }"#,
            r#"SEND: { OP: EQ ARG: { OP: MASK ARG: { REF: "flags" } ARG: { U: 7 } } ARG: { U: 3 } }"#,
        )
        .replace(
            r#"RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }"#,
            r#"RECEIVE: { OP: EQ ARG: { OP: MASK ARG: { REF: "flags" } ARG: { U: 7 } } ARG: { U: 3 } }"#,
        )
}

#[test]
fn c2_mask_operand_compares_masked_unsigned_values() {
    let (bytes, plan) = authoring_plan(&masked_check_source());
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAB, 0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 24);

    let error = decode_plan(&plan, &[0xAC, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 24);

    let mut good = EncodeInput::new();
    good.insert(a, Value::uint(8, 0xAB).unwrap());
    good.insert(b, Value::uint(8, 0).unwrap());
    let encoded = encode_plan(&plan, &good, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x00]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let mut bad = EncodeInput::new();
    bad.insert(a, Value::uint(8, 0xAC).unwrap());
    bad.insert(b, Value::uint(8, 0).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);
}

#[test]
fn c5_mask_guard_keeps_presence_and_step_behavior() {
    let (bytes, plan) = authoring_plan(&masked_guard_scalar_source());
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (flags, extra, tail) = (
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x23, 0x00, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 36);

    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let mut present = EncodeInput::new();
    present.insert(message.fields[0].id, Value::uint(3, 1).unwrap());
    present.insert(flags, Value::uint(5, 3).unwrap());
    present.insert(extra, Value::uint(8, 0).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);

    let mut absent = EncodeInput::new();
    absent.insert(message.fields[0].id, Value::uint(3, 0).unwrap());
    absent.insert(flags, Value::uint(5, 1).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 31);
}

#[test]
fn mask_operand_requires_an_operator_and_exactly_two_arguments() {
    let base = check_pair_source();
    let cases = [
        base.replace(
            r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
            r#"OP: EQ ARG: { OP: MASK ARG: { REF: "a" } } ARG: { U: 3 }"#,
        ),
        base.replace(
            r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
            r#"OP: EQ ARG: { ARG: { REF: "a" } ARG: { U: 7 } } ARG: { U: 3 }"#,
        ),
    ];
    for source in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }
}

fn presence_check_source() -> String {
    guarded_scalar_source().replace(
        "  option (codec.SEQUENCE) = true;",
        "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = { ID: \"present\" TEST_EXPR: { PRESENT: \"extra\" } };",
    )
}

fn presence_guard_scalar_source() -> &'static str {
    r#"syntax = "proto3";
package ppg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".ppg.PresenceGuard" };
message PresenceGuard {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  optional uint32 first = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 0 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 0 } }
  }];
  optional uint32 second = 3 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: AND
      ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 0 } }
      ARG: { PRESENT: "first" }
    }
    RECEIVE: { OP: AND
      ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 0 } }
      ARG: { PRESENT: "first" }
    }
  }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_present_leaf_reads_guarded_field_presence() {
    let source = presence_check_source();
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (extra, tail) = (message.fields[2].id, message.fields[3].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x23, 0x00, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 37);

    let error = decode_plan(&plan, &[0x01, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.path, "pgd.Guarded.CHECK[present]");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 28);

    let mut present = EncodeInput::new();
    present.insert(message.fields[0].id, Value::uint(3, 1).unwrap());
    present.insert(message.fields[1].id, Value::uint(5, 3).unwrap());
    present.insert(extra, Value::uint(8, 0).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 42);

    let mut absent = EncodeInput::new();
    absent.insert(message.fields[0].id, Value::uint(3, 0).unwrap());
    absent.insert(message.fields[1].id, Value::uint(5, 1).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &absent, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);
}

#[test]
fn c5_present_leaf_participates_in_guard_boolean_trees() {
    let (bytes, plan) = authoring_plan(presence_guard_scalar_source());
    let message = plan.contract.message("ppg.PresenceGuard").unwrap();
    let (flags, first, second, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x00, 0x11, 0x22, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(first),
        Some(&Presence::Present(Value::uint(8, 0x11).unwrap()))
    );
    assert_eq!(
        fields.get(second),
        Some(&Presence::Present(Value::uint(8, 0x22).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 47);

    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(first), None);
    assert_eq!(fields.get(second), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let mut both = EncodeInput::new();
    both.insert(flags, Value::uint(8, 0).unwrap());
    both.insert(first, Value::uint(8, 0x11).unwrap());
    both.insert(second, Value::uint(8, 0x22).unwrap());
    both.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &both, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x11, 0x22, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 52);

    let mut missing_second = EncodeInput::new();
    missing_second.insert(flags, Value::uint(8, 0).unwrap());
    missing_second.insert(first, Value::uint(8, 0x11).unwrap());
    missing_second.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &missing_second, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(16)));

    let mut none = EncodeInput::new();
    none.insert(flags, Value::uint(8, 1).unwrap());
    none.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &none, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 31);
}

#[test]
fn present_leaf_rejects_unknown_fields_at_load() {
    let unknown = guarded_scalar_source().replace(
        "  option (codec.SEQUENCE) = true;",
        "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = { ID: \"present\" TEST_EXPR: { PRESENT: \"missing\" } };",
    );
    let bytes = compile_authoring(&unknown);
    let mut store = PlanStore::default();
    let error = store
        .load(
            "bad.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c2_present_leaf_reads_guarded_bytes_presence() {
    let source = guarded_bytes_source().replace(
        "  option (codec.SEQUENCE) = true;",
        "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = { ID: \"present\" TEST_EXPR: { PRESENT: \"body\" } };",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgb.GuardedBytes").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x12, 0x34, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(body),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 38);

    let error = decode_plan(&plan, &[0x03, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.path, "pgb.GuardedBytes.CHECK[present]");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);

    let mut present = EncodeInput::new();
    present.insert(message.fields[0].id, Value::uint(8, 3).unwrap());
    present.insert(body, Value::bytes_value(vec![0x12, 0x34]));
    present.insert(message.fields[2].id, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x02, 0x12, 0x34, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 42);

    let mut absent = EncodeInput::new();
    absent.insert(message.fields[0].id, Value::uint(8, 1).unwrap());
    absent.insert(message.fields[2].id, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &absent, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 10);
}

#[test]
fn c3_prefixed_octet_size_range_defaults_missing_bounds() {
    let base = prefixed_octet_source();
    let max_only = base.replace(
        "SIZE: { RANGE: { MIN: 1 MAX: 4 } }",
        "SIZE: { RANGE: { MAX: 2 } }",
    );
    let (bytes, plan) = authoring_plan(&max_only);
    let message = plan.contract.message("pp.Item").unwrap();
    let data = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(Vec::new())))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 14);

    let mut empty = EncodeInput::new();
    empty.insert(data, Value::bytes_value(Vec::new()));
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 16);

    let error = decode_plan(&plan, &[0x03, 0, 0, 0], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 13);

    let min_only = base.replace(
        "SIZE: { RANGE: { MIN: 1 MAX: 4 } }",
        "SIZE: { RANGE: { MIN: 2 } }",
    );
    let (bytes, plan) = authoring_plan(&min_only);
    let message = plan.contract.message("pp.Item").unwrap();
    let data = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 16);
    let mut input = EncodeInput::new();
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x12, 0x34]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 18);

    let error = decode_plan(&plan, &[0x01, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 13);

    let prefix64 = base
        .replace(
            "SIZE: { RANGE: { MIN: 1 MAX: 4 } }",
            "SIZE: { RANGE: { MIN: 1 } }",
        )
        .replace("PREFIX_BITS: 8", "PREFIX_BITS: 64");
    let bytes = compile_authoring(&prefix64);
    let mut store = PlanStore::default();
    let error = store
        .load(
            "bad.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

fn constant_key_table_source() -> &'static str {
    r#"syntax = "proto3";
package pck;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pck.ConstKey"
  SET: {
    NAME: "constkey" WIDTH: 4 WIDTH: 4
    ROW: { ID: "a" KEY: 1 KEY: 2 MEMBER: 2 }
    ROW: { ID: "b" KEY: 1 KEY: 3 MEMBER: 3 }
  }
};
message ConstKey {
  option (codec.SEQUENCE) = true;
  uint32 x = 1 [(codec.BITS) = 4];
  oneof body {
    option (codec.CHOICE) = {
      TABLE: "constkey" KEY: { U: 1 } KEY: { REF: "x" }
    };
    uint32 a = 2 [(codec.BITS) = 4];
    uint32 b = 3 [(codec.BITS) = 4];
  }
}
"#
}

#[test]
fn c4_constant_key_columns_join_ref_columns_without_wire_or_step_charge() {
    let (bytes, plan) = authoring_plan(constant_key_table_source());
    let message = plan.contract.message("pck.ConstKey").unwrap();
    let (x, a, b) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x2A], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(x),
        Some(&Presence::Present(Value::uint(4, 2).unwrap()))
    );
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(4, 0xA).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 17);

    let decoded = decode_plan(&plan, &[0x3A], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(4, 0xA).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 18);

    let error = decode_plan(&plan, &[0x5A], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(error.bit, Some(BitOffset(4)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);

    let mut first = EncodeInput::new();
    first.insert(x, Value::uint(4, 2).unwrap());
    first.insert(a, Value::uint(4, 0xA).unwrap());
    let encoded = encode_plan(&plan, &first, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x2A]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 21);

    let mut second = EncodeInput::new();
    second.insert(x, Value::uint(4, 3).unwrap());
    second.insert(b, Value::uint(4, 0xA).unwrap());
    let encoded = encode_plan(&plan, &second, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x3A]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 22);
}

#[test]
fn c4_constant_key_column_must_fit_its_declared_width() {
    let source = constant_key_table_source().replace("KEY: { U: 1 }", "KEY: { U: 16 }");
    let bytes = compile_authoring(&source);
    let mut store = PlanStore::default();
    let error = store
        .load(
            "bad.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

fn arithmetic_check_source(operator: &str, target: u64) -> String {
    let expression = format!(
        r#"OP: EQ ARG: {{ OP: {operator} ARG: {{ REF: "a" }} ARG: {{ REF: "b" }} }} ARG: {{ U: {target} }}"#
    );
    check_pair_source().replace(r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#, &expression)
}

fn assert_arithmetic_check(operator: &str, target: u64, good: (u8, u8), bad: &[(u8, u8, Code)]) {
    let source = arithmetic_check_source(operator, target);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[good.0, good.1], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);

    for (left, right, code) in bad {
        let error = decode_plan(&plan, &[*left, *right], limits).unwrap_err();
        assert_eq!(error.code, *code);
        assert_eq!(error.bit, Some(BitOffset(16)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 25);
    }

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, u64::from(good.0)).unwrap());
    input.insert(b, Value::uint(8, u64::from(good.1)).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![good.0, good.1]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 28);
}

#[test]
fn c2_arithmetic_operands_are_checked_and_report_overflow() {
    assert_arithmetic_check("ADD", 10, (3, 7), &[(255, 1, Code::InvalidConditionState)]);
    assert_arithmetic_check("SUB", 5, (9, 4), &[(3, 4, Code::ArithmeticOverflow)]);
    assert_arithmetic_check("MUL", 20, (4, 5), &[(255, 2, Code::InvalidConditionState)]);
    assert_arithmetic_check(
        "DIV_EXACT",
        3,
        (9, 3),
        &[
            (8, 3, Code::ArithmeticOverflow),
            (9, 0, Code::ArithmeticOverflow),
        ],
    );
}

#[test]
fn c2_arithmetic_u64_overflow_reports_arithmetic_overflow() {
    let base = check_pair_source();
    let cases = [
        r#"OP: EQ ARG: { OP: ADD ARG: { U: 18446744073709551615 } ARG: { U: 1 } } ARG: { U: 0 }"#,
        r#"OP: EQ ARG: { OP: MUL ARG: { U: 18446744073709551615 } ARG: { U: 2 } } ARG: { U: 0 }"#,
    ];
    for expression in cases {
        let source = base.replace(r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#, expression);
        let (bytes, plan) = authoring_plan(&source);
        let limits = roomy_call(bytes.len());
        let error = decode_plan(&plan, &[0, 0], limits).unwrap_err();
        assert_eq!(error.code, Code::ArithmeticOverflow);
        assert_eq!(error.bit, Some(BitOffset(16)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 23);

        let mut input = EncodeInput::new();
        input.insert(
            plan.contract.message("pch.Pair").unwrap().fields[0].id,
            Value::uint(8, 0).unwrap(),
        );
        input.insert(
            plan.contract.message("pch.Pair").unwrap().fields[1].id,
            Value::uint(8, 0).unwrap(),
        );
        let error = encode_plan(&plan, &input, limits).unwrap_err();
        assert_eq!(error.code, Code::ArithmeticOverflow);
        assert_eq!(error.bit, Some(BitOffset(16)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
    }
}

#[test]
fn c5_arithmetic_guard_uses_checked_unsigned_arithmetic() {
    let source = guarded_scalar_source().replace(
        r#"SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }"#,
        r#"SEND: { OP: EQ ARG: { OP: ADD ARG: { REF: "flags" } ARG: { U: 1 } } ARG: { U: 4 } }"#,
    );
    let source = source.replace(
        r#"RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }"#,
        r#"RECEIVE: { OP: EQ ARG: { OP: ADD ARG: { REF: "flags" } ARG: { U: 1 } } ARG: { U: 4 } }"#,
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (flags, extra, tail) = (
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x23, 0x00, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 36);

    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let mut input = EncodeInput::new();
    input.insert(message.fields[0].id, Value::uint(3, 1).unwrap());
    input.insert(flags, Value::uint(5, 3).unwrap());
    input.insert(extra, Value::uint(8, 0).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);
}

fn prefix_priority_source() -> &'static str {
    r#"syntax = "proto3";
package ppp;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ppp.PriorityPrefix"
  SET: {
    NAME: "prioprefix" WIDTH: 8
    ROW: { ID: "a" KEY: 3 MASK: 7 PRIORITY: 20 MEMBER: 2 }
    ROW: { ID: "b" KEY: 4 MASK: 7 PRIORITY: 10 MEMBER: 3 }
  }
};
message PriorityPrefix {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "prioprefix" PREFIX_BITS: 8 };
    uint32 a = 2 [(codec.BITS) = 8];
    uint32 b = 3 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_prefix_table_priority_is_admitted_only_with_disjoint_domains() {
    let (bytes, plan) = authoring_plan(prefix_priority_source());
    let message = plan.contract.message("ppp.PriorityPrefix").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x0B, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 24);

    let decoded = decode_plan(&plan, &[0x14, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 23);

    let mut first = EncodeInput::new();
    first.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &first, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 27);

    let mut second = EncodeInput::new();
    second.insert(b, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &second, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x04, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 26);

    let overlap = prefix_priority_source().replace(
        "ROW: { ID: \"b\" KEY: 4 MASK: 7 PRIORITY: 10 MEMBER: 3 }",
        "ROW: { ID: \"b\" KEY: 3 MASK: 3 PRIORITY: 10 MEMBER: 3 }",
    );
    let bytes = compile_authoring(&overlap);
    let mut store = PlanStore::default();
    let error = store
        .load(
            "bad.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

fn unsupported_row_table_source() -> &'static str {
    r#"syntax = "proto3";
package pfu;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pfu.UnsupportedKey"
  SET: {
    NAME: "uns" WIDTH: 8
    ROW: { ID: "a" KEY: 0 MEMBER: 2 }
    ROW: { ID: "denied" KEY: 1 ACTION: UNSUPPORTED }
    ROW: { ID: "other" OTHERWISE: true ACTION: UNSUPPORTED }
  }
};
message UnsupportedKey {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "uns" KEY: { REF: "key" } };
    uint32 a = 2 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_unsupported_rows_are_terminal_choices_without_child_access() {
    let (bytes, plan) = authoring_plan(unsupported_row_table_source());
    let message = plan.contract.message("pfu.UnsupportedKey").unwrap();
    let (key, a) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);

    for input in [[0x01u8], [0x02]] {
        let error = decode_plan(&plan, &input, limits).unwrap_err();
        assert_eq!(error.code, Code::Unsupported);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 16);
    }

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 0).unwrap());
    input.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);

    let mut denied = EncodeInput::new();
    denied.insert(key, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &denied, limits).unwrap_err();
    assert_eq!(error.code, Code::Unsupported);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

fn unsupported_row_prefix_source() -> &'static str {
    r#"syntax = "proto3";
package pfp;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pfp.UnsupportedPrefix"
  SET: {
    NAME: "puns" WIDTH: 8
    ROW: { ID: "a" KEY: 3 MEMBER: 2 }
    ROW: { ID: "denied" KEY: 7 ACTION: UNSUPPORTED }
    ROW: { ID: "other" OTHERWISE: true ACTION: UNSUPPORTED }
  }
};
message UnsupportedPrefix {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "puns" PREFIX_BITS: 8 };
    uint32 a = 2 [(codec.BITS) = 8];
  }
}
"#
}

#[test]
fn c4_unsupported_prefix_rows_return_unsupported_without_value_access() {
    let (bytes, plan) = authoring_plan(unsupported_row_prefix_source());
    let message = plan.contract.message("pfp.UnsupportedPrefix").unwrap();
    let a = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 23);

    for input in [[0x07u8], [0x09]] {
        let error = decode_plan(&plan, &input, limits).unwrap_err();
        assert_eq!(error.code, Code::Unsupported);
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
    }

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 26);
}

#[test]
fn unsupported_and_deny_rows_reject_invalid_targets_at_load() {
    let base = unsupported_row_table_source();
    let cases = [
        base.replace(
            "ROW: { ID: \"denied\" KEY: 1 ACTION: UNSUPPORTED }",
            "ROW: { ID: \"denied\" KEY: 1 MEMBER: 2 ACTION: UNSUPPORTED }",
        ),
        base.replace(
            "ROW: { ID: \"denied\" KEY: 1 ACTION: UNSUPPORTED }",
            "ROW: { ID: \"denied\" KEY: 1 FRAME: { PREFIX_BITS: 8 } ACTION: UNSUPPORTED }",
        ),
        base.replace(
            "ROW: { ID: \"other\" OTHERWISE: true ACTION: UNSUPPORTED }",
            "ROW: { ID: \"other\" OTHERWISE: true FRAME: { PREFIX_BITS: 8 } ACTION: UNSUPPORTED }",
        ),
        base.replace(
            "ROW: { ID: \"denied\" KEY: 1 ACTION: UNSUPPORTED }",
            "ROW: { ID: \"denied\" KEY: 1 MEMBER: 2 ACTION: DENY }",
        ),
        base.replace(
            "ROW: { ID: \"denied\" KEY: 1 ACTION: UNSUPPORTED }",
            "ROW: { ID: \"denied\" KEY: 1 FRAME: { PREFIX_BITS: 8 } ACTION: DENY }",
        ),
        base.replace(
            "ROW: { ID: \"other\" OTHERWISE: true ACTION: UNSUPPORTED }",
            "ROW: { ID: \"other\" OTHERWISE: true FRAME: { PREFIX_BITS: 8 } ACTION: DENY }",
        ),
    ];
    for source in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }
}

#[test]
fn c6_prefix_count_without_max_physical_uses_count_domain_bound() {
    let source = repeated_scalar_source().replace(" MAX_PHYSICAL: 4", "");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("prs.RepeatCase").unwrap();
    let (values, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x05, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(56));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![0x11, 0x22, 0x33, 0x44, 0x55]
                .into_iter()
                .map(|value| Value::uint(8, value).unwrap())
                .collect()
        )))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::uint(8, 0x66).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 67);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 5);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![0x11, 0x22, 0x33, 0x44, 0x55]
                .into_iter()
                .map(|value| Value::uint(8, value).unwrap())
                .collect(),
        ),
    );
    input.insert(tail, Value::uint(8, 0x66).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(
        encoded.bytes,
        vec![0x05, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66]
    );
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 70);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 5);
}

#[test]
fn c6_field_ref_without_max_physical_uses_referenced_scalar_bound() {
    let source = referenced_count_scalar_source().replace(" MAX_PHYSICAL: 4", "");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("prr.RefCase").unwrap();
    let (count_field, values, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x05, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(56));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(count_field),
        Some(&Presence::Present(Value::uint(8, 5).unwrap()))
    );
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![0x11, 0x22, 0x33, 0x44, 0x55]
                .into_iter()
                .map(|value| Value::uint(8, value).unwrap())
                .collect()
        )))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 68);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 5);

    let mut input = EncodeInput::new();
    input.insert(count_field, Value::uint(8, 5).unwrap());
    input.insert(
        values,
        Value::repeated(
            values,
            vec![0x11, 0x22, 0x33, 0x44, 0x55]
                .into_iter()
                .map(|value| Value::uint(8, value).unwrap())
                .collect(),
        ),
    );
    input.insert(tail, Value::uint(8, 0x66).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(
        encoded.bytes,
        vec![0x05, 0x11, 0x22, 0x33, 0x44, 0x55, 0x66]
    );
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 72);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 5);
}

fn check_if_source(then_branch: &str, else_branch: &str) -> String {
    check_pair_source().replace(
        r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
        &format!(
            r#"OP: IF ARG: {{ OP: EQ ARG: {{ REF: "a" }} ARG: {{ U: 1 }} }} ARG: {then_branch} ARG: {else_branch}"#
        ),
    )
}

#[test]
fn c2_boolean_if_evaluates_condition_then_only_selected_branch() {
    let then_branch = r#"{ OP: EQ ARG: { REF: "b" } ARG: { U: 2 } }"#;
    let else_branch = r#"{ OP: EQ ARG: { REF: "b" } ARG: { U: 3 } }"#;
    let source = check_if_source(then_branch, else_branch);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[1, 2], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let decoded = decode_plan(&plan, &[2, 3], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let error = decode_plan(&plan, &[1, 3], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.path, "pch.Pair.CHECK[equal]");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);

    for (a_value, b_value) in [(1, 2), (2, 3)] {
        let mut input = EncodeInput::new();
        input.insert(a, Value::uint(8, a_value).unwrap());
        input.insert(b, Value::uint(8, b_value).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![a_value as u8, b_value as u8]);
        assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);
    }
    let mut bad = EncodeInput::new();
    bad.insert(a, Value::uint(8, 1).unwrap());
    bad.insert(b, Value::uint(8, 3).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 10);
}

#[test]
fn c2_boolean_if_does_not_evaluate_the_unselected_arm() {
    let pass_two = r#"{ OP: EQ ARG: { REF: "b" } ARG: { U: 2 } }"#;
    let pass_three = r#"{ OP: EQ ARG: { REF: "b" } ARG: { U: 3 } }"#;
    let divide_by_zero =
        r#"{ OP: EQ ARG: { OP: DIV_EXACT ARG: { REF: "b" } ARG: { U: 0 } } ARG: { U: 0 } }"#;

    // Condition true: the failing else arm must not run.
    let (bytes, plan) = authoring_plan(&check_if_source(pass_two, divide_by_zero));
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[1, 2], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let mut input = EncodeInput::new();
    let message = plan.contract.message("pch.Pair").unwrap();
    input.insert(message.fields[0].id, Value::uint(8, 1).unwrap());
    input.insert(message.fields[1].id, Value::uint(8, 2).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![1, 2]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);
    // Condition false selects that failing else arm.
    let error = decode_plan(&plan, &[2, 2], limits).unwrap_err();
    assert_eq!(error.code, Code::ArithmeticOverflow);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);

    // Condition false: the failing then arm must not run.
    let (bytes, plan) = authoring_plan(&check_if_source(divide_by_zero, pass_three));
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[2, 3], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let error = decode_plan(&plan, &[1, 2], limits).unwrap_err();
    assert_eq!(error.code, Code::ArithmeticOverflow);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);
}

fn guarded_if_source() -> String {
    let guard = r#"{ OP: IF ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } } ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 2 } } ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } }"#;
    guarded_scalar_source().replace(
        r#"SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }"#,
        &format!("SEND: {guard} RECEIVE: {guard}"),
    )
}

#[test]
fn c5_boolean_if_guard_controls_presence_in_both_directions() {
    let source = guarded_if_source();
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    for (wire, expected_steps) in [(&[0x01, 0x42][..], 29), (&[0x23, 0x00, 0x42][..], 38)] {
        let decoded = decode_plan(&plan, wire, limits).unwrap();
        assert_eq!(
            decoded.budget.usage().get(Dimension::EvaluationSteps),
            expected_steps
        );
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(extra).is_some(),
            wire.len() == 3,
            "flags 3 selects the false-condition branch (present), flags 1 selects the true-condition branch (absent)"
        );
    }

    let mut absent = EncodeInput::new();
    absent.insert(kind, Value::uint(3, 0).unwrap());
    absent.insert(flags, Value::uint(5, 1).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 33);

    let mut present = EncodeInput::new();
    present.insert(kind, Value::uint(3, 1).unwrap());
    present.insert(flags, Value::uint(5, 3).unwrap());
    present.insert(extra, Value::uint(8, 0).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 43);
}

fn rest_message_source() -> &'static str {
    r#"syntax = "proto3";
package prst;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prst.Rest" };
message Rest {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  Inner body = 2 [(codec.FRAME) = { REST: true RESERVE_BITS: 8 }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c3_rest_message_call_consumes_the_fixed_body_before_its_fixed_suffix() {
    let (bytes, plan) = authoring_plan(rest_message_source());
    let rest = plan.contract.message("prst.Rest").unwrap();
    let inner = plan.contract.message("prst.Inner").unwrap();
    let (head, tail) = (rest.fields[0].id, rest.fields[2].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(head),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAB
        }))
    );
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x12
        }))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x34
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x56
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 45);

    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    input.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34, 0x56]);
    assert!(encoded.budget.usage().get(Dimension::EvaluationSteps) >= decode_steps);

    // Without an explicit reserve the fixed child is also accepted as the
    // final field; this is the same executed frame as the explicit suffix.
    let final_source = rest_message_source()
        .replace(" REST: true RESERVE_BITS: 8", " REST: true")
        .replace("  uint32 tail = 3 [(codec.BITS) = 8];\n", "");
    let (bytes, plan) = authoring_plan(&final_source);
    let rest = plan.contract.message("prst.Rest").unwrap();
    let inner = plan.contract.message("prst.Inner").unwrap();
    let (head, body) = (rest.fields[0].id, rest.fields[1].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 36);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(body), None);
    assert_eq!(
        fields.get(head),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAB
        }))
    );
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x12
        }))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x34
        }))
    );
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 41);
}

#[test]
fn c3_rest_message_call_rejects_wrong_reserve_and_nonfixed_suffixes_at_load() {
    let base = rest_message_source();
    let tail = "  uint32 tail = 3 [(codec.BITS) = 8];\n";
    let cases = [
        base.replace(" RESERVE_BITS: 8", ""),
        base.replace("RESERVE_BITS: 8", "RESERVE_BITS: 7"),
        base.replace(
            tail,
            "  bytes tail = 3 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 2 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];\n",
        ),
        base.replace("REST: true RESERVE_BITS: 8", "REST: true RESERVE_BITS: 8 UNIT: BITS"),
        base.replace("REST: true RESERVE_BITS: 8", "REST: false RESERVE_BITS: 8"),
        base.replace(
            "REST: true RESERVE_BITS: 8",
            "FIXED: 2 RESERVE_BITS: 8",
        ),
    ];
    for source in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "rest.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }
}

fn check_operand_if_source(condition: &str, then_branch: &str, else_branch: &str) -> String {
    check_pair_source().replace(
        r#"OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }"#,
        &format!(
            r#"OP: EQ ARG: {{ OP: IF ARG: {condition} ARG: {then_branch} ARG: {else_branch} }} ARG: {{ U: 2 }}"#
        ),
    )
}

#[test]
fn c2_scalar_if_selects_one_operand_branch_and_charges_it() {
    let condition = r#"{ OP: EQ ARG: { REF: "a" } ARG: { U: 1 } }"#;
    let then_branch = r#"{ REF: "b" }"#;
    let else_branch = r#"{ REF: "a" }"#;
    let source = check_operand_if_source(condition, then_branch, else_branch);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    for wire in [[1, 2], [2, 9]] {
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(16));
        assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
        let mut input = EncodeInput::new();
        input.insert(a, Value::uint(8, wire[0] as u64).unwrap());
        input.insert(b, Value::uint(8, wire[1] as u64).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);
    }
    for wire in [[1, 9], [9, 2]] {
        let error = decode_plan(&plan, &wire, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(16)));
        assert_eq!(error.path, "pch.Pair.CHECK[equal]");
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);
    }
}

#[test]
fn c2_scalar_if_does_not_evaluate_the_unselected_arm() {
    let condition = r#"{ OP: EQ ARG: { REF: "a" } ARG: { U: 1 } }"#;
    let b_ref = r#"{ REF: "b" }"#;
    let a_ref = r#"{ REF: "a" }"#;
    let b_div_zero = r#"{ OP: DIV_EXACT ARG: { REF: "b" } ARG: { U: 0 } }"#;
    let a_div_zero = r#"{ OP: DIV_EXACT ARG: { REF: "a" } ARG: { U: 0 } }"#;

    // Condition false selects a; the unselected then arm would divide by zero.
    let source = check_operand_if_source(condition, b_div_zero, a_ref);
    let (bytes, plan) = authoring_plan(&source);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[2, 9], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 2).unwrap());
    input.insert(b, Value::uint(8, 9).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![2, 9]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);
    let error = decode_plan(&plan, &[1, 2], limits).unwrap_err();
    assert_eq!(error.code, Code::ArithmeticOverflow);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);

    // Condition true selects b; the unselected else arm would divide by zero.
    let source = check_operand_if_source(condition, b_ref, a_div_zero);
    let (bytes, plan) = authoring_plan(&source);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[1, 2], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 1).unwrap());
    input.insert(b, Value::uint(8, 2).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![1, 2]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);
    let error = decode_plan(&plan, &[2, 2], limits).unwrap_err();
    assert_eq!(error.code, Code::ArithmeticOverflow);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);
}

fn guarded_operand_if_source(scalar_guard: &str) -> String {
    guarded_scalar_source().replace(
        r#"SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }"#,
        &format!("SEND: {scalar_guard} RECEIVE: {scalar_guard}"),
    )
}

#[test]
fn c5_scalar_if_guard_controls_presence_in_both_directions() {
    let scalar_guard = r#"{ OP: EQ ARG: { OP: IF ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } } ARG: { REF: "flags" } ARG: { U: 3 } } ARG: { U: 3 } }"#;
    let source = guarded_operand_if_source(scalar_guard);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    for (wire, expected_steps) in [(&[0x01, 0x42][..], 29), (&[0x23, 0x00, 0x42][..], 37)] {
        let decoded = decode_plan(&plan, wire, limits).unwrap();
        assert_eq!(
            decoded.budget.usage().get(Dimension::EvaluationSteps),
            expected_steps
        );
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(fields.get(extra).is_some(), wire.len() == 3);
    }

    let mut absent = EncodeInput::new();
    absent.insert(kind, Value::uint(3, 0).unwrap());
    absent.insert(flags, Value::uint(5, 1).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 33);

    let mut present = EncodeInput::new();
    present.insert(kind, Value::uint(3, 1).unwrap());
    present.insert(flags, Value::uint(5, 3).unwrap());
    present.insert(extra, Value::uint(8, 0).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 42);

    // The unselected else arm divides by zero; flags=1 selects then and
    // remains absent without evaluating that arm.
    let lazy_guard = r#"{ OP: EQ ARG: { OP: IF ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } } ARG: { REF: "flags" } ARG: { OP: DIV_EXACT ARG: { REF: "flags" } ARG: { U: 0 } } } ARG: { U: 3 } }"#;
    let source = guarded_operand_if_source(lazy_guard);
    let (bytes, plan) = authoring_plan(&source);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 29);
}

#[test]
fn c2_present_reads_earlier_unconditional_unsigned_scalars() {
    let source = check_pair_source().replace(
        r#"{ OP: EQ ARG: { REF: "a" } ARG: { REF: "b" } }"#,
        r#"{ OP: AND ARG: { PRESENT: "a" } ARG: { OP: EQ ARG: { REF: "b" } ARG: { U: 1 } } }"#,
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pch.Pair").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[7, 1], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);
    let error = decode_plan(&plan, &[7, 2], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 25);

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 7).unwrap());
    input.insert(b, Value::uint(8, 1).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![7, 1]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 28);
    let mut bad = EncodeInput::new();
    bad.insert(a, Value::uint(8, 7).unwrap());
    bad.insert(b, Value::uint(8, 2).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

#[test]
fn c5_present_reads_completed_atomic_group_members() {
    let guard = r#"{ OP: AND ARG: { PRESENT: "kind" } ARG: { PRESENT: "flags" } ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } }"#;
    let source = guarded_scalar_source().replace(
        r#"SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } }"#,
        &format!("SEND: {guard} RECEIVE: {guard}"),
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgd.Guarded").unwrap();
    let (kind, flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    for (wire, expected_steps) in [(&[0x01, 0x42][..], 29), (&[0x23, 0x00, 0x42][..], 38)] {
        let decoded = decode_plan(&plan, wire, limits).unwrap();
        assert_eq!(
            decoded.budget.usage().get(Dimension::EvaluationSteps),
            expected_steps
        );
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(fields.get(extra).is_some(), wire.len() == 3);
        assert_eq!(
            fields.get(kind),
            Some(&Presence::Present(Value::UInt {
                width: 3,
                value: if wire.len() == 3 { 1 } else { 0 }
            }))
        );
        assert_eq!(
            fields.get(flags),
            Some(&Presence::Present(Value::UInt {
                width: 5,
                value: if wire.len() == 3 { 3 } else { 1 }
            }))
        );
    }

    let mut absent = EncodeInput::new();
    absent.insert(kind, Value::uint(3, 0).unwrap());
    absent.insert(flags, Value::uint(5, 1).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 33);

    let mut present = EncodeInput::new();
    present.insert(kind, Value::uint(3, 1).unwrap());
    present.insert(flags, Value::uint(5, 3).unwrap());
    present.insert(extra, Value::uint(8, 0).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x23, 0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 43);
}

#[test]
fn c2_present_reads_unconditional_signed_boolean_and_enum_scalars() {
    let source = constrained_scalar_source().replace(
        "  option (codec.SEQUENCE) = true;",
        "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = { ID: \"present\" TEST_EXPR: { OP: AND ARG: { PRESENT: \"signed\" } ARG: { PRESENT: \"enabled\" } } };",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pcs.Constrained").unwrap();
    let (exact, limited, signed, enabled, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
        message.fields[4].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x05, 0x07, 0xFE, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 43);

    let mut input = EncodeInput::new();
    input.insert(exact, Value::uint(8, 5).unwrap());
    input.insert(limited, Value::uint(8, 7).unwrap());
    input.insert(signed, Value::sint(8, -2).unwrap());
    input.insert(enabled, Value::Bool(true));
    input.insert(tail, Value::uint(7, 0x7F).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x05, 0x07, 0xFE, 0xFF]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 49);

    let source = enum_mapping_source().replace(
        "  option (codec.SEQUENCE) = true;",
        "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = { ID: \"present\" TEST_EXPR: { PRESENT: \"color\" } };",
    );
    let (bytes, plan) = authoring_plan(&source);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x5A], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 15);
}

#[test]
fn c2_present_reads_unconditional_direct_bytes() {
    let source = octet_source().replace(
        "  option (codec.SEQUENCE) = true;",
        "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = { ID: \"present\" TEST_EXPR: { PRESENT: \"data\" } };",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("po.Item").unwrap();
    let data = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 8);

    let mut input = EncodeInput::new();
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x12, 0x34]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 10);
}

fn length_octet_source() -> &'static str {
    r#"syntax = "proto3";
package plc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".plc.LengthCase" };
message LengthCase {
  option (codec.SEQUENCE) = true;
  uint32 length = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { LENGTH: { REF: "length" } }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c3_length_octets_reads_an_earlier_field_and_checks_size() {
    let (bytes, plan) = authoring_plan(length_octet_source());
    let message = plan.contract.message("plc.LengthCase").unwrap();
    let (length, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[2, 0x12, 0x34, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 26);

    let mut input = EncodeInput::new();
    input.insert(length, Value::uint(8, 2).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![2, 0x12, 0x34, 0x42]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert!(encode_steps >= decode_steps);

    for wire in [&[0u8, 0x42][..], &[5, 0x12, 0x34, 0x42][..]] {
        let error = decode_plan(&plan, wire, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidLength);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
    }

    let mut mismatch = EncodeInput::new();
    mismatch.insert(length, Value::uint(8, 1).unwrap());
    mismatch.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    mismatch.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);
}

#[test]
fn c3_length_octets_supports_fixed_size_and_missing_max() {
    for range in ["FIXED: 2", "RANGE: { MIN: 1 }"] {
        let source = length_octet_source().replace(
            "SIZE: { RANGE: { MIN: 1 MAX: 4 } }",
            &format!("SIZE: {{ {range} }}"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("plc.LengthCase").unwrap();
        let (length, data, tail) = (
            message.fields[0].id,
            message.fields[1].id,
            message.fields[2].id,
        );
        let limits = roomy_call(bytes.len());
        let decoded = decode_plan(&plan, &[2, 0x12, 0x34, 0x42], limits).unwrap();
        assert_eq!(decoded.end, BitOffset(32));
        let mut input = EncodeInput::new();
        input.insert(length, Value::uint(8, 2).unwrap());
        input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![2, 0x12, 0x34, 0x42]);
    }
}

#[test]
fn c3_length_octets_rejects_unsupported_sources_and_units_at_load() {
    let base = length_octet_source();
    let cases = [
        base.replace(
            "LENGTH: { REF: \"length\" }",
            "LENGTH: { REF: \"length\" } RESERVE_BITS: 8",
        ),
        base.replace(
            "LENGTH: { REF: \"length\" }",
            "LENGTH: { REF: \"length\" } INCLUDED_BITS: 16",
        ),
        base.replace(
            "LENGTH: { REF: \"length\" }",
            "LENGTH: { REF: \"length\" } IGNORE_SUFFIX: true",
        ),
        base.replace("REF: \"length\"", "REF: \"tail\""),
        base.replace("LENGTH: { REF: \"length\" }", "LENGTH: { U: 2 }"),
        base.replace(
            "(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, ",
            "",
        ),
    ];
    for source in cases {
        let bytes = compile_authoring(&source);
        let mut store = PlanStore::default();
        let error = store
            .load(
                "length.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }
}

fn guarded_length_octet_source() -> &'static str {
    r#"syntax = "proto3";
package pgln;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgln.GuardedLength" };
message GuardedLength {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 length = 2 [(codec.BITS) = 8];
  bytes data = 3 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { LENGTH: { REF: "length" } }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_guarded_bytes_can_use_length_framing() {
    let (bytes, plan) = authoring_plan(guarded_length_octet_source());
    let message = plan.contract.message("pgln.GuardedLength").unwrap();
    let (flags, length, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[1, 2, 0x12, 0x34, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let present_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_steps, 38);

    let decoded = decode_plan(&plan, &[0, 2, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(data), None);
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    let absent_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_steps, 34);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(length, Value::uint(8, 2).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![1, 2, 0x12, 0x34, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 43);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(length, Value::uint(8, 2).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0, 2, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 38);

    let error = decode_plan(&plan, &[1, 5, 0x12, 0x34, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);
}

#[test]
fn c3_length_octets_supports_bits_unit_and_checks_octet_alignment() {
    let source = length_octet_source().replace(
        "LENGTH: { REF: \"length\" }",
        "LENGTH: { REF: \"length\" } UNIT: BITS",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("plc.LengthCase").unwrap();
    let (length, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x10, 0x12, 0x34, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);

    let mut input = EncodeInput::new();
    input.insert(length, Value::uint(8, 16).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x10, 0x12, 0x34, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 30);

    for wire in [
        &[0x0Fu8, 0x12, 0x34, 0x42][..],
        &[0x28, 0x12, 0x34, 0x42][..],
    ] {
        let error = decode_plan(&plan, wire, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidLength);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
    }

    let mut mismatch = EncodeInput::new();
    mismatch.insert(length, Value::uint(8, 15).unwrap());
    mismatch.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    mismatch.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);

    // With BITS and no SIZE.MAX, the effective maximum is the source-width
    // capacity converted to whole octets.
    let source = source.replace(
        "SIZE: { RANGE: { MIN: 1 MAX: 4 } }",
        "SIZE: { RANGE: { MIN: 1 } }",
    );
    let (bytes, plan) = authoring_plan(&source);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x10, 0x12, 0x34, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let message = plan.contract.message("plc.LengthCase").unwrap();
    let (length, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let mut input = EncodeInput::new();
    input.insert(length, Value::uint(8, 16).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x10, 0x12, 0x34, 0x42]);

    // A width-8 bits source cannot express 32 whole octets (256 bits).
    let source = source.replace("SIZE: { RANGE: { MIN: 1 } }", "SIZE: { FIXED: 32 }");
    let bytes = compile_authoring(&source);
    let error = PlanStore::default()
        .load(
            "length.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);
}

fn length_message_source() -> &'static str {
    r#"syntax = "proto3";
package plm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".plm.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 length = 1 [(codec.BITS) = 8];
  Inner inner = 2 [(codec.FRAME) = { LENGTH: { REF: "length" } }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c3_length_message_calls_validate_the_fixed_body_extent() {
    for (unit, field_value) in [("", 2u64), (" UNIT: BITS", 16)] {
        let source = length_message_source().replace(
            "LENGTH: { REF: \"length\" }",
            &format!("LENGTH: {{ REF: \"length\" }}{unit}"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let outer = plan.contract.message("plm.Outer").unwrap();
        let inner = plan.contract.message("plm.Inner").unwrap();
        let (length, tail) = (outer.fields[0].id, outer.fields[2].id);
        let (a, b) = (inner.fields[0].id, inner.fields[1].id);
        let limits = roomy_call(bytes.len());
        let length_byte = field_value as u8;
        let wire = [length_byte, 0x12, 0x34, 0x42];
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(32));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(a),
            Some(&Presence::Present(Value::UInt {
                width: 8,
                value: 0x12
            }))
        );
        assert_eq!(
            fields.get(b),
            Some(&Presence::Present(Value::UInt {
                width: 8,
                value: 0x34
            }))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 45);

        let mut input = EncodeInput::new();
        input.insert(length, Value::uint(8, field_value).unwrap());
        input.insert(a, Value::uint(8, 0x12).unwrap());
        input.insert(b, Value::uint(8, 0x34).unwrap());
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert!(encode_steps >= decode_steps);

        for bad in [0u8, field_value as u8 + 1] {
            let error = decode_plan(&plan, &[bad, 0x12, 0x34, 0x42], limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidLength);
            assert_eq!(error.bit, Some(BitOffset(8)));
            assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
        }

        let mut mismatch = EncodeInput::new();
        mismatch.insert(length, Value::uint(8, field_value - 1).unwrap());
        mismatch.insert(a, Value::uint(8, 0x12).unwrap());
        mismatch.insert(b, Value::uint(8, 0x34).unwrap());
        mismatch.insert(tail, Value::uint(8, 0x42).unwrap());
        let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidLength);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);
    }
}

#[test]
fn c3_length_message_rejects_unsupported_sources_at_load() {
    let base = length_message_source();
    let unsupported = [
        base.replace("REF: \"length\"", "REF: \"tail\""),
        base.replace("LENGTH: { REF: \"length\" }", "LENGTH: { U: 2 }"),
        base.replace(
            "LENGTH: { REF: \"length\" }",
            "LENGTH: { REF: \"length\" } RESERVE_BITS: 8",
        ),
        base.replace(
            "LENGTH: { REF: \"length\" }",
            "LENGTH: { REF: \"length\" } INCLUDED_BITS: 16",
        ),
        base.replace(
            "uint32 length = 1 [(codec.BITS) = 8]",
            "bool length = 1 [(codec.BITS) = 1]",
        ),
        base.replace(
            "  uint32 a = 1 [(codec.BITS) = 8];\n  uint32 b = 2 [(codec.BITS) = 8];",
            "  uint32 a = 1 [(codec.BITS) = 4];",
        ),
    ];
    for source in unsupported {
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "length.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }

    let tiny = base.replace(
        "uint32 length = 1 [(codec.BITS) = 8]",
        "uint32 length = 1 [(codec.BITS) = 1]",
    );
    let bytes = compile_authoring(&tiny);
    let error = PlanStore::default()
        .load(
            "length.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);
}

fn guarded_length_message_source() -> &'static str {
    r#"syntax = "proto3";
package pglm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pglm.GuardedLengthMessage" };
message GuardedLengthMessage {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 length = 2 [(codec.BITS) = 8];
  Inner inner = 3 [(codec.FRAME) = { LENGTH: { REF: "length" } }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_guarded_messages_can_use_length_framing() {
    let (bytes, plan) = authoring_plan(guarded_length_message_source());
    let outer = plan.contract.message("pglm.GuardedLengthMessage").unwrap();
    let inner = plan.contract.message("pglm.Inner").unwrap();
    let (flags, length, tail) = (outer.fields[0].id, outer.fields[1].id, outer.fields[3].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[1, 2, 0x12, 0x34, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x12
        }))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x34
        }))
    );
    let present_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_steps, 57);

    let decoded = decode_plan(&plan, &[0, 2, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(a), None);
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    let absent_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_steps, 34);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(length, Value::uint(8, 2).unwrap());
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![1, 2, 0x12, 0x34, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 64);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(length, Value::uint(8, 2).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0, 2, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 38);

    let error = decode_plan(&plan, &[1, 5, 0x12, 0x34, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 26);
}

#[test]
fn c4_deny_rows_reject_at_selector_entry_without_child_access() {
    let source = unsupported_row_table_source().replace("ACTION: UNSUPPORTED", "ACTION: DENY");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pfu.UnsupportedKey").unwrap();
    let (key, a) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);

    for input in [[0x01u8], [0x02]] {
        let error = decode_plan(&plan, &input, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidStructuredValue);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 16);
    }

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 0).unwrap());
    input.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 29);

    let mut denied = EncodeInput::new();
    denied.insert(key, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &denied, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

#[test]
fn c4_deny_prefix_rows_reject_without_value_access() {
    let source = unsupported_row_prefix_source().replace("ACTION: UNSUPPORTED", "ACTION: DENY");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pfp.UnsupportedPrefix").unwrap();
    let a = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x42], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 23);

    for input in [[0x07u8], [0x09]] {
        let error = decode_plan(&plan, &input, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidStructuredValue);
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
    }

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 26);
}

#[test]
fn c2_present_reads_derived_span_body_fields() {
    let add_check = |source: &str, name: &str| {
        source.replace(
            "  option (codec.SEQUENCE) = true;",
            &format!(
                "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = {{ ID: \"present\" TEST_EXPR: {{ PRESENT: \"{name}\" }} }};"
            ),
        )
    };

    let source = add_check(span_subset_source(), "body");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("ps.Span").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let mut input = EncodeInput::new();
    input.insert(body, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x02, 0x12, 0x34]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let source = add_check(span_case_source(), "body");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("psc.SpanCase").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x07, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 33);
    let mut input = EncodeInput::new();
    input.insert(body, Value::uint(8, 7).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x07]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 34);

    // Carrier presence is covered by c2_present_can_observe_derived_span_carriers.
}

#[test]
fn c3_length_octets_supports_included_bits() {
    for (unit, expected_value) in [("", 3u8), (" UNIT: BITS", 24)] {
        let source = length_octet_source().replace(
            "LENGTH: { REF: \"length\" }",
            &format!("LENGTH: {{ REF: \"length\" }}{unit} INCLUDED_BITS: 8"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("plc.LengthCase").unwrap();
        let (length, data, tail) = (
            message.fields[0].id,
            message.fields[1].id,
            message.fields[2].id,
        );
        let limits = roomy_call(bytes.len());
        let wire = [expected_value, 0x12, 0x34, 0x42];
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(32));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(data),
            Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 26);

        let mut input = EncodeInput::new();
        input.insert(length, Value::uint(8, u64::from(expected_value)).unwrap());
        input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert!(encode_steps >= decode_steps);
    }
}

#[test]
fn c3_length_message_calls_support_included_bits() {
    for (unit, expected_value) in [("", 3u8), (" UNIT: BITS", 24)] {
        let source = length_message_source().replace(
            "LENGTH: { REF: \"length\" }",
            &format!("LENGTH: {{ REF: \"length\" }}{unit} INCLUDED_BITS: 8"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let outer = plan.contract.message("plm.Outer").unwrap();
        let inner = plan.contract.message("plm.Inner").unwrap();
        let (length, tail) = (outer.fields[0].id, outer.fields[2].id);
        let (a, b) = (inner.fields[0].id, inner.fields[1].id);
        let limits = roomy_call(bytes.len());
        let wire = [expected_value, 0x12, 0x34, 0x42];
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(32));
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 45);

        let mut input = EncodeInput::new();
        input.insert(length, Value::uint(8, u64::from(expected_value)).unwrap());
        input.insert(a, Value::uint(8, 0x12).unwrap());
        input.insert(b, Value::uint(8, 0x34).unwrap());
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert!(encode_steps >= decode_steps);
    }
}

#[test]
fn c5_guarded_bytes_length_supports_included_bits() {
    let source = guarded_length_octet_source().replace(
        "LENGTH: { REF: \"length\" }",
        "LENGTH: { REF: \"length\" } INCLUDED_BITS: 8",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pgln.GuardedLength").unwrap();
    let (flags, length, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[1, 3, 0x12, 0x34, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let present_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_decode, 38);

    let decoded = decode_plan(&plan, &[0, 3, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(data), None);
    let absent_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode, 34);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(length, Value::uint(8, 3).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![1, 3, 0x12, 0x34, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 43);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(length, Value::uint(8, 3).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0, 3, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 38);
}

#[test]
fn c5_guarded_message_length_supports_included_bits() {
    let source = guarded_length_message_source().replace(
        "LENGTH: { REF: \"length\" }",
        "LENGTH: { REF: \"length\" } INCLUDED_BITS: 8",
    );
    let (bytes, plan) = authoring_plan(&source);
    let outer = plan.contract.message("pglm.GuardedLengthMessage").unwrap();
    let inner = plan.contract.message("pglm.Inner").unwrap();
    let (flags, length, tail) = (outer.fields[0].id, outer.fields[1].id, outer.fields[3].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[1, 3, 0x12, 0x34, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let present_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_decode, 57);

    let decoded = decode_plan(&plan, &[0, 3, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(a), None);
    let absent_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode, 34);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(length, Value::uint(8, 3).unwrap());
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![1, 3, 0x12, 0x34, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 64);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(length, Value::uint(8, 3).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0, 3, 0x42]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 38);
}

#[test]
fn c7_at_bit_rejects_statically_impossible_positions_at_load() {
    let base = rv02_child_source();
    let cases = [
        base.replace("AT_BIT = 8", "AT_BIT = 7"),
        base.replace(
            "uint32 first = 1 [(codec.BITS) = 8];",
            "uint32 first = 1 [(codec.BITS) = 8, (codec.LAYOUT).AT_BIT = 8];",
        ),
        base.replace("AT_BIT = 8", "AT_BIT = 18446744073709551615"),
    ];
    for source in cases {
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "at-bit.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::InvalidSource);
    }
}

#[test]
fn c1_static_root_requires_octet_alignment_and_rejects_three_bit_root() {
    let source = r#"syntax = "proto3";
package pra;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pra.Unaligned" };
message Unaligned {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 3];
}
"#;
    let bytes = compile_authoring(source);
    let error = PlanStore::default()
        .load(
            "root.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);

    // The existing 3+5-bit pair is octet-aligned and continues to load.
    let bytes = compile_authoring(pair_source());
    assert!(
        PlanStore::default()
            .load(
                "pair.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .is_ok()
    );
}

#[test]
fn c3_prefix_frames_support_included_bits() {
    let (bytes, plan) = authoring_plan(
        &prefixed_octet_source().replace("PREFIX_BITS: 8", "PREFIX_BITS: 8 INCLUDED_BITS: 8"),
    );
    let message = plan.contract.message("pp.Item").unwrap();
    let data = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[3, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let octet_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(octet_decode, 16);
    let mut input = EncodeInput::new();
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![3, 0x12, 0x34]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 18);

    for (unit, prefix_value) in [("", 3u8), (" UNIT: BITS", 24)] {
        let source = prefixed_message_source().replace(
            "PREFIX_BITS: 8",
            &format!("PREFIX_BITS: 8{unit} INCLUDED_BITS: 8"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let outer = plan.contract.message("ppm.Outer").unwrap();
        let inner = plan.contract.message("ppm.Inner").unwrap();
        let child = outer.fields[0].id;
        let (a, b) = (inner.fields[0].id, inner.fields[1].id);
        let limits = roomy_call(bytes.len());
        let wire = [prefix_value, 0x12, 0x34];
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(24));
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 35);
        let mut input = EncodeInput::new();
        input.insert(a, Value::uint(8, 0x12).unwrap());
        input.insert(b, Value::uint(8, 0x34).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert!(encode_steps >= decode_steps);
        let _ = child;
    }
}

fn prefix_included_octet_source() -> &'static str {
    r#"syntax = "proto3";
package ppc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".ppc.Item" };
message Item {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 INCLUDED_BITS: 16 }];
}
"#
}

#[test]
fn c3_prefix_included_bits_can_include_a_preceding_fixed_child() {
    let (bytes, plan) = authoring_plan(prefix_included_octet_source());
    let message = plan.contract.message("ppc.Item").unwrap();
    let (head, data) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA, 4, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 25);
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAA).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA, 4, 0x12, 0x34]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert!(encode_steps >= decode_steps);
}

#[test]
fn c3_prefix_included_bits_rejects_partial_or_unbacked_spans_at_load() {
    let octet = prefixed_octet_source();
    let message = prefixed_message_source();
    let cases = [
        octet.replace("PREFIX_BITS: 8", "PREFIX_BITS: 8 INCLUDED_BITS: 7"),
        octet.replace("PREFIX_BITS: 8", "PREFIX_BITS: 8 INCLUDED_BITS: 16"),
        message.replace("PREFIX_BITS: 8", "PREFIX_BITS: 8 INCLUDED_BITS: 7"),
        message.replace("PREFIX_BITS: 8", "PREFIX_BITS: 8 INCLUDED_BITS: 16"),
    ];
    for source in cases {
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "prefix-included.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }
}

#[test]
fn c6_repeated_unsigned_scalars_enforce_element_integer_constraints() {
    let source = repeated_scalar_source().replace(
        "(codec.BITS) = 8,",
        "(codec.BITS) = 8, (codec.INTEGER).UNSIGNED_RANGE = { MIN: 2 MAX: 4 },",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("prs.RepeatCase").unwrap();
    let (values, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[2, 2, 4, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![Value::uint(8, 2).unwrap(), Value::uint(8, 4).unwrap()]
        )))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 40);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 2).unwrap(), Value::uint(8, 4).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![2, 2, 4, 0x33]);
    assert!(encoded.budget.usage().get(Dimension::EvaluationSteps) >= decode_steps);

    for wire in [&[1u8, 1, 0x33][..], &[1, 5, 0x33][..]] {
        let error = decode_plan(&plan, wire, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidStructuredValue);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 21);
    }

    let mut bad = EncodeInput::new();
    bad.insert(
        values,
        Value::repeated(values, vec![Value::uint(8, 5).unwrap()]),
    );
    bad.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);

    let old = "(codec.INTEGER).UNSIGNED_RANGE = { MIN: 2 MAX: 4 }";
    let bad = source.replace(old, "(codec.INTEGER).UNSIGNED_VALUE = 256");
    let bytes = compile_authoring(&bad);
    assert_eq!(
        PlanStore::default()
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err()
            .code,
        Code::InvalidSource
    );
    let bad = source.replace(old, "(codec.INTEGER).UNSIGNED_RANGE = { MIN: 5 MAX: 2 }");
    let bytes = compile_authoring(&bad);
    assert_eq!(
        PlanStore::default()
            .load(
                "bad.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err()
            .code,
        Code::InvalidSource
    );
}

#[test]
fn c6_repeated_signed_scalars_enforce_signed_integer_constraints() {
    let source = repeated_scalar_source()
        .replace("repeated uint32 values", "repeated sint32 values")
        .replace(
            "(codec.BITS) = 8, (codec.SEQUENCE_OF)",
            "(codec.BITS) = 8, (codec.INTEGER).SIGNED_RANGE = { MIN: -2 MAX: 2 }, (codec.SEQUENCE_OF)",
        );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("prs.RepeatCase").unwrap();
    let (values, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[2, 0xFE, 2, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![Value::sint(8, -2).unwrap(), Value::sint(8, 2).unwrap()]
        )))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 40);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::sint(8, -2).unwrap(), Value::sint(8, 2).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![2, 0xFE, 2, 0x33]);
    assert!(encoded.budget.usage().get(Dimension::EvaluationSteps) >= decode_steps);

    let error = decode_plan(&plan, &[1, 3, 0x33], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 21);

    let mut bad = EncodeInput::new();
    bad.insert(
        values,
        Value::repeated(values, vec![Value::sint(8, 3).unwrap()]),
    );
    bad.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);
}

#[test]
fn c6_repeated_booleans_enforce_boolean_constraints() {
    let source = r#"syntax = "proto3";
package prb;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prb.Bools" };
message Bools {
  option (codec.SEQUENCE) = true;
  repeated bool flags = 1 [(codec.BITS) = 1, (codec.BOOLEAN).VALUE = true, (codec.SEQUENCE_OF) = { COUNT: { FIXED: 1 } MAX_PHYSICAL: 1 }];
  uint32 tail = 2 [(codec.BITS) = 7];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("prb.Bools").unwrap();
    let (flags, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xA3], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(flags),
        Some(&Presence::Present(Value::repeated(
            flags,
            vec![Value::Bool(true)]
        )))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::uint(7, 0x23).unwrap()))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 15);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::repeated(flags, vec![Value::Bool(true)]));
    input.insert(tail, Value::uint(7, 0x23).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA3]);
    assert!(encoded.budget.usage().get(Dimension::EvaluationSteps) >= decode_steps);

    let error = decode_plan(&plan, &[0x23], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 6);

    let mut bad = EncodeInput::new();
    bad.insert(flags, Value::repeated(flags, vec![Value::Bool(false)]));
    bad.insert(tail, Value::uint(7, 0x23).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);
}

fn rest_octet_source() -> &'static str {
    r#"syntax = "proto3";
package pro;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pro.RestOctet" };
message RestOctet {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { FIXED: 2 } }, (codec.FRAME) = { REST: true RESERVE_BITS: 8 }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c3_rest_octets_consume_the_fixed_payload_before_a_fixed_suffix() {
    let (bytes, plan) = authoring_plan(rest_octet_source());
    let message = plan.contract.message("pro.RestOctet").unwrap();
    let (head, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::uint(8, 0x56).unwrap()))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 25);

    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34, 0x56]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert!(encode_steps >= decode_steps);

    let final_source = rest_octet_source()
        .replace(" REST: true RESERVE_BITS: 8", " REST: true")
        .replace("  uint32 tail = 3 [(codec.BITS) = 8];\n", "");
    let (bytes, plan) = authoring_plan(&final_source);
    let message = plan.contract.message("pro.RestOctet").unwrap();
    let (head, data) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let final_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(final_steps, 16);
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34]);
    assert_eq!(
        encoded.budget.usage().get(Dimension::EvaluationSteps),
        final_steps + 3
    );
}

#[test]
fn c7_rest_message_at_bit_asserts_offset() {
    let source = r#"syntax = "proto3";
package pram;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pram.Rest" };
message Rest {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  Inner body = 2 [(codec.FRAME) = { REST: true RESERVE_BITS: 8 }, (codec.LAYOUT) = { AT_BIT: 8 }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let rest = plan.contract.message("pram.Rest").unwrap();
    let inner = plan.contract.message("pram.Inner").unwrap();
    let (head, tail) = (rest.fields[0].id, rest.fields[2].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0x12).unwrap()))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(8, 0x34).unwrap()))
    );
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    input.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34, 0x56]);

    let mismatch = source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "rest-message-at-bit-static.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c7_prefixed_and_length_message_at_bit_assert_offsets() {
    let prefixed_source = r#"syntax = "proto3";
package pamp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pamp.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  Inner inner = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }, (codec.LAYOUT) = { AT_BIT: 8 }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let (bytes, plan) = authoring_plan(prefixed_source);
    let outer = plan.contract.message("pamp.Outer").unwrap();
    let inner = plan.contract.message("pamp.Inner").unwrap();
    let (head, value) = (outer.fields[0].id, inner.fields[0].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0xAABB
        }))
    );
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(value, Value::uint(16, 0xAABB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x02, 0xAA, 0xBB]);

    let prefixed_mismatch = prefixed_source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&prefixed_mismatch);
    let error = PlanStore::default()
        .load(
            "prefixed-message-at-bit-static.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);

    let length_source = r#"syntax = "proto3";
package paml;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".paml.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  uint32 length = 2 [(codec.BITS) = 8];
  Inner inner = 3 [(codec.FRAME) = { LENGTH: { REF: "length" } }, (codec.LAYOUT) = { AT_BIT: 16 }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let (bytes, plan) = authoring_plan(length_source);
    let outer = plan.contract.message("paml.Outer").unwrap();
    let inner = plan.contract.message("paml.Inner").unwrap();
    let (head, length, value) = (outer.fields[0].id, outer.fields[1].id, inner.fields[0].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0xAABB
        }))
    );
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(length, Value::uint(8, 2).unwrap());
    input.insert(value, Value::uint(16, 0xAABB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x02, 0xAA, 0xBB]);

    let length_mismatch = length_source.replace("AT_BIT: 16", "AT_BIT: 24");
    let bytes = compile_authoring(&length_mismatch);
    let error = PlanStore::default()
        .load(
            "length-message-at-bit-static.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c7_fixed_message_at_bit_asserts_offset() {
    let source = r#"syntax = "proto3";
package pam;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pam.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  Inner inner = 2 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }, (codec.LAYOUT) = { AT_BIT: 8 }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pam.Outer").unwrap();
    let inner = plan.contract.message("pam.Inner").unwrap();
    let (head, value) = (outer.fields[0].id, inner.fields[0].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAB, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0xAABB
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(value, Value::uint(16, 0xAABB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0xAA, 0xBB]);

    let mismatch = source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "mismatched-message-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c7_fixed_bit_string_at_bit_asserts_offset() {
    let source = r#"syntax = "proto3";
package pab;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pab.AtCase" };
message AtCase {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  bytes bits = 2 [(codec.BIT_STRING) = { SIZE: { FIXED: 3 } }, (codec.LAYOUT) = { AT_BIT: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pab.AtCase").unwrap();
    let (head, bits) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAB, 0xA0], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(bits),
        Some(&Presence::Present(Value::Bits {
            length: 3,
            bytes: vec![0xA0]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(
        bits,
        Value::Bits {
            length: 3,
            bytes: vec![0xA0],
        },
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0xA0]);

    let mismatch = source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "mismatched-bits-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c7_prefixed_and_length_octet_at_bit_assert_offsets() {
    let prefixed_source = r#"syntax = "proto3";
package paop;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".paop.AtCase" };
message AtCase {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 3 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }, (codec.LAYOUT) = { AT_BIT: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(prefixed_source);
    let message = plan.contract.message("paop.AtCase").unwrap();
    let (head, data) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA, 0xBB])))
    );
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(data, Value::bytes_value(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x02, 0xAA, 0xBB]);

    let prefixed_mismatch = prefixed_source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&prefixed_mismatch);
    let error = PlanStore::default()
        .load(
            "prefixed-octet-at-bit-static.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);

    let length_source = r#"syntax = "proto3";
package paol;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".paol.AtCase" };
message AtCase {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  uint32 length = 2 [(codec.BITS) = 8];
  bytes data = 3 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 3 } } }, (codec.FRAME) = { LENGTH: { REF: "length" } }, (codec.LAYOUT) = { AT_BIT: 16 }];
}
"#;
    let (bytes, plan) = authoring_plan(length_source);
    let message = plan.contract.message("paol.AtCase").unwrap();
    let (head, length, data) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA, 0xBB])))
    );
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(length, Value::uint(8, 2).unwrap());
    input.insert(data, Value::bytes_value(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x02, 0xAA, 0xBB]);

    let length_mismatch = length_source.replace("AT_BIT: 16", "AT_BIT: 24");
    let bytes = compile_authoring(&length_mismatch);
    let error = PlanStore::default()
        .load(
            "length-octet-at-bit-static.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c7_fixed_octet_at_bit_asserts_message_relative_offset() {
    let source = r#"syntax = "proto3";
package pao;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pao.AtCase" };
message AtCase {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { FIXED: 2 } }, (codec.LAYOUT) = { AT_BIT: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pao.AtCase").unwrap();
    let (head, data) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );

    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34]);

    let mismatch = source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "mismatched-octet-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c7_rest_octets_at_bit_asserts_offset() {
    let variable_source = r#"syntax = "proto3";
package pra;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pra.RestOctet" };
message RestOctet {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { REST: true RESERVE_BITS: 8 }, (codec.LAYOUT) = { AT_BIT: 8 }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(variable_source);
    let message = plan.contract.message("pra.RestOctet").unwrap();
    let (head, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34, 0x56]);

    let mismatch = variable_source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "rest-octet-at-bit-static.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);

    let fixed_source =
        variable_source.replace("SIZE: { RANGE: { MIN: 1 MAX: 4 } }", "SIZE: { FIXED: 2 }");
    let (bytes, plan) = authoring_plan(&fixed_source);
    let message = plan.contract.message("pra.RestOctet").unwrap();
    let (head, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34, 0x56]);
}

#[test]
fn c3_variable_rest_octets_consume_remaining_minus_reserve_with_bounds() {
    let source = r#"syntax = "proto3";
package prv;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prv.RestOctet" };
message RestOctet {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { REST: true RESERVE_BITS: 8 }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("prv.RestOctet").unwrap();
    let (head, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAB, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::uint(8, 0x56).unwrap()))
    );

    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x12, 0x34, 0x56]);

    let error = decode_plan(&plan, &[0xAB, 0x56], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    let error =
        decode_plan(&plan, &[0xAB, 0x12, 0x34, 0x56, 0x78, 0x9A, 0xBC], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);

    let mut too_long = EncodeInput::new();
    too_long.insert(head, Value::uint(8, 0xAB).unwrap());
    too_long.insert(data, Value::bytes_value(vec![0x12, 0x34, 0x56, 0x78, 0x9A]));
    too_long.insert(tail, Value::uint(8, 0xBC).unwrap());
    let error = encode_plan(&plan, &too_long, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);

    let mismatch = source.replace("RESERVE_BITS: 8", "RESERVE_BITS: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "variable-rest-octet-mismatch.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c3_rest_octets_reject_variable_or_mismatched_shapes_at_load() {
    let base = rest_octet_source();
    let tail = "  uint32 tail = 3 [(codec.BITS) = 8];\n";
    let cases = [
        base.replace(
            "REST: true RESERVE_BITS: 8",
            "REST: true RESERVE_BITS: 8 UNIT: BITS",
        ),
        base.replace(
            "REST: true RESERVE_BITS: 8",
            "RESERVE_BITS: 8",
        ),
        base.replace(
            "REST: true RESERVE_BITS: 8",
            "REST: false RESERVE_BITS: 8",
        ),
        base.replace("RESERVE_BITS: 8", "RESERVE_BITS: 16"),
        base.replace(
            "REST: true RESERVE_BITS: 8",
            "REST: true RESERVE_BITS: 8 INCLUDED_BITS: 8",
        ),
        base.replace(
            tail,
            "  bytes tail = 3 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 2 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];\n",
        ),
    ];
    for source in cases {
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "rest-octet.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }
}

#[test]
fn c6_repeated_enum_elements_use_the_enum_wire_bijection() {
    let source = r#"syntax = "proto3";
package pre;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pre.EnumRepeats" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message EnumRepeats {
  option (codec.SEQUENCE) = true;
  repeated Color colors = 1 [(codec.BITS) = 4, (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }];
  uint32 tail = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pre.EnumRepeats").unwrap();
    let color_id = plan.contract.enum_by_name("pre.Color").unwrap().id;
    let (values, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[2, 0x57, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![
                Value::enum_number(color_id, 1),
                Value::enum_number(color_id, 2)
            ]
        )))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 32);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::enum_number(color_id, 1),
                Value::enum_number(color_id, 2),
            ],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![2, 0x57, 0x33]);
    assert!(encoded.budget.usage().get(Dimension::EvaluationSteps) >= decode_steps);

    let error = decode_plan(&plan, &[2, 0x51, 0x33], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(12)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 22);

    let mut bad = EncodeInput::new();
    bad.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::enum_number(color_id, 1),
                Value::enum_number(color_id, 99),
            ],
        ),
    );
    bad.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(12)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 6);
}

fn guarded_repeated_source() -> &'static str {
    r#"syntax = "proto3";
package pgr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgr.GuardedRepeats" };
message GuardedRepeats {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  repeated uint32 values = 2 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_guarded_repeated_scalar_lists_are_present_only_when_the_guard_holds() {
    let (bytes, plan) = authoring_plan(guarded_repeated_source());
    let message = plan.contract.message("pgr.GuardedRepeats").unwrap();
    let (flags, values, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[1, 2, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        )))
    );
    let present_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_steps, 52);

    let decoded = decode_plan(&plan, &[0, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(values), None);
    let absent_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_steps, 25);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![1, 2, 0x11, 0x22, 0x33]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 56);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0, 0x33]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 28);

    let mut forbidden = EncodeInput::new();
    forbidden.insert(flags, Value::uint(8, 0).unwrap());
    forbidden.insert(
        values,
        Value::repeated(values, vec![Value::uint(8, 0x11).unwrap()]),
    );
    forbidden.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &forbidden, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);

    let mut missing = EncodeInput::new();
    missing.insert(flags, Value::uint(8, 1).unwrap());
    missing.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
}

fn multi_included_length_source(unit: &str) -> String {
    format!(
        r#"syntax = "proto3";
package pmi;
import "core/options.proto";
option (codec.PROFILE) = {{ VERSION: "RC1" ROOT: ".pmi.MultiIncluded" }};
message MultiIncluded {{
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  uint32 length = 2 [(codec.BITS) = 8];
  bytes data = 3 [(codec.OCTET_STRING) = {{ SIZE: {{ RANGE: {{ MIN: 1 MAX: 4 }} }} }}, (codec.FRAME) = {{ LENGTH: {{ REF: "length" }}{unit} INCLUDED_BITS: 16 }}];
  uint32 tail = 4 [(codec.BITS) = 8];
}}
"#
    )
}

#[test]
fn c3_length_included_bits_can_span_multiple_fixed_children() {
    for (unit, length_value) in [("", 4u8), (" UNIT: BITS", 32)] {
        let source = multi_included_length_source(unit);
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("pmi.MultiIncluded").unwrap();
        let (head, length, data, tail) = (
            message.fields[0].id,
            message.fields[1].id,
            message.fields[2].id,
            message.fields[3].id,
        );
        let limits = roomy_call(bytes.len());
        let wire = [0xAA, length_value, 0x12, 0x34, 0x42];
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(40));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(data),
            Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 35);
        let mut input = EncodeInput::new();
        input.insert(head, Value::uint(8, 0xAA).unwrap());
        input.insert(length, Value::uint(8, u64::from(length_value)).unwrap());
        input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(encode_steps, 40);
        assert!(encode_steps >= decode_steps);
    }
}

#[test]
fn c3_prefix_included_bits_can_span_multiple_fixed_children() {
    let source = r#"syntax = "proto3";
package pmp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmp.MultiPrefix" };
message MultiPrefix {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  uint32 flags = 2 [(codec.BITS) = 8];
  bytes data = 3 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 INCLUDED_BITS: 24 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pmp.MultiPrefix").unwrap();
    let (head, flags, data) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA, 0xBB, 5, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 34);
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAA).unwrap());
    input.insert(flags, Value::uint(8, 0xBB).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA, 0xBB, 5, 0x12, 0x34]);
    assert!(encoded.budget.usage().get(Dimension::EvaluationSteps) >= decode_steps);
}

#[test]
fn c3_included_bits_rejects_non_suffix_sums_at_load() {
    let source = multi_included_length_source("").replace("INCLUDED_BITS: 16", "INCLUDED_BITS: 24");
    let bytes = compile_authoring(&source);
    let error = PlanStore::default()
        .load(
            "included.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);

    let at_bit = multi_included_length_source("").replace(
        "uint32 length = 2 [(codec.BITS) = 8];",
        "uint32 length = 2 [(codec.BITS) = 8, (codec.LAYOUT).AT_BIT = 8];",
    );
    let bytes = compile_authoring(&at_bit);
    let error = PlanStore::default()
        .load(
            "included-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

fn repeated_layout_source() -> &'static str {
    r#"syntax = "proto3";
package prl;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prl.RepeatLayout" };
message RepeatLayout {
  option (codec.SEQUENCE) = true;
  repeated uint32 little = 1 [(codec.BITS) = 16, (codec.LAYOUT) = { LITTLE_ENDIAN: true }, (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }];
  repeated uint32 lsb = 2 [(codec.BITS) = 8, (codec.LAYOUT) = { LSB_FIRST: true }, (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c6_repeated_scalar_elements_use_declared_byte_and_bit_order() {
    let (bytes, plan) = authoring_plan(repeated_layout_source());
    let message = plan.contract.message("prl.RepeatLayout").unwrap();
    let (little, lsb, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let wire = [2, 0x34, 0x12, 0xCD, 0xAB, 2, 0x48, 0x44, 0x33];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(72));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(little),
        Some(&Presence::Present(Value::Repeated {
            field: little,
            items: vec![
                Value::uint(16, 0x1234).unwrap(),
                Value::uint(16, 0xABCD).unwrap()
            ]
        }))
    );
    assert_eq!(
        fields.get(lsb),
        Some(&Presence::Present(Value::Repeated {
            field: lsb,
            items: vec![Value::uint(8, 0x12).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x33
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 83);
    let mut input = EncodeInput::new();
    input.insert(
        little,
        Value::repeated(
            little,
            vec![
                Value::uint(16, 0x1234).unwrap(),
                Value::uint(16, 0xABCD).unwrap(),
            ],
        ),
    );
    input.insert(
        lsb,
        Value::repeated(
            lsb,
            vec![Value::uint(8, 0x12).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 87);
}

#[test]
fn c6_repeated_scalar_at_bit_asserts_list_start() {
    let source = r#"syntax = "proto3";
package prla;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prla.AtList" };
message AtList {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  repeated uint32 values = 2 [
    (codec.BITS) = 8,
    (codec.LAYOUT) = { AT_BIT: 8 },
    (codec.SEQUENCE_OF) = { COUNT: { FIXED: 2 } }
  ];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("prla.AtList").unwrap();
    let (head, values) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAB, 0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::Repeated {
            field: values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(
        values,
        Value::Repeated {
            field: values,
            items: vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        },
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x11, 0x22]);

    let mismatch = source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "repeated-scalar-at-bit-static.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

fn repeated_layout_reject_source(field: &str) -> String {
    format!(
        r#"syntax = "proto3";
package prj;
import "core/options.proto";
option (codec.PROFILE) = {{ VERSION: "RC1" ROOT: ".prj.BadLayout" }};
message BadLayout {{
  option (codec.SEQUENCE) = true;
  {field}
}}
"#
    )
}

#[test]
fn c6_repeated_scalar_layout_rejects_unsupported_or_invalid_elements_at_load() {
    let cases = [
        (
            "repeated uint32 values = 1 [(codec.BITS) = 5, (codec.LAYOUT) = { LITTLE_ENDIAN: true }, (codec.SEQUENCE_OF) = { COUNT: { FIXED: 2 } }];",
            Code::InvalidSource,
        ),
        (
            "repeated bool values = 1 [(codec.BITS) = 1, (codec.LAYOUT) = { LITTLE_ENDIAN: true }, (codec.SEQUENCE_OF) = { COUNT: { FIXED: 1 } }];",
            Code::InvalidSource,
        ),
        (
            "repeated uint32 values = 1 [(codec.BITS) = 8, (codec.LAYOUT) = { GROUP_BITS: 8 }, (codec.SEQUENCE_OF) = { COUNT: { FIXED: 1 } }];",
            Code::UnsupportedRequiredConstruct,
        ),
    ];
    for (field, expected) in cases {
        let source = repeated_layout_reject_source(field);
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "repeated-layout.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected, "field: {field}");
    }
}

fn guarded_scalar_kinds_source() -> &'static str {
    r#"syntax = "proto3";
package pgk;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgk.GuardedKinds" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
}
message GuardedKinds {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  sint32 signed = 2 [(codec.BITS) = 3, (codec.INTEGER) = { SIGNED_RANGE: { MIN: -2 MAX: 2 } }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  bool enabled = 3 [(codec.BITS) = 1, (codec.BOOLEAN) = { VALUE: true }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  Color color = 4 [(codec.BITS) = 4, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 tail = 5 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_guarded_scalars_support_signed_boolean_and_enum_fields() {
    let (bytes, plan) = authoring_plan(guarded_scalar_kinds_source());
    let message = plan.contract.message("pgk.GuardedKinds").unwrap();
    let color_id = plan.contract.enum_by_name("pgk.Color").unwrap().id;
    let (flags, signed, enabled, color, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
        message.fields[4].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xD5, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(signed),
        Some(&Presence::Present(Value::sint(3, -2).unwrap()))
    );
    assert_eq!(
        fields.get(enabled),
        Some(&Presence::Present(Value::Bool(true)))
    );
    assert_eq!(
        fields.get(color),
        Some(&Presence::Present(Value::Enum {
            enum_id: color_id,
            number: 1
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 42);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(signed, Value::sint(3, -2).unwrap());
    input.insert(enabled, Value::Bool(true));
    input.insert(color, Value::enum_number(color_id, 1));
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xD5, 0x42]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 48);

    let decoded = decode_plan(&plan, &[0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(signed).is_none());
    assert!(fields.get(enabled).is_none());
    assert!(fields.get(color).is_none());
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode_steps, 31);

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x42]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_encode_steps, 34);

    let mut false_supply = EncodeInput::new();
    false_supply.insert(flags, Value::uint(8, 0).unwrap());
    false_supply.insert(signed, Value::sint(3, -2).unwrap());
    false_supply.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &false_supply, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
}

fn guarded_at_bit_fixed_source() -> &'static str {
    r#"syntax = "proto3";
package pga;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pga.GuardedAtBit" };
message GuardedAtBit {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8, (codec.LAYOUT) = { AT_BIT: 8 }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_c7_guarded_scalar_at_bit_checks_when_active() {
    let (bytes, plan) = authoring_plan(guarded_at_bit_fixed_source());
    let message = plan.contract.message("pga.GuardedAtBit").unwrap();
    let (flags, value, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("guarded at-bit active decode steps: {decode_steps}");

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(value, Value::uint(8, 0xAA).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA, 0x42]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("guarded at-bit active encode steps: {encode_steps}");

    let decoded = decode_plan(&plan, &[0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(value).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("guarded at-bit absent decode steps: {absent_decode_steps}");

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x42]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("guarded at-bit absent encode steps: {absent_encode_steps}");

    let mismatched = guarded_at_bit_fixed_source().replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&mismatched);
    let error = PlanStore::default()
        .load(
            "guarded-at-bit-mismatch.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c5_c7_guarded_scalar_at_bit_ignores_inactive_fields_and_checks_active_ones_at_runtime() {
    let source = r#"syntax = "proto3";
package pgr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgr.RuntimeAtBit" };
message RuntimeAtBit {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 maybe = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 value = 3 [(codec.BITS) = 8, (codec.LAYOUT) = { AT_BIT: 24 }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pgr.RuntimeAtBit").unwrap();
    let (flags, maybe, value, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    let error = decode_plan(&plan, &[0x01, 0xAA, 0xBB, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::OutOfRegion);
    assert_eq!(error.bit, Some(BitOffset(16)));
    let decode_reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("runtime at-bit decode reject steps: {decode_reject_steps}");

    let mut active = EncodeInput::new();
    active.insert(flags, Value::uint(8, 1).unwrap());
    active.insert(maybe, Value::uint(8, 0xAA).unwrap());
    active.insert(value, Value::uint(8, 0xBB).unwrap());
    active.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &active, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(16)));
    let encode_reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("runtime at-bit encode reject steps: {encode_reject_steps}");

    let decoded = decode_plan(&plan, &[0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(maybe).is_none());
    assert!(fields.get(value).is_none());
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x42
        }))
    );
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("runtime at-bit absent decode steps: {absent_decode_steps}");

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x42]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("runtime at-bit absent encode steps: {absent_encode_steps}");
}

fn guarded_repeat_presence_source() -> &'static str {
    r#"syntax = "proto3";
package pgrp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgrp.GuardedRepeatPresence" };
message GuardedRepeatPresence {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "one-present" TEST_EXPR: { OP: OR ARG: { PRESENT: "values" } ARG: { PRESENT: "after" } } };
  option (codec.CHECK) = { ID: "at-most-one" KIND: AT_MOST_ONE SLOT: "values" SLOT: "after" };
  uint32 flags = 1 [(codec.BITS) = 8];
  repeated uint32 values = 2 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 after = 3 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: NOT ARG: { PRESENT: "values" } }
    RECEIVE: { OP: NOT ARG: { PRESENT: "values" } }
  }];
}
"#
}

#[test]
fn c2_c5_guarded_repeated_presence_is_visible_to_guards_and_checks() {
    let (bytes, plan) = authoring_plan(guarded_repeat_presence_source());
    let message = plan.contract.message("pgrp.GuardedRepeatPresence").unwrap();
    let (flags, values, after) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        )))
    );
    assert!(fields.get(after).is_none());
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 49);
    assert_eq!(decoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x11, 0x22]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 52);
    assert_eq!(encoded.budget.usage().get(Dimension::RepeatInstances), 2);

    let decoded = decode_plan(&plan, &[0x00, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(values).is_none());
    assert_eq!(
        fields.get(after),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x33
        }))
    );
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode_steps, 32);

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    absent.insert(after, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x33]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_encode_steps, 35);

    let mut false_supply = EncodeInput::new();
    false_supply.insert(flags, Value::uint(8, 0).unwrap());
    false_supply.insert(
        values,
        Value::repeated(values, vec![Value::uint(8, 0x11).unwrap()]),
    );
    false_supply.insert(after, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &false_supply, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);

    let mut rejected_after = EncodeInput::new();
    rejected_after.insert(flags, Value::uint(8, 1).unwrap());
    rejected_after.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    rejected_after.insert(after, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &rejected_after, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(32)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);
}

fn singleton_boolean_ops_source() -> &'static str {
    r#"syntax = "proto3";
package psbo;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psbo.SingleOps" };
message SingleOps {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "single-and" TEST_EXPR: { OP: AND ARG: { PRESENT: "flags" } } };
  option (codec.CHECK) = { ID: "single-or" TEST_EXPR: { OP: OR ARG: { PRESENT: "flags" } } };
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 extra = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: OR ARG: { OP: AND ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } } }
    RECEIVE: { OP: OR ARG: { OP: AND ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 3 } } } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_c5_single_argument_and_or_fold_to_their_operand() {
    let (bytes, plan) = authoring_plan(singleton_boolean_ops_source());
    let message = plan.contract.message("psbo.SingleOps").unwrap();
    let (flags, extra, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 36);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 3).unwrap());
    input.insert(extra, Value::uint(8, 0xAA).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0xAA, 0x42]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 40);

    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(extra).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode_steps, 27);

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 1).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_encode_steps, 30);

    for (expression, name) in [("{ OP: AND }", "empty-and"), ("{ OP: OR }", "empty-or")] {
        let source = singleton_boolean_ops_source()
            .replace("{ OP: AND ARG: { PRESENT: \"flags\" } }", expression);
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                &format!("singleton-{name}.pb"),
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct, "{name}");
    }
}

fn direct_repeated_presence_source() -> &'static str {
    r#"syntax = "proto3";
package pdrp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdrp.DirectRepeatedPresence" };
message DirectRepeatedPresence {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present-values" TEST_EXPR: { PRESENT: "values" } };
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }];
  uint32 after = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { PRESENT: "values" }
    RECEIVE: { PRESENT: "values" }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_c5_direct_repeated_presence_is_true_even_when_empty() {
    let (bytes, plan) = authoring_plan(direct_repeated_presence_source());
    let message = plan
        .contract
        .message("pdrp.DirectRepeatedPresence")
        .unwrap();
    let (values, after, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x00, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(values, Vec::new())))
    );
    assert_eq!(
        fields.get(after),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let empty_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(empty_decode_steps, 34);

    let mut empty = EncodeInput::new();
    empty.insert(values, Value::repeated(values, Vec::new()));
    empty.insert(after, Value::uint(8, 0xAA).unwrap());
    empty.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0xAA, 0x42]);
    let empty_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(empty_encode_steps, 38);

    let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()]
        )))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 52);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0x11).unwrap(), Value::uint(8, 0x22).unwrap()],
        ),
    );
    input.insert(after, Value::uint(8, 0xAA).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11, 0x22, 0xAA, 0x42]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 56);

    let mut missing_after = EncodeInput::new();
    missing_after.insert(values, Value::repeated(values, Vec::new()));
    missing_after.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &missing_after, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 6);
}

fn guarded_bit_string_source() -> &'static str {
    r#"syntax = "proto3";
package pgbs;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgbs.GuardedBits" };
message GuardedBits {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present-bits" TEST_EXPR: { OP: OR ARG: { PRESENT: "bits" } ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 0 } } } };
  uint32 flags = 1 [(codec.BITS) = 8];
  bytes bits = 2 [(codec.BIT_STRING).SIZE.FIXED = 3, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c5_guarded_bit_string_fields_use_the_bits_executor() {
    let (bytes, plan) = authoring_plan(guarded_bit_string_source());
    let message = plan.contract.message("pgbs.GuardedBits").unwrap();
    let (flags, bits, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xA0, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(bits),
        Some(&Presence::Present(Value::Bits {
            length: 3,
            bytes: vec![0xA0]
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 28);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(
        bits,
        Value::Bits {
            length: 3,
            bytes: vec![0xA0],
        },
    );
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xA0, 0x42]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 32);

    let decoded = decode_plan(&plan, &[0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(bits).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode_steps, 28);

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x42]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_encode_steps, 31);

    let mut false_supply = EncodeInput::new();
    false_supply.insert(flags, Value::uint(8, 0).unwrap());
    false_supply.insert(
        bits,
        Value::Bits {
            length: 3,
            bytes: vec![0xA0],
        },
    );
    false_supply.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &false_supply, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);

    let mut true_missing = EncodeInput::new();
    true_missing.insert(flags, Value::uint(8, 1).unwrap());
    true_missing.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &true_missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
}

fn boolean_eq_check_source() -> &'static str {
    r#"syntax = "proto3";
package pbeq;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pbeq.BoolEqCheck" };
message BoolEqCheck {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "bool-eq" TEST_EXPR: { OP: EQ ARG: { REF: "enabled" } ARG: { B: __BOOL__ } } };
  bool enabled = 1 [(codec.BITS) = 1];
  uint32 tail = 2 [(codec.BITS) = 7];
}
"#
}

#[test]
fn c2_boolean_equality_checks_compare_boolean_fields_and_constants() {
    for (expected, valid_wire, invalid_wire) in [(true, 0xAAu8, 0x2Au8), (false, 0x2Au8, 0xAAu8)] {
        let source =
            boolean_eq_check_source().replace("__BOOL__", if expected { "true" } else { "false" });
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("pbeq.BoolEqCheck").unwrap();
        let (enabled, tail) = (message.fields[0].id, message.fields[1].id);
        let limits = roomy_call(bytes.len());

        let decoded = decode_plan(&plan, &[valid_wire], limits).unwrap();
        assert_eq!(decoded.end, BitOffset(8));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(enabled),
            Some(&Presence::Present(Value::Bool(expected)))
        );
        assert_eq!(
            fields.get(tail),
            Some(&Presence::Present(Value::UInt {
                width: 7,
                value: 0x2A
            }))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("boolean eq check valid decode steps ({expected}): {decode_steps}");

        let mut input = EncodeInput::new();
        input.insert(enabled, Value::Bool(expected));
        input.insert(tail, Value::uint(7, 0x2A).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![valid_wire]);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("boolean eq check valid encode steps ({expected}): {encode_steps}");

        let error = decode_plan(&plan, &[invalid_wire], limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(8)));
        let invalid_decode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("boolean eq check invalid decode steps ({expected}): {invalid_decode_steps}");

        let mut invalid = EncodeInput::new();
        invalid.insert(enabled, Value::Bool(!expected));
        invalid.insert(tail, Value::uint(7, 0x2A).unwrap());
        let error = encode_plan(&plan, &invalid, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(8)));
        let invalid_encode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("boolean eq check invalid encode steps ({expected}): {invalid_encode_steps}");
    }

    let base = boolean_eq_check_source().replace("__BOOL__", "true");
    let good = "{ OP: EQ ARG: { REF: \"enabled\" } ARG: { B: true } }";
    let bad = [
        "{ OP: EQ ARG: { REF: \"enabled\" } ARG: { U: 1 } }",
        "{ OP: LT ARG: { REF: \"enabled\" } ARG: { B: true } }",
        "{ OP: EQ ARG: { OP: ADD ARG: { REF: \"enabled\" } ARG: { U: 1 } } ARG: { U: 2 } }",
        "{ OP: EQ ARG: { OP: IF ARG: { PRESENT: \"enabled\" } ARG: { REF: \"enabled\" } ARG: { B: false } } ARG: { B: true } }",
    ];
    for expression in bad {
        let source = base.replace(good, expression);
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "bad-bool-eq.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::InvalidSource, "expression: {expression}");
    }
}

fn boolean_eq_guard_source() -> &'static str {
    r#"syntax = "proto3";
package pbeq;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pbeq.BoolEqGuard" };
message BoolEqGuard {
  option (codec.SEQUENCE) = true;
  bool enabled = 1 [(codec.BITS) = 1];
  uint32 value = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "enabled" } ARG: { B: true } }
    RECEIVE: { OP: EQ ARG: { REF: "enabled" } ARG: { B: true } }
  }];
  uint32 tail = 3 [(codec.BITS) = 7];
}
"#
}

#[test]
fn c5_boolean_equality_guards_control_guarded_scalar_presence() {
    let (bytes, plan) = authoring_plan(boolean_eq_guard_source());
    let message = plan.contract.message("pbeq.BoolEqGuard").unwrap();
    let (enabled, value, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xD5, 0x2A], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(enabled),
        Some(&Presence::Present(Value::Bool(true)))
    );
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let present_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("boolean eq guard present decode steps: {present_decode_steps}");

    let mut present = EncodeInput::new();
    present.insert(enabled, Value::Bool(true));
    present.insert(value, Value::uint(8, 0xAA).unwrap());
    present.insert(tail, Value::uint(7, 0x2A).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xD5, 0x2A]);
    let present_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("boolean eq guard present encode steps: {present_encode_steps}");

    let decoded = decode_plan(&plan, &[0x2A], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(enabled),
        Some(&Presence::Present(Value::Bool(false)))
    );
    assert!(fields.get(value).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("boolean eq guard absent decode steps: {absent_decode_steps}");

    let mut absent = EncodeInput::new();
    absent.insert(enabled, Value::Bool(false));
    absent.insert(tail, Value::uint(7, 0x2A).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x2A]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("boolean eq guard absent encode steps: {absent_encode_steps}");
}

fn signed_check_source() -> &'static str {
    r#"syntax = "proto3";
package psgn;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psgn.SignedCheck" };
message SignedCheck {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "signed-cmp" TEST_EXPR: __EXPR__ };
  sint32 value = 1 [(codec.BITS) = 8];
  uint32 tail = 2 [(codec.BITS) = 8];
}
"#
}

#[test]
fn c2_signed_comparisons_use_signed_64_bit_domain() {
    let expressions = [
        "{ OP: LT ARG: { REF: \"value\" } ARG: { S: 0 } }",
        "{ OP: EQ ARG: { REF: \"value\" } ARG: { S: -2 } }",
    ];
    for expression in expressions {
        let source = signed_check_source().replace("__EXPR__", expression);
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("psgn.SignedCheck").unwrap();
        let (value, tail) = (message.fields[0].id, message.fields[1].id);
        let limits = roomy_call(bytes.len());

        let decoded = decode_plan(&plan, &[0xFE, 0x42], limits).unwrap();
        assert_eq!(decoded.end, BitOffset(16));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(value),
            Some(&Presence::Present(Value::sint(8, -2).unwrap()))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed check valid decode steps ({expression}): {decode_steps}");

        let mut input = EncodeInput::new();
        input.insert(value, Value::sint(8, -2).unwrap());
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![0xFE, 0x42]);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed check valid encode steps ({expression}): {encode_steps}");

        let error = decode_plan(&plan, &[0x02, 0x42], limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(16)));
        let invalid_decode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed check invalid decode steps ({expression}): {invalid_decode_steps}");

        let mut invalid = EncodeInput::new();
        invalid.insert(value, Value::sint(8, 2).unwrap());
        invalid.insert(tail, Value::uint(8, 0x42).unwrap());
        let error = encode_plan(&plan, &invalid, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(16)));
        let invalid_encode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed check invalid encode steps ({expression}): {invalid_encode_steps}");
    }

    let good = "{ OP: EQ ARG: { REF: \"value\" } ARG: { S: -2 } }";
    let base = signed_check_source().replace("__EXPR__", good);
    let bad = [
        "{ OP: EQ ARG: { REF: \"value\" } ARG: { U: 2 } }",
        "{ OP: EQ ARG: { OP: MASK ARG: { REF: \"value\" } ARG: { S: 1 } } ARG: { S: 0 } }",
        "{ OP: EQ ARG: { OP: IF ARG: { PRESENT: \"value\" } ARG: { REF: \"value\" } ARG: { U: 0 } } ARG: { S: 0 } }",
    ];
    for expression in bad {
        let source = base.replace(good, expression);
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "bad-signed.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::InvalidSource, "expression: {expression}");
    }

    let unsigned = base
        .replace("sint32 value = 1", "uint32 value = 1")
        .replace(good, "{ OP: EQ ARG: { REF: \"value\" } ARG: { S: -2 } }");
    let bytes = compile_authoring(&unsigned);
    let error = PlanStore::default()
        .load(
            "bad-signed-constant.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c5_signed_lt_guards_control_guarded_scalar_presence() {
    let source = r#"syntax = "proto3";
package psgg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psgg.SignedGuard" };
message SignedGuard {
  option (codec.SEQUENCE) = true;
  sint32 boundary = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: LT ARG: { REF: "boundary" } ARG: { S: 0 } }
    RECEIVE: { OP: LT ARG: { REF: "boundary" } ARG: { S: 0 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("psgg.SignedGuard").unwrap();
    let (boundary, value, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xFE, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let present_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed guard present decode steps: {present_decode_steps}");

    let mut present = EncodeInput::new();
    present.insert(boundary, Value::sint(8, -2).unwrap());
    present.insert(value, Value::uint(8, 0xAA).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xFE, 0xAA, 0x42]);
    let present_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed guard present encode steps: {present_encode_steps}");

    let decoded = decode_plan(&plan, &[0x02, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(value).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed guard absent decode steps: {absent_decode_steps}");

    let mut absent = EncodeInput::new();
    absent.insert(boundary, Value::sint(8, 2).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x42]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed guard absent encode steps: {absent_encode_steps}");
}

fn enum_compare_check_source() -> &'static str {
    r#"syntax = "proto3";
package pec;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pec.EnumCompare" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message EnumCompare {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "cmp" TEST_EXPR: __EXPR__ };
  Color color = 1 [(codec.BITS) = 4];
  uint32 tail = 2 [(codec.BITS) = 4];
}
"#
}

#[test]
fn c2_enum_refs_compare_through_their_mapped_unsigned_codes() {
    let expressions = [
        "{ OP: EQ ARG: { REF: \"color\" } ARG: { U: 5 } }",
        "{ OP: LT ARG: { REF: \"color\" } ARG: { U: 6 } }",
        "{ OP: EQ ARG: { OP: MASK ARG: { REF: \"color\" } ARG: { U: 3 } } ARG: { U: 1 } }",
    ];
    for expression in expressions {
        let source = enum_compare_check_source().replace("__EXPR__", expression);
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("pec.EnumCompare").unwrap();
        let color_id = plan.contract.enum_by_name("pec.Color").unwrap().id;
        let (color, tail) = (message.fields[0].id, message.fields[1].id);
        let limits = roomy_call(bytes.len());

        let decoded = decode_plan(&plan, &[0x5A], limits).unwrap();
        assert_eq!(decoded.end, BitOffset(8));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(color),
            Some(&Presence::Present(Value::Enum {
                enum_id: color_id,
                number: 1
            }))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("enum check valid decode steps ({expression}): {decode_steps}");

        let mut input = EncodeInput::new();
        input.insert(color, Value::enum_number(color_id, 1));
        input.insert(tail, Value::uint(4, 0xA).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![0x5A]);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("enum check valid encode steps ({expression}): {encode_steps}");

        let error = decode_plan(&plan, &[0x7A], limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(8)));
        let invalid_decode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("enum check invalid decode steps ({expression}): {invalid_decode_steps}");

        let mut invalid = EncodeInput::new();
        invalid.insert(color, Value::enum_number(color_id, 2));
        invalid.insert(tail, Value::uint(4, 0xA).unwrap());
        let error = encode_plan(&plan, &invalid, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(8)));
        let invalid_encode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("enum check invalid encode steps ({expression}): {invalid_encode_steps}");
    }

    let base = enum_compare_check_source().replace(
        "__EXPR__",
        "{ OP: EQ ARG: { REF: \"color\" } ARG: { U: 5 } }",
    );
    for expression in [
        "{ OP: EQ ARG: { REF: \"color\" } ARG: { B: true } }",
        "{ OP: EQ ARG: { REF: \"color\" } ARG: { S: 5 } }",
    ] {
        let source = base.replace(
            "{ OP: EQ ARG: { REF: \"color\" } ARG: { U: 5 } }",
            expression,
        );
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "bad-enum-compare.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::InvalidSource, "expression: {expression}");
    }
}

#[test]
fn c5_enum_equality_guards_control_guarded_scalar_presence() {
    let source = r#"syntax = "proto3";
package pegg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pegg.EnumGuard" };
enum Kind {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message EnumGuard {
  option (codec.SEQUENCE) = true;
  Kind kind = 1 [(codec.BITS) = 4];
  uint32 value = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "kind" } ARG: { U: 5 } }
    RECEIVE: { OP: EQ ARG: { REF: "kind" } ARG: { U: 5 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 4];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pegg.EnumGuard").unwrap();
    let kind_id = plan.contract.enum_by_name("pegg.Kind").unwrap().id;
    let (kind, value, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x5A, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let present_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("enum guard present decode steps: {present_decode_steps}");

    let mut present = EncodeInput::new();
    present.insert(kind, Value::enum_number(kind_id, 1));
    present.insert(value, Value::uint(8, 0xAA).unwrap());
    present.insert(tail, Value::uint(4, 0xA).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x5A, 0xAA]);
    let present_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("enum guard present encode steps: {present_encode_steps}");

    let decoded = decode_plan(&plan, &[0x7A], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(value).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("enum guard absent decode steps: {absent_decode_steps}");

    let mut absent = EncodeInput::new();
    absent.insert(kind, Value::enum_number(kind_id, 2));
    absent.insert(tail, Value::uint(4, 0xA).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x7A]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("enum guard absent encode steps: {absent_encode_steps}");
}

#[test]
fn c2_signed_arithmetic_checks_use_i64_checked_operations() {
    let expressions = [
        "{ OP: EQ ARG: { OP: ADD ARG: { REF: \"value\" } ARG: { S: 1 } } ARG: { S: -1 } }",
        "{ OP: EQ ARG: { OP: SUB ARG: { REF: \"value\" } ARG: { S: 1 } } ARG: { S: -3 } }",
        "{ OP: EQ ARG: { OP: MUL ARG: { REF: \"value\" } ARG: { S: 2 } } ARG: { S: -4 } }",
        "{ OP: EQ ARG: { OP: DIV_EXACT ARG: { REF: \"value\" } ARG: { S: 2 } } ARG: { S: -1 } }",
    ];
    for expression in expressions {
        let source = signed_check_source().replace("__EXPR__", expression);
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("psgn.SignedCheck").unwrap();
        let (value, tail) = (message.fields[0].id, message.fields[1].id);
        let limits = roomy_call(bytes.len());

        let decoded = decode_plan(&plan, &[0xFE, 0x42], limits).unwrap();
        assert_eq!(decoded.end, BitOffset(16));
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed arithmetic valid decode steps ({expression}): {decode_steps}");

        let mut input = EncodeInput::new();
        input.insert(value, Value::sint(8, -2).unwrap());
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![0xFE, 0x42]);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed arithmetic valid encode steps ({expression}): {encode_steps}");

        let error = decode_plan(&plan, &[0x02, 0x42], limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(16)));
        let invalid_decode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed arithmetic invalid decode steps ({expression}): {invalid_decode_steps}");

        let mut invalid = EncodeInput::new();
        invalid.insert(value, Value::sint(8, 2).unwrap());
        invalid.insert(tail, Value::uint(8, 0x42).unwrap());
        let error = encode_plan(&plan, &invalid, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(16)));
        let invalid_encode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed arithmetic invalid encode steps ({expression}): {invalid_encode_steps}");
    }

    let nonexact = signed_check_source().replace(
        "__EXPR__",
        "{ OP: EQ ARG: { OP: DIV_EXACT ARG: { REF: \"value\" } ARG: { S: 3 } } ARG: { S: 0 } }",
    );
    let (bytes, plan) = authoring_plan(&nonexact);
    let message = plan.contract.message("psgn.SignedCheck").unwrap();
    let limits = roomy_call(bytes.len());
    let error = decode_plan(&plan, &[0xFE, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::ArithmeticOverflow);
    assert_eq!(error.bit, Some(BitOffset(16)));
    let nonexact_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed nonexact division steps: {nonexact_steps}");
    let mut input = EncodeInput::new();
    input.insert(message.fields[0].id, Value::sint(8, -2).unwrap());
    input.insert(message.fields[1].id, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::ArithmeticOverflow);
    assert_eq!(error.bit, Some(BitOffset(16)));
}

#[test]
fn c5_signed_arithmetic_guards_control_guarded_scalar_presence() {
    let source = r#"syntax = "proto3";
package psga;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psga.SignedAddGuard" };
message SignedAddGuard {
  option (codec.SEQUENCE) = true;
  sint32 boundary = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: LT ARG: { OP: ADD ARG: { REF: "boundary" } ARG: { S: 2 } } ARG: { S: 0 } }
    RECEIVE: { OP: LT ARG: { OP: ADD ARG: { REF: "boundary" } ARG: { S: 2 } } ARG: { S: 0 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("psga.SignedAddGuard").unwrap();
    let (boundary, value, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xFC, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let present_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed arithmetic guard present decode steps: {present_decode_steps}");

    let mut present = EncodeInput::new();
    present.insert(boundary, Value::sint(8, -4).unwrap());
    present.insert(value, Value::uint(8, 0xAA).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xFC, 0xAA, 0x42]);
    let present_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed arithmetic guard present encode steps: {present_encode_steps}");

    let decoded = decode_plan(&plan, &[0x00, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(value).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed arithmetic guard absent decode steps: {absent_decode_steps}");

    let mut absent = EncodeInput::new();
    absent.insert(boundary, Value::sint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x42]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed arithmetic guard absent encode steps: {absent_encode_steps}");
}

#[test]
fn c2_signed_scalar_if_selects_signed_branches_in_checks() {
    let expressions = [
        (
            "{ OP: EQ ARG: { OP: IF ARG: { PRESENT: \"value\" } ARG: { REF: \"value\" } ARG: { S: 0 } } ARG: { S: -2 } }",
            0xFEu8,
            0x02u8,
        ),
        (
            "{ OP: EQ ARG: { OP: IF ARG: { OP: EQ ARG: { REF: \"value\" } ARG: { S: 0 } } ARG: { S: 0 } ARG: { S: 1 } } ARG: { S: 0 } }",
            0x00u8,
            0x02u8,
        ),
    ];
    for (expression, valid_value, invalid_value) in expressions {
        let source = signed_check_source().replace("__EXPR__", expression);
        let (bytes, plan) = authoring_plan(&source);
        let message = plan.contract.message("psgn.SignedCheck").unwrap();
        let (value, tail) = (message.fields[0].id, message.fields[1].id);
        let limits = roomy_call(bytes.len());

        let decoded = decode_plan(&plan, &[valid_value, 0x42], limits).unwrap();
        assert_eq!(decoded.end, BitOffset(16));
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed if valid decode steps ({expression}): {decode_steps}");

        let signed_value = if valid_value == 0xFE { -2 } else { 0 };
        let mut input = EncodeInput::new();
        input.insert(value, Value::sint(8, signed_value).unwrap());
        input.insert(tail, Value::uint(8, 0x42).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![valid_value, 0x42]);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed if valid encode steps ({expression}): {encode_steps}");

        let error = decode_plan(&plan, &[invalid_value, 0x42], limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(16)));
        let invalid_decode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed if invalid decode steps ({expression}): {invalid_decode_steps}");

        let mut invalid = EncodeInput::new();
        invalid.insert(value, Value::sint(8, 2).unwrap());
        invalid.insert(tail, Value::uint(8, 0x42).unwrap());
        let error = encode_plan(&plan, &invalid, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidConditionState);
        assert_eq!(error.bit, Some(BitOffset(16)));
        let invalid_encode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
        eprintln!("signed if invalid encode steps ({expression}): {invalid_encode_steps}");
    }
}

#[test]
fn c5_signed_scalar_if_guards_control_guarded_scalar_presence() {
    let source = r#"syntax = "proto3";
package psig;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psig.SignedIfGuard" };
message SignedIfGuard {
  option (codec.SEQUENCE) = true;
  sint32 boundary = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: LT ARG: { OP: IF ARG: { PRESENT: "boundary" } ARG: { REF: "boundary" } ARG: { S: 0 } } ARG: { S: 0 } }
    RECEIVE: { OP: LT ARG: { OP: IF ARG: { PRESENT: "boundary" } ARG: { REF: "boundary" } ARG: { S: 0 } } ARG: { S: 0 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("psig.SignedIfGuard").unwrap();
    let (boundary, value, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xFE, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let present_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed if guard present decode steps: {present_decode_steps}");

    let mut present = EncodeInput::new();
    present.insert(boundary, Value::sint(8, -2).unwrap());
    present.insert(value, Value::uint(8, 0xAA).unwrap());
    present.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xFE, 0xAA, 0x42]);
    let present_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed if guard present encode steps: {present_encode_steps}");

    let decoded = decode_plan(&plan, &[0x02, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(value).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed if guard absent decode steps: {absent_decode_steps}");

    let mut absent = EncodeInput::new();
    absent.insert(boundary, Value::sint(8, 2).unwrap());
    absent.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x42]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("signed if guard absent encode steps: {absent_encode_steps}");
}

#[test]
fn c1_enum_scalars_use_declared_byte_and_bit_order() {
    let little = r#"syntax = "proto3";
package pel;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pel.EnumLittle" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 0x1234];
}
message EnumLittle {
  option (codec.SEQUENCE) = true;
  Color color = 1 [(codec.BITS) = 16, (codec.LAYOUT) = { LITTLE_ENDIAN: true }];
}
"#;
    let (bytes, plan) = authoring_plan(little);
    let message = plan.contract.message("pel.EnumLittle").unwrap();
    let color_id = plan.contract.enum_by_name("pel.Color").unwrap().id;
    let color = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x34, 0x12], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(color),
        Some(&Presence::Present(Value::Enum {
            enum_id: color_id,
            number: 1
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("enum little decode steps: {decode_steps}");
    let mut input = EncodeInput::new();
    input.insert(color, Value::enum_number(color_id, 1));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x34, 0x12]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("enum little encode steps: {encode_steps}");

    let lsb = r#"syntax = "proto3";
package pel;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pel.EnumLsb" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
}
message EnumLsb {
  option (codec.SEQUENCE) = true;
  Color color = 1 [(codec.BITS) = 8, (codec.LAYOUT) = { LSB_FIRST: true }];
}
"#;
    let (bytes, plan) = authoring_plan(lsb);
    let message = plan.contract.message("pel.EnumLsb").unwrap();
    let color = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xA0], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(color),
        Some(&Presence::Present(Value::Enum {
            enum_id: color_id,
            number: 1
        }))
    );
    let lsb_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("enum lsb decode steps: {lsb_decode_steps}");
    let mut input = EncodeInput::new();
    input.insert(color, Value::enum_number(color_id, 1));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA0]);
    let lsb_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("enum lsb encode steps: {lsb_encode_steps}");
}

#[test]
fn c6_repeated_enum_elements_use_declared_bit_order() {
    let source = r#"syntax = "proto3";
package perl;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".perl.EnumLayoutRepeats" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message EnumLayoutRepeats {
  option (codec.SEQUENCE) = true;
  repeated Color colors = 1 [(codec.BITS) = 4, (codec.LAYOUT) = { LSB_FIRST: true }, (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }];
  uint32 tail = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("perl.EnumLayoutRepeats").unwrap();
    let color_id = plan.contract.enum_by_name("perl.Color").unwrap().id;
    let (colors, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0xAE, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(colors),
        Some(&Presence::Present(Value::repeated(
            colors,
            vec![
                Value::enum_number(color_id, 1),
                Value::enum_number(color_id, 2)
            ]
        )))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x33
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("repeated enum lsb decode steps: {decode_steps}");
    let mut input = EncodeInput::new();
    input.insert(
        colors,
        Value::repeated(
            colors,
            vec![
                Value::enum_number(color_id, 1),
                Value::enum_number(color_id, 2),
            ],
        ),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xAE, 0x33]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    eprintln!("repeated enum lsb encode steps: {encode_steps}");
}

#[test]
fn c3_c5_guarded_fixed_rest_frames_validate_suffix_and_execute() {
    let message_source = r#"syntax = "proto3";
package pgrst;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgrst.GuardedRestMsg" };
message GuardedRestMsg {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  Inner body = 2 [(codec.FRAME) = { REST: true RESERVE_BITS: 8 }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "head" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "head" } ARG: { U: 1 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(message_source);
    let rest = plan.contract.message("pgrst.GuardedRestMsg").unwrap();
    let inner = plan.contract.message("pgrst.Inner").unwrap();
    let (head, tail) = (rest.fields[0].id, rest.fields[2].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 48);
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 1).unwrap());
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    input.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x12, 0x34, 0x56]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 54);

    let decoded = decode_plan(&plan, &[0x00, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(a).is_none());
    assert!(fields.get(b).is_none());
    let absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode_steps, 25);
    let mut absent = EncodeInput::new();
    absent.insert(head, Value::uint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x56]);
    let absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_encode_steps, 28);

    let bad_source = message_source.replace("RESERVE_BITS: 8", "RESERVE_BITS: 16");
    let bytes = compile_authoring(&bad_source);
    let error = PlanStore::default()
        .load(
            "guarded-rest-message-mismatch.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);

    let octet_source = r#"syntax = "proto3";
package pgrst;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgrst.GuardedRestOctet" };
message GuardedRestOctet {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { FIXED: 2 } }, (codec.FRAME) = { REST: true RESERVE_BITS: 8 }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "head" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "head" } ARG: { U: 1 } }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(octet_source);
    let message = plan.contract.message("pgrst.GuardedRestOctet").unwrap();
    let (head, data, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let octet_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(octet_decode_steps, 28);
    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 1).unwrap());
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x12, 0x34, 0x56]);
    let octet_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(octet_encode_steps, 32);

    let decoded = decode_plan(&plan, &[0x00, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert!(fields.get(data).is_none());
    let octet_absent_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(octet_absent_decode_steps, 25);
    let mut absent = EncodeInput::new();
    absent.insert(head, Value::uint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x56).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x56]);
    let octet_absent_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(octet_absent_encode_steps, 28);

    let bad_source = octet_source.replace("RESERVE_BITS: 8", "RESERVE_BITS: 16");
    let bytes = compile_authoring(&bad_source);
    let error = PlanStore::default()
        .load(
            "guarded-rest-octet-mismatch.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c3_prefixed_octets_admit_fixed_and_omitted_size_constraints() {
    let base = prefixed_octet_source();
    let fixed_source = base.replace("SIZE: { RANGE: { MIN: 1 MAX: 4 } }", "SIZE: { FIXED: 2 }");
    let (bytes, plan) = authoring_plan(&fixed_source);
    let message = plan.contract.message("pp.Item").unwrap();
    let data = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x12, 0x34], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![0x12, 0x34])))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 16);

    let mut input = EncodeInput::new();
    input.insert(data, Value::bytes_value(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x12, 0x34]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 18);

    let error = decode_plan(&plan, &[0x01, 0x12], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));

    let missing_source = base.replace(
        "(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, ",
        "",
    );
    let (bytes, plan) = authoring_plan(&missing_source);
    let message = plan.contract.message("pp.Item").unwrap();
    let data = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x12, 0x34, 0x56], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(vec![
            0x12, 0x34, 0x56
        ])))
    );
    let missing_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(missing_decode_steps, 17);

    let mut input = EncodeInput::new();
    input.insert(data, Value::bytes_value(vec![0x12, 0x34, 0x56]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x12, 0x34, 0x56]);
    let missing_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(missing_encode_steps, 19);

    let decoded = decode_plan(&plan, &[0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(data),
        Some(&Presence::Present(Value::bytes_value(Vec::new())))
    );
    let empty_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(empty_steps, 14);

    let too_large = fixed_source.replace("SIZE: { FIXED: 2 }", "SIZE: { FIXED: 256 }");
    let bytes = compile_authoring(&too_large);
    let error = PlanStore::default()
        .load(
            "prefixed-too-large.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);
}

#[test]
fn c3_octet_size_min_beyond_frame_capacity_rejects_at_load() {
    let range = "SIZE: { RANGE: { MIN: 1 MAX: 4 } }";
    let too_high = "SIZE: { RANGE: { MIN: 256 MAX: 300 } }";
    let sources = [
        ("prefixed", prefixed_octet_source().replace(range, too_high)),
        ("length", length_octet_source().replace(range, too_high)),
    ];
    for (name, source) in sources {
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                &format!("{name}-size-capacity.pb"),
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::ContradictoryOption, "{name}");
    }
}

#[test]
fn c4_fact_key_tables_select_through_mapped_enum_values() {
    let source = r#"syntax = "proto3";
package pet;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pet.EnumTable"
  SET: {
    NAME: "enumtable" WIDTH: 4
    ROW: { ID: "red" KEY: 5 MEMBER: 2 }
    ROW: { ID: "green" KEY: 7 MEMBER: 3 }
  }
};
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message EnumTable {
  option (codec.SEQUENCE) = true;
  Color color = 1 [(codec.BITS) = 4];
  oneof body {
    option (codec.CHOICE) = { TABLE: "enumtable" KEY: { REF: "color" } };
    uint32 a = 2 [(codec.BITS) = 4];
    uint32 b = 3 [(codec.BITS) = 4];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pet.EnumTable").unwrap();
    let color_id = plan.contract.enum_by_name("pet.Color").unwrap().id;
    let (color, a, b) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    for (wire, enum_number, member, expected_decode, expected_encode) in
        [(0x5Au8, 1i64, a, 17, 18), (0x7Au8, 2i64, b, 18, 19)]
    {
        let decoded = decode_plan(&plan, &[wire], limits).unwrap();
        assert_eq!(decoded.end, BitOffset(8));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(color),
            Some(&Presence::Present(Value::Enum {
                enum_id: color_id,
                number: enum_number
            }))
        );
        assert_eq!(
            fields.get(member),
            Some(&Presence::Present(Value::UInt {
                width: 4,
                value: 0xA
            }))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, expected_decode);

        let mut input = EncodeInput::new();
        input.insert(color, Value::enum_number(color_id, enum_number));
        input.insert(member, Value::uint(4, 0xA).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![wire]);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert!(encode_steps >= expected_encode);
    }
}

#[test]
fn c4_fact_key_tables_select_through_boolean_values() {
    let source = r#"syntax = "proto3";
package pbt;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pbt.BooleanTable"
  SET: {
    NAME: "booltable" WIDTH: 1
    ROW: { ID: "off" KEY: 0 MEMBER: 2 }
    ROW: { ID: "on" KEY: 1 MEMBER: 3 }
  }
};
message BooleanTable {
  option (codec.SEQUENCE) = true;
  bool flag = 1 [(codec.BITS) = 1];
  oneof body {
    option (codec.CHOICE) = { TABLE: "booltable" KEY: { REF: "flag" } };
    uint32 a = 2 [(codec.BITS) = 1];
    uint32 b = 3 [(codec.BITS) = 1];
  }
  uint32 tail = 4 [(codec.BITS) = 6];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pbt.BooleanTable").unwrap();
    let (flag, a, b, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());

    for (wire, flag_value, member, expected_decode, expected_encode) in
        [(0x6Au8, false, a, 18, 19), (0xEAu8, true, b, 19, 20)]
    {
        let decoded = decode_plan(&plan, &[wire], limits).unwrap();
        assert_eq!(decoded.end, BitOffset(8));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(flag),
            Some(&Presence::Present(Value::Bool(flag_value)))
        );
        assert_eq!(
            fields.get(member),
            Some(&Presence::Present(Value::UInt { width: 1, value: 1 }))
        );
        assert_eq!(
            fields.get(tail),
            Some(&Presence::Present(Value::UInt {
                width: 6,
                value: 0x2A
            }))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, expected_decode);

        let mut input = EncodeInput::new();
        input.insert(flag, Value::Bool(flag_value));
        input.insert(member, Value::uint(1, 1).unwrap());
        input.insert(tail, Value::uint(6, 0x2A).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, vec![wire]);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert!(encode_steps >= expected_encode);
    }
}

#[test]
fn c4_table_value_arms_support_scalar_kinds_and_layouts() {
    let enum_source = r#"syntax = "proto3";
package pta;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pta.EnumArm"
  SET: { NAME: "colors" WIDTH: 8 ROW: { ID: "red" KEY: 1 MEMBER: 2 } }
};
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
}
message EnumArm {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "colors" KEY: { REF: "key" } };
    Color color = 2 [(codec.BITS) = 8, (codec.LAYOUT) = { LSB_FIRST: true }];
  }
}
"#;
    let (bytes, plan) = authoring_plan(enum_source);
    let message = plan.contract.message("pta.EnumArm").unwrap();
    let color_id = plan.contract.enum_by_name("pta.Color").unwrap().id;
    let (key, color) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xA0], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(color),
        Some(&Presence::Present(Value::Enum {
            enum_id: color_id,
            number: 1
        }))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 25);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(color, Value::enum_number(color_id, 1));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xA0]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 29);

    let bool_source = r#"syntax = "proto3";
package pta;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pta.BooleanArm"
  SET: { NAME: "bools" WIDTH: 8 ROW: { ID: "on" KEY: 1 MEMBER: 2 } }
};
message BooleanArm {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "bools" KEY: { REF: "key" } };
    bool flag = 2 [(codec.BITS) = 1];
  }
  uint32 tail = 3 [(codec.BITS) = 7];
}
"#;
    let (bytes, plan) = authoring_plan(bool_source);
    let message = plan.contract.message("pta.BooleanArm").unwrap();
    let (key, flag, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(flag),
        Some(&Presence::Present(Value::Bool(true)))
    );
    let boolean_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(boolean_decode_steps, 26);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(flag, Value::Bool(true));
    input.insert(tail, Value::uint(7, 0x2A).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA]);
    let boolean_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(boolean_encode_steps, 31);

    let signed_source = r#"syntax = "proto3";
package pta;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pta.SignedArm"
  SET: { NAME: "signedarms" WIDTH: 8 ROW: { ID: "value" KEY: 1 MEMBER: 2 } }
};
message SignedArm {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "signedarms" KEY: { REF: "key" } };
    sint32 value = 2 [(codec.BITS) = 8, (codec.INTEGER) = { SIGNED_RANGE: { MIN: -2 MAX: 2 } }];
  }
}
"#;
    let (bytes, plan) = authoring_plan(signed_source);
    let message = plan.contract.message("pta.SignedArm").unwrap();
    let (key, value) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xFE], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::sint(8, -2).unwrap()))
    );
    let signed_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(signed_decode_steps, 25);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(value, Value::sint(8, -2).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xFE]);
    let signed_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(signed_encode_steps, 29);
}

#[test]
fn c4_inline_case_arms_support_scalar_kinds_and_constraints() {
    let enum_source = r#"syntax = "proto3";
package pic;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pic.EnumInline" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 0x5A];
}
message EnumInline {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { BIT_OFFSET: 0 BIT_WIDTH: 4 };
    Color color = 1 [(codec.CASE) = 5, (codec.BITS) = 8];
  }
}
"#;
    let (bytes, plan) = authoring_plan(enum_source);
    let message = plan.contract.message("pic.EnumInline").unwrap();
    let color_id = plan.contract.enum_by_name("pic.Color").unwrap().id;
    let color = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x5A], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(color),
        Some(&Presence::Present(Value::Enum {
            enum_id: color_id,
            number: 1
        }))
    );
    let enum_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(enum_decode_steps, 18);
    let mut input = EncodeInput::new();
    input.insert(color, Value::enum_number(color_id, 1));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x5A]);
    let enum_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(enum_encode_steps, 16);

    let bool_source = r#"syntax = "proto3";
package pic;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pic.BoolInline" };
message BoolInline {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { BIT_OFFSET: 0 BIT_WIDTH: 1 };
    bool flag = 1 [(codec.CASE) = 1, (codec.BITS) = 1];
  }
  uint32 tail = 2 [(codec.BITS) = 7];
}
"#;
    let (bytes, plan) = authoring_plan(bool_source);
    let message = plan.contract.message("pic.BoolInline").unwrap();
    let (flag, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(flag),
        Some(&Presence::Present(Value::Bool(true)))
    );
    let bool_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(bool_decode_steps, 16);
    let mut input = EncodeInput::new();
    input.insert(flag, Value::Bool(true));
    input.insert(tail, Value::uint(7, 0x2A).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA]);
    let bool_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(bool_encode_steps, 18);

    let signed_source = r#"syntax = "proto3";
package pic;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pic.SignedInline" };
message SignedInline {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { BIT_OFFSET: 0 BIT_WIDTH: 4 };
    sint32 value = 1 [(codec.CASE) = 0, (codec.BITS) = 8, (codec.INTEGER) = { SIGNED_RANGE: { MIN: -2 MAX: 2 } }];
  }
}
"#;
    let (bytes, plan) = authoring_plan(signed_source);
    let message = plan.contract.message("pic.SignedInline").unwrap();
    let value = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::sint(8, 2).unwrap()))
    );
    let signed_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(signed_decode_steps, 18);
    let mut input = EncodeInput::new();
    input.insert(value, Value::sint(8, 2).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02]);
    let signed_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(signed_encode_steps, 16);

    let error = decode_plan(&plan, &[0x03], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
}

#[test]
fn c2_c5_choice_arm_presence_is_visible_to_guards_and_checks() {
    let source = r#"syntax = "proto3";
package pcpa;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pcpa.ChoicePresence" };
message ChoicePresence {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "chosen" TEST_EXPR: { OP: OR ARG: { PRESENT: "a" } ARG: { PRESENT: "b" } } };
  oneof body {
    option (codec.CHOICE) = { BIT_OFFSET: 0 BIT_WIDTH: 4 };
    uint32 a = 1 [(codec.CASE) = 10, (codec.BITS) = 8];
    uint32 b = 2 [(codec.CASE) = 11, (codec.BITS) = 8];
  }
  uint32 after = 3 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { PRESENT: "a" }
    RECEIVE: { PRESENT: "a" }
  }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pcpa.ChoicePresence").unwrap();
    let (a, b, after) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xA5, 0x55], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0xA5).unwrap()))
    );
    assert_eq!(
        fields.get(after),
        Some(&Presence::Present(Value::uint(8, 0x55).unwrap()))
    );
    let a_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(a_decode_steps, 30);

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 0xA5).unwrap());
    input.insert(after, Value::uint(8, 0x55).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xA5, 0x55]);
    let a_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(a_encode_steps, 29);

    let decoded = decode_plan(&plan, &[0xB7], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(8, 0xB7).unwrap()))
    );
    assert!(fields.get(after).is_none());
    let b_decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(b_decode_steps, 23);

    let mut input = EncodeInput::new();
    input.insert(b, Value::uint(8, 0xB7).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xB7]);
    let b_encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(b_encode_steps, 20);
}

#[test]
fn c2_parent_scope_references_read_earlier_unconditional_scalars() {
    let source = r#"syntax = "proto3";
package puni;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".puni.Parent" };
message Parent {
  option (codec.SEQUENCE) = true;
  uint32 flag = 1 [(codec.BITS) = 8];
  Child child = 2 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
}
message Child {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "parent" TEST_EXPR: { OP: EQ ARG: { REF: "../flag" } ARG: { U: 1 } } };
  uint32 payload = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let parent = plan.contract.message("puni.Parent").unwrap();
    let child = plan.contract.message("puni.Child").unwrap();
    let flag = parent.fields[0].id;
    let payload = child.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 29);

    let mut input = EncodeInput::new();
    input.insert(flag, Value::uint(8, 1).unwrap());
    input.insert(payload, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 33);

    let error = decode_plan(&plan, &[0x00, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.path, "puni.Child.CHECK[parent]");
    let reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(reject_steps, 28);

    let mut invalid = EncodeInput::new();
    invalid.insert(flag, Value::uint(8, 0).unwrap());
    invalid.insert(payload, Value::uint(8, 0xAA).unwrap());
    let error = encode_plan(&plan, &invalid, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);
}

#[test]
fn c2_parent_scope_presence_reads_guarded_parent_fields() {
    let source = r#"syntax = "proto3";
package ppar;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".ppar.Parent" };
message Parent {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 extra = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
  Child child = 3 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
}
message Child {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "parent-present" TEST_EXPR: { PRESENT: "../extra" } };
  uint32 payload = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let parent = plan.contract.message("ppar.Parent").unwrap();
    let child = plan.contract.message("ppar.Child").unwrap();
    let (flags, extra) = (parent.fields[0].id, parent.fields[1].id);
    let payload = child.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xAA, 0x55], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 40);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(extra, Value::uint(8, 0xAA).unwrap());
    input.insert(payload, Value::uint(8, 0x55).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA, 0x55]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 45);

    let error = decode_plan(&plan, &[0x00, 0x55], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.path, "ppar.Child.CHECK[parent-present]");
    let reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(reject_steps, 30);

    let mut invalid = EncodeInput::new();
    invalid.insert(flags, Value::uint(8, 0).unwrap());
    invalid.insert(payload, Value::uint(8, 0x55).unwrap());
    let error = encode_plan(&plan, &invalid, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
}

#[test]
fn c2_ordered_list_checks_accept_boolean_repeated_elements() {
    let followed_source = r#"syntax = "proto3";
package pord;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pord.Ordered" };
message Ordered {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "follow" KIND: FOLLOWED_BY SLOT: "xs" A: 1 B: 0 };
  repeated bool xs = 1 [(codec.BITS) = 1, (codec.SEQUENCE_OF) = {
    COUNT: { FIXED: 8 } MAX_PHYSICAL: 8
  }];
}
"#;
    let (bytes, plan) = authoring_plan(followed_source);
    let message = plan.contract.message("pord.Ordered").unwrap();
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x80], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 30);

    let error = decode_plan(&plan, &[0xC0], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.path, "pord.Ordered.CHECK[follow]");
    let reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(reject_steps, 24);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::boolean(true)]
                .into_iter()
                .chain((0..7).map(|_| Value::boolean(false)))
                .collect(),
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x80]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 32);

    let mut bad = EncodeInput::new();
    bad.insert(
        values,
        Value::repeated(values, vec![Value::boolean(true); 8]),
    );
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.path, "pord.Ordered.CHECK[follow]");
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 16);

    let adjacent_source = r#"syntax = "proto3";
package pord;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pord.Ordered" };
message Ordered {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "adjacent" KIND: ADJACENT_PAIRS SLOT: "xs" A: 1 B: 0 PHYSICAL: true
  };
  repeated bool xs = 1 [(codec.BITS) = 1, (codec.SEQUENCE_OF) = {
    COUNT: { FIXED: 8 } MAX_PHYSICAL: 8
  }];
}
"#;
    let (bytes, plan) = authoring_plan(adjacent_source);
    let message = plan.contract.message("pord.Ordered").unwrap();
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 30);

    let error = decode_plan(&plan, &[0x80], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.path, "pord.Ordered.CHECK[adjacent]");
    let reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(reject_steps, 25);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            [true, false, true, false, true, false, true, false]
                .into_iter()
                .map(Value::boolean)
                .collect(),
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 32);
}

#[test]
fn c2_present_can_observe_derived_span_carriers() {
    let bytes_source = r#"syntax = "proto3";
package pc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pc.Span" };
message Span {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "carrier" TEST_EXPR: { PRESENT: "n" } };
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  bytes body = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(bytes_source);
    let message = plan.contract.message("pc.Span").unwrap();
    let (n, body) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x12, 0x34], limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 26);

    let mut input = EncodeInput::new();
    input.insert(body, Value::Bytes(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x02, 0x12, 0x34]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 28);

    let mut stale = EncodeInput::new();
    stale.insert(n, Value::uint(8, 2).unwrap());
    stale.insert(body, Value::Bytes(vec![0x12, 0x34]));
    let error = encode_plan(&plan, &stale, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);

    let scalar_source = r#"syntax = "proto3";
package psc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psc.SpanCase" };
message SpanCase {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "carrier" TEST_EXPR: { PRESENT: "n" } };
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  uint32 body = 2 [(codec.BITS) = 8, (codec.FRAME) = { PREFIX_BITS: 8 IGNORE_SUFFIX: true }];
}
"#;
    let (bytes, plan) = authoring_plan(scalar_source);
    let message = plan.contract.message("psc.SpanCase").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x07, 0xFF], limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 33);

    let mut input = EncodeInput::new();
    input.insert(body, Value::uint(8, 7).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x07]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 34);
}

#[test]
fn c2_value_refs_read_derived_span_carriers() {
    let with_check = |source: &str, value: u64| {
        source.replace(
            "  option (codec.SEQUENCE) = true;",
            &format!(
                "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = {{ ID: \"carrier\" TEST_EXPR: {{ OP: EQ ARG: {{ REF: \"n\" }} ARG: {{ U: {value} }} }} }};"
            ),
        )
    };

    let source = with_check(span_subset_source(), 3);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("ps.Span").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x12, 0x34], limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 27);
    let mut input = EncodeInput::new();
    input.insert(body, Value::Bytes(vec![0x12, 0x34]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x02, 0x12, 0x34]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 29);

    let source = with_check(span_subset_source(), 4);
    let (bytes, plan) = authoring_plan(&source);
    let limits = roomy_call(bytes.len());
    let error = decode_plan(&plan, &[0x03, 0x02, 0x12, 0x34], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(32)));
    assert_eq!(error.path, "ps.Span.CHECK[carrier]");
    let reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(reject_steps, 27);
    let mut input = EncodeInput::new();
    input.insert(body, Value::Bytes(vec![0x12, 0x34]));
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(32)));
    assert_eq!(error.path, "ps.Span.CHECK[carrier]");
    let encode_reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_reject_steps, 9);

    let source = with_check(span_case_source(), 2);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("psc.SpanCase").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0x01, 0x07], limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 33);
    let mut input = EncodeInput::new();
    input.insert(body, Value::uint(8, 7).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x07]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 35);

    let source = with_check(span_case_source(), 3);
    let (bytes, plan) = authoring_plan(&source);
    let limits = roomy_call(bytes.len());
    let error = decode_plan(&plan, &[0x02, 0x01, 0x07], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.path, "psc.SpanCase.CHECK[carrier]");
    let scalar_reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(scalar_reject_steps, 33);

    let parent_source = r#"syntax = "proto3";
package ppc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".ppc.Parent" };
message Parent {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  bytes body = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
  Child child = 3 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
}
message Child {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "parent-carrier" TEST_EXPR: { OP: EQ ARG: { REF: "../n" } ARG: { U: 3 } } };
  uint32 payload = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(parent_source);
    let parent = plan.contract.message("ppc.Parent").unwrap();
    let child = plan.contract.message("ppc.Child").unwrap();
    let body = parent.fields[1].id;
    let payload = child.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x12, 0x34, 0xAA], limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 41);
    let mut input = EncodeInput::new();
    input.insert(body, Value::Bytes(vec![0x12, 0x34]));
    input.insert(payload, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x02, 0x12, 0x34, 0xAA]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 45);
}

#[test]
fn c2_value_refs_read_scalar_span_bodies() {
    let with_check = |source: &str, value: u64| {
        source.replace(
            "  option (codec.SEQUENCE) = true;",
            &format!(
                "  option (codec.SEQUENCE) = true;\n  option (codec.CHECK) = {{ ID: \"body\" TEST_EXPR: {{ OP: EQ ARG: {{ REF: \"body\" }} ARG: {{ U: {value} }} }} }};"
            ),
        )
    };

    let source = with_check(span_case_source(), 7);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("psc.SpanCase").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0x01, 0x07], limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 33);
    let mut input = EncodeInput::new();
    input.insert(body, Value::uint(8, 7).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x07]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 35);

    let source = with_check(span_case_source(), 8);
    let (bytes, plan) = authoring_plan(&source);
    let limits = roomy_call(bytes.len());
    let error = decode_plan(&plan, &[0x02, 0x01, 0x07], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.path, "psc.SpanCase.CHECK[body]");
    let reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(reject_steps, 33);
    let mut input = EncodeInput::new();
    input.insert(body, Value::uint(8, 7).unwrap());
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(24)));
    let encode_reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_reject_steps, 9);
}

#[test]
fn c2_ordered_list_checks_accept_enum_repeated_elements() {
    let followed_source = r#"syntax = "proto3";
package pre;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pre.Ordered" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message Ordered {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "follow" KIND: FOLLOWED_BY SLOT: "colors" A: 5 B: 7 };
  repeated Color colors = 1 [(codec.BITS) = 4, (codec.SEQUENCE_OF) = {
    COUNT: { FIXED: 2 } MAX_PHYSICAL: 2
  }];
}
"#;
    let (bytes, plan) = authoring_plan(followed_source);
    let message = plan.contract.message("pre.Ordered").unwrap();
    let color_id = plan.contract.enum_by_name("pre.Color").unwrap().id;
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x57], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 18);

    let error = decode_plan(&plan, &[0x55], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.path, "pre.Ordered.CHECK[follow]");
    let reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(reject_steps, 18);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::enum_number(color_id, 1),
                Value::enum_number(color_id, 2),
            ],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x57]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 20);

    let mut bad = EncodeInput::new();
    bad.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::enum_number(color_id, 1),
                Value::enum_number(color_id, 1),
            ],
        ),
    );
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.path, "pre.Ordered.CHECK[follow]");
    let encode_reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_reject_steps, 10);

    let adjacent_source = r#"syntax = "proto3";
package pre;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pre.Ordered" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message Ordered {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "adjacent" KIND: ADJACENT_PAIRS SLOT: "colors" A: 5 B: 7 PHYSICAL: true
  };
  repeated Color colors = 1 [(codec.BITS) = 4, (codec.SEQUENCE_OF) = {
    COUNT: { FIXED: 2 } MAX_PHYSICAL: 2
  }];
}
"#;
    let (bytes, plan) = authoring_plan(adjacent_source);
    let message = plan.contract.message("pre.Ordered").unwrap();
    let color_id = plan.contract.enum_by_name("pre.Color").unwrap().id;
    let values = message.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x57], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 18);

    let error = decode_plan(&plan, &[0x75], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.path, "pre.Ordered.CHECK[adjacent]");
    let reject_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(reject_steps, 17);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::enum_number(color_id, 1),
                Value::enum_number(color_id, 2),
            ],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x57]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 20);
}

#[test]
fn c2_ordered_list_checks_reject_signed_repeated_elements_at_load() {
    let source = r#"syntax = "proto3";
package psord;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psord.Ordered" };
message Ordered {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "follow" KIND: FOLLOWED_BY SLOT: "xs" A: 1 B: 2 };
  repeated sint32 xs = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { FIXED: 3 } MAX_PHYSICAL: 3
  }];
}
"#;
    let bytes = compile_authoring(source);
    let error = PlanStore::default()
        .load(
            "signed-ordered.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c4_fact_key_tables_accept_signed_ref_selectors() {
    let source = table_unit_source().replace("optional uint32 key", "optional sint32 key");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("ptc.UnitCase").unwrap();
    let (key, value) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(key),
        Some(&Presence::Present(Value::sint(8, 1).unwrap()))
    );
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::uint(8, 0x42).unwrap()))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 26);

    let error = decode_plan(&plan, &[0xFF], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    let negative_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(negative_steps, 14);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.path, "ptc.UnitCase.key");

    let mut input = EncodeInput::new();
    input.insert(key, Value::sint(8, 1).unwrap());
    input.insert(value, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 30);

    let mut negative = EncodeInput::new();
    negative.insert(key, Value::sint(8, -1).unwrap());
    negative.insert(value, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &negative, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    let negative_encode_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(negative_encode_steps, 6);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.path, "ptc.UnitCase.key");
}

#[test]
fn c6_count_field_ref_rejects_signed_sources_at_load() {
    let source = r#"syntax = "proto3";
package prsc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prsc.CountRef" };
message CountRef {
  option (codec.SEQUENCE) = true;
  sint32 n = 1 [(codec.BITS) = 8];
  repeated uint32 values = 2 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { FIELD_REF: "n" } MAX_PHYSICAL: 4
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#;
    let bytes = compile_authoring(source);
    let error = PlanStore::default()
        .load(
            "signed-count.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c3_length_frames_reject_signed_sources_at_load() {
    for source in [
        length_octet_source().replace("uint32 length", "sint32 length"),
        length_message_source().replace("uint32 length", "sint32 length"),
    ] {
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "signed-length.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }
}

#[test]
fn c2_c3_c4_c6_derived_carriers_feed_encode_consumers() {
    let count_source = r#"syntax = "proto3";
package pdef;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdef.SpanCount" };
message SpanCount {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  bytes body = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
  repeated uint32 values = 3 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { FIELD_REF: "n" } MAX_PHYSICAL: 8
  }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(count_source);
    let message = plan.contract.message("pdef.SpanCount").unwrap();
    let (body, values, tail) = (
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());
    let wire = [0x03, 0x02, 0x12, 0x34, 0x11, 0x22, 0x33, 0x44];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 62);
    let mut input = EncodeInput::new();
    input.insert(body, Value::bytes_value(vec![0x12, 0x34]));
    input.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::uint(8, 0x11).unwrap(),
                Value::uint(8, 0x22).unwrap(),
                Value::uint(8, 0x33).unwrap(),
            ],
        ),
    );
    input.insert(tail, Value::uint(8, 0x44).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 66);

    let octet_source = r#"syntax = "proto3";
package pdef;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdef.SpanLengthOctet" };
message SpanLengthOctet {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  bytes body = 2 [(codec.OCTET_STRING) = { SIZE: { FIXED: 1 } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
  bytes data = 3 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { LENGTH: { REF: "n" } }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(octet_source);
    let message = plan.contract.message("pdef.SpanLengthOctet").unwrap();
    let (body, data, tail) = (
        message.fields[1].id,
        message.fields[2].id,
        message.fields[3].id,
    );
    let limits = roomy_call(bytes.len());
    let wire = [0x02, 0x01, 0xAA, 0xBB, 0xCC, 0x44];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 37);
    let mut input = EncodeInput::new();
    input.insert(body, Value::bytes_value(vec![0xAA]));
    input.insert(data, Value::bytes_value(vec![0xBB, 0xCC]));
    input.insert(tail, Value::uint(8, 0x44).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 41);

    let message_source = r#"syntax = "proto3";
package pdef;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdef.SpanLengthMessage" };
message SpanLengthMessage {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  bytes body = 2 [(codec.OCTET_STRING) = { SIZE: { FIXED: 1 } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
  Inner inner = 3 [(codec.FRAME) = { LENGTH: { REF: "n" } }];
  uint32 tail = 4 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(message_source);
    let outer = plan.contract.message("pdef.SpanLengthMessage").unwrap();
    let inner = plan.contract.message("pdef.Inner").unwrap();
    let (body, tail) = (outer.fields[1].id, outer.fields[3].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());
    let wire = [0x02, 0x01, 0xAA, 0x12, 0x34, 0x44];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 56);
    let mut input = EncodeInput::new();
    input.insert(body, Value::bytes_value(vec![0xAA]));
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::uint(8, 0x34).unwrap());
    input.insert(tail, Value::uint(8, 0x44).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 62);

    let table_source = r#"syntax = "proto3";
package pdef;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pdef.SpanTable"
  SET: {
    NAME: "units" WIDTH: 8
    ROW: { ID: "data" KEY: 2 MEMBER: 3 }
  }
};
message SpanTable {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  bytes body = 2 [(codec.OCTET_STRING) = { SIZE: { FIXED: 1 } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
  oneof choice {
    option (codec.CHOICE) = { TABLE: "units" KEY: { REF: "n" } };
    uint32 value = 3 [(codec.BITS) = 8];
  }
}
"#;
    let (bytes, plan) = authoring_plan(table_source);
    let message = plan.contract.message("pdef.SpanTable").unwrap();
    let (body, value) = (message.fields[1].id, message.fields[2].id);
    let limits = roomy_call(bytes.len());
    let wire = [0x02, 0x01, 0xAA, 0x55];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 36);
    let mut input = EncodeInput::new();
    input.insert(body, Value::bytes_value(vec![0xAA]));
    input.insert(value, Value::uint(8, 0x55).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 40);
}

#[test]
fn af2_scalar_span_bodies_accept_signed8_values() {
    let source = span_case_source().replace("uint32 body", "sint32 body");
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("psc.SpanCase").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x02, 0xFF, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(body),
        Some(&Presence::Present(Value::sint(8, -1).unwrap()))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 32);

    let mut input = EncodeInput::new();
    input.insert(body, Value::sint(8, -1).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0xFF]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 33);
}

#[test]
fn af2_scalar_span_bodies_accept_mapped_enum_values() {
    let source = r#"syntax = "proto3";
package psce;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".psce.SpanCase" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message SpanCase {
  option (codec.SEQUENCE) = true;
  optional uint32 n = 1 [(codec.BITS) = 8, (codec.DERIVE).MEASURE_OCTETS = "body"];
  Color body = 2 [(codec.BITS) = 8, (codec.FRAME) = { PREFIX_BITS: 8 IGNORE_SUFFIX: true }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("psce.SpanCase").unwrap();
    let color_id = plan.contract.enum_by_name("psce.Color").unwrap().id;
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x05, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(body),
        Some(&Presence::Present(Value::enum_number(color_id, 1)))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 32);

    let mut input = EncodeInput::new();
    input.insert(body, Value::enum_number(color_id, 1));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x05]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 33);
}

#[test]
fn af2_span_carriers_reject_signed_types_at_load() {
    for source in [
        span_subset_source().replace("optional uint32 n", "optional sint32 n"),
        span_case_source().replace("optional uint32 n", "optional sint32 n"),
    ] {
        let bytes = compile_authoring(&source);
        let error = PlanStore::default()
            .load(
                "signed-span-carrier.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    }
}

#[test]
fn c7_atomic_groups_support_signed_boolean_and_enum_members() {
    let source = r#"syntax = "proto3";
package pgm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pgm.Mixed" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message Mixed {
  option (codec.SEQUENCE) = true;
  sint32 a = 1 [(codec.BITS) = 3, (codec.LAYOUT).GROUP_BITS = 8];
  bool b = 2 [(codec.BITS) = 1];
  Color c = 3 [(codec.BITS) = 4];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pgm.Mixed").unwrap();
    let color_id = plan.contract.enum_by_name("pgm.Color").unwrap().id;
    let (a, b, c) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0xF5], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::sint(3, -1).unwrap()))
    );
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::boolean(true)))
    );
    assert_eq!(
        fields.get(c),
        Some(&Presence::Present(Value::enum_number(color_id, 1)))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 16);

    let mut input = EncodeInput::new();
    input.insert(a, Value::sint(3, -1).unwrap());
    input.insert(b, Value::boolean(true));
    input.insert(c, Value::enum_number(color_id, 1));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xF5]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 20);
}

#[test]
fn af2_scalar_span_bodies_accept_layout_order_options() {
    let source = span_case_source().replace(
        "uint32 body = 2 [(codec.BITS) = 8, (codec.FRAME)",
        "uint32 body = 2 [(codec.BITS) = 8, (codec.LAYOUT) = { LITTLE_ENDIAN: true LSB_FIRST: true }, (codec.FRAME)",
    );
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("psc.SpanCase").unwrap();
    let body = message.fields[1].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x03, 0x02, 0x80, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(body),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );
    let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(decode_steps, 32);

    let mut input = EncodeInput::new();
    input.insert(body, Value::uint(8, 1).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x80]);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 33);
}

#[test]
fn c3_length_message_calls_accept_variable_bodies_with_octet_and_bit_units() {
    let base = r#"syntax = "proto3";
package plv;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".plv.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 length = 1 [(codec.BITS) = 8];
  Inner inner = 2 [(codec.FRAME) = { LENGTH: { REF: "length" } }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 2 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    for (unit, length) in [("", 3u8), (" UNIT: BITS", 24)] {
        let source = base.replace(
            "LENGTH: { REF: \"length\" }",
            &format!("LENGTH: {{ REF: \"length\" }}{unit}"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let outer = plan.contract.message("plv.Outer").unwrap();
        let inner = plan.contract.message("plv.Inner").unwrap();
        let (length_field, tail) = (outer.fields[0].id, outer.fields[2].id);
        let (a, data) = (inner.fields[0].id, inner.fields[1].id);
        let limits = roomy_call(bytes.len());
        let wire = [length, 0xAA, 0x01, 0xBB, 0xCC];

        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(40));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(data),
            Some(&Presence::Present(Value::bytes_value(vec![0xBB])))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 47);

        let mut input = EncodeInput::new();
        input.insert(length_field, Value::uint(8, u64::from(length)).unwrap());
        input.insert(a, Value::uint(8, 0xAA).unwrap());
        input.insert(data, Value::bytes_value(vec![0xBB]));
        input.insert(tail, Value::uint(8, 0xCC).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(encode_steps, 53);

        let unit_bits = if unit.is_empty() { 8u64 } else { 1u64 };
        for bad in [length - 1, length + 1] {
            let mut bad_wire = wire;
            bad_wire[0] = bad;
            let error = decode_plan(&plan, &bad_wire, limits).unwrap_err();
            let mut bad_input = EncodeInput::new();
            bad_input.insert(length_field, Value::uint(8, u64::from(bad)).unwrap());
            bad_input.insert(a, Value::uint(8, 0xAA).unwrap());
            bad_input.insert(data, Value::bytes_value(vec![0xBB]));
            bad_input.insert(tail, Value::uint(8, 0xCC).unwrap());
            let encode_error = encode_plan(&plan, &bad_input, limits).unwrap_err();
            if bad < length {
                let bit = BitOffset(8 + u64::from(bad) * unit_bits);
                assert_eq!(error.code, Code::OutOfRegion);
                assert_eq!(error.bit, Some(bit));
                assert_eq!(error.path, "plv.Inner.data");
                assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 35);
                assert_eq!(encode_error.code, Code::OutOfRegion);
                assert_eq!(encode_error.bit, Some(bit));
                assert_eq!(encode_error.path, "plv.Inner.data");
                assert_eq!(
                    encode_error.budget.usage().get(Dimension::EvaluationSteps),
                    11
                );
            } else {
                assert_eq!(error.code, Code::TrailingInput);
                assert_eq!(error.bit, Some(BitOffset(32)));
                assert_eq!(error.path, ".plv.Outer");
                assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 37);
                assert_eq!(encode_error.code, Code::InvalidLength);
                assert_eq!(encode_error.bit, Some(BitOffset(8)));
                assert_eq!(encode_error.path, "plv.Inner");
                assert_eq!(
                    encode_error.budget.usage().get(Dimension::EvaluationSteps),
                    12
                );
            }
        }
    }
}

#[test]
fn c8_prefixed_message_calls_accept_variable_bodies_with_octet_and_bit_units() {
    let base = r#"syntax = "proto3";
package ppv;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".ppv.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Inner inner = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  uint32 tail = 2 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 2 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    for (unit, prefix) in [("", 3u8), (" UNIT: BITS", 24)] {
        let source = base.replace(
            "Inner inner = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }]",
            &format!("Inner inner = 1 [(codec.FRAME) = {{ PREFIX_BITS: 8{unit} }}]"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let outer = plan.contract.message("ppv.Outer").unwrap();
        let inner = plan.contract.message("ppv.Inner").unwrap();
        let tail = outer.fields[1].id;
        let (a, data) = (inner.fields[0].id, inner.fields[1].id);
        let limits = roomy_call(bytes.len());
        let wire = [prefix, 0xAA, 0x01, 0xBB, 0xCC];

        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(40));
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(data),
            Some(&Presence::Present(Value::bytes_value(vec![0xBB])))
        );
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 46);

        let mut input = EncodeInput::new();
        input.insert(a, Value::uint(8, 0xAA).unwrap());
        input.insert(data, Value::bytes_value(vec![0xBB]));
        input.insert(tail, Value::uint(8, 0xCC).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(encode_steps, 51);

        let unit_bits = if unit.is_empty() { 8u64 } else { 1u64 };
        for bad in [prefix - 1, prefix + 1] {
            let mut bad_wire = wire;
            bad_wire[0] = bad;
            let error = decode_plan(&plan, &bad_wire, limits).unwrap_err();
            if bad < prefix {
                assert_eq!(error.code, Code::OutOfRegion);
                assert_eq!(error.bit, Some(BitOffset(8 + u64::from(bad) * unit_bits)));
                assert_eq!(error.path, "ppv.Inner.data");
                assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 34);
            } else {
                assert_eq!(error.code, Code::TrailingInput);
                assert_eq!(error.bit, Some(BitOffset(32)));
                assert_eq!(error.path, ".ppv.Outer");
                assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 36);
            }
        }
    }
}

#[test]
fn c5_guarded_message_children_accept_variable_length_and_prefix_bodies() {
    let length_source = guarded_length_message_source().replace(
        "  uint32 b = 2 [(codec.BITS) = 8];",
        "  bytes b = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 2 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];",
    );
    let (bytes, plan) = authoring_plan(&length_source);
    let outer = plan.contract.message("pglm.GuardedLengthMessage").unwrap();
    let inner = plan.contract.message("pglm.Inner").unwrap();
    let (flags, length, tail) = (outer.fields[0].id, outer.fields[1].id, outer.fields[3].id);
    let (a, b) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());
    let present_wire = [1, 3, 0x12, 0x01, 0x34, 0x42];
    let absent_wire = [0, 3, 0x42];

    let decoded = decode_plan(&plan, &present_wire, limits).unwrap();
    let present_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_decode, 59);
    let decoded = decode_plan(&plan, &absent_wire, limits).unwrap();
    let absent_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode, 34);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(length, Value::uint(8, 3).unwrap());
    input.insert(a, Value::uint(8, 0x12).unwrap());
    input.insert(b, Value::bytes_value(vec![0x34]));
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, present_wire);
    let present_encode = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_encode, 66);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(length, Value::uint(8, 3).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, absent_wire);
    let absent_encode = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_encode, 38);

    let prefix_source = guarded_message_source().replace(
        "  uint32 value = 1 [(codec.BITS) = 8];",
        "  uint32 a = 1 [(codec.BITS) = 8];\n  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 2 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];",
    );
    let (bytes, plan) = authoring_plan(&prefix_source);
    let outer = plan.contract.message("pgm.GuardedMessage").unwrap();
    let inner = plan.contract.message("pgm.Inner").unwrap();
    let (flags, tail) = (outer.fields[0].id, outer.fields[2].id);
    let (a, data) = (inner.fields[0].id, inner.fields[1].id);
    let limits = roomy_call(bytes.len());
    let present_decode_wire = [1, 3, 0xAA, 0x01, 0xBB, 0x42];
    let present_encode_wire = [3, 3, 0xAA, 0x01, 0xBB, 0x42];
    let absent_wire = [0, 0x42];

    let decoded = decode_plan(&plan, &present_decode_wire, limits).unwrap();
    let present_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_decode, 58);
    let decoded = decode_plan(&plan, &absent_wire, limits).unwrap();
    let absent_decode = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_decode, 25);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 3).unwrap());
    input.insert(a, Value::uint(8, 0xAA).unwrap());
    input.insert(data, Value::bytes_value(vec![0xBB]));
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, present_encode_wire);
    let present_encode = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present_encode, 64);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, absent_wire);
    let absent_encode = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(absent_encode, 28);
}

#[test]
fn c6_end_finish_below_bits_consumes_short_residual_without_item() {
    let make_source = |finish: u32| {
        format!(
            r#"syntax = "proto3";
package pfin;
import "core/options.proto";
option (codec.PROFILE) = {{ VERSION: "RC1" ROOT: ".pfin.Fin" }};
message Fin {{
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 3];
  repeated uint32 xs = 2 [(codec.BITS) = 9, (codec.SEQUENCE_OF) = {{
    END: true FINISH_BELOW_BITS: {finish} MAX_PHYSICAL: 5
  }}];
}}
"#
        )
    };
    let source = make_source(9);
    let (bytes, plan) = authoring_plan(&source);
    let message = plan.contract.message("pfin.Fin").unwrap();
    let values = message.fields[1].id;
    let limits = roomy_call(bytes.len());
    let wire = [0xA0, 0x10, 0x10, 0x0C, 0x08, 0x05];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(48));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![
                Value::uint(9, 1).unwrap(),
                Value::uint(9, 2).unwrap(),
                Value::uint(9, 3).unwrap(),
                Value::uint(9, 4).unwrap(),
                Value::uint(9, 5).unwrap(),
            ]
        )))
    );
    let exact_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(exact_steps, 59);

    let mut residual = wire.to_vec();
    residual.push(0xFF);
    let decoded = decode_plan(&plan, &residual, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(56));
    let residual_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(residual_steps, 67);

    let mut input = EncodeInput::new();
    input.insert(message.fields[0].id, Value::uint(3, 5).unwrap());
    input.insert(
        values,
        Value::repeated(
            values,
            [1u64, 2, 3, 4, 5]
                .into_iter()
                .map(|value| Value::uint(9, value).unwrap())
                .collect(),
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
    let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(encode_steps, 62);

    let source = make_source(4);
    let (_bytes, plan) = authoring_plan(&source);
    let error = decode_plan(&plan, &residual, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(48)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 58);

    for bad in [make_source(0), make_source(10)] {
        let bytes = compile_authoring(&bad);
        let error = PlanStore::default()
            .load(
                "finish-below.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, Code::InvalidSource);
    }
}

#[test]
fn c6_count_prefix_map_rows_map_wire_codes_to_identity_physical_counts() {
    let source = r#"syntax = "proto3";
package pcntmap;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pcntmap.Mapped" };
message Mapped {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4
    MAP: { CODE: 2 PHYSICAL: 1 LOGICAL: 1 }
    MAP: { CODE: 5 PHYSICAL: 3 LOGICAL: 3 }
  }];
  uint32 tail = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pcntmap.Mapped").unwrap();
    let (values, tail) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let one_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(one_steps, 31);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(values),
        Some(&Presence::Present(Value::repeated(
            values,
            vec![Value::uint(8, 0xAA).unwrap()]
        )))
    );

    let decoded = decode_plan(&plan, &[0x05, 0xAA, 0xBB, 0xCC, 0x42], limits).unwrap();
    let three_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(three_steps, 49);
    let error = decode_plan(&plan, &[0x03, 0xAA, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 12);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(values, vec![Value::uint(8, 0xAA).unwrap()]),
    );
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xAA, 0x42]);
    let one_encode = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(one_encode, 34);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0xAA).unwrap(), Value::uint(8, 0xBB).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);

    let mut input = EncodeInput::new();
    input.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::uint(8, 0xAA).unwrap(),
                Value::uint(8, 0xBB).unwrap(),
                Value::uint(8, 0xCC).unwrap(),
            ],
        ),
    );
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x05, 0xAA, 0xBB, 0xCC, 0x42]);
    let three_encode = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(three_encode, 52);

    let bad_sources = [
        source.replace("LOGICAL: 1", "LOGICAL: 2"),
        source.replace(
            "COUNT: { PREFIX_BITS: 8 }",
            "COUNT: { PREFIX_BITS: 8 } LOGICAL: \"n\"",
        ),
        source.replace("COUNT: { PREFIX_BITS: 8 }", "COUNT: { FIXED: 1 }"),
    ];
    for (bad, expected) in bad_sources.into_iter().zip([
        Code::InvalidSource,
        Code::UnsupportedRequiredConstruct,
        Code::UnsupportedRequiredConstruct,
    ]) {
        let bytes = compile_authoring(&bad);
        let error = PlanStore::default()
            .load(
                "map.pb",
                &bytes,
                roomy_limits(bytes.len()),
                DescriptorLimits::default(),
            )
            .unwrap_err();
        assert_eq!(error.code, expected);
    }
}

#[test]
fn c6_field_ref_map_rows_map_referenced_codes_to_identity_physical_counts() {
    let source = r#"syntax = "proto3";
package pcntref;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pcntref.MappedRef" };
message MappedRef {
  option (codec.SEQUENCE) = true;
  uint32 code = 1 [(codec.BITS) = 8];
  repeated uint32 values = 2 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = {
    COUNT: { FIELD_REF: "code" } MAX_PHYSICAL: 4
    MAP: { CODE: 2 PHYSICAL: 1 LOGICAL: 1 }
    MAP: { CODE: 5 PHYSICAL: 3 LOGICAL: 3 }
  }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pcntref.MappedRef").unwrap();
    let (code_field, values, tail) = (
        message.fields[0].id,
        message.fields[1].id,
        message.fields[2].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0xAA, 0x42], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let one_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(one_steps, 32);
    let decoded = decode_plan(&plan, &[0x05, 0xAA, 0xBB, 0xCC, 0x42], limits).unwrap();
    let three_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(three_steps, 50);
    let error = decode_plan(&plan, &[0x03, 0xAA, 0x42], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 13);

    let mut input = EncodeInput::new();
    input.insert(code_field, Value::uint(8, 2).unwrap());
    input.insert(
        values,
        Value::repeated(values, vec![Value::uint(8, 0xAA).unwrap()]),
    );
    input.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xAA, 0x42]);
    let one_encode = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(one_encode, 36);

    let mut bad = EncodeInput::new();
    bad.insert(code_field, Value::uint(8, 5).unwrap());
    bad.insert(
        values,
        Value::repeated(values, vec![Value::uint(8, 0xAA).unwrap()]),
    );
    bad.insert(tail, Value::uint(8, 0x42).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 5);

    let mut three = EncodeInput::new();
    three.insert(code_field, Value::uint(8, 5).unwrap());
    three.insert(
        values,
        Value::repeated(
            values,
            vec![
                Value::uint(8, 0xAA).unwrap(),
                Value::uint(8, 0xBB).unwrap(),
                Value::uint(8, 0xCC).unwrap(),
            ],
        ),
    );
    three.insert(tail, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &three, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x05, 0xAA, 0xBB, 0xCC, 0x42]);
    let three_encode = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(three_encode, 54);
}

#[test]
fn c3_variable_length_messages_accept_included_bits() {
    let base = r#"syntax = "proto3";
package plvi;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".plvi.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 length = 1 [(codec.BITS) = 8];
  Inner inner = 2 [(codec.FRAME) = { LENGTH: { REF: "length" } }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 2 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    for (unit, length) in [("", 4u8), (" UNIT: BITS", 32)] {
        let source = base.replace(
            "LENGTH: { REF: \"length\" }",
            &format!("LENGTH: {{ REF: \"length\" }}{unit} INCLUDED_BITS: 8"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let outer = plan.contract.message("plvi.Outer").unwrap();
        let inner = plan.contract.message("plvi.Inner").unwrap();
        let (length_field, tail) = (outer.fields[0].id, outer.fields[2].id);
        let (a, data) = (inner.fields[0].id, inner.fields[1].id);
        let limits = roomy_call(bytes.len());
        let wire = [length, 0xAA, 0x01, 0xBB, 0xCC];

        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(40));
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 47);

        let mut input = EncodeInput::new();
        input.insert(length_field, Value::uint(8, u64::from(length)).unwrap());
        input.insert(a, Value::uint(8, 0xAA).unwrap());
        input.insert(data, Value::bytes_value(vec![0xBB]));
        input.insert(tail, Value::uint(8, 0xCC).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(encode_steps, 53);

        let mut short = wire;
        short[0] = 0;
        let error = decode_plan(&plan, &short, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidLength);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 14);
        let mut bad_input = EncodeInput::new();
        bad_input.insert(length_field, Value::uint(8, 0).unwrap());
        bad_input.insert(a, Value::uint(8, 0xAA).unwrap());
        bad_input.insert(data, Value::bytes_value(vec![0xBB]));
        bad_input.insert(tail, Value::uint(8, 0xCC).unwrap());
        let error = encode_plan(&plan, &bad_input, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidLength);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 6);
    }
}

#[test]
fn c8_variable_prefix_messages_accept_included_bits() {
    let base = r#"syntax = "proto3";
package ppvi;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".ppvi.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Inner inner = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  uint32 tail = 2 [(codec.BITS) = 8];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 a = 1 [(codec.BITS) = 8];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 2 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    for (unit, prefix) in [
        (" INCLUDED_BITS: 8", 4u8),
        (" INCLUDED_BITS: 8 UNIT: BITS", 32),
    ] {
        let source = base.replace(
            "Inner inner = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }]",
            &format!("Inner inner = 1 [(codec.FRAME) = {{ PREFIX_BITS: 8{unit} }}]"),
        );
        let (bytes, plan) = authoring_plan(&source);
        let outer = plan.contract.message("ppvi.Outer").unwrap();
        let inner = plan.contract.message("ppvi.Inner").unwrap();
        let tail = outer.fields[1].id;
        let (a, data) = (inner.fields[0].id, inner.fields[1].id);
        let limits = roomy_call(bytes.len());
        let wire = [prefix, 0xAA, 0x01, 0xBB, 0x44];

        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        assert_eq!(decoded.end, BitOffset(40));
        let decode_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(decode_steps, 46);

        let mut input = EncodeInput::new();
        input.insert(a, Value::uint(8, 0xAA).unwrap());
        input.insert(data, Value::bytes_value(vec![0xBB]));
        input.insert(tail, Value::uint(8, 0x44).unwrap());
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
        let encode_steps = encoded.budget.usage().get(Dimension::EvaluationSteps);
        assert_eq!(encode_steps, 51);

        let mut short = wire;
        short[0] = 0;
        let error = decode_plan(&plan, &short, limits).unwrap_err();
        assert_eq!(error.code, Code::InvalidLength);
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 13);
    }
}

#[test]
fn c2_present_can_observe_direct_and_guarded_message_leaf_fields() {
    let direct_source = r#"syntax = "proto3";
package pmlp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlp.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present" TEST_EXPR: { PRESENT: "value" } };
  Inner child = 1 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let bytes = compile_authoring(direct_source);
    let plan = match PlanStore::default().load(
        "leaf.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    ) {
        Ok(plan) => plan,
        Err(error) => panic!("direct leaf presence load failed: {:?}", error),
    };
    let inner = plan.contract.message("pmlp.Inner").unwrap();
    let value = inner.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA], limits).unwrap();
    let dsteps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(dsteps, 19);
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    let esteps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(esteps, 22);

    let guarded_source = r#"syntax = "proto3";
package pmlg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlg.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present" TEST_EXPR: { PRESENT: "value" } };
  uint32 flags = 1 [(codec.BITS) = 8];
  Inner child = 2 [(codec.FRAME).PREFIX_BITS = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(guarded_source);
    let outer = plan.contract.message("pmlg.Outer").unwrap();
    let inner = plan.contract.message("pmlg.Inner").unwrap();
    let (flags, value) = (outer.fields[0].id, inner.fields[0].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x01, 0xAA], limits).unwrap();
    let dsteps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(dsteps, 39);
    let error = decode_plan(&plan, &[0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 17);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0xAA]);
    let esteps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(esteps, 43);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
}

#[test]
fn c8_duplicate_message_instances_use_scoped_values() {
    let source = r#"syntax = "proto3";
package pmi;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmi.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Child first = 1 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
  Child second = 2 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
}
message Child {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmi.Outer").unwrap();
    let child = plan.contract.message("pmi.Child").unwrap();
    let (first, second) = (outer.fields[0].id, outer.fields[1].id);
    let child_value = child.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_child = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            child_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: child.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(first),
        Some(&Presence::Present(make_child(0x11)))
    );
    assert_eq!(
        fields.get(second),
        Some(&Presence::Present(make_child(0x22)))
    );

    let mut input = EncodeInput::new();
    input.insert(first, make_child(0x11));
    input.insert(second, make_child(0x22));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0x22]);

    let mut missing = EncodeInput::new();
    missing.insert(first, make_child(0x11));
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
}

#[test]
fn c8_scoped_duplicate_message_instances_with_prefix_frames() {
    let source = r#"syntax = "proto3";
package pmp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmp.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Child first = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  Child second = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message Child {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmp.Outer").unwrap();
    let child = plan.contract.message("pmp.Child").unwrap();
    let (first, second) = (outer.fields[0].id, outer.fields[1].id);
    let child_value = child.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_child = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            child_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: child.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x01, 0x11, 0x01, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(first),
        Some(&Presence::Present(make_child(0x11)))
    );
    assert_eq!(
        fields.get(second),
        Some(&Presence::Present(make_child(0x22)))
    );

    let mut input = EncodeInput::new();
    input.insert(first, make_child(0x11));
    input.insert(second, make_child(0x22));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x11, 0x01, 0x22]);

    let mut missing = EncodeInput::new();
    missing.insert(first, make_child(0x11));
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
}

#[test]
fn c8_scoped_duplicate_message_instances_with_length_frames() {
    let source = r#"syntax = "proto3";
package pml;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pml.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 length_one = 1 [(codec.BITS) = 8];
  Child first = 2 [(codec.FRAME) = { LENGTH: { REF: "length_one" } }];
  uint32 length_two = 3 [(codec.BITS) = 8];
  Child second = 4 [(codec.FRAME) = { LENGTH: { REF: "length_two" } }];
}
message Child {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pml.Outer").unwrap();
    let child = plan.contract.message("pml.Child").unwrap();
    let (length_one, first, length_two, second) = (
        outer.fields[0].id,
        outer.fields[1].id,
        outer.fields[2].id,
        outer.fields[3].id,
    );
    let child_value = child.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_child = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            child_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: child.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x01, 0x11, 0x01, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(first),
        Some(&Presence::Present(make_child(0x11)))
    );
    assert_eq!(
        fields.get(second),
        Some(&Presence::Present(make_child(0x22)))
    );

    let mut input = EncodeInput::new();
    input.insert(length_one, Value::uint(8, 1).unwrap());
    input.insert(first, make_child(0x11));
    input.insert(length_two, Value::uint(8, 1).unwrap());
    input.insert(second, make_child(0x22));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x11, 0x01, 0x22]);

    let mut missing = EncodeInput::new();
    missing.insert(length_one, Value::uint(8, 1).unwrap());
    missing.insert(first, make_child(0x11));
    missing.insert(length_two, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
}

#[test]
fn c8_guarded_duplicate_message_instances_use_scoped_values() {
    let source = r#"syntax = "proto3";
package pmg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmg.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  Child first = 2 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
  Child second = 3 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
message Child {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmg.Outer").unwrap();
    let child = plan.contract.message("pmg.Child").unwrap();
    let (flags, first, second) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let child_value = child.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_child = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            child_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: child.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x01, 0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(first),
        Some(&Presence::Present(make_child(0x11)))
    );
    assert_eq!(
        fields.get(second),
        Some(&Presence::Present(make_child(0x22)))
    );

    let decoded = decode_plan(&plan, &[0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(first), None);
    assert_eq!(fields.get(second), None);

    let mut present = EncodeInput::new();
    present.insert(flags, Value::uint(8, 1).unwrap());
    present.insert(first, make_child(0x11));
    present.insert(second, make_child(0x22));
    let encoded = encode_plan(&plan, &present, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x11, 0x22]);

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);

    let mut false_with_child = EncodeInput::new();
    false_with_child.insert(flags, Value::uint(8, 0).unwrap());
    false_with_child.insert(first, make_child(0x11));
    let error = encode_plan(&plan, &false_with_child, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    let mut true_missing = EncodeInput::new();
    true_missing.insert(flags, Value::uint(8, 1).unwrap());
    true_missing.insert(first, make_child(0x11));
    let error = encode_plan(&plan, &true_missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
}

#[test]
fn c2_ref_can_read_unconditional_scalar_leaves_of_direct_message_children() {
    let direct_source = r#"syntax = "proto3";
package pmlr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlr.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "leaf" TEST_EXPR: { OP: EQ ARG: { REF: "value" } ARG: { U: 170 } } };
  Inner child = 1 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(direct_source);
    let inner = plan.contract.message("pmlr.Inner").unwrap();
    let value = inner.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA], limits).unwrap();
    let dsteps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(dsteps, 20);
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    let esteps = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(esteps, 23);
    let error = decode_plan(&plan, &[0x55], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 20);

    let guarded_source = r#"syntax = "proto3";
package pmlrg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlrg.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "leaf" TEST_EXPR: { OP: EQ ARG: { REF: "value" } ARG: { U: 170 } } };
  uint32 flags = 1 [(codec.BITS) = 8];
  Inner child = 2 [(codec.FRAME).PREFIX_BITS = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let bytes = compile_authoring(guarded_source);
    let error = PlanStore::default()
        .load(
            "guarded-leaf.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c2_c3_c5_c6_direct_message_scalar_leaves_feed_guards_counts_and_lengths() {
    let guard_source = r#"syntax = "proto3";
package pmlg2;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlg2.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Inner child = 1 [(codec.FRAME).FIXED = 8];
  uint32 extra = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
  }];
}
message Inner { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 8]; }
"#
    .replace(
        "(codec.FRAME).FIXED = 8",
        "(codec.FRAME) = { FIXED: 8 UNIT: BITS }",
    );
    let (bytes, plan) = authoring_plan(&guard_source);
    let inner = plan.contract.message("pmlg2.Inner").unwrap();
    let outer = plan.contract.message("pmlg2.Outer").unwrap();
    let (value, extra) = (inner.fields[0].id, outer.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x42], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 30);
    let decoded = decode_plan(&plan, &[0x02], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 21);
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 1).unwrap());
    input.insert(extra, Value::uint(8, 0x42).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x42]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 34);
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 2).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 24);

    let count_source = r#"syntax = "proto3";
package pmlc2;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlc2.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Inner child = 1 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
  repeated uint32 xs = 2 [(codec.BITS) = 8, (codec.SEQUENCE_OF) = { COUNT: { FIELD_REF: "value" } MAX_PHYSICAL: 4 }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Inner { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 8]; }
"#;
    let (bytes, plan) = authoring_plan(count_source);
    let inner = plan.contract.message("pmlc2.Inner").unwrap();
    let outer = plan.contract.message("pmlc2.Outer").unwrap();
    let (value, values, tail) = (inner.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0xAA, 0xBB, 0xCC], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 46);
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 2).unwrap());
    input.insert(
        values,
        Value::repeated(
            values,
            vec![Value::uint(8, 0xAA).unwrap(), Value::uint(8, 0xBB).unwrap()],
        ),
    );
    input.insert(tail, Value::uint(8, 0xCC).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xAA, 0xBB, 0xCC]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 51);

    let length_source = r#"syntax = "proto3";
package pmll2;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmll2.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Inner child = 1 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
  bytes data = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { LENGTH: { REF: "value" } }];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Inner { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 8]; }
"#;
    let (bytes, plan) = authoring_plan(length_source);
    let inner = plan.contract.message("pmll2.Inner").unwrap();
    let outer = plan.contract.message("pmll2.Outer").unwrap();
    let (value, data, tail) = (inner.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0xBB, 0xCC, 0x44], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 31);
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 2).unwrap());
    input.insert(data, Value::bytes_value(vec![0xBB, 0xCC]));
    input.insert(tail, Value::uint(8, 0x44).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xBB, 0xCC, 0x44]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 36);
}

#[test]
fn c2_present_can_observe_message_wrappers_with_guaranteed_leaf_witnesses() {
    let direct_source = r#"syntax = "proto3";
package pmlw;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlw.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present" TEST_EXPR: { PRESENT: "child" } };
  Inner child = 1 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
}
message Inner { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 8]; }
"#;
    let (bytes, plan) = authoring_plan(direct_source);
    let inner = plan.contract.message("pmlw.Inner").unwrap();
    let value = inner.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 19);
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 22);

    let guarded_source = r#"syntax = "proto3";
package pmlwg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlwg.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present" TEST_EXPR: { PRESENT: "child" } };
  uint32 flags = 1 [(codec.BITS) = 8];
  Inner child = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
  }];
}
message Inner { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 8]; }
"#;
    let (bytes, plan) = authoring_plan(guarded_source);
    let inner = plan.contract.message("pmlwg.Inner").unwrap();
    let outer = plan.contract.message("pmlwg.Outer").unwrap();
    let (value, flags) = (inner.fields[0].id, outer.fields[0].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x01, 0xAA], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 39);
    let error = decode_plan(&plan, &[0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 17);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0xAA]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 43);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);

    let repeated_source = r#"syntax = "proto3";
package pmlwr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlwr.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present" TEST_EXPR: { PRESENT: "child" } };
  Inner child = 1 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  repeated uint32 xs = 1 [(codec.BITS) = 8, (codec.SEQUENCE_OF).COUNT.FIXED = 2];
}
"#;
    let (bytes, plan) = authoring_plan(repeated_source);
    let inner = plan.contract.message("pmlwr.Inner").unwrap();
    let xs = inner.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA, 0xBB], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 29);
    let mut input = EncodeInput::new();
    input.insert(
        xs,
        Value::repeated(
            xs,
            vec![Value::uint(8, 0xAA).unwrap(), Value::uint(8, 0xBB).unwrap()],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA, 0xBB]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 32);

    let bytes_source = r#"syntax = "proto3";
package pmlwb;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlwb.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present" TEST_EXPR: { PRESENT: "child" } };
  Inner child = 1 [(codec.FRAME) = { FIXED: 8 UNIT: BITS }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  bytes data = 1 [(codec.OCTET_STRING).SIZE.FIXED = 1];
}
"#;
    let (bytes, plan) = authoring_plan(bytes_source);
    let inner = plan.contract.message("pmlwb.Inner").unwrap();
    let data = inner.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 12);
    let mut input = EncodeInput::new();
    input.insert(data, Value::bytes_value(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 15);

    let witnessless = r#"syntax = "proto3";
package pmlwn;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlwn.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "present" TEST_EXPR: { PRESENT: "child" } };
  Inner child = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message Inner {
  option (codec.SEQUENCE) = true;
  optional uint32 opt = 1 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { U: 1 } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { U: 1 } ARG: { U: 1 } }
  }];
}
"#;
    let bytes = compile_authoring(witnessless);
    let error = PlanStore::default()
        .load(
            "wrapperless.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlwn.Outer");
}

#[test]
fn c5_receive_guard_peek_reads_without_advancing_and_send_check_peek_are_rejected() {
    let offset_source = r#"syntax = "proto3";
package pmlp2;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlp2.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  optional uint32 extra = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { PEEK: { OFFSET: 8 WIDTH: 8 } } ARG: { U: 171 } }
  }];
  uint32 next = 3 [(codec.BITS) = 8];
  uint32 last = 4 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(offset_source);
    let outer = plan.contract.message("pmlp2.Outer").unwrap();
    let (flags, extra, next, last) = (
        outer.fields[0].id,
        outer.fields[1].id,
        outer.fields[2].id,
        outer.fields[3].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x22, 0xAB, 0xCC], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 51);
    let decoded = decode_plan(&plan, &[0x01, 0x22, 0x33], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 42);
    let error = decode_plan(&plan, &[0x01, 0x22], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 15);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(extra, Value::uint(8, 0x22).unwrap());
    input.insert(next, Value::uint(8, 0xAB).unwrap());
    input.insert(last, Value::uint(8, 0xCC).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x22, 0xAB, 0xCC]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 48);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(next, Value::uint(8, 0x22).unwrap());
    input.insert(last, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x22, 0x33]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 38);

    let zero_source = r#"syntax = "proto3";
package pmlp0;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlp0.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  optional uint32 extra = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { PEEK: { WIDTH: 8 } } ARG: { U: 171 } }
  }];
  uint32 next = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(zero_source);
    let outer = plan.contract.message("pmlp0.Outer").unwrap();
    let (flags, extra, next) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xAB, 0x22], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 42);
    let decoded = decode_plan(&plan, &[0x01, 0x22], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 33);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(extra, Value::uint(8, 0xAB).unwrap());
    input.insert(next, Value::uint(8, 0x22).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAB, 0x22]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 38);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    input.insert(next, Value::uint(8, 0x22).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x22]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 28);

    let send_source = offset_source.replace(
        r#"SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }"#,
        r#"SEND: { OP: EQ ARG: { PEEK: { WIDTH: 8 } } ARG: { U: 171 } }"#,
    );
    let bytes = compile_authoring(&send_source);
    let error = PlanStore::default()
        .load(
            "peek-send.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlp2.Outer.extra.WHEN.SEND");
    let check_source = r#"syntax = "proto3";
package pmlpc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlpc.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "peek" TEST_EXPR: { OP: EQ ARG: { PEEK: { WIDTH: 8 } } ARG: { U: 0 } } };
  uint32 flags = 1 [(codec.BITS) = 8];
}
"#;
    let bytes = compile_authoring(check_source);
    let error = PlanStore::default()
        .load(
            "peek-check.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlpc.Outer.CHECK[peek]");
    let bad_width = zero_source.replace("WIDTH: 8", "WIDTH: 65");
    let bytes = compile_authoring(&bad_width);
    let error = PlanStore::default()
        .load(
            "peek-width.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlp0.Outer");
}

#[test]
fn c4_table_peek_keys_require_all_receive_only_rows_and_reject_encode() {
    let source = r#"syntax = "proto3";
package pmlpt;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmlpt.Outer"
  SET: {
    NAME: "peekkeys" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 1 RECEIVE_ONLY: true }
    ROW: { ID: "b" KEY: 2 MEMBER: 2 RECEIVE_ONLY: true }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "peekkeys" KEY: { PEEK: { WIDTH: 8 } } };
    uint32 a = 1 [(codec.BITS) = 8];
    uint32 b = 2 [(codec.BITS) = 8];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmlpt.Outer").unwrap();
    let (a, b) = (outer.fields[0].id, outer.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt { width: 8, value: 1 }))
    );
    assert_eq!(fields.get(b), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 24);
    let decoded = decode_plan(&plan, &[0x02], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(a), None);
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::UInt { width: 8, value: 2 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 25);
    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);

    let offset_source = source
        .replace(
            r#"KEY: { PEEK: { WIDTH: 8 } }"#,
            r#"KEY: { PEEK: { OFFSET: 8 WIDTH: 8 } }"#,
        )
        .replace(
            r#"    uint32 b = 2 [(codec.BITS) = 8];
  }
}
"#,
            r#"    uint32 b = 2 [(codec.BITS) = 8];
  }
  uint32 tail = 3 [(codec.BITS) = 8];
}
"#,
        );
    let (bytes, plan) = authoring_plan(&offset_source);
    let outer = plan.contract.message("pmlpt.Outer").unwrap();
    let a = outer.fields[0].id;
    let tail = outer.fields[2].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA, 0x01], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt { width: 8, value: 1 }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 33);
    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 0xAA).unwrap());
    input.insert(tail, Value::uint(8, 1).unwrap());
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));

    let mixed = source.replace(
        r#"ROW: { ID: "b" KEY: 2 MEMBER: 2 RECEIVE_ONLY: true }"#,
        r#"ROW: { ID: "b" KEY: 2 MEMBER: 2 }"#,
    );
    let bytes = compile_authoring(&mixed);
    let error = PlanStore::default()
        .load(
            "peek-table-mixed.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "body.CHOICE.KEY");
    let wrong_width = source.replace("PEEK: { WIDTH: 8 }", "PEEK: { WIDTH: 16 }");
    let bytes = compile_authoring(&wrong_width);
    let error = PlanStore::default()
        .load(
            "peek-table-width.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "body.CHOICE.KEY");
}

#[test]
fn c4_table_fixed_octet_and_bit_arms_round_trip_and_validate_values() {
    let octet_source = r#"syntax = "proto3";
package pmlpbo;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmlpbo.Outer"
  SET: {
    NAME: "octarms" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "octarms" KEY: { REF: "key" } };
    bytes a = 2 [(codec.OCTET_STRING).SIZE.FIXED = 2];
    bytes b = 3 [(codec.OCTET_STRING).SIZE.FIXED = 2];
  }
}
"#;
    let (bytes, plan) = authoring_plan(octet_source);
    let outer = plan.contract.message("pmlpbo.Outer").unwrap();
    let (key, a, b) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xAA, 0xBB], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA, 0xBB])))
    );
    assert_eq!(fields.get(b), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 19);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a, Value::bytes_value(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA, 0xBB]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 23);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b, Value::bytes_value(vec![0xCC, 0xDD]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xCC, 0xDD]);
    let mut bad = EncodeInput::new();
    bad.insert(key, Value::uint(8, 1).unwrap());
    bad.insert(a, Value::bytes_value(vec![0xAA]));
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);

    let bit_source = r#"syntax = "proto3";
package pmlpbb;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmlpbb.Outer"
  SET: {
    NAME: "bitarms" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "bitarms" KEY: { REF: "key" } };
    bytes a = 2 [(codec.BIT_STRING).SIZE.FIXED = 3];
    bytes b = 3 [(codec.BIT_STRING).SIZE.FIXED = 3];
  }
}
"#;
    let (bytes, plan) = authoring_plan(bit_source);
    let outer = plan.contract.message("pmlpbb.Outer").unwrap();
    let (key, a, b) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xA0], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::Bits {
            length: 3,
            bytes: vec![0xA0]
        }))
    );
    assert_eq!(fields.get(b), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 18);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(
        a,
        Value::Bits {
            length: 3,
            bytes: vec![0xA0],
        },
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xA0]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 22);
    let mut bad = EncodeInput::new();
    bad.insert(key, Value::uint(8, 1).unwrap());
    bad.insert(
        a,
        Value::Bits {
            length: 3,
            bytes: vec![0xA1],
        },
    );
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);

    let octet_range = octet_source.replace(
        "(codec.OCTET_STRING).SIZE.FIXED = 2",
        "(codec.OCTET_STRING).SIZE.RANGE = { MIN: 1 MAX: 2 }",
    );
    let bytes = compile_authoring(&octet_range);
    let error = PlanStore::default()
        .load(
            "octet-range.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlpbo.Outer.a");
    let bit_range = bit_source.replace(
        "(codec.BIT_STRING).SIZE.FIXED = 3",
        "(codec.BIT_STRING).SIZE.RANGE = { MIN: 1 MAX: 3 }",
    );
    let bytes = compile_authoring(&bit_range);
    let error = PlanStore::default()
        .load(
            "bit-range.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlpbb.Outer.a.BIT_STRING");
}

#[test]
fn c4_table_fixed_octet_arms_support_row_and_selector_prefixes() {
    let row_source = r#"syntax = "proto3";
package pmlpbor;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmlpbor.Outer"
  SET: {
    NAME: "octrow" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "octrow" KEY: { REF: "key" } };
    bytes a = 2 [(codec.OCTET_STRING).SIZE.FIXED = 2];
    bytes b = 3 [(codec.OCTET_STRING).SIZE.FIXED = 2];
  }
}
"#;
    let (bytes, plan) = authoring_plan(row_source);
    let outer = plan.contract.message("pmlpbor.Outer").unwrap();
    let (key, a) = (outer.fields[0].id, outer.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x02, 0xAA, 0xBB], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA, 0xBB])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 28);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a, Value::bytes_value(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0xAA, 0xBB]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 32);

    let selector_source = r#"syntax = "proto3";
package pmlpbos;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmlpbos.Outer"
  SET: {
    NAME: "octsel" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "octsel" PREFIX_BITS: 8 };
    bytes a = 2 [(codec.OCTET_STRING).SIZE.FIXED = 2];
    bytes b = 3 [(codec.OCTET_STRING).SIZE.FIXED = 2];
  }
}
"#;
    let (bytes, plan) = authoring_plan(selector_source);
    let outer = plan.contract.message("pmlpbos.Outer").unwrap();
    let a = outer.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xAA, 0xBB], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA, 0xBB])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 17);
    let mut input = EncodeInput::new();
    input.insert(a, Value::bytes_value(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA, 0xBB]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 20);
}

#[test]
fn c4_table_multi_column_peek_keys_select_fixed_octet_arms() {
    let source = r#"syntax = "proto3";
package pmlptm;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmlptm.Outer"
  SET: {
    NAME: "twopeek" WIDTH: 4 WIDTH: 4
    ROW: { ID: "a" KEY: 1 KEY: 2 MEMBER: 2 RECEIVE_ONLY: true }
    ROW: { ID: "b" KEY: 3 KEY: 4 MEMBER: 3 RECEIVE_ONLY: true }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = {
      TABLE: "twopeek"
      KEY: { PEEK: { OFFSET: 0 WIDTH: 4 } }
      KEY: { PEEK: { OFFSET: 4 WIDTH: 4 } }
    };
    bytes a = 2 [(codec.OCTET_STRING).SIZE.FIXED = 1];
    bytes b = 3 [(codec.OCTET_STRING).SIZE.FIXED = 1];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmlptm.Outer").unwrap();
    let (a, b) = (outer.fields[0].id, outer.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x12], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::bytes_value(vec![0x12])))
    );
    assert_eq!(fields.get(b), None);
    let as_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    let decoded = decode_plan(&plan, &[0x34], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(a), None);
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::bytes_value(vec![0x34])))
    );
    let bs_steps = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(as_steps, 18);
    assert_eq!(bs_steps, 19);
    let mut input = EncodeInput::new();
    input.insert(a, Value::bytes_value(vec![0x12]));
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(0)));
}

#[test]
fn profile_records_restricted_marker_and_ignores_non_codec_metadata() {
    let template = r#"syntax = "proto3";
package pmeta;
import "google/protobuf/descriptor.proto";
import "core/options.proto";
extend google.protobuf.FileOptions { string FILE_NOTE = 52001; }
extend google.protobuf.MessageOptions { string NOTE = 52002; }
extend google.protobuf.FieldOptions { string TAG_NOTE = 52003; }
option (FILE_NOTE) = "file metadata";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmeta.Outer" RESTRICTED: true };
message Outer {
  option (NOTE) = "message metadata";
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(TAG_NOTE) = "field metadata", (codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(template);
    assert!(plan.restricted);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA], limits).unwrap();
    let outer = plan.contract.message("pmeta.Outer").unwrap();
    let value = outer.fields[0].id;
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );

    let unrestricted = template.replace("RESTRICTED: true", "RESTRICTED: false");
    let (_, plan) = authoring_plan(&unrestricted);
    assert!(!plan.restricted);
}

#[test]
fn c5_receive_guard_remaining_bits_is_exact_and_rejects_send_check() {
    let source = r#"syntax = "proto3";
package pmlrb;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlrb.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  optional uint32 extra = 2 [(codec.BITS) = 8, (codec.WHEN) = {
    SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    RECEIVE: { OP: EQ ARG: { REMAINING_BITS: true } ARG: { U: 8 } }
  }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmlrb.Outer").unwrap();
    let (flags, extra) = (outer.fields[0].id, outer.fields[1].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x22], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(extra),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x22
        }))
    );
    let present = decoded.budget.usage().get(Dimension::EvaluationSteps);
    let decoded = decode_plan(&plan, &[0x01], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(extra), None);
    let absent = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(present, 25);
    assert_eq!(absent, 16);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(extra, Value::uint(8, 0x22).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x22]);
    let epresent = encoded.budget.usage().get(Dimension::EvaluationSteps);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    let eabsent = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(epresent, 28);
    assert_eq!(eabsent, 18);

    let send_source = source.replace(
        r#"SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }"#,
        r#"SEND: { OP: EQ ARG: { REMAINING_BITS: true } ARG: { U: 8 } }"#,
    );
    let bytes = compile_authoring(&send_source);
    let error = PlanStore::default()
        .load(
            "remaining-send.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlrb.Outer.extra.WHEN.SEND");
    let check_source = r#"syntax = "proto3";
package pmlrbc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlrbc.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "remaining" TEST_EXPR: { OP: EQ ARG: { REMAINING_BITS: true } ARG: { U: 0 } } };
  uint32 flags = 1 [(codec.BITS) = 8];
}
"#;
    let bytes = compile_authoring(check_source);
    let error = PlanStore::default()
        .load(
            "remaining-check.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlrbc.Outer.CHECK[remaining]");
    let false_source = source.replace("REMAINING_BITS: true", "REMAINING_BITS: false");
    let bytes = compile_authoring(&false_source);
    let error = PlanStore::default()
        .load(
            "remaining-false.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "pmlrb.Outer");
}

#[test]
fn c4_table_prefixed_octet_value_arms_vary_lengths_and_validate() {
    let source = r#"syntax = "proto3";
package pmltpv;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmltpv.Outer"
  SET: {
    NAME: "prefbytes" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "prefbytes" KEY: { REF: "key" } };
    bytes a = 2 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 1 MAX: 2 }, (codec.FRAME).PREFIX_BITS = 8];
    bytes b = 3 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 1 MAX: 2 }, (codec.FRAME).PREFIX_BITS = 8];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmltpv.Outer").unwrap();
    let (key, a, b) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x01, 0xAA], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA])))
    );
    assert_eq!(fields.get(b), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 26);
    let decoded = decode_plan(&plan, &[0x02, 0x02, 0xBB, 0xCC], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::bytes_value(vec![0xBB, 0xCC])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 28);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a, Value::bytes_value(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0xAA]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 30);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b, Value::bytes_value(vec![0xBB, 0xCC]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x02, 0xBB, 0xCC]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 32);
    let error = decode_plan(&plan, &[0x01, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 24);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a, Value::bytes_value(vec![0xAA, 0xBB, 0xCC]));
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 9);
    let row_frame = source.replace(
        r#"ROW: { ID: "a" KEY: 1 MEMBER: 2 }"#,
        r#"ROW: { ID: "a" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }"#,
    );
    let (bytes, plan) = authoring_plan(&row_frame);
    let outer = plan.contract.message("pmltpv.Outer").unwrap();
    let (key, a, b) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA])))
    );
    let decoded = decode_plan(&plan, &[0x02, 0x02, 0xBB, 0xCC], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::bytes_value(vec![0xBB, 0xCC])))
    );
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a, Value::bytes_value(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x01, 0xAA]);
}

#[test]
fn c4_table_length_octet_value_arms_use_prior_length_and_validate() {
    let source = r#"syntax = "proto3";
package pmltpl;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmltpl.Outer"
  SET: {
    NAME: "lenbytes" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 3 }
    ROW: { ID: "b" KEY: 2 MEMBER: 4 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  uint32 length = 2 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "lenbytes" KEY: { REF: "key" } };
    bytes a = 3 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 1 MAX: 2 }, (codec.FRAME) = { LENGTH: { REF: "length" } }];
    bytes b = 4 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 1 MAX: 2 }, (codec.FRAME) = { LENGTH: { REF: "length" } }];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmltpl.Outer").unwrap();
    let (key, length, a, b) = (
        outer.fields[0].id,
        outer.fields[1].id,
        outer.fields[2].id,
        outer.fields[3].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x01, 0xAA], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 27);
    let decoded = decode_plan(&plan, &[0x02, 0x02, 0xBB, 0xCC], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::bytes_value(vec![0xBB, 0xCC])))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 29);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(length, Value::uint(8, 1).unwrap());
    input.insert(a, Value::bytes_value(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0xAA]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 32);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(length, Value::uint(8, 2).unwrap());
    input.insert(b, Value::bytes_value(vec![0xBB, 0xCC]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x02, 0xBB, 0xCC]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 34);
    let mut bad = EncodeInput::new();
    bad.insert(key, Value::uint(8, 1).unwrap());
    bad.insert(length, Value::uint(8, 2).unwrap());
    bad.insert(a, Value::bytes_value(vec![0xAA]));
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 10);
    let error = decode_plan(&plan, &[0x01, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(16)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 25);
    let row_frame = source.replace(
        r#"ROW: { ID: "a" KEY: 1 MEMBER: 3 }"#,
        r#"ROW: { ID: "a" KEY: 1 MEMBER: 3 FRAME: { PREFIX_BITS: 8 } }"#,
    );
    let (bytes, plan) = authoring_plan(&row_frame);
    let outer = plan.contract.message("pmltpl.Outer").unwrap();
    let (key, length, a, b) = (
        outer.fields[0].id,
        outer.fields[1].id,
        outer.fields[2].id,
        outer.fields[3].id,
    );
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x01, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA])))
    );
    let decoded = decode_plan(&plan, &[0x02, 0x02, 0xBB, 0xCC], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::bytes_value(vec![0xBB, 0xCC])))
    );
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(length, Value::uint(8, 1).unwrap());
    input.insert(a, Value::bytes_value(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0x01, 0xAA]);
}

#[test]
fn c2_receive_phase_check_can_read_remaining_bits_after_exact_tail() {
    let source = r#"syntax = "proto3";
package pmlrbc2;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pmlrbc2.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "remaining" PHASE: RECEIVE TEST_EXPR: { OP: EQ ARG: { REMAINING_BITS: true } ARG: { U: 0 } } };
  uint32 flags = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmlrbc2.Outer").unwrap();
    let flags = outer.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01], limits).unwrap();
    let ds = decoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(ds, 15);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01]);
    let es = encoded.budget.usage().get(Dimension::EvaluationSteps);
    assert_eq!(es, 15);

    let wrong = source.replace("ARG: { U: 0 }", "ARG: { U: 8 }");
    let (bytes, plan) = authoring_plan(&wrong);
    let error = decode_plan(&plan, &[0x01], roomy_call(bytes.len())).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 15);
}

#[test]
fn c11_static_constant_dispatch_binds_one_unique_entry_and_rejects_ambiguity() {
    let source = r#"syntax = "proto3";
package pdstat;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { U: 1 } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pdstat.A" }
    ROW: { ID: "b" KEY: 2 ENTRY: ".pdstat.B" }
  }
};
message A { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 8]; }
message B { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 16]; }
"#;
    let (bytes, plan) = authoring_plan(source);
    assert_eq!(plan.identity.root, ".pdstat.A");
    let a = plan.contract.message("pdstat.A").unwrap();
    let value = a.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0xAA], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 13);
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 15);

    let ambiguous = source
        .replace(
            r#"ROW: { ID: "b" KEY: 2 ENTRY: ".pdstat.B" }"#,
            r#"ROW: { ID: "b" KEY: 1 ENTRY: ".pdstat.B" PRIORITY: 20 }"#,
        )
        .replace(
            r#"ROW: { ID: "a" KEY: 1 ENTRY: ".pdstat.A" }"#,
            r#"ROW: { ID: "a" KEY: 1 ENTRY: ".pdstat.A" PRIORITY: 10 }"#,
        );
    let bytes = compile_authoring(&ambiguous);
    let error = PlanStore::default()
        .load(
            "dispatch-ambiguous.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
    assert_eq!(error.path, "profile.DISPATCH.TABLE");
    let both = source.replace(r#"VERSION: "RC1""#, r#"VERSION: "RC1" ROOT: ".pdstat.A""#);
    let bytes = compile_authoring(&both);
    let error = PlanStore::default()
        .load(
            "dispatch-both.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
    assert_eq!(error.path, "profile.ROOT");
    let member = source.replace(
        r#"SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pdstat.A" }
    ROW: { ID: "b" KEY: 2 ENTRY: ".pdstat.B" }
  }"#,
        r#"SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 1 }
    ROW: { ID: "b" KEY: 2 MEMBER: 1 }
  }"#,
    );
    let bytes = compile_authoring(&member);
    let error = PlanStore::default()
        .load(
            "dispatch-member.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "profile.DISPATCH.ENTRY");
    let miss = source.replace("KEY: { U: 1 }", "KEY: { U: 9 }");
    let bytes = compile_authoring(&miss);
    let error = PlanStore::default()
        .load(
            "dispatch-miss.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "profile.DISPATCH.ENTRY");
    let fallback = source
        .replace(r#"KEY: { U: 1 }"#, r#"KEY: { U: 9 }"#)
        .replace(
            r#"ROW: { ID: "b" KEY: 2 ENTRY: ".pdstat.B" }"#,
            r#"ROW: { ID: "b" KEY: 2 ENTRY: ".pdstat.B" }
    ROW: { ID: "fallback" OTHERWISE: true ENTRY: ".pdstat.A" }"#,
        );
    let (bytes, plan) = authoring_plan(&fallback);
    assert_eq!(plan.identity.root, ".pdstat.A");
    let decoded = decode_plan(&plan, &[0xAA], roomy_call(bytes.len())).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
}

#[test]
fn c4_table_fixed_message_value_arms_encode_and_decode_leaf_fields() {
    let source = r#"syntax = "proto3";
package pmltpm;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmltpm.Outer"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    ChildA a = 2 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
    ChildB b = 3 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
  }
}
message ChildA { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 16]; }
message ChildB { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 16]; }
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmltpm.Outer").unwrap();
    let key = outer.fields[0].id;
    let a_value = plan.contract.message("pmltpm.ChildA").unwrap().fields[0].id;
    let b_value = plan.contract.message("pmltpm.ChildB").unwrap().fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xAA, 0xBB], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0xAABB
        }))
    );
    assert_eq!(fields.get(b_value), None);
    assert_eq!(decoded.budget.usage().get(Dimension::EvaluationSteps), 38);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a_value, Value::uint(16, 0xAABB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA, 0xBB]);
    assert_eq!(encoded.budget.usage().get(Dimension::EvaluationSteps), 44);
    let mut bad = EncodeInput::new();
    bad.insert(key, Value::uint(8, 1).unwrap());
    bad.insert(a_value, Value::uint(16, 0xAABB).unwrap());
    bad.insert(b_value, Value::uint(16, 0xCCDD).unwrap());
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.bit, Some(BitOffset(8)));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);

    let duplicate = source.replace("ChildB b = 3", "ChildA b = 3");
    let duplicate_bytes = compile_authoring(&duplicate);
    let error = PlanStore::default()
        .load(
            "message-arm-duplicate.pb",
            &duplicate_bytes,
            roomy_limits(duplicate_bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "body");
    let unequal = source.replace(
        r#"ChildA a = 2 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }]"#,
        r#"ChildA a = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }]"#,
    );
    let (bytes, plan) = authoring_plan(&unequal);
    let outer = plan.contract.message("pmltpm.Outer").unwrap();
    let key = outer.fields[0].id;
    let a_value = plan.contract.message("pmltpm.ChildA").unwrap().fields[0].id;
    let b_value = plan.contract.message("pmltpm.ChildB").unwrap().fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0xAABB
        }))
    );

    let decoded = decode_plan(&plan, &[0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0xAABB
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a_value, Value::uint(16, 0xAABB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0xAA, 0xBB]);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_value, Value::uint(16, 0xAABB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xAA, 0xBB]);
}

#[test]
fn c4_row_prefix_frames_measure_variable_prefixed_octet_arms() {
    let source = r#"syntax = "proto3";
package pvrf;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pvrf.Outer"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    bytes a = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
    bytes b = 3 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pvrf.Outer").unwrap();
    let (key, a, b) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::Bytes(vec![0xAA])))
    );
    assert_eq!(fields.get(b), None);

    let decoded = decode_plan(&plan, &[0x02, 0x03, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::Bytes(vec![0xAA, 0xBB])))
    );
    assert_eq!(fields.get(a), None);

    let error = decode_plan(&plan, &[0x01, 0x03, 0x01, 0xAA, 0xFF], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    let error = decode_plan(&plan, &[0x01, 0x01, 0x01, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::OutOfRegion);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a, Value::Bytes(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x01, 0xAA]);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b, Value::Bytes(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x03, 0x02, 0xAA, 0xBB]);

    let unaligned = source.replace("PREFIX_BITS: 8 }]", "PREFIX_BITS: 7 }]");
    let bytes = compile_authoring(&unaligned);
    let error = PlanStore::default()
        .load(
            "unaligned-row-prefixed-octet-arm.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c4_rest_message_table_arms_validate_suffix_and_round_trip() {
    let source = r#"syntax = "proto3";
package ptre;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ptre.Outer"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    ChildA a = 2 [(codec.FRAME) = { REST: true RESERVE_BITS: 8 }];
    ChildB b = 3 [(codec.FRAME) = { REST: true RESERVE_BITS: 8 }];
  }
  uint32 tail = 4 [(codec.BITS) = 8];
}
message ChildA {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
message ChildB {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("ptre.Outer").unwrap();
    let child_a = plan.contract.message("ptre.ChildA").unwrap();
    let child_b = plan.contract.message("ptre.ChildB").unwrap();
    let (key, tail) = (outer.fields[0].id, outer.fields[3].id);
    let (a_value, b_value) = (child_a.fields[0].id, child_b.fields[0].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xAA, 0x55], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x55
        }))
    );

    let decoded = decode_plan(&plan, &[0x02, 0xBB, 0x55], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xBB
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a_value, Value::uint(8, 0xAA).unwrap());
    input.insert(tail, Value::uint(8, 0x55).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA, 0x55]);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_value, Value::uint(8, 0xBB).unwrap());
    input.insert(tail, Value::uint(8, 0x55).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xBB, 0x55]);

    let mut missing_tail = EncodeInput::new();
    missing_tail.insert(key, Value::uint(8, 1).unwrap());
    missing_tail.insert(a_value, Value::uint(8, 0xAA).unwrap());
    let error = encode_plan(&plan, &missing_tail, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);

    let mismatch = source.replace("RESERVE_BITS: 8", "RESERVE_BITS: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "mismatched-rest-message-table-arm.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c4_prefix_framed_message_arms_accept_bit_unit_and_back_included_bits() {
    let source = r#"syntax = "proto3";
package pmb;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmb.Outer"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    ChildA a = 2 [(codec.FRAME) = { PREFIX_BITS: 8 UNIT: BITS }];
    ChildB b = 3 [(codec.FRAME) = { PREFIX_BITS: 8 UNIT: BITS }];
  }
}
message ChildA {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message ChildB {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmb.Outer").unwrap();
    let child_a = plan.contract.message("pmb.ChildA").unwrap();
    let child_b = plan.contract.message("pmb.ChildB").unwrap();
    let (key, a_payload, b_payload) = (
        outer.fields[0].id,
        child_a.fields[0].id,
        child_b.fields[0].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x10, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA])))
    );
    assert_eq!(fields.get(b_payload), None);

    let decoded = decode_plan(&plan, &[0x02, 0x18, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA, 0xBB])))
    );
    assert_eq!(fields.get(a_payload), None);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a_payload, Value::Bytes(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x10, 0x01, 0xAA]);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_payload, Value::Bytes(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x18, 0x02, 0xAA, 0xBB]);

    let error = decode_plan(&plan, &[0x01, 0x08, 0x01, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::OutOfRegion);

    let included = source.replace(
        "PREFIX_BITS: 8 UNIT: BITS",
        "PREFIX_BITS: 8 UNIT: BITS INCLUDED_BITS: 8",
    );
    let (bytes, plan) = authoring_plan(&included);
    let outer = plan.contract.message("pmb.Outer").unwrap();
    let child_a = plan.contract.message("pmb.ChildA").unwrap();
    let child_b = plan.contract.message("pmb.ChildB").unwrap();
    let (key, a_payload, b_payload) = (
        outer.fields[0].id,
        child_a.fields[0].id,
        child_b.fields[0].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x18, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA])))
    );

    let decoded = decode_plan(&plan, &[0x02, 0x20, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA, 0xBB])))
    );

    let error = decode_plan(&plan, &[0x01, 0x10, 0x01, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::OutOfRegion);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a_payload, Value::Bytes(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x18, 0x01, 0xAA]);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_payload, Value::Bytes(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x20, 0x02, 0xAA, 0xBB]);

    let unbacked = source.replace(
        "PREFIX_BITS: 8 UNIT: BITS",
        "PREFIX_BITS: 8 UNIT: BITS INCLUDED_BITS: 24",
    );
    let bytes = compile_authoring(&unbacked);
    let error = PlanStore::default()
        .load(
            "unbacked-included-prefixed-bit-message-arm.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c4_prefix_framed_message_arms_support_nested_choice() {
    let source = r#"syntax = "proto3";
package pmx;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmx.Outer"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    ChildA a = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }];
    ChildB b = 3 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  }
}
message ChildA {
  option (codec.SEQUENCE) = true;
  oneof pick {
    option (codec.CHOICE) = { BIT_WIDTH: 4 };
    uint32 x = 1 [(codec.CASE) = 1, (codec.BITS) = 8];
    uint32 y = 2 [(codec.CASE) = 2, (codec.BITS) = 8];
  }
}
message ChildB {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmx.Outer").unwrap();
    let child_a = plan.contract.message("pmx.ChildA").unwrap();
    let child_b = plan.contract.message("pmx.ChildB").unwrap();
    let key = outer.fields[0].id;
    let (x, y) = (child_a.fields[0].id, child_a.fields[1].id);
    let b_value = child_b.fields[0].id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x01, 0x1A], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(x),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x1A
        }))
    );
    assert_eq!(fields.get(y), None);
    assert_eq!(fields.get(b_value), None);

    let decoded = decode_plan(&plan, &[0x02, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    assert_eq!(fields.get(x), None);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(x, Value::uint(8, 0x1A).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0x1A]);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0xAA]);

    let mut crossed = EncodeInput::new();
    crossed.insert(key, Value::uint(8, 1).unwrap());
    crossed.insert(b_value, Value::uint(8, 0xAA).unwrap());
    let error = encode_plan(&plan, &crossed, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    let unequal = source.replace(
        "uint32 value = 1 [(codec.BITS) = 8];",
        "uint32 value = 1 [(codec.BITS) = 16];",
    );
    let (bytes, plan) = authoring_plan(&unequal);
    let outer = plan.contract.message("pmx.Outer").unwrap();
    let child_b = plan.contract.message("pmx.ChildB").unwrap();
    let (key, b_value) = (outer.fields[0].id, child_b.fields[0].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::UInt {
            width: 16,
            value: 0xAABB
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_value, Value::uint(16, 0xAABB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x02, 0xAA, 0xBB]);
}

#[test]
fn c4_prefix_framed_message_arms_round_trip_heterogeneous_child_lengths() {
    let source = r#"syntax = "proto3";
package pmx;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pmx.Outer"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    ChildA a = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }];
    ChildB b = 3 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  }
}
message ChildA {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message ChildB {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pmx.Outer").unwrap();
    let child_a = plan.contract.message("pmx.ChildA").unwrap();
    let child_b = plan.contract.message("pmx.ChildB").unwrap();
    let (key, a_payload, b_payload) = (
        outer.fields[0].id,
        child_a.fields[0].id,
        child_b.fields[0].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA])))
    );
    assert_eq!(fields.get(b_payload), None);

    let decoded = decode_plan(&plan, &[0x02, 0x03, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA, 0xBB])))
    );
    assert_eq!(fields.get(a_payload), None);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a_payload, Value::Bytes(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x01, 0xAA]);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_payload, Value::Bytes(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x03, 0x02, 0xAA, 0xBB]);

    let mut crossed = EncodeInput::new();
    crossed.insert(key, Value::uint(8, 1).unwrap());
    crossed.insert(b_payload, Value::Bytes(vec![0xAA, 0xBB]));
    let error = encode_plan(&plan, &crossed, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
}

#[test]
fn c6_repeated_message_at_bit_asserts_list_start() {
    let source = r#"syntax = "proto3";
package prma;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prma.AtList" };
message AtList {
  option (codec.SEQUENCE) = true;
  uint32 head = 1 [(codec.BITS) = 8];
  repeated Item items = 2 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.LAYOUT) = { AT_BIT: 8 },
    (codec.SEQUENCE_OF) = { END: true MAX_PHYSICAL: 4 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prma.AtList").unwrap();
    let item = plan.contract.message("prma.Item").unwrap();
    let (head, items) = (list.fields[0].id, list.fields[1].id);
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0xAB, 0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(items),
        Some(&Presence::Present(Value::Repeated {
            field: items,
            items: vec![make_item(0x11), make_item(0x22)]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(head, Value::uint(8, 0xAB).unwrap());
    input.insert(
        items,
        Value::repeated(items, vec![make_item(0x11), make_item(0x22)]),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0xAB, 0x11, 0x22]);

    let mismatch = source.replace("AT_BIT: 8", "AT_BIT: 16");
    let bytes = compile_authoring(&mismatch);
    let error = PlanStore::default()
        .load(
            "repeated-message-at-bit-static.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c6_end_terminated_fixed_message_list_round_trips_with_item_isolation() {
    let source = r#"syntax = "proto3";
package prm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prm.ItemList" };
message ItemList {
  option (codec.SEQUENCE) = true;
    repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { END: true MAX_PHYSICAL: 4 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prm.ItemList").unwrap();
    let item = plan.contract.message("prm.Item").unwrap();
    let list_field = list.fields[0].id;
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: vec![make_item(0x11), make_item(0x22), make_item(0x33)]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0x22, 0x33]);

    let mut too_many = EncodeInput::new();
    too_many.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![
                make_item(0x11),
                make_item(0x22),
                make_item(0x33),
                make_item(0x44),
                make_item(0x55),
            ],
        ),
    );
    let error = encode_plan(&plan, &too_many, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut empty = EncodeInput::new();
    empty.insert(list_field, Value::repeated(list_field, Vec::new()));
    let error = encode_plan(&plan, &empty, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    let decode_empty = decode_plan(&plan, &[], limits).unwrap_err();
    assert_eq!(decode_empty.code, Code::InvalidLength);

    let allow_empty = source.replace("END: true", "END: true ALLOW_EMPTY: true");
    let (bytes, plan) = authoring_plan(&allow_empty);
    let list = plan.contract.message("prm.ItemList").unwrap();
    let list_field = list.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(0));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: Vec::new()
        }))
    );
    let mut empty = EncodeInput::new();
    empty.insert(list_field, Value::repeated(list_field, Vec::new()));
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert!(encoded.bytes.is_empty());

    let missing_bound = source.replace(" MAX_PHYSICAL: 4", "");
    let bytes = compile_authoring(&missing_bound);
    let error = PlanStore::default()
        .load(
            "unbounded-message-list.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c6_end_terminated_prefixed_message_list_round_trips_heterogeneous_items() {
    let source = r#"syntax = "proto3";
package prp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prp.PrefixedItemList" };
message PrefixedItemList {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.FRAME) = { PREFIX_BITS: 8 },
    (codec.SEQUENCE_OF) = { END: true MAX_PHYSICAL: 3 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prp.PrefixedItemList").unwrap();
    let item = plan.contract.message("prp.Item").unwrap();
    let list_field = list.fields[0].id;
    let payload = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |payload_bytes: Vec<u8>| {
        let mut fields = FieldMap::default();
        fields.insert(payload, Presence::Present(Value::Bytes(payload_bytes)));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x02, 0x01, 0xAA, 0x03, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(56));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: vec![make_item(vec![0xAA]), make_item(vec![0xAA, 0xBB])]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(vec![0xAA]), make_item(vec![0xAA, 0xBB])],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(
        encoded.bytes,
        vec![0x02, 0x01, 0xAA, 0x03, 0x02, 0xAA, 0xBB]
    );

    let mut too_many = EncodeInput::new();
    too_many.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![
                make_item(vec![0xAA]),
                make_item(vec![0xAA]),
                make_item(vec![0xAA]),
                make_item(vec![0xAA]),
            ],
        ),
    );
    let error = encode_plan(&plan, &too_many, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut empty = EncodeInput::new();
    empty.insert(list_field, Value::repeated(list_field, Vec::new()));
    let error = encode_plan(&plan, &empty, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    let error = decode_plan(&plan, &[], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);

    let allow_empty = source.replace("END: true", "END: true ALLOW_EMPTY: true");
    let (bytes, plan) = authoring_plan(&allow_empty);
    let list = plan.contract.message("prp.PrefixedItemList").unwrap();
    let list_field = list.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(0));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: Vec::new()
        }))
    );
    let mut empty = EncodeInput::new();
    empty.insert(list_field, Value::repeated(list_field, Vec::new()));
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert!(encoded.bytes.is_empty());
}

#[test]
fn c6_count_prefixed_fixed_message_list_round_trips_and_checks_count() {
    let source = r#"syntax = "proto3";
package prc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prc.CountedList" };
message CountedList {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prc.CountedList").unwrap();
    let item = plan.contract.message("prc.Item").unwrap();
    let list_field = list.fields[0].id;
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: vec![make_item(0x11), make_item(0x22)]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11, 0x22]);

    let decoded = decode_plan(&plan, &[0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: Vec::new()
        }))
    );
    let mut empty = EncodeInput::new();
    empty.insert(list_field, Value::repeated(list_field, Vec::new()));
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);

    let error = decode_plan(&plan, &[0x05], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    let mut too_many = EncodeInput::new();
    too_many.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![
                make_item(0x11),
                make_item(0x22),
                make_item(0x33),
                make_item(0x44),
                make_item(0x55),
            ],
        ),
    );
    let error = encode_plan(&plan, &too_many, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
}

#[test]
fn c6_fixed_count_message_list_enforces_exact_count_and_allows_zero() {
    let source = r#"syntax = "proto3";
package prf;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prf.FixedList" };
message FixedList {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { FIXED: 2 } MAX_PHYSICAL: 2 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prf.FixedList").unwrap();
    let item = plan.contract.message("prf.Item").unwrap();
    let list_field = list.fields[0].id;
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: vec![make_item(0x11), make_item(0x22)]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x11, 0x22]);

    let mut one = EncodeInput::new();
    one.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11)]),
    );
    let error = encode_plan(&plan, &one, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    let error = decode_plan(&plan, &[0x11], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);

    let zero = source.replace("COUNT: { FIXED: 2 }", "COUNT: { FIXED: 0 }");
    let (bytes, plan) = authoring_plan(&zero);
    let list = plan.contract.message("prf.FixedList").unwrap();
    let list_field = list.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(0));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: Vec::new()
        }))
    );
    let mut empty = EncodeInput::new();
    empty.insert(list_field, Value::repeated(list_field, Vec::new()));
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert!(encoded.bytes.is_empty());
}

#[test]
fn c6_field_ref_message_list_reads_and_asserts_an_earlier_scalar_count() {
    let source = r#"syntax = "proto3";
package prr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prr.RefList" };
message RefList {
  option (codec.SEQUENCE) = true;
  uint32 count = 1 [(codec.BITS) = 8];
  repeated Item items = 2 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { FIELD_REF: "count" } MAX_PHYSICAL: 4 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prr.RefList").unwrap();
    let item = plan.contract.message("prr.Item").unwrap();
    let (count_field, list_field) = (list.fields[0].id, list.fields[1].id);
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: vec![make_item(0x11), make_item(0x22)]
        }))
    );

    let mut input = EncodeInput::new();
    input.insert(count_field, Value::uint(8, 2).unwrap());
    input.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11, 0x22]);

    let decoded = decode_plan(&plan, &[0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: Vec::new()
        }))
    );
    let mut empty = EncodeInput::new();
    empty.insert(count_field, Value::uint(8, 0).unwrap());
    empty.insert(list_field, Value::repeated(list_field, Vec::new()));
    let encoded = encode_plan(&plan, &empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);

    let error = decode_plan(&plan, &[0x05], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut mismatch = EncodeInput::new();
    mismatch.insert(count_field, Value::uint(8, 3).unwrap());
    mismatch.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut missing = EncodeInput::new();
    missing.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
}

#[test]
fn c6_size_bounds_apply_to_counted_and_end_message_lists() {
    let source = r#"syntax = "proto3";
package prs;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prs.SizedList" };
message SizedList {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = {
      COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4
      SIZE: { RANGE: { MIN: 2 MAX: 3 } }
    }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prs.SizedList").unwrap();
    let item = plan.contract.message("prs.Item").unwrap();
    let list_field = list.fields[0].id;
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x02, 0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let error = decode_plan(&plan, &[0x01, 0x11], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    let error = decode_plan(&plan, &[0x04, 0x11, 0x22, 0x33, 0x44], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut one = EncodeInput::new();
    one.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11)]),
    );
    let error = encode_plan(&plan, &one, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut two = EncodeInput::new();
    two.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    let encoded = encode_plan(&plan, &two, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11, 0x22]);

    let end_source = source
        .replace(
            "COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4",
            "END: true MAX_PHYSICAL: 4",
        )
        .replace("RANGE: { MIN: 2 MAX: 3 }", "RANGE: { MIN: 1 MAX: 2 }");
    let (bytes, plan) = authoring_plan(&end_source);
    let list = plan.contract.message("prs.SizedList").unwrap();
    let list_field = list.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x11, 0x22], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let error = decode_plan(&plan, &[0x11, 0x22, 0x33], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(24)));

    let mut three = EncodeInput::new();
    three.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let error = encode_plan(&plan, &three, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let fixed_source = source
        .replace(
            "COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4",
            "COUNT: { FIXED: 2 } MAX_PHYSICAL: 2",
        )
        .replace("RANGE: { MIN: 2 MAX: 3 }", "FIXED: 1");
    let bytes = compile_authoring(&fixed_source);
    let error = PlanStore::default()
        .load(
            "contradictory-message-size.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);
}

#[test]
fn c6_size_bounds_apply_to_prefixed_message_lists() {
    let source = r#"syntax = "proto3";
package prps;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prps.SizedList" };
message SizedList {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.FRAME) = { PREFIX_BITS: 8 },
    (codec.SEQUENCE_OF) = {
      END: true MAX_PHYSICAL: 3
      SIZE: { FIXED: 2 }
    }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prps.SizedList").unwrap();
    let item = plan.contract.message("prps.Item").unwrap();
    let list_field = list.fields[0].id;
    let payload = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |payload_bytes: Vec<u8>| {
        let mut fields = FieldMap::default();
        fields.insert(payload, Presence::Present(Value::Bytes(payload_bytes)));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x02, 0x01, 0xAA, 0x02, 0x01, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(48));
    let error = decode_plan(&plan, &[0x02, 0x01, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(error.bit, Some(BitOffset(24)));

    let mut one = EncodeInput::new();
    one.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(vec![0xAA])]),
    );
    let error = encode_plan(&plan, &one, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut two = EncodeInput::new();
    two.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(vec![0xAA]), make_item(vec![0xBB])],
        ),
    );
    let encoded = encode_plan(&plan, &two, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0xAA, 0x02, 0x01, 0xBB]);
}

#[test]
fn c4_table_length_message_value_arms_assert_length_and_decode_child_frames() {
    let source = r#"syntax = "proto3";
package ptlm;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ptlm.LengthArms"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 4 }
    ROW: { ID: "b" KEY: 2 MEMBER: 5 }
  }
};
message LengthArms {
  option (codec.SEQUENCE) = true;
  uint32 len_a = 1 [(codec.BITS) = 8];
  uint32 len_b = 2 [(codec.BITS) = 8];
  uint32 key = 3 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    ChildA a = 4 [(codec.FRAME) = { LENGTH: { REF: "len_a" } }];
    ChildB b = 5 [(codec.FRAME) = { LENGTH: { REF: "len_b" } }];
  }
}
message ChildA {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
message ChildB {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("ptlm.LengthArms").unwrap();
    let child_a = plan.contract.message("ptlm.ChildA").unwrap();
    let child_b = plan.contract.message("ptlm.ChildB").unwrap();
    let (len_a, len_b, key, a, b) = (
        outer.fields[0].id,
        outer.fields[1].id,
        outer.fields[2].id,
        outer.fields[3].id,
        outer.fields[4].id,
    );
    let (a_value, b_value) = (child_a.fields[0].id, child_b.fields[0].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x01, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let decoded = decode_plan(&plan, &[0x01, 0x01, 0x02, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xBB
        }))
    );
    let error = decode_plan(&plan, &[0x02, 0x01, 0x01, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);

    let mut input = EncodeInput::new();
    input.insert(len_a, Value::uint(8, 1).unwrap());
    input.insert(len_b, Value::uint(8, 1).unwrap());
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a_value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0x01, 0xAA]);

    let mut input = EncodeInput::new();
    input.insert(len_a, Value::uint(8, 1).unwrap());
    input.insert(len_b, Value::uint(8, 1).unwrap());
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_value, Value::uint(8, 0xBB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0x02, 0xBB]);

    let mut mismatch = EncodeInput::new();
    mismatch.insert(len_a, Value::uint(8, 2).unwrap());
    mismatch.insert(len_b, Value::uint(8, 1).unwrap());
    mismatch.insert(key, Value::uint(8, 1).unwrap());
    mismatch.insert(a_value, Value::uint(8, 0xAA).unwrap());
    let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);

    let _ = (a, b);
}

#[test]
fn c4_table_variable_length_message_arms_measure_and_assert_child_length() {
    let source = r#"syntax = "proto3";
package ptlv;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ptlv.LengthArms"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 4 }
    ROW: { ID: "b" KEY: 2 MEMBER: 5 }
  }
};
message LengthArms {
  option (codec.SEQUENCE) = true;
  uint32 len_a = 1 [(codec.BITS) = 8];
  uint32 len_b = 2 [(codec.BITS) = 8];
  uint32 key = 3 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    ChildA a = 4 [(codec.FRAME) = { LENGTH: { REF: "len_a" } }];
    ChildB b = 5 [(codec.FRAME) = { LENGTH: { REF: "len_b" } }];
  }
}
message ChildA {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message ChildB {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("ptlv.LengthArms").unwrap();
    let child_a = plan.contract.message("ptlv.ChildA").unwrap();
    let child_b = plan.contract.message("ptlv.ChildB").unwrap();
    let (len_a, len_b, key) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let (a_payload, b_payload) = (child_a.fields[0].id, child_b.fields[0].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x01, 0x01, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA])))
    );
    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x02, 0x01, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_payload),
        Some(&Presence::Present(Value::Bytes(vec![0xBB])))
    );
    let error = decode_plan(&plan, &[0x03, 0x01, 0x01, 0x01, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::OutOfRegion);

    let mut input = EncodeInput::new();
    input.insert(len_a, Value::uint(8, 2).unwrap());
    input.insert(len_b, Value::uint(8, 1).unwrap());
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(a_payload, Value::Bytes(vec![0xAA]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0x01, 0x01, 0xAA]);

    let mut input = EncodeInput::new();
    input.insert(len_a, Value::uint(8, 1).unwrap());
    input.insert(len_b, Value::uint(8, 2).unwrap());
    input.insert(key, Value::uint(8, 2).unwrap());
    input.insert(b_payload, Value::Bytes(vec![0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x02, 0x01, 0xBB]);

    let mut mismatch = EncodeInput::new();
    mismatch.insert(len_a, Value::uint(8, 3).unwrap());
    mismatch.insert(len_b, Value::uint(8, 1).unwrap());
    mismatch.insert(key, Value::uint(8, 1).unwrap());
    mismatch.insert(a_payload, Value::Bytes(vec![0xAA]));
    let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
}

#[test]
fn c4_prefix_table_otherwise_value_receive_only_decodes_unmatched_keys() {
    let source = r#"syntax = "proto3";
package ptpc;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ptpc.PrefixedValue"
  SET: {
    NAME: "prefixed" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 }
    ROW: { ID: "b" KEY: 7 MEMBER: 3 }
    ROW: { ID: "other" OTHERWISE: true MEMBER: 2 RECEIVE_ONLY: true }
  }
};
message PrefixedValue {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "prefixed" PREFIX_BITS: 8 };
    uint32 a = 2 [(codec.BITS) = 8];
    uint32 b = 3 [(codec.BITS) = 8];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("ptpc.PrefixedValue").unwrap();
    let (a, b) = (message.fields[0].id, message.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xAA
        }))
    );
    let decoded = decode_plan(&plan, &[0x09, 0xCC], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0xCC
        }))
    );
    assert_eq!(fields.get(b), None);

    let mut input = EncodeInput::new();
    input.insert(a, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA]);
    let mut input = EncodeInput::new();
    input.insert(b, Value::uint(8, 0xBB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x07, 0xBB]);

    let error = encode_plan(&plan, &EncodeInput::new(), limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);

    let writable = source.replace(" RECEIVE_ONLY: true", "");
    let bytes = compile_authoring(&writable);
    let error = PlanStore::default()
        .load(
            "writable-prefix-complement.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c2_match_item_test_supports_boolean_and_present_on_guarded_fields() {
    let source = r#"syntax = "proto3";
package prmp;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prmp.MatchPresent" };
message MatchPresent {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "two_present_matches"
    TEST_EXPR: {
      OP: EQ
      ARG: {
        MATCH: {
          PATH: "items[]"
          TEST: {
            OP: AND
            ARG: { PRESENT: "extra" }
            ARG: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
          }
          CAP: 2
        }
      }
      ARG: { U: 2 }
    }
  };
  repeated Item items = 1 [
    (codec.FRAME) = { PREFIX_BITS: 8 },
    (codec.SEQUENCE_OF) = { END: true MAX_PHYSICAL: 4 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  optional uint32 extra = 2 [
    (codec.BITS) = 8,
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
  uint32 value = 3 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prmp.MatchPresent").unwrap();
    let item = plan.contract.message("prmp.Item").unwrap();
    let list_field = list.fields[0].id;
    let (flags, extra, value) = (item.fields[0].id, item.fields[1].id, item.fields[2].id);
    let limits = roomy_call(bytes.len());
    let make_item = |with_extra: bool, extra_value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            flags,
            Presence::Present(Value::UInt {
                width: 8,
                value: u64::from(with_extra),
            }),
        );
        if with_extra {
            fields.insert(
                extra,
                Presence::Present(Value::UInt {
                    width: 8,
                    value: extra_value,
                }),
            );
        }
        fields.insert(value, Presence::Present(Value::UInt { width: 8, value: 1 }));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(
        &plan,
        &[0x03, 0x01, 0xAA, 0x01, 0x03, 0x01, 0xBB, 0x01],
        limits,
    )
    .unwrap();
    assert_eq!(decoded.end, BitOffset(64));
    let error =
        decode_plan(&plan, &[0x03, 0x01, 0xAA, 0x01, 0x02, 0x00, 0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);

    let mut input = EncodeInput::new();
    input.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(true, 0xAA), make_item(true, 0xBB)],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(
        encoded.bytes,
        vec![0x03, 0x01, 0xAA, 0x01, 0x03, 0x01, 0xBB, 0x01]
    );

    let mut short = EncodeInput::new();
    short.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(true, 0xAA), make_item(false, 0)]),
    );
    let error = encode_plan(&plan, &short, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
}

#[test]
fn c6_count_map_maps_codes_to_physical_message_counts() {
    let source = r#"syntax = "proto3";
package prcm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prcm.MappedList" };
message MappedList {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = {
      COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4
      MAP: { CODE: 2 PHYSICAL: 1 LOGICAL: 1 }
      MAP: { CODE: 5 PHYSICAL: 3 LOGICAL: 3 }
    }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prcm.MappedList").unwrap();
    let item = plan.contract.message("prcm.Item").unwrap();
    let list_field = list.fields[0].id;
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x02, 0x11], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: vec![make_item(0x11)]
        }))
    );
    let decoded = decode_plan(&plan, &[0x05, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let error = decode_plan(&plan, &[0x03], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut one = EncodeInput::new();
    one.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11)]),
    );
    let encoded = encode_plan(&plan, &one, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11]);

    let mut three = EncodeInput::new();
    three.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let encoded = encode_plan(&plan, &three, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x05, 0x11, 0x22, 0x33]);

    let mut two = EncodeInput::new();
    two.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    let error = encode_plan(&plan, &two, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
}

#[test]
fn c6_field_ref_count_map_uses_referenced_code_and_physical_count() {
    let source = r#"syntax = "proto3";
package prcmr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prcmr.MappedList" };
message MappedList {
  option (codec.SEQUENCE) = true;
  uint32 code = 1 [(codec.BITS) = 8];
  repeated Item items = 2 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = {
      COUNT: { FIELD_REF: "code" } MAX_PHYSICAL: 3
      MAP: { CODE: 2 PHYSICAL: 1 LOGICAL: 1 }
      MAP: { CODE: 5 PHYSICAL: 3 LOGICAL: 3 }
    }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prcmr.MappedList").unwrap();
    let item = plan.contract.message("prcmr.Item").unwrap();
    let (code, list_field) = (list.fields[0].id, list.fields[1].id);
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x02, 0x11], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let decoded = decode_plan(&plan, &[0x05, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let error = decode_plan(&plan, &[0x03], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);

    let mut one = EncodeInput::new();
    one.insert(code, Value::uint(8, 2).unwrap());
    one.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11)]),
    );
    let encoded = encode_plan(&plan, &one, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x11]);

    let mut three = EncodeInput::new();
    three.insert(code, Value::uint(8, 5).unwrap());
    three.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let encoded = encode_plan(&plan, &three, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x05, 0x11, 0x22, 0x33]);

    let mut mismatch = EncodeInput::new();
    mismatch.insert(code, Value::uint(8, 2).unwrap());
    mismatch.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
}

#[test]
fn c6_count_map_distinct_logical_count_asserts_named_field() {
    let source = r#"syntax = "proto3";
package prcml;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prcml.MappedLogical" };
message MappedLogical {
  option (codec.SEQUENCE) = true;
  uint32 logical = 1 [(codec.BITS) = 8];
  repeated Item items = 2 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = {
      COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4
      LOGICAL: "logical"
      MAP: { CODE: 2 PHYSICAL: 1 LOGICAL: 1 }
      MAP: { CODE: 5 PHYSICAL: 3 LOGICAL: 2 }
    }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prcml.MappedLogical").unwrap();
    let item = plan.contract.message("prcml.Item").unwrap();
    let (logical_field, list_field) = (list.fields[0].id, list.fields[1].id);
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x02, 0x05, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let error = decode_plan(&plan, &[0x03, 0x05, 0x11, 0x22, 0x33], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);

    let mut three = EncodeInput::new();
    three.insert(logical_field, Value::uint(8, 2).unwrap());
    three.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let encoded = encode_plan(&plan, &three, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x05, 0x11, 0x22, 0x33]);

    let mut wrong_logical = EncodeInput::new();
    wrong_logical.insert(logical_field, Value::uint(8, 3).unwrap());
    wrong_logical.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let error = encode_plan(&plan, &wrong_logical, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);

    let missing_logical = source.replace("      LOGICAL: \"logical\"\n", "");
    let bytes = compile_authoring(&missing_logical);
    let error = PlanStore::default()
        .load(
            "missing-logical-field.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c6_field_ref_map_distinct_logical_count_asserts_named_field() {
    let source = r#"syntax = "proto3";
package prcmlr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prcmlr.MappedLogical" };
message MappedLogical {
  option (codec.SEQUENCE) = true;
  uint32 code = 1 [(codec.BITS) = 8];
  uint32 logical = 2 [(codec.BITS) = 8];
  repeated Item items = 3 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = {
      COUNT: { FIELD_REF: "code" } MAX_PHYSICAL: 3
      LOGICAL: "logical"
      MAP: { CODE: 2 PHYSICAL: 1 LOGICAL: 1 }
      MAP: { CODE: 5 PHYSICAL: 3 LOGICAL: 2 }
    }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prcmlr.MappedLogical").unwrap();
    let item = plan.contract.message("prcmlr.Item").unwrap();
    let (code_field, logical_field, list_field) =
        (list.fields[0].id, list.fields[1].id, list.fields[2].id);
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x05, 0x02, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let error = decode_plan(&plan, &[0x05, 0x03, 0x11, 0x22, 0x33], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);

    let mut input = EncodeInput::new();
    input.insert(code_field, Value::uint(8, 5).unwrap());
    input.insert(logical_field, Value::uint(8, 2).unwrap());
    input.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x05, 0x02, 0x11, 0x22, 0x33]);

    let mut wrong_code = EncodeInput::new();
    wrong_code.insert(code_field, Value::uint(8, 2).unwrap());
    wrong_code.insert(logical_field, Value::uint(8, 2).unwrap());
    wrong_code.insert(
        list_field,
        Value::repeated(
            list_field,
            vec![make_item(0x11), make_item(0x22), make_item(0x33)],
        ),
    );
    let error = encode_plan(&plan, &wrong_code, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
}

#[test]
fn c6_finish_below_bits_consumes_message_list_residual_without_an_item() {
    let source = r#"syntax = "proto3";
package prfb;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prfb.ResidualList" };
message ResidualList {
  option (codec.SEQUENCE) = true;
  uint32 prefix = 1 [(codec.BITS) = 4];
  repeated Item items = 2 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = {
      END: true MAX_PHYSICAL: 4
      FINISH_BELOW_BITS: 5
    }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prfb.ResidualList").unwrap();
    let item = plan.contract.message("prfb.Item").unwrap();
    let (prefix, items_field) = (list.fields[0].id, list.fields[1].id);
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0xA5, 0x5F], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(prefix),
        Some(&Presence::Present(Value::UInt {
            width: 4,
            value: 0xA
        }))
    );
    assert_eq!(
        fields.get(items_field),
        Some(&Presence::Present(Value::Repeated {
            field: items_field,
            items: vec![make_item(0x55)]
        }))
    );

    let no_finish = source.replace("      FINISH_BELOW_BITS: 5\n", "");
    let (_bytes, plain_plan) = authoring_plan(&no_finish);
    let error = decode_plan(&plain_plan, &[0xA5, 0x5F], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);

    let too_large = source.replace("FINISH_BELOW_BITS: 5", "FINISH_BELOW_BITS: 9");
    let bytes = compile_authoring(&too_large);
    let error = PlanStore::default()
        .load(
            "oversized-finish-threshold.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);
}

#[test]
fn c2_match_counts_repeated_message_items_with_cap() {
    let source = r#"syntax = "proto3";
package prm;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prm.MatchList" };
message MatchList {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "at_least_two"
    TEST_EXPR: {
      OP: EQ
      ARG: {
        MATCH: {
          PATH: "items[]"
          TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
          CAP: 2
        }
      }
      ARG: { U: 2 }
    }
  };
  repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { END: true MAX_PHYSICAL: 4 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prm.MatchList").unwrap();
    let item = plan.contract.message("prm.Item").unwrap();
    let list_field = list.fields[0].id;
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x01, 0x01, 0x01], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let decoded = decode_plan(&plan, &[0x01, 0x01], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let error = decode_plan(&plan, &[0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.bit, Some(BitOffset(8)));
    let error = decode_plan(&plan, &[0x01, 0x02], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);

    let mut two = EncodeInput::new();
    two.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(1), make_item(1)]),
    );
    let encoded = encode_plan(&plan, &two, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01]);

    let mut three = EncodeInput::new();
    three.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(1), make_item(1), make_item(1)]),
    );
    let encoded = encode_plan(&plan, &three, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0x01]);

    let mut one = EncodeInput::new();
    one.insert(list_field, Value::repeated(list_field, vec![make_item(1)]));
    let error = encode_plan(&plan, &one, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);

    let bad_path = source.replace("PATH: \"items[]\"", "PATH: \"items[].value\"");
    let bytes = compile_authoring(&bad_path);
    let error = PlanStore::default()
        .load(
            "bad-match-path.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);

    let zero_cap = source.replace("CAP: 2", "CAP: 0");
    let bytes = compile_authoring(&zero_cap);
    let error = PlanStore::default()
        .load(
            "zero-match-cap.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c2_match_traverses_nested_repeated_message_paths() {
    std::thread::Builder::new()
        .stack_size(16 * 1024 * 1024)
        .spawn(|| {
            let source = r#"syntax = "proto3";
        package prn;
        import "core/options.proto";
        option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prn.GroupList" };
        message GroupList {
          option (codec.SEQUENCE) = true;
          option (codec.CHECK) = {
            ID: "three_items"
            TEST_EXPR: {
              OP: EQ
              ARG: {
                MATCH: {
                  PATH: "groups[].items[]"
                  TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
                  CAP: 3
                }
              }
              ARG: { U: 3 }
            }
          };
          repeated Group groups = 1 [
            (codec.FRAME) = { FIXED: 16 UNIT: BITS },
            (codec.SEQUENCE_OF) = { END: true MAX_PHYSICAL: 2 }
          ];
        }
        message Group {
          option (codec.SEQUENCE) = true;
          repeated Item items = 1 [
            (codec.FRAME) = { FIXED: 8 UNIT: BITS },
            (codec.SEQUENCE_OF) = { COUNT: { FIXED: 2 } MAX_PHYSICAL: 2 }
          ];
        }
        message Item {
          option (codec.SEQUENCE) = true;
          uint32 value = 1 [(codec.BITS) = 8];
        }
        "#;
            let (bytes, plan) = authoring_plan(source);
            let list = plan.contract.message("prn.GroupList").unwrap();
            let group = plan.contract.message("prn.Group").unwrap();
            let item = plan.contract.message("prn.Item").unwrap();
            let (groups_field, items_field, item_value) =
                (list.fields[0].id, group.fields[0].id, item.fields[0].id);
            let limits = roomy_call(bytes.len());
            let make_item = |value: u64| {
                let mut fields = FieldMap::default();
                fields.insert(
                    item_value,
                    Presence::Present(Value::UInt { width: 8, value }),
                );
                Value::Message {
                    message_id: item.id,
                    fields,
                }
            };
            let make_group = |items: Vec<Value>| {
                let mut fields = FieldMap::default();
                fields.insert(
                    items_field,
                    Presence::Present(Value::repeated(items_field, items)),
                );
                Value::Message {
                    message_id: group.id,
                    fields,
                }
            };

            let decoded = decode_plan(&plan, &[0x01, 0x01, 0x01, 0x01], limits).unwrap();
            assert_eq!(decoded.end, BitOffset(32));
            let error = decode_plan(&plan, &[0x01, 0x01], limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            assert_eq!(error.bit, Some(BitOffset(16)));

            let mut input = EncodeInput::new();
            input.insert(
                groups_field,
                Value::repeated(
                    groups_field,
                    vec![
                        make_group(vec![make_item(1), make_item(1)]),
                        make_group(vec![make_item(1), make_item(1)]),
                    ],
                ),
            );
            let encoded = encode_plan(&plan, &input, limits).unwrap();
            assert_eq!(encoded.bytes, vec![0x01, 0x01, 0x01, 0x01]);

            let mut short = EncodeInput::new();
            short.insert(
                groups_field,
                Value::repeated(
                    groups_field,
                    vec![make_group(vec![make_item(1), make_item(1)])],
                ),
            );
            let error = encode_plan(&plan, &short, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);

            let bad_path = source.replace("groups[].items[]", "groups[].missing[]");
            let bytes = compile_authoring(&bad_path);
            let error = PlanStore::default()
                .load(
                    "missing-match-child.pb",
                    &bytes,
                    roomy_limits(bytes.len()),
                    DescriptorLimits::default(),
                )
                .unwrap_err();
            assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
        })
        .unwrap()
        .join()
        .unwrap();
}

#[test]
fn c2_match_traverses_singular_intermediate_message_paths() {
    std::thread::Builder::new()
        .stack_size(16 * 1024 * 1024)
        .spawn(|| {
            let source = r#"syntax = "proto3";
package prsing;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prsing.Root" };
message Root {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "two_items"
    TEST_EXPR: {
      OP: EQ
      ARG: {
        MATCH: {
          PATH: "container.items[]"
          TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
          CAP: 2
        }
      }
      ARG: { U: 2 }
    }
  };
  Container container = 1 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
}
message Container {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { FIXED: 2 } MAX_PHYSICAL: 2 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
            let (bytes, plan) = authoring_plan(source);
            let container = plan.contract.message("prsing.Container").unwrap();
            let item = plan.contract.message("prsing.Item").unwrap();
            let items_field = container.fields[0].id;
            let item_value = item.fields[0].id;
            let limits = roomy_call(bytes.len());
            let make_item = |value: u64| {
                let mut fields = FieldMap::default();
                fields.insert(
                    item_value,
                    Presence::Present(Value::UInt { width: 8, value }),
                );
                Value::Message {
                    message_id: item.id,
                    fields,
                }
            };

            let decoded = decode_plan(&plan, &[0x01, 0x01], limits).unwrap();
            assert_eq!(decoded.end, BitOffset(16));
            let Value::Message { fields, .. } = &decoded.value else {
                panic!("message expected");
            };
            assert_eq!(
                fields.get(items_field),
                Some(&Presence::Present(Value::Repeated {
                    field: items_field,
                    items: vec![make_item(1), make_item(1)]
                }))
            );
            let error = decode_plan(&plan, &[0x01, 0x02], limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            assert_eq!(error.bit, Some(BitOffset(16)));

            let mut input = EncodeInput::new();
            input.insert(
                items_field,
                Value::repeated(items_field, vec![make_item(1), make_item(1)]),
            );
            let encoded = encode_plan(&plan, &input, limits).unwrap();
            assert_eq!(encoded.bytes, vec![0x01, 0x01]);

            let mut short = EncodeInput::new();
            short.insert(
                items_field,
                Value::repeated(items_field, vec![make_item(1), make_item(2)]),
            );
            let error = encode_plan(&plan, &short, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);

            let missing = source.replace("container.items[]", "container.missing[]");
            let bytes = compile_authoring(&missing);
            let error = PlanStore::default()
                .load(
                    "missing-singular-match-child.pb",
                    &bytes,
                    roomy_limits(bytes.len()),
                    DescriptorLimits::default(),
                )
                .unwrap_err();
            assert_eq!(error.code, Code::UnsupportedRequiredConstruct);

            let not_repeated = source.replace("container.items[]", "container");
            let bytes = compile_authoring(&not_repeated);
            let error = PlanStore::default()
                .load(
                    "singular-match-end.pb",
                    &bytes,
                    roomy_limits(bytes.len()),
                    DescriptorLimits::default(),
                )
                .unwrap_err();
            assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
        })
        .unwrap()
        .join()
        .unwrap();
}

#[test]
fn c2_match_absent_empty_distinguishes_guarded_absence_from_explicit_empty() {
    let source = r#"syntax = "proto3";
package prma;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prma.MatchAbsent" };
message MatchAbsent {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "zero_if_absent"
    TEST_EXPR: {
      OP: EQ
      ARG: {
        MATCH: {
          PATH: "items[]"
          TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
          CAP: 2
          ABSENT_EMPTY: true
        }
      }
      ARG: { U: 0 }
    }
  };
  uint32 flags = 1 [(codec.BITS) = 8];
  repeated Item items = 3 [
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    },
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 2 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prma.MatchAbsent").unwrap();
    let item = plan.contract.message("prma.Item").unwrap();
    let (flags, list_field) = (list.fields[0].id, list.fields[1].id);
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    let decoded = decode_plan(&plan, &[0x01, 0x00], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let error = decode_plan(&plan, &[0x01, 0x02, 0x01, 0x01], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);

    let mut explicit_empty = EncodeInput::new();
    explicit_empty.insert(flags, Value::uint(8, 1).unwrap());
    explicit_empty.insert(list_field, Value::repeated(list_field, Vec::new()));
    let encoded = encode_plan(&plan, &explicit_empty, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x00]);

    let mut present = EncodeInput::new();
    present.insert(flags, Value::uint(8, 1).unwrap());
    present.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(1), make_item(1)]),
    );
    let error = encode_plan(&plan, &present, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);

    let strict = source.replace("          ABSENT_EMPTY: true\n", "");
    let (_bytes, strict_plan) = authoring_plan(&strict);
    let error = decode_plan(&strict_plan, &[0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
}

#[test]
fn c5_guarded_repeated_message_list_is_absent_or_executed_by_direction_guard() {
    let source = r#"syntax = "proto3";
package prg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prg.GuardedList" };
message GuardedList {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  repeated Item items = 2 [
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    },
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 2 }
  ];
  uint32 tail = 3 [(codec.BITS) = 8];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prg.GuardedList").unwrap();
    let item = plan.contract.message("prg.Item").unwrap();
    let (flags, list_field, tail) = (list.fields[0].id, list.fields[1].id, list.fields[2].id);
    let item_value = item.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x11, 0x22, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::Repeated {
            field: list_field,
            items: vec![make_item(0x11), make_item(0x22)]
        }))
    );
    assert_eq!(
        fields.get(tail),
        Some(&Presence::Present(Value::UInt {
            width: 8,
            value: 0x33
        }))
    );

    let decoded = decode_plan(&plan, &[0x00, 0x33], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(list_field), None);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    input.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x11, 0x22, 0x33]);

    let mut absent = EncodeInput::new();
    absent.insert(flags, Value::uint(8, 0).unwrap());
    absent.insert(tail, Value::uint(8, 0x33).unwrap());
    let encoded = encode_plan(&plan, &absent, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x33]);

    let mut false_with_list = EncodeInput::new();
    false_with_list.insert(flags, Value::uint(8, 0).unwrap());
    false_with_list.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(0x11), make_item(0x22)]),
    );
    false_with_list.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &false_with_list, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    let mut true_without_list = EncodeInput::new();
    true_without_list.insert(flags, Value::uint(8, 1).unwrap());
    true_without_list.insert(tail, Value::uint(8, 0x33).unwrap());
    let error = encode_plan(&plan, &true_without_list, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);
}

fn nas_entry_descriptor(name: &str) -> Vec<u8> {
    let root = repo_root();
    let dir = temp_dir("nas-entry");
    let output = dir.join(format!("{name}.pb"));
    run_protoc(
        &[root.join("examples/NAS")],
        &[format!("entry/{name}.proto")],
        &output,
    );
    let bytes = fs::read(&output).unwrap();
    let _ = fs::remove_dir_all(&dir);
    bytes
}

#[test]
fn nas_library_extracts_versioned_metadata_for_authentication_reject_and_request() {
    for (name, expected_name, expected_code, expected_fields, expected_optionals) in [
        (
            "AuthenticationReject",
            "AUTHENTICATION REJECT",
            88,
            5,
            1usize,
        ),
        (
            "AuthenticationRequest",
            "AUTHENTICATION REQUEST",
            86,
            10,
            3usize,
        ),
    ] {
        let bytes = nas_entry_descriptor(name);
        let descriptor = read_lenient(&bytes).unwrap();
        let contract = SourceContract::build(descriptor).unwrap();
        let root = format!("ca.protocol.nas.v1.{name}");
        let (library, message) = jiesheng_core::nas_library::inspect(&contract, &root).unwrap();
        assert_eq!(library.schema_version, "2.4.0");
        assert_eq!(library.registry_version, 8);
        assert!(library.rules.len() > 500);
        assert!(
            library
                .rules
                .iter()
                .any(|rule| rule.id == "R-AUTHREJ-EAP-MESSAGE"
                    && rule.kind == 1
                    && rule.readiness != 0)
        );
        let option_layout = library
            .rules
            .iter()
            .find(|rule| rule.id == "R-EPCO-PROTOCOL-OPTION-LAYOUT")
            .unwrap()
            .element_layout
            .as_ref()
            .unwrap();
        let length_step = option_layout
            .steps
            .iter()
            .find(|step| step.id == "length")
            .unwrap();
        assert_eq!(length_step.length_width, Some(1));
        assert_eq!(
            length_step.length_derivation_rule_id.as_deref(),
            Some("R-LENGTH-PCO-OPTION-CONTENTS")
        );
        let width = library
            .rules
            .iter()
            .find(|rule| rule.id == "R-EPCO-CONTAINER-LENGTH-WIDTH")
            .unwrap()
            .length_width
            .as_ref()
            .unwrap();
        assert_eq!(width.default_width, Some(1));
        assert!(
            width
                .cases
                .iter()
                .any(|case| case.when_value == Some(0x0023))
        );
        let paging_layout = library
            .rules
            .iter()
            .find(|rule| rule.id == "R-5GMM-PAGING-RESTRICTION-LAYOUT")
            .unwrap()
            .element_layout
            .as_ref()
            .unwrap();
        let conditions = paging_layout
            .steps
            .iter()
            .find(|step| step.id == "masks-block")
            .unwrap();
        assert_eq!(
            conditions.condition_rule_id.as_deref(),
            Some("R-5GMM-PAGING-RESTRICTION-MASK-PRESENCE")
        );
        assert!(
            conditions
                .steps
                .iter()
                .any(|step| step.field.as_deref() == Some("pdu_session_masks"))
        );
        let pco = library
            .rules
            .iter()
            .find(|rule| rule.id == "R-EPCO-CONTAINER-LAYOUT")
            .unwrap();
        let layout = pco.element_layout.as_ref().unwrap();
        assert_eq!(
            layout.element_message.as_deref(),
            Some("ca.protocol.nas.v1.ExtendedProtocolConfigurationOptions")
        );
        assert_eq!(layout.steps.len(), 4);
        let options = layout
            .steps
            .iter()
            .find(|step| step.id == "protocol-options")
            .unwrap();
        assert_eq!(options.kind, 6);
        assert_eq!(
            options.element_layout_rule_id.as_deref(),
            Some("R-EPCO-PROTOCOL-OPTION-LAYOUT")
        );
        assert!(options.terminator_values.contains(&0x23));
        let length = library
            .rules
            .iter()
            .find(|rule| rule.id == "R-LENGTH-PCO-OPTION-CONTENTS")
            .unwrap()
            .length_derivation
            .as_ref()
            .unwrap();
        assert_eq!(
            length.message.as_deref(),
            Some("ca.protocol.nas.v1.ProtocolConfigurationOption")
        );
        assert_eq!(length.field.as_deref(), Some("length"));
        assert_eq!(
            length.length_width_rule_id.as_deref(),
            Some("R-EPCO-PROTOCOL-OPTION-LENGTH-WIDTH")
        );
        let eap_condition = library
            .rules
            .iter()
            .find(|rule| rule.id == "R-AUTHREJ-EAP-MESSAGE")
            .unwrap()
            .condition
            .as_ref()
            .unwrap();
        assert_eq!(eap_condition.bindings.len(), 1);
        assert_eq!(
            eap_condition.bindings[0].message.as_deref(),
            Some("ca.protocol.nas.v1.AuthenticationReject")
        );
        assert_eq!(
            eap_condition.bindings[0].field.as_deref(),
            Some("eap_message")
        );
        assert!(eap_condition.bindings[0].scope.is_some());
        assert!(eap_condition.bindings[0].presence_relation.is_some());
        let ue_id = library
            .rules
            .iter()
            .find(|rule| rule.id == "R-5GMM-RELAYKEY-REQUEST-UE-ID-VARIANT")
            .unwrap()
            .condition
            .as_ref()
            .unwrap();
        assert_eq!(ue_id.bindings.len(), 2);
        assert_eq!(ue_id.bindings[0].field.as_deref(), Some("suci"));
        assert_eq!(ue_id.bindings[1].field.as_deref(), Some("cp_pruk_id"));
        let jiesheng_core::nas_library::NasConditionExpression::Operand(eap_operand) =
            eap_condition.bindings[0].expression.as_ref().unwrap()
        else {
            panic!("EAP condition should be one operand");
        };
        assert_eq!(eap_operand.kind, 1);
        assert_eq!(eap_operand.operator, 1);
        assert_eq!(
            eap_operand.context_key.as_deref(),
            Some("message_conveys_eap_failure")
        );
        let jiesheng_core::nas_library::NasConditionExpression::Operand(suci_operand) =
            ue_id.bindings[0].expression.as_ref().unwrap()
        else {
            panic!("SUCI condition should be one operand");
        };
        assert_eq!(suci_operand.kind, 2);
        assert_eq!(suci_operand.operator, 5);
        assert_eq!(suci_operand.field.as_deref(), Some("ue_id_type"));
        assert_eq!(suci_operand.enum_values, vec!["RELAY_KEY_UE_ID_TYPE_SUCI"]);
        let jiesheng_core::nas_library::NasConditionExpression::Operand(pruk_operand) =
            ue_id.bindings[1].expression.as_ref().unwrap()
        else {
            panic!("CP-PRUK condition should be one operand");
        };
        assert_eq!(pruk_operand.field.as_deref(), Some("ue_id_type"));
        assert_eq!(
            pruk_operand.enum_values,
            vec!["RELAY_KEY_UE_ID_TYPE_CP_PRUK_ID"]
        );
        assert_eq!(message.name, expected_name);
        assert_eq!(message.message_type_code, Some(expected_code));
        assert_eq!(message.extended_protocol_discriminator, 126);
        assert_eq!(message.direction, "network to UE");
        assert_eq!(message.fields.len(), expected_fields);
        assert_eq!(
            message
                .fields
                .iter()
                .filter(|field| field.family.name() == "O")
                .count(),
            expected_optionals
        );
        for field in &message.fields {
            assert!(!field.full_name.is_empty());
            assert!(field.span.end >= field.span.start);
        }
    }
    let bytes = nas_entry_descriptor("AuthenticationReject");
    let descriptor = read_lenient(&bytes).unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let (_, message) =
        jiesheng_core::nas_library::inspect(&contract, "ca.protocol.nas.v1.AuthenticationReject")
            .unwrap();
    let eap = &message.fields[4];
    assert_eq!(eap.family.name(), "O");
    assert_eq!(eap.component.iei, Some(0x78));
    assert_eq!(eap.component.value_max_octets, Some(1500));
    let bytes = nas_entry_descriptor("AuthenticationRequest");
    let descriptor = read_lenient(&bytes).unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let (_, message) =
        jiesheng_core::nas_library::inspect(&contract, "ca.protocol.nas.v1.AuthenticationRequest")
            .unwrap();
    assert_eq!(message.fields[5].component.bit_octet, Some(4));
    assert_eq!(message.fields[5].component.bit_width, Some(4));
    assert_eq!(message.fields[7].component.iei, Some(0x21));
    assert_eq!(message.fields[8].component.iei, Some(0x20));
    assert_eq!(message.fields[9].component.iei, Some(0x78));
    assert_eq!(message.fields[6].family.name(), "M");
    assert!(message.fields[6].component.format.is_some());
    let (_, generic) = authoring_plan(pair_source());
    let error = jiesheng_core::nas_library::inspect(&generic.contract, "p.Pair").unwrap_err();
    assert_eq!(error.reason, "missing_nas_library");
    assert_eq!(error.path, "p.Pair");
}

#[test]
fn nas_real_authentication_reject_loads_and_round_trips_header_and_optional_tlv_e() {
    let bytes = nas_entry_descriptor("AuthenticationReject");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "AuthenticationReject.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.AuthenticationReject")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let code = root.fields[3].id;
    let eap = plan
        .contract
        .message("ca.protocol.nas.v1.EapMessage")
        .unwrap()
        .fields[0]
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let message_type_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.Nas5gmmMessageType")
        .unwrap()
        .id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x7E, 0x00, 0x58], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(epd),
        Some(&Presence::Present(Value::enum_number(epd_enum, 126)))
    );
    assert_eq!(
        fields.get(security),
        Some(&Presence::Present(Value::enum_number(security_enum, 0)))
    );
    assert_eq!(
        fields.get(code),
        Some(&Presence::Present(Value::enum_number(
            message_type_enum,
            88
        )))
    );
    assert!(fields.get(eap).is_none());

    let mut input = EncodeInput::new();
    input.insert(epd, Value::enum_number(epd_enum, 126));
    input.insert(security, Value::enum_number(security_enum, 0));
    input.insert(spare, Value::uint(4, 0).unwrap());
    input.insert(code, Value::enum_number(message_type_enum, 88));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x7E, 0x00, 0x58]);

    let eap_bytes = vec![0xAA, 0xBB, 0xCC, 0xDD];
    let mut with_eap = vec![0x7E, 0x00, 0x58, 0x78, 0x00, 0x04];
    with_eap.extend_from_slice(&eap_bytes);
    let decoded = decode_plan(&plan, &with_eap, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(eap),
        Some(&Presence::Present(Value::Bytes(eap_bytes.clone())))
    );
    input.insert(eap, Value::Bytes(eap_bytes));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, with_eap);
}

#[test]
fn nas_real_authentication_request_loads_and_round_trips_all_ie_forms() {
    let bytes = nas_entry_descriptor("AuthenticationRequest");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "AuthenticationRequest.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.AuthenticationRequest")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let code = root.fields[3].id;
    let ksi = root.fields[4].id;
    let spare2 = root.fields[5].id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let message_type_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.Nas5gmmMessageType")
        .unwrap()
        .id;
    let leaf = |name: &str| plan.contract.message(name).unwrap().fields[0].id;
    let abba_leaf = leaf("ca.protocol.nas.v1.Abba");
    let rand_leaf = leaf("ca.protocol.nas.v1.AuthenticationParameterRand");
    let autn_leaf = leaf("ca.protocol.nas.v1.AuthenticationParameterAutn");
    let eap_leaf = leaf("ca.protocol.nas.v1.EapMessage");
    let limits = roomy_call(bytes.len());
    let minimal = [0x7E, 0x00, 0x56, 0x00, 0x02, 0x00, 0x00];

    let decoded = decode_plan(&plan, &minimal, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(56));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(epd),
        Some(&Presence::Present(Value::enum_number(epd_enum, 126)))
    );
    assert_eq!(
        fields.get(abba_leaf),
        Some(&Presence::Present(Value::Bytes(vec![0, 0])))
    );
    assert!(fields.get(rand_leaf).is_none());
    assert!(fields.get(autn_leaf).is_none());
    assert!(fields.get(eap_leaf).is_none());

    let mut input = EncodeInput::new();
    input.insert(epd, Value::enum_number(epd_enum, 126));
    input.insert(security, Value::enum_number(security_enum, 0));
    input.insert(spare, Value::uint(4, 0).unwrap());
    input.insert(code, Value::enum_number(message_type_enum, 86));
    input.insert(ksi, Value::uint(4, 0).unwrap());
    input.insert(spare2, Value::uint(4, 0).unwrap());
    input.insert(abba_leaf, Value::Bytes(vec![0, 0]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, minimal);

    let mut full = vec![0x7E, 0x00, 0x56, 0x00, 0x02, 0x00, 0x00];
    full.extend_from_slice(&[0x21]);
    full.extend_from_slice(&[0x11; 16]);
    full.extend_from_slice(&[0x20, 0x10]);
    full.extend_from_slice(&[0x22; 16]);
    full.extend_from_slice(&[0x78, 0x00, 0x04, 0xAA, 0xBB, 0xCC, 0xDD]);
    let decoded = decode_plan(&plan, &full, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(rand_leaf),
        Some(&Presence::Present(Value::Bytes(vec![0x11; 16]))),
        "RAND should decode from its TV value"
    );
    assert_eq!(
        fields.get(autn_leaf),
        Some(&Presence::Present(Value::Bytes(vec![0x22; 16])))
    );
    assert_eq!(
        fields.get(eap_leaf),
        Some(&Presence::Present(Value::Bytes(vec![
            0xAA, 0xBB, 0xCC, 0xDD
        ])))
    );
    for (field, value) in [
        (rand_leaf, vec![0x11; 16]),
        (autn_leaf, vec![0x22; 16]),
        (eap_leaf, vec![0xAA, 0xBB, 0xCC, 0xDD]),
    ] {
        input.insert(field, Value::Bytes(value));
    }
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, full);
}

#[test]
fn nas_real_authentication_failure_round_trips_mandatory_scalar_structure() {
    let bytes = nas_entry_descriptor("AuthenticationFailure");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "AuthenticationFailure.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.AuthenticationFailure")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let code = root.fields[3].id;
    let cause = plan
        .contract
        .message("ca.protocol.nas.v1.FiveGmmCause")
        .unwrap()
        .fields[0]
        .id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let message_type_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.Nas5gmmMessageType")
        .unwrap()
        .id;
    let cause_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.FiveGmmCauseValue")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());
    let wire = [0x7E, 0x00, 0x59, 0x03];

    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(cause),
        Some(&Presence::Present(Value::enum_number(cause_enum, 3)))
    );
    let mut input = EncodeInput::new();
    input.insert(epd, Value::enum_number(epd_enum, 126));
    input.insert(security, Value::enum_number(security_enum, 0));
    input.insert(spare, Value::uint(4, 0).unwrap());
    input.insert(code, Value::enum_number(message_type_enum, 89));
    input.insert(cause, Value::enum_number(cause_enum, 3));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
}

#[test]
fn nas_real_dlnas_transport_round_trips_lv_e_payload_and_conditional_tv() {
    let bytes = nas_entry_descriptor("DlNasTransport");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "DlNasTransport.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.DlNasTransport")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let code = root.fields[3].id;
    let payload_type = root.fields[4].id;
    let spare2 = root.fields[5].id;
    let payload = plan
        .contract
        .message("ca.protocol.nas.v1.PayloadContainer")
        .unwrap()
        .fields
        .iter()
        .find(|field| field.name == "payload_content")
        .unwrap()
        .id;
    let session = plan
        .contract
        .message("ca.protocol.nas.v1.PduSessionIdentity2")
        .unwrap()
        .fields[0]
        .id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let message_type_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.Nas5gmmMessageType")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());
    let wire = [0x7E, 0x00, 0x68, 0x00, 0x00, 0x01, 0xAB, 0x12, 0x05];

    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(72));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAB])))
    );
    assert_eq!(
        fields.get(session),
        Some(&Presence::Present(Value::uint(8, 5).unwrap())),
        "the conditional pdu_session_id TV should decode its nested leaf"
    );
    let mut input = EncodeInput::new();
    input.insert(epd, Value::enum_number(epd_enum, 126));
    input.insert(security, Value::enum_number(security_enum, 0));
    input.insert(spare, Value::uint(4, 0).unwrap());
    input.insert(code, Value::enum_number(message_type_enum, 104));
    input.insert(payload_type, Value::uint(4, 0).unwrap());
    input.insert(spare2, Value::uint(4, 0).unwrap());
    input.insert(payload, Value::Bytes(vec![0xAB]));
    input.insert(session, Value::uint(8, 5).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
    let err = decode_plan(
        &plan,
        &[0x7E, 0x00, 0x68, 0x00, 0x00, 0x01, 0xAB, 0x12, 0x10],
        limits,
    )
    .unwrap_err();
    assert_eq!(err.code, Code::InvalidStructuredValue);
}

#[test]
fn nas_real_security_protected_envelope_round_trips_rest_octets() {
    let bytes = nas_entry_descriptor("SecurityProtected5gsNasMessage");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "SecurityProtected5gsNasMessage.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.SecurityProtected5gsNasMessage")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let mac = root.fields[3].id;
    let sequence = root.fields[4].id;
    let payload = root.fields[5].id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());
    let wire = [0x7E, 0x01, 0x11, 0x22, 0x33, 0x44, 0x55, 0xAA, 0xBB];

    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(mac),
        Some(&Presence::Present(Value::Bytes(vec![
            0x11, 0x22, 0x33, 0x44
        ])))
    );
    assert_eq!(
        fields.get(sequence),
        Some(&Presence::Present(Value::uint(8, 0x55).unwrap()))
    );
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA, 0xBB])))
    );
    let mut input = EncodeInput::new();
    input.insert(epd, Value::enum_number(epd_enum, 126));
    input.insert(security, Value::enum_number(security_enum, 1));
    input.insert(spare, Value::uint(4, 0).unwrap());
    input.insert(mac, Value::Bytes(vec![0x11, 0x22, 0x33, 0x44]));
    input.insert(sequence, Value::uint(8, 0x55).unwrap());
    input.insert(payload, Value::Bytes(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);

    let err = decode_plan(&plan, &wire[..8], limits).unwrap_err();
    assert_eq!(
        err.code,
        Code::InvalidLength,
        "opaque payload needs 2 octets"
    );
    let err = decode_plan(
        &plan,
        &[0x7E, 0x00, 0x11, 0x22, 0x33, 0x44, 0x55, 0xAA, 0xBB],
        limits,
    )
    .unwrap_err();
    assert_eq!(
        err.code,
        Code::InvalidStructuredValue,
        "selector rejects plain security header"
    );
}

#[test]
fn nas_real_ulnas_transport_round_trips_nested_snssai_length_forms() {
    let bytes = nas_entry_descriptor("UlNasTransport");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "UlNasTransport.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.UlNasTransport")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let code = root.fields[3].id;
    let payload_type = root.fields[4].id;
    let spare2 = root.fields[5].id;
    let payload = plan
        .contract
        .message("ca.protocol.nas.v1.PayloadContainer")
        .unwrap()
        .fields
        .iter()
        .find(|field| field.name == "payload_content")
        .unwrap()
        .id;
    let snssai = plan.contract.message("ca.protocol.nas.v1.Snssai").unwrap();
    let sst = snssai
        .fields
        .iter()
        .find(|field| field.name == "sst")
        .unwrap()
        .id;
    let sd = snssai
        .fields
        .iter()
        .find(|field| field.name == "sd")
        .unwrap()
        .id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let message_type_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.Nas5gmmMessageType")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());

    for tail in [vec![0x01], vec![0x01, 0x02, 0x03, 0x04]] {
        let mut wire = vec![
            0x7E,
            0x00,
            0x67,
            0x00,
            0x00,
            0x01,
            0xAB,
            0x22,
            tail.len() as u8,
        ];
        wire.extend_from_slice(&tail);
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(
            fields.get(sst),
            Some(&Presence::Present(Value::uint(8, 1).unwrap()))
        );
        if tail.len() == 1 {
            assert!(fields.get(sd).is_none());
        } else {
            assert_eq!(
                fields.get(sd),
                Some(&Presence::Present(Value::uint(24, 0x020304).unwrap()))
            );
        }
        let mut input = EncodeInput::new();
        input.insert(epd, Value::enum_number(epd_enum, 126));
        input.insert(security, Value::enum_number(security_enum, 0));
        input.insert(spare, Value::uint(4, 0).unwrap());
        input.insert(code, Value::enum_number(message_type_enum, 103));
        input.insert(payload_type, Value::uint(4, 0).unwrap());
        input.insert(spare2, Value::uint(4, 0).unwrap());
        input.insert(payload, Value::Bytes(vec![0xAB]));
        input.insert(sst, Value::uint(8, 1).unwrap());
        if tail.len() > 1 {
            input.insert(sd, Value::uint(24, 0x020304).unwrap());
        }
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
    }
}

#[test]
fn nas_real_network_slice_command_bounds_mandatory_snssai_lv() {
    let bytes = nas_entry_descriptor("NetworkSliceSpecificAuthenticationCommand");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "NetworkSliceSpecificAuthenticationCommand.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.NetworkSliceSpecificAuthenticationCommand")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let code = root.fields[3].id;
    let snssai = plan.contract.message("ca.protocol.nas.v1.Snssai").unwrap();
    let sst = snssai
        .fields
        .iter()
        .find(|field| field.name == "sst")
        .unwrap()
        .id;
    let eap = plan
        .contract
        .message("ca.protocol.nas.v1.EapMessage")
        .unwrap()
        .fields[0]
        .id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let message_type_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.Nas5gmmMessageType")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());
    let wire = [
        0x7E, 0x00, 0x50, 0x01, 0x01, 0x00, 0x04, 0xAA, 0xBB, 0xCC, 0xDD,
    ];

    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(sst),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );
    assert_eq!(
        fields.get(eap),
        Some(&Presence::Present(Value::Bytes(vec![
            0xAA, 0xBB, 0xCC, 0xDD
        ])))
    );
    let mut input = EncodeInput::new();
    input.insert(epd, Value::enum_number(epd_enum, 126));
    input.insert(security, Value::enum_number(security_enum, 0));
    input.insert(spare, Value::uint(4, 0).unwrap());
    input.insert(code, Value::enum_number(message_type_enum, 80));
    input.insert(sst, Value::uint(8, 1).unwrap());
    input.insert(eap, Value::Bytes(vec![0xAA, 0xBB, 0xCC, 0xDD]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);

    let err = decode_plan(
        &plan,
        &[0x7E, 0x00, 0x50, 0x05, 0x01, 0x02, 0x03, 0x04, 0x05],
        limits,
    )
    .unwrap_err();
    assert_eq!(
        err.code,
        Code::InvalidLength,
        "mandatory S-NSSAI LV must enforce the declared four-octet maximum"
    );
}

#[test]
fn nas_real_notification_response_round_trips_pdu_session_bool_bitset() {
    let bytes = nas_entry_descriptor("NotificationResponse");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "NotificationResponse.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.NotificationResponse")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let code = root.fields[3].id;
    let status = plan
        .contract
        .message("ca.protocol.nas.v1.PduSessionStatus")
        .unwrap();
    let psi0 = status
        .fields
        .iter()
        .find(|field| field.name == "psi_0")
        .unwrap()
        .id;
    let psi1 = status
        .fields
        .iter()
        .find(|field| field.name == "psi_1")
        .unwrap()
        .id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let message_type_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.Nas5gmmMessageType")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());
    let wire = [0x7E, 0x00, 0x66, 0x50, 0x02, 0x01, 0x00];

    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(psi0),
        Some(&Presence::Present(Value::Bool(true)))
    );
    assert_eq!(
        fields.get(psi1),
        Some(&Presence::Present(Value::Bool(false)))
    );
    let mut input = EncodeInput::new();
    input.insert(epd, Value::enum_number(epd_enum, 126));
    input.insert(security, Value::enum_number(security_enum, 0));
    input.insert(spare, Value::uint(4, 0).unwrap());
    input.insert(code, Value::enum_number(message_type_enum, 102));
    for field in &status.fields {
        let value = match fields.get(field.id) {
            Some(Presence::Present(value)) => value.clone(),
            _ => panic!("every mandatory bitset field should decode"),
        };
        input.insert(field.id, value);
    }
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
}

#[test]
fn nas_remote_ue_report_rejects_counted_variable_repeated_records() {
    let bytes = nas_entry_descriptor("RemoteUeReport");
    let mut store = PlanStore::default();
    let error = store
        .load(
            "RemoteUeReport.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(
        error.path,
        "ca.protocol.nas.v1.RemoteUeReport.remote_ue_context_connected"
    );
}

#[test]
fn nas_real_relay_key_accept_round_trips_fixed_bytes_and_rest_tail() {
    let bytes = nas_entry_descriptor("RelayKeyAccept");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "RelayKeyAccept.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let root = plan
        .contract
        .message("ca.protocol.nas.v1.RelayKeyAccept")
        .unwrap();
    let epd = root.fields[0].id;
    let security = root.fields[1].id;
    let spare = root.fields[2].id;
    let code = root.fields[3].id;
    let prti = plan
        .contract
        .message("ca.protocol.nas.v1.ProSeRelayTransactionIdentity")
        .unwrap()
        .fields[0]
        .id;
    let response = plan
        .contract
        .message("ca.protocol.nas.v1.RelayKeyResponseParameters")
        .unwrap();
    let key = response
        .fields
        .iter()
        .find(|f| f.name == "key_knr_prose")
        .unwrap()
        .id;
    let nonce = response
        .fields
        .iter()
        .find(|f| f.name == "nonce_2")
        .unwrap()
        .id;
    let cp = response
        .fields
        .iter()
        .find(|f| f.name == "cp_pruk_id")
        .unwrap()
        .id;
    let epd_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.ExtendedProtocolDiscriminator")
        .unwrap()
        .id;
    let security_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.SecurityHeaderType")
        .unwrap()
        .id;
    let message_type_enum = plan
        .contract
        .enum_by_name("ca.protocol.nas.v1.Nas5gmmMessageType")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());
    let mut wire = vec![0x7E, 0x00, 0x6A, 0x05, 0x00, 0x31];
    wire.extend(std::iter::repeat_n(0xAA, 32));
    wire.extend(std::iter::repeat_n(0xBB, 16));
    wire.push(0xCC);

    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(key),
        Some(&Presence::Present(Value::Bytes(vec![0xAA; 32])))
    );
    assert_eq!(
        fields.get(nonce),
        Some(&Presence::Present(Value::Bytes(vec![0xBB; 16])))
    );
    assert_eq!(
        fields.get(cp),
        Some(&Presence::Present(Value::Bytes(vec![0xCC])))
    );
    let mut input = EncodeInput::new();
    input.insert(epd, Value::enum_number(epd_enum, 126));
    input.insert(security, Value::enum_number(security_enum, 0));
    input.insert(spare, Value::uint(4, 0).unwrap());
    input.insert(code, Value::enum_number(message_type_enum, 106));
    input.insert(prti, Value::uint(8, 5).unwrap());
    input.insert(key, Value::Bytes(vec![0xAA; 32]));
    input.insert(nonce, Value::Bytes(vec![0xBB; 16]));
    input.insert(cp, Value::Bytes(vec![0xCC]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);

    let mut short = wire[..6].to_vec();
    short[5] = 0x30;
    short.extend(std::iter::repeat_n(0xAA, 32));
    short.extend(std::iter::repeat_n(0xBB, 16));
    let err = decode_plan(&plan, &short, limits).unwrap_err();
    assert_eq!(
        err.code,
        Code::InvalidLength,
        "RelayKeyResponseParameters needs its declared 49-octet minimum"
    );
}

#[test]
fn nas_real_service_request_round_trips_padding_and_optional_paging_masks() {
    let bytes = nas_entry_descriptor("ServiceRequest");
    let mut store = PlanStore::default();
    let plan = store
        .load(
            "ServiceRequest.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap();
    let paging = plan
        .contract
        .message("ca.protocol.nas.v1.PagingRestriction")
        .unwrap();
    let paging_type = paging
        .fields
        .iter()
        .find(|f| f.name == "paging_restriction_type")
        .unwrap()
        .id;
    let masks = plan
        .contract
        .message("ca.protocol.nas.v1.PagingRestrictionPduSessionMasks")
        .unwrap();
    let psi1 = masks.fields.iter().find(|f| f.name == "psi_1").unwrap().id;
    let limits = roomy_call(bytes.len());

    for (tail, expects_masks) in [
        (vec![0x28, 0x01, 0x01], false),
        (vec![0x28, 0x03, 0x03, 0x02, 0x00], true),
    ] {
        let mut wire = vec![
            0x7E, 0x00, 0x4C, 0x00, 0x00, 0x07, 0xF4, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
        ];
        wire.extend_from_slice(&tail);
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        assert!(fields.get(paging_type).is_some());
        if expects_masks {
            assert_eq!(
                fields.get(psi1),
                Some(&Presence::Present(Value::Bool(true)))
            );
        } else {
            assert!(fields.get(psi1).is_none());
        }
        let mut input = EncodeInput::new();
        for (id, presence) in fields.iter() {
            if let Presence::Present(value) = presence {
                input.insert(*id, value.clone());
            }
        }
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
    }
    let mut base = vec![
        0x7E, 0x00, 0x4C, 0x00, 0x00, 0x07, 0xF4, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    ];
    let mut type1_wire = base.clone();
    type1_wire.extend_from_slice(&[0x28, 0x01, 0x01]);
    let type1 = decode_plan(&plan, &type1_wire, limits).unwrap();
    let Value::Message {
        fields: type1_fields,
        ..
    } = &type1.value
    else {
        panic!("message expected");
    };
    let type1_paging = type1_fields.get(paging_type).unwrap().clone();
    let mut type3_wire = base.clone();
    type3_wire.extend_from_slice(&[0x28, 0x03, 0x03, 0x02, 0x00]);
    let type3 = decode_plan(&plan, &type3_wire, limits).unwrap();
    let Value::Message {
        fields: type3_fields,
        ..
    } = &type3.value
    else {
        panic!("message expected");
    };
    let mut bad = EncodeInput::new();
    for (id, presence) in type3_fields.iter() {
        if let Presence::Present(value) = presence {
            bad.insert(*id, value.clone());
        }
    }
    if let Presence::Present(value) = type1_paging {
        bad.insert(paging_type, value);
    }
    let err = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(err.code, Code::InvalidStructuredValue);

    base.extend_from_slice(&[0x28, 0x03, 0x01, 0x02, 0x00]);
    assert!(decode_plan(&plan, &base, limits).is_err());
    let mut missing = vec![
        0x7E, 0x00, 0x4C, 0x00, 0x00, 0x07, 0xF4, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    ];
    missing.extend_from_slice(&[0x28, 0x01, 0x03]);
    assert!(decode_plan(&plan, &missing, limits).is_err());
}

#[test]
fn nas_library_extracts_alternate_iei_and_condition_reference() {
    let bytes = nas_entry_descriptor("PduSessionModificationRequest");
    let descriptor = read_lenient(&bytes).unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let (library, message) = jiesheng_core::nas_library::inspect(
        &contract,
        "ca.protocol.nas.v1.PduSessionModificationRequest",
    )
    .unwrap();
    let field = message
        .fields
        .iter()
        .find(|field| field.full_name.ends_with(".mapped_eps_bearer_contexts"))
        .unwrap();
    assert_eq!(field.component.alternate_iei.len(), 1);
    let alternate = &field.component.alternate_iei[0];
    assert_eq!(alternate.iei, 0x7F);
    assert_eq!(alternate.iei_width_bits, Some(8));
    assert_eq!(
        alternate.condition_rule_id.as_deref(),
        Some("R-MAPPED-EPS-LEGACY-IEI-7F")
    );
    assert!(
        library
            .rules
            .iter()
            .any(|rule| rule.id == "R-MAPPED-EPS-LEGACY-IEI-7F" && rule.kind == 5)
    );
    let rule = library
        .rules
        .iter()
        .find(|rule| rule.id == "R-MAPPED-EPS-LEGACY-IEI-7F")
        .unwrap();
    let rule_alternate = rule.alternate_iei.as_ref().unwrap();
    assert_eq!(rule_alternate.primary_iei, Some(0x75));
    assert_eq!(rule_alternate.alternate_iei, Some(0x7F));
    assert_eq!(rule_alternate.iei_width_bits, Some(8));
    assert_eq!(rule_alternate.message_type_code, Some(0xC9));
    assert_eq!(
        rule_alternate.message_name.as_deref(),
        Some("PDU SESSION MODIFICATION REQUEST")
    );
}

#[test]
fn nas_native_rejected_nssai_round_trips_nibble_length_records() {
    std::thread::Builder::new()
        .stack_size(16 * 1024 * 1024)
        .spawn(|| {
    let source = r#"edition = "2023";
package ca.protocol.nas.v1;
import "core/options.proto";
import public "nas_5gmm.proto";
import public "nas_5gmm_common.proto";
import public "nas_5gsm.proto";
import public "nas_rc1.proto";
import public "nas_5gsm_common.proto";
import public "nas_5gmm_ies.proto";
import public "nas_rules.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ca.protocol.nas.v1.RejectedTestRoot" RESTRICTED: true
};
message RejectedTestRoot {
  option (MESSAGE) = {
    name: "REJECTED TEST ROOT"
    message_type_code: 88
    extended_protocol_discriminator: 126
    direction: "both"
    significance: "dual"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  RejectedNssai rejected_nssai = 5 [(O) = {iei: 0x6D, format: TLV}];
}
"#;
    let (descriptor, plan) = authoring_plan(source);
    let entry = plan
        .contract
        .message("ca.protocol.nas.v1.RejectedNssaiEntry")
        .unwrap();
    let length = entry
        .fields
        .iter()
        .find(|f| f.name == "length_of_rejected_snssai")
        .unwrap()
        .id;
    let sst = entry.fields.iter().find(|f| f.name == "sst").unwrap().id;
    let sd = entry.fields.iter().find(|f| f.name == "sd").unwrap().id;
    let records = plan
        .contract
        .message("ca.protocol.nas.v1.RejectedNssai")
        .unwrap()
        .fields[0]
        .id;
    let limits = roomy_call(descriptor.len());

    for (wire, expected_length) in [
        (vec![0x7E, 0x58, 0x6D, 0x02, 0x10, 0x01], 1u64),
        (
            vec![0x7E, 0x58, 0x6D, 0x05, 0x40, 0x01, 0x02, 0x03, 0x04],
            4u64,
        ),
    ] {
        let mut input = EncodeInput::new();
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        let Some(Presence::Present(Value::Repeated { items, .. })) = fields.get(records) else {
            panic!("expected repeated records");
        };
        assert_eq!(items.len(), 1);
        let Value::Message { fields: item, .. } = &items[0] else {
            panic!("expected message item");
        };
        assert_eq!(
            item.get(length),
            Some(&Presence::Present(Value::uint(4, expected_length).unwrap()))
        );
        assert_eq!(
            item.get(sst),
            Some(&Presence::Present(Value::uint(8, 1).unwrap()))
        );
        if expected_length == 4 {
            assert!(item.get(sd).is_some());
        } else {
            assert!(item.get(sd).is_none());
        }
        for (id, presence) in fields.iter() {
            if let Presence::Present(value) = presence {
                input.insert(*id, value.clone());
            }
        }
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
    }
        })
        .unwrap()
        .join()
        .unwrap();
}

#[test]
fn nas_native_extended_rejected_entry_guards_optional_scalars_by_length() {
    let source = r#"edition = "2023";
package ca.protocol.nas.v1;
import "core/options.proto";
import public "nas_5gmm.proto";
import public "nas_5gmm_common.proto";
import public "nas_5gsm.proto";
import public "nas_5gsm_common.proto";
import public "nas_5gmm_ies.proto";
import public "nas_rc1.proto";
import public "nas_rules.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".ca.protocol.nas.v1.RejectedEntryTestRoot" RESTRICTED: true
};
message RejectedEntryTestRoot {
  option (MESSAGE) = {
    name: "REJECTED ENTRY TEST ROOT"
    message_type_code: 88
    extended_protocol_discriminator: 126
    direction: "both"
    significance: "dual"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  ExtendedRejectedNssaiRejectedSnssai entry = 5 [(O) = {iei: 0x6D, format: TLV value_min_octets: 2 value_max_octets: 255}];
}
"#;
    let (descriptor, plan) = authoring_plan(source);
    let entry = plan
        .contract
        .message("ca.protocol.nas.v1.ExtendedRejectedNssaiRejectedSnssai")
        .unwrap();
    let length = entry
        .fields
        .iter()
        .find(|f| f.name == "length_of_rejected_snssai")
        .unwrap()
        .id;
    let sst = entry.fields.iter().find(|f| f.name == "sst").unwrap().id;
    let sd = entry.fields.iter().find(|f| f.name == "sd").unwrap().id;
    let mapped_sst = entry
        .fields
        .iter()
        .find(|f| f.name == "mapped_hplmn_sst")
        .unwrap()
        .id;
    let mapped_sd = entry
        .fields
        .iter()
        .find(|f| f.name == "mapped_hplmn_sd")
        .unwrap()
        .id;
    let limits = roomy_call(descriptor.len());

    for (value, has_sd, has_mapped_sst, has_mapped_sd) in [
        (vec![0x40, 0x01, 0x02, 0x03, 0x04], true, false, false),
        (vec![0x50, 0x01, 0x02, 0x03, 0x04, 0x05], true, true, false),
        (
            vec![0x80, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08],
            true,
            true,
            true,
        ),
    ] {
        let mut wire = vec![0x7E, 0x58, 0x6D, value.len() as u8];
        wire.extend_from_slice(&value);
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        let Value::Message { fields, .. } = &decoded.value else {
            panic!("message expected");
        };
        let expected_length = u64::from(value[0] >> 4);
        assert_eq!(
            fields.get(length),
            Some(&Presence::Present(Value::uint(4, expected_length).unwrap()))
        );
        assert_eq!(
            fields.get(sst),
            Some(&Presence::Present(Value::uint(8, 1).unwrap()))
        );
        assert_eq!(fields.get(sd).is_some(), has_sd);
        assert_eq!(fields.get(mapped_sst).is_some(), has_mapped_sst);
        assert_eq!(fields.get(mapped_sd).is_some(), has_mapped_sd);
        let mut input = EncodeInput::new();
        for (id, presence) in fields.iter() {
            if let Presence::Present(value) = presence {
                input.insert(*id, value.clone());
            }
        }
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
    }
}

#[derive(Clone, Copy, Default)]
struct DelegateMode {
    short: bool,
    wrong_type: bool,
    unverifiable: bool,
    child_error: bool,
}

struct ScriptedDelegateHost {
    message: MessageId,
    field: FieldId,
    mode: DelegateMode,
    calls: usize,
}

impl DelegateHost for ScriptedDelegateHost {
    fn invoke(
        &mut self,
        _binding: &DelegateBinding,
        request: DelegateRequest<'_>,
    ) -> DelegateReply {
        self.calls += 1;
        let usage = if self.mode.unverifiable {
            DelegateUsage::Unverifiable
        } else {
            DelegateUsage::Verified {
                steps: 2,
                allocated_bytes: 0,
                peak_bytes: 0,
            }
        };
        match request {
            DelegateRequest::Decode { input } => {
                let mut fields = FieldMap::default();
                let first = input.first().copied().unwrap_or(0);
                let second = input.get(1).copied().unwrap_or(0);
                let value = if self.mode.wrong_type {
                    Value::uint(16, 2).unwrap()
                } else {
                    fields.insert(
                        self.field,
                        Presence::Present(
                            Value::uint(16, u64::from(u16::from_be_bytes([first, second])))
                                .unwrap(),
                        ),
                    );
                    Value::Message {
                        message_id: self.message,
                        fields,
                    }
                };
                let consumed_octets = if self.mode.short {
                    1
                } else {
                    input.len() as u64
                };
                let outcome = if self.mode.child_error {
                    DelegateOutcome::Error { child_error: 7 }
                } else {
                    DelegateOutcome::Decoded {
                        value,
                        consumed_octets,
                    }
                };
                DelegateReply { outcome, usage }
            }
            DelegateRequest::Encode { value } => {
                let inner = match value {
                    Value::Message { fields, .. } => match fields.get(self.field) {
                        Some(Presence::Present(Value::UInt { value, .. })) => *value,
                        _ => 0,
                    },
                    _ => 0,
                };
                let mut bytes = vec![(inner >> 8) as u8, inner as u8];
                if self.mode.short {
                    bytes.truncate(1);
                }
                let outcome = if self.mode.child_error {
                    DelegateOutcome::Error { child_error: 7 }
                } else {
                    DelegateOutcome::Encoded { bytes }
                };
                DelegateReply { outcome, usage }
            }
        }
    }
}

fn delegate_source() -> &'static str {
    r#"syntax = "proto3";
package pdel;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdel.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Inner payload = 1 [(codec.FRAME) = { FIXED: 2 }, (codec.DELEGATE) = "rev7"];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#
}

fn delegate_fixture() -> (Vec<u8>, MessageId, MessageId, FieldId, FieldId) {
    let bytes = compile_authoring(delegate_source());
    let descriptor = read_descriptor(
        "schema.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdel.Outer").unwrap();
    let inner = contract.message("pdel.Inner").unwrap();
    (
        bytes,
        outer.id,
        inner.id,
        outer.fields[0].id,
        inner.fields[0].id,
    )
}

fn delegate_binding(message: MessageId) -> DelegateBinding {
    DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Message(message),
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    }
}

fn delegate_bindings(binding: DelegateBinding) -> DelegateBindings {
    let mut bindings = DelegateBindings::default();
    bindings.insert(binding);
    bindings
}

#[test]
fn c10_delegate_binding_round_trip_and_checked_plan() {
    let (bytes, _outer, inner, outer_field, inner_field) = delegate_fixture();
    let binding = delegate_binding(inner);
    let bindings = delegate_bindings(binding.clone());
    let mut store = PlanStore::default();
    let plan = store
        .load_with_delegates(
            "delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    assert_eq!(plan.delegates.len(), 1);
    assert!(plan.nodes.iter().any(|node| matches!(
        node,
        PlanNode::Delegate {
            delegate,
            input_bits: 16,
            ..
        } if delegate == "rev7"
    )));

    let mut child_fields = FieldMap::default();
    child_fields.insert(
        inner_field,
        Presence::Present(Value::uint(16, 0x0002).unwrap()),
    );
    let child_value = Value::Message {
        message_id: inner,
        fields: child_fields,
    };
    let mut host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan_with_delegate(&plan, &[0x00, 0x02], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(outer_field),
        Some(&Presence::Present(child_value.clone()))
    );
    assert_eq!(host.calls, 1);

    let mut input = EncodeInput::new();
    input.insert(outer_field, child_value);
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x02]);
    assert_eq!(host.calls, 2);
}

#[test]
fn c10_delegate_settlement_admission_and_failure_vectors() {
    let (bytes, _outer, inner, outer_field, inner_field) = delegate_fixture();
    let binding = delegate_binding(inner);
    let bindings = delegate_bindings(binding);
    let mut store = PlanStore::default();
    let plan = store
        .load_with_delegates(
            "delegate-settlement.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let delegate_node = plan
        .nodes
        .iter()
        .position(|node| matches!(node, PlanNode::Delegate { .. }))
        .unwrap();
    let root_plan = ProfilePlan {
        generation: plan.generation,
        identity: plan.identity.clone(),
        restricted: plan.restricted,
        contract: plan.contract.clone(),
        nodes: plan.nodes.clone(),
        entry: plan.entry.clone(),
        root: NodeId(delegate_node as u32),
        delegates: plan.delegates.clone(),
    };
    let mut host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode {
            short: true,
            ..DelegateMode::default()
        },
        calls: 0,
    };
    let limits = roomy_call(bytes.len());
    let error =
        decode_plan_with_delegate(&root_plan, &[0x00, 0x02], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
    assert_eq!(host.calls, 1);

    let mut denied_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let mut denied_limits = roomy_call(bytes.len());
    denied_limits.set(Dimension::EvaluationSteps, 7);
    let error =
        decode_plan_with_delegate(&root_plan, &[0x00, 0x02], denied_limits, &mut denied_host)
            .unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
    assert_eq!(denied_host.calls, 0);

    let mut admitted_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode {
            short: true,
            ..DelegateMode::default()
        },
        calls: 0,
    };
    let mut admitted_limits = roomy_call(bytes.len());
    admitted_limits.set(Dimension::EvaluationSteps, 8);
    let error = decode_plan_with_delegate(
        &root_plan,
        &[0x00, 0x02],
        admitted_limits,
        &mut admitted_host,
    )
    .unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
    assert_eq!(admitted_host.calls, 1);

    let mut unverifiable_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode {
            unverifiable: true,
            ..DelegateMode::default()
        },
        calls: 0,
    };
    let error =
        decode_plan_with_delegate(&root_plan, &[0x00, 0x02], limits, &mut unverifiable_host)
            .unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);

    let mut child_error_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode {
            child_error: true,
            ..DelegateMode::default()
        },
        calls: 0,
    };
    let error = decode_plan_with_delegate(&root_plan, &[0x00, 0x02], limits, &mut child_error_host)
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);

    let mut wrong_type_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode {
            wrong_type: true,
            ..DelegateMode::default()
        },
        calls: 0,
    };
    let error = decode_plan_with_delegate(&root_plan, &[0x00, 0x02], limits, &mut wrong_type_host)
        .unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);

    let mut child_fields = FieldMap::default();
    child_fields.insert(
        inner_field,
        Presence::Present(Value::uint(16, 0x0002).unwrap()),
    );
    let child_value = Value::Message {
        message_id: inner,
        fields: child_fields,
    };
    let mut input = EncodeInput::new();
    input.insert(outer_field, child_value);
    let mut encode_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut encode_host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x02]);

    let mut encode_short_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode {
            short: true,
            ..DelegateMode::default()
        },
        calls: 0,
    };
    let error =
        encode_plan_with_delegate(&plan, &input, limits, &mut encode_short_host).unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
    assert_eq!(encode_short_host.calls, 1);

    let mut encode_denied_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let mut encode_denied_limits = roomy_call(bytes.len());
    encode_denied_limits.set(Dimension::EvaluationSteps, 7);
    let error =
        encode_plan_with_delegate(&plan, &input, encode_denied_limits, &mut encode_denied_host)
            .unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 4);
    assert_eq!(encode_denied_host.calls, 0);

    let mut encode_admitted_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode {
            short: true,
            ..DelegateMode::default()
        },
        calls: 0,
    };
    let mut encode_admitted_limits = roomy_call(bytes.len());
    encode_admitted_limits.set(Dimension::EvaluationSteps, 8);
    let error = encode_plan_with_delegate(
        &plan,
        &input,
        encode_admitted_limits,
        &mut encode_admitted_host,
    )
    .unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 7);
    assert_eq!(encode_admitted_host.calls, 1);

    let mut encode_unverifiable_host = ScriptedDelegateHost {
        message: inner,
        field: inner_field,
        mode: DelegateMode {
            unverifiable: true,
            ..DelegateMode::default()
        },
        calls: 0,
    };
    let error = encode_plan_with_delegate(&plan, &input, limits, &mut encode_unverifiable_host)
        .unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 8);
}

#[test]
fn c10_delegate_binding_rejections_are_explicit() {
    let (bytes, outer, inner, _outer_field, _inner_field) = delegate_fixture();
    let binding = delegate_binding(inner);
    let mut store = PlanStore::default();
    let error = store
        .load(
            "delegate-missing.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnresolvedReference);

    let mut version = binding.clone();
    version.version.clear();
    let error = store
        .load_with_delegates(
            "delegate-version.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(version),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::InvalidSource);

    let mut wrong_type = binding.clone();
    wrong_type.value_type = DelegateValueType::Message(outer);
    let error = store
        .load_with_delegates(
            "delegate-type.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(wrong_type),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);

    let mut wrong_extent = binding.clone();
    wrong_extent.input_bits = 8;
    let error = store
        .load_with_delegates(
            "delegate-extent.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(wrong_extent),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);

    let mut observable = binding.clone();
    observable.transaction = DelegateTransaction::Observable;
    let error = store
        .load_with_delegates(
            "delegate-observable.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(observable),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);

    let mut borrowed = binding.clone();
    borrowed.retention = DelegateRetention::Borrowed;
    let error = store
        .load_with_delegates(
            "delegate-borrowed.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(borrowed),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);

    let mut unbounded = binding;
    unbounded.limits = DelegateLimits::new().with(Dimension::EvaluationSteps, u64::MAX);
    let error = store
        .load_with_delegates(
            "delegate-unbounded.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(unbounded),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c11_peek_dispatch_decodes_selects_entry_and_checks_forward_on_encode() {
    let source = r#"syntax = "proto3";
package pddyn;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { PEEK: { OFFSET: 0 WIDTH: 8 } } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pddyn.A" }
    ROW: { ID: "b" KEY: 2 ENTRY: ".pddyn.B" }
    ROW: { ID: "cut" KEY: 3 ACTION: UNSUPPORTED }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
message B {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    assert!(matches!(
        &plan.nodes[plan.root.0 as usize],
        PlanNode::EntryDispatch(_)
    ));
    let a = plan.contract.message("pddyn.A").unwrap();
    let b = plan.contract.message("pddyn.B").unwrap();
    let (a_kind, a_value) = (a.fields[0].id, a.fields[1].id);
    let (b_kind, b_value) = (b.fields[0].id, b.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0xAA], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, a.id);
    assert_eq!(
        fields.get(a_kind),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    let decoded = decode_plan(&plan, &[0x02, 0xBB], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, b.id);
    assert_eq!(
        fields.get(b_kind),
        Some(&Presence::Present(Value::uint(8, 2).unwrap()))
    );
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::uint(8, 0xBB).unwrap()))
    );

    let error = decode_plan(&plan, &[0x03, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::Unsupported);
    let error = decode_plan(&plan, &[0x04, 0x00], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    let error = decode_plan(&plan, &[], limits).unwrap_err();
    assert_eq!(error.code, Code::TruncatedInput);

    let mut input = EncodeInput::new();
    input.insert(a_kind, Value::uint(8, 1).unwrap());
    input.insert(a_value, Value::uint(8, 0xAA).unwrap());
    input.set_entry(a.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA]);

    let mut input = EncodeInput::new();
    input.insert(b_kind, Value::uint(8, 2).unwrap());
    input.insert(b_value, Value::uint(8, 0xBB).unwrap());
    input.set_entry(b.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xBB]);

    let mut missing = EncodeInput::new();
    missing.insert(a_kind, Value::uint(8, 1).unwrap());
    missing.insert(a_value, Value::uint(8, 0xAA).unwrap());
    let error = encode_plan(&plan, &missing, limits).unwrap_err();
    assert_eq!(error.code, Code::MissingRequiredField);

    let mut mismatch = EncodeInput::new();
    mismatch.insert(a_kind, Value::uint(8, 2).unwrap());
    mismatch.insert(a_value, Value::uint(8, 0xAA).unwrap());
    mismatch.set_entry(a.id);
    let error = encode_plan(&plan, &mismatch, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    let mut unknown = EncodeInput::new();
    unknown.insert(a_kind, Value::uint(8, 1).unwrap());
    unknown.insert(a_value, Value::uint(8, 0xAA).unwrap());
    unknown.set_entry(MessageId(0));
    let error = encode_plan(&plan, &unknown, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
}

#[test]
fn c8_scoped_duplicate_instances_isolate_lists_through_single_wrapper() {
    std::thread::Builder::new()
        .stack_size(16 * 1024 * 1024)
        .spawn(|| {
            let source = r#"syntax = "proto3";
package pc8l;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pc8l.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Wrapper wrapper = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message Wrapper {
  option (codec.SEQUENCE) = true;
  Item first = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  Item second = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message Item {
  option (codec.SEQUENCE) = true;
  repeated uint32 values = 1 [
    (codec.BITS) = 8,
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }
  ];
}
"#;
            let (bytes, plan) = authoring_plan(source);
            let wrapper = plan.contract.message("pc8l.Wrapper").unwrap();
            let item = plan.contract.message("pc8l.Item").unwrap();
            let (first, second) = (wrapper.fields[0].id, wrapper.fields[1].id);
            let values = item.fields[0].id;
            let limits = roomy_call(bytes.len());
            let repeated = |items: Vec<Value>| {
                Presence::Present(Value::Repeated {
                    field: values,
                    items,
                })
            };

            let wire = [0x07, 0x02, 0x01, 0x11, 0x03, 0x02, 0x22, 0x33];
            let decoded = decode_plan(&plan, &wire, limits).unwrap();
            assert_eq!(decoded.end, BitOffset(64));
            let Value::Message { fields, .. } = &decoded.value else {
                panic!("message expected");
            };
            let Some(Presence::Present(Value::Message {
                fields: first_fields,
                ..
            })) = fields.get(first)
            else {
                panic!("first scoped instance expected");
            };
            let Some(Presence::Present(Value::Message {
                fields: second_fields,
                ..
            })) = fields.get(second)
            else {
                panic!("second scoped instance expected");
            };
            assert_eq!(
                first_fields.get(values),
                Some(&repeated(vec![Value::uint(8, 0x11).unwrap()]))
            );
            assert_eq!(
                second_fields.get(values),
                Some(&repeated(vec![
                    Value::uint(8, 0x22).unwrap(),
                    Value::uint(8, 0x33).unwrap()
                ]))
            );

            let mut first_fields = FieldMap::default();
            first_fields.insert(values, repeated(vec![Value::uint(8, 0x11).unwrap()]));
            let mut second_fields = FieldMap::default();
            second_fields.insert(
                values,
                repeated(vec![
                    Value::uint(8, 0x22).unwrap(),
                    Value::uint(8, 0x33).unwrap(),
                ]),
            );
            let mut input = EncodeInput::new();
            input.insert(
                first,
                Value::Message {
                    message_id: item.id,
                    fields: first_fields,
                },
            );
            input.insert(
                second,
                Value::Message {
                    message_id: item.id,
                    fields: second_fields,
                },
            );
            let encoded = encode_plan(&plan, &input, limits).unwrap();
            assert_eq!(encoded.bytes, wire);

            let empty_wire = [0x06, 0x01, 0x00, 0x03, 0x02, 0x22, 0x33];
            let decoded = decode_plan(&plan, &empty_wire, limits).unwrap();
            let Value::Message { fields, .. } = &decoded.value else {
                panic!("message expected");
            };
            let Some(Presence::Present(Value::Message {
                fields: first_fields,
                ..
            })) = fields.get(first)
            else {
                panic!("first scoped instance expected");
            };
            assert_eq!(first_fields.get(values), Some(&repeated(Vec::new())));
        })
        .unwrap()
        .join()
        .unwrap();
}

#[test]
fn c2_match_saturation_keeps_visiting_validating_and_charging() {
    let source = r#"syntax = "proto3";
package prsc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prsc.MatchSaturation" };
message MatchSaturation {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "at_least_two"
    TEST_EXPR: {
      OP: EQ
      ARG: {
        MATCH: {
          PATH: "items[]"
          TEST: {
            OP: AND
            ARG: { OP: LT ARG: { REF: "value" } ARG: { U: 3 } }
            ARG: {
              OP: EQ
              ARG: {
                OP: DIV_EXACT
                ARG: { REF: "value" }
                ARG: { OP: SUB ARG: { U: 2 } ARG: { REF: "value" } }
              }
              ARG: { U: 1 }
            }
          }
          CAP: 2
        }
      }
      ARG: { U: 2 }
    }
  };
  repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { END: true MAX_PHYSICAL: 4 }
  ];
}

message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let list = plan.contract.message("prsc.MatchSaturation").unwrap();
    let item = plan.contract.message("prsc.Item").unwrap();
    let (list_field, item_value) = (list.fields[0].id, item.fields[0].id);
    let limits = roomy_call(bytes.len());
    let make_item = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            item_value,
            Presence::Present(Value::UInt { width: 8, value }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    // Once CAP is reached the later item is still visited: its test divides by
    // zero, so the first error is the later arithmetic failure, not success.
    let error = decode_plan(&plan, &[0x01, 0x01, 0x02], limits).unwrap_err();
    assert_eq!(error.code, Code::ArithmeticOverflow);
    let mut bad = EncodeInput::new();
    bad.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(1), make_item(1), make_item(2)]),
    );
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::ArithmeticOverflow);

    // A fully matching third item still incurs its visit and test evaluation.
    let two = decode_plan(&plan, &[0x01, 0x01], limits).unwrap();
    let three = decode_plan(&plan, &[0x01, 0x01, 0x01], limits).unwrap();
    let two_steps = two.budget.usage().get(Dimension::EvaluationSteps);
    let three_steps = three.budget.usage().get(Dimension::EvaluationSteps);
    assert!(three_steps > two_steps);
    let mut exact = limits;
    exact.set(Dimension::EvaluationSteps, three_steps);
    assert!(decode_plan(&plan, &[0x01, 0x01, 0x01], exact).is_ok());
    let mut short = limits;
    short.set(Dimension::EvaluationSteps, three_steps - 1);
    let error = decode_plan(&plan, &[0x01, 0x01, 0x01], short).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));

    // Encoding the same post-cap list charges the same later evaluation.
    let mut all_match = EncodeInput::new();
    all_match.insert(
        list_field,
        Value::repeated(list_field, vec![make_item(1), make_item(1), make_item(1)]),
    );
    let encoded = encode_plan(&plan, &all_match, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0x01]);
    let mut encode_exact = limits;
    encode_exact.set(
        Dimension::EvaluationSteps,
        encoded.budget.usage().get(Dimension::EvaluationSteps),
    );
    assert_eq!(
        encode_plan(&plan, &all_match, encode_exact).unwrap().bytes,
        vec![0x01, 0x01, 0x01]
    );
    encode_exact.set(
        Dimension::EvaluationSteps,
        encoded.budget.usage().get(Dimension::EvaluationSteps) - 1,
    );
    let error = encode_plan(&plan, &all_match, encode_exact).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
}

#[test]
fn c8_scoped_duplicate_instances_isolate_match_and_absent_empty() {
    std::thread::Builder::new()
        .stack_size(16 * 1024 * 1024)
        .spawn(|| {
            let source = r#"syntax = "proto3";
package pc8m;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pc8m.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  Wrapper wrapper = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message Wrapper {
  option (codec.SEQUENCE) = true;
  Item first = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  Item second = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message Item {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "zero_matches"
    TEST_EXPR: {
      OP: EQ
      ARG: {
        MATCH: {
          PATH: "entries[]"
          TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
          CAP: 2
          ABSENT_EMPTY: true
        }
      }
      ARG: { U: 0 }
    }
  };
  uint32 flag = 1 [(codec.BITS) = 8];
  repeated Entry entries = 2 [
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flag" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flag" } ARG: { U: 1 } }
    },
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }
  ];
}
message Entry {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
            let (bytes, plan) = authoring_plan(source);
            let wrapper = plan.contract.message("pc8m.Wrapper").unwrap();
            let item = plan.contract.message("pc8m.Item").unwrap();
            let entry = plan.contract.message("pc8m.Entry").unwrap();
            let (first, second) = (wrapper.fields[0].id, wrapper.fields[1].id);
            let (flag, entries) = (item.fields[0].id, item.fields[1].id);
            let entry_value = entry.fields[0].id;
            let limits = roomy_call(bytes.len());
            let make_entry = |value: u64| {
                let mut fields = FieldMap::default();
                fields.insert(
                    entry_value,
                    Presence::Present(Value::UInt { width: 8, value }),
                );
                Value::Message {
                    message_id: entry.id,
                    fields,
                }
            };
            let make_item = |flag_value: u64, values: Option<Vec<u64>>| {
                let mut fields = FieldMap::default();
                fields.insert(
                    flag,
                    Presence::Present(Value::UInt {
                        width: 8,
                        value: flag_value,
                    }),
                );
                if let Some(values) = values {
                    fields.insert(
                        entries,
                        Presence::Present(Value::repeated(
                            entries,
                            values.into_iter().map(make_entry).collect(),
                        )),
                    );
                }
                Value::Message {
                    message_id: item.id,
                    fields,
                }
            };

            // The first instance has an explicit empty list; the second has flag0 and
            // no list at all. ABSENT_EMPTY makes both project to a zero match count.
            let wire = [0x05, 0x02, 0x01, 0x00, 0x01, 0x00];
            let decoded = decode_plan(&plan, &wire, limits).unwrap();
            assert_eq!(decoded.end, BitOffset(48));
            let Value::Message { fields, .. } = &decoded.value else {
                panic!("message expected");
            };
            let Some(Presence::Present(Value::Message {
                fields: first_fields,
                ..
            })) = fields.get(first)
            else {
                panic!("first scoped instance expected");
            };
            let Some(Presence::Present(Value::Message {
                fields: second_fields,
                ..
            })) = fields.get(second)
            else {
                panic!("second scoped instance expected");
            };
            assert_eq!(
                first_fields.get(entries),
                Some(&Presence::Present(Value::repeated(entries, Vec::new())))
            );
            assert_eq!(second_fields.get(entries), None);

            let mut input = EncodeInput::new();
            input.insert(first, make_item(1, Some(Vec::new())));
            input.insert(second, make_item(0, None));
            let encoded = encode_plan(&plan, &input, limits).unwrap();
            assert_eq!(encoded.bytes, wire);

            // Without ABSENT_EMPTY the absent second list is a missing dependency,
            // even though the sibling has an explicit empty list.
            let without_absent = source.replace("          ABSENT_EMPTY: true\n", "");
            assert_ne!(without_absent, source);
            let (plain_bytes, plain_plan) = authoring_plan(&without_absent);
            let plain_wrapper = plain_plan.contract.message("pc8m.Wrapper").unwrap();
            let plain_item = plain_plan.contract.message("pc8m.Item").unwrap();
            let plain_entry = plain_plan.contract.message("pc8m.Entry").unwrap();
            let (plain_first, plain_second) =
                (plain_wrapper.fields[0].id, plain_wrapper.fields[1].id);
            let (plain_flag, plain_entries) = (plain_item.fields[0].id, plain_item.fields[1].id);
            let plain_entry_value = plain_entry.fields[0].id;
            let plain_limits = roomy_call(plain_bytes.len());
            let make_plain_entry = |value: u64| {
                let mut fields = FieldMap::default();
                fields.insert(
                    plain_entry_value,
                    Presence::Present(Value::UInt { width: 8, value }),
                );
                Value::Message {
                    message_id: plain_entry.id,
                    fields,
                }
            };
            let make_plain_item = |flag_value: u64, values: Option<Vec<u64>>| {
                let mut fields = FieldMap::default();
                fields.insert(
                    plain_flag,
                    Presence::Present(Value::UInt {
                        width: 8,
                        value: flag_value,
                    }),
                );
                if let Some(values) = values {
                    fields.insert(
                        plain_entries,
                        Presence::Present(Value::repeated(
                            plain_entries,
                            values.into_iter().map(make_plain_entry).collect(),
                        )),
                    );
                }
                Value::Message {
                    message_id: plain_item.id,
                    fields,
                }
            };
            let error = decode_plan(&plain_plan, &wire, plain_limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            let mut plain_input = EncodeInput::new();
            plain_input.insert(plain_first, make_plain_item(1, Some(Vec::new())));
            plain_input.insert(plain_second, make_plain_item(0, None));
            let error = encode_plan(&plain_plan, &plain_input, plain_limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);

            // Each scoped instance runs its own CHECK. A match in the first or second
            // instance must fail even when the sibling has no matching entries.
            let first_match = [0x08, 0x03, 0x01, 0x01, 0x01, 0x03, 0x01, 0x01, 0x02];
            let error = decode_plan(&plan, &first_match, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            let mut first_input = EncodeInput::new();
            first_input.insert(first, make_item(1, Some(vec![1])));
            first_input.insert(second, make_item(1, Some(vec![2])));
            let error = encode_plan(&plan, &first_input, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);

            let second_match = [0x08, 0x03, 0x01, 0x01, 0x02, 0x03, 0x01, 0x01, 0x01];
            let error = decode_plan(&plan, &second_match, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            let mut second_input = EncodeInput::new();
            second_input.insert(first, make_item(1, Some(vec![2])));
            second_input.insert(second, make_item(1, Some(vec![1])));
            let error = encode_plan(&plan, &second_input, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);

            let clean = [0x08, 0x03, 0x01, 0x01, 0x02, 0x03, 0x01, 0x01, 0x03];
            let decoded = decode_plan(&plan, &clean, limits).unwrap();
            assert_eq!(decoded.end, BitOffset(72));
            let mut clean_input = EncodeInput::new();
            clean_input.insert(first, make_item(1, Some(vec![2])));
            clean_input.insert(second, make_item(1, Some(vec![3])));
            let encoded = encode_plan(&plan, &clean_input, limits).unwrap();
            assert_eq!(encoded.bytes, clean);
        })
        .unwrap()
        .join()
        .unwrap();
}

#[test]
fn c10_guarded_delegate_skips_when_false_and_round_trips() {
    let source = r#"syntax = "proto3";
package pdelg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelg.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  Inner payload = 2 [
    (codec.FRAME) = { FIXED: 2 },
    (codec.DELEGATE) = "rev7",
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "guarded-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelg.Outer").unwrap();
    let inner = contract.message("pdelg.Inner").unwrap();
    let (flags, payload) = (outer.fields[0].id, outer.fields[1].id);
    let inner_value = inner.fields[0].id;
    let binding = delegate_binding(inner.id);
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "guarded-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = ScriptedDelegateHost {
        message: inner.id,
        field: inner_value,
        mode: DelegateMode::default(),
        calls: 0,
    };

    let decoded = decode_plan_with_delegate(&plan, &[0x00], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(host.calls, 0);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(payload), None);

    let decoded = decode_plan_with_delegate(&plan, &[0x01, 0x00, 0x02], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    let Some(Presence::Present(Value::Message {
        fields: inner_fields,
        ..
    })) = fields.get(payload)
    else {
        panic!("guarded delegate payload expected");
    };
    assert_eq!(
        inner_fields.get(inner_value),
        Some(&Presence::Present(Value::uint(16, 2).unwrap()))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(host.calls, 0);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    let mut inner_fields = FieldMap::default();
    inner_fields.insert(inner_value, Presence::Present(Value::uint(16, 2).unwrap()));
    input.insert(
        payload,
        Value::Message {
            message_id: inner.id,
            fields: inner_fields,
        },
    );
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x00, 0x02]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_repeated_fixed_message_delegates_call_once_per_item() {
    let source = r#"syntax = "proto3";
package pdelr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelr.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  repeated Inner payloads = 1 [
    (codec.FRAME) = { FIXED: 2 },
    (codec.DELEGATE) = "rev7",
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }
  ];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "repeated-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelr.Outer").unwrap();
    let inner = contract.message("pdelr.Inner").unwrap();
    let (list_field, inner_value) = (outer.fields[0].id, inner.fields[0].id);
    let binding = delegate_binding(inner.id);
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "repeated-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = ScriptedDelegateHost {
        message: inner.id,
        field: inner_value,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let make_inner = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            inner_value,
            Presence::Present(Value::uint(16, value).unwrap()),
        );
        Value::Message {
            message_id: inner.id,
            fields,
        }
    };

    let wire = [0x02, 0x00, 0x02, 0x00, 0x03];
    let decoded = decode_plan_with_delegate(&plan, &wire, limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    assert_eq!(host.calls, 2);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::repeated(
            list_field,
            vec![make_inner(2), make_inner(3)]
        )))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(
        list_field,
        Value::repeated(list_field, vec![make_inner(2), make_inner(3)]),
    );
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, wire);
    assert_eq!(host.calls, 2);

    host.calls = 0;
    let error = decode_plan_with_delegate(&plan, &[0x05], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::InvalidCount);
    assert_eq!(host.calls, 0);
    let error = decode_plan_with_delegate(&plan, &[0x01, 0x00], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(host.calls, 0);
}

#[test]
fn c10_table_fixed_message_delegate_arm_calls_once_and_checks_row_frame() {
    let source = r#"syntax = "proto3";
package pdelc;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pdelc.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "delegated" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    Inner delegated = 2 [
      (codec.FRAME) = { FIXED: 2 },
      (codec.DELEGATE) = "rev7"
    ];
  }
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "table-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelc.Outer").unwrap();
    let inner = contract.message("pdelc.Inner").unwrap();
    let (arm_field, inner_value) = (outer.fields[0].id, inner.fields[0].id);
    let binding = delegate_binding(inner.id);
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "table-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = ScriptedDelegateHost {
        message: inner.id,
        field: inner_value,
        mode: DelegateMode::default(),
        calls: 0,
    };

    let wire = [0x01, 0x02, 0x00, 0x02];
    let decoded = decode_plan_with_delegate(&plan, &wire, limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    let mut inner_fields = FieldMap::default();
    inner_fields.insert(inner_value, Presence::Present(Value::uint(16, 2).unwrap()));
    assert_eq!(
        fields.get(arm_field),
        Some(&Presence::Present(Value::Message {
            message_id: inner.id,
            fields: inner_fields.clone(),
        }))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(
        arm_field,
        Value::Message {
            message_id: inner.id,
            fields: inner_fields,
        },
    );
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, wire);
    assert_eq!(host.calls, 1);

    host.calls = 0;
    let error =
        decode_plan_with_delegate(&plan, &[0x02, 0x02, 0x00, 0x02], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    assert_eq!(host.calls, 0);
    let error =
        decode_plan_with_delegate(&plan, &[0x01, 0x03, 0x00, 0x02], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(host.calls, 0);
}

#[test]
fn c10_guarded_repeated_delegate_list_skips_or_calls_per_item() {
    let source = r#"syntax = "proto3";
package pdelgr;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelgr.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  repeated Inner payloads = 2 [
    (codec.FRAME) = { FIXED: 2 },
    (codec.DELEGATE) = "rev7",
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 },
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "guarded-repeated-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelgr.Outer").unwrap();
    let inner = contract.message("pdelgr.Inner").unwrap();
    let (flags, list_field) = (outer.fields[0].id, outer.fields[1].id);
    let inner_value = inner.fields[0].id;
    let binding = delegate_binding(inner.id);
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "guarded-repeated-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = ScriptedDelegateHost {
        message: inner.id,
        field: inner_value,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let make_inner = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            inner_value,
            Presence::Present(Value::uint(16, value).unwrap()),
        );
        Value::Message {
            message_id: inner.id,
            fields,
        }
    };

    let absent = decode_plan_with_delegate(&plan, &[0x00], limits, &mut host).unwrap();
    assert_eq!(absent.end, BitOffset(8));
    assert_eq!(host.calls, 0);
    let Value::Message { fields, .. } = &absent.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(list_field), None);

    let wire = [0x01, 0x02, 0x00, 0x02, 0x00, 0x03];
    let decoded = decode_plan_with_delegate(&plan, &wire, limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(48));
    assert_eq!(host.calls, 2);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::repeated(
            list_field,
            vec![make_inner(2), make_inner(3)]
        )))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(host.calls, 0);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(
        list_field,
        Value::repeated(list_field, vec![make_inner(2), make_inner(3)]),
    );
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, wire);
    assert_eq!(host.calls, 2);
}

#[test]
fn c4_row_framed_fixed_message_arms_without_field_frames_round_trip() {
    let source = r#"syntax = "proto3";
package prfm;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".prfm.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    InnerA a = 2;
    InnerB b = 3;
  }
}
message InnerA {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
message InnerB {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let inner_a = plan.contract.message("prfm.InnerA").unwrap();
    let inner_b = plan.contract.message("prfm.InnerB").unwrap();
    let (value_a, value_b) = (inner_a.fields[0].id, inner_b.fields[0].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value_a),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    assert_eq!(fields.get(value_b), None);
    let decoded = decode_plan(&plan, &[0x02, 0x01, 0xBB], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value_b),
        Some(&Presence::Present(Value::uint(8, 0xBB).unwrap()))
    );

    let mut input = EncodeInput::new();
    input.insert(value_a, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0xAA]);
    let mut input = EncodeInput::new();
    input.insert(value_b, Value::uint(8, 0xBB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0xBB]);

    let error = decode_plan(&plan, &[0x01, 0x02, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    let error = decode_plan(&plan, &[0x03, 0x01, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);

    let frameless_rows = source.replace(" FRAME: { PREFIX_BITS: 8 }", "");
    let frameless_bytes = compile_authoring(&frameless_rows);
    let error = PlanStore::default()
        .load(
            "frameless-table-arms.pb",
            &frameless_bytes,
            roomy_limits(frameless_bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c4_row_framed_bare_size_range_octets_round_trip() {
    let source = r#"syntax = "proto3";
package prbo;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".prbo.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "alpha" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    bytes alpha = 2 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 0 MAX: 4 }];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("prbo.Outer").unwrap();
    let alpha = outer.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(alpha),
        Some(&Presence::Present(Value::Bytes(vec![0xAA, 0xBB])))
    );
    let decoded = decode_plan(&plan, &[0x01, 0x00], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(alpha),
        Some(&Presence::Present(Value::Bytes(Vec::new())))
    );

    let mut input = EncodeInput::new();
    input.insert(alpha, Value::Bytes(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0xAA, 0xBB]);
    let mut input = EncodeInput::new();
    input.insert(alpha, Value::Bytes(Vec::new()));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x00]);

    let error = decode_plan(&plan, &[0x01, 0x05, 0, 0, 0, 0, 0], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    let mut input = EncodeInput::new();
    input.insert(alpha, Value::Bytes(vec![0; 5]));
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    let without_row = source.replace(" FRAME: { PREFIX_BITS: 8 }", "");
    let without_bytes = compile_authoring(&without_row);
    let error = PlanStore::default()
        .load(
            "bare-range-without-row.pb",
            &without_bytes,
            roomy_limits(without_bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
}

#[test]
fn c6_count_prefixed_self_delimited_table_items_round_trip() {
    let source = r#"syntax = "proto3";
package pcsv;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pcsv.Body"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "alpha" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "beta" KEY: 2 MEMBER: 3 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Body {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }
  ];
  uint32 end = 2 [
    (codec.BITS) = 8,
    (codec.INTEGER).UNSIGNED_VALUE = 255
  ];
}
message Item {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    bytes alpha = 2 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 0 MAX: 4 }];
    Beta beta = 3;
  }
}
message Beta {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let body = plan.contract.message("pcsv.Body").unwrap();
    let item = plan.contract.message("pcsv.Item").unwrap();
    let beta = plan.contract.message("pcsv.Beta").unwrap();
    let (items_field, end_field) = (body.fields[0].id, body.fields[1].id);
    let alpha_field = item.fields[0].id;
    let beta_value = beta.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_alpha = |value: Vec<u8>| {
        let mut fields = FieldMap::default();
        fields.insert(alpha_field, Presence::Present(Value::Bytes(value)));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };
    let make_beta = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            beta_value,
            Presence::Present(Value::uint(8, value).unwrap()),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let wire = [0x02, 0x01, 0x02, 0xAA, 0xBB, 0x02, 0x01, 0x07, 0xFF];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(72));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(items_field),
        Some(&Presence::Present(Value::repeated(
            items_field,
            vec![make_alpha(vec![0xAA, 0xBB]), make_beta(7)]
        )))
    );
    assert_eq!(
        fields.get(end_field),
        Some(&Presence::Present(Value::uint(8, 255).unwrap()))
    );
    let decoded = decode_plan(&plan, &[0x00, 0xFF], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(items_field),
        Some(&Presence::Present(Value::repeated(items_field, Vec::new())))
    );

    let mut input = EncodeInput::new();
    input.insert(end_field, Value::uint(8, 255).unwrap());
    input.insert(
        items_field,
        Value::repeated(
            items_field,
            vec![make_alpha(vec![0xAA, 0xBB]), make_beta(7)],
        ),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);

    let mut input = EncodeInput::new();
    input.insert(end_field, Value::uint(8, 255).unwrap());
    input.insert(items_field, Value::repeated(items_field, Vec::new()));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0xFF]);
}

#[test]
fn c6_table_limit_first_skips_excess_physical_occurrences_per_list() {
    let source = r#"syntax = "proto3";
package plim;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".plim.Body"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "alpha" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "beta" KEY: 2 MEMBER: 3 FRAME: { PREFIX_BITS: 8 }
           LIMIT: 1 FIRST: true SKIP_ON_RANGE: "beta.value" }
    ROW: { ID: "alias" KEY: 3 MEMBER: 3 FRAME: { PREFIX_BITS: 8 }
           LIMIT: 1 FIRST: true RECEIVE_ONLY: true SKIP_ON_RANGE: "beta.value" }
    ROW: { ID: "other" OTHERWISE: true ACTION: SKIP FRAME: { PREFIX_BITS: 8 } }
  }
};
message Body {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 8 }
  ];
  uint32 end = 2 [(codec.BITS) = 8, (codec.INTEGER).UNSIGNED_VALUE = 255];
}
message Item {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    bytes alpha = 2 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 0 MAX: 4 }];
    Beta beta = 3;
  }
}
message Beta {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8, (codec.INTEGER).UNSIGNED_RANGE = { MAX: 7 }];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let body = plan.contract.message("plim.Body").unwrap();
    let item = plan.contract.message("plim.Item").unwrap();
    let beta = plan.contract.message("plim.Beta").unwrap();
    let (items_field, end_field) = (body.fields[0].id, body.fields[1].id);
    let alpha_field = item.fields[0].id;
    let beta_value = beta.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_alpha = |value: u8| {
        let mut fields = FieldMap::default();
        fields.insert(alpha_field, Presence::Present(Value::Bytes(vec![value])));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };
    let make_beta = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            beta_value,
            Presence::Present(Value::uint(8, value).unwrap()),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let wire = [
        0x04, 0x01, 0x01, 0x41, 0x02, 0x01, 0x05, 0x03, 0x01, 0x06, 0xEE, 0x01, 0xF0, 0xFF,
    ];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(112));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(items_field),
        Some(&Presence::Present(Value::repeated(
            items_field,
            vec![make_alpha(0x41), make_beta(5)]
        )))
    );
    assert_eq!(
        fields.get(end_field),
        Some(&Presence::Present(Value::uint(8, 255).unwrap()))
    );

    let mut input = EncodeInput::new();
    input.insert(end_field, Value::uint(8, 255).unwrap());
    input.insert(
        items_field,
        Value::repeated(items_field, vec![make_alpha(0x41), make_beta(5)]),
    );
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(
        encoded.bytes,
        vec![0x02, 0x01, 0x01, 0x41, 0x02, 0x01, 0x05, 0xFF]
    );

    let range_skip = [
        0x04, 0x01, 0x01, 0x41, 0x02, 0x01, 0x08, 0x03, 0x01, 0x06, 0xEE, 0x01, 0xF0, 0xFF,
    ];
    let decoded = decode_plan(&plan, &range_skip, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(items_field),
        Some(&Presence::Present(Value::repeated(
            items_field,
            vec![make_alpha(0x41)]
        )))
    );

    let mut excess = EncodeInput::new();
    excess.insert(end_field, Value::uint(8, 255).unwrap());
    excess.insert(
        items_field,
        Value::repeated(
            items_field,
            vec![make_alpha(0x41), make_beta(5), make_beta(6)],
        ),
    );
    let error = encode_plan(&plan, &excess, limits).unwrap_err();
    assert_eq!(error.code, Code::ExcessOccurrence);
}

#[test]
fn c6_table_skip_on_check_recovers_only_the_declared_exit_failure() {
    let source = r#"syntax = "proto3";
package pskip;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pskip.Body"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "alpha" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "pair" KEY: 4 MEMBER: 4 FRAME: { PREFIX_BITS: 8 }
           SKIP_ON_CHECK: "equal" }
    ROW: { ID: "other" OTHERWISE: true ACTION: SKIP FRAME: { PREFIX_BITS: 8 } }
  }
};
message Body {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 8 }
  ];
  uint32 end = 2 [(codec.BITS) = 8, (codec.INTEGER).UNSIGNED_VALUE = 255];
}
message Item {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    bytes alpha = 2 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 0 MAX: 4 }];
    Pair pair = 4;
  }
}
message Pair {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = { ID: "equal" TEST_EXPR: {
    OP: EQ ARG: { REF: "a" } ARG: { REF: "b" }
  }};
  uint32 a = 1 [(codec.BITS) = 8];
  uint32 b = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let body = plan.contract.message("pskip.Body").unwrap();
    let item = plan.contract.message("pskip.Item").unwrap();
    let pair = plan.contract.message("pskip.Pair").unwrap();
    let (items_field, end_field) = (body.fields[0].id, body.fields[1].id);
    let alpha_field = item.fields[0].id;
    let (pair_a, pair_b) = (pair.fields[0].id, pair.fields[1].id);
    let limits = roomy_call(bytes.len());
    let make_alpha = |value: u8| {
        let mut fields = FieldMap::default();
        fields.insert(alpha_field, Presence::Present(Value::Bytes(vec![value])));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };
    let make_pair = |a: u64, b: u64| {
        let mut fields = FieldMap::default();
        fields.insert(pair_a, Presence::Present(Value::uint(8, a).unwrap()));
        fields.insert(pair_b, Presence::Present(Value::uint(8, b).unwrap()));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let unequal_pair = [0x02, 0x04, 0x02, 0x01, 0x02, 0x01, 0x01, 0x41, 0xFF];
    let decoded = decode_plan(&plan, &unequal_pair, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(items_field),
        Some(&Presence::Present(Value::repeated(
            items_field,
            vec![make_alpha(0x41)]
        )))
    );

    let equal_pair = [0x02, 0x04, 0x02, 0x01, 0x01, 0x01, 0x01, 0x41, 0xFF];
    let decoded = decode_plan(&plan, &equal_pair, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    let Some(Presence::Present(Value::Repeated { items, .. })) = fields.get(items_field) else {
        panic!("list expected");
    };
    assert_eq!(items.len(), 2);
    let Value::Message {
        fields: pair_item, ..
    } = &items[0]
    else {
        panic!("pair item expected");
    };
    assert_eq!(
        pair_item.get(pair_a),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );
    assert_eq!(
        pair_item.get(pair_b),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );

    let mut input = EncodeInput::new();
    input.insert(end_field, Value::uint(8, 255).unwrap());
    input.insert(
        items_field,
        Value::repeated(items_field, vec![make_alpha(0x41), make_pair(1, 2)]),
    );
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
}

#[test]
fn packet_joint_decode_projects_to_independent_send_vector() {
    std::thread::Builder::new()
        .stack_size(16 * 1024 * 1024)
        .spawn(|| {
            let source = fs::read_to_string(
                repo_root().join("tests/fixtures/language/layered/packet.proto"),
            )
            .unwrap();
            let bytes = compile_authoring(&source);
            let plan = PlanStore::default()
                .load(
                    "packet.pb",
                    &bytes,
                    roomy_limits(bytes.len()),
                    DescriptorLimits::default(),
                )
                .unwrap();
            let packet = plan.contract.message("demo.Packet").unwrap();
            let body_message = plan.contract.message("demo.Body").unwrap();
            let item = plan.contract.message("demo.Item").unwrap();
            let beta = plan.contract.message("demo.Beta").unwrap();
            let field_id = |message: &jiesheng_core::contract::ContractMessage, name: &str| {
                message
                    .fields
                    .iter()
                    .find(|field| field.name == name)
                    .unwrap()
                    .id
            };
            let kind = field_id(packet, "kind");
            let flags = field_id(packet, "flags");
            let extra = field_id(packet, "extra");
            let echo = field_id(packet, "echo");
            let items = field_id(body_message, "items");
            let end = field_id(body_message, "end");
            let alpha = field_id(item, "alpha");
            let beta_value = field_id(beta, "value");
            let limits = roomy_call(bytes.len());

            let wire = [
                0xA3, 0x00, 0x0E, 0x04, 0x01, 0x01, 0x41, 0x02, 0x01, 0x00, 0x03, 0x01, 0x06, 0xEE,
                0x01, 0xF0, 0xFF, 0x05,
            ];
            let decoded = decode_plan(&plan, &wire, limits).unwrap();
            assert_eq!(decoded.end, BitOffset(144));
            let Value::Message { fields, .. } = &decoded.value else {
                panic!("Packet message expected");
            };
            assert_eq!(
                fields.get(kind),
                Some(&Presence::Present(Value::uint(3, 5).unwrap()))
            );
            assert_eq!(
                fields.get(flags),
                Some(&Presence::Present(Value::uint(5, 3).unwrap()))
            );
            assert_eq!(
                fields.get(extra),
                Some(&Presence::Present(Value::uint(8, 0).unwrap()))
            );
            assert_eq!(
                fields.get(echo),
                Some(&Presence::Present(Value::uint(8, 5).unwrap()))
            );
            assert_eq!(
                fields.get(end),
                Some(&Presence::Present(Value::uint(8, 255).unwrap()))
            );
            let Some(Presence::Present(Value::Repeated {
                items: decoded_items,
                ..
            })) = fields.get(items)
            else {
                panic!("Body items expected");
            };
            assert_eq!(decoded_items.len(), 2);
            let Value::Message {
                fields: first_fields,
                ..
            } = &decoded_items[0]
            else {
                panic!("first kept item expected");
            };
            assert_eq!(
                first_fields.get(alpha),
                Some(&Presence::Present(Value::Bytes(vec![0x41])))
            );
            let Value::Message {
                fields: second_fields,
                ..
            } = &decoded_items[1]
            else {
                panic!("second kept item expected");
            };
            assert_eq!(
                second_fields.get(beta_value),
                Some(&Presence::Present(Value::uint(8, 0).unwrap()))
            );

            let mut input = EncodeInput::new();
            for (id, presence) in fields.iter() {
                if let Presence::Present(value) = presence {
                    input.insert(*id, value.clone());
                }
            }
            let encoded = encode_plan(&plan, &input, limits).unwrap();
            assert_eq!(
                encoded.bytes,
                vec![
                    0xA3, 0x00, 0x08, 0x02, 0x01, 0x01, 0x41, 0x02, 0x01, 0x00, 0xFF, 0x05
                ]
            );
            assert!(
                decoded_items[0].clone()
                    == Value::Message {
                        message_id: item.id,
                        fields: first_fields.clone(),
                    }
            );

            let make_beta = |value: u64| {
                let mut beta_fields = FieldMap::default();
                beta_fields.insert(
                    beta_value,
                    Presence::Present(Value::uint(8, value).unwrap()),
                );
                Value::Message {
                    message_id: item.id,
                    fields: beta_fields,
                }
            };
            let alpha_item = Value::Message {
                message_id: item.id,
                fields: first_fields.clone(),
            };
            let mut duplicate = EncodeInput::new();
            for (id, presence) in fields.iter() {
                if let Presence::Present(value) = presence {
                    duplicate.insert(*id, value.clone());
                }
            }
            duplicate.insert(
                items,
                Value::repeated(items, vec![alpha_item, make_beta(0), make_beta(6)]),
            );
            let error = encode_plan(&plan, &duplicate, limits).unwrap_err();
            assert_eq!(error.code, Code::ExcessOccurrence);

            let mut bad_beta = wire;
            bad_beta[9] = 0x08;
            let decoded = decode_plan(&plan, &bad_beta, limits).unwrap();
            let Value::Message { fields, .. } = &decoded.value else {
                panic!("Packet message expected");
            };
            let Some(Presence::Present(Value::Repeated {
                items: decoded_items,
                ..
            })) = fields.get(items)
            else {
                panic!("Body items expected");
            };
            assert_eq!(decoded_items.len(), 1);

            let mut bad_echo = wire;
            bad_echo[17] = 0x04;
            let error = decode_plan(&plan, &bad_echo, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
        })
        .unwrap()
        .join()
        .unwrap();
}

#[test]
fn packet_adjacent_fixture_roots_revalidate_r1_r2_and_af2() {
    let base = fs::read_to_string(repo_root().join("tests/fixtures/language/layered/packet.proto"))
        .unwrap();
    let fixture = |root: &str| {
        let source = base.replace("ROOT: \".demo.Packet\"", &format!("ROOT: \".demo.{root}\""));
        let (bytes, plan) = authoring_plan(&source);
        (roomy_call(bytes.len()), plan)
    };

    // R1: UnitCase emits a retained EMPTY key without an arm, and a selected
    // zero payload as 01 00. Receive-only legacy 02 has no send inverse.
    let (limits, unit) = fixture("UnitCase");
    let unit_message = unit.contract.message("demo.UnitCase").unwrap();
    let key = unit_message
        .fields
        .iter()
        .find(|field| field.name == "key")
        .unwrap()
        .id;
    let value = unit_message
        .fields
        .iter()
        .find(|field| field.name == "value")
        .unwrap()
        .id;
    let decoded = decode_plan(&unit, &[0x00], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("UnitCase message expected");
    };
    assert_eq!(
        fields.get(key),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    assert_eq!(fields.get(value), None);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 0).unwrap());
    assert_eq!(
        encode_plan(&unit, &input, limits).unwrap().bytes,
        vec![0x00]
    );
    let decoded = decode_plan(&unit, &[0x01, 0x00], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("UnitCase message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 1).unwrap());
    input.insert(value, Value::uint(8, 0).unwrap());
    assert_eq!(
        encode_plan(&unit, &input, limits).unwrap().bytes,
        vec![0x01, 0x00]
    );
    let decoded = decode_plan(&unit, &[0x02], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("UnitCase message expected");
    };
    assert_eq!(fields.get(value), None);
    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 2).unwrap());
    let error = encode_plan(&unit, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);

    // R2: the Packet body starts selection at bit 24, well after the A0 and
    // length bytes. A single beta row round-trips before any strict end check.
    let (limits, packet) = fixture("Packet");
    let packet_message = packet.contract.message("demo.Packet").unwrap();
    let packet_field = |name: &str| {
        packet_message
            .fields
            .iter()
            .find(|field| field.name == name)
            .unwrap()
            .id
    };
    let kind = packet_field("kind");
    let flags = packet_field("flags");
    let extra = packet_field("extra");
    let echo = packet_field("echo");
    let body_message = packet.contract.message("demo.Body").unwrap();
    let body_field = |name: &str| {
        body_message
            .fields
            .iter()
            .find(|field| field.name == name)
            .unwrap()
            .id
    };
    let items = body_field("items");
    let end = body_field("end");
    let beta_message = packet.contract.message("demo.Beta").unwrap();
    let beta_value = beta_message
        .fields
        .iter()
        .find(|field| field.name == "value")
        .unwrap()
        .id;
    let r2 = [0xA0, 0x05, 0x01, 0x02, 0x01, 0x00, 0xFF, 0x05];
    let decoded = decode_plan(&packet, &r2, limits).unwrap();
    let mut r2_steps = limits;
    r2_steps.set(Dimension::EvaluationSteps, 39);
    let error = decode_plan(&packet, &r2, r2_steps).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
    assert_eq!(error.bit, Some(BitOffset(24)));
    assert_eq!(error.path, "demo.Item.body");
    assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 39);
    assert_eq!(decoded.end, BitOffset(64));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("Packet message expected");
    };
    assert_eq!(
        fields.get(kind),
        Some(&Presence::Present(Value::uint(3, 5).unwrap()))
    );
    assert_eq!(
        fields.get(flags),
        Some(&Presence::Present(Value::uint(5, 0).unwrap()))
    );
    assert_eq!(fields.get(extra), None);
    assert_eq!(
        fields.get(end),
        Some(&Presence::Present(Value::uint(8, 255).unwrap()))
    );
    assert_eq!(
        fields.get(echo),
        Some(&Presence::Present(Value::uint(8, 5).unwrap()))
    );
    let Some(Presence::Present(Value::Repeated { items: kept, .. })) = fields.get(items) else {
        panic!("R2 items expected");
    };
    assert_eq!(kept.len(), 1);
    let Value::Message {
        fields: item_fields,
        ..
    } = &kept[0]
    else {
        panic!("R2 item expected");
    };
    assert_eq!(
        item_fields.get(beta_value),
        Some(&Presence::Present(Value::uint(8, 0).unwrap()))
    );
    let mut input = EncodeInput::new();
    for (id, presence) in fields.iter() {
        if let Presence::Present(value) = presence {
            input.insert(*id, value.clone());
        }
    }
    assert_eq!(encode_plan(&packet, &input, limits).unwrap().bytes, r2);

    // A-F2: SpanCase measures the body frame in octets. 03 02 07 FF matches
    // n=3; changing n to 2 must fail at the derived check without consuming FF.
    let (limits, span) = fixture("SpanCase");
    let span_message = span.contract.message("demo.SpanCase").unwrap();
    let n = span_message
        .fields
        .iter()
        .find(|field| field.name == "n")
        .unwrap()
        .id;
    let body = span_message
        .fields
        .iter()
        .find(|field| field.name == "body")
        .unwrap()
        .id;
    let decoded = decode_plan(&span, &[0x03, 0x02, 0x07, 0xFF], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("SpanCase message expected");
    };
    assert_eq!(
        fields.get(n),
        Some(&Presence::Present(Value::uint(8, 3).unwrap()))
    );
    assert_eq!(
        fields.get(body),
        Some(&Presence::Present(Value::uint(8, 7).unwrap()))
    );
    let error = decode_plan(&span, &[0x02, 0x02, 0x07, 0xFF], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
}

#[test]
fn packet_af1_pair_and_beta_send_order_uses_packet_root() {
    let source =
        fs::read_to_string(repo_root().join("tests/fixtures/language/layered/packet.proto"))
            .unwrap();
    let (bytes, plan) = authoring_plan(&source);
    let packet = plan.contract.message("demo.Packet").unwrap();
    let body = plan.contract.message("demo.Body").unwrap();
    let item = plan.contract.message("demo.Item").unwrap();
    let pair = plan.contract.message("demo.Pair").unwrap();
    let beta = plan.contract.message("demo.Beta").unwrap();
    let field = |message: &jiesheng_core::contract::ContractMessage, name: &str| {
        message
            .fields
            .iter()
            .find(|field| field.name == name)
            .unwrap()
            .id
    };
    let kind = field(packet, "kind");
    let flags = field(packet, "flags");
    let echo = field(packet, "echo");
    let items = field(body, "items");
    let end = field(body, "end");
    let pair_a = field(pair, "a");
    let pair_b = field(pair, "b");
    let beta_value = field(beta, "value");
    let limits = roomy_call(bytes.len());

    let make_packet = |item_fields: FieldMap| {
        let mut input = EncodeInput::new();
        input.insert(kind, Value::uint(3, 5).unwrap());
        input.insert(flags, Value::uint(5, 0).unwrap());
        input.insert(echo, Value::uint(8, 5).unwrap());
        input.insert(end, Value::uint(8, 255).unwrap());
        input.insert(
            items,
            Value::repeated(
                items,
                vec![Value::Message {
                    message_id: item.id,
                    fields: item_fields,
                }],
            ),
        );
        input
    };
    let pair_item = |a: u64, b: u64| {
        let mut fields = FieldMap::default();
        fields.insert(pair_a, Presence::Present(Value::uint(8, a).unwrap()));
        fields.insert(pair_b, Presence::Present(Value::uint(8, b).unwrap()));
        fields
    };

    let encoded = encode_plan(&plan, &make_packet(pair_item(1, 1)), limits).unwrap();
    assert_eq!(
        encoded.bytes,
        vec![0xA0, 0x06, 0x01, 0x04, 0x02, 0x01, 0x01, 0xFF, 0x05]
    );

    let error = encode_plan(&plan, &make_packet(pair_item(1, 2)), limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(error.path, "demo.Pair.CHECK[equal]");

    let mut beta_fields = FieldMap::default();
    beta_fields.insert(
        beta_value,
        Presence::Present(Value::UInt { width: 8, value: 8 }),
    );
    let error = encode_plan(&plan, &make_packet(beta_fields), limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.path, "demo.Beta.value");
}

#[test]
fn rv05_first_one_skips_excess_b_and_strict_rejects_it() {
    let source = r#"syntax = "proto3";
package prv5;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".prv5.Body"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" KEY: 2 MEMBER: 3 FRAME: { PREFIX_BITS: 8 }
           LIMIT: 1 FIRST: true }
    ROW: { ID: "other" OTHERWISE: true ACTION: SKIP FRAME: { PREFIX_BITS: 8 } }
  }
};
message Body {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 8 }
  ];
}
message Item {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    A a = 2;
    B b = 3;
  }
}
message A {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
message B {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let body = plan.contract.message("prv5.Body").unwrap();
    let item = plan.contract.message("prv5.Item").unwrap();
    let a = plan.contract.message("prv5.A").unwrap();
    let b = plan.contract.message("prv5.B").unwrap();
    let items = body.fields[0].id;
    let a_value = a.fields[0].id;
    let b_value = b.fields[0].id;
    let limits = roomy_call(bytes.len());
    let make_a = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(a_value, Presence::Present(Value::uint(8, value).unwrap()));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };
    let make_b = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(b_value, Presence::Present(Value::uint(8, value).unwrap()));
        Value::Message {
            message_id: item.id,
            fields,
        }
    };

    let wire = [0x03, 0x01, 0x01, 0x01, 0x02, 0x01, 0x01, 0x02, 0x01, 0x02];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(items),
        Some(&Presence::Present(Value::repeated(
            items,
            vec![make_a(1), make_b(1)]
        )))
    );

    let mut input = EncodeInput::new();
    input.insert(items, Value::repeated(items, vec![make_a(1), make_b(1)]));
    assert_eq!(
        encode_plan(&plan, &input, limits).unwrap().bytes,
        vec![0x02, 0x01, 0x01, 0x01, 0x02, 0x01, 0x01]
    );
    let mut duplicate = EncodeInput::new();
    duplicate.insert(
        items,
        Value::repeated(items, vec![make_a(1), make_b(1), make_b(2)]),
    );
    let error = encode_plan(&plan, &duplicate, limits).unwrap_err();
    assert_eq!(error.code, Code::ExcessOccurrence);

    let strict_source = source.replace(" LIMIT: 1 FIRST: true", " LIMIT: 1");
    let (strict_bytes, strict_plan) = authoring_plan(&strict_source);
    let error = decode_plan(&strict_plan, &wire, roomy_call(strict_bytes.len())).unwrap_err();
    assert_eq!(error.code, Code::ExcessOccurrence);
}

struct BytesDelegateHost {
    decoded: Vec<u8>,
    calls: usize,
}

impl DelegateHost for BytesDelegateHost {
    fn invoke(
        &mut self,
        _binding: &DelegateBinding,
        request: DelegateRequest<'_>,
    ) -> DelegateReply {
        self.calls += 1;
        let usage = DelegateUsage::Verified {
            steps: 2,
            allocated_bytes: 0,
            peak_bytes: 0,
        };
        match request {
            DelegateRequest::Decode { input } => DelegateReply {
                outcome: DelegateOutcome::Decoded {
                    value: Value::Bytes(self.decoded.clone()),
                    consumed_octets: input.len() as u64,
                },
                usage,
            },
            DelegateRequest::Encode { value } => {
                let bytes = match value {
                    Value::Bytes(bytes) => bytes.clone(),
                    _ => Vec::new(),
                };
                DelegateReply {
                    outcome: DelegateOutcome::Encoded { bytes },
                    usage,
                }
            }
        }
    }
}

#[test]
fn c10_fixed_octets_delegate_round_trip_and_rejects_short_reply() {
    let source = r#"syntax = "proto3";
package pdelb;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelb.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [
    (codec.OCTET_STRING).SIZE.FIXED = 2,
    (codec.DELEGATE) = "rev7"
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "bytes-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelb.Outer").unwrap();
    let payload = outer.fields[0].id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Bytes { length: 2 },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "bytes-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());

    let mut host = BytesDelegateHost {
        decoded: vec![0x00, 0x02],
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0x00, 0x02], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::Bytes(vec![0x00, 0x02])))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(payload, Value::Bytes(vec![0x00, 0x03]));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x03]);
    assert_eq!(host.calls, 1);

    host.calls = 0;
    host.decoded = vec![0x00];
    let error = decode_plan_with_delegate(&plan, &[0x00, 0x02], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(host.calls, 1);

    let mismatch = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Bytes { length: 3 },
        input_bits: 24,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let error = PlanStore::default()
        .load_with_delegates(
            "bytes-delegate-mismatch.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(mismatch),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);
    assert_eq!(error.path, "pdelb.Outer.payload.DELEGATE.TYPE");
}

struct UnsignedScalarDelegateHost {
    decoded: u64,
    wrong_type: bool,
    calls: usize,
}

impl DelegateHost for UnsignedScalarDelegateHost {
    fn invoke(
        &mut self,
        _binding: &DelegateBinding,
        request: DelegateRequest<'_>,
    ) -> DelegateReply {
        self.calls += 1;
        let usage = DelegateUsage::Verified {
            steps: 2,
            allocated_bytes: 0,
            peak_bytes: 0,
        };
        match request {
            DelegateRequest::Decode { input } => DelegateReply {
                outcome: DelegateOutcome::Decoded {
                    value: if self.wrong_type {
                        Value::sint(16, 1).unwrap()
                    } else {
                        Value::uint(16, self.decoded).unwrap()
                    },
                    consumed_octets: input.len() as u64,
                },
                usage,
            },
            DelegateRequest::Encode { value } => {
                let inner = match value {
                    Value::UInt { value, .. } => *value,
                    _ => 0,
                };
                DelegateReply {
                    outcome: DelegateOutcome::Encoded {
                        bytes: vec![(inner >> 8) as u8, inner as u8],
                    },
                    usage,
                }
            }
        }
    }
}

#[test]
fn c10_fixed_scalar_delegate_round_trip_and_rejects_wrong_type() {
    let source = r#"syntax = "proto3";
package pdels;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdels.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 payload = 1 [
    (codec.BITS) = 16,
    (codec.DELEGATE) = "rev7"
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "scalar-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdels.Outer").unwrap();
    let payload = outer.fields[0].id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Scalar {
            primitive: PrimitiveType::Unsigned,
            width: 16,
        },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "scalar-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = UnsignedScalarDelegateHost {
        decoded: 42,
        wrong_type: false,
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0x00, 0x2A], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::uint(16, 42).unwrap()))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(payload, Value::uint(16, 43).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00, 0x2B]);
    assert_eq!(host.calls, 1);

    host.calls = 0;
    host.wrong_type = true;
    let error = decode_plan_with_delegate(&plan, &[0x00, 0x2A], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(host.calls, 1);

    let mismatch = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Scalar {
            primitive: PrimitiveType::Signed,
            width: 16,
        },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let error = PlanStore::default()
        .load_with_delegates(
            "scalar-delegate-mismatch.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(mismatch),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);
    assert_eq!(error.path, "pdels.Outer.payload.DELEGATE.TYPE");
}

#[test]
fn c10_guarded_scalar_delegate_skips_or_calls_once() {
    let source = r#"syntax = "proto3";
package dpgds;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".dpgds.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 payload = 2 [
    (codec.BITS) = 16,
    (codec.DELEGATE) = "rev7",
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "guarded-scalar-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("dpgds.Outer").unwrap();
    let (flags, payload) = (outer.fields[0].id, outer.fields[1].id);
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Scalar {
            primitive: PrimitiveType::Unsigned,
            width: 16,
        },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "guarded-scalar-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = UnsignedScalarDelegateHost {
        decoded: 42,
        wrong_type: false,
        calls: 0,
    };

    let decoded = decode_plan_with_delegate(&plan, &[0x00], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(host.calls, 0);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(payload), None);

    let decoded = decode_plan_with_delegate(&plan, &[0x01, 0x00, 0x2A], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::uint(16, 42).unwrap()))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(host.calls, 0);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(payload, Value::uint(16, 43).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x00, 0x2B]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_table_scalar_delegate_arm_calls_once() {
    let source = r#"syntax = "proto3";
package pdelts;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pdelts.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "payload" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    uint32 payload = 2 [
      (codec.BITS) = 16,
      (codec.DELEGATE) = "rev7"
    ];
  }
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "table-scalar-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelts.Outer").unwrap();
    let payload = outer.fields[0].id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Scalar {
            primitive: PrimitiveType::Unsigned,
            width: 16,
        },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "table-scalar-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = UnsignedScalarDelegateHost {
        decoded: 42,
        wrong_type: false,
        calls: 0,
    };
    let decoded =
        decode_plan_with_delegate(&plan, &[0x01, 0x02, 0x00, 0x2A], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::uint(16, 42).unwrap()))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(payload, Value::uint(16, 43).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x00, 0x2B]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_guarded_octets_delegate_skips_or_calls_once() {
    let source = r#"syntax = "proto3";
package pdelgb;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelgb.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  bytes payload = 2 [
    (codec.OCTET_STRING).SIZE.FIXED = 2,
    (codec.DELEGATE) = "rev7",
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "guarded-octets-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelgb.Outer").unwrap();
    let (flags, payload) = (outer.fields[0].id, outer.fields[1].id);
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Bytes { length: 2 },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "guarded-octets-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = BytesDelegateHost {
        decoded: vec![0x00, 0x02],
        calls: 0,
    };

    let decoded = decode_plan_with_delegate(&plan, &[0x00], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(host.calls, 0);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(fields.get(payload), None);

    let decoded = decode_plan_with_delegate(&plan, &[0x01, 0x00, 0x02], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::Bytes(vec![0x00, 0x02])))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(host.calls, 0);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(payload, Value::Bytes(vec![0x00, 0x03]));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x00, 0x03]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_constrained_scalar_delegate_enforces_range() {
    let source = r#"syntax = "proto3";
package pdelrc;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelrc.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 payload = 1 [
    (codec.BITS) = 16,
    (codec.INTEGER).UNSIGNED_RANGE = { MIN: 5 MAX: 100 },
    (codec.DELEGATE) = "rev7"
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "constrained-scalar-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelrc.Outer").unwrap();
    let payload = outer.fields[0].id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Scalar {
            primitive: PrimitiveType::Unsigned,
            width: 16,
        },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "constrained-scalar-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = UnsignedScalarDelegateHost {
        decoded: 42,
        wrong_type: false,
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0x00, 0x2A], limits, &mut host).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::uint(16, 42).unwrap()))
    );

    host.calls = 0;
    host.decoded = 120;
    let error = decode_plan_with_delegate(&plan, &[0x00, 0x78], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(host.calls, 1);

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(payload, Value::uint(16, 43).unwrap());
    assert_eq!(
        encode_plan_with_delegate(&plan, &input, limits, &mut host)
            .unwrap()
            .bytes,
        vec![0x00, 0x2B]
    );
    assert_eq!(host.calls, 1);

    host.calls = 0;
    let mut invalid = EncodeInput::new();
    invalid.insert(payload, Value::uint(16, 200).unwrap());
    let error = encode_plan_with_delegate(&plan, &invalid, limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(host.calls, 0);
}

struct EnumDelegateHost {
    enum_id: jiesheng_core::value::EnumId,
    number: i64,
    calls: usize,
}

impl DelegateHost for EnumDelegateHost {
    fn invoke(
        &mut self,
        _binding: &DelegateBinding,
        request: DelegateRequest<'_>,
    ) -> DelegateReply {
        self.calls += 1;
        let usage = DelegateUsage::Verified {
            steps: 2,
            allocated_bytes: 0,
            peak_bytes: 0,
        };
        match request {
            DelegateRequest::Decode { input } => DelegateReply {
                outcome: DelegateOutcome::Decoded {
                    value: Value::enum_number(self.enum_id, self.number),
                    consumed_octets: input.len() as u64,
                },
                usage,
            },
            DelegateRequest::Encode { value } => {
                let code = match value {
                    Value::Enum { number: 1, .. } => 5u8,
                    Value::Enum { number: 2, .. } => 7u8,
                    _ => 0u8,
                };
                DelegateReply {
                    outcome: DelegateOutcome::Encoded { bytes: vec![code] },
                    usage,
                }
            }
        }
    }
}

#[test]
fn c10_fixed_enum_delegate_uses_mapped_members() {
    let source = r#"syntax = "proto3";
package pdele;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdele.Outer" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message Outer {
  option (codec.SEQUENCE) = true;
  Color payload = 1 [
    (codec.BITS) = 8,
    (codec.DELEGATE) = "rev7"
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "enum-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdele.Outer").unwrap();
    let payload = outer.fields[0].id;
    let color_id = contract.enum_by_name("pdele.Color").unwrap().id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Enum {
            enum_id: color_id,
            width: 8,
        },
        input_bits: 8,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "enum-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = EnumDelegateHost {
        enum_id: color_id,
        number: 1,
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0x05], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::enum_number(color_id, 1)))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(payload, Value::enum_number(color_id, 2));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x07]);
    assert_eq!(host.calls, 1);

    host.calls = 0;
    host.number = 99;
    let error = decode_plan_with_delegate(&plan, &[0x05], limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::DelegateContractViolation);
    assert_eq!(host.calls, 1);

    host.calls = 0;
    let mut invalid = EncodeInput::new();
    invalid.insert(payload, Value::enum_number(color_id, 3));
    let error = encode_plan_with_delegate(&plan, &invalid, limits, &mut host).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(host.calls, 0);
}

#[test]
fn c11_static_entry_prefix_owns_length_once() {
    let source = r#"syntax = "proto3";
package pdepfx;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { U: 1 } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pdepfx.A" FRAME: { PREFIX_BITS: 8 } }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let a = plan.contract.message("pdepfx.A").unwrap();
    let value = a.fields[0].id;
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    let mut input = EncodeInput::new();
    input.insert(value, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0xAA]);
    let error = decode_plan(&plan, &[0x02, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));
}

#[test]
fn c11_peek_entry_prefix_is_owned_once_and_forward_checked() {
    let source = r#"syntax = "proto3";
package pdepdynfx;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { PEEK: { OFFSET: 8 WIDTH: 8 } } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pdepdynfx.A" FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" KEY: 2 ENTRY: ".pdepdynfx.B" FRAME: { PREFIX_BITS: 8 } }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
message B {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    assert!(matches!(
        &plan.nodes[plan.root.0 as usize],
        PlanNode::EntryDispatch(_)
    ));
    let a = plan.contract.message("pdepdynfx.A").unwrap();
    let b = plan.contract.message("pdepdynfx.B").unwrap();
    let (a_kind, a_value) = (a.fields[0].id, a.fields[1].id);
    let (b_kind, b_value) = (b.fields[0].id, b.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x01, 0xAA], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, a.id);
    assert_eq!(
        fields.get(a_kind),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    let decoded = decode_plan(&plan, &[0x02, 0x02, 0xBB], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, b.id);
    assert_eq!(
        fields.get(b_kind),
        Some(&Presence::Present(Value::uint(8, 2).unwrap()))
    );
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::uint(8, 0xBB).unwrap()))
    );

    let mut input = EncodeInput::new();
    input.insert(a_kind, Value::uint(8, 1).unwrap());
    input.insert(a_value, Value::uint(8, 0xAA).unwrap());
    input.set_entry(a.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0xAA]);
    let mut input = EncodeInput::new();
    input.insert(b_kind, Value::uint(8, 2).unwrap());
    input.insert(b_value, Value::uint(8, 0xBB).unwrap());
    input.set_entry(b.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x02, 0xBB]);

    let error = decode_plan(&plan, &[0x01, 0x01, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(0)));

    let mut bad_key = EncodeInput::new();
    bad_key.insert(a_kind, Value::uint(8, 0x03).unwrap());
    bad_key.insert(a_value, Value::uint(8, 0xAA).unwrap());
    bad_key.set_entry(a.id);
    let error = encode_plan(&plan, &bad_key, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
}

#[test]
fn c10_scalar_delegate_at_bit_asserts_before_host_call() {
    let source = r#"syntax = "proto3";
package pdelat;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelat.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 lead = 1 [(codec.BITS) = 8];
  uint32 payload = 2 [
    (codec.BITS) = 16,
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7"
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "at-bit-scalar-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelat.Outer").unwrap();
    let (lead, payload) = (outer.fields[0].id, outer.fields[1].id);
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Scalar {
            primitive: PrimitiveType::Unsigned,
            width: 16,
        },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "at-bit-scalar-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = UnsignedScalarDelegateHost {
        decoded: 42,
        wrong_type: false,
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0xAA, 0x00, 0x2A], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(lead),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::uint(16, 42).unwrap()))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(lead, Value::uint(8, 0xAA).unwrap());
    input.insert(payload, Value::uint(16, 43).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA, 0x00, 0x2B]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_octets_delegate_at_bit_asserts_before_host_call() {
    let source = r#"syntax = "proto3";
package pdelbat;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelbat.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 lead = 1 [(codec.BITS) = 8];
  bytes payload = 2 [
    (codec.OCTET_STRING).SIZE.FIXED = 2,
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7"
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "at-bit-octets-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelbat.Outer").unwrap();
    let (lead, payload) = (outer.fields[0].id, outer.fields[1].id);
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Bytes { length: 2 },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "at-bit-octets-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = BytesDelegateHost {
        decoded: vec![0x00, 0x02],
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0xAA, 0x00, 0x02], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::Bytes(vec![0x00, 0x02])))
    );
    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(lead, Value::uint(8, 0xAA).unwrap());
    input.insert(payload, Value::Bytes(vec![0x00, 0x03]));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA, 0x00, 0x03]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_guarded_scalar_delegate_at_bit_is_asserted_only_when_active() {
    let source = r#"syntax = "proto3";
package pdelgat;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelgat.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  uint32 payload = 2 [
    (codec.BITS) = 16,
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7",
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "at-bit-guarded-scalar-delegate.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelgat.Outer").unwrap();
    let (flags, payload) = (outer.fields[0].id, outer.fields[1].id);
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Scalar {
            primitive: PrimitiveType::Unsigned,
            width: 16,
        },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "at-bit-guarded-scalar-delegate.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = UnsignedScalarDelegateHost {
        decoded: 42,
        wrong_type: false,
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0x00], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(host.calls, 0);
    let decoded = decode_plan_with_delegate(&plan, &[0x01, 0x00, 0x2A], limits, &mut host).unwrap();
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::uint(16, 42).unwrap()))
    );
    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(host.calls, 0);
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(payload, Value::uint(16, 43).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x00, 0x2B]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c11_peek_entry_variable_prefix_round_trips() {
    let source = r#"syntax = "proto3";
package pdepdynv;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { PEEK: { OFFSET: 8 WIDTH: 8 } } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pdepdynv.A" FRAME: { PREFIX_BITS: 8 } }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  bytes payload = 2 [
    (codec.OCTET_STRING).SIZE.RANGE = { MIN: 0 MAX: 4 },
    (codec.FRAME) = { PREFIX_BITS: 8 }
  ];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let a = plan.contract.message("pdepdynv.A").unwrap();
    let kind = a.fields[0].id;
    let payload = a
        .fields
        .iter()
        .find(|field| field.name == "payload")
        .unwrap()
        .id;
    let limits = roomy_call(bytes.len());

    let wire = [0x04, 0x01, 0x02, 0xAA, 0xBB];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(kind),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::Bytes(vec![0xAA, 0xBB])))
    );

    let mut input = EncodeInput::new();
    input.insert(kind, Value::uint(8, 1).unwrap());
    input.insert(payload, Value::Bytes(vec![0xAA, 0xBB]));
    input.set_entry(a.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, wire);
}

#[test]
fn c10_table_scalar_delegate_arm_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdeltsat;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pdeltsat.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "payload" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    uint32 payload = 2 [
      (codec.BITS) = 16,
      (codec.LAYOUT).AT_BIT = 16,
      (codec.DELEGATE) = "rev7"
    ];
  }
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "table-scalar-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdeltsat.Outer").unwrap();
    let payload = outer.fields[0].id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Scalar {
            primitive: PrimitiveType::Unsigned,
            width: 16,
        },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "table-scalar-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = UnsignedScalarDelegateHost {
        decoded: 42,
        wrong_type: false,
        calls: 0,
    };
    let decoded =
        decode_plan_with_delegate(&plan, &[0x01, 0x02, 0x00, 0x2A], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::uint(16, 42).unwrap()))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(payload, Value::uint(16, 43).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x00, 0x2B]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_guarded_octets_delegate_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdelgbat;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelgbat.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  bytes payload = 2 [
    (codec.OCTET_STRING).SIZE.FIXED = 2,
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7",
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "guarded-octets-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelgbat.Outer").unwrap();
    let (flags, payload) = (outer.fields[0].id, outer.fields[1].id);
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Bytes { length: 2 },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "guarded-octets-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = BytesDelegateHost {
        decoded: vec![0x12, 0x34],
        calls: 0,
    };

    let decoded = decode_plan_with_delegate(&plan, &[0x00], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(host.calls, 0);
    let decoded = decode_plan_with_delegate(&plan, &[0x01, 0x12, 0x34], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(host.calls, 0);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(payload, Value::Bytes(vec![0x12, 0x35]));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x12, 0x35]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_table_octets_delegate_arm_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdelto;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pdelto.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "payload" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    bytes payload = 2 [
      (codec.OCTET_STRING).SIZE.FIXED = 2,
      (codec.LAYOUT).AT_BIT = 16,
      (codec.DELEGATE) = "rev7"
    ];
  }
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "table-octets-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelto.Outer").unwrap();
    let payload = outer.fields[0].id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Bytes { length: 2 },
        input_bits: 16,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "table-octets-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = BytesDelegateHost {
        decoded: vec![0x00, 0x02],
        calls: 0,
    };
    let decoded =
        decode_plan_with_delegate(&plan, &[0x01, 0x02, 0x00, 0x02], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::Bytes(vec![0x00, 0x02])))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(payload, Value::Bytes(vec![0x00, 0x03]));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x00, 0x03]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_table_octets_without_delegate_still_rejects_at_bit() {
    let source = r#"syntax = "proto3";
package pdelton;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pdelton.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "payload" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    bytes payload = 2 [
      (codec.OCTET_STRING).SIZE.FIXED = 2,
      (codec.LAYOUT).AT_BIT = 16
    ];
  }
}
"#;
    let bytes = compile_authoring(source);
    let error = match PlanStore::default().load(
        "table-octets-without-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    ) {
        Ok(_) => panic!("table byte arm without DELEGATE must reject AT_BIT"),
        Err(error) => error,
    };
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.phase, Phase::Lower);
    assert_eq!(error.path, "pdelton.Outer.payload.LAYOUT");
}

#[test]
fn c10_message_delegate_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdelmat;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelmat.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 lead = 1 [(codec.BITS) = 8];
  Inner payload = 2 [
    (codec.FRAME) = { FIXED: 2 },
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7"
  ];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "message-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelmat.Outer").unwrap();
    let inner = contract.message("pdelmat.Inner").unwrap();
    let (lead, payload) = (outer.fields[0].id, outer.fields[1].id);
    let inner_value = inner.fields[0].id;
    let binding = delegate_binding(inner.id);
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "message-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = ScriptedDelegateHost {
        message: inner.id,
        field: inner_value,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let make_inner = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            inner_value,
            Presence::Present(Value::uint(16, value).unwrap()),
        );
        Value::Message {
            message_id: inner.id,
            fields,
        }
    };
    let decoded = decode_plan_with_delegate(&plan, &[0xAA, 0x00, 0x02], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(lead),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    assert_eq!(fields.get(payload), Some(&Presence::Present(make_inner(2))));

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(lead, Value::uint(8, 0xAA).unwrap());
    input.insert(payload, make_inner(3));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA, 0x00, 0x03]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_table_message_delegate_arm_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdelcat;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pdelcat.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "delegated" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    Inner delegated = 2 [
      (codec.FRAME) = { FIXED: 2 },
      (codec.LAYOUT).AT_BIT = 16,
      (codec.DELEGATE) = "rev7"
    ];
  }
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "table-message-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelcat.Outer").unwrap();
    let inner = contract.message("pdelcat.Inner").unwrap();
    let (arm_field, inner_value) = (outer.fields[0].id, inner.fields[0].id);
    let binding = delegate_binding(inner.id);
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "table-message-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = ScriptedDelegateHost {
        message: inner.id,
        field: inner_value,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let wire = [0x01, 0x02, 0x00, 0x02];
    let decoded = decode_plan_with_delegate(&plan, &wire, limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    let mut inner_fields = FieldMap::default();
    inner_fields.insert(inner_value, Presence::Present(Value::uint(16, 2).unwrap()));
    assert_eq!(
        fields.get(arm_field),
        Some(&Presence::Present(Value::Message {
            message_id: inner.id,
            fields: inner_fields,
        }))
    );

    host.calls = 0;
    let mut inner_fields = FieldMap::default();
    inner_fields.insert(inner_value, Presence::Present(Value::uint(16, 3).unwrap()));
    let mut input = EncodeInput::new();
    input.insert(
        arm_field,
        Value::Message {
            message_id: inner.id,
            fields: inner_fields,
        },
    );
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x02, 0x00, 0x03]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_guarded_message_delegate_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdelgmat;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelgmat.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  Inner payload = 2 [
    (codec.FRAME) = { FIXED: 2 },
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7",
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "guarded-message-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelgmat.Outer").unwrap();
    let inner = contract.message("pdelgmat.Inner").unwrap();
    let (flags, payload) = (outer.fields[0].id, outer.fields[1].id);
    let inner_value = inner.fields[0].id;
    let binding = delegate_binding(inner.id);
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "guarded-message-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = ScriptedDelegateHost {
        message: inner.id,
        field: inner_value,
        mode: DelegateMode::default(),
        calls: 0,
    };

    let decoded = decode_plan_with_delegate(&plan, &[0x00], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(host.calls, 0);
    let decoded = decode_plan_with_delegate(&plan, &[0x01, 0x12, 0x34], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    let Some(Presence::Present(Value::Message {
        fields: inner_fields,
        ..
    })) = fields.get(payload)
    else {
        panic!("guarded message delegate payload expected");
    };
    assert_eq!(
        inner_fields.get(inner_value),
        Some(&Presence::Present(Value::uint(16, 0x1234).unwrap()))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(host.calls, 0);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    let mut inner_fields = FieldMap::default();
    inner_fields.insert(
        inner_value,
        Presence::Present(Value::uint(16, 0x1235).unwrap()),
    );
    input.insert(
        payload,
        Value::Message {
            message_id: inner.id,
            fields: inner_fields,
        },
    );
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x12, 0x35]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_repeated_message_delegates_honor_at_bit() {
    let source = r#"syntax = "proto3";
package pdelrmat;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdelrmat.Outer" };
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 lead = 1 [(codec.BITS) = 8];
  repeated Inner payloads = 2 [
    (codec.FRAME) = { FIXED: 2 },
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7",
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 4 }
  ];
}
message Inner {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 16];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "repeated-message-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdelrmat.Outer").unwrap();
    let inner = contract.message("pdelrmat.Inner").unwrap();
    let (lead, list_field) = (outer.fields[0].id, outer.fields[1].id);
    let inner_value = inner.fields[0].id;
    let binding = delegate_binding(inner.id);
    let bindings = delegate_bindings(binding);
    let plan = PlanStore::default()
        .load_with_delegates(
            "repeated-message-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &bindings,
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = ScriptedDelegateHost {
        message: inner.id,
        field: inner_value,
        mode: DelegateMode::default(),
        calls: 0,
    };
    let make_inner = |value: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            inner_value,
            Presence::Present(Value::uint(16, value).unwrap()),
        );
        Value::Message {
            message_id: inner.id,
            fields,
        }
    };
    let wire = [0xAA, 0x02, 0x00, 0x02, 0x00, 0x03];
    let decoded = decode_plan_with_delegate(&plan, &wire, limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(48));
    assert_eq!(host.calls, 2);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(lead),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    assert_eq!(
        fields.get(list_field),
        Some(&Presence::Present(Value::repeated(
            list_field,
            vec![make_inner(2), make_inner(3)]
        )))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(lead, Value::uint(8, 0xAA).unwrap());
    input.insert(
        list_field,
        Value::repeated(list_field, vec![make_inner(2), make_inner(3)]),
    );
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, wire);
    assert_eq!(host.calls, 2);
}

#[test]
fn c10_enum_delegate_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdeleat;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdeleat.Outer" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 lead = 1 [(codec.BITS) = 8];
  Color payload = 2 [
    (codec.BITS) = 8,
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7"
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "enum-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdeleat.Outer").unwrap();
    let (lead, payload) = (outer.fields[0].id, outer.fields[1].id);
    let color_id = contract.enum_by_name("pdeleat.Color").unwrap().id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Enum {
            enum_id: color_id,
            width: 8,
        },
        input_bits: 8,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "enum-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = EnumDelegateHost {
        enum_id: color_id,
        number: 1,
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0xAA, 0x05], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(lead),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::enum_number(color_id, 1)))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(lead, Value::uint(8, 0xAA).unwrap());
    input.insert(payload, Value::enum_number(color_id, 2));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0xAA, 0x07]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_guarded_enum_delegate_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdeleatg;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pdeleatg.Outer" };
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 flags = 1 [(codec.BITS) = 8];
  Color payload = 2 [
    (codec.BITS) = 8,
    (codec.LAYOUT).AT_BIT = 8,
    (codec.DELEGATE) = "rev7",
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flags" } ARG: { U: 1 } }
    }
  ];
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "guarded-enum-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdeleatg.Outer").unwrap();
    let (flags, payload) = (outer.fields[0].id, outer.fields[1].id);
    let color_id = contract.enum_by_name("pdeleatg.Color").unwrap().id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Enum {
            enum_id: color_id,
            width: 8,
        },
        input_bits: 8,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "guarded-enum-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = EnumDelegateHost {
        enum_id: color_id,
        number: 1,
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0x00], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(8));
    assert_eq!(host.calls, 0);
    let decoded = decode_plan_with_delegate(&plan, &[0x01, 0x05], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(16));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::enum_number(color_id, 1)))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 0).unwrap());
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x00]);
    assert_eq!(host.calls, 0);

    let mut input = EncodeInput::new();
    input.insert(flags, Value::uint(8, 1).unwrap());
    input.insert(payload, Value::enum_number(color_id, 2));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x07]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c10_table_enum_delegate_arm_honors_at_bit() {
    let source = r#"syntax = "proto3";
package pdeleatt;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pdeleatt.Outer"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "payload" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
  }
};
enum Color {
  option (codec.ENUMERATED) = { REJECT_UNKNOWN: true };
  UNKNOWN = 0 [(codec.WIRE_VALUE) = 0];
  RED = 1 [(codec.WIRE_VALUE) = 5];
  GREEN = 2 [(codec.WIRE_VALUE) = 7];
}
message Outer {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    Color payload = 2 [
      (codec.BITS) = 8,
      (codec.LAYOUT).AT_BIT = 16,
      (codec.DELEGATE) = "rev7"
    ];
  }
}
"#;
    let bytes = compile_authoring(source);
    let descriptor = read_descriptor(
        "table-enum-delegate-at-bit.pb",
        &bytes,
        roomy_limits(bytes.len()),
        DescriptorLimits::default(),
    )
    .unwrap();
    let contract = SourceContract::build(descriptor).unwrap();
    let outer = contract.message("pdeleatt.Outer").unwrap();
    let payload = outer.fields[0].id;
    let color_id = contract.enum_by_name("pdeleatt.Color").unwrap().id;
    let binding = DelegateBinding {
        name: "rev7".to_string(),
        version: "1".to_string(),
        value_type: DelegateValueType::Enum {
            enum_id: color_id,
            width: 8,
        },
        input_bits: 8,
        error_map: BTreeMap::from([(7u32, Code::InvalidStructuredValue)]),
        transaction: DelegateTransaction::Pure,
        retention: DelegateRetention::Owned,
        limits: DelegateLimits::new()
            .with(Dimension::EvaluationSteps, 3)
            .with(Dimension::PeakLiveBytes, 2),
    };
    let plan = PlanStore::default()
        .load_with_delegates(
            "table-enum-delegate-at-bit.pb",
            &bytes,
            roomy_limits(bytes.len()),
            DescriptorLimits::default(),
            &delegate_bindings(binding),
        )
        .unwrap();
    let limits = roomy_call(bytes.len());
    let mut host = EnumDelegateHost {
        enum_id: color_id,
        number: 1,
        calls: 0,
    };
    let decoded = decode_plan_with_delegate(&plan, &[0x01, 0x01, 0x05], limits, &mut host).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    assert_eq!(host.calls, 1);
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::enum_number(color_id, 1)))
    );

    host.calls = 0;
    let mut input = EncodeInput::new();
    input.insert(payload, Value::enum_number(color_id, 2));
    let encoded = encode_plan_with_delegate(&plan, &input, limits, &mut host).unwrap();
    assert_eq!(encoded.bytes, vec![0x01, 0x01, 0x07]);
    assert_eq!(host.calls, 1);
}

#[test]
fn c11_peek_entry_prefix_with_mask_rows_round_trips() {
    let source = r#"syntax = "proto3";
package pdepdmask;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { PEEK: { OFFSET: 8 WIDTH: 8 } } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MASK: 15 ENTRY: ".pdepdmask.A" FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" KEY: 2 MASK: 15 ENTRY: ".pdepdmask.B" FRAME: { PREFIX_BITS: 8 } }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
message B {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let a = plan.contract.message("pdepdmask.A").unwrap();
    let b = plan.contract.message("pdepdmask.B").unwrap();
    let (a_kind, a_value) = (a.fields[0].id, a.fields[1].id);
    let (b_kind, b_value) = (b.fields[0].id, b.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x01, 0xAA], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, a.id);
    assert_eq!(
        fields.get(a_kind),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    let decoded = decode_plan(&plan, &[0x02, 0x02, 0xBB], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, b.id);
    assert_eq!(
        fields.get(b_kind),
        Some(&Presence::Present(Value::uint(8, 2).unwrap()))
    );
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::uint(8, 0xBB).unwrap()))
    );

    let mut input = EncodeInput::new();
    input.insert(a_kind, Value::uint(8, 1).unwrap());
    input.insert(a_value, Value::uint(8, 0xAA).unwrap());
    input.entry = Some(a.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0xAA]);
    let mut input = EncodeInput::new();
    input.insert(b_kind, Value::uint(8, 2).unwrap());
    input.insert(b_value, Value::uint(8, 0xBB).unwrap());
    input.entry = Some(b.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x02, 0xBB]);

    let error = decode_plan(&plan, &[0x02, 0x03, 0xAA], limits).unwrap_err();
    assert_eq!(error.code, Code::UnknownWireDiscriminator);
    let mut bad = EncodeInput::new();
    bad.insert(a_kind, Value::uint(8, 3).unwrap());
    bad.insert(a_value, Value::uint(8, 0xAA).unwrap());
    bad.entry = Some(a.id);
    let error = encode_plan(&plan, &bad, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
}

#[test]
fn c11_peek_otherwise_entry_prefix_round_trips() {
    let source = r#"syntax = "proto3";
package pdepdoth;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { PEEK: { OFFSET: 8 WIDTH: 8 } } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pdepdoth.A" FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" OTHERWISE: true ENTRY: ".pdepdoth.B" FRAME: { PREFIX_BITS: 8 } }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
message B {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let a = plan.contract.message("pdepdoth.A").unwrap();
    let b = plan.contract.message("pdepdoth.B").unwrap();
    let (a_kind, a_value) = (a.fields[0].id, a.fields[1].id);
    let (b_kind, b_value) = (b.fields[0].id, b.fields[1].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x02, 0x01, 0xAA], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, a.id);
    assert_eq!(
        fields.get(a_kind),
        Some(&Presence::Present(Value::uint(8, 1).unwrap()))
    );
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );

    let decoded = decode_plan(&plan, &[0x02, 0x03, 0xBB], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, b.id);
    assert_eq!(
        fields.get(b_kind),
        Some(&Presence::Present(Value::uint(8, 3).unwrap()))
    );
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::uint(8, 0xBB).unwrap()))
    );

    let mut input = EncodeInput::new();
    input.insert(a_kind, Value::uint(8, 1).unwrap());
    input.insert(a_value, Value::uint(8, 0xAA).unwrap());
    input.entry = Some(a.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x01, 0xAA]);

    let mut input = EncodeInput::new();
    input.insert(b_kind, Value::uint(8, 3).unwrap());
    input.insert(b_value, Value::uint(8, 0xBB).unwrap());
    input.entry = Some(b.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x03, 0xBB]);

    let error = decode_plan(&plan, &[0x01, 0x03], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
}

#[test]
fn c11_static_otherwise_entry_prefix_round_trips() {
    let source = r#"syntax = "proto3";
package pdestoth;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { U: 2 } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pdestoth.A" FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" OTHERWISE: true ENTRY: ".pdestoth.B" FRAME: { PREFIX_BITS: 8 } }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
message B {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let b = plan.contract.message("pdestoth.B").unwrap();
    let (kind, value) = (b.fields[0].id, b.fields[1].id);
    let limits = roomy_call(bytes.len());
    assert!(matches!(
        &plan.nodes[plan.root.0 as usize],
        PlanNode::PrefixedMessageCall { .. }
    ));
    let decoded = decode_plan(&plan, &[0x02, 0x03, 0xBB], limits).unwrap();
    let Value::Message { message_id, fields } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(*message_id, b.id);
    assert_eq!(
        fields.get(kind),
        Some(&Presence::Present(Value::uint(8, 3).unwrap()))
    );
    assert_eq!(
        fields.get(value),
        Some(&Presence::Present(Value::uint(8, 0xBB).unwrap()))
    );

    let mut input = EncodeInput::new();
    input.insert(kind, Value::uint(8, 3).unwrap());
    input.insert(value, Value::uint(8, 0xBB).unwrap());
    input.entry = Some(b.id);
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0x03, 0xBB]);
}

#[test]
fn c4_table_otherwise_message_arm_with_row_prefix_round_trips() {
    let source = r#"syntax = "proto3";
package pothmem;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pothmem.Outer"
  SET: {
    NAME: "msgs" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" OTHERWISE: true MEMBER: 3 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "msgs" KEY: { REF: "key" } };
    ChildA a = 2 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
    ChildB b = 3 [(codec.FRAME) = { FIXED: 16 UNIT: BITS }];
  }
}
message ChildA { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 16]; }
message ChildB { option (codec.SEQUENCE) = true; uint32 value = 1 [(codec.BITS) = 16]; }
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pothmem.Outer").unwrap();
    let (key, a_value, b_value) = (
        outer.fields[0].id,
        plan.contract.message("pothmem.ChildA").unwrap().fields[0].id,
        plan.contract.message("pothmem.ChildB").unwrap().fields[0].id,
    );
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0xCC, 0xDD], limits).unwrap();
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a_value),
        Some(&Presence::Present(Value::uint(16, 0xCCDD).unwrap()))
    );
    assert_eq!(fields.get(b_value), None);

    let decoded = decode_plan(&plan, &[0x03, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b_value),
        Some(&Presence::Present(Value::uint(16, 0xAABB).unwrap()))
    );
    assert_eq!(fields.get(a_value), None);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 3).unwrap());
    input.insert(b_value, Value::uint(16, 0xAABB).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x02, 0xAA, 0xBB]);

    let error = decode_plan(&plan, &[0x03, 0x03, 0xAA, 0xBB], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
    assert_eq!(error.bit, Some(BitOffset(8)));
}

#[test]
fn c4_table_otherwise_prefixed_octet_arm_with_row_prefix_round_trips() {
    let source = r#"syntax = "proto3";
package pothoct;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pothoct.Outer"
  SET: {
    NAME: "arms" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" OTHERWISE: true MEMBER: 3 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "arms" KEY: { REF: "key" } };
    bytes a = 2 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
    bytes b = 3 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 4 } } }, (codec.FRAME) = { PREFIX_BITS: 8 }];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pothoct.Outer").unwrap();
    let (key, a, b) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x02, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(32));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::Bytes(vec![0xAA])))
    );
    assert_eq!(fields.get(b), None);

    let decoded = decode_plan(&plan, &[0x03, 0x03, 0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(40));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::Bytes(vec![0xAA, 0xBB])))
    );
    assert_eq!(fields.get(a), None);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 3).unwrap());
    input.insert(b, Value::Bytes(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x03, 0x02, 0xAA, 0xBB]);

    let error = decode_plan(&plan, &[0x03, 0x04, 0x02, 0xAA, 0xBB, 0xCC], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
}

#[test]
fn c4_table_otherwise_scalar_member_with_row_prefix_round_trips() {
    let source = r#"syntax = "proto3";
package pothsc;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1" ROOT: ".pothsc.Outer"
  SET: {
    NAME: "arms" WIDTH: 8
    ROW: { ID: "a" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "b" OTHERWISE: true MEMBER: 3 FRAME: { PREFIX_BITS: 8 } }
  }
};
message Outer {
  option (codec.SEQUENCE) = true;
  uint32 key = 1 [(codec.BITS) = 8];
  oneof body {
    option (codec.CHOICE) = { TABLE: "arms" KEY: { REF: "key" } };
    uint32 a = 2 [(codec.BITS) = 8];
    uint32 b = 3 [(codec.BITS) = 8];
  }
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let outer = plan.contract.message("pothsc.Outer").unwrap();
    let (key, a, b) = (outer.fields[0].id, outer.fields[1].id, outer.fields[2].id);
    let limits = roomy_call(bytes.len());

    let decoded = decode_plan(&plan, &[0x01, 0x01, 0xCC], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(a),
        Some(&Presence::Present(Value::uint(8, 0xCC).unwrap()))
    );
    assert_eq!(fields.get(b), None);

    let decoded = decode_plan(&plan, &[0x03, 0x01, 0xAA], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    assert_eq!(
        fields.get(b),
        Some(&Presence::Present(Value::uint(8, 0xAA).unwrap()))
    );
    assert_eq!(fields.get(a), None);

    let mut input = EncodeInput::new();
    input.insert(key, Value::uint(8, 3).unwrap());
    input.insert(b, Value::uint(8, 0xAA).unwrap());
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x03, 0x01, 0xAA]);

    let error = decode_plan(&plan, &[0x03, 0x02, 0xAA, 0xBB], limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidLength);
}

#[test]
fn c2_parent_match_distinguishes_two_scoped_instances() {
    std::thread::Builder::new()
        .stack_size(16 * 1024 * 1024)
        .spawn(|| {
            let source = r#"syntax = "proto3";
package prpi;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prpi.Root" };
message Root {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "first_one_second_zero"
    TEST_EXPR: {
      OP: AND
      ARG: {
        OP: EQ
        ARG: {
          MATCH: {
            PATH: "first.entries[]"
            TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
            CAP: 2
          }
        }
        ARG: { U: 1 }
      }
      ARG: {
        OP: EQ
        ARG: {
          MATCH: {
            PATH: "second.entries[]"
            TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
            CAP: 2
            ABSENT_EMPTY: true
          }
        }
        ARG: { U: 0 }
      }
    }
  };
  Item first = 1 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  Item second = 2 [(codec.FRAME) = { PREFIX_BITS: 8 }];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 flag = 1 [(codec.BITS) = 8];
  repeated Entry entries = 2 [
    (codec.WHEN) = {
      SEND: { OP: EQ ARG: { REF: "flag" } ARG: { U: 1 } }
      RECEIVE: { OP: EQ ARG: { REF: "flag" } ARG: { U: 1 } }
    },
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 2 }
  ];
}
message Entry {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
            let (bytes, plan) = authoring_plan(source);
            let root = plan.contract.message("prpi.Root").unwrap();
            let item = plan.contract.message("prpi.Item").unwrap();
            let entry = plan.contract.message("prpi.Entry").unwrap();
            let (first, second) = (root.fields[0].id, root.fields[1].id);
            let (flag, entries) = (item.fields[0].id, item.fields[1].id);
            let entry_value = entry.fields[0].id;
            let limits = roomy_call(bytes.len());
            let make_entry = |value: u64| {
                let mut fields = FieldMap::default();
                fields.insert(
                    entry_value,
                    Presence::Present(Value::UInt { width: 8, value }),
                );
                Value::Message {
                    message_id: entry.id,
                    fields,
                }
            };
            let make_item = |flag_value: u64, values: Option<Vec<u64>>| {
                let mut fields = FieldMap::default();
                fields.insert(
                    flag,
                    Presence::Present(Value::UInt {
                        width: 8,
                        value: flag_value,
                    }),
                );
                if let Some(values) = values {
                    fields.insert(
                        entries,
                        Presence::Present(Value::repeated(
                            entries,
                            values.into_iter().map(make_entry).collect(),
                        )),
                    );
                }
                Value::Message {
                    message_id: item.id,
                    fields,
                }
            };

            // first has one matching entry; second has an absent list and
            // ABSENT_EMPTY makes it zero. The two scoped instances are kept
            // apart even though their type and field names are identical.
            let wire = [0x03, 0x01, 0x01, 0x01, 0x01, 0x00];
            let decoded = decode_plan(&plan, &wire, limits).unwrap();
            assert_eq!(decoded.end, BitOffset(48));
            let mut input = EncodeInput::new();
            input.insert(first, make_item(1, Some(vec![1])));
            input.insert(second, make_item(0, None));
            let encoded = encode_plan(&plan, &input, limits).unwrap();
            assert_eq!(encoded.bytes, wire);

            // Swapping which instance matches must fail the first branch;
            // a missing first list cannot borrow second's entries.
            let mut swapped = EncodeInput::new();
            swapped.insert(first, make_item(0, None));
            swapped.insert(second, make_item(1, Some(vec![1])));
            let error = encode_plan(&plan, &swapped, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            let swapped_wire = [0x01, 0x00, 0x03, 0x01, 0x01, 0x01];
            let error = decode_plan(&plan, &swapped_wire, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);

            // Both instances explicit-empty: first must fail its one-match
            // branch and second passes its ABSENT_EMPTY zero branch.
            let mut both_empty = EncodeInput::new();
            both_empty.insert(first, make_item(1, Some(Vec::new())));
            both_empty.insert(second, make_item(1, Some(Vec::new())));
            let error = encode_plan(&plan, &both_empty, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);

            // Both match: second's zero branch must fail even though first is
            // correct, proving there is no cross-instance reading or flattening.
            let mut both_match = EncodeInput::new();
            both_match.insert(first, make_item(1, Some(vec![1])));
            both_match.insert(second, make_item(1, Some(vec![1])));
            let error = encode_plan(&plan, &both_match, limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);

            // Without ABSENT_EMPTY the absent second list is a missing
            // dependency even when first is valid.
            let strict = source.replace("          ABSENT_EMPTY: true\n", "");
            assert_ne!(strict, source);
            let (strict_bytes, strict_plan) = authoring_plan(&strict);
            let strict_root = strict_plan.contract.message("prpi.Root").unwrap();
            let strict_item = strict_plan.contract.message("prpi.Item").unwrap();
            let strict_entry = strict_plan.contract.message("prpi.Entry").unwrap();
            let (sfirst, ssecond) = (strict_root.fields[0].id, strict_root.fields[1].id);
            let (sflag, sentries) = (strict_item.fields[0].id, strict_item.fields[1].id);
            let sentry_value = strict_entry.fields[0].id;
            let s_limits = roomy_call(strict_bytes.len());
            let make_strict_entry = |value: u64| {
                let mut fields = FieldMap::default();
                fields.insert(
                    sentry_value,
                    Presence::Present(Value::UInt { width: 8, value }),
                );
                Value::Message {
                    message_id: strict_entry.id,
                    fields,
                }
            };
            let make_strict_item = |flag_value: u64, values: Option<Vec<u64>>| {
                let mut fields = FieldMap::default();
                fields.insert(
                    sflag,
                    Presence::Present(Value::UInt {
                        width: 8,
                        value: flag_value,
                    }),
                );
                if let Some(values) = values {
                    fields.insert(
                        sentries,
                        Presence::Present(Value::repeated(
                            sentries,
                            values.into_iter().map(make_strict_entry).collect(),
                        )),
                    );
                }
                Value::Message {
                    message_id: strict_item.id,
                    fields,
                }
            };
            let mut strict_input = EncodeInput::new();
            strict_input.insert(sfirst, make_strict_item(1, Some(vec![1])));
            strict_input.insert(ssecond, make_strict_item(0, None));
            let error = encode_plan(&strict_plan, &strict_input, s_limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
            let error = decode_plan(&strict_plan, &wire, s_limits).unwrap_err();
            assert_eq!(error.code, Code::InvalidConditionState);
        })
        .unwrap()
        .join()
        .unwrap();
}

#[test]
fn c2_match_witness_is_acquired_at_threshold_and_released_on_success() {
    let source = r#"syntax = "proto3";
package prwt;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".prwt.Bounded" };
message Bounded {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "at_most_fifteen"
    TEST_EXPR: {
      OP: LT
      ARG: {
        MATCH: {
          PATH: "items[]"
          TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
          CAP: 16
        }
      }
      ARG: { U: 16 }
    }
  };
  repeated Item items = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { END: true MAX_PHYSICAL: 16 }
  ];
}
message Item {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let bounded = plan.contract.message("prwt.Bounded").unwrap();
    let item = plan.contract.message("prwt.Item").unwrap();
    let (items, value) = (bounded.fields[0].id, item.fields[0].id);
    let limits = roomy_call(bytes.len());
    let make_item = |value_u64: u64| {
        let mut fields = FieldMap::default();
        fields.insert(
            value,
            Presence::Present(Value::UInt {
                width: 8,
                value: value_u64,
            }),
        );
        Value::Message {
            message_id: item.id,
            fields,
        }
    };
    let mut input = EncodeInput::new();
    input.insert(
        items,
        Value::repeated(items, (0..16).map(|_| make_item(1)).collect()),
    );

    // The sixteenth match reaches the upper-bound failure threshold and
    // acquires its witness before the final comparison reports false.
    let error = encode_plan(&plan, &input, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    let with_witness_steps = error.budget.usage().get(Dimension::EvaluationSteps);
    let item_frames = 16 * 128;
    let base_allocated = 4_224 + item_frames + 33 * 64;
    assert_eq!(
        error
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        base_allocated + 32
    );
    assert_eq!(
        error.budget.live().get(Dimension::PeakLiveBytes),
        4_224 + 33 * 64 + 32
    );

    // One step short: the predicate comparison succeeds, then the immediate
    // witness acquisition is refused before the final upper-bound failure.
    let mut no_step = limits;
    no_step.set(Dimension::EvaluationSteps, with_witness_steps - 1);
    let error = encode_plan(&plan, &input, no_step).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
    assert_eq!(
        error
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        base_allocated
    );
    assert_eq!(
        error.budget.live().get(Dimension::PeakLiveBytes),
        4_224 + 33 * 64
    );

    // Exact steps admit the witness and reach the semantic upper-bound fault.
    let mut exact = limits;
    exact.set(Dimension::EvaluationSteps, with_witness_steps);
    let error = encode_plan(&plan, &input, exact).unwrap_err();
    assert_eq!(error.code, Code::InvalidConditionState);
    assert_eq!(
        error
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        base_allocated + 32
    );

    // One logical byte short denies the witness atomically.
    let mut short_storage = limits;
    short_storage.set(Dimension::CumulativeAllocatedBytes, base_allocated + 31);
    let error = encode_plan(&plan, &input, short_storage).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::CumulativeAllocatedBytes));
    assert_eq!(
        error.budget.live().get(Dimension::PeakLiveBytes),
        4_224 + 33 * 64
    );

    // A passing check at the same threshold releases its witness before root
    // commit; the successful ledger has zero live occupancy.
    let passing = source
        .replace("CAP: 16", "CAP: 1")
        .replace("ARG: { U: 16 }", "ARG: { U: 2 }")
        .replace("at_most_fifteen", "at_most_one");
    let (pass_bytes, pass_plan) = authoring_plan(&passing);
    let pass_bounded = pass_plan.contract.message("prwt.Bounded").unwrap();
    let pass_item = pass_plan.contract.message("prwt.Item").unwrap();
    let (pitems, pvalue) = (pass_bounded.fields[0].id, pass_item.fields[0].id);
    let p_limits = roomy_call(pass_bytes.len());
    let mut pass_fields = FieldMap::default();
    pass_fields.insert(
        pvalue,
        Presence::Present(Value::UInt { width: 8, value: 1 }),
    );
    let pass_value = Value::Message {
        message_id: pass_item.id,
        fields: pass_fields,
    };
    let mut pass_input = EncodeInput::new();
    pass_input.insert(pitems, Value::repeated(pitems, vec![pass_value]));
    let encoded = encode_plan(&pass_plan, &pass_input, p_limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x01]);
    assert_eq!(
        encoded
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_674
    );
    assert_eq!(encoded.budget.live().get(Dimension::PeakLiveBytes), 0);
    assert_eq!(
        encoded.budget.high_water().get(Dimension::PeakLiveBytes),
        4_514
    );
}

#[test]
fn packet_post_reservation_four_cuts_verify_atomic_emission() {
    std::thread::Builder::new()
        .stack_size(16 * 1024 * 1024)
        .spawn(|| {
            let source = fs::read_to_string(
                repo_root().join("tests/fixtures/language/layered/packet.proto"),
            )
            .unwrap();
            let bytes = compile_authoring(&source);
            let plan = PlanStore::default()
                .load(
                    "packet.pb",
                    &bytes,
                    roomy_limits(bytes.len()),
                    DescriptorLimits::default(),
                )
                .unwrap();
            let packet = plan.contract.message("demo.Packet").unwrap();
            let body_message = plan.contract.message("demo.Body").unwrap();
            let item = plan.contract.message("demo.Item").unwrap();
            let beta = plan.contract.message("demo.Beta").unwrap();
            let field_id = |message: &jiesheng_core::contract::ContractMessage, name: &str| {
                message
                    .fields
                    .iter()
                    .find(|field| field.name == name)
                    .unwrap()
                    .id
            };
            let (kind, flags, extra, items, end, echo) = (
                field_id(packet, "kind"),
                field_id(packet, "flags"),
                field_id(packet, "extra"),
                field_id(body_message, "items"),
                field_id(body_message, "end"),
                field_id(packet, "echo"),
            );
            let (alpha, beta_value) = (field_id(item, "alpha"), field_id(beta, "value"));
            let make_alpha = |value: u8| {
                let mut fields = FieldMap::default();
                fields.insert(alpha, Presence::Present(Value::Bytes(vec![value])));
                Value::Message {
                    message_id: item.id,
                    fields,
                }
            };
            let make_beta = |value: u8| {
                let mut beta_fields = FieldMap::default();
                beta_fields.insert(
                    beta_value,
                    Presence::Present(Value::uint(8, u64::from(value)).unwrap()),
                );
                Value::Message {
                    message_id: item.id,
                    fields: beta_fields,
                }
            };
            let mut input = EncodeInput::new();
            input.insert(kind, Value::uint(3, 5).unwrap());
            input.insert(flags, Value::uint(5, 3).unwrap());
            input.insert(extra, Value::uint(8, 0).unwrap());
            input.insert(
                items,
                Value::repeated(items, vec![make_alpha(0x41), make_beta(0)]),
            );
            input.insert(end, Value::uint(8, 255).unwrap());
            input.insert(echo, Value::uint(8, 5).unwrap());
            let base = roomy_call(bytes.len());
            let run = |prefix: u64, rem_steps: u64, rem_out: u64| {
                let mut l = base;
                l.set(Dimension::EvaluationSteps, prefix + rem_steps);
                l.set(Dimension::OutputOctetsWritten, rem_out);
                encode_plan(&plan, &input, l)
            };
            // The measured twelve-octet body plus its mask reserve 24 logical
            // bytes after the 36-step paid measurement prefix. The retained
            // one-octet alpha payload adds one live/cumulative logical byte.
            let full = encode_plan(&plan, &input, roomy_call(bytes.len())).unwrap();
            assert_eq!(
                full.bytes,
                vec![
                    0xA3, 0x00, 0x08, 0x02, 0x01, 0x01, 0x41, 0x02, 0x01, 0x00, 0xFF, 0x05
                ]
            );
            assert_eq!(full.budget.usage().get(Dimension::OutputOctetsWritten), 12);
            assert_eq!(
                full.budget.usage().get(Dimension::CumulativeAllocatedBytes),
                4_224 + 16 * 64 + 24 + 1
            );
            assert_eq!(full.budget.usage().get(Dimension::EvaluationSteps), 137);

            let case = |rem_steps: u64, rem_out: u64| run(36, rem_steps, rem_out).unwrap_err();

            // (1,0): the root C2 token read is paid; the kind C1 read at bit
            // zero is the first refusal on steps before any output write.
            let error = case(1, 0);
            assert_eq!(error.code, Code::ResourceExhausted);
            assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
            assert_eq!(error.bit, Some(BitOffset(0)));
            assert_eq!(error.path, "demo.Packet.kind");
            assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 37);
            assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);

            // (3,0): root, kind and flags tokens all succeed. The atomic group
            // at bit zero reports output before steps under the frozen order.
            let error = case(3, 0);
            assert_eq!(error.code, Code::ResourceExhausted);
            assert_eq!(error.dimension, Some(Dimension::OutputOctetsWritten));
            assert_eq!(error.bit, Some(BitOffset(0)));
            assert_eq!(error.path, "demo.Packet.kind");
            assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 39);
            assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);

            // (10,1): the three tokens leave seven steps. The group has enough
            // output allowance but eight required steps, so steps refuse and
            // the output ledger remains untouched.
            let error = case(10, 1);
            assert_eq!(error.code, Code::ResourceExhausted);
            assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
            assert_eq!(error.bit, Some(BitOffset(0)));
            assert_eq!(error.path, "demo.Packet.kind");
            assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 39);
            assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);

            // (11,1): the atomic group pays eight steps and stages only A3 in
            // the private writer. The next token read refuses at bit eight;
            // the staged octet is never published on the failed call.
            let error = case(11, 1);
            assert_eq!(error.code, Code::ResourceExhausted);
            assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
            assert_eq!(error.bit, Some(BitOffset(8)));
            assert_eq!(error.path, "demo.Packet.extra");
            assert_eq!(error.budget.usage().get(Dimension::EvaluationSteps), 47);
            assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 1);
        })
        .unwrap()
        .join()
        .unwrap();
}

#[test]
fn c11_peek_dispatch_inverse_aliases_share_entry_and_forward_check() {
    let source = r#"syntax = "proto3";
package pddalias;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { PEEK: { OFFSET: 0 WIDTH: 8 } } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pddalias.A" }
    ROW: { ID: "a_alias" KEY: 2 ENTRY: ".pddalias.A" }
    ROW: { ID: "b" KEY: 3 ENTRY: ".pddalias.B" }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
message B {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let a = plan.contract.message("pddalias.A").unwrap();
    let b = plan.contract.message("pddalias.B").unwrap();
    let (a_kind, a_value) = (a.fields[0].id, a.fields[1].id);
    let (b_kind, b_value) = (b.fields[0].id, b.fields[1].id);
    let limits = roomy_call(bytes.len());

    for (wire, message, kind, value) in [
        ([0x01, 0xAA], a, 1, 0xAA),
        ([0x02, 0xBB], a, 2, 0xBB),
        ([0x03, 0xCC], b, 3, 0xCC),
    ] {
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        let Value::Message { message_id, fields } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(*message_id, message.id);
        let (kind_field, value_field) = if message.id == a.id {
            (a_kind, a_value)
        } else {
            (b_kind, b_value)
        };
        assert_eq!(
            fields.get(kind_field),
            Some(&Presence::Present(Value::uint(8, kind).unwrap()))
        );
        assert_eq!(
            fields.get(value_field),
            Some(&Presence::Present(Value::uint(8, value).unwrap()))
        );
    }

    for (message, kind_field, value_field, wire) in [
        (a, a_kind, a_value, vec![0x01, 0xAA]),
        (a, a_kind, a_value, vec![0x02, 0xBB]),
        (b, b_kind, b_value, vec![0x03, 0xCC]),
    ] {
        let mut input = EncodeInput::new();
        input.insert(kind_field, Value::uint(8, u64::from(wire[0])).unwrap());
        input.insert(value_field, Value::uint(8, u64::from(wire[1])).unwrap());
        input.set_entry(message.id);
        let encoded = encode_plan(&plan, &input, limits).unwrap();
        assert_eq!(encoded.bytes, wire);
    }

    let mut wrong_alias_key = EncodeInput::new();
    wrong_alias_key.insert(a_kind, Value::uint(8, 4).unwrap());
    wrong_alias_key.insert(a_value, Value::uint(8, 0xAA).unwrap());
    wrong_alias_key.set_entry(a.id);
    let error = encode_plan(&plan, &wrong_alias_key, limits).unwrap_err();
    assert_eq!(error.code, Code::InvalidStructuredValue);
    assert_eq!(error.path, "profile.DISPATCH.ENTRY");

    let incompatible = source.replace(
        r#"ROW: { ID: "a_alias" KEY: 2 ENTRY: ".pddalias.A" }"#,
        r#"ROW: { ID: "a_alias" KEY: 2 ENTRY: ".pddalias.A" FRAME: { PREFIX_BITS: 8 } }"#,
    );
    assert_ne!(incompatible, source);
    let incompatible_bytes = compile_authoring(&incompatible);
    let error = PlanStore::default()
        .load(
            "dispatch-incompatible-alias.pb",
            &incompatible_bytes,
            roomy_limits(incompatible_bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::ContradictoryOption);
    assert_eq!(error.path, "profile.DISPATCH.ENTRY[.pddalias.A]");
}

#[test]
fn encode_measurement_retains_variable_payload_once_and_denies_atomically() {
    let source = r#"syntax = "proto3";
package pvarstor;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pvarstor.BytesBox" };
message BytesBox {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [
    (codec.OCTET_STRING).SIZE.RANGE = { MIN: 1 MAX: 4 },
    (codec.FRAME) = { PREFIX_BITS: 8 }
  ];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let message = plan.contract.message("pvarstor.BytesBox").unwrap();
    let payload = message.fields[0].id;
    let limits = roomy_call(bytes.len());
    let mut input = EncodeInput::new();
    input.insert(payload, Value::bytes_value(vec![0xAA, 0xBB]));
    let encoded = encode_plan(&plan, &input, limits).unwrap();
    assert_eq!(encoded.bytes, vec![0x02, 0xAA, 0xBB]);
    assert_eq!(
        encoded
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_224 + 2 * 64 + 2 + 6
    );
    assert_eq!(encoded.budget.live().get(Dimension::PeakLiveBytes), 0);
    assert_eq!(
        encoded.budget.high_water().get(Dimension::PeakLiveBytes),
        4_224 + 2 * 64 + 2 + 6
    );

    let mut short = limits;
    short.set(Dimension::CumulativeAllocatedBytes, 4_224 + 1);
    let error = encode_plan(&plan, &input, short).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::CumulativeAllocatedBytes));
    assert_eq!(
        error
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_224
    );
    assert_eq!(error.budget.usage().get(Dimension::OutputOctetsWritten), 0);
}

#[test]
fn c11_peek_dispatch_otherwise_alias_and_ref_boundary() {
    let source = r#"syntax = "proto3";
package pddothalias;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  DISPATCH: { TABLE: "entries" KEY: { PEEK: { OFFSET: 0 WIDTH: 8 } } }
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "a" KEY: 1 ENTRY: ".pddothalias.A" }
    ROW: { ID: "fallback" OTHERWISE: true ENTRY: ".pddothalias.A" }
  }
};
message A {
  option (codec.SEQUENCE) = true;
  uint32 kind = 1 [(codec.BITS) = 8];
  uint32 value = 2 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let a = plan.contract.message("pddothalias.A").unwrap();
    let (kind, value) = (a.fields[0].id, a.fields[1].id);
    let limits = roomy_call(bytes.len());
    for (wire, kind_value, value_byte) in [([0x01, 0xAA], 1, 0xAA), ([0x09, 0x99], 9, 0x99)] {
        let decoded = decode_plan(&plan, &wire, limits).unwrap();
        let Value::Message { message_id, fields } = &decoded.value else {
            panic!("message expected");
        };
        assert_eq!(*message_id, a.id);
        assert_eq!(
            fields.get(kind),
            Some(&Presence::Present(Value::uint(8, kind_value).unwrap()))
        );
        assert_eq!(
            fields.get(value),
            Some(&Presence::Present(Value::uint(8, value_byte).unwrap()))
        );
        let mut input = EncodeInput::new();
        input.insert(kind, Value::uint(8, kind_value).unwrap());
        input.insert(value, Value::uint(8, value_byte).unwrap());
        input.set_entry(a.id);
        assert_eq!(encode_plan(&plan, &input, limits).unwrap().bytes, wire);
    }

    let ref_dispatch = source.replace(
        r#"DISPATCH: { TABLE: "entries" KEY: { PEEK: { OFFSET: 0 WIDTH: 8 } } }"#,
        r#"DISPATCH: { TABLE: "entries" KEY: { REF: "kind" } }"#,
    );
    assert_ne!(ref_dispatch, source);
    let ref_bytes = compile_authoring(&ref_dispatch);
    let error = PlanStore::default()
        .load(
            "dispatch-ref-evidence.pb",
            &ref_bytes,
            roomy_limits(ref_bytes.len()),
            DescriptorLimits::default(),
        )
        .unwrap_err();
    assert_eq!(error.code, Code::UnsupportedRequiredConstruct);
    assert_eq!(error.path, "profile.DISPATCH.KEY");
}

#[test]
fn decode_retains_variable_payload_bytes_and_denies_atomically() {
    let source = r#"syntax = "proto3";
package pvardec;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".pvardec.BytesBox" };
message BytesBox {
  option (codec.SEQUENCE) = true;
  bytes payload = 1 [
    (codec.OCTET_STRING).SIZE.RANGE = { MIN: 1 MAX: 4 },
    (codec.FRAME) = { PREFIX_BITS: 8 }
  ];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let limits = roomy_call(bytes.len());
    let decoded = decode_plan(&plan, &[0x02, 0xAA, 0xBB], limits).unwrap();
    assert_eq!(decoded.end, BitOffset(24));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    let payload = plan.contract.message("pvardec.BytesBox").unwrap().fields[0].id;
    assert_eq!(
        fields.get(payload),
        Some(&Presence::Present(Value::bytes_value(vec![0xAA, 0xBB])))
    );
    assert_eq!(
        decoded
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_224 + 2
    );
    assert_eq!(
        decoded.budget.high_water().get(Dimension::PeakLiveBytes),
        4_224 + 2
    );
    assert_eq!(decoded.budget.live().get(Dimension::PeakLiveBytes), 0);

    let mut short = limits;
    short.set(Dimension::CumulativeAllocatedBytes, 4_224 + 1);
    let error = decode_plan(&plan, &[0x02, 0xAA, 0xBB], short).unwrap_err();
    assert_eq!(error.code, Code::ResourceExhausted);
    assert_eq!(error.dimension, Some(Dimension::CumulativeAllocatedBytes));
    assert_eq!(
        error
            .budget
            .usage()
            .get(Dimension::CumulativeAllocatedBytes),
        4_224
    );
}

#[test]
fn c6_skip_on_check_rolls_back_match_witness_before_retry() {
    let source = r#"syntax = "proto3";
package pskipw;
import "core/options.proto";
option (codec.PROFILE) = {
  VERSION: "RC1"
  ROOT: ".pskipw.Body"
  SET: {
    NAME: "entries" WIDTH: 8
    ROW: { ID: "alpha" KEY: 1 MEMBER: 2 FRAME: { PREFIX_BITS: 8 } }
    ROW: { ID: "taint" KEY: 4 MEMBER: 4 FRAME: { PREFIX_BITS: 8 }
           SKIP_ON_CHECK: "two" }
    ROW: { ID: "other" OTHERWISE: true ACTION: SKIP FRAME: { PREFIX_BITS: 8 } }
  }
};
message Body {
  option (codec.SEQUENCE) = true;
  repeated Item items = 1 [
    (codec.SEQUENCE_OF) = { COUNT: { PREFIX_BITS: 8 } MAX_PHYSICAL: 8 }
  ];
  uint32 end = 2 [(codec.BITS) = 8, (codec.INTEGER).UNSIGNED_VALUE = 255];
}
message Item {
  oneof body {
    option (codec.CHOICE) = { TABLE: "entries" PREFIX_BITS: 8 };
    bytes alpha = 2 [(codec.OCTET_STRING).SIZE.RANGE = { MIN: 0 MAX: 3 }];
    Tainted taint = 4 [(codec.FRAME) = { PREFIX_BITS: 8 }];
  }
}
message Tainted {
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "two"
    TEST_EXPR: {
      OP: EQ
      ARG: {
        MATCH: {
          PATH: "entries[]"
          TEST: { OP: EQ ARG: { REF: "value" } ARG: { U: 1 } }
          CAP: 2
        }
      }
      ARG: { U: 3 }
    }
  };
  repeated Entry entries = 1 [
    (codec.FRAME) = { FIXED: 8 UNIT: BITS },
    (codec.SEQUENCE_OF) = { COUNT: { FIXED: 2 } MAX_PHYSICAL: 2 }
  ];
}
message Entry {
  option (codec.SEQUENCE) = true;
  uint32 value = 1 [(codec.BITS) = 8];
}
"#;
    let (bytes, plan) = authoring_plan(source);
    let body = plan.contract.message("pskipw.Body").unwrap();
    let items_field = body.fields[0].id;
    let item = plan.contract.message("pskipw.Item").unwrap();
    let (alpha_field, taint_field) = (item.fields[0].id, item.fields[1].id);
    let limits = roomy_call(bytes.len());

    // The tainted item reaches MATCH threshold 2, acquires a witness, then
    // fails its exit check and is locally skipped. The alpha item is kept.
    let wire = [0x02, 0x04, 0x03, 0x02, 0x01, 0x01, 0x01, 0x01, 0x41, 0xFF];
    let decoded = decode_plan(&plan, &wire, limits).unwrap();
    assert_eq!(decoded.end, BitOffset(80));
    let Value::Message { fields, .. } = &decoded.value else {
        panic!("message expected");
    };
    let Some(Presence::Present(Value::Repeated { items, .. })) = fields.get(items_field) else {
        panic!("list expected");
    };
    assert_eq!(items.len(), 1);
    let Value::Message {
        fields: item_fields,
        ..
    } = &items[0]
    else {
        panic!("item expected");
    };
    assert_eq!(
        item_fields.get(alpha_field),
        Some(&Presence::Present(Value::Bytes(vec![0x41])))
    );
    assert_eq!(item_fields.get(taint_field), None);
    assert_eq!(decoded.budget.live().get(Dimension::PeakLiveBytes), 0);

    // With the check passing, encode measures the variable arm first and then
    // writes the outer row length (3 octets = inner prefix + 16-bit body).
    let passing_source = source.replace("      ARG: { U: 3 }", "      ARG: { U: 2 }");
    assert_ne!(passing_source, source);
    let (passing_bytes, passing_plan) = authoring_plan(&passing_source);
    let passing_body = passing_plan.contract.message("pskipw.Body").unwrap();
    let passing_item = passing_plan.contract.message("pskipw.Item").unwrap();
    let passing_tainted = passing_plan.contract.message("pskipw.Tainted").unwrap();
    let passing_entry = passing_plan.contract.message("pskipw.Entry").unwrap();
    let passing_items = passing_body.fields[0].id;
    let passing_end = passing_body.fields[1].id;
    let passing_entries = passing_tainted.fields[0].id;
    let passing_entry_value = passing_entry.fields[0].id;
    let mut entries = Vec::new();
    for value in [1u64, 1] {
        let mut entry_fields = FieldMap::default();
        entry_fields.insert(
            passing_entry_value,
            Presence::Present(Value::uint(8, value).unwrap()),
        );
        entries.push(Value::Message {
            message_id: passing_entry.id,
            fields: entry_fields,
        });
    }
    let mut item_fields = FieldMap::default();
    item_fields.insert(
        passing_entries,
        Presence::Present(Value::repeated(passing_entries, entries)),
    );
    let mut input = EncodeInput::new();
    input.insert(
        passing_items,
        Value::repeated(
            passing_items,
            vec![Value::Message {
                message_id: passing_item.id,
                fields: item_fields,
            }],
        ),
    );
    input.insert(passing_end, Value::uint(8, 255).unwrap());
    let encoded = encode_plan(&passing_plan, &input, roomy_call(passing_bytes.len())).unwrap();
    assert_eq!(
        encoded.bytes,
        vec![0x01, 0x04, 0x03, 0x02, 0x01, 0x01, 0xFF]
    );
}
