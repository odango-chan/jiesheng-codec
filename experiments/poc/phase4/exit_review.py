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

stats = Counter()
plans = {name: audit(name, stats) for name in SOURCES}
print("PFCP-TRACE", dict(stats))
