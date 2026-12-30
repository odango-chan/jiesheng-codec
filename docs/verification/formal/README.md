# Formal Verification Framework

**Status:** PROPOSED · NOT A PROOF RESULT.

This directory owns the method for proving properties of the generic Codec design. It does not redefine constructors or runtime semantics. Formal obligation discovery proceeds concurrently with Language and Rust implementation design; see the [Language–Rust–formal assurance crosswalk](../../design/schema/language-implementation-proof.md).

[Feature review ledger](traceability/TRACEABILITY.md#codec-review) · [Joint review](../../design/schema/language-implementation-proof.md)

[Directional presence obligations](formal-verification.md#presence-proof) · [NAS witnesses](../../validation/nas/nas-schema-mapping.md#presence-nas)

[Joint satisfiability and reachability](formal-verification.md#joint-proof) · [NAS audit](../../validation/nas/nas-schema-mapping.md#joint-nas)

[Length sets and child return](formal-verification.md#extent-proof) · [NAS counterexamples](../../validation/nas/nas-schema-mapping.md#extent-nas)

[Reconstruction obligations](formal-verification.md#rebuild-proof) · [Source comparison](../../validation/nas/nas-schema-mapping.md#rebuild-nas)

[Compact PB and ASN.1 relations](formal-verification.md#syntax-proof) · [Field comparison](../../validation/nas/nas-schema-mapping.md#syntax-nas)

[Implicit structural compilation](formal-verification.md#es-proof) · [Instances](../../validation/nas/nas-schema-mapping.md#es-tests)

[Placement elimination](formal-verification.md#pe-proof) · [Instances](../../validation/nas/nas-schema-mapping.md#pe-tests)

[Unified object rows and path termination](formal-verification.md#ub-proof) · [Instances](../../validation/nas/nas-schema-mapping.md#ub-tests)

[Object sets and empty branches](formal-verification.md#oc-proof) · [Instance evidence](../../validation/nas/nas-schema-mapping.md#oc-tests)

[Open types](formal-verification.md#ot-proof) · [Instance evidence](../../validation/nas/nas-schema-mapping.md#ot-tests)

[Joint selection](formal-verification.md#jr-proof) · [Instance evidence](../../validation/nas/nas-schema-mapping.md#jr-tests)

[Unit and miss](formal-verification.md#cu-proof) · [Instance evidence](../../validation/nas/nas-schema-mapping.md#cu-tests)

[Lists and incomplete paths](formal-verification.md#rp-proof) · [Instance evidence](../../validation/nas/nas-schema-mapping.md#rp-tests)

[Registry and list presence](formal-verification.md#rg-proof) · [NAS counterexamples](../../validation/nas/nas-schema-mapping.md#rg-tests)

[Rule keys, size domains and order](formal-verification.md#keys-proof) · [NAS evidence](../../validation/nas/nas-schema-mapping.md#keys-tests)

[Field defaults and use-site overrides](formal-verification.md#field-proof) · [NAS differential tests](../../validation/nas/nas-schema-mapping.md#field-tests)

[Rule associations and selector scope](formal-verification.md#rel-proof) · [NAS tests](../../validation/nas/nas-schema-mapping.md#rel-tests)

[Scalar and role obligations](formal-verification.md#scalar-proof) · [Finite tests](../../validation/nas/nas-schema-mapping.md#scalar-tests)

[Bit inference obligations](formal-verification.md#bit-proof) · [Mask tests](../../validation/nas/nas-schema-mapping.md#bit-tests)

[PB surface obligations](formal-verification.md#surface-proof) · [Full comparison](../../validation/nas/nas-schema-mapping.md#surface-nas)

[Inheritance obligations](formal-verification.md#inherit-proof) · [Compiled evidence](../../validation/nas/nas-schema-mapping.md#inherit-pb)

[A1–A4 assurance](formal-verification.md#assurance-layers) · [Row assignments](traceability/TRACEABILITY.md#v1-claims) · [Composition audit](../../design/generic-codec/grammar-coverage.md#v1-checks)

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

- Derive obligations from the independent Load, Encode, Decode, rejection and resource specifications in the semantic contract.
- Define correctness properties and proof obligations, including T0–T8.
- Establish constructor-level proof strategies and composition/induction requirements.
- Define source-to-IR-to-Plan and Rust-refinement proof boundaries.
- Derive feature-level obligations from Rust representations, ownership, state transitions, errors and resource contracts while those designs are being developed.
- Distinguish generic engine theorems from per-Profile conformance obligations.
- Record assumptions, exclusions, counterexamples, and evidence requirements.

## Ownership boundary

The generic design's [semantic-contracts.md](../../design/schema/semantic-contracts.md) is the only normative owner of CoreSyntax and ProfilePlan meaning. This directory states what must be proved about those definitions. It must not create a competing semantic definition.

Lean is an optional future proof assistant. Formal proof completion is not a prerequisite for engineering-design acceptance unless the Owner changes that decision.
