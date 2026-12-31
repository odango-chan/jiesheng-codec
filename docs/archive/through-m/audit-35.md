[Study index](README.md) · [Original lines 1555–1624](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1555-L1624) · Historical evidence only


<a id="joint-nas"></a>
### 4.1.35 Joint satisfiability and reachability · PROPOSED

Can a binding be true and false under the same enclosing contract? Can a revision disable another alternative? Start with the pinned snapshot and the §4.1.34 set of 11 candidates. Evaluate active parents before their children. Keep the original message direction. An occurrence is a static root and field path. A repeated occurrence represents a distinguished item, with a positive enclosing count. Each row asks a separate existential question.

[710 paths](joint-paths-v8.csv) · [82 local models](joint-stats-v8.csv) · [523 witnesses](joint-witnesses-v8.csv) · [64 conditional blocks](joint-blocks-v8.csv) · [2,048 revision sets](joint-switches-v8.csv) · [222 tail cases](joint-tails-v8.csv) · [2,268 capacity cases](joint-capacity-v8.csv)

#### Method and assumptions

Join [the previous ledger](presence-audit-v8.csv) of 122 rules and 231 bindings to [operands](condition-operands-v8.csv), [expanded paths](dependency-paths-v8.csv) and [field tags](profileplan-fields.csv). Deduplicate operand occurrences by target path. The expansion starts at 58 messages and 6 standalone roots. Of the resulting sites, 322 are uplink, 368 downlink and 20 standalone. 183 sites have executable conditional ancestors. Another dimension records 68 sites under independently selected CHOICE arms. Among 359 sites below repeated fields, require a live item at each indicated depth. These sets overlap.

Join by owner on the path for [length](length-boundary-v8.csv) and [count](count-v8.csv). Of 82 length declarations, 50 occur at 321 sites. Of 28 count declarations, 13 occur at 127 sites. An owner hit can describe a sibling. It establishes review scope only. The path columns give first source lines, outer value bounds and the parent rule. Semantic-only carrier rules remain hypotheses. Preserve an unknown width, for example the N3QAI parameter count. Never infer a wire width from a logical range.

For each model enumerate `dimensions`. The grid reconstructs deterministic equivalences directly. Enumerate free presences and disputed targets. Use the ordered postfix predicates and relation directions in §4.1.34. For inactive reads use NA and suppress dependent selection. In particular an absent request cannot satisfy an exclusion by default. Apply CHOICE exclusivity. Permit no value when the selector has an empty case, including 8, 10, 52 and 82. For 14 explicitly select EBI by ID. Share the tail octet in 12. Use one effective type for 35 and the enclosing message. Match an active list length in 48 to its parent AP. Require a positive filter count on descent through 10.2. Require a nonempty TAI witness under 22. For 73.2 check recurrence in the same tuple.

In the paths ledger `0` means absent only, `1` present only, `01` both and `-` an inactive parent. A blank witness means the requested state has no representative here. Version 0 is the snapshot relation and 1 the proposed projection. Combine witness IDs with `+` along one path. A target bit denotes presence. A selector read is a value in its own scope. Thus the presence of AP in 40 differs from the value of AP in 47. The witness alone omits unrelated siblings, opaque bytes and procedure state.

#### Reachability

| Domain | 01 | 0 | 1 | – |
|---|---:|---:|---:|---:|
| B₀ | 229 | 2 | 0 | 0 |
| B₁ | 230 | 1 | 0 | 0 |
| P₀ | 492 | 131 | 35 | 52 |
| P₁ | 495 | 130 | 33 | 52 |

B takes the union per binding over active occurrences. P counts individual paths. The 52 inactive paths split into 24 SUCI descendants in 6 identity carriers and 28 update descendants under SOR acknowledgement. The 130 absent-only and 33 present-only sites are conditional on the selected slices. No active path lost its last witness. Only rows 564 and 626 gain absence and row 609 gains presence. Other changes alter joint assignments inside an unchanged marginal domain.

The two original absent-only bindings have different causes. 72.5 handles unassigned tags outside the four known send tags. Keep the receive fallback. For 99, [§8.3.8.2A](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2a) requires a timer and cause 67 or 69 when present. Rule 98 forbids the timer for both. Removing either implication breaks this contradiction. With revised 98, W466 uses 67 and the timer. Under [§8.3.8.4](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.4) rule 100 still forbids ordinary re-attempt there. No joint assignment enables both indicators. Cause 26 adds the timer alone. Preserve the procedure qualifications of [§6.4.2.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.2).

#### Revision experiment

Apply the 13 reviewed binding edits. The 11 bits below run from least to most significant. The local `subset_counts` column uses the same order restricted to that model. A table entry counts tuples in one model. Sites sharing a model do not multiply its count.

| Rule | Model | V0 | V1 | Δ |
|---|---|---:|---:|---:|
| 2 | IPHC | 252 | 253 | +1 |
| 11 + 12 | QoS | 64 | 158 | +94 |
| 14 | UL / DL | 1134 / 189 | 1134 / 1323 | 0 / +1134 |
| 18 | SUPI | 4 | 8 | +4 |
| 28 | SD | 14 | 18 | +4 |
| 76 | UL / DL | 2 / 6 | 1 / 6 | −1 / 0 |
| 92 | ECS | 49 | 61 | +12 |
| 97 | EST | 229 | 239 | +10 |
| 98 | MOD | 116 | 121 | +5 |
| 114 | DL | 2184 | 2288 | +104 |

Across 63,113 local grid points the checksum rises from 15,085 to 16,452 with 1,368 additions and 1 removal. These are heterogeneous projections. Never count them as messages or estimate a traffic rate. For each of 2,048 masks project the bits onto each of 82 models and look up its surviving count. No model becomes empty. This tests local compatibility. Only the two endpoints also have the full path witness comparison. A common assignment across every model, carrier and procedure remains unproved.

**Boundary interactions.** For 2 use the independent value length. At 4 only the type follows. For 92 take three parsed addresses times four spatial codes times five tails, plus one opaque unspecified case. A zero indicator contributes 12 new shapes. Address nibble order remains open. For 18 normalize codes 4–7 on receive before branch selection. Preserve the raw code. For 28 with list type 0 and length 5 allow causes 0/1/3. With type 1 allow cause 3. The measure is 1 + 3·SD + mapped-SST + 3·mapped-SD using presence bits. Correct the stale summary of `R-5GMM-EXTENDED-REJECTED-NSSAI-ENTRY-LENGTH` alongside the predicate. It omits SD at 5. Retain the typed following-octets measure and [§9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) notes.

**Counted return.** Under [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13), operations 1/4 admit counts 0–15, 2/6 require 0 and 3/5 require 1–15. Apply the specific zero cases before the general wording. Of 64 pairs, 47 are modifications. Create requires two tail octets and delete excludes both. For modification test residual lengths 0/1/2. A detached final octet fails note 1. Updating only 11 gives 111 cases and misses the one-octet option. Updating only 12 also gives 111 and misses the empty option. In 1,024 switch sets exactly one is updated. Ship the two decisions together if approved.

Let n be the count, F the measured filter bytes, L the length after the rule length prefix and t the tail width. Require L = 1 + F + t. The tail ledger uses F = n for IDs and 3n as a representative full-filter size. Varying F shifts the cursor equally. `R-PACKET-FILTER-LIST-LAYOUT` and `R-PACKET-FILTER-IDENTIFIERS-LAYOUT` use CONTAINER_END. If this consumes the entire rule remainder, a selected wrapper conflicts with a positive tail in the old set of 64 cases (62 conflicts) and the revised set of 158 cases (108 conflicts). Example operation 4, n = 0, L = 2. Return immediately after the operation byte. The remaining byte is precedence. Give the selected wrapper its count and enforce the outer bound throughout. Retain the independent unresolved filter boundary in 3.

**Direction and procedure.** For 14, [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) gives 3 active operation/E pairs and counts 1–63. Delete with E clear and zero count has no parameter. Distinguish a single parameter among 7 identifiers. Other slots remain symbolic. The 6 restored downlink identifiers thus give 6 × 189 extra tuples. A direction cannot select a CHOICE arm. For 75/76 the uplink carrier has 9 octets and IPv6 subtype. Type widths are 4/8/12 plus a header and any 16-octet suffix. Remove the uplink SI6LLA = 1 with no suffix. Keep the downlink cases separate under [§9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10). For 97 the five additional causes pair with either state of the SSC field. For 114 at type 7 the 104 structural additions are two timer states times 52 cause/threshold combinations. Reapply the endpoint test of §4.1.34 before sending. Do not infer those combinations are individually sendable.

**Capacity.** In the dual-stack case of [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41), let d range over 1–63 identifier octets. Address widths A and B take 0/4/0 and 0/16/17 respectively in selector order. Exclude reserved code 3. Flags f and g require corresponding counts i and j in 1–255 when set and zero as an absent placeholder otherwise. The following-octet limit requires 2 + d + A + B + f + g + 4(i+j) ≤ 255. Of 37,158,912 count and header combinations, 797,461 fit. This is capacity alone. With both flags set and remaining capacity for k ranges, the positive ordered pairs number k(k−1)/2. Summing feasible j for each i gives the same result. For d = 8, A = 4, B = 17 the base is 33. Counts 28 + 27 fit at 253. Counts 28 + 28 need 257. Check the sum before reserving memory.

#### Derivation and limits

* Across 29 CHOICE groups containing 97 bindings, 11 have explicit numeric discriminators. At 7.1–2, 8.4–5, 72.1–4 and 74.1–2 the declared source and selected-value test agree in 1,052 width assignments. Generate the test once after domain and recovery selection. Keep 14 separate. Grouping snapshot expressions by owner, scope, relation, postfix and routed operands gives 199 representatives. 22 repeated groups have 32 extra uses. `expr_rep` proposes shared logic only. Keep every source location, charge and diagnostic.
* Of 64 blocks, 48 have a single target. Of the other 16, 9 have a common presence bit. Keep separate leaf decisions in 2, 7, 8, 84, 87, 91 and 92. A single physical step may select two alternatives. Masks follow binding order. Whole-block gating at IPHC length 4 loses `10` and at ECS indicator zero loses `100`. Preserve existing field numbers.
* For 22 combine partial lists of n identities using widths 4 + 3n, 7 or 1 + 6n, total identities at most 16. Include the empty case to get 101 distinct lengths. For 31 use 3 + criteria bytes + PSAC ≤ 255. For 70/71 use a header and one length per indicated field. For 78–80 deletion has length 1. Otherwise use 2 + 2H + P(4+n) with extension flag H and list flag P. The list has one representative entry. Zero counts in raw ranges remain boundary probes. For 81–83 require a selected ID body. CP-PRUK with format 1 still lacks an arm. Adding HPLMN cannot create that body.
* Review slices are explicit in the model dimensions. For 16/17 use carrier roles and lengths per [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4), [§5.4.2.3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.2.3) and [§5.5.2.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.2.2.1). For 25/74 use requested probability and assigned subgroup per [§5.5.1.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.3.4). An empty removal bypasses the selector. For 35 test payload type 5 at registration, control-plane types 2/7/8, UL assigned types except 10 and all assigned DL types. These choices limit the experiment. Keep permissive procedure alternatives open. Use the figure reading for 9 and the stated mode slices for 13. Do not prune untested variants. Preserve local ignore, reserved codes, delegated bodies and unresolved diagnostics separately.

**Cross-check.** Re-evaluate the retained tuples using direct Boolean cases for each postfix shape and an independent spelling of the edits. All 109,953 target evaluations agree. Recompute both differences from sets of tuples. For 2,303 populated path states verify the witness version, local model and requested target bit. These checks use the same domains. They cannot detect a shared omission in those domains.

The [proof plan](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#joint-proof) requires independent validation of witness extension and exclusions. Recheck actual layouts, effective types, error order and budgets after migration. No production execution or proof is claimed.
