# Jiesheng Codec — Design Index

**Directory purpose:** authoritative human-facing engineering design.  
**Overall status:** IN PROGRESS · NOT ACCEPTED · NOT FROZEN.  
This title describes the directory's purpose. It does not claim the design is complete.

## How to use this directory

Each topic has one owner document. Read the owner for its normative contract. Review reports record findings; they do not silently replace contracts. Protocol mapping demonstrates source coverage; it does not prove the generic engine.

## Document register

| Topic | Canonical owner | Status | Chinese counterpart | Depends on |
|---|---|---|---|---|
| Architecture and lifecycle | [architecture.md](architecture.md) | SPECIFIED / review pending | [architecture.zh-CN.md](architecture.zh-CN.md) present | Schema contract, semantic contracts |
| Source Schema and Descriptor contract | [schema-contract.md](schema-contract.md) | SPECIFIED / review pending | [schema-contract.zh-CN.md](schema-contract.zh-CN.md) present | Architecture |
| CoreSyntax and normalized plan | [core-model-design.md](core-model-design.md) | PROPOSED / reconcile | Missing | Schema contract, semantic contracts |
| Constructor semantics and composition | [semantic-contracts.md](semantic-contracts.md) | PROPOSED / reconcile | Missing | Core model, Schema contract |
| Grammar inventory and source lowering | [grammar-coverage.md](grammar-coverage.md) | PROPOSED / gaps open | [grammar-coverage.zh-CN.md](grammar-coverage.zh-CN.md) present | Semantic contracts, NAS mapping |
| Independent correctness/proof plan | [formal-verification.md](formal-verification.md) | PROPOSED / reconcile | Missing | Semantic contracts |
| Rust runtime contract | [rust-runtime.md](rust-runtime.md) | PROPOSED / reconcile | Missing | Architecture, semantic contracts |
| Wire/Primitive/Sequence worked design | [wire-primitives-design.md](wire-primitives-design.md) | SPECIFIED / review findings open | Missing | Semantic contracts |
| NAS source mapping | [nas-schema-mapping.md](nas-schema-mapping.md) | SPECIFIED / coverage gaps open | [nas-schema-mapping.zh-CN.md](nas-schema-mapping.zh-CN.md) present | Schema contract, grammar |
| NAS framing | [nas-framing.md](nas-framing.md) | PROPOSED / reconcile | [nas-framing.zh-CN.md](nas-framing.zh-CN.md) present | Architecture, NAS mapping |
| Protocol roadmap | [../../protocol-roadmap.md](../../protocol-roadmap.md) | PROPOSED | [../../protocol-roadmap.zh-CN.md](../../protocol-roadmap.zh-CN.md) present | Architecture, protocol mappings |
| Overall design review | [reviews/generic-design-review-2026-12-28.md](reviews/generic-design-review-2026-12-28.md) | REVIEWED · CHANGES REQUIRED | Missing | All design owners |

## Ownership boundaries

- Architecture owns project goals, lifecycle, component boundaries, and stage gates.
- Schema contract owns the source DescriptorSet/custom-option contract and Load input boundary.
- Core model owns the CoreSyntax grammar and normalized plan data model.
- Semantic contracts own constructor behavior, state transitions, composition, rejection, resources, and abstract correctness relations.
- Grammar coverage owns the finite inventory, source-to-constructor mapping, and coverage accounting. It must not redefine constructor semantics.
- Formal verification owns proof goals, assumptions, theorem dependency, and proof acceptance criteria. It must not redefine runtime semantics.
- Rust runtime owns the Rust-facing refinement/API contract. It must not introduce new wire semantics.
- NAS mapping/framing own only protocol-instance facts and mappings.
- Review documents own findings and dispositions, not duplicate normative definitions.

## Evidence and local examples

- Pinned NAS and NEWNAS Schema inputs: [examples/README.md](../../../examples/README.md).
- Historical audits, theorem inventories, Lean artifacts, and traceability: [references/formal-verification/](../../../references/formal-verification/).
- Source snapshots are copied into this repository. The external source commits are recorded in the examples provenance register.

## Acceptance gate

The design is ready for Owner acceptance only after every owner document is reconciled, all blocking/high review findings are resolved or explicitly excluded with justification, the complete NAS mapping is checked against the pinned local snapshot, PFCP reuse/gaps are documented, and an independent overall review accepts the complete document set.

No Rust implementation is authorized before explicit Owner approval.
