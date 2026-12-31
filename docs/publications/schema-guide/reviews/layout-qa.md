# Layout, artifact and self-check record

Date: 2026-12-31

This is the primary author's own layout/QA record. It is not an external human proofreading or a print-shop proof.

## Clean build and automated checks

The formal artifacts come from GitHub Actions run `52986420577` (success, head `db002e8`), and the same source was rebuilt locally with Tectonic 0.15.0 for visual iteration.

| Check | Chinese | English |
|---|---|---|
| PDF pages | 49 | 49 |
| Searchable characters | 79,097 | 138,605 |
| PDF bookmarks | 16 | 16 |
| Embedded font families | 12 | 11 |
| Overfull boxes in final local LaTeX log | 0 | 0 |
| Missing characters in LaTeX log | 0 | 0 |
| Undefined references / duplicate labels | 0 | 0 |

The build script checks the LaTeX log for missing characters, undefined references and duplicate labels. `scripts/check_outputs.py` passed in CI and checked:

- searchable text for the Authentication Request case, 691/406, Registration Request and the chapter/edition title;
- embedded font families (`SourceHanSerifCN`, `SourceHanSansCN` for the Chinese edition; `SourceSerif4`, `SourceSans3`; Latin Modern Mono; STIX Two Math);
- PDF bookmarks and expected content;
- the one-slide editable PPTX: 13.333 × 7.5 inches, 51 native shapes, 3,316 characters of speaker notes, and the required text tokens;
- the overview PDF: exactly one 959.98 × 540 pt (16:9) page, 2,030 searchable characters, embedded fonts and 34 vector drawing objects.

The final PPTX was also rendered by LibreOffice at 144 DPI for visual review; the final CI overview PDF was rendered at 2× and inspected separately. Both show a white background, a four-layer grid, the right-hand presence/Python/boundary cards, the duration/field ownership strip, and the footer baseline. No clipped or overlapping text was visible in those renders.

## Visual and structural review performed

- Cover, front matter, contents and chapter openings; chapters 1–8 and appendices A–D rendered at representative pages.
- The six-line pass scheme uses only the v1.5 brand palette; fill, borders, labels, M/O text and header names all carry meaning, so distinctions do not depend on colour alone.
- The presence table was split into two same-row-number tables because the six-column version was too cramped. The final reproduced pages show unbroken code tokens and readable line spacing.
- Appendix A uses task-oriented and keyword-oriented tables with the presence decision path; Appendix B prints the source/evidence matrix and points to the full eight-column `sources.csv`; Appendix C documents commands, fonts and CI; Appendix D gives answers to three unseen fields.
- The 16:9 overview uses native editable PowerPoint shapes and text, not a raster image. Its speaker notes are embedded in the PPTX and also stored separately.
- Source snippets are extracted from the fixed files by `scripts/sync_code.py`; 36 snippets match the manifest source line ranges in the final run (source and generated snippets are committed).
- Example commands and expected transcripts were replayed in CI before the PDF build.

## Fixes made during layout review

- Replaced the cramped six-column presence longtable with two linked tables.
- Introduced a publication `guidecode` listing style to keep source lines readable without losing line wrapping.
- Removed overfull boxes from chapter code tokens, appendix keyword tables and the references.
- Split long field identifiers so tables and prose do not overflow.
- Corrected the presence counting table to separate fixed header/spare roles from caller-supplied header scalars.
- Corrected slide baseline text to include `Language V1`, `#54 d81f0d28` and the merged `7a735ab`.
- Regenerated the PPTX after every speaker-note text correction so embedded notes and the Markdown notes match.

## Remaining limits

- No physical print proof or external human native-language proofreading was done.
- Tectonic and XeLaTeX are different layout programs; the committed formal PDFs are the CI XeLaTeX artifacts. Pagination matched at 49/49 pages, but a future rebuild may still change line breaks.
- The independent technical and bilingual reviews were AI-assisted and based on a pre-final revision; the primary author applied their dispositions and re-ran the builds/search checks, but did not commission a second independent human review.
- The overview was visually checked at screen resolution, not tested in Microsoft PowerPoint on Windows. Its PPTX is editable native shapes; PDF conversion in CI used LibreOffice 24.2.7.2.
- `check_outputs.py` and the LaTeX log checks cannot prove protocol conformance, production runtime behavior or full formal proof obligations.
