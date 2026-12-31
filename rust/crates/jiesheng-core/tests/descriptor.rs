//! Reader D structural checks against protoc 37.1 output from pinned sources.
//!
//! Complete read diagnostics stay inline on the allocation-free failure path.
#![allow(clippy::result_large_err)]
use jiesheng_core::budget::{Dimension, Limits};
use jiesheng_core::descriptor::{
    DescriptorGeneration, DescriptorLimits, FieldKind, FileDescriptor, Label, MessageDescriptor,
    PresenceKind, Syntax, read_descriptor,
};
use jiesheng_core::error::{Code, Phase};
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
