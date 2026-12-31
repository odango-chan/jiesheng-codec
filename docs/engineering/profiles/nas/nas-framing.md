# NAS field framing and conversion

[Grammar, lowering and proof design](../../architecture/grammar-coverage.md)

PROPOSED · Sources include the [v1.11 inventory](inventory/README.md), [Google Docs tables](inventory/docs.md) and [669 recomputed rows](inventory/framing.md).

## 1. Counting formats

[TS 24.007 V19.3.0 §11.2.1.1 Table 11.1 and §11.2.1.1.4](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.03.00_60/ts_124007v190300p.pdf) defines seven format names and five categories. V and TV each have two categories, yielding nine allowed pairs. Six names and eight pairs occur here. Splitting one wrapper tail by boundary source leaves its V label unchanged.

Read format, category, iei, iei_width_bits, length_indicator, value_bits, bit coordinates, value_min/max_octets, wire_role and presence together in the [options contract](../../../../tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto#L40). T identifies, L measures value bytes, V carries the value. Let t be the numeric IEI, x a nibble, k a fixed octet count and n the actual value length in octets. Brackets concatenate. u8 and u16be denote unsigned lengths. Row keys are local indexes.

Frame | Rows | Encode | Decode and consumption | Frame example (hex)
---|---:|---|---|---
T-2 | 0 | `[t]` | record presence only, 1 octet | `21 (fixture)`
V-1 | 102 | `slot(4, x)` | select half by bit_msb, a pair consumes 1 | `A5 → A / 5`
V-3 | 175 | `[V(k)]` | read and consume k | `2E`
V-tail | 1 | `[V(n)]` | take n remaining bytes to parent end | `[8..end]`
TV-1 | 35 | `16t + x` | match high t, extract low x, consume 1 | `C5 → C / 5`
TV-3 | 21 | `[t,V(k)]` | match full tag, read k, consume 1+k | `12 01`
LV-4 | 8 | `[u8(n),V(n)]` | read one length octet, consume 1+n | `02 00 00`
TLV-4 | 201 | `[t,u8(n),V(n)]` | match t then LV, consume 2+n | `10 01 00`
LV-E-6 | 18 | `[u16be(n),V(n)]` | read a,b, n=256a+b, consume 2+n | `00 04 01 00 01 40`
TLV-E-6 | 108 | `[t,u16be(n),V(n)]` | match t then LV-E, consume 3+n | `7A 00 04 01 00 01 40`

Examples check framing only. T uses a synthetic description. The LV-E and TLV-E examples share a QoS rule. Inner 00 01 measures only 40. Outer 00 04 measures the whole rule. Changing the inner length cannot extend the outer region. Lists, opcodes and trailers belong to the value plan in [sheet 44](../../../archive/nas-workbook/44.md).

## 2. Conversion and composition

1. Load selects ordered fields or tagged dispatch using role and presence. Store presence separately. An optional miss consumes nothing. Parent dispatch handles unknown tags. Resolve aliases by explicit rules and emit the prescribed primary tag. Reject duplicate or overlapping active keys, conflicting categories or missing boundaries. Keep absent tags distinct from numeric zero.

2. V-1 uses a shared region and bit placement. Each of 51 pairs covers opposite halves of one octet. Registration Request R05 is low and R06 high. Declaration order cannot assign the high half. One octet of storage does not consume eight bits per field. TV-1 reads or writes once. TV-3 and V-3 require known k.

3. The four length forms compose Sequence, a tag match when statically specified, Length and BoundedRegion. Let p be the offset, e the parent end and h the total prefix width. Check 0 ≤ p ≤ e and h ≤ e−p before reading n. Require n ≤ e−p−h. Restrict the value plan to [p+h,p+h+n), with exact consumption or explicit remainder retention. Commit at p+h+n.

4. Encode independently measures the value, checks width, resolved occurrence and value domains and budget, writes the prefix and checks bytes written. Decode checks budget and receive rules before allocation. Failures expose no partial result. Separate empty from absent. Reject 256 for u8 and 65536 for u16be. TLV-E can span 65538 octets. 10 01 is truncated, 10 00 falls below R09’s minimum, and 00 04 with only three bytes left cannot borrow a sibling.

5. The [wrapper](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto#L7293) already binds opaque_payload to field 6 with TO_ENVELOPE_END in nas_envelope. The header spans seven octets. For exclusive envelope end e relative to zero, check e ≥ 7 before testing 2 ≤ e−7 ≤ 65535. Retain [7,e) as C9. Emit unchanged without a length prefix. No new Schema field is required.

<a id="conflicts"></a>

## 3. Four prefix capacity decisions

**#39 · Restricted RC1 profile.** Reuse [#28 framing](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#extent-audit) and [S's width comparison in M–U1](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#s-length-audit). Check only the current generated declarations at four uses. TS 24.501 V19.6.2 [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1) separates column five's format from column six's indicative total. [TS 24.007 V19.5.0](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.1.1.2) defines length indicator (LI) width and byte order. [§11.2.1.1.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.1.1.4) gives type 4 and 6 capacities. All sizes below are octets. V excludes tag and length. All four uses are mandatory without an IEI.

| Site and source | Table format and indicative total | Pinned v8 V | Generated RC1 V | Local total with LI |
|---|---|---|---|---|
| [Relay Key Request #6](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto#L8287) · [Table 8.2.34.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) · [IE](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) | LV 22–65537 | 21–65536 | 21–255 | 22–256 |
| [Establishment Accept #7](../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto#L1022) · [Table 8.3.2.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) · [QoS](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | LV-E 6–65538 | 4–65536 | 4–65535 | 6–65537 |
| [Service-level Authentication Command #5](../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto#L3559) · [Table 8.3.17.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.17.1) · [AA](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) | LV-E 5–65538 | 3–65536 | 1–65535 | 3–65537 |
| [Service-level Authentication Complete #5](../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto#L3652) · [Table 8.3.18.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.18.1) · [AA](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) | LV-E 5–65538 | 3–65536 | 1–65535 | 3–65537 |

### Relay uses one selected width

The [source declaration](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto#L12156) records C-9.11.3.89-RELAY-KEY-REQUEST-FORMAT. The message specifies LV. The IE clause specifies type 6 and figure 9.11.3.89.1 places the LI in octets 2 and 3. Keep the original caption 8.2.34.1 and descriptor reference 8.2.34.1.1 distinct. Retain RC1's table-first LV selection. S's LV-E interpretation would change the wire contract. The specification conflict remains.

- From the LI start, `01 00` followed by 256 octets gives LV length 1 below minimum and an LV-E end at 258. With enough input, `15 00` yields ends at 22 and 5378. With only 22 octets the latter truncates. Never sniff, retry another width or select by available bytes.
- Service code, nonce and UIT octet occupy 3 + 16 + 1 octets. Subtracting two LI octets from the indicative minimum 22 leaves only 20, with no UE ID. The RC1 framing minimum 21 does not establish a legal one-octet identity.
- UIT 0 keeps the two-octet [inner identity](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) LI. Require exact remaining extent and SUCI identity type. LV fits at most 233 identity content octets, versus 65513 in S. UIT 1 intersects the [CP-PRUK ID](https://www.etsi.org/deliver/etsi_ts/133500_133599/133503/19.02.00_60/ts_133503v190200p.pdf#page=49) [NAI limit](https://itecspec.com/3gpp/rel-19/23.003/s/28.7.11) of 254 with the available region, giving 235 and 254 respectively. Identity syntax and reachability remain unchecked.

### Three LV-E limits

The [QoS type](../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto#L988) total of 7–65538 includes an IEI. Removing it gives 6–65537. Stop at the current LI limit and read the successor Session-AMBR using its own LV. Synthetic maximum-size data does not establish internal rule validity.

The [AA type](../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto#L2539) has V of 1–65535. Both mandatory uses inherit minimum 1. Keep 3 only as a negative control. [T's](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#t-joint) short-value results are reused here. The [downlink command](https://itecspec.com/3gpp/rel-19/24.501/s/6.3.1a.2) conveys the supplied payload and applicable type. The [uplink completion](https://itecspec.com/3gpp/rel-19/24.501/s/6.3.1a.3) conveys the upper-layer payload and echoes the received type when present. One [payload](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.13) uses tag 70 and two LI octets, plus at least one content octet. Alone it requires V of at least 4 and fits at most 65532 content octets. A preceding three-octet [payload type](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.15) reduces that bound to 65529. Additional parameters share this region. 

<a id="aa-direction"></a>

**Receive.** The four-octet minimum for type 6 in §9.11.2.10 includes an IEI and two length octets. LV-E omits the IEI. Thus `00 01 A1` can carry a [pending indication](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.17). Zero length and a missing final octet both fail. Neither the indicative total of five nor a missing procedural payload alone establishes a receive length error. Structural readability does not establish procedural acceptance.

**Pairing.** The generated R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING explicitly binds `FollowedBy(X,0x40,0x70)` to wire order on receive and the send sequence on transmit. Keep adjacent and remove the reverse requirement of one_to_one. A payload may stand alone. A trailing type or an intervening parameter fails adjacency. Check original order before ignoring a parameter. Never rejoin across it. Ignore unknown parameters under §9.11.2.10. Consult [§7.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.1), [§7.6.3](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.3) and [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1) for unknown, repeated and malformed optional elements respectively. A pairing check alone cannot determine whole-message disposition.

**Transmit.** Compare Command with the DN payload supplied via NEF and any associated type. When upper layers supply a payload, compare Complete with that payload and any type received in Command. A1 alone, a substituted payload, a missing required type or a wrong echo fails the triggered obligation. An inactive obligation grants no send permission. The [probe](../../../../experiments/poc/phase3/a4_scope.py) covers eight procedure controls per site. Evidence stays at the procedure layer without Codec Context. Eleven direct and fifteen nested ePCO origins share pairing. Only two mandatory sites change framing.

### Evidence and failure conditions

The [generator](../../../../experiments/poc/nas-rc1/build.py) checks conflict ID, source maximum and width for just these four uses. Store the source maximum, both original AA minima and ID in prefix_source in sources.json. Preserve spec_conflicts and DO_NOT_ENFORCE_PENDING_REVIEW on all three IE types. Relay explicitly declares 255 at this use. Three LV-E sites inherit 65535. The shared Relay IE now uses 65535 instead of 65536. Its [message use](#length-decisions) remains at 255. Inverse expansion with provenance restores the original fields. Each entry checks all four bindings. Never silently extend this decision to future discrepancies.

The [probe](../../../../experiments/poc/phase3/a4_delta.py) joins [source rows](schema-fields-v8.csv) to generated descriptors and checks endpoints, carries, short prefixes, short parents, successors and nested cuts. [Closure controls](../../../../experiments/poc/nas-rc1/check.py) restore 65536, swap formats or give the wrong LI at each site. Two more restore AA minima of 3. All 14 mutations fail. The pinned input retains four records. Generated message sites have no maximum above prefix capacity. These are framing projections only.

## 4. Reusable obligations

Use [sheet 30](../../../archive/nas-workbook/30.md) numbering. [Sheet 15](../../../archive/nas-workbook/15.md) differs. T0/T1 cover mapping and static validity. T2 covers bit operations and endianness. T3 preserves cursor and parent invariants under composition. T4 covers presence. T5/T6 check reception and transmission independently using bytes and structured values. T7 derives round trips only on compatible domains. T8 concerns Go refinement and termination, with no transfer to Rust. Recheck protocol, options and composition assumptions per new field.

## 5. Step 8 table cross-check

Use TS 24.501 V19.6.2 (`24501-j62.docx`), the 58 message-content tables under §§8.2 and 8.3, and the pinned DescriptorSet. Join by message clause and title, then by one-based data-row position against `encoding_order`. Exclude notes and auxiliary tables. Store both the printed caption and the source locator in the [field matrix](schema-fields-v8.csv). Nine printed captions differ from the recorded identifiers, affecting 50 rows. For example, the Notification Response caption reads `8.2.2341.1` under §8.2.24. Keep the discrepancy visible.

- All 669 rows agree on M/C/O, format and primary IEI including absence and nibble width. All 427 message-valued fields match the IE type clause. For 62 fields without a local clause, keep the table locator and extracted type reference separate.
- In the pinned snapshot 621 rows match the printed numeric size or interval after accounting for tag, prefix and shared octets. For 47 open ranges, sections 6 and 7 distinguish original minima, receive exceptions and send limits. For the remaining V-tail, table 8.2.28.1.1 gives a minimum of 3 and a note allows 2 for Test Mode Control. Keep the exception separate from the ordinary minimum. An opaque two-octet payload does not prove its internal type. Section 3 keeps all four original conflicts and the generated decisions separate.
- RC1 separately records the 3C table and owner conflict. Use totals 3, 6 and 9 per the [owner decision](delegated-structure-inventory.md#owner-review). This is not a prefix overflow.
- Expand each half-octet key over all low nibbles, separately per message. The 365 primary keys and eight aliases produce 898 message/first-octet pairs without collisions. This checks key identity only.

An isolated frame model checked the distinct minimum and maximum representable endpoint per occurrence and key, including aliases. Excluding shared V halves, 822 exact slices matched. All 821 one-byte-short cases with a fixed or declared extent or a minimum violation failed. The V-tail maximum shortened by one remains inside its allowed outer range. For 51 V-half pairs, all 13,056 byte patterns recombined exactly. These tests use synthetic values. They establish neither IE content validity nor production behavior.

<a id="open-v19"></a>

## 6. Open lengths and clause requirements

A printed n supplies no transmit maximum. The [reverse check](../../../../experiments/poc/phase3/a4_prose.py) reuses [#28 length decisions](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#extent-nas) and M–U1 branch results. Join the 47 rows from §5 to the generated declarations by 21 type clauses. Nineteen use a one-octet LI and 28 use two. V excludes the tag and LI.

| Clause evidence | Difference or applicability |
|---|---|
| Three [ABBA](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.10) and two [N3QAI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) uses | Numeric maxima V=255 and 65535 match their carriers. |
| One [Non-3GPP Delay Budget](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) | Maximum V=65535. A clause minimum total of 8 gives V≥5. The figure admits a three-octet delay and flags prefix and the table says 6–n. Retain C-NON-3GPP-DELAY-BUDGET-MIN-LENGTH. Use V≥5 for conservative transmission. Structural cuts at 3 and 4 neither authorize sending nor imply a receive drop. Keep the [prior treatment](incomplete-rule-impact-audit.md#restricted-preservation) of zero counts and PFPI cuts. |
| One [Ciphering Key Data](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | Total 34–2675 gives V=31–2672, tighter than 65535. Retain C-9.11.3.18C-CIPHERING-KEY-DATA-MAX-LENGTH. Check transmit size and at most 16 sets. Given more than 16 complete sets, retain the first 16 and stop at this IE end. Never multiply a fixed width by 16 or infer a seventeenth set from stray bytes. See [§7](#length-decisions) for excess and single-mask reception. |
| Other 40 uses | No independent numeric maximum established by this clause check. Keep content, parent and delegate constraints. Three 5GS mobile identity uses narrow the shared minimum of one. Retain U1 and site conditions. No blanket relaxation. |

Both independent references now bind to the [generated declarations](#length-decisions). Keep the original conflict IDs for provenance.

**Nesting and delegation.** [TNAN](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.94) limits SSID to 32 octets. With both fields present, TNGF ID length 220 fits beside 32 while 221 overflows. The [disaster PLMN list](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.83) has three-octet stride without rounding. [AUN3](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.107) admits 32–253 content octets by framing alone. [Network Name](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.3.5a) remains subject to L3 limits. [Supported Codec List](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.4.32) has maximum m+3. The network ignores bitmap octets beyond two and processes subsequent items. Both references were checked in TS 24.008 V19.5.0. Value domains remain delegated.

**Combined recovery.** Registration Accept positions 39 and 40 use hex 74 and 75. Ignore a repeated 74 after the first. Omit a bounded but too-short optional item. Skip unknown 46 by its TLV extent even if the payload contains 74. Three truncated parents publish no earlier result. See [TS 24.007 §11.2.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.4), [§7.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.1), [§7.6.3](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.3) and [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1). This checks framing only. For uplink reconnect only P09's 02/0A counterexample to the actual SEND row and successor 72. [SI6LLA](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) must be clear. An illegal flag cannot move the successor. The historical enumeration is unchanged.

<a id="length-decisions"></a>

## 7. Three RC1 length decisions

**Scope.** Fix TS 24.501 V19.6.2 and TS 24.007 V19.5.0. [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1) distinguishes the format column from the informative length column. [§11.2.1](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.1) assigns one LI octet to LV and two to LV-E. V excludes IEI and LI. These NAS Profile choices do not resolve contradictions in the standard itself.

| Use | Generated at 4d64efdf | Current send | Current receive |
|---|---|---|---|
| [Relay Key Request](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) | Shared maximum 65536, M LV 21–255 | Correct shared maximum to 65535. Sole use still 21–255. | Read one LI octet. Check nested identity separately under [§3](#conflicts). No local omission on mandatory errors. |
| [Registration Accept 0x74](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.1) | O TLV-E 31–65535 | V=31–2672, 1–16 complete sets | Structural range 30–65535. Interpret at most 2672 octets and retain the first 16 sets. |
| [PDU Session Modification Request 0x73](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7.1) | O TLV-E 3–65535 | V=5–65535 measured over the whole list | Structural range 3–65535. Consume entries in order. A declared extent cannot bypass unresolved PFPI. |

**Relay.** The message format directly constrains this use. Type 6 and the drawing in [§9.11.3.89](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) still support the alternative interpretation. Retain the isolated S counterexample. Shared capacity is for two octets only. It never creates another root, format detection or fallback. This binding requires a peer using the same convention.

**Ciphering Key Data.** [§9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) gives 34–2675 total. Reuse #28's 29+c+e+n+t per set. Here c measures c0, e and n measure the masks, and t measures TAI contents. One set with c=t=0 and one mask octet with an applicable bit gives 30. RC1 tolerates this complete shape on receipt. It falls short of 31 on send alone. Two such sets meet the aggregate minimum. Never pad or raise the c0 minimum.

Take c=16, e=n=5 and t=112 per set with [16 single-TAI partial lists](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) of seven octets each. This gives a structural witness of 16×167=2672. The same LI=2673 yields two outcomes. Keep 16 complete sets and ignore one extra octet. If set 16 itself requires octet 2673, the supported prefix ends within a set. RC1 locally omits the optional IE. Never publish 15 sets or fabricate a complete set. Record only the ignored span without claiming a seventeenth set. External time, identities and complete value domains remain unchecked.

**Delay Budget.** The minimum total of 8 in [§9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) gives a send minimum of 5. Delay and flags take 3. Two entries without extra fields total 6 and pass the size check. Tolerate a single V=3 or V=4 with a zero count on receipt when the figure delimits it exactly. Omit a three-octet entry with a stray octet. Zero count gains no procedure permission. Check QFI count and available span before the unsupported PFPI cut. The PIN request for specific QoS is separate under [§8.3.7.16](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7.16) and [§6.4.2.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.2).

**Recovery and checks.** First establish containment for the original LI. [§11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) requires ignoring excess and separately addresses valid shorter legacy encodings. The short shapes above are explicit RC1 receive choices without an assumption of legacy evidence. Under [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1), omit locally only on established optional syntax errors with a trustworthy boundary. Successor 0x75 or 0x36 starts at the original LI end. Parent truncation, budget exhaustion and unsupported paths do not count as recovery.

The [generator](../../../../experiments/poc/nas-rc1/build.py) binds send limits, receive prefix, list member and directional counts on the private NAS Component. The shared type supplies the receive minimum. Retain v8 conflicts for provenance. Restore original values only for comparison using TYPE_CHANGES, prefix_source and figure_source. Check all 58 closures. In addition to 14 mutations in §3, reject 14 directional edits and two shared-type rollbacks. The [probe](../../../../experiments/poc/phase3/a4_lengths.py) reads compiled descriptors and covers c0=0/1/2/16, parent bounds, local lengths, counts and successors. A4 evidence covers structural projections. Actual admission and execution preservation belong to A5–A6.
