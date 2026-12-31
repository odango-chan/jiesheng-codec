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
    if v.flags not in flags or v.pti > 255 or max(v.payload_id, v.fragment_offset) > 65535:
        return None
    n = 6+len(v.payload)
    if 4+n > 65535:
        return None
    return (obj.entry_type.to_bytes(2, "big")+n.to_bytes(2, "big")+bytes([v.pti])+
            v.payload_id.to_bytes(2, "big")+bytes([v.flags])+v.fragment_offset.to_bytes(2, "big")+v.payload)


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
        if arm is None or raw[pos+7] not in flags:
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
