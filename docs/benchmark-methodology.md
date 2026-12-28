# Benchmark Methodology

## Comparison objective

Compare the existing Go NAS Codec with the minimum Rust implementation needed for the same NAS workloads. Do not treat isolated primitive timings as end-to-end Codec performance.

## Required workload controls

- Same pinned NAS DescriptorSet bytes and SHA-256.
- Same wire input bytes and logical message values.
- Same operation boundaries: Load outside warm timing; Decode and Encode timed separately.
- Same runner and CPU allocation; run Go and Rust sequentially.
- Optimized/release builds for both.
- Resolve descriptors and metadata before the warm operation loop where the production lifecycle does so.
- Repeated samples; report median and spread, not a single elapsed-time result.
- Correctness assertions outside or consistently within the timed region; do not benchmark different work.

## Metrics

| Metric | Report |
|---|---|
| Cold Load | elapsed time, memory retained/peak where measurable |
| Warm Decode | ns/op, ops/s, allocations/op, bytes/op |
| Warm Encode | ns/op, ops/s, allocations/op, bytes/op |
| Concurrent throughput | messages/s at fixed concurrency levels |
| Correctness | message type, selected field values, consumed bytes, encoded bytes |

## Current measurements and limitations

The existing POC includes:
- DescriptorSet cold-load comparison.
- Warm prepared metadata read.
- A three-octet AuthenticationReject prepared fixed-header plan benchmark, plus a production Go Decode/Encode baseline for the same complete message.
- Generic bit primitive and Dynamic Protobuf microbenchmarks.

The production Go measurements exercise the public nas-codec API. The Rust measurement currently exercises a prepared message plan selected by the caller; it does not yet include EPD/message-type dispatch or general mandatory/optional payload parsing. The Go/Rust plan comparison is a component microbenchmark, not an end-to-end production Codec comparison. Do not claim an end-to-end Rust speedup from it.

## Next comparison

First run the fixed-header smoke test reliably in both languages. Then use the production Go Codec API as the Go baseline and port only the minimum corresponding behavior into Rust for one real NAS vector. Add further vectors only when they add a materially different workload. Do not redesign Placement or add a full runtime solely to increase benchmark coverage.

## Reporting

Each result must include:
- repository commit SHA;
- DescriptorSet SHA-256;
- wire vector ID and input bytes;
- message name;
- Go and Rust toolchain versions;
- runner/CPU;
- sample count, iterations and warm-up;
- raw outputs;
- explicit statement of whether the result is a microbenchmark or an end-to-end Codec measurement.
