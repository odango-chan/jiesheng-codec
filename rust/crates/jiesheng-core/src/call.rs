//! Per-invocation access, coverage and transaction state.
//!
//! A frozen diagnostic is deliberately kept inline. The first-denial and
//! unwind path must not allocate, so returning the complete diagnostic by
//! value is preferred over boxing it.
#![allow(clippy::result_large_err)]
//!
//! `CallState` binds the checked wire primitives and frame stack to one
//! budget, one first-error slot and private output staging. Every transfer
//! preflights containment, charges its exact transfer event and only then
//! reads or writes. Input and output coverage count physical octets once per
//! direction; paid work is charged for every access. Coverage survives
//! rollback while uncommitted output bytes, ownership masks and live
//! occupancy are restored. The cumulative budget and historical peaks never
//! roll back.

use crate::budget::{
    Budget, BudgetCheckpoint, BudgetFailure, Demand, Dimension, Holds, Limits, Live, Reservation,
};
use crate::delegate::{DelegateBinding, DelegateHost, DelegateReply, DelegateRequest};
use crate::error::{Code, Diagnostic, FirstError, Operation, Phase, Stage};
use crate::value::{CheckedStore, FactEnvironment, FieldId, ValueStore};
use crate::wire::{
    BitPos, Coord, Cursor, Fault, Frame, Octet, Region, Scalar, WireError, WriteMap,
};
use crate::{ErrorBit, UseSite};

const ROOT_SCRATCH_BYTES: u64 = 4_096;
const FRAME_BYTES: u64 = 128;

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum ExecutionMode {
    Normal,
    Measure,
    Emit,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum MeasuredTokenKind {
    Node,
    AtomicMember,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
struct MeasuredToken {
    kind: MeasuredTokenKind,
    id: u64,
    start: u64,
}

/// The immutable identity supplied for a scheduled event. The caller owns the
/// event ordinal and original decision identity.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct EventSite<'a> {
    pub owner: &'a str,
    pub use_site: UseSite<'a>,
    pub path: &'a str,
    pub rule: Option<&'a str>,
    pub physical_ordinal: Option<u64>,
    pub event_ordinal: Option<u64>,
    pub row: Option<u64>,
    pub test_ordinal: Option<u64>,
    pub phase: Phase,
}

impl<'a> EventSite<'a> {
    pub const fn new(owner: &'a str, use_site: UseSite<'a>, path: &'a str, phase: Phase) -> Self {
        Self {
            owner,
            use_site,
            path,
            rule: None,
            physical_ordinal: None,
            event_ordinal: None,
            row: None,
            test_ordinal: None,
            phase,
        }
    }
}

/// Setup of one root call. The root call event and its incoming message edge
/// are charged here, before any caller code runs.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct CallStart<'a> {
    pub operation: Operation,
    pub limits: Limits,
    pub output_staging_octets: usize,
    pub cursor: BitPos,
    pub entry: EventSite<'a>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
struct Coverage {
    bits: Vec<u8>,
    octets: u64,
}

impl Coverage {
    fn new(octets: u64) -> Option<Self> {
        let bytes = octets / 8 + u64::from(!octets.is_multiple_of(8));
        let bytes = usize::try_from(bytes).ok()?;
        let mut bits = Vec::new();
        bits.try_reserve_exact(bytes).ok()?;
        bits.resize(bytes, 0);
        Some(Self { bits, octets })
    }

    fn is_covered(&self, octet: u64) -> bool {
        if octet >= self.octets {
            return false;
        }
        let Ok(index) = usize::try_from(octet / 8) else {
            return false;
        };
        self.bits
            .get(index)
            .is_some_and(|byte| byte & (0x80 >> (octet % 8)) != 0)
    }

    fn count_new(&self, start: u64, end: u64) -> u64 {
        let (first, last) = octet_range(start, end);
        let mut count = 0;
        for octet in first..last {
            if !self.is_covered(octet) {
                count += 1;
            }
        }
        count
    }

    fn mark(&mut self, start: u64, end: u64) -> bool {
        let (first, last) = octet_range(start, end);
        if last > self.octets {
            return false;
        }
        for octet in first..last {
            let Ok(index) = usize::try_from(octet / 8) else {
                return false;
            };
            let Some(byte) = self.bits.get_mut(index) else {
                return false;
            };
            *byte |= 0x80 >> (octet % 8);
        }
        true
    }
}

fn octet_range(start: u64, end: u64) -> (u64, u64) {
    if end <= start {
        return (0, 0);
    }
    let first = start / 8;
    let last = (end - 1) / 8 + 1;
    (first, last)
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
struct UndoEntry {
    index: usize,
    image: u8,
    owner: u8,
}

struct OutputStaging {
    image: Vec<u8>,
    owner: Vec<u8>,
    coverage: Coverage,
    staging_bits: u64,
    extent: u64,
    undo: Vec<UndoEntry>,
}

impl OutputStaging {
    fn new(octets: usize) -> Option<Self> {
        let mut image = Vec::new();
        image.try_reserve_exact(octets).ok()?;
        image.resize(octets, 0);
        let mut owner = Vec::new();
        owner.try_reserve_exact(octets).ok()?;
        owner.resize(octets, 0);
        let octets = u64::try_from(octets).ok()?;
        Some(Self {
            image,
            owner,
            coverage: Coverage::new(octets)?,
            staging_bits: octets.checked_mul(8)?,
            extent: 0,
            undo: Vec::new(),
        })
    }
}

/// A reversible checkpoint. It restores the cursor, output extent, uncommitted
/// output bytes and ownership masks, and budget holds/live occupancy. It never
/// restores cumulative usage, attained peaks, first-touch coverage or a frozen
/// error.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Checkpoint<'root> {
    cursor: Cursor<'root>,
    output_extent: u64,
    undo_len: usize,
    value_mark: usize,
    checked_mark: usize,
    fact_mark: usize,
    retained_logical_bytes: u64,
    witnesses: u64,
    budget: BudgetCheckpoint,
}

/// One invocation's checked access and transaction state.
pub struct CallState<'root, 'ctx> {
    cursor: Cursor<'root>,
    operation: Operation,
    budget: Budget,
    delegate_host: Option<&'ctx mut dyn DelegateHost>,
    first: FirstError<'ctx>,
    input: &'ctx [Octet],
    input_coverage: Coverage,
    output: OutputStaging,
    entry: EventSite<'ctx>,
    entry_budget: BudgetCheckpoint,
    values: ValueStore,
    checked: CheckedStore,
    facts: FactEnvironment,
    committed: bool,
    row_policy_scopes: Vec<std::collections::BTreeMap<FieldId, u64>>,
    row_skip: bool,
    witnesses: u64,
    mode: ExecutionMode,
    retained_logical_bytes: u64,
    delegate_cache: Vec<DelegateReply>,
    delegate_replay: usize,
    measured_tokens: Vec<MeasuredToken>,
    measured_replay: usize,
    decisions: Vec<u64>,
    decision_replay: usize,
}

impl<'root, 'ctx> CallState<'root, 'ctx> {
    /// Allocate the call's coverage and private staging and charge the root
    /// call event followed by its incoming message edge. Any failure returns
    /// before a `CallState` exists.
    pub fn new(
        frame: &Frame<'root>,
        input: &'ctx [Octet],
        start: CallStart<'ctx>,
    ) -> Result<Self, Diagnostic<'ctx>> {
        let fail = |code, bit, dimension| {
            make_diagnostic(start.operation, &start.entry, code, bit, dimension)
        };
        let cursor = frame
            .cursor(start.cursor)
            .map_err(|error| wire_diagnostic(start.operation, &start.entry, error))?;
        let entry_budget = Budget::new(start.limits).checkpoint();
        let mut budget = Budget::new(start.limits);
        for demand in [
            root_call_demand().map_err(|_| fail(Code::InternalInvariantViolation, None, None))?,
            message_call_demand()
                .map_err(|_| fail(Code::InternalInvariantViolation, None, None))?,
        ] {
            let reservation = budget.precharge(demand).map_err(|failure| {
                budget_diagnostic(start.operation, &start.entry, failure, None)
            })?;
            if budget.settle(reservation, demand).is_err() {
                return Err(fail(Code::InternalInvariantViolation, None, None));
            }
        }
        let output = OutputStaging::new(start.output_staging_octets)
            .ok_or_else(|| fail(Code::InternalInvariantViolation, None, None))?;
        let input_octets = u64::try_from(input.len())
            .map_err(|_| fail(Code::InternalInvariantViolation, None, None))?;
        let input_coverage = Coverage::new(input_octets)
            .ok_or_else(|| fail(Code::InternalInvariantViolation, None, None))?;
        Ok(Self {
            cursor,
            operation: start.operation,
            budget,
            delegate_host: None,
            first: FirstError::new(),
            input,
            input_coverage,
            output,
            entry: start.entry,
            entry_budget,
            values: ValueStore::new(),
            checked: CheckedStore::new(),
            facts: FactEnvironment::new(),
            committed: false,
            row_policy_scopes: Vec::new(),
            row_skip: false,
            witnesses: 0,
            mode: ExecutionMode::Normal,
            retained_logical_bytes: 0,
            delegate_cache: Vec::new(),
            delegate_replay: 0,
            measured_tokens: Vec::new(),
            measured_replay: 0,
            decisions: Vec::new(),
            decision_replay: 0,
        })
    }

    pub fn set_execution_mode(&mut self, mode: ExecutionMode) {
        self.mode = mode;
    }

    pub const fn execution_mode(&self) -> ExecutionMode {
        self.mode
    }

    pub const fn is_measurement(&self) -> bool {
        matches!(self.mode, ExecutionMode::Measure)
    }

    pub const fn is_emission(&self) -> bool {
        matches!(self.mode, ExecutionMode::Emit)
    }

    pub const fn operation(&self) -> Operation {
        self.operation
    }

    pub const fn cursor(&self) -> Cursor<'root> {
        self.cursor
    }

    pub fn cursor_pos(&self) -> BitPos {
        self.cursor.pos()
    }

    pub fn restore_cursor(&mut self, cursor: Cursor<'root>) {
        self.cursor = cursor;
    }

    pub const fn budget(&self) -> Budget {
        self.budget
    }

    pub fn set_delegate_host(&mut self, host: &'ctx mut dyn DelegateHost) {
        self.delegate_host = Some(host);
    }

    pub fn push_row_policy_scope(&mut self) {
        self.row_policy_scopes
            .push(std::collections::BTreeMap::new());
    }

    pub fn pop_row_policy_scope(&mut self) {
        self.row_policy_scopes.pop();
    }

    pub fn row_policy_scope_active(&self) -> bool {
        !self.row_policy_scopes.is_empty()
    }

    pub fn row_occurrence_rank(&mut self, field: FieldId) -> Option<u64> {
        let scope = self.row_policy_scopes.last_mut()?;
        let count = scope.entry(field).or_insert(0);
        *count = count.saturating_add(1);
        Some(*count)
    }

    pub fn mark_row_skip(&mut self) {
        self.row_skip = true;
    }

    pub fn take_row_skip(&mut self) -> bool {
        std::mem::take(&mut self.row_skip)
    }

    pub fn delegate_precharge(&mut self, demand: Demand) -> Result<Reservation, BudgetFailure> {
        self.budget.precharge(demand)
    }

    pub fn delegate_settle(
        &mut self,
        reservation: Reservation,
        actual: Demand,
    ) -> Result<(), BudgetFailure> {
        self.budget.settle(reservation, actual)
    }

    pub fn delegate_release(&mut self, reservation: Reservation) -> Result<(), BudgetFailure> {
        self.budget.release(reservation)
    }

    pub fn delegate_release_live(&mut self, occupancy: Demand) -> Result<(), BudgetFailure> {
        self.budget.release_live(occupancy)
    }

    pub fn delegate_invoke(
        &mut self,
        binding: &DelegateBinding,
        request: DelegateRequest<'_>,
    ) -> Option<DelegateReply> {
        if self.is_emission() {
            let reply = self.delegate_cache.get(self.delegate_replay).cloned();
            if reply.is_some() {
                self.delegate_replay += 1;
            }
            return reply;
        }
        let reply = self
            .delegate_host
            .as_mut()
            .map(|host| (**host).invoke(binding, request))?;
        if self.is_measurement() {
            self.delegate_cache.push(reply.clone());
        }
        Some(reply)
    }

    pub fn frozen_error(&self) -> Option<&Diagnostic<'ctx>> {
        self.first.frozen()
    }

    pub fn recover_first_error(&mut self, code: Code, path: &str) {
        if let Some(error) = self.first.frozen()
            && error.code == code
            && error.path == path
        {
            self.first = FirstError::new();
        }
    }

    pub fn input_covered(&self, octet: u64) -> bool {
        self.input_coverage.is_covered(octet)
    }

    pub fn output_covered(&self, octet: u64) -> bool {
        self.output.coverage.is_covered(octet)
    }

    pub fn staged_output(&self) -> &[Octet] {
        &self.output.image
    }

    pub fn ownership_masks(&self) -> &[Octet] {
        &self.output.owner
    }

    pub const fn output_extent_bits(&self) -> u64 {
        self.output.extent
    }

    /// Allocated capacity of the private output image. The sibling mask and
    /// coverage buffers share the same preallocated length.
    pub fn staged_capacity(&self) -> usize {
        self.output.image.capacity()
    }

    /// Number of retained undo records for committed but still reversible
    /// writes.
    pub fn undo_len(&self) -> usize {
        self.output.undo.len()
    }

    pub fn undo_capacity(&self) -> usize {
        self.output.undo.capacity()
    }

    pub const fn is_committed(&self) -> bool {
        self.committed
    }

    /// Visible only after an explicit successful root commit. A failed call
    /// publishes nothing.
    pub fn published_output(&self) -> Option<&[Octet]> {
        if !self.committed {
            return None;
        }
        let bytes = self.output.extent / 8 + u64::from(!self.output.extent.is_multiple_of(8));
        let bytes = usize::try_from(bytes).ok()?;
        self.output.image.get(..bytes)
    }

    pub fn checkpoint(&self) -> Checkpoint<'root> {
        Checkpoint {
            cursor: self.cursor,
            output_extent: self.output.extent,
            undo_len: self.output.undo.len(),
            value_mark: self.values.mark(),
            checked_mark: self.checked.mark(),
            fact_mark: self.facts.mark(),
            retained_logical_bytes: self.retained_logical_bytes,
            witnesses: self.witnesses,
            budget: self.budget.checkpoint(),
        }
    }

    pub fn values(&self) -> &ValueStore {
        &self.values
    }

    pub fn values_mut(&mut self) -> &mut ValueStore {
        &mut self.values
    }

    pub fn checked(&self) -> &CheckedStore {
        &self.checked
    }

    pub fn checked_mut(&mut self) -> &mut CheckedStore {
        &mut self.checked
    }

    pub fn facts(&self) -> &FactEnvironment {
        &self.facts
    }

    pub fn facts_mut(&mut self) -> &mut FactEnvironment {
        &mut self.facts
    }

    /// Explicitly undo to a checkpoint. Paid work, coverage and historical
    /// peaks remain. A frozen first error remains the first error.
    pub fn rollback(&mut self, checkpoint: Checkpoint<'root>) -> Result<(), Diagnostic<'ctx>> {
        if checkpoint.undo_len > self.output.undo.len()
            || checkpoint.output_extent > self.output.staging_bits
        {
            let entry = self.entry;
            return Err(self.record(&entry, Code::InternalInvariantViolation, None, None));
        }
        self.restore(checkpoint);
        Ok(())
    }

    /// Explicit root commit. Only a commit without a frozen error releases the
    /// root occupancy, clears undo records and makes the private output
    /// visible. A failed call publishes nothing.
    pub fn commit(&mut self) -> Result<(), Diagnostic<'ctx>> {
        if let Some(error) = self.first.frozen() {
            return Err(*error);
        }
        if self.committed {
            return Ok(());
        }
        let entry = self.entry;
        let Some(base) = root_live_expectation() else {
            return Err(self.record(&entry, Code::InternalInvariantViolation, None, None));
        };
        let mut expected_values = *base.values();
        let retained = expected_values[Dimension::PeakLiveBytes.index()]
            .checked_add(self.retained_logical_bytes);
        let Some(retained) = retained else {
            return Err(self.record(&entry, Code::InternalInvariantViolation, None, None));
        };
        expected_values[Dimension::PeakLiveBytes.index()] = retained;
        let expected = Live::new(expected_values);
        if expected != self.budget.live() || self.budget.holds() != Holds::ZERO {
            return Err(self.record(&entry, Code::InternalInvariantViolation, None, None));
        }
        self.budget.restore(self.entry_budget);
        self.output.undo.clear();
        self.committed = true;
        Ok(())
    }

    /// Read a scalar at the current cursor and advance it.
    pub fn read_scalar(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        scalar: Scalar,
    ) -> Result<u64, Diagnostic<'ctx>> {
        self.begin(&site)?;
        let cursor = self.cursor;
        self.read_transfer(frame, &site, cursor, scalar, true)
    }

    /// Read a bit field of width 1..=64 at the current cursor.
    pub fn read_bits(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        width: u64,
    ) -> Result<u64, Diagnostic<'ctx>> {
        self.read_scalar(frame, site, Scalar::unsigned(width))
    }

    /// Peek at a non-negative offset from the current cursor without moving it.
    /// The coordinate is relative to the current message frame.
    pub fn peek_relative(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        offset: u64,
        width: u64,
    ) -> Result<u64, Diagnostic<'ctx>> {
        let relative = match frame.relative_position(self.cursor.pos()) {
            Ok(relative) => relative,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        };
        let coord = match relative.checked_add(offset) {
            Some(coord) => coord,
            None => {
                return Err(self.record(
                    &site,
                    Code::ArithmeticOverflow,
                    Some(self.cursor.pos()),
                    None,
                ));
            }
        };
        self.peek_scalar(frame, site, frame.relative(coord), Scalar::unsigned(width))
    }

    /// Peek at an explicit coordinate without moving the cursor. Work and
    /// first-touch coverage are charged exactly as for a read.
    pub fn peek_scalar(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        coord: Coord<'root>,
        scalar: Scalar,
    ) -> Result<u64, Diagnostic<'ctx>> {
        self.begin(&site)?;
        let start = match frame.to_abs(coord, 0) {
            Ok(start) => start,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        };
        let cursor = match frame.cursor(start) {
            Ok(cursor) => cursor,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        };
        self.read_transfer(frame, &site, cursor, scalar, false)
    }

    /// Advance over a span without reading a value. Width zero is a no-op
    /// that still validates the cursor.
    pub fn skip_bits(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        width: u64,
    ) -> Result<(), Diagnostic<'ctx>> {
        self.begin(&site)?;
        if width == 0 {
            if let Err(error) = frame.check_cursor(self.cursor) {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
            return Ok(());
        }
        let (start, next) = match frame.preflight_bits(self.input, self.cursor, width) {
            Ok(span) => span,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        };
        let new_octets = self.input_coverage.count_new(start.0, next.pos().0);
        let demand = match transfer_demand(width, new_octets, Dimension::InputOctetsConsumed) {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(start), None));
            }
        };
        self.charge(&site, demand, Some(start))?;
        if !self.input_coverage.mark(start.0, next.pos().0) {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }
        self.cursor = next;
        Ok(())
    }

    /// Charge a plan event that is not a wire transfer, such as a C2 node
    /// entry, child transition or exit comparison.
    pub fn charge_steps(
        &mut self,
        site: EventSite<'ctx>,
        steps: u64,
    ) -> Result<(), Diagnostic<'ctx>> {
        if self.is_emission() {
            return Ok(());
        }
        self.begin(&site)?;
        let demand = match Demand::ZERO.add(Dimension::EvaluationSteps, steps) {
            Ok(demand) => demand,
            Err(_) => {
                let bit = self.cursor.pos();
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        let bit = self.cursor.pos();
        self.charge(&site, demand, Some(bit))
    }

    /// Acquire one required MATCH threshold witness atomically: one evaluation
    /// step and 32 logical bytes that remain live until the owner check
    /// decides. A denied acquisition stores no witness.
    pub fn acquire_match_witness(&mut self, site: EventSite<'ctx>) -> Result<(), Diagnostic<'ctx>> {
        self.begin(&site)?;
        let bit = self.cursor.pos();
        let demand = match Demand::ZERO
            .add(Dimension::EvaluationSteps, 1)
            .and_then(|demand| demand.add(Dimension::CumulativeAllocatedBytes, 32))
            .and_then(|demand| demand.add(Dimension::PeakLiveBytes, 32))
        {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        let reservation = match self.budget.precharge(demand) {
            Ok(reservation) => reservation,
            Err(failure) => {
                let (code, dimension) = budget_failure(failure);
                return Err(self.record(&site, code, Some(bit), dimension));
            }
        };
        if self.budget.settle(reservation, demand).is_err() {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(bit), None));
        }
        self.witnesses = self.witnesses.saturating_add(1);
        Ok(())
    }

    /// Transfer or release all currently held threshold witnesses once the
    /// owner check succeeds. On a failed check the caller leaves them live for
    /// the diagnostic snapshot.
    pub fn release_match_witnesses(
        &mut self,
        site: EventSite<'ctx>,
    ) -> Result<(), Diagnostic<'ctx>> {
        if self.witnesses == 0 {
            return Ok(());
        }
        let bytes = match self.witnesses.checked_mul(32) {
            Some(bytes) => bytes,
            None => {
                return Err(self.record(
                    &site,
                    Code::ArithmeticOverflow,
                    Some(self.cursor.pos()),
                    None,
                ));
            }
        };
        let occupancy = match Demand::ZERO.add(Dimension::PeakLiveBytes, bytes) {
            Ok(occupancy) => occupancy,
            Err(_) => {
                return Err(self.record(
                    &site,
                    Code::ArithmeticOverflow,
                    Some(self.cursor.pos()),
                    None,
                ));
            }
        };
        if self.budget.release_live(occupancy).is_err() {
            return Err(self.record(
                &site,
                Code::InternalInvariantViolation,
                Some(self.cursor.pos()),
                None,
            ));
        }
        self.witnesses = 0;
        Ok(())
    }

    /// Retain the 64-byte private measurement record for one successful node
    /// occurrence. It stays live until root exit and is charged once.
    pub fn acquire_measured_token(
        &mut self,
        site: EventSite<'ctx>,
    ) -> Result<(), Diagnostic<'ctx>> {
        self.begin(&site)?;
        let bit = self.cursor.pos();
        let demand = match Demand::ZERO
            .add(Dimension::CumulativeAllocatedBytes, 64)
            .and_then(|demand| demand.add(Dimension::PeakLiveBytes, 64))
        {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        let reservation = match self.budget.precharge(demand) {
            Ok(reservation) => reservation,
            Err(failure) => {
                let (code, dimension) = budget_failure(failure);
                return Err(self.record(&site, code, Some(bit), dimension));
            }
        };
        if self.budget.settle(reservation, demand).is_err() {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(bit), None));
        }
        self.retained_logical_bytes = self.retained_logical_bytes.saturating_add(64);
        Ok(())
    }

    /// First read of one retained measured occurrence during the single
    /// emission traversal. Exactly one evaluation step is charged.
    pub fn charge_emission_token(
        &mut self,
        site: EventSite<'ctx>,
        bit: crate::BitOffset,
    ) -> Result<(), Diagnostic<'ctx>> {
        self.begin(&site)?;
        let demand = match Demand::ZERO.add(Dimension::EvaluationSteps, 1) {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        self.charge(&site, demand, Some(bit))
    }

    /// Reserve the exact output image and ownership mask after measurement,
    /// before any emission. The storage demand is atomic and no byte becomes
    /// covered until an emission transfer writes it.
    pub fn reserve_output(
        &mut self,
        octets: usize,
        site: EventSite<'ctx>,
    ) -> Result<(), Diagnostic<'ctx>> {
        self.begin(&site)?;
        let bit = self.cursor.pos();
        let bytes = match u64::try_from(octets)
            .ok()
            .and_then(|octets| octets.checked_mul(2))
        {
            Some(bytes) => bytes,
            None => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        let demand = match Demand::ZERO
            .add(Dimension::CumulativeAllocatedBytes, bytes)
            .and_then(|demand| demand.add(Dimension::PeakLiveBytes, bytes))
        {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        let reservation = match self.budget.precharge(demand) {
            Ok(reservation) => reservation,
            Err(failure) => {
                let (code, dimension) = budget_failure(failure);
                return Err(self.record(&site, code, Some(bit), dimension));
            }
        };
        let Some(output) = OutputStaging::new(octets) else {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(bit), None));
        };
        if self.budget.settle(reservation, demand).is_err() {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(bit), None));
        }
        self.output = output;
        self.retained_logical_bytes = self.retained_logical_bytes.saturating_add(bytes);
        Ok(())
    }

    /// Reserve the traversal-order slot for one measured occurrence before its
    /// descendants are measured. The start is filled once the occurrence
    /// succeeds; failed measurements never reach emission.
    pub fn begin_measured_token(&mut self, kind: MeasuredTokenKind, id: u64) -> usize {
        let index = self.measured_tokens.len();
        self.measured_tokens
            .push(MeasuredToken { kind, id, start: 0 });
        index
    }

    pub fn complete_measured_token(&mut self, index: usize, start: u64) {
        if let Some(token) = self.measured_tokens.get_mut(index) {
            token.start = start;
        }
    }

    /// Retain one variable measured payload at its actual byte length. The
    /// payload is charged once in both cumulative allocation and live peak,
    /// then held until root exit like the measured occurrence tokens.
    pub fn retain_payload_bytes(
        &mut self,
        bytes: u64,
        site: EventSite<'ctx>,
    ) -> Result<(), Diagnostic<'ctx>> {
        if bytes == 0 {
            return Ok(());
        }
        self.begin(&site)?;
        let bit = self.cursor.pos();
        let demand = match Demand::ZERO
            .add(Dimension::CumulativeAllocatedBytes, bytes)
            .and_then(|demand| demand.add(Dimension::PeakLiveBytes, bytes))
        {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        let reservation = match self.budget.precharge(demand) {
            Ok(reservation) => reservation,
            Err(failure) => {
                let (code, dimension) = budget_failure(failure);
                return Err(self.record(&site, code, Some(bit), dimension));
            }
        };
        if self.budget.settle(reservation, demand).is_err() {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(bit), None));
        }
        self.retained_logical_bytes = self.retained_logical_bytes.saturating_add(bytes);
        Ok(())
    }

    /// Consume the next measured occurrence in traversal order and return its
    /// absolute measured start. A missing or mismatched record is an internal
    /// invariant failure, never a fresh position estimate.
    pub fn replay_measured_token(&mut self, kind: MeasuredTokenKind, id: u64) -> Option<u64> {
        let token = self.measured_tokens.get(self.measured_replay)?;
        if token.kind != kind || token.id != id {
            return None;
        }
        self.measured_replay += 1;
        Some(token.start)
    }

    /// Record one Boolean guard outcome or selected table-row index during
    /// measurement so emission reuses the decision without re-selecting.
    pub fn record_decision(&mut self, value: u64) {
        self.decisions.push(value);
    }

    pub fn replay_decision(&mut self) -> Option<u64> {
        let value = *self.decisions.get(self.decision_replay)?;
        self.decision_replay += 1;
        Some(value)
    }

    /// A successful emission must consume every measured occurrence record,
    /// decision and cached delegate reply exactly once.
    pub fn emission_replay_complete(&self) -> bool {
        self.measured_replay == self.measured_tokens.len()
            && self.decision_replay == self.decisions.len()
            && self.delegate_replay == self.delegate_cache.len()
    }

    /// Require the current cursor to be exactly at the active frame end. The
    /// exit comparison is one charged plan step.
    pub fn exact(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
    ) -> Result<(), Diagnostic<'ctx>> {
        if self.is_emission() {
            return Ok(());
        }
        self.begin(&site)?;
        let bit = self.cursor.pos();
        let demand = match Demand::ZERO.add(Dimension::EvaluationSteps, 1) {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        self.charge(&site, demand, Some(bit))?;
        if let Err(error) = frame.exact(self.cursor) {
            let (code, bit) = wire_failure(error);
            return Err(self.record(&site, code, bit, None));
        }
        Ok(())
    }

    /// Charge one repeat instance: one evaluation step and one repeat instance
    /// in a single atomic demand.
    pub fn charge_repeat_step(&mut self, site: EventSite<'ctx>) -> Result<(), Diagnostic<'ctx>> {
        if self.is_emission() {
            return Ok(());
        }
        self.begin(&site)?;
        let bit = self.cursor.pos();
        let demand = match Demand::ZERO
            .add(Dimension::EvaluationSteps, 1)
            .and_then(|demand| demand.add(Dimension::RepeatInstances, 1))
        {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        self.charge(&site, demand, Some(bit))
    }

    /// Read a fixed octet span at the current cursor. The transfer event is
    /// charged in octets (not bits), adds newly covered input octets and
    /// preserves transmitted byte order even when the span is unaligned.
    pub fn read_octets(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        octets: u64,
    ) -> Result<Vec<Octet>, Diagnostic<'ctx>> {
        self.begin(&site)?;
        if octets == 0 {
            if let Err(error) = frame.check_cursor(self.cursor) {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
            return Ok(Vec::new());
        }
        let width_bits = match octets.checked_mul(8) {
            Some(bits) => bits,
            None => {
                let bit = self.cursor.pos();
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(bit), None));
            }
        };
        let (start, next) = match frame.preflight_bits(self.input, self.cursor, width_bits) {
            Ok(span) => span,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        };
        let new_octets = self.input_coverage.count_new(start.0, next.pos().0);
        let demand = match transfer_demand(octets, new_octets, Dimension::InputOctetsConsumed) {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(start), None));
            }
        };
        self.charge(&site, demand, Some(start))?;
        let Some(bytes) = read_bit_span(self.input, start.0, width_bits) else {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        };
        if !self.input_coverage.mark(start.0, next.pos().0) {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }
        self.cursor = next;
        Ok(bytes)
    }

    /// Write a fixed octet span at an explicit coordinate. The transfer event
    /// is charged in octets and newly covered output octets; bytes are staged
    /// privately and ownership is checked before any mutation.
    pub fn write_octets(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        coord: Coord<'root>,
        bytes: &[Octet],
    ) -> Result<(), Diagnostic<'ctx>> {
        self.begin(&site)?;
        if self.is_measurement() {
            if bytes.is_empty() {
                if let Err(error) = frame.to_abs(coord, 0) {
                    let (code, bit) = wire_failure(error);
                    return Err(self.record(&site, code, bit, None));
                }
                return Ok(());
            }
            let width_bits = match u64::try_from(bytes.len())
                .ok()
                .and_then(|octets| octets.checked_mul(8))
            {
                Some(bits) => bits,
                None => {
                    return Err(self.record(&site, Code::ArithmeticOverflow, None, None));
                }
            };
            if let Err(error) = frame.to_abs(coord, width_bits) {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
            return Ok(());
        }
        let octets = match u64::try_from(bytes.len()) {
            Ok(octets) => octets,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, None, None));
            }
        };
        if octets == 0 {
            if let Err(error) = frame.to_abs(coord, 0) {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
            return Ok(());
        }
        let width_bits = match octets.checked_mul(8) {
            Some(bits) => bits,
            None => return Err(self.record(&site, Code::ArithmeticOverflow, None, None)),
        };
        let start = match frame.to_abs(coord, width_bits) {
            Ok(start) => start,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        };
        let end = match start.0.checked_add(width_bits) {
            Some(end) => BitPos(end),
            None => return Err(self.record(&site, Code::ArithmeticOverflow, Some(start), None)),
        };
        {
            let map = match WriteMap::new(&mut self.output.image, &mut self.output.owner) {
                Ok(map) => map,
                Err(error) => {
                    let (code, bit) = wire_failure(error);
                    return Err(self.record(&site, code, bit, None));
                }
            };
            if let Err(error) = map.check_unowned(start, end) {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        }
        let new_octets = self.output.coverage.count_new(start.0, end.0);
        let demand = match transfer_demand(octets, new_octets, Dimension::OutputOctetsWritten) {
            Ok(demand) => demand,
            Err(_) => return Err(self.record(&site, Code::ArithmeticOverflow, Some(start), None)),
        };
        let reservation = match self.budget.precharge(demand) {
            Ok(reservation) => reservation,
            Err(failure) => {
                let (code, dimension) = budget_failure(failure);
                return Err(self.record(&site, code, Some(start), dimension));
            }
        };
        if end.0 > self.output.staging_bits {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }
        let (first, last) = octet_range(start.0, end.0);
        let (Ok(first), Ok(last)) = (usize::try_from(first), usize::try_from(last)) else {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        };
        let Some(count) = last.checked_sub(first) else {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        };
        if self.output.undo.try_reserve(count).is_err() {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }
        let undo_before = self.output.undo.len();
        for index in first..last {
            self.output.undo.push(UndoEntry {
                index,
                image: self.output.image[index],
                owner: self.output.owner[index],
            });
        }
        if self.budget.settle(reservation, demand).is_err() {
            self.output.undo.truncate(undo_before);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }
        let written = {
            let mut map = match WriteMap::new(&mut self.output.image, &mut self.output.owner) {
                Ok(map) => map,
                Err(error) => {
                    self.revert_undo(undo_before);
                    let (code, bit) = wire_failure(error);
                    return Err(self.record(&site, code, bit, None));
                }
            };
            let mut failure = None;
            for (index, byte) in bytes.iter().enumerate() {
                let offset = match u64::try_from(index)
                    .ok()
                    .and_then(|index| index.checked_mul(8))
                    .and_then(|bits| start.0.checked_add(bits))
                {
                    Some(offset) => BitPos(offset),
                    None => {
                        failure = Some(WireError {
                            fault: Fault::ArithmeticOverflow,
                            bit: Some(start),
                        });
                        break;
                    }
                };
                if let Err(error) = map.claim(
                    offset,
                    BitPos(offset.0 + 8),
                    Scalar::unsigned(8),
                    u64::from(*byte),
                ) {
                    failure = Some(error);
                    break;
                }
            }
            failure
        };
        if let Some(error) = written {
            self.revert_undo(undo_before);
            let (code, bit) = wire_failure(error);
            return Err(self.record(&site, code, bit, None));
        }
        if !self.output.coverage.mark(start.0, end.0) {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }
        if end.0 > self.output.extent {
            self.output.extent = end.0;
        }
        Ok(())
    }

    /// Check a span from the current cursor without reading, charging or
    /// moving it. Used by C3 frames that must establish child containment
    /// before touching child data.
    pub fn check_span(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        width_bits: u64,
    ) -> Result<(), Diagnostic<'ctx>> {
        self.begin(&site)?;
        if let Err(error) = frame.preflight_bits(self.input, self.cursor, width_bits) {
            let (code, bit) = wire_failure(error);
            return Err(self.record(&site, code, bit, None));
        }
        Ok(())
    }

    /// Freeze an explicit internal diagnostic at the first-error slot and
    /// return the retained first error.
    pub fn fail(
        &mut self,
        site: &EventSite<'ctx>,
        code: Code,
        bit: ErrorBit,
        dimension: Option<Dimension>,
    ) -> Diagnostic<'ctx> {
        self.record(site, code, bit, dimension)
    }

    /// Write a scalar at an explicit coordinate. The layout cursor is not
    /// advanced. Width, value domain, containment, ownership, budget and
    /// private staging are checked before any byte or mask changes.
    pub fn write_scalar(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        coord: Coord<'root>,
        scalar: Scalar,
        value: u64,
    ) -> Result<(), Diagnostic<'ctx>> {
        self.begin(&site)?;
        if self.is_measurement() {
            return match frame.preflight_write(coord, scalar, value, BitPos(u64::MAX)) {
                Ok(_) => Ok(()),
                Err(error) => {
                    let (code, bit) = wire_failure(error);
                    Err(self.record(&site, code, bit, None))
                }
            };
        }
        let (start, end) = match frame.preflight_write(coord, scalar, value, BitPos(u64::MAX)) {
            Ok(span) => span,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        };

        {
            let map = match WriteMap::new(&mut self.output.image, &mut self.output.owner) {
                Ok(map) => map,
                Err(error) => {
                    let (code, bit) = wire_failure(error);
                    return Err(self.record(&site, code, bit, None));
                }
            };
            if let Err(error) = map.check_unowned(start, end) {
                let (code, bit) = wire_failure(error);
                return Err(self.record(&site, code, bit, None));
            }
        }

        let new_octets = self.output.coverage.count_new(start.0, end.0);
        let demand = match transfer_demand(scalar.width, new_octets, Dimension::OutputOctetsWritten)
        {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(&site, Code::ArithmeticOverflow, Some(start), None));
            }
        };
        let reservation = match self.budget.precharge(demand) {
            Ok(reservation) => reservation,
            Err(failure) => {
                let (code, dimension) = budget_failure(failure);
                return Err(self.record(&site, code, Some(start), dimension));
            }
        };
        if end.0 > self.output.staging_bits {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }

        let (first, last) = octet_range(start.0, end.0);
        let (Ok(first), Ok(last)) = (usize::try_from(first), usize::try_from(last)) else {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        };
        let Some(count) = last.checked_sub(first) else {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        };
        if self.output.undo.try_reserve(count).is_err() {
            let _ = self.budget.release(reservation);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }
        let undo_before = self.output.undo.len();
        for index in first..last {
            self.output.undo.push(UndoEntry {
                index,
                image: self.output.image[index],
                owner: self.output.owner[index],
            });
        }
        if self.budget.settle(reservation, demand).is_err() {
            self.output.undo.truncate(undo_before);
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }

        let written = match WriteMap::new(&mut self.output.image, &mut self.output.owner) {
            Ok(mut map) => map.claim(start, end, scalar, value),
            Err(error) => Err(error),
        };
        if let Err(error) = written {
            self.revert_undo(undo_before);
            let (code, bit) = wire_failure(error);
            return Err(self.record(&site, code, bit, None));
        }
        if !self.output.coverage.mark(start.0, end.0) {
            return Err(self.record(&site, Code::InternalInvariantViolation, Some(start), None));
        }
        if end.0 > self.output.extent {
            self.output.extent = end.0;
        }
        Ok(())
    }

    /// Write a bit field of width 1..=64 at an explicit coordinate.
    pub fn write_bits(
        &mut self,
        frame: &Frame<'root>,
        site: EventSite<'ctx>,
        coord: Coord<'root>,
        width: u64,
        value: u64,
    ) -> Result<(), Diagnostic<'ctx>> {
        self.write_scalar(frame, site, coord, Scalar::unsigned(width), value)
    }

    /// Enter a child message region with a protected checkpoint. The child
    /// call event is charged and the child's live depth and frame bytes are
    /// released on both exits. A successful child remains reversible by its
    /// ancestors: its output undo records are retained, and only its returned
    /// cursor is propagated to the parent.
    pub fn with_child<T>(
        &mut self,
        frame: &mut Frame<'root>,
        region: Region,
        site: EventSite<'ctx>,
        run: impl FnOnce(&mut CallState<'root, 'ctx>, &mut Frame<'root>) -> Result<T, Diagnostic<'ctx>>,
    ) -> Result<T, Diagnostic<'ctx>> {
        self.begin(&site)?;
        let checkpoint = self.checkpoint();
        let demand = if self.is_emission() {
            Demand::ZERO
        } else {
            match message_call_demand() {
                Ok(demand) => demand,
                Err(_) => {
                    return Err(self.record(&site, Code::InternalInvariantViolation, None, None));
                }
            }
        };
        if !self.is_emission() {
            let reservation = match self.budget.precharge(demand) {
                Ok(reservation) => reservation,
                Err(failure) => {
                    let (code, dimension) = budget_failure(failure);
                    return Err(self.record(&site, code, None, dimension));
                }
            };
            if self.budget.settle(reservation, demand).is_err() {
                return Err(self.record(&site, Code::InternalInvariantViolation, None, None));
            }
        }

        let result = match frame.child_scope(region, |frame| {
            match frame.cursor(region.start()) {
                Ok(cursor) => self.cursor = cursor,
                Err(error) => {
                    let (code, bit) = wire_failure(error);
                    return Err(self.record(&site, code, bit, None));
                }
            }
            run(self, frame)
        }) {
            Ok(result) => result,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                let error = self.record(&site, code, bit, None);
                self.restore(checkpoint);
                return Err(error);
            }
        };

        match result {
            Ok(value) => {
                let end = self.cursor.pos();
                if !self.is_emission() && !self.child_return_is_balanced(checkpoint, demand) {
                    let error = self.record(&site, Code::InternalInvariantViolation, None, None);
                    self.restore(checkpoint);
                    return Err(error);
                }
                if !self.restore_child_budget(checkpoint) {
                    let error = self.record(&site, Code::InternalInvariantViolation, None, None);
                    self.restore(checkpoint);
                    return Err(error);
                }
                match frame.cursor(end) {
                    Ok(cursor) => {
                        self.cursor = cursor;
                        Ok(value)
                    }
                    Err(error) => {
                        let (code, bit) = wire_failure(error);
                        let error = self.record(&site, code, bit, None);
                        self.restore(checkpoint);
                        Err(error)
                    }
                }
            }
            Err(error) => {
                self.first.freeze(error);
                let frozen = self.first.frozen().copied().unwrap_or(error);
                self.restore(checkpoint);
                Err(frozen)
            }
        }
    }

    /// Enter a child message call whose closure carries a caller-defined
    /// error type. C8 charging, frame restoration, rollback and cursor
    /// propagation match `with_child`; caller-defined failures are converted
    /// with `failure` without allocating on this path.
    pub fn with_child_exec<T, E>(
        &mut self,
        frame: &mut Frame<'root>,
        region: Region,
        site: EventSite<'ctx>,
        run: impl FnOnce(&mut CallState<'root, 'ctx>, &mut Frame<'root>) -> Result<T, E>,
        mut failure: impl FnMut(&Diagnostic<'ctx>, Budget) -> E,
    ) -> Result<T, E> {
        if let Some(error) = self.first.frozen() {
            return Err(failure(error, self.budget));
        }
        if self.committed {
            let error = self.record(&site, Code::InternalInvariantViolation, None, None);
            return Err(failure(&error, self.budget));
        }
        let checkpoint = self.checkpoint();
        let demand = if self.is_emission() {
            Demand::ZERO
        } else {
            match message_call_demand() {
                Ok(demand) => demand,
                Err(_) => {
                    let error = self.record(&site, Code::InternalInvariantViolation, None, None);
                    return Err(failure(&error, self.budget));
                }
            }
        };
        if !self.is_emission() {
            let reservation = match self.budget.precharge(demand) {
                Ok(reservation) => reservation,
                Err(budget_error) => {
                    let (code, dimension) = budget_failure(budget_error);
                    let error = self.record(&site, code, None, dimension);
                    return Err(failure(&error, self.budget));
                }
            };
            if self.budget.settle(reservation, demand).is_err() {
                let error = self.record(&site, Code::InternalInvariantViolation, None, None);
                return Err(failure(&error, self.budget));
            }
        }

        let result = match frame.child_scope(region, |frame| {
            match frame.cursor(region.start()) {
                Ok(cursor) => self.cursor = cursor,
                Err(error) => {
                    let (code, bit) = wire_failure(error);
                    let error = self.record(&site, code, bit, None);
                    return Err(failure(&error, self.budget));
                }
            }
            run(self, frame)
        }) {
            Ok(result) => result,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                let error = self.record(&site, code, bit, None);
                self.restore(checkpoint);
                return Err(failure(&error, self.budget));
            }
        };

        match result {
            Ok(value) => {
                let end = self.cursor.pos();
                if !self.is_emission() && !self.child_return_is_balanced(checkpoint, demand) {
                    let error = self.record(&site, Code::InternalInvariantViolation, None, None);
                    self.restore(checkpoint);
                    return Err(failure(&error, self.budget));
                }
                if !self.restore_child_budget(checkpoint) {
                    let error = self.record(&site, Code::InternalInvariantViolation, None, None);
                    self.restore(checkpoint);
                    return Err(failure(&error, self.budget));
                }
                match frame.cursor(end) {
                    Ok(cursor) => {
                        self.cursor = cursor;
                        Ok(value)
                    }
                    Err(error) => {
                        let (code, bit) = wire_failure(error);
                        let error = self.record(&site, code, bit, None);
                        self.restore(checkpoint);
                        Err(failure(&error, self.budget))
                    }
                }
            }
            Err(error) => {
                self.restore(checkpoint);
                Err(error)
            }
        }
    }

    fn begin(&mut self, site: &EventSite<'ctx>) -> Result<(), Diagnostic<'ctx>> {
        if let Some(error) = self.first.frozen() {
            return Err(*error);
        }
        if self.committed {
            return Err(self.record(site, Code::InternalInvariantViolation, None, None));
        }
        Ok(())
    }

    fn charge(
        &mut self,
        site: &EventSite<'ctx>,
        demand: Demand,
        bit: ErrorBit,
    ) -> Result<(), Diagnostic<'ctx>> {
        let reservation = match self.budget.precharge(demand) {
            Ok(reservation) => reservation,
            Err(failure) => {
                let (code, dimension) = budget_failure(failure);
                return Err(self.record(site, code, bit, dimension));
            }
        };
        if let Err(failure) = self.budget.settle(reservation, demand) {
            let (code, dimension) = budget_failure(failure);
            return Err(self.record(site, code, bit, dimension));
        }
        Ok(())
    }

    fn read_transfer(
        &mut self,
        frame: &Frame<'root>,
        site: &EventSite<'ctx>,
        cursor: Cursor<'root>,
        scalar: Scalar,
        advance: bool,
    ) -> Result<u64, Diagnostic<'ctx>> {
        let (start, next) = match frame.preflight_read(self.input, cursor, scalar) {
            Ok(span) => span,
            Err(error) => {
                let (code, bit) = wire_failure(error);
                return Err(self.record(site, code, bit, None));
            }
        };
        let new_octets = self.input_coverage.count_new(start.0, next.pos().0);
        let demand = match transfer_demand(scalar.width, new_octets, Dimension::InputOctetsConsumed)
        {
            Ok(demand) => demand,
            Err(_) => {
                return Err(self.record(site, Code::ArithmeticOverflow, Some(start), None));
            }
        };
        self.charge(site, demand, Some(start))?;
        let value = match frame.read(self.input, cursor, scalar) {
            Ok((value, _)) => value,
            Err(error) => {
                let (_, bit) = wire_failure(error);
                return Err(self.record(
                    site,
                    Code::InternalInvariantViolation,
                    bit.or(Some(start)),
                    None,
                ));
            }
        };
        if !self.input_coverage.mark(start.0, next.pos().0) {
            return Err(self.record(site, Code::InternalInvariantViolation, Some(start), None));
        }
        if advance {
            self.cursor = next;
        }
        Ok(value)
    }

    fn child_return_is_balanced(&self, checkpoint: Checkpoint<'root>, child: Demand) -> bool {
        let Some(mut expected) = add_live(checkpoint.budget.live(), child) else {
            return false;
        };
        let Some(retained) = self
            .retained_logical_bytes
            .checked_sub(checkpoint.retained_logical_bytes)
        else {
            return false;
        };
        let mut values = *expected.values();
        let Some(peak) = values[Dimension::PeakLiveBytes.index()].checked_add(retained) else {
            return false;
        };
        values[Dimension::PeakLiveBytes.index()] = peak;
        expected = Live::new(values);
        expected == self.budget.live() && checkpoint.budget.holds() == self.budget.holds()
    }

    fn restore_child_budget(&mut self, checkpoint: Checkpoint<'root>) -> bool {
        let Some(retained) = self
            .retained_logical_bytes
            .checked_sub(checkpoint.retained_logical_bytes)
        else {
            return false;
        };
        self.budget.restore(checkpoint.budget);
        if retained == 0 {
            return true;
        }
        let Ok(demand) = Demand::ZERO.add(Dimension::PeakLiveBytes, retained) else {
            return false;
        };
        let Ok(reservation) = self.budget.precharge(demand) else {
            return false;
        };
        self.budget.settle(reservation, demand).is_ok()
    }

    fn record(
        &mut self,
        site: &EventSite<'ctx>,
        code: Code,
        bit: ErrorBit,
        dimension: Option<Dimension>,
    ) -> Diagnostic<'ctx> {
        let fresh = make_diagnostic(self.operation, site, code, bit, dimension);
        self.first.freeze(fresh);
        self.first.frozen().copied().unwrap_or(fresh)
    }

    fn restore(&mut self, checkpoint: Checkpoint<'root>) {
        self.revert_undo(checkpoint.undo_len);
        self.output.extent = checkpoint.output_extent;
        self.cursor = checkpoint.cursor;
        self.budget.restore(checkpoint.budget);
        self.retained_logical_bytes = checkpoint.retained_logical_bytes;
        self.witnesses = checkpoint.witnesses;
        let _ = self.values.rollback(checkpoint.value_mark);
        let _ = self.checked.rollback(checkpoint.checked_mark);
        let _ = self.facts.rollback(checkpoint.fact_mark);
    }

    fn revert_undo(&mut self, mark: usize) {
        while self.output.undo.len() > mark {
            if let Some(entry) = self.output.undo.pop()
                && let (Some(image), Some(owner)) = (
                    self.output.image.get_mut(entry.index),
                    self.output.owner.get_mut(entry.index),
                )
            {
                *image = entry.image;
                *owner = entry.owner;
            }
        }
    }
}

fn read_bit_span(input: &[Octet], start: u64, width: u64) -> Option<Vec<Octet>> {
    let octets = width / 8;
    let count = usize::try_from(octets).ok()?;
    let mut out = Vec::new();
    out.try_reserve_exact(count).ok()?;
    for octet in 0..octets {
        let mut value = 0u8;
        for bit in 0..8u64 {
            let position = start.checked_add(octet.checked_mul(8)?)?.checked_add(bit)?;
            let index = usize::try_from(position / 8).ok()?;
            let byte = *input.get(index)?;
            let mask = 0x80u8 >> (position % 8);
            value = (value << 1) | u8::from(byte & mask != 0);
        }
        out.push(value);
    }
    Some(out)
}

fn make_diagnostic<'a>(
    operation: Operation,
    site: &EventSite<'a>,
    code: Code,
    bit: ErrorBit,
    dimension: Option<Dimension>,
) -> Diagnostic<'a> {
    Diagnostic {
        operation,
        direction: operation.direction(),
        stage: if code == Code::DelegateContractViolation {
            Stage::Delegate
        } else {
            match operation {
                Operation::Load => Stage::Load,
                Operation::Decode => Stage::Decode,
                Operation::Encode => Stage::Encode,
            }
        },
        phase: site.phase,
        owner: site.owner,
        use_site: site.use_site,
        path: site.path,
        rule: site.rule,
        physical_ordinal: site.physical_ordinal,
        event_ordinal: site.event_ordinal,
        row: site.row,
        test_ordinal: site.test_ordinal,
        bit,
        code,
        dimension,
    }
}

fn wire_diagnostic<'a>(
    operation: Operation,
    site: &EventSite<'a>,
    error: WireError,
) -> Diagnostic<'a> {
    let (code, bit) = wire_failure(error);
    make_diagnostic(operation, site, code, bit, None)
}

fn budget_failure(failure: BudgetFailure) -> (Code, Option<Dimension>) {
    match failure {
        BudgetFailure::Exhausted(dimension) => (Code::ResourceExhausted, Some(dimension)),
        BudgetFailure::Invariant(_) => (Code::InternalInvariantViolation, None),
    }
}

fn budget_diagnostic<'a>(
    operation: Operation,
    site: &EventSite<'a>,
    failure: BudgetFailure,
    bit: ErrorBit,
) -> Diagnostic<'a> {
    let (code, dimension) = budget_failure(failure);
    make_diagnostic(operation, site, code, bit, dimension)
}

fn wire_failure(error: WireError) -> (Code, ErrorBit) {
    let code = match error.fault {
        Fault::ArithmeticOverflow => Code::ArithmeticOverflow,
        Fault::OutOfRegion => Code::OutOfRegion,
        Fault::TruncatedInput => Code::TruncatedInput,
        Fault::TrailingInput => Code::TrailingInput,
        Fault::ValueOutOfRange => Code::InvalidStructuredValue,
        Fault::OverlappingOwnership => Code::ContradictoryOption,
        Fault::OutputTooSmall
        | Fault::InvalidDescriptorCoordinate
        | Fault::InvalidRegion
        | Fault::InvalidCursor
        | Fault::StaleFrame
        | Fault::InvalidFieldWidth
        | Fault::UnsupportedWidth
        | Fault::InvalidOrder
        | Fault::InvalidMap => Code::InternalInvariantViolation,
    };
    (code, error.bit)
}

fn root_call_demand() -> Result<Demand, Dimension> {
    Demand::ZERO
        .add(Dimension::EvaluationSteps, 1)?
        .add(Dimension::CumulativeAllocatedBytes, ROOT_SCRATCH_BYTES)?
        .add(Dimension::PeakLiveBytes, ROOT_SCRATCH_BYTES)
}

fn message_call_demand() -> Result<Demand, Dimension> {
    Demand::ZERO
        .add(Dimension::EvaluationSteps, 1)?
        .add(Dimension::MaxNestingDepth, 1)?
        .add(Dimension::CumulativeAllocatedBytes, FRAME_BYTES)?
        .add(Dimension::PeakLiveBytes, FRAME_BYTES)
}

fn transfer_demand(steps: u64, new_octets: u64, dimension: Dimension) -> Result<Demand, Dimension> {
    Demand::ZERO
        .add(Dimension::EvaluationSteps, steps)?
        .add(dimension, new_octets)
}

fn add_live(base: Live, extra: Demand) -> Option<Live> {
    let mut values = *base.values();
    for dimension in Dimension::ALL {
        if dimension.is_peak() {
            values[dimension.index()] =
                values[dimension.index()].checked_add(extra.get(dimension))?;
        }
    }
    Some(Live::new(values))
}

fn root_live_expectation() -> Option<Live> {
    let total = root_call_demand()
        .ok()?
        .combine(message_call_demand().ok()?)
        .ok()?;
    add_live(Live::ZERO, total)
}
