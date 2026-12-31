# NAS INCOMPLETE Rule Impact Audit — Registry v8

**Disposition:** impact mapping complete for the three pinned `INCOMPLETE` rules. No rule is treated as a whole-message failure by default. Fail-closed behavior applies only when the affected nested wire path is encountered.

See §7 for [generated corrections and restricted stops](#a4-restricted).

## 1. Pinned baseline

- Source: `odango-chan/ca-schemas` commit `73b5a7cba27c92217933cec87d414cf408812888`
- Vendored Schema: 2.4.0
- Registry: v8, 833 rules
- Local source files: `tests/fixtures/upstream/NAS/schema/nas_rules.proto`, `nas_5gsm.proto`, `nas_5gsm_ies.proto`, `nas_5gmm.proto`, `nas_5gmm_ies.proto`
- The three IDs below are the only Registry v8 rules with `readiness=INCOMPLETE`.

## 2. Impact summary

| Rule | Classification | Exact affected path | Practical impact |
|---|---|---|---|
| `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` | Known wire-boundary gap | `PduSessionModificationRequest.non_3gpp_delay_budget.delay_budgets[].packet_filters` | Only the PFPI=1 packet-filter branch is incomplete. The current source rule fails closed for this branch. Other fields in the IE, including the counted QFI list, are not made incomplete by this rule. |
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | Forward-compatibility gap, not a known 0xC9 requirement | `QosRule.packet_filters.packet_filters[].components[]` when the component type is unknown; also the Non-3GPP delay-budget packet-filter path above | Known component types remain typed. An unknown type has no type-derived value width. Preserve only as an opaque tail when the enclosing PacketFilter content boundary is known; otherwise stop and fail closed. |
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

**Disposition:** fail closed when the PFPI branch selects packet filters, as the current Registry rule requires. Do not mark all of `PduSessionModificationRequest` unsupported. Do not weaken the rule by guessing that the list runs to the outer IE end.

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

**Disposition:** known component types are not blocked. Unknown component types remain unsupported unless the runtime supports the bounded opaque-tail preservation contract. Do not treat this as a blanket failure for all QoS Rules or all PacketFilter lists.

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

The correct coverage model is therefore **message + field path + selecting condition**, not a binary supported/unsupported label for the whole message.

## 5. Remaining decisions for the source registry

1. **Delay budget:** keep the PFPI branch fail-closed unless the normative source supplies a deterministic per-entry boundary. No caller Context can repair a missing wire boundary.
2. **Unknown packet-filter component:** decide whether the generic value model can preserve a bounded opaque tail and stop component parsing at that point. Keep unknown types unsupported until that contract is accepted and tested.
3. **SOR shape description:** the applicable source is resolved to TS 23.032 V19.0.0 by TS 24.501 clause 2.2. Add the table/formula above as a static typed length derivation in the authoritative Registry, then test all defined type codes and Polygon point counts. Do not ask each caller to provide shape widths.
4. After these decisions, map the remaining ELEMENT_LAYOUT, DELEGATED_STRUCTURE, LENGTH_DERIVATION, COUNT, and PLACEMENT rules to generic contracts. Do not start production Rust implementation under the existing whole-design gate.

## 6. Evidence boundary

This report maps Registry rule references to concrete Descriptor message/field paths and records the exact conditional scope. Section 3.3 resolves the TS 23.032 version. This report does not re-derive every clause or claim production runtime support. The three rules remain `INCOMPLETE` in the pinned source Registry.

<a id="a4-restricted"></a>
## 7. #39 · Local findings for the amended NAS profile

Sections 1–6 retain the v8 source status. The generated profile reuses #28 and M–U1 branch decisions, adding [bindings](../../../../experiments/poc/nas-rc1/profile_delta.py) and [cut checks](../../../../experiments/poc/phase3/a4_delta.py). Six origin/delegate pairs in the [structural paths](schema-paths-v8.csv) do not imply six actual failures. Evaluate them in trigger order.

| Entry | Selection and earliest evidence | Generated disposition |
|---|---|---|
| [RegistrationComplete](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.8.1) | Acknowledgement value of 17 octets. An update needs at least the header, a 16-octet MAC and a two-octet counter, totalling 19. | This pair cannot select an update. No GAD payload preflight. |
| [RegistrationAccept](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.1) | Both localized SNPN and GIN lists in [SOR](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) refer to the same Info type. Once location assistance is selected, GADI controls reading the description count. | Change INCOMPLETE to DELEGATED for framing only. Preserve raw type and contents separately. Coordinates and other values remain delegated. |
| [QoS Rules](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) in Establishment Accept, Modification Request and Modification Command | The component type octet. All 25 defined codes match individual declarations. The other 231 reserved codes have no independent value width. | Keep the unknown branch INCOMPLETE. Stop as Unsupported after taking the type and before reading or measuring its unknown value. Never recover as an optional syntax fault or retain the entire remainder. |
| [Non-3GPP Delay Budget](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) in Modification Request | Check the QFI list before acting on PFPI. | Selected PFPI stops earlier at the missing layout boundary. The unknown component is never reached here. Do not import the QoS rule count. |

**SOR.** Reuse §3.3. Each closure joins the existing BOUNDARY by rule ID, version, type rows, widths and point domain. Reject missing table, wrong ID, changed width, duplicate row, missing source or changed minimum points. Of 256 first octets, 173 determine widths and 83 have no applicable width. This measurement does not permit sending nonzero spare bits. Check exact length, short parent and send values one octet short or long. With count 2 and hexadecimal types 53 then 10, one flag octet and one count octet precede entries of 19 and 8 octets. Stop at 29. A short or reserved second entry publishes neither. Skip the count if inactive.

**Filters.** Check all 256 codes and send arms. Explicit unknown cannot impersonate a known code. Missing type fails as short input. Failed precharge retains its budget error. The contents slice FE 01 stops after FE without trying 01 as a new component. Delay entry 00 01 03 lacks a QFI count and fails first as short input. 00 01 03 01 01 stops at offset 5. These checks cover local order and selection. Whole messages, external value domains and execution budget equivalence remain unproved. No opaque-tail contract is introduced.

<a id="restricted-preservation"></a>

### 7.1 Restricted admission and execution prefixes

The [independent probe](../../../../experiments/poc/phase3/a4_scope.py) declares sites, operations, rules, selectors and adjacent steps before lowering. Five structural pairs per direction reduce to four ordered cuts. Modification Request needs both kinds of restriction. With no filters selected, the delay entry has no such child path. With filters selected, its layout terminates first. The unknown component cannot cause a second stop there.

- **Admission.** For these two rules alone, Full rejects Establishment Accept, Modification Command and Modification Request. Restricted requires explicit cuts for Decode and Encode at all four sites. INCOMPLETE alone cannot authorize admission. For each of eight bindings reject missing, late, wrong-selector, early, dangling and misplaced declarations. All 48 negatives fail admission. No other entry gains full admission from this check.
- **Preservation.** Compare independent event expectations against descriptor-bound read or measure projections. Deny each precharge in turn, including termination itself. The 118 observations compare first error, site, event, local cursor, paid units and staged rollback. Also change the unread suffix and require identical results. Known components and clear PFPI only establish continuation. Decode reports a short count or QFI first. Encode derives the count from the list. A list of 256 fails width first and a missing second value fails at its element. An empty list derives zero with no element read. The local cursor is independent of parent commitment.
- **Limit.** Charges are unit events. Reachability, peak and cumulative resources, first failure and publication atomicity still need checks against actual IR and ProfilePlan.
