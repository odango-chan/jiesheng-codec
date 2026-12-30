"""Wrap independent LADN oracles in a real Registration Accept.
Observe actual decoder counts and sibling preservation; record failures, not a false pass.
"""
import csv
import sys
from pathlib import Path

out = Path(sys.argv[1])
with Path(__file__).with_name("ladn_n.csv").open(newline="") as fp:
    source = list(csv.DictReader(fp))
assert len(source) == 23
# First seven complete, then a truncated eighth. The following type-6 IE is outside the LADN region.
one = bytes.fromhex(source[1]["hex"])[3:-3]
bad = one * 7 + one[:-1]
raw = b"\x01" + len(bad).to_bytes(2, "big") + bad + b"\x04\x00\x00"
source.append(dict(case="badEighth", hex=raw.hex(), kept="reject"))
with (out / "ladn-runtime.csv").open("w", newline="") as fp:
    w = csv.writer(fp, lineterminator="\n")
    w.writerow(["family", "case", "wire", "expected"])
    for row in source:
        body = bytes.fromhex(row["hex"])
        wire = bytes.fromhex("7e004201017d") + len(body).to_bytes(2, "big") + body
        expected = "reject" if row["kept"] == "reject" else "keep=" + row["kept"] + ";sibling=4"
        w.writerow(["ladncap", row["case"], wire.hex(), expected])
