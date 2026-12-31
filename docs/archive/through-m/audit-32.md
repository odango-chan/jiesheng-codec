[Study index](README.md) · [Original lines 1343–1406](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1343-L1406) · Historical evidence only


<a id="availability-nas"></a>
### 4.1.32 When conditions become available · PROPOSED

**Question.** Which facts are available before the target is read? Use [Registry v8](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto) at [ce0af51](https://github.com/odango-chan/jiesheng-codec/commit/ce0af510a2cd0e515742feb6c03f92ed1e95f477). The [option contract](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto#L422-L446) distinguishes a binding expression from a presence relation. The structural layer retains the relation. Only predicates with separate wire authority control consumption. These are scheduling candidates. They do not admit operations.

[Rules](condition-rules-v8.csv) · [Targets](condition-bindings-v8.csv) · [Operands](condition-operands-v8.csv) · [Block masks](condition-blocks-v8.csv) · [Callers and direction](condition-imports-v8.csv) · [Proof](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#availability-proof)

#### From rules to actual uses

Read 1,930 field options across seven structural files. Reverse-check target type, field, number and rule ID for 122 EXECUTABLE conditions. All 231 bindings match. Group by block leaf, other oneof member, tagged message item, other explicit step and remaining field. These groups have 56, 27, 30, 6 and 3 rules with 84, 93, 30, 11 and 13 bindings respectively. There are 228 BOTH and 3 Encode-only bindings. Relations comprise 204 biconditionals, 18 necessary and 9 sufficient conditions.

| Primary source | Rules | Bindings | Limitation |
|---|---:|---:|---|
| LOCAL | 67 | 166 | Prior local fields. Check encoding order and explicit step order. |
| PREFIX | 10 | 11 | Length read during Decode. Another rule spans owner and child. |
| PRESENCE | 1 | 2 | QoS trailer depends on actual precedence presence. |
| ANCESTOR | 6 | 10 | Use the current instance of the selected ancestor. |
| PREFIX + ANCESTOR | 1 | Included in the respective rows | Time window and recurrence have one target each, counted under PREFIX and ANCESTOR. |
| GUARDED | 2 | 2 | Read a child value only after flags is committed and present. |
| DIRECTION | 2 | 2 | Import entry direction. Selection and field conditions still apply. |
| CALLER | 1 | 3 | PayloadContainerType is a sibling in the carrier. |
| TAIL | 2 | 5 | Internal dependencies need separate boundary evidence. |
| TAG_CHECK / ENCODE_ONLY | 27 + 3 | 27 + 3 | IEI and framing control recognition. Send-only items stay out of the receive schedule. |

The first seven rows cover **89 rules and 193 bindings** with candidate prior or imported producers. This is not a count of authorized early reads. For 26 targets in six types the discriminator input shares the declared octet. Verify independent readable masks and a single advancing owner first. Path counts follow declaration edges up to roots. They do not count reachable visits.

**Qualification of the previous model.** Of the 81 finite relations, 22 concern tagged items. The full bitmap is an audit oracle. It cannot introduce structural rejection or determine which IE to read. The 381.1 KiB total remains a scenario assuming all replacements. Keep the expression-preserving 393.4 KiB as a design comparison point.

#### Paths and operations

The 270 operands include 247 value reads, 21 presence tests and 2 direction reads. Paths comprise 222 local, 30 direct child, 12 parent, 1 grandparent, 3 carrier sibling and 2 entry direction reads. Bind ordered paths and field numbers without searching names at invocation. Of the child reads 21 use fixed children and 9 use optional children. Of these, 5 have explicit prior presence tests, 2 are internal ECS dependencies and 2 are discussed below.

- The same identity type guards supi_format and the SUCI branch. The SOR list length imports ap from its grandparent through update_data. Pass facts on the current branch only. A matching type in another live frame is insufficient.
- Each of the three PayloadContainer targets has four callers. In UL and DL NAS Transport #5 precedes #7. Both #34 and #35 in Registration Request and #9 and #10 in Control Plane Service Request are optional. Declaration order cannot prove that an effective type was published. Only an actually retained and resolved key may select a body. Missing, ignored or pending types must not select raw payload by default. Control Plane Service Request also has pdu_session_id and additional_information without explicit type presence guards. Mark them NO_EXPLICIT_GUARD. Absence cannot substitute for zero.
- Two direction reads lead to five message paths. Compare [Table 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) with the [QFD rule](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1836-L1862). The identifier selects 07H. UE transmission is restricted. Applying the biconditional unconditionally to each parameter would require 07H even for downlink 01H. Retain the source relation and review reception separately. Apply P09 to the other two PduAddress paths.
- 12 bindings read derived lengths. Encode first obtains an independently measurable shape and then checks the predicate. In 11 other bindings the target itself is derived. Establish its scope before derivation. Shared expressions have independent schedules. Resolving all declared keys does not establish dynamic availability.

#### Entry into 64 blocks

Two choices among 82 leaves expand to two bindings each, giving 84 targets. Of these blocks 41 use prior local fields, 11 length prefixes, 5 ancestor imports, 2 guarded child reads, 3 carrier imports and 2 tail witnesses. The first four groups total 59. Both local decisions in Non3gppDelayBudgetEntry have inputs but its layout remains INCOMPLETE.

For the first 62 blocks reuse identical coordinates in first-reference order. Enumerate 67,842 raw assignments. Form the mask in binding order starting at the low bit. In masks, 5x1 means decimal mask 5 occurs once. For 57 blocks only all or none were selected. The other 5 blocks contain 53 partially selected assignments. Raw enumeration includes reserved codes without filtering for physical reachability.

| Block | Masks | Partial selections |
|---|---|---:|
| MBS addresses | 0, 5, 10 | 2 |
| MBS timers | 0, 1, 2 | 2 |
| ECS spatial validity | 0, 1, 2, 4 | 45 |
| IPv6 address or prefix | 1, 2 | 2 |
| IPv6 address or prefix within IPv4v6 | 0, 1, 2 | 2 |

Neither tail can derive its first read from its bindings alone. The following entry contracts are candidates.

- [IPHC figure and table](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082) and [container note](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085). At the four TLV sites check the remaining IE value after three fixed octets. Zero means no tail. With at least two octets, read one type octet and delegate the rest, up to 251 octets. For one remaining octet reconcile the specification's container-implies-type condition, the source biconditional and explicit empty-container representation separately. Never borrow from the next IE.
- [ECS figure](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1102) and [table](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105). Handle whole-item ignore for spare address types and handoff for unspecified type first. Only after a known address and spatial extent end may a proven tail supply the indicator octet. EAMI and ESPILI independently select subsequent fields. If both bits are zero with the indicator present, record the discrepancy between the source relation and reception policy. This standalone IE has no message caller yet.

#### Expression and order checks

The 41 SPLIT rules have 73 bindings and 88 operands, comprising 79 field values, 7 presence facts and 2 directions. All can be expressed by typed tests and ordered edges. This covers expression shape only. Across all bindings group by owner, operation scope, relative path, fact kind, comparison, constants and ordered tree. There are 199 groups. Of these 22 have multiple targets, covering 54 bindings. Grouping within each rule yields 215 groups. Apply the [reuse contract](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/rust-runtime.md#availability-runtime) before sharing computation.

1. Enumerate each binding by input width. Presence and direction use one bit each. Direction 0 means uplink and 1 downlink. Compare the source tree with typed postfix evaluation. Among 82,506 assignments 67,457 predicates were true with 0 differences. SPLIT contributes 69,144 assignments. No target-state product is included. This is distinct from the preceding relation experiment.
2. Replace each atom with Yes, No or Unknown. Compare short-circuit source traversal with control edges constructed backwards from the postfix tree. In edges the first operand starts evaluation. Each pair gives true/false successors. Numbers refer to operands starting at 1 and Y/N denote exits. Unknown stops in place. Of 987 combinations 381 returned Unknown and 294 skipped at least one read. Deny each next read in turn and also check the complete prefix. Across 2,130 comparisons there were 0 differences in result, read order or stopping point.
3. These are finite model experiments. No production Codec ran. Full budgets, diagnostics, commit and rollback, physical inputs and missing-source policies remain subject to [AV-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#availability-proof).
