[Study index](README.md) · [Original lines 791–850](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#L791-L850) · Historical evidence only


<a id="s-length-audit"></a>
## S · Length limits and Relay Key Request (proposed)

The input is the R experiment over the pinned NAS schema. V counts content octets. A total in a message includes its actual tag and length prefix. TS 24.501 V19.6.2 §8.1 treats column 6 as informative. TS 24.007 V19.5.0 §§11.2.1.1.1–4 give the form and length encoding. The following decisions concern physical limits. They do not make every shorter value valid.

| Mandatory occurrence | Source in TS 24.501 | Decision |
| --- | --- | --- |
| Relay Key Request parameters | §8.2.34.1 LV 22–65537 versus §9.11.3.89 Type 6 | Keep both interpretations explicit. LV caps V at 255. The proposed LV-E caps V at 65535. |
| Establishment Accept, authorized QoS rules | §8.3.2.1 LV-E 6–65538 and §9.11.4.13 Type 6 total 7–65538 | V 4–65535. Without IEI the total is 6–65537. Preserve the following Session-AMBR. |
| Service-level Authentication Command, AA container | §8.3.17.1 LV-E 5–65538 and §9.11.2.10 Type 6 total 4–65538 | Cap V at 65535. Under §6.3.1a.2 send the supplied payload. Include its type when supplied. |
| Service-level Authentication Complete, AA container | §8.3.18.1 LV-E 5–65538 and §9.11.2.10 | Same cap. Under §6.3.1a.3 send the upper-layer payload and echo the type when received. |

### Why the Relay width needs a decision

The pinned ETSI PDFs reproduce the conflicting row and definition on PDF pages 794/980 (V18.14.0), 835/1024 (V19.6.2) and 839/1028 (V19.8.0). The LV interpretation follows the format column. The LV-E proposal follows the explicit Type 6 definition and figure 9.11.3.89.1 with two length octets. The total 65537 is consistent with the latter. The lower total 22 would leave only 20 content octets in LV-E. This covers the service code, nonce and UIT octet (3 + 16 + 1) without any identifier. Keep 21 as a comparison floor only. Require an explicit binding before execution. No automatic fallback or standards correction is implied.

* UIT 0. Under §§9.11.3.89 and 9.11.3.4, start the identity at octet 2. The nested two-octet length survives. Identity contents have a physical ceiling of 233 under LV or 65513 under LV-E after 20 + 2 octets. Validate the selected SUCI separately.
* UIT 1. TS 33.503 V19.2.0 specifies the NAI representation. TS 23.003 V19.6.0 §28.7.11 caps that NAI at 254 octets. For this binding V is bounded by min(carrier, 20 + 254), hence 255 or 274. This is a safe ceiling. Neither attainability nor identifier syntax follows. The Go delegate accepts opaque data. Its 65535 stress case tests framing alone.
* The sole IE without either endpoint is TimeDuration. TS 24.501 §9.11.2.19 references TS 24.301 §9.9.3.68. V19.6.0 gives Type 4 total 5, hence V 3. Record this as an external contract candidate. The current bytes declaration and unversioned delegation alone cannot establish the result.

### What can be omitted

Read the raw 833 rules, the P declarations and the R execution projection independently. Generate S declarations and Python stubs. Compare field identities, reconstituted type limits and every effective form and interval with the Go projection. The latter uses the R engine with isolated descriptor changes. This is a validation adapter.

| Population | Result |
| --- | --- |
| 58 messages, 177 IEs, 226 helpers | 461 structures, 1930 fields, 737 reference edges. 154 CHOICE arms and 94 repeated fields. 34 have SIZE. |
| 177 IE types | 88 equal endpoint pairs, 88 unequal pairs, 1 delegated absence. Only 4 products passed the strict scalar coverage test and matched the old pair. |
| 427 uses, 854 possible endpoints | 407 lower and 390 upper endpoints already inherited. After 3 upper corrections, 800 inherit (93.68%). Keep 20 lower and 34 upper overrides at 48 sites. |
| 218 layouts, 932 steps | 167 calls by layout ID, 15 steps with a named length source. Audit 28 count rules and 5 count cases independently. |
| 82 measurements | 68 following regions and 14 named targets. None include their own length. Keep the constant 1 when deleting an existing QoS rule. |
| 79 statically sized determinants | 4, 6, 8, 16 and 24 bits occur 2, 1, 48, 26 and 2 times. Their direct maxima are 15, 63, 255, 65535 and 16777215. |
| 3 width rules | Fold the ePCO protocol-option default to 8 bits. Keep 16 ePCO container cases and 7 AA cases. The latter also admit an absent indicator. |

The declarations contain 98 enums, 680 entries and 185 explicit scalar range pairs. Starting separately from messages and IEs gives 348 syntactic paths from 70 roots covering all 82 measurements. Of 94 lists, 8 have both SIZE and a default count target binding, 26 only SIZE, 20 only that binding and 40 neither. Check cases, region ends and delegation separately before concluding a list is unbounded.

A two-octet bound is unsafe for both 24-bit ECS determinants viewed in isolation. An enclosing frame can still impose a much smaller limit. For the rejected S-NSSAI lengths the 4-bit ceiling of 15 leaves the independent maxima 4 and 8 intact. S retained NSSAI 72 versus 144 and EAP 1500 versus 1501. [T](t.md#t-joint) revises that disposition. Equality of observed samples cannot justify erasing them.

Under the closed-product hypothesis the four candidates are EthernetHeaderCompressionConfiguration, FiveGsAdditionalRequestResult, FiveGsDrxParameters and NbN1ModeDrxParameters. Each supplies both bounds from bit coverage after erasure. Require separate evidence of closure before adopting the rule outside the experiment. P to S removes 8 type endpoints (352 → 344) and 3 slot endpoints (75 → 72, includes slots outside the 427). Total 427 → 416, down 2.58%. The measured source files shrink from 524490 to 524246 bytes. The descriptor set shrinks from 914687 to 914659 bytes. The Relay width decision remains explicit. These are declaration counts, unrelated to the earlier 416 behavioral differences.

### Independent controls

TS 24.501 §9.11.2.10 table note and figure 9.11.2.10.5 require an associated payload immediately after its type. §§9.11.2.13 and 9.11.2.15 define the components. For a single payload, subtract 3 octets for its tag and length. If preceded by the type, subtract another 3. The largest payload contents are 65532 and 65529 respectively. Other parameters reduce both. A type-only or interrupted pair fails. In the directed control, payload alone succeeds in both messages. The old symmetric check over-rejects 10 targeted cases. Preserve the implication in the structural profile. The decision to supply or echo a type belongs to the procedure.

The AA IE itself can carry a one-octet pending indication. Keep the occurrence floor of 3 only as a control. The separate floor-1 experiment restores 4 short structural round trips. A pending indication alone does not discharge the payload obligation. A single payload needs at least 4 content octets or 7 with the type. Neither sending rule alone authorizes a receive rejection.

### Replay and reproducibility

Run the NAS open types and selector audit workflow. The nas-relations artifact holds generated sources, descriptors and stubs. In joint-results inspect s-types, s-fields, s-enums, s-lists, s-sites, s-steps, s-paths, s-measurements, s-cases and s-counts (CSV). Paths enumerate syntactic references through alternatives. They do not assert joint reachability. Compare s-reference, s-lv, s-wide, s-aa and s-directed probes and the per-input s-wide-errors.csv. Each width is tested without fallback.

* With LV fixed, correcting the four ceilings preserves all 14017 Decode and 1957 same-input Encode observations in the campaign, including the 638 Q recoveries. The LV-E alternative preserves successful values, acceptance and same-input encodings there. Strong diagnostic equivalence fails for [37 rejections](r-s-relay.csv) (1 sample, 34 prefixes, 2 extensions).
* The old LV reader sees length zero. With LV-E, 1 incomplete indicator fails at offset 4 and 33 short bodies fail at offset 6. In 3 complete regions V is 33. After the first 20 octets the 13 remaining start with 01 02, declaring 258 with only 11 available. All fail inside the identity. The engine reports 13 in its child diagnostic. Keep that observation separate from an absolute cursor. Bytes appended after the outer region cannot complete the child.
* Run 90 probes per arm across five arms. In a synthetic SUCI control keep the 13 content octets and insert the inner length. Set outer V to 35. In each matching LV and LV-E profile, an inner length of 12 leaves trailing octets, 13 round-trips exactly and 14 fails the length check. Keep the original sample unchanged.
* Targeted probes exhibit different successful domains. A 21-octet opaque body can round-trip with its own width and fail with the other. At 255 and 65535 test the last encodable value and grow the object on Encode. Check rejected calls publish no partial result and leave input bytes intact. The QoS stress list uses repeated identifiers to exercise framing. It is outside a valid session procedure.
* The arithmetic control checks 1647020 parent, header, suffix and length combinations, exhaustive through 16 bits for the listed widths plus edge cases at 24 bits. Pyright resolves 461 classes, 1929 fields and 1 shim. Buf resolves 427 IE uses. Stub syntax trees match P. These finite checks do not establish equality for every input, budget or external delegate.

See [wire rules](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/design/schema/encoding-rules.md#length-measurement) and [NI-P20–23](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md#length-s).

[CI #124](https://github.com/odango-chan/jiesheng-codec/actions/runs/52703024915)
