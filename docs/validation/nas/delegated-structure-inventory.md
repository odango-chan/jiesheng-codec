# NAS Delegated Structure Inventory — Registry v8

**Disposition:** source inventory reproduced; full byte-boundary review of all delegated rules remains open.

## 1. Pinned source

- Repository: `odango-chan/ca-schemas`
- Commit: `73b5a7cba27c92217933cec87d414cf408812888`
- Schema: 2.4.0; Registry: v8
- Vendored rule file: `examples/NAS/schema/nas_rules.proto`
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

- Unknown Packet Filter Component: the component's own width is unknown. An opaque tail is safe only if the containing PacketFilter content length gives an unambiguous end; otherwise fail closed.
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

**TV conflict.** The [options contract](../../../examples/NAS/nascodec/v1/nas_options.proto) defines LENGTH_DELIMITED by a NAS length field. The eight marked wrappers have no inner length. Their ten occurrences all have TV framing in both the Descriptor and TS 24.501 message tables.

| TV case | Owner types | Candidate handoff |
|---|---|---|
| TV-3, six occurrences | GprsTimer, AuthenticationParameterRand, EpsNasSecurityAlgorithms, TimeZone, TimeZoneAndTime | Hand off exactly 1, 16, 1, 1 and 7 value octets respectively after the tag. |
| TV-1, four occurrences | ImeisvRequest, Non3gppNwProvidedPolicies, ReleaseAssistanceIndication | Project the low four bits of the shared octet. Bind the representation of those bits in the bytes field explicitly. |

For RAND, `21 FF` followed by 15 more value octets has a complete outer span of 17. Reading FF as a length would demand 255. For a TV-1 occurrence, varying the low nibble must preserve the high tag. Never hand the whole tagged octet to a value-only delegate. Resolve the conflict before activation. Prefer an explicit occurrence-supplied bound or the existing fixed width where applicable. No new encoding format follows from these cases. Keep the pinned source unchanged pending review.

<a id="device-t"></a>
## 9. T · Delegated identifier and list ownership

**Proposed correction.** [TS 24.501 §9.11.4.41](https://itecspec.com/3gpp/24.501/s/9.11.4.41) gives an octet for entry contents length. The next octet carries a spare bit and the identifier length. The vendored profile assigns two spare bits. On page 1118 of the pinned V19.6.2 PDF, figure 9.11.4.41.2 places the only internal vertical line between the bit 8 and bit 7 centres. At 144 dpi the row boundaries in points are 108.5, 146.5 and 413.5. The same-edition geometry check is in [figure_t.py](../../../experiments/poc/nas-defaults/figure_t.py). [Approved CR 7086 rev. 1](https://portal.3gpp.org/DesktopModules/CRs/CrDetails.aspx?CrId=592151) confirms seven bits. Its prose estimate 128 counts possible codes. For a direct octet count the largest is 127. No offset mapping was established.

For the candidate, reserve bit 8 and use bits 7–1. A suspended connection with 64 identifier octets has entry body length 65 and identifier length 0x40. A six-bit reader obtains zero and misplaces the next boundary. Do not switch on failure. The isolated expanded descriptor changes both masks together. Keep the pinned input unchanged. [TS 23.003 §28.22](https://itecspec.com/3gpp/23.003/s/28.22) leaves identifier assignment to the operator or application. The nonempty string hypothesis in the [port analysis](nas-schema-mapping.md#t-joint) does not establish the validity of a particular identifier.

The T job joins all 123 source field references by owner and field, checks all 115 IDs, records source boundaries and expands their list ancestors. A shared bit region remains one span. A length-delimited child owes exact consumption, and an enclosing remainder needs an independent end. The 113 declared known boundaries still need external content contracts. Retain both INCOMPLETE dispositions from §3.
