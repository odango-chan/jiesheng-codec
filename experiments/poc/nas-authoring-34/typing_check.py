"""Check generated hints, including one intentional misspelling."""
import json
from pathlib import Path
import subprocess
import sys

out = Path(sys.argv[1]).resolve()
(out / "pyrightconfig.json").write_text(json.dumps({
    "typeCheckingMode": "strict",
    "pythonVersion": "3.14",
    "include": ["consumer.py"],
    "extraPaths": ["gen"],
}))
text = """from nas_5gmm_pb2 import AuthenticationRequest

req = AuthenticationRequest()
content: bytes = req.abba.value
key: int = req.ng_ksi.nas_key_set_identifier.value
flag: bool = req.ng_ksi.tsc.value
"""
for broken in (False, True):
    (out / "consumer.py").write_text(text + ("req.abba.vlaue\n" if broken else ""))
    res = subprocess.run(["pyright", "--outputjson", "--pythonpath", sys.executable],
                         cwd=out, text=True, capture_output=True)
    report = json.loads(res.stdout)
    errors = [d for d in report["generalDiagnostics"] if d["severity"] == "error"]
    if broken:
        assert res.returncode == 1 and errors
        assert all(e["range"]["start"]["line"] == 6 for e in errors), errors
        assert any("vlaue" in e["message"] for e in errors), errors
    else:
        assert res.returncode == 0 and not errors, errors
print("Pyright strict accepted nested bytes / integer and rejected vlaue")
