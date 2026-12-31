"""Run from repository root with Python 3.10+ in a Git checkout. Read-only."""
import csv
import json
from collections import Counter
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
    broken = []
    checked = 0
    for name in git("ls-files", "--", "*.md"):
        source = Path(name)
        text = source.read_text(encoding="utf-8")
        for value in target.findall(text):
            if ":" in value or value.startswith("//"):
                continue
            path, _, anchor = unquote(value).partition("#")
            dest = (source.parent / path if path else source).resolve()
            if not dest.is_relative_to(ROOT) or not dest.exists():
                broken.append((name, value))
                continue
            if re.fullmatch(r"L\d+(?:-L\d+)?", anchor):
                nums = list(map(int, re.findall(r"\d+", anchor)))
                if not (1 <= nums[0] <= nums[-1] <= len(dest.read_bytes().splitlines())):
                    broken.append((name, value))
                    continue
            elif anchor and dest.suffix == ".md":
                body = dest.read_text(encoding="utf-8")
                titles = {re.sub(r"[^\w -]", "", h.lower()).replace(" ", "-")
                          for h in re.findall(r"^#+ (.+)$", body, re.M)}
                if f'id="{anchor}"' not in body and anchor not in titles:
                    broken.append((name, value))
                    continue
            checked += 1
    return checked, broken


def inherited_templates():
    # Only the exact historical files and explicitly surveyed occurrences.
    # A changed file, another target or any excess occurrences fail normally.
    tracked = {line.split("\t")[1]: line.split()[1]
               for line in git("ls-files", "--stage", "--", "docs/templates")}
    known = Counter()
    for row in rows("32435381/report-links.tsv"):
        name = row["incoming_source"]
        if tracked.get(name) == row["source_blob"]:
            known[name, row["link"]] += int(row["occurrences"])
    return known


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


def check_consolidation(base):
    """Scope of the #51 edit only. Future work follows its own review decision."""
    derivation = "docs/design/generic-codec/derivation-and-instantiation.md"
    original = git("show", f"{base}:{derivation}")
    retained = (ARCHIVE / "32435381/derivation.md").read_text(encoding="utf-8")
    cuts = re.findall(r"^\[Original lines (\d+)–(\d+)\].*?\n\n(.*?)(?=\n\n---\n\n|\Z)",
                      retained, re.M | re.S)
    require([(int(a), int(b)) for a, b, _ in cuts] ==
            [(183, 197), (230, 249), (338, 385), (466, 494), (520, 524)], "derivation ranges")
    for a, b, body in cuts:
        old = "\n".join(original[int(a) - 1:int(b)])
        require(strip_links(old) == strip_links(body), (derivation, a, b))

    # Check explicit technical surfaces. This cannot prove equivalence of prose.
    owners = (
        "docs/design/schema/language-design.md",
        "docs/design/schema/type-system.md",
        "docs/design/schema/encoding-rules.md",
        "docs/design/schema/compilation-design.md",
        "docs/design/schema/semantic-contracts.md",
        "docs/design/generic-codec/grammar-coverage.md",
        "docs/design/generic-codec/schema-contract.md",
    )
    signals = (r"^(?:\||    ).+$", r"^```(?!mermaid)[^\n]*\n[\s\S]*?^```$",
               r"`[^\n`]+`", r"A\d-(?:COMMON|NAS)-\d{3}")
    for name in owners:
        prior = "\n".join(git("show", f"{base}:{name}"))
        current = Path(name).read_text(encoding="utf-8")
        require("Language V1 · FROZEN" in current[:200] and
                f"/blob/{base}/{name}" in current[:400], ("freeze scope", name))
        for pattern in signals:
            require(re.findall(pattern, prior, re.M) == re.findall(pattern, current, re.M),
                    ("technical change", name, pattern))
        anchors = r'<a id="([^"]+)"'
        require(set(re.findall(anchors, prior)) <= set(re.findall(anchors, current)),
                ("lost anchor", name))
    print("Verified 5 archived derivation ranges and 7 language owners")


def check_migration():
    # Reproduce the split against the reviewed commits, without updating any ref.
    base = "324353811ead75630206fa61f230cd9049f1f6ea"
    reviews = {"38": "7f63ecfad013fb0c762dc9b3e0eb0693a5dc878a",
               "44": "c3403f21e6af73b58e01c4658f28d7b6fda24fda"}
    check_consolidation(base)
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
        original = git("merge-tree", "--write-tree", base, head)[0]
        candidate = git("merge-tree", "--write-tree", "HEAD", head)[0]
        before = project_links(original)
        after = project_links(candidate)
        require(before == after, (number, "added", after - before, "removed", before - after))
        print(f"#{number} at {head}: no overlap, clean tree {candidate}, "
              f"{sum(after.values())} inherited unresolved references, zero delta")
        for (source, value), count in sorted(after.items()):
            print(f"  {count} x {source} -> {value}")


def project_links(tree):
    # Use a temporary Git index. Run only this checkout's checker on the data.
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp) / "projection"
        work.mkdir()
        env = dict(os.environ, GIT_DIR=str(ROOT / ".git"), GIT_WORK_TREE=str(work),
                   GIT_INDEX_FILE=str(Path(tmp) / "index"))
        subprocess.run(["git", "read-tree", tree], env=env, cwd=work, check=True)
        subprocess.run(["git", "checkout-index", "--all"], env=env, cwd=work, check=True)
        data = subprocess.check_output(
            [sys.executable, "-I", str(Path(__file__).resolve()), "--inventory"],
            env=env, cwd=work, text=True)
        # Report the full set to the differential comparison, even for
        # historical template files. Also exercise the normal candidate gate.
        if (work / "docs/engineering/archive/sections.tsv").exists():
            subprocess.run([sys.executable, "-I", str(Path(__file__).resolve())],
                           env=env, cwd=work, check=True)
        return Counter(map(tuple, json.loads(data)))


def strip_links(text):
    return re.sub(r"\]\([^\s)]+\)", "]()", text).rstrip("\n")


if __name__ == "__main__":
    count, broken = check_links()
    if "--inventory" in sys.argv:
        print(json.dumps(broken))
        sys.exit(0)
    extra = Counter(broken) - inherited_templates()
    require(not extra, list(extra.items())[:5])
    if broken:
        print("Historical template references still unresolved:", len(broken))
    print("Local destinations checked", count)
    check_evidence()
    if "--migration" in sys.argv:
        check_migration()
