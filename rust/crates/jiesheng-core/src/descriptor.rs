//! Checked, allocation-indexed reading of a serialized `FileDescriptorSet`.
//!
//! The reader is Reader D's raw stage: it preserves artifact byte spans for
//! files, declarations and option envelopes, resolves descriptor features and
//! presence, and never consults an ambient descriptor pool. Custom options are
//! retained as ordered raw occurrences with their field number, wire type,
//! key span and value span. Typed resolution of those occurrences against a
//! pinned catalog is a later contract stage and must reuse these spans.
//!
//! Read errors stay inline because the first refused byte must not allocate.
#![allow(clippy::result_large_err)]

use crate::budget::{Budget, BudgetFailure, Demand, Dimension, Limits};
use crate::error::{Code, Phase};
use std::cell::Cell;

/// Structural ceilings from `repository-architecture.md` B-F3.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct DescriptorLimits {
    pub files: u64,
    pub import_depth: u64,
    pub message_depth: u64,
    pub reference_edges: u64,
    pub option_occurrences: u64,
}

impl Default for DescriptorLimits {
    fn default() -> Self {
        Self {
            files: 512,
            import_depth: 64,
            message_depth: 64,
            reference_edges: 1_048_576,
            option_occurrences: 1_048_576,
        }
    }
}

/// Half-open byte range in the artifact.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Ord, PartialOrd)]
pub struct Span {
    pub start: u64,
    pub end: u64,
}

impl Span {
    pub const fn len(self) -> u64 {
        self.end - self.start
    }

    pub const fn is_empty(self) -> bool {
        self.start == self.end
    }
}

/// Whether a failure came from malformed reader input, a rejected source
/// contract, or an exhausted resource allowance.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Origin {
    Reader,
    Source,
    Resource,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct DescriptorError {
    pub code: Code,
    pub origin: Origin,
    pub phase: Phase,
    pub artifact: String,
    pub path: String,
    pub byte_offset: Option<u64>,
    pub dimension: Option<Dimension>,
    pub budget: Budget,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct RawOccurrence {
    pub number: u32,
    pub wire_type: u8,
    pub span: Span,
}

/// One option field occurrence. The encoded value, including its length
/// prefix for wire type 2, is exactly `[value_span.start, value_span.end)`.
#[derive(Clone, Debug, Eq, PartialEq)]
pub struct OptionOccurrence {
    pub number: u32,
    pub wire_type: u8,
    pub key_span: Span,
    pub value_span: Span,
    pub path: String,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum FieldPresence {
    Explicit,
    Implicit,
    LegacyRequired,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum EnumType {
    Open,
    Closed,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum RepeatedFieldEncoding {
    Packed,
    Expanded,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Utf8Validation {
    Verify,
    None,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum MessageEncoding {
    LengthPrefixed,
    Delimited,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum JsonFormat {
    Allow,
    LegacyBestEffort,
}

/// Explicit descriptors from `google.protobuf.FeatureSet`, with inheritance
/// kept separate from the effective value.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct FeatureSet {
    pub field_presence: Option<FieldPresence>,
    pub enum_type: Option<EnumType>,
    pub repeated_field_encoding: Option<RepeatedFieldEncoding>,
    pub utf8_validation: Option<Utf8Validation>,
    pub message_encoding: Option<MessageEncoding>,
    pub json_format: Option<JsonFormat>,
    pub enforce_naming_style: Option<u32>,
    pub default_symbol_visibility: Option<u32>,
}

impl FeatureSet {
    fn overlay(self, child: Self) -> Self {
        Self {
            field_presence: child.field_presence.or(self.field_presence),
            enum_type: child.enum_type.or(self.enum_type),
            repeated_field_encoding: child
                .repeated_field_encoding
                .or(self.repeated_field_encoding),
            utf8_validation: child.utf8_validation.or(self.utf8_validation),
            message_encoding: child.message_encoding.or(self.message_encoding),
            json_format: child.json_format.or(self.json_format),
            enforce_naming_style: child.enforce_naming_style.or(self.enforce_naming_style),
            default_symbol_visibility: child
                .default_symbol_visibility
                .or(self.default_symbol_visibility),
        }
    }
}

#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct OptionsBag {
    pub raw: Option<Span>,
    pub features: FeatureSet,
    pub occurrences: Vec<OptionOccurrence>,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Syntax {
    Proto2,
    Proto3,
    Editions(u64),
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum PresenceKind {
    Explicit,
    Implicit,
    LegacyRequired,
    Repeated,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Label {
    Optional,
    Required,
    Repeated,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum FieldKind {
    Double,
    Float,
    Int64,
    Uint64,
    Int32,
    Fixed64,
    Fixed32,
    Bool,
    String,
    Group,
    Message,
    Bytes,
    Uint32,
    Enum,
    Sfixed32,
    Sfixed64,
    Sint32,
    Sint64,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct FieldDescriptor {
    pub name: String,
    pub full_name: String,
    pub json_name: Option<String>,
    pub number: i32,
    pub label: Label,
    pub kind: FieldKind,
    pub type_name: Option<String>,
    pub extendee: Option<String>,
    pub oneof_index: Option<i32>,
    pub real_oneof: Option<i32>,
    pub proto3_optional: bool,
    pub default_value: Option<String>,
    pub options: OptionsBag,
    pub effective_features: FeatureSet,
    pub presence: PresenceKind,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct OneofDescriptor {
    pub name: String,
    pub options: OptionsBag,
    pub synthetic: bool,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct EnumValueDescriptor {
    pub name: String,
    pub number: i32,
    pub options: OptionsBag,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct EnumDescriptor {
    pub name: String,
    pub full_name: String,
    pub values: Vec<EnumValueDescriptor>,
    pub options: OptionsBag,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct MethodDescriptor {
    pub name: String,
    pub input_type: String,
    pub output_type: String,
    pub client_streaming: bool,
    pub server_streaming: bool,
    pub options: OptionsBag,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ServiceDescriptor {
    pub name: String,
    pub methods: Vec<MethodDescriptor>,
    pub options: OptionsBag,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct MessageDescriptor {
    pub name: String,
    pub full_name: String,
    pub fields: Vec<FieldDescriptor>,
    pub oneofs: Vec<OneofDescriptor>,
    pub nested_messages: Vec<MessageDescriptor>,
    pub nested_enums: Vec<EnumDescriptor>,
    pub extensions: Vec<FieldDescriptor>,
    pub options: OptionsBag,
    pub effective_features: FeatureSet,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct FileDescriptor {
    pub name: String,
    pub package: String,
    pub syntax: Syntax,
    pub dependencies: Vec<String>,
    pub public_dependencies: Vec<i32>,
    pub weak_dependencies: Vec<i32>,
    pub option_dependencies: Vec<String>,
    pub messages: Vec<MessageDescriptor>,
    pub enums: Vec<EnumDescriptor>,
    pub services: Vec<ServiceDescriptor>,
    pub extensions: Vec<FieldDescriptor>,
    pub options: OptionsBag,
    pub effective_features: FeatureSet,
    pub has_source_code_info: bool,
    pub span: Span,
}

#[derive(Clone, Debug)]
pub struct DescriptorSet {
    pub artifact: String,
    pub bytes: Vec<u8>,
    pub files: Vec<FileDescriptor>,
    pub budget: Budget,
    pub limits: DescriptorLimits,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ImportClosure {
    pub root: String,
    /// Root first, then each dependency in declared depth-first order.
    pub files: Vec<String>,
}

impl DescriptorSet {
    pub fn raw(&self, span: Span) -> Option<&[u8]> {
        let start = usize::try_from(span.start).ok()?;
        let end = usize::try_from(span.end).ok()?;
        self.bytes.get(start..end)
    }

    pub fn file(&self, name: &str) -> Option<&FileDescriptor> {
        self.files.iter().find(|file| file.name == name)
    }

    /// Resolve the root's import closure using declared order. Missing
    /// imports, cycles and an exceeded import depth are source rejections.
    pub fn import_closure(&self, root: &str) -> Result<ImportClosure, DescriptorError> {
        if self.file(root).is_none() {
            return Err(self.error(
                Code::InvalidSource,
                Origin::Source,
                Phase::Resolve,
                format!("file[{root}]"),
                None,
            ));
        }
        let mut stack = Vec::new();
        let mut seen = Vec::new();
        let mut order = Vec::new();
        self.visit_import(root, 0, &mut stack, &mut seen, &mut order)?;
        Ok(ImportClosure {
            root: root.to_string(),
            files: order,
        })
    }

    fn visit_import(
        &self,
        name: &str,
        depth: u64,
        stack: &mut Vec<String>,
        seen: &mut Vec<String>,
        order: &mut Vec<String>,
    ) -> Result<(), DescriptorError> {
        if depth > self.limits.import_depth {
            return Err(self.error(
                Code::UnsupportedRequiredConstruct,
                Origin::Source,
                Phase::Resolve,
                format!("import[{name}]"),
                None,
            ));
        }
        let file = self.file(name).ok_or_else(|| {
            self.error(
                Code::InvalidSource,
                Origin::Source,
                Phase::Resolve,
                format!("file[{name}]"),
                None,
            )
        })?;
        if stack.iter().any(|entry| entry == name) {
            return Err(self.error(
                Code::InvalidSource,
                Origin::Source,
                Phase::Resolve,
                format!("file[{name}]"),
                None,
            ));
        }
        if seen.iter().any(|entry| entry == name) {
            return Ok(());
        }
        seen.push(name.to_string());
        order.push(name.to_string());
        stack.push(name.to_string());
        for (index, dependency) in file.dependencies.iter().enumerate() {
            if !self
                .files
                .iter()
                .any(|candidate| candidate.name == *dependency)
            {
                return Err(self.error(
                    Code::InvalidSource,
                    Origin::Source,
                    Phase::Resolve,
                    format!("file[{name}].dependency[{index}]"),
                    None,
                ));
            }
            self.visit_import(dependency, depth + 1, stack, seen, order)?;
        }
        stack.pop();
        Ok(())
    }

    fn error(
        &self,
        code: Code,
        origin: Origin,
        phase: Phase,
        path: impl Into<String>,
        byte_offset: Option<u64>,
    ) -> DescriptorError {
        DescriptorError {
            code,
            origin,
            phase,
            artifact: self.artifact.clone(),
            path: path.into(),
            byte_offset,
            dimension: None,
            budget: self.budget,
        }
    }
}

/// A descriptor generation holder. A failed replacement leaves the current
/// generation untouched and publishes nothing.
#[derive(Clone, Debug, Default)]
pub struct DescriptorGeneration {
    current: Option<DescriptorSet>,
}

impl DescriptorGeneration {
    pub fn current(&self) -> Option<&DescriptorSet> {
        self.current.as_ref()
    }

    pub fn replace(
        &mut self,
        candidate: Result<DescriptorSet, DescriptorError>,
    ) -> Result<(), DescriptorError> {
        match candidate {
            Ok(set) => {
                self.current = Some(set);
                Ok(())
            }
            Err(error) => Err(error),
        }
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum WireErrorKind {
    Truncated,
    Varint,
    Tag,
    WireType,
    Group,
}

#[derive(Clone, Copy, Debug)]
struct WireError {
    kind: WireErrorKind,
    offset: u64,
}

#[derive(Clone, Copy, Debug)]
struct WireField<'a> {
    number: u32,
    wire_type: u8,
    key_span: Span,
    value_span: Span,
    varint: Option<u64>,
    bytes: Option<&'a [u8]>,
    fixed32: Option<[u8; 4]>,
    fixed64: Option<[u8; 8]>,
}

struct Wire<'a> {
    data: &'a [u8],
    pos: usize,
    base: u64,
}

impl<'a> Wire<'a> {
    fn new(data: &'a [u8], base: u64) -> Self {
        Self { data, pos: 0, base }
    }

    fn varint(&mut self) -> Result<u64, WireError> {
        let start = self.pos;
        let mut value = 0u64;
        for index in 0..10u32 {
            let byte = *self.data.get(self.pos).ok_or(WireError {
                kind: WireErrorKind::Truncated,
                offset: self.base + self.pos as u64,
            })?;
            self.pos += 1;
            if index == 9 && byte > 1 {
                return Err(WireError {
                    kind: WireErrorKind::Varint,
                    offset: self.base + start as u64,
                });
            }
            value |= u64::from(byte & 0x7F) << (7 * index);
            if byte & 0x80 == 0 {
                return Ok(value);
            }
        }
        Err(WireError {
            kind: WireErrorKind::Varint,
            offset: self.base + start as u64,
        })
    }

    fn next(&mut self) -> Result<Option<WireField<'a>>, WireError> {
        if self.pos == self.data.len() {
            return Ok(None);
        }
        let key_start = self.pos;
        let key = self.varint()?;
        let key_end = self.pos;
        let field_number = key >> 3;
        let wire_type = (key & 0x07) as u8;
        if field_number == 0 || field_number > u64::from(u32::MAX) {
            return Err(WireError {
                kind: WireErrorKind::Tag,
                offset: self.base + key_start as u64,
            });
        }
        let value_start = self.pos;
        let mut field = WireField {
            number: field_number as u32,
            wire_type,
            key_span: Span {
                start: self.base + key_start as u64,
                end: self.base + key_end as u64,
            },
            value_span: Span {
                start: self.base + value_start as u64,
                end: self.base + value_start as u64,
            },
            varint: None,
            bytes: None,
            fixed32: None,
            fixed64: None,
        };
        match wire_type {
            0 => field.varint = Some(self.varint()?),
            1 => {
                let end = self.pos.checked_add(8).ok_or(WireError {
                    kind: WireErrorKind::Truncated,
                    offset: self.base + self.pos as u64,
                })?;
                let bytes = self.data.get(self.pos..end).ok_or(WireError {
                    kind: WireErrorKind::Truncated,
                    offset: self.base + self.pos as u64,
                })?;
                let mut value = [0u8; 8];
                value.copy_from_slice(bytes);
                field.fixed64 = Some(value);
                self.pos = end;
            }
            2 => {
                let length = self.varint()?;
                // The payload begins after the length prefix. key_span and
                // value_span together still delimit the whole occurrence; the
                // length prefix lies between them.
                field.value_span.start = self.base + self.pos as u64;
                let length = usize::try_from(length).map_err(|_| WireError {
                    kind: WireErrorKind::Truncated,
                    offset: self.base + value_start as u64,
                })?;
                let end = self.pos.checked_add(length).ok_or(WireError {
                    kind: WireErrorKind::Truncated,
                    offset: self.base + value_start as u64,
                })?;
                field.bytes = Some(self.data.get(self.pos..end).ok_or(WireError {
                    kind: WireErrorKind::Truncated,
                    offset: self.base + value_start as u64,
                })?);
                self.pos = end;
            }
            5 => {
                let end = self.pos.checked_add(4).ok_or(WireError {
                    kind: WireErrorKind::Truncated,
                    offset: self.base + self.pos as u64,
                })?;
                let bytes = self.data.get(self.pos..end).ok_or(WireError {
                    kind: WireErrorKind::Truncated,
                    offset: self.base + self.pos as u64,
                })?;
                let mut value = [0u8; 4];
                value.copy_from_slice(bytes);
                field.fixed32 = Some(value);
                self.pos = end;
            }
            3 | 4 => {
                return Err(WireError {
                    kind: WireErrorKind::Group,
                    offset: self.base + key_start as u64,
                });
            }
            _ => {
                return Err(WireError {
                    kind: WireErrorKind::WireType,
                    offset: self.base + key_start as u64,
                });
            }
        }
        field.value_span.end = self.base + self.pos as u64;
        Ok(Some(field))
    }
}

struct Parse<'a> {
    artifact: &'a str,
    data: &'a [u8],
    limits: DescriptorLimits,
    budget: Budget,
    option_occurrences: Cell<u64>,
    references: Cell<u64>,
}

fn budget_failure_code(
    failure: BudgetFailure,
    bit: Option<u64>,
) -> (Code, Option<Dimension>, Option<u64>) {
    match failure {
        BudgetFailure::Exhausted(dimension) => (Code::ResourceExhausted, Some(dimension), bit),
        BudgetFailure::Invariant(_) => (Code::InternalInvariantViolation, None, bit),
    }
}

fn demand_entry() -> Option<Demand> {
    Demand::ZERO
        .add(Dimension::EvaluationSteps, 1)
        .ok()?
        .add(Dimension::CumulativeAllocatedBytes, 4_096)
        .ok()?
        .add(Dimension::PeakLiveBytes, 4_096)
        .ok()
}

fn demand_byte() -> Option<Demand> {
    Demand::ZERO
        .add(Dimension::DescriptorBytesScanned, 1)
        .ok()?
        .add(Dimension::EvaluationSteps, 1)
        .ok()?
        .add(Dimension::CumulativeAllocatedBytes, 1)
        .ok()?
        .add(Dimension::PeakLiveBytes, 1)
        .ok()
}

fn resource_error(
    artifact: &str,
    budget: Budget,
    failure: BudgetFailure,
    byte_offset: Option<u64>,
) -> DescriptorError {
    let (code, dimension, offset) = budget_failure_code(failure, byte_offset);
    DescriptorError {
        code,
        origin: Origin::Resource,
        phase: Phase::Index,
        artifact: artifact.to_string(),
        path: "artifact".to_string(),
        byte_offset: offset,
        dimension,
        budget,
    }
}

/// Read a serialized `FileDescriptorSet` with the Load read budget and the
/// structural ceilings. The entry event (one step and 4,096 scratch bytes)
/// is charged before the first descriptor byte; each byte then charges one
/// scanned byte, one step and one retained byte. Parsing the indexed copy
/// adds no further scan debit.
pub fn read_descriptor(
    artifact: &str,
    bytes: &[u8],
    resource: Limits,
    structural: DescriptorLimits,
) -> Result<DescriptorSet, DescriptorError> {
    let mut budget = Budget::new(resource);
    if let Some(entry) = demand_entry() {
        let reservation = match budget.precharge(entry) {
            Ok(reservation) => reservation,
            Err(failure) => return Err(resource_error(artifact, budget, failure, None)),
        };
        if let Err(failure) = budget.settle(reservation, entry) {
            return Err(resource_error(artifact, budget, failure, None));
        }
    }
    if let Some(byte) = demand_byte() {
        for index in 0..bytes.len() {
            let reservation = match budget.precharge(byte) {
                Ok(reservation) => reservation,
                Err(failure) => {
                    return Err(resource_error(
                        artifact,
                        budget,
                        failure,
                        Some(index as u64),
                    ));
                }
            };
            if let Err(failure) = budget.settle(reservation, byte) {
                return Err(resource_error(
                    artifact,
                    budget,
                    failure,
                    Some(index as u64),
                ));
            }
        }
    }
    let parser = Parse {
        artifact,
        data: bytes,
        limits: structural,
        budget,
        option_occurrences: Cell::new(0),
        references: Cell::new(0),
    };
    match parser.parse_set() {
        Ok(files) => {
            if u64::try_from(files.len()).unwrap_or(u64::MAX) > structural.files {
                let mut error = parser.error(
                    Code::UnsupportedRequiredConstruct,
                    Origin::Source,
                    Phase::Index,
                    "artifact",
                    None,
                );
                error.budget = budget;
                return Err(error);
            }
            Ok(DescriptorSet {
                artifact: artifact.to_string(),
                bytes: bytes.to_vec(),
                files,
                budget,
                limits: structural,
            })
        }
        Err(mut error) => {
            error.budget = budget;
            Err(error)
        }
    }
}

impl<'a> Parse<'a> {
    fn error(
        &self,
        code: Code,
        origin: Origin,
        phase: Phase,
        path: impl Into<String>,
        byte_offset: Option<u64>,
    ) -> DescriptorError {
        DescriptorError {
            code,
            origin,
            phase,
            artifact: self.artifact.to_string(),
            path: path.into(),
            byte_offset,
            dimension: None,
            budget: self.budget,
        }
    }

    fn wire_error(&self, error: WireError, path: &str) -> DescriptorError {
        let (code, origin) = match error.kind {
            WireErrorKind::Group => (Code::UnsupportedRequiredConstruct, Origin::Source),
            WireErrorKind::Truncated
            | WireErrorKind::Varint
            | WireErrorKind::Tag
            | WireErrorKind::WireType => (Code::InvalidSource, Origin::Reader),
        };
        self.error(code, origin, Phase::Index, path, Some(error.offset))
    }

    fn count_option(&self, path: &str, offset: u64) -> Result<(), DescriptorError> {
        let count = self.option_occurrences.get() + 1;
        if count > self.limits.option_occurrences {
            return Err(self.error(
                Code::UnsupportedRequiredConstruct,
                Origin::Source,
                Phase::Index,
                path,
                Some(offset),
            ));
        }
        self.option_occurrences.set(count);
        Ok(())
    }

    fn count_reference(&self, path: &str, offset: u64) -> Result<(), DescriptorError> {
        let count = self.references.get() + 1;
        if count > self.limits.reference_edges {
            return Err(self.error(
                Code::UnsupportedRequiredConstruct,
                Origin::Source,
                Phase::Index,
                path,
                Some(offset),
            ));
        }
        self.references.set(count);
        Ok(())
    }

    fn parse_set(&self) -> Result<Vec<FileDescriptor>, DescriptorError> {
        let mut wire = Wire::new(self.data, 0);
        let mut files = Vec::new();
        while let Some(field) = wire
            .next()
            .map_err(|error| self.wire_error(error, "artifact"))?
        {
            if field.number == 1 && field.wire_type == 2 {
                let bytes = field.bytes.ok_or_else(|| {
                    self.error(
                        Code::InvalidSource,
                        Origin::Reader,
                        Phase::Index,
                        "artifact.file",
                        Some(field.value_span.start),
                    )
                })?;
                let file = self.parse_file(bytes, field.value_span.start, files.len())?;
                files.push(file);
            } else {
                return Err(self.error(
                    Code::UnsupportedRequiredConstruct,
                    Origin::Source,
                    Phase::Index,
                    format!("artifact.field[{}]", field.number),
                    Some(field.key_span.start),
                ));
            }
        }
        Ok(files)
    }

    fn string<'b>(&self, field: &WireField<'b>, path: &str) -> Result<String, DescriptorError> {
        let bytes = field.bytes.ok_or_else(|| {
            self.error(
                Code::InvalidSource,
                Origin::Reader,
                Phase::Index,
                path,
                Some(field.key_span.start),
            )
        })?;
        std::str::from_utf8(bytes).map(str::to_string).map_err(|_| {
            self.error(
                Code::InvalidSource,
                Origin::Reader,
                Phase::Index,
                path,
                Some(field.value_span.start),
            )
        })
    }

    fn varint(&self, field: &WireField<'_>, path: &str) -> Result<u64, DescriptorError> {
        field.varint.ok_or_else(|| {
            self.error(
                Code::InvalidSource,
                Origin::Reader,
                Phase::Index,
                path,
                Some(field.key_span.start),
            )
        })
    }

    fn i32_varint(&self, field: &WireField<'_>, path: &str) -> Result<i32, DescriptorError> {
        let value = self.varint(field, path)?;
        i32::try_from(value as i64).map_err(|_| {
            self.error(
                Code::InvalidSource,
                Origin::Reader,
                Phase::Index,
                path,
                Some(field.value_span.start),
            )
        })
    }

    fn parse_file(
        &self,
        bytes: &'a [u8],
        base: u64,
        index: usize,
    ) -> Result<FileDescriptor, DescriptorError> {
        let path = format!("file[{index}]");
        let mut wire = Wire::new(bytes, base);
        let mut name = None;
        let mut package = String::new();
        let mut syntax = None;
        let mut edition = None;
        let mut dependencies = Vec::new();
        let mut public_dependencies = Vec::new();
        let mut weak_dependencies = Vec::new();
        let mut option_dependencies = Vec::new();
        let mut messages = Vec::new();
        let mut message_index = 0usize;
        let mut enums = Vec::new();
        let mut enum_index = 0usize;
        let mut services = Vec::new();
        let mut service_index = 0usize;
        let mut extensions = Vec::new();
        let mut extension_index = 0usize;
        let mut options = OptionsBag::default();
        let mut has_source_code_info = false;

        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, &path))? {
            match field.number {
                1 if field.wire_type == 2 => {
                    name = Some(self.string(&field, &format!("{path}.name"))?);
                }
                2 if field.wire_type == 2 => {
                    package = self.string(&field, &format!("{path}.package"))?;
                }
                3 if field.wire_type == 2 => {
                    let dependency = self.string(&field, &format!("{path}.dependency[{index}]"))?;
                    self.count_reference(&format!("{path}.dependency"), field.value_span.start)?;
                    dependencies.push(dependency);
                }
                4 if field.wire_type == 2 => {
                    let nested = field.bytes.unwrap_or(&[]);
                    messages.push(self.parse_message(
                        nested,
                        field.value_span.start,
                        &format!("{path}.message_type[{message_index}]"),
                        &package,
                        1,
                    )?);
                    message_index += 1;
                }
                5 if field.wire_type == 2 => {
                    let nested = field.bytes.unwrap_or(&[]);
                    enums.push(self.parse_enum(
                        nested,
                        field.value_span.start,
                        &format!("{path}.enum_type[{enum_index}]"),
                        &package,
                    )?);
                    enum_index += 1;
                }
                6 if field.wire_type == 2 => {
                    let nested = field.bytes.unwrap_or(&[]);
                    services.push(self.parse_service(
                        nested,
                        field.value_span.start,
                        &format!("{path}.service[{service_index}]"),
                    )?);
                    service_index += 1;
                }
                7 if field.wire_type == 2 => {
                    let nested = field.bytes.unwrap_or(&[]);
                    extensions.push(self.parse_field(
                        nested,
                        field.value_span.start,
                        &format!("{path}.extension[{extension_index}]"),
                        &package,
                    )?);
                    extension_index += 1;
                }
                8 if field.wire_type == 2 => {
                    options = self.parse_options(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        50,
                        &format!("{path}.options"),
                        &format!("{path}.options"),
                    )?;
                }
                9 if field.wire_type == 2 => {
                    has_source_code_info = true;
                }
                10 if field.wire_type == 0 => {
                    public_dependencies
                        .push(self.i32_varint(&field, &format!("{path}.public_dependency"))?);
                }
                11 if field.wire_type == 0 => {
                    weak_dependencies
                        .push(self.i32_varint(&field, &format!("{path}.weak_dependency"))?);
                }
                12 if field.wire_type == 2 => {
                    syntax = Some(self.string(&field, &format!("{path}.syntax"))?);
                }
                14 if field.wire_type == 0 => {
                    edition = Some(self.varint(&field, &format!("{path}.edition"))?);
                }
                15 if field.wire_type == 2 => {
                    option_dependencies
                        .push(self.string(&field, &format!("{path}.option_dependency"))?);
                }
                _ => {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field[{}]", field.number),
                        Some(field.key_span.start),
                    ));
                }
            }
        }
        let name = name.ok_or_else(|| {
            self.error(
                Code::InvalidSource,
                Origin::Source,
                Phase::Index,
                format!("{path}.name"),
                None,
            )
        })?;
        let syntax = match syntax.as_deref() {
            None | Some("proto2") => {
                if edition.is_some() {
                    return Err(self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.edition"),
                        None,
                    ));
                }
                Syntax::Proto2
            }
            Some("proto3") => {
                if edition.is_some() {
                    return Err(self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.edition"),
                        None,
                    ));
                }
                Syntax::Proto3
            }
            Some("editions") => {
                let edition = edition.ok_or_else(|| {
                    self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.edition"),
                        None,
                    )
                })?;
                if !matches!(edition, 1000 | 1001) {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.edition"),
                        None,
                    ));
                }
                Syntax::Editions(edition)
            }
            Some(_) => {
                return Err(self.error(
                    Code::InvalidSource,
                    Origin::Source,
                    Phase::Index,
                    format!("{path}.syntax"),
                    None,
                ));
            }
        };
        let defaults = feature_defaults(syntax);
        let effective_features = defaults.overlay(options.features);
        // Messages were parsed before the file features were known. Recompute
        // their effective features after the syntax/features are resolved.
        let mut effective_messages = messages;
        for message in &mut effective_messages {
            self.recompute_message_features(message, effective_features, syntax);
        }
        Ok(FileDescriptor {
            name,
            package,
            syntax,
            dependencies,
            public_dependencies,
            weak_dependencies,
            option_dependencies,
            messages: effective_messages,
            enums,
            services,
            extensions,
            options,
            effective_features,
            has_source_code_info,
            span: Span {
                start: base,
                end: base + bytes.len() as u64,
            },
        })
    }

    fn recompute_message_features(
        &self,
        message: &mut MessageDescriptor,
        parent: FeatureSet,
        syntax: Syntax,
    ) {
        let message_features = parent.overlay(message.options.features);
        message.effective_features = message_features;
        for field in &mut message.fields {
            field.effective_features = message_features.overlay(field.options.features);
            field.presence = resolve_presence(
                field.kind,
                field.label,
                field.proto3_optional,
                field.real_oneof,
                syntax,
                field.effective_features,
            );
        }
        for nested in &mut message.nested_messages {
            self.recompute_message_features(nested, message_features, syntax);
        }
    }

    fn parse_message(
        &self,
        bytes: &'a [u8],
        base: u64,
        path: &str,
        prefix: &str,
        depth: u64,
    ) -> Result<MessageDescriptor, DescriptorError> {
        if depth > self.limits.message_depth {
            return Err(self.error(
                Code::UnsupportedRequiredConstruct,
                Origin::Source,
                Phase::Index,
                path,
                Some(base),
            ));
        }
        let mut wire = Wire::new(bytes, base);
        let mut name = String::new();
        let mut fields = Vec::new();
        let mut oneofs = Vec::new();
        let mut nested_messages = Vec::new();
        let mut nested_enums = Vec::new();
        let mut extensions = Vec::new();
        let mut options = OptionsBag::default();
        let mut field_index = 0usize;
        let mut oneof_index = 0usize;
        let mut nested_index = 0usize;
        let mut enum_index = 0usize;
        let mut extension_index = 0usize;

        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            match field.number {
                1 if field.wire_type == 2 => {
                    name = self.string(&field, &format!("{path}.name"))?;
                }
                2 if field.wire_type == 2 => {
                    fields.push(self.parse_field(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        &format!("{path}.field[{field_index}]"),
                        prefix,
                    )?);
                    field_index += 1;
                }
                3 if field.wire_type == 2 => {
                    let full_prefix = if prefix.is_empty() {
                        name.clone()
                    } else {
                        format!("{prefix}.{name}")
                    };
                    nested_messages.push(self.parse_message(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        &format!("{path}.nested_type[{nested_index}]"),
                        &full_prefix,
                        depth + 1,
                    )?);
                    nested_index += 1;
                }
                4 if field.wire_type == 2 => {
                    nested_enums.push(self.parse_enum(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        &format!("{path}.enum_type[{enum_index}]"),
                        &format!("{prefix}.{name}"),
                    )?);
                    enum_index += 1;
                }
                5 | 9 | 10 => {
                    // Extension ranges and reserved declarations are retained
                    // by the descriptor producer; this stage does not lower
                    // them into wire semantics.
                }
                6 if field.wire_type == 2 => {
                    extensions.push(self.parse_field(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        &format!("{path}.extension[{extension_index}]"),
                        &format!("{prefix}.{name}"),
                    )?);
                    extension_index += 1;
                }
                7 if field.wire_type == 2 => {
                    options = self.parse_options(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        12,
                        &format!("{path}.options"),
                        path,
                    )?;
                }
                8 if field.wire_type == 2 => {
                    oneofs.push(self.parse_oneof(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        &format!("{path}.oneof_decl[{oneof_index}]"),
                    )?);
                    oneof_index += 1;
                }
                _ => {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field[{}]", field.number),
                        Some(field.key_span.start),
                    ));
                }
            }
        }
        let full_name = if prefix.is_empty() {
            name.clone()
        } else {
            format!("{prefix}.{name}")
        };
        let mut synthetic = vec![false; oneofs.len()];
        for field in &fields {
            if field.proto3_optional {
                let index = field.oneof_index.ok_or_else(|| {
                    self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field.proto3_optional"),
                        Some(field.span.start),
                    )
                })?;
                let index = usize::try_from(index).map_err(|_| {
                    self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field.oneof_index"),
                        Some(field.span.start),
                    )
                })?;
                let Some(slot) = synthetic.get_mut(index) else {
                    return Err(self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field.oneof_index"),
                        Some(field.span.start),
                    ));
                };
                *slot = true;
            }
        }
        for (index, oneof) in oneofs.iter_mut().enumerate() {
            oneof.synthetic = synthetic[index];
        }
        for field in &mut fields {
            if let Some(index) = field.oneof_index {
                let index = usize::try_from(index).map_err(|_| {
                    self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field.oneof_index"),
                        Some(field.span.start),
                    )
                })?;
                let Some(oneof) = oneofs.get(index) else {
                    return Err(self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field.oneof_index"),
                        Some(field.span.start),
                    ));
                };
                field.real_oneof = if oneof.synthetic {
                    None
                } else {
                    Some(index as i32)
                };
            }
        }
        for (index, oneof) in oneofs.iter().enumerate() {
            if oneof.synthetic {
                let members = fields
                    .iter()
                    .filter(|field| field.oneof_index == Some(index as i32))
                    .count();
                if members != 1 {
                    return Err(self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.oneof_decl[{index}]"),
                        Some(oneof.span.start),
                    ));
                }
            }
        }
        for field in &mut fields {
            field.full_name = format!("{full_name}.{}", field.name);
        }
        for extension in &mut extensions {
            extension.full_name = format!("{full_name}.{}", extension.name);
        }
        Ok(MessageDescriptor {
            name,
            full_name,
            fields,
            oneofs,
            nested_messages,
            nested_enums,
            extensions,
            options,
            effective_features: FeatureSet::default(),
            span: Span {
                start: base,
                end: base + bytes.len() as u64,
            },
        })
    }

    fn parse_field(
        &self,
        bytes: &'a [u8],
        base: u64,
        path: &str,
        prefix: &str,
    ) -> Result<FieldDescriptor, DescriptorError> {
        let mut wire = Wire::new(bytes, base);
        let mut name = None;
        let mut number = None;
        let mut label = None;
        let mut kind = None;
        let mut type_name = None;
        let mut extendee = None;
        let mut oneof_index = None;
        let mut proto3_optional = false;
        let mut default_value = None;
        let mut json_name = None;
        let mut options = OptionsBag::default();

        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            match field.number {
                1 if field.wire_type == 2 => {
                    name = Some(self.string(&field, &format!("{path}.name"))?);
                }
                2 if field.wire_type == 2 => {
                    let value = self.string(&field, &format!("{path}.extendee"))?;
                    self.count_reference(&format!("{path}.extendee"), field.value_span.start)?;
                    extendee = Some(value);
                }
                3 if field.wire_type == 0 => {
                    number = Some(self.i32_varint(&field, &format!("{path}.number"))?);
                }
                4 if field.wire_type == 0 => {
                    label = Some(match self.varint(&field, &format!("{path}.label"))? {
                        1 => Label::Optional,
                        2 => Label::Required,
                        3 => Label::Repeated,
                        _ => {
                            return Err(self.error(
                                Code::InvalidSource,
                                Origin::Source,
                                Phase::Index,
                                format!("{path}.label"),
                                Some(field.value_span.start),
                            ));
                        }
                    });
                }
                5 if field.wire_type == 0 => {
                    let value = self.varint(&field, &format!("{path}.type"))?;
                    kind = Some(field_kind(value).ok_or_else(|| {
                        self.error(
                            Code::InvalidSource,
                            Origin::Source,
                            Phase::Index,
                            format!("{path}.type"),
                            Some(field.value_span.start),
                        )
                    })?);
                }
                6 if field.wire_type == 2 => {
                    let value = self.string(&field, &format!("{path}.type_name"))?;
                    self.count_reference(&format!("{path}.type_name"), field.value_span.start)?;
                    type_name = Some(value);
                }
                7 if field.wire_type == 2 => {
                    default_value = Some(self.string(&field, &format!("{path}.default_value"))?);
                }
                8 if field.wire_type == 2 => {
                    options = self.parse_options(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        21,
                        &format!("{path}.options"),
                        path,
                    )?;
                }
                9 if field.wire_type == 0 => {
                    oneof_index = Some(self.i32_varint(&field, &format!("{path}.oneof_index"))?);
                }
                10 if field.wire_type == 2 => {
                    json_name = Some(self.string(&field, &format!("{path}.json_name"))?);
                }
                17 if field.wire_type == 0 => {
                    proto3_optional = self.varint(&field, &format!("{path}.proto3_optional"))? != 0;
                }
                _ => {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field[{}]", field.number),
                        Some(field.key_span.start),
                    ));
                }
            }
        }
        let name = name.ok_or_else(|| {
            self.error(
                Code::InvalidSource,
                Origin::Source,
                Phase::Index,
                format!("{path}.name"),
                None,
            )
        })?;
        let number = number.ok_or_else(|| {
            self.error(
                Code::InvalidSource,
                Origin::Source,
                Phase::Index,
                format!("{path}.number"),
                None,
            )
        })?;
        let label = label.ok_or_else(|| {
            self.error(
                Code::InvalidSource,
                Origin::Source,
                Phase::Index,
                format!("{path}.label"),
                None,
            )
        })?;
        let kind = kind.ok_or_else(|| {
            self.error(
                Code::InvalidSource,
                Origin::Source,
                Phase::Index,
                format!("{path}.type"),
                None,
            )
        })?;
        let full_name = if prefix.is_empty() {
            name.clone()
        } else {
            format!("{prefix}.{name}")
        };
        Ok(FieldDescriptor {
            name,
            full_name,
            json_name,
            number,
            label,
            kind,
            type_name,
            extendee,
            oneof_index,
            real_oneof: None,
            proto3_optional,
            default_value,
            options,
            effective_features: FeatureSet::default(),
            presence: PresenceKind::Implicit,
            span: Span {
                start: base,
                end: base + bytes.len() as u64,
            },
        })
    }

    fn parse_oneof(
        &self,
        bytes: &'a [u8],
        base: u64,
        path: &str,
    ) -> Result<OneofDescriptor, DescriptorError> {
        let mut wire = Wire::new(bytes, base);
        let mut name = String::new();
        let mut options = OptionsBag::default();
        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            match field.number {
                1 if field.wire_type == 2 => {
                    name = self.string(&field, &format!("{path}.name"))?;
                }
                2 if field.wire_type == 2 => {
                    options = self.parse_options(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        1,
                        &format!("{path}.options"),
                        path,
                    )?;
                }
                _ => {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field[{}]", field.number),
                        Some(field.key_span.start),
                    ));
                }
            }
        }
        Ok(OneofDescriptor {
            name,
            options,
            synthetic: false,
            span: Span {
                start: base,
                end: base + bytes.len() as u64,
            },
        })
    }

    fn parse_enum(
        &self,
        bytes: &'a [u8],
        base: u64,
        path: &str,
        prefix: &str,
    ) -> Result<EnumDescriptor, DescriptorError> {
        let mut wire = Wire::new(bytes, base);
        let mut name = String::new();
        let mut values = Vec::new();
        let mut options = OptionsBag::default();
        let mut value_index = 0usize;
        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            match field.number {
                1 if field.wire_type == 2 => {
                    name = self.string(&field, &format!("{path}.name"))?;
                }
                2 if field.wire_type == 2 => {
                    values.push(self.parse_enum_value(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        &format!("{path}.value[{value_index}]"),
                    )?);
                    value_index += 1;
                }
                3 if field.wire_type == 2 => {
                    options = self.parse_options(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        7,
                        &format!("{path}.options"),
                        path,
                    )?;
                }
                4..=6 => {}
                _ => {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field[{}]", field.number),
                        Some(field.key_span.start),
                    ));
                }
            }
        }
        let full_name = if prefix.is_empty() {
            name.clone()
        } else {
            format!("{prefix}.{name}")
        };
        Ok(EnumDescriptor {
            name,
            full_name,
            values,
            options,
            span: Span {
                start: base,
                end: base + bytes.len() as u64,
            },
        })
    }

    fn parse_enum_value(
        &self,
        bytes: &'a [u8],
        base: u64,
        path: &str,
    ) -> Result<EnumValueDescriptor, DescriptorError> {
        let mut wire = Wire::new(bytes, base);
        let mut name = String::new();
        let mut number = 0i32;
        let mut options = OptionsBag::default();
        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            match field.number {
                1 if field.wire_type == 2 => {
                    name = self.string(&field, &format!("{path}.name"))?;
                }
                2 if field.wire_type == 0 => {
                    number = self.i32_varint(&field, &format!("{path}.number"))?;
                }
                3 if field.wire_type == 2 => {
                    options = self.parse_options(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        2,
                        &format!("{path}.options"),
                        path,
                    )?;
                }
                _ => {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field[{}]", field.number),
                        Some(field.key_span.start),
                    ));
                }
            }
        }
        Ok(EnumValueDescriptor {
            name,
            number,
            options,
            span: Span {
                start: base,
                end: base + bytes.len() as u64,
            },
        })
    }

    fn parse_service(
        &self,
        bytes: &'a [u8],
        base: u64,
        path: &str,
    ) -> Result<ServiceDescriptor, DescriptorError> {
        let mut wire = Wire::new(bytes, base);
        let mut name = String::new();
        let mut methods = Vec::new();
        let mut options = OptionsBag::default();
        let mut method_index = 0usize;
        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            match field.number {
                1 if field.wire_type == 2 => {
                    name = self.string(&field, &format!("{path}.name"))?;
                }
                2 if field.wire_type == 2 => {
                    methods.push(self.parse_method(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        &format!("{path}.method[{method_index}]"),
                    )?);
                    method_index += 1;
                }
                3 if field.wire_type == 2 => {
                    options = self.parse_options(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        34,
                        &format!("{path}.options"),
                        path,
                    )?;
                }
                _ => {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field[{}]", field.number),
                        Some(field.key_span.start),
                    ));
                }
            }
        }
        Ok(ServiceDescriptor {
            name,
            methods,
            options,
            span: Span {
                start: base,
                end: base + bytes.len() as u64,
            },
        })
    }

    fn parse_method(
        &self,
        bytes: &'a [u8],
        base: u64,
        path: &str,
    ) -> Result<MethodDescriptor, DescriptorError> {
        let mut wire = Wire::new(bytes, base);
        let mut name = String::new();
        let mut input_type = String::new();
        let mut output_type = String::new();
        let mut client_streaming = false;
        let mut server_streaming = false;
        let mut options = OptionsBag::default();
        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            match field.number {
                1 if field.wire_type == 2 => {
                    name = self.string(&field, &format!("{path}.name"))?;
                }
                2 if field.wire_type == 2 => {
                    input_type = self.string(&field, &format!("{path}.input_type"))?;
                }
                3 if field.wire_type == 2 => {
                    output_type = self.string(&field, &format!("{path}.output_type"))?;
                }
                4 if field.wire_type == 2 => {
                    options = self.parse_options(
                        field.bytes.unwrap_or(&[]),
                        field.value_span.start,
                        35,
                        &format!("{path}.options"),
                        path,
                    )?;
                }
                5 if field.wire_type == 0 => {
                    client_streaming =
                        self.varint(&field, &format!("{path}.client_streaming"))? != 0;
                }
                6 if field.wire_type == 0 => {
                    server_streaming =
                        self.varint(&field, &format!("{path}.server_streaming"))? != 0;
                }
                _ => {
                    return Err(self.error(
                        Code::UnsupportedRequiredConstruct,
                        Origin::Source,
                        Phase::Index,
                        format!("{path}.field[{}]", field.number),
                        Some(field.key_span.start),
                    ));
                }
            }
        }
        Ok(MethodDescriptor {
            name,
            input_type,
            output_type,
            client_streaming,
            server_streaming,
            options,
            span: Span {
                start: base,
                end: base + bytes.len() as u64,
            },
        })
    }

    fn parse_options(
        &self,
        bytes: &'a [u8],
        base: u64,
        feature_field: u32,
        path: &str,
        parent_path: &str,
    ) -> Result<OptionsBag, DescriptorError> {
        let mut bag = OptionsBag {
            raw: Some(Span {
                start: base,
                end: base + bytes.len() as u64,
            }),
            ..OptionsBag::default()
        };
        let mut wire = Wire::new(bytes, base);
        let mut occurrences = 0usize;
        let mut features_seen = false;
        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            occurrences += 1;
            let occurrence_path = format!("{path}[{}]", occurrences);
            self.count_option(&occurrence_path, field.key_span.start)?;
            bag.occurrences.push(OptionOccurrence {
                number: field.number,
                wire_type: field.wire_type,
                key_span: field.key_span,
                value_span: field.value_span,
                path: occurrence_path.clone(),
            });
            if field.number == feature_field {
                if field.wire_type != 2 {
                    return Err(self.error(
                        Code::InvalidSource,
                        Origin::Source,
                        Phase::Index,
                        format!("{parent_path}.features"),
                        Some(field.key_span.start),
                    ));
                }
                if features_seen {
                    return Err(self.error(
                        Code::ContradictoryOption,
                        Origin::Source,
                        Phase::Index,
                        format!("{parent_path}.features"),
                        Some(field.key_span.start),
                    ));
                }
                features_seen = true;
                bag.features = self.parse_features(
                    field.bytes.unwrap_or(&[]),
                    field.value_span.start,
                    &format!("{parent_path}.features"),
                )?;
            }
        }
        Ok(bag)
    }

    fn parse_features(
        &self,
        bytes: &'a [u8],
        base: u64,
        path: &str,
    ) -> Result<FeatureSet, DescriptorError> {
        let mut features = FeatureSet::default();
        let mut wire = Wire::new(bytes, base);
        while let Some(field) = wire.next().map_err(|error| self.wire_error(error, path))? {
            let value = self.varint(&field, &format!("{path}.feature[{}]", field.number))?;
            let invalid = || {
                self.error(
                    Code::InvalidSource,
                    Origin::Source,
                    Phase::Index,
                    format!("{path}.feature[{}]", field.number),
                    Some(field.value_span.start),
                )
            };
            let unsupported = || {
                self.error(
                    Code::UnsupportedRequiredConstruct,
                    Origin::Source,
                    Phase::Index,
                    format!("{path}.feature[{}]", field.number),
                    Some(field.value_span.start),
                )
            };
            match field.number {
                1 => {
                    features.field_presence = Some(match value {
                        1 => FieldPresence::Explicit,
                        2 => FieldPresence::Implicit,
                        3 => FieldPresence::LegacyRequired,
                        _ => return Err(invalid()),
                    });
                }
                2 => {
                    features.enum_type = Some(match value {
                        1 => EnumType::Open,
                        2 => EnumType::Closed,
                        _ => return Err(invalid()),
                    });
                }
                3 => {
                    features.repeated_field_encoding = Some(match value {
                        1 => RepeatedFieldEncoding::Packed,
                        2 => RepeatedFieldEncoding::Expanded,
                        _ => return Err(invalid()),
                    });
                }
                4 => {
                    features.utf8_validation = Some(match value {
                        2 => Utf8Validation::Verify,
                        3 => Utf8Validation::None,
                        _ => return Err(invalid()),
                    });
                }
                5 => {
                    features.message_encoding = Some(match value {
                        1 => MessageEncoding::LengthPrefixed,
                        2 => MessageEncoding::Delimited,
                        _ => return Err(invalid()),
                    });
                }
                6 => {
                    features.json_format = Some(match value {
                        1 => JsonFormat::Allow,
                        2 => JsonFormat::LegacyBestEffort,
                        _ => return Err(invalid()),
                    });
                }
                7 => {
                    if !(1..=3).contains(&value) {
                        return Err(invalid());
                    }
                    features.enforce_naming_style = Some(value as u32);
                }
                8 => {
                    if !(1..=4).contains(&value) {
                        return Err(invalid());
                    }
                    features.default_symbol_visibility = Some(value as u32);
                }
                _ => return Err(unsupported()),
            }
        }
        Ok(features)
    }
}

fn feature_defaults(syntax: Syntax) -> FeatureSet {
    let (field_presence, enum_type, repeated, utf8, json) = match syntax {
        Syntax::Proto2 => (
            FieldPresence::Explicit,
            EnumType::Closed,
            RepeatedFieldEncoding::Expanded,
            Utf8Validation::None,
            JsonFormat::LegacyBestEffort,
        ),
        Syntax::Proto3 => (
            FieldPresence::Implicit,
            EnumType::Open,
            RepeatedFieldEncoding::Packed,
            Utf8Validation::Verify,
            JsonFormat::Allow,
        ),
        Syntax::Editions(_) => (
            FieldPresence::Explicit,
            EnumType::Open,
            RepeatedFieldEncoding::Packed,
            Utf8Validation::Verify,
            JsonFormat::Allow,
        ),
    };
    FeatureSet {
        field_presence: Some(field_presence),
        enum_type: Some(enum_type),
        repeated_field_encoding: Some(repeated),
        utf8_validation: Some(utf8),
        message_encoding: Some(MessageEncoding::LengthPrefixed),
        json_format: Some(json),
        enforce_naming_style: None,
        default_symbol_visibility: None,
    }
}

fn field_kind(value: u64) -> Option<FieldKind> {
    let kind = match value {
        1 => FieldKind::Double,
        2 => FieldKind::Float,
        3 => FieldKind::Int64,
        4 => FieldKind::Uint64,
        5 => FieldKind::Int32,
        6 => FieldKind::Fixed64,
        7 => FieldKind::Fixed32,
        8 => FieldKind::Bool,
        9 => FieldKind::String,
        10 => FieldKind::Group,
        11 => FieldKind::Message,
        12 => FieldKind::Bytes,
        13 => FieldKind::Uint32,
        14 => FieldKind::Enum,
        15 => FieldKind::Sfixed32,
        16 => FieldKind::Sfixed64,
        17 => FieldKind::Sint32,
        18 => FieldKind::Sint64,
        _ => return None,
    };
    Some(kind)
}

fn resolve_presence(
    kind: FieldKind,
    label: Label,
    proto3_optional: bool,
    real_oneof: Option<i32>,
    syntax: Syntax,
    features: FeatureSet,
) -> PresenceKind {
    if label == Label::Repeated {
        return PresenceKind::Repeated;
    }
    if matches!(kind, FieldKind::Message | FieldKind::Group) {
        return PresenceKind::Explicit;
    }
    match syntax {
        Syntax::Proto2 => {
            if label == Label::Required {
                PresenceKind::LegacyRequired
            } else {
                PresenceKind::Explicit
            }
        }
        Syntax::Proto3 => {
            if proto3_optional || real_oneof.is_some() {
                PresenceKind::Explicit
            } else {
                PresenceKind::Implicit
            }
        }
        Syntax::Editions(_) => match features.field_presence.unwrap_or(FieldPresence::Explicit) {
            FieldPresence::Explicit => PresenceKind::Explicit,
            FieldPresence::Implicit => PresenceKind::Implicit,
            FieldPresence::LegacyRequired => PresenceKind::LegacyRequired,
        },
    }
}
