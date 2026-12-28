# NAS INCOMPLETE Rule Impact Audit — Registry v8

**Disposition:** impact mapping complete for the three pinned `INCOMPLETE` rules. No rule is treated as a whole-message failure by default. Fail-closed behavior applies only when the affected nested wire path is encountered.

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
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | Forward-compatibility gap, not a known 0xC9 requirement | `QosRule.packet_filters.packet_filters[].components[]` when the component type is unknown; also the Non-3GPP delay-budget packet-filter path above | Known component types remain typed. An unknown type has no type-derived value width. Preserve only as an opaque tail when the enclosing PacketFilter content boundary is known; otherwise stop and fail closed. |
| `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` | External type-table / delegated-width gap | `RegistrationAccept.sor_transparent_container.update_data.additional_parameters.sor_snpn_si_ls` → localized SNPN/GIN info list → `SorSnpnInfo.location_assistance_information.geographical_area_descriptions.descriptions[].shape_description` | Only the nested geographical-area-description branch is incomplete, when its presence flags select that path. Other SOR payload branches and Registration Complete's fixed-size acknowledgement form are not affected. |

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

The NAS Schema identifies the start of `shape_description` after `type_of_shape`, but not its end. TS 23.032 table 2a determines the width from the shape type, and at least one shape type is variable. TS 24.501 V19.6.2 does not state a synchronized TS 23.032 version in this reference. The containing `SorSnpnInfo` length bounds the whole info record, but does not by itself determine the boundary of this field or the following optional fields.

**Disposition:** the missing input is a pinned, typed shape-width definition or a reviewed delegate contract, not per-call caller Context. Until that source is supplied, fail closed when this GAD path is selected. Other SOR branches, including the acknowledgement form, remain outside this specific incomplete rule.

## 4. Message coverage conclusion

The three Registry entries do not mean that three complete NAS messages are unsupported.

- The known 0xC9 gap is one conditional nested branch in PDU SESSION MODIFICATION REQUEST.
- The unknown packet-filter component is a forward-compatibility case. It affects only unknown component types; known typed components are unaffected.
- The SOR gap is one deeply nested optional branch in the Registration Accept SOR update-data payload. Registration Complete's fixed acknowledgement occurrence is not affected.

The correct coverage model is therefore **message + field path + selecting condition**, not a binary supported/unsupported label for the whole message.

## 5. Remaining decisions

1. **Delay budget:** keep the PFPI branch fail-closed unless the normative source supplies a deterministic per-entry boundary. No caller Context can repair a missing wire boundary.
2. **Unknown packet-filter component:** decide whether the generic value model can preserve a bounded opaque tail and stop component parsing at that point. Keep unknown types unsupported until that contract is accepted and tested.
3. **SOR shape description:** identify and pin the applicable TS 23.032 release/table data, then model it as static typed schema/registry data or a bounded delegate. Do not ask each caller to provide shape widths.
4. After these decisions, map the remaining ELEMENT_LAYOUT, DELEGATED_STRUCTURE, LENGTH_DERIVATION, COUNT, and PLACEMENT rules to generic contracts. Do not start production Rust implementation under the existing whole-design gate.

## 6. Evidence boundary

This report maps Registry rule references to concrete Descriptor message/field paths and records the exact conditional scope. It does not re-derive every normative clause, resolve the cited TS 23.032 release, or claim that a production runtime supports any of these paths. The three rules remain `INCOMPLETE` in the pinned source Registry.
