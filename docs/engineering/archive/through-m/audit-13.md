[Study index](README.md) · [Original lines 628–687](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L628-L687) · Historical evidence only


<a id="flow-cases"></a>

### 4.1.13 NAS-R05 · QoS Flow Descriptions · PROPOSED

**Question.** Can the current source and generic model express both a value relation inside a repeated description and a total across descriptions? Compare [TS 24.501 V19.6.2 Table 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063), [Notes 1–2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066), [Profile #27 §8.5](https://github.com/odango-chan/jiesheng-codec/pull/27) and [FM-P1–P8](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#match-proof).

#### Source evidence before extending the language

Use Schema 2.4.0 at 73b5a7c, Registry v8 in 9b825fa. Join the [description](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L1999-L2109), [value union](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L2111-L2227), [seven parameter IDs](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_common.proto#L213-L221) and [layouts](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L692-L763). Bind role and direction by occurrence. The three direct 79 sites are [Modification Request #11](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto#L217-L232), [Establishment Accept #18](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto#L1175-L1190) and [Modification Command #12](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto#L2365-L2380). All use optional TLV-E. Their SEMANTIC_ONLY applicability conditions do not implement parameter checks.

| Source → current IR | Evidence and gap |
| --- | --- |
| [COUNT](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1960-L1986) → C6 | Count emitted items or use zero on delete. A global 0–63 does not impose create and modify minima or E. Specialize [LD-C](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-c) by (operation,E). |
| Parameter ID → C4 and [typed values](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L2265-L2323) | IDs 04/05 select #6/#7 with magnitude #2. ID 07 selects #9. Per-item types do not relate two items. An opaque unknown member cannot supply an MFBR or EBI fact. |
| [MO condition](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1837-L1860) → C4 | BOTH and BICONDITIONAL refer to the EBI alternative. The required send implication is `hasEBI ⇒ direction ≠ MO`. Unconditional equivalence falsely requires EBI on network send. If evaluated only inside the selected case, the absent case is unreachable there. Establish guard placement before claiming a runtime fault. |
| [Existing consistency kinds](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto#L694-L728) → C2 | Pairing and exclusion alone cannot distinguish equal key lists with different magnitudes or count selected grandchildren. [COUNT sources](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto#L619-L624) count constants or encoded elements. Neither gives a filtered aggregate. |

**Proposed plan.** [Declare the constraints](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/encoding-rules.md#match-authoring) once. Map `up`, `down` and `identity` to #6, #7 and #9. Map `magnitude` to #2 within the active rate. [LD-M](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-m) derives the internal [CountWhere](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#match-count) expressions below. The field numbers identify the existing wire tree. This source proposal does not replace a v8 rule.

```text
C3(IE value) → C2(C6(#1 descriptions until end), check B)
description[i] → C2(QFI #1, op #2, E #3, n #4, C6(#5 parameters, n), check U,D)
parameter[j] → C2(ID #1, L8 #2, C3(L8, C4(ID), Exact))
U = CountWhere(description[i], #5[*], case #6 AND #6.#2 = 0, 1)
D = CountWhere(description[i], #5[*], case #7 AND #7.#2 = 0, 1)
B = CountWhere(IE, #1[*].#5[*], case #9, 16)
request → NOT(U = 1 AND D = 1)
local bound → B ≤ 15
```

Use the same projection for the two local flags. Compute B independently over accepted owners. A known malformed value cannot fall back to the unsupported-ID discard. The full UE predicate needs external state. Do not substitute the number of distinct QFIs, the number of descriptions or a sum of successive message counts.

#### Observations for independent review

Hexadecimal fragments use zero-based octet offsets and exclusive ends. Hold request applicability fixed for rate comparisons. Each case isolates its predicate. No complete procedure acceptance is inferred.

| ID | Input or change | Required observation |
| --- | --- | --- |
| FM-01 | `79 00 0D 01 60 02 04 03 01 00 00 05 03 01 00 00 7B 00 01 80` | One description [3,16). Zero magnitudes start at 9 and 14. Reject send. On optional receive report syntax at bit 112, roll back the IE and resume at bit 128 before 7B. |
| FM-02 | FM-01, octet 15 → 01 | Same keys, counts, units and widths. The downlink rate becomes nonzero. No dual-zero violation. |
| FM-03 | `79 00 10 01 60 01 04 03 01 00 00 02 60 01 05 03 01 00 00` | Descriptions [3,11) and [11,19) pass this check separately. No cross-instance pairing. |
| FM-04 | `79 00 10 01 60 03 04 03 01 00 00 FE 01 FF 05 03 01 00 00` | With FE unsupported, discard [8,11). Physical count 3. Witness indices 0 and 2. Diagnose at offset 17, resume at 19. |
| FM-05 | Swap 04 and 05 in FM-01, then separately replace 04 with 02 | Reversal retains the violation. A guaranteed rate does not match. Unit 00 on receipt with magnitude 0001 still gives a positive rate. |
| FM-06 | `01 20 40`, `01 40 00`, `01 60 00` | Only deletion satisfies the header predicate. Nonempty extension has E=0. Malformed L8 cannot create a zero fact. |
| FM-07 | `07 01 50` | EBI 5. UE-originated 5GSM send fails. Network absence passes this direction check. A receive action needs separate authority. |
| FM-08 | 16 distinct description paths, one typed EBI each except the last. Add one there. | 15 → 16. First excess path is description index 15. This tests occurrences only, independent of identity allocation or uniqueness. |
| FM-09 | 14 prior contributions plus one new, versus 15 plus the same new one | Local contribution 1 in both. External totals 15 and 16. Replacing one existing contribution with one leaves the total unchanged. |
| FM-10 | Stage a child crossing the threshold, then undo it. Repeat with budget failure. | No leaked match or witness. An authorized discard retains charges. Resource failure aborts without publication. |
| FM-11 | List containing only `UpZero` and `DownZero` | Each item separately avoids one subtype. The complete list avoids neither. Only the list-level union rejects the pair. |
| FM-12 | 16 descriptions with 0, 15 or 16 EBI occurrences in total | The local size check passes, passes and fails respectively. Applying it to descriptions would fail all three. |
| FM-13 | Remove the projection binding, keeping the type name and comment | Load cannot admit this as an executable constraint. |

#### Finite evidence and limits

- FM-11 uses the seven events and lengths 0–6 below. The union of two whole-list exclusions agrees with the two saturated flags on all 137,257 words. Moving the union inside the element test misses 44,814 violations.
- FM-12 enumerates 0–18 descriptions and every possible prefix contributing one EBI per description, followed by zero contributions. All 190 pairs agree with saturation at 16. A size limit on descriptions falsely rejects 48. These are abstract checks of the local predicate only. No ASN.1 or Protobuf compiler was run. FM-13 is a planned negative test.
- For operations 1–3 compare both E values and all 64 counts. The header predicate admits 63 + 1 + 126 = 190 of 384. The isolated v8 count source and range admit 258. The 68 differences include E and minimum checks. This does not describe actual decoder behavior.
- Enumerate lengths 0–6 over seven events (uplink and downlink MFBR each zero or positive, EBI, other and discarded). Compare two first-witness flags with independent existence tests on 137,257 words. For 937,924 cuts including empty sides, reset both flags at the cut. Flattening the two descriptions falsely reports 72,030 violations. These are abstract projections, including repeated events, without a claim of wire legality.
- Compare all 65,536 binary contribution patterns over 16 descriptions. For three child sizes in 0–16, compare both merge orders with the first 16 paths of direct concatenation, then omit the middle child. All 4,913 triples agree. These comparisons and the FM-01–04 offset arithmetic do not run the Codec or discharge formal obligations.
