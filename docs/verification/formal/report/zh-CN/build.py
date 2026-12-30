#!/usr/bin/env python3
"""Build the Issue #37 phase-1 Chinese sample with the Jiesheng v1.5 template."""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path


HERE = Path(__file__).resolve().parent
REPO = HERE.parents[4]
TEMPLATE = REPO / "docs" / "templates" / "latex-brand" / "v1.5"
BUILD = HERE / "build"
OUTPUT = HERE / "out" / "jiesheng-codec-formal-verification-sample.zh-CN.pdf"

TEMPLATE_FILES = [
    "jiesheng40.sty",
    "brand-palette.tex",
    "jiesheng-fonts.tex",
    "weave.tex",
    "prepare_fonts.py",
]
TEMPLATE_DIRS = ["fonts", "brand-assets"]
REPORT_FILES = ["main.tex"]
REPORT_DIRS = ["sections", "figures", "styles"]

DISALLOWED = [
    ("overfull box", re.compile(r"Overfull \\[hv]box")),
    ("missing character", re.compile(r"Missing character:")),
    ("undefined reference", re.compile(r"undefined references|Reference .* undefined")),
    ("multiply defined label", re.compile(r"multiply defined")),
    ("unresolved rerun", re.compile(r"Rerun to get")),
]


def run(command: list[str], cwd: Path, log: Path | None = None) -> None:
    result = subprocess.run(command, cwd=cwd, text=True, encoding="utf-8")
    if result.returncode:
        raise SystemExit(f"Command failed ({result.returncode}): {' '.join(command)}")


def compile_document() -> tuple[int, str]:
    xelatex = shutil.which("xelatex")
    if xelatex is None:
        raise SystemExit("xelatex was not found on PATH.")

    for pass_number in range(1, 4):
        console = BUILD / f"main.pass{pass_number}.log"
        with console.open("w", encoding="utf-8") as stream:
            result = subprocess.run(
                [
                    xelatex,
                    "-no-shell-escape",
                    "-halt-on-error",
                    "-interaction=nonstopmode",
                    "-file-line-error",
                    "main.tex",
                ],
                cwd=BUILD,
                stdout=stream,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
            )
        if result.returncode:
            tail = console.read_text(encoding="utf-8", errors="replace").splitlines()[-40:]
            raise SystemExit("\n".join(tail) + f"\nXeLaTeX failed on pass {pass_number}.")

    log_path = BUILD / "main.log"
    log = log_path.read_text(encoding="utf-8", errors="replace")
    failures = [label for label, pattern in DISALLOWED if pattern.search(log)]
    if failures:
        details = []
        for label in failures:
            pattern = dict(DISALLOWED)[label]
            details.extend(line for line in log.splitlines() if pattern.search(line))
        raise SystemExit("LaTeX log check failed:\n" + "\n".join(details))

    match = re.search(r"Output written on main\.pdf \((\d+) pages?", log)
    if not match:
        raise SystemExit("Could not read the output page count from main.log.")
    return int(match.group(1)), log


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--keep-build",
        action="store_true",
        help="keep generated auxiliaries in build/ (the directory is recreated from scratch).",
    )
    args = parser.parse_args()

    if not TEMPLATE.is_dir():
        raise SystemExit(f"Template directory not found: {TEMPLATE}")

    if BUILD.exists():
        shutil.rmtree(BUILD)
    BUILD.mkdir(parents=True)

    for name in TEMPLATE_FILES:
        source = TEMPLATE / name
        if not source.is_file():
            raise SystemExit(f"Template input missing: {source}")
        shutil.copy2(source, BUILD / name)
    for name in TEMPLATE_DIRS:
        shutil.copytree(TEMPLATE / name, BUILD / name)
    for name in REPORT_FILES:
        shutil.copy2(HERE / name, BUILD / name)
    for name in REPORT_DIRS:
        shutil.copytree(HERE / name, BUILD / name)

    print("Checking the 17 bundled template fonts...")
    run([sys.executable, "prepare_fonts.py"], BUILD)

    print("Compiling the Chinese sample with XeLaTeX (three passes)...")
    pages, log = compile_document()

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(BUILD / "main.pdf", OUTPUT)

    print(f"Built {OUTPUT.relative_to(REPO)} ({pages} pages).")
    print("Log check: no overfull boxes, missing glyphs, or unresolved references.")
    if not args.keep_build:
        shutil.rmtree(BUILD)
        print("Removed build/; the generated PDF remains under out/.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
