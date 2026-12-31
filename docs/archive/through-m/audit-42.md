[Study index](README.md) · [Original lines 2641–2726](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2641-L2726) · Historical evidence only


<a id="scalar-nas"></a>
### 4.1.42 Common options and presence inference · PROPOSED / finite tests

R is ca-schemas `73b5a7c`, Schema 2.4.0, Registry v8. P is the [packed baseline](audit-41.md#bit-nas). [U](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#scalar-author) moves field facts into public options and recovers empty roles. S also substitutes a local octet parameter. Keep the [rule language study](audit-38.md#syntax-nas) separate. All 833 rules stay in place. No correction to a disputed protocol relation enters this comparison.

#### Population and reduction

[461 owners](scalar-types-v8.csv) include 58 messages, 177 IEs and 226 supporting types. Retain 3 empty definitions. The [1,930 field pairs](scalar-fields-v8.csv) contain 737 message references including 94 repeated fields, 258 enum fields, 386 uint32, 5 uint64, 362 bool, 181 bytes and 1 string. Preserve 35 actual oneof groups. Compare all 427 direct IE sites.

| Step | Field characters | With PACK | Top-level proto bytes | Descriptor bytes with imports |
|---|---:|---:|---:|---:|
| P | 153,101 | 154,425 | 1,785,546 | 1,016,398 |
| Remove empty roles only | 151,331 | 152,655 | — | — |
| Then use WIRE only for common facts | 150,987 | 152,311 | — | — |
| U including BITS | 150,607 | 151,931 | 1,783,477 | 1,016,038 |
| S including octet conversion | 150,576 | 151,900 | 1,783,474 | 1,016,065 |

Count each single-line field without indentation, comments or line terminator. The 55 PACK declarations add 1,324 characters. Unchanged prefix and type options enter the source byte column only. Intermediate rows measure text. U shortens 462 fields across 177 owners. The other 1,468 stay identical. Savings are 1,770 + 344 + 380 = 2,494 characters or 1.62% including PACK. Counts over 80, 100 and 120 characters change from 891, 548 and 268 to 880, 544 and 268. P95 stays at 150. Long rule identifiers remain.

Of 800 F aggregates, 344 move to common syntax. WIRE covers 306 fields across 73 bool, 113 uint32, 2 uint64, 82 enum, 32 bytes and 4 nested windows. BITS covers 38 widths across 23 uint32, 1 uint64 and 14 enum fields. The nested windows carry RemoteUePortRange. Their children keep their own layout. Of 185 bound pairs, 170 constrain unsigned fields and 15 belong to bytes. Preserve units. Only 57 pairs move to WIRE.

Classify the remaining 456 F fields by the first property outside the common set in declaration order. Layout accounts for 93, delegation 105, length 75, count 23, tail 12, selector/code/origin 76, source 66, multiplicity 4, decode-only 1 and enclosing width 1. This partition avoids double counting. It gives an upper bound for this design. It does not establish minimal syntax.

U leaves 515 bare fields, 344 public options and 1,071 NAS field options comprising 76 M, 370 O, 169 C and 456 F. NAS occurrences fall from 1,533 to 1,071. All annotated fields fall from 1,533 to 1,415. The field extension vocabulary grows from 4 to 6. Retain 2 message options and 5 existing outer option names. All [29 property names](scalar-params-v8.csv) remain, with 5 shared. Counting one per extension, aggregate property, PREFIX and PACK gives P = 1,533 + 3,454 + 58 + 55 = 5,100 and U = 1,415 + 2,625 + 791 + 58 + 55 = 4,944. Counting the 38 direct BITS values again gives 4,982. No width fact disappears.

#### Where to stop

Among 66 bytes fields with explicit widths, the [32 substitutions](scalar-sizes-v8.csv) all need an anchor. Of the rest, 32 carry delegation or selection and 2 carry C alone with width. For N3iwfIpv4v6Address.ipv4_address, S rewrites `at: 1 bits: 32` as `at: 1 size: 4`. It saves 31 field characters and 3 source bytes over U. The descriptor grows by 27 bytes. FiveGsmCapability.spare_octets starts at 4 with an 80-bit span under a parent allowing 1 to 13 octets. Treating that capacity as a required 10-octet value would erase short forms. Keep U.

[118 empty roles](scalar-roles-v8.csv) cost 15 characters each. Of 579 native optional fields, 478 are O, 99 are C and 2 are M. Guessing O misclassifies 101. Of 489 target bindings, 179 are C, 285 are O and 25 are F. Guessing C misclassifies 310. Ordinary message presence also occurs for RemoteUeContext fields 5 and 6 without the optional label.

* Under the [U admission rule](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-scalar), recover O for 72 FiveGmmCapability, 20 FiveGsNetworkFeatureSupport and 16 UeSecurityCapability slots. For example, `optional bool eea7 = 17;` keeps explicit false distinct from absence.
* Recover C in Non3gppDelayBudgetEntry for 1 field, in ReceivedMbsInformation for 3 and in EcsAddress for 6. The ECS result includes the disputed indicator relation. Restore explicit roles and rerun admission when revising that relation. Reproducing v8 does not resolve the protocol issue.

The following complete owners use the imports, sibling types and registry of the compiled module. The AMF set identifier crosses an octet boundary. The last packet-filter field receives its guard through `R-NON-3GPP-DELAY-BUDGET-PACKET-FILTERS`. The preceding count and element declarations retain their links.

```protobuf
message FiveGsGutiIdentity {
  option (NAS.PACK) = LOW;
  uint32 mcc_digit_1 = 1 [(BITS) = 4];
  uint32 mcc_digit_2 = 2 [(BITS) = 4];
  uint32 mcc_digit_3 = 3 [(BITS) = 4];
  uint32 mnc_digit_3 = 4 [(BITS) = 4];
  uint32 mnc_digit_1 = 5 [(BITS) = 4];
  uint32 mnc_digit_2 = 6 [(BITS) = 4];
  uint32 amf_region_id = 7 [(BITS) = 8];
  uint32 amf_set_id = 8 [(WIRE) = { at: 5 bits: 10 }];
  uint32 amf_pointer = 9 [(WIRE) = { at: 6 msb: 6 bits: 6 }];
  uint32 five_g_tmsi = 10 [(WIRE) = { at: 7 bits: 32 }];
  reserved 11 to 30;
}

message Non3gppDelayBudgetEntry {
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 3
      bit_msb: 8
      bit_width: 6
      value: 0
      spec_ref: "TS 24.501 figure 9.11.4.37.2"
      notes: "bits 8..3 of the flag octet are spare and coded as zero"
    }
  };
  uint32 non_3gpp_delay_budget_value = 1 [(WIRE) = { at: 1 bits: 16 }];
  bool packet_filter_present = 2 [(WIRE) = { at: 3 msb: 1 }];
  bool qfi_present = 3 [(WIRE) = { at: 3 msb: 2 }];
  optional uint32 number_of_qfis = 4 [(NAS.C) = { bits: 8 count: "R-COUNT-DELAY-BUDGET-QFIS" }];
  repeated QosFlowIdentifierValue qfis = 5 [(NAS.F) = { layout: "R-NON-3GPP-DELAY-BUDGET-QFI-ELEMENT" counted_by: "number_of_qfis" }];
  optional PacketFilterList packet_filters = 6;
}
```

<a id="scalar-tests"></a>
#### Reproduction and limits

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52560270367) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52560270367/artifacts/18159299673) · [Workflow](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/.github/workflows/nas-defaults.yml) · [WIRE / BITS](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/nas_scalar.proto) · [R / P / U / S](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/scalars.py) · [SIZE / O / C](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/size_probe.py) · [Masks](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/scalar_vectors.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/navigate.py)

The workflow compiles four isolated trees with protoc 3.21.12. Compare generated Python identities for 461 classes, 1,930 field probes and 501 top-level stub class ASTs. Compare normalized metadata and IE sites with R. All match. The 28 raw MSB differences after reconstruction are inherited from P. A missing high bit at an anchor defaults to 8. Raw options, comments and serialized descriptors are outside the equality claim. The compiled rule file matches byte for byte.

Pyright 1.1.405 resolves 461 classes and 1,929 direct fields per P, U and S tree. `FiveGsRegistrationType.for` needs a helper because of the Python keyword. Buf 1.76.0 resolves 344 public option uses, 791 public properties, 1,184 NAS extensions, 2,625 NAS properties, 427 IE references, 310 other message references, 436 forms and 55 PACK values in each of U and S. These are definition requests to language servers. GUI behavior and direct Python-to-proto navigation remain untested.

* In an isolated SIZE fixture, accept 4 octets, 4 elements, 9 bits stored in 2 bytes and 0 octets with explicit units. Reject integer SIZE, octets on a list and a missing unit in the semantic check. PB accepts a short token. The constraint requires a separate check. Also reject 8 role and 6 width or unit mutations.
* In U, round-trip 324 Boolean presence states and 20 message states through PB. Check 80 abstract guard cells and reject 40 lost-evidence mutations. Independently read the target predicates from each compiled registry. Enumerate PRESENT and the full numeric operand widths including reserved codes. The 10 guards yield 908 assignments with 126 true. Both directions and both presence values give 3,632 matching local decisions. Dropping the relation admits 1,816 extra cells. These include potentially unreachable combinations. They do not count legal packets.

For each of U and S, reproduce P's bit inventory. Repeat [the mask experiment](audit-41.md#bit-tests) for 474,880 extractions and 14,968 writes. The 372,805 local budget cuts and 235,380 envelope cuts agree on the observed outcomes. Reversing priority changes 18,392 local outcomes. Double charging changes 2,500 targeted outcomes. These checks share an observer. They cover local consumption, first failure and publication within the model. Full engine equivalence, malformed-message composition, runtime refinement and [SC-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#scalar-proof) remain open.
