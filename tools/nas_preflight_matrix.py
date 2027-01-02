"""Join real NAS Load outcomes with static structural dependency evidence.

Inputs are the pinned generated NAS sources, the existing field audit and the
TSV emitted by the Rust `nas_preflight` diagnostic example. This is diagnostic
admission evidence, not an execution or acceptance result.
"""
import argparse
import collections
import csv
import glob
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def messages():
    result = {}
    for path in sorted(glob.glob(str(ROOT / "examples/NAS/*.proto"))):
        text = Path(path).read_text(encoding="utf-8")
        for match in re.finditer(r"(?m)^message ([A-Za-z_]\w*) \{", text):
            name = match.group(1)
            cursor = match.end()
            depth = 1
            while depth and cursor < len(text):
                if text[cursor] == "{":
                    depth += 1
                elif text[cursor] == "}":
                    depth -= 1
                cursor += 1
            result[name] = text[match.end():cursor - 1]
    return result


def roots():
    return sorted(Path(p).stem for p in glob.glob(str(ROOT / "examples/NAS/entry/*.proto")))


def parse_messages(msgs):
    refs = {}
    for name, body in msgs.items():
        linked = set()
        for line in body.splitlines():
            match = re.match(
                r"\s*(?:repeated\s+)?([A-Za-z_]\w*)\s+([A-Za-z_]\w*)\s*=\s*\d+", line
            )
            if match and match.group(1) in msgs:
                linked.add(match.group(1))
        refs[name] = linked
    return refs


def closure(root, refs):
    seen = set()
    todo = [root]
    while todo:
        name = todo.pop()
        if name in seen:
            continue
        seen.add(name)
        todo.extend(refs.get(name, ()))
    return seen


def first(seq):
    return next(iter(seq), "")


def source_evidence(name, body):
    fields = []
    for line in body.splitlines():
        match = re.match(
            r"\s*(repeated\s+)?([A-Za-z_]\w*)\s+([A-Za-z_]\w*)\s*=\s*\d+", line
        )
        if match:
            fields.append((match.group(1) is not None, match.group(2), match.group(3), line))
    return {
        "oneof": first(re.findall(r"(?m)^\s*oneof\s+(\w+)", body)),
        "repeated": first(f"{name}.{field}" for repeated, _, field, _ in fields if repeated),
        "bit": first(
            f"{name}.{field}"
            for _, _, field, line in fields
            if "bit_octet" in line or "bit_msb" in line
        ),
        "message": first(
            f"{name}.{field}->{kind}"
            for _, kind, field, _ in fields
            if kind in MESSAGES
        ),
        "bytes": first(
            f"{name}.{field}"
            for _, kind, field, _ in fields
            if kind == "bytes"
        ),
        "condition": first(
            f"{name}.{field}"
            for _, _, field, line in fields
            if "condition_rule_id" in line
        ),
        "optional": first(
            f"{name}.{field}"
            for _, _, field, line in fields
            if "(O) = " in line or "(C) = " in line
        ),
        "delegation": first(
            f"{name}.{field}"
            for _, _, field, line in fields
            if "delegation_rule_id" in line
        ),
    }


def static_features(root, refs, msgs, direct):
    reachable = closure(root, refs)
    evidence = {}
    for name in sorted(reachable):
        for key, value in source_evidence(name, msgs[name]).items():
            if value:
                evidence.setdefault(key, value)
    names = set()
    for row in direct:
        if row["direction"] == "both":
            names.update(("UE to network", "network to UE"))
        else:
            names.add(row["direction"])
    result = {}
    for name in sorted(names):
        rows = [row for row in direct if row["direction"] in (name, "both")]
        flags = {f"C{index}": False for index in range(1, 12)}
        flags["C1"] = True
        flags["C2"] = True
        flags["C3"] = any(row["frame"] for row in rows)
        flags["C4"] = bool(evidence.get("oneof"))
        flags["C5"] = bool(evidence.get("condition") or evidence.get("optional"))
        flags["C6"] = bool(evidence.get("repeated"))
        flags["C7"] = bool(evidence.get("bit"))
        flags["C8"] = bool(evidence.get("message"))
        flags["C9"] = bool(evidence.get("bytes"))
        flags["C10"] = bool(evidence.get("delegation"))
        flags["C11"] = True
        result[name] = (flags, evidence, rows)
    return result


def load_results(path):
    result = {}
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        if line.startswith("TOTAL"):
            continue
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        item = {"status": parts[1]}
        for part in parts[2:]:
            if "=" in part:
                key, value = part.split("=", 1)
                item[key] = value
        result[parts[0]] = item
    return result


MESSAGES = messages()
REFS = parse_messages(MESSAGES)
ROOTS = roots()
CSV_FIELDS = list(
    csv.DictReader((ROOT / "docs/engineering/profiles/nas/schema-fields-v8.csv").open())
)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("load_tsv", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    if len(ROOTS) != 58 or len(MESSAGES) == 0:
        raise SystemExit("unexpected generated NAS root/message count")
    loaded = load_results(args.load_tsv)
    by_root = collections.defaultdict(list)
    for row in CSV_FIELDS:
        by_root[row["field_path"].split(".", 1)[0]].append(row)
    out = args.out
    out.mkdir(parents=True, exist_ok=True)
    wide = out / "nas-admission-preflight-58x11.csv"
    long = out / "nas-admission-preflight-evidence.csv"
    wide_rows = []
    long_rows = []
    totals = collections.Counter()
    directions = collections.Counter()
    for root in ROOTS:
        features = static_features(root, REFS, MESSAGES, by_root[root])
        actual = loaded.get(root, {"status": "NOT_ATTEMPTED", "code": "UNEXECUTED"})
        for direction, (flags, evidence, rows) in sorted(features.items()):
            directions[direction] += 1
            row = {
                "entry": root,
                "direction": direction,
                "direct_fields": len(rows),
                "direct_paths": len({entry["field_path"] for entry in rows}),
                "constructor_candidates": "|".join(
                    sorted({entry["constructor_candidate"] for entry in rows if entry["constructor_candidate"]})
                ),
            }
            for index in range(1, 12):
                key = f"C{index}"
                row[key] = int(flags[key])
                totals[key] += int(flags[key])
            row.update(
                {
                    "actual_load": actual["status"],
                    "first_phase": actual.get("phase", ""),
                    "first_code": actual.get("code", ""),
                    "first_origin": actual.get("origin", ""),
                    "first_path": actual.get("path", ""),
                    "decode": "UNEXECUTED_LOAD_FAILED" if actual["status"] == "LOAD_FAIL" else "UNMEASURED",
                    "encode": "UNEXECUTED_LOAD_FAILED" if actual["status"] == "LOAD_FAIL" else "UNMEASURED",
                }
            )
            wide_rows.append(row)
            for index in range(1, 12):
                key = f"C{index}"
                if not flags[key]:
                    continue
                if key == "C1":
                    kind, example = "audit_field", first(entry["field_path"] for entry in rows)
                elif key == "C2":
                    kind, example = "audit_field", first(entry["field_path"] for entry in rows)
                elif key == "C3":
                    kind, example = "audit_field", first(
                        entry["field_path"] for entry in rows if entry["frame"]
                    )
                elif key == "C4":
                    kind, example = "source_oneof", evidence.get("oneof", "")
                elif key == "C5":
                    kind, example = "source_condition_or_optional", evidence.get("condition") or evidence.get("optional", "")
                elif key == "C6":
                    kind, example = "source_repeated", evidence.get("repeated", "")
                elif key == "C7":
                    kind, example = "source_bit_region", evidence.get("bit", "")
                elif key == "C8":
                    kind, example = "source_message_field", evidence.get("message", "")
                elif key == "C9":
                    kind, example = "source_bytes_field", evidence.get("bytes", "")
                elif key == "C10":
                    kind, example = "source_delegation", evidence.get("delegation", "")
                else:
                    kind, example = "entry_profile", f"examples/NAS/entry/{root}.proto"
                long_rows.append(
                    {
                        "entry": root,
                        "direction": direction,
                        "feature": key,
                        "static_required": 1,
                        "evidence_kind": kind,
                        "evidence": example,
                        "actual_load": actual["status"],
                        "first_blocker": actual.get("path", ""),
                    }
                )
    with wide.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(wide_rows[0]))
        writer.writeheader()
        writer.writerows(wide_rows)
    with long.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(long_rows[0]))
        writer.writeheader()
        writer.writerows(long_rows)
    print("entries", len(ROOTS), "entry-directions", len(wide_rows))
    print("load", collections.Counter(v["status"] for v in loaded.values()))
    print("directions", dict(directions))
    print("static flags", dict(totals))


if __name__ == "__main__":
    main()
