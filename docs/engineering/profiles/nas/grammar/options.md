# 选项合同 · 226 个字段与 130 个枚举值

[语法设计](../../../../archive/zh-CN/design/generic-codec/grammar-coverage.zh-CN.md) · [字段与枚举](options.md) · [规则](rules.md) · [步骤](steps.md) · [引用](refs.md)

固定 DescriptorSet 858133e3，Schema 2.4.0，Registry 8。统计动态解析后的 ListFields，重复项按元素计。隐式默认零值可能没有独立记录。入口表示审查职责，不代表已经验证。Evidence 只保留来源，不从文字生成执行逻辑。

## 字段

| 消息 | 字段 | 编号 | 类型 | 基数 | 观测数 | 入口 |
|---|---|---|---|---|---|---|
| NasAlternateIei | iei | 1 | UINT32 | singular | 8 | R5 |
| NasAlternateIei | iei_width_bits | 2 | UINT32 | singular | 8 | R5 |
| NasAlternateIei | condition_rule_id | 3 | STRING | singular | 8 | R5 |
| NasAlternateIei | spec_ref | 4 | STRING | singular | 8 | Evidence |
| NasLengthWidthCase | discriminator_field | 1 | STRING | singular | 23 | R4 |
| NasLengthWidthCase | when_value | 2 | UINT32 | singular | 23 | R4 |
| NasLengthWidthCase | width | 3 | NasLengthIndicator | singular | 22 | R4 |
| NasLengthWidthCase | direction | 4 | NasMessageDirection | singular | 16 | R4 |
| NasLengthWidthRule | default_width | 1 | NasLengthIndicator | singular | 3 | R4 |
| NasLengthWidthRule | cases | 2 | NasLengthWidthCase | repeated | 23 | R4 |
| NasAlternateIeiRule | primary_iei | 1 | UINT32 | singular | 8 | R5 |
| NasAlternateIeiRule | alternate_iei | 2 | UINT32 | singular | 8 | R5 |
| NasAlternateIeiRule | iei_width_bits | 3 | UINT32 | singular | 8 | R5 |
| NasAlternateIeiRule | message_type_code | 4 | UINT32 | singular | 8 | R5 |
| NasAlternateIeiRule | message_name | 5 | STRING | singular | 8 | R5 |
| NasFieldReference | message | 1 | STRING | singular | 775 | Scope |
| NasFieldReference | field | 2 | STRING | singular | 987 | Scope |
| NasConditionOperand | kind | 1 | NasConditionOperandKind | singular | 680 | R1 |
| NasConditionOperand | operator | 2 | NasConditionOperator | singular | 680 | R1 |
| NasConditionOperand | context_key | 3 | STRING | singular | 372 | R1 |
| NasConditionOperand | field | 4 | NasFieldReference | singular | 306 | R1 |
| NasConditionOperand | integer_values | 5 | INT64 | repeated | 157 | R1 |
| NasConditionOperand | enum_values | 6 | STRING | repeated | 217 | R1 |
| NasConditionOperand | directions | 7 | NasMessageDirection | repeated | 2 | R1 |
| NasConditionExpression | operand | 1 | NasConditionOperand | oneof | 680 | R1 |
| NasConditionExpression | all_of | 2 | NasConditionAllOf | oneof | 125 | R1 |
| NasConditionExpression | any_of | 3 | NasConditionAnyOf | oneof | 14 | R1 |
| NasConditionExpression | not | 4 | NasConditionExpression | oneof | 8 | R1 |
| NasConditionAllOf | operands | 1 | NasConditionExpression | repeated | 298 | R1 |
| NasConditionAnyOf | operands | 1 | NasConditionExpression | repeated | 32 | R1 |
| NasConditionBinding | field | 1 | NasFieldReference | singular | 489 | R1 |
| NasConditionBinding | expression | 2 | NasConditionExpression | singular | 489 | R1 |
| NasConditionBinding | scope | 3 | NasConditionScope | singular | 489 | R1 |
| NasConditionBinding | note | 4 | STRING | optional | 0 | Evidence |
| NasConditionBinding | presence_relation | 5 | NasConditionPresenceRelation | singular | 489 | R1 |
| NasEnvelopeSelectorTerm | field | 1 | NasFieldReference | singular | 2 | C11 |
| NasEnvelopeSelectorTerm | integer_values | 2 | INT64 | repeated | 0 | C11 |
| NasEnvelopeSelectorTerm | enum_values | 3 | STRING | repeated | 5 | C11 |
| NasEnvelopeMetadata | role | 1 | NasEnvelopeRole | singular | 1 | C11/C9 |
| NasEnvelopeMetadata | selector | 2 | NasEnvelopeSelectorTerm | repeated | 2 | C11/C9 |
| NasEnvelopeMetadata | opaque_payload | 3 | NasFieldReference | singular | 1 | C11/C9 |
| NasEnvelopeMetadata | opaque_payload_boundary | 4 | NasEnvelopePayloadBoundary | singular | 1 | C11/C9 |
| NasEnvelopeMetadata | opaque_payload_min_octets | 5 | UINT32 | optional | 1 | C11/C9 |
| NasEnvelopeMetadata | opaque_payload_max_octets | 6 | UINT32 | optional | 1 | C11/C9 |
| NasEnvelopeMetadata | notes | 7 | STRING | optional | 1 | Evidence |
| NasConditionRule | bindings | 1 | NasConditionBinding | repeated | 489 | R1 |
| NasConditionRule | context_description | 2 | STRING | optional | 380 | Evidence |
| NasLayoutStep | id | 1 | STRING | singular | 905 | S1–S9 |
| NasLayoutStep | kind | 2 | NasLayoutStepKind | singular | 905 | S1–S9 |
| NasLayoutStep | field | 3 | STRING | singular | 636 | S1–S9 |
| NasLayoutStep | octets | 4 | UINT32 | singular | 2 | S1–S9 |
| NasLayoutStep | length_width | 5 | NasLengthIndicator | singular | 53 | S1–S9 |
| NasLayoutStep | length_derivation_rule_id | 6 | STRING | singular | 79 | S1–S9 |
| NasLayoutStep | element_layout_rule_id | 7 | STRING | singular | 128 | S1–S9 |
| NasLayoutStep | count_rule_id | 8 | STRING | singular | 26 | S1–S9 |
| NasLayoutStep | condition_rule_id | 9 | STRING | singular | 64 | S1–S9 |
| NasLayoutStep | steps | 10 | NasLayoutStep | repeated | 82 | S1–S9 |
| NasLayoutStep | termination | 11 | NasLayoutTermination | singular | 80 | S1–S9 |
| NasLayoutStep | terminator_values | 12 | UINT32 | repeated | 8 | S1–S9 |
| NasLayoutStep | terminator_width_octets | 13 | UINT32 | singular | 1 | S1–S9 |
| NasLayoutStep | length_from_field | 15 | STRING | optional | 24 | S1–S9 |
| NasLayoutStep | shares_discriminator_octet | 16 | BOOL | optional | 2 | S1–S9 |
| NasLayoutStep | delegation_rule_id | 17 | STRING | optional | 0 | S1–S9 |
| NasLayoutStep | notes | 14 | STRING | optional | 8 | Evidence |
| NasElementLayoutRule | element_message | 1 | STRING | singular | 205 | R2 |
| NasElementLayoutRule | steps | 2 | NasLayoutStep | repeated | 823 | R2 |
| NasPlacementSegment | segment | 1 | UINT32 | singular | 24 | R3 |
| NasPlacementSegment | fields | 2 | NasFieldReference | repeated | 27 | R3 |
| NasPlacementSegment | shares_octet_with_previous | 3 | BOOL | singular | 0 | R3 |
| NasPlacementSegment | notes | 4 | STRING | optional | 3 | Evidence |
| NasPlacementRule | kind | 1 | NasPlacementKind | singular | 10 | R3 |
| NasPlacementRule | after_block | 2 | STRING | singular | 10 | R3 |
| NasPlacementRule | segments | 3 | NasPlacementSegment | repeated | 24 | R3 |
| NasCountCase | when_value | 1 | INT64 | repeated | 0 | R6 |
| NasCountCase | when_enum_value | 2 | STRING | repeated | 5 | R6 |
| NasCountCase | source | 3 | NasCountSource | singular | 5 | R6 |
| NasCountCase | constant | 4 | UINT32 | singular | 0 | R6 |
| NasCountCase | list_field | 5 | NasFieldReference | optional | 1 | R6 |
| NasCountRule | count_field | 1 | NasFieldReference | singular | 28 | R6 |
| NasCountRule | list_field | 2 | NasFieldReference | singular | 28 | R6 |
| NasCountRule | default_source | 3 | NasCountSource | singular | 28 | R6 |
| NasCountRule | default_constant | 4 | UINT32 | singular | 0 | R6 |
| NasCountRule | discriminator_field | 5 | NasFieldReference | singular | 3 | R6 |
| NasCountRule | cases | 6 | NasCountCase | repeated | 5 | R6 |
| NasCountRule | min_count | 7 | UINT32 | singular | 10 | R6 |
| NasCountRule | max_count | 8 | UINT32 | singular | 28 | R6 |
| NasLengthDerivationCase | discriminator_field | 1 | STRING | singular | 1 | R7 |
| NasLengthDerivationCase | when_value | 2 | INT64 | repeated | 0 | R7 |
| NasLengthDerivationCase | when_enum_value | 3 | STRING | repeated | 1 | R7 |
| NasLengthDerivationCase | measure | 4 | NasLengthMeasure | singular | 1 | R7 |
| NasLengthDerivationCase | constant_octets | 5 | UINT32 | singular | 1 | R7 |
| NasLengthDerivationRule | length_field | 1 | NasFieldReference | singular | 82 | R7 |
| NasLengthDerivationRule | default_measure | 2 | NasLengthMeasure | singular | 82 | R7 |
| NasLengthDerivationRule | measured_field | 3 | NasFieldReference | singular | 14 | R7 |
| NasLengthDerivationRule | discriminator_field | 4 | NasFieldReference | singular | 1 | R7 |
| NasLengthDerivationRule | cases | 5 | NasLengthDerivationCase | repeated | 1 | R7 |
| NasLengthDerivationRule | length_width_rule_id | 6 | STRING | singular | 3 | R7 |
| NasLengthDerivationRule | includes_length_field_itself | 7 | BOOL | singular | 0 | R7 |
| NasSequencePairing | list_field | 1 | NasFieldReference | singular | 1 | R8 |
| NasSequencePairing | discriminator_field | 2 | STRING | singular | 1 | R8 |
| NasSequencePairing | first_values | 3 | INT64 | repeated | 1 | R8 |
| NasSequencePairing | second_values | 4 | INT64 | repeated | 1 | R8 |
| NasSequencePairing | one_to_one | 5 | BOOL | singular | 1 | R8 |
| NasSequencePairing | adjacent | 6 | BOOL | singular | 1 | R8 |
| NasConsistencyRule | kind | 1 | NasConsistencyKind | singular | 2 | R8 |
| NasConsistencyRule | fields | 2 | NasFieldReference | repeated | 4 | R8 |
| NasConsistencyRule | sequence_pairing | 3 | NasSequencePairing | optional | 1 | R8 |
| NasConsistencyRule | note | 4 | STRING | optional | 1 | Evidence |
| NasDelegatedRule | specification | 1 | STRING | singular | 115 | Evidence |
| NasDelegatedRule | clause | 2 | STRING | singular | 115 | Evidence |
| NasDelegatedRule | table | 3 | STRING | optional | 5 | Evidence |
| NasDelegatedRule | boundary | 4 | NasDelegationBoundary | singular | 113 | R9 |
| NasDelegatedRule | fixed_octets | 5 | UINT32 | singular | 43 | R9 |
| NasDelegatedRule | variant_octets | 6 | UINT32 | repeated | 0 | R9 |
| NasDelegatedRule | value_domain_delegated | 7 | BOOL | singular | 115 | R9 |
| NasDelegatedRule | boundary_known | 8 | BOOL | singular | 113 | R9 |
| NasDelegatedRule | boundary_spec_ref | 9 | STRING | optional | 115 | Evidence |
| NasDelegatedRule | note | 10 | STRING | optional | 25 | Evidence |
| NasRuleDefinition | id | 1 | STRING | singular | 833 | Registry |
| NasRuleDefinition | kind | 2 | NasRuleKind | singular | 833 | Registry |
| NasRuleDefinition | spec_ref | 3 | STRING | singular | 833 | Evidence |
| NasRuleDefinition | summary | 4 | STRING | singular | 833 | Evidence |
| NasRuleDefinition | length_width | 5 | NasLengthWidthRule | optional | 3 | R4 |
| NasRuleDefinition | alternate_iei | 6 | NasAlternateIeiRule | optional | 8 | R5 |
| NasRuleDefinition | condition | 7 | NasConditionRule | optional | 380 | R1 |
| NasRuleDefinition | element_layout | 8 | NasElementLayoutRule | optional | 205 | R2 |
| NasRuleDefinition | placement | 9 | NasPlacementRule | optional | 10 | R3 |
| NasRuleDefinition | count | 10 | NasCountRule | optional | 28 | R6 |
| NasRuleDefinition | length_derivation | 11 | NasLengthDerivationRule | optional | 82 | R7 |
| NasRuleDefinition | consistency | 12 | NasConsistencyRule | optional | 2 | R8 |
| NasRuleDefinition | delegated | 13 | NasDelegatedRule | optional | 115 | R9 |
| NasRuleDefinition | readiness | 14 | NasRuleReadiness | singular | 833 | Registry |
| NasRuleDefinition | readiness_note | 15 | STRING | optional | 303 | Evidence |
| NasSpecConflict | id | 1 | STRING | singular | 22 | Conflict |
| NasSpecConflict | clause | 2 | STRING | singular | 22 | Evidence |
| NasSpecConflict | clause_assertion | 3 | STRING | singular | 22 | Conflict |
| NasSpecConflict | table | 4 | STRING | singular | 22 | Evidence |
| NasSpecConflict | table_assertion | 5 | STRING | singular | 22 | Conflict |
| NasSpecConflict | schema_resolution | 6 | STRING | singular | 22 | Conflict |
| NasSpecConflict | validator_treatment | 7 | NasSpecConflictTreatment | singular | 22 | Conflict |
| NasSpecConflict | rule_ids | 8 | STRING | repeated | 14 | Conflict |
| NasFieldMetadata | iei | 1 | UINT32 | optional | 365 | C11 |
| NasFieldMetadata | iei_width_bits | 2 | UINT32 | optional | 365 | C11 |
| NasFieldMetadata | format | 3 | NasIeFormat | singular | 669 | Frame |
| NasFieldMetadata | category | 4 | NasIeCategory | singular | 669 | Frame |
| NasFieldMetadata | presence | 5 | NasIePresence | singular | 966 | C5 |
| NasFieldMetadata | encoding_order | 6 | UINT32 | optional | 1930 | C2 |
| NasFieldMetadata | length_indicator | 7 | NasLengthIndicator | singular | 335 | C3 |
| NasFieldMetadata | value_min_octets | 8 | UINT32 | optional | 669 | C3 |
| NasFieldMetadata | value_max_octets | 9 | UINT32 | optional | 669 | C3 |
| NasFieldMetadata | bit_octet | 10 | UINT32 | optional | 917 | C7 |
| NasFieldMetadata | bit_msb | 11 | UINT32 | optional | 889 | C7 |
| NasFieldMetadata | bit_width | 12 | UINT32 | optional | 930 | C1 |
| NasFieldMetadata | spec_clause | 13 | STRING | optional | 1816 | Evidence |
| NasFieldMetadata | spec_table | 14 | STRING | optional | 1632 | Evidence |
| NasFieldMetadata | condition_rule_id | 15 | STRING | optional | 489 | R1 |
| NasFieldMetadata | condition_spec_ref | 16 | STRING | optional | 489 | Evidence |
| NasFieldMetadata | repetition | 17 | NasIeRepetition | singular | 760 | C6 |
| NasFieldMetadata | element_layout_rule_id | 18 | STRING | optional | 94 | R2 |
| NasFieldMetadata | count_source_field | 19 | STRING | optional | 22 | R6 |
| NasFieldMetadata | value_source | 20 | STRING | optional | 1301 | Field |
| NasFieldMetadata | spec_delegation | 21 | STRING | optional | 33 | R9 |
| NasFieldMetadata | discriminator | 22 | UINT32 | optional | 63 | C4 |
| NasFieldMetadata | discriminator_kind | 23 | NasDiscriminatorKind | singular | 57 | C4 |
| NasFieldMetadata | variable_position | 24 | BOOL | optional | 27 | C7 |
| NasFieldMetadata | placement_rule_id | 25 | STRING | optional | 27 | R3 |
| NasFieldMetadata | notes | 26 | STRING | optional | 1312 | Evidence |
| NasFieldMetadata | value_min | 27 | UINT64 | optional | 185 | C1 |
| NasFieldMetadata | value_max | 28 | UINT64 | optional | 185 | C1 |
| NasFieldMetadata | value_bits | 29 | UINT32 | optional | 138 | C1 |
| NasFieldMetadata | length_width_rule_id | 30 | STRING | optional | 3 | R4 |
| NasFieldMetadata | alternate_iei | 31 | NasAlternateIei | repeated | 8 | R5 |
| NasFieldMetadata | discriminator_source_kind | 32 | NasDiscriminatorSourceKind | singular | 154 | C4 |
| NasFieldMetadata | discriminator_source_field | 33 | STRING | optional | 128 | Scope |
| NasFieldMetadata | discriminator_source_message | 34 | STRING | optional | 123 | Scope |
| NasFieldMetadata | count_rule_id | 35 | STRING | optional | 28 | R6 |
| NasFieldMetadata | length_derivation_rule_id | 36 | STRING | optional | 82 | R7 |
| NasFieldMetadata | delegation_rule_id | 37 | STRING | optional | 123 | R9 |
| NasFieldMetadata | consistency_rule_id | 38 | STRING | optional | 4 | R8 |
| NasFieldMetadata | decoder_only | 39 | BOOL | optional | 2 | Field |
| NasFieldMetadata | wire_role | 40 | NasWireRole | singular | 669 | Frame |
| NasFixedBitRegion | bit_octet | 1 | UINT32 | singular | 250 | C1/C7 |
| NasFixedBitRegion | bit_msb | 2 | UINT32 | singular | 250 | C1/C7 |
| NasFixedBitRegion | bit_width | 3 | UINT32 | singular | 250 | C1/C7 |
| NasFixedBitRegion | value | 4 | UINT64 | singular | 2 | C1/C7 |
| NasFixedBitRegion | spec_ref | 5 | STRING | optional | 250 | Evidence |
| NasFixedBitRegion | notes | 6 | STRING | optional | 250 | Evidence |
| NasMessageWireMetadata | fixed_bit_regions | 1 | NasFixedBitRegion | repeated | 250 | C7/R2 |
| NasMessageWireMetadata | value_octets | 2 | UINT32 | optional | 27 | C7/R2 |
| NasMessageWireMetadata | notes | 3 | STRING | optional | 70 | Evidence |
| NasMessageWireMetadata | layout_rule_id | 4 | STRING | optional | 110 | C7/R2 |
| NasIeMetadata | name | 1 | STRING | singular | 177 | C3/C8 |
| NasIeMetadata | specification | 2 | STRING | singular | 177 | Evidence |
| NasIeMetadata | clause | 3 | STRING | singular | 177 | Evidence |
| NasIeMetadata | table | 4 | STRING | optional | 177 | Evidence |
| NasIeMetadata | value_min_octets | 5 | UINT32 | optional | 176 | C3/C8 |
| NasIeMetadata | value_max_octets | 6 | UINT32 | optional | 176 | C3/C8 |
| NasIeMetadata | repetition | 7 | NasIeRepetition | singular | 177 | C3/C8 |
| NasIeMetadata | definition_source | 8 | STRING | optional | 47 | Evidence |
| NasIeMetadata | notes | 9 | STRING | optional | 95 | Evidence |
| NasIeMetadata | spec_conflicts | 10 | NasSpecConflict | repeated | 22 | C3/C8 |
| NasIeMetadata | value_layout_rule_id | 11 | STRING | optional | 41 | C3/C8 |
| NasMessageMetadata | name | 1 | STRING | singular | 58 | C11 |
| NasMessageMetadata | specification | 2 | STRING | singular | 58 | Evidence |
| NasMessageMetadata | clause | 3 | STRING | singular | 58 | Evidence |
| NasMessageMetadata | table | 4 | STRING | optional | 58 | Evidence |
| NasMessageMetadata | message_type_code | 5 | UINT32 | singular | 57 | C11 |
| NasMessageMetadata | extended_protocol_discriminator | 6 | UINT32 | singular | 58 | C11 |
| NasMessageMetadata | direction | 7 | STRING | singular | 58 | C11 |
| NasMessageMetadata | significance | 8 | STRING | singular | 58 | C11 |
| NasMessageMetadata | mandatory_ie_count | 9 | UINT32 | singular | 58 | C11 |
| NasMessageMetadata | optional_ie_count | 10 | UINT32 | singular | 39 | C11 |
| NasMessageMetadata | schema_version | 11 | STRING | singular | 58 | C11 |
| NasMessageMetadata | field_number_policy | 12 | STRING | singular | 58 | C11 |
| NasMessageMetadata | notes | 13 | STRING | optional | 9 | Evidence |
| NasMessageMetadata | mandatory_header_presence_policy | 14 | STRING | optional | 58 | C11 |
| NasFileMetadata | schema_version | 1 | STRING | singular | 8 | Registry |
| NasFileMetadata | specification | 2 | STRING | singular | 8 | Evidence |
| NasFileMetadata | schema_identity | 3 | STRING | singular | 8 | Registry |
| NasFileMetadata | field_number_policy | 4 | STRING | singular | 8 | Registry |
| NasFileMetadata | iei_mapping_policy | 5 | STRING | singular | 8 | Registry |
| NasFileMetadata | notes | 6 | STRING | optional | 0 | Evidence |
| NasFileMetadata | rules_registry_version | 7 | UINT32 | singular | 1 | Registry |
| NasFileMetadata | rules_registry_description | 8 | STRING | singular | 1 | Evidence |
| NasFileMetadata | rules | 9 | NasRuleDefinition | repeated | 833 | Registry |
| NasFileMetadata | descriptor_identity_policy | 10 | STRING | optional | 1 | Registry |

## 枚举

| 枚举族 | 符号 | 值 | 观测数 | 入口 |
|---|---|---|---|---|
| NasIeFormat | NAS_IE_FORMAT_UNSPECIFIED | 0 | 0 | Frame |
| NasIeFormat | NAS_IE_FORMAT_V | 1 | 278 | Frame |
| NasIeFormat | NAS_IE_FORMAT_T | 2 | 0 | Frame |
| NasIeFormat | NAS_IE_FORMAT_TV | 3 | 56 | Frame |
| NasIeFormat | NAS_IE_FORMAT_LV | 4 | 8 | Frame |
| NasIeFormat | NAS_IE_FORMAT_TLV | 5 | 201 | Frame |
| NasIeFormat | NAS_IE_FORMAT_LV_E | 6 | 18 | Frame |
| NasIeFormat | NAS_IE_FORMAT_TLV_E | 7 | 108 | Frame |
| NasIeCategory | NAS_IE_CATEGORY_UNSPECIFIED | 0 | 0 | Frame |
| NasIeCategory | NAS_IE_CATEGORY_TYPE_1 | 1 | 137 | Frame |
| NasIeCategory | NAS_IE_CATEGORY_TYPE_2 | 2 | 0 | Frame |
| NasIeCategory | NAS_IE_CATEGORY_TYPE_3 | 3 | 197 | Frame |
| NasIeCategory | NAS_IE_CATEGORY_TYPE_4 | 4 | 209 | Frame |
| NasIeCategory | NAS_IE_CATEGORY_TYPE_6 | 6 | 126 | Frame |
| NasIePresence | NAS_IE_PRESENCE_UNSPECIFIED | 0 | 0 | C5 |
| NasIePresence | NAS_IE_PRESENCE_MANDATORY | 1 | 309 | C5 |
| NasIePresence | NAS_IE_PRESENCE_OPTIONAL | 2 | 478 | C5 |
| NasIePresence | NAS_IE_PRESENCE_CONDITIONAL | 3 | 179 | C5 |
| NasWireRole | NAS_WIRE_ROLE_UNSPECIFIED | 0 | 0 | Frame |
| NasWireRole | NAS_WIRE_ROLE_HEADER | 1 | 195 | Frame |
| NasWireRole | NAS_WIRE_ROLE_SPARE_HALF_OCTET | 2 | 46 | Frame |
| NasWireRole | NAS_WIRE_ROLE_MANDATORY_IE | 3 | 63 | Frame |
| NasWireRole | NAS_WIRE_ROLE_OPTIONAL_IE | 4 | 365 | Frame |
| NasIeRepetition | NAS_IE_REPETITION_UNSPECIFIED | 0 | 0 | C6 |
| NasIeRepetition | NAS_IE_REPETITION_NOT_REPEATED | 1 | 842 | C6 |
| NasIeRepetition | NAS_IE_REPETITION_REPEATED_OPTIONAL | 2 | 61 | C6 |
| NasIeRepetition | NAS_IE_REPETITION_REPEATED_REQUIRED | 3 | 34 | C6 |
| NasLengthIndicator | NAS_LENGTH_INDICATOR_NONE | 0 | 0 | C3 |
| NasLengthIndicator | NAS_LENGTH_INDICATOR_ONE_OCTET | 1 | 260 | C3 |
| NasLengthIndicator | NAS_LENGTH_INDICATOR_TWO_OCTETS | 2 | 153 | C3 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_UNSPECIFIED | 0 | 0 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_PACKET_FILTER_COMPONENT_TYPE | 1 | 25 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID | 2 | 7 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_EPS_PARAMETER_ID | 3 | 0 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_SERVICE_LEVEL_AA_PARAMETER_TYPE | 4 | 7 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_MULTICAST_MBS_SESSION_ID_TYPE | 5 | 3 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID | 6 | 3 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_NON_3GPP_PDU_SESSION_TYPE | 7 | 4 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_SERVICE_LEVEL_AA_SERVER_ADDRESS_TYPE | 8 | 4 | C4 |
| NasDiscriminatorKind | NAS_DISCRIMINATOR_KIND_IPV6_ADDRESS_OR_PREFIX | 9 | 4 | C4 |
| NasDiscriminatorSourceKind | NAS_DISCRIMINATOR_SOURCE_KIND_UNSPECIFIED | 0 | 0 | Scope |
| NasDiscriminatorSourceKind | NAS_DISCRIMINATOR_SOURCE_KIND_WIRE_TYPE_OCTET | 1 | 26 | Scope |
| NasDiscriminatorSourceKind | NAS_DISCRIMINATOR_SOURCE_KIND_SIBLING_FIELD | 2 | 114 | Scope |
| NasDiscriminatorSourceKind | NAS_DISCRIMINATOR_SOURCE_KIND_ANCESTOR_FIELD | 3 | 9 | Scope |
| NasDiscriminatorSourceKind | NAS_DISCRIMINATOR_SOURCE_KIND_EMBEDDED_IEI | 4 | 5 | Scope |
| NasMessageDirection | NAS_MESSAGE_DIRECTION_UNSPECIFIED | 0 | 0 | C11 |
| NasMessageDirection | NAS_MESSAGE_DIRECTION_MS_TO_NETWORK | 1 | 10 | C11 |
| NasMessageDirection | NAS_MESSAGE_DIRECTION_NETWORK_TO_MS | 2 | 8 | C11 |
| NasRuleKind | NAS_RULE_KIND_UNSPECIFIED | 0 | 0 | Registry |
| NasRuleKind | NAS_RULE_KIND_CONDITIONAL | 1 | 380 | Registry |
| NasRuleKind | NAS_RULE_KIND_ELEMENT_LAYOUT | 2 | 205 | Registry |
| NasRuleKind | NAS_RULE_KIND_PLACEMENT | 3 | 10 | Registry |
| NasRuleKind | NAS_RULE_KIND_LENGTH_WIDTH | 4 | 3 | Registry |
| NasRuleKind | NAS_RULE_KIND_ALTERNATE_IEI | 5 | 8 | Registry |
| NasRuleKind | NAS_RULE_KIND_COUNT | 6 | 28 | Registry |
| NasRuleKind | NAS_RULE_KIND_LENGTH_DERIVATION | 7 | 82 | Registry |
| NasRuleKind | NAS_RULE_KIND_CONSISTENCY | 8 | 2 | Registry |
| NasRuleKind | NAS_RULE_KIND_DELEGATED_STRUCTURE | 9 | 115 | Registry |
| NasRuleReadiness | NAS_RULE_READINESS_UNSPECIFIED | 0 | 0 | Registry |
| NasRuleReadiness | NAS_RULE_READINESS_EXECUTABLE | 1 | 458 | Registry |
| NasRuleReadiness | NAS_RULE_READINESS_EXECUTABLE_WITH_CONTEXT | 2 | 0 | Registry |
| NasRuleReadiness | NAS_RULE_READINESS_DELEGATED | 3 | 114 | Registry |
| NasRuleReadiness | NAS_RULE_READINESS_INCOMPLETE | 4 | 3 | Registry |
| NasRuleReadiness | NAS_RULE_READINESS_SEMANTIC_ONLY | 5 | 258 | Registry |
| NasEnvelopeRole | NAS_ENVELOPE_ROLE_UNSPECIFIED | 0 | 0 | C11 |
| NasEnvelopeRole | NAS_ENVELOPE_ROLE_SECURITY_PROTECTED | 1 | 1 | C11 |
| NasEnvelopePayloadBoundary | NAS_ENVELOPE_PAYLOAD_BOUNDARY_UNSPECIFIED | 0 | 0 | C9 |
| NasEnvelopePayloadBoundary | NAS_ENVELOPE_PAYLOAD_BOUNDARY_TO_ENVELOPE_END | 1 | 1 | C9 |
| NasConditionScope | NAS_CONDITION_SCOPE_UNSPECIFIED | 0 | 0 | R1 |
| NasConditionScope | NAS_CONDITION_SCOPE_ENCODE | 1 | 175 | R1 |
| NasConditionScope | NAS_CONDITION_SCOPE_DECODE | 2 | 0 | R1 |
| NasConditionScope | NAS_CONDITION_SCOPE_BOTH | 3 | 314 | R1 |
| NasConditionPresenceRelation | NAS_CONDITION_PRESENCE_RELATION_UNSPECIFIED | 0 | 0 | R1 |
| NasConditionPresenceRelation | NAS_CONDITION_PRESENCE_RELATION_NECESSARY_ONLY | 1 | 76 | R1 |
| NasConditionPresenceRelation | NAS_CONDITION_PRESENCE_RELATION_SUFFICIENT_ONLY | 2 | 206 | R1 |
| NasConditionPresenceRelation | NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL | 3 | 206 | R1 |
| NasConditionPresenceRelation | NAS_CONDITION_PRESENCE_RELATION_ADVISORY | 4 | 1 | R1 |
| NasConditionOperandKind | NAS_CONDITION_OPERAND_KIND_UNSPECIFIED | 0 | 0 | R1 |
| NasConditionOperandKind | NAS_CONDITION_OPERAND_KIND_CONTEXT_FLAG | 1 | 372 | R1 |
| NasConditionOperandKind | NAS_CONDITION_OPERAND_KIND_FIELD_VALUE | 2 | 267 | R1 |
| NasConditionOperandKind | NAS_CONDITION_OPERAND_KIND_FIELD_PRESENCE | 3 | 39 | R1 |
| NasConditionOperandKind | NAS_CONDITION_OPERAND_KIND_MESSAGE_DIRECTION | 4 | 2 | R1 |
| NasConditionOperandKind | NAS_CONDITION_OPERAND_KIND_SEQUENCE_PREDECESSOR | 5 | 0 | R1 |
| NasConditionOperandKind | NAS_CONDITION_OPERAND_KIND_SEQUENCE_SUCCESSOR | 6 | 0 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_UNSPECIFIED | 0 | 0 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_IS_TRUE | 1 | 370 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_IS_FALSE | 2 | 2 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_EQUALS | 3 | 141 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_NOT_EQUALS | 4 | 8 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_IN | 5 | 111 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_NOT_IN | 6 | 9 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_PRESENT | 7 | 28 | R1 |
| NasConditionOperator | NAS_CONDITION_OPERATOR_ABSENT | 8 | 11 | R1 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_UNSPECIFIED | 0 | 0 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_FIXED_OCTETS | 1 | 0 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_FIELD | 2 | 447 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_LENGTH_FIELD | 3 | 79 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_DISCRIMINATOR_OCTET | 4 | 1 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_ONE_OF_VARIANT | 5 | 29 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_REPEATED_ELEMENT | 6 | 80 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_CONDITIONAL_BLOCK | 7 | 64 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_END | 8 | 205 | R2 |
| NasLayoutStepKind | NAS_LAYOUT_STEP_KIND_DELEGATED_PAYLOAD | 9 | 0 | R2 |
| NasLayoutTermination | NAS_LAYOUT_TERMINATION_UNSPECIFIED | 0 | 0 | C6 |
| NasLayoutTermination | NAS_LAYOUT_TERMINATION_CONTAINER_END | 1 | 53 | C6 |
| NasLayoutTermination | NAS_LAYOUT_TERMINATION_ELEMENT_COUNT | 2 | 26 | C6 |
| NasLayoutTermination | NAS_LAYOUT_TERMINATION_NEXT_MARKER | 3 | 1 | C6 |
| NasPlacementKind | NAS_PLACEMENT_KIND_UNSPECIFIED | 0 | 0 | R3 |
| NasPlacementKind | NAS_PLACEMENT_KIND_TRAILER_AFTER_BLOCK | 1 | 10 | R3 |
| NasPlacementKind | NAS_PLACEMENT_KIND_ABSOLUTE_OFFSET | 2 | 0 | R3 |
| NasCountSource | NAS_COUNT_SOURCE_UNSPECIFIED | 0 | 0 | R6 |
| NasCountSource | NAS_COUNT_SOURCE_CONSTANT | 1 | 4 | R6 |
| NasCountSource | NAS_COUNT_SOURCE_ENCODED_ELEMENT_COUNT | 2 | 29 | R6 |
| NasLengthMeasure | NAS_LENGTH_MEASURE_UNSPECIFIED | 0 | 0 | R7 |
| NasLengthMeasure | NAS_LENGTH_MEASURE_FOLLOWING_OCTETS_IN_ELEMENT | 1 | 68 | R7 |
| NasLengthMeasure | NAS_LENGTH_MEASURE_NAMED_FIELD_OCTETS | 2 | 14 | R7 |
| NasLengthMeasure | NAS_LENGTH_MEASURE_CONSTANT_OCTETS | 3 | 1 | R7 |
| NasConsistencyKind | NAS_CONSISTENCY_KIND_UNSPECIFIED | 0 | 0 | R8 |
| NasConsistencyKind | NAS_CONSISTENCY_KIND_SEQUENCE_PAIRING | 1 | 1 | R8 |
| NasConsistencyKind | NAS_CONSISTENCY_KIND_PRESENCE_PAIRING | 2 | 0 | R8 |
| NasConsistencyKind | NAS_CONSISTENCY_KIND_MUTUAL_EXCLUSION | 3 | 1 | R8 |
| NasDelegationBoundary | NAS_DELEGATION_BOUNDARY_UNSPECIFIED | 0 | 0 | R9 |
| NasDelegationBoundary | NAS_DELEGATION_BOUNDARY_LENGTH_DELIMITED | 1 | 60 | R9 |
| NasDelegationBoundary | NAS_DELEGATION_BOUNDARY_ENCLOSING_REMAINING | 2 | 10 | R9 |
| NasDelegationBoundary | NAS_DELEGATION_BOUNDARY_FIXED_OCTETS | 3 | 43 | R9 |
| NasDelegationBoundary | NAS_DELEGATION_BOUNDARY_VARIANT_OCTETS | 4 | 0 | R9 |
| NasSpecConflictTreatment | NAS_SPEC_CONFLICT_TREATMENT_UNSPECIFIED | 0 | 0 | Conflict |
| NasSpecConflictTreatment | NAS_SPEC_CONFLICT_TREATMENT_ENFORCE | 1 | 0 | Conflict |
| NasSpecConflictTreatment | NAS_SPEC_CONFLICT_TREATMENT_DO_NOT_ENFORCE_PENDING_REVIEW | 2 | 18 | Conflict |
| NasSpecConflictTreatment | NAS_SPEC_CONFLICT_TREATMENT_SCHEMA_FOLLOWS_TABLE | 3 | 4 | Conflict |
