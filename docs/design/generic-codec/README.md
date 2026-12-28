# Jiesheng Codec — Generic Design

**Status:** IN PROGRESS · NOT ACCEPTED · NOT FROZEN.

This directory owns the protocol-neutral engineering design of the generic Codec. It defines what the engine is, how Schema descriptions become executable plans, and how the engine behaves. It is the primary design authority.

## Reading order

1. [Architecture](architecture.md)
2. [ASN.1-aligned type model and encoding rules](type-system-and-encoding-rules.md)
3. [End-to-end derivation and instantiation](derivation-and-instantiation.md)
4. [Schema Language and Descriptor contract](schema-contract.md)
5. [CoreSyntax grammar, lowering, and source coverage](grammar-coverage.md)
6. [Generic semantic contracts](semantic-contracts.md)
7. [Rust runtime refinement design](rust-runtime.md)
8. [Wire/Primitive/Sequence worked design](wire-primitives-design.md)
9. [NAS validation](../../validation/nas/README.md)
10. [Formal verification framework](../../verification/formal/README.md)
11. [Protocol roadmap](../../protocol-roadmap.md)

## Canonical document register

| Topic | Sole owner | Status |
|---|---|---|
| Goals, lifecycle, architecture, stage gates | [architecture.md](architecture.md) | DESIGN BASELINE / overall review pending |
| ASN.1-aligned abstract type/value model, encoding-rule profiles, BER semantics, future PER information requirements | [type-system-and-encoding-rules.md](type-system-and-encoding-rules.md) | PROPOSED / architecture review required |
| Requirement extraction, derivation, and bidirectional traceability | [derivation-and-instantiation.md](derivation-and-instantiation.md) | PROPOSED / overall review pending |
| Versioned Schema Language, Descriptor, Options, Registry, provenance | [schema-contract.md](schema-contract.md) | PROPOSED / reconcile with local examples |
| CoreSyntax Grammar/IR, source lowering, grammar coverage | [grammar-coverage.md](grammar-coverage.md) | PROPOSED / gaps open |
| Typed domains, constructors, composition, rejection, resources, EncSpec/DecSpec | [semantic-contracts.md](semantic-contracts.md) | PROPOSED / review required |
| Rust API, ownership, errors, resources, refinement mapping | [rust-runtime.md](rust-runtime.md) | PROPOSED / no implementation authorization |
| Wire/Primitive/Sequence worked design | [wire-primitives-design.md](wire-primitives-design.md) | WORKED DESIGN / subordinate to semantic contracts |
| Overall design review | [reviews/generic-design-review-2026-12-28.md](reviews/generic-design-review-2026-12-28.md) | REVIEWED / CHANGES REQUIRED |
| Documentation consistency audit | [reviews/document-consistency-audit-2026-12-28.md](reviews/document-consistency-audit-2026-12-28.md) | PARTIAL PASS / open items |

## Ownership boundaries

- This directory owns the generic Codec engineering design and its protocol-neutral semantic contracts.
- Protocol-specific facts, mappings, and conformance results belong under [docs/validation/](../../validation/README.md).
- Mathematical proof goals, proof obligations, and proof strategy belong under [docs/verification/formal/](../../verification/formal/README.md).
- The type-system and encoding-rules document owns the abstract type/value model and profile separation. The semantic contract owns CoreSyntax Grammar/IR operational semantics, ProfilePlan execution, composition, rejection, resources, and independent Encode/Decode relations.
- Review reports record findings and dispositions. They do not create alternative normative definitions.
- Historical inventories, theorem artifacts, and imported evidence remain under `references/formal-verification/`.

## Local protocol inputs

Pinned NAS and NEWNAS Schema inputs are stored under [examples/](../../../examples/README.md). Use those local snapshots. Do not require another repository to read or load them.

## Acceptance gate

The whole generic design must be reconciled, independently reviewed, and explicitly accepted by the Owner before Rust implementation begins. A completed chapter, constructor, worked example, or vertical slice is not authorization.
