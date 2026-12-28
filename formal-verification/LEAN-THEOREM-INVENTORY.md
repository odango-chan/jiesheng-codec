# NAS Lean theorem inventory — exact consolidated baseline

**Audit date:** 2026-12-28  
**Repository:** `odango-chan/nas-codec`  
**PR:** [#152 — Consolidate generic Codec formal proofs and model contracts](https://github.com/odango-chan/nas-codec/pull/152)  
**Exact source commit inspected:** `e87ce8adf53550152b2f3858e69aecd599a373fd`  
**Target branch:** `integration/formal-codec-proof-consolidated-20261226`  
**Purpose:** record theorem declarations and explicit CI axiom-audit coverage. This is an inventory, not a claim that these theorems establish the whole Codec.

## 1. Executive result

At the exact source commit above, the consolidated PR changes 88 Lean source modules under `formal/lean` (including `CodecModel.lean`). A source scan found:

- **375 theorem declarations and their full Lean declaration types** across those 88 theorem-bearing modules; the type signatures are transcribed in §7 with source blob SHA and namespace.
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

## 5. Remaining inventory pass — normalized assumptions and mapping

Section 7 now captures all **375 full theorem declaration types** from the exact source commit, including explicit and implicit binders and premises. Each module entry includes its blob SHA, namespace, imports, theorem count, and whether the declaration is in the explicit CI axiom allowlist.

The next pass must annotate one row per fully qualified theorem with:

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

**Disposition:** exact module/theorem-name inventory and full declaration-type extraction complete for the inspected commit; normalized assumption taxonomy, per-theorem F/T mapping, and independent semantic classification remain OPEN. No proof is promoted to whole-Codec or Rust-refinement status by this inventory.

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

### 7.3 Modules formal/lean/GenericCoreSemanticsProof.lean through formal/lean/InstanceScopeProof.lean

### formal/lean/GenericCoreSemanticsProof.lean

- Blob: `8a77098a01fd27ead1eb6f032080f9d633a039e9`
- Namespace: `PlacementProof`
- Imports: import CiotContainerSemanticsProof
- Theorem declarations: 20

**PlacementProof.decodeCore_some_iff** — in explicit axiom allowlist

```lean
theorem decodeCore_some_iff
    (desc : CoreDesc) (wire : List Nat) (values : List (List Nat)) :
    decodeCore desc wire = some values ↔
      decodeCoreSteps desc wire = some (values, [])
```

**PlacementProof.decodeCoreStep_encodeCoreStep** — in explicit axiom allowlist

```lean
theorem decodeCoreStep_encodeCoreStep
    (step : CoreStep) (value : List Nat) (h : step.accepts value)
    (tail : List Nat) :
    ∃ pre, encodeCoreStep step value = some pre ∧
      decodeCoreStep step (pre ++ tail) = some (value, tail)
```

**PlacementProof.decodeCoreStep_some_eq** — in explicit axiom allowlist

```lean
theorem decodeCoreStep_some_eq
    (step : CoreStep) (data value tail : List Nat)
    (h : decodeCoreStep step data = some (value, tail)) :
    ∃ pre, encodeCoreStep step value = some pre ∧ data = pre ++ tail
```

**PlacementProof.decodeCore_encodeCore** — in explicit axiom allowlist

```lean
theorem decodeCore_encodeCore
    (desc : CoreDesc) (values : List (List Nat))
    (h : LegalCoreValues desc values) :
    ∃ wire, encodeCore desc values = some wire ∧ decodeCore desc wire = some values
```

**PlacementProof.encodeCore_decodeCore** — in explicit axiom allowlist

```lean
theorem encodeCore_decodeCore
    (desc : CoreDesc) (wire : List Nat) (values : List (List Nat))
    (h : decodeCore desc wire = some values) :
    encodeCore desc values = some wire
```

**PlacementProof.encodeCoreStep_bytes1_eq_encodeBigEndianOctets** — in explicit axiom allowlist

```lean
theorem encodeCoreStep_bytes1_eq_encodeBigEndianOctets
    (value : List Nat) (h : value.length < 256) :
    encodeCoreStep .bytes1 value =
      some (encodeBigEndianOctets 1 value.length ++ value)
```

**PlacementProof.encodeCoreStep_bytes2_eq_encodeBigEndianOctets** — in explicit axiom allowlist

```lean
theorem encodeCoreStep_bytes2_eq_encodeBigEndianOctets
    (value : List Nat) (h : value.length < 65536) :
    encodeCoreStep .bytes2 value =
      some (encodeBigEndianOctets 2 value.length ++ value)
```

**PlacementProof.encodeCoreStep_bytes1Min_eq_encodeBigEndianOctets** — in explicit axiom allowlist

```lean
theorem encodeCoreStep_bytes1Min_eq_encodeBigEndianOctets
    (minLen : Nat) (value : List Nat)
    (h : minLen ≤ value.length ∧ value.length < 256) :
    encodeCoreStep (.bytes1Min minLen) value =
      some (encodeBigEndianOctets 1 value.length ++ value)
```

**PlacementProof.encodeCoreStep_bytes2Min_eq_encodeBigEndianOctets** — in explicit axiom allowlist

```lean
theorem encodeCoreStep_bytes2Min_eq_encodeBigEndianOctets
    (minLen : Nat) (value : List Nat)
    (h : minLen ≤ value.length ∧ value.length < 65536) :
    encodeCoreStep (.bytes2Min minLen) value =
      some (encodeBigEndianOctets 2 value.length ++ value)
```

**PlacementProof.readLengthAt_encodeBigEndianOctets_one** — in explicit axiom allowlist

```lean
theorem readLengthAt_encodeBigEndianOctets_one
    (value : List Nat) (tail : List Nat) (h : value.length < 256) :
    readLengthAt (encodeBigEndianOctets 1 value.length ++ tail) 0 1 =
      some (value.length, 1)
```

**PlacementProof.readLengthAt_encodeBigEndianOctets_two** — in explicit axiom allowlist

```lean
theorem readLengthAt_encodeBigEndianOctets_two
    (value : List Nat) (tail : List Nat) (h : value.length < 65536) :
    readLengthAt (encodeBigEndianOctets 2 value.length ++ tail) 0 2 =
      some (value.length, 2)
```

**PlacementProof.decodeCoreStep_bytes1_readLengthAt** — in explicit axiom allowlist

```lean
theorem decodeCoreStep_bytes1_readLengthAt
    (data value tail : List Nat)
    (h : decodeCoreStep .bytes1 data = some (value, tail)) :
    ∃ len, readLengthAt data 0 1 = some (len, 1) ∧
      len < 256 ∧ value = (data.drop 1).take len ∧
      tail = (data.drop 1).drop len
```

**PlacementProof.decodeCoreStep_bytes2_readLengthAt** — in explicit axiom allowlist

```lean
theorem decodeCoreStep_bytes2_readLengthAt
    (data value tail : List Nat)
    (h : decodeCoreStep .bytes2 data = some (value, tail)) :
    ∃ len, readLengthAt data 0 2 = some (len, 2) ∧
      len < 65536 ∧ value = (data.drop 2).take len ∧
      tail = (data.drop 2).drop len
```

**PlacementProof.decodeCoreStep_bytes1Min_readLengthAt** — in explicit axiom allowlist

```lean
theorem decodeCoreStep_bytes1Min_readLengthAt
    (minLen : Nat) (data value tail : List Nat)
    (h : decodeCoreStep (.bytes1Min minLen) data = some (value, tail)) :
    ∃ len, readLengthAt data 0 1 = some (len, 1) ∧
      minLen ≤ len ∧ len < 256 ∧ value = (data.drop 1).take len ∧
      tail = (data.drop 1).drop len
```

**PlacementProof.decodeCoreStep_bytes2Min_readLengthAt** — in explicit axiom allowlist

```lean
theorem decodeCoreStep_bytes2Min_readLengthAt
    (minLen : Nat) (data value tail : List Nat)
    (h : decodeCoreStep (.bytes2Min minLen) data = some (value, tail)) :
    ∃ len, readLengthAt data 0 2 = some (len, 2) ∧
      minLen ≤ len ∧ len < 65536 ∧ value = (data.drop 2).take len ∧
      tail = (data.drop 2).drop len
```

**PlacementProof.decodeCoreSteps_append** — in explicit axiom allowlist

```lean
theorem decodeCoreSteps_append
    (d1 d2 : CoreDesc) (wire : List Nat) :
    decodeCoreSteps (d1 ++ d2) wire =
      match decodeCoreSteps d1 wire with
      | none => none
      | some (values, rest) =>
          match decodeCoreSteps d2 rest with
          | none => none
          | some (values2, rest2) => some (values ++ values2, rest2)
```

**PlacementProof.decodeCoreStep_append_tail** — in explicit axiom allowlist

```lean
theorem decodeCoreStep_append_tail
    (step : CoreStep) (wire tail value rest : List Nat)
    (h : decodeCoreStep step wire = some (value, rest)) :
    decodeCoreStep step (wire ++ tail) = some (value, rest ++ tail)
```

**PlacementProof.decodeCoreSteps_append_wire_of_some** — in explicit axiom allowlist

```lean
theorem decodeCoreSteps_append_wire_of_some
    (desc : CoreDesc) (wire tail : List Nat) (values : List (List Nat)) (rest : List Nat) :
    decodeCoreSteps desc wire = some (values, rest) ->
    decodeCoreSteps desc (wire ++ tail) = some (values, rest ++ tail)
```

**PlacementProof.decodeCore_append** — in explicit axiom allowlist

```lean
theorem decodeCore_append
    (d1 d2 : CoreDesc) (w1 w2 : List Nat)
    (values1 values2 : List (List Nat))
    (h1 : decodeCore d1 w1 = some values1)
    (h2 : decodeCore d2 w2 = some values2) :
    decodeCore (d1 ++ d2) (w1 ++ w2) = some (values1 ++ values2)
```

**PlacementProof.encodeCore_append** — in explicit axiom allowlist

```lean
theorem encodeCore_append
    (d1 d2 : CoreDesc) (values1 values2 : List (List Nat))
    (w1 w2 : List Nat)
    (h1 : encodeCore d1 values1 = some w1)
    (h2 : encodeCore d2 values2 = some w2) :
    encodeCore (d1 ++ d2) (values1 ++ values2) = some (w1 ++ w2)
```

### formal/lean/GenericVariantSemanticsProof.lean

- Blob: `e7f4071da4a1349ba445df9ca2f69a9b5341283e`
- Namespace: `PlacementProof`
- Imports: import GenericCoreSemanticsProof
- Theorem declarations: 7

**PlacementProof.decodeVariant_encodeVariant** — in explicit axiom allowlist

```lean
theorem decodeVariant_encodeVariant
    (desc : VariantDesc) (tag : Nat) (values : List (List Nat))
    (branch : VariantBranch)
    (hfind : findVariantBranch desc tag = some branch)
    (hlegal : LegalCoreValues branch.body values) :
    ∃ wire, encodeVariant desc (tag, values) = some wire ∧
      decodeVariant desc wire = some (tag, values)
```

**PlacementProof.encodeVariant_decodeVariant** — in explicit axiom allowlist

```lean
theorem encodeVariant_decodeVariant
    (desc : VariantDesc) (wire : List Nat) (value : Nat × List (List Nat))
    (h : decodeVariant desc wire = some value) :
    encodeVariant desc value = some wire
```

**PlacementProof.findVariantBranch_some_of_mem_nodup** — in explicit axiom allowlist

```lean
theorem findVariantBranch_some_of_mem_nodup
    (desc : VariantDesc) (tag : Nat) (branch : VariantBranch)
    (hnd : (desc.map (fun b => b.tag)).Nodup)
    (hmem : branch ∈ desc) (htag : branch.tag = tag) :
    findVariantBranch desc tag = some branch
```

**PlacementProof.findVariantBranch_some_of_mem_wellFormed** — in explicit axiom allowlist

```lean
theorem findVariantBranch_some_of_mem_wellFormed
    (desc : VariantDesc) (tag : Nat) (branch : VariantBranch)
    (hwf : desc.WellFormed) (hmem : branch ∈ desc) (htag : branch.tag = tag) :
    findVariantBranch desc tag = some branch
```

**PlacementProof.decodeVariant_encodeVariant_of_wellFormed** — in explicit axiom allowlist

```lean
theorem decodeVariant_encodeVariant_of_wellFormed
    (desc : VariantDesc) (tag : Nat) (values : List (List Nat))
    (branch : VariantBranch) (hwf : desc.WellFormed)
    (hmem : branch ∈ desc) (htag : branch.tag = tag)
    (hlegal : LegalCoreValues branch.body values) :
    ∃ wire, encodeVariant desc (tag, values) = some wire ∧
      decodeVariant desc wire = some (tag, values)
```

**PlacementProof.decodeVariant_eq_some_iff** — in explicit axiom allowlist

```lean
theorem decodeVariant_eq_some_iff
    (desc : VariantDesc) (wire : List Nat) (value : Nat × List (List Nat)) :
    decodeVariant desc wire = some value ↔
      ∃ tag rest branch values,
        wire = tag :: rest ∧
        findVariantBranch desc tag = some branch ∧
        decodeCore branch.body rest = some values ∧
        value = (tag, values)
```

**PlacementProof.decodeVariant_eq_none_iff** — in explicit axiom allowlist

```lean
theorem decodeVariant_eq_none_iff
    (desc : VariantDesc) (wire : List Nat) :
    decodeVariant desc wire = none ↔
      match wire with
      | [] => True
      | tag :: rest =>
          findVariantBranch desc tag = none ∨
            ∃ branch, findVariantBranch desc tag = some branch ∧
              decodeCore branch.body rest = none
```

### formal/lean/GoBitLoopProof.lean

- Blob: `49006ea62caf35a7f2b4a5bbfb1b12301bd728e9`
- Namespace: `PlacementProof`
- Imports: import PlacementProof
- Theorem declarations: 7

**PlacementProof.set_stream_bit_preserves_length** — not individually in explicit axiom allowlist

```lean
theorem set_stream_bit_preserves_length
    (bits : List Bool) (index : Nat) (value : Bool) :
    (setStreamBit bits index value).length = bits.length
```

**PlacementProof.get_stream_bit_after_set_same** — not individually in explicit axiom allowlist

```lean
theorem get_stream_bit_after_set_same
    (bits : List Bool) (index : Nat) (value : Bool)
    (hfit : index < bits.length) :
    getStreamBit (setStreamBit bits index value) index = value
```

**PlacementProof.get_stream_bit_after_set_other** — not individually in explicit axiom allowlist

```lean
theorem get_stream_bit_after_set_other
    (bits : List Bool) (written read : Nat) (value : Bool)
    (hne : written ≠ read) :
    getStreamBit (setStreamBit bits written value) read =
      getStreamBit bits read
```

**PlacementProof.write_bits_loop_preserves_before** — not individually in explicit axiom allowlist

```lean
theorem write_bits_loop_preserves_before
    (bits : List Bool) (start width value index : Nat)
    (hbefore : index < start) :
    getStreamBit (writeBitsLoop bits start width value) index =
      getStreamBit bits index
```

**PlacementProof.write_bits_loop_preserves_after** — not individually in explicit axiom allowlist

```lean
theorem write_bits_loop_preserves_after
    (bits : List Bool) (start width value index : Nat)
    (hafter : start + width ≤ index) :
    getStreamBit (writeBitsLoop bits start width value) index =
      getStreamBit bits index
```

**PlacementProof.read_after_write_bits_loop** — in explicit axiom allowlist

```lean
theorem read_after_write_bits_loop
    (bits : List Bool) (start width value : Nat)
    (hfit : start + width ≤ bits.length) :
    readBitsLoop (writeBitsLoop bits start width value) start width =
      valueBitsMSB width value
```

**PlacementProof.write_bits_loop_preserves_outside** — in explicit axiom allowlist

```lean
theorem write_bits_loop_preserves_outside
    (bits : List Bool) (start width value index : Nat)
    (houtside : index < start ∨ start + width ≤ index) :
    getStreamBit (writeBitsLoop bits start width value) index =
      getStreamBit bits index
```

### formal/lean/GoByteIndexProof.lean

- Blob: `36b60073bae9719250347e3513dc18288988b37b`
- Namespace: `PlacementProof`
- Imports: import GoByteMaskProof
- Theorem declarations: 8

**PlacementProof.go_byte_coordinate_reconstruct** — in explicit axiom allowlist

```lean
theorem go_byte_coordinate_reconstruct (i : Nat) :
    i = 8 * goOctetIndex i + goBitFromMSB i
```

**PlacementProof.go_byte_coordinate_in_range** — in explicit axiom allowlist

```lean
theorem go_byte_coordinate_in_range (i : Nat) :
    goBitFromMSB i < 8
```

**PlacementProof.go_byte_coordinate_octet_in_range** — in explicit axiom allowlist

```lean
theorem go_byte_coordinate_octet_in_range
    (i octetCount : Nat) (hfit : i < octetCount * 8) :
    goOctetIndex i < octetCount
```

**PlacementProof.get_stream_bit_append_left** — not individually in explicit axiom allowlist

```lean
theorem get_stream_bit_append_left
    (xs ys : List Bool) (index : Nat) (hfit : index < xs.length) :
    getStreamBit (xs ++ ys) index = getStreamBit xs index
```

**PlacementProof.get_stream_bit_append_singleton** — not individually in explicit axiom allowlist

```lean
theorem get_stream_bit_append_singleton
    (xs : List Bool) (value : Bool) :
    getStreamBit (xs ++ [value]) xs.length = value
```

**PlacementProof.get_stream_bit_map_range** — in explicit axiom allowlist

```lean
theorem get_stream_bit_map_range
    (f : Nat → Bool) (count index : Nat) (hfit : index < count) :
    getStreamBit ((List.range count).map f) index = f index
```

**PlacementProof.go_byte_array_stream_bit** — in explicit axiom allowlist

```lean
theorem go_byte_array_stream_bit
    (octets : List (BitVec 8)) (index : Nat)
    (hfit : index < octets.length * 8) :
    getStreamBit (goByteArrayBits octets) index =
      (octets.getD (goOctetIndex index) 0#8).getLsbD
        (7 - goBitFromMSB index)
```

**PlacementProof.go_uint64_mask_extracts_source_bit** — in explicit axiom allowlist

```lean
theorem go_uint64_mask_extracts_source_bit
    (value : BitVec 64) (shift : Fin 64) :
    goUint64SourceBit value shift = value.getLsbD shift.val
```

### formal/lean/GoByteLoopProof.lean

- Blob: `8a953c93a1bde88826e005e3c2762eb3b782e178`
- Namespace: `PlacementProof`
- Imports: import GoByteUpdateProof
- Theorem declarations: 11

**PlacementProof.getStreamBit_eq_getD** — not individually in explicit axiom allowlist

```lean
theorem getStreamBit_eq_getD (bits : List Bool) (i : Nat) :
    getStreamBit bits i = bits.getD i false
```

**PlacementProof.getStreamBit_eq_getElem** — not individually in explicit axiom allowlist

```lean
theorem getStreamBit_eq_getElem (bits : List Bool) (i : Nat)
    (h : i < bits.length) :
    getStreamBit bits i = bits[i]
```

**PlacementProof.go_byte_array_bits_update_octet** — in explicit axiom allowlist

```lean
theorem go_byte_array_bits_update_octet
    (bs : List (BitVec 8)) (index : Nat) (pos : Fin 8) (value : Bool)
    (hindex : index < bs.length) :
    goByteArrayBits (goUpdateOctet bs index pos value) =
      setStreamBit (goByteArrayBits bs) (8 * index + pos.val) value
```

**PlacementProof.go_write_bits_octets_length** — in explicit axiom allowlist

```lean
theorem go_write_bits_octets_length
    (octets : List (BitVec 8)) (start width value : Nat) :
    (goWriteBitsOctets octets start width value).length = octets.length
```

**PlacementProof.go_write_bits_octets_stream** — in explicit axiom allowlist

```lean
theorem go_write_bits_octets_stream
    (octets : List (BitVec 8)) (start width value : Nat)
    (hfit : start + width ≤ octets.length * 8) :
    goByteArrayBits (goWriteBitsOctets octets start width value) =
      writeBitsLoop (goByteArrayBits octets) start width value
```

**PlacementProof.go_read_after_write_bits_octets_stream** — in explicit axiom allowlist

```lean
theorem go_read_after_write_bits_octets_stream
    (octets : List (BitVec 8)) (start width value : Nat)
    (hfit : start + width ≤ octets.length * 8) :
    readBitsLoop
        (goByteArrayBits (goWriteBitsOctets octets start width value)) start width =
      valueBitsMSB width value
```

**PlacementProof.go_write_bits_octets_preserves_outside** — in explicit axiom allowlist

```lean
theorem go_write_bits_octets_preserves_outside
    (octets : List (BitVec 8)) (start width value index : Nat)
    (hfit : start + width ≤ octets.length * 8)
    (houtside : index < start ∨ start + width ≤ index) :
    getStreamBit
        (goByteArrayBits (goWriteBitsOctets octets start width value)) index =
      getStreamBit (goByteArrayBits octets) index
```

**PlacementProof.go_read_bit_at_octets_eq_stream** — in explicit axiom allowlist

```lean
theorem go_read_bit_at_octets_eq_stream
    (octets : List (BitVec 8)) (i : Nat)
    (hfit : i < octets.length * 8) :
    goReadBitAtOctets octets i = getStreamBit (goByteArrayBits octets) i
```

**PlacementProof.go_read_bits_octets_eq_readBitsLoop** — in explicit axiom allowlist

```lean
theorem go_read_bits_octets_eq_readBitsLoop
    (octets : List (BitVec 8)) (start width : Nat)
    (hfit : start + width ≤ octets.length * 8) :
    goReadBitsOctets octets start width =
      readBitsLoop (goByteArrayBits octets) start width
```

**PlacementProof.go_read_after_write_bits_octets** — in explicit axiom allowlist

```lean
theorem go_read_after_write_bits_octets
    (octets : List (BitVec 8)) (start width value : Nat)
    (hfit : start + width ≤ octets.length * 8) :
    goReadBitsOctets (goWriteBitsOctets octets start width value) start width =
      valueBitsMSB width value
```

**PlacementProof.go_read_bit_at_octets_outside_after_write** — in explicit axiom allowlist

```lean
theorem go_read_bit_at_octets_outside_after_write
    (octets : List (BitVec 8)) (start width value index : Nat)
    (hfit : start + width ≤ octets.length * 8)
    (hindex : index < octets.length * 8)
    (houtside : index < start ∨ start + width ≤ index) :
    goReadBitAtOctets (goWriteBitsOctets octets start width value) index =
      goReadBitAtOctets octets index
```

### formal/lean/GoByteMaskProof.lean

- Blob: `88ca5a964dbc62ff280ac1a688cf4da3a0c1672c`
- Namespace: `PlacementProof`
- Imports: import GoBitLoopProof
- Theorem declarations: 2

**PlacementProof.go_byte_mask_sets_selected_bit** — in explicit axiom allowlist

```lean
theorem go_byte_mask_sets_selected_bit
    (octet : BitVec 8) (bitFromMSB : Fin 8) (value : Bool) :
    (goByteWriteBit octet bitFromMSB value).getLsbD
        (7 - bitFromMSB.val) = value
```

**PlacementProof.go_byte_mask_preserves_other_bits** — in explicit axiom allowlist

```lean
theorem go_byte_mask_preserves_other_bits
    (octet : BitVec 8) (bitFromMSB otherFromMSB : Fin 8)
    (value : Bool) (hne : bitFromMSB ≠ otherFromMSB) :
    (goByteWriteBit octet bitFromMSB value).getLsbD
        (7 - otherFromMSB.val) =
      octet.getLsbD (7 - otherFromMSB.val)
```

### formal/lean/GoByteUpdateProof.lean

- Blob: `b7aab0fb313594488d77feb521a003a0358eac7c`
- Namespace: `PlacementProof`
- Imports: import GoUInt8BridgeProof
- Theorem declarations: 5

**PlacementProof.go_update_octet_length** — in explicit axiom allowlist

```lean
theorem go_update_octet_length (bs : List (BitVec 8)) (index : Nat)
    (pos : Fin 8) (value : Bool) :
    (goUpdateOctet bs index pos value).length = bs.length
```

**PlacementProof.go_update_octet_selected** — in explicit axiom allowlist

```lean
theorem go_update_octet_selected (bs : List (BitVec 8)) (index : Nat)
    (pos : Fin 8) (value : Bool) (h : index < bs.length) :
    (goUpdateOctet bs index pos value).getD index 0#8 =
      goByteWriteBit (bs.getD index 0#8) pos value
```

**PlacementProof.go_update_octet_other** — in explicit axiom allowlist

```lean
theorem go_update_octet_other (bs : List (BitVec 8)) (index read : Nat)
    (pos : Fin 8) (value : Bool) (hne : index ≠ read) :
    (goUpdateOctet bs index pos value).getD read 0#8 =
      bs.getD read 0#8
```

**PlacementProof.go_update_octet_selected_bit** — in explicit axiom allowlist

```lean
theorem go_update_octet_selected_bit (bs : List (BitVec 8)) (index : Nat)
    (pos : Fin 8) (value : Bool) (h : index < bs.length) :
    ((goUpdateOctet bs index pos value).getD index 0#8).getLsbD
      (7 - pos.val) = value
```

**PlacementProof.go_update_octet_other_bit** — in explicit axiom allowlist

```lean
theorem go_update_octet_other_bit (bs : List (BitVec 8)) (index : Nat)
    (pos other : Fin 8) (value : Bool) (h : index < bs.length)
    (hne : pos ≠ other) :
    ((goUpdateOctet bs index pos value).getD index 0#8).getLsbD
      (7 - other.val) = (bs.getD index 0#8).getLsbD (7 - other.val)
```

### formal/lean/GoUInt8BridgeProof.lean

- Blob: `0b5c25679b2fce0c2bd42de3dcd43e3de69d2f39`
- Namespace: `PlacementProof`
- Imports: import GoByteIndexProof
- Theorem declarations: 4

**PlacementProof.go_uint8_view_roundtrip** — in explicit axiom allowlist

```lean
theorem go_uint8_view_roundtrip (b : UInt8) :
    UInt8.ofBitVec (goByteView b) = b
```

**PlacementProof.go_uint8_view_reverse** — in explicit axiom allowlist

```lean
theorem go_uint8_view_reverse (b : BitVec 8) :
    goByteView (UInt8.ofBitVec b) = b
```

**PlacementProof.go_uint8_slice_length** — in explicit axiom allowlist

```lean
theorem go_uint8_slice_length (bs : List UInt8) :
    (goUInt8SliceView bs).length = bs.length
```

**PlacementProof.go_uint8_slice_roundtrip** — in explicit axiom allowlist

```lean
theorem go_uint8_slice_roundtrip (bs : List UInt8) :
    (goUInt8SliceView bs).map UInt8.ofBitVec = bs
```

### formal/lean/HeaderSelectorProof.lean

- Blob: `66d9eaab719b9d36dba93e9f1dc7642b34017f1c`
- Namespace: `PlacementProof`
- Imports: import DispatchOffsetProof
- Theorem declarations: 4

**PlacementProof.read_selector_at_some** — in explicit axiom allowlist

```lean
theorem read_selector_at_some
    (data : List Nat) (offset : Nat)
    (hfit : offset < data.length) :
    readSelectorAt data offset = some (data.getD offset 0)
```

**PlacementProof.read_selector_at_none** — in explicit axiom allowlist

```lean
theorem read_selector_at_none
    (data : List Nat) (offset : Nat)
    (htruncated : data.length ≤ offset) :
    readSelectorAt data offset = none
```

**PlacementProof.read_selector_at_byte_bound** — in explicit axiom allowlist

```lean
theorem read_selector_at_byte_bound
    (data : List Nat) (offset selector : Nat)
    (hbytes : ∀ octet, octet ∈ data → octet < 256)
    (hread : readSelectorAt data offset = some selector) :
    selector < 256
```

**PlacementProof.dispatch_found_selector_matches_wire** — in explicit axiom allowlist

```lean
theorem dispatch_found_selector_matches_wire
    (data : List Nat) (epd offset selector message : Nat)
    (entries : List DispatchEntry)
    (hoff : groupSelectorOffset epd entries = some offset)
    (hfound : dispatchMessage epd selector entries = DispatchResult.found message)
    (_hwire : readSelectorAt data offset = some selector) :
    ∃ (entry : DispatchEntry),
      entry.selectorOffset = offset ∧ entry.messageType = selector ∧
        entry.message = message
```

### formal/lean/InstanceResolutionExistenceProof.lean

- Blob: `89ef20e3769850bac24d41f4468805cb9248dffd`
- Namespace: `PlacementProof`
- Imports: import InstanceResolutionSoundnessProof
- Theorem declarations: 1

**PlacementProof.resolve_instance_some_of_member** — in explicit axiom allowlist

```lean
theorem resolve_instance_some_of_member
    (messageType : Nat) (stack : InstanceStack) (frame : InstanceFrame)
    (hmem : frame ∈ stack) (htype : frame.messageType = messageType) :
    ∃ result, resolveInstanceType messageType stack = some result
```

### formal/lean/InstanceResolutionIffProof.lean

- Blob: `a9194bbc5c222b12e5f4ea22bb474dfd52884f01`
- Namespace: `PlacementProof`
- Imports: import InstanceResolutionExistenceProof
- Theorem declarations: 1

**PlacementProof.resolve_instance_some_iff_exists_member** — in explicit axiom allowlist

```lean
theorem resolve_instance_some_iff_exists_member
    (messageType : Nat) (stack : InstanceStack) :
    (∃ frame, resolveInstanceType messageType stack = some frame) ↔
      ∃ frame, frame ∈ stack ∧ frame.messageType = messageType
```

### formal/lean/InstanceResolutionNoneIffProof.lean

- Blob: `3835d64b7cf4c9e6700aeab2fb0ddeaeef1fd41f`
- Namespace: `PlacementProof`
- Imports: import InstanceResolutionIffProof
- Theorem declarations: 1

**PlacementProof.resolve_instance_none_iff_no_matching_member** — in explicit axiom allowlist

```lean
theorem resolve_instance_none_iff_no_matching_member
    (messageType : Nat) (stack : InstanceStack) :
    resolveInstanceType messageType stack = none ↔
      ∀ frame, frame ∈ stack → frame.messageType ≠ messageType
```

### formal/lean/InstanceResolutionSoundnessProof.lean

- Blob: `9fe74437db8919955f10c6f1903d6b2c532555c9`
- Namespace: `PlacementProof`
- Imports: import InstanceScopeProof
- Theorem declarations: 1

**PlacementProof.resolve_instance_member_and_type** — in explicit axiom allowlist

```lean
theorem resolve_instance_member_and_type
    (messageType : Nat) (stack : InstanceStack) (frame : InstanceFrame)
    (h : resolveInstanceType messageType stack = some frame) :
    frame ∈ stack ∧ frame.messageType = messageType
```

### formal/lean/InstanceScopeProof.lean

- Blob: `ce03bb878aa9b5cd5c6743906a1207eb924b2b26`
- Namespace: `PlacementProof`
- Imports: import PlacementValidationProof
- Theorem declarations: 7

**PlacementProof.resolve_instance_empty** — in explicit axiom allowlist

```lean
theorem resolve_instance_empty (messageType : Nat) :
    resolveInstanceType messageType [] = none
```

**PlacementProof.resolve_instance_nearest** — in explicit axiom allowlist

```lean
theorem resolve_instance_nearest
    (messageType : Nat) (frame : InstanceFrame) (outer : InstanceStack)
    (h : frame.messageType = messageType) :
    resolveInstanceType messageType (frame :: outer) = some frame
```

**PlacementProof.resolve_instance_fallback** — in explicit axiom allowlist

```lean
theorem resolve_instance_fallback
    (messageType : Nat) (frame : InstanceFrame) (outer : InstanceStack)
    (h : frame.messageType ≠ messageType) :
    resolveInstanceType messageType (frame :: outer) =
      resolveInstanceType messageType outer
```

**PlacementProof.resolve_instance_shadows_outer** — in explicit axiom allowlist

```lean
theorem resolve_instance_shadows_outer
    (messageType : Nat) (frame : InstanceFrame) (outer : InstanceStack)
    (h : frame.messageType = messageType) :
    resolveInstanceType messageType (frame :: outer) = some frame
```

**PlacementProof.resolve_instance_member** — in explicit axiom allowlist

```lean
theorem resolve_instance_member
    (messageType : Nat) (stack : InstanceStack) (frame : InstanceFrame)
    (h : resolveInstanceType messageType stack = some frame) :
    frame ∈ stack
```

**PlacementProof.resolve_instance_type_matches** — in explicit axiom allowlist

```lean
theorem resolve_instance_type_matches
    (messageType : Nat) (stack : InstanceStack) (frame : InstanceFrame)
    (h : resolveInstanceType messageType stack = some frame) :
    frame.messageType = messageType
```

**PlacementProof.resolve_instance_not_sibling** — in explicit axiom allowlist

```lean
theorem resolve_instance_not_sibling
    (messageType : Nat) (activePath : InstanceStack) (frame : InstanceFrame)
    (h : resolveInstanceType messageType activePath = some frame)
    (hnot : frame ∉ activePath) : False
```

### 7.4 Modules formal/lean/InstanceTreeFallbackProof.lean through formal/lean/LengthWidthProof.lean

### formal/lean/InstanceTreeFallbackProof.lean

- Blob: `14f04b25b1e18b20be1a3aeada767b9cab2ea4c5`
- Namespace: `PlacementProof`
- Imports: import InstanceTreeResolutionProof
- Theorem declarations: 1

**PlacementProof.tree_paths_resolution_tail_of_head_mismatch** — in explicit axiom allowlist

```lean
theorem tree_paths_resolution_tail_of_head_mismatch
    (tree : InstanceTree) (path : List InstanceFrame)
    (name : Nat) (frame : InstanceFrame)
    (hpath : path ∈ treePaths tree)
    (hhead : tree.frame.messageType ≠ name)
    (hres : resolveInstanceType name path = some frame) :
    ∃ rest, path = tree.frame :: rest ∧ resolveInstanceType name rest = some frame
```

### formal/lean/InstanceTreeHeadMatchProof.lean

- Blob: `8335c8ac9092e5092ce3d4f19c513c6f763cb654`
- Namespace: `PlacementProof`
- Imports: import InstanceTreeResolutionProof
- Theorem declarations: 1

**PlacementProof.tree_paths_resolution_root_of_head_match** — in explicit axiom allowlist

```lean
theorem tree_paths_resolution_root_of_head_match
    (tree : InstanceTree) (path : List InstanceFrame) (name : Nat)
    (hpath : path ∈ treePaths tree)
    (hmatch : tree.frame.messageType = name) :
    resolveInstanceType name path = some tree.frame
```

### formal/lean/InstanceTreeProof.lean

- Blob: `a1b8777d91288f133dcb1865d7a1393542297104`
- Namespace: `PlacementProof`
- Imports: import RegistryCheckerProof
- Theorem declarations: 5

**PlacementProof.tree_paths_root_mem** — in explicit axiom allowlist

```lean
theorem tree_paths_root_mem (tree : InstanceTree) :
    [tree.frame] ∈ treePaths tree
```

**PlacementProof.tree_paths_nil_not_mem** — in explicit axiom allowlist

```lean
theorem tree_paths_nil_not_mem (tree : InstanceTree) :
    [] ∉ treePaths tree
```

**PlacementProof.tree_paths_nonempty** — in explicit axiom allowlist

```lean
theorem tree_paths_nonempty
    (tree : InstanceTree) (path : List InstanceFrame)
    (h : path ∈ treePaths tree) :
    path ≠ []
```

**PlacementProof.tree_paths_head** — in explicit axiom allowlist

```lean
theorem tree_paths_head
    (tree : InstanceTree) (path : List InstanceFrame)
    (h : path ∈ treePaths tree) :
    path.head? = some tree.frame
```

**PlacementProof.tree_paths_child** — in explicit axiom allowlist

```lean
theorem tree_paths_child
    (tree : InstanceTree) (child : InstanceTree)
    (path : List InstanceFrame)
    (hchild : child ∈ tree.children)
    (hpath : path ∈ treePaths child) :
    tree.frame :: path ∈ treePaths tree
```

### formal/lean/InstanceTreeResolutionCasesProof.lean

- Blob: `4a1b5800a3be6ee08500fe84c980030b99dec2f6`
- Namespace: `PlacementProof`
- Imports: import InstanceTreeHeadMatchProof, import InstanceTreeFallbackProof
- Theorem declarations: 1

**PlacementProof.tree_paths_resolution_cases** — in explicit axiom allowlist

```lean
theorem tree_paths_resolution_cases
    (tree : InstanceTree) (path : List InstanceFrame) (name : Nat)
    (hpath : path ∈ treePaths tree) :
    (tree.frame.messageType = name ∧
        resolveInstanceType name path = some tree.frame) ∨
      (tree.frame.messageType ≠ name ∧
        ∃ rest, path = tree.frame :: rest ∧
          resolveInstanceType name path = resolveInstanceType name rest)
```

### formal/lean/InstanceTreeResolutionProof.lean

- Blob: `e693fb8dc7ade4b24185fa12bea9983b846b3f9f`
- Namespace: `PlacementProof`
- Imports: import InstanceTreeProof, import InstanceScopeProof
- Theorem declarations: 1

**PlacementProof.tree_paths_resolution_head_and_member** — in explicit axiom allowlist

```lean
theorem tree_paths_resolution_head_and_member
    (tree : InstanceTree) (path : List InstanceFrame)
    (name : Nat) (frame : InstanceFrame)
    (hpath : path ∈ treePaths tree)
    (hres : resolveInstanceType name path = some frame) :
    path.head? = some tree.frame ∧ frame ∈ path
```

### formal/lean/InstanceTreeResolutionTypeProof.lean

- Blob: `fc8c5a4f2910896e4415d96ebb4068d6d8e98040`
- Namespace: `PlacementProof`
- Imports: import InstanceTreeResolutionProof
- Theorem declarations: 1

**PlacementProof.tree_paths_resolution_matches** — in explicit axiom allowlist

```lean
theorem tree_paths_resolution_matches
    (tree : InstanceTree) (path : List InstanceFrame)
    (name : Nat) (frame : InstanceFrame)
    (hpath : path ∈ treePaths tree)
    (hres : resolveInstanceType name path = some frame) :
    path.head? = some tree.frame ∧ frame ∈ path ∧ frame.messageType = name
```

### formal/lean/LengthBoundaryProof.lean

- Blob: `4c284066e7db34c27f036ce61a567b0f5fa26599`
- Namespace: `PlacementProof`
- Imports: import PlacementProof
- Theorem declarations: 12

**PlacementProof.decode_octets_lt** — in explicit axiom allowlist

```lean
theorem decode_octets_lt
    (octets : List Nat)
    (hvalid : ∀ octet, octet ∈ octets → octet < 256) :
    decodeOctets octets < 256 ^ octets.length
```

**PlacementProof.decode_big_endian_octets_lt** — in explicit axiom allowlist

```lean
theorem decode_big_endian_octets_lt
    (octets : List Nat)
    (hvalid : ∀ octet, octet ∈ octets → octet < 256) :
    decodeBigEndianOctets octets < 256 ^ octets.length
```

**PlacementProof.read_length_at_value_lt** — in explicit axiom allowlist

```lean
theorem read_length_at_value_lt
    (data : List Nat) (cursor width value cursorAfter : Nat)
    (hbytes : ∀ octet, octet ∈ data → octet < 256)
    (hread : readLengthAt data cursor width = some (value, cursorAfter)) :
    value < 256 ^ width
```

**PlacementProof.read_length_at_truncated** — in explicit axiom allowlist

```lean
theorem read_length_at_truncated
    (data : List Nat) (cursor width : Nat)
    (htruncated : data.length < cursor + width) :
    readLengthAt data cursor width = none
```

**PlacementProof.read_length_at_encoded** — in explicit axiom allowlist

```lean
theorem read_length_at_encoded
    (pre suf : List Nat) (width value : Nat)
    (hvalue : value < 256 ^ width) :
    readLengthAt (pre ++ encodeBigEndianOctets width value ++ suf)
        pre.length width =
      some (value, pre.length + width)
```

**PlacementProof.following_octets_end_sound** — in explicit axiom allowlist

```lean
theorem following_octets_end_sound
    (cursorAfter declared limit stop : Nat)
    (h : followingOctetsEnd cursorAfter declared limit = some stop) :
    stop = cursorAfter + declared ∧ stop ≤ limit ∧
      stop - cursorAfter = declared
```

**PlacementProof.following_octets_end_rejects** — in explicit axiom allowlist

```lean
theorem following_octets_end_rejects
    (cursorAfter declared limit : Nat)
    (hover : limit < cursorAfter + declared) :
    followingOctetsEnd cursorAfter declared limit = none
```

**PlacementProof.inclusive_octets_end_sound** — in explicit axiom allowlist

```lean
theorem inclusive_octets_end_sound
    (start width declared limit stop : Nat)
    (h : inclusiveOctetsEnd start width declared limit = some stop) :
    stop = start + declared ∧ width ≤ declared ∧ stop ≤ limit ∧
      stop - (start + width) = declared - width
```

**PlacementProof.inclusive_octets_end_rejects_short** — in explicit axiom allowlist

```lean
theorem inclusive_octets_end_rejects_short
    (start width declared limit : Nat) (hshort : declared < width) :
    inclusiveOctetsEnd start width declared limit = none
```

**PlacementProof.inclusive_octets_end_rejects_beyond** — in explicit axiom allowlist

```lean
theorem inclusive_octets_end_rejects_beyond
    (start width declared limit : Nat) (hover : limit < start + declared) :
    inclusiveOctetsEnd start width declared limit = none
```

**PlacementProof.read_length_at_encoded_following_boundary** — in explicit axiom allowlist

```lean
theorem read_length_at_encoded_following_boundary
    (pre suf : List Nat) (width value limit : Nat)
    (hvalue : value < 256 ^ width)
    (hlimit : pre.length + width + value ≤ limit) :
    readLengthAt (pre ++ encodeBigEndianOctets width value ++ suf)
        pre.length width =
        some (value, pre.length + width) ∧
      followingOctetsEnd (pre.length + width) value limit =
        some (pre.length + width + value)
```

**PlacementProof.read_length_at_encoded_inclusive_boundary** — in explicit axiom allowlist

```lean
theorem read_length_at_encoded_inclusive_boundary
    (pre suf : List Nat) (width value limit : Nat)
    (hvalue : value < 256 ^ width)
    (hwidth : width ≤ value)
    (hlimit : pre.length + value ≤ limit) :
    readLengthAt (pre ++ encodeBigEndianOctets width value ++ suf)
        pre.length width =
        some (value, pre.length + width) ∧
      inclusiveOctetsEnd pre.length width value limit =
        some (pre.length + value)
```

### formal/lean/LengthCountProof.lean

- Blob: `421635bca4eb0e9313ed7f5a2731e0c5164ad0fa`
- Namespace: `PlacementProof`
- Imports: import BranchSelectionProof
- Theorem declarations: 6

**PlacementProof.count_from_bits_zero_width** — in explicit axiom allowlist

```lean
theorem count_from_bits_zero_width (total header : Nat) :
    countFromBits total header 0 = 0
```

**PlacementProof.count_from_bits_nonzero** — in explicit axiom allowlist

```lean
theorem count_from_bits_nonzero
    (total header elementBits : Nat) (h : elementBits ≠ 0) :
    countFromBits total header elementBits = (total - header) / elementBits
```

**PlacementProof.count_times_element_le** — in explicit axiom allowlist

```lean
theorem count_times_element_le
    (total header elementBits : Nat) (h : elementBits ≠ 0) :
    countFromBits total header elementBits * elementBits ≤ total - header
```

**PlacementProof.count_derived_le_total** — in explicit axiom allowlist

```lean
theorem count_derived_le_total
    (total header elementBits : Nat) (hheader : header ≤ total)
    (h : elementBits ≠ 0) :
    derivedLength header (countFromBits total header elementBits) elementBits ≤ total
```

**PlacementProof.count_remainder_lt** — in explicit axiom allowlist

```lean
theorem count_remainder_lt
    (total header elementBits : Nat) (hheader : header ≤ total)
    (h : elementBits ≠ 0) :
    total - derivedLength header (countFromBits total header elementBits) elementBits <
      elementBits
```

**PlacementProof.count_zero_when_total_lt_header** — in explicit axiom allowlist

```lean
theorem count_zero_when_total_lt_header
    (total header elementBits : Nat) (h : total < header) :
    countFromBits total header elementBits = 0
```

### formal/lean/LengthExactProof.lean

- Blob: `568f4dd8f5e545d832dd27a8cdac15e8a371ba73`
- Namespace: `PlacementProof`
- Imports: import FuelTraversalProof
- Theorem declarations: 2

**PlacementProof.count_exact_iff** — in explicit axiom allowlist

```lean
theorem count_exact_iff
    (total header elementBits : Nat)
    (hheader : header ≤ total) (h : elementBits ≠ 0) :
    derivedLength header (countFromBits total header elementBits) elementBits = total ↔
      (total - header) % elementBits = 0
```

**PlacementProof.count_remainder_eq_zero_iff** — in explicit axiom allowlist

```lean
theorem count_remainder_eq_zero_iff
    (total header elementBits : Nat)
    (hheader : header ≤ total) (h : elementBits ≠ 0) :
    total - derivedLength header (countFromBits total header elementBits) elementBits = 0 ↔
      (total - header) % elementBits = 0
```

### formal/lean/LengthMeasureProof.lean

- Blob: `228b90e997e0252d73e5108ad3a26dd82b81840a`
- Namespace: `PlacementProof`
- Imports: import LengthBoundaryProof
- Theorem declarations: 15

**PlacementProof.read_length_at_go_success_width** — in explicit axiom allowlist

```lean
theorem read_length_at_go_success_width
    (data : List Nat) (cursor width value cursorAfter : Nat)
    (hread : readLengthAtGo data cursor width = some (value, cursorAfter)) :
    width = 1 ∨ width = 2
```

**PlacementProof.read_length_at_go_value_lt** — in explicit axiom allowlist

```lean
theorem read_length_at_go_value_lt
    (data : List Nat) (cursor width value cursorAfter : Nat)
    (hbytes : ∀ octet, octet ∈ data → octet < 256)
    (hread : readLengthAtGo data cursor width = some (value, cursorAfter)) :
    value < 65536
```

**PlacementProof.read_length_at_go_encoded** — in explicit axiom allowlist

```lean
theorem read_length_at_go_encoded
    (pre suf : List Nat) (width value : Nat)
    (hwidth : width = 1 ∨ width = 2)
    (hvalue : value < 256 ^ width) :
    readLengthAtGo (pre ++ encodeBigEndianOctets width value ++ suf)
        pre.length width =
      some (value, pre.length + width)
```

**PlacementProof.read_length_at_go_truncated** — in explicit axiom allowlist

```lean
theorem read_length_at_go_truncated
    (data : List Nat) (cursor width : Nat)
    (htruncated : data.length < cursor + width) :
    readLengthAtGo data cursor width = none
```

**PlacementProof.constant_exclusive_end_sound** — in explicit axiom allowlist

```lean
theorem constant_exclusive_end_sound
    (start width constant limit stop : Nat)
    (h : constantExclusiveEnd start width constant limit = some stop) :
    stop = start + width + constant ∧ stop ≤ limit ∧
      stop - (start + width) = constant
```

**PlacementProof.constant_exclusive_end_rejects** — in explicit axiom allowlist

```lean
theorem constant_exclusive_end_rejects
    (start width constant limit : Nat)
    (hover : limit < start + width + constant) :
    constantExclusiveEnd start width constant limit = none
```

**PlacementProof.constant_inclusive_end_sound** — in explicit axiom allowlist

```lean
theorem constant_inclusive_end_sound
    (start width constant limit stop : Nat)
    (h : constantInclusiveEnd start width constant limit = some stop) :
    stop = start + constant ∧ width ≤ constant ∧ stop ≤ limit ∧
      stop - (start + width) = constant - width
```

**PlacementProof.constant_inclusive_end_rejects_short** — in explicit axiom allowlist

```lean
theorem constant_inclusive_end_rejects_short
    (start width constant limit : Nat) (hshort : constant < width) :
    constantInclusiveEnd start width constant limit = none
```

**PlacementProof.constant_inclusive_end_rejects_beyond** — in explicit axiom allowlist

```lean
theorem constant_inclusive_end_rejects_beyond
    (start width constant limit : Nat) (hover : limit < start + constant) :
    constantInclusiveEnd start width constant limit = none
```

**PlacementProof.named_length_boundary_sound** — in explicit axiom allowlist

```lean
theorem named_length_boundary_sound
    (cursorAfter declared expected limit stop : Nat)
    (h : namedLengthBoundary cursorAfter declared expected limit = some stop) :
    stop = cursorAfter + declared ∧ declared = expected ∧ stop ≤ limit ∧
      stop - cursorAfter = declared
```

**PlacementProof.named_length_boundary_rejects_mismatch** — in explicit axiom allowlist

```lean
theorem named_length_boundary_rejects_mismatch
    (cursorAfter declared expected limit : Nat) (hmismatch : declared ≠ expected) :
    namedLengthBoundary cursorAfter declared expected limit = none
```

**PlacementProof.named_length_boundary_rejects_beyond** — in explicit axiom allowlist

```lean
theorem named_length_boundary_rejects_beyond
    (cursorAfter declared expected limit : Nat)
    (hover : limit < cursorAfter + declared) :
    namedLengthBoundary cursorAfter declared expected limit = none
```

**PlacementProof.named_length_value_exclusive** — in explicit axiom allowlist

```lean
theorem named_length_value_exclusive (declared width : Nat) :
    namedLengthValue declared width false = some declared
```

**PlacementProof.named_length_value_inclusive** — in explicit axiom allowlist

```lean
theorem named_length_value_inclusive
    (declared width : Nat) (hfit : width ≤ declared) :
    namedLengthValue declared width true = some (declared - width)
```

**PlacementProof.named_length_value_rejects_short** — in explicit axiom allowlist

```lean
theorem named_length_value_rejects_short
    (declared width : Nat) (hshort : declared < width) :
    namedLengthValue declared width true = none
```

### formal/lean/LengthReadNoneIffProof.lean

- Blob: `05840138c73cf70e4cee82e74be5a6d024334565`
- Namespace: `PlacementProof`
- Imports: import LengthBoundaryProof
- Theorem declarations: 1

**PlacementProof.read_length_at_none_iff** — in explicit axiom allowlist

```lean
theorem read_length_at_none_iff
    (data : List Nat) (cursor width : Nat) :
    readLengthAt data cursor width = none ↔
      data.length < cursor + width
```

### formal/lean/LengthReadSomeIffProof.lean

- Blob: `414a1a8addd0d7235ba0c8390aba9569685479bc`
- Namespace: `PlacementProof`
- Imports: import LengthReadNoneIffProof
- Theorem declarations: 1

**PlacementProof.read_length_at_some_iff** — in explicit axiom allowlist

```lean
theorem read_length_at_some_iff
    (data : List Nat) (cursor width value after : Nat) :
    readLengthAt data cursor width = some (value, after) ↔
      cursor + width ≤ data.length ∧
        after = cursor + width ∧
        value = decodeBigEndianOctets ((data.drop cursor).take width)
```

### formal/lean/LengthWidthNoneIffProof.lean

- Blob: `3eb0041e32d3512ae6282ec815111c59a65a0be7`
- Namespace: `PlacementProof`
- Imports: import LengthWidthProof
- Theorem declarations: 1

**PlacementProof.select_length_width_none_iff** — in explicit axiom allowlist

```lean
theorem select_length_width_none_iff
    (defaultWidth : Nat) (cases : List LengthWidthCase)
    (value : Nat) (direction : Option Nat) :
    selectLengthWidth defaultWidth cases value direction = none ↔
      lengthWidthHasDirectionError cases value direction = true ∨
        ∃ w₁ w₂, w₁ ∈ lengthWidthCandidates cases value direction ∧
          w₂ ∈ lengthWidthCandidates cases value direction ∧ w₁ ≠ w₂
```

### formal/lean/LengthWidthProof.lean

- Blob: `7e56f8172b5963057e53c388205b72110a3a5422`
- Namespace: `PlacementProof`
- Imports: import LengthMeasureProof
- Theorem declarations: 5

**PlacementProof.select_length_width_direction_error** — in explicit axiom allowlist

```lean
theorem select_length_width_direction_error
    (defaultWidth : Nat) (cases : List LengthWidthCase) (value : Nat)
    (h : lengthWidthHasDirectionError cases value none = true) :
    selectLengthWidth defaultWidth cases value none = none
```

**PlacementProof.select_length_width_no_candidates** — in explicit axiom allowlist

```lean
theorem select_length_width_no_candidates
    (defaultWidth : Nat) (cases : List LengthWidthCase) (value : Nat)
    (direction : Option Nat)
    (herr : lengthWidthHasDirectionError cases value direction = false)
    (hempty : lengthWidthCandidates cases value direction = []) :
    selectLengthWidth defaultWidth cases value direction = some defaultWidth
```

**PlacementProof.select_length_width_unique** — in explicit axiom allowlist

```lean
theorem select_length_width_unique
    (defaultWidth : Nat) (cases : List LengthWidthCase) (value : Nat)
    (direction : Option Nat) (w : Nat) (rest : List Nat)
    (herr : lengthWidthHasDirectionError cases value direction = false)
    (hcands : lengthWidthCandidates cases value direction = w :: rest)
    (hall : rest.all (fun x => x = w) = true) :
    selectLengthWidth defaultWidth cases value direction = some w
```

**PlacementProof.select_length_width_conflict** — in explicit axiom allowlist

```lean
theorem select_length_width_conflict
    (defaultWidth : Nat) (cases : List LengthWidthCase) (value : Nat)
    (direction : Option Nat) (w₁ w₂ : Nat)
    (herr : lengthWidthHasDirectionError cases value direction = false)
    (h₁ : w₁ ∈ lengthWidthCandidates cases value direction)
    (h₂ : w₂ ∈ lengthWidthCandidates cases value direction)
    (hne : w₁ ≠ w₂) :
    selectLengthWidth defaultWidth cases value direction = none
```

**PlacementProof.select_length_width_ok_all_candidates** — in explicit axiom allowlist

```lean
theorem select_length_width_ok_all_candidates
    (defaultWidth : Nat) (cases : List LengthWidthCase) (value : Nat)
    (direction : Option Nat) (w : Nat)
    (h : selectLengthWidth defaultWidth cases value direction = some w) :
    lengthWidthHasDirectionError cases value direction = false ∧
      ∀ x, x ∈ lengthWidthCandidates cases value direction → x = w
```

### 7.5 Modules formal/lean/LengthWidthSomeIffProof.lean through formal/lean/PlacementShiftWithinIffProof.lean

### formal/lean/LengthWidthSomeIffProof.lean

- Blob: `22cbc8908bdab2849bf7c07adb5bd24f1e76d24e`
- Namespace: `PlacementProof`
- Imports: import LengthWidthProof
- Theorem declarations: 1

**PlacementProof.select_length_width_some_iff** — in explicit axiom allowlist

```lean
theorem select_length_width_some_iff
    (defaultWidth : Nat) (cases : List LengthWidthCase)
    (value : Nat) (direction : Option Nat) (w : Nat) :
    selectLengthWidth defaultWidth cases value direction = some w ↔
      lengthWidthHasDirectionError cases value direction = false ∧
        (∀ x, x ∈ lengthWidthCandidates cases value direction → x = w) ∧
        (w = defaultWidth ∨ w ∈ lengthWidthCandidates cases value direction)
```

### formal/lean/MessageDispatchProof.lean

- Blob: `67e6a793d4460eb07659fcb91ab5afc713450dd0`
- Namespace: `PlacementProof`
- Imports: import ScopeResolutionProof
- Theorem declarations: 7

**PlacementProof.dispatch_unknown_epd** — in explicit axiom allowlist

```lean
theorem dispatch_unknown_epd
    (epd selector : Nat) (entries : List DispatchEntry)
    (h : entriesForEpd epd entries = []) :
    dispatchMessage epd selector entries = DispatchResult.unknownEpd
```

**PlacementProof.dispatch_unknown_message_type** — in explicit axiom allowlist

```lean
theorem dispatch_unknown_message_type
    (epd selector : Nat) (entries : List DispatchEntry)
    (hgroup : entriesForEpd epd entries ≠ [])
    (hselector : entriesForSelector epd selector entries = []) :
    dispatchMessage epd selector entries = DispatchResult.unknownMessageType
```

**PlacementProof.dispatch_unique** — in explicit axiom allowlist

```lean
theorem dispatch_unique
    (epd selector : Nat) (entries : List DispatchEntry) (entry : DispatchEntry)
    (h : entriesForSelector epd selector entries = [entry]) :
    dispatchMessage epd selector entries = DispatchResult.found entry.message
```

**PlacementProof.dispatch_ambiguous** — in explicit axiom allowlist

```lean
theorem dispatch_ambiguous
    (epd selector : Nat) (entries : List DispatchEntry)
    (first second : DispatchEntry) (rest : List DispatchEntry)
    (h : entriesForSelector epd selector entries = first :: second :: rest) :
    dispatchMessage epd selector entries = DispatchResult.ambiguous
```

**PlacementProof.dispatch_found_implies_group_nonempty** — in explicit axiom allowlist

```lean
theorem dispatch_found_implies_group_nonempty
    (epd selector message : Nat) (entries : List DispatchEntry)
    (h : dispatchMessage epd selector entries = DispatchResult.found message) :
    entriesForEpd epd entries ≠ []
```

**PlacementProof.dispatch_found_selector_nonempty** — in explicit axiom allowlist

```lean
theorem dispatch_found_selector_nonempty
    (epd selector message : Nat) (entries : List DispatchEntry)
    (h : dispatchMessage epd selector entries = DispatchResult.found message) :
    entriesForSelector epd selector entries ≠ []
```

**PlacementProof.dispatch_ambiguous_blocks_lookup** — in explicit axiom allowlist

```lean
theorem dispatch_ambiguous_blocks_lookup
    (epd selector : Nat) (entries : List DispatchEntry)
    (first second : DispatchEntry) (rest : List DispatchEntry)
    (h : entriesForSelector epd selector entries = first :: second :: rest) :
    dispatchMessage epd selector entries = DispatchResult.ambiguous
```

### formal/lean/MessageRejectionProof.lean

- Blob: `d831aa04becf6bf5b9084caa4626af6141b2df9a`
- Namespace: `PlacementProof`
- Imports: import ErrorBoundaryProof
- Theorem declarations: 6

**PlacementProof.decode_simple_nil** — in explicit axiom allowlist

```lean
theorem decode_simple_nil :
    decodeSimple [] = none
```

**PlacementProof.decode_simple_header_only** — in explicit axiom allowlist

```lean
theorem decode_simple_header_only (header : Nat) :
    decodeSimple [header] = some { header
```

**PlacementProof.decode_simple_truncated_payload** — in explicit axiom allowlist

```lean
theorem decode_simple_truncated_payload
    (header length : Nat) (hpositive : 0 < length) :
    decodeSimple [header, length] = none
```

**PlacementProof.decode_simple_trailing_bytes** — in explicit axiom allowlist

```lean
theorem decode_simple_trailing_bytes
    (header length : Nat) (payload : List Nat)
    (hshort : length < payload.length) :
    decodeSimple (header :: length :: payload) = none
```

**PlacementProof.decode_simple_excess_length** — in explicit axiom allowlist

```lean
theorem decode_simple_excess_length
    (header length : Nat) (payload : List Nat)
    (hover : payload.length < length) :
    decodeSimple (header :: length :: payload) = none
```

**PlacementProof.decode_simple_exact_payload** — in explicit axiom allowlist

```lean
theorem decode_simple_exact_payload
    (header length : Nat) (payload : List Nat)
    (_hbyte : length < 256) (hfit : payload.length = length) :
    decodeSimple (header :: length :: payload) =
      some { header
```

### formal/lean/MessageReverseRoundTripProof.lean

- Blob: `7f34c422d4f58c1602fa761414cbe2a3a2680135`
- Namespace: `PlacementProof`
- Imports: import MessageRoundTripProof
- Theorem declarations: 3

**PlacementProof.read_length_at_cursor** — in explicit axiom allowlist

```lean
theorem read_length_at_cursor
    (data : List Nat) (cursor width value next : Nat)
    (h : readLengthAt data cursor width = some (value, next)) :
    next = cursor + width
```

**PlacementProof.read_length_at_zero_one_value** — in explicit axiom allowlist

```lean
theorem read_length_at_zero_one_value
    (data : List Nat) (value next : Nat)
    (h : readLengthAt data 0 1 = some (value, next)) :
    value = decodeBigEndianOctets (data.take 1)
```

**PlacementProof.encode_decode_simple** — in explicit axiom allowlist

```lean
theorem encode_decode_simple
    (data : List Nat) (m : SimpleMessage)
    (hbytes : ∀ octet, octet ∈ data → octet < 256)
    (h : decodeSimple data = some m) :
    encodeSimple m = data
```

### formal/lean/MessageRoundTripProof.lean

- Blob: `88c763ff433668c068fb3c06fb74a9d8ebd87f81`
- Namespace: `PlacementProof`
- Imports: import MessageDispatchProof
- Theorem declarations: 2

**PlacementProof.encode_big_endian_one** — in explicit axiom allowlist

```lean
theorem encode_big_endian_one
    (value : Nat) (hvalue : value < 256) :
    encodeBigEndianOctets 1 value = [value]
```

**PlacementProof.decode_encode_simple** — in explicit axiom allowlist

```lean
theorem decode_encode_simple
    (m : SimpleMessage)
    (hpayload : match m.payload with
      | none => True
      | some payload => payload.length < 256) :
    decodeSimple (encodeSimple m) = some m
```

### formal/lean/OctetFieldListProof.lean

- Blob: `580b02e80738698aa076ab163d7aa5ef1b4c668b`
- Namespace: `PlacementProof`
- Imports: import LengthExactProof
- Theorem declarations: 3

**PlacementProof.encode_octet_list_eq_self** — in explicit axiom allowlist

```lean
theorem encode_octet_list_eq_self
    (values : List Nat) (hbytes : ∀ value, value ∈ values → value < 256) :
    encodeOctetList values = values
```

**PlacementProof.decode_encode_octet_fields** — in explicit axiom allowlist

```lean
theorem decode_encode_octet_fields
    (message : OctetFieldMessage)
    (hheader : message.header < 256)
    (hfields : ∀ value, value ∈ message.fields → value < 256) :
    decodeOctetFields (encodeOctetFields message) = some message
```

**PlacementProof.encode_decode_octet_fields** — in explicit axiom allowlist

```lean
theorem encode_decode_octet_fields
    (data : List Nat) (message : OctetFieldMessage)
    (hbytes : ∀ octet, octet ∈ data → octet < 256)
    (h : decodeOctetFields data = some message) :
    encodeOctetFields message = data
```

### formal/lean/OptionalFieldProof.lean

- Blob: `f6e75e008688c9cf42477eab943cc2d66ec9774b`
- Namespace: `PlacementProof`
- Imports: import RegistryConstructionProof
- Theorem declarations: 2

**PlacementProof.decode_encode_optional** — in explicit axiom allowlist

```lean
theorem decode_encode_optional
    (message : OptionalFieldMessage)
    (hheader : message.header < 256)
    (hvalue : match message.value with
      | none => True
      | some value => value < 256) :
    decodeOptional (encodeOptional message) = some message
```

**PlacementProof.encode_decode_optional** — in explicit axiom allowlist

```lean
theorem encode_decode_optional
    (data : List Nat) (message : OptionalFieldMessage)
    (hbytes : ∀ octet, octet ∈ data → octet < 256)
    (h : decodeOptional data = some message) :
    encodeOptional message = data
```

### formal/lean/PlacementCompositionProof.lean

- Blob: `fd01868d829eedb9bba2491c80fed679ee2994a0`
- Namespace: `PlacementProof`
- Imports: import LengthCountProof
- Theorem declarations: 4

**PlacementProof.shift_fields_pairwiseDisjoint** — in explicit axiom allowlist

```lean
theorem shift_fields_pairwiseDisjoint
    (offset : Nat) (fields : List FieldRange)
    (hdisjoint : PairwiseDisjoint fields) :
    PairwiseDisjoint (shiftFields offset fields)
```

**PlacementProof.covers_append_shift** — in explicit axiom allowlist

```lean
theorem covers_append_shift
    (left right : List FieldRange) (leftLength rightLength : Nat)
    (hleft : Covers left leftLength) (hright : Covers right rightLength) :
    Covers (left ++ shiftFields leftLength right) (leftLength + rightLength)
```

**PlacementProof.pairwise_disjoint_append_shift** — in explicit axiom allowlist

```lean
theorem pairwise_disjoint_append_shift
    (left right : List FieldRange) (leftLength : Nat)
    (hdisjointLeft : PairwiseDisjoint left)
    (hdisjointRight : PairwiseDisjoint right)
    (hwithinLeft : FieldsWithin left leftLength) :
    PairwiseDisjoint (left ++ shiftFields leftLength right)
```

**PlacementProof.composed_layout_unique_owner** — in explicit axiom allowlist

```lean
theorem composed_layout_unique_owner
    (left right : List FieldRange) (leftLength rightLength : Nat)
    (hcoverLeft : Covers left leftLength)
    (hcoverRight : Covers right rightLength)
    (hdisjointLeft : PairwiseDisjoint left)
    (hdisjointRight : PairwiseDisjoint right)
    (hwithinLeft : FieldsWithin left leftLength) :
    ∀ bit, bit < leftLength + rightLength →
      ∃ field, field ∈ left ++ shiftFields leftLength right ∧
        owns field bit ∧
        ∀ other, other ∈ left ++ shiftFields leftLength right →
          owns other bit → other = field
```

### formal/lean/PlacementProof.lean

- Blob: `f6892724925f829ef4613d0d367542d8f19fdb60`
- Namespace: `PlacementProof`
- Imports: import Lean.Elab.Tactic.Omega
- Theorem declarations: 38

**PlacementProof.segment_has_unique_owner** — in explicit axiom allowlist

```lean
theorem segment_has_unique_owner
    (fields : List FieldRange) (length : Nat)
    (hcover : Covers fields length)
    (hdisjoint : PairwiseDisjoint fields) :
    ∀ bit, bit < length →
      ∃ field, field ∈ fields ∧ owns field bit ∧
        ∀ other, other ∈ fields → owns other bit → other = field
```

**PlacementProof.decode_encode_field** — in explicit axiom allowlist

```lean
theorem decode_encode_field
    (width value : Nat) (hvalue : value < 2 ^ width) :
    decodeField (encodeField width value) = value
```

**PlacementProof.segment_3_2_3_round_trip** — in explicit axiom allowlist

```lean
theorem segment_3_2_3_round_trip
    (a b c : Nat)
    (hb : b < 4) (hc : c < 8) :
    unpackA (packSegment a b c) = a ∧
    unpackB (packSegment a b c) = b ∧
    unpackC (packSegment a b c) = c
```

**PlacementProof.segment_3_2_3_fits_octet** — in explicit axiom allowlist

```lean
theorem segment_3_2_3_fits_octet
    (a b c : Nat)
    (ha : a < 8) (hb : b < 4) (hc : c < 8) :
    packSegment a b c < 256
```

**PlacementProof.checked_field_encode_accepts_valid** — in explicit axiom allowlist

```lean
theorem checked_field_encode_accepts_valid
    (width value : Nat) (hvalue : value < 2 ^ width) :
    encodeFieldChecked width value = some ⟨value, hvalue⟩
```

**PlacementProof.checked_field_encode_rejects_invalid** — in explicit axiom allowlist

```lean
theorem checked_field_encode_rejects_invalid
    (width value : Nat) (hvalue : ¬ value < 2 ^ width) :
    encodeFieldChecked width value = none
```

**PlacementProof.checked_field_round_trip** — in explicit axiom allowlist

```lean
theorem checked_field_round_trip
    (width value : Nat) (hvalue : value < 2 ^ width) :
    (encodeFieldChecked width value).map Fin.val = some value
```

**PlacementProof.encode_octets_byte_bounds** — in explicit axiom allowlist

```lean
theorem encode_octets_byte_bounds (count value : Nat) :
    ∀ octet, octet ∈ encodeOctets count value → octet < 256
```

**PlacementProof.encode_octets_length** — in explicit axiom allowlist

```lean
theorem encode_octets_length (count value : Nat) :
    (encodeOctets count value).length = count
```

**PlacementProof.decode_encode_octets** — in explicit axiom allowlist

```lean
theorem decode_encode_octets
    (count value : Nat) (hvalue : value < 256 ^ count) :
    decodeOctets (encodeOctets count value) = value
```

**PlacementProof.encode_decode_octets** — in explicit axiom allowlist

```lean
theorem encode_decode_octets
    (octets : List Nat)
    (hvalid : ∀ octet, octet ∈ octets → octet < 256) :
    encodeOctets octets.length (decodeOctets octets) = octets
```

**PlacementProof.byte_array_multi_octet_round_trip** — in explicit axiom allowlist

```lean
theorem byte_array_multi_octet_round_trip
    (count value : Nat) (hvalue : value < 256 ^ count) :
    decodeOctetsByteArray count (encodeOctetsByteArray count value) =
      some value
```

**PlacementProof.decode_encode_big_endian_octets** — in explicit axiom allowlist

```lean
theorem decode_encode_big_endian_octets
    (count value : Nat) (hvalue : value < 256 ^ count) :
    decodeBigEndianOctets (encodeBigEndianOctets count value) = value
```

**PlacementProof.encode_decode_big_endian_octets** — in explicit axiom allowlist

```lean
theorem encode_decode_big_endian_octets
    (octets : List Nat)
    (hvalid : ∀ octet, octet ∈ octets → octet < 256) :
    encodeBigEndianOctets octets.length (decodeBigEndianOctets octets) =
      octets
```

**PlacementProof.decode_encode_msb_field_octets** — in explicit axiom allowlist

```lean
theorem decode_encode_msb_field_octets
    (width value : Nat) (hvalue : value < 2 ^ width) :
    decodeMSBFieldOctets width (encodeMSBFieldOctets width value) =
      some value
```

**PlacementProof.uint8_octet_list_round_trip** — not individually in explicit axiom allowlist

```lean
theorem uint8_octet_list_round_trip
    (octets : List Nat)
    (hvalid : ∀ octet, octet ∈ octets → octet < 256) :
    List.map UInt8.toNat (List.map UInt8.ofNat octets) = octets
```

**PlacementProof.byte_array_msb_field_round_trip** — in explicit axiom allowlist

```lean
theorem byte_array_msb_field_round_trip
    (width value : Nat) (hvalue : value < 2 ^ width) :
    decodeMSBFieldByteArray width (encodeMSBFieldByteArray width value) =
      some value
```

**PlacementProof.descriptor_bit_offset_inside_octet** — in explicit axiom allowlist

```lean
theorem descriptor_bit_offset_inside_octet
    (octet msb : Nat) (hoctet : 1 ≤ octet)
    (hmsb : 1 ≤ msb) (hmsb8 : msb ≤ 8) :
    descriptorBitOffset octet msb < octet * 8
```

**PlacementProof.decode_encode_msb_field_at_offset** — in explicit axiom allowlist

```lean
theorem decode_encode_msb_field_at_offset
    (octetCount start width value : Nat)
    (hfit : start + width ≤ octetCount * 8)
    (hvalue : value < 2 ^ width) :
    decodeMSBFieldAtOffsetOctets octetCount start width
      (encodeMSBFieldAtOffsetOctets octetCount start width value) =
      some value
```

**PlacementProof.byte_array_msb_field_at_offset_round_trip** — in explicit axiom allowlist

```lean
theorem byte_array_msb_field_at_offset_round_trip
    (octetCount start width value : Nat)
    (hfit : start + width ≤ octetCount * 8)
    (hvalue : value < 2 ^ width) :
    decodeMSBFieldAtOffsetByteArray octetCount start width
      (encodeMSBFieldAtOffsetByteArray octetCount start width value) =
      some value
```

**PlacementProof.descriptor_coordinate_field_round_trip** — in explicit axiom allowlist

```lean
theorem descriptor_coordinate_field_round_trip
    (octetCount octet msb width value : Nat)
    (hoctet : 1 ≤ octet) (hmsb : 1 ≤ msb) (hmsb8 : msb ≤ 8)
    (hfit :
      descriptorBitOffset octet msb + width ≤ octetCount * 8)
    (hvalue : value < 2 ^ width) :
    decodeMSBFieldAtOffsetOctets octetCount
      (descriptorBitOffset octet msb) width
      (encodeMSBFieldAtOffsetOctets octetCount
        (descriptorBitOffset octet msb) width value) = some value
```

**PlacementProof.byte_array_octet_round_trip** — in explicit axiom allowlist

```lean
theorem byte_array_octet_round_trip (wire : Fin 256) :
    decodeOctetByteArray (encodeOctetByteArray wire) = some wire.val
```

**PlacementProof.byte_array_rejects_empty** — in explicit axiom allowlist

```lean
theorem byte_array_rejects_empty :
    decodeOctetByteArray (ByteArray.mk #[]) = none
```

**PlacementProof.decode_encode_at_offset** — in explicit axiom allowlist

```lean
theorem decode_encode_at_offset
    (offset width value : Nat)
    (hvalue : value < 2 ^ width) :
    decodeAtOffset offset width (encodeAtOffset offset value) = value
```

**PlacementProof.decode_at_offset_ignores_lower_field** — in explicit axiom allowlist

```lean
theorem decode_at_offset_ignores_lower_field
    (offset width lowerOffset lowerWidth value lowerValue : Nat)
    (hvalue : value < 2 ^ width)
    (hlower : lowerValue < 2 ^ lowerWidth)
    (hdisjoint : lowerOffset + lowerWidth <= offset) :
    decodeAtOffset offset width
      (encodeAtOffset offset value +
        encodeAtOffset lowerOffset lowerValue) = value
```

**PlacementProof.decode_at_offset_ignores_width_multiple** — in explicit axiom allowlist

```lean
theorem decode_at_offset_ignores_width_multiple
    (offset width value multiple : Nat)
    (hvalue : value < 2 ^ width) :
    decodeAtOffset offset width
      (encodeAtOffset offset value +
        encodeAtOffset offset (multiple * 2 ^ width)) = value
```

**PlacementProof.decode_at_offset_ignores_higher_field** — in explicit axiom allowlist

```lean
theorem decode_at_offset_ignores_higher_field
    (offset width value higher : Nat)
    (hvalue : value < 2 ^ width) :
    decodeAtOffset offset width
      (encodeAtOffset offset value +
        encodeAtOffset (offset + width) higher) = value
```

**PlacementProof.decode_at_offset_ignores_higher_field_after_gap** — in explicit axiom allowlist

```lean
theorem decode_at_offset_ignores_higher_field_after_gap
    (offset width value higherOffset higherValue : Nat)
    (hvalue : value < 2 ^ width)
    (hdisjoint : offset + width <= higherOffset) :
    decodeAtOffset offset width
      (encodeAtOffset offset value +
        encodeAtOffset higherOffset higherValue) = value
```

**PlacementProof.packed_fields_fit_limit** — in explicit axiom allowlist

```lean
theorem packed_fields_fit_limit
    (fields : List PlacedField) (limit : Nat)
    (hpacked : PackedBelow fields limit) :
    encodePlacedFields fields < 2 ^ limit
```

**PlacementProof.decode_at_offset_ignores_bounded_lower_and_width_multiple** — in explicit axiom allowlist

```lean
theorem decode_at_offset_ignores_bounded_lower_and_width_multiple
    (offset width value lowerWire multiple : Nat)
    (hvalue : value < 2 ^ width)
    (hlower : lowerWire < 2 ^ offset) :
    decodeAtOffset offset width
      (encodeAtOffset offset value + lowerWire +
        encodeAtOffset offset (multiple * 2 ^ width)) = value
```

**PlacementProof.decode_at_offset_ignores_bounded_lower_and_higher_field** — in explicit axiom allowlist

```lean
theorem decode_at_offset_ignores_bounded_lower_and_higher_field
    (offset width value lowerWire higherOffset higherValue : Nat)
    (hvalue : value < 2 ^ width)
    (hlower : lowerWire < 2 ^ offset)
    (hdisjoint : offset + width <= higherOffset) :
    decodeAtOffset offset width
      (encodeAtOffset offset value + lowerWire +
        encodeAtOffset higherOffset higherValue) = value
```

**PlacementProof.fields_above_are_boundary_multiple** — in explicit axiom allowlist

```lean
theorem fields_above_are_boundary_multiple
    (fields : List PlacedField) (boundary : Nat)
    (habove : FieldsAbove fields boundary) :
    ∃ multiple, encodePlacedFields fields = multiple * 2 ^ boundary
```

**PlacementProof.decode_field_from_packed_sides** — in explicit axiom allowlist

```lean
theorem decode_field_from_packed_sides
    (higher lower : List PlacedField)
    (offset width value : Nat)
    (hvalue : value < 2 ^ width)
    (hlower : PackedBelow lower offset)
    (hhigher : FieldsAbove higher (offset + width)) :
    decodeAtOffset offset width
      (encodePlacedFields higher +
        encodeAtOffset offset value +
        encodePlacedFields lower) = value
```

**PlacementProof.selected_field_value_unique_of_equal_wire** — in explicit axiom allowlist

```lean
theorem selected_field_value_unique_of_equal_wire
    (higherA higherB lowerA lowerB : List PlacedField)
    (offset width valueA valueB : Nat)
    (hvalueA : valueA < 2 ^ width)
    (hvalueB : valueB < 2 ^ width)
    (hlowerA : PackedBelow lowerA offset)
    (hlowerB : PackedBelow lowerB offset)
    (hhigherA : FieldsAbove higherA (offset + width))
    (hhigherB : FieldsAbove higherB (offset + width))
    (hwire :
      encodePlacedFields higherA +
        encodeAtOffset offset valueA +
        encodePlacedFields lowerA =
      encodePlacedFields higherB +
        encodeAtOffset offset valueB +
        encodePlacedFields lowerB) :
    valueA = valueB
```

**PlacementProof.packed_layout_values_unique** — in explicit axiom allowlist

```lean
theorem packed_layout_values_unique
    (left right : List PlacedField) (limit : Nat)
    (hlayout : SameFieldLayout left right)
    (hleft : PackedBelow left limit)
    (hright : PackedBelow right limit)
    (hwire : encodePlacedFields left = encodePlacedFields right) :
    left.map PlacedField.value = right.map PlacedField.value
```

**PlacementProof.segment_3_2_3_injective** — in explicit axiom allowlist

```lean
theorem segment_3_2_3_injective
    (a₁ b₁ c₁ a₂ b₂ c₂ : Nat)
    (hb₁ : b₁ < 4) (hc₁ : c₁ < 8)
    (hb₂ : b₂ < 4) (hc₂ : c₂ < 8)
    (heq : packSegment a₁ b₁ c₁ = packSegment a₂ b₂ c₂) :
    a₁ = a₂ ∧ b₁ = b₂ ∧ c₁ = c₂
```

**PlacementProof.segment_3_2_3_decode_bounds** — in explicit axiom allowlist

```lean
theorem segment_3_2_3_decode_bounds
    (wire : Nat) (hwire : wire < 256) :
    unpackA wire < 8 ∧ unpackB wire < 4 ∧ unpackC wire < 8
```

**PlacementProof.segment_3_2_3_decode_encode** — in explicit axiom allowlist

```lean
theorem segment_3_2_3_decode_encode
    (wire : Nat) :
    packSegment (unpackA wire) (unpackB wire) (unpackC wire) = wire
```

### formal/lean/PlacementShiftAlgebraProof.lean

- Blob: `eb6cd4ed04f4155907e90b69270712f31562d123`
- Namespace: `PlacementProof`
- Imports: import PlacementCompositionProof
- Theorem declarations: 2

**PlacementProof.shiftFields_shiftFields** — in explicit axiom allowlist

```lean
theorem shiftFields_shiftFields (a b : Nat) (fields : List FieldRange) :
    shiftFields a (shiftFields b fields) = shiftFields (a + b) fields
```

**PlacementProof.shiftFields_zero** — in explicit axiom allowlist

```lean
theorem shiftFields_zero (fields : List FieldRange) :
    shiftFields 0 fields = fields
```

### formal/lean/PlacementShiftDisjointIffProof.lean

- Blob: `a985651ddd389edb5b6acc98aaaa441a9cf3fef5`
- Namespace: `PlacementProof`
- Imports: import PlacementShiftWithinIffProof
- Theorem declarations: 1

**PlacementProof.shift_fields_pairwiseDisjoint_iff** — in explicit axiom allowlist

```lean
theorem shift_fields_pairwiseDisjoint_iff
    (offset : Nat) (fields : List FieldRange) :
    PairwiseDisjoint (shiftFields offset fields) ↔
      PairwiseDisjoint fields
```

### formal/lean/PlacementShiftMembershipProof.lean

- Blob: `5ff2788aad618340c9f3adcde8cd91c53450d209`
- Namespace: `PlacementProof`
- Imports: import PlacementShiftStructureProof
- Theorem declarations: 1

**PlacementProof.shiftFields_mem_iff** — in explicit axiom allowlist

```lean
theorem shiftFields_mem_iff (offset : Nat) (fields : List FieldRange)
    (field : FieldRange) :
    field ∈ shiftFields offset fields ↔
      ∃ source, source ∈ fields ∧
        field = ⟨offset + source.start, source.width⟩
```

### formal/lean/PlacementShiftStructureProof.lean

- Blob: `bbda19fd49f70447d7fdf0f44a01cb1ce4df9c0f`
- Namespace: `PlacementProof`
- Imports: import PlacementShiftAlgebraProof
- Theorem declarations: 2

**PlacementProof.shiftFields_append** — in explicit axiom allowlist

```lean
theorem shiftFields_append (offset : Nat) (left right : List FieldRange) :
    shiftFields offset (left ++ right) =
      shiftFields offset left ++ shiftFields offset right
```

**PlacementProof.shiftFields_length** — in explicit axiom allowlist

```lean
theorem shiftFields_length (offset : Nat) (fields : List FieldRange) :
    (shiftFields offset fields).length = fields.length
```

### formal/lean/PlacementShiftWithinIffProof.lean

- Blob: `3ead4ac33dfbd46f9abf664ea085483b00f01f1f`
- Namespace: `PlacementProof`
- Imports: import PlacementShiftWithinProof
- Theorem declarations: 1

**PlacementProof.shiftFields_fieldsWithin_iff** — in explicit axiom allowlist

```lean
theorem shiftFields_fieldsWithin_iff (offset length : Nat)
    (fields : List FieldRange) :
    FieldsWithin (shiftFields offset fields) (offset + length) ↔
      FieldsWithin fields length
```

### 7.6 Modules formal/lean/PlacementShiftWithinProof.lean through formal/lean/RegistryValidationProof.lean

### formal/lean/PlacementShiftWithinProof.lean

- Blob: `77c72c070e40ddb8f54a53ce919bf0cf89959548`
- Namespace: `PlacementProof`
- Imports: import PlacementShiftMembershipProof
- Theorem declarations: 1

**PlacementProof.shiftFields_fieldsWithin** — in explicit axiom allowlist

```lean
theorem shiftFields_fieldsWithin (offset length : Nat) (fields : List FieldRange)
    (h : FieldsWithin fields length) :
    FieldsWithin (shiftFields offset fields) (offset + length)
```

### formal/lean/PlacementValidationProof.lean

- Blob: `909de54a44b8b3c70cd1616cb6e68e03d2e5759d`
- Namespace: `PlacementProof`
- Imports: import MessageRejectionProof
- Theorem declarations: 8

**PlacementProof.check_contiguous_ordered** — in explicit axiom allowlist

```lean
theorem check_contiguous_ordered
    (cursor : Nat) (fields : List FieldRange) (length : Nat)
    (h : checkContiguous cursor fields = some length) :
    FieldsOrdered cursor fields
```

**PlacementProof.check_contiguous_length_ge** — in explicit axiom allowlist

```lean
theorem check_contiguous_length_ge
    (cursor : Nat) (fields : List FieldRange) (length : Nat)
    (h : checkContiguous cursor fields = some length) :
    cursor ≤ length
```

**PlacementProof.fields_ordered_member_start_ge** — in explicit axiom allowlist

```lean
theorem fields_ordered_member_start_ge
    (cursor : Nat) (fields : List FieldRange)
    (h : FieldsOrdered cursor fields) :
    ∀ field, field ∈ fields → cursor ≤ field.start
```

**PlacementProof.fields_ordered_disjoint** — in explicit axiom allowlist

```lean
theorem fields_ordered_disjoint
    (cursor : Nat) (fields : List FieldRange)
    (h : FieldsOrdered cursor fields) :
    PairwiseDisjoint fields
```

**PlacementProof.check_contiguous_covers** — in explicit axiom allowlist

```lean
theorem check_contiguous_covers
    (cursor : Nat) (fields : List FieldRange) (length : Nat)
    (h : checkContiguous cursor fields = some length) :
    CoversInterval fields cursor length
```

**PlacementProof.check_contiguous_accepts_sound** — in explicit axiom allowlist

```lean
theorem check_contiguous_accepts_sound
    (fields : List FieldRange) (length : Nat)
    (h : checkContiguous 0 fields = some length) :
    Covers fields length ∧ PairwiseDisjoint fields
```

**PlacementProof.check_contiguous_unique_owner** — in explicit axiom allowlist

```lean
theorem check_contiguous_unique_owner
    (fields : List FieldRange) (length : Nat)
    (h : checkContiguous 0 fields = some length) :
    ∀ bit, bit < length →
      ∃ field, field ∈ fields ∧ owns field bit ∧
        ∀ other, other ∈ fields → owns other bit → other = field
```

**PlacementProof.check_contiguous_rejects_gap** — in explicit axiom allowlist

```lean
theorem check_contiguous_rejects_gap
    (cursor : Nat) (head : FieldRange) (rest : List FieldRange)
    (hne : head.start ≠ cursor) :
    checkContiguous cursor (head :: rest) = none
```

### formal/lean/ReadinessAggregationProof.lean

- Blob: `c07f6fe316167d253af2232ef8e74ed22bfddbc5`
- Namespace: `PlacementProof`
- Imports: import OptionalFieldProof
- Theorem declarations: 4

**PlacementProof.classify_rules_nil** — in explicit axiom allowlist

```lean
theorem classify_rules_nil :
    classifyRules [] = PresenceReadiness.ready
```

**PlacementProof.classify_rules_not_ready_of_mem** — in explicit axiom allowlist

```lean
theorem classify_rules_not_ready_of_mem
    (rules : List PresenceRule) (rule : PresenceRule)
    (hmem : rule ∈ rules)
    (hstatus : ruleReadiness rule = PresenceReadiness.notReady) :
    classifyRules rules = PresenceReadiness.notReady
```

**PlacementProof.classify_rules_not_ready_origin** — in explicit axiom allowlist

```lean
theorem classify_rules_not_ready_origin
    (rules : List PresenceRule)
    (h : classifyRules rules = PresenceReadiness.notReady) :
    ∃ rule, rule ∈ rules ∧ ruleReadiness rule = PresenceReadiness.notReady
```

**PlacementProof.classify_rules_unknown_of_no_not_ready** — in explicit axiom allowlist

```lean
theorem classify_rules_unknown_of_no_not_ready
    (rules : List PresenceRule)
    (hnonot : ∀ rule, rule ∈ rules → ruleReadiness rule ≠ PresenceReadiness.notReady)
    (hunknown : ∃ rule, rule ∈ rules ∧ ruleReadiness rule = PresenceReadiness.unknown) :
    classifyRules rules = PresenceReadiness.unknown
```

### formal/lean/ReadinessClassificationProof.lean

- Blob: `693124f37c6ef14e0b1a38711fb8f661d779033d`
- Namespace: `PlacementProof`
- Imports: import TwoFieldRoundTripProof
- Theorem declarations: 6

**PlacementProof.classify_presence_unknown_of_check_none** — in explicit axiom allowlist

```lean
theorem classify_presence_unknown_of_check_none
    (relation : PresenceRelation) (expr : Option Bool) (present : Bool)
    (h : checkPresence relation expr present = none) :
    classifyPresence relation expr present = PresenceReadiness.unknown
```

**PlacementProof.classify_presence_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_ready_iff
    (relation : PresenceRelation) (expr : Option Bool) (present : Bool) :
    classifyPresence relation expr present = PresenceReadiness.ready ↔
      checkPresence relation expr present = some true
```

**PlacementProof.classify_presence_not_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_not_ready_iff
    (relation : PresenceRelation) (expr : Option Bool) (present : Bool) :
    classifyPresence relation expr present = PresenceReadiness.notReady ↔
      checkPresence relation expr present = some false
```

**PlacementProof.classify_presence_unknown_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_unknown_iff
    (relation : PresenceRelation) (expr : Option Bool) (present : Bool) :
    classifyPresence relation expr present = PresenceReadiness.unknown ↔
      checkPresence relation expr present = none
```

**PlacementProof.classify_presence_unknown_condition** — in explicit axiom allowlist

```lean
theorem classify_presence_unknown_condition
    (relation : PresenceRelation) (present : Bool) :
    classifyPresence relation none present = PresenceReadiness.unknown
```

**PlacementProof.classify_presence_biconditional_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_biconditional_ready_iff
    (expr present : Bool) :
    classifyPresence PresenceRelation.biconditional (some expr) present =
        PresenceReadiness.ready ↔
      present = expr
```

### formal/lean/ReadinessNotReadyProof.lean

- Blob: `e14a3758db658e6b5936f425e06119a9386768e1`
- Namespace: `PlacementProof`
- Imports: import ReadinessRelationProof
- Theorem declarations: 3

**PlacementProof.classify_presence_necessary_only_present_not_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_necessary_only_present_not_ready_iff
    (expr : Bool) :
    classifyPresence PresenceRelation.necessaryOnly (some expr) true =
        PresenceReadiness.notReady ↔
      expr = false
```

**PlacementProof.classify_presence_sufficient_only_true_not_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_sufficient_only_true_not_ready_iff
    (present : Bool) :
    classifyPresence PresenceRelation.sufficientOnly (some true) present =
        PresenceReadiness.notReady ↔
      present = false
```

**PlacementProof.classify_presence_biconditional_not_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_biconditional_not_ready_iff
    (expr present : Bool) :
    classifyPresence PresenceRelation.biconditional (some expr) present =
        PresenceReadiness.notReady ↔
      present ≠ expr
```

### formal/lean/ReadinessOutcomeIffProof.lean

- Blob: `fa44d96738cf84db74959e1144b7867ea4b7ed9c`
- Namespace: `PlacementProof`
- Imports: import ReadinessReadyIffProof
- Theorem declarations: 2

**PlacementProof.classify_rules_not_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_rules_not_ready_iff (rules : List PresenceRule) :
    classifyRules rules = PresenceReadiness.notReady ↔
      ∃ rule, rule ∈ rules ∧ ruleReadiness rule = PresenceReadiness.notReady
```

**PlacementProof.classify_rules_unknown_iff** — in explicit axiom allowlist

```lean
theorem classify_rules_unknown_iff (rules : List PresenceRule) :
    classifyRules rules = PresenceReadiness.unknown ↔
      (∀ rule, rule ∈ rules → ruleReadiness rule ≠ PresenceReadiness.notReady) ∧
        ∃ rule, rule ∈ rules ∧ ruleReadiness rule = PresenceReadiness.unknown
```

### formal/lean/ReadinessReadyIffProof.lean

- Blob: `9d25f547d372f6765854fe7d4c84650bf5437a09`
- Namespace: `PlacementProof`
- Imports: import ReadinessAggregationProof
- Theorem declarations: 1

**PlacementProof.classify_rules_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_rules_ready_iff
    (rules : List PresenceRule) :
    classifyRules rules = PresenceReadiness.ready ↔
      ∀ rule, rule ∈ rules → ruleReadiness rule = PresenceReadiness.ready
```

### formal/lean/ReadinessReadyNoUnknownProof.lean

- Blob: `edc43db0db8294c8087e2045fbaeeb9fe1361e15`
- Namespace: `PlacementProof`
- Imports: import ReadinessOutcomeIffProof
- Theorem declarations: 1

**PlacementProof.classify_rules_ready_iff_no_not_ready_no_unknown** — in explicit axiom allowlist

```lean
theorem classify_rules_ready_iff_no_not_ready_no_unknown
    (rules : List PresenceRule) :
    classifyRules rules = PresenceReadiness.ready ↔
      (∀ rule, rule ∈ rules → ruleReadiness rule ≠ PresenceReadiness.notReady) ∧
        (∀ rule, rule ∈ rules → ruleReadiness rule ≠ PresenceReadiness.unknown)
```

### formal/lean/ReadinessRelationProof.lean

- Blob: `9abfba808a6dd222434fa92c4850707a79768ebf`
- Namespace: `PlacementProof`
- Imports: import ReadinessClassificationProof
- Theorem declarations: 4

**PlacementProof.classify_presence_necessary_only_absent** — in explicit axiom allowlist

```lean
theorem classify_presence_necessary_only_absent
    (expr : Bool) :
    classifyPresence PresenceRelation.necessaryOnly (some expr) false =
      PresenceReadiness.ready
```

**PlacementProof.classify_presence_necessary_only_present_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_necessary_only_present_ready_iff
    (expr : Bool) :
    classifyPresence PresenceRelation.necessaryOnly (some expr) true =
        PresenceReadiness.ready ↔
      expr = true
```

**PlacementProof.classify_presence_sufficient_only_true_ready_iff** — in explicit axiom allowlist

```lean
theorem classify_presence_sufficient_only_true_ready_iff
    (present : Bool) :
    classifyPresence PresenceRelation.sufficientOnly (some true) present =
        PresenceReadiness.ready ↔
      present = true
```

**PlacementProof.classify_presence_sufficient_only_false_optional** — in explicit axiom allowlist

```lean
theorem classify_presence_sufficient_only_false_optional
    (present : Bool) :
    classifyPresence PresenceRelation.sufficientOnly (some false) present =
      PresenceReadiness.ready
```

### formal/lean/RegistryBuildDispatchProof.lean

- Blob: `df1935ceff25153ccf3be38031d62a7844806188`
- Namespace: `PlacementProof`
- Imports: import RegistryConstructionProof, import RegistryDispatchProof
- Theorem declarations: 1

**PlacementProof.build_registry_dispatch_wire_consistent** — in explicit axiom allowlist

```lean
theorem build_registry_dispatch_wire_consistent
    (entries built : List DispatchEntry)
    (hbuilt : buildRegistry entries = some built)
    (data : List Nat) (epd selector message : Nat)
    (hfound : dispatchMessage epd selector built = DispatchResult.found message)
    (hwire : ∀ offset, groupSelectorOffset epd built = some offset →
      readSelectorAt data offset = some selector) :
    ∃ (offset : Nat) (entry : DispatchEntry),
      groupSelectorOffset epd built = some offset ∧
        readSelectorAt data offset = some selector ∧
        entry.selectorOffset = offset ∧
        entry.messageType = selector ∧
        entry.message = message
```

### formal/lean/RegistryCheckerProof.lean

- Blob: `1140cb028847dfd2682d7b31324631d71fc78cc6`
- Namespace: `PlacementProof`
- Imports: import ReadinessClassificationProof
- Theorem declarations: 5

**PlacementProof.has_group_offset_iff** — in explicit axiom allowlist

```lean
theorem has_group_offset_iff
    (epd : Nat) (entries : List DispatchEntry) :
    hasGroupOffset epd entries = true ↔ groupSelectorOffset epd entries ≠ none
```

**PlacementProof.check_registry_sound** — in explicit axiom allowlist

```lean
theorem check_registry_sound
    (entries : List DispatchEntry) (h : checkRegistry entries = true) :
    RegistryWellFormed entries
```

**PlacementProof.check_registry_complete** — in explicit axiom allowlist

```lean
theorem check_registry_complete
    (entries : List DispatchEntry) (hwell : RegistryWellFormed entries) :
    checkRegistry entries = true
```

**PlacementProof.check_registry_iff_well_formed** — in explicit axiom allowlist

```lean
theorem check_registry_iff_well_formed (entries : List DispatchEntry) :
    checkRegistry entries = true ↔ RegistryWellFormed entries
```

**PlacementProof.check_registry_empty** — in explicit axiom allowlist

```lean
theorem check_registry_empty :
    checkRegistry [] = true
```

### formal/lean/RegistryConstructionProof.lean

- Blob: `a52db7bd6e0b2fb9127db846763644fdeb0e34c1`
- Namespace: `PlacementProof`
- Imports: import OctetFieldListProof
- Theorem declarations: 4

**PlacementProof.build_registry_sound** — in explicit axiom allowlist

```lean
theorem build_registry_sound
    (entries result : List DispatchEntry)
    (h : buildRegistry entries = some result) :
    result = entries ∧ RegistryWellFormed entries
```

**PlacementProof.build_registry_complete** — in explicit axiom allowlist

```lean
theorem build_registry_complete
    (entries : List DispatchEntry) (hwell : RegistryWellFormed entries) :
    buildRegistry entries = some entries
```

**PlacementProof.build_registry_some_iff** — in explicit axiom allowlist

```lean
theorem build_registry_some_iff
    (entries : List DispatchEntry) :
    buildRegistry entries = some entries ↔ RegistryWellFormed entries
```

**PlacementProof.build_registry_none_iff** — in explicit axiom allowlist

```lean
theorem build_registry_none_iff
    (entries : List DispatchEntry) :
    buildRegistry entries = none ↔ ¬ RegistryWellFormed entries
```

### formal/lean/RegistryDispatchProof.lean

- Blob: `0a79f35383859a91f39a1d4494e9f66fb12a4de4`
- Namespace: `PlacementProof`
- Imports: import ReadinessAggregationProof
- Theorem declarations: 1

**PlacementProof.registry_dispatch_wire_consistent** — in explicit axiom allowlist

```lean
theorem registry_dispatch_wire_consistent
    (entries : List DispatchEntry) (hwell : RegistryWellFormed entries)
    (data : List Nat) (epd selector message : Nat)
    (hfound : dispatchMessage epd selector entries = DispatchResult.found message)
    (hwire : ∀ offset, groupSelectorOffset epd entries = some offset →
      readSelectorAt data offset = some selector) :
    ∃ (offset : Nat) (entry : DispatchEntry),
      groupSelectorOffset epd entries = some offset ∧
        readSelectorAt data offset = some selector ∧
        entry.selectorOffset = offset ∧
        entry.messageType = selector ∧
        entry.message = message
```

### formal/lean/RegistryValidationProof.lean

- Blob: `b687ee1f4fcbd7284920389fd7e720fa2c3d02ac`
- Namespace: `PlacementProof`
- Imports: import HeaderSelectorProof, import ErrorPropagationProof
- Theorem declarations: 6

**PlacementProof.registry_well_formed_empty** — in explicit axiom allowlist

```lean
theorem registry_well_formed_empty :
    RegistryWellFormed []
```

**PlacementProof.registry_well_formed_selector_at_most_one** — in explicit axiom allowlist

```lean
theorem registry_well_formed_selector_at_most_one
    (entries : List DispatchEntry) (hwell : RegistryWellFormed entries)
    (epd selector : Nat) :
    (entriesForSelector epd selector entries).length ≤ 1
```

**PlacementProof.registry_well_formed_not_ambiguous** — in explicit axiom allowlist

```lean
theorem registry_well_formed_not_ambiguous
    (entries : List DispatchEntry) (hwell : RegistryWellFormed entries)
    (epd selector : Nat) :
    dispatchMessage epd selector entries ≠ DispatchResult.ambiguous
```

**PlacementProof.registry_well_formed_group_offset_exists** — in explicit axiom allowlist

```lean
theorem registry_well_formed_group_offset_exists
    (entries : List DispatchEntry) (hwell : RegistryWellFormed entries)
    (epd : Nat) (hgroup : entriesForEpd epd entries ≠ []) :
    ∃ offset, groupSelectorOffset epd entries = some offset
```

**PlacementProof.registry_well_formed_selector_unique** — in explicit axiom allowlist

```lean
theorem registry_well_formed_selector_unique
    (entries : List DispatchEntry) (hwell : RegistryWellFormed entries)
    (epd selector : Nat) (left right : DispatchEntry)
    (hleft : left ∈ entriesForSelector epd selector entries)
    (hright : right ∈ entriesForSelector epd selector entries) :
    left = right
```

**PlacementProof.registry_well_formed_dispatch_offset** — in explicit axiom allowlist

```lean
theorem registry_well_formed_dispatch_offset
    (entries : List DispatchEntry) (hwell : RegistryWellFormed entries)
    (epd selector message : Nat)
    (hfound : dispatchMessage epd selector entries = DispatchResult.found message) :
    ∃ (offset : Nat) (entry : DispatchEntry), groupSelectorOffset epd entries = some offset ∧
      entry.selectorOffset = offset ∧ entry.message = message
```

### 7.7 Modules formal/lean/ScopeResolutionProof.lean through formal/lean/lakefile.lean

### formal/lean/ScopeResolutionProof.lean

- Blob: `d8e09af0792541ddbbc8a016f1dcf4d110174d66`
- Namespace: `PlacementProof`
- Imports: import ConditionPresenceProof
- Theorem declarations: 11

**PlacementProof.lookup_scope_missing** — in explicit axiom allowlist

```lean
theorem lookup_scope_missing
    (name : Nat) (scope : Scope)
    (h : scopeMatches name scope = []) :
    lookupInScope name scope = Resolution.missing
```

**PlacementProof.lookup_scope_unique** — in explicit axiom allowlist

```lean
theorem lookup_scope_unique
    (name : Nat) (scope : Scope) (binding : Binding)
    (h : scopeMatches name scope = [binding]) :
    lookupInScope name scope = Resolution.found binding.value
```

**PlacementProof.lookup_scope_ambiguous** — in explicit axiom allowlist

```lean
theorem lookup_scope_ambiguous
    (name : Nat) (scope : Scope)
    (first second : Binding) (rest : List Binding)
    (h : scopeMatches name scope = first :: second :: rest) :
    lookupInScope name scope = Resolution.ambiguous
```

**PlacementProof.resolve_nearest_empty** — in explicit axiom allowlist

```lean
theorem resolve_nearest_empty (name : Nat) :
    resolveNearest name [] = Resolution.missing
```

**PlacementProof.resolve_nearest_first_found** — in explicit axiom allowlist

```lean
theorem resolve_nearest_first_found
    (name : Nat) (inner : Scope) (outer : ScopeStack) (value : Nat)
    (h : lookupInScope name inner = Resolution.found value) :
    resolveNearest name (inner :: outer) = Resolution.found value
```

**PlacementProof.resolve_nearest_first_ambiguous** — in explicit axiom allowlist

```lean
theorem resolve_nearest_first_ambiguous
    (name : Nat) (inner : Scope) (outer : ScopeStack)
    (h : lookupInScope name inner = Resolution.ambiguous) :
    resolveNearest name (inner :: outer) = Resolution.ambiguous
```

**PlacementProof.resolve_nearest_first_missing** — in explicit axiom allowlist

```lean
theorem resolve_nearest_first_missing
    (name : Nat) (inner : Scope) (outer : ScopeStack)
    (h : lookupInScope name inner = Resolution.missing) :
    resolveNearest name (inner :: outer) = resolveNearest name outer
```

**PlacementProof.resolve_nearest_shadows_outer** — in explicit axiom allowlist

```lean
theorem resolve_nearest_shadows_outer
    (name : Nat) (inner : Scope) (outer : ScopeStack) (value : Nat)
    (h : lookupInScope name inner = Resolution.found value) :
    resolveNearest name (inner :: outer) = Resolution.found value
```

**PlacementProof.resolve_nearest_outer_fallback** — in explicit axiom allowlist

```lean
theorem resolve_nearest_outer_fallback
    (name : Nat) (inner : Scope) (outer : ScopeStack) (value : Nat)
    (hmissing : lookupInScope name inner = Resolution.missing)
    (houter : resolveNearest name outer = Resolution.found value) :
    resolveNearest name (inner :: outer) = Resolution.found value
```

**PlacementProof.resolve_nearest_ambiguous_blocks_outer** — in explicit axiom allowlist

```lean
theorem resolve_nearest_ambiguous_blocks_outer
    (name : Nat) (inner : Scope) (outer : ScopeStack) (value : Nat)
    (hambiguous : lookupInScope name inner = Resolution.ambiguous)
    (_houter : resolveNearest name outer = Resolution.found value) :
    resolveNearest name (inner :: outer) = Resolution.ambiguous
```

**PlacementProof.resolve_nearest_missing_of_all_missing** — in explicit axiom allowlist

```lean
theorem resolve_nearest_missing_of_all_missing
    (name : Nat) (stack : ScopeStack)
    (h : ∀ scope, scope ∈ stack → lookupInScope name scope = Resolution.missing) :
    resolveNearest name stack = Resolution.missing
```

### formal/lean/SharedBufferProof.lean

- Blob: `21b18b7b492b96779175e0a2e893719a3060d7b1`
- Namespace: `PlacementProof`
- Imports: import PlacementProof
- Theorem declarations: 4

**PlacementProof.byte_array_composed_segment_round_trip** — in explicit axiom allowlist

```lean
theorem byte_array_composed_segment_round_trip
    (octetCount : Nat) (fields : List PlacedField)
    (hfit : encodePlacedFields fields < 256 ^ octetCount) :
    decodePlacedFieldsByteArray octetCount
      (encodePlacedFieldsByteArray octetCount fields) =
      some (encodePlacedFields fields)
```

**PlacementProof.encode_placed_fields_split** — in explicit axiom allowlist

```lean
theorem encode_placed_fields_split
    (higher lower : List PlacedField) (offset width value : Nat) :
    encodePlacedFields
      (higher ++ ({ offset
```

**PlacementProof.byte_array_composed_field_round_trip** — in explicit axiom allowlist

```lean
theorem byte_array_composed_field_round_trip
    (octetCount : Nat) (higher lower : List PlacedField)
    (offset width value : Nat)
    (hvalue : value < 2 ^ width)
    (hlower : PackedBelow lower offset)
    (hhigher : FieldsAbove higher (offset + width))
    (hfieldFits : offset + width ≤ octetCount * 8)
    (hwireFits :
      encodePlacedFields higher + encodeAtOffset offset value +
        encodePlacedFields lower < 256 ^ octetCount) :
    decodePlacedFieldByteArray octetCount offset width
      (encodePlacedFieldsByteArray octetCount
        (higher ++ ({ offset
```

**PlacementProof.descriptor_lsb_offset_fits** — in explicit axiom allowlist

```lean
theorem descriptor_lsb_offset_fits
    (octetCount octet msb width : Nat)
    (hfit : descriptorBitOffset octet msb + width ≤ octetCount * 8) :
    descriptorLsbOffset octetCount octet msb width + width ≤
      octetCount * 8
```

### formal/lean/SliceWithinIffProof.lean

- Blob: `093de1f80794c6949ecc1a09318e03ee1b720c44`
- Namespace: `PlacementProof`
- Imports: import ErrorBoundaryProof
- Theorem declarations: 2

**PlacementProof.slice_within_some_iff** — in explicit axiom allowlist

```lean
theorem slice_within_some_iff
    (data : List Nat) (offset length : Nat) (result : List Nat) :
    sliceWithin data offset length = some result ↔
      offset + length ≤ data.length ∧
        result = (data.drop offset).take length
```

**PlacementProof.slice_within_none_iff** — in explicit axiom allowlist

```lean
theorem slice_within_none_iff
    (data : List Nat) (offset length : Nat) :
    sliceWithin data offset length = none ↔
      data.length < offset + length
```

### formal/lean/TwoFieldRoundTripProof.lean

- Blob: `5282899710b7b5320f97786264bb24605b0e07f7`
- Namespace: `PlacementProof`
- Imports: import PlacementCompositionProof
- Theorem declarations: 3

**PlacementProof.decode_encode_two_field** — in explicit axiom allowlist

```lean
theorem decode_encode_two_field
    (message : TwoFieldMessage)
    (hheader : message.header < 256)
    (hfirst : message.first < 256)
    (hsecond : message.second < 256) :
    decodeTwoField (encodeTwoField message) = some message
```

**PlacementProof.encode_decode_two_field** — in explicit axiom allowlist

```lean
theorem encode_decode_two_field
    (data : List Nat) (message : TwoFieldMessage)
    (hbytes : ∀ octet, octet ∈ data → octet < 256)
    (h : decodeTwoField data = some message) :
    encodeTwoField message = data
```

**PlacementProof.encode_two_field_length** — in explicit axiom allowlist

```lean
theorem encode_two_field_length
    (message : TwoFieldMessage)
    (hheader : message.header < 256)
    (hfirst : message.first < 256)
    (hsecond : message.second < 256) :
    (encodeTwoField message).length = 3
```

### formal/lean/lakefile.lean

- Blob: `a85a15b4217f401c55974d20b95a179443c76f06`
- Namespace: `root`
- Imports: import Lake
- Theorem declarations: 0



## 8. Exact-head CI evidence

The consolidated NAS commit `e87ce8adf53550152b2f3858e69aecd599a373fd` was independently queried through GitHub Actions:
- Formal Placement Proofs run [51928956242](https://github.com/odango-chan/nas-codec/actions/runs/51928956242): completed SUCCESS; job `lean-proof` SUCCESS.
- Go run [51928956250](https://github.com/odango-chan/nas-codec/actions/runs/51928956250): completed SUCCESS; job `test` SUCCESS.

These runs validate the exact NAS consolidation commit. They do not validate the separate Jiesheng documentation branch, nor do they upgrade local model theorems to whole-Codec or Rust refinement proofs.
