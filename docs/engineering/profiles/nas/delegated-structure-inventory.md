# NAS Delegated Structure Inventory — Registry v8

**Scope.** Sections 1–8 retain v8 history. The [final RC1 contract](#phase3-contract) distinguishes handoff, restriction and rejection by site.

## 1. Pinned source

- Repository: `odango-chan/ca-schemas`
- Commit: `73b5a7cba27c92217933cec87d414cf408812888`
- Schema: 2.4.0; Registry: v8
- Vendored rule file: `tests/fixtures/upstream/NAS/schema/nas_rules.proto`
- Blob SHA: `a5bd9f532c380109c4ee103d351c47d130a0027d`
- The inventory joins Registry rules to `delegation_rule_id` references in all 8 vendored NAS `.proto` files.

## 2. Reproduced counts

| Measure | Count |
|---|---:|
| `DELEGATED_STRUCTURE` rules | 115 |
| Readiness `DELEGATED` | **113** |
| Readiness `INCOMPLETE` | **2** |
| `boundary_known=true` | 113 |
| `boundary_known=false` | 2 |
| `value_domain_delegated=true` | 115 |
| Field-level `delegation_rule_id` references | 123 |
| Unique rule IDs referenced | 115 |
| Vendored NAS Protobuf files scanned | 8 |
| Field types | 106 bytes, 16 uint32, 1 uint64 |
| Field value source | 89 delegated, 34 wire |
| Field-local fixed-width metadata | 45 references have explicit bit_width |
| Parent-scope boundary | 78 references have no field-local length/count/bit-width and rely on the enclosing layout/boundary contract |

The current source therefore has **113 DELEGATED + 2 INCOMPLETE**, not 114 + 1. The two incomplete delegated rules are:

- `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`
- `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`

The separate `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` is an `ELEMENT_LAYOUT` rule, not a `DELEGATED_STRUCTURE` rule.

The SOR shape rule now has a deterministic TS 23.032 V19.0.0 length mapping identified (see [incomplete-rule-impact-audit.md](incomplete-rule-impact-audit.md)). Upstream tracking is [ca-schemas Issue #58](https://github.com/odango-chan/ca-schemas/issues/58). The pinned Registry still marks it INCOMPLETE until the authoritative source and tests are updated.

## 3. What the counts mean

Every delegated rule declares `value_domain_delegated=true`. A delegated value domain does not automatically mean that the generic Codec needs an external parser or caller-supplied context.

For the 113 `DELEGATED` rules, the source declares the byte boundary known. The base structural Codec can therefore frame and preserve the field's wire representation, subject to verifying the declared boundary against the actual layout. It must not invent inner semantics. A higher-level protocol component may interpret the retained value when that is required.

For the two `INCOMPLETE` rules, the source declares the boundary unknown. These require special treatment:

- Unknown Packet Filter Component: the component's own width is unknown. The parent end does not establish the component end. See §9 for the restricted decision.
- SOR GAD Shape Description: the applicable TS 23.032 Release 19 table yields a deterministic length from the current shape header. This is a source Registry correction and test task, not a caller Context requirement.

## 4. Field-reference joins

The 123 field-level references cover 115 unique delegated rule IDs. Four rules are reused across multiple fields:

| Rule | Field references |
|---|---:|
| `R-DELEGATED-PLMN-IDENTITY` | 6 |
| `R-DELEGATED-REGISTRATION-WAIT-RANGE` | 2 |
| `R-DELEGATED-SNSSAI-SST` | 2 |
| `R-DELEGATED-SNSSAI-SD` | 2 |

The machine-readable CSV is one row per field-level reference (123 rows). It includes rule readiness/boundary declaration, message and field identity, Protobuf field type, value_source, field-local bit_width/length/count metadata, source file/line, delegated specification/clause, and boundary reference. The 78 parent-scope references are the priority for the next boundary review.

## 5. Delegated owner inventory

The 113 source-declared DELEGATED rules name these value-domain owners:

| Owner family | Rules |
|---|---:|
| 3GPP | 97 |
| IETF | 5 |
| ITU-T | 1 |
| IEEE | 3 |
| Application / upper layer | 4 |
| Unidentified forward-compatibility owner | 3 |
| Total | 113 |

A textual scan finds 50 rules whose specification string says that a version/edition is not stated or not established. This is a **review queue**, not 50 confirmed missing dependencies. Where TS 24.501 uses a non-specific 3GPP reference, clause 2.2 resolves it to the latest version in the same Release. Other standards and application-owned payloads need their own source/ownership decision.

## 6. Audit limits and next work

This pass verifies counts and joins rule IDs to field references. It does not independently prove every one of the 113 declared boundaries. Section 8 separates fixed widths, outer frames and paths needing further review. For each reference, record the following facts.

1. exact start and end within the parent region;
2. whether the boundary comes from fixed width, a length field, a count, a discriminator, or the end of a bounded parent;
3. whether raw bytes can be preserved losslessly, including unknown/reserved values;
4. which layer owns inner interpretation and whether its specification/version is pinned;
5. whether Encode and Decode have symmetric consumption and preservation behavior.

Do not turn a known boundary into a claim that the delegated value is semantically validated. Do not add a caller Context parameter to solve a delegated value-domain problem.

## 7. Machine-readable inventory

[delegated-structure-registry-v8.csv](delegated-structure-registry-v8.csv) contains 123 field-level rows covering all 115 delegated-structure rule IDs found in the eight vendored NAS Protobuf files. It is a pinned audit extract, not a second source of truth.

## 8. Step 8 boundary review

Join all 123 reference keys to the [rule matrix](schema-rules-v8.csv) by rule ID and qualified owner field. Read `delegation_evidence` with the [field matrix](schema-fields-v8.csv). The following counts are references, not distinct rules.

- Of the 45 local widths, 38 match the fixed rule width directly. The six PLMN digit masks are disjoint and cover 24 bits together. The 36 NR cell ID bits and the fixed four spare bits cover five octets. Applying the rule width separately to each digit would overconsume.
- Of the 78 without local widths, six take a fixed width from the registry. For 41 single-field wrappers the enclosing message field is directly visible. Of these, 33 have a length prefix and eight have the TV conflict below. Another 28 need nested path analysis (19 length-delimited and nine remainder cases). TimeDuration needs a standalone bound. Two references remain incomplete.

**TV conflict.** The [options contract](../../../../tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto) defines LENGTH_DELIMITED by a NAS length field. The eight marked wrappers have no inner length. Their ten occurrences all have TV framing in both the Descriptor and TS 24.501 message tables.

| TV case | Owner types | Candidate handoff |
|---|---|---|
| TV-3, six occurrences | GprsTimer, AuthenticationParameterRand, EpsNasSecurityAlgorithms, TimeZone, TimeZoneAndTime | Hand off exactly 1, 16, 1, 1 and 7 value octets respectively after the tag. |
| TV-1, four occurrences | ImeisvRequest, Non3gppNwProvidedPolicies, ReleaseAssistanceIndication | Project the low four bits of the shared octet. Bind the representation of those bits in the bytes field explicitly. |

For RAND, `21 FF` followed by 15 more value octets has a complete outer span of 17. Reading FF as a length would demand 255. For a TV-1 occurrence, varying the low nibble must preserve the high tag. Never hand the whole tagged octet to a value-only delegate. Resolve the conflict before activation. Prefer an explicit occurrence-supplied bound or the existing fixed width where applicable. No new encoding format follows from these cases. Keep the pinned source unchanged pending review.

<a id="a4-handoff"></a>
## 9. #39 · Checking RC1 handoff boundaries along existing paths

The [delta probe](../../../../experiments/poc/phase3/a4_delta.py) expands 123 references by owner and field. All 115 IDs match §7. The source has 113 DELEGATED and two INCOMPLETE delegates. Only SOR shapes change readiness and the boundary-known flag, with the delegated version now pinned. The generated split is 114 DELEGATED and one INCOMPLETE. Count DELEGATED_STRUCTURE only, excluding a layout with the same readiness. Keep the §8 groups. Count one existing witness per [origin and rule](schema-paths-v8.csv). Check each type edge, repetition marker and terminal binding. A path alone cannot establish dynamic reachability.

| Open item from §8 | RC1 observation | Remaining obligation |
|---|---|---|
| 19 length-delimited references | 135 paths. Verify the length field on the chain points back to its owner. Both RemoteUeId forms use RemoteUeContext.length_of_remote_ue_id. | Deduct prefixes already consumed in the branch. The selected ServiceLevelAaParameter row controls length width. Its full size cannot stand in for the remaining FQDN. |
| 9 residual references | 19 paths. Five use an entry or data-set end, 13 have a message prefix and one needs an independent EcsAddress limit. | Verify the parent first and deduct preceding fields. PayloadContainerEntry also consumes the control octet and optional items. |
| Independent entries | Of 154 pairs, 150 begin at message fields and four at standalone IEs. Separately, TimeDuration has no direct message use or declared bounds. | The original candidate is confirmed in [§10](#owner-review). Require three available octets. |
| Two incomplete source references | Two SOR shape pairs and four unknown filter component pairs. | See [branch decisions](incomplete-rule-impact-audit.md#a4-restricted). Bind the existing shape table. Never consume the parent remainder for an unknown component. |

Tables [8.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.1.1), [8.2.19](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.19.1), [8.2.25](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.25.1), [8.3.2](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) and [8.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.9.1) support six fixed TV-3 cuts. [8.2.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.1), [8.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.10.1), [8.2.25](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.25.1) and [8.2.30](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.30.1) support four TV-1 cuts. The generated profile uses occurrence boundaries. Vary the first value octet 256 ways per TV-3 site with fixed suffix. For TV-1 hand off one octet in bytes with the upper nibble zero. Reject 16–255 on send and recompose with the original tag. Test a wrong tag, short parent and successor per site. Eight source rules declare LENGTH_DELIMITED. The [generated profile](../../../../experiments/poc/nas-rc1/profile_delta.py) uses FIXED_OCTETS for five TV-3 rules and the NAS-private TV_NIBBLE for three TV-1 rules. Reverting to length framing, changing width, adding a prefix or changing tag width at each site rejects all 40 mutations. For subsequent value checks see [§10](#owner-review).

<a id="owner-review"></a>

## 10. RC1 · Owner editions and value limits

The [edition map](../../../../experiments/poc/nas-rc1/editions.py) keys the §7 inventory by rule ID. The Actions artifact includes `delegates.json` with the original reference, clause, selected edition or dispatch family, boundary, width and field paths per rule. These 22 comparison editions make the review reproducible under [§2](https://itecspec.com/3gpp/rel-19/24.501/s/2). A change of edition requires a fresh comparison of affected clauses. No claim of tracking future versions follows.

Of 115 rules at 123 paths, 62 now have updated edition metadata in the generated contract (60 primary 3GPP pins and the two external cases below). Of these, 59 change only that metadata. Two also correct TV boundaries and one fixes TimeDuration. All 115 retain foreign value ownership. There are 114 known boundary declarations. The unknown filter component still has no independent width. The [checks](../../../../experiments/poc/phase3/a4_acceptance.py) join every path to the generated field, reject lost references, changed edition and bypassed ownership, and compare 32 IE value envelopes. A match establishes the handoff extent only.

| Source | RC1 and acceptance decision |
| --- | --- |
| [Time duration](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.19), [slice timer](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) and [TS 24.301 V19.8.0](https://www.etsi.org/deliver/etsi_ts/124300_124399/124301/19.08.00_60/ts_124301v190800p.pdf) §9.9.3.68 | Five TLV octets leave three for seconds. Standalone TimeDuration now has fixed V = 3. Keep the same width for the slice timer. Never take the caller's entire remaining input. |
| [Information](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.20), [configuration](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.21), TS 24.301 §§9.9.3.69–70 and [Registration Accept](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.1) | The 3C row says 3–6 total. The owner permits 3–9. Each presence flag adds three to one control octet. Choose the owner's 1–7 envelope for type and occurrence, retaining the original 1–4 in provenance. Only 1, 4 and 7 are exact shapes. Bits 4/5 and 2/3 respectively select the fields. Compare all 256 octets per type. For 3C, a value missing a flagged field with no valid legacy interpretation is omitted, a cut parent stops, and surplus inside the announced interval never moves 5C backwards ([§11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2)). The owner must still check the shape and procedure. |
| [PSI 2](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.41), [TS 24.007 §11.2.3.1b](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.3.1b), [IP compression](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.24) | Keep eight raw bits for PSI. Declare 0–15, with zero unassigned and other codes above 15 reserved. MAX_CID already limits 16 bits to 1–16383. No masking reserved codes to fit. |
| [TS 24.008 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf) §10.5.6.13, [TS 23.003 V19.8.0](https://www.etsi.org/deliver/etsi_ts/123000_123099/123003/19.08.00_60/ts_123003v190800p.pdf) §28.4.2 and [S-NSSAI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.8) | Check six PLMN nibbles. Only MNC digit 3 permits F as filler. With mapped SST and SD, preserve the three SD octets FFFFFF for no associated SD. Neither zero nor omission represents this eight-octet layout. |
| [Authentication response](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.17) and [TS 33.501 V19.7.0](https://www.etsi.org/deliver/etsi_ts/133500_133599/133501/19.07.00_60/ts_133501v190700p.pdf) §A.4 | Keep the 16-octet RES* specialization. Do not widen it to every EPS response size. No authentication computation is part of this check. |

External acceptance requires the selected owner, version and positive and negative vectors per use. For [TNAN SSID](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.94) select [IEEE 802.11-2024](https://standards.ieee.org/standard/802_11-2024.html). For TMGI select [ITU-T E.212 (06/2024)](https://www.itu.int/rec/T-REC-E.212-202406-I/en) Annex A for assignment context. TS 24.008 still determines the digit packing. The edition records establish neither SSID validity nor an assigned network. Application-defined and selector-dependent entries require an actual application or branch contract. RFC identifiers and dated IEEE references remain explicit. Unknown values acquire no semantic validation by having a known end. Preserve the [restricted cases](incomplete-rule-impact-audit.md#a4-restricted).

<a id="phase3-contract"></a>

## 11. Final delegation contract for #7

**Scope.** At each occurrence bind the Profile version, direction, owner, field and selected branch. Join the [original inventory](delegated-structure-registry-v8.csv) by rule and field to the same build's `nas-rc1/delegates.json` for source, edition, clause, owners, boundary and width. Follow `support.handoffs` and `support.fields` in `phase3-NAS-RC1/scope-review.json` to the plan parameter and occurrence paths. The 123 declarations expand to 865 structural paths including restricted and potentially inactive branches. Count rules, fields and paths separately.

| Mode | Rules / fields | RC1 send and receive authority |
|---|---|---|
| standard | 103 / 111 | [§10](#owner-review) pins 22 3GPP editions and two external versions. Retain numbered RFCs and dated IEEE identities. Use only the dependencies of each rule. Hand off located values only. Standards owners retain code assignment, application validity and procedural permission. |
| application | 4 / 4 | Preserve bounded content and presence for OS application ID, AA payload, ECS upper-layer information and additional information. Without an application binding, supply neither meaning nor synthetic send values. |
| selected | 3 / 3 | Retain the effective selector for Payload Container, its multiple-payload entries and PCO units. Hand off opaque content only where declared. Unknown or unavailable selection evidence cannot pick a type or match an ordinary complement. |
| unknown | 4 / 4 | Unknown Type 6, ePCO, QoS Flow and AA items follow separate receive policies. Check parent and length first. Ignore or retain only as authorized. Reception grants no send permission. Escalate 7E/7F inside 7D. |
| stop | 1 / 1 | Unknown packet filter components have no independent value width. Return Unsupported after the type and before touching the content. Never consume the parent remainder. |

**Admission and failure.** Admit only calls compatible with the restricted scope. Load publishes no plan when a required framing, dispatch or disposition contract is missing or the Profile, rule, edition and binding disagree. If a declared unsupported branch is selected dynamically, apply the [restricted cuts](incomplete-rule-impact-audit.md#a4-restricted). Bounded pass-through needs no external parser. Semantic interpretation requires a delegate matching the branch and edition.

**Cursor and budget.** The caller owns framing and the successor. Provide the exact bits or remaining region under [§9](#a4-handoff). Never consume tags, shared bits or prefixes twice. Check the end and result on receive. Check size, measurement and actual output together on send. Reserve shared budget before a delegate call and settle it on return. Overrun, exhaustion or inconsistent results cannot commit partial output. Local ignore requires an authorized protocol error with a trusted end. This design leaves actual providers, domain vectors and resource accounting for later verification.
