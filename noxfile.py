"""Repository tasks. The Python environment is provided by uv.lock."""

import json
import os
from pathlib import Path
import subprocess
import tomllib

import nox


def check_graph(session):
    # Keep Cargo's progress diagnostics on stderr, separate from its JSON.
    command = ["cargo", "metadata", "--locked", "--format-version", "1"]
    session.log(" ".join(command))
    metadata = json.loads(subprocess.check_output(command))
    root = Path("rust/crates/jiesheng-core/Cargo.toml").resolve()
    core, = [p for p in metadata["packages"] if Path(p["manifest_path"]) == root]
    targets = sorted(
        (t["name"], kind) for t in core["targets"] for kind in t["kind"])
    if (metadata["workspace_members"] != [core["id"]]
            or core["name"] != "jiesheng-core" or core["publish"] != []
            or core["features"] or core["edition"] != "2024"
            or targets != [
                ("budget", "test"), ("call", "test"), ("descriptor", "test"),
                ("error", "test"), ("jiesheng_core", "lib"), ("nas_preflight", "example"),
                ("records", "test"), ("value", "test")]):
        session.error("Unexpected workspace, feature, publication or target")
    registry = "registry+https://github.com/rust-lang/crates.io-index"
    if [(d["name"], d["kind"], d["source"]) for d in core["dependencies"]] != [
        ("serde_json", "dev", registry)
    ]:
        session.error("Core permits only its registry test reader")
    for package in metadata["packages"]:
        if package != core and package["source"] != registry:
            session.error(f"Non-registry dependency: {package['id']}")
    manifest = tomllib.loads(Path("Cargo.toml").read_text())
    if manifest["profile"] != {"release": {"overflow-checks": True, "panic": "unwind"}}:
        session.error("Unexpected release profile")
    session.log("One private core, no runtime/build dependencies or features")
    session.run("cargo", "tree", "--locked", "--edges", "all", external=True)


@nox.session(venv_backend="none")
def rust(session):
    check_graph(session)
    session.run("cargo", "fmt", "--all", "--check", external=True)
    session.run("cargo", "clippy", "--locked", "--workspace", "--all-targets",
                "--", "-D", "warnings", external=True)
    try:
        session.run("cargo", "deny", "--locked", "check", external=True)
    finally:
        storage = Path(os.environ.get("CARGO_HOME", Path.home() / ".cargo")) / "advisory-dbs"
        db, = [p for p in storage.iterdir() if p.is_dir()]
        session.run("git", "-C", str(db), "rev-parse", "HEAD", external=True)
        session.run("date", "-u", "+%FT%TZ", external=True)
    session.run("python", "-m", "unittest", "discover", "-s", "tools",
                "-p", "test_check_vectors.py", "-v", external=True)
    session.run("python", "tools/check_vectors.py", external=True)
    for flags in ([], ["--release"]):
        session.run("cargo", "test", "--locked", "-p", "jiesheng-core",
                    "--no-default-features", *flags, "-vv", external=True)
