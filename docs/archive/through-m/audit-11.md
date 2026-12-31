[Study index](README.md) · [Original lines 513–579](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L513-L579) · Historical evidence only


<a id="selector-cases"></a>

### 4.1.11 NAS-R02/R03 · Shared and directional selection · PROPOSED

Use [Profile #27](https://github.com/odango-chan/jiesheng-codec/pull/27), [key semantics](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#choice-key) and [SP-01–06](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#selector-proof). The following fragments start at bit 0. Ends are exclusive. Check list, branch, facts, cursor and error independently of re-encoding. A boundary probe carries no claim about the complete procedure or embedded value.

**Source → IR → bound row.** The [registry](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L808) declares sharing at lines 808 and 3809. The [5GSM source](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L2581-L2602) reads eight bits, while field #8 expects logical 0A. Resolve both presence and width rules through the formatted key. Check the same ownership model on [5GMM](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_ies.proto#L3676-L3717).

```text
AA     = take8(b) → classify(b) → Nibble(A) → (AA-Pending, NoLength, #8, view(b,01))
CIoT   = take8(b) → (b & E0) >> 5 → 1 → (SMS, Bound(parent), view(b,1F), rest)
ePCO   = (phase, StaticLoad(direction), Fact(item.id)) → (CaseId, L, branch, action)
Req#13 = (Additional, UL, 0023) → (UL23, L8,  SupportRules #3, ignoreExtraContents)
Acc#19 = (Additional, DL, 0023) → (DL23, L16, RulesValue,      exactChild)
```

The last two rows instantiate [Modification Request](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto#L259-L275) and [Establishment Accept](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto#L1193-L1209). The DL row is a required design target. The [v8 value union](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L724-L807) offers UL #3/#4 for 0023/0024 and no corresponding typed DL pair. Neither the unknown member nor the fixed 8-bit annotation repairs that conflict. Reject full-scope Load until a versioned correction.

| ID | Input or mutation | Expected observation |
| --- | --- | --- |
| SC-01 | `A1 50 01 01` | Pending, no L. Next IEI at 8, L at 16, service status at [24,32). |
| SC-02 | `AF`, `A0`, `0A` | AF sends canonically as A1. A0 has a reserved value. 0A misses the nibble key. Neither latter input yields a valid pending fact. |
| SC-03 | `F2` | Select 5G-GUTI #12 by 2, preserve upper bits for the child. This prefix alone cannot succeed as a complete identity. |
| SC-04 | `20 01`, `20` | CIoT SMS body [8,16) versus missing body. Keep the separate 3/2/3 range dispute open for the other layout. |
| SC-05 | `40, Ignore, 70` / `70` | Effective FollowedBy passes both. Wire adjacency fails the first. Bidirectional AdjacentPairs fails the second. |
| SC-06 | `7B 00 04 80 00 23 00` | UL23, L8=0, end 56. Under DL the second L octet is missing at 56. No retry. |
| SC-07 | `7B 00 09 80 00 23 00 04 01 00 01 40` | DL23, L16=4, RulesValue [64,96). No second IE header. |
| SC-08 | `7B 00 05 80 00 23 01 FF` | UL ignores contents [56,64). Never deliver FF as a DL value. |
| SC-09 | Replace 23 by 24 in SC-06/07 | UL support #4 versus DL flow descriptions. Check framing before value validity. |
| SC-10 | `7B 00 04 80 00 0D 00` | UL DNS IPv4 request in Additional. Handoff at 32, ID consumed once, end 56. |
| SC-11 | `7B 00 01 80` / `7B 00 02 80 00` | End at 32 without probe versus short ID at 32. Never borrow the next IE. Apply only certified outer recovery. |
| SC-12 | Encode DL23 with UL support, or write bit 01 twice | Reject branch disagreement before output. Reject duplicate ownership at Load. |
| SC-13 | Interleave UL23 and DL23. Fail after a probe or mask merge. | Keep separate CaseIds. Restore the failed frame, preserve diagnostic position and spent work. |

**Static checks at 9b825fa.** These are finite comparisons. SC-01–13 remain unexecuted Codec cases.

- Against [TS 24.501 Table 9.11.2.10.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=876), partition all 256 heads into 16 A-, 5 short L, 1 long L and 234 other codes. Of the 16, eight carry SLAPI=1 and only A1 also clears spare. Each 3-bit projection (07 or E0) maps 32 heads to each code.
- For F0/0E/01, combine 8 offsets × 256 source octets × 256 surrounding patterns. All 524,288 insertions preserve external bits. Compare the intersection formula to enumeration for masks 00,01,07,0E,0F,1F,E0,F0,F8,FF and every normalized pattern pair (143,641 comparisons). Compare pending-state scanning with the projected forward predicate for 5,461 sequences of length 0–6 over ignore, 40, 70 and other. No mismatches.
- Match the 15 direct 7B sites in nas_5gsm.proto (7 UL, 8 DL). Compare the 16 registry rows plus default with [TS 24.008 V19.5.0 §10.5.6.3](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) over 131,072 direction/ID pairs. L16 applies to 0041,0051,0056 both ways and additionally 0023,0024,0030,0031,0032 DL. All widths agree. This says nothing about legality or typed branch coverage.
- Per direction the container table covers 0001–002B, 0030–0032, 0035–0041, 0047–004A, 0050–0052, 0056–0058 and FF00–FFFF (325 codes including reserved and operator codes). These do not intersect the four checked protocol IDs C021, C023, C223, 8021. The 65,207 remaining codes are unclassified by this comparison. Do not infer rejection or complete namespace coverage.

<a id="relation-cases"></a>

#### RV-06/07 · One relation across NAS selection sites · PROPOSED

**Evidence boundary.** Use the [declared relation](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#object-sets), [admission checks](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-table), [REL-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#relation-proof) and [Profile #27 §§3.3.1, 7.3](https://github.com/odango-chan/jiesheng-codec/pull/27). This comparison uses the vendored 73b5a7c snapshot at 9b825fa and the width note in TS 24.008 cited above. The TS 24.501 V19.6.2 message and identity bindings here are source observations. Independent clause confirmation for this audit remains open.

**Static extraction and arithmetic**

1. Read each `nas_message` block in [5GMM](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm.proto) and [5GSM](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto). Parse decimal and hexadecimal literals numerically. Keep the [envelope](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm.proto#L7277-L7309) separate. The ordinary code sets equal the nonzero message-type enum sets in [5GMM](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_common.proto#L42-L83) and [5GSM](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_common.proto#L49-L69). This checks sets, not the meaning of each name.
2. Compare a linear scan of applicable rows with an index at `256 × EPD + messageType` over all 65,536 pairs of octets after plain-header classification. There are 37 + 20 unique hits, 65,479 misses and no disagreement. A miss here describes only this snapshot. The current codes happen to be disjoint across families. This cannot justify omitting the family or its header layout.
3. In the five-row Language example form the product of 2 EPDs, 5 message codes and 5 bodies. All 50 pass separate column tests. Only 5 are rows. For the [identity enum](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_ies.proto#L1126-L1135), [members](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_ies.proto#L1347-L1443) and [typed conditions](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L3351-L3449), keys 0–7 map to fields 18, 14, 12, 13, 15, 13, 16, 17. All 256 first octets agree on the low-bit decision. Of 56 code/member pairs, 8 match. This excludes upper-bit and carrier legality checks.
4. Recheck [the width rule](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L38-L142) across 131,072 pairs. Exactly 11 use L16. For the four proposed 0023/0024 rows, cross 2 directions, 2 IDs, 2 widths and 4 distinct target members. Exactly 4 of 32 tuples satisfy the target design. The two DL members remain absent from v8.

**Required execution witnesses · NOT RUN**

| ID | Input or mutation | Required observation |
| --- | --- | --- |
| REL-01 | `7E 00 56` vs `7E 00 58` | Distinct entries at bit 24. The first prefix still needs a body. |
| REL-02 | `7E 01 56` vs `7E 00` | Protected path without dispatch on 56 versus short key. Neither permits a plain unknown fallback. |
| REL-03 | Offer Authentication Reject under key 7E/56 on Encode | Reject the cross-row combination before publication. |
| REL-04 | Registration Request #7, first identity octet F2 | Select #12. Check high bits within the same octet. Preserve one consuming edge. |
| REL-05 | Shared member #13 with key 3, 5 or no distinguishing evidence | Preserve each supplied code. Reject unresolved inversion. A selected #18 is distinct from no member. |
| REL-06 | Bind SC-06 and SC-07 to their carriers | UL support and DL rules use different widths and targets. Reject a full typed claim with either DL target missing. |
| REL-07 | Permute rows, then add a competing body for key 7E/56 | Permutation is invisible. The duplicate blocks admission even if one body would fail to parse. |
| REL-08 | Optional payload absent, then present without a required reference. Inject failure after entry transfer. | Relation alone passes the absent case. Reject the missing reference when present. On failure discard staged facts and retain charges. |
