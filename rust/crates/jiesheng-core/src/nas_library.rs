//! Versioned NAS protocol-library metadata interpretation (03a).
//!
//! This module reads the pinned native NAS extension family from the checked
//! descriptor. It produces normalized facts only; CoreSyntax validation and
//! ProfilePlan construction remain in their existing generic stages.

use crate::contract::{ContractField, SourceContract, TypeRef};
use crate::descriptor::{DecodedValue, FieldKind, MessageDescriptor, OptionsBag};
use crate::ir::{
    BoolExpr, CheckOperand, CheckTest, CheckedNode, ComparisonOp, EnumWireValue, GuardExpr,
    GuardSpec, OctetStringSpec, PrefixedOctetsSpec, PrimitiveSpec, PrimitiveType,
    RepeatTermination, RepeatedMessageSpec, RepeatedPrefixedMessageSpec, RestOctetsSpec,
    ScalarConstraint, SequenceTail, TableArmSpec, TableChoiceArm, TableChoiceSpec,
};
use crate::value::FieldId;
use crate::wire::{BitOrder, ByteOrder};
use std::collections::{BTreeMap, BTreeSet};

pub const NAS_SCHEMA_VERSION: &str = "2.4.0";
pub const NAS_REGISTRY_VERSION: u64 = 8;
const NAS_PREFIX: &str = "ca.protocol.nas.";

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasLibraryError {
    pub reason: &'static str,
    pub path: String,
}

fn error(reason: &'static str, path: impl Into<String>) -> NasLibraryError {
    NasLibraryError {
        reason,
        path: path.into(),
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasLibrary {
    pub schema_version: String,
    pub registry_version: u64,
    pub rules: Vec<NasRule>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasRule {
    pub id: String,
    pub kind: i32,
    pub readiness: i32,
    pub spec_ref: String,
    pub element_layout: Option<NasLayoutRule>,
    pub length_derivation: Option<NasLengthDerivation>,
    pub length_width: Option<NasLengthWidthRule>,
    pub alternate_iei: Option<NasAlternateIeiRule>,
    pub condition: Option<NasConditionRule>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasAlternateIeiRule {
    pub primary_iei: Option<u64>,
    pub alternate_iei: Option<u64>,
    pub iei_width_bits: Option<u64>,
    pub message_type_code: Option<u64>,
    pub message_name: Option<String>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasConditionRule {
    pub context_description: Option<String>,
    pub bindings: Vec<NasConditionBinding>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasConditionBinding {
    pub message: Option<String>,
    pub field: Option<String>,
    pub scope: Option<i32>,
    pub presence_relation: Option<i32>,
    pub expression: Option<NasConditionExpression>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasConditionOperand {
    pub kind: i32,
    pub operator: i32,
    pub context_key: Option<String>,
    pub message: Option<String>,
    pub field: Option<String>,
    pub integer_values: Vec<i64>,
    pub enum_values: Vec<String>,
    pub directions: Vec<i32>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum NasConditionExpression {
    Operand(NasConditionOperand),
    AllOf(Vec<NasConditionExpression>),
    AnyOf(Vec<NasConditionExpression>),
    Not(Box<NasConditionExpression>),
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasLayoutRule {
    pub element_message: Option<String>,
    pub steps: Vec<NasLayoutStep>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasLayoutStep {
    pub id: String,
    pub kind: i32,
    pub field: Option<String>,
    pub element_layout_rule_id: Option<String>,
    pub condition_rule_id: Option<String>,
    pub length_width: Option<i32>,
    pub length_derivation_rule_id: Option<String>,
    pub termination: Option<i32>,
    pub terminator_width_octets: Option<u64>,
    pub terminator_values: Vec<u64>,
    pub steps: Vec<NasLayoutStep>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasLengthWidthRule {
    pub default_width: Option<i32>,
    pub cases: Vec<NasLengthWidthCase>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasLengthWidthCase {
    pub discriminator_field: Option<String>,
    pub when_value: Option<u64>,
    pub width: Option<i32>,
    pub direction: Option<i32>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasLengthDerivation {
    pub message: Option<String>,
    pub field: Option<String>,
    pub default_measure: Option<i32>,
    pub length_width_rule_id: Option<String>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasAlternateIei {
    pub iei: u64,
    pub iei_width_bits: Option<u64>,
    pub condition_rule_id: Option<String>,
    pub spec_ref: Option<String>,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum NasFieldFamily {
    M,
    O,
    C,
    Component,
}

impl NasFieldFamily {
    pub fn name(self) -> &'static str {
        match self {
            Self::M => "M",
            Self::O => "O",
            Self::C => "C",
            Self::Component => "COMPONENT",
        }
    }
}

#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct NasComponent {
    pub iei: Option<u64>,
    pub iei_width_bits: Option<u64>,
    pub alternate_iei: Vec<NasAlternateIei>,
    pub format: Option<i32>,
    pub category: Option<i32>,
    pub encoding_order: Option<u64>,
    pub length_indicator: Option<i32>,
    pub value_min_octets: Option<u64>,
    pub value_max_octets: Option<u64>,
    pub value_bits: Option<u64>,
    pub value_min: Option<u64>,
    pub value_max: Option<u64>,
    pub bit_octet: Option<u64>,
    pub bit_msb: Option<u64>,
    pub bit_width: Option<u64>,
    pub condition_rule_id: Option<String>,
    pub placement_rule_id: Option<String>,
    pub length_width_rule_id: Option<String>,
    pub count_rule_id: Option<String>,
    pub length_derivation_rule_id: Option<String>,
    pub consistency_rule_id: Option<String>,
    pub repetition: Option<i32>,
    pub element_layout_rule_id: Option<String>,
    pub count_source_field: Option<String>,
    pub value_source: Option<String>,
    pub delegation_rule_id: Option<String>,
    pub wire_role: Option<i32>,
    pub discriminator: Option<u64>,
    pub discriminator_kind: Option<i32>,
    pub discriminator_source_kind: Option<i32>,
    pub discriminator_source_field: Option<String>,
    pub discriminator_source_message: Option<String>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasField {
    pub id: FieldId,
    pub full_name: String,
    pub number: i32,
    pub kind: FieldKind,
    pub family: NasFieldFamily,
    pub component: NasComponent,
    pub span: crate::descriptor::Span,
}

type SharedHeaderFields<'a> = (u64, Vec<(u64, &'a NasField, &'a ContractField)>);

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasMessage {
    pub full_name: String,
    pub name: String,
    pub message_type_code: Option<u64>,
    pub envelope_role: Option<i32>,
    pub extended_protocol_discriminator: u64,
    pub direction: String,
    pub fields: Vec<NasField>,
    pub span: crate::descriptor::Span,
}

fn option<'a>(
    options: &'a OptionsBag,
    full_name: &str,
) -> Option<&'a crate::descriptor::DecodedOption> {
    options
        .decoded
        .iter()
        .find(|option| option.extension == full_name)
}

fn fields_of(
    option: &crate::descriptor::DecodedOption,
) -> Result<&[crate::descriptor::DecodedField], NasLibraryError> {
    let DecodedValue::Message { fields, .. } = &option.value else {
        return Err(error("malformed_native_option", &option.extension));
    };
    Ok(fields)
}

fn string_field<'a>(
    fields: &'a [crate::descriptor::DecodedField],
    name: &str,
    path: &str,
) -> Result<Option<&'a str>, NasLibraryError> {
    let Some(field) = fields.iter().find(|field| field.name == name) else {
        return Ok(None);
    };
    let DecodedValue::String(value) = &field.value else {
        return Err(error("malformed_native_field", format!("{path}.{name}")));
    };
    Ok(Some(value.as_str()))
}

fn uint_field(
    fields: &[crate::descriptor::DecodedField],
    name: &str,
    path: &str,
) -> Result<Option<u64>, NasLibraryError> {
    let Some(field) = fields.iter().find(|field| field.name == name) else {
        return Ok(None);
    };
    match field.value {
        DecodedValue::Uint32(value) => Ok(Some(u64::from(value))),
        DecodedValue::Uint64(value) => Ok(Some(value)),
        _ => Err(error("malformed_native_field", format!("{path}.{name}"))),
    }
}

fn enum_field(
    fields: &[crate::descriptor::DecodedField],
    name: &str,
    path: &str,
) -> Result<Option<i32>, NasLibraryError> {
    let Some(field) = fields.iter().find(|field| field.name == name) else {
        return Ok(None);
    };
    let DecodedValue::Enum { number, .. } = &field.value else {
        return Err(error("malformed_native_field", format!("{path}.{name}")));
    };
    Ok(Some(*number))
}

fn signed_value(value: &DecodedValue) -> Option<i64> {
    match value {
        DecodedValue::Int32(value) => Some(i64::from(*value)),
        DecodedValue::Int64(value) => Some(*value),
        DecodedValue::Sint32(value) => Some(i64::from(*value)),
        DecodedValue::Sint64(value) => Some(*value),
        DecodedValue::Uint32(value) => Some(i64::from(*value)),
        DecodedValue::Uint64(value) => i64::try_from(*value).ok(),
        _ => None,
    }
}

fn parse_operand(
    operand: &DecodedValue,
    rule_id: &str,
) -> Result<NasConditionOperand, NasLibraryError> {
    let DecodedValue::Message { fields, .. } = operand else {
        return Err(error("malformed_condition_operand", rule_id));
    };
    let kind = enum_field(fields, "kind", rule_id)?
        .filter(|kind| *kind != 0)
        .ok_or_else(|| error("missing_condition_operand_kind", rule_id))?;
    let operator = enum_field(fields, "operator", rule_id)?
        .filter(|operator| *operator != 0)
        .ok_or_else(|| error("missing_condition_operator", rule_id))?;
    let context_key = string_field(fields, "context_key", rule_id)?.map(str::to_string);
    let mut message = None;
    let mut field = None;
    if let Some(reference) = fields.iter().find(|field| field.name == "field") {
        let DecodedValue::Message {
            fields: reference_fields,
            ..
        } = &reference.value
        else {
            return Err(error("malformed_condition_field", rule_id));
        };
        message = string_field(reference_fields, "message", rule_id)?.map(str::to_string);
        field = string_field(reference_fields, "field", rule_id)?.map(str::to_string);
    }
    let mut integer_values = Vec::new();
    for value in fields.iter().filter(|field| field.name == "integer_values") {
        match &value.value {
            DecodedValue::List(values) => {
                for item in values {
                    integer_values.push(
                        signed_value(item)
                            .ok_or_else(|| error("malformed_condition_integer", rule_id))?,
                    );
                }
            }
            value => integer_values.push(
                signed_value(value).ok_or_else(|| error("malformed_condition_integer", rule_id))?,
            ),
        }
    }
    let mut enum_values = Vec::new();
    for value in fields.iter().filter(|field| field.name == "enum_values") {
        match &value.value {
            DecodedValue::List(values) => {
                for item in values {
                    let DecodedValue::String(item) = item else {
                        return Err(error("malformed_condition_enum", rule_id));
                    };
                    enum_values.push(item.clone());
                }
            }
            DecodedValue::String(value) => enum_values.push(value.clone()),
            _ => return Err(error("malformed_condition_enum", rule_id)),
        }
    }
    let mut directions = Vec::new();
    for value in fields.iter().filter(|field| field.name == "directions") {
        match &value.value {
            DecodedValue::List(values) => {
                for item in values {
                    let DecodedValue::Enum { number, .. } = item else {
                        return Err(error("malformed_condition_direction", rule_id));
                    };
                    directions.push(*number);
                }
            }
            DecodedValue::Enum { number, .. } => directions.push(*number),
            _ => return Err(error("malformed_condition_direction", rule_id)),
        }
    }
    Ok(NasConditionOperand {
        kind,
        operator,
        context_key,
        message,
        field,
        integer_values,
        enum_values,
        directions,
    })
}

fn parse_condition_expression(
    expression: &DecodedValue,
    rule_id: &str,
) -> Result<NasConditionExpression, NasLibraryError> {
    let DecodedValue::Message { fields, .. } = expression else {
        return Err(error("malformed_condition_expression", rule_id));
    };
    if let Some(operand) = fields.iter().find(|field| field.name == "operand") {
        return Ok(NasConditionExpression::Operand(parse_operand(
            &operand.value,
            rule_id,
        )?));
    }
    for (name, all) in [("all_of", true), ("any_of", false)] {
        if let Some(group) = fields.iter().find(|field| field.name == name) {
            let DecodedValue::Message {
                fields: group_fields,
                ..
            } = &group.value
            else {
                return Err(error("malformed_condition_group", rule_id));
            };
            let mut expressions = Vec::new();
            for group_operand in group_fields.iter().filter(|field| field.name == "operands") {
                match &group_operand.value {
                    DecodedValue::List(items) => {
                        for item in items {
                            expressions.push(parse_condition_expression(item, rule_id)?);
                        }
                    }
                    item => expressions.push(parse_condition_expression(item, rule_id)?),
                }
            }
            return Ok(if all {
                NasConditionExpression::AllOf(expressions)
            } else {
                NasConditionExpression::AnyOf(expressions)
            });
        }
    }
    if let Some(not) = fields.iter().find(|field| field.name == "not") {
        return Ok(NasConditionExpression::Not(Box::new(
            parse_condition_expression(&not.value, rule_id)?,
        )));
    }
    Err(error("malformed_condition_expression", rule_id))
}

fn validate_layout_step(
    contract: &SourceContract,
    rules: &[NasRule],
    element_message: &Option<String>,
    step: &NasLayoutStep,
    rule_id: &str,
) -> Result<(), NasLibraryError> {
    if let Some(field_name) = &step.field
        && let Some(message_name) = element_message
    {
        let message = contract
            .message(message_name)
            .ok_or_else(|| error("missing_layout_element_message", rule_id))?;
        if !message.fields.iter().any(|field| field.name == *field_name)
            && !message.oneofs.iter().any(|oneof| oneof.name == *field_name)
        {
            return Err(error("missing_layout_field", rule_id));
        }
    }
    if let Some(layout_id) = &step.element_layout_rule_id
        && !rules
            .iter()
            .any(|rule| rule.id == *layout_id && rule.kind == 2)
    {
        return Err(error("missing_layout_rule", rule_id));
    }
    if let Some(condition_id) = &step.condition_rule_id
        && !rules
            .iter()
            .any(|rule| rule.id == *condition_id && rule.kind == 1)
    {
        return Err(error("missing_layout_condition_rule", rule_id));
    }
    if let Some(derivation_id) = &step.length_derivation_rule_id
        && !rules
            .iter()
            .any(|rule| rule.id == *derivation_id && rule.kind == 7)
    {
        return Err(error("missing_layout_length_derivation_rule", rule_id));
    }
    for nested in &step.steps {
        validate_layout_step(contract, rules, element_message, nested, rule_id)?;
    }
    Ok(())
}

fn validate_condition_expression(
    contract: &SourceContract,
    expression: &NasConditionExpression,
    rule_id: &str,
) -> Result<(), NasLibraryError> {
    match expression {
        NasConditionExpression::Operand(operand) => {
            if let (Some(message_name), Some(field_name)) = (&operand.message, &operand.field) {
                let message = contract
                    .message(message_name)
                    .ok_or_else(|| error("missing_condition_expression_message", rule_id))?;
                if !message.fields.iter().any(|field| field.name == *field_name) {
                    return Err(error("missing_condition_expression_field", rule_id));
                }
            }
        }
        NasConditionExpression::AllOf(expressions) | NasConditionExpression::AnyOf(expressions) => {
            for expression in expressions {
                validate_condition_expression(contract, expression, rule_id)?;
            }
        }
        NasConditionExpression::Not(expression) => {
            validate_condition_expression(contract, expression, rule_id)?;
        }
    }
    Ok(())
}

fn parse_condition(
    rule_fields: &[crate::descriptor::DecodedField],
    rule_id: &str,
) -> Result<Option<NasConditionRule>, NasLibraryError> {
    let Some(condition) = rule_fields.iter().find(|field| field.name == "condition") else {
        return Ok(None);
    };
    let DecodedValue::Message { fields, .. } = &condition.value else {
        return Err(error("malformed_condition", rule_id));
    };
    let context_description =
        string_field(fields, "context_description", rule_id)?.map(str::to_string);
    let mut bindings = Vec::new();
    for binding in fields.iter().filter(|field| field.name == "bindings") {
        let DecodedValue::Message {
            fields: binding_fields,
            ..
        } = &binding.value
        else {
            return Err(error("malformed_condition_binding", rule_id));
        };
        let mut message = None;
        let mut field = None;
        if let Some(reference) = binding_fields.iter().find(|field| field.name == "field") {
            let DecodedValue::Message {
                fields: reference_fields,
                ..
            } = &reference.value
            else {
                return Err(error("malformed_condition_field", rule_id));
            };
            message = string_field(reference_fields, "message", rule_id)?.map(str::to_string);
            field = string_field(reference_fields, "field", rule_id)?.map(str::to_string);
        }
        let expression = binding_fields
            .iter()
            .find(|field| field.name == "expression")
            .map(|field| parse_condition_expression(&field.value, rule_id))
            .transpose()?;
        bindings.push(NasConditionBinding {
            message,
            field,
            scope: enum_field(binding_fields, "scope", rule_id)?,
            presence_relation: enum_field(binding_fields, "presence_relation", rule_id)?,
            expression,
        });
    }
    Ok(Some(NasConditionRule {
        context_description,
        bindings,
    }))
}

fn uint_value(value: &DecodedValue) -> Option<u64> {
    match value {
        DecodedValue::Uint32(value) => Some(u64::from(*value)),
        DecodedValue::Uint64(value) => Some(*value),
        _ => None,
    }
}

fn parse_layout_step(
    value: &DecodedValue,
    rule_id: &str,
) -> Result<NasLayoutStep, NasLibraryError> {
    let DecodedValue::Message {
        fields: step_fields,
        ..
    } = value
    else {
        return Err(error("malformed_layout_step", rule_id));
    };
    let id = string_field(step_fields, "id", rule_id)?
        .ok_or_else(|| error("missing_layout_step_id", rule_id))?
        .to_string();
    let kind = enum_field(step_fields, "kind", rule_id)?
        .ok_or_else(|| error("missing_layout_step_kind", rule_id))?;
    let field = string_field(step_fields, "field", rule_id)?.map(str::to_string);
    let element_layout_rule_id =
        string_field(step_fields, "element_layout_rule_id", rule_id)?.map(str::to_string);
    let condition_rule_id =
        string_field(step_fields, "condition_rule_id", rule_id)?.map(str::to_string);
    let length_width = enum_field(step_fields, "length_width", rule_id)?;
    let length_derivation_rule_id =
        string_field(step_fields, "length_derivation_rule_id", rule_id)?.map(str::to_string);
    let termination = enum_field(step_fields, "termination", rule_id)?;
    let terminator_width_octets = uint_field(step_fields, "terminator_width_octets", rule_id)?;
    let mut terminator_values = Vec::new();
    for value in step_fields
        .iter()
        .filter(|field| field.name == "terminator_values")
    {
        match &value.value {
            DecodedValue::List(values) => {
                for item in values {
                    terminator_values.push(
                        uint_value(item)
                            .ok_or_else(|| error("malformed_terminator_value", rule_id))?,
                    );
                }
            }
            value => terminator_values.push(
                uint_value(value).ok_or_else(|| error("malformed_terminator_value", rule_id))?,
            ),
        }
    }
    let mut steps = Vec::new();
    for nested in step_fields.iter().filter(|field| field.name == "steps") {
        steps.push(parse_layout_step(&nested.value, rule_id)?);
    }
    Ok(NasLayoutStep {
        id,
        kind,
        field,
        element_layout_rule_id,
        condition_rule_id,
        length_width,
        length_derivation_rule_id,
        termination,
        terminator_width_octets,
        terminator_values,
        steps,
    })
}

fn parse_element_layout(
    rule_fields: &[crate::descriptor::DecodedField],
    rule_id: &str,
) -> Result<Option<NasLayoutRule>, NasLibraryError> {
    let Some(layout) = rule_fields
        .iter()
        .find(|field| field.name == "element_layout")
    else {
        return Ok(None);
    };
    let DecodedValue::Message { fields, .. } = &layout.value else {
        return Err(error("malformed_element_layout", rule_id));
    };
    let element_message = string_field(fields, "element_message", rule_id)?.map(str::to_string);
    let mut steps = Vec::new();
    for step in fields.iter().filter(|field| field.name == "steps") {
        steps.push(parse_layout_step(&step.value, rule_id)?);
    }
    Ok(Some(NasLayoutRule {
        element_message,
        steps,
    }))
}

fn parse_alternate_iei_rule(
    rule_fields: &[crate::descriptor::DecodedField],
    rule_id: &str,
) -> Result<Option<NasAlternateIeiRule>, NasLibraryError> {
    let Some(alternate) = rule_fields
        .iter()
        .find(|field| field.name == "alternate_iei")
    else {
        return Ok(None);
    };
    let DecodedValue::Message { fields, .. } = &alternate.value else {
        return Err(error("malformed_alternate_iei_rule", rule_id));
    };
    Ok(Some(NasAlternateIeiRule {
        primary_iei: uint_field(fields, "primary_iei", rule_id)?,
        alternate_iei: uint_field(fields, "alternate_iei", rule_id)?,
        iei_width_bits: uint_field(fields, "iei_width_bits", rule_id)?,
        message_type_code: uint_field(fields, "message_type_code", rule_id)?,
        message_name: string_field(fields, "message_name", rule_id)?.map(str::to_string),
    }))
}

fn parse_length_width(
    rule_fields: &[crate::descriptor::DecodedField],
    rule_id: &str,
) -> Result<Option<NasLengthWidthRule>, NasLibraryError> {
    let Some(width) = rule_fields
        .iter()
        .find(|field| field.name == "length_width")
    else {
        return Ok(None);
    };
    let DecodedValue::Message { fields, .. } = &width.value else {
        return Err(error("malformed_length_width", rule_id));
    };
    let default_width = enum_field(fields, "default_width", rule_id)?;
    let mut cases = Vec::new();
    for case in fields.iter().filter(|field| field.name == "cases") {
        let DecodedValue::Message {
            fields: case_fields,
            ..
        } = &case.value
        else {
            return Err(error("malformed_length_width_case", rule_id));
        };
        cases.push(NasLengthWidthCase {
            discriminator_field: string_field(case_fields, "discriminator_field", rule_id)?
                .map(str::to_string),
            when_value: uint_field(case_fields, "when_value", rule_id)?,
            width: enum_field(case_fields, "width", rule_id)?,
            direction: enum_field(case_fields, "direction", rule_id)?,
        });
    }
    Ok(Some(NasLengthWidthRule {
        default_width,
        cases,
    }))
}

fn parse_length_derivation(
    rule_fields: &[crate::descriptor::DecodedField],
    rule_id: &str,
) -> Result<Option<NasLengthDerivation>, NasLibraryError> {
    let Some(derivation) = rule_fields
        .iter()
        .find(|field| field.name == "length_derivation")
    else {
        return Ok(None);
    };
    let DecodedValue::Message { fields, .. } = &derivation.value else {
        return Err(error("malformed_length_derivation", rule_id));
    };
    let mut message = None;
    let mut field = None;
    if let Some(length_field) = fields.iter().find(|field| field.name == "length_field") {
        let DecodedValue::Message {
            fields: reference, ..
        } = &length_field.value
        else {
            return Err(error("malformed_length_field", rule_id));
        };
        message = string_field(reference, "message", rule_id)?.map(str::to_string);
        field = string_field(reference, "field", rule_id)?.map(str::to_string);
    }
    Ok(Some(NasLengthDerivation {
        message,
        field,
        default_measure: enum_field(fields, "default_measure", rule_id)?,
        length_width_rule_id: string_field(fields, "length_width_rule_id", rule_id)?
            .map(str::to_string),
    }))
}

fn parse_component(
    option: &crate::descriptor::DecodedOption,
) -> Result<NasComponent, NasLibraryError> {
    let fields = fields_of(option)?;
    let path = option.extension.as_str();
    let mut alternate_iei = Vec::new();
    for alternate in fields.iter().filter(|field| field.name == "alternate_iei") {
        let DecodedValue::Message {
            fields: alternate_fields,
            ..
        } = &alternate.value
        else {
            return Err(error("malformed_alternate_iei", path));
        };
        alternate_iei.push(NasAlternateIei {
            iei: uint_field(alternate_fields, "iei", path)?
                .ok_or_else(|| error("missing_alternate_iei", path))?,
            iei_width_bits: uint_field(alternate_fields, "iei_width_bits", path)?,
            condition_rule_id: string_field(alternate_fields, "condition_rule_id", path)?
                .map(str::to_string),
            spec_ref: string_field(alternate_fields, "spec_ref", path)?.map(str::to_string),
        });
    }
    Ok(NasComponent {
        iei: uint_field(fields, "iei", path)?,
        iei_width_bits: uint_field(fields, "iei_width_bits", path)?,
        alternate_iei,
        format: enum_field(fields, "format", path)?,
        category: enum_field(fields, "category", path)?,
        encoding_order: uint_field(fields, "encoding_order", path)?,
        length_indicator: enum_field(fields, "length_indicator", path)?,
        value_min_octets: uint_field(fields, "value_min_octets", path)?,
        value_max_octets: uint_field(fields, "value_max_octets", path)?,
        value_bits: uint_field(fields, "value_bits", path)?,
        value_min: uint_field(fields, "value_min", path)?,
        value_max: uint_field(fields, "value_max", path)?,
        bit_octet: uint_field(fields, "bit_octet", path)?,
        bit_msb: uint_field(fields, "bit_msb", path)?,
        bit_width: uint_field(fields, "bit_width", path)?,
        condition_rule_id: string_field(fields, "condition_rule_id", path)?.map(str::to_string),
        placement_rule_id: string_field(fields, "placement_rule_id", path)?.map(str::to_string),
        length_width_rule_id: string_field(fields, "length_width_rule_id", path)?
            .map(str::to_string),
        count_rule_id: string_field(fields, "count_rule_id", path)?.map(str::to_string),
        length_derivation_rule_id: string_field(fields, "length_derivation_rule_id", path)?
            .map(str::to_string),
        consistency_rule_id: string_field(fields, "consistency_rule_id", path)?.map(str::to_string),
        repetition: enum_field(fields, "repetition", path)?,
        element_layout_rule_id: string_field(fields, "element_layout_rule_id", path)?
            .map(str::to_string),
        count_source_field: string_field(fields, "count_source_field", path)?.map(str::to_string),
        value_source: string_field(fields, "value_source", path)?.map(str::to_string),
        delegation_rule_id: string_field(fields, "delegation_rule_id", path)?.map(str::to_string),
        wire_role: enum_field(fields, "wire_role", path)?,
        discriminator: uint_field(fields, "discriminator", path)?,
        discriminator_kind: enum_field(fields, "discriminator_kind", path)?,
        discriminator_source_kind: enum_field(fields, "discriminator_source_kind", path)?,
        discriminator_source_field: string_field(fields, "discriminator_source_field", path)?
            .map(str::to_string),
        discriminator_source_message: string_field(fields, "discriminator_source_message", path)?
            .map(str::to_string),
    })
}

fn find_message<'a>(
    messages: &'a [MessageDescriptor],
    full_name: &str,
) -> Option<&'a MessageDescriptor> {
    for message in messages {
        if message.full_name == full_name {
            return Some(message);
        }
        if let Some(found) = find_message(&message.nested_messages, full_name) {
            return Some(found);
        }
    }
    None
}

fn native_option_names(options: &OptionsBag) -> Vec<&str> {
    options
        .decoded
        .iter()
        .filter_map(|option| {
            option
                .extension
                .starts_with(NAS_PREFIX)
                .then_some(option.extension.as_str())
        })
        .collect()
}

/// Interpret the pinned native NAS metadata for one root message.
pub fn inspect(
    contract: &SourceContract,
    root: &str,
) -> Result<(NasLibrary, NasMessage), NasLibraryError> {
    let contract_message = contract
        .messages
        .iter()
        .find(|message| message.full_name == root)
        .ok_or_else(|| error("missing_contract_message", root))?;
    let mut modules = Vec::new();
    let mut rules = Vec::new();
    let mut rule_ids = BTreeSet::new();
    for file in &contract.descriptor.files {
        if let Some(module) = option(&file.options, "ca.protocol.nas.MODULE") {
            let fields = fields_of(module)?;
            let version = string_field(fields, "schema_version", &file.name)?
                .ok_or_else(|| error("missing_module_version", &file.name))?;
            if version != NAS_SCHEMA_VERSION {
                return Err(error("unsupported_library_version", &file.name));
            }
            if let Some(registry) = uint_field(fields, "rules_registry_version", &file.name)? {
                if registry != NAS_REGISTRY_VERSION {
                    return Err(error("unsupported_registry_version", &file.name));
                }
                modules.push(registry);
            } else {
                modules.push(0);
            }
            for rule_field in fields.iter().filter(|field| field.name == "rules") {
                let DecodedValue::Message {
                    fields: rule_fields,
                    ..
                } = &rule_field.value
                else {
                    return Err(error("malformed_registry_rule", &file.name));
                };
                let id = string_field(rule_fields, "id", &file.name)?
                    .filter(|id| !id.is_empty())
                    .ok_or_else(|| error("missing_registry_rule_id", &file.name))?
                    .to_string();
                if !rule_ids.insert(id.clone()) {
                    return Err(error("duplicate_registry_rule", &id));
                }
                let kind = enum_field(rule_fields, "kind", &id)?
                    .filter(|kind| *kind != 0)
                    .ok_or_else(|| error("missing_registry_rule_kind", &id))?;
                let readiness = enum_field(rule_fields, "readiness", &id)?
                    .filter(|readiness| *readiness != 0)
                    .ok_or_else(|| error("missing_registry_rule_readiness", &id))?;
                let spec_ref = string_field(rule_fields, "spec_ref", &id)?
                    .unwrap_or("")
                    .to_string();
                let element_layout = parse_element_layout(rule_fields, &id)?;
                let length_derivation = parse_length_derivation(rule_fields, &id)?;
                let length_width = parse_length_width(rule_fields, &id)?;
                let alternate_iei = parse_alternate_iei_rule(rule_fields, &id)?;
                let condition = parse_condition(rule_fields, &id)?;
                rules.push(NasRule {
                    id,
                    kind,
                    readiness,
                    spec_ref,
                    element_layout,
                    length_derivation,
                    length_width,
                    alternate_iei,
                    condition,
                });
            }
        }
    }
    if modules.is_empty() || !modules.contains(&NAS_REGISTRY_VERSION) {
        return Err(error("missing_nas_library", root));
    }
    if rules.is_empty() {
        return Err(error("missing_registry_rules", root));
    }
    for rule in &rules {
        if let Some(layout) = &rule.element_layout {
            for step in &layout.steps {
                validate_layout_step(contract, &rules, &layout.element_message, step, &rule.id)?;
            }
        }
        if let Some(condition) = &rule.condition {
            for binding in &condition.bindings {
                if let (Some(message_name), Some(field_name)) = (&binding.message, &binding.field) {
                    let message = contract
                        .message(message_name)
                        .ok_or_else(|| error("missing_condition_message", &rule.id))?;
                    if !message.fields.iter().any(|field| field.name == *field_name) {
                        return Err(error("missing_condition_field", &rule.id));
                    }
                }
                if let Some(expression) = &binding.expression {
                    validate_condition_expression(contract, expression, &rule.id)?;
                }
            }
        }
        if let Some(derivation) = &rule.length_derivation {
            if let (Some(message_name), Some(field_name)) = (&derivation.message, &derivation.field)
            {
                let message = contract
                    .message(message_name)
                    .ok_or_else(|| error("missing_length_message", &rule.id))?;
                if !message.fields.iter().any(|field| field.name == *field_name) {
                    return Err(error("missing_length_field", &rule.id));
                }
            }
            if let Some(width_id) = &derivation.length_width_rule_id
                && !rules
                    .iter()
                    .any(|rule| rule.id == *width_id && rule.kind == 4)
            {
                return Err(error("missing_length_width_rule", &rule.id));
            }
        }
    }
    if any_file_has_unknown_native_options(contract) {
        return Err(error("unknown_native_extension", root));
    }
    let file = contract
        .descriptor
        .files
        .iter()
        .find(|file| file.name == contract_message.file)
        .ok_or_else(|| error("missing_root_file", root))?;
    let source =
        find_message(&file.messages, root).ok_or_else(|| error("missing_source_message", root))?;
    let message_option = option(&source.options, "ca.protocol.nas.MESSAGE")
        .ok_or_else(|| error("missing_message_binding", root))?;
    let message_fields = fields_of(message_option)?;
    let name = string_field(message_fields, "name", root)?
        .filter(|name| !name.is_empty())
        .ok_or_else(|| error("missing_message_name", root))?
        .to_string();
    let direction = string_field(message_fields, "direction", root)?
        .filter(|direction| !direction.is_empty())
        .ok_or_else(|| error("missing_message_direction", root))?
        .to_string();
    let envelope_role = option(&source.options, "ca.protocol.nas.ENVELOPE")
        .map(|envelope| {
            let fields = fields_of(envelope)?;
            enum_field(fields, "role", root)?.ok_or_else(|| error("missing_envelope_role", root))
        })
        .transpose()?;
    let message_type_code = match uint_field(message_fields, "message_type_code", root)? {
        Some(value) if value <= 0xff => Some(value),
        Some(_) => return Err(error("invalid_message_type_code", root)),
        None if envelope_role.is_some() => None,
        None => return Err(error("invalid_message_type_code", root)),
    };
    let extended_protocol_discriminator =
        uint_field(message_fields, "extended_protocol_discriminator", root)?
            .filter(|value| *value <= 0xff)
            .ok_or_else(|| error("invalid_epd", root))?;
    if source.fields.len() != contract_message.fields.len() {
        return Err(error("field_identity_mismatch", root));
    }
    let mut fields = Vec::with_capacity(source.fields.len());
    for (index, contract_field) in contract_message.fields.iter().enumerate() {
        let source_field = &source.fields[index];
        let mut families = Vec::new();
        for (family, extension) in [
            (NasFieldFamily::M, "ca.protocol.nas.M"),
            (NasFieldFamily::O, "ca.protocol.nas.O"),
            (NasFieldFamily::C, "ca.protocol.nas.C"),
            (NasFieldFamily::Component, "ca.protocol.nas.COMPONENT"),
        ] {
            if let Some(option) = option(&source_field.options, extension) {
                families.push((family, option));
            }
        }
        if families.len() != 1 {
            return Err(error(
                if families.is_empty() {
                    "missing_field_family"
                } else {
                    "ambiguous_field_family"
                },
                &contract_field.full_name,
            ));
        }
        if source_field
            .options
            .decoded
            .iter()
            .any(|option| option.extension.starts_with("codec."))
        {
            return Err(error("dual_field_binding", &contract_field.full_name));
        }
        let (family, component_option) = families[0];
        let component = parse_component(component_option)?;
        fields.push(NasField {
            id: contract_field.id,
            full_name: contract_field.full_name.clone(),
            number: contract_field.number,
            kind: contract_field.kind,
            family,
            component,
            span: source_field.span,
        });
    }
    for field in &fields {
        for (expected_kind, reference) in [
            (1, field.component.condition_rule_id.as_deref()),
            (2, field.component.element_layout_rule_id.as_deref()),
            (3, field.component.placement_rule_id.as_deref()),
            (4, field.component.length_width_rule_id.as_deref()),
            (6, field.component.count_rule_id.as_deref()),
            (7, field.component.length_derivation_rule_id.as_deref()),
            (8, field.component.consistency_rule_id.as_deref()),
            (9, field.component.delegation_rule_id.as_deref()),
        ] {
            if let Some(reference) = reference {
                let Some(rule) = rules.iter().find(|rule| rule.id == reference) else {
                    return Err(error("missing_registry_rule", &field.full_name));
                };
                if rule.kind != expected_kind {
                    return Err(error("registry_rule_kind_mismatch", &field.full_name));
                }
            }
        }
        for alternate in &field.component.alternate_iei {
            let Some(condition) = &alternate.condition_rule_id else {
                return Err(error("missing_alternate_condition_rule", &field.full_name));
            };
            let Some(rule) = rules
                .iter()
                .find(|rule| rule.id == *condition && rule.kind == 5)
            else {
                return Err(error("missing_alternate_condition_rule", &field.full_name));
            };
            let Some(rule_alternate) = &rule.alternate_iei else {
                return Err(error("malformed_alternate_iei_rule", &field.full_name));
            };
            if rule_alternate.primary_iei != field.component.iei
                || rule_alternate.alternate_iei != Some(alternate.iei)
                || rule_alternate
                    .iei_width_bits
                    .zip(alternate.iei_width_bits)
                    .is_some_and(|(rule_width, field_width)| rule_width != field_width)
            {
                return Err(error("alternate_iei_binding_mismatch", &field.full_name));
            }
        }
    }
    Ok((
        NasLibrary {
            schema_version: NAS_SCHEMA_VERSION.to_string(),
            registry_version: NAS_REGISTRY_VERSION,
            rules,
        },
        NasMessage {
            full_name: root.to_string(),
            name,
            message_type_code,
            envelope_role,
            extended_protocol_discriminator,
            direction,
            fields,
            span: source.span,
        },
    ))
}

fn any_file_has_unknown_native_options(contract: &SourceContract) -> bool {
    for file in &contract.descriptor.files {
        for name in native_option_names(&file.options) {
            if name != "ca.protocol.nas.MODULE" && name != "ca.protocol.nas.BOUNDARY" {
                return true;
            }
        }
    }
    false
}

fn lower_error(reason: &'static str, root: &str) -> NasLibraryError {
    error(reason, root)
}

fn contract_field<'a>(
    message: &'a crate::contract::ContractMessage,
    field: &NasField,
) -> Option<&'a ContractField> {
    message
        .fields
        .iter()
        .find(|candidate| candidate.id == field.id)
}

fn constrain_primitive(mut spec: PrimitiveSpec, component: &NasComponent) -> Option<PrimitiveSpec> {
    if spec.primitive != PrimitiveType::Unsigned {
        return Some(spec);
    }
    let width_max = if spec.width == 64 {
        u64::MAX
    } else {
        (1u64 << spec.width) - 1
    };
    let minimum = component.value_min.unwrap_or(0);
    let maximum = component.value_max.unwrap_or(width_max);
    if minimum > maximum || maximum > width_max {
        return None;
    }
    spec.constraint = Some(ScalarConstraint::Unsigned {
        min: minimum,
        max: maximum,
    });
    Some(spec)
}

fn enumeration(
    contract: &SourceContract,
    field: &ContractField,
    width: u64,
    expected: Option<u64>,
) -> Option<(crate::value::EnumId, Vec<EnumWireValue>)> {
    let TypeRef::Enum(enum_id) = field.type_ref? else {
        return None;
    };
    let enumeration = contract.enum_by_id(enum_id)?;
    let mut values = Vec::new();
    for (_, number) in &enumeration.values {
        let code = u64::try_from(*number).ok()?;
        if expected.is_some_and(|expected| code != expected) {
            continue;
        }
        values.push(EnumWireValue {
            number: i64::from(*number),
            code,
        });
    }
    if values.is_empty() || width == 0 || width > 64 {
        return None;
    }
    Some((enum_id, values))
}

fn primitive(
    contract: &SourceContract,
    field: &ContractField,
    width: u64,
    expected_enum: Option<u64>,
) -> Option<PrimitiveSpec> {
    if field.kind == FieldKind::Enum {
        let (enum_id, enum_values) = enumeration(contract, field, width, expected_enum)?;
        Some(PrimitiveSpec {
            field: field.id,
            name: field.name.clone(),
            width,
            primitive: PrimitiveType::Enum,
            byte_order: ByteOrder::Big,
            bit_order: BitOrder::MsbFirst,
            at_bit: None,
            constraint: None,
            enum_id: Some(enum_id),
            enum_values,
        })
    } else if expected_enum.is_none() && field.kind == FieldKind::Bool && width == 1 {
        Some(PrimitiveSpec {
            field: field.id,
            name: field.name.clone(),
            width,
            primitive: PrimitiveType::Boolean,
            byte_order: ByteOrder::Big,
            bit_order: BitOrder::MsbFirst,
            at_bit: None,
            constraint: None,
            enum_id: None,
            enum_values: Vec::new(),
        })
    } else if expected_enum.is_none()
        && matches!(
            field.kind,
            FieldKind::Uint32 | FieldKind::Uint64 | FieldKind::Message
        )
    {
        Some(PrimitiveSpec {
            field: field.id,
            name: field.name.clone(),
            width,
            primitive: PrimitiveType::Unsigned,
            byte_order: ByteOrder::Big,
            bit_order: BitOrder::MsbFirst,
            at_bit: None,
            constraint: None,
            enum_id: None,
            enum_values: Vec::new(),
        })
    } else {
        None
    }
}

fn optional_leaf(contract: &SourceContract, field: &ContractField) -> Option<FieldId> {
    match field.kind {
        FieldKind::Bytes => Some(field.id),
        FieldKind::Message => {
            let TypeRef::Message(message_id) = field.type_ref? else {
                return None;
            };
            let nested = contract.message_by_id(message_id)?;
            let mut leaves = nested.fields.iter().filter(|candidate| {
                candidate.kind == FieldKind::Bytes
                    && candidate.extendee.is_none()
                    && candidate.real_oneof.is_none()
                    && !candidate.proto3_optional
            });
            let leaf = leaves.next()?;
            if leaves.next().is_some() {
                return None;
            }
            Some(leaf.id)
        }
        _ => None,
    }
}

fn ie_bounds(
    contract: &SourceContract,
    field: &ContractField,
) -> Option<(Option<u64>, Option<u64>)> {
    let TypeRef::Message(message_id) = field.type_ref? else {
        return None;
    };
    let message = contract.message_by_id(message_id)?;
    let file = contract
        .descriptor
        .files
        .iter()
        .find(|file| file.name == message.file)?;
    let source = find_message(&file.messages, &message.full_name)?;
    let option = option(&source.options, "ca.protocol.nas.IE")?;
    let fields = fields_of(option).ok()?;
    Some((
        uint_field(fields, "value_min_octets", &message.full_name).ok()?,
        uint_field(fields, "value_max_octets", &message.full_name).ok()?,
    ))
}

fn single_leaf_v(contract: &SourceContract, field: &ContractField) -> Option<PrimitiveSpec> {
    let TypeRef::Message(message_id) = field.type_ref? else {
        return None;
    };
    let nested = contract.message_by_id(message_id)?;
    let file = contract
        .descriptor
        .files
        .iter()
        .find(|file| file.name == nested.file)?;
    let source = find_message(&file.messages, &nested.full_name)?;
    let mut leaves = source.fields.iter().filter(|candidate| {
        candidate.extendee.is_none()
            && candidate.real_oneof.is_none()
            && candidate.label != crate::descriptor::Label::Repeated
    });
    let leaf = leaves.next()?;
    if leaves.next().is_some() {
        return None;
    }
    let component_option = option(&leaf.options, "ca.protocol.nas.COMPONENT")?;
    let component = parse_component(component_option).ok()?;
    let width = component.bit_width?;
    if width == 0
        || width % 8 != 0
        || component.bit_octet != Some(width / 8)
        || component.bit_msb != Some(width)
    {
        return None;
    }
    let contract_leaf = nested
        .fields
        .iter()
        .find(|candidate| candidate.number == leaf.number)?;
    primitive(contract, contract_leaf, width, None)
        .and_then(|spec| constrain_primitive(spec, &component))
}

fn push_node_fields(node: &CheckedNode, out: &mut Vec<FieldId>) {
    match node {
        CheckedNode::Primitive(spec) | CheckedNode::GuardedScalar { spec, .. } => {
            if !out.contains(&spec.field) {
                out.push(spec.field);
            }
        }
        CheckedNode::Sequence { children, .. } => {
            for child in children {
                push_node_fields(child, out);
            }
        }
        CheckedNode::GuardedNode { child, .. } => push_node_fields(child, out),
        CheckedNode::RepeatedMessage(spec) if !out.contains(&spec.field) => {
            out.push(spec.field);
        }
        CheckedNode::RepeatedPrefixedMessage(spec) if !out.contains(&spec.field) => {
            out.push(spec.field);
        }
        _ => {}
    }
}

fn node_fixed_bits(node: &CheckedNode) -> Option<u64> {
    match node {
        CheckedNode::Primitive(spec) => Some(spec.width),
        CheckedNode::PaddingBits(spec) => Some(spec.bits),
        CheckedNode::Sequence { children, .. } => children.iter().try_fold(0u64, |total, child| {
            total.checked_add(node_fixed_bits(child)?)
        }),
        _ => None,
    }
}

fn nested_structured_body(
    contract: &SourceContract,
    rules: &[NasRule],
    wrapper: &ContractField,
) -> Option<CheckedNode> {
    nested_structured_body_inner(contract, rules, wrapper, None, 0)
}

fn condition_expression_to_bool(
    contract: &SourceContract,
    expression: &NasConditionExpression,
    field_specs: &BTreeMap<String, (PrimitiveSpec, u64)>,
    max_start: Option<u64>,
) -> Option<BoolExpr> {
    match expression {
        NasConditionExpression::AllOf(expressions) => {
            let values = expressions
                .iter()
                .map(|expression| {
                    condition_expression_to_bool(contract, expression, field_specs, max_start)
                })
                .collect::<Option<Vec<_>>>()?;
            (!values.is_empty()).then_some(BoolExpr::And(values))
        }
        NasConditionExpression::AnyOf(expressions) => {
            let values = expressions
                .iter()
                .map(|expression| {
                    condition_expression_to_bool(contract, expression, field_specs, max_start)
                })
                .collect::<Option<Vec<_>>>()?;
            (!values.is_empty()).then_some(BoolExpr::Or(values))
        }
        NasConditionExpression::Not(expression) => Some(BoolExpr::Not(Box::new(
            condition_expression_to_bool(contract, expression, field_specs, max_start)?,
        ))),
        NasConditionExpression::Operand(operand) => {
            if operand.kind == 3 {
                return field_presence_expression(operand, field_specs, max_start);
            }
            if operand.kind != 2 {
                return None;
            }
            let (spec, start) = field_specs.get(operand.field.as_ref()?)?;
            if max_start.is_some_and(|limit| *start >= limit) {
                return None;
            }
            let mut tests = Vec::new();
            if let Some(enum_id) = spec.enum_id {
                let enumeration = contract.enum_by_id(enum_id)?;
                for name in &operand.enum_values {
                    let (_, number) = enumeration
                        .values
                        .iter()
                        .find(|(candidate, _)| candidate == name)?;
                    let code = spec
                        .enum_values
                        .iter()
                        .find(|entry| entry.number == i64::from(*number))?
                        .code;
                    tests.push(BoolExpr::Comparison(Box::new(CheckTest {
                        left: CheckOperand::EnumField(spec.clone()),
                        right: CheckOperand::Unsigned(code),
                        comparison: ComparisonOp::Eq,
                        signed: false,
                    })));
                }
            }
            for value in &operand.integer_values {
                let (left, right, signed) = match spec.primitive {
                    PrimitiveType::Unsigned => (
                        CheckOperand::Field(spec.clone()),
                        CheckOperand::Unsigned(u64::try_from(*value).ok()?),
                        false,
                    ),
                    PrimitiveType::Signed => (
                        CheckOperand::SignedField(spec.clone()),
                        CheckOperand::Signed(*value),
                        true,
                    ),
                    PrimitiveType::Boolean => (
                        CheckOperand::BooleanField(spec.clone()),
                        CheckOperand::Boolean(*value != 0),
                        false,
                    ),
                    PrimitiveType::Enum => {
                        let code = spec
                            .enum_values
                            .iter()
                            .find(|entry| entry.number == *value)?
                            .code;
                        (
                            CheckOperand::EnumField(spec.clone()),
                            CheckOperand::Unsigned(code),
                            false,
                        )
                    }
                };
                tests.push(BoolExpr::Comparison(Box::new(CheckTest {
                    left,
                    right,
                    comparison: ComparisonOp::Eq,
                    signed,
                })));
            }
            if tests.is_empty() {
                return None;
            }
            let result = BoolExpr::Or(tests);
            match operand.operator {
                4 | 6 => Some(BoolExpr::Not(Box::new(result))),
                3 | 5 => Some(result),
                _ => None,
            }
        }
    }
}

fn field_presence_expression(
    operand: &NasConditionOperand,
    field_specs: &BTreeMap<String, (PrimitiveSpec, u64)>,
    max_start: Option<u64>,
) -> Option<BoolExpr> {
    let (spec, start) = field_specs.get(operand.field.as_ref()?)?;
    if max_start.is_some_and(|limit| *start >= limit) {
        return None;
    }
    let present = BoolExpr::Present(spec.field);
    match operand.operator {
        7 => Some(present),
        8 => Some(BoolExpr::Not(Box::new(present))),
        _ => None,
    }
}

fn registry_condition_guard(
    rules: &[NasRule],
    contract: &SourceContract,
    message_name: &str,
    field_name: &str,
    field_specs: &BTreeMap<String, (PrimitiveSpec, u64)>,
    max_start: Option<u64>,
) -> Option<GuardSpec> {
    let binding = rules
        .iter()
        .filter(|rule| rule.kind == 1 && rule.readiness == 1)
        .filter_map(|rule| rule.condition.as_ref())
        .flat_map(|condition| condition.bindings.iter())
        .find(|binding| {
            binding.message.as_deref() == Some(message_name)
                && binding.field.as_deref() == Some(field_name)
                && binding.presence_relation == Some(3)
        })?;
    let guard = GuardExpr::General(Box::new(condition_expression_to_bool(
        contract,
        binding.expression.as_ref()?,
        field_specs,
        max_start,
    )?));
    Some(GuardSpec {
        send: guard.clone(),
        receive: guard,
    })
}

fn nested_structured_body_inner(
    contract: &SourceContract,
    rules: &[NasRule],
    wrapper: &ContractField,
    skip_field: Option<i32>,
    base_bits: u64,
) -> Option<CheckedNode> {
    enum Piece {
        Scalar {
            start: u64,
            width: u64,
            spec: PrimitiveSpec,
            optional: bool,
        },
        Bytes {
            start: u64,
            ocutets: u64,
            spec: OctetStringSpec,
        },
        Padding {
            start: u64,
            bits: u64,
            value: u64,
        },
    }
    let TypeRef::Message(message_id) = wrapper.type_ref? else {
        return None;
    };
    let message = contract.message_by_id(message_id)?;
    let file = contract
        .descriptor
        .files
        .iter()
        .find(|file| file.name == message.file)?;
    let source = find_message(&file.messages, &message.full_name)?;
    if source.fields.iter().any(|field| field.real_oneof.is_some()) {
        return None;
    }
    let mut entries = Vec::new();
    let mut field_specs: BTreeMap<String, (PrimitiveSpec, u64)> = BTreeMap::new();
    let mut repeated = None;
    let mut tail_bytes = None;
    let mut tail_message = None;
    let mut seen_repeated = false;
    for source_field in source
        .fields
        .iter()
        .filter(|field| field.extendee.is_none() && field.real_oneof.is_none())
    {
        let contract_field = message
            .fields
            .iter()
            .find(|candidate| candidate.number == source_field.number)?;
        if skip_field == Some(contract_field.number) {
            continue;
        }
        if source_field.label == crate::descriptor::Label::Repeated {
            if seen_repeated
                || tail_bytes.is_some()
                || tail_message.is_some()
                || contract_field.kind != FieldKind::Message
            {
                return None;
            }
            seen_repeated = true;
            repeated = Some(contract_field);
            continue;
        }
        if seen_repeated {
            return None;
        }
        let mut selected = None;
        for (suffix, optional) in [("COMPONENT", false), ("M", false), ("O", true), ("C", true)] {
            let name = format!("{NAS_PREFIX}{suffix}");
            if let Some(component) = option(&source_field.options, &name) {
                if selected.is_some() {
                    return None;
                }
                selected = Some((component, optional));
            }
        }
        let Some((component_option, optional)) = selected else {
            if contract_field.kind == FieldKind::Bytes
                && source_field.label != crate::descriptor::Label::Repeated
                && source
                    .fields
                    .last()
                    .is_some_and(|field| field.number == source_field.number)
            {
                continue;
            }
            return None;
        };
        let component = parse_component(component_option).ok()?;
        if contract_field.kind == FieldKind::Bytes && component.bit_width.is_none() {
            if tail_bytes.is_some() || tail_message.is_some() || optional {
                return None;
            }
            tail_bytes = Some(contract_field);
            continue;
        }
        if contract_field.kind == FieldKind::Message && component.bit_width.is_none() {
            if tail_message.is_some() || tail_bytes.is_some() || !optional {
                return None;
            }
            tail_message = Some(contract_field);
            continue;
        }
        if tail_bytes.is_some() || tail_message.is_some() {
            return None;
        }
        let width = component.bit_width?;
        let octet = component.bit_octet?;
        let msb = component.bit_msb?;
        if width == 0 || octet == 0 || msb == 0 || msb > 8 {
            return None;
        }
        let start = (octet - 1)
            .checked_mul(8)?
            .checked_add(8u64.checked_sub(msb)?)?
            .checked_sub(base_bits)?;
        if contract_field.kind == FieldKind::Bytes {
            if optional || !width.is_multiple_of(8) {
                return None;
            }
            entries.push(Piece::Bytes {
                start,
                ocutets: width / 8,
                spec: OctetStringSpec {
                    field: contract_field.id,
                    name: contract_field.full_name.clone(),
                    octets: width / 8,
                    rest_reserve_bits: None,
                    at_bit: None,
                },
            });
        } else {
            let spec = primitive(contract, contract_field, width, None)?;
            let spec = constrain_primitive(spec, &component)?;
            field_specs.insert(contract_field.name.clone(), (spec.clone(), start));
            entries.push(Piece::Scalar {
                start,
                width,
                spec,
                optional,
            });
        }
    }
    if let Some(structure) = option(&source.options, &format!("{NAS_PREFIX}STRUCTURE")) {
        let structure_fields = fields_of(structure).ok()?;
        let max_end = entries
            .iter()
            .filter_map(|piece| match piece {
                Piece::Scalar { start, width, .. } => start.checked_add(*width),
                Piece::Bytes { start, ocutets, .. } => start.checked_add(ocutets.checked_mul(8)?),
                Piece::Padding { .. } => None,
            })
            .max()?;
        for region in structure_fields
            .iter()
            .filter(|field| field.name == "fixed_bit_regions")
        {
            let DecodedValue::Message {
                fields: region_fields,
                ..
            } = &region.value
            else {
                return None;
            };
            let width = uint_field(region_fields, "bit_width", &message.full_name).ok()??;
            let octet = uint_field(region_fields, "bit_octet", &message.full_name).ok()??;
            let msb = uint_field(region_fields, "bit_msb", &message.full_name).ok()??;
            let value = uint_field(region_fields, "value", &message.full_name)
                .ok()?
                .unwrap_or(0);
            if width == 0 || octet == 0 || msb == 0 || msb > 8 {
                return None;
            }
            if width < 64 && value >= (1u64 << width) {
                return None;
            }
            let start = (octet - 1)
                .checked_mul(8)?
                .checked_add(8u64.checked_sub(msb)?)?
                .checked_sub(base_bits)?;
            if start < max_end {
                entries.push(Piece::Padding {
                    start,
                    bits: width,
                    value,
                });
            }
        }
    }
    entries.sort_by_key(|piece| match piece {
        Piece::Scalar { start, .. } | Piece::Bytes { start, .. } | Piece::Padding { start, .. } => {
            *start
        }
    });
    let mut children = Vec::new();
    let mut cursor = 0u64;
    for piece in entries {
        match piece {
            Piece::Padding { start, bits, value } => {
                if start != cursor {
                    return None;
                }
                cursor = cursor.checked_add(bits)?;
                children.push(CheckedNode::PaddingBits(crate::ir::PaddingBitsSpec {
                    bits,
                    value,
                }));
            }
            Piece::Bytes {
                start,
                ocutets,
                spec,
            } => {
                if start != cursor {
                    return None;
                }
                cursor = cursor.checked_add(ocutets.checked_mul(8)?)?;
                children.push(CheckedNode::Octets(spec));
            }
            Piece::Scalar {
                start,
                width,
                spec,
                optional,
            } => {
                if start != cursor {
                    return None;
                }
                cursor = cursor.checked_add(width)?;
                if optional {
                    let guard = registry_condition_guard(
                        rules,
                        contract,
                        &message.full_name,
                        &spec.name,
                        &field_specs,
                        Some(start),
                    )
                    .unwrap_or_else(|| GuardSpec {
                        send: GuardExpr::General(Box::new(BoolExpr::Present(spec.field))),
                        receive: GuardExpr::Not(CheckTest {
                            left: CheckOperand::RemainingBits,
                            right: CheckOperand::Unsigned(width),
                            comparison: ComparisonOp::Lt,
                            signed: false,
                        }),
                    });
                    children.push(CheckedNode::GuardedScalar { spec, guard });
                } else {
                    children.push(CheckedNode::Primitive(spec));
                }
            }
        }
    }
    if !(cursor + base_bits).is_multiple_of(8) {
        return None;
    }
    if let Some(contract_field) = tail_bytes {
        children.push(CheckedNode::RestOctets(RestOctetsSpec {
            field: contract_field.id,
            name: contract_field.full_name.clone(),
            min_octets: 0,
            max_octets: u16::MAX as u64,
            reserve_bits: 0,
            at_bit: None,
        }));
    } else if let Some(contract_field) = tail_message {
        let body = nested_structured_body(contract, rules, contract_field)?;
        let fixed = node_fixed_bits(&body)?;
        let mut body_fields = Vec::new();
        push_node_fields(&body, &mut body_fields);
        let first = *body_fields.first()?;
        let guard = registry_condition_guard(
            rules,
            contract,
            &message.full_name,
            &contract_field.name,
            &field_specs,
            None,
        )
        .unwrap_or_else(|| GuardSpec {
            send: GuardExpr::General(Box::new(BoolExpr::Present(first))),
            receive: GuardExpr::Not(CheckTest {
                left: CheckOperand::RemainingBits,
                right: CheckOperand::Unsigned(fixed),
                comparison: ComparisonOp::Lt,
                signed: false,
            }),
        });
        children.push(CheckedNode::GuardedNode {
            guard,
            child: Box::new(body),
            field: contract_field.id,
            body_fields,
            direct_field: false,
        });
    } else if let Some(contract_field) = repeated {
        let Some(TypeRef::Message(child_id)) = contract_field.type_ref else {
            return None;
        };
        let child = contract.message_by_id(child_id)?;
        let child_file = contract
            .descriptor
            .files
            .iter()
            .find(|file| file.name == child.file)?;
        let child_source = find_message(&child_file.messages, &child.full_name)?;
        let first_source = child_source.fields.first()?;
        let first_contract = child
            .fields
            .iter()
            .find(|candidate| candidate.number == first_source.number)?;
        let mut component_option = None;
        for suffix in ["COMPONENT", "M", "O", "C"] {
            let name = format!("{NAS_PREFIX}{suffix}");
            if let Some(component) = option(&first_source.options, &name) {
                if component_option.is_some() {
                    return None;
                }
                component_option = Some(component);
            }
        }
        let component = parse_component(component_option?).ok()?;

        if matches!(first_contract.kind, FieldKind::Uint32 | FieldKind::Uint64)
            && first_source.label != crate::descriptor::Label::Repeated
            && component.length_derivation_rule_id.is_some()
            && component.value_source.as_deref() == Some("derived")
        {
            let prefix_bits = component.bit_width?;
            let octet = component.bit_octet?;
            let msb = component.bit_msb?;
            if octet != 1 || msb != 8 || prefix_bits > 64 {
                return None;
            }
            let extra_bits = 8u64.saturating_sub(prefix_bits);
            let min_octets = component.value_min?;
            let max_octets = component.value_max?;
            let body = nested_structured_body_inner(
                contract,
                rules,
                contract_field,
                Some(first_source.number),
                prefix_bits,
            )?;
            children.push(CheckedNode::RepeatedPrefixedMessage(
                RepeatedPrefixedMessageSpec {
                    field: contract_field.id,
                    message: child_id,
                    name: contract_field.full_name.clone(),
                    length_field: Some(first_contract.id),
                    prefix_bits,
                    extra_bits,
                    min_octets,
                    max_octets,
                    min_physical: 0,
                    max_physical: u64::MAX,
                    size: None,
                    at_bit: None,
                    body: Box::new(body),
                },
            ));
        } else {
            let body = nested_structured_body(contract, rules, contract_field)?;
            let element_bits = node_fixed_bits(&body)?;
            if element_bits == 0 || !element_bits.is_multiple_of(8) {
                return None;
            }
            children.push(CheckedNode::RepeatedMessage(RepeatedMessageSpec {
                field: contract_field.id,
                message: child_id,
                name: contract_field.full_name.clone(),
                termination: RepeatTermination::End,
                element_bits,
                min_physical: 1,
                max_physical: u64::MAX,
                size: None,
                finish_below_bits: None,
                count_map: Vec::new(),
                logical_field: None,
                at_bit: None,
                body: Box::new(body),
            }));
        }
    }
    if children.is_empty() {
        return None;
    }
    Some(CheckedNode::Sequence {
        children,
        tail: SequenceTail::Exact,
        checks: Vec::new(),
    })
}

#[derive(Clone, Debug)]
struct NasEnvelope {
    role: i32,
    boundary: i32,
    payload: String,
    min_octets: u64,
    max_octets: u64,
    selectors: Vec<(String, Vec<String>)>,
}

fn envelope_metadata(
    contract: &SourceContract,
    root: &str,
) -> Result<Option<NasEnvelope>, NasLibraryError> {
    let contract_message = contract
        .messages
        .iter()
        .find(|message| message.full_name == root)
        .ok_or_else(|| lower_error("missing_contract_message", root))?;
    let file = contract
        .descriptor
        .files
        .iter()
        .find(|file| file.name == contract_message.file)
        .ok_or_else(|| lower_error("missing_root_file", root))?;
    let source = find_message(&file.messages, root)
        .ok_or_else(|| lower_error("missing_source_message", root))?;
    let Some(envelope) = option(&source.options, "ca.protocol.nas.ENVELOPE") else {
        return Ok(None);
    };
    let fields = fields_of(envelope)?;
    let role = enum_field(fields, "role", root)?
        .ok_or_else(|| lower_error("missing_envelope_role", root))?;
    let boundary = enum_field(fields, "opaque_payload_boundary", root)?
        .ok_or_else(|| lower_error("missing_envelope_boundary", root))?;
    let min_octets = uint_field(fields, "opaque_payload_min_octets", root)?
        .ok_or_else(|| lower_error("missing_envelope_minimum", root))?;
    let max_octets = uint_field(fields, "opaque_payload_max_octets", root)?
        .ok_or_else(|| lower_error("missing_envelope_maximum", root))?;
    let payload_ref = fields
        .iter()
        .find(|field| field.name == "opaque_payload")
        .ok_or_else(|| lower_error("missing_envelope_payload", root))?;
    let DecodedValue::Message {
        fields: payload_fields,
        ..
    } = &payload_ref.value
    else {
        return Err(lower_error("malformed_envelope_payload", root));
    };
    let payload = string_field(payload_fields, "field", root)?
        .ok_or_else(|| lower_error("missing_envelope_payload", root))?
        .to_string();
    let mut selectors = Vec::new();
    for selector in fields.iter().filter(|field| field.name == "selector") {
        let DecodedValue::Message {
            fields: selector_fields,
            ..
        } = &selector.value
        else {
            return Err(lower_error("malformed_envelope_selector", root));
        };
        let Some(field_ref) = selector_fields.iter().find(|field| field.name == "field") else {
            return Err(lower_error("malformed_envelope_selector", root));
        };
        let DecodedValue::Message {
            fields: reference_fields,
            ..
        } = &field_ref.value
        else {
            return Err(lower_error("malformed_envelope_selector", root));
        };
        let field_name = string_field(reference_fields, "field", root)?
            .ok_or_else(|| lower_error("malformed_envelope_selector", root))?
            .to_string();
        let mut enum_values = Vec::new();
        for value in selector_fields
            .iter()
            .filter(|field| field.name == "enum_values")
        {
            let DecodedValue::String(value) = &value.value else {
                return Err(lower_error("malformed_envelope_selector", root));
            };
            enum_values.push(value.clone());
        }
        selectors.push((field_name, enum_values));
    }
    Ok(Some(NasEnvelope {
        role,
        boundary,
        payload,
        min_octets,
        max_octets,
        selectors,
    }))
}

fn short_name(field: &NasField) -> &str {
    field.full_name.rsplit('.').next().unwrap_or("")
}

fn shared_header_field(field: &NasField) -> bool {
    matches!(field.component.wire_role, Some(7 | 2))
        || (field.component.wire_role == Some(1)
            && field.component.bit_octet.is_some()
            && field.component.bit_width.is_some())
}

fn lower_envelope(
    contract: &SourceContract,
    root: &str,
    message: &NasMessage,
    envelope: NasEnvelope,
) -> Result<CheckedNode, NasLibraryError> {
    if envelope.role != 1 || envelope.boundary != 1 {
        return Err(lower_error("unsupported_envelope_kind", root));
    }
    let contract_message = contract
        .messages
        .iter()
        .find(|candidate| candidate.full_name == root)
        .ok_or_else(|| lower_error("missing_contract_message", root))?;
    let Some(payload) = message
        .fields
        .last()
        .filter(|field| short_name(field) == envelope.payload)
    else {
        return Err(lower_error("envelope_payload_not_last", root));
    };
    if payload.kind != FieldKind::Bytes || payload.component.wire_role.is_some() {
        return Err(lower_error("unsupported_envelope_payload", root));
    }
    let mut children = Vec::new();
    let mut emitted_shared = Vec::new();
    for field in &message.fields {
        let owner_field = contract_field(contract_message, field)
            .ok_or_else(|| lower_error("missing_contract_field", &field.full_name))?;
        if short_name(field) == envelope.payload {
            children.push(CheckedNode::RestOctets(RestOctetsSpec {
                field: field.id,
                name: field.full_name.clone(),
                min_octets: envelope.min_octets,
                max_octets: envelope.max_octets,
                reserve_bits: 0,
                at_bit: None,
            }));
            continue;
        }
        if field.component.wire_role == Some(5) {
            children.push(CheckedNode::Primitive(
                primitive(
                    contract,
                    owner_field,
                    8,
                    Some(message.extended_protocol_discriminator),
                )
                .ok_or_else(|| lower_error("missing_epd_enumeration", root))?,
            ));
            continue;
        }
        if shared_header_field(field) {
            let octet = field
                .component
                .bit_octet
                .ok_or_else(|| lower_error("missing_shared_bit_layout", &field.full_name))?;
            if emitted_shared.contains(&octet) {
                continue;
            }
            emitted_shared.push(octet);
            let mut members = Vec::new();
            for candidate in message.fields.iter().filter(|candidate| {
                shared_header_field(candidate) && candidate.component.bit_octet == Some(octet)
            }) {
                let candidate_field = contract_field(contract_message, candidate)
                    .ok_or_else(|| lower_error("missing_contract_field", &candidate.full_name))?;
                let width = candidate
                    .component
                    .bit_width
                    .ok_or_else(|| lower_error("missing_shared_bit_width", &candidate.full_name))?;
                let mut spec = primitive(contract, candidate_field, width, None)
                    .ok_or_else(|| lower_error("unsupported_shared_field", &candidate.full_name))?;
                spec = constrain_primitive(spec, &candidate.component)
                    .ok_or_else(|| lower_error("unsupported_shared_field", &candidate.full_name))?;
                if let Some((_, allowed)) = envelope
                    .selectors
                    .iter()
                    .find(|(name, _)| name == short_name(candidate))
                    && !allowed.is_empty()
                    && let Some(TypeRef::Enum(enum_id)) = candidate_field.type_ref
                    && let Some(enumeration) = contract.enum_by_id(enum_id)
                {
                    let codes: Vec<u64> = enumeration
                        .values
                        .iter()
                        .filter(|(name, _)| allowed.contains(name))
                        .filter_map(|(_, number)| u64::try_from(*number).ok())
                        .collect();
                    spec.enum_values.retain(|entry| codes.contains(&entry.code));
                    if spec.enum_values.is_empty() {
                        return Err(lower_error("empty_envelope_selector", &candidate.full_name));
                    }
                }
                members.push((candidate.component.bit_msb.unwrap_or(0), spec));
            }
            members.sort_by_key(|(msb, _)| std::cmp::Reverse(*msb));
            let width: u64 = members
                .iter()
                .try_fold(0u64, |total, (_, spec)| total.checked_add(spec.width))
                .ok_or_else(|| lower_error("header_width_overflow", root))?;
            if width != 8 {
                return Err(lower_error("unsupported_shared_group_width", root));
            }
            children.push(CheckedNode::AtomicGroup {
                members: members.into_iter().map(|(_, spec)| spec).collect(),
                width: 8,
            });
            continue;
        }
        match field.kind {
            FieldKind::Bytes => {
                let minimum = field.component.value_min_octets.unwrap_or(0);
                let maximum = field
                    .component
                    .value_max_octets
                    .ok_or_else(|| lower_error("missing_ie_maximum", &field.full_name))?;
                if minimum != maximum || maximum == 0 {
                    return Err(lower_error("unsupported_envelope_header", &field.full_name));
                }
                children.push(CheckedNode::Octets(OctetStringSpec {
                    field: field.id,
                    name: field.full_name.clone(),
                    octets: maximum,
                    rest_reserve_bits: None,
                    at_bit: None,
                }));
            }
            FieldKind::Uint32 | FieldKind::Uint64 if field.component.wire_role == Some(1) => {
                children.push(CheckedNode::Primitive(
                    primitive(contract, owner_field, 8, None).ok_or_else(|| {
                        lower_error("unsupported_envelope_header", &field.full_name)
                    })?,
                ));
            }
            _ => return Err(lower_error("unsupported_envelope_header", &field.full_name)),
        }
    }
    Ok(CheckedNode::Sequence {
        children,
        tail: SequenceTail::Exact,
        checks: Vec::new(),
    })
}

/// Lower one native root through the shared checked IR. This first supported
/// expansion is the common fixed header plus optional type-6 tagged IE shape.
/// It is selected from wire roles and typed parameters, never a message name.
pub fn lower_root(contract: &SourceContract, root: &str) -> Result<CheckedNode, NasLibraryError> {
    let (library, message) = inspect(contract, root)?;
    if message.envelope_role.is_some() {
        let envelope = envelope_metadata(contract, root)?
            .ok_or_else(|| lower_error("missing_envelope_metadata", root))?;
        return lower_envelope(contract, root, &message, envelope);
    }
    let contract_message = contract
        .messages
        .iter()
        .find(|candidate| candidate.full_name == root)
        .ok_or_else(|| lower_error("missing_contract_message", root))?;
    let mut epd = None;
    let mut code = None;
    let mut shared: Vec<SharedHeaderFields> = Vec::new();
    let mut pre_code: Vec<(&NasField, &ContractField)> = Vec::new();
    let mut tail_fields: Vec<(&NasField, &ContractField)> = Vec::new();
    for field in &message.fields {
        let contract_field = contract_field(contract_message, field)
            .ok_or_else(|| lower_error("missing_contract_field", &field.full_name))?;
        match field.component.wire_role {
            Some(5) => epd = Some((field, contract_field)),
            Some(6) => code = Some((field, contract_field)),
            Some(1)
                if field.family == NasFieldFamily::M
                    && field.component.format == Some(1)
                    && field.component.bit_width.is_none()
                    && field.component.iei.is_none() =>
            {
                pre_code.push((field, contract_field));
            }
            role if matches!(role, Some(7 | 2))
                || (role.is_none()
                    && field.family == NasFieldFamily::M
                    && field.component.bit_octet.is_some()
                    && field.component.bit_width.is_some()) =>
            {
                let octet = field
                    .component
                    .bit_octet
                    .ok_or_else(|| lower_error("missing_shared_bit_layout", &field.full_name))?;
                let msb = field
                    .component
                    .bit_msb
                    .ok_or_else(|| lower_error("missing_shared_bit_layout", &field.full_name))?;
                let entry = shared.iter_mut().find(|(candidate, _)| *candidate == octet);
                match entry {
                    Some((_, members)) => members.push((msb, field, contract_field)),
                    None => shared.push((octet, vec![(msb, field, contract_field)])),
                }
            }
            _ => {
                if matches!(field.family, NasFieldFamily::O | NasFieldFamily::C)
                    || (field.family == NasFieldFamily::M
                        && matches!(field.component.format, Some(1 | 4 | 6))
                        && field.component.iei.is_none())
                {
                    tail_fields.push((field, contract_field));
                } else {
                    return Err(lower_error("unsupported_native_field", &field.full_name));
                }
            }
        }
    }
    let (epd_field, epd_contract) = epd.ok_or_else(|| lower_error("missing_epd", root))?;
    let (code_field, code_contract) =
        code.ok_or_else(|| lower_error("missing_message_code", root))?;
    if epd_field.kind != FieldKind::Enum || code_field.kind != FieldKind::Enum {
        return Err(lower_error("unsupported_header_type", root));
    }
    let mut children = vec![CheckedNode::Primitive(
        primitive(
            contract,
            epd_contract,
            8,
            Some(message.extended_protocol_discriminator),
        )
        .ok_or_else(|| lower_error("missing_epd_enumeration", root))?,
    )];
    for (field, contract_field) in pre_code {
        if field.kind == FieldKind::Message {
            return Err(lower_error(
                "unsupported_header_structure",
                &field.full_name,
            ));
        }
        children.push(CheckedNode::Primitive(
            primitive(contract, contract_field, 8, None)
                .ok_or_else(|| lower_error("unsupported_header_field", &field.full_name))?,
        ));
    }
    shared.sort_by_key(|(octet, _)| *octet);
    let mut code_inserted = false;
    for (octet, mut members) in shared {
        if octet > 2 && !code_inserted {
            children.push(CheckedNode::Primitive(
                primitive(contract, code_contract, 8, message.message_type_code)
                    .ok_or_else(|| lower_error("missing_message_code_enumeration", root))?,
            ));
            code_inserted = true;
        }
        members.sort_by_key(|member| std::cmp::Reverse(member.0));
        let mut specs = Vec::new();
        let mut total = 0u64;
        for (_, field, contract_field) in members {
            let width = field
                .component
                .bit_width
                .ok_or_else(|| lower_error("missing_shared_bit_width", &field.full_name))?;
            let spec = primitive(contract, contract_field, width, None)
                .and_then(|spec| constrain_primitive(spec, &field.component))
                .ok_or_else(|| lower_error("unsupported_shared_field", &field.full_name))?;
            total = total
                .checked_add(width)
                .ok_or_else(|| lower_error("header_width_overflow", root))?;
            specs.push(spec);
        }
        if total != 8 {
            return Err(lower_error("unsupported_shared_group_width", root));
        }
        children.push(CheckedNode::AtomicGroup {
            members: specs,
            width: 8,
        });
    }
    if !code_inserted {
        children.push(CheckedNode::Primitive(
            primitive(contract, code_contract, 8, message.message_type_code)
                .ok_or_else(|| lower_error("missing_message_code_enumeration", root))?,
        ));
    }
    for (field, contract_field) in tail_fields {
        let (nested_minimum, nested_maximum) =
            ie_bounds(contract, contract_field).unwrap_or((None, None));
        let minimum = field
            .component
            .value_min_octets
            .or(nested_minimum)
            .unwrap_or(0);
        let maximum = field
            .component
            .value_max_octets
            .or(nested_maximum)
            .ok_or_else(|| lower_error("missing_ie_maximum", &field.full_name))?;
        let leaf = optional_leaf(contract, contract_field);
        if field.family == NasFieldFamily::M {
            match field.component.format {
                Some(4 | 6) => {
                    if let Some(body) =
                        nested_structured_body(contract, &library.rules, contract_field)
                        && let Some(TypeRef::Message(message_id)) = contract_field.type_ref
                    {
                        children.push(CheckedNode::PrefixedMessageCall {
                            message: message_id,
                            full_name: field.full_name.clone(),
                            field: contract_field.id,
                            scoped: false,
                            prefix_bits: if field.component.format == Some(4) {
                                8
                            } else {
                                16
                            },
                            unit_bits: 8,
                            included_bits: 0,
                            region_bits: None,
                            length_units: None,
                            min_units: Some(minimum),
                            max_units: Some(maximum),
                            at_bit: None,
                            body: Box::new(body),
                        });
                    } else {
                        let carrier = leaf.or_else(|| {
                            (minimum == maximum && field.kind == FieldKind::Message)
                                .then_some(field.id)
                        });
                        children.push(CheckedNode::PrefixedOctets(PrefixedOctetsSpec {
                            field: carrier.ok_or_else(|| {
                                lower_error("unsupported_nested_ie", &field.full_name)
                            })?,
                            name: field.full_name.clone(),
                            prefix_bits: if field.component.format == Some(4) {
                                8
                            } else {
                                16
                            },
                            included_bits: 0,
                            min_octets: minimum,
                            max_octets: maximum,
                            at_bit: None,
                        }));
                    }
                }
                Some(1) if contract_field.kind == FieldKind::Message => {
                    if let Some(spec) = single_leaf_v(contract, contract_field) {
                        children.push(CheckedNode::Primitive(spec));
                    } else if minimum == maximum && maximum > 0 {
                        children.push(CheckedNode::Octets(OctetStringSpec {
                            field: field.id,
                            name: field.full_name.clone(),
                            octets: maximum,
                            rest_reserve_bits: None,
                            at_bit: None,
                        }));
                    } else {
                        return Err(lower_error(
                            "unsupported_mandatory_structure",
                            &field.full_name,
                        ));
                    }
                }
                _ => return Err(lower_error("unsupported_mandatory_ie", &field.full_name)),
            }
            continue;
        }
        let format = field
            .component
            .format
            .ok_or_else(|| lower_error("missing_ie_format", &field.full_name))?;
        let iei = field
            .component
            .iei
            .ok_or_else(|| lower_error("missing_iei", &field.full_name))?;
        if !(1..=255).contains(&iei) {
            return Err(lower_error("unsupported_iei_width", &field.full_name));
        }
        let narrow_tv = format == 3
            && minimum == 1
            && maximum == 1
            && field
                .component
                .value_bits
                .is_some_and(|bits| (1..=7).contains(&bits));
        let iei_bits = if narrow_tv {
            8 - field.component.value_bits.unwrap_or(0)
        } else {
            field.component.iei_width_bits.unwrap_or(8)
        };
        if !(1..=8).contains(&iei_bits) || iei >= (1u64 << iei_bits) {
            return Err(lower_error("unsupported_iei_width", &field.full_name));
        }
        let arm = match format {
            3 if narrow_tv => {
                let width = field.component.value_bits.unwrap_or(0);
                TableArmSpec::Scalar(PrimitiveSpec {
                    field: field.id,
                    name: field.full_name.clone(),
                    width,
                    primitive: PrimitiveType::Unsigned,
                    byte_order: ByteOrder::Big,
                    bit_order: BitOrder::MsbFirst,
                    at_bit: None,
                    constraint: None,
                    enum_id: None,
                    enum_values: Vec::new(),
                })
            }
            3 if minimum == maximum => {
                if let Some(leaf) = leaf {
                    TableArmSpec::Octets(OctetStringSpec {
                        field: leaf,
                        name: field.full_name.clone(),
                        octets: maximum,
                        rest_reserve_bits: None,
                        at_bit: None,
                    })
                } else if let Some(spec) = single_leaf_v(contract, contract_field) {
                    if maximum.checked_mul(8) != Some(spec.width) {
                        return Err(lower_error("unsupported_ie_length", &field.full_name));
                    }
                    TableArmSpec::Scalar(spec)
                } else if field.kind == FieldKind::Message {
                    TableArmSpec::Octets(OctetStringSpec {
                        field: field.id,
                        name: field.full_name.clone(),
                        octets: maximum,
                        rest_reserve_bits: None,
                        at_bit: None,
                    })
                } else {
                    return Err(lower_error(
                        "unsupported_optional_structure",
                        &field.full_name,
                    ));
                }
            }
            5 | 7 => {
                if let Some(leaf) = leaf {
                    TableArmSpec::PrefixedOctets(PrefixedOctetsSpec {
                        field: leaf,
                        name: field.full_name.clone(),
                        prefix_bits: if format == 5 { 8 } else { 16 },
                        included_bits: 0,
                        min_octets: minimum,
                        max_octets: maximum,
                        at_bit: None,
                    })
                } else if let Some(body) =
                    nested_structured_body(contract, &library.rules, contract_field)
                {
                    TableArmSpec::PrefixedMessage {
                        field: field.id,
                        name: field.full_name.clone(),
                        prefix_bits: if format == 5 { 8 } else { 16 },
                        unit_bits: 8,
                        included_bits: 0,
                        min_units: minimum,
                        max_units: maximum,
                        body: Box::new(body),
                        plan_node: None,
                    }
                } else {
                    let carrier = (minimum == maximum && field.kind == FieldKind::Message)
                        .then_some(field.id)
                        .ok_or_else(|| lower_error("unsupported_nested_ie", &field.full_name))?;
                    TableArmSpec::PrefixedOctets(PrefixedOctetsSpec {
                        field: carrier,
                        name: field.full_name.clone(),
                        prefix_bits: if format == 5 { 8 } else { 16 },
                        included_bits: 0,
                        min_octets: minimum,
                        max_octets: maximum,
                        at_bit: None,
                    })
                }
            }
            _ => return Err(lower_error("unsupported_optional_ie", &field.full_name)),
        };
        let arm_field = arm.field();
        let supplied_fields = match &arm {
            TableArmSpec::PrefixedMessage { body, .. } => {
                let mut fields = Vec::new();
                push_node_fields(body, &mut fields);
                fields
            }
            _ => vec![arm_field],
        };
        let tag_mask = (1u64 << iei_bits) - 1;
        let mut rows = vec![TableChoiceArm {
            case: iei,
            row_id: format!("iei_{iei:02x}"),
            spec: Some(arm.clone()),
            body_fields: supplied_fields.clone(),
            receive_only: false,
            otherwise: false,
            mask: tag_mask,
            skip: false,
            unsupported: false,
            denied: false,
            frame_prefix_bits: None,
            limit: None,
            first: false,
            skip_on_range_path: None,
            skip_on_check_paths: Vec::new(),
        }];
        for alternate in &field.component.alternate_iei {
            if alternate
                .iei_width_bits
                .is_some_and(|width| width != iei_bits)
                || alternate.iei == 0
                || alternate.iei >= (1u64 << iei_bits)
                || alternate.iei == iei
            {
                return Err(lower_error("unsupported_alternate_iei", &field.full_name));
            }
            rows.push(TableChoiceArm {
                case: alternate.iei,
                row_id: format!("alt_iei_{:02x}", alternate.iei),
                spec: Some(arm.clone()),
                body_fields: supplied_fields.clone(),
                receive_only: true,
                otherwise: false,
                mask: tag_mask,
                skip: false,
                unsupported: false,
                denied: false,
                frame_prefix_bits: None,
                limit: None,
                first: false,
                skip_on_range_path: None,
                skip_on_check_paths: Vec::new(),
            });
        }
        rows.push(TableChoiceArm {
            case: 0,
            row_id: "absent".to_string(),
            spec: None,
            body_fields: Vec::new(),
            receive_only: false,
            otherwise: true,
            mask: 0,
            skip: false,
            unsupported: false,
            denied: false,
            frame_prefix_bits: None,
            limit: None,
            first: false,
            skip_on_range_path: None,
            skip_on_check_paths: Vec::new(),
        });
        children.push(CheckedNode::TableChoice(TableChoiceSpec {
            selectors: Vec::new(),
            selector_name: field.full_name.clone(),
            prefix_bits: Some(iei_bits),
            rows,
            arm_fields: supplied_fields,
        }));
    }
    if children.is_empty() {
        return Err(lower_error("empty_native_root", root));
    }
    Ok(CheckedNode::Sequence {
        children,
        tail: SequenceTail::Exact,
        checks: Vec::new(),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn field_presence_condition_converts_present_and_absent() {
        let spec = PrimitiveSpec {
            field: FieldId(7),
            name: "flag".to_string(),
            width: 1,
            primitive: PrimitiveType::Boolean,
            byte_order: ByteOrder::Big,
            bit_order: BitOrder::MsbFirst,
            at_bit: None,
            constraint: None,
            enum_id: None,
            enum_values: Vec::new(),
        };
        let mut specs = BTreeMap::new();
        specs.insert("flag".to_string(), (spec, 0u64));
        let base = NasConditionOperand {
            kind: 3,
            operator: 7,
            context_key: None,
            message: None,
            field: Some("flag".to_string()),
            integer_values: Vec::new(),
            enum_values: Vec::new(),
            directions: Vec::new(),
        };
        assert_eq!(
            field_presence_expression(&base, &specs, Some(8)),
            Some(BoolExpr::Present(FieldId(7)))
        );
        let absent = NasConditionOperand {
            operator: 8,
            ..base.clone()
        };
        assert_eq!(
            field_presence_expression(&absent, &specs, Some(8)),
            Some(BoolExpr::Not(Box::new(BoolExpr::Present(FieldId(7)))))
        );
        assert_eq!(field_presence_expression(&base, &specs, Some(0)), None);
    }

    #[test]
    fn component_discriminator_metadata_is_parsed() {
        let span = crate::descriptor::Span { start: 0, end: 1 };
        let field =
            |number: u32, name: &str, value: DecodedValue| crate::descriptor::DecodedField {
                number,
                name: name.to_string(),
                value,
                span,
            };
        let option = crate::descriptor::DecodedOption {
            extension: "ca.protocol.nas.COMPONENT".to_string(),
            number: 53213,
            extendee: "google.protobuf.FieldOptions".to_string(),
            value: DecodedValue::Message {
                type_name: "ca.protocol.nas.v1.Component".to_string(),
                fields: vec![
                    field(22, "discriminator", DecodedValue::Uint32(65)),
                    field(
                        23,
                        "discriminator_kind",
                        DecodedValue::Enum {
                            type_name: "NasDiscriminatorKind".to_string(),
                            number: 2,
                            name: None,
                        },
                    ),
                    field(
                        32,
                        "discriminator_source_kind",
                        DecodedValue::Enum {
                            type_name: "NasDiscriminatorSourceKind".to_string(),
                            number: 1,
                            name: None,
                        },
                    ),
                    field(
                        33,
                        "discriminator_source_field",
                        DecodedValue::String("container_identifier".to_string()),
                    ),
                    field(
                        34,
                        "discriminator_source_message",
                        DecodedValue::String("ca.protocol.nas.v1.AdditionalParameter".to_string()),
                    ),
                ],
            },
            key_span: span,
            span,
        };
        let component = parse_component(&option).unwrap();
        assert_eq!(component.discriminator, Some(65));
        assert_eq!(component.discriminator_kind, Some(2));
        assert_eq!(component.discriminator_source_kind, Some(1));
        assert_eq!(
            component.discriminator_source_field.as_deref(),
            Some("container_identifier")
        );
        assert_eq!(
            component.discriminator_source_message.as_deref(),
            Some("ca.protocol.nas.v1.AdditionalParameter")
        );
    }
}
