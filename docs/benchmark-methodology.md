# Benchmark Methodology

## Workload definitions

| Workload | Go baseline | Rust candidate | What it tells us |
|---|---|---|---|
| Bit write/read | Go bit loop | Equivalent Rust bit loop | Primitive-level cost only |
| Descriptor load | `proto.Unmarshal + protodesc.NewFiles` | `DescriptorPool::decode` | Descriptor parsing and pool construction |
| Dynamic Protobuf round trip | `dynamicpb + proto.Unmarshal/Marshal` | `DynamicMessage::decode/encode_to_vec` | Dynamic message overhead, not NAS wire codec |

## Fairness rules

- Same GitHub Actions runner image and CPU allocation; run Go and Rust sequentially in one job.
- Release/optimized builds for both.
- Same generated descriptor set, message name, and Protobuf wire bytes.
- Same bit-field offsets, widths, bit order, deterministic input sequence and checksum.
- Run multiple samples; report median and retain all raw outputs.
- Descriptor-load benchmark includes construction of the dynamic descriptor pool in both languages.
- Dynamic-message benchmark excludes descriptor loading in both languages (load once, reuse).
- Bit-field benchmark excludes process startup and schema loading in both languages.
- No cross-runner or mixed-toolchain comparisons.

## Metrics

- `ns/op` and `ops/s` for each workload.
- Go `B/op` and `allocs/op`.
- Rust process-level elapsed time and throughput (allocation profiling is a later step).
- Compiler/runtime versions, runner label, commit SHA and iteration count.

## Limitations

The bit-field test is deliberately a small primitive-level benchmark, not a full Placement / Element Layout interpreter. Descriptor load and Protobuf dynamic-message round trips are also not NAS Decode/Encode. These measurements identify whether Rust's foundational components are viable; they cannot establish end-to-end Codec speed or correctness.

The next comparison must port the same generic NAS wire workloads and replay the same DescriptorSet and golden vectors against the Go baseline.


## Cold initialization versus warm operation

Do not compare DescriptorSet load latency as if it were paid for every message. The benchmark reports cold initialization separately. Warm benchmarks load the DescriptorSet and resolve the message/field/extension before starting the timer, then repeatedly read the same NAS custom option using the prepared references.

For production relevance, report cold startup time and memory independently from warm operation latency, throughput, allocations, and concurrency. Packet/message state must remain request-local even when the prepared schema view is shared.


## Warm benchmark fairness

The warm NAS option benchmark resolves the schema, message, field and metadata-field references before timing. The timed operation reads an already-decoded metadata value; it performs no DescriptorSet load and no name lookup.

Go uses seven 150 ms samples. Rust uses seven 50-million-iteration samples to keep each timing window long enough to reduce timer-resolution noise. The workload is intentionally a narrow prepared-metadata read, not a full Codec operation. Do not extrapolate its ratio to Decode/Encode throughput.
