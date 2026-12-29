# Formal Verification Framework

**Status:** PROPOSED · NOT A PROOF RESULT.

This directory owns the method for proving properties of the generic Codec design. It does not redefine constructors or runtime semantics. Formal obligation discovery proceeds concurrently with Language and Rust implementation design; see the [Language–Rust–formal assurance crosswalk](../../design/schema/language-implementation-proof.md).

## Reading order

1. [Formal model and proof obligations](formal-verification.md)
2. [Generic Codec semantic contracts](../../design/generic-codec/semantic-contracts.md)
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

The generic design's [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md) is the only normative owner of CoreSyntax and ProfilePlan meaning. This directory states what must be proved about those definitions. It must not create a competing semantic definition.

Lean is an optional future proof assistant. Formal proof completion is not a prerequisite for engineering-design acceptance unless the Owner changes that decision.

## NAS instance obligations

[NAS Profile](../../design/schema/nas-profile.md) owns the protocol-specific instantiation inputs. The existing T0–T8 definitions remain generic; NAS message/field conformance is tracked as instance evidence in the canonical traceability ledger, not as a duplicate theorem inventory.
