# A0–A8 presentation and illustration archive · 2026-12-30

[中文](README.zh-CN.md) · [Current bilingual SVGs](../../) · [Formal plan](../../../../../verification/formal/formal-verification.md) · [Report project](../../../../../verification/formal/report/README.md)

These historical files support issue #37. Check labels, notation, assumptions and evidence against the report's selected technical baseline when reusing a layout or an argument. Historical links in the notes retain their original commits. Keep new work in the report project and preserve this snapshot.

## Single-slide designs

- [Original PPTX](slides/Jiesheng-Codec-A0-A8.pptx) · [Notes](slides/speaker-notes.txt) · [Original PDF](slides/Jiesheng-Codec-A0-A8.pdf) · [TeX](slides/Jiesheng-Codec-A0-A8.tex) · [Original source bundle](slides/Jiesheng-Codec-A0-A8-LaTeX.zip)
- [Partition PDF](slides/Jiesheng-Codec-A0-A8-Partition.pdf) · [Partition source](slides/Jiesheng-Codec-A0-A8-Partition.tex) · [All ten versions and templates](slides/)

The original PPTX uses a TLV example, editable text and a single PNG background. The later Partition design demonstrates a case split and was saved separately in TeX and PDF. Both PDFs come from the working directory for that day. The sequence is original, Flow, Coverage, Joint, Proof, Logic, Map, Linked, Matrix and Partition.

In a working copy of `slides/`, run `xelatex -no-shell-escape -halt-on-error Jiesheng-Codec-A0-A8-Partition.tex` twice with TeX Live including ppt-slides, TikZ, xeCJK and textpos. Preserve the relative template and colour paths. Substitute the filename for other variants.

The [Office exporter](slides/make.mjs) targets the original only. For portability the archived version imports a package by name and omits workstation-specific publication checks. Use Node.js with `@oai/artifact-tool` installed and run `node make.mjs` in a working copy. It reads back.png, labels.txt and theme.json and writes candidate.pptx and office.png. The background and label positions originate in back.tex. Regenerate both after layout changes. Byte-for-byte reproduction by the adapted exporter has not been verified.

## Proof Atlas

The [original bundle](atlas/Jiesheng-Codec-Proof-Atlas-Source.zip) contains offline HTML, 19 Chinese SVGs, 19 TikZ sources, Atlas.tex and notes. Open the HTML after extraction or run `xelatex Atlas.tex` in the extracted directory. Use the [current bilingual SVGs](../../) for the report. The archived Chinese artwork may differ from later revisions.

The [original generator](atlas/atlas.py) requires Python, Pillow and Microsoft YaHei on Windows. Run in an isolated copy as it writes Atlas in the working directory and outputs in its parent. Other platforms can use the bundled files directly. [SHA256SUMS](SHA256SUMS) lists checksums for the assets.
