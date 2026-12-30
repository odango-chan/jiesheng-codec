# Jiesheng document typography

[中文版](README.md)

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
