"""Prefix equivalence for projected traces. No production cost calibration."""
from collections import Counter
from itertools import product


def event(site, action, *, read=0, write=0, depth=0, repeats=0, steps=1, alloc=0, live=0):
    # Negative live/depth releases use no new credit. Allocation is cumulative.
    return (site, action, (0, read, write, depth, repeats, steps, alloc, live))


def oracle(trace):
    # Mathematical thresholds. An event is funded iff its entire prefix fits.
    high = [0]*8
    total = [0]*8
    for site, action, delta in trace:
        total = [x+y for x,y in zip(total, delta, strict=True)]
        assert min(total) >= 0
        high = [max(x,y) for x,y in zip(high,total)]
        yield (site, action, tuple(high), tuple(total))


def run(trace, limits):
    used, active = [0]*8, [0]*8
    for i,(site, action, cost) in enumerate(trace):
        demand = used.copy()
        for j, delta in enumerate(cost):
            if j in (3,7):
                demand[j] = max(used[j], active[j]+delta)
            else:
                demand[j] += delta
            if demand[j] > limits[j]:
                return i, site, action, j, tuple(used)
        used = demand
        active[3] += cost[3]
        active[7] += cost[7]
        yield tuple(used), (active[3],active[7])


def compare(expected, actual, stats, replay=False):
    # Stable event identity including actions that do not raise any threshold.
    peaks = (0,)*8
    high = (2**63-1,)*8
    paid = []
    for idx, (src, result) in enumerate(zip(oracle(expected),run(actual, high),strict=True)):
        site, op, need, total = src
        assert actual[idx][:2] == (site, op)
        assert result == (need,(total[3],total[7]))
        assert actual[idx][2] == expected[idx][2]
        changed = [j for j in range(8) if need[j] > peaks[j]]
        # Each changed coordinate denies on [previous, need-1]. Intersect
        # with earlier-coordinate success to select the first failing one.
        stats["intervals"] += len(changed)
        if replay:
            for j in changed:
                limit = list(high)
                limit[j] = need[j]-1
                for k in changed:
                    if k > j:
                        limit[k] = peaks[k]
                prog = run(actual,limit)
                assert [next(prog) for _ in paid] == paid
                try:
                    next(prog)
                except StopIteration as err:
                    assert err.value == (idx,site,op,j,peaks)
                else:
                    raise AssertionError("missed denial")
                stats["denied"] += 1
        paid.append(result)
        peaks = need
    stats["traces"] += 1
    stats["events"] += len(paid)


def paths(source, plan, report):
    # One path per declaration occurrence. Charge only the structural
    # transitions on that path, without inventing a successful packet.
    table = {}
    def descend(owner, prefix, stack):
        for slot in source[owner]["slots"]:
            path = prefix+"."+slot["field"]
            seq = stack+[(path,slot["repeated"],bool(slot["group"]))]
            assert path not in table
            table[path] = seq
            if slot["child"]:
                descend(slot["child"], path, seq)
    for root in report["roots"]+report["library_seeds"]:
        descend(root, root, [])
    def contract(seq, phase):
        events = []
        for k, repeated, grouped in seq:
            events.append(event(k,phase+"/transition",depth=1))
            if grouped:
                events.append(event(k,phase+"/selected"))
            if repeated:
                events.append(event(k,phase+"/item",repeats=1))
        for k,_,_ in reversed(seq):
            events.append(event(k,phase+"/return",depth=-1,steps=0))
        return events
    stats = Counter()
    def walk(i, prefix, entering, leaving):
        for group, arms in plan["nodes"][i][2]:
            for op, child, index in arms:
                key = prefix+"."+plan["parameters"][index]["field"]
                costs = entering+[event(key,phase+"/transition",depth=1)]
                if group:
                    costs.append(event(key,phase+"/selected"))
                if op.startswith("repeat."):
                    costs.append(event(key,phase+"/item",repeats=1))
                exits = [event(key,phase+"/return",depth=-1,steps=0)]+leaving
                assert key not in seen
                seen.add(key)
                compare(contract(table[key],phase), costs+exits, stats, replay=True)
                if child is not None:
                    walk(child, key, costs, exits)
    for phase in ("receive","measure","emit"):
        seen = set()
        for i in plan["entry"]:
            walk(i,plan["nodes"][i][0],[],[])
        assert seen == table.keys()
    assert len(table) == report["path_count"]
    assert stats["denied"] == stats["intervals"]
    # Equal final totals may hide a changed first denial or an earlier
    # publication. Keep path identities and zero-charge release actions too.
    trial = [event("first","visit",depth=1), event("second","step",steps=2),
             event("second","release",steps=0,depth=-1)]
    for mutant in (trial[::-1],trial[:-1],trial+trial[-1:],
                   [event("first","visit",depth=1,steps=2),event("second","step"),trial[-1]],
                   [trial[0],event("other","step",steps=2),trial[-1]]):
        try:
            compare(trial,mutant,Counter())
        except (AssertionError,ValueError):
            stats["mutations"] += 1
        else:
            raise AssertionError("prefix drift")
    print("Path costs", dict(stats), flush=True)
    return stats

def get_fields(tree):
    return {k.split(".")[-1]:v for k,_,_,_,v in tree[1]}


def arguments(plan):
    args = {}
    for owner, _, groups in plan["nodes"]:
        for group, arms in groups:
            for op, child, i in arms:
                slot = plan["parameters"][i]
                args[owner+"."+slot["field"]] = get_fields(slot["expanded"])
    return args


def recovery(a, plan, rx):
    # Registration Accept 7D followed by 4B. No parsing of opaque child
    # content. Costs are explicit units for this bounded projection only.
    args = arguments(plan)
    tag = args["RegistrationAccept.registration_accept_type_6_ie_container"]["iei"]
    nxt = args["RegistrationAccept.ran_timing_synchronization"]["iei"]
    assert (tag, nxt) == (125,75)
    bounds = {}
    for key,x in args.items():
        if key.startswith("Type6IeContainerEntry.") and "discriminator" in x:
            d = a.field(*key.split("."))
            if d.type_name in a.ies:
                ie = a.ies[d.type_name]
                bounds[x["discriminator"]] = (x.get("value_min_octets", ie.value_min_octets),
                                              x.get("value_max_octets", ie.value_max_octets))
    assert bounds[1] == (12,1784)
    assert bounds[2][0] == 14 and bounds[3] == bounds[4] == (0,805)
    mandatory = set(a.rules[a.delta.UNKNOWN6].delegated.comprehension_required_iei)
    assert mandatory == {126,127}
    def frame(k,b=b""):
        return bytes([k])+len(b).to_bytes(2,"big")+b
    suffix = frame(70,frame(126)+bytes([nxt,1,0]))
    samples = (frame(2),frame(2,bytes(14)),frame(3),frame(4),suffix,frame(126),frame(127))
    stats, actions = Counter(), Counter()

    def schedule(raw):
        # Build expected semantic events from independent region accounting.
        end = 3+int.from_bytes(raw[1:3],"big")
        trace = [event(0,"open",read=3,depth=1,alloc=1,live=1)]
        p, ranks = 3, set()
        if end > len(raw):
            return trace
        while p < end:
            trace.append(event(p,"attempt",repeats=1,depth=1))
            if p+3 > end:
                trace.append(event(p,"residue",read=end-p,depth=-1,alloc=1,live=1))
                break
            k, width = raw[p], int.from_bytes(raw[p+1:p+3],"big")
            trace.append(event(p,"header",read=3,steps=24))
            if width > end-p-3:
                trace.append(event(p,"residue",read=end-p-3,depth=-1,alloc=1,live=1))
                break
            trace.append(event(p,"classify"))
            if k in (126,127):
                return trace
            if k not in (1,2,3,4):
                op = "unknown"
            elif k in ranks:
                op = "duplicate"
            elif any(old > k for old in ranks):
                op = "order"
            elif k == 1 and not 15 <= width+3 <= 1787:
                op = "malformed"
            elif k == 2 and width < 14:
                op = "malformed"
            else:
                op = "keep"
            if k in (1,2,3,4):
                ranks.add(k)
            trace.append(event(p,op,read=width,depth=-1,alloc=1,live=1))
            p += width+3
        trace.append(event(end,"handoff",depth=-1))
        return trace

    class Denied(Exception):
        pass

    def execute(raw, deny=None):
        p, seen, staged, trace = 3, set(), [], []
        def act(*args,**kw):
            if len(trace) == deny:
                raise Denied
            trace.append(event(*args,**kw))
        try:
            act(0,"open",read=3,depth=1,alloc=1,live=1)
            stop = p+int.from_bytes(raw[1:3],"big")
            if stop > len(raw):
                return ("STOP",None),trace
            while p != stop:
                start = p
                act(p,"attempt",depth=1,repeats=1)
                if stop-p >= 3:
                    act(p,"header",read=3,steps=24)
                    k = raw[p]
                    following = p+3+int.from_bytes(raw[p+1:p+3],"big")
                    p += 3
                else:
                    following = stop+1
                if following > stop:
                    act(start,"residue",read=stop-p,depth=-1,alloc=1,live=1)
                    p = stop
                    break
                act(start,"classify")
                if k in mandatory:
                    return ("ESCALATE",None),trace
                if k not in bounds:
                    op = "unknown"
                elif k in seen:
                    op = "duplicate"
                elif k < max(seen, default=0):
                    seen.add(k)
                    op = "order"
                else:
                    seen.add(k)
                    lo, hi = bounds[k]
                    op = "keep" if lo <= following-p <= hi else "malformed"
                act(start,op,read=following-p,depth=-1,alloc=1,live=1)
                if op == "keep":
                    staged.append(k)
                p = following
            act(stop,"handoff",depth=-1)
            return (staged,raw[stop:]),trace
        except Denied:
            return ("BUDGET",None),trace

    def check(raw):
        expected = schedule(raw)
        result, actual = execute(raw)
        assert result == rx(raw)
        compare(expected,actual,stats,replay=True)
        for i in range(len(actual)):
            fault, prefix = execute(raw,i)
            assert fault == ("BUDGET",None) and prefix == expected[:i]
            stats["rollback"] += 1
        actions.update(x[1] for x in actual)
        stats["success" if isinstance(result[0],list) else result[0]] += 1

    for size in (1,2,3):
        for parts in product(samples,repeat=size):
            for last in (b"", b"\x02", b"\x02\x00", b"\x02\x00\x03\x01"):
                check(frame(tag,b"".join(parts)+last)+bytes([nxt,1,0]))
    check(frame(tag,frame(3)+frame(4))[:-1])
    assert {"malformed","duplicate","order","residue","unknown","handoff","keep"} <= actions.keys()
    print("Recovery",dict(stats),dict(actions),flush=True)
    base = dict(stats=stats,events=actions)
    stats, actions = Counter(), Counter()
    # Keep the original 1,597 outcomes separately comparable.
    for n in (0,11,12,13,1784,1785):
        for trailer in (frame(3), frame(1,bytes(13))+frame(3), frame(126)):
            check(frame(tag,frame(1,bytes(n))+trailer)+bytes([nxt,1,0]))
    assert stats["success"] == 12 and stats["ESCALATE"] == 6
    print("P07 recovery",dict(stats),dict(actions),flush=True)
    return dict(**base,p07=dict(stats=stats,events=actions))

def ap_send(a, plan):
    """C6 AP item order, inverse, forward rows, measure and transactional emit."""
    opts = get_fields(plan["auxiliary"]["files"][a.source][0])
    sets = [get_fields(t) for t in get_fields(opts["PROFILE"])["SET"]]
    table, = [t for t in sets if t["NAME"] == "ap"]
    rows = [get_fields(row) for row in table["ROW"] if not get_fields(row).get("OTHERWISE")]
    variants = {x["MEMBER"]:name for x,name in zip(rows,("intent","dialog","service","error"),strict=True)}
    assert variants == a.arms
    stats = Counter()

    def linear(objs):
        pos, pieces, trace = 0, [], []
        for j,obj in enumerate(objs):
            path = (j,pos)
            trace.append(event(path,"begin",depth=1,repeats=1))
            trace.append(event(path,"inverse"))
            arm = obj.WhichOneof("body")
            if a.expected(obj.entry_type) != arm:
                return trace,None
            for key,mask,target in a.ap:
                trace.append(event(path,target))
                if obj.entry_type & mask == key:
                    break
            assert target == arm
            trace.append(event(path,"shape"))
            piece = a.measure_entry(obj)
            if piece is None or pos+len(piece) > 65535:
                return trace,None
            trace.append(event(path,"stage",alloc=1,live=1,depth=-1))
            pieces.append((path,piece))
            pos += len(piece)
        for path,piece in pieces:
            trace.append(event(path,"emit",write=len(piece),steps=80+len(piece)-10,
                               alloc=len(piece),live=len(piece)))
        return trace,b"".join(b for _,b in pieces)

    class Denial(Exception):
        pass

    def indexed(objs,cut=None):
        staged, output, trace = [], bytearray(), []
        def charge(*args,**kw):
            if len(trace) == cut:
                raise Denial()
            trace.append(event(*args,**kw))
        try:
            room = 65535
            for j,obj in enumerate(objs):
                site = (j,65535-room)
                charge(site,"begin",repeats=1,depth=1)
                key = obj.entry_type
                arm = obj.WhichOneof("body")
                charge(site,"inverse")
                if arm not in a.arms.values():
                    return trace,None
                depth, row = next((i,r) for i,r in enumerate(rows,1) if variants[r["MEMBER"]] == arm)
                if key & row["MASK"][0] != row["KEY"][0] or key > 65535:
                    return trace,None
                for attempt in rows[:depth]:
                    charge(site,attempt["ID"])
                charge(site,"shape")
                child = getattr(obj,arm)
                if not child.HasField("payload") or child.flags not in (0,2,4):
                    return trace,None
                n = 6+len(child.payload)
                if room < 4+n or child.pti > 255 or max(child.payload_id,child.fragment_offset) > 65535:
                    return trace,None
                charge(site,"stage",depth=-1,alloc=1,live=1)
                staged.append((site,key,n,child))
                room -= 4+n
            for site,key,n,child in staged:
                assert site[1] == len(output)
                charge(site,"emit",write=4+n,steps=80+len(child.payload),alloc=4+n,live=4+n)
                output.extend(key.to_bytes(2,"big")+n.to_bytes(2,"big")+bytes([child.pti]))
                output.extend(child.payload_id.to_bytes(2,"big")+bytes([child.flags]))
                output.extend(child.fragment_offset.to_bytes(2,"big")+child.payload)
                assert len(output) == site[1]+4+n
            return trace,bytes(output)
        except Denial:
            return trace,None

    def check(items):
        ref, expected = linear(items)
        actual, value = indexed(items)
        assert value == expected
        compare(ref,actual,stats,replay=True)
        if value is not None:
            assert a.split_entries(value) == list(items)
        stats["failed" if value is None else "success"] += 1
        for i in range(len(ref)):
            assert indexed(items,i) == (ref[:i],None)
            stats["rollback"] += 1

    def item(key, data):
        x, = a.split_entries(a.entry_bytes(key,data))
        return x
    for first,second in product((0x01ff,0x0200,0x0307,0x1000),repeat=2):
        base = item(first,b"abc")
        for mutation in ("none","missing","flags","other","unknown"):
            other = item(second,b"")
            body = getattr(other,other.WhichOneof("body"))
            if mutation == "missing":
                body.ClearField("payload")
            elif mutation == "flags":
                body.flags = 1
            elif mutation == "other":
                other.entry_type = 0x0200 if second == 0x01ff else 0x01ff
            elif mutation == "unknown":
                other.entry_type = 0x1001
            check([base,other])
    for n in (65515,65516):
        check([item(0x0100,b""),item(0x0200,bytes(n))])
    print("Budget AP",dict(stats),flush=True)
    return stats
