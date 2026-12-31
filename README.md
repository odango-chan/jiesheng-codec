# 结绳 · Jiesheng Codec

Protocol-neutral, Schema-driven binary Codec engine in Rust.

**Protocol order:** NAS first, PFCP second.  
**Public lifecycle:** Load / Decode / Encode.  
**Current phase:** [Rust wire primitives · 01b](docs/engineering/repository/repository-architecture.md#rust-foundation). The private core supports unmetered numeric fields and local frame checks. The public Codec remains planned.

## [Documentation](docs/README.md)

- [Engineering](docs/engineering/README.md) · Current contracts, decisions, proof obligations and validation
- [Publications](docs/publications/README.md) · 双语技术系列与出版进度
- [Research archive](docs/archive/README.md) · Original studies, historical alternatives and data
- [Working rules](AGENTS.md) · [Document governance](docs/AGENTS.md) · [Pinned examples](examples/README.md)

Language V1 is [frozen in the accepted scope](https://github.com/odango-chan/jiesheng-codec/issues/10). The Owner accepted the first engineering design. Follow [#59](https://github.com/odango-chan/jiesheng-codec/issues/59) for implementation and acceptance by batch.

## References and evidence

Project evidence is indexed under engineering. Reserve the [reference archive](references/README.md) for external originals requiring retention.

## Examples

Use the Jiesheng source under [NAS](examples/NAS/README.md) or [NEWNAS](examples/NEWNAS/README.md). Each profile has its own import root. The [original inputs](tests/fixtures/upstream/README.md) are pinned for regeneration and comparison. See the [example register](examples/README.md) for provenance and accepted boundaries.

The Go implementation in `odango-chan/nas-codec` is historical/reference evidence only. It is not normative truth. No external repository is required to read the pinned Schema examples or the design documents.

## POC

- [POC source and reproduction guide](docs/archive/poc/README.md)
- [POC plan](docs/archive/poc/poc-plan.md)
- [Benchmark methodology](docs/archive/poc/benchmark-methodology.md)
- [Benchmark results](docs/archive/poc/benchmark-results-2026-12-28.md)

Microbenchmarks are feasibility evidence. They are not end-to-end NAS performance results and are not correctness proofs.
