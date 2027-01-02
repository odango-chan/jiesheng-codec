//! Typed SourceContract assembled from one checked descriptor generation.
//!
//! This stage resolves declaration references and records stable message,
//! enum and field identities in declaration order. It charges the Load
//! resolve events and never publishes a partial contract. IR lowering and
//! ProfilePlan instantiation are later stages and are not represented by a
//! successful value here.
//!
//! Diagnostics stay inline because the first refused resolve event must not
//! allocate.
#![allow(clippy::result_large_err)]

use crate::budget::{Budget, BudgetFailure, Demand, Dimension};
use crate::descriptor::{
    DecodedValue, DescriptorError, DescriptorSet, EnumDescriptor, FieldDescriptor, FieldKind,
    Label, MessageDescriptor, OptionsBag, Origin, PresenceKind, Span,
};
use crate::error::{Code, Phase};
use crate::value::{EnumId, FieldId, MessageId};
use std::collections::BTreeMap;

/// A resolved type reference.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum TypeRef {
    Message(MessageId),
    Enum(EnumId),
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ContractOneof {
    pub name: String,
    pub synthetic: bool,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ContractField {
    pub id: FieldId,
    pub name: String,
    pub full_name: String,
    pub number: i32,
    pub kind: FieldKind,
    pub label: Label,
    pub presence: PresenceKind,
    /// Real oneof index; synthetic proto3-optional oneofs are not real arms.
    pub real_oneof: Option<usize>,
    pub type_ref: Option<TypeRef>,
    pub extendee: Option<MessageId>,
    pub proto3_optional: bool,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ContractMessage {
    pub id: MessageId,
    pub full_name: String,
    pub file: String,
    pub fields: Vec<ContractField>,
    pub oneofs: Vec<ContractOneof>,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ContractEnum {
    pub id: EnumId,
    pub full_name: String,
    pub file: String,
    pub values: Vec<(String, i32)>,
    pub span: Span,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct ContractExtension {
    pub id: FieldId,
    pub full_name: String,
    pub extendee: MessageId,
    pub field: ContractField,
}

/// Stable message-reference graph. A topological order is recorded when the
/// graph is acyclic; recursive Schema is rejected for V1.
#[derive(Clone, Debug, Default, Eq, PartialEq)]
pub struct ReferenceGraph {
    pub edges: BTreeMap<MessageId, Vec<MessageId>>,
    pub topological_order: Vec<MessageId>,
    /// True when at least one message-type reference cycle exists in the
    /// source graph. Metadata-only cycles (for example descriptor.proto) are
    /// retained here; callable-root admission decides whether recursion is in
    /// scope for a particular Load.
    pub recursive: bool,
}

#[derive(Clone, Debug)]
pub struct SourceContract {
    pub descriptor: DescriptorSet,
    pub artifact: String,
    pub imports: BTreeMap<String, Vec<String>>,
    pub messages: Vec<ContractMessage>,
    pub enums: Vec<ContractEnum>,
    pub extensions: Vec<ContractExtension>,
    pub references: ReferenceGraph,
    pub budget: Budget,
    message_index: BTreeMap<String, usize>,
    enum_index: BTreeMap<String, usize>,
}

#[derive(Clone, Debug, Default)]
pub struct ContractGeneration {
    current: Option<SourceContract>,
}

impl ContractGeneration {
    pub fn current(&self) -> Option<&SourceContract> {
        self.current.as_ref()
    }

    pub fn replace(
        &mut self,
        candidate: Result<SourceContract, DescriptorError>,
    ) -> Result<(), DescriptorError> {
        match candidate {
            Ok(contract) => {
                self.current = Some(contract);
                Ok(())
            }
            Err(error) => Err(error),
        }
    }
}

impl SourceContract {
    pub fn message(&self, full_name: &str) -> Option<&ContractMessage> {
        self.message_index
            .get(full_name)
            .and_then(|index| self.messages.get(*index))
    }

    pub fn enum_by_name(&self, full_name: &str) -> Option<&ContractEnum> {
        self.enum_index
            .get(full_name)
            .and_then(|index| self.enums.get(*index))
    }

    pub fn message_by_id(&self, id: MessageId) -> Option<&ContractMessage> {
        self.messages.get(usize::try_from(id.0).ok()?)
    }

    /// Whether the reference subgraph reachable from one root message is
    /// acyclic. Metadata roots such as descriptor.proto may be recursive.
    pub fn root_is_acyclic(&self, full_name: &str) -> Option<bool> {
        let root = self.message(full_name)?.id;
        let mut seen = BTreeMap::new();
        let mut visiting = Vec::new();
        fn visit(
            id: MessageId,
            graph: &ReferenceGraph,
            seen: &mut BTreeMap<MessageId, bool>,
            visiting: &mut Vec<MessageId>,
        ) -> bool {
            if let Some(done) = seen.get(&id) {
                return *done;
            }
            if visiting.contains(&id) {
                return false;
            }
            visiting.push(id);
            let acyclic = graph
                .edges
                .get(&id)
                .map(|targets| {
                    targets
                        .iter()
                        .all(|target| visit(*target, graph, seen, visiting))
                })
                .unwrap_or(true);
            visiting.pop();
            seen.insert(id, acyclic);
            acyclic
        }
        Some(visit(root, &self.references, &mut seen, &mut visiting))
    }

    pub fn enum_by_id(&self, id: EnumId) -> Option<&ContractEnum> {
        self.enums.get(usize::try_from(id.0).ok()?)
    }
}

struct Builder {
    artifact: String,
    budget: Budget,
    messages: Vec<ContractMessage>,
    enums: Vec<ContractEnum>,
    extensions: Vec<ContractExtension>,
    message_ids: BTreeMap<String, MessageId>,
    enum_ids: BTreeMap<String, EnumId>,
    next_field: u32,
    records_live: u64,
}

fn failure_error(
    artifact: &str,
    budget: Budget,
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
        phase: Phase::Resolve,
        artifact: artifact.to_string(),
        path,
        byte_offset: None,
        dimension,
        budget,
    }
}

fn source_error(
    artifact: &str,
    budget: Budget,
    code: Code,
    path: String,
    offset: Option<u64>,
) -> DescriptorError {
    DescriptorError {
        code,
        origin: Origin::Source,
        phase: Phase::Resolve,
        artifact: artifact.to_string(),
        path,
        byte_offset: offset,
        dimension: None,
        budget,
    }
}

impl Builder {
    fn charge(&mut self, path: &str, steps: u64, bytes: u64) -> Result<(), DescriptorError> {
        let demand = Demand::ZERO
            .add(Dimension::EvaluationSteps, steps)
            .and_then(|demand| demand.add(Dimension::CumulativeAllocatedBytes, bytes))
            .and_then(|demand| demand.add(Dimension::PeakLiveBytes, bytes));
        let Ok(demand) = demand else {
            return Err(source_error(
                &self.artifact,
                self.budget,
                Code::ArithmeticOverflow,
                path.to_string(),
                None,
            ));
        };
        let reservation = self.budget.precharge(demand).map_err(|failure| {
            failure_error(&self.artifact, self.budget, path.to_string(), failure)
        })?;
        self.budget.settle(reservation, demand).map_err(|failure| {
            failure_error(&self.artifact, self.budget, path.to_string(), failure)
        })?;
        self.records_live = self.records_live.checked_add(bytes).ok_or_else(|| {
            source_error(
                &self.artifact,
                self.budget,
                Code::ArithmeticOverflow,
                path.to_string(),
                None,
            )
        })?;
        Ok(())
    }

    fn event(&mut self, path: &str) -> Result<(), DescriptorError> {
        self.charge(path, 1, 64)
    }

    fn declare_message(
        &mut self,
        file: &str,
        message: &MessageDescriptor,
    ) -> Result<(), DescriptorError> {
        let id = MessageId(u32::try_from(self.messages.len()).map_err(|_| {
            source_error(
                &self.artifact,
                self.budget,
                Code::ArithmeticOverflow,
                message.full_name.clone(),
                Some(message.span.start),
            )
        })?);
        if self.message_ids.contains_key(&message.full_name) {
            return Err(source_error(
                &self.artifact,
                self.budget,
                Code::InvalidSource,
                format!("message[{}]", message.full_name),
                Some(message.span.start),
            ));
        }
        self.event(&format!("message[{}]", message.full_name))?;
        self.message_ids.insert(message.full_name.clone(), id);
        self.messages.push(ContractMessage {
            id,
            full_name: message.full_name.clone(),
            file: file.to_string(),
            fields: Vec::new(),
            oneofs: message
                .oneofs
                .iter()
                .map(|oneof| ContractOneof {
                    name: oneof.name.clone(),
                    synthetic: oneof.synthetic,
                })
                .collect(),
            span: message.span,
        });
        self.charge_options(&message.options, &format!("message[{}]", message.full_name))?;
        for oneof in &message.oneofs {
            self.event(&format!("oneof[{}]", oneof.name))?;
            self.charge_options(&oneof.options, &format!("oneof[{}]", oneof.name))?;
        }
        for nested in &message.nested_messages {
            self.declare_message(file, nested)?;
        }
        for nested in &message.nested_enums {
            self.declare_enum(file, nested)?;
        }
        Ok(())
    }

    fn declare_enum(
        &mut self,
        file: &str,
        enumeration: &EnumDescriptor,
    ) -> Result<(), DescriptorError> {
        let id = EnumId(u32::try_from(self.enums.len()).map_err(|_| {
            source_error(
                &self.artifact,
                self.budget,
                Code::ArithmeticOverflow,
                enumeration.full_name.clone(),
                Some(enumeration.span.start),
            )
        })?);
        if self.enum_ids.contains_key(&enumeration.full_name) {
            return Err(source_error(
                &self.artifact,
                self.budget,
                Code::InvalidSource,
                format!("enum[{}]", enumeration.full_name),
                Some(enumeration.span.start),
            ));
        }
        self.event(&format!("enum[{}]", enumeration.full_name))?;
        self.enum_ids.insert(enumeration.full_name.clone(), id);
        self.enums.push(ContractEnum {
            id,
            full_name: enumeration.full_name.clone(),
            file: file.to_string(),
            values: enumeration
                .values
                .iter()
                .map(|value| (value.name.clone(), value.number))
                .collect(),
            span: enumeration.span,
        });
        self.charge_options(
            &enumeration.options,
            &format!("enum[{}]", enumeration.full_name),
        )?;
        for value in &enumeration.values {
            self.event(&format!("enum_value[{}]", value.name))?;
            self.charge_options(&value.options, &format!("enum_value[{}]", value.name))?;
        }
        Ok(())
    }

    fn resolve_type(
        &self,
        field: &FieldDescriptor,
        kind: FieldKind,
        type_name: &str,
        path: &str,
    ) -> Result<TypeRef, DescriptorError> {
        let normalized = type_name.strip_prefix('.').unwrap_or(type_name);
        match kind {
            FieldKind::Message | FieldKind::Group => self
                .message_ids
                .get(normalized)
                .copied()
                .map(TypeRef::Message)
                .ok_or_else(|| {
                    source_error(
                        &self.artifact,
                        self.budget,
                        Code::UnresolvedReference,
                        format!("{path}.type_name"),
                        Some(field.span.start),
                    )
                }),
            FieldKind::Enum => self
                .enum_ids
                .get(normalized)
                .copied()
                .map(TypeRef::Enum)
                .ok_or_else(|| {
                    source_error(
                        &self.artifact,
                        self.budget,
                        Code::UnresolvedReference,
                        format!("{path}.type_name"),
                        Some(field.span.start),
                    )
                }),
            _ => Err(source_error(
                &self.artifact,
                self.budget,
                Code::InternalInvariantViolation,
                format!("{path}.type_name"),
                Some(field.span.start),
            )),
        }
    }

    fn charge_options(&mut self, options: &OptionsBag, path: &str) -> Result<(), DescriptorError> {
        for (index, _) in options.occurrences.iter().enumerate() {
            self.event(&format!("{path}.option[{index}]"))?;
        }
        for (index, option) in options.decoded.iter().enumerate() {
            self.event(&format!("{path}.option[{index}]"))?;
            self.charge_decoded(&option.value, path)?;
        }
        Ok(())
    }

    fn build_field(
        &mut self,
        field: &FieldDescriptor,
        path: &str,
    ) -> Result<ContractField, DescriptorError> {
        self.event(&format!("field[{}]", field.full_name))?;
        let mut type_ref = None;
        if let Some(type_name) = &field.type_name {
            if matches!(
                field.kind,
                FieldKind::Message | FieldKind::Group | FieldKind::Enum
            ) {
                self.event(&format!("reference[{path}]"))?;
                type_ref = Some(self.resolve_type(field, field.kind, type_name, path)?);
                if field.kind == FieldKind::Enum && !matches!(type_ref, Some(TypeRef::Enum(_))) {
                    return Err(source_error(
                        &self.artifact,
                        self.budget,
                        Code::InvalidSource,
                        format!("{path}.type_name"),
                        Some(field.span.start),
                    ));
                }
                if matches!(field.kind, FieldKind::Message | FieldKind::Group)
                    && !matches!(type_ref, Some(TypeRef::Message(_)))
                {
                    return Err(source_error(
                        &self.artifact,
                        self.budget,
                        Code::InvalidSource,
                        format!("{path}.type_name"),
                        Some(field.span.start),
                    ));
                }
            }
        } else if matches!(
            field.kind,
            FieldKind::Message | FieldKind::Group | FieldKind::Enum
        ) {
            return Err(source_error(
                &self.artifact,
                self.budget,
                Code::UnresolvedReference,
                format!("{path}.type_name"),
                Some(field.span.start),
            ));
        }
        let extendee = if let Some(extendee) = &field.extendee {
            self.event(&format!("reference[{path}.extendee]"))?;
            let normalized = extendee.strip_prefix('.').unwrap_or(extendee);
            Some(self.message_ids.get(normalized).copied().ok_or_else(|| {
                source_error(
                    &self.artifact,
                    self.budget,
                    Code::UnresolvedReference,
                    format!("{path}.extendee"),
                    Some(field.span.start),
                )
            })?)
        } else {
            None
        };
        self.charge_options(&field.options, path)?;
        let id = FieldId(self.next_field);
        self.next_field = self.next_field.checked_add(1).ok_or_else(|| {
            source_error(
                &self.artifact,
                self.budget,
                Code::ArithmeticOverflow,
                path.to_string(),
                Some(field.span.start),
            )
        })?;
        Ok(ContractField {
            id,
            name: field.name.clone(),
            full_name: field.full_name.clone(),
            number: field.number,
            kind: field.kind,
            label: field.label,
            presence: field.presence,
            real_oneof: field
                .real_oneof
                .and_then(|index| usize::try_from(index).ok()),
            type_ref,
            extendee,
            proto3_optional: field.proto3_optional,
            span: field.span,
        })
    }

    fn charge_decoded(&mut self, value: &DecodedValue, path: &str) -> Result<(), DescriptorError> {
        match value {
            DecodedValue::Message { fields, .. } => {
                for field in fields {
                    self.event(&format!("{path}.option[{}]", field.number))?;
                    self.charge_decoded(&field.value, path)?;
                }
            }
            DecodedValue::List(values) => {
                for value in values {
                    self.event(path)?;
                    self.charge_decoded(value, path)?;
                }
            }
            _ => {}
        }
        Ok(())
    }

    fn fill_message(
        &mut self,
        file: &str,
        message: &MessageDescriptor,
    ) -> Result<(), DescriptorError> {
        let Some(message_id) = self.message_ids.get(&message.full_name).copied() else {
            return Err(source_error(
                &self.artifact,
                self.budget,
                Code::InternalInvariantViolation,
                format!("message[{}]", message.full_name),
                Some(message.span.start),
            ));
        };
        let index = usize::try_from(message_id.0).map_err(|_| {
            source_error(
                &self.artifact,
                self.budget,
                Code::ArithmeticOverflow,
                message.full_name.clone(),
                Some(message.span.start),
            )
        })?;
        // Charge the message body after its declaration, preserving source order.
        for (field_index, field) in message.fields.iter().enumerate() {
            let path = format!("{}.field[{field_index}]", message.full_name);
            let contract_field = self.build_field(field, &path)?;
            self.messages[index].fields.push(contract_field);
        }
        for (extension_index, extension) in message.extensions.iter().enumerate() {
            let path = format!("{}.extension[{extension_index}]", message.full_name);
            let field = self.build_field(extension, &path)?;
            let extendee = field.extendee.ok_or_else(|| {
                source_error(
                    &self.artifact,
                    self.budget,
                    Code::InvalidSource,
                    format!("{path}.extendee"),
                    Some(extension.span.start),
                )
            })?;
            self.extensions.push(ContractExtension {
                id: field.id,
                full_name: extension.full_name.clone(),
                extendee,
                field,
            });
        }
        for nested in &message.nested_messages {
            self.fill_message(file, nested)?;
        }
        let _ = file;
        Ok(())
    }
}

impl SourceContract {
    /// Build a typed contract from one checked descriptor generation. The
    /// descriptor's ledger is continued, not reset. A failed build returns
    /// the charged prefix and no contract.
    pub fn build(descriptor: DescriptorSet) -> Result<SourceContract, DescriptorError> {
        let artifact = descriptor.artifact.clone();
        let mut imports = BTreeMap::new();
        for file in &descriptor.files {
            imports.insert(
                file.name.clone(),
                descriptor.import_closure(&file.name)?.files,
            );
        }
        let budget = descriptor.budget;
        let mut builder = Builder {
            artifact: artifact.clone(),
            budget,
            messages: Vec::new(),
            enums: Vec::new(),
            extensions: Vec::new(),
            message_ids: BTreeMap::new(),
            enum_ids: BTreeMap::new(),
            next_field: 0,
            records_live: 0,
        };
        for file in &descriptor.files {
            builder.charge_options(&file.options, &format!("file[{}]", file.name))?;
            for service in &file.services {
                builder.event(&format!("service[{}]", service.name))?;
                builder.charge_options(&service.options, &format!("service[{}]", service.name))?;
                for method in &service.methods {
                    builder.event(&format!("method[{}]", method.name))?;
                    builder.charge_options(&method.options, &format!("method[{}]", method.name))?;
                }
            }
            for message in &file.messages {
                builder.declare_message(&file.name, message)?;
            }
            for enumeration in &file.enums {
                builder.declare_enum(&file.name, enumeration)?;
            }
        }
        for file in &descriptor.files {
            for message in &file.messages {
                builder.fill_message(&file.name, message)?;
            }
        }
        for file in &descriptor.files {
            for extension in &file.extensions {
                let path = format!("file[{}].extension[{}]", file.name, extension.name);
                let field = builder.build_field(extension, &path)?;
                let extendee = field.extendee.ok_or_else(|| {
                    source_error(
                        &artifact,
                        builder.budget,
                        Code::InvalidSource,
                        format!("{path}.extendee"),
                        Some(extension.span.start),
                    )
                })?;
                builder.extensions.push(ContractExtension {
                    id: field.id,
                    full_name: extension.full_name.clone(),
                    extendee,
                    field,
                });
            }
        }
        let mut edges: BTreeMap<MessageId, Vec<MessageId>> = BTreeMap::new();
        for message in &builder.messages {
            let mut targets = Vec::new();
            for field in &message.fields {
                if let Some(TypeRef::Message(target)) = field.type_ref
                    && !targets.contains(&target)
                {
                    targets.push(target);
                }
            }
            edges.insert(message.id, targets);
        }
        let (topological_order, recursive) = topological_order(&builder.messages, &edges);
        builder.event("publish")?;
        let live = Demand::ZERO
            .add(Dimension::PeakLiveBytes, builder.records_live)
            .map_err(|_| {
                source_error(
                    &artifact,
                    builder.budget,
                    Code::ArithmeticOverflow,
                    "publish".to_string(),
                    None,
                )
            })?;
        builder.budget.release_live(live).map_err(|failure| {
            failure_error(&artifact, builder.budget, "publish".to_string(), failure)
        })?;
        let mut message_index = BTreeMap::new();
        for (index, message) in builder.messages.iter().enumerate() {
            message_index.insert(message.full_name.clone(), index);
        }
        let mut enum_index = BTreeMap::new();
        for (index, enumeration) in builder.enums.iter().enumerate() {
            enum_index.insert(enumeration.full_name.clone(), index);
        }
        let budget = builder.budget;
        let messages = builder.messages;
        let enums = builder.enums;
        let extensions = builder.extensions;
        Ok(SourceContract {
            descriptor,
            artifact,
            imports,
            messages,
            enums,
            extensions,
            references: ReferenceGraph {
                edges,
                topological_order,
                recursive,
            },
            budget,
            message_index,
            enum_index,
        })
    }
}

fn topological_order(
    messages: &[ContractMessage],
    edges: &BTreeMap<MessageId, Vec<MessageId>>,
) -> (Vec<MessageId>, bool) {
    let mut incoming: BTreeMap<MessageId, usize> = messages
        .iter()
        .map(|message| (message.id, 0usize))
        .collect();
    for targets in edges.values() {
        for target in targets {
            if let Some(count) = incoming.get_mut(target) {
                *count += 1;
            }
        }
    }
    let mut ready: Vec<MessageId> = incoming
        .iter()
        .filter_map(|(id, count)| (*count == 0).then_some(*id))
        .collect();
    ready.sort();
    let mut order = Vec::new();
    let mut position = 0;
    while position < ready.len() {
        let id = ready[position];
        position += 1;
        order.push(id);
        if let Some(targets) = edges.get(&id) {
            for target in targets {
                if let Some(count) = incoming.get_mut(target) {
                    *count = count.saturating_sub(1);
                    if *count == 0 {
                        ready.push(*target);
                    }
                }
            }
        }
    }
    let recursive = order.len() != messages.len();
    (order, recursive)
}
