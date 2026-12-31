"""RC1 directional evidence. Keep structural and dynamic claims separate."""
from collections import Counter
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
    def classify_guard(row):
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
            assert direction == "ENCODE"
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
        label = classify_guard(r)
        counts[label] += 1
        r.append(label)
    if not nas:
        assert counts == {"message_id":5}
        return counts
    conditional = sum(r[6] == "guarded" and r[3] != "key" for r in records)
    selectors = sum(r[6] == "guarded" and r[3] == "key" for r in records)
    guarded = sum(counts[k] for k in ("identity","ack_excluded","update",
                                     "presence_first","effective_key","selected_block"))
    assert (conditional,selectors,guarded) == (57,20,77)
    assert guarded == conditional+selectors
    assert len(records) == 801+830 == counts["prior"]+counts["wire"]+8+guarded
    print("Guard classes", dict(counts), "guarded", guarded, flush=True)
    assert counts == dict(prior=1442,wire=104,identity=50,ack_excluded=5,update=5,
                          presence_first=9,effective_key=6,selected_block=2,
                          supplied_presence=2,iphc_end=4,ecs_end=2)
    return counts


def availability(a, nas, plan):
    """Exercise guarded loads with exact occurrence keys and poisoned alternatives."""
    from prefix_review import arguments, get_fields
    args = arguments(plan)
    rules = dict(plan["auxiliary"]["rules"])
    stats = Counter()
    def binding(rid, idx):
        cond = get_fields(get_fields(rules[rid])["condition"])
        return get_fields(cond["bindings"][idx])
    def operand(expr):
        return get_fields(get_fields(expr)["operand"])
    def probe(source, active, env):
        if not active:
            return "SKIP"
        if source not in env:
            return "UNAVAILABLE"
        return ("READ", env[source])

    for row in plan["auxiliary"]["guards"]:
        rid, idx, node, direction, site, source, order, edges, label = row
        if not nas:
            x = operand(binding(rid,idx)["expression"])
            assert get_fields(x["field"])["field"] == "message_id"
            wanted, = x["integer_values"]
            for mid in (1,2):
                use = probe(source,mid == wanted,{source:mid})
                assert (use != "SKIP") == (a.directories[225 if "Ul" in site else 226][
                    args[site]["iei"]][0] == mid)
                stats["message_id"] += 1
            continue
        if order != "guarded" and rid != "R-5GMM-PAYLOAD-CONTAINER-CONTENT-VARIANT":
            continue
        if label == "identity":
            key = "FiveGsMobileIdentity.supi_format"
            r = args[key]["condition_rule_id"]
            b, = [item for item in a.rules[r].condition.bindings if item.field.field == "supi_format"]
            assert b.expression.operand.field.field == "type_of_identity"
            code, = [a.enums[a.field("FiveGsMobileIdentity","type_of_identity").type_name.split(".")[-1]][n] for n in b.expression.operand.enum_values]
            assert code == 1
            choices = [(i == code, i == 1) for i in range(8)]
        elif label in ("update","ack_excluded"):
            m = site.split(".")[0]
            cap = args[m+".sor_transparent_container"]["value_max_octets"]
            need = 1+sum(args["SorUpdateData."+f]["bit_width"] for f in ("sor_mac_iausf","counter_sor"))//8
            assert need == 19
            choices = [(bit == 0 and cap >= need, not bit and m == "RegistrationAccept")
                       for bit in (0,1)]
        elif label == "presence_first":
            test = get_fields(get_fields(binding(rid,idx)["expression"])["all_of"])
            first = operand(test["operands"][0])
            assert first["operator"] == a.v8.NAS_CONDITION_OPERATOR_PRESENT
            assert get_fields(first["field"])["field"] == source.split(".")[-2]
            choices = [(status == "keep", status == "keep") for status in ("absent","skip","keep")]
        elif label == "selected_block":
            # A validated address/validity prefix is an explicit premise.
            choices = [(addr in (0,1,2) and rem > 0, addr != 15 and bool(rem))
                       for addr in (0,1,2,15) for rem in (0,1)]
        else:
            assert rid == "R-5GMM-PAYLOAD-CONTAINER-CONTENT-VARIANT"
            op = operand(binding(rid,idx)["expression"])
            for value in (None,"ignored","pending",0,13,14,1,10,15):
                active = isinstance(value,int) and value not in (0,13,14)
                if not active:
                    assert probe(source,False,{}) == "SKIP"
                    stats["hold_or_exclude"] += 1
                    continue
                # Complement is defined only after domain and retention checks.
                match = value in op["integer_values"]
                if op["operator"] == a.v8.NAS_CONDITION_OPERATOR_NOT_IN:
                    match = not match
                else:
                    assert op["operator"] == a.v8.NAS_CONDITION_OPERATOR_EQUALS
                want = {10:"event_notification",15:"multiple_payloads"}.get(value,"payload_content")
                assert match == site.endswith("."+want)
                stats["payload_branch"] += 1
            choices = [(False,False),(True,True)]
        for active, permitted in choices:
            env = {"other."+source: 255}
            result = probe(source,active,env)
            assert result == ("UNAVAILABLE" if permitted else "SKIP")
            stats[result] += 1
            env[source] = 0
            assert probe(source,active,env) == (("READ",0) if permitted else "SKIP")
            stats["explicit_zero" if permitted else "inactive"] += 1

    if nas:
        # Keep both masks excluded on send. Receive has separate bindings.
        for rid, expected, absent in [
                ("R-IPHC-ADDITIONAL-PARAMETERS","additional_context_parameters_type",
                 ["additional_context_parameters_container"]),
                ("R-ECS-OPTIONAL-INFORMATION-PRESENCE","information_indicators",
                 ["ecs_authentication_methods","ecs_supported_plmns_information_list"])]:
            row = binding(rid,0)
            assert row["scope"] == a.rc.NAS_CONDITION_SCOPE_ENCODE
            assert get_fields(row["field"])["field"] == expected
            assert row["presence_relation"] == a.v8.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
            expr = get_fields(row["expression"])
            if "all_of" in expr:
                inner = get_fields(get_fields(expr["all_of"])["operands"][0])
                tests = [operand(e) for e in get_fields(inner["any_of"])["operands"]]
            else:
                tests = [get_fields(expr["operand"])]
            assert all(x["operator"] == a.v8.NAS_CONDITION_OPERATOR_PRESENT for x in tests)
            assert [get_fields(x["field"])["field"] for x in tests] == absent
            # Present block and no leaf violates the actual equivalence.
            assert not any(get_fields(x["field"])["field"] in {expected} for x in tests)
            stats["send_excluded_masks"] += 1
    print("Access probes",dict(stats),flush=True)
    return stats


def run(a, nas, report, types, fields, facts, locate, expressions):
    records = guard_paths(a, report, types, fields, facts, locate, expressions)
    decisions = dispositions(a, nas, records, locate, facts, expressions)
    import declaration_image
    source, plan = declaration_image.image(a, nas, types, facts, report, records)
    import prefix_review
    access = availability(a, nas, plan)
    tails, exits = {}, {}
    if nas:
        import tail_review
        tails = tail_review.run(a, plan)
        import exit_checks
        exits = exit_checks.run(a, plan)
    costs = prefix_review.paths(source, plan, report)
    composite = prefix_review.recovery(a, plan, a.container_oracle) if nas else prefix_review.ap_send(a, plan)
    import support_scope
    report["support"] = support_scope.join(a, nas, source, plan, report)
    if "PLAN_EVIDENCE" in os.environ:
        dest = Path(os.environ["PLAN_EVIDENCE"])
        (dest/"directional.json").write_text(json.dumps(dict(
            descriptor=report["descriptor"], guards=records, classes=decisions,
            access=access, tails=tails, exits=exits, paths=costs, composite=composite, executable=False))+"\n", encoding="utf-8")
