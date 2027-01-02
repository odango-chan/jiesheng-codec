//! Minimal execution of admitted C1/C2 plans.
//!
//! Decode runs the plan's primitive sequence through CallState and returns the
//! complete X value and K. Encode reads one explicit typed value map, writes
//! only private staging and publishes bytes after the sequence and tail check
//! succeed. Unsupported plan constructs are absent because lowering rejects
//! them before this module can see a plan.
//!
//! Diagnostics stay inline on the allocation-free failure path.
#![allow(clippy::result_large_err)]

use crate::budget::{Budget, BudgetFailure, Demand, Dimension, Limits};
use crate::call::{CallStart, CallState, EventSite, ExecutionMode, MeasuredTokenKind};
use crate::delegate::{
    DelegateBinding, DelegateOutcome, DelegateRequest, DelegateUsage, DelegateValueType,
};
use crate::error::{Code, Diagnostic, Operation, Phase};
use crate::ir::{
    ArithmeticOp, BoolExpr, CheckOperand, CheckTest, ComparisonOp, ExitCheck, ExitCheckOp,
    GuardExpr, MatchStep, PrimitiveType, RepeatTermination, RepeatedScalarSpec, RestOctetsSpec,
    ScalarConstraint, SequenceTail, TableArmSpec, TableChoiceArm, TableChoiceSpec, TableSelector,
};
use crate::plan::{NodeId, PlanEntryDispatchRow, PlanEntryDispatchSpec, PlanNode, ProfilePlan};
use crate::value::{FieldId, FieldMap, MessageId, Presence, Value};
use crate::wire::{BitPos, Frame, Region, Scalar, with_root};
use crate::{BitOffset, ErrorBit, UseSite};
use std::collections::{BTreeMap, BTreeSet};

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct DecodedPlan {
    pub value: Value,
    pub end: BitOffset,
    pub budget: Budget,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct EncodedPlan {
    pub bytes: Vec<u8>,
    pub extent: BitOffset,
    pub budget: Budget,
}

#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct EncodeInput {
    pub fields: BTreeMap<FieldId, Value>,
    pub entry: Option<MessageId>,
}

impl EncodeInput {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn insert(&mut self, field: FieldId, value: Value) -> Option<Value> {
        self.fields.insert(field, value)
    }

    pub fn with_entry(mut self, entry: MessageId) -> Self {
        self.entry = Some(entry);
        self
    }

    pub fn set_entry(&mut self, entry: MessageId) {
        self.entry = Some(entry);
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ExecError {
    pub code: Code,
    pub dimension: Option<crate::budget::Dimension>,
    pub bit: ErrorBit,
    pub path: String,
    pub owner: String,
    pub operation: Operation,
    pub budget: Budget,
}

fn exec_error(diagnostic: &Diagnostic<'_>, budget: Budget) -> ExecError {
    ExecError {
        code: diagnostic.code,
        dimension: diagnostic.dimension,
        bit: diagnostic.bit,
        path: diagnostic.path.to_string(),
        owner: diagnostic.owner.to_string(),
        operation: diagnostic.operation,
        budget,
    }
}

fn root_site<'p>(plan: &'p ProfilePlan, event: u64) -> EventSite<'p> {
    EventSite {
        owner: plan.identity.root.as_str(),
        use_site: UseSite {
            root: plan.identity.root.as_str(),
            path: plan.identity.root.as_str(),
        },
        path: plan.identity.root.as_str(),
        rule: None,
        physical_ordinal: None,
        event_ordinal: Some(event),
        row: None,
        test_ordinal: None,
        phase: Phase::Execute,
    }
}

fn field_site<'p>(
    plan: &'p ProfilePlan,
    spec: &'p crate::ir::PrimitiveSpec,
    event: u64,
) -> EventSite<'p> {
    EventSite {
        owner: plan.identity.root.as_str(),
        use_site: UseSite {
            root: plan.identity.root.as_str(),
            path: spec.name.as_str(),
        },
        path: spec.name.as_str(),
        rule: None,
        physical_ordinal: None,
        event_ordinal: Some(event),
        row: None,
        test_ordinal: None,
        phase: Phase::Execute,
    }
}

fn named_site<'p>(plan: &'p ProfilePlan, name: &'p str, event: u64) -> EventSite<'p> {
    EventSite {
        owner: plan.identity.root.as_str(),
        use_site: UseSite {
            root: plan.identity.root.as_str(),
            path: name,
        },
        path: name,
        rule: None,
        physical_ordinal: None,
        event_ordinal: Some(event),
        row: None,
        test_ordinal: None,
        phase: Phase::Execute,
    }
}

fn ruled_site<'p>(
    plan: &'p ProfilePlan,
    name: &'p str,
    rule: &'p str,
    event: u64,
) -> EventSite<'p> {
    EventSite {
        owner: plan.identity.root.as_str(),
        use_site: UseSite {
            root: plan.identity.root.as_str(),
            path: name,
        },
        path: name,
        rule: Some(rule),
        physical_ordinal: None,
        event_ordinal: Some(event),
        row: None,
        test_ordinal: None,
        phase: Phase::Execute,
    }
}

fn decode_check_present(field: FieldId, fields: &dyn CheckFields) -> bool {
    fields.check_present(field)
}

fn encode_check_present(field: FieldId, values: &dyn CheckFields) -> bool {
    values.check_present(field)
}

fn encode_effective_values(
    plan: &ProfilePlan,
    values: &dyn CheckFields,
) -> Option<BTreeMap<FieldId, Value>> {
    let mut effective: Option<BTreeMap<FieldId, Value>> = None;
    for node in &plan.nodes {
        let (carrier, measured) = match node {
            PlanNode::SpanAssert { carrier, body } => {
                if values.check_present(carrier.field) {
                    continue;
                }
                let Some(Value::Bytes(bytes)) = values.check_value(body.field) else {
                    continue;
                };
                let Some(measured) = body
                    .prefix_bits
                    .checked_div(8)
                    .and_then(|prefix| prefix.checked_add(u64::try_from(bytes.len()).ok()?))
                else {
                    continue;
                };
                (carrier, measured)
            }
            PlanNode::ScalarSpanAssert {
                carrier,
                prefix_bits,
                ..
            } => {
                if values.check_present(carrier.field) {
                    continue;
                }
                let Some(measured) = prefix_bits
                    .checked_div(8)
                    .and_then(|prefix| prefix.checked_add(1))
                else {
                    continue;
                };
                (carrier, measured)
            }
            _ => continue,
        };
        let Some(value) = value_from_raw(carrier, measured) else {
            continue;
        };
        effective
            .get_or_insert_with(|| values.snapshot().unwrap_or_default())
            .insert(carrier.field, value);
    }
    effective
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum CheckEvalError {
    Missing,
    Arithmetic,
}

trait CheckFields {
    fn check_value(&self, field: FieldId) -> Option<&Value>;
    fn check_present(&self, field: FieldId) -> bool;
    fn snapshot(&self) -> Option<BTreeMap<FieldId, Value>>;
}

impl CheckFields for BTreeMap<FieldId, Value> {
    fn check_value(&self, field: FieldId) -> Option<&Value> {
        self.get(&field)
    }

    fn check_present(&self, field: FieldId) -> bool {
        self.contains_key(&field)
    }

    fn snapshot(&self) -> Option<BTreeMap<FieldId, Value>> {
        Some(self.clone())
    }
}

impl CheckFields for FieldMap {
    fn check_value(&self, field: FieldId) -> Option<&Value> {
        match self.get(field) {
            Some(Presence::Present(value)) => Some(value),
            _ => None,
        }
    }

    fn check_present(&self, field: FieldId) -> bool {
        matches!(self.get(field), Some(Presence::Present(_)))
    }

    fn snapshot(&self) -> Option<BTreeMap<FieldId, Value>> {
        let mut values = BTreeMap::new();
        for (field, presence) in self.iter() {
            if let Presence::Present(value) = presence {
                values.insert(*field, value.clone());
            }
        }
        Some(values)
    }
}

enum MatchWalkError<E> {
    Path(CheckEvalError),
    Visit(E),
}

fn visit_match_items<'a, E>(
    fields: &'a dyn CheckFields,
    path: &[MatchStep],
    absent_empty: bool,
    visitor: &mut dyn FnMut(&'a dyn CheckFields) -> Result<(), E>,
) -> Result<(), MatchWalkError<E>> {
    let Some((step, rest)) = path.split_first() else {
        return visitor(fields).map_err(MatchWalkError::Visit);
    };
    let field = match step {
        MatchStep::Singular(field) => {
            // A single message with a unique type is flattened into its owner,
            // while two independent instances of the same message type keep
            // their scoped Value::Message representation. Follow the scoped
            // instance when present instead of falling back to a sibling.
            return match fields.check_value(*field) {
                Some(Value::Message {
                    fields: child_fields,
                    ..
                }) => visit_match_items(child_fields, rest, absent_empty, visitor),
                Some(_) => Err(MatchWalkError::Path(CheckEvalError::Missing)),
                None => visit_match_items(fields, rest, absent_empty, visitor),
            };
        }
        MatchStep::Repeated(field) => field,
    };
    let items = match fields.check_value(*field) {
        Some(Value::Repeated { items, .. }) => items,
        _ if absent_empty => return Ok(()),
        _ => return Err(MatchWalkError::Path(CheckEvalError::Missing)),
    };
    for item in items {
        let Value::Message {
            fields: item_fields,
            ..
        } = item
        else {
            return Err(MatchWalkError::Path(CheckEvalError::Missing));
        };
        visit_match_items(item_fields, rest, absent_empty, visitor)?;
    }
    Ok(())
}

fn check_operand_references(operand: &CheckOperand) -> u64 {
    match operand {
        CheckOperand::Field(_)
        | CheckOperand::BooleanField(_)
        | CheckOperand::SignedField(_)
        | CheckOperand::EnumField(_) => 1,
        CheckOperand::Unsigned(_)
        | CheckOperand::Boolean(_)
        | CheckOperand::Signed(_)
        | CheckOperand::Peek { .. }
        | CheckOperand::RemainingBits
        | CheckOperand::Match(_) => 0,
        CheckOperand::Arithmetic { left, right, .. }
        | CheckOperand::SignedArithmetic { left, right, .. } => {
            check_operand_references(left) + check_operand_references(right)
        }
        CheckOperand::If { .. } | CheckOperand::SignedIf { .. } => 0,
    }
}

fn check_test_references(test: &CheckTest) -> u64 {
    check_operand_references(&test.left) + check_operand_references(&test.right)
}

fn charge_check_test<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: EventSite<'p>,
    test: &CheckTest,
) -> Result<(), ExecError> {
    let steps = 1u64
        .checked_add(check_test_references(test))
        .ok_or_else(|| ExecError {
            code: Code::ArithmeticOverflow,
            dimension: None,
            bit: Some(call.cursor_pos()),
            path: site.path.to_string(),
            owner: site.owner.to_string(),
            operation: call.operation(),
            budget: call.budget(),
        })?;
    if let Err(diagnostic) = call.charge_steps(site, steps) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    Ok(())
}

fn operand_has_if(operand: &CheckOperand) -> bool {
    match operand {
        CheckOperand::Field(_)
        | CheckOperand::Unsigned(_)
        | CheckOperand::Peek { .. }
        | CheckOperand::RemainingBits
        | CheckOperand::Match(_) => false,
        CheckOperand::BooleanField(_)
        | CheckOperand::Boolean(_)
        | CheckOperand::SignedField(_)
        | CheckOperand::Signed(_)
        | CheckOperand::EnumField(_) => false,
        CheckOperand::Arithmetic { left, right, .. }
        | CheckOperand::SignedArithmetic { left, right, .. } => {
            operand_has_if(left) || operand_has_if(right)
        }
        CheckOperand::If { .. } | CheckOperand::SignedIf { .. } => true,
    }
}

fn test_has_operand_if(test: &CheckTest) -> bool {
    operand_has_if(&test.left) || operand_has_if(&test.right)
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

fn test_has_operand_peek(test: &CheckTest) -> bool {
    operand_has_peek(&test.left) || operand_has_peek(&test.right)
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

fn test_has_operand_remaining(test: &CheckTest) -> bool {
    operand_has_remaining(&test.left) || operand_has_remaining(&test.right)
}

fn bool_expr_has_match(expr: &BoolExpr) -> bool {
    match expr {
        BoolExpr::Comparison(test) => {
            operand_has_match(&test.left) || operand_has_match(&test.right)
        }
        BoolExpr::Present(_) => false,
        BoolExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            bool_expr_has_match(condition)
                || bool_expr_has_match(then_branch)
                || bool_expr_has_match(else_branch)
        }
        BoolExpr::Or(children) | BoolExpr::And(children) => {
            children.iter().any(bool_expr_has_match)
        }
        BoolExpr::Not(child) => bool_expr_has_match(child),
    }
}

fn operand_has_match(operand: &CheckOperand) -> bool {
    match operand {
        CheckOperand::Match(_) => true,
        CheckOperand::Field(_)
        | CheckOperand::BooleanField(_)
        | CheckOperand::Boolean(_)
        | CheckOperand::SignedField(_)
        | CheckOperand::Signed(_)
        | CheckOperand::EnumField(_)
        | CheckOperand::Unsigned(_)
        | CheckOperand::Peek { .. }
        | CheckOperand::RemainingBits => false,
        CheckOperand::Arithmetic { left, right, .. }
        | CheckOperand::SignedArithmetic { left, right, .. } => {
            operand_has_match(left) || operand_has_match(right)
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
            bool_expr_has_match(condition)
                || operand_has_match(then_branch)
                || operand_has_match(else_branch)
        }
    }
}

fn test_has_operand_match(test: &CheckTest) -> bool {
    operand_has_match(&test.left) || operand_has_match(&test.right)
}

/// Required saturation thresholds for a MATCH operand. A direct comparison
/// with a constant supplies the exact critical thresholds; nested expressions
/// use the declared cap as their only guaranteed threshold.
fn match_thresholds(operand: &CheckOperand, other: &CheckOperand, test: &CheckTest) -> Vec<u64> {
    let CheckOperand::Match(spec) = operand else {
        return Vec::new();
    };
    let constant = match other {
        CheckOperand::Unsigned(value) => Some(*value),
        CheckOperand::Boolean(value) => Some(u64::from(*value)),
        CheckOperand::Signed(value) => Some(*value as u64),
        _ => None,
    };
    let mut thresholds = Vec::new();
    let Some(value) = constant else {
        thresholds.push(spec.cap);
        return thresholds;
    };
    let operand_is_left = std::ptr::eq(operand, &test.left);
    match (operand_is_left, test.comparison) {
        (true, ComparisonOp::Eq) => {
            if value == 0 {
                thresholds.push(1);
            } else {
                thresholds.push(value);
                thresholds.push(value.saturating_add(1));
            }
        }
        (false, ComparisonOp::Eq) => {
            if value == 0 {
                thresholds.push(1);
            } else {
                thresholds.push(value);
                thresholds.push(value.saturating_add(1));
            }
        }
        (true, ComparisonOp::Lt) => {
            thresholds.push(value.max(1));
        }
        (false, ComparisonOp::Lt) => {
            thresholds.push(value.saturating_add(1));
        }
    }
    thresholds.retain(|threshold| *threshold > 0 && *threshold <= spec.cap);
    thresholds.sort_unstable();
    thresholds.dedup();
    if thresholds.is_empty() {
        thresholds.push(spec.cap);
    }
    thresholds
}

fn charge_eval_steps<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: EventSite<'p>,
    steps: u64,
) -> Result<(), ExecError> {
    if let Err(diagnostic) = call.charge_steps(site, steps) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    Ok(())
}

fn decode_check_operand_charged<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    frame: &Frame<'root>,
    site: EventSite<'p>,
    operand: &CheckOperand,
    fields: &dyn CheckFields,
    thresholds: Option<&[u64]>,
) -> Result<u64, ExecError> {
    match operand {
        CheckOperand::Field(_)
        | CheckOperand::BooleanField(_)
        | CheckOperand::SignedField(_)
        | CheckOperand::EnumField(_) => {
            charge_eval_steps(call, site, 1)?;
            match decode_check_operand(operand, fields) {
                Ok(value) => Ok(value),
                Err(CheckEvalError::Missing) => Err(fail(
                    call,
                    &site,
                    Code::InvalidConditionState,
                    Some(call.cursor_pos()),
                )),
                Err(CheckEvalError::Arithmetic) => Err(fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(call.cursor_pos()),
                )),
            }
        }
        CheckOperand::Unsigned(value) => Ok(*value),
        CheckOperand::Boolean(value) => Ok(u64::from(*value)),
        CheckOperand::Signed(value) => Ok(*value as u64),
        CheckOperand::Peek { offset, width } => {
            charge_eval_steps(call, site, 1)?;
            match call.peek_relative(frame, site, *offset, *width) {
                Ok(value) => Ok(value),
                Err(diagnostic) => {
                    let budget = call.budget();
                    Err(exec_error(&diagnostic, budget))
                }
            }
        }
        CheckOperand::RemainingBits => {
            charge_eval_steps(call, site, 1)?;
            let cursor = call.cursor_pos();
            match frame.region().end().0.checked_sub(cursor.0) {
                Some(remaining) => Ok(remaining),
                None => Err(fail(
                    call,
                    &site,
                    Code::InternalInvariantViolation,
                    Some(cursor),
                )),
            }
        }
        CheckOperand::Match(spec) => {
            let mut count = 0u64;
            let mut witnessed = Vec::new();
            let default_thresholds = [spec.cap];
            let required = thresholds.unwrap_or(&default_thresholds);
            let result =
                visit_match_items(fields, &spec.path, spec.absent_empty, &mut |item_fields| {
                    charge_eval_steps(call, site, 1)?;
                    if decode_bool_expr(call, frame, site, &spec.test, item_fields)? {
                        count = count.saturating_add(1).min(spec.cap);
                        for threshold in required {
                            if count >= *threshold
                                && !witnessed.contains(threshold)
                                && *threshold <= spec.cap
                            {
                                if let Err(diagnostic) = call.acquire_match_witness(site) {
                                    let budget = call.budget();
                                    return Err(exec_error(&diagnostic, budget));
                                }
                                witnessed.push(*threshold);
                            }
                        }
                    }
                    Ok(())
                });
            if let Err(error) = result {
                return match error {
                    MatchWalkError::Path(_) => Err(fail(
                        call,
                        &site,
                        Code::InvalidConditionState,
                        Some(call.cursor_pos()),
                    )),
                    MatchWalkError::Visit(error) => Err(error),
                };
            }
            Ok(count)
        }
        CheckOperand::Arithmetic { op, left, right } => {
            let left = decode_check_operand_charged(call, frame, site, left, fields, None)?;
            let right = decode_check_operand_charged(call, frame, site, right, fields, None)?;
            match apply_arithmetic(*op, left, right) {
                Ok(value) => Ok(value),
                Err(CheckEvalError::Missing) => Err(fail(
                    call,
                    &site,
                    Code::InvalidConditionState,
                    Some(call.cursor_pos()),
                )),
                Err(CheckEvalError::Arithmetic) => Err(fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(call.cursor_pos()),
                )),
            }
        }
        CheckOperand::SignedArithmetic { op, left, right } => {
            let left = decode_check_operand_charged(call, frame, site, left, fields, None)?;
            let right = decode_check_operand_charged(call, frame, site, right, fields, None)?;
            match apply_signed_arithmetic(*op, left, right) {
                Ok(value) => Ok(value),
                Err(CheckEvalError::Missing) => Err(fail(
                    call,
                    &site,
                    Code::InvalidConditionState,
                    Some(call.cursor_pos()),
                )),
                Err(CheckEvalError::Arithmetic) => Err(fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(call.cursor_pos()),
                )),
            }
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
            if decode_bool_expr(call, frame, site, condition, fields)? {
                decode_check_operand_charged(call, frame, site, then_branch, fields, None)
            } else {
                decode_check_operand_charged(call, frame, site, else_branch, fields, None)
            }
        }
    }
}

fn encode_check_operand_charged<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: EventSite<'p>,
    operand: &CheckOperand,
    values: &dyn CheckFields,
    bit: BitOffset,
    thresholds: Option<&[u64]>,
) -> Result<u64, ExecError> {
    match operand {
        CheckOperand::Field(_)
        | CheckOperand::BooleanField(_)
        | CheckOperand::SignedField(_)
        | CheckOperand::EnumField(_) => {
            charge_eval_steps(call, site, 1)?;
            match encode_check_operand(operand, values) {
                Ok(value) => Ok(value),
                Err(CheckEvalError::Missing) => {
                    Err(fail(call, &site, Code::InvalidConditionState, Some(bit)))
                }
                Err(CheckEvalError::Arithmetic) => {
                    Err(fail(call, &site, Code::ArithmeticOverflow, Some(bit)))
                }
            }
        }
        CheckOperand::Unsigned(value) => Ok(*value),
        CheckOperand::Boolean(value) => Ok(u64::from(*value)),
        CheckOperand::Signed(value) => Ok(*value as u64),
        CheckOperand::Peek { .. } | CheckOperand::RemainingBits => Err(fail(
            call,
            &site,
            Code::InternalInvariantViolation,
            Some(bit),
        )),
        CheckOperand::Match(spec) => {
            let mut count = 0u64;
            let mut witnessed = Vec::new();
            let default_thresholds = [spec.cap];
            let required = thresholds.unwrap_or(&default_thresholds);
            let result =
                visit_match_items(values, &spec.path, spec.absent_empty, &mut |item_fields| {
                    charge_eval_steps(call, site, 1)?;
                    if encode_bool_expr(call, site, &spec.test, item_fields, bit)? {
                        count = count.saturating_add(1).min(spec.cap);
                        for threshold in required {
                            if count >= *threshold
                                && !witnessed.contains(threshold)
                                && *threshold <= spec.cap
                            {
                                if let Err(diagnostic) = call.acquire_match_witness(site) {
                                    let budget = call.budget();
                                    return Err(exec_error(&diagnostic, budget));
                                }
                                witnessed.push(*threshold);
                            }
                        }
                    }
                    Ok(())
                });
            if let Err(error) = result {
                return match error {
                    MatchWalkError::Path(_) => {
                        Err(fail(call, &site, Code::InvalidConditionState, Some(bit)))
                    }
                    MatchWalkError::Visit(error) => Err(error),
                };
            }
            Ok(count)
        }
        CheckOperand::Arithmetic { op, left, right } => {
            let left = encode_check_operand_charged(call, site, left, values, bit, None)?;
            let right = encode_check_operand_charged(call, site, right, values, bit, None)?;
            match apply_arithmetic(*op, left, right) {
                Ok(value) => Ok(value),
                Err(CheckEvalError::Missing) => {
                    Err(fail(call, &site, Code::InvalidConditionState, Some(bit)))
                }
                Err(CheckEvalError::Arithmetic) => {
                    Err(fail(call, &site, Code::ArithmeticOverflow, Some(bit)))
                }
            }
        }
        CheckOperand::SignedArithmetic { op, left, right } => {
            let left = encode_check_operand_charged(call, site, left, values, bit, None)?;
            let right = encode_check_operand_charged(call, site, right, values, bit, None)?;
            match apply_signed_arithmetic(*op, left, right) {
                Ok(value) => Ok(value),
                Err(CheckEvalError::Missing) => {
                    Err(fail(call, &site, Code::InvalidConditionState, Some(bit)))
                }
                Err(CheckEvalError::Arithmetic) => {
                    Err(fail(call, &site, Code::ArithmeticOverflow, Some(bit)))
                }
            }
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
            if encode_bool_expr(call, site, condition, values, bit)? {
                encode_check_operand_charged(call, site, then_branch, values, bit, None)
            } else {
                encode_check_operand_charged(call, site, else_branch, values, bit, None)
            }
        }
    }
}

fn compare_check_test(test: &CheckTest, left: u64, right: u64) -> bool {
    match (test.signed, test.comparison) {
        (true, ComparisonOp::Eq) => left as i64 == right as i64,
        (true, ComparisonOp::Lt) => (left as i64) < (right as i64),
        (false, ComparisonOp::Eq) => left == right,
        (false, ComparisonOp::Lt) => left < right,
    }
}

fn eval_decode_test<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    frame: &Frame<'root>,
    site: EventSite<'p>,
    test: &CheckTest,
    fields: &dyn CheckFields,
) -> Result<bool, ExecError> {
    if test_has_operand_if(test)
        || test_has_operand_peek(test)
        || test_has_operand_remaining(test)
        || test_has_operand_match(test)
    {
        charge_eval_steps(call, site, 1)?;
        let left_thresholds = match_thresholds(&test.left, &test.right, test);
        let right_thresholds = match_thresholds(&test.right, &test.left, test);
        let left = decode_check_operand_charged(
            call,
            frame,
            site,
            &test.left,
            fields,
            (!left_thresholds.is_empty()).then_some(left_thresholds.as_slice()),
        )?;
        let right = decode_check_operand_charged(
            call,
            frame,
            site,
            &test.right,
            fields,
            (!right_thresholds.is_empty()).then_some(right_thresholds.as_slice()),
        )?;
        return Ok(compare_check_test(test, left, right));
    }
    charge_check_test(call, site, test)?;
    match decode_check_test(test, fields) {
        Ok(passed) => Ok(passed),
        Err(CheckEvalError::Missing) => Err(fail(
            call,
            &site,
            Code::InvalidConditionState,
            Some(call.cursor_pos()),
        )),
        Err(CheckEvalError::Arithmetic) => Err(fail(
            call,
            &site,
            Code::ArithmeticOverflow,
            Some(call.cursor_pos()),
        )),
    }
}

fn eval_encode_test<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: EventSite<'p>,
    test: &CheckTest,
    values: &dyn CheckFields,
    bit: BitOffset,
) -> Result<bool, ExecError> {
    if test_has_operand_if(test) || test_has_operand_match(test) {
        charge_eval_steps(call, site, 1)?;
        let left_thresholds = match_thresholds(&test.left, &test.right, test);
        let right_thresholds = match_thresholds(&test.right, &test.left, test);
        let left = encode_check_operand_charged(
            call,
            site,
            &test.left,
            values,
            bit,
            (!left_thresholds.is_empty()).then_some(left_thresholds.as_slice()),
        )?;
        let right = encode_check_operand_charged(
            call,
            site,
            &test.right,
            values,
            bit,
            (!right_thresholds.is_empty()).then_some(right_thresholds.as_slice()),
        )?;
        return Ok(compare_check_test(test, left, right));
    }
    charge_check_test(call, site, test)?;
    match encode_check_test(test, values) {
        Ok(passed) => Ok(passed),
        Err(CheckEvalError::Missing) => {
            Err(fail(call, &site, Code::InvalidConditionState, Some(bit)))
        }
        Err(CheckEvalError::Arithmetic) => {
            Err(fail(call, &site, Code::ArithmeticOverflow, Some(bit)))
        }
    }
}

fn repeat_window_bits(
    items: &[Value],
    spec: &RepeatedScalarSpec,
    start_index: u64,
    marker_width: u64,
    marker_value: u64,
) -> Option<u64> {
    let total_item_bits = u64::try_from(items.len())
        .ok()?
        .checked_mul(spec.element.width)?;
    let start_bit = start_index.checked_mul(spec.element.width)?;
    let mut window = 0u64;
    for offset in 0..marker_width {
        let bit = start_bit.checked_add(offset)?;
        let value_bit = if bit < total_item_bits {
            let index = usize::try_from(bit / spec.element.width).ok()?;
            let within = bit % spec.element.width;
            let raw = encode_raw(&spec.element, items.get(index)?)?;
            (raw >> (spec.element.width - 1 - within)) & 1
        } else {
            let marker_bit = bit - total_item_bits;
            if marker_bit >= marker_width {
                return None;
            }
            (marker_value >> (marker_width - 1 - marker_bit)) & 1
        };
        window = (window << 1) | value_bit;
    }
    Some(window)
}

fn decode_guard_expr<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    frame: &Frame<'root>,
    site: EventSite<'p>,
    expr: &GuardExpr,
    fields: &FieldMap,
) -> Result<bool, ExecError> {
    match expr {
        GuardExpr::Comparison(test) => {
            let passed = eval_decode_test(call, frame, site, test, fields)?;
            Ok(passed)
        }
        GuardExpr::General(expr) => decode_bool_expr(call, frame, site, expr, fields),
        GuardExpr::Or(tests) => {
            for test in tests {
                let passed = eval_decode_test(call, frame, site, test, fields)?;
                if passed {
                    return Ok(true);
                }
            }
            Ok(false)
        }
        GuardExpr::And(tests) => {
            for test in tests {
                let passed = eval_decode_test(call, frame, site, test, fields)?;
                if !passed {
                    return Ok(false);
                }
            }
            Ok(true)
        }
        GuardExpr::Not(test) => {
            let passed = eval_decode_test(call, frame, site, test, fields)?;
            Ok(!passed)
        }
    }
}

fn encode_guard_expr<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: EventSite<'p>,
    expr: &GuardExpr,
    values: &dyn CheckFields,
    bit: BitOffset,
) -> Result<bool, ExecError> {
    match expr {
        GuardExpr::Comparison(test) => {
            let passed = eval_encode_test(call, site, test, values, bit)?;
            Ok(passed)
        }
        GuardExpr::General(expr) => encode_bool_expr(call, site, expr, values, bit),
        GuardExpr::Or(tests) => {
            for test in tests {
                let passed = eval_encode_test(call, site, test, values, bit)?;
                if passed {
                    return Ok(true);
                }
            }
            Ok(false)
        }
        GuardExpr::And(tests) => {
            for test in tests {
                let passed = eval_encode_test(call, site, test, values, bit)?;
                if !passed {
                    return Ok(false);
                }
            }
            Ok(true)
        }
        GuardExpr::Not(test) => {
            let passed = eval_encode_test(call, site, test, values, bit)?;
            Ok(!passed)
        }
    }
}

fn decode_check_test(test: &CheckTest, fields: &dyn CheckFields) -> Result<bool, CheckEvalError> {
    let left = decode_check_operand(&test.left, fields)?;
    let right = decode_check_operand(&test.right, fields)?;
    Ok(compare_check_test(test, left, right))
}

fn decode_bool_expr_value(
    expr: &BoolExpr,
    fields: &dyn CheckFields,
) -> Result<bool, CheckEvalError> {
    match expr {
        BoolExpr::Comparison(test) => decode_check_test(test, fields),
        BoolExpr::Present(field) => Ok(decode_check_present(*field, fields)),
        BoolExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            if decode_bool_expr_value(condition, fields)? {
                decode_bool_expr_value(then_branch, fields)
            } else {
                decode_bool_expr_value(else_branch, fields)
            }
        }
        BoolExpr::Or(children) => {
            for child in children {
                if decode_bool_expr_value(child, fields)? {
                    return Ok(true);
                }
            }
            Ok(false)
        }
        BoolExpr::And(children) => {
            for child in children {
                if !decode_bool_expr_value(child, fields)? {
                    return Ok(false);
                }
            }
            Ok(true)
        }
        BoolExpr::Not(child) => Ok(!decode_bool_expr_value(child, fields)?),
    }
}

fn decode_bool_expr<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    frame: &Frame<'root>,
    site: EventSite<'p>,
    expr: &BoolExpr,
    fields: &dyn CheckFields,
) -> Result<bool, ExecError> {
    match expr {
        BoolExpr::Comparison(test) => {
            let passed = eval_decode_test(call, frame, site, test, fields)?;
            Ok(passed)
        }
        BoolExpr::Present(field) => {
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            Ok(decode_check_present(*field, fields))
        }
        BoolExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            if decode_bool_expr(call, frame, site, condition, fields)? {
                decode_bool_expr(call, frame, site, then_branch, fields)
            } else {
                decode_bool_expr(call, frame, site, else_branch, fields)
            }
        }
        BoolExpr::Or(children) => {
            for child in children {
                if decode_bool_expr(call, frame, site, child, fields)? {
                    return Ok(true);
                }
            }
            Ok(false)
        }
        BoolExpr::And(children) => {
            for child in children {
                if !decode_bool_expr(call, frame, site, child, fields)? {
                    return Ok(false);
                }
            }
            Ok(true)
        }
        BoolExpr::Not(child) => Ok(!decode_bool_expr(call, frame, site, child, fields)?),
    }
}

fn encode_bool_expr<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: EventSite<'p>,
    expr: &BoolExpr,
    values: &dyn CheckFields,
    bit: BitOffset,
) -> Result<bool, ExecError> {
    match expr {
        BoolExpr::Comparison(test) => {
            let passed = eval_encode_test(call, site, test, values, bit)?;
            Ok(passed)
        }
        BoolExpr::Present(field) => {
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            Ok(encode_check_present(*field, values))
        }
        BoolExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            if encode_bool_expr(call, site, condition, values, bit)? {
                encode_bool_expr(call, site, then_branch, values, bit)
            } else {
                encode_bool_expr(call, site, else_branch, values, bit)
            }
        }
        BoolExpr::Or(children) => {
            for child in children {
                if encode_bool_expr(call, site, child, values, bit)? {
                    return Ok(true);
                }
            }
            Ok(false)
        }
        BoolExpr::And(children) => {
            for child in children {
                if !encode_bool_expr(call, site, child, values, bit)? {
                    return Ok(false);
                }
            }
            Ok(true)
        }
        BoolExpr::Not(child) => Ok(!encode_bool_expr(call, site, child, values, bit)?),
    }
}

fn encode_check_test(test: &CheckTest, values: &dyn CheckFields) -> Result<bool, CheckEvalError> {
    let left = encode_check_operand(&test.left, values)?;
    let right = encode_check_operand(&test.right, values)?;
    Ok(compare_check_test(test, left, right))
}

fn encode_bool_expr_value(
    expr: &BoolExpr,
    values: &dyn CheckFields,
) -> Result<bool, CheckEvalError> {
    match expr {
        BoolExpr::Comparison(test) => encode_check_test(test, values),
        BoolExpr::Present(field) => Ok(encode_check_present(*field, values)),
        BoolExpr::If {
            condition,
            then_branch,
            else_branch,
        } => {
            if encode_bool_expr_value(condition, values)? {
                encode_bool_expr_value(then_branch, values)
            } else {
                encode_bool_expr_value(else_branch, values)
            }
        }
        BoolExpr::Or(children) => {
            for child in children {
                if encode_bool_expr_value(child, values)? {
                    return Ok(true);
                }
            }
            Ok(false)
        }
        BoolExpr::And(children) => {
            for child in children {
                if !encode_bool_expr_value(child, values)? {
                    return Ok(false);
                }
            }
            Ok(true)
        }
        BoolExpr::Not(child) => Ok(!encode_bool_expr_value(child, values)?),
    }
}

fn check_site<'p>(plan: &'p ProfilePlan, check: &'p ExitCheck, event: u64) -> EventSite<'p> {
    EventSite {
        owner: plan.identity.root.as_str(),
        use_site: UseSite {
            root: plan.identity.root.as_str(),
            path: check.path.as_str(),
        },
        path: check.path.as_str(),
        rule: Some(check.id.as_str()),
        physical_ordinal: None,
        event_ordinal: Some(event),
        row: None,
        test_ordinal: None,
        phase: Phase::Execute,
    }
}

fn apply_arithmetic(op: ArithmeticOp, left: u64, right: u64) -> Result<u64, CheckEvalError> {
    match op {
        ArithmeticOp::Add => left.checked_add(right).ok_or(CheckEvalError::Arithmetic),
        ArithmeticOp::Sub => left.checked_sub(right).ok_or(CheckEvalError::Arithmetic),
        ArithmeticOp::Mul => left.checked_mul(right).ok_or(CheckEvalError::Arithmetic),
        ArithmeticOp::DivExact => {
            if right == 0 || !left.is_multiple_of(right) {
                Err(CheckEvalError::Arithmetic)
            } else {
                Ok(left / right)
            }
        }
        ArithmeticOp::Mask => Ok(left & right),
    }
}

fn apply_signed_arithmetic(op: ArithmeticOp, left: u64, right: u64) -> Result<u64, CheckEvalError> {
    let left = left as i64;
    let right = right as i64;
    let result = match op {
        ArithmeticOp::Add => left.checked_add(right),
        ArithmeticOp::Sub => left.checked_sub(right),
        ArithmeticOp::Mul => left.checked_mul(right),
        ArithmeticOp::DivExact => {
            if right == 0 {
                None
            } else {
                let remainder = left.checked_rem(right).ok_or(CheckEvalError::Arithmetic)?;
                if remainder != 0 {
                    None
                } else {
                    left.checked_div(right)
                }
            }
        }
        ArithmeticOp::Mask => {
            return Err(CheckEvalError::Arithmetic);
        }
    };
    result
        .map(|value| value as u64)
        .ok_or(CheckEvalError::Arithmetic)
}

fn decode_check_operand(
    operand: &CheckOperand,
    fields: &dyn CheckFields,
) -> Result<u64, CheckEvalError> {
    match operand {
        CheckOperand::Field(spec) => match fields.check_value(spec.field) {
            Some(Value::UInt { width, value }) if u64::from(*width) == spec.width => Ok(*value),
            _ => Err(CheckEvalError::Missing),
        },
        CheckOperand::BooleanField(spec) => match fields.check_value(spec.field) {
            Some(Value::Bool(value)) => Ok(u64::from(*value)),
            _ => Err(CheckEvalError::Missing),
        },
        CheckOperand::Boolean(value) => Ok(u64::from(*value)),
        CheckOperand::SignedField(spec) => match fields.check_value(spec.field) {
            Some(Value::SInt { width, value }) if u64::from(*width) == spec.width => {
                Ok(*value as u64)
            }
            _ => Err(CheckEvalError::Missing),
        },
        CheckOperand::Signed(value) => Ok(*value as u64),
        CheckOperand::EnumField(spec) => match fields.check_value(spec.field) {
            Some(Value::Enum { enum_id, number }) if Some(*enum_id) == spec.enum_id => spec
                .enum_values
                .iter()
                .find(|entry| entry.number == *number)
                .map(|entry| entry.code)
                .ok_or(CheckEvalError::Missing),
            _ => Err(CheckEvalError::Missing),
        },
        CheckOperand::Unsigned(value) => Ok(*value),
        CheckOperand::Peek { .. } | CheckOperand::RemainingBits => Err(CheckEvalError::Missing),
        CheckOperand::Match(spec) => {
            let mut count = 0u64;
            visit_match_items(fields, &spec.path, spec.absent_empty, &mut |item_fields| {
                if decode_bool_expr_value(&spec.test, item_fields)? {
                    count = count.saturating_add(1).min(spec.cap);
                }
                Ok(())
            })
            .map_err(|error| match error {
                MatchWalkError::Path(error) | MatchWalkError::Visit(error) => error,
            })?;
            Ok(count)
        }
        CheckOperand::Arithmetic { op, left, right } => {
            let left = decode_check_operand(left, fields)?;
            let right = decode_check_operand(right, fields)?;
            apply_arithmetic(*op, left, right)
        }
        CheckOperand::SignedArithmetic { op, left, right } => {
            let left = decode_check_operand(left, fields)?;
            let right = decode_check_operand(right, fields)?;
            apply_signed_arithmetic(*op, left, right)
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
            if decode_bool_expr_value(condition, fields)? {
                decode_check_operand(then_branch, fields)
            } else {
                decode_check_operand(else_branch, fields)
            }
        }
    }
}

fn encode_check_operand(
    operand: &CheckOperand,
    values: &dyn CheckFields,
) -> Result<u64, CheckEvalError> {
    match operand {
        CheckOperand::Field(spec) => match values.check_value(spec.field) {
            Some(Value::UInt { width, value }) if u64::from(*width) == spec.width => Ok(*value),
            _ => Err(CheckEvalError::Missing),
        },
        CheckOperand::BooleanField(spec) => match values.check_value(spec.field) {
            Some(Value::Bool(value)) => Ok(u64::from(*value)),
            _ => Err(CheckEvalError::Missing),
        },
        CheckOperand::Boolean(value) => Ok(u64::from(*value)),
        CheckOperand::SignedField(spec) => match values.check_value(spec.field) {
            Some(Value::SInt { width, value }) if u64::from(*width) == spec.width => {
                Ok(*value as u64)
            }
            _ => Err(CheckEvalError::Missing),
        },
        CheckOperand::Signed(value) => Ok(*value as u64),
        CheckOperand::EnumField(spec) => match values.check_value(spec.field) {
            Some(Value::Enum { enum_id, number }) if Some(*enum_id) == spec.enum_id => spec
                .enum_values
                .iter()
                .find(|entry| entry.number == *number)
                .map(|entry| entry.code)
                .ok_or(CheckEvalError::Missing),
            _ => Err(CheckEvalError::Missing),
        },
        CheckOperand::Unsigned(value) => Ok(*value),
        CheckOperand::Peek { .. } | CheckOperand::RemainingBits => Err(CheckEvalError::Missing),
        CheckOperand::Match(spec) => {
            let mut count = 0u64;
            visit_match_items(values, &spec.path, spec.absent_empty, &mut |item_fields| {
                if encode_bool_expr_value(&spec.test, item_fields)? {
                    count = count.saturating_add(1).min(spec.cap);
                }
                Ok(())
            })
            .map_err(|error| match error {
                MatchWalkError::Path(error) | MatchWalkError::Visit(error) => error,
            })?;
            Ok(count)
        }
        CheckOperand::Arithmetic { op, left, right } => {
            let left = encode_check_operand(left, values)?;
            let right = encode_check_operand(right, values)?;
            apply_arithmetic(*op, left, right)
        }
        CheckOperand::SignedArithmetic { op, left, right } => {
            let left = encode_check_operand(left, values)?;
            let right = encode_check_operand(right, values)?;
            apply_signed_arithmetic(*op, left, right)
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
            if encode_bool_expr_value(condition, values)? {
                encode_check_operand(then_branch, values)
            } else {
                encode_check_operand(else_branch, values)
            }
        }
    }
}

fn table_selector_steps(selectors: &[TableSelector]) -> u64 {
    selectors
        .iter()
        .filter(|selector| {
            matches!(
                selector,
                TableSelector::Field(_)
                    | TableSelector::EnumField(_)
                    | TableSelector::BooleanField(_)
                    | TableSelector::SignedField(_)
                    | TableSelector::Peek { .. }
            )
        })
        .count() as u64
}

fn decode_one_table_selector(column: &TableSelector, fields: &FieldMap) -> Option<(u64, u64)> {
    match column {
        TableSelector::Field(spec) => {
            let value = match fields.get(spec.field) {
                Some(Presence::Present(Value::UInt { width, value }))
                    if u64::from(*width) == spec.width =>
                {
                    *value
                }
                _ => return None,
            };
            Some((value, spec.width))
        }
        TableSelector::EnumField(spec) => {
            let value = match fields.get(spec.field) {
                Some(Presence::Present(Value::Enum { enum_id, number }))
                    if Some(*enum_id) == spec.enum_id =>
                {
                    spec.enum_values
                        .iter()
                        .find(|entry| entry.number == *number)?
                        .code
                }
                _ => return None,
            };
            Some((value, spec.width))
        }
        TableSelector::BooleanField(spec) => {
            let value = match fields.get(spec.field) {
                Some(Presence::Present(Value::Bool(value))) => u64::from(*value),
                _ => return None,
            };
            Some((value, spec.width))
        }
        TableSelector::SignedField(spec) => {
            let value = match fields.get(spec.field) {
                Some(Presence::Present(Value::SInt { width, value }))
                    if u64::from(*width) == spec.width =>
                {
                    u64::try_from(*value).ok()?
                }
                _ => return None,
            };
            Some((value, spec.width))
        }
        TableSelector::Constant { value, width } => Some((*value, *width)),
        TableSelector::Peek { .. } => None,
    }
}

fn decode_table_selector<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    frame: &Frame<'root>,
    site: EventSite<'p>,
    selectors: &[TableSelector],
    fields: &FieldMap,
) -> Result<Option<u64>, ExecError> {
    let mut selector = 0u64;
    for column in selectors {
        let (value, width) = match column {
            TableSelector::Peek { offset, width } => {
                match call.peek_relative(frame, site, *offset, *width) {
                    Ok(value) => (value, *width),
                    Err(diagnostic) => {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                }
            }
            _ => {
                let Some(value) = decode_one_table_selector(column, fields) else {
                    return Ok(None);
                };
                value
            }
        };
        selector = if width == 64 {
            value
        } else {
            (selector << width) | value
        };
    }
    Ok(Some(selector))
}

fn encode_table_selector(selectors: &[TableSelector], values: &dyn CheckFields) -> Option<u64> {
    let mut selector = 0u64;
    for column in selectors {
        let (value, width) = match column {
            TableSelector::Field(spec) => {
                let value = match values.check_value(spec.field) {
                    Some(Value::UInt { width, value }) if u64::from(*width) == spec.width => *value,
                    _ => return None,
                };
                (value, spec.width)
            }
            TableSelector::EnumField(spec) => {
                let value = match values.check_value(spec.field) {
                    Some(Value::Enum { enum_id, number }) if Some(*enum_id) == spec.enum_id => {
                        spec.enum_values
                            .iter()
                            .find(|entry| entry.number == *number)?
                            .code
                    }
                    _ => return None,
                };
                (value, spec.width)
            }
            TableSelector::BooleanField(spec) => {
                let value = match values.check_value(spec.field) {
                    Some(Value::Bool(value)) => u64::from(*value),
                    _ => return None,
                };
                (value, spec.width)
            }
            TableSelector::SignedField(spec) => {
                let value = match values.check_value(spec.field) {
                    Some(Value::SInt { width, value }) if u64::from(*width) == spec.width => {
                        u64::try_from(*value).ok()?
                    }
                    _ => return None,
                };
                (value, spec.width)
            }
            TableSelector::Peek { .. } => return None,
            TableSelector::Constant { value, width } => (*value, *width),
        };
        selector = if width == 64 {
            value
        } else {
            (selector << width) | value
        };
    }
    Some(selector)
}

fn decode_repeated_items(field: FieldId, fields: &FieldMap) -> Option<&[Value]> {
    match fields.get(field) {
        Some(Presence::Present(Value::Repeated {
            field: actual,
            items,
        })) if *actual == field => Some(items.as_slice()),
        _ => None,
    }
}

fn encode_repeated_items(field: FieldId, values: &dyn CheckFields) -> Option<&[Value]> {
    match values.check_value(field) {
        Some(Value::Repeated {
            field: actual,
            items,
        }) if *actual == field => Some(items.as_slice()),
        _ => None,
    }
}

#[allow(clippy::too_many_arguments)]
fn check_ordered_keys<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: EventSite<'p>,
    items: Option<&[Value]>,
    width: u64,
    a: u64,
    b: u64,
    adjacent: bool,
    enum_values: &[crate::ir::EnumWireValue],
    _physical: bool,
    bit: BitOffset,
) -> Result<(), ExecError> {
    if let Err(diagnostic) = call.charge_steps(site, 1) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    let Some(items) = items else {
        return Err(fail(call, &site, Code::InvalidConditionState, Some(bit)));
    };
    let mut pending = false;
    for item in items {
        if let Err(diagnostic) = call.charge_steps(site, 1) {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
        let key = match item {
            Value::UInt {
                width: actual,
                value,
            } if u64::from(*actual) == width => Some(*value),
            Value::Bool(value) if width == 1 => Some(u64::from(*value)),
            Value::Enum { number, .. } => {
                match enum_values.iter().find(|entry| entry.number == *number) {
                    Some(entry) => Some(entry.code),
                    None => return Err(fail(call, &site, Code::InvalidConditionState, Some(bit))),
                }
            }
            _ => return Err(fail(call, &site, Code::InvalidConditionState, Some(bit))),
        };
        if adjacent {
            if pending {
                if key == Some(b) {
                    pending = false;
                } else {
                    return Err(fail(call, &site, Code::InvalidConditionState, Some(bit)));
                }
            } else if key == Some(b) {
                return Err(fail(call, &site, Code::InvalidConditionState, Some(bit)));
            } else if key == Some(a) {
                pending = true;
            }
        } else if pending {
            if key == Some(b) {
                pending = false;
            } else {
                return Err(fail(call, &site, Code::InvalidConditionState, Some(bit)));
            }
        } else if key == Some(a) {
            pending = true;
        }
    }
    if pending {
        return Err(fail(call, &site, Code::InvalidConditionState, Some(bit)));
    }
    Ok(())
}

fn node_site<'p>(plan: &'p ProfilePlan, node: NodeId, event: u64) -> EventSite<'p> {
    match &plan.nodes[node.0 as usize] {
        PlanNode::Primitive(spec) => field_site(plan, spec, event),
        PlanNode::PaddingBits { .. } => root_site(plan, event),
        PlanNode::AtomicGroup { members, .. } => members
            .first()
            .map(|spec| field_site(plan, spec, event))
            .unwrap_or_else(|| root_site(plan, event)),
        PlanNode::Octets(spec) => named_site(plan, &spec.name, event),
        PlanNode::RestOctets(spec) => named_site(plan, &spec.name, event),
        PlanNode::Bits(spec) => named_site(plan, &spec.name, event),
        PlanNode::PrefixedOctets(spec) => named_site(plan, &spec.name, event),
        PlanNode::LengthOctets(spec) => named_site(plan, &spec.name, event),
        PlanNode::MessageCall { full_name, .. } => named_site(plan, full_name, event),
        PlanNode::Delegate { name, .. } => named_site(plan, name, event),
        PlanNode::LengthMessageCall { full_name, .. } => named_site(plan, full_name, event),
        PlanNode::PrefixedMessageCall { full_name, .. } => named_site(plan, full_name, event),
        PlanNode::SpanAssert { carrier, .. } => field_site(plan, carrier, event),
        PlanNode::ScalarSpanAssert { carrier, .. } => field_site(plan, carrier, event),
        PlanNode::InlineChoice(spec) => spec
            .arms
            .first()
            .map(|arm| field_site(plan, &arm.spec, event))
            .unwrap_or_else(|| root_site(plan, event)),
        PlanNode::TableChoice(spec) => named_site(plan, &spec.selector_name, event),
        PlanNode::EntryDispatch(_) => root_site(plan, event),
        PlanNode::GuardedScalar { spec, .. } => field_site(plan, spec, event),
        PlanNode::GuardedNode { child, .. } => node_site(plan, *child, event),
        PlanNode::AtBit { child, .. } => node_site(plan, *child, event),
        PlanNode::RepeatedScalar(spec) => named_site(plan, &spec.name, event),
        PlanNode::RepeatedMessage { name, .. } => named_site(plan, name, event),
        PlanNode::RepeatedPrefixedMessage { name, .. } => named_site(plan, name, event),
        PlanNode::Sequence { .. } => root_site(plan, event),
    }
}

fn next_event(event: &mut u64) -> u64 {
    let value = *event;
    *event = event.wrapping_add(1);
    value
}

fn constraint_allows(spec: &crate::ir::PrimitiveSpec, value: &Value) -> bool {
    match &spec.constraint {
        None => true,
        Some(ScalarConstraint::Unsigned { min, max }) => match value {
            Value::UInt { value, .. } => value >= min && value <= max,
            _ => false,
        },
        Some(ScalarConstraint::Signed { min, max }) => match value {
            Value::SInt { value, .. } => value >= min && value <= max,
            _ => false,
        },
        Some(ScalarConstraint::Boolean { value: expected }) => match value {
            Value::Bool(value) => value == expected,
            _ => false,
        },
    }
}

fn value_from_raw(spec: &crate::ir::PrimitiveSpec, raw: u64) -> Option<Value> {
    let width = u32::try_from(spec.width).ok()?;
    let value = match spec.primitive {
        PrimitiveType::Unsigned => Value::uint(width, raw)?,
        PrimitiveType::Boolean => {
            if spec.width == 1 {
                Value::boolean(raw != 0)
            } else {
                return None;
            }
        }
        PrimitiveType::Signed => {
            let value = if spec.width == 64 {
                raw as i64
            } else {
                let sign = 1u64 << (spec.width - 1);
                if raw & sign != 0 {
                    (raw as i64) - (1i64 << spec.width)
                } else {
                    raw as i64
                }
            };
            Value::sint(width, value)?
        }
        PrimitiveType::Enum => {
            let enum_id = spec.enum_id?;
            let entry = spec.enum_values.iter().find(|entry| entry.code == raw)?;
            Value::enum_number(enum_id, entry.number)
        }
    };
    constraint_allows(spec, &value).then_some(value)
}

enum PreparedTableArm<'a> {
    Scalar(u64),
    Octets(&'a [u8]),
    Bits(&'a [u8]),
    PrefixedOctets {
        bytes: &'a [u8],
        prefix_value: u64,
    },
    LengthOctets {
        bytes: &'a [u8],
        expected_length: u64,
    },
    RowBoundedOctets {
        bytes: &'a [u8],
    },
}

fn prepare_table_arm<'a>(arm: &TableArmSpec, value: &'a Value) -> Option<PreparedTableArm<'a>> {
    match arm {
        TableArmSpec::Scalar(spec) => Some(PreparedTableArm::Scalar(encode_raw(spec, value)?)),
        TableArmSpec::Octets(spec) => match value {
            Value::Bytes(bytes) if u64::try_from(bytes.len()).ok() == Some(spec.octets) => {
                Some(PreparedTableArm::Octets(bytes))
            }
            _ => None,
        },
        TableArmSpec::Bits(spec) => match value {
            Value::Bits { length, bytes }
                if *length == spec.length_bits
                    && u64::try_from(bytes.len()).ok() == Some(spec.octets) =>
            {
                let padding = spec.octets.checked_mul(8)?.checked_sub(spec.length_bits)?;
                if padding > 0 {
                    let mask = (1u8 << padding) - 1;
                    if bytes.last().is_some_and(|byte| byte & mask != 0) {
                        return None;
                    }
                }
                Some(PreparedTableArm::Bits(bytes))
            }
            _ => None,
        },
        TableArmSpec::PrefixedOctets(spec) => match value {
            Value::Bytes(bytes) => {
                let length = u64::try_from(bytes.len()).ok()?;
                let prefix_value = (spec.included_bits / 8).checked_add(length)?;
                let fits_prefix =
                    spec.prefix_bits == 64 || prefix_value < (1u64 << spec.prefix_bits);
                (fits_prefix && length >= spec.min_octets && length <= spec.max_octets).then_some(
                    PreparedTableArm::PrefixedOctets {
                        bytes,
                        prefix_value,
                    },
                )
            }
            _ => None,
        },
        TableArmSpec::Message { .. }
        | TableArmSpec::LengthMessage { .. }
        | TableArmSpec::PrefixedMessage { .. } => None,
        TableArmSpec::RowBoundedOctets(spec) => match value {
            Value::Bytes(bytes) => {
                let length = u64::try_from(bytes.len()).ok()?;
                (spec.min_octets..=spec.max_octets)
                    .contains(&length)
                    .then_some(PreparedTableArm::RowBoundedOctets { bytes })
            }
            _ => None,
        },
        TableArmSpec::LengthOctets(spec) => match value {
            Value::Bytes(bytes) => {
                let length = u64::try_from(bytes.len()).ok()?;
                if length < spec.min_octets || length > spec.max_octets {
                    return None;
                }
                let payload_bits = length.checked_mul(8)?;
                let total_bits = spec.included_bits.checked_add(payload_bits)?;
                let expected_length = if spec.unit_bits == 8 {
                    if total_bits % 8 != 0 {
                        return None;
                    }
                    total_bits / 8
                } else {
                    total_bits
                };
                Some(PreparedTableArm::LengthOctets {
                    bytes,
                    expected_length,
                })
            }
            _ => None,
        },
    }
}

fn encode_raw(spec: &crate::ir::PrimitiveSpec, value: &Value) -> Option<u64> {
    if !constraint_allows(spec, value) {
        return None;
    }
    encode_raw_width(spec, value)
}

fn encode_raw_width(spec: &crate::ir::PrimitiveSpec, value: &Value) -> Option<u64> {
    match (spec.primitive, value) {
        (PrimitiveType::Unsigned, Value::UInt { width, value })
            if u64::from(*width) == spec.width =>
        {
            if spec.width == 64 || *value < (1u64 << spec.width) {
                Some(*value)
            } else {
                None
            }
        }
        (PrimitiveType::Boolean, Value::Bool(value)) if spec.width == 1 => Some(u64::from(*value)),
        (PrimitiveType::Signed, Value::SInt { width, value })
            if u64::from(*width) == spec.width =>
        {
            if spec.width == 64 {
                Some(*value as u64)
            } else {
                let bound = 1i128 << (spec.width - 1);
                if i128::from(*value) < -bound || i128::from(*value) >= bound {
                    None
                } else {
                    Some((*value as u64) & ((1u64 << spec.width) - 1))
                }
            }
        }
        (PrimitiveType::Enum, Value::Enum { enum_id, number })
            if Some(*enum_id) == spec.enum_id =>
        {
            let entry = spec
                .enum_values
                .iter()
                .find(|entry| entry.number == *number)?;
            if spec.width == 64 || entry.code < (1u64 << spec.width) {
                Some(entry.code)
            } else {
                None
            }
        }
        _ => None,
    }
}

fn node_bits(plan: &ProfilePlan, node: NodeId) -> Option<u64> {
    match &plan.nodes[node.0 as usize] {
        PlanNode::Primitive(spec) => Some(spec.width),
        PlanNode::PaddingBits { bits, .. } => Some(*bits),
        PlanNode::AtomicGroup { width, .. } => Some(*width),
        PlanNode::Octets(spec) => spec.octets.checked_mul(8),
        PlanNode::RestOctets(spec) => spec.max_octets.checked_mul(8),
        PlanNode::Bits(spec) => spec.octets.checked_mul(8),
        PlanNode::PrefixedOctets(spec) => spec
            .max_octets
            .checked_mul(8)
            .and_then(|bits| spec.prefix_bits.checked_add(bits)),
        PlanNode::LengthOctets(spec) => spec.max_octets.checked_mul(8),
        PlanNode::MessageCall { region_bits, .. } => Some(*region_bits),
        PlanNode::Delegate { input_bits, .. } => Some(*input_bits),
        PlanNode::AtBit { child, .. } => node_bits(plan, *child),
        PlanNode::LengthMessageCall {
            region_bits,
            length_width,
            unit_bits,
            included_bits,
            ..
        } => match region_bits {
            Some(bits) => Some(*bits),
            None => {
                let max_units = if *length_width == 64 {
                    u64::MAX
                } else {
                    (1u64 << *length_width) - 1
                };
                max_units
                    .checked_mul(*unit_bits)
                    .and_then(|bits| bits.checked_sub(*included_bits))
            }
        },
        PlanNode::PrefixedMessageCall {
            prefix_bits,
            unit_bits,
            region_bits,
            included_bits,
            ..
        } => match region_bits {
            Some(bits) => prefix_bits.checked_add(*bits),
            None => {
                let max_units = if *prefix_bits == 64 {
                    u64::MAX
                } else {
                    (1u64 << *prefix_bits) - 1
                };
                let max_body = max_units
                    .checked_mul(*unit_bits)?
                    .checked_sub(*included_bits)?;
                prefix_bits.checked_add(max_body)
            }
        },
        PlanNode::SpanAssert { carrier, body } => carrier
            .width
            .checked_add(body.prefix_bits)?
            .checked_add(body.max_octets.checked_mul(8)?),
        PlanNode::ScalarSpanAssert {
            carrier,
            body,
            prefix_bits,
            ..
        } => carrier
            .width
            .checked_add(*prefix_bits)?
            .checked_add(body.width),
        PlanNode::InlineChoice(spec) => Some(spec.arm_width),
        PlanNode::TableChoice(spec) => {
            let mut row_bits = None;
            for row in &spec.rows {
                let Some(arm) = &row.spec else {
                    continue;
                };
                let bits = match row.frame_prefix_bits {
                    Some(frame_bits) => arm.width().checked_add(frame_bits)?,
                    None => arm.width(),
                };
                row_bits = Some(row_bits.map_or(bits, |current: u64| current.max(bits)));
            }
            match (spec.prefix_bits, row_bits) {
                (Some(prefix), Some(bits)) => prefix.checked_add(bits),
                (Some(prefix), None) => Some(prefix),
                (None, bits) => bits,
            }
        }
        PlanNode::GuardedScalar { spec, .. } => Some(spec.width),
        PlanNode::GuardedNode { child, .. } => node_bits(plan, *child),
        PlanNode::RepeatedMessage {
            termination,
            element_bits,
            max_physical,
            ..
        } => {
            let body = max_physical.checked_mul(*element_bits)?;
            match termination {
                RepeatTermination::CountPrefix { prefix_bits } => body.checked_add(*prefix_bits),
                _ => Some(body),
            }
        }
        PlanNode::RepeatedPrefixedMessage {
            prefix_bits,
            extra_bits,
            max_octets,
            max_physical,
            ..
        } => {
            let item_bits = prefix_bits
                .checked_add(max_octets.checked_mul(8)?)?
                .checked_add(*extra_bits)?;
            max_physical.checked_mul(item_bits)
        }
        PlanNode::RepeatedScalar(spec) => {
            let body = spec.max_physical.checked_mul(spec.element.width)?;
            match spec.termination {
                RepeatTermination::CountPrefix { prefix_bits } => body.checked_add(prefix_bits),
                RepeatTermination::FixedCount { count } => count.checked_mul(spec.element.width),
                RepeatTermination::FieldRef { .. } => Some(body),
                RepeatTermination::Marker {
                    width_bits,
                    parent: false,
                    ..
                } => body.checked_add(width_bits),
                RepeatTermination::Marker { parent: true, .. } => Some(body),
                RepeatTermination::End => Some(body),
            }
        }
        PlanNode::Sequence { children, .. } => {
            let mut total = 0u64;
            for child in children {
                total = total.checked_add(node_bits(plan, *child)?)?;
            }
            Some(total)
        }
        PlanNode::EntryDispatch(_) => None,
    }
}

fn fail<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: &EventSite<'p>,
    code: Code,
    bit: ErrorBit,
) -> ExecError {
    let diagnostic = call.fail(site, code, bit, None);
    let budget = call.budget();
    exec_error(&diagnostic, budget)
}

fn decode_table_variable_octets<'root, 'p>(
    arm: &TableArmSpec,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    arm_site: EventSite<'p>,
    start: BitPos,
    fields: &FieldMap,
) -> Result<Value, ExecError> {
    match arm {
        TableArmSpec::PrefixedOctets(spec) => {
            let prefix = match call.read_bits(frame, arm_site, spec.prefix_bits) {
                Ok(prefix) => prefix,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let total_bits = prefix
                .checked_mul(8)
                .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
            let payload_bits = total_bits
                .checked_sub(spec.included_bits)
                .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
            if payload_bits % 8 != 0 {
                return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
            }
            let length = payload_bits / 8;
            if length < spec.min_octets || length > spec.max_octets {
                return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
            }
            let bytes = match call.read_octets(frame, arm_site, length) {
                Ok(bytes) => bytes,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            Ok(Value::Bytes(bytes))
        }
        TableArmSpec::LengthOctets(spec) => {
            let length = match fields.get(spec.length_field) {
                Some(Presence::Present(Value::UInt { width, value }))
                    if u64::from(*width) == spec.length_width =>
                {
                    *value
                }
                Some(Presence::Present(Value::SInt { width, value }))
                    if u64::from(*width) == spec.length_width =>
                {
                    match u64::try_from(*value) {
                        Ok(value) => value,
                        Err(_) => {
                            return Err(fail(
                                call,
                                &arm_site,
                                Code::InvalidConditionState,
                                Some(start),
                            ));
                        }
                    }
                }
                _ => {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InvalidConditionState,
                        Some(start),
                    ));
                }
            };
            let total_bits = length
                .checked_mul(spec.unit_bits)
                .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
            let payload_bits = total_bits
                .checked_sub(spec.included_bits)
                .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
            if payload_bits % 8 != 0 {
                return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
            }
            let length = payload_bits / 8;
            if length < spec.min_octets || length > spec.max_octets {
                return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
            }
            let bytes = match call.read_octets(frame, arm_site, length) {
                Ok(bytes) => bytes,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            Ok(Value::Bytes(bytes))
        }
        TableArmSpec::RowBoundedOctets(spec) => {
            let remaining = frame
                .region()
                .end()
                .0
                .checked_sub(call.cursor_pos().0)
                .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
            if remaining % 8 != 0 {
                return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
            }
            let length = remaining / 8;
            if length < spec.min_octets || length > spec.max_octets {
                return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
            }
            let bytes = match call.read_octets(frame, arm_site, length) {
                Ok(bytes) => bytes,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            Ok(Value::Bytes(bytes))
        }
        _ => Err(fail(
            call,
            &arm_site,
            Code::InternalInvariantViolation,
            Some(start),
        )),
    }
}

fn table_row_skips_error(row: &crate::ir::TableChoiceArm, error: &ExecError) -> bool {
    if let Some(path) = &row.skip_on_range_path
        && error.code == Code::InvalidStructuredValue
        && error.path == *path
    {
        return true;
    }
    error.code == Code::InvalidConditionState && row.skip_on_check_paths.contains(&error.path)
}

#[allow(clippy::too_many_arguments)]
fn decode_row_framed_variable_octets<'p, 'root>(
    plan: &'p ProfilePlan,
    arm: &'p TableArmSpec,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    fields: &mut FieldMap,
    row_site: EventSite<'p>,
    frame_start: BitPos,
    octets: u64,
) -> Result<(), ExecError> {
    let region_bits = octets
        .checked_mul(8)
        .ok_or_else(|| fail(call, &row_site, Code::ArithmeticOverflow, Some(frame_start)))?;
    let body_start = call.cursor_pos();
    let end = body_start
        .0
        .checked_add(region_bits)
        .ok_or_else(|| fail(call, &row_site, Code::ArithmeticOverflow, Some(frame_start)))?;
    let Ok(region) = Region::new(body_start, BitPos(end)) else {
        return Err(fail(
            call,
            &row_site,
            Code::InvalidLength,
            Some(frame_start),
        ));
    };
    let arm_site = named_site(plan, arm.name(), next_event(event));
    if let Err(diagnostic) = call.charge_steps(arm_site, 1) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    let call_site = named_site(plan, arm.name(), next_event(event));
    let value = call.with_child_exec(
        frame,
        region,
        call_site,
        |state, child_frame| {
            decode_table_variable_octets(arm, state, child_frame, arm_site, body_start, fields)
        },
        |diagnostic, budget| exec_error(diagnostic, budget),
    )?;
    if call.cursor_pos().0 != end {
        return Err(fail(
            call,
            &arm_site,
            Code::InvalidLength,
            Some(frame_start),
        ));
    }
    fields.insert(arm.field(), Presence::Present(value));
    Ok(())
}

#[allow(clippy::too_many_arguments)]
fn encode_table_row_prefix<'p, 'root>(
    plan: &'p ProfilePlan,
    spec: &'p TableChoiceSpec,
    row: &'p TableChoiceArm,
    arm: &TableArmSpec,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    arm_start: u64,
    frame_bits: u64,
) -> Result<u64, ExecError> {
    let row_site = ruled_site(plan, &spec.selector_name, &row.row_id, next_event(event));
    if let Err(diagnostic) = call.charge_steps(row_site, 1) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    if !matches!(
        arm,
        TableArmSpec::PrefixedOctets(_)
            | TableArmSpec::LengthOctets(_)
            | TableArmSpec::RowBoundedOctets(_)
            | TableArmSpec::LengthMessage { .. }
            | TableArmSpec::PrefixedMessage { .. }
    ) {
        let octets = arm.width().checked_div(8).ok_or_else(|| {
            fail(
                call,
                &row_site,
                Code::InternalInvariantViolation,
                Some(BitOffset(arm_start)),
            )
        })?;
        if let Err(diagnostic) = call.write_bits(
            frame,
            row_site,
            frame.relative(arm_start),
            frame_bits,
            octets,
        ) {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
    }
    arm_start.checked_add(frame_bits).ok_or_else(|| {
        fail(
            call,
            &row_site,
            Code::ArithmeticOverflow,
            Some(BitOffset(arm_start)),
        )
    })
}

#[allow(clippy::too_many_arguments)]
fn write_deferred_row_prefix<'p, 'root>(
    plan: &'p ProfilePlan,
    spec: &'p TableChoiceSpec,
    row: &'p TableChoiceArm,
    arm_site: EventSite<'p>,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    arm_start: u64,
    arm_bits: u64,
    frame_bits: u64,
) -> Result<(), ExecError> {
    let row_prefix_start = arm_start.checked_sub(frame_bits).ok_or_else(|| {
        fail(
            call,
            &arm_site,
            Code::ArithmeticOverflow,
            Some(BitOffset(arm_start)),
        )
    })?;
    let octets = arm_bits
        .checked_div(8)
        .filter(|_| arm_bits % 8 == 0)
        .ok_or_else(|| {
            fail(
                call,
                &arm_site,
                Code::InvalidLength,
                Some(BitOffset(row_prefix_start)),
            )
        })?;
    if frame_bits < 64 && octets >= (1u64 << frame_bits) {
        return Err(fail(
            call,
            &arm_site,
            Code::InvalidLength,
            Some(BitOffset(row_prefix_start)),
        ));
    }
    let row_site = ruled_site(plan, &spec.selector_name, &row.row_id, next_event(event));
    if let Err(diagnostic) = call.write_bits(
        frame,
        row_site,
        frame.relative(row_prefix_start),
        frame_bits,
        octets,
    ) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    Ok(())
}

fn assert_at_bit<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    frame: &Frame<'root>,
    site: EventSite<'p>,
    at: Option<u64>,
) -> Result<(), ExecError> {
    let Some(at) = at else {
        return Ok(());
    };
    if let Err(diagnostic) = call.charge_steps(site, 1) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    let pos = call.cursor_pos();
    let relative = match frame.relative_position(pos) {
        Ok(value) => value,
        Err(error) => return Err(fail(call, &site, Code::OutOfRegion, error.bit)),
    };
    if relative != at {
        return Err(fail(call, &site, Code::OutOfRegion, Some(pos)));
    }
    Ok(())
}

fn assert_at_bit_offset<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: EventSite<'p>,
    offset: u64,
    at: Option<u64>,
) -> Result<(), ExecError> {
    let Some(at) = at else {
        return Ok(());
    };
    if let Err(diagnostic) = call.charge_steps(site, 1) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    if offset != at {
        return Err(fail(
            call,
            &site,
            Code::OutOfRegion,
            Some(BitOffset(offset)),
        ));
    }
    Ok(())
}

fn decode_rest_octets<'p, 'root>(
    plan: &'p ProfilePlan,
    spec: &'p RestOctetsSpec,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    fields: &mut FieldMap,
) -> Result<(), ExecError> {
    let site = named_site(plan, &spec.name, next_event(event));
    assert_at_bit(call, frame, site, spec.at_bit)?;
    let start = call.cursor_pos();
    let available = frame
        .region()
        .end()
        .0
        .checked_sub(start.0)
        .ok_or_else(|| fail(call, &site, Code::InvalidLength, Some(start)))?;
    let remaining = available
        .checked_sub(spec.reserve_bits)
        .ok_or_else(|| fail(call, &site, Code::InvalidLength, Some(start)))?;
    if !remaining.is_multiple_of(8) {
        return Err(fail(call, &site, Code::InvalidLength, Some(start)));
    }
    let length = remaining / 8;
    if length < spec.min_octets || length > spec.max_octets {
        return Err(fail(call, &site, Code::InvalidLength, Some(start)));
    }
    if let Err(diagnostic) = call.retain_payload_bytes(length, site) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    let bytes = match call.read_octets(frame, site, length) {
        Ok(bytes) => bytes,
        Err(diagnostic) => {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
    };
    fields.insert(spec.field, Presence::Present(Value::Bytes(bytes)));
    Ok(())
}

#[allow(clippy::too_many_arguments)]
fn encode_rest_octets<'p, 'root>(
    plan: &'p ProfilePlan,
    spec: &'p RestOctetsSpec,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    offset: &mut u64,
    values: &dyn CheckFields,
    consumed: &mut BTreeSet<FieldId>,
) -> Result<(), ExecError> {
    let site = named_site(plan, &spec.name, next_event(event));
    assert_at_bit_offset(call, site, *offset, spec.at_bit)?;
    let Some(value) = values.check_value(spec.field) else {
        return Err(fail(
            call,
            &site,
            Code::MissingRequiredField,
            Some(BitOffset(*offset)),
        ));
    };
    let Value::Bytes(bytes) = value else {
        return Err(fail(
            call,
            &site,
            Code::InvalidStructuredValue,
            Some(BitOffset(*offset)),
        ));
    };
    let length = u64::try_from(bytes.len())
        .ok()
        .ok_or_else(|| fail(call, &site, Code::InvalidLength, Some(BitOffset(*offset))))?;
    if length < spec.min_octets || length > spec.max_octets {
        return Err(fail(
            call,
            &site,
            Code::InvalidLength,
            Some(BitOffset(*offset)),
        ));
    }
    if call.is_measurement()
        && let Err(diagnostic) = call.retain_payload_bytes(length, site)
    {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    let body_bits = length.checked_mul(8).ok_or_else(|| {
        fail(
            call,
            &site,
            Code::ArithmeticOverflow,
            Some(BitOffset(*offset)),
        )
    })?;
    let required = body_bits.checked_add(spec.reserve_bits).ok_or_else(|| {
        fail(
            call,
            &site,
            Code::ArithmeticOverflow,
            Some(BitOffset(*offset)),
        )
    })?;
    let abs_start = frame
        .region()
        .start()
        .0
        .checked_add(*offset)
        .ok_or_else(|| {
            fail(
                call,
                &site,
                Code::ArithmeticOverflow,
                Some(BitOffset(*offset)),
            )
        })?;
    let available = frame
        .region()
        .end()
        .0
        .checked_sub(abs_start)
        .ok_or_else(|| fail(call, &site, Code::OutOfRegion, Some(BitOffset(*offset))))?;
    if available < required {
        return Err(fail(
            call,
            &site,
            Code::OutOfRegion,
            Some(BitOffset(*offset)),
        ));
    }
    if let Err(diagnostic) = call.write_octets(frame, site, frame.relative(*offset), bytes) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    consumed.insert(spec.field);
    *offset = offset.checked_add(body_bits).ok_or_else(|| {
        fail(
            call,
            &site,
            Code::ArithmeticOverflow,
            Some(BitOffset(*offset)),
        )
    })?;
    Ok(())
}

fn delegate_handoff_demand() -> Result<Demand, Dimension> {
    Demand::ZERO.add(Dimension::EvaluationSteps, 1)
}

fn delegate_child_hold(binding: &DelegateBinding) -> Result<Demand, Dimension> {
    let mut demand = Demand::ZERO;
    for dimension in Dimension::ALL {
        let amount = binding.limits.get(dimension);
        if amount > 0 {
            demand = demand.add(dimension, amount)?;
        }
    }
    Ok(demand)
}

fn delegate_peak_limits(binding: &DelegateBinding) -> Demand {
    let mut demand = Demand::ZERO;
    for dimension in [Dimension::MaxNestingDepth, Dimension::PeakLiveBytes] {
        let amount = binding.limits.get(dimension);
        if amount > 0 {
            demand = demand.add(dimension, amount).unwrap_or(demand);
        }
    }
    demand
}

fn delegate_verified_actual(
    binding: &DelegateBinding,
    reply: &crate::delegate::DelegateReply,
) -> Option<(Demand, Demand)> {
    let DelegateUsage::Verified {
        steps,
        allocated_bytes,
        peak_bytes,
    } = &reply.usage
    else {
        return None;
    };
    if *steps > binding.limits.get(Dimension::EvaluationSteps)
        || *allocated_bytes > binding.limits.get(Dimension::CumulativeAllocatedBytes)
        || *peak_bytes > binding.limits.get(Dimension::PeakLiveBytes)
    {
        return None;
    }
    let child = Demand::ZERO
        .add(Dimension::EvaluationSteps, *steps)
        .ok()?
        .add(Dimension::CumulativeAllocatedBytes, *allocated_bytes)
        .ok()?
        .add(Dimension::PeakLiveBytes, *peak_bytes)
        .ok()?;
    let actual = Demand::ZERO
        .add(Dimension::EvaluationSteps, 1)
        .ok()?
        .combine(child)
        .ok()?;
    let peak_release = Demand::ZERO
        .add(Dimension::PeakLiveBytes, *peak_bytes)
        .ok()?;
    Some((actual, peak_release))
}

fn fail_budget<'root, 'p>(
    call: &mut CallState<'root, 'p>,
    site: &EventSite<'p>,
    failure: BudgetFailure,
    bit: ErrorBit,
) -> ExecError {
    let diagnostic = call.fail(
        site,
        Code::ResourceExhausted,
        bit,
        Some(failure.dimension()),
    );
    let budget = call.budget();
    exec_error(&diagnostic, budget)
}

fn entry_error(plan: &ProfilePlan, code: Code, bit: ErrorBit, limits: Limits) -> ExecError {
    ExecError {
        code,
        dimension: None,
        bit,
        path: "profile.DISPATCH.ENTRY".to_string(),
        owner: plan.identity.root.clone(),
        operation: Operation::Encode,
        budget: Budget::new(limits),
    }
}

fn decode_entry_dispatch<'p, 'root>(
    plan: &'p ProfilePlan,
    spec: &'p PlanEntryDispatchSpec,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    fields: &mut FieldMap,
) -> Result<MessageId, ExecError> {
    let site = root_site(plan, next_event(event));
    let start = call.cursor_pos();
    if let Err(diagnostic) = call.charge_steps(site, table_selector_steps(&spec.selectors)) {
        let budget = call.budget();
        return Err(exec_error(&diagnostic, budget));
    }
    let Some(selector) = decode_table_selector(call, frame, site, &spec.selectors, fields)? else {
        return Err(fail(call, &site, Code::InvalidConditionState, Some(start)));
    };
    let mut selected = None;
    for row in &spec.rows {
        if row.otherwise {
            continue;
        }
        if let Err(diagnostic) = call.charge_steps(site, 1) {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
        if (selector & row.mask) == row.case {
            selected = Some(row);
            break;
        }
    }
    if selected.is_none() {
        selected = spec.rows.iter().find(|row| row.otherwise);
    }
    let Some(row) = selected else {
        return Err(fail(
            call,
            &site,
            Code::UnknownWireDiscriminator,
            Some(start),
        ));
    };
    if row.unsupported {
        return Err(fail(call, &site, Code::Unsupported, Some(start)));
    }
    if row.denied {
        return Err(fail(call, &site, Code::InvalidStructuredValue, Some(start)));
    }
    let Some(entry) = row.entry else {
        return Err(fail(call, &site, Code::InvalidStructuredValue, Some(start)));
    };
    let Some(node) = row.node else {
        return Err(fail(
            call,
            &site,
            Code::InternalInvariantViolation,
            Some(start),
        ));
    };
    decode_node(plan, node, call, frame, event, fields)?;
    Ok(entry)
}

fn select_entry_for_encode<'p>(
    plan: &'p ProfilePlan,
    spec: &'p PlanEntryDispatchSpec,
    input: &EncodeInput,
    limits: Limits,
) -> Result<&'p PlanEntryDispatchRow, ExecError> {
    let Some(entry) = input.entry else {
        return Err(entry_error(
            plan,
            Code::MissingRequiredField,
            Some(BitOffset(0)),
            limits,
        ));
    };
    let mut selected = None;
    for row in &spec.rows {
        if row.entry == Some(entry) {
            selected.get_or_insert(row);
        }
    }
    let Some(row) = selected else {
        return Err(entry_error(
            plan,
            Code::InvalidStructuredValue,
            Some(BitOffset(0)),
            limits,
        ));
    };
    if row.receive_only || row.unsupported || row.denied || row.node.is_none() {
        return Err(entry_error(
            plan,
            Code::InvalidStructuredValue,
            Some(BitOffset(0)),
            limits,
        ));
    }
    Ok(row)
}

fn peek_staged_bits(call: &CallState<'_, '_>, offset: u64, width: u64) -> Option<u64> {
    if width == 0 || width > 64 {
        return None;
    }
    let image = call.staged_output();
    let end = offset.checked_add(width)?;
    if end > call.output_extent_bits() {
        return None;
    }
    let mut value = 0u64;
    for bit in offset..end {
        let byte = *image.get(usize::try_from(bit / 8).ok()?)?;
        value = (value << 1) | u64::from((byte >> (7 - (bit % 8))) & 1);
    }
    Some(value)
}

fn check_entry_forward(
    plan: &ProfilePlan,
    spec: &PlanEntryDispatchSpec,
    row: &PlanEntryDispatchRow,
    call: &CallState<'_, '_>,
    limits: Limits,
) -> Result<(), ExecError> {
    let mut key = 0u64;
    for selector in &spec.selectors {
        let (value, width) = match selector {
            TableSelector::Constant { value, width } => (*value, *width),
            TableSelector::Peek { offset, width } => {
                let Some(value) = peek_staged_bits(call, *offset, *width) else {
                    return Err(entry_error(
                        plan,
                        Code::OutOfRegion,
                        Some(BitOffset(*offset)),
                        limits,
                    ));
                };
                (value, *width)
            }
            _ => {
                return Err(entry_error(
                    plan,
                    Code::InternalInvariantViolation,
                    Some(BitOffset(0)),
                    limits,
                ));
            }
        };
        key = if width == 64 {
            value
        } else {
            (key << width) | value
        };
    }
    let matched_alias = spec.rows.iter().any(|candidate| {
        candidate.entry == row.entry
            && candidate.node.is_some()
            && !candidate.receive_only
            && !candidate.unsupported
            && !candidate.denied
            && candidate.frame_prefix_bits == row.frame_prefix_bits
            && (candidate.otherwise
                || (!candidate.otherwise && (key & candidate.mask) == candidate.case))
    });
    if !matched_alias {
        return Err(entry_error(
            plan,
            Code::InvalidStructuredValue,
            Some(BitOffset(0)),
            limits,
        ));
    }
    Ok(())
}

fn delegate_value_matches(
    plan: &ProfilePlan,
    value_type: DelegateValueType,
    value: &Value,
    constraint: Option<&ScalarConstraint>,
) -> bool {
    let type_matches = match value_type {
        DelegateValueType::Message(message) => matches!(
            value,
            Value::Message {
                message_id: actual,
                ..
            } if *actual == message
        ),
        DelegateValueType::Bytes { length } => matches!(
            value,
            Value::Bytes(bytes)
                if u64::try_from(bytes.len()).ok() == Some(length)
        ),
        DelegateValueType::Scalar { primitive, width } => match primitive {
            PrimitiveType::Unsigned => matches!(
                value,
                Value::UInt {
                    width: actual,
                    ..
                } if u64::from(*actual) == width
            ),
            PrimitiveType::Signed => matches!(
                value,
                Value::SInt {
                    width: actual,
                    ..
                } if u64::from(*actual) == width
            ),
            _ => false,
        },
        DelegateValueType::Enum { enum_id, .. } => matches!(
            value,
            Value::Enum {
                enum_id: actual,
                number,
            } if *actual == enum_id
                && plan
                    .contract
                    .enum_by_id(enum_id)
                    .is_some_and(|definition| {
                        definition
                            .values
                            .iter()
                            .any(|(_, value)| i64::from(*value) == *number)
                    })
        ),
    };
    type_matches
        && match constraint {
            None => true,
            Some(ScalarConstraint::Unsigned { min, max }) => matches!(
                value,
                Value::UInt { value, .. } if *value >= *min && *value <= *max
            ),
            Some(ScalarConstraint::Signed { min, max }) => matches!(
                value,
                Value::SInt { value, .. } if *value >= *min && *value <= *max
            ),
            Some(ScalarConstraint::Boolean { value: expected }) => {
                matches!(value, Value::Bool(actual) if actual == expected)
            }
        }
}

#[allow(clippy::too_many_arguments)]
fn decode_delegate_node<'p, 'root>(
    plan: &'p ProfilePlan,
    field: FieldId,
    name: &'p str,
    delegate: &'p str,
    value_type: DelegateValueType,
    input_bits: u64,
    constraint: Option<&ScalarConstraint>,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    fields: &mut FieldMap,
) -> Result<(), ExecError> {
    let site = named_site(plan, name, next_event(event));
    let Some(binding) = plan.delegates.get(delegate) else {
        return Err(fail(
            call,
            &site,
            Code::InternalInvariantViolation,
            Some(call.cursor_pos()),
        ));
    };
    let octets = input_bits / 8;
    let start = call.cursor_pos();
    let input = match call.read_octets(frame, site, octets) {
        Ok(bytes) => bytes,
        Err(diagnostic) => {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
    };
    let handoff = delegate_handoff_demand()
        .map_err(|_| fail(call, &site, Code::ArithmeticOverflow, Some(start)))?;
    let child = delegate_child_hold(binding)
        .map_err(|_| fail(call, &site, Code::ArithmeticOverflow, Some(start)))?;
    let demand = handoff
        .combine(child)
        .map_err(|_| fail(call, &site, Code::ArithmeticOverflow, Some(start)))?;
    let reservation = match call.delegate_precharge(demand) {
        Ok(reservation) => reservation,
        Err(failure) => return Err(fail_budget(call, &site, failure, Some(start))),
    };
    let reply = match call.delegate_invoke(binding, DelegateRequest::Decode { input: &input }) {
        Some(reply) => reply,
        None => {
            let _ = call.delegate_release(reservation);
            return Err(fail(
                call,
                &site,
                Code::DelegateContractViolation,
                Some(start),
            ));
        }
    };
    let (actual, peak_release, usage_verified) = match delegate_verified_actual(binding, &reply) {
        Some((actual, peak)) => (actual, peak, true),
        None => (demand, delegate_peak_limits(binding), false),
    };
    if call.delegate_settle(reservation, actual).is_err() {
        return Err(fail(
            call,
            &site,
            Code::InternalInvariantViolation,
            Some(start),
        ));
    }
    if call.delegate_release_live(peak_release).is_err() {
        return Err(fail(
            call,
            &site,
            Code::InternalInvariantViolation,
            Some(start),
        ));
    }
    if !usage_verified {
        return Err(fail(
            call,
            &site,
            Code::DelegateContractViolation,
            Some(start),
        ));
    }
    match reply.outcome {
        DelegateOutcome::Decoded {
            value,
            consumed_octets,
        } => {
            if consumed_octets != octets {
                return Err(fail(
                    call,
                    &site,
                    Code::DelegateContractViolation,
                    Some(start),
                ));
            }
            if !delegate_value_matches(plan, value_type, &value, constraint) {
                return Err(fail(
                    call,
                    &site,
                    Code::DelegateContractViolation,
                    Some(start),
                ));
            }
            fields.insert(field, Presence::Present(value));
            Ok(())
        }
        DelegateOutcome::Error { child_error } => match binding.error_map.get(&child_error) {
            Some(code) => Err(fail(call, &site, *code, Some(start))),
            None => Err(fail(
                call,
                &site,
                Code::DelegateContractViolation,
                Some(start),
            )),
        },
        DelegateOutcome::Encoded { .. } => Err(fail(
            call,
            &site,
            Code::DelegateContractViolation,
            Some(start),
        )),
    }
}

#[allow(clippy::too_many_arguments)]
fn encode_delegate_node<'p, 'root>(
    plan: &'p ProfilePlan,
    field: FieldId,
    name: &'p str,
    delegate: &'p str,
    value_type: DelegateValueType,
    input_bits: u64,
    constraint: Option<&ScalarConstraint>,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    offset: &mut u64,
    values: &dyn CheckFields,
    consumed: &mut BTreeSet<FieldId>,
) -> Result<(), ExecError> {
    let site = named_site(plan, name, next_event(event));
    let Some(binding) = plan.delegates.get(delegate) else {
        return Err(fail(
            call,
            &site,
            Code::InternalInvariantViolation,
            Some(BitOffset(*offset)),
        ));
    };
    let Some(value) = values.check_value(field) else {
        return Err(fail(
            call,
            &site,
            Code::MissingRequiredField,
            Some(BitOffset(*offset)),
        ));
    };
    if !delegate_value_matches(plan, value_type, value, constraint) {
        return Err(fail(
            call,
            &site,
            Code::InvalidStructuredValue,
            Some(BitOffset(*offset)),
        ));
    }
    let octets = input_bits / 8;
    let start = *offset;
    let reply = if call.is_emission() {
        match call.delegate_invoke(binding, DelegateRequest::Encode { value }) {
            Some(reply) => reply,
            None => {
                return Err(fail(
                    call,
                    &site,
                    Code::DelegateContractViolation,
                    Some(BitOffset(start)),
                ));
            }
        }
    } else {
        let handoff = delegate_handoff_demand().map_err(|_| {
            fail(
                call,
                &site,
                Code::ArithmeticOverflow,
                Some(BitOffset(start)),
            )
        })?;
        let child = delegate_child_hold(binding).map_err(|_| {
            fail(
                call,
                &site,
                Code::ArithmeticOverflow,
                Some(BitOffset(start)),
            )
        })?;
        let demand = handoff.combine(child).map_err(|_| {
            fail(
                call,
                &site,
                Code::ArithmeticOverflow,
                Some(BitOffset(start)),
            )
        })?;
        let reservation = match call.delegate_precharge(demand) {
            Ok(reservation) => reservation,
            Err(failure) => return Err(fail_budget(call, &site, failure, Some(BitOffset(start)))),
        };
        let reply = match call.delegate_invoke(binding, DelegateRequest::Encode { value }) {
            Some(reply) => reply,
            None => {
                let _ = call.delegate_release(reservation);
                return Err(fail(
                    call,
                    &site,
                    Code::DelegateContractViolation,
                    Some(BitOffset(start)),
                ));
            }
        };
        let (actual, peak_release, usage_verified) = match delegate_verified_actual(binding, &reply)
        {
            Some((actual, peak)) => (actual, peak, true),
            None => (demand, delegate_peak_limits(binding), false),
        };
        if call.delegate_settle(reservation, actual).is_err() {
            return Err(fail(
                call,
                &site,
                Code::InternalInvariantViolation,
                Some(BitOffset(start)),
            ));
        }
        if call.delegate_release_live(peak_release).is_err() {
            return Err(fail(
                call,
                &site,
                Code::InternalInvariantViolation,
                Some(BitOffset(start)),
            ));
        }
        if !usage_verified {
            return Err(fail(
                call,
                &site,
                Code::DelegateContractViolation,
                Some(BitOffset(start)),
            ));
        }
        reply
    };
    match &reply.outcome {
        DelegateOutcome::Encoded { bytes } => {
            if bytes.len() as u64 != octets {
                return Err(fail(
                    call,
                    &site,
                    Code::DelegateContractViolation,
                    Some(BitOffset(start)),
                ));
            }
            if let Err(diagnostic) = call.write_octets(frame, site, frame.relative(start), bytes) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(field);
            *offset = start.checked_add(input_bits).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            Ok(())
        }
        DelegateOutcome::Error { child_error } => match binding.error_map.get(child_error) {
            Some(code) => Err(fail(call, &site, *code, Some(BitOffset(start)))),
            None => Err(fail(
                call,
                &site,
                Code::DelegateContractViolation,
                Some(BitOffset(start)),
            )),
        },
        DelegateOutcome::Decoded { .. } => Err(fail(
            call,
            &site,
            Code::DelegateContractViolation,
            Some(BitOffset(start)),
        )),
    }
}

fn decode_at_bit_node<'p, 'root>(
    plan: &'p ProfilePlan,
    at_bit: u64,
    child: NodeId,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    fields: &mut FieldMap,
) -> Result<(), ExecError> {
    let site = node_site(plan, child, next_event(event));
    assert_at_bit(call, frame, site, Some(at_bit))?;
    decode_node(plan, child, call, frame, event, fields)
}

#[allow(clippy::too_many_arguments)]
fn encode_at_bit_node<'p, 'root>(
    plan: &'p ProfilePlan,
    at_bit: u64,
    child: NodeId,
    call: &mut CallState<'root, 'p>,
    frame: &mut Frame<'root>,
    event: &mut u64,
    offset: &mut u64,
    values: &dyn CheckFields,
    consumed: &mut BTreeSet<FieldId>,
) -> Result<(), ExecError> {
    let site = node_site(plan, child, next_event(event));
    assert_at_bit_offset(call, site, *offset, Some(at_bit))?;
    encode_node(plan, child, call, frame, event, offset, values, consumed)
}

fn decode_node<'p, 'root>(
    plan: &'p ProfilePlan,
    node: NodeId,
    call: &mut CallState<'root, 'p>,
    frame: &mut crate::wire::Frame<'root>,
    event: &mut u64,
    fields: &mut FieldMap,
) -> Result<(), ExecError> {
    match &plan.nodes[node.0 as usize] {
        PlanNode::PrefixedMessageCall {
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
            body,
            ..
        } => {
            let site = named_site(plan, full_name, next_event(event));
            let prefix_start = call.cursor_pos();
            let length = match call.read_bits(frame, site, *prefix_bits) {
                Ok(length) => length,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let boundary_site = named_site(plan, full_name, next_event(event));
            if let Err(diagnostic) = call.charge_steps(boundary_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let Some(expected) = *length_units
                && length != expected
            {
                return Err(fail(
                    call,
                    &boundary_site,
                    Code::InvalidLength,
                    Some(prefix_start),
                ));
            }
            if min_units.is_some_and(|minimum| length < minimum)
                || max_units.is_some_and(|maximum| length > maximum)
            {
                return Err(fail(
                    call,
                    &boundary_site,
                    Code::InvalidLength,
                    Some(prefix_start),
                ));
            }
            let region_bits = match *region_bits {
                Some(bits) => bits,
                None => length
                    .checked_mul(*unit_bits)
                    .and_then(|bits| bits.checked_sub(*included_bits))
                    .ok_or_else(|| {
                        fail(
                            call,
                            &boundary_site,
                            Code::InvalidLength,
                            Some(prefix_start),
                        )
                    })?,
            };
            let start = call.cursor_pos();
            let end = start
                .0
                .checked_add(region_bits)
                .ok_or_else(|| fail(call, &boundary_site, Code::ArithmeticOverflow, Some(start)))?;
            let Ok(region) = Region::new(start, BitPos(end)) else {
                return Err(fail(call, &boundary_site, Code::InvalidSource, Some(start)));
            };
            let call_site = named_site(plan, full_name, next_event(event));
            if *scoped {
                let mut local = FieldMap::default();
                call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, *body, state, child_frame, event, &mut local)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
                fields.insert(
                    *field,
                    Presence::Present(Value::Message {
                        message_id: *message,
                        fields: local,
                    }),
                );
            } else {
                call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, *body, state, child_frame, event, fields)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
            }
            Ok(())
        }
        PlanNode::MessageCall {
            message,
            full_name,
            field,
            scoped,
            region_bits,
            at_bit,
            body,
            ..
        } => {
            let site = named_site(plan, full_name, next_event(event));
            assert_at_bit(call, frame, site, *at_bit)?;
            let start = call.cursor_pos();
            let end = start
                .0
                .checked_add(*region_bits)
                .ok_or_else(|| fail(call, &site, Code::ArithmeticOverflow, Some(start)))?;
            let Ok(region) = Region::new(start, BitPos(end)) else {
                return Err(fail(call, &site, Code::InvalidSource, Some(start)));
            };
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let call_site = named_site(plan, full_name, next_event(event));
            if *scoped {
                let mut local = FieldMap::default();
                call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, *body, state, child_frame, event, &mut local)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
                fields.insert(
                    *field,
                    Presence::Present(Value::Message {
                        message_id: *message,
                        fields: local,
                    }),
                );
            } else {
                call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, *body, state, child_frame, event, fields)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
            }
            Ok(())
        }
        PlanNode::LengthMessageCall {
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
            body,
            ..
        } => {
            let site = named_site(plan, full_name, next_event(event));
            let start = call.cursor_pos();
            let declared = match fields.get(*length_field) {
                Some(Presence::Present(Value::UInt { width, value }))
                    if u64::from(*width) == *length_width =>
                {
                    *value
                }
                Some(Presence::Present(Value::SInt { width, value }))
                    if u64::from(*width) == *length_width =>
                {
                    match u64::try_from(*value) {
                        Ok(value) => value,
                        Err(_) => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(start),
                            ));
                        }
                    }
                }
                _ => {
                    return Err(fail(call, &site, Code::InvalidConditionState, Some(start)));
                }
            };
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let Some(expected) = *length_units
                && declared != expected
            {
                return Err(fail(call, &site, Code::InvalidLength, Some(start)));
            }
            let region_bits = match *region_bits {
                Some(bits) => bits,
                None => declared
                    .checked_mul(*unit_bits)
                    .and_then(|bits| bits.checked_sub(*included_bits))
                    .ok_or_else(|| fail(call, &site, Code::InvalidLength, Some(start)))?,
            };
            let end = start
                .0
                .checked_add(region_bits)
                .ok_or_else(|| fail(call, &site, Code::ArithmeticOverflow, Some(start)))?;
            let Ok(region) = Region::new(start, BitPos(end)) else {
                return Err(fail(call, &site, Code::InvalidSource, Some(start)));
            };
            let call_site = named_site(plan, full_name, next_event(event));
            if *scoped {
                let mut local = FieldMap::default();
                call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, *body, state, child_frame, event, &mut local)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
                fields.insert(
                    *field,
                    Presence::Present(Value::Message {
                        message_id: *message,
                        fields: local,
                    }),
                );
            } else {
                call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, *body, state, child_frame, event, fields)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
            }
            Ok(())
        }
        PlanNode::ScalarSpanAssert {
            carrier,
            body,
            prefix_bits,
            ignore_suffix,
        } => {
            let carrier_site = field_site(plan, carrier, next_event(event));
            let carrier_start = call.cursor_pos();
            let carrier_raw = match call.read_bits(frame, carrier_site, carrier.width) {
                Ok(value) => value,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let prefix_site = named_site(plan, &body.name, next_event(event));
            let prefix = match call.read_bits(frame, prefix_site, *prefix_bits) {
                Ok(value) => value,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let boundary_site = named_site(plan, &body.name, next_event(event));
            if let Err(diagnostic) = call.charge_steps(boundary_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let content_start = call.cursor_pos();
            if prefix == 0 {
                return Err(fail(
                    call,
                    &boundary_site,
                    Code::OutOfRegion,
                    Some(content_start),
                ));
            }
            let frame_bits = prefix.checked_mul(8).ok_or_else(|| {
                fail(
                    call,
                    &boundary_site,
                    Code::ArithmeticOverflow,
                    Some(content_start),
                )
            })?;
            let check_site = named_site(plan, &body.name, next_event(event));
            if let Err(diagnostic) = call.check_span(frame, check_site, frame_bits) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let body_site = field_site(plan, body, next_event(event));
            let body_scalar = Scalar {
                width: body.width,
                bytes: body.byte_order,
                bits: body.bit_order,
            };
            let body_raw = match call.read_scalar(frame, body_site, body_scalar) {
                Ok(value) => value,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            if prefix > 1 {
                let suffix_site = named_site(plan, &body.name, next_event(event));
                if *ignore_suffix {
                    match call.read_octets(frame, suffix_site, prefix - 1) {
                        Ok(_ignored) => {}
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    }
                } else {
                    return Err(fail(
                        call,
                        &suffix_site,
                        Code::TrailingInput,
                        Some(call.cursor_pos()),
                    ));
                }
            }
            let measured = prefix_bits
                .checked_div(8)
                .and_then(|prefix_octets| prefix_octets.checked_add(prefix))
                .unwrap_or(u64::MAX);
            let compare_site = field_site(plan, carrier, next_event(event));
            if let Err(diagnostic) = call.charge_steps(compare_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if carrier_raw != measured {
                return Err(fail(
                    call,
                    &compare_site,
                    Code::InvalidLength,
                    Some(carrier_start),
                ));
            }
            let carrier_value = value_from_raw(carrier, carrier_raw).ok_or_else(|| {
                fail(
                    call,
                    &compare_site,
                    Code::InvalidStructuredValue,
                    Some(carrier_start),
                )
            })?;
            let body_value = value_from_raw(body, body_raw).ok_or_else(|| {
                fail(
                    call,
                    &compare_site,
                    Code::InvalidStructuredValue,
                    Some(content_start),
                )
            })?;
            fields.insert(carrier.field, Presence::Present(carrier_value));
            fields.insert(body.field, Presence::Present(body_value));
            Ok(())
        }
        PlanNode::SpanAssert { carrier, body } => {
            let carrier_site = field_site(plan, carrier, next_event(event));
            let carrier_start = call.cursor_pos();
            let carrier_raw = match call.read_bits(frame, carrier_site, carrier.width) {
                Ok(value) => value,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let prefix_site = named_site(plan, &body.name, next_event(event));
            let body_start = call.cursor_pos();
            let prefix = match call.read_bits(frame, prefix_site, body.prefix_bits) {
                Ok(value) => value,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let boundary_site = named_site(plan, &body.name, next_event(event));
            if let Err(diagnostic) = call.charge_steps(boundary_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if prefix < body.min_octets || prefix > body.max_octets {
                return Err(fail(
                    call,
                    &boundary_site,
                    Code::InvalidLength,
                    Some(body_start),
                ));
            }
            let body_site = named_site(plan, &body.name, next_event(event));
            if let Err(diagnostic) = call.retain_payload_bytes(prefix, body_site) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let bytes = match call.read_octets(frame, body_site, prefix) {
                Ok(bytes) => bytes,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let measured = body
                .prefix_bits
                .checked_div(8)
                .and_then(|prefix_octets| prefix_octets.checked_add(prefix))
                .unwrap_or(u64::MAX);
            let compare_site = field_site(plan, carrier, next_event(event));
            if let Err(diagnostic) = call.charge_steps(compare_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if carrier_raw != measured {
                return Err(fail(
                    call,
                    &compare_site,
                    Code::InvalidLength,
                    Some(carrier_start),
                ));
            }
            let carrier_value = value_from_raw(carrier, carrier_raw).ok_or_else(|| {
                fail(
                    call,
                    &compare_site,
                    Code::InvalidStructuredValue,
                    Some(carrier_start),
                )
            })?;
            fields.insert(carrier.field, Presence::Present(carrier_value));
            fields.insert(body.field, Presence::Present(Value::Bytes(bytes)));
            Ok(())
        }
        PlanNode::Primitive(spec) => {
            if let Some(at) = spec.at_bit {
                let assertion_site = field_site(plan, spec, next_event(event));
                if let Err(diagnostic) = call.charge_steps(assertion_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let pos = call.cursor_pos();
                let relative = match frame.relative_position(pos) {
                    Ok(value) => value,
                    Err(error) => {
                        return Err(fail(call, &assertion_site, Code::OutOfRegion, error.bit));
                    }
                };
                if relative != at {
                    return Err(fail(call, &assertion_site, Code::OutOfRegion, Some(pos)));
                }
            }
            let site = field_site(plan, spec, next_event(event));
            let start = call.cursor_pos();
            let scalar = Scalar {
                width: spec.width,
                bytes: spec.byte_order,
                bits: spec.bit_order,
            };
            let raw = match call.read_scalar(frame, site, scalar) {
                Ok(raw) => raw,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let value = value_from_raw(spec, raw)
                .ok_or_else(|| fail(call, &site, Code::InvalidStructuredValue, Some(start)))?;
            fields.insert(spec.field, Presence::Present(value));
            Ok(())
        }
        PlanNode::Bits(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            assert_at_bit(call, frame, site, spec.at_bit)?;
            let field_start = call.cursor_pos();
            let bytes = match call.read_octets(frame, site, spec.octets) {
                Ok(bytes) => bytes,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let padding = spec
                .octets
                .checked_mul(8)
                .and_then(|bits| bits.checked_sub(spec.length_bits))
                .ok_or_else(|| fail(call, &site, Code::ArithmeticOverflow, Some(field_start)))?;
            if padding > 0 {
                let mask = (1u8 << padding) - 1;
                if bytes.last().is_some_and(|byte| byte & mask != 0) {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(field_start),
                    ));
                }
            }
            fields.insert(
                spec.field,
                Presence::Present(Value::Bits {
                    length: spec.length_bits,
                    bytes,
                }),
            );
            Ok(())
        }
        PlanNode::PrefixedOctets(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            assert_at_bit(call, frame, site, spec.at_bit)?;
            let field_start = call.cursor_pos();
            let prefix = match call.read_bits(frame, site, spec.prefix_bits) {
                Ok(prefix) => prefix,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let boundary_site = named_site(plan, &spec.name, next_event(event));
            if let Err(diagnostic) = call.charge_steps(boundary_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let total_bits = prefix.checked_mul(8).ok_or_else(|| {
                fail(call, &boundary_site, Code::InvalidLength, Some(field_start))
            })?;
            let payload_bits = total_bits.checked_sub(spec.included_bits).ok_or_else(|| {
                fail(call, &boundary_site, Code::InvalidLength, Some(field_start))
            })?;
            if payload_bits % 8 != 0 {
                return Err(fail(
                    call,
                    &boundary_site,
                    Code::InvalidLength,
                    Some(field_start),
                ));
            }
            let length = payload_bits / 8;
            if length < spec.min_octets || length > spec.max_octets {
                return Err(fail(
                    call,
                    &boundary_site,
                    Code::InvalidLength,
                    Some(field_start),
                ));
            }
            let child_site = named_site(plan, &spec.name, next_event(event));
            if let Err(diagnostic) = call.retain_payload_bytes(length, child_site) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let bytes = match call.read_octets(frame, child_site, length) {
                Ok(bytes) => bytes,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            fields.insert(spec.field, Presence::Present(Value::Bytes(bytes)));
            Ok(())
        }
        PlanNode::LengthOctets(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            assert_at_bit(call, frame, site, spec.at_bit)?;
            let field_start = call.cursor_pos();
            let length = match fields.get(spec.length_field) {
                Some(Presence::Present(Value::UInt { width, value }))
                    if u64::from(*width) == spec.length_width =>
                {
                    *value
                }
                Some(Presence::Present(Value::SInt { width, value }))
                    if u64::from(*width) == spec.length_width =>
                {
                    match u64::try_from(*value) {
                        Ok(value) => value,
                        Err(_) => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(field_start),
                            ));
                        }
                    }
                }
                _ => {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidConditionState,
                        Some(field_start),
                    ));
                }
            };
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let total_bits = length
                .checked_mul(spec.unit_bits)
                .ok_or_else(|| fail(call, &site, Code::InvalidLength, Some(field_start)))?;
            let payload_bits = total_bits
                .checked_sub(spec.included_bits)
                .ok_or_else(|| fail(call, &site, Code::InvalidLength, Some(field_start)))?;
            if payload_bits % 8 != 0 {
                return Err(fail(call, &site, Code::InvalidLength, Some(field_start)));
            }
            let length = payload_bits / 8;
            if length < spec.min_octets || length > spec.max_octets {
                return Err(fail(call, &site, Code::InvalidLength, Some(field_start)));
            }
            if let Err(diagnostic) = call.retain_payload_bytes(length, site) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let bytes = match call.read_octets(frame, site, length) {
                Ok(bytes) => bytes,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            fields.insert(spec.field, Presence::Present(Value::Bytes(bytes)));
            Ok(())
        }
        PlanNode::Octets(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            assert_at_bit(call, frame, site, spec.at_bit)?;
            let bytes = match call.read_octets(frame, site, spec.octets) {
                Ok(bytes) => bytes,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            fields.insert(spec.field, Presence::Present(Value::Bytes(bytes)));
            Ok(())
        }
        PlanNode::PaddingBits { bits, value } => {
            let site = root_site(plan, next_event(event));
            let start = call.cursor_pos();
            let raw = match call.read_bits(frame, site, *bits) {
                Ok(raw) => raw,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            if raw != *value {
                return Err(fail(call, &site, Code::InvalidStructuredValue, Some(start)));
            }
            Ok(())
        }
        PlanNode::RestOctets(spec) => decode_rest_octets(plan, spec, call, frame, event, fields),
        PlanNode::AtomicGroup { members, width } => {
            let site = node_site(plan, node, next_event(event));
            let start = call.cursor_pos();
            let raw = match call.read_bits(frame, site, *width) {
                Ok(raw) => raw,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let mut remaining = *width;
            for member in members {
                remaining = remaining.checked_sub(member.width).ok_or_else(|| {
                    fail(call, &site, Code::InternalInvariantViolation, Some(start))
                })?;
                let member_site = field_site(plan, member, next_event(event));
                if let Err(diagnostic) = call.charge_steps(member_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let mask = if member.width == 64 {
                    u64::MAX
                } else {
                    (1u64 << member.width) - 1
                };
                let member_raw = (raw >> remaining) & mask;
                let value = value_from_raw(member, member_raw).ok_or_else(|| {
                    let start = BitOffset(start.0 + (*width - remaining - member.width));
                    fail(
                        call,
                        &member_site,
                        Code::InvalidStructuredValue,
                        Some(start),
                    )
                })?;
                fields.insert(member.field, Presence::Present(value));
            }
            Ok(())
        }
        PlanNode::InlineChoice(spec) => {
            let start = call.cursor_pos();
            let Some(first_arm) = spec.arms.first() else {
                let site = root_site(plan, next_event(event));
                return Err(fail(
                    call,
                    &site,
                    Code::InternalInvariantViolation,
                    Some(start),
                ));
            };
            let first_site = field_site(plan, &first_arm.spec, next_event(event));
            let relative = match frame.relative_position(start) {
                Ok(relative) => relative,
                Err(_) => {
                    return Err(fail(
                        call,
                        &first_site,
                        Code::InternalInvariantViolation,
                        Some(start),
                    ));
                }
            };
            let key_offset = match relative.checked_add(spec.bit_offset) {
                Some(offset) => offset,
                None => {
                    return Err(fail(
                        call,
                        &first_site,
                        Code::ArithmeticOverflow,
                        Some(start),
                    ));
                }
            };
            let key = match call.peek_scalar(
                frame,
                first_site,
                frame.relative(key_offset),
                Scalar::unsigned(spec.bit_width),
            ) {
                Ok(key) => key,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let mut selected = None;
            for arm in &spec.arms {
                let row_site = field_site(plan, &arm.spec, next_event(event));
                if let Err(diagnostic) = call.charge_steps(row_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                if arm.case == key {
                    selected = Some(arm);
                    break;
                }
            }
            let Some(arm) = selected else {
                return Err(fail(
                    call,
                    &first_site,
                    Code::UnknownWireDiscriminator,
                    Some(start),
                ));
            };
            let arm_site = field_site(plan, &arm.spec, next_event(event));
            let scalar = Scalar {
                width: arm.spec.width,
                bytes: arm.spec.byte_order,
                bits: arm.spec.bit_order,
            };
            let raw = match call.read_scalar(frame, arm_site, scalar) {
                Ok(raw) => raw,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let value = value_from_raw(&arm.spec, raw)
                .ok_or_else(|| fail(call, &arm_site, Code::InvalidStructuredValue, Some(start)))?;
            fields.insert(arm.spec.field, Presence::Present(value));
            Ok(())
        }
        PlanNode::GuardedScalar { spec, guard } => {
            let site = field_site(plan, spec, next_event(event));
            let start = call.cursor_pos();
            if !decode_guard_expr(call, frame, site, &guard.receive, fields)? {
                return Ok(());
            }
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let Some(at) = spec.at_bit {
                let assertion_site = field_site(plan, spec, next_event(event));
                if let Err(diagnostic) = call.charge_steps(assertion_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let pos = call.cursor_pos();
                let relative = match frame.relative_position(pos) {
                    Ok(value) => value,
                    Err(error) => {
                        return Err(fail(call, &assertion_site, Code::OutOfRegion, error.bit));
                    }
                };
                if relative != at {
                    return Err(fail(call, &assertion_site, Code::OutOfRegion, Some(pos)));
                }
            }
            let scalar = Scalar {
                width: spec.width,
                bytes: spec.byte_order,
                bits: spec.bit_order,
            };
            let raw = match call.read_scalar(frame, site, scalar) {
                Ok(raw) => raw,
                Err(diagnostic) => {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            };
            let value = value_from_raw(spec, raw)
                .ok_or_else(|| fail(call, &site, Code::InvalidStructuredValue, Some(start)))?;
            fields.insert(spec.field, Presence::Present(value));
            Ok(())
        }
        PlanNode::TableChoice(spec) => {
            let site = named_site(plan, &spec.selector_name, next_event(event));
            let start = call.cursor_pos();
            let prefix_cursor = call.cursor();
            let optional_prefix_absent = spec.prefix_bits.is_some()
                && call.cursor_pos().0 == frame.region().end().0
                && spec.rows.iter().any(|row| {
                    row.otherwise
                        && row.spec.is_none()
                        && !row.skip
                        && !row.unsupported
                        && !row.denied
                });
            let selector = if optional_prefix_absent {
                0
            } else if let Some(prefix_bits) = spec.prefix_bits {
                match call.read_bits(frame, site, prefix_bits) {
                    Ok(value) => value,
                    Err(diagnostic) => {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                }
            } else {
                let selector_steps = table_selector_steps(&spec.selectors);
                if let Err(diagnostic) = call.charge_steps(site, selector_steps) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let Some(selector) =
                    decode_table_selector(call, frame, site, &spec.selectors, fields)?
                else {
                    return Err(fail(call, &site, Code::InvalidConditionState, Some(start)));
                };
                selector
            };
            let mut selected = if optional_prefix_absent {
                spec.rows.iter().find(|row| {
                    row.otherwise
                        && row.spec.is_none()
                        && !row.skip
                        && !row.unsupported
                        && !row.denied
                })
            } else {
                None
            };
            if !optional_prefix_absent {
                for row in &spec.rows {
                    if row.otherwise {
                        continue;
                    }
                    let row_site =
                        ruled_site(plan, &spec.selector_name, &row.row_id, next_event(event));
                    if let Err(diagnostic) = call.charge_steps(row_site, 1) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    if (selector & row.mask) == row.case {
                        selected = Some(row);
                        break;
                    }
                }
            }
            if selected.is_none() {
                let empty_otherwise = spec.rows.iter().find(|row| {
                    row.otherwise
                        && row.spec.is_none()
                        && !row.skip
                        && !row.unsupported
                        && !row.denied
                });
                if spec.prefix_bits.is_some()
                    && let Some(row) = empty_otherwise
                {
                    if !optional_prefix_absent {
                        call.restore_cursor(prefix_cursor);
                    }
                    selected = Some(row);
                } else {
                    selected = spec.rows.iter().find(|row| row.otherwise);
                }
            }
            let Some(row) = selected else {
                return Err(fail(
                    call,
                    &site,
                    Code::UnknownWireDiscriminator,
                    Some(start),
                ));
            };
            if row.unsupported {
                return Err(fail(call, &site, Code::Unsupported, Some(start)));
            }
            if row.denied {
                return Err(fail(call, &site, Code::InvalidStructuredValue, Some(start)));
            }
            let mut excess_skip = false;
            if let Some(limit) = row.limit {
                let Some(arm) = &row.spec else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(start),
                    ));
                };
                let Some(rank) = call.row_occurrence_rank(arm.field()) else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(start),
                    ));
                };
                if rank > limit {
                    if row.first {
                        excess_skip = true;
                    } else {
                        return Err(fail(call, &site, Code::ExcessOccurrence, Some(start)));
                    }
                }
            }
            if row.skip || excess_skip {
                let prefix_bits = row.frame_prefix_bits.ok_or_else(|| {
                    fail(call, &site, Code::InternalInvariantViolation, Some(start))
                })?;
                let skip_site =
                    ruled_site(plan, &spec.selector_name, &row.row_id, next_event(event));
                let octets = match call.read_bits(frame, skip_site, prefix_bits) {
                    Ok(octets) => octets,
                    Err(diagnostic) => {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                };
                if let Err(diagnostic) = call.charge_steps(skip_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let width_bits = octets.checked_mul(8).ok_or_else(|| {
                    fail(
                        call,
                        &skip_site,
                        Code::ArithmeticOverflow,
                        Some(call.cursor_pos()),
                    )
                })?;
                if let Err(diagnostic) = call.skip_bits(frame, skip_site, width_bits) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                if call.row_policy_scope_active() {
                    call.mark_row_skip();
                }
                return Ok(());
            }
            let Some(arm) = &row.spec else {
                return Ok(());
            };
            let mut row_skip_span = None;
            if let Some(frame_bits) = row.frame_prefix_bits {
                let row_site =
                    ruled_site(plan, &spec.selector_name, &row.row_id, next_event(event));
                let frame_start = call.cursor_pos();
                let frame_cursor = call.cursor();
                let octets = match call.read_bits(frame, row_site, frame_bits) {
                    Ok(octets) => octets,
                    Err(diagnostic) => {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                };
                if let Err(diagnostic) = call.charge_steps(row_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let frame_bits = frame_bits
                    .checked_add(octets.checked_mul(8).ok_or_else(|| {
                        fail(call, &row_site, Code::ArithmeticOverflow, Some(frame_start))
                    })?)
                    .ok_or_else(|| {
                        fail(call, &row_site, Code::ArithmeticOverflow, Some(frame_start))
                    })?;
                row_skip_span = Some((frame_cursor, frame_bits));
                if matches!(
                    arm,
                    TableArmSpec::PrefixedOctets(_)
                        | TableArmSpec::LengthOctets(_)
                        | TableArmSpec::RowBoundedOctets(_)
                ) {
                    return decode_row_framed_variable_octets(
                        plan,
                        arm,
                        call,
                        frame,
                        event,
                        fields,
                        row_site,
                        frame_start,
                        octets,
                    );
                }
                let expected = arm.width().checked_div(8).ok_or_else(|| {
                    fail(
                        call,
                        &row_site,
                        Code::InternalInvariantViolation,
                        Some(frame_start),
                    )
                })?;
                if octets != expected {
                    return Err(fail(
                        call,
                        &row_site,
                        Code::InvalidLength,
                        Some(frame_start),
                    ));
                }
            }
            let arm_site = named_site(plan, arm.name(), next_event(event));
            if let Err(diagnostic) = call.charge_steps(arm_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let TableArmSpec::LengthMessage {
                plan_node,
                length_field,
                length_width,
                unit_bits,
                included_bits,
                length_units,
                width,
                ..
            } = arm
            {
                let Some(node) = *plan_node else {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InternalInvariantViolation,
                        Some(start),
                    ));
                };
                let declared = match fields.get(*length_field) {
                    Some(Presence::Present(Value::UInt { width, value }))
                        if u64::from(*width) == *length_width =>
                    {
                        *value
                    }
                    Some(Presence::Present(Value::SInt { width, value }))
                        if u64::from(*width) == *length_width =>
                    {
                        match u64::try_from(*value) {
                            Ok(value) => value,
                            Err(_) => {
                                return Err(fail(
                                    call,
                                    &arm_site,
                                    Code::InvalidConditionState,
                                    Some(start),
                                ));
                            }
                        }
                    }
                    _ => {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InvalidConditionState,
                            Some(start),
                        ));
                    }
                };
                if length_units.is_some_and(|expected| declared != expected) {
                    return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
                }
                let region_bits = match width {
                    Some(width) => *width,
                    None => declared
                        .checked_mul(*unit_bits)
                        .and_then(|bits| bits.checked_sub(*included_bits))
                        .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?,
                };
                let body_start = call.cursor_pos();
                let end = body_start.0.checked_add(region_bits).ok_or_else(|| {
                    fail(call, &arm_site, Code::ArithmeticOverflow, Some(body_start))
                })?;
                let Ok(region) = Region::new(body_start, BitPos(end)) else {
                    return Err(fail(call, &arm_site, Code::InvalidLength, Some(body_start)));
                };
                let call_site = named_site(plan, arm.name(), next_event(event));
                let had_frozen = call.frozen_error().is_some();
                let result = call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, NodeId(node), state, child_frame, event, fields)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                );
                match result {
                    Ok(()) => return Ok(()),
                    Err(error)
                        if !had_frozen
                            && call.row_policy_scope_active()
                            && table_row_skips_error(row, &error) =>
                    {
                        let Some((frame_cursor, frame_bits)) = row_skip_span else {
                            return Err(error);
                        };
                        call.recover_first_error(error.code, &error.path);
                        call.restore_cursor(frame_cursor);
                        if let Err(diagnostic) = call.skip_bits(frame, arm_site, frame_bits) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        call.mark_row_skip();
                        return Ok(());
                    }
                    Err(error) => return Err(error),
                }
            }
            if let TableArmSpec::PrefixedMessage {
                plan_node,
                prefix_bits,
                unit_bits,
                included_bits,
                min_units,
                max_units,
                ..
            } = arm
            {
                let Some(node) = *plan_node else {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InternalInvariantViolation,
                        Some(start),
                    ));
                };
                let prefix_start = call.cursor_pos();
                let length = match call.read_bits(frame, arm_site, *prefix_bits) {
                    Ok(length) => length,
                    Err(diagnostic) => {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                };
                if length < *min_units || length > *max_units {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InvalidLength,
                        Some(prefix_start),
                    ));
                }
                let region_bits = length
                    .checked_mul(*unit_bits)
                    .and_then(|bits| bits.checked_sub(*included_bits))
                    .ok_or_else(|| {
                        fail(call, &arm_site, Code::InvalidLength, Some(prefix_start))
                    })?;
                let body_start = call.cursor_pos();
                let end = body_start.0.checked_add(region_bits).ok_or_else(|| {
                    fail(call, &arm_site, Code::ArithmeticOverflow, Some(body_start))
                })?;
                let Ok(region) = Region::new(body_start, BitPos(end)) else {
                    return Err(fail(call, &arm_site, Code::InvalidLength, Some(body_start)));
                };
                let call_site = named_site(plan, arm.name(), next_event(event));
                let had_frozen = call.frozen_error().is_some();
                let result = call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, NodeId(node), state, child_frame, event, fields)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                );
                match result {
                    Ok(()) => return Ok(()),
                    Err(error)
                        if !had_frozen
                            && call.row_policy_scope_active()
                            && table_row_skips_error(row, &error) =>
                    {
                        let Some((frame_cursor, frame_bits)) = row_skip_span else {
                            return Err(error);
                        };
                        call.recover_first_error(error.code, &error.path);
                        call.restore_cursor(frame_cursor);
                        if let Err(diagnostic) = call.skip_bits(frame, arm_site, frame_bits) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        call.mark_row_skip();
                        return Ok(());
                    }
                    Err(error) => return Err(error),
                }
            }
            if let TableArmSpec::Message { plan_node, .. } = arm {
                let Some(node) = *plan_node else {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InternalInvariantViolation,
                        Some(start),
                    ));
                };
                if (row.skip_on_range_path.is_some() || !row.skip_on_check_paths.is_empty())
                    && call.row_policy_scope_active()
                {
                    let had_frozen = call.frozen_error().is_some();
                    let checkpoint = call.checkpoint();
                    let mut local = FieldMap::default();
                    let result = decode_node(plan, NodeId(node), call, frame, event, &mut local);
                    match result {
                        Ok(()) => {
                            for (field_id, presence) in local.iter() {
                                fields.insert(*field_id, presence.clone());
                            }
                            return Ok(());
                        }
                        Err(error) if !had_frozen && table_row_skips_error(row, &error) => {
                            let Some((frame_cursor, frame_bits)) = row_skip_span else {
                                return Err(error);
                            };
                            call.recover_first_error(error.code, &error.path);
                            if let Err(diagnostic) = call.rollback(checkpoint) {
                                let budget = call.budget();
                                return Err(exec_error(&diagnostic, budget));
                            }
                            call.restore_cursor(frame_cursor);
                            if let Err(diagnostic) = call.skip_bits(frame, arm_site, frame_bits) {
                                let budget = call.budget();
                                return Err(exec_error(&diagnostic, budget));
                            }
                            call.mark_row_skip();
                            return Ok(());
                        }
                        Err(error) => return Err(error),
                    }
                }
                return decode_node(plan, NodeId(node), call, frame, event, fields);
            }
            let value = match arm {
                TableArmSpec::Scalar(spec) => {
                    let scalar = Scalar {
                        width: spec.width,
                        bytes: spec.byte_order,
                        bits: spec.bit_order,
                    };
                    let raw = match call.read_scalar(frame, arm_site, scalar) {
                        Ok(raw) => raw,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    value_from_raw(spec, raw).ok_or_else(|| {
                        fail(call, &arm_site, Code::InvalidStructuredValue, Some(start))
                    })?
                }
                TableArmSpec::Octets(spec) => {
                    let bytes = match call.read_octets(frame, arm_site, spec.octets) {
                        Ok(bytes) => bytes,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    Value::Bytes(bytes)
                }
                TableArmSpec::Bits(spec) => {
                    let bytes = match call.read_octets(frame, arm_site, spec.octets) {
                        Ok(bytes) => bytes,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    let padding = spec
                        .octets
                        .checked_mul(8)
                        .and_then(|bits| bits.checked_sub(spec.length_bits))
                        .ok_or_else(|| {
                            fail(call, &arm_site, Code::ArithmeticOverflow, Some(start))
                        })?;
                    if padding > 0 {
                        let mask = (1u8 << padding) - 1;
                        if bytes.last().is_some_and(|byte| byte & mask != 0) {
                            return Err(fail(
                                call,
                                &arm_site,
                                Code::InvalidStructuredValue,
                                Some(start),
                            ));
                        }
                    }
                    Value::Bits {
                        length: spec.length_bits,
                        bytes,
                    }
                }
                TableArmSpec::PrefixedOctets(spec) => {
                    let prefix = match call.read_bits(frame, arm_site, spec.prefix_bits) {
                        Ok(prefix) => prefix,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    let total_bits = prefix
                        .checked_mul(8)
                        .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
                    let payload_bits = total_bits
                        .checked_sub(spec.included_bits)
                        .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
                    if payload_bits % 8 != 0 {
                        return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
                    }
                    let length = payload_bits / 8;
                    if length < spec.min_octets || length > spec.max_octets {
                        return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
                    }
                    if let Err(diagnostic) = call.retain_payload_bytes(length, arm_site) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    let bytes = match call.read_octets(frame, arm_site, length) {
                        Ok(bytes) => bytes,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    Value::Bytes(bytes)
                }
                TableArmSpec::LengthOctets(spec) => {
                    let length = match fields.get(spec.length_field) {
                        Some(Presence::Present(Value::UInt { width, value }))
                            if u64::from(*width) == spec.length_width =>
                        {
                            *value
                        }
                        Some(Presence::Present(Value::SInt { width, value }))
                            if u64::from(*width) == spec.length_width =>
                        {
                            match u64::try_from(*value) {
                                Ok(value) => value,
                                Err(_) => {
                                    return Err(fail(
                                        call,
                                        &arm_site,
                                        Code::InvalidConditionState,
                                        Some(start),
                                    ));
                                }
                            }
                        }
                        _ => {
                            return Err(fail(
                                call,
                                &arm_site,
                                Code::InvalidConditionState,
                                Some(start),
                            ));
                        }
                    };
                    let total_bits = length
                        .checked_mul(spec.unit_bits)
                        .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
                    let payload_bits = total_bits
                        .checked_sub(spec.included_bits)
                        .ok_or_else(|| fail(call, &arm_site, Code::InvalidLength, Some(start)))?;
                    if payload_bits % 8 != 0 {
                        return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
                    }
                    let length = payload_bits / 8;
                    if length < spec.min_octets || length > spec.max_octets {
                        return Err(fail(call, &arm_site, Code::InvalidLength, Some(start)));
                    }
                    if let Err(diagnostic) = call.retain_payload_bytes(length, arm_site) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    let bytes = match call.read_octets(frame, arm_site, length) {
                        Ok(bytes) => bytes,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    Value::Bytes(bytes)
                }
                TableArmSpec::Message { .. }
                | TableArmSpec::LengthMessage { .. }
                | TableArmSpec::PrefixedMessage { .. }
                | TableArmSpec::RowBoundedOctets(_) => {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InternalInvariantViolation,
                        Some(start),
                    ));
                }
            };
            fields.insert(arm.field(), Presence::Present(value));
            Ok(())
        }
        PlanNode::RepeatedPrefixedMessage {
            field,
            message,
            name,
            length_field,
            prefix_bits,
            extra_bits,
            min_octets,
            max_octets,
            min_physical,
            max_physical,
            size,
            body,
        } => {
            let site = named_site(plan, name, next_event(event));
            let mut items = Vec::new();
            while call.cursor_pos().0 < frame.region().end().0 {
                let item_start = call.cursor_pos();
                if items.len() as u64 >= *max_physical {
                    return Err(fail(call, &site, Code::InvalidCount, Some(item_start)));
                }
                if let Err(diagnostic) = call.charge_steps(site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let length = match call.read_bits(frame, site, *prefix_bits) {
                    Ok(length) => length,
                    Err(diagnostic) => {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                };
                if length < *min_octets || length > *max_octets {
                    return Err(fail(call, &site, Code::InvalidLength, Some(item_start)));
                }
                let region_bits = length
                    .checked_mul(8)
                    .and_then(|bits| bits.checked_add(*extra_bits))
                    .ok_or_else(|| fail(call, &site, Code::ArithmeticOverflow, Some(item_start)))?;
                let body_start = call.cursor_pos();
                let end = body_start
                    .0
                    .checked_add(region_bits)
                    .ok_or_else(|| fail(call, &site, Code::ArithmeticOverflow, Some(body_start)))?;
                if end > frame.region().end().0 {
                    return Err(fail(call, &site, Code::InvalidLength, Some(item_start)));
                }
                let Ok(region) = Region::new(body_start, BitPos(end)) else {
                    return Err(fail(call, &site, Code::InvalidLength, Some(item_start)));
                };
                let width = u32::try_from(*prefix_bits).map_err(|_| {
                    fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(item_start),
                    )
                })?;
                let length_value = Value::uint(width, length).ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(item_start),
                    )
                })?;
                let mut local = FieldMap::default();
                if let Some(length_field) = length_field {
                    local.insert(*length_field, Presence::Present(length_value));
                }
                let call_site = named_site(plan, name, next_event(event));
                call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        decode_node(plan, *body, state, child_frame, event, &mut local)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
                if call.cursor_pos().0 <= item_start.0 {
                    return Err(fail(call, &site, Code::InvalidLength, Some(item_start)));
                }
                if items.try_reserve(1).is_err() {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(item_start),
                    ));
                }
                items.push(Value::Message {
                    message_id: *message,
                    fields: local,
                });
            }
            let count = items.len() as u64;
            if size.is_some_and(|(min, max)| count < min || count > max) {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidCount,
                    Some(BitOffset(call.cursor_pos().0)),
                ));
            }
            if count < *min_physical {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidLength,
                    Some(BitOffset(call.cursor_pos().0)),
                ));
            }
            fields.insert(
                *field,
                Presence::Present(Value::Repeated {
                    field: *field,
                    items,
                }),
            );
            Ok(())
        }
        PlanNode::RepeatedMessage {
            field,
            message,
            name,
            termination,
            element_bits,
            min_physical,
            max_physical,
            size,
            finish_below_bits,
            count_map,
            logical_field,
            body,
        } => {
            let site = named_site(plan, name, next_event(event));
            let start = call.cursor_pos();
            let mut remaining_items = match termination {
                RepeatTermination::End => None,
                RepeatTermination::FixedCount { count } => {
                    if *count > *max_physical {
                        return Err(fail(call, &site, Code::InvalidCount, Some(start)));
                    }
                    Some(*count)
                }
                RepeatTermination::CountPrefix { prefix_bits } => {
                    if *prefix_bits == 0 || *prefix_bits > 64 {
                        return Err(fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(start),
                        ));
                    }
                    let code = match call.read_bits(frame, site, *prefix_bits) {
                        Ok(code) => code,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    let (count, logical) = if count_map.is_empty() {
                        (code, code)
                    } else {
                        let Some(row) = count_map.iter().find(|row| row.code == code) else {
                            return Err(fail(call, &site, Code::InvalidCount, Some(start)));
                        };
                        (row.physical, row.logical)
                    };
                    if let Some((field, width)) = logical_field {
                        let actual = match fields.get(*field) {
                            Some(Presence::Present(Value::UInt {
                                width: actual,
                                value,
                            })) if u64::from(*actual) == *width => *value,
                            Some(Presence::Present(Value::SInt {
                                width: actual,
                                value,
                            })) if u64::from(*actual) == *width => match u64::try_from(*value) {
                                Ok(value) => value,
                                Err(_) => {
                                    return Err(fail(
                                        call,
                                        &site,
                                        Code::InvalidConditionState,
                                        Some(start),
                                    ));
                                }
                            },
                            _ => {
                                return Err(fail(
                                    call,
                                    &site,
                                    Code::InvalidConditionState,
                                    Some(start),
                                ));
                            }
                        };
                        if actual != logical {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(start),
                            ));
                        }
                    }
                    if count > *max_physical {
                        return Err(fail(call, &site, Code::InvalidCount, Some(start)));
                    }
                    Some(count)
                }
                RepeatTermination::FieldRef { field, width } => {
                    let code = match fields.get(*field) {
                        Some(Presence::Present(Value::UInt {
                            width: actual,
                            value,
                        })) if u64::from(*actual) == *width => *value,
                        Some(Presence::Present(Value::SInt {
                            width: actual,
                            value,
                        })) if u64::from(*actual) == *width => match u64::try_from(*value) {
                            Ok(value) => value,
                            Err(_) => {
                                return Err(fail(
                                    call,
                                    &site,
                                    Code::InvalidConditionState,
                                    Some(start),
                                ));
                            }
                        },
                        _ => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(start),
                            ));
                        }
                    };
                    let (count, logical) = if count_map.is_empty() {
                        (code, code)
                    } else {
                        let Some(row) = count_map.iter().find(|row| row.code == code) else {
                            return Err(fail(call, &site, Code::InvalidCount, Some(start)));
                        };
                        (row.physical, row.logical)
                    };
                    if let Some((field, width)) = logical_field {
                        let actual = match fields.get(*field) {
                            Some(Presence::Present(Value::UInt {
                                width: actual,
                                value,
                            })) if u64::from(*actual) == *width => *value,
                            Some(Presence::Present(Value::SInt {
                                width: actual,
                                value,
                            })) if u64::from(*actual) == *width => match u64::try_from(*value) {
                                Ok(value) => value,
                                Err(_) => {
                                    return Err(fail(
                                        call,
                                        &site,
                                        Code::InvalidConditionState,
                                        Some(start),
                                    ));
                                }
                            },
                            _ => {
                                return Err(fail(
                                    call,
                                    &site,
                                    Code::InvalidConditionState,
                                    Some(start),
                                ));
                            }
                        };
                        if actual != logical {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(start),
                            ));
                        }
                    }
                    if count > *max_physical {
                        return Err(fail(call, &site, Code::InvalidCount, Some(start)));
                    }
                    Some(count)
                }
                RepeatTermination::Marker { .. } => {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(start),
                    ));
                }
            };
            if !matches!(
                plan.nodes.get(body.0 as usize),
                Some(PlanNode::TableChoice(_))
            ) && let Some(count) = remaining_items
                && size.is_some_and(|(min, max)| count < min || count > max)
            {
                return Err(fail(call, &site, Code::InvalidCount, Some(start)));
            }
            if matches!(
                plan.nodes.get(body.0 as usize),
                Some(PlanNode::TableChoice(_))
            ) {
                call.push_row_policy_scope();
            }
            let mut items = Vec::new();
            loop {
                if let Some(remaining_items) = remaining_items {
                    if remaining_items == 0 {
                        break;
                    }
                } else if call.cursor_pos().0 >= frame.region().end().0 {
                    break;
                }
                let item_start = call.cursor_pos();
                let remaining = frame
                    .region()
                    .end()
                    .0
                    .checked_sub(item_start.0)
                    .ok_or_else(|| fail(call, &site, Code::InvalidLength, Some(item_start)))?;
                if remaining_items.is_none()
                    && finish_below_bits.is_some_and(|finish| remaining < finish)
                {
                    let finish_site = named_site(plan, name, next_event(event));
                    if let Err(diagnostic) = call.skip_bits(frame, finish_site, remaining) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    break;
                }
                if items.len() as u64 >= *max_physical {
                    return Err(fail(call, &site, Code::InvalidCount, Some(item_start)));
                }
                if *element_bits == 0
                    || remaining == 0
                    || (!matches!(
                        plan.nodes.get(body.0 as usize),
                        Some(PlanNode::TableChoice(_))
                    ) && remaining < *element_bits)
                {
                    return Err(fail(call, &site, Code::InvalidLength, Some(item_start)));
                }
                if let Err(diagnostic) = call.charge_steps(site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let mut local = FieldMap::default();
                decode_node(plan, *body, call, frame, event, &mut local)?;
                let consumed = call
                    .cursor_pos()
                    .0
                    .checked_sub(item_start.0)
                    .ok_or_else(|| {
                        fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(item_start),
                        )
                    })?;
                if matches!(
                    plan.nodes.get(body.0 as usize),
                    Some(PlanNode::TableChoice(_))
                ) {
                    if consumed == 0 {
                        return Err(fail(call, &site, Code::InvalidLength, Some(item_start)));
                    }
                    if consumed > *element_bits {
                        return Err(fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(item_start),
                        ));
                    }
                } else if consumed != *element_bits {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(item_start),
                    ));
                }
                if call.take_row_skip() {
                    if let Some(remaining_items) = &mut remaining_items {
                        *remaining_items -= 1;
                    }
                    continue;
                }
                if matches!(
                    plan.nodes.get(body.0 as usize),
                    Some(PlanNode::Delegate { .. })
                ) {
                    let Some(Presence::Present(Value::Message {
                        message_id: delegate_message,
                        fields: delegate_fields,
                    })) = local.get(*field)
                    else {
                        return Err(fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(item_start),
                        ));
                    };
                    if *delegate_message != *message {
                        return Err(fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(item_start),
                        ));
                    }
                    if items.try_reserve(1).is_err() {
                        return Err(fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(item_start),
                        ));
                    }
                    items.push(Value::Message {
                        message_id: *message,
                        fields: delegate_fields.clone(),
                    });
                } else {
                    if items.try_reserve(1).is_err() {
                        return Err(fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(item_start),
                        ));
                    }
                    items.push(Value::Message {
                        message_id: *message,
                        fields: local,
                    });
                }
                if let Some(remaining_items) = &mut remaining_items {
                    *remaining_items -= 1;
                }
            }
            if matches!(
                plan.nodes.get(body.0 as usize),
                Some(PlanNode::TableChoice(_))
            ) {
                call.pop_row_policy_scope();
            }
            let count = items.len() as u64;
            if size.is_some_and(|(min, max)| count < min || count > max) {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidCount,
                    Some(BitOffset(call.cursor_pos().0)),
                ));
            }
            if count < *min_physical {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidLength,
                    Some(BitOffset(call.cursor_pos().0)),
                ));
            }
            fields.insert(
                *field,
                Presence::Present(Value::Repeated {
                    field: *field,
                    items,
                }),
            );
            Ok(())
        }
        PlanNode::EntryDispatch(_) => {
            let site = root_site(plan, next_event(event));
            Err(fail(
                call,
                &site,
                Code::InternalInvariantViolation,
                Some(call.cursor_pos()),
            ))
        }
        PlanNode::Delegate {
            field,
            name,
            delegate,
            value_type,
            input_bits,
            constraint,
        } => decode_delegate_node(
            plan,
            *field,
            name,
            delegate,
            *value_type,
            *input_bits,
            constraint.as_ref(),
            call,
            frame,
            event,
            fields,
        ),
        PlanNode::AtBit { at_bit, child } => {
            decode_at_bit_node(plan, *at_bit, *child, call, frame, event, fields)
        }
        PlanNode::GuardedNode { guard, child, .. } => {
            let site = node_site(plan, *child, next_event(event));
            if !decode_guard_expr(call, frame, site, &guard.receive, fields)? {
                return Ok(());
            }
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            decode_node(plan, *child, call, frame, event, fields)
        }
        PlanNode::RepeatedScalar(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            let field_start = call.cursor_pos();
            let mut items = Vec::new();
            match spec.termination {
                RepeatTermination::CountPrefix { prefix_bits } => {
                    let code = match call.read_bits(frame, site, prefix_bits) {
                        Ok(code) => code,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    let count = if spec.count_map.is_empty() {
                        code
                    } else {
                        let Some(row) = spec.count_map.iter().find(|row| row.code == code) else {
                            return Err(fail(call, &site, Code::InvalidCount, Some(field_start)));
                        };
                        row.physical
                    };
                    if count > spec.max_physical
                        || spec
                            .size
                            .is_some_and(|(min, max)| count < min || count > max)
                    {
                        return Err(fail(call, &site, Code::InvalidCount, Some(field_start)));
                    }
                    for _ in 0..count {
                        let item_site = named_site(plan, &spec.name, next_event(event));
                        if let Err(diagnostic) = call.charge_repeat_step(item_site) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        let item_start = call.cursor_pos();
                        let scalar = Scalar {
                            width: spec.element.width,
                            bytes: spec.element.byte_order,
                            bits: spec.element.bit_order,
                        };
                        let raw = match call.read_scalar(frame, item_site, scalar) {
                            Ok(raw) => raw,
                            Err(diagnostic) => {
                                let budget = call.budget();
                                return Err(exec_error(&diagnostic, budget));
                            }
                        };
                        let value = value_from_raw(&spec.element, raw).ok_or_else(|| {
                            fail(
                                call,
                                &item_site,
                                Code::InvalidStructuredValue,
                                Some(item_start),
                            )
                        })?;
                        if items.try_reserve(1).is_err() {
                            return Err(fail(
                                call,
                                &site,
                                Code::InternalInvariantViolation,
                                Some(call.cursor_pos()),
                            ));
                        }
                        if items.try_reserve(1).is_err() {
                            return Err(fail(
                                call,
                                &site,
                                Code::InternalInvariantViolation,
                                Some(call.cursor_pos()),
                            ));
                        }
                        items.push(value);
                    }
                }
                RepeatTermination::FixedCount { count } => {
                    if spec
                        .size
                        .is_some_and(|(min, max)| count < min || count > max)
                    {
                        return Err(fail(call, &site, Code::InvalidCount, Some(field_start)));
                    }
                    for _ in 0..count {
                        let item_site = named_site(plan, &spec.name, next_event(event));
                        if let Err(diagnostic) = call.charge_repeat_step(item_site) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        let item_start = call.cursor_pos();
                        let scalar = Scalar {
                            width: spec.element.width,
                            bytes: spec.element.byte_order,
                            bits: spec.element.bit_order,
                        };
                        let raw = match call.read_scalar(frame, item_site, scalar) {
                            Ok(raw) => raw,
                            Err(diagnostic) => {
                                let budget = call.budget();
                                return Err(exec_error(&diagnostic, budget));
                            }
                        };
                        let value = value_from_raw(&spec.element, raw).ok_or_else(|| {
                            fail(
                                call,
                                &item_site,
                                Code::InvalidStructuredValue,
                                Some(item_start),
                            )
                        })?;
                        if items.try_reserve(1).is_err() {
                            return Err(fail(
                                call,
                                &site,
                                Code::InternalInvariantViolation,
                                Some(call.cursor_pos()),
                            ));
                        }
                        if items.try_reserve(1).is_err() {
                            return Err(fail(
                                call,
                                &site,
                                Code::InternalInvariantViolation,
                                Some(call.cursor_pos()),
                            ));
                        }
                        items.push(value);
                    }
                }
                RepeatTermination::FieldRef { field, width } => {
                    let code = match fields.get(field) {
                        Some(Presence::Present(Value::UInt {
                            width: actual,
                            value,
                        })) if u64::from(*actual) == width => *value,
                        Some(Presence::Present(Value::SInt {
                            width: actual,
                            value,
                        })) if u64::from(*actual) == width => match u64::try_from(*value) {
                            Ok(value) => value,
                            Err(_) => {
                                return Err(fail(
                                    call,
                                    &site,
                                    Code::InvalidConditionState,
                                    Some(field_start),
                                ));
                            }
                        },
                        _ => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(field_start),
                            ));
                        }
                    };
                    let count = if spec.count_map.is_empty() {
                        code
                    } else {
                        let Some(row) = spec.count_map.iter().find(|row| row.code == code) else {
                            return Err(fail(call, &site, Code::InvalidCount, Some(field_start)));
                        };
                        row.physical
                    };
                    if count > spec.max_physical
                        || spec
                            .size
                            .is_some_and(|(min, max)| count < min || count > max)
                    {
                        return Err(fail(call, &site, Code::InvalidCount, Some(field_start)));
                    }
                    for _ in 0..count {
                        let item_site = named_site(plan, &spec.name, next_event(event));
                        if let Err(diagnostic) = call.charge_repeat_step(item_site) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        let item_start = call.cursor_pos();
                        let scalar = Scalar {
                            width: spec.element.width,
                            bytes: spec.element.byte_order,
                            bits: spec.element.bit_order,
                        };
                        let raw = match call.read_scalar(frame, item_site, scalar) {
                            Ok(raw) => raw,
                            Err(diagnostic) => {
                                let budget = call.budget();
                                return Err(exec_error(&diagnostic, budget));
                            }
                        };
                        let value = value_from_raw(&spec.element, raw).ok_or_else(|| {
                            fail(
                                call,
                                &item_site,
                                Code::InvalidStructuredValue,
                                Some(item_start),
                            )
                        })?;
                        if items.try_reserve(1).is_err() {
                            return Err(fail(
                                call,
                                &site,
                                Code::InternalInvariantViolation,
                                Some(call.cursor_pos()),
                            ));
                        }
                        if items.try_reserve(1).is_err() {
                            return Err(fail(
                                call,
                                &site,
                                Code::InternalInvariantViolation,
                                Some(call.cursor_pos()),
                            ));
                        }
                        items.push(value);
                    }
                }
                RepeatTermination::Marker {
                    width_bits,
                    value,
                    parent,
                } => loop {
                    let marker_site = named_site(plan, &spec.name, next_event(event));
                    let pos = call.cursor_pos();
                    let relative = match frame.relative_position(pos) {
                        Ok(relative) => relative,
                        Err(_) => {
                            return Err(fail(
                                call,
                                &marker_site,
                                Code::InternalInvariantViolation,
                                Some(pos),
                            ));
                        }
                    };
                    let window = match call.peek_scalar(
                        frame,
                        marker_site,
                        frame.relative(relative),
                        Scalar::unsigned(width_bits),
                    ) {
                        Ok(window) => window,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    if window == value {
                        if !parent
                            && let Err(diagnostic) = call.read_bits(frame, marker_site, width_bits)
                        {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        break;
                    }
                    if u64::try_from(items.len()).unwrap_or(u64::MAX) >= spec.max_physical {
                        return Err(fail(call, &marker_site, Code::InvalidCount, Some(pos)));
                    }
                    let item_site = named_site(plan, &spec.name, next_event(event));
                    if let Err(diagnostic) = call.charge_repeat_step(item_site) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    let item_start = call.cursor_pos();
                    let scalar = Scalar {
                        width: spec.element.width,
                        bytes: spec.element.byte_order,
                        bits: spec.element.bit_order,
                    };
                    let raw = match call.read_scalar(frame, item_site, scalar) {
                        Ok(raw) => raw,
                        Err(diagnostic) => {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                    };
                    let value = value_from_raw(&spec.element, raw).ok_or_else(|| {
                        fail(
                            call,
                            &item_site,
                            Code::InvalidStructuredValue,
                            Some(item_start),
                        )
                    })?;
                    if items.try_reserve(1).is_err() {
                        return Err(fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(call.cursor_pos()),
                        ));
                    }
                    items.push(value);
                },
                RepeatTermination::End => {
                    while call.cursor_pos().0 < frame.region().end().0 {
                        let remaining = frame
                            .region()
                            .end()
                            .0
                            .checked_sub(call.cursor_pos().0)
                            .ok_or_else(|| {
                                fail(call, &site, Code::InternalInvariantViolation, None)
                            })?;
                        if spec
                            .finish_below_bits
                            .is_some_and(|finish| remaining < finish)
                        {
                            let finish_site = named_site(plan, &spec.name, next_event(event));
                            if let Err(diagnostic) = call.skip_bits(frame, finish_site, remaining) {
                                let budget = call.budget();
                                return Err(exec_error(&diagnostic, budget));
                            }
                            break;
                        }
                        if u64::try_from(items.len()).unwrap_or(u64::MAX) >= spec.max_physical {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidCount,
                                Some(call.cursor_pos()),
                            ));
                        }
                        let item_site = named_site(plan, &spec.name, next_event(event));
                        if let Err(diagnostic) = call.charge_repeat_step(item_site) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        let item_start = call.cursor_pos();
                        let scalar = Scalar {
                            width: spec.element.width,
                            bytes: spec.element.byte_order,
                            bits: spec.element.bit_order,
                        };
                        let raw = match call.read_scalar(frame, item_site, scalar) {
                            Ok(raw) => raw,
                            Err(diagnostic) => {
                                let budget = call.budget();
                                return Err(exec_error(&diagnostic, budget));
                            }
                        };
                        let value = value_from_raw(&spec.element, raw).ok_or_else(|| {
                            fail(
                                call,
                                &item_site,
                                Code::InvalidStructuredValue,
                                Some(item_start),
                            )
                        })?;
                        if items.try_reserve(1).is_err() {
                            return Err(fail(
                                call,
                                &site,
                                Code::InternalInvariantViolation,
                                Some(call.cursor_pos()),
                            ));
                        }
                        if items.try_reserve(1).is_err() {
                            return Err(fail(
                                call,
                                &site,
                                Code::InternalInvariantViolation,
                                Some(call.cursor_pos()),
                            ));
                        }
                        items.push(value);
                    }
                }
            }
            if let Some((min, max)) = spec.size {
                let count = match u64::try_from(items.len()) {
                    Ok(count) => count,
                    Err(_) => {
                        return Err(fail(
                            call,
                            &site,
                            Code::ArithmeticOverflow,
                            Some(call.cursor_pos()),
                        ));
                    }
                };
                if count < min || count > max {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidCount,
                        Some(call.cursor_pos()),
                    ));
                }
            }
            fields.insert(
                spec.field,
                Presence::Present(Value::repeated(spec.field, items)),
            );
            Ok(())
        }
        PlanNode::Sequence {
            children,
            tail,
            checks,
        } => {
            let site = root_site(plan, next_event(event));
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            for child in children {
                let child_site = node_site(plan, *child, next_event(event));
                if let Err(diagnostic) = call.charge_steps(child_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                decode_node(plan, *child, call, frame, event, fields)?;
            }
            if matches!(tail, SequenceTail::Exact) {
                let site = root_site(plan, next_event(event));
                if let Err(diagnostic) = call.exact(frame, site) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            }
            for check in checks {
                if !check.receive {
                    continue;
                }
                let site = check_site(plan, check, next_event(event));
                match &check.op {
                    ExitCheckOp::Comparison(test) => {
                        let passed = eval_decode_test(call, frame, site, test, fields)?;
                        if !passed {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(call.cursor_pos()),
                            ));
                        }
                    }
                    ExitCheckOp::Or(tests) => {
                        let mut satisfied = false;
                        for test in tests {
                            let passed = eval_decode_test(call, frame, site, test, fields)?;
                            if passed {
                                satisfied = true;
                                break;
                            }
                        }
                        if !satisfied {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(call.cursor_pos()),
                            ));
                        }
                    }
                    ExitCheckOp::And(tests) => {
                        let mut satisfied = true;
                        for test in tests {
                            let passed = eval_decode_test(call, frame, site, test, fields)?;
                            if !passed {
                                satisfied = false;
                                break;
                            }
                        }
                        if !satisfied {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(call.cursor_pos()),
                            ));
                        }
                    }
                    ExitCheckOp::Not(test) => {
                        let passed = eval_decode_test(call, frame, site, test, fields)?;
                        if passed {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(call.cursor_pos()),
                            ));
                        }
                    }
                    ExitCheckOp::General(expr) => {
                        if !decode_bool_expr(call, frame, site, expr, fields)? {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(call.cursor_pos()),
                            ));
                        }
                    }
                    ExitCheckOp::AtMostOne(slots) => {
                        let steps = 1u64.checked_add(slots.len() as u64).ok_or_else(|| {
                            fail(
                                call,
                                &site,
                                Code::ArithmeticOverflow,
                                Some(call.cursor_pos()),
                            )
                        })?;
                        if let Err(diagnostic) = call.charge_steps(site, steps) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        let present = slots
                            .iter()
                            .filter(|field| decode_check_present(**field, fields))
                            .count();
                        if present > 1 {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(call.cursor_pos()),
                            ));
                        }
                    }
                    ExitCheckOp::FollowedBy {
                        list,
                        width,
                        a,
                        b,
                        physical,
                        enum_values,
                    }
                    | ExitCheckOp::AdjacentPairs {
                        list,
                        width,
                        a,
                        b,
                        physical,
                        enum_values,
                    } => {
                        let adjacent = matches!(&check.op, ExitCheckOp::AdjacentPairs { .. });
                        let items = decode_repeated_items(*list, fields);
                        let bit = call.cursor_pos();
                        check_ordered_keys(
                            call,
                            site,
                            items,
                            *width,
                            *a,
                            *b,
                            adjacent,
                            enum_values,
                            *physical,
                            bit,
                        )?;
                    }
                }
                if let Err(diagnostic) = call.release_match_witnesses(site) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            }
            Ok(())
        }
    }
}

fn node_measures_token(node: &PlanNode) -> bool {
    !matches!(
        node,
        PlanNode::AtomicGroup { .. }
            | PlanNode::GuardedScalar { .. }
            | PlanNode::GuardedNode { .. }
            | PlanNode::MessageCall { .. }
            | PlanNode::LengthMessageCall { .. }
            | PlanNode::PrefixedMessageCall { .. }
            | PlanNode::EntryDispatch(_)
    )
}

#[allow(clippy::too_many_arguments)]
fn encode_node<'p, 'root>(
    plan: &'p ProfilePlan,
    node: NodeId,
    call: &mut CallState<'root, 'p>,
    frame: &mut crate::wire::Frame<'root>,
    event: &mut u64,
    offset: &mut u64,
    values: &dyn CheckFields,
    consumed: &mut BTreeSet<FieldId>,
) -> Result<(), ExecError> {
    let token = node_measures_token(&plan.nodes[node.0 as usize]);
    let measured_start = if token && call.is_measurement() {
        let Some(start) = frame.region().start().0.checked_add(*offset) else {
            let site = node_site(plan, node, 0);
            return Err(fail(
                call,
                &site,
                Code::ArithmeticOverflow,
                Some(BitOffset(*offset)),
            ));
        };
        Some(start)
    } else {
        None
    };
    let token_slot = measured_start.map(|start| {
        (
            call.begin_measured_token(MeasuredTokenKind::Node, u64::from(node.0)),
            start,
        )
    });
    if token && call.is_emission() {
        let site = node_site(plan, node, 0);
        let Some(start) = call.replay_measured_token(MeasuredTokenKind::Node, u64::from(node.0))
        else {
            return Err(fail(
                call,
                &site,
                Code::InternalInvariantViolation,
                Some(BitOffset(*offset)),
            ));
        };
        if let Err(diagnostic) = call.charge_emission_token(site, BitOffset(start)) {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
    }
    encode_node_inner(plan, node, call, frame, event, offset, values, consumed)?;
    if token && call.is_measurement() {
        let site = node_site(plan, node, 0);
        if let Err(diagnostic) = call.acquire_measured_token(site) {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
        if let Some((slot, start)) = token_slot {
            call.complete_measured_token(slot, start);
        }
    }
    Ok(())
}

#[allow(clippy::too_many_arguments)]
fn encode_node_inner<'p, 'root>(
    plan: &'p ProfilePlan,
    node: NodeId,
    call: &mut CallState<'root, 'p>,
    frame: &mut crate::wire::Frame<'root>,
    event: &mut u64,
    offset: &mut u64,
    values: &dyn CheckFields,
    consumed: &mut BTreeSet<FieldId>,
) -> Result<(), ExecError> {
    match &plan.nodes[node.0 as usize] {
        PlanNode::PrefixedMessageCall {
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
            body,
            ..
        } => {
            let start = *offset;
            let scoped_values = if *scoped {
                let site = named_site(plan, full_name, next_event(event));
                let Some(Value::Message {
                    message_id,
                    fields: child_fields,
                }) = values.check_value(*field)
                else {
                    return Err(fail(
                        call,
                        &site,
                        Code::MissingRequiredField,
                        Some(BitOffset(start)),
                    ));
                };
                if *message_id != *message {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
                let mut map = BTreeMap::new();
                for (id, presence) in child_fields.iter() {
                    if let Presence::Present(value) = presence {
                        map.insert(*id, value.clone());
                    }
                }
                Some(map)
            } else {
                None
            };
            let child_values: &dyn CheckFields = scoped_values
                .as_ref()
                .map_or(values, |map| map as &dyn CheckFields);
            if *unit_bits == 0 {
                let site = named_site(plan, full_name, next_event(event));
                return Err(fail(
                    call,
                    &site,
                    Code::InternalInvariantViolation,
                    Some(BitOffset(start)),
                ));
            }
            let length = *length_units;
            let boundary_site = named_site(plan, full_name, next_event(event));
            if let Err(diagnostic) = call.charge_steps(boundary_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let prefix_site = named_site(plan, full_name, next_event(event));
            let body_start = start.checked_add(*prefix_bits).ok_or_else(|| {
                fail(
                    call,
                    &prefix_site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            if let Some(region_bits) = *region_bits {
                let Some(length) = length else {
                    return Err(fail(
                        call,
                        &prefix_site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                if let Err(diagnostic) = call.write_bits(
                    frame,
                    prefix_site,
                    frame.relative(start),
                    *prefix_bits,
                    length,
                ) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let end = body_start.checked_add(region_bits).ok_or_else(|| {
                    fail(
                        call,
                        &prefix_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
                let origin = frame.region().start().0;
                let abs_start = origin.checked_add(body_start).ok_or_else(|| {
                    fail(
                        call,
                        &prefix_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
                let abs_end = origin.checked_add(end).ok_or_else(|| {
                    fail(
                        call,
                        &prefix_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
                let Ok(region) = Region::new(BitPos(abs_start), BitPos(abs_end)) else {
                    return Err(fail(
                        call,
                        &prefix_site,
                        Code::InvalidSource,
                        Some(BitOffset(start)),
                    ));
                };
                let call_site = named_site(plan, full_name, next_event(event));
                call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        let mut local = 0u64;
                        encode_node(
                            plan,
                            *body,
                            state,
                            child_frame,
                            event,
                            &mut local,
                            child_values,
                            consumed,
                        )?;
                        if local != region_bits {
                            return Err(fail(
                                state,
                                &call_site,
                                Code::InternalInvariantViolation,
                                Some(BitOffset(end)),
                            ));
                        }
                        Ok(())
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
                *offset = end;
            } else {
                let origin = frame.region().start().0;
                let abs_start = origin.checked_add(body_start).ok_or_else(|| {
                    fail(
                        call,
                        &prefix_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
                let abs_parent_end = frame.region().end().0;
                if abs_start > abs_parent_end {
                    return Err(fail(
                        call,
                        &prefix_site,
                        Code::OutOfRegion,
                        Some(BitOffset(start)),
                    ));
                }
                let Ok(region) = Region::new(BitPos(abs_start), BitPos(abs_parent_end)) else {
                    return Err(fail(
                        call,
                        &prefix_site,
                        Code::InvalidSource,
                        Some(BitOffset(start)),
                    ));
                };
                let call_site = named_site(plan, full_name, next_event(event));
                let local = call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        let mut local = 0u64;
                        encode_node(
                            plan,
                            *body,
                            state,
                            child_frame,
                            event,
                            &mut local,
                            child_values,
                            consumed,
                        )?;
                        Ok::<u64, ExecError>(local)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
                let total_bits = local.checked_add(*included_bits).ok_or_else(|| {
                    fail(
                        call,
                        &prefix_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
                if total_bits % *unit_bits != 0 {
                    return Err(fail(
                        call,
                        &prefix_site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                let length = total_bits / *unit_bits;
                if min_units.is_some_and(|minimum| length < minimum)
                    || max_units.is_some_and(|maximum| length > maximum)
                {
                    return Err(fail(
                        call,
                        &prefix_site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                if *prefix_bits < 64 && length >= (1u64 << *prefix_bits) {
                    return Err(fail(
                        call,
                        &prefix_site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                if let Err(diagnostic) = call.write_bits(
                    frame,
                    prefix_site,
                    frame.relative(start),
                    *prefix_bits,
                    length,
                ) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                *offset = body_start.checked_add(local).ok_or_else(|| {
                    fail(
                        call,
                        &prefix_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
            }
            if *scoped {
                consumed.insert(*field);
            }
            Ok(())
        }
        PlanNode::MessageCall {
            message,
            full_name,
            field,
            scoped,
            region_bits,
            at_bit,
            body,
            ..
        } => {
            let site = named_site(plan, full_name, next_event(event));
            assert_at_bit_offset(call, site, *offset, *at_bit)?;
            let start = *offset;
            let scoped_values = if *scoped {
                let Some(Value::Message {
                    message_id,
                    fields: child_fields,
                }) = values.check_value(*field)
                else {
                    return Err(fail(
                        call,
                        &site,
                        Code::MissingRequiredField,
                        Some(BitOffset(start)),
                    ));
                };
                if *message_id != *message {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
                let mut map = BTreeMap::new();
                for (id, presence) in child_fields.iter() {
                    if let Presence::Present(value) = presence {
                        map.insert(*id, value.clone());
                    }
                }
                Some(map)
            } else {
                None
            };
            let child_values: &dyn CheckFields = scoped_values
                .as_ref()
                .map_or(values, |map| map as &dyn CheckFields);
            let end = start.checked_add(*region_bits).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let origin = frame.region().start().0;
            let abs_start = origin.checked_add(start).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let abs_end = origin.checked_add(end).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let Ok(region) = Region::new(BitPos(abs_start), BitPos(abs_end)) else {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidSource,
                    Some(BitOffset(start)),
                ));
            };
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let call_site = named_site(plan, full_name, next_event(event));
            call.with_child_exec(
                frame,
                region,
                call_site,
                |state, child_frame| {
                    let mut local = 0u64;
                    encode_node(
                        plan,
                        *body,
                        state,
                        child_frame,
                        event,
                        &mut local,
                        child_values,
                        consumed,
                    )?;
                    if local != *region_bits {
                        return Err(fail(
                            state,
                            &call_site,
                            Code::InternalInvariantViolation,
                            Some(BitOffset(start)),
                        ));
                    }
                    Ok(())
                },
                |diagnostic, budget| exec_error(diagnostic, budget),
            )?;
            if *scoped {
                consumed.insert(*field);
            }
            *offset = end;
            Ok(())
        }
        PlanNode::LengthMessageCall {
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
            body,
            ..
        } => {
            let site = named_site(plan, full_name, next_event(event));
            let start = *offset;
            let scoped_values = if *scoped {
                let Some(Value::Message {
                    message_id,
                    fields: child_fields,
                }) = values.check_value(*field)
                else {
                    return Err(fail(
                        call,
                        &site,
                        Code::MissingRequiredField,
                        Some(BitOffset(start)),
                    ));
                };
                if *message_id != *message {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
                let mut map = BTreeMap::new();
                for (id, presence) in child_fields.iter() {
                    if let Presence::Present(value) = presence {
                        map.insert(*id, value.clone());
                    }
                }
                Some(map)
            } else {
                None
            };
            let child_values: &dyn CheckFields = scoped_values
                .as_ref()
                .map_or(values, |map| map as &dyn CheckFields);
            let effective_values = encode_effective_values(plan, values);
            let declared = match effective_values
                .as_ref()
                .map_or(values, |map| map as &dyn CheckFields)
                .check_value(*length_field)
            {
                Some(Value::UInt { width, value }) if u64::from(*width) == *length_width => *value,
                Some(Value::SInt { width, value }) if u64::from(*width) == *length_width => {
                    match u64::try_from(*value) {
                        Ok(value) => value,
                        Err(_) => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(start)),
                            ));
                        }
                    }
                }
                _ => {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidConditionState,
                        Some(BitOffset(start)),
                    ));
                }
            };
            if let Some(expected) = *length_units
                && declared != expected
            {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidLength,
                    Some(BitOffset(start)),
                ));
            }
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let variable_region = region_bits.is_none();
            let region_bits = match *region_bits {
                Some(bits) => bits,
                None => declared
                    .checked_mul(*unit_bits)
                    .and_then(|bits| bits.checked_sub(*included_bits))
                    .ok_or_else(|| {
                        fail(call, &site, Code::InvalidLength, Some(BitOffset(start)))
                    })?,
            };
            let end = start.checked_add(region_bits).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let origin = frame.region().start().0;
            let abs_start = origin.checked_add(start).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let abs_end = origin.checked_add(end).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let Ok(region) = Region::new(BitPos(abs_start), BitPos(abs_end)) else {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidSource,
                    Some(BitOffset(start)),
                ));
            };
            let call_site = named_site(plan, full_name, next_event(event));
            call.with_child_exec(
                frame,
                region,
                call_site,
                |state, child_frame| {
                    let mut local = 0u64;
                    encode_node(
                        plan,
                        *body,
                        state,
                        child_frame,
                        event,
                        &mut local,
                        child_values,
                        consumed,
                    )?;
                    if local != region_bits {
                        return Err(fail(
                            state,
                            &call_site,
                            if variable_region {
                                Code::InvalidLength
                            } else {
                                Code::InternalInvariantViolation
                            },
                            Some(BitOffset(start)),
                        ));
                    }
                    Ok(())
                },
                |diagnostic, budget| exec_error(diagnostic, budget),
            )?;
            if *scoped {
                consumed.insert(*field);
            }
            *offset = end;
            Ok(())
        }
        PlanNode::ScalarSpanAssert {
            carrier,
            body,
            prefix_bits,
            ignore_suffix: _,
        } => {
            let start = *offset;
            let carrier_site = field_site(plan, carrier, next_event(event));
            let body_site = field_site(plan, body, next_event(event));
            let Some(value) = values.check_value(body.field) else {
                return Err(fail(
                    call,
                    &body_site,
                    Code::MissingRequiredField,
                    Some(BitOffset(start.saturating_add(carrier.width))),
                ));
            };
            let body_raw = encode_raw(body, value).ok_or_else(|| {
                fail(
                    call,
                    &body_site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start.saturating_add(carrier.width))),
                )
            })?;
            let measured = prefix_bits
                .checked_div(8)
                .and_then(|octets| octets.checked_add(1))
                .ok_or_else(|| {
                    fail(
                        call,
                        &carrier_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
            let measured_fits = carrier.width == 64 || measured < (1u64 << carrier.width);
            if !measured_fits {
                return Err(fail(
                    call,
                    &carrier_site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let carrier_raw = if let Some(carrier_value) = values.check_value(carrier.field) {
                let raw = encode_raw(carrier, carrier_value).ok_or_else(|| {
                    fail(
                        call,
                        &carrier_site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    )
                })?;
                if raw != measured {
                    return Err(fail(
                        call,
                        &carrier_site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                raw
            } else {
                measured
            };
            let compare_site = field_site(plan, carrier, next_event(event));
            if let Err(diagnostic) = call.charge_steps(compare_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let prefix_site = named_site(plan, &body.name, next_event(event));
            if let Err(diagnostic) = call.charge_steps(prefix_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let Err(diagnostic) = call.write_bits(
                frame,
                carrier_site,
                frame.relative(start),
                carrier.width,
                carrier_raw,
            ) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let body_start = start.checked_add(carrier.width).ok_or_else(|| {
                fail(
                    call,
                    &carrier_site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            if let Err(diagnostic) = call.write_bits(
                frame,
                prefix_site,
                frame.relative(body_start),
                *prefix_bits,
                1u64,
            ) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let content_start = body_start.checked_add(*prefix_bits).ok_or_else(|| {
                fail(
                    call,
                    &body_site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(body_start)),
                )
            })?;
            let body_scalar = Scalar {
                width: body.width,
                bytes: body.byte_order,
                bits: body.bit_order,
            };
            if let Err(diagnostic) = call.write_scalar(
                frame,
                body_site,
                frame.relative(content_start),
                body_scalar,
                body_raw,
            ) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(carrier.field);
            consumed.insert(body.field);
            *offset = content_start.checked_add(body.width).ok_or_else(|| {
                fail(
                    call,
                    &body_site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(content_start)),
                )
            })?;
            Ok(())
        }
        PlanNode::SpanAssert { carrier, body } => {
            let start = *offset;
            let carrier_site = field_site(plan, carrier, next_event(event));
            let body_site = named_site(plan, &body.name, next_event(event));
            let Some(value) = values.check_value(body.field) else {
                return Err(fail(
                    call,
                    &body_site,
                    Code::MissingRequiredField,
                    Some(BitOffset(start.saturating_add(carrier.width))),
                ));
            };
            let Value::Bytes(bytes) = value else {
                return Err(fail(
                    call,
                    &body_site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start.saturating_add(carrier.width))),
                ));
            };
            let length = match u64::try_from(bytes.len()) {
                Ok(length) => length,
                Err(_) => {
                    return Err(fail(
                        call,
                        &body_site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start.saturating_add(carrier.width))),
                    ));
                }
            };
            let fits_prefix = body.prefix_bits == 64 || length < (1u64 << body.prefix_bits);
            if !fits_prefix || length < body.min_octets || length > body.max_octets {
                return Err(fail(
                    call,
                    &body_site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start.saturating_add(carrier.width))),
                ));
            }
            if call.is_measurement()
                && let Err(diagnostic) = call.retain_payload_bytes(length, body_site)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let measured = body
                .prefix_bits
                .checked_div(8)
                .and_then(|prefix| prefix.checked_add(length))
                .ok_or_else(|| {
                    fail(
                        call,
                        &carrier_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
            let measured_fits = carrier.width == 64 || measured < (1u64 << carrier.width);
            if !measured_fits {
                return Err(fail(
                    call,
                    &carrier_site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let carrier_raw = if let Some(carrier_value) = values.check_value(carrier.field) {
                let raw = encode_raw(carrier, carrier_value).ok_or_else(|| {
                    fail(
                        call,
                        &carrier_site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    )
                })?;
                if raw != measured {
                    return Err(fail(
                        call,
                        &carrier_site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                raw
            } else {
                measured
            };
            let compare_site = field_site(plan, carrier, next_event(event));
            if let Err(diagnostic) = call.charge_steps(compare_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let prefix_site = named_site(plan, &body.name, next_event(event));
            if let Err(diagnostic) = call.charge_steps(prefix_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let Err(diagnostic) = call.write_bits(
                frame,
                carrier_site,
                frame.relative(start),
                carrier.width,
                carrier_raw,
            ) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let body_start = start.checked_add(carrier.width).ok_or_else(|| {
                fail(
                    call,
                    &carrier_site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let prefix_write_site = named_site(plan, &body.name, next_event(event));
            if let Err(diagnostic) = call.write_bits(
                frame,
                prefix_write_site,
                frame.relative(body_start),
                body.prefix_bits,
                length,
            ) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let content_start = body_start.checked_add(body.prefix_bits).ok_or_else(|| {
                fail(
                    call,
                    &body_site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(body_start)),
                )
            })?;
            let content_site = named_site(plan, &body.name, next_event(event));
            if let Err(diagnostic) =
                call.write_octets(frame, content_site, frame.relative(content_start), bytes)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(carrier.field);
            consumed.insert(body.field);
            *offset = content_start
                .checked_add(length.checked_mul(8).ok_or_else(|| {
                    fail(
                        call,
                        &body_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(content_start)),
                    )
                })?)
                .ok_or_else(|| {
                    fail(
                        call,
                        &body_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(content_start)),
                    )
                })?;
            Ok(())
        }
        PlanNode::Primitive(spec) => {
            if let Some(at) = spec.at_bit {
                let assertion_site = field_site(plan, spec, next_event(event));
                if let Err(diagnostic) = call.charge_steps(assertion_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                if *offset != at {
                    return Err(fail(
                        call,
                        &assertion_site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(*offset)),
                    ));
                }
            }
            let site = field_site(plan, spec, next_event(event));
            let Some(value) = values.check_value(spec.field) else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(*offset)),
                ));
            };
            let Some(raw) = encode_raw(spec, value) else {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(*offset)),
                ));
            };
            consumed.insert(spec.field);
            let scalar = Scalar {
                width: spec.width,
                bytes: spec.byte_order,
                bits: spec.bit_order,
            };
            if let Err(diagnostic) =
                call.write_scalar(frame, site, frame.relative(*offset), scalar, raw)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            *offset = offset.checked_add(spec.width).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(*offset)),
                )
            })?;
            Ok(())
        }
        PlanNode::PaddingBits { bits, value } => {
            let site = root_site(plan, next_event(event));
            let start = *offset;
            if let Err(diagnostic) =
                call.write_bits(frame, site, frame.relative(start), *bits, *value)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            *offset = start.checked_add(*bits).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            Ok(())
        }
        PlanNode::RestOctets(spec) => {
            encode_rest_octets(plan, spec, call, frame, event, offset, values, consumed)
        }
        PlanNode::Bits(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            assert_at_bit_offset(call, site, *offset, spec.at_bit)?;
            let start = *offset;
            let Some(value) = values.check_value(spec.field) else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(start)),
                ));
            };
            let Value::Bits { length, bytes } = value else {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            };
            let expected_octets = usize::try_from(spec.octets).map_err(|_| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            if *length != spec.length_bits || bytes.len() != expected_octets {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let padding = spec
                .octets
                .checked_mul(8)
                .and_then(|bits| bits.checked_sub(spec.length_bits))
                .ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
            if padding > 0 {
                let mask = (1u8 << padding) - 1;
                if bytes.last().is_some_and(|byte| byte & mask != 0) {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
            }
            if let Err(diagnostic) = call.write_octets(frame, site, frame.relative(start), bytes) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(spec.field);
            *offset = match spec
                .octets
                .checked_mul(8)
                .and_then(|bits| start.checked_add(bits))
            {
                Some(end) => end,
                None => {
                    return Err(fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    ));
                }
            };
            Ok(())
        }
        PlanNode::LengthOctets(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            assert_at_bit_offset(call, site, *offset, spec.at_bit)?;
            let start = *offset;
            let Some(value) = values.check_value(spec.field) else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(start)),
                ));
            };
            let Value::Bytes(bytes) = value else {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            };
            let length = u64::try_from(bytes.len()).map_err(|_| {
                fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                )
            })?;
            if length < spec.min_octets || length > spec.max_octets {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let effective_values = encode_effective_values(plan, values);
            let supplied = match effective_values
                .as_ref()
                .map_or(values, |map| map as &dyn CheckFields)
                .check_value(spec.length_field)
            {
                Some(Value::UInt { width, value }) if u64::from(*width) == spec.length_width => {
                    *value
                }
                Some(Value::SInt { width, value }) if u64::from(*width) == spec.length_width => {
                    match u64::try_from(*value) {
                        Ok(value) => value,
                        Err(_) => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(start)),
                            ));
                        }
                    }
                }
                _ => {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidConditionState,
                        Some(BitOffset(start)),
                    ));
                }
            };
            let payload_bits = length.checked_mul(8).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let total_bits = spec
                .included_bits
                .checked_add(payload_bits)
                .ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
            let expected = if spec.unit_bits == 8 {
                if total_bits % 8 != 0 {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                total_bits / 8
            } else {
                total_bits
            };
            if supplied != expected {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidLength,
                    Some(BitOffset(start)),
                ));
            }
            if call.is_measurement()
                && let Err(diagnostic) = call.retain_payload_bytes(length, site)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let Err(diagnostic) = call.write_octets(frame, site, frame.relative(start), bytes) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(spec.field);
            *offset = start
                .checked_add(length.checked_mul(8).ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?)
                .ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
            Ok(())
        }
        PlanNode::PrefixedOctets(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            assert_at_bit_offset(call, site, *offset, spec.at_bit)?;
            let start = *offset;
            let Some(value) = values.check_value(spec.field) else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(start)),
                ));
            };
            let Value::Bytes(bytes) = value else {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            };
            let length = u64::try_from(bytes.len()).map_err(|_| {
                fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                )
            })?;
            let included_octets = spec.included_bits / 8;
            let prefix_value = included_octets.checked_add(length).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let fits_prefix = spec.prefix_bits == 64 || prefix_value < (1u64 << spec.prefix_bits);
            if !fits_prefix || length < spec.min_octets || length > spec.max_octets {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            if call.is_measurement()
                && let Err(diagnostic) = call.retain_payload_bytes(length, site)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let prefix_site = named_site(plan, &spec.name, next_event(event));
            if let Err(diagnostic) = call.write_bits(
                frame,
                prefix_site,
                frame.relative(start),
                spec.prefix_bits,
                prefix_value,
            ) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let body_start = start.checked_add(spec.prefix_bits).ok_or_else(|| {
                fail(
                    call,
                    &prefix_site,
                    Code::ArithmeticOverflow,
                    Some(BitOffset(start)),
                )
            })?;
            let body_site = named_site(plan, &spec.name, next_event(event));
            if let Err(diagnostic) =
                call.write_octets(frame, body_site, frame.relative(body_start), bytes)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(spec.field);
            *offset = body_start
                .checked_add(length.checked_mul(8).ok_or_else(|| {
                    fail(
                        call,
                        &body_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(body_start)),
                    )
                })?)
                .ok_or_else(|| {
                    fail(
                        call,
                        &body_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(body_start)),
                    )
                })?;
            Ok(())
        }
        PlanNode::Octets(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            assert_at_bit_offset(call, site, *offset, spec.at_bit)?;
            let Some(value) = values.check_value(spec.field) else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(*offset)),
                ));
            };
            let Value::Bytes(bytes) = value else {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(*offset)),
                ));
            };
            if u64::try_from(bytes.len()).ok() != Some(spec.octets) {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(*offset)),
                ));
            }
            if let Err(diagnostic) = call.write_octets(frame, site, frame.relative(*offset), bytes)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(spec.field);
            *offset = offset
                .checked_add(spec.octets.checked_mul(8).ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(*offset)),
                    )
                })?)
                .ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(*offset)),
                    )
                })?;
            Ok(())
        }
        PlanNode::AtomicGroup { members, width } => {
            let start = *offset;
            let group_site = node_site(plan, node, next_event(event));
            let mut word = 0u64;
            let mut member_offset = start;
            for member in members {
                let member_site = field_site(plan, member, next_event(event));
                let member_slot = if call.is_measurement() {
                    Some(call.begin_measured_token(
                        MeasuredTokenKind::AtomicMember,
                        u64::from(member.field.0),
                    ))
                } else {
                    None
                };
                if call.is_emission() {
                    let Some(measured_start) = call.replay_measured_token(
                        MeasuredTokenKind::AtomicMember,
                        u64::from(member.field.0),
                    ) else {
                        return Err(fail(
                            call,
                            &member_site,
                            Code::InternalInvariantViolation,
                            Some(BitOffset(member_offset)),
                        ));
                    };
                    if let Err(diagnostic) =
                        call.charge_emission_token(member_site, BitOffset(measured_start))
                    {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                }
                let Some(value) = values.check_value(member.field) else {
                    return Err(fail(
                        call,
                        &member_site,
                        Code::MissingRequiredField,
                        Some(BitOffset(member_offset)),
                    ));
                };
                if !call.is_emission()
                    && let Err(diagnostic) = call.charge_steps(member_site, 1)
                {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let Some(raw) = encode_raw(member, value) else {
                    return Err(fail(
                        call,
                        &member_site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(member_offset)),
                    ));
                };
                consumed.insert(member.field);
                if call.is_measurement()
                    && let Err(diagnostic) = call.acquire_measured_token(member_site)
                {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                if call.is_measurement() {
                    let Some(measured_start) = frame.region().start().0.checked_add(member_offset)
                    else {
                        return Err(fail(
                            call,
                            &member_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(member_offset)),
                        ));
                    };
                    if let Some(slot) = member_slot {
                        call.complete_measured_token(slot, measured_start);
                    }
                }
                word = word.checked_shl(member.width as u32).ok_or_else(|| {
                    fail(
                        call,
                        &member_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(member_offset)),
                    )
                })?;
                word |= raw;
                member_offset = member_offset.checked_add(member.width).ok_or_else(|| {
                    fail(
                        call,
                        &member_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(member_offset)),
                    )
                })?;
            }
            if member_offset != start.saturating_add(*width) {
                return Err(fail(
                    call,
                    &group_site,
                    Code::InternalInvariantViolation,
                    Some(BitOffset(start)),
                ));
            }
            if let Err(diagnostic) =
                call.write_bits(frame, group_site, frame.relative(start), *width, word)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            *offset = member_offset;
            Ok(())
        }
        PlanNode::InlineChoice(spec) => {
            let start = *offset;
            let site = spec
                .arms
                .first()
                .map(|arm| field_site(plan, &arm.spec, next_event(event)))
                .unwrap_or_else(|| root_site(plan, next_event(event)));
            let arm = if call.is_emission() {
                let Some(index) = call.replay_decision() else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                let Some(arm) = usize::try_from(index)
                    .ok()
                    .and_then(|index| spec.arms.get(index))
                else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                arm
            } else {
                let mut supplied = spec
                    .arms
                    .iter()
                    .enumerate()
                    .filter(|(_, arm)| values.check_present(arm.spec.field));
                let Some((index, arm)) = supplied.next() else {
                    return Err(fail(
                        call,
                        &site,
                        Code::MissingRequiredField,
                        Some(BitOffset(start)),
                    ));
                };
                if supplied.next().is_some() {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
                if call.is_measurement() {
                    call.record_decision(index as u64);
                }
                arm
            };
            let Some(value) = values.check_value(arm.spec.field) else {
                return Err(fail(
                    call,
                    &site,
                    Code::InternalInvariantViolation,
                    Some(BitOffset(start)),
                ));
            };
            let raw = encode_raw(&arm.spec, value).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                )
            })?;
            let shift = spec
                .arm_width
                .checked_sub(spec.bit_offset)
                .and_then(|remaining| remaining.checked_sub(spec.bit_width))
                .ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    )
                })?;
            let mask = if spec.bit_width == 64 {
                u64::MAX
            } else {
                (1u64 << spec.bit_width) - 1
            };
            if ((raw >> shift) & mask) != arm.case {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let row_site = field_site(plan, &arm.spec, next_event(event));
            if let Err(diagnostic) = call.charge_steps(row_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let scalar = Scalar {
                width: arm.spec.width,
                bytes: arm.spec.byte_order,
                bits: arm.spec.bit_order,
            };
            if let Err(diagnostic) =
                call.write_scalar(frame, row_site, frame.relative(start), scalar, raw)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(arm.spec.field);
            *offset = match start.checked_add(spec.arm_width) {
                Some(end) => end,
                None => {
                    return Err(fail(
                        call,
                        &row_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    ));
                }
            };
            Ok(())
        }
        PlanNode::GuardedScalar { spec, guard } => {
            let site = field_site(plan, spec, next_event(event));
            let start = *offset;
            let supplied = values.check_value(spec.field);
            let presence_values = encode_effective_values(plan, values);
            let active = if call.is_emission() {
                let Some(decision) = call.replay_decision() else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                decision != 0
            } else {
                let active = encode_guard_expr(
                    call,
                    site,
                    &guard.send,
                    presence_values
                        .as_ref()
                        .map_or(values, |map| map as &dyn CheckFields),
                    BitOffset(start),
                )?;
                if call.is_measurement() {
                    call.record_decision(u64::from(active));
                }
                active
            };
            if !active {
                if supplied.is_some() {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
                return Ok(());
            }
            let measured_start = if call.is_measurement() {
                let Some(measured_start) = frame.region().start().0.checked_add(start) else {
                    return Err(fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    ));
                };
                Some((
                    call.begin_measured_token(MeasuredTokenKind::Node, u64::from(node.0)),
                    measured_start,
                ))
            } else {
                None
            };
            if call.is_emission() {
                let Some(measured_start) =
                    call.replay_measured_token(MeasuredTokenKind::Node, u64::from(node.0))
                else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                if let Err(diagnostic) = call.charge_emission_token(site, BitOffset(measured_start))
                {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            }
            if let Some(at) = spec.at_bit {
                let assertion_site = field_site(plan, spec, next_event(event));
                if let Err(diagnostic) = call.charge_steps(assertion_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                if start != at {
                    return Err(fail(
                        call,
                        &assertion_site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
            }
            let Some(value) = supplied else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(start)),
                ));
            };
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let raw = encode_raw(spec, value).ok_or_else(|| {
                fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                )
            })?;
            if call.is_measurement()
                && let Err(diagnostic) = call.acquire_measured_token(site)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            if call.is_measurement()
                && let Some((slot, measured_start)) = measured_start
            {
                call.complete_measured_token(slot, measured_start);
            }
            let scalar = Scalar {
                width: spec.width,
                bytes: spec.byte_order,
                bits: spec.bit_order,
            };
            if let Err(diagnostic) =
                call.write_scalar(frame, site, frame.relative(start), scalar, raw)
            {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            consumed.insert(spec.field);
            *offset = match start.checked_add(spec.width) {
                Some(end) => end,
                None => {
                    return Err(fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    ));
                }
            };
            Ok(())
        }
        PlanNode::TableChoice(spec) => {
            let site = named_site(plan, &spec.selector_name, next_event(event));
            let start = *offset;
            if spec
                .selectors
                .iter()
                .any(|selector| matches!(selector, TableSelector::Peek { .. }))
            {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let row = if call.is_emission() {
                let Some(index) = call.replay_decision() else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                let Some(row) = usize::try_from(index)
                    .ok()
                    .and_then(|index| spec.rows.get(index))
                else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                row
            } else {
                let selector = if spec.prefix_bits.is_some() {
                    let all_supplied: Vec<_> = spec
                        .rows
                        .iter()
                        .filter(|row| {
                            row.body_fields.iter().any(|field| {
                                values.check_present(*field) && !consumed.contains(field)
                            })
                        })
                        .collect();
                    let writable_supplied: Vec<_> = all_supplied
                        .iter()
                        .copied()
                        .filter(|row| !row.receive_only)
                        .collect();
                    let mut supplied = if writable_supplied.is_empty() {
                        all_supplied.into_iter()
                    } else {
                        writable_supplied.into_iter()
                    };
                    let supplied_row = supplied.next();
                    if supplied.next().is_some() {
                        return Err(fail(
                            call,
                            &site,
                            Code::InvalidStructuredValue,
                            Some(BitOffset(start)),
                        ));
                    }
                    match supplied_row {
                        Some(row) => row.case,
                        None => match spec.rows.iter().find(|row| {
                            row.otherwise
                                && row.spec.is_none()
                                && !row.skip
                                && !row.unsupported
                                && !row.denied
                        }) {
                            Some(row) => row.case,
                            None => {
                                return Err(fail(
                                    call,
                                    &site,
                                    Code::MissingRequiredField,
                                    Some(BitOffset(start)),
                                ));
                            }
                        },
                    }
                } else {
                    let selector_steps = table_selector_steps(&spec.selectors);
                    if let Err(diagnostic) = call.charge_steps(site, selector_steps) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    let effective_values = encode_effective_values(plan, values);
                    let Some(selector) = encode_table_selector(
                        &spec.selectors,
                        effective_values
                            .as_ref()
                            .map_or(values, |map| map as &dyn CheckFields),
                    ) else {
                        return Err(fail(
                            call,
                            &site,
                            Code::InvalidConditionState,
                            Some(BitOffset(start)),
                        ));
                    };
                    selector
                };
                let inverse_site =
                    ruled_site(plan, &spec.selector_name, "inverse", next_event(event));
                if let Err(diagnostic) = call.charge_steps(inverse_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let mut selected = None;
                for row in &spec.rows {
                    if row.otherwise {
                        continue;
                    }
                    let row_site =
                        ruled_site(plan, &spec.selector_name, &row.row_id, next_event(event));
                    if let Err(diagnostic) = call.charge_steps(row_site, 1) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    if (selector & row.mask) == row.case {
                        selected = Some(row);
                        break;
                    }
                }
                if selected.is_none() {
                    selected = spec.rows.iter().find(|row| row.otherwise);
                }
                let Some(row) = selected else {
                    return Err(fail(
                        call,
                        &site,
                        Code::UnknownWireDiscriminator,
                        Some(BitOffset(start)),
                    ));
                };
                if call.is_measurement() {
                    let index = spec
                        .rows
                        .iter()
                        .position(|candidate| std::ptr::eq(candidate, row))
                        .unwrap_or(0);
                    call.record_decision(index as u64);
                }
                row
            };
            let selector = row.case;
            if row.unsupported {
                return Err(fail(call, &site, Code::Unsupported, Some(BitOffset(start))));
            }
            if row.denied {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            if let Some(limit) = row.limit {
                let Some(arm) = &row.spec else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                let Some(rank) = call.row_occurrence_rank(arm.field()) else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                if rank > limit {
                    return Err(fail(
                        call,
                        &site,
                        Code::ExcessOccurrence,
                        Some(BitOffset(start)),
                    ));
                }
            }
            if row.skip {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            if row.receive_only {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let Some(arm) = &row.spec else {
                if spec
                    .arm_fields
                    .iter()
                    .any(|field| values.check_present(*field) && !consumed.contains(field))
                {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
                return Ok(());
            };
            if spec.rows.iter().any(|other| {
                other.body_fields.iter().any(|field| {
                    !row.body_fields.contains(field)
                        && values.check_present(*field)
                        && !consumed.contains(field)
                })
            }) {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let message_node = match arm {
                TableArmSpec::Message { plan_node, .. }
                | TableArmSpec::LengthMessage { plan_node, .. }
                | TableArmSpec::PrefixedMessage { plan_node, .. } => Some(*plan_node),
                _ => None,
            };
            let message_value = if message_node.is_some() {
                None
            } else {
                let Some(value) = values.check_value(arm.field()) else {
                    return Err(fail(
                        call,
                        &site,
                        Code::MissingRequiredField,
                        Some(BitOffset(start)),
                    ));
                };
                Some(value)
            };
            let arm_site = named_site(plan, arm.name(), next_event(event));
            if let Err(diagnostic) = call.charge_steps(arm_site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            let prepared = match message_value {
                Some(value) => Some(prepare_table_arm(arm, value).ok_or_else(|| {
                    fail(
                        call,
                        &arm_site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    )
                })?),
                None => None,
            };
            if let Some(PreparedTableArm::LengthOctets {
                expected_length, ..
            }) = &prepared
            {
                let TableArmSpec::LengthOctets(spec) = arm else {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                let effective_values = encode_effective_values(plan, values);
                let supplied = match effective_values
                    .as_ref()
                    .map_or(values, |map| map as &dyn CheckFields)
                    .check_value(spec.length_field)
                {
                    Some(Value::UInt { width, value })
                        if u64::from(*width) == spec.length_width =>
                    {
                        *value
                    }
                    Some(Value::SInt { width, value })
                        if u64::from(*width) == spec.length_width =>
                    {
                        match u64::try_from(*value) {
                            Ok(value) => value,
                            Err(_) => {
                                return Err(fail(
                                    call,
                                    &arm_site,
                                    Code::InvalidConditionState,
                                    Some(BitOffset(start)),
                                ));
                            }
                        }
                    }
                    _ => {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InvalidConditionState,
                            Some(BitOffset(start)),
                        ));
                    }
                };
                if supplied != *expected_length {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
            }
            let mut arm_start = start;
            if let Some(prefix_bits) = spec.prefix_bits {
                if let Err(diagnostic) = call.write_bits(
                    frame,
                    site,
                    frame.relative(arm_start),
                    prefix_bits,
                    selector,
                ) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                arm_start = match arm_start.checked_add(prefix_bits) {
                    Some(offset) => offset,
                    None => {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        ));
                    }
                };
            }
            if let Some(frame_bits) = row.frame_prefix_bits {
                arm_start = encode_table_row_prefix(
                    plan, spec, row, arm, call, frame, event, arm_start, frame_bits,
                )?;
            }
            if let Some(message_node) = message_node {
                let Some(node) = message_node else {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(arm_start)),
                    ));
                };
                if let TableArmSpec::LengthMessage {
                    length_field,
                    length_width,
                    unit_bits,
                    included_bits,
                    length_units,
                    width,
                    ..
                } = arm
                {
                    let effective_values = encode_effective_values(plan, values);
                    let declared = match effective_values
                        .as_ref()
                        .map_or(values, |map| map as &dyn CheckFields)
                        .check_value(*length_field)
                    {
                        Some(Value::UInt {
                            width: actual,
                            value,
                        }) if u64::from(*actual) == *length_width => *value,
                        Some(Value::SInt {
                            width: actual,
                            value,
                        }) if u64::from(*actual) == *length_width => match u64::try_from(*value) {
                            Ok(value) => value,
                            Err(_) => {
                                return Err(fail(
                                    call,
                                    &arm_site,
                                    Code::InvalidConditionState,
                                    Some(BitOffset(arm_start)),
                                ));
                            }
                        },
                        _ => {
                            return Err(fail(
                                call,
                                &arm_site,
                                Code::InvalidConditionState,
                                Some(BitOffset(arm_start)),
                            ));
                        }
                    };
                    if length_units.is_some_and(|expected| declared != expected) {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InvalidLength,
                            Some(BitOffset(arm_start)),
                        ));
                    }
                    let region_bits = match width {
                        Some(width) => *width,
                        None => declared
                            .checked_mul(*unit_bits)
                            .and_then(|bits| bits.checked_sub(*included_bits))
                            .ok_or_else(|| {
                                fail(
                                    call,
                                    &arm_site,
                                    Code::InvalidLength,
                                    Some(BitOffset(arm_start)),
                                )
                            })?,
                    };
                    let origin = frame.region().start().0;
                    let abs_start = origin.checked_add(arm_start).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    let abs_end = abs_start.checked_add(region_bits).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    if abs_end > frame.region().end().0 {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::OutOfRegion,
                            Some(BitOffset(arm_start)),
                        ));
                    }
                    let Ok(region) = Region::new(BitPos(abs_start), BitPos(abs_end)) else {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InvalidSource,
                            Some(BitOffset(arm_start)),
                        ));
                    };
                    let call_site = named_site(plan, arm.name(), next_event(event));
                    let local = call.with_child_exec(
                        frame,
                        region,
                        call_site,
                        |state, child_frame| {
                            let mut local = 0u64;
                            encode_node(
                                plan,
                                NodeId(node),
                                state,
                                child_frame,
                                event,
                                &mut local,
                                values,
                                consumed,
                            )?;
                            Ok::<u64, ExecError>(local)
                        },
                        |diagnostic, budget| exec_error(diagnostic, budget),
                    )?;
                    if local != region_bits {
                        return Err(fail(
                            call,
                            &arm_site,
                            if width.is_none() {
                                Code::InvalidLength
                            } else {
                                Code::InternalInvariantViolation
                            },
                            Some(BitOffset(arm_start)),
                        ));
                    }
                    *offset = arm_start.checked_add(region_bits).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    if let Some(frame_bits) = row.frame_prefix_bits {
                        write_deferred_row_prefix(
                            plan,
                            spec,
                            row,
                            arm_site,
                            call,
                            frame,
                            event,
                            arm_start,
                            region_bits,
                            frame_bits,
                        )?;
                    }
                    return Ok(());
                }
                if let TableArmSpec::PrefixedMessage {
                    prefix_bits,
                    unit_bits,
                    included_bits,
                    min_units,
                    max_units,
                    ..
                } = arm
                {
                    let origin = frame.region().start().0;
                    let body_start = arm_start.checked_add(*prefix_bits).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    let abs_start = origin.checked_add(body_start).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    let available =
                        frame
                            .region()
                            .end()
                            .0
                            .checked_sub(abs_start)
                            .ok_or_else(|| {
                                fail(
                                    call,
                                    &arm_site,
                                    Code::OutOfRegion,
                                    Some(BitOffset(arm_start)),
                                )
                            })?;
                    let max_bits = max_units
                        .checked_mul(*unit_bits)
                        .and_then(|bits| bits.checked_sub(*included_bits))
                        .ok_or_else(|| {
                            fail(
                                call,
                                &arm_site,
                                Code::InvalidLength,
                                Some(BitOffset(arm_start)),
                            )
                        })?;
                    let region_bits = available.min(max_bits);
                    let abs_end = abs_start.checked_add(region_bits).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    let Ok(region) = Region::new(BitPos(abs_start), BitPos(abs_end)) else {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InvalidSource,
                            Some(BitOffset(arm_start)),
                        ));
                    };
                    let call_site = named_site(plan, arm.name(), next_event(event));
                    let local = call.with_child_exec(
                        frame,
                        region,
                        call_site,
                        |state, child_frame| {
                            let mut local = 0u64;
                            encode_node(
                                plan,
                                NodeId(node),
                                state,
                                child_frame,
                                event,
                                &mut local,
                                values,
                                consumed,
                            )?;
                            Ok::<u64, ExecError>(local)
                        },
                        |diagnostic, budget| exec_error(diagnostic, budget),
                    )?;
                    let total_bits = local.checked_add(*included_bits).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    if total_bits % *unit_bits != 0 {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InvalidLength,
                            Some(BitOffset(arm_start)),
                        ));
                    }
                    let length = total_bits / *unit_bits;
                    if length < *min_units || length > *max_units {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InvalidLength,
                            Some(BitOffset(arm_start)),
                        ));
                    }
                    if *prefix_bits < 64 && length >= (1u64 << *prefix_bits) {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InvalidLength,
                            Some(BitOffset(arm_start)),
                        ));
                    }
                    if let Err(diagnostic) = call.write_bits(
                        frame,
                        arm_site,
                        frame.relative(arm_start),
                        *prefix_bits,
                        length,
                    ) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    *offset = body_start.checked_add(local).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    if let Some(frame_bits) = row.frame_prefix_bits {
                        let arm_bits = prefix_bits.checked_add(local).ok_or_else(|| {
                            fail(
                                call,
                                &arm_site,
                                Code::ArithmeticOverflow,
                                Some(BitOffset(arm_start)),
                            )
                        })?;
                        write_deferred_row_prefix(
                            plan, spec, row, arm_site, call, frame, event, arm_start, arm_bits,
                            frame_bits,
                        )?;
                    }
                    return Ok(());
                }
                encode_node(
                    plan,
                    NodeId(node),
                    call,
                    frame,
                    event,
                    &mut arm_start,
                    values,
                    consumed,
                )?;
                *offset = arm_start;
                return Ok(());
            }
            let Some(prepared) = prepared else {
                return Err(fail(
                    call,
                    &arm_site,
                    Code::InternalInvariantViolation,
                    Some(BitOffset(arm_start)),
                ));
            };
            if call.is_measurement() {
                let payload = match &prepared {
                    PreparedTableArm::PrefixedOctets { bytes, .. }
                    | PreparedTableArm::LengthOctets { bytes, .. }
                    | PreparedTableArm::RowBoundedOctets { bytes } => bytes.len(),
                    _ => 0,
                };
                let payload = match u64::try_from(payload) {
                    Ok(payload) => payload,
                    Err(_) => {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        ));
                    }
                };
                if let Err(diagnostic) = call.retain_payload_bytes(payload, arm_site) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            }
            let mut arm_bits = arm.width();
            match prepared {
                PreparedTableArm::Scalar(raw) => {
                    let TableArmSpec::Scalar(spec) = arm else {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InternalInvariantViolation,
                            Some(BitOffset(arm_start)),
                        ));
                    };
                    let scalar = Scalar {
                        width: spec.width,
                        bytes: spec.byte_order,
                        bits: spec.bit_order,
                    };
                    if let Err(diagnostic) =
                        call.write_scalar(frame, arm_site, frame.relative(arm_start), scalar, raw)
                    {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                }
                PreparedTableArm::Octets(bytes) | PreparedTableArm::Bits(bytes) => {
                    if let Err(diagnostic) =
                        call.write_octets(frame, arm_site, frame.relative(arm_start), bytes)
                    {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                }
                PreparedTableArm::LengthOctets { bytes, .. }
                | PreparedTableArm::RowBoundedOctets { bytes } => {
                    if let Err(diagnostic) =
                        call.write_octets(frame, arm_site, frame.relative(arm_start), bytes)
                    {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    arm_bits = u64::try_from(bytes.len())
                        .ok()
                        .and_then(|length| length.checked_mul(8))
                        .ok_or_else(|| {
                            fail(
                                call,
                                &arm_site,
                                Code::ArithmeticOverflow,
                                Some(BitOffset(arm_start)),
                            )
                        })?;
                }
                PreparedTableArm::PrefixedOctets {
                    bytes,
                    prefix_value,
                } => {
                    let TableArmSpec::PrefixedOctets(spec) = arm else {
                        return Err(fail(
                            call,
                            &arm_site,
                            Code::InternalInvariantViolation,
                            Some(BitOffset(arm_start)),
                        ));
                    };
                    if let Err(diagnostic) = call.write_bits(
                        frame,
                        arm_site,
                        frame.relative(arm_start),
                        spec.prefix_bits,
                        prefix_value,
                    ) {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    let body_start = arm_start.checked_add(spec.prefix_bits).ok_or_else(|| {
                        fail(
                            call,
                            &arm_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(arm_start)),
                        )
                    })?;
                    if let Err(diagnostic) =
                        call.write_octets(frame, arm_site, frame.relative(body_start), bytes)
                    {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    arm_bits = spec
                        .prefix_bits
                        .checked_add(
                            u64::try_from(bytes.len())
                                .ok()
                                .and_then(|length| length.checked_mul(8))
                                .ok_or_else(|| {
                                    fail(
                                        call,
                                        &arm_site,
                                        Code::ArithmeticOverflow,
                                        Some(BitOffset(arm_start)),
                                    )
                                })?,
                        )
                        .ok_or_else(|| {
                            fail(
                                call,
                                &arm_site,
                                Code::ArithmeticOverflow,
                                Some(BitOffset(arm_start)),
                            )
                        })?;
                }
            }
            if let Some(frame_bits) = row.frame_prefix_bits
                && matches!(
                    arm,
                    TableArmSpec::PrefixedOctets(_)
                        | TableArmSpec::LengthOctets(_)
                        | TableArmSpec::RowBoundedOctets(_)
                )
            {
                write_deferred_row_prefix(
                    plan, spec, row, arm_site, call, frame, event, arm_start, arm_bits, frame_bits,
                )?;
            }
            consumed.insert(arm.field());
            *offset = match arm_start.checked_add(arm_bits) {
                Some(end) => end,
                None => {
                    return Err(fail(
                        call,
                        &arm_site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(arm_start)),
                    ));
                }
            };
            Ok(())
        }
        PlanNode::RepeatedPrefixedMessage {
            field,
            message,
            name,
            length_field,
            prefix_bits,
            extra_bits,
            min_octets,
            max_octets,
            min_physical,
            max_physical,
            size,
            body,
        } => {
            let site = named_site(plan, name, next_event(event));
            let Some(Value::Repeated {
                field: actual,
                items,
            }) = values.check_value(*field)
            else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(*offset)),
                ));
            };
            if actual != field {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(*offset)),
                ));
            }
            if (items.len() as u64) < *min_physical {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(*offset)),
                ));
            }
            if (items.len() as u64) > *max_physical {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidCount,
                    Some(BitOffset(*offset)),
                ));
            }
            if size
                .is_some_and(|(min, max)| (items.len() as u64) < min || (items.len() as u64) > max)
            {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidCount,
                    Some(BitOffset(*offset)),
                ));
            }
            for item in items {
                let Value::Message {
                    message_id,
                    fields: item_fields,
                } = item
                else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(*offset)),
                    ));
                };
                if *message_id != *message {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(*offset)),
                    ));
                }
                let supplied_length = if let Some(length_field) = length_field {
                    match item_fields.get(*length_field) {
                        Some(Presence::Present(Value::UInt { width, value }))
                            if u64::from(*width) == *prefix_bits =>
                        {
                            Some(*value)
                        }
                        Some(Presence::Present(_)) => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidStructuredValue,
                                Some(BitOffset(*offset)),
                            ));
                        }
                        _ => None,
                    }
                } else {
                    None
                };
                let mut item_values = BTreeMap::new();
                for (id, presence) in item_fields.iter() {
                    if length_field.is_some_and(|field| id == &field) {
                        continue;
                    }
                    if let Presence::Present(value) = presence {
                        item_values.insert(*id, value.clone());
                    }
                }
                let start = *offset;
                let origin = frame.region().start().0;
                let prefix_bits = *prefix_bits;
                let body_start = start.checked_add(prefix_bits).ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
                let abs_start = origin.checked_add(body_start).ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
                let available = frame
                    .region()
                    .end()
                    .0
                    .checked_sub(abs_start)
                    .ok_or_else(|| fail(call, &site, Code::OutOfRegion, Some(BitOffset(start))))?;
                let max_bits = max_octets
                    .checked_mul(8)
                    .and_then(|bits| bits.checked_add(*extra_bits))
                    .ok_or_else(|| {
                        fail(
                            call,
                            &site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(start)),
                        )
                    })?;
                let region_bits = available.min(max_bits);
                let abs_end = abs_start.checked_add(region_bits).ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
                let Ok(region) = Region::new(BitPos(abs_start), BitPos(abs_end)) else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidSource,
                        Some(BitOffset(start)),
                    ));
                };
                if let Err(diagnostic) = call.charge_steps(site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let call_site = named_site(plan, name, next_event(event));
                let local = call.with_child_exec(
                    frame,
                    region,
                    call_site,
                    |state, child_frame| {
                        let mut local = 0u64;
                        encode_node(
                            plan,
                            *body,
                            state,
                            child_frame,
                            event,
                            &mut local,
                            &item_values,
                            consumed,
                        )?;
                        Ok::<u64, ExecError>(local)
                    },
                    |diagnostic, budget| exec_error(diagnostic, budget),
                )?;
                if local < *extra_bits {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                let measured = local - *extra_bits;
                if measured % 8 != 0 {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                let length = measured / 8;
                if length < *min_octets || length > *max_octets {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                if prefix_bits < 64 && length >= (1u64 << prefix_bits) {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                if supplied_length.is_some_and(|supplied| supplied != length) {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidLength,
                        Some(BitOffset(start)),
                    ));
                }
                if let Err(diagnostic) =
                    call.write_bits(frame, site, frame.relative(start), prefix_bits, length)
                {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                *offset = body_start.checked_add(local).ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(start)),
                    )
                })?;
            }
            consumed.insert(*field);
            Ok(())
        }
        PlanNode::RepeatedMessage {
            field,
            message,
            name,
            termination,
            element_bits,
            min_physical,
            max_physical,
            size,
            finish_below_bits: _,
            count_map,
            logical_field,
            body,
        } => {
            let site = named_site(plan, name, next_event(event));
            let Some(Value::Repeated {
                field: actual,
                items,
            }) = values.check_value(*field)
            else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(*offset)),
                ));
            };
            if actual != field {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(*offset)),
                ));
            }
            let count = u64::try_from(items.len()).map_err(|_| {
                fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(*offset)),
                )
            })?;
            if count < *min_physical {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(*offset)),
                ));
            }
            if count > *max_physical {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidCount,
                    Some(BitOffset(*offset)),
                ));
            }
            if size.is_some_and(|(min, max)| count < min || count > max) {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidCount,
                    Some(BitOffset(*offset)),
                ));
            }
            match termination {
                RepeatTermination::End => {}
                RepeatTermination::FixedCount { count: fixed } => {
                    if count != *fixed {
                        return Err(fail(
                            call,
                            &site,
                            Code::InvalidStructuredValue,
                            Some(BitOffset(*offset)),
                        ));
                    }
                }
                RepeatTermination::CountPrefix { prefix_bits } => {
                    if *prefix_bits == 0 || *prefix_bits > 64 {
                        return Err(fail(
                            call,
                            &site,
                            Code::InternalInvariantViolation,
                            Some(BitOffset(*offset)),
                        ));
                    }
                    let (code, logical) = if count_map.is_empty() {
                        (count, count)
                    } else {
                        let Some(row) = count_map.iter().find(|row| row.physical == count) else {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidStructuredValue,
                                Some(BitOffset(*offset)),
                            ));
                        };
                        (row.code, row.logical)
                    };
                    if let Some((field, width)) = logical_field {
                        let effective_values = encode_effective_values(plan, values);
                        let actual = match effective_values
                            .as_ref()
                            .map_or(values, |map| map as &dyn CheckFields)
                            .check_value(*field)
                        {
                            Some(Value::UInt {
                                width: actual,
                                value,
                            }) if u64::from(*actual) == *width => *value,
                            Some(Value::SInt {
                                width: actual,
                                value,
                            }) if u64::from(*actual) == *width => match u64::try_from(*value) {
                                Ok(value) => value,
                                Err(_) => {
                                    return Err(fail(
                                        call,
                                        &site,
                                        Code::InvalidConditionState,
                                        Some(BitOffset(*offset)),
                                    ));
                                }
                            },
                            _ => {
                                return Err(fail(
                                    call,
                                    &site,
                                    Code::InvalidConditionState,
                                    Some(BitOffset(*offset)),
                                ));
                            }
                        };
                        if actual != logical {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(*offset)),
                            ));
                        }
                    }
                    if *prefix_bits < 64 && code >= (1u64 << *prefix_bits) {
                        return Err(fail(
                            call,
                            &site,
                            Code::InvalidCount,
                            Some(BitOffset(*offset)),
                        ));
                    }
                    let start = *offset;
                    if let Err(diagnostic) =
                        call.write_bits(frame, site, frame.relative(start), *prefix_bits, code)
                    {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    *offset = start.checked_add(*prefix_bits).ok_or_else(|| {
                        fail(
                            call,
                            &site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(start)),
                        )
                    })?;
                }
                RepeatTermination::FieldRef { field, width } => {
                    let start = *offset;
                    let effective_values = encode_effective_values(plan, values);
                    let referenced = match effective_values
                        .as_ref()
                        .map_or(values, |map| map as &dyn CheckFields)
                        .check_value(*field)
                    {
                        Some(Value::UInt {
                            width: actual,
                            value,
                        }) if u64::from(*actual) == *width => *value,
                        Some(Value::SInt {
                            width: actual,
                            value,
                        }) if u64::from(*actual) == *width => match u64::try_from(*value) {
                            Ok(value) => value,
                            Err(_) => {
                                return Err(fail(
                                    call,
                                    &site,
                                    Code::InvalidConditionState,
                                    Some(BitOffset(start)),
                                ));
                            }
                        },
                        _ => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(start)),
                            ));
                        }
                    };
                    let (expected, logical) = if count_map.is_empty() {
                        (count, count)
                    } else {
                        let Some(row) = count_map.iter().find(|row| row.physical == count) else {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidStructuredValue,
                                Some(BitOffset(start)),
                            ));
                        };
                        (row.code, row.logical)
                    };
                    if let Some((field, width)) = logical_field {
                        let actual = match effective_values
                            .as_ref()
                            .map_or(values, |map| map as &dyn CheckFields)
                            .check_value(*field)
                        {
                            Some(Value::UInt {
                                width: actual,
                                value,
                            }) if u64::from(*actual) == *width => *value,
                            Some(Value::SInt {
                                width: actual,
                                value,
                            }) if u64::from(*actual) == *width => match u64::try_from(*value) {
                                Ok(value) => value,
                                Err(_) => {
                                    return Err(fail(
                                        call,
                                        &site,
                                        Code::InvalidConditionState,
                                        Some(BitOffset(start)),
                                    ));
                                }
                            },
                            _ => {
                                return Err(fail(
                                    call,
                                    &site,
                                    Code::InvalidConditionState,
                                    Some(BitOffset(start)),
                                ));
                            }
                        };
                        if actual != logical {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(start)),
                            ));
                        }
                    }
                    if referenced != expected {
                        return Err(fail(
                            call,
                            &site,
                            Code::InvalidCount,
                            Some(BitOffset(start)),
                        ));
                    }
                }
                RepeatTermination::Marker { .. } => {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(*offset)),
                    ));
                }
            }
            if matches!(
                plan.nodes.get(body.0 as usize),
                Some(PlanNode::TableChoice(_))
            ) {
                call.push_row_policy_scope();
            }
            let mut item_consumed = BTreeSet::new();
            for item in items {
                let Value::Message {
                    message_id,
                    fields: item_fields,
                } = item
                else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(*offset)),
                    ));
                };
                if *message_id != *message {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(*offset)),
                    ));
                }
                let delegate_values = if matches!(
                    plan.nodes.get(body.0 as usize),
                    Some(PlanNode::Delegate { .. })
                ) {
                    let mut values = BTreeMap::new();
                    values.insert(
                        *field,
                        Value::Message {
                            message_id: *message,
                            fields: item_fields.clone(),
                        },
                    );
                    Some(values)
                } else {
                    None
                };
                let item_values: &dyn CheckFields = match &delegate_values {
                    Some(values) => values,
                    None => item_fields,
                };
                let before = *offset;
                if matches!(
                    plan.nodes.get(body.0 as usize),
                    Some(PlanNode::TableChoice(_))
                ) {
                    item_consumed.clear();
                    encode_node(
                        plan,
                        *body,
                        call,
                        frame,
                        event,
                        offset,
                        item_values,
                        &mut item_consumed,
                    )?;
                } else {
                    encode_node(
                        plan,
                        *body,
                        call,
                        frame,
                        event,
                        offset,
                        item_values,
                        consumed,
                    )?;
                }
                let written = offset.checked_sub(before).ok_or_else(|| {
                    fail(
                        call,
                        &site,
                        Code::ArithmeticOverflow,
                        Some(BitOffset(before)),
                    )
                })?;
                if matches!(
                    plan.nodes.get(body.0 as usize),
                    Some(PlanNode::TableChoice(_))
                ) && written == 0
                {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidLength,
                        Some(BitOffset(before)),
                    ));
                }
                if written > *element_bits
                    || (!matches!(
                        plan.nodes.get(body.0 as usize),
                        Some(PlanNode::TableChoice(_))
                    ) && written != *element_bits)
                {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(before)),
                    ));
                }
            }
            if matches!(
                plan.nodes.get(body.0 as usize),
                Some(PlanNode::TableChoice(_))
            ) {
                call.pop_row_policy_scope();
            }
            consumed.insert(*field);
            Ok(())
        }
        PlanNode::EntryDispatch(_) => {
            let site = root_site(plan, next_event(event));
            Err(fail(
                call,
                &site,
                Code::InternalInvariantViolation,
                Some(BitOffset(*offset)),
            ))
        }
        PlanNode::Delegate {
            field,
            name,
            delegate,
            value_type,
            input_bits,
            constraint,
        } => encode_delegate_node(
            plan,
            *field,
            name,
            delegate,
            *value_type,
            *input_bits,
            constraint.as_ref(),
            call,
            frame,
            event,
            offset,
            values,
            consumed,
        ),
        PlanNode::AtBit { at_bit, child } => encode_at_bit_node(
            plan, *at_bit, *child, call, frame, event, offset, values, consumed,
        ),
        PlanNode::GuardedNode {
            guard,
            child,
            field,
            body_fields,
            direct_field,
        } => {
            let site = node_site(plan, *child, next_event(event));
            let start = *offset;
            let presence_values = encode_effective_values(plan, values);
            let active = if call.is_emission() {
                let Some(decision) = call.replay_decision() else {
                    return Err(fail(
                        call,
                        &site,
                        Code::InternalInvariantViolation,
                        Some(BitOffset(start)),
                    ));
                };
                decision != 0
            } else {
                let active = encode_guard_expr(
                    call,
                    site,
                    &guard.send,
                    presence_values
                        .as_ref()
                        .map_or(values, |map| map as &dyn CheckFields),
                    BitOffset(start),
                )?;
                if call.is_measurement() {
                    call.record_decision(u64::from(active));
                }
                active
            };
            if !active {
                if body_fields
                    .iter()
                    .any(|body_field| values.check_present(*body_field))
                {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
                return Ok(());
            }
            if *direct_field && values.check_value(*field).is_none() {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(start)),
                ));
            }
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            encode_node(plan, *child, call, frame, event, offset, values, consumed)
        }
        PlanNode::RepeatedScalar(spec) => {
            let site = named_site(plan, &spec.name, next_event(event));
            let start = *offset;
            let Some(Value::Repeated { field, items }) = values.check_value(spec.field) else {
                return Err(fail(
                    call,
                    &site,
                    Code::MissingRequiredField,
                    Some(BitOffset(start)),
                ));
            };
            if *field != spec.field
                || u64::try_from(items.len()).map_or(true, |count| count > spec.max_physical)
            {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            let count = match u64::try_from(items.len()) {
                Ok(count) => count,
                Err(_) => {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(start)),
                    ));
                }
            };
            if let RepeatTermination::FixedCount { count: fixed } = spec.termination
                && count != fixed
            {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidStructuredValue,
                    Some(BitOffset(start)),
                ));
            }
            if let RepeatTermination::FieldRef { field, width } = spec.termination {
                let effective_values = encode_effective_values(plan, values);
                let referenced = match effective_values
                    .as_ref()
                    .map_or(values, |map| map as &dyn CheckFields)
                    .check_value(field)
                {
                    Some(Value::UInt {
                        width: actual,
                        value,
                    }) if u64::from(*actual) == width => *value,
                    Some(Value::SInt {
                        width: actual,
                        value,
                    }) if u64::from(*actual) == width => match u64::try_from(*value) {
                        Ok(value) => value,
                        Err(_) => {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(start)),
                            ));
                        }
                    },
                    _ => {
                        return Err(fail(
                            call,
                            &site,
                            Code::InvalidConditionState,
                            Some(BitOffset(start)),
                        ));
                    }
                };
                let expected = if spec.count_map.is_empty() {
                    count
                } else {
                    let Some(row) = spec.count_map.iter().find(|row| row.physical == count) else {
                        return Err(fail(
                            call,
                            &site,
                            Code::InvalidStructuredValue,
                            Some(BitOffset(start)),
                        ));
                    };
                    row.code
                };
                if referenced != expected {
                    return Err(fail(
                        call,
                        &site,
                        Code::InvalidCount,
                        Some(BitOffset(start)),
                    ));
                }
            }
            if spec
                .size
                .is_some_and(|(min, max)| count < min || count > max)
            {
                return Err(fail(
                    call,
                    &site,
                    Code::InvalidCount,
                    Some(BitOffset(start)),
                ));
            }
            let mut item_offset = start;
            match spec.termination {
                RepeatTermination::CountPrefix { prefix_bits } => {
                    let code = if spec.count_map.is_empty() {
                        count
                    } else {
                        let Some(row) = spec.count_map.iter().find(|row| row.physical == count)
                        else {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidStructuredValue,
                                Some(BitOffset(start)),
                            ));
                        };
                        row.code
                    };
                    if prefix_bits < 64 && code >= (1u64 << prefix_bits) {
                        return Err(fail(
                            call,
                            &site,
                            Code::InvalidStructuredValue,
                            Some(BitOffset(start)),
                        ));
                    }
                    if let Err(diagnostic) =
                        call.write_bits(frame, site, frame.relative(start), prefix_bits, code)
                    {
                        let budget = call.budget();
                        return Err(exec_error(&diagnostic, budget));
                    }
                    item_offset = match start.checked_add(prefix_bits) {
                        Some(offset) => offset,
                        None => {
                            return Err(fail(
                                call,
                                &site,
                                Code::ArithmeticOverflow,
                                Some(BitOffset(start)),
                            ));
                        }
                    };
                }
                RepeatTermination::FixedCount { .. }
                | RepeatTermination::FieldRef { .. }
                | RepeatTermination::End => {}
                RepeatTermination::Marker {
                    width_bits, value, ..
                } => {
                    for index in 0..=items.len() {
                        let window_site = named_site(plan, &spec.name, next_event(event));
                        let window_start = match u64::try_from(index)
                            .ok()
                            .and_then(|index| index.checked_mul(spec.element.width))
                            .and_then(|bits| start.checked_add(bits))
                        {
                            Some(offset) => offset,
                            None => {
                                return Err(fail(
                                    call,
                                    &window_site,
                                    Code::ArithmeticOverflow,
                                    Some(BitOffset(start)),
                                ));
                            }
                        };
                        if let Err(diagnostic) = call.charge_steps(window_site, width_bits) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        let Some(window) = u64::try_from(index).ok().and_then(|index| {
                            repeat_window_bits(items, spec, index, width_bits, value)
                        }) else {
                            return Err(fail(
                                call,
                                &window_site,
                                Code::InvalidStructuredValue,
                                Some(BitOffset(window_start)),
                            ));
                        };
                        if index < items.len() && window == value {
                            return Err(fail(
                                call,
                                &window_site,
                                Code::InvalidStructuredValue,
                                Some(BitOffset(window_start)),
                            ));
                        }
                        if index == items.len() && window != value {
                            return Err(fail(
                                call,
                                &window_site,
                                Code::InternalInvariantViolation,
                                Some(BitOffset(window_start)),
                            ));
                        }
                    }
                }
            }
            for item in items {
                let item_site = named_site(plan, &spec.name, next_event(event));
                if let Err(diagnostic) = call.charge_repeat_step(item_site) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                let raw = encode_raw(&spec.element, item).ok_or_else(|| {
                    fail(
                        call,
                        &item_site,
                        Code::InvalidStructuredValue,
                        Some(BitOffset(item_offset)),
                    )
                })?;
                let scalar = Scalar {
                    width: spec.element.width,
                    bytes: spec.element.byte_order,
                    bits: spec.element.bit_order,
                };
                if let Err(diagnostic) =
                    call.write_scalar(frame, item_site, frame.relative(item_offset), scalar, raw)
                {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                item_offset = match item_offset.checked_add(spec.element.width) {
                    Some(offset) => offset,
                    None => {
                        return Err(fail(
                            call,
                            &item_site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(item_offset)),
                        ));
                    }
                };
            }
            if let RepeatTermination::Marker {
                width_bits,
                value,
                parent: false,
            } = spec.termination
            {
                let marker_start = item_offset;
                if let Err(diagnostic) =
                    call.write_bits(frame, site, frame.relative(marker_start), width_bits, value)
                {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                item_offset = match marker_start.checked_add(width_bits) {
                    Some(offset) => offset,
                    None => {
                        return Err(fail(
                            call,
                            &site,
                            Code::ArithmeticOverflow,
                            Some(BitOffset(marker_start)),
                        ));
                    }
                };
            }
            consumed.insert(spec.field);
            *offset = item_offset;
            Ok(())
        }
        PlanNode::Sequence {
            children,
            tail,
            checks,
        } => {
            let site = root_site(plan, next_event(event));
            if let Err(diagnostic) = call.charge_steps(site, 1) {
                let budget = call.budget();
                return Err(exec_error(&diagnostic, budget));
            }
            for child in children {
                let child_site = node_site(plan, *child, next_event(event));
                if let Err(diagnostic) = call.charge_steps(child_site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
                encode_node(plan, *child, call, frame, event, offset, values, consumed)?;
            }
            if matches!(tail, SequenceTail::Exact) {
                let site = root_site(plan, next_event(event));
                if let Err(diagnostic) = call.charge_steps(site, 1) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            }
            for check in checks {
                if !check.send {
                    continue;
                }
                let site = check_site(plan, check, next_event(event));
                let bit = BitOffset(*offset);
                let presence_values = encode_effective_values(plan, values);
                let effective_values = presence_values
                    .as_ref()
                    .map_or(values, |map| map as &dyn CheckFields);
                match &check.op {
                    ExitCheckOp::Comparison(test) => {
                        let passed = eval_encode_test(call, site, test, effective_values, bit)?;
                        if !passed {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(*offset)),
                            ));
                        }
                    }
                    ExitCheckOp::Or(tests) => {
                        let mut satisfied = false;
                        for test in tests {
                            let passed = eval_encode_test(call, site, test, effective_values, bit)?;
                            if passed {
                                satisfied = true;
                                break;
                            }
                        }
                        if !satisfied {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(*offset)),
                            ));
                        }
                    }
                    ExitCheckOp::And(tests) => {
                        let mut satisfied = true;
                        for test in tests {
                            let passed = eval_encode_test(call, site, test, effective_values, bit)?;
                            if !passed {
                                satisfied = false;
                                break;
                            }
                        }
                        if !satisfied {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(*offset)),
                            ));
                        }
                    }
                    ExitCheckOp::Not(test) => {
                        let passed = eval_encode_test(call, site, test, effective_values, bit)?;
                        if passed {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(*offset)),
                            ));
                        }
                    }
                    ExitCheckOp::General(expr) => {
                        let bit = BitOffset(*offset);
                        if !encode_bool_expr(call, site, expr, effective_values, bit)? {
                            return Err(fail(call, &site, Code::InvalidConditionState, Some(bit)));
                        }
                    }
                    ExitCheckOp::AtMostOne(slots) => {
                        let steps = 1u64.checked_add(slots.len() as u64).ok_or_else(|| {
                            fail(
                                call,
                                &site,
                                Code::ArithmeticOverflow,
                                Some(BitOffset(*offset)),
                            )
                        })?;
                        if let Err(diagnostic) = call.charge_steps(site, steps) {
                            let budget = call.budget();
                            return Err(exec_error(&diagnostic, budget));
                        }
                        let present = slots
                            .iter()
                            .filter(|field| encode_check_present(**field, effective_values))
                            .count();
                        if present > 1 {
                            return Err(fail(
                                call,
                                &site,
                                Code::InvalidConditionState,
                                Some(BitOffset(*offset)),
                            ));
                        }
                    }
                    ExitCheckOp::FollowedBy {
                        list,
                        width,
                        a,
                        b,
                        physical,
                        enum_values,
                    }
                    | ExitCheckOp::AdjacentPairs {
                        list,
                        width,
                        a,
                        b,
                        physical,
                        enum_values,
                    } => {
                        let adjacent = matches!(&check.op, ExitCheckOp::AdjacentPairs { .. });
                        let items = encode_repeated_items(*list, values);
                        let bit = BitOffset(*offset);
                        check_ordered_keys(
                            call,
                            site,
                            items,
                            *width,
                            *a,
                            *b,
                            adjacent,
                            enum_values,
                            *physical,
                            bit,
                        )?;
                    }
                }
                if let Err(diagnostic) = call.release_match_witnesses(site) {
                    let budget = call.budget();
                    return Err(exec_error(&diagnostic, budget));
                }
            }
            Ok(())
        }
    }
}

/// Decode one admitted root plan from a bounded message. A trailing byte or
/// an exhausted budget is a terminal error and publishes no value.
pub fn decode_plan(
    plan: &ProfilePlan,
    input: &[u8],
    limits: Limits,
) -> Result<DecodedPlan, ExecError> {
    let bits = u64::try_from(input.len())
        .ok()
        .and_then(|length| length.checked_mul(8))
        .ok_or_else(|| ExecError {
            code: Code::ArithmeticOverflow,
            dimension: None,
            bit: None,
            path: "input".to_string(),
            owner: plan.identity.root.clone(),
            operation: Operation::Decode,
            budget: Budget::new(limits),
        })?;
    let region = Region::new(BitPos(0), BitPos(bits)).map_err(|error| ExecError {
        code: Code::InvalidSource,
        dimension: None,
        bit: error.bit,
        path: "input".to_string(),
        owner: plan.identity.root.clone(),
        operation: Operation::Decode,
        budget: Budget::new(limits),
    })?;
    decode_plan_in_region(plan, input, region, limits)
}

/// Decode a root plan in an explicit region of a larger input. The region
/// origin becomes the root message origin; the returned cursor is absolute.
pub fn decode_plan_in_region(
    plan: &ProfilePlan,
    input: &[u8],
    region: Region,
    limits: Limits,
) -> Result<DecodedPlan, ExecError> {
    decode_plan_in_region_with_host(plan, input, region, limits, None)
}

pub fn decode_plan_with_delegate<'a>(
    plan: &ProfilePlan,
    input: &'a [u8],
    limits: Limits,
    delegates: &'a mut dyn crate::delegate::DelegateHost,
) -> Result<DecodedPlan, ExecError> {
    let bits = u64::try_from(input.len())
        .ok()
        .and_then(|length| length.checked_mul(8))
        .ok_or_else(|| ExecError {
            code: Code::ArithmeticOverflow,
            dimension: None,
            bit: None,
            path: "input".to_string(),
            owner: plan.identity.root.clone(),
            operation: Operation::Decode,
            budget: Budget::new(limits),
        })?;
    let region = Region::new(BitPos(0), BitPos(bits)).map_err(|error| ExecError {
        code: Code::InvalidSource,
        dimension: None,
        bit: error.bit,
        path: "input".to_string(),
        owner: plan.identity.root.clone(),
        operation: Operation::Decode,
        budget: Budget::new(limits),
    })?;
    decode_plan_in_region_with_host(plan, input, region, limits, Some(delegates))
}

fn decode_plan_in_region_with_host<'a>(
    plan: &ProfilePlan,
    input: &'a [u8],
    region: Region,
    limits: Limits,
    delegates: Option<&'a mut dyn crate::delegate::DelegateHost>,
) -> Result<DecodedPlan, ExecError> {
    let start = region.start();
    with_root(region, |frame| {
        let entry = root_site(plan, 0);
        let mut call = CallState::new(
            frame,
            input,
            CallStart {
                operation: Operation::Decode,
                limits,
                output_staging_octets: 0,
                cursor: start,
                entry,
            },
        )
        .map_err(|diagnostic| exec_error(&diagnostic, Budget::new(limits)))?;
        if let Some(host) = delegates {
            call.set_delegate_host(host);
        }
        let mut fields = FieldMap::new();
        let mut event = 1u64;
        let mut message_id = plan.entry.message;
        if let PlanNode::EntryDispatch(spec) = &plan.nodes[plan.root.0 as usize] {
            message_id =
                decode_entry_dispatch(plan, spec, &mut call, frame, &mut event, &mut fields)?;
        } else {
            decode_node(plan, plan.root, &mut call, frame, &mut event, &mut fields)?;
        }
        let end = call.cursor_pos();
        if let Err(diagnostic) = call.commit() {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
        Ok(DecodedPlan {
            value: Value::message(message_id, fields),
            end,
            budget: call.budget(),
        })
    })
}

/// Encode one admitted root plan from an explicit typed value map. All
/// writes stay private until the root commit; failure publishes no bytes.
pub fn encode_plan(
    plan: &ProfilePlan,
    input: &EncodeInput,
    limits: Limits,
) -> Result<EncodedPlan, ExecError> {
    encode_plan_at(plan, input, BitPos(0), limits)
}

/// Encode the same root plan at an explicit absolute origin. The returned
/// extent is absolute, so a caller can compare two frame origins directly.
pub fn encode_plan_at(
    plan: &ProfilePlan,
    input: &EncodeInput,
    origin: BitPos,
    limits: Limits,
) -> Result<EncodedPlan, ExecError> {
    encode_plan_at_with_host(plan, input, origin, limits, None)
}

pub fn encode_plan_with_delegate(
    plan: &ProfilePlan,
    input: &EncodeInput,
    limits: Limits,
    delegates: &mut dyn crate::delegate::DelegateHost,
) -> Result<EncodedPlan, ExecError> {
    encode_plan_at_with_host(plan, input, BitPos(0), limits, Some(delegates))
}

fn encode_plan_at_with_host<'a>(
    plan: &ProfilePlan,
    input: &EncodeInput,
    origin: BitPos,
    limits: Limits,
    delegates: Option<&'a mut dyn crate::delegate::DelegateHost>,
) -> Result<EncodedPlan, ExecError> {
    let entry_dispatch = match &plan.nodes[plan.root.0 as usize] {
        PlanNode::EntryDispatch(spec) => Some(spec),
        _ => None,
    };
    let selected_entry = if let Some(spec) = entry_dispatch {
        Some(select_entry_for_encode(plan, spec, input, limits)?)
    } else {
        if let Some(entry) = input.entry
            && entry != plan.entry.message
        {
            return Err(entry_error(
                plan,
                Code::InvalidStructuredValue,
                Some(BitOffset(0)),
                limits,
            ));
        }
        None
    };
    let root_node = selected_entry.and_then(|row| row.node).unwrap_or(plan.root);
    let total_bits = node_bits(plan, root_node).ok_or_else(|| ExecError {
        code: Code::ArithmeticOverflow,
        dimension: None,
        bit: None,
        path: "plan".to_string(),
        owner: plan.identity.root.clone(),
        operation: Operation::Encode,
        budget: Budget::new(limits),
    })?;
    let end = origin.0.checked_add(total_bits).ok_or_else(|| ExecError {
        code: Code::ArithmeticOverflow,
        dimension: None,
        bit: Some(origin),
        path: "plan".to_string(),
        owner: plan.identity.root.clone(),
        operation: Operation::Encode,
        budget: Budget::new(limits),
    })?;
    let region = Region::new(origin, BitPos(end)).map_err(|error| ExecError {
        code: Code::InvalidSource,
        dimension: None,
        bit: error.bit,
        path: "plan".to_string(),
        owner: plan.identity.root.clone(),
        operation: Operation::Encode,
        budget: Budget::new(limits),
    })?;
    with_root(region, |frame| {
        let entry = root_site(plan, 0);
        let empty: &'a [u8] = &[];
        let mut call = CallState::new(
            frame,
            empty,
            CallStart {
                operation: Operation::Encode,
                limits,
                output_staging_octets: 0,
                cursor: origin,
                entry,
            },
        )
        .map_err(|diagnostic| exec_error(&diagnostic, Budget::new(limits)))?;
        if let Some(host) = delegates {
            call.set_delegate_host(host);
        }
        call.set_execution_mode(ExecutionMode::Measure);
        let mut event = 1u64;
        let mut offset = 0u64;
        let mut consumed = BTreeSet::new();
        encode_node(
            plan,
            root_node,
            &mut call,
            frame,
            &mut event,
            &mut offset,
            &input.fields,
            &mut consumed,
        )?;
        let measured_bits = offset;
        let extra = input
            .fields
            .keys()
            .find(|field| !consumed.contains(field))
            .copied();
        if let Some(_field) = extra {
            let site = root_site(plan, next_event(&mut event));
            return Err(fail(
                &mut call,
                &site,
                Code::InvalidStructuredValue,
                Some(BitOffset(0)),
            ));
        }
        if measured_bits > total_bits {
            let site = root_site(plan, next_event(&mut event));
            return Err(fail(
                &mut call,
                &site,
                Code::InternalInvariantViolation,
                Some(BitOffset(measured_bits)),
            ));
        }
        let measured_end = origin.0.checked_add(measured_bits).ok_or_else(|| {
            fail(
                &mut call,
                &root_site(plan, next_event(&mut event)),
                Code::ArithmeticOverflow,
                Some(origin),
            )
        })?;
        let octets = usize::try_from(measured_end / 8 + u64::from(!measured_end.is_multiple_of(8)))
            .map_err(|_| {
                fail(
                    &mut call,
                    &root_site(plan, next_event(&mut event)),
                    Code::ArithmeticOverflow,
                    Some(origin),
                )
            })?;
        let reserve_site = root_site(plan, next_event(&mut event));
        if let Err(diagnostic) = call.reserve_output(octets, reserve_site) {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
        match frame.cursor(origin) {
            Ok(cursor) => call.restore_cursor(cursor),
            Err(error) => {
                let site = root_site(plan, next_event(&mut event));
                return Err(fail(
                    &mut call,
                    &site,
                    Code::InternalInvariantViolation,
                    error.bit,
                ));
            }
        }
        call.set_execution_mode(ExecutionMode::Emit);
        event = 1;
        offset = 0;
        consumed.clear();
        encode_node(
            plan,
            root_node,
            &mut call,
            frame,
            &mut event,
            &mut offset,
            &input.fields,
            &mut consumed,
        )?;
        if let (Some(spec), Some(row)) = (entry_dispatch, selected_entry) {
            check_entry_forward(plan, spec, row, &call, limits)?;
        }
        if offset != measured_bits {
            let site = root_site(plan, next_event(&mut event));
            return Err(fail(
                &mut call,
                &site,
                Code::InternalInvariantViolation,
                Some(BitOffset(offset)),
            ));
        }
        if !call.emission_replay_complete() {
            let site = root_site(plan, next_event(&mut event));
            return Err(fail(
                &mut call,
                &site,
                Code::InternalInvariantViolation,
                Some(BitOffset(offset)),
            ));
        }
        if let Err(diagnostic) = call.commit() {
            let budget = call.budget();
            return Err(exec_error(&diagnostic, budget));
        }
        let bytes = call
            .published_output()
            .map(<[u8]>::to_vec)
            .ok_or_else(|| ExecError {
                code: Code::InternalInvariantViolation,
                dimension: None,
                bit: Some(BitOffset(offset)),
                path: plan.identity.root.clone(),
                owner: plan.identity.root.clone(),
                operation: Operation::Encode,
                budget: call.budget(),
            })?;
        Ok(EncodedPlan {
            bytes,
            extent: BitOffset(origin.0.saturating_add(offset)),
            budget: call.budget(),
        })
    })
}
