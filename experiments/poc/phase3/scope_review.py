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


def forward_checks(a, facts, delayed):
    """Check the later-read relations on explicit values, after delimitation."""
    from itertools import product
    v = a.v8
    expected, stats = Counter(), Counter()

    def inspect(rid, owner, names, layout_id=None):
        bindings = [b for b in a.rules[rid].condition.bindings if b.scope & v.NAS_CONDITION_SCOPE_ENCODE]
        assert [b.field.field for b in bindings] == names
        for b in bindings:
            assert b.field.message == PKG+owner
            assert facts[owner+"."+b.field.field].condition_rule_id == rid
            assert b.scope == (v.NAS_CONDITION_SCOPE_BOTH if owner == "EcsAddress" and b.field.field != names[0]
                               else v.NAS_CONDITION_SCOPE_ENCODE)
            assert b.presence_relation == (v.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
                                           if layout_id else v.NAS_CONDITION_PRESENCE_RELATION_SUFFICIENT_ONLY)
        if layout_id:
            steps = a.rules[layout_id].element_layout.steps
            assert [s.field for s in steps[-1-len(names):-1]] == names
            assert not any(s.condition_rule_id == rid for s in steps)
        return bindings

    def test(expr, values):
        kind = expr.WhichOneof("node")
        if kind in ("all_of", "any_of"):
            items = (test(e, values) for e in getattr(expr, kind).operands)
            return all(items) if kind == "all_of" else any(items)
        assert kind == "operand"
        op = expr.operand
        x = values[op.field.field]
        if op.operator == v.NAS_CONDITION_OPERATOR_PRESENT:
            assert op.kind == v.NAS_CONDITION_OPERAND_KIND_FIELD_PRESENCE
            return x
        assert op.kind == v.NAS_CONDITION_OPERAND_KIND_FIELD_VALUE
        if op.operator == v.NAS_CONDITION_OPERATOR_NOT_EQUALS:
            assert list(op.enum_values) == ["ECS_ADDRESS_TYPE_UNSPECIFIED"]
            return x != op.enum_values[0]
        assert op.operator == v.NAS_CONDITION_OPERATOR_EQUALS and list(op.integer_values) == [1]
        return x == op.integer_values[0]

    for owner, tag in [("RegistrationRequest", "REGREQ"), ("ControlPlaneServiceRequest", "CPSERVICEREQ")]:
        t, p = "payload_container_type", "payload_container"
        b, = inspect("R-"+tag+"-PAYLOAD-CONTAINER-TYPE", owner, [t])
        expected[owner+"."+t, owner+"."+p, "later"] = 1
        for has_type, has_payload in product((False, True), repeat=2):
            ok = not test(b.expression, {p: has_payload}) or has_type
            assert ok == ((has_type, has_payload) != (False, True))
            stats["send_trigger"] += 1

    owner = "IpHeaderCompressionConfiguration"
    t, p = ["additional_context_parameters_"+x for x in ("type", "container")]
    pair = inspect("R-IPHC-ADDITIONAL-PARAMETERS", owner, [t, p], "R-IPHC-CONFIGURATION-LAYOUT")
    prefix = facts[owner+"."+t]
    assert (prefix.bit_octet, prefix.bit_width) == (4, 8)
    expected[owner+"."+t, owner+"."+p, "later"] = 4
    for x, y in product((False, True), repeat=2):
        values = {t: x, p: y}
        assert [test(b.expression, values) for b in pair] == [y, x]
        stats["iphc_pair"] += 1

    owner = "EcsAddress"
    i, m, l = "information_indicators", "ecs_authentication_methods", "ecs_supported_plmns_information_list"
    group = inspect("R-ECS-OPTIONAL-INFORMATION-PRESENCE", owner, [i, m, l], "R-ECS-ADDRESS-LAYOUT")
    for f in (m, l):
        expected[owner+"."+i, owner+"."+f, "later"] = 1
    for specified, methods, plmns in product((False, True), repeat=3):
        values = {m: methods, l: plmns, "type_of_ecs_address":
                  "specified" if specified else "ECS_ADDRESS_TYPE_UNSPECIFIED"}
        assert test(group[0].expression, values) == (specified and (methods or plmns))
        stats["ecs_block"] += 1
        # Only use flag values in a selected block. No default for an absent child.
        if specified:
            for eami, espili in product((0, 1), repeat=2):
                values[i] = True
                values[m+"_indicator"], values[l+"_indicator"] = eami, espili
                assert [test(b.expression, values) for b in group[1:]] == [bool(eami), bool(espili)]
                stats["ecs_flags"] += 1
    assert delayed == expected
    print("Forward checks", dict(stats))
    return stats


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
    print("Graph", len(types), len(fields), len(live), len(extra), "occurrences",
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
    selector_paths = []
    def enum_name(meta, attr):
        return meta.DESCRIPTOR.fields_by_name[attr].enum_type.values_by_number[getattr(meta, attr)].name
    for key, f in facts.items():
        owner, field = key.split(".")
        if f.discriminator_source_kind and not f.discriminator_source_field:
            kind = enum_name(f, "discriminator_source_kind")
            assert kind.endswith("_WIRE_TYPE_OCTET"), (key, kind)
            for chain, path in calls[owner]:
                selector_paths.append([".".join(path+(field,)), kind, None])
        if f.discriminator_source_field:
            dest = f.discriminator_source_message.removeprefix(PKG) or owner
            target = dest+"."+f.discriminator_source_field
            assert target in fields, (key, target)
            for chain, path in calls[owner]:
                structural[f.discriminator_source_kind] += 1
                if dest not in chain:
                    missing[(key, target)] += 1
                    continue
                kind = enum_name(f, "discriminator_source_kind")
                j = len(chain)-1-chain[::-1].index(dest)
                if kind.endswith("_ANCESTOR_FIELD"):
                    assert j < len(chain)-1
                else:
                    assert kind.endswith(("_SIBLING_FIELD", "_EMBEDDED_IEI")) and j == len(chain)-1
                selector_paths.append([".".join(path+(field,)), kind,
                                       ".".join(path[:j+1]+(f.discriminator_source_field,))])
    print("Selector", dict(Counter(row[1] for row in selector_paths)), "nonlocal", list(missing.items())[:7])
    print("Forward", sum(len(calls[k])*len(m.field) for k,m in types.items()),
          "field occurrences", sum(len(calls[k])*len(m.field) for k,m in types.items() if k in live),
          "named contexts", Counter(r[5] for r in reads))
    assert not unresolved and not missing
    assert len(bindings) == (489 if nas else 5)
    assert counts == ({"named": 102, "relative": 215, "local": 722, "peer": 12,
                       "child": 53, "ancestor": 52} if nas else {"named": 5, "local": 5})
    expected_rules = set(a.rules) if nas else {r for r in a.rules if r.startswith("R-NEWNAS-")}
    assert linked_all == expected_rules and len(linked_live) == (795 if nas else 8)
    assert sum(structural.values()) == (726 if nas else 0)
    plan, observed = slot_image(types, facts, children, schema_refs, roots, extra, linked_all, dependencies)
    expected = Counter((".".join(path+(d.name,)), owner, d.number)
                       for owner, m in types.items() for _, path in calls[owner] for d in m.field)
    assert expected == observed and len(expected) == (5955 if nas else 70)
    assert set(expected.values()) == {1}
    print("Slots", len(expected), "path/owner/field keys, no orphans, 5 mutations rejected")
    paths = {path for path, owner, number in observed}
    assert len(paths) == len(expected)
    assert all(site in paths and (source is None or source in paths) for site, _, source in selector_paths)
    timing = Counter()
    delayed = Counter()
    def locate(path):
        start, *hops = path.split(".")
        assert start in roots+extra
        for name in hops[:-1]:
            start = children[start][name]
        return start+"."+hops[-1]
    for rid, ordinal, node, scope, path, mode, provider in reads:
        binding = a.rules[rid].condition.bindings[ordinal]
        tgt = locate(path)
        assert tgt == binding.field.message.removeprefix(PKG)+"."+binding.field.field
        operand = dict(expressions(binding.expression))[node]
        ref = operand.field
        resolved = (ref.message or binding.field.message).removeprefix(PKG)+"."+ref.field
        assert locate(provider) == resolved
        src, dst = provider.split("."), path.split(".")
        assert src[0] == dst[0]
        cut = next((i for i, (l,r) in enumerate(zip(src, dst)) if l != r), None)
        if cut is None:
            order = "same"
        else:
            prev = facts[locate(".".join(src[:cut+1]))].encoding_order
            use = facts[locate(".".join(dst[:cut+1]))].encoding_order
            order = "earlier" if prev < use else "later" if prev > use else "shared"
        label = "metadata" if enum_name(a.rules[rid], "readiness").endswith("_SEMANTIC_ONLY") else "active"
        if label == "active" and order != "earlier":
            delayed[tgt, resolved, order] += 1
        timing[label+"_"+order] += 1
    print("Forward order", dict(timing), "distinct candidates", len(delayed),
          list(delayed.items())[:6], flush=True)
    layouts = Counter()
    def step_check(owner, steps):
        groups = {x.name for x in types[owner].oneof_decl}
        for step in steps:
            layouts["steps"] += 1
            if step.field:
                if owner+"."+step.field in fields:
                    layouts["field"] += 1
                else:
                    assert step.field in groups, (owner, step.field)
                    layouts["oneof"] += 1
            if step.length_from_field:
                assert owner+"."+step.length_from_field in fields, (owner, step.length_from_field)
                layouts["length"] += 1
            step_check(owner, step.steps)
    for rid in sorted(linked_all):
        rule = a.rules[rid]
        if rule.HasField("element_layout"):
            layouts["owners"] += 1
            step_check(rule.element_layout.element_message.removeprefix(PKG), rule.element_layout.steps)
    print("Backlinks", dict(layouts))
    assert layouts == ({"owners": 205, "steps": 903, "field": 606, "oneof": 30, "length": 24}
                       if nas else {"owners": 2, "steps": 6, "field": 3, "oneof": 1})
    assert timing == ({"active_earlier": 793, "active_later": 8, "metadata_earlier": 27,
                       "metadata_later": 11} if nas else {"active_earlier": 5})
    checks = forward_checks(a, facts, delayed) if nas else {}
    report = dict(forward_checks=checks, plan=plan, path_count=len(expected), layouts=layouts, timing=timing,
                  selectors=structural, selector_paths=selector_paths,
                  later_reads=[[*k, v] for k, v in sorted(delayed.items())],
                  descriptor=sha256(descriptor.read_bytes()).hexdigest(), roots=roots, library_seeds=extra,
                  fields=len(fields), types=len(types), referenced=sorted(linked_live),
                  library_rules=sorted(linked_all-linked_live), unused=sorted(a.rules.keys()-linked_all),
                  reads=reads, counts=counts, refs=schema_refs, complete_execution=False)
    import directional
    directional.run(a, nas, report, types, fields, facts, locate, expressions)
    if "PLAN_EVIDENCE" in os.environ:
        dest = Path(os.environ["PLAN_EVIDENCE"])
        (dest/"scope-review.json").write_text(json.dumps(report)+"\n", encoding="utf-8")


def slot_image(types, facts, children, refs_by_source, roots, extra, rules, dependencies):
    """Finite topology only. Parent-relative slots never capture a caller path."""
    order, code, listed = [], {}, defaultdict(list)
    for path, _, rid in refs_by_source:
        listed[path].append(rid)

    def visit(owner):
        if owner in code:
            return code[owner]
        slots = []
        m = types[owner]
        for d in m.field:
            k = owner+"."+d.name
            child = children[owner].get(d.name)
            arm = (m.oneof_decl[d.oneof_index].name if d.HasField("oneof_index")
                   and not d.proto3_optional else None)
            slots.append([d.number, d.name, facts[k].encoding_order, arm,
                          visit(child) if child else None, listed[k]])
        code[owner] = len(order)
        order.append([owner, slots, listed[owner]])
        return code[owner]

    starts = [(r, visit(r)) for r in roots+extra]
    def check(nodes):
        assert len(nodes) == len(types)
        seen, rule_ids = set(), set()
        for i, (owner, slots, links) in enumerate(nodes):
            assert owner not in seen and owner in types
            seen.add(owner)
            assert links == listed[owner]
            rule_ids.update(links)
            m = types[owner]
            assert len(slots) == len(m.field)
            for d, (number, name, pos, arm, target, ids) in zip(m.field, slots, strict=True):
                key = owner+"."+d.name
                assert (number, name, pos) == (d.number, d.name, facts[key].encoding_order)
                group = None
                if d.HasField("oneof_index") and not d.proto3_optional:
                    group = m.oneof_decl[d.oneof_index].name
                assert arm == group and ids == listed[key]
                rule_ids.update(ids)
                if d.type == d.TYPE_MESSAGE:
                    assert target is not None and 0 <= target < i
                    assert d.type_name == "."+PKG+nodes[target][0]
                else:
                    assert target is None
        assert closure(rule_ids, dependencies) == rules
        assert all(nodes[i][0] == r for r, i in starts)
        assert closure([i for _, i in starts], {
            i: [s[4] for s in slots if s[4] is not None]
            for i, (_, slots, _) in enumerate(nodes)}) == set(range(len(nodes)))

    check(order)
    # Reconstruct occurrence paths by following only plan indices.
    actual = Counter()
    def descend(i, path):
        owner, slots, _ = order[i]
        for number, name, _, _, target, _ in slots:
            actual[(".".join(path+(name,)), owner, number)] += 1
            if target is not None:
                descend(target, path+(name,))
    for owner, i in starts:
        descend(i, (owner,))
    first = next(s for _, slots, _ in order for s in slots if s[4] is not None)
    for idx, replacement in [(0, -1), (2, -1), (3, "bogus"), (4, len(order)), (5, ["orphan"])]:
        old = first[idx]
        first[idx] = replacement
        try:
            check(order)
        except AssertionError:
            pass
        else:
            raise AssertionError("slot drift")
        finally:
            first[idx] = old
    check(order)
    return dict(roots=starts[:len(roots)], library=starts[len(roots):], types=order,
                columns=["pb", "field", "order", "oneof", "callee", "rules"]), actual
