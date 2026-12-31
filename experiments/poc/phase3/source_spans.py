"""A5 finite probes for the pinned v8 and v6 FDS. No production parser."""
from collections import Counter
from hashlib import sha256
from pathlib import Path
from importlib.metadata import version
import json
import os

from google.protobuf import descriptor_pb2 as pb
from google.protobuf.descriptor import FieldDescriptor as F

# Independent of the observed digest. Keep the two descriptor pools separate.
FIXED = {
    "NAS": ("4f03e8cc7839a8f3a3cc18b3a1e3be673a5ae3148ffc6942fbc16ae0d18fb6c3",
            "d309af80ece750aa70441c55b9a03b050d98f247ed7936203025766caa06699a", 2346, 2410),
    "NEWNAS": ("29131f6a117f0821343d1287800e99e201964328c32f39e29bc46edb75d0985a",
               "20d19036a647194d869f389f457012153315a22d8e9027d86b331c34fa49c85c", 38, 38),
}


def varint(buf, start, stop):
    x = 0
    for shift in range(0, 70, 7):
        if start == stop:
            raise ValueError("short varint")
        b = buf[start]
        start += 1
        if shift == 63 and b > 1:
            break
        x |= (b & 127) << shift
        if b < 128:
            return x, start
    raise ValueError("varint overflow")


def spans(buf, pos, stop):
    while pos < stop:
        begin = pos
        key, pos = varint(buf, pos, stop)
        n, wire = key >> 3, key & 7
        if not 0 < n < 2**29:
            raise ValueError("field number")
        if wire == 2:
            size, pos = varint(buf, pos, stop)
            end = pos + size
        elif wire == 0:
            _, end = varint(buf, pos, stop)
        elif wire in (1, 5):
            end = pos + (8 if wire == 1 else 4)
        else:
            raise ValueError("outside wire subset")
        if end > stop:
            raise ValueError("short value")
        yield n, wire, begin, pos, end
        pos = end


def wire_of(f):
    if f.type in (F.TYPE_FIXED64, F.TYPE_SFIXED64, F.TYPE_DOUBLE):
        return 1
    if f.type in (F.TYPE_BYTES, F.TYPE_STRING, F.TYPE_MESSAGE):
        return 2
    if f.type in (F.TYPE_FIXED32, F.TYPE_SFIXED32, F.TYPE_FLOAT):
        return 5
    return 0


def inspect(buf, desc, start, stop, ext, rule_spans, depth=0):
    # Validate singular occurrences BEFORE reflection can merge them.
    if depth > 96:
        raise ValueError("outside depth subset")
    seen, groups = set(), set()
    for n, wire, begin, value, end in spans(buf, start, stop):
        f = desc.fields_by_number.get(n) or ext.get((desc.full_name, n))
        if f is None or f.name == "uninterpreted_option":
            raise ValueError("unclassified")
        if n in seen and not f.is_repeated:
            raise ValueError("duplicate")
        seen.add(n)
        if f.containing_oneof is not None:
            name = f.containing_oneof.name
            if name in groups:
                raise ValueError("conflicting arms")
            groups.add(name)
        expected = wire_of(f)
        if wire != expected and not (wire == 2 and expected != 2 and f.is_repeated):
            raise ValueError("wire mismatch")
        if f.type == F.TYPE_MESSAGE:
            inspect(buf, f.message_type, value, end, ext, rule_spans, depth+1)
            if desc.name == "NasFileMetadata" and f.name == "rules":
                rule_spans.append([begin, value, end])


def locate(blob, opt):
    ext = {(f.containing_type.full_name, f.number): f
           for f in opt.DESCRIPTOR.extensions_by_name.values()}
    rows, rules = [], []

    def walk(obj, path, start, stop):
        counts = Counter()
        for n, wire, begin, value, end in spans(blob, start, stop):
            field = obj.DESCRIPTOR.fields_by_number.get(n)
            if not field or field.type != F.TYPE_MESSAGE:
                continue
            assert wire == 2
            name = field.name
            idx = counts[n]
            counts[n] += 1
            child = getattr(obj, name)
            if field.is_repeated:
                child = child[idx]
            elif idx:
                raise ValueError("duplicate descriptor member")
            if name == "options":
                inspect(blob, child.DESCRIPTOR, value, end, ext, rules)
                for num, kind, tag, payload, last in spans(blob, value, end):
                    key = child.DESCRIPTOR.full_name, num
                    if key not in ext:
                        continue
                    f = ext[key]
                    assert kind == 2 and not f.is_repeated
                    assert child.HasExtension(f) and child.Extensions[f].SerializeToString() == blob[payload:last]
                    rows.append(dict(path=path, field_number=getattr(obj, "number", None),
                                     option=f.full_name, extendee=key[0], number=num, wire=kind,
                                     span=[tag, payload, last]))
            else:
                suffix = getattr(child, "name", None) or name+"["+str(idx)+"]"
                walk(child, path+"."+suffix if path else suffix, value, end)
    walk(pb.FileDescriptorSet.FromString(blob), "", 0, len(blob))
    return rows, rules, ext


def mutations(blob, rows, ext, opt):
    row = next(r for r in rows if r["number"] == opt.nas.number)
    i, p, j = row["span"]
    assert varint(blob, i, p) == ((opt.nas.number << 3) | 2, i+3)
    x = blob[i:j]
    value = blob[p:j]
    desc = pb.FieldOptions.DESCRIPTOR
    # Duplicate singular message extensions merge in the Python view.
    assert len(pb.FieldOptions.FromString(x+x).ListFields()) == 1
    a = next(item for item in spans(value, 0, len(value))
             if not opt.nas.message_type.fields_by_number[item[0]].is_repeated)
    marker = b"\xfa\xb5\x19\x04\x00\xff\x80\x01"
    cases = [
        (desc, x+x, "duplicate"),
        (desc, x[:-1], "short value"),
        (desc, x+marker, "unclassified"),
        (pb.MessageOptions.DESCRIPTOR, x, "unclassified"),
        (desc, bytes([x[0] ^ 2])+x[1:3]+b"\x00", "wire mismatch"),
        (opt.nas.message_type, value+value[a[2]:a[4]], "duplicate"),
        (opt.nas.message_type, value+marker, "unclassified"),
        (desc, b"\x80", "short varint"),
        (desc, b"\xff"*10, "varint overflow"),
        (desc, b"\x00", "field number"),
        (desc, pb.FieldOptions(uninterpreted_option=[pb.UninterpretedOption()]).SerializeToString(),
         "unclassified"),
    ]
    for host, buf, reason in cases:
        try:
            inspect(buf, host, 0, len(buf), ext, [])
        except ValueError as exc:
            assert str(exc) == reason, (host.name, reason, exc)
        else:
            raise AssertionError(reason)
    return len(cases)


def atomic_snapshot(which, blob, opt, reg):
    """Failure atomicity of a private Python FDS evidence slot, not Load."""
    from google.protobuf.message import DecodeError
    published = None
    target = FIXED[which]
    def attempt(raw):
        nonlocal published
        # ParseFromString can clear the receiver before reporting an error.
        # Stage in fresh storage. Never register these descriptors globally.
        try:
            staged = pb.FileDescriptorSet.FromString(raw)
        except DecodeError:
            return "parse"
        catalog = {f.name:f for f in staged.file}
        if len(catalog) != len(staged.file):
            return "duplicate file"
        if "nas_rules.proto" not in catalog:
            return "absent registry"
        try:
            options, spans_found, _ = locate(raw, opt)
        except ValueError as exc:
            return str(exc)
        metadata = catalog["nas_rules.proto"].options.Extensions[opt.nas_file]
        if sha256(metadata.SerializeToString()).hexdigest() != target[1]:
            return "registry"
        if len(spans_found) != len(reg.rules) or len(options) != target[3]:
            return "inventory"
        if sha256(raw).hexdigest() != target[0]:
            return "snapshot"
        published = (raw, staged, options, spans_found)
        return "ok"

    def modified(kind):
        staged = pb.FileDescriptorSet.FromString(blob)
        index, = [i for i,f in enumerate(staged.file) if f.name == "nas_rules.proto"]
        opts = staged.file[index].options
        if kind == "absent registry":
            del staged.file[index]
        elif kind == "registry":
            opts.Extensions[opt.nas_file].rules[-1].id += "-drift"
        elif kind == "unclassified":
            opts.MergeFromString(b"\xfa\xb5\x19\x04\x00\xff\x80\x01")
        else:
            assert kind == "snapshot"
            # The registry is last in both closures. Keep its lookup intact.
            host = next(f for f in staged.file if f.name != "nas_rules.proto")
            host.name += ".changed"
        return staged.SerializeToString()

    cases = [(blob[:-1],"parse"), (blob+b"\x80","parse"), (blob+blob,"duplicate file")]
    cases.extend((modified(r),r) for r in ("absent registry","unclassified","registry","snapshot"))
    results = Counter()
    for phase in ("cold","replace"):
        old = published
        before = old[1].SerializeToString() if old else None
        for raw,reason in cases:
            actual = attempt(raw)
            assert actual == reason, (actual,reason)
            assert published is old
            if old:
                assert published[1].SerializeToString() == before
            results[phase+"/"+actual] += 1
        assert attempt(blob) == "ok" and published is not old and published[0] == blob
        assert published[1] == pb.FileDescriptorSet.FromString(blob)
    print("Atomic snapshot", which, dict(results), flush=True)
    return results


def audit(which, blob, opt, reg, before):
    fds, registry, hosts, count = FIXED[which]
    assert sha256(blob).hexdigest() == fds
    assert sha256(reg.SerializeToString()).hexdigest() == registry
    rows, slices, ext = locate(blob, opt)
    expected = Counter((path, n, w, raw) for path, parts in before.items() for n, w, raw in parts)
    actual = Counter((r["path"], r["number"], r["wire"], blob[r["span"][1]:r["span"][2]])
                     for r in rows)
    assert actual == expected and (len(before), len(rows)) == (hosts, count)
    rule_rows = {}
    for rule, span in zip(reg.rules, slices, strict=True):
        assert rule.id not in rule_rows and blob[span[1]:span[2]] == rule.SerializeToString()
        rule_rows[rule.id] = span
    controls = mutations(blob, rows, ext, opt)
    print("Phase3 raw", which, hosts, "hosts", count, "option spans", len(slices),
          "rule spans", controls, "negative controls rejected")
    return dict(snapshot=which, fds=fds, registry=registry, schema=reg.schema_version,
                revision=reg.rules_registry_version, options=rows, rules=rule_rows,
                fixture_files=json.loads(Path(__file__).with_name("pins.json").read_text())[which],
                dependencies={x:version(x) for x in ("grpcio-tools", "protobuf")},
                coordinates="schema.pb zero-based [tag start, payload start, exclusive end]",
                negative_controls=controls, scope="fixed FDS only", production_admission=False,
                atomic_slot=atomic_snapshot(which, blob, opt, reg))


def publish(which, blob, evidence):
    if "PHASE3_EVIDENCE" in os.environ:
        dest = Path(os.environ["PHASE3_EVIDENCE"])/which
        dest.mkdir(parents=True, exist_ok=True)
        (dest/"schema.pb").write_bytes(blob)
        (dest/"source-spans.json").write_text(json.dumps(evidence, indent=2)+"\n", encoding="utf-8")
