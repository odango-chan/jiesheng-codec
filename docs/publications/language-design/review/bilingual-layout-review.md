# Bilingual consistency and layout review — Issue #41

**Review type:** AI-assisted independent review. This is **not** a human Owner review, approval, or acceptance. It does not replace the separate technical review required for the Draft edition.

**Artifacts reviewed (built 2026-12-31):**

| Artifact | SHA-256 (prefix) |
|---|---|
| `build/main.zh-CN.pdf` | `7e9e7de80781` |
| `build/main.en.pdf` | `7c2102d066c9` |
| `build/overview.zh-CN.pdf` | `2f76f7a4b335` |
| `slides/overview.zh-CN.pptx` | `76c1e1e16c5e` |

I read all fourteen chapters and three appendices in both languages, the shared figures and glossary, the overview source, notes and term map, README, build script, build record and CI workflow. PDFs were checked with PyMuPDF (text, page boxes, fonts, outlines, links and bounds) and the provided validator using the bundled Python. The PPTX was checked structurally with `python-pptx` 1.0.2. I changed no manuscript, LaTeX, PDF, PPTX, build or code file; this record is the only file added.

**Verdict:** **no P0 finding.** The chapter set is complete, the PDFs are searchable and use embedded fonts, and the overview is a valid one-page 16:9 artifact. The Draft should not be released until the three P1 findings are corrected and rebuilt.

## P0 — blocking findings

None. No missing chapter, unreadable page, unembedded font, missing overview, or failed PPTX structure was found.

## P1 — substantive consistency findings

### P1-1. Figure 2 presents a different candidate B from D03

The body defines D03 candidate B as “Remove every authored layout and derive it all from PB field order and structure” ([`en/ch05.tex:10`](../en/ch05.tex#L10); the Chinese at [`zh-CN/ch05.tex:10`](../zh-CN/ch05.tex#L10) says the same). However, panel B of Figure 2 is labelled “Parent cap only” ([`shared/figures/candidates.tex:15`](../shared/figures/candidates.tex#L15), with the caption at [`en/ch05.tex:36`](../en/ch05.tex#L36)) and shows a parent cap as B. The caption explicitly says “B’s parent cap consumes the suffix.” Appendix A correctly restores B as the derive-from-PB-order candidate ([`en/app-a-decisions.tex:17`](../en/app-a-decisions.tex#L17)).

**Effect:** the figure and caption misstate the candidate set they compare. **Fix:** redraw panel B as the PB-order derivation candidate (for example, its failure to cover an unowned bit), or remove that panel from D03, and rewrite the caption in both editions. Rebuild both PDFs.

### P1-2. Figure 5 and the overview mislabel D07 candidates

D07 defines **A** as per-site hand-written length/count, **B** as omitting declarations and deriving from the parent/default, and **C** as the final typed-parameter construction ([`en/ch09.tex:10`](../en/ch09.tex#L10), [`zh-CN/ch09.tex:10`](../zh-CN/ch09.tex#L10)). The body consistently identifies the container-end failure as candidate B and the final construction as C. Figure 5 instead labels the wrong candidate **A** and the final construction **B** ([`shared/figures/counterexample.tex:8`](../shared/figures/counterexample.tex#L8), [`:18`](../shared/figures/counterexample.tex#L18)).

The one-page overview repeats the problem: panel 2 calls A the parent-container candidate and B the per-site hand-written candidate, and never uses C ([`slides/overview.zh-CN.tex:32`](../slides/overview.zh-CN.tex#L32)–[`:33`](../slides/overview.zh-CN.tex#L33)). The speaker notes, generator and PPTX carry the same labels ([`slides/overview-notes.zh-CN.md:13`](../slides/overview-notes.zh-CN.md#L13)–[`:15`](../slides/overview-notes.zh-CN.md#L15); [`slides/build_overview.py:140`](../slides/build_overview.py#L140)–[`:142`](../slides/build_overview.py#L142), [`:185`](../slides/build_overview.py#L185)–[`:186`](../slides/build_overview.py#L186)).

**Effect:** the D07 visual and standalone summary attach wrong mechanism names to A/B/C and omit the actual B. **Fix:** label Figure 5 as B (failed container-end candidate) and C (final construction), or otherwise make its labels agree with D07. In the overview, use A/B/C with the same referents as Chapter 9, or state that the displayed mechanisms are illustrative. Update the `.tex`, notes and generator, then regenerate both PDF and PPTX.

### P1-3. The Chinese D06 decision contains technical mistranslations

At [`zh-CN/ch08.tex:13`](../zh-CN/ch08.tex#L13), the English “The format, namespace and numeric components enter one key” becomes “空格、格式和命名空间进入同一个键” (“spaces, format and namespace”). “Spaces” is not a key component, and “numeric” is lost. The D06 key composition is therefore misstated in Chinese only. Correct it after checking the frozen wording, most plausibly “数值、格式和命名空间进入同一个键.”

At [`zh-CN/ch08.tex:26`](../zh-CN/ch08.tex#L26), “Decode and Encode are not directions” becomes “Recv 和 Encode 都不是‘方向’.” The public operation is `Decode`, not `Recv`; this conflicts with the stated lifecycle and the surrounding chapters. Replace `Recv` with `Decode`.

## P2 — copyediting, layout, and packaging findings

### P2-1. Localized Chinese copy errors and an unsupported count

- [`zh-CN/ch03.tex:32`](../zh-CN/ch03.tex#L32) says “现有七条允许组合” (“seven existing permitted combinations”) where the English at [`en/ch03.tex:32`](../en/ch03.tex#L32) simply says “permitted combinations.” No “seven” belongs in this reopening condition; remove it or give its source.
- [`zh-CN/ch07.tex:12`](../zh-CN/ch07.tex#L12) prints “P/B 值” for “PB values.” Use “PB 值.”
- [`zh-CN/app-a-decisions.tex:21`](../zh-CN/app-a-decisions.tex#L21) and [`zh-CN/app-b-sources.tex:87`](../zh-CN/app-b-sources.tex#L87) use the ungrammatical “从父容器/默认正文全省” for “omit all … derive from defaults.” Use “全省略” or “全删.”
- [`zh-CN/ch02.tex:37`](../zh-CN/ch02.tex#L37) has “54 个数源表” for “54 numbered worksheets”; “数源表” should be corrected (for example, “数据表/工作表”).
- [`slides/overview-notes.zh-CN.md:15`](../slides/overview-notes.zh-CN.md#L15) has “手写信长度/计数” where it should be “手写长度/计数.”

These do not change the decisions, but they should be corrected in the same translation pass.

### P2-2. Vector-figure labels are very small

The body uses 10.5 pt text, but the vector figures contain 5.5 pt labels. PyMuPDF found 108 such spans in the Chinese PDF (pages 14, 16, 23, 31) and 62 in the English PDF (pages 16, 19, 26, 27, 36); 163/112 spans respectively are below 6.5 pt. The overview additionally uses 5.6–6.4 pt for 38 spans, including its evidence line. None is clipped, and the full-page renders are readable with zoom, but Figures 2, 3, 4, 5 and 6 are too small for comfortable print reading. Increase the label floor toward 6.5–7 pt, reduce label text, or enlarge/reflow the figures; do not fix this by shrinking the page.

### P2-3. Table and margin overfulls

In Table 1, the D07 question cell runs into the next column: both the English PDF page 41 and Chinese PDF page 35 read “Length/Count/BoundaryThe QoS…” (9.88478 pt overfull). The table is otherwise complete, but this is a visible column collision. Use breakable slashes (`\slash`) or widen/rebalance that column. The log and extraction also show the Chinese `zh-CN/ch02.tex:9–10` line extending 19.68 pt into the right margin (PDF page 6) and smaller 2.96–3.11 pt overfulls in Appendix A and the English introduction. Reflow those lines; they are not clipped by the page box, but they break the text grid.

### P2-4. One caption is not exact-phrase searchable

The visual caption reads “Figure 3,” but PDF extraction returns `Figure3` for English Figure 3; searching `Figure 3` therefore fails (Figures 1, 2 and 4–6 extract with a space). The Chinese captions extract as `图1`–`图6` throughout. This is minor, but adjust the caption label spacing if exact-phrase search is part of the artifact requirement. The overview PDF also has empty title/author metadata; set it for accessibility and file indexing.

### P2-5. Build/release documentation is not yet aligned with the tree

The three `build.sh` targets, output names, and the three compiled artifacts agree, and the build record's 44/50/1 page counts, 20 outline entries, 23 PPTX shapes and 638-character notes are correct. The remaining mismatches are:

- The README's requirements list omits `pypdf`. At review time, the documented `python3 tools/validate_edition.py` failed on this machine because system Python lacks `pypdf` and `python-pptx`; the bundled runtime passed all checks. Add the validator dependencies or document the exact bundled-runtime command.
- The README lists `dist/` as final review copies and `review/README.md` as the review index; neither exists in the reviewed snapshot. The clean-environment workflow now exists, but [`evidence/build-record.md:30`](../evidence/build-record.md#L30) still leaves the CI run “to be filled.” Populate those records before calling the package release-ready; this review only recommends, and does not perform, those actions.

## What I verified

- **Structure:** 14 chapters and 3 appendices in each edition; 17 numbered sections, 19 subsection headings, 12 decision cards, and all eight argument steps present in every card. No chapter or decision is missing.
- **Decisions and examples:** D01–D12 appear in both editions with the same core witnesses: `12 01` versus `02 01 01`; `A3`; `3+4`/`3+5`; 380/122/258 and 64; `eea7`, 691 pairs and 406 overrides; `0x7B`, H/I/J and the 12-of-38 conflict; QC-06/P01, 94 list rows and 28 endpoints; P07/RX-05/R3; the PFCP empty-item/zero pair; 833/757/653 and 135/8; 232/851 and 0/6; 0/691 versus 691/691. The Appendix B `QC-05` reference was checked and is a genuine second count-02 witness, not a broken identifier.
- **Figures and tables:** six vector figures in identical order in both editions: mapping, position candidates, Presence states, derivation, list-endpoint counterexample, and A0–A8 dependencies. Three tables appear in the same order: Chapter 14 summary, Appendix A decision index, Appendix C glossary. Labels resolve automatically; no unresolved reference or duplicate label was found. Decision cards show one title per edition, with no bilingual subtitle duplicated.
- **PDF:** 44 Chinese pages, 50 English pages, 1 overview page; US Letter except the 453.54 × 255.12 pt overview (16:9). 20 outline entries per book; 114/115 links; no replacement characters; no raster images; all listed fonts embedded (11/10/6); no text or drawing outside the page; no text within 3 pt of an edge. Covers, contents, representative cards, all Chinese figure pages and appendix tables were rendered and inspected; the theme is white.
- **PPTX:** one slide; 23 native editable shapes (16 text boxes, 4 rounded rectangles, 3 arrows); 0 picture shapes; no `ppt/media` parts; 638-character notes containing the QC-06 and 0/6 claims. A package-level `docProps/thumbnail.jpeg` preview exists but is not slide content. Dimensions are 13.333 × 7.5 in (1.77773 ratio); all shapes are within the slide.
- **Overview:** exactly one page, four panels, title, subtitle, date/Issue/Language header, conclusion block and evidence footer present; no clipping. Its substantive candidate-label defect is P1-2.

## Limitations

This is an AI-assisted independent review based on the listed hashes and sources. I did not perform a clean rebuild, re-enact Tectonic, or run a full engineering-acceptance audit. Validation used the bundled runtime because system Python lacked its dependencies. I did not open PowerPoint or another Office renderer, so PPTX fit was checked structurally but not visually in the authoring app. No human proofreading or Owner acceptance occurred. The publication tree was untracked in the shared checkout (HEAD `57012b1`, branch `publication/schema-guide-20261231`), so the artifact hashes, not the branch label, anchor the findings. Any rebuild requires rechecking affected files and pages.

## Status-refresh re-review (31 December 2026)

**AI-assisted re-review; not human review or Owner acceptance.** I checked the isolated `publication/language-design-20261231` worktree at `dev` `eb844ace` using rebuilt artifacts: Chinese PDF `73252d2111bc`, English PDF `e55ac060f71d`, overview PDF `8f0d2e95b811`, PPTX `d33aae00312b` (SHA-256 prefixes). No manuscript or artifact was edited.

**Status parity verified.** Both editions now state that #10 A and B were accepted, Engineering Design V1 is frozen at `eb844ace`, #44 merged at `23363551` and is included in that freeze, and #53 is closed with GO C for the isolated example and preferred engineering target while production migration remains on hold. Both also state the #55/#56 snapshot `00108462`/`d808b9ef` with 178 modules, 1,486 named results, 7,441 environment theorem names, and Phase 1 at 2/6 reviewed and 4/6 incomplete. The same statuses appear in the front matter, Chapters 1, 13 and 14, Appendices A and B, README, overview notes, generator and PPTX. In the current book PDFs there is no current “Batch B open,” “#44 unmerged,” “#53 open,” or standalone Lean 0/6 claim. Remaining `unmerged`/`PROPOSED` wording belongs to Draft #56 or Draft #38; `0/691` is the carrier count, not Lean closure.

The earlier P1-1, P1-2 and P1-3 findings remain resolved. The rebuilt books retain 45/50/1 pages, 20 outline entries each, embedded fonts, searchable text, no raster images and no out-of-page text or drawing; the structure remains 14 chapters, 3 appendices, 12 decision cards and 6 figures. The PPTX remains one slide with 23 native shapes, 683 characters of notes and no picture shapes. The four-panel overview is one 16:9 page with no clipping.

**Residual P2 findings:**

- **The claimed Figure 5 label reposition is not present.** `shared/figures/counterexample.tex:27` still places the filter-end label at `y=-17` and line 28 draws the arrow at the same `y=-17`; the label still crosses the arrow and octet strip (Chinese page 23; English page 27). Apply the fix and re-render both books.
- **Supporting records are stale.** `evidence/build-record.md:48` still says the six Phase 1 rows remain PARTIAL, contradicting 2/6 reviewed; `review/self-check.md:5` still names the old `7a735ab` baseline and only the Language V1 freeze. Update these records, not the manuscript.
- **Minor Chinese label inconsistency:** `main.zh-CN.tex:27`, `zh-CN/app-a-decisions.tex:26` and `zh-CN/app-b-sources.tex:127` use raw English `#53 closed` while the Chinese prose elsewhere uses “已关闭.”

These are P2 items; **no new P0 or P1 finding was introduced**. Historical review text above retains its original snapshot claims and was not rewritten. The edition remains a Draft pending independent human and Owner review.
