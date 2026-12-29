#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
for n in lockup mark micro stacked; do
  rsvg-convert -f pdf -o "brand-assets/${n}.pdf" "brand-assets/${n}_crop.svg"
  rsvg-convert -w 900 -o "brand-assets/${n}_crop.png" "brand-assets/${n}_crop.svg"
done
ls -lh brand-assets/*.pdf
