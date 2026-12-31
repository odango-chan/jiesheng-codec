# Jiesheng document typography

[中文版](README.md)

## Current edition · 1.5

[Template and build notes](v1.5/README.md) · [Illustrated guide](v1.5/pdf/guide.pdf) · [Chinese report](v1.5/pdf/report.pdf) · [English report](v1.5/pdf/report.en.pdf) · [Side by side](v1.5/pdf/compare.pdf)

Section numbers and subsection headings align with the left text margin. The guide contains 43 figures. Both reports run to 28 pages. All 16 sections, two appendices and 28 figures appear on matching pages. See the [edition notes](v1.5/README.md#english) for the four reconciled decisions.

Start with `v1.5/report.en.tex` or `v1.5/report.tex`. Run `bash build.sh v1.5` in this directory to build and check the full set. The following sections document earlier releases.

[Illustration components](v1.5/ILLUSTRATIONS.md) · [English plates](v1.5/pdf/atlas.en.pdf) · [Chinese plates](v1.5/pdf/atlas.pdf) · [Grayscale](v1.5/pdf/atlas.gray.pdf)

## Archive · 1.4

[v1.4 files and build notes](v1.4/README.md)

## Archive · Bilingual technical reports 1.0

Use `\usepackage[en]{jiesheng-spec}` or `[zh]`. Start the body with `\JSmainmatter`. A4 pages use a centered 440 TeX pt measure (154.64 mm), 27.68 mm side margins, 23 mm above and 19 mm below. The header rule and footer share the text edges.

| Setting | Chinese | English |
|---|---|---|
| Body | Noto Sans CJK SC, 11/17 pt | Inter, 10.5/14.5 pt |
| Paragraphs | Two-character indent, 2 pt gap | Flush left, 3 pt gap, slight variation at the right edge |
| Lists | 10.5/14.5 pt | 10/14 pt |
| Obligation matrix | 9.25/12 pt | 9/11.8 pt |

- Heading sizes are 15/19, 12.5/16.5 and 11.5/15 pt. The Chinese measure fits 40 full-width characters, or 38 on an indented first line. Mixed scripts and punctuation change the actual count.
- Use `\JSinlinecontents` for a short index below the abstract or `\JScontents` for a separate multilevel index. Sections flow continuously. `\JSspecsection{id}{title}` reserves room for a heading and the first lines. Leave a blank line after lists and tables before starting a new paragraph.
- A top-level `JSwide` environment extends an illustration, table or listing by 7.68 mm on each side. Size graphics to the local `\linewidth`. Use `JSCode` inside it for breakable listings. For a multipage longtable instead call `\JSwideLT` inside a group, sizing columns and padding to total `\JSwidewidth`. See the [bilingual bit diagram, listings and test vectors](wide-body.tex).
- The `regular` control retains the 170 mm measure and 10.5/15.5 pt body. Earlier profiles below keep their own settings.

The worked proof plan renders the two [pinned source editions](https://github.com/odango-chan/jiesheng-codec/tree/9b825fa3c61c2a7cc7b39a11663bb8852c2178a5/docs/verification/formal) separately. The abstract and navigation are editorial additions. Reconcile differences in sections 2, 3, 12 and 16 against the semantic contract before release. The specimen preserves the historical proof and engineering status.

Run `PATH=/usr/bin:$PATH bash build.sh spec source` here. The download includes the Markdown pair in `source`. In a repository checkout, replace `source` with the absolute path of the pinned revision’s `docs/verification/formal` folder. Only the adapter and front matter are maintained on the template branch. The adapter checks the input revisions and writes `build/specimen/formal.zh-CN.pdf`, `formal.en.pdf`, `wide.pdf` and corresponding `regular.*.pdf` control editions. It handles these two sources offline. For another revision, review source identity, abstract, headings and table structure first.

Checks cover 16 sections, nine obligations, folios, running rules and footer edges. Review identifiers, formulae, citations, dates and status by eye before publication. Font versions can change the layout.

## Reports and articles 0.8

The [report](report.en.tex) and [short article](article.en.tex) share one package. The report reuses the 0.7 body. The article studies decoder termination. Both have separate Chinese source files.

Install the dependencies below and run `PATH=/usr/bin:$PATH bash build.sh report`. Outputs appear under `build/specimen/`. Choose the prefix `report` or `article` and the locale `zh-CN` or `en`. The command also tests a multi-page table of contents and the transition to body numbering. Run XeLaTeX three times on your own documents to resolve contents, citations and references.

- Load `\usepackage[en]{jiesheng-report}` or `[zh]`. Set `\JSsetup{short title}{edition}` followed by `\JSmetadata{title}{subtitle}{author}{date}{keywords}`. The example credits the project. Set authorship to reflect actual contributions before release.
- For a report, use `\JSreportcover`, the `JSabstract` environment, optional `\JSfrontblock{Notation}`, `\JScontents` and `\JSmainmatter` in order. The cover has no printed number. Roman front matter precedes body page 1. Disable the vector artwork with `\renewcommand{\JScoverart}{}`.
- For an article, use `\JSarticle`, then `JScompactabstract`, then the body. Keywords come from metadata. Keep continuous numbering.
- Contents list two levels automatically. Use `\appendix`, add `\bibitem` entries in `JSreferences` and cite with `\cite`. The sample references the earlier guide and model code. Include the sources for readers without repository access.
- Edit `chapters.en.tex` and `chapters.zh-CN.tex` together for shared guide changes. For new work, copy a specimen and replace the body. Keep master sources outside the generated directory. Check target journal requirements separately.

## Publication profile 0.7

The [Chinese](publication.zh-CN.tex) and [English](publication.en.tex) editions start with three sections of typography rules. Sections 4–6 give a small TLV model and flowchart, a manual proof, counterexamples and finite checks. The example makes no claims of machine verification or NAS conformance.

Install the dependencies below and run `PATH=/usr/bin:$PATH bash build.sh paper`. Read `build/specimen/publication.en.pdf` or `publication.zh-CN.pdf`. Copy [paper-starter.tex](paper-starter.tex) into `build/specimen/` and compile twice with XeLaTeX there. Keep your own master sources outside the build directory. Use system fonts, including Latin Modern Math.

- Load `\usepackage[en]{jiesheng-paper}` or use `[zh]`. This selects single-column A4, 10.5/15.5 pt body text and 4 pt paragraph spacing. Sections flow by default. Keep running titles and edition strings short. Use `\tableofcontents` after the opening title for long works.
- Choose `JSdefinition`, `JSlemma`, `JSinvariant`, `JStheorem`, `JSproof`, `JScorollary`, `JSobligation` or `JScounterexample`. Claims share a sequence within each section. Proofs can span pages. Put `\qedhere` on the last line of a proof ending in a display.
- Use `equation`, `aligned` and `cases`. Link with `\eqref`, `\JSfig`, `\JStab` and `\JSref{Theorem}{label}`. See [paper-figures.tex](paper-figures.tex) for TikZ diagrams. Use `\Needspace{6\baselineskip}` before a short claim if needed. Group a diagram and caption in a minipage only if both fit on one page.
- `check_model.py` exercises 3,280 inputs in two layouts. `verify_paper.py` checks equations, code, folios, fonts and a multi-page proof. `measure.py` compares identical Chinese prose in the two profiles, repeating five paragraphs 40 times. Our build set 16,480 non-space characters in 13 and 10 pages respectively. Fonts and TeX versions can change line breaks.

## Standard profile 0.6

The guide is its own specimen. [Chinese](theme.zh-CN.tex) and [English](theme.en.tex) use the same [style](jiesheng.sty) and [20 colours](brand-palette.tex). XeLaTeX sets the linked contents, continued register, figures, listings and running heads.

## Build

Run these commands here on Ubuntu 24.04 or an equivalent WSL installation.

```bash
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  texlive-xetex texlive-lang-chinese texlive-latex-extra texlive-plain-generic \
  texlive-fonts-recommended lmodern fonts-noto-cjk fonts-inter \
  fonts-jetbrains-mono python3-fonttools poppler-utils
PATH=/usr/bin:$PATH bash build.sh
```

Read `build/specimen/theme.zh-CN.pdf` and `build/specimen/theme.en.pdf`. The first build extracts the regular and bold Simplified Chinese faces from a local font collection into the build folder. Fonts are supplied by the environment. Shell escape is disabled.

## Reuse

Start with [starter.tex](starter.tex). Copy it into the build folder, then run XeLaTeX twice to resolve pagination.

```bash
cp starter.tex build/specimen/
cd build/specimen
xelatex -no-shell-escape -halt-on-error starter.tex
xelatex -no-shell-escape -halt-on-error starter.tex
```

- Set the short title and edition with `\JSsetup`. Use `\JScover` on the opening page. The four levels use `section`, `subsection`, `subsubsection` and `paragraph`.
- The package controls margins and sizes. Heading spaces account for a 6 pt paragraph skip and drop at page tops. Only the guide explicitly starts new pages by subject.
- Use `JSdata` with `tabularx`. See the colour register for continued tables. Pair `JSframe` with `\JSgap` for figures. Use `\begingroup\JScompact ... \endgroup` to tighten local spacing while keeping the same type sizes.
- Light and dark listings use `JSCode` and `JSNight`. Pass listings options and supply names in `emph`. Digits are highlighted at character level. This does not parse semantics.
- Use `\JSnote` near figures or text. Give `\JSlink` a short label. The wordmark is the original v0.5.0 candidate.

## Checks and history

The build checks A4 size, embedding, pagination, folios, overflow, missing characters, palette, contrast and agreement between both listings and the validation function. A separate 120-line listing checks pagination for loss or reordering. Inspect rendered pages for visual quality.

In the repository, [the archive notes](ARCHIVE.md) describe the prior Pandoc trial. Run `bash build.sh archive` in the complete repository with Pandoc to reproduce it. Its fixed floats, rounded corners and output folder apply only to the archive. The standalone download contains the current edition.
