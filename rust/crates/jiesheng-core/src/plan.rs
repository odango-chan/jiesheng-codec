//! Baseline checked-IR to immutable ProfilePlan instantiation and generation
//! lifecycle. Only the admitted C1/C2 authoring slice is lowered.
//!
//! Diagnostics stay inline on the allocation-free failure path.
#![allow(clippy::result_large_err)]

use crate::budget::{Budget, BudgetFailure, Demand, Dimension, Limits};
use crate::contract::{ContractField, ContractMessage, SourceContract, TypeRef};
use crate::delegate::{
    DelegateBinding, DelegateBindings, DelegateRetention, DelegateTransaction, DelegateValueType,
};
use crate::descriptor::{
    DecodedValue, DescriptorError, DescriptorLimits, FieldKind, MessageDescriptor, Origin,
    read_descriptor,
};
use crate::error::{Code, Phase};
use crate::ir::{
    ArithmeticOp, BitStringSpec, BoolExpr, CheckOperand, CheckTest, CheckedIr, CheckedMessage,
    CheckedNode, ChoiceArm, ComparisonOp, EntryDispatchRow, EntryDispatchSpec, ExitCheck,
    ExitCheckOp, GuardExpr, GuardSpec, InlineChoiceSpec, LengthOctetsSpec, MatchSpec, MatchStep,
    OctetStringSpec, PrefixedOctetsSpec, PrimitiveSpec, PrimitiveType, RepeatTermination,
    RepeatedMessageSpec, RepeatedPrefixedMessageSpec, RepeatedScalarSpec, RestOctetsSpec,
    RowBoundedOctetsSpec, ScalarConstraint, SequenceTail, TableArmSpec, TableChoiceArm,
    TableChoiceSpec, TableSelector,
};
use crate::value::MessageId;
use crate::wire::{BitOrder, ByteOrder};
use std::collections::BTreeMap;
use std::sync::Arc;

#[derive(Clone, Copy, Debug, Eq, PartialEq, Ord, PartialOrd)]
pub struct NodeId(pub u32);

#[derive(Clone, Debug, Eq, PartialEq)]
struct TableRowSpec {
    id: String,
    case: u64,
    member: Option<u32>,
    entry: Option<String>,
    receive_only: bool,
    otherwise: bool,
    mask: Option<u64>,
    priority: Option<u32>,
    skip: bool,
    unsupported: bool,
    denied: bool,
    frame_prefix_bits: Option<u64>,
    limit: Option<u64>,
    first: bool,
    skip_on_range: Option<String>,
    skip_on_check: Vec<String>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
struct RawTableRow {
    id: String,
    keys: Vec<u64>,
    member: Option<u32>,
    entry: Option<String>,
    receive_only: bool,
    otherwise: bool,
    masks: Vec<u64>,
    priority: Option<u32>,
    skip: bool,
    unsupported: bool,
    denied: bool,
    frame_prefix_bits: Option<u64>,
    limit: Option<u64>,
    first: bool,
    skip_on_range: Option<String>,
    skip_on_check: Vec<String>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
struct TableSpec {
    width: u64,
    columns: Vec<u64>,
    rows: Vec<TableRowSpec>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PlanEntryDispatchSpec {
    pub selectors: Vec<TableSelector>,
    pub rows: Vec<PlanEntryDispatchRow>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PlanEntryDispatchRow {
    pub case: u64,
    pub mask: u64,
    pub otherwise: bool,
    pub receive_only: bool,
    pub unsupported: bool,
    pub denied: bool,
    pub frame_prefix_bits: Option<u64>,
    pub entry: Option<MessageId>,
    pub full_name: String,
    pub node: Option<NodeId>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum PlanNode {
    Primitive(PrimitiveSpec),
    AtomicGroup {
        members: Vec<PrimitiveSpec>,
        width: u64,
    },
    Octets(OctetStringSpec),
    RestOctets(RestOctetsSpec),
    Bits(BitStringSpec),
    PrefixedOctets(PrefixedOctetsSpec),
    LengthOctets(LengthOctetsSpec),
    MessageCall {
        message: crate::value::MessageId,
        full_name: String,
        field: crate::value::FieldId,
        scoped: bool,
        region_bits: u64,
        at_bit: Option<u64>,
        body: NodeId,
    },
    Delegate {
        field: crate::value::FieldId,
        name: String,
        delegate: String,
        value_type: DelegateValueType,
        input_bits: u64,
        constraint: Option<ScalarConstraint>,
    },
    LengthMessageCall {
        message: crate::value::MessageId,
        full_name: String,
        field: crate::value::FieldId,
        scoped: bool,
        region_bits: Option<u64>,
        length_field: crate::value::FieldId,
        length_width: u64,
        unit_bits: u64,
        included_bits: u64,
        length_units: Option<u64>,
        body: NodeId,
    },
    PrefixedMessageCall {
        message: crate::value::MessageId,
        full_name: String,
        field: crate::value::FieldId,
        scoped: bool,
        prefix_bits: u64,
        unit_bits: u64,
        included_bits: u64,
        region_bits: Option<u64>,
        length_units: Option<u64>,
        min_units: Option<u64>,
        max_units: Option<u64>,
        body: NodeId,
    },
    AtBit {
        at_bit: u64,
        child: NodeId,
    },
    SpanAssert {
        carrier: PrimitiveSpec,
        body: PrefixedOctetsSpec,
    },
    ScalarSpanAssert {
        carrier: PrimitiveSpec,
        body: PrimitiveSpec,
        prefix_bits: u64,
        ignore_suffix: bool,
    },
    InlineChoice(InlineChoiceSpec),
    TableChoice(TableChoiceSpec),
    EntryDispatch(PlanEntryDispatchSpec),
    GuardedScalar {
        spec: PrimitiveSpec,
        guard: GuardSpec,
    },
    RepeatedScalar(RepeatedScalarSpec),
    RepeatedMessage {
        field: crate::value::FieldId,
        message: crate::value::MessageId,
        name: String,
        termination: RepeatTermination,
        element_bits: u64,
        min_physical: u64,
        max_physical: u64,
        size: Option<(u64, u64)>,
        finish_below_bits: Option<u64>,
        count_map: Vec<crate::ir::RepeatCountMapRow>,
        logical_field: Option<(crate::value::FieldId, u64)>,
        body: NodeId,
    },
    RepeatedPrefixedMessage {
        field: crate::value::FieldId,
        message: crate::value::MessageId,
        name: String,
        length_field: Option<crate::value::FieldId>,
        prefix_bits: u64,
        extra_bits: u64,
        min_octets: u64,
        max_octets: u64,
        min_physical: u64,
        max_physical: u64,
        size: Option<(u64, u64)>,
        body: NodeId,
    },
    PaddingBits {
        bits: u64,
        value: u64,
    },
    GuardedNode {
        guard: GuardSpec,
        child: NodeId,
        field: crate::value::FieldId,
        body_fields: Vec<crate::value::FieldId>,
        direct_field: bool,
    },
    Sequence {
        children: Vec<NodeId>,
        tail: SequenceTail,
        checks: Vec<ExitCheck>,
    },
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PlanIdentity {
    pub version: String,
    pub root: String,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct MessageEntry {
    pub message: MessageId,
    pub full_name: String,
    pub node: NodeId,
}

#[derive(Clone, Debug)]
pub struct ProfilePlan {
    pub generation: u64,
    pub identity: PlanIdentity,
    /// Whether the source declares the restricted-profile capability marker.
    /// This is metadata only: unsupported constructs still reject at Load.
    pub restricted: bool,
    pub contract: SourceContract,
    pub nodes: Vec<PlanNode>,
    pub entry: MessageEntry,
    pub root: NodeId,
    pub delegates: BTreeMap<String, DelegateBinding>,
}

#[derive(Clone, Debug, Default)]
pub struct PlanStore {
    current: Option<Arc<ProfilePlan>>,
    next_generation: u64,
}

impl PlanStore {
    pub fn current(&self) -> Option<&Arc<ProfilePlan>> {
        self.current.as_ref()
    }

    /// Descriptor bytes to immutable plan. The next generation is assigned
    /// only when the complete candidate succeeds; failure leaves the current
    /// generation and the generation counter untouched.
    pub fn load(
        &mut self,
        artifact: &str,
        bytes: &[u8],
        resource: Limits,
        structural: DescriptorLimits,
    ) -> Result<Arc<ProfilePlan>, DescriptorError> {
        self.load_with_delegates(
            artifact,
            bytes,
            resource,
            structural,
            &DelegateBindings::default(),
        )
    }

    pub fn load_with_delegates(
        &mut self,
        artifact: &str,
        bytes: &[u8],
        resource: Limits,
        structural: DescriptorLimits,
        delegates: &DelegateBindings,
    ) -> Result<Arc<ProfilePlan>, DescriptorError> {
        let Some(next) = self.next_generation.checked_add(1) else {
            return Err(plan_error(
                artifact,
                Budget::new(resource),
                Phase::Build,
                Code::ArithmeticOverflow,
                "generation".to_string(),
            ));
        };
        let descriptor = read_descriptor(artifact, bytes, resource, structural)?;
        let contract = SourceContract::build(descriptor)?;
        let plan = ProfilePlan::build(contract, self.next_generation, delegates)?;
        let plan = Arc::new(plan);
        self.current = Some(plan.clone());
        self.next_generation = next;
        Ok(plan)
    }
}

fn plan_error(
    artifact: &str,
    budget: Budget,
    phase: Phase,
    code: Code,
    path: String,
) -> DescriptorError {
    DescriptorError {
        code,
        origin: Origin::Source,
        phase,
        artifact: artifact.to_string(),
        path,
        byte_offset: None,
        dimension: None,
        budget,
    }
}

fn budget_error(
    artifact: &str,
    budget: Budget,
    phase: Phase,
    path: String,
    failure: BudgetFailure,
) -> DescriptorError {
    let (code, dimension) = match failure {
        BudgetFailure::Exhausted(dimension) => (Code::ResourceExhausted, Some(dimension)),
        BudgetFailure::Invariant(_) => (Code::InternalInvariantViolation, None),
    };
    DescriptorError {
        code,
        origin: Origin::Resource,
        phase,
        artifact: artifact.to_string(),
        path,
        byte_offset: None,
        dimension,
        budget,
    }
}

fn charge(
    artifact: &str,
    budget: &mut Budget,
    phase: Phase,
    path: &str,
    steps: u64,
    bytes: u64,
) -> Result<(), DescriptorError> {
    let demand = Demand::ZERO
        .add(Dimension::EvaluationSteps, steps)
        .and_then(|demand| demand.add(Dimension::CumulativeAllocatedBytes, bytes))
        .and_then(|demand| demand.add(Dimension::PeakLiveBytes, bytes))
        .map_err(|_| {
            plan_error(
                artifact,
                *budget,
                phase,
                Code::ArithmeticOverflow,
                path.to_string(),
            )
        })?;
    let reservation = budget
        .precharge(demand)
        .map_err(|failure| budget_error(artifact, *budget, phase, path.to_string(), failure))?;
    budget
        .settle(reservation, demand)
        .map_err(|failure| budget_error(artifact, *budget, phase, path.to_string(), failure))?;
    Ok(())
}

fn find_message<'a>(
    contract: &'a SourceContract,
    full_name: &str,
) -> Option<&'a MessageDescriptor> {
    fn walk<'a>(
        messages: &'a [MessageDescriptor],
        full_name: &str,
    ) -> Option<&'a MessageDescriptor> {
        for message in messages {
            if message.full_name == full_name {
                return Some(message);
            }
            if let Some(found) = walk(&message.nested_messages, full_name) {
                return Some(found);
            }
        }
        None
    }
    contract
        .descriptor
        .files
        .iter()
        .find_map(|file| walk(&file.messages, full_name))
}

fn option_suffix(extension: &str) -> &str {
    extension.rsplit('.').next().unwrap_or(extension)
}

fn codec_options(
    options: &[crate::descriptor::DecodedOption],
) -> impl Iterator<Item = &crate::descriptor::DecodedOption> {
    options
        .iter()
        .filter(|option| option.extension.starts_with("codec."))
}

fn option_message_fields(
    option: &crate::descriptor::DecodedOption,
) -> Option<&[crate::descriptor::DecodedField]> {
    match &option.value {
        DecodedValue::Message { fields, .. } => Some(fields),
        _ => None,
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum ParsedInteger {
    Unsigned(Option<u64>, Option<u64>),
    Signed(Option<i64>, Option<i64>),
}

fn parse_unsigned_range(value: &DecodedValue) -> Option<(Option<u64>, Option<u64>)> {
    let DecodedValue::Message { fields, .. } = value else {
        return None;
    };
    let mut min = None;
    let mut max = None;
    for field in fields {
        match field.name.as_str() {
            "MIN" => match field.value {
                DecodedValue::Uint64(value) => min = Some(value),
                _ => return None,
            },
            "MAX" => match field.value {
                DecodedValue::Uint64(value) => max = Some(value),
                _ => return None,
            },
            _ => return None,
        }
    }
    Some((min, max))
}

fn parse_signed_range(value: &DecodedValue) -> Option<(Option<i64>, Option<i64>)> {
    let DecodedValue::Message { fields, .. } = value else {
        return None;
    };
    let mut min = None;
    let mut max = None;
    for field in fields {
        let parsed = match field.name.as_str() {
            "MIN" => match field.value {
                DecodedValue::Sint64(value) | DecodedValue::Int64(value) => value,
                _ => return None,
            },
            "MAX" => match field.value {
                DecodedValue::Sint64(value) | DecodedValue::Int64(value) => value,
                _ => return None,
            },
            _ => return None,
        };
        match field.name.as_str() {
            "MIN" => min = Some(parsed),
            "MAX" => max = Some(parsed),
            _ => return None,
        }
    }
    Some((min, max))
}

fn parse_integer_constraint(value: &DecodedValue) -> Option<ParsedInteger> {
    let DecodedValue::Message { fields, .. } = value else {
        return None;
    };
    let mut parsed = None;
    for field in fields {
        let item = match field.name.as_str() {
            "UNSIGNED_VALUE" => match field.value {
                DecodedValue::Uint64(value) => ParsedInteger::Unsigned(Some(value), Some(value)),
                _ => return None,
            },
            "SIGNED_VALUE" => match field.value {
                DecodedValue::Sint64(value) | DecodedValue::Int64(value) => {
                    ParsedInteger::Signed(Some(value), Some(value))
                }
                _ => return None,
            },
            "UNSIGNED_RANGE" => {
                let (min, max) = parse_unsigned_range(&field.value)?;
                ParsedInteger::Unsigned(min, max)
            }
            "SIGNED_RANGE" => {
                let (min, max) = parse_signed_range(&field.value)?;
                ParsedInteger::Signed(min, max)
            }
            _ => return None,
        };
        if parsed.replace(item).is_some() {
            return None;
        }
    }
    parsed
}

fn parse_boolean_constraint(value: &DecodedValue) -> Option<bool> {
    let DecodedValue::Message { fields, .. } = value else {
        return None;
    };
    let mut parsed = None;
    for field in fields {
        if field.name != "VALUE" {
            return None;
        }
        let DecodedValue::Bool(value) = field.value else {
            return None;
        };
        if parsed.replace(value).is_some() {
            return None;
        }
    }
    Some(parsed.unwrap_or(false))
}

fn find_enum<'a>(
    contract: &'a SourceContract,
    full_name: &str,
) -> Option<&'a crate::descriptor::EnumDescriptor> {
    fn walk_messages<'a>(
        messages: &'a [MessageDescriptor],
        full_name: &str,
    ) -> Option<&'a crate::descriptor::EnumDescriptor> {
        for message in messages {
            if let Some(found) = message
                .nested_enums
                .iter()
                .find(|enumeration| enumeration.full_name == full_name)
            {
                return Some(found);
            }
            if let Some(found) = walk_messages(&message.nested_messages, full_name) {
                return Some(found);
            }
        }
        None
    }
    contract.descriptor.files.iter().find_map(|file| {
        file.enums
            .iter()
            .find(|enumeration| enumeration.full_name == full_name)
            .or_else(|| walk_messages(&file.messages, full_name))
    })
}

fn lower_enum_mapping(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_field: &ContractField,
    width: u64,
) -> Result<(crate::value::EnumId, Vec<crate::ir::EnumWireValue>), DescriptorError> {
    let Some(TypeRef::Enum(enum_id)) = contract_field.type_ref else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            contract_field.full_name.clone(),
        ));
    };
    let Some(contract_enum) = contract.enum_by_id(enum_id) else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnresolvedReference,
            contract_field.full_name.clone(),
        ));
    };
    let Some(enumeration) = find_enum(contract, &contract_enum.full_name) else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnresolvedReference,
            contract_field.full_name.clone(),
        ));
    };
    let mut reject_unknown = false;
    for option in codec_options(&enumeration.options.decoded) {
        if option_suffix(&option.extension) != "ENUMERATED" {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_enum.full_name.clone(),
            ));
        }
        let Some(fields) = option_message_fields(option) else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_enum.full_name.clone(),
            ));
        };
        for field in fields {
            if field.name != "REJECT_UNKNOWN" {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_enum.full_name.clone(),
                ));
            }
            let DecodedValue::Bool(value) = field.value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_enum.full_name.clone(),
                ));
            };
            reject_unknown = value;
        }
    }
    if !reject_unknown {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_enum.full_name.clone(),
        ));
    }
    let mut values = Vec::new();
    for value in &enumeration.values {
        let mut code = None;
        for option in codec_options(&value.options.decoded) {
            if option_suffix(&option.extension) != "WIRE_VALUE" || code.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_enum.full_name.clone(),
                ));
            }
            let DecodedValue::Uint64(value) = option.value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_enum.full_name.clone(),
                ));
            };
            code = Some(value);
        }
        let Some(code) = code else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_enum.full_name.clone(),
            ));
        };
        let number = i64::from(value.number);
        if (width < 64 && code >= (1u64 << width))
            || values.iter().any(|entry: &crate::ir::EnumWireValue| {
                entry.number == number || entry.code == code
            })
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_enum.full_name.clone(),
            ));
        }
        values.push(crate::ir::EnumWireValue { number, code });
    }
    if values.is_empty() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_enum.full_name.clone(),
        ));
    }
    Ok((enum_id, values))
}

fn has_delegate_option(source: &crate::descriptor::FieldDescriptor) -> bool {
    codec_options(&source.options.decoded)
        .any(|option| option_suffix(&option.extension) == "DELEGATE")
}

fn delegate_option_name(
    artifact: &str,
    budget: Budget,
    source: &crate::descriptor::FieldDescriptor,
    full_name: &str,
) -> Result<Option<String>, DescriptorError> {
    let mut delegate = None;
    for option in codec_options(&source.options.decoded) {
        if option_suffix(&option.extension) != "DELEGATE" {
            continue;
        }
        let DecodedValue::String(value) = &option.value else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                format!("{full_name}.DELEGATE"),
            ));
        };
        if delegate.replace(value.clone()).is_some() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                format!("{full_name}.DELEGATE"),
            ));
        }
    }
    Ok(delegate)
}

fn scalar_delegate_value_type(spec: &PrimitiveSpec) -> Option<DelegateValueType> {
    match spec.primitive {
        PrimitiveType::Unsigned | PrimitiveType::Signed => Some(DelegateValueType::Scalar {
            primitive: spec.primitive,
            width: spec.width,
        }),
        PrimitiveType::Enum => spec.enum_id.map(|enum_id| DelegateValueType::Enum {
            enum_id,
            width: spec.width,
        }),
        PrimitiveType::Boolean => None,
    }
}

fn lower_primitive(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
    allow_guard: bool,
) -> Result<(PrimitiveSpec, Option<u64>), DescriptorError> {
    if contract_field.label != crate::descriptor::Label::Optional
        || contract_field.real_oneof.is_some()
        || contract_field.extendee.is_some()
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    if let Some(type_ref) = contract_field.type_ref
        && (contract_field.kind != FieldKind::Enum || !matches!(type_ref, TypeRef::Enum(_)))
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let primitive = match contract_field.kind {
        FieldKind::Uint32 | FieldKind::Uint64 => PrimitiveType::Unsigned,
        FieldKind::Int32 | FieldKind::Int64 | FieldKind::Sint32 | FieldKind::Sint64 => {
            PrimitiveType::Signed
        }
        FieldKind::Bool => PrimitiveType::Boolean,
        FieldKind::Enum => PrimitiveType::Enum,
        _ => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
    };
    let mut width = None;
    let mut group_bits = None;
    let mut at_bit = None;
    let mut little_endian = false;
    let mut lsb_first = false;
    let mut integer = None;
    let mut boolean = None;
    for option in codec_options(&source.options.decoded) {
        match option_suffix(&option.extension) {
            "WHEN" if allow_guard => {}
            "DELEGATE" => {}
            "BITS" => {
                if let DecodedValue::Uint32(value) = option.value {
                    width = Some(u64::from(value));
                } else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.BITS", contract_field.full_name),
                    ));
                }
            }
            "LAYOUT" => {
                let DecodedValue::Message { fields, .. } = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.LAYOUT", contract_field.full_name),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "GROUP_BITS" => match field.value {
                            DecodedValue::Uint32(value) => group_bits = Some(u64::from(value)),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.GROUP_BITS", contract_field.full_name),
                                ));
                            }
                        },
                        "AT_BIT" => match field.value {
                            DecodedValue::Uint64(value) => at_bit = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.AT_BIT", contract_field.full_name),
                                ));
                            }
                        },
                        "LITTLE_ENDIAN" => match field.value {
                            DecodedValue::Bool(value) => little_endian = value,
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.LITTLE_ENDIAN", contract_field.full_name),
                                ));
                            }
                        },
                        "LSB_FIRST" => match field.value {
                            DecodedValue::Bool(value) => lsb_first = value,
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.LSB_FIRST", contract_field.full_name),
                                ));
                            }
                        },
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.LAYOUT.{}", contract_field.full_name, field.name),
                            ));
                        }
                    }
                }
            }
            "INTEGER" => {
                let Some(parsed) = parse_integer_constraint(&option.value) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.INTEGER", contract_field.full_name),
                    ));
                };
                if integer.replace(parsed).is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.INTEGER", contract_field.full_name),
                    ));
                }
            }
            "BOOLEAN" => {
                let Some(parsed) = parse_boolean_constraint(&option.value) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.BOOLEAN", contract_field.full_name),
                    ));
                };
                if boolean.replace(parsed).is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.BOOLEAN", contract_field.full_name),
                    ));
                }
            }
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!(
                        "{}.{}",
                        contract_field.full_name,
                        option_suffix(&option.extension)
                    ),
                ));
            }
        }
    }
    let width = width.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        )
    })?;
    if width == 0 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            contract_field.full_name.clone(),
        ));
    }
    if width > 64 || (primitive == PrimitiveType::Boolean && width != 1) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let constraint = match (primitive, integer, boolean) {
        (PrimitiveType::Boolean, None, Some(value)) => Some(ScalarConstraint::Boolean { value }),
        (PrimitiveType::Boolean, None, None) => None,
        (PrimitiveType::Unsigned, Some(ParsedInteger::Unsigned(min, max)), None) => {
            let type_max = if width == 64 {
                u64::MAX
            } else {
                (1u64 << width) - 1
            };
            let min = min.unwrap_or(0);
            let max = max.unwrap_or(type_max);
            if min > max || max > type_max {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.INTEGER", contract_field.full_name),
                ));
            }
            Some(ScalarConstraint::Unsigned { min, max })
        }
        (PrimitiveType::Signed, Some(ParsedInteger::Signed(min, max)), None) => {
            let (type_min, type_max) = if width == 64 {
                (i64::MIN, i64::MAX)
            } else {
                let bound = 1i64 << (width - 1);
                (-bound, bound - 1)
            };
            let min = min.unwrap_or(type_min);
            let max = max.unwrap_or(type_max);
            if min > max || min < type_min || max > type_max {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.INTEGER", contract_field.full_name),
                ));
            }
            Some(ScalarConstraint::Signed { min, max })
        }
        (_, None, None) => None,
        _ => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_field.full_name.clone(),
            ));
        }
    };
    let (enum_id, enum_values) = if primitive == PrimitiveType::Enum {
        let (enum_id, enum_values) =
            lower_enum_mapping(artifact, budget, contract, contract_field, width)?;
        (Some(enum_id), enum_values)
    } else {
        (None, Vec::new())
    };
    if (little_endian || lsb_first) && group_bits.is_some() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.LAYOUT", contract_field.full_name),
        ));
    }
    if little_endian && (width % 8 != 0 || primitive == PrimitiveType::Boolean) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("{}.LAYOUT.LITTLE_ENDIAN", contract_field.full_name),
        ));
    }
    if group_bits.is_some() && at_bit.is_some() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.LAYOUT", contract_field.full_name),
        ));
    }
    if let Some(group) = group_bits
        && (group == 0 || group > 64)
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("{}.LAYOUT.GROUP_BITS", contract_field.full_name),
        ));
    }
    Ok((
        PrimitiveSpec {
            field: contract_field.id,
            name: contract_field.full_name.clone(),
            width,
            primitive,
            byte_order: if little_endian {
                ByteOrder::Little
            } else {
                ByteOrder::Big
            },
            bit_order: if lsb_first {
                BitOrder::LsbFirst
            } else {
                BitOrder::MsbFirst
            },
            at_bit,
            constraint,
            enum_id,
            enum_values,
        },
        group_bits,
    ))
}

enum OctetLowering {
    Fixed(OctetStringSpec),
    Prefixed(PrefixedOctetsSpec),
    Length(LengthOctetsSpec),
    Rest(RestOctetsSpec),
    RowBounded(RowBoundedOctetsSpec),
    Delegate {
        name: String,
        length: u64,
        at_bit: Option<u64>,
    },
}

fn lower_bit_string(
    artifact: &str,
    budget: Budget,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
    allow_guard: bool,
    allow_at_bit: bool,
) -> Result<Option<BitStringSpec>, DescriptorError> {
    if !codec_options(&source.options.decoded)
        .any(|option| option_suffix(&option.extension) == "BIT_STRING")
    {
        return Ok(None);
    }
    if contract_field.label != crate::descriptor::Label::Optional
        || contract_field.real_oneof.is_some()
        || contract_field.extendee.is_some()
        || contract_field.type_ref.is_some()
        || contract_field.kind != FieldKind::Bytes
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let mut fixed = None;
    let mut at_bit = None;
    for option in codec_options(&source.options.decoded) {
        let suffix = option_suffix(&option.extension);
        if suffix == "WHEN" && allow_guard {
            continue;
        }
        if suffix == "LAYOUT" && allow_at_bit {
            let DecodedValue::Message { fields, .. } = &option.value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.LAYOUT", contract_field.full_name),
                ));
            };
            for field in fields {
                match field.name.as_str() {
                    "AT_BIT" => match field.value {
                        DecodedValue::Uint64(value) => at_bit = Some(value),
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("{}.LAYOUT.AT_BIT", contract_field.full_name),
                            ));
                        }
                    },
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.LAYOUT.{}", contract_field.full_name, field.name),
                        ));
                    }
                }
            }
            continue;
        }
        if suffix != "BIT_STRING" {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
        let DecodedValue::Message { fields, .. } = &option.value else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_field.full_name.clone(),
            ));
        };
        let Some(size) = fields.iter().find(|field| field.name == "SIZE") else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        };
        let DecodedValue::Message { fields, .. } = &size.value else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_field.full_name.clone(),
            ));
        };
        let mut size_fixed = None;
        for field in fields {
            match field.name.as_str() {
                "FIXED" => match field.value {
                    DecodedValue::Uint64(value) => size_fixed = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_field.full_name.clone(),
                        ));
                    }
                },
                "RANGE" => return Ok(None),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
            }
        }
        let Some(size_fixed) = size_fixed else {
            return Ok(None);
        };
        if fixed.replace(size_fixed).is_some() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_field.full_name.clone(),
            ));
        }
    }
    let Some(length_bits) = fixed else {
        return Ok(None);
    };
    if length_bits == 0 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let octets = length_bits.checked_add(7).ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::ArithmeticOverflow,
            contract_field.full_name.clone(),
        )
    })? / 8;
    Ok(Some(BitStringSpec {
        field: contract_field.id,
        name: contract_field.full_name.clone(),
        length_bits,
        octets,
        at_bit,
    }))
}

fn contiguous_preceding_suffixes(children: &[CheckedNode]) -> Vec<u64> {
    let mut suffixes = Vec::new();
    let mut total = 0u64;
    for child in children.iter().rev() {
        if matches!(child, CheckedNode::Primitive(spec) if spec.at_bit.is_some()) {
            break;
        }
        let Some(bits) = fixed_bits(child) else {
            break;
        };
        let Some(next) = total.checked_add(bits) else {
            break;
        };
        total = next;
        suffixes.push(total);
    }
    suffixes
}

fn included_bits_match(
    included: u64,
    prefix_bits: Option<u64>,
    preceding_suffixes: &[u64],
) -> bool {
    if included == 0 {
        return true;
    }
    if let Some(prefix_bits) = prefix_bits {
        included == prefix_bits
            || preceding_suffixes
                .iter()
                .any(|preceding| prefix_bits.checked_add(*preceding) == Some(included))
    } else {
        preceding_suffixes.contains(&included)
    }
}

#[allow(clippy::too_many_arguments)]
fn lower_octets(
    artifact: &str,
    budget: Budget,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
    allow_guard: bool,
    allow_at_bit: bool,
    allow_row_bounded: bool,
    scalar_fields: Option<&BTreeMap<String, PrimitiveSpec>>,
    preceding_suffixes: &[u64],
) -> Result<OctetLowering, DescriptorError> {
    if contract_field.label != crate::descriptor::Label::Optional
        || (contract_field.proto3_optional && !allow_guard)
        || contract_field.real_oneof.is_some()
        || contract_field.extendee.is_some()
        || contract_field.kind != FieldKind::Bytes
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let mut fixed = None;
    let mut range = None;
    let mut prefix_bits = None;
    let mut length_ref = None;
    let mut included_bits = None;
    let mut unit = None;
    let mut rest = None;
    let mut reserve_bits = None;
    let mut at_bit = None;
    let mut delegate_name = None;
    for option in codec_options(&source.options.decoded) {
        match option_suffix(&option.extension) {
            "WHEN" if allow_guard => {}
            "DELEGATE" => {
                let DecodedValue::String(value) = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.DELEGATE", contract_field.full_name),
                    ));
                };
                if delegate_name.replace(value.clone()).is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.DELEGATE", contract_field.full_name),
                    ));
                }
            }
            "OCTET_STRING" => {
                let DecodedValue::Message { fields, .. } = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.OCTET_STRING", contract_field.full_name),
                    ));
                };
                let Some(size) = fields.iter().find(|field| field.name == "SIZE") else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.OCTET_STRING.SIZE", contract_field.full_name),
                    ));
                };
                let DecodedValue::Message {
                    fields: constraint, ..
                } = &size.value
                else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.OCTET_STRING.SIZE", contract_field.full_name),
                    ));
                };
                if constraint.len() != 1 {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.OCTET_STRING.SIZE", contract_field.full_name),
                    ));
                }
                match constraint[0].name.as_str() {
                    "FIXED" => match constraint[0].value {
                        DecodedValue::Uint64(value) => fixed = Some(value),
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("{}.OCTET_STRING.SIZE.FIXED", contract_field.full_name),
                            ));
                        }
                    },
                    "RANGE" => {
                        let DecodedValue::Message { fields: bounds, .. } = &constraint[0].value
                        else {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("{}.OCTET_STRING.SIZE.RANGE", contract_field.full_name),
                            ));
                        };
                        let mut min = 0u64;
                        let mut max = None;
                        for bound in bounds {
                            match bound.name.as_str() {
                                "MIN" => match bound.value {
                                    DecodedValue::Uint64(value) => min = value,
                                    _ => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::InvalidSource,
                                            format!(
                                                "{}.OCTET_STRING.SIZE.RANGE.MIN",
                                                contract_field.full_name
                                            ),
                                        ));
                                    }
                                },
                                "MAX" => match bound.value {
                                    DecodedValue::Uint64(value) => max = Some(value),
                                    _ => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::InvalidSource,
                                            format!(
                                                "{}.OCTET_STRING.SIZE.RANGE.MAX",
                                                contract_field.full_name
                                            ),
                                        ));
                                    }
                                },
                                _ => {
                                    return Err(plan_error(
                                        artifact,
                                        budget,
                                        Phase::Lower,
                                        Code::UnsupportedRequiredConstruct,
                                        format!(
                                            "{}.OCTET_STRING.SIZE.RANGE",
                                            contract_field.full_name
                                        ),
                                    ));
                                }
                            }
                        }
                        if max.is_some_and(|max| min > max) {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("{}.OCTET_STRING.SIZE.RANGE", contract_field.full_name),
                            ));
                        }
                        range = Some((min, max));
                    }
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.OCTET_STRING.SIZE", contract_field.full_name),
                        ));
                    }
                }
            }
            "FRAME" => {
                let DecodedValue::Message { fields, .. } = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.FRAME", contract_field.full_name),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "PREFIX_BITS" => match field.value {
                            DecodedValue::Uint32(value) => {
                                let value = u64::from(value);
                                if value == 0 || value > 64 {
                                    return Err(plan_error(
                                        artifact,
                                        budget,
                                        Phase::Lower,
                                        Code::InvalidSource,
                                        format!("{}.FRAME.PREFIX_BITS", contract_field.full_name),
                                    ));
                                }
                                prefix_bits = Some(value);
                            }
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.PREFIX_BITS", contract_field.full_name),
                                ));
                            }
                        },
                        "LENGTH" => {
                            let DecodedValue::Message { fields: expr, .. } = &field.value else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.LENGTH", contract_field.full_name),
                                ));
                            };
                            if expr.len() != 1 || expr[0].name != "REF" {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::UnsupportedRequiredConstruct,
                                    format!("{}.FRAME.LENGTH", contract_field.full_name),
                                ));
                            }
                            let DecodedValue::String(name) = &expr[0].value else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.LENGTH.REF", contract_field.full_name),
                                ));
                            };
                            length_ref = Some(name.clone());
                        }
                        "UNIT" => match field.value {
                            DecodedValue::Enum { number, .. } => unit = Some(number),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.UNIT", contract_field.full_name),
                                ));
                            }
                        },
                        "INCLUDED_BITS" => match field.value {
                            DecodedValue::Uint64(value) => included_bits = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.INCLUDED_BITS", contract_field.full_name),
                                ));
                            }
                        },
                        "REST" => match field.value {
                            DecodedValue::Bool(value) => rest = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.REST", contract_field.full_name),
                                ));
                            }
                        },
                        "RESERVE_BITS" => match field.value {
                            DecodedValue::Uint64(value) => reserve_bits = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.RESERVE_BITS", contract_field.full_name),
                                ));
                            }
                        },
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.FRAME.{}", contract_field.full_name, field.name),
                            ));
                        }
                    }
                }
            }
            "LAYOUT" if allow_at_bit => {
                let DecodedValue::Message { fields, .. } = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.LAYOUT", contract_field.full_name),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "AT_BIT" => match field.value {
                            DecodedValue::Uint64(value) => at_bit = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.AT_BIT", contract_field.full_name),
                                ));
                            }
                        },
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.LAYOUT.{}", contract_field.full_name, field.name),
                            ));
                        }
                    }
                }
            }
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!(
                        "{}.{}",
                        contract_field.full_name,
                        option_suffix(&option.extension)
                    ),
                ));
            }
        }
    }
    if unit.is_some() && (length_ref.is_none() || !matches!(unit, Some(0 | 1))) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.FRAME.UNIT", contract_field.full_name),
        ));
    }
    if included_bits.is_some() && length_ref.is_none() && prefix_bits.is_none() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.FRAME.INCLUDED_BITS", contract_field.full_name),
        ));
    }
    if let Some(included) = included_bits
        && !included_bits_match(included, prefix_bits, preceding_suffixes)
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.FRAME.INCLUDED_BITS", contract_field.full_name),
        ));
    }
    if at_bit.is_some()
        && (included_bits.is_some()
            || unit.is_some()
            || (fixed.is_none()
                && range.is_none()
                && prefix_bits.is_none()
                && length_ref.is_none()))
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.LAYOUT.AT_BIT", contract_field.full_name),
        ));
    }
    if rest.is_some_and(|value| !value)
        || (rest != Some(true) && reserve_bits.is_some())
        || (rest == Some(true)
            && ((fixed.is_none() && range.is_none())
                || prefix_bits.is_some()
                || length_ref.is_some()
                || included_bits.is_some()
                || unit.is_some()))
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    if rest == Some(true) {
        if let Some(octets) = fixed {
            return Ok(OctetLowering::Fixed(OctetStringSpec {
                field: contract_field.id,
                name: contract_field.full_name.clone(),
                octets,
                rest_reserve_bits: Some(reserve_bits.unwrap_or(0)),
                at_bit,
            }));
        }
        let Some((min_octets, max_octets)) = range else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        };
        return Ok(OctetLowering::Rest(RestOctetsSpec {
            field: contract_field.id,
            name: contract_field.full_name.clone(),
            min_octets,
            max_octets: max_octets.unwrap_or(u64::MAX),
            reserve_bits: reserve_bits.unwrap_or(0),
            at_bit,
        }));
    }
    if let Some(delegate) = delegate_name {
        let Some(length) = fixed else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{}.DELEGATE", contract_field.full_name),
            ));
        };
        if length == 0
            || range.is_some()
            || prefix_bits.is_some()
            || length_ref.is_some()
            || rest.is_some()
            || reserve_bits.is_some()
            || included_bits.is_some()
            || unit.is_some()
            || length.checked_mul(8).is_none()
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{}.DELEGATE", contract_field.full_name),
            ));
        }
        return Ok(OctetLowering::Delegate {
            name: delegate,
            length,
            at_bit,
        });
    }
    match (fixed, range, prefix_bits, length_ref) {
        (Some(octets), None, None, None) => Ok(OctetLowering::Fixed(OctetStringSpec {
            field: contract_field.id,
            name: contract_field.full_name.clone(),
            octets,
            rest_reserve_bits: None,
            at_bit,
        })),
        (fixed, range, Some(prefix_bits), None) => {
            let (min_octets, max_octets) = match (fixed, range) {
                (Some(octets), None) => (octets, Some(octets)),
                (None, Some((min_octets, max_octets))) => (min_octets, max_octets),
                (None, None) => (0, None),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
            };
            let included_bits = included_bits.unwrap_or(0);
            if included_bits % 8 != 0 {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            let prefix_capacity = if prefix_bits == 64 {
                u64::MAX
            } else {
                (1u64 << prefix_bits) - 1
            };
            let Some(payload_capacity) = prefix_capacity.checked_sub(included_bits / 8) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ContradictoryOption,
                    contract_field.full_name.clone(),
                ));
            };
            if min_octets > payload_capacity {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ContradictoryOption,
                    contract_field.full_name.clone(),
                ));
            }
            let max_octets = match max_octets {
                Some(max) => max,
                None if prefix_bits < 64 => payload_capacity,
                None => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
            };
            if min_octets > max_octets {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
            Ok(OctetLowering::Prefixed(PrefixedOctetsSpec {
                field: contract_field.id,
                name: contract_field.full_name.clone(),
                prefix_bits,
                included_bits,
                min_octets,
                max_octets,
                at_bit,
            }))
        }
        (fixed, range, None, Some(length_name)) => {
            let Some(scalar_fields) = scalar_fields else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            let Some(length) = scalar_fields.get(&length_name) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            if length.primitive != PrimitiveType::Unsigned {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            let unit_bits = if unit == Some(1) { 1 } else { 8 };
            let included_bits = included_bits.unwrap_or(0);
            let cap_bits = if length.width == 64 {
                u64::MAX
            } else {
                (1u64 << length.width) - 1
            };
            let payload_cap_octets = if unit_bits == 8 {
                if included_bits % 8 != 0 {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
                let included_octets = included_bits / 8;
                let Some(capacity) = cap_bits.checked_sub(included_octets) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    ));
                };
                capacity
            } else {
                let Some(capacity_bits) = cap_bits.checked_sub(included_bits) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    ));
                };
                capacity_bits / 8
            };
            let (min_octets, max_octets) = if let Some(octets) = fixed {
                if octets > payload_cap_octets {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    ));
                }
                (octets, octets)
            } else {
                let Some((min_octets, max_octets)) = range else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                };
                (
                    min_octets,
                    match max_octets {
                        Some(max) if unit_bits == 1 => max.min(payload_cap_octets),
                        Some(max) => max,
                        None => payload_cap_octets,
                    },
                )
            };
            if min_octets > payload_cap_octets {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ContradictoryOption,
                    contract_field.full_name.clone(),
                ));
            }
            if min_octets > max_octets {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
            if max_octets.checked_mul(8).is_none() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            Ok(OctetLowering::Length(LengthOctetsSpec {
                field: contract_field.id,
                name: contract_field.full_name.clone(),
                length_field: length.field,
                length_width: length.width,
                unit_bits,
                included_bits,
                min_octets,
                max_octets,
                at_bit,
            }))
        }
        (None, Some((min_octets, max_octets)), None, None) if allow_row_bounded => {
            let max_octets = max_octets.unwrap_or(u64::MAX);
            if min_octets > max_octets || max_octets.checked_mul(8).is_none() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            Ok(OctetLowering::RowBounded(RowBoundedOctetsSpec {
                field: contract_field.id,
                name: contract_field.full_name.clone(),
                min_octets,
                max_octets,
            }))
        }
        _ => Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        )),
    }
}

fn fixed_bits(node: &CheckedNode) -> Option<u64> {
    match node {
        CheckedNode::Primitive(spec) => Some(spec.width),
        CheckedNode::PaddingBits(spec) => Some(spec.bits),
        CheckedNode::AtomicGroup { width, .. } => Some(*width),
        CheckedNode::Octets(spec) => spec.octets.checked_mul(8),
        CheckedNode::RestOctets(_) => None,
        CheckedNode::Bits(spec) => spec.octets.checked_mul(8),
        CheckedNode::PrefixedOctets(_) => None,
        CheckedNode::LengthOctets(_) => None,
        CheckedNode::MessageCall { region_bits, .. } => Some(*region_bits),
        CheckedNode::Delegate { input_bits, .. } => Some(*input_bits),
        CheckedNode::EntryDispatch(_) => None,
        CheckedNode::LengthMessageCall { region_bits, .. } => *region_bits,
        CheckedNode::PrefixedMessageCall {
            prefix_bits,
            region_bits,
            ..
        } => region_bits.and_then(|region_bits| prefix_bits.checked_add(region_bits)),
        CheckedNode::SpanAssert { .. } | CheckedNode::ScalarSpanAssert { .. } => None,
        CheckedNode::InlineChoice(spec) => Some(spec.arm_width),
        CheckedNode::RepeatedScalar(spec) => match spec.termination {
            RepeatTermination::FixedCount { count } => count.checked_mul(spec.element.width),
            _ => None,
        },
        CheckedNode::RepeatedMessage(spec) => match spec.termination {
            RepeatTermination::FixedCount { count } => count.checked_mul(spec.element_bits),
            _ => None,
        },
        CheckedNode::TableChoice(_) | CheckedNode::RepeatedPrefixedMessage(_) => None,
        CheckedNode::GuardedScalar { .. } | CheckedNode::GuardedNode { .. } => None,
        CheckedNode::Sequence { children, .. } => {
            let mut total = 0u64;
            for child in children {
                total = total.checked_add(fixed_bits(child)?)?;
            }
            Some(total)
        }
    }
}

#[allow(clippy::too_many_arguments)]
fn lower_message_call(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
    tables: &BTreeMap<String, TableSpec>,
    allow_guard: bool,
    allow_at_bit: bool,
    allow_row_frame: bool,
    scalar_fields: Option<&BTreeMap<String, PrimitiveSpec>>,
    presence_fields: Option<&BTreeMap<String, crate::value::FieldId>>,
    preceding_suffixes: &[u64],
) -> Result<CheckedNode, DescriptorError> {
    if contract_field.label != crate::descriptor::Label::Optional
        || (contract_field.proto3_optional && !allow_guard)
        || contract_field.real_oneof.is_some()
        || contract_field.extendee.is_some()
        || contract_field.kind != FieldKind::Message
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let Some(TypeRef::Message(message_id)) = contract_field.type_ref else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    };
    let mut fixed = None;
    let mut prefix_bits = None;
    let mut length_ref = None;
    let mut included_bits = None;
    let mut rest = None;
    let mut reserve_bits = None;
    let mut unit = None;
    let mut at_bit = None;
    let mut delegate_name = None;
    for option in codec_options(&source.options.decoded) {
        if option_suffix(&option.extension) == "WHEN" && allow_guard {
            continue;
        }
        if option_suffix(&option.extension) == "DELEGATE" {
            let DecodedValue::String(value) = &option.value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.DELEGATE", contract_field.full_name),
                ));
            };
            if delegate_name.replace(value.clone()).is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.DELEGATE", contract_field.full_name),
                ));
            }
            continue;
        }
        if option_suffix(&option.extension) == "LAYOUT" && allow_at_bit {
            let DecodedValue::Message { fields, .. } = &option.value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.LAYOUT", contract_field.full_name),
                ));
            };
            for field in fields {
                match field.name.as_str() {
                    "AT_BIT" => match field.value {
                        DecodedValue::Uint64(value) => at_bit = Some(value),
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("{}.LAYOUT.AT_BIT", contract_field.full_name),
                            ));
                        }
                    },
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.LAYOUT.{}", contract_field.full_name, field.name),
                        ));
                    }
                }
            }
            continue;
        }
        if option_suffix(&option.extension) != "FRAME" {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!(
                    "{}.{}",
                    contract_field.full_name,
                    option_suffix(&option.extension)
                ),
            ));
        }
        let Some(fields) = option_message_fields(option) else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                format!("{}.FRAME", contract_field.full_name),
            ));
        };
        for field in fields {
            match field.name.as_str() {
                "FIXED" => match field.value {
                    DecodedValue::Uint64(value) => fixed = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.FRAME.FIXED", contract_field.full_name),
                        ));
                    }
                },
                "PREFIX_BITS" => match field.value {
                    DecodedValue::Uint32(value) => prefix_bits = Some(u64::from(value)),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.FRAME.PREFIX_BITS", contract_field.full_name),
                        ));
                    }
                },
                "LENGTH" => {
                    let DecodedValue::Message { fields: expr, .. } = &field.value else {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.FRAME.LENGTH", contract_field.full_name),
                        ));
                    };
                    if expr.len() != 1 || expr[0].name != "REF" {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.FRAME.LENGTH", contract_field.full_name),
                        ));
                    }
                    let DecodedValue::String(name) = &expr[0].value else {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.FRAME.LENGTH.REF", contract_field.full_name),
                        ));
                    };
                    length_ref = Some(name.clone());
                }
                "INCLUDED_BITS" => match field.value {
                    DecodedValue::Uint64(value) => included_bits = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.FRAME.INCLUDED_BITS", contract_field.full_name),
                        ));
                    }
                },
                "REST" => match field.value {
                    DecodedValue::Bool(value) => rest = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.FRAME.REST", contract_field.full_name),
                        ));
                    }
                },
                "RESERVE_BITS" => match field.value {
                    DecodedValue::Uint64(value) => reserve_bits = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.FRAME.RESERVE_BITS", contract_field.full_name),
                        ));
                    }
                },
                "UNIT" => match field.value {
                    DecodedValue::Enum { number, .. } => unit = Some(number),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.FRAME.UNIT", contract_field.full_name),
                        ));
                    }
                },
                other => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.FRAME.{other}", contract_field.full_name),
                    ));
                }
            }
        }
    }
    if (fixed.is_some() && prefix_bits.is_some())
        || (rest.is_some_and(|value| !value)
            && (reserve_bits.is_some() || fixed.is_some() || prefix_bits.is_some()))
        || (rest != Some(true) && reserve_bits.is_some())
        || (rest == Some(true) && (fixed.is_some() || prefix_bits.is_some() || unit.is_some()))
        || (length_ref.is_some()
            && (fixed.is_some()
                || prefix_bits.is_some()
                || rest.is_some()
                || reserve_bits.is_some()))
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    if included_bits.is_some() && length_ref.is_none() && prefix_bits.is_none() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.FRAME.INCLUDED_BITS", contract_field.full_name),
        ));
    }
    if let Some(included) = included_bits
        && !included_bits_match(included, prefix_bits, preceding_suffixes)
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.FRAME.INCLUDED_BITS", contract_field.full_name),
        ));
    }
    let unit_bits = match unit.unwrap_or(0) {
        0 => 8u64,
        1 => 1u64,
        _ => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                format!("{}.FRAME.UNIT", contract_field.full_name),
            ));
        }
    };
    let child = contract.message_by_id(message_id).ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnresolvableDeclaredDependency,
            contract_field.full_name.clone(),
        )
    })?;
    if contract.root_is_acyclic(&child.full_name) != Some(true) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            child.full_name.clone(),
        ));
    }
    if let Some(delegate) = delegate_name {
        if fixed.is_none()
            || prefix_bits.is_some()
            || length_ref.is_some()
            || rest.is_some()
            || included_bits.is_some()
            || unit.is_some()
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{}.DELEGATE", contract_field.full_name),
            ));
        }
        return Ok(CheckedNode::Delegate {
            field: contract_field.id,
            name: contract_field.full_name.clone(),
            delegate,
            value_type: DelegateValueType::Message(message_id),
            input_bits: fixed.unwrap_or(0).checked_mul(8).ok_or_else(|| {
                plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    format!("{}.FRAME.FIXED", contract_field.full_name),
                )
            })?,
            constraint: None,
            at_bit,
        });
    }
    let child_source = find_message(contract, &child.full_name).ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InternalInvariantViolation,
            child.full_name.clone(),
        )
    })?;
    if at_bit.is_some()
        && (included_bits.is_some()
            || (fixed.is_none() && rest.is_none() && prefix_bits.is_none() && length_ref.is_none()))
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.LAYOUT.AT_BIT", contract_field.full_name),
        ));
    }
    let body = lower_sequence(
        artifact,
        budget,
        contract,
        child,
        child_source,
        tables,
        scalar_fields,
        presence_fields,
    )?;
    let body_bits = fixed_bits(&body);
    if rest == Some(true) {
        let Some(body_bits) = body_bits else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                child.full_name.clone(),
            ));
        };
        if body_bits == 0 {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
        return Ok(CheckedNode::MessageCall {
            message: message_id,
            full_name: child.full_name.clone(),
            field: contract_field.id,
            scoped: false,
            region_bits: body_bits,
            rest_reserve_bits: Some(reserve_bits.unwrap_or(0)),
            at_bit,
            body: Box::new(body),
        });
    }
    if let Some(length_name) = length_ref {
        if body_bits == Some(0) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
        let Some(scalar_fields) = scalar_fields else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        };
        let Some(length) = scalar_fields.get(&length_name) else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        };
        if length.primitive != PrimitiveType::Unsigned {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
        let included_bits = included_bits.unwrap_or(0);
        let capacity = if length.width == 64 {
            u64::MAX
        } else {
            (1u64 << length.width) - 1
        };
        match body_bits {
            Some(body_bits) => {
                let total_bits = included_bits.checked_add(body_bits).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    )
                })?;
                let length_units = if unit_bits == 8 {
                    if total_bits % 8 != 0 {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            contract_field.full_name.clone(),
                        ));
                    }
                    total_bits / 8
                } else {
                    total_bits
                };
                if length_units > capacity {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    ));
                }
                return Ok(CheckedNode::LengthMessageCall {
                    message: message_id,
                    full_name: child.full_name.clone(),
                    field: contract_field.id,
                    scoped: false,
                    region_bits: Some(body_bits),
                    length_field: length.field,
                    length_width: length.width,
                    unit_bits,
                    included_bits,
                    length_units: Some(length_units),
                    at_bit,
                    body: Box::new(body),
                });
            }
            None => {
                let max_bits = capacity.checked_mul(unit_bits).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    )
                })?;
                if included_bits > max_bits {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    ));
                }
                return Ok(CheckedNode::LengthMessageCall {
                    message: message_id,
                    full_name: child.full_name.clone(),
                    field: contract_field.id,
                    scoped: false,
                    region_bits: None,
                    length_field: length.field,
                    length_width: length.width,
                    unit_bits,
                    included_bits,
                    length_units: None,
                    at_bit,
                    body: Box::new(body),
                });
            }
        }
    }
    if let Some(prefix_bits) = prefix_bits {
        let included_bits = included_bits.unwrap_or(0);
        match body_bits {
            Some(body_bits) => {
                let total_bits = included_bits.checked_add(body_bits).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ArithmeticOverflow,
                        contract_field.full_name.clone(),
                    )
                })?;
                if prefix_bits == 0
                    || prefix_bits > 64
                    || body_bits == 0
                    || total_bits % unit_bits != 0
                {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
                let length = total_bits / unit_bits;
                if prefix_bits < 64 && length >= (1u64 << prefix_bits) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_field.full_name.clone(),
                    ));
                }
                return Ok(CheckedNode::PrefixedMessageCall {
                    message: message_id,
                    full_name: child.full_name.clone(),
                    field: contract_field.id,
                    scoped: false,
                    prefix_bits,
                    unit_bits,
                    included_bits,
                    region_bits: Some(body_bits),
                    length_units: Some(length),
                    min_units: None,
                    max_units: None,
                    at_bit,
                    body: Box::new(body),
                });
            }
            None => {
                if prefix_bits == 0 || prefix_bits > 64 {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
                let max_units = if prefix_bits == 64 {
                    u64::MAX
                } else {
                    (1u64 << prefix_bits) - 1
                };
                let max_bits = max_units.checked_mul(unit_bits).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    )
                })?;
                if included_bits > max_bits {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ContradictoryOption,
                        contract_field.full_name.clone(),
                    ));
                }
                return Ok(CheckedNode::PrefixedMessageCall {
                    message: message_id,
                    full_name: child.full_name.clone(),
                    field: contract_field.id,
                    scoped: false,
                    prefix_bits,
                    unit_bits,
                    included_bits,
                    region_bits: None,
                    length_units: None,
                    min_units: None,
                    max_units: None,
                    at_bit,
                    body: Box::new(body),
                });
            }
        }
    }
    if allow_row_frame
        && fixed.is_none()
        && prefix_bits.is_none()
        && length_ref.is_none()
        && rest.is_none()
        && unit.is_none()
    {
        let Some(body_bits) = body_bits else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                child.full_name.clone(),
            ));
        };
        if body_bits == 0 || body_bits % 8 != 0 {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
        return Ok(CheckedNode::MessageCall {
            message: message_id,
            full_name: child.full_name.clone(),
            field: contract_field.id,
            scoped: false,
            region_bits: body_bits,
            rest_reserve_bits: None,
            at_bit: None,
            body: Box::new(body),
        });
    }
    let fixed = fixed.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        )
    })?;
    let Some(body_bits) = body_bits else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            child.full_name.clone(),
        ));
    };
    let region_bits = fixed.checked_mul(unit_bits).ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::ArithmeticOverflow,
            contract_field.full_name.clone(),
        )
    })?;
    if region_bits == 0 || body_bits != region_bits {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            child.full_name.clone(),
        ));
    }
    Ok(CheckedNode::MessageCall {
        message: message_id,
        full_name: child.full_name.clone(),
        field: contract_field.id,
        scoped: false,
        region_bits,
        rest_reserve_bits: None,
        at_bit,
        body: Box::new(body),
    })
}

fn derive_measure_octets(source: &crate::descriptor::FieldDescriptor) -> Option<String> {
    for option in codec_options(&source.options.decoded) {
        if option_suffix(&option.extension) != "DERIVE" {
            continue;
        }
        let Some(fields) = option_message_fields(option) else {
            continue;
        };
        if fields.len() == 1
            && fields[0].name == "MEASURE_OCTETS"
            && let DecodedValue::String(target) = &fields[0].value
        {
            return Some(target.clone());
        }
    }
    None
}

fn lower_carrier_spec(
    artifact: &str,
    budget: Budget,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
) -> Result<PrimitiveSpec, DescriptorError> {
    if contract_field.label != crate::descriptor::Label::Optional
        || contract_field.real_oneof.is_some()
        || contract_field.extendee.is_some()
        || contract_field.type_ref.is_some()
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let primitive = match contract_field.kind {
        FieldKind::Uint32 | FieldKind::Uint64 => PrimitiveType::Unsigned,
        _ => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
    };
    let mut width = None;
    let mut derive = false;
    for option in codec_options(&source.options.decoded) {
        match option_suffix(&option.extension) {
            "BITS" => match option.value {
                DecodedValue::Uint32(value) => width = Some(u64::from(value)),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.BITS", contract_field.full_name),
                    ));
                }
            },
            "DERIVE" => derive = true,
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!(
                        "{}.{}",
                        contract_field.full_name,
                        option_suffix(&option.extension)
                    ),
                ));
            }
        }
    }
    let width = width.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        )
    })?;
    if !derive || width == 0 || width > 64 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    Ok(PrimitiveSpec {
        field: contract_field.id,
        name: contract_field.full_name.clone(),
        width,
        primitive,
        byte_order: ByteOrder::Big,
        bit_order: BitOrder::MsbFirst,
        at_bit: None,
        constraint: None,
        enum_id: None,
        enum_values: Vec::new(),
    })
}

fn lower_scalar_span_body(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
) -> Result<(PrimitiveSpec, u64, bool), DescriptorError> {
    if contract_field.label != crate::descriptor::Label::Optional
        || contract_field.proto3_optional
        || contract_field.real_oneof.is_some()
        || contract_field.extendee.is_some()
        || (contract_field.type_ref.is_some()
            && (contract_field.kind != FieldKind::Enum
                || !matches!(contract_field.type_ref, Some(TypeRef::Enum(_)))))
        || !matches!(
            contract_field.kind,
            FieldKind::Uint32
                | FieldKind::Uint64
                | FieldKind::Int32
                | FieldKind::Int64
                | FieldKind::Sint32
                | FieldKind::Sint64
                | FieldKind::Enum
        )
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let mut width = None;
    let mut prefix_bits = None;
    let mut ignore_suffix = None;
    let mut little_endian = false;
    let mut lsb_first = false;
    for option in codec_options(&source.options.decoded) {
        match option_suffix(&option.extension) {
            "BITS" => match option.value {
                DecodedValue::Uint32(value) => width = Some(u64::from(value)),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.BITS", contract_field.full_name),
                    ));
                }
            },
            "LAYOUT" => {
                let DecodedValue::Message { fields, .. } = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.LAYOUT", contract_field.full_name),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "LITTLE_ENDIAN" => match field.value {
                            DecodedValue::Bool(value) => little_endian = value,
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.LITTLE_ENDIAN", contract_field.full_name),
                                ));
                            }
                        },
                        "LSB_FIRST" => match field.value {
                            DecodedValue::Bool(value) => lsb_first = value,
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.LSB_FIRST", contract_field.full_name),
                                ));
                            }
                        },
                        "GROUP_BITS" | "AT_BIT" => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.LAYOUT.{}", contract_field.full_name, field.name),
                            ));
                        }
                        other => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.LAYOUT.{other}", contract_field.full_name),
                            ));
                        }
                    }
                }
            }
            "FRAME" => {
                let Some(fields) = option_message_fields(option) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.FRAME", contract_field.full_name),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "PREFIX_BITS" => match field.value {
                            DecodedValue::Uint32(value) => prefix_bits = Some(u64::from(value)),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.PREFIX_BITS", contract_field.full_name),
                                ));
                            }
                        },
                        "IGNORE_SUFFIX" => match field.value {
                            DecodedValue::Bool(value) => ignore_suffix = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.FRAME.IGNORE_SUFFIX", contract_field.full_name),
                                ));
                            }
                        },
                        other => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.FRAME.{other}", contract_field.full_name),
                            ));
                        }
                    }
                }
            }
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!(
                        "{}.{}",
                        contract_field.full_name,
                        option_suffix(&option.extension)
                    ),
                ));
            }
        }
    }
    let width = width.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        )
    })?;
    let prefix_bits = prefix_bits.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        )
    })?;
    if width != 8 || prefix_bits == 0 || prefix_bits > 64 || prefix_bits % 8 != 0 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let ignore_suffix = ignore_suffix.unwrap_or(false);
    let primitive = match contract_field.kind {
        FieldKind::Uint32 | FieldKind::Uint64 => PrimitiveType::Unsigned,
        FieldKind::Int32 | FieldKind::Int64 | FieldKind::Sint32 | FieldKind::Sint64 => {
            PrimitiveType::Signed
        }
        FieldKind::Enum => PrimitiveType::Enum,
        _ => unreachable!("guarded scalar span body kinds"),
    };
    let (enum_id, enum_values) = if primitive == PrimitiveType::Enum {
        let (enum_id, enum_values) =
            lower_enum_mapping(artifact, budget, contract, contract_field, width)?;
        (Some(enum_id), enum_values)
    } else {
        (None, Vec::new())
    };
    Ok((
        PrimitiveSpec {
            field: contract_field.id,
            name: contract_field.full_name.clone(),
            width,
            primitive,
            byte_order: if little_endian {
                ByteOrder::Little
            } else {
                ByteOrder::Big
            },
            bit_order: if lsb_first {
                BitOrder::LsbFirst
            } else {
                BitOrder::MsbFirst
            },
            at_bit: None,
            constraint: None,
            enum_id,
            enum_values,
        },
        prefix_bits,
        ignore_suffix,
    ))
}

fn collect_uint32(value: &DecodedValue, out: &mut Vec<u64>) -> bool {
    match value {
        DecodedValue::Uint32(value) => {
            out.push(u64::from(*value));
            true
        }
        DecodedValue::List(values) => {
            for value in values {
                let DecodedValue::Uint32(value) = value else {
                    return false;
                };
                out.push(u64::from(*value));
            }
            true
        }
        _ => false,
    }
}

fn collect_uint64(value: &DecodedValue, out: &mut Vec<u64>) -> bool {
    match value {
        DecodedValue::Uint64(value) => {
            out.push(*value);
            true
        }
        DecodedValue::List(values) => {
            for value in values {
                let DecodedValue::Uint64(value) = value else {
                    return false;
                };
                out.push(*value);
            }
            true
        }
        _ => false,
    }
}

fn parse_table_row(
    artifact: &str,
    budget: Budget,
    value: &DecodedValue,
    table_name: &str,
) -> Result<RawTableRow, DescriptorError> {
    let DecodedValue::Message { fields, .. } = value else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("profile.SET.{table_name}.ROW"),
        ));
    };
    let mut id = None;
    let mut keys = Vec::new();
    let mut member = None;
    let mut entry = None;
    let mut action = 0i32;
    let mut receive_only = false;
    let mut otherwise = false;
    let mut masks = Vec::new();
    let mut priority = None;
    let mut frame_prefix_bits = None;
    let mut limit = None;
    let mut first = false;
    let mut skip_on_range = None;
    let mut skip_on_check = Vec::new();
    for field in fields {
        match field.name.as_str() {
            "ID" => match &field.value {
                DecodedValue::String(value) => id = Some(value.clone()),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.ID"),
                    ));
                }
            },
            "KEY" => {
                if !collect_uint64(&field.value, &mut keys) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.KEY"),
                    ));
                }
            }
            "MEMBER" => match field.value {
                DecodedValue::Uint32(value) => member = Some(value),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.MEMBER"),
                    ));
                }
            },
            "ENTRY" => match &field.value {
                DecodedValue::String(value) => entry = Some(value.clone()),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.ENTRY"),
                    ));
                }
            },
            "ACTION" => match &field.value {
                DecodedValue::Enum { number, .. } => action = *number,
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.ACTION"),
                    ));
                }
            },
            "RECEIVE_ONLY" => match field.value {
                DecodedValue::Bool(value) => receive_only = value,
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.RECEIVE_ONLY"),
                    ));
                }
            },
            "OTHERWISE" => match field.value {
                DecodedValue::Bool(value) => otherwise = value,
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.OTHERWISE"),
                    ));
                }
            },
            "MASK" => {
                if !collect_uint64(&field.value, &mut masks) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.MASK"),
                    ));
                }
            }
            "PRIORITY" => match field.value {
                DecodedValue::Uint32(value) => priority = Some(value),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.PRIORITY"),
                    ));
                }
            },
            "LIMIT" => match field.value {
                DecodedValue::Uint64(value) => limit = Some(value),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.LIMIT"),
                    ));
                }
            },
            "FIRST" => match field.value {
                DecodedValue::Bool(value) => first = value,
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.FIRST"),
                    ));
                }
            },
            "SKIP_ON_RANGE" => match &field.value {
                DecodedValue::String(value) if skip_on_range.is_none() && !value.is_empty() => {
                    skip_on_range = Some(value.clone());
                }
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.SKIP_ON_RANGE"),
                    ));
                }
            },
            "SKIP_ON_CHECK" => match &field.value {
                DecodedValue::String(value) if !value.is_empty() => {
                    skip_on_check.push(value.clone());
                }
                DecodedValue::List(values) => {
                    for value in values {
                        let DecodedValue::String(value) = value else {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("profile.SET.{table_name}.ROW.SKIP_ON_CHECK"),
                            ));
                        };
                        if value.is_empty() {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("profile.SET.{table_name}.ROW.SKIP_ON_CHECK"),
                            ));
                        }
                        skip_on_check.push(value.clone());
                    }
                }
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.SKIP_ON_CHECK"),
                    ));
                }
            },
            "FRAME" => {
                let DecodedValue::Message { fields, .. } = &field.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{table_name}.ROW.FRAME"),
                    ));
                };
                for frame_field in fields {
                    if frame_field.name != "PREFIX_BITS" {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("profile.SET.{table_name}.ROW.FRAME.{}", frame_field.name),
                        ));
                    }
                    let DecodedValue::Uint32(value) = frame_field.value else {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("profile.SET.{table_name}.ROW.FRAME.PREFIX_BITS"),
                        ));
                    };
                    frame_prefix_bits = Some(u64::from(value));
                }
            }
            other => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{table_name}.ROW.{other}"),
                ));
            }
        }
    }
    let id = id.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("profile.SET.{table_name}.ROW.ID"),
        )
    })?;
    if id.is_empty() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("profile.SET.{table_name}.ROW.ID"),
        ));
    }
    if entry.as_deref().is_some_and(str::is_empty) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("profile.SET.{table_name}.ROW.ENTRY"),
        ));
    }
    if frame_prefix_bits.is_some_and(|bits| bits == 0 || bits > 64) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("profile.SET.{table_name}.ROW.FRAME.PREFIX_BITS"),
        ));
    }
    if otherwise {
        if !keys.is_empty() || !masks.is_empty() || priority.is_some() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("profile.SET.{table_name}.ROW.OTHERWISE"),
            ));
        }
        match action {
            0 if entry.is_some() && member.is_none() => {}
            0 if member.is_some() && entry.is_none() => {}
            1 if frame_prefix_bits.is_none() && entry.is_none() && member.is_none() => {}
            2 if frame_prefix_bits.is_some() && entry.is_none() && member.is_none() => {}
            3 if frame_prefix_bits.is_none() && member.is_none() => {}
            4 if frame_prefix_bits.is_none() && member.is_none() => {}
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{table_name}.ROW.ACTION"),
                ));
            }
        }
    } else {
        match action {
            0 if member.is_none() && entry.is_none() => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{table_name}.ROW.MEMBER"),
                ));
            }
            0 if member.is_some() && entry.is_some() => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("profile.SET.{table_name}.ROW.ENTRY"),
                ));
            }
            0 => {}
            1 if member.is_some() || entry.is_some() => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("profile.SET.{table_name}.ROW.MEMBER"),
                ));
            }
            1 if frame_prefix_bits.is_some() => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{table_name}.ROW.FRAME"),
                ));
            }
            1 => {}
            2 if member.is_some() || entry.is_some() || frame_prefix_bits.is_none() => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{table_name}.ROW.FRAME"),
                ));
            }
            2 => {}
            3 if member.is_some() || entry.is_some() || frame_prefix_bits.is_some() => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{table_name}.ROW.ACTION"),
                ));
            }
            3 => {}
            4 if member.is_some() || entry.is_some() || frame_prefix_bits.is_some() => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{table_name}.ROW.ACTION"),
                ));
            }
            4 => {}
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{table_name}.ROW.ACTION"),
                ));
            }
        }
    }
    if first && limit.is_none() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("profile.SET.{table_name}.ROW.FIRST"),
        ));
    }
    if (first || limit.is_some()) && member.is_none() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("profile.SET.{table_name}.ROW.LIMIT"),
        ));
    }
    if (skip_on_range.is_some() || !skip_on_check.is_empty())
        && (member.is_none() || frame_prefix_bits.is_none())
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("profile.SET.{table_name}.ROW.SKIP_ON_RANGE"),
        ));
    }
    for (index, check) in skip_on_check.iter().enumerate() {
        if skip_on_check[..index].iter().any(|other| other == check) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                format!("profile.SET.{table_name}.ROW.SKIP_ON_CHECK"),
            ));
        }
    }
    Ok(RawTableRow {
        id,
        keys,
        member,
        entry,
        receive_only,
        otherwise,
        masks,
        priority,
        skip: action == 2,
        unsupported: action == 4,
        denied: action == 3,
        frame_prefix_bits,
        limit,
        first,
        skip_on_range,
        skip_on_check,
    })
}

fn parse_profile_table(
    artifact: &str,
    budget: Budget,
    value: &DecodedValue,
    tables: &mut BTreeMap<String, TableSpec>,
) -> Result<(), DescriptorError> {
    let DecodedValue::Message { fields, .. } = value else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            "profile.SET".to_string(),
        ));
    };
    let mut name = None;
    let mut widths = Vec::new();
    let mut rows = Vec::new();
    for field in fields {
        match field.name.as_str() {
            "NAME" => match &field.value {
                DecodedValue::String(value) => name = Some(value.clone()),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        "profile.SET.NAME".to_string(),
                    ));
                }
            },
            "WIDTH" => {
                if !collect_uint32(&field.value, &mut widths) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        "profile.SET.WIDTH".to_string(),
                    ));
                }
            }
            "ROW" => {
                let table_name = name.as_deref().unwrap_or("unknown");
                rows.push(parse_table_row(artifact, budget, &field.value, table_name)?);
            }
            other => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{other}"),
                ));
            }
        }
    }
    let name = name.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.SET.NAME".to_string(),
        )
    })?;
    if name.is_empty() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            "profile.SET.NAME".to_string(),
        ));
    }
    if widths.is_empty() || widths.iter().any(|width| *width == 0 || *width > 64) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("profile.SET.{name}.WIDTH"),
        ));
    }
    let width = widths.iter().try_fold(0u64, |total, width| {
        total.checked_add(*width).filter(|total| *total <= 64)
    });
    let Some(width) = width else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("profile.SET.{name}.WIDTH"),
        ));
    };
    if rows.is_empty() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("profile.SET.{name}.ROW"),
        ));
    }
    let columns = widths;
    let mut packed_rows = Vec::with_capacity(rows.len());
    for row in rows {
        if row.otherwise {
            packed_rows.push(TableRowSpec {
                id: row.id,
                case: 0,
                member: row.member,
                entry: row.entry,
                receive_only: row.receive_only,
                otherwise: true,
                mask: None,
                priority: row.priority,
                skip: row.skip,
                unsupported: row.unsupported,
                denied: row.denied,
                frame_prefix_bits: row.frame_prefix_bits,
                limit: row.limit,
                first: row.first,
                skip_on_range: row.skip_on_range,
                skip_on_check: row.skip_on_check,
            });
            continue;
        }
        if row.keys.len() != columns.len() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("profile.SET.{name}.ROW.KEY"),
            ));
        }
        if !row.masks.is_empty() && row.masks.len() != columns.len() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("profile.SET.{name}.ROW.MASK"),
            ));
        }
        let mut case = 0u64;
        let mut mask = 0u64;
        for (index, column) in columns.iter().enumerate() {
            let column_mask = if *column == 64 {
                u64::MAX
            } else {
                (1u64 << *column) - 1
            };
            let key = row.keys[index];
            let field_mask = row.masks.get(index).copied().unwrap_or(column_mask);
            if (*column < 64 && (key > column_mask || field_mask > column_mask))
                || key & !field_mask != 0
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("profile.SET.{name}.ROW.MASK"),
                ));
            }
            if *column == 64 {
                case = key;
                mask = field_mask;
            } else {
                case = (case << *column) | key;
                mask = (mask << *column) | field_mask;
            }
        }
        packed_rows.push(TableRowSpec {
            id: row.id,
            case,
            member: row.member,
            entry: row.entry,
            receive_only: row.receive_only,
            otherwise: false,
            mask: Some(mask),
            priority: row.priority,
            skip: row.skip,
            unsupported: row.unsupported,
            denied: row.denied,
            frame_prefix_bits: row.frame_prefix_bits,
            limit: row.limit,
            first: row.first,
            skip_on_range: row.skip_on_range,
            skip_on_check: row.skip_on_check,
        });
    }
    let mut rows = packed_rows;
    let full_mask = if width == 64 {
        u64::MAX
    } else {
        (1u64 << width) - 1
    };
    let priority_mode = rows
        .iter()
        .any(|row| !row.otherwise && row.priority.is_some());
    let mut ids = Vec::new();
    let mut domains: Vec<(u64, u64)> = Vec::new();
    let mut priorities = Vec::new();
    let mut otherwise_count = 0usize;
    if priority_mode {
        for row in &rows {
            if row.otherwise {
                continue;
            }
            let Some(priority) = row.priority else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.SET.{name}.ROW.PRIORITY"),
                ));
            };
            if priorities.contains(&priority) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("profile.SET.{name}.ROW.PRIORITY"),
                ));
            }
            priorities.push(priority);
        }
    }
    for row in &mut rows {
        if ids.contains(&row.id) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                format!("profile.SET.{name}.ROW.ID"),
            ));
        }
        ids.push(row.id.clone());
        if row.otherwise {
            otherwise_count += 1;
            if otherwise_count > 1 {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("profile.SET.{name}.ROW.OTHERWISE"),
                ));
            }
            continue;
        }
        if width < 64 && row.case > full_mask {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                format!("profile.SET.{name}.ROW.KEY"),
            ));
        }
        let mask = row.mask.unwrap_or(full_mask);
        if (width < 64 && mask > full_mask) || row.case & !mask != 0 {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                format!("profile.SET.{name}.ROW.MASK"),
            ));
        }
        row.mask = Some(mask);
        if !priority_mode {
            for (case, other_mask) in &domains {
                if ((row.case ^ *case) & mask & *other_mask) == 0 {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("profile.SET.{name}.ROW.KEY"),
                    ));
                }
            }
            domains.push((row.case, mask));
        }
    }
    rows.sort_by_key(|row| (row.otherwise, row.priority.unwrap_or(0)));
    if tables
        .insert(
            name.clone(),
            TableSpec {
                width,
                columns,
                rows,
            },
        )
        .is_some()
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("profile.SET.{name}.NAME"),
        ));
    }
    Ok(())
}

#[derive(Clone, Debug, Eq, PartialEq)]
enum KeySelector {
    Ref(String),
    Constant(u64),
    Peek { offset: u64, width: u64 },
}

fn parse_key_selector(value: &DecodedValue) -> Option<KeySelector> {
    let DecodedValue::Message { fields, .. } = value else {
        return None;
    };
    if fields.len() != 1 {
        return None;
    }
    match fields[0].name.as_str() {
        "REF" => match &fields[0].value {
            DecodedValue::String(reference) => Some(KeySelector::Ref(reference.clone())),
            _ => None,
        },
        "U" => match fields[0].value {
            DecodedValue::Uint64(value) => Some(KeySelector::Constant(value)),
            _ => None,
        },
        "PEEK" => {
            let DecodedValue::Message {
                fields: probe_fields,
                ..
            } = &fields[0].value
            else {
                return None;
            };
            let mut offset = None;
            let mut width = None;
            for field in probe_fields {
                let value = match field.value {
                    DecodedValue::Uint32(value) => u64::from(value),
                    DecodedValue::Uint64(value) => value,
                    _ => return None,
                };
                match field.name.as_str() {
                    "OFFSET" if offset.is_none() => offset = Some(value),
                    "WIDTH" if width.is_none() => width = Some(value),
                    _ => return None,
                }
            }
            let width = width.filter(|width| (1..=64).contains(width))?;
            Some(KeySelector::Peek {
                offset: offset.unwrap_or(0),
                width,
            })
        }
        _ => None,
    }
}

#[allow(clippy::too_many_arguments)]
fn lower_table_arm(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    tables: &BTreeMap<String, TableSpec>,
    preceding_suffixes: &[u64],
    row_frame: bool,
) -> Result<TableArmSpec, DescriptorError> {
    if contract_field.label != crate::descriptor::Label::Optional
        || contract_field.proto3_optional
        || contract_field.real_oneof.is_none()
        || contract_field.extendee.is_some()
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let mut field = contract_field.clone();
    field.real_oneof = None;
    if contract_field.kind == FieldKind::Message {
        let table_delegate =
            delegate_option_name(artifact, budget, source, &contract_field.full_name)?.is_some();
        let child = lower_message_call(
            artifact,
            budget,
            contract,
            &field,
            source,
            tables,
            false,
            table_delegate,
            row_frame,
            Some(scalar_fields),
            None,
            preceding_suffixes,
        )?;
        return match child {
            CheckedNode::MessageCall {
                message,
                full_name,
                field: _,
                scoped: _,
                region_bits,
                rest_reserve_bits,
                at_bit,
                body,
            } => Ok(TableArmSpec::Message {
                field: contract_field.id,
                name: contract_field.full_name.clone(),
                width: region_bits,
                body: Box::new(CheckedNode::MessageCall {
                    message,
                    full_name,
                    field: contract_field.id,
                    scoped: false,
                    region_bits,
                    rest_reserve_bits,
                    at_bit,
                    body,
                }),
                plan_node: None,
            }),
            CheckedNode::Delegate {
                delegate,
                value_type,
                input_bits,
                at_bit,
                ..
            } => {
                if input_bits == 0 || input_bits % 8 != 0 {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
                Ok(TableArmSpec::Message {
                    field: contract_field.id,
                    name: contract_field.full_name.clone(),
                    width: input_bits,
                    body: Box::new(CheckedNode::Delegate {
                        field: contract_field.id,
                        name: contract_field.full_name.clone(),
                        delegate,
                        value_type,
                        input_bits,
                        constraint: None,
                        at_bit,
                    }),
                    plan_node: None,
                })
            }
            CheckedNode::LengthMessageCall {
                length_field,
                length_width,
                unit_bits,
                included_bits: 0,
                region_bits,
                length_units,
                body,
                ..
            } => {
                let max_units = if length_width == 64 {
                    u64::MAX
                } else {
                    (1u64 << length_width) - 1
                };
                let max_width = max_units.checked_mul(unit_bits).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ArithmeticOverflow,
                        contract_field.full_name.clone(),
                    )
                })?;
                let (width, length_units) = match (region_bits, length_units) {
                    (Some(width), Some(length_units)) => (Some(width), Some(length_units)),
                    (None, None) => (None, None),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_field.full_name.clone(),
                        ));
                    }
                };
                if width.is_some_and(|width| width > max_width) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_field.full_name.clone(),
                    ));
                }
                Ok(TableArmSpec::LengthMessage {
                    field: contract_field.id,
                    name: contract_field.full_name.clone(),
                    length_field,
                    length_width,
                    unit_bits,
                    included_bits: 0,
                    length_units,
                    width,
                    max_width,
                    body,
                    plan_node: None,
                })
            }
            CheckedNode::PrefixedMessageCall {
                prefix_bits,
                unit_bits,
                included_bits,
                region_bits,
                body,
                ..
            } => {
                let (min_units, max_units) = match region_bits {
                    Some(bits) => {
                        let Some(total_bits) = bits.checked_add(included_bits) else {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::ArithmeticOverflow,
                                contract_field.full_name.clone(),
                            ));
                        };
                        let Some(units) = total_bits
                            .checked_div(unit_bits)
                            .filter(|_| total_bits % unit_bits == 0)
                        else {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                contract_field.full_name.clone(),
                            ));
                        };
                        (units, units)
                    }
                    None => (
                        0,
                        if prefix_bits == 64 {
                            u64::MAX
                        } else {
                            (1u64 << prefix_bits) - 1
                        },
                    ),
                };
                if min_units > max_units
                    || max_units
                        .checked_mul(unit_bits)
                        .is_none_or(|bits| included_bits > bits)
                {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
                Ok(TableArmSpec::PrefixedMessage {
                    field: contract_field.id,
                    name: contract_field.full_name.clone(),
                    prefix_bits,
                    unit_bits,
                    included_bits,
                    min_units,
                    max_units,
                    body,
                    plan_node: None,
                })
            }
            _ => Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            )),
        };
    }
    if contract_field.kind == FieldKind::Bytes {
        let table_delegate =
            delegate_option_name(artifact, budget, source, &contract_field.full_name)?.is_some();
        if let Some(bits) = lower_bit_string(artifact, budget, &field, source, false, false)? {
            if bits.octets.checked_mul(8).is_none() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    contract_field.full_name.clone(),
                ));
            }
            return Ok(TableArmSpec::Bits(bits));
        }
        return match lower_octets(
            artifact,
            budget,
            &field,
            source,
            false,
            table_delegate,
            row_frame,
            Some(scalar_fields),
            &[],
        )? {
            OctetLowering::Fixed(spec) if spec.octets > 0 && spec.rest_reserve_bits.is_none() => {
                Ok(TableArmSpec::Octets(spec))
            }
            OctetLowering::Prefixed(spec)
                if spec
                    .max_octets
                    .checked_mul(8)
                    .and_then(|bits| spec.prefix_bits.checked_add(bits))
                    .is_some() =>
            {
                Ok(TableArmSpec::PrefixedOctets(spec))
            }
            OctetLowering::Length(spec) if spec.max_octets.checked_mul(8).is_some() => {
                Ok(TableArmSpec::LengthOctets(spec))
            }
            OctetLowering::RowBounded(spec) if spec.max_octets.checked_mul(8).is_some() => {
                Ok(TableArmSpec::RowBoundedOctets(spec))
            }
            OctetLowering::Delegate {
                name: delegate,
                length,
                at_bit,
            } => {
                let input_bits = length.checked_mul(8).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ArithmeticOverflow,
                        contract_field.full_name.clone(),
                    )
                })?;
                Ok(TableArmSpec::Message {
                    field: contract_field.id,
                    name: contract_field.full_name.clone(),
                    width: input_bits,
                    body: Box::new(CheckedNode::Delegate {
                        field: contract_field.id,
                        name: contract_field.full_name.clone(),
                        delegate,
                        value_type: DelegateValueType::Bytes { length },
                        input_bits,
                        constraint: None,
                        at_bit,
                    }),
                    plan_node: None,
                })
            }
            _ => Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            )),
        };
    }
    let (spec, group_bits) = lower_primitive(artifact, budget, contract, &field, source, false)?;
    if group_bits.is_some() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    if let Some(delegate) =
        delegate_option_name(artifact, budget, source, &contract_field.full_name)?
    {
        if spec.byte_order != ByteOrder::Big
            || spec.bit_order != BitOrder::MsbFirst
            || spec.width == 0
            || spec.width % 8 != 0
            || scalar_delegate_value_type(&spec).is_none()
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{}.DELEGATE", contract_field.full_name),
            ));
        }
        return Ok(TableArmSpec::Message {
            field: contract_field.id,
            name: contract_field.full_name.clone(),
            width: spec.width,
            body: Box::new(CheckedNode::Delegate {
                field: contract_field.id,
                name: contract_field.full_name.clone(),
                delegate,
                value_type: scalar_delegate_value_type(&spec)
                    .expect("validated scalar delegate type"),
                input_bits: spec.width,
                constraint: spec.constraint.clone(),
                at_bit: spec.at_bit,
            }),
            plan_node: None,
        });
    }
    if spec.at_bit.is_some() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    Ok(TableArmSpec::Scalar(spec))
}

#[allow(clippy::too_many_arguments)]
fn table_arm_message_name(arm: &TableArmSpec, contract: &SourceContract) -> Option<String> {
    let field = contract
        .messages
        .iter()
        .flat_map(|message| message.fields.iter())
        .find(|field| field.id == arm.field())?;
    let Some(TypeRef::Message(message_id)) = field.type_ref else {
        return None;
    };
    Some(contract.message_by_id(message_id)?.full_name.clone())
}

fn fixed_message_arm_details<'a>(
    arm: &'a TableArmSpec,
    contract: &SourceContract,
) -> Option<(String, &'a [ExitCheck])> {
    match arm {
        TableArmSpec::Message { body, .. } => {
            let CheckedNode::MessageCall {
                full_name,
                body: inner,
                ..
            } = body.as_ref()
            else {
                return None;
            };
            let CheckedNode::Sequence { checks, .. } = inner.as_ref() else {
                return None;
            };
            Some((full_name.clone(), checks))
        }
        TableArmSpec::LengthMessage { body, .. } | TableArmSpec::PrefixedMessage { body, .. } => {
            let CheckedNode::Sequence { checks, .. } = body.as_ref() else {
                return None;
            };
            Some((table_arm_message_name(arm, contract)?, checks))
        }
        _ => None,
    }
}

fn resolve_skip_on_range(
    arm: &TableArmSpec,
    path: &str,
    contract: &SourceContract,
) -> Option<String> {
    let (member, tail) = path.split_once('.')?;
    if member.is_empty() || tail.is_empty() || tail.contains('.') {
        return None;
    }
    if arm.name().rsplit('.').next() != Some(member) {
        return None;
    }
    let (child_name, _) = fixed_message_arm_details(arm, contract)?;
    let message = contract.message(&child_name)?;
    let field = message.fields.iter().find(|field| field.name == tail)?;
    if !matches!(
        field.kind,
        FieldKind::Int64
            | FieldKind::Uint64
            | FieldKind::Int32
            | FieldKind::Bool
            | FieldKind::Uint32
            | FieldKind::Enum
            | FieldKind::Sfixed32
            | FieldKind::Sfixed64
            | FieldKind::Sint32
            | FieldKind::Sint64
    ) {
        return None;
    }
    Some(field.full_name.clone())
}

#[allow(clippy::too_many_arguments, clippy::type_complexity)]
fn lower_table_choice(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_message: &ContractMessage,
    source: &MessageDescriptor,
    oneof: &crate::descriptor::OneofDescriptor,
    members: &[usize],
    tables: &BTreeMap<String, TableSpec>,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    table_name: &str,
    key_selectors: &[KeySelector],
    prefix_bits: Option<u64>,
    preceding_suffixes: &[u64],
) -> Result<CheckedNode, DescriptorError> {
    let Some(table) = tables.get(table_name) else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnresolvedReference,
            format!("{}.CHOICE.TABLE[{table_name}]", oneof.name),
        ));
    };
    if table.rows.iter().any(|row| row.entry.is_some()) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.CHOICE.TABLE", oneof.name),
        ));
    }
    let (selectors, selector_name, prefix_bits) = if let Some(prefix) = prefix_bits {
        if !key_selectors.is_empty()
            || prefix == 0
            || prefix > 64
            || prefix != table.width
            || table.columns.len() != 1
            || table
                .rows
                .iter()
                .any(|row| row.otherwise && row.member.is_some() && !row.receive_only)
            || table.rows.iter().any(|row| {
                (row.member.is_some() && row.skip)
                    || (row.member.is_none() && !row.skip && row.frame_prefix_bits.is_some())
            })
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{}.CHOICE.PREFIX_BITS", oneof.name),
            ));
        }
        let priority_mode = table
            .rows
            .iter()
            .any(|row| !row.otherwise && row.priority.is_some());
        if priority_mode {
            let ordinary: Vec<_> = table.rows.iter().filter(|row| !row.otherwise).collect();
            for index in 0..ordinary.len() {
                for other in &ordinary[index + 1..] {
                    let first = ordinary[index];
                    let first_mask = first.mask.unwrap_or(0);
                    let other_mask = other.mask.unwrap_or(0);
                    if ((first.case ^ other.case) & first_mask & other_mask) == 0 {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.CHOICE.PREFIX_BITS", oneof.name),
                        ));
                    }
                }
            }
        }
        (
            Vec::new(),
            format!("{}.{}", contract_message.full_name, oneof.name),
            Some(prefix),
        )
    } else {
        if key_selectors.len() != table.columns.len() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{}.CHOICE.KEY", oneof.name),
            ));
        }
        if key_selectors
            .iter()
            .any(|selector| matches!(selector, KeySelector::Peek { .. }))
            && table.rows.iter().any(|row| !row.receive_only)
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{}.CHOICE.KEY", oneof.name),
            ));
        }
        let mut selectors = Vec::with_capacity(key_selectors.len());
        for (selector, column) in key_selectors.iter().zip(&table.columns) {
            match selector {
                KeySelector::Ref(reference) => {
                    let Some(spec) = scalar_fields.get(reference) else {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.CHOICE.KEY", oneof.name),
                        ));
                    };
                    if spec.width != *column {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.CHOICE.KEY", oneof.name),
                        ));
                    }
                    match spec.primitive {
                        PrimitiveType::Unsigned => {
                            selectors.push(TableSelector::Field(spec.clone()));
                        }
                        PrimitiveType::Enum => {
                            selectors.push(TableSelector::EnumField(spec.clone()));
                        }
                        PrimitiveType::Boolean => {
                            selectors.push(TableSelector::BooleanField(spec.clone()));
                        }
                        PrimitiveType::Signed => {
                            selectors.push(TableSelector::SignedField(spec.clone()));
                        }
                    }
                }
                KeySelector::Peek { offset, width } => {
                    if *width != *column {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.CHOICE.KEY", oneof.name),
                        ));
                    }
                    selectors.push(TableSelector::Peek {
                        offset: *offset,
                        width: *width,
                    });
                }
                KeySelector::Constant(value) => {
                    if *column < 64 && *value >= (1u64 << *column) {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.CHOICE.KEY", oneof.name),
                        ));
                    }
                    selectors.push(TableSelector::Constant {
                        value: *value,
                        width: *column,
                    });
                }
            }
        }
        let selector_name = selectors
            .iter()
            .find_map(|selector| match selector {
                TableSelector::Field(spec)
                | TableSelector::EnumField(spec)
                | TableSelector::BooleanField(spec)
                | TableSelector::SignedField(spec) => Some(spec.name.clone()),
                TableSelector::Peek { .. } | TableSelector::Constant { .. } => None,
            })
            .unwrap_or_else(|| format!("{}.{}", contract_message.full_name, oneof.name));
        (selectors, selector_name, None)
    };
    let mut arm_specs: BTreeMap<u32, TableArmSpec> = BTreeMap::new();
    let mut rows = Vec::new();
    for row in &table.rows {
        let spec = if let Some(member) = row.member {
            if let Some(spec) = arm_specs.get(&member) {
                Some(spec.clone())
            } else {
                let Some(index) = members.iter().copied().find(|index| {
                    contract_message
                        .fields
                        .get(*index)
                        .and_then(|field| u32::try_from(field.number).ok())
                        == Some(member)
                }) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnresolvedReference,
                        format!("profile.SET.{table_name}.ROW[{}].MEMBER", row.id),
                    ));
                };
                let contract_field = contract_message.fields.get(index).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_message.full_name.clone(),
                    )
                })?;
                let source_field = source.fields.get(index).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_message.full_name.clone(),
                    )
                })?;
                let spec = lower_table_arm(
                    artifact,
                    budget,
                    contract,
                    contract_field,
                    source_field,
                    scalar_fields,
                    tables,
                    preceding_suffixes,
                    row.frame_prefix_bits.is_some(),
                )?;
                arm_specs.insert(member, spec.clone());
                Some(spec)
            }
        } else {
            None
        };
        if let (Some(spec), Some(frame_bits)) = (&spec, row.frame_prefix_bits)
            && !matches!(
                spec,
                TableArmSpec::LengthMessage { .. } | TableArmSpec::PrefixedMessage { .. }
            )
        {
            let width = spec.width();
            let Some(octets) = width.checked_div(8).filter(|_| width % 8 == 0) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    spec.name().to_string(),
                ));
            };
            if frame_bits < 64 && octets >= (1u64 << frame_bits) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    spec.name().to_string(),
                ));
            }
        }
        let body_fields = match &spec {
            Some(TableArmSpec::Message { body, .. })
            | Some(TableArmSpec::LengthMessage { body, .. })
            | Some(TableArmSpec::PrefixedMessage { body, .. }) => {
                let mut fields = Vec::new();
                collect_checked_fields(body, &mut fields);
                fields
            }
            Some(arm) => vec![arm.field()],
            None => Vec::new(),
        };
        let skip_on_range_path = match &row.skip_on_range {
            Some(path) => Some(
                spec.as_ref()
                    .and_then(|arm| resolve_skip_on_range(arm, path, contract))
                    .ok_or_else(|| {
                        plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            oneof.name.clone(),
                        )
                    })?,
            ),
            None => None,
        };
        let skip_on_check_paths = if row.skip_on_check.is_empty() {
            Vec::new()
        } else {
            let Some((full_name, checks)) = spec
                .as_ref()
                .and_then(|arm| fixed_message_arm_details(arm, contract))
            else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    oneof.name.clone(),
                ));
            };
            let mut paths = Vec::with_capacity(row.skip_on_check.len());
            for id in &row.skip_on_check {
                if !checks.iter().any(|check| check.id == *id) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnresolvedReference,
                        format!(
                            "{}.CHECK[{id}]",
                            spec.as_ref().map(TableArmSpec::name).unwrap_or("")
                        ),
                    ));
                }
                paths.push(format!("{full_name}.CHECK[{id}]"));
            }
            paths
        };
        rows.push(TableChoiceArm {
            case: row.case,
            row_id: row.id.clone(),
            spec,
            body_fields,
            receive_only: row.receive_only,
            otherwise: row.otherwise,
            mask: row.mask.unwrap_or(0),
            skip: row.skip,
            unsupported: row.unsupported,
            denied: row.denied,
            frame_prefix_bits: row.frame_prefix_bits,
            limit: row.limit,
            first: row.first,
            skip_on_range_path,
            skip_on_check_paths,
        });
    }
    if rows
        .iter()
        .any(|row| row.first && row.spec.is_some() && row.frame_prefix_bits.is_none())
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            oneof.name.clone(),
        ));
    }
    let mut member_policies: BTreeMap<
        crate::value::FieldId,
        (Option<u64>, bool, Option<String>, Vec<String>),
    > = BTreeMap::new();
    for row in &rows {
        let Some(arm) = &row.spec else {
            continue;
        };
        let mut checks = row.skip_on_check_paths.clone();
        checks.sort();
        let policy = (row.limit, row.first, row.skip_on_range_path.clone(), checks);
        if let Some(existing) = member_policies.get(&arm.field()) {
            if *existing != policy {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    oneof.name.clone(),
                ));
            }
        } else {
            member_policies.insert(arm.field(), policy);
        }
    }
    let mut value_fields = Vec::new();
    for row in &rows {
        let Some(spec) = &row.spec else {
            continue;
        };
        if row.otherwise && row.receive_only {
            continue;
        }
        if !value_fields.contains(&spec.field()) {
            value_fields.push(spec.field());
        }
    }
    let value_rows = value_fields.len();
    if arm_specs.len() != members.len() || (prefix_bits.is_some() && value_rows != members.len()) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            oneof.name.clone(),
        ));
    }
    let mut arm_fields = Vec::new();
    for spec in arm_specs.values() {
        let fields = match spec {
            TableArmSpec::Message { body, .. }
            | TableArmSpec::LengthMessage { body, .. }
            | TableArmSpec::PrefixedMessage { body, .. } => {
                let mut fields = Vec::new();
                collect_checked_fields(body, &mut fields);
                fields
            }
            arm => vec![arm.field()],
        };
        for field in fields {
            if arm_fields.contains(&field) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    oneof.name.clone(),
                ));
            }
            arm_fields.push(field);
        }
    }
    Ok(CheckedNode::TableChoice(TableChoiceSpec {
        selectors,
        selector_name,
        prefix_bits,
        rows,
        arm_fields,
    }))
}

#[allow(clippy::too_many_arguments)]
fn lower_inline_choice(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_message: &ContractMessage,
    source: &MessageDescriptor,
    oneof_index: usize,
    members: &[usize],
    tables: &BTreeMap<String, TableSpec>,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    preceding_suffixes: &[u64],
) -> Result<CheckedNode, DescriptorError> {
    let oneof = source.oneofs.get(oneof_index).ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            contract_message.full_name.clone(),
        )
    })?;
    let mut bit_width = None;
    let mut bit_offset = 0u64;
    let mut saw_choice = false;
    let mut table_name = None;
    let mut key_selectors: Vec<KeySelector> = Vec::new();
    let mut table_prefix_bits = None;
    let mut inline_selector = false;
    for option in codec_options(&oneof.options.decoded) {
        if option_suffix(&option.extension) != "CHOICE" {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!(
                    "{}.{}",
                    contract_message.full_name,
                    option_suffix(&option.extension)
                ),
            ));
        }
        let Some(fields) = option_message_fields(option) else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                oneof.name.clone(),
            ));
        };
        saw_choice = true;
        for field in fields {
            match field.name.as_str() {
                "BIT_WIDTH" => {
                    inline_selector = true;
                    match field.value {
                        DecodedValue::Uint32(value) => bit_width = Some(u64::from(value)),
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("{}.CHOICE.BIT_WIDTH", oneof.name),
                            ));
                        }
                    }
                }
                "BIT_OFFSET" => {
                    inline_selector = true;
                    match field.value {
                        DecodedValue::Uint32(value) => bit_offset = u64::from(value),
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("{}.CHOICE.BIT_OFFSET", oneof.name),
                            ));
                        }
                    }
                }
                "PREFIX_BITS" => match field.value {
                    DecodedValue::Uint32(value) => table_prefix_bits = Some(u64::from(value)),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.CHOICE.PREFIX_BITS", oneof.name),
                        ));
                    }
                },
                "TABLE" => match &field.value {
                    DecodedValue::String(value) => {
                        if table_name.replace(value.clone()).is_some() {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                format!("{}.CHOICE.TABLE", oneof.name),
                            ));
                        }
                    }
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            format!("{}.CHOICE.TABLE", oneof.name),
                        ));
                    }
                },
                "KEY" => {
                    let Some(selector) = parse_key_selector(&field.value) else {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            format!("{}.CHOICE.KEY", oneof.name),
                        ));
                    };
                    key_selectors.push(selector);
                }
                other => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.CHOICE.{other}", oneof.name),
                    ));
                }
            }
        }
    }
    if let Some(table_name) = table_name {
        if inline_selector || bit_width.is_some() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                oneof.name.clone(),
            ));
        }
        if !key_selectors.is_empty() && table_prefix_bits.is_some() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                oneof.name.clone(),
            ));
        }
        return lower_table_choice(
            artifact,
            budget,
            contract,
            contract_message,
            source,
            oneof,
            members,
            tables,
            scalar_fields,
            &table_name,
            &key_selectors,
            table_prefix_bits,
            preceding_suffixes,
        );
    }
    if !key_selectors.is_empty() || table_prefix_bits.is_some() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            oneof.name.clone(),
        ));
    }
    let bit_width = bit_width.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            oneof.name.clone(),
        )
    })?;
    if !saw_choice || bit_width == 0 || bit_width > 64 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            oneof.name.clone(),
        ));
    }
    let mut arms = Vec::new();
    let mut cases = Vec::new();
    let mut arm_width = None;
    for member in members {
        let contract_field = contract_message.fields.get(*member).ok_or_else(|| {
            plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            )
        })?;
        let source_field = source.fields.get(*member).ok_or_else(|| {
            plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            )
        })?;
        let mut case = None;
        for option in codec_options(&source_field.options.decoded) {
            if option_suffix(&option.extension) == "CASE" {
                let DecodedValue::Uint64(value) = option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.CASE", contract_field.full_name),
                    ));
                };
                if case.replace(value).is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.CASE", contract_field.full_name),
                    ));
                }
            }
        }
        let case = case.ok_or_else(|| {
            plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            )
        })?;
        let mut field = contract_field.clone();
        field.real_oneof = None;
        let mut arm_source = source_field.clone();
        arm_source
            .options
            .decoded
            .retain(|option| option_suffix(&option.extension) != "CASE");
        let (spec, group_bits) =
            lower_primitive(artifact, budget, contract, &field, &arm_source, false)?;
        if has_delegate_option(&arm_source) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{}.DELEGATE", contract_field.full_name),
            ));
        }
        if group_bits.is_some()
            || spec.at_bit.is_some()
            || spec.byte_order != ByteOrder::Big
            || spec.bit_order != BitOrder::MsbFirst
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
        let width = spec.width;
        if width == 0 || width > 64 || bit_offset.checked_add(bit_width).is_none() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
        if bit_offset + bit_width > width
            || (bit_width < 64 && case >= (1u64 << bit_width))
            || cases.contains(&case)
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_field.full_name.clone(),
            ));
        }
        let Some(width_match) = arm_width.or(Some(width)) else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_field.full_name.clone(),
            ));
        };
        if width_match != width {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
        arm_width = Some(width);
        cases.push(case);
        arms.push(ChoiceArm { case, spec });
    }
    let arm_width = arm_width.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            oneof.name.clone(),
        )
    })?;
    Ok(CheckedNode::InlineChoice(InlineChoiceSpec {
        arms,
        bit_width,
        bit_offset,
        arm_width,
    }))
}

fn short_field_name(name: &str) -> &str {
    name.rsplit('.').next().unwrap_or(name)
}

fn lower_guard(
    artifact: &str,
    budget: Budget,
    contract_message: &ContractMessage,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    presence_fields: &BTreeMap<String, crate::value::FieldId>,
) -> Result<Option<GuardSpec>, DescriptorError> {
    let mut when = None;
    for option in codec_options(&source.options.decoded) {
        if option_suffix(&option.extension) == "WHEN" {
            if when.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
            when = Some(option);
        }
    }
    let Some(option) = when else {
        return Ok(None);
    };
    let DecodedValue::Message { fields, .. } = &option.value else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            contract_field.full_name.clone(),
        ));
    };
    let mut send_value = None;
    let mut receive_value = None;
    for field in fields {
        match field.name.as_str() {
            "SEND" => send_value = Some(&field.value),
            "RECEIVE" => receive_value = Some(&field.value),
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("{}.WHEN.{}", contract_field.full_name, field.name),
                ));
            }
        }
    }
    let (Some(send_value), Some(receive_value)) = (send_value, receive_value) else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.WHEN", contract_field.full_name),
        ));
    };
    let send_tree = parse_check_tree(
        artifact,
        budget,
        contract_message,
        send_value,
        scalar_fields,
        presence_fields,
        &MatchTargets::new(),
    )?;
    let receive_tree = parse_check_tree(
        artifact,
        budget,
        contract_message,
        receive_value,
        scalar_fields,
        presence_fields,
        &MatchTargets::new(),
    )?;
    if parsed_check_has_peek(&send_tree) || parsed_check_has_remaining(&send_tree) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{}.WHEN.SEND", contract_field.full_name),
        ));
    }
    let send = guard_expr_from_tree(send_tree);
    let receive = guard_expr_from_tree(receive_tree);
    Ok(Some(GuardSpec { send, receive }))
}

#[derive(Clone)]
struct MatchTarget {
    field: crate::value::FieldId,
    repeated: bool,
    scalar_fields: BTreeMap<String, PrimitiveSpec>,
    presence_fields: BTreeMap<String, crate::value::FieldId>,
    children: MatchTargets,
}

type MatchTargets = BTreeMap<String, MatchTarget>;

fn build_match_targets(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_message: &ContractMessage,
    source: &MessageDescriptor,
    depth: usize,
) -> MatchTargets {
    let mut targets = MatchTargets::new();
    if depth == 0 {
        return targets;
    }
    for (contract_field, _source_field) in contract_message.fields.iter().zip(&source.fields) {
        if contract_field.kind != FieldKind::Message {
            continue;
        }
        let Some(TypeRef::Message(child_id)) = contract_field.type_ref else {
            continue;
        };
        let Some(child_contract) = contract.message_by_id(child_id) else {
            continue;
        };
        let Some(child_source) = find_message(contract, &child_contract.full_name) else {
            continue;
        };
        let mut scalar_fields = BTreeMap::new();
        let mut presence_fields = BTreeMap::new();
        for (child_field, child_source_field) in
            child_contract.fields.iter().zip(&child_source.fields)
        {
            if child_field.kind == FieldKind::Message {
                continue;
            }
            if has_delegate_option(child_source_field) {
                continue;
            }
            let Ok((spec, None)) = lower_primitive(
                artifact,
                budget,
                contract,
                child_field,
                child_source_field,
                true,
            ) else {
                continue;
            };
            let name = short_field_name(&child_field.name).to_string();
            scalar_fields.insert(name.clone(), spec);
            presence_fields.insert(name, child_field.id);
        }
        let children = build_match_targets(
            artifact,
            budget,
            contract,
            child_contract,
            child_source,
            depth - 1,
        );
        targets.insert(
            short_field_name(&contract_field.name).to_string(),
            MatchTarget {
                field: contract_field.id,
                repeated: contract_field.label == crate::descriptor::Label::Repeated,
                scalar_fields,
                presence_fields,
                children,
            },
        );
    }
    targets
}

fn parse_check_operand(
    artifact: &str,
    budget: Budget,
    contract_message: &ContractMessage,
    value: &DecodedValue,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    presence_fields: &BTreeMap<String, crate::value::FieldId>,
    match_targets: &MatchTargets,
) -> Result<(CheckOperand, u64), DescriptorError> {
    let DecodedValue::Message { fields, .. } = value else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_message.full_name.clone(),
        ));
    };
    if fields
        .iter()
        .any(|field| matches!(field.name.as_str(), "OP" | "ARG"))
    {
        let mut arithmetic = None;
        let mut conditional = false;
        let mut args = Vec::new();
        for field in fields {
            match field.name.as_str() {
                "OP" => {
                    if arithmetic.is_some() || conditional {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            contract_message.full_name.clone(),
                        ));
                    }
                    let DecodedValue::Enum { number, name, .. } = &field.value else {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    };
                    arithmetic = match (*number, name.as_deref()) {
                        (5, _) | (_, Some("ADD")) => Some(ArithmeticOp::Add),
                        (6, _) | (_, Some("SUB")) => Some(ArithmeticOp::Sub),
                        (7, _) | (_, Some("MUL")) => Some(ArithmeticOp::Mul),
                        (8, _) | (_, Some("DIV_EXACT")) => Some(ArithmeticOp::DivExact),
                        (9, _) | (_, Some("MASK")) => Some(ArithmeticOp::Mask),
                        (10, _) | (_, Some("IF")) => {
                            conditional = true;
                            None
                        }
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                contract_message.full_name.clone(),
                            ));
                        }
                    };
                }
                "ARG" => args.push(&field.value),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_message.full_name.clone(),
                    ));
                }
            }
        }
        if conditional {
            let [condition, then_branch, else_branch] = args.as_slice() else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            };
            let condition = parsed_bool_expr(parse_check_tree(
                artifact,
                budget,
                contract_message,
                condition,
                scalar_fields,
                presence_fields,
                match_targets,
            )?);
            let (then_branch, _) = parse_check_operand(
                artifact,
                budget,
                contract_message,
                then_branch,
                scalar_fields,
                presence_fields,
                match_targets,
            )?;
            let (else_branch, _) = parse_check_operand(
                artifact,
                budget,
                contract_message,
                else_branch,
                scalar_fields,
                presence_fields,
                match_targets,
            )?;
            if operand_has_boolean(&then_branch) || operand_has_boolean(&else_branch) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            let then_signed = operand_signed_domain(&then_branch);
            let else_signed = operand_signed_domain(&else_branch);
            if then_signed != else_signed {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            let operand = if then_signed {
                CheckOperand::SignedIf {
                    condition: Box::new(condition),
                    then_branch: Box::new(then_branch),
                    else_branch: Box::new(else_branch),
                }
            } else {
                CheckOperand::If {
                    condition: Box::new(condition),
                    then_branch: Box::new(then_branch),
                    else_branch: Box::new(else_branch),
                }
            };
            return Ok((operand, 0));
        }
        let (Some(op), true) = (arithmetic, args.len() == 2) else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_message.full_name.clone(),
            ));
        };
        let (left, left_refs) = parse_check_operand(
            artifact,
            budget,
            contract_message,
            args[0],
            scalar_fields,
            presence_fields,
            match_targets,
        )?;
        let (right, right_refs) = parse_check_operand(
            artifact,
            budget,
            contract_message,
            args[1],
            scalar_fields,
            presence_fields,
            match_targets,
        )?;
        if operand_has_boolean(&left) || operand_has_boolean(&right) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            ));
        }
        let left_signed = operand_signed_domain(&left);
        let right_signed = operand_signed_domain(&right);
        if left_signed != right_signed || (left_signed && op == ArithmeticOp::Mask) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            ));
        }
        let operand = if left_signed {
            CheckOperand::SignedArithmetic {
                op,
                left: Box::new(left),
                right: Box::new(right),
            }
        } else {
            CheckOperand::Arithmetic {
                op,
                left: Box::new(left),
                right: Box::new(right),
            }
        };
        return Ok((operand, left_refs + right_refs));
    }
    if fields.len() != 1 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_message.full_name.clone(),
        ));
    }
    match fields[0].name.as_str() {
        "REF" => {
            let DecodedValue::String(name) = &fields[0].value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            };
            let Some(spec) = scalar_fields.get(name) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            };
            match spec.primitive {
                PrimitiveType::Unsigned => Ok((CheckOperand::Field(spec.clone()), 1)),
                PrimitiveType::Boolean => Ok((CheckOperand::BooleanField(spec.clone()), 1)),
                PrimitiveType::Signed => Ok((CheckOperand::SignedField(spec.clone()), 1)),
                PrimitiveType::Enum => Ok((CheckOperand::EnumField(spec.clone()), 1)),
            }
        }
        "U" => {
            let DecodedValue::Uint64(value) = fields[0].value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            };
            Ok((CheckOperand::Unsigned(value), 0))
        }
        "PEEK" => {
            let DecodedValue::Message {
                fields: probe_fields,
                ..
            } = &fields[0].value
            else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            };
            let mut offset = None;
            let mut width = None;
            for field in probe_fields {
                let value = match field.value {
                    DecodedValue::Uint32(value) => u64::from(value),
                    DecodedValue::Uint64(value) => value,
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    }
                };
                match field.name.as_str() {
                    "OFFSET" if offset.is_none() => offset = Some(value),
                    "WIDTH" if width.is_none() => width = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            contract_message.full_name.clone(),
                        ));
                    }
                }
            }
            let Some(width) = width.filter(|width| (1..=64).contains(width)) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            };
            Ok((
                CheckOperand::Peek {
                    offset: offset.unwrap_or(0),
                    width,
                },
                0,
            ))
        }
        "REMAINING_BITS" => {
            let DecodedValue::Bool(true) = fields[0].value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            };
            Ok((CheckOperand::RemainingBits, 0))
        }
        "MATCH" => {
            let DecodedValue::Message {
                fields: match_fields,
                ..
            } = &fields[0].value
            else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            };
            let mut path = None;
            let mut test = None;
            let mut cap = None;
            let mut absent_empty = false;
            for field in match_fields {
                match field.name.as_str() {
                    "PATH" => match &field.value {
                        DecodedValue::String(value) => path = Some(value.clone()),
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                contract_message.full_name.clone(),
                            ));
                        }
                    },
                    "TEST" => test = Some(&field.value),
                    "CAP" => match field.value {
                        DecodedValue::Uint64(value) => cap = Some(value),
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                contract_message.full_name.clone(),
                            ));
                        }
                    },
                    "ABSENT_EMPTY" => match field.value {
                        DecodedValue::Bool(value) => absent_empty = value,
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::InvalidSource,
                                contract_message.full_name.clone(),
                            ));
                        }
                    },
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            contract_message.full_name.clone(),
                        ));
                    }
                }
            }
            let Some(path) = path else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            };
            let mut current = match_targets;
            let mut path_steps = Vec::new();
            let mut target = None;
            for segment in path.split('.') {
                let (name, repeated) = match segment.strip_suffix("[]") {
                    Some(name) => (name, true),
                    None => (segment, false),
                };
                if name.is_empty() || name.contains('[') || name.contains(']') {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_message.full_name.clone(),
                    ));
                }
                let Some(next) = current.get(name) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_message.full_name.clone(),
                    ));
                };
                if next.repeated != repeated {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_message.full_name.clone(),
                    ));
                }
                path_steps.push(if repeated {
                    MatchStep::Repeated(next.field)
                } else {
                    MatchStep::Singular(next.field)
                });
                target = Some(next);
                current = &next.children;
            }
            let Some(target) = target else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            };
            if !target.repeated {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            }
            let Some(test) = test else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            };
            let Some(cap) = cap.filter(|value| *value > 0) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            };
            let test_tree = parse_check_tree(
                artifact,
                budget,
                contract_message,
                test,
                &target.scalar_fields,
                &target.presence_fields,
                &MatchTargets::new(),
            )?;
            if parsed_check_has_peek(&test_tree) || parsed_check_has_remaining(&test_tree) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            }
            Ok((
                CheckOperand::Match(Box::new(MatchSpec {
                    path: path_steps,
                    test: Box::new(parsed_bool_expr(test_tree)),
                    cap,
                    absent_empty,
                })),
                0,
            ))
        }
        "B" => {
            let DecodedValue::Bool(value) = fields[0].value else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            };
            Ok((CheckOperand::Boolean(value), 0))
        }
        "S" => match fields[0].value {
            DecodedValue::Sint64(value) | DecodedValue::Int64(value) => {
                Ok((CheckOperand::Signed(value), 0))
            }
            _ => Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            )),
        },
        _ => Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_message.full_name.clone(),
        )),
    }
}

fn operand_has_boolean(operand: &CheckOperand) -> bool {
    match operand {
        CheckOperand::BooleanField(_) | CheckOperand::Boolean(_) => true,
        CheckOperand::Field(_)
        | CheckOperand::SignedField(_)
        | CheckOperand::Signed(_)
        | CheckOperand::EnumField(_)
        | CheckOperand::Unsigned(_)
        | CheckOperand::Peek { .. }
        | CheckOperand::RemainingBits
        | CheckOperand::Match(_) => false,
        CheckOperand::Arithmetic { left, right, .. } => {
            operand_has_boolean(left) || operand_has_boolean(right)
        }
        CheckOperand::SignedArithmetic { left, right, .. } => {
            operand_has_boolean(left) || operand_has_boolean(right)
        }
        CheckOperand::If {
            then_branch,
            else_branch,
            ..
        } => operand_has_boolean(then_branch) || operand_has_boolean(else_branch),
        CheckOperand::SignedIf {
            then_branch,
            else_branch,
            ..
        } => operand_has_boolean(then_branch) || operand_has_boolean(else_branch),
    }
}

fn operand_signed_domain(operand: &CheckOperand) -> bool {
    matches!(
        operand,
        CheckOperand::SignedField(_)
            | CheckOperand::Signed(_)
            | CheckOperand::SignedArithmetic { .. }
            | CheckOperand::SignedIf { .. }
    )
}

fn parse_check_expr(
    artifact: &str,
    budget: Budget,
    contract_message: &ContractMessage,
    value: &DecodedValue,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    presence_fields: &BTreeMap<String, crate::value::FieldId>,
    match_targets: &MatchTargets,
) -> Result<CheckTest, DescriptorError> {
    let DecodedValue::Message { fields, .. } = value else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_message.full_name.clone(),
        ));
    };
    let mut args = Vec::new();
    let mut comparison = ComparisonOp::Eq;
    for field in fields {
        match field.name.as_str() {
            "OP" => match &field.value {
                DecodedValue::Enum { number, name, .. }
                    if *number == 0 || name.as_deref() == Some("EQ") =>
                {
                    comparison = ComparisonOp::Eq;
                }
                DecodedValue::Enum { number, name, .. }
                    if *number == 1 || name.as_deref() == Some("LT") =>
                {
                    comparison = ComparisonOp::Lt;
                }
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_message.full_name.clone(),
                    ));
                }
            },
            "ARG" => args.push(&field.value),
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            }
        }
    }
    if args.len() != 2 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_message.full_name.clone(),
        ));
    }
    let (left, _left_refs) = parse_check_operand(
        artifact,
        budget,
        contract_message,
        args[0],
        scalar_fields,
        presence_fields,
        match_targets,
    )?;
    let (right, _right_refs) = parse_check_operand(
        artifact,
        budget,
        contract_message,
        args[1],
        scalar_fields,
        presence_fields,
        match_targets,
    )?;
    let left_boolean = matches!(
        &left,
        CheckOperand::BooleanField(_) | CheckOperand::Boolean(_)
    );
    let right_boolean = matches!(
        &right,
        CheckOperand::BooleanField(_) | CheckOperand::Boolean(_)
    );
    let left_signed = operand_signed_domain(&left);
    let right_signed = operand_signed_domain(&right);
    if left_boolean || right_boolean || left_signed || right_signed {
        let both_boolean = left_boolean && right_boolean;
        let both_signed = left_signed && right_signed;
        if !(both_boolean || both_signed) || (both_boolean && comparison == ComparisonOp::Lt) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            ));
        }
        return Ok(CheckTest {
            left,
            right,
            comparison,
            signed: both_signed,
        });
    }
    match (&left, &right) {
        (CheckOperand::Arithmetic { .. }, _) | (_, CheckOperand::Arithmetic { .. }) => {}
        (CheckOperand::If { .. }, _) | (_, CheckOperand::If { .. }) => {}
        (CheckOperand::Field(_), CheckOperand::Field(_)) => {}
        (CheckOperand::Field(_), CheckOperand::EnumField(_))
        | (CheckOperand::EnumField(_), CheckOperand::Field(_))
        | (CheckOperand::EnumField(_), CheckOperand::EnumField(_)) => {}
        (CheckOperand::Field(field), CheckOperand::Unsigned(value))
        | (CheckOperand::Unsigned(value), CheckOperand::Field(field)) => {
            if field.width < 64 && *value >= (1u64 << field.width) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
        }
        (CheckOperand::EnumField(field), CheckOperand::Unsigned(value))
        | (CheckOperand::Unsigned(value), CheckOperand::EnumField(field)) => {
            if field.width < 64 && *value >= (1u64 << field.width) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
        }
        (CheckOperand::Unsigned(_), CheckOperand::Unsigned(_)) => {}
        (CheckOperand::Match(_), CheckOperand::Unsigned(_))
        | (CheckOperand::Unsigned(_), CheckOperand::Match(_)) => {}
        (CheckOperand::Match(_), _) | (_, CheckOperand::Match(_)) => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_message.full_name.clone(),
            ));
        }
        (CheckOperand::Peek { .. }, CheckOperand::Field(_))
        | (CheckOperand::Field(_), CheckOperand::Peek { .. })
        | (CheckOperand::Peek { .. }, CheckOperand::EnumField(_))
        | (CheckOperand::EnumField(_), CheckOperand::Peek { .. })
        | (CheckOperand::Peek { .. }, CheckOperand::Unsigned(_))
        | (CheckOperand::Unsigned(_), CheckOperand::Peek { .. })
        | (CheckOperand::Peek { .. }, CheckOperand::Peek { .. })
        | (CheckOperand::RemainingBits, CheckOperand::Field(_))
        | (CheckOperand::Field(_), CheckOperand::RemainingBits)
        | (CheckOperand::RemainingBits, CheckOperand::EnumField(_))
        | (CheckOperand::EnumField(_), CheckOperand::RemainingBits)
        | (CheckOperand::RemainingBits, CheckOperand::Unsigned(_))
        | (CheckOperand::Unsigned(_), CheckOperand::RemainingBits)
        | (CheckOperand::RemainingBits, CheckOperand::Peek { .. })
        | (CheckOperand::Peek { .. }, CheckOperand::RemainingBits)
        | (CheckOperand::RemainingBits, CheckOperand::RemainingBits) => {}
        (CheckOperand::BooleanField(_), _)
        | (_, CheckOperand::BooleanField(_))
        | (CheckOperand::Boolean(_), _)
        | (_, CheckOperand::Boolean(_))
        | (CheckOperand::SignedField(_), _)
        | (_, CheckOperand::SignedField(_))
        | (CheckOperand::Signed(_), _)
        | (_, CheckOperand::Signed(_))
        | (CheckOperand::SignedArithmetic { .. }, _)
        | (_, CheckOperand::SignedArithmetic { .. })
        | (CheckOperand::SignedIf { .. }, _)
        | (_, CheckOperand::SignedIf { .. }) => {}
    }
    Ok(CheckTest {
        left,
        right,
        comparison,
        signed: false,
    })
}

fn operand_has_peek(operand: &CheckOperand) -> bool {
    match operand {
        CheckOperand::Peek { .. } => true,
        CheckOperand::Field(_)
        | CheckOperand::BooleanField(_)
        | CheckOperand::Boolean(_)
        | CheckOperand::SignedField(_)
        | CheckOperand::Signed(_)
        | CheckOperand::EnumField(_)
        | CheckOperand::Unsigned(_)
        | CheckOperand::RemainingBits => false,
        CheckOperand::Match(spec) => bool_expr_has_peek(&spec.test),
        CheckOperand::Arithmetic { left, right, .. }
        | CheckOperand::SignedArithmetic { left, right, .. } => {
            operand_has_peek(left) || operand_has_peek(right)
        }
        CheckOperand::If {
            condition,
            then_branch,
            else_branch,
        }
        | CheckOperand::SignedIf {
            condition,
            then_branch,
            else_branch,
        } => {
            bool_expr_has_peek(condition)
                || operand_has_peek(then_branch)
                || operand_has_peek(else_branch)
        }
    }
}

fn bool_expr_has_peek(expr: &BoolExpr) -> bool {
    match expr {
        BoolExpr::Comparison(test) => operand_has_peek(&test.left) || operand_has_peek(&test.right),
        BoolExpr::Present(_) => false,
        BoolExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            bool_expr_has_peek(condition)
                || bool_expr_has_peek(then_branch)
                || bool_expr_has_peek(else_branch)
        }
        BoolExpr::Or(children) | BoolExpr::And(children) => children.iter().any(bool_expr_has_peek),
        BoolExpr::Not(child) => bool_expr_has_peek(child),
    }
}

fn operand_has_remaining(operand: &CheckOperand) -> bool {
    match operand {
        CheckOperand::RemainingBits => true,
        CheckOperand::Field(_)
        | CheckOperand::BooleanField(_)
        | CheckOperand::Boolean(_)
        | CheckOperand::SignedField(_)
        | CheckOperand::Signed(_)
        | CheckOperand::EnumField(_)
        | CheckOperand::Unsigned(_)
        | CheckOperand::Peek { .. } => false,
        CheckOperand::Match(spec) => bool_expr_has_remaining(&spec.test),
        CheckOperand::Arithmetic { left, right, .. }
        | CheckOperand::SignedArithmetic { left, right, .. } => {
            operand_has_remaining(left) || operand_has_remaining(right)
        }
        CheckOperand::If {
            condition,
            then_branch,
            else_branch,
        }
        | CheckOperand::SignedIf {
            condition,
            then_branch,
            else_branch,
        } => {
            bool_expr_has_remaining(condition)
                || operand_has_remaining(then_branch)
                || operand_has_remaining(else_branch)
        }
    }
}

fn bool_expr_has_remaining(expr: &BoolExpr) -> bool {
    match expr {
        BoolExpr::Comparison(test) => {
            operand_has_remaining(&test.left) || operand_has_remaining(&test.right)
        }
        BoolExpr::Present(_) => false,
        BoolExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            bool_expr_has_remaining(condition)
                || bool_expr_has_remaining(then_branch)
                || bool_expr_has_remaining(else_branch)
        }
        BoolExpr::Or(children) | BoolExpr::And(children) => {
            children.iter().any(bool_expr_has_remaining)
        }
        BoolExpr::Not(child) => bool_expr_has_remaining(child),
    }
}

fn parsed_check_has_remaining(expr: &ParsedCheckExpr) -> bool {
    match expr {
        ParsedCheckExpr::Test(test) => {
            operand_has_remaining(&test.left) || operand_has_remaining(&test.right)
        }
        ParsedCheckExpr::Present(_) => false,
        ParsedCheckExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            parsed_check_has_remaining(condition)
                || parsed_check_has_remaining(then_branch)
                || parsed_check_has_remaining(else_branch)
        }
        ParsedCheckExpr::Or(children) | ParsedCheckExpr::And(children) => {
            children.iter().any(parsed_check_has_remaining)
        }
        ParsedCheckExpr::Not(child) => parsed_check_has_remaining(child),
    }
}

fn parsed_check_has_peek(expr: &ParsedCheckExpr) -> bool {
    match expr {
        ParsedCheckExpr::Test(test) => {
            operand_has_peek(&test.left) || operand_has_peek(&test.right)
        }
        ParsedCheckExpr::Present(_) => false,
        ParsedCheckExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            parsed_check_has_peek(condition)
                || parsed_check_has_peek(then_branch)
                || parsed_check_has_peek(else_branch)
        }
        ParsedCheckExpr::Or(children) | ParsedCheckExpr::And(children) => {
            children.iter().any(parsed_check_has_peek)
        }
        ParsedCheckExpr::Not(child) => parsed_check_has_peek(child),
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
enum ParsedCheckExpr {
    Test(Box<CheckTest>),
    Present(crate::value::FieldId),
    If {
        condition: Box<ParsedCheckExpr>,
        then_branch: Box<ParsedCheckExpr>,
        else_branch: Box<ParsedCheckExpr>,
    },
    Or(Vec<ParsedCheckExpr>),
    And(Vec<ParsedCheckExpr>),
    Not(Box<ParsedCheckExpr>),
}

fn parse_check_tree(
    artifact: &str,
    budget: Budget,
    contract_message: &ContractMessage,
    value: &DecodedValue,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    presence_fields: &BTreeMap<String, crate::value::FieldId>,
    match_targets: &MatchTargets,
) -> Result<ParsedCheckExpr, DescriptorError> {
    let DecodedValue::Message { fields, .. } = value else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_message.full_name.clone(),
        ));
    };
    if fields.iter().any(|field| field.name == "PRESENT") {
        if fields.len() != 1 {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_message.full_name.clone(),
            ));
        }
        let DecodedValue::String(name) = &fields[0].value else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            ));
        };
        let Some(field) = presence_fields.get(name) else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_message.full_name.clone(),
            ));
        };
        return Ok(ParsedCheckExpr::Present(*field));
    }
    let mut op = 0i32;
    let mut saw_op = false;
    let mut args = Vec::new();
    for field in fields {
        match field.name.as_str() {
            "OP" => {
                if saw_op {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_message.full_name.clone(),
                    ));
                }
                let DecodedValue::Enum { number, .. } = &field.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_message.full_name.clone(),
                    ));
                };
                op = *number;
                saw_op = true;
            }
            "ARG" => args.push(&field.value),
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            }
        }
    }
    match op {
        0 | 1 => Ok(ParsedCheckExpr::Test(Box::new(parse_check_expr(
            artifact,
            budget,
            contract_message,
            value,
            scalar_fields,
            presence_fields,
            match_targets,
        )?))),
        2 | 3 if !args.is_empty() => {
            let mut children = Vec::new();
            for arg in args {
                children.push(parse_check_tree(
                    artifact,
                    budget,
                    contract_message,
                    arg,
                    scalar_fields,
                    presence_fields,
                    match_targets,
                )?);
            }
            if children.len() == 1 {
                Ok(children.remove(0))
            } else if op == 2 {
                Ok(ParsedCheckExpr::And(children))
            } else {
                Ok(ParsedCheckExpr::Or(children))
            }
        }
        4 if args.len() == 1 => Ok(ParsedCheckExpr::Not(Box::new(parse_check_tree(
            artifact,
            budget,
            contract_message,
            args[0],
            scalar_fields,
            presence_fields,
            match_targets,
        )?))),
        10 if args.len() == 3 => Ok(ParsedCheckExpr::If {
            condition: Box::new(parse_check_tree(
                artifact,
                budget,
                contract_message,
                args[0],
                scalar_fields,
                presence_fields,
                match_targets,
            )?),
            then_branch: Box::new(parse_check_tree(
                artifact,
                budget,
                contract_message,
                args[1],
                scalar_fields,
                presence_fields,
                match_targets,
            )?),
            else_branch: Box::new(parse_check_tree(
                artifact,
                budget,
                contract_message,
                args[2],
                scalar_fields,
                presence_fields,
                match_targets,
            )?),
        }),
        _ => Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_message.full_name.clone(),
        )),
    }
}

fn append_same_operator(op: i32, tree: ParsedCheckExpr, out: &mut Vec<CheckTest>) -> bool {
    match tree {
        ParsedCheckExpr::Test(test) => {
            out.push(*test);
            true
        }
        ParsedCheckExpr::Or(children) if op == 3 => children
            .into_iter()
            .all(|child| append_same_operator(op, child, out)),
        ParsedCheckExpr::And(children) if op == 2 => children
            .into_iter()
            .all(|child| append_same_operator(op, child, out)),
        _ => false,
    }
}

fn flatten_check_tree(tree: ParsedCheckExpr) -> Option<ExitCheckOp> {
    match tree {
        ParsedCheckExpr::Test(test) => Some(ExitCheckOp::Comparison(*test)),
        ParsedCheckExpr::Present(_) | ParsedCheckExpr::If { .. } => None,
        ParsedCheckExpr::Not(child) => match *child {
            ParsedCheckExpr::Test(test) => Some(ExitCheckOp::Not(*test)),
            _ => None,
        },
        ParsedCheckExpr::Or(children) => {
            let mut tests = Vec::new();
            if children
                .into_iter()
                .all(|child| append_same_operator(3, child, &mut tests))
                && tests.len() >= 2
            {
                Some(ExitCheckOp::Or(tests))
            } else {
                None
            }
        }
        ParsedCheckExpr::And(children) => {
            let mut tests = Vec::new();
            if children
                .into_iter()
                .all(|child| append_same_operator(2, child, &mut tests))
                && tests.len() >= 2
            {
                Some(ExitCheckOp::And(tests))
            } else {
                None
            }
        }
    }
}

fn parsed_bool_expr(tree: ParsedCheckExpr) -> BoolExpr {
    match tree {
        ParsedCheckExpr::Test(test) => BoolExpr::Comparison(test),
        ParsedCheckExpr::Present(field) => BoolExpr::Present(field),
        ParsedCheckExpr::If {
            condition,
            then_branch,
            else_branch,
        } => BoolExpr::If {
            condition: Box::new(parsed_bool_expr(*condition)),
            then_branch: Box::new(parsed_bool_expr(*then_branch)),
            else_branch: Box::new(parsed_bool_expr(*else_branch)),
        },
        ParsedCheckExpr::Not(child) => BoolExpr::Not(Box::new(parsed_bool_expr(*child))),
        ParsedCheckExpr::Or(children) => {
            BoolExpr::Or(children.into_iter().map(parsed_bool_expr).collect())
        }
        ParsedCheckExpr::And(children) => {
            BoolExpr::And(children.into_iter().map(parsed_bool_expr).collect())
        }
    }
}

fn check_expr_from_tree(tree: ParsedCheckExpr) -> ExitCheckOp {
    match flatten_check_tree(tree.clone()) {
        Some(op) => op,
        None => ExitCheckOp::General(Box::new(parsed_bool_expr(tree))),
    }
}

fn guard_expr_from_tree(tree: ParsedCheckExpr) -> GuardExpr {
    match flatten_guard_tree(tree.clone()) {
        Some(expr) => expr,
        None => GuardExpr::General(Box::new(parsed_bool_expr(tree))),
    }
}

fn flatten_guard_tree(tree: ParsedCheckExpr) -> Option<GuardExpr> {
    match flatten_check_tree(tree)? {
        ExitCheckOp::Comparison(test) => Some(GuardExpr::Comparison(test)),
        ExitCheckOp::Or(tests) => Some(GuardExpr::Or(tests)),
        ExitCheckOp::And(tests) => Some(GuardExpr::And(tests)),
        ExitCheckOp::Not(test) => Some(GuardExpr::Not(test)),
        ExitCheckOp::AtMostOne(_)
        | ExitCheckOp::FollowedBy { .. }
        | ExitCheckOp::AdjacentPairs { .. }
        | ExitCheckOp::General(_) => None,
    }
}

#[allow(clippy::too_many_arguments)]
fn lower_checks(
    artifact: &str,
    budget: Budget,
    contract_message: &ContractMessage,
    values: &[&DecodedValue],
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    repeated_fields: &BTreeMap<String, RepeatedScalarSpec>,
    presence_fields: &BTreeMap<String, crate::value::FieldId>,
    match_targets: &MatchTargets,
) -> Result<Vec<ExitCheck>, DescriptorError> {
    let mut checks = Vec::new();
    let mut ids: Vec<String> = Vec::new();
    for value in values {
        let DecodedValue::Message { fields, .. } = value else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            ));
        };
        let mut id = None;
        let mut send = true;
        let mut receive = true;
        let mut kind = 0i32;
        let mut test = None;
        let mut slots = Vec::new();
        let mut a_value = None;
        let mut b_value = None;
        let mut physical = None;
        for field in fields {
            match field.name.as_str() {
                "ID" => match &field.value {
                    DecodedValue::String(value) => id = Some(value.clone()),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    }
                },
                "PHASE" => match &field.value {
                    DecodedValue::Enum { number, .. } => match number {
                        0 => {
                            send = true;
                            receive = true;
                        }
                        1 => {
                            send = true;
                            receive = false;
                        }
                        2 => {
                            send = false;
                            receive = true;
                        }
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                contract_message.full_name.clone(),
                            ));
                        }
                    },
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    }
                },
                "KIND" => match &field.value {
                    DecodedValue::Enum { number, .. } => kind = *number,
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    }
                },
                "TEST_EXPR" => test = Some(&field.value),
                "SLOT" => match &field.value {
                    DecodedValue::String(slot) => slots.push(slot.clone()),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    }
                },
                "A" => match field.value {
                    DecodedValue::Uint64(value) => a_value = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    }
                },
                "B" => match field.value {
                    DecodedValue::Uint64(value) => b_value = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    }
                },
                "PHYSICAL" => match field.value {
                    DecodedValue::Bool(value) => physical = Some(value),
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            contract_message.full_name.clone(),
                        ));
                    }
                },
                other => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.CHECK.{other}", contract_message.full_name),
                    ));
                }
            }
        }
        if !(0..=3).contains(&kind) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_message.full_name.clone(),
            ));
        }
        let Some(id) = id else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_message.full_name.clone(),
            ));
        };
        if id.is_empty() || ids.contains(&id) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                contract_message.full_name.clone(),
            ));
        }
        ids.push(id.clone());
        let path = format!("{}.CHECK[{id}]", contract_message.full_name);
        let op = match kind {
            0 => {
                if a_value.is_some() || b_value.is_some() || physical.is_some() || !slots.is_empty()
                {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        path,
                    ));
                }
                let Some(test) = test else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        path,
                    ));
                };
                let tree = parse_check_tree(
                    artifact,
                    budget,
                    contract_message,
                    test,
                    scalar_fields,
                    presence_fields,
                    match_targets,
                )?;
                if parsed_check_has_peek(&tree) || (send && parsed_check_has_remaining(&tree)) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        path,
                    ));
                }
                check_expr_from_tree(tree)
            }
            1 => {
                if a_value.is_some() || b_value.is_some() || physical.is_some() || test.is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        path,
                    ));
                }
                let mut fields = Vec::new();
                for slot in &slots {
                    let Some(field) = contract_message
                        .fields
                        .iter()
                        .find(|field| short_field_name(&field.name) == slot.as_str())
                    else {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            path,
                        ));
                    };
                    if fields.contains(&field.id) {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            path,
                        ));
                    }
                    fields.push(field.id);
                }
                ExitCheckOp::AtMostOne(fields)
            }
            2 | 3 => {
                if test.is_some() || slots.len() != 1 {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        path,
                    ));
                }
                let (Some(a), Some(b)) = (a_value, b_value) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        path,
                    ));
                };
                if a == b {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        path,
                    ));
                }
                let Some(repeated) = repeated_fields.get(&slots[0]) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        path,
                    ));
                };
                let width = repeated.element.width;
                let ordered_key_supported = match repeated.element.primitive {
                    PrimitiveType::Unsigned | PrimitiveType::Enum => true,
                    PrimitiveType::Boolean => width == 1,
                    PrimitiveType::Signed => false,
                };
                if width == 0 || width > 64 || !ordered_key_supported {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        path,
                    ));
                }
                let key_limit = if width < 64 {
                    Some(1u64 << width)
                } else {
                    None
                };
                if key_limit.is_some_and(|limit| a >= limit || b >= limit) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        path,
                    ));
                }
                let enum_values = if repeated.element.primitive == PrimitiveType::Enum {
                    repeated.element.enum_values.clone()
                } else {
                    Vec::new()
                };
                if kind == 3 {
                    ExitCheckOp::FollowedBy {
                        list: repeated.field,
                        width,
                        a,
                        b,
                        physical: physical.unwrap_or(false),
                        enum_values,
                    }
                } else {
                    ExitCheckOp::AdjacentPairs {
                        list: repeated.field,
                        width,
                        a,
                        b,
                        physical: physical.unwrap_or(false),
                        enum_values,
                    }
                }
            }
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    path,
                ));
            }
        };
        checks.push(ExitCheck {
            id,
            path,
            send,
            receive,
            op,
        });
    }
    Ok(checks)
}

fn push_field(out: &mut Vec<crate::value::FieldId>, field: crate::value::FieldId) {
    if !out.contains(&field) {
        out.push(field);
    }
}

fn collect_checked_fields(node: &CheckedNode, out: &mut Vec<crate::value::FieldId>) {
    match node {
        CheckedNode::Primitive(spec) | CheckedNode::GuardedScalar { spec, .. } => {
            push_field(out, spec.field);
        }
        CheckedNode::PaddingBits(_) => {}
        CheckedNode::RepeatedScalar(spec) => push_field(out, spec.field),
        CheckedNode::RepeatedMessage(spec) => push_field(out, spec.field),
        CheckedNode::RepeatedPrefixedMessage(spec) => push_field(out, spec.field),
        CheckedNode::AtomicGroup { members, .. } => {
            for member in members {
                push_field(out, member.field);
            }
        }
        CheckedNode::Octets(spec) => push_field(out, spec.field),
        CheckedNode::RestOctets(spec) => push_field(out, spec.field),
        CheckedNode::Bits(spec) => push_field(out, spec.field),
        CheckedNode::PrefixedOctets(spec) => push_field(out, spec.field),
        CheckedNode::LengthOctets(spec) => push_field(out, spec.field),
        CheckedNode::Delegate { field, .. } => push_field(out, *field),
        CheckedNode::EntryDispatch(spec) => {
            for row in &spec.rows {
                if let Some(body) = &row.body {
                    collect_checked_fields(body, out);
                }
            }
        }
        CheckedNode::MessageCall {
            field,
            scoped: true,
            ..
        }
        | CheckedNode::LengthMessageCall {
            field,
            scoped: true,
            ..
        }
        | CheckedNode::PrefixedMessageCall {
            field,
            scoped: true,
            ..
        } => push_field(out, *field),
        CheckedNode::MessageCall {
            body,
            scoped: false,
            ..
        }
        | CheckedNode::LengthMessageCall {
            body,
            scoped: false,
            ..
        }
        | CheckedNode::PrefixedMessageCall {
            body,
            scoped: false,
            ..
        } => collect_checked_fields(body, out),
        CheckedNode::SpanAssert { carrier, body } => {
            push_field(out, carrier.field);
            push_field(out, body.field);
        }
        CheckedNode::ScalarSpanAssert { carrier, body, .. } => {
            push_field(out, carrier.field);
            push_field(out, body.field);
        }
        CheckedNode::InlineChoice(spec) => {
            for arm in &spec.arms {
                push_field(out, arm.spec.field);
            }
        }
        CheckedNode::TableChoice(spec) => {
            for field in &spec.arm_fields {
                push_field(out, *field);
            }
        }
        CheckedNode::GuardedNode { child, .. } => collect_checked_fields(child, out),
        CheckedNode::Sequence { children, .. } => {
            for child in children {
                collect_checked_fields(child, out);
            }
        }
    }
}

fn self_delimited_table_max_bits(spec: &TableChoiceSpec) -> Option<u64> {
    let mut max = 0u64;
    for row in &spec.rows {
        if (row.spec.is_some() || row.skip) && row.frame_prefix_bits.is_none() {
            return None;
        }
        let arm_bits = row.spec.as_ref().map_or(0, TableArmSpec::width);
        let row_bits = row.frame_prefix_bits.unwrap_or(0).checked_add(arm_bits)?;
        max = max.max(row_bits);
    }
    spec.prefix_bits.unwrap_or(0).checked_add(max)
}

fn single_choice_oneof_message(
    contract_message: &crate::contract::ContractMessage,
    source: &MessageDescriptor,
) -> bool {
    if contract_message.fields.is_empty() || contract_message.fields.len() != source.fields.len() {
        return false;
    }
    let Some(index) = contract_message.fields[0].real_oneof else {
        return false;
    };
    if contract_message
        .fields
        .iter()
        .any(|field| field.real_oneof != Some(index))
    {
        return false;
    }
    let Some(oneof) = source.oneofs.get(index) else {
        return false;
    };
    !oneof.synthetic
        && codec_options(&oneof.options.decoded)
            .any(|option| option_suffix(&option.extension) == "CHOICE")
}

fn self_delimited_table_body(node: CheckedNode) -> Option<(CheckedNode, u64)> {
    let CheckedNode::Sequence {
        mut children,
        tail: SequenceTail::Exact,
        checks,
    } = node
    else {
        return None;
    };
    if !checks.is_empty() || children.len() != 1 {
        return None;
    }
    let CheckedNode::TableChoice(spec) = children.pop()? else {
        return None;
    };
    let max = self_delimited_table_max_bits(&spec)?;
    if max == 0 {
        return None;
    }
    Some((CheckedNode::TableChoice(spec), max))
}

enum LoweredRepeatedMessage {
    Fixed(RepeatedMessageSpec),
    Prefixed(RepeatedPrefixedMessageSpec),
}

#[allow(clippy::too_many_arguments)]
fn lower_repeated_message(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
    tables: &BTreeMap<String, TableSpec>,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    allow_guard: bool,
) -> Result<Option<LoweredRepeatedMessage>, DescriptorError> {
    if contract_field.label != crate::descriptor::Label::Repeated
        || contract_field.kind != FieldKind::Message
    {
        return Ok(None);
    }
    if contract_field.proto3_optional
        || contract_field.real_oneof.is_some()
        || contract_field.extendee.is_some()
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let Some(TypeRef::Message(message)) = contract_field.type_ref else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            contract_field.full_name.clone(),
        ));
    };
    let mut saw_sequence = false;
    let mut end = None;
    let mut count = None;
    let mut field_ref = None;
    let mut max_physical = None;
    let mut size = None;
    let mut allow_empty = false;
    let mut finish_below_bits = None;
    let mut count_map = Vec::new();
    let mut logical = None;
    let mut at_bit = None;
    for option in codec_options(&source.options.decoded) {
        match option_suffix(&option.extension) {
            "WHEN" if allow_guard => {}
            "FRAME" => {}
            "LAYOUT" => {
                let DecodedValue::Message { fields, .. } = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.LAYOUT", contract_field.full_name),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "AT_BIT" => match field.value {
                            DecodedValue::Uint64(value) => at_bit = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.AT_BIT", contract_field.full_name),
                                ));
                            }
                        },
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.LAYOUT.{}", contract_field.full_name, field.name),
                            ));
                        }
                    }
                }
            }
            "SEQUENCE_OF" => {
                if saw_sequence {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_field.full_name.clone(),
                    ));
                }
                saw_sequence = true;
                let Some(fields) = option_message_fields(option) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_field.full_name.clone(),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "END" => {
                            let DecodedValue::Bool(value) = field.value else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            };
                            if end.replace(value).is_some() {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            }
                        }
                        "ALLOW_EMPTY" => {
                            let DecodedValue::Bool(value) = field.value else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            };
                            allow_empty = value;
                        }
                        "FINISH_BELOW_BITS" => {
                            let DecodedValue::Uint32(value) = field.value else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            };
                            if finish_below_bits.replace(u64::from(value)).is_some() {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            }
                        }
                        "MAX_PHYSICAL" => {
                            let DecodedValue::Uint64(value) = field.value else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            };
                            if max_physical.replace(value).is_some() {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            }
                        }
                        "SIZE" => {
                            if size.is_some() {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            }
                            let DecodedValue::Message {
                                fields: constraint, ..
                            } = &field.value
                            else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            };
                            if constraint.len() != 1 {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            }
                            match constraint[0].name.as_str() {
                                "FIXED" => match constraint[0].value {
                                    DecodedValue::Uint64(value) => size = Some((value, value)),
                                    _ => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::InvalidSource,
                                            contract_field.full_name.clone(),
                                        ));
                                    }
                                },
                                "RANGE" => {
                                    let DecodedValue::Message { fields: bounds, .. } =
                                        &constraint[0].value
                                    else {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::InvalidSource,
                                            contract_field.full_name.clone(),
                                        ));
                                    };
                                    let mut min = 0u64;
                                    let mut max = u64::MAX;
                                    for bound in bounds {
                                        match bound.name.as_str() {
                                            "MIN" => match bound.value {
                                                DecodedValue::Uint64(value) => min = value,
                                                _ => {
                                                    return Err(plan_error(
                                                        artifact,
                                                        budget,
                                                        Phase::Lower,
                                                        Code::InvalidSource,
                                                        contract_field.full_name.clone(),
                                                    ));
                                                }
                                            },
                                            "MAX" => match bound.value {
                                                DecodedValue::Uint64(value) => max = value,
                                                _ => {
                                                    return Err(plan_error(
                                                        artifact,
                                                        budget,
                                                        Phase::Lower,
                                                        Code::InvalidSource,
                                                        contract_field.full_name.clone(),
                                                    ));
                                                }
                                            },
                                            _ => {
                                                return Err(plan_error(
                                                    artifact,
                                                    budget,
                                                    Phase::Lower,
                                                    Code::UnsupportedRequiredConstruct,
                                                    contract_field.full_name.clone(),
                                                ));
                                            }
                                        }
                                    }
                                    if min > max {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::InvalidSource,
                                            contract_field.full_name.clone(),
                                        ));
                                    }
                                    size = Some((min, max));
                                }
                                _ => {
                                    return Err(plan_error(
                                        artifact,
                                        budget,
                                        Phase::Lower,
                                        Code::UnsupportedRequiredConstruct,
                                        contract_field.full_name.clone(),
                                    ));
                                }
                            }
                        }
                        "LOGICAL" => match &field.value {
                            DecodedValue::String(value) => logical = Some(value.clone()),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            }
                        },
                        "MAP" => {
                            let DecodedValue::Message {
                                fields: row_fields, ..
                            } = &field.value
                            else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            };
                            let mut code = None;
                            let mut physical = None;
                            let mut logical = None;
                            for row_field in row_fields {
                                let target = match row_field.name.as_str() {
                                    "CODE" => &mut code,
                                    "PHYSICAL" => &mut physical,
                                    "LOGICAL" => &mut logical,
                                    _ => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::UnsupportedRequiredConstruct,
                                            contract_field.full_name.clone(),
                                        ));
                                    }
                                };
                                let DecodedValue::Uint64(value) = row_field.value else {
                                    return Err(plan_error(
                                        artifact,
                                        budget,
                                        Phase::Lower,
                                        Code::InvalidSource,
                                        contract_field.full_name.clone(),
                                    ));
                                };
                                if target.replace(value).is_some() {
                                    return Err(plan_error(
                                        artifact,
                                        budget,
                                        Phase::Lower,
                                        Code::InvalidSource,
                                        contract_field.full_name.clone(),
                                    ));
                                }
                            }
                            let (Some(code), Some(physical), Some(logical)) =
                                (code, physical, logical)
                            else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::UnsupportedRequiredConstruct,
                                    contract_field.full_name.clone(),
                                ));
                            };
                            count_map.push(crate::ir::RepeatCountMapRow {
                                code,
                                physical,
                                logical,
                            });
                        }
                        "COUNT" => {
                            if count.is_some() || field_ref.is_some() {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            }
                            let DecodedValue::Message {
                                fields: count_fields,
                                ..
                            } = &field.value
                            else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    contract_field.full_name.clone(),
                                ));
                            };
                            for count_field in count_fields {
                                if count.is_some() || field_ref.is_some() {
                                    return Err(plan_error(
                                        artifact,
                                        budget,
                                        Phase::Lower,
                                        Code::InvalidSource,
                                        contract_field.full_name.clone(),
                                    ));
                                }
                                count = match count_field.name.as_str() {
                                    "PREFIX_BITS" => {
                                        let DecodedValue::Uint32(value) = count_field.value else {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                contract_field.full_name.clone(),
                                            ));
                                        };
                                        Some(RepeatTermination::CountPrefix {
                                            prefix_bits: u64::from(value),
                                        })
                                    }
                                    "FIXED" => {
                                        let DecodedValue::Uint64(value) = count_field.value else {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                contract_field.full_name.clone(),
                                            ));
                                        };
                                        Some(RepeatTermination::FixedCount { count: value })
                                    }
                                    "FIELD_REF" => {
                                        let DecodedValue::String(name) = &count_field.value else {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                contract_field.full_name.clone(),
                                            ));
                                        };
                                        field_ref = Some(name.clone());
                                        None
                                    }
                                    _ => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::UnsupportedRequiredConstruct,
                                            contract_field.full_name.clone(),
                                        ));
                                    }
                                };
                            }
                            if count.is_none() && field_ref.is_none() {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::UnsupportedRequiredConstruct,
                                    contract_field.full_name.clone(),
                                ));
                            }
                        }
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                contract_field.full_name.clone(),
                            ));
                        }
                    }
                }
            }
            "DELEGATE" => {}
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
        }
    }
    if !saw_sequence {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let (termination, min_physical, max_physical) = match (end, count, field_ref) {
        (Some(true), None, None) => {
            let Some(max_physical) = max_physical.filter(|value| *value > 0) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            (
                RepeatTermination::End,
                if allow_empty { 0 } else { 1 },
                max_physical,
            )
        }
        (None, Some(RepeatTermination::FixedCount { count }), None) => {
            let Some(max_physical) = max_physical.filter(|value| *value > 0) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            if count > max_physical {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
            (RepeatTermination::FixedCount { count }, count, max_physical)
        }
        (None, Some(RepeatTermination::CountPrefix { prefix_bits }), None) => {
            if prefix_bits == 0 || prefix_bits > 64 {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            let Some(max_physical) = max_physical.filter(|value| *value > 0) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            let max_physical = if prefix_bits == 64 {
                max_physical
            } else {
                max_physical.min((1u64 << prefix_bits) - 1)
            };
            if max_physical == 0 {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
            (
                RepeatTermination::CountPrefix { prefix_bits },
                0,
                max_physical,
            )
        }
        (None, None, Some(name)) => {
            let Some(reference) = scalar_fields.get(&name) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            if reference.primitive != PrimitiveType::Unsigned {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            let Some(max_physical) = max_physical.filter(|value| *value > 0) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            let max_physical = if reference.width == 64 {
                max_physical
            } else {
                max_physical.min((1u64 << reference.width) - 1)
            };
            if max_physical == 0 {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
            (
                RepeatTermination::FieldRef {
                    field: reference.field,
                    width: reference.width,
                },
                0,
                max_physical,
            )
        }
        _ => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
    };
    if let (RepeatTermination::FixedCount { count }, Some((min, max))) = (termination, size)
        && (count < min || count > max)
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::ContradictoryOption,
            contract_field.full_name.clone(),
        ));
    }
    if finish_below_bits.is_some() && termination != RepeatTermination::End {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let logical_field = match logical {
        Some(name) => {
            let Some(reference) = scalar_fields.get(&name) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            if reference.primitive != PrimitiveType::Unsigned {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            Some((reference.field, reference.width))
        }
        None => None,
    };
    if logical_field.is_some() && count_map.is_empty() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    if !count_map.is_empty() {
        let code_width = match termination {
            RepeatTermination::CountPrefix { prefix_bits } => prefix_bits,
            RepeatTermination::FieldRef { width, .. } => width,
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
        };
        for (index, row) in count_map.iter().enumerate() {
            if (logical_field.is_none() && row.logical != row.physical)
                || (code_width < 64 && row.code >= (1u64 << code_width))
                || row.physical > max_physical
                || count_map[..index]
                    .iter()
                    .any(|other| other.code == row.code || other.physical == row.physical)
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
        }
    }
    let mut element_field = contract_field.clone();
    element_field.label = crate::descriptor::Label::Optional;
    element_field.real_oneof = None;
    let mut element_source = source.clone();
    element_source
        .options
        .decoded
        .retain(|option| !matches!(option_suffix(&option.extension), "SEQUENCE_OF" | "WHEN"));
    if !source
        .options
        .decoded
        .iter()
        .any(|option| option_suffix(&option.extension) == "FRAME")
        && matches!(
            termination,
            RepeatTermination::CountPrefix { .. }
                | RepeatTermination::FixedCount { .. }
                | RepeatTermination::FieldRef { .. }
        )
        && let Some(contract_message) = contract.message_by_id(message)
        && let Some(element_source) = find_message(contract, &contract_message.full_name)
        && single_choice_oneof_message(contract_message, element_source)
        && let Ok((node, _, _)) = lower_root_node(
            artifact,
            budget,
            contract,
            tables,
            &contract_message.full_name,
        )
        && let Some((body, max_element_bits)) = self_delimited_table_body(node)
    {
        return Ok(Some(LoweredRepeatedMessage::Fixed(RepeatedMessageSpec {
            field: contract_field.id,
            message,
            name: contract_field.full_name.clone(),
            termination,
            element_bits: max_element_bits,
            min_physical,
            max_physical,
            size,
            finish_below_bits,
            count_map,
            logical_field,
            at_bit,
            body: Box::new(body),
        })));
    }
    let child = lower_message_call(
        artifact,
        budget,
        contract,
        &element_field,
        &element_source,
        tables,
        false,
        true,
        false,
        None,
        None,
        &[],
    )?;
    match child {
        CheckedNode::MessageCall {
            message: call_message,
            full_name,
            field: _,
            scoped: _,
            region_bits,
            rest_reserve_bits,
            at_bit: _,
            body,
        } => {
            if region_bits == 0 || max_physical.checked_mul(region_bits).is_none() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            if let Some(finish) = finish_below_bits
                && (finish == 0 || finish > region_bits)
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
            Ok(Some(LoweredRepeatedMessage::Fixed(RepeatedMessageSpec {
                field: contract_field.id,
                message,
                name: contract_field.full_name.clone(),
                termination,
                element_bits: region_bits,
                min_physical,
                max_physical,
                size,
                finish_below_bits,
                count_map,
                logical_field,
                at_bit,
                body: Box::new(CheckedNode::MessageCall {
                    message: call_message,
                    full_name,
                    field: contract_field.id,
                    scoped: false,
                    region_bits,
                    rest_reserve_bits,
                    at_bit: None,
                    body,
                }),
            })))
        }
        CheckedNode::Delegate {
            delegate,
            value_type,
            input_bits,
            ..
        } => {
            if input_bits == 0 || max_physical.checked_mul(input_bits).is_none() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            Ok(Some(LoweredRepeatedMessage::Fixed(RepeatedMessageSpec {
                field: contract_field.id,
                message,
                name: contract_field.full_name.clone(),
                termination,
                element_bits: input_bits,
                min_physical,
                max_physical,
                size,
                finish_below_bits,
                count_map,
                logical_field,
                at_bit,
                body: Box::new(CheckedNode::Delegate {
                    field: contract_field.id,
                    name: contract_field.full_name.clone(),
                    delegate,
                    value_type,
                    input_bits,
                    constraint: None,
                    at_bit: None,
                }),
            })))
        }
        CheckedNode::PrefixedMessageCall {
            prefix_bits,
            unit_bits,
            included_bits,
            region_bits,
            body,
            ..
        } if unit_bits == 8
            && included_bits == 0
            && termination == RepeatTermination::End
            && finish_below_bits.is_none()
            && count_map.is_empty() =>
        {
            let (min_octets, max_octets) = match region_bits {
                Some(bits) if bits > 0 && bits % 8 == 0 => (bits / 8, bits / 8),
                Some(_) => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
                None => (
                    0,
                    if prefix_bits == 64 {
                        u64::MAX
                    } else {
                        (1u64 << prefix_bits) - 1
                    },
                ),
            };
            let Some(item_bits) = max_octets
                .checked_mul(8)
                .and_then(|bits| prefix_bits.checked_add(bits))
            else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    contract_field.full_name.clone(),
                ));
            };
            if max_physical.checked_mul(item_bits).is_none() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    contract_field.full_name.clone(),
                ));
            }
            Ok(Some(LoweredRepeatedMessage::Prefixed(
                RepeatedPrefixedMessageSpec {
                    field: contract_field.id,
                    message,
                    name: contract_field.full_name.clone(),
                    length_field: None,
                    prefix_bits,
                    extra_bits: 0,
                    min_octets,
                    max_octets,
                    min_physical: if allow_empty { 0 } else { 1 },
                    max_physical,
                    size,
                    at_bit,
                    body,
                },
            )))
        }
        _ => Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        )),
    }
}

fn lower_repeated_scalar(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_field: &ContractField,
    source: &crate::descriptor::FieldDescriptor,
    scalar_fields: &BTreeMap<String, PrimitiveSpec>,
    allow_guard: bool,
) -> Result<Option<RepeatedScalarSpec>, DescriptorError> {
    if contract_field.label != crate::descriptor::Label::Repeated {
        return Ok(None);
    }
    if contract_field.proto3_optional
        || contract_field.real_oneof.is_some()
        || contract_field.extendee.is_some()
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let primitive = match contract_field.kind {
        FieldKind::Uint32 | FieldKind::Uint64 => PrimitiveType::Unsigned,
        FieldKind::Int32 | FieldKind::Int64 | FieldKind::Sint32 | FieldKind::Sint64 => {
            PrimitiveType::Signed
        }
        FieldKind::Bool => PrimitiveType::Boolean,
        FieldKind::Enum => PrimitiveType::Enum,
        _ => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
    };
    if primitive != PrimitiveType::Enum && contract_field.type_ref.is_some() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let mut width = None;
    let mut count_prefix_bits = None;
    let mut fixed_count = None;
    let mut field_ref = None;
    let mut marker_width_bits = None;
    let mut marker_value = None;
    let mut marker_parent = None;
    let mut end = None;
    let mut finish_below_bits = None;
    let mut count_map = Vec::new();
    let mut logical = None;
    let mut allow_empty = false;
    let mut little_endian = false;
    let mut lsb_first = false;
    let mut integer = None;
    let mut boolean = None;
    let mut size = None;
    let mut max_physical = None;
    let mut at_bit = None;
    for option in codec_options(&source.options.decoded) {
        match option_suffix(&option.extension) {
            "WHEN" if allow_guard => {}
            "LAYOUT" => {
                let DecodedValue::Message { fields, .. } = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.LAYOUT", contract_field.full_name),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "LITTLE_ENDIAN" => match field.value {
                            DecodedValue::Bool(value) => little_endian = value,
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.LITTLE_ENDIAN", contract_field.full_name),
                                ));
                            }
                        },
                        "LSB_FIRST" => match field.value {
                            DecodedValue::Bool(value) => lsb_first = value,
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.LSB_FIRST", contract_field.full_name),
                                ));
                            }
                        },
                        "AT_BIT" => match field.value {
                            DecodedValue::Uint64(value) => at_bit = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.LAYOUT.AT_BIT", contract_field.full_name),
                                ));
                            }
                        },
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.LAYOUT.{}", contract_field.full_name, field.name),
                            ));
                        }
                    }
                }
            }
            "BITS" => match option.value {
                DecodedValue::Uint32(value) => width = Some(u64::from(value)),
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.BITS", contract_field.full_name),
                    ));
                }
            },
            "INTEGER" => {
                let Some(parsed) = parse_integer_constraint(&option.value) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.INTEGER", contract_field.full_name),
                    ));
                };
                if integer.replace(parsed).is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.INTEGER", contract_field.full_name),
                    ));
                }
            }
            "BOOLEAN" => {
                let Some(parsed) = parse_boolean_constraint(&option.value) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.BOOLEAN", contract_field.full_name),
                    ));
                };
                if boolean.replace(parsed).is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.BOOLEAN", contract_field.full_name),
                    ));
                }
            }
            "SEQUENCE_OF" => {
                let DecodedValue::Message { fields, .. } = &option.value else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        format!("{}.SEQUENCE_OF", contract_field.full_name),
                    ));
                };
                for field in fields {
                    match field.name.as_str() {
                        "COUNT" => {
                            let DecodedValue::Message {
                                fields: count_fields,
                                ..
                            } = &field.value
                            else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.COUNT", contract_field.full_name),
                                ));
                            };
                            for count_field in count_fields {
                                match count_field.name.as_str() {
                                    "PREFIX_BITS" => {
                                        let DecodedValue::Uint32(value) = count_field.value else {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.COUNT.PREFIX_BITS",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        };
                                        count_prefix_bits = Some(u64::from(value));
                                    }
                                    "FIXED" => {
                                        let DecodedValue::Uint64(value) = count_field.value else {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.COUNT.FIXED",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        };
                                        fixed_count = Some(value);
                                    }
                                    "FIELD_REF" => {
                                        let DecodedValue::String(name) = &count_field.value else {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.COUNT.FIELD_REF",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        };
                                        field_ref = Some(name.clone());
                                    }
                                    other => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::UnsupportedRequiredConstruct,
                                            format!(
                                                "{}.SEQUENCE_OF.COUNT.{other}",
                                                contract_field.full_name
                                            ),
                                        ));
                                    }
                                }
                            }
                        }
                        "MARKER" => {
                            let DecodedValue::Message { fields, .. } = &field.value else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.MARKER", contract_field.full_name),
                                ));
                            };
                            for marker_field in fields {
                                match marker_field.name.as_str() {
                                    "WIDTH" => match marker_field.value {
                                        DecodedValue::Uint32(value) => {
                                            marker_width_bits = Some(u64::from(value));
                                        }
                                        _ => {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.MARKER.WIDTH",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        }
                                    },
                                    "VALUE" => match marker_field.value {
                                        DecodedValue::Uint64(value) => marker_value = Some(value),
                                        _ => {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.MARKER.VALUE",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        }
                                    },
                                    "PARENT" => match marker_field.value {
                                        DecodedValue::Bool(value) => marker_parent = Some(value),
                                        _ => {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.MARKER.PARENT",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        }
                                    },
                                    other => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::UnsupportedRequiredConstruct,
                                            format!(
                                                "{}.SEQUENCE_OF.MARKER.{other}",
                                                contract_field.full_name
                                            ),
                                        ));
                                    }
                                }
                            }
                        }
                        "ALLOW_EMPTY" => match field.value {
                            DecodedValue::Bool(value) => allow_empty = value,
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.ALLOW_EMPTY", contract_field.full_name),
                                ));
                            }
                        },
                        "SIZE" => {
                            if size.is_some() {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.SIZE", contract_field.full_name),
                                ));
                            }
                            let DecodedValue::Message {
                                fields: constraint, ..
                            } = &field.value
                            else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.SIZE", contract_field.full_name),
                                ));
                            };
                            if constraint.len() != 1 {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.SIZE", contract_field.full_name),
                                ));
                            }
                            match constraint[0].name.as_str() {
                                "FIXED" => match constraint[0].value {
                                    DecodedValue::Uint64(value) => size = Some((value, value)),
                                    _ => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::InvalidSource,
                                            format!(
                                                "{}.SEQUENCE_OF.SIZE.FIXED",
                                                contract_field.full_name
                                            ),
                                        ));
                                    }
                                },
                                "RANGE" => {
                                    let DecodedValue::Message { fields: bounds, .. } =
                                        &constraint[0].value
                                    else {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::InvalidSource,
                                            format!(
                                                "{}.SEQUENCE_OF.SIZE.RANGE",
                                                contract_field.full_name
                                            ),
                                        ));
                                    };
                                    let mut min = 0u64;
                                    let mut max = u64::MAX;
                                    for bound in bounds {
                                        match bound.name.as_str() {
                                            "MIN" => match bound.value {
                                                DecodedValue::Uint64(value) => min = value,
                                                _ => {
                                                    return Err(plan_error(
                                                        artifact,
                                                        budget,
                                                        Phase::Lower,
                                                        Code::InvalidSource,
                                                        format!(
                                                            "{}.SEQUENCE_OF.SIZE.RANGE.MIN",
                                                            contract_field.full_name
                                                        ),
                                                    ));
                                                }
                                            },
                                            "MAX" => match bound.value {
                                                DecodedValue::Uint64(value) => max = value,
                                                _ => {
                                                    return Err(plan_error(
                                                        artifact,
                                                        budget,
                                                        Phase::Lower,
                                                        Code::InvalidSource,
                                                        format!(
                                                            "{}.SEQUENCE_OF.SIZE.RANGE.MAX",
                                                            contract_field.full_name
                                                        ),
                                                    ));
                                                }
                                            },
                                            other => {
                                                return Err(plan_error(
                                                    artifact,
                                                    budget,
                                                    Phase::Lower,
                                                    Code::UnsupportedRequiredConstruct,
                                                    format!(
                                                        "{}.SEQUENCE_OF.SIZE.RANGE.{other}",
                                                        contract_field.full_name
                                                    ),
                                                ));
                                            }
                                        }
                                    }
                                    if min > max {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::InvalidSource,
                                            format!(
                                                "{}.SEQUENCE_OF.SIZE.RANGE",
                                                contract_field.full_name
                                            ),
                                        ));
                                    }
                                    size = Some((min, max));
                                }
                                _ => {
                                    return Err(plan_error(
                                        artifact,
                                        budget,
                                        Phase::Lower,
                                        Code::UnsupportedRequiredConstruct,
                                        format!("{}.SEQUENCE_OF.SIZE", contract_field.full_name),
                                    ));
                                }
                            }
                        }
                        "MAP" => {
                            let DecodedValue::Message { fields, .. } = &field.value else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.MAP", contract_field.full_name),
                                ));
                            };
                            let mut code = None;
                            let mut physical = None;
                            let mut row_logical = None;
                            for row_field in fields {
                                match row_field.name.as_str() {
                                    "CODE" => match row_field.value {
                                        DecodedValue::Uint64(value) => code = Some(value),
                                        _ => {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.MAP.CODE",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        }
                                    },
                                    "PHYSICAL" => match row_field.value {
                                        DecodedValue::Uint64(value) => physical = Some(value),
                                        _ => {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.MAP.PHYSICAL",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        }
                                    },
                                    "LOGICAL" => match row_field.value {
                                        DecodedValue::Uint64(value) => row_logical = Some(value),
                                        _ => {
                                            return Err(plan_error(
                                                artifact,
                                                budget,
                                                Phase::Lower,
                                                Code::InvalidSource,
                                                format!(
                                                    "{}.SEQUENCE_OF.MAP.LOGICAL",
                                                    contract_field.full_name
                                                ),
                                            ));
                                        }
                                    },
                                    other => {
                                        return Err(plan_error(
                                            artifact,
                                            budget,
                                            Phase::Lower,
                                            Code::UnsupportedRequiredConstruct,
                                            format!(
                                                "{}.SEQUENCE_OF.MAP.{other}",
                                                contract_field.full_name
                                            ),
                                        ));
                                    }
                                }
                            }
                            let (Some(code), Some(physical), Some(logical)) =
                                (code, physical, row_logical)
                            else {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::UnsupportedRequiredConstruct,
                                    format!("{}.SEQUENCE_OF.MAP", contract_field.full_name),
                                ));
                            };
                            count_map.push(crate::ir::RepeatCountMapRow {
                                code,
                                physical,
                                logical,
                            });
                        }
                        "LOGICAL" => match &field.value {
                            DecodedValue::String(value) => logical = Some(value.clone()),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.LOGICAL", contract_field.full_name),
                                ));
                            }
                        },
                        "END" => match field.value {
                            DecodedValue::Bool(value) => end = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!("{}.SEQUENCE_OF.END", contract_field.full_name),
                                ));
                            }
                        },
                        "FINISH_BELOW_BITS" => match field.value {
                            DecodedValue::Uint32(value) => {
                                finish_below_bits = Some(u64::from(value));
                            }
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!(
                                        "{}.SEQUENCE_OF.FINISH_BELOW_BITS",
                                        contract_field.full_name
                                    ),
                                ));
                            }
                        },
                        "MAX_PHYSICAL" => match field.value {
                            DecodedValue::Uint64(value) => max_physical = Some(value),
                            _ => {
                                return Err(plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::InvalidSource,
                                    format!(
                                        "{}.SEQUENCE_OF.MAX_PHYSICAL",
                                        contract_field.full_name
                                    ),
                                ));
                            }
                        },
                        other => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                format!("{}.SEQUENCE_OF.{other}", contract_field.full_name),
                            ));
                        }
                    }
                }
            }
            other => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("{}.{other}", contract_field.full_name),
                ));
            }
        }
    }
    let width = width.ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        )
    })?;
    let termination = match (
        count_prefix_bits,
        fixed_count,
        field_ref,
        marker_width_bits,
        marker_value,
        end,
    ) {
        (Some(prefix_bits), None, None, None, None, None) if (1..=64).contains(&prefix_bits) => {
            RepeatTermination::CountPrefix { prefix_bits }
        }
        (None, Some(count), None, None, None, None) => RepeatTermination::FixedCount { count },
        (None, None, Some(name), None, None, None) => {
            let Some(reference) = scalar_fields.get(&name) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            };
            if reference.primitive != PrimitiveType::Unsigned {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            RepeatTermination::FieldRef {
                field: reference.field,
                width: reference.width,
            }
        }
        (None, None, None, Some(width_bits), Some(value), None)
            if (1..=64).contains(&width_bits)
                && (width_bits == 64 || value < (1u64 << width_bits)) =>
        {
            RepeatTermination::Marker {
                width_bits,
                value,
                parent: marker_parent == Some(true),
            }
        }
        (None, None, None, None, None, Some(true)) => RepeatTermination::End,
        _ => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
    };
    if let Some(finish) = finish_below_bits
        && (!matches!(termination, RepeatTermination::End) || finish == 0 || finish > width)
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("{}.SEQUENCE_OF.FINISH_BELOW_BITS", contract_field.full_name),
        ));
    }
    if logical.is_some() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    if !count_map.is_empty() {
        let code_width = match termination {
            RepeatTermination::CountPrefix { prefix_bits } => prefix_bits,
            RepeatTermination::FieldRef { width, .. } => width,
            _ => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
        };
        for (index, row) in count_map.iter().enumerate() {
            if row.logical != row.physical
                || (code_width < 64 && row.code >= (1u64 << code_width))
                || count_map[..index]
                    .iter()
                    .any(|other| other.code == row.code || other.physical == row.physical)
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.SEQUENCE_OF.MAP", contract_field.full_name),
                ));
            }
        }
    }
    let inferred_max = match termination {
        RepeatTermination::CountPrefix { prefix_bits } => Some(if !count_map.is_empty() {
            count_map.iter().map(|row| row.physical).max().unwrap_or(0)
        } else if prefix_bits == 64 {
            u64::MAX
        } else {
            (1u64 << prefix_bits) - 1
        }),
        RepeatTermination::FixedCount { count } => Some(count),
        RepeatTermination::FieldRef { width, .. } => Some(if !count_map.is_empty() {
            count_map.iter().map(|row| row.physical).max().unwrap_or(0)
        } else if width == 64 {
            u64::MAX
        } else {
            (1u64 << width) - 1
        }),
        RepeatTermination::Marker { .. } | RepeatTermination::End => None,
    };
    let max_physical = match (inferred_max, max_physical) {
        (Some(inferred), Some(explicit)) => {
            if let RepeatTermination::FixedCount { count } = termination
                && explicit < count
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ContradictoryOption,
                    contract_field.full_name.clone(),
                ));
            }
            explicit.min(inferred)
        }
        (Some(inferred), None) => inferred,
        (None, Some(explicit)) => explicit,
        (None, None) => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
    };
    if count_map.iter().any(|row| row.physical > max_physical) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("{}.SEQUENCE_OF.MAP", contract_field.full_name),
        ));
    }
    if let (RepeatTermination::FixedCount { count }, Some((min, max))) = (termination, size)
        && (count < min || count > max)
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::ContradictoryOption,
            contract_field.full_name.clone(),
        ));
    }
    if width == 0 || width > 64 || (primitive == PrimitiveType::Boolean && width != 1) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    let constraint = match (primitive, integer, boolean) {
        (PrimitiveType::Unsigned, Some(ParsedInteger::Unsigned(min, max)), None) => {
            let type_max = if width == 64 {
                u64::MAX
            } else {
                (1u64 << width) - 1
            };
            let min = min.unwrap_or(0);
            let max = max.unwrap_or(type_max);
            if min > max || max > type_max {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.INTEGER", contract_field.full_name),
                ));
            }
            Some(ScalarConstraint::Unsigned { min, max })
        }
        (PrimitiveType::Signed, Some(ParsedInteger::Signed(min, max)), None) => {
            let (type_min, type_max) = if width == 64 {
                (i64::MIN, i64::MAX)
            } else {
                let bound = 1i64 << (width - 1);
                (-bound, bound - 1)
            };
            let min = min.unwrap_or(type_min);
            let max = max.unwrap_or(type_max);
            if min > max || min < type_min || max > type_max {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{}.INTEGER", contract_field.full_name),
                ));
            }
            Some(ScalarConstraint::Signed { min, max })
        }
        (PrimitiveType::Boolean, None, Some(value)) => Some(ScalarConstraint::Boolean { value }),
        (_, None, None) => None,
        _ => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                contract_field.full_name.clone(),
            ));
        }
    };
    let (enum_id, enum_values) = if primitive == PrimitiveType::Enum {
        let (enum_id, enum_values) =
            lower_enum_mapping(artifact, budget, contract, contract_field, width)?;
        (Some(enum_id), enum_values)
    } else {
        (None, Vec::new())
    };
    if little_endian && (width % 8 != 0 || primitive == PrimitiveType::Boolean) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            format!("{}.LAYOUT.LITTLE_ENDIAN", contract_field.full_name),
        ));
    }
    let body_bound = max_physical.checked_mul(width);
    let node_bound = match termination {
        RepeatTermination::CountPrefix { prefix_bits } => {
            body_bound.and_then(|body| body.checked_add(prefix_bits))
        }
        RepeatTermination::FixedCount { .. } | RepeatTermination::FieldRef { .. } => body_bound,
        RepeatTermination::Marker {
            width_bits,
            parent: false,
            ..
        } => body_bound.and_then(|body| body.checked_add(width_bits)),
        RepeatTermination::Marker { parent: true, .. } | RepeatTermination::End => body_bound,
    };
    if node_bound.is_none() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_field.full_name.clone(),
        ));
    }
    Ok(Some(RepeatedScalarSpec {
        field: contract_field.id,
        name: contract_field.full_name.clone(),
        max_physical,
        size,
        allow_empty,
        finish_below_bits,
        count_map,
        termination,
        element: PrimitiveSpec {
            field: contract_field.id,
            name: contract_field.full_name.clone(),
            width,
            primitive,
            byte_order: if little_endian {
                ByteOrder::Little
            } else {
                ByteOrder::Big
            },
            bit_order: if lsb_first {
                BitOrder::LsbFirst
            } else {
                BitOrder::MsbFirst
            },
            at_bit: None,
            constraint,
            enum_id,
            enum_values,
        },
        at_bit,
    }))
}

fn record_unconditional_scalar(
    scalar_fields: &mut BTreeMap<String, PrimitiveSpec>,
    presence_fields: &mut BTreeMap<String, crate::value::FieldId>,
    spec: &PrimitiveSpec,
) {
    let name = short_field_name(&spec.name).to_string();
    scalar_fields.insert(name.clone(), spec.clone());
    presence_fields.insert(name, spec.field);
}

fn collect_unconditional_scalar_specs(node: &CheckedNode, out: &mut Vec<PrimitiveSpec>) {
    match node {
        CheckedNode::Primitive(spec) => out.push(spec.clone()),
        CheckedNode::AtomicGroup { members, .. } => out.extend(members.iter().cloned()),
        CheckedNode::MessageCall { scoped: true, .. }
        | CheckedNode::LengthMessageCall { scoped: true, .. }
        | CheckedNode::PrefixedMessageCall { scoped: true, .. } => {}
        CheckedNode::MessageCall {
            body,
            scoped: false,
            ..
        }
        | CheckedNode::LengthMessageCall {
            body,
            scoped: false,
            ..
        }
        | CheckedNode::PrefixedMessageCall {
            body,
            scoped: false,
            ..
        } => {
            collect_unconditional_scalar_specs(body, out);
        }
        CheckedNode::ScalarSpanAssert { carrier, body, .. } => {
            out.push(carrier.clone());
            out.push(body.clone());
        }
        CheckedNode::SpanAssert { carrier, .. } => out.push(carrier.clone()),
        CheckedNode::Sequence { children, .. } => {
            for child in children {
                collect_unconditional_scalar_specs(child, out);
            }
        }
        _ => {}
    }
}

fn guaranteed_presence_leaf(node: &CheckedNode) -> Option<crate::value::FieldId> {
    match node {
        CheckedNode::Primitive(spec) => Some(spec.field),
        CheckedNode::AtomicGroup { members, .. } => members.first().map(|spec| spec.field),
        CheckedNode::Octets(spec) => Some(spec.field),
        CheckedNode::Bits(spec) => Some(spec.field),
        CheckedNode::PrefixedOctets(spec) => Some(spec.field),
        CheckedNode::LengthOctets(spec) => Some(spec.field),
        CheckedNode::RepeatedScalar(spec) => Some(spec.field),
        CheckedNode::SpanAssert { carrier, .. } | CheckedNode::ScalarSpanAssert { carrier, .. } => {
            Some(carrier.field)
        }
        CheckedNode::MessageCall { body, .. }
        | CheckedNode::LengthMessageCall { body, .. }
        | CheckedNode::PrefixedMessageCall { body, .. } => guaranteed_presence_leaf(body),
        CheckedNode::Sequence { children, .. } => {
            children.iter().find_map(guaranteed_presence_leaf)
        }
        _ => None,
    }
}

fn register_message_wrapper_presence(
    contract_message: &ContractMessage,
    contract_field: &ContractField,
    child: &CheckedNode,
    presence_fields: &mut BTreeMap<String, crate::value::FieldId>,
) {
    let name = short_field_name(&contract_field.name).to_string();
    if contract_message.fields.iter().any(|candidate| {
        candidate.id != contract_field.id && short_field_name(&candidate.name) == name
    }) {
        return;
    }
    let Some(witness) = guaranteed_presence_leaf(child) else {
        return;
    };
    presence_fields.entry(name).or_insert(witness);
}

fn register_message_leaf_presence(
    contract: &SourceContract,
    contract_message: &ContractMessage,
    fields: &[crate::value::FieldId],
    presence_fields: &mut BTreeMap<String, crate::value::FieldId>,
) {
    for field in fields {
        let Some(name) = contract
            .messages
            .iter()
            .flat_map(|message| message.fields.iter())
            .find(|candidate| candidate.id == *field)
            .map(|candidate| short_field_name(&candidate.name).to_string())
        else {
            continue;
        };
        if contract_message
            .fields
            .iter()
            .any(|candidate| candidate.id != *field && short_field_name(&candidate.name) == name)
        {
            continue;
        }
        presence_fields.entry(name).or_insert(*field);
    }
}

#[allow(clippy::too_many_arguments)]
fn lower_sequence(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    contract_message: &ContractMessage,
    source: &MessageDescriptor,
    tables: &BTreeMap<String, TableSpec>,
    parent_scalars: Option<&BTreeMap<String, PrimitiveSpec>>,
    parent_presence: Option<&BTreeMap<String, crate::value::FieldId>>,
) -> Result<CheckedNode, DescriptorError> {
    let mut ordered = false;
    let mut check_values = Vec::new();
    for option in codec_options(&source.options.decoded) {
        if option_suffix(&option.extension) == "SEQUENCE" {
            if option.value == DecodedValue::Bool(true) {
                ordered = true;
            } else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
        } else if option_suffix(&option.extension) == "CHECK" {
            check_values.push(&option.value);
        } else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!(
                    "{}.{}",
                    contract_message.full_name,
                    option_suffix(&option.extension)
                ),
            ));
        }
    }
    if !ordered && !single_choice_oneof_message(contract_message, source) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            contract_message.full_name.clone(),
        ));
    }
    if source.fields.len() != contract_message.fields.len() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            contract_message.full_name.clone(),
        ));
    }
    let mut children = Vec::new();
    let mut scalar_fields: BTreeMap<String, PrimitiveSpec> = BTreeMap::new();
    if let Some(parent) = parent_scalars {
        for (name, spec) in parent {
            scalar_fields.insert(format!("../{name}"), spec.clone());
        }
    }
    let mut presence_fields: BTreeMap<String, crate::value::FieldId> = BTreeMap::new();
    if let Some(parent) = parent_presence {
        for (name, field) in parent {
            presence_fields.insert(format!("../{name}"), *field);
        }
    }
    let mut group: Option<(Vec<PrimitiveSpec>, u64, u64)> = None;
    let mut message_leaf_fields: Vec<crate::value::FieldId> = Vec::new();
    let mut scoped_message_fields = vec![false; contract_message.fields.len()];
    let mut message_type_instances: BTreeMap<MessageId, Vec<usize>> = BTreeMap::new();
    for (index, contract_field) in contract_message.fields.iter().enumerate() {
        if contract_field.label != crate::descriptor::Label::Optional
            || contract_field.kind != FieldKind::Message
            || contract_field.real_oneof.is_some()
        {
            continue;
        }
        let Some(TypeRef::Message(message_id)) = contract_field.type_ref else {
            continue;
        };
        message_type_instances
            .entry(message_id)
            .or_default()
            .push(index);
    }
    for indices in message_type_instances.values() {
        if indices.len() > 1 {
            for index in indices {
                scoped_message_fields[*index] = true;
            }
        }
    }
    let mut field_index = 0usize;
    while field_index < contract_message.fields.len() {
        let contract_field = &contract_message.fields[field_index];
        let source_field = &source.fields[field_index];
        if let Some(oneof) = contract_field.real_oneof {
            let first = contract_message
                .fields
                .iter()
                .position(|field| field.real_oneof == Some(oneof));
            if first != Some(field_index) {
                field_index += 1;
                continue;
            }
            let members: Vec<usize> = contract_message
                .fields
                .iter()
                .enumerate()
                .filter_map(|(index, field)| (field.real_oneof == Some(oneof)).then_some(index))
                .collect();
            let contiguous = members
                .iter()
                .enumerate()
                .all(|(offset, index)| *index == field_index + offset);
            if !contiguous || group.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            }
            let choice = lower_inline_choice(
                artifact,
                budget,
                contract,
                contract_message,
                source,
                oneof,
                &members,
                tables,
                &scalar_fields,
                &contiguous_preceding_suffixes(&children),
            )?;
            match &choice {
                CheckedNode::InlineChoice(spec) => {
                    for arm in &spec.arms {
                        if let Some(contract_arm) = contract_message
                            .fields
                            .iter()
                            .find(|candidate| candidate.id == arm.spec.field)
                        {
                            presence_fields.insert(
                                short_field_name(&contract_arm.name).to_string(),
                                arm.spec.field,
                            );
                        }
                    }
                }
                CheckedNode::TableChoice(spec) => {
                    register_message_leaf_presence(
                        contract,
                        contract_message,
                        &spec.arm_fields,
                        &mut presence_fields,
                    );
                }
                _ => {}
            }
            children.push(choice);
            field_index += members.len();
            continue;
        }
        if let Some(guard) = lower_guard(
            artifact,
            budget,
            contract_message,
            contract_field,
            source_field,
            &scalar_fields,
            &presence_fields,
        )? {
            if group.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            if contract_field.label == crate::descriptor::Label::Repeated
                && contract_field.kind == FieldKind::Message
            {
                if group.is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_message.full_name.clone(),
                    ));
                }
                let repeated = lower_repeated_message(
                    artifact,
                    budget,
                    contract,
                    contract_field,
                    source_field,
                    tables,
                    &scalar_fields,
                    true,
                )?
                .ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    )
                })?;
                let requires_last = match &repeated {
                    LoweredRepeatedMessage::Fixed(spec) => {
                        spec.termination == RepeatTermination::End
                    }
                    LoweredRepeatedMessage::Prefixed(_) => true,
                };
                if requires_last
                    && field_index.checked_add(1) != Some(contract_message.fields.len())
                {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
                let child = match repeated {
                    LoweredRepeatedMessage::Fixed(spec) => CheckedNode::RepeatedMessage(spec),
                    LoweredRepeatedMessage::Prefixed(spec) => {
                        CheckedNode::RepeatedPrefixedMessage(spec)
                    }
                };
                children.push(CheckedNode::GuardedNode {
                    guard,
                    child: Box::new(child),
                    field: contract_field.id,
                    body_fields: vec![contract_field.id],
                    direct_field: true,
                });
                presence_fields.insert(
                    short_field_name(&contract_field.name).to_string(),
                    contract_field.id,
                );
                field_index += 1;
                continue;
            }
            if contract_field.kind == FieldKind::Message {
                let mut child = lower_message_call(
                    artifact,
                    budget,
                    contract,
                    contract_field,
                    source_field,
                    tables,
                    true,
                    true,
                    false,
                    Some(&scalar_fields),
                    Some(&presence_fields),
                    &contiguous_preceding_suffixes(&children),
                )?;
                if scoped_message_fields[field_index] {
                    match &mut child {
                        CheckedNode::MessageCall { field, scoped, .. }
                        | CheckedNode::LengthMessageCall { field, scoped, .. }
                        | CheckedNode::PrefixedMessageCall { field, scoped, .. } => {
                            *field = contract_field.id;
                            *scoped = true;
                        }
                        _ => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                contract_field.full_name.clone(),
                            ));
                        }
                    }
                    presence_fields.insert(
                        short_field_name(&contract_field.name).to_string(),
                        contract_field.id,
                    );
                    children.push(CheckedNode::GuardedNode {
                        guard,
                        child: Box::new(child),
                        field: contract_field.id,
                        body_fields: vec![contract_field.id],
                        direct_field: false,
                    });
                    field_index += 1;
                    continue;
                }
                let mut body_fields = Vec::new();
                collect_checked_fields(&child, &mut body_fields);
                if body_fields
                    .iter()
                    .any(|field| message_leaf_fields.contains(field))
                {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_message.full_name.clone(),
                    ));
                }
                message_leaf_fields.extend(body_fields.iter().copied());
                register_message_leaf_presence(
                    contract,
                    contract_message,
                    &body_fields,
                    &mut presence_fields,
                );
                register_message_wrapper_presence(
                    contract_message,
                    contract_field,
                    &child,
                    &mut presence_fields,
                );
                children.push(CheckedNode::GuardedNode {
                    guard,
                    child: Box::new(child),
                    field: contract_field.id,
                    body_fields,
                    direct_field: false,
                });
                field_index += 1;
                continue;
            }
            if contract_field.kind == FieldKind::Bytes {
                let child = if let Some(bits) =
                    lower_bit_string(artifact, budget, contract_field, source_field, true, true)?
                {
                    CheckedNode::Bits(bits)
                } else {
                    match lower_octets(
                        artifact,
                        budget,
                        contract_field,
                        source_field,
                        true,
                        true,
                        false,
                        Some(&scalar_fields),
                        &contiguous_preceding_suffixes(&children),
                    )? {
                        OctetLowering::Fixed(spec) => CheckedNode::Octets(spec),
                        OctetLowering::Prefixed(spec) => CheckedNode::PrefixedOctets(spec),
                        OctetLowering::Length(spec) => CheckedNode::LengthOctets(spec),
                        OctetLowering::Rest(spec) => CheckedNode::RestOctets(spec),
                        OctetLowering::Delegate {
                            name,
                            length,
                            at_bit,
                        } => {
                            let input_bits = length.checked_mul(8).ok_or_else(|| {
                                plan_error(
                                    artifact,
                                    budget,
                                    Phase::Lower,
                                    Code::ArithmeticOverflow,
                                    contract_field.full_name.clone(),
                                )
                            })?;
                            CheckedNode::Delegate {
                                field: contract_field.id,
                                name: contract_field.full_name.clone(),
                                delegate: name,
                                value_type: DelegateValueType::Bytes { length },
                                input_bits,
                                constraint: None,
                                at_bit,
                            }
                        }
                        OctetLowering::RowBounded(_) => {
                            return Err(plan_error(
                                artifact,
                                budget,
                                Phase::Lower,
                                Code::UnsupportedRequiredConstruct,
                                contract_field.full_name.clone(),
                            ));
                        }
                    }
                };
                children.push(CheckedNode::GuardedNode {
                    guard,
                    child: Box::new(child),
                    field: contract_field.id,
                    body_fields: vec![contract_field.id],
                    direct_field: true,
                });
                presence_fields.insert(
                    short_field_name(&contract_field.name).to_string(),
                    contract_field.id,
                );
                field_index += 1;
                continue;
            }
            if contract_field.label == crate::descriptor::Label::Repeated {
                if group.is_some() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        contract_message.full_name.clone(),
                    ));
                }
                let repeated = lower_repeated_scalar(
                    artifact,
                    budget,
                    contract,
                    contract_field,
                    source_field,
                    &scalar_fields,
                    true,
                )?
                .ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    )
                })?;
                children.push(CheckedNode::GuardedNode {
                    guard,
                    child: Box::new(CheckedNode::RepeatedScalar(repeated)),
                    field: contract_field.id,
                    body_fields: vec![contract_field.id],
                    direct_field: true,
                });
                presence_fields.insert(
                    short_field_name(&contract_field.name).to_string(),
                    contract_field.id,
                );
                field_index += 1;
                continue;
            }
            let (spec, group_bits) = lower_primitive(
                artifact,
                budget,
                contract,
                contract_field,
                source_field,
                true,
            )?;
            if let Some(delegate) =
                delegate_option_name(artifact, budget, source_field, &contract_field.full_name)?
            {
                if group_bits.is_some()
                    || spec.byte_order != ByteOrder::Big
                    || spec.bit_order != BitOrder::MsbFirst
                    || spec.width == 0
                    || spec.width % 8 != 0
                    || scalar_delegate_value_type(&spec).is_none()
                {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("{}.DELEGATE", contract_field.full_name),
                    ));
                }
                children.push(CheckedNode::GuardedNode {
                    guard,
                    child: Box::new(CheckedNode::Delegate {
                        field: contract_field.id,
                        name: contract_field.full_name.clone(),
                        delegate,
                        value_type: scalar_delegate_value_type(&spec)
                            .expect("validated scalar delegate type"),
                        input_bits: spec.width,
                        constraint: spec.constraint.clone(),
                        at_bit: spec.at_bit,
                    }),
                    field: contract_field.id,
                    body_fields: vec![contract_field.id],
                    direct_field: true,
                });
                presence_fields.insert(
                    short_field_name(&contract_field.name).to_string(),
                    contract_field.id,
                );
                field_index += 1;
                continue;
            }
            if group_bits.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            presence_fields.insert(
                short_field_name(&contract_field.name).to_string(),
                spec.field,
            );
            children.push(CheckedNode::GuardedScalar { spec, guard });
            field_index += 1;
            continue;
        }
        if contract_field.label == crate::descriptor::Label::Repeated
            && contract_field.kind == FieldKind::Message
        {
            if group.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_field.full_name.clone(),
                ));
            }
            let repeated = lower_repeated_message(
                artifact,
                budget,
                contract,
                contract_field,
                source_field,
                tables,
                &scalar_fields,
                false,
            )?
            .ok_or_else(|| {
                plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                )
            })?;
            let requires_last = match &repeated {
                LoweredRepeatedMessage::Fixed(spec) => spec.termination == RepeatTermination::End,
                LoweredRepeatedMessage::Prefixed(_) => true,
            };
            if requires_last && field_index.checked_add(1) != Some(contract_message.fields.len()) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            match repeated {
                LoweredRepeatedMessage::Fixed(repeated) => {
                    children.push(CheckedNode::RepeatedMessage(repeated));
                }
                LoweredRepeatedMessage::Prefixed(repeated) => {
                    children.push(CheckedNode::RepeatedPrefixedMessage(repeated));
                }
            }
            presence_fields.insert(
                short_field_name(&contract_field.name).to_string(),
                contract_field.id,
            );
            field_index += 1;
            continue;
        }
        if let Some(repeated) = lower_repeated_scalar(
            artifact,
            budget,
            contract,
            contract_field,
            source_field,
            &scalar_fields,
            false,
        )? {
            if group.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            if repeated.termination == RepeatTermination::End
                && field_index.checked_add(1) != Some(contract_message.fields.len())
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_field.full_name.clone(),
                ));
            }
            children.push(CheckedNode::RepeatedScalar(repeated));
            presence_fields.insert(
                short_field_name(&contract_field.name).to_string(),
                contract_field.id,
            );
            field_index += 1;
            continue;
        }
        if let Some(target) = derive_measure_octets(source_field) {
            if group.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            let Some(next_index) = field_index.checked_add(1) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            };
            let (Some(next_field), Some(next_source)) = (
                contract_message.fields.get(next_index),
                source.fields.get(next_index),
            ) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            };
            if next_field.name != target {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("{}.DERIVE", contract_field.full_name),
                ));
            }
            let carrier = lower_carrier_spec(artifact, budget, contract_field, source_field)?;
            presence_fields.insert(
                short_field_name(&contract_field.name).to_string(),
                carrier.field,
            );
            scalar_fields.insert(
                short_field_name(&contract_field.name).to_string(),
                carrier.clone(),
            );
            if next_field.kind == FieldKind::Bytes {
                let body = match lower_octets(
                    artifact,
                    budget,
                    next_field,
                    next_source,
                    false,
                    false,
                    false,
                    None,
                    &[],
                )? {
                    OctetLowering::Prefixed(spec) => spec,
                    OctetLowering::Fixed(_) => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            next_field.full_name.clone(),
                        ));
                    }
                    OctetLowering::Length(_) => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            next_field.full_name.clone(),
                        ));
                    }
                    OctetLowering::Rest(_) => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            next_field.full_name.clone(),
                        ));
                    }
                    OctetLowering::RowBounded(_) => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            next_field.full_name.clone(),
                        ));
                    }
                    OctetLowering::Delegate { .. } => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            next_field.full_name.clone(),
                        ));
                    }
                };
                if body.prefix_bits % 8 != 0 {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        next_field.full_name.clone(),
                    ));
                }
                presence_fields.insert(short_field_name(&next_field.name).to_string(), body.field);
                children.push(CheckedNode::SpanAssert { carrier, body });
            } else if matches!(
                next_field.kind,
                FieldKind::Uint32
                    | FieldKind::Uint64
                    | FieldKind::Int32
                    | FieldKind::Int64
                    | FieldKind::Sint32
                    | FieldKind::Sint64
                    | FieldKind::Enum
            ) {
                let (body, prefix_bits, ignore_suffix) =
                    lower_scalar_span_body(artifact, budget, contract, next_field, next_source)?;
                presence_fields.insert(short_field_name(&next_field.name).to_string(), body.field);
                scalar_fields.insert(short_field_name(&next_field.name).to_string(), body.clone());
                children.push(CheckedNode::ScalarSpanAssert {
                    carrier,
                    body,
                    prefix_bits,
                    ignore_suffix,
                });
            } else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    next_field.full_name.clone(),
                ));
            }
            field_index += 2;
            continue;
        }
        if contract_field.kind == FieldKind::Message {
            if group.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            let mut child = lower_message_call(
                artifact,
                budget,
                contract,
                contract_field,
                source_field,
                tables,
                false,
                true,
                false,
                Some(&scalar_fields),
                Some(&presence_fields),
                &contiguous_preceding_suffixes(&children),
            )?;
            if scoped_message_fields[field_index] {
                match &mut child {
                    CheckedNode::MessageCall { field, scoped, .. }
                    | CheckedNode::LengthMessageCall { field, scoped, .. }
                    | CheckedNode::PrefixedMessageCall { field, scoped, .. } => {
                        *field = contract_field.id;
                        *scoped = true;
                    }
                    _ => {
                        return Err(plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::UnsupportedRequiredConstruct,
                            contract_field.full_name.clone(),
                        ));
                    }
                }
                presence_fields.insert(
                    short_field_name(&contract_field.name).to_string(),
                    contract_field.id,
                );
                children.push(child);
                field_index += 1;
                continue;
            }
            let mut body_fields = Vec::new();
            collect_checked_fields(&child, &mut body_fields);
            if body_fields
                .iter()
                .any(|field| message_leaf_fields.contains(field))
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    contract_message.full_name.clone(),
                ));
            }
            message_leaf_fields.extend(body_fields.iter().copied());
            register_message_leaf_presence(
                contract,
                contract_message,
                &body_fields,
                &mut presence_fields,
            );
            register_message_wrapper_presence(
                contract_message,
                contract_field,
                &child,
                &mut presence_fields,
            );
            let mut scalar_specs = Vec::new();
            collect_unconditional_scalar_specs(&child, &mut scalar_specs);
            for spec in scalar_specs {
                let name = short_field_name(&spec.name).to_string();
                if contract_message.fields.iter().any(|candidate| {
                    candidate.id != spec.field && short_field_name(&candidate.name) == name
                }) {
                    continue;
                }
                scalar_fields.entry(name).or_insert(spec);
            }
            children.push(child);
            field_index += 1;
            continue;
        }
        if contract_field.kind == FieldKind::Bytes {
            if group.is_some() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            if let Some(bits) =
                lower_bit_string(artifact, budget, contract_field, source_field, false, true)?
            {
                children.push(CheckedNode::Bits(bits));
                presence_fields.insert(
                    short_field_name(&contract_field.name).to_string(),
                    contract_field.id,
                );
                field_index += 1;
                continue;
            }
            match lower_octets(
                artifact,
                budget,
                contract_field,
                source_field,
                false,
                true,
                false,
                Some(&scalar_fields),
                &contiguous_preceding_suffixes(&children),
            )? {
                OctetLowering::Fixed(spec) => {
                    presence_fields.insert(
                        short_field_name(&contract_field.name).to_string(),
                        contract_field.id,
                    );
                    children.push(CheckedNode::Octets(spec));
                }
                OctetLowering::Prefixed(spec) => {
                    presence_fields.insert(
                        short_field_name(&contract_field.name).to_string(),
                        contract_field.id,
                    );
                    children.push(CheckedNode::PrefixedOctets(spec));
                }
                OctetLowering::Length(spec) => {
                    presence_fields.insert(
                        short_field_name(&contract_field.name).to_string(),
                        contract_field.id,
                    );
                    children.push(CheckedNode::LengthOctets(spec));
                }
                OctetLowering::Rest(spec) => {
                    presence_fields.insert(
                        short_field_name(&contract_field.name).to_string(),
                        contract_field.id,
                    );
                    children.push(CheckedNode::RestOctets(spec));
                }
                OctetLowering::Delegate {
                    name,
                    length,
                    at_bit,
                } => {
                    let input_bits = length.checked_mul(8).ok_or_else(|| {
                        plan_error(
                            artifact,
                            budget,
                            Phase::Lower,
                            Code::ArithmeticOverflow,
                            contract_field.full_name.clone(),
                        )
                    })?;
                    presence_fields.insert(
                        short_field_name(&contract_field.name).to_string(),
                        contract_field.id,
                    );
                    children.push(CheckedNode::Delegate {
                        field: contract_field.id,
                        name: contract_field.full_name.clone(),
                        delegate: name,
                        value_type: DelegateValueType::Bytes { length },
                        input_bits,
                        constraint: None,
                        at_bit,
                    });
                }
                OctetLowering::RowBounded(_) => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        contract_field.full_name.clone(),
                    ));
                }
            }
            field_index += 1;
            continue;
        }
        let (spec, group_bits) = lower_primitive(
            artifact,
            budget,
            contract,
            contract_field,
            source_field,
            false,
        )?;
        if let Some(delegate) =
            delegate_option_name(artifact, budget, source_field, &contract_field.full_name)?
        {
            if group.is_some()
                || group_bits.is_some()
                || spec.byte_order != ByteOrder::Big
                || spec.bit_order != BitOrder::MsbFirst
                || spec.width == 0
                || spec.width % 8 != 0
                || scalar_delegate_value_type(&spec).is_none()
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("{}.DELEGATE", contract_field.full_name),
                ));
            }
            record_unconditional_scalar(&mut scalar_fields, &mut presence_fields, &spec);
            children.push(CheckedNode::Delegate {
                field: contract_field.id,
                name: contract_field.full_name.clone(),
                delegate,
                value_type: scalar_delegate_value_type(&spec)
                    .expect("validated scalar delegate type"),
                input_bits: spec.width,
                constraint: spec.constraint.clone(),
                at_bit: spec.at_bit,
            });
            field_index += 1;
            continue;
        }
        if let Some((members, total, target)) = group.as_mut() {
            if group_bits.is_some()
                || spec.byte_order != ByteOrder::Big
                || spec.bit_order != BitOrder::MsbFirst
                || spec.at_bit.is_some()
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            *total = total.checked_add(spec.width).ok_or_else(|| {
                plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    contract_message.full_name.clone(),
                )
            })?;
            if *total > *target {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            members.push(spec);
            if *total == *target {
                let completed = group.take().expect("group is present");
                for member in &completed.0 {
                    record_unconditional_scalar(&mut scalar_fields, &mut presence_fields, member);
                }
                children.push(CheckedNode::AtomicGroup {
                    members: completed.0,
                    width: completed.2,
                });
            }
        } else if let Some(target) = group_bits {
            if spec.byte_order != ByteOrder::Big || spec.bit_order != BitOrder::MsbFirst {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
            if spec.width == target {
                record_unconditional_scalar(&mut scalar_fields, &mut presence_fields, &spec);
                children.push(CheckedNode::AtomicGroup {
                    members: vec![spec],
                    width: target,
                });
            } else if spec.width < target {
                group = Some((vec![spec.clone()], spec.width, target));
            } else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    contract_message.full_name.clone(),
                ));
            }
        } else {
            record_unconditional_scalar(&mut scalar_fields, &mut presence_fields, &spec);
            children.push(CheckedNode::Primitive(spec));
        }
        field_index += 1;
    }
    if group.is_some() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            contract_message.full_name.clone(),
        ));
    }
    for (index, child) in children.iter().enumerate() {
        let (full_name, reserve_bits) = match child {
            CheckedNode::MessageCall {
                full_name,
                rest_reserve_bits: Some(reserve_bits),
                ..
            } => (full_name, *reserve_bits),
            CheckedNode::GuardedNode { child, .. } => match child.as_ref() {
                CheckedNode::MessageCall {
                    full_name,
                    rest_reserve_bits: Some(reserve_bits),
                    ..
                } => (full_name, *reserve_bits),
                _ => continue,
            },
            _ => continue,
        };
        let mut suffix_bits = 0u64;
        for next in &children[index + 1..] {
            let Some(bits) = fixed_bits(next) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    full_name.clone(),
                ));
            };
            suffix_bits = suffix_bits.checked_add(bits).ok_or_else(|| {
                plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    full_name.clone(),
                )
            })?;
        }
        if suffix_bits != reserve_bits {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                full_name.clone(),
            ));
        }
    }
    for (index, child) in children.iter().enumerate() {
        let spec = match child {
            CheckedNode::Octets(spec) if spec.rest_reserve_bits.is_some() => spec,
            CheckedNode::GuardedNode { child, .. } => match child.as_ref() {
                CheckedNode::Octets(spec) if spec.rest_reserve_bits.is_some() => spec,
                _ => continue,
            },
            _ => continue,
        };
        let reserve_bits = spec.rest_reserve_bits.expect("checked above");
        let mut suffix_bits = 0u64;
        for next in &children[index + 1..] {
            let Some(bits) = fixed_bits(next) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    spec.name.clone(),
                ));
            };
            suffix_bits = suffix_bits.checked_add(bits).ok_or_else(|| {
                plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    spec.name.clone(),
                )
            })?;
        }
        if suffix_bits != reserve_bits {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                spec.name.clone(),
            ));
        }
    }
    for (index, child) in children.iter().enumerate() {
        let CheckedNode::TableChoice(spec) = child else {
            continue;
        };
        for row in &spec.rows {
            let Some(TableArmSpec::Message { name, body, .. }) = &row.spec else {
                continue;
            };
            let CheckedNode::MessageCall {
                rest_reserve_bits: Some(reserve_bits),
                ..
            } = body.as_ref()
            else {
                continue;
            };
            let mut suffix_bits = 0u64;
            for next in &children[index + 1..] {
                let Some(bits) = fixed_bits(next) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        name.clone(),
                    ));
                };
                suffix_bits = suffix_bits.checked_add(bits).ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ArithmeticOverflow,
                        name.clone(),
                    )
                })?;
            }
            if suffix_bits != *reserve_bits {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    name.clone(),
                ));
            }
        }
    }
    for (index, child) in children.iter().enumerate() {
        let spec = match child {
            CheckedNode::RestOctets(spec) => spec,
            CheckedNode::GuardedNode { child, .. } => match child.as_ref() {
                CheckedNode::RestOctets(spec) => spec,
                _ => continue,
            },
            _ => continue,
        };
        let mut suffix_bits = 0u64;
        for next in &children[index + 1..] {
            let Some(bits) = fixed_bits(next) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    spec.name.clone(),
                ));
            };
            suffix_bits = suffix_bits.checked_add(bits).ok_or_else(|| {
                plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    spec.name.clone(),
                )
            })?;
        }
        if suffix_bits != spec.reserve_bits {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                spec.name.clone(),
            ));
        }
    }
    let mut fixed_offset = Some(0u64);
    for child in &children {
        let at = match child {
            CheckedNode::Primitive(spec) | CheckedNode::GuardedScalar { spec, .. } => spec
                .at_bit
                .map(|at_bit| (at_bit, Some(spec.width), spec.name.as_str())),
            CheckedNode::Octets(spec) => spec.at_bit.map(|at_bit| {
                (
                    at_bit,
                    Some(spec.octets.saturating_mul(8)),
                    spec.name.as_str(),
                )
            }),
            CheckedNode::PrefixedOctets(spec) => {
                spec.at_bit.map(|at_bit| (at_bit, None, spec.name.as_str()))
            }
            CheckedNode::LengthOctets(spec) => {
                spec.at_bit.map(|at_bit| (at_bit, None, spec.name.as_str()))
            }
            CheckedNode::Bits(spec) => spec.at_bit.map(|at_bit| {
                (
                    at_bit,
                    Some(spec.octets.saturating_mul(8)),
                    spec.name.as_str(),
                )
            }),
            CheckedNode::RepeatedScalar(spec) => {
                spec.at_bit.map(|at_bit| (at_bit, None, spec.name.as_str()))
            }
            CheckedNode::RepeatedMessage(spec) => {
                spec.at_bit.map(|at_bit| (at_bit, None, spec.name.as_str()))
            }
            CheckedNode::RepeatedPrefixedMessage(spec) => {
                spec.at_bit.map(|at_bit| (at_bit, None, spec.name.as_str()))
            }
            CheckedNode::RestOctets(spec) => {
                spec.at_bit.map(|at_bit| (at_bit, None, spec.name.as_str()))
            }
            CheckedNode::MessageCall {
                at_bit,
                region_bits,
                full_name,
                ..
            } => at_bit.map(|at_bit| (at_bit, Some(*region_bits), full_name.as_str())),
            CheckedNode::LengthMessageCall {
                at_bit,
                region_bits,
                full_name,
                ..
            } => at_bit.map(|at_bit| (at_bit, *region_bits, full_name.as_str())),
            CheckedNode::PrefixedMessageCall {
                at_bit,
                prefix_bits,
                region_bits,
                full_name,
                ..
            } => at_bit.map(|at_bit| {
                (
                    at_bit,
                    region_bits.and_then(|region| prefix_bits.checked_add(region)),
                    full_name.as_str(),
                )
            }),
            _ => None,
        };
        if let Some((at_bit, width, name)) = at {
            if width.is_some_and(|width| at_bit.checked_add(width).is_none()) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    name.to_string(),
                ));
            }
            if fixed_offset.is_some_and(|offset| offset != at_bit) {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    name.to_string(),
                ));
            }
        }
        if let Some(offset) = fixed_offset {
            fixed_offset = fixed_bits(child).and_then(|bits| offset.checked_add(bits));
        }
    }
    for (index, child) in children.iter().enumerate() {
        let CheckedNode::RepeatedScalar(repeated) = child else {
            continue;
        };
        let RepeatTermination::Marker {
            width_bits,
            value,
            parent: true,
        } = repeated.termination
        else {
            continue;
        };
        let valid_successor = matches!(
            children.get(index + 1),
            Some(CheckedNode::Primitive(next))
                if next.primitive == PrimitiveType::Unsigned
                    && next.width == width_bits
                    && next.at_bit.is_none()
                    && next.enum_id.is_none()
                    && next.constraint
                        == Some(ScalarConstraint::Unsigned {
                            min: value,
                            max: value,
                        })
        );
        if !valid_successor {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                repeated.name.clone(),
            ));
        }
    }
    let match_targets = if check_values.is_empty() {
        MatchTargets::new()
    } else {
        build_match_targets(artifact, budget, contract, contract_message, source, 8)
    };
    let mut repeated_fields = BTreeMap::new();
    for child in &children {
        if let CheckedNode::RepeatedScalar(repeated) = child {
            repeated_fields.insert(
                short_field_name(&repeated.name).to_string(),
                repeated.clone(),
            );
        }
    }
    let checks = lower_checks(
        artifact,
        budget,
        contract_message,
        &check_values,
        &scalar_fields,
        &repeated_fields,
        &presence_fields,
        &match_targets,
    )?;
    Ok(CheckedNode::Sequence {
        children,
        tail: SequenceTail::Exact,
        checks,
    })
}

fn entry_prefix_node(
    artifact: &str,
    budget: Budget,
    node: CheckedNode,
    message: MessageId,
    full_name: String,
    prefix_bits: u64,
) -> Result<CheckedNode, DescriptorError> {
    if prefix_bits == 0 || prefix_bits > 64 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("{full_name}.ENTRY.FRAME.PREFIX_BITS"),
        ));
    }
    let (region_bits, length_units) = match fixed_bits(&node) {
        Some(bits) if bits > 0 && bits % 8 == 0 => (Some(bits), Some(bits / 8)),
        Some(_) => {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                format!("{full_name}.ENTRY.FRAME.PREFIX_BITS"),
            ));
        }
        None => (None, None),
    };
    Ok(CheckedNode::PrefixedMessageCall {
        message,
        full_name,
        field: crate::value::FieldId(0),
        scoped: false,
        prefix_bits,
        unit_bits: 8,
        included_bits: 0,
        region_bits,
        length_units,
        min_units: None,
        max_units: None,
        at_bit: None,
        body: Box::new(node),
    })
}

fn lower_root_node(
    artifact: &str,
    budget: Budget,
    contract: &SourceContract,
    tables: &BTreeMap<String, TableSpec>,
    normalized: &str,
) -> Result<(CheckedNode, MessageId, String), DescriptorError> {
    let contract_message = contract.message(normalized).ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnresolvedReference,
            format!("profile.ROOT[{normalized}]"),
        )
    })?;
    if contract.root_is_acyclic(normalized) != Some(true) {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            format!("recursive_root[{normalized}]"),
        ));
    }
    let source = find_message(contract, normalized).ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InternalInvariantViolation,
            normalized.to_string(),
        )
    })?;
    let native = source
        .options
        .decoded
        .iter()
        .any(|option| option.extension == "ca.protocol.nas.MESSAGE");
    let node = if native {
        crate::nas_library::lower_root(contract, normalized).map_err(|error| {
            plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                error.path,
            )
        })?
    } else {
        lower_sequence(
            artifact,
            budget,
            contract,
            contract_message,
            source,
            tables,
            None,
            None,
        )?
    };
    if let Some(bits) = fixed_bits(&node)
        && !bits.is_multiple_of(8)
    {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            "root".to_string(),
        ));
    }
    Ok((
        node,
        contract_message.id,
        contract_message.full_name.clone(),
    ))
}

fn dynamic_entry_dispatch(
    artifact: &str,
    budget: Budget,
    value: &DecodedValue,
    contract: &SourceContract,
    tables: &BTreeMap<String, TableSpec>,
) -> Result<Option<(EntryDispatchSpec, MessageId, String)>, DescriptorError> {
    let DecodedValue::Message { fields, .. } = value else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            "profile.DISPATCH".to_string(),
        ));
    };
    let mut table_name = None;
    let mut selectors = Vec::new();
    for field in fields {
        match field.name.as_str() {
            "TABLE" => match &field.value {
                DecodedValue::String(value) if table_name.is_none() => {
                    table_name = Some(value.clone());
                }
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        "profile.DISPATCH.TABLE".to_string(),
                    ));
                }
            },
            "KEY" => {
                let Some(selector) = parse_key_selector(&field.value) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        "profile.DISPATCH.KEY".to_string(),
                    ));
                };
                selectors.push(selector);
            }
            other => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.DISPATCH.{other}"),
                ));
            }
        }
    }
    if !selectors
        .iter()
        .any(|selector| matches!(selector, KeySelector::Peek { .. }))
    {
        return Ok(None);
    }
    let Some(table_name) = table_name.filter(|name| !name.is_empty()) else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.DISPATCH.TABLE".to_string(),
        ));
    };
    let Some(table) = tables.get(&table_name) else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnresolvedReference,
            format!("profile.DISPATCH.TABLE[{table_name}]"),
        ));
    };
    if selectors.len() != table.columns.len() || selectors.is_empty() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.DISPATCH.KEY".to_string(),
        ));
    }
    let mut table_selectors = Vec::with_capacity(selectors.len());
    for (selector, column) in selectors.iter().zip(&table.columns) {
        match selector {
            KeySelector::Peek { offset, width } => {
                if *width != *column {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        "profile.DISPATCH.KEY".to_string(),
                    ));
                }
                if offset.checked_add(*width).is_none() {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::ArithmeticOverflow,
                        "profile.DISPATCH.KEY".to_string(),
                    ));
                }
                table_selectors.push(TableSelector::Peek {
                    offset: *offset,
                    width: *width,
                });
            }
            KeySelector::Constant(value) => {
                if *column < 64 && *value >= (1u64 << *column) {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        "profile.DISPATCH.KEY".to_string(),
                    ));
                }
                table_selectors.push(TableSelector::Constant {
                    value: *value,
                    width: *column,
                });
            }
            KeySelector::Ref(_) => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    "profile.DISPATCH.KEY".to_string(),
                ));
            }
        }
    }
    for row in &table.rows {
        if row.member.is_some() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.DISPATCH.ENTRY".to_string(),
            ));
        }
        if row.priority.is_some()
            || row.skip
            || (row.frame_prefix_bits.is_some() && row.entry.is_none())
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.DISPATCH.TABLE".to_string(),
            ));
        }
        if row.entry.is_some() && (row.unsupported || row.denied) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.DISPATCH.ENTRY".to_string(),
            ));
        }
        if row.entry.is_none() && !row.unsupported && !row.denied {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.DISPATCH.ENTRY".to_string(),
            ));
        }
        if let Some(entry) = &row.entry
            && (!entry.starts_with('.')
                || contract.message(entry.trim_start_matches('.')).is_none())
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnresolvedReference,
                format!("profile.DISPATCH.ENTRY[{entry}]"),
            ));
        }
    }
    let ordinary: Vec<_> = table.rows.iter().filter(|row| !row.otherwise).collect();
    for index in 0..ordinary.len() {
        for other in &ordinary[index + 1..] {
            let first = ordinary[index];
            let first_mask = first.mask.unwrap_or(0);
            let other_mask = other.mask.unwrap_or(0);
            if ((first.case ^ other.case) & first_mask & other_mask) == 0 {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    "profile.DISPATCH.TABLE".to_string(),
                ));
            }
        }
    }
    let mut saw_entry = false;
    let mut seen_entries: BTreeMap<String, (Option<u64>, bool)> = BTreeMap::new();
    for row in &table.rows {
        let Some(entry) = &row.entry else {
            continue;
        };
        saw_entry = true;
        let signature = (row.frame_prefix_bits, row.receive_only);
        if let Some(previous) = seen_entries.insert(entry.clone(), signature)
            && previous != signature
        {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::ContradictoryOption,
                format!("profile.DISPATCH.ENTRY[{entry}]"),
            ));
        }
    }
    if !saw_entry {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.DISPATCH.ENTRY".to_string(),
        ));
    }
    let mut bodies: BTreeMap<String, CheckedNode> = BTreeMap::new();
    let mut entry_meta: BTreeMap<String, (MessageId, String)> = BTreeMap::new();
    for row in &table.rows {
        let Some(entry) = &row.entry else {
            continue;
        };
        if bodies.contains_key(entry) {
            continue;
        }
        let normalized = entry.trim_start_matches('.');
        let (body, message, full_name) =
            lower_root_node(artifact, budget, contract, tables, normalized)?;
        bodies.insert(entry.clone(), body);
        entry_meta.insert(entry.clone(), (message, full_name));
    }
    let mut rows = Vec::with_capacity(table.rows.len());
    for row in &table.rows {
        let (entry, full_name, body) = if let Some(name) = &row.entry {
            let (message, full_name) = entry_meta.get(name).cloned().ok_or_else(|| {
                plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InternalInvariantViolation,
                    format!("profile.DISPATCH.ENTRY[{name}]"),
                )
            })?;
            (
                Some(message),
                full_name,
                Some(Box::new(bodies.get(name).cloned().ok_or_else(|| {
                    plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InternalInvariantViolation,
                        format!("profile.DISPATCH.ENTRY[{name}]"),
                    )
                })?)),
            )
        } else {
            (None, String::new(), None)
        };
        if row.frame_prefix_bits.is_some() {
            if entry.is_none() || body.is_none() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    "profile.DISPATCH.ENTRY".to_string(),
                ));
            }
            if body
                .as_deref()
                .and_then(fixed_bits)
                .is_some_and(|bits| bits == 0 || bits % 8 != 0)
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    "profile.DISPATCH.ENTRY".to_string(),
                ));
            }
        }
        rows.push(EntryDispatchRow {
            case: row.case,
            mask: row.mask.unwrap_or(0),
            otherwise: row.otherwise,
            receive_only: row.receive_only,
            unsupported: row.unsupported,
            denied: row.denied,
            entry,
            full_name,
            frame_prefix_bits: row.frame_prefix_bits,
            body,
        });
    }
    let first = rows
        .iter()
        .find_map(|row| {
            row.entry
                .as_ref()
                .map(|message| (*message, row.full_name.clone()))
        })
        .ok_or_else(|| {
            plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.DISPATCH.ENTRY".to_string(),
            )
        })?;
    Ok(Some((
        EntryDispatchSpec {
            selectors: table_selectors,
            rows,
        },
        first.0,
        first.1,
    )))
}

fn static_dispatch_root(
    artifact: &str,
    budget: Budget,
    value: &DecodedValue,
    contract: &SourceContract,
    tables: &BTreeMap<String, TableSpec>,
) -> Result<(String, Option<u64>), DescriptorError> {
    let DecodedValue::Message { fields, .. } = value else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            "profile.DISPATCH".to_string(),
        ));
    };
    let mut table_name = None;
    let mut selectors = Vec::new();
    for field in fields {
        match field.name.as_str() {
            "TABLE" => match &field.value {
                DecodedValue::String(value) if table_name.is_none() => {
                    table_name = Some(value.clone());
                }
                _ => {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::InvalidSource,
                        "profile.DISPATCH.TABLE".to_string(),
                    ));
                }
            },
            "KEY" => {
                let Some(selector) = parse_key_selector(&field.value) else {
                    return Err(plan_error(
                        artifact,
                        budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        "profile.DISPATCH.KEY".to_string(),
                    ));
                };
                selectors.push(selector);
            }
            other => {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("profile.DISPATCH.{other}"),
                ));
            }
        }
    }
    let Some(table_name) = table_name.filter(|name| !name.is_empty()) else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.DISPATCH.TABLE".to_string(),
        ));
    };
    let Some(table) = tables.get(&table_name) else {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnresolvedReference,
            format!("profile.DISPATCH.TABLE[{table_name}]"),
        ));
    };
    if selectors.len() != table.columns.len() || selectors.is_empty() {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.DISPATCH.KEY".to_string(),
        ));
    }
    let mut key = 0u64;
    for (selector, column) in selectors.iter().zip(&table.columns) {
        let KeySelector::Constant(value) = selector else {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.DISPATCH.KEY".to_string(),
            ));
        };
        if *column < 64 && *value >= (1u64 << *column) {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::InvalidSource,
                "profile.DISPATCH.KEY".to_string(),
            ));
        }
        key = if *column == 64 {
            *value
        } else {
            (key << *column) | *value
        };
    }
    let mut saw_entry = false;
    for row in &table.rows {
        if let Some(entry) = &row.entry {
            if !entry.starts_with('.') || contract.message(entry.trim_start_matches('.')).is_none()
            {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnresolvedReference,
                    format!("profile.DISPATCH.ENTRY[{entry}]"),
                ));
            }
            saw_entry = true;
        }
        if row.member.is_some() {
            return Err(plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.DISPATCH.ENTRY".to_string(),
            ));
        }
    }
    if !saw_entry {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.DISPATCH.ENTRY".to_string(),
        ));
    }
    let matches = table
        .rows
        .iter()
        .filter(|row| !row.otherwise && (key & row.mask.unwrap_or(0)) == row.case)
        .collect::<Vec<_>>();
    if matches.len() > 1 {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::InvalidSource,
            "profile.DISPATCH.TABLE".to_string(),
        ));
    }
    let selected = matches
        .into_iter()
        .next()
        .or_else(|| table.rows.iter().find(|row| row.otherwise))
        .ok_or_else(|| {
            plan_error(
                artifact,
                budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.DISPATCH.ENTRY".to_string(),
            )
        })?;
    if selected.unsupported || selected.denied || selected.skip || selected.receive_only {
        return Err(plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.DISPATCH.ENTRY".to_string(),
        ));
    }
    let entry = selected.entry.clone().ok_or_else(|| {
        plan_error(
            artifact,
            budget,
            Phase::Lower,
            Code::UnsupportedRequiredConstruct,
            "profile.DISPATCH.ENTRY".to_string(),
        )
    })?;
    Ok((entry, selected.frame_prefix_bits))
}

impl ProfilePlan {
    pub fn build(
        mut contract: SourceContract,
        generation: u64,
        delegate_bindings: &DelegateBindings,
    ) -> Result<Self, DescriptorError> {
        let artifact = contract.artifact.clone();
        let mut profile = None;
        let mut count = 0usize;
        for file in &contract.descriptor.files {
            for option in codec_options(&file.options.decoded) {
                if option_suffix(&option.extension) == "PROFILE" {
                    count += 1;
                    profile = Some(option);
                }
            }
        }
        if count != 1 {
            return Err(plan_error(
                &artifact,
                contract.budget,
                Phase::Lower,
                if count == 0 {
                    Code::UnresolvableDeclaredDependency
                } else {
                    Code::InvalidSource
                },
                "profile".to_string(),
            ));
        }
        let profile = profile.ok_or_else(|| {
            plan_error(
                &artifact,
                contract.budget,
                Phase::Lower,
                Code::InternalInvariantViolation,
                "profile".to_string(),
            )
        })?;
        let fields = option_message_fields(profile).ok_or_else(|| {
            plan_error(
                &artifact,
                contract.budget,
                Phase::Lower,
                Code::InvalidSource,
                "profile".to_string(),
            )
        })?;
        let mut version = None;
        let mut root = None;
        let mut dispatch = None;
        let mut restricted = false;
        let mut tables = BTreeMap::new();
        for field in fields {
            match field.name.as_str() {
                "VERSION" => match &field.value {
                    DecodedValue::String(value) => version = Some(value.clone()),
                    _ => {
                        return Err(plan_error(
                            &artifact,
                            contract.budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            "profile.VERSION".to_string(),
                        ));
                    }
                },
                "ROOT" => match &field.value {
                    DecodedValue::String(value) => root = Some(value.clone()),
                    _ => {
                        return Err(plan_error(
                            &artifact,
                            contract.budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            "profile.ROOT".to_string(),
                        ));
                    }
                },
                "SET" => {
                    parse_profile_table(&artifact, contract.budget, &field.value, &mut tables)?
                }
                "DISPATCH" if dispatch.is_none() => dispatch = Some(&field.value),
                "RESTRICTED" => match field.value {
                    DecodedValue::Bool(value) => restricted = value,
                    _ => {
                        return Err(plan_error(
                            &artifact,
                            contract.budget,
                            Phase::Lower,
                            Code::InvalidSource,
                            "profile.RESTRICTED".to_string(),
                        ));
                    }
                },
                other => {
                    return Err(plan_error(
                        &artifact,
                        contract.budget,
                        Phase::Lower,
                        Code::UnsupportedRequiredConstruct,
                        format!("profile.{other}"),
                    ));
                }
            }
        }
        let version = version.ok_or_else(|| {
            plan_error(
                &artifact,
                contract.budget,
                Phase::Lower,
                Code::UnresolvableDeclaredDependency,
                "profile.VERSION".to_string(),
            )
        })?;
        if version != "RC1" {
            return Err(plan_error(
                &artifact,
                contract.budget,
                Phase::Lower,
                Code::UnsupportedRequiredConstruct,
                "profile.VERSION".to_string(),
            ));
        }
        let (node, root_message, root_full_name, root) = match (root, dispatch) {
            (Some(root), None) => {
                let normalized = root.strip_prefix('.').unwrap_or(&root);
                let (node, message, full_name) =
                    lower_root_node(&artifact, contract.budget, &contract, &tables, normalized)?;
                (node, message, full_name, root)
            }
            (None, Some(dispatch)) => {
                if let Some((spec, message, full_name)) = dynamic_entry_dispatch(
                    &artifact,
                    contract.budget,
                    dispatch,
                    &contract,
                    &tables,
                )? {
                    let root = format!(".{full_name}");
                    (CheckedNode::EntryDispatch(spec), message, full_name, root)
                } else {
                    let (root, frame_prefix_bits) = static_dispatch_root(
                        &artifact,
                        contract.budget,
                        dispatch,
                        &contract,
                        &tables,
                    )?;
                    let normalized = root.strip_prefix('.').unwrap_or(&root);
                    let (node, message, full_name) = lower_root_node(
                        &artifact,
                        contract.budget,
                        &contract,
                        &tables,
                        normalized,
                    )?;
                    let node = if let Some(prefix_bits) = frame_prefix_bits {
                        entry_prefix_node(
                            &artifact,
                            contract.budget,
                            node,
                            message,
                            full_name.clone(),
                            prefix_bits,
                        )?
                    } else {
                        node
                    };
                    (node, message, full_name, root)
                }
            }
            (None, None) => {
                return Err(plan_error(
                    &artifact,
                    contract.budget,
                    Phase::Lower,
                    Code::UnresolvableDeclaredDependency,
                    "profile.ROOT".to_string(),
                ));
            }
            (Some(_), Some(_)) => {
                return Err(plan_error(
                    &artifact,
                    contract.budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    "profile.ROOT".to_string(),
                ));
            }
        };
        let ir = CheckedIr {
            root: CheckedMessage {
                message: root_message,
                full_name: root_full_name,
                node,
            },
        };
        let (uses, edges) = count_ir(&ir.root.node);
        let mut budget = contract.budget;
        validate_delegate_nodes(&ir.root.node, delegate_bindings, &artifact, budget)?;
        let ir_steps = uses.checked_add(edges).ok_or_else(|| {
            plan_error(
                &artifact,
                budget,
                Phase::Lower,
                Code::ArithmeticOverflow,
                "ir".to_string(),
            )
        })?;
        let ir_bytes = uses
            .checked_mul(128)
            .and_then(|bytes| {
                edges
                    .checked_mul(32)
                    .and_then(|edge_bytes| bytes.checked_add(edge_bytes))
            })
            .ok_or_else(|| {
                plan_error(
                    &artifact,
                    budget,
                    Phase::Lower,
                    Code::ArithmeticOverflow,
                    "ir".to_string(),
                )
            })?;
        charge(
            &artifact,
            &mut budget,
            Phase::Lower,
            "ir",
            ir_steps,
            ir_bytes,
        )?;
        charge(
            &artifact,
            &mut budget,
            Phase::Build,
            "plan",
            ir_steps,
            ir_bytes,
        )?;
        charge(&artifact, &mut budget, Phase::Publish, "publish", 1, 0)?;
        let live = Demand::ZERO
            .add(
                Dimension::PeakLiveBytes,
                ir_bytes.checked_mul(2).ok_or_else(|| {
                    plan_error(
                        &artifact,
                        budget,
                        Phase::Publish,
                        Code::ArithmeticOverflow,
                        "publish".to_string(),
                    )
                })?,
            )
            .map_err(|_| {
                plan_error(
                    &artifact,
                    budget,
                    Phase::Publish,
                    Code::ArithmeticOverflow,
                    "publish".to_string(),
                )
            })?;
        budget.release_live(live).map_err(|failure| {
            budget_error(
                &artifact,
                budget,
                Phase::Publish,
                "publish".to_string(),
                failure,
            )
        })?;
        let mut nodes = Vec::new();
        let root_id = emit_plan(&ir.root.node, &mut nodes);
        let entry = MessageEntry {
            message: ir.root.message,
            full_name: ir.root.full_name,
            node: root_id,
        };
        contract.budget = budget;
        Ok(Self {
            generation,
            identity: PlanIdentity { version, root },
            restricted,
            contract,
            nodes,
            entry,
            root: root_id,
            delegates: delegate_bindings
                .iter()
                .map(|binding| (binding.name.clone(), binding.clone()))
                .collect(),
        })
    }
}

fn validate_delegate_nodes(
    node: &CheckedNode,
    bindings: &DelegateBindings,
    artifact: &str,
    budget: Budget,
) -> Result<(), DescriptorError> {
    match node {
        CheckedNode::EntryDispatch(spec) => {
            for row in &spec.rows {
                if let Some(body) = &row.body {
                    validate_delegate_nodes(body, bindings, artifact, budget)?;
                }
            }
            Ok(())
        }
        CheckedNode::Delegate {
            name,
            delegate,
            value_type,
            input_bits,
            ..
        } => {
            let Some(binding) = bindings.get(delegate) else {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnresolvedReference,
                    format!("{name}.DELEGATE"),
                ));
            };
            if binding.version.is_empty() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::InvalidSource,
                    format!("{name}.DELEGATE.VERSION"),
                ));
            }
            if binding.value_type != *value_type {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ContradictoryOption,
                    format!("{name}.DELEGATE.TYPE"),
                ));
            }
            if binding.input_bits != *input_bits {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::ContradictoryOption,
                    format!("{name}.DELEGATE.EXTENT"),
                ));
            }
            if binding.transaction == DelegateTransaction::Observable {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("{name}.DELEGATE.TRANSACTION"),
                ));
            }
            if binding.retention != DelegateRetention::Owned {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("{name}.DELEGATE.RETENTION"),
                ));
            }
            if !binding.limits.is_finite() {
                return Err(plan_error(
                    artifact,
                    budget,
                    Phase::Lower,
                    Code::UnsupportedRequiredConstruct,
                    format!("{name}.DELEGATE.LIMITS"),
                ));
            }
            Ok(())
        }
        CheckedNode::MessageCall { body, .. }
        | CheckedNode::LengthMessageCall { body, .. }
        | CheckedNode::PrefixedMessageCall { body, .. } => {
            validate_delegate_nodes(body, bindings, artifact, budget)
        }
        CheckedNode::Sequence { children, .. } => {
            for child in children {
                validate_delegate_nodes(child, bindings, artifact, budget)?;
            }
            Ok(())
        }
        CheckedNode::GuardedNode { child, .. } => {
            validate_delegate_nodes(child, bindings, artifact, budget)
        }
        CheckedNode::RepeatedMessage(spec) => {
            validate_delegate_nodes(&spec.body, bindings, artifact, budget)
        }
        CheckedNode::RepeatedPrefixedMessage(spec) => {
            validate_delegate_nodes(&spec.body, bindings, artifact, budget)
        }
        CheckedNode::TableChoice(spec) => {
            for row in &spec.rows {
                if let Some(
                    TableArmSpec::Message { body, .. }
                    | TableArmSpec::LengthMessage { body, .. }
                    | TableArmSpec::PrefixedMessage { body, .. },
                ) = &row.spec
                {
                    validate_delegate_nodes(body, bindings, artifact, budget)?;
                }
            }
            Ok(())
        }
        _ => Ok(()),
    }
}

fn count_ir(node: &CheckedNode) -> (u64, u64) {
    match node {
        CheckedNode::Primitive(_) => (1, 0),
        CheckedNode::AtomicGroup { members, .. } => (members.len() as u64, 0),
        CheckedNode::Octets(_) | CheckedNode::RestOctets(_) => (1, 0),
        CheckedNode::Bits(_) => (1, 0),
        CheckedNode::PrefixedOctets(_) => (1, 0),
        CheckedNode::LengthOctets(_) => (1, 0),
        CheckedNode::Delegate { .. } => (1, 0),
        CheckedNode::EntryDispatch(spec) => {
            let mut uses = 0u64;
            let mut edges = 0u64;
            for row in &spec.rows {
                if let Some(body) = &row.body {
                    let (body_uses, body_edges) = count_ir(body);
                    uses = uses.saturating_add(body_uses);
                    edges = edges.saturating_add(body_edges);
                }
            }
            (uses.saturating_add(1), edges.saturating_add(1))
        }
        CheckedNode::MessageCall { body, .. }
        | CheckedNode::LengthMessageCall { body, .. }
        | CheckedNode::PrefixedMessageCall { body, .. } => {
            let (uses, edges) = count_ir(body);
            (uses + 1, edges + 1)
        }
        CheckedNode::SpanAssert { .. } | CheckedNode::ScalarSpanAssert { .. } => (2, 0),
        CheckedNode::InlineChoice(spec) => (spec.arms.len() as u64, 0),
        CheckedNode::RepeatedScalar(_) | CheckedNode::PaddingBits(_) => (1, 0),
        CheckedNode::RepeatedMessage(spec) => {
            let (uses, edges) = count_ir(&spec.body);
            (uses + 1, edges + 1)
        }
        CheckedNode::RepeatedPrefixedMessage(spec) => {
            let (uses, edges) = count_ir(&spec.body);
            (uses + 1, edges + 1)
        }
        CheckedNode::TableChoice(spec) => (spec.rows.len() as u64, 0),
        CheckedNode::GuardedScalar { .. } => (2, 0),
        CheckedNode::GuardedNode { child, .. } => {
            let (uses, edges) = count_ir(child);
            (uses + 1, edges + 1)
        }
        CheckedNode::Sequence {
            children,
            tail: _,
            checks: _,
        } => {
            let mut uses = 0u64;
            let mut edges = children.len() as u64;
            for child in children {
                let (child_uses, child_edges) = count_ir(child);
                uses += child_uses;
                edges += child_edges;
            }
            (uses, edges)
        }
    }
}

fn emit_plan(node: &CheckedNode, nodes: &mut Vec<PlanNode>) -> NodeId {
    match node {
        CheckedNode::Primitive(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::Primitive(spec.clone()));
            id
        }
        CheckedNode::AtomicGroup { members, width } => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::AtomicGroup {
                members: members.clone(),
                width: *width,
            });
            id
        }
        CheckedNode::Octets(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::Octets(spec.clone()));
            id
        }
        CheckedNode::RestOctets(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::RestOctets(spec.clone()));
            id
        }
        CheckedNode::Bits(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::Bits(spec.clone()));
            id
        }
        CheckedNode::PrefixedOctets(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::PrefixedOctets(spec.clone()));
            id
        }
        CheckedNode::LengthOctets(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::LengthOctets(spec.clone()));
            id
        }
        CheckedNode::EntryDispatch(spec) => {
            let mut rows = Vec::with_capacity(spec.rows.len());
            for row in &spec.rows {
                let node = row.body.as_ref().map(|body| {
                    let child = emit_plan(body, nodes);
                    if let Some(prefix_bits) = row.frame_prefix_bits {
                        let (region_bits, length_units) = match fixed_bits(body) {
                            Some(bits) if bits > 0 => (Some(bits), Some(bits / 8)),
                            _ => (None, None),
                        };
                        let id = NodeId(nodes.len() as u32);
                        nodes.push(PlanNode::PrefixedMessageCall {
                            message: row.entry.unwrap_or(crate::value::MessageId(0)),
                            full_name: row.full_name.clone(),
                            field: crate::value::FieldId(0),
                            scoped: false,
                            prefix_bits,
                            unit_bits: 8,
                            included_bits: 0,
                            region_bits,
                            length_units,
                            min_units: None,
                            max_units: None,
                            body: child,
                        });
                        id
                    } else {
                        child
                    }
                });
                rows.push(PlanEntryDispatchRow {
                    case: row.case,
                    mask: row.mask,
                    otherwise: row.otherwise,
                    receive_only: row.receive_only,
                    unsupported: row.unsupported,
                    denied: row.denied,
                    frame_prefix_bits: row.frame_prefix_bits,
                    entry: row.entry,
                    full_name: row.full_name.clone(),
                    node,
                });
            }
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::EntryDispatch(PlanEntryDispatchSpec {
                selectors: spec.selectors.clone(),
                rows,
            }));
            id
        }
        CheckedNode::Delegate {
            field,
            name,
            delegate,
            value_type,
            input_bits,
            constraint,
            at_bit,
        } => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::Delegate {
                field: *field,
                name: name.clone(),
                delegate: delegate.clone(),
                value_type: *value_type,
                input_bits: *input_bits,
                constraint: constraint.clone(),
            });
            if let Some(at_bit) = *at_bit {
                let wrapped = NodeId(nodes.len() as u32);
                nodes.push(PlanNode::AtBit { at_bit, child: id });
                wrapped
            } else {
                id
            }
        }
        CheckedNode::MessageCall {
            message,
            full_name,
            field,
            scoped,
            region_bits,
            at_bit,
            body,
            ..
        } => {
            let body = emit_plan(body, nodes);
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::MessageCall {
                message: *message,
                full_name: full_name.clone(),
                field: *field,
                scoped: *scoped,
                region_bits: *region_bits,
                at_bit: *at_bit,
                body,
            });
            id
        }
        CheckedNode::LengthMessageCall {
            message,
            full_name,
            field,
            scoped,
            region_bits,
            length_field,
            length_width,
            unit_bits,
            included_bits,
            length_units,
            at_bit,
            body,
        } => {
            let body = emit_plan(body, nodes);
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::LengthMessageCall {
                message: *message,
                full_name: full_name.clone(),
                field: *field,
                scoped: *scoped,
                region_bits: *region_bits,
                length_field: *length_field,
                length_width: *length_width,
                unit_bits: *unit_bits,
                included_bits: *included_bits,
                length_units: *length_units,
                body,
            });
            if let Some(at_bit) = *at_bit {
                let wrapped = NodeId(nodes.len() as u32);
                nodes.push(PlanNode::AtBit { at_bit, child: id });
                wrapped
            } else {
                id
            }
        }
        CheckedNode::PrefixedMessageCall {
            message,
            full_name,
            field,
            scoped,
            prefix_bits,
            unit_bits,
            included_bits,
            region_bits,
            length_units,
            min_units,
            max_units,
            at_bit,
            body,
        } => {
            let body = emit_plan(body, nodes);
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::PrefixedMessageCall {
                message: *message,
                full_name: full_name.clone(),
                field: *field,
                scoped: *scoped,
                prefix_bits: *prefix_bits,
                unit_bits: *unit_bits,
                included_bits: *included_bits,
                region_bits: *region_bits,
                length_units: *length_units,
                min_units: *min_units,
                max_units: *max_units,
                body,
            });
            if let Some(at_bit) = *at_bit {
                let wrapped = NodeId(nodes.len() as u32);
                nodes.push(PlanNode::AtBit { at_bit, child: id });
                wrapped
            } else {
                id
            }
        }
        CheckedNode::SpanAssert { carrier, body } => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::SpanAssert {
                carrier: carrier.clone(),
                body: body.clone(),
            });
            id
        }
        CheckedNode::ScalarSpanAssert {
            carrier,
            body,
            prefix_bits,
            ignore_suffix,
        } => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::ScalarSpanAssert {
                carrier: carrier.clone(),
                body: body.clone(),
                prefix_bits: *prefix_bits,
                ignore_suffix: *ignore_suffix,
            });
            id
        }
        CheckedNode::InlineChoice(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::InlineChoice(spec.clone()));
            id
        }
        CheckedNode::RepeatedScalar(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::RepeatedScalar(spec.clone()));
            if let Some(at_bit) = spec.at_bit {
                let wrapped = NodeId(nodes.len() as u32);
                nodes.push(PlanNode::AtBit { at_bit, child: id });
                wrapped
            } else {
                id
            }
        }
        CheckedNode::PaddingBits(spec) => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::PaddingBits {
                bits: spec.bits,
                value: spec.value,
            });
            id
        }
        CheckedNode::RepeatedPrefixedMessage(spec) => {
            let body = emit_plan(&spec.body, nodes);
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::RepeatedPrefixedMessage {
                field: spec.field,
                message: spec.message,
                name: spec.name.clone(),
                length_field: spec.length_field,
                prefix_bits: spec.prefix_bits,
                extra_bits: spec.extra_bits,
                min_octets: spec.min_octets,
                max_octets: spec.max_octets,
                min_physical: spec.min_physical,
                max_physical: spec.max_physical,
                size: spec.size,
                body,
            });
            if let Some(at_bit) = spec.at_bit {
                let wrapped = NodeId(nodes.len() as u32);
                nodes.push(PlanNode::AtBit { at_bit, child: id });
                wrapped
            } else {
                id
            }
        }
        CheckedNode::RepeatedMessage(spec) => {
            let body = emit_plan(&spec.body, nodes);
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::RepeatedMessage {
                field: spec.field,
                message: spec.message,
                name: spec.name.clone(),
                termination: spec.termination,
                element_bits: spec.element_bits,
                min_physical: spec.min_physical,
                max_physical: spec.max_physical,
                size: spec.size,
                finish_below_bits: spec.finish_below_bits,
                count_map: spec.count_map.clone(),
                logical_field: spec.logical_field,
                body,
            });
            if let Some(at_bit) = spec.at_bit {
                let wrapped = NodeId(nodes.len() as u32);
                nodes.push(PlanNode::AtBit { at_bit, child: id });
                wrapped
            } else {
                id
            }
        }
        CheckedNode::TableChoice(spec) => {
            let mut spec = spec.clone();
            for row in &mut spec.rows {
                match &mut row.spec {
                    Some(TableArmSpec::Message {
                        body, plan_node, ..
                    })
                    | Some(TableArmSpec::LengthMessage {
                        body, plan_node, ..
                    })
                    | Some(TableArmSpec::PrefixedMessage {
                        body, plan_node, ..
                    }) => {
                        let child = emit_plan(body, nodes);
                        *plan_node = Some(child.0);
                    }
                    _ => {}
                }
            }
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::TableChoice(spec));
            id
        }
        CheckedNode::GuardedScalar { spec, guard } => {
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::GuardedScalar {
                spec: spec.clone(),
                guard: guard.clone(),
            });
            id
        }
        CheckedNode::GuardedNode {
            guard,
            child,
            field,
            body_fields,
            direct_field,
        } => {
            let child = emit_plan(child, nodes);
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::GuardedNode {
                guard: guard.clone(),
                child,
                field: *field,
                body_fields: body_fields.clone(),
                direct_field: *direct_field,
            });
            id
        }
        CheckedNode::Sequence {
            children,
            tail,
            checks,
        } => {
            let child_ids = children
                .iter()
                .map(|child| emit_plan(child, nodes))
                .collect();
            let id = NodeId(nodes.len() as u32);
            nodes.push(PlanNode::Sequence {
                children: child_ids,
                tail: *tail,
                checks: checks.clone(),
            });
            id
        }
    }
}
