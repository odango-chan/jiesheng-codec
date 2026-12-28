# Jiesheng Codec — Design Index

**Status:** IN PROGRESS · NOT ACCEPTED · NOT FROZEN.  
This is the authoritative document ownership register. Each topic has one normative owner.

## Reading order

1. [Architecture](architecture.md)
2. [End-to-end derivation and instantiation](derivation-and-instantiation.md)
3. [Schema and Descriptor contract](schema-contract.md)
4. [Grammar coverage](grammar-coverage.md) and [NAS mapping](nas-schema-mapping.md)
5. [Generic semantic contracts](semantic-contracts.md)
6. [Independent proof plan](formal-verification.md)
7. [Rust refinement contract](rust-runtime.md)
8. [Wire/Primitive worked design](wire-primitives-design.md)
9. [Protocol roadmap](../../protocol-roadmap.md)

## Normative register

| Topic | Sole owner | Status | Chinese counterpart | Depends on |
|---|---|---|---|---|
| Goals, lifecycle, architecture, stage gates | [architecture.md](architecture.md) | SPECIFIED / overall review pending | [architecture.zh-CN.md](architecture.zh-CN.md) | Schema and semantics |
| End-to-end derivation from protocol requirements through Schema/CoreSyntax to Plan instantiation | [derivation-and-instantiation.md](derivation-and-instantiation.md) | PROPOSED / major first-round revisions complete; overall review pending | [derivation-and-instantiation.zh-CN.md](derivation-and-instantiation.zh-CN.md) | Architecture, Schema, grammar, NAS mapping, semantics |\n| Schema Language versioning, DescriptorSet, options, Registry, provenance, Load input | [schema-contract.md](schema-contract.md) | PROPOSED / reconcile with local examples | [schema-contract.zh-CN.md](schema-contract.zh-CN.md) | Architecture, derivation |
| Typed domains, CoreSyntax, constructor behavior, composition, rejection, resources, EncSpec/DecSpec | [semantic-contracts.md](semantic-contracts.md) | PROPOSED / review required | [semantic-contracts.zh-CN.md](semantic-contracts.zh-CN.md) | Schema contract |
| Source inventory, lowering map, coverage accounting | [grammar-coverage.md](grammar-coverage.md) | PROPOSED / gaps open | [grammar-coverage.zh-CN.md](grammar-coverage.zh-CN.md) | Semantics, NAS mapping |
| NAS mapping/readiness | [nas-schema-mapping.md](nas-schema-mapping.md) | SPECIFIED / gaps open | [nas-schema-mapping.zh-CN.md](nas-schema-mapping.zh-CN.md) | Schema, grammar |
| NAS framing facts/examples | [nas-framing.md](nas-framing.md) | PROPOSED / source reconciliation pending | [nas-framing.zh-CN.md](nas-framing.zh-CN.md) | Semantics, local NAS |
| T0–T8 proof goals and acceptance | [formal-verification.md](formal-verification.md) | PROPOSED / no proof claim | [formal-verification.zh-CN.md](formal-verification.zh-CN.md) | Semantics |
| Rust API, ownership, error/resource, refinement mapping | [rust-runtime.md](rust-runtime.md) | PROPOSED / no implementation authorization | [rust-runtime.zh-CN.md](rust-runtime.zh-CN.md) | Architecture, semantics |
| Wire/Primitive/Sequence worked slice | [wire-primitives-design.md](wire-primitives-design.md) | WORKED DESIGN / subordinate to semantics | [wire-primitives-design.zh-CN.md](wire-primitives-design.zh-CN.md) | Semantics |
| NAS-first/PFCP-second sequencing | [../../protocol-roadmap.md](../../protocol-roadmap.md) | PROPOSED | [../../protocol-roadmap.zh-CN.md](../../protocol-roadmap.zh-CN.md) | Architecture, mappings |
| Independent design review | [reviews/generic-design-review-2026-12-28.md](reviews/generic-design-review-2026-12-28.md) | REVIEWED · CHANGES REQUIRED | [reviews/generic-design-review-2026-12-28.zh-CN.md](reviews/generic-design-review-2026-12-28.zh-CN.md) | All owners |
| Documentation consistency audit | [reviews/document-consistency-audit-2026-12-28.md](reviews/document-consistency-audit-2026-12-28.md) | PARTIAL PASS · open items | Missing | All docs |
| POC/benchmark evidence | [../../poc-plan.md](../../poc-plan.md), [../../benchmark-methodology.md](../../benchmark-methodology.md), [../../benchmark-results-2026-12-28.md](../../benchmark-results-2026-12-28.md) | EVIDENCE ONLY | Not required | None |

## Ownership boundaries

- Architecture owns goals, lifecycle, component boundaries, and stage gates.
- Derivation and instantiation owns the end-to-end reasoning path from protocol requirements through Schema and CoreSyntax to concrete Plan instances. It does not redefine any layer's detailed contract.\n- Schema contract owns source Descriptor/options/provenance and the Load input boundary.
- Semantic contracts are the sole normative owner for CoreSyntax Grammar/IR, ProfilePlan, typed domains, and constructor meaning, constructor execution, composition, rejection, resources, and independent Encode/Decode relations.
- Grammar coverage counts and maps source constructs. It does not redefine semantics.\n- NAS mapping records per-item facts and dispositions for the pinned NAS Schema. It does not own the cross-layer derivation workflow.
- NAS mapping/framing contain protocol-instance facts only.
- Formal verification states proof obligations against the semantic contracts. It must not restate them as a competing model.
- Rust runtime maps accepted contracts to Rust APIs and refinement obligations. It must not add wire semantics.
- Wire/Primitive/Sequence is a worked engineering slice. If it conflicts with semantic contracts, the latter owns the meaning.
- Review reports record findings and dispositions, not normative definitions.

## Historical and supporting material

- The earlier overlapping [Core Model proposal](../../../references/formal-verification/design-history/core-model-design-2026-12-28.md) is retained for provenance only. It is not a second semantic authority.
- Historical audits, theorem inventories, Lean artifacts, and traceability live under [references/formal-verification/](../../../references/formal-verification/).
- POC and benchmark reports are evidence, not protocol semantics or correctness proofs.

## Local examples

- Pinned NAS and NEWNAS inputs: [examples/README.md](../../../examples/README.md).
- Use local copies for design/build work. External source commits are recorded only for immutable provenance.

## Acceptance gate

Owner acceptance requires all normative owners to be reconciled; blocking/high review findings resolved or justified; NAS mapped against the pinned local snapshot; PFCP reuse/gaps documented independently; missing Chinese counterparts completed or explicitly excluded; and an independent overall review accepted.

No Rust implementation is authorized before explicit Owner approval.
