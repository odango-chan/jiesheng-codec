[Study index](README.md) · [Original lines 2727–2787](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2727-L2787) · Historical evidence only


<a id="rel-nas"></a>
### 4.1.43 Rule targets, object sets and residual F · PROPOSED / finite tests

Fix ca-schemas `73b5a7c`, Schema 2.4.0 and Registry v8 with 833 unchanged rules. Starting from [U](audit-42.md#scalar-nas), transform exactly the [456 F positions](rel-fields-v8.csv). [V](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#rel-author) keeps the other 1,474 declarations unchanged. Compile all 461 owners, 1,930 fields and 427 IE uses. The migration CSV supplies candidate text. The resolver uses compiled descriptors and the registry to reconstruct facts.

#### Association audit

The [383 occurrences](rel-links-v8.csv) count layout, delegate, length, width, count, counted_by, tail and check separately. There are 338 on F and 45 on M/C/O. Keep the latter explicit for this experiment. The F projection recovers 209 rule IDs and 22 sibling names. It preserves 107 explicit links. Condition references remain governed by the previous reverse index.

| Property on F | U | Derived | Explicit in V | Evidence |
|---|---:|---:|---:|---|
| layout | 93 | 92 | 1 | Unique element layout for a repeated message |
| length | 75 | 75 | 0 | Length target |
| width | 1 | 1 | 0 | Link inside the derivation |
| count | 23 | 23 | 0 | Count target |
| tail | 17 | 17 | 0 | Placement segment membership |
| check | 1 | 1 | 0 | Consistency member |
| counted_by | 22 | 22 | 0 | Same-owner primary list |
| delegate | 106 | 0 | 106 | No inverse field key in the delegation payload |

All 205 layout definitions have distinct element type keys. Singular use is insufficient evidence. ReceivedMbsInformation.tmgi names a layout. MulticastMbsSessionInformation.tmgi uses the same type under CHOICE without this link. Retain the singular exception. Of 68 delegated bytes fields on F without fixed width, 57 default to DELEGATED and 11 retain WIRE. This is a versioned source convention. The rule identifier alone cannot establish it. Keep the explicit wire source of Non3gppDevice.length_of_non_3gpp_device_identifier despite the derivation.

The [110 extent rows](rel-extents-v8.csv) include 82 lengths. Of these, 68 measure following octets by default and 14 measure a named value. Preserve the operation-dependent constant and all 3 width links. Of 28 count rules, 22 have a primary sibling alias. Another 5 same-owner primary lists lack the alias. Set `local_counter: false` there. The remaining QoS Rule crosses into PacketFilterList. It can count PacketFilterIdentifiers instead or use zero. A sibling inferred by proximity loses these alternatives.

#### CHOICE and residual syntax

The [35 real groups](rel-choices-v8.csv) contain 154 arms. The 25 conditional groups with 77 arms retain their explicit presence declarations. The other 10 groups with 77 arms use SELECT. Of 57 explicit codes, 52 take CASE and 5 keep code in F with other facts. N3qaiParameter obtains 15 keys from singleton IN guards. Keep 5 fallback member tags across the groups. Never treat every uncoded arm as a fallback. The [per-group domain](rel-domains-v8.csv) distinguishes a missing map entry from a fallback. Receiver policy is separate.

| Metric | U | V |
|---|---:|---:|
| NAS.F | 456 | 230 |
| WIRE | 306 | 408 |
| NAS.CASE | 0 | 52 |
| Bare fields | 515 | 587 |
| Annotated fields | 1,415 | 1,343 |
| Field characters | 150,607 | 131,781 |
| PACK and SELECT characters | 1,324 | 2,674 |
| Comparable total | 151,931 | 134,455 |
| Top-level proto bytes | 1,783,477 | 1,766,505 |
| Descriptor bytes with imports | 1,016,038 | 1,007,377 |
| Field length P95 | 150 | 123 |
| Fields over 120 characters | 268 | 115 |

Count single-line declarations without indentation, comments or line endings. Include 55 PACK declarations and charge all 10 new SELECT statements. Unchanged prefixes and the option library enter only the source byte metric. Across 192 owners, 335 fields shorten and 121 of the F positions stay unchanged. No field grows. Net savings are 18,826 − 1,350 = 17,476 characters. This is 11.50% overall. Against the original 52,101 F characters, the reduction is 33.54%. CHOICE accounts for 6,154 net characters. Using an F code aggregate instead of CASE would add 364 characters by text substitution.

Classify the remaining 230 F positions by first matching purpose in this order. Delegation accounts for 106, singular layout 1, multiplicity 37, suppressed alias 5, order 2, combined code 4, decode-only 1, enclosing width 1 and remaining source 73. The F reduction includes 102 moves to WIRE and 52 to CASE. Only 72 field annotations disappear. The vocabulary gains a group option, a field option and a local counter override. Keep U for modules without a reliable inventory.

<a id="rel-tests"></a>
#### Reproduction and evidence boundary

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52565647718) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52565647718/artifacts/18163346924) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/.github/workflows/nas-defaults.yml) · [SELECT / CASE](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/select.inc) · [R / P / U / V](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relations.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relation_lsp.py) · [QoS / CHOICE / COUNT](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relation_vectors.py)

* Run protoc 3.21.12, Python 3.12.3 and protobuf 4.21.12 on four isolated trees. Match 461 class identities, 1,930 field probes, 501 stub class ASTs, normalized metadata and IE sites against R. The shape test removes field and message options plus exactly 10 SELECT annotations, verifying no other group option bytes remain. Keep the inherited 28 default MSB differences before normalization. The serialized rule file is unchanged.
* Pyright 1.1.405 resolves 461 classes, 1,929 direct fields and 1 helper for the keyword `for` in U and V. Buf 1.76.0 resolves 1,020 NAS extensions, 1,771 NAS field properties, 27 group properties at the Selection definition, 446 public options, 1,168 public properties, 427 IE types, 310 other message references, 436 forms and 55 PACK values in V. String contents and implicit rule edges have no demonstrated native definition jump. Use the link ledger to follow them. No GUI test.

* Compare direct row scan with indexed lookup over 66,834 codes including reserved values. Match 72 known rows, 66,503 fallback projections and 259 unmapped cases. Compare 278,072 key/member compatibility pairs for Encode. Substituting PB tags changes 111 decisions. Reject 10 duplicate-key controls. These numbers count structural cases, including unreachable ones.
* Compare explicit and indexed extent targets over 128 default or operation paths and 36 width cases. Check 1,719 local scenarios per direction and 34,380 budget cuts. The same event observer charges one work unit per action and a synthetic staging unit for nonempty lengths. Parent capacity is in measured units. This is a bounded diagnostic model. The 220 missing or duplicate target controls exercise inventory comparison and index uniqueness.

* Independently construct QoS Flow Parameter bytes and Encode inputs for all 256 identifiers. Compare 1,039 decodes and 1,039 encodes, including opaque unknowns. Check 66,151 truncated prefixes, 292 short child windows, 1,039 supplied-length conflicts and 747 overflow attempts. A following sentinel must remain outside the consumed value. This slice excludes operation legality, direction policy and receiver disposal.
* Repeat [mask and frame checks](audit-41.md#bit-tests) with 474,880 extractions, 14,968 writes, 372,805 local cuts and 235,380 envelope cuts per candidate. All tested observations match. This leaves full execution, malformed composition and independent resource refinement open under [RL-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#rel-proof).
