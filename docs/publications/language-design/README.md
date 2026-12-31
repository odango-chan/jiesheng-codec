# 《结绳 Schema 语言设计与推导》 / Jiesheng Schema Language: Design and Derivation

**Issue:** [#41](https://github.com/odango-chan/jiesheng-codec/issues/41)  
**Status:** Draft edition for independent technical and bilingual review. Owner acceptance, merge and release have not been requested or granted.  
**Working branch:** `publication/language-design-20261231`  
**Target branch:** `dev`

## 1. What this edition is

This is an engineering research paper, not a language tutorial. It reconstructs why the Jiesheng Schema language needs its constructs, how those constructs follow from real 5GS NAS structures, and why the final design is more reliable than the competing candidates. It is an independent bilingual LaTeX edition; it does not define or amend the semantic contract.

The edition is built from the following pinned baseline:

| Item | Revision / scope |
|---|---|
| Language V1 | [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10), commit `324353811ead75630206fa61f230cd9049f1f6ea` |
| Engineering Design V1 | [#10 B](https://github.com/odango-chan/jiesheng-codec/issues/10), [PR #58](https://github.com/odango-chan/jiesheng-codec/pull/58), commit `eb844ace93828a60fc0056adf5e7bd30dcb2baea` (31 Dec 2026) |
| Publication tree | `dev` at `eb844ace93828a60fc0056adf5e7bd30dcb2baea` (31 Dec 2026) |
| NAS / NEWNAS | [#7](https://github.com/odango-chan/jiesheng-codec/issues/7) / [#39](https://github.com/odango-chan/jiesheng-codec/issues/39), merge `a3561bf5e01bfa77fcb71779a4722d547c0aeb0c`; accepted restricted structure only |
| PFCP | [#8](https://github.com/odango-chan/jiesheng-codec/issues/8), merge `80f10a41e955a16e1d85321f3c848adb4c304bb1`; four restricted declarations only |
| NGAP | [#46](https://github.com/odango-chan/jiesheng-codec/issues/46), merge `1107c7156a2a2b02943c612337d67cb62aedc148`; architecture feasibility only |
| Carrier decision | [#53](https://github.com/odango-chan/jiesheng-codec/issues/53) closed: GO C (native Edition 2023) for the isolated NAS example and as preferred engineering target; production migration on hold. [PR #54](https://github.com/odango-chan/jiesheng-codec/pull/54) merged at `7a735ab` is the example evaluation. |
| Runtime design | [PR #44](https://github.com/odango-chan/jiesheng-codec/pull/44) merged at `23363551`; included in the Engineering Design V1 freeze, with A7/A8 and installed-artifact evidence still open |
| Implementation | [#59](https://github.com/odango-chan/jiesheng-codec/issues/59) at dev `2cc21151`: batches 00 and 01a accepted, 01b in progress, 01c–08 not started; A7/A8 deferred, no release |
| Lean Phase 1 | [#55](https://github.com/odango-chan/jiesheng-codec/issues/55) / [PR #56](https://github.com/odango-chan/jiesheng-codec/pull/56), Draft; last fully audited progress snapshot `00108462`; 178 modules, 1,486 named results; Phase 1 is 2/6 reviewed and 4/6 incomplete |

*The design/publication baseline is `eb844ace`; `dev` has since advanced to `2cc21151` with the reviewed Rust foundation and vector gate (#59/#62). Those implementation commits do not change the Language V1 or Engineering Design V1 freeze points. The edition reports the implementation status; its technical arguments and links remain pinned to `eb844ace` and earlier accepted commits.*

Do not merge these layers into a single “complete” claim. In particular:

- A frozen language contract or a frozen engineering design is not production implementation or product release. The in-tree engineering register may still retain pre-acceptance wording such as “Batch B open”; the Owner decision on #10 (A and B accepted) supersedes that wording. Implementation is separately tracked under #59: 00/01a accepted, 01b in progress, 01c–08 not started, A7/A8 deferred, nothing released.
- #54 changes the PB carrier representation in an isolated example; #53 makes C the GO for that example and a preferred engineering target, while production migration stays on hold. Neither changes Language V1 semantics.
- #44 is merged and included in the Engineering Design V1 freeze; its estimates are design commitments, not measurements of installed products.
- Lean results are local named theorems. Phase 1 is 2/6 reviewed (A3-COMMON-002 and A3-COMMON-003) and 4/6 incomplete; named results do not close the remaining parent obligations.
- Full PFCP is #47. Full NGAP/ASN.1/PER is #48.

## 2. Deliverables in this directory

| Path | Content |
|---|---|
| `main.zh-CN.tex` | Chinese edition main file (14 chapters + 3 appendices) |
| `main.en.tex` | English edition main file (independent translation, same technical structure) |
| `zh-CN/` | Chinese chapters, separate and complete in this language |
| `en/` | English chapters, separate and complete in this language |
| `shared/macros.tex` | Formatting-only editorial macros; no technical definition |
| `shared/figures/` | Six shared vector figure sources (TikZ) |
| `shared/glossary.tex` | Bilingual glossary table |
| `DECISIONS.md` | Key decision index D01–D12 with candidates, decisive observation, ruling and limits |
| `SOURCES.md` | Chapter-level source/evidence map and baseline links |
| `TERMINOLOGY.md` | Bilingual terms and fixed identifiers |
| `slides/overview.zh-CN.tex` | One-page 16:9 Chinese technical overview, vector PDF source |
| `slides/overview.zh-CN.pptx` | Editable one-slide PPTX (native shapes, not a bitmap) |
| `slides/build_overview.py` | Reproducible PPTX generator |
| `slides/overview-notes.zh-CN.md` | Speaker notes for the one-page overview |
| `slides/overview-terms.en.md` | English terms and figure/claim correspondence |
| `slides/presentation-plan.zh-CN.md` | Plan for a future full presentation (not expanded in this round) |
| `review/` | Independent review, bilingual consistency and layout review records |
| `evidence/build-record.md` | Local build record and current clean-CI status (tool versions, commands, limits) |
| `ci/language-design-edition.yml` | Prepared clean-environment workflow source; not yet installed under `.github/workflows/` |
| `build.sh` | Local/CI build helper; temporary output goes to ignored `build/` |
| `dist/` | Final PDFs/PPTX copied from a verified build for review convenience |

The common brand sources are vendored under `docs/templates/latex-brand/v1.5/` and `docs/templates/ppt-brand/v0.9/`, from commits `ca37b3e7852258c8ec4e16432fc5b0bbcca28a77` and `94f053d1a6b6909e30dd362fc9f92ac35fff4088`. The LaTeX template is not present on the original `dev` tree at this baseline; the publication branch adds only the shared brand assets, not a new design system.

## 3. Build

Requirements:

- Bash and Python 3 (font verification and optional PPTX generator);
- a TeX engine that supports the v1.5 XeLaTeX-based template: this branch has been checked with **Tectonic 0.15.0**; the template's own build uses XeLaTeX;
- network access on the first build: `prepare_fonts.py` downloads the four fixed Source Han subsets from pinned Adobe URLs and verifies all 17 font SHA-256 values;
- for validation: `pypdf` and `python-pptx` (the bundled runtime used for the recorded cases has both; `pip install pypdf python-pptx` otherwise);
- for PPTX: `python-pptx`, normally supplied by the bundled runtime; `slides/build_overview.py` is deterministic apart from PowerPoint metadata.

From this directory:

```sh
TECTONIC=/path/to/tectonic bash build.sh all
```

or, with `tectonic` on `PATH`:

```sh
bash build.sh all
```

`bash build.sh prepare` only prepares the ignored `build/` directory. The default `all` mode compiles:

- `build/main.zh-CN.pdf` — Chinese edition;
- `build/main.en.pdf` — English edition;
- `build/overview.zh-CN.pdf` — one-page 16:9 vector overview.

The build copies the pinned v1.5 style, fonts, brand assets and sources into `build/`; it does not rely on a floating template branch. After compilation it checks for unresolved references and undefined citations. Temporary `.aux`, `.log`, `.toc` and similar files remain in ignored `build/`.

To regenerate the editable presentation and validate the deliverables:

```sh
python3 slides/build_overview.py
python3 tools/validate_edition.py
```

`tools/validate_edition.py` checks page counts, PDF text search, the 16:9 page box, key claim strings, and PPTX editability/notes. Run it with the bundled runtime if system Python lacks `pypdf`/`python-pptx`; it does not replace technical review.

The intended clean-environment workflow is stored at [`ci/language-design-edition.yml`](ci/language-design-edition.yml). It downloads a pinned Tectonic binary, prepares fonts, builds both editions and the overview, runs validation, records tool versions and uploads the PDFs/PPTX as artifacts. At this snapshot it is **not** installed under `.github/workflows/`: the GitHub OAuth token available to the session lacks the `workflow` scope, so the push adding that file was rejected by GitHub. An Owner or a session with workflow scope must install the file and run it. The local build is recorded in [`evidence/build-record.md`](evidence/build-record.md); a GitHub Actions clean PDF build run is still pending. The repository's existing **Documentation integrity** workflow passed on Draft PR #63 in a clean GitHub Actions environment ([run 52992692463](https://github.com/odango-chan/jiesheng-codec/actions/runs/52992692463)), but it does not build the LaTeX PDFs.

## 4. Review and status

Review records distinguish:

1. author self-check (build, text search, layout inspection);
2. independent technical review by a separate reviewer;
3. bilingual consistency review;
4. layout/legibility review.

Independent review is not yet a human Owner review. The current records and limitations are in [`review/`](review/README.md). The edition remains a Draft.

## 5. Editorial rules used here

- The technical owner documents remain the normative source. This edition links to fixed commits and reproduces the reasoning needed to understand them; it does not create a parallel contract.
- Every material design choice follows the eight-step argument: problem/domain → candidates → same-instance trace → smallest counterexample → intermediate calculation/observation → ruling → boundary → open risks/reopening.
- Historical proposals, author-analysis teaching candidates, static estimates, finite checks, toolchain tests, human review, Lean theorems and open obligations are labelled separately.
- The main NAS evidence is the accepted restricted #7/#39 scope. PFCP uses only #8’s limited reuse; NGAP uses only #46’s architecture assessment. No protocol scope was expanded to supply cases.
- No change was made to the Language V1 or Engineering Design V1 frozen contracts, the NAS Schema, #38 or product code.

## 6. Known limitations

- No independent human Owner review has occurred; the work is a Draft.
- #44 is merged and its design is included in the B freeze; its estimates are design commitments, not installed-product measurements.
- #53’s GO C covers the isolated example and a preferred engineering target; production migration remains on hold.
- Lean Phase 1 is 2/6 reviewed and 4/6 incomplete; local named results do not prove the remaining parent obligations or the six as a complete set.
- The overview is one page by design. A full presentation is planned, not delivered in this round.
- Implementation under #59 has begun (00/01a accepted, 01b in progress) after separate Owner authorization; this edition reports implementation state but does not claim A7/A8 closure, a complete codec or release.
- The GitHub Actions clean-environment PDF build is pending: the workflow source is prepared, but the session token lacks `workflow` scope to install it. This is an unresolved delivery item, not a completed run.
- The LaTeX brand template does not exist on the original `dev` baseline; it is added from the pinned commits together with the publication edition. Any later integration review should check that this is the intended shared-template location.
