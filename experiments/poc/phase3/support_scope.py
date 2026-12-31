"""Join existing Phase 3 evidence. No new protocol rules or execution claims."""
from collections import Counter, defaultdict
from hashlib import sha256
import json

from google.protobuf import descriptor_pb2 as pb
from prefix_review import arguments, get_fields
from source_spans import FIXED


def fields_and_rules(a, nas, source, plan, report):
    name = "NAS" if nas else "NEWNAS"
    raw = (a.home/"original.pb" if nas else a.folder.parent/"schema.pb").read_bytes()
    pin = sha256(raw).hexdigest()
    assert pin == FIXED[name][0]
    opt = a.v8 if nas else a.v6
    # Use the original FDS for file, owner, field number and extension identity.
    # Fixed v8 and v6 options live in different descriptor pools.
    fixed = {}
    for file in pb.FileDescriptorSet.FromString(raw).file:
        if file.package != "ca.protocol.nas.v1" or (not nas and file.name != a.source):
            continue
        for m in file.message_type:
            for f in m.field:
                key = m.name+"."+f.name
                assert key not in fixed
                fixed[key] = [file.name, f.number, opt.nas.number if f.options.HasExtension(opt.nas) else None]
    # A declaration location is (owner, group, arm). Pool indices are local
    # to this exact candidate, and are never used as source identities.
    links = {}
    for node, (owner, _, groups) in enumerate(plan["nodes"]):
        for group, (_, arms) in enumerate(groups):
            for arm, (_, child, idx) in enumerate(arms):
                slot = plan["parameters"][idx]
                key = owner+"."+slot["field"]
                assert key not in links and fixed[key][1] == slot["number"]
                links[key] = dict(fixed=fixed[key], node=node, group=group, arm=arm, parameter=idx)
    expected = {owner+"."+row["field"] for owner, rec in source.items() for row in rec["slots"]}
    assert links.keys() == fixed.keys() == expected, sorted(fixed.keys() ^ expected)[:5]
    assert {v["parameter"] for v in links.values()} == set(range(report["fields"]))
    aux = plan["auxiliary"]
    rules = {rid: i for i, (rid, _) in enumerate(aux["rules"])}
    assert set(rules).isdisjoint(report["unused"])
    assert rules.keys() | set(report["unused"]) == a.rules.keys()
    assert (len(rules),len(report["unused"])) == ((833,0) if nas else (8,488))
    for host, loc, index in aux["refs"]:
        assert host in links or host in source
    assert Counter((host,loc,aux["rules"][i][0]) for host,loc,i in aux["refs"]) == Counter(
        tuple(x) for x in report["refs"])
    return pin, links, rules


def nas_scope(a, args, rules):
    rows = a.prior("schema-fields-v8.csv")
    origins = {r["field_path"]: [r["ts_caption"], int(r["ts_data_row"]), r["direction"],
                                 r["ts_type_clause"]] for r in rows}
    extra = "PduSessionModificationRequest.unknown_information_elements"
    assert len(origins) == 669 and extra not in origins and args[extra]["decoder_only"]
    origins[extra] = ["#100", None, "RX only", "unknown IE storage"]
    # paths() already compared the independent #28 CSV with the RC1 graph.
    # Reuse the resulting pairs, including metadata and standalone origins.
    by_rule = defaultdict(list)
    for host, rid in sorted(a.checked_pairs):
        assert rid in rules
        by_rule[rid].append(host)
    assert sum(map(len,by_rule.values())) == 2148
    assert {row for row,_ in a.checked_sites.values()} == set(range(93,123))
    obligations = {}
    def bind(label, sites, tx, rx):
        assert label not in obligations and sites
        obligations[label] = dict(sites=sites, send=tx, receive=rx)

    for path,(row,rid) in sorted(a.checked_sites.items()):
        assert rid == args[path]["condition_rule_id"] and path in by_rule[rid]
        conditional = row in (108,113,121)
        bind("#28/"+str(row),[path],"positive trigger" if conditional else "send guard",
             "conditional missing" if conditional else "optional")
    bind("U1 / 8.2.6.1 / 8.2.12.1", ["RegistrationRequest.five_gs_mobile_identity",
         "DeregistrationRequestUeOriginating.five_gs_mobile_identity"],
         "4 is necessary for listed identities, not sufficient", "no new shared IE minimum")
    bind("U1 / 8.3.1.1 / 6.4.1.2", ["PduSessionEstablishmentRequest.port_management_information_container"],
         "5 at this site only", "do not infer port semantics from size")
    bind("9.11.3.51", ["RegistrationAccept.sor_transparent_container",
         "RegistrationComplete.sor_transparent_container"],
         "selected shape only", "17-octet ack cannot enter update")
    bind("8.2.34.1 / 9.11.3.89", ["RelayKeyRequest.relay_key_request_parameters"],
         "LV 21..255 only", "LV only, no retry")
    bind("5.4.5.3.2-3 / 8.2.11.3", ["DlNasTransport.additional_information",
         "DlNasTransport.payload_container_type","DlNasTransport.five_gmm_cause"],
         "type 11 needs route 24, even with cause 94", "94 does not authorize forwarding")
    bind("9.11.4.13", sorted(a.a4_scope.QOS)+["UnknownPacketFilterComponent.value"],
         "stop before unknown component value", "stop before unknown component value")
    bind("9.11.4.37", [a.a4_scope.PF,"Non3gppDelayBudgetEntry.packet_filters"],
         "PFPI=1 stop before filter list", "PFPI=1 stop before filter list")
    assert set(by_rule[a.a4_scope.UNKNOWN]) == set(a.a4_scope.QOS) | {a.a4_scope.PF}
    assert by_rule[a.a4_scope.DELAY] == [a.a4_scope.PF]
    bind("8.2.7.54.1 / 9.11.3.96", ["RegistrationAccept.registration_accept_type_6_ie_container",
         "Type6IeContainerEntry.extended_ladn_information"], "01 V=12..1784", "ignore delimited short 01")
    bind("8.2.19.37 / 5.4.4.3", ["ConfigurationUpdateCommand.extended_ladn_information"],
         "78 V=0..1784", "empty differs from absent")
    bind("9.11.3.39-40", ["PayloadContainer."+k for k in
         ("event_notification","multiple_payloads","payload_content")],
         "effective selector and AtMostOne", "effective selector and AtMostOne")
    bind("9.11.2.10", ["ServiceLevelAaContainer.parameters","ServiceLevelAaParameter.parameter_type"],
         "FollowedBy emitted", "FollowedBy before ignore")
    bind("9.11.4.24", ["IpHeaderCompressionConfiguration.additional_context_parameters_container"],
         "paired only", "allow type alone")
    bind("9.11.4.34", ["EcsAddress.information_indicators"],
         "keep send presence constraint", "allow explicit zero")

    ledger = json.loads((a.home/"delegates.json").read_text())
    pins = {k:v["version"] for k,v in dict(ledger["editions"],**ledger["external_editions"]).items()}
    modes = {"APPLICATION":"application","SELECTOR":"selected","TYPE6_UNKNOWN":"unknown",
             "UNKNOWN":"unknown","INCOMPLETE":"stop"}
    handoffs = {}
    for row in ledger["delegates"]:
        rid = row["id"]
        mode = modes.get(row["owners"][0],"standard")
        assert (mode == "stop") == (not row["framing_known"])
        assert row["full_value_validation"] is False and rid in rules
        for owner in row["owners"]:
            assert owner in pins or owner in modes or owner.startswith(("RFC","IEEE")), owner
        for path in row["fields"]:
            assert path not in handoffs and args[path]["delegation_rule_id"] == rid
            handoffs[path] = [rid,mode]
    assert set(handoffs) == {k for k,v in args.items() if v.get("delegation_rule_id")}
    assert len(handoffs) == 123 and len({v[0] for v in handoffs.values()}) == 115
    for row in ledger["delegates"]:
        mode = handoffs[row["fields"][0]][1]
        label = row["id"]
        tx = {"stop":"Unsupported","unknown":"no new transmit authority"}.get(mode,"bounded value only")
        rx = {"stop":"Unsupported","unknown":"owner-specific recovery"}.get(mode,"bounded value only")
        bind(label, row["fields"], tx, rx)
    assert Counter(v[1] for v in handoffs.values()) == dict(
        standard=111,application=4,selected=3,unknown=4,stop=1)
    print("Scope delegates",dict(Counter(v[1] for v in handoffs.values())),flush=True)
    return dict(origins=origins, rule_origins=by_rule, obligations=obligations,
                delegate_key="delegates.json/id", handoffs=handoffs)


def newnas_scope(a, args, rules):
    review = json.loads((a.folder/"a4-review.json").read_text())
    assert review["source"] == {"draft":"0.5","revision":34}
    assert review["protocol_reassembly"] == "BLOCKED" and not review["complete_acceptance"]
    assert review["descriptor_sha256"] == sha256((a.folder/"candidate.pb").read_bytes()).hexdigest()
    roots = ["NewNasUlCooperation.", "NewNasDlCooperation."]
    ids = [root+"message_id" for root in roots]
    ap = [root+"ap_container" for root in roots]
    opts = [roots[0]+"ue_capability", roots[0]+"os_type", roots[1]+"network_capability"]+ap
    entry = "NewNasApContainerEntry."
    body = "NewNasApContainerEntryBody."
    payload = body+"payload"
    entries = "NewNasApContainer.entries"
    length = entry+"entry_length"
    handoff = "R-NEWNAS-APPLICATION-PAYLOAD"
    assert args[payload]["delegation_rule_id"] == handoff and handoff in rules
    assert {k for k,v in args.items() if v.get("delegation_rule_id")} == {payload}
    # Keep the independent v0.5 review coordinates. An item can use several
    # slots and the same slot can have distinct structural and procedure roles.
    cases = [
        (ids+opts,"ID guards only","ID guards only"),
        ([roots[0]+"os_type","NewNasOsTypeIndication.value"],"UL raw octet","UL raw octet"),
        ([body+"flags"],"00/02/04 only","00/02/04 only"),
        ([body+n for n in ("pti","payload_id","fragment_offset","payload")],
         "single entry only","no assembled delivery"),
        ([entries,length,payload],"explicit empty distinct from absent","nonempty list, L>=6"),
        (ids+opts,"ordered unique","strict stop on unknown, repeat or disorder"),
        (ap+[entries,length,payload],"sum <= 65535","bounded by both lengths")]
    obligations = {}
    for i,(row,(sites,tx,rx)) in enumerate(zip(review["issues"],cases,strict=True),1):
        assert row["id"] == f"OI-{i:02d}" and row["status"] == "BLOCKING"
        obligations[row["id"]] = dict(sites=sites, clauses=row["clauses"], send=tx, receive=rx,
                                      full_protocol=row["status"], deferred=row["open"])
    for clause, sites, effect in [
        ("3.1-3.3", [root+n for root in roots for n in
          ("extended_protocol_discriminator","security_header_octet","message_type","message_id")],
         "four dispatch rows"),
        ("4.2/4.4", [opts[0],opts[2],"NewNasUeCapability.value","NewNasNetworkCapability.value"],
         "value length 1..255"),
        ("5.1-5.3", [entry+n for n in ("entry_type","intent","dialog","service","error")],
         "raw AP key and selected member")]:
        obligations[clause] = dict(sites=sites,send=effect,receive=effect)
    assert {k for r in obligations.values() for k in r["sites"]} == args.keys()
    return dict(obligations=obligations,handoffs={payload:[handoff,"application"]})


def join(a, nas, source, plan, report):
    pin, fields, rules = fields_and_rules(a,nas,source,plan,report)
    args = arguments(plan)
    out = (nas_scope if nas else newnas_scope)(a,args,rules)
    labels = defaultdict(list)
    for label,row in out["obligations"].items():
        assert row["sites"] and row["receive"] and row["send"]
        for key in row["sites"]:
            assert key in fields, key
            labels[key].append(label)
    if nas:
        roots = {k for k in fields if k.split(".")[0] in report["roots"]}
        assert out["origins"].keys() == roots
        assert out["rule_origins"].keys() == rules.keys()
        assert all(k in roots or k in report["library_seeds"]
                   for sites in out["rule_origins"].values() for k in sites)
    # Reverse the actual plan call edges, retaining occurrence paths for
    # shared children. A library seed cannot become a message entry.
    occurrences = defaultdict(list)
    def walk(i, path):
        owner, _, groups = plan["nodes"][i]
        for _, arms in groups:
            for _, child, idx in arms:
                name = plan["parameters"][idx]["field"]
                key = owner+"."+name
                assert fields[key]["parameter"] == idx
                occurrences[key].append(path+"."+name)
                if child is not None:
                    walk(child,path+"."+name)
    for i in plan["entry"]:
        walk(i,plan["nodes"][i][0])
    assert occurrences.keys() == fields.keys()
    assert sum(map(len,occurrences.values())) == report["path_count"]
    for key, loc in fields.items():
        loc.update(paths=occurrences[key], obligations=labels.get(key,[]))
    # Check the exported reverse links independently of the row order.
    # For NAS a nested path inherits a message table coordinate or a
    # separately authorised library seed. NEWNAS is an independent flat map.
    forward = Counter((label,k) for label,row in out["obligations"].items() for k in row["sites"])
    if nas:
        for paths in occurrences.values():
            for path in paths:
                first, field, *_ = path.split(".")
                assert first in report["library_seeds"] or first+"."+field in out["origins"]
    def verify():
        reverse = Counter()
        for k, loc in fields.items():
            owner, _, groups = plan["nodes"][loc["node"]]
            idx = groups[loc["group"]][1][loc["arm"]][2]
            slot = plan["parameters"][idx]
            assert loc["parameter"] == idx and owner+"."+slot["field"] == k
            assert slot["number"] == loc["fixed"][1]
            for label in loc["obligations"]:
                reverse[label,k] += 1
        assert reverse == forward
        for k,(rid,mode) in out["handoffs"].items():
            assert get_fields(plan["parameters"][fields[k]["parameter"]]["expanded"])["delegation_rule_id"] == rid
            assert plan["auxiliary"]["rules"][rules[rid]][0] == rid
            assert mode != "stop" or rid == "R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT"
    verify()
    first = next(iter(out["handoffs"]))
    target = fields[first]
    for obj, attr, bad in [(target,"parameter",len(fields)),
                           (target,"obligations",[]),
                           (out["handoffs"],first,["unbound","application"])]:
        old, obj[attr] = obj[attr], bad
        try:
            verify()
        except AssertionError:
            pass
        else:
            raise AssertionError("undetected support trace mutation")
        finally:
            obj[attr] = old
    verify()
    print("Support join",len(fields),report["path_count"],len(rules),len(out["obligations"]),
          "handoff paths",sum(len(occurrences[k]) for k in out["handoffs"]),flush=True)
    return dict(snapshot=pin, candidate=report["descriptor"], fields=fields,
                rule_index=rules, rejected_trace_mutations=3, execution_proved=False, **out)
