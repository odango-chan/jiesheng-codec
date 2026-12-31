#!/usr/bin/env python3
"""Verify and extract the publication code snippets from their pinned sources.

The manifest in shared/code/sources.csv is the single link between a displayed
snippet and its full source file. Re-run this script after changing a source
range, then compile both editions.
"""

from __future__ import annotations

import argparse
import csv
from pathlib import Path


GUIDE = Path(__file__).resolve().parents[1]
REPO = GUIDE.parents[2]
MANIFEST = GUIDE / "shared" / "code" / "sources.csv"
OUTPUT = GUIDE / "shared" / "code"
PINS = GUIDE / "PINS.txt"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check",
        action="store_true",
        help="fail if an extracted snippet would change; do not write",
    )
    args = parser.parse_args()

    rows = list(csv.DictReader(MANIFEST.open(encoding="utf-8")))
    changed = 0
    for row in rows:
        source = REPO / row["path"]
        start = int(row["start"])
        end = int(row["end"])
        lines = source.read_text(encoding="utf-8").splitlines()
        if not (1 <= start <= end <= len(lines)):
            raise SystemExit(
                f"{row['id']}: bad range {start}-{end} for {row['path']} ({len(lines)} lines)"
            )
        text = "\n".join(lines[start - 1 : end]) + "\n"
        output = OUTPUT / row["out"]
        old = output.read_text(encoding="utf-8") if output.exists() else None
        if old != text:
            changed += 1
            if args.check:
                print(f"drift: {row['id']} -> {output.relative_to(GUIDE)}")
            else:
                output.write_text(text, encoding="utf-8")
                print(f"wrote: {output.relative_to(GUIDE)}")
    if args.check and changed:
        raise SystemExit(f"{changed} snippet(s) differ from the manifest")
    if args.check:
        print(f"{len(rows)} snippets match their manifest source lines")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
