[Study index](README.md) · [Original lines 762–817](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L762-L817) · Historical evidence only


<a id="registry-asn1"></a>

### 4.1.16 Registry v8 · ASN.1 expressibility audit · PROPOSED

**Question.** Which rule effects can be expressed as standard value relations? Which facts can be recovered from the existing field declarations? What still requires an explicit contract? The distinction matters. A presence constraint can express a rule once supplied. Knowing the field types alone does not tell us which predicate to choose.

**Result.** Of 833 definitions, 82 have a direct value-level representation in the reviewed subset. A separate 28 have a recoverable field order. No whole rule is approved for removal. Classification is a conservative sufficient test. A rejected shape may admit a richer standard representation after further analysis.

**Inputs and unit.** At 9b825fa, parse the typed [Registry](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto) and [option contract](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto) with the seven other pinned Schema files from 73b5a7c. Match the [audit CSV](registry-asn1-v8.csv) one-to-one to the [existing inventory](schema-rules-v8.csv) by `rule_id`. All 833 IDs, kinds and readiness values agree. All 291 distinct dependency edges resolve. Count a multi-binding rule once. Exclude notes, prose summaries and conflict citations from rule evaluation.

| Rule family | VALUE | ORDER | SPLIT | WIRE | META | HANDOFF | OPEN | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| R1 CONDITIONAL | 81 | 0 | 41 | 0 | 258 | 0 | 0 | 380 |
| R2 ELEMENT_LAYOUT | 0 | 28 | 175 | 0 | 0 | 1 | 1 | 205 |
| R3 PLACEMENT | 0 | 0 | 0 | 10 | 0 | 0 | 0 | 10 |
| R4 LENGTH_WIDTH | 0 | 0 | 0 | 3 | 0 | 0 | 0 | 3 |
| R5 ALTERNATE_IEI | 0 | 0 | 0 | 8 | 0 | 0 | 0 | 8 |
| R6 COUNT | 0 | 0 | 28 | 0 | 0 | 0 | 0 | 28 |
| R7 LENGTH_DERIVATION | 0 | 0 | 0 | 82 | 0 | 0 | 0 | 82 |
| R8 CONSISTENCY | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 2 |
| R9 DELEGATED_STRUCTURE | 0 | 0 | 0 | 0 | 0 | 113 | 2 | 115 |
| **Total** | **82** | **28** | **244** | **104** | **258** | **114** | **3** | **833** |

#### Decision procedure and evidence columns

First preserve SEMANTIC_ONLY as META, DELEGATED as HANDOFF and INCOMPLETE as OPEN. Partition the 458 EXECUTABLE definitions by the tests below. Their verdicts are independent of the older `handling` and `source_status` columns. All nine existing defect findings remain visible through the join. Eight concern HANDOFF and one concerns SPLIT. A status of EXECUTABLE describes the source. It grants no admission to a new plan.

The CSV records source lines, verdict, reason, proposed ASN.1 view, retained responsibility and a structured evidence summary. Plus-separated reason codes may overlap within one row. The final columns record input assignments, total states, accepted states, differences, assignments without a selected member, unbound members and the primary [proof task](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#registry-proof). Blank counts mean untested or inapplicable. Every row also requires RA-P1 and RA-P6.

#### VALUE · 82 value relations

Use the [Language rules](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#registry-derivation) and the [object set subset](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#object-sets). Check every binding before crediting an R1 rule. Require BOTH, an explicit optional or oneof target, no derived target or operand, and no direction dependency. Read values only from unconditional scalar slots. Presence tests can inspect explicit presence. Allow local references and a single unambiguous mandatory child of the referenced type. Retain the full expression tree and the direction of each implication.

- 81 R1 rules contain 158 bindings. By target, 39 use local component constraints, 18 use nested constraints on a mandatory child, and 24 relate a key to oneof alternatives. By implication, 61 rules are biconditional, 14 necessary only and 6 sufficient only. These two breakdowns describe the same population.
- Of the 24, 10 select a member for every tested raw key. Another 13 leave some keys without a selected member. The 837 such assignments include reserved codes and legitimate absent lists. They are not 837 defects. The [N3QAI rule](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L11963-L12212) constrains 15 of 16 members. Its [unknown member #18](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L6699-L6707) needs a separate disposition. Preserve that partial relation with component constraints. Do not infer a complete table.
- The final group contains 1 VALUE rule for [R8 mutual exclusion](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L6081-L6103). All three fields may be absent under this rule alone. A mandatory CHOICE would reject that case. Keep the separate selection obligation.

**Recount by candidate notation.** Group by the CSV column `asn1_view`. The 59 `WITH_COMPONENTS` entries cover 39 local constraints, 18 nested constraints, 1 partial N3QAI relation and 1 R8 exclusion. The 23 `COMPONENT_RELATION` entries include 10 total and 13 partial key matches. For partial matches apply the same-row relation of the object set only on the selected domain. Preserve permitted absence outside it with a separate value constraint. Restricting all keys to table membership would change the accepted set. The additional 10 `TABLE_INDEX_ONLY` entries cover 2 width rules and 8 alias rules, all under WIRE.

**Finite check.** Resolve enum literals numerically. Enumerate all bit patterns of each compared scalar and both states of presence operands. Share one coordinate for each repeated reference. Cross these with every target presence mask, or an unset union and each member in turn. Compare the typed expression evaluator against the allowed presence sets. Across 6,057 R1 input assignments the 21,802 states yield 7,584 passes and zero differences. For R8 compare three pairwise exclusions with a population count of at most one on 8 masks. Of these, 4 pass. Taken together 21,810 states yield 7,588 passes. These are predicate checks. They exclude unknown facts, physical reachability and execution.

#### ORDER, SPLIT and WIRE · remaining executable effects

- **ORDER · 28.** Require plain wire fields in declaration order, consecutive encoding order, only simple FIELD steps covering every field exactly once and a terminal END. Compare all 83 field positions. SEQUENCE recovers the order. Widths, bit positions, boundary, step identity and diagnostics still need evidence.
- **SPLIT · R1.** Of 41 rules, first classify 16 with unresolved or optional paths (PATH), then 19 involving derived data (DERIVED), 3 restricted to one operation (OP), 2 using direction (DIR) and 1 with implicit target presence (IMPLICIT). LIST and GUARD flag additional list-presence or guarded-value evidence. A [TMGI length](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L491-L516) cannot derive itself from the field whose presence it decides.
- **SPLIT · R2/R6.** Descend into all nested steps. Of 175 remaining executable layouts, first assign 34 conditional, then 22 variant, 69 repeated, 27 length-bearing and 23 other field layouts. For 28 count rules recover SIZE only on the counted projection. Preserve 25 ordinary count sources and 3 operation-dependent decisions. A zero count need not materialize an empty list.
- **WIRE · 104.** Keep 10 anchor placements, 3 width selections, 8 IEI aliases, 82 length derivations and 1 adjacency rule. A table can index an alias or a width. It cannot supply the send primary, measured region, bit ownership or recovery policy. For the [pairing rule](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1892-L1916) keep the distinction between v8 adjacency and the proposed directional obligation after receiver filtering.

#### Remaining domains and migration limits

- **META · 258.** All contain context flags. 234 use only flags and 24 also inspect message fields. Retain the entire predicate as [procedure metadata](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/semantic-only-condition-audit.md). Extracting a local conjunct and enforcing it alone can change admissibility.
- **HANDOFF · 114.** Keep one opaque layout and [113 delegated structures](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/delegated-structure-inventory.md). Of these structures, 43 have fixed sizes, 60 are length delimited and 10 use the enclosing remainder. A size alone cannot validate the delegated value.
- **OPEN · 3.** Apply [the existing impact audit](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/incomplete-rule-impact-audit.md) to the delay-budget entry, unknown packet-filter component and SOR shape description. No inference of support or fallback follows from a partial shape.

**Review order.** First compare VALUE relations and ORDER witnesses in a shadow model. Preserve the original rule IDs. Check send and receive independently before switching authority. In particular [QoS precedence](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1644-L1673) can be expressed faithfully even if its protocol interpretation needs correction under NAS-R04. No source change, runtime execution or full protocol conformance is certified here.
