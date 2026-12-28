# 结绳 · Jiesheng Codec

Schema-driven protocol codec infrastructure.

This repository starts with a **measurement POC**, not a production rewrite. The existing Go implementation in [`odango-chan/nas-codec`](https://github.com/odango-chan/nas-codec) remains the reference baseline and is not modified.

## POC questions

1. Can Rust load the same Protobuf `FileDescriptorSet` dynamically and retain custom option extensions?
2. Can Rust implement the same generic bit-field read/write primitive as the Go baseline?
3. What are the relative costs of descriptor loading, dynamic Protobuf decode/encode, and bit-field operations?

## Scope and interpretation

The first demo compares **equivalent micro-workloads**, not the complete NAS Codec. It measures three separate paths:

- DescriptorSet load into Go `protodesc.Files` vs Rust `prost-reflect::DescriptorPool`.
- Dynamic Protobuf message decode+encode using the same descriptor and wire bytes.
- Identical MSB-first bit-field write/read workload, ported with the same bounds and field layout.

Results must be reported per workload (ns/op, ops/s, allocation where available). Do not combine them into one speedup number. DescriptorSet load is a cold, one-time initialization cost; warm operation benchmarks must reuse a prepared immutable schema view and must not reload descriptors per message. In particular, the bit-field benchmark is a primitive-level comparison and does not establish end-to-end NAS Codec performance.

The CI workflow runs both implementations on the same runner, in Release mode, sequentially, and uploads raw logs plus the generated descriptor fixture. Compare only runs with the same runner class, toolchain, commit, and iteration count.

## Current boundaries

- Generic Codec, not NAS-specific architecture.
- Protobuf is the message model; DescriptorSet is runtime input.
- NAS is the first protocol validation target; protocol wire semantics remain metadata-driven.
- No governance/registry platform, no schema language or intermediate representation, no protocol-specific message parser.
- No changes to `nas-codec` or `ca-schemas`.
- This POC does not claim formal correctness or production readiness.

## Run locally

Requirements: Rust stable, Go 1.26+, and `protoc`.

```sh
protoc -I fixtures --include_imports --descriptor_set_out=fixtures/demo.descriptor.pb fixtures/demo.proto
cargo run --release --bin jiesheng-bench -- --descriptor fixtures/demo.descriptor.pb --iterations 200000
(cd baseline/go && go mod tidy && go test ./... && go test -run=^$ -bench=. -benchmem -count=5)
```

See [POC plan](docs/poc-plan.md), [benchmark methodology](docs/benchmark-methodology.md), and [first benchmark results](docs/benchmark-results-2026-12-28.md).
