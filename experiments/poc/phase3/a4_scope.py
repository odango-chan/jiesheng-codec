"""A4 checks against the generated NAS declaration. No runtime or sample replay."""
from collections import Counter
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
        if p == "RegistrationAccept.unavailability_configuration":
            assert (lo, hi) == (1, 4)
            assert a.trace["ca.protocol.nas.v1."+p]["owner_source"]["value_max_octets"] == 4
            hi = 7  # TS 24.301 9.9.3.70, both duration and start time.
        if p == "RegistrationAccept.ciphering_key_data":
            assert lo == 31 and a.trace["ca.protocol.nas.v1."+p]["figure_source"]["value_min_octets"] == 31
            lo = 30  # One non-empty applicability mask. Send still requires 31.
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
    # Explicit profile binding, not a generic default for a false boolean.
    assert pair.adjacent and not pair.one_to_one
    assert list(pair.first_values) == [64] and list(pair.second_values) == [112]
    width = a.rules[a.fact("ServiceLevelAaParameter", "length").length_width_rule_id].length_width
    widths = {c.when_value: c.width for c in width.cases}
    assert (widths[10], widths[64], widths[112]) == (0, 1, 2)
    for p in direct:
        x = a.fact(*p.split("."))
        assert (x.value_min_octets, x.value_max_octets) == (1, 65535)
        assert (x.presence, x.format) == ((1, 6) if p in a.build.AA_SITES else (2, 7))

    def followed_by(row, reverse):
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
        assert followed_by(row, pair.one_to_one) == ok
    assert not followed_by([112], True)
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
            parsed = shape(value)
            assert parsed is not None
            keys = [10] if parsed[0] is None else ([112] if parsed[1] is None else [64, 112])
            assert followed_by(keys, pair.one_to_one)
            assert obligation(parsed, src, typ) == expected
        for h in ("", "400101", "700000", "70000278", "400101a170000178"):
            assert shape(bytes.fromhex(h)) is None
    print("AA: 11 direct and 15 nested origins, forward adjacency, 2 x 8 procedure controls")


# Declared restricted SourceContract fragment. An exclusion belongs to one
# occurrence and an operation, not every reference to the incomplete rule.
UNKNOWN = "R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT"
DELAY = "R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT"
ELEMENT = "R-PACKET-FILTER-COMPONENT-ELEMENT"
QOS = ("PduSessionEstablishmentAccept.authorized_qos_rules",
       "PduSessionModificationCommand.authorized_qos_rules",
       "PduSessionModificationRequest.requested_qos_rules")
PF = "PduSessionModificationRequest.non_3gpp_delay_budget"
OPS = ("decode", "encode")
CUTS = {(p, op): (UNKNOWN, ELEMENT, "unassigned", "type", "value")
        for p in QOS for op in OPS}
CUTS.update({(PF, op): (DELAY, DELAY, "packet_filter_present", "qfi-block", "packet-filter-block")
             for op in OPS})


def restricted(a, pairs):
    rc = a.rc
    incomplete = {k for k, v in a.rules.items() if v.readiness == rc.NAS_RULE_READINESS_INCOMPLETE}
    assert incomplete == {UNKNOWN, DELAY}
    affected = {(p, k) for p, k in pairs if k in incomplete}
    assert affected == {(p, UNKNOWN) for p in (*QOS, PF)} | {(PF, DELAY)}
    entries = {p.split(".")[0] for p, _ in affected}
    assert len(entries) == 3
    known = {a.fact("PacketFilterComponent", d.name).discriminator
             for d in a.messages["PacketFilterComponent"].field if d.name != "unknown"}
    assert len(known) == 25
    delay = "Non3gppDelayBudgetEntry"
    pf = a.boolean_guard(delay, "packet_filters", "packet_filter_present")
    qi = a.boolean_guard(delay, "number_of_qfis", "qfi_present")
    assert a.fact("UnknownPacketFilterComponent", "value").delegation_rule_id == UNKNOWN
    assert not a.rules[UNKNOWN].delegated.boundary_known
    steps = a.rules[DELAY].element_layout.steps
    assert steps[4].condition_rule_id == a.fact(delay, "packet_filters").condition_rule_id
    assert steps[4].steps[0].element_layout_rule_id == "R-PACKET-FILTER-LIST-LAYOUT"
    assert steps[3].condition_rule_id == a.fact(delay, "number_of_qfis").condition_rule_id
    assert a.fact(delay, "non_3gpp_delay_budget_value").bit_width == 16
    count_field = a.fact(delay, "number_of_qfis")
    assert count_field.bit_width == 8 and count_field.value_source == "derived"
    count = a.rules[count_field.count_rule_id].count
    assert count.default_source == rc.NAS_COUNT_SOURCE_ENCODED_ELEMENT_COUNT
    assert count.list_field.field == "qfis" and (count.min_count, count.max_count) == (0, 255)

    def admit(owner, op, mode, declarations):
        # Checks these two availability obligations only. All references have
        # already been resolved (including the dominated unknown-value edge).
        need = {p for p, k in affected if p.split(".")[0] == owner}
        if mode == "full":
            return None if need else {}
        active = {p: v for (p, direction), v in declarations.items()
                  if direction == op and p.split(".")[0] == owner}
        if mode != "restricted" or active.keys() != need:
            return None
        result = {}
        for p, (body, layout, selector, after, before) in active.items():
            if (p, body) not in affected:
                return None
            seq = [s.id for s in a.rules[layout].element_layout.steps]
            if (p, DELAY) in affected:
                if (layout, body, selector) != (DELAY, DELAY, steps[1].field):
                    return None
                if (after, before) != (seq[3], seq[4]):
                    return None
                result[p] = ("delay", "flags", "count", "qfi", "pfpi", body)
            else:
                if (layout, body, selector) != (ELEMENT, UNKNOWN, "unassigned"):
                    return None
                if (after, before) != (seq[0], seq[1]):
                    return None
                result[p] = (seq[0], "select", body)
        return result

    programs = {}
    for owner in entries:
        for op in OPS:
            assert admit(owner, op, "full", CUTS) is None
            plan = admit(owner, op, "restricted", CUTS)
            assert plan
            for p, code in plan.items():
                programs[p, op] = code
                rest = CUTS.copy()
                k = p, op
                body, layout, sel, after, before = rest.pop(k)
                assert admit(owner, op, "restricted", rest) is None
                for bad in [(body, layout, sel, before, "end"), (body, layout, "always", after, before),
                            (body, layout, sel, "start", after), ("absent", layout, sel, after, before),
                            CUTS[QOS[0] if p == PF else PF, op]]:
                    assert admit(owner, op, "restricted", {**rest, k: bad}) is None
    assert programs.keys() == CUTS.keys()
    assert admit("AuthenticationRequest", "decode", "full", CUTS) == {}

    # Execute only the projected prefix. Decode reads bytes on demand. Encode
    # measures supplied members before any write. No operation requests a suffix.
    def execute(p, op, raw, value, budget):
        pos = spent = 0
        staged, history = [], []

        def stop(reason, event):
            staged.clear()
            return reason, p, op, event, pos, spent, tuple(history), tuple(staged)

        def charge(event):
            nonlocal spent
            if spent == budget:
                return False
            spent += 1
            history.append(event)
            return True

        n = 0
        for event in programs[p, op]:
            if event in ("count", "qfi") and not flags & qi:
                continue
            if event in incomplete:
                if not charge(event):
                    return stop("Budget", event)
                return stop("Unsupported", event)
            for i in range(n if event == "qfi" else 1):
                if not charge(event):
                    return stop("Budget", event)
                if event == "select":
                    if tag in known:
                        return stop("Continue", event)
                    continue
                if event == "pfpi":
                    if not flags & pf:
                        return stop("Continue", event)
                    continue
                width = 2 if event == "delay" else 1
                if op == "decode":
                    if pos+width > len(raw):
                        return stop("Short", event)
                    item = int.from_bytes(raw[pos:pos+width], "big")
                else:
                    if event == "count":
                        item = len(value.get("qfis", ()))
                    elif event == "qfi":
                        item = value["qfis"][i].get("qfi")
                    else:
                        item = value.get(event)
                    if item is None:
                        return stop("Missing", event)
                    if not 0 <= item < 256**width:
                        return stop("Invalid", event)
                pos += width
                staged.append(item)
                if event == "flags":
                    flags = item
                elif event == "type":
                    tag = item
                elif event == "count":
                    n = item
        raise AssertionError("fall-through")

    # Independent source traces give the next event and its pre-charge cursor.
    # Include the final Unsupported charge. Failure never publishes staged data.
    base = [("delay", 0), ("flags", 2)]
    q = base + [("count", 3), ("qfi", 4)]
    cases = [
        ("fe", {"type": 254}, [("type", 0), ("select", 1), (UNKNOWN, 1)], 1, "Unsupported"),
        ("01", {"type": 1}, [("type", 0), ("select", 1)], 1, "Continue"),
        ("", {}, [("type", 0)], 0, "Short"),
        ("000101", {"delay": 1, "flags": 1}, base+[("pfpi", 3), (DELAY, 3)], 3, "Unsupported"),
        ("000100", {"delay": 1, "flags": 0}, base+[("pfpi", 3)], 3, "Continue"),
        ("000103", {"delay": 1, "flags": 3, "qfis": [{}]*256}, base+[("count", 3)], 3, "Short"),
        ("0001030101", {"delay": 1, "flags": 3, "qfis": [{"qfi": 1}]},
         q+[("pfpi", 5), (DELAY, 5)], 5, "Unsupported"),
        ("0001020101", {"delay": 1, "flags": 2, "qfis": [{"qfi": 1}]}, q+[("pfpi", 5)], 5, "Continue"),
        ("0001030201", {"delay": 1, "flags": 3, "qfis": [{"qfi": 1}, {}]}, q+[("qfi", 5)], 5, "Short")]
    tests = 0
    for raw, fields, trace, end, kind in cases:
        for p in ((PF,) if trace[0][0] == "delay" else QOS):
            for op in OPS:
                code = "Missing" if kind == "Short" and op == "encode" else kind
                if raw == "000103" and op == "encode":
                    # Decode lacks the count octet. Encode fails at the same
                    # event because the derived count would exceed 255.
                    code = "Invalid"
                for b in range(len(trace)+1):
                    failure = b < len(trace)
                    name, at = trace[b if failure else -1]
                    expected = ("Budget" if failure else code, p, op, name, at if failure else end,
                                b, tuple(k for k, _ in trace[:b]), ())
                    assert execute(p, op, bytes.fromhex(raw), fields, b) == expected
                    if code == "Unsupported":
                        assert execute(p, op, bytes.fromhex(raw+"fe01"), dict(fields, value=object()), b) == expected
                    tests += 1
    # A present empty list derives zero without reading an element.
    empty = {"delay": 1, "flags": 3, "qfis": []}
    assert execute(PF, "encode", None, empty, 5)[:6] == ("Unsupported", PF, "encode", DELAY, 4, 5)
    assert tests == 118
    assert execute(QOS[0], "encode", None, {"type": 256}, 4)[0] == "Invalid"
    print("Restricted: 3 Full exclusions per direction, 8 site/operation cuts, 48 load negatives,",
          tests, "prefix observations plus suffix and invalid-tag controls")


def run(a):
    pairs = paths(a, rows(a))
    aa(a, pairs)
    restricted(a, pairs)
    return pairs
