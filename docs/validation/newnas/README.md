# NEWNAS Validation

**RV-05/06/07 · Static source witness.** Descriptor and runtime conformance pending.

NEWNAS is a second Schema instance used to test whether a different NAS-family description contract can be loaded and lowered into the same protocol-neutral CoreSyntax without NEWNAS-specific branches in the generic core.

## Pinned input

Use the local snapshot at [examples/NEWNAS](../../../examples/NEWNAS/README.md). Its provenance and file list are recorded in [examples/README.md](../../../examples/README.md).

The NEWNAS Schema, Options, common types, and Registry must be loaded as an isolated SourceContract. Do not mix them with NAS Schema 2.4.0 / Registry v8.

## Entry length and branch identity

The [isolated v6 registry](../../../examples/NEWNAS/schema/nas_rules.proto) has 496 rule declarations, eight with `R-NEWNAS-` IDs. [NewNasApContainer.entries](../../../examples/NEWNAS/schema/nas_newnas.proto) uses `R-NEWNAS-AP-CONTAINER-LAYOUT` and `R-NEWNAS-AP-CONTAINER-ENTRY-LAYOUT`. Under v0.5 §§4.5 and 5.1, map the outer value to C3 + C6 until its exact end. Within each entry frame, bind the two-octet type as a sibling fact for C4. The two-octet length bounds only the body.

**NN-P.** Type 256 selects `intent` without a second read. For one opaque payload octet, `R-NEWNAS-AP-CONTAINER-ENTRY-LENGTH` gives 6 + 1 = 7. Encode measures 11 entry octets including the prefix. Decode returns one indexed item, six fixed body octets and the one remaining octet under `R-NEWNAS-APPLICATION-PAYLOAD`. **NN-X.** Length 5 cannot hold the fixed body. Length 7 with only 6 available truncates. A conflicting oneof fails Encode. A v8 options/registry mix fails Load. Empty payload legality, flag semantics, byte order evidence and maximum bounds remain open.

## Planned checks

1. Verify Descriptor and custom-option parsing, including unknown-option preservation.
2. Validate the NEWNAS SourceContract and its own Registry references.
3. Lower the pinned Schema into CoreSyntax IR without protocol-specific core branches.
4. Instantiate a ProfilePlan and inspect message/IE dispatch and shared subplans.
5. Classify source correctness separately from handling disposition.
6. Record every unsupported item, generic gap, normalization, and delegated boundary.

This validation tests Schema Language and lowering generality. It does not replace NAS validation, PFCP validation, or generic formal proofs.
