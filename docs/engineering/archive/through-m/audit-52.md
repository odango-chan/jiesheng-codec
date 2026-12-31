[Study index](README.md) · [Original lines 3455–3542](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L3455-L3542) · Historical evidence only


<a id="ub-nas"></a>
### 4.1.52 J · Type reuse, unified dispositions and effective ends · Proposal and finite tests

Use the [I](audit-51.md#oc-nas) snapshots, releases and differential criteria. J tests [unified object rows](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#ub-author). Use TS 24.501 V19.6.2. Does type determine the wire key? Separately, where does a successor start when the preceding block is absent?

#### Recovering bindings by role

In the [59-entry ledger](choice-bindings-v8.csv), set denotes 53 explicit associations and guard denotes 6 recovered enum cases. type_keys lists keys for the payload type among the 53. all_type_uses counts uses across 1,930 fields. scalar12 denotes PB bytes and scalar13 denotes uint32.

| Payload types | Types | Members | Finding |
|---|---:|---:|---|
| One key and one current use | 22 | 22 | No reuse benefit. A separate declaration just moves the same information |
| One key with other uses | 4 | 4 | ServiceLevelAaContainer, Tmgi, FiveQi and AveragingWindow occur 12, 2, 2 and 2 times. Other sites do not inherit the current role |
| Two keys | 10 | 20 | Includes both EPCO support indicators and remote and local ports |
| Three keys | 1 | 3 | bytes in AA server addresses |
| Four keys | 1 | 4 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) QosFlowBitRate uses 02–05 for GFBR, MFBR and direction |

Of 38 payload types, 12 have conflicts affecting 27 members. Even qualifying by group cannot disambiguate roles inside one group. Keep 53 semantic associations. Compress only explicitly consecutive tags and keys. The 6 ranges cover 26 entries. With 27 singletons this gives 33 written terms. Consecutiveness is explicit. Never extrapolate extensions.

* In [§9.11.3.111](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.111) the high 3 LP-WUSPS bits select 0 and 1. Interpret the low 5 separately. Subgroup ID 31 remains reserved.
* Recover embedded Type 6 keys 01–04 from singleton IN in [table 8.2.7.54.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1). Keys 03 and 04 share a payload type. Preserve separate residual and comprehension checks.

#### Costs and compatibility scope

Merge [25 dispositions](choice-actions-v8.csv) into the Registry. Domain lines rise from 9 to 13 with 7 member tables, 4 enum links, 5 residual targets, 1 embedded flag and 25 actions. Reconstruct all 25 rows after loading. Compare by group and predicate independent of file order. Preserve the original 833 rules.

| Bytes | I with separate actions | J | J − I |
|---|---:|---:|---:|
| Message and IE inputs | 523,187 | 523,127 | −60 |
| Registry | 1,181,281 | 1,182,586 | +1,305 |
| Separate action input | 1,683 | 0 | −1,683 |
| Combined author inputs | 1,706,151 | 1,705,713 | −438 |
| Generated PB source | 1,854,438 | 1,858,158 | +3,720 |
| Descriptors with imports | 1,047,330 | 1,049,031 | +1,701 |

Grouping saves 291 bytes, ranges save 87 and removing inline code saves 60. J adds 1,245 bytes against I without the action input. J descriptors carry actions. Native navigation cannot resolve numeric mappings. Prioritize scoped relations and readability. Ranges are optional.

<a id="ub-layout"></a>
#### Complete layout and Placement inventory

The [205 layouts](choice-layouts-v8.csv) refer to 205 element types. Registry labels 203 executable, UnknownAdditionalParameter delegated and Non3gppDelayBudgetEntry incomplete. The 905 steps comprise 447 fields, 205 ends, 80 repeated elements, 79 lengths, 64 conditional blocks, 29 variants and 1 discriminator octet. Recursive traversal checks 297 step references. Conditional blocks occur in 35 layouts at maximum depth 1.

The 53 CONTAINER_END occurrences span 52 layouts. Only cag_ids has a later potentially consuming step. Ordinary FIELD steps outside Placement expose 1 scalar with missing width. The overlap screen found no conflict among coordinate-bearing fields outside choices and Placement in the same layout. It does not compare nested coordinate spaces.

The [10 Placement rules](choice-placements-v8.csv) contain 24 segments and 27 fields. Matching element layouts exist for 9 owners. PduAddress takes a separate value path. Evidence comprises 5 fully covered fixed segments, 3 layout lengths, 7 children, 2 lists, 3 byte strings, 1 delegate, 2 unlocated scalars and 1 bit gap. A blank layout column indicates no direct layout for that owner.

| Owner and source | Segments | Evidence and decision |
|---|---:|---|
| [QosRule §9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | 2 | Complete the empty block for [operation 6](audit-51.md#oc-qos). Precedence width 8. The high bit of segment two is spare |
| [CipheringDataSet §9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | 8 | c0 length at most 16. Each length nibble shares its octet with a spare nibble. Delegate 5 time octets. Zero TAI length has meaning |
| [LadnInformationEntry §9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | 2 | DNN and TAI lists carry their own lengths. Consecutive entries have independent bounds |
| [NssrgValuesForSnssai §9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | 1 | Note 3 limits values to 16. Retain the first 16 of 17 on receive. The old engine replays all |
| [ExtendedCagInformationListEntry §9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | 2 | LCI controls length. CAILI implies LCI. Note 4 permits ordinary IDs when the length is absent |
| [NsagEntry §9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | 2 | Read 1 priority octet at the actual S-NSSAI list end. Determine TAI by remaining entry length |
| [ExtendedLadnEntry §9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | 4 | Bound DNN, S-NSSAI and TAI independently. Single and paired entries round-trip |
| [OnDemandNssaiInformation §9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | 1 | Optional timer spans 3 octets. Absent and complete pass. Residual 1 or 2 octets truncate |
| [PduAddress §9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | 1 | SI6LLA indicates 16 octets. Clear it uplink. Probes cover downlink structure only |
| [ProtocolDescriptionEntry §9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | 1 | HEIPI and PILPI are independent. Length 1 deletes. Note 2 requires exactly 1 entry in a present list |

#### Two independent empty-block counterexamples

**Extended CAG.** Order bits as LCI, CAILI. At 00 the ordinary ID list can use this entry end. At 10 its length bounds the list. At 11 first bound the ordinary list, then use the second length for the additional list. At 01 the implication from CAILI to LCI fails. Never cross the current entry end even with another PLMN following.

The original [decode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/decode.go) and [encode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/encode.go) reject a nonfinal list without an independent list length. Supplying evidence that the successor is inactive at 00 raises exact matches from 4 to 14 among 24 probes. The 10 additional matches include 6 with 00 first and 4 with 00 in the next entry. Keep 6 invalid flag controls. Another 4 explicit zero lengths fail the minimum of 4. Note 2 sets entry contents length to 4 if there are no allowed IDs. An explicit zero ordinary list with additional IDs alone needs separate adjudication.

**RTP.** Of 29 probes, 17 ordinary, adjacent or deletion controls round-trip. Missing extensions and short lists account for 8 rejections. The 4 two-item counterexamples also round-trip despite the release's send cardinality. An independent parser first bounds both lengths, consumes types by each count and requires exactly 1 item in a present list. This does not imply mandatory rejection of the whole received message.

<a id="ub-tests"></a>
#### Verification and evidence limits
[Scripts](https://github.com/odango-chan/jiesheng-codec/tree/e72669c86322fb0242355eead167f64c9b1e24b4/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52666976690) · [103 probes](choice-anchors-v8.csv)

**Compatibility migration.** Cover 58 messages, 461 structures, 35 choices and 154 members. Compare 1,930 normalized fields, positions and result inventories between I and J. R and J have identical syntax trees for 501 generated class stubs. Pyright resolves 461 classes, 1,929 direct fields and 1 shim. The generated index resolves 34 sources, 149 ordinary members and 5 residual members. Buf resolves 833 rule keys and 427 IE sites.

Use the same Go engine for R and J. Compare deterministic PB, message type, encoded output and structured errors. No migration differences across 408 samples, 8,442 prefixes, 598 appended cases, prior suites of 1,653, 1,388 and 794 probes and 103 new probes. Of the new probes, 37 round-trip exactly, 65 fail decode and 1 fails encode. The original 408 still have 47 decode failures, 19 encode failures, 3 changed encodings and 339 exact matches.

**Layered interventions.** In the ledger legacy denotes the unmodified result. cag_nsag_absolute changes CAG termination and NSAG priority coordinates only. relative_widths then positions priority at the actual cursor and supplies sequential count width and length ranges for two fixed byte strings. fixed_named adds fixed bit coordinates and recognizes both named lengths in ordinary LADN boundary analysis. All columns use the same inputs.

* Cross NSAG priority 0, 1 and 255 with TAI and sibling presence. All 12 initially fail on missing width. An absolute first-octet coordinate makes all 12 fail the TAI length check. The current cursor restores all 12 exact round trips.
* In [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) the N3QAI parameter count follows a variable QFI list. Supply width 8 without a fixed start. Of 12 probes, 7 recover exact round trips and 5 fail the outer length check first.
* Separate syntax from procedure applicability. PDU address fixtures use a synthetic deletion rule to isolate the following IE. The c0 group uses opaque synthetic bytes only. The expect column records fixture intent. Neither structure nor probe certifies protocol validity. Exact only denotes byte equality.
* Two ordinary LADN entries decode. On encode [layout_nested.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_nested.go) conservatively treats byte strings without fixed coordinates as potentially consuming the parent remainder. Recognizing bounds only after checking the respective DNN and TAI length references restores this round trip.
* The independent PDU address value path cannot execute a sequential Placement segment. Setting length to 16 alone fails. Segment coordinates 1/8/128 restore 3 downlink structural cases with a trailer. Session state and address allocation conditions remain untested.
* CipheringDataSet remains open. Synthetic c0 lengths 0 and 1 fail the minimum IE total of 34. Lengths 2 and 16 still report truncation after supplying a fixed field width. Trace segment origin, parent limit and final cursor per entry. These observations do not justify changing the lower bound of c0 itself.

Exact counts by column are 37, 47, 66 and 70. The last column gains 33 over baseline. The remaining 33 include negative controls and unresolved paths. This suite retains original QoS operation 6 controls. See [I](audit-51.md#oc-qos) for dedicated interventions. RTP double entries and excess NSSRG values remain counterexamples. Exact matches cannot measure conformance.

**Scope.** The importer migrates I inputs. J compiles actions from its own Registry. Comparing 25 rows checks declaration recovery. Disjointness and completeness of all predicates remain open. The compiler experiment covers one package, qualified groups and recognized singleton conditions. Name-specific interventions are diagnostic only. Keep them outside production dispatch. Original Go, frozen Schema and Rust runtime remain unchanged. [UB-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#ub-proof) remain open.
