[Study index](README.md) · [Original lines 1484–1554](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1484-L1554) · Historical evidence only


<a id="presence-nas"></a>
### 4.1.34 Which presence tests can drive a decision? · PROPOSED

[231 bindings](presence-audit-v8.csv) · [2,519 finite comparisons](presence-vectors-v8.csv) · [Semantics](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#presence-contract) · [Proof plan](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#presence-proof)

**Question and scope.** Does each executable predicate justify the same structural decision, sending obligation and receiving action? The unit is a rule ID and binding ordinal, independent of reuse. In §4.1.33 the 8 rules cover the cycle review only. This review includes conditions outside cycles.

**Sources.** Use [NAS 2.4.0](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/README.md), ca-schemas `73b5a7c`, Registry v8. Read [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) by clause through the release-specific links in the ledger. Use [TS 24.007 V19.5.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116) for M/C/O and [TS 24.008 V19.5.0 §10.5.6.13](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=707) for TMGI. Section numbers without a document number refer to TS 24.501. Match the message table and its conditions under [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1). For inner bindings read the figure, value table, notes and enclosing layout. A conditional field option inside a structure does not give it message-level C status. In table 8.2.7.54.1.1 the four assigned type 6 tags are O at that nested site. Rule 72 selects their variants.

**Reconstruction.** Join [rules](condition-rules-v8.csv), [targets](condition-bindings-v8.csv) and ordered [operands](condition-operands-v8.csv) to [the registry](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto). Resolve enum literals from the pinned files. Match owner, field, number, scope and relation. Use 12 message tables to match IEI and class for all 30 tagged targets. The ledger numbers 1–122 follow registry order. They are review indices, not field numbers. Its English evidence fields are shared machine data. Each row records the predicate, source, table or figure, sender basis, receiving scope and primary action. Additional clauses qualify the local reading. Direction 0 means UL in the operand ledger.

| Site | Bindings | Raw assignments | Passing send pairs | Failing receive pairs if enforced |
|---|---:|---:|---:|---:|
| Inner equivalence | 201 | 77,192 | 77,192 | 77,192 |
| O, BOTH, sufficient | 6 | 286 | 561 | 11 |
| O, BOTH, necessary | 18 | 4,948 | 5,967 | 3,929 |
| O, ENCODE, sufficient | 3 | 32 | 48 | 0 |
| C, BOTH, equivalence | 3 | 48 | 48 | 48 |
| Total | 231 | 82,506 | 83,816 | 81,180 |

For each operand of width w enumerate 0 through 2^w−1. Use the product within one binding, then sum across bindings. Evaluate the postfix expression on each tuple. All 231 domain sizes and true counts agree with the earlier ledger. There are 67,457 true tuples. Pair each tuple with absent and present. This gives 165,012 pairs. For N tuples with T true, equivalence passes N, necessity passes N+T and sufficiency passes 2N−T. ENCODE has no receive check. This is a counterfactual enforcement experiment. [The option contract](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto) preserves relation metadata. These counts do not describe observed Codec rejections. Raw products include reserved codes, unreachable ancestors and values paired with missing parents.

**Receive projection.** The 27 O sites include 24 BOTH. Enforcing them would add 3,940 unsupported presence diagnoses. The 3 C sites are PDU session ID with IEI 12H. Valid triggers are 1/8 on UL and DL NAS TRANSPORT and 8 on CONTROL PLANE SERVICE REQUEST. There are 5 positive missing-ID cells. The other 43 are reverse exclusions without independent support in the cited clauses. Removing reserved types 0/13/14 leaves 34 reverse cells. Restricting the control-plane example further to 2/7/8 leaves 24 across the three sites. Neither subset establishes message reachability. Missing, ignored or unresolved types lie outside the numeric product. Keep those paths distinct. Do not infer a ban or blanket permission.

**Primary dispositions.** Read the action column as one review priority per binding. The last column counts the 204 equivalences. Secondary requirements still apply.

| Action | All | Equivalences |
|---|---:|---:|
| KEEP · retain on its stated domain | 130 | 127 |
| COMPOSE · add or verify joint constraints | 14 | 14 |
| GUARD · qualify input or parent | 12 | 12 |
| RX_POLICY · separate local handling | 33 | 33 |
| OPEN · conflicting or incomplete text | 5 | 5 |
| REVISE · change predicate, domain or obligation | 13 | 10 |
| TX_SCOPE · retain implication on send | 9 | 0 |
| TX_REVIEW · check exclusivity of permission | 12 | 0 |
| SPLIT_C · prove each direction separately | 3 | 3 |

The 24 O/BOTH rows need a scope decision even where another action takes priority. They split into 9 TX_SCOPE, 12 TX_REVIEW and 3 REVISE. Of the 18 necessary guards, 96/99/100/101 have explicit exclusivity. The 12 TX_REVIEW rows express a permission or purpose that alone cannot prove exclusivity. Rows 97/98 need additional branches. Retain the T3512 guard as a candidate, never as a requirement to send. Rows 102/103/109 already restrict checking to send.

#### Comparing independent domains

Read each row below as a separate projection. The CSV lists every input and both membership bits. The SOR bit means a length read. PAYLOAD means assignment of a known body. These results cannot be added into a message count.

| Test and indices | Inputs | Old → candidate | Reason |
|---|---:|---:|---|
| EST 94+97 | 1,024 | 743 → 748 | Cause × timer × ordinary indicator. Add five timerless cases. |
| MOD 98+99 | 1,024 | 501 → 506 | Cause × timer × congestion indicator. Restore a conditional congestion branch. |
| LCS 114 | 4 | 2 → 2 | One addition and one removal despite equal totals. |
| SUPI 18 | 16 | 4 → 8 | Exactly one of IMSI and NAI. Receive codes 4–7 use IMSI. |
| TAIL 11+12 | 24 | 6 → 14 | Four modifications each recover zero or one tail octet. |
| EBI 14 | 14 | 7 → 13 | Per parameter, six ordinary DL identifiers cease to require EBI. |
| LINK 76 | 8 | 4 → 3 | Remove UL with SI6LLA set and no address. |
| SD 28–30 | 16 | 3 → 4 | At cause 0 restore length 5 with exact offsets. |
| PAYLOAD 35 | 16 | 16 → 13 | Exclude reserved types before complement. |
| IPHC 2 | 256 | 252 → 253 | Type alone at length 4 is a receive candidate. |
| ECS 92 | 5 | 4 → 5 | Known address, proven boundary, allow an explicit zero indicator. |
| SOR 46+48 | 8 | 1 → 1 | Parent already requires list type and indication. |
| CAG 65 | 8 | 4 → 3 | Forbid CAILI without LCI on send, even with no pair. |
| POS 108/113/121 | 96 | 48 → 91 | Positive-only sensitivity on raw type codes. Reverse remains open. |

**EST.** [§8.3.3.6](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.3.6) gives one permission. [§6.4.1.4.1](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.4.1) separately permits the ordinary indicator without a timer at 50/51/57/58/61. Add this disjunct to the existing guard under row 94. At cause 50 an absent timer and present indicator are sufficient to expose the omission. [§6.4.1.4.3](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.4.3) contains general timerless ignore wording and a specific RATC instruction for these causes. Preserve the IE. Resolve the scope of the general instruction before assigning other bits to the procedure. Both readings exclude a presence-only rejection.

**MOD.** [§8.3.8.2](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2) lists a non-congestion permission. Treating it as exclusive makes the timer required by [§8.3.8.2A](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2a) unreachable at 67/69. [§6.4.2.4.1](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.1) gives a separate general permission and restrictions. [§6.4.2.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.2) handles timers for 26/67/69. In an eligible ordinary procedure add one timer case for 26 and two each for 67/69. Do not add a congestion indicator for 26. On receipt with timer, 26 ignores both indicators, 67 ignores the ordinary one, 69 ignores its RATC and EPLMNC bits. High priority and emergency exclusions stay in the procedure. This is a narrow repair, not a complete whitelist.

**LCS.** [§8.2.11.3](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3) includes type 7. [§5.4.5.3.2 case k and note 3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2) distinguish AMF termination from LMF routing. [§5.4.5.3.3 j](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.3) consumes routing when provided. Retain the static positive check for 3/11/12. At 7 allow both shapes in the structural layer. Apply omission for AMF and inclusion for LMF at the procedure layer. The four cells compare endpoint-aware sending. This layer cannot be reconstructed from type 7 alone.

**Inner decisions.** Row 18 needs [SUPI interpretation](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) before CHOICE. Row 76 needs [a zero-bit send constraint](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) even when no body exists. Rows 11/12 compare contiguous tails under [§9.11.4.13 note 1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13). Do not treat structural candidates as complete send permissions. At 28 use 4/5/8 for SD. Also check [§9.11.3.75 notes 5–7](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75). Cause 2 excludes mapping and timer-list type 1 requires cause 3. The flag tests alone cannot check these. At 48 the parent in [the layout](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L7074) already supplies both guards. At 65 the converse error remains possible under [§9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86). An absent child cannot legalize a forbidden parent header.

**Limits and migration.** The 13 priority edits span 11 rules (2, 11, 12, 14, 18, 28, 76, 92, 97, 98, 114). OPEN covers the DEI bit conflict at 9 and the CP-PRUK question at 81/83 for 64-bit format. ECS nibble order remains separately disputed. Preserve original observations. Keep the old ledger as the snapshot result. Reissue typed rules, linked layouts, descriptor and generation evidence together after review. Preserve field numbers. Recompute paths, SCCs, schedule, budget and first error after migration. The other 258 procedure rules, delegated and incomplete shapes, rights review, binary execution and machine proofs are outside this result.
