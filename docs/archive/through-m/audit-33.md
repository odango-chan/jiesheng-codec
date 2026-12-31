[Study index](README.md) · [Original lines 1407–1483](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1407-L1483) · Historical evidence only


<a id="cycles-nas"></a>
### 4.1.33 Forward dependencies and strongly connected components · proposed

Can a condition authorize its own first read? Use the [fixed input](https://github.com/odango-chan/jiesheng-codec/tree/a338fabeb38e0b115931f9d6f6705a8b22eb42e5/examples/NAS) and [availability inventory](audit-32.md#availability-nas). Compare the next action with independent evidence. Treat a change of accepted values as a Schema review item. No source files were changed.

[Operand occurrences](dependency-reads-v8.csv) · [Rooted paths](dependency-paths-v8.csv) · [Graph counts](dependency-graphs-v8.csv) · [Cyclic members](dependency-cycles-v8.csv) · [Candidate vectors](dependency-vectors-v8.csv) · [DC-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#cycles-proof)

#### Population and forward references

All 380 conditional rules match 489 distinct target fields by owner, name and rule ID. The 122 executable rules cover 231 bindings. The 258 semantic rules cover 258. Of the 680 ordered operands, 267 read values, 39 test presence, 372 refer to 256 distinct procedure keys and 2 read message direction. Procedure keys stay outside the public Codec.

Compare encoding_order within the owner. For a direct child compare its containing slot. The 240 local and 50 child references give 274 earlier and 16 later operands. The other 390 comprise 12 parent, 1 grandparent, 3 sibling imports and 374 non-field operands. Earlier position alone cannot prove publication.

| Later operand | Occurrences | Decision |
|---|---:|---|
| IPHC type → container | 1 | Bound the tail independently. |
| ECS indicators → methods and list | 2 | Establish the indicator position first. |
| Registration and Control Plane type → payload | 2 | Retain a sender implication. Frame by tag. |
| Control Plane CIoT small data → other optional items | 11 | One SEMANTIC_ONLY rule. Its absence tests stay in the procedure layer. |

#### Reconstructing the graphs

Use consumer → prerequisite. Count distinct ordered pairs for SCCs. Keep parallel reads for semantics. RULE includes isolated rules and links to a referenced field's condition owner if present. DECL uses target and ref, with common named leaves for context keys and direction. Other graphs include only edge endpoints. Number each graph's components from 1 by lexicographically sorted member lists. Both Tarjan and Kosaraju returned identical partitions for all 15 graphs.

Expand 58 message and 6 independent roots along declared child slots, with one symbolic occurrence per repeated path. This visits 1,839 types and 5,955 field positions. Join paths by edge to recover all 680 operands across 1,190 occurrences. PATH uses consumer → producer. ALL adds consumer → gate for 52 child and 12 sibling reads. Each sibling also adds body → gate. The 3 alternatives at each of 4 carriers share that last edge. No blanket parent-to-descendant edges are assumed.

D retains executable BOTH bindings. E also includes the 3 Encode-only bindings. For a derived length read in E, add producer → consumer as a conservative measurement dependency when reverse names its length rule. These 12 bindings involve 9 FOLLOWING_OCTETS_IN_ELEMENT rules and yield 32 rooted edges. This projection covers reads of conditions and these immediate size dependencies. It excludes a global analysis of all layout, delegation and error paths.

| Graph | Vertices | Edges | SCCs | Cyclic SCCs | Members in cycles |
|---|---:|---:|---:|---:|---:|
| RULE | 380 | 38 | 380 | 2 | 2 |
| DECL | 842 | 678 | 841 | 1 | 2 |
| PATH | 1,510 | 1,188 | 1,506 | 4 | 8 |
| ALL | 1,522 | 1,247 | 1,514 | 7 | 15 |
| D | 1,005 | 815 | 997 | 7 | 15 |
| E | 1,010 | 853 | 970 | 29 | 69 |
| D_FIX | 1,019 | 829 | 1,019 | 0 | 0 |
| E_FIX | 1,056 | 867 | 1,056 | 0 | 0 |

RULE has self-edges for IPHC and ECS. DECL sees only IPHC. ECS reads two bits inside a child. Adding the child slot closes the return paths. Importing the effective type at each payload site exposes two further cycles. These are candidate waits under an eager reading of all relations.

For FIX, replace each forward executable edge t → p by t → independent evidence for t. Keep check(t) → t and check(t) → p as observations with the original authority. Decode uses a verified remainder or retained tag. Encode uses the supplied shape. For SIZE replace only the reverse edge p → t by p → input shape of t. These added leaves are hypotheses. They require the [publication and rank proofs](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-cycles). No wire action follows from metadata alone.

Withdrawing one class at a time restores 4 IPHC, 1 ECS and 2 TAG components in each operation. Withdrawing SIZE restores 22 more on Encode. For example, measure the supplied TMGI contents as 3 or 6 octets, then check MCC/MNC presence against the length. The extended rejected S-NSSAI has 3 reads sharing one prefix per occurrence. The time window also measures the nested recurrence end. Verify independent measurement before enabling the schedule. No field rewrite follows from these size cycles alone.

#### Four decisions against TS 24.501 V19.6.2

**IPHC.** [Figure 9.11.4.24.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082) and the [container note](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085) give a fixed 3-octet base and container ⇒ type. The converse and a universal nonempty container do not follow. [Type 0](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1084) maps to profile 0x0000. Its [IR header](https://www.rfc-editor.org/rfc/rfc5795.html#section-5.4.1) ends at the CRC. An optional IP packet belongs to the payload. This supports caution about a universal minimum. It gives no independent NAS send permission.

Replace the mutual entry test in the [layout and condition](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1101-L1209) with a bounded optional tail. For a complete TLV with value length L, classify L below 3 as short, 3 as base only, 4 as type with zero following octets and 5 through 255 as type plus L−4 octets (at most 251). Example fragment `66 04 00 00 01 00` ends at the type. Decode proposes one type-only projection. No fabricated empty field or read into the next IE. Encode preserves the declared type and refuses a second spelling with explicit empty bytes unless normalization is agreed. Keep origination of this shape outside strict support pending profile evidence. Review this projection against v8 before activation.

**ECS.** Use [table 9.11.4.34.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105) for the low address nibble and high spatial nibble. Record the reversed [figure](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1102) as a conflict. Spare address types ignore the IE. Address 15 passes the remainder up. For 0, 1 and 2 first bound IPv4, IPv6 or length-prefixed FQDN. Spatial 0 consumes nothing. For 1 through 3 validate the 2-octet length and extent. Ignore unknown spatial conditions locally. Require independent proof of their extent before continuing. Never search for an apparent flag byte.

Change the [indicator relation](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L14147-L14256) and [layout](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L13904-L13978). Within a proven tail, no remainder means no indicator. Otherwise read one octet. Bit 1 selects a methods octet and bit 2 selects the list with its 3-octet length. Check both extents. A selected but truncated child stays a truncation at this boundary. Preserve a present 00 with no children. The table supplies no requirement for a set bit. The v8 reverse implication would exclude that shape. Encode checks the two flags against explicit children and preserves indicator presence. This is an independent IE root.

**PayloadContainer.** [Registration Request](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787) and [Control Plane Service Request](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=832) use optional TV 8- before optional TLV-E 7B. [§8.2.6.17A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=790) and §8.2.30.3 require a type when sending a payload. Keep the [registration](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L18959-L18986) and [control plane](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L24152-L24179) implications as sender checks. By [TS 24.007 V19.5.0 §11.2.4–5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116), optional absence alone cannot diagnose a missing conditional IE. Apply [§7.6.2–3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) and [§7.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=778) before publishing. For non-CR disorder and unpermitted repeats the UE must ignore the offending or subsequent occurrence. The network should follow suit. Bind that network policy explicitly here. A late ignored type cannot repair an earlier payload. A duplicate cannot replace the retained key.

Require a retained typed import for all [body alternatives](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L6013-L6080). UL and DL NAS Transport use mandatory #5 before #7. The optional sites use #34 before #35 and #9 before #10. Frame a complete 7B independently. While pending, stop or use separately authorized bounded deferral. If no effective key survives, retain only a bounded diagnostic and mark typed interpretation unsupported. Never infer a value from the procedure or take NOT_IN on absence. Under [table 9.11.3.40.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=960), separate reserved 0, 13 and 14 before the complement. Keep their disposition with the carrier policy. For admitted keys, 10 selects event, 15 multiple and the remaining defined codes select the raw shape. Check applicability separately.

Guard [PDU session ID](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L24208-L24237) and [additional information](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L24331-L24360) by effective type presence. §8.2.30.5 supplies a positive obligation at 8 for the C field. Require separate evidence for the reverse exclusion. [§8.2.30.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=833) permits the O field at 7. Do not test a missing value as zero. Report applicable conditional errors to the procedure layer.

**QoS flow parameter.** The [identifier table](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063) selects the CHOICE. An unsupported identifier discards that parameter. [07H](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) takes one octet with identity in the high nibble and zero spare bits on send. Replace the [BOTH biconditional](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1836-L1862) with ENCODE NECESSARY_ONLY and a distinct sender constraint forbidding 07H in mobile-originated 5GSM. The [option contract](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto#L422-L446) gives metadata alone no enforcement power. Keep receive disposition independent. Enforcing the old relation per parameter would reject all 6 downlink IDs 01H through 06H, including 5QI. This defect has no dependency cycle.

#### Schema change scope

Locate rules by their starting lines. The review covers 8 conditional IDs. Preserve field numbers. Update associated layout references separately. Prove equivalence independently for scheduling-only changes.

| Condition lines | Proposal | Negative test |
|---|---|---|
| 1170, 14147, 1836 | Revise 3 relations for container implies type, independent indicator presence and send direction. | Type alone, zero flags, downlink 5QI. |
| 6013, 24208, 24331 | Add effective-key guards and absence exits to 3 rules. Review the reverse session ID constraint separately. | A discarded type enters the complement. |
| 18959, 24152 | Keep 2 sufficient relations. Identify sender duties and receiver disposition. | Missing O triggers a conditional error. |

#### Limits of the finite checks

The 1,622 vector rows cover 256 IPHC length codes, 1,280 ECS combinations (16 × 16 × 5), 72 carrier states and 14 identifier/direction pairs. For ECS assume a valid known prefix and a proven extent before any flag read. For payloads enumerate 16 codes per carrier, missing at all sites, ignored and pending only at optional sites. These are isolated shape decisions. They neither approve every combination for transmission nor exercise a production decoder. Still test every truncated prefix, ignored and repeated tags, competing errors, refusal at each debit, rollback and identical prefixes with different completions.
