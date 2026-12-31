"""RC1 directional evidence. Keep structural and dynamic claims separate."""
from collections import Counter, defaultdict
from hashlib import sha256
import json
import os
from pathlib import Path


def name(value, attr):
    kind = value.DESCRIPTOR.fields_by_name[attr].enum_type
    return kind.values_by_number[getattr(value, attr)].name.split("_")[-1]


def guard_paths(a, report, types, fields, facts, locate, expressions):
    stats, risks = Counter(), Counter()
    records = []
    def classify(site, source, presence):
        if not source:
            return "wire", []
        s, t = source.split("."), site.split(".")
        j = next(i for i, (x, y) in enumerate(zip(s, t)) if x != y)
        before = locate(".".join(s[:j+1]))
        after = locate(".".join(t[:j+1]))
        if facts[before].encoding_order >= facts[after].encoding_order:
            return "deferred", [before]
        guards = []
        for k in range(j, len(s)):
            key = locate(".".join(s[:k+1]))
            d, f = fields[key], facts[key]
            # A presence fact still needs its owning scope to exist.
            if presence and k == len(s)-1:
                continue
            if d.HasField("oneof_index") and not d.proto3_optional:
                guards.append(key+"#arm")
            if f.condition_rule_id or f.presence in (2, 3) or d.proto3_optional:
                guards.append(key+"#optional")
            if d.label == d.LABEL_REPEATED:
                guards.append(key+"#list")
        return ("guarded" if guards else "prior"), guards

    for rid, idx, node, scope, site, mode, source in report["reads"]:
        rule = a.rules[rid]
        binding = rule.condition.bindings[idx]
        op = dict(expressions(binding.expression))[node]
        if rule.DESCRIPTOR.fields_by_name["readiness"].enum_type.values_by_number[rule.readiness].name.endswith("SEMANTIC_ONLY"):
            continue
        presence = name(op, "kind") == "PRESENCE"
        order, guards = classify(site, source, presence)
        direction = name(binding, "scope")
        stats[direction+"/"+order] += 1
        records.append([rid, idx, node, direction, site, source, order, guards])
        if order == "guarded":
            risks[(rid, locate(source), name(op,"operator"), tuple(guards))] += 1
    for site, kind, source in report["selector_paths"]:
        order, guards = classify(site, source, False)
        stats["key/"+order] += 1
        records.append([kind, None, None, "key", site, source, order, guards])
        if order in ("guarded", "deferred"):
            risks[("key", locate(source), "-", tuple(guards))] += 1
    print("Guard", dict(stats), len(risks), flush=True)
    for k,n in risks.most_common(45):
        print("Access", n, *k)
    return records


def run(a, nas, report, types, fields, facts, locate, expressions):
    records = guard_paths(a, report, types, fields, facts, locate, expressions)
    if "PLAN_EVIDENCE" in os.environ:
        dest = Path(os.environ["PLAN_EVIDENCE"])
        (dest/"directional.json").write_text(json.dumps(records)+"\n", encoding="utf-8")
