"""Fail on changed evidence identity, not merely a matching difference count.
This locks an observed POC result. It does not certify protocol correctness.
"""
import csv
import sys
from collections import Counter
from pathlib import Path

facts, differences, ledger = map(Path, sys.argv[1:])
with (ledger / "m-n-facts-v8.csv").open(newline="") as fp:
    rows = list(csv.DictReader(fp))
assert len(rows) == 228
expected = {" ".join(filter(None, [r["source_path"], r["fact_kind"], r["old_value"]]))
            for r in rows if r["candidate_disposition"] == "EXPLICIT_CANDIDATE"}
assert len(expected) == 24
assert set(facts.read_text().splitlines()) == expected
with (ledger / "m-n-policy-differences.csv").open(newline="") as fp:
    rows = list(csv.DictReader(fp))
assert len(rows) == 416
expected = Counter("N-PROBE " + " ".join([r["probe_id"], r["kind"], r["wire_hex"]])
                   + " old=" + r["old_result"] + " new=" + r["new_result"] for r in rows)
observed = Counter(differences.read_text().splitlines())
assert expected == observed, (list((expected-observed).items())[:3], list((observed-expected).items())[:3])
print("N-LEDGER exact:", len(rows), "observations;",
      dict(Counter(r["observation"] for r in rows)))
