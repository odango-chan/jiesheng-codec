"""Finite NEWNAS v0.5 rev.34 witnesses. No runtime, timers or protocol defaults.

Structural checks use the generated descriptor and generated PB classes in
newnas_checks. The interval model below tests necessary conditions only.
"""
from collections import Counter
from hashlib import sha256
from itertools import permutations
import json
from struct import pack


def part(data, flag=2, offset=0, *, key=0x0100, pti=7, pid=9):
    # Independent §5.1 input, not produced by the candidate measurement.
    return pack(">HHBHBH", key, len(data)+6, pti, pid, flag, offset)+data


def ap(prefix, *parts):
    value = b"".join(parts)
    return prefix+b"\x02\x71"+pack(">H", len(value))+value


def presence(a):
    # OI-01/02. Compare both directions to the independent use table.
    tags = {16: b"\x10\x01\x80", 24: b"\x18\x01\xfe", 113: a.framed(part(b"x"))}
    counts = Counter()
    for code, root, slots in [
            (225, a.ul, [(16, 1, "ue_capability"), (24, 1, "os_type"), (113, 2, "ap_container")]),
            (226, a.dl, [(16, 1, "network_capability"), (113, 2, "ap_container")])]:
        directory = a.directories[code]
        assert set(directory) == {s[0] for s in slots}
        for order, (tag, allowed, field) in enumerate(slots, 5):
            mid, name, opt = directory[tag]
            assert (mid, name, opt.encoding_order) == (allowed, field, order)
            assert opt.presence == a.v6.NAS_IE_PRESENCE_OPTIONAL
            assert a.rules[opt.condition_rule_id].readiness == a.v6.NAS_RULE_READINESS_EXECUTABLE
        for mid in (1, 2):
            header = root+bytes([mid])
            for mask in range(1 << len(slots)):
                chosen = [t for i, t in enumerate(slots) if mask & (1 << i)]
                raw = header+b"".join(tags[tag] for tag, _, _ in chosen)
                state, parsed = a.project(raw)
                author = a.roundtrip(header)
                for tag, expected, field in reversed(chosen):
                    sample = a.roundtrip(root+bytes([expected])+tags[tag])
                    getattr(author, field).CopyFrom(getattr(sample, field))
                if any(expected != mid for _, expected, _ in chosen):
                    assert (state, parsed) == ("ID", None) and a.reframe(author) is None
                    counts["wrong_guard"] += 1
                else:
                    assert state == "OK" and parsed == author and a.reframe(author) == raw
                    counts["structural"] += 1
                    if mid == 2 and not parsed.HasField("ap_container"):
                        counts["no_ap_procedure"] += 1
    assert counts == {"structural": 10, "wrong_guard": 14, "no_ap_procedure": 2}
    for value in range(256):
        m = a.roundtrip(a.ul+bytes([1, 24, 1, value]))
        assert m.HasField("os_type") and m.os_type.value == bytes([value])
    # OI-06. A terminal fault must not publish the known prefix or hunt for
    # another header. Unknown ID dispatch precedes any attempted IE parsing.
    for prefix in (a.ul, a.dl):
        assert a.project(prefix+b"\x03\x71") == ("UNSUPPORTED", None)
        for tag in (0x11, 0x7e, 0x81, 0xff):
            raw = prefix+b"\x01"+tags[16]+bytes([tag])+tags[24]
            assert a.project(raw) == ("UNSUPPORTED", None)
        assert a.project(prefix+b"\x01"+tags[16]*2+b"\xff") == ("DUPLICATE", None)
    assert a.project(a.ul+b"\x01"+tags[24]+tags[16]+b"\xff") == ("UNSUPPORTED", None)
    print("NEWNAS A4 presence: 24 subsets, 10 structural, 14 incompatible, 2 bare AP IDs,"
          " 256 OS bytes, ordered output and strict unknown suffixes")
    return dict(counts)


def envelopes(a):
    # OI-03/05/07. Check the declaration before using independently chosen bytes.
    entry = a.types["NewNasApContainer"].field[0].options.Extensions[a.v6.nas]
    assert entry.repetition == a.v6.NAS_IE_REPETITION_REPEATED_REQUIRED
    for code in (225, 226):
        opt = a.directories[code][113][2]
        assert opt.format == a.v6.NAS_IE_FORMAT_TLV_E and opt.length_indicator == 2
    f = a.body.field[-1]
    assert f.name == "payload" and f.proto3_optional
    p = f.options.Extensions[a.v6.nas]
    assert p.presence == a.v6.NAS_IE_PRESENCE_MANDATORY and p.value_source == "delegated"
    assert a.rules[p.delegation_rule_id].delegated.value_domain_delegated
    for i, width in enumerate((8, 16, 8, 16)):
        x = a.body.field[i].options.Extensions[a.v6.nas]
        assert (x.bit_width, x.value_min, x.value_max) == (width, 0, (1 << width)-1)
    for key in (0x0100, 0x0200, 0x0300, 0x1000):
        raw = ap(a.dl, part(b"", key=key), part(b"\xff"))
        msg = a.roundtrip(raw)
        obj = msg.ap_container.entries[0]
        v = getattr(obj, obj.WhichOneof("body"))
        assert v.HasField("payload") and v.payload == b""
        assert a.result(obj, True) == "OUTSIDE_COMPLETE"
        v.ClearField("payload")
        assert not v.HasField("payload") and a.reframe(msg) is None
        v.payload = b""
        assert a.reframe(msg) == raw
    # 00, 02 and 04 remain structural even at nonzero offset. Unconfirmed
    # combinations have no reframe or partial decode path.
    for flag in (0, 2, 4):
        msg = a.roundtrip(ap(a.dl, part(b"\xc3", flag, 65535, pti=255, pid=65535, key=4096)))
        e = msg.ap_container.entries[0]
        assert a.result(e, True) == "OUTSIDE_COMPLETE"
        assert e.error.fragment_offset+len(e.error.payload) == 65536
        for name, bad in (("flags", 6), ("fragment_offset", 65536), ("pti", 256), ("payload_id", 65536)):
            prev = getattr(e.error, name)
            setattr(e.error, name, bad)
            assert a.reframe(msg) is None
            setattr(e.error, name, prev)
    # At V=65535 there is room for 65535-10*k payload bytes over k entries.
    # An independently valid inner length cannot waive the outer sum.
    for k in (2, 3, 32, 6553):
        for fill in (65534, 65535):
            parts = [part(b"")]*(k-1)+[part(bytes(fill-10*k))]
            raw = ap(a.ul, *parts)
            assert raw[5:7] == pack(">H", fill)
            msg = a.roundtrip(raw)
            assert len(msg.ap_container.entries) == k
            assert a.project(raw[:-1]) == ("SHORT", None)
            msg.ap_container.entries[-1].intent.payload += bytes(65536-fill)
            assert a.reframe(msg) is None
    for n in (65526, 65529):
        # Entry length 65532 or 65535, inside the scalar range. Even the
        # largest possible outer slice cannot contain that entry.
        assert a.project(ap(a.dl, part(bytes(n))[:65535])) == ("ENTRY", None)
    many = a.roundtrip(ap(a.ul, *([part(b"")]*6553)))
    many.ap_container.entries.add().CopyFrom(many.ap_container.entries[0])
    assert a.reframe(many) is None
    for flag, offset in [(4, 0), (0, 0), (0, 2), (2, 2)]:
        obj = a.roundtrip(ap(a.dl, part(b"OK", flag, offset, key=4096))).ap_container.entries[0]
        assert a.result(obj, True) == "OUTSIDE_COMPLETE"
    print("NEWNAS A4 extents: 4 absent vs explicit empty, multi-entry sums 65534/65535/65536,"
          " 6553/6554 entries, inner length 65535, offset end 65536")


def cover(a, frames, expected, direction):
    """Offline, single-lane model. Return a byte witness only for a clean cover.

    One UE and outstanding pair are supplied by the test, never the codec.
    Assume zero origin for this experiment. No duplicate or overlap policy,
    retry, transaction eviction or timeout duration is selected by this test.
    """
    selected = []
    for ue, raw in frames:
        state, msg = a.project(raw)
        if state != "OK" or a.reframe(msg) != raw or not msg.HasField("ap_container"):
            return "FRAME", None
        for e in msg.ap_container.entries:
            body = getattr(e, e.WhichOneof("body"))
            if (ue, body.pti, body.payload_id) != expected or msg.message_type != direction:
                return "UNRELATED", None
            if e.entry_type == 4096 and direction != 226:
                return "DIRECTION", None
            if not body.payload:
                return "EMPTY", None
            selected.append((e.entry_type, body))
    if not selected:
        return "GAP", None
    if len({key for key, _ in selected}) != 1:
        return "TYPE_CHANGE", None
    if direction == 225 and len(selected) > 32:
        return "UL_COUNT", None
    pieces = [b for _, b in selected]
    if any(b.flags == 2 for b in pieces):
        if len(pieces) != 1 or pieces[0].fragment_offset:
            return "MIXED", None
    elif sum(b.flags == 0 for b in pieces) != 1:
        return "FINAL", None
    # An end is an integer, not another 16-bit field. Reject ambiguous
    # covers before materializing even an initial prefix.
    end = 0
    ordered = sorted(pieces, key=lambda b: b.fragment_offset)
    for i, b in enumerate(ordered):
        if b.fragment_offset != end:
            return ("GAP" if b.fragment_offset > end else "OVERLAP"), None
        if (b.flags == 4) != (i+1 < len(ordered)):
            return "FINAL_ORDER", None
        end += len(b.payload)
    payload = b"".join(b.payload for b in ordered)
    assert len(payload) == end
    if selected[0][0] == 4096:
        try:
            payload.decode("utf-8")
        except UnicodeDecodeError:
            return "BAD_TEXT", None
        return "ERROR", payload
    return "COVER", payload


def fragments(a):
    transaction = ("ue-a", 7, 9)
    def frame(data, flag, offset, *, ue="ue-a", prefix=a.ul, **opts):
        return ue, ap(prefix, part(data, flag, offset, **opts))

    def evaluate(*frames, direction=225):
        return cover(a, frames, transaction, direction)

    start = frame(b"AB", 4, 0)
    middle = frame(b"CD", 4, 2)
    final = frame(b"E", 0, 4)
    for order in permutations([start, middle, final]):
        assert evaluate(*order) == ("COVER", b"ABCDE")
        for i in (1, 2):
            assert evaluate(*order[:i])[1] is None
    # All nonempty partitions of a five-octet binary payload, including
    # splits inside a multibyte sequence. Compare against the original,
    # independently of the sorted-interval algorithm.
    original = bytes.fromhex("00e282acff")
    examined = 0
    for mask in range(1, 16):
        bounds = [0]+[i+1 for i in range(4) if mask & (1 << i)]+[5]
        pieces = [frame(original[i:j], 4 if j < 5 else 0, i)
                  for i, j in zip(bounds, bounds[1:])]
        for order in permutations(pieces):
            assert evaluate(*order) == ("COVER", original)
            assert evaluate(*order[:-1])[1] is None
            examined += 1
    assert examined == 260
    # Verify the byte lanes are entry-specific, not indexed by NAS PDU.
    pair = ("ue-a", ap(a.ul, part(b"CD", 4, 2), part(b"AB", 4, 0)))
    assert evaluate(final, pair) == ("COVER", b"ABCDE")
    for status, frames in [
        ("FINAL", [start, middle]), ("FINAL", [start, frame(b"CD", 0, 2), final]),
        ("GAP", [start, final]), ("GAP", [middle, final]),
        ("FINAL_ORDER", [frame(b"AB", 0, 0), middle]),
        ("OVERLAP", [start, start, middle, final]),
        ("OVERLAP", [start, frame(b"XX", 4, 0), middle, final]),
        ("OVERLAP", [start, frame(b"BC", 4, 1), final]),
        ("EMPTY", [start, frame(b"", 0, 2)]),
        ("MIXED", [frame(b"AB", 2, 2)]),
        ("MIXED", [start, frame(b"CDE", 2, 2)]),
        ("TYPE_CHANGE", [start, frame(b"CD", 4, 2, key=0x0102), final]),
        ("UNRELATED", [start, frame(b"CD", 4, 2, ue="ue-b"), final]),
        ("UNRELATED", [start, frame(b"CD", 4, 2, pti=8), final]),
        ("UNRELATED", [start, frame(b"CD", 4, 2, pid=10), final]),
        ("UNRELATED", [start, frame(b"CD", 4, 2, prefix=a.dl), final]),
        ("FRAME", [start, middle, ("ue-a", final[1][:-1])]),
        ("FRAME", [pair, ("ue-a", ap(a.ul, part(b"E", 0, 4), part(b"F")[:-1]))]),
        ("DIRECTION", [frame(b"OK", 2, 0, key=4096)]),
    ]:
        assert evaluate(*frames) == (status, None), status

    # §5.5. A second request is distinct from a continuation. It cannot
    # reuse an outstanding pair on this UE. No timeout or reuse grace guessed.
    def admit(active, request):
        ue, wire = request
        msg = a.roundtrip(wire)
        assert msg.message_type == 225
        e, = msg.ap_container.entries
        b = getattr(e, e.WhichOneof("body"))
        key = (ue, b.pti, b.payload_id)
        if key in active:
            return False
        active.add(key)
        return True

    pending = set()
    assert admit(pending, start) and transaction in pending
    assert not admit(pending, frame(b"NEW", 2, 0, key=0x0300))
    assert admit(pending, frame(b"NEW", 2, 0, ue="ue-b"))
    assert admit(pending, frame(b"NEW", 2, 0, pid=10))
    assert len(pending) == 3
    # A clean reply is linked by pair, not by echoing the request's type.
    def reply(*frames):
        assert transaction in pending
        return evaluate(*frames, direction=226)

    assert reply(frame(b"OK", 2, 0, prefix=a.dl, pid=10)) == ("UNRELATED", None)
    err_a = frame(b"\xe2", 4, 0, prefix=a.dl, key=4096)
    err_b = frame(b"\x82\xac", 0, 1, prefix=a.dl, key=4096)
    assert reply(err_a) == ("FINAL", None)
    assert reply(err_b, err_a) == ("ERROR", b"\xe2\x82\xac")
    assert reply(err_a, frame(b"\xff", 0, 1, prefix=a.dl, key=4096)) == ("BAD_TEXT", None)
    assert reply(frame(b"OK", 2, 0, prefix=a.dl, key=4096)) == ("ERROR", b"OK")

    for count in (31, 32, 33):
        ul = [frame(bytes([i]), 0 if i+1 == count else 4, i) for i in range(count)]
        expected = ("COVER", bytes(range(count))) if count <= 32 else ("UL_COUNT", None)
        assert evaluate(*reversed(ul)) == expected
    # A single AP may contain more than 32 distinct entries. The UL
    # fragment count applies to the payload, not to the header or IE.
    distinct = a.roundtrip(ap(a.ul, *(part(b"x", pid=i) for i in range(33))))
    assert len(distinct.ap_container.entries) == 33

    # Use the DL example policy solely to construct inputs below either
    # interpretation of 64 KB. It is not a limit on the UL or the IE.
    for size, count in [(1499, 1), (1500, 1), (1501, 2), (3000, 2), (3001, 3), (48001, 33)]:
        raw = bytes(i % 251 for i in range(size))
        blocks = [frame(raw[i:i+1500], 2 if size <= 1500 else 4 if i+1500 < size else 0,
                        i, prefix=a.dl) for i in range(0, size, 1500)]
        assert len(blocks) == count and reply(*reversed(blocks)) == ("COVER", raw)
        if count > 1:
            assert reply(*blocks[:-1])[1] is None
    # Arithmetic witness only. The wire bounds do not define a global
    # reassembly ceiling. The end must not wrap onto the first octet.
    assert evaluate(frame(bytes(65525), 4, 0), frame(bytes(10), 4, 65525),
                    frame(b"Z", 0, 65535)) == ("COVER", bytes(65535)+b"Z")
    # Dropping the octet at zero must leave a gap even with a high end.
    assert evaluate(frame(bytes(65524), 4, 1), frame(bytes(10), 4, 65525),
                    frame(b"Z", 0, 65535)) == ("GAP", None)
    print("NEWNAS A4 offline only: 6 permutations and 12 prefixes, 260 partition orders and cuts, 19 no-delivery controls,"
          " UL 31/32/33, DL 1499/1500/1501/3000/3001/48001, split error UTF-8,"
          " end 65536. Protocol reassembly BLOCKED. Live E2E NOT_RUN.")


def run(a):
    counts = presence(a)
    envelopes(a)
    fragments(a)
    scope = [
        ("3.3,6.1-6.3", "optional guards", "mandatory presence"),
        ("4.3", "opaque UL octet", "OS code assignments"),
        ("5.4", "exact 00/02/04", "other combinations and mixed use"),
        ("5.4-5.5,8.3,10.2", "offline coverage only", "origin, duplicate, overlap, gaps and timeout policy"),
        ("5.5,9.2", "UL 32 historical, empty extent", "UL sizes and empty permission"),
        ("3.4,4.1", "strict subset", "general receiver recovery"),
        ("5.2,5.5", "nested wire capacity", "protocol and assembled maxima"),
    ]
    record = {
        "source": {"draft": "0.5", "revision": 34}, "profile": "NEWNAS RC1",
        "descriptor_sha256": sha256((a.folder/"candidate.pb").read_bytes()).hexdigest(),
        "presence": counts, "finite_projections": "PASS", "protocol_reassembly": "BLOCKED",
        "live_e2e": "NOT_RUN", "complete_acceptance": False,
        "issues": [{"id": f"OI-{i:02d}", "clauses": refs, "status": "BLOCKING",
                    "checked": checked, "open": remaining}
                   for i, (refs, checked, remaining) in enumerate(scope, 1)],
    }
    (a.folder/"a4-review.json").write_text(json.dumps(record, indent=2)+"\n", encoding="utf-8", newline="\n")
