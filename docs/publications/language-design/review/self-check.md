# Author self-check — Issue #41

**Nature:** This is the author's own mechanical and layout check. It is not independent review, not a human proofread, and not Owner acceptance.  
**Date:** 2026-12-31.  
**Baseline:** publication branch from `dev` `eb844ace93828a60fc0056adf5e7bd30dcb2baea`; frozen Language V1 `324353811ead75630206fa61f230cd9049f1f6ea`; frozen Engineering Design V1 `eb844ace93828a60fc0056adf5e7bd30dcb2baea`.

## Checks actually run

| Check | Command / method | Result |
|---|---|---|
| Clean rebuild | `TECTONIC=$HOME/.local/bin/tectonic bash build.sh all` | Exit 0; three PDFs produced |
| Searchable PDF text | `python3 tools/validate_edition.py` | passed; key terms in both editions and overview |
| Page counts | PyMuPDF / pypdf | Chinese 46 pages, English 51 pages, overview 1 page |
| Overview page box | PyMuPDF | 453.54 × 255.12 pt, ratio 1.7777 (16:9) |
| Outline/bookmarks | PyMuPDF `get_toc` | 20 entries in each book (cover, abstract, contents, 14 chapters, 3 appendices) |
| Embedded fonts | PyMuPDF font list | Chinese book 11 fonts, English book 10, overview 6; all subset/embedded |
| Figure structure | source review + PDF render | six vector figures in identical order: mapping, position candidates, Presence states, derivation, counterexample, A0–A8 dependencies |
| Decision structure | source grep | 12 decision cards per edition, each with all eight argument steps |
| Table structure | source review + PDF render | Chapter 14 summary, Appendix A decision index, Appendix C glossary; no unresolved `??` labels |
| Source links | script over all `\ghsrc` path/commit pairs | 25 unique pairs checked against Git objects; 0 invalid |
| PDF layout | PyMuPDF rendering and visual inspection | cover, TOC, all figure pages, representative decision cards, appendix tables, overview inspected; no page-box clipping observed after fixes |
| PPTX structure | `python-pptx` 1.0.2 via bundled runtime | one slide; 23 native shapes; no picture shapes; 719 characters of notes after the final regeneration check |
| Documentation links | `python3 tools/check_docs.py` at repository root | passed: 3,668 local destinations; 127 table blobs, 55 section blobs, 54 worksheet blobs; edition routes |
| Overview content | rendered page and extracted text | four panels, title/subtitle, conclusion band and evidence line present; no clipping |

## Issues found and corrected during self-check

- The initial build rejected unescaped `#` characters in macro arguments; all literal hashes were escaped.
- Chinese decision cards initially carried the English subtitle as a second title argument; it appeared as a stray first paragraph. The second argument was removed; each edition now has a single card title.
- Factcard `tabularx` tables were 18 pt wider than the text block; widths were reduced and visually rechecked.
- Figure 2 candidate B initially showed a parent-cap mechanism instead of D03's remove-all-layouts candidate; the figure and caption were corrected.
- Figure 5 and the overview initially used D07 labels A/B inconsistently; they now use B for the failed container-end candidate, C for the final construction, and A for per-site hand-written length/count in the overview.
- Chinese D06 had two mistranslations (`空格` for numeric; `Recv` for Decode); corrected.
- The overview's first draft clipped the right panel and footer at the page edge; panels were narrowed, moved left, and the footer repositioned; final render inspected.
- Overview metadata was empty; hyperref metadata was added.
- Required `pypdf`/`python-pptx` dependencies and the build/validation commands were documented.

## What remains outside this self-check

- No human proofread; no Owner review.
- No independent human technical review.
- No PowerPoint application rendering; the PPTX was checked structurally and again by source-to-PPTX content correspondence.
- No Lean kernel run in this session; Lean status is cited from the pinned #55/#56 snapshot.
- No production Load/Decode/Encode test, no protocol conformance validation, no implementation authorization.
