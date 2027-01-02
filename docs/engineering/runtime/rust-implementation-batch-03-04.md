# Rust implementation record · batches 03–04 (partial)

**CANDIDATE · NOT ACCEPTED.** Owner-authorized work under [#65](https://github.com/odango-chan/jiesheng-codec/issues/65) for [#59](https://github.com/odango-chan/jiesheng-codec/issues/59). This is an implementation handover, not an acceptance, independent review, freeze or proof result. Batches 03 and 04 remain incomplete.

- Branch: `impl/rust-engine-overnight-20261231`; Draft PR [#66](https://github.com/odango-chan/jiesheng-codec/pull/66), target `dev`.
- Dependency base: #64 candidate `1dd5e8d4a7a327f9f699b82cb2aeab8ce3aeaf73`; batch 01 at `1753dfd`; batch 02 at `5f4d64c`. No generated DescriptorSet is committed.
- Commits in this record:
  - `9bde2a3`, `97cbc9e` — SourceContract assembly, reference graph and resolve accounting.
  - `0a69a24` — minimal Checked IR, ProfilePlan and PlanStore generation lifecycle.
  - `2744882` — C1/C2 Decode/Encode execution.
  - `2d22a59` — C7 LAYOUT atomic groups.
  - `d8d91ca` — C9 fixed octet spans.
  - `61de6a2` — C3 prefixed octet regions.
  - `b9da199` — fixed-frame nested message calls with C8 accounting.
  - `e3c8acf` — AT_BIT message-relative assertions, explicit root regions and RV-02 origin reuse.
  - `56d7b5d` — length-prefixed nested message frames.
  - `c03d06d` — derived octet-span assertions for prefixed bodies (A-F2 subset).
  - `0e0fc16` — SpanCase scalar IGNORE_SUFFIX derived assertion.
  - `e8ea72c` — C1 LAYOUT little-endian and LSB-first scalar ordering.
  - `40de10a` — A-F2 SpanCase tail rejection with IGNORE_SUFFIX=false.
  - `75a7ad0` — C1 INTEGER/BOOLEAN scalar domain constraints.
  - `6ee6cb6` — C1 enum REJECT_UNKNOWN and WIRE_VALUE bijection.
  - `714f3ab` — C1 fixed-size bit strings and padding validation.

## Delivered symbols

| Module | Symbols |
|---|---|
| [contract.rs](../../../rust/crates/jiesheng-core/src/contract.rs) | `SourceContract`, `ContractMessage`, `ContractField`, `ContractEnum`, `ContractExtension`, `ReferenceGraph`, `TypeRef`, `ContractGeneration`, `root_is_acyclic` |
| [ir.rs](../../../rust/crates/jiesheng-core/src/ir.rs) | `CheckedIr`, `CheckedMessage`, `CheckedNode`, `PrimitiveSpec`, `PrimitiveType`, `OctetStringSpec`, `PrefixedOctetsSpec`, `SequenceTail`, `ExitCheck` (local EQ checks admitted later in batch 05–06) |
| [plan.rs](../../../rust/crates/jiesheng-core/src/plan.rs) | `ProfilePlan`, `PlanNode`, `NodeId`, `PlanIdentity`, `MessageEntry`, `PlanStore`; `load` assigns the next generation only after complete success |
| [execute.rs](../../../rust/crates/jiesheng-core/src/execute.rs) | `decode_plan`, `encode_plan`, `EncodeInput`, `DecodedPlan`, `EncodedPlan`, `ExecError` |
| [call.rs](../../../rust/crates/jiesheng-core/src/call.rs) | added `charge_steps`, `exact`, `fail`, `read_octets`, `write_octets` over the 01d CallState |

The SourceContract assigns stable message, enum and field identities in declaration order, resolves message/group/enum references and extension extendees, retains import closures, and builds the message-reference graph. Metadata-only cycles (for example `google.protobuf.descriptor`) are retained; `root_is_acyclic` exposes the reachable acyclicity test. Resolve charges continue the descriptor ledger with one step and 64 record bytes per declaration, reference and option occurrence, then release transient records at publish. `ContractGeneration` retains the previous contract on failure.

The minimal plan admits exactly one `PROFILE` with `VERSION = "RC1"` and `ROOT`, a root message marked `SEQUENCE`, scalar fields carrying `BITS`, bytes fields carrying `OCTET_STRING.SIZE.FIXED`, `LAYOUT.GROUP_BITS` groups whose members sum exactly to the group width, and bytes fields carrying `OCTET_STRING.SIZE.RANGE` with `FRAME.PREFIX_BITS`. Other constructs are rejected before publication. The Load path charges IR and plan build events and a publish step after the SourceContract ledger; failure leaves the current plan and generation counter unchanged.

## Evidence

Local Rust 1.101.0 on code candidate `714f3ab` plus this record:

- `cargo fmt --all --check` and `cargo clippy --locked --workspace --all-targets -- -D warnings`: pass.
- `cargo test --locked -p jiesheng-core --no-default-features` and `--release`: 106 tests in each profile.
  - `budget` 10, `call` 12, `descriptor` 56, `error` 7, `records` 13, `value` 8.
- The 22 vector-v1 records and `SHA256SUMS` are unchanged; the authority digest remains `db5a69c52e1f2e358f71518789427f058ea2e9e677391753f13e9bc454a77c26`.
- Tests generate transient descriptors with pinned protoc 37.1 from tracked authoring sources and handcrafted descriptors; the fixed Rust bootstrap verifies the protoc archive and executable permission.

Behavioral evidence:

- **SourceContract.** Real upstream NAS and authoring NAS descriptors resolve all message/group/enum references and extension extendees. Unresolved references fail as `UnresolvedReference`; acyclic roots are admitted and metadata recursion is retained.
- **C1/C2.** A real Load of a 3+5-bit `p.Pair` authoring descriptor decodes `0xA3` to values 5 and 3 with K = 8 bits and re-encodes to `A3`. Root, sequence-entry and transition, transfer and tail-exact steps are accounted. High-three-bit value 8 fails as `InvalidStructuredValue` at bit 0 before output. Empty input fails as `TruncatedInput` at bit 0; an extra byte fails as `TrailingInput` at bit 8; a tight root step allowance refuses before the first child.
- **C7.** `LAYOUT.GROUP_BITS = 8` produces one 8-bit transfer for 3+5 and 4+4 groups, with separate charged member domain checks. Two independent 4+4 fields take 14 steps while the group takes 15; an invalid high member fails at bit 0 for the group and at bit 4 after the first field for the independent sequence. A 3+4 layout hole is rejected at Load.
- **C9.** Fixed two-octet fields charge in octets, preserve byte order and coverage. An unaligned 3-bit + 2-octet + 5-bit message encodes and decodes as `A2 46 83` with three input/output octets. A wrong-length value fails at the field start with no output.
- **A-F2 IGNORE_SUFFIX=false.** With the scalar prefix frame and no ignored suffix, `02 01 07` succeeds; `02 02 07 FF` fails as `TrailingInput` at the child return point bit 24 before any carrier comparison, and sends `02 01 07` for body 7.
- **C1 fixed bit strings.** `bytes bits = 1 [(codec.BIT_STRING).SIZE.FIXED = 3]`: `A0` decodes as `Value::Bits { length: 3, bytes: [A0] }` in 6 steps and round-trips. Low-padding `A1` fails as `InvalidStructuredValue` at bit 0 after 5 paid decode steps and before output after 4 encode steps. Encode also rejects a Bits length of 2 and plain Bytes at bit 0 after 4 steps. Range sizes, non-bytes fields, FIXED 0 and mixed OCTET_STRING/BIT_STRING reject at Load.
- **C1 enum mappings.** A `Color` enum with `ENUMERATED.REJECT_UNKNOWN=true` and explicit WIRE_VALUE codes 0/5/7 for PB numbers 0/1/2 maps a 4-bit field: `5A` decodes RED with tail A in 14 steps, `7A` decodes GREEN, and unmapped `6A` fails as `InvalidStructuredValue` at bit 0 after 8 paid steps. Encode RED+tailA emits `5A` in 14 steps; an unknown PB number 99 fails at bit 0 after 4 paid steps. Missing policy/mapping, duplicate codes, out-of-width codes and missing BITS reject at Load.
- **C1 INTEGER/BOOLEAN domains.** `UNSIGNED_VALUE`/`SIGNED_VALUE`, `UNSIGNED_RANGE`/`SIGNED_RANGE` and `BOOLEAN.VALUE` lower into `ScalarConstraint`. A message with exact 5, unsigned max 7, signed [-2,2], boolean true and a 7-bit tail decodes `05 07 FE FF` in 41 steps and re-encodes it. Exact 6, limited 8, signed 3 and boolean false fail on decode at bits 0/8/16/24; encode fails at the field start with paid steps 4/13/22/31. Out-of-width bounds, inverted ranges, mismatched constraint types and multiple constraints reject at Load.
- **C1 scalar order.** 16-bit little-endian `0x1234` encodes as `34 12`; 5-bit LSB-first value 22 with a 3-bit spare encodes as third octet `68`; the reverse decode returns the same values. A 5-bit little-endian declaration is rejected at Load. Atomic groups reject non-default member byte/bit order.
- **A-F2 SpanCase.** With a scalar body and `IGNORE_SUFFIX=true`, the frozen vectors behave as follows: `03 02 07 FF` succeeds at 32 bits; `02 02 07 FF` fails as `InvalidLength` at bit 0 after the paid body and ignored suffix; `02 01 07` succeeds; `03` fails as `TruncatedInput` at bit 8; `02 02 07` fails as `TruncatedInput` at bit 24 before body access. Send with body=7 derives `02 01 07`; an explicit stale n=3 is rejected at bit 0. The child containment check is performed by the new non-mutating `check_span` before body access.
- **A-F2 prefixed-octet subset.** A carrier with `DERIVE.MEASURE_OCTETS` targeting the next prefixed octet body asserts the measured span: `03 02 12 34` succeeds, n=2 fails as `InvalidLength` at bit 0 after the paid body, an out-of-range body prefix fails at bit 8 before the compare, a derived send without carrier emits `03 02 12 34`, and a stale explicit n=2 is rejected at bit 0.
- **Prefixed nested frame.** A message field with `FRAME.PREFIX_BITS=8` and a 16-bit child body decodes `02 12 34` and re-encodes the same bytes in 35 steps, entering the C8 child frame only after the prefix matches the static child extent. Prefix `01` fails as `InvalidLength` at bit 0 before child entry.
- **ROOT static octet alignment (implementation hardening `24a18fa0`).** Recorded in batch 05–06: a fixed root extent not divisible by 8 rejects at Load as InvalidSource (e.g. a single 3-bit root without explicit spare); variable roots are unaffected.
- **C7 AT_BIT static Load checks (implementation hardening `0bfc0374`).** Recorded in batch 05–06: when the preceding span is fixed, AT_BIT must equal the running offset and AT_BIT+width must not overflow; rv02_child_source with AT_BIT7, first-field AT_BIT8 or AT_BIT=u64::MAX rejects at Load as InvalidSource. Variable preceding spans retain runtime assertions.
- **RV-02 / AT_BIT.** A root/parent/child fixture verifies `AT_BIT=8` against the child origin 24 at absolute 32. The same child plan decodes and encodes at origins 24 and 48 with absolute ends 40 and 64. Nested encode regions are translated through the current frame origin; a regression exposed by this test was fixed before the candidate.
- **C8 fixed frame.** A real `Outer { header:8 bits, Inner fixed 16 bits }` descriptor decodes and encodes `AB 12 34`, charges 36 steps and 4,352 allocated/peak bytes, releases the child depth and resumes the parent at bit 24. `with_child_exec` keeps C8 one-step/one-depth/128-byte accounting, child frame restoration and parent cursor propagation.
- **C3 (prefixed octet subset).** `FRAME.PREFIX_BITS = 8` with `SIZE.RANGE { MIN:1, MAX:4 }` reads prefix `02` and payload `12 34`, ends at bit 24 and re-encodes the same bytes. Prefix zero fails as `InvalidLength` at bit 0 without reading a child; an oversized value fails before output.
- **C3 PREFIX INCLUDED_BITS (implementation hardening `d60683bd`).** Recorded in batch 05–06: a PREFIX frame may include its owned prefix or the prefix plus the width of any contiguous suffix of preceding sequential fixed children (initially the immediately preceding fixed span, broadened by `5e809877` with AT_BIT and variable nodes breaking the suffix); octet prefix payload capacity subtracts the included octets, message prefix stores converted length_units, and partial/unbacked spans reject at Load.
- **C3 LENGTH octet subset (implementation hardening `67c11ae8`).** Recorded in the batch 05–06 record: a REF to an earlier unconditional unsigned scalar frames an octet body in OCTETS or BITS units with SIZE fixed/range; decode/encode 02 12 34 42 in 26 steps, with bad lengths at 14/13 steps. BITS requires octet alignment and maps a missing SIZE.MAX to floor(source-width capacity / 8). Variable-body message LENGTH, INCLUDED_BITS on nonmatching or derived-body LENGTH, INCLUDE/RESERVE and general child-tail policies remain unimplemented.
- **C3 REST fixed-body message subset (implementation hardening `a151103f`).** Recorded in the batch 05–06 record: a fixed-width message body with a fixed following suffix whose total equals `RESERVE_BITS` is admitted as a REST frame, with 45-step suffix and 36-step final-body evidence. Fixed-length octet REST with a matching fixed suffix is later admitted by `a6300c5c`; variable-body REST, INCLUDE and general reserve remain unimplemented.
- **C3 prefixed octet range defaults (implementation hardening `3485ed46`).** With PREFIX_BITS 8, SIZE.RANGE {MAX:2} accepts an empty payload (`00`) in 14 steps and rejects prefix 3 at bit0 after 13 paid steps; SIZE.RANGE {MIN:2} accepts `02 12 34` in 16 steps and rejects prefix 1 after 13. Missing MIN defaults to 0 and missing MAX is capped by the prefix capacity (2^prefix_bits-1). A missing MAX with PREFIX_BITS 64 rejects at Load as UnsupportedRequiredConstruct. Explicit bounds retain prior behavior.

## CI evidence

Latest candidate `714f3ab`:

- [Rust foundation](https://github.com/odango-chan/jiesheng-codec/actions/runs/53030495053)
- [Documentation integrity](https://github.com/odango-chan/jiesheng-codec/actions/runs/53030495052)
- [Layered schema fixture](https://github.com/odango-chan/jiesheng-codec/actions/runs/53030495060)

Earlier candidates in this chain: `0e0fc16` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53015779099) · `c03d06d` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53014767818) · `56d7b5d` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53013560994) · `e3c8acf` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53012545393) · `b9da199` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53011274661) · `61de6a2` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53009943630) · `d8d91ca` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53009134587) · `0a69a24` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53006391540) · `2744882` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53007344828) · `2d22a59` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53008277782) · `d8d91ca` [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53009134587). Their documentation and schema runs are recorded in the Draft PR handover.

## Known gaps and risks

- Only C1, C2, a C7 group subset, a C9 fixed-octet subset, a C3 prefixed-octet subset, fixed-frame C8 message calls and runtime AT_BIT assertions (with the later static Load checks) are lowered and executed in this record. The C4 inline/table/priority/complement-EMPTY choice, C5 direct-guard scalar and table EMPTY/receive-only subsets, and C2 local EQ checks are recorded in the batch 05–06 record; C4 table/guard forms, general C5, C6, C10 delegates, C11 dispatch, unadmitted variable-body REST, variable-body message LENGTH frames and full C3 framing remain unimplemented and must reject rather than execute; the fixed-body REST message and REF-backed octet LENGTH subsets are recorded in batch 05–06. The admitted A-F2 subset covers prefixed octet bodies and the scalar IGNORE_SUFFIX SpanCase vectors, with tail rejection also covered. Remaining A-F2 variants (bit-unit carriers and the broader message-level comparison set) are not implemented. AT_BIT is checked at execution; static Load rejection of an impossible AT_BIT placement is not yet implemented.
- No general expression evaluation, scope/availability environment, parameter pool, shared type-body optimization or complete write-ownership static check is present. Only the local EQ check subset from batch 05–06 is admitted; the full C2 check family is not.
- `ProfilePlan` currently carries one root entry; nested message entries, effective occurrences, physical ordinals and the full `DispatchTable` are not yet represented. `PlanStore` has no cache or concurrent publication protocol beyond Arc generation retention.
- The encode sequence no longer asserts a static total width for variable-length children; it verifies the actual written extent is within the reserved region and relies on each node's checked writes. This baseline is not a claim of the full C2/C3 exit schedule.
- Tests are author-derived from the frozen contracts and are not independently signed REVIEWED vectors. No A5–A8 or Lean/Kani/Aeneas evidence is claimed. #56 and the frozen design were not modified.

## Next starting point

Continue with the [batch 05–06 record](rust-implementation-batch-05-06.md) for C5/C6/C10/C11, complete the remaining C3/C8 frame variants and bit-unit A-F2 carriers, then run 06 NAS validation. Recompute the 638/459 NAS profile projections at the Load/profile stage.
