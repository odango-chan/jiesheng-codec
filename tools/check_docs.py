"""Run from repository root with Python 3.10+ in a Git checkout. Read-only."""
import csv
import os
import sys
import tempfile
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


def check_migration():
    # Reproduce the split against the reviewed commits, without updating any ref.
    base = "324353811ead75630206fa61f230cd9049f1f6ea"
    reviews = {"38": "7f63ecfad013fb0c762dc9b3e0eb0693a5dc878a",
               "44": "c3403f21e6af73b58e01c4658f28d7b6fda24fda"}
    old = {row["path"]: row["blob"] for row in rows("32435381/files.tsv")}
    moved = {row["before"]: row["after"] for row in rows("32435381/moves.tsv")}
    require(len(old) == 292, "survey")
    for path, blob in old.items():
        require(git("rev-parse", f"{base}:{path}") == [blob], path)
        require(Path(moved.get(path, path)).is_file(), path)
    for row in rows("tables.tsv"):
        require(git("rev-parse", row["revision"] + ":" + row["source"]) == [row["blob"]],
                row["archive"])

    sources = {}
    for row in rows("sections.tsv"):
        key = row["revision"] + ":" + row["source"]
        if key not in sources:
            sources[key] = git("show", key)
        start, end = int(row["first_line"]) - 1, int(row["last_line"])
        original = "\n".join(sources[key][start:end])
        saved = Path(row["extract"]).read_text(encoding="utf-8").split("\n", 2)[2]
        require(strip_links(saved) == strip_links(original), row["extract"])
    for before, after in moved.items():
        original = "\n".join(git("show", f"{base}:{before}"))
        if re.search(r"/inventory/\d\d\.md$", before):
            require(strip_links(original) == strip_links(Path(after).read_text(encoding="utf-8")),
                    before)
    print("Verified baseline paths, original tables, study text and workbook contents")
    changed = set(git("diff", "--name-only", base, "HEAD"))
    for number, head in reviews.items():
        incoming = set(git("diff", "--name-only", f"{base}...{head}"))
        require(not changed.intersection(incoming), (number, changed.intersection(incoming)))
        tree = git("merge-tree", "--write-tree", "HEAD", head)[0]
        # Only read the other branch's documents. Execute this checkout's checker.
        with tempfile.TemporaryDirectory() as tmp:
            work = Path(tmp) / "projection"
            work.mkdir()
            env = dict(os.environ, GIT_DIR=str(ROOT / ".git"), GIT_WORK_TREE=str(work),
                       GIT_INDEX_FILE=str(Path(tmp) / "index"))
            subprocess.run(["git", "read-tree", tree], env=env, cwd=work, check=True)
            subprocess.run(["git", "checkout-index", "--all"], env=env, cwd=work, check=True)
            subprocess.run([sys.executable, str(Path(__file__).resolve())], env=env,
                           cwd=work, check=True)
        print(f"#{number} independent projection at {head}: no overlap, clean tree {tree}")


def strip_links(text):
    return re.sub(r"\]\([^\s)]+\)", "]()", text).rstrip("\n")


if __name__ == "__main__":
    check_links()
    check_evidence()
    if "--migration" in sys.argv:
        check_migration()
