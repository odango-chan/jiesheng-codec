//! Frozen internal value, presence, knowledge and fact model.
//!
//! The model is protocol-neutral. A value slot is addressed by stable field
//! and use identities plus the nested occurrence path. Checked assertions are
//! a separate type and map: they are never manufactured from an ordinary
//! value and an absent assertion is not an assertion of a default value.
//! Knowledge is a distinct algebra; `NotYetAvailable` never coerces to
//! absence or false, and contradictory evidence is retained explicitly.

use std::collections::BTreeMap;

macro_rules! id_type {
    ($(#[$meta:meta])* $name:ident) => {
        $(#[$meta])*
        #[derive(Clone, Copy, Debug, Eq, PartialEq, Hash, Ord, PartialOrd)]
        pub struct $name(pub u32);
    };
}

id_type!(
    /// Stable field identity, independent of a runtime occurrence index.
    FieldId
);
id_type!(
    /// Stable use position of one field occurrence in a plan.
    UseId
);
id_type!(
    /// Stable message identity.
    MessageId
);
id_type!(
    /// Stable enum identity.
    EnumId
);
id_type!(
    /// Stable true oneof identity.
    OneOfId
);
id_type!(
    /// Stable oneof branch identity.
    BranchId
);
id_type!(
    /// Stable fact identity within a namespace.
    FactId
);
id_type!(
    /// Stable rule identity.
    RuleId
);

/// One occurrence step: the field identity and, for a repeated field, its
/// physical index. The index is not a field identity.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash, Ord, PartialOrd)]
pub struct PathStep {
    pub field: FieldId,
    pub index: u64,
}

/// The nested occurrence path of an invocation. An empty path is the root
/// message. Two same-named nested instances differ by their steps.
#[derive(Clone, Debug, Default, Eq, PartialEq, Hash, Ord, PartialOrd)]
pub struct InstancePath {
    steps: Vec<PathStep>,
}

impl InstancePath {
    pub fn root() -> Self {
        Self::default()
    }

    pub fn from_steps(steps: Vec<PathStep>) -> Self {
        Self { steps }
    }

    pub fn push(&mut self, field: FieldId, index: u64) {
        self.steps.push(PathStep { field, index });
    }

    pub fn child(&self, field: FieldId, index: u64) -> Self {
        let mut next = self.clone();
        next.push(field, index);
        next
    }

    pub fn steps(&self) -> &[PathStep] {
        &self.steps
    }

    pub fn len(&self) -> usize {
        self.steps.len()
    }

    pub fn is_empty(&self) -> bool {
        self.steps.is_empty()
    }
}

/// Presence is independent from a value's default bit pattern.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Presence<T> {
    Absent,
    Present(T),
}

impl<T> Presence<T> {
    pub fn is_present(&self) -> bool {
        matches!(self, Self::Present(_))
    }

    pub fn is_absent(&self) -> bool {
        matches!(self, Self::Absent)
    }

    pub fn as_ref(&self) -> Presence<&T> {
        match self {
            Self::Absent => Presence::Absent,
            Self::Present(value) => Presence::Present(value),
        }
    }

    pub fn as_option(&self) -> Option<&T> {
        match self {
            Self::Absent => None,
            Self::Present(value) => Some(value),
        }
    }

    pub fn map<U>(self, f: impl FnOnce(T) -> U) -> Presence<U> {
        match self {
            Self::Absent => Presence::Absent,
            Self::Present(value) => Presence::Present(f(value)),
        }
    }
}

impl<T> Presence<T> {
    pub fn into_option(self) -> Option<T> {
        match self {
            Self::Absent => None,
            Self::Present(value) => Some(value),
        }
    }
}

/// Stable identity of a conflict witness. It is neither absence nor truth.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub struct Contradiction(pub u64);

/// Knowledge is separate from Presence and from a value's boolean contents.
#[derive(Clone, Debug, Eq, PartialEq, Hash)]
pub enum Knowledge<T> {
    Known(T),
    KnownAbsent,
    NotYetAvailable,
    Contradictory(Contradiction),
}

impl<T> Knowledge<T> {
    pub fn is_known(&self) -> bool {
        matches!(self, Self::Known(_))
    }

    pub fn known(&self) -> Option<&T> {
        match self {
            Self::Known(value) => Some(value),
            _ => None,
        }
    }

    pub fn is_known_absent(&self) -> bool {
        matches!(self, Self::KnownAbsent)
    }

    pub fn is_not_yet_available(&self) -> bool {
        matches!(self, Self::NotYetAvailable)
    }

    pub fn is_contradictory(&self) -> bool {
        matches!(self, Self::Contradictory(_))
    }
}

/// A stable field map. Keys are unique by construction; an inserted field
/// replaces the entry with the same field identity.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct FieldMap {
    fields: BTreeMap<FieldId, Presence<Value>>,
}

impl FieldMap {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn insert(&mut self, field: FieldId, presence: Presence<Value>) -> Option<Presence<Value>> {
        self.fields.insert(field, presence)
    }

    pub fn get(&self, field: FieldId) -> Option<&Presence<Value>> {
        self.fields.get(&field)
    }

    pub fn len(&self) -> usize {
        self.fields.len()
    }

    pub fn is_empty(&self) -> bool {
        self.fields.is_empty()
    }

    pub fn iter(&self) -> impl Iterator<Item = (&FieldId, &Presence<Value>)> {
        self.fields.iter()
    }
}

/// The closed internal value algebra. Constructors enforce width, range,
/// bit-length and unused-bit invariants for values created through them.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum Value {
    UInt {
        width: u32,
        value: u64,
    },
    SInt {
        width: u32,
        value: i64,
    },
    Bool(bool),
    Enum {
        enum_id: EnumId,
        number: i64,
    },
    Bytes(Vec<u8>),
    Bits {
        length: u64,
        bytes: Vec<u8>,
    },
    Message {
        message_id: MessageId,
        fields: FieldMap,
    },
    Repeated {
        field: FieldId,
        items: Vec<Value>,
    },
    OneOf {
        one_of: OneOfId,
        branch: BranchId,
        value: Box<Value>,
    },
}

impl Value {
    pub fn uint(width: u32, value: u64) -> Option<Self> {
        if width == 0 || width > 64 || (width < 64 && value >= (1u64 << width)) {
            return None;
        }
        Some(Self::UInt { width, value })
    }

    pub fn sint(width: u32, value: i64) -> Option<Self> {
        if width == 0 || width > 64 {
            return None;
        }
        if width == 64 {
            return Some(Self::SInt { width, value });
        }
        let bound = 1i128 << (width - 1);
        let value = i128::from(value);
        if value < -bound || value >= bound {
            return None;
        }
        Some(Self::SInt {
            width,
            value: value as i64,
        })
    }

    pub const fn boolean(value: bool) -> Self {
        Self::Bool(value)
    }

    pub const fn enum_number(enum_id: EnumId, number: i64) -> Self {
        Self::Enum { enum_id, number }
    }

    pub const fn bytes_value(bytes: Vec<u8>) -> Self {
        Self::Bytes(bytes)
    }

    pub fn bits(length: u64, bytes: Vec<u8>) -> Option<Self> {
        let expected = length / 8 + u64::from(!length.is_multiple_of(8));
        if u64::try_from(bytes.len()).ok()? != expected {
            return None;
        }
        if let Some(remainder) = u8::try_from(length % 8).ok().filter(|r| *r != 0) {
            let unused_mask = 0xFFu8 >> remainder;
            if bytes.last().is_some_and(|last| last & unused_mask != 0) {
                return None;
            }
        }
        Some(Self::Bits { length, bytes })
    }

    pub const fn message(message_id: MessageId, fields: FieldMap) -> Self {
        Self::Message { message_id, fields }
    }

    pub const fn repeated(field: FieldId, items: Vec<Value>) -> Self {
        Self::Repeated { field, items }
    }

    pub fn one_of(one_of: OneOfId, branch: BranchId, value: Value) -> Self {
        Self::OneOf {
            one_of,
            branch,
            value: Box::new(value),
        }
    }
}

/// A typed explicit assertion. Its type and map are deliberately separate
/// from `Value` and `Presence`; absence of a checked entry means no assertion.
#[derive(Clone, Debug, Eq, PartialEq)]
pub enum CheckedAssertion {
    UInt {
        width: u32,
        value: u64,
    },
    SInt {
        width: u32,
        value: i64,
    },
    Bool(bool),
    Enum {
        enum_id: EnumId,
        number: i64,
    },
    Bytes(Vec<u8>),
    Bits {
        length: u64,
        bytes: Vec<u8>,
    },
    Message {
        message_id: MessageId,
        fields: BTreeMap<FieldId, CheckedAssertion>,
    },
}

impl CheckedAssertion {
    pub fn uint(width: u32, value: u64) -> Option<Self> {
        if width == 0 || width > 64 || (width < 64 && value >= (1u64 << width)) {
            return None;
        }
        Some(Self::UInt { width, value })
    }

    pub fn sint(width: u32, value: i64) -> Option<Self> {
        if width == 0 || width > 64 {
            return None;
        }
        if width == 64 {
            return Some(Self::SInt { width, value });
        }
        let bound = 1i128 << (width - 1);
        let value = i128::from(value);
        if value < -bound || value >= bound {
            return None;
        }
        Some(Self::SInt {
            width,
            value: value as i64,
        })
    }

    pub const fn boolean(value: bool) -> Self {
        Self::Bool(value)
    }

    pub const fn enum_number(enum_id: EnumId, number: i64) -> Self {
        Self::Enum { enum_id, number }
    }

    pub const fn bytes_value(bytes: Vec<u8>) -> Self {
        Self::Bytes(bytes)
    }

    pub fn bits(length: u64, bytes: Vec<u8>) -> Option<Self> {
        let expected = length / 8 + u64::from(!length.is_multiple_of(8));
        if u64::try_from(bytes.len()).ok()? != expected {
            return None;
        }
        if let Some(remainder) = u8::try_from(length % 8).ok().filter(|r| *r != 0) {
            let unused_mask = 0xFFu8 >> remainder;
            if bytes.last().is_some_and(|last| last & unused_mask != 0) {
                return None;
            }
        }
        Some(Self::Bits { length, bytes })
    }

    pub const fn message(
        message_id: MessageId,
        fields: BTreeMap<FieldId, CheckedAssertion>,
    ) -> Self {
        Self::Message { message_id, fields }
    }
}

/// Stable source identity retained with a value slot.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub struct ValueOrigin {
    pub use_id: UseId,
    pub field: FieldId,
    pub rule: Option<RuleId>,
    pub physical_ordinal: Option<u64>,
    pub event_ordinal: Option<u64>,
}

impl ValueOrigin {
    pub const fn new(use_id: UseId, field: FieldId) -> Self {
        Self {
            use_id,
            field,
            rule: None,
            physical_ordinal: None,
            event_ordinal: None,
        }
    }
}

/// Key of a value slot: stable field identity, use position and nested
/// occurrence path. Separate calls own separate stores.
#[derive(Clone, Debug, Eq, PartialEq, Hash, Ord, PartialOrd)]
pub struct ValueSlotKey {
    pub field: FieldId,
    pub use_id: UseId,
    pub instance: InstancePath,
}

impl ValueSlotKey {
    pub fn new(field: FieldId, use_id: UseId, instance: InstancePath) -> Self {
        Self {
            field,
            use_id,
            instance,
        }
    }

    pub fn root(field: FieldId, use_id: UseId) -> Self {
        Self::new(field, use_id, InstancePath::root())
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ValueSlot {
    pub key: ValueSlotKey,
    pub presence: Presence<Value>,
    pub origin: ValueOrigin,
}

impl ValueSlot {
    pub const fn new(key: ValueSlotKey, presence: Presence<Value>, origin: ValueOrigin) -> Self {
        Self {
            key,
            presence,
            origin,
        }
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct SlotConflict {
    pub key: ValueSlotKey,
}

/// Insertion-ordered value slots with an undo mark for transaction rollback.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct ValueStore {
    slots: BTreeMap<ValueSlotKey, ValueSlot>,
    inserted: Vec<ValueSlotKey>,
}

impl ValueStore {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn insert(&mut self, slot: ValueSlot) -> Result<(), SlotConflict> {
        if self.slots.contains_key(&slot.key) {
            return Err(SlotConflict { key: slot.key });
        }
        let key = slot.key.clone();
        self.slots.insert(key.clone(), slot);
        self.inserted.push(key);
        Ok(())
    }

    pub fn get(&self, key: &ValueSlotKey) -> Option<&ValueSlot> {
        self.slots.get(key)
    }

    pub fn len(&self) -> usize {
        self.slots.len()
    }

    pub fn is_empty(&self) -> bool {
        self.slots.is_empty()
    }

    pub fn iter(&self) -> impl Iterator<Item = (&ValueSlotKey, &ValueSlot)> {
        self.slots.iter()
    }

    pub fn mark(&self) -> usize {
        self.inserted.len()
    }

    /// Remove slots inserted after `mark`. Returns false for a mark beyond
    /// the recorded insertion history.
    pub fn rollback(&mut self, mark: usize) -> bool {
        if mark > self.inserted.len() {
            return false;
        }
        for key in self.inserted.drain(mark..) {
            self.slots.remove(&key);
        }
        true
    }
}

/// Explicit checked assertions. A missing key means no assertion; an entry
/// with a zero value is an explicit assertion of zero.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct CheckedStore {
    entries: BTreeMap<ValueSlotKey, CheckedAssertion>,
    inserted: Vec<ValueSlotKey>,
}

impl CheckedStore {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn insert(
        &mut self,
        key: ValueSlotKey,
        assertion: CheckedAssertion,
    ) -> Result<(), SlotConflict> {
        if self.entries.contains_key(&key) {
            return Err(SlotConflict { key });
        }
        self.entries.insert(key.clone(), assertion);
        self.inserted.push(key);
        Ok(())
    }

    pub fn get(&self, key: &ValueSlotKey) -> Option<&CheckedAssertion> {
        self.entries.get(key)
    }

    pub fn len(&self) -> usize {
        self.entries.len()
    }

    pub fn is_empty(&self) -> bool {
        self.entries.is_empty()
    }

    pub fn mark(&self) -> usize {
        self.inserted.len()
    }

    pub fn rollback(&mut self, mark: usize) -> bool {
        if mark > self.inserted.len() {
            return false;
        }
        for key in self.inserted.drain(mark..) {
            self.entries.remove(&key);
        }
        true
    }
}

#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash, Ord, PartialOrd)]
pub enum FactNamespace {
    StaticLoad,
    ProtocolMessage,
    LexicalScope,
}

/// Fact identity: namespace, stable fact identity and nested instance path.
#[derive(Clone, Debug, Eq, PartialEq, Hash, Ord, PartialOrd)]
pub struct FactKey {
    pub namespace: FactNamespace,
    pub fact: FactId,
    pub instance: InstancePath,
}

impl FactKey {
    pub fn new(namespace: FactNamespace, fact: FactId, instance: InstancePath) -> Self {
        Self {
            namespace,
            fact,
            instance,
        }
    }

    pub fn root(namespace: FactNamespace, fact: FactId) -> Self {
        Self::new(namespace, fact, InstancePath::root())
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct FactConflict {
    pub key: FactKey,
    pub previous: Knowledge<Value>,
    pub incoming: Knowledge<Value>,
}

/// A typed finite fact map. Keys are unique. Lookup never chooses among
/// conflicting observations: the key is marked `Contradictory`.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct FactEnvironment {
    facts: BTreeMap<FactKey, Knowledge<Value>>,
    undo: Vec<(FactKey, Option<Knowledge<Value>>)>,
}

impl FactEnvironment {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn get(&self, key: &FactKey) -> Option<&Knowledge<Value>> {
        self.facts.get(key)
    }

    /// A key without an observation is not yet available. This is never
    /// reported as absence or as a boolean false.
    pub fn lookup(&self, key: &FactKey) -> Knowledge<Value> {
        self.facts
            .get(key)
            .cloned()
            .unwrap_or(Knowledge::NotYetAvailable)
    }

    pub fn len(&self) -> usize {
        self.facts.len()
    }

    pub fn is_empty(&self) -> bool {
        self.facts.is_empty()
    }

    pub fn iter(&self) -> impl Iterator<Item = (&FactKey, &Knowledge<Value>)> {
        self.facts.iter()
    }

    /// Record an observation. `NotYetAvailable` never overwrites existing
    /// knowledge. A later `Known`/`KnownAbsent` replaces a previous
    /// `NotYetAvailable`. Conflicting known observations become
    /// `Contradictory` and return the conflict.
    pub fn observe(
        &mut self,
        key: FactKey,
        incoming: Knowledge<Value>,
    ) -> Result<(), FactConflict> {
        let previous = self.facts.get(&key).cloned();
        let Some(previous) = previous else {
            self.replace(key, Some(incoming));
            return Ok(());
        };
        if previous == incoming || incoming == Knowledge::NotYetAvailable {
            return Ok(());
        }
        if previous == Knowledge::NotYetAvailable {
            self.replace(key, Some(incoming));
            return Ok(());
        }
        let conflict = FactConflict {
            key: key.clone(),
            previous: previous.clone(),
            incoming: incoming.clone(),
        };
        if previous.is_contradictory() {
            return Err(conflict);
        }
        let contradiction = Knowledge::Contradictory(Contradiction(u64::from(key.fact.0)));
        self.replace(key, Some(contradiction));
        Err(conflict)
    }

    pub fn mark(&self) -> usize {
        self.undo.len()
    }

    /// Restore the fact map to a previous mark. Returns false for a mark
    /// beyond the recorded history.
    pub fn rollback(&mut self, mark: usize) -> bool {
        if mark > self.undo.len() {
            return false;
        }
        while self.undo.len() > mark {
            if let Some((key, previous)) = self.undo.pop() {
                match previous {
                    Some(knowledge) => {
                        self.facts.insert(key, knowledge);
                    }
                    None => {
                        self.facts.remove(&key);
                    }
                }
            }
        }
        true
    }

    fn replace(&mut self, key: FactKey, value: Option<Knowledge<Value>>) {
        let previous = self.facts.get(&key).cloned();
        self.undo.push((key.clone(), previous));
        match value {
            Some(knowledge) => {
                self.facts.insert(key, knowledge);
            }
            None => {
                self.facts.remove(&key);
            }
        }
    }
}
