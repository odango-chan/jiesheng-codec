"""Bounded Phase 4 compilation review. Reads four closed descriptor sets only."""
from collections import Counter
from copy import deepcopy
from hashlib import sha256
from pathlib import Path
import json
import sys

from google.protobuf import descriptor_pb2 as pb
from core import options_pb2 as c

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "phase3"))
from declaration_image import atoms
from prefix_review import event, compare

OUT = Path(sys.argv[1])
SOURCES = {
    "heartbeat": ["7.2.2", "7.4.2.1", "7.6.1", "7.6.9", "7.6.10", "8.2.65"],
    "pdr": ["7.2.3.3", "7.5.2.1", "7.5.2.2", "7.6.8", "7.6.10", "8.2.3"],
    "update": ["5.6.3", "7.5.4.2", "8.2.36", "8.2.54", "8.2.75"],
    "session": ["7.2.1A", "7.2.2", "7.5.2.1", "8.1.1", "8.2.37"],
}
ROW_CLAUSES = {
    "timestamp": "8.2.65", "unexpected_pdr_id": "7.6.9", "future_optional_probe": "7.6.1",
    "create": "7.5.2.1", "local_fteid": "8.2.3", "cp": "8.2.37", "vendor_probe": "8.1.1",
    "remove_all": "5.6.3", "identifier": "8.2.54/8.2.75", "urr": "8.2.54", "qer": "8.2.75",
    "pdr": "8.2.36", "outside": "restricted complement",
}
PHASES = ("receive", "measure", "write")
# Control-flow roles, not a bytecode interpreter. A selected case owns only
# its edge. Grouped bits and SEND checks are never performed twice.
ROLES = {
    "C1": ("read", "size", "emit"),
    "C2": ("sequence", "measure-fields", "write-fields"),
    "C3": ("contain-return", "measure-assert", "emit-confirm"),
    "C4": ("resolve", "inverse-recheck", "use-selected"),
    "C6": ("frame-rank-project", "count-measure", "emit-items"),
    "guard": ("receive-if", "send-if", "use-activation"),
    "case": ("classify", "admit-send", "use-case"),
    "check": ("exit", "exit", "use-verdict"),
    "call": ("enter", "measure-call", "write-call"),
    "root": ("exact", "stage", "publish-on-success"),
}


def plain(msg):
    def val(f, x):
        if f.message_type:
            return plain(x)
        if f.enum_type:
            return f.enum_type.values_by_number[x].name
        return x
    return {f.name: [val(f, x) for x in v] if f.is_repeated else val(f, v)
            for f, v in msg.ListFields()}


def source(name):
    raw = (OUT / (name + ".pb")).read_bytes()
    ds = pb.FileDescriptorSet.FromString(raw)
    clean = deepcopy(ds)
    clean.DiscardUnknownFields()
    assert clean == ds, "unresolved descriptor data"
    file, = [x for x in ds.file if x.name == name + ".proto"]
    profile = file.options.Extensions[c.PROFILE]
    assert profile.VERSION == "RC1" and profile.RESTRICTED
    # Inventory is read independently of the root walk. Even an unreachable
    # declaration or synthetic presence group cannot disappear unnoticed.
    hosts = {"file": atoms(file.options)}
    types, tables = {}, {}
    for i, t in enumerate(profile.SET):
        assert t.NAME not in tables and list(t.WIDTH) == [16]
        tables[t.NAME] = t
        for j, r in enumerate(t.ROW):
            hosts[f"{t.NAME}/{j}:{r.ID}"] = [i, atoms(r)]
    for m in file.message_type:
        assert not m.nested_type and m.name not in types
        types[m.name] = m
        hosts[m.name] = atoms(m.options)
        for j, f in enumerate(m.field):
            hosts[m.name+"."+f.name] = [j, atoms(f)]
        for j, g in enumerate(m.oneof_decl):
            hosts[m.name+":"+g.name] = [j, atoms(g)]
        for j, rule in enumerate(m.options.Extensions[c.CHECK]):
            hosts[f"{m.name}!{j}"] = atoms(rule)
    return file, profile, types, tables, hosts, sha256(raw).hexdigest()


def lower(name):
    file, profile, types, tables, hosts, fingerprint = source(name)
    seen = set()
    ns = "." + file.package + "."
    def node(op, path, origin, params, children):
        assert origin in hosts
        seen.add(origin)
        return dict(op=op, path=path, src=origin, args=params, children=children)

    def frame(frame, path, origin, body):
        assert frame.WhichOneof("source") in ("PREFIX_BITS", "LENGTH", "REST")
        assert not frame.INCLUDED_BITS and not frame.RESERVE_BITS
        return node("C3", path, origin, plain(frame), body)

    def message(typ, path, stack):
        assert typ not in stack
        m = types[typ]
        fields = {f.number: f for f in m.field}
        assert len(fields) == len(m.field)
        def slot(f):
            key = typ + "." + f.name
            site = path + "." + f.name
            args = plain(f.options)
            assert set(args) <= {"BITS","INTEGER","OCTET_STRING","LAYOUT","FRAME","WHEN","SEQUENCE_OF"}
            args.update(number=f.number, presence=f.proto3_optional)
            if f.proto3_optional:
                assert f.HasField("oneof_index")
                synthetic = m.oneof_decl[f.oneof_index]
                assert not synthetic.options.HasExtension(c.CHOICE)
                seen.add(typ + ":" + synthetic.name)
                args["synthetic"] = synthetic.name
            guard = args.pop("WHEN", None)
            bound = args.pop("FRAME", None)
            repeat = args.pop("SEQUENCE_OF", None)
            assert bool(repeat) == (f.label == f.LABEL_REPEATED)
            if f.type_name:
                assert f.type_name.startswith(ns)
                child = f.type_name[len(ns):]
                args["target"] = child
                body = node("call", site, key, args, [message(child, site, stack+[typ])])
            else:
                assert ("BITS" in args) != ("OCTET_STRING" in args)
                body = node("C1", site, key, args, [])
            if repeat:
                assert repeat == {"END": True}
                body = node("C6", site, key, repeat, [body])
            if bound:
                body = frame(f.options.Extensions[c.FRAME], site, key, [body])
            if guard:
                assert set(guard) == {"SEND","RECEIVE"} and f.proto3_optional
                # In the four fixtures all guarded operands are earlier
                # unguarded siblings. A later producer is not sufficient.
                for expr in guard.values():
                    todo = [expr]
                    while todo:
                        x = todo.pop()
                        if "REF" in x:
                            ref, = [g for g in m.field if g.name == x["REF"]]
                            assert hosts[typ+"."+ref.name][0] < hosts[key][0]
                            assert not ref.options.HasExtension(c.WHEN)
                        todo.extend(x.get("ARG", []))
                body = node("guard", site, key, guard, [body])
            return body

        def choice(group, members):
            binding = group.options.Extensions[c.CHOICE]
            t = tables[binding.TABLE]
            cases = []
            assert {r.MEMBER for r in t.ROW if r.ACTION == c.Row.VALUE} == members
            if binding.KEY:
                assert len(binding.KEY) == 1 and binding.KEY[0].REF == "length"
                assert m.field[0].name == "length" and m.field[0].proto3_optional
            else:
                assert binding.PREFIX_BITS == 16
            for j, r in enumerate(t.ROW):
                origin = f"{t.NAME}/{j}:{r.ID}"
                args = plain(r)
                args.update(table=t.NAME, ordinal=j, clause=ROW_CLAUSES.get(r.ID, "7.5.2.2"),
                            ACTION=c.Row.Action.Name(r.ACTION))
                target = []
                if r.ACTION == c.Row.VALUE:
                    field = fields[r.MEMBER]
                    target = [slot(field)]
                    if r.SKIP_ON_CHECK:
                        checks = types[field.type_name[len(ns):]].options.Extensions[c.CHECK]
                        assert set(r.SKIP_ON_CHECK) <= {x.ID for x in checks if x.PHASE != c.Check.SEND}
                        assert r.HasField("FRAME")
                elif r.ACTION == c.Row.EMPTY:
                    assert binding.KEY and not r.HasField("FRAME")
                elif r.ACTION == c.Row.SKIP:
                    assert r.RECEIVE_ONLY and r.HasField("FRAME")
                else:
                    assert r.ACTION == c.Row.UNSUPPORTED and not r.HasField("FRAME")
                if r.HasField("FRAME"):
                    del args["FRAME"]
                    target = [frame(r.FRAME, path, origin, target)]
                cases.append(node("case", path, origin, args, target))
            return node("C4", path, typ+":"+group.name, plain(binding), cases)

        body = []
        groups = set()
        for f in m.field:
            if f.HasField("oneof_index") and not f.proto3_optional:
                i = f.oneof_index
                if i not in groups:
                    members = {v.number for v in m.field if v.HasField("oneof_index") and v.oneof_index == i}
                    body.append(choice(m.oneof_decl[i], members))
                    groups.add(i)
            else:
                body.append(slot(f))
        if not m.options.Extensions[c.SEQUENCE]:
            assert len(body) == 1 and body[0]["op"] == "C4"
            seen.add(typ)
            return body[0]
        for j, rule in enumerate(m.options.Extensions[c.CHECK]):
            body.append(node("check", path, f"{typ}!{j}", plain(rule), []))
        return node("C2", path, typ, {"exact_before_checks": not stack}, body)

    root = profile.ROOT
    assert root.startswith(ns)
    tree = node("root", name, "file", dict(root=root, file=file.name, sha256=fingerprint,
                clauses=SOURCES[name]), [message(root[len(ns):], name, [])])
    assert seen == set(hosts), set(hosts) - seen
    return hosts, tree


def flatten(core):
    ir = []
    def visit(n):
        operands = [visit(child) for child in n["children"]]
        ir.append([n["op"], n["path"], n["src"], deepcopy(n["args"]), operands])
        return len(ir)-1
    return dict(root=visit(core), ops=ir)


def reconstruct(ir):
    seen = set()
    def lift(i):
        assert 0 <= i < len(ir["ops"]) and i not in seen
        seen.add(i)
        op, path, origin, args, children = ir["ops"][i]
        assert all(j < i for j in children)
        return dict(op=op, path=path, src=origin, args=args, children=[lift(j) for j in children])
    result = lift(ir["root"])
    assert len(seen) == len(ir["ops"])
    return result


def roles(op, args):
    steps = list(ROLES[op])
    if op == "check" and args.get("PHASE") == "SEND":
        steps[0] = "inactive"
    if op == "case":
        if args["ACTION"] == "UNSUPPORTED":
            steps = ["stop", "no-inverse", "unreachable"]
        elif args.get("RECEIVE_ONLY"):
            steps = ["bounded-skip", "no-inverse", "unreachable"]
        elif args["ACTION"] == "EMPTY":
            steps = ["unit", "retain-key", "no-payload"]
    return steps


def bind(ir):
    # Separate pooled arguments from instance paths. Use forward offsets
    # in plan order, preserving sibling order rather than sorting by tag.
    pool, index, code = [], {}, []
    for i in reversed(range(len(ir["ops"]))):
        op, path, origin, args, children = ir["ops"][i]
        key = json.dumps(args, sort_keys=True)
        if key not in index:
            index[key] = len(pool)
            pool.append(deepcopy(args))
        code.append(dict(ir=i, source=origin, site=path, op=op, arg=index[key],
                         phases=roles(op, args), next=[i-j for j in children]))
    return dict(entry=len(code)-1-ir["root"], pool=pool, code=code)


def unbind(plan):
    code, pool = plan["code"], plan["pool"]
    ops, used = [None]*len(code), set()
    for pc, inst in enumerate(code):
        i, k = inst["ir"], inst["arg"]
        assert i == len(code)-1-pc and 0 <= k < len(pool)
        used.add(k)
        args = pool[k]
        assert inst["phases"] == roles(inst["op"], args)
        assert all(0 < d < len(code)-pc for d in inst["next"])
        ops[i] = [inst["op"], inst["site"], inst["source"], args,
                  [code[pc+d]["ir"] for d in inst["next"]]]
    assert used == set(range(len(pool))) and 0 <= plan["entry"] < len(code)
    return dict(root=code[plan["entry"]]["ir"], ops=ops)


def paths(plan):
    for pc, inst in enumerate(plan["code"]):
        yield pc, inst, plan["pool"][inst["arg"]]


def validate(ir, plan, core):
    assert reconstruct(ir) == core
    inverse = unbind(plan)
    assert inverse == ir and reconstruct(inverse) == core


def must_fail(fn):
    try:
        fn()
    except (AssertionError, ValueError, KeyError, IndexError):
        return
    raise AssertionError("mutation escaped")


def projections(name, plan, stats):
    # Independent descriptor walk by type and field, with shared uses expanded.
    file, profile, types, tables, hosts, _ = source(name)
    expected = {}
    def walk(typ, path):
        for f in types[typ].field:
            site = path + "." + f.name
            assert site not in expected
            expected[site] = [typ+"."+f.name, f.number, f.proto3_optional]
            if f.type_name:
                walk(f.type_name.split(".")[-1], site)
    walk(profile.ROOT.split(".")[-1], name)
    actual = {}
    for pc, inst, args in paths(plan):
        if inst["op"] in ("call","C1"):
            site = inst["site"]
            assert site not in actual
            actual[site] = [inst["source"], args["number"], args["presence"]]
    assert actual == expected
    stats["field_paths"] += len(actual)
    stats["fields"] += sum(len(m.field) for m in types.values())
    stats["types"] += len(types)
    stats["instructions"] += len(plan["code"])
    stats["guards"] += sum(i["op"] == "guard" for i in plan["code"])
    stats["checks"] += sum(i["op"] == "check" for i in plan["code"])
    for pc, inst, args in paths(plan):
        if inst["op"] != "C4":
            continue
        t = tables[args["TABLE"]]
        rows = [plan["code"][pc+d] for d in inst["next"]]
        direct = {}
        default = None
        for j, row in enumerate(rows):
            r = plan["pool"][row["arg"]]
            assert r["ordinal"] == j and r["ID"] == t.ROW[j].ID
            if r.get("OTHERWISE"):
                assert default is None
                default = row
            else:
                key, = r["KEY"]
                assert key not in direct
                direct[key] = row
        assert default is not None
        original = [(r.KEY[0], r) for r in t.ROW if not r.OTHERWISE]
        fallback, = [r for r in t.ROW if r.OTHERWISE]
        assert len(original) == len(direct)
        # Compare linear declaration search to indexed plan. Compare the
        # inverse candidate relation, not just a chosen successful encoding.
        for key in range(1 << t.WIDTH[0]):
            chosen, probes = fallback, 0
            for value, candidate in original:
                probes += 1
                if value == key:
                    chosen = candidate
                    break
            hit = direct.get(key, default)
            r = plan["pool"][hit["arg"]]
            assert (r["ID"], r["ACTION"]) == (chosen.ID, c.Row.Action.Name(chosen.ACTION))
            assert probes == (len(direct) if hit is default else r["ordinal"]+1)
            arm = None if chosen.RECEIVE_ONLY or chosen.ACTION not in (c.Row.VALUE, c.Row.EMPTY) else chosen.MEMBER
            inverse = None if hit["phases"][1] == "no-inverse" else r.get("MEMBER", 0)
            assert arm == inverse
        stats["dispatch_sites"] += 1
        stats["keys"] += 1 << t.WIDTH[0]


def audit(name, stats):
    hosts, core = lower(name)
    ir = flatten(core)
    plan = bind(ir)
    validate(ir, plan, core)
    projections(name, plan, stats)
    reverse_options(name, plan)
    # Reject removal, duplication, redirection and inserted plan behavior.
    for edit in (lambda x: x["ops"].pop(), lambda x: x["ops"].append(x["ops"][0]),
                 lambda x: x.update(root=0)):
        bad = deepcopy(ir)
        edit(bad)
        must_fail(lambda: validate(bad, plan, core))
        stats["mutations"] += 1
    for edit in (lambda x: x.update(entry=1), lambda x: x["pool"].append({}),
                 lambda x: x["code"][0].update(next=[]),
                 lambda x: x["code"].append(x["code"][0])):
        bad = deepcopy(plan)
        edit(bad)
        must_fail(lambda: validate(ir, bad, core))
        stats["mutations"] += 1
    for pc, inst, args in paths(plan):
        for column, value in (("source","unmapped"), ("phases",["wrong"])):
            bad = deepcopy(plan)
            bad["code"][pc][column] = value
            must_fail(lambda: validate(ir, bad, core))
            stats["mutations"] += 1
        if args:
            bad = deepcopy(plan)
            del bad["pool"][inst["arg"]][next(iter(args))]
            must_fail(lambda: validate(ir, bad, core))
            stats["mutations"] += 1
    result = dict(source=hosts, core=core, ir=ir, plan=plan)
    (OUT / (name+"-trace.json")).write_text(json.dumps(result, indent=2)+"\n")
    return plan


def reverse_options(name, plan, inject=False):
    # Read effective options from the plan itself, without consulting the
    # saved source atoms. Reassemble field wrappers and row frames by site.
    file, profile, types, tables, _, digest = source(name)
    fields, expected, recovered, hints = {}, {}, {}, {}
    for typ, m in types.items():
        for f in m.field:
            fields[typ+"."+f.name] = f
        for j, check in enumerate(m.options.Extensions[c.CHECK]):
            expected[f"{typ}!{j}"] = plain(check)
        for union in m.oneof_decl:
            if union.options.HasExtension(c.CHOICE):
                expected[typ+":"+union.name] = plain(union.options.Extensions[c.CHOICE])
    for t in profile.SET:
        for j, r in enumerate(t.ROW):
            expected[f"{t.NAME}/{j}:{r.ID}"] = dict(plain(r), ACTION=c.Row.Action.Name(r.ACTION))
    seen = set()
    for pc, inst, args in paths(plan):
        tag, src, site = inst["op"], inst["source"], inst["site"]
        if tag == "root":
            assert args["root"] == profile.ROOT and args["sha256"] == digest
        elif tag in ("guard","C3","C6"):
            key = {"guard":"WHEN","C3":"FRAME","C6":"SEQUENCE_OF"}[tag]
            if src in fields:
                wrapper = hints.setdefault(site, {})
                assert key not in wrapper
                wrapper[key] = args
            else:
                assert tag == "C3" and "FRAME" not in recovered[src, site]
                recovered[src, site]["FRAME"] = args
        elif tag in ("C1","call"):
            f = fields[src]
            opts = deepcopy(args)
            assert opts.pop("number") == f.number
            assert opts.pop("presence") == f.proto3_optional
            if f.proto3_optional:
                msg = types[src.split(".")[0]]
                assert opts.pop("synthetic") == msg.oneof_decl[f.oneof_index].name
            if tag == "call":
                assert "." + file.package + "." + opts.pop("target") == f.type_name
            opts.update(hints.pop(site, {}))
            assert opts == plain(f.options)
            seen.add(src)
        elif tag in ("case", "check", "C4"):
            value = deepcopy(args)
            if tag == "case":
                assert src == f"{value.pop('table')}/{value.pop('ordinal')}:{value['ID']}"
                del value["clause"]
                if value["ACTION"] == "VALUE":
                    child = pc + inst["next"][0]
                    while plan["code"][child]["op"] in ("guard","C3","C6"):
                        child += plan["code"][child]["next"][0]
                    assert fields[plan["code"][child]["source"]].number == value["MEMBER"]
            # A row definition may have more than one occurrence. Finish
            # each occurrence's outer frame before comparing to the source.
            assert (src, site) not in recovered
            recovered[src, site] = value
    assert not hints and seen == set(fields)
    assert {src for src, _ in recovered} == set(expected)
    for (src, site), value in recovered.items():
        assert expected[src] == value, (src, site)
    if name == "update" and not inject:
        assert {site.rsplit(".", 1)[-1] for src, site in recovered
                if src == "association/1:identifier"} == {"urr", "qer"}
        for member in ("urr", "qer"):
            damaged = deepcopy(plan)
            n, = [i for i in damaged["code"] if i["source"] == "association/1:identifier"
                  and i["op"] == "C3" and i["site"].endswith("." + member)]
            # Isolate the mutation from shared pool entries.
            damaged["pool"].append({"PREFIX_BITS":16})
            n["arg"] = len(damaged["pool"])-1
            must_fail(lambda: reverse_options(name, damaged, inject=True))


def parameters(plan, op, source):
    params, = [p for _, inst, p in paths(plan)
               if inst["source"] == source and inst["op"] == op]
    return params


def scheduled(plan):
    # The section is laid out in reverse postorder. Sibling addresses are
    # not dispatch order. Follow the parent's ordered edge vector.
    pending = [plan["entry"]]
    while pending:
        pc = pending.pop()
        inst = plan["code"][pc]
        pending.extend(pc+d for d in reversed(inst["next"]))
        yield pc, inst, plan["pool"][inst["arg"]]


def policy(plan, name):
    # Compile explicit site bindings for the finite recovery experiment.
    rows = {}
    for _, inst, r in scheduled(plan):
        if inst["op"] != "case" or r["table"] != name or "KEY" not in r:
            continue
        frame = parameters(plan, "C3", inst["source"])
        assert frame["PREFIX_BITS"] == 16
        rows[r["KEY"][0]] = (r["ID"], r["LIMIT"], r["FIRST"], r.get("SKIP_ON_CHECK", []))
    return rows


def recovery(plan, stats):
    # Project already framed PDI child occurrences. Positions below are
    # relative to the start of the first PDI value. No parsing of PFCP bytes.
    expected = {21: ("local_fteid", 1, True, ["family", "choose_dependency"]),
                20: ("source", 1, True, [])}
    actual = policy(plan, "pdi")
    assert list(expected.items()) == list(actual.items())
    # Regression: order of first probe changes the first refusal even if
    # the selected member is unchanged. A dict equality check misses it.
    physical = [r["KEY"][0] for _, i, r in paths(plan)
                if i["op"] == "case" and r["table"] == "pdi" and "KEY" in r]
    if physical != list(actual):
        print("PFCP-ORDER physical", physical, "scheduled", list(actual))
    match = parameters(plan, "check", "Pdi!0")["TEST_EXPR"]["ARG"][0]["MATCH"]
    assert match == {"PATH":"items[]", "TEST":{"PRESENT":"source"}, "CAP":1}
    probes = {k: [v[0] for v in list(expected.values())[:j+1]]
              for j, k in enumerate(expected)}
    bad = (21, 5, "family")
    good = (21, 1, "")
    source = (20, 1, "")
    cases = [
        ([(19, [bad, good, source]), (10, [good, source])], "ok"),
        ([(19, [bad, good, source]), (5, [good])], "missing"),
        ([(13, [bad, good])], "frame"),
        ([(14, [bad, source])], "ok"),
        ([(10, [(21, 1, "short"), source])], "short"),
        ([(10, [(21, 1, "foreign"), source])], "foreign"),
        ([(18, [(21, 5, "family"), (21, 1, ""), (20, 1, "")])], "frame"),
        ([(10, [source, good])], "ok"),
        ([(11, [source, good])], "tail"),
        ([(19, [good, bad, source])], "ok"),
    ]

    def project(groups, indexed):
        rules = actual if indexed else expected
        trace, staging = [], []
        note = lambda site, op, **kw: trace.append(event(site, op, **kw))
        def fail(site, reason):
            note(site, "abort/"+reason, steps=0,
                 depth=-sum(x[2][3] for x in trace), live=-sum(x[2][7] for x in trace))
            return reason, [], trace
        for parent, (end, items) in enumerate(groups):
            scope = f"pdi[{parent}]"
            note(scope, "enter", depth=1, alloc=1, live=1)
            ranks, kept, pos = Counter(), [], 0
            for seq, (key, size, error) in enumerate(items):
                site = f"{scope}/{seq}@{pos}"
                note(site, "attempt", repeats=1)
                if end-pos < 4:
                    return fail(site, "frame")
                note(site, "type", read=2)
                if indexed:
                    names = list(rules)
                    order = [rules[x][0] for x in names[:names.index(key)+1]]
                else:
                    order = probes[key]
                for row in order:
                    note(site, "probe/"+row)
                note(site, "bound", read=2)
                if size > end-pos-4:
                    return fail(site, "frame")
                name, cap, first, catch = rules[key]
                ranks[key] += 1
                if first and ranks[key] > cap:
                    note(site, "skip/excess", read=size)
                else:
                    note(site, "stage/"+name, read=size, depth=1, live=1, alloc=1)
                    if error and error not in catch:
                        return fail(site, error)
                    if error:
                        note(site, "rollback/"+error, depth=-1, live=-1)
                    else:
                        kept.append(name)
                        note(site, "keep", depth=-1, live=-1)
                pos += 4+size
                note(site, "advance/"+str(pos))
            if pos != end:
                return fail(scope, "tail")
            note(scope, "require_source")
            if (match["TEST"]["PRESENT"] if indexed else "source") not in kept:
                return fail(scope, "missing")
            staging.append(kept)
            note(scope, "stage-parent", depth=-1, live=-1)
        note("root", "publish")
        return "ok", staging, trace

    for groups, verdict in cases:
        want, kept, oracle = project(groups, False)
        got, output, trace = project(groups, True)
        assert got == want == verdict and output == kept
        assert bool(output) == (got == "ok")
        if len(groups) == 2 and got == "ok":
            assert output == [["source"], ["local_fteid", "source"]]
        assert all(action != "publish" for _, action, _ in trace[:-1])
        assert sum(x[2][3] for x in trace) == sum(x[2][7] for x in trace) == 0
        compare(oracle, trace, stats, replay=True)
    damaged = deepcopy(plan)
    header, = [inst for _, inst, p in paths(damaged)
               if inst["op"] == "C4" and p["TABLE"] == "pdi"]
    header["next"][:2] = reversed(header["next"][:2])
    wrong = policy(damaged, "pdi")
    assert wrong == actual and list(wrong) != list(actual)
    _, _, correct = project(cases[0][0], False)
    actual = wrong
    _, _, misordered = project(cases[0][0], True)
    must_fail(lambda: compare(correct, misordered, Counter()))
    return len(cases)


def send(plan, stats):
    # Bounded ID list after PDR ID. No automatic normalization of retained L.
    rows = [r for _, inst, r in scheduled(plan) if inst["op"] == "case"
            and inst["site"].endswith(".urr") and r["table"] == "association"]
    assert [(r["ID"], r["ACTION"]) for r in rows] == [
        ("remove_all","EMPTY"), ("identifier","VALUE")]
    assert rows[0]["KEY"] == [0] and rows[1]["OTHERWISE"]
    widths = [r["BITS"] for _, inst, r in paths(plan)
              if inst["source"] == "Association.identifier" and inst["op"] == "C1"]
    assert widths == [32,32]
    cases = [([(0,None), (4,0)], None, "ok"),
             ([(4,1), (0,None)], 1, "return"),
             ([(4,1), (5,0)], None, "length"),
             ([(0,0)], None, "payload"), ([(None,0)], None, "key"),
             ([(4,None)], None, "payload")]
    def project(items, faulty, indexed):
        trace, staged = [], []
        for i, (length, ident) in enumerate(items):
            site = f"measure/{i}"
            trace.append(event(site, "key"))
            if length is None:
                return "key", [], trace
            trace.append(event(site, "inverse"))
            unit = (length in rows[0]["KEY"]) if indexed else length == 0
            if unit != (ident is None):
                return "payload", [], trace
            trace.append(event(site, "probe/remove_all"))
            size = 0 if unit else (widths[0]//8 if indexed else 4)
            trace.append(event(site, "assert-size"))
            if size != length:
                return "length", [], trace
            staged.append(4+size)
        for i, n in enumerate(staged):
            trace.append(event(f"write/{i}", "private", write=n, alloc=n, live=n))
            trace.append(event(f"write/{i}", "confirm"))
            if i == faulty:
                return "return", [], trace
        trace.append(event("root", "publish"))
        return "ok", staged, trace
    for items, fault, expected in cases:
        outcome, delivered, trace = project(items, fault, True)
        ref, values, oracle = project(items, fault, False)
        assert outcome == ref == expected
        assert delivered == values == ([4,8] if expected == "ok" else [])
        compare(oracle, trace, stats, replay=True)
    return len(cases)


def delegation(plan):
    # Control only. Mutate a private FieldOptions copy and use a deterministic
    # test interface. No PFCP type, provider, accepted payload or route added.
    _, _, types, _, _, _ = source("session")
    field = types["Vendor"].field[1]
    assert field.name == "opaque" and not field.options.HasExtension(c.DELEGATE)
    assert parameters(plan, "C3", "Vendor.opaque") == {"REST":True}
    assert parameters(plan, "C1", "Vendor.enterprise_id")["BITS"] == 16
    assert parameters(plan, "C3", "session/1:vendor_probe")["PREFIX_BITS"] == 16
    assert not any(f.options.HasExtension(c.DELEGATE)
                   for name in SOURCES for t in source(name)[2].values() for f in t.field)
    options = deepcopy(field.options)
    options.Extensions[c.DELEGATE] = "audit.echo@1"
    contract = dict(binding="audit.echo@1", profile="session", value="octets",
                    operations=["receive","measure","write"], exact=True, private=True,
                    reserve=5, retention="bounded", errors="propagate")
    def admit(binding):
        if not binding or binding != contract or binding["binding"] != options.Extensions[c.DELEGATE]:
            raise ValueError("required interface")
        assert options.Extensions[c.FRAME].REST
        return ("C10", deepcopy(binding))
    for invalid in (None, dict(contract,binding="audit.echo@2"), dict(contract,private=False),
                    dict(contract,operations=["receive"]), dict(contract,reserve=None)):
        must_fail(lambda: admit(invalid))
    _, bound = admit(contract)
    def trial(op, length=5, available=5, budget=7, reported=3, used=2,
              result="octets", ancestor=True, witness=3):
        # One scalar work budget. One handoff, reserve before call. Length
        # includes the enterprise number. Child results are supplied facts.
        if length < 2 or length > available:
            return ("frame",0,0,False,False)
        size = length-2
        if op == "write" and size != witness:
            return ("measurement",0,0,False,False)
        reserve = bound["reserve"]
        if budget < 1 + reserve:
            return ("budget",0,0,False,False)
        if type(used) is not int or not 0 <= used <= reserve:
            return ("accounting",1,1+reserve,True,False)
        paid = 1+used
        if result == "mapped":
            return ("child",1,paid,False,False)
        if result != bound["value"] or reported != size:
            return ("contract",1,paid,False,False)
        if not ancestor:
            return ("rollback",1,paid,False,False)
        return ("ok",1,paid,False,op != "measure")
    cases = [
        ({}, ("ok",1,3,False,True)),
        (dict(length=2,reported=0), ("ok",1,3,False,True)),
        (dict(length=1), ("frame",0,0,False,False)),
        (dict(available=4), ("frame",0,0,False,False)),
        (dict(budget=5), ("budget",0,0,False,False)),
        (dict(budget=6), ("ok",1,3,False,True)),
        (dict(reported=2), ("contract",1,3,False,False)),
        (dict(reported=4), ("contract",1,3,False,False)),
        (dict(result="bad"), ("contract",1,3,False,False)),
        (dict(result="mapped"), ("child",1,3,False,False)),
        (dict(ancestor=False), ("rollback",1,3,False,False)),
        (dict(used=None), ("accounting",1,6,True,False)),
        (dict(used=6), ("accounting",1,6,True,False)),
    ]
    for op in bound["operations"]:
        for facts, expected in cases:
            inputs = dict(facts)
            if inputs.get("length") == 2:
                inputs["witness"] = 0
            assert trial(op, **inputs) == (*expected[:4], expected[4] and op != "measure")
    assert trial("write", witness=4) == ("measurement",0,0,False,False)
    return 5, len(cases)*3+1

stats = Counter()
plans = {name: audit(name, stats) for name in SOURCES}
print("PFCP-TRACE", dict(stats))
stats["receive_cases"] = recovery(plans["pdr"], stats)
stats["send_cases"] = send(plans["update"], stats)
stats["binding_rejections"], stats["interface_controls"] = delegation(plans["session"])
assert stats["denied"] == stats["intervals"]
print("PFCP-EXIT", dict(stats))
(OUT / "exit.json").write_text(json.dumps(stats, indent=2)+"\n")
