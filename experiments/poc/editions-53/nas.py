"""Rebuild the NAS carrier from the frozen-input RC1 generator. No Codec runtime."""
from collections import Counter
import csv
from hashlib import sha256
import json
from pathlib import Path
import re
import subprocess
import sys

from google.protobuf import descriptor_pb2 as dp

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
ORIGINAL = HERE.parent / "nas-rc1"
TRACKED = ROOT / "examples/NAS"
LEDGER = ROOT / "docs/archive/through-m/profileplan-fields.csv"
sys.path.insert(0, str(ORIGINAL))
from build import INCLUDE, PRESENCE, protoc
import check


def read(path):
    raw = dp.FileDescriptorSet.FromString(path.read_bytes())
    files = {f.name:f for f in raw.file}
    assert len(files) == len(raw.file) and "google/protobuf/descriptor.proto" in files
    return files


def policy(home):
    """Freeze only the prior implicit slots, never infer by field-name suffix."""
    sys.path.insert(0, str(home / "python"))
    import nas_rc1_pb2 as nas
    with (HERE / "exceptions.csv").open(encoding="utf8") as f:
        exceptions = {(r["owner"], int(r["tag"]), r["name"], r["type"]): r["role"]
                      for r in csv.DictReader(f)}
    with LEDGER.open(encoding="utf8") as f:
        baseline = {(r["type"], int(r["tag"]), r["field"], r["declared_type"]): r
                    for r in csv.DictReader(f)}
    assert len(baseline) == 1930
    edges = {}
    for (owner, _, _, kind), row in baseline.items():
        if row["callee"] != "0":
            edges.setdefault(owner, []).append(kind.split(".")[-1])
    fields, changed, roles = {}, [], Counter()
    files = read(home / "python.pb")
    for file in files.values():
        if file.name.startswith("google/"):
            continue
        business = file.package == "ca.protocol.nas.v1"
        for m in file.message_type:
            for d in m.field:
                scalar = d.type != d.TYPE_MESSAGE and d.label != d.LABEL_REPEATED
                key = (m.name, d.number, d.name)
                if business:
                    kind = d.type_name.removeprefix("." + file.package + ".").lstrip(".")
                    if kind.startswith(m.name + "."):
                        kind = kind.split(".")[-1]
                    kind = kind or d.Type.Name(d.type)[5:].lower()
                    full = (*key, kind)
                    old = baseline.pop(full)
                    assert d.proto3_optional == (old["label"] == "optional")
                if not scalar or (d.HasField("oneof_index") and not d.proto3_optional):
                    continue
                if d.proto3_optional:
                    role = "explicit"
                elif not business:
                    role = "metadata"
                elif old["storage_only"] == "1":
                    role = "storage"
                else:
                    opts = [d.options.Extensions[getattr(nas, n)] for n in PRESENCE
                            if d.options.HasExtension(getattr(nas, n))]
                    assert len(opts) <= 1
                    o = opts[0] if opts else nas.Component()
                    if o.wire_role in (nas.EPD, nas.MESSAGE_CODE, nas.PLAIN, nas.SPARE):
                        role = "header"
                    elif o.value_source == "derived":
                        role = "assertion"
                    else:
                        role = exceptions.pop(full, "promote")
                    if role == "promote":
                        changed.append(full)
                fields[(file.name, *key)] = role
                roles[role] += 1
    assert not baseline and not exceptions
    assert roles == dict(explicit=316, metadata=103, storage=7, header=198,
                         assertion=98, measure=1, fixed=5, selector=17, indicator=30, promote=638), roles
    assert len({k[0] for k in changed}) == 306
    assert Counter(t if t in ("bool","uint32","uint64","string","bytes") else "enum"
                   for _,_,_,t in changed) == dict(bool=209,uint32=192,uint64=4,string=1,bytes=150,enum=82)
    by_owner = Counter(row[0] for row in changed)

    def positions(name):
        return by_owner[name] + sum(positions(child) for child in edges.get(name, ()))

    messages = [p.stem for p in (home / "src/entry").glob("*.proto")]
    standalone = ["UeParametersUpdateTransparentContainer", "EcsAddress",
                  "IntraN1ModeNasTransparentContainer", "N1ModeToS1ModeNasTransparentContainer",
                  "S1ModeToN1ModeNasTransparentContainer", "TimeDuration"]
    assert (sum(map(positions, messages)), sum(map(positions, standalone))) == (2845, 47)
    print("Reconciled 1930 field identities and 2845 + 47 structural positions", roles)
    return fields, sorted(changed)


def rewrite(source, name, fields, mode):
    # This transform only targets the exact RC1 layout and is checked against
    # its compiled descriptors below. It is not a general .proto parser.
    content = source.read_text(encoding="utf8")
    content = content.replace('syntax = "proto3";', 'edition = "2023";', 1)
    edits = {}
    for (file, owner, tag, member), role in fields.items():
        if file != name:
            continue
        if mode == "B" and role == "explicit":
            edits[owner, member, tag] = "EXPLICIT"
        if mode == "C" and role not in ("promote", "explicit"):
            edits[owner, member, tag] = "IMPLICIT"
    if mode == "B" and any(file == name for file, *_ in fields):
        content = re.sub(r'(?m)^(package [\w.]+;)', r'\1\noption features.field_presence = IMPLICIT;', content)
    owner = None

    def field(match):
        start, member, tag, end = match.groups()
        feature = edits.pop((owner, member, int(tag)), None)
        if feature is None:
            return match[0]
        return start + " [features.field_presence = " + feature + (", " if end == " [" else "];")

    result = []
    for line in content.splitlines(keepends=True):
        if m := re.match(r"message (\w+)", line):
            owner = m[1]
        if not line.lstrip().startswith("//"):
            line = re.sub(r"\boptional (?=[.\w]+ \w+ = \d+)", "", line)
            line = re.sub(r"(\b(\w+) = (\d+))( \[|;)", field, line)
        result.append(line)
    assert not edits, (name, edits)
    return "".join(result)


def compile_pb(src, dst, names, flags, grpc):
    args = ["-I" + str(src), "--include_imports", "--descriptor_set_out=" + str(dst), *flags, *names]
    if grpc:
        if protoc.main(["protoc", "-I" + str(INCLUDE), *args]):
            raise RuntimeError(names)
    else:
        subprocess.run(["protoc", *args], check=True)


def build(home, work, grpc):
    fields, changed = policy(home)
    names = sorted(p.relative_to(home / "src").as_posix() for p in (home / "src").rglob("*.proto"))
    assert len(names) == 69
    work.mkdir()
    (work / "promoted.json").write_text(json.dumps(changed, indent=1) + "\n")
    for mode in ("ABC" if not grpc else "C"):
        dest = work / mode
        src = dest / "src"
        py = dest / "python"
        py.mkdir(parents=True)
        for name in names:
            old = home / "src" / name
            data = old.read_text(encoding="utf8") if mode == "A" else rewrite(old, name, fields, mode)
            out = src / name
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_text(data, encoding="utf8", newline="\n")
        if mode == "C":
            assert names == sorted(p.relative_to(TRACKED).as_posix() for p in TRACKED.rglob("*.proto"))
            for name in names:
                assert (src/name).read_bytes() == (TRACKED/name).read_bytes(), name
        flags = ["--python_out=" + str(py), "--pyi_out=" + str(py)]
        compile_pb(src, dest / "python.pb", names, flags, grpc)
        for suffix in ("py", "pyi"):
            assert len(list(py.rglob("*_pb2." + suffix))) == 69
        (dest / "profiles").mkdir()
        for name in names:
            if name.startswith("entry/"):
                compile_pb(src, dest / "profiles" / (Path(name).stem + ".pb"), [name], [], grpc)
        subprocess.run([sys.executable, "-B", __file__, "verify", str(dest), *([] if grpc else ["--raw"])], check=True)
        if not grpc:
            again = dest / "again"
            again.mkdir()
            compile_pb(src, again / "python.pb", names,
                       ["--python_out=" + str(again), "--pyi_out=" + str(again)], False)
            assert (dest / "python.pb").read_bytes() == (again / "python.pb").read_bytes()
            for file in py.rglob("*_pb2.py*"):
                assert file.read_bytes() == (again / file.relative_to(py)).read_bytes()
            metrics = {}
            for suffix, folder in [("proto",src), ("py",py), ("pyi",py), ("pb",dest/"profiles")]:
                metrics[suffix] = sum(p.stat().st_size for p in folder.rglob("*." + suffix))
            blob = (dest/"python.pb").read_bytes()
            print(mode, metrics, "inventory", len(blob), sha256(blob).hexdigest())
    if not grpc:
        for mode in "BC":
            compare(work / "A", work / mode)


def compare(a, other):
    def normalized(path):
        files = read(path)
        synthetic = features = 0
        for f in files.values():
            if f.name.startswith("google/"):
                continue
            if path.parent.name == "A":
                assert f.syntax == "proto3"
            else:
                assert f.syntax == "editions" and f.edition == dp.EDITION_2023
            f.ClearField("syntax")
            f.ClearField("edition")

            def clear_feature(d):
                nonlocal features
                if d.options.HasField("features"):
                    opt = d.options.features
                    assert opt.HasField("field_presence") and len(opt.ListFields()) == 1
                    features += 1
                    d.options.ClearField("features")
                    if not d.options.ByteSize():
                        d.ClearField("options")

            clear_feature(f)
            for m in f.message_type:
                fake = []
                for d in m.field:
                    clear_feature(d)
                    if d.proto3_optional:
                        assert d.HasField("oneof_index")
                        fake.append(d.oneof_index)
                        d.ClearField("oneof_index")
                        d.ClearField("proto3_optional")
                if fake:
                    n = len(m.oneof_decl)
                    assert sorted(fake) == list(range(n-len(fake), n))
                    del m.oneof_decl[n-len(fake):]
                    synthetic += len(fake)
        mode = path.parent.name
        assert (synthetic, features) == {"A":(732,0), "B":(0,323), "C":(0,459)}[mode]
        return files

    x, y = normalized(a/"python.pb"), normalized(other/"python.pb")
    assert list(x) == list(y)
    for name in x:
        assert x[name] == y[name], (other.name, name, "unexpected descriptor change")
    print("Normalized descriptor comparison A /", other.name, "OK")


def verify(dest):
    from google.protobuf import message_factory
    from google.protobuf.internal import api_implementation
    assert api_implementation.Type() == "upb"
    sys.path.insert(0, str(dest/"python"))
    import nas_rc1_pb2 as lib
    from core import options_pb2 as core
    import nas_5gmm_pb2 as mm
    import nas_5gmm_ies_pb2 as ies
    import nas_5gsm_ies_pb2 as sm
    mode = dest.name
    files = read(dest / "python.pb")
    check.generated(dest, files, lib)
    canonical = files["nas_rules.proto"].options.Extensions[lib.MODULE].rules
    assert len(canonical) == 833
    roots = sorted((dest / "profiles").glob("*.pb"))
    assert len(roots) == 58
    for path in roots:
        entry = read(path)
        profile, = [f.options.Extensions[core.PROFILE] for f in entry.values()
                    if f.options.HasExtension(core.PROFILE)]
        assert profile.VERSION == "RC1" and profile.RESTRICTED
        assert profile.ROOT == ".ca.protocol.nas.v1." + path.stem
        assert all(f == files[name] for name,f in entry.items())
        check.closed(list(entry.values()), lib, canonical)
    print(mode, "58 isolated roots, 833 rules, 489 targets, 784 references, 205 layouts each")
    pool = mm.DESCRIPTOR.pool
    if "--raw" in sys.argv:
        probe = HERE / "target/debug/probe"
        rows = subprocess.check_output([probe, "nas", dest/"python.pb"], text=True).splitlines()
        expected = []
        for f in files.values():
            if f.package != "ca.protocol.nas.v1":
                continue
            for m in f.message_type:
                desc = pool.FindMessageTypeByName(f.package + "." + m.name)
                for field in m.field:
                    d = desc.fields_by_number[field.number]
                    arm = d.containing_oneof is not None and not field.proto3_optional
                    primary = sum(field.options.HasExtension(getattr(lib, n)) for n in PRESENCE)
                    sends = len(field.options.Extensions[lib.SEND])
                    expected.append(f"{m.name} {field.number} {int(d.has_presence)} {int(arm)} {primary} {sends}")
        assert rows == expected and len(rows) == 1930
        print(mode, "Rust / Python matched all 1930 fields including presence, arms and option counts")
    changes = json.loads((dest.parent/"promoted.json").read_text())
    for owner, tag, member, _ in changes:
        desc = pool.FindMessageTypeByName("ca.protocol.nas.v1." + owner)
        d = desc.fields_by_number[tag]
        assert d.name == member and d.has_presence == (mode == "C")
        cls = message_factory.GetMessageClass(desc)
        obj = cls()
        setattr(obj, member, d.default_value)
        raw = obj.SerializeToString()
        assert bool(raw) == (mode == "C"), (owner, member)
        again = cls.FromString(raw)
        if mode == "C":
            assert again.HasField(member) and not cls().HasField(member)
            assert getattr(again, member) == d.default_value
            again.ClearField(member)
        assert again == cls()
    p = mm.RegistrationRequest()
    field = "non_current_native_nas_key_set_identifier"
    getattr(p, field).SetInParent()
    assert p.SerializeToString() == bytes([106, 0])
    p.ClearField(field)
    assert not p.HasField(field)
    for cls, name, value in [(ies.FiveGmmCapability, "five_gs_rvcc", False),
                             (sm.IntegrityProtectionMaximumDataRate, "uplink", 0),
                             (sm.IntegrityProtectionMaximumDataRate, "uplink", 254)]:
        obj = cls()
        assert not obj.HasField(name)
        setattr(obj, name, value)
        q = cls.FromString(obj.SerializeToString())
        assert q.HasField(name) and getattr(q, name) == value
    print(mode, len(changes), "default pairs", "distinguished" if mode == "C" else "collapsed",
          "plus tag 13, O=false, M=0 and unknown enum OK")


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("requires assertions")
    if sys.argv[1] == "verify":
        verify(Path(sys.argv[2]))
    else:
        build(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), "--grpc" in sys.argv)
