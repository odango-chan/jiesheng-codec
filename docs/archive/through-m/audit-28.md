[Study index](README.md) · [Original lines 1146–1182](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1146-L1182) · Historical evidence only


<a id="budget-audit"></a>
### 4.1.28 Why exactly 225 one-sided denials? · Reconstructed finite audit

**Evidence boundary.** The [snapshot](https://github.com/odango-chan/jiesheng-codec/commit/94f6b77ebc89d53864cec34ee25e7d33c4ac442a) supplies §4.1.27 partitions, totals and two specific thresholds. It does not supply the original ordered requests per input. The aggregate identities below follow directly. The [230-row reconstruction](budget-delta-nas.csv) is one explicit realization of the scheduling assumptions. It reproduces the differences without assigning invented absolute charges. It cannot recover the original first denied instruction.

**Independent checks.** Let a and b be the scalar demands through the ordinary terminal in the eleven- and six-form schedules. Count integer q from zero through max(a,b). Sum max(a,b) = 1,643 − 230 = 1,413. Thus only six refuses in 1,413 − 1,192 = **221** pairs. Only eleven refuses in 1,413 − 1,409 = **4**. Both refuse in 1,192 + 1,409 − 1,413 = **1,188**. Both reach a terminal in **230**. This last category includes ordinary errors. The net increase is 217. The symmetric difference is 225. The 46 extra distinct refusal prefixes in §4.1.27 count a different object.

**Mechanism.** Fix common tests and accesses through the first ordinary fault. Let s count reached optional slots, t their active transitions in the reference and h removed C8 entries. One C7 entry cancels one C2 entry. Mandatory transfers cancel. Each reached optional slot has a C2 transfer and C4 entry. Its guard is common. Hence **b − a = 2s − t − h = s + (s − t) − h**. The first s counts extra entries. The second term counts absent transfers. A present but malformed body can incur the transition before failing validation.

| Slice | Op | Inputs | s | t | h | Changed inputs | Only six refuses | Only eleven refuses |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| REL + RX | D+E | 14 | 0 | 0 | 0 | 0 | 0 | 0 |
| ABBA | D | 5 | 0 | 0 | 2 | 2 | 0 | 2 |
| ABBA | E | 4 | 0 | 0 | 2 | 2 | 0 | 2 |
| P01 | D | 72 | 56 | 30 | 0 | 28 | 82 | 0 |
| P01 | E | 72 | 56 | 30 | 0 | 28 | 82 | 0 |
| P06 | D | 8 | 5 | 4 | 0 | 5 | 6 | 0 |
| P06 | E | 5 | 5 | 4 | 0 | 5 | 6 | 0 |
| P08 | D | 25 | 10 | 5 | 0 | 10 | 15 | 0 |
| P08 | E | 25 | 25 | 20 | 0 | 25 | 30 | 0 |
| Total | D+E | 230 | 157 | 93 | 4 | 105 | 221 | 4 |

**How to reproduce each row.** Use §4.1.27 order. The CSV key is (slice, op, input). Slash separates input components. A dash means unavailable. The local terminal is a coarse classification at full funding. It makes no claim about the enclosing message.

1. REL and RX retain their schedule costs. ABBA removes a child entry only after the LV checks allow the body. This occurs at lengths 2 and 255 with enough bytes on receive and at both legal send sizes.
2. P01 uses operation/count/tail. Apply §4.1.12 count bounds before tail validation. In each direction 24 fail count and 20 fail shape before slot dispatch. The other 28 reach both slots. Absent, P and PQ have multiplicities 9, 8 and 11. Their deltas are 4, 3 and 2. Thus 9×4 + 8×3 + 11×2 = 82. Receive residual 3 and send Q alone never enter. The count depends on this ordering.
3. P06 uses L/t on receive and the supplied length or absence on send. At J=2 only L=5 or 13–118 reaches the slot. One absent and four present visits per direction cost 2 + 4 = 6 extra. Receive 13/8 and 13/6 fail after selection. Send 6 and 113 also fail after selection.
4. P08 uses S/residual or S/supplied size. Only residual 0 or 3 reaches receive dispatch. Send selects by presence before checking width. Per S this gives 2 + 1 on receive and 2 + 4 on send. Present sizes 0, 2 and 4 fail. Present zero differs from absence.

**Relative sweep.** For each row subtract the common demand. Sweep from zero through max(t+h,2s). Test the two thresholds independently. For each one-sided denial store u = q − min(a,b) in `relative_q`, separated by vertical bars. Absolute q is the lower full demand plus u. Ties have no u. The histogram of (delta, inputs) is (−1,4), (0,125), (1,33), (2,34), (3,16), (4,18). There are 105 Decode and 120 Encode differing pairs. Of these, 206 distinguish exhaustion from local success and 19 from ordinary rejection (P06 contributes 4, P08 send contributes 15). This terminal split is conditional on the ordering above.

**Counterfactual controls.** Remove only the extra optional entry price and 64 + 4 = 68 differing pairs remain. Remove only the absent transfer price and 157 + 4 = 161 remain. Remove both and four remain. Restoring a C8 entry as well matches scalar totals by construction. None of these controls authorizes skipping work. For P08 with S=1 and zero residual, q=4,5 separates the schedules. For ABBA 2/2, q=7 separates them in reverse. No single additive correction preserves all thresholds.

**Order control.** Move only the P08 send width rejection for present malformed sizes ahead of slot dispatch in both models. This requires an already available size. The 15 inputs lose one delta each. The differing count falls to 210, including four ordinary rejections. The alternatives still reject these sizes at full funding. This distinguishes the proposed ordering from one nearby choice without establishing uniqueness. Do not move the check in an admitted plan on this evidence.

**Limit.** Agreement on exhaustion alone says nothing about the first refused site in the 1,188 joint refusals. Future runs must retain ordered requests, absolute demands, ordinary faults and return state per input under a pinned version. Compare [logical prefixes](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#budget-contract) before claiming substitution. No Rust or whole-message benchmark is inferred.
