# POC Plan

## Goal

Measure whether a Rust implementation can outperform the existing Go NAS Codec enough to justify a migration. This is a performance POC, not a rewrite or a Placement redesign.

## Scope and constraints

- Keep the existing Go nas-codec implementation unchanged; it is the production baseline.
- Keep the POC in jiesheng-codec.
- Use the same pinned NAS DescriptorSet, same wire vectors, same message values, and same correctness assertions for both languages.
- Measure cold schema loading separately from warm per-message Decode/Encode.
- Do not redesign Go Placement, copy its internals into Rust, or expand the POC into a full generic runtime before the measurements justify it.
- No new IR, schema language, registry service, governance layer, or protocol-specific parser branches.
- Implement only the minimum Rust functionality needed to run the selected benchmark workloads.
- If a selected vector requires a feature not yet implemented in Rust, record it as a scope gap; do not add architectural machinery just to make the sample pass.

## Benchmark workload

Use a small, representative set of real NAS messages (target 5–10, starting with simple fixed-header and mandatory-value cases). Include a Placement-heavy case only if an existing real vector is readily available and can be run through the same public Codec behavior without redesign.

For each selected message:
1. Load the same DescriptorSet once before warm measurements.
2. Decode the same input octets in Go and Rust.
3. Assert message identity and selected field values.
4. Encode the same logical message in Go and Rust.
5. Assert expected wire bytes or documented canonical equivalence.
6. Measure Decode and Encode independently.

The current Rust POC compiles a selected-message registry from NAS message metadata and dispatches by EPD/message type. AuthenticationReject (`7e 00 58`) is the no-payload control; AuthenticationFailure (`7e 00 59 14`) exercises one nested scalar mandatory V value. The POC verifies both dispatches and byte-exact Encode/Decode for the payload-bearing vector. It supports only the explicitly selected messages and flat scalar nested V layouts; optional IE payloads, LV/LV-E, conditions, Placement and security envelopes remain out of scope.

## Metrics

- Cold Load latency and peak/retained memory, measured once per process start.
- Warm Decode and Encode latency (ns/op) and throughput (ops/s).
- Allocations/op and bytes/op for Go; equivalent Rust allocation metrics where practical.
- Single-thread and modest concurrent throughput.
- Correctness pass/fail and exact input/vector identity.

Run both implementations sequentially on the same GitHub Actions runner. Use repeated samples and report medians and spread. Preserve raw output and toolchain/runner metadata.

## Phases

- P0: establish reproducible CI and the same DescriptorSet input.
- P1: verify schema load and metadata access in both languages.
- P2: selected-message metadata dispatch plus one fixed-width mandatory V value; Go production baseline and Rust subset benchmark now run on the same vector.
- P3: add one LV workload (preferably AuthenticationRequest), including the NG-KSI fixed-bit value layout and ABBA length/value handling. Add no other runtime features unless that exact vector requires them.
- P4: review measured performance and implementation cost; decide whether a broader Rust port is justified.

Formal verification and a complete generic Runtime are separate follow-up work. They are not prerequisites for this performance comparison.

## Exit criteria

The POC is useful when it produces a defensible, apples-to-apples Go/Rust comparison for real NAS Decode/Encode. Until then, primitive, descriptor-load, metadata-read and fixed-header numbers are explicitly labelled microbenchmarks.

No changes to nas-codec or ca-schemas.
