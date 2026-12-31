"""Small SourceContract -> IR -> indexed plan witnesses on generated RC1.

Only the explicitly selected operations have meaning here. The source
facts are extracted by the two existing descriptor probes in separate
processes. This is neither a generic Load nor an executable codec.
"""
from copy import deepcopy
from hashlib import sha256
import json
import os
from pathlib import Path

from google.protobuf import descriptor_pb2 as pb
from source_spans import FIXED


def node(owner, field, clause, op, children=(), **binding):
    return {"path": owner+"."+field.name, "pb": field.number, "clause": clause,
            "op": op, "children": list(children), "binding": binding}


def reachable(graph, roots):
    active, done = set(), set()

    def visit(key):
        assert key in graph and key not in active
        if key in done:
            return
        active.add(key)
        for child in graph[key]["children"]:
            visit(child)
        active.remove(key)
        done.add(key)
    for root in roots:
        visit(root)
    assert done == graph.keys()


def lower(facts, roots):
    # Normalize explicit field roles to a local constructor graph. Preserve
    # slot identity even when different callers share the same value node.
    kinds = {"bytes": "C1", "bits": "C1", "sequence": "C2", "bounded": "C3",
             "arm": "C4", "end_repeat": "C6", "count_repeat": "C6"}
    ir = {}
    for key, f in facts.items():
        ir[key] = dict(constructor=kinds[f["op"]], source=key, role=f["op"],
                       children=list(f["children"]), binding=deepcopy(f["binding"]))
    reachable(ir, roots)
    return ir


def index(ir, roots):
    # Stable child-first postorder. Use indices only within this artifact.
    order, ids = [], {}
    def put(k):
        if k not in ids:
            item = ir[k]
            children = [put(v) for v in item["children"]]
            ids[k] = len(order)
            order.append(dict(origin=k, kind=item["constructor"], role=item["role"],
                              calls=children, args=deepcopy(item["binding"])))
        return ids[k]
    return dict(roots=[put(k) for k in roots], slots=order)


def verify(facts, roots, ir, plan):
    reachable(ir, roots)
    assert set(facts) == set(ir)
    for k, f in facts.items():
        item = ir[k]
        assert item["source"] == k and f["op"] == item["role"]
        assert f["op"] in {"C1": ("bytes", "bits"), "C2": ("sequence",), "C3": ("bounded",),
                            "C4": ("arm",), "C6": ("end_repeat", "count_repeat")}[item["constructor"]]
        assert item["binding"] == f["binding"] and item["children"] == f["children"]
    slots = plan["slots"]
    assert len(slots) == len(ir)
    assert [s["origin"] for s in slots] == list(dict.fromkeys(s["origin"] for s in slots))
    assert set(s["origin"] for s in slots) == set(ir)
    assert all(0 <= n < len(slots) for n in plan["roots"])
    assert [slots[i]["origin"] for i in plan["roots"]] == roots
    for i, s in enumerate(slots):
        assert all(0 <= child < i for child in s["calls"])
        key = s["origin"]
        assert ir[key] == dict(source=key, constructor=s["kind"], role=s["role"],
                               children=[slots[j]["origin"] for j in s["calls"]], binding=s["args"])


def join(record, snapshot, original, options):
    # The evidence file from the snapshot job uses precisely this field
    # identity. Compare original and generated descriptors independently.
    blob = original.read_bytes()
    digest = sha256(blob).hexdigest()
    assert digest == FIXED[snapshot][0]
    record["snapshot_fds"] = digest
    assert record["descriptor"] == {
        "NAS": "28433c3102e0f91b40babd4c5b99bf39a641e5cda2221f13c506f11059cbc55e",
        "NEWNAS": "3c67a81a02c6173e8e83c6bb62474abdbde1f77126f70f5c25207d2cadfeeadd",
    }[snapshot]
    wanted = {f["path"] for f in record["facts"].values()}
    lookup = {}
    for file in pb.FileDescriptorSet.FromString(blob).file:
        if file.package != "ca.protocol.nas.v1":
            continue
        for msg in file.message_type:
            for f in msg.field:
                path = msg.name+"."+f.name
                if path in wanted:
                    assert path not in lookup and f.options.HasExtension(options.nas)
                    lookup[path] = dict(path=file.name+"."+path, field_number=f.number,
                                        number=options.nas.number)
    assert lookup.keys() == wanted
    for fact in record["facts"].values():
        assert fact["pb"] == lookup[fact["path"]]["field_number"]
    record["snapshot_option_keys"] = lookup
    print("Phase3 joined", snapshot, len(lookup), "unique field keys", record["descriptor"])


def witness(name, descriptor, facts, roots):
    ir = lower(facts, roots)
    plan = index(ir, roots)
    verify(facts, roots, ir, plan)
    for change in range(8):
        graph, layout = deepcopy(ir), deepcopy(plan)
        caller = layout["slots"][layout["roots"][0]]
        if change == 0:
            graph["orphan"] = deepcopy(graph[roots[0]])
        elif change == 1:
            layout["slots"].append(deepcopy(caller))
        elif change == 2:
            caller["calls"][0] = -1
        elif change == 3:
            caller["args"]["order"] += 1
        elif change == 4:
            graph[roots[0]]["binding"].clear()
        elif change == 5:
            layout["roots"].pop()
        elif change == 6:
            graph[roots[0]]["constructor"] = caller["kind"] = "C1"
        else:
            caller["origin"] = layout["slots"][0]["origin"]
        try:
            verify(facts, roots, graph, layout)
        except AssertionError:
            continue
        raise AssertionError(change)
    return dict(profile=name, descriptor=sha256(descriptor.read_bytes()).hexdigest(),
                scope="local projections only", complete=False, facts=facts,
                roots=roots, ir=ir, plan=plan, rejected_graph_mutations=8)


def export(record):
    print("Phase3 local", record["profile"], len(record["roots"]), "roots",
          len(record["plan"]["slots"]), "slots, 8 mutations rejected", record["checks"])
    if "PLAN_EVIDENCE" in os.environ:
        dest = Path(os.environ["PLAN_EVIDENCE"])
        dest.mkdir(parents=True, exist_ok=True)
        (dest/"plan-witness.json").write_text(json.dumps(record, indent=2)+"\n", encoding="utf-8")


def placement_p03(a):
    # Retain the historical source IDs. Project the TAI call boundary only.
    path = Path(__file__).resolve().parents[3] / "docs/engineering/profiles/nas/placement-vectors.json"
    suite = json.loads(path.read_text(encoding="utf-8"))
    row, = [r for r in suite["rows"] if r["id"] == "P03"]
    owner = row["owner"].split(".")[-1]
    assert a.messages[owner].options.Extensions[a.rc.STRUCTURE].layout_rule_id == row["layout"]
    layout = a.rules[row["layout"]].element_layout
    assert layout.element_message == row["owner"]
    d, body, t, child, end = layout.steps
    assert end.kind == a.rc.NAS_LAYOUT_STEP_KIND_END
    assert [a.field(owner, s.field).number for s in (d, body, t, child)] == [1, 2, 3, 4]
    placement = a.rules[row["rule"]].placement
    assert placement.kind == a.rc.NAS_PLACEMENT_KIND_TRAILER_AFTER_BLOCK
    assert placement.after_block == row["anchor"] == body.field
    assert [s.segment for s in placement.segments] == [1, 2]
    segments = [[f.field for f in s.fields] for s in placement.segments]
    assert segments == row["segments"] == [[t.field], [child.field]]
    assert all(f.message == row["owner"] for s in placement.segments for f in s.fields)
    assert all(a.fact(owner, s.field).placement_rule_id == row["rule"] for s in (t, child))
    target = a.field(owner, child.field).type_name
    assert target == ".ca.protocol.nas.v1.FiveGsTrackingAreaIdentityList"

    def slot(step, op, calls=(), **args):
        return node(owner, a.field(owner, step.field), "9.11.3.30", op, calls, **args)

    facts = {
        "entry": slot(t, "sequence", ["dnn", "tai"], order=1, layout=row["layout"],
                      placement=row["rule"], after=placement.after_block, segments=segments),
        "value": slot(body, "bytes"),
        "call": slot(child, "sequence", target=target, extent="exact call boundary only"),
    }
    for key, leaf, prefix, value, limits in (("dnn", "value", d, body, (1, 100)),
                                             ("tai", "call", t, child, (7, 112))):
        f = a.fact(owner, prefix.field)
        assert (f.value_min, f.value_max) == limits
        assert prefix.kind == a.rc.NAS_LAYOUT_STEP_KIND_LENGTH_FIELD
        assert value.kind == a.rc.NAS_LAYOUT_STEP_KIND_FIELD
        assert value.length_from_field == prefix.field
        assert prefix.length_width == 1 and f.bit_width == 8
        assert prefix.length_derivation_rule_id == f.length_derivation_rule_id
        rule = a.rules[f.length_derivation_rule_id].length_derivation
        assert (rule.length_field.message, rule.length_field.field) == (row["owner"], prefix.field)
        if key == "dnn":
            assert rule.default_measure == a.rc.NAS_LENGTH_MEASURE_NAMED_FIELD_OCTETS
            assert (rule.measured_field.message, rule.measured_field.field) == (row["owner"], value.field)
        else:
            assert rule.default_measure == a.rc.NAS_LENGTH_MEASURE_FOLLOWING_OCTETS_IN_ELEMENT
        facts[key] = slot(prefix, "bounded", [leaf], width=prefix.length_width,
                          lo=f.value_min, hi=f.value_max, rule=f.length_derivation_rule_id)
    result = witness("NAS RC1 P03", a.home/"python.pb", facts, ["entry"])
    join(result, "NAS", a.home/"original.pb", a.v8)
    plan = result["plan"]
    slots = plan["slots"]
    root = slots[plan["roots"][0]]
    first, last = [slots[i] for i in root["calls"]]
    assert facts[slots[first["calls"][0]]["origin"]]["path"] == owner+"."+root["args"]["after"]
    assert [facts[k]["path"] for k in (last["origin"], slots[last["calls"][0]]["origin"])] == [
        owner+"."+name for segment in root["args"]["segments"] for name in segment]

    def project(raw, base):
        # Sentinel bytes belong to the next entry, outside this parent.
        data = bytes(base) + raw + b"\xff"
        pos, limit = base, base + len(raw)
        spans, measured = [], []
        for region in (first, last):
            args = region["args"]
            assert pos < limit and args["width"] == 1
            n = data[pos]
            start = pos + args["width"]
            assert args["lo"] <= n <= args["hi"]
            if n > limit - start:
                return dict(stopped_before=slots[region["calls"][0]]["origin"], at=start)
            pos = start + n
            spans.append([start, pos])
            measured.append(len(data[start:pos]))
        assert pos == limit
        return dict(spans=spans, measured=measured)

    good, = row["positive"]
    bad, = row["negative"]
    assert bad["reason"] == "tai.overrun"
    results = []
    for base in suite["base_offsets"]:
        ok = project(bytes.fromhex(good["hex"]), base)
        fail = project(bytes.fromhex(bad["hex"]), base)
        assert ok == dict(spans=[[base+1, base+3], [base+4, base+11]], measured=[2, 7])
        assert fail == dict(stopped_before="call", at=base+4)
        results.append(dict(base=base, positive=ok, negative=fail))
    assert [item["base"] for item in results] == [0, 3]
    result["checks"] = results
    print("Phase3 P03", results)
    return result


def nas(a):
    facts, roots = {}, []
    key = a.fact("Abba", "value").delegation_rule_id
    assert a.rules[key].delegated.boundary_known and a.rules[key].delegated.value_domain_delegated
    facts["shared"] = node("Abba", a.field("Abba", "value"), "9.11.3.10", "bytes",
                           delegate=key, extent="bounded remainder")
    for owner, clause in (("AuthenticationRequest", "8.2.1"), ("AuthenticationResult", "8.2.3"),
                          ("SecurityModeCommand", "8.2.25")):
        f = a.fact(owner, "abba")
        assert a.field(owner, "abba").type_name.endswith(".Abba")
        roots.append(owner)
        facts[owner] = node(owner, a.field(owner, "abba"), clause, "bounded", ["shared"],
                            order=f.encoding_order, tag=f.iei if f.HasField("iei") else None,
                            width=f.length_indicator, lo=f.value_min_octets, hi=f.value_max_octets,
                            metadata=f.condition_rule_id, presence=f.presence)
    # The count is a sibling in the same QoS rule, never an ancestor's
    # packet-filter-component count. Keep the two selected list owners.
    owner = "QosRule"
    count = a.fact(owner, "number_of_packet_filters")
    rule = a.rules[count.count_rule_id].count
    codes = a.enums["QosRuleOperationCode"]
    cases = {}
    for c in rule.cases:
        for name in c.when_enum_value:
            op = codes[name]
            assert op not in cases
            cases[op] = ([c.constant, c.constant] if c.source == a.rc.NAS_COUNT_SOURCE_CONSTANT
                         else [c.min_count, rule.max_count])
    domain = {op: cases.get(op, [rule.min_count, rule.max_count]) for op in range(1, 7)}
    facts["count"] = node(owner, a.field(owner, "number_of_packet_filters"), "9.11.4.13", "bits",
                          width=count.bit_width, msb=count.bit_msb, rule=count.count_rule_id,
                          ranges=domain)
    op = a.fact(owner, "rule_operation_code")
    facts["op"] = node(owner, a.field(owner, "rule_operation_code"), "9.11.4.13", "bits",
                       width=op.bit_width, msb=op.bit_msb)
    steps = {s.field:s for s in a.rules["R-QOSRULE-LAYOUT"].element_layout.steps}
    for name in ("packet_filters", "packet_filter_identifiers"):
        step = steps[name]
        assert step.count_rule_id == count.count_rule_id
        field = a.field(owner, name)
        sub = a.rules[step.element_layout_rule_id].element_layout
        assert "."+sub.element_message == field.type_name
        selector = a.condition(owner, name).operand
        assert selector.field.field == "rule_operation_code"
        roots.append(name)
        facts[name] = node(owner, field, "9.11.4.13", "count_repeat", ["op", "count"],
                           order=a.fact(owner, name).encoding_order, list_owner=sub.element_message,
                           leaf=sub.steps[0].field, layout=step.element_layout_rule_id,
                           operations=[codes[x] for x in selector.enum_values])
    record = witness("NAS RC1", a.home/"python.pb", facts, roots)
    join(record, "NAS", a.home/"original.pb", a.v8)
    plan = record["plan"]
    slots = plan["slots"]
    callers = [slots[i] for i in plan["roots"]]
    assert len({s["calls"][0] for s in callers[:3]}) == 1
    for s, tag, pos in zip(callers[:3], (None, 56, 56), (7, 8, 13), strict=True):
        args = s["args"]
        assert (args["order"], args["tag"], args["width"]) == (pos, tag, 1)
        assert (args["lo"], args["hi"]) == (2, 255)
        assert slots[s["calls"][0]]["args"]["delegate"] == "R-DELEGATED-ABBA"
        for n in (1, 2, 255, 256):
            cut = (args["width"]+int(args["tag"] is not None)+n
                   if args["lo"] <= n <= args["hi"] else None)
            assert cut == (n+(1 if pos == 7 else 2) if n in (2, 255) else None)
    for octet in range(256):
        selected = []
        for s in callers[3:]:
            code, n = [slots[j]["args"] for j in s["calls"]]
            def extract(f):
                return (octet >> (f["msb"]-f["width"])) & ((1 << f["width"])-1)
            opcode, size = extract(code), extract(n)
            lo, hi = n["ranges"].get(opcode, [1, 0])
            if lo <= size <= hi and opcode in s["args"]["operations"]:
                selected.append((s["origin"], size))
        k, m = octet >> 5, octet & 15
        expected = ([("packet_filters", m)] if k in (1, 4) or (k == 3 and m)
                    else [("packet_filter_identifiers", m)] if k == 5 and m else [])
        assert selected == expected, octet
    record["checks"] = "3 ABBA callers, 12 lengths, 256 QoS list selections"
    record["P03"] = placement_p03(a)
    export(record)


def newnas(a):
    facts, roots = {}, []
    v = a.v6
    for code in (225, 226):
        owner = "NewNasUlCooperation" if code == 225 else "NewNasDlCooperation"
        mid, name, meta = a.directories[code][113]
        field, = [f for f in a.types[owner].field if f.name == name]
        roots.append(owner)
        facts[owner] = node(owner, field, "3.3/4.5", "bounded", ["entries"],
                            order=meta.encoding_order, tag=meta.iei, width=meta.length_indicator,
                            direction=code, guard=meta.condition_rule_id, permitted_id=mid)
    container = a.types["NewNasApContainer"]
    entries, = container.field
    item = entries.options.Extensions[v.nas]
    layout = container.options.Extensions[v.nas_ie].value_layout_rule_id
    step = a.rules[layout].element_layout.steps[0]
    assert step.field == entries.name and step.termination == v.NAS_LAYOUT_TERMINATION_CONTAINER_END
    assert item.repetition == v.NAS_IE_REPETITION_REPEATED_REQUIRED
    assert entries.type_name == "."+a.file.package+"."+a.entry.name
    facts["entries"] = node(container.name, entries, "4.5", "end_repeat", ["key", "length"],
                            minimum=1, layout=layout, stop="parent_end")
    key, length = a.entry.field[:2]
    facts["key"] = node(a.entry.name, key, "5.1", "bits", width=key.options.Extensions[v.nas].bit_width)
    steps = a.rules[item.element_layout_rule_id].element_layout.steps
    assert [s.field for s in steps[:3]] == [key.name, length.name, "body"]
    facts["length"] = node(a.entry.name, length, "5.2", "bounded", ["select"],
                           width=steps[1].length_width, rule=steps[1].length_derivation_rule_id,
                           layout=item.element_layout_rule_id, includes_self=a.length.includes_length_field_itself)
    # A shared body has four caller edges. Keep each real member number.
    rows = []
    for value, mask, member in a.ap:
        field, = [f for f in a.entry.field if f.name == member]
        assert field.type_name == "."+a.file.package+"."+a.body.name
        rows.append([value, mask, member, field.number])
        facts[member] = node(a.entry.name, field, "5.1/5.3", "sequence",
                             [f.name for f in a.body.field], flags=sorted(a.flags))
    facts["select"] = node(a.entry.name, key, "5.3", "arm", [r[2] for r in rows],
                           rows=rows, source=key.name, miss="UNSUPPORTED")
    for f in a.body.field:
        x = f.options.Extensions[v.nas]
        if f.name == "payload":
            d = a.rules[x.delegation_rule_id].delegated
            assert d.boundary_known and d.boundary == v.NAS_DELEGATION_BOUNDARY_ENCLOSING_REMAINING
            facts[f.name] = node(a.body.name, f, "5.1", "bytes", extent="entry_end", delegate=x.delegation_rule_id)
        else:
            facts[f.name] = node(a.body.name, f, "5.1", "bits", width=x.bit_width, start=x.bit_octet)
    record = witness("NEWNAS RC1", a.folder/"candidate.pb", facts, roots)
    join(record, "NEWNAS", a.folder.parent/"schema.pb", v)
    plan = record["plan"]
    slots = plan["slots"]

    def observe(root, mid, raw):
        frame = slots[root]
        outer = frame["args"]
        if mid != outer["permitted_id"]:
            return "ID", ()
        if not raw or raw[0] != outer["tag"]:
            return "UNSUPPORTED", ()
        pos = 1+outer["width"]
        stop = pos+int.from_bytes(raw[1:pos], "big")
        if pos > len(raw) or stop > len(raw):
            return "SHORT", ()
        assert stop == len(raw)  # selected single-IE windows only
        repeat = slots[frame["calls"][0]]
        key, length = [slots[i] for i in repeat["calls"]]
        select = slots[length["calls"][0]]
        assert not length["args"]["includes_self"]
        kw, lw = key["args"]["width"]//8, length["args"]["width"]
        result = []
        while pos < stop:
            start = pos+kw+lw
            if start > stop:
                return "ENTRY", ()
            value = int.from_bytes(raw[pos:pos+kw], "big")
            end = start+int.from_bytes(raw[pos+kw:start], "big")
            if end-start < 6 or end > stop:
                return "ENTRY", ()
            choice = next((j for j, (code, mask, _, _) in enumerate(select["args"]["rows"])
                           if value & mask == code), None)
            if choice is None:
                return select["args"]["miss"], ()
            arm = slots[select["calls"][choice]]
            cursor = start
            for i in arm["calls"]:
                field = slots[i]
                if field["kind"] == "C1" and field["role"] == "bytes":
                    assert field["args"]["extent"] == "entry_end"
                    result.append((value, arm["origin"], raw[cursor:end]))
                    cursor = end
                else:
                    assert cursor == start+field["args"]["start"]-1
                    if field["origin"] == "flags" and raw[cursor] not in arm["args"]["flags"]:
                        return "ENTRY", ()
                    cursor += field["args"]["width"]//8
            assert cursor == end and end > pos
            pos = end
        return ("OK", tuple(result)) if len(result) >= repeat["args"]["minimum"] else ("ENTRY", ())

    first = a.entry_bytes(0x0102, b"\x71\x00")
    second = a.entry_bytes(0x1000, b"OK")
    miss = a.entry_bytes(0x1001, b"x")
    for root, prefix in zip(plan["roots"], (a.ul, a.dl), strict=True):
        for mid, window, expected in [
                (1, a.framed(first), "ID"), (2, a.framed(b""), "ENTRY"),
                (2, a.framed(first+second), "OK"), (2, a.framed(first+second)[:-1], "SHORT"),
                (2, a.framed(first+miss), "UNSUPPORTED"), (2, a.framed(first+miss[:-1]), "ENTRY"),
                (2, a.framed(first+second[:7]+b"\x06"+second[8:]), "ENTRY")]:
            status, values = observe(root, mid, window)
            decoded, msg = a.project(prefix+bytes([mid])+window)
            assert status == decoded == expected
            if status == "OK":
                assert values == ((258, "intent", b"\x71\x00"), (4096, "error", b"OK"))
                assert a.reframe(msg) == prefix+bytes([mid])+window
            else:
                assert values == () and msg is None
    record["checks"] = "14 AP windows, two placements, nested cuts, low byte, staged errors"
    export(record)
