#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ ${1:-} == v1.5 ]]; then exec bash v1.5/build.sh; fi
if [[ ${1:-} == v1.4 ]]; then exec bash v1.4/build.sh; fi
if [[ ${1:-} == spec ]]; then shift; exec bash build-spec.sh "$@"; fi
if [[ ${1:-} == report ]]; then exec bash build-report.sh; fi
if [[ ${1:-} == paper ]]; then exec bash build-paper.sh; fi
if [[ ${1:-} == archive ]]; then exec bash build-archive.sh; fi
dest="$PWD/build/specimen"
mkdir -p "$dest/brand-assets"
cp jiesheng.sty brand-palette.tex specimen.tex theme.{zh-CN,en}.tex "$dest/"
cp brand-assets/lockup.pdf "$dest/brand-assets/"
python3 prepare_fonts.py "$dest"
cd "$dest"
for lang in zh-CN en; do
  for pass in 1 2 3; do
    xelatex -no-shell-escape -halt-on-error -interaction=nonstopmode -file-line-error \
      "theme.$lang.tex" > "$lang-$pass.log" 2>&1 || { tail -40 "$lang-$pass.log"; exit 1; }
  done
  if grep -E 'Overfull|Missing character:|undefined references|Reference .+ undefined|Rerun to get|multiply defined' "theme.$lang.log"; then
    exit 1
  fi
  pdfinfo "theme.$lang.pdf" | grep -E 'Page size|Pages:'
done
python3 ../../verify.py
python3 ../../test_pages.py
