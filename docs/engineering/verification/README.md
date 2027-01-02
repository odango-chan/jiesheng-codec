# Formal Verification Framework

[Current obligations](traceability/TRACEABILITY.md#assurance-map) · A4-COMMON-003 · A4-COMMON-004 · A4-COMMON-005

**Status:** PROPOSED · NOT A PROOF RESULT.

This directory owns the method for proving properties of the generic Codec design. It does not redefine constructors or runtime semantics. Formal obligation discovery proceeds concurrently with Language and Rust implementation design; see the [Language–Rust–formal assurance crosswalk](../language/language-implementation-proof.md).

[Final proof outline](reviews/PROOF-OUTLINE-2026-12-30.md) · [A0–A8 proof plan](formal-verification.md#assurance-layers) · [Input coverage](formal-verification.md#coverage-proof) · [Compilation and refinement](formal-verification.md#choice-proof) · [Existing obligations](traceability/TRACEABILITY.md#assurance-map) · [End-to-end checks](formal-verification.md#delivery-audit)

## Reading order

1. [Formal model and proof obligations](formal-verification.md) · [Rust source refinement](formal-verification.md#rust-source) · [Binding examples](traceability/TRACEABILITY.md#rust-binding) · [Non-interference and fidelity of formatted views](formal-verification.md#output-proof) · [Detail records](formal-verification.md#detail-proof) · [Lifetime and budgets](formal-verification.md#lifetime-proof) · [Freeze review](formal-verification.md#freeze-proof) · [Public API](formal-verification.md#public-api-proof) · [Installed bindings](formal-verification.md#binding-proof) · [Artifact fidelity](formal-verification.md#descriptor-proof) · [Formats](formal-verification.md#format-proof) · [One-document projection](formal-verification.md#single-view-proof) · [Release and rollback](formal-verification.md#last-reader-proof) · [Dump retirement](formal-verification.md#dump-release-proof) · [Storage refinement](formal-verification.md#storage-proof) · [Bitmap addressing](formal-verification.md#rank-proof) · [Private construction](formal-verification.md#builder-proof) · [Byte ownership](formal-verification.md#payload-proof)
2. [Generic Codec semantic contracts](../language/semantic-contracts.md)
3. [Generic grammar and source lowering](../architecture/grammar-coverage.md)
4. [Protocol-instance validation](../profiles/README.md)

## Evidence indexes

- [Theorem inventories](inventories/LEAN-THEOREM-INVENTORY.md): theorem declarations, assumption matrix, and theorem-family reconciliation.
- [Traceability ledger](traceability/TRACEABILITY.md): the canonical T0–T8 / F01–F08 cross-artifact ledger.
- [Reviews and audits](reviews/): dated review records and their reviewed baselines.
- [Design history](../../archive/proof-history/): superseded proposals retained for historical comparison only.

## Scope

- Define independent mathematical specifications for Load, Encode, Decode, rejection, and resource behavior.
- Define correctness properties and proof obligations, including T0–T8.
- Establish constructor-level proof strategies and composition/induction requirements.
- Define source-to-IR-to-Plan and Rust-refinement proof boundaries.
- Derive feature-level obligations from Rust representations, ownership, state transitions, errors and resource contracts while those designs are being developed.
- Distinguish generic engine theorems from per-Profile conformance obligations.
- Record assumptions, exclusions, counterexamples, and evidence requirements.

## Ownership boundary

The generic design's [semantic-contracts.md](../language/semantic-contracts.md) is the only normative owner of CoreSyntax and ProfilePlan meaning. This directory states what must be proved about those definitions. It must not create a competing semantic definition.

[Phase 1](formal-verification.md#proof-start) prioritizes six of the 22 authorized Language V1 obligations. See the [current scope and residuals](traceability/TRACEABILITY.md#lean-phase-one), [Lean sources](../../../formal/lean/) and [CI command](../repository/repository-architecture.md#lean-check). Engineering acceptance remains independent of Lean completion.
