# Rust implementation record · batches 05–06 (partial)

**CANDIDATE · NOT ACCEPTED.** Owner-authorized work under [#65](https://github.com/odango-chan/jiesheng-codec/issues/65) for [#59](https://github.com/odango-chan/jiesheng-codec/issues/59). This is an implementation handover, not an acceptance, independent review, freeze or proof result. Batch 05 is partial; batch 06 has not started.

- Branch: `impl/rust-engine-overnight-20261231`; Draft PR [#66](https://github.com/odango-chan/jiesheng-codec/pull/66), target `dev`.
- Dependency base: #64 candidate `1dd5e8d4a7a327f9f699b82cb2aeab8ce3aeaf73`; batch 03–04 candidate `40de10a`. No generated DescriptorSet is committed.
- Commits in this record: `06e9a01` — typed oneof options, C4 inline CASE choice lowering and execution; `9269bab` — C5 direct WHEN guard for an optional scalar.

## Delivered symbols

| Module | Symbols |
|---|---|
| [descriptor.rs](../../../rust/crates/jiesheng-core/src/descriptor.rs) | typed custom-option resolution now visits real oneof option bags, so `(codec.CHOICE)` is decoded with the rest of Load |
| [ir.rs](../../../rust/crates/jiesheng-core/src/ir.rs) | `ChoiceArm`, `InlineChoiceSpec`, `CheckedNode::InlineChoice`, `GuardCondition`, `CheckedNode::GuardedScalar` |
| [plan.rs](../../../rust/crates/jiesheng-core/src/plan.rs) | `PlanNode::InlineChoice`; oneof lowering with selector and arm validation; `WHEN` expression parsing and guarded-scalar lowering |
| [execute.rs](../../../rust/crates/jiesheng-core/src/execute.rs) | selector peek, ordered row evaluation, chosen-arm decode; single-arm encode and selector validation; direct guard evaluation and presence control |

The admitted C4 subset is one contiguous real oneof whose `CHOICE` carries `BIT_WIDTH` and optional `BIT_OFFSET`. Every arm is an unsigned `BITS` scalar with a unique `CASE` that fits the selector; all arms have equal width and carry no other field option. Selector bits are an inclusive slice of the current arm word. Decode peeks those bits without moving the cursor, evaluates rows in declaration order, rejects an unknown selector, then reads the chosen arm from the cursor and advances by one arm width. Encode requires exactly one supplied arm, derives the selector from that arm's declared CASE bits, rejects missing, multiple, stale or out-of-range values before writing, and publishes the arm atomically.

Oneof option resolution is part of the descriptor repair: custom options on real `oneof` declarations were previously left undecoded. `CHOICE` now participates in Load, while `TABLE`, `KEY`, `PREFIX_BITS`, guards, unequal arm widths, duplicate CASE values, missing CASE and non-scalar arms reject as unsupported.

The admitted C5 subset is a direct guard on an optional scalar. `WHEN` must provide identical `SEND` and `RECEIVE` predicates, each an `EQ` of one earlier unconditional unsigned scalar `REF` and one `U` constant. The reference may be a member of an already completed atomic group. Decode charges and evaluates the reference plus comparison; a false guard maps to Absent without reading a child, and a true guard charges the child entry and reads one scalar, retaining an explicit zero as Present. Encode uses the same predicate: false forbids a supplied value and emits nothing; true requires a value and writes it. Missing reference evidence is `InvalidConditionState`. Differing directional predicates, compound expressions, later or conditionally present references, non-unsigned references and guarded nested call bodies are rejected.


## Evidence

Local Rust 1.101.0 on code candidate `9269bab`:

- `cargo fmt --all --check` and `cargo clippy --locked --workspace --all-targets -- -D warnings`: pass.
- `cargo test --locked -p jiesheng-core --no-default-features` and `--release`: 87 tests in each profile.
  - `budget` 10, `call` 12, `descriptor` 37, `error` 7, `records` 13, `value` 8.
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
- **Option resolution boundary.** Real oneof custom options now enter typed option decoding. Any `CHOICE` field left outside the admitted selector shape rejects; no table or dynamic dispatch is admitted.

## CI evidence

Latest candidate `9269bab`:

- [Rust foundation](https://github.com/odango-chan/jiesheng-codec/actions/runs/53020283571)
- [Documentation integrity](https://github.com/odango-chan/jiesheng-codec/actions/runs/53020283581)
- [Layered schema fixture](https://github.com/odango-chan/jiesheng-codec/actions/runs/53020283562)

## Known gaps and risks

- C4 remains partial: table selectors, guards, fallback/miss disposition, branch framing and branch-specific widths are not admitted. Only an inline selector whose bits belong to an equal-width scalar arm word executes.
- C5 is partial: only an identical direct `EQ` guard over one earlier unconditional unsigned scalar is admitted. There is no general result map, separate send/receive predicates, compound/guarded expressions, presence projection over repeats or arbitrary guarded children, or skip disposition. C6, C10 and C11 remain unimplemented: no table-driven choice, repeat/marker/tail recovery, delegate reservation/settlement handoff or entry Unique dispatch. The guarded scalar cannot appear inside a fixed-width nested message call body because it is not fixed width.
- Batch 06 NAS validation, the 638/459 profile projection and the remaining C3/C8 frame variants are not started. Existing C1/C2/C7/C9 and A-F2 subsets cover only the cases in the batch 03–04 record.
- No shared body, parameter pool, inlining, general expression/scope/fact availability or complete static write-ownership admission is present. Tests are contract-derived implementation tests, not independently reviewed vectors. No A5–A8 or Lean/Kani/Aeneas evidence is claimed.

## Next starting point

Batch 05 continues with C5 table-driven choice and presence/projection disposition, then C11 entry dispatch, or C6 repeat constructs if the C5/C11 table semantics need a separate review. Batch 06 NAS end-to-end validation follows after the constructor gaps are closed. The 638/459 NAS profile projections still require a Load/profile recomputation.
