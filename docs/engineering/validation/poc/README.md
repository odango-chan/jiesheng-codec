# Feasibility POC (isolated)

This directory contains historical feasibility experiments only. It is not production Codec source and must not be imported by the future Python package or Rust workspace.

[Method](benchmark-methodology.md) · [Plan](poc-plan.md) · [Recorded results](../../../experiments/poc/benchmark-results-2026-12-28.md)

## Contents of [the isolated source directory](../../../../experiments/poc/)

- `rust/`: standalone Rust microbenchmark and DescriptorSet-loading experiment.
- `go/`: equivalent Go comparison baseline.
- `fixtures/`: POC-only Protobuf source and generated DescriptorSet (generated output is ignored by Git).

## Reproduce

From the repository root:

```bash
protoc -I experiments/poc/fixtures -I /usr/include --include_imports \
  --descriptor_set_out=experiments/poc/fixtures/demo.descriptor.pb \
  experiments/poc/fixtures/demo.proto

(cd experiments/poc/go && go test ./... && go test -run '^$' -bench=. -benchmem -count=5)

cargo test --release --manifest-path experiments/poc/rust/Cargo.toml
cargo run --release --manifest-path experiments/poc/rust/Cargo.toml \
  --bin jiesheng-bench -- \
  --descriptor experiments/poc/fixtures/demo.descriptor.pb --iterations 200000
```

The benchmark workflow watches `experiments/poc/**` and `.github/workflows/poc.yml` on pull requests and on pushes to main or dev. It also supports manual runs.

## Evidence boundary

The POC compares primitive bit access, DescriptorSet loading, and dynamic Protobuf message operations. It does not implement the generic NAS Codec, Placement, or the full Load/Decode/Encode lifecycle. Its measurements are feasibility evidence only. They do not establish production performance or authorize production implementation.

The production Python package and Rust engine architecture is designed separately under `docs/design/repository/`.
