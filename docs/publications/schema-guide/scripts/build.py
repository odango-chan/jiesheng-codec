#!/usr/bin/env python3
"""Build both editions from a clean per-language directory."""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path


GUIDE = Path(__file__).resolve().parents[1]
THEME = GUIDE / "theme" / "v1.5"
BUILD = GUIDE / "build"
OUT = GUIDE / "out"

EDITIONS = {
    "zh-CN": {
        "source": "main.zh-CN.tex",
        "output": "jiesheng-schema-guide.zh-CN.pdf",
    },
    "en": {
        "source": "main.en.tex",
        "output": "jiesheng-schema-guide.en.pdf",
    },
}

THEME_FILES = [
    "jiesheng40.sty",
    "brand-palette.tex",
    "jiesheng-fonts.tex",
    "weave.tex",
    "prepare_fonts.py",
]
THEME_DIRS = ["brand-assets", "fonts"]

DISALLOWED = {
    "missing character": re.compile(r"Missing character:"),
    "undefined reference": re.compile(
        r"undefined references|Reference .* undefined|There were undefined references"
    ),
    "multiply defined label": re.compile(r"multiply defined"),
}


def run(command: list[str], cwd: Path, stdout=None) -> int:
    result = subprocess.run(command, cwd=cwd, stdout=stdout, stderr=subprocess.STDOUT)
    return result.returncode


def prepare_build(language: str, build: Path) -> None:
    if build.exists():
        shutil.rmtree(build)
    build.mkdir(parents=True)
    for name in THEME_FILES:
        shutil.copy2(THEME / name, build / name)
    for name in THEME_DIRS:
        shutil.copytree(THEME / name, build / name)
    shutil.copytree(GUIDE / "shared", build / "shared")
    shutil.copytree(GUIDE / language, build / language)
    shutil.copy2(GUIDE / EDITIONS[language]["source"], build / "main.tex")


def compile_xelatex(build: Path) -> None:
    for pass_number in range(1, 4):
        log = build / f"main.pass{pass_number}.log"
        with log.open("w", encoding="utf-8") as stream:
            code = run(
                [
                    "xelatex",
                    "-no-shell-escape",
                    "-halt-on-error",
                    "-interaction=nonstopmode",
                    "-file-line-error",
                    "main.tex",
                ],
                build,
                stdout=stream,
            )
        if code:
            tail = log.read_text(encoding="utf-8", errors="replace").splitlines()[-40:]
            raise SystemExit("\n".join(tail) + f"\nXeLaTeX failed on pass {pass_number}.")


def compile_tectonic(build: Path) -> None:
    log = build / "tectonic.log"
    with log.open("w", encoding="utf-8") as stream:
        code = run(
            [
                str(Path.home() / ".local" / "bin" / "tectonic"),
                "-X",
                "compile",
                "main.tex",
                "--keep-logs",
                "--keep-intermediates",
            ],
            build,
            stdout=stream,
        )
    if code:
        tail = log.read_text(encoding="utf-8", errors="replace").splitlines()[-40:]
        raise SystemExit("\n".join(tail) + "\nTectonic failed.")


def check_latex_log(build: Path, compiler: str) -> None:
    main_log = build / "main.log"
    if not main_log.exists():
        raise SystemExit(f"Compiler did not write {main_log}")
    text = main_log.read_text(encoding="utf-8", errors="replace")
    failures: list[str] = []
    for label, pattern in DISALLOWED.items():
        if pattern.search(text):
            failures.append(label)
    if failures:
        details = []
        for label in failures:
            pattern = DISALLOWED[label]
            details.extend(line for line in text.splitlines() if pattern.search(line))
        raise SystemExit("LaTeX log check failed:\n" + "\n".join(details))


def build_edition(language: str, keep_build: bool) -> int:
    build = BUILD / language
    prepare_build(language, build)
    print(f"[{language}] verifying fonts in {build}")
    code = run(
        [sys.executable, "prepare_fonts.py"],
        build,
    )
    if code:
        raise SystemExit("Font verification/download failed.")
    xelatex = shutil.which("xelatex")
    if xelatex:
        compiler = "xelatex"
        compile_xelatex(build)
    else:
        compiler = "tectonic"
        compile_tectonic(build)
    check_latex_log(build, compiler)
    pdf = build / "main.pdf"
    if not pdf.is_file() or pdf.stat().st_size == 0:
        raise SystemExit(f"No PDF produced by {compiler}")
    OUT.mkdir(exist_ok=True)
    target = OUT / EDITIONS[language]["output"]
    shutil.copy2(pdf, target)
    print(f"[{language}] built {target.relative_to(GUIDE)} with {compiler}.")
    if not keep_build:
        shutil.rmtree(build)
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lang", choices=["all", "zh-CN", "en"], default="all")
    parser.add_argument("--keep-build", action="store_true")
    args = parser.parse_args()
    if not THEME.is_dir():
        raise SystemExit(f"Theme not found: {THEME}")
    languages = list(EDITIONS) if args.lang == "all" else [args.lang]
    for language in languages:
        build_edition(language, args.keep_build)
    print("Done.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
