"""Lossless declaration IR for the two fixed RC1 author outputs.

These opcodes describe bindings. They are not executable CoreSyntax.
Occurrence and budget projections explicitly separate unselected edges.
"""
from collections import Counter
from copy import deepcopy
from hashlib import sha256
import json
import os
from pathlib import Path


def atoms(msg):
    # Typed recursive leaves. Keep empty messages, repeated indices, explicit
    # defaults and extension names, including options not active on the wire.
    def encode(f, x):
        if f.message_type:
            return atoms(x)
        if isinstance(x, bytes):
            return x.hex()
        return x
    return [msg.DESCRIPTOR.full_name, [
        [f.full_name, f.number, f.type, f.is_repeated,
         [encode(f, x) for x in value] if f.is_repeated else encode(f, value)]
        for f, value in msg.ListFields()]]


def image(a, nas, types, facts, report, guards):
    roots = report["roots"]+report["library_seeds"]
    catalog = report["referenced"]+report["library_rules"]
    assert len(catalog) == len(set(catalog))
    assert len(a.rules) == len(a.files["nas_rules.proto"].options.Extensions[
        a.rc.MODULE if nas else a.v6.nas_file].rules)
    # Keep a source identity for every parameter. Catalogue references do not
    # turn imports or citations into executable calls.
    source = {}
    for f in a.files.values():
        if (f.options.HasExtension(a.rc.MODULE) if nas else f.name in (a.file.name, "nas_rules.proto")):
            for m in f.message_type:
                if m.name not in types or m != types[m.name]:
                    continue
                assert m.name not in source
                group = lambda d: (m.oneof_decl[d.oneof_index].name
                                   if d.HasField("oneof_index") and not d.proto3_optional else "")
                slots = []
                for d in m.field:
                    k = m.name+"."+d.name
                    x = facts[k]
                    slots.append(dict(field=d.name, number=d.number, group=group(d),
                                      order=x.encoding_order, repeated=d.label == d.LABEL_REPEATED,
                                      child=d.type_name.split(".")[-1] if d.type == d.TYPE_MESSAGE else None,
                                      pb=atoms(d), expanded=atoms(x)))
                source[m.name] = dict(file=f.name, options=atoms(m.options),
                                      groups=[atoms(g) for g in m.oneof_decl], slots=slots)
    assert source.keys() == types.keys()
    # File-level records keep original order. Rules are addressed separately.
    library = {}
    for f in a.files.values():
        if (f.options.HasExtension(a.rc.MODULE) if nas else f.name in (a.file.name, "nas_rules.proto")):
            opts = deepcopy(f.options)
            if f.name == "nas_rules.proto":
                mod = opts.Extensions[a.rc.MODULE if nas else a.v6.nas_file]
                ids = [r.id for r in mod.rules]
                mod.ClearField("rules")
            library[f.name] = [atoms(opts), [atoms(e) for e in f.enum_type]]
    assert set(ids) == a.rules.keys()
    source_aux = dict(descriptor=report["descriptor"], files=library, rule_order=ids,
                      rules={k: atoms(a.rules[k]) for k in catalog},
                      imports=report["unused"], refs=report["refs"], guards=guards,
                      reads=report["reads"], roots=roots)
    ir = {}
    for owner, rec in source.items():
        # A true group occupies one slot. Synthetic oneofs keep explicit presence.
        body = []
        for row in rec["slots"]:
            g = row["group"]
            if not g or not body or body[-1][0] != g:
                assert not g or all(prev != g for prev, _ in body)
                body.append([g, []])
            op = "call" if row["child"] else "value"
            if row["repeated"]:
                op = "repeat."+op
            args = {k: deepcopy(v) for k, v in row.items() if k not in ("repeated","child","group")}
            body[-1][1].append([op, row["child"], args])
        ir[owner] = [deepcopy({k:v for k,v in rec.items() if k != "slots"}), body]
    ir_aux = deepcopy(source_aux)
    # Physical parameter pool and child-first symbolic-to-integer conversion.
    pool, nodes, addr = [], [], {}
    def bind(owner):
        if owner in addr:
            return addr[owner]
        meta, body = ir[owner]
        groups = []
        for group, arms in body:
            rows = []
            for op, callee, arg in arms:
                child = bind(callee) if callee else None
                pool.append(deepcopy(arg))
                rows.append([op, child, len(pool)-1])
            groups.append([group, rows])
        addr[owner] = len(nodes)
        nodes.append([owner, deepcopy(meta), groups])
        return addr[owner]
    entry = [bind(r) for r in roots]
    aux = deepcopy(ir_aux)
    names = {r:i for i,r in enumerate(catalog)}
    aux["rules"] = [[r,aux["rules"][r]] for r in catalog]
    aux["refs"] = [[s,loc,names[r]] for s,loc,r in aux["refs"]]
    plan = dict(entry=entry, nodes=nodes, parameters=pool, auxiliary=aux)

    def verify():
        assert set(ir) == set(source)
        assert len(nodes) == len(ir) and {n[0] for n in nodes} == ir.keys()
        assert all(0 <= i < len(nodes) for i in entry)
        assert [nodes[i][0] for i in entry] == roots
        assert source_aux == ir_aux
        assert [r for r,_ in aux["rules"]] == catalog
        assert all(0 <= i < len(catalog) for _,_,i in aux["refs"])
        assert dict(aux, rules=dict(aux["rules"]),
                    refs=[[s,loc,aux["rules"][i][0]] for s,loc,i in aux["refs"]]) == ir_aux
        used = []
        reached = set(entry)
        for i in reversed(range(len(nodes))):
            assert i in reached
            owner, meta, groups = nodes[i]
            logical, rows = [], []
            for group, arms in groups:
                assert arms and (group or len(arms) == 1)
                values = []
                for op, child, idx in arms:
                    assert op in ("call", "value", "repeat.call", "repeat.value")
                    assert (child is not None) == op.endswith("call")
                    if child is not None:
                        assert 0 <= child < i
                        reached.add(child)
                    target = nodes[child][0] if child is not None else None
                    assert 0 <= idx < len(pool)
                    used.append(idx)
                    values.append([op, target, pool[idx]])
                    rows.append(dict(pool[idx], group=group, child=target,
                                     repeated=op.startswith("repeat.")))
                logical.append([group, values])
            assert [meta,logical] == ir[owner]
            assert dict(meta,slots=rows) == source[owner]
        assert sorted(used) == list(range(len(pool)))

    verify()
    def negative(obj, k, value):
        old = obj[k]
        obj[k] = value
        try:
            verify()
        except AssertionError:
            return
        finally:
            obj[k] = old
        raise AssertionError("undetected plan drift")

    negative(pool[0], "expanded", [])
    negative(pool[0], "pb", [])
    negative(aux["rules"][0], 1, [])
    negative(aux["refs"][0], 2, (aux["refs"][0][2]+1) % len(catalog))
    negative(aux, "guards", [])
    negative(ir_aux, "reads", [])
    negative(ir, roots[0], [])
    negative(entry, 0, entry[1])
    negative(nodes[-1][2][0][1][0], 2, -1)
    verify()
    print("Cover", len(nodes), len(pool), len(catalog), len(aux["refs"]), len(guards),
          "groups", sum(bool(g) for _,_,gs in nodes for g,_ in gs), flush=True)
    if "PLAN_EVIDENCE" in os.environ:
        dest = Path(os.environ["PLAN_EVIDENCE"])
        (dest/"declaration-plan.json").write_text(json.dumps(
            dict(plan=plan, ir=ir, executable=False), separators=(",",":"))+"\n", encoding="utf-8")
    return source, plan
