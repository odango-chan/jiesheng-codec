# Overview, Report, Atlas and Future PPT Mapping

[中文对应清单](MAPPING.zh-CN.md) · [English notes](speaker-notes.en.md) · [Overview PDF](out/jiesheng-proof-overview.zh-CN.pdf) · [Overview PPTX](out/jiesheng-proof-overview.zh-CN.pptx)

This mapping records correspondences only. It adds no obligation register and changes no A0–A8 status. Figure numbers follow the final Chinese edition of 31 December 2026; the English edition has the same figure numbers but may place them on different PDF pages. Atlas identifiers follow the existing `00`–`18` files in `docs/assets/verification/formal/`. Overview positions use zones Z1–Z4 and the bottom composition bands C1 and C2.

## 1. Argument topic to report, Atlas, overview and future deck

| Argument topic | Report section and figures | Atlas | Overview position | Speaking order | Future deck slide | Authority |
|---|---|---|---|---|---|---|
| Why round trips are insufficient; interface, declaration and implementation are distinct claims | §1.1–1.3, Figures 1–2 | 01-claims, 02-independence | opening; Z1/Z4 status | 0 | 1–2 | Semantic Contracts §§5.4–5.5; proof plan §1.1 |
| Independent protocol specification and input partition | §4, Figure 6 | 02-independence, 03-clauses, 04-rules | Z1 | 1 | 3 | Semantic Contracts §5.4; proof plan A0–A1 |
| Declaration interpretation, wire width and three levels | §5, Figure 7 | 05-spelling | Z2 | 2 | 4 | Semantic Contracts §2, §3, §5.4; language design |
| Local contracts, cursor handoff, shared bits, failure and budget | §6, Figures 8–12 | 06-composition | Z2 | 2 | 5 | Semantic Contracts §4, §8.4, §16.3 |
| QC-04 concrete bytes to the parameterised `n,L` branch | §7.1, Figures 13 and 15 | 18-branches | Z2, C1 | 2, 5 | 6 | Formal plan A4-NAS-003/005; Semantic Contracts §8.4 |
| Fixed demonstration candidate, mapping and hand-checked Conforms | §7.1 (Figure 14), §7.2.5 (Figure 16) | 07-mapping | Z3 | 3 | 7 | Semantic Contracts §5.5; report §7.2.5 (explicitly a demonstration model) |
| Universal conformance, single witness and quantifiers | §7.3, Figures 17–18 | 09-reconstruction, 10-witness | Z3, C1 | 3, 5 | 8 | Semantic Contracts §5.5; proof plan A4-COMMON-006 |
| Finite partition, obligation generation and proof reconstruction | §7.5, Figures 19–22 | 08-generation, 09-reconstruction, 18-branches | Z2/Z3 transition, C1 | 5 | 9 | Semantic Contracts §8.4; proof plan A4-COMMON-003–005 |
| Load admission and observable compilation equivalence | §8, Figures 23–25 | 11-admission, 12-compilation | Z4 | 4 | 10 | Semantic Contracts §§2.5–2.6; proof plan A5–A6 |
| Execution refinement, budget denial, Python and artifact | §9, Figures 26–28 | 13-execution, 14-python, 15-delivery | Z4, C2 | 4, 5 | 11 | Semantic Contracts §16.3, §16.5; proof plan A7–A8 |
| QC-04 across A0–A8: evidence boundary and fault attribution | §10, Figure 29 | 07-mapping, 16-evidence | status chips in Z1–Z4 | 3–6 | 12 | Traceability ledger; proof plan A4-NAS-003–005, A8-COMMON-004 |
| Distribution of 86 main propositions, status and conclusion limits | §11, Figure 30; Appendix B | 16-evidence | footer and C1/C2 | 6 | 13 | Traceability ledger (COMMON 68, NAS 18); proof plan |
| The two compositions: A4 and the delivery claim | §1.3 Figure 3; §7.3 Figure 18; §9.4; §11.2 | 00-overview, 15-delivery | C1, C2 | 5 | 2, 8, 13 | Semantic Contracts §5.5; proof plan A8-COMMON-004 |

Notes:

- Atlas 00-overview and 15-delivery support the two-composition relation; report Figure 3 and overview C1/C2 are paper and presentation rearrangements of the same relation.
- Atlas 17-abba is directional counterexample material from the #33 audit. This round does not reopen protocol auditing, so no new report figure is added and the historical record is not counted as new evidence here.
- Report Figures 2, 3, 6, 7, 10, 12, 15–19, 21–22, 24 and 26–30 were added or redrawn in this round; Figures 1, 4, 5, 8, 9, 11, 13, 14, 20, 23 and 25 are retained within one numbering sequence. All source is in `shared/figures/formal-figures.tex` and shared by both editions.

## 2. Future full technical deck (planned here; not produced)

Target length: about 25–35 minutes, 13–15 slides. The one-page overview is the opening map or closing summary. Each slide carries one argumentative action; details remain in the report and speaker notes.

| Slide | Title | Core argumentative action | Report | Overview position | Source / figure |
|---|---|---|---|---|---|
| 1 | One declaration, two compositions | State the question, scope and running example without implementation detail | Abstract, §1 | whole page | overview title and footer |
| 2 | Self-consistency is not conformance | Compare `80/01` under local round trip and peer; introduce three kinds of correctness | §1.1–1.3, Figures 1–2 | Z1/Z3 boundary | Figures 1–2 |
| 3 | Fix the protocol input domain first | Derive Γ from clauses; show U/I partition and Allow intersection | §4, Figure 6 | Z1 | Figure 6 |
| 4 | What does a declaration actually say? | Separate host type, field identity and wire width; A2/A3/A5 | §5, Figure 7 | Z2 | Figure 7 |
| 5 | How fields compose into a message | Cursor handoff, shared bits, residual configuration and budget | §6, Figures 8–12 | Z2 | Figures 8–12 |
| 6 | From six bytes to a parameterised class | QC-04 reading → `p_i`, remaining items and space condition | §7.1, Figures 13 and 15 | Z2→Z3 | Figures 13, 15; Atlas 18 |
| 7 | Fix a demonstration candidate and compute Conforms | Fix `u/M/π/S*`; check three clauses; distinguish second and third failures | §7.1 (Figure 14), §7.2.5 (Figure 16) | Z3 | Figures 14, 16 |
| 8 | One S carries every requirement | Four conjuncts of `F(S)`, single witness and quantifier counterexample | §7.3, Figures 17–18 | Z3, C1 | Figures 17–18 |
| 9 | How a finite proof covers arbitrary inputs | Conditional partition tree, Split/Gen and path-tagged proof tree | §7.5, Figures 19–22 | C1 | Figures 19–22 |
| 10 | Does the tool chain preserve the declaration? | A5 admission and A6 two-way observable equivalence | §8, Figures 23–25 | Z4 | Figures 23–25 |
| 11 | Execution, denial and delivery | A7 fixed-policy refinement, multi-resource denial, A8 same build | §9, Figures 26–28 | Z4, C2 | Figures 26–28 |
| 12 | How far does QC-04 reach across A0–A8? | Layer status and fault attribution; single-input evidence limit | §10, Figure 29 | zone statuses | Figure 29 |
| 13 | What is settled and what remains open | 86-obligation distribution, chosen parameters, missing evidence; close with two compositions | §11, Figure 30 | footer, C1/C2 | Figure 30; traceability ledger |

Slides 1 and 13 may reuse the overview layout, with more white space on slide 1 and a status/two-composition emphasis on slide 13. Step animations or block reveals must not change quantifiers, premises or status labels. The full deck is for a later round and is not delivered here.

## 3. Version and limits

- The overview reuses a copy of the archived 2026-12-30 `ppt-jiesheng` template and palette in `overview/ppt-schemes/` and `overview/ppt-templates/`; archive originals are untouched.
- The overview adds no obligation and changes no proof status: A0 manual evidence, A1–A6 open, A7–A8 deferred, A4-NAS-008–010 undecided, Language V1 unfrozen.
- The Chinese overview is the visual and speaking master. English supplies the image/text mapping, terminology check and notes; no separate English one-page visual is claimed. Any future English overview must be re-laid out from the same content, not machine-translated from the PDF.
