"""Bounded NAS exit checks over the indexed RC1 declaration. No runtime or peer."""
import json
from itertools import product
from pathlib import Path

from prefix_review import arguments, get_fields as fields


def p07(a, args, rules):
    suite = Path(__file__).resolve().parents[3]/"docs/engineering/profiles/nas/placement-vectors.json"
    row, = [r for r in json.loads(suite.read_text(encoding="utf8"))["rows"] if r["id"] == "P07"]
    owner = row["owner"].split(".")[-1]
    assert a.messages[owner].options.Extensions[a.rc.STRUCTURE].layout_rule_id == row["layout"]
    assert args["ExtendedLadnInformation.ladns"]["element_layout_rule_id"] == row["layout"]
    placement = fields(fields(rules[row["rule"]])["placement"])
    layout = fields(fields(rules[row["layout"]])["element_layout"])
    assert layout["element_message"] == row["owner"]
    assert placement["kind"] == a.rc.NAS_PLACEMENT_KIND_TRAILER_AFTER_BLOCK
    segs = list(map(fields, placement["segments"]))
    assert [s["segment"] for s in segs] == [1, 2, 3, 4]
    assert all(fields(f)["message"] == row["owner"] for s in segs for f in s["fields"])
    names = [[fields(f)["field"] for f in s["fields"]] for s in segs]
    assert names == row["segments"]
    steps = list(map(fields, layout["steps"]))
    assert steps.pop()["kind"] == a.rc.NAS_LAYOUT_STEP_KIND_END
    assert steps[1]["field"] == placement["after_block"] == row["anchor"]
    assert [[s["field"]] for s in steps[2:]] == names
    limits = []
    for i, step in enumerate(steps):
        key = owner+"."+step["field"]
        f = args[key]
        assert a.field(owner, step["field"]).number == i+1
        if i >= 2:
            assert f["placement_rule_id"] == row["rule"]
        if i % 2:
            assert step["length_from_field"] == steps[i-1]["field"]
            assert step["kind"] == a.rc.NAS_LAYOUT_STEP_KIND_FIELD
        else:
            assert step["kind"] == a.rc.NAS_LAYOUT_STEP_KIND_LENGTH_FIELD
            assert step["length_width"] == a.rc.NAS_LENGTH_INDICATOR_ONE_OCTET
            # Only the first prefix has an absolute bit position. P07's
            # variable prefixes take their widths from the layout steps.
            if i == 0 or "bit_width" in f:
                assert f["bit_width"] == 8*step["length_width"]
            assert step["length_derivation_rule_id"] == f["length_derivation_rule_id"]
            limits.append((f["value_min"], f["value_max"]))
    assert limits == [(1,100),(1,8),(7,112)]
    assert [sum(x)+3 for x in zip(*limits)] == [12,223]

    def entry(raw, start, stop):
        spans = []
        for lo, hi in limits:
            if start >= stop:
                return None
            n = raw[start]
            start += 1
            if not lo <= n <= hi or n > stop-start:
                return None
            spans.append([start, start+n])
            start += n
        return spans

    good, = row["positive"]
    bad, = row["negative"]
    value = bytes.fromhex(good["hex"])
    short = bytes.fromhex(bad["hex"])
    origins = []
    for b in (0,3):
        spans = entry(bytes(b)+value+b"\xff", b, b+len(value))
        assert spans == [[b+1,b+3],[b+4,b+5],[b+6,b+13]]
        assert entry(bytes(b)+short+value, b, b+len(short)) is None
        assert all(entry(bytes(b)+value, b, b+n) is None for n in range(len(value)))
        origins.append(spans)
    # Framing only. A width in range never certifies child syntax.
    arm = args["Type6IeContainerEntry.extended_ladn_information"]
    update = args["ConfigurationUpdateCommand.extended_ladn_information"]
    assert (arm["discriminator"], update["iei"]) == (1,120)
    assert (arm["value_min_octets"], update["value_min_octets"]) == (12,0)
    assert arm["value_max_octets"] == update["value_max_octets"] == 1784
    assert args["RegistrationAccept.registration_accept_type_6_ie_container"]["iei"] == 125
    assert args["Type6IeContainerEntry.length"]["bit_width"] == 16
    assert len(value) == 13
    return dict(layout=row["layout"], placement=row["rule"], spans=origins,
                strict_cuts=2*len(value), value_lengths={"7D/01":[12,1784],"78":[0,1784]})


def run(a, plan):
    args = arguments(plan)
    rules = dict(plan["auxiliary"]["rules"])
    slots = {}
    for owner, _, groups in plan["nodes"]:
        for _, arms in groups:
            for op, child, i in arms:
                s = plan["parameters"][i]
                slots[owner+"."+s["field"]] = (i, s["number"], op, child)

    def ref(f):
        x = fields(f)
        return x["message"].split(".")[-1]+"."+x["field"]

    def consistency(key, kind):
        rule = fields(rules[key])
        assert rule["id"] == key
        check = fields(rule["consistency"])
        assert check["kind"] == kind
        keys = list(map(ref, check["fields"]))
        assert {k for k, v in args.items() if v.get("consistency_rule_id") == key} == set(keys)
        return check, keys

    exclusive = "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY"
    variant = "R-5GMM-PAYLOAD-CONTAINER-CONTENT-VARIANT"
    _, keys = consistency(exclusive, a.rc.NAS_CONSISTENCY_KIND_MUTUAL_EXCLUSION)
    assert keys == ["PayloadContainer."+x for x in ("event_notification","multiple_payloads","payload_content")]
    assert [slots[k][1] for k in keys] == [1,2,3]
    assert all(args[k]["condition_rule_id"] == variant for k in keys)
    tests = {}
    for item in fields(fields(rules[variant])["condition"])["bindings"]:
        binding = fields(item)
        assert binding["scope"] == a.rc.NAS_CONDITION_SCOPE_BOTH
        assert binding["presence_relation"] == a.v8.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
        op = fields(fields(binding["expression"])["operand"])
        assert ref(op["field"]) == "PayloadContainerType.payload_container_type_value"
        k = ref(binding["field"])
        assert k not in tests
        tests[k] = (op["operator"], op["integer_values"])
    eq, other = a.v8.NAS_CONDITION_OPERATOR_EQUALS, a.v8.NAS_CONDITION_OPERATOR_NOT_IN
    assert [tests[k] for k in keys] == [(eq,[10]),(eq,[15]),(other,[10,15])]
    owners = sorted(m for m, f in a.uses("PayloadContainer") if f == "payload_container")
    assert owners == ["ControlPlaneServiceRequest","DlNasTransport","RegistrationRequest","UlNasTransport"]
    guarded = [(scope,site,source) for rid,_,_,scope,site,source,*_ in plan["auxiliary"]["guards"]
               if rid == variant]
    assert len(guarded) == 12, guarded
    assert set(guarded) == {("BOTH",owner+".payload_container."+k.split(".")[-1],
                             owner+".payload_container_type.payload_container_type_value")
                            for owner in owners for k in keys}, guarded
    # Same-activation value only. No complemented match for unavailable evidence.
    counts = {"checked":0, "selected":0, "unavailable":0}
    for mask in range(8):
        assert (sum(bool(mask & (1<<i)) for i in range(len(keys))) <= 1) == (mask in (0,1,2,4))
    for owner, value, mask in product(owners, [*range(16),None,"ignored","pending"], range(8)):
        assert args[owner+".payload_container_type"]["encoding_order"] < args[owner+".payload_container"]["encoding_order"]
        counts["checked"] += 1
        if value in (None,"ignored","pending",0,13,14):
            counts["unavailable"] += 1
            continue
        matched = [k for k,(op,values) in tests.items() if (value in values) == (op == eq)]
        chosen, = matched
        present = {k for i,k in enumerate(keys) if mask & (1<<i)}
        accepted = len(present) <= 1 and present == {chosen}
        assert accepted == (mask == {10:1,15:2}.get(value,4))
        counts["selected"] += accepted
    assert counts == dict(checked=608,selected=52,unavailable=192)

    rid = "R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING"
    check, lists = consistency(rid, a.rc.NAS_CONSISTENCY_KIND_SEQUENCE_PAIRING)
    pair = fields(check["sequence_pairing"])
    host, = lists
    assert host == ref(pair["list_field"]) == "ServiceLevelAaContainer.parameters"
    _, _, op, child = slots[host]
    assert op == "repeat.call" and plan["nodes"][child][0] == "ServiceLevelAaParameter"
    key = "ServiceLevelAaParameter."+pair["discriminator_field"]
    assert key == "ServiceLevelAaParameter.parameter_type" and key in slots
    left, = pair["first_values"]
    right, = pair["second_values"]
    assert (left,right) == (64,112) and pair["adjacent"] and not pair.get("one_to_one", False)

    def fold(xs):
        pending = False
        for v in xs:
            if pending and v != right:
                return False
            pending = v == left
        return not pending

    totals = {}
    for projection, alphabet in [("wire_before_ignore",(16,64,96,112)), ("emitted",(16,64,112))]:
        checked = passed = 0
        for n in range(5):
            for xs in product(alphabet, repeat=n):
                expected = all(xs[i+1:i+2] == (112,) for i,x in enumerate(xs) if x == 64)
                assert fold(xs) == expected
                checked += 1
                passed += expected
        totals[projection] = [checked,passed]
    assert not fold([64,96,112]) and fold([64,112])
    assert not fold([64]) and fold([112])  # no pairing across calls
    p = p07(a,args,rules)
    print("Exit checks",counts,totals,p,flush=True)
    return dict(P07=p, checks=[
        dict(rule=exclusive, op="AtMostOne", inputs={k:slots[k] for k in keys},
             selection=variant, guards=guarded, owners=owners, masks=8, results=counts),
        dict(rule=rid, op="FollowedBy", inputs={k:slots[k] for k in [host,key]},
             first=left, second=right, projections=totals)])
