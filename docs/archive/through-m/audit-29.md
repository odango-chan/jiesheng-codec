[Study index](README.md) · [Original lines 1183–1219](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1183-L1219) · Historical evidence only


<a id="schedule-nas"></a>
### 4.1.29 ProfilePlan schedule comparison · Finite design experiment

**Question.** Can [A, B and C](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-schedule) reduce handler entries while preserving the [logical prefix](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#schedule-contract)? Reuse only the input keys and local classifications of [§4.1.28](audit-28.md#budget-audit) at [67138b7](https://github.com/odango-chan/jiesheng-codec/commit/67138b7353591d27e8076cd2bbab7cfc6b03e8c3). This experiment defines a new, explicit local event alphabet. Its work total cannot be compared directly with 1,409. It covers three tail fragments and keeps three control fragments on A. It excludes filter contents, actual delegated decoding, whole-message errors and production timings.

#### Physical comparison

Count one entry for the local head, even if it rejects. A adds one per reached optional handler and one per selected body, including a failing body. B replaces the two P01 handlers with one resumable pair indexed by the checked tail class. The masks for absent, P and PQ are 00, 10 and 11 in P/Q order. Preserve both decisions and independent child calls. C models one fixed local handler per directional fragment. It inlines the local checks and span operations. Exits and internal branches remain. Treat the body spans as atomic local operations here. A real external call would split the block. Count entries once per input at full funding, without the test continuation.

| Fragment | Inputs | A | B | C | Work in each | Budget cases |
|---|---:|---:|---:|---:|---:|---:|
| P01 | 144 | 316 | 260 | 144 | 780 | 5,184 |
| P06 | 13 | 31 | 31 | 13 | 72 | 7,470 |
| P08 | 50 | 110 | 110 | 50 | 185 | 1,285 |
| REL + ABBA + RX | 23 | 23 | 23 | 23 | 45 | 7,892 |
| Total | 230 | 480 | 424 | 230 | 1,082 | 21,831 |

B saves 56 entries, all from P01. C saves 250 conditional on all six local bindings being available. The one-entry result follows from the chosen template boundary. It does not remove the 157 reached optional tests or their debits. For Decode P01 4/0/2 the entries are 5, 4 and 1. All retain 11 work units and two octets. Work limit 4 with adequate byte capacity admits pT and refuses pE. An advance debit for both would instead refuse at pT.

**Static inventory.** Exclude the unchanged controls. Count a distinct site by fragment, operation and name. P01, P06 and P08 keep 22, 16 and 11 logical sites respectively. Per direction A has 5+3+3 headers, B has 4+3+3, C has 1+1+1. Both directions give 22, 20 and 6. B adds six mask rows before sharing. Under the [size model](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.md#schedule-size), B saves space only if 2H > 6M + K and C only if 16H > K, each using its own K. If H=8, M=4 and K=0, B grows by 8 bytes. C can absorb less than 128 extra bytes for a net saving. These are hypothetical prices. No byte layout or peak memory result is assumed.

#### Reproduction and failure checks

Read [the per-input ledger](profileplan-schedule-nas.csv). Its key is (slice, op, input). The sites column lists the funded reference path in order. A plus suffix gives the octet charge, equals the symbolic result and an exclamation mark the local fault. T, E and G after a slot name denote transfer, entry and guard. Each site costs one work unit except the pre-access failures key!entry, L!missing and end!short. Each rank site also costs one instance. Octets use the input dimension on D and the output dimension on E. Other dimensions are fixed inactive. Symbolic spans preserve length and owner only.

- P01 checks operation, count and tail before the pair. C uses zero-count operations {1,2,4,6} or positive-count operations {1,3,4,5} and tail bitsets 4,1,7,7,7,7 indexed by operation. Tail indices 0–3 follow §4.1.27. A uses the direct intervals. B uses the common head and projects the mask at the original sites.
- P06 at J=2 processes priority first. D checks the residual before the slot, then reads L, checks range, checks extent and visits V when selected. C compares total length with 5 or 13–118 and then t+6. E checks selected t before L and V. P08 checks receive shape before selection. E records presence first and checks width only inside the selected body.
- REL uses an imported key, ABBA a bounded length and span, RX a physical rank and one octet per occurrence. These unchanged controls exercise the harness only. An empty receive list has no event.

Generate the ordered paths separately for the specialized tails and compare every site, request, symbolic result and local error against A. B shares A's body rules. Then use one common precharge model. For each path let W, X and R be funded work, octets and instances. Sweep the Cartesian product [0,W] × [0,X] × [0,R] in integers. Check octets, instances, then work atomically. A denied site has no effect. An admitted ordinary error retains its charge. Compare the terminal class and site, prefix length, retained use, committed local end and publication flag. Failure restores the entry cursor and publishes nothing.

Run the return alone (6,670 cases). For each of the 96 successful local paths also append one sibling charging one octet and one step (8,060), then separately a one-step parent fault (7,101). Recompute the bounds for each run. No mismatch appeared against A in 21,831 cases per candidate, including 13,939 on the three targets. Shared charging rules cannot independently validate themselves. Equal event sequences establish only the modeled observations.

**Negative controls.** On the original return grid, omit T on absence (238 different outcomes), precharge pT and pE together at pT (116), or reject malformed P08 send widths before the slot (75). The miss columns count these differences separately. A moved refusal site counts even when both sides fail. Do not sum the columns as distinct inputs.

**Wider path check.** Without budget injection compare funded traces on 30,735 local inputs. P01 uses six operations, counts 0–15 and four tails per direction (768). P06 D uses L=5–119 with all t=0–255 only for L=13–118 and one unavailable marker otherwise (27,145). E uses absence or t=0–255 (257). P08 uses five S values and 0–255 on D and E, plus absence on E (2,565). All three schedules agree, with 550 local successes. This includes deliberately malformed shapes. It supplies no clause-level acceptance, general equivalence or runtime speed claim.
