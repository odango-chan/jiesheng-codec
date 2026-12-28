# 结绳 · Jiesheng Codec

A protocol-neutral, Schema-driven binary Codec engine, designed and implemented in Rust.

**Protocol order:** NAS first, PFCP second.  
**Formal-methods principle:** define protocol semantics independently, prove the generic engine against them, then establish that Rust refines the model.  
**Go reference:** [odango-chan/nas-codec](https://github.com/odango-chan/nas-codec) is a reference and differential-testing baseline, not the specification or source of truth.

## Objective

Build one reusable engine with three lifecycle operations:

- **Load:** validate and compile a supported Schema/Descriptor into an immutable execution plan.
- **Decode:** interpret protocol wire bytes according to independently defined receive semantics.
- **Encode:** produce protocol wire bytes according to independently defined send semantics.

The core is protocol-neutral. NAS is the first complete adapter and acceptance target. PFCP is second and must demonstrate that the abstractions are genuinely reusable. Protocol-specific rules belong in declarative metadata and narrow adapters, not message-name branches in the core.

The initial value model is Protobuf DescriptorSet plus versioned typed custom options/registry metadata. Protobuf describes structured values; it does not define NAS/PFCP wire encoding.

## Current state

The repository began with a Rust-vs-Go measurement POC. The first CI demo passed on 2026-12-28. Its three micro-workloads are feasibility evidence, not an end-to-end NAS Codec comparison.

- [POC plan](docs/poc-plan.md)
- [First benchmark results](docs/benchmark-results-2026-12-28.md)
- [Benchmark methodology](docs/benchmark-methodology.md)

The next stage is design-first: review and stabilize the generic architecture, Schema contract, formal model, and Rust runtime boundaries before expanding the runtime.

## Design documents

1. [Architecture](docs/architecture.md)
2. [Schema contract and normalized plan](docs/schema-contract.md)
3. [Formal model and proof obligations](docs/formal-verification.md)
4. [Rust runtime design](docs/rust-runtime.md)
5. [NAS-first, PFCP-second roadmap](docs/protocol-roadmap.md)

## Formal verification workspace

- [Formal Verification Agent instructions](formal-verification/AGENT.md)
- [Dedicated audit — 2026-12-28](formal-verification/AUDIT-2026-12-28.md)
- [Unified T0–T8 ↔ F01–F08 traceability ledger](formal-verification/TRACEABILITY.md)
- [Core formal model design](formal-verification/CORE-MODEL-DESIGN.md)
- [Lean theorem inventory](formal-verification/LEAN-THEOREM-INVENTORY.md)
- [Second-pass formal design review](formal-verification/REVIEW-2026-12-28.md)

The Agent file defines the working protocol for future formal-verification tasks. The audit is a dated, read-only assessment; it does not declare the proof design accepted or the engine verified.

## Constraints

- Do not port Go line by line or preserve accidental Go abstractions.
- Do not treat Go output as protocol truth when it conflicts with standards or independently reviewed Schema metadata.
- Do not add NAS message-specific branches to the generic engine.
- Do not add a second ad-hoc Schema language before proving that Protobuf descriptors plus typed custom options cannot express a required construct.
- No separate public Parse or Validate API: static checks belong to Load; dynamic checks belong to Decode or Encode.
- Round-trip tests, corpus replay, compilation, and benchmarks are not formal proofs.
- This design update does not modify nas-codec or ca-schemas.

**Status:** design baseline pending review. It does not claim that the Rust engine or its formal proof is complete.

- [Detailed mathematical semantic contracts](formal-verification/SEMANTIC-CONTRACTS.md) — proposed constructor semantics, Load preservation, independent Encode/Decode, rejection, resource, composition, and T0–T8 contracts.

- [Wire Primitives, Primitive Fields, and Sequence](docs/wire-primitives-design.md) — first concrete engineering slice, with bit-coordinate mapping, worked shared-octet example, Rust contract, and acceptance tests.
- [Generic design review](docs/GENERIC-DESIGN-REVIEW-2026-12-28.md) — current logical-consistency findings, unresolved decisions, and engineering acceptance gates.
