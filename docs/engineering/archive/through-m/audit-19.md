[Study index](README.md) · [Original lines 918–968](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L918-L968) · Historical evidence only


<a id="extent-audit"></a>
### 4.1.19 LENGTH, COUNT and BOUNDARY · Joint audit · PROPOSED

**Question.** Can a use site declare its framing once and generate both schedules? On the same v8 snapshot as [§4.1.16](audit-16.md#registry-asn1), join [R7](length-boundary-v8.csv) to the typed field, R2 action, condition and width selector. Join each [CONTAINER_END step](container-end-v8.csv) to its owner, child and [immediate carriers](boundary-sites-v8.csv). The [count map](partial-count-map-v8.csv) is a separate proposed relation. None of the files is runtime input.

#### Length authority

All 82 rule IDs resolve to one field each. The [source vocabulary](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto#L656-L687) measures octets. Of 68 tail defaults, one has a constant override. Another 14 measure a named value. Exclude the prefix itself. Classify each rule once below.

| Class | Rows | Required binding |
| --- | ---: | --- |
| TAIL | 60 | Fixed-width prefix and following element tail. Preserve actual origin, placement and child checks. |
| CASE | 1 | QoS Rule deletion requires length 1. Read the operation inside the bounded region before checking the override. |
| WIDTH_RULE | 3 | Resolve R4. A selected absent prefix is distinct from an encoded zero. |
| SHARED | 2 | Start after the full length and cause octet. |
| TAIL_GUARD / FIELD_ONLY | 1 + 1 | SOR AP controls the prefix. ECS FQDN lacks a local R2 schedule. |
| NAMED / NAMED_GUARD | 8 + 4 | Measure one named value. Resolve its active guard before consuming the prefix. |
| NAMED_FIELD | 2 | Keep ordinary FIELD actions for the 6-bit device identifier length and 8-bit Remote UE ID length. Only the latter is marked derived. |

Against R2 there are 79 LENGTH_FIELD, 2 FIELD and 1 field-only bindings. Of 82 sources, 81 are derived and 1 is wire. For the 79 without R4, widths 4/6/8/16/24 bits occur 2/1/48/26/2 times respectively. Width may come from the step. Do not infer it from an interval. A classification describes the source effect, not authorization to remove it.

#### Loop end and item end

Count by parent rule and step ID. The 53 steps have 52 owners. Extended CAG contributes two steps. Join by owner and ordered target, then separately by item type and immediate parent field. A reference to R7 records a possible span. Check the selected path and actual inclusion before assigning ownership.

| Primary stop candidate | Loops | Scope and condition |
| --- | ---: | --- |
| LOCAL | 16 | Exhaust the certified local remainder after earlier fields. For CE-31 subtract the inner S-NSSAI length and value from the containing block. |
| IE | 25 | A direct TLV, TLV-E or LV-E occurrence supplies the value end. Rebind nested calls separately. |
| IMPORT | 2 | CE-20 uses the criteria length before the optional category. CE-24 inherits only the selected UPU list tail after fixed fields. |
| GUARDED | 3 | CE-25 selects the SOR prefix or certified tail. CE-32/33 split Extended CAG under LCI and CAILI. |
| MAPPED_COUNT | 5 | CE-06/07/18/22/23 need a mapped count inside the outer list. The outer IE end alone overreads into the next partial list. |
| OP_COUNT | 2 | CE-03/52 use the selected QoS filter count before the suffix. Keep the delay-budget call to CE-03 excluded. |

The independent item analysis yields 16 fixed strides, 27 items with a local R7, 3 partial-list headers, 2 branch selectors, 2 counted records and 3 composed records. A local R7 may cover only a subfield. For example CE-12 needs the DNN and the following TAI list. A fixed stride requires exact divisibility under strict exhaustion. Preserve positivity, required multiplicity and all exclusions separately.

**Join cardinalities.** Of 82 length rules, 20 appear in the owner column, 29 in the item column and 17 in the immediate carrier column. Their union is 53 distinct rules. The other 29 lack this direct join. They may still matter through deeper children. The 53 distinct rules and 53 loop steps are different sets.

The 126 loop-to-field pairs cover 125 distinct immediate carrier fields. Of these pairs, 37 are TLV, 48 TLV-E, 2 LV-E and 39 nested. CE-04/05/14/37/40 have both direct and nested uses. These are static edges, not expanded message paths. For each row read `source` under `examples/NAS/schema/`. The `local_r7`, `item_r7` and `carrier_r7` columns correspond to the reverse loop columns in the length file.

#### Partial-list mapping and migration blockers

The [typed count table](partial-count-map-v8.csv) enumerates all type and count codes in three families. UE receipt has 112 normal rows, 112 aliases, 32 ignored counts and 128 reserved type rows. Only normal rows supply canonical send keys. Alias rows record their normalized inverse. Ignored counts require a separate send policy. A reserved type retains its explicit disposition. These classifications cover the two columns only.

- **TAI and Service Area.** Apply [the earlier TAI witness](audit-18.md#child-scope-audit) to kinds 00/01/10. For Service Area kind 11 consume the three-octet body even though the count is ignored. Keep the allowed-type check. For ordinary TAI kind 11 is reserved.
- **Extended rejected NSSAI.** [Partial headers](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L4835-L4875) of type 0/1 carry a four-bit count code `c`. Receive `min(c+1,8)` entries after the optional timer. For send require 1..8 and subtract one. Sum variable item lengths including each shared header. No fixed stride follows from the count.
- **CE-18 counterexample.** Enumerate all 16 length nibbles per layout, evaluate the [three extended predicates](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L4976-L5055), then require exact coverage of positions 1 through L after the header. Ordinary rejected NSSAI covers 1/4. Extended covers 1/4/8. At 5 only positions 1 and 5 are occupied. The current SD guard excludes 5. Do not pack the fields together, invent padding or silently consume the gap. See the [layout decision and migration gate](audit-20.md#placement-audit).
- **Extended CAG.** For [CE-32/33](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L9088-L9243), use the case table in [PR #27](https://github.com/odango-chan/jiesheng-codec/pull/27). The additional list guard alone cannot reject an illegal flag pair. Check that pair before deriving either list boundary.

**Release checks.** See [LB-P1–P5](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#extent-proof). Checked TS 24.501 V19.6.2 [TAI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=917), [Service Area](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=969), [Extended rejected NSSAI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1009) and [Extended CAG](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1021). The table gives nominal targets before IE-wide UE limits of 16 TAIs or 8 rejected entries. For Service Area type 11 send allowed type 0 and normalize 1 to 0 on receipt. Enforce consistent effective type. For Extended rejected NSSAI check cause 3 for type 001 and exclude mapped fields for cause 2. Require explicit SD for length 5. For Extended CAG separate exact send sizes from authorized excess at both entry and additional-item ends. A full release comparison remains open.
