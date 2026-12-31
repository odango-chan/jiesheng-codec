# Overview: English terms and figure/claim correspondence

**Chinese overview:** `overview.zh-CN.tex` / `overview.zh-CN.pdf`  
**Editable version:** `overview.zh-CN.pptx`  
**Full edition:** `main.en.tex` (English), `main.zh-CN.tex` (Chinese)

## Terms used on the page

| Chinese on page | English term | Fixed meaning / source |
|---|---|---|
| 需求与适用域 | Requirement and domain | D07 problem statement; QC-06/P01; NAS mapping |
| 候选淘汰 | Candidates eliminated | D07; parent-edge candidate and per-site hand-written candidate |
| 保留构造 | Retained construction | `Count`, `FRAME`, `DERIVE`, parent suffix check |
| 验证边界 | Verification boundary | A0–A8, Lean Phase 1, #53 carrier decision, #10 B/#44 engineering freeze |
| 列表终点 | List endpoint | Exact end of the list's own region, not the parent container |
| 容器终点 | Container endpoint | End of the enclosing rule/filter region |
| 显式零 | Explicit zero | `Present(0)` / present payload, distinct from `Absent` |
| 语义专用条件 | Semantic-only condition | Retained protocol-applicability metadata, not Codec Context |
| 共享跨度 | Shared span | One advancing owner; read-only views may overlap |
| 工程冻结 | Engineering-design freeze | #10 B at `eb844ace`; #44 merged at `23363551`; implementation separately authorized under #59: 00/01a accepted, 01b in progress, A7/A8 deferred |
| 第一阶段义务 | Phase 1 obligations | Six A2/A3 obligations; 2/6 reviewed and 4/6 incomplete in the cited snapshot |

## Figure and claim correspondence

| Page element | Full-edition location | Label | Evidence status |
|---|---|---|---|
| Four-panel “requirement → candidate → retained → boundary” chain | Chapter 9, D07 | `fig:counterexample`, `fig:derivation` | Real #7/#39 finite NAS witness (QC-06/P01) plus frozen rules |
| “list endpoint ≠ container endpoint” | Chapter 9, D07 | same | Accepted restricted NAS audit; arithmetic/structural, not runtime |
| “Count / FRAME / DERIVE each have independent, timely premises” | Chapter 9; encoding rules; Semantic Contracts §4.4/§4.7.2 | D07 | Frozen Language V1 source text at `32435381` |
| “NAS #7/#39 structural acceptance; PFCP #8 four declarations; NGAP #46 architecture assessment” | Chapter 13 and Appendix B | D11 | Scoped acceptances, not full protocol conformance |
| “Lean #55/#56 Phase 1 is 2/6 reviewed and 4/6 incomplete” | Chapter 13, D11 | D11 | PR #56 Draft snapshot `00108462`; not a complete proof of the six |
| “#53 GO C for isolated example/preferred target; production migration on hold” | Chapter 13, D12 | D12 | #53 closed; finite carrier check; production migration not approved |
| “#44 merged and included in Engineering Design V1 freeze” | Chapter 13, D12 | D12 | Merge `23363551`; #10 B at `eb844ace`; implementation evidence still open |

## English one-slide substitution (if an English slide is needed later)

- Title: **Jiesheng Schema Language: Design and Derivation**
- Subtitle: **Why these constructs exist: a NAS list-endpoint counterexample**
- Panel 1: Requirement — QoS rule, nine octets; filter ends at octet 7; PQ suffix at `[7,9)`; where does the list stop, and who owns the following bytes?
- Panel 2: Candidates eliminated — A: per-site hand-written lengths/counts create competing sources; B: parent container as list end consumes PQ; failure is at list termination. Panel 3 is candidate C, the retained construction.
- Panel 3: Retained construction — Count selects physical items; FRAME fixes the filter boundary; DERIVE measures content; suffix stays with the parent; count 02 rejects before the next QRI.
- Panel 4: Verification boundary — NAS #7/#39 restricted structure; PFCP #8 four declarations; NGAP #46 architecture; Lean #55/#56 Phase 1 is 2/6 reviewed and 4/6 incomplete; #10 B frozen; no production authorization.
- Footer: **List endpoint ≠ container endpoint.** Count, FRAME and DERIVE each have independent, timely premises; the parent suffix is not consumed by the list; failure occurs before a dependent read. Evidence: QC-06/P01, D07, Language V1 `32435381`, #53 GO C for example/preferred target, #10 B freeze at `eb844ace`.

## Translation caution

Do not translate identifiers (`QC-06/P01`, `FRAME`, `DERIVE`, `Count`, `D07`, `A2/A3`, `A7/A8`, `#55/#56`) or change the status words `PARTIAL`, `PROPOSED`, `FROZEN`, `DRAFT`. “Accepted in scope” always retains the scope qualifier.
