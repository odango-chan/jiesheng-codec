"""Phase 3 descriptor probes. Run one snapshot per process. No Codec runtime."""
import csv
import json
import subprocess
import sys
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory

import grpc_tools
import google.protobuf
from google.protobuf import descriptor_pb2 as pb
from google.protobuf.unknown_fields import UnknownFieldSet
from grpc_tools import protoc

ROOT = Path(__file__).resolve().parents[3]
OPTIONS = "nascodec/v1/nas_options.proto"
PINS = {"NAS": ("2.4.0", 8, 833), "NEWNAS": ("2.2.0", 6, 496)}


def digest(data):
    return sha256(data).hexdigest()


def check_missing_import(args, dest):
    # A different failure must not satisfy this negative control.
    probe = subprocess.run([sys.executable, "-m", "grpc_tools.protoc", *args[1:]],
                           capture_output=True, text=True)
    lines = [l.split("nas_newnas.proto:")[-1] for l in probe.stderr.splitlines() if l]
    assert probe.returncode and not dest.exists() and lines == [
        f'{n}:3: "ExtendedProtocolDiscriminator" is not defined.' for n in (56, 185)
    ], (probe.returncode, lines)
    print("Upstream missing-import control rejected", *lines)


def build(which, out):
    base = ROOT / "tests/fixtures/upstream" / which
    src = base / "schema"
    inputs = [OPTIONS, *sorted(p.name for p in src.glob("*.proto"))]
    path = out / "schema.pb"
    pins = json.loads(Path(__file__).with_name("pins.json").read_text())[which]
    assert set(inputs) == pins.keys()
    for name in inputs:
        data = ((base if name == OPTIONS else src) / name).read_bytes()
        assert digest(data) == pins[name], name
        print("source", which, name, digest(data))
    args = ["protoc", "-I" + str(base), "-I" + str(src),
            "-I" + str(Path(grpc_tools.__file__).parent / "_proto"),
            "--include_imports", "--descriptor_set_out=" + str(path),
            "--python_out=" + str(out), *inputs]
    if which == "NEWNAS":
        # Rebuild the exact pre-repair input for the negative control only.
        control = out / "original"
        control.mkdir()
        for name in ("nas_5gmm_common.proto", "nas_rules.proto", "nas_newnas.proto"):
            data = (src / name).read_bytes()
            if name == "nas_newnas.proto":
                data = data.replace(b'import "nas_5gsm_common.proto";\n', b'')
                assert digest(data) == "853bd8151756788a62f3f2a65cede13255df9831534fdbbddd96eb4f2f2440d1"
            (control / name).write_bytes(data)
        negative = [arg for arg in args if arg != "nas_5gsm_common.proto"]
        negative[2] = "-I" + str(control)
        check_missing_import(negative, path)
    if protoc.main(args):
        raise ValueError("descriptor generation failed")
    blob = path.read_bytes()
    print("FDS", which, digest(blob), "protobuf", google.protobuf.__version__)
    files = pb.FileDescriptorSet.FromString(blob).file
    assert sorted(f.name for f in files) == sorted(inputs + ["google/protobuf/descriptor.proto"])
    return blob


def hosts(blob):
    def walk(m, prefix):
        key = prefix + "." + m.name
        yield key, m.options
        for f in m.field:
            yield key + "." + f.name, f.options
        for child in m.nested_type:
            yield from walk(child, key)
    for f in pb.FileDescriptorSet.FromString(blob).file:
        if f.name in (OPTIONS, "google/protobuf/descriptor.proto"):
            continue
        yield f.name, f.options
        for m in f.message_type:
            yield from walk(m, f.name)


def raw_extensions(blob):
    # No schema extensions are registered yet. Check each occurrence and payload.
    found = {}
    for path, options in hosts(blob):
        raw = [(x.field_number, x.wire_type, x.data) for x in UnknownFieldSet(options)]
        if not raw:
            continue
        assert all(t == 2 and 52210 <= n <= 52215 for n, t, _ in raw)
        assert path not in found
        found[path] = raw
    return found


def preservation(blob, out):
    before = raw_extensions(blob)
    blind = pb.FileDescriptorSet.FromString(blob)
    saved = blind.SerializeToString()
    assert before and raw_extensions(saved) == before
    blind.DiscardUnknownFields()
    assert not raw_extensions(blind.SerializeToString())
    sys.path.insert(0, str(out))
    from nascodec.v1 import nas_options_pb2 as opt
    restored = {}
    for path, options in hosts(saved):
        assert not list(UnknownFieldSet(options))
        known = [(f.number, 2, v.SerializeToString()) for f, v in options.ListFields()
                 if f.is_extension]
        if known:
            restored[path] = sorted(known)
    assert restored == {p: sorted(items) for p, items in before.items()}
    # A future length-delimited field extension with non-text payload.
    marker = b"\xfa\xb5\x19\x04\x00\xff\x80\x01"  # 52063, wire type 2
    sample = next(o for _, o in hosts(saved) if isinstance(o, pb.FieldOptions)
                  and o.HasExtension(opt.nas))
    test = pb.FieldOptions.FromString(sample.SerializeToString() + marker)
    assert test.ListFields() == sample.ListFields()
    unknown, = UnknownFieldSet(test)
    assert unknown.field_number == 52063 and unknown.data == marker[-4:]
    assert test.SerializeToString().endswith(marker)
    # Closed witness vocabulary. Refuse unclassified options before projection.
    def classified(host):
        return not list(UnknownFieldSet(host)) and not host.uninterpreted_option
    assert classified(sample) and not classified(test)
    print("retained", len(before), "hosts", sum(map(len, before.values())),
          "extensions; discard loss and hidden future field observed")
    return opt, before


def table(stem):
    with (ROOT / "docs/engineering/profiles/nas" / ("schema-" + stem + "-v8.csv")).open(
            encoding="utf-8-sig", newline="") as src:
        return list(csv.DictReader(src))


def verify_nas(files, rules, opt):
    inventory = table("rules")
    assert len(inventory) == len(rules) and {r["rule_id"] for r in inventory} == rules.keys()
    for row in inventory:
        rule = rules[row["rule_id"]]
        for attr in ("kind", "readiness"):
            enum = rule.DESCRIPTOR.fields_by_name[attr].enum_type
            label = enum.values_by_number[getattr(rule, attr)].name
            assert label == "NAS_RULE_" + attr.upper() + "_" + row[attr], (rule.id, label, row[attr])
    # The survey keys use the original logical path, independent of the checkout location.
    roots = {(m.name + "." + f.name, str(f.number), "examples/NAS/schema/" + file.name):
             f.options.Extensions[opt.nas]
             for file in files.values() for m in file.message_type
             if m.options.HasExtension(opt.nas_message) or m.options.HasExtension(opt.nas_envelope)
             for f in m.field}
    rows = table("fields")
    keys = {(r["field_path"], r["field_number"], r["source"]) for r in rows}
    assert len(keys) == len(rows) == 669 and keys <= roots.keys(), sorted(keys - roots.keys())[:3]
    conflicts = set()
    for r in rows:
        p = r["field_path"]
        m = roots[p, r["field_number"], r["source"]]
        fmt = r["frame"].rsplit("-", 1)[0].replace("-", "_")
        assert m.DESCRIPTOR.fields_by_name["format"].enum_type.values_by_number[m.format].name == "NAS_IE_FORMAT_" + fmt, p
        assert m.presence == {"M": 1, "O": 2, "C": 3}[r["presence"]], p
        assert m.encoding_order == int(r["encoding_order"]), p
        assert m.condition_rule_id == r["condition"], p
        if r["iei_decimal"]:
            assert m.iei == int(r["iei_decimal"]) and m.iei_width_bits == int(r["iei_bits"]), p
        if fmt in ("LV", "LV_E", "TLV", "TLV_E"):
            width = 2 if fmt.endswith("_E") else 1
            assert m.length_indicator == (opt.NAS_LENGTH_INDICATOR_TWO_OCTETS if width == 2
                                          else opt.NAS_LENGTH_INDICATOR_ONE_OCTET), p
            cap = 256 ** width - 1
            assert cap == int(r["length_capacity"]), p
            if m.value_max_octets > cap:
                conflicts.add(p)
    assert conflicts == {r["field_path"] for r in rows if "PREFIX_CAPACITY" in r["review"]}
    assert len(conflicts) == 4
    print("v8 row metadata and prefix overflow sites", sorted(conflicts))
    extra, = roots.keys() - keys
    assert extra == ("PduSessionModificationRequest.unknown_information_elements", "100",
                     "examples/NAS/schema/nas_5gsm.proto")
    print("v8 bidirectional identity", len(keys), "table rows", len(rules), "rules; outside table", extra)
    abba = next(v for k, v in roots.items() if k[0] == "AuthenticationRequest.abba")
    assert (abba.format, abba.value_min_octets, abba.value_max_octets) == (opt.NAS_IE_FORMAT_LV, 2, 255)
    relay = next(v for k, v in roots.items() if k[0] == "RelayKeyRequest.relay_key_request_parameters")
    assert (relay.format, relay.value_min_octets, relay.value_max_octets) == (opt.NAS_IE_FORMAT_LV, 21, 65536)

    def lv_end(view, start, stop, lo, hi):
        if not 0 <= start < stop <= len(view):
            return None
        count = view[start]
        end = start + 1 + count
        return end if lo <= count <= hi and end <= stop else None

    for m, lo in [(abba, 2), (relay, 21)]:
        # Structural LV witness. Compare a declared limit with physical capacity.
        hi = min(255, m.value_max_octets)
        for n, ok in [(lo - 1, False), (lo, True), (255, True), (256, False)]:
            assert (m.value_min_octets <= n <= hi) == ok
        for n in (lo, hi):
            data = bytes([0, n]) + bytes(n) + b"\x21"
            assert lv_end(data, 1, n + 2, lo, hi) == n + 2
            assert lv_end(data, 1, n + 1, lo, hi) is None
            assert lv_end(data, 1, len(data), lo, hi) == n + 2
        assert lv_end(bytes([lo - 1]) + bytes(lo), 0, lo + 1, lo, hi) is None
    print("LV structural limits checked; no protocol domain inference")


def newnas_reverse(file, fields, opt):
    # Independent v0.5 tables 1–4. Binding by direction matters for IEI 0x10.
    types = {m.name: m for m in file.message_type}
    header = ("extended_protocol_discriminator", "security_header_octet", "message_type", "message_id")
    expected = {
        "NewNasUlCooperation": header + ("ue_capability", "os_type", "ap_container"),
        "NewNasDlCooperation": header + ("network_capability", "ap_container"),
        "NewNasUeCapability": ("value",), "NewNasNetworkCapability": ("value",),
        "NewNasOsTypeIndication": ("value",), "NewNasApContainer": ("entries",),
        "NewNasApContainerEntry": ("entry_type", "entry_length", "intent", "dialog", "service", "error"),
        "NewNasApContainerEntryBody": ("pti", "payload_id", "flags", "fragment_offset", "payload"),
    }
    assert types.keys() == expected.keys()
    for owner, keys in expected.items():
        assert [f.name for f in types[owner].field] == list(keys)
        for i, leaf in enumerate(keys, 1):
            assert fields[owner+"."+leaf].encoding_order == i
    for suffix, positions in [("Entry", [1, 3]), ("EntryBody", [1, 2, 4, 5])]:
        owner = "NewNasApContainer"+suffix
        assert [fields[owner+"."+leaf].bit_octet for leaf in expected[owner][:len(positions)]] == positions

    def bounded(wire, stop):
        end = 2+wire[1]
        return wire[2:end] if end <= stop else None

    mids, = [e for e in file.enum_type if e.name == "NewNasMessageId"]
    ids = {v.number for v in mids.value if not v.name.endswith("_UNSPECIFIED")}
    assert ids == {1, 2}
    for direction, slots in {
            "Ul": [("UeCapability", 16, 255), ("OsTypeIndication", 24, 1), ("ApContainer", 113, None)],
            "Dl": [("NetworkCapability", 16, 255), ("ApContainer", 113, None)]}.items():
        owner = "NewNas"+direction+"Cooperation"
        directory = {}
        # An unrecognized ID with no optional IEs vacuously satisfies the
        # field implications. A separate dispatch check is necessary.
        mid = fields[owner+".message_id"]
        assert (mid.value_min, mid.value_max) == (0, 255)
        assert len(set(range(mid.value_min, mid.value_max+1))-ids) == 254
        for f, (target, tag, hi) in zip(types[owner].field[4:], slots, strict=True):
            use = fields[owner+"."+f.name]
            assert f.type_name == "."+file.package+".NewNas"+target
            assert use.iei == tag and use.iei_width_bits == 8
            assert use.repetition == opt.NAS_IE_REPETITION_NOT_REPEATED
            directory[tag] = use.encoding_order
            if hi is None:
                continue
            assert (use.format, use.length_indicator) == (opt.NAS_IE_FORMAT_TLV, 1)
            name = "NewNas"+target
            ie = types[name].options.Extensions[opt.nas_ie]
            value = fields[name+".value"]
            layers = [use, ie, value]
            assert [(x.value_min_octets, x.value_max_octets) for x in layers] == [(1, 1)]*3
            assert value.bit_width == 8 and types[name].field[0].type == types[name].field[0].TYPE_BYTES
            # SourceContract witness only: retain opaque bytes, replace the fixed
            # V bit slice with the extent from this TLV. No edits to v6 options.
            lost = set()
            for n in range(257):
                protocol = 1 <= n <= hi
                snapshot = all(x.value_min_octets <= n <= x.value_max_octets for x in layers)
                if protocol != snapshot:
                    lost.add(n)
                if not protocol:
                    continue
                body = bytes(range(n))
                wire = bytes((tag, n))+body+bytes([255])
                assert bounded(wire, len(wire)) == body and wire[2+n:] == bytes([255])
                assert bounded(wire, 1+n) is None
            assert lost == set(range(2, hi+1))
        # §3.4: an occurrence directory alone does not settle receiver policy.
        def disposition(tags):
            if len(tags) != len(set(tags)):
                return "DUPLICATE"
            if any(t not in directory for t in tags) or tags != sorted(tags, key=directory.get):
                return "UNRESOLVED"
            return "ORDERED"

        for tag in directory:
            assert disposition([tag, tag]) == "DUPLICATE"
        assert disposition([0x7f]) == "UNRESOLVED"
        if direction == "Ul":
            assert disposition([16, 24]) == "ORDERED" and disposition([24, 16]) == "UNRESOLVED"
    print("NewNAS v0.5: 28 field coordinates, five duplicate controls, 2 x 254 capability lengths missing in v6")


def verify_new(files, rules, opt):
    file = files["nas_newnas.proto"]
    assert "nas_5gsm_common.proto" in file.dependency
    common = files["nas_5gsm_common.proto"]
    assert common.options.Extensions[opt.nas_file].schema_version == "2.2.0"
    epd, = [e for e in common.enum_type if e.name == "ExtendedProtocolDiscriminator"]
    assert [v.number for v in epd.value] == [0, 46, 126]
    for name in ("NewNasUlCooperation", "NewNasDlCooperation"):
        owner, = [m for m in file.message_type if m.name == name]
        assert owner.field[0].type_name == "." + common.package + "." + epd.name
    import nas_newnas_pb2 as module
    for cls in (module.NewNasUlCooperation, module.NewNasDlCooperation):
        msg = cls(extended_protocol_discriminator=126)
        assert cls.FromString(msg.SerializeToString()) == msg
    print("Real v6 direct import and both generated EPD fields OK")
    fields = {m.name + "." + f.name: f.options.Extensions[opt.nas]
              for m in file.message_type for f in m.field}
    assert len(fields) == 28 and all(m.format for m in fields.values())
    newnas_reverse(file, fields, opt)
    assert fields["NewNasApContainer.entries"].repetition == opt.NAS_IE_REPETITION_REPEATED_REQUIRED
    for name in ("UeCapability", "OsTypeIndication", "NetworkCapability"):
        value = fields["NewNas" + name + ".value"]
        assert value.value_min_octets == value.value_max_octets == 1
    uses = [(p, m.condition_rule_id) for p, m in fields.items() if m.condition_rule_id]
    assert len(uses) == 5
    seen = set()
    for p, rid in uses:
        owner, leaf = p.split(".")
        b, = [x for x in rules[rid].condition.bindings if x.field.field == leaf and
              x.field.message == file.package + "." + owner]
        op = b.expression.operand
        assert op.field.message == b.field.message and op.field.field == "message_id"
        assert op.operator == opt.NAS_CONDITION_OPERATOR_EQUALS and b.scope == opt.NAS_CONDITION_SCOPE_BOTH
        assert list(op.integer_values) == [2 if leaf == "ap_container" else 1]
        assert fields[p].presence == opt.NAS_IE_PRESENCE_OPTIONAL
        seen.add(rid)
    ie, = [m for m in file.message_type if m.name == "NewNasApContainer"]
    layout = ie.options.Extensions[opt.nas_ie].value_layout_rule_id
    step = rules[layout].element_layout.steps[0]
    entry = fields["NewNasApContainer.entries"].element_layout_rule_id
    assert step.element_layout_rule_id == entry and step.termination == opt.NAS_LAYOUT_TERMINATION_CONTAINER_END
    length = fields["NewNasApContainerEntry.entry_length"].length_derivation_rule_id
    assert rules[entry].element_layout.steps[1].length_derivation_rule_id == length
    assert rules[length].length_derivation.default_measure == opt.NAS_LENGTH_MEASURE_FOLLOWING_OCTETS_IN_ELEMENT
    payload = fields["NewNasApContainerEntryBody.payload"].delegation_rule_id
    assert rules[payload].delegated.boundary == opt.NAS_DELEGATION_BOUNDARY_ENCLOSING_REMAINING
    assert rules[payload].delegated.boundary_known
    seen.update((layout, entry, length, payload))
    assert len(seen) == 8 and seen == {r for r in rules if r.startswith("R-NEWNAS-")}
    # Project only the bounded layout. This is a size witness, not a decoder.
    for owner, code in [("NewNasUlCooperation", 225), ("NewNasDlCooperation", 226)]:
        prefix = [fields[owner + "." + k] for k in ("extended_protocol_discriminator",
                  "security_header_octet", "message_type", "message_id")]
        assert [x.bit_width for x in prefix] == [8] * 4
        assert [(x.value_min, x.value_max) for x in prefix] == [(126, 126), (0, 0), (code, code), (0, 255)]
        ap = fields[owner + ".ap_container"]
        assert (ap.iei, ap.format, ap.length_indicator) == (
            0x71, opt.NAS_IE_FORMAT_TLV_E, opt.NAS_LENGTH_INDICATOR_TWO_OCTETS)
    prefix = "NewNasApContainerEntry."
    hdr = [fields[prefix + k].bit_width for k in ("entry_type", "entry_length")]
    body = [fields["NewNasApContainerEntryBody." + k].bit_width
            for k in ("pti", "payload_id", "flags", "fragment_offset")]
    assert hdr == [16, 16] and body == [8, 16, 8, 16]
    arms = {k: fields[prefix + k] for k in ("intent", "dialog", "service", "error")}
    assert all(m.discriminator_source_field == "entry_type" and
               m.discriminator_source_kind == opt.NAS_DISCRIMINATOR_SOURCE_KIND_SIBLING_FIELD
               for m in arms.values())
    assert [m.discriminator for m in arms.values()] == [256, 512, 768, 4096]
    selector = {m.discriminator: k for k, m in arms.items()}
    header, floor = sum(hdr) // 8, sum(body) // 8

    def project(size, entries):
        if not entries or not 0 <= size <= 65535:
            return None
        start, spans = 0, []
        for key, length in entries:
            end = start + header + length
            if key not in selector or length < floor or end > size:
                return None
            spans.append((selector[key], start + header + floor, end))
            start = end
        return spans if start == size else None

    for key, arm in selector.items():
        assert project(10, [(key, 6)]) == [(arm, 10, 10)]
        assert project(21, [(key, 6), (key, 7)]) == [(arm, 10, 10), (arm, 20, 21)]
        assert project(11, [(key, 7)]) == [(arm, 10, 11)]
        assert project(9, [(key, 5)]) is None
        assert project(10, [(key, 7)]) is None
        assert project(12, [(key, 7)]) is None
        assert project(65535, [(key, 65531)]) == [(arm, 10, 65535)]
        assert project(65536, [(key, 65532)]) is None
    assert project(23, [(256, 7), (512, 8)]) == [("intent", 10, 11), ("dialog", 21, 23)]
    assert project(22, [(256, 7), (512, 8)]) is None
    # NewNAS v0.5 §5.3 class recognition is distinct from subtype permission.
    # Keep the original four exact arms as the control. Preserve both octets.
    classes = {1: "intent", 2: "dialog", 3: "service"}
    classified = {k: classes[k >> 8] for k in range(65536) if k >> 8 in classes}
    classified[0x1000] = "error"
    assert all(classified[k] == arm for k, arm in selector.items())
    missing = classified.keys() - selector.keys()
    assert len(missing) == 765 and 0x0102 in missing and 0x1001 not in classified
    for k in missing:
        assert project(11, [(k, 7)]) is None
        # Retain the low byte even when dispatch uses only the class.
        raw = k.to_bytes(2, "big")
        assert classes[raw[0]] == classified[k] and raw[1] != 0
        assert int.from_bytes(raw, "big") == k
    import nas_newnas_pb2 as pb
    for k in (0x0102, 0x02ff, 0x0301):
        obj = pb.NewNasApContainerEntry(entry_type=k)
        restored = type(obj).FromString(obj.SerializeToString())
        assert restored.entry_type == k and k not in selector
    assert len(classified) == 769 and len(selector) == 4
    print("v0.5 class projection: 4 exact v6 bindings, 765 nonzero low-byte cases outside exact arms")
    print("v6 AP structural projections: 4 arms, empty payload and successor, exact end, short, tail, sibling, capacity")
    print("v6 NewNAS", len(fields), "fields", len(uses), "guard targets", len(seen), "rules")


def run(which, out):
    blob = build(which, out)
    import source_spans
    opt, before = preservation(blob, out)
    files = {f.name: f for f in pb.FileDescriptorSet.FromString(blob).file}
    reg = files["nas_rules.proto"].options.Extensions[opt.nas_file]
    assert (reg.schema_version, reg.rules_registry_version, len(reg.rules)) == PINS[which]
    rules = {r.id: r for r in reg.rules}
    assert len(rules) == len(reg.rules) and "" not in rules
    print("registry option", digest(reg.SerializeToString()))
    evidence = source_spans.audit(which, blob, opt, reg, before)
    (verify_nas if which == "NAS" else verify_new)(files, rules, opt)
    if which == "NEWNAS":
        import newnas_profile
        newnas_profile.build(out)
    source_spans.publish(which, blob, evidence)


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("checks require assertions")
    with TemporaryDirectory() as tmp:
        run(sys.argv[1], Path(tmp))
