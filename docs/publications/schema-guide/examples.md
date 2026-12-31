# Example and evidence inventory

All source paths are relative to repository root and are pinned at `7a735abf5101b7697dfbc9a0894f085fdfcf49d1` unless stated otherwise.

## E1 · Authentication Request: specification → Schema → value → bytes

| Item | Source / case |
|---|---|
| Message table | TS 24.501 V19.6.2 clause 8.2.1, table 8.2.1.1.1; direction network to UE; message type 86 (0x56); EPD 126 (0x7E). |
| Entry | `examples/NAS/entry/AuthenticationRequest.proto` |
| Message and occurrences | `examples/NAS/nas_5gmm.proto:31-54` |
| Reusable types | `Abba` (`nas_5gmm_ies.proto:694-706`), `AuthenticationParameterRand` (`1071-1083`), `AuthenticationParameterAutn` (`1054-1066`), `EapMessage` in `nas_common_ies.proto`; `NasKeySetIdentifier` (`1748-1760`). |
| Concrete value | EPD 0x7E; plain security header, zero spare; type 0x56; ngKSI identifier 3, TSC false; mandatory ABBA LV with value `00 00`; optional RAND TV present with 16 bytes `00 11 22 33 44 55 66 77 88 99 AA BB CC DD EE FF`; AUTN and EAP absent. |
| Wire baseline | `7E 00 56 03 02 00 00` (7 bytes), consistent with the historical bounded AR-E witness and re-derived from the accepted layout rules. |
| Wire with RAND | `7E 00 56 03 02 00 00 21 00 11 22 33 44 55 66 77 88 99 AA BB CC DD EE FF` (24 bytes). |
| Evidence status | **Contract derivation**, not a production Codec call. Python generated-class assignment may be run, but its PB bytes are never presented as NAS wire bytes. |

The 7-byte baseline uses the same field ordering as the audit witness `AR-E` in `docs/archive/through-m/audit-08.md`, but the current line references and type declarations above are the source of record for this edition. The accepted scope is structural; the optional RAND applicability condition is semantic-only and is not evaluated by the base Codec.

## E2 · The same ABBA type at three use sites

| Site | Source line | Active metadata | One-octet IEI | Framing of a 2-octet value |
|---|---|---|---|---|
| Authentication Request field 7 | `nas_5gmm.proto:47` | `M`, LV | none | `02 00 00` |
| Authentication Result field 8 | `nas_5gmm.proto:101` | `O`, TLV | `0x38` | `38 02 00 00` |
| Security Mode Command field 13 | `nas_5gmm.proto:851` | `O`, TLV | `0x38` | `38 02 00 00` |

The shared `Abba.value` bytes are identical in all three. Only the occurrence's outer format, tag and presence change. The check is a contract comparison; it is not a production Encode result.

## E3 · QoS Rules as a composed value

| Item | Source |
|---|---|
| Carrier occurrence | `PduSessionEstablishmentAccept.authorized_qos_rules` (`nas_5gsm.proto:174`, M LV-E); `PduSessionModificationRequest.requested_qos_rules` (`nas_5gsm.proto:66`, O TLV-E IEI 0x7A); `PduSessionModificationCommand.authorized_qos_rules` (`nas_5gsm.proto:354`, O TLV-E IEI 0x7A). |
| Reusable rules | `RequestedQosRules` (`nas_5gsm_ies.proto:495-526`), `QosRule` (`528-563`), `PacketFilterIdentifiers` (`570-575`), `PacketFilterList` (`598-604`), `PacketFilter` (`606-614`). |
| Operation enum | `nas_5gsm_common.proto:135-144` |
| Governing rules | `R-QOSRULE-LAYOUT`, `R-QOSRULE-PACKET-FILTER-LIST-VARIANT`, `R-COUNT-QOSRULE-PACKET-FILTERS`, `R-LENGTH-QOSRULE`, `R-QOSRULE-TRAILER-OCTETS`, `R-QOSRULE-PRECEDENCE`, `R-QOSRULE-QFI-OCTET` in `nas_rules.proto`. |
| Accepted boundary evidence | `docs/engineering/profiles/nas/nas-schema-mapping.md` (A4-NAS-003–005), `docs/engineering/profiles/nas/incomplete-rule-impact-audit.md` (unknown packet-filter components and restricted admission). |

A small create rule with zero full packet filters has candidate value bytes `01 00 03 20 01 01`: rule identifier `01`, length `00 03` counting only the three octets after it, operation octet `20`, precedence `01`, and shared QFI/segregation octet `01`. This is a rule-derived structural example. It is not a Codec run; a production Encode/Decode result is pending. The delete-positive candidate is `01 00 01 40` (length counts the operation octet only). An add-filters rule with zero filters is a minimum negative case because operation 3 requires 1–15 filters.

The unknown packet-filter component branch remains restricted/incomplete in the accepted structural profile. A full message containing that branch is not admitted in the Full scope; Restricted requires explicit cuts. The book says so rather than reporting a successful decode.

## E4 · Presence cases actually run with generated Python classes

| Case | Generated type and field | Run observed (CPython 3.14.7, protobuf 7.37.1, grpcio-tools 1.86.1) |
|---|---|---|
| Registration Request field 13 unset | `RegistrationRequest.non_current_native_nas_key_set_identifier` | `HasField == False`, PB bytes empty. |
| Registration Request field 13 empty child | same | `HasField == True`, PB bytes `6A 00`; the child has no populated values. |
| Registration Request field 13 set | `NasKeySetIdentifier(tsc=True, nas_key_set_identifier=5)` | `HasField == True`, PB bytes `6A 04 08 05 10 01`. |
| Boolean unset vs. false | `ExtendedVlanPcpDeiComponent.pcp_present` | unset: absent and `False`; set `False`: `HasField == True`, PB `08 00`; round-trip keeps it; `ClearField` returns to absent. |
| Explicit zero vs. false flag | `ExtendedVlanPcpDeiComponent.pcp` + `pcp_present` | `pcp=0` alone: present, PB `10 00`; with false flag: both present, PB `08 00 10 00`, but rule R-PACKET-FILTER-EXTENDED-VLAN-PCP-DEI makes this contradictory. |
| Fixed value | `FiveGsMobileIdentity.guti_or_stmsi_fixed_bits` | presence is observable for 30 and 0 (`08 02 10 1E` vs. `08 02 10 00`); under GUTI/S-TMSI the binding requires 30, so the explicit 0 is an Encode input/contract failure, not a presence collapse. |
| Selected empty oneof | `FiveGsMobileIdentity.no_identity` | `WhichOneof("identity") == "no_identity"`, `HasField("no_identity") == True`, PB `08 00 92 01 00`. Unselected: `WhichOneof == None`. |
| Absent vs. empty list | `Nssai.snssai_values` | both serialize to no PB bytes; `HasField("snssai_values")` raises `ValueError: ... does not have presence`. One empty element serializes `0A 00`. |
| Empty optional submessage | `AuthenticationRequest.authentication_parameter_rand` | `SetInParent()` gives `HasField == True` and PB `42 00`; NAS RAND still requires a 16-octet value, so PB presence alone is not NAS validity. |

All of the above are **generated-class observations**. They do not execute Load, Encode or Decode in the Jiesheng Codec, and protobuf bytes are labelled as PB bytes only.

## E5 · Minimal carrier-presence fixture

`examples/presence/explicit_default.proto`, `implicit_file.proto` and `proto3_presence.proto` are publication fixtures, not NAS Schema files. They reproduce:

- Edition 2023 default EXPLICIT: bare `bool flag = 1;` has `HasField`.
- Edition 2023 file-level IMPLICIT: the same bare line has no `HasField`; a field-level `[features.field_presence = EXPLICIT]` restores it.
- Proto3 comparison: a bare scalar has no `HasField`, while `optional bool flag` does.

The fixture runner in `examples/presence/run_presence_probe.py` regenerates the classes in a clean temporary directory and checks the results.

## E6 · Exercise cases

The exercises use fields outside the main walkthrough. They are chosen to test transfer: one M scalar occurrence, one O submessage and one conditionally present list. Answers and evidence are in Appendix D; the trial-writing record is under `reviews/`.
