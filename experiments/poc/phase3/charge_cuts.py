"""Differential first-denial witnesses for selected RC1 operations.

Compare only the named logical events, with unrelated budgets sufficient.
No claim about all runtime debits or a production implementation.
"""
from collections import Counter
import json
import os
from pathlib import Path


def publish(kind, stats):
    print("Cuts", kind, dict(stats))
    if "PLAN_EVIDENCE" in os.environ:
        dest = Path(os.environ["PLAN_EVIDENCE"])
        dest.mkdir(parents=True, exist_ok=True)
        (dest/"charge-cuts.json").write_text(json.dumps(dict(
            operation=kind, statistics=stats, scope="projected events only",
            runtime=False), indent=2)+"\n", encoding="utf-8")


def qos_cuts(project):
    # A4's existing structural probe charges at a filter visit and before
    # staging a rule. These offsets are relative to the list start, in bytes.
    # The preceding valid rule must never escape a fault in the next one.
    head = "01000140"
    rows = [
        ("02000461200101", (4, 7), "OK", None),
        ("020003a20304", (4, 5, 6), "OK", None),
        ("020002a203", (4, 5), "ID", 40),
        ("02000161", (4,), "FILTER", 32),
        ("02000461200201", (4,), "CONTENTS", 40),
        ("0200024001", (), "TAIL", 32),
        ("02000160", (), "COUNT_CONTRADICTION", 28),
        ("02000340", (), "REGION", 8),
        ("0200", (), "HEADER", 0),
    ]
    stats = Counter()
    for start in (0, 3):
        for tail, events, terminal, at in rows:
            payload = bytes.fromhex(head+tail)
            # Bytes beyond the declared parent cannot repair a cut.
            raw = bytes(start)+payload+bytes.fromhex("02000140")
            stop = start+len(payload)
            trace = [start+4]+[start+4+i for i in events]
            for limit in range(len(trace)+2):
                code, bit, seen, value = project(raw, start, stop, limit)
                assert seen <= stop
                if limit < len(trace):
                    assert (code, bit, seen, value) == ("BUDGET", trace[limit]*8, trace[limit], ())
                    stats["denials"] += 1
                elif terminal == "OK":
                    assert (code, bit, seen) == ("OK", None, stop) and len(value) == 2
                    assert value[0] == (1, 2, start+4, start+4)
                    assert value[1] == (2, 3 if tail.startswith("020004") else 5, stop, stop)
                    stats["commits"] += 1
                else:
                    assert (code, bit, value) == (terminal, 8*(start+4)+at, ())
                    stats["faults_after_staging"] += 1
    publish("NAS QoS receive", stats)


def newnas_cuts(a):
    # Project only the C4 steps at one fixed site. Evidence and all unrelated
    # resources are sufficient except for explicit shape errors.
    stats = Counter()
    for table, rows in [("plain", a.plain), ("ap", a.ap)]:
        t = a.tables[table]
        width, = t.WIDTH
        ids = tuple(row.ID for row in t.ROW if not row.OTHERWISE)
        inverse = table+"/inverse"
        index = {}
        for depth, row in enumerate((r for r in t.ROW if not r.OTHERWISE), 1):
            mask = row.MASK[0] if row.MASK else (1 << width)-1
            result = a.arms[row.MEMBER] if table == "ap" else row.ENTRY
            index.setdefault(mask, {})[row.KEY[0]] = (depth, result)

        def indexed(key, arm, budget):
            if key is None or not 0 <= key < 1 << width:
                return "EVIDENCE", (), None, None
            paid = []
            if arm is not None:
                if budget == 0:
                    return "BUDGET", (), inverse, None
                paid.append(inverse)
            depth, choice = len(ids), None
            for mask, bucket in index.items():
                if key & mask in bucket:
                    depth, choice = bucket[key & mask]
                    break
            if arm is not None and arm != choice:
                return "INVERSE", tuple(paid), None, None
            for i in range(depth):
                if len(paid) == budget:
                    return "BUDGET", tuple(paid), ids[i], None
                paid.append(ids[i])
            return ("OK" if choice else "UNSUPPORTED"), tuple(paid), None, choice

        def check(key, arm=None):
            trace, choice = [], None
            if key is None or key < 0 or key >= 2**width:
                code = "EVIDENCE"
            else:
                if arm is not None:
                    trace.append(inverse)
                if arm is not None and not any(v == key & m and x == arm for v, m, x in rows):
                    code = "INVERSE"
                else:
                    code = "UNSUPPORTED"
                    for rid, (v, m, x) in zip(ids, rows, strict=True):
                        trace.append(rid)
                        if (key ^ v) & m == 0:
                            code, choice = "OK", x
                            break
            stats[table+("/rx" if arm is None else "/tx")] += 1
            for limit in range(len(trace)+2):
                if limit < len(trace):
                    expected = "BUDGET", tuple(trace[:limit]), trace[limit], None
                else:
                    expected = code, tuple(trace), None, choice
                assert indexed(key, arm, limit) == expected, (key, arm, limit, expected)
                stats[expected[0]] += 1
            return choice

        if table == "plain":
            for base in (0x7e00e100, 0x7e00e200):
                for mid in range(256):
                    check(base+mid)
        else:
            for key in range(65536):
                chosen = check(key)
                check(key, chosen or "intent")
                if chosen:
                    check(key, "dialog" if chosen == "intent" else "intent")
            for key in (None, -1, 65536):
                check(key)
                check(key, "intent")
    assert stats["ap/tx"] == 65536+769+3
    publish("NEWNAS C4 rows and supplied-key inverse", stats)
