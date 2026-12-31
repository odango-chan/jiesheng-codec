"""Independent finite A4 checks on compiled NEWNAS candidate declarations."""
from collections import Counter
from pathlib import Path
import sys

from google.protobuf.descriptor_pb2 import FileDescriptorSet

if not __debug__:
    raise RuntimeError("checks require assertions")
folder = Path(sys.argv[1])
sys.path.insert(0, str(folder))
from core import options_pb2 as c
from nascodec.v1 import nas_options_pb2 as v6
import nas_newnas_pb2 as pb


def read(path):
    return {f.name: f for f in FileDescriptorSet.FromString(path.read_bytes()).file}


old = read(folder.parent/"schema.pb")
files = read(folder/"candidate.pb")
assert files.keys() - old.keys() == {"core/options.proto"}
source = "nas_newnas.proto"
assert all(files[k] == v for k, v in old.items() if k != source)
reg = files["nas_rules.proto"].options.Extensions[v6.nas_file]
assert (reg.schema_version, reg.rules_registry_version, len(reg.rules)) == ("2.2.0", 6, 496)
rules = {r.id: r for r in reg.rules}
file = files[source]
profile = file.options.Extensions[c.PROFILE]
types = {m.name: m for m in file.message_type}
entry = types["NewNasApContainerEntry"]
body = types["NewNasApContainerEntryBody"]
arms = {f.number: f.name for f in entry.field[2:]}
assert arms == {3: "intent", 4: "dialog", 5: "service", 6: "error"}
assert profile.RESTRICTED and profile.VERSION == "RC1" and not profile.HasField("ROOT")
assert not any(f.options.HasExtension(c.PROFILE) for k, f in files.items() if k != source)
assert profile.DISPATCH == c.ChoiceOptions(TABLE="plain", KEY=[c.Expr(PEEK=c.Probe(OFFSET=0, WIDTH=32))])
assert entry.oneof_decl[0].options.Extensions[c.CHOICE] == c.ChoiceOptions(
    TABLE="ap", KEY=[c.Expr(REF="entry_type")])
assert {s.NAME for s in profile.SET} == {"plain", "ap"} and len(profile.SET) == 2
tables = {s.NAME: s for s in profile.SET}
assert entry.field[0].name == "entry_type" and entry.field[0].options.Extensions[v6.nas].bit_width == 16
assert entry.field[1].options.Extensions[v6.nas].value_source == "derived"
length = rules[entry.field[1].options.Extensions[v6.nas].length_derivation_rule_id].length_derivation
assert not length.includes_length_field_itself
assert length.default_measure == v6.NAS_LENGTH_MEASURE_FOLLOWING_OCTETS_IN_ELEMENT


def reverse_delta():
    # Reconstruct the historic descriptor, allowing only the declared option
    # replacements. Preserve field types, numbers, guards and registry links.
    prev = old[source]
    before = {m.name: m for m in prev.message_type}
    restored = type(file).FromString(file.SerializeToString())
    restored.dependency.remove("core/options.proto")
    restored.options.ClearExtension(c.PROFILE)
    for msg in restored.message_type:
        original = before[msg.name]
        if msg.name in ("NewNasUeCapability", "NewNasNetworkCapability"):
            assert msg.options.Extensions[c.SEQUENCE]
            msg.options.ClearExtension(c.SEQUENCE)
            msg.options.Extensions[v6.nas_ie].value_max_octets = 1
            f, = msg.field
            assert not f.options.HasExtension(v6.nas)
            f.options.ClearExtension(c.OCTET_STRING)
            f.options.Extensions[v6.nas].CopyFrom(original.field[0].options.Extensions[v6.nas])
        elif msg.name in ("NewNasUlCooperation", "NewNasDlCooperation"):
            msg.field[4].options.Extensions[v6.nas].value_max_octets = 1
        elif msg.name == entry.name:
            msg.oneof_decl[0].ClearField("options")
            for f, prev_f in zip(msg.field[2:], original.field[2:], strict=True):
                x = f.options.Extensions[v6.nas]
                y = prev_f.options.Extensions[v6.nas]
                assert not any(k.name.startswith("discriminator") for k, _ in x.ListFields())
                for k, v in y.ListFields():
                    if k.name.startswith("discriminator"):
                        setattr(x, k.name, v)
        elif msg.name == body.name:
            assert msg.options.Extensions[c.SEQUENCE]
            msg.ClearField("options")
    assert restored == prev, "unexpected candidate drift"


def table_rows(t, width):
    assert list(t.WIDTH) == [width]
    rows = []
    fallback = 0
    assert len({r.ID for r in t.ROW if r.ID}) == len(t.ROW)
    for row in t.ROW:
        if row.OTHERWISE:
            assert row.ACTION == c.Row.UNSUPPORTED and not row.WhichOneof("target")
            assert not row.KEY and not row.MASK
            fallback += 1
            continue
        assert row.ACTION == c.Row.VALUE and not row.HasField("PRIORITY")
        key, = row.KEY
        mask, = row.MASK or [(1 << width)-1]
        assert 0 <= key <= mask < 1 << width and key & mask == key
        assert all((key ^ v) & mask & m for v, m, _ in rows)
        target = arms[row.MEMBER] if t.NAME == "ap" else row.ENTRY
        rows.append((key, mask, target))
    assert fallback == 1 and len(rows) == 4
    return rows


def select(rows, key, width):
    if not 0 <= key < (1 << width):
        return None
    return next((arm for v, m, arm in rows if key & m == v), None)


def flag_test(expr, flag):
    kind = expr.WhichOneof("term")
    if kind == "REF":
        assert expr.REF == "flags"
        return flag
    if kind == "U":
        return expr.U
    assert kind == "OP"
    a, b = [flag_test(t, flag) for t in expr.ARG]
    if expr.OP == c.Expr.OR:
        return a or b
    assert expr.OP == c.Expr.EQ
    return a == b


reverse_delta()
plain = table_rows(tables["plain"], 32)
ap = table_rows(tables["ap"], 16)
check, = body.options.Extensions[c.CHECK]
assert check.PHASE == c.Check.BOTH and check.KIND == c.Check.TEST
flags = {f for f in range(256) if flag_test(check.TEST_EXPR, f)}
assert flags == {0, 2, 4}
for value in (-1, 65536, 0x10102):
    assert select(ap, value, 16) is None

# Do not dispatch via a four-key enum lookup or project the key back from an arm.
def expected(key):
    if key == 4096:
        return "error"
    return {1: "intent", 2: "dialog", 3: "service"}.get(key // 256)


def measure_entry(obj):
    arm = select(ap, obj.entry_type, 16)
    if arm is None or obj.WhichOneof("body") != arm:
        return None
    v = getattr(obj, arm)
    # Optional PB storage carries explicit presence for a mandatory wire
    # region. Missing input must never manufacture an explicit empty value.
    if not v.HasField("payload"):
        return None
    if v.flags not in flags or v.pti > 255 or max(v.payload_id, v.fragment_offset) > 65535:
        return None
    n = 6+len(v.payload)
    if 4+n > 65535:
        return None
    return (obj.entry_type.to_bytes(2, "big")+n.to_bytes(2, "big")+bytes([v.pti])+
            v.payload_id.to_bytes(2, "big")+bytes([v.flags])+v.fragment_offset.to_bytes(2, "big")+v.payload)


class UnknownEntry(Exception):
    pass


def split_entries(raw):
    pos, result = 0, []
    if not 0 < len(raw) <= 65535:
        return None
    while pos < len(raw):
        if len(raw)-pos < 4:
            return None
        key = int.from_bytes(raw[pos:pos+2], "big")
        n = int.from_bytes(raw[pos+2:pos+4], "big")
        end = pos+4+n
        if n < 6 or end > len(raw):
            return None
        arm = select(ap, key, 16)
        if arm is None:
            raise UnknownEntry(key)
        if raw[pos+7] not in flags:
            return None
        obj = pb.NewNasApContainerEntry(entry_type=key)
        target = getattr(obj, arm)
        target.pti = raw[pos+4]
        target.payload_id = int.from_bytes(raw[pos+5:pos+7], "big")
        target.flags = raw[pos+7]
        target.fragment_offset = int.from_bytes(raw[pos+8:pos+10], "big")
        target.payload = raw[pos+10:end]
        result.append(obj)
        pos = end
    return result


tally = Counter()
for key in range(65536):
    arm = select(ap, key, 16)
    assert arm == expected(key), key
    tally[arm] += 1
    if arm is None:
        continue
    raw = key.to_bytes(2, "big")+bytes.fromhex("000901123402567800ff41")
    obj, = split_entries(raw)
    again = type(obj).FromString(obj.SerializeToString())
    assert again.entry_type == key and again.WhichOneof("body") == arm
    assert measure_entry(again) == raw
    again.ClearField("body")
    assert measure_entry(again) is None
    getattr(again, "dialog" if arm == "intent" else "intent").SetInParent()
    assert measure_entry(again) is None
assert tally == Counter({"intent": 256, "dialog": 256, "service": 256, "error": 1, None: 64767})
print("NEWNAS RC1: 65536 keys,", dict(tally), "769 retained keys, 1538 arm negatives, 256 flag values")

def cap_range(use, ie, field):
    assert (use.iei, use.format, use.length_indicator) == (16, v6.NAS_IE_FORMAT_TLV, 1)
    assert (use.value_min_octets, use.value_max_octets) == (1, 255)
    assert (ie.value_min_octets, ie.value_max_octets) == (1, 255)
    assert field.type == field.TYPE_BYTES and not field.options.HasExtension(v6.nas)
    size = field.options.Extensions[c.OCTET_STRING].SIZE
    assert size.WhichOneof("constraint") == "RANGE"
    assert (size.RANGE.MIN, size.RANGE.MAX) == (1, 255)
    return size.RANGE.MIN, size.RANGE.MAX


for code, cls in ((225, pb.NewNasUlCooperation), (226, pb.NewNasDlCooperation)):
    owner = cls.__name__
    msg = types[owner]
    prefix = bytes([126, 0, code])
    for mid in range(256):
        root = select(plain, int.from_bytes(prefix+bytes([mid]), "big"), 32)
        assert root == ("."+file.package+"."+owner if mid in (1, 2) else None)
    d = msg.field[4]
    use = d.options.Extensions[v6.nas]
    inner = types[d.type_name.split(".")[-1]]
    limits = cap_range(use, inner.options.Extensions[v6.nas_ie], inner.field[0])

    def put(data):
        if limits[0] <= len(data) <= limits[1]:
            return bytes([use.iei, len(data)])+data

    def take(data, end):
        if end < 2 or end > len(data) or data[0] != use.iei:
            return None
        n = data[1]
        if not limits[0] <= n <= limits[1] or 2+n > end:
            return None
        return data[2:2+n], 2+n

    assert take(bytes([16, 0]), 2) is None
    assert put(b"") is None and put(bytes(256)) is None
    for n in range(1, 256):
        data = bytes(range(n))
        obj = cls(extended_protocol_discriminator=126, message_type=code, message_id=1)
        getattr(obj, d.name).value = data
        other = cls.FromString(obj.SerializeToString())
        wire = put(getattr(other, d.name).value)
        assert wire == bytes([16, n])+data
        framed = wire+bytes.fromhex("180101")
        assert take(framed, len(framed)) == (data, 2+n)
        assert take(framed, n+1) is None
        assert take(framed, 1) is None
print("NEWNAS RC1: 512 Message ID cases, 510 capability PB/TLV spans, short parent and 0/256 controls")


def directory(code):
    name = "NewNasUlCooperation" if code == 225 else "NewNasDlCooperation"
    desc = types[name]
    meta = desc.options.Extensions[v6.nas_message]
    assert meta.message_type_code == code
    out = {}
    for d in desc.field[4:]:
        x = d.options.Extensions[v6.nas]
        rule = rules[x.condition_rule_id].condition
        b, = [b for b in rule.bindings if b.field.field == d.name and b.field.message == file.package+"."+name]
        assert b.scope == v6.NAS_CONDITION_SCOPE_BOTH
        assert b.expression.operand.field.field == "message_id"
        mid, = b.expression.operand.integer_values
        assert x.iei not in out and x.repetition == v6.NAS_IE_REPETITION_NOT_REPEATED
        out[x.iei] = (mid, d.name, x)
    return out


directories = {code: directory(code) for code in (225, 226)}


def project(raw):
    # Bounded plain-message witness only. Stage until the last IE is checked.
    if len(raw) < 4:
        return "SHORT", None
    root = select(plain, int.from_bytes(raw[:4], "big"), 32)
    if root is None:
        return "UNSUPPORTED", None
    code, mid = raw[2:4]
    cls = getattr(pb, root.split(".")[-1])
    m = cls(extended_protocol_discriminator=raw[0], message_type=code, message_id=mid)
    seen, order, pos = set(), 4, 4
    while pos < len(raw):
        tag = raw[pos]
        if tag not in directories[code]:
            return "UNSUPPORTED", None
        allowed, field, x = directories[code][tag]
        if tag in seen:
            return "DUPLICATE", None
        if allowed != mid:
            return "ID", None
        if x.encoding_order <= order:
            return "UNSUPPORTED", None
        seen.add(tag)
        order = x.encoding_order
        start = pos+1+x.length_indicator
        if start > len(raw):
            return "SHORT", None
        n = int.from_bytes(raw[pos+1:start], "big")
        if start+n > len(raw):
            return "SHORT", None
        data, pos = raw[start:start+n], start+n
        if tag != 0x71:
            if not x.value_min_octets <= n <= x.value_max_octets:
                return "SIZE", None
            getattr(m, field).value = data
            continue
        try:
            items = split_entries(data)
        except UnknownEntry:
            return "UNSUPPORTED", None
        if not items:
            return "ENTRY", None
        m.ap_container.entries.extend(items)
    return "OK", cls.FromString(m.SerializeToString())


def reframe(msg):
    code = msg.message_type
    if any(not 0 <= x <= 255 for x in (code, msg.message_id, msg.security_header_octet,
                                       msg.extended_protocol_discriminator)):
        return None
    raw = bytes([msg.extended_protocol_discriminator, msg.security_header_octet, code, msg.message_id])
    if select(plain, int.from_bytes(raw, "big"), 32) != "."+msg.DESCRIPTOR.full_name:
        return None
    for tag, (allowed, field, x) in sorted(directories[code].items(), key=lambda pair: pair[1][2].encoding_order):
        if not msg.HasField(field):
            continue
        if msg.message_id != allowed:
            return None
        nested = getattr(msg, field)
        if tag == 0x71:
            # Bound the staged aggregate before appending or joining.
            remaining = (1 << (8*x.length_indicator))-1
            parts = []
            for obj in nested.entries:
                piece = measure_entry(obj)
                if piece is None or len(piece) > remaining:
                    return None
                remaining -= len(piece)
                parts.append(piece)
            if not parts:
                return None
            data = b"".join(parts)
        else:
            data = nested.value
            if not x.value_min_octets <= len(data) <= x.value_max_octets:
                return None
        if len(data) >= 256**x.length_indicator:
            return None
        raw += bytes([tag])+len(data).to_bytes(x.length_indicator, "big")+data
    return raw


def framed(value):
    return b"\x71"+len(value).to_bytes(2, "big")+value


def entry_bytes(key, data):
    return key.to_bytes(2, "big")+(len(data)+6).to_bytes(2, "big")+bytes.fromhex("010001020000")+data


def roundtrip(raw):
    state, m = project(raw)
    assert state == "OK" and reframe(m) == raw
    return m


ul, dl = bytes.fromhex("7e00e1"), bytes.fromhex("7e00e2")
cap = bytes.fromhex("100101")
os = bytes.fromhex("180101")
intent = entry_bytes(0x0100, b"hello")
error = entry_bytes(0x1000, b"OK")
vectors = [ul+b"\1"+cap+os, ul+b"\2"+framed(intent), dl+b"\2"+framed(error)]
for raw in vectors:
    roundtrip(raw)
# Reverse checks use a second entry, a nonzero subtype, and payload bytes
# resembling a header. Never resynchronize by scanning inside an entry.
one = entry_bytes(0x0102, bytes.fromhex("10000006ff"))
two = entry_bytes(0x02ff, b"\0")
for prefix in (ul, dl):
    h, a = prefix+b"\1", prefix+b"\2"
    for n in range(1, 256):
        piece = bytes([16, n])+bytes(range(n))
        roundtrip(h+piece+(os if prefix == ul else b""))
    assert project(h+b"\x10\x00") == ("SIZE", None)
    assert project(h+b"\x10\x02\xff") == ("SHORT", None)
    assert project(h+cap+cap) == ("DUPLICATE", None)
    assert project(h+framed(one)) == ("ID", None)
    assert project(a+cap) == ("ID", None)
    assert project(a+framed(one)*2) == ("DUPLICATE", None)
    assert project(h+cap+bytes.fromhex("120100")) == ("UNSUPPORTED", None)
    assert project(prefix+b"\3") == ("UNSUPPORTED", None)
    assert project(prefix[:2]) == ("SHORT", None)
    assert project(a+b"\x71\x00") == ("SHORT", None)
    assert project(a+framed(one)[:-1]) == ("SHORT", None)
    for invalid in (b"", one+two[:-1], one+b"\0", one+bytes.fromhex("01000005")+bytes(5),
                    one+two[:7]+b"\6"+two[8:]):
        assert project(a+framed(invalid)) == ("ENTRY", None)
    assert project(a+framed(one+entry_bytes(0x1001, b"x"))) == ("UNSUPPORTED", None)
    assert project(a+framed(one+entry_bytes(0x1001, b"x")[:-1])) == ("ENTRY", None)
    pair = roundtrip(a+framed(one+two))
    assert [x.entry_type for x in pair.ap_container.entries] == [258, 767]
    assert pair.ap_container.entries[0].intent.payload == one[10:]
    pair.ap_container.entries[0].entry_type = 0x0202
    assert reframe(pair) is None
    limit = roundtrip(a+framed(entry_bytes(0x0301, bytes(65525))))
    limit.ap_container.entries[0].service.payload += b"x"
    assert reframe(limit) is None
assert project(ul+b"\1"+os+os) == ("DUPLICATE", None)
assert project(ul+b"\1"+os+cap) == ("UNSUPPORTED", None)
assert project(dl+b"\1"+os) == ("UNSUPPORTED", None)
assert project(ul+b"\1"+bytes.fromhex("18020000")) == ("SIZE", None)
assert project(bytes.fromhex("7e02e101")) == ("UNSUPPORTED", None)
print("NEWNAS RC1: 3 v0.5 vectors and 510 complete capability frames, duplicate/unknown/ID/order,"
      " 2-entry containment, 65525/65526 and no partial publication on error")


# §7.1 is an independent procedure check. Preserve the bytes even when
# the application cannot interpret them as one complete error string.
def result(obj, downlink):
    arm = obj.WhichOneof("body")
    if not arm:
        return "OUTSIDE_COMPLETE"
    if arm == "error" and not downlink:
        return "WRONG_DIRECTION"
    v = getattr(obj, arm)
    if v.flags != 2 or v.fragment_offset or not v.payload:
        return "OUTSIDE_COMPLETE"
    if arm != "error":
        return "DATA"
    try:
        obj.error.payload.decode("utf-8", errors="strict")
    except UnicodeDecodeError:
        return "BAD_TEXT"
    return "ERROR"


e = roundtrip(vectors[2]).ap_container.entries[0]
assert result(e, True) == "ERROR" and result(e, False) == "WRONG_DIRECTION"
bad = roundtrip(dl+b"\2"+framed(entry_bytes(4096, b"\xff"))).ap_container.entries[0]
assert result(bad, True) == "BAD_TEXT" and bad.error.payload == b"\xff"
assert result(roundtrip(vectors[1]).ap_container.entries[0], False) == "DATA"
# Compare the three independent cap bindings and table invariants under rollback.
def reject(call):
    try:
        call()
    except AssertionError:
        return
    raise AssertionError("unexpectedly accepted a damaged candidate")


for msg, field in [("NewNasUlCooperation", "NewNasUeCapability"),
                   ("NewNasDlCooperation", "NewNasNetworkCapability")]:
    for index in range(3):
        use = v6.NasFieldMetadata()
        use.CopyFrom(types[msg].field[4].options.Extensions[v6.nas])
        ie = v6.NasIeMetadata()
        ie.CopyFrom(types[field].options.Extensions[v6.nas_ie])
        scalar = type(types[field].field[0])()
        scalar.CopyFrom(types[field].field[0])
        if index == 2:
            scalar.options.Extensions[c.OCTET_STRING].SIZE.RANGE.MAX = 1
        else:
            (use, ie)[index].value_max_octets = 1
        reject(lambda: cap_range(use, ie, scalar))
for index in range(4):
    t = c.ObjectSet()
    t.CopyFrom(tables["ap"])
    if index == 0:
        t.ROW[1].KEY[0] = 0x0100
    elif index == 1:
        t.ROW[0].KEY[0] = 0x0101
    elif index == 2:
        t.ROW[-1].ACTION = c.Row.SKIP
    else:
        t.ROW[2].MASK[0] = 0x1ffff
    reject(lambda: table_rows(t, 16))
print("NEWNAS RC1: six capability rollbacks and four table mutations rejected, error direction and text separated")

import newnas_acceptance
newnas_acceptance.run(sys.modules[__name__])
import plan_witness
plan_witness.newnas(sys.modules[__name__])
import scope_review
scope_review.scan(sys.modules[__name__], False)
import charge_cuts
charge_cuts.newnas_cuts(sys.modules[__name__])
