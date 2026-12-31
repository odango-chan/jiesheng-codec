"""Phase 3. Static RC1 occurrence graph and scoped reads, never a runtime Load."""
from collections import Counter, defaultdict
from hashlib import sha256
from pathlib import Path
import json
import os


PKG = "ca.protocol.nas.v1."


def refs(value, path=""):
    for f, data in value.ListFields():
        for i, child in enumerate(data if f.is_repeated else (data,)):
            part = f"{path}.{f.name}" + (f"[{i}]" if f.is_repeated else "")
            if f.message_type:
                yield from refs(child, part)
            elif f.name.endswith("_rule_id") or f.name == "rule_ids":
                yield part, child


def expressions(x, path=""):
    kind = x.WhichOneof("node")
    if kind == "operand":
        yield path, x.operand
    elif kind == "not":
        yield from expressions(getattr(x, kind), path+".not")
    else:
        assert kind in ("all_of", "any_of"), kind
        for i, expr in enumerate(getattr(x, kind).operands):
            yield from expressions(expr, path+"."+kind+str(i))


def closure(roots, edges):
    seen, todo = set(), list(roots)
    while todo:
        name = todo.pop()
        if name not in seen:
            seen.add(name)
            todo.extend(edges.get(name, ()))
    return seen


def scan(a, nas):
    if nas:
        files = [f for f in a.files.values() if f.options.HasExtension(a.rc.MODULE)]
        root, ie = a.rc.MESSAGE, a.rc.IE
        descriptor = a.home/"python.pb"
    else:
        files = [a.file]
        root, ie = a.v6.nas_message, a.v6.nas_ie
        descriptor = a.folder/"candidate.pb"
    types = {m.name: m for f in files for m in f.message_type}
    fields, children, seeds, facts = {}, defaultdict(dict), defaultdict(set), {}
    roots = sorted(k for k, m in types.items() if m.options.HasExtension(root))
    ies = {k for k, m in types.items() if m.options.HasExtension(ie)}
    edges = defaultdict(set)
    schema_refs = []
    for owner, m in types.items():
        for ext, value in m.options.ListFields():
            if ext.is_extension and ext.message_type:
                for i, item in enumerate(value if ext.is_repeated else [value]):
                    for loc, rid in refs(item):
                        seeds[owner].add(rid)
                        schema_refs.append([owner, ext.name+str(i)+loc, rid])
        for d in m.field:
            key = owner+"."+d.name
            assert key not in fields
            fields[key] = d
            meta = a.fact(owner, d.name) if nas else d.options.Extensions[a.v6.nas]
            facts[key] = meta
            for loc, rid in refs(meta):
                seeds[owner].add(rid)
                schema_refs.append([key, loc, rid])
            if d.type == d.TYPE_MESSAGE:
                child = d.type_name.removeprefix("."+PKG)
                assert child in types, (key, child)
                children[owner][d.name] = child
                edges[owner].add(child)

    live = closure(roots, edges)
    extra = sorted(ies-live)
    assert closure(roots+extra, edges) == types.keys()
    assert (len(types), len(fields), len(roots), len(live), len(extra)) == (
        (461, 1930, 58, 435, 6) if nas else (8, 28, 2, 8, 0))
    if nas:
        assert {"."+PKG+k for k in types.keys()-live} == set(json.loads(
            (a.home/"library-only.json").read_text()))
    calls = defaultdict(list)

    def expand(owner, chain, path):
        assert owner not in chain, (owner, path)
        chain, path = chain+(owner,), tuple(path)
        calls[owner].append((chain, path))
        for field, child in children[owner].items():
            expand(child, chain, path+(field,))
    for item in roots+extra:
        expand(item, (), (item,))

    dependencies = defaultdict(set)
    for key, rule in a.rules.items():
        for loc, rid in refs(rule):
            dependencies[key].add(rid)
    def linked(owners):
        return closure({r for k in owners for r in seeds[k]}, dependencies)
    linked_live, linked_all = linked(live), linked(types)
    assert linked_all <= a.rules.keys()
    print("Graph", len(types), len(fields), len(live), extra, "occurrences",
          sum(map(len, calls.values())), "edges", len(schema_refs), "rules", len(linked_live),
          len(linked_all), "outside", sorted(a.rules.keys()-linked_all)[:4], flush=True)

    # A named read may denote a visible ancestor or a sibling product.
    # Do not search the global type inventory to supply missing occurrences.
    reads, counts, unresolved = [], Counter(), Counter()
    bindings = set()
    for rid in sorted(linked_all):
        rule = a.rules[rid]
        for ordinal, binding in enumerate(rule.condition.bindings):
            owner = binding.field.message.removeprefix(PKG)
            site = owner+"."+binding.field.field
            assert site in fields
            bindings.add(site)
            for node, operand in expressions(binding.expression):
                if not operand.HasField("field"):
                    continue
                ref = operand.field
                dest = ref.message.removeprefix(PKG) if ref.message else owner
                target = dest+"."+ref.field
                assert target in fields, (site, target)
                counts["named" if ref.message else "relative"] += 1
                for chain, path in calls[owner]:
                    provider = None
                    if dest == owner:
                        provider, mode = path, "local"
                    elif dest in chain:
                        provider, mode = path[:len(chain)-chain[::-1].index(dest)], "ancestor"
                    else:
                        mode = "unresolved"
                        for j in reversed(range(len(chain))):
                            choices = [name for name, child in children[chain[j]].items() if child == dest]
                            if choices:
                                if len(choices) == 1:
                                    provider = path[:j+1]+(choices[0],)
                                    mode = "child" if j == len(chain)-1 else "peer"
                                break
                    counts[mode] += 1
                    if provider is None:
                        unresolved[(site, target)] += 1
                    reads.append([rid, ordinal, node, binding.scope, ".".join(path+(binding.field.field,)),
                                  mode, ".".join(provider+(ref.field,)) if provider else None])
    print("Scopes", len(bindings), dict(counts), "unbound", len(unresolved),
          list(unresolved.items())[:10], flush=True)
    structural, missing = Counter(), Counter()
    for key, f in facts.items():
        owner, field = key.split(".")
        if f.discriminator_source_field:
            dest = f.discriminator_source_message.removeprefix(PKG) or owner
            target = dest+"."+f.discriminator_source_field
            assert target in fields, (key, target)
            for chain, path in calls[owner]:
                structural[f.discriminator_source_kind] += 1
                if dest not in chain:
                    missing[(key, target)] += 1
    print("Selector", dict(structural), "nonlocal", list(missing.items())[:7])
    print("Forward", sum(len(calls[k])*len(m.field) for k,m in types.items()),
          "field occurrences", sum(len(calls[k])*len(m.field) for k,m in types.items() if k in live),
          "named contexts", Counter(r[5] for r in reads))
    report = dict(descriptor=sha256(descriptor.read_bytes()).hexdigest(), roots=roots, library_seeds=extra,
                  fields=len(fields), types=len(types), referenced=sorted(linked_live),
                  library_rules=sorted(linked_all-linked_live), unused=sorted(a.rules.keys()-linked_all),
                  reads=reads, counts=counts, refs=schema_refs, complete_execution=False)
    if "PLAN_EVIDENCE" in os.environ:
        dest = Path(os.environ["PLAN_EVIDENCE"])
        (dest/"scope-review.json").write_text(json.dumps(report)+"\n", encoding="utf-8")
