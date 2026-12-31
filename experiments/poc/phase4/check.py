"""Check RC1 descriptors and finite arithmetic witnesses. No wire codec or Load."""
from itertools import permutations
from pathlib import Path
import sys
import json
import session_pb2 as session
import update_pb2 as update

from google.protobuf import descriptor_pb2
from core import options_pb2 as c
import heartbeat_pb2 as hb
import pdr_pb2 as pdr


def opt(d, key):
    options = d.GetOptions()
    assert options.HasExtension(key), (d.full_name, key.name)
    return options.Extensions[key]


def field(cls, name):
    return cls.DESCRIPTOR.fields_by_name[name]


def profile(module, root, name):
    ds = descriptor_pb2.FileDescriptorSet.FromString(
        (Path(sys.argv[1]) / (name + ".pb")).read_bytes())
    assert {f.name for f in ds.file} == {
        name + ".proto", "core/options.proto", "google/protobuf/descriptor.proto"}
    profiles = [f.options.Extensions[c.PROFILE] for f in ds.file
                if f.options.HasExtension(c.PROFILE)]
    assert len(profiles) == 1
    p = opt(module.DESCRIPTOR, c.PROFILE)
    assert p == profiles[0] and p.VERSION == "RC1" and p.RESTRICTED
    assert p.ROOT == "." + root.DESCRIPTOR.full_name
    return p


def prefix(frame):
    assert frame.PREFIX_BITS == 16 and frame.UNIT == c.Frame.OCTETS
    assert not frame.INCLUDED_BITS and not frame.RESERVE_BITS
    return frame.PREFIX_BITS // 8


def table(profile, parent, wrapper, name, expected, optional=(), skips=()):
    # expected maps type to (member, scalar bits or grouped class, singleton).
    items = field(parent, "items")
    assert items.is_repeated and items.message_type == wrapper.DESCRIPTOR
    spec = opt(items, c.SEQUENCE_OF)
    assert spec.END and not spec.FINISH_BELOW_BITS
    assert opt(parent.DESCRIPTOR, c.SEQUENCE)
    mandatory = set()
    for check in parent.DESCRIPTOR.GetOptions().Extensions[c.CHECK]:
        if check.PHASE == c.Check.SEND:
            continue
        test = check.TEST_EXPR
        assert check.PHASE == c.Check.BOTH and test.OP == c.Expr.EQ
        match, target = test.ARG
        m = match.MATCH
        assert m.PATH == "items[]" and m.CAP == target.U == 1
        mandatory.add(m.TEST.PRESENT)
    assert mandatory == {v[0] for k, v in expected.items() if k not in optional}
    choice = opt(wrapper.DESCRIPTOR.oneofs_by_name["body"], c.CHOICE)
    assert choice.TABLE == name and choice.PREFIX_BITS == 16
    t, = [t for t in profile.SET if t.NAME == name]
    assert list(t.WIDTH) == [16] and len(t.ROW) == len(expected) + 1 + len(skips)
    fallback, = [r for r in t.ROW if r.OTHERWISE]
    assert fallback.ACTION == c.Row.UNSUPPORTED and not fallback.HasField("FRAME")
    for tag in skips:
        r, = [r for r in t.ROW if list(r.KEY) == [tag]]
        assert r.ACTION == c.Row.SKIP and r.RECEIVE_ONLY and not r.WhichOneof("target")
        assert prefix(r.FRAME) == 2 and not r.FRAME.IGNORE_SUFFIX
    result = {}
    for tag, (member, shape, single) in expected.items():
        r, = [r for r in t.ROW if list(r.KEY) == [tag]]
        f = field(wrapper, member)
        assert r.ACTION == c.Row.VALUE and r.MEMBER == f.number
        assert r.FIRST == single and r.HasField("LIMIT") == single
        assert not single or r.LIMIT == 1
        assert r.FRAME.IGNORE_SUFFIX == (isinstance(shape, int) or shape is pdr.LocalFteid)
        if isinstance(shape, int):
            assert opt(f, c.BITS) == shape
        else:
            assert f.message_type == shape.DESCRIPTOR
        result[tag] = (choice.PREFIX_BITS // 8 + prefix(r.FRAME), r.LIMIT)
    return result


def spans(end, parts):
    """Classify complete child spans against their immediate parent only."""
    for size in parts:
        if size > end:
            return "overrun"
        end -= size
    return "tail" if end else "exact"


def project(rows, tags):
    # Only complete frames. Track physical rank per instance, before value checks.
    counts, keep = {}, []
    for tag in tags:
        counts[tag] = counts.get(tag, 0) + 1
        limit = rows[tag][1]
        if not limit or counts[tag] <= limit:
            keep.append(tag)
    return keep


h = profile(hb, hb.Request, "heartbeat")
p = profile(pdr, pdr.Projection, "pdr")
assert len(h.SET) == 1 and len(p.SET) == 3
head = hb.Request.DESCRIPTOR.fields
assert [opt(f, c.BITS) for f in head[:-1]] == [3, 2, 1, 1, 1, 8]
assert opt(head[0], c.LAYOUT).GROUP_BITS == 8
assert [opt(f, c.INTEGER).UNSIGNED_VALUE for f in
        (head[0], *head[2:6])] == [1, 0, 0, 0, 1]
for cls, spare in ((hb.Request, "spare"), (hb.Remainder, "last")):
    rule, = [r for r in cls.DESCRIPTOR.GetOptions().Extensions[c.CHECK]
             if r.PHASE == c.Check.SEND]
    expr = rule.TEST_EXPR
    assert expr.OP == c.Expr.EQ and expr.ARG[0].REF == spare
    assert expr.ARG[1].HasField("U") and expr.ARG[1].U == 0
    assert not field(cls, spare).GetOptions().HasExtension(c.INTEGER)
assert [opt(f, c.BITS) for f in hb.Remainder.DESCRIPTOR.fields[:2]] == [24, 8]
outer = 2 + prefix(opt(field(hb.Request, "body"), c.FRAME))
heart = table(h, hb.Remainder, hb.Item, "heartbeat", {96: ("timestamp", 32, True)}, skips=(56, 32766))
requests = table(p, pdr.Projection, pdr.RequestItem, "requests",
                 {1: ("create", pdr.CreatePdr, False)})
children = table(p, pdr.CreatePdr, pdr.PdrItem, "pdr",
                 {56: ("id", 16, True), 29: ("precedence", 32, True),
                  2: ("pdi", pdr.Pdi, True)})
nested = table(p, pdr.Pdi, pdr.PdiItem, "pdi",
               {20: ("source", 8, True), 21: ("local_fteid", pdr.LocalFteid, True)},
               optional=(21,))
assert outer == 4 and outer + 4 + heart[96][0] + 4 == 16
assert spans(12, [4, 8]) == "exact" and spans(11, [4, 8]) == "overrun"
assert spans(13, [4, 8]) == "tail" and spans(13, [4, 9]) == "exact"
assert project(heart, [96, 96]) == [96]
sizes = {56: children[56][0] + 2, 29: children[29][0] + 4,
         2: children[2][0] + nested[20][0] + 1}
assert sizes == {56: 6, 29: 8, 2: 9}
for order in permutations(sizes):
    assert spans(23, [sizes[k] for k in order]) == "exact"
    assert project(children, order) == list(order)
assert spans(4, [5]) == "overrun" and spans(6, [5]) == "tail"
assert project(requests, [1, 1]) == [1, 1]
assert [project(children, seq) for seq in ([56, 29, 56, 2], [2, 56, 29])] == [
    [56, 29, 2], [2, 56, 29]]
assert set(project(children, [56, 29, 56])) != set(sizes)
assert [spans(13, [6, b]) for b in (7, 8, 6)] == ["exact", "overrun", "tail"]

print("Heartbeat 16, Create PDR 27, 6 orders, nested bounds and rank witnesses OK")

u = profile(update, update.Group, "update")
s = profile(session, session.Header, "session")
assert len(u.SET) == 2 and len(s.SET) == 1
output = Path(sys.argv[1])


def lookup(prof, table_name, key):
    t, = [t for t in prof.SET if t.NAME == table_name]
    assert list(t.WIDTH) == [16] and 0 <= key < 65536
    hits = [r for r in t.ROW if list(r.KEY) == [key]]
    r, = hits or [r for r in t.ROW if r.OTHERWISE]
    return r


# Finite projection only. Edges retain typed row identity and site, including
# terminal, skipped and shared rows. No code generation or runtime admission.
edges = []
for prof, mod in ((h, hb), (p, pdr), (u, update), (s, session)):
    sites = {}
    for msg in mod.DESCRIPTOR.message_types_by_name.values():
        for union in msg.oneofs:
            if union.GetOptions().HasExtension(c.CHOICE):
                binding = opt(union, c.CHOICE)
                assert binding.TABLE not in sites
                sites[binding.TABLE] = union
    assert set(sites) == {t.NAME for t in prof.SET}
    for t in prof.SET:
        union = sites[t.NAME]
        assert len({r.ID for r in t.ROW}) == len(t.ROW)
        assert sum(r.OTHERWISE for r in t.ROW) == 1
        assert len({tuple(r.KEY) for r in t.ROW}) == len(t.ROW)
        assert {r.MEMBER for r in t.ROW if r.ACTION == c.Row.VALUE} == {
            f.number for f in union.fields}
        for r in t.ROW:
            target = None
            if r.ACTION == c.Row.VALUE:
                target, = [f.full_name for f in union.fields if f.number == r.MEMBER]
            else:
                assert not r.WhichOneof("target")
            action = c.Row.Action.Name(r.ACTION)
            assert not r.MASK and not r.HasField("PRIORITY")
            assert r.OTHERWISE or len(r.KEY) == 1
            if r.ACTION == c.Row.UNSUPPORTED:
                assert prof.RESTRICTED and not r.HasField("FRAME")
            if r.ACTION == c.Row.SKIP:
                assert r.RECEIVE_ONLY and r.HasField("FRAME")
            edges.append(dict(site=union.full_name, table=t.NAME, row=r.ID,
                              key=list(r.KEY) or "*", target=target, action=action,
                              prefix=opt(union, c.CHOICE).PREFIX_BITS,
                              frame=str(r.FRAME).strip(), limit=r.LIMIT, first=r.FIRST,
                              recover=list(r.SKIP_ON_CHECK)))
assert len(edges) == 22
(output / "sites.json").write_text(json.dumps(edges, indent=2) + "\n")


def scalar(expr, facts):
    # Small Boolean fragment used by the flag witnesses.
    term = expr.WhichOneof("term")
    if term == "REF":
        return facts[expr.REF]
    if term == "U":
        return expr.U
    assert term == "OP"
    args = [scalar(x, facts) for x in expr.ARG]
    return {c.Expr.EQ: lambda a, b: a == b, c.Expr.NOT: lambda a: not a,
            c.Expr.AND: lambda a, b: a and b, c.Expr.OR: lambda a, b: a or b}[expr.OP](*args)


def flags(cls, code):
    facts, left = {}, 8
    for f in cls.DESCRIPTOR.fields:
        if left == 8:
            assert opt(f, c.LAYOUT).GROUP_BITS == 8
        width = opt(f, c.BITS)
        left -= width
        facts[f.name] = (code >> left) & ((1 << width) - 1)
        if not left:
            return facts
    raise AssertionError("incomplete flag group")


def rejected(cls, facts, sending):
    return [r.ID for r in cls.DESCRIPTOR.GetOptions().Extensions[c.CHECK]
            if r.PHASE in (c.Check.BOTH, c.Check.SEND if sending else c.Check.RECEIVE)
            and not scalar(r.TEST_EXPR, facts)]


def active_widths(cls, facts, sending):
    result = []
    for f in cls.DESCRIPTOR.fields:
        if f.name in facts:
            continue
        if f.GetOptions().HasExtension(c.WHEN):
            guard = opt(f, c.WHEN)
            assert f.has_presence
            if not scalar(guard.SEND if sending else guard.RECEIVE, facts):
                continue
        width = (opt(f, c.OCTET_STRING).SIZE.FIXED if f.type == f.TYPE_BYTES
                 else opt(f, c.BITS) // 8)
        result.append((f.name, width))
    return result


# Independent bit positions and widths from §§8.2.3 and 8.2.37.
local = lookup(p, "pdi", 21)
assert list(local.SKIP_ON_CHECK) == ["family", "choose_dependency"]
assert not lookup(s, "session", 57).SKIP_ON_CHECK
for code in range(256):
    for sending in (False, True):
        facts = flags(pdr.LocalFteid, code)
        fields = []
        if not code & 4:
            fields.append(("teid", 4))
            if code & 1:
                fields.append(("ipv4", 4))
            if code & 2:
                fields.append(("ipv6", 16))
        if code & 8:
            fields.append(("choose_id", 1))
        assert active_widths(pdr.LocalFteid, facts, sending) == fields
        expected = ([] if code & 3 else ["family"])
        if code & 12 == 8:
            expected.append("choose_dependency")
        if sending and code & 240:
            expected.append("zero_spare")
        assert rejected(pdr.LocalFteid, facts, sending) == expected
        facts = flags(session.FSeid, code)
        fields = [("seid", 8)]
        if code & 2:
            fields.append(("ipv4", 4))
        if code & 1:
            fields.append(("ipv6", 16))
        assert active_widths(session.FSeid, facts, sending) == fields
        expected = ([] if code & 3 else ["family"])
        if sending and code & 252:
            expected.append("zero_spare")
        assert rejected(session.FSeid, facts, sending) == expected
print("F-TEID/F-SEID: 1024 direction and flag combinations")

# §5.6.3. The tag and L each have one owner. L is retained, not inferred.
assert opt(field(update.Group, "kind"), c.INTEGER).UNSIGNED_VALUE == 9
assert prefix(opt(field(update.Group, "update"), c.FRAME)) == 2
assert opt(field(update.Update, "items"), c.SEQUENCE_OF).END
assert opt(update.Item.DESCRIPTOR.oneofs_by_name["body"], c.CHOICE).PREFIX_BITS == 16
assert opt(field(update.Association, "length"), c.BITS) == 16
choice = opt(update.Association.DESCRIPTOR.oneofs_by_name["payload"], c.CHOICE)
assert not choice.PREFIX_BITS and [k.REF for k in choice.KEY] == ["length"]
empty, value = [lookup(u, "association", n) for n in (0, 4)]
assert empty.ACTION == c.Row.EMPTY and not empty.HasField("FRAME")
assert value.OTHERWISE and value.ACTION == c.Row.VALUE
assert value.FRAME.LENGTH.REF == "length" and value.FRAME.IGNORE_SUFFIX
assert opt(field(update.Association, "identifier"), c.BITS) == 32


def send_shape(a):
    if not a.HasField("length"):
        return False
    row = lookup(u, "association", a.length)
    if row.ACTION == c.Row.EMPTY:
        return a.WhichOneof("payload") is None
    return a.HasField("identifier") and a.length * 8 == opt(
        a.DESCRIPTOR.fields_by_number[row.MEMBER], c.BITS)


assert not send_shape(update.Association())
for tag, arm in ((81, "urr"), (109, "qer")):
    r = lookup(u, "updates", tag)
    assert not r.HasField("FRAME") and not r.HasField("LIMIT")
    assert field(update.Item, arm).number == r.MEMBER
    assert field(update.Item, arm).message_type == update.Association.DESCRIPTOR
    projections = set()
    for length in (0, 1, 2, 3, 4, 5, 65535):
        for identifier in (None, 0, 1, 0x80000000, 0xffffffff):
            item = update.Item()
            val = getattr(item, arm)
            val.length = length
            if identifier is not None:
                val.identifier = identifier
            clone = update.Item.FromString(item.SerializeToString())
            assert clone.WhichOneof("body") == arm
            actual = getattr(clone, arm)
            assert actual.HasField("length") and actual.length == length
            assert actual.HasField("identifier") == (identifier is not None)
            expected = (length == 0 and identifier is None) or (
                length == 4 and identifier is not None)
            assert send_shape(actual) == expected
            if expected:
                projections.add(clone.SerializeToString())
    assert len(projections) == 5
    assert not update.Update().items
    assert spans(10, [6, 4]) == spans(14, [6, 8]) == "exact"
    assert spans(13, [6, 8]) == "overrun"
print("Update PDR: 70 retained-length/oneof combinations plus missing key")


# §7.6.1/8/9/10. Inputs are independently delimited span facts, never bytes.
def receive(prof, table_name, occurrences):
    counts, trace = {}, []
    for tag, length, available, event in occurrences:
        row = lookup(prof, table_name, tag)
        if row.ACTION == c.Row.UNSUPPORTED:
            return trace + ["stop"]
        assert prefix(row.FRAME) == 2
        if length > available:
            return trace + ["frame_error"]
        if row.ACTION == c.Row.SKIP:
            trace.append(row.ID)
            continue
        counts[tag] = counts.get(tag, 0) + 1
        if row.FIRST and counts[tag] > row.LIMIT:
            trace.append("excess")
        elif event in row.SKIP_ON_CHECK:
            trace.append("rollback_item")
        elif event:
            return trace + [event]
        else:
            trace.append("keep")
    return trace


stamp = (96, 4, 4, "")
assert receive(h, "heartbeat", [(56, 2, 2, ""), (32766, 0, 0, ""), stamp, stamp]) == [
    "unexpected_pdr_id", "future_optional_probe", "keep", "excess"]
assert receive(h, "heartbeat", [(192, 5, 5, ""), stamp]) == ["stop"]
for key in (56, 32766, 96):
    assert receive(h, "heartbeat", [stamp, (key, 2, 1, "")]) == ["keep", "frame_error"]
for event in ("family", "choose_dependency"):
    assert receive(p, "pdi", [(21, 5, 5, event), (21, 1, 1, ""), (20, 1, 1, "")]) == [
        "rollback_item", "excess", "keep"]
for event in ("short_body", "budget", "unavailable", "foreign_check"):
    assert receive(p, "pdi", [(21, 1, 1, event)]) == [event]
assert receive(s, "session", [(57, 9, 9, "family")]) == ["family"]

# Single-message session projection and vendor envelope.
assert [opt(f, c.BITS) for f in session.Header.DESCRIPTOR.fields[:-1]] == [3, 2, 1, 1, 1, 8]
for name, n in (("version", 1), ("s", 1), ("fo", 0), ("kind", 50)):
    assert opt(field(session.Header, name), c.INTEGER).UNSIGNED_VALUE == n
assert prefix(opt(field(session.Header, "body"), c.FRAME)) == 2
assert [opt(f, c.BITS) for f in session.Body.DESCRIPTOR.fields[:-1]] == [64, 24, 4, 4]
assert opt(field(session.Body, "peer_seid"), c.INTEGER).UNSIGNED_VALUE == 0
send = [r.TEST_EXPR for r in session.Body.DESCRIPTOR.GetOptions().Extensions[c.CHECK]
        if r.PHASE == c.Check.SEND]
assert len(send) == 2
for mp in (0, 1):
    for octet in range(256):
        facts = {"../mp": mp, "high": octet >> 4, "low": octet & 15}
        assert all(scalar(e, facts) for e in send) == (
            octet == 0 if not mp else octet % 16 == 0)
assert spans(11, [12]) == "overrun"
assert spans(12, [12]) == "exact"  # header alone, still missing CP F-SEID
require, = [r for r in session.Body.DESCRIPTOR.GetOptions().Extensions[c.CHECK]
            if r.PHASE == c.Check.BOTH]
assert require.TEST_EXPR.ARG[0].MATCH.TEST.PRESENT == "cp"
for value_size in (13, 25, 29):
    assert spans(16 + value_size, [12, 4 + value_size]) == "exact"
assert lookup(s, "session", 32769).MEMBER == field(session.Item, "vendor").number
assert lookup(s, "session", 32770).ACTION == c.Row.UNSUPPORTED
assert opt(field(session.Vendor, "enterprise_id"), c.BITS) == 16
assert opt(field(session.Vendor, "opaque"), c.FRAME).REST
assert opt(field(session.Vendor, "opaque"), c.OCTET_STRING).SIZE.RANGE.MAX == 65533
for eid in (1, 10415, 65535):
    for sending in (False, True):
        assert bool(rejected(session.Vendor, {"enterprise_id": eid}, sending)) == (eid == 10415)
assert spans(1, [2]) == "overrun" and spans(2, [2]) == "exact"
# Smallest CP F-SEID occupies 17. Account for all containing prefixes.
assert spans(65535, [12, 17, 4, 2, 65500]) == "exact"
assert spans(65535, [12, 17, 4, 2, 65501]) == "overrun"
print("Session: 512 MP/final octet pairs, scoped recovery and vendor boundaries OK")
print("RC1: 4 DescriptorSets, 7 tables, 22 row sites")

# Distinguish bounded receive disposal from an inverse send assertion.
def bounded_prefix(frame, length, available, known):
    if length > available:
        return "overrun"
    if length < known:
        return "short"
    if length > known:
        return "suffix" if frame.IGNORE_SUFFIX else "tail"
    return "exact"


def association_rx(length, available):
    row = lookup(u, "association", length)
    if row.ACTION == c.Row.EMPTY:
        return "remove"
    width = opt(update.Association.DESCRIPTOR.fields_by_number[row.MEMBER], c.BITS)
    assert row.FRAME.LENGTH.REF == "length" and width % 8 == 0
    return bounded_prefix(row.FRAME, length, available, width // 8)


assert [association_rx(n, n) for n in range(6)] == [
    "remove", "short", "short", "short", "exact", "suffix"]
assert association_rx(5, 4) == "overrun"
assert not send_shape(update.Association(length=5, identifier=0))
assert send_shape(update.Association(length=4, identifier=0))
assert opt(field(update.Group, "kind"), c.BITS) == 16
assert lookup(u, "updates", 56).FIRST and lookup(u, "updates", 56).LIMIT == 1
must, = update.Update.DESCRIPTOR.GetOptions().Extensions[c.CHECK]
assert must.TEST_EXPR.ARG[0].MATCH.TEST.PRESENT == "pdr"
assert must.TEST_EXPR.ARG[0].MATCH.CAP == must.TEST_EXPR.ARG[1].U == 1
# No procedure precedence is inferred from this ordered PB projection.
batch = update.Update()
batch.items.add(pdr=3)
batch.items.add().urr.length = 0
batch.items.add().qer.CopyFrom(update.Association(length=4, identifier=0))
batch.items.add().urr.CopyFrom(update.Association(length=4, identifier=11))
restored = update.Update.FromString(batch.SerializeToString())
assert [i.WhichOneof("body") for i in restored.items] == ["pdr", "urr", "qer", "urr"]
assert [i.urr.length for i in restored.items if i.HasField("urr")] == [0, 4]
assert restored.items[2].qer.HasField("identifier")
assert spans(26, [6, 4, 8, 8]) == "exact"

for cls, row, cases in (
    (pdr.LocalFteid, local, {1: 9, 2: 21, 3: 25, 5: 1, 7: 1, 13: 2}),
    (session.FSeid, lookup(s, "session", 57), {1: 25, 2: 13, 3: 29}),
):
    for code, n in cases.items():
        state = flags(cls, code)
        assert not rejected(cls, state, False)
        width = 1 + sum(size for _, size in active_widths(cls, state, False))
        assert width == n
        assert bounded_prefix(row.FRAME, n, n, width) == "exact"
        assert bounded_prefix(row.FRAME, n, n - 1, width) == "overrun"
        assert bounded_prefix(row.FRAME, n - 1, n, width) == "short"
        assert bounded_prefix(row.FRAME, n + 1, n + 1, width) == "suffix"

# A framed but incomplete optional item cannot use the check-failure route.
assert bounded_prefix(local.FRAME, 1, 1, 9) == "short"
assert receive(p, "pdi", [(21, 1, 1, "short_body"), (20, 1, 1, "")]) == ["short_body"]
assert receive(p, "pdi", [(21, 5, 5, "family"), (21, 2, 1, "")]) == [
    "rollback_item", "frame_error"]
print("Bounded receive, retained L=5 send mismatch, mixed IDs and flag lengths OK")
