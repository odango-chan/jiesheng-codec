# Jiesheng technical presentations

[中文](README.md) · [Part I, v0.9](v0.9/Jiesheng-Guide-Part1-v0.9.pdf) · [LaTeX](v0.9/Jiesheng-Guide-Part1-v0.9.tex) · [Office colours](v0.9/Jiesheng.xml) · [Speaker notes](v0.9/speaker-notes-v0.9.md)

**Use v0.9 Part I for new reviews.** Page 1 covers colours, typography, connectors and layout selection. Page 2 extends the architecture objects into sequence lifelines. Page 3 shows two message entries sharing an EAP value plan. Allow about eight minutes for either example. Slides and notes are in Chinese.

## Reuse

For direct typesetting, copy the main TeX file with [ppt-templates](v0.9/ppt-templates/) and [ppt-schemes](v0.9/ppt-schemes/). Run XeLaTeX in that directory using TeX Live with ppt-slides, TikZ and xeCJK. The template prefers Microsoft YaHei and falls back to Fandol Hei and TeX Gyre Heros.

For multiple outputs, copy the entire v0.9 directory, edit [author.cjs](v0.9/author.cjs) and run the commands in your copy. Generated files overwrite existing outputs. Use `python3 build.py --tex-only` to skip PDF compilation.

```sh
node author.cjs
python3 build.py
python3 export_svg.py
```

Insert [SVG pages](v0.9/svg/) into Office. Jiesheng.xml defines theme colours only. The paint.mjs adapter requires a compatible presentation editor. The archive excludes private workspaces, PPTX and POTX files. Desktop PowerPoint conversion of SVG to shapes has not been tested.

The white 960 × 540 bp canvas uses 24 pt titles, 10–10.5 pt body copy and an 8 pt minimum for dense captions. The 20 colours match the [v1.5 document palette](../latex-brand/v1.5/brand-palette.tex). The [vector knot](v0.4/Jiesheng-Knot.svg) follows the [original lockup](../latex-brand/v1.5/brand-assets/lockup.pdf).

## Earlier work

Each directory preserves its original settings and historical evidence. Refer to the cited audit revisions for the scope of the NAS examples.

| Version | Contents |
| --- | --- |
| [v0.8](v0.8/) | [Three ProfilePlan layouts](v0.8/Jiesheng-ProfilePlan-v0.8.pdf) |
| [v0.7](v0.7/) | [Five views on one page](v0.7/Jiesheng-ProfilePlan-v0.7.svg) |
| [v0.6](v0.6/) | [Six NAS review cases](v0.6/Jiesheng-NAS-Review-v0.6.pdf), evidence, individual TeX and SVG pages |
| [v0.5](v0.5/) | [Layout catalogue](v0.5/Jiesheng-Layouts-v0.5.pdf) with cover, index and standalone layouts A–I |
| [v0.4](v0.4/) | [Visual guide](v0.4/Jiesheng-Guide-v0.4.pdf), logo, cover and [starter](v0.4/example.tex) |
| [v0.3](v0.3/) | First guide, flows, lanes, sequence diagrams and boundary examples |
| [ppt-slides](ppt-slides/) | Minimal package example and custom template |
| [v0.2](v0.2/) | Beamer and Office colours, contrast checks |
| [v0.1](v0.1/) | NAS prototype and individual SVG components |

## Validation

Run `python3 verify.py` here with Node.js and Python 3. It regenerates 52 pages across v0.3–v0.9 in temporary directories and checks TeX, notes, existing SVG exports, colours and NAS examples. Optional pdfplumber checks selected historical PDFs. CI uses pdfinfo to check page counts and dimensions of the seven archived decks without retypesetting them. Generated pages.json files, temporary files and private editor links are excluded.
