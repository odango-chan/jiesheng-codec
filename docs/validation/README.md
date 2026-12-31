# Protocol and Runtime Validation

**Status:** VALIDATION PLAN · evidence maturity is tracked per target.

This directory records how concrete protocol instances and runtime behavior are checked against the generic design. It does not define generic Codec semantics and it is not the formal proof framework.

| Target | Scope | Current location/status |
|---|---|---|
| NAS | Pinned Schema mapping, framing facts, rule readiness, protocol conformance evidence | [nas/](nas/README.md) |
| NEWNAS | Independent Schema-contract and lowering/conformance check | [newnas/](newnas/README.md) · pinned snapshot and v0.5 RC1 candidate checked separately, instance acceptance pending |
| PFCP | Independent second-protocol inventory and generic reuse/gap analysis | [pfcp/](pfcp/README.md) · not yet started |
| Runtime | Rust implementation tests, resource behavior, and performance evidence after implementation is authorized | [runtime/](runtime/README.md) · no production runtime yet |

<a id="phase3-review"></a>

## Phase 3 · Exit review

[Issue #7](https://github.com/odango-chan/jiesheng-codec/issues/7) · [Draft #39](https://github.com/odango-chan/jiesheng-codec/pull/39) · **Keep open.** This self-assessment finds four original criteria met within the stated limits and criterion 1 partly met. Approval of the restricted scope is pending. Protocol rulings and the independent #10 review remain separate.

| Original #7 criterion | Finding | Evidence and remaining action |
|---|---|---|
| 1 · Bidirectional wire trace | Partial | Reverse checks cover 6,025 declaration paths across [NAS](nas/nas-schema-mapping.md#phase3-exit) and [NEWNAS](newnas/newnas-schema-mapping.md#phase3-exit). [P07 and both exit checks](nas/nas-schema-mapping.md#p07-exit) have been checked. Protocol owners still need to confirm scope. Mapping reviewers must account for independent requirements outside tables and directional differences, trace each to admission or rejection and leave no unclassified orphans. |
| 2 · Unknown options | Met within scope | Each version has separate [raw spans and Python rejection evidence](nas/nas-schema-mapping.md#atomic-snapshot). Reject unclassified options. Never borrow extension definitions across versions. |
| 3 · Real positive and negative witnesses | Representative coverage met | [ABBA, QoS](nas/nas-schema-mapping.md#phase3-witness) and [AP](newnas/newnas-schema-mapping.md#phase3-witness) witness sharing, conditions, repetition, nesting, lengths, counts and delegation boundaries. [P03](nas/nas-schema-mapping.md#phase3-exit) covers the Placement anchor and failure point. |
| 4 · Open items and evidence owners | Tracking met | Both instance reviews assign protocol, compilation, delegate and integration responsibilities with limits, evidence and status. Criterion 1 remains open. |
| 5 · Matrix, gaps and provenance | Deliverables met | Retain [input digests](../../experiments/poc/phase3/pins.json), both mappings and gap tables. #39 links source spans, candidate digests and plan artifacts by commit. Keep original defects distinct from candidate repairs. |

**Re-review of #7.** Confirm scope, then address only the differences under criterion 1. Preserve M–U1 and #28 identities, clauses, samples and counterexamples. For each changed or open item, join requirement, source, SourceContract, CoreSyntax IR and ProfilePlan by version, direction and use site. Trace nodes, edges and bindings back. Record derivations, delegate handoffs and the clause, impact, rejection phase and counterexample for each exclusion. Separate source correctness from handling. Indeterminate wire behavior, unjustified narrowing and unclassified omissions block exit. Reopen reviewed items only where inputs, rules or interpretation change.

**Before design sign-off.** #7 checks the design and representative witnesses for A5 admission and both A6 preservation steps. Guard availability, boundaries, error order, recovery, charging and failure atomicity need definite contracts. The 18,075 structural traces and 192,264 refusal thresholds in [NAS](nas/nas-schema-mapping.md#guarded-review) and [NEWNAS](newnas/newnas-schema-mapping.md#guarded-review) support only their projections. #8 PFCP starts after acceptance of #7. Overall sign-off also needs #9 engineering contracts, #10 independent review and explicit Owner acceptance. Early #9 authorization covers only architecture, Value Model and #43 output data model design. Implementation needs separate Owner authorization.

**Later acceptance.** Verify the selected parser, actual compilation and execution, recovery at arbitrary repetition and depth, rereads, delegate reservation and settlement, diagnostics, first error and every budget prefix during implementation. Track A7 Rust and A8 Python under #31. Verify peers, external value domains and procedures during interoperability testing. Revisit affected A4–A6 findings if evidence changes accepted bytes or outcomes.

## Boundary

- Protocol input snapshots belong under `examples/`.
- Protocol-specific validation plans, matrices, reports, extracted inventories, and schema/grammar analysis belong here. This includes the migrated NAS inventory under `docs/validation/nas/inventory/` and grammar records under `docs/validation/nas/grammar/`.
- Generic constructor semantics belong under `docs/design/generic-codec/`.
- Mathematical proof goals and formal proof evidence belong under `docs/verification/formal/`. Protocol-specific NAS inventories and grammar mapping are validation inputs under `docs/validation/nas/`.

A Schema structural check, a runtime test, and a formal proof are different evidence types. Never report one as another.
