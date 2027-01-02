"""Build in a fresh directory. Audit every explicit theorem, including helpers."""
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent
MODULES = ["NasReuse", "Declarations", "Wire", "Frames", "Layout", "SourceDecl", "Primitive", "Regions", "Octets", "OptionGroups", "Sequences", "Coordinates", "Masks", "Receive", "Edges", "Atomic", "Catalogue", "Residuals", "Imports", "Assertions", "Budget", "Types", "Counted", "Marker", "Prefixes", "Returns", "Scheduled", "Expansion", "BitSlice", "SliceStep", "Lexical", "Occurrences", "Decision", "Inverse", "ByteSpan", "Recovery", "Forward", "Exhaustion", "Spellings", "Projection", "Headers", "Mapped", "Reserve", "NasPresence", "Guards", "Extents", "Delegate", "Lifting", "Feasibility", "Causal", "ScalarOrder", "Root", "Partitions", "Lookahead", "Scalars", "Matches", "Project", "Pairs", "RoundTrip", "Publication", "Evidence", "CausalContract", "Visits", "Witnesses", "Separation", "Conditional", "Derivation", "Downward", "Exits", "Transaction", "Dynamic", "Ranges", "Anchors", "Metered", "Associations", "Handoff", "Relations", "ScalarCycle", "Funding", "Adjacent", "Basis", "GroupMask", "Templates", "Diagnosis", "Programs", "ObjectRows", "Codebooks", "Objects", "Continuation", "ContinuationContract", "Coverage", "SizeUnits", "Structure", "Vocabulary", "OptionTrees", "Access", "WireLedger", "Retention", "Receivers", "Names", "BasisCases", "TextLookup", "Denotation", "CoveredHandoff", "Operands", "Messages", "EndLoop", "OperatorTypes", "Expressions", "WireCycles", "PrimitiveOptions", "Printable", "ProbeLoop", "Interfaces", "FrameRules", "Aliases", "ListOptions", "TreeWidths", "TreeFields", "ImportRanks", "GuardRules", "MaskMatch", "Dispatch", "InstanceReads", "Emission", "FieldRun", "Dotted", "Envelope", "SharedWord", "DeriveRules", "Decomposition", "LayoutRules", "TypedBody", "Trailers", "Members", "NativeFields", "TableKeys", "KeyConstants", "ChoiceSources", "RowOptions", "GroupRun", "CheckedWire", "Nesting", "MappedRun", "ObjectSets", "MatchPaths", "ExitInputs", "Phases", "Blocks", "ValueBridge", "ItemSources", "MatchInputs", "SetHeaders", "ProfileOptions", "MessageSlots", "Spend", "Escrow", "ItemWrites", "Comparisons", "UseSites", "ExitTests", "DelegateRules", "ChildLease", "CheckPlans", "EnumSources", "ItemHeaders", "Inventory", "MessageRules", "Components", "SizedCopy", "FieldGate", "KeySpace", "SchemaOwners", "NestedItems", "StringGate", "Closure", "ClosureProgram", "NestedProof", "Observers", "ChoiceUse", "OrderedGroups", "LinkedSchema", "NestedReplay", "SchemaReads", "SchemaEvents", "ClosureExamples", "AuthorLegal", "ProgramSpelling", "A2Contract", "CallStack", "Outgoing", "PaidTail", "Endpoint", "CallWire", "Prebind", "CallPaths", "AncestorFrames", "IndexedSites", "GuardOrigins", "BranchFacts", "ReadOrder", "IndexedRefs", "NameResolution", "Rebound", "PrivateCall", "Located", "RegistryKeys", "CallFunds", "Allowance", "Worklist", "Pending", "Checkpoint", "CallSeen", "Prepaid", "InputBudget", "RepeatCoverage", "Invocation", "InspectionOrder", "Verdict", "Following", "PairRules", "Aggregate", "MeasuredRows", "JointSizes", "C2Gate", "C2Node", "CheckedTail", "PhaseOrder", "Acquisition", "Disposition", "SelectedLength", "C2Scope", "MarkerCommit", "MatchReach", "UseControls", "MatchEval", "MatchMerge", "Supply", "OneChoice", "ExitSchedule", "ExitOwners", "FreshHosts", "PaidEmission", "ActualProbe", "ListAuthor", "ArmLists", "SealedChoice", "ConditionsV8", "RolesV8", "WireShapes", "ResidualWork", "Completions", "V8Rows", "V8Calls", "ActualSizes", "GuardExpansion", "V8Controls", "AuthorFields", "TreeBounds", "IndexedSizes", "PrivateSpan", "C2Evidence", "C2Meaning", "C2Origin", "C2Members", "C2Controls", "PrefixRun", "FrameTail", "Retransmit", "RouteExamples", "BoundRows", "ObjectAdmission", "ReadingRank", "OrderKeys", "OneExit", "Reached", "Found", "BoundaryOrder", "ProducerPaths", "PaidProbe", "ProofBind", "BoundChecks", "ActualInspect", "InspectBridge", "DescriptorReady", "ListShape", "Reject", "ReplayGate", "TreeFaults", "RootFaults", "ListBounds", "BoundExit", "ExitProbe", "BranchProof", "BoundaryPaths", "InspectedList", "CheckLink", "AuthorSource"]
REQUIRED = {"CheckLink.same", "CheckLink.linked",
            "InspectedList.inspection", "InspectedList.same", "InspectedList.refusal", "InspectedList.accounting",
            "BoundaryPaths.ordered_read",
            "BranchProof.term", "BranchProof.all_reads", "BranchProof.formula",
            "ExitProbe.excess", "ExitProbe.forbidden", "ExitProbe.rollback", "ExitProbe.wrong_source",
            "BoundExit.source", "BoundExit.rejected",
            "ListBounds.admissible", "ListBounds.product", "ListBounds.product_exact",
            "RootFaults.primitive", "RootFaults.linked", "RootFaults.exact_failure", "RootFaults.controls",
            "TreeFaults.boundary", "TreeFaults.iteration", "TreeFaults.lift", "TreeFaults.root",
            "ReplayGate.exact_error", "ReplayGate.licensed", "ReplayGate.omission", "ReplayGate.accounting",
            "Reject.next", "Reject.denied", "Reject.call", "Reject.accepted",
            "ListShape.maps", "ListShape.distinct", "ListShape.single_arm",
            "DescriptorReady.size_limit", "DescriptorReady.primitive", "DescriptorReady.generated", "DescriptorReady.compile",
            "InspectBridge.same_body", "InspectBridge.selected_eq", "InspectBridge.framed",
            "ActualInspect.failure", "ActualInspect.skip_fee", "ActualInspect.handoff", "ActualInspect.halted", "ActualInspect.recovery_control", "ActualInspect.sibling_control",
            "BoundChecks.unique", "BoundChecks.order", "BoundChecks.at_most_one", "BoundChecks.directions",
            "ProofBind.selected", "ProofBind.correct", "ProofBind.once",
            "ProofBind.classified", "ProofBind.upper",
            "ProofBind.compiled_excess", "ProofBind.together",
            "PaidProbe.split_failure", "PaidProbe.reached",
            "ProducerPaths.resolve_target", "ProducerPaths.key_exact", "ProducerPaths.owner_separation", "ProducerPaths.physical_examples",
            "BoundaryOrder.authorized", "BoundaryOrder.local_edge",
            "Found.ordinal", "Found.truth", "Found.exact_result", "Found.approved",
            "Reached.physical", "Reached.extraction", "Reached.predicate", "Reached.retained",
            "OneExit.meaning", "OneExit.once", "OneExit.failed", "OneExit.classified", "OneExit.controls",
            "OrderKeys.ordered", "OrderKeys.placed", "OrderKeys.written", "OrderKeys.cuts", "OrderKeys.controls",
            "BranchFacts.justified", "BranchFacts.control",
            "ReadingRank.strict", "ReadingRank.no_cycle", "ReadingRank.direct",
            "BoundRows.component", "BoundRows.visits", "BoundRows.funded", "BoundRows.local_check", "BoundRows.isolated", "BoundRows.supplied",
            "BoundRows.evaluated_exact", "BoundRows.executed_send_exact", "BoundRows.admitted_execution_contract",
            "BoundRows.two_paths", "BoundRows.controls",
            "ObjectAdmission.mask_fits_columns", "ObjectAdmission.mask_fits_ordinary",
            "ObjectAdmission.compile_ids_nodup", "ObjectAdmission.compileFrom_mem",
            "ObjectAdmission.compileFrom_lookup", "ObjectAdmission.compile_lookup",
            "ObjectAdmission.compileFrom_ids_lt", "ObjectAdmission.ordered_test_some",
            "ObjectAdmission.table_plan", "ObjectAdmission.ordered_plan_contract",
            "ObjectAdmission.specsOf_rows", "ObjectAdmission.specsOf_edge",
            "ObjectAdmission.specsOf_fields",
            "ObjectAdmission.specsOf_edgeOK", "ObjectAdmission.specsOf_length",
            "ObjectAdmission.specsOf_source", "ObjectAdmission.specsOf_fallback_mem",
            "ObjectAdmission.specsOf_ids_nodup",
            "ObjectAdmission.lowering_exact_owner", "ObjectAdmission.lowering_exact_frame",
            "ObjectAdmission.lowering_exact_edge", "ObjectAdmission.lowering_exact_accepts",
            "ObjectAdmission.compile_lookup_source_exact", "ObjectAdmission.fallback_source_exact",
            "ObjectAdmission.compiled_identity_resolves_source",
            "ObjectAdmission.compiled_tests_exact",
            "ObjectAdmission.compiled_send_admitted_fb",
            "ObjectAdmission.specsOf_send_admitted", "ObjectAdmission.specsOf_evaluation_contract",
            "ObjectAdmission.selector_certified", "ObjectAdmission.selector_paid",
            "ObjectAdmission.first_cons", "ObjectAdmission.first_compileFrom",
            "ObjectAdmission.find_split", "ObjectAdmission.first_compileFrom_exact",
            "ObjectAdmission.source_hits_spec", "ObjectAdmission.compiled_first_exact",
            "ObjectAdmission.compiled_first_source",
            "ObjectAdmission.compiled_first_none",
            "ObjectAdmission.compiled_lookup_source_ordered",
            "ObjectAdmission.compiled_lookup_source_none",
            "ObjectAdmission.compiled_lookup_source_fallback",
            "ObjectAdmission.entry_selected",
            "ObjectAdmission.compiled_lookup_of_entry",
            "ObjectAdmission.compiled_chosen_value", "ObjectAdmission.selector_evaluate",
            "ObjectAdmission.root_lookup",
            "ObjectAdmission.mixed_table_shape", "ObjectAdmission.mixed_table_obstruction",
            "ObjectAdmission.mixed_table_full", "ObjectAdmission.mixed_ordered_action",
            "ObjectAdmission.mixed_table_general_lowering",
            "ObjectAdmission.fallback_table_full", "ObjectAdmission.fallback_ordered_value",
            "ObjectAdmission.fallback_other_value", "ObjectAdmission.fallback_table_general_lowering",
            "ObjectAdmission.mixed_fallback_table_full",
            "ObjectAdmission.mixed_fallback_table_general_lowering",
            "ObjectAdmission.gspecsOf_rows", "ObjectAdmission.gspecsOf_fields",
            "ObjectAdmission.gcompiled_first_source", "ObjectAdmission.gcompiled_first_none",
            "ObjectAdmission.gcompiled_first_exact",
            "ObjectAdmission.gcompiled_lookup_source_ordered",
            "ObjectAdmission.gcompiled_lookup_source_none",
            "ObjectAdmission.gcompiled_lookup_source_fallback",
            "ObjectAdmission.gselector_certified", "ObjectAdmission.gselector_paid",
            "ObjectAdmission.permits_data_value",
            "ObjectAdmission.gselector_evaluate_value",
            "ObjectAdmission.gselector_evaluate_value_admitted",
            "ObjectAdmission.permits_unit_empty",
            "ObjectAdmission.gselector_evaluate_empty",
            "ObjectAdmission.gselector_evaluate_empty_admitted",
            "ObjectAdmission.gselector_unready_rejected",
            "ObjectAdmission.gselector_malformed_rejected",
            "ObjectAdmission.gselector_malformed_trace",
            "ObjectAdmission.gselector_prepare_error",
            "ObjectAdmission.gather_trace_error_of_unready",
            "ObjectAdmission.prepare_trace_error_of_unready",
            "ObjectAdmission.gather_trace_error_first",
            "ObjectAdmission.prepare_trace_error_first_value",
            "ObjectAdmission.prepare_trace_error_first_empty",
            "ObjectAdmission.gselector_malformed_run",
            "ObjectAdmission.gselector_unresolved_rejected",
            "ObjectAdmission.located_run_not_ok_of_trace_not_ok",
            "ObjectAdmission.gather_run_classified",
            "ObjectAdmission.prepare_run_classified_value",
            "ObjectAdmission.prepare_run_classified_empty",
            "ObjectAdmission.bind_run_done_error",
            "ObjectAdmission.gselector_unready_run_classified_value",
            "ObjectAdmission.gselector_unready_run_classified_empty",
            "ObjectAdmission.choose_unresolved_run_classified",
            "ObjectAdmission.bind_run_done_ok",
            "ObjectAdmission.run_classified_of_trace_ok",
            "ObjectAdmission.prepare_trace_ok_value_of_ready",
            "ObjectAdmission.request_unresolved_run_classified_value",
            "ObjectAdmission.gselector_unresolved_run_classified_value",
            "ObjectAdmission.run_classified_of_trace",
            "ObjectAdmission.gather_trace_of_ready",
            "ObjectAdmission.prepare_trace_empty_of_ready",
            "ObjectAdmission.request_unresolved_run_classified_of_trace_ok",
            "ObjectAdmission.gselector_unresolved_run_classified_empty",
            "ObjectAdmission.gather_run_error_of_budget",
            "ObjectAdmission.prepare_run_error_of_budget_value",
            "ObjectAdmission.prepare_run_error_of_budget_empty",
            "ObjectAdmission.gselector_unready_run_error_of_budget_value",
            "ObjectAdmission.gselector_unready_run_error_of_budget_empty",
            "ObjectAdmission.run_error_of_trace_of_budget",
            "ObjectAdmission.request_unresolved_trace_value",
            "ObjectAdmission.gselector_unresolved_budget_value",
            "ObjectAdmission.request_empty_trace_unavailable",
            "ObjectAdmission.request_empty_trace_inverse",
            "ObjectAdmission.gselector_unresolved_budget_empty",
            "ObjectAdmission.gather_run_error_iff_budget",
            "ObjectAdmission.prepare_run_error_iff_budget_value",
            "ObjectAdmission.prepare_run_error_iff_budget_empty",
            "ObjectAdmission.trace_bind_of_error_first",
            "ObjectAdmission.trace_bind_of_error_second",
            "ObjectAdmission.gselector_unready_budget_iff_value",
            "ObjectAdmission.gselector_unready_budget_iff_empty",
            "ObjectAdmission.run_error_of_trace_iff_budget",
            "ObjectAdmission.gselector_unresolved_budget_iff_value",
            "ObjectAdmission.gselector_unresolved_budget_iff_empty",
            "ObjectAdmission.gcompiled_admitted_full",
            "ObjectAdmission.gselector_value_outcomes",
            "ObjectAdmission.gselector_empty_outcomes",
            "ObjectAdmission.gselector_value_contract",
            "ObjectAdmission.gselector_empty_contract",
            "ObjectAdmission.gselector_value_contract_admitted",
            "ObjectAdmission.gselector_empty_contract_admitted",
            "ObjectAdmission.boundrows_evaluate_absent",
            "ObjectAdmission.gselector_chosen_admitted_value",
            "ObjectAdmission.gselector_chosen_admitted_empty",
            "ObjectAdmission.gselector_unready_run_not_ok",
            "ObjectAdmission.gselector_malformed_run_not_ok",
            "ObjectAdmission.gselector_unresolved_run_not_ok",
            "ObjectAdmission.gcompiled_chosen_admitted",
            "ObjectAdmission.gcompiled_admitted",
            "ObjectAdmission.gcompiled_lookup_of_entry", "ObjectAdmission.groot_lookup",
            "ObjectAdmission.compiled_send_admitted", "ObjectAdmission.compiled_evaluation_contract",
            "GuardOrigins.children", "GuardOrigins.equal_sound", "GuardOrigins.evidence",
            "RouteExamples.first_parent", "RouteExamples.second_parent", "RouteExamples.incoming",
            "Retransmit.emitted", "Retransmit.reissued", "Retransmit.refusal", "Retransmit.controls",
            "FrameTail.unavailable", "FrameTail.closed", "FrameTail.consumed", "FrameTail.journal", "FrameTail.child_failed", "FrameTail.denied", "FrameTail.controls",
            "PrefixRun.move_eq", "PrefixRun.sound", "PrefixRun.complete", "PrefixRun.paid",
            "C2Controls.receive", "C2Controls.send", "C2Controls.witnesses", "C2Controls.refusals", "C2Controls.parent_control",
            "C2Members.exact_run", "C2Members.compatible", "C2Members.inspect",
            "C2Origin.complete",
            "C2Meaning.complete",
            "C2Evidence.projection", "C2Evidence.connected", "C2Evidence.violation", "C2Evidence.refusal",
            "PrivateSpan.passes", "PrivateSpan.evidence", "PrivateSpan.denial", "PrivateSpan.copied",
            "IndexedSizes.trials_iff", "IndexedSizes.witness", "IndexedSizes.prune", "IndexedSizes.controls",
            "TreeBounds.integer", "TreeBounds.size",
            "AuthorFields.ordered", "AuthorFields.structural", "AuthorFields.product_gate",
            "AuthorFields.sequence_write_unique", "AuthorFields.product_exact",
            "AuthorFields.sequence_exact", "AuthorFields.product_read_exact",
            "AuthorFields.sequence_readable", "AuthorFields.product_readable",
            "AuthorFields.sequence_none_iff", "AuthorFields.product_reject_iff",
            "AuthorFields.no_direct_list_arm",
            "V8Controls.positive", "V8Controls.conflicts", "V8Controls.mutation", "V8Controls.fixed_extent", "V8Controls.position_order",
            "GuardExpansion.step", "GuardExpansion.all_steps", "GuardExpansion.visit_order", "GuardExpansion.precisely",
            "ReadOrder.earlier", "ReadOrder.no_self", "ReadOrder.no_cycle", "ReadOrder.dependency",
            "IndexedRefs.anchored_ref", "IndexedRefs.siblings_distinct",
            "NameResolution.case1_dictionary", "NameResolution.case1_lookup",
            "NameResolution.case2_shadow", "NameResolution.case3_ancestor",
            "NameResolution.case4_no_fallback", "NameResolution.case5_duplicate",
            "NameResolution.case6_reused_type", "NameResolution.case6_distinct_activation_events",
            "NameResolution.case7_sibling_and_repeat", "NameResolution.case8_ref_present",
            "NameResolution.covers_two_same_named_messages",
            "NameResolution.members_two_frames", "NameResolution.node_names",
            "NameResolution.same_token_two_field_ids", "NameResolution.token_exact",
            "NameResolution.node_name", "NameResolution.step_same_symbol_two_frames",
            "NameResolution.shared_spelling_two_slots",
            "Dynamic.precharge", "Dynamic.paid_invalid", "SelectedLength.derive_exact", "SelectedLength.before_key", "SelectedLength.controls", "UseControls.self_refused", "Rebound.plans", "Rebound.physical_ref", "CallPaths.distinct_keys",
            "ActualSizes.place", "ActualSizes.key", "ActualSizes.scalar", "ActualSizes.length_word", "ActualSizes.count_word", "ActualSizes.independent", "ActualSizes.deletion", "ActualSizes.maximum", "ActualSizes.key_control", "ActualSizes.size_control",
            "V8Calls.equivalent", "V8Calls.width_source", "V8Calls.changed", "V8Calls.observation",
            "V8Rows.in_order", "V8Rows.grouped", "V8Rows.pick_exact", "V8Rows.row_exact", "V8Rows.intrinsic", "V8Rows.accepts", "V8Rows.joint", "V8Rows.ordered",
            "Completions.factor", "Completions.blocks", "Completions.uniform", "Completions.ambiguous", "Completions.member", "Completions.unanimous", "Completions.unavailable", "Completions.controls",
            "ResidualWork.decreases", "ResidualWork.checkpoint", "ResidualWork.realizes", "ResidualWork.complete", "ResidualWork.refusal", "ResidualWork.no_reset", "ResidualWork.restore",
            "WireShapes.many_iff", "WireShapes.counted", "WireShapes.drain_iff", "WireShapes.fills_iff", "WireShapes.runs_iff", "WireShapes.projection", "WireShapes.changed",
            "RolesV8.competing", "RolesV8.table_row", "RolesV8.derived", "RolesV8.exact_set", "RolesV8.controls",
            "ConditionsV8.unique_exact", "ConditionsV8.exact_binding", "ConditionsV8.directional", "ConditionsV8.one_rule", "ConditionsV8.metadata", "ConditionsV8.controls",
            "SealedChoice.then_ok", "SealedChoice.failed", "SealedChoice.next", "SealedChoice.once", "SealedChoice.no_trial", "SealedChoice.singleton", "SealedChoice.emit",
            "ArmLists.slot_round", "ArmLists.child_body", "ArmLists.recover", "ArmLists.faithful", "ArmLists.active_empty", "ArmLists.no_wrapper_bits",
            "ListAuthor.stop_round", "ListAuthor.map_round", "ListAuthor.size_round", "ListAuthor.projected", "ListAuthor.logical_round", "ListAuthor.recovered", "ListAuthor.accepted",
            "ActualProbe.source", "ActualProbe.prior_values", "ActualProbe.actual_bytes", "ActualProbe.no_alias",
            "Pending.crossing", "RepeatCoverage.evidence_at", "RepeatCoverage.bypass", "RepeatCoverage.recovered", "RepeatCoverage.receipt_event", "RepeatCoverage.deposits", "RepeatCoverage.skipped_span", "RepeatCoverage.bypass_control", "RepeatCoverage.recovery_control", "PaidEmission.atomic", "PaidEmission.agrees", "PaidEmission.content", "PaidEmission.paid", "PaidEmission.frame",
            "FreshHosts.chosen", "FreshHosts.exists_tag", "FreshHosts.bounded", "FreshHosts.fresh", "FreshHosts.unused", "FreshHosts.allocate", "FreshHosts.different", "FreshHosts.collision_controls",
            "ExitOwners.excess", "ExitOwners.single_contribution", "ExitOwners.later", "ExitOwners.permission",
            "ExitSchedule.predicate", "ExitSchedule.selected", "ExitSchedule.usage", "ExitSchedule.success", "ExitSchedule.stopped", "ExitSchedule.rejected", "ExitSchedule.rollback",
            "OneChoice.sequence", "OneChoice.denied", "OneChoice.writable", "OneChoice.empty_inverse", "OneChoice.forward", "OneChoice.visits", "OneChoice.picked", "OneChoice.costs", "OneChoice.certified", "OneChoice.paid",
            "Supply.gathered", "Supply.exact_request", "Supply.absent", "Supply.overflow",
            "MatchMerge.committed", "MatchMerge.shared", "MatchMerge.skip", "MatchMerge.first_exact", "MatchMerge.conflict", "MatchMerge.per_owner",
            "MatchEval.first_paths", "MatchEval.counted", "MatchEval.evaluation", "MatchEval.accepted",
            "UseControls.repeated_parent", "UseControls.early_send", "UseControls.early_receive", "UseControls.one_witness", "UseControls.both_required",
            "CallPaths.complete", "CallPaths.use_child",
            "Rebound.all_uses", "Rebound.admitted_use", "Rebound.use_coverage", "Rebound.coverage", "Rebound.use_origin", "Rebound.indexed_activation", "MatchReach.unique", "MatchReach.ledger", "MatchReach.lookup", "MatchReach.joined", "MatchReach.extraction",
            "MarkerCommit.once", "MarkerCommit.written", "MarkerCommit.checked", "MarkerCommit.committed", "MarkerCommit.body_first", "MarkerCommit.rollback", "MarkerCommit.owner_control",
            "C2Scope.handoff", "C2Scope.tail_result", "C2Scope.exits", "C2Scope.schedule", "C2Scope.message", "C2Scope.trailing", "C2Scope.failed",
            "SelectedLength.paid", "SelectedLength.denied", "SelectedLength.no_body", "SelectedLength.combined", "SelectedLength.no_retry",
            "Disposition.row", "Disposition.selected", "Disposition.paid_selection", "Disposition.skips", "Disposition.branch", "Disposition.handoff", "Disposition.evidence_error", "Disposition.refused", "Disposition.controls",
            "IndexedSites.next_frame", "IndexedSites.frames", "IndexedSites.activation", "IndexedSites.anchored", "IndexedSites.indexed_controls",
            "Operands.traversed_only", "Acquisition.exact_read", "Acquisition.paid", "Acquisition.once", "Acquisition.too_short",
            "PhaseOrder.partition", "PhaseOrder.excludes", "PhaseOrder.handoff", "PhaseOrder.no_return",
            "KeyConstants.exact_integer", "KeyConstants.division", "KeyConstants.bounded", "KeyConstants.folded_controls",
            "OrderedGroups.head", "OrderedGroups.every_group",
            "CheckedTail.unavailable", "CheckedTail.scalar", "CheckedTail.passed", "CheckedTail.closes", "CheckedTail.physical", "CheckedTail.measured_exit", "CheckedTail.no_repair", "CheckedTail.no_repair_on_denial", "CheckedTail.fixture",
            "C2Gate.pass", "C2Gate.meter", "C2Gate.retention", "C2Gate.owned", "C2Gate.limits", "C2Gate.coverage", "C2Gate.stationary", "C2Gate.transition",
            "SetHeaders.overlap", "SetHeaders.disjoint", "SetHeaders.required",
            "C2Node.projects", "C2Node.bounds", "C2Node.tracks", "C2Node.limits", "C2Node.success", "C2Node.released", "C2Node.correct", "C2Node.charged_once", "C2Node.retry",
            "ProfileOptions.unused_set", "ClosureExamples.ordered_groups", "ChoiceSources.compound_controls", "ChoiceSources.static_key", "JointSizes.join_iff", "JointSizes.project_iff", "JointSizes.removed", "JointSizes.combined", "JointSizes.maximum", "JointSizes.exclusion",
            "MeasuredRows.estimate_iff", "MeasuredRows.exact_lengths", "MeasuredRows.partition", "MeasuredRows.hole_control",
            "Aggregate.fold", "Aggregate.exact_count", "Aggregate.dependency", "Aggregate.threshold", "Aggregate.active", "Aggregate.inactive", "Aggregate.late",
            "PairRules.inspected", "PairRules.at_most", "PairRules.second", "PairRules.available", "PairRules.projection", "PairRules.controls",
            "Following.protects", "Following.pair", "Following.identity", "Following.decode", "Following.encode", "Following.controls",
            "Verdict.sequence", "Verdict.trace", "Verdict.paid", "Verdict.complete", "Verdict.decline", "Verdict.all_pass", "Verdict.first",
            "InspectionOrder.permitted", "InspectionOrder.next_site", "InspectionOrder.recovery", "InspectionOrder.authority",
            "Invocation.actual", "Invocation.trace_chain", "Invocation.child", "Invocation.handoff", "Invocation.stopped", "Invocation.rollback", "Invocation.refused",
            "RepeatCoverage.sibling_control", "RepeatCoverage.header_reads", "RepeatCoverage.field_charge", "RepeatCoverage.accepted", "RepeatCoverage.actual_items", "RepeatCoverage.recovery", "RepeatCoverage.before_access", "RepeatCoverage.after_access", "RepeatCoverage.header_controls",
            "InputBudget.conversion", "InputBudget.simulation", "InputBudget.result", "InputBudget.refusal", "InputBudget.full", "InputBudget.same_fresh", "InputBudget.same_finish", "InputBudget.accounting", "InputBudget.exact_usage", "InputBudget.all_paths", "InputBudget.across", "InputBudget.resume", "InputBudget.keeps",
            "Prepaid.owned", "Prepaid.limits", "Prepaid.no_post_debit", "Prepaid.refusal",
            "CallSeen.projection", "CallSeen.invariant", "CallSeen.sequential", "CallSeen.nested", "CallSeen.trace", "CallSeen.terminal", "CallSeen.charged_once", "CallSeen.retry",
            "Checkpoint.same_book", "Checkpoint.guarded", "Checkpoint.clean", "Checkpoint.denial",
            "Pending.bounded", "Pending.eligible", "Pending.pending", "Pending.paid_decision", "Pending.no_catch", "Pending.resume",
            "Worklist.descent", "Worklist.push", "Worklist.terminating", "Worklist.wait", "Worklist.iteration", "Worklist.recover", "Worklist.no_reset", "Worklist.scheduled", "Worklist.paid",
            "Allowance.admits", "Allowance.gate", "Allowance.equivalent", "Allowance.first_cut", "Allowance.attainable", "Allowance.end_valid", "Allowance.permitted", "Allowance.siblings", "Allowance.sibling_limit",
            "CallFunds.lawful", "CallFunds.outcome", "CallFunds.transfer_limit", "CallFunds.bounded", "CallFunds.rollback", "CallFunds.precharge", "CallFunds.limits", "CallFunds.success", "CallFunds.released", "CallFunds.send_control", "CallFunds.receive_control", "CallFunds.hidden_control", "CallFunds.denial_control", "CallFunds.sibling_control",
            "AncestorFrames.ascends", "AncestorFrames.actual_path", "AncestorFrames.same_stack", "AncestorFrames.last", "AncestorFrames.same_field", "AncestorFrames.same_read",
            "RegistryKeys.distinct", "RegistryKeys.injective", "RegistryKeys.base_stable", "RegistryKeys.roundtrip", "RegistryKeys.legal_key", "RegistryKeys.trial_controls",
            "Located.projection", "Located.common", "Located.full", "Located.denied", "Located.prior_usage", "Located.row_projection", "Located.check_projection", "Located.separate_tests",
            "PrivateCall.mapped", "PrivateCall.returned", "PrivateCall.once", "PrivateCall.no_retry", "PrivateCall.reuse",
            "Rebound.keep", "Rebound.same_fields", "Rebound.same_members", "Rebound.same_context", "Rebound.result", "Rebound.final_environment", "Rebound.origin",
            "Prebind.faithful", "Prebind.positions", "Prebind.search", "Prebind.retained", "Prebind.contexts",
            "CallWire.accepts", "CallWire.owns", "CallWire.admitted", "CallWire.receive", "CallWire.send", "CallWire.join", "CallWire.effects", "CallWire.frame",
            "Endpoint.resolved", "Endpoint.decode", "Endpoint.encode", "Endpoint.controls",
            "PaidTail.pay", "PaidTail.refused", "PaidTail.saved", "PaidTail.failed", "PaidTail.measured",
            "Outgoing.measured_items", "Outgoing.cut", "Outgoing.sequence", "Outgoing.admitted", "Outgoing.actual",
            "CallStack.owned", "CallStack.account", "CallStack.sound", "CallStack.abort", "CallStack.returns", "CallStack.local_id", "CallStack.scope", "CallStack.fails", "CallStack.frozen",
            "ProgramSpelling.resolvable_of_unique_visible",
            "ProgramSpelling.writable_of_declared", "ProgramSpelling.spell_all",
            "ProgramSpelling.original_names", "ProgramSpelling.reconstruct", "ProgramSpelling.spellable", "ProgramSpelling.print_correct", "ProgramSpelling.existence",
            "ProgramSpelling.model_of_admitted", "ProgramSpelling.reconstruct_admitted",
            "A2Contract.legal_faithful_spelling", "A2Contract.legal_interpretation_exists",
            "A2Contract.legal_interpretation_unique", "A2Contract.illegal_rejected",
            "A2Contract.author_contract",
            "A2Contract.operand_origin_contract",
            "A2Contract.legal_option_read_exact",
            "AuthorSource.toAuthor_legal", "AuthorSource.contract",
            "AuthorSource.interpretation_exists", "AuthorSource.interpretation_unique",
            "AuthorSource.rejected", "AuthorSource.option_read_exact",
            "AuthorSource.option_read_unique", "AuthorSource.absent_default",
            "AuthorSource.explicit_override", "AuthorSource.option_collision",
            "AuthorSource.constraint_intersection", "AuthorSource.witness_legal",
            "AuthorSource.witness_author_legal", "AuthorSource.witness_exists",
            "AuthorSource.duplicate_not_legal", "AuthorSource.conflict_not_legal",
            "AuthorSource.duplicate_rejected", "AuthorSource.conflict_rejected",
            "AuthorSource.not_legal_of_certify_false", "AuthorSource.witness_input",
            "AuthorSource.witness_interpretation",
            "AuthorSource.binds_append", "AuthorSource.atomRequest_formed",
            "AuthorSource.atomRequests_certified",
            "AuthorSource.intentRequests_certified",
            "AuthorSource.intentsRequests_certified", "AuthorSource.binds_split",
            "AuthorSource.requests_binds_of_header",
            "AuthorSource.requests_valid_of_header",
            "AuthorSource.annotate_of_each", "AuthorSource.fields_annotate_of_field",
            "AuthorSource.assembly_of_parts",
            "AuthorSource.binds_filter_owner", "AuthorSource.bindOne_atomRequest",
            "AuthorSource.bindAll_atomRequests", "AuthorSource.bindAll_intentRequests",
            "AuthorSource.intentRequests_owner", "AuthorSource.flatMap_eq_single",
            "AuthorSource.filter_flatMap_intentRequests", "AuthorSource.requests_filter_owner",
            "AuthorSource.syntaxItems_atomItems", "AuthorSource.byOwner_items_exact",
            "AuthorSource.atomItems_group_nil", "AuthorSource.payload_bodyAuthority",
            "AuthorSource.atomItems_meta_nil", "AuthorSource.components_intent",
            "AuthorSource.fits_of_compatible", "AuthorSource.declared_of_source",
            "AuthorSource.field_local", "AuthorSource.fields_admitted_of_source",
            "AuthorSource.assembly_of_source",
            "AuthorSource.delegateRequests_bind", "AuthorSource.delegate_items_site",
            "AuthorSource.delegate_items_link", "AuthorSource.field_delegate_of_link",
            "AuthorSource.delegateRequests_owner", "AuthorSource.requests_filter_other_none",
            "AuthorSource.byOwner_delegate_items", "AuthorSource.field_delegate_of_valid",
            "AuthorSource.delegate_items_formed",
            "AuthorSource.requestsWithDelegates_valid_of_parts",
            "AuthorSource.delegateAtomItem_formed", "AuthorSource.frameAtomItem_formed",
            "AuthorSource.delegate_items_formed_of_data",
            "AuthorSource.delegate_items_formed_of_resolved",
            "AuthorSource.toAuthorDelegates_legal",
            "AuthorSource.byOwner_local_items_exact",
            "AuthorSource.field_local_with_delegates",
            "AuthorSource.field_toInputDelegates", "AuthorSource.fields_admitted_mixed",
            "AuthorSource.assemblyDelegated_of_parts",
 "AuthorSource.assemblyDelegated_of_mixed",
 "AuthorSource.assemblyDelegated_unique",
 "AuthorSource.scan_true_of_group_none", "AuthorSource.verified_delegates_of_shapes", "AuthorSource.verified_delegates_of_mixed",
 "AuthorSource.local_slot_element_of_mixed", "AuthorSource.closedDAG_of_imports_verified", "AuthorSource.graph_verified_of_order", "AuthorSource.closedDAG_of_order", "AuthorSource.closedDAG_of_mixed",
 "AuthorSource.expected_atomItem", "AuthorSource.expected_delegateAtomItem", "AuthorSource.expected_frameAtomItem", "AuthorSource.expected_atomItem_mem_claims", "AuthorSource.expected_delegateAtomItem_mem_claims", "AuthorSource.expected_frameAtomItem_mem_claims", "AuthorSource.closed_of_attribution",
 "AuthorSource.messageOrder_of_no_refs", "AuthorSource.dispatch_of_root", "AuthorSource.dispatch_of_dispatch",
            "AuthorSource.delegates_binds", "AuthorSource.delegates_items_formed",
            "AuthorSource.requestsWithDelegates_valid_of_data",
            "AuthorSource.resolve_name_nonempty", "AuthorSource.frameTree_typed_of_load",
            "ClosureExamples.positive", "ClosureExamples.recursive", "ClosureExamples.owner_controls", "ClosureExamples.inline_controls",
            "SchemaEvents.trace", "SchemaEvents.declared_activation", "SchemaEvents.decision_origin", "SchemaEvents.dependency",
            "SchemaReads.names", "SchemaReads.membership", "SchemaReads.present_in_source", "SchemaReads.promoted",
            "SchemaReads.ref_origin", "SchemaReads.typed_present_source", "SchemaReads.present_origin",
            "NestedItems.handoff", "NestedItems.instances",
            "NestedReplay.authorized_row", "NestedReplay.permit", "NestedReplay.unfold_site", "NestedReplay.ready", "NestedReplay.extend", "NestedReplay.feasible", "NestedReplay.available",
            "LinkedSchema.connected", "LinkedSchema.acceptance", "LinkedSchema.unique", "LinkedSchema.no_recursive_type",
            "AuthorLegal.assemble_exact", "AuthorLegal.groupBounds_exact", "AuthorLegal.groupBounds_ready_iff",
            "AuthorLegal.load_assemble", "AuthorLegal.load_of_ready",
            "AuthorLegal.exists_admitted_of_legal", "AuthorLegal.legal_of_admitted",
            "AuthorLegal.legal_iff_admitted", "AuthorLegal.exists_interpretation_of_legal",
            "AuthorLegal.interpret_isSome_iff_legal", "AuthorLegal.interpretation_unique",
            "AuthorLegal.admitted_unique", "AuthorLegal.legal_admitted_unique",
            "AuthorLegal.no_admitted_of_not_legal", "AuthorLegal.interpret_none_of_not_legal",
            "AuthorLegal.not_legal_of_interpret_none", "AuthorLegal.interpret_none_iff_not_legal",
            "AuthorLegal.interpret_none_of_isSome_false",
            "AuthorLegal.optionRead_exact", "AuthorLegal.optionRead_unique",
            "AuthorLegal.optionRead_collision", "AuthorLegal.option_constraint_intersection",
            "AuthorLegal.legal_import_bindings", "AuthorLegal.binding_unique",
            "AuthorLegal.witness_legal", "AuthorLegal.witness_exists",
            "AuthorLegal.duplicate_rejected", "AuthorLegal.conflict_rejected",
            "ChoiceUse.owned_not_empty", "ChoiceUse.only_member", "ChoiceUse.direct", "ChoiceUse.named", "ChoiceUse.check_exact",
            "Observers.off_mask", "Observers.any_origin", "Observers.typed_out", "Observers.typed_in", "Observers.one_bit", "Observers.constrained", "Observers.mutations",
            "Closure.interpretation", "Closure.nested_control",
            "NestedProof.all_depths", "NestedProof.advance", "NestedProof.progress", "NestedProof.retained", "NestedProof.earlier", "NestedProof.authorized",
            "ClosureProgram.local_exact", "ClosureProgram.separate", "ClosureProgram.load_exact", "ClosureProgram.unique", "ClosureProgram.no_orphan",
            "Closure.bridge", "Closure.external_frame", "Closure.cell_sizes", "Closure.simulation", "Closure.rollback",
            "StringGate.domain", "StringGate.exact_size", "StringGate.sizes", "StringGate.bit_value", "StringGate.fixed_value", "StringGate.priority", "StringGate.accepted", "StringGate.measured", "StringGate.controls",
            "NestedItems.walk_iff", "NestedItems.funded", "NestedItems.adapt_ref", "NestedItems.nested_terminal", "NestedItems.nesting", "NestedItems.history",
            "SchemaOwners.scope", "SchemaOwners.located", "SchemaOwners.compatible", "SchemaOwners.closed_field",
            "KeySpace.complete", "KeySpace.retained", "KeySpace.once", "KeySpace.covers", "KeySpace.separation", "KeySpace.effective", "KeySpace.writable", "KeySpace.missing_key_control",
            "FieldGate.located", "FieldGate.inverse", "FieldGate.transfer", "FieldGate.measured", "FieldGate.priority", "FieldGate.admitted", "FieldGate.transmitted", "FieldGate.received", "FieldGate.measured_frame", "FieldGate.controls", "FieldGate.coordinate_controls",
            "SizedCopy.shape_exact", "SizedCopy.measured", "SizedCopy.preflight", "SizedCopy.boundary", "SizedCopy.invalid", "SizedCopy.denied", "SizedCopy.success", "SizedCopy.receive", "SizedCopy.send", "SizedCopy.controls", "SizedCopy.storage_cut",
            "Components.complete", "Components.member", "Components.unchanged", "Components.observed", "Components.stable", "Components.both", "Components.lost_column", "Components.controls",
            "MessageRules.prepare_exact", "MessageRules.exits", "MessageRules.selection", "MessageRules.flattened", "MessageRules.message_controls",
            "Inventory.match_cells", "Inventory.contributions", "Inventory.declared", "Inventory.located", "Inventory.fixed_span", "Inventory.removed", "Inventory.ownership",
            "ItemHeaders.framed_iff", "ItemHeaders.billed", "ItemHeaders.clipped", "ItemHeaders.measured", "ItemHeaders.blocked", "ItemHeaders.one", "ItemHeaders.calls", "ItemHeaders.counted_headers", "ItemHeaders.read_back", "ItemHeaders.sent_head", "ItemHeaders.sample_receipts",
            "EnumSources.assigned", "EnumSources.exact_enum", "EnumSources.numbers", "EnumSources.enum_controls",
            "CheckPlans.key_exact", "CheckPlans.test_shape", "CheckPlans.aligned", "CheckPlans.plan_exact", "CheckPlans.check_preserved", "CheckPlans.check_controls",
            "GroupRun.preflight_iff", "GroupRun.before_member", "GroupRun.preflight_controls",
            "ChildLease.evidence", "ChildLease.authority", "ChildLease.execute_once", "ChildLease.actual_report", "ChildLease.malicious",
            "DelegateRules.closure", "DelegateRules.bound", "DelegateRules.ready", "DelegateRules.no_native", "DelegateRules.call_exact", "DelegateRules.binding_controls",
            "ExitTests.valid_parse", "ExitTests.reflects", "ExitTests.preserves", "ExitTests.accepted", "ExitTests.expression_controls",
            "UseSites.local_only", "UseSites.revalidate", "UseSites.suppression", "UseSites.exact_scope", "UseSites.shared_unit",
            "Comparisons.charges", "Comparisons.wrong", "Comparisons.funded", "Comparisons.step_ok", "Comparisons.cursor", "Comparisons.refused", "Comparisons.sequential", "Comparisons.no_bypass", "Comparisons.history",
            "ItemWrites.write_iff", "ItemWrites.sent", "ItemWrites.part_written", "ItemWrites.selected_count", "ItemWrites.projected", "ItemWrites.marker_boundary",
            "Escrow.cannot_spend", "Escrow.prepaid", "Escrow.exact_exit", "Escrow.owned", "Escrow.failed", "Escrow.all_bounds",
            "Spend.verify_exact", "Spend.permission", "Spend.transfer", "Spend.at_cut", "Spend.guaranteed", "Spend.refusal", "Spend.retained", "Spend.bounded", "Spend.inherited", "Spend.controls",
            "MessageSlots.reconstruct", "MessageSlots.groups", "MessageSlots.paired_exact", "MessageSlots.body_exact", "MessageSlots.grouping_controls",
            "ProfileOptions.identity", "ProfileOptions.unique_profile", "ProfileOptions.profile_controls",
            "MatchInputs.saturation_iff", "MatchInputs.admissible", "MatchInputs.safe_count", "MatchInputs.threshold_controls",
            "ItemSources.consumed", "ItemSources.counted_run", "ItemSources.mapped_run", "ItemSources.end_run", "ItemSources.skip_source", "ItemSources.effective",
            "ValueBridge.active", "ValueBridge.inactive", "ValueBridge.no_history", "ValueBridge.unobservable", "ValueBridge.independent", "ValueBridge.count_exact", "ValueBridge.count_first", "ValueBridge.accepted", "ValueBridge.span", "ValueBridge.absence", "ValueBridge.controls",
            "Blocks.owner", "Blocks.physical", "Blocks.conservation", "Blocks.once", "Blocks.controls",
            "Phases.recursive", "Phases.independent", "Phases.before_length", "Phases.stationary", "Phases.controls", "Phases.final_peek", "Phases.parent_consumes",
            "ExitInputs.prerequisites", "ExitInputs.ordered_checks", "ExitInputs.phase_controls",
            "MatchPaths.path_exact", "MatchPaths.absent_evidence", "MatchPaths.downward_controls",
            "Nesting.retained", "Nesting.owned_call", "Nesting.owned_sequence", "Nesting.logical_path",
            "ObjectSets.priority_order", "ObjectSets.plan_exact", "ObjectSets.table_admission", "ObjectSets.set_controls",
            "MappedRun.size_ok", "MappedRun.correspondence", "MappedRun.final_fault", "MappedRun.siblings", "MappedRun.impossible", "MappedRun.partition", "MappedRun.end_partition", "MappedRun.decode_iff", "MappedRun.decode_sound", "MappedRun.send",
            "Nesting.sequence", "Nesting.success", "Nesting.balanced", "Nesting.safe_call", "Nesting.failed",
            "CheckedWire.conversion", "CheckedWire.checked_step", "CheckedWire.safe_address", "CheckedWire.indexed", "CheckedWire.retain", "CheckedWire.replay_exact", "CheckedWire.controls",
            "GroupRun.receive", "GroupRun.send", "GroupRun.series", "GroupRun.path", "GroupRun.aborted",
            "RowOptions.empty_guard", "RowOptions.skip_frame", "RowOptions.fallback", "RowOptions.row_exact", "RowOptions.row_controls",
            "ChoiceSources.inline_exact", "ChoiceSources.key_resolution", "ChoiceSources.no_double_source", "ChoiceSources.case_controls",
            "TableKeys.row_shape", "TableKeys.unique_exact", "TableKeys.effective_exact", "TableKeys.table_controls",
            "Envelope.front_exact", "Envelope.protected_suffix", "Assertions.refusal_first", "Assertions.mismatch_first", "Returns.later_carrier",
            "NativeFields.accepted", "NativeFields.load_exact", "NativeFields.no_competitor", "NativeFields.field_controls",
            "Members.typed", "Members.inverse", "Members.complete", "Members.first_fault",
            "Trailers.prefix_iff", "Trailers.conserved", "Trailers.exit_exact", "Trailers.truncated", "Trailers.controls",
            "TypedBody.count_equal", "TypedBody.end_equal", "TypedBody.source_controls", "Receivers.append_excess", "Receivers.sibling", "Receivers.repeatable", "Decomposition.sibling", "Decomposition.exact_iff", "Decomposition.controls",
            "TypedBody.first_iff", "TypedBody.origin", "TypedBody.actual_source",
            "LayoutRules.endian", "LayoutRules.at_position", "LayoutRules.coverage", "LayoutRules.layout_controls",
            "Decomposition.extent", "Decomposition.complete", "Decomposition.sound", "Decomposition.unique",
            "DeriveRules.local_exact", "DeriveRules.target_exact", "DeriveRules.policy_exact", "DeriveRules.checked", "DeriveRules.derive_controls",
            "SharedWord.recover_mask", "SharedWord.extract_exact", "SharedWord.stable_key", "SharedWord.acquired", "SharedWord.sole_commit", "SharedWord.controls",
            "Envelope.write_exact", "Envelope.feasible", "Envelope.one_measure", "Envelope.read_exact", "Envelope.controls",
            "Dotted.collision", "Dotted.assembly", "Dotted.dotted_controls",
            "FieldRun.checked", "FieldRun.emitted", "FieldRun.rejection", "FieldRun.send_rejection", "FieldRun.receive_scalar", "FieldRun.send_scalar", "FieldRun.frame_member",
            "Emission.faithful", "Emission.measured", "Emission.exists_write", "Emission.count_width",
            "InstanceReads.active_exact", "InstanceReads.erased", "InstanceReads.distinct", "InstanceReads.actual", "InstanceReads.instance_controls",
            "Receivers.resumes_iff", "Receivers.no_catch", "Receivers.ranked_history", "Receivers.first_projection",
            "Dispatch.actual_rows", "Dispatch.chosen", "Dispatch.partition", "Dispatch.handoff", "Dispatch.before_rows", "Dispatch.frozen_ticket",
            "MaskMatch.intersection", "MaskMatch.disjoint", "MaskMatch.controls",
            "GuardRules.exact_guard", "GuardRules.directional", "GuardRules.guard_controls",
            "ImportRanks.rank_exact", "ImportRanks.canonical", "ImportRanks.rank_controls",
            "TreeFields.all_trees", "TreeFields.checked", "TreeFields.repeated",
            "TreeWidths.typed_integer", "TreeWidths.size", "TreeWidths.bounded",
            "Projection.prepare_iff", "Projection.no_replay", "Projection.rebuild", "ProbeLoop.first_collision", "ProbeLoop.send_ready", "ProbeLoop.cross_item",
            "Separation.c10", "Interfaces.separate", "Receivers.scoped_controls", "Receivers.recovered_control",
            "ListOptions.row_exact", "ListOptions.inverse", "ListOptions.earlier", "ListOptions.list_exact", "ListOptions.empty_step", "ListOptions.list_controls",
            "Aliases.permute", "Aliases.several", "Aliases.selected", "Aliases.same_meaning", "Aliases.recheck", "Aliases.no_trial", "Aliases.controls",
            "Interfaces.marker_roles", "Interfaces.immediate_marker", "Receivers.outside_control", "Receivers.locate_paid", "Printable.slot_witness", "Printable.malformed_list",
            "FrameRules.load_exact", "FrameRules.length_input", "FrameRules.span", "FrameRules.tail_exact", "FrameRules.frame_controls",
            "ProbeLoop.positions", "ProbeLoop.single_coverage", "ProbeLoop.sound_receive",
            "Interfaces.quiet", "Interfaces.no_attempt", "Interfaces.no_boundary", "Interfaces.concrete", "Interfaces.explicit_tail", "Interfaces.separate",
            "Printable.support", "Printable.witness", "Printable.unsigned_range",
            "PrimitiveOptions.tree_slot", "PrimitiveOptions.tree_field", "PrimitiveOptions.malformed",
            "Messages.missing_guard", "Messages.missing_control", "WireCycles.overflow_before_truncation",
            "WireCycles.bytes_in", "WireCycles.bytes_out", "WireCycles.along", "WireCycles.counted", "WireCycles.retry_control",
            "Expressions.leaf_ready", "Expressions.op_exact", "Expressions.collect_ready", "Expressions.combined", "Expressions.static_dependencies", "Expressions.checked_tree", "Expressions.expression_controls",
            "OperatorTypes.complete", "OperatorTypes.sound", "OperatorTypes.unique", "OperatorTypes.operator_controls",
            "EndLoop.advanced", "EndLoop.finish_now", "EndLoop.history", "EndLoop.complete", "EndLoop.sound", "EndLoop.abort",
            "Messages.content_exact", "Messages.primitive", "Messages.closed", "Messages.root",
            "Messages.write_root_of_transfer", "Messages.read_root_of_transfer", "Messages.failure",
            "Messages.slice_write", "Messages.write_root_slice", "Messages.read_root_value",
            "Messages.write_read_compatible",
            "Operands.complete", "Operands.ref_exact", "Operands.producer", "Operands.rejects_container", "Operands.operand_controls",
            "CoveredHandoff.atomic", "CoveredHandoff.denied", "CoveredHandoff.invoked", "CoveredHandoff.settlement", "CoveredHandoff.reconcile_once", "CoveredHandoff.private_usage", "CoveredHandoff.accounting", "CoveredHandoff.no_overlap",
            "Denotation.chain", "Denotation.boundary", "Denotation.singleton", "Denotation.lift", "Denotation.whole",
            "TextLookup.tokenized", "TextLookup.read_exact", "TextLookup.rooted", "TextLookup.type_exact", "TextLookup.reference_controls",
            "BasisCases.necessary", "BasisCases.actual", "BasisCases.restricted",
            "Names.climb_exact", "Names.exact_spelling", "Names.unambiguous", "Names.spelling_controls",
            "Receivers.no_promotion", "Receivers.mandatory", "Receivers.unknown_skip", "Receivers.terminal", "Receivers.local_recovery", "Receivers.body_kept", "Receivers.item_sound", "Receivers.denied",
            "Retention.retained", "Retention.stale", "Retention.loss", "Retention.emitted", "Retention.controls",
            "WireLedger.success", "WireLedger.retained", "WireLedger.sound", "WireLedger.log", "WireLedger.evaluate",
            "Access.accepted", "Access.refused", "Access.read_exact", "Access.write_exact", "Access.rollback", "Access.retry_after_abort", "Access.peek_then_read",
            "OptionTrees.well_exact", "OptionTrees.certified", "OptionTrees.independent_rank", "OptionTrees.unique", "OptionTrees.sites", "OptionTrees.rejected_controls",
            "Vocabulary.registry", "Vocabulary.extension_unique", "Vocabulary.typed_exact", "Vocabulary.reject_unknown", "Vocabulary.children_known", "Vocabulary.tree_controls",
            "Structure.append", "Structure.sound", "Structure.iteration", "Structure.projection",
            "SizeUnits.unique_padding", "SizeUnits.intersection", "SizeUnits.exact_set", "SizeUnits.amount_recovered", "SizeUnits.extent_controls",
            "Coverage.cumulative", "Coverage.once", "Coverage.history", "Coverage.retry", "Coverage.direction_controls",
            "Continuation.limited", "Continuation.logical", "Continuation.no_catch", "Continuation.both", "Continuation.substitute", "Continuation.outer_denial",
            "ContinuationContract.compatible_continuation",
            "Objects.code_exact", "Objects.preserved", "Objects.enum_code", "Objects.known_partition", "Objects.erase_reorder", "Objects.export_exact", "Objects.object_controls",
            "Codebooks.polarity", "Codebooks.boolean_exact", "Codebooks.reordered", "Codebooks.table_exact", "Codebooks.host_exact", "Codebooks.floor_is_not_width",
            "ObjectRows.tuple_exact", "ObjectRows.indexed", "ObjectRows.missing", "ObjectRows.lookup_exact",
            "ObjectRows.lookup_malformed_iff", "ObjectRows.lookup_miss_iff",
            "ObjectRows.send_exact", "ObjectRows.object_correspondence",
            "ObjectRows.admitted_send_exact", "ObjectRows.admitted_object_correspondence",
            "ObjectRows.lookup_chosen_unique", "ObjectRows.chosen_edge_exact",
            "ObjectRows.admitted_object_closure", "ObjectRows.chosen_send_permits",
            "ObjectRows.absent", "ObjectRows.same_row",
            "Handoff.send_frame", "Handoff.width_controls", "Basis.reserve_witness", "Basis.paid_witness",
            "Programs.agrees", "Programs.expand", "Programs.visit_order", "Programs.once", "Programs.metered", "Programs.visit_controls",
            "Diagnosis.minimal", "Diagnosis.blocked", "Diagnosis.refused", "Diagnosis.all_safe", "Diagnosis.decision", "Diagnosis.controls",
            "Templates.surfaces", "Templates.header_exact", "Templates.signature_order", "Templates.once", "Templates.no_template_guess", "Templates.template_controls",
            "GroupMask.assigned", "GroupMask.writer", "GroupMask.owners", "GroupMask.assembled", "GroupMask.acquired", "GroupMask.controls",
            "Basis.c1", "Basis.c2", "Basis.c3", "Basis.c4", "Basis.c6", "Basis.attempts",
            "Adjacent.field_correct", "Adjacent.bits_correct", "Adjacent.octets_correct", "Adjacent.join_correct", "Adjacent.controls",
            "Funding.simulation", "Funding.result_iff", "Funding.first_refusal", "Funding.rejection", "Funding.faithful", "Funding.complete", "Funding.choices",
            "ScalarCycle.compatible", "ScalarCycle.normalized", "ScalarCycle.idempotent", "ScalarCycle.controls",
            "Relations.restore", "Relations.all_assignments", "Relations.cell_exact", "Relations.at_most_one", "Relations.relation_controls",
            "Handoff.finished_cases", "Handoff.step_bound",
            "Handoff.step_scan", "Handoff.step_finished", "Handoff.step_cases",
            "Handoff.step_matches_call",
            "Handoff.denied", "Handoff.cuts", "Handoff.paid", "Handoff.step_sound", "Handoff.receive_view", "Handoff.private_span",
            "Associations.factoring", "Associations.common_exact", "Associations.recovery_exact", "Associations.all_predicates", "Associations.association_controls",
            "Metered.bounded", "Metered.exact_report", "Metered.cap_valid", "Metered.no_refund", "Metered.settles", "Metered.authorized",
            "Anchors.reset", "Anchors.ordered_preservation", "Anchors.same_masks", "Anchors.low_crossing", "Anchors.packing_controls",
            "Ranges.exact_row", "Ranges.build_exact", "Ranges.budget_exact", "Ranges.unique_key", "Ranges.range_controls",
            "Dynamic.granted", "Dynamic.refused", "Dynamic.exact_frame", "Dynamic.counted_bound", "Dynamic.frame_bound",
            "Dynamic.invoke_abort", "Dynamic.frame_abort", "Dynamic.counted_abort",
            "Dynamic.frame_child_failure", "Dynamic.nested_frame_failure",
            "Dynamic.frame_failure_cases",
            "Dynamic.wrap_sound", "Dynamic.wrap_abort", "Dynamic.wrap_failure", "Dynamic.wrap_control",
            "Transaction.empty_controls", "Transaction.exact_root", "Transaction.abort", "Transaction.compose", "Transaction.safe",
            "Exits.entry_denial", "Exits.pass", "Exits.ordered", "Exits.failed_exit",
            "Downward.lifted_index", "Downward.subtree_error", "Downward.scaled", "Downward.inactive",
            "Derivation.erase_extent", "Derivation.measure_agrees", "Derivation.mismatch", "Derivation.derivation_controls",
            "Conditional.actual_send", "Conditional.actual_receive", "Conditional.guarded_bounds", "Conditional.step_bound", "Conditional.lifted",
            "Separation.independent", "Separation.c10", "Separation.external_witness", "Separation.boundary_witness",
            "Witnesses.forbidden", "Witnesses.later", "Witnesses.witness_order",
            "Visits.before_test", "Visits.first_excess",
            "Evidence.incompatible_actions", "Evidence.prior_instance", "Evidence.evidence_controls",
            "Publication.acyclic", "Publication.guard_read_before",
            "RoundTrip.value_cycle", "RoundTrip.wire_cycle", "RoundTrip.product_ok", "RoundTrip.canonical",
            "RoundTrip.normalized_value_cycle", "RoundTrip.canonical_wire_cycle",
            "RoundTrip.encodings_equivalent", "RoundTrip.product_normalized_value_cycle",
            "RoundTrip.product_canonical_wire", "RoundTrip.conditional_roundtrip",
            "RoundTrip.wire_counterexample",
            "Pairs.pairing", "Pairs.first_bad", "Pairs.ordered_controls",
            "Project.no_child", "Project.decode_present", "Project.child_unwind",
            "Matches.scan_exact", "Matches.merge_count", "Matches.first_excess", "Matches.physical_gaps",
            "Scalars.coverage", "Scalars.admitted", "Scalars.send_spec", "Scalars.read_spec", "Scalars.controls",
            "Lookahead.peek_exact", "Lookahead.owner_handoff", "Lookahead.suffix_independent", "Lookahead.lookahead_controls",
            "Partitions.partition", "Partitions.measured", "Partitions.attainable",
            "Root.enabled", "Root.local_rule", "Root.root_safe",
            "ScalarOrder.inverse", "ScalarOrder.put_spec", "ScalarOrder.get_spec", "ScalarOrder.controls",
            "Causal.schedule_progress", "Causal.causal_replay", "Causal.unique_target", "Causal.causal_controls",
            "CausalContract.schedule_contract", "CausalContract.decision_contract",
            "CausalContract.stable_decision_contract",
            "Feasibility.maximum_without", "Feasibility.deletion_test", "Feasibility.empty_controls",
            "Lifting.continuation", "Lifting.lift_all", "Lifting.every_transfer",
            "Delegate.finish_cases", "Delegate.call_cases",
            "Delegate.success_iff", "Delegate.unverified", "Delegate.isolated", "Delegate.reply_controls",
            "Extents.exact_iff", "Extents.witnessed_maximum", "Extents.repeated_emits",
            "Extents.repeated_reconstruct", "Extents.joint_controls",
            "Guards.send_presence", "Guards.unknown_stops", "Guards.replay", "Guards.guard_controls",
            "PlacementProof.check_presence_unknown", "PlacementProof.check_presence_biconditional_iff",
            "Reserve.released", "Reserve.cumulative", "Reserve.attained", "Reserve.reconciled", "Reserve.precise", "Reserve.conservative",
            "Mapped.sender", "Mapped.receiver", "Mapped.mapped_controls",
            "Headers.select_exact", "Headers.legal_spelling", "Headers.message_controls",
            "Projection.values", "Projection.original_index", "Projection.gaps",
            "Spellings.resolves_of_unique_visible", "Spellings.visible_binding", "Spellings.visible_field",
            "Spellings.explicit_witness", "Spellings.spelling_exact", "Spellings.duplicate_width",
            "Exhaustion.exact_end", "Exhaustion.no_retry", "Exhaustion.decrease",
            "Forward.delivered", "Forward.singleton", "Forward.refused", "Forward.controls",
            "Recovery.no_permission", "Recovery.denial", "Recovery.skipped_frame",
            "ByteSpan.preserved", "ByteSpan.transmitted", "ByteSpan.controls",
            "Inverse.chosen_exact", "Inverse.frozen", "Inverse.index_exact", "Inverse.unit_requires_key", "Inverse.send_key", "Inverse.inverse_controls",
            "Decision.hit", "Decision.unique", "Decision.unordered", "Decision.paid", "Decision.denied", "Decision.decided", "Decision.control",
            "Occurrences.physical_count", "Occurrences.skip_no_promotion", "Occurrences.distinct_indices",
            "Lexical.stack_exact", "Lexical.type_and_event", "Lexical.typed_controls",
            "SliceStep.fresh_exact", "SliceStep.no_rebill", "SliceStep.denied", "SliceStep.read_effect", "SliceStep.write_effect",
            "BitSlice.canonical", "BitSlice.decoded", "BitSlice.encoded", "BitSlice.replay", "BitSlice.recovered", "BitSlice.controls",
            "Expansion.expand_none_iff", "Expansion.program_exact",
            "Expansion.sequence_none_iff", "Expansion.sequence_first_none", "Expansion.all_observations",
            "Expansion.program_none_iff", "Expansion.program_first_failure", "Expansion.abbreviation_controls",
            "Scheduled.history", "Scheduled.commit_requires_assertions", "Scheduled.failed_return",
            "Returns.actual_return", "Returns.checked_handoff", "Returns.no_successor", "Returns.before_commit", "Returns.later_carrier",
            "Prefixes.success_iff", "Prefixes.denied_iff", "Prefixes.peak_control",
            "Marker.seek_iff", "Marker.final_probe", "Marker.marker_controls",
            "Counted.walk_exact", "Counted.prefix_reserve", "Counted.counted_controls",
            "Types.slot_exact", "Types.faithful_list", "Types.slot_controls",
            "Frames.bad_envelope", "Frames.guarded_product", "Residuals.empty_window_control",
            "Residuals.checked_handoff", "Budget.grant", "Budget.atomic_denial", "Budget.within", "Budget.simultaneous",
            "Assertions.span_exact", "Assertions.all_ready", "Assertions.directional_example",
            "Imports.bindings_stable", "Imports.route_exact",
            "Imports.singleton_of_nodup_forall",
            "Imports.symbols_eq_singleton_iff_unique_visible", "Imports.import_controls",
            "Residuals.close_exact", "Residuals.no_repair", "Residuals.handoff",
            "Catalogue.restriction_stable", "Catalogue.catalogue_controls",
            "Atomic.saved_exact", "Atomic.admitted", "Atomic.sent", "Atomic.group_controls",
            "Edges.call_ok", "Edges.call_fail", "Edges.successor", "Edges.release_peak",
            "Receive.precedence", "Receive.checked_read", "Receive.competing_failures",
            "Masks.ownership", "Masks.duplicate_rejected", "Masks.assemble_exact", "Masks.pack_exact", "Masks.mask_controls",
            "Coordinates.inverse", "Coordinates.shift_preserves", "Coordinates.aligned_iff",
            "Sequences.scope_ok", "Sequences.first_failure",
            "Sequences.first_failure_prefix_unique", "Sequences.first_failure_unique",
            "Sequences.rollback", "Sequences.scope_controls",
            "OptionGroups.binding_exact", "OptionGroups.meaning_exact", "OptionGroups.grouping_controls",
            "Octets.put_agrees", "Octets.get_agrees", "Octets.unaligned_controls",
            "Regions.selected_handoff", "Regions.short_split", "Regions.directional_controls",
            "Primitive.write_spec", "Primitive.write_after_read", "Primitive.signed_controls",
            "SourceDecl.resolve_source", "SourceDecl.no_cycle", "SourceDecl.scope_controls",
            "PlacementProof.check_contiguous_unique_owner",
            "PlacementProof.check_contiguous_rejects_gap",
            "Wire.shared_octet_controls", "Frames.frame_controls", "Declarations.explicit_defaults",
            "PlacementProof.segment_has_unique_owner",
            "Declarations.interpretation_unique", "Declarations.path_unique",
            "Declarations.path_complete", "Wire.read_written", "Frames.walk_exact",
            "Wire.emit_exact", "Wire.take_exact", "Wire.octet_owner", "Wire.outside_frame",
            "Frames.length_bridge", "Frames.exact_handoff", "Frames.bounded_sequence",
            "Declarations.agree_iff", "Declarations.agree_cons_iff",
            "Declarations.compose_single", "Declarations.compose_accepts",
            "Declarations.compose_duplicate_explicit", "Declarations.agree_false_of_distinct",
            "Declarations.two_le_length_of_distinct_mem",
            "Declarations.compose_selected", "Declarations.compose_success_exact",
            "Declarations.compose_absent_exact", "Declarations.compose_conflicting_fallbacks"}
ALLOWED = {"propext", "Classical.choice", "Quot.sound"}


def check_environment(temp, env, names):
    """Enumerate compiled declarations, including generated and private proofs."""
    driver = Path(temp) / "EnvironmentAudit.lean"
    modules = ", ".join("`" + module for module in MODULES)
    driver.write_text("import Lean\n" + "".join(f"import {m}\n" for m in MODULES)
                      + """
open Lean
run_cmd do
  let env ← getEnv
  for mod in [MODULE_NAMES] do
    let some idx := env.getModuleIdx? mod | throwError "missing module {mod}"
    for decl in env.header.moduleData[idx.toNat]!.constants do
      match decl with
      | .axiomInfo a => throwError "local axiom {a.name}"
      | .thmInfo t =>
        let deps ← collectAxioms t.name
        for dep in deps do
          unless [``propext, ``Classical.choice, ``Quot.sound].contains dep do
            throwError "forbidden dependency {dep} of {t.name}"
        IO.println s!"checked {mod} {t.name} {deps}"
      | _ => pure ()
""".replace("MODULE_NAMES", modules), encoding="utf-8")
    result = subprocess.run(["lean", "-DwarningAsError=true", driver.name], cwd=temp,
                            env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print(result.stdout, flush=True)
    result.check_returncode()
    checked = {row.split()[2] for row in result.stdout.splitlines() if row.startswith("checked ")}
    missing = set(names) - checked
    if missing:
        raise SystemExit(f"Missing compiled proofs: {sorted(missing)}")
    print(f"PASS {len(checked)} compiled theorem names including generated proofs")


def check_ledger(names):
    ledger = ROOT.parents[1] / "docs/engineering/verification/traceability/TRACEABILITY.md"
    source = ledger.read_text(encoding="utf-8")
    for module in MODULES:
        if f"(../../../../formal/lean/{module}.lean)" not in source:
            raise SystemExit("Missing evidence link for " + module)
    rows = re.findall(r"^\| (A[23]-COMMON-\d+) \|", source, re.M)
    expected = {f"A{layer}-COMMON-{i:03}" for layer, total in [(2, 4), (3, 18)]
                for i in range(1, total + 1)}
    if len(rows) != len(expected) or set(rows) != expected:
        raise SystemExit("Missing or duplicate A2/A3 claim")
    links = re.findall(r"^- `(A[23]-COMMON-\d+)` · (?:PARTIAL|MECHANIZED|REVIEWED|BLOCKED) · `(\w+\.\w+)`$", source, re.M)
    if len(links) != len(expected) or {row for row, _ in links} != expected:
        raise SystemExit("Expected one Lean entry point per A2/A3 claim")
    for claim, theorem in links:
        if theorem not in names:
            raise SystemExit(f"{claim} references missing proof {theorem}")
    mapped = 0
    for row in source.splitlines():
        if not row.startswith("| ") or " | `" not in row:
            continue
        fields = row.split("|")
        if len(fields) != 5 or not re.fullmatch(
                r"(?:[A-Z0-9]+-(?:P)?\d+)(?: \(§[\d.]+\))?", fields[1].strip()):
            continue
        references = re.findall(r"`(\w+\.\w+)`", fields[2])
        if not references or set(references) - set(names):
            raise SystemExit("Missing sub-obligation evidence in " + row)
        mapped += 1
    if mapped < 93:
        raise SystemExit("Missing checked historical evidence")
    print(f"PASS {mapped} historical evidence rows with checked Lean references")
    history = source.split("### #28 and M", 1)[1].split("## Archive", 1)[0]
    keys = [row.split("|")[1].strip() for row in history.splitlines()
            if row.startswith("|") and re.search(r"A[23]-COMMON-\d+", row)]
    targets = [t for row in history.splitlines() if row.startswith("|")
               for t in re.findall(r"A[23]-COMMON-\d+", row)]
    if len(keys) != 157 or len(set(keys)) != 157 or len(targets) != 180 or set(targets) - expected:
        raise SystemExit("Historical A2/A3 routing changed. Reconcile the source index.")
    print("PASS 22 proof entry points, 157 historical keys, 180 assignments")


def check():
    version = (ROOT / "lean-toolchain").read_text().strip().split(":v")[-1]
    info = subprocess.check_output(["lean", "--version"], text=True)
    print(info, flush=True)
    if f"version {version}," not in info:
        raise SystemExit("Wrong Lean release")
    if set(ROOT.rglob("*.lean")) != {ROOT / (m + ".lean") for m in MODULES}:
        raise SystemExit("Unexpected or missing module")
    names = []
    with tempfile.TemporaryDirectory() as temp:
        env = dict(os.environ, LEAN_PATH=temp)
        imports = {}
        for module in MODULES:
            path = ROOT / (module + ".lean")
            source = path.read_text(encoding="utf-8")
            source = re.sub(r"/-.*?-/", "", source, flags=re.S)
            if re.search(r"\b(sorry|sorryAx|admit|axiom|unsafe|native_decide|opaque|lemma)\b", source):
                raise SystemExit("Forbidden declaration or proof shortcut in " + module)
            ns, = re.findall(r"^namespace (\w+)$", source, re.M)
            found = re.findall(r"^theorem (\w+)\b", source, re.M)
            if not found or len(found) != len(re.findall(r"\btheorem\b", source)):
                raise SystemExit("Use one named theorem per declaration in " + module)
            names.extend(ns + "." + name for name in found)
            imports[module] = re.findall(r"^import (\w+)", source, re.M)

        def build(module):
            for dependency in imports[module]:
                if dependency in MODULES:
                    jobs[dependency].result()
            return subprocess.run(
                ["lean", "-DwarningAsError=true", "-o", str(Path(temp) / (module + ".olean")),
                 module + ".lean"], cwd=ROOT, env=env,
                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)

        # Every import must precede its importer. Each job builds once
        # into the fresh private directory, including after a failed
        # dependency, so the audit never consumes stale build products.
        jobs = {}
        failures = []
        with ThreadPoolExecutor(max_workers=3) as pool:
            for module in MODULES:
                if any(dep in MODULES and dep not in jobs for dep in imports[module]):
                    raise SystemExit("Module order error at " + module)
                jobs[module] = pool.submit(build, module)
            for module, job in jobs.items():
                result = job.result()
                print(result.stdout, end="", flush=True)
                if result.returncode:
                    failures.append(module)
        if failures:
            raise SystemExit(f"Failed Lean modules: {failures}")
        if REQUIRED - set(names) or len(set(names)) != len(names):
            raise SystemExit("Missing required or duplicate theorem")
        check_ledger(names)
        check_environment(temp, env, names)
        audit = Path(temp) / "Audit.lean"
        audit.write_text("".join(f"import {m}\n" for m in MODULES)
                         + "".join(f"#print axioms {name}\n" for name in names), encoding="utf-8")
        result = subprocess.run(["lean", audit.name], cwd=temp, env=env,
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        print(result.stdout, flush=True)
        result.check_returncode()
        rows = result.stdout.splitlines()
        if len(rows) != len(names):
            raise SystemExit("Unexpected audit output")
        for name, row in zip(names, rows):
            match = re.fullmatch("'" + re.escape(name) +
                                 r"' (?:does not depend on any axioms|depends on axioms: \[([^\]]*)\])", row)
            if not match or set((match[1] or "").replace(",", " ").split()) - ALLOWED:
                raise SystemExit("Unverified axiom output for " + name)
        print(f"PASS {len(names)} named theorems across {len(MODULES)} modules")


if __name__ == "__main__":
    check()
