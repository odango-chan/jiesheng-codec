[Study index](README.md) · [Original lines 1269–1342](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1269-L1342) · Historical evidence only


<a id="residual-nas"></a>
### 4.1.31 What remains after compiling Registry v8 · PROPOSED

**Question and baseline.** Start with the [sharing model](audit-30.md#storage-nas) at [472a4db](https://github.com/odango-chan/jiesheng-codec/commit/472a4dbea6be4f1a636f8455585fe9f321e7992a). Read Schema 2.4.0 from 73b5a7c, its [rules](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto) and [options](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto). Parse nested blocks and repeated keys by source range, excluding comments. Join [atom counts](profileplan-rules.csv) and [value relations](registry-asn1-v8.csv) by ID. All 833 IDs, kinds, statuses and per-rule parameter and descriptive counts match. Deduplicating parent and referenced ID pairs gives 291 edges.

[Bytes per rule](registry-payload-v8.csv) · [Step destinations](registry-steps-v8.csv) · [Complete bitmaps and coordinates](registry-decisions-v8.csv) · [Accounting](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.md#residual-count) · [Proof obligations](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#residual-proof)

#### What Load can determine

Apply the [compilation procedure](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-residual) separately to definitions, bindings and actual checks. **0** complete runtime obligations are approved for deletion here. This does not require interpreting all 458 executable source rules. Count each definition once.

| Status or family | Count | Destination and remaining work |
|---|---:|---|
| SEMANTIC_ONLY | 258 | No dependency edge points to them. Keep expressions outside the base execution area. Preserve queryable source version, bindings and support status without adding Context. |
| DELEGATED / INCOMPLETE | 114 / 3 | Retain delegation and unresolved status respectively. Includes one delegated and one incomplete layout. Block admission where required boundaries lack evidence. |
| Executable conditions | 122 | 81 finite relation candidates. Keep original dependencies and evaluation order for 41. |
| Executable layouts | 203 | Recover 60 in closure and 9 locally only. Retain explicit schedules for 134. |
| Width / alias | 3 / 8 | One constant of one octet. Two tables retain 16 + 7 cases and defaults. Bind eight aliases by message. Check the primary key separately on send. |
| Length | 82 | 81 have no cases. Bind prefix and measurement source, including three width references. Retain the deletion constant case for QosRule. |
| Count | 28 | 25 have no cases, including 19 INFER, 5 LINK and 1 RANGE. Three retain cases. |
| Placement / consistency | 10 / 2 | Keep segments, commit order, adjacent pairing or mutual exclusion. |

Thus 1 + 81 + 25 = **107** definitions admit a fixed width or field parameter shape. Only the first directly supplies an unconditional width result. The others still require measurement, range checks and exit reconciliation. Representation does not resolve [COUNT](count-v8.csv) or [LENGTH](length-boundary-v8.csv) binding gaps. The URSP count slot represents zero but the present count has lower bound 1. For ePCO, 0023 uses one octet uplink and two downlink. Encode and Decode cannot stand for communication direction.

#### Accounting for 905 steps

Traverse conditional blocks in preorder within each [layout](element-layout-v8.csv). For 69 PLAIN or COMPOSE candidates check order and child type against [field slots](profileplan-fields.csv). Compare target, kind, length rule, effective width, length source, child type, count source and terminal END. All 168 leaves and 69 terminal entries match. Start with candidates without child references. Repeatedly add candidates whose explicit children are already included. This closure covers layout edges only.

| Recovery condition | FIELD | LENGTH_FIELD | REPEATED_ELEMENT | END | Other | Total |
|---|---:|---:|---:|---:|---:|---:|
| 60 inside closure | 130 | 10 | 7 | 60 | 0 | 207 |
| 9 local only | 13 | 2 | 6 | 9 | 0 | 30 |
| Remaining 136 | 304 | 67 | 67 | 136 | 94 | 668 |

**Budget for 698 explicit steps first.** This includes 30 steps in the 9 local candidates. With individual child interface evidence the estimate falls to 668. The other 94 steps comprise 64 blocks, 29 choices and one discriminator octet. The inventory includes 9 + 2 steps in incomplete and delegated layouts. All 905 logical sites remain traceable. A recovered END still checks the endpoint. Sum each explicit column to reproduce the estimates. Neither establishes a minimum.

#### Checking each cell of the condition tables

Recompute 158 bindings across 81 VALUE conditions. Resolve decimal and hexadecimal literals by declared enum. Concatenate keys from low to high bits in first-reference order. V denotes a raw value within its width and P a presence bit. Use one coordinate per fact. Read target presence from the state if referenced. MASK uses binding order starting at the low bit. UNION uses 0 for unset followed by members in declaration order. Conjoin using the [implication directions](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#residual-contract). Independently check each accepted count against the previous ledger. Pack and read back every bit.

| Use | Rules | States | Accepted | Bytes saved over expressions |
|---|---:|---:|---:|---:|
| Direct block reference | 29 | 2,312 | 354 | 3,060 |
| oneof relation | 24 | 9,942 | 1,671 | 7,076 |
| Other presence masks | 28 | 9,548 | 5,559 | 2,452 |
| Total | 81 | 21,802 | 7,584 | 12,588 |

There are 6,057 key assignments and 0 bitmap readback differences. The CSV stores hexadecimal words in order under words_hex. T3512 yields 0xD5. When both prerequisites hold, absence and presence are allowed. IPHC yields 0x09, allowing both absent or both present. This cannot tell the reader whether to enter the block. The 64 blocks reference 56 distinct rules. Of these sites 29 are in the first row above. The other 35 use 27 SPLIT rules. The 24 choice relations include 10 total key matches, 13 partial matches and one relation with an unbound member. Preserve N3QAI #18. Check field guards even without a block reference.

**Storage comparison.** The [candidate formats](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/rust-runtime.md#residual-runtime) share 81 headers of 16 bytes, 97 key coordinates and 159 member descriptors at 8 bytes each for the latter two groups. This totals 3,344 bytes. Table prices below include that cost. Expressions are priced separately. Add 144 bytes once per model for 18 readiness_note references.

- Original expressions cost 18,800 bytes. A 32-bit mask per key costs 27,572 bytes. Coalescing adjacent equal masks in first-reference order gives 1,386 runs at 14,432 bytes. Use the most frequent mask as default, choosing the smaller mask on ties. The 755 exceptions give 9,384 bytes.
- Enumerate 216 within-rule key coordinate permutations without changing read order. Choose dense, run or exception format per rule, breaking ties in that order. Counts are 42, 7 and 32 respectively, costing 5,184 bytes. Four rules change physical key order. Run counts for the two re-attempt indicators fall from 496 and 490 to 14 and 18. physical_order is zero-based with the low coordinate first.
- A uniform bitmap rounds each rule up to 32 bits per word. Its 717 words plus descriptors cost 6,212 bytes. Every bitmap is smaller than its expression. Selecting among the three mask formats saves only another 1,028 bytes. Prefer a single bitmap format initially. Keep expressions wherever the complete relation cannot recover first failure or the charge prefix.

#### Replacing payloads on the same basis

Of the original 478,316 bytes, the parameter pool accounts for 244,272 bytes. Registry contributes 17,410 × 8 = 139,280 bytes. Hold the remaining 339,036 bytes fixed, including 833 rule headers, 291 dependencies, support indexes and non-Registry parameters. Each row corresponds to a separate column in the per-rule CSV.

| Column | Replacement | Rule payload B | Body B | KiB |
|---|---|---:|---:|---:|
| src | Previous atom model | 139,280 | 478,316 | 467.1 |
| hot | Move out 5,469 metadata-only atoms | 95,528 | 434,564 | 424.4 |
| raw | Remove five duplicate atoms per remaining 575 definitions | 72,528 | 411,564 | 401.9 |
| pack | Bind simple operands, widths and aliases. Recover closure. Keep expressions. | 63,800 | 402,836 | 393.4 |
| loc | pack plus nine local layouts | 62,944 | 401,980 | 392.6 |
| bitmap | pack replacing all 81 relations | 51,212 | 390,248 | 381.1 |
| mixed | pack selecting among three mask formats | 50,184 | 389,220 | 380.1 |
| local_bitmap | loc replacing all 81 relations | 50,356 | 389,392 | 380.3 |

The five atoms are the rule opening, ID, kind, readiness and payload opening. Recover them from the existing header and range. Savings of 8,728 bytes from raw to pack come from widths 736, aliases 192, lengths 1,656, counts 1,200 and closed layouts 4,944. Keep atom pricing elsewhere. Recovering just the nine local layouts saves another 856 bytes.

**Decision.** Use pack as the expression-preserving comparison point. The bitmap scenario assumes all affected uses satisfy RP-P1–P6. It saves 18.41% relative to src. Keeping every expression alongside its bitmap costs 409,048 bytes. Keeping the metadata-only atoms resident adds 43,752 bytes. Avoid double counting retained descriptors. Extra schedules, resolved paths, diagnostics, dictionaries, alignment and allocator costs still require measurement. No Schema rule was removed. Rust residency and execution equivalence remain unverified.
