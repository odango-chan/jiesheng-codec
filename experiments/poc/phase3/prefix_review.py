"""Prefix equivalence for projected traces. No production cost calibration."""
from collections import Counter
from itertools import product
import json
import os
from pathlib import Path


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
                compare(contract(table[key],phase), costs+exits, stats)
                if child is not None:
                    walk(child, key, costs, exits)
    for phase in ("receive","measure","emit"):
        seen = set()
        for i in plan["entry"]:
            walk(i,plan["nodes"][i][0],[],[])
        assert seen == table.keys()
    assert len(table) == report["path_count"]
    print("Path costs", dict(stats), flush=True)
    return stats
