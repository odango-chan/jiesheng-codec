[Study index](README.md) · [Original lines 818–879](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L818-L879) · Historical evidence only


<a id="layout-count-audit"></a>
### 4.1.17 Recovering ELEMENT_LAYOUT and COUNT · PROPOSED

**Question.** Hide the R2 schedule and the R6 payload being tested. What can the existing field declarations and independently retained contracts reconstruct? This refines [the 833-rule audit](audit-16.md#registry-asn1) on the same snapshot. Join [205 layouts](element-layout-v8.csv) and [28 counts](count-v8.csv) by rule ID to the original inventory. Keep the old decisions. The new columns measure different properties.

#### Method and accounting

1. Project each message in declaration order. Collapse oneof members to their named position. Require one encoding order per position and strictly increasing orders across positions. Gaps are allowed. Compare the ordered names against leaves after recursively expanding all blocks. All 205 pass the order check. 202 match the leaf names. QosRule and RemoteUeProtocolAndAddressInformation enumerate alternatives individually. PacketFilterComponent splits the discriminator from the body.
2. Count every step once at its definition. The 636 leaves comprise 447 FIELD, 79 LENGTH_FIELD, 80 REPEATED_ELEMENT, 29 ONE_OF_VARIANT and 1 DISCRIMINATOR_OCTET. Add 64 CONDITIONAL_BLOCK and 205 final END steps for 905 nodes. All 128 explicit child references agree with the field type. Of these, 80 repeat and 48 descend through a field.
3. Reconstruct plain fields, unique typed children, field-bound R7 lengths and independently inferred counts under the [projection rules](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/encoding-rules.md#layout-recovery). Compare each normalized tuple in order. Require exactly one terminal END. Retain source step IDs separately. Never infer execution from prose or an ID spelling.

#### Layout decisions in priority order

| Decision | Rows | What still needs evidence |
| --- | ---: | --- |
| DELEGATED / INCOMPLETE | 1 + 1 | Keep UnknownAdditionalParameter opaque. Non3gppDelayBudgetEntry lacks an independent entry end. |
| REVIEW | 34 | Inspect step-only information, ownership or an ambiguous lowering before automatic replacement. |
| CONTROL | 38 | Keep guard scope or selection explicit. 18 contain only choice among these two effects, 17 only blocks and 3 both. |
| BIND | 62 | Retain 47 region stops, 7 layouts with extra count inputs, 7 tail length links and 1 width table. |
| COMPOSE | 33 | Recover the local actions from existing length, child and count bindings. Retain their contracts. |
| PLAIN | 36 | Recover the local FIELD sequence and END. Check physical extents and delegates separately. |

**Reproduce REVIEW.** After the readiness gate, assign the first applicable group below. Flags in the CSV are cumulative. These groups identify missing evidence. They do not imply 34 language extensions.

| Flags | Rows | Required decision |
| --- | ---: | --- |
| MARKER / NONFINAL | 2 | Certify lookahead ownership or the end of a non-final list. |
| EXPANSION / SHARE | 5 | Establish discriminator and branch actions or shared bit ownership. |
| NO_GUARD / RAW_LINK | 4 | Identify a presence witness or a raw length dependency. |
| WIDTH / ACTION / OCTETS | 5 | Supply a length width or preserve a distinct action or step extent. |
| NOTE_REVIEW | 1 | Resolve the step annotation as an explicit obligation. |
| CHILD_SCOPE | 17 | A typed child has a layout definition but the FIELD step lacks an explicit child call. Resolve at the use site. |

Check CONTROL next for remaining choices, blocks or optional targets. BIND covers remaining non-inferred stops, count inputs, placement, width tables or tail links. For the rest, any generated child, count or length action selects COMPOSE. Plain fields select PLAIN.

**Local replay.** The 69 candidates match all 168 leaf tuples. The 33 compositions use 12 length actions, 13 counted loops and 32 child references including loop bodies. These counts overlap. Start with candidates without explicit children. Repeatedly admit candidates whose explicit children are all admitted. The least fixed point contains 60 definitions. The other 9 retain a dependency outside this set. For example, [multiple payloads](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L6212-L6238) reaches [an entry](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L6259-L6301) whose optional IE still has an explicit tail link. Closure covers R2 edges only. [SOR](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L8491-L8561) still depends on an incomplete shape delegate.

**Fixed spans.** For 30 of 36 plain layouts, use zero-based bit start `8*(octet-1)+8-msb` and the declared width. Across 66 fields and 9 fixed regions the spans cover 1,256 bits in aggregate. From each local origin to its highest occupied bit there are no holes or overlaps. Of the 30, 8 retain delegate checks and 22 have no field delegate. The other 6 plain layouts lack a complete fixed map. No enclosing size, value validity or reachability follows.

**Reconciliation.** Of the earlier 28 ORDER rows, 26 are PLAIN. ConsecutiveTacList needs a decision on child expansion. FeatureAuthorizationIndication carries the spare-tail obligation in a step note. The other 43 local candidates previously counted as SPLIT include delegated fields or retained bindings. Do not add 69 to 28.

#### Residuals and counterexamples

- **Termination.** Of 80 loops, 26 use ELEMENT_COUNT, 53 use CONTAINER_END and 1 uses NEXT_MARKER. A final field alone cannot certify exhaustion. In [Extended CAG](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L9088-L9166) the first list has a possible successor. A conditional length needs a separate end witness on the absent path. For [ePCO](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L209-L250), retain the two-octet lookahead and eight markers. A match leaves the marker for the next list.
- **Length.** All 79 length steps have matching R7 identifiers. Two ordinary FIELD steps also have R7 links, in Non3gppDevice and RemoteUeContext. The link alone cannot select an action. Among 24 explicit length-to-value links, 11 name the measured field, 10 measure a following tail and 3 read ordinary wire lengths in [CipheringDataSet](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L3954-L4009). For the latter, a received limit does not authorize synthesis on send.
- **Guards.** The 64 blocks cover 82 leaves. 80 match their field condition ID directly. Two choices match through all members. [IPv6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L24859-L24910) uses the same rule ID for two successive blocks with different targets. Do not merge blocks by ID. NsagEntry, OnDemandNssaiInformation and LpWuspsAssistanceInformation each have an optional field without a block or condition ID. Preserve explicit presence evidence.

#### COUNT decisions and independent range sweep

| Decision | Rows | Minimum declaration |
| --- | ---: | --- |
| CASE | 3 | [QoS Rules, QoS Flow and Mapped EPS](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1917-L2016) need an operation table. Keep 4 constant-zero overrides and 1 switch to identifiers. |
| LINK | 5 | Bind the count source explicitly for both [N3QAI lists](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L11819-L11858), RTP payload types, Remote UE contexts and MBS security key sets. N3QAI parameter count also lacks field bit width. |
| RANGE | 1 | [URSP](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L2137-L2156) needs SIZE (1..255) on the counted projection. Decide the receive treatment of zero separately. |
| INFER | 19 | A unique local reverse link, prior derived scalar and matching domain recover the default equation. Preserve the link. |

Of 19, 13 feed simple unguarded loops and 5 have paired guards. One guarded count belongs to [the incomplete entry](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L817-L876). The remaining [RTP MMII count](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L2017-L2036) is field-bound without a parent R2. The other count absent from the 26 loops belongs to QosRule. Its selected [filter wrapper](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L644-L664) or [identifier wrapper](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L24786-L24806) uses region exhaustion. Require a proven list end before any suffix.

Enumerate every unsigned bit pattern independently for the 27 fields with width. Intersect the representable interval with explicit scalar bounds. Compare membership against the R6 global interval. Across 71,280 pairs of rule and value, only URSP zero differs. The missing width stays untested. This sweep excludes operation overrides, presence, budgets and protocol validity.

**Reading the ledgers.** In R2, `observed` is a compact action trace. `local_projection` records field, action, R7, normalized length width, length source, child type and count source in that order. `span_gap_overlap` reports bit extent, gaps and overlaps. The binding list summarizes direct references. See the source for full branches. In R6, `reverse` names the scalar on the list. Blank test fields mean untested. Flags may overlap. See [LC-P1–P5](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#layout-count-proof).
