#!/usr/bin/env bash
set -euo pipefail
input=$(realpath "$1")
cd "$(dirname "$0")"
dest="$PWD/build/specimen"
mkdir -p "$dest/brand-assets"
cp jiesheng{,-paper,-report,-spec}.sty brand-palette.tex "$dest/"
cp wide.tex wide-body.tex "$dest/"
cp brand-assets/lockup.pdf "$dest/brand-assets/"
python3 prepare_fonts.py "$dest"
python3 typeset_formal.py "$input"
(
 cd "$dest"
 for base in formal.zh-CN formal.en regular.zh-CN regular.en wide; do
  for pass in 1 2 3; do
   xelatex -no-shell-escape -halt-on-error -interaction=nonstopmode -file-line-error "$base.tex" > "$base-$pass.out" 2>&1 || { tail -35 "$base-$pass.out"; exit 1; }
  done
  if grep -E 'Overfull|Missing character:|undefined references|Reference .+ undefined|Rerun to get|multiply defined|destination with the same identifier' "$base.log"; then exit 1; fi
 done
)
python3 verify_spec.py
