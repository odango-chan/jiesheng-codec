# Overview, Report, Atlas and Future PPT Mapping

[中文对应清单](MAPPING.zh-CN.md) · [English notes](speaker-notes.en.md) · [Overview PDF](out/jiesheng-proof-overview.zh-CN.pdf) · [Overview PPTX](out/jiesheng-proof-overview.zh-CN.pptx)

This mapping records correspondences only. It adds no obligation register and changes no A0–A8 status. Figure numbers follow the fourth-round Chinese edition of 31 December 2026; round five corrects the parameter and labels of Figures 15 and 19 without adding or removing figure numbers. The English edition keeps the same figure numbers but may place them on different PDF pages. Atlas identifiers follow the existing `00`–`18` files in `docs/assets/verification/formal/`. Overview positions use the round-five structure: left A0→A1, top A2/A3, centre A4 (1)/(2)/(3), right A5–A8 plus shared preconditions, and bottom C2.

## 1. Argument topic to report, Atlas, overview and future deck

| Argument topic | Report section and figures | Atlas | Overview position | Speaking order | Future deck slide | Authority |
|---|---|---|---|---|---|---|
| Why round trips are insufficient; interface, declaration and implementation are distinct claims | §1.1–1.2, Figures 1–2 (§1.3 continues the same argument) | 01-claims, 02-independence | page header; left A0/A1 and right A8 status | 0, 7 | 1–2 | Semantic Contracts §§5.4–5.5; proof plan §1.1 |
| Independent protocol specification and input partition | §4, Figure 6 | 02-independence, 03-clauses, 04-rules | left A0→A1 source cards, U/I/J/B nested box and Allow box | 1 | 3 | Semantic Contracts §5.4; proof plan A0–A1 |
| Declaration interpretation, wire width and three levels | §5, Figure 7 | 05-spelling | top A2 bit strip and “unique interpretation” | 2 | 4 | Semantic Contracts §2, §3, §5.4; language design |
| Local contracts, cursor handoff, shared bits, failure and budget | §6, Figures 8–12 | 06-composition | top A3 composition labels, child/transition/parent row and induction line | 2 | 4 | Semantic Contracts §4, §8.4, §16.3 |
| Two readings of one QC-04 message | §7.1, Figures 13–14 | 18-branches | centre A4 (1) byte axis, shared endpoints 5/6, `S*` and `S_end` rows | 3 | 5 | Formal plan A4-NAS-003/005; Semantic Contracts §8.4 |
| From the six QC-04 octets to the parameterised `n,L` branch | §7.1, Figure 15; §7.5, Figure 19 | 18-branches, 08-generation | centre A4 (2) partition tree, cursor bar, parameter formulas and Split/leaf note | 4 | 6 | Formal plan A4-NAS-003/005; Semantic Contracts §8.4 |
| Fixed demonstration candidates, mappings and hand-checked Conforms | §7.2.5 (Figure 16) | 07-mapping | centre A4 (1) candidate rows, A4 (3) table and bottom formula strip | 3, 5 | 7 | Semantic Contracts §5.5; report §7.2.5 (explicitly a demonstration model) |
| Universal conformance, single witness and quantifiers | §7.3, Figures 17–18 | 09-reconstruction, 10-witness | centre A4 (3) and bottom `Conforms`/`F(S)` strip | 5 | 8 | Semantic Contracts §5.5; proof plan A4-COMMON-006 |
| Finite partition, obligation generation and proof reconstruction | §7.5, Figures 19–22 | 08-generation, 09-reconstruction, 18-branches | centre A4 (2) tree, Split/leaf note and A4 formula strip | 4, 5 | 9 | Semantic Contracts §8.4; proof plan A4-COMMON-003–005 |
| Load admission and observable compilation equivalence | §8, Figures 23–25 | 11-admission, 12-compilation | right A5 and A6 artifact chains, vertical long dashed arrows | 6 | 10 | Semantic Contracts §§2.5–2.6; proof plan A5–A6 |
| Execution refinement, budget denial, Python and artifacts | §9, Figures 26–28 | 13-execution, 14-python, 15-delivery | right A7 and A8; shared-preconditions dashed box | 6, 7 | 11 | Semantic Contracts §16.3, §16.5; proof plan A7–A8 |
| QC-04 across A0–A8: evidence boundary and fault attribution | §10, Figure 29 | 07-mapping, 16-evidence | A4 formula strip, left A1 status and footer | 5, 7 | 12 | Traceability ledger; proof plan A4-NAS-003–005, A8-COMMON-004 |
| Distribution of 86 main propositions, status and conclusion limits | §11, Figure 30; Appendix B | 16-evidence | footer status line and C2 band | 7 | 13 | Traceability ledger (COMMON 68, NAS 18); proof plan |
| The two compositions: A4 and the delivery claim | §1.5 Figure 3; §7.3 Figure 18; §9.4; §11.2 | 00-overview, 15-delivery | A4 heading (first composition) and C2 band (second composition) | 0, 7 | 1, 13 | Semantic Contracts §5.5; proof plan A8-COMMON-004 |

Notes:

- **Atlas 00-overview and 15-delivery** support the two-composition relation; report Figure 3 and overview C2 are paper/presentation rearrangements of the same technical relation.
- **Atlas 17-abba** is directional counterexample material from the #33 audit. This round does not reopen protocol auditing, so it adds no report figure and is not treated as new evidence for the proof method here.
- The round-five correction to Figures 15 and 19 is: $r_i=(n-i)+t$; in the P-only branch $t=1$, so $r_i=n-i+1$ and only $r_n=1$. Also $R=L-1-n$; $n\le L-2$ corresponds only to $R\ge1$, while exactly one tail byte additionally requires $R=1\Leftrightarrow L=n+2$. Whether the observation is permitted must be checked separately by A4's Allow/mapping argument; it does not follow from sufficient space.
- Report Figures 2, 3, 6, 7, 10, 12, 15–19, 21–22, 24 and 26–30 were added or redrawn in round four. Round five preserves all figure numbers and historical figures, changing only the relevant mathematical and label positions in Figures 15 and 19. All source remains in `shared/figures/formal-figures.tex` and is shared by both editions.

## 2. Future full technical deck (planned here; not produced)

Target length: about 25–35 minutes, 13 slides. This round redoes only the one-page overview; the full 13-slide deck waits for Owner review of that page. Each slide carries one argumentative action; details remain in the report and notes.

| Slide | Title | Core argumentative action | Report | Overview position | Source / figures |
|---|---|---|---|---|---|
| 1 | One declaration, two compositions | State the question, scope, two compositions and running example without implementation detail | Abstract, §1 | whole page | overview title, C2 and footer |
| 2 | Self-consistency is not conformance | Compare `80/01` under local round trip and peer; distinguish three kinds of correctness | §1.1–1.3, Figures 1–2 | left A0/A1 and right A8 boundary | Figures 1–2; Atlas 01–02 |
| 3 | Fix the protocol input domain first | Derive Γ and the U/I/J/B partition; show the Allow intersection | §4, Figure 6 | left A0→A1 | Figure 6; Atlas 02–04 |
| 4 | Fields, composition and induction | A2 unique interpretation and wire width; A3 SEQUENCE/CHOICE/REPEAT/NESTED, local contracts, child to parent | §5–6, Figures 7–12 | top A2 and A3, and the two top dependency rails | Figures 7–12; Atlas 05–06 |
| 5 | Two readings of one message | Share the byte axis `01 00 03 0xA1 03 09`; list end 5 and body end 6; `S*` precedence versus `S_end` second item | §7.1, Figures 13–14; §7.2.5 | centre A4 (1) | Figures 13–14; Atlas 18 |
| 6 | From one instance to arbitrary inputs | Conditional partition tree, cursor bar, Split coverage/restoration; `p_i`, `r_i`, `t`, `R` and the corrected bound; finite samples are not universal | §7.1, Figure 15; §7.5, Figures 19–22 | centre A4 (2) and bottom formula strip | Figures 15, 19–22; Atlas 18, 08, 09 |
| 7 | Demonstration candidates and hand-checked Conforms | Fix `u/M/π/S*`; check three clauses; distinguish missing representation, no result and unpermitted result | §7.2.5 (Figure 16), §7.2.3 | centre A4 (3), A4 (1) candidate rows and formula strip | Figure 16; Atlas 07 |
| 8 | One S carries all requirements | Four conjuncts of `F(S)`, MapOK/Reverse, single witness and quantifier counterexample; V1 ambiguity discipline as a separate premise | §7.3, Figures 17–18 | centre A4 formula strip and status | Figures 17–18; Atlas 09–10 |
| 9 | How a finite proof covers arbitrary inputs | Split/Gen, path tags and parent reconstruction; no fully automatic decision procedure is claimed | §7.5, Figures 19–22 | centre A4 (2) tree, Split/leaf note and A4 formula strip | Figures 19–22; Atlas 08, 09, 18 |
| 10 | Admission and compilation preservation | A5 parsing/admission and stage/error classes; A6 two-way observable equivalence and budget prefixes | §8, Figures 23–25 | right A5 and A6 with vertical long dashed arrows | Figures 23–25; Atlas 11–12 |
| 11 | Execution, denial and delivery | A7 fixed-policy refinement, first denial and rollback; A8 same-build, wheel and runtime data flow | §9, Figures 26–28 | right A7, A8, shared-preconditions box and C2 | Figures 26–28; Atlas 13–15 |
| 12 | How far QC-04 reaches across A0–A8 | Layer status; `S*`/`S_end` in A4 (3) are not real Schema evidence; open A4-NAS obligations | §10, Figure 29 | A4 formula strip, left status and footer | Figure 29; Atlas 07, 16 |
| 13 | What is settled and what remains open | Distribution of 86 main propositions, parameters and missing evidence; close with the two compositions | §11, Figure 30; Appendix B | C2 band and footer status | Figure 30; traceability ledger; Atlas 16 |

Slide 4 merges the earlier “declaration interpretation” and “field composition” into one page, so the two QC-04 steps — “two readings of one message” and “from one instance to arbitrary inputs” — become Slides 5 and 6 while keeping 13 slides. Slides 1 and 13 may reuse the overview layout, with more white space on Slide 1 and stronger status/two-composition emphasis on Slide 13. Step animations must not change quantifiers, premises or status labels. The full deck is for a later round and is not delivered here.

## 3. Version and limits

- The overview reuses a copy of the archived 2026-12-30 `ppt-jiesheng` template and palette in `overview/ppt-schemes/` and `overview/ppt-templates/`; archive originals are untouched.
- The overview adds no obligation and changes no proof status: A0 manual evidence; A1–A6 open; A7–A8 deferred; A4-NAS-008–010 undecided; Language V1 unfrozen.
- The Chinese overview is the visual and speaking master. English supplies the image/text mapping, terminology correspondence and notes; no separate English one-page visual is claimed. Any future English overview must be laid out from the same content file, not machine-translated from the PDF.
- Round-five visual comparison and rendering records are in `QA-2026-12-31-round5.zh-CN.md`; the arithmetic counterexample record is in `checks/QC04-CHECK-2026-12-31.txt`.
