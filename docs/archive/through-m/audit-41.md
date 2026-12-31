[Study index](README.md) · [Original lines 2548–2640](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2548-L2640) · Historical evidence only


<a id="bit-nas"></a>
### 4.1.41 Static bit allocation on NAS · PROPOSED / finite tests

R is the pinned Schema 2.4.0 from ca-schemas `73b5a7c` with Registry v8. A is [the aggregate candidate](audit-40.md#surface-nas) with H3 defaults. P adds the [typed default and opt-in allocation](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#bit-author). All three retain the 833 rules and the original storage declarations. The bit inventory starts at A. Header coordinates already supplied by the prefix are excluded. Fixed regions are counted separately.

#### Inventory and cost

The [854 rows](bit-fields-v8.csv) cover [295 owners](bit-types-v8.csv). Of these fields, 813 carry all three parameters, 28 have an octet and width and 13 have only a width among these parameters. Of 841 anchored fields, 832 are local and nine use a relative tail. Keep the latter origin explicit. Never give an unlocated field a speculative first octet.

| Parameter | A | Derived | P explicit |
|---|---:|---:|---:|
| bits | 854 | 362 | 492 |
| at | 841 | 326 | 515 |
| msb | 813 | 617 | 196 |
| Total | 2,508 | 1,305 | 1,203 |

For MSB, 326 predictions include 45 positions at bit 8. Another 291 anchors default to bit 8. Equivalently, remove 336 explicit values equal to 8 then 281 predictions unequal to 8. The 41 previously omitted MSBs contribute no savings. Explicit positions retained in P include technically inferable positions that cost more to abbreviate. The table describes this candidate, with no minimality claim.

| Step over 1,930 fields | Characters | Incremental saving |
|---|---:|---:|
| A | 165,044 | — |
| Boolean default | 162,148 | 2,896 |
| Also default MSB | 159,796 | 2,352 |
| P fields alone | 153,101 | 6,695 |
| P with 55 direction declarations | 154,425 | −1,324 |

Use the previous single-line comparison. Net saving is 10,619 characters (6.43%). Exactly 701 fields shorten, 1,229 stay equal and none grow. Field lines over 100 characters fall from 564 to 548. P95 falls from 153 to 150. Including option definitions and the fixed rules, top-level source bytes fall from 1,795,879 to 1,785,546. The DescriptorSet including imports falls from 1,019,669 to 1,016,398 bytes. None of these is a runtime memory or throughput estimate.

The three parameters alone shrink 52.03%. With direction selectors counted, 1,258 entries remain. The broader [H3 metric](audit-39.md#inherit-nas) also counts extension markers. Remove 1,305 assignments and 166 empty F markers, add 55 selectors and retain 58 prefixes. The total goes from 6,516 to 5,100 (−21.73%). This metric excludes the shared option library.

<a id="bit-enums"></a>
#### Which widths survive

All 362 Boolean fields use one bit here. Preserve native optionality and all presence roles. Keep the widths on 293 uint32, five uint64, 66 bytes, 24 nested values and 104 enum fields. Of 163 integer fields with explicit upper bounds, 129 match the minimum positive bit width and 34 have wider carriers. A constrained value can still occupy a larger slot.

The [enum ledger](bit-enums-v8.csv) records named codes and reserved intervals for 93 enum types. Compare bit lengths with a one-bit floor. The highest named code matches 54 fields and narrows 50. Including PB reservation endpoints matches 82 and still narrows 22. QosFlowParameterIdentifier reaches 7 but occupies 8 bits. A 3-bit read would shift the next field. PB naming may include placeholders. Reserved numbers protect the schema namespace. Neither set defines legal NAS transmission or unknown-code handling. Preserve the existing mapping and receive policy.

<a id="bit-carriers"></a>
#### Order, shared carriers and fixed bits

Evaluate all nonempty owners. Among the 295 with bit declarations, exclude 13 with framing, 28 with real choices and 119 with rule or placement dependencies, in this order. The remaining 135 have 454 fields. With a blind cumulative offset and no resets, HIGH misplaces 361 fields. LOW misplaces 80 including non-fitting slots. Neither direction alone recovers 13 owners. Compare the explicit, LOW and HIGH costs per eligible owner. Include the directive and any anchors. Favor explicit on a tie, then LOW. Reconstruct using [the checked allocation algorithm](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/encoding-rules.md#bit-encoding).

Select LOW for 51 owners (315 predictions across 328 fields), HIGH for four (11 of 15). Keep the other 80 eligible owners explicit. Of the 515 remaining octet positions, 387 are in excluded owners, 111 are in unselected eligible owners and 17 reset the position within selected owners. No optionality is inferred. The following complete declaration keeps the original IE and fixed region. Bit 8 remains explicitly fixed at zero.

```protobuf
message FiveGsRegistrationResult {
  option (NAS.PACK) = LOW;
  option (nascodec.v1.nas_ie) = {
    name: "5GS registration result"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.6"
    table: "9.11.3.6.1"
    value_min_octets: 1
    value_max_octets: 1
    repetition: NAS_IE_REPETITION_NOT_REPEATED
  };
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 1
      value: 0
      spec_ref: "TS 24.501 9.11.3.6"
      notes: "spare/fixed bits: Spare"
    }
  };
  FiveGsRegistrationResultValue five_gs_registration_result_value = 1 [(NAS.F) = { bits: 3 }];
  bool sms_allowed = 2;
  bool nssaa_performed = 3;
  bool emergency_registered = 4;
  bool disaster_roaming_registration_result_value = 5;
}
```

The [pair ledger](bit-pairs-v8.csv) compares masks at the same local origin. Of 1,289 pairs sharing an octet, 1,034 field pairs are disjoint, 214 field-to-fixed pairs are disjoint and two fixed pairs are disjoint. The remaining 39 overlap. They cover 24 fields in six owners. FiveGsMobileIdentity contributes 32 pairs, SorTransparentContainer three, and UeParametersUpdateTransparentContainer, PeipsAssistanceInformationTypeParameter, N3iwfIdentifier and LpWuspsAssistanceInformationType one each. Each pair has the same selector and disjoint numeric sets under the original biconditional guards. No simultaneous match occurs in 536 pair/code checks. This is a local exclusivity check. Unassigned codes still need their own policy. Retain every selector and explicit placement.

All [250 fixed regions](bit-fixed-v8.csv) remain explicit. Of these 248 specify zero. ExtendedProtocolConfigurationOptions specifies 1 and EcsMcc specifies 15. The 19 field names containing spare or reserved are a separate search aid. A name does not determine a fill or a receive action. Among the 841 anchored positions, 143 cross octets. Of these, 136 are integral octet widths and seven have non-integral widths. The 36-bit nr_cell_id in SnssaiLocationValidityNrCgi is the only crossing whose start P predicts. Keep its following anchor after the hole. Preserve the 20-bit flow label and 12-bit VLAN identifier at MSB 4. Never treat relative tails as absolute overlaps.

<a id="bit-tests"></a>
#### Toolchain, execution slices and limits

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52557244243) · [Source trees and stubs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52557244243/artifacts/18158708491) · [Candidate rows](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/packed.csv) · [Descriptor resolver](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/packed.py) · [Independent regeneration](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/rebuild_bits.py) · [Mask tests](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/bit_vectors.py) · [Navigation](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/navigate.py)

Run the [workflow](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/.github/workflows/nas-defaults.yml) on Ubuntu 24.04. Use protoc 3.21.12, Python 3.12.3, protobuf 4.21.12, Pyright 1.1.405 and Buf 1.76.0. A separate octet/free-space implementation regenerates all 1,930 P declarations from A. The packed-coordinate resolver uses only the compiled descriptors. It does not consult the original coordinates. The comparison retains the baseline exclusions for provenance strings.

* The first site comparison exposed five differences. RegistrationRequest, DeregistrationRequestUeOriginating, ServiceRequest, ControlPlaneServiceRequest and PduSessionEstablishmentAccept read a missing MSB as zero. Resolve the profile default before projecting sites. P then has 28 source-presence differences in reconstructed metadata, all originally absent MSBs at known octets. Keep their spelling in the ledger. Effective fields and 427 sites match, including 489 condition references and eight aliases. Raw custom options differ.
* R, A and P agree on 461 class identities, message shapes, 1,930 field probes and 501 stub class trees. For A and P each, Pyright resolves 461 classes, 1,929 direct fields and the existing `for` helper. Buf resolves 427 IE types, 310 other message references, 1,646 extension references, 3,454 parameter keys, 436 forms and all 55 packing selections in P. These are language-server requests. The previous Java and C++ tests cover A. They were not rerun for P.

* For 55 selected owners, vary the 111 optional or conditional sites with full, empty-optional and single-omission patterns. Check 170 distinct owner/pattern cases at 1,609 ends. These exercise static occupancy, including patterns outside the protocol domain. Omission must never shift a following slot.
* Compare bit-by-bit masks with octet fragments for 841 anchors and 250 fixed regions. Supply the 13 unlocated widths with synthetic starts 1, 2 and 17. Compare 474,880 extraction cases, 14,968 writes, 64,000 fixed-byte comparisons and 320,000 pair-byte merges. Each extraction varies one byte through its domain with the others zero. Writes vary edge values and four background bytes. Dynamic entry authorization remains outside this test.

* Use the [existing local tariff](audit-39.md#inherit-pb) with one work unit per check or action and one byte per newly acquired carrier. Test each pre-acquisition truncation, success, late parent failure and Encode overflow. Include disjoint two-mask continuations. Across 4,115 Decode paths and 5,245 Encode paths plus pair continuations, 372,805 budget cuts preserve the local first failure, usage, cursor and publication. Reversing priority changes 18,392 outcomes. Charging a shared carrier twice changes 2,500 targeted outcomes. Forcing bit 8 changes 509 tested masks. Separately the 427 envelope comparisons match across 235,380 cuts. Both sides share the event observer. These finite checks do not validate the full NAS engine, every error composition or a machine proof. Track [BT-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#bit-proof).
