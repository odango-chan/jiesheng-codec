"""Run from repository root with Python 3.10+ in a Git checkout. Read-only."""
import csv
import re
import subprocess
from pathlib import Path
from urllib.parse import unquote

ROOT = Path.cwd()
ARCHIVE = ROOT / "docs/engineering/archive"


def git(*args):
    return subprocess.check_output(["git", *args], text=True).splitlines()


def rows(name):
    with (ARCHIVE / name).open(encoding="utf-8") as stream:
        yield from csv.DictReader(stream, delimiter="\t")


def require(ok, detail):
    if not ok:
        raise SystemExit(f"documentation check failed: {detail}")


def check_links():
    # Repository conventions: inline destinations and reference definitions.
    target = re.compile(r'(?:\]\(|^\[[^\]\n]+\]:\s+)([^\s)]+)', re.M)
    checked = 0
    for name in git("ls-files", "--", "*.md"):
        source = Path(name)
        text = source.read_text(encoding="utf-8")
        for value in target.findall(text):
            if ":" in value or value.startswith("//"):
                continue
            path, _, anchor = unquote(value).partition("#")
            dest = (source.parent / path if path else source).resolve()
            require(dest.is_relative_to(ROOT) and dest.exists(), (name, value))
            if re.fullmatch(r"L\d+(?:-L\d+)?", anchor):
                nums = list(map(int, re.findall(r"\d+", anchor)))
                require(1 <= nums[0] <= nums[-1] <= len(dest.read_bytes().splitlines()),
                        (name, value))
            elif anchor and dest.suffix == ".md":
                body = dest.read_text(encoding="utf-8")
                titles = {re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-")
                          for h in re.findall(r"^#+ (.+)$", body, re.M)}
                require(f'id="{anchor}"' in body or anchor in titles, (name, value))
            checked += 1
    print("Local destinations checked", checked)


def check_evidence():
    entries = git("ls-files", "--stage", "--", "docs")
    blobs = {line.split("\t")[1]: line.split()[1] for line in entries}
    tables = list(rows("tables.tsv"))
    require(len({r["archive"] for r in tables}) == len(tables) == 127, "historical CSV set")
    for row in tables:
        require(blobs.get(row["archive"]) == row["blob"], row["archive"])
    sections = list(rows("sections.tsv"))
    require(len({r["extract"] for r in sections}) == len(sections) == 55, "research sections")
    for row in sections:
        filename = row["extract"]
        require(blobs.get(filename) == row["blob"], filename)
    sheets = ARCHIVE / "nas-workbook"
    for index in range(54):
        require((sheets / f"{index:02}.md").is_file(), f"worksheet {index}")
    print("Preserved 127 table blobs, 55 section blobs and 54 worksheets")


if __name__ == "__main__":
    check_links()
    check_evidence()
