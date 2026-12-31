"""A4 checks against the generated NAS declaration. No runtime or sample replay."""
from collections import Counter, defaultdict
from functools import cache


def rows(a):
    # Reuse the original DOCX extraction, including its printed caption anomalies.
    source = a.prior("schema-fields-v8.csv")
    expected = {(r["ts_caption"], int(r["ts_data_row"])): r for r in source}
    assert len(expected) == len(source) == 669
    captions = {r["message_table"]: r["ts_caption"] for r in source}
    assert len(captions) == len(set(captions.values())) == 58
    assert sum(k != v for k, v in captions.items()) == 9
    assert sum(r["ts_caption"] != r["message_table"] for r in source) == 50
    found = {}
    extra = "PduSessionModificationRequest.unknown_information_elements"
    for m in a.messages.values():
        if not m.options.HasExtension(a.rc.MESSAGE):
            continue
        meta = m.options.Extensions[a.rc.MESSAGE]
        caption = captions[meta.table]
        order = []
        for d in m.field:
            if m.name+"."+d.name == extra:
                assert d.number == 100 and a.fact(m.name, d.name).decoder_only
                continue
            x = a.fact(m.name, d.name)
            order.append(x.encoding_order)
            key = (caption, x.encoding_order)
            assert key not in found
            found[key] = m.name, d, x, meta
        assert order == list(range(1, len(order)+1)), (m.name, order)
    assert expected.keys() == found.keys(), sorted(expected.keys() ^ found.keys())[:5]
    counts = Counter()
    for key, r in expected.items():
        m, d, x, meta = found[key]
        p = m+"."+d.name
        assert (p, d.number, meta.direction) == (r["field_path"], int(r["field_number"]), r["direction"]), p
        assert x.presence == {"M": 1, "O": 2, "C": 3}[r["presence"]] and x.condition_rule_id == r["condition"]
        fmt, cat = r["frame"].rsplit("-", 1)
        assert x.format == getattr(a.v8, "NAS_IE_FORMAT_"+fmt.replace("-", "_")), p
        if cat != "tail":
            assert x.category == int(cat), p
        assert x.HasField("iei") == bool(r["iei_decimal"])
        assert (x.iei, x.iei_width_bits) == (int(r["iei_decimal"] or 0), int(r["iei_bits"] or 0))
        assert [(y.iei, y.condition_rule_id) for y in x.alternate_iei] == (
            [(int(r["aliases_decimal"]), r["alias_rules"])] if r["aliases_decimal"] else []), p
        if d.type_name in a.ies and r["role"].endswith("_IE"):
            assert (d.type_name.split(".")[-1], a.ies[d.type_name].clause) == (r["type"], r["ts_type_clause"]), p
            counts["IE"] += 1
        if cat == "tail":
            assert r["table_check"] == "TEST_MODE_NOTE" and r["ts_length"] == "3-n"
            assert x.value_min_octets == 2
            continue
        if r["ts_length"] == "1/2":
            assert x.value_bits == 4 and fmt == "V", p
            counts["half"] += 1
            continue
        tag = int(x.iei_width_bits == 8)
        overhead = tag + x.length_indicator
        ends = r["ts_length"].split("-")
        lo = int(ends[0])-overhead
        hi = int(ends[-1])-overhead if ends[-1] != "n" else None
        if p in a.build.AA_SITES:
            assert lo == 3
            lo = 1
        if x.length_indicator:
            cap = 256**x.length_indicator-1
            if hi is not None and hi > cap:
                assert p in a.build.PREFIX_SITES
                counts["capacity"] += 1
            hi = cap if hi is None else min(hi, cap)
        assert (x.value_min_octets, x.value_max_octets) == (lo, hi), (p, lo, hi, x)
        counts["open" if ends[-1] == "n" else "finite"] += 1
    assert counts == Counter(IE=427, half=102, capacity=4, finite=519, open=47), counts
    print("A4 reverse: 58 captions, 669 unique table coordinates, 427 IE references,", dict(counts))
    return {m+"."+d.name for m, d, *_ in found.values()} | {extra}


def paths(a, origins):
    def refs(x):
        hits = Counter()
        a.build.graph(x, a.rules, hits)
        return set(hits)

    def nested(m, d):
        yield from refs(a.fact(m, d.name))
        if d.type == d.TYPE_MESSAGE:
            yield from subtree(d.type_name.split(".")[-1])

    @cache
    def subtree(m):
        msg = a.messages[m]
        hits = set()
        for ext in (a.rc.IE, a.rc.STRUCTURE):
            if msg.options.HasExtension(ext):
                hits.update(refs(msg.options.Extensions[ext]))
        for d in msg.field:
            hits.update(nested(m, d))
        return hits

    edges = {k: refs(v) for k, v in a.rules.items()}
    table = a.prior("schema-paths-v8.csv")
    want = {(r["origin"], r["rule_id"]) for r in table}
    assert len(want) == len(table) == 2148
    # Include all IE types not reached by a message, even those without rules.
    standalone = {k.split(".")[-1] for k in a.ies}
    visited = set()

    def walk(m):
        if m in visited:
            return
        visited.add(m)
        standalone.discard(m)
        for d in a.messages[m].field:
            if d.type == d.TYPE_MESSAGE:
                walk(d.type_name.split(".")[-1])

    for m in {p.split(".")[0] for p in origins}:
        walk(m)
    actual = set()
    for p in origins | standalone:
        if p in standalone:
            todo = list(subtree(p))
        else:
            m, f = p.split(".")
            todo = list(nested(m, a.field(m, f)))
        while todo:
            rid = todo.pop()
            if (p, rid) not in actual:
                actual.add((p, rid))
                todo.extend(edges[rid])
    assert want == actual, (len(actual), sorted(want-actual)[:3], sorted(actual-want)[:3])
    print("A4 reverse: 2148 origin-rule pairs, missing 0, extra 0")
    return actual


def aa(a, pairs):
    rid = a.fact("ServiceLevelAaContainer", "parameters").consistency_rule_id
    assert rid == "R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING"
    direct = {".".join(p) for p in a.uses("ServiceLevelAaContainer")}
    roots = {p for p, k in pairs if k == rid}
    assert len(direct) == 11 and direct <= roots and len(roots-direct) == 15
    assert all(p.endswith(".extended_protocol_configuration_options") for p in roots-direct)
    pair = a.rules[rid].consistency.sequence_pairing
    assert (pair.list_field.message, pair.list_field.field, pair.discriminator_field) == (
        "ca.protocol.nas.v1.ServiceLevelAaContainer", "parameters", "parameter_type")
    assert pair.adjacent and not pair.one_to_one
    assert list(pair.first_values) == [64] and list(pair.second_values) == [112]
    width = a.rules[a.fact("ServiceLevelAaParameter", "length").length_width_rule_id].length_width
    widths = {c.when_value: c.width for c in width.cases}
    assert (widths[10], widths[64], widths[112]) == (0, 1, 2)
    for p in direct:
        x = a.fact(*p.split("."))
        assert (x.value_min_octets, x.value_max_octets) == (1, 65535)
        assert (x.presence, x.format) == ((1, 6) if p in a.build.AA_SITES else (2, 7))

    def adjacent(row, reverse):
        for i, k in enumerate(row):
            if k in pair.first_values and (i+1 == len(row) or row[i+1] not in pair.second_values):
                return False
            if reverse and k in pair.second_values and (not i or row[i-1] not in pair.first_values):
                return False
        return True

    # Check wire adjacency before locally ignoring anything. Do not turn the
    # result into a whole-message receive disposition.
    for row, ok in [([10], True), ([112], True), ([64, 112], True), ([64], False),
                    ([112, 64], False), ([64, 10, 112], False), ([64, 0x60, 112], False)]:
        assert adjacent(row, pair.one_to_one) == ok
    assert not adjacent([112], True)
    # Only the selected single-payload shapes and the one-octet A1 witness.
    def shape(data):
        if data == b"\xa1" and widths[data[0] >> 4] == 0:
            return (None, None)
        tag = None
        if data[:1] == b"\x40":
            if data[:3] not in (b"\x40\x01\x01", b"\x40\x01\x02"):
                return None
            tag, data = data[2], data[3:]
        start = 1 + widths[112]
        if data[:1] != b"\x70" or len(data) <= start or int.from_bytes(data[1:start], "big") != len(data)-start:
            return None
        return data[start:], tag

    def obligation(value, supplied, associated):
        # Separate procedure evidence: DN/NEF for Command, upper layer and
        # the previously received Command type for Complete.
        if supplied is None:
            return "NOT_TRIGGERED"
        return value is not None and value[0] == supplied and (associated is None or value[1] == associated)

    for p in a.build.AA_SITES:
        owner, leaf = p.split(".")
        assert not a.field(owner, leaf).options.Extensions[a.rc.SEND]
        for h, src, typ, expected in [
                ("a1", None, None, "NOT_TRIGGERED"), ("a1", b"x", None, False),
                ("70000178", b"x", None, True), ("70000178", b"y", None, False),
                ("70000178", b"x", 1, False), ("40010170000178", b"x", 1, True),
                ("40010270000178", b"x", 1, False), ("40010270000178", b"x", 2, True)]:
            value = bytes.fromhex(h)
            x = a.fact(owner, leaf)
            assert x.value_min_octets <= len(value) <= x.value_max_octets
            assert shape(value) is not None and obligation(shape(value), src, typ) == expected
        for h in ("", "400101", "700000", "70000278", "400101a170000178"):
            assert shape(bytes.fromhex(h)) is None
    print("AA: 11 direct and 15 nested origins, forward adjacency, 2 x 8 procedure controls")


def run(a):
    aa(a, paths(a, rows(a)))
