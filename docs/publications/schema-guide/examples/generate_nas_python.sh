#!/usr/bin/env sh
# Generate Python classes and .pyi stubs from the fixed NAS closure.
set -eu
out=${1:-/tmp/nas_py}
python_bin=${PYTHON:-python3}
repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/../../../.." && pwd)
rm -rf "$out"
mkdir -p "$out"
cd "$repo_root/examples/NAS"
"$python_bin" -m grpc_tools.protoc -I. \
  --python_out="$out" --pyi_out="$out" \
  $(find . -name '*.proto' -print | sed 's#^\./##' | sort)
echo "generated Python and stubs for $(find . -name '*.proto' | wc -l | tr -d ' ') files into $out"
