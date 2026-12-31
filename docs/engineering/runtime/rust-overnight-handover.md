# Rust first-version overnight handover · candidate

**CANDIDATE · NOT ACCEPTED · WORK REMAINS.** This is the consolidated handover required by [#65](https://github.com/odango-chan/jiesheng-codec/issues/65) section 17. It is not an Owner acceptance, independent review, freeze, release or proof record.

## 1. Branch, HEAD and PR

- Working branch: `impl/rust-engine-overnight-20261231`; Draft PR [#66](https://github.com/odango-chan/jiesheng-codec/pull/66), target `dev`.
- Incremental base: #64 candidate `1dd5e8d4a7a327f9f699b82cb2aeab8ce3aeaf73` (not merged; original #64 branch untouched). Batch 01a baseline `2cc21151ca1c4a61e782c46a3de3f6b679d165e1`; frozen design `eb844ace93828a60fc0056adf5e7bd30dcb2baea`; Language V1 `324353811ead75630206fa61f230cd9049f1f6ea`.
- Code HEAD at this handover: `7c19e23`; the records and this handover commit separately.
- No merge, release, tag, permission change, Python delivery or modification of `main`, `dev`, #56, #64 or frozen design.

## 2. Actual completion

| Batch | State | Commits |
|---|---|---|
| 01c | implemented candidate; independent review pending | `34cda2d`, `ef674be` |
| 01d | implemented candidate; independent review pending | `2350f62` |
| 01e | implemented candidate; independent review pending | `1f7aae9` |
| 01f | joint pre-acceptance record | `1753dfd` |
| 02 | implemented reader + typed options candidate; full SourceContract interpretation partly in 03 | `bf0cc4a`, `e66319b`, `c05666c`, `14f36d6`, `5f4d64c` |
| 03 | partial: SourceContract and a C1/C2/C7/C9/C3 subset plan | `9bde2a3`, `97cbc9e`, `0a69a24` |
| 04 | partial: real descriptor Load → Decode/Encode and adversarial cases below | `2744882`, `2d22a59`, `d8d91ca`, `61de6a2`, `b9da199`, `e3c8acf`, `56d7b5d`, `c03d06d`, `0e0fc16`, `e8ea72c`, `40de10a`, `75a7ad0`, `6ee6cb6`, `714f3ab` |
| 05 | partial: C4 inline/table/masked/priority/complement choice, C5 direct WHEN guard and table EMPTY/receive-only subsets, C2 local EQ/OR/AND/NOT and AT_MOST_ONE exit checks; separate directional C5 guards and guarded bytes/message children; typed oneof option resolution | `06e9a01`, `9269bab`, `0fd0dec`, `3f6f704`, `9620ecb`, `e858ec5`, `6cd6339`, `98ed14b`, `5414729`, `15b77f7`, `b796ad4`, `4ce0429`, `823796b`, `c887985`, `7c19e23` |
| 06 | not started | — |

The implementation is a deliberately narrow, explainable baseline. Unsupported source forms are rejected at Load instead of being represented by placeholders.

## 3. Modules and real symbols

- [budget.rs](../../../rust/crates/jiesheng-core/src/budget.rs): eight-dimensional `Limits`, `Usage`, `Holds`, `Live`, `HighWater`; `Demand`, `Budget`, `Reservation`, `BudgetCheckpoint`, atomic `precharge`, `settle`, `release`, `release_live`.
- [error.rs](../../../rust/crates/jiesheng-core/src/error.rs): typed `Diagnostic`, `FirstError`, `Operation`, `Direction`, `Stage`, `Phase`, stable `Code` set and dimension attribution.
- [wire.rs](../../../rust/crates/jiesheng-core/src/wire.rs) and [wire/scalar.rs](../../../rust/crates/jiesheng-core/src/wire/scalar.rs): `Frame`, `Region`, `Cursor`, `Coord`, `Scalar`, `WriteMap`; preflight read/write, arbitrary bit span preflight, `child_scope`, frame-relative offsets and scalar byte/bit orders.
- [call.rs](../../../rust/crates/jiesheng-core/src/call.rs): `CallState`, `CallStart`, `Checkpoint`, `EventSite`; first-touch input/output coverage, private output/undo, rollback/commit, `read_scalar`/`read_bits`/`read_octets`/`write_scalar`/`write_bits`/`write_octets`, `skip_bits`, `charge_steps`, `exact`, `check_span`, `fail`.
- [value.rs](../../../rust/crates/jiesheng-core/src/value.rs): closed `Value`, `Presence`, `Knowledge`, `FieldMap`, `CheckedAssertion`/`CheckedStore`, `ValueStore`, `InstancePath`, `FactEnvironment`, stable field/use/message/enum IDs.
- [descriptor.rs](../../../rust/crates/jiesheng-core/src/descriptor.rs): checked `FileDescriptorSet` reader, artifact spans, option envelopes, typed custom-option catalog including real oneof options, edition/feature inheritance, presence, real/synthetic oneofs, import closure and `DescriptorGeneration`.
- [contract.rs](../../../rust/crates/jiesheng-core/src/contract.rs): `SourceContract`, resolved type references, import closures, message-reference graph, `root_is_acyclic`, `ContractGeneration`, Load resolve accounting.
- [ir.rs](../../../rust/crates/jiesheng-core/src/ir.rs): `CheckedIr`, `PrimitiveSpec`, `OctetStringSpec`, `PrefixedOctetsSpec`, `AtomicGroup`, message-call, span-assert, `ChoiceArm`/`InlineChoiceSpec`, `TableChoiceSpec`, `GuardCondition`/`GuardSpec`, `GuardedNode`, `CheckOperand`/`CheckTest`/`ExitCheck` nodes with `ExitCheckOp::Eq` and `AtMostOne`, `ScalarConstraint`, `EnumWireValue` and `BitStringSpec`/`Bits` nodes.
- [plan.rs](../../../rust/crates/jiesheng-core/src/plan.rs): `ProfilePlan`, `PlanNode`, `PlanStore`, node emission and Load lowering for the admitted authoring subset; Profile `SET`/`ROW` parsing and table-choice lowering.
- [execute.rs](../../../rust/crates/jiesheng-core/src/execute.rs): `decode_plan`, `decode_plan_in_region`, `encode_plan`, `encode_plan_at`, explicit `EncodeInput`, `DecodedPlan`, `EncodedPlan`, `ExecError`; inline/table selection, guarded-scalar and guarded-bytes execution with row and inverse event identities, C2 exit checks after children/tail, enum wire-code mapping, scalar domain validation through `value_from_raw`/`encode_raw`, and fixed bit-string padding checks.

## 4. C1–C11 actual coverage

| Constructor | State | Evidence / boundary |
|---|---|---|
| C1 | partial | Unsigned/signed interpretation, Boolean 1-bit, BITS width 1–64, big/little byte order and MSB/LSB bit order; scalar transfers, coverage and value errors. INTEGER UNSIGNED_VALUE/SIGNED_VALUE and UNSIGNED_RANGE/SIGNED_RANGE plus BOOLEAN.VALUE resolve to `ScalarConstraint` with width bounds/defaults and are enforced at decode and encode before writes. Declared enum fields with ENUMERATED.REJECT_UNKNOWN=true, BITS and explicit bijective WIRE_VALUE mappings decode/encode as Value::Enum; unknown wire codes/numbers reject. Fixed BIT_STRING.SIZE lengths decode/encode as Value::Bits with zero low padding; range bit strings, variable codec.BitValue carriers and other scalar/constraint forms are not lowered. |
| C2 | partial | Sequence with Exact tail, node entry and child transitions; checked output extent; message CHECK with KIND TEST over local EQ comparisons, nested same-operator OR/AND flattened in order, and top-level NOT, plus KIND AT_MOST_ONE over at least two distinct local presence slots. BOTH/SEND/RECEIVE are honored. Checks run after children and tail; each attempted comparison charges one predicate plus its field references, OR/AND short-circuit, NOT charges one comparison, and AT_MOST_ONE charges one predicate plus each slot. Failure is InvalidConditionState with paid work retained. Other check kinds (adjacent pairs/followed-by), non-EQ operators, mixed boolean trees, parent-scope refs and repeated traversal are not admitted. |
| C3 | partial | Fixed `FRAME.FIXED`, `FRAME.PREFIX_BITS` for octet bodies and nested messages, `IGNORE_SUFFIX` for scalar SpanCase; REST/LENGTH/INCLUDE/RESERVE and full child-tail policies are not admitted. |
| C4 | partial | Inline CASE choice over one equal-width scalar arm word, plus a local table selected by an earlier unconditional scalar fact or by a wire key prefix. Fact-key tables admit VALUE/EMPTY/RECEIVE_ONLY/framed-SKIP rows with one KEY component, row masks, explicit Priority or Unique-mode disjointness and one OTHERWISE EMPTY or framed-SKIP complement without an ordinary row probe. Prefix tables admit full-width VALUE rows mapping one-to-one to members plus non-value EMPTY/framed-SKIP rows, with no VALUE receive-only/masks/priority. VALUE rows may carry static octet prefix frames when the scalar arm width is byte-aligned and the length fits; decode/encode validate or emit that frame. SKIP rows consume only their prefixed frame and have no send inverse. Decode visits rows in declaration order; encode derives the candidate key, charges inverse, runs one forward check and validates the writable row before writing any prefix key. Table guards, multi-component keys, complement VALUE/retention, variable/byte-or-message VALUE row frames, DENY/UNSUPPORTED actions and differing arm widths are not admitted; Priority requires an explicit distinct priority on every ordinary row. |
| C5 | partial | Direct WHEN guard on an optional scalar, bytes child or fixed-body message child with separate SEND and RECEIVE Boolean guards over EQ comparisons, flat same-operator OR/AND and top-level NOT, plus table EMPTY and framed SKIP rows. Comparisons charge one predicate plus their field references and OR/AND short-circuit. Decode evaluates RECEIVE and encode SEND; false maps to Absent without child read, true charges one child entry and runs the guarded child, preserving explicit zero. Guarded bytes wrap fixed/prefixed octet children; guarded messages wrap fixed/prefixed calls with fixed bodies and reject supplied descendant fields on false SEND. General result maps, mixed Boolean guard trees, arithmetic/mask predicates, guarded non-fixed message/other children and presence over repeats are not admitted; receiver skipping exists only through framed table SKIP rows. |
| C6 | not implemented | Repeat, count/marker/tail recovery and occurrence projection are absent. |
| C7 | partial | `LAYOUT.GROUP_BITS` atomic groups with exact total width; default scalar order only for groups. Other placement/partition layouts are not admitted. |
| C8 | partial | Fixed and prefix nested message calls with C8 step/depth/128-byte accounting; child frames restore parent scope and cursor. General receiver recovery and arbitrary message dispatch are absent. |
| C9 | partial | Fixed octet spans and octet spans inside a prefixed/ignore body; length in octets, unaligned byte order, coverage and first-touch accounting. General borrow/retention/replay rights and variable byte constraints are not complete. |
| C10 | not implemented | No delegate contract, reservation/settlement handoff or 7/8-step case. |
| C11 | not implemented | No entry binding, Unique dispatch, inverse table or C11 static ambiguity path. The C4 inline selector is not an entry dispatch table. |

## 5. Tests, vectors and CI

- Local Rust 1.101.0 on code HEAD `7c19e23`: 117 tests in debug and 117 in release.
  - `budget` 10, `call` 12, `descriptor` 67, `error` 7, `records` 13, `value` 8.
- `cargo fmt --all --check` and `cargo clippy --locked --workspace --all-targets -- -D warnings`: pass.
- Existing 22 vector-v1 records and manifest SHA-256 `db5a69c52e1f2e358f71518789427f058ea2e9e677391753f13e9bc454a77c26` are unchanged. New tests are contract-derived unit/integration tests and independently supplied SpanCase vectors from the tracked fixture, not new signed REVIEWED vector-v1 files.
- Latest code CI at `7c19e23`: [Rust](https://github.com/odango-chan/jiesheng-codec/actions/runs/53036763941) · [Documentation](https://github.com/odango-chan/jiesheng-codec/actions/runs/53036763907) · [Layered schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/53036763977) — all succeeded.
- Earlier code CI links are recorded in the batch 01 and 03–04 records and the Draft PR.

## 6. Key behavioral evidence

- 01c budget: exact/one-short/zero demands, every increasing prefix, simultaneous deficits and u64 extremes; first error is immutable and bit zero differs from no coordinate.
- 01d/01e transactions: first-touch coverage survives rollback; uncommitted output/masks, cursor, values, checked entries and facts restore together; paid work and peaks remain.
- 02 reader: upstream NAS 1,930 fields / 461 message types / 994 implicit / 842 explicit / 94 repeated; authoring NAS 406 implicit; typed M/O swaps, SEND order, explicit zero, single-value conflict and unknown nested options.
- 03 Load: real NAS reference resolution, imports, acyclic roots, Resolve accounting and failed-generation retention; minimal plan generation and generation counter semantics.
- 04 execution: RV-01 `A3 ↔ [5,3]`, value 8 rejected at bit 0, 4+4 atomic versus independent fields, 3+5 group, unaligned octet span `A2 46 83`, AT_BIT child-origin and two-origin reuse, RV-02 24/48 origins, fixed/prefix nested calls, A-F2 SpanCase vectors including IGNORE_SUFFIX on/off.
- 05 inline choice: `AF 42` selects arm `a=175` and `B2 42` selects arm `b=178`, both round-trip; `BIT_OFFSET=2` accepts `2C 42` and rejects stale selector bits; `CF 42` fails as `UnknownWireDiscriminator`; missing/multiple/stale/out-of-range arms reject before output. Table/guard/prefix/unequal-width/duplicate-case forms reject at Load.
- 05 table choice: a three-row `units` table decodes `00` as EMPTY key 0 with no arm (16 steps), `01 00` as explicit zero on member 2 (26 steps) and `02` as receive-only EMPTY (18 steps); encode emits `00` for key 0 (17 steps) and `01 00` for key 1/value 0 (27 steps). Unknown key `03`, truncated `01`, receive-only send, EMPTY-with-value, missing selected value and untabled key fail with the documented codes at bit 8. Missing table, duplicate key, unknown member, row FRAME, width mismatch and TABLE+BIT_WIDTH reject at Load.
- C1 fixed bit strings: FIXED=3 decodes A0 as Bits length 3/one octet in 6 steps and round-trips; low-padding A1 fails at bit 0 after 5 decode or 4 encode paid steps. Length 2 and plain Bytes encode fail at bit 0 after 4 steps; range, non-bytes, fixed 0 and mixed string kinds reject at Load.
- C1 enum mappings: Color UNKNOWN=0/RED=1 code5/GREEN=2 code7 with a 4-bit field plus 4-bit tail decodes `5A` as RED+tailA in 14 steps and `7A` as GREEN; unmapped `6A` fails at bit 0 after 8 paid steps. Encode `5A` round-trips in 14 and unknown PB number 99 fails at bit 0 after 4. Missing policy/mapping, duplicate codes, out-of-width codes and missing BITS reject at Load.
- C1 scalar domains: exact 5, unsigned max 7, signed [-2,2], boolean true and a 7-bit tail decode `05 07 FE FF` in 41 steps and round-trip. Exact 6, limited 8, signed 3 and boolean false fail on decode at bits 0/8/16/24 with 12/21/30/32 paid steps and on encode at paid steps 4/13/22/31 before writes. Out-of-width bounds, inverted ranges, mixed types and multiple constraints reject at Load.
- 05 VALUE row frame: 16-bit arm with PREFIX_BITS8 decodes `01 02 12 34` in 42 steps and encodes in 43; prefix length 1 fails as InvalidLength at bit 8 after 24. Non-byte-aligned arm or unrepresentable prefix length rejects at Load.
- 05 framed SKIP: a prefix table with VALUE key 3 and ordinary key 4/OTHERWISE SKIP rows decodes 03 42 in 23 steps, skips 04 01 F0 and 09 01 F0 in 32 steps with no value, and encodes a in 24. A fact-key table decodes key 1 SKIP in 33 steps, decodes/encodes key 2 data, and rejects key 1 send at bit 8 after 16 paid steps.
- 05 prefix table: keys 3/7 selecting members a/b decode `03 42` in 23 and `07 42` in 24 steps; unknown 09 fails at bit 0 after 14. Encode supplied a/b emits in 24/25 steps; missing or multiple arms fail at bit 0 after 4. Receive-only, partial mask, priority, duplicate member, KEY+PREFIX and width mismatch reject at Load.
- 05 compound guards: send OR(flags==3, flags==4) and receive AND(flags==1, flags==1) decode `01 77 42` present in 36 steps and `02 42` absent in 25; encode flags3/4 with field in 34/36 steps and flags0 absent in 27. False send with supplied field fails at bit 8 after 17 paid steps.
- 05 C2 boolean checks: NEWNAS-style known-flags OR of flags==0/2/4 decodes and encodes in 15/17/19 steps and fails flags1 at bit 8 after 19; AND of a==1/b==2 succeeds in 26 and short-circuits failures after 24/26; NOT(flags==1) passes 2 and fails 1 in 15 steps both directions.
- 05 guarded message: a prefixed guarded `Inner { value: BITS8 }` child decodes `01 01 55 42` as value 55 plus tail 42 in 47 steps and `03 42` as absent in 25; encode omits/emits in 25/47 steps. A descendant value under false SEND fails at bit 8 after 15 paid steps; true SEND missing value fails as MissingRequiredField.
- 05 guarded bytes: with a prefixed 1–4 octet body guarded by send `flags==3` and receive `flags==1`, decode `01 02 12 34 42` reads the body in 37 steps and `03 42` omits it in 25; encode `01 42` omits in 25 and `03 02 12 34 42` emits in 37. Supplied body under false send and missing body under true send fail at bit 8 after 15 steps.
- 05 directional guards: send `flags == 3` versus receive `flags == 1` decode `01 55 42` as present in 36 steps and `03 42` as absent in 27; encode `01 42` in 27 and `23 55 42` in 36. False-send supplied value and true-send missing value still fail at bit 8 after 17 steps.
- 05 C2 AT_MOST_ONE: with slots `extra` (guarded optional scalar) and `a` (inline choice arm), `01 AF` has one present slot and decodes in 33 steps; `03 00 AF` has both present and fails at bit 24 as `InvalidConditionState` after 42 steps; encode succeeds/fails in 29/38 steps. One/duplicate/unknown slots and AT_MOST_ONE plus TEST_EXPR reject at Load.
- 05 C2 checks: `Pair` with `CHECK equal (a == b)` accepts `A3 A3` and rejects `A3 42` only after children and tail at bit 16 with 25 paid steps and path `pch.Pair.CHECK[equal]`; encode mirrors it. A SEND-only `value == 3` check leaves decode of `04` valid in 13 steps and rejects encode at bit 8 after 15; a RECEIVE-only check reverses those roles. Non-EQ, out-of-range constants, width mismatch, SLOT on a TEST check and duplicate IDs reject at Load.
- 05 table priority/masks: rows declared wide (`KEY A0 MASK F0 PRIORITY 20`) then exact (`KEY A3 PRIORITY 10`) select `A3 42` to member `b=42` in 25 steps and `A4 42` to wide member `a=42` in 26 steps; inverse emits the same bytes in 26/27 steps. Key 163 with the wrong arm `a` fails at bit 8 after 16 steps; key `00` misses both rows with the same paid prefix. Missing/duplicate priority, Unique overlap and key bits outside the mask reject at Load.
- 05 table complement: with an `OTHERWISE` EMPTY row, unmatched key `02` decodes in 17 steps and encodes in 18 steps; supplying an arm with the complement fails at bit 8 after 17 paid steps. The complement is not charged as an ordinary row probe. `OTHERWISE` with MEMBER/VALUE or KEY and duplicate complements reject at Load.
- 05 direct guard: after a 3+5 group, `01 42` decodes a false-guarded optional scalar as absent and round-trips in 27 steps; `23 00 42` decodes true-guarded explicit zero as Present and round-trips in 36 steps. False guard with a supplied value fails as `InvalidStructuredValue` at bit 8; true guard with a missing value fails as `MissingRequiredField` at bit 8; truncated `23` fails at bit 8. Differing direction predicates, `LT`, later references and missing RECEIVE reject at Load.

## 7. NAS and profile projection status

Real upstream and authoring NAS descriptors are read and typed options are retained. NAS **execution** is not yet admitted: only the C4 inline/table/complement-EMPTY choice, C5 direct-guard and table EMPTY/receive-only subsets exist; C4 table guards, multi-component keys, row frames and non-EMPTY complement semantics, general C2 check operations (adjacent pairs/followed-by), general C5, C6/C10/C11 and full C3 are missing. The 638/459 NAS mapping projections are still not recomputed; the raw basis and presence partition are verified, and the profile-specific projection remains a Load/profile task.

## 8. Dependencies, provenance and proof

- No new runtime or build dependency; the single private core has no features. Only the locked dev test reader `serde_json = "=1.0.157"` remains.
- The fixed Linux bootstrap fetches and SHA-256 verifies protoc 37.1 and its include tree for descriptor tests; generated DescriptorSets are transient and not committed.
- No Lean, Kani or Aeneas result was run or changed. #56 and frozen design were untouched. A5–A8 and A7 remain deferred; tests are not PROVED.

## 9. Not done, blockers and next exact starting point

Not done: full C3 frames, C4 table guards/multi-component keys, row frames and non-EMPTY complement semantics, remaining C2 traversal/adjacent/followed-by check kinds, general C5 and C6/C10/C11 lowering/execution, general expression/scope/fact availability, shared bodies/parameter pools/inlining, complete static write-coverage admission, NAS end-to-end validation, batch 06, 638/459 projection recomputation, Python and cross-platform delivery.

The next independent work item is C4 table prefix/framed rows and complement VALUE/SKIP, general C5 result-map/presence projection and C11 entry dispatch, C6 repeat, or the remaining C2 check kinds (adjacent pairs, followed-by and CountWhere). Existing code must continue to reject every unadmitted construct; no claim of NAS support follows from the partial real-descriptor execution slice.
