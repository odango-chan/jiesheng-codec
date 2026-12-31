"""Run from repository root with Python 3.10+ in a Git checkout. Read-only."""
import csv
import json
from collections import Counter
import os
import posixpath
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


def check_examples(test_mutations):
    """Cross-check the English examples independently of archived translations."""
    design = Path("docs/design")
    generic = design / "generic-codec"
    grammar = (generic / "grammar-coverage.md").read_text(encoding="utf-8")
    fixture = (generic / "fixtures/layered/check_rc1.py").read_text(encoding="utf-8")
    types = (design / "schema/type-system.md").read_text(encoding="utf-8")
    verify_examples(grammar, fixture, types)
    print("Verified joint receive and send examples and signed field range")
    if test_mutations:
        cases = [
            ("receive", grammar.replace("A3 00 0E |", "A3 00 0D |", 1), types),
            ("send", grammar.replace("A3 00 08 |", "A3 00 09 |", 1), types),
            ("signed", grammar, types.replace("(codec.BITS)=4,", "(codec.BITS)=3,", 1)),
        ]
        for name, sample, fields in cases:
            try:
                verify_examples(sample, fixture, fields)
            except SystemExit as error:
                require(name in str(error), ("unexpected rejection", name, str(error)))
            else:
                require(False, ("undetected example mutation", name))
        print("Rejected receive length, send length and signed width mutations")


def verify_examples(grammar, fixture, types):
    witness = re.search(r"^wire = bytes\.fromhex\(['\"]([0-9A-Fa-f ]+)['\"]\)", fixture, re.M)
    packet = grammar.partition('<a id="packet">')[2].partition("```text\n")[2].partition("```")[0]
    lines = packet.strip().splitlines()
    require(witness and len(lines) == 3, "joint packet example or fixture missing")
    wire = bytes.fromhex(witness[1])
    require(bytes.fromhex(lines[0].replace("|", " ")) == wire, "receive example differs from fixture")
    # Keep the first two three-octet items, the terminator and the echo.
    body = bytes([2]) + wire[4:10] + wire[16:17]
    output = wire[:2] + bytes([len(body)]) + body + wire[17:]
    require(bytes.fromhex(lines[2].replace("|", " ")) == output, "send projection differs from fixture")

    signed = re.search(r"sint32 i = 2 .*?BITS\)\s*=\s*(\d+).*?SIGNED_RANGE\s*=\s*"
                       r"\{\s*MIN:\s*(-?\d+)\s+MAX:\s*(-?\d+)\s*\}", types)
    require(signed, "signed integer example missing")
    width, low, high = map(int, signed.groups())
    require(1 <= width <= 32 and -2**(width-1) <= low <= high < 2**(width-1),
            ("signed range outside field width", width, low, high))


def check_routes(tables, sections):
    """Require direct reading routes even when every remaining link resolves."""
    def links(name):
        source = Path(name)
        text = source.read_text(encoding="utf-8")
        return {os.path.normpath(source.parent / unquote(t.split("#")[0])).replace(os.sep, "/")
                for t in re.findall(r"\]\(([^\s)]+)\)", text) if ":" not in t}

    decisions = "docs/engineering/decisions/README.md"
    index = "docs/engineering/decisions/edition-sources.md"
    require(decisions in links("docs/publications/README.md"), decisions)
    require(index in links(decisions), index)
    studies = {row["extract"] for row in sections}
    missing = studies - links(index)
    require(not missing, ("unindexed studies", sorted(missing)))
    missing = {row["archive"] for row in tables} - set().union(*map(links, studies))
    require(not missing, ("uncited tables", sorted(missing)))


def check_workbook(blobs):
    original = {row["path"]: row["blob"] for row in rows("32435381/files.tsv")}
    # These two sheets alone changed relative links. The full migration test
    # independently reproduces both changes from the original contents.
    relinked = {"08.md": "4ba24966462b3df3642458775eb87250aa3c579e",
                "10.md": "6bfebe6ad73cd69da8eb45b6d8fa15d13c3a0eff"}
    for index in range(54):
        name = f"{index:02}.md"
        path = (ARCHIVE / "nas-workbook" / name).relative_to(ROOT).as_posix()
        expected = relinked.get(name, original["docs/validation/nas/inventory/" + name])
        require(blobs.get(path) == expected, ("changed worksheet", path))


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
    check_workbook(blobs)
    check_routes(tables, sections)
    print("Verified edition routes, 127 table blobs, 55 section blobs and 54 worksheet blobs")


def excerpt(text, revision, source, destination, local):
    """Replay the historical export. Preserve link identity as well as prose."""
    def rewrite(match):
        target = match[1]
        if ":" in target or target.startswith("//"):
            return match[0]
        path, sep, anchor = target.partition("#")
        absolute = posixpath.normpath(posixpath.join(posixpath.dirname(source), path)) if path else source
        key = (revision, absolute, anchor)
        if key in local:
            url = posixpath.relpath(local[key], posixpath.dirname(destination))
        else:
            url = f"https://github.com/odango-chan/jiesheng-codec/blob/{revision}/{absolute}"
        return f"]({url}{sep}{anchor})"

    return re.sub(r"\]\(([^\s)]+)\)", rewrite, text).rstrip("\n")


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
        require(excerpt(old, base, derivation, "", {}) == body.rstrip("\n"), (derivation, a, b))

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
    local = {}
    for row in rows("tables.tsv"):
        require(git("rev-parse", row["revision"] + ":" + row["source"]) == [row["blob"]],
                row["archive"])
        local[row["revision"], row["source"], ""] = row["archive"]

    # Build the cross-reference map from the originals before following forward links.
    sources = {}
    studies = list(rows("sections.tsv"))
    for row in studies:
        rev, path = row["revision"], row["source"]
        key = rev + ":" + path
        if key not in sources:
            sources[key] = git("show", key)
        start, end = int(row["first_line"]) - 1, int(row["last_line"])
        row["body"] = "\n".join(sources[key][start:end])
        for anchor in re.findall(r'<a id="([^"]+)"', row["body"]):
            require((rev, path, anchor) not in local, ("ambiguous source", key, anchor))
            local[rev, path, anchor] = row["extract"]
    for row in studies:
        rev, path, name = row["revision"], row["source"], row["extract"]
        saved = Path(name).read_text(encoding="utf-8")
        header, _, body = saved.partition("\n\n")
        url = f"/blob/{rev}/{path}#L{row['first_line']}-L{row['last_line']})"
        require(url in header and excerpt(row["body"], rev, path, name, local) == body.rstrip("\n"),
                ("study text or destination", name))
    for before, after in moved.items():
        if re.search(r"/inventory/\d\d\.md$", before):
            original = "\n".join(git("show", f"{base}:{before}"))
            for target in ("framing.md", "docs.md#registration"):
                original = original.replace(f"]({target})", f"](../../../validation/nas/inventory/{target})")
            require(original.rstrip("\n") == Path(after).read_text(encoding="utf-8").rstrip("\n"), before)
    print("Verified baseline paths, original tables, study and workbook contents and destinations")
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
    check_examples("--migration" in sys.argv)
    check_evidence()
    if "--migration" in sys.argv:
        check_migration()
