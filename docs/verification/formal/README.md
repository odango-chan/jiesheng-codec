# Formal Verification Framework

[Current obligations](traceability/TRACEABILITY.md#assurance-map) · A4-COMMON-003 · A4-COMMON-004 · A4-COMMON-005

**Status:** PROPOSED · NOT A PROOF RESULT.

This directory owns the method for proving properties of the generic Codec design. It does not redefine constructors or runtime semantics. Formal obligation discovery proceeds concurrently with Language and Rust implementation design; see the [Language–Rust–formal assurance crosswalk](../../design/schema/language-implementation-proof.md).

[Final proof outline](reviews/PROOF-OUTLINE-2026-12-30.md) · [A0–A8 proof plan](formal-verification.md#assurance-layers) · [Input coverage](formal-verification.md#coverage-proof) · [Compilation and refinement](formal-verification.md#choice-proof) · [Existing obligations](traceability/TRACEABILITY.md#assurance-map) · [End-to-end checks](formal-verification.md#delivery-audit)

## Technical report

- [From Messages to Proofs](report/README.md): [Chinese PDF](report/out/jiesheng-codec-formal-verification.zh-CN.pdf), [English PDF](report/out/jiesheng-codec-formal-verification.en.pdf), and [build and maintenance notes](report/README.md).
- [Quality record](report/QA-2026-12-31.md) for the reviewed edition.

The report is an explanatory publication of the accepted method, not a new source of obligations or proof status.

## Reading order

1. [Formal model and proof obligations](formal-verification.md)
2. [Generic Codec semantic contracts](../../design/schema/semantic-contracts.md)
3. [Generic grammar and source lowering](../../design/generic-codec/grammar-coverage.md)
4. [Protocol-instance validation](../../validation/README.md)

## Evidence indexes

- [Theorem inventories](inventories/LEAN-THEOREM-INVENTORY.md): theorem declarations, assumption matrix, and theorem-family reconciliation.
- [Traceability ledger](traceability/TRACEABILITY.md): the canonical T0–T8 / F01–F08 cross-artifact ledger.
- [Reviews and audits](reviews/): dated review records and their reviewed baselines.
- [Design history](history/): superseded proposals retained for historical comparison only.

## Scope

- Define independent mathematical specifications for Load, Encode, Decode, rejection, and resource behavior.
- Define correctness properties and proof obligations, including T0–T8.
- Establish constructor-level proof strategies and composition/induction requirements.
- Define source-to-IR-to-Plan and Rust-refinement proof boundaries.
- Derive feature-level obligations from Rust representations, ownership, state transitions, errors and resource contracts while those designs are being developed.
- Distinguish generic engine theorems from per-Profile conformance obligations.
- Record assumptions, exclusions, counterexamples, and evidence requirements.

## Ownership boundary

The generic design's [semantic-contracts.md](../../design/schema/semantic-contracts.md) is the only normative owner of CoreSyntax and ProfilePlan meaning. This directory states what must be proved about those definitions. It must not create a competing semantic definition.

Lean is an optional future proof assistant. Formal proof completion is not a prerequisite for engineering-design acceptance unless the Owner changes that decision.
