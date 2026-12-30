#!/usr/bin/env python3
"""Build both editions of the Jiesheng Codec formal verification report."""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path


HERE = Path(__file__).resolve().parent
REPO = HERE.parents[3]
TEMPLATE = REPO / "docs" / "templates" / "latex-brand" / "v1.5"
BUILD_ROOT = HERE / "build"

EDITIONS = {
    "zh-CN": "jiesheng-codec-formal-verification.zh-CN.pdf",
    "en": "jiesheng-codec-formal-verification.en.pdf",
}

TEMPLATE_FILES = [
    "jiesheng40.sty",
    "brand-palette.tex",
    "jiesheng-fonts.tex",
    "weave.tex",
    "prepare_fonts.py",
]
TEMPLATE_DIRS = ["fonts", "brand-assets"]
COMMON_FILES = ["shared/styles/sample.tex", "shared/figures/formal-figures.tex"]

DISALLOWED = [
    ("overfull box", re.compile(r"Overfull \\[hv]box")),
    ("missing character", re.compile(r"Missing character:")),
    ("undefined reference", re.compile(r"undefined references|Reference .* undefined")),
    ("multiply defined label", re.compile(r"multiply defined")),
    ("unresolved rerun", re.compile(r"Rerun to get")),
]


def run(command: list[str], cwd: Path) -> None:
    result = subprocess.run(command, cwd=cwd, text=True, encoding="utf-8")
    if result.returncode:
        raise SystemExit(f"Command failed ({result.returncode}): {' '.join(command)}")


def compile_edition(language: str, keep_build: bool) -> int:
    edition = HERE / language
    build = BUILD_ROOT / language
    if build.exists():
        shutil.rmtree(build)
    build.mkdir(parents=True)

    for name in TEMPLATE_FILES:
        source = TEMPLATE / name
        if not source.is_file():
            raise SystemExit(f"Template input missing: {source}")
        shutil.copy2(source, build / name)
    for name in TEMPLATE_DIRS:
        shutil.copytree(TEMPLATE / name, build / name)

    # Shared figure and presentation sources are compiled together with the
    # language directory. Both editions therefore use the same geometry.
    for source_rel in COMMON_FILES:
        source = HERE / source_rel
        target = build / source.relative_to(HERE / "shared")
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)

    shutil.copy2(edition / "main.tex", build / "main.tex")
    shutil.copytree(edition / "sections", build / "sections")

    print(f"[{language}] verifying the 17 template fonts...")
    run([sys.executable, "prepare_fonts.py"], build)

    xelatex = shutil.which("xelatex")
    if xelatex is None:
        raise SystemExit("xelatex was not found on PATH.")

    print(f"[{language}] compiling with XeLaTeX (three passes)...")
    for pass_number in range(1, 4):
        console = build / f"main.pass{pass_number}.log"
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
                cwd=build,
                stdout=stream,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
            )
        if result.returncode:
            tail = console.read_text(encoding="utf-8", errors="replace").splitlines()[-40:]
            raise SystemExit("\n".join(tail) + f"\nXeLaTeX failed on pass {pass_number} ({language}).")

    log = (build / "main.log").read_text(encoding="utf-8", errors="replace")
    failures = [label for label, pattern in DISALLOWED if pattern.search(log)]
    if failures:
        details = []
        mapping = dict(DISALLOWED)
        for label in failures:
            details.extend(line for line in log.splitlines() if mapping[label].search(line))
        raise SystemExit("LaTeX log check failed:\n" + "\n".join(details))

    match = re.search(r"Output written on main\.pdf \((\d+) pages?", log)
    if not match:
        raise SystemExit("Could not read the output page count from main.log.")
    pages = int(match.group(1))

    output = HERE / "out" / EDITIONS[language]
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(build / "main.pdf", output)
    print(f"[{language}] built {output.relative_to(REPO)} ({pages} pages).")
    print(f"[{language}] log check: no overfull boxes, missing glyphs, or unresolved references.")

    if not keep_build:
        shutil.rmtree(build)
    return pages


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--lang",
        choices=["all", "zh-CN", "en"],
        default="all",
        help="edition(s) to build (default: all).",
    )
    parser.add_argument(
        "--keep-build",
        action="store_true",
        help="keep build/<lang>/ with logs and auxiliaries.",
    )
    args = parser.parse_args()

    if not TEMPLATE.is_dir():
        raise SystemExit(f"Template directory not found: {TEMPLATE}")
    languages = list(EDITIONS) if args.lang == "all" else [args.lang]
    for language in languages:
        compile_edition(language, args.keep_build)
    print("All requested editions built.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
