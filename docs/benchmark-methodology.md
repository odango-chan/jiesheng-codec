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
- Fixed-header component measurements.
- A selected-message Rust dispatch plan for AuthenticationReject and AuthenticationFailure, including one fixed-width nested mandatory V value.
- Production Go public API Decode/Encode baselines for the same NAS vectors.
- Generic bit primitive and Dynamic Protobuf microbenchmarks.

The Rust dispatch workload includes EPD/message-type selection and mandatory-V value parsing, but only for the explicitly registered messages and flat scalar nested value layouts. It does not support optional IE payloads, LV/LV-E, conditions, Placement, or security envelopes. The Go numbers exercise the complete public production API. These same-vector results are useful, but they are not an apples-to-apples full-feature Codec comparison and must not be reported as an end-to-end Rust speedup. Rust allocation metrics are also not yet measured.

## Next comparison

Next add one LV workload, preferably AuthenticationRequest. Implement only the value-layout support its mandatory NG-KSI and ABBA fields require. Compare it against the production Go public API on the same bytes and message fields. Do not add optional IE payload handling, condition evaluation, Placement, or a full runtime solely to increase benchmark coverage.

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
