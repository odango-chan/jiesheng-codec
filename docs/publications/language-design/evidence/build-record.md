# Build record

## 1. Local build (author)

- **Date:** 2026-12-31 (Asia/Shanghai).
- **Tree:** publication branch `publication/language-design-20261231`, based on `dev` `eb844ace93828a60fc0056adf5e7bd30dcb2baea` (31 Dec 2026).
- **Command:** `TECTONIC=$HOME/.local/bin/tectonic bash build.sh all` from `docs/publications/language-design/`.
- **TeX engine:** Tectonic 0.15.0 (XeTeX; xdvipdfmx producer). The template’s own pinned build uses XeLaTeX; the publication branch uses Tectonic for reproducible clean-environment builds and records the substitution here.
- **Font preparation:** `prepare_fonts.py` verified all 17 font files against `fonts/MANIFEST.md` after downloading the four pinned Source Han subsets (SHA-256 checked).
- **Python:** font verification with CPython 3.9.6; PPTX built with the bundled CPython 3.12 runtime, `python-pptx` 1.0.2.
- **Brand sources:** `docs/templates/latex-brand/v1.5` from commit `ca37b3e7852258c8ec4e16432fc5b0bbcca28a77`; `docs/templates/ppt-brand/v0.9` from commit `94f053d1a6b6909e30dd362fc9f92ac35fff4088`.
- **Outputs:**
  - `build/main.zh-CN.pdf` — 46 pages; 20 outline entries; embedded subset fonts; searchable key terms.
  - `build/main.en.pdf` — 51 pages; 20 outline entries; embedded subset fonts; searchable key terms.
  - `build/overview.zh-CN.pdf` — 1 page; 453.54 × 255.12 pt (16:9); vector; embedded subset fonts.
  - `slides/overview.zh-CN.pptx` — 1 slide; 23 native shapes; 719 characters of speaker notes; no bitmap pictures.
- **Validation:** `python3 tools/validate_edition.py` passed all four artifact checks. `python3 tools/check_docs.py` at repository root passed on the updated tree (3,668 local destinations; edition routes and Git object checks). All `ghsrc` paths were checked against the pinned commits (25 unique pairs, 0 invalid).
- **Layout check:** rendered pages with PyMuPDF 1.26.5 (system Python) and visually inspected cover, TOC, representative decision cards, all six figure pages, appendix tables and the one-page overview. The overview was iterated until all four panels and footer fit inside the 160×90 mm page. The current status-aware build was re-rendered after the dev `eb844ace` refresh.

### Local warnings and dispositions

- LaTeX overfull/underfull boxes were treated as layout review items, not proof of correctness. The table widths were narrowed by 20 pt (factcards) and the glossary columns rebalanced; the remaining warnings are minor and were visually inspected.
- A first overview draft had clipped panels and an over-height footer. It was rebuilt with smaller fonts, panel heights and footer positioning; the final rendered page was inspected and all content is inside the page box.
- Initial builds exposed authoring mistakes (unescaped `#` labels, a bilingual subtitle accidentally passed to single-language decision cards, undefined brand colour names, slide nodes not anchored to the page). All were corrected in committed sources and rebuilt; they are not part of the delivered claims.

## 2. Clean-environment GitHub Actions build — pending

The prepared workflow source is [`ci/language-design-edition.yml`](../ci/language-design-edition.yml). It downloads Tectonic 0.15.0 for Linux, prepares the pinned fonts, builds both PDFs and the overview, generates the PPTX, validates and uploads artifacts.

**Current status: not run.** A push adding `.github/workflows/language-design-edition.yml` was rejected by GitHub with “refusing to allow an OAuth App to create or update workflow ... without `workflow` scope”. The available GitHub token has scopes `admin:public_key`, `gist`, `read:org`, `repo` only. An Owner action (install the prepared workflow file or grant `workflow` scope and run it) is required. This record does not claim a clean-CI publication build.

- **Workflow run:** none for the language-design build.
- **Prepared artifact name:** `language-design-edition`.
- **Final local artifact SHA-256:** `main.zh-CN.pdf` 6b1f0b6ca05112ab51762cc9f646aad393f98c243270ec188046885cee471c92; `main.en.pdf` 36333936872e787916b4bab83a96c1150c247e05a09e2011e4f2abfa1d567d69; `overview.zh-CN.pdf` 5a80a81830fc2edb00a099b611c87ec5499510a8c83d8771f7aba28909abbba3; `overview.zh-CN.pptx` dfb017f7c94e1096eb9d886895e48812b779846090ed39233c877399ade324ae (matches `dist/`).
- **What was verified instead:** the local build above and `python3 tools/check_docs.py` at repository root. The repository’s existing **Documentation integrity** workflow passed in a clean GitHub Actions environment for Draft PR #63 at head `12b1a1d`: [run 52992692463](https://github.com/odango-chan/jiesheng-codec/actions/runs/52992692463). It verified 3,758 local destinations and the edition/Git-object checks; it did **not** build the LaTeX PDFs.

## 3. Reproduce

```sh
cd docs/publications/language-design
TECTONIC=/path/to/tectonic bash build.sh all
python3 slides/build_overview.py
python3 tools/validate_edition.py
```

The ignored `build/` directory is recreated by `build.sh`. Final review copies are placed in `dist/` only after validation. `dist/` artifacts are not evidence of acceptance.

## 4. What this record does not establish

- It does not establish protocol conformance, full PFCP/NGAP support, production implementation, Rust refinement or Python delivery.
- It does not close the remaining Lean obligations; at the cited last fully audited snapshot Phase 1 is 2/6 reviewed and 4/6 incomplete.
- It does not replace independent technical review, human Owner review, publication approval or merge.
- It does not claim a GitHub Actions clean PDF build; that remains pending until the prepared workflow is installed and run.
