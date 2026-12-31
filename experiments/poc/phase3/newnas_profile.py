"""Generate the isolated v0.5 candidate from the checked v6 input, never in examples/."""
from hashlib import sha256
from pathlib import Path
import re
import os
import shutil
import subprocess
import sys

import grpc_tools
from grpc_tools import protoc

ROOT = Path(__file__).resolve().parents[3]
BASE = ROOT / "tests/fixtures/upstream/NEWNAS"
CORE = ROOT / "docs/design/generic-codec/fixtures/layered"
INPUT = "nas_newnas.proto"
PROFILE = """
import "core/options.proto";

option (codec.PROFILE) = {
  VERSION: "RC1" RESTRICTED: true
  DISPATCH: { TABLE: "plain" KEY: { PEEK: { OFFSET: 0 WIDTH: 32 } } }
  SET: {
    NAME: "plain" WIDTH: 32
    ROW: { ID: "ul-cap" KEY: 0x7e00e101 ENTRY: ".ca.protocol.nas.v1.NewNasUlCooperation" }
    ROW: { ID: "dl-cap" KEY: 0x7e00e201 ENTRY: ".ca.protocol.nas.v1.NewNasDlCooperation" }
    ROW: { ID: "ul-ap"  KEY: 0x7e00e102 ENTRY: ".ca.protocol.nas.v1.NewNasUlCooperation" }
    ROW: { ID: "dl-ap"  KEY: 0x7e00e202 ENTRY: ".ca.protocol.nas.v1.NewNasDlCooperation" }
    ROW: { ID: "outside" OTHERWISE: true ACTION: UNSUPPORTED }
  }
  SET: {
    NAME: "ap" WIDTH: 16
    ROW: { ID: "intent"  KEY: 0x0100 MASK: 0xff00 MEMBER: 3 }
    ROW: { ID: "dialog"  KEY: 0x0200 MASK: 0xff00 MEMBER: 4 }
    ROW: { ID: "service" KEY: 0x0300 MASK: 0xff00 MEMBER: 5 }
    ROW: { ID: "error"   KEY: 0x1000 MASK: 0xffff MEMBER: 6 }
    ROW: { ID: "unknown" OTHERWISE: true ACTION: UNSUPPORTED }
  }
};
"""
FLAG_CHECK = """
  option (codec.SEQUENCE) = true;
  option (codec.CHECK) = {
    ID: "known-flags" PHASE: BOTH KIND: TEST
    TEST_EXPR: { OP: OR
      ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 0 } }
      ARG: { OP: OR
        ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 2 } }
        ARG: { OP: EQ ARG: { REF: "flags" } ARG: { U: 4 } }
      }
    }
  };
"""


def render(src):
    def once(old, new):
        nonlocal src
        assert src.count(old) == 1, old
        src = src.replace(old, new)

    once('import "nas_5gsm_common.proto";', 'import "nas_5gsm_common.proto";\n'+PROFILE)
    for name in ("UeCapability", "NetworkCapability"):
        # Keep the occurrence and IE at v6. The inner byte string has a single
        # RC1 binding instead of a second, contradictory fixed Type 3 slice.
        start = src.index("  optional NewNas"+name+" ")
        use = src[start:src.index("  }];", start)]
        assert use.count("value_max_octets: 1") == 1
        once(use, use.replace("value_max_octets: 1", "value_max_octets: 255"))
        start = src.index("message NewNas"+name+" {")
        body = src[start:src.index("\n}", start)]
        head, value = body.split("  bytes value = 1 ")
        assert "bit_width: 8" in value and head.count("value_max_octets: 1") == 1
        once(body, head.replace("value_max_octets: 1", "value_max_octets: 255") +
             '  option (codec.SEQUENCE) = true;\n'
             '  bytes value = 1 [(codec.OCTET_STRING) = { SIZE: { RANGE: { MIN: 1 MAX: 255 } } }];')
    once("  oneof body {", '  oneof body {\n    option (codec.CHOICE) = { TABLE: "ap" KEY: { REF: "entry_type" } };')
    # Keep the original member numbers. One table owns selection in both directions.
    src, n = re.subn(r'^      discriminator: \d+\n      discriminator_kind: [A-Z_]+\n'
                     r'      discriminator_source_kind: [A-Z_]+\n      discriminator_source_field: "entry_type"\n',
                     '', src, flags=re.M)
    assert n == 4
    root = "message NewNasApContainerEntryBody {"
    once(root, root+FLAG_CHECK)
    return src


def build(out):
    folder = out / "candidate"
    folder.mkdir()
    source = render((BASE/"schema"/INPUT).read_text(encoding="utf-8"))
    (folder/INPUT).write_text(source, encoding="utf-8", newline="\n")
    descriptor = folder/"candidate.pb"
    roots = [folder, BASE/"schema", BASE, CORE, Path(grpc_tools.__file__).parent/"_proto"]
    inputs = [INPUT, "core/options.proto", "nascodec/v1/nas_options.proto"]
    inputs.extend(sorted(f.name for f in (BASE/"schema").glob("*.proto") if f.name != INPUT))
    args = ["protoc", *["-I"+str(p) for p in roots], "--include_imports",
            "--python_out="+str(folder), "--pyi_out="+str(folder), "--descriptor_set_out="+str(descriptor)]
    if protoc.main(args+inputs):
        raise ValueError("candidate did not compile")
    print("NewNAS RC1 source and FDS SHA256", sha256(source.encode()).hexdigest(),
          sha256(descriptor.read_bytes()).hexdigest(), flush=True)
    # Identical business symbols in the two snapshots require distinct pools.
    subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("newnas_checks.py")),
                    str(folder)], check=True)
    if "NEWNAS_CANDIDATE" in os.environ:
        dest = Path(os.environ["NEWNAS_CANDIDATE"])
        shutil.copytree(folder, dest, ignore=shutil.ignore_patterns("__pycache__"))
        for name in inputs[1:]:
            origin, = [p/name for p in roots[1:] if (p/name).is_file()]
            (dest/name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(origin, dest/name)
        manifest = [sha256(f.read_bytes()).hexdigest()+"  "+f.relative_to(dest).as_posix()
                    for f in sorted(dest.rglob("*")) if f.is_file()]
        (dest/"SHA256SUMS").write_text("\n".join(manifest)+"\n", encoding="ascii")
