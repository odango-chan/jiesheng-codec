//! Data conventions in the internal core. No codec entry points.
#![forbid(unsafe_code)]

/// Absolute bit offset from the start of the physical buffer, starting at zero.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct BitOffset(pub u64);

/// Physical length in eight-bit octets.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct OctetCount(pub u64);

/// An unvalidated half-open interval [start, end). No access rights are implied.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct BitSpan {
    pub start: BitOffset,
    pub end: BitOffset,
}

/// Stable declaration use within a root, independent of the current cursor.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct UseSite<'a> {
    pub root: &'a str,
    pub path: &'a str,
}

/// A missing coordinate is distinct from the first bit.
pub type ErrorBit = Option<BitOffset>;

pub mod budget;
pub mod call;
pub mod contract;
pub mod delegate;
pub mod descriptor;
pub mod error;
pub mod execute;
pub mod ir;
pub mod nas_library;
pub mod plan;
pub mod value;
pub mod wire;
