# Rust implementation record · batch 02 · Descriptor Reader D

**CANDIDATE · NOT ACCEPTED.** Owner-authorized work under [#65](https://github.com/odango-chan/jiesheng-codec/issues/65) for [#59](https://github.com/odango-chan/jiesheng-codec/issues/59). This is an implementation handover, not an Owner acceptance, independent review, freeze or proof outcome. Batch 01 remains at [its record](rust-implementation-batch-01.md) (`1753dfd`).

- Branch: `impl/rust-engine-overnight-20261231`, Draft PR [#66](https://github.com/odango-chan/jiesheng-codec/pull/66), target `dev`.
- Incremental base: #64 candidate `1dd5e8d4a7a327f9f699b82cb2aeab8ce3aeaf73`; after batch 01 at `1753dfd`.
- Batch 02 commits: `bf0cc4a` (raw reader), `e66319b` (typed custom options), `c05666c` (pinned protoc execution permission), `14f36d6` (presence partition test).
- No generated DescriptorSet is tracked. Tests invoke the pinned protoc 37.1 on the tracked source snapshots into temporary directories.

## Delivered symbols

| Owner | Symbols |
|---|---|
| [descriptor.rs](../../../rust/crates/jiesheng-core/src/descriptor.rs) | `read_descriptor`, `DescriptorSet`, `DescriptorGeneration`, `ImportClosure`, `DescriptorLimits`, `Span`, `DescriptorError`, `Origin`; `FileDescriptor`, `MessageDescriptor`, `FieldDescriptor`, `OneofDescriptor`, `EnumDescriptor`, `ServiceDescriptor`, `MethodDescriptor`; `Syntax`, `FeatureSet`, `FieldPresence`, `EnumType`, `RepeatedFieldEncoding`, `Utf8Validation`, `MessageEncoding`, `JsonFormat`, `Label`, `FieldKind`, `PresenceKind`; `OptionsBag`, `OptionOccurrence`, `DecodedOption`, `DecodedField`, `DecodedValue` |
| [rust_ci.sh](../../../tools/rust_ci.sh) | The fixed Linux bootstrap fetches, SHA-256 verifies and extracts protoc 37.1 with its matching include tree, then exports `PROTOC` and `PROTOC_INCLUDE` for the locked Nox session |
| [descriptor tests](../../../rust/crates/jiesheng-core/tests/descriptor.rs) | 10 tests over transient protoc-generated descriptors, tracked NAS snapshots and handcrafted descriptors |
| [noxfile.py](../../../noxfile.py) | Exact target allowlist now includes `budget`, `call`, `descriptor`, `error`, `records`, `value` and the library |

The reader scans every artifact byte once under `descriptor_bytes_scanned`, paying one step and one retained byte per byte after a one-step, 4,096-byte entry event. A denied byte stops at that byte; the parsing pass adds no scan debit. Reader, source and resource failures are separately tagged. File, declaration and option ranges are half-open artifact byte spans.

## Evidence

Local Rust 1.101.0 results on `14f36d6` plus this record:

- `cargo fmt --all --check`: pass.
- `cargo clippy --locked --workspace --all-targets -- -D warnings`: pass.
- `cargo test --locked -p jiesheng-core --no-default-features`: 60 tests, debug and release, pass.
  - `budget` 10, `call` 12, `descriptor` 10, `error` 7, `records` 13, `value` 8.
- Existing 22 vector-v1 records are unchanged; manifest SHA-256 `db5a69c52e1f2e358f71518789427f058ea2e9e677391753f13e9bc454a77c26`.
- The new expectations are contract-derived and author-written. They are not independently signed REVIEWED vectors.

Real descriptor results:

- **Upstream NAS snapshot** (`tests/fixtures/upstream/NAS/schema` plus its options contract, compiled by protoc 37.1): the set has 10 files including `google/protobuf/descriptor.proto`; the NAS application files expose 1,930 field declarations across 461 message types. Their presence partition is 994 implicit, 842 explicit, 0 legacy-required and 94 repeated. The explicit part contains 579 proto3-optional fields, 109 message fields and 154 real oneof members. There are 614 declared oneofs (real and synthetic) and 154 fields with a real oneof identity.
- **Authoring NAS snapshot** (`examples/NAS`, all 69 `.proto` files compiled with protoc 37.1): 406 fields retain implicit presence. The M/O/SEND custom options are decoded from the pinned option definitions; `SecurityModeComplete.non_imeisv_pei` keeps two SEND options in declared source order with component codes 6 then 7 and `present` values `mac_address` then `eui64`.
- **M/O byte swap**: swapping the two single-byte `presence` values at their exact artifact spans changes the decoded NAS options from MANDATORY/OPTIONAL to OPTIONAL/MANDATORY without moving any declaration. This checks typed meaning plus exact raw location.
- **Explicit option zero**: a handcrafted custom-option message with an explicit zero field decodes as a present `Int32(0)`; an empty payload decodes as no field.
- **Nested and singular conflicts**: an unknown field inside a known custom-option message is an `InvalidSource` source rejection at its path; a duplicated singular custom option is `ContradictoryOption`; unknown feature fields are `UnsupportedRequiredConstruct`.
- **Defaults**: a proto2 field with `[default = ""]` retains `Some("")`; a field without a default retains `None`; presence remains explicit in both cases.
- **Read budget**: a descriptor of N bytes succeeds with N scanned and N+1 steps; a scanned limit of N−1 stops at byte N−1 with N−1 scanned and N steps; a zero scan limit stops at byte 0 after the entry step; simultaneous scan/step shortage reports the first frozen dimension, `descriptor_bytes_scanned`.
- **Replacement**: `DescriptorGeneration::replace` with a failed candidate leaves the prior generation current.
- **Imports**: `import_closure` walks dependencies in declared order, rejects a missing import and reports the first deficient file/dependency in file order.

## Counts that remain profile projections

The numbers 638 (editable scalar-presence candidates) and 459 (wire types) in the NAS mapping are projections over the #7/#28 field ledger and the NAS registry, not raw descriptor totals. This reader now supplies their raw basis and typed option evidence:

- 994 implicit / 842 explicit / 94 repeated from the pinned raw descriptor;
- 579 proto3-optional / 109 message / 154 real-oneof fields;
- M/O/SEND typed options retained with original spans and order.

Re-deriving 638 and 459 with the exact mapping exclusions is still required in the Load/profile stage. This record does not claim those projection counts.

## Known gaps and risks

- A full `SourceContract` assembled from the descriptor graph and typed options is not implemented yet. The reader publishes the raw graph, imports and typed option trees; Load/IR/ProfilePlan are the next batch.
- Typed option decoding uses the extension and message definitions inside the validated descriptor closure as its bounded catalog; it never consults an ambient pool. This candidate choice needs review against the designed fixed-catalog admission wording. Unknown fields in known option messages and unknown extensions are rejected with exact paths.
- Editions 2023 and 2024 are accepted; other edition numbers are `UnsupportedRequiredConstruct`. Group-encoded descriptor fields are rejected as unsupported. Import closure is exposed and validated on demand; callers must request it before publication.
- Fixtures require protoc 37.1. The locked bootstrap provides it; a direct `cargo test` needs `PROTOC` and `PROTOC_INCLUDE` pointing at that pinned installation. The test fails rather than skipping when they are absent.
- No C1–C11 execution, no plan handle lifecycle, no public API, no Python, and no A5–A8 or Lean/Kani/Aeneas evidence is claimed. #56 and frozen design were not modified.

## Candidate CI

- `c05666c` (code after protoc permission fix): [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53003398757) · [Documentation](https://github.com/odango-chan/jiesheng-codec/actions/runs/53003398693) · [Layered schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/53003398647) — all succeeded.
- `14f36d6` (presence partition test): [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53003788523) · [Documentation](https://github.com/odango-chan/jiesheng-codec/actions/runs/53003788538) · [Layered schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/53003788542) — all succeeded.

## Next starting point

Batch 03: assemble the typed `SourceContract` from this reader, define the checked IR and reference/call graph, build an explainable baseline `ProfilePlan`, and add generation lifecycle and failed-Load atomicity. Profile-specific 638/459 projections belong with that Load/profile evidence.
