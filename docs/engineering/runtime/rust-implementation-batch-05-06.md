# Rust implementation record · batches 05–06 (partial)

**CANDIDATE · NOT ACCEPTED.** Owner-authorized work under [#65](https://github.com/odango-chan/jiesheng-codec/issues/65) for [#59](https://github.com/odango-chan/jiesheng-codec/issues/59). This is an implementation handover, not an acceptance, independent review, freeze or proof result. Batch 05 is partial; batch 06 has not started.

- Branch: `impl/rust-engine-overnight-20261231`; Draft PR [#66](https://github.com/odango-chan/jiesheng-codec/pull/66), target `dev`.
- Dependency base: #64 candidate `1dd5e8d4a7a327f9f699b82cb2aeab8ce3aeaf73`; batch 03–04 candidate `40de10a`. No generated DescriptorSet is committed.
- Commits in this record: `06e9a01` — typed oneof options, C4 inline CASE choice lowering and execution; `9269bab` — C5 direct WHEN guard for an optional scalar; `0fd0dec` — C4/C5 table-driven local choice with EMPTY and receive-only rows; `3f6f704` — explicit OTHERWISE EMPTY complement row; `9620ecb` — table row masks, explicit Priority ordering and Unique disjointness.

## Delivered symbols

| Module | Symbols |
|---|---|
| [descriptor.rs](../../../rust/crates/jiesheng-core/src/descriptor.rs) | typed custom-option resolution now visits real oneof option bags, so `(codec.CHOICE)` is decoded with the rest of Load |
| [ir.rs](../../../rust/crates/jiesheng-core/src/ir.rs) | `ChoiceArm`, `InlineChoiceSpec`, `CheckedNode::InlineChoice`, `TableChoiceArm`, `TableChoiceSpec`, `CheckedNode::TableChoice`, `GuardCondition`, `CheckedNode::GuardedScalar` |
| [plan.rs](../../../rust/crates/jiesheng-core/src/plan.rs) | `PlanNode::InlineChoice`; oneof lowering with selector and arm validation; `WHEN` expression parsing and guarded-scalar lowering; Profile `SET`/`ROW` parsing and `PlanNode::TableChoice` lowering; plain proto3-optional scalar lowering |
| [execute.rs](../../../rust/crates/jiesheng-core/src/execute.rs) | selector peek, ordered row evaluation, chosen-arm decode; single-arm encode and selector validation; direct guard evaluation and presence control; table-driven decode/encode with stable row and inverse event identities |

The admitted C4 subset is one contiguous real oneof whose `CHOICE` carries `BIT_WIDTH` and optional `BIT_OFFSET`. Every arm is an unsigned `BITS` scalar with a unique `CASE` that fits the selector; all arms have equal width and carry no other field option. Selector bits are an inclusive slice of the current arm word. Decode peeks those bits without moving the cursor, evaluates rows in declaration order, rejects an unknown selector, then reads the chosen arm from the cursor and advances by one arm width. Encode requires exactly one supplied arm, derives the selector from that arm's declared CASE bits, rejects missing, multiple, stale or out-of-range values before writing, and publishes the arm atomically.

Oneof option resolution is part of the descriptor repair: custom options on real `oneof` declarations were previously left undecoded. `CHOICE` now participates in Load, while `TABLE`, `KEY`, `PREFIX_BITS`, guards, unequal arm widths, duplicate CASE values, missing CASE and non-scalar arms reject as unsupported.

The admitted C4/C5 table subset reads Profile `SET` declarations during Load. A local oneof `CHOICE` may name a `TABLE` and one simple `KEY` expression referencing an earlier unconditional unsigned scalar; the table width must equal that selector width. Rows are ordered by declaration and bound by `MEMBER` to real oneof scalar arms. Only `VALUE` (default action with a `MEMBER`), `EMPTY` and `RECEIVE_ONLY` rows are admitted, with one `KEY` component. One `OTHERWISE` row is admitted only with `ACTION EMPTY`, no `MEMBER` and no `KEY`; it completes the unmatched-key complement after ordinary rows and does not itself cost an ordinary row probe. Every oneof arm must be referenced, all arm widths must agree and each admitted arm is an unsigned `BITS` scalar with no CASE, layout or guard option. `FRAME`, `SKIP`, `DENY`, `UNSUPPORTED`, `OTHERWISE` with a value/skip disposition, `ENTRY`, `LIMIT`, `FIRST`, skip-on-range/check and multi-component keys reject at Load. A row `MASK` and `PRIORITY` are admitted subject to the mode rules below. More than one complement row, or a complement with KEY/MEMBER/VALUE, also rejects. A plain proto3-optional scalar is now read and written unconditionally when no wire presence guard applies; the new capability is not a general optional-presence claim.
Masked/priority table mode: a table whose ordinary rows carry `PRIORITY` is Priority mode; every ordinary row must then have a distinct explicit priority, rows are ordered by ascending numeric priority with any `OTHERWISE` last, and overlapping predicate domains are permitted. Without any priority, Unique mode resolves each mask, defaults a missing mask to the full width, rejects key bits outside the mask and proves pairwise disjointness with `((v1 XOR v2) AND m1 AND m2) = 0`. Selection is `(selector AND mask) = case` in both directions. `OTHERWISE` cannot carry `MASK` or `PRIORITY`. Multi-component keys remain rejected.

The admitted C5 subset is a direct guard on an optional scalar. `WHEN` must provide identical `SEND` and `RECEIVE` predicates, each an `EQ` of one earlier unconditional unsigned scalar `REF` and one `U` constant. The reference may be a member of an already completed atomic group. Decode charges and evaluates the reference plus comparison; a false guard maps to Absent without reading a child, and a true guard charges the child entry and reads one scalar, retaining an explicit zero as Present. Encode uses the same predicate: false forbids a supplied value and emits nothing; true requires a value and writes it. Missing reference evidence is `InvalidConditionState`. Differing directional predicates, compound expressions, later or conditionally present references, non-unsigned references and guarded nested call bodies are rejected.


## Evidence

Local Rust 1.101.0 on code candidate `9620ecb`:

- `cargo fmt --all --check` and `cargo clippy --locked --workspace --all-targets -- -D warnings`: pass.
- `cargo test --locked -p jiesheng-core --no-default-features` and `--release`: 93 tests in each profile.
  - `budget` 10, `call` 12, `descriptor` 43, `error` 7, `records` 13, `value` 8.
- The 22 vector-v1 records and `SHA256SUMS` remain unchanged; the authority digest remains `db5a69c52e1f2e358f71518789427f058ea2e9e677391753f13e9bc454a77c26`.
- Descriptor tests generate transient protobuf output with the pinned protoc 37.1 and tracked authoring sources; no generated set is committed.

Behavioral evidence:

- **Branches and inverse selection.** With selector width 4 at offset 0 and 8-bit arms, decode accepts `AF 42` as arm `a = 175` and `B2 42` as arm `b = 178`; the next field is `0x42` and the unselected arm is absent. Encode of the same supplied arm and next value reproduces `AF 42` or `B2 42`. Decode charges 27 steps for the first row and 28 for the second; encode charges 23. Both consume or write two octets.
- **Selector inside the arm word.** With `BIT_OFFSET = 2` and `BIT_WIDTH = 4`, `2C 42` selects `b = 0x2C` and round-trips. Supplying `b = 0x28`, whose selector slice reads `CASE 10` rather than `CASE 11`, is rejected as `InvalidStructuredValue` at bit 0.
- **Unknown selector and supply errors.** `CF 42` has selector 12, matches no row and fails as `UnknownWireDiscriminator` at bit 0 after the ordered row evaluations (10 steps). No arm or both arms supplied fails; both is `InvalidStructuredValue`, none is `MissingRequiredField`, both at bit 0 before output. A structurally out-of-range arm value is also `InvalidStructuredValue` at bit 0.
- **Load rejection.** A table selector with `KEY` (`C5` shape), a `CHOICE.PREFIX_BITS` option, unequal arm widths, duplicate CASE values and a missing CASE each fail during Load. These forms are not represented as placeholders or executed by approximation.
- **C5 direct guard, false and true.** After a 3+5 group with `kind=0, flags=1`, `01 42` decodes the guarded field as absent and ends at 16 bits; encode with no guarded value emits the same bytes in 27 steps. With `kind=1, flags=3`, `23 00 42` decodes `extra=0` as Present and ends at 24 bits; encode with explicit zero emits the same bytes in 36 steps.
- **C5 guarded presence failures.** With a false guard, supplying `extra=0` fails as `InvalidStructuredValue` at bit 8 before writing; with a true guard, omitting `extra` fails as `MissingRequiredField` at bit 8. A truncated `23` fails as `TruncatedInput` at bit 8. Both supply failures have paid 17 steps through the guard.
- **C5 guarded Load rejection.** Differing SEND/RECEIVE constants, an `LT` comparison, a reference to a later field and a missing RECEIVE predicate each fail Load. Only identical simple EQ predicates over an earlier unconditional unsigned scalar are admitted.
- **C4/C5 local table, EMPTY and explicit zero.** A `units` table with rows `zero` (KEY 0 EMPTY), `data` (KEY 1 MEMBER 2) and `legacy` (KEY 2 EMPTY RECEIVE_ONLY) over 8-bit `key` and 8-bit `value`: decode `00` yields key 0 with no value in 16 steps; `01 00` yields explicit `value=0` in 26 steps; `02` yields the receive-only EMPTY row in 18 steps. Encode with key 0 and no value emits `00` in 17 steps; key 1 with value 0 emits `01 00` in 27 steps.
- **C4 table failures.** Decode of key `03` fails as `UnknownWireDiscriminator` at bit 8 after 17 paid steps; truncated `01` fails as `TruncatedInput` at bit 8. Send key 2 is denied as `InvalidStructuredValue` at bit 8 after the inverse and row probes (18 steps). EMPTY row with a supplied value, missing selected value and untabled key `03` fail at bit 8 with `InvalidStructuredValue`, `MissingRequiredField` and `UnknownWireDiscriminator` respectively.
- **C4 table Load rejection.** Missing table name, duplicate row keys, a member not present in the oneof, a row `FRAME`, width mismatch between the table and selector, and TABLE combined with BIT_WIDTH each fail Load.
- **C4 OTHERWISE EMPTY complement.** Replacing the receive-only row with `ROW other OTHERWISE: true ACTION: EMPTY`: decode of key 2 enters the complement after visiting the two ordinary rows, ends at bit 8 and charges 17 steps; encode with key 2 and no arm emits `02` in 18 steps. Supplying the arm with complement selection fails as `InvalidStructuredValue` at bit 8 after 17 paid steps. The complement is not charged as an ordinary row probe.
- **C4 complement Load rejection.** `OTHERWISE` with `ACTION VALUE`/`MEMBER`, `OTHERWISE` with `KEY`, and two `OTHERWISE` rows each fail Load.
- **C4 priority and masks.** Rows declared `wide` first (`KEY 160 MASK 240 PRIORITY 20`) and `exact` second (`KEY 163 PRIORITY 10`) over oneof members `a` and `b`: decode `A3 42` selects the priority-10 exact row and `b=0x42` in 25 steps; `A4 42` selects the wide row and `a=0x42` in 26 steps. Encode key 163 with `b=0x42` emits `A3 42` in 26 steps; key 164 with `a=0x42` emits `A4 42` in 27 steps. Key 163 with supplied `a` is rejected as `InvalidStructuredValue` at bit 8 after 16 paid steps; key `00` misses both rows and fails as `UnknownWireDiscriminator` at bit 8 with 16 steps.
- **C4 priority/mask Load rejection.** Missing priority on one ordinary row, duplicate priorities, removal of both priorities producing a Unique-mode overlap, and key bits outside the mask each fail Load.
- **Option resolution boundary.** Real oneof custom options now enter typed option decoding. Any `CHOICE` field left outside the admitted selector shape rejects; no table or dynamic dispatch is admitted.

## CI evidence

Latest candidate `9620ecb`:

- [Rust foundation](https://github.com/odango-chan/jiesheng-codec/actions/runs/53023485112)
- [Documentation integrity](https://github.com/odango-chan/jiesheng-codec/actions/runs/53023484982)
- [Layered schema fixture](https://github.com/odango-chan/jiesheng-codec/actions/runs/53023485098)

## Known gaps and risks

- C4 remains partial: table selectors with prefix bits, guards, complement VALUE/SKIP/retention dispositions, row frames and branch-specific widths are not admitted. A complement EMPTY row, row masks, explicit Priority mode and Unique-mode mask disjointness are admitted; Priority requires an explicit distinct priority on every ordinary row. Only an inline selector whose bits belong to an equal-width scalar arm word, or a local table selected by an earlier scalar fact with simple rows, executes.
- C5 is partial: only an identical direct `EQ` guard over one earlier unconditional unsigned scalar, plus table EMPTY rows, is admitted. There is no general result map, separate send/receive predicates, compound/guarded expressions, presence projection over repeats or arbitrary guarded children, or skip disposition. C6, C10 and C11 remain unimplemented: no prefix/priority/complement table semantics, repeat/marker/tail recovery, delegate reservation/settlement handoff or entry Unique dispatch. The guarded scalar and table choice cannot appear inside a fixed-width nested message call body because they are not fixed width.
- Batch 06 NAS validation, the 638/459 profile projection and the remaining C3/C8 frame variants are not started. Existing C1/C2/C7/C9 and A-F2 subsets cover only the cases in the batch 03–04 record.
- No shared body, parameter pool, inlining, general expression/scope/fact availability or complete static write-ownership admission is present. Tests are contract-derived implementation tests, not independently reviewed vectors. No A5–A8 or Lean/Kani/Aeneas evidence is claimed.

## Next starting point

Batch 05 continues with C4 table prefix/priority/complement rows, C5 general result-map/presence projection and C11 entry dispatch, or C6 repeat constructs if the C5/C11 table semantics need a separate review. Batch 06 NAS end-to-end validation follows after the constructor gaps are closed. The 638/459 NAS profile projections still require a Load/profile recomputation.
