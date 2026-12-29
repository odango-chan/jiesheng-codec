#!/usr/bin/env bash
# Export the TikZ diagrams in diagrams.tex as standalone SVG files (via XeLaTeX + pdftocairo).
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/svg out/svg

export_one() {
  local name="$1"
  local macro="$2"
  local wrapper="build/svg/${name}.tex"
  cat > "$wrapper" <<EOF
\\documentclass[border=6pt]{standalone}
\\usepackage{fontspec}
\\usepackage{xeCJK}
\\setmainfont{Inter}
\\setsansfont{Inter}
\\setCJKmainfont{Noto Sans CJK SC}
\\setCJKsansfont{Noto Sans CJK SC}
\\setCJKmonofont{Noto Sans Mono CJK SC}
\\usepackage{xcolor}
\\input{brand-palette.tex}
\\usepackage{tikz}
\\usetikzlibrary{arrows.meta}
\\input{diagrams.tex}
\\begin{document}
\\${macro}
\\end{document}
EOF
  xelatex -interaction=nonstopmode -halt-on-error -output-directory=build/svg "$wrapper" > "build/svg/${name}.xelatex.log" 2>&1 || {
    echo "xelatex failed for ${name}"; tail -n 20 "build/svg/${name}.xelatex.log"; exit 1;
  }
  pdftocairo -svg "build/svg/${name}.pdf" "out/svg/${name}.svg"
  echo "svg: out/svg/${name}.svg"
}

export_one asn1-schema-layers diagramASNOne
export_one 5gmm-header-bit-layout diagramGmmHeader
export_one size-length-comparison diagramSizeLength
export_one type-option-architecture diagramTypeOptions
export_one schema-type-layers diagramTypeLayers

ls -lh out/svg/*.svg
