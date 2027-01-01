//! Versioned NAS protocol-library metadata interpretation (03a).
//!
//! This module reads the pinned native NAS extension family from the checked
//! descriptor. It produces normalized facts only; CoreSyntax validation and
//! ProfilePlan construction remain in their existing generic stages.

use crate::contract::SourceContract;
use crate::descriptor::{DecodedValue, FieldKind, MessageDescriptor, OptionsBag};
use crate::value::FieldId;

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
    pub format: Option<i32>,
    pub category: Option<i32>,
    pub encoding_order: Option<u64>,
    pub length_indicator: Option<i32>,
    pub value_min_octets: Option<u64>,
    pub value_max_octets: Option<u64>,
    pub bit_octet: Option<u64>,
    pub bit_msb: Option<u64>,
    pub bit_width: Option<u64>,
    pub condition_rule_id: Option<String>,
    pub repetition: Option<i32>,
    pub element_layout_rule_id: Option<String>,
    pub count_source_field: Option<String>,
    pub value_source: Option<String>,
    pub delegation_rule_id: Option<String>,
    pub wire_role: Option<i32>,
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

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct NasMessage {
    pub full_name: String,
    pub name: String,
    pub message_type_code: u64,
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

fn parse_component(
    option: &crate::descriptor::DecodedOption,
) -> Result<NasComponent, NasLibraryError> {
    let fields = fields_of(option)?;
    let path = option.extension.as_str();
    Ok(NasComponent {
        iei: uint_field(fields, "iei", path)?,
        iei_width_bits: uint_field(fields, "iei_width_bits", path)?,
        format: enum_field(fields, "format", path)?,
        category: enum_field(fields, "category", path)?,
        encoding_order: uint_field(fields, "encoding_order", path)?,
        length_indicator: enum_field(fields, "length_indicator", path)?,
        value_min_octets: uint_field(fields, "value_min_octets", path)?,
        value_max_octets: uint_field(fields, "value_max_octets", path)?,
        bit_octet: uint_field(fields, "bit_octet", path)?,
        bit_msb: uint_field(fields, "bit_msb", path)?,
        bit_width: uint_field(fields, "bit_width", path)?,
        condition_rule_id: string_field(fields, "condition_rule_id", path)?.map(str::to_string),
        repetition: enum_field(fields, "repetition", path)?,
        element_layout_rule_id: string_field(fields, "element_layout_rule_id", path)?
            .map(str::to_string),
        count_source_field: string_field(fields, "count_source_field", path)?.map(str::to_string),
        value_source: string_field(fields, "value_source", path)?.map(str::to_string),
        delegation_rule_id: string_field(fields, "delegation_rule_id", path)?.map(str::to_string),
        wire_role: enum_field(fields, "wire_role", path)?,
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
        }
    }
    if modules.is_empty() || !modules.contains(&NAS_REGISTRY_VERSION) {
        return Err(error("missing_nas_library", root));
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
    let message_type_code = uint_field(message_fields, "message_type_code", root)?
        .filter(|value| *value <= 0xff)
        .ok_or_else(|| error("invalid_message_type_code", root))?;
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
    Ok((
        NasLibrary {
            schema_version: NAS_SCHEMA_VERSION.to_string(),
            registry_version: NAS_REGISTRY_VERSION,
        },
        NasMessage {
            full_name: root.to_string(),
            name,
            message_type_code,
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
