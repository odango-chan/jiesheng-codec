# Can the seven design slices express 5GS NAS? · 2026-12-29

**REVIEWED · CHANGES REQUIRED.** Keep the seven slices. The current contracts fail two mandatory receiver cases. They also leave valid nested layouts unaccounted for. This blocks a claim of full NAS support. It does not establish that another top-level design slice is necessary.

## 1. Scope and independence

A separate AI reviewer with no participation in drafting read the two proposals independently. The author checked the clauses, added static scans and further witnesses, and compiled this record. Sections 3.1–3.4 record independent findings. The author supplied the D1/D2 variant, the 000D case and §3.5. This is a design review for [#10](https://github.com/odango-chan/jiesheng-codec/issues/10). Human acceptance and the overall project gate remain open.

| Input | Fixed revision and use |
|---|---|
| [dev](https://github.com/odango-chan/jiesheng-codec/tree/9b825fa3c61c2a7cc7b39a11663bb8852c2178a5) | `9b825fa` · [NAS 2.4.0 / Registry v8](../../../../examples/README.md), source `73b5a7c` |
| [#27](https://github.com/odango-chan/jiesheng-codec/pull/27) | `c74cae8` · [NAS Profile](https://github.com/odango-chan/jiesheng-codec/blob/c74cae80f0f268a62d87588228f1518075f08370/docs/design/schema/nas-profile.md) |
| [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) | `70281cd` · [RV-01…07](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/schema/language-implementation-proof.md), [semantics](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/schema/semantic-contracts.md), [composition](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/generic-codec/grammar-coverage.md), [Load](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/schema/compilation-design.md), [Rust](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/generic-codec/rust-runtime.md) |

The heads were read side by side. No combined tree was assumed. The question covers wire Encode and Decode under [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) for 5GMM and 5GSM and applicable referenced encodings. It includes mandatory receiver behavior affecting the returned value, diagnostics or cursor. It excludes procedure state transitions, security processing, other NAS generations and independent decoding inside explicitly delegated protocols. A protected envelope is countable only as an envelope.

For each obligation, require a trace from clause and direction to typed source, IR, bound plan, result or error, consumed span and independent oracle. A single incompatible mandatory result disproves sufficiency. Absence of a demonstrated lowering leaves an open question. A strict parser can serve a narrower contract if a separate receiver layer can still recover every required outcome.

## 2. Static checks repeated for this review

- Compare [5GMM](../../../../examples/NAS/schema/nas_5gmm.proto) and [5GSM](../../../../examples/NAS/schema/nas_5gsm.proto) with the [message type tables](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=866). Hex sets match. 5GMM has 37 codes (`41–48, 4C–52, 54–5F, 64–6D`). 5GSM has 20 (`C1–C3, C5–C7, C9–CD, D1–D4, D6, D8–DB`). The separate security wrapper accounts for the 58th entry.
- Group [fields](../../../validation/nas/schema-fields-v8.csv) by message. Include 35 four-bit keys, 330 eight-bit keys and 8 aliases. Test every octet b in each of 39 tagged scopes using `b >> (8 − width) = key`. Of 9,984 cases, 898 match once, 9,086 have no match and zero collide. This says nothing about alias legality, unknown framing, inner namespaces or repetition.
- Join [833 rules](../../../validation/nas/schema-rules-v8.csv) with [paths](../../../validation/nas/schema-paths-v8.csv) on `rule_id`. Keep `origin_kind=message_field`. Count records, distinct origins and distinct message roots independently.

| Filter | Rules | Links | Fields | Roots |
|---|---:|---:|---:|---:|
| `readiness=INCOMPLETE` | 3 | 7 | 6 | 5 |
| `source_status=Defective` | 9 | 12 | 12 | 9 |
| `handling=Generic gap` | 2 | 30 | 30 | 23 |
| Union | 14 | 49 | 48 | 26 |

These are flags from the existing inventory. They identify review targets. They neither establish 26 failing messages nor certify the other 32. The inventory cannot detect omitted requirements such as §3.5 by counting its own rows.

## 3. Blocking cases

Offsets are zero-based bits relative to each fragment. These are hand-derived oracles for wire processing after any outer handling. No runtime results or procedure-valid exchanges are claimed. Source locations refer to the pinned [5GMM IEs](../../../../examples/NAS/schema/nas_5gmm_ies.proto), [5GSM IEs](../../../../examples/NAS/schema/nas_5gsm_ies.proto) and [rules](../../../../examples/NAS/schema/nas_rules.proto).

### 3.1 NAS-R01 · RV-02/03/05/07 · Receiver projection and recovery

**Direct contradiction.** #28 §§4.7–4.7.1 and the RV-05 matrix reject a second singleton and a short nonempty remainder in an exhaustion loop. Compare [§§7.6–7.7.3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) and [Table 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076).

| Witness | Required observation |
|---|---|
| Configuration Update Command · `7E 00 54 D1 D2` | UE processes the first indication (ACK=1, RED=0), ignores the second and ends at 40. Swap them and the result reverses. §7.6.3 requires first or first N for UE. The network rule is “should”. |
| Authentication Request · `7E 00 56 0D 02 00 00` + `20 10` + 16 × `00` + `20 10` + 16 × `11` | Same rule for TLV. Retain the first AUTN. End at 344. Canonical send must not copy both. |
| Registration Accept · `7D 00 04 01 00 00 FF 4B 01 01` | Type 6 IE container V spans [24,56). An empty Extended LADN ends at 48. Ignore FF under §7.7.3.1 example 2. Resume at 56 and obtain `rec_req=true` at end 80. See 5GMM fields 101–102. |
| (S)RTP · `02 02 02 80 02 02 60` | Two physical entries, one effective entry. The UE ignores the entry with payload type 128 and keeps 96. End at 56. This rule applies inside a counted list, independently of duplicate IEIs. |

Review target: bind action by direction, scope, IE category and error. Separate consumed spans, effective values and diagnostics. Charge all work even for ignored items. Never publish their facts. Preserve mandatory error handling and isolate inner key spaces. Test non-comprehension-required unknown and out-of-order IEs, malformed optional vs conditional IEs, and an outer length exceeding available input. No speculative search, blanket TLV-E recovery or conversion of resource errors to absence.

| R01 re-review | Evidence required for the D1/D2 case |
|---|---|
| Language | Show distinct send cardinality and receive disposition for the same field. |
| Mathematics | For the two valid occurrences `W=[D1,D2]`, show `effective(W)=[D1]` and `end(W)=40`. Define how malformed and repeated cases interact before generalizing. |
| Rust | Show where ProfilePlan binds that policy and CallState counts two spans but publishes one value. Budget failure on D2 must leave no partial message. |
| Formal | With adequate budget and independently known spans, appending an ignorable duplicate preserves effective facts. The endpoint advances by the duplicate width. Charges never decrease. |

### 3.2 NAS-R02 · RV-01/03/04/06 · Service-level-AA

`A1 50 01 01` starts with key A and SLAPI=1. No L precedes the next item at bit 8. The 8-bit source field and a case for `0A` need a typed projection **before** L presence and width are chosen (5GSM IEs 2581–2602, 2651–2658, rules 144–192, 786–809). Demonstrate `F0` for the key, `0E` for spare bits and `01` for the value with one cursor advance. Exhaust A0–AF for recognition and test spare handling separately.

[Table 9.11.2.10.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=876) requires the type to be followed by the payload. The note alone does not prove the converse. Justify both directions of `AdjacentPairs` or select the narrower rule. Decide which sequence to test for `40`, ignored item, `70` and find independent authority before rejecting a solitary `70`.

### 3.3 NAS-R03 · RV-02/03/05/06/07 · ePCO

[TS 24.008 V19.5.0 §§10.5.6.3/3A](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) distinguishes direction for `0023`. Compare PDU Session Modification Request and Establishment Accept (5GSM 259–275 and 1193–1209). Registry width cases distinguish them. The shared `AdditionalParameter` advertises eight bits and selects the empty support indicator by ID alone (5GSM IEs 724–807). Comments cannot route the downlink value.

- `7B 00 04 80 00 23 00` has a one-octet L and empty contents uplink. `7B 00 09 80 00 23 00 04 01 00 01 40` is a downlink boundary probe. L occupies two octets and bounds four content octets. Bind width, value branch and fallback together at the use site. Share a plan only under equivalent bindings.
- `7B 00 01 80` reaches the end without a marker. Test one residual byte too. Rules 210–255 need marker **or** end. Also test `7B 00 04 80 00 0D 00` uplink. [000D is a DNS IPv4 address request](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=662) but is absent from the eight marker values. Reading the same length into the protocol-options list loses list identity even if bytes round-trip.

### 3.4 NAS-R04 · RV-03/05/07 · QoS Rule

[Table 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072) settles the open count question in #28. Operations 1/4 allow 0–15, 2/6 require 0, 3/5 require 1–15. Try `01 00 03 60 01 01` and `01 00 03 A0 01 01`. Both violate the last minimum. Rules 1918–1957 give a global 0–15 and list sources. A derivation from an empty list cannot establish the minimum. Enumerating all 96 operation/count pairs gives 16 + 1 + 15 + 16 + 15 + 1 = 64 matches for this condition alone.

Keep the list endpoint separate from precedence and QFI. The 24 trailer combinations and the network restriction on QRI=0 need independent checks. Do not retire Placement from these count results.

### 3.5 NAS-R05 · RV-03/04/05 · QoS flow descriptions

[Table 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) prohibits requesting both uplink and downlink MFBR at zero. The receiver classifies it as a syntax error. In one flow use `04 03 01 00 00 05 03 01 00 00`. Change the final byte to `01` or separate the two directions across flows to remove this particular violation. Prove a bounded same-instance check over typed parameters and bind the enclosing error policy. A syntax error does not by itself determine whole-message rejection.

Note 1 also caps the aggregate number of EPS bearer identities across descriptions at 15. Test 15 vs 16 across distinct descriptions. Neither check follows from per-item widths, `AtMostOne` or `AdjacentPairs` alone. Show a source-to-plan derivation before adding any new operator.

## 4. Cross-layer review

**NAS-R06 · P0 for full coverage · Load and partial support.** #27 §4.1 and the [impact audit](../../../validation/nas/incomplete-rule-impact-audit.md) isolate three incomplete paths. #28 LD-D rejects required unsupported descendants. Define exactly when a descendant is required. For message C9 compare an absent delay-budget IE, a QFI-only entry and PFPI=1. The first two must not inherit the third gap. The third still needs a justified filter-list endpoint before it can be supported. The QFI count does not delimit that list. Separate an unknown filter component with no intrinsic width from the pending GAD shape mapping.

Proposed decision for review: require deterministic selection before entering an unsupported branch. Expose the restricted domain at Load and return typed Unsupported on selection without output. If the decision itself requires the missing layout, reject the affected plan at Load. Never narrow a declared complete profile silently. An explicit opaque contract is valid where required, e.g. [§7.5.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) limits EPS NAS message container diagnosis in Registration Request to presence and length. Do not infer nested coverage from opaque preservation.

**NAS-R07 · P1 · Value bridge.** In `01 00 01 40` the derived length is 1. An implicit proto3 `uint32 length_of_qos_rule` cannot distinguish omission from a caller setting 0 (5GSM IEs 1044–1055). Reconcile #28 §4.4 and Rust §10.1. Make the derived slot output-only or require observable input presence when checking disagreement. Test omission, explicit 0 and explicit 1 for each adapter.

**NAS-R08 · P1 · Proof and error contracts.** [AR-X](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/validation/nas/nas-schema-mapping.md) gives `7E 00 56 0D 01 00`. With enough budget the length is invalid at bit 32. Without the charge for reading L, the first fault is resource exhaustion at 32. Separate unconditional absence of success from a specified error conditional on enough budget to observe it. Align §§6.2–6.3, the eight dimensions in §7.1 and the reference to seven near §16. T8 needs the error position, rollback and retained usage. In §16.3 clarify whether every permitted output is reachable in an abstract relation or a deterministic runtime need only return one permitted result as in the T5/T6 matrix.

## 5. Decision by slice and re-review criteria

| Slice | Credit retained | Missing evidence or correction |
|---|---|---|
| RV-01 · Primitive | Bit widths and disjoint ownership | R02 masked key, R07 implicit presence |
| RV-02 · Region | Checked bounds and atomic commit | R01 local recovery, R08 first fault |
| RV-03 · Presence | Wire facts separate from applicability | R01 ignored facts, R03 direction, R05 instance isolation |
| RV-04 · SEQUENCE | Ordered fields and exit checks | R02 pairing direction, R05 nested constraints |
| RV-05 · SEQUENCE OF | Counts, progress and ordered occurrences | R01 projection, R03 dual stop, R04 limits |
| RV-06 · CHOICE | One selector consumer | R02 pre-length selection, R03 direction-dependent branches |
| RV-07 · NAS Profile | Message keys, binding and delegation | R01 receiver actions, R03 classification, R06 supported domain |

1. Resolve R01 first. Require sender and receiver oracles independently. For each witness record physical spans, effective values, diagnostics, parent position and charges. Check the positive case and a one-change negative case.
2. Resolve R02–R06 against source and normative clauses. Show the exact IR and bound plan for each case. Keep the [258 applicability conditions](../../../validation/nas/semantic-only-condition-audit.md) separate. No finding requires public caller Context. Reconcile all 10 Placement rules, 24 segments and 27 targets before retiring C7.
3. Close R07–R08 and trace each issue back through the existing RV IDs. Complete a standards-first ledger across all message directions, nested IE tables, referenced rules and chapter 7 dispositions. Include unsupported, delegated and unresolved rows. Repeat independent review on one reconciled revision. Keep NEWNAS and PFCP as separate gates.

The scans in §2 ran against documents and Schema data. No compiler, codec replay, Rust test, Lean proof or exhaustive clause audit was run. No semantic change, implementation authorization or acceptance is recorded here.
