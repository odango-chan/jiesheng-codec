"""Build in a fresh directory. Audit every explicit theorem, including helpers."""
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent
MODULES = ["NasReuse", "Declarations", "Wire", "Frames"]
REQUIRED = {"PlacementProof.segment_has_unique_owner",
            "Declarations.interpretation_unique", "Declarations.path_unique",
            "Declarations.path_complete", "Wire.read_written", "Frames.walk_exact",
            "Wire.emit_exact", "Wire.take_exact", "Wire.octet_owner", "Wire.outside_frame",
            "Frames.length_bridge", "Frames.exact_handoff", "Frames.bounded_sequence"}
ALLOWED = {"propext", "Classical.choice", "Quot.sound"}


def check():
    version = (ROOT / "lean-toolchain").read_text().strip().split(":v")[-1]
    info = subprocess.check_output(["lean", "--version"], text=True)
    print(info, flush=True)
    if f"version {version}," not in info:
        raise SystemExit("Wrong Lean release")
    if set(ROOT.rglob("*.lean")) != {ROOT / (m + ".lean") for m in MODULES}:
        raise SystemExit("Unexpected or missing module")
    names = []
    with tempfile.TemporaryDirectory() as temp:
        env = dict(os.environ, LEAN_PATH=temp)
        for module in MODULES:
            path = ROOT / (module + ".lean")
            source = path.read_text(encoding="utf-8")
            source = re.sub(r"/-.*?-/", "", source, flags=re.S)
            if re.search(r"\b(sorry|admit|axiom|unsafe|native_decide|opaque|lemma)\b", source):
                raise SystemExit("Forbidden declaration or proof shortcut in " + module)
            ns, = re.findall(r"^namespace (\w+)$", source, re.M)
            found = re.findall(r"^theorem (\w+)\b", source, re.M)
            if not found or len(found) != len(re.findall(r"\btheorem\b", source)):
                raise SystemExit("Use one named theorem per declaration in " + module)
            names.extend(ns + "." + name for name in found)
            subprocess.run(["lean", "-DwarningAsError=true", "-o", str(Path(temp) / (module + ".olean")), path.name],
                           cwd=ROOT, env=env, check=True)
        if REQUIRED - set(names) or len(set(names)) != len(names):
            raise SystemExit("Missing required or duplicate theorem")
        audit = Path(temp) / "Audit.lean"
        audit.write_text("".join(f"import {m}\n" for m in MODULES)
                         + "".join(f"#print axioms {name}\n" for name in names), encoding="utf-8")
        result = subprocess.run(["lean", audit.name], cwd=temp, env=env,
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        print(result.stdout, flush=True)
        result.check_returncode()
        rows = result.stdout.splitlines()
        if len(rows) != len(names):
            raise SystemExit("Unexpected audit output")
        for name, row in zip(names, rows):
            match = re.fullmatch("'" + re.escape(name) +
                                 r"' (?:does not depend on any axioms|depends on axioms: \[([^\]]*)\])", row)
            if not match or set((match[1] or "").replace(",", " ").split()) - ALLOWED:
                raise SystemExit("Unverified axiom output for " + name)
        print(f"PASS {len(names)} named theorems across {len(MODULES)} modules")


if __name__ == "__main__":
    check()
