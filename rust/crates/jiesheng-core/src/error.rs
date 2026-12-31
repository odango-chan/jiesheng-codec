//! Typed internal diagnostics and the first-error slot.
//!
//! The frozen diagnostic is the private identity before any public
//! projection. It records the operation, direction, stage and phase together
//! with the stable source use, rule, indexed path, physical and event
//! ordinals, and the defined absolute bit position. A missing bit coordinate
//! (`None`) is distinct from bit zero (`Some(BitOffset(0))`).
//!
//! `FirstError` freezes the first selected diagnostic. Later failures never
//! replace it, even if they carry another coordinate, a different event
//! ordinal at the same coordinate, or a seemingly stronger code.

use crate::budget::Dimension;
use crate::{ErrorBit, UseSite};

#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Operation {
    Load,
    Decode,
    Encode,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Direction {
    Decode,
    Encode,
}

/// Error stage. A delegate failure stays inside its enclosing operation.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Stage {
    Load,
    Decode,
    Encode,
    Delegate,
}

/// Stable execution or Load phase of the failing event.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Phase {
    Entry,
    Index,
    Resolve,
    Lower,
    Build,
    Publish,
    Precharge,
    Execute,
    Return,
    Exit,
    Unwind,
}

/// Internal error class from `semantic-contracts.md` section 6.1 and the
/// stable projection in `rust-runtime.md` B-F4.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Code {
    InvalidSource,
    ContradictoryOption,
    UnsupportedRequiredConstruct,
    Unsupported,
    UnresolvedReference,
    AmbiguousReference,
    UnresolvableDeclaredDependency,
    InvalidStructuredValue,
    MissingRequiredField,
    UnknownWireDiscriminator,
    AmbiguousWireDispatch,
    ExcessOccurrence,
    InvalidRemainder,
    MandatoryInformationError,
    ConditionalInformationError,
    TruncatedInput,
    OutOfRegion,
    TrailingInput,
    InvalidLength,
    InvalidCount,
    ArithmeticOverflow,
    InvalidConditionState,
    ResourceExhausted,
    InternalInvariantViolation,
    DelegateContractViolation,
}

impl Code {
    pub const ALL: [Self; 25] = [
        Self::InvalidSource,
        Self::ContradictoryOption,
        Self::UnsupportedRequiredConstruct,
        Self::Unsupported,
        Self::UnresolvedReference,
        Self::AmbiguousReference,
        Self::UnresolvableDeclaredDependency,
        Self::InvalidStructuredValue,
        Self::MissingRequiredField,
        Self::UnknownWireDiscriminator,
        Self::AmbiguousWireDispatch,
        Self::ExcessOccurrence,
        Self::InvalidRemainder,
        Self::MandatoryInformationError,
        Self::ConditionalInformationError,
        Self::TruncatedInput,
        Self::OutOfRegion,
        Self::TrailingInput,
        Self::InvalidLength,
        Self::InvalidCount,
        Self::ArithmeticOverflow,
        Self::InvalidConditionState,
        Self::ResourceExhausted,
        Self::InternalInvariantViolation,
        Self::DelegateContractViolation,
    ];

    pub const fn name(self) -> &'static str {
        match self {
            Self::InvalidSource => "InvalidSource",
            Self::ContradictoryOption => "ContradictoryOption",
            Self::UnsupportedRequiredConstruct => "UnsupportedRequiredConstruct",
            Self::Unsupported => "Unsupported",
            Self::UnresolvedReference => "UnresolvedReference",
            Self::AmbiguousReference => "AmbiguousReference",
            Self::UnresolvableDeclaredDependency => "UnresolvableDeclaredDependency",
            Self::InvalidStructuredValue => "InvalidStructuredValue",
            Self::MissingRequiredField => "MissingRequiredField",
            Self::UnknownWireDiscriminator => "UnknownWireDiscriminator",
            Self::AmbiguousWireDispatch => "AmbiguousWireDispatch",
            Self::ExcessOccurrence => "ExcessOccurrence",
            Self::InvalidRemainder => "InvalidRemainder",
            Self::MandatoryInformationError => "MandatoryInformationError",
            Self::ConditionalInformationError => "ConditionalInformationError",
            Self::TruncatedInput => "TruncatedInput",
            Self::OutOfRegion => "OutOfRegion",
            Self::TrailingInput => "TrailingInput",
            Self::InvalidLength => "InvalidLength",
            Self::InvalidCount => "InvalidCount",
            Self::ArithmeticOverflow => "ArithmeticOverflow",
            Self::InvalidConditionState => "InvalidConditionState",
            Self::ResourceExhausted => "ResourceExhausted",
            Self::InternalInvariantViolation => "InternalInvariantViolation",
            Self::DelegateContractViolation => "DelegateContractViolation",
        }
    }
}

/// A complete frozen identity before public projection.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Diagnostic<'a> {
    pub operation: Operation,
    /// Absent for Load. Decode and Encode use distinct directions.
    pub direction: Option<Direction>,
    pub stage: Stage,
    pub phase: Phase,
    /// Stable owner, such as a root or instance identity. Empty when the
    /// stage has no owner.
    pub owner: &'a str,
    pub use_site: UseSite<'a>,
    /// Indexed path. Empty when no indexed path is defined.
    pub path: &'a str,
    /// Stable rule identity when the event originates from a rule.
    pub rule: Option<&'a str>,
    /// Zero-based physical ordinal within the parent use, when applicable.
    pub physical_ordinal: Option<u64>,
    /// Ordinal of the failing event, when one is assigned.
    pub event_ordinal: Option<u64>,
    /// Original decision row, when applicable.
    pub row: Option<u64>,
    /// Test ordinal within a predicate, when applicable.
    pub test_ordinal: Option<u64>,
    /// Absolute failing bit. `Some(0)` is not the same as `None`.
    pub bit: ErrorBit,
    pub code: Code,
    /// Set on a resource denial: the first deficient dimension.
    pub dimension: Option<Dimension>,
}

/// A first-error slot. Only the first frozen diagnostic is retained.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct FirstError<'a> {
    frozen: Option<Diagnostic<'a>>,
}

impl<'a> FirstError<'a> {
    pub const fn new() -> Self {
        Self { frozen: None }
    }

    pub fn frozen(&self) -> Option<&Diagnostic<'a>> {
        self.frozen.as_ref()
    }

    pub const fn is_frozen(&self) -> bool {
        self.frozen.is_some()
    }

    /// Retain `diagnostic` only if nothing is frozen yet. Returns `true` when
    /// this call established the first error. This path allocates nothing.
    pub fn freeze(&mut self, diagnostic: Diagnostic<'a>) -> bool {
        if self.frozen.is_some() {
            return false;
        }
        self.frozen = Some(diagnostic);
        true
    }
}

impl Operation {
    /// The direction of a decode or encode operation; Load has none.
    pub const fn direction(self) -> Option<Direction> {
        match self {
            Self::Load => None,
            Self::Decode => Some(Direction::Decode),
            Self::Encode => Some(Direction::Encode),
        }
    }
}
