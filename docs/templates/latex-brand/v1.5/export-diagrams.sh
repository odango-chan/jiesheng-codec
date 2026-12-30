#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
cd build
for lang in zh en; do
 job=plates
 if [[ $lang = en ]]; then job=plates-en; fi
 xelatex -no-shell-escape -halt-on-error -interaction=nonstopmode "$job.tex" > "$job.console" || { tail -30 "$job.console"; exit 1; }
 mkdir -p "figures/$lang"
 pdfinfo "$job.pdf"|grep -E 'Pages: +10$'
 i=0
 for name in components data-flow nas-sequence rollback-sequence boundaries state-machine swimlanes dependencies palette line-styles; do
   i=$((i+1))
   stem="figures/$lang/$(printf '%02d' "$i")-$name"
   pdfseparate -f "$i" -l "$i" "$job.pdf" "figures/$lang/part-%d.pdf"
   mv "figures/$lang/part-$i.pdf" "$stem.pdf"
   pdftocairo -svg "$stem.pdf" "$stem.svg"
 done
done
# Each English plate must fit the identical viewport when switched in a document.
for src in figures/zh/*.pdf; do
  target="figures/en/$(basename "$src")"
  dimensions() { LC_ALL=C pdfinfo "$1" | awk '/^Page size:/ {print $3, $5}'; }
  a=$(dimensions "$src")
  b=$(dimensions "$target")
  if [[ -z "$a" || "$a" != "$b" ]]; then
    echo "Bilingual size mismatch in $src ($a vs $b)" >&2
    exit 1
  fi
done
