# Jiesheng Codec — Generic Design

**Status:** IN PROGRESS · NOT ACCEPTED · NOT FROZEN.

This directory owns the protocol-neutral engineering design of the generic Codec. It defines what the engine is, how Schema descriptions become executable plans, and how the engine behaves. It is the primary design authority.

## Joint design review

Start with the [seven review questions](../schema/language-implementation-proof.md) and the [feature ledger](../../verification/formal/traceability/TRACEABILITY.md#codec-review). Follow each ID across all four views. The numbered list below is a reference index.

[Language](../schema/language-design.md) · [Types](../schema/type-system.md) · [Encoding](../schema/encoding-rules.md) · [Compilation](../schema/compilation-design.md) · [Python / Rust](../repository/repository-architecture.md)

## Reading order


1. [Architecture](architecture.md)
2. [End-to-end derivation and instantiation](derivation-and-instantiation.md)
3. [Schema Language and Descriptor contract](schema-contract.md)
4. [CoreSyntax grammar, lowering, and source coverage](grammar-coverage.md)
5. [Generic semantic contracts](../schema/semantic-contracts.md)
6. [Rust runtime refinement design](rust-runtime.md)
7. [Wire/Primitive/Sequence worked design](wire-primitives-design.md)
8. [NAS validation](../../validation/nas/README.md)
9. [Formal verification framework](../../verification/formal/README.md)
10. [Protocol roadmap](../../protocol-roadmap.md)

## Canonical document register

| Topic | Sole owner | Status |
|---|---|---|
| Goals, lifecycle, architecture, stage gates | [architecture.md](architecture.md) | DESIGN BASELINE / overall review pending |
| Requirement extraction, derivation, and bidirectional traceability | [derivation-and-instantiation.md](derivation-and-instantiation.md) | PROPOSED / overall review pending |
| Versioned source contract, Descriptor, Options, Registry, provenance | [schema-contract.md](schema-contract.md) | PROPOSED / reconcile with local examples |
| Language principles, vocabulary and authoring | [Language design](../schema/language-design.md#asn1-principle) | Design direction / option bindings proposed |
| Type representations and value restrictions | [Type system](../schema/type-system.md) | PROPOSED |
| Wire declarations and composition | [Encoding rules](../schema/encoding-rules.md) | PROPOSED |
| Declaration checks and plan admission | [Compilation and loading](../schema/compilation-design.md) | PROPOSED |
| CoreSyntax source lowering and grammar coverage | [grammar-coverage.md](grammar-coverage.md) | PROPOSED / gaps open |
| CoreSyntax Grammar/IR, typed domains, constructors, composition, rejection, resources, EncSpec/DecSpec | [semantic-contracts.md](../schema/semantic-contracts.md) | PROPOSED / review required |
| Rust API, ownership, errors, resources, refinement mapping | [rust-runtime.md](rust-runtime.md) | PROPOSED / no implementation authorization |
| Language-to-Rust mapping and concurrent proof obligations | [language-implementation-proof.md](../schema/language-implementation-proof.md) | PROPOSED / cross-cutting design contract |
| Wire/Primitive/Sequence worked design | [wire-primitives-design.md](wire-primitives-design.md) | WORKED DESIGN / subordinate to semantic contracts |
| Overall design review | [reviews/generic-design-review-2026-12-28.md](reviews/generic-design-review-2026-12-28.md) | REVIEWED / CHANGES REQUIRED |
| Documentation consistency audit | [reviews/document-consistency-audit-2026-12-28.md](reviews/document-consistency-audit-2026-12-28.md) | PARTIAL PASS / open items |

## Ownership boundaries

- This directory owns the generic Codec engineering design and its protocol-neutral semantic contracts.
- Protocol-specific facts, mappings, and conformance results belong under [docs/validation/](../../validation/README.md).
- Mathematical proof goals, proof obligations, and proof strategy belong under [docs/verification/formal/](../../verification/formal/README.md).
- The grammar audit owns source coverage. The Schema semantic contract owns the mathematical meaning of the grammar, IR and execution.
- Review reports record findings and dispositions. They do not create alternative normative definitions.
- Historical proof evidence is indexed in [verification](../../verification/formal/README.md).

## Local protocol inputs

Pinned NAS and NEWNAS Schema inputs are stored under [examples/](../../../examples/README.md). Use those local snapshots. Do not require another repository to read or load them.

## Acceptance gate

The whole generic design must be reconciled, independently reviewed, and explicitly accepted by the Owner before Rust implementation begins. A completed chapter, constructor, worked example, or vertical slice is not authorization.
