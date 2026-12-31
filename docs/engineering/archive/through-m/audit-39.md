[Study index](README.md) · [Original lines 2283–2362](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2283-L2362) · Historical evidence only


<a id="inherit-nas"></a>
### 4.1.39 Inherited bounds and flat headers · PROPOSED

#### Scope and method

Fix the [previous field comparison](audit-38.md#syntax-nas) at `6b9cfd4`. The nine source files used in the isolated CI branch match that snapshot. Match every field by qualified owner and tag. Preserve name, type, native presence, oneof membership, reservations and declaration order. A type-level interval is a value-octet default only on a direct message IE. A prefix supplies options on existing fields. Neither operation inserts a PB field. Read [the type inventory](inherit-inventory-v8.csv), [candidate declarations](inherit-fields-v8.csv) and [use sites](inherit-domains-v8.csv) together.

The 461 owners include 58 messages, 177 IE definitions, 224 nested structures and 2 auxiliary types. All 1,930 fields participate, including 9 storage-only fields. Of 177 IE types, 164 have direct occurrences and 13 do not. TimeDuration has no type interval. Do not invent a default for it. The inventory column `unconditional` means only that all observed direct ranges match. It confers no execution permission.

#### Cumulative authoring cost

Count supplied field metadata scalars and extension markers as before. Include one prefix selection per message starting at H2. The per-field columns exclude this shared marker. The type totals include it. Hold the registry and existing type declarations fixed.

| Variant | Values | Saved at this step |
|---|---:|---:|
| Original source | 14,149 | — |
| H0 · Previous Slot | 9,574 | 4,575 |
| H1 · Independent endpoints | 8,777 | 797 |
| H2 · Shared prefix | 7,213 | 1,564 |
| H3 · Inner bit source | 6,516 | 697 |

H3 compared with H0 saves 31.94% and 53.95% against the original field metadata count. It contains 6,458 field values plus 58 prefix selections. Compare 1,351 shorter field declarations, 577 equal and 2 longer by scalar count. The [13 template rows](inherit-prefixes-v8.csv) cost another 90 parameter and mode values if stored once. Charging three signature values per row and three template identifiers as well yields 6,648. This is a sensitivity estimate. It excludes compiler logic, imports and other common metadata. It does not predict runtime memory or encoding time.

H1 uses 427 sites. Both endpoints match at 378. A strict subset appears at 46. Three have an upper endpoint above the type maximum. Of the 49 differing rows, 12 supply only a minimum, 29 only a maximum and 8 both. Of 854 endpoints, 57 remain explicit. Among direct types, 152 always match and 12 have overrides. Another experiment could move the single observed frame of each of 78 reused types into a default. This replaces 255 assignments with 78, a theoretical saving of 177. Keep frames visible. There are 18 multi-frame types and 20 types with multiple distinct nonempty IEIs. A new use can differ even when existing uses agree.

H2 uses [37 MM, 20 SM and one protected prefix](inherit-headers-v8.csv). Their first 233 fields cost 1,630 markers and parameters before factoring. Four SM fields in PduSessionModificationRequest retain `multiplicity: UNSET`. Their four F markers and four arguments cost 8. The 8 additional spare halves outside the prefixes stay local. Rejecting a substituted tag at the third field in each signature caught all 58 mutations in the static check.

H3 defaults an unframed bit field with neither a length nor a count rule to WIRE. Preserve explicit DELEGATED and explicit sources on derived links. Remove 699 redundant WIRE values. Add ABSENT to preserve the lack of source metadata on ProtocolDescriptionEntry.flags and its RTP header extension information. ABSENT here concerns metadata only. Neither field becomes absent on the wire by this annotation.

#### Counterexamples and bounds

ABBA inherits 2–255 at all three sites. Authentication Request uses LV. Authentication Result and Security Mode Command use TLV with IEI 0x38. The EAP type has a 4–1501 envelope. Of 22 occurrences, 21 use 4–1500 and RelayAuthenticationRequest uses 5–1501. For RegistrationRequest.additional_guti the type range 1–65535 contracts to 11–11. Blind inheritance would admit 65,534 extra scalar lengths at this site alone. See [Authentication Request](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.1) and the [EAP definition](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.2).

For each site scan zero through one above the greatest of the two declared maxima and the physical cap. Fixed frames use their fixed extent. The 8,376,965 site/length pairs give no difference after expansion. Of these 5,563,501 pass the interval and cap checks. Replacing every occurrence by the type alone changes 393,502 raw decisions. After the cap, 48 sites admit 393,499 extra pairs with none lost. These counts exclude structural reachability. There are four cap conflicts. Preserve the [existing framing holds](audit-19.md#extent-audit). The three LV-E rows exceed 65535 by one. The remaining LV row, Relay Key Request, matches its type at 21–65536 yet exceeds 255 by 65,281. The [message table](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34) and [Type 6 statement](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) still need reconciliation. Keep the reported interval, carrier capacity and release decision distinct.

<a id="inherit-pb"></a>
#### Compiled example and evidence

Import [nas_compact.proto](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/nas_compact.proto) beside the original options. The candidate adds a message extension and a source enum member to the [previous field proposal](audit-38.md#syntax-pb). This example omits explanatory message policy strings for display. The [CI fixture](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/fields.csv) retains the original enclosing options. AuthenticationRequest falls from 65 to 27, RegistrationRequest from 263 to 147. The flat public members remain directly accessible.

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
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
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
  reserved 900 to 999;
}
```

[GitHub Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52549175460) ran the [comparison](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/compare.py) at `d6a1651` on Ubuntu 24.04 with protoc 3.21.12, Python 3.12.3 and protobuf 4.21.12. From the checkout run `/usr/bin/python3 experiments/poc/nas-defaults/compare.py` with those dependencies. Failure means an input, compilation, API or observation mismatch. The script builds the two trees separately in temporary directories. It compares 461 module/class identities and option-stripped message shapes and 1,930 field probes in independent interpreters. It checks assignment, presence queries, active arms, deterministic PB bytes, reparse and clear. Reconstructing from compiled options matches 1,930 normalized field records, 427 sites, 489 ordinary condition links and 8 separately scoped aliases. Raw custom option descriptors differ. Protobuf also collapses an implicit enum zero and explicit NONE. The text comparison preserves 5 omissions separately.

The negative fixture changes field 3 from uint32 to a wrapper containing field 1. At value 1 the PB bytes change from `18 01` to `1A 02 08 01`. Keep the original scalar when preserving the Python interface. Only the logical width may be factored.

#### Directional checks

At each compiled site probe zero, both endpoints and their neighbors, the carrier maximum and its successor. Use only representable Decode indicators and fixed extents. Test full and one-short value regions when possible. Encode checks representability before range. Decode observes the carrier before the range and remaining span. Count a shared half octet once in isolation. Each event requests one work unit and the applicable octets. Sweep work from zero through path cost. Probe zero, each cumulative octet cost and one below it. Add sibling success and late parent failure after local success.

For 3,735 Decode and 2,567 Encode inputs, 235,380 comparisons agree on event sequence, first error, retained usage, committed cursor and publication. Reversing budget priority changes 34,429 outcomes. Separately replay the [230 prior inputs](inherit-traces-v8.csv) against expanded fields with original rules (B_diff) and reconstructed rules (C_diff). Both match across 21,831 budget combinations per comparison. These are bounded models sharing tariffs. They exclude complete NAS execution, concrete delegate behavior, generated stubs and other platforms. For subsequent stub checks see the [surface study](audit-40.md#surface-nas). See [IH-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#inherit-proof).
