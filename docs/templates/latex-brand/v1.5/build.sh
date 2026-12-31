#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
python3 prepare_fonts.py
python3 checks.py
python3 check_example.py
python3 check_model.py
mkdir -p build
python3 check_colours.py > build/contrast.csv
diff --strip-trailing-cr -q contrast.csv build/contrast.csv
cp *.tex *.sty build/
cp -R fonts brand-assets examples build/
(
  cd build
  jobs=(guide report report.en review-note atlas atlas.en atlas.gray)
  if ! python3 -c 'import fitz; assert hasattr(fitz, "open")' 2>/dev/null; then
    jobs+=(compare)
  fi
  for job in "${jobs[@]}"; do
    for pass in 1 2 3; do
      xelatex -no-shell-escape -halt-on-error -interaction=nonstopmode -file-line-error "$job.tex" > "$job.console" 2>&1 ||
        { tail -40 "$job.console"; exit 1; }
    done
    if grep -E 'Overfull|Missing character:|undefined references|Reference .+ undefined|Rerun to get|multiply defined' "$job.log"; then
      exit 1
    fi
    grep 'Output written' "$job.log"
  done
)
if python3 -c 'import fitz; assert hasattr(fitz, "open")' 2>/dev/null; then
  python3 compare.py
fi
python3 verify.py
bash export-diagrams.sh
