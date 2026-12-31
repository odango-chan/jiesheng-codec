[Study index](README.md) · [Original lines 3365–3454](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L3365-L3454) · Historical evidence only


<a id="oc-nas"></a>
### 4.1.51 I · Removing CASE and defining object dispositions · Proposal and finite tests

Use the [H](audit-50.md#ot-nas) inputs and versions. R is the original snapshot. I is the [object set candidate](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#oc-author). Test compatibility and protocol changes separately. Unqualified clauses refer to TS 24.501 V19.6.2.

#### Accounting for 57 field options and 11 domains

The [member ledger](choice-cases-v8.csv) records PB numbers, types, sources, decimal keys, conditions and historical kinds. [H sources](choice-sources-v8.csv) cover all 35 groups. Codes in this table are hexadecimal. Join on qualified group name.

| H domain | CASE | Independent evidence and retained facts in I |
|---|---:|---|
| Ipv6ConnectionInformation | 2 | [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) I6ATI 0 address, 1 prefix. Recover by equality and remove domain |
| Ipv4v6ConnectionInformation | 2 | Same clause. I6APPI 1 address, 2 prefix, 0 absent, 3 reserved. Remove domain |
| AdditionalParameter | 3 | [24.008 table 10.5.154](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) 0023, 0024, 0041. Keep residual 15. First two are uplink indicators and downlink values |
| PacketFilterComponent | 25 | Check each code in [table 9.11.4.13.1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13). Tags 19–22 give 8A, 86, 8B, 87. Keep residual 99. Never guess length |
| QosFlowParameter | 7 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) 01–07. Keep enum and residual 15. UE cannot send 07 in mobile-originated 5GSM messages |
| ServiceLevelAaParameter | 7 | §9.11.2.10 10, 20, 30, 40, 70, A-, 50. Keep residual 15. A- occupies the high nibble |
| ServiceLevelAaServerAddress | 4 | [§9.11.2.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.12) 01–04. Keep enum. Multiple members share bytes |
| MulticastMbsSessionInformation | 3 | [§9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) 1–3. Keep enum separate from operation bits |
| Non3gppDevice | 4 | §9.11.4.41 1, 2, 3, 5. Keep immediate parent type association. Leave out reserved 4 |
| N3qaiParameter | 0 | [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) Keep residual 18. Discard unsupported parameters by length |
| Type6IeContainerEntry | 0 | [§9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) Keep embedded namespace. Preserve the H split of 250 and 2 |

Remove 57 CASE uses and the extension definition. Recover 4 from guards. Move 53 explicit associations into 7 domains. Keep 9 domains with 4 types, 5 residual targets and 1 embedded flag. Move 9 code_kind assignments with 8 distinct values to a separate v8 exporter. The original 833 rules remain unchanged. Two inline LP-WUSPS and four Type 6 code attributes lie outside these 57 entries.

| Bytes with original comments | H | I | I − H |
|---|---:|---:|---:|
| Message and IE inputs | 524,283 | 523,187 | −1,096 |
| Registry | 1,181,436 | 1,181,281 | −155 |
| Combined above | 1,705,719 | 1,704,468 | −1,251 |
| Generated PB source | 1,854,618 | 1,854,438 | −180 |
| Descriptors with imports | 1,047,791 | 1,047,330 | −461 |

Author inputs shrink by 0.073% from H and 4,501 bytes from G. The additional [action table](choice-actions-v8.csv) has 25 data rows and 1,683 bytes. Packaging it gives 1,706,151 bytes, 432 more than H. Account separately for 1,134 bytes of compatibility code. Compiler and test code are outside declaration costs. Independent selection and receive semantics motivate the proposal.

#### Scope of common action rows

Group and qualified domain select a row. Columns give classification, required bound, send constraint, receive action and clause. Identify shape before classifying known and unknown keys. Reserved values can occur inside known types. Match-all selects a zero-octet member. Operation 6 selects no list. Discard still counts a raw occurrence. Never automatically resend ignored items.

Domain labels abbreviate qualified predicates. CI checks row ownership, uniqueness and disposition constraints. Dedicated evaluators exercise AA and operation 6. Remaining cases retain the domain evidence in [H](audit-50.md#ot-nas). There is no general predicate solver. Residual carriers do not authorize arbitrary skips. In particular, filter components lack independent bounds and require escalation.

#### The 16 AA low nibbles

1. [Table 9.11.2.10.1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) applies §7.6.1, 7.6.3 and 7.7.1 to individual parameters. A- is a single-octet type. Separate known key recognition from bit 1 validity.
2. [§9.11.2.17](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.17) reserves SLAPI zero. [24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) classifies it as a syntax error. Deny A0, A2, A4, A6, A8, AA, AC and AE on send. Remove this parameter from the effective view under [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7). Retain raw history and valid siblings.
3. [24.007 §11.1](https://itecspec.com/3gpp/rel-19/24.007/s/11.1) permits either received spare bit. Set bits 2–4 to zero on send. A1, A3, A5, A7, A9, AB, AD and AF can all indicate pending. Canonical send emits only A1.
4. [§7.6.3](https://itecspec.com/3gpp/rel-19/24.501/s/7.6) limits unauthorized repetition. Record first occurrence. A0 A1 does not revive the second. A1 A0 retains the first. Unknown B0 does not consume A1. Truncated 70 commits no local result. Do not synthesize an empty container when all parameters were ignored.

Test standalone 72 and EPCO 0041 under both [§8.3.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7) and [§8.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.9). The old engine accepts all 64. The revised model removes 32, normalizes 28 and preserves 4. Add 14 adjacent or truncated cases. Direction defines the fixtures. Procedure permission to send these containers remains outside the test.

<a id="oc-qos"></a>
#### QoS operation 6 and trailer segments

[Table 9.11.4.13.1 and figure 9.11.4.13.2](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) give high bits 110, DQR at bit 5 and count 0 in the low nibble. The filter list is empty. Preserve the R-COUNT-QOSRULE-PACKET-FILTERS constant and R-QOSRULE-PACKET-FILTER-LIST-VARIANT branches. Complete the logical block even without a member.

| Operation | Precedence and QFI segment presence | Rule |
|---|---|---|
| 1 | 11 | Creation requires both |
| 2 | 00 | Deletion forbids both |
| 3–6 | 00, 10, 11 | Modification structurally permits contiguous prefixes. Note 1 excludes 01 |

6 × 4 gives 24 abstract combinations. This structural reading permits 14. The old equivalences admit 6. The difference is 8. For operation 6 the 3 lengths are 1, 2 and 3, counting from the operation octet. One trailer byte is precedence only. This does not establish procedural permission for an empty modification. [§6.3.2.4](https://itecspec.com/3gpp/rel-19/24.501/s/6.3.2.4) also checks prior rule existence, DQR consistency and resulting precedence. A key alone cannot determine a procedural cause.

Split permission from obligation in R-QOSRULE-PRECEDENCE and R-QOSRULE-QFI-OCTET. Preserve creation and deletion constraints. Treat the second segment atomically. Declare width 8 for the first segment and exclude decimal 80. In the second segment bit 8 is spare. Bit 7 carries the uplink segregation request and is spare downlink. The low 6 bits carry QFI. The network must not send zero. Uplink zero only denotes unassigned. Explicit zero differs from absence.

**Isolated causal controls.** In [decode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/decode.go) and [encode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/encode.go) layout skips fields owned by Placement. [placement_segment.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/placement_segment.go) matches a field anchor against the selected member. Operation 6 skips both members and loses the trailer trigger.

Use uplink 2e0101c9, IE 7A, QRI 01 and operation C0. Recompute both lengths for each row. Necessary-only conditions are diagnostic interventions. Global relaxation would weaken creation requirements.

| Cumulative intervention | No tail | Tail 01 | Tail 0101 |
|---|---|---|---|
| I compatibility | MISSING_MANDATORY | INVALID_LENGTH | INVALID_LENGTH |
| 3 bindings necessary only | exact | INVALID_LENGTH | INVALID_LENGTH |
| Complete empty block and test remaining length | exact | UNSUPPORTED_RULE | UNSUPPORTED_RULE |
| Precedence coordinates 1/8/8 | exact | exact | INVALID_DESCRIPTOR |
| Account for spare bit 8 of segment two | exact | exact | exact |

The 16 interventions cross 4 execution paths and 4 descriptors. The old path ends at octet 4 against a declared end of 6 with both trailers. Restoring the trigger exposes missing width in the first segment, then uncovered relative bit 0 in the second. Accounting for its spare high bit also restores the two-trailer case followed by a deletion rule. Tail 0181 normalizes to 0101. This diagnostic experiment still accepts reserved precedence in 50 and 503F and rejects uplink 0000 with a QFI lower bound of 1. The independent model below handles these separately. Do not ship the diagnostic descriptors.

<a id="oc-tests"></a>
#### Reproduction and limits

[Isolated scripts](https://github.com/odango-chan/jiesheng-codec/tree/d291f817adff3c0cf0b8cf1956a764a6e75d4a71/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52664308788) · [Wire ledger](choice-tails-v8.csv)

1. Cover 58 messages, 461 structures, 1,930 fields, 35 groups with 154 members and 833 rules. H and I match on normalized options, positions and result inventories. Compare 501 generated class stub trees against R. Reject 7 malformed tables. A valid key swap passes structure and changes 2 entries in the differential.
2. Pyright resolves 461 classes, 1,929 direct fields and 1 shim. The generated index resolves 34 sources, 149 ordinary members and 5 fallback members. Buf resolves 833 rule keys and 427 IE sites. Numeric mappings and raw Registry text have no native definition navigation.
3. Compare R and I through the same Go engine on messages, deterministic PB, encoded output and structured errors. No migration differences across 408 samples, 8,442 prefixes, 598 appended cases, previous suites of 1,653 and 1,388 probes and 794 new probes. Original samples still have 47 decode failures, 19 encode failures, 3 differing re-encodings and 339 exact matches.
4. The old engine accepts 74 and rejects 720 new probes. The ledger records 792 protocol comparisons excluding 2 deletion controls. The 704 operation 6 grid cases cover both directions, both DQR values, 16 counts and 11 tails. The old path rejects all. The independent structural model rejects 674, preserves 24 and normalizes 6. Of 10 adjacent rule tests, 6 retain the next boundary and 4 fail. Also test 8 direction and tail presence combinations, 512 cases each for precedence and final byte, and 12 truncated prefixes.
5. The profile model covers only the listed fragments. The effective column gives a parameter body or current rule. Raw input preserves the complete message. Message paths establish direction. General equivalence, full procedural conformance and Rust correctness remain unproved. [OC-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#oc-proof) remain open.
