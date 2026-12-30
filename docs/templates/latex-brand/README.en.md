# Jiesheng document typography

[中文版](README.md)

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
