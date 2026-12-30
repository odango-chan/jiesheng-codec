#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
dest="$PWD/build/specimen"
mkdir -p "$dest/brand-assets"
cp jiesheng{,-paper,-report}.sty brand-palette.tex specimen.tex paper-figures.tex \
  chapters.{zh-CN,en}.tex report.{zh-CN,en}.tex article.{zh-CN,en}.tex "$dest/"
cp brand-assets/lockup.pdf "$dest/brand-assets/"
python3 prepare_fonts.py "$dest"
(
 cd "$dest"
 for base in report.zh-CN report.en article.zh-CN article.en; do
  for pass in 1 2 3; do
   xelatex -no-shell-escape -halt-on-error -interaction=nonstopmode -file-line-error "$base.tex" > "$base-$pass.out" 2>&1 || { tail -35 "$base-$pass.out"; exit 1; }
  done
  if grep -E 'Overfull|Missing character:|undefined references|Reference .+ undefined|Citation .+ undefined|Rerun to get|multiply defined|destination with the same identifier' "$base.log"; then exit 1; fi
  pdfinfo "$base.pdf" | grep -E 'Page size|Pages:'
 done
)
python3 verify_report.py
