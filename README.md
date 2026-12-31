# 结绳 · Jiesheng Codec

Protocol-neutral, Schema-driven binary Codec engine in Rust.

**Protocol order:** NAS first, PFCP second.  
**Public lifecycle:** Load / Decode / Encode.  
**Current phase:** complete design and consistency review. Rust implementation is not authorized.

## [Documentation](docs/README.md)

- [Engineering](docs/engineering/README.md) · Current contracts, decisions, proof obligations and validation
- [Publications](docs/publications/README.md) · 双语技术系列与出版进度
- [Research archive](docs/engineering/archive/README.md) · Original studies, historical alternatives and data
- [Working rules](AGENTS.md) · [Document governance](docs/AGENTS.md) · [Pinned examples](examples/README.md)

Language V1 is [frozen in the accepted scope](https://github.com/odango-chan/jiesheng-codec/issues/10). Engineering readiness remains separate.

## References and evidence

Project evidence is indexed under engineering. Reserve the [reference archive](references/README.md) for external originals requiring retention.

## Examples

NAS and NEWNAS Schema snapshots are copied into `examples/`. Each is self-contained and pinned to an exact source commit. Normal design and conformance work must use these local copies, not floating links to another repository. See [examples/README.md](examples/README.md) for provenance and refresh rules.

The Go implementation in `odango-chan/nas-codec` is historical/reference evidence only. It is not normative truth. No external repository is required to read the pinned Schema examples or the design documents.

## POC

- [POC source and reproduction guide](docs/engineering/validation/poc/README.md)
- [POC plan](docs/engineering/validation/poc/poc-plan.md)
- [Benchmark methodology](docs/engineering/validation/poc/benchmark-methodology.md)
- [Benchmark results](docs/experiments/poc/benchmark-results-2026-12-28.md)

Microbenchmarks are feasibility evidence. They are not end-to-end NAS performance results and are not correctness proofs.
