# 结绳 · Jiesheng Codec

A protocol-neutral, Schema-driven binary Codec engine, designed and implemented in Rust.

**Protocol order:** NAS first, PFCP second.  
**Correctness principle:** define protocol semantics independently, review the generic logic and composition, then establish that Rust conforms to the accepted design. Lean proofs are optional future assurance.  
**Go reference:** [odango-chan/nas-codec](https://github.com/odango-chan/nas-codec) is a reference and differential-testing baseline, not the specification or source of truth.

## Objective

Build one reusable engine with three lifecycle operations:

- **Load:** validate and compile a supported Schema/Descriptor into an immutable execution plan.
- **Decode:** interpret protocol wire bytes according to independently defined receive semantics.
- **Encode:** produce protocol wire bytes according to independently defined send semantics.

The core is protocol-neutral. NAS is the first protocol mapping and conformance target. Its full Schema already exists in ca-schemas. PFCP is second and must demonstrate that the abstractions are genuinely reusable. Protocol-specific rules belong in declarative metadata and narrow adapters, not message-name branches in the core.

The initial value model is Protobuf DescriptorSet plus versioned typed custom options/registry metadata. Protobuf describes structured values; it does not define NAS/PFCP wire encoding.

## Current state

The project is in the complete-design phase. No Rust implementation may begin until the whole generic design is reconciled, independently reviewed, and accepted. A completed local constructor or vertical slice is not an implementation gate.

The existing NAS Schema is pinned at ca-schemas commit 73b5a7cba27c92217933cec87d414cf408812888. The design task is to map that Schema into generic CoreSyntax and minimize changes. Do not rebuild NAS Schema.

The repository began with a Rust-vs-Go measurement POC. The first CI demo passed on 2026-12-28. Its three micro-workloads are feasibility evidence, not an end-to-end NAS Codec comparison.

- [POC plan](docs/poc-plan.md)
- [First benchmark results](docs/benchmark-results-2026-12-28.md)
- [Benchmark methodology](docs/benchmark-methodology.md)

The next stage is complete-design-first: finish and review the full generic construct and composition model before any Rust implementation. The existing full NAS Schema in ca-schemas is the first real input. The task is to map it into the generic design and preserve it with minimal changes, not to author NAS Schema again.

## Complete design

The complete protocol-neutral engineering design is maintained in [docs/design/formal-verification/](docs/design/formal-verification/README.md).

- [Architecture](docs/design/formal-verification/architecture.md) · [中文](docs/design/formal-verification/architecture.zh-CN.md)
- [Schema contract](docs/design/formal-verification/schema-contract.md) · [中文](docs/design/formal-verification/schema-contract.zh-CN.md)
- [Independent semantics and formal verification](docs/design/formal-verification/formal-verification.md)
- [Core model design](docs/design/formal-verification/core-model-design.md)
- [Semantic contracts](docs/design/formal-verification/semantic-contracts.md)
- [Rust runtime design](docs/design/formal-verification/rust-runtime.md)
- [Wire, Primitive, and Sequence design](docs/design/formal-verification/wire-primitives-design.md)
- [NAS Schema mapping](docs/design/formal-verification/nas-schema-mapping.md) · [中文](docs/design/formal-verification/nas-schema-mapping.zh-CN.md)
- [Protocol roadmap](docs/protocol-roadmap.md) · [中文](docs/protocol-roadmap.zh-CN.md)
- [Generic design review](docs/design/formal-verification/reviews/generic-design-review-2026-12-28.md)
- [Repository Agent instructions](AGENTS.md) · [Documentation Agent instructions](docs/AGENTS.md) · [Formal design Agent instructions](docs/design/formal-verification/AGENTS.md)

Chinese index: [README.zh-CN.md](docs/design/formal-verification/README.zh-CN.md). Each design document will have a separate, technically equivalent `.zh-CN.md` counterpart. The English file is the default canonical filename.

## Formal verification evidence workspace

Historical audits, theorem inventories, Lean artifacts, and the traceability ledger remain under [formal-verification/](formal-verification/). They are evidence and working records. The complete engineering design lives under `docs/design/formal-verification/`.

## Constraints

- Do not port Go line by line or preserve accidental Go abstractions.
- Do not treat Go output as protocol truth when it conflicts with standards or independently reviewed Schema metadata.
- Do not add NAS message-specific branches to the generic engine.
- Do not add a second ad-hoc Schema language before proving that Protobuf descriptors plus typed custom options cannot express a required construct.
- No separate public Parse or Validate API: static checks belong to Load; dynamic checks belong to Decode or Encode.
- Round-trip tests, corpus replay, compilation, and benchmarks are not formal proofs.
- This design update does not modify nas-codec or ca-schemas.

**Status:** design baseline pending review. It does not claim that the Rust engine or its formal proof is complete.

- [Detailed mathematical semantic contracts](docs/design/formal-verification/semantic-contracts.md) — proposed constructor semantics, Load preservation, independent Encode/Decode, rejection, resource, composition, and T0–T8 contracts.

- [Wire Primitives, Primitive Fields, and Sequence](docs/design/formal-verification/wire-primitives-design.md) — first concrete engineering slice, with bit-coordinate mapping, worked shared-octet example, Rust contract, and acceptance tests.
- [Generic design review](docs/design/formal-verification/reviews/generic-design-review-2026-12-28.md) — current logical-consistency findings, unresolved decisions, and engineering acceptance gates.
