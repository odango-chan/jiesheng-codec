# Rust implementation record · batches 01c–01f

**CANDIDATE · NOT ACCEPTED.** This record is the batch-01 joint engineering pre-acceptance for [#59](https://github.com/odango-chan/jiesheng-codec/issues/59), authorized by [#65](https://github.com/odango-chan/jiesheng-codec/issues/65). It is an implementation handover, not an Owner acceptance, independent review, freeze or proof outcome. Independent review and Owner acceptance remain pending.

- Branch: `impl/rust-engine-overnight-20261231`, Draft PR [#66](https://github.com/odango-chan/jiesheng-codec/pull/66), target `dev`.
- Dependency: Draft PR [#64](https://github.com/odango-chan/jiesheng-codec/pull/64) is not merged. This branch starts at its candidate `1dd5e8d4a7a327f9f699b82cb2aeab8ce3aeaf73` and records the increment. PR #64, `main`, `dev`, #56 and the frozen design are unchanged.
- Frozen references: Language V1 `324353811ead75630206fa61f230cd9049f1f6ea`; engineering design `eb844ace93828a60fc0056adf5e7bd30dcb2baea`; batch 00 `ae60593f43b96acba889660555c86e6d321f46a3`; batch 01a `2cc21151ca1c4a61e782c46a3de3f6b679d165e1`.
- Candidate commits: `34cda2d` (01c implementation), `ef674be` (01c allowlist), `2350f62` (01d), `1f7aae9` (01e). This record is committed separately.

## Delivered crate, modules and symbols

The workspace still contains exactly one private core crate, `jiesheng-core`, with no runtime or build dependencies and no default or optional features. The locked dev dependency remains `serde_json = "=1.0.157"`. Cargo.lock and uv.lock are unchanged.

| Module | Actual source | Principal internal symbols |
|---|---|---|
| Core conventions | [lib.rs](../../../rust/crates/jiesheng-core/src/lib.rs) | `BitOffset`, `OctetCount`, `BitSpan`, `UseSite`, `ErrorBit` |
| Wire primitives | [wire.rs](../../../rust/crates/jiesheng-core/src/wire.rs), [scalar.rs](../../../rust/crates/jiesheng-core/src/wire/scalar.rs) | 01b `BitPos`, `Octet`, `Region`, `Coord`, `Cursor`, `Frame`, `Scalar`, `WriteMap`; 01d adds `Frame::preflight_read`, `preflight_bits`, `preflight_write`, `child_scope`, public `check_cursor`, `WriteMap::check_unowned` and public `claim` |
| Budget and first error | [budget.rs](../../../rust/crates/jiesheng-core/src/budget.rs), [error.rs](../../../rust/crates/jiesheng-core/src/error.rs) | `Dimension`, `Limits`, `Usage`, `Holds`, `Live`, `HighWater`, `Demand`, `Budget`, `Reservation`, `BudgetFailure`, `BudgetCheckpoint`, `Operation`, `Direction`, `Stage`, `Phase`, `Code`, `Diagnostic`, `FirstError` |
| Access and transaction | [call.rs](../../../rust/crates/jiesheng-core/src/call.rs) | `EventSite`, `CallStart`, `Checkpoint`, `CallState`; `read_scalar`, `read_bits`, `peek_scalar`, `skip_bits`, `write_scalar`, `write_bits`, `with_child`, `checkpoint`, `rollback`, `commit` |
| Value and facts | [value.rs](../../../rust/crates/jiesheng-core/src/value.rs) | `FieldId`, `UseId`, `RuleId`, `InstancePath`, `Presence`, `Knowledge`, `Contradiction`, `FieldMap`, `Value`, `CheckedAssertion`, `CheckedStore`, `ValueStore`, `ValueSlot`, `ValueOrigin`, `FactNamespace`, `FactKey`, `FactEnvironment` |

The 01d preflight methods reuse the 01b conformance, cursor, ownership and bit-order implementation. `Frame::read` and `Frame::write` now call their own preflight methods; all 01b primitive and vector tests still pass. No second wire implementation was added.

The Nox Rust graph check now names the exact authorized integration targets `budget`, `call`, `error`, `value` and `records`, plus the library target. The change in [noxfile.py](../../../noxfile.py) admits those targets; it does not remove a check or lower a lint level.

## Tests, vectors and checks

```text
cargo fmt --all --check
cargo clippy --locked --workspace --all-targets -- -D warnings
cargo test --locked -p jiesheng-core --no-default-features
cargo test --locked -p jiesheng-core --no-default-features --release
python3 tools/check_vectors.py
```

Local locked-toolchain results on candidate `1f7aae9`, plus this record:

| Target | Tests in debug | Tests in release | Coverage focus |
|---|---:|---:|---|
| `budget` | 10 | 10 | frozen dimension order, exact/one-short/zero demand, every affordable prefix, simultaneous deficits, u64 extremes, holds/usage/live/peaks, atomic refusal, first success then denial, invariant misuse |
| `call` | 12 | 12 | independent calls, coverage history, peek/read, cross-byte skip and retry, child return and rollback, parent occupancy, atomic groups, private writer short, allocation failure, explicit commit, zero publication |
| `error` | 7 | 7 | bit zero versus absent coordinate, complete identity, same coordinate with another event, immutable first error, load coordinates, stable code names |
| `records` | 13 | 13 | unchanged 01b records and properties, including the 22 v1 vectors |
| `value` | 8 | 8 | five presence cases, four knowledge states, value invariants, checked assertion separation, use/instance isolation, fact conflicts, transaction rollback |
| **Total** | **50** | **50** | No debug/release difference was observed |

The vector manifest is unchanged: 22 vector-v1 records, SHA-256 of [SHA256SUMS](../../../tests/vectors/SHA256SUMS) is `db5a69c52e1f2e358f71518789427f058ea2e9e677391753f13e9bc454a77c26`. They replay as 12 successes and 10 expected private rejections. No new vector-v1 file was created: batches 01c–01e add accounting, transaction and value behavior that the approved v1 wire record does not express. The new tests derive their expectations from the frozen contracts and are **not** independently signed REVIEWED vectors. Extending the vector format remains a candidate for independent review; the approved manifest was not bypassed.

`cargo deny --locked check`, the locked Nox session and the other repository checks run in GitHub Actions with the locked Rust 1.101.0 toolchain, cargo-deny 0.19.0, uv 0.10.9 and Python 3.14.11. Local runs used Rust 1.101.0 and Python 3.14.7 for `check_vectors.py`. The plain `python3` on the authoring host is 3.9.6 and rejects the tool's `zip(strict=True)`; that is a host-tool mismatch, not a skipped repository check.

Candidate CI evidence (each is the complete three-workflow set on the named head):

| Candidate | Rust foundation | Documentation integrity | Layered schema fixture |
|---|---|---|---|
| `ef674be` (01c) | [52997643723](https://github.com/odango-chan/jiesheng-codec/actions/runs/52997643723) | [52997643881](https://github.com/odango-chan/jiesheng-codec/actions/runs/52997643881) | [52997643821](https://github.com/odango-chan/jiesheng-codec/actions/runs/52997643821) |
| `2350f62` (01d) | [52999081260](https://github.com/odango-chan/jiesheng-codec/actions/runs/52999081260) | [52999081169](https://github.com/odango-chan/jiesheng-codec/actions/runs/52999081169) | [52999081183](https://github.com/odango-chan/jiesheng-codec/actions/runs/52999081183) |
| `1f7aae9` (01e) | [52999903970](https://github.com/odango-chan/jiesheng-codec/actions/runs/52999903970) | [52999903992](https://github.com/odango-chan/jiesheng-codec/actions/runs/52999903992) | [52999904043](https://github.com/odango-chan/jiesheng-codec/actions/runs/52999904043) |

The schema run for `1f7aae9` was still in progress when this record was written; its final state is in the linked run. The 01c and 01d listed runs completed successfully.

## Representative event and ledger evidence

The tests inspect the complete budget snapshots, not total costs alone.

- **Peek then read.** For two input octets with an input-octet limit of one: the root call event pays one step and 4,096 scratch bytes; the incoming message edge pays one step and one depth with 128 frame bytes; peeking bit zero pays one step and the first input octet; the following read of bit zero pays one more step but no second octet. After the read the ledger is steps 4, input octets 1, live depth 1 and live bytes 4,224. Peeking bit eight first covers the second octet; the read at bit zero is then refused at bit zero on `input_octets_consumed`, with the earlier peek charge, cursor and coverage preserved.
- **Nested child.** With root scratch 4,096, each message edge 128, an inner 8-bit write (eight steps and one output octet), and a denied parent write: the paid prefix is 12 steps, one output octet and 4,480 allocated bytes; the live occupancy returns to the root's 4,224 bytes while the peak remains 4,480. The uncommitted output byte, ownership mask, cursor, value slots, checked assertions and facts are restored; the frozen first error is at bit 8.
- **Atomic group.** A complete 8-bit group is one 8-step transfer. With only four inner bits it fails containment before any debit; with a six-step total the group is refused at its start, while two independent 4-bit fields pay six steps and one input octet for the first and are refused at bit 4 for the second. On output the first 4-bit field produces image `A0`, mask `F0`, extent 4 and one charged octet; the group produces none on refusal.
- **Rollback and coverage.** Rollback restores cursor, uncommitted bytes, masks, extent, value slots, checked entries, facts, and holds/live occupancy. It preserves cumulative usage, first-touch coverage and peaks. A later retry pays work again but does not recharge already covered octets.
- **First error.** A frozen diagnostic including operation, direction, stage, phase, owner, use site, indexed path, rule, physical and event ordinals, row/test identity, bit coordinate and deficient dimension is retained. `Some(bit 0)` and `None` differ; two events at the same coordinate remain different identities; operations after a frozen error return that error without charging.
- **Capacity.** Root scratch and frame bytes are preallocated at entry. Output bytes, ownership masks and coverage are allocated before any effect; undo records are reserved before mutation. A private writer shortage after reservation and an allocation failure at entry are reported as `InternalInvariantViolation` before any state exists or changes. A first budget denial changes no capacity or cursor and requests no new storage.

## Internal interface candidates for later batches

These are candidate dependencies for 02–06, not frozen interfaces or new public API:

- `Budget`, `BudgetCheckpoint`, `Demand`, `Reservation` and `BudgetFailure` supply the eight-dimensional ledger and explicit hold/settle/release operations.
- `Diagnostic`, `FirstError` and the wire fault mapping supply typed first-error identity; Load-phase codes exist but the Descriptor reader and contract are not implemented.
- `CallState` supplies per-invocation access, private staging, child scopes, checkpoints, rollback and explicit root commit over the reviewed 01b wire primitives.
- `ValueStore`, `CheckedStore`, `FactEnvironment`, `Presence` and `Knowledge` supply the internal value/fact baseline.

The following are intentionally not yet supplied and must be resolved before the dependent batch can be accepted:

- 01d's access layer is not a plan interpreter. It charges root scratch and message-call frames plus transfer events, but not the 64-byte node-entry tokens, 32-byte observation/recovery records, repeat instances or delegate reservations/settlement of the full schedule.
- Root call and root message-edge events currently share the caller's `EventSite`. A compiled plan must supply distinct event identities before first-error traces are claimed for those events.
- A successful child currently requires budget holds and live occupancy to return to the parent snapshot; a delegate that retains a reservation across a call needs an explicit extension.
- Value enum variants are visible to the internal crate; checked constructors enforce the intrinsic invariants, but a compiled operation must construct or validate values rather than relying on type privacy. Value slots are insert-only; later modifiers need an explicit update/undo contract.
- Fact observation exposes `Contradictory` and conflict evidence, but guarded CallState operations that freeze a diagnostic on a conflict are not provided yet.
- No Descriptor reader, SourceContract, IR, ProfilePlan, Load, public Decode/Encode API, Python binding or formatted output exists. No C2–C6, C10 or C11 constructor execution is implemented. C1, C7 and C8 are present only at the access/frame layer described above.

## Formal status and known risks

- No Lean, Kani or Aeneas result was produced or changed. #56 and its proof branch were not modified. A7 and A8 remain deferred; passing tests are not `PROVED`, and this record claims no A5/A6/A7 evidence.
- The new expectations and tests are author-derived from the frozen contracts and have not been independently recomputed or signed off.
- The first-error projection is internal only. `OutputTooSmall`, illegal widths and stale frames are mapped to internal-invariant classes at execution; the static Load stage must reject their declared causes first.
- `Budget::settle` consumes its reservation by value. An invariant failure after a reservation may leave its hold in place; terminal unwind must restore the parent checkpoint. Functional budget denial never takes this path.
- The route to Python, external visible transactions, capture, formatting and the full NAS scope is untouched by this batch.

## Next starting point

Batch 02 (Descriptor Reader and Contract) under #13, #14, #44 and #54, followed by 03–06, remains to be implemented on this branch. Review should start with the exact 01c–01e commits, this record, and the linked CI runs. No merge, release, tag, Owner acceptance or freeze is implied by this candidate.
