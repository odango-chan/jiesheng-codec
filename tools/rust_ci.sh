#!/usr/bin/env bash
# Clean Linux x86_64 GNU lane. Run in the locked disposable Python image.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export CARGO_HOME="$work/cargo" RUSTUP_HOME="$work/rustup" UV_PYTHON_DOWNLOADS=never UV_LINK_MODE=copy
export PATH="$work/bin:$CARGO_HOME/bin:$PATH"
mkdir -p "$work/bin"

fetch() {
    curl --fail --silent --show-error --location --retry 4 "$1" -o "$work/$2"
    echo "$3  $work/$2" | sha256sum --check -
}

fetch https://github.com/astral-sh/uv/releases/download/0.10.9/uv-x86_64-unknown-linux-gnu.tar.gz uv.tar.gz \
    20d79708222611fa540b5c9ed84f352bcd3937740e51aacc0f8b15b271c57594
tar -xzf "$work/uv.tar.gz" -C "$work/bin" --strip-components=1 uv-x86_64-unknown-linux-gnu/uv
fetch https://github.com/protocolbuffers/protobuf/releases/download/v37.1/protoc-37.1-linux-x86_64.zip protoc.zip \
    46f17ec11a31c78aee697c1e588924b8a3c85d72ffbd10690f6b617a331e4bd8
python - "$work/protoc.zip" "$work/protoc" <<'PY'
from pathlib import Path
import sys
import zipfile

with zipfile.ZipFile(Path(sys.argv[1])) as archive:
    archive.extractall(Path(sys.argv[2]))
PY
chmod +x "$work/protoc/bin/protoc"
export PROTOC="$work/protoc/bin/protoc"
export PROTOC_INCLUDE="$work/protoc/include"
"$PROTOC" --version
fetch https://github.com/EmbarkStudios/cargo-deny/releases/download/0.19.0/cargo-deny-0.19.0-x86_64-unknown-linux-musl.tar.gz deny.tar.gz \
    0e8c2aa59128612c90d9e09c02204e912f29a5b8d9a64671b94608cbe09e064f
tar -xzf "$work/deny.tar.gz" -C "$work/bin" --strip-components=1 cargo-deny-0.19.0-x86_64-unknown-linux-musl/cargo-deny
fetch https://static.rust-lang.org/rustup/archive/1.28.2/x86_64-unknown-linux-gnu/rustup-init rustup-init \
    20a06e644b0d9bd2fbdbfd52d42540bdde820ea7df86e92e533c073da0cdd43c
fetch https://static.rust-lang.org/dist/channel-rust-1.101.0.toml channel.toml \
    b750ac42a1da37e4f7cb272b27926dccfd7832a5c502ec5706a4bb9c6e1f441f
chmod +x "$work/rustup-init"
HOME="$(getent passwd "$(id -u)" | cut -d: -f6)" "$work/rustup-init" -y --profile minimal --default-toolchain none --no-modify-path
rustup set auto-self-update disable
rustup show active-toolchain
python - "$work/channel.toml" "$(rustc --print sysroot)/lib/rustlib/multirust-channel-manifest.toml" <<'PY'
from pathlib import Path
import sys
import tomllib

locked, installed = (tomllib.loads(Path(p).read_text())["pkg"] for p in sys.argv[1:])
for component in ("rustc", "rust-std", "cargo", "clippy-preview", "rustfmt-preview"):
    def hashes(packages):
        pkg = packages[component]["target"]["x86_64-unknown-linux-gnu"]
        return {k: v for k, v in pkg.items() if k.endswith("hash")}

    expected = hashes(locked)
    if not expected or hashes(installed) != expected:
        sys.exit(f"Component identity mismatch: {component}")
    print(component, expected)
PY
rustc -vV
rustc -vV | grep -Fx 'commit-hash: 4fe83d837d4fb63f0c49e9bf5c74ea07cb8ced25'
rustc -vV | grep -Fx 'host: x86_64-unknown-linux-gnu'
rustc -vV | grep -Fx 'release: 1.101.0'
rustc --print cfg | grep -Fx 'target_endian="little"'
rustc --print cfg | grep -Fx 'target_pointer_width="64"'
cargo -Vv
cargo fmt --version
cargo clippy --version
cargo deny --version
uv --version
python -VV
python -c 'import sys; sys.exit(sys.version_info[:3] != (3, 14, 11))'
uv sync --locked --no-build
uv run --locked --no-build nox -s rust
