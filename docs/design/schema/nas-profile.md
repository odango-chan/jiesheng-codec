# NAS Profile Design

**Status:** Working profile design · proposed · not frozen.
**Purpose:** Instantiate the generic Schema Language and semantic contracts for the pinned NAS source snapshot. This document is protocol-specific. It does not define new generic constructors or imply that NAS binary Decode/Encode is implemented.

## 1. Ownership and reading path

The design is layered:

1. [Schema Language](language-design.md) defines author-visible source forms and reusable type vocabulary.
2. [Type System](type-system.md) and [Encoding Rules](encoding-rules.md) define protocol-neutral candidate contracts, with their mathematical meaning owned only by [Semantic Contracts](semantic-contracts.md).
3. This NAS Profile records how the NAS source snapshot and 3GPP clauses instantiate those contracts.
4. [Compilation and loading](compilation-design.md) owns generic source ingestion and Load; this Profile records NAS-specific metadata and mapping requirements only.
5. [Language–Rust–formal crosswalk](language-implementation-proof.md) connects source, Plan, Rust design and proof obligations.
6. [NAS validation ledger](../../validation/nas/nas-schema-mapping.md) and its machine-readable extracts own the per-field/per-rule audit evidence. The [formal framework](../../verification/formal/README.md) owns proof methodology and the existing traceability ledger.

The generic runtime must not contain NAS message-name branches. A NAS Profile is a versioned source/metadata instance resolved into generic constructs, not a second Codec engine and not caller-provided procedure context.

## 2. Pinned source baseline and evidence status

Use only the vendored snapshot under [examples/NAS](../../../examples/NAS/README.md), with provenance in [examples/README.md](../../../examples/README.md). Do not silently refresh it or mix it with NEWNAS.

| Item | Pinned baseline |
|---|---|
| Protocol | 3GPP TS 24.501 V19.6.2 |
| Schema | 2.4.0 |
| Registry | v8 · 833 rules |
| Messages | 58: 37 5GMM, one security-protected wrapper, 20 5GSM |
| IE definitions | 177 |
| Message-content occurrences | 669 |
| IE occurrences | 427 |
| Structural validation recorded in the source contract | PASS 10017 / FAIL 0 / SKIP 73 / PARTIAL 0 |

These are source-snapshot and structural-audit facts, not proof that every rule is semantically correct or executable. The snapshot records three INCOMPLETE rules and 258 SEMANTIC_ONLY external-context applicability conditions. Full NAS binary Decode/Encode is not implemented; rights status remains review-required. The profile design must preserve these caveats.

The 833-rule and 669-occurrence extracts are not to be copied into prose. The source of truth remains the [rule inventory](../../validation/nas/schema-rules-v8.csv), [field-occurrence inventory](../../validation/nas/schema-fields-v8.csv), and [origin/rule-path inventory](../../validation/nas/schema-paths-v8.csv).

<a id="nas-registry-audit"></a>

### 2.1 Registry v8 · Reuse boundary · PROPOSED

The [joint audit and per-rule evidence in #28](https://github.com/odango-chan/jiesheng-codec/pull/28) identify 82 value relations and 28 independent field-order candidates. This is a review queue. The original 833 definitions and all existing readiness labels remain authoritative for the pinned snapshot.

| NAS witness | Reusable part | Profile obligation |
| --- | --- | --- |
| [Registration Request T3512](../../../examples/NAS/schema/nas_rules.proto#L19716-L19757) | Necessary-only presence over three optional members | Accept the absent timer even with both prerequisites. Preserve IE recognition. |
| [Mobile Identity](../../../examples/NAS/schema/nas_rules.proto#L3350-L3451) | Value relation between code and member | Preserve the 3/5 distinction in §7.3 and the shared-octet owner. |
| [QoS packet filters](../../../examples/NAS/schema/nas_rules.proto#L1600-L1643) | Operation and optional alternatives | An absent list can be legitimate. Resolve count, suffix and operation legality under §8. |
| [N3QAI](../../../examples/NAS/schema/nas_5gsm_ies.proto#L6699-L6707) | Restrictions on the 15 named targets | Member #18 needs explicit unknown handling. A missing predicate cannot authorize a skip. |

Classify the 258 procedure predicates outside structural execution. Keep the 114 delegated cases and 3 incomplete cases distinct. A projection never expands the supported domain of this Profile.

<a id="nas-layout-count"></a>
### 2.2 R2 and R6 · NAS migration witnesses · PROPOSED

The [joint audit in #28](https://github.com/odango-chan/jiesheng-codec/pull/28) identifies 69 local layout candidates in 205 definitions and 19 default count equations in 28 definitions. Retain v8 authority until the applicable LC-P1–P5 obligations are met.

| Witness | Reconstruct | Preserve or challenge |
| --- | --- | --- |
| [Port range](../../../examples/NAS/schema/nas_rules.proto#L933-L956) | Two consecutive 16-bit fields. | Physical bit order and independent validity of the limits. |
| [NR CGI](../../../examples/NAS/schema/nas_rules.proto#L10913-L11008) | A 16-bit count, 1..300 items, 64 bits per item. | For an isolated exact region require 16 + 64n bits. Check spare bits and digit values separately. |
| [URSP](../../../examples/NAS/schema/nas_rules.proto#L2137-L2156) | One count points to one list. | Preserve the lower bound of 1. The receiver note about zero needs a directional disposition before migration. |
| [N3QAI](../../../examples/NAS/schema/nas_rules.proto#L11819-L11858) | Two ordered lists. | Bind each scalar to its own list. The parameter count lacks an explicit field width. Do not infer 8 bits from 0..255. |
| [QoS Rule](../../../examples/NAS/schema/nas_rules.proto#L1917-L1958) | The operation selects filters, identifiers or no list. | Keep the list endpoint distinct from the enclosing rule end when a suffix follows. |

A valid local QFI count does not delimit the optional packet filter wrapper in [Non-3GPP Delay Budget](../../../examples/NAS/schema/nas_rules.proto#L817-L876). Preserve its support exclusion.

<a id="nas-child-scope"></a>
### 2.3 Child calls in 17 layouts · PROPOSED

Use the field decisions in [#28](https://github.com/odango-chan/jiesheng-codec/pull/28). INLINE returns the actual cursor. REGION requires an exact boundary. GROUP retains a single external block. BLOCK preserves the unsupported shape path. The calls below are ordered within each parent. They may have mutually exclusive guards.

| Parent layout | Site, child and primary decision |
| --- | --- |
| [RtpMultiplexedMediaIdentificationInformationEntry](../../../examples/NAS/schema/nas_rules.proto#L957-L1027) | CS-01 MidIdentificationTag · REGION |
| [NonConsecutiveTacList](../../../examples/NAS/schema/nas_rules.proto#L3637-L3655) | CS-02 PlmnIdentity · GROUP |
| [ConsecutiveTacList](../../../examples/NAS/schema/nas_rules.proto#L3656-L3668) | CS-03 PlmnIdentity · GROUP<br>CS-04 TrackingAreaCode · INLINE |
| [LadnInformationEntry](../../../examples/NAS/schema/nas_rules.proto#L4188-L4224) | CS-05 FiveGsTrackingAreaIdentityList · REGION |
| [PagingRestriction](../../../examples/NAS/schema/nas_rules.proto#L4661-L4689) | CS-06 PagingRestrictionPduSessionMasks · REGION |
| [OperatorDefinedAccessCategoryDefinition](../../../examples/NAS/schema/nas_rules.proto#L5080-L5137) | CS-07 OperatorDefinedStandardizedAccessCategoryOctet · INLINE |
| [PayloadContainer](../../../examples/NAS/schema/nas_rules.proto#L5969-L6012) | CS-08 PayloadContainerEventNotification · INLINE<br>CS-09 PayloadContainerMultiplePayloads · INLINE |
| [SorUpdateData](../../../examples/NAS/schema/nas_rules.proto#L7046-L7099) | CS-10 SorPlmnAccessTechnologyList · REGION<br>CS-11 SorAdditionalParameters · INLINE |
| [SorAdditionalParameters](../../../examples/NAS/schema/nas_rules.proto#L7320-L7383) | CS-12 SorCmci · REGION<br>CS-13 SorSnpnSi · REGION<br>CS-14 SorSnpnSiLs · REGION |
| [SorSnpnSi](../../../examples/NAS/schema/nas_rules.proto#L7666-L7715) | CS-15 SorSnpnList · REGION<br>CS-16 SorGinList · REGION |
| [SorSnpnSiLs](../../../examples/NAS/schema/nas_rules.proto#L7910-L7959) | CS-17 SorSnpnInfoList · REGION<br>CS-18 SorGinInfoList · REGION |
| [SorSnpnInfo](../../../examples/NAS/schema/nas_rules.proto#L8108-L8178) | CS-19 SorTimeValidityInformation · INLINE<br>CS-20 SorLocationAssistanceInformation · INLINE<br>CS-21 SorLocationValidityInformation · INLINE |
| [SorLocationAssistanceInformation](../../../examples/NAS/schema/nas_rules.proto#L8354-L8412) | CS-22 SorGeographicalAreaDescriptions · BLOCK<br>CS-23 SorTaiOfPlmnList · INLINE<br>CS-24 SorTaiOfSnpnList · INLINE |
| [SorLocationValidityInformation](../../../examples/NAS/schema/nas_rules.proto#L8770-L8798) | CS-25 SorTacList · INLINE |
| [NsagTaiList](../../../examples/NAS/schema/nas_rules.proto#L9746-L9772) | CS-26 FiveGsTrackingAreaIdentityList · REGION |
| [SnpnIdentity](../../../examples/NAS/schema/nas_rules.proto#L10045-L10068) | CS-27 PlmnIdentity · GROUP |
| [PartialNssaiTrackingAreaIdentityList](../../../examples/NAS/schema/nas_rules.proto#L11297-L11322) | CS-28 FiveGsTrackingAreaIdentityList · REGION |

**Registration Accept.** In a TAI list, distinguish wire count code, logical identities and encoded TACs. For two identities the non-consecutive body occupies 9 octets and the consecutive body 6, excluding the partial header. A shared PLMN consumes 3 octets once. In LADN, validate the positioned TAI length after the DNN before entering the value. Preserve the end for the next entry.

**SOR.** On the update branch require list type 1 before additional parameters can follow the PLMN list or appear alone. AP 1 with type 0 collides with the secured packet remainder under the current field predicates. Block automatic composition pending correction. Do not convert this conflict into an implicit ignore rule. Preserve the [conditional prefix](../../../examples/NAS/schema/nas_rules.proto#L7254-L7294). Both localized lists can reach CS-22. Keep the [17-octet Registration Complete occurrence](../../../examples/NAS/schema/nas_5gmm.proto#L2927-L2940) separate and check its acknowledgement selector.

**Registration Request and transport.** The selected Paging Restriction mask needs two bitmap octets plus up to 30 spare octets inside the IE. For [Payload Container](../../../examples/NAS/schema/nas_rules.proto#L5969-L6012) use the sibling type at the current occurrence. Type 10 selects the event list and 15 the multiple-payload list. Preserve each entry limit, the optional IE delegate and the remaining content delegate. Neither list may consume the next outer IE.

**5GSM packet filter.** For CS-01 the MID flag gates both prefix and contents. A present empty tag has a zero prefix. An absent tag has no prefix. Keep any SDES and RTCP fields outside the child region.

<a id="nas-extent"></a>
### 2.4 Length, count and continuation by carrier · PROPOSED

The [joint audit in PR #28](https://github.com/odango-chan/jiesheng-codec/pull/28) identifies 53 CONTAINER_END sites. Use the CE identifiers below for cross-review. These are proposed interpretation rows. Do not alter the v8 source or expand support from them.

**Registration Accept · partial lists.** For UE reception define `c` as the five-bit code and `k=min(c+1,16)`. For ordinary sending require 1..16 and use `c=k-1`. Check the carrier aggregate separately. The spans below include the partial header, in octets.

| Kind | Logical count | Physical items | Span and continuation |
| --- | --- | --- | --- |
| 00 | `k` | One PLMN followed by `k` TACs | `4+3k`. CE-06/22 stop after the last TAC. |
| 01 | `k` | One PLMN and the first TAC | 7. Preserve `k` independently of the one TAC. |
| 10 | `k` | `k` complete TAIs | `1+6k`. CE-07/23 stop before the next partial header. |
| 11 | No inferred count | Reserved for ordinary TAI. Service Area has the three-octet PLMN body. | Service Area spans 4. Ignore count. Preserve its allowed-type policy separately. |

**Adjacent partials.** Take an ordinary type 00 with code 1 followed by type 01 with code 2. The [TAI list](../../../examples/NAS/schema/nas_rules.proto#L3556-L3716) value spans 17 octets. The first partial ends at 10 and the second at 17. The logical total is 5. Reading TACs until the outer end consumes the next header. The [Service Area](../../../examples/NAS/schema/nas_rules.proto#L5654-L5960) shares the ordinary widths but retains separate type and aggregate rules.

**UE aggregate.** Apply [§9.11.3.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=917) and [§9.11.3.49](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=969) across each IE. Retain the first 16 TAIs and ignore excess to the checked IE end. With 15 already retained, a compressed run of 3 contributes one more logical TAI. Its one physical TAC is still required. Check consecutive expansion without wrap. For Service Area require consistent effective allowed type across partials. For type 11 send allowed type 0 and interpret received 1 as 0. Skip the count semantics and permit ignoring PLMN content while preserving its span. Do not expand the wildcard into a numeric count.

**Extended CAG · CE-32/33.** Let `E` count entry contents after the two-octet prefix. The fixed PLMN and flags take 4 octets. Let `A` count the plain CAG-ID bytes, a multiple of 4. Let `B` count additional item bytes, including each item's own prefix. Use the [source steps](../../../examples/NAS/schema/nas_rules.proto#L9088-L9166) and [presence rules](../../../examples/NAS/schema/nas_rules.proto#L9181-L9344).

| LCI | CAILI | Exact relation | Decision |
| --- | --- | --- | --- |
| 0 | 0 | `E=4+A` | No inner prefix. CE-32 may be empty. |
| 0 | 1 | — | Violates the indicator dependency. Resolve receive disposition explicitly. |
| 1 | 0 | `E=4+2+A` | Read the plain list length. Require `A≥4`. |
| 1 | 1 | `E=4+2+A+2+B` | Require `A≥4` and `B≥7`. Stop CE-32 before the second prefix. |

**Receive boundary.** The equations describe exact v8 candidates, including the source minimum for `A` when prefixed. [§9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1021) also requires ignoring excess at the end of an entry and separately at the end of an additional item. Once the known part is complete, skip only to the corresponding validated end. For example, LCI=1, CAILI=0, A=4 and E=11 leave one excess octet. With no plain prefix, prove the last complete ID before treating any suffix as excess. A set spare validity indicator excludes its entire bounded additional item. A truncated known part cannot be treated as excess.

**Other carriers.** For CE-18 in [Extended rejected NSSAI](../../../examples/NAS/schema/nas_rules.proto#L4835-L5055), map the four-bit code to 1..8 for supported list types. The optional back-off timer precedes the counted items. Measure each body after the shared cause octet. At length 5 the source selects positions 1 and 5 only. Exclude that uncorrected binding. See the [layout decision](#ce18). For [CE-03/52](../../../examples/NAS/schema/nas_rules.proto#L1917-L1958) the selected count terminates the QoS filter list. Its parent owns the suffix. Preserve the incomplete delay-budget exclusion.

[§9.11.3.75](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1009) limits transmission to 8 rejected entries per IE. The UE retains the first 8 across partials and ignores excess to the IE end. Type 001 requires cause 3 for its members. Cause 2 excludes mapped fields. Figure 9.11.3.75.4 places mapped SST at offset 5. Require explicit SD at offsets 2–4 for length 5. The special no-SD instruction for a mapped SST **and** mapped SD cannot by itself justify synthesizing a value here.

<a id="ce18"></a>
#### 2.4.1 CE-18 · Extended rejected S-NSSAI layout decision · PROPOSED

For §9.11.3.75 figure .4 and table .1 notes 1–7, let L exclude the shared length/cause octet x. Every row starts with SST at x+1. In order, include SD (3 octets) for L in {4,5,8}, mapped SST (1) for {5,8}, mapped SD (3) for {8}. Only L in {1,4,5,8} selects a known row. Apply cause and list-type restrictions before use. For cause 2 use HPLMN identity for the included fields.

Encode derives L from this complete field combination. If no valid serving SD is associated and both mapped fields are needed, encode the specified no-SD value in the SD slot at L=8. Do not synthesize it for L=5. Without explicit SD, fail that send shape. Decode requires the full L octets and preserves the received SD code for separate value checks. In the structural example `50 01 11 22 33 02 | 10 03`, the second header starts at x+6. Preserve the original v8 evidence. Require a reviewed replacement or explicit exclusion before migration. Ordinary Rejected NSSAI is unchanged.

## 3. Message families, headers and dispatch

### 3.1 Message family boundary

The pinned snapshot contains 5GMM and 5GSM messages plus one security-protected wrapper. The profile must identify:
- protocol discriminator and message family;
- message type and direction;
- plain versus security-protected envelope;
- the exact payload region handed to the message body;
- dispatch key uniqueness and unknown-message policy.

The security-protected wrapper is a profile-level envelope. Its security processing is not silently folded into the generic message-body Codec. Any payload handoff must use an explicitly bounded region.

### 3.2 Plain 5GMM header example

The plain 5GMM header occupies three octets: EPD (8 bits), then spare (4 bits) and security header type (4 bits), then message type (8 bits). The bit diagram and field excerpt in the [language source draft](language-design.md) are historical explanatory evidence; the normative profile mapping must bind fixed values, widths, bit ownership and direction to the appropriate TS 24.501 clauses and source field identities.

The current excerpt does not fully state fixed-value constraints for EPD, spare and security header type. Do not infer them from field names or from a generic type. They remain profile requirements to reconcile with the pinned source and normative clauses.

### 3.3 Dispatch

Protobuf field numbers are not message type codes, IEIs or bit offsets. Dispatch must use explicit profile metadata and the protocol's actual discriminator. Load rejects duplicate or ambiguous dispatch keys and unsupported message layouts; it must not fall back to message names or declaration order.

<a id="nas-entry-rows"></a>

#### 3.3.1 Staged selection using one relation model · RV-06/07 · PROPOSED

Use the [joint review #28](https://github.com/odango-chan/jiesheng-codec/pull/28) for the X.681/X.682 subset and proof plan. In the pinned source, 58 message declarations comprise 37 ordinary 5GMM messages, 20 ordinary 5GSM messages and one protected envelope. Derive the ordinary rows from message options. The versioned rule registry supplies referenced predicates. It is not a separate copy of the entry list.

**First resolve the header.** Hexadecimal octets below are prefixes. For 7E, inspect the low nibble of the second octet. Zero admits plain 5GMM dispatch on the third octet. Codes 1–4 select the [protected envelope](../../../examples/NAS/schema/nas_5gmm.proto#L7277-L7309). Preserve its bounded opaque payload. Never dispatch on its third octet. Codes 5–15 have no plain fallback. For 2E, preserve the session and transaction fields and obtain the message type from the fourth octet. A short prefix is incomplete.

| Prefix | Entry selected by C4 | Subsequent binding |
| --- | --- | --- |
| `7E 00 56` | [Authentication Request](../../../examples/NAS/schema/nas_5gmm.proto#L31-L46) | DL, required body still to be checked |
| `7E 00 58` | [Authentication Reject](../../../examples/NAS/schema/nas_5gmm.proto#L637-L652) | DL, own optional tail |
| `7E 00 41` | [Registration Request](../../../examples/NAS/schema/nas_5gmm.proto#L743-L756) | UL, [field #7](../../../examples/NAS/schema/nas_5gmm.proto#L858-L867) binds the LV-E identity region |
| `2E 01 01 C9` | [PDU Session Modification Request](../../../examples/NAS/schema/nas_5gsm.proto#L41-L50) | UL, ePCO #13 |
| `2E 01 01 C2` | [PDU Session Establishment Accept](../../../examples/NAS/schema/nas_5gsm.proto#L915-L924) | DL, ePCO #19 |

Direction is a consequence of a uniquely directed entry here. It cannot be a prerequisite for finding that entry. FiveGmmStatus and FiveGsmStatus each allow both directions. An ambiguous direction cannot authorize a direction-sensitive child. Bind an independently known fact or prove both interpretations identical. No public direction argument is added.

## 4. IE recognition and occurrence classification

NAS M/C/O are protocol occurrence classifications. They are not Protobuf cardinalities, object presence declarations, Boolean predicates, or independent wire framing instructions.

| Concern | NAS Profile responsibility | Generic owner |
|---|---|---|
| M / C / O classification | Preserve class, source version, clause, message direction and field occurrence | Source-contract ingestion |
| Recognition | Explicit V/TV/LV/TLV/etc. framing, fixed position, IEI or selector | Encoding Rules + Semantic Contracts |
| Object presence | Preserve each required absence/default distinction. Specify which fields may be supplied to Encode. | Type System + [§8.6](#nas-values) |
| Requirement relation | Preserve mandatory, conditional, prohibited or equivalence evidence separately | Condition / Presence semantic contract |
| Applicability | Retain procedure-level predicates, scope and rule identity | Profile metadata; not base wire execution when SEMANTIC_ONLY |

Do not infer M from Protobuf `required`, O from `optional`, or C from a condition reference. A requirement that a field be present when a predicate holds does not automatically prohibit it when the predicate is false. Unknown facts are not false.

### 4.1 Wire conditions versus semantic-only applicability

A rule may control wire layout only when its inputs are available from the current message/value or from an explicitly specified safe pre-read and it has an explicit wire purpose. Such a rule may select a branch or determine whether a bounded field is present.

SEMANTIC_ONLY conditions are retained as typed protocol-applicability metadata, including expression, scope, relation, field identity and rule identity. The base Codec does not evaluate them, read external procedure state, move a cursor or select a wire branch. The audit identifies 258 such rules; this is a scope boundary, not missing Decode context to be supplied by callers.

<a id="nas-support"></a>

#### 4.1.1 NAS-R06 · Load scope and execution scope · PROPOSED

The [impact audit](../../validation/nas/incomplete-rule-impact-audit.md) identifies three `INCOMPLETE` rules. Readiness is evidence about the source. An admission decision also needs the source revision, entry, use site, UL/DL, Decode/Encode, reachable case and promised result. The generic proposal is tracked in [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) under RV-07 / LD-U.

| Declared source | Load for the whole request | Execution |
|---|---|---|
| `Full` by default, including any unresolved required branch | `UnsupportedRequiredConstruct`. Publish no plan, even if one optional field is the only gap. | No calls, even for messages omitting that field. |
| Separately versioned `Restricted` with supported decision prefixes and complete remaining dependencies | Publish the declared plan and exclusion manifest together after all checks pass. | Ordinary cases retain their outcomes. A selected exclusion returns `Unsupported` with path and rule, no partial result. |
| Any retained decision needs the missing layout or an unknown wire fact | Reject the whole request. A separate smaller revision may omit an inseparable root or operation and repeat Load. | Omitted entries have no executable body. No automatic downgrade. |

**Proposed restricted C9 case.** Assume other obligations are met. For UL `PduSessionModificationRequest` field 19, validate the [TLV-E frame](../../../examples/NAS/schema/nas_5gsm.proto#L367-L381). Check each selected entry at its flag octet. The applicability condition is semantic-only. It cannot supply a missing boundary.

| Input at this site | Outcome for this site |
|---|---|
| IE `0x73` absent | No entry access. Continue with the message. |
| PFPI=0 | For QFIPI=1 consume exactly `4+n` octets including the count and n QFIs. Otherwise the prefix takes 3. Check all entries and exact IE exhaustion. |
| PFPI=1 | Stop at the flag even if QFIPI=1 or this looks like the last entry. The QFI count and outer length cannot delimit the filter list. Roll back the whole call. |

[Table 8.3.7.1.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=849) gives 6–n total octets. [§9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) gives 8 minimum. Preserve the [v8 conflict](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2951-L2971). The 3-octet prefix alone cannot settle IE validity. Encode checks presence and selector consistency before the selected body is measured. Do not infer support in one operation from the other.

**Other boundaries.** A QoS Rule's filter length bounds the remaining contents. An unmodelled component has no known individual width. Preserve any specified reserved-code disposition. Only an explicitly authorized contract may retain the entire tail. The SOR update in Registration Accept requires a reviewed shape mapping before typed GAD support. Stop before its missing payload. Registration Complete's 17-octet acknowledgement does not select that path. Never dispatch on IEI alone.

[§7.5.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) limits diagnosis of the EPS NAS message container in Registration Request to presence and length. A bounded opaque contract can fully satisfy this outer obligation without claiming inner EPS decoding. An unsupported typed branch cannot acquire this treatment through failure. See [reception](#nas-r01).

<a id="nas-r01"></a>

### 4.2 NAS-R01 · Receiving tagged IEs and recovering locally · PROPOSED

Use [TS 24.501 V19.6.2 §§7.1–7.8, 8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=773) and [TS 24.007 V19.5.0 §§11.2.4–5, 11.4.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=115). Apply to a complete bounded 5GMM/5GSM message after outer processing. Bind direction and receiver role at the message entry. A bidirectional entry needs a role-specific binding or identical results. STATUS generation, threshold handling, state changes and security processing remain outside the Codec.

**Recognition.** Keep imperative V/LV/LV-E separate. For T/TV/TLV/TLV-E, resolve the local primary key or alias first. A known but misplaced IE uses its own format, including any fixed TV width. For an unknown outer IEI use the following hexadecimal rules. CR means comprehension required.

| Scope | Key | Span in octets | CR |
|---|---|---|---|
| 5GMM / 5GSM | `80–FF` | 1 | No |
| 5GMM / 5GSM | `00–6F` | 2 + L8 | `00–0F` |
| 5GMM / 5GSM | `70–7F` | 3 + L16 | `7E–7F` |
| §9.11.3.98 | `00–FF` | 3 + L16 | `7E–7F` |

L8 and L16 denote unsigned value lengths in octets, with the high octet first for L16. CR follows the actual IE type. The Type 6 IE container has its own IEI namespace and rank counters. It never inherits the outer one-octet shortcut. Do not apply this container rule to every TLV-E.

**Disposition in clause order.** Preserve §7.1 precedence across the message. Diagnose §§7.2–7.4 separately. Stage competing protocol findings until the highest applicable priority is known. An earlier conditional fault must not hide a later safely identifiable mandatory fault. Continue only across certified spans under budget. Never guess a boundary to compare faults. The candidate network binding follows the recommended path where the standard says “should” and selects the discard path where offered. Keep the recommendation and the local choice distinguishable.

| Authority | Condition | Receiver action |
|---|---|---|
| §7.5 | Imperative error, missing or syntactically incorrect mandatory IE, unknown or out-of-sequence CR IE | MandatoryInformationError. Preserve specific exceptions under §§7.5.2–3. Do not diagnose EPS NAS message container content in Registration Request beyond presence and length. |
| §§7.6.1–2, 7.6.4.1–2 | Unknown or out-of-sequence non-CR IE | Skip the bounded occurrence. Unknown is mandatory to ignore on both sides. Ignoring disorder is mandatory for UE and recommended for network. |
| §§7.6.3, 7.6.4.3 | Repeated recognized key | Apply First(1) when repetition is unspecified. Otherwise use the specified repetitions and any limit N. Skip excess without overwriting. UE mandatory, network recommended. |
| §§7.7.1, 7.7.3.1 | Selected optional IE with a local syntax error | Both receivers treat that occurrence as absent. Continue at its certified end. |
| §§7.7.2, 7.7.3.2 | Diagnosed missing, unexpected or syntactically incorrect conditional IE | ConditionalInformationError. Preserve the reason for upper-layer handling. |
| §9.11.4.13 | UE receives a spare payload type in a bounded (S)RTP entry | Discard that entire entry. Decrease the physical count once. Keep other valid entries. |

**Ordering and mixed cases.** Use the applicable message or container ordering rules, including explicit exceptions. For a simple ordered table, compare the slot with the greatest in-order recognized slot so far. Equal slots go through repetition control. Never sort the input. The candidate applies the physical rank before optional syntax filtering. A malformed first singleton followed by a valid duplicate therefore yields Absent. This combined case is a proposed reading of §§7.1, 7.6.3 and 7.7.1 for independent review.

**Length and recovery.** Apply TS 24.007 §11.4.2 before classifying syntax. Where the declared value is fully available, ignore extra bits beyond a defined Type 4/6 value and retain its meaningful prefix. Record the skipped suffix. A shorter encoding valid under an earlier edition needs an explicit compatible layout. A declared size alone cannot prove that layout. Never extend a frame past its parent or read beyond the input.

Only in a verified §9.11.3.98 value, let r be the remaining octets at the next entry boundary. At zero, finish normally. If `0 < r < 3`, or a complete header gives `L16 > r − 3`, apply §7.7.3.1 example 2 to the incomplete residual. Resume at the container end. This does not override a diagnosed higher-priority fault, repair a truncated outer container or turn resource failure into absence. Example 1 instead skips one completely bounded malformed optional entry and resumes inside.

The [NAS validation ledger](../../validation/nas/nas-schema-mapping.md) owns the oracles. The companion [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) proposes the generic receive contract. Keep the v8 snapshot unchanged. Rule bindings, applicable releases and the full site inventory still require review.

## 5. NAS framing vocabulary

NAS T/L/V terms describe NAS-specific wire framing, not BER/ASN.1 TLV encoding. The [framing facts ledger](../../validation/nas/nas-framing.md) owns detailed source-derived values and examples; the existing [NAS framing diagram](../../assets/protocols/nas/nas-tlv-layout.svg) is a visual aid.

| Form | NAS Profile interpretation |
|---|---|
| V | Value-only; extent comes from fixed type width or an explicitly bounded local layout |
| TV-1 | IEI and value share one octet in the declared nibble arrangement |
| TV | IEI/tag followed by a fixed-width value; no length octet |
| LV | Length prefix followed by value |
| TLV | IEI/tag, length and value |
| LV-E | Extended length prefix followed by value |
| TLV-E | IEI/tag, extended length and value |

Every framing declaration records tag width/value, length width and byte order, whether the length includes any header, value unit, maximum permitted size, and enclosing region. Prefix capacity does not itself establish protocol-valid length. The parent region bounds every read; no decoder may borrow bytes from the next IE.

IEI aliases and alternative tags are explicit source metadata. An IEI is not a Protobuf field number. TV and TV-1 are not interchangeable. A fixed-width TV value consumes exactly its declared value width and has no implicit L field.

## 6. Reusable values and NAS-specific constraints

The eight generic core types remain defined by [Type System](type-system.md), and their abstract meaning remains owned by [Semantic Contracts](semantic-contracts.md). NAS Profile supplies concrete values, directions, bit widths, enum mappings, reserved-value policies, and source clauses.

Examples requiring profile instantiation include:
- KSI and shared-octet subfields (for example TSC plus key-set identifier);
- message and cause enumerations with explicit wire-code mappings;
- fixed-width RAND and AUTN values;
- spare bits and direction-specific transmit/receive policies;
- bit strings whose logical size and padding are profile-defined;
- NAS address and identity values with bounded branch structures.

A 3-bit width only establishes representability of 0–7; it does not establish that every value is permitted in every message/direction. Receive handling of reserved values may differ from transmit constraints. The exact per-field source and clause mappings remain in the field and rule ledgers; this document does not create a second per-field catalogue.

<a id="nas-vocabulary"></a>

### 6.1 Applying the Language principle to NAS · PROPOSED

Use the [Language design](language-design.md) and [joint review #28](https://github.com/odango-chan/jiesheng-codec/pull/28) for the vocabulary and option versions. The cases below bind those concepts to NAS. They leave the pinned Schema unchanged.

| NAS case | Value declaration | Independent Profile obligation |
| --- | --- | --- |
| RAND | `OCTET STRING (SIZE (16))` | Bind the IEI and TV framing. Do not synthesize a length octet. |
| KSI | `SEQUENCE` of a `BOOLEAN` and an `INTEGER` | Retain the 1 + 3 bit widths and the adjoining nibble's ownership. Name and check reserved values per use site. |
| Mobile identity | `CHOICE` | Resolve the low three bits, preserve the shared octet and apply the unknown-case policy. |
| QoS Rules (§8.1) | `INTEGER (0..7)` for the raw operation, `INTEGER (1..6)` for normal operations | Codes 0 and 7 require reserved-value handling. Bind COUNT, the selected list and suffix separately. |
| QoS Flow Descriptions (§8.5) | List subtypes and projected `SIZE` | Preserve physical owners, direction, multiplicity and the separate UE-wide obligation. |
| PDU Address (§9) | `OPTIONAL` address with `PRESENT` or `ABSENT` under the flag | Check direction independently. Only a proven prefix decision may schedule the address read. |
| Tagged IE (§4.2) | Use an optional value or an ordered collection as the value contract requires. | Record each received occurrence before duplicate, ignore and recovery decisions. A `SET` cannot define those actions. |

## 7. NAS Selector and CHOICE instances

5GS Mobile Identity is a profile instance of generic Choice/Selector. The low three bits of the first value octet identify an identity type; examples include SUCI (1), 5G-GUTI (2) and IMEI (3). This is a partial example set, not a complete identity-type registry. Unknown and reserved values require an explicit profile policy; a generic oneof field number is never the wire selector.

The profile mapping must state:
- selector bit range and whether the selector read consumes input;
- the exact bounded value region and selected branch extent;
- branch-specific value mappings and fixed/variable widths;
- unknown/reserved selector behavior;
- Encode agreement between selected object branch and discriminator;
- exactly-once bit consumption.

The selector's abstract execution and ownership are not redefined here; see [Encoding Rules §5](encoding-rules.md) and [Semantic Contracts §4.5](semantic-contracts.md).

<a id="nas-selectors"></a>

### 7.1 NAS-R02 · Sharing a physical octet · PROPOSED

Read [TS 24.501 V19.6.2 Table 9.11.2.10.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=876), [§9.11.2.17](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=880) and [TS 24.007 V19.5.0 §11.1.4](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf) together. The IEI format determines which bits belong to the key. All codes and masks below are hexadecimal.

| Use site | Projection from first octet b | Bound action after one parent read |
| --- | --- | --- |
| Service-level-AA · A- | `(b & F0) = A0` → Nibble(A) → enum 0A | AA-Pending, no L. Borrow 0E for spare and 01 for SLAPI. Next item starts at bit 8 relative to this item. |
| Service-level-AA · full IEI | Octet(10, 20, 30, 40, 50) or Octet(70) | Select the corresponding embedded value. The first group has one L octet and 70 has two. L counts only value octets. |
| 5GS Mobile Identity · §9.11.3.4 | `b & 07` | F2 selects 5G-GUTI by code 2. Lend F8 to the chosen layout. Continue with the remaining identity bytes. |
| CIoT · §9.11.3.18B | `(b & E0) >> 5` | Code 1 selects SMS. The lower 1F is spare here. Payload starts in the next octet. Other branches own their own 1F layout. |

**Binding order.** Acquire b once. Classify its format before deriving the enum, L presence, L width or value. All four uses share the selected row. A raw Octet(0A) misses the pending case. For an unknown embedded IEI apply §4.2 within the container. Ignore only with a certified extent. Do not guess a length from the registry default.

**Receive and send.** A1 and AF both indicate pending. Ignore the spare bits on receipt. SLAPI=0 is reserved. Apply the scoped syntax policy and never publish a false indication. On send require the pending branch and SLAPI=1. Merge A0, zero spare and 01 into A1 once. In `A1 50 01 01` the second parameter occupies bits [8,32).

**Pairing decision for review.** Apply the forward obligation 40 → next 70 to emitted items and, on receipt, to the effective sequence after authorized ignores. Thus [40, ignored, 70] passes this predicate. [40, kept 20, 70] and [40] fail it. [70] alone triggers no forward obligation. This interpretation of adjacency after ignore needs review. The [v8 registry](../../../examples/NAS/schema/nas_rules.proto#L1893-L1913) also requires the converse. Preserve that distinction until its authority or a versioned correction is reviewed.

### 7.2 NAS-R03 · Directional ePCO CHOICE · PROPOSED

Use [TS 24.008 V19.5.0 §§10.5.6.3 and 10.5.6.3A](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) and [the content rules](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=672). Bind the declared direction from the containing message at Load. UL means UE to network and DL means network to UE for both operations. The prior support indication is procedure metadata outside the public Codec.

**List selection.** At an item boundary, stop at the declared end. Otherwise require two octets before probing the big-endian ID. In the protocol-options phase, transfer to additional parameters at the first container ID without consuming it. Never return to the first phase. Preserve the list in the result. The item consumes the saved ID once and publishes it as a local fact. Classify from the versioned ID tables, including reserved and operator ranges. A class alone does not authorize a value. The eight v8 markers miss UL 000D, a DNS IPv4 address request.

| Bound key (list, direction, ID) | Inner L | Body and disposition |
| --- | --- | --- |
| Additional, UL, 0023 / 0024 | 8 bits | Respectively QoS rules / flow descriptions support. Emit zero length. On receipt ignore any bounded nonempty contents. |
| Additional, DL, 0023 / 0024 | 16 bits BE | Respectively QoS rules / flow descriptions value part only. Bind a typed child with the exact L-octet region. |
| Additional, UL or DL, 0041 / 0051 / 0056 | 16 bits BE | Require the corresponding direction-specific value or receive rule. |
| Additional, DL, 0030 / 0031 / 0032 | 16 bits BE | UL uses 8 bits for the same codes. Check each value separately. |

Other container IDs use an 8-bit L. The outer 7B IE retains its own 16-bit L. For an unsupported logical unit, skip only when the applicable receive rule and extent are certain. An unresolved class requires the same proven action and extent across all possible interpretations. Otherwise report unsupported coverage. Never try another direction or scan for a plausible next ID.

**Migration boundary.** [AdditionalParameter](../../../examples/NAS/schema/nas_5gsm_ies.proto#L724-L807) has a fixed width annotation and ID-only branches. Propose a versioned binding in which the width rule owns L, and direction qualifies the value cases as well. A known required DL branch cannot be replaced by an unknown fallback. Until the typed DL cases and list rules exist, narrow the supported scope or reject Load for that claim. See [generic contracts, proof tasks and vectors in #28](https://github.com/odango-chan/jiesheng-codec/pull/28).

<a id="nas-local-rows"></a>

### 7.3 From an entry to a local alternative · PROPOSED

**Registration Request.** Follow §3.3.1 to the identity value. For a first value octet of F2, key 2 selects `five_g_guti` (#12). Check the high five bits against 30 in the same span. Return at the declared LV-E end. In the shared identity type, codes 3 and 5 select `imei_or_imeisv` (#13). A member-only inverse would lose the difference. Keep `type_of_identity` (#1) and recheck the selected member on send. Code 0 selects `no_identity` (#18) without any further identity octets. The enclosing use site still determines which codes are permissible. See [members](../../../examples/NAS/schema/nas_5gmm_ies.proto#L1347-L1443) and [variant bindings](../../../examples/NAS/schema/nas_rules.proto#L3351-L3449).

**Two ePCO carriers.** Join the [UL site](../../../examples/NAS/schema/nas_5gsm.proto#L259-L275) or [DL site](../../../examples/NAS/schema/nas_5gsm.proto#L1193-L1209) with the Additional phase, current ID, [length rule](../../../examples/NAS/schema/nas_rules.proto#L38-L142) and value member. For 0023, the UL row selects support and L8. The DL row requires a rules value and L16. One row fixes both decisions. A valid length rule cannot compensate for a missing member. The typed DL claim remains blocked as in §7.2.

<a id="qos-count"></a>

## 8. QoS Rules · NAS-R04 · Proposed binding

A QoS Rules value is an ordered, nonempty collection of rules. A rule has its own extent. Its operation chooses the filter list form, the permitted number of items and the allowed suffix. These decisions have different evidence. See [TS 24.501 V19.6.2 figures 9.11.4.13.1–4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1067), [Table 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1071), [count and component requirements](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072) and [notes 1–2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076).

### 8.1 Operation and count

Read the control octet once. Its masks are E0 for operation, 10 for the default rule flag (DQR) and 0F for COUNT n. Codes 0 and 7 are reserved. They have no normal list branch. P denotes the precedence octet. Q denotes the complete octet containing the QoS flow identifier (QFI). T is the number of suffix octets.

| Code | Operation | Selected list and source of n | Legal n | Suffix at IE level |
| --- | --- | --- | --- | --- |
| 1 | Create rule | Full filters, size | 0–15 | PQ |
| 2 | Delete rule | No branch, constant 0 | 0 | ∅ |
| 3 | Add filters | Full filters, size | 1–15 | ∅, P, PQ |
| 4 | Replace all filters | Full filters, size | 0–15 | ∅, P, PQ |
| 5 | Delete filters | Identifiers, size | 1–15 | ∅, P, PQ |
| 6 | Modify without changing filters | No branch, constant 0 | 0 | ∅, P, PQ |

An empty selected list for 1 or 4 retains its branch identity. Operations 2 and 6 have no active list. On send reject a wrong branch even when empty. On receipt enforce the row before allocating or probing an item. DQR changes neither count nor layout.

### 8.2 Three nested boundaries

All offsets here count octets and all ends are exclusive. Let E bound the IE value and s start the rule. Read the one-octet QoS rule identifier (QRI) and the two-octet big-endian length L within E. Require `1 ≤ L ≤ E − (s+3)` before forming `R = s+3+L`. Read control at s+3. The list starts at `p₀ = s+4`.

1. For a full filter take one header octet and one length octet c. Require c ≥ 1. Parse at least one component and exhaust exactly the next c octets. The filter contributes 2+c octets. A component cannot borrow from the next filter. An unknown component without a certified width gives no authority to guess its end.
2. An identifier contributes one octet, with spare high nibble and identifier low nibble. Count physical items. Before reading an item, reserve the minimum suffix and the minimum space for remaining items. Use checked subtraction at R. After exactly n items return `pₙ` to the rule. For n=0 this is p₀.
3. Set `T = R − pₙ`. Interpret 0, 1 and 2 as ∅, P and PQ respectively, subject to §8.1. Reject any other remainder for this layout. One residual octet is always P. Never search backward for Q. Finish at R before starting the next rule. Require the last R to equal E.

Encode measures each selected item width wᵢ, then `L = 1 + Σwᵢ + T`. Deletion implies L=1. The outer value length is `Σ(3+L)`. Enforce the actual carrier limit before writing. The 16-bit length cannot represent 65536 even where the [LV-E source discrepancy](../../../examples/NAS/schema/nas_5gsm_ies.proto#L998-L1015) remains open. Reject overflow before publication. A structural failure invalidates this candidate. Only a separately authorized [receiver action](#nas-r01) determines recovery.

### 8.3 Direction and component checks

Bind direction at the message occurrence as in §7.2. Network send requires QRI in 1–255 and a present QFI in 1–63 whenever Q exists. Zero means unassigned. The network prohibition alone does not settle UE send eligibility or the receiver action. For UE requests with full filters, require filter identifier 0. Do not impose this rule on the identifier-only list. Precedence 80 decimal is reserved.

Q uses masks 80 (spare), 40 (uplink segregation, downlink spare) and 3F (QFI). Write spare bits as zero and ignore them on receipt. A downlink spare never publishes a segregation fact. Preserve an explicit uplink zero. Reject Q without P on send. On receipt, lengths determine physical presence before any procedure check.

Within each full filter, reject reserved direction 00 and duplicate component types. Match-all (01) stands alone with c=1 and cannot use downlink-only direction 01. Check mutual exclusion separately for local and remote address families, single port versus range, and source or destination MAC versus its range. For a non-IP EtherType exclude IP components. An (S)RTP component requires an IP component in the same filter. Reset the component set for every filter. These are local checks. Full value registries and procedure applicability require separate evidence.

### 8.4 Source reconciliation

The [v8 count rule](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957) lacks the minima for 3 and 5. Both list wrappers stop at a container end. The [suffix bindings](../../../examples/NAS/schema/nas_rules.proto#L1645-L1743) require PQ on every modification. Bind an explicit count and row limits at this use site. Preserve the original behavior until a reviewed versioned correction. The table-level interpretation admits eight additional modification shapes. Apply [the procedure limits](#remaining-placement). Keep unrestricted migration open. See the [layout diagram](../../assets/protocols/nas/qos-rules-layout.svg) and [bound plan, cases and proof tasks in #28](https://github.com/odango-chan/jiesheng-codec/pull/28).

<a id="qfd-scope"></a>

### 8.5 QoS Flow Descriptions · NAS-R05 · Proposed binding

A flow description contains a counted list of parameters. Separate three scopes. A single description owns its rate comparison. A single IE contains an observable collection of descriptions. All descriptions belonging to one UE can span several messages and sessions. The public Codec sees only the supplied message.

Use [TS 24.501 V19.6.2 Table 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1062), [parameter framing](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063), [rate coding](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1065) and [the rate and identity rules, Notes 1–2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066). Interpret IDs and example bytes as hexadecimal.

#### 8.5.1 Establish the description boundary

Bind IEI 79 and its two-octet length to the direct optional 5GSM occurrences. Inside the IE, read QFI (mask 3F), operation (E0 shifted right by 5), then E (40) and parameter count n (3F) in the third octet. The network cannot send QFI zero. Require one or more descriptions, each with a complete three-octet header.

| Operation | E | n | Meaning |
| --- | --- | --- | --- |
| 1 | 1 | 1–63 | Create |
| 2 | 0 | 0 | Delete |
| 3 | 0 | 1–63 | Extend previous parameters |
| 3 | 1 | 1–63 | Replace previous parameters |

No other row enters ordinary execution. E=0 on modification still carries parameters. Each item occupies ID, L8 and exactly L8 value octets. Bound every read by the IE end. Only n complete physical items establish the next description start. There is no independent description length. On receive discard a fully framed unsupported parameter once. It counts toward n and contributes no typed fact. Never scan for the next QFI after a broken length.

#### 8.5.2 MFBR within one description

For an applicable request, the maximum flow bit rate (MFBR) parameters 04 and 05 refer to uplink and downlink. Both require L8=3. Read a unit and an unsigned two-octet magnitude. Every interpreted scale is positive. Test the magnitude directly. Unit 00 is unused on send and interpreted as 1 Kbps on receipt. Absence, a guaranteed rate (02 or 03) and an unsupported parameter contribute no zero witness.

At description exit reject a request to send both rates as zero. On receive classify that pair as a syntax error. Keep the two contributing parameter paths. Use the second completing value as the diagnostic location. Apply [§4.2](#nas-r01) at the actual owner. For the bounded optional Requested QoS flow descriptions IE, [§7.7.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=778) treats the entire occurrence as absent. Roll back all its descriptions and resume at the certified IE end. The parameter discard rule cannot repair a dual-zero request.

Bind the request role at the message use site. The Modification Request supplies a direct witness. Do not infer the same request role from the shared type of an authorized IE. Check each carrier separately, including the nested ePCO value in §7.2. The local check uses one physical description instance, even when another has equal QFI. Repeated same-ID values require a reviewed projection policy. Never pick a convenient last value or import a previous parameter from a session.

**Review assumption.** The phrase about simultaneous requests is applied to the two values supplied in one description. A split across descriptions removes this local witness. Whether a repeated QFI or a partial update needs an additional stateful check is a separate question. This interpretation requires independent review.

#### 8.5.3 EPS bearer identity across descriptions

Parameter 07 carries one octet. Its high nibble is the EPS bearer identity (EBI), its low nibble is spare. Prohibit its inclusion on UE-originated 5GSM send. This rule does not require inclusion on network send. Keep receipt of a prohibited parameter separate from the explicit MFBR syntax classification.

| Scope | Evidence and decision |
| --- | --- |
| Current IE | Count included typed 07 occurrences across its descriptions. Do not count descriptions, all parameters or distinct numeric codes. At 16 record a local excess witness. Block an over-limit outgoing collection. A receive finding needs its own disposition. |
| UE, Note 1 | The limit is 15 across all descriptions of that UE. A local count ≤15 leaves the global check open. The procedure layer needs the complete applicable set and prior state. |

For a proposed state check, stage create, delete, extension and replacement under the procedure rules. Extension overwrites a supplied parameter and retains unrelated ones. Replacement drops omitted parameters. Recompute the total on the resulting applicable descriptions. A replay or replacement is not automatically an addition. Identical input adding one new EBI to disjoint existing descriptions with totals 14 and 15 yields 15 and 16 respectively. No deterministic message-only check can separate these cases. Preserve this obligation outside the public Codec. The exact state lifecycle and duplicate policy remain subject to procedure review.

#### 8.5.4 Declarative binding · NAS-R05 · PROPOSED

| Use site | Value constraint | NAS binding |
| --- | --- | --- |
| Parameters of each applicable request description | `RequestParameters ::= Parameters (NoUpZero UNION NoDownZero)` | Exclude zero magnitude for 04 throughout this list, or for 05 throughout this list. A missing direction supplies no zero. |
| One IE | `EbiOccurrences ::= SEQUENCE (SIZE (0..15)) OF EbiParameter` | Bind `CONSTRAINED BY` to the ordered occurrences of 07 under all descriptions of this IE. Keep equal values at distinct paths. |

The first row uses [X.680 §§50–51](https://www.itu.int/rec/T-REC-X.680-202102-I/en). In the second, [X.682 §9](https://www.itu.int/rec/T-REC-X.682-202102-I/en) supplies the notation. The project defines the typed projection. Neither row changes wire COUNT, adds an IE or replaces the direction, receive or UE obligations in §§8.5.2–8.5.3. The plan derives its internal checks. Keep `CountWhere` out of message declarations.

See [#28 for the source comparison, proposed predicates and proof cases](https://github.com/odango-chan/jiesheng-codec/pull/28). No snapshot change is implied.

<a id="nas-values"></a>

### 8.6 NAS-R07 · Derived fields in structured values · PROPOSED

Consider the rule fragment `01 00 01 40` from §8.1. Decode observes QRI 1, length 1, operation 2, DQR false and filter count 0. No list branch or trailer is present. It consumes 4 octets. Encode can reconstruct this fragment from QRI, operation, DQR and the absence of list and trailer alone. The [length rule](../../../examples/NAS/schema/nas_rules.proto#L2158-L2179) counts the control octet. The [count rule](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957) selects constant zero.

**Binding decision.** The shared [v8 object](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1029-L1093) has implicit `uint32` fields 2 and 5. Bind both as `OutputOnly`. Publish the observed values on Decode. Encode does not read either slot, including stale nonzero values. Expose this in the adapter manifest. A closed writable record omits these keys and rejects attempts to supply them. A separate `Checked` projection can accept assertions if it preserves explicit presence end to end.

| Input history, varying one slot | Omitted | Explicit 0 | Explicit 1 | Explicit 2 |
|---|---|---|---|---|
| Shared v8 object, either slot | derive | derive | derive | derive |
| Closed record, either read-only key | derive | reject key | reject key | reject key |
| `Checked` length | derive | `InvalidLength` | match | `InvalidLength` |
| `Checked` count | derive | match | `InvalidCount` | `InvalidCount` |

Each success emits the same four octets. Rejection commits no bytes. On the shared object the first two histories collapse to the same scalar. A request to check assertions through that object fails Load. Never interpret 0 as an omission sentinel. An actual wire length of 0 remains invalid on Decode.

**Ordinary inputs.** DQR is a total Boolean in this projection. False is a value. An absent operation yields the implicit enum default 0, which is reserved. The [list and trailer](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1100-L1171) retain case and presence. For deletion, a selected empty list, present precedence 0 or present segregation false is forbidden. The same checks apply even when the derived count would match.

**Conditional length.** In the selected [SOR PLMN list](../../../examples/NAS/schema/nas_5gmm_ies.proto#L7805-L7828) propose `Checked` for the optional length. [AP](../../../examples/NAS/schema/nas_rules.proto#L7254-L7294) controls prefix presence. AP=1 with zero entries emits `00` whether the assertion is absent or explicitly zero. AP=0 omits the prefix and forbids an assertion, including zero. This is a local layout witness. See [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) for the adapter contract, inventory and evidence limits.

## 9. PDU Address, SI6LLA and directional constraints

The PDU Address instance separates a flag-controlled wire extent from direction-specific protocol applicability. SI6LLA indicates the presence of a 16-octet IPv6 link-local address; the profile must independently check direction restrictions and the bounded tail. A presence equivalence in one field is not a universal rule for all conditional NAS IEs.

The v8 source binding has a documented counterexample: setting S in an uplink request without the tail can escape a naïve biconditional check. Therefore direction validity and address presence must be separate constraints. The detailed candidate, 2,048-case independent expression enumeration, and open width/boundary findings are in the [NAS mapping ledger §4.1.5](../../validation/nas/nas-schema-mapping.md). This is an expression-level check, not a production decoder result.

**Local check.** For a known flag, only false with no address and true with a 16-octet address satisfy this reduced relation. A present empty address fails. A missing flag supplies no evidence for false. Passing this local check cannot override a direction restriction or make a truncated tail recoverable.

## 10. Legacy Placement inventory and replacement boundary

The new NAS Profile declares ordered fields directly. The ten old Placement rules, 24 segments and 27 fields are offline evidence. The compiler does not ingest or translate old Schemas.

The ten cases remain tracked in [placement-vectors.json](../../validation/nas/placement-vectors.json), with source explanations in the [NAS mapping ledger](../../validation/nas/nas-schema-mapping.md). The existing illustration is [placement-replacement.svg](../../assets/protocols/nas/placement-replacement.svg).

Use C1–C4 and C6 for layout and the common execution rules for diagnostics, accounting and rollback. See [the joint design](https://github.com/odango-chan/jiesheng-codec/pull/28). No C7 node or hidden offset table. Compare both directions against release clauses, preserving explicit exclusions and independent child contracts.

The [admission decisions](#placement-scope) distinguish resolved coordinates from remaining source and receive restrictions. QoS modification procedures, other widths and nested delegation still need review. No source rule is deleted or marked replaced by this profile document.

<a id="nas-placement"></a>
### 10.1 Conditional suffixes and receive scope · PROPOSED

Use the P01–P10 identifiers above. In TS 24.501 V19.6.2 §9.11.4.13, measure the P01 remainder after the counted filters. Create requires two octets and delete requires zero. For a modification, test the structural candidates empty, precedence alone and precedence followed by the QFI octet. Note 1 excludes QFI alone. Check the procedure and direction independently. In P09 (§9.11.4.10), uplink requires SI6LLA clear independently of address presence. The selected address takes 4, 8 or 12 octets before any 16-octet suffix. P07 uses the figure coordinate under §10.2.

| Receive owner | How to find the known end before skipping excess |
|---|---|
| §9.11.3.51 figures .8, .9 and .9A | For CMCI use the selected criterion width, including zero or a complete DNN LV. For SNPN-SI and SI-LS finish both indicated child lists in order. Bind each excess to its own length. The .9A sentence ends with the shorter name SI. Its length and figure identify SI-LS. Keep this wording discrepancy for review. |
| §9.11.3.86 entry and additional item | Apply the [two bounds](#nas-extent) independently. A prefixed list must still fit exactly. Without LCI, a full four-octet group could be another ID. Require a proven split before discarding any bytes. |

A spare CMCI criterion or SVII=1 discards the whole bounded rule or item respectively. Check the boundary and selector before that action. Do not retain the known prefix. Separately, apply the UE limit of 16 NSSRG values per S-NSSAI (§9.11.3.82 note 3) within its block and the first eight LADNs per IE (§§9.11.3.30, 9.11.3.96). Never transfer an IE limit to an embedded field by type alone. See [joint audit](https://github.com/odango-chan/jiesheng-codec/pull/28).

<a id="placement-scope"></a>
### 10.2 Which placements can be generated? · PROPOSED

These decisions concern TS 24.501 V19.6.2. Use octets and exclusive ends. Admission here concerns the local position only. Retain all carrier, resource and child checks.

**P07 · Extended LADN.** Adopt n+1 for the TAI length in both directions. Figure 9.11.3.96.2 agrees with the table's three required length/value pairs. The TAI heading in table .1 reuses m+1, already occupied by the S-NSSAI length. Record this as a conflicting heading, without asserting an official erratum. Never try both offsets. For [one entry](../../../examples/NAS/schema/nas_5gmm_ies.proto#L12773), let D, S and T be the three value lengths. At offset zero read D, then S at 1+D, then T at 2+D+S. Return 3+D+S+T. Encode derives the prefixes from the children. Decode checks each prefix and value before proceeding. Use D=1..100, S in {1,2,4,5,8} (§9.11.2.8) and T=7..112 as envelope checks. Validate the embedded TAI independently. Keep note 1 membership and the UE eight-entry limit outside this placement rule.

**P09 · PDU address.** Resolve direction from the enclosing message even on Decode. Bind the exact [Request #21](../../../examples/NAS/schema/nas_5gsm.proto#L800-L816) or [Accept #11](../../../examples/NAS/schema/nas_5gsm.proto#L1066-L1082) occurrence. Reject an unbound site at Load and contradictory call context before field access. Let t be bits 3–1, s bit 4 and W the variant width. Bits 8–5 are zero on send.

| Site | Structural rows after IE selection | Independent occurrence condition |
|---|---|---|
| UE to network, Request | (t,s)=(2,0), value length 9 | §8.3.1.15 permits the W-AGF acting for the FN-RG to supply it. Preserve this semantic context. |
| Network to UE, Accept | t=1/2/3 gives W=4/8/12. For s=0 use 5/9/13 octets, for s=1 use 21/25/29. | §8.3.2.3 uses [selected session type #5](../../../examples/NAS/schema/nas_5gsm.proto#L988) to require the IE for IP types. The v8 implication does not establish its converse or equality with t. |

Independently require uplink ⇒ s=0. Require tail presence iff s=1, with exactly 16 octets at 1+W (§9.11.4.10). Encode checks the selected alternative and supplied bytes before emission. Decode checks the flag before tail access and must fit the selected value within the TLV. Reserved types, extra bytes or procedure failures need separate disposition. Bind a typed width and corrected predicate explicitly. Do not derive them from field comments.

**P05 · Extended CAG without LCI.** When LCI=0, require CAILI=0 for supported shapes. Suppress both placement targets, including the additional length. Encode m plain IDs with entry contents E=4+4m, excluding the two length octets. Zero IDs give E=4. For Decode, a certified exact-only domain determines m when E−4 is divisible by four. This restriction cannot be inferred from the received length. Under §9.11.3.86 the entry can have excess. With E=12 the eight remaining octets could structurally represent two IDs or one ID followed by four excess octets. Neither an independent count nor a bound below four on excess was identified here. Do not admit unrestricted decoding by division. Keep the prefixed cases under [§2.4](#nas-extent).

<a id="remaining-placement"></a>
### 10.3 Remaining seven bindings · PROPOSED

Apply [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) at the enclosing occurrence. Positions below start at zero in one entry. Lengths are octets. Check each subtraction and available prefix before reading. The [branch matrix in PR #28](https://github.com/odango-chan/jiesheng-codec/pull/28) separates position from owner admission.

#### P01 · Which modifications have a suffix?

Apply [§8.1](#qos-count) first. For operations 3–6, the known rule end minus the counted list end determines the structural choice ∅, P or PQ. Encode selects by actual presence, including a present zero. Reject Q alone. In a one-octet suffix the byte is P even when its bits look like a QFI. Neither a previous rule nor a procedure fact inserts an absent byte.

- **UE Modification Request.** Under §6.4.2.2, in the specified QoS request context, modifications or deletions of packet filters concern UE-created filters. Use the existing rule identifier for an existing rule. A request for dedicated binding creates a rule with segregation requested. Apply §6.2.5.1.1.2 and note 5 to exclude precedence 70–99 in that case. The QFI instruction for requested flow descriptions cannot be copied to this rule suffix.
- **Network Modification Command.** Under §6.3.2.4, for IPv4, IPv6, IPv4v6 and Ethernet, an empty filter list on operations 1, 3, 4 or 5 is a syntactical error. In particular, the structural zero-count row for operation 4 is not sufficient. Check rule existence, DQR, referenced filters, resulting precedence and flow association in their applicable cases. Retain the count-overrun diagnostic about a missing precedence subfield. It does not establish a universal PQ requirement. Do not treat a structurally empty operation 6 as an authorized state change.
- **Establishment Accept.** Apply §6.4.1.3 independently. Do not import modification authority. A missing procedure decision blocks a procedure-level claim. Preserve the original v8 PQ-only restriction for comparison, never as a fallback parse.

#### P02 · Ciphering data set

[Figure 9.11.3.18C.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=929) puts the two-octet set ID before a 128-bit key. Octet 19 carries a five-bit c0 length c (0..16). The key occupies [2,18). Its end also follows from the fixed next offset once adjacency is proved. Bind 16 explicitly. The eight segments after c0 have widths `1, e, 1, n, 5, 2, 1, t`. The first and third octets each combine a spare high nibble and length in the low nibble. The delegated UTC span is five octets from §9.11.3.18C, irrespective of the external value interpretation. The complete set ends at `29+c+e+n+t`.

Zero e or n omits that mask on wire. At least one applicable assigned type is required. A positive mask length alone is insufficient. With both zero, exclude send and leave receiver disposition for review. A zero t keeps the length octet and denotes PLMN-wide applicability. Otherwise require a complete TAI child. Check the 34..2675 IE size and 16-set limit separately. The smallest single-mask example with c=t=0 and e+n=1 gives 33 including the header. Do not pad it or infer c≥1. Preserve the source-size discrepancy.

#### P03, P04, P06, P08 and P10

| Case | Local decision | Independent constraints |
|---|---|---|
| P03 §9.11.3.30 | After D DNN octets and their prefix, consume one TAI LV of value length t. Return 2+D+t. | D=1..100 and t=7..112 only bound the children. Retain the first eight LADNs on UE receipt. |
| P04 §9.11.3.82 | For block content L and S-NSSAI value length S, require k=L−1−S ≥1. Each remaining octet is one NSSRG value. | Send at most 16 per S-NSSAI. UE retains the first 16 and advances to the block end. Check configured set coverage and mapped identity independently. |
| P06 §9.11.3.87 | For NSAG content L and S-NSSAI list content J, finish the list, read one priority octet at 3+J, then take R=L−3−J. R=0 omits TAI. Otherwise require R=1+t and t=7..112. | Bind the priority width from j+1. Require complete unmapped S-NSSAIs of value size 1 or 4. Check configured membership, at most 32 entries and at most four entries with TAI. |
| P08 §9.11.3.108 | For information content L and S-NSSAI value length S, use R=L−1−S. R=0 omits the timer. R=3 selects exactly three delegated octets. | S in {1,2,4,5,8}. Require 1..16 entries. Figure .2 fixes the span. TS 24.301 §9.9.3.68 governs the delegated value. |
| P10 §9.11.4.39 | L=1 deletes by QRI without flags. For L>1 read flags. HEIPI adds two octets. PILPI adds a two-octet length B and B octets. With no extension the list follows flags immediately. | Note 2 requires one physical record if selected. B=2+k for k payload type octets. A spare transport discards the framed description, a spare format discards the record and a spare payload type discards only that value. |

For P06 and P08, reject every other remainder in the exact layout. No optional probe at zero, no recovery by treating a short selected child as absent. On send derive lengths from complete selected values and check the same bounds before publication.

<a id="nas-minimal"></a>
### 10.4 Binding the six forms · PROPOSED

Apply the [joint design](https://github.com/odango-chan/jiesheng-codec/pull/28) to new NAS declarations. Keep C1–C4, C6 and C10. C5, C7, C8, C9 and C11 are retired constructor IDs. The wire octet 0xC9 in the prefix table remains a message type.

- Select the entry with C4 using complete evidence. Carry direction and continuation into the scoped IE lookup. Incomplete keys, known exclusions and body failures never trigger a second choice. Emit only an authorized reverse key.
- Resolve each nested message as a typed edge. Return at the proved end. Index repeated fields by physical occurrence. Abort an enclosing value after a later failure without publishing any child or refunding its work.
- Authentication Request ABBA can preserve 00 00 under C3 and C1 with its message identity. The envelope payload can use its certified remainder. Both cases establish retention only.
- Use C10 only when the operation requires a separately contracted result. Check version, direction, exact extent, failure map, limits and rollback safety. Where required evidence is unavailable exclude the case. A legacy delegation label cannot supply that evidence.

<a id="nas-basis"></a>
### 10.5 Presence, boundaries and exit order · PROPOSED

Apply [the structural audit](https://github.com/odango-chan/jiesheng-codec/pull/28) at each use site. Preserve Presence in structured values. A projected C4 can return Absent without an empty branch. On Encode never confuse a supplied zero with an absent field. Keep semantic-only applicability outside wire selection.

- P01 uses the operation, counted filter end and established rule end on receive. On send use the permitted P/Q pattern from §10.3. No independent presence bit is introduced.
- P06 and P08 keep C3. Test the exact residual after the required fields. Zero selects absence. A valid nonzero case selects a mandatory complete child. An impossible size or a selected short body is an error. Check the derived total independently on send.
- P10 counts physical records before discard. Two complete records cannot satisfy a one-record rule by discarding one. For a separate cross-field assertion, specify its projection and owner. Finish the local tail before C2 checks. A later enclosing rejection still retracts the staged value while preserving the failure path and usage.

No legacy Presence node, Schema converter or new procedure input is required.

<a id="nas-closure"></a>
### 10.6 Parameter ownership in NAS · PROPOSED

Follow [the generic closure audit](https://github.com/odango-chan/jiesheng-codec/pull/28). Bind envelope and IE evidence in the correct namespace. The selected row identifies the framing rule. Establish a single checked end before a skip or body. Keep a declared remainder child on an explicit call edge. An authorized ignored suffix has no child and applies on receive only.

For First(1), resolve aliases before counting complete physical frames. On a mapped local fault retain the outer rank, retract the inner contribution, charge the authorized span and resume at its end. A later occurrence cannot fill the slot solely because the first was excluded. Strict and First(1) remain separate policies. Project only Keep values. A send permutation must cover each eligible occurrence identity once even when payloads are equal.

For the QoS Flow dual-zero example, the exit check supplies the rule and witness. Only the containing receive policy may handle that particular event. A missing dependency, shortage of budget, failed delegate contract or invalid outer extent propagates. No unrestricted predicate, resynchronization callback or legacy translator is an input to this profile.

<a id="quant-profile"></a>
### 10.7 Which facts must the NAS author supply? · PROPOSED

Use [the joint measurement](https://github.com/odango-chan/jiesheng-codec/pull/28) only for the named fragments. “Supply” includes an explicit reference to a versioned NAS profile rule. Reuse one binding at compatible use sites. Do not copy the same wire fact to each field.

| Scope | Derive after binding | Protocol evidence still required |
|---|---|---|
| REL | Generate the forward entry map and unique inverse on the selected rows. | Envelope precedence, key namespace and static direction, aliases, miss and canonical send policy. |
| ABBA | For an octet sequence constrained to SIZE(2..255), 254 sizes are legal. Measure the actual value and compare a supplied assertion. | LV, one-octet L counting V, alignment, retention and any required external interpretation. SIZE alone does not select LV. |
| P01 | Intersect operation-specific count ranges. The six permitted tail sets have 1+1+3+3+3+3=14 groups. Over counts 0–15 there are 158 structural (operation,count,tail) triples. | Carrier, traffic direction, operation relation, list end, one-octet P and Q group widths, masks and procedure restrictions. A Q-only input is invalid. |
| P06 | At J=2, absence plus 106 TAI lengths gives 107 local shapes. After priority, the checked residual determines absence or the single LV. | The enclosing end, fixed overhead, priority width, LV inclusion, range 7–112, membership and list bounds. |
| P08 | Five allowed S values and two timer states yield ten (S,L) pairs. Totals 5, 6 and 9 each admit both states for different S. Bind the actual child end first. | S domain, three-octet timer contract, exact end and interpretation. No guess from total size. |
| RX | After key resolution compute physical ordinal, slot shape and outgoing count. | Wire tag and mask, alias scope, First(1) versus Strict, local exclusions, canonical order and replay. Singleton syntax cannot select the receive policy. |

The exhaustive shape checks are independent of the sampled action totals. Use a receive decision only after its evidence is available. Measure an outgoing optional value from explicit presence, then verify the length. In particular a supplied zero is present. Keep application conditions and unresolved release decisions out of structural inference.

<a id="budget-profile"></a>
### 10.8 Optional tails under a limited budget · PROPOSED

Use the [joint audit and reconstruction](https://github.com/odango-chan/jiesheng-codec/blob/67138b7353591d27e8076cd2bbab7cfc6b03e8c3/docs/validation/nas/nas-schema-mapping.md#budget-audit) to separate protocol facts from accounting. Preserve the source of each choice. P01 checks the operation and count before deciding the allowed tail. P06 validates the receive extent before the length access. P08 selects the outgoing optional value by presence before checking its width. Never treat a present zero-length value as absent.

For P08 with S=1 and L=2 the residual is zero. The local receive branch omits the timer. In the illustrative scalar comparison, four units reach that result only on the eleven-form side. The six-form side needs six. No timer octet is read in either case. For ABBA with L=2 and two available octets, seven units reach the local result only on the six-form side. These thresholds are experiment inputs. They define no NAS limits, extra Schema options or automatic fallback. Keep the six-form proposal pending prefix review.

<a id="schedule-profile"></a>
### 10.9 Scope of physical specialization · PROPOSED

Use the [directional schedule audit](https://github.com/odango-chan/jiesheng-codec/blob/2e5f28aea481f1a0bf483cf2eede4cec301ea934/docs/validation/nas/nas-schema-mapping.md#schedule-nas) only after profile admission. For P01 the checked operation, count and complete tail shape must already be available. Map absent, P and PQ to the same independent slot identities. Reject Q alone at the original site. A failed P body prevents any observable Q decision.

P06 and P08 each have one optional tail. They offer no adjacent pair to combine. Specialize only the proven local shape and span operations. Keep an external TAI or timer interpretation at its own boundary when required. Never use sample length ranges as a replacement for the full carrier contract. The comparison supplies no new support for excluded paths.

<a id="storage-profile"></a>
### 10.10 Sharing across NAS uses · PROPOSED

Apply the [full inventory](https://github.com/odango-chan/jiesheng-codec/blob/472a4dbea6be4f1a636f8455585fe9f321e7992a/docs/validation/nas/nas-schema-mapping.md#storage-nas) before merging use sites. The six additional IE roots close a source inventory, without enabling standalone operations. Keep the protected wrapper distinct from message codes. Keep the decoder-only collection outside the wire schedule.

| Witness | Reusable material | Must remain distinct |
|---|---|---|
| ABBA | Checked bounded value body | Authentication Request LV and the two TLV sites, direction, actual tag and length origin |
| PLMN | One verified digit layout and group contract | Actual three-octet region, consuming occurrence and delegate settlement |
| Message type #4 | Identical literal data only after type checking | Nas5gmmMessageType and NasMessageType, legal keys and dispatch provenance |
| Service-level AA | Checked common child definitions | Caller direction, mask, pairing and absence rules |

A type with continuous coordinates still needs its conditions and any required delegated interpretation. Missing evidence keeps bindings distinct or excludes the unproven operation. No version or Schema snapshot change is implied.

<a id="residual-profile"></a>
### 10.11 Binding compiled rules at NAS uses · PROPOSED

Use the [Registry v8 evidence](https://github.com/odango-chan/jiesheng-codec/blob/ce0af510a2cd0e515742feb6c03f92ed1e95f477/docs/validation/nas/nas-schema-mapping.md#residual-nas) to distinguish complete checks from decisions that precede consumption. Record which fact is available at the actual site in each operation.

| Witness | Check after binding | Invalid shortcut |
|---|---|---|
| Registration Request, requested T3512 | The four prerequisite combinations and two target states give five accepted states. With both prerequisites present the timer can still be absent. | Inferring the timer from both prerequisites or bypassing IE recognition |
| IP header compression | Both additional parameters absent or both present satisfy the relation. Require separate evidence to enter the block on receive. | Reading the first optional field because the pair is consistent |
| N3QAI | Preserve the unknown alternative #18 and check its policy independently. | Rejecting every key without a named match |
| ePCO | Bind the protocol option length width to one octet. Select the container width for 0023 using communication direction. Check remaining bytes at each occurrence. | Sharing one container width across directions or accepting a truncated length |
| Multiple payloads | Keep the explicit entry call until its optional IE extent and child exit are justified. | Dropping the child because the parent field order matches |

Keep metadata queryable outside structural evaluation. Preserve unresolved boundaries, per-use charges, first failure and source paths. No candidate table grants additional support or changes the pinned Schema.

<a id="availability-profile"></a>
### 10.12 Condition availability at NAS sites · PROPOSED

Use [the binding and block inventory](https://github.com/odango-chan/jiesheng-codec/blob/a338fabeb38e0b115931f9d6f6705a8b22eb42e5/docs/validation/nas/nas-schema-mapping.md#availability-nas). Record the producer, controlling evidence and effective instance before enabling a predicate. Separate source relations from structural authority. The following examples refine the review cases in §10.11.

| Site | Evidence and action | Negative control |
|---|---|---|
| ReceivedMbsInformation | With address existence set, type 0 selects source and destination IPv4, mask 5. Type 1 gives IPv6, mask 10. The low bit is the first bound target. | Executing all four fields when the block is entered |
| ProtocolDescriptionEntry | At length 1 the flags field is absent. The presence test stops before reading either child bit. For a present flags field publish its bits only after the octet succeeds. | Treating a truncated required flags octet as absence |
| SUCI and SOR | Import supi_format from the selected mobile identity. Forward ap through the selected SOR update to its list. | Looking for any matching type in a previous element |
| PayloadContainer | A committed type 10 selects event notification and 15 selects multiple payloads. Apply the remaining branch only to a known admissible key. | Using an ignored, missing or pending type as a default discriminator |
| QoS flow | The parameter identifier selects the member. Apply the [UE sending restriction](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) to 07H. Downlink 01H still selects 5QI. | Making every downlink parameter carry EPS bearer identity |

**Open tail cases.** For [IPHC](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085) test value lengths 3, 4, 5 and 255 octets separately. At 4, type-only and explicitly empty container can collapse to the same wire image. Preserve the open interpretation until the domain and projection are settled. For [ECS](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105) test no remainder, both flags clear, either flag alone, both set and truncated selected contents. Do not decide the optional indicator from the presence of its still unread children. Resolve the enclosing address policy before testing the tail. These are review cases, not runtime results.

<a id="cycles-profile"></a>
### 10.13 Resolving forward dependencies in NAS · proposed

Apply the [full conditional audit](https://github.com/odango-chan/jiesheng-codec/blob/bd7fd891005d618f89eeb27c12ee4b42a82569ed/docs/validation/nas/nas-schema-mapping.md#cycles-nas) at each use site. Its Decode projection has 7 candidate cyclic components. Encode adds 22 through measurement. Zero residual cycles assumes independent evidence. Review the [proof obligations](https://github.com/odango-chan/jiesheng-codec/blob/bd7fd891005d618f89eeb27c12ee4b42a82569ed/docs/verification/formal/formal-verification.md#cycles-proof) before admitting each operation. Keep the original Registry available for comparison.

| Site | Evidence and proposed behavior | Counterexample |
|---|---|---|
| IPHC, 4 TLVs | Use the [value extent](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082) after the 3 fixed octets. Preserve a type at length 4 with no following bytes. The [container note](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085) supports container ⇒ type. Strict origination of the type-only shape needs profile evidence. | Do not consume the next IE or invent a present empty field. |
| ECS, independent root | Follow the [table](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105) for low address bits, retaining the [figure conflict](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1102). Resolve spare and unspecified cases first. Require a proven end of address and spatial data. Only then read an optional indicator. Preserve 00 and guard methods and list by bits 1 and 2. | An unknown spatial extent cannot authorize a scan. A missing selected child is a truncation. |
| Payload, 4 carriers | Import the effective key. Mandatory #5 precedes #7 in both transports. For [registration](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=790) #34/#35 and [control plane](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=832) #9/#10, sending the container requires the type. In these optional pairs bind the network to follow [§7.6.2–3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777). Retain the first permitted occurrence. | A late ignored 8- cannot select a previously framed 7B. No effective key means no typed branch. |
| QoS flow parameter | [Identifier](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063) selects the value. Apply [07H](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) exclusion to mobile-originated 5GSM sends. Keep the relationship necessary only. Unsupported identifiers discard the parameter on receive. | A downlink 01H needs no EPS bearer identity. The send prohibition alone specifies no receive action. |

For optional payload pairs, [TS 24.007 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116) precludes a missing conditional IE diagnosis solely from an absent O field. Record an unsupported typed interpretation if a bounded payload has no retained key. Separate [reserved codes](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=960) 0, 13 and 14 from the raw complement. For Control Plane Service Request guard the C session ID and O additional information separately. Type 8 requires the former. Type 7 allows the latter. Recheck the converse before excluding other values. Do not recover a key from procedure state.

For Encode, measure the supplied child shape independently before prefix checks. A failed measurement cannot enable its own branch. Compare all changes against the prior directional domains. This proposal leaves the vendored Schema unchanged.

<a id="presence-profile"></a>
### 10.14 Presence at message and inner sites · PROPOSED

Use TS 24.501 V19.6.2 [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1), [§7.6](https://itecspec.com/3gpp/rel-19/24.501/s/7.6), [§7.7](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) and [TS 24.007 V19.5.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116). The [full audit](https://github.com/odango-chan/jiesheng-codec/blob/8e094f54d0ee31ab43975d535342fa2776100d25/docs/validation/nas/nas-schema-mapping.md#presence-nas) covers 201 inner bindings and 30 message items. The latter are 27 O and 3 C. No M target occurs in this subset. A mandatory selector can still be an operand.

1. Preserve a raw span before applying §§7.1–7.8 in order. A missing M is a mandatory error. For non-CR unknown tags both sides ignore. For non-CR disorder or excess duplicates the UE ignores and the network should follow. Never rescue an earlier ignored item by using its value. Malformed O is treated as absent. If safe containment fails, apply the applicable higher-priority framing rule.
2. O alone cannot create a presence diagnosis. Split 24 BOTH bindings from receiving policy. C has independent positive and negative static evidence. For PDU session ID, require effective types 1/8 in either NAS transport or 8 in control-plane service request to trigger the positive check. The reverse remains unresolved. A diagnosed conditional error or malformed C invokes §7.7.2. The UE ignores the message and returns STATUS cause 100. The network can attempt processing or ignore and should return STATUS in the latter case. Report the diagnosis to the procedure. The Codec sends nothing.
3. Keep the smallest authorized recovery scope. Discard an unsupported N3QAI parameter (§9.11.4.36). Ignore a CMCI rule with spare criterion (§9.11.3.51). Ignore a CAG-ID item with SVII set (§9.11.3.86). Retain raw SUPI codes 4–7 and select IMSI on receipt (§9.11.3.4). Do not make every unassigned code an error or a default.
4. Correct the ordinary re-attempt guard for timerless causes 50/51/57/58/61 (§6.4.1.4.1). Recover eligible modification congestion timers at 26/67/69 (§6.4.2.4.1–2). Require downlink routing for 3/11/12. At type 7 keep AMF omission and LMF inclusion in the procedure (§5.4.5.3.2 k). These distinctions do not require a public Context.

The [proof plan](https://github.com/odango-chan/jiesheng-codec/blob/8e094f54d0ee31ab43975d535342fa2776100d25/docs/verification/formal/formal-verification.md#presence-proof) separates membership from recovery. Preserve the pinned registry. Source corrections require a separate review.

<a id="joint-profile"></a>
### 10.15 Joint presence and carrier specialization · PROPOSED

Use the [joint audit](https://github.com/odango-chan/jiesheng-codec/blob/5ae4a1360ef751beea00702c5af9c9cc236adec9/docs/validation/nas/nas-schema-mapping.md#joint-nas) and [proof plan](https://github.com/odango-chan/jiesheng-codec/blob/5ae4a1360ef751beea00702c5af9c9cc236adec9/docs/verification/formal/formal-verification.md#joint-proof) at the linked revision. The audit follows 231 bindings to 710 paths. Its 11 edits change 13 bindings. These are review candidates against an unchanged snapshot. Keep the earlier clause decisions and distinguish a procedure slice from an exhaustive protocol domain.

**Profile decisions**

* Resolve identity and direction at the carrier. A fixed GUTI does not enter SUCI. An acknowledgement does not enter SOR update data. Check a positive enclosing count before entering a repeated child. Keep a zero-count selected wrapper distinct from an absent alternative.
* Couple 11 and 12 under [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13). Bind rule count to the selected list and bound each item by the rule. Return after the last item. Check the remaining 0/1/2 octets by operation. For operation 4 with count 0 and length 2 the next octet is precedence. A child that consumes to rule end cannot meet this contract. Keep the separate delay-budget boundary open.
* For 14 use the identifier to choose the parameter. Apply the UE restriction independently under [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12). For 76 the uplink suggested identifier fixes the 9-octet IPv6 case. Check the SI6LLA bit even when the suffix is absent under [§9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10). Keep the reusable downlink type.
* Under 2 and 92 authorize each leaf by its own evidence. Keep the type-only length 4 and the explicit zero indicator as bounded receive candidates. In 18 interpret fallback before dispatch. In 28 update the SD predicate and the inconsistent length summary together. At length 5 the SST, SD and mapped SST occupy 1 + 3 + 1 octets.
* Check 97 with its timer exclusion. Check 98 with 99 and 100. Under [§8.3.8.2A](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2a) and [§8.3.8.4](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.4) the restored congestion branch for causes 67/69 still excludes ordinary re-attempt. Cause 26 adds neither indicator. For 114 type 7 allows two structural shapes. Require the endpoint-specific decision at the procedure layer.

**Admission.** Of 64 blocks, 9 multi-target blocks can share an evaluation. Keep 7 multi-target blocks split. At 72.5 the unassigned-tag path remains a receive disposition. No path in the two endpoint models loses its final witness. This result cannot authorize deletion of alternatives. Before migration regenerate the binding, layout and scheduling evidence. Repeat the direction-specific comparison on bounded byte vectors. Keep field numbers stable and leave the whole-design gate open.

<a id="extent-profile"></a>
### 10.16 Value limits, child cuts and optional choices · PROPOSED

Use the [432-record audit](https://github.com/odango-chan/jiesheng-codec/blob/687276cbe6821b9da656c9ea38d770bb0d997612/docs/validation/nas/nas-schema-mapping.md#extent-nas) and [verification plan](https://github.com/odango-chan/jiesheng-codec/blob/687276cbe6821b9da656c9ea38d770bb0d997612/docs/verification/formal/formal-verification.md#extent-proof). Keep source bounds, wire capacity, strict typed shapes and receive recovery as distinct facts. Apply [TS 24.007 V19.5.0 §11.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=103) to the negotiated framing. The following decisions refer to TS 24.501 V19.6.2. Preserve the pinned input and field numbers.

#### Framing decisions

* In [§8.3.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1), [§8.3.17.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.17.1) and [§8.3.18.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.18.1) cap LV-E values at 65535 and LV-E totals at 65537. Compare limits after removing only the actual header. Retain the table discrepancy for review.
* For [§8.2.34.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) and [§9.11.3.89](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89), keep Relay Key Request framing open. The table says LV. The Type 6 definition has two length octets. Under LV-E a total of 22 leaves only the fixed prefix. Require a ruling on format and the minimum identity body. Reject unresolved admission for this use. Do not guess from packet bytes.
* Intersect [§8.2.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.6.1) and [§9.11.3.31B](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.31b) for Requested mapped NSSAI. Require a complete LV with SST and optional SD. Value length 1 is insufficient. Proposed range 2–40 still needs the list shape check.
* Apply [§9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) to Ciphering key data. Preserve the value ceiling of 2672 and the set limit of 16. For [§9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) cap the exact concatenation at 32 × 256 = 8192. Validate every selected criterion before consuming the optional category.

#### Decisions inside a value

1. Under [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) first check the six-bit identifier length against the device remainder. An empty connection region requests suspension. Only a positive region enters the session-type CHOICE. Check both range lists against a common budget.
2. Under [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) declare the missing N3QAI parameter count width as 8 bits. Its offset follows the counted QFIs. Under [§9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) the report count is positive on send and at most 254 given the carrier. On receipt a zero count invokes the specified IE ignore.
3. Resolve EPCO width by direction and identifier before reading the LI. In [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) recognize the A− parameter as a shared octet. Preserve the low nibble. A logical 0A cannot be compared directly to an unclassified wire octet.
4. For [§9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) the total lengths 5, 6 and 9 permit two decompositions each. Read the embedded length before assigning the optional timer. For [§9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) apply both the stated maximum of 16 and the capacity limit of 12 minimum entries in a 255-byte value. For [§9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) the 16 maximum entries fit exactly.
5. Preserve the local suffix rules of [§9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86). Confirm the first list endpoint independently. Keep the enhanced-only case open. Stop an unsupported geographical description at the responsible contract. Never infer its end from the next sibling's apparent tag.

Derive a guard only where the parent entry, selected arm, return proof and failure order are established. The finite ledger ranks review candidates. It does not change conformance status or enable production code.

<a id="rebuild-profile"></a>
### 10.17 Retained NAS declarations and reconstruction · PROPOSED

The [source experiment](https://github.com/odango-chan/jiesheng-codec/blob/d05cf514873db3e1fc5ca9baaa143103d46cc33f/docs/validation/nas/nas-schema-mapping.md#rebuild-nas) holds message types, options, enum domains, occurrence bindings and field numbers fixed. It varies the supplied bodies of layout, length and count relations. A keeps 833 explicit bodies. B keeps 757 after conservative comparison. C keeps 653 including partial declarations. Keep all rule identities and the origin of each logical step. The public NAS shape and pinned registry remain unchanged.

* Begin with the 76 exact reconstructions in B. Retain the E45 read link and L17/L18 named DNN targets. In LADN Information a following TAI region is outside the DNN measure. A valid scalar does not establish a valid cut.
* For broader review keep C10 at minimum 1. Preserve the operation cases of QoS and EPS counts. Keep direction-dependent widths, independent container ends and the placement of optional tails. Never promote E113 or E114 from HOLD because reconstruction succeeded.
* Prefer full layouts over numeric replacements. Restoring 84 such layouts still leaves 653 explicit bodies and 527 steps. A field insertion must trigger a fresh use-site check. Require a named declaration when a default ceases to be unique.

The comparison fixes the candidate P01 policy and the same accounting rules across all forms. Require [RB-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/d05cf514873db3e1fc5ca9baaa143103d46cc33f/docs/verification/formal/formal-verification.md#rebuild-proof) before claiming general equivalence. Repeat the comparison on both sides of each protocol correction. Preserve the intended domain difference separately from reconstruction differences. This review grants no new receive or transmit permission.

<a id="syntax-profile"></a>
### 10.18 Authoring and Profile responsibility · PROPOSED

Use the [653-rule classification](https://github.com/odango-chan/jiesheng-codec/blob/6b9cfd41475fcf1092c37a0172d828e300ae36ee/docs/validation/nas/nas-schema-mapping.md#syntax-nas) with the [complete PB examples](https://github.com/odango-chan/jiesheng-codec/blob/6b9cfd41475fcf1092c37a0172d828e300ae36ee/docs/validation/nas/nas-schema-mapping.md#syntax-pb). The examples preserve the original field types, numbers and real oneof groups. The proposed option package is illustrative. It needs the shared Profile, typed references and a matching expansion revision. The pinned source stays authoritative.

| Use | Binding that must survive |
|---|---|
| Authentication Request and ABBA | Preserve the two half octets and mandatory LV limit. Retain the external value domain. A process condition never supplies bytes. |
| Registration Request | Payload and type stay optional. Check the send implication separately from ordering, effective type and receive recovery. |
| Registration Reject | Keep primary identifiers 0x1D and 0x1E distinct from legacy 0x3B and 0x3C. Alias matching never replaces the primary field condition. |
| QoS Rule | Keep the two selected lists distinct. Operations 2 and 6 omit both. Preserve the separate count and tail policy. |
| EPCO | Keep the marker, direction-dependent indicator and explicit unknown member. Preserve the extension bit and spare region. |
| NSAG and LADN | Preserve the bounded list return. The DNN measure excludes the following TAI region. |
| ECS | Retain the table-based nibble mapping and the recorded conflict. Address selection gives no permission to enter the indicator tail. |

Of 278 executable IDs, 82 have a value-level representation, 11 use explicit default choices and 185 still need wire or policy facts. Preserve the separate 114 handoffs, 258 procedure records and 3 unresolved cases. Keep the earlier 11 correction candidates visible during migration. Compare both revisions separately under [SY-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/6b9cfd41475fcf1092c37a0172d828e300ae36ee/docs/verification/formal/formal-verification.md#syntax-proof). No source change or additional support domain is authorized.

<a id="inherit-profile"></a>
### 10.19 Inheritance, flat headers and explicit exceptions · PROPOSED

Use the [complete occurrence study](https://github.com/odango-chan/jiesheng-codec/blob/81e7583f8ad7ce3009f89f9eb8aacb35f50c8f63/docs/validation/nas/nas-schema-mapping.md#inherit-nas) and [compiled example](https://github.com/odango-chan/jiesheng-codec/blob/81e7583f8ad7ce3009f89f9eb8aacb35f50c8f63/docs/validation/nas/nas-schema-mapping.md#inherit-pb). Select a prefix on the message. MM supplies the first four plain mobility fields. SM supplies the first four session fields. PROTECTED ends at the sequence number. Preserve the MAC and sequence number as ordinary host fields. The protected payload has its own envelope rule. Keep additional spare halves outside the selected prefix local. PduSessionModificationRequest retains four explicit multiplicity suppressions.

Inherit value endpoints only on direct IE references. Keep each carrier and identifier visible. Of 427 occurrences, 378 match the type, 46 narrow the interval and 3 report a larger maximum. ABBA inherits both endpoints across LV and TLV. EAP retains the lower bound 5 on RelayAuthenticationRequest and at the other 21 sites the upper bound 1500. The following declarations belong to separate messages in the compiled trial.

```protobuf
Abba abba = 7 [(NAS.M) = { form: LV }];
optional Abba abba = 8 [(NAS.O) = { form: TLV iei: 0x38 }];
```

A separate carrier check finds four conflicts. PduSessionEstablishmentAccept and both ServiceLevelAuthentication messages report 65536 against the LV-E capacity 65535. RelayKeyRequest matches its type but the LV capacity is 255. Preserve the recorded format dispute and restriction. Do not infer a second length octet or enable a wider sending domain. The compact source preserves existing decisions, including the outstanding condition revisions. Keep [IH-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/81e7583f8ad7ce3009f89f9eb8aacb35f50c8f63/docs/verification/formal/formal-verification.md#inherit-proof) open for the general compiler and runtime.

<a id="surface-profile"></a>
### 10.20 PB authoring recommendation · PROPOSED

Use [aggregate A](https://github.com/odango-chan/jiesheng-codec/blob/47bb7c02aa9fc13162dac664f07eaac09d906c33/docs/design/schema/language-design.md#surface-author) as the review candidate. The [full comparison](https://github.com/odango-chan/jiesheng-codec/blob/47bb7c02aa9fc13162dac664f07eaac09d906c33/docs/validation/nas/nas-schema-mapping.md#surface-nas) holds Registry v8, prefix selection, type bounds and site overrides fixed. In [AuthenticationRequest](https://github.com/odango-chan/jiesheng-codec/blob/47bb7c02aa9fc13162dac664f07eaac09d906c33/docs/validation/nas/nas-schema-mapping.md#surface-pb), keep these two bindings.

```protobuf
Abba abba = 7 [(NAS.M) = { form: LV }];
optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
```

Preserve the field number separately from the IEI. Keep the explicit EAP ceiling. A prefix changes no public field. A single aggregate exposes duplicate form properties to the tested compiler. Forbid conflicting option assignments even across paths. Require an identifier for tagged forms and forbid one on LV. Keep transmission obligations and receive actions independent of PB optionality.

Field 2 of FiveGsRegistrationType keeps its name `for`. Use a typed Python accessor. No change to storage, numbering or protocol bits is implied. The reserved enum value 1 in the cross-language transport test remains outside the positive NAS evidence. Review policy strings, extension consumers and provenance before migration. Keep the four inherited capacity conflicts open. Track [PB-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/47bb7c02aa9fc13162dac664f07eaac09d906c33/docs/verification/formal/formal-verification.md#surface-proof) independently of toolchain success.

<a id="bit-profile"></a>
### 10.21 Static bit coordinates · PROPOSED

Apply the [allocation contract](https://github.com/odango-chan/jiesheng-codec/blob/d092f3d2b4197b920a160f73a7d8827de316592b/docs/design/schema/encoding-rules.md#bit-encoding) only to verified local owners. The [full census](https://github.com/odango-chan/jiesheng-codec/blob/d092f3d2b4197b920a160f73a7d8827de316592b/docs/validation/nas/nas-schema-mapping.md#bit-nas) recommends the aggregate syntax with opt-in PACK for 55 records. Keep the default off. Preserve the fixed regions, selector bindings, field numbers and explicit enum carriers. The following is the value declaration for the key set identifier. Its original IE metadata stays in the module.

```protobuf
message NasKeySetIdentifier {
  option (NAS.PACK) = LOW;
  uint32 nas_key_set_identifier = 1 [(NAS.F) = { bits: 3 }];
  bool tsc = 2;
}
```

The identifier occupies bits 1 through 3, TSC occupies bit 4. The enclosing V occurrence still determines which half of the carrier holds the value. Neither direction-specific applicability nor a spare nibble follows from allocation. An omitted optional slot does not move the next flag. At an explicit anchor the effective MSB must be resolved before binding an occurrence. Keep the 13 unanchored widths under their existing layout rules.

Retain [overlapping alternatives](https://github.com/odango-chan/jiesheng-codec/blob/d092f3d2b4197b920a160f73a7d8827de316592b/docs/validation/nas/nas-schema-mapping.md#bit-carriers) under their effective guards. Recheck aliases, reserved values and parent limits whenever the field sequence changes. Keep [BT-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/d092f3d2b4197b920a160f73a7d8827de316592b/docs/verification/formal/formal-verification.md#bit-proof) open beyond the tested snapshot. No snapshot edit or production implementation is authorized.

<a id="scalar-profile"></a>
### 10.22 Public wire parameters and role evidence · PROPOSED

Use [U](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/design/schema/language-design.md#scalar-author) on a reviewed version of the NAS module. For the packed key set in §10.21 the field becomes `uint32 nas_key_set_identifier = 1 [(BITS) = 3];`. Keep `bool tsc = 2;` and the outer mandatory V unchanged. Use WIRE when a local anchor or bound is also required. Keep the frame, IEI and overrides in one M, O or C aggregate. Keep F for remaining links and profile overrides. A numeric range gives no physical width.

Only the [audited snapshot](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/validation/nas/nas-schema-mapping.md#scalar-nas) supports the 108 packed Boolean O omissions and 10 conditional message C omissions measured here. Require [admission](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/design/schema/compilation-design.md#ld-scalar) using native optional labels, PACK state and the complete reverse target index. Keep nonempty roles. Restore explicit C while revising the ECS indicator relation. Preserve reserved values, absence, explicit false, empty children, conditional direction and local recovery. A spare tail can be shorter than its capacity. Never impose SIZE from its maximum span.

The [finite runs](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/validation/nas/nas-schema-mapping.md#scalar-tests) preserve the tested field API, effective metadata and observed local boundaries. Keep [SC-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/verification/formal/formal-verification.md#scalar-proof) open. Recheck all affected paths before changing the version. This profile change leaves the pinned Schema intact.

<a id="rel-profile"></a>
### 10.23 Scoped selector and rule association profile · PROPOSED

Use [V](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/design/schema/language-design.md#rel-author) over the reviewed U baseline when the exact Registry and target inventory travel with the module. The [audit](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/validation/nas/nas-schema-mapping.md#rel-nas) changes 335 of 456 F fields. Keep M/C/O policy unchanged. Never activate inference by package name alone.

For QosFlowParameter read the sibling identifier once. Keep codes `0x02` and `0x03` distinct although both use QosFlowBitRate. Preserve the separate direction check for `0x07`. For PacketFilterComponent retain the wire type octet as the key source. For Non3gppDevice bind the active ancestor. For N3qaiParameter retain the 15 conditional bindings and the unmatched arm. A reserved code can still select an ignore action before publication.

Under [admission](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/design/schema/compilation-design.md#ld-rel), retain the singular Tmgi layout, delegation targets and the 5 missing sibling aliases. Keep the QoS Rule list path and operation-dependent zero cases. Require a resolved diff when any source changes. The [finite checks](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/validation/nas/nas-schema-mapping.md#rel-tests) support structural migration only. [RL-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/verification/formal/formal-verification.md#rel-proof) remain open.

## 11. Source → generic plan → Rust design → formal assurance

Each NAS-specific row should reference stable source identifiers rather than invent a competing catalogue:

| Layer | NAS-specific evidence | Generic design owner | Formal obligation / Rust mapping |
|---|---|---|---|
| Source | pinned .proto, typed options, Registry rule ID, message.field_path, TS clause | Language Design / source contract | Source identity/provenance preservation |
| Descriptor | FileDescriptorSet option payloads and field/oneof identities | Compilation Design | T0: loss-preserving Descriptor ingestion and Load |
| Normalized IR | profile-specific framing/selector/presence inputs lowered to generic nodes | Grammar + Semantic Contracts | T0/T1; Rust source-model and IR normalization |
| ProfilePlan | resolved profile identity, ordered/bounded plan, support manifest | Semantic Contracts | T0/T1/T3/T4; immutable Plan construction |
| Encode | NAS transmit-domain constraints, exact output extent and reserved-bit policy | EncSpec and generic constructor contracts | T6; Rust encoder transaction and bit ownership |
| Decode | NAS receive-domain mappings, exact consumed extent and retention policy | DecSpec and generic constructor contracts | T5; Rust bounded reader and typed value mapping |
| Rejection/resources | unsupported/incomplete rule, ambiguous mapping, overlength, truncation, budget | Reject / Resource contracts | T1/T8; Rust errors, checked arithmetic, limits and termination |
| Profile conformance | TS clause + source occurrence + independent vector | NAS validation | Per-profile instance evidence; not a new whole-engine proof |

Use the existing [Formal Traceability Ledger](../../verification/formal/traceability/TRACEABILITY.md) as the only cross-artifact index. A new NAS message using already-supported constructs needs profile-conformance evidence, not a new proof of the generic engine. A new or changed generic construct creates generic proof obligations. This profile does not claim T0–T8 have been discharged.

## 12. Encode/Decode witnesses and acceptance work

For every wire-affecting profile mapping, the NAS evidence set must include:
- exact source field/rule/option ID and normative clause/version;
- positive wire vectors independently derived from the standard;
- negative vectors for truncation, overlength, unknown selector, invalid reserved value and conflicting object representation;
- boundary witnesses for parent/child lengths, IEI aliases, bit masks, and nested/repeated extents;
- separate expected Encode bytes and Decode value/consumption/retention outcomes;
- profile-specific unsupported/incomplete dispositions;
- stable links to generic semantic definitions, Rust design symbols when they exist, test IDs and CI runs.

The current mapping and synthetic cursor checks are audit evidence, not production Codec runtime tests. Preserve `Verified`, `Defective`, `Unresolved`, `Direct`, `Normalize`, `Delegate`, `Generic gap` and `Unsupported` as separate dimensions; an empty review field is not a pass.

<a id="nas-failure"></a>

### 12.1 NAS-R08 · Authentication Request failure contract · PROPOSED

[Table 8.2.1.1.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=781) assigns mandatory LV framing to ABBA. [Field 7](../../../examples/NAS/schema/nas_5gmm.proto#L147-L158) has a one-octet length and [2–255 value octets](../../../examples/NAS/schema/nas_5gmm_ies.proto#L2755-L2774). No inner security interpretation is needed. Assume the preceding four octets have been handled, with no pre-read of L. Count bits from zero. Vary only the admitted input-octet limit, with all other limits sufficient.

| Input (hex) | Limit | Decode observation | Charged input octets |
|---|---:|---|---:|
| `7E 00 56 0D 01 00` | 4 | `ResourceExhausted` at bit 32 before L | 4 |
| `7E 00 56 0D 01 00` | 5 | `InvalidLength` at bit 32 after L | 5 |
| `7E 00 56 0D` | 4 | `TruncatedInput` at bit 32 before any charge for L | 4 |
| `7E 00 56 0D 03 00 00` | 5 | `TruncatedInput` at bit 56 before V | 5 |
| `7E 00 56 0D 02 00 00` | 7 | Success at bit 56 | 7 |

The malformed request must never succeed. Its exact diagnosis depends on the affordable prefix. All failures discard staged header values and return no committed end. Keep the indexed field path, failure position and incurred charges. The error category is a Codec observation. Any higher-layer NAS response is a separate obligation. See [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) for AR-X and the generic proof plan.

## 13. Open items and exit criteria

The Profile is not ready to be frozen. At minimum, close:
1. all 833 rule dispositions and 669 message field occurrences with independently reviewed mapping status;
2. all 28 nested delegation traces and standalone boundaries, including the exact 113 delegated structure byte boundaries and owner/preservation contracts;
3. [NAS-R06](#nas-support) admission for each version and operation, exclusion witnesses and evidence for unaffected paths,
4. the 258 SEMANTIC_ONLY conditions' metadata boundary and the separate wire-executable conditions;
5. the eight TV boundary conflicts, CE-18 SD guard and P09 uplink predicate;
6. SI6LLA direction, width and tail-boundary evidence;
7. NAS-R04 case minima, count-delimited lists, P01 equivalence and procedure-specific suffix restrictions,
8. review of the Extended LADN n+1 decision, the P05 unprefixed receive split and remaining Placement cases;
9. independent Encode/Decode positive, malformed and boundary vectors;
10. NAS-R02/R03 shared masks, pairing direction, list classification and both value branches for each directional key, with [SC-01–13 in #28](https://github.com/odango-chan/jiesheng-codec/pull/28),
11. NAS-R05 request roles, duplicate handling, local and UE-wide identity counts and receiver actions,
12. [NAS-R07](#nas-values) role and presence evidence for length and count targets, including the [device identifier](../../../examples/NAS/schema/nas_5gsm_ies.proto#L3226-L3246) whose wire provenance and derivation need a joint binding,
13. [NAS-R08](#nas-failure) independent first-fault, accounting and failure-atomicity witnesses for each claimed operation,
14. an independent cross-document and protocol-clause review.

Completing this document does not authorize Schema snapshot edits, generic semantic freeze, Rust production implementation, formal-proof completion, merge to main, release or tagging. Any source Schema correction must be proposed and reviewed separately.

## Appendix A. Evidence pointers

- [NAS framing facts](../../validation/nas/nas-framing.md)
- [NAS mapping ledger](../../validation/nas/nas-schema-mapping.md)
- [SEMANTIC_ONLY audit](../../validation/nas/semantic-only-condition-audit.md)
- [INCOMPLETE impact audit](../../validation/nas/incomplete-rule-impact-audit.md)
- [Delegated Structure inventory](../../validation/nas/delegated-structure-inventory.md)
- [Placement vectors](../../validation/nas/placement-vectors.json)
- [Formal traceability ledger](../../verification/formal/traceability/TRACEABILITY.md)
