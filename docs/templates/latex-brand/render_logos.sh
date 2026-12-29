#!/usr/bin/env bash
set -e
cd "$(dirname "$0")"
for n in lockup mark micro stacked; do
  rsvg-convert -w 1200 -o "brand-assets/${n}_full.png" "brand-assets/${n}.svg"
done
ls -lh brand-assets/*_full.png
