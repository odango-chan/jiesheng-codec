# NAS INCOMPLETE Rule Impact Audit — Registry v8

**Status.** Three `INCOMPLETE` rules mapped. [§7](#support-cases) separates whole-scope Load rejection from branch-local selection in an explicitly restricted contract. No runtime support is certified.

## 1. Pinned baseline

- Source: `odango-chan/ca-schemas` commit `73b5a7cba27c92217933cec87d414cf408812888`
- Vendored Schema: 2.4.0
- Registry: v8, 833 rules
- Local source files: `examples/NAS/schema/nas_rules.proto`, `nas_5gsm.proto`, `nas_5gsm_ies.proto`, `nas_5gmm.proto`, `nas_5gmm_ies.proto`
- The three IDs below are the only Registry v8 rules with `readiness=INCOMPLETE`.

## 2. Impact summary

| Rule | Classification | Exact affected path | Practical impact |
|---|---|---|---|
| `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` | Known wire-boundary gap | `PduSessionModificationRequest.non_3gpp_delay_budget.delay_budgets[].packet_filters` | Only the PFPI=1 packet-filter branch is incomplete. The current source rule fails closed for this branch. Other fields in the IE, including the counted QFI list, are not made incomplete by this rule. |
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | Extension handling | `QosRule.packet_filters.packet_filters[].components[]` and the delay-budget filter path | A missing component width prevents individual extraction. See §3.2 for the separate bounded-tail proposal. |
| `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` | Deterministic static length mapping identified; source Registry update pending | `RegistrationAccept.sor_transparent_container.update_data.additional_parameters.sor_snpn_si_ls` → localized SNPN/GIN info list → `SorSnpnInfo.location_assistance_information.geographical_area_descriptions.descriptions[].shape_description` | Only the nested geographical-area-description branch is affected. TS 24.501's non-specific reference resolves TS 23.032 to V19.0.0 in Release 19; its type table yields a deterministic fixed/formula length from the first octet. The vendored Registry still marks the rule INCOMPLETE until this mapping and tests are integrated. |

## 3. Rule-by-rule findings

### 3.1 `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`

**Normative source:** 3GPP TS 24.501 V19.6.2 §9.11.4.37, table 9.11.4.37.1 and figure 9.11.4.37.2.

**Message/IE occurrence:**

- Message: `PduSessionModificationRequest` (5GSM message type `0xC9`).
- Field: `non_3gpp_delay_budget`, IEI `0x73`, TS 24.501 §8.3.7.16.
- Nested value: `Non3gppDelayBudget.delay_budgets[]`.
- Incomplete nested field: `Non3gppDelayBudgetEntry.packet_filters`, selected by the packet-filter-present indicator (PFPI).

The entry has a fixed two-octet delay value and a flag octet. The QFI branch has an explicit QFI count and is therefore independently bounded. The packet-filter branch reuses `PacketFilterList`, but neither that wrapper nor each delay-budget entry carries a packet-filter count or a per-entry length.

When more than one delay-budget entry is concatenated, the end of the packet-filter list in one entry cannot be distinguished from the beginning of the next entry. The source records this as `C-NON-3GPP-DELAY-BUDGET-PF-LIST-BOUNDARY`.

The gap is local to PFPI=1. Its presence in the required closure blocks the whole Load request. Under an admitted exclusion stop at the flag. Never use the outer IE end as a filter-list endpoint.

The source-side probe record includes a vector with valid outer lengths and PFPI=1 that is rejected as `INCOMPLETE_RULE` by the 108-rule 0xC9 subset. This is evidence of the declared fail-closed behavior, not proof of a complete production Codec.

### 3.2 `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`

**Normative source:** 3GPP TS 24.501 V19.6.2 §9.11.4.13, table 9.11.4.13.1.

**Schema path:**

`RequestedQosRules.qos_rules[] → QosRule.packet_filters → PacketFilterList.packet_filters[] → PacketFilter.components[] → PacketFilterComponent.unknown`.

The `RequestedQosRules` IE occurs in:

- `PduSessionModificationRequest.requested_qos_rules` (IEI `0x7A`, §8.3.7.7);
- `PduSessionEstablishmentAccept.authorized_qos_rules` (mandatory LV-E, §8.3.2.1.1);
- `PduSessionModificationCommand.authorized_qos_rules` (IEI `0x7A`, §8.3.9.6).

The same `PacketFilterList` type is also referenced by `Non3gppDelayBudgetEntry.packet_filters`.

The type octet identifies the component format. For a component type not modelled by this Schema, its value width cannot be derived from the current typed component table. This is explicitly recorded as a forward-compatibility boundary, not a known 0xC9 protocol requirement.

**Boundary distinction:**

- In a QoS Rule, the enclosing `PacketFilter` has `length_of_packet_filter_contents`. That gives a boundary for the complete packet-filter contents. A future-preserving implementation may retain the unknown component's type octet and the remaining bytes of that bounded contents as one opaque tail, then stop interpreting further components in that PacketFilter. It must not pretend that the opaque tail is the exact value of one separately delimited component.
- In the Non-3GPP delay-budget branch, the enclosing list/entry has no per-entry length or count. The separate `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` gap therefore prevents safe list delimitation.

For a future authorized bounded tail, let t be the saved start of the type and E the validated filter-content end. Preserve exactly `[t,E)` with origin and extent, including the already read type once. Resume only at E. Prohibit edits inside the tail and claims about its component count. Re-emission requires a separate lossless send binding and unchanged enclosing constraints.

Apply the version's prescribed handling first. A future opaque alternative needs both explicit authorization and a proved filter end. A runtime capability by itself supplies neither. Keep the other typed cases separate.

### 3.3 `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`

**Normative source:** 3GPP TS 24.501 V19.6.2 §9.11.3.51, table 9.11.3.51.5 and figure 9.11.3.51.11C; the shape encoding refers to 3GPP TS 23.032 §7.3 and table 2a.

**Top-level message/IE occurrence:**

- Message: `RegistrationAccept`.
- Field: `sor_transparent_container`, IEI `0x73`, §8.2.7.21.
- The same field exists in `RegistrationComplete`, but that occurrence is fixed at 17 value octets and represents the acknowledgement form. It cannot contain the update-data/GAD branch and is not affected by this rule.

**Exact nested path:**

```text
RegistrationAccept.sor_transparent_container
  .update_data
  .additional_parameters
  .sor_snpn_si_ls
  .ch_controlled_prioritized_list_of_preferred_snpns_for_localized_services
     .snpn_infos[]
  OR
  .ch_controlled_prioritized_list_of_preferred_gins_for_localized_services
     .gin_infos[]
  .location_assistance_information
  .geographical_area_descriptions
  .descriptions[]
  .shape_description
```

The localized SNPN and GIN info lists both reuse `SorSnpnInfo`, so both paths reach the same incomplete shape-description field. The path is selected only when the SOR update-data/additional-parameters flags include SOR-SNPN-SI-LS, the localized info contains location-assistance information, and GADI selects geographical-area descriptions.

The version is not written next to reference [4B] in TS 24.501, but it is nevertheless determinable. TS 24.501 clause 2.2 says a non-specific reference to a 3GPP document means the latest version in the same Release. Reference [4B] is the non-specific reference to TS 23.032. The [official ETSI archive](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/) lists **TS 23.032 V19.0.0 (Release 19)** for that Release. Therefore V19.0.0 is the applicable shape table for TS 24.501 V19.6.2; this is a normative reference-resolution rule, not a guessed version. See [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) clause 2.2 and [TS 23.032 V19.0.0](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf) table 2a and clause 7.3.

TS 24.501 figure 9.11.3.51.11C places a one-octet Type of Shape before Shape Description. TS 23.032 V19.0.0 table 2a and clauses 7.3.1–7.3.7 provide the following deterministic lengths. The length below is the number of octets in `shape_description` **after** the one-octet `type_of_shape` field:

| Type code (high nibble) | Shape | Total octets including type octet | `shape_description` octets |
|---:|---|---:|---:|
| `0x0` | Ellipsoid Point | 7 | 6 |
| `0x1` | Ellipsoid Point with uncertainty Circle | 8 | 7 |
| `0x3` | Ellipsoid Point with uncertainty Ellipse | 11 | 10 |
| `0x5` | Polygon | `1 + 6n`, `n=3..15` | `6n` (18..90) |
| `0x8` | Ellipsoid Point with Altitude | 9 | 8 |
| `0x9` | Ellipsoid Point with Altitude and uncertainty Ellipsoid | 14 | 13 |
| `0xA` | Ellipsoid Arc | 13 | 12 |
| `0xB` | High Accuracy Ellipsoid Point with uncertainty Ellipse | 13 | 12 |
| `0xC` | High Accuracy Ellipsoid Point with Altitude and uncertainty Ellipsoid | 18 | 17 |
| `0xD` | High Accuracy Ellipsoid Point with scalable uncertainty Ellipse | 13 | 12 |
| `0xE` | High Accuracy Ellipsoid Point with Altitude and scalable uncertainty Ellipsoid | 18 | 17 |

For Polygon, the low nibble of the first octet carries the number of points (3–15); each point contributes six octets. The full first octet must therefore be retained as `type_of_shape`; do not mask it to only the four-bit type code before deriving the length. For non-Polygon types, the low nibble is the spare portion specified by the relevant shape layout. Type codes `0x2`, `0x4`, `0x6`, `0x7`, and `0xF` are reserved in table 2a and must not be assigned a guessed width.

The containing `SorSnpnInfo` length bounds the whole info record, but the parser still needs this per-shape length to locate the next description and subsequent optional fields. The length is now statically derivable from the current message's first octet; it is not caller Context and does not require a session-state input.

**Disposition:** the technical resolution is identified: replace the unresolved delegate with a version-pinned typed length mapping based on TS 23.032 V19.0.0. Upstream tracking: [ca-schemas Issue #58](https://github.com/odango-chan/ca-schemas/issues/58). Until the mapping is added to the authoritative Registry and tested, the vendored source rule remains `INCOMPLETE` and the selected GAD path must fail closed. Other SOR branches, including the acknowledgement form, remain unaffected.

## 4. Message coverage conclusion

The three Registry entries do not mean that three complete NAS messages are unsupported.

- The known 0xC9 gap is one conditional nested branch in PDU SESSION MODIFICATION REQUEST.
- The unknown packet-filter component is a forward-compatibility case. It affects only unknown component types; known typed components are unaffected.
- The SOR gap is one deeply nested optional branch in the Registration Accept SOR update-data payload. Registration Complete's fixed acknowledgement occurrence is not affected.

Measure coverage per source revision, entry, use site, traffic direction, operation, case and required outcome. Report typed, opaque, delegated, statically unreachable, excluded and unresolved cases separately. Keep the original denominator visible across revisions.

## 5. Remaining decisions

1. **Delay budget:** keep the PFPI branch fail-closed unless the normative source supplies a deterministic per-entry boundary. No caller Context can repair a missing wire boundary.
2. **Unknown packet-filter component:** decide whether the generic value model can preserve a bounded opaque tail and stop component parsing at that point. Keep unknown types unsupported until that contract is accepted and tested.
3. **SOR shape description:** the applicable source is resolved to TS 23.032 V19.0.0 by TS 24.501 clause 2.2. Add the table/formula above as a static typed length derivation in the authoritative Registry, then test all defined type codes and Polygon point counts. Do not ask each caller to provide shape widths.
4. After these decisions, map the remaining ELEMENT_LAYOUT, DELEGATED_STRUCTURE, LENGTH_DERIVATION, COUNT, and PLACEMENT rules to generic contracts. Do not start production Rust implementation under the existing whole-design gate.

## 6. Evidence boundary

§3.3 identifies the referenced release. Source integration and tests remain pending. All three rules retain their v8 readiness. The following checks use source projections and synthetic fragments only.

<a id="support-cases"></a>

## 7. NAS-R06 · Scope and branch witnesses · PROPOSED

### 7.1 From references to decisions

Select the three exact rule IDs in §2 from [833 source rules](../../../examples/NAS/schema/nas_rules.proto) using readiness. Join on the rule column of [the path inventory](schema-paths-v8.csv), excluding incidental mentions in path text. There are 7 origin/rule pairs over 6 message fields. This is a structural upper bound for these origins. It yields no message pass rate.

| Rule and structural pairs | Proposed decision for a restricted revision | Counterexample to overreach |
|---|---|---|
| [§3.1 · 1](../../../examples/NAS/schema/nas_rules.proto#L818-L869) | Validate the entry prefix separately. Bind the [flags](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2990-L3060) before the QFI block. Stop on PFPI. | The original readiness covers the entry rule. A new binding must justify this split. Without it reject Load for that requested entry. |
| [§3.2 · 4](../../../examples/NAS/schema/nas_rules.proto#L2577-L2589) | At the three direct QoS Rules sites classify the type inside the bounded filter before its value. For an explicitly excluded extension return `Unsupported`. Preserve required rejection or recovery for reserved codes. | The fourth path is behind PFPI. Its earlier stop wins. In a direct filter, `20 01 01` exercises typed match-all. A future unknown type followed by `01` cannot justify restarting at `01`. |
| [§3.3 · 2](../../../examples/NAS/schema/nas_rules.proto#L8563-L8575) | On an active Registration Accept GAD entry acquire the [type octet](../../../examples/NAS/schema/nas_5gmm_ies.proto#L8713-L8735). Stop before an excluded shape body even for type `00`. | The [17-octet acknowledgement](../../../examples/NAS/schema/nas_5gmm.proto#L2927-L2940) requires proof of the acknowledgement binding. Shared type or size alone cannot activate update data. Retest `53` and `5F` with 18 and 90 body octets after the source update. |

**SU-01.** Request complete typed C9 plus an unrelated supported entry. Missing PFPI coverage rejects both together. Removing C9 explicitly in a new source admits the other entry if all checks pass. A selector after the missing list fails even in a restricted scope. Check [LD-U](../../design/schema/compilation-design.md#ld-u) with each mutation.

### 7.2 C9 fragment oracle

Use the first handled UL occurrence in a valid enclosing message, with sufficient budget. Hex starts at IEI, bit 0. End positions are exclusive. A stop location denotes the start of the deciding octet, never a committed cursor. See [figures](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1111) and [table](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1112). Assume the restricted prefix contract in §7.1.

| ID | Input | Local observation before any enclosing receive action |
|---|---|---|
| SU-02 | Absent IE | No flag read. No exclusion. |
| SU-03 | `73 00 05 00 02 02 01 01` | One QFI 1, end 64. |
| SU-04 | `73 00 06 00 02 01 20 01 01` | `Unsupported` at 40. Never enter filters. |
| SU-05 | `73 00 08 00 02 03 01 01 20 01 01` | Both flags set. Stop at 40 before the count. |
| SU-06 | `73 00 0B 00 02 02 01 01 00 04 01 20 01 01` | Entry index 1 stops at 80. Discard entry 0 as well. |
| SU-07 | `73 00 05 00 02 02 02 01` | Two QFIs requested, one fits. First excluded bit 64. Apply the existing boundary and receive rules. |
| SU-08 | `73 00 06 00 02 01 20 01` | Input ends at 64 before the advertised frame end. Truncation precedes the flag. |
| SU-09 | `73 00 0A 00 02 02 01 01 00 04 02 01 02` | Two entries, QFIs 1 and 2, end 104. |

**SU-10.** Bind Encode independently. Measure SU-03 to 8 total octets. Request the consistent filter variant of SU-04 and fail before body sizing. A conflicting flag and variant produce a value error. Omit Encode from a new scope and verify that a Decode success grants no Encode entry.

**SU-11.** Vary the [EPS container](../../../examples/NAS/schema/nas_5gmm.proto#L1123-L1136) bytes at fixed valid length. Preserve both byte strings without inner diagnosis under [§7.5.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777). Break the outer length and require framing diagnosis. A delegate failure elsewhere cannot select this policy.

**SU-12.** Preserve [the minimum-length conflict](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2951-L2963). [Table 8.3.7.1.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=849) starts at 6 total octets. [§9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) starts at 8. Record value lengths 3 and 4 as disputed for the minimum check alone. Keep the v8 lower bound 3 in source comparisons. Do not infer validity of any entry or install a stricter rule silently.

### 7.3 Static evidence and limits

For each flag byte f and candidate count n in 0..255, compare bit extraction with the four low-bit cases in order `[3, stop, 4+n, stop]`. Of 65,536 pairs, 32,768 stop. For each continuing pair compare incremental consumption with computed width w for available sizes `w−1, w, w+1`. All 98,304 local fit comparisons agreed. SU-03–09 fragment arithmetic matched the table. Counts are dummy when absent. High spare bits, count legality, QFI values and complete messages are outside this projection. See [proof plan](../../verification/formal/formal-verification.md#support-proof).
