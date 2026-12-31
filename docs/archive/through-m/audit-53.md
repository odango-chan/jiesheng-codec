[Study index](README.md) · [Original lines 3543–3643](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L3543-L3643) · Historical evidence only


<a id="pe-nas"></a>
### 4.1.53 L · Conditions for eliminating Placement · Proposed

Use the [J](audit-52.md#ub-nas) input snapshots. Compile in [single order](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#pe-author). Target an independent new Schema. No old rule IDs, segment reconstruction or saved anchors are required. Use the historical engine to locate deltas. Clauses below refer to TS 24.501 V19.6.2 unless specified otherwise.

#### Order audit

Generate streams from 823 rules first. Then check members and immediate predecessors against the historical table. Fold real CHOICE groups and ignore synthetic optional groups. Identify candidate shared carriers by contiguous coordinates. This static check does not prove guard compatibility. Segment indices below only cross-reference the [ledger](choice-recovery-v8.csv). Positions start at 1. Neighbours denote lexical order only.

| Owner | Segments | Clause | Independent evidence and effective successor |
|---|---|---|---|
| QosRule | 1–2 | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | Join filter alternatives. Use operation and rule remainder. Precedence takes 1 octet. The next carrier holds spare, segregation and 6 QFI bits. Creation takes both. Deletion takes neither. See [I](audit-51.md#oc-qos) for modifications. |
| CipheringDataSet | 1–8 | [9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | Two local length carriers and their masks, fixed delegation, duration, TAI length and value. No outer length per set. |
| LadnInformationEntry | 1–2 | [9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | Separate length prefixes bound DNN and TAI. A child return permits another entry. |
| NssrgValuesForSnssai | 1 | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | After S-NSSAI take only the current record remainder. |
| ExtendedCagInformationListEntry | 1–2 | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | A live successor requires a separately bounded ordinary list. Respect explicit length even without a successor. |
| NsagEntry | 1–2 | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | Read 1 priority octet after the bounded S-NSSAI list. Keep TAI inside this entry. |
| ExtendedLadnEntry | 1–4 | [9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | DNN, S-NSSAI and TAI each have an independent bound. |
| OnDemandNssaiInformation | 1 | [9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | Timer takes 0 or 3 octets in the known format. Never borrow from the next record. At most 16 entries. |
| PduAddress | 1 | [9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | Sole declaration-order case. Test SI6LLA after CHOICE. |
| ProtocolDescriptionEntry | 1 | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | Header extension may be absent. Test PILPI independently. |

#### Independent boundaries and receipt

Use the SIZE distinction from [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en). Account separately for octet length, list cardinality and receive retention. Send restrictions and receive projections below are design conclusions. Execution checks cover the local paths in the [policy vectors](choice-quota-v8.csv).

**RTP** · Figures 9.11.4.39.2–4, table and notes 1–2. Length 1 carries only QRI and deletes the entry. Above 1 add or replace. HEIPI guards a 2-octet extension. PILPI guards a list with a 2-octet length. If present, the list measures bytes and this release requires exactly 1 information item. Count types inside the item independently. The mandatory first type in the figure and single-octet count give a send range of 1–255. Single-item list contents measure 2 plus the type count.

Transport and format each define only 1 and 2. Spare transport ignores the description entry. Spare format ignores only the information item. Ignore individual type values above 127. For extension type 1 the ID is 1–255. Do not transfer spare-format policy to extension types. A second complete item inside the explicit list violates release cardinality. There is no specific keep-first instruction.

**NSSRG** · Figure 9.11.3.82.2, table and notes 1–3. Total length 7–4099. Bound each record by its 1-octet length. Subtract the S-NSSAI length octet and value length from the record content length. Each value takes 1 octet. Send 1–16 per key. The UE retains the first 16 in order. Consume and ignore remaining values for that key without terminating the record early. Associate mapped keys with mapped HPLMN SST and optional SD. Configured-set completeness belongs above the codec. The model uses raw keys for repeated records. Mapped-key normalization is untested.

**Extended CAG** · Figures 9.11.3.86.1–5, table and notes 1–5. No subscription gives content length 0. At most one entry per PLMN. No allowed ID means entry content length 4 with only PLMN and flags. Do not encode this state as a 6-octet entry with an empty length prefix. Clear both LCI and CAILI without enhanced support.

* LCI 0 requires CAILI 0. Ordinary IDs may still occur. Read strides of 4 octets. Ignore a shorter trailing remainder. Another complete stride is an ID. LCI 1 introduces a 2-octet length divisible by 4. With additional IDs only, ordinary length 0 is consistent with optional fields in the figure. Keep this as a stated interpretation. No explicit zero-length example was found.
* CAILI 1 introduces a separate 2-octet list length. The figure shows at least 1 item. Each item has its own 2-octet length and at least 5 content octets. Any nonzero value in the 6 SVII bits skips that item to its end. Otherwise TVII 1 introduces a 1-octet count and 16 octets per period. Use 1–255 from the figure and Schema. Use the COUNT structure in figure 9.11.3.86.5 to interpret duration. The single span in figure 9.11.3.86.4 cannot fix the total. Ignore verified item and entry tails separately.

Under [8.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.9) for 73 and [8.2.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7) for 70 and 71 these IEs are optional TLV-E in the tested messages. Apply specific dispositions first. Use [24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) to distinguish internal syntax errors from ignorable extra tails and valid earlier short forms. Treat a syntactically incorrect optional IE as absent under [7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) when its outer bound is reliable. Never guess recovery with an unknown outer bound.

<a id="pe-tests"></a>
#### Validation, counterexamples and scope

* PDU Address contains 1 header octet, a 4/8/12-octet branch and an optional 16 octets. Only keys 1, 2 and 3 are defined. Uplink send requires SI6LLA 0. Evaluate the guard before taking bytes. Never infer presence from remaining length. The local model enumerates 8 keys, 2 flags and 30 post-header lengths. Of 480 cases, 6 fit the exact structure and 474 are reserved, short or excessive. This exact check covers the known structure. It does not exercise outer extension policy, address allocation or direction checks.
* CipheringDataSet measures `29 + c + e + n + t` octets. The constant is `2 + 16 + 1 + 1 + 1 + 5 + 2 + 1`. The low 5 bits give c0 length up to 16. Each posSIB length takes the low 4 bits. Each nibble pair shares one origin. The time delegation fixes 5 octets. TAI length 0 covers the serving PLMN. Do not derive a c0 lower bound from the total IE length 34–2675. The UE ignores the remaining IE octets after 16 sets.
* Use 17 × 16 × 16 × 2 combinations. TAI contents measure 0 or 7. An independent model checks reassembly and next-set position on 8704 cases. It rejects 483072 isolated proper prefixes and c0 length 17. This is structural only. Two empty masks fail the note requiring applicability to at least one posSIB. Mask spare bits, time domains, TAI internals and excess-set disposition remain unproved by this model.
* In J's fixed-width diagnostic, c0 lengths 2 and 16 leave first-set cursors at 27/31 and 41/45. Two length carriers and duration still use absolute positions. The cursor falls short by 4 octets. The next iteration then has only 4 octets and reports truncation at offset 2. The reported field is a symptom. With local origins read the high and low nibbles on the same octet and consume it once.

#### Schema dispositions

| Site | Current evidence | New constraint or disposition |
|---|---|---|
| RTP | Repeated information. Type count 0–255. | Information SIZE(1) when present. Send 1–255 types. COUNT measures raw types. Canonical send list length is 3–257 octets. |
| NSSRG | Record length 3–255 with required values. | Keep the structural minimum. Apply send and receive caps per key. Do not impose SIZE(1..16) before receive parsing. |
| CAG | Explicit ordinary length 4–65532. Additional list minimum 7 and item content minimum 5. | Check ordinary stride. Review the zero-length exception for additional IDs only. Keep additional list and item minima. Tighten maxima by parent bounds. Validate the item boundary before applying SVII. |

The 33 local vectors cover RTP 12, NSSRG 7 and CAG 14. CAG results give ordinary ID count, retained additional IDs, ignored item tail bytes and entry tail bytes in order. NSSRG results separate keys. RTP and CAG check untouched adjacent sentinels. NSSRG checks the next key within one input. Boundary failure reports inability to finish the local read. The reference engine does not install these receive policies.

#### Full inventory

Keep 58 messages, 461 structures, 1930 fields, 35 CHOICE groups, 205 layouts and 905 steps. Retain 300 rule dependency references and 291 distinct edges. Remove 10 Placement rules, 24 segments and their 27 member references. J already removed field-side trailer references. After normalization 27 fields lose only their placement association and variable-position flag.

| Measure | J | L | Reduction |
|---|---:|---:|---:|
| Registry rules | 833 | 823 | 10 |
| Field inputs B | 523127 | 523127 | 0 |
| Registry B | 1182586 | 1172562 | 10024 |
| Author inputs B | 1705713 | 1695689 | 10024 |
| Generated PB source B | 1858158 | 1846910 | 11248 |
| all.pb including imports B | 1049031 | 1042905 | 6126 |

L includes removal of stale prose. Charging 172 B for 5 tested width facts brings inputs to 1695861 B, a net reduction of 9852 B or about 0.58%. The PDU suffix and fixed opaque field each take 16 octets. QoS precedence, NSAG priority and N3QAI parameter count take 1 octet each. The last is an adjacent control. File sizes exclude experiment code, future receive-policy syntax and runtime memory.

Generated Python matches 501 class stub ASTs in R. Classes, API, shape and 427 use sites match J. Pyright resolves 461 classes, 1929 direct fields and 1 shim. The generated index resolves 34 selector sources, 149 members and 5 residual targets. Buf resolves 427 sites and 823 rule rows. Index tests do not establish native editor support for all domain semantics.

#### Differential method

[Validation branch](https://github.com/odango-chan/jiesheng-codec/tree/b9d67579c32a7223096b568318d1564510a0d17a/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52670184563) · [Per-case results](choice-direct-v8.csv). Compare against J on the unmodified [Go snapshot](https://github.com/odango-chan/nas-codec/tree/3cadb1057beb3359c482086eae0d3fa986ab2e21). On direct import the old loader treats two local nibbles as occupying one absolute position. The two LADN lengths also conflict. Retain this failure as a negative control.

* `loader_only` isolates the old coordinate check for CipheringDataSet, LadnInformationEntry, QosRule and NsagEntry. First check known masks independently per local carrier in the ordered streams for these 4 types. No Placement is reconstructed. This check cannot establish all dynamic bounds.
* `local_origins` adds widths, shared carrier origins, effective CAG successors, PDU absence and known LADN and data-set lengths. Retain the N3QAI intervention. Use isolated build overlays. Differences between columns include other corrections. Do not attribute them all to Placement removal. Never move experimental type-name tests into production.
* Separate processes use identical wire inputs. Compare type, deterministic PB and diagnostics including code, offset, rule and field. Encode identical PB inputs from successful J decodes on both sides. Compare bytes, nil output and diagnostics. Check candidate round trips separately for newly accepted inputs. Free text, internal cost traces and complete application effects are outside the comparison.

Compare J with the local-origin experiment. Count each suite independently without deduplication across suites. Encoding denominators count J decode successes. No suite lost a successful decode or produced a different value on a shared success.

| Input | Total | Same value | Same rejection | Changed error | Newly accepted | Equal same-input encode |
|---|---:|---:|---:|---:|---:|---:|
| Corpus | 408 | 361 | 31 | 16 | 0 | 361/361 |
| Prefix | 8442 | 492 | 7517 | 433 | 0 | 492/492 |
| Append | 598 | 243 | 327 | 28 | 0 | 243/243 |
| G | 1653 | 325 | 1048 | 279 | 1 | 325/325 |
| H | 1388 | 280 | 636 | 472 | 0 | 280/280 |
| I | 794 | 74 | 8 | 690 | 22 | 74/74 |
| J | 103 | 38 | 28 | 2 | 35 | 37/38 |
| L | 16 | 0 | 0 | 0 | 16 | — |

All 16 corpus changes concern QoS `packet_filters`. The code remains `UNSUPPORTED_RULE`. The old trailer rule position −1 becomes field position 4. Actual replay has 339 byte-exact results, 3 changed encodings, 19 encode failures and 47 decode failures. Loader isolation alone loses 7 successes on G and trades 3 losses for 3 gains on J. Deleting declarations alone is insufficient.

Byte-exact results on the 103 J probes rise from 37 to 73. The only shared-input encoding difference is the double LADN case changing from rejection to success. All 6 PDU cases and 16 L data-set cases round-trip. The latter cross 4 length tuples for c0 and both masks with 2 TAI variants and single or paired sets. Consecutive sets use different IDs. Check the PDU guard before writing too. Otherwise absence is validated as an empty string. Remainder analysis must recognize the four named data-set lengths and the fixed time delegation.

**Remove Placement from the new syntax.** Keep independent evidence for lengths, widths and presence. Reference execution still accepts 4 double RTP items and preserves NSSRG value 17. The old minimum still blocks additional-only CAG entries. For QoS operation 6, 2 short tails still report truncation. Newly accepted cases lack individual conformance verdicts. These differences preclude full-domain equivalence. Production implementation and [PE-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#pe-proof) remain open.
