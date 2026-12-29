#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

python3 preprocess.py
cp diagrams.tex build/docs/design/schema/diagrams.tex
cp brand-palette.tex build/docs/design/schema/brand-palette.tex
cp brand-assets/lockup.pdf build/docs/design/schema/brand-lockup.pdf
cp brand-assets/micro.pdf build/docs/design/schema/brand-micro.pdf

THEME="$PWD/brand.theme"
PREAMBLE="$PWD/preamble.tex"
cd build/docs/design/schema

pandoc language-design.zh-CN.md \
  -o language-design.zh-CN.tex \
  --standalone \
  --from markdown \
  --to latex \
  --pdf-engine=xelatex \
  -V documentclass=ctexart \
  -V classoption=fontset=none \
  -V fontsize=10pt \
  -V papersize=a4 \
  -V geometry:top=2.5cm \
  -V geometry:bottom=2.2cm \
  -V geometry:left=2.0cm \
  -V geometry:right=2.0cm \
  --toc --toc-depth=2 \
  --highlight-style="$THEME" \
  -V colorlinks=true \
  -V linkcolor=jszhuqingdark \
  -V urlcolor=jszhuqingdark \
  -H "$PREAMBLE"

for pass in 1 2 3; do
  xelatex -interaction=nonstopmode -halt-on-error -file-line-error \
    language-design.zh-CN.tex > "xelatex-pass$pass.log" 2>&1 || {
      echo "xelatex pass $pass failed"; tail -n 30 "xelatex-pass$pass.log"; exit 1;
    }
done
cp language-design.zh-CN.log xelatex-final.log
ls -lh language-design.zh-CN.pdf language-design.zh-CN.tex
