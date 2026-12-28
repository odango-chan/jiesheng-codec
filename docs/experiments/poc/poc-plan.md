# POC and Design Plan

**Status:** Historical feasibility plan. Its engineering-design phase sequence has been superseded by the current design Issues #5–#10. The POC evidence remains valid only within the limitations stated below.

## Goal

Use a fair Rust-vs-Go POC to establish foundational feasibility, then design a protocol-neutral Rust Codec before implementing NAS and PFCP adapters. The POC is not the production architecture and does not justify an end-to-end performance claim.

## Project decisions

- Project: 结绳 · Jiesheng Codec.
- Runtime direction: Rust, subject to correctness, compatibility, maintainability, and representative performance gates.
- Scope: generic Schema-driven binary Codec; NAS first, PFCP second.
- Value model: Protobuf DescriptorSet plus structured custom options/registry metadata. Protobuf is not the protocol wire format.
- Lifecycle: Load / Decode / Encode.
- Reference: odango-chan/nas-codec remains the Go reference and differential baseline; it is not normative.
- Work in this repository does not imply changes to nas-codec or ca-schemas.

## Completed first POC

Three equivalent micro-workloads were compared: MSB-first bit-field write/read, loading the same Protobuf FileDescriptorSet, and dynamic Protobuf decode+encode over identical bytes.

The CI run passed on 2026-12-28. Observed medians:

| Workload | Go | Rust | Relative result |
|---|---:|---:|---:|
| Bit-field write/read | 1,997 ns/op | 1,484.25 ns/op | 1.35x |
| DescriptorSet load | 211,302 ns/op | 191,762 ns/op | 1.10x |
| Dynamic Protobuf decode+encode | 1,738 ns/op | 706.93 ns/op | 2.46x |

These are single-runner micro-workload results. Rust allocation counts were not measured. They do not represent full NAS wire Decode/Encode or prove that Rust should replace Go in production. See benchmark-results-2026-12-28.md.

## Revised phases

- **P0 — Feasibility POC: complete.** Equivalent primitive, descriptor, and dynamic Protobuf workloads with reproducible CI evidence.
- **P1 — Architecture and semantic contract: next.** Define the protocol-neutral engine, Schema source contract, normalized plan, independent Encode/Decode semantics, error/resource model, and proof boundaries.
- **P2 — Generic construct inventory.** Map every required NAS construct to source contract, normalized plan, formal semantics, Rust execution path, and tests. Unsupported forms remain explicit.
- **P3 — Rust core vertical slice.** Begin only after P1/P2 design review; start with checked wire primitives and a small compositional layout subset.
- **P4 — NAS representative vertical slice.** Load the real NAS DescriptorSet and metadata; implement a path spanning framing, shared bits, lengths, conditions, nested/repeated structures, and Placement.
- **P5 — NAS coverage and acceptance.** Expand to the declared NAS support scope using standards-derived expectations, golden vectors, corpus replay, independent field assertions, and Go differential tests.
- **P6 — PFCP adapter.** Independently map PFCP standards into the same generic constructs. Reuse generic theorems only where construct semantics and assumptions match; never reuse NAS-specific field constraints as PFCP evidence.

## Next benchmark gate

After a representative generic NAS path exists, compare Go and Rust on identical real DescriptorSets and golden vectors. Measure descriptor load separately from warm Decode and Encode; include small, typical, and large messages; compare decoded field identity/presence/value, consumption boundary, exact bytes where canonical, and semantic equivalence otherwise. Measure latency distributions, throughput, allocations, peak memory, and startup/load cost. Use repeated controlled runs and at least two runner classes where possible.

Do not extrapolate end-to-end performance from the first microbenchmarks.

## Exit criteria

The POC phase is complete. Production implementation does not begin until architecture, Schema contract, and proof obligations have been reviewed together. No production-readiness or formal-correctness claim is made by this plan alone.