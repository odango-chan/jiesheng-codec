# NAS Validation

[Jiesheng source](../../../../examples/NAS/README.md) · [Original test input](../../../../tests/fixtures/upstream/NAS/README.md)

**Status.** [#7 accepted within scope](../README.md#phase3-review). Clause-level work outside the declared subset and complete conformance remain open. See [the source register](../../../../tests/fixtures/upstream/README.md) before comparing a historical descriptor digest with a new build.

[Phase 3 delta](nas-schema-mapping.md#phase3-delta) · [A4 sites and counterexamples](nas-schema-mapping.md#a4-delta) · [Three corrections and reverse coverage](nas-schema-mapping.md#a4-repair) · [A4 reverse checks and gaps](nas-schema-mapping.md#a4-closeout) · [Delegated boundaries](delegated-structure-inventory.md#a4-handoff)

[NAS A4 final review](nas-schema-mapping.md#nas-acceptance) · [Owner editions and domains](delegated-structure-inventory.md#owner-review)

[SOR shapes and restricted filter paths](incomplete-rule-impact-audit.md#a4-restricted)

[Four prefix decisions](nas-framing.md#conflicts) · RC1 bounds the selected uses and retains the Relay discrepancy.

## Canonical documents

- [NAS Schema mapping](nas-schema-mapping.md): source inventory, readiness, per-item mapping requirements, and minimal-change procedure.
- [NAS framing facts](nas-framing.md): frame categories, byte/bit consumption, and source-derived examples.
- [SEMANTIC_ONLY condition audit](semantic-only-condition-audit.md): Registry v8 classification, no-Context boundary, and the 258-rule machine-readable inventory.
- [INCOMPLETE rule impact audit](incomplete-rule-impact-audit.md): exact nested message/field paths and conditional coverage impact for all three Registry v8 incomplete rules.
- [Delegated Structure inventory](delegated-structure-inventory.md): Registry v8 readiness/boundary counts and the 123 field-level references to 115 delegated-structure rules.

[Generated classes and X — review draft](nas-schema-mapping.md#pb-value-review) · Reuses M–U1 evidence to assess interface changes after removing derived fields.

## Evidence indexes

[Rules](schema-rules-v8.csv) · [Fields](schema-fields-v8.csv) · [Origin paths](schema-paths-v8.csv) · [Step 8 reading guide](nas-schema-mapping.md)

- [Placement segments and boundary cases](placement-vectors.json) records candidate mappings, inputs and expected offsets for ten rules.
- [NAS source inventory](inventory/README.md): 54 numbered workbook sheets, framing detail, and source-workbook provenance.
- [NAS grammar source records](grammar/README.md): extracted Options, Rule, Layout Step, and reference records.

## Inputs

Use the pinned local Schema snapshot at [tests/fixtures/upstream/NAS](../../../../tests/fixtures/upstream/NAS/README.md), with provenance recorded in [tests/fixtures/upstream/README.md](../../../../tests/fixtures/upstream/README.md). Do not use a floating external branch as an input dependency.

## Evidence boundary

The recorded Descriptor/Schema structural verification results are Schema evidence only. They do not establish complete NAS binary Decode/Encode correctness or prove the generic engine. Preserve INCOMPLETE, SEMANTIC_ONLY, DELEGATED, and rights-status caveats in every readiness report.

The generic constructors and their semantics are owned by [Generic Codec Design](../../architecture/README.md). The proof obligations are owned by [Formal Verification](../../verification/README.md).
