[Study index](README.md) · [Original lines 570–627](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#L570-L627) · Historical evidence only


<a id="n-o-audit"></a>

## N→O fact ownership and directional decisions

**PROPOSED, finite experiment.** N baseline `4948bd31`. Fixed Schema 73b5a7c and Go reference 3cadb105. Test declaration reduction, diagnostic decoding and the receive view independently. The latter two do not affect the reduction count. [Structural and differential replay](https://github.com/odango-chan/jiesheng-codec/actions/runs/52687296452) · [Removal and reception experiments](https://github.com/odango-chan/jiesheng-codec/actions/runs/52688355450).

### Independence of the 24 facts

The [fact ledger](n-o-facts.csv) records each original value, clause, proposed owner and counterexample. Remove only the duplicate SIZE on ConnectionCapabilityIdentifier.identifier. TS 24.501 figure 9.11.4.38.2 assigns one octet per identifier. Reconstruct it from the list element type, sole byte-string field and linked R-DELEGATED-URSP-CC-ID-VALUE. Missing or non-fixed bounds yield no inference. Conflicting bindings, unknown extent and zero width fail. Changing the delegated extent to two changes the inference to two.

| Input | Supplementary facts | Normalized text bytes |
|---|---:|---:|
| M | 228 | 9,043 |
| N | 24 | 1,137 |
| O | 23 | 1,088 |

The reduction from M is 205 facts (89.91%) and 87.97% of text bytes. From N it is one fact (4.17%) and 4.31% of bytes. Count only supplementary inputs. Relocation into types or encoding rules earns no deletion credit. O and N have equal generated rules, publication and bindings across 218 plans and 932 steps. Each of 23 individual removals changes at least one generated rule. Removing both Remote UE declarations together also changes the plan. This measures dependence in the current generator.

- 19 facts can move to explicit type or encoding relations. They cover four measurement sources, four physical widths, six presence conditions, two shared octets, two branch scopes and one tag. Abstract SIZE, declaration order and key ranges cannot recover these facts alone.
- Two more have unresolved dependencies. Under §9.11.4.29, octet 7 delimits the Remote UE ID beginning at octet 8. Check ID formats and successors before unifying length ownership. §9.11.4.6 refers to TS 24.008 §10.5.6.3A and hence §10.5.6.3. Figure 10.5.136 gives eight downlink keys with two-octet lengths. Only 0041, 0051 and 0056 (hex) use them uplink. 0023 cannot define a bidirectional transition. Validate length width, list membership and unknown skipping independently.
- Retain two support facts. ASN.1 types cannot determine INCOMPLETE or DELEGATED.

### Decisions for 416 observations

The [observation ledger](n-o-policy-adjudication.csv) retains original keys, bytes, prior and N results. tx and rx judge the same input separately. kind identifies the original observation. status flags interpretive decisions. STRUCTURE_OK covers field structure only. rx denotes the generic optional IE view after independent framing. Under TS 24.501 §§7.1, 7.7.1 and TS 24.007 §11.4.2 a reserved value or a violation of value syntax makes the IE syntactically incorrect. Treat a bounded invalid optional IE as absent. An outer overrun cannot use that recovery. For nested Type 6, §7.7.3.1 limits recovery to the affected inner optional IE.

| Clause and case | Observations | Transmission | Evidence and generic receive view |
|---|---:|---|---|
| §9.11.4.13 nonzero operation 6 count | 360 | Require zero | Preserve count fault and omit 7A. Of these, 120 also carry 80 and 30 also carry DL QFI zero. Count once |
| Modification tail and note 1 | 19 | Allow 0/1/2 octet prefixes. The second requires the first | Stop at the current rule end without borrowing from the next |
| Reserved precedence 80 | 8 D + 4 E | Prohibit | Keep number as evidence only and omit 7A |
| QFI zero | 4 | Network must not send. No matching UL prohibition in this field clause | Unassigned. Preserve zero and presence. Check flow context separately |
| DL bit 7, TS 24.007 §11.1.4 | 4 | Send zero | Mask spare bit and preserve evidence. UL means segregation |
| §9.11.4.31 and TS 24.008 §10.5.6.13 | 8 | TMGI value length 3 or 6. With IPAE send a pair of 4 or 16 byte addresses | Ignore IPAT when IPAE is clear. Preserve next item |
| MBS destination short by one byte | 4 | Prohibit incomplete pair | Outer extent complete, inner value truncated. Omit optional 71 |
| §9.11.3.86 empty ordinary list with additional IDs | 2 | Check LCI, CAILI and lengths separately | Keep valid additional list |
| Both lists empty, entry length 6 | 2 | Note 2 requires length 4 | Interpret as syntax fault and omit 71. LCI selects a defined length field, so we do not classify it as surplus trailing octets. This is a profile interpretation |
| §9.11.3.96 empty LADN | 1 | Encode explicit empty as 01 0000 | Preserve empty value and sibling 04 0000 |

Column 6 in §8.1 gives informative lengths. The 15–1787 indication in §8.2.7.54.1 cannot by itself exclude empty values. §9.11.3.96 explicitly permits 0–8 entries and a minimum of three octets. Check inclusion under §8.2.7.54.2 separately. An empty list need not satisfy an obligation to provide valid service areas.

7A is optional in §§8.3.7.1 and 8.3.9.1. Apply §§6.4.2.2 and 6.4.2.4 to existing rules and network handling for UL requests. For DL commands apply §6.3.2.4 in order. Retain evidence for b(2), b(5) and note 5A. A nonzero count alone does not prove actual filter presence. The generic view cannot decide cause #84 or commit other IEs in the command.

### Validation and limits

- Structural control uses the N-pairs wrapper folding experiment. All 13,928 decodes and 1,897 same-input encodes matched the reference, including matching failures. This control reproduces the historical empty-value defect. The complete policy differs from the reference.
- The original 416 comprise 370 diagnostic changes, 29 decode gains, four losses, 11 encode changes and two value changes. O diagnostic decoding against the same reference gives 306, 33, zero, 11 and two, totaling 352. Of 128 changed observations, 64 converge to the reference. The 352 count does not measure outstanding protocol defects.
- The 416 observations cover 407 distinct messages. The generic view omits an IE in 374, retains it in 31 and masks a spare bit in two. Cutting one outer byte per row leaves no safe skip boundary. A real 7B ePCO following each of 368 invalid QoS decode cases re-encodes unchanged after omitting 7A. The 256 precedence values × two directions × two DQR settings × two tail lengths give 2,048 tests. Eight reserved cases fail transmission. The remaining 2,040 round-trip exactly. The projection re-parses a buffer. In-place recovery, budget and error offsets remain unproved.
- All 58 message types load. Python generation covers 461 classes and 1,930 fields. Pyright reaches 461 classes, 1,929 fields and one keyword adapter. Buf reaches 427 occurrences and 618 row targets. Among 408 external samples, 339 round-trip exactly, three normalize, 19 fail encoding and 47 fail decoding. The 8,442 prefixes and 598 append cases agree with the reference. Full Schema coverage does not exhaust inputs or procedure states. See [proof obligations](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md).

### Pinned standards

CI verifies SHA-256 and clause anchors in these official PDFs. Page numbers use PDF order. Anchors fix the evidence. The table above records the interpretation.

- [ETSI TS 124 501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) · PDF 653, 778–780, 802, 821, 849, 853, 1022, 1030–1031, 1071–1072, 1076, 1098–1099, 1113 · `7ecc04ee5d129aaed34748bbe117d64b5bf60c45547c4f6ea7f5a3d0026c543a`
- [ETSI TS 124 007 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf) · PDF 119 · `708502ece5dc2233593f1bcf253e458c9c86b63bf02f561a88083018981ba3dd`
- [ETSI TS 124 008 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf) · PDF 658, 660, 682, 707 · `2bb9cc2a0292561771223812b39ed3a2b88adfa0e60de52acab7d9ae8cb1060e`
