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


---

## Production Go NAS Codec baseline — 2026-12-28

### Provenance

- GitHub Actions [run #75](https://github.com/odango-chan/jiesheng-codec/actions/runs/52237512863), SUCCESS.
- Jiesheng POC commit: `deb13ecfd81ec3bc5d6f7bf2c6866c3561b5e098`.
- Runner: same Ubuntu hosted runner, sequential Go/Rust steps.
- Go: 1.26.12 linux/amd64. Rust: 1.101.0.
- DescriptorSet: ca-schemas commit `73b5a7cba27c92217933cec87d414cf408812888`, 1,254,452 bytes, SHA-256 `858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca`, rules registry v8.
- Production Go baseline: nas-codec commit `3cadb1057beb3359c482086eae0d3fa986ab2e21`, pinned because it implements registry v8.

### Production Go Codec — AuthenticationRequest

The test constructs a protocol-derived minimal Authentication Request with the same DescriptorSet and verifies:
- message dispatch to `AuthenticationRequest`;
- Encode output equals `7e 00 56 00 02 00 00`;
- Decode succeeds and re-Encode reproduces the same bytes.

This is a schema-derived protocol vector, not a captured UE/network trace.

| Operation | Median ns/op | Median throughput | Allocations | Bytes/op |
|---|---:|---:|---:|---:|
| Cold `nascodec.Load` | 82,169,863 | 12.2 loads/s | 526,343 | 38,416,669 |
| Warm AuthenticationRequest Decode | 3,534 | 283,000 msg/s | 32 | 1,880 |
| Warm AuthenticationRequest Encode | 2,517 | 397,000 msg/s | 13 | 288 |

Cold load numbers are the median of seven benchmark samples, each reporting about 81.6–83.2 ms. Decode and Encode medians are calculated from seven samples. Throughput is the reciprocal of the median latency, rounded.

### Fixed-header component microbenchmark

Same AuthenticationRequest header, three bytes `7e 00 56`, metadata-derived plan, seven samples, one million iterations per Rust sample; Go uses seven 200 ms benchmark samples.

| Operation | Go median | Rust median | Apparent Rust delta |
|---|---:|---:|---:|
| Fixed-header Encode | 114.3 ns/op | 95 ns/op | 17% lower latency |
| Fixed-header Decode | 337.1 ns/op | 176 ns/op | 48% lower latency |

Go reports 3 B/op and 1 alloc/op for header Encode, and 448 B/op and 4 allocs/op for header Decode. Rust allocation counts have not yet been measured.

**Important limitation:** this is only the three-octet fixed-header component. It is not a comparison of full Codec implementations. The Go full NAS Codec numbers above have no equivalent Rust full-message result yet. Do not infer an end-to-end Rust speedup from this table.

### Next gate

Implement only the minimum generic mandatory-V and LV handling required to run the same AuthenticationRequest vector through Rust. Do not add Placement, conditional IE handling, or a general-purpose full runtime for this first end-to-end comparison. If the minimal message needs a feature outside this slice, record that as a scope gap and choose a simpler representative message rather than expanding architecture.


---

## AuthenticationReject end-to-end smoke workload — 2026-12-28

- GitHub Actions [run #79](https://github.com/odango-chan/jiesheng-codec/actions/runs/52238462274), SUCCESS.
- POC commit: `77b6a6ee72c8d92772cb143433c7b365d0e90b3e`.
- Vector: `7e 00 58` — plain 5GMM Authentication Reject, EAP optional IE absent.
- This message has no mandatory payload after its fixed header. It is therefore a complete, minimal NAS message for testing dispatch/header semantics, but it does not exercise mandatory V/LV or optional IE payload parsing.

### Existing production Go Codec

| Operation | Median ns/op | Allocations | Bytes/op |
|---|---:|---:|---:|
| AuthenticationReject Decode | 1,380 | 12 | 728 |
| AuthenticationReject Encode | 960.2 | 4 | 99 |

Seven samples per operation. Correctness test confirms the production Go Codec encodes the independent vector, decodes it to AuthenticationReject, and re-encodes the same bytes.

### Prepared fixed-header plan, Go versus Rust

Both plans are compiled before timing from the same DescriptorSet and perform the same 3-octet field Encode/Decode. The timed path does not include DescriptorSet loading, plan compilation, or message dispatch.

| Operation | Go median | Rust median | Rust latency reduction |
|---|---:|---:|---:|
| Fixed-header Encode | 148.5 ns/op | 119 ns/op | 19.9% |
| Fixed-header Decode | 442.8 ns/op | 225 ns/op | 49.2% |

Go reports 3 B/op and 1 alloc/op for Encode, and 448 B/op and 4 allocs/op for Decode. Rust allocation counts are not yet measured.

### Interpretation

This is a useful first result: the Rust prepared-plan implementation is faster in this narrow component workload. It does **not** establish that a Rust Codec will be 20–49% faster end-to-end. The Rust POC currently decodes a caller-selected message plan and does not yet perform the production Go Codec's EPD/message-type dispatch or general mandatory/optional payload handling.

Next, add only the smallest generic dispatch step and one payload-bearing NAS vector. Do not add Placement, condition evaluation, or a full runtime to this benchmark phase. Compare full public Decode/Encode against the production Go baseline before making a migration decision.


---

## Metadata dispatch + mandatory V workload — 2026-12-28

- GitHub Actions [run #106](https://github.com/odango-chan/jiesheng-codec/actions/runs/52241729834) and [run #109](https://github.com/odango-chan/jiesheng-codec/actions/runs/52242399708), both SUCCESS.
- Latest tested commit: `c3e40b1339831139fdcebb0a078c661ec1f45b43`; run #109 adds an explicit AuthenticationReject dispatch-control assertion.
- Schema: `ca-schemas@73b5a7cba27c92217933cec87d414cf408812888`; DescriptorSet SHA-256 `858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca`.
- Go production baseline: `nas-codec@3cadb1057beb3359c482086eae0d3fa986ab2e21`.
- Rust: `rustc 1.101.0`; Go: `go1.26.12 linux/amd64`; same Ubuntu Actions runner, Go then Rust sequentially.

### Workload and correctness

The Rust POC now compiles a selected-message dispatch table from the DescriptorSet's `nas_message` metadata (EPD + message type), then encodes/decodes a fixed-width mandatory V field whose value is a nested scalar message.

- Dispatch control: AuthenticationReject, bytes `7e 00 58`.
- Payload-bearing vector: AuthenticationFailure with 5GMM cause MAC failure (20), bytes `7e 00 59 14`.
- The production Go `nas-codec` public API passes the same AuthenticationFailure Encode → Decode → Encode byte equality test.
- Rust tests verify both registered message dispatches, mandatory V value recovery, byte-exact re-Encode, truncated mandatory V rejection, unknown message rejection, and fail-closed handling of trailing bytes.

This slice supports only the explicitly registered messages and flat scalar nested mandatory-V value layouts. Optional IE payloads, LV/LV-E, conditional rules, Placement, and security envelopes are not implemented.

### Performance

Seven independent samples per operation in each run. Go uses `-benchtime=200ms`; Rust uses seven samples of one million iterations after warm-up. Values below are per-run medians.

| Operation | Run #106: Go | Run #106: Rust | Run #109: Go | Run #109: Rust |
|---|---:|---:|---:|---:|
| AuthenticationFailure Decode | 3,318 ns/op; 1,304 B; 22 allocs | 352 ns/op | 3,359 ns/op; 1,304 B; 22 allocs | 380 ns/op |
| AuthenticationFailure Encode | 2,588 ns/op; 240 B; 11 allocs | 189 ns/op | 2,599 ns/op; 240 B; 11 allocs | 193 ns/op |

Rust allocation data has not yet been measured.

### Interpretation — do not overclaim

The same wire vector is used, and Rust now includes EPD/message-type dispatch plus mandatory-V value parsing. However, the Go side is the full public production Codec API, while the Rust side is a deliberately narrow subset that supports only selected messages and rejects unimplemented optional/trailing IE data. Therefore the latency gap is **not** a defensible end-to-end speedup or a migration decision. It is evidence that the narrow Rust path is promising enough to justify the next bounded workload.

The Rust path has not yet been measured for allocations. The next gate is one LV workload (preferably AuthenticationRequest), including its NG-KSI value layout and ABBA length/value handling. Do not add optional IE parsing, condition evaluation, Placement, or a full runtime to make that vector pass.
