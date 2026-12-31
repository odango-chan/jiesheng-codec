# Formal Verification Report: From Messages to Proofs

[中文说明](README.zh-CN.md) · [中文 PDF](out/jiesheng-codec-formal-verification.zh-CN.pdf) · [English PDF](out/jiesheng-codec-formal-verification.en.pdf) · [Fifth-round QA record](QA-2026-12-31-round5.md) · [Fourth-round QA record](QA-2026-12-31-round4.md) · [One-page overview](overview/README.md)

**Status:** Version 1.0, technical report for review. The report explains the accepted A0–A8 proof method and its boundaries. It does not add proofs or change proof status.

## What is in this directory

This directory is the editable source of the Chinese and English editions of *From Messages to Proofs: Formal Verification of Jiesheng Codec*. Both editions use one LaTeX template, one set of 30 shared TikZ figures, and one build script. The English and Chinese editions are separate manuscripts with equivalent technical content, not generated translations.

| Path | Purpose |
|---|---|
| `zh-CN/main.tex`, `zh-CN/sections/` | Chinese manuscript |
| `en/main.tex`, `en/sections/` | English manuscript |
| `shared/styles/sample.tex` | Report-local macros, table columns, and figure styles |
| `shared/figures/formal-figures.tex` | All 30 TikZ figures, with labels selected by `\JSL` |
| `build.py` | Copies the pinned template and sources into `build/`, verifies fonts, compiles three times with XeLaTeX, checks the log, and writes `out/` |
| `out/` | Built PDFs; intermediate LaTeX files are ignored by Git |
| `overview/` | TikZ source, vector PDF, PPTX, ten-minute notes, English image/text mapping and future full-deck plan for the 16:9 one-page overview |
| `QA-2026-12-31.md`, `QA-2026-12-31.zh-CN.md` | Build, PDF, page-review, consistency, and review-disposition record |
| `QA-2026-12-31-round4.md`, `QA-2026-12-31-round4.zh-CN.md` | Fourth-round final verification, page review, independent reviews and CI record |
| `QA-2026-12-31-round5.md`, `QA-2026-12-31-round5.zh-CN.md` | Fifth round: QC-04 mathematics correction, slide redesign, three-version comparison, independent reviews and final CI |
| `reviews/` | Independent review reports and the final disposition summary |

## Provenance and authority

The technical baseline is `dev` commit
`9b60882eb8e0475085da7514f666e724c1bd5b1a` (30 December 2026), the merge of #33. The explanatory structure follows the accepted proof outline and does not redefine it. The normative owners remain:

- [Formal model and proof obligations](../formal-verification.md) and [Chinese edition](../formal-verification.zh-CN.md);
- [Semantic contracts](../../../design/schema/semantic-contracts.md) and [Chinese edition](../../../design/schema/semantic-contracts.zh-CN.md);
- [Traceability ledger](../traceability/TRACEABILITY.md);
- [Accepted proof outline](../reviews/PROOF-OUTLINE-2026-12-30.md) and [Chinese edition](../reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md).

The visual system is copied unchanged from `docs/templates/latex-brand/v1.5/`, taken from the `docs/latex-theme-20261230` branch at commit `94f053d1a6b6909e30dd362fc9f92ac35fff4088`. Its [template notes](../../../templates/latex-brand/README.md) describe the A4 40-character measure, 17 bundled fonts, heading and folio treatment, and figure and table conventions. The report-specific `build.py` copies only the template files it needs; it does not modify the template directory.

## Build requirements

The build was verified locally with:

- Python 3.14.4 (the report build uses only the standard library; overview PPTX generation uses `python-pptx 1.0.2`);
- XeTeX 3.141592653-2.6-0.999997 from TeX Live 2025/Debian in WSL Ubuntu 26.04, producing PDF through `xdvipdfmx`;
- the TeX Live packages required by the template and this report: `ctex`, `xeCJK`, `fontspec`, `unicode-math`, `geometry`, `fancyhdr`, `xcolor`, `amsmath`, `amsthm`, `array`, `tabularx`, `xltabular`, `longtable`, `multicol`, `enumitem`, `needspace`, `tikz`, `tcolorbox`, `caption`, and `hyperref`; the overview additionally needs `ppt-slides` (from `texlive-latex-extra`);
- Poppler 26.01.0 (`pdftoppm`, `pdfinfo`, `pdffonts`, `pdftotext`) for visual and text checks;
- LibreOffice Impress 26.2.7.3 to render the generated PPTX temporarily to PDF/PNG for visual verification; the deliverable remains native editable PPTX.

The verified local environment is WSL TeX Live 2025. The Windows TeX Live 2026 installation in this workspace triggers an internal `xeCJK` boundary error at the first figure caption, so it was not used to produce the delivered PDFs.

The 17 template fonts are vendored under `docs/templates/latex-brand/v1.5/fonts/`. The build verifies their SHA-256 checksums against the bundled manifest. It does not need a system CJK font, a shell-escape feature, or a network connection.

## Build locally

Run from the repository root (verified WSL environment):

```sh
python docs/verification/formal/report/build.py --lang zh-CN
python docs/verification/formal/report/build.py --lang en
python docs/verification/formal/report/build.py --lang all
```

Add `--keep-build` to keep `build/<lang>/`, including the intermediate `.aux`, `.toc`, and log files. Without it, the per-edition build directory is removed after the PDF is copied.

The script copies the template, the shared style and figure source, and the selected language directory into `build/<lang>/`, checks the 17 fonts, runs XeLaTeX three times with `-no-shell-escape`, and rejects the build if the final log contains an overfull box, a missing character, an unresolved reference, a multiply defined label, or a rerun request. It then reports the page count and writes:

- `out/jiesheng-codec-formal-verification.zh-CN.pdf`
- `out/jiesheng-codec-formal-verification.en.pdf`

Log checks and PDF rendering are not a proof check. They verify the publication build only.

## Continuous integration

[`.github/workflows/formal-report-pdf.yml`](../../../../.github/workflows/formal-report-pdf.yml) builds both editions and the one-page overview on a clean Ubuntu runner for pull requests and pushes that touch the report, the v1.5 template, or the workflow. It installs XeLaTeX with the Chinese and extra LaTeX packages and `python-pptx`, runs `build.py --lang all` and `overview/build.py`, checks that both PDFs plus the overview PDF/PPTX exist, and uploads them as the `formal-report-pdfs` and `formal-proof-overview` workflow artifacts. The workflow can also be started manually.

## Maintaining both editions

1. Change the shared figure source in `shared/figures/formal-figures.tex` when a diagram changes. Both editions read the same 30 figures, so a label change is made once; the overview is generated from the single content definition in `overview/build.py`, so its PDF and PPTX should be rebuilt together.
2. Edit `zh-CN/sections/` and `en/sections/` together. Definitions, quantifiers, examples, obligation identifiers, evidence status, and limitations must agree. Natural sentence order may differ.
3. Do not redefine a technical term owned by the semantic contracts or the formal plan. Link to the authoritative document and, when its text changes, update both editions and the affected traceability references.
4. Rebuild, inspect the affected pages, and refresh the QA record. Report only the checks that were actually run.
5. Keep proof status unchanged unless the authoritative ledger changes. The report currently records A0 as human evidence, A1–A6 as open, and A7–A8 as deferred.

The report deliberately contains no parallel technical specification. If prose and a normative document disagree, resolve the disagreement in the normative owner first, then synchronize this publication.
