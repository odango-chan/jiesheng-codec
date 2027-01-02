//! Checked, protocol-neutral IR for the first explainable plan slice.
//!
//! Only C1 primitives and C2 sequences are representable here. Unsupported
//! source constructs are rejected during lowering instead of being encoded as
//! placeholders.

use crate::delegate::DelegateValueType;
use crate::value::{FieldId, MessageId};
use crate::wire::{BitOrder, ByteOrder};

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum PrimitiveType {
    Unsigned,
    Signed,
    Boolean,
    Enum,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct EnumWireValue {
    pub number: i64,
    pub code: u64,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum ScalarConstraint {
    Unsigned { min: u64, max: u64 },
    Signed { min: i64, max: i64 },
    Boolean { value: bool },
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PrimitiveSpec {
    pub field: FieldId,
    pub name: String,
    pub width: u64,
    pub primitive: PrimitiveType,
    pub byte_order: ByteOrder,
    pub bit_order: BitOrder,
    /// Relative assert from the current message origin, if declared.
    pub at_bit: Option<u64>,
    pub constraint: Option<ScalarConstraint>,
    pub enum_id: Option<crate::value::EnumId>,
    pub enum_values: Vec<EnumWireValue>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct OctetStringSpec {
    pub field: FieldId,
    pub name: String,
    pub octets: u64,
    pub rest_reserve_bits: Option<u64>,
    pub at_bit: Option<u64>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RestOctetsSpec {
    pub field: FieldId,
    pub name: String,
    pub min_octets: u64,
    pub max_octets: u64,
    pub reserve_bits: u64,
    pub at_bit: Option<u64>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PaddingBitsSpec {
    pub bits: u64,
    pub value: u64,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RepeatedMessageSpec {
    pub field: FieldId,
    pub message: crate::value::MessageId,
    pub name: String,
    pub termination: RepeatTermination,
    pub element_bits: u64,
    pub min_physical: u64,
    pub max_physical: u64,
    pub size: Option<(u64, u64)>,
    pub finish_below_bits: Option<u64>,
    pub count_map: Vec<RepeatCountMapRow>,
    pub logical_field: Option<(FieldId, u64)>,
    pub body: Box<CheckedNode>,
    pub at_bit: Option<u64>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RepeatedPrefixedMessageSpec {
    pub field: FieldId,
    pub message: crate::value::MessageId,
    pub name: String,
    pub length_field: Option<FieldId>,
    pub prefix_bits: u64,
    pub extra_bits: u64,
    pub min_octets: u64,
    pub max_octets: u64,
    pub min_physical: u64,
    pub max_physical: u64,
    pub size: Option<(u64, u64)>,
    pub body: Box<CheckedNode>,
    pub at_bit: Option<u64>,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum RepeatTermination {
    CountPrefix {
        prefix_bits: u64,
    },
    FixedCount {
        count: u64,
    },
    FieldRef {
        field: FieldId,
        width: u64,
    },
    Marker {
        width_bits: u64,
        value: u64,
        parent: bool,
    },
    End,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RepeatCountMapRow {
    pub code: u64,
    pub physical: u64,
    pub logical: u64,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RepeatedScalarSpec {
    pub field: crate::value::FieldId,
    pub name: String,
    pub max_physical: u64,
    pub size: Option<(u64, u64)>,
    pub allow_empty: bool,
    pub finish_below_bits: Option<u64>,
    pub count_map: Vec<RepeatCountMapRow>,
    pub termination: RepeatTermination,
    pub element: PrimitiveSpec,
    pub at_bit: Option<u64>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct BitStringSpec {
    pub field: FieldId,
    pub name: String,
    pub length_bits: u64,
    pub octets: u64,
    pub at_bit: Option<u64>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct PrefixedOctetsSpec {
    pub field: FieldId,
    pub name: String,
    pub prefix_bits: u64,
    pub included_bits: u64,
    pub min_octets: u64,
    pub max_octets: u64,
    pub at_bit: Option<u64>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct LengthOctetsSpec {
    pub field: FieldId,
    pub name: String,
    pub length_field: FieldId,
    pub length_width: u64,
    pub unit_bits: u64,
    pub included_bits: u64,
    pub min_octets: u64,
    pub max_octets: u64,
    pub at_bit: Option<u64>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct RowBoundedOctetsSpec {
    pub field: FieldId,
    pub name: String,
    pub min_octets: u64,
    pub max_octets: u64,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ChoiceArm {
    pub case: u64,
    pub spec: PrimitiveSpec,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct InlineChoiceSpec {
    pub arms: Vec<ChoiceArm>,
    pub bit_width: u64,
    pub bit_offset: u64,
    pub arm_width: u64,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum TableArmSpec {
    Scalar(PrimitiveSpec),
    Octets(OctetStringSpec),
    Bits(BitStringSpec),
    PrefixedOctets(PrefixedOctetsSpec),
    LengthOctets(LengthOctetsSpec),
    RowBoundedOctets(RowBoundedOctetsSpec),
    Message {
        field: crate::value::FieldId,
        name: String,
        width: u64,
        body: Box<CheckedNode>,
        plan_node: Option<u32>,
    },
    LengthMessage {
        field: crate::value::FieldId,
        name: String,
        length_field: crate::value::FieldId,
        length_width: u64,
        unit_bits: u64,
        included_bits: u64,
        length_units: Option<u64>,
        width: Option<u64>,
        max_width: u64,
        body: Box<CheckedNode>,
        plan_node: Option<u32>,
    },
    PrefixedMessage {
        field: crate::value::FieldId,
        name: String,
        prefix_bits: u64,
        unit_bits: u64,
        included_bits: u64,
        min_units: u64,
        max_units: u64,
        body: Box<CheckedNode>,
        plan_node: Option<u32>,
    },
}

impl TableArmSpec {
    pub fn field(&self) -> crate::value::FieldId {
        match self {
            Self::Scalar(spec) => spec.field,
            Self::Octets(spec) => spec.field,
            Self::Bits(spec) => spec.field,
            Self::PrefixedOctets(spec) => spec.field,
            Self::LengthOctets(spec) => spec.field,
            Self::RowBoundedOctets(spec) => spec.field,
            Self::Message { field, .. }
            | Self::LengthMessage { field, .. }
            | Self::PrefixedMessage { field, .. } => *field,
        }
    }

    pub fn width(&self) -> u64 {
        match self {
            Self::Scalar(spec) => spec.width,
            Self::Octets(spec) => spec.octets * 8,
            Self::Bits(spec) => spec.octets * 8,
            Self::PrefixedOctets(spec) => spec.prefix_bits + spec.max_octets * 8,
            Self::LengthOctets(spec) => spec.max_octets * 8,
            Self::RowBoundedOctets(spec) => spec.max_octets.saturating_mul(8),
            Self::Message { width, .. } => *width,
            Self::LengthMessage { max_width, .. } => *max_width,
            Self::PrefixedMessage {
                prefix_bits,
                unit_bits,
                included_bits,
                max_units,
                ..
            } => prefix_bits
                .saturating_add(max_units.saturating_mul(*unit_bits))
                .saturating_sub(*included_bits),
        }
    }

    pub fn name(&self) -> &str {
        match self {
            Self::Scalar(spec) => spec.name.as_str(),
            Self::Octets(spec) => spec.name.as_str(),
            Self::Bits(spec) => spec.name.as_str(),
            Self::PrefixedOctets(spec) => spec.name.as_str(),
            Self::LengthOctets(spec) => spec.name.as_str(),
            Self::RowBoundedOctets(spec) => spec.name.as_str(),
            Self::Message { name, .. }
            | Self::LengthMessage { name, .. }
            | Self::PrefixedMessage { name, .. } => name.as_str(),
        }
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct TableChoiceArm {
    pub case: u64,
    pub row_id: String,
    pub spec: Option<TableArmSpec>,
    pub body_fields: Vec<crate::value::FieldId>,
    pub receive_only: bool,
    pub otherwise: bool,
    pub mask: u64,
    pub skip: bool,
    pub unsupported: bool,
    pub denied: bool,
    pub frame_prefix_bits: Option<u64>,
    pub limit: Option<u64>,
    pub first: bool,
    pub skip_on_range_path: Option<String>,
    pub skip_on_check_paths: Vec<String>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum TableSelector {
    Field(PrimitiveSpec),
    EnumField(PrimitiveSpec),
    BooleanField(PrimitiveSpec),
    SignedField(PrimitiveSpec),
    Peek { offset: u64, width: u64 },
    Constant { value: u64, width: u64 },
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct TableChoiceSpec {
    pub selectors: Vec<TableSelector>,
    pub selector_name: String,
    pub prefix_bits: Option<u64>,
    pub rows: Vec<TableChoiceArm>,
    pub arm_fields: Vec<crate::value::FieldId>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct EntryDispatchSpec {
    pub selectors: Vec<TableSelector>,
    pub rows: Vec<EntryDispatchRow>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct EntryDispatchRow {
    pub case: u64,
    pub mask: u64,
    pub otherwise: bool,
    pub receive_only: bool,
    pub unsupported: bool,
    pub denied: bool,
    pub entry: Option<crate::value::MessageId>,
    pub full_name: String,
    pub frame_prefix_bits: Option<u64>,
    pub body: Option<Box<CheckedNode>>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum GuardExpr {
    Comparison(CheckTest),
    Or(Vec<CheckTest>),
    And(Vec<CheckTest>),
    Not(CheckTest),
    General(Box<BoolExpr>),
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum BoolExpr {
    Comparison(Box<CheckTest>),
    Present(crate::value::FieldId),
    If {
        condition: Box<BoolExpr>,
        then_branch: Box<BoolExpr>,
        else_branch: Box<BoolExpr>,
    },
    Or(Vec<BoolExpr>),
    And(Vec<BoolExpr>),
    Not(Box<BoolExpr>),
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct GuardSpec {
    pub send: GuardExpr,
    pub receive: GuardExpr,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum SequenceTail {
    Exact,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum ArithmeticOp {
    Add,
    Sub,
    Mul,
    DivExact,
    Mask,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum MatchStep {
    Singular(crate::value::FieldId),
    Repeated(crate::value::FieldId),
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct MatchSpec {
    pub path: Vec<MatchStep>,
    pub test: Box<BoolExpr>,
    pub cap: u64,
    pub absent_empty: bool,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum CheckOperand {
    Field(PrimitiveSpec),
    BooleanField(PrimitiveSpec),
    Boolean(bool),
    SignedField(PrimitiveSpec),
    Signed(i64),
    EnumField(PrimitiveSpec),
    Unsigned(u64),
    Peek {
        offset: u64,
        width: u64,
    },
    RemainingBits,
    Match(Box<MatchSpec>),
    Arithmetic {
        op: ArithmeticOp,
        left: Box<CheckOperand>,
        right: Box<CheckOperand>,
    },
    SignedArithmetic {
        op: ArithmeticOp,
        left: Box<CheckOperand>,
        right: Box<CheckOperand>,
    },
    If {
        condition: Box<BoolExpr>,
        then_branch: Box<CheckOperand>,
        else_branch: Box<CheckOperand>,
    },
    SignedIf {
        condition: Box<BoolExpr>,
        then_branch: Box<CheckOperand>,
        else_branch: Box<CheckOperand>,
    },
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum ComparisonOp {
    Eq,
    Lt,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CheckTest {
    pub left: CheckOperand,
    pub right: CheckOperand,
    pub comparison: ComparisonOp,
    pub signed: bool,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum ExitCheckOp {
    Comparison(CheckTest),
    Or(Vec<CheckTest>),
    And(Vec<CheckTest>),
    Not(CheckTest),
    General(Box<BoolExpr>),
    AtMostOne(Vec<crate::value::FieldId>),
    FollowedBy {
        list: crate::value::FieldId,
        width: u64,
        a: u64,
        b: u64,
        physical: bool,
        enum_values: Vec<EnumWireValue>,
    },
    AdjacentPairs {
        list: crate::value::FieldId,
        width: u64,
        a: u64,
        b: u64,
        physical: bool,
        enum_values: Vec<EnumWireValue>,
    },
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ExitCheck {
    pub id: String,
    pub path: String,
    pub send: bool,
    pub receive: bool,
    pub op: ExitCheckOp,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum CheckedNode {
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
        message: MessageId,
        full_name: String,
        field: crate::value::FieldId,
        scoped: bool,
        region_bits: u64,
        rest_reserve_bits: Option<u64>,
        at_bit: Option<u64>,
        body: Box<CheckedNode>,
    },
    Delegate {
        field: crate::value::FieldId,
        name: String,
        delegate: String,
        value_type: DelegateValueType,
        input_bits: u64,
        constraint: Option<ScalarConstraint>,
        at_bit: Option<u64>,
    },
    LengthMessageCall {
        message: MessageId,
        full_name: String,
        field: crate::value::FieldId,
        scoped: bool,
        region_bits: Option<u64>,
        length_field: crate::value::FieldId,
        length_width: u64,
        unit_bits: u64,
        included_bits: u64,
        length_units: Option<u64>,
        at_bit: Option<u64>,
        body: Box<CheckedNode>,
    },
    PrefixedMessageCall {
        message: MessageId,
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
        at_bit: Option<u64>,
        body: Box<CheckedNode>,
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
    EntryDispatch(EntryDispatchSpec),
    GuardedScalar {
        spec: PrimitiveSpec,
        guard: GuardSpec,
    },
    RepeatedScalar(RepeatedScalarSpec),
    RepeatedMessage(RepeatedMessageSpec),
    RepeatedPrefixedMessage(RepeatedPrefixedMessageSpec),
    PaddingBits(PaddingBitsSpec),
    GuardedNode {
        guard: GuardSpec,
        child: Box<CheckedNode>,
        field: crate::value::FieldId,
        body_fields: Vec<crate::value::FieldId>,
        direct_field: bool,
    },
    Sequence {
        children: Vec<CheckedNode>,
        tail: SequenceTail,
        checks: Vec<ExitCheck>,
    },
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CheckedMessage {
    pub message: crate::value::MessageId,
    pub full_name: String,
    pub node: CheckedNode,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct CheckedIr {
    pub root: CheckedMessage,
}
