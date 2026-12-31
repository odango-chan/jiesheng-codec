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


# Reviewed independently from #28 identities, the original 638-key delta at
# 958c2275 and its 53 held roles. These pins describe this candidate only.
# Do not refresh them from promoted.json. Reconcile changed identities first.
PRIOR_KEYS = "1550348078155a4b57dfe07fd03892b7ee5d292da280a59e4acb3329de49a1a7"
REVIEWED_ROLES = "44034e1be3169af65b21223f4620dcf07cde723a631e1870779be1c03e555d32"
C_KEYS = "e2a6738e3ac85d840b646be76a69035198580d84a1714966588b896534f4be3b"


def digest(rows):
    lines = sorted(",".join(map(str, row)) + "\n" for row in rows)
    return sha256("".join(lines).encode("ascii")).hexdigest()


def reviewed_keys(changed, held):
    prior = set(changed) - held.keys()
    return (len(changed) == len(set(changed)) == 691 and len(held) == 53
            and held.keys() <= set(changed)
            and digest(prior) == PRIOR_KEYS and digest(changed) == C_KEYS
            and digest((*k, v) for k, v in held.items()) == REVIEWED_ROLES)


def policy(home):
    """The historical hold list classifies evidence. It no longer suppresses presence."""
    sys.path.insert(0, str(home / "python"))
    import nas_rc1_pb2 as nas
    with (HERE / "exceptions.csv").open(encoding="utf8") as f:
        held = {}
        for r in csv.DictReader(f):
            key = (r["owner"], int(r["tag"]), r["name"], r["type"])
            assert key not in held, key
            held[key] = r["role"]
        exceptions = held.copy()
    with LEDGER.open(encoding="utf8") as f:
        records = list(csv.DictReader(f))
        baseline = {(r["type"], int(r["tag"]), r["field"], r["declared_type"]): r
                    for r in records}
        assert len(baseline) == len(records)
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
                        changed.append(full)
                fields[(file.name, *key)] = role
                roles[role] += 1
    assert not baseline and not exceptions
    assert roles == dict(explicit=316, metadata=103, storage=7, header=198,
                         assertion=98, measure=1, fixed=5, selector=17, indicator=30, promote=638), roles
    assert reviewed_keys(changed, held)
    # Same owner, type and expansion multiplicity. Only #2 has a wrapper.
    wrong = held.copy()
    wrong["Non3gppDelayBudgetEntry", 3, "qfi_present", "bool"] = wrong.pop(
        ("Non3gppDelayBudgetEntry", 2, "packet_filter_present", "bool"))
    assert not reviewed_keys(changed, wrong)
    prior = set(changed) - held.keys()
    assert len({k[0] for k in prior}) == 306
    assert Counter(t if t in ("bool","uint32","uint64","string","bytes") else "enum"
                   for _,_,_,t in prior) == dict(bool=209,uint32=192,uint64=4,string=1,bytes=150,enum=82)
    by_owner = Counter(row[0] for row in prior)

    def positions(name):
        return by_owner[name] + sum(positions(child) for child in edges.get(name, ()))

    messages = [p.stem for p in (home / "src/entry").glob("*.proto")]
    standalone = ["UeParametersUpdateTransparentContainer", "EcsAddress",
                  "IntraN1ModeNasTransparentContainer", "N1ModeToS1ModeNasTransparentContainer",
                  "S1ModeToN1ModeNasTransparentContainer", "TimeDuration"]
    assert (sum(map(positions, messages)), sum(map(positions, standalone))) == (2845, 47)
    by_owner = Counter(row[0] for row in changed)
    assert len(by_owner) == 323
    assert (sum(map(positions, messages)), sum(map(positions, standalone))) == (3024, 50)
    print("1930 identities, original 638 + reviewed 53, swap rejected, C: 323 owners, 3024 + 50 positions", roles)
    return fields, sorted(changed)


def rewrite(source, name, fields, mode):
    # This transform only targets the exact RC1 layout and is checked against
    # its compiled descriptors below. It is not a general .proto parser.
    content = source.read_text(encoding="utf8")
    content = content.replace('syntax = "proto3";', 'edition = "2023";', 1)
    # Update the inherited prose at the same time as the source notation.
    content = content.replace("""  // for a given type of identity. Every field whose wire value can be a legal
  // zero is proto3 optional so that wire presence survives in the ProtoBuf
  // message: a decoded zero must not be mistaken for an absent field. The
  // fixed value 30 of guti_or_stmsi_fixed_bits is never zero, so that field
  // keeps implicit presence.""", """  // for a given type of identity. Preserve presence even for the constant
  // 30. An omitted guarded field and a supplied invalid zero are distinct.""" if mode == "C" else
                              """  // for a given type of identity. The equivalence control keeps tag 2
  // implicit. Omission and an invalid zero still collapse in this class.""")
    content = content.replace("proto3 open enums", "Open enums").replace(
        "proto3 requires the first", "an open enum requires the first")
    edits = {}
    for (file, owner, tag, member), role in fields.items():
        if file != name:
            continue
        if mode == "B" and role == "explicit":
            edits[owner, member, tag] = "EXPLICIT"
        if mode == "C" and role in ("header", "assertion", "storage", "metadata"):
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
    # Reference the unmodified proto3 descriptor, before normalization.
    baseline = {}
    for f in read(home / "python.pb").values():
        if f.name.startswith("google/"):
            continue
        assert f.syntax == "proto3"
        for m in f.message_type:
            for d in m.field:
                key = f"{f.package}.{m.name}#{d.number}"
                assert key not in baseline
                selected = d.HasField("oneof_index")
                arm = m.oneof_decl[d.oneof_index].name if selected and not d.proto3_optional else None
                present = d.label != d.LABEL_REPEATED and (selected or d.type == d.TYPE_MESSAGE)
                baseline[key] = [d.name, present, arm]
    expected = {k: v.copy() for k, v in baseline.items()}
    for owner, number, member, _ in changed:
        row = expected[f"ca.protocol.nas.v1.{owner}#{number}"]
        assert row == [member, False, None]
        row[1] = True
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
        actual = json.loads((dest / "effective.json").read_text())
        wanted = expected if mode == "C" else baseline
        assert actual == wanted, (mode, [k for k in wanted if actual.get(k) != wanted[k]][:5])
        if mode == "C":
            # Negative control for an extra change outside the approved delta.
            bad = actual.copy()
            key = "ca.protocol.nas.v1.AuthenticationRequest#1"
            assert not bad[key][1]
            bad[key] = [bad[key][0], True, None]
            assert bad != wanted
        print(mode, "effective presence and real group names match at", len(actual), "business + support fields")
        if not grpc:
            again = dest / "again"
            again.mkdir()
            compile_pb(src, again / "python.pb", names,
                       ["--python_out=" + str(again), "--pyi_out=" + str(again)], False)
            assert (dest / "python.pb").read_bytes() == (again / "python.pb").read_bytes()
            for file in py.rglob("*_pb2.py*"):
                assert file.read_bytes() == (again / file.relative_to(py)).read_bytes()
            for name in names:
                if name.startswith("entry/"):
                    filename = Path(name).stem + ".pb"
                    compile_pb(src, again / filename, [name], [], False)
                    assert (dest / "profiles" / filename).read_bytes() == (again / filename).read_bytes()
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
        assert (synthetic, features) == {"A":(732,0), "B":(0,323), "C":(0,406)}[mode]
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
    observed = {}
    for f in files.values():
        if f.name.startswith("google/"):
            continue
        for m in f.message_type:
            desc = pool.FindMessageTypeByName(f.package + "." + m.name)
            for d in m.field:
                live = desc.fields_by_number[d.number]
                group = live.containing_oneof
                arm = group.name if group is not None and not d.proto3_optional else None
                key = f"{desc.full_name}#{d.number}"
                assert key not in observed
                observed[key] = [live.name, live.has_presence, arm]
    (dest / "effective.json").write_text(json.dumps(observed, sort_keys=True, indent=1) + "\n")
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
    # Observation witnesses only. No Encode errors or inferred values are
    # produced by these generated classes.
    def observe(obj, member, value):
        if value is not None:
            setattr(obj, member, value)
        return type(obj).FromString(obj.SerializeToString())

    for identity_type in (2, 4, 1):
        name = "guti_or_stmsi_fixed_bits"
        cases = [observe(ies.FiveGsMobileIdentity(type_of_identity=identity_type), name, n)
                 for n in (None, 0, 30, 31)]
        assert len({obj.SerializeToString() for obj in cases}) == (4 if mode == "C" else 3)
        if mode == "C":
            assert [o.HasField(name) for o in cases] == [False, True, True, True]
    for flag in (None, False, True):
        obj = observe(sm.ExtendedVlanPcpDeiComponent(pcp=0), "pcp_present", flag)
        if mode == "C":
            assert obj.HasField("pcp") and obj.pcp == 0
            assert obj.HasField("pcp_present") == (flag is not None)
            assert obj.pcp_present == bool(flag)
            if flag is False:
                obj.ClearField("pcp_present")
                assert not obj.HasField("pcp_present") and obj.HasField("pcp")
                assert obj.pcp_present is False
        ipv6 = sm.Ipv6ConnectionInformation()
        ipv6.ipv6_prefix.SetInParent()
        seen = observe(ipv6, "ipv6_prefix_present", flag)
        assert seen.WhichOneof("ipv6_address_or_prefix") == "ipv6_prefix"
        if mode == "C":
            assert seen.HasField("ipv6_prefix_present") == (flag is not None)
            assert seen.ipv6_prefix_present == bool(flag)
    print(mode, "identity 3 x 4 and VLAN / IPv6 flag observations OK")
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
