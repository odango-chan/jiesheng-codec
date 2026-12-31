# Jiesheng Codec — Generic Design

**Status:** Overall design in progress. Language V1 is frozen within #10 A. See the [scope register](../README.md#status).

This register identifies the owners of the protocol-neutral engineering design of the generic Codec. It defines what the engine is, how Schema descriptions become executable plans, and how the engine behaves. It is the primary design authority.

[Write an RC1 Schema](../language/language-design.md) · [Packet and composition matrix](grammar-coverage.md#composition) · [Assurance impact](../language/language-implementation-proof.md)

## Reading order

The Schema Language to Rust implementation and formal-assurance relationship is defined in the [crosswalk](../language/language-implementation-proof.md). Language design, Rust design and feature-level formalization proceed iteratively in parallel; this does not itself authorize production implementation.


1. [Architecture](architecture.md)
2. [End-to-end derivation and instantiation](derivation-and-instantiation.md)
3. [Schema Language and Descriptor contract](schema-contract.md)
4. [CoreSyntax grammar, lowering, and source coverage](grammar-coverage.md)
5. [Generic semantic contracts](../language/semantic-contracts.md)
6. [Rust runtime refinement design](../runtime/rust-runtime.md)
7. [Wire/Primitive/Sequence worked design](wire-primitives-design.md)
8. [NAS validation](../profiles/nas/README.md)
9. [Formal verification framework](../verification/README.md)
10. [Protocol roadmap](../profiles/roadmap.md)

## Canonical document register

| Topic | Sole owner | Status |
|---|---|---|
| Goals, lifecycle, architecture, stage gates | [architecture.md](architecture.md) | DESIGN BASELINE / overall review pending |
| Requirement extraction, derivation, and bidirectional traceability | [derivation-and-instantiation.md](derivation-and-instantiation.md) | PROPOSED / overall review pending |
| Descriptor, registry version and source boundary | [source contract](schema-contract.md) | RC1 PROPOSED |
| Author syntax / type constraints / encoding parameters / compilation steps | [Language](../language/language-design.md) / [types](../language/type-system.md) / [encoding](../language/encoding-rules.md) / [compilation](../language/compilation-design.md) | RC1 PROPOSED |
| Constructor decisions, coverage and composition matrix | [matrix](grammar-coverage.md) | RC1 PROPOSED |
| Typed domains, constructors, composition, rejection, resources, EncSpec/DecSpec | [semantic-contracts.md](../language/semantic-contracts.md) | PROPOSED / review required |
| Rust API, ownership, errors, resources, [Value Model](../runtime/rust-runtime.md#value-model), [storage](../runtime/rust-runtime.md#value-storage), [ordered blocks](../runtime/rust-runtime.md#rank-layout), [Private construction](../runtime/rust-runtime.md#builder), [Byte ownership](../runtime/rust-runtime.md#payload), [Formatted Output](../runtime/rust-runtime.md#formatted-output), [Detail records](../runtime/rust-runtime.md#detail-layout), [Lifetime and budgets](../runtime/rust-runtime.md#lifetime), [Freeze review](../runtime/rust-runtime.md#freeze-review), [Public API](../runtime/rust-runtime.md#public-api), [Formats](../runtime/rust-runtime.md#format-contract), [Dump 2.0](../runtime/rust-runtime.md#dump-layout) · [Markers](../runtime/rust-runtime.md#format-decision) · [Complete examples](../runtime/rust-runtime.md#format-examples) and refinement mapping | [rust-runtime.md](../runtime/rust-runtime.md) | PROPOSED / no implementation authorization |
| Python, PyO3 and SKILL Python navigation | [Repository architecture](../repository/repository-architecture.md#python-rust-binding) | Proposal / #13 |
| Language-to-Rust mapping and concurrent proof obligations | [language-implementation-proof.md](../language/language-implementation-proof.md) | PROPOSED / cross-cutting design contract |
| Wire/Primitive/Sequence worked design | [wire-primitives-design.md](wire-primitives-design.md) | WORKED DESIGN / subordinate to semantic contracts |
| Overall design review | [reviews/generic-design-review-2026-12-28.md](../../archive/design-reviews/generic-design-review-2026-12-28.md) | REVIEWED / CHANGES REQUIRED |
| Documentation consistency audit | [reviews/document-consistency-audit-2026-12-28.md](../../archive/design-reviews/document-consistency-audit-2026-12-28.md) | PARTIAL PASS / open items |

## Ownership boundaries

- This directory owns the generic Codec engineering design and its protocol-neutral semantic contracts.
- Protocol-specific facts, mappings, and conformance results belong under [docs/engineering/profiles/](../profiles/README.md).
- Mathematical proof goals, proof obligations, and proof strategy belong under [docs/engineering/verification/](../verification/README.md).
- The semantic contract is the sole owner of CoreSyntax Grammar/IR, ProfilePlan, typed domains, constructor execution, composition, rejection, resource semantics, and independent Encode/Decode relations.
- Review reports record findings and dispositions. They do not create alternative normative definitions.
- Historical inventories, theorem artifacts, and imported evidence remain under [docs/engineering/verification](../verification/README.md).

## Local protocol inputs

Pinned NAS and NEWNAS Schema inputs are stored under [upstream fixtures](../../../tests/fixtures/upstream/README.md). Use those local snapshots. Do not require another repository to read or load them.

## Acceptance gate

The whole generic design must be reconciled, independently reviewed, and explicitly accepted by the Owner before Rust implementation begins. A completed chapter, constructor, worked example, or vertical slice is not authorization.
