[Study index](README.md) · [Original lines 2363–2547](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2363-L2547) · Historical evidence only


<a id="surface-nas"></a>
### 4.1.40 Comparing three complete PB surfaces · PROPOSED / finite tests

#### Scope and reproducibility

R denotes the pinned Schema 2.4.0 at ca-schemas `73b5a7c` with Registry v8. Keep all 833 rules and the [H3 defaults](audit-39.md#inherit-nas). Only the authoring surface varies across A, B and C. The [converter](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/surfaces.py) builds independent import trees. It replaces every field option from [the H3 declarations](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/fields.csv) and preserves surrounding definitions. Join by source, owner and tag. Check the name too. The 1,930 rows span 458 nonempty owners. Include three empty messages from the descriptors to reach 461. The 436 framed declarations include 427 direct IE sites.

[CI run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52554993514) · [Workflow](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/.github/workflows/nas-defaults.yml) · [Navigation probes](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/navigate.py) · [Field ledger](surface-fields-v8.csv) · [Compiler diagnostics](surface-errors-v8.csv)

Run the following from the verification commit on Ubuntu with its recorded dependencies. The CI artifact [`nas-surfaces`](https://github.com/odango-chan/jiesheng-codec/actions/runs/52554993514/artifacts/18159765363) carries the source trees and stubs. Regenerate after expiry. Compile each variant alone. They reuse the same option numbers for different descriptors. The [language proposal](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#surface-author) selects one spelling for review.

```sh
P=experiments/poc/nas-defaults
/usr/bin/python3 "$P/surfaces.py" trial
/usr/bin/python3 "$P/navigate.py" trial py
/usr/bin/python3 "$P/navigate.py" trial buf
```

#### Length and review effort

Use single-line ASCII declarations without indentation or newline. Count through the semicolon. Percentiles use nearest rank. Count quoted strings as single tokens, words as tokens and each remaining non-space symbol separately. Width, repeated names and tokens are proxies. No human reading time or preference was measured. Source bytes sum the top-level schema directory, including the changing option definition and fixed rules. They exclude the unchanged imported options outside it. Descriptor bytes include imports.

| Metric | A · aggregate | B · dotted | C · split |
|---|---:|---:|---:|
| Field characters | 165,044 | 163,558 | 181,382 |
| Framed subset | 42,128 | 39,485 | 42,088 |
| Median / P95 / max | 79 / 153 / 288 | 78 / 153 / 288 | 88 / 173 / 313 |
| Over 80 / 100 / 120 | 936 / 564 / 298 | 904 / 539 / 293 | 1,155 / 690 / 406 |
| Tokens | 41,594 | 41,502 | 52,474 |
| Field extension occurrences | 1,699 | 1,699 | 5,056 |
| Fields with multiple extensions | 0 | 0 | 1,537 |
| Option definition bytes | 1,691 | 2,830 | 1,771 |
| Source bytes | 1,795,879 | 1,795,532 | 1,812,297 |
| Descriptor bytes | 1,019,669 | 1,021,759 | 1,023,472 |

Relative to A, B shortens 561 fields and lengthens 297. It saves 2,643 characters on framed fields and adds 1,157 elsewhere. Its net saving is 1,486 characters (0.90%) or 347 bytes with the option file. C shortens 495 and lengthens 1,204. Its net cost is 16,338 characters (9.90%). Of 854 explicit bit widths, just six are the only parameter. All six still carry a conditional role. Keep the coordinates where supplied. A width alone cannot place a shared carrier.

<a id="surface-pb"></a>
#### Complete declarations in the existing message module

Each block replaces the same type in `nas_5gmm.proto` with an additional `import "nas_compact.proto";` for its variant. The original policy strings below document the old extension. They remain unchanged as migration evidence. Rewrite their option references and migrate reflection consumers before adopting a new option package. Keep provenance separately. The experiment excludes clause, table, delegation prose, notes and reference strings from field equality.

#### A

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
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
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
}
```

#### B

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
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };

  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M).V = { at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M).V = { min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M).LV = {}];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O).TV = { iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O).TLV = { iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O).TLV_E = { iei: 0x78 max_octets: 1500 }];
}
```

#### C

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
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };

  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = V, (NAS.AT) = 4, (NAS.MSB) = 4, (NAS.BITS) = 4];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = V, (NAS.MIN_OCTETS) = 1, (NAS.MAX_OCTETS) = 1, (NAS.AT) = 4, (NAS.MSB) = 8, (NAS.BITS) = 4, (NAS.ROLE) = SPARE, (NAS.SOURCE) = WIRE];
  Abba abba = 7 [(NAS.M) = LV];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = TV, (NAS.IEI) = 0x21];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = TLV, (NAS.IEI) = 0x20];
  optional EapMessage eap_message = 10 [(NAS.O) = TLV_E, (NAS.IEI) = 0x78, (NAS.MAX_OCTETS) = 1500];
}
```

#### Diagnostics and the discriminating counterexample

Compile one mutation per file with an independent positive control. Use the first diagnostic on the mutated line. All three reject 8 of 13 cases. Seven are shared failures (unknown host type, tag zero, unknown extension, bad form, unknown property, nonnumeric identifier, duplicate identifier). Four shared acceptances require separate checks (missing tag, tag 256, two roles and width zero). A and C reject a repeated form. B rejects an identifier on LV because Body has no identifier property. The [39 rows](surface-errors-v8.csv) preserve statuses and columns.

```protobuf
uint32 test = 1 [(NAS.O).TLV = { iei: 33 }, (NAS.O).TV = { iei: 33 }];
```

With protoc 3.21.12 this compiles. Python `WhichOneof("kind")` reports only TV. The normalized object cannot establish unique source selection. Check raw assignments before merging. This concerns the option carrier. It does not disqualify a value-level ASN.1 CHOICE. For the unknown property, nonnumeric identifier and duplicate identifier, A reports column 28 each time, B reports 32 each time and C reports 33, 45 and 49. These are positions in the precise single-line fixtures. C localizes the offending option more narrowly at the cost of repeated qualifiers.

#### Generated access and IDE navigation

On Ubuntu 24.04 use protoc 3.21.12 with `--python_out` and `--pyi_out`, Python 3.12.3 and protobuf 4.21.12. Run each import closure in a fresh interpreter. Match 461 class identities and option-stripped message descriptors. For every field check the tag, presence behavior, grouping, assignment, deterministic serialization, parse and clear. All 1,930 probes match R per candidate. All 501 class definitions in the five generated stub modules have identical syntax trees across variants. The count includes generated classes outside the message set. Imports and extension helpers may differ.

Use `textDocument/definition` over stdio. Pyright 1.1.405 resolves 461 classes and 1,929 direct fields in each of R, A, B and C to the expected stub file, line and symbol. The exception predates conversion. Field 2 of FiveGsRegistrationType is named `for`. Python rejects `x.for` and the stub lacks that annotated member. The test uses `setattr` and reads false and true through the following typed helper. One additional request per tree resolves to the helper. No public rename is proposed.

```python
from nas_5gmm_ies_pb2 import FiveGsRegistrationType

def get_for(x: FiveGsRegistrationType) -> bool:
    return getattr(x, "for")
```

Buf 1.76.0 resolves the tested PB references in the following table. Each target must be in the correct file and start with the expected symbol. Type references also check the defining line. Extensions include 58 prefixes. Parameter probes count lowercase names, including form in A. C puts property names in extensions. The form probes cover actual framing values, excluding INNER. These are separate server queries. No direct jump from a Python reference into a proto file, editor UI, completion quality or other operating system was tested.

| Reference hits / queries | A | B | C |
|---|---:|---:|---:|
| IE type | 427/427 | 427/427 | 427/427 |
| Other message type | 310/310 | 310/310 | 310/310 |
| Extension | 1,757/1,757 | 1,757/1,757 | 5,114/5,114 |
| Parameter | 4,759/4,759 | 4,323/4,323 | — |
| Frame | 436/436 | 436/436 | 436/436 |

#### Cross-language boundaries and decision

[Generated consumers](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/consumers.py) compile with javac 17 and g++ 13 in C++17 mode. For R, A, B and C, each language resolves all 461 generated types. Each consumes 1,930 single-field vectors from the Python baseline, finds the expected field by tag and name, checks presence or list size and reserializes identical PB bytes. The sole empty Python probe assigns zero to `PayloadContainerEventNotificationIndicator.type_of_event_notification_indicator`. Its enum reserves 1 through 255. Substitute 1 only in the cross-language vectors to observe unknown-enum transport. This value must not be used as a positive NAS witness. The tests cover PB message interoperability. Extension reflection, JSON, application binaries, NAS wire bytes, Rust and Go require separate evidence.

Each candidate reproduces the normalized field metadata, 427 site projections, 489 ordinary condition references and eight aliases. For each comparison, the [same local model](audit-39.md#inherit-pb) reports no difference over 3,735 Decode inputs, 2,567 Encode inputs and 235,380 budget cuts. Reversing priority changes 34,429 results. No new execution rights follow. Retain all four length conflicts, delegated boundaries, incomplete rules and external semantic conditions. The field projection shares a reconstruction function. Full NAS engine validation and [proof](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#surface-proof) remain open.

Prefer A. It keeps the existing H3 spelling, has one grouped option per annotated field, rejects repeated forms within that aggregate and yields the smallest candidate descriptor. Choose source-aware checks for ambiguous assignments across aggregates. Reconsider B only with pre-merge checks and measured editorial benefit. C is useful for isolated property diagnostics. Its expansion on multi-parameter sites argues against adopting it globally. No decision authorizes a migration.
