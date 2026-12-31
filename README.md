# 结绳 · Jiesheng Codec

Protocol-neutral, Schema-driven binary Codec engine in Rust.

**Protocol order:** NAS first, PFCP second.  
**Public lifecycle:** Load / Decode / Encode.  
**Current phase:** complete design and consistency review. Rust implementation is not authorized.

## Start here

- [Design index](docs/design/generic-codec/README.zh-CN.md) · [English](docs/design/generic-codec/README.md)
- [Document governance](docs/AGENTS.md)
- [Repository agent instructions](AGENTS.md)
- [Pinned Schema examples](examples/README.md)

## Design

The proposed Python package and Rust workspace structure is documented in [Repository Architecture](docs/design/repository/repository-architecture.zh-CN.md) · [English](docs/design/repository/repository-architecture.md).

All human-facing project documentation lives under `docs/`. The generic engineering design is under `docs/design/generic-codec/`. Formal proof methods are under `docs/verification/formal/`. Protocol and runtime validation are under `docs/validation/`. Each area has a canonical index and explicit ownership boundaries.

## References and evidence

Material retained for reference, audit, theorem inventory, and traceability lives under `references/`. It is not a second design source.

## Examples

NAS and NEWNAS Schema snapshots are copied into `examples/`. Each is self-contained and pinned to an exact source commit. Normal design and conformance work must use these local copies, not floating links to another repository. See [examples/README.md](examples/README.md) for provenance and refresh rules.

The Go implementation in `odango-chan/nas-codec` is historical/reference evidence only. It is not normative truth. No external repository is required to read the pinned Schema examples or the design documents.

## POC

- [POC source and reproduction guide](docs/engineering/validation/poc/README.md)
- [POC plan](docs/engineering/validation/poc/poc-plan.md)
- [Benchmark methodology](docs/engineering/validation/poc/benchmark-methodology.md)
- [Benchmark results](docs/experiments/poc/benchmark-results-2026-12-28.md)

Microbenchmarks are feasibility evidence. They are not end-to-end NAS performance results and are not correctness proofs.
