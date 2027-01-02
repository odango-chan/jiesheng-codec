//! Internal C10 delegate bindings and host replies.
//!
//! A binding is Load-time admitted metadata for one `DELEGATE` name. The
//! execution host is supplied only at Decode/Encode time. B-F6 permits pure
//! computation or private staged data; observable transactions are rejected
//! during Load rather than negotiated at call time.

use crate::budget::{DIMENSION_COUNT, Dimension};
use crate::error::Code;
use crate::value::{EnumId, MessageId, Value};
use std::collections::BTreeMap;

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum DelegateValueType {
    Message(MessageId),
    Bytes {
        length: u64,
    },
    Scalar {
        primitive: crate::ir::PrimitiveType,
        width: u64,
    },
    Enum {
        enum_id: EnumId,
        width: u64,
    },
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum DelegateTransaction {
    Pure,
    PrivateStaging,
    Observable,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum DelegateRetention {
    Owned,
    Borrowed,
}

/// Maximum child demand for each of the eight frozen dimensions.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct DelegateLimits {
    values: [u64; DIMENSION_COUNT],
}

impl DelegateLimits {
    pub const fn new() -> Self {
        Self {
            values: [0; DIMENSION_COUNT],
        }
    }

    pub const fn with(mut self, dimension: Dimension, value: u64) -> Self {
        self.values[dimension.index()] = value;
        self
    }

    pub const fn get(&self, dimension: Dimension) -> u64 {
        self.values[dimension.index()]
    }

    pub const fn values(&self) -> &[u64; DIMENSION_COUNT] {
        &self.values
    }

    pub fn is_finite(&self) -> bool {
        self.values.iter().all(|value| *value < u64::MAX)
    }
}

impl Default for DelegateLimits {
    fn default() -> Self {
        Self::new()
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct DelegateBinding {
    pub name: String,
    pub version: String,
    pub value_type: DelegateValueType,
    pub input_bits: u64,
    pub error_map: BTreeMap<u32, Code>,
    pub transaction: DelegateTransaction,
    pub retention: DelegateRetention,
    pub limits: DelegateLimits,
}

#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct DelegateBindings {
    bindings: BTreeMap<String, DelegateBinding>,
}

impl DelegateBindings {
    pub fn insert(&mut self, binding: DelegateBinding) -> Option<DelegateBinding> {
        self.bindings.insert(binding.name.clone(), binding)
    }

    pub fn get(&self, name: &str) -> Option<&DelegateBinding> {
        self.bindings.get(name)
    }

    pub fn is_empty(&self) -> bool {
        self.bindings.is_empty()
    }

    pub fn len(&self) -> usize {
        self.bindings.len()
    }

    pub fn iter(&self) -> impl Iterator<Item = &DelegateBinding> {
        self.bindings.values()
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum DelegateUsage {
    Verified {
        steps: u64,
        allocated_bytes: u64,
        peak_bytes: u64,
    },
    Unverifiable,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum DelegateOutcome {
    Decoded { value: Value, consumed_octets: u64 },
    Encoded { bytes: Vec<u8> },
    Error { child_error: u32 },
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct DelegateReply {
    pub outcome: DelegateOutcome,
    pub usage: DelegateUsage,
}

pub enum DelegateRequest<'a> {
    Decode { input: &'a [u8] },
    Encode { value: &'a Value },
}

pub trait DelegateHost {
    fn invoke(&mut self, binding: &DelegateBinding, request: DelegateRequest<'_>) -> DelegateReply;
}
