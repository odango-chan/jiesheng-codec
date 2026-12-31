#!/usr/bin/env bash
# Build the bilingual Language Design edition and the 16:9 overview.
# Usage: bash build.sh [prepare|all]
# Environment: TECTONIC (path to tectonic; default: tectonic or ~/.local/bin/tectonic)
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
template="$here/../../templates/latex-brand/v1.5"
build="${BUILD_DIR:-$here/build}"
mode="${1:-all}"

if [[ ! -f "$template/book.sty" ]]; then
  echo "Missing LaTeX v1.5 template at $template" >&2
  exit 2
fi
tectonic="${TECTONIC:-}"
if [[ -z "$tectonic" ]]; then
  if command -v tectonic >/dev/null 2>&1; then
    tectonic="$(command -v tectonic)"
  elif [[ -x "$HOME/.local/bin/tectonic" ]]; then
    tectonic="$HOME/.local/bin/tectonic"
  else
    echo "tectonic not found. Set TECTONIC or install Tectonic 0.15.0." >&2
    exit 2
  fi
fi

rm -rf "$build"
mkdir -p "$build"
# Brand style, shared figures and local fonts come from the pinned v1.5 template.
cp -R "$template"/. "$build"/
# Manuscript and shared sources.
cp "$here"/main.zh-CN.tex "$here"/main.en.tex "$build"/
cp -R "$here"/zh-CN "$here"/en "$here"/shared "$here"/slides "$build"/
cp "$here"/slides/overview.zh-CN.tex "$build"/overview.zh-CN.tex
# The Source Han subsets are downloaded from pinned Adobe URLs and SHA-256 checked.
python3 "$build/prepare_fonts.py"
if [[ "$mode" == "prepare" ]]; then
  echo "Prepared $build"
  exit 0
fi

jobs=(main.zh-CN main.en overview.zh-CN)
for job in "${jobs[@]}"; do
  echo "== compile $job =="
  ( cd "$build" && "$tectonic" --keep-logs "$job.tex" ) > "$build/$(basename "$job").console" 2>&1 || {
    tail -40 "$build/$(basename "$job").console"
    exit 1
  }
  grep -q 'Writing `'"$(basename "$job")"'.pdf' "$build/$(basename "$job").console" || {
    tail -40 "$build/$(basename "$job").console"
    echo "Expected PDF was not produced for $job" >&2
    exit 1
  }
  grep -E 'undefined references|Reference .+ undefined|Rerun to get cross-references right|multiply defined' "$build/$(basename "$job").log" && {
    echo "Unresolved LaTeX references in $job" >&2
    exit 1
  } || true
done

echo "Built:"
ls -lh "$build/main.zh-CN.pdf" "$build/main.en.pdf" "$build/overview.zh-CN.pdf"
