# NEWNAS Validation

[Jiesheng source](../../../../examples/NEWNAS/README.md) · [Original test input](../../../../tests/fixtures/upstream/NEWNAS/README.md)

**Status:** [Instance mapping](newnas-schema-mapping.md) owns input repair, descriptor witnesses and outstanding checks. The snapshot and [v0.5 candidate](newnas-schema-mapping.md#candidate-v05) compile separately.

[A4 decisions](newnas-schema-mapping.md#a4-acceptance) · [Cross-message coverage](newnas-schema-mapping.md#fragment-coverage) · Restricted structural checks pass. Protocol reassembly BLOCKED. Live E2E NOT_RUN.

NEWNAS is a second Schema instance used to test whether a different NAS-family description contract can be loaded and lowered into the same protocol-neutral CoreSyntax without NEWNAS-specific branches in the generic core.

## Pinned input

Use the local snapshot at [tests/fixtures/upstream/NEWNAS](../../../../tests/fixtures/upstream/NEWNAS/README.md). Its provenance and file list are recorded in [tests/fixtures/upstream/README.md](../../../../tests/fixtures/upstream/README.md).

The NEWNAS Schema, Options, common types, and Registry must be loaded as an isolated SourceContract. Do not mix them with NAS Schema 2.4.0 / Registry v8.

## Planned checks

1. Verify Descriptor and custom-option parsing, including unknown-option preservation.
2. Validate the NEWNAS SourceContract and its own Registry references.
3. Lower the pinned Schema into CoreSyntax IR without protocol-specific core branches.
4. Instantiate a ProfilePlan and inspect message/IE dispatch and shared subplans.
5. Classify source correctness separately from handling disposition.
6. Record every unsupported item, generic gap, normalization, and delegated boundary.

This validation tests Schema Language and lowering generality. It does not replace NAS validation, PFCP validation, or generic formal proofs.
