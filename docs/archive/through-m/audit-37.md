[Study index](README.md) · [Original lines 1721–1769](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1721-L1769) · Historical evidence only


<a id="rebuild-nas"></a>
### 4.1.37 Can reduced declarations reconstruct a plan? · PROPOSED

#### Inputs and unit of comparison

Use snapshot `687276c`. Keep the five type files identified by the [type ledger](profileplan-types.csv), all 461 structures, 1,930 fields, enums, options and use sites. Use [Registry v8](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto) as A. Preserve its rule order. Remove only the rule envelope for separate accounting and the descriptive keys `notes`, `summary` and `spec_ref` from the compared bodies. Keep all other values, including repeated order, cases, references and readiness notes. Extract layout step IDs in preorder for diagnostic lookup. The result is a typed projection of plan inputs. Physical scheduling and node sharing are independent of the source alternatives here.

* A retains every body. B tries whole-body defaults only for the 48 layouts, 20 measurements and 11 counts selected by the [extent review](audit-36.md#extent-nas). C tries all 315 bodies in these families and permits explicit exceptions. Match against A only when preparing the migration and scoring its output.
* One explicit body means one ID with any supplied payload. One step means one supplied layout operation including nested operations. One atom means one scalar value in a body. Include replacement indices. Exclude key names, containers, file syntax and join keys. The counts measure different things and cannot be added.

| Supplied content | A | B | C |
|---|---:|---:|---:|
| Complete bodies | 833 | 757 | 554 |
| Partial bodies | 0 | 0 | 99 |
| Explicit bodies | 833 | 757 | 653 |
| Executable subset | 458 | 382 | 278 |
| Layout / length / count | 205 / 82 / 28 | 158 / 64 / 17 | 108 / 18 / 9 |
| Steps | 905 | 757 | 314 |
| Atoms in scope | 2,716 | 2,251 | 1,091 |
| Atoms across the registry | 8,877 | 8,412 | 7,252 |

Every variant retains 833 identities with kind and readiness, 205 owner bindings and 905 diagnostic labels. That is 3,609 additional scalar values in the common catalogue. Of the owner bindings, 110 also appear as matching `layout_rule_id` on the type. Keep the owner map explicit for this experiment. Keep all 82 length links, 28 count links, 22 reverse list links and 489 field condition links. With one dense mode per ID for B and C only, the comparable totals become 12,486 / 12,854 / 11,694. B can increase this cost. With KEEP implicit and one mode on each changed row they become 12,486 / 12,097 / 11,140. These are logical values. They cannot predict lines, encoded bytes or plan memory.

#### Rebuild without the original registry

Read the [manifest](rebuild-manifest-v8.csv). Project only `id, kind, status, owner`, the selected mode and a separate `loc` vector. The other columns are results. Join [common bodies](rebuild-shared-v8.csv) with exactly one supplement, [B](rebuild-conservative-v8.csv) or [C](rebuild-compact-v8.csv). Body cells are JSON with scalar tokens stored as strings. A repeated key becomes an ordered array when it occurs more than once. Each input was serialized, parsed and expanded separately. The expander receives the type projection, catalogue and selected payloads. It cannot consult A, the other supplement, audit classes, step labels, or test outcomes to select operations.

1. KEEP copies the supplied body. AUTO has no payload. Generate defaults only for EXECUTABLE. Resolve a unique linked length field. Measure following octets within its element. NAMED supplies the measured field on that same owner. For COUNT resolve a unique count field and a unique repeated sibling pointing back to it. Count encoded elements. Use the declared limits, falling back to zero and the unsigned bit maximum. MIN overrides the lower bound.
2. For a layout use stable order by `encoding_order`, falling back to tag. Emit ONE_OF_VARIANT once at the first member of each group. Emit LENGTH_FIELD for a length link, using a fixed indicator for 8 or 16 bits. Otherwise emit FIELD or REPEATED_ELEMENT. Prefer a field layout link, then a unique child owner. Follow a reverse count link to supply ELEMENT_COUNT. Wrap a linked ordinary slot in its own CONDITIONAL_BLOCK. Append END. A repeated slot lacking termination is an unfinished candidate.
3. PATCH requires the same top-level arity. Replace each listed zero-based position with its entire supplied subtree. During packing choose this form only if it costs fewer atoms. Never execute an unfinished candidate. Restore labels after expansion. Sort object keys for comparison. Preserve every array and compare all nested values with A, then check the [independent step inventory](registry-steps-v8.csv).

#### Where the defaults lose information

B recovers 47 + 18 + 11 = 76 bodies. E45 loses the read bound on `dnn_value`. L17 and L18 lose the named target. In L18 take a DNN of 2 octets followed by a one-octet indicator and 7 octets of TAI data. The named measure is 2. The tail measures 10. Both fit the scalar range 1–100. Equal lengths in a final position cannot justify changing the relation in a reused type.

C recovers 97 + 64 + 19 = 180 whole bodies. Of the remaining 135, 127 differ and 8 lack a base. Direct layout matches include 65 SHAPE, 30 SLICE and 2 HOLD (E113 and E114). Preserve the admission decision. C keeps 24 full layouts including E4 and E18. Across 84 layouts it replaces 120 subtrees. It keeps L2 and the width links L7/L8/L13 in full. It supplies 14 named targets. It keeps C1–C3 and C24–C28 in full. C10 still needs minimum 1 because zero fits its field. The [omission ledger](rebuild-omissions-v8.csv) removes each of the 135 individual exceptions separately. Every removal changes a typed tree. Only 8 change the number of diagnostic slots. This establishes sensitivity of this representation. It does not establish minimality under all equivalent rewrites.

All 9 registry families remain. The other 518 bodies include 380 conditions, 115 delegations, 10 placements, 8 alternate identifiers, 3 width rules and 2 consistency rules. All 7 observed layout operations still occur explicitly. In A/B/C order, FIELD occurs 447/355/144 times, REPEATED_ELEMENT 80/74/64, LENGTH_FIELD 79/76/30, ONE_OF_VARIANT 29/29/6, CONDITIONAL_BLOCK 64/64/45, END 205/158/24 and DISCRIMINATOR_OCTET 1/1/1. Expanding a CHOICE slot preserves the separately declared selector. Repetition alone never selects an end condition.

#### Checks and decision

Both reconstructions match all 833 records and 905 steps. [Per-rule probes](rebuild-checks-v8.csv) compare ordered subtrees and scalar checks. For each length or count, split defaults and explicit width or value cases. Intersect the unsigned representation with declared bounds. Use the linked layout width when absent on a length field. C25 uses the declared maximum on its unsigned host. Try every integer from zero through the upper bound plus one. Record an absent width separately. Check any constant against the proposed measure. Across 106 length cases and 33 count cases, 36,122,026 and 6,462 comparisons per candidate produced zero differences. L80 and L81 alone account for 33,554,434 length checks. This tests scalar functions, without asserting reachability of any enclosing message.

Use only the 230 input keys from the [schedule experiment](audit-29.md#schedule-nas) to regenerate [local traces](rebuild-traces-v8.csv). Hold its directional templates and policy fixed. Read the ABBA bounds from the type. Bind P01 to the ordered placement segments and count maximum, P06 to the nested length range and P08 to the delegated timer width through the rebuilt layout. P01 still uses the candidate operation and tail matrix. REL and RX are controls. Those policies, the event order and tariff are shared inputs. No registry record uniquely specifies them.

Compare generated sites with the stored paths before sweeping budgets. Per candidate, 6,670 returns, 8,060 sibling continuations and 7,101 parent failures give 21,831 comparisons. Compare the admitted prefix, first error and site, retained usage, cursor and publication. There are 192 successes, 21,409 budget failures and 230 ordinary failures. No differences were observed. Checking work first changes 2,747 outcomes. Refunding on ordinary failure changes 228. Two ordinary failures have no paid prefix. Both mutations preserve the source declarations. Thus declarations alone are insufficient for behavioral equivalence.

**Decision.** Start migration review with B. Target whole-body defaults and named exceptions from C. Replacing its positional edits with the 84 original layouts also rebuilt A exactly. This retains 638 full and 15 partial bodies, 527 steps and 7,613 atoms. The extra 213 steps cost 361 atoms and avoid an editing dependency on numeric positions. Keep positional edits as experiment data. Preserve independent source maps and the [versioned expansion contract](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-rebuild). See the [remaining proof obligations](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#rebuild-proof). This experiment generated neither executable Rust plans nor whole-message conformance results.
