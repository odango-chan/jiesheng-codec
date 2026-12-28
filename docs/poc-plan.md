# POC Plan

## Goal

Establish an evidence-based Rust-vs-Go comparison before deciding whether Jiesheng should adopt Rust as its generic runtime. This is a measurement POC only; it does not replace the existing Go NAS implementation.

## Project constraints

- Jiesheng is a simple, general-purpose, Schema-driven Codec module.
- Public conceptual flow remains Load / Decode / Encode.
- Protobuf DescriptorSet is the runtime message model and input.
- Protocol-specific wire semantics are supplied as structured metadata/adapters; no message-specific parser.
- No governance platform, independent registry service, schema language, or intermediate representation is introduced.
- NAS is the first real protocol target. PFCP can later test whether the abstraction is genuinely protocol-independent.
- Existing `nas-codec` remains unchanged and serves as the current Go reference.

## Demo scope

The first executable demo compares the same three workloads in Go and Rust:

1. **Bit-field primitive**: identical MSB-first field positions, widths, deterministic values, write/read order, fixed-size stack buffer, and checksum.
2. **Descriptor loading**: same generated `FileDescriptorSet`; Go uses `proto.Unmarshal + protodesc.NewFiles`; Rust uses `prost_reflect::DescriptorPool::decode`.
3. **Dynamic Protobuf round trip**: same descriptor and input wire bytes; decode a dynamic `jiesheng.poc.Sample` message and encode it again.

The Rust loader must also demonstrate that the custom `FieldOptions` extension is present and that its value can be read. This is a compatibility smoke test, not yet a full audit of every NAS custom option.

## Phases

- P0: create repository, CI, benchmark harness and methodology.
- P1: get both implementations compiling and tests passing on the same CI runner.
- P2: collect repeated measurements and compare medians, variance and allocations.
- P3: load the actual NAS DescriptorSet, establish the one-time immutable schema lifecycle, and benchmark cold Load separately from warm prepared-metadata access.
- P4: freeze the generic Codec correctness contract before porting runtime operators. Implement and verify fixed layout first, then variable length/count, Placement, and conditions. Compare field-level results and consumed boundaries, not only round trips.
- P5: compose the supported operators into representative real NAS Decode/Encode, then use PFCP as a second protocol-independence check.

## Exit criteria

- Both implementations use the same descriptor artifact and dynamic message wire bytes.
- Bit-field algorithm and workload are equivalent; cross-language test vectors agree.
- CI records compiler/runtime versions, runner class, commit, iteration count and raw outputs.
- Performance claims are limited to measured workloads; no extrapolation to end-to-end NAS Codec.
- No change to `nas-codec` or `ca-schemas`.


## One-time schema initialization and warm runtime

DescriptorSet loading is an initialization cost, not a per-message cost. The intended lifecycle is:

1. Load the pinned DescriptorSet once when the process or schema generation starts.
2. Build and retain an immutable, shareable descriptor/runtime view.
3. Resolve stable message, field, extension, and layout references during preparation.
4. Reuse that prepared view for each Encode/Decode operation; keep packet buffers, cursors, and message values request-local.
5. Reload only when the schema generation changes, then atomically publish the new immutable view.

Therefore, a slower one-time load is acceptable if startup constraints permit it. It must not be hidden: report cold initialization latency and memory separately from warm per-message latency, throughput, allocations, and concurrency.

The POC now separates:
- cold NAS DescriptorSet load;
- cold load plus custom FieldOptions interpretation;
- warm repeated access to a previously resolved NAS field option, with no DescriptorSet reload or name lookup in the timed loop.

The warm option-read test is only a lifecycle/performance probe. It is not a substitute for the forthcoming generic Placement / Element Layout / Condition execution benchmarks.
