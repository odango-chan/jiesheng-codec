# Rust implementation record · batches 05–06 (partial)

**CANDIDATE · NOT ACCEPTED.** Owner-authorized work under [#65](https://github.com/odango-chan/jiesheng-codec/issues/65) for [#59](https://github.com/odango-chan/jiesheng-codec/issues/59). This is an implementation handover, not an acceptance, independent review, freeze or proof result. Batch 05 is partial; batch 06 has not started.

- Branch: `impl/rust-engine-overnight-20261231`; Draft PR [#66](https://github.com/odango-chan/jiesheng-codec/pull/66), target `dev`.
- Dependency base: #64 candidate `1dd5e8d4a7a327f9f699b82cb2aeab8ce3aeaf73`; batch 03–04 candidate `40de10a`. No generated DescriptorSet is committed.
- Commit in this record: `06e9a01` — typed oneof options, C4 inline CASE choice lowering and execution.

## Delivered symbols

| Module | Symbols |
|---|---|
| [descriptor.rs](../../../rust/crates/jiesheng-core/src/descriptor.rs) | typed custom-option resolution now visits real oneof option bags, so `(codec.CHOICE)` is decoded with the rest of Load |
| [ir.rs](../../../rust/crates/jiesheng-core/src/ir.rs) | `ChoiceArm`, `InlineChoiceSpec`, `CheckedNode::InlineChoice` |
| [plan.rs](../../../rust/crates/jiesheng-core/src/plan.rs) | `PlanNode::InlineChoice`; oneof lowering with selector and arm validation |
| [execute.rs](../../../rust/crates/jiesheng-core/src/execute.rs) | selector peek, ordered row evaluation, chosen-arm decode; single-arm encode and selector validation |

The admitted C4 subset is one contiguous real oneof whose `CHOICE` carries `BIT_WIDTH` and optional `BIT_OFFSET`. Every arm is an unsigned `BITS` scalar with a unique `CASE` that fits the selector; all arms have equal width and carry no other field option. Selector bits are an inclusive slice of the current arm word. Decode peeks those bits without moving the cursor, evaluates rows in declaration order, rejects an unknown selector, then reads the chosen arm from the cursor and advances by one arm width. Encode requires exactly one supplied arm, derives the selector from that arm's declared CASE bits, rejects missing, multiple, stale or out-of-range values before writing, and publishes the arm atomically.

Oneof option resolution is part of the descriptor repair: custom options on real `oneof` declarations were previously left undecoded. `CHOICE` now participates in Load, while `TABLE`, `KEY`, `PREFIX_BITS`, guards, unequal arm widths, duplicate CASE values, missing CASE and non-scalar arms reject as unsupported.

## Evidence

Local Rust 1.101.0 on code candidate `06e9a01`:

- `cargo fmt --all --check` and `cargo clippy --locked --workspace --all-targets -- -D warnings`: pass.
- `cargo test --locked -p jiesheng-core --no-default-features` and `--release`: 84 tests in each profile.
  - `budget` 10, `call` 12, `descriptor` 34, `error` 7, `records` 13, `value` 8.
- The 22 vector-v1 records and `SHA256SUMS` remain unchanged; the authority digest remains `db5a69c52e1f2e358f71518789427f058ea2e9e677391753f13e9bc454a77c26`.
- Descriptor tests generate transient protobuf output with the pinned protoc 37.1 and tracked authoring sources; no generated set is committed.

Behavioral evidence:

- **Branches and inverse selection.** With selector width 4 at offset 0 and 8-bit arms, decode accepts `AF 42` as arm `a = 175` and `B2 42` as arm `b = 178`; the next field is `0x42` and the unselected arm is absent. Encode of the same supplied arm and next value reproduces `AF 42` or `B2 42`. Decode charges 27 steps for the first row and 28 for the second; encode charges 23. Both consume or write two octets.
- **Selector inside the arm word.** With `BIT_OFFSET = 2` and `BIT_WIDTH = 4`, `2C 42` selects `b = 0x2C` and round-trips. Supplying `b = 0x28`, whose selector slice reads `CASE 10` rather than `CASE 11`, is rejected as `InvalidStructuredValue` at bit 0.
- **Unknown selector and supply errors.** `CF 42` has selector 12, matches no row and fails as `UnknownWireDiscriminator` at bit 0 after the ordered row evaluations (10 steps). No arm or both arms supplied fails; both is `InvalidStructuredValue`, none is `MissingRequiredField`, both at bit 0 before output. A structurally out-of-range arm value is also `InvalidStructuredValue` at bit 0.
- **Load rejection.** A table selector with `KEY` (`C5` shape), a `CHOICE.PREFIX_BITS` option, unequal arm widths, duplicate CASE values and a missing CASE each fail during Load. These forms are not represented as placeholders or executed by approximation.
- **Option resolution boundary.** Real oneof custom options now enter typed option decoding. Any `CHOICE` field left outside the admitted selector shape rejects; no table or dynamic dispatch is admitted.

## CI evidence

Latest candidate `06e9a01`:

- [Rust foundation](https://github.com/odango-chan/jiesheng-codec/actions/runs/53018943815)
- [Documentation integrity](https://github.com/odango-chan/jiesheng-codec/actions/runs/53018943854)
- [Layered schema fixture](https://github.com/odango-chan/jiesheng-codec/actions/runs/53018943824)

## Known gaps and risks

- C4 remains partial: table selectors, guards, fallback/miss disposition, branch framing and branch-specific widths are not admitted. Only an inline selector whose bits belong to an equal-width scalar arm word executes.
- C5, C6, C10 and C11 remain unimplemented. In particular there is no table-driven choice, presence/projection/skip disposition, repeat/marker/tail recovery, delegate reservation/settlement handoff or entry Unique dispatch.
- Batch 06 NAS validation, the 638/459 profile projection and the remaining C3/C8 frame variants are not started. Existing C1/C2/C7/C9 and A-F2 subsets cover only the cases in the batch 03–04 record.
- No shared body, parameter pool, inlining, general expression/scope/fact availability or complete static write-ownership admission is present. Tests are contract-derived implementation tests, not independently reviewed vectors. No A5–A8 or Lean/Kani/Aeneas evidence is claimed.

## Next starting point

Batch 05 continues with C5 table-driven choice and presence/projection disposition, then C11 entry dispatch, or C6 repeat constructs if the C5/C11 table semantics need a separate review. Batch 06 NAS end-to-end validation follows after the constructor gaps are closed. The 638/459 NAS profile projections still require a Load/profile recomputation.
