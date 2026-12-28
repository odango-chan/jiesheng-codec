# Rust vs Go POC Results — 2026-12-28

## Verdict

The first Rust demo passed. On this single GitHub Actions runner, Rust was faster in all three micro-workloads:

- Bit-field write/read: about **1.35×** Go throughput (25.7% lower median latency).
- Protobuf DescriptorSet load: about **1.10×** (9.2% lower median latency).
- Dynamic Protobuf decode+encode: about **2.46×** (59.3% lower median latency).

This is encouraging for the Rust direction, but it is **not an end-to-end NAS Codec comparison**. The POC does not yet implement the full Placement / Element Layout / conditional NAS runtime.

## Test provenance

- Date: 2026-12-28
- Repository commit: `052a302c0eab1208bc6010c2a6a949c75644b9cf`
- GitHub Actions: [run #20](https://github.com/odango-chan/jiesheng-codec/actions/runs/52221405362)
- Runner CPU: AMD EPYC 9V74 80-Core Processor
- Go: `go1.26.12 linux/amd64`
- Rust: `rustc 1.101.0`
- prost-reflect: `0.16.5`
- protoc: `3.21.12`
- Both implementations ran sequentially in the same job on the same runner.
- One generated `FileDescriptorSet` was shared by both implementations.

## Results

Go values are the median of five `go test -bench -count=5` samples. Rust values are the median of seven timed samples. Latency is per workload operation.

| Workload | Go median | Rust median | Rust speedup | Go allocations |
|---|---:|---:|---:|---:|
| MSB-first bit write/read | 1,997 ns/op | 1,484.25 ns/op | 1.35× | 0 B/op, 0 allocs/op |
| DescriptorSet load | 211,302 ns/op | 191,762 ns/op | 1.10× | 188,129 B/op, 2,208 allocs/op |
| Dynamic Protobuf decode+encode | 1,738 ns/op | 706.93 ns/op | 2.46× | 952 B/op, 21 allocs/op |

Rust allocation counts were not measured in this POC. Do not interpret the Go allocation column as a direct Rust-vs-Go memory comparison.

## Correctness smoke checks

- Both implementations use the same 12-field MSB-first bit layout, offsets, widths, deterministic values, and bounds checks.
- Both implementations assert the same 200,000-frame workload checksum: `456fb17a54ed4a32`.
- Both implementations decode and re-encode the same dynamic `jiesheng.poc.Sample` Protobuf bytes without changing the bytes.
- The descriptor fixture contains a custom `FieldOptions` extension. Rust loads the extension and reads the value `unsigned`; Go confirms the custom option bytes remain present.
- Go tests, Rust tests, benchmarks, and artifact upload all passed in run #20.

## Interpretation

1. **The low-level Rust path is promising.** The bit-field loop is about 26% lower latency than the equivalent Go implementation in this run.
2. **Dynamic Protobuf is the strongest result.** The current Rust `prost-reflect` dynamic decode+encode path is about 2.46× faster for this small message fixture.
3. **Descriptor loading is close.** The advantage is only about 10%; it is not evidence of a large startup improvement for real NAS descriptors.
4. **Do not extrapolate these ratios to full NAS throughput.** Real Codec cost includes schema-specific metadata interpretation, Placement, Element Layout, conditions, nested scopes, and error handling, none of which is fully represented here.
5. **One runner is not a statistical performance study.** Repeat on a second runner class and use the real NAS DescriptorSet before making an architecture decision.

## Next POC gate

The next meaningful comparison is a representative, generic NAS path:

- Load the real NAS DescriptorSet and the current custom Options / Registry metadata.
- Implement the same generic fixed/variable layout and Placement subset in Rust and Go.
- Replay identical golden byte vectors and compare decoded fields, exact re-encoded bytes, and error boundaries.
- Benchmark Load separately from warm Decode and Encode; include small, typical, and large messages.
- Add Rust allocation / peak-memory measurements and repeat on another runner class.

Only after this gate should we estimate end-to-end NAS Codec speed or decide whether Rust should become the primary runtime.


---

## Real NAS DescriptorSet and warm-path results — 2026-12-28

### Test provenance

- GitHub Actions: [run #58](https://github.com/odango-chan/jiesheng-codec/actions/runs/52230314955), SUCCESS.
- Commit: aac0353e5e571c9fc754deee329d054824d527f8.
- Runner: AMD EPYC 9V74; Go 1.26.12 linux/amd64; Rust 1.101.0.
- Input: pinned ca-schemas DescriptorSet, 1,254,452 bytes, 10 files, SHA-256 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca.
- Both implementations loaded the same artifact sequentially on the same runner.

### Cold initialization

| Workload | Go median | Rust median | Observation |
|---|---:|---:|---|
| DescriptorSet load | 7.811 ms | 20.986 ms | Rust is about 2.69× slower |
| Load + interpret one NAS FieldOptions value | 7.897 ms | 20.996 ms | Rust is about 2.66× slower |

Go's load benchmark reported about 7.52 MB and 64,360 allocations per load. Load plus option interpretation reported about 7.52 MB and 64,380 allocations. Rust allocation counts were not measured, so memory allocation is not directly comparable.

The absolute additional startup cost observed for Rust is about 13.1 ms for this DescriptorSet. If the process loads the schema once and handles a long-lived stream of messages, this is a one-time cost, not a per-message penalty. It may still matter for short-lived processes, frequent worker recycling, or strict cold-start budgets.

### Warm prepared-metadata access

The benchmark loads the schema and resolves the NAS message, field and metadata-field descriptors before timing. The timed loop reads the already-decoded IEI value; it does not reload the DescriptorSet or perform name lookups.

| Workload | Go median | Rust median | Observation |
|---|---:|---:|---|
| Warm read of prepared NAS IEI metadata | 17.00 ns/op | 4 ns/op | Rust is about 4.25× faster in this micro-workload |

Go used seven 150 ms benchmark samples. Rust used seven samples of 50 million iterations each. Both performed the same prepared metadata field read and checked the same IEI value (33). Go reported 0 B/op and 0 allocs/op. Rust allocation counts were not measured.

This is a narrow metadata-access microbenchmark, not a NAS Decode/Encode benchmark. It shows that a prepared, shared schema view can be cheap to reuse; it does not predict whole-message throughput.

### Correctness and decision

- Go tests and Rust tests passed.
- Both implementations found nascodec.v1.nas and read AuthenticationRequest.authentication_parameter_rand IEI = 33.
- The warm benchmark has no DescriptorSet load or descriptor-name lookup in its timed loop.
- The one-time Rust load penalty is acceptable for a long-lived service unless deployment measurements establish a tighter cold-start requirement.
- Do not optimize cold loading yet. The next performance gate is the actual generic wire runtime: bit fields, fixed/variable layouts, length boundaries, Placement, and conditions.
