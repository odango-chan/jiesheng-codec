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
    return records


def dispositions(a, nas, records, locate, facts, expressions):
    counts = Counter()
    cases = Counter()
    def proof(row):
        rid, idx, node, direction, site, source, order, guards = row
        if not nas:
            b = a.rules[rid].condition.bindings[idx]
            mid, = b.expression.operand.integer_values
            owner, field = site.split(".")
            code = a.types[owner].options.Extensions[a.v6.nas_message].message_type_code
            assert source == owner+".message_id"
            assert a.directories[code][facts[locate(site)].iei][:2] == (mid, field)
            return "message_id"
        if order in ("prior","wire"):
            return order
        src, tgt = locate(source), locate(site)
        if order == "deferred":
            if tgt.endswith(".payload_container_type"):
                assert direction == "ENCODE"
                return "supplied_presence"
            assert direction == "BOTH"
            return "iphc_end" if tgt.startswith("IpHeaderCompressionConfiguration.") else "ecs_end"
        if src == "FiveGsMobileIdentity.supi_format":
            assert ".suci." in site or ".suci_identity." in site, site
            assert site.rsplit(".",2)[0] == source.rsplit(".",1)[0]
            return "identity"
        b = a.rules[rid].condition.bindings[idx]
        if src.startswith("SorTransparentContainer."):
            assert ".update_data." in site and source.rsplit(".",1)[0] == site.split(".update_data.")[0]
            def guard(key):
                x, = [x for x in a.rules[facts[key].condition_rule_id].condition.bindings
                      if x.field.field == key.split(".")[-1]]
                return x.expression.operand
            update = guard("SorTransparentContainer.update_data")
            assert guard(src) == update and update.field.field == "sor_data_type"
            assert list(update.enum_values) == ["SOR_DATA_TYPE_STEERING_OF_ROAMING_INFORMATION"]
            return "ack_excluded" if site.startswith("RegistrationComplete.") else "update"
        if rid == "R-5GMM-PAYLOAD-CONTAINER-CONTENT-VARIANT":
            assert site.split(".payload_container.")[0] == source.split(".payload_container_type.")[0]
            return "effective_key"
        if rid == "R-ECS-OPTIONAL-INFORMATION-PRESENCE":
            assert source.startswith("EcsAddress.information_indicators.")
            return "selected_block"
        # Earlier explicit presence must protect the exact provider, not
        # another field of the same type or a value from another invocation.
        first, second = b.expression.all_of.operands
        assert first.operand.operator == a.v8.NAS_CONDITION_OPERATOR_PRESENT
        assert node == ".all_of1" and second.HasField("operand")
        assert source.rsplit(".",1)[0] == site.rsplit(".",1)[0]+"."+first.operand.field.field
        return "presence_first"
    for r in records:
        label = proof(r)
        counts[label] += 1
        r.append(label)
    if not nas:
        assert counts == {"message_id":5}
        return counts
    print("Guard classes", dict(counts), flush=True)
    assert counts == dict(prior=1439,wire=104,identity=50,ack_excluded=5,update=5,
                          presence_first=9,effective_key=6,selected_block=2,
                          supplied_presence=2,iphc_end=4,ecs_end=2)
    return counts


def run(a, nas, report, types, fields, facts, locate, expressions):
    records = guard_paths(a, report, types, fields, facts, locate, expressions)
    decisions = dispositions(a, nas, records, locate, facts, expressions)
    import declaration_image
    source, plan = declaration_image.image(a, nas, types, facts, report, records)
    import prefix_review
    costs = prefix_review.paths(source, plan, report)
    composite = prefix_review.recovery(a, plan, a.container_oracle) if nas else {}
    if "PLAN_EVIDENCE" in os.environ:
        dest = Path(os.environ["PLAN_EVIDENCE"])
        (dest/"directional.json").write_text(json.dumps(dict(guards=records, classes=decisions, paths=costs, composite=composite))+"\n", encoding="utf-8")
