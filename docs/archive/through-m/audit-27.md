[Study index](README.md) · [Original lines 1108–1145](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1108-L1145) · Historical evidence only


<a id="quant-nas"></a>
### 4.1.27 Six NAS slices measured in both directions · PROPOSED

Apply the [counting rules and pinned baselines](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.md#measurement). D means Decode, E in the operation column means Encode. N counts inputs. A is cumulative. A single value means equal counts. An arrow compares the eleven-form model with the six-form model. These results apply to the specified local decisions only.

| Slice | Op | N | R | E | A | F | K | P | B |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| REL | D | 4 | 2 | 4 | 15 | 2 | 4 | 4 | 4 |
| REL | E | 3 | 2 | 4 | 13 | 1 | 4 | 3 | 4 |
| ABBA | D | 5 | 0 | 7 | 27→25 | 3 | 8→7 | 4 | 8→7 |
| ABBA | E | 4 | 0 | 6 | 24→22 | 1 | 8→7 | 2 | 8→7 |
| P01 | D | 72 | 10 | 13 | 384→466 | 2 | 11→13 | 24 | 61→83 |
| P01 | E | 72 | 10 | 13 | 384→466 | 2 | 11→13 | 24 | 61→83 |
| P06 | D | 8 | 2 | 11 | 62→68 | 3 | 11→12 | 5 | 11→12 |
| P06 | E | 5 | 2 | 7 | 39→45 | 1 | 9→10 | 3 | 9→10 |
| P08 | D | 25 | 2 | 5 | 85→100 | 1 | 7→8 | 3 | 7→8 |
| P08 | E | 25 | 2 | 5 | 125→155 | 1 | 7→8 | 3 | 7→8 |
| RX | D | 4 | 3 | 9 | 41 | 0 | 8 | 3 | 13 |
| RX | E | 3 | 1 | 5 | 10 | 1 | 6 | 3 | 6 |
| **Sum** | D+E | 230 | 36 | 89 | 1,209→1,426 | 18 | 94→100 | 81 | 199→245 |

**What was counted.** The sample is purposive. It isolates entry selection, bounded bytes and a child frame, three distinct trailer shapes, and physical occurrence handling. It excludes the external codec, whole-message parsing, procedure authorization and unlisted invalid cases. Set semantics are fixed independently of the old Registry bindings.

| Slice | Input partitions and boundary | Structural schedule |
|---|---|---|
| REL | REL-01 plain 7E 00 with 56/58, short 7E 00 and a key outside this two-entry set. Send the two identities and one out-of-set identity. Stop at entry transfer. | C11 becomes C4. One acquisition and lookup. No assertion that FF is globally unknown. |
| ABBA | Authentication Request #7 only. Decode (L, available) = (missing,0), (1,1), (2,1), (2,2), (255,255). Send lengths 1,2,255,256. Preserve bytes. | Keep C3, frame and byte access. C8 entry disappears. C9 becomes C1. No security interpretation. |
| P01 | Operations 1–6 × counts 0,1,15 × residual 0–3 on receive or absent/P/PQ/Q on send. Import the measured filter end. Use §4.1.12 structural intervals. | One C7 with two guarded segments becomes C2 with two projected C4 slots. Include the operation row and count check. Exclude filter internals. |
| P06 | J=2. Decode (L,t) = (5,–), (6,–), (13,7), (13,8), (13,6), (12,6), (118,112), (119,113). Send absent,6,7,112,113. | One mandatory priority octet, then one guarded LV. Validate shape before accessing t. Exclude TAI content. |
| P08 | S=1,2,4,5,8 × residual 0–4 or outgoing absent,0,2,3,4 bytes. Enter after the embedded child. | One guarded three-octet raw segment. Hold the timer interpretation outside the experiment. |
| RX | RX-01 tail only under First(1). Empty, D1, D1 D2, D2 D1. Send zero, one or two occurrences using D1 as the primary example. | C6 retains physical ranks. C11 becomes C4. Skip the second complete frame. No malformed-body recovery in this slice. |

**Reconstruction.** The placement reference charges one C7 entry, predicates and each active segment transition. The new schedule charges one C2 entry, one transition per declared slot and one C4 entry per optional slot, including absence. Keep the same predicate, body and validation work. The comparison never executes both C5 and a C7 guard for the same test. Identical inner work outside the measured sites is omitted on both sides.

**Attribution.** P01 contributes +164 actions, P06 +12, P08 +45, ABBA −4, REL and RX zero. Longest single trace is 15 on both sides (RX). Charged visits rise from 1,192 to 1,409. Of 230 inputs, 101 cost more, four cost less and 125 tie. The distribution is a test design, not traffic frequency. Equal R/E/F/P follows from sharing the semantic decisions. It supplies no independent proof of the lowering.

**Sensitivity.** Delete only the modeled structural entries and transfers on both sides. Both then have 952 actions, 935 charged visits, 64 charge sites and 142 refusal prefixes. With the structural schedule restored, sweep each input from zero units to the larger of its two demands inclusive. In 225 of 1,643 pairs one side alone refuses for budget. For P08 with S=1 and zero residual, four units suffice in the reference and six in the candidate. For ABBA with L=2 and two octets available, seven suffice only in the candidate. These are counterexamples to fixed-budget equivalence under these costs.
