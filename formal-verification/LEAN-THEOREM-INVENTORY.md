# NAS Lean theorem inventory — exact consolidated baseline

**Audit date:** 2026-12-28  
**Repository:** `odango-chan/nas-codec`  
**PR:** [#152 — Consolidate generic Codec formal proofs and model contracts](https://github.com/odango-chan/nas-codec/pull/152)  
**Exact source commit inspected:** `e87ce8adf53550152b2f3858e69aecd599a373fd`  
**Target branch:** `integration/formal-codec-proof-consolidated-20261226`  
**Purpose:** record theorem declarations and explicit CI axiom-audit coverage. This is an inventory, not a claim that these theorems establish the whole Codec.

## 1. Executive result

At the exact source commit above, the consolidated PR changes 88 Lean source modules under `formal/lean` (including `CodecModel.lean`). A source scan found:

- **375 theorem declarations** across those 88 modules.
- The CI workflow's explicit `required` axiom-audit allowlist contains **357 theorem names**.
- **18 theorem declarations are not individually included** in that explicit `#print axioms` allowlist.
- All 88 modules are included in the workflow's `lake build` target list.
- The workflow checks `sorryAx` absence in both the main proof audit log and the separate `CodecModel` log.
- For the 357 listed theorems, the Python audit requires exactly one `PlacementProof.<name>` axiom output and permits only `propext`, `Classical.choice`, and `Quot.sound`.

The 18 omissions are a **coverage/consistency gap in the explicit axiom audit**, not evidence that those theorems are false. Many are helper lemmas and may be transitively covered when an audited theorem depends on them. Nevertheless, a complete theorem inventory should audit every declaration uniformly.

## 2. The 18 declarations absent from the explicit axiom allowlist

| Module | Theorem declarations not individually audited |
|---|---|
| `CiotContainerSemanticsProof.lean` | `PlacementProof.ciot_cp_div`, `PlacementProof.ciot_cp_mod`, `PlacementProof.ciot_cp_lt`, `PlacementProof.ciot_location_div`, `PlacementProof.ciot_location_lt` |
| `GoBitLoopProof.lean` | `PlacementProof.set_stream_bit_preserves_length`, `PlacementProof.get_stream_bit_after_set_same`, `PlacementProof.get_stream_bit_after_set_other`, `PlacementProof.write_bits_loop_preserves_before`, `PlacementProof.write_bits_loop_preserves_after` |
| `GoByteIndexProof.lean` | `PlacementProof.get_stream_bit_append_left`, `PlacementProof.get_stream_bit_append_singleton` |
| `GoByteLoopProof.lean` | `PlacementProof.getStreamBit_eq_getD`, `PlacementProof.getStreamBit_eq_getElem` |
| `PlacementProof.lean` | `PlacementProof.uint8_octet_list_round_trip` |
| `CodecModel.lean` | `CodecModel.refined_implies_model`, `CodecModel.budgetVec_refl`, `CodecModel.budgetVec_trans` |

The first 15 are in the legacy `PlacementProof` namespace. The final three are in the separate `CodecModel` namespace; the current workflow does not print their axiom dependencies. The workflow's global `sorryAx` grep still applies to the model log.

## 3. Exact theorem-name inventory by source module

All legacy proof modules below declare their theorem names in namespace `PlacementProof`. The three entries under `CodecModel.lean` use namespace `CodecModel`. A theorem's full signature, including all binders and premises, remains authoritative in the exact source file at the source commit above.

| Source module | Theorem declarations (fully qualified suffixes) |
|---|---|
| `BranchSelectionProof.lean` | `select_branch_nil`, `select_branch_true`, `select_branch_false`, `select_branch_unknown`, `select_branch_some_mem`, `select_branch_deterministic`, `select_branch_none_of_all_false` |
| `ByteFieldListLengthIffProof.lean` | `encodeFieldListBytes_length_zero_iff` |
| `ByteFieldListLengthProof.lean` | `encodeFieldListBytes_length` |
| `ByteFieldListProof.lean` | `fieldList_pow_eq_byte_pow`, `decode_encode_field_list_bytes`, `encode_decode_field_list_bytes` |
| `CheckedUInt64NoneIffProof.lean` | `checked_uint64_add_none_iff` |
| `CheckedUInt64SomeIffProof.lean` | `checked_uint64_add_some_iff` |
| `CiotContainerCharacterizationProof.lean` | `decodeCiot_some_iff`, `decodeCiot_none_iff` |
| `CiotContainerSemanticsProof.lean` | `ciot_cp_div`, `ciot_cp_mod`, `ciot_cp_lt`, `ciot_location_div`, `ciot_location_lt`, `decode_encode_ciot`, `encode_decode_ciot` |
| `CiotContainerValidityProof.lean` | `decodeCiot_some_legal`, `encodeCiot_octets_valid` |
| `CiotDescriptorInstantiationProof.lean` | `ciot_descriptor_snapshot_coordinates`, `ciot_cp_header_projection`, `ciot_sms_header_projection`, `ciot_location_header_projection`, `ciot_encoded_payload_projection` |
| `CiotDescriptorRulesProof.lean` | `ciot_layout_snapshots`, `ciot_condition_bindings_snapshot`, `ciot_length_derivation_snapshot` |
| `CiotFirstOctetProof.lean` | `ciot_cp_first_octet_range`, `ciot_invalid_data_type_range`, `ciot_first_octet_ranges` |
| `CiotInstanceSummaryProof.lean` | `ciot_model_correct`, `ciot_descriptor_snapshot_complete` |
| `CiotOccurrenceSnapshotProof.lean` | `ciot_occurrence_snapshot` |
| `CodecModel.lean` | `CodecModel.refined_implies_model`, `CodecModel.budgetVec_refl`, `CodecModel.budgetVec_trans` |
| `ConditionPresenceProof.lean` | `eval_condition_unknown`, `eval_condition_deterministic`, `eval_condition_neg_unknown`, `eval_condition_conj_false_unknown`, `eval_condition_conj_true_unknown`, `eval_condition_conj_unknown_true`, `eval_condition_conj_unknown_false`, `eval_condition_disj_true_unknown`, `eval_condition_disj_false_unknown`, `eval_condition_disj_unknown_true`, `eval_condition_disj_unknown_false`, `check_presence_unknown`, `check_presence_biconditional_iff`, `check_presence_necessary_only_absent`, `check_presence_necessary_only_present_iff`, `check_presence_sufficient_only_true_iff`, `check_presence_sufficient_only_false_optional` |
| `DispatchFoundIffProof.lean` | `dispatch_found_iff_unique_selector` |
| `DispatchOffsetProof.lean` | `group_selector_offset_empty`, `group_selector_offset_some`, `group_selector_offset_all_agree`, `group_selector_offset_conflict`, `dispatch_found_entry`, `dispatch_found_selector_offset` |
| `ErrorBoundaryProof.lean` | `checked_uint64_add_sound`, `checked_uint64_add_rejects`, `checked_uint64_add_zero_left`, `slice_within_some`, `slice_within_none`, `slice_within_bounds`, `slice_within_length`, `slice_within_zero`, `slice_within_take` |
| `ErrorPropagationProof.lean` | `ErrorOutcome.bind_ok`, `ErrorOutcome.bind_error`, `ErrorOutcome.bind_assoc`, `ErrorOutcome.map_ok`, `ErrorOutcome.map_error`, `ErrorOutcome.combine_ok_ok`, `ErrorOutcome.combine_error_left`, `ErrorOutcome.combine_ok_right`, `ErrorOutcome.traverse_nil`, `ErrorOutcome.traverse_cons_error`, `ErrorOutcome.traverse_error_origin`, `ErrorOutcome.traverse_ok_length` |
| `FieldListPackingProof.lean` | `packFieldList_lt_pow`, `unpack_pack_field_list`, `totalFieldWidth_unpackFieldList`, `pack_unpack_field_list` |
| `FuelTraversalCorrespondenceLengthProof.lean` | `stepCorrespondence_length_eq` |
| `FuelTraversalCorrespondenceProof.lean` | `traverse_bounded_some_correspondence` |
| `FuelTraversalFailureProof.lean` | `traverse_bounded_none_of_step_none` |
| `FuelTraversalNoneIffProof.lean` | `traverse_bounded_none_iff` |
| `FuelTraversalProof.lean` | `traverse_bounded_nil`, `traverse_bounded_zero_cons`, `traverse_bounded_some_length_le_fuel`, `traverse_bounded_some_length_eq`, `traverse_bounded_enough`, `traverse_bounded_insufficient` |
| `FuelTraversalSomeIffProof.lean` | `traverse_bounded_some_iff` |
| `FuelTraversalSuccessProof.lean` | `traverse_bounded_step_some_of_mem` |
| `GenericCoreSemanticsProof.lean` | `decodeCore_some_iff`, `decodeCoreStep_encodeCoreStep`, `decodeCoreStep_some_eq`, `decodeCore_encodeCore`, `encodeCore_decodeCore`, `encodeCoreStep_bytes1_eq_encodeBigEndianOctets`, `encodeCoreStep_bytes2_eq_encodeBigEndianOctets`, `encodeCoreStep_bytes1Min_eq_encodeBigEndianOctets`, `encodeCoreStep_bytes2Min_eq_encodeBigEndianOctets`, `readLengthAt_encodeBigEndianOctets_one`, `readLengthAt_encodeBigEndianOctets_two`, `decodeCoreStep_bytes1_readLengthAt`, `decodeCoreStep_bytes2_readLengthAt`, `decodeCoreStep_bytes1Min_readLengthAt`, `decodeCoreStep_bytes2Min_readLengthAt`, `decodeCoreSteps_append`, `decodeCoreStep_append_tail`, `decodeCoreSteps_append_wire_of_some`, `decodeCore_append`, `encodeCore_append` |
| `GenericVariantSemanticsProof.lean` | `decodeVariant_encodeVariant`, `encodeVariant_decodeVariant`, `findVariantBranch_some_of_mem_nodup`, `findVariantBranch_some_of_mem_wellFormed`, `decodeVariant_encodeVariant_of_wellFormed`, `decodeVariant_eq_some_iff`, `decodeVariant_eq_none_iff` |
| `GoBitLoopProof.lean` | `set_stream_bit_preserves_length`, `get_stream_bit_after_set_same`, `get_stream_bit_after_set_other`, `write_bits_loop_preserves_before`, `write_bits_loop_preserves_after`, `read_after_write_bits_loop`, `write_bits_loop_preserves_outside` |
| `GoByteIndexProof.lean` | `go_byte_coordinate_reconstruct`, `go_byte_coordinate_in_range`, `go_byte_coordinate_octet_in_range`, `get_stream_bit_append_left`, `get_stream_bit_append_singleton`, `get_stream_bit_map_range`, `go_byte_array_stream_bit`, `go_uint64_mask_extracts_source_bit` |
| `GoByteLoopProof.lean` | `getStreamBit_eq_getD`, `getStreamBit_eq_getElem`, `go_byte_array_bits_update_octet`, `go_write_bits_octets_length`, `go_write_bits_octets_stream`, `go_read_after_write_bits_octets_stream`, `go_write_bits_octets_preserves_outside`, `go_read_bit_at_octets_eq_stream`, `go_read_bits_octets_eq_readBitsLoop`, `go_read_after_write_bits_octets`, `go_read_bit_at_octets_outside_after_write` |
| `GoByteMaskProof.lean` | `go_byte_mask_sets_selected_bit`, `go_byte_mask_preserves_other_bits` |
| `GoByteUpdateProof.lean` | `go_update_octet_length`, `go_update_octet_selected`, `go_update_octet_other`, `go_update_octet_selected_bit`, `go_update_octet_other_bit` |
| `GoUInt8BridgeProof.lean` | `go_uint8_view_roundtrip`, `go_uint8_view_reverse`, `go_uint8_slice_length`, `go_uint8_slice_roundtrip` |
| `HeaderSelectorProof.lean` | `read_selector_at_some`, `read_selector_at_none`, `read_selector_at_byte_bound`, `dispatch_found_selector_matches_wire` |
| `InstanceResolutionExistenceProof.lean` | `resolve_instance_some_of_member` |
| `InstanceResolutionIffProof.lean` | `resolve_instance_some_iff_exists_member` |
| `InstanceResolutionNoneIffProof.lean` | `resolve_instance_none_iff_no_matching_member` |
| `InstanceResolutionSoundnessProof.lean` | `resolve_instance_member_and_type` |
| `InstanceScopeProof.lean` | `resolve_instance_empty`, `resolve_instance_nearest`, `resolve_instance_fallback`, `resolve_instance_shadows_outer`, `resolve_instance_member`, `resolve_instance_type_matches`, `resolve_instance_not_sibling` |
| `InstanceTreeFallbackProof.lean` | `tree_paths_resolution_tail_of_head_mismatch` |
| `InstanceTreeHeadMatchProof.lean` | `tree_paths_resolution_root_of_head_match` |
| `InstanceTreeProof.lean` | `tree_paths_root_mem`, `tree_paths_nil_not_mem`, `tree_paths_nonempty`, `tree_paths_head`, `tree_paths_child` |
| `InstanceTreeResolutionCasesProof.lean` | `tree_paths_resolution_cases` |
| `InstanceTreeResolutionProof.lean` | `tree_paths_resolution_head_and_member` |
| `InstanceTreeResolutionTypeProof.lean` | `tree_paths_resolution_matches` |
| `LengthBoundaryProof.lean` | `decode_octets_lt`, `decode_big_endian_octets_lt`, `read_length_at_value_lt`, `read_length_at_truncated`, `read_length_at_encoded`, `following_octets_end_sound`, `following_octets_end_rejects`, `inclusive_octets_end_sound`, `inclusive_octets_end_rejects_short`, `inclusive_octets_end_rejects_beyond`, `read_length_at_encoded_following_boundary`, `read_length_at_encoded_inclusive_boundary` |
| `LengthCountProof.lean` | `count_from_bits_zero_width`, `count_from_bits_nonzero`, `count_times_element_le`, `count_derived_le_total`, `count_remainder_lt`, `count_zero_when_total_lt_header` |
| `LengthExactProof.lean` | `count_exact_iff`, `count_remainder_eq_zero_iff` |
| `LengthMeasureProof.lean` | `read_length_at_go_success_width`, `read_length_at_go_value_lt`, `read_length_at_go_encoded`, `read_length_at_go_truncated`, `constant_exclusive_end_sound`, `constant_exclusive_end_rejects`, `constant_inclusive_end_sound`, `constant_inclusive_end_rejects_short`, `constant_inclusive_end_rejects_beyond`, `named_length_boundary_sound`, `named_length_boundary_rejects_mismatch`, `named_length_boundary_rejects_beyond`, `named_length_value_exclusive`, `named_length_value_inclusive`, `named_length_value_rejects_short` |
| `LengthReadNoneIffProof.lean` | `read_length_at_none_iff` |
| `LengthReadSomeIffProof.lean` | `read_length_at_some_iff` |
| `LengthWidthNoneIffProof.lean` | `select_length_width_none_iff` |
| `LengthWidthProof.lean` | `select_length_width_direction_error`, `select_length_width_no_candidates`, `select_length_width_unique`, `select_length_width_conflict`, `select_length_width_ok_all_candidates` |
| `LengthWidthSomeIffProof.lean` | `select_length_width_some_iff` |
| `MessageDispatchProof.lean` | `dispatch_unknown_epd`, `dispatch_unknown_message_type`, `dispatch_unique`, `dispatch_ambiguous`, `dispatch_found_implies_group_nonempty`, `dispatch_found_selector_nonempty`, `dispatch_ambiguous_blocks_lookup` |
| `MessageRejectionProof.lean` | `decode_simple_nil`, `decode_simple_header_only`, `decode_simple_truncated_payload`, `decode_simple_trailing_bytes`, `decode_simple_excess_length`, `decode_simple_exact_payload` |
| `MessageReverseRoundTripProof.lean` | `read_length_at_cursor`, `read_length_at_zero_one_value`, `encode_decode_simple` |
| `MessageRoundTripProof.lean` | `encode_big_endian_one`, `decode_encode_simple` |
| `OctetFieldListProof.lean` | `encode_octet_list_eq_self`, `decode_encode_octet_fields`, `encode_decode_octet_fields` |
| `OptionalFieldProof.lean` | `decode_encode_optional`, `encode_decode_optional` |
| `PlacementCompositionProof.lean` | `shift_fields_pairwiseDisjoint`, `covers_append_shift`, `pairwise_disjoint_append_shift`, `composed_layout_unique_owner` |
| `PlacementProof.lean` | `segment_has_unique_owner`, `decode_encode_field`, `segment_3_2_3_round_trip`, `segment_3_2_3_fits_octet`, `checked_field_encode_accepts_valid`, `checked_field_encode_rejects_invalid`, `checked_field_round_trip`, `encode_octets_byte_bounds`, `encode_octets_length`, `decode_encode_octets`, `encode_decode_octets`, `byte_array_multi_octet_round_trip`, `decode_encode_big_endian_octets`, `encode_decode_big_endian_octets`, `decode_encode_msb_field_octets`, `uint8_octet_list_round_trip`, `byte_array_msb_field_round_trip`, `descriptor_bit_offset_inside_octet`, `decode_encode_msb_field_at_offset`, `byte_array_msb_field_at_offset_round_trip`, `descriptor_coordinate_field_round_trip`, `byte_array_octet_round_trip`, `byte_array_rejects_empty`, `decode_encode_at_offset`, `decode_at_offset_ignores_lower_field`, `decode_at_offset_ignores_width_multiple`, `decode_at_offset_ignores_higher_field`, `decode_at_offset_ignores_higher_field_after_gap`, `packed_fields_fit_limit`, `decode_at_offset_ignores_bounded_lower_and_width_multiple`, `decode_at_offset_ignores_bounded_lower_and_higher_field`, `fields_above_are_boundary_multiple`, `decode_field_from_packed_sides`, `selected_field_value_unique_of_equal_wire`, `packed_layout_values_unique`, `segment_3_2_3_injective`, `segment_3_2_3_decode_bounds`, `segment_3_2_3_decode_encode` |
| `PlacementShiftAlgebraProof.lean` | `shiftFields_shiftFields`, `shiftFields_zero` |
| `PlacementShiftDisjointIffProof.lean` | `shift_fields_pairwiseDisjoint_iff` |
| `PlacementShiftMembershipProof.lean` | `shiftFields_mem_iff` |
| `PlacementShiftStructureProof.lean` | `shiftFields_append`, `shiftFields_length` |
| `PlacementShiftWithinIffProof.lean` | `shiftFields_fieldsWithin_iff` |
| `PlacementShiftWithinProof.lean` | `shiftFields_fieldsWithin` |
| `PlacementValidationProof.lean` | `check_contiguous_ordered`, `check_contiguous_length_ge`, `fields_ordered_member_start_ge`, `fields_ordered_disjoint`, `check_contiguous_covers`, `check_contiguous_accepts_sound`, `check_contiguous_unique_owner`, `check_contiguous_rejects_gap` |
| `ReadinessAggregationProof.lean` | `classify_rules_nil`, `classify_rules_not_ready_of_mem`, `classify_rules_not_ready_origin`, `classify_rules_unknown_of_no_not_ready` |
| `ReadinessClassificationProof.lean` | `classify_presence_unknown_of_check_none`, `classify_presence_ready_iff`, `classify_presence_not_ready_iff`, `classify_presence_unknown_iff`, `classify_presence_unknown_condition`, `classify_presence_biconditional_ready_iff` |
| `ReadinessNotReadyProof.lean` | `classify_presence_necessary_only_present_not_ready_iff`, `classify_presence_sufficient_only_true_not_ready_iff`, `classify_presence_biconditional_not_ready_iff` |
| `ReadinessOutcomeIffProof.lean` | `classify_rules_not_ready_iff`, `classify_rules_unknown_iff` |
| `ReadinessReadyIffProof.lean` | `classify_rules_ready_iff` |
| `ReadinessReadyNoUnknownProof.lean` | `classify_rules_ready_iff_no_not_ready_no_unknown` |
| `ReadinessRelationProof.lean` | `classify_presence_necessary_only_absent`, `classify_presence_necessary_only_present_ready_iff`, `classify_presence_sufficient_only_true_ready_iff`, `classify_presence_sufficient_only_false_optional` |
| `RegistryBuildDispatchProof.lean` | `build_registry_dispatch_wire_consistent` |
| `RegistryCheckerProof.lean` | `has_group_offset_iff`, `check_registry_sound`, `check_registry_complete`, `check_registry_iff_well_formed`, `check_registry_empty` |
| `RegistryConstructionProof.lean` | `build_registry_sound`, `build_registry_complete`, `build_registry_some_iff`, `build_registry_none_iff` |
| `RegistryDispatchProof.lean` | `registry_dispatch_wire_consistent` |
| `RegistryValidationProof.lean` | `registry_well_formed_empty`, `registry_well_formed_selector_at_most_one`, `registry_well_formed_not_ambiguous`, `registry_well_formed_group_offset_exists`, `registry_well_formed_selector_unique`, `registry_well_formed_dispatch_offset` |
| `ScopeResolutionProof.lean` | `lookup_scope_missing`, `lookup_scope_unique`, `lookup_scope_ambiguous`, `resolve_nearest_empty`, `resolve_nearest_first_found`, `resolve_nearest_first_ambiguous`, `resolve_nearest_first_missing`, `resolve_nearest_shadows_outer`, `resolve_nearest_outer_fallback`, `resolve_nearest_ambiguous_blocks_outer`, `resolve_nearest_missing_of_all_missing` |
| `SharedBufferProof.lean` | `byte_array_composed_segment_round_trip`, `encode_placed_fields_split`, `byte_array_composed_field_round_trip`, `descriptor_lsb_offset_fits` |
| `SliceWithinIffProof.lean` | `slice_within_some_iff`, `slice_within_none_iff` |
| `TwoFieldRoundTripProof.lean` | `decode_encode_two_field`, `encode_decode_two_field`, `encode_two_field_length` |

## 4. What the theorem inventory does and does not say

1. **A theorem name is not a semantic scope statement.** For example, a theorem named `decode_encode_ciot` proves the exact relation in its signature over the declared Lean functions and assumptions. It does not prove the production Go implementation or every NAS message.
2. **The generic core is a deliberately small language.** `GenericCoreSemanticsProof.lean` defines `CoreStep` as fixed-width, one-octet-length and two-octet-length byte fields (plus minimum-length variants). Its `Wire` and field values are `List Nat`; it does not intrinsically enforce every element to be an octet in `0..255`.
3. **The CIoT instance is model-level.** The CIoT functions and descriptor/layout snapshots are explicitly hand-constructed Lean values. Snapshot equalities prove those values' internal properties; no theorem in this inventory establishes that the actual DescriptorSet bytes were parsed by the production loader into those snapshots.
4. **The Go bit-loop modules are algorithm models.** They establish properties over `List Bool`, `List (BitVec 8)`, `UInt8` views and Lean `ByteArray`; they do not yet establish a full Go source refinement including `int`, slice bounds, caller preconditions, error returns and memory behavior.
5. **The round-trip theorems have local domains.** The fixed-width, optional-field, field-list, generic-core, variant and CIoT results are not interchangeable. Their input predicates, byte representations, canonicality and consumption rules differ.
6. **The current `CodecModel.lean` is not a semantic model.** Its support/specification/refinement predicates are placeholders, cost functions are zero, and model Encode/Decode always reject. Its three helper theorems are not individually axiom-audited by the current workflow.

## 5. Required next inventory pass — signatures and assumptions

This file completes the exact module/theorem-name inventory and compares every declaration name with the explicit CI allowlist. It does **not** yet normalize every theorem's complete type into a structured assumption record.

The next pass must add one row per fully qualified theorem with:

- exact declaration type (all explicit and implicit binders);
- every premise/hypothesis, including well-formedness, width, bounds, membership, distinctness and legality conditions;
- conclusion and observable result;
- referenced model definitions and imported modules;
- direct and transitive axiom dependencies;
- whether the theorem is explicitly in the CI axiom allowlist;
- exact source commit and module blob SHA;
- primary F01–F08 and T0–T8 mapping;
- whether it is reusable as a generic engine theorem, only a protocol-instance lemma, a runtime-algorithm model, or a descriptor snapshot check.

Do not infer missing assumptions from theorem names or README prose. Extract them from the Lean declaration types. The exact source commit must be refreshed before this pass if PR #152 has moved.

## 6. Evidence and source links

- [Consolidation PR #152](https://github.com/odango-chan/nas-codec/pull/152)
- [Exact inspected commit](https://github.com/odango-chan/nas-codec/commit/e87ce8adf53550152b2f3858e69aecd599a373fd)
- [Formal Placement workflow](https://github.com/odango-chan/nas-codec/blob/e87ce8adf53550152b2f3858e69aecd599a373fd/.github/workflows/formal-placement.yml)
- [Lean source directory at inspected commit](https://github.com/odango-chan/nas-codec/tree/e87ce8adf53550152b2f3858e69aecd599a373fd/formal/lean)

**Disposition:** module/theorem-name inventory complete for the inspected commit; theorem-signature/assumption normalization remains OPEN. No proof is promoted to whole-Codec or Rust-refinement status by this inventory.

## 7. Full declaration types extracted from the exact Lean source

### 7.1 Modules formal/lean/BranchSelectionProof.lean through formal/lean/CiotOccurrenceSnapshotProof.lean

### formal/lean/BranchSelectionProof.lean

- Blob: `33ced38019755863c376991a7ec156cf4e5371c9`
- Namespace: `PlacementProof`
- Imports: import RegistryValidationProof
- Theorem declarations: 7

**PlacementProof.select_branch_nil** — in explicit axiom allowlist

```lean
theorem select_branch_nil :
    selectBranch [] = none
```

**PlacementProof.select_branch_true** — in explicit axiom allowlist

```lean
theorem select_branch_true
    (branch : Branch) (rest : List Branch)
    (h : evalCondition branch.guard = some true) :
    selectBranch (branch :: rest) = some branch.tag
```

**PlacementProof.select_branch_false** — in explicit axiom allowlist

```lean
theorem select_branch_false
    (branch : Branch) (rest : List Branch)
    (h : evalCondition branch.guard = some false) :
    selectBranch (branch :: rest) = selectBranch rest
```

**PlacementProof.select_branch_unknown** — in explicit axiom allowlist

```lean
theorem select_branch_unknown
    (branch : Branch) (rest : List Branch)
    (h : evalCondition branch.guard = none) :
    selectBranch (branch :: rest) = none
```

**PlacementProof.select_branch_some_mem** — in explicit axiom allowlist

```lean
theorem select_branch_some_mem
    (branches : List Branch) (tag : Nat)
    (h : selectBranch branches = some tag) :
    ∃ branch, branch ∈ branches ∧ branch.tag = tag ∧
      evalCondition branch.guard = some true
```

**PlacementProof.select_branch_deterministic** — in explicit axiom allowlist

```lean
theorem select_branch_deterministic
    (branches : List Branch) (left right : Nat)
    (hleft : selectBranch branches = some left)
    (hright : selectBranch branches = some right) :
    left = right
```

**PlacementProof.select_branch_none_of_all_false** — in explicit axiom allowlist

```lean
theorem select_branch_none_of_all_false
    (branches : List Branch)
    (h : ∀ branch, branch ∈ branches →
      evalCondition branch.guard = some false) :
    selectBranch branches = none
```

### formal/lean/ByteFieldListLengthIffProof.lean

- Blob: `b5668eb32559f632c5f688cf4269316c5a50c48f`
- Namespace: `PlacementProof`
- Imports: import ByteFieldListLengthProof
- Theorem declarations: 1

**PlacementProof.encodeFieldListBytes_length_zero_iff** — in explicit axiom allowlist

```lean
theorem encodeFieldListBytes_length_zero_iff
    (fields : List (Nat × Nat))
    (hdiv : 8 * (totalFieldWidth fields / 8) = totalFieldWidth fields) :
    (encodeFieldListBytes fields).length = 0 ↔
      totalFieldWidth fields = 0
```

### formal/lean/ByteFieldListLengthProof.lean

- Blob: `8bcff40deb917f70dc2606ff19b9c597e926105d`
- Namespace: `PlacementProof`
- Imports: import ByteFieldListProof
- Theorem declarations: 1

**PlacementProof.encodeFieldListBytes_length** — in explicit axiom allowlist

```lean
theorem encodeFieldListBytes_length (fields : List (Nat × Nat)) :
    (encodeFieldListBytes fields).length = totalFieldWidth fields / 8
```

### formal/lean/ByteFieldListProof.lean

- Blob: `07e9079b58107e4ae728928d9d155d99e5d13d55`
- Namespace: `PlacementProof`
- Imports: import FieldListPackingProof
- Theorem declarations: 3

**PlacementProof.fieldList_pow_eq_byte_pow** — in explicit axiom allowlist

```lean
theorem fieldList_pow_eq_byte_pow
    (fields : List (Nat × Nat))
    (hdiv : 8 * (totalFieldWidth fields / 8) = totalFieldWidth fields) :
    2 ^ totalFieldWidth fields = 256 ^ (totalFieldWidth fields / 8)
```

**PlacementProof.decode_encode_field_list_bytes** — in explicit axiom allowlist

```lean
theorem decode_encode_field_list_bytes
    (fields : List (Nat × Nat))
    (hfit : ∀ pair ∈ fields, pair.1 < 2 ^ pair.2)
    (hdiv : 8 * (totalFieldWidth fields / 8) = totalFieldWidth fields) :
    decodeFieldListBytes fields (encodeFieldListBytes fields) = fields
```

**PlacementProof.encode_decode_field_list_bytes** — in explicit axiom allowlist

```lean
theorem encode_decode_field_list_bytes
    (fields : List (Nat × Nat)) (octets : List Nat)
    (hvalid : ∀ octet, octet ∈ octets → octet < 256)
    (hdiv : 8 * (totalFieldWidth fields / 8) = totalFieldWidth fields)
    (hlen : octets.length = totalFieldWidth fields / 8) :
    encodeFieldListBytes (decodeFieldListBytes fields octets) = octets
```

### formal/lean/CheckedUInt64NoneIffProof.lean

- Blob: `4c6258ce6bca11ddfd41fb08a01f12b5abed679c`
- Namespace: `PlacementProof`
- Imports: import ErrorBoundaryProof
- Theorem declarations: 1

**PlacementProof.checked_uint64_add_none_iff** — in explicit axiom allowlist

```lean
theorem checked_uint64_add_none_iff (left right : UInt64) :
    checkedUInt64Add left right = none ↔
      2 ^ 64 ≤ left.toNat + right.toNat
```

### formal/lean/CheckedUInt64SomeIffProof.lean

- Blob: `e8e3d3b6b011b9a807c5886a042990d798390987`
- Namespace: `PlacementProof`
- Imports: import CheckedUInt64NoneIffProof
- Theorem declarations: 1

**PlacementProof.checked_uint64_add_some_iff** — in explicit axiom allowlist

```lean
theorem checked_uint64_add_some_iff
    (left right result : UInt64) :
    checkedUInt64Add left right = some result ↔
      left.toNat + right.toNat < 2 ^ 64 ∧
        result.toNat = left.toNat + right.toNat
```

### formal/lean/CiotContainerCharacterizationProof.lean

- Blob: `9d0160dc9fbed94bfe789ecb1dc55aea6787dc03`
- Namespace: `PlacementProof`
- Imports: import CiotContainerValidityProof
- Theorem declarations: 2

**PlacementProof.decodeCiot_some_iff** — in explicit axiom allowlist

```lean
theorem decodeCiot_some_iff
    (w : List Nat) (m : CiotMessage) :
    decodeCiot w = some m ↔
      LegalCiot m ∧ encodeCiot m = w
```

**PlacementProof.decodeCiot_none_iff** — in explicit axiom allowlist

```lean
theorem decodeCiot_none_iff (w : List Nat) :
    decodeCiot w = none ↔
      ∀ m, LegalCiot m → encodeCiot m ≠ w
```

### formal/lean/CiotContainerSemanticsProof.lean

- Blob: `9973889b9adebdff4d112149d0bc1220adf03e8b`
- Namespace: `PlacementProof`
- Imports: import PlacementShiftWithinIffProof
- Theorem declarations: 7

**PlacementProof.ciot_cp_div** — not individually in explicit axiom allowlist

```lean
theorem ciot_cp_div (ddx pduSessionIdentity : Nat)
    (hpsi : pduSessionIdentity < 8) :
    (ddx * 8 + pduSessionIdentity) / 8 = ddx
```

**PlacementProof.ciot_cp_mod** — not individually in explicit axiom allowlist

```lean
theorem ciot_cp_mod (ddx pduSessionIdentity : Nat)
    (hpsi : pduSessionIdentity < 8) :
    (ddx * 8 + pduSessionIdentity) % 8 = pduSessionIdentity
```

**PlacementProof.ciot_cp_lt** — not individually in explicit axiom allowlist

```lean
theorem ciot_cp_lt (ddx pduSessionIdentity : Nat)
    (hddx : ddx < 3) (hpsi : pduSessionIdentity < 8) :
    ddx * 8 + pduSessionIdentity < 32
```

**PlacementProof.ciot_location_div** — not individually in explicit axiom allowlist

```lean
theorem ciot_location_div (ddx : Nat) :
    (64 + ddx * 8 - 64) / 8 = ddx
```

**PlacementProof.ciot_location_lt** — not individually in explicit axiom allowlist

```lean
theorem ciot_location_lt (ddx : Nat) (hddx : ddx < 3) :
    64 ≤ 64 + ddx * 8 ∧ 64 + ddx * 8 < 88 ∧
      (64 + ddx * 8) % 8 = 0
```

**PlacementProof.decode_encode_ciot** — in explicit axiom allowlist

```lean
theorem decode_encode_ciot (m : CiotMessage) (hlegal : LegalCiot m) :
    decodeCiot (encodeCiot m) = some m
```

**PlacementProof.encode_decode_ciot** — in explicit axiom allowlist

```lean
theorem encode_decode_ciot (w : List Nat) (m : CiotMessage)
    (h : decodeCiot w = some m) : encodeCiot m = w
```

### formal/lean/CiotContainerValidityProof.lean

- Blob: `1c0f4a64e6bb67b5b046e53cb2f0d8e63779ccea`
- Namespace: `PlacementProof`
- Imports: import CiotContainerSemanticsProof
- Theorem declarations: 2

**PlacementProof.decodeCiot_some_legal** — in explicit axiom allowlist

```lean
theorem decodeCiot_some_legal
    (w : List Nat) (m : CiotMessage)
    (h : decodeCiot w = some m) : LegalCiot m
```

**PlacementProof.encodeCiot_octets_valid** — in explicit axiom allowlist

```lean
theorem encodeCiot_octets_valid
    (m : CiotMessage) (h : LegalCiotBytes m) :
    ∀ x, x ∈ encodeCiot m → x < 256
```

### formal/lean/CiotDescriptorInstantiationProof.lean

- Blob: `84e27bcfa074934298c2b2851f38132d2f44577b`
- Namespace: `PlacementProof`
- Imports: import CiotContainerSemanticsProof
- Theorem declarations: 5

**PlacementProof.ciot_descriptor_snapshot_coordinates** — in explicit axiom allowlist

```lean
theorem ciot_descriptor_snapshot_coordinates :
    ciotDescriptorSnapshot.dataType = { bitOctet
```

**PlacementProof.ciot_cp_header_projection** — in explicit axiom allowlist

```lean
theorem ciot_cp_header_projection
    (ddx psi : Nat) (hddx : ddx < 3) (hpsi : psi < 8) :
    ciotDataType (ddx * 8 + psi) = 0 ∧
    ciotDdx (ddx * 8 + psi) = ddx ∧
    ciotPduSessionIdentity (ddx * 8 + psi) = psi
```

**PlacementProof.ciot_sms_header_projection** — in explicit axiom allowlist

```lean
theorem ciot_sms_header_projection :
    ciotDataType 32 = 1 ∧ ciotSmsSpareBits 32 = 0
```

**PlacementProof.ciot_location_header_projection** — in explicit axiom allowlist

```lean
theorem ciot_location_header_projection
    (ddx : Nat) (hddx : ddx < 3) :
    ciotDataType (64 + ddx * 8) = 2 ∧
    ciotDdx (64 + ddx * 8) = ddx ∧
    ciotLocationSpareBits (64 + ddx * 8) = 0
```

**PlacementProof.ciot_encoded_payload_projection** — in explicit axiom allowlist

```lean
theorem ciot_encoded_payload_projection
    (ddx psi : Nat) (payload additionalInfo : List Nat) :
    List.drop 1 (encodeCiot (CiotMessage.controlPlane ddx psi payload)) = payload ∧
    List.drop 1 (encodeCiot (CiotMessage.sms payload)) = payload ∧
    List.drop 2 (encodeCiot
      (CiotMessage.locationServices ddx additionalInfo payload)) = additionalInfo ++ payload ∧
    List.head? (List.drop 1 (encodeCiot
      (CiotMessage.locationServices ddx additionalInfo payload))) = some additionalInfo.length
```

### formal/lean/CiotDescriptorRulesProof.lean

- Blob: `c625389b4252545c114e920b0a84909929acd5d9`
- Namespace: `PlacementProof`
- Imports: import CiotDescriptorInstantiationProof
- Theorem declarations: 3

**PlacementProof.ciot_layout_snapshots** — in explicit axiom allowlist

```lean
theorem ciot_layout_snapshots :
    ciotContainerLayout.length = 3 ∧
    ciotControlPlaneLayout.length = 4 ∧
    ciotSmsLayout.length = 3 ∧
    ciotLocationLayout.length = 6 ∧
    ciotContainerLayout.any (fun s =>
      s.kind = .oneofVariant ∧ s.sharesDiscriminatorOctet = true) = true ∧
    ciotLocationLayout.any (fun s =>
      s.kind = .lengthField ∧ s.lengthWidth = 1 ∧
      s.lengthDerivationRule = "R-5GMM-CIOT-ADDITIONAL-INFORMATION-LENGTH") = true ∧
    ciotLocationLayout.any (fun s =>
      s.field = "additional_information" ∧
      s.lengthFromField = "length_of_additional_information") = true
```

**PlacementProof.ciot_condition_bindings_snapshot** — in explicit axiom allowlist

```lean
theorem ciot_condition_bindings_snapshot :
    ciotConditionBindings.length = 3 ∧
    ciotConditionBindings.all (fun b =>
      b.discriminatorField = "data_type" ∧
      b.presenceRelation = 3 ∧ b.scope = 3) = true ∧
    ciotConditionBindings.any (fun b =>
      b.field = "control_plane_user_data" ∧
      b.enumValue = "CIOT_DATA_CONTAINER_DATA_TYPE_CONTROL_PLANE_USER_DATA") = true ∧
    ciotConditionBindings.any (fun b =>
      b.field = "sms_data" ∧
      b.enumValue = "CIOT_DATA_CONTAINER_DATA_TYPE_SMS") = true ∧
    ciotConditionBindings.any (fun b =>
      b.field = "location_services_message" ∧
      b.enumValue = "CIOT_DATA_CONTAINER_DATA_TYPE_LOCATION_SERVICES_MESSAGE_CONTAINER") = true
```

**PlacementProof.ciot_length_derivation_snapshot** — in explicit axiom allowlist

```lean
theorem ciot_length_derivation_snapshot :
    ciotAdditionalInfoLength =
      { lengthField
```

### formal/lean/CiotFirstOctetProof.lean

- Blob: `62271d3e9beebabaea4ecdd4b99427fb27208683`
- Namespace: `PlacementProof`
- Imports: import CiotDescriptorInstantiationProof
- Theorem declarations: 3

**PlacementProof.ciot_cp_first_octet_range** — in explicit axiom allowlist

```lean
theorem ciot_cp_first_octet_range (first : Nat) (h : first < 24) :
    ciotDataType first = 0 ∧ ciotDdx first < 3
```

**PlacementProof.ciot_invalid_data_type_range** — in explicit axiom allowlist

```lean
theorem ciot_invalid_data_type_range (first : Nat) (h : 96 ≤ first) :
    3 ≤ ciotDataType first
```

**PlacementProof.ciot_first_octet_ranges** — in explicit axiom allowlist

```lean
theorem ciot_first_octet_ranges :
    (∀ first, first < 24 → ciotDataType first = 0 ∧ ciotDdx first < 3) ∧
    (ciotDataType 32 = 1 ∧ ciotSmsSpareBits 32 = 0) ∧
    (∀ first, 96 ≤ first → 3 ≤ ciotDataType first)
```

### formal/lean/CiotInstanceSummaryProof.lean

- Blob: `42bd092a2547508544ee2acfeacda12b9173c233`
- Namespace: `PlacementProof`
- Imports: import CiotContainerCharacterizationProof, import CiotContainerValidityProof, import CiotDescriptorRulesProof, import CiotFirstOctetProof, import CiotOccurrenceSnapshotProof
- Theorem declarations: 2

**PlacementProof.ciot_model_correct** — in explicit axiom allowlist

```lean
theorem ciot_model_correct :
    (∀ m, LegalCiot m → decodeCiot (encodeCiot m) = some m) ∧
    (∀ w m, decodeCiot w = some m → encodeCiot m = w) ∧
    (∀ w m, decodeCiot w = some m → LegalCiot m) ∧
    (∀ w, decodeCiot w = none ↔ ∀ m, LegalCiot m → encodeCiot m ≠ w) ∧
    (∀ w m, decodeCiot w = some m ↔ LegalCiot m ∧ encodeCiot m = w) ∧
    (∀ m, LegalCiotBytes m → ∀ x, x ∈ encodeCiot m → x < 256)
```

**PlacementProof.ciot_descriptor_snapshot_complete** — in explicit axiom allowlist

```lean
theorem ciot_descriptor_snapshot_complete :
    (ciotDescriptorSnapshot =
      { dataType
```

### formal/lean/CiotOccurrenceSnapshotProof.lean

- Blob: `f6a8104611373b3c3a7137c236bbc7013883ab58`
- Namespace: `PlacementProof`
- Imports: import CiotDescriptorRulesProof
- Theorem declarations: 1

**PlacementProof.ciot_occurrence_snapshot** — in explicit axiom allowlist

```lean
theorem ciot_occurrence_snapshot :
    ciotOccurrenceSnapshot =
      { message
```

### 7.2 Modules formal/lean/CodecModel.lean through formal/lean/FuelTraversalSuccessProof.lean

### formal/lean/CodecModel.lean

- Blob: `e330f2c2e394fb9273a534ec5a4f392eb8d0beac`
- Namespace: `CodecModel`
- Imports: import Lean
- Theorem declarations: 3

**CodecModel.refined_implies_model** — not individually in explicit axiom allowlist

```lean
theorem refined_implies_model
    (profile : Profile) (h : D0_refined profile) : D0_model profile
```

**CodecModel.budgetVec_refl** — not individually in explicit axiom allowlist

```lean
theorem budgetVec_refl (budget : BudgetVec) : budget ≤ budget
```

**CodecModel.budgetVec_trans** — not individually in explicit axiom allowlist

```lean
theorem budgetVec_trans
    (a b c : BudgetVec) (hab : a ≤ b) (hbc : b ≤ c) : a ≤ c
```

### formal/lean/ConditionPresenceProof.lean

- Blob: `8e1527e7ed24d0302e3aee7b30afbf26329b081f`
- Namespace: `PlacementProof`
- Imports: import LengthWidthProof
- Theorem declarations: 17

**PlacementProof.eval_condition_unknown** — in explicit axiom allowlist

```lean
theorem eval_condition_unknown :
    evalCondition ConditionExpr.unknown = none
```

**PlacementProof.eval_condition_deterministic** — in explicit axiom allowlist

```lean
theorem eval_condition_deterministic
    (expr : ConditionExpr) (left right : Bool)
    (hleft : evalCondition expr = some left)
    (hright : evalCondition expr = some right) :
    left = right
```

**PlacementProof.eval_condition_neg_unknown** — in explicit axiom allowlist

```lean
theorem eval_condition_neg_unknown :
    evalCondition (ConditionExpr.neg ConditionExpr.unknown) = none
```

**PlacementProof.eval_condition_conj_false_unknown** — in explicit axiom allowlist

```lean
theorem eval_condition_conj_false_unknown :
    evalCondition
        (ConditionExpr.conj (ConditionExpr.constant false) ConditionExpr.unknown) =
      some false
```

**PlacementProof.eval_condition_conj_true_unknown** — in explicit axiom allowlist

```lean
theorem eval_condition_conj_true_unknown :
    evalCondition
        (ConditionExpr.conj (ConditionExpr.constant true) ConditionExpr.unknown) =
      none
```

**PlacementProof.eval_condition_conj_unknown_true** — in explicit axiom allowlist

```lean
theorem eval_condition_conj_unknown_true :
    evalCondition
        (ConditionExpr.conj ConditionExpr.unknown (ConditionExpr.constant true)) =
      none
```

**PlacementProof.eval_condition_conj_unknown_false** — in explicit axiom allowlist

```lean
theorem eval_condition_conj_unknown_false :
    evalCondition
        (ConditionExpr.conj ConditionExpr.unknown (ConditionExpr.constant false)) =
      some false
```

**PlacementProof.eval_condition_disj_true_unknown** — in explicit axiom allowlist

```lean
theorem eval_condition_disj_true_unknown :
    evalCondition
        (ConditionExpr.disj (ConditionExpr.constant true) ConditionExpr.unknown) =
      some true
```

**PlacementProof.eval_condition_disj_false_unknown** — in explicit axiom allowlist

```lean
theorem eval_condition_disj_false_unknown :
    evalCondition
        (ConditionExpr.disj (ConditionExpr.constant false) ConditionExpr.unknown) =
      none
```

**PlacementProof.eval_condition_disj_unknown_true** — in explicit axiom allowlist

```lean
theorem eval_condition_disj_unknown_true :
    evalCondition
        (ConditionExpr.disj ConditionExpr.unknown (ConditionExpr.constant true)) =
      some true
```

**PlacementProof.eval_condition_disj_unknown_false** — in explicit axiom allowlist

```lean
theorem eval_condition_disj_unknown_false :
    evalCondition
        (ConditionExpr.disj ConditionExpr.unknown (ConditionExpr.constant false)) =
      none
```

**PlacementProof.check_presence_unknown** — in explicit axiom allowlist

```lean
theorem check_presence_unknown
    (relation : PresenceRelation) (present : Bool) :
    checkPresence relation none present = none
```

**PlacementProof.check_presence_biconditional_iff** — in explicit axiom allowlist

```lean
theorem check_presence_biconditional_iff
    (expr present : Bool) :
    checkPresence PresenceRelation.biconditional (some expr) present = some true ↔
      present = expr
```

**PlacementProof.check_presence_necessary_only_absent** — in explicit axiom allowlist

```lean
theorem check_presence_necessary_only_absent
    (expr : Bool) :
    checkPresence PresenceRelation.necessaryOnly (some expr) false = some true
```

**PlacementProof.check_presence_necessary_only_present_iff** — in explicit axiom allowlist

```lean
theorem check_presence_necessary_only_present_iff
    (expr : Bool) :
    checkPresence PresenceRelation.necessaryOnly (some expr) true = some true ↔
      expr = true
```

**PlacementProof.check_presence_sufficient_only_true_iff** — in explicit axiom allowlist

```lean
theorem check_presence_sufficient_only_true_iff
    (present : Bool) :
    checkPresence PresenceRelation.sufficientOnly (some true) present = some true ↔
      present = true
```

**PlacementProof.check_presence_sufficient_only_false_optional** — in explicit axiom allowlist

```lean
theorem check_presence_sufficient_only_false_optional
    (present : Bool) :
    checkPresence PresenceRelation.sufficientOnly (some false) present = some true
```

### formal/lean/DispatchFoundIffProof.lean

- Blob: `8657fcbd6b59193ac80a3963c214d27616baad00`
- Namespace: `PlacementProof`
- Imports: import MessageDispatchProof
- Theorem declarations: 1

**PlacementProof.dispatch_found_iff_unique_selector** — in explicit axiom allowlist

```lean
theorem dispatch_found_iff_unique_selector
    (epd selector message : Nat) (entries : List DispatchEntry) :
    dispatchMessage epd selector entries = DispatchResult.found message ↔
      ∃ entry, entriesForSelector epd selector entries = [entry] ∧
        entry.message = message
```

### formal/lean/DispatchOffsetProof.lean

- Blob: `e1cf48d1b0cba97948a468f57c6286b908b77222`
- Namespace: `PlacementProof`
- Imports: import MessageDispatchProof
- Theorem declarations: 6

**PlacementProof.group_selector_offset_empty** — in explicit axiom allowlist

```lean
theorem group_selector_offset_empty
    (epd : Nat) (entries : List DispatchEntry)
    (h : entriesForEpd epd entries = []) :
    groupSelectorOffset epd entries = none
```

**PlacementProof.group_selector_offset_some** — in explicit axiom allowlist

```lean
theorem group_selector_offset_some
    (epd : Nat) (entries : List DispatchEntry) (entry : DispatchEntry)
    (rest : List DispatchEntry)
    (hgroup : entriesForEpd epd entries = entry :: rest)
    (hall : rest.all (fun other => other.selectorOffset = entry.selectorOffset) = true) :
    groupSelectorOffset epd entries = some entry.selectorOffset
```

**PlacementProof.group_selector_offset_all_agree** — in explicit axiom allowlist

```lean
theorem group_selector_offset_all_agree
    (epd offset : Nat) (entries : List DispatchEntry) (entry : DispatchEntry)
    (h : groupSelectorOffset epd entries = some offset)
    (hmem : entry ∈ entriesForEpd epd entries) :
    entry.selectorOffset = offset
```

**PlacementProof.group_selector_offset_conflict** — in explicit axiom allowlist

```lean
theorem group_selector_offset_conflict
    (epd : Nat) (entries : List DispatchEntry) (left right : DispatchEntry)
    (hleft : left ∈ entriesForEpd epd entries)
    (hright : right ∈ entriesForEpd epd entries)
    (hne : left.selectorOffset ≠ right.selectorOffset) :
    groupSelectorOffset epd entries = none
```

**PlacementProof.dispatch_found_entry** — in explicit axiom allowlist

```lean
theorem dispatch_found_entry
    (epd selector message : Nat) (entries : List DispatchEntry)
    (h : dispatchMessage epd selector entries = DispatchResult.found message) :
    ∃ entry, entriesForSelector epd selector entries = [entry] ∧
      entry.message = message
```

**PlacementProof.dispatch_found_selector_offset** — in explicit axiom allowlist

```lean
theorem dispatch_found_selector_offset
    (epd selector offset message : Nat) (entries : List DispatchEntry)
    (hoff : groupSelectorOffset epd entries = some offset)
    (h : dispatchMessage epd selector entries = DispatchResult.found message) :
    ∃ (entry : DispatchEntry), entry.selectorOffset = offset ∧ entry.message = message
```

### formal/lean/ErrorBoundaryProof.lean

- Blob: `b1a9c4554aeb6af89b70dd2ad00bab13b020b104`
- Namespace: `PlacementProof`
- Imports: import MessageReverseRoundTripProof
- Theorem declarations: 9

**PlacementProof.checked_uint64_add_sound** — in explicit axiom allowlist

```lean
theorem checked_uint64_add_sound
    (left right result : UInt64)
    (h : checkedUInt64Add left right = some result) :
    result.toNat = left.toNat + right.toNat ∧
      left.toNat + right.toNat < 2 ^ 64
```

**PlacementProof.checked_uint64_add_rejects** — in explicit axiom allowlist

```lean
theorem checked_uint64_add_rejects
    (left right : UInt64)
    (hoverflow : 2 ^ 64 ≤ left.toNat + right.toNat) :
    checkedUInt64Add left right = none
```

**PlacementProof.checked_uint64_add_zero_left** — in explicit axiom allowlist

```lean
theorem checked_uint64_add_zero_left (value : UInt64) :
    checkedUInt64Add 0 value = some value
```

**PlacementProof.slice_within_some** — in explicit axiom allowlist

```lean
theorem slice_within_some
    (data : List Nat) (offset length : Nat)
    (hfit : offset + length ≤ data.length) :
    sliceWithin data offset length = some ((data.drop offset).take length)
```

**PlacementProof.slice_within_none** — in explicit axiom allowlist

```lean
theorem slice_within_none
    (data : List Nat) (offset length : Nat)
    (hout : data.length < offset + length) :
    sliceWithin data offset length = none
```

**PlacementProof.slice_within_bounds** — in explicit axiom allowlist

```lean
theorem slice_within_bounds
    (data : List Nat) (offset length : Nat) (result : List Nat)
    (h : sliceWithin data offset length = some result) :
    offset + length ≤ data.length
```

**PlacementProof.slice_within_length** — in explicit axiom allowlist

```lean
theorem slice_within_length
    (data : List Nat) (offset length : Nat) (result : List Nat)
    (h : sliceWithin data offset length = some result) :
    result.length = length
```

**PlacementProof.slice_within_zero** — in explicit axiom allowlist

```lean
theorem slice_within_zero
    (data : List Nat) (offset : Nat)
    (hfit : offset ≤ data.length) :
    sliceWithin data offset 0 = some []
```

**PlacementProof.slice_within_take** — in explicit axiom allowlist

```lean
theorem slice_within_take
    (data : List Nat) (offset length : Nat)
    (hfit : offset + length ≤ data.length) :
    sliceWithin data offset length = some ((data.drop offset).take length)
```

### formal/lean/ErrorPropagationProof.lean

- Blob: `7979352bac890de6015009460cfbc09d31548aa6`
- Namespace: `PlacementProof`
- Imports: import InstanceScopeProof
- Theorem declarations: 12

**PlacementProof.bind_ok** — in explicit axiom allowlist

```lean
theorem bind_ok {α β : Type} (value : α) (next : α → ErrorOutcome β) :
    bind (ok value) next = next value
```

**PlacementProof.bind_error** — in explicit axiom allowlist

```lean
theorem bind_error {α β : Type} (code : Nat) (next : α → ErrorOutcome β) :
    bind (error code) next = error code
```

**PlacementProof.bind_assoc** — in explicit axiom allowlist

```lean
theorem bind_assoc {α β γ : Type} (outcome : ErrorOutcome α)
    (first : α → ErrorOutcome β) (second : β → ErrorOutcome γ) :
    bind (bind outcome first) second =
      bind outcome (fun value => bind (first value) second)
```

**PlacementProof.map_ok** — in explicit axiom allowlist

```lean
theorem map_ok {α β : Type} (value : α) (f : α → β) :
    map f (ok value) = ok (f value)
```

**PlacementProof.map_error** — in explicit axiom allowlist

```lean
theorem map_error {α β : Type} (code : Nat) (f : α → β) :
    map f (error code) = error code
```

**PlacementProof.combine_ok_ok** — in explicit axiom allowlist

```lean
theorem combine_ok_ok :
    combine (ok ()) (ok ()) = ok ()
```

**PlacementProof.combine_error_left** — in explicit axiom allowlist

```lean
theorem combine_error_left (code : Nat) (second : ErrorOutcome Unit) :
    combine (error code) second = error code
```

**PlacementProof.combine_ok_right** — in explicit axiom allowlist

```lean
theorem combine_ok_right (second : ErrorOutcome Unit) :
    combine (ok ()) second = second
```

**PlacementProof.traverse_nil** — in explicit axiom allowlist

```lean
theorem traverse_nil {α β : Type} (step : α → ErrorOutcome β) :
    traverse step [] = ok []
```

**PlacementProof.traverse_cons_error** — in explicit axiom allowlist

```lean
theorem traverse_cons_error {α β : Type} (step : α → ErrorOutcome β)
    (value : α) (rest : List α) (code : Nat)
    (h : step value = error code) :
    traverse step (value :: rest) = error code
```

**PlacementProof.traverse_error_origin** — in explicit axiom allowlist

```lean
theorem traverse_error_origin {α β : Type} (step : α → ErrorOutcome β)
    (values : List α) (code : Nat)
    (h : traverse step values = error code) :
    ∃ value, value ∈ values ∧ step value = error code
```

**PlacementProof.traverse_ok_length** — in explicit axiom allowlist

```lean
theorem traverse_ok_length {α β : Type} (step : α → ErrorOutcome β)
    (values : List α) (results : List β)
    (h : traverse step values = ok results) :
    results.length = values.length
```

### formal/lean/FieldListPackingProof.lean

- Blob: `07f6a8a39ec182a3f80c6f3d3f7e9d80f26a297c`
- Namespace: `PlacementProof`
- Imports: import ReadinessAggregationProof
- Theorem declarations: 4

**PlacementProof.packFieldList_lt_pow** — in explicit axiom allowlist

```lean
theorem packFieldList_lt_pow
    (fields : List (Nat × Nat))
    (hfit : ∀ pair ∈ fields, pair.1 < 2 ^ pair.2) :
    packFieldList fields < 2 ^ totalFieldWidth fields
```

**PlacementProof.unpack_pack_field_list** — in explicit axiom allowlist

```lean
theorem unpack_pack_field_list
    (fields : List (Nat × Nat))
    (hfit : ∀ pair ∈ fields, pair.1 < 2 ^ pair.2) :
    unpackFieldList fields (packFieldList fields) = fields
```

**PlacementProof.totalFieldWidth_unpackFieldList** — in explicit axiom allowlist

```lean
theorem totalFieldWidth_unpackFieldList
    (fields : List (Nat × Nat)) (wire : Nat) :
    totalFieldWidth (unpackFieldList fields wire) = totalFieldWidth fields
```

**PlacementProof.pack_unpack_field_list** — in explicit axiom allowlist

```lean
theorem pack_unpack_field_list
    (fields : List (Nat × Nat)) (wire : Nat)
    (hwire : wire < 2 ^ totalFieldWidth fields) :
    packFieldList (unpackFieldList fields wire) = wire
```

### formal/lean/FuelTraversalCorrespondenceLengthProof.lean

- Blob: `3d19567a14560816acb125088ccc0d5e4a7dc526`
- Namespace: `PlacementProof`
- Imports: import FuelTraversalCorrespondenceProof
- Theorem declarations: 1

**PlacementProof.stepCorrespondence_length_eq** — in explicit axiom allowlist

```lean
theorem stepCorrespondence_length_eq
    {α β : Type} (step : α → Option β)
    (values : List α) (results : List β)
    (h : StepCorrespondence step values results) :
    results.length = values.length
```

### formal/lean/FuelTraversalCorrespondenceProof.lean

- Blob: `b2e70ded953d7fe9067a4d60b22339a6c18c827d`
- Namespace: `PlacementProof`
- Imports: import FuelTraversalSomeIffProof
- Theorem declarations: 1

**PlacementProof.traverse_bounded_some_correspondence** — in explicit axiom allowlist

```lean
theorem traverse_bounded_some_correspondence
    {α β : Type} (fuel : Nat) (step : α → Option β)
    (values : List α) (results : List β)
    (h : traverseBounded fuel step values = some results) :
    StepCorrespondence step values results
```

### formal/lean/FuelTraversalFailureProof.lean

- Blob: `cb2fe030f08f535c3b6d7de7a172f88181730c5d`
- Namespace: `PlacementProof`
- Imports: import ByteFieldListProof
- Theorem declarations: 1

**PlacementProof.traverse_bounded_none_of_step_none** — in explicit axiom allowlist

```lean
theorem traverse_bounded_none_of_step_none
    {α β : Type} (fuel : Nat) (step : α → Option β)
    (values : List α) (value : α)
    (hmem : value ∈ values) (hstep : step value = none) :
    traverseBounded fuel step values = none
```

### formal/lean/FuelTraversalNoneIffProof.lean

- Blob: `bc1fee08675110044734227718fa2de5224bf116`
- Namespace: `PlacementProof`
- Imports: import FuelTraversalFailureProof
- Theorem declarations: 1

**PlacementProof.traverse_bounded_none_iff** — in explicit axiom allowlist

```lean
theorem traverse_bounded_none_iff
    {α β : Type} (fuel : Nat) (step : α → Option β) (values : List α) :
    traverseBounded fuel step values = none ↔
      fuel < values.length ∨ ∃ value, value ∈ values ∧ step value = none
```

### formal/lean/FuelTraversalProof.lean

- Blob: `9b1a56c22c308ae17502f8d4d050c18ab40a0d6b`
- Namespace: `PlacementProof`
- Imports: import InstanceTreeProof
- Theorem declarations: 6

**PlacementProof.traverse_bounded_nil** — in explicit axiom allowlist

```lean
theorem traverse_bounded_nil {α β : Type} (fuel : Nat)
    (step : α → Option β) :
    traverseBounded fuel step [] = some []
```

**PlacementProof.traverse_bounded_zero_cons** — in explicit axiom allowlist

```lean
theorem traverse_bounded_zero_cons {α β : Type} (step : α → Option β)
    (value : α) (rest : List α) :
    traverseBounded 0 step (value :: rest) = none
```

**PlacementProof.traverse_bounded_some_length_le_fuel** — in explicit axiom allowlist

```lean
theorem traverse_bounded_some_length_le_fuel
    {α β : Type} (fuel : Nat) (step : α → Option β)
    (values : List α) (results : List β)
    (h : traverseBounded fuel step values = some results) :
    results.length ≤ fuel
```

**PlacementProof.traverse_bounded_some_length_eq** — in explicit axiom allowlist

```lean
theorem traverse_bounded_some_length_eq
    {α β : Type} (fuel : Nat) (step : α → Option β)
    (values : List α) (results : List β)
    (h : traverseBounded fuel step values = some results) :
    results.length = values.length
```

**PlacementProof.traverse_bounded_enough** — in explicit axiom allowlist

```lean
theorem traverse_bounded_enough
    {α β : Type} (fuel : Nat) (step : α → Option β)
    (values : List α)
    (hlen : values.length ≤ fuel)
    (hsteps : ∀ value, value ∈ values → ∃ result, step value = some result) :
    ∃ results, traverseBounded fuel step values = some results
```

**PlacementProof.traverse_bounded_insufficient** — in explicit axiom allowlist

```lean
theorem traverse_bounded_insufficient
    {α β : Type} (fuel : Nat) (step : α → Option β)
    (values : List α)
    (hshort : fuel < values.length) :
    traverseBounded fuel step values = none
```

### formal/lean/FuelTraversalSomeIffProof.lean

- Blob: `c711c604fad6298052ccd26bd658b04b2080af2a`
- Namespace: `PlacementProof`
- Imports: import FuelTraversalSuccessProof, import FuelTraversalNoneIffProof
- Theorem declarations: 1

**PlacementProof.traverse_bounded_some_iff** — in explicit axiom allowlist

```lean
theorem traverse_bounded_some_iff
    {α β : Type} (fuel : Nat) (step : α → Option β) (values : List α) :
    (∃ results, traverseBounded fuel step values = some results) ↔
      values.length ≤ fuel ∧
        ∀ value, value ∈ values → ∃ result, step value = some result
```

### formal/lean/FuelTraversalSuccessProof.lean

- Blob: `9b1ea43e7f6931fd97c8f94a32c43640addec773`
- Namespace: `PlacementProof`
- Imports: import ReadinessAggregationProof
- Theorem declarations: 1

**PlacementProof.traverse_bounded_step_some_of_mem** — in explicit axiom allowlist

```lean
theorem traverse_bounded_step_some_of_mem
    {α β : Type} (fuel : Nat) (step : α → Option β)
    (values : List α) (results : List β)
    (h : traverseBounded fuel step values = some results)
    (value : α) (hmem : value ∈ values) :
    ∃ result, step value = some result
```
