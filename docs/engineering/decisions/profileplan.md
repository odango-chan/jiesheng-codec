# ProfilePlan storage alternatives

**Historical design study, 76a9f9b9.** [Source and assumptions](../archive/through-m/audit-30.md) · [section costs](../archive/through-m/profileplan-size.csv) · [type visits](../archive/through-m/profileplan-types.csv) · [field slots](../archive/through-m/profileplan-fields.csv) · [rule references](../archive/through-m/profileplan-rules.csv). These labels apply only to this comparison. The [scheduler experiment](../archive/through-m/audit-29.md) reuses letters for a separate question.

## Common denominator

Use 58 message roots plus six standalone IE roots. The message roots alone reach 435 of 461 definitions. Count a repeated declaration once and visit all alternatives syntactically. Distinguish a type row T, field slot F, physical header N and parameter record P. Under the study's record widths the byte estimate is

`B = 87,220 + 24T + 56F + 16N + 8P`.

The fixed term is the directory and roots, dispatch entries, 833 rules, 291 dependency edges and paired indexes for 2,148 origin/rule associations. The eight-byte literal is separate. The fixed cost is `320 + 8×480 + 8 + 24×(58+365+8) + 24×833 + 4×291 + 24×2,148 = 87,220` bytes. Divide bytes by 1,024 for KiB. The estimate excludes actual allocator overhead and per-message execution state.

| Alternative | T | F | N | P | Bytes | KiB |
|---|---:|---:|---:|---:|---:|---:|
| A · copy each path | 1,839 | 5,955 | 6,861 | 34,678 | 852,036 | 832.1 |
| B · shared type bodies | 461 | 1,930 | 2,145 | 34,678 | 518,108 | 506.0 |
| C · typed pooling and candidate inlining | 461 | 1,930 | 1,730 | 30,534 | 478,316 | 467.1 |
| D · separate direct IE bindings | 677 | 2,577 | 2,272 | 30,534 | 528,404 | 516.0 |

## Why the differences matter

- **A** keeps each caller's context local. It pays for each visit. Registration Accept alone visits 326 bodies and 1,060 slots. Use it as an expansion control.
- **B** shares a body while retaining bindings per occurrence. ABBA uses LV in Authentication Request and TLV in Authentication Result and Security Mode Command. A shared value cannot choose those frames on its own. The 427 direct sites use 164 target types. A sampled key omits full scope and continuation, so equality cannot justify sharing a bound plan.
- **C** pools ordered parameters by declared type, label and oneof membership. Literal equality alone mixes types in 37 groups. Paying 6,016 extra bytes for typed keys avoids that ambiguity. Relative to B, pooling saves 33,152 bytes. Keeping every header would cost 484,956 bytes. Removing 415 eligible headers saves a further 6,640 bytes while keeping slots and error sites.
- **D** gives each additional sampled binding its immediate IE body and shares descendants. It can localize differing bindings. It adds 216 rows, 647 slots and 542 headers over C, costing 50,088 bytes. This exceeds C’s combined savings over B.

## Decision boundary

C has the smallest conditional estimate. Preserve B as a comparison when a candidate fails. Neither size nor a contiguous bit interval establishes safe substitution. Reject inlining where a mask overlaps, a child can exit separately, a guard is unresolved or the observable failure prefix changes. Revisit D if a binding needs distinct execution behavior. Recompute with actual layouts, guards, diagnostic retention and timing before selecting a runtime representation. The [compilation owner](../../design/schema/compilation-design.md) and [current runtime](../../design/generic-codec/rust-runtime.md) govern implementation decisions.
