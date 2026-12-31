[Study index](README.md) · [Original lines 1770–2282](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1770-L2282) · Historical evidence only


<a id="syntax-nas"></a>
### 4.1.38 What still needs NAS syntax? · PROPOSED

#### Scope and counting rule

Fix `d05cf51` and the original v8 semantics. Join the [reconstruction manifest](rebuild-manifest-v8.csv) to the [ASN.1 audit](registry-asn1-v8.csv) by rule ID. Take C excluding AUTO. Use the variant retaining complete layouts in place of ordinal edits. The [653-row ledger](syntax-rules-v8.csv) assigns each ID to one primary responsibility. Every rule retains its ID, readiness, provenance and applicable receive or transmit policy. This measures declarations at the current abstraction level. It does not bound the smallest possible grammar.

| Route | Records | Meaning |
|---|---:|---|
| PROCESS | 258 | Procedure applicability. Keep outside generic execution. |
| DELEGATION | 114 | 113 external domains and one opaque layout. Keep the handoff contract. |
| OPEN | 3 | Two unresolved delegation boundaries and E18. Preserve restrictions. |
| VALUE | 82 | 59 component constraints and 23 object relations. Authors still supply the relation. |
| DEFAULT | 11 | Recovered from declared scope and measurement choices. |
| PROFILE | 185 | Remaining executable rules with NAS wire or policy facts. |

The last three routes partition 278 executable bodies. Under these assumptions 642 IDs still need supplied content, including 267 executable IDs. Of these, 185 retain profile-specific effects. Including the separate 114 handoffs gives 299. Do not turn this number into a count of keywords. Of 11 previously proposed corrections, 6 enter VALUE and 5 enter PROFILE. The revision column flags them. Expressibility preserves the old relation, including any old defect.

#### Component constraints and object sets

Read the [component table](syntax-predicates-v8.csv) as pairs (guard truth, target presence). For a known guard, intersect the appropriate alternatives with the parent type using partial WITH COMPONENTS. For an implication from guard to presence the allowed pairs are 00, 01, 11. The reverse implication admits 00, 10, 11. Equality admits 00 and 11. The 58 conditional rules contain 86 bindings. Testing the four pairs per binding and all 8 masks for the separate three-field exclusion gives 352 checks with zero differences at this Boolean layer. This does not validate acquisition of the guard. Keep the extra N3QAI member outside the constrained subset.

For Registration Request this abstract constraint applies to the sending obligation only. Use abstract component names here. Preserve both optional PB fields and their independent receive treatment.

```asn1
RegistrationTx ::= RegistrationRequest
  (WITH COMPONENTS { ..., payload-container ABSENT } |
   WITH COMPONENTS { ..., payload-container-type PRESENT })
```

In the [object table](syntax-sets-v8.csv), form the Cartesian product of the key bit domains. Resolve symbolic enums to numeric codes. For each tuple evaluate the source predicates and compare all candidate members including absence with lookup by the complete tuple. Preserve owner, group, member number and target type. Across 23 sets, 1,174 keys and 5,590 key/member checks agree. Of these keys 337 select an arm and 837 select none. An empty result does not decide validity. The QoS operations 2 and 6 allow no list. Raw keys 0 and 7 also have no selected list but need independent disposition. An explicit unknown arm is different. Type6IeContainerEntry key 255 selects member 7.

This X.681 class and set represent the four mapped ECS alternatives. The X.682 component relation below uses a projected pair. Its use presumes a valid selector. The receive action, indication tail and nibble order remain external.

```asn1
ADDRESS ::= CLASS { &code INTEGER UNIQUE, &Value }
Addresses ADDRESS ::= {
  { &code 0,  &Value EcsIpv4Address } |
  { &code 1,  &Value EcsIpv6Address } |
  { &code 2,  &Value EcsFqdnAddress } |
  { &code 15, &Value EcsUnspecifiedAddressInformation }
}
SelectedAddress ::= SEQUENCE {
  code ADDRESS.&code({Addresses}),
  value ADDRESS.&Value({Addresses}{@code})
}
```

#### Residual layout and encoding facts

Of 108 retained layouts set aside E4 and E18. For each of the [106 executable layouts](syntax-layouts-v8.csv) try the [prior default](audit-37.md#rebuild-nas) and the following alternatives. Compare the exact ordered tree before attaching the original step IDs. DIRECT uses only explicitly bound child layouts. A sole registered use of a type elsewhere cannot force that use here. This recovers 9 bodies including E31. INFER_NAMED retains unique child resolution and restores the read bound of a uniquely named target on the same owner. This recovers E41 and E45. L17 remains necessary for E45. Together the 11 bodies account for 63 steps. Removing them from 527 leaves 464 steps before any further factoring. Keep an explicit expansion choice per affected owner.

For 92 other layouts flatten the guard blocks and require the same unique ordered field or group names as the base. The [named differences](syntax-slots-v8.csv) contain 122 field clauses and 13 group specifications. Apply set and drop to named operands, then rebuild the contiguous groups from their names. An empty group specification removes the default grouping. Preserve single and repeated child shapes and the final END. Exact subtree comparison succeeds for all 92. This is a diagnostic representation. Retain whole layouts for E9, E13 and E181 where the ordered names differ. In E13 the discriminator and variant use the same name at two distinct steps.

The 185 PROFILE records comprise 95 layouts, 41 scoped guards, 18 measurements, 9 count bindings, 10 placements, 8 IEI aliases, 3 width rules and 1 pairing rule. A table can factor the alias and width rows. It still needs direction, defaults, missing-key policy and wire effects. Preserve the [placement branch matrix](placement-admission-v8.csv). SIZE alone cannot impose adjacency. For example, interleaving another element between a required pair keeps cardinality unchanged under permutation.

#### Exhaustive field comparison

Read the five type files from [the type inventory](profileplan-types.csv). Track quoted text and nested option scopes. A string in Abba includes `];`. An early delimiter would lose the delegation. Inside `alternate_iei` the condition ID names the alias. It cannot replace the outer condition ID. Join ordinary conditions by the exact qualified owner and field. Resolve the 8 aliases separately inside the correct message family and direction by message code, primary IEI and width. Keep the original file metadata, conflict dispositions and citations as provenance. Preserve all imports and the [original option definitions](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto).

Generate a candidate line for every field, parse it back, expand the [declared defaults](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#syntax-author) and compare with the source. Compare name, tag, declared type, label and oneof group independently of the scalar count. Normalize numeric spelling. Exclude notes and citation-only fields. See [all declarations](syntax-declarations-v8.csv) and [19 example owners](syntax-types-v8.csv). The line column refers to the original source. The first_loss column records the earlier trial. The diff column records the final result.

The first 23 parameters recover the 143 example fields but miss 87 fields across 43 owners in the full snapshot. Extend the vocabulary by 6 parameters and give explicit source priority over the derived default. The `origin` entries cover 9 ancestor, 5 embedded IEI and 26 wire discriminators. Only ancestors need the additional owner column. Multiplicity covers 34 required lists, 4 absent annotations and one optional wrapper carrying repeated data. Preserve 2 decoder-only marks, 5 absent indicators, and one independent value width. The decoder-only wrapper overlaps the multiplicity cases. A Non3gppDevice length retains WIRE despite a derivation link.

| Measure | Examples | Full snapshot |
|---|---:|---:|
| Owners / fields | 19 / 143 | 461 / 1,930 |
| Native oneof groups | 3 | 35 |
| Order differs from tag | 56 | 366 |
| Condition links restored | 77 | 489 |
| Original field metadata scalars | 1,284 | 14,149 |
| Candidate values including extension markers | 690 | 9,574 |
| Final field differences | 0 | 0 |

The proposed interface uses four field extensions and one Slot with 29 named parameters. The candidate uses 309 M, 179 C, 478 O and 962 F markers. Two fields use no marker. Count 7,646 parameter assignments plus 1,928 markers. This saves 4,575 scalar occurrences under this convention. It excludes the shared Profile, option definitions, message metadata, source maps and compiler defaults. In [single-parameter omissions](syntax-ablate-v8.csv) all 7,646 removals changed an observation. Separately erase the marker while keeping its parameters in the model. Of 1,928 trials, 966 lose presence information. F acts only as the carrier. This measures sensitivity to these defaults, without proving minimality.

<a id="syntax-pb"></a>
#### Complete candidate PB declarations

The first block defines a proposed `nas_compact.proto` import. Its extension numbers are illustrative and unallocated. The following blocks replace the corresponding definitions inside the named original files in package `ca.protocol.nas.v1`. Add `import "nas_compact.proto"` in each such file. Retain the original imports, definitions outside the selection and the same Profile. Do not concatenate these declarations with their originals. For the 19 owners compare 14 reserved ranges and 17 message option blocks after excluding notes, citation-only spec_ref and the file-level policy explanations. The 77 restored condition links include 49 process links. No procedure lookup enters the codec.

These are review declarations in their existing import context. The comparison used a dedicated field parser. No protoc compilation, generated API check, byte replay or implementation proof is claimed. See [verification work](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#syntax-proof).

```protobuf
syntax = "proto3";
package NAS;
import "google/protobuf/descriptor.proto";
import "nascodec/v1/nas_options.proto";

message Slot {
  enum Form { FORM_UNSPECIFIED = 0; V = 1; TV = 2; TV4 = 3; LV = 4; LV_E = 5; TLV = 6; TLV_E = 7; }
  enum Role { ROLE_UNSPECIFIED = 0; HEADER = 1; SPARE = 2; }
  enum Source { SOURCE_UNSPECIFIED = 0; WIRE = 1; DELEGATED = 2; }
  enum Multiplicity { UNSET = 0; REQUIRED_LIST = 1; OPTIONAL_LIST = 2; }
  optional Form form = 1;
  optional uint32 iei = 2;
  optional uint32 min_octets = 3;
  optional uint32 max_octets = 4;
  optional uint32 at = 5;
  optional uint32 msb = 6;
  optional uint32 bits = 7;
  optional uint64 lo = 8;
  optional uint64 hi = 9;
  optional Role role = 10;
  optional Source source = 11;
  optional uint32 order = 12;
  optional string layout = 13;
  optional string count = 14;
  optional string counted_by = 15;
  optional string length = 16;
  optional string width = 17;
  optional string tail = 18;
  optional string delegate = 19;
  optional string check = 20;
  optional string selector = 21;
  optional uint32 code = 22;
  optional nascodec.v1.NasDiscriminatorKind code_kind = 23;
  optional nascodec.v1.NasDiscriminatorSourceKind origin = 24;
  optional string ancestor = 25;
  optional Multiplicity multiplicity = 26;
  optional bool decode_only = 27;
  optional uint32 value_bits = 28;
  optional bool omit_li = 29;
}
extend google.protobuf.FieldOptions {
  optional Slot M = 58001;
  optional Slot C = 58002;
  optional Slot O = 58003;
  optional Slot F = 58004;
}
```

##### [nas_5gmm.proto](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm.proto)

```protobuf
message AuthenticationRequest {
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV min_octets: 2 max_octets: 255 }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 min_octets: 16 max_octets: 16 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 min_octets: 16 max_octets: 16 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 min_octets: 4 max_octets: 1500 }];
  reserved 900 to 999;
}

message RegistrationRequest {
  option (nascodec.v1.nas_message) = {
    name: "REGISTRATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.6"
    table: "8.2.6.1.1"
    message_type_code: 65
    extended_protocol_discriminator: 126
    direction: "UE to network"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 43
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  FiveGsRegistrationType five_gs_registration_type = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 4 bits: 4 }];
  NasKeySetIdentifier ng_ksi = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 }];
  FiveGsMobileIdentity five_gs_mobile_identity = 7 [(NAS.M) = { form: LV_E min_octets: 4 max_octets: 65535 }];
  optional NasKeySetIdentifier non_current_native_nas_key_set_identifier = 13 [(NAS.O) = { form: TV4 iei: 0x0C min_octets: 1 max_octets: 1 }];
  optional FiveGmmCapability five_gmm_capability = 14 [(NAS.O) = { form: TLV iei: 0x10 min_octets: 1 max_octets: 13 }];
  optional UeSecurityCapability ue_security_capability = 15 [(NAS.O) = { form: TLV iei: 0x2E min_octets: 2 max_octets: 8 }];
  optional Nssai requested_nssai = 17 [(NAS.O) = { form: TLV iei: 0x2F min_octets: 2 max_octets: 72 }];
  optional FiveGsTrackingAreaIdentity last_visited_registered_tai = 18 [(NAS.O) = { form: TV iei: 0x52 min_octets: 6 max_octets: 6 }];
  optional S1UeNetworkCapability s1_ue_network_capability = 19 [(NAS.O) = { form: TLV iei: 0x17 min_octets: 2 max_octets: 13 }];
  optional UplinkDataStatus uplink_data_status = 20 [(NAS.O) = { form: TLV iei: 0x40 min_octets: 2 max_octets: 32 }];
  optional PduSessionStatus pdu_session_status = 21 [(NAS.O) = { form: TLV iei: 0x50 min_octets: 2 max_octets: 32 }];
  optional MicoIndication mico_indication = 25 [(NAS.O) = { form: TV4 iei: 0x0B min_octets: 1 max_octets: 1 }];
  optional UeStatus ue_status = 27 [(NAS.O) = { form: TLV iei: 0x2B min_octets: 1 max_octets: 1 }];
  optional FiveGsMobileIdentity additional_guti = 28 [(NAS.O) = { form: TLV_E iei: 0x77 min_octets: 11 max_octets: 11 }];
  optional AllowedPduSessionStatus allowed_pdu_session_status = 29 [(NAS.O) = { form: TLV iei: 0x25 min_octets: 2 max_octets: 32 }];
  optional UeUsageSetting ue_usage_setting = 30 [(NAS.O) = { form: TLV iei: 0x18 min_octets: 1 max_octets: 1 }];
  optional FiveGsDrxParameters requested_drx_parameters = 31 [(NAS.O) = { form: TLV iei: 0x51 min_octets: 1 max_octets: 1 }];
  optional EpsNasMessageContainer eps_nas_message_container = 32 [(NAS.O) = { form: TLV_E iei: 0x70 min_octets: 1 max_octets: 65535 }];
  optional LadnIndication ladn_indication = 33 [(NAS.O) = { form: TLV_E iei: 0x74 min_octets: 0 max_octets: 808 }];
  optional PayloadContainerType payload_container_type = 34 [(NAS.O) = { form: TV4 iei: 0x08 min_octets: 1 max_octets: 1 }];
  optional PayloadContainer payload_container = 35 [(NAS.O) = { form: TLV_E iei: 0x7B min_octets: 1 max_octets: 65535 }];
  optional NetworkSlicingIndication network_slicing_indication = 36 [(NAS.O) = { form: TV4 iei: 0x09 min_octets: 1 max_octets: 1 }];
  optional FiveGsUpdateType five_gs_update_type = 38 [(NAS.O) = { form: TLV iei: 0x53 min_octets: 1 max_octets: 1 }];
  optional MobileStationClassmark2 mobile_station_classmark_2 = 39 [(NAS.O) = { form: TLV iei: 0x41 min_octets: 3 max_octets: 3 }];
  optional SupportedCodecList supported_codecs = 44 [(NAS.O) = { form: TLV iei: 0x42 min_octets: 3 max_octets: 255 }];
  optional NasMessageContainer nas_message_container = 45 [(NAS.O) = { form: TLV_E iei: 0x71 min_octets: 1 max_octets: 65535 }];
  optional EpsBearerContextStatus eps_bearer_context_status = 49 [(NAS.O) = { form: TLV iei: 0x60 min_octets: 2 max_octets: 2 }];
  optional ExtendedDrxParameters requested_extended_drx_parameters = 51 [(NAS.O) = { form: TLV iei: 0x6E min_octets: 1 max_octets: 2 }];
  optional GprsTimer3 t3324_value = 52 [(NAS.O) = { form: TLV iei: 0x6A min_octets: 1 max_octets: 1 }];
  optional UeRadioCapabilityId ue_radio_capability_id = 54 [(NAS.O) = { form: TLV iei: 0x67 min_octets: 1 max_octets: 255 }];
  optional MappedNssai requested_mapped_nssai = 55 [(NAS.O) = { form: TLV iei: 0x35 min_octets: 1 max_octets: 40 }];
  optional AdditionalInformationRequested additional_information_requested = 56 [(NAS.O) = { form: TLV iei: 0x48 min_octets: 1 max_octets: 1 }];
  optional WusAssistanceInformation requested_wus_assistance_information = 57 [(NAS.O) = { form: TLV iei: 0x1A min_octets: 1 max_octets: 1 }];
  optional N5gcIndication n5gc_indication = 58 [(NAS.O) = { form: TV4 iei: 0x0A min_octets: 1 max_octets: 1 }];
  optional NbN1ModeDrxParameters requested_nb_n1_mode_drx_parameters = 61 [(NAS.O) = { form: TLV iei: 0x30 min_octets: 1 max_octets: 1 }];
  optional UeRequestType ue_request_type = 62 [(NAS.O) = { form: TLV iei: 0x29 min_octets: 1 max_octets: 1 }];
  optional PagingRestriction paging_restriction = 67 [(NAS.O) = { form: TLV iei: 0x28 min_octets: 1 max_octets: 33 }];
  optional ServiceLevelAaContainer service_level_aa_container = 68 [(NAS.O) = { form: TLV_E iei: 0x72 min_octets: 1 max_octets: 65535 }];
  optional Nid nid = 69 [(NAS.O) = { form: TLV iei: 0x32 min_octets: 6 max_octets: 6 }];
  optional PlmnIdentity ue_determined_plmn_with_disaster_condition = 70 [(NAS.O) = { form: TLV iei: 0x16 min_octets: 3 max_octets: 3 }];
  optional PeipsAssistanceInformation requested_peips_assistance_information = 71 [(NAS.O) = { form: TLV iei: 0x2A min_octets: 1 max_octets: 1 }];
  optional GprsTimer3 requested_t3512_value = 73 [(NAS.O) = { form: TLV iei: 0x3B min_octets: 1 max_octets: 1 }];
  optional UnavailabilityInformation unavailability_information = 74 [(NAS.O) = { form: TLV iei: 0x3C min_octets: 1 max_octets: 7 }];
  optional Non3gppPathSwitchingInformation non_3gpp_path_switching_information = 75 [(NAS.O) = { form: TLV iei: 0x3F min_octets: 1 max_octets: 1 }];
  optional Aun3Indication aun3_indication = 76 [(NAS.O) = { form: TLV iei: 0x56 min_octets: 1 max_octets: 1 }];
  optional LpWuspsAssistanceInformation requested_lp_wusps_assistance_information = 77 [(NAS.O) = { form: TLV iei: 0x64 min_octets: 1 max_octets: 1 }];
  reserved 900 to 999;
}

message RegistrationReject {
  option (nascodec.v1.nas_message) = {
    name: "REGISTRATION REJECT"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.9"
    table: "8.2.9.1.1"
    message_type_code: 68
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 5
    optional_ie_count: 15
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  FiveGmmCause five_gmm_cause = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 }];
  optional GprsTimer2 t3346_value = 6 [(NAS.O) = { form: TLV iei: 0x5F min_octets: 1 max_octets: 1 }];
  optional GprsTimer2 t3502_value = 7 [(NAS.O) = { form: TLV iei: 0x16 min_octets: 1 max_octets: 1 }];
  optional EapMessage eap_message = 8 [(NAS.O) = { form: TLV_E iei: 0x78 min_octets: 4 max_octets: 1500 }];
  optional RejectedNssai rejected_nssai = 9 [(NAS.O) = { form: TLV iei: 0x69 min_octets: 2 max_octets: 40 }];
  optional CagInformationList cag_information_list = 10 [(NAS.O) = { form: TLV_E iei: 0x75 min_octets: 0 max_octets: 65535 }];
  optional ExtendedRejectedNssai extended_rejected_nssai = 11 [(NAS.O) = { form: TLV iei: 0x68 min_octets: 3 max_octets: 88 }];
  optional RegistrationWaitRange disaster_return_wait_range = 12 [(NAS.O) = { form: TLV iei: 0x2C min_octets: 2 max_octets: 2 }];
  optional ExtendedCagInformationList extended_cag_information_list = 13 [(NAS.O) = { form: TLV_E iei: 0x71 min_octets: 0 max_octets: 65535 }];
  optional GprsTimer3 lower_bound_timer_value = 14 [(NAS.O) = { form: TLV iei: 0x3A min_octets: 1 max_octets: 1 }];
  optional FiveGsTrackingAreaIdentityList forbidden_tais_for_the_list_of_five_gs_forbidden_tracking_areas_for_roaming = 15 [(NAS.O) = { form: TLV iei: 0x1D min_octets: 7 max_octets: 112 }];
  optional FiveGsTrackingAreaIdentityList forbidden_tais_for_the_list_of_five_gs_forbidden_tracking_areas_for_regional_provision_of_service = 16 [(NAS.O) = { form: TLV iei: 0x1E min_octets: 7 max_octets: 112 }];
  optional N3iwfIdentifier n3iwf_identifier = 17 [(NAS.O) = { form: TLV iei: 0x3E min_octets: 5 max_octets: 255 }];
  optional TnanInformation tnan_information = 18 [(NAS.O) = { form: TLV iei: 0x4D min_octets: 1 max_octets: 255 }];
  optional ExtendedFiveGmmCause extended_five_gmm_cause = 19 [(NAS.O) = { form: TLV iei: 0x62 min_octets: 1 max_octets: 1 }];
  optional AccessTechnologyUtilizationControl access_technology_utilization_control = 20 [(NAS.O) = { form: TLV iei: 0x63 min_octets: 2 max_octets: 3 }];
  reserved 900 to 999;
}
```

##### [nas_5gmm_ies.proto](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_ies.proto)

```protobuf
message Abba {
  option (nascodec.v1.nas_ie) = {
    name: "ABBA"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.10"
    table: "9.11.3.10.1"
    value_min_octets: 2
    value_max_octets: 255
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    definition_source: "3GPP TS 33.501 Release 19 (non-specific reference [24]; exact version not established; clause not cited by TS 24.501 V19.6.2)"
  };
  bytes value = 1 [(NAS.F) = { delegate: "R-DELEGATED-ABBA" source: DELEGATED }];
  reserved 2 to 20;
}

message NsagEntry {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-NSAG-ENTRY-ELEMENT"
  };
  uint32 length_of_nsag = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 5 hi: 196 length: "R-5GMM-NSAG-ENTRY-LENGTH" }];
  uint32 nsag_identifier = 2 [(NAS.F) = { at: 2 msb: 8 bits: 8 lo: 0 hi: 255 source: WIRE }];
  NsagSnssaiList snssai_list = 3 [(NAS.F) = { source: WIRE }];
  uint32 nsag_priority = 4 [(NAS.F) = { lo: 0 hi: 255 tail: "R-5GMM-NSAG-ENTRY-TRAILERS" source: WIRE }];
  optional NsagTaiList tai_list = 5 [(NAS.O) = { tail: "R-5GMM-NSAG-ENTRY-TRAILERS" source: WIRE }];
  reserved 6 to 25;
}

message NsagTaiList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-NSAG-TAI-LIST-ELEMENT"
  };
  uint32 length = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 7 hi: 112 length: "R-5GMM-NSAG-TAI-LIST-LENGTH" }];
  FiveGsTrackingAreaIdentityList tai_list = 2 [(NAS.F) = { source: WIRE }];
  reserved 3 to 22;
}

message PayloadContainer {
  option (nascodec.v1.nas_ie) = {
    name: "Payload container"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.39"
    table: "9.11.3.39.1"
    value_min_octets: 1
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    value_layout_rule_id: "R-5GMM-PAYLOAD-CONTAINER-LAYOUT"
  };
  optional PayloadContainerEventNotification event_notification = 1 [(NAS.C) = { check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: WIRE }];
  optional PayloadContainerMultiplePayloads multiple_payloads = 2 [(NAS.C) = { check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: WIRE }];
  optional bytes payload_content = 3 [(NAS.C) = { delegate: "R-5GMM-PAYLOAD-CONTAINER-DELEGATED-CONTENT" check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: DELEGATED }];
  reserved 4 to 23;
}

message PayloadContainerType {
  option (nascodec.v1.nas_ie) = {
    name: "Payload container type"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.40"
    table: "9.11.3.40.1"
    value_min_octets: 1
    value_max_octets: 1
    repetition: NAS_IE_REPETITION_NOT_REPEATED
  };
  PayloadContainerTypeValue payload_container_type_value = 1 [(NAS.F) = { at: 1 msb: 4 bits: 4 source: WIRE }];
  reserved 2 to 21;
}

message LadnInformationEntry {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-LADN-INFORMATION-ENTRY-LAYOUT"
  };
  uint32 length_of_dnn_value = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 1 hi: 100 length: "R-5GMM-LADN-INFORMATION-DNN-LENGTH" }];
  bytes dnn_value = 2 [(NAS.F) = { lo: 1 hi: 100 source: WIRE }];
  uint32 length_of_tracking_area_identity_list = 3 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 7 hi: 112 length: "R-5GMM-LADN-INFORMATION-TAI-LENGTH" tail: "R-5GMM-LADN-INFORMATION-TAI-TRAILER" }];
  FiveGsTrackingAreaIdentityList tracking_area_identity_list = 4 [(NAS.F) = { tail: "R-5GMM-LADN-INFORMATION-TAI-TRAILER" source: WIRE }];
  reserved 5 to 24;
}

message ConsecutiveTacList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-TAI-LIST-CONSECUTIVE-LAYOUT"
  };
  PlmnIdentity plmn = 1 [(NAS.F) = { source: WIRE }];
  TrackingAreaCode first_tac = 2 [(NAS.F) = { source: WIRE }];
  reserved 3 to 22;
}
```

##### [nas_5gsm_ies.proto](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto)

```protobuf
message QosRule {
  uint32 qos_rule_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 0 hi: 255 source: WIRE }];
  uint32 length_of_qos_rule = 2 [(NAS.F) = { at: 2 msb: 8 bits: 16 length: "R-LENGTH-QOSRULE" }];
  QosRuleOperationCode rule_operation_code = 3 [(NAS.F) = { at: 4 msb: 8 bits: 3 source: WIRE }];
  bool dqr = 4 [(NAS.F) = { at: 4 msb: 5 bits: 1 source: WIRE }];
  uint32 number_of_packet_filters = 5 [(NAS.F) = { at: 4 msb: 4 bits: 4 lo: 0 hi: 15 count: "R-COUNT-QOSRULE-PACKET-FILTERS" }];
  oneof packet_filter_list {
    PacketFilterIdentifiers packet_filter_identifiers = 6 [(NAS.C) = { selector: "rule_operation_code" }];
    PacketFilterList packet_filters = 7 [(NAS.C) = { selector: "rule_operation_code" }];
  }
  optional uint32 qos_rule_precedence = 8 [(NAS.C) = { lo: 0 hi: 255 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 8 }];
  optional bool segregation = 9 [(NAS.C) = { at: 1 msb: 7 bits: 1 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 9 }];
  optional uint32 qos_flow_identifier = 10 [(NAS.C) = { at: 1 msb: 6 bits: 6 lo: 1 hi: 63 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 10 }];
  reserved 11 to 31;
}

message PacketFilterList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-PACKET-FILTER-LIST-LAYOUT"
  };
  repeated PacketFilter packet_filters = 1 [(NAS.F) = { layout: "R-PACKET-FILTER-ELEMENT" }];
}

message ExtendedProtocolConfigurationOptions {
  option (nascodec.v1.nas_ie) = {
    name: "Extended protocol configuration options"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.4.6"
    table: "9.11.4.6"
    value_min_octets: 1
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    definition_source: "3GPP TS 24.008 V19.5.0 clause 10.5.6.3A"
    value_layout_rule_id: "R-EPCO-CONTAINER-LAYOUT"
  };
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 1
      value: 1
    }
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 7
      bit_width: 4
      value: 0
    }
  };
  uint32 configuration_protocol = 1 [(NAS.F) = { at: 1 msb: 3 bits: 3 source: WIRE }];
  repeated ProtocolConfigurationOption protocol_options = 2 [(NAS.F) = { layout: "R-EPCO-PROTOCOL-OPTION-LAYOUT" }];
  repeated AdditionalParameter additional_parameters = 3 [(NAS.F) = { layout: "R-EPCO-ADDITIONAL-PARAMETER-LAYOUT" }];
  reserved 4 to 15;
}

message ProtocolConfigurationOption {
  uint32 protocol_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 16 source: WIRE }];
  uint32 length = 2 [(NAS.F) = { at: 3 msb: 8 bits: 8 length: "R-LENGTH-PCO-OPTION-CONTENTS" width: "R-EPCO-PROTOCOL-OPTION-LENGTH-WIDTH" }];
  bytes contents = 3 [(NAS.F) = { delegate: "R-DELEGATED-PCO-UNIT-CONTENTS" source: WIRE }];
}

message AdditionalParameter {
  uint32 container_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 16 source: WIRE }];
  uint32 length = 2 [(NAS.M) = { at: 3 bits: 8 length: "R-LENGTH-EPCO-ADDITIONAL-CONTENTS" width: "R-EPCO-CONTAINER-LENGTH-WIDTH" }];
  oneof value {
    EpcoSupportIndicator qos_rules_two_octet_length_support = 3 [(NAS.F) = { selector: "container_identifier" code: 0x0023 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    EpcoSupportIndicator qos_flow_descriptions_two_octet_length_support = 4 [(NAS.F) = { selector: "container_identifier" code: 0x0024 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    ServiceLevelAaContainer service_level_aa_container = 5 [(NAS.F) = { selector: "container_identifier" code: 0x0041 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    UnknownAdditionalParameter unknown = 15 [(NAS.F) = { selector: "container_identifier" }];
  }
}

message EcsAddress {
  option (nascodec.v1.nas_ie) = {
    name: "ECS address"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.4.34"
    table: "9.11.4.34.1"
    value_min_octets: 5
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    value_layout_rule_id: "R-ECS-ADDRESS-LAYOUT"
    spec_conflicts {
      id: "C-ECS-ADDRESS-TYPE-NIBBLE-ORDER"
      clause: "3GPP TS 24.501 V19.6.2 clause 9.11.4.34, table 9.11.4.34.1"
      clause_assertion: "Table 9.11.4.34.1 places the type of ECS address in bits 1 to 4 of octet 4 and the type of spatial validity condition in bits 5 to 8 of octet 4."
      table: "3GPP TS 24.501 V19.6.2 figure 9.11.4.34.1"
      table_assertion: "Figure 9.11.4.34.1 draws the type of ECS address in the left (more significant) nibble of octet 4 and the type of spatial validity condition in the right (less significant) nibble."
      schema_resolution: "The schema follows the explicit bit positions of table 9.11.4.34.1: type of ECS address in bits 4 to 1 (bit_msb 4, width 4) and type of spatial validity condition in bits 8 to 5 (bit_msb 8, width 4) of value octet 1."
      validator_treatment: NAS_SPEC_CONFLICT_TREATMENT_DO_NOT_ENFORCE_PENDING_REVIEW
      rule_ids: "R-ECS-ADDRESS-LAYOUT"
    }
  };
  EcsAddressType type_of_ecs_address = 1 [(NAS.F) = { at: 1 msb: 4 bits: 4 source: WIRE }];
  EcsSpatialValidityConditionType type_of_spatial_validity_condition = 2 [(NAS.F) = { at: 1 msb: 8 bits: 4 source: WIRE }];
  oneof ecs_address {
    EcsIpv4Address ipv4_address = 3 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsIpv6Address ipv6_address = 4 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsFqdnAddress fqdn_address = 5 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsUnspecifiedAddressInformation unspecified_address_information = 6 [(NAS.C) = { selector: "type_of_ecs_address" }];
  }
  optional EcsGeographicalValidityContents geographical_validity_contents = 7 [(NAS.C) = {}];
  optional EcsTrackingAreaValidityContents tracking_area_validity_contents = 8 [(NAS.C) = {}];
  optional EcsCountryWideValidityContents country_wide_validity_contents = 9 [(NAS.C) = {}];
  optional EcsInformationIndicators information_indicators = 10 [(NAS.C) = {}];
  optional EcsAuthenticationMethods ecs_authentication_methods = 11 [(NAS.C) = {}];
  optional EcsSupportedPlmnsInformationList ecs_supported_plmns_information_list = 12 [(NAS.C) = {}];
  reserved 13 to 32;
}

message EcsInformationIndicators {
  option (nascodec.v1.nas_wire) = {
    value_octets: 1
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 6
      value: 0
    }
  };
  bool ecs_authentication_methods_indicator = 1 [(NAS.F) = { at: 1 msb: 1 bits: 1 source: WIRE }];
  bool ecs_supported_plmns_information_list_indicator = 2 [(NAS.F) = { at: 1 msb: 2 bits: 1 source: WIRE }];
  reserved 3 to 22;
}

message Tmgi {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-MBS-TMGI-SESSION-ID-LAYOUT"
  };
  uint32 length_of_tmgi_contents = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 3 hi: 6 length: "R-LENGTH-TMGI-CONTENTS" }];
  bytes mbms_service_id = 2 [(NAS.F) = { at: 2 msb: 8 bits: 24 delegate: "R-DELEGATED-TMGI" source: WIRE }];
  optional bytes mcc_mnc = 3 [(NAS.C) = { at: 5 msb: 8 bits: 24 delegate: "R-DELEGATED-TMGI-MCC-MNC" source: DELEGATED }];
}

message Ipv4ConnectionInformation {
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 6
      value: 0
    }
    layout_rule_id: "R-IPV4-CONNECTION-INFORMATION-LAYOUT"
  };
  bool ipv4_address_present = 1 [(NAS.F) = { at: 1 msb: 1 bits: 1 source: WIRE }];
  bool ipv4_port_range_present = 2 [(NAS.F) = { at: 1 msb: 2 bits: 1 source: WIRE }];
  optional bytes ipv4_address = 3 [(NAS.C) = { bits: 32 source: WIRE }];
  optional uint32 number_of_ipv4_port_ranges = 4 [(NAS.C) = { bits: 8 count: "R-COUNT-NON-3GPP-IPV4-PORT-RANGES" }];
  repeated PortRange ipv4_port_ranges = 5 [(NAS.F) = { layout: "R-NON-3GPP-DEVICE-PORT-RANGE-ELEMENT" counted_by: "number_of_ipv4_port_ranges" }];
}
```
