[Study index](README.md) · [Original lines 2996–3108](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2996-L3108) · Historical evidence only


<a id="rp-nas"></a>
### 4.1.47 All lists and incomplete paths · PROPOSED / finite tests

Use the [G baseline](audit-46.md#rg-nas). Count each owner and field number once. Join original declarations, G descriptors, counts, conditions, termination and applicable clauses. Rows 1..34 retain the [previous clause review](audit-46.md#rg-size). Rows 35..94 cover all remaining optional repetitions. See the [94-row ledger](repeated-v8.csv).

| Local decision after activation | Required 34 | Optional 60 | Total |
|---|---:|---:|---:|
| N · Support for positive minimum | 28 | 35 | 63 |
| Z · Empty value or structural room for zero | 2 | 15 | 17 |
| B · Branch-dependent | 0 | 4 | 4 |
| D · Different send and receive actions | 0 | 1 | 1 |
| U · Open minimum | 4 | 4 | 8 |
| E · Decode evidence only | 0 | 1 | 1 |

N has 29 textual, 6 count-mapping and 28 diagram or length cases. Of 35 optional N rows, 16 owners already have positive IE length minima. Check item widths, other fields and activation before adding 35 SIZE constraints. Structural Z candidates do not imply deletion. Row 73 in D requires a positive identifier count on send. On zero, ignore the entire URSP reports IE, beyond the individual report. Row 91 requires exactly one active item.

The 80 explicit loops comprise 53 container-end, 26 counted and 1 next-marker loop. Other cases include 12 direct regions, 1 direct count and 1 evidence collection. The 28 COUNT rules cover 29 targets. QoS operations switch between full filters and identifiers. Count relations overlap loop termination. `DIRECT_END` indicates no explicit owner loop and framing by a parent region. Individual progress still requires verification.

#### Clause decisions for the other 60 rows

Use TS 24.501 V19.6.2 by default and TS 24.008 V19.5.0 for 58..59. IE means that IE is present. `*` adds no upper bound here. `?` means insufficient evidence. Intersect maxima with parent limits, field widths, occurrences and version. Figure evidence is structural inference. Rows 63..64 follow operation branches. Text requires positive counts for other operations yet requires empty lists on rule deletion and unchanged filters. Preserve the conflict for the existing branch review.

| ID | Field | Clause | Gate | Class and items | Evidence and limits |
|---:|---|---|---|---|---|
| 35 | `FiveGsTrackingAreaIdentityList.partial_tracking_area_identity_lists` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `IE` | N · `1..16` | text · At least one partial list. Aggregate limit of 16 TAIs. |
| 36 | `NonConsecutiveTacList.tacs` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `type00` | N · `1..16` | count · Nonconsecutive TACs use parent code plus 1. Receive spare codes as 16. |
| 37 | `DifferentPlmnTaiList.tai_entries` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `type10` | N · `1..16` | count · Same mapping across PLMNs. Bound by the partial list. |
| 38 | `CagInformationList.entries` | [9.11.3.18A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18a) | `IE` | Z · `0..*` | text · No subscription requires content length 0. |
| 39 | `CagInformationListEntry.cag_ids` | [9.11.3.18A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18a) | `entry` | Z · `0..*` | text · No permitted IDs leaves length 4. Split the remainder into units of 4. |
| 40 | `CipheringKeyData.ciphering_data_sets` | [9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | `IE` | N · `1..16` | text · At least one data set. |
| 41 | `LadnIndication.ladn_dnn_values` | [9.11.3.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.29) | `IE` | Z · `0..8` | text · Empty indication allowed. Apply receive rules to excess. |
| 42 | `LadnInformation.entries` | [9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | `IE` | Z · `0..8` | text · Allow empty deletion. Each update carries a DNN and area. |
| 43 | `MappedNssai.mapped_snssai_contents` | [9.11.3.31B](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.31b) | `IE` | N · `1..*` | text · At least one mapped item. |
| 44 | `Nssai.snssai_values` | [9.11.3.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.37) | `IE` | N · `1..*` | text · Requested or allowed limit 8. Retain first 16 for configured or pending. |
| 45 | `OperatorDefinedAccessCategoryDefinitions.definitions` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `IE` | Z · `0..32` | text · Outer definitions may be empty. Check nested criteria separately. |
| 46 | `PayloadContainerEntry.optional_ies` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `entry` | Z · `0..15` | count · A 4-bit optional IE count. |
| 47 | `SorPlmnAccessTechnologyList.entries` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `LI+list` | Z · `0..16` | text · Distinguish no indication from an empty list. |
| 48 | `SorTimeValidityInformation.time_periods` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TimeInd` | N · `1..255` | figure · First period unstarred in figure .11A. Count excludes itself. |
| 49 | `SorGeographicalAreaDescriptions.descriptions` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `GADI` | N · `1..255` | figure · First item in figure .11C. Shape determines span. |
| 50 | `SorTaiOfPlmnList.tais` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TAIPI` | N · `1..255` | text · At least one selected PLMN tracking area item. |
| 51 | `SorTaiOfSnpnList.tais` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TAISI` | N · `1..255` | text · At least one selected SNPN tracking area item. |
| 52 | `UeParametersUpdateListData.update_data_sets` | [9.11.3.53A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.53a) | `UPU-list` | Z · `0..*` | figure · Starred first set in figure .2. Structural candidate only. |
| 53 | `ListOfPlmnsToBeUsedInDisasterCondition.plmn_ids` | [9.11.3.83](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.83) | `IE` | Z · `0..85` | figure · Minimum 2 is header only. Group by 3 octets. |
| 54 | `ExtendedCagInformationList.entries` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `IE` | Z · `0..*` | text · Note 1 sets length to 0 without subscription. |
| 55 | `ExtendedCagInformationListEntry.cag_ids` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `LCI` | B · `branch` | text · May omit when no ID is permitted. Review the positive explicit length separately. |
| 56 | `ExtendedLadnInformation.ladns` | [9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | `IE` | Z · `0..8` | text · Zero entries can remove extended LADN data. |
| 57 | `PartialNssai.entries` | [9.11.3.103](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.103) | `IE` | Z · `0..7` | text · Note 3 specifies clear despite the general purpose. |
| 58 | `ExtendedProtocolConfigurationOptions.protocol_options` | [10.5.6.3](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) | `ePCO` | Z · `0..*` | figure · Stop the protocol segment before a container marker. |
| 59 | `ExtendedProtocolConfigurationOptions.additional_parameters` | [10.5.6.3](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) | `ePCO` | Z · `0..*` | figure · Protocol units can exhaust the region. A zero-byte payload can still form an item. |
| 60 | `MappedEpsBearerContexts.contexts` | [9.11.4.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.8) | `IE` | N · `1..*` | figure · Minimum 7 includes a first context. |
| 61 | `MappedEpsBearerContext.eps_parameters` | [9.11.4.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.8) | `op+E` | B · `branch` | text · Modification requires entries. Creation E-bit text conflicts with the ignore clause. |
| 62 | `RequestedQosRules.qos_rules` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `IE` | N · `1..*` | figure · Minimum 7 includes one rule. |
| 63 | `PacketFilterIdentifiers.identifiers` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `delete_filters` | N · `1..15` | count · Read identifiers by parent count on filter deletion only. |
| 64 | `PacketFilterList.packet_filters` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `op_or_PFPI` | B · `branch` | text · Create and replace allow 0..15. Add requires 1..15. Delay budget lacks this count. |
| 65 | `RtpMultiplexedMediaIdentificationInformation.entries` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `type91` | N · `1..255` | figure · First item unstarred in figure .5. |
| 66 | `RequestedQosFlowDescriptions.qos_flow_descriptions` | [9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) | `IE` | N · `1..*` | figure · Minimum 6 includes a first description. |
| 67 | `QosFlowDescription.parameters` | [9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) | `op+E` | B · `branch` | text · Absent parameters imply 0. Inclusion, extension and replacement require positive counts. |
| 68 | `RequestedMbsContainer.multicast_mbs_session_information` | [9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) | `IE` | N · `1..*` | text · Request joining or leaving at least one session. |
| 69 | `ServiceLevelAaContainer.parameters` | [9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) | `IE` | N · `1..*` | figure · First parameter required. Ignoring unknown types leaves wire count unchanged. |
| 70 | `Non3gppDelayBudget.delay_budgets` | [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) | `IE` | N · `1..*` | figure · Minimum 8 octets. Establish individual limits first. |
| 71 | `Non3gppDelayBudgetEntry.qfis` | [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) | `QFIPI` | U · `?..255` | open · Indicator gates both fields. Zero count remains unresolved. |
| 72 | `UrspRuleEnforcementReports.reports` | [9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) | `IE` | N · `1..*` | text · At least one report. |
| 73 | `UrspRuleEnforcementReport.connection_capability_identifiers` | [9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) | `report` | D · `1..255` | text · Send positive count. On zero ignore the entire reports IE. |
| 74 | `Non3gppDeviceInformation.devices` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `IE` | N · `1..*` | text · At least one device identifier. |
| 75 | `Ipv4ConnectionInformation.ipv4_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I4PRPI` | N · `1..255` | text · IPv4 flag requires a port range. |
| 76 | `Ipv6ConnectionInformation.ipv6_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I6PRPI` | N · `1..255` | text · IPv6 flag requires a port range. |
| 77 | `Ipv4v6ConnectionInformation.ipv4_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I4PRPI` | N · `1..255` | text · Independent IPv4 activation in dual stack. |
| 78 | `Ipv4v6ConnectionInformation.ipv6_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I6PRPI` | N · `1..255` | text · Independent IPv6 activation in dual stack. |
| 79 | `RemoteUeContextList.remote_ue_contexts` | [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | `IE` | N · `1..255` | figure · First remote context and explicit count. |
| 80 | `ReceivedMbsContainer.received_mbs_information` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `IE` | N · `1..*` | figure · Minimum 9 includes one information item. |
| 81 | `NrCgiList.nr_cgis` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `MSAI` | U · `?..*` | open · First NR CGI is starred. Length and flag alone do not settle zero. |
| 82 | `MbsSecurityContainer.mbs_security_keys_sets` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `MSCI` | U · `?..255` | open · First key set is starred. Review zero count separately. |
| 83 | `EcsTrackingAreaValidityContents.tracking_areas` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `area` | N · `1..*` | figure · Figure .2 starts with a TAI. No spatial constraint has a separate empty branch. |
| 84 | `EcsCountryWideValidityContents.mccs` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `country` | N · `1..*` | figure · Figure .2 starts with an MCC. |
| 85 | `EcsSupportedPlmnsInformationList.supported_plmn_information` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `ESPILI` | N · `1..*` | figure · Figure .4 has a first supported PLMN. |
| 86 | `EcsSupportedPlmnInformation.ecsp_information` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `PLMN` | U · `?..*` | open · First ECSP in figure .5 is starred. No independent zero rule found. |
| 87 | `N3qai.n3qai_entries` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `IE` | N · `1..*` | figure · Minimum 9 includes a first block. |
| 88 | `N3qaiEntry.qfis` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `N3QAI` | N · `1..255` | figure · List starts at mandatory octet 5 in figure .2. |
| 89 | `N3qaiEntry.parameters` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `N3QAI` | N · `1..255` | figure · First parameter unstarred in figure .3. Unsupported parameters may be discarded on receipt. |
| 90 | `ProtocolDescription.entries` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `IE` | N · `1..*` | figure · A deletion still takes one entry with description length 1. |
| 91 | `RtpPayloadInformationList.rtp_payload_information` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `PILPI` | N · `1..1` | text · Note 2 requires exactly one entry this release. Ignore a spare-format entry. |
| 92 | `RtpPayloadInformation.rtp_payload_types` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `RTP` | N · `1..255` | figure · First type unstarred. Domain 0..127. Ignore spare values. |
| 93 | `EcnMarkingForL4sIndication.entries` | [9.11.4.40](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.40) | `IE` | Z · `0..255` | figure · Minimum 2 permits empty framing. No clear action inferred. |
| 94 | `UnknownInformationElements.elements` | evidence | `decode` | E · `NA` | metadata · Decode evidence only. Never emit. |

#### The 3 incomplete rules

* `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`. With PFPI at 0 in [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37), the fixed header and QFIPI-gated counted segment locate the next entry. Still check parent length and count. At PFPI 1 the QoS operation count from [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) is unavailable. The structural witness `00 0a 01 11 02 30 06 12 01 01 13 02 30 11` admits one 14-octet entry with 3 filters or two entries of 7 + 7 octets with 1 filter each. The middle `12 01 01` can be a match-all filter or the next header. This demonstrates framing ambiguity only. Never guess without independent evidence.
* `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`. Table 9.11.4.13.1 matches all 25 assigned branches. The remaining 231 codes are reserved. Components have no common length. Parent filter length supplies only the parent end. A reserved code cannot absorb later components. Without explicit enclosing skip authority, keep the strict path unsupported.
* `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`. [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) refers to [TS 23.032 V19.0.0 §7.2–7.3](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21). Under the external diagrams, the upper 4 bits select shape. For type 5 the low 4 bits give n points in 3..15 and total length `1 + 6n`. The other ten defined types have total octets `0→7, 1→8, 3→11, 8→9, 9→14, A→13, B→13, C→18, D→13, E→18`. Subtract 1 if NAS already consumed the first octet. Preserve raw type_of_shape and split its bits. Of 256 first octets, 173 yield spans, 80 are reserved and 3 have invalid counts. All 2,699 proper prefixes fall short. Span checks cannot certify spare bits, coordinates or geography. Review external version and embedding before adoption.

<a id="rp-tests"></a>
#### SOR causal experiment and regression

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52653533018) · [Artifact](https://github.com/odango-chan/jiesheng-codec/actions/runs/52653533018/artifacts/18200845623) · [Python](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/list_domains.py) · [Overlay](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/list_paths.py) · [Go](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/replay.go)

The [reference walk](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/message.go#L763) collects reachable rules. It can defer delegation below real oneofs. Entering a selected child restarts the walk on an ordinary path. Conditional optional subtrees still enter [execution preflight](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/message.go#L1022). This can reject an entire item before reading GADI.

A build overlay defers only early GAD checks in SorUpdateData, SorAdditionalParameters, SorSnpnSiLs, SorSnpnInfoList and SorGinInfoList. Readiness and the reference repository remain unchanged. Compare 19 whole-message probes. Fixed external octets are structural placeholders.

| Configuration | Exact re-encode | Rejected |
|---|---:|---:|
| Original preflight, original minima | 0 | 19 |
| Original preflight, relax 12 and 27 | 0 | 19 |
| Scoped preflight, original minima | 2 | 17 |
| Scoped preflight, relax 12 and 27 | 4 | 15 |

* Under scoped preflight, suffixes `01 00 00` and `03 00 00` move from missing mandatory to exact re-encoding after relaxing minima. This matches zero-rule framing in [TS 23.122 C.4.1](https://itecspec.com/3gpp/rel-19/23.122/s/c.4.1). Empty 13..16 still return `VALUE_RANGE`. The GAD control still returns `INCOMPLETE_RULE` at location assistance before shape parsing. This does not establish isolation for every inactive path.
* The 15 rejections also include 1 outer length error, `ONEOF_SELECTION` for 6 valid payload-free codes and 1 spare, and 2 SST cases with `UNSUPPORTED_RULE`. Under table 9.11.3.51.3, `04..08, FF` retain the rule header with no payload. Skip the bounded rule for `09`. Current [selection](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_oneof.go#L644) treats both as unmatched. The [scalar reader](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_oneof.go#L872) requires coordinates which SST lacks. Evaluate SST at octet 5 of the rule with 8 bits, checking the child limit first. Retest valid and missing-octet inputs.
* The separate local model supplies only the rule header to 256 selectors. It yields 6 payload-free, 247 skip-rule and 3 missing-payload cases. Test local truncation, surplus suffix and continuation after skipping. All ignored cannot trigger empty-list clear.
* Check 93 wire lists, 2 directions and 0..301 items for 56,172 local decisions. These yield 33,068 allows, 15,855 rejects, 7,248 deferrals and 1 IE skip. This tests ledger consistency. Inferences retain their evidence grades.
* For 94 fields run Python round trips at 0, 1 and 2 items for 282 checks. Rerun G checks on 461 classes, 1,930 fields, 501 stub classes, 427 IE sites and 833 generated keys. Original R and G show no differential mismatch on 408 samples. Successful samples populate only 8 lists. Compare aggregate observations separately for the overlay and relaxed descriptors. No per-message equivalence claim across builds. See [LS-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#rp-proof).
