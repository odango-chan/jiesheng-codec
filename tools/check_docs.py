"""Run from repository root with Python 3.10+ in a Git checkout. Migration mode uses temporary indexes and writes unreferenced objects."""
import csv
import hashlib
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
SNAPSHOT = "9db1eaffd852e8167213223cb20b388e1d3dcca5"
ARCHIVE = ROOT / "docs/archive"


def git(*args):
    return subprocess.check_output(["git", "-c", "core.quotePath=false", *args], text=True).splitlines()


def rows(name):
    with (ARCHIVE / name).open(encoding="utf-8") as stream:
        yield from csv.DictReader(stream, delimiter="\t")


def require(ok, detail):
    if not ok:
        raise SystemExit(f"documentation check failed: {detail}")


def check_layout():
    """Keep the two sets of identically named profiles distinct."""
    tracked = set(git("ls-files"))
    retired = ("docs/design/", "docs/experiments/", "docs/validation/",
               "docs/engineering/archive/", "docs/engineering/validation/")
    for path in tracked:
        if path.startswith("docs/verification/formal/report/"):
            continue  # #38 owns the build root through its bilingual rebuild.
        require(not path.startswith(retired + ("docs/verification/",)), ("retired path", path))
        if path.startswith("docs/engineering/"):
            require(not path.endswith(".zh-CN.md"), ("historical translation", path))
    for profile, entry in [("NAS", "entry/AuthenticationRequest.proto"),
                           ("NEWNAS", "nas_newnas.proto")]:
        require(f"examples/{profile}/{entry}" in tracked, profile)
        require(f"tests/fixtures/upstream/{profile}/README.md" in tracked, profile)
        require(not any(p.startswith(f"examples/{profile}/schema/") for p in tracked), profile)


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
    design = Path("docs/engineering")
    generic = design / "architecture"
    grammar = (generic / "grammar-coverage.md").read_text(encoding="utf-8")
    fixture = Path("tests/fixtures/language/layered/check_rc1.py").read_text(encoding="utf-8")
    types = (design / "language/type-system.md").read_text(encoding="utf-8")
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
        if name in relinked:
            previous = Path(path).read_bytes().replace(
                b"](../../engineering/profiles/nas/inventory/", b"](../../../validation/nas/inventory/")
            require(subprocess.check_output(["git", "hash-object", "--stdin"],
                                            input=previous).decode().strip() == expected, path)
            require(blobs.get(path) == git("hash-object", path)[0], path)
            continue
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
        current = "\n".join(git("show", f"{SNAPSHOT}:{name}"))
        require("Language V1 · FROZEN" in current[:200] and
                f"/blob/{base}/{name}" in current[:400], ("freeze scope", name))
        for pattern in signals:
            require(re.findall(pattern, prior, re.M) == re.findall(pattern, current, re.M),
                    ("technical change", name, pattern))
        anchors = r'<a id="([^"]+)"'
        require(set(re.findall(anchors, prior)) <= set(re.findall(anchors, current)),
                ("lost anchor", name))
    print("Verified 5 archived derivation ranges and 7 language owners")


ROUND4 = "7f63ecfad013fb0c762dc9b3e0eb0693a5dc878a"
REPORT_BASE = "9b60882eb8e0475085da7514f666e724c1bd5b1a"
HISTORY_BASE = "ca37b3e7852258c8ec4e16432fc5b0bbcca28a77"
REPORT = "docs/verification/formal/report/"
HISTORY = "docs/assets/verification/formal/history/2026-12-30/"


def report_revision():
    # In the full Actions checkout resolve the branch again on every rerun.
    # Offline reproduction can specify the recorded full commit explicitly.
    head = os.environ.get("REPORT_HEAD", ROUND4)
    require(re.fullmatch(r"[0-9a-f]{40}", head), "full report commit required")
    git("merge-base", "--is-ancestor", ROUND4, head)
    changes = git("diff", "--name-only", ROUND4, head)
    unexpected = [p for p in changes if not p.startswith(REPORT) and p not in {
        ".github/workflows/formal-report-pdf.yml", "docs/verification/formal/README.md",
        "docs/verification/formal/README.zh-CN.md"}]
    require(not unexpected, ("review #38 scope before replay", unexpected))
    print(f"#38 checked commit {head}, {len(changes)} paths changed since round four")
    if head == ROUND4:
        print("Round four only. No fifth-round changes available in this checkout.")
    return head


def check_report(tree, incoming, result):
    # Validate against the original archive, independently of the draft.
    def blob(spec):
        return subprocess.check_output(["git", "cat-file", "blob", spec])

    manifest = HISTORY + "SHA256SUMS"
    source = blob(f"{HISTORY_BASE}:{manifest}")
    require(blob(f"{tree}:{manifest}") == source, "archive manifest drift")
    seen = set()
    for row in source.decode().splitlines():
        digest, name = row.split("  ", 1)
        path = HISTORY + name
        require(path not in seen, name)
        seen.add(path)
        require(hashlib.sha256(blob(f"{tree}:{path}")).hexdigest() == digest, path)
    require(len(seen) == 24, "expected 24 original items")

    # The report reads Markdown speaker notes as input. Do not silently
    # rewrite the notes, QA, rendered artifacts or either edition's sources.
    indexes = {REPORT + name for name in ("README.md", "README.zh-CN.md")}
    protected = [p for p in incoming if p.startswith(REPORT) and p not in indexes]
    for path in protected:
        require(result.get(path) == incoming[path], ("report input changed", path))
    basis = {
        "docs/design/schema/semantic-contracts.md",
        "docs/design/schema/semantic-contracts.zh-CN.md",
        "docs/verification/formal/formal-verification.md",
        "docs/verification/formal/formal-verification.zh-CN.md",
        "docs/verification/formal/reviews/PROOF-OUTLINE-2026-12-30.md",
        "docs/verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md",
        "docs/verification/formal/traceability/TRACEABILITY.md",
    }
    prefix = f"https://github.com/odango-chan/jiesheng-codec/blob/{REPORT_BASE}/"
    for path in indexes:
        text = blob(f"{tree}:{path}").decode()
        for target in basis:
            require(f"]({prefix}{target})" in text, ("edition source", path, target))
            git("cat-file", "-e", f"{REPORT_BASE}:{target}")
    print(f"#37 checked 24 archive digests, {len(protected)} report files unchanged, "
          "seven pinned sources per edition. Content and rendering remain under #38.")


def check_migration():
    # Reproduce the split against the reviewed commits, without updating any ref.
    base = "324353811ead75630206fa61f230cd9049f1f6ea"
    reviews = {"38": report_revision(),
               "44": "c3403f21e6af73b58e01c4658f28d7b6fda24fda"}
    check_consolidation(base)
    old = {row["path"]: row["blob"] for row in rows("32435381/files.tsv")}
    moved = {row["before"]: row["after"] for row in rows("32435381/moves.tsv")}
    require(len(old) == 292, "survey")
    for path, blob in old.items():
        require(git("rev-parse", f"{base}:{path}") == [blob], path)
        require(git("rev-parse", f"{SNAPSHOT}:{moved.get(path, path)}"), path)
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
                original = original.replace(f"]({target})", f"](../../engineering/profiles/nas/inventory/{target})")
            require(original.rstrip("\n") == Path(after.replace("docs/engineering/archive/", "docs/archive/")).read_text(encoding="utf-8").rstrip("\n"), before)
    print("Verified baseline paths, original tables, study and workbook contents and destinations")
    snapshot = {row["before"]: row for row in rows("9db1eaff/files.tsv")}
    require(len(snapshot) == 498, "incomplete snapshot")
    old_tree = tree_files(SNAPSHOT)
    current = tree_files("HEAD")
    require(set(snapshot) == set(old_tree), "snapshot files")
    transformed = relocate(SNAPSHOT, snapshot)
    owners = owners_for_replay(snapshot)
    for source, row in snapshot.items():
        dest, data = transformed[source]
        require(old_tree[source][1] == row["blob"] and dest == row["after"], source)
        require(dest in current, ("absent", dest))
        if source != dest:
            require(source not in current or source.startswith("examples/"), source)
        if source.endswith(".md"):
            # Check reviewed contracts and translations against a mechanical
            # replay. Navigation and governance have separate editorial edits.
            if (source.endswith(".zh-CN.md") or source in owners
                    or source in {"docs/design/generic-codec/derivation-and-instantiation.md",
                                  "docs/verification/formal/formal-verification.md",
                                  "docs/verification/formal/traceability/TRACEABILITY.md"}):
                require(Path(dest).read_bytes() == data.encode(), ("replay", source))
        elif source.endswith((".proto", ".csv", ".svg", ".json")):
            require(current[dest] == old_tree[source], ("altered input", source))

    for number, head in reviews.items():
        original = git("merge-tree", "--write-tree", SNAPSHOT, head)[0]
        raw = subprocess.run(["git", "merge-tree", "--write-tree", "HEAD", head],
                             capture_output=True, text=True)
        require(raw.returncode in (0, 1), raw.stderr)
        print(f"#{number} raw Git merge clean: {raw.returncode == 0}")
        if raw.returncode == 0:
            print(f"#{number} unresolved links before path corrections: "
                  f"{sum(project_links(raw.stdout.splitlines()[0], validate=False).values())}")
        else:
            unmerged = sorted({line.split("\t")[-1] for line in raw.stdout.splitlines()
                               if re.match(r"^\d+ [0-9a-f]+ [123]\t", line)})
            print(f"#{number} unmerged paths ({len(unmerged)}):", *unmerged, sep="\n")
        candidate = project_review(number, head, original, old_tree, current, transformed)
        before = project_links(original)
        after = project_links(candidate)
        require(before == after, (number, "added", after - before, "removed", before - after))
        print(f"#{number} at {head}, projected tree {candidate}, "
              f"{sum(after.values())} inherited unresolved references, zero delta")


def owners_for_replay(snapshot):
    return {p for p in snapshot if p.startswith("docs/design/schema/")} | {
        "docs/design/generic-codec/grammar-coverage.md",
        "docs/design/generic-codec/schema-contract.md",
    }


def tree_files(tree):
    files = {}
    for line in git("ls-tree", "-r", tree):
        mode, kind, blob, path = line.split(None, 3)
        require(kind == "blob" and mode in ("100644", "100755"), (kind, mode))
        files[path] = (mode, blob)
    return files


def relocate(tree, paths, *edition):
    docs = {p: subprocess.check_output(["git", "show", f"{tree}:{p}"]).decode()
            if p.endswith(".md") else None for p in paths}
    return json.loads(subprocess.check_output(
        ["node", "tools/relocate-docs.mjs", *edition], input=json.dumps(docs).encode()))


def prose(text):
    # Independent of the JS rewrite. Compare additions AND removals after
    # accounting for path names. Keep remote URLs and their fragments.
    text = re.sub(r"(\]\(|^\[[^\]\n]+\]:\s+)(?![a-z]+:|//)[^\s)]+", r"\1PATH", text, flags=re.M)
    text = text.replace("../generic-codec/semantic-contracts.md", "../language/semantic-contracts.md")
    text = re.sub(r"(?<![\w/])(?:docs|tests/fixtures/upstream|examples)/[\w/.-]+", "PATH", text)
    return Counter(text.rstrip("\n").splitlines())


def project_review(number, head, original, old, current, transformed):
    """Replay the delta already merged with the last dev, never a draft script."""
    incoming = tree_files(original)
    require(old.keys() <= incoming.keys(), "unexpected deletion")
    changed = [p for p in incoming if incoming[p] != old.get(p)]
    edition = f"{number}-{head}"
    mapped = relocate(original, changed, edition)
    copies = {}
    prefix = "docs/archive/zh-CN/"
    with tempfile.TemporaryDirectory() as tmp:
        env = dict(os.environ, GIT_INDEX_FILE=str(Path(tmp) / "index"))

        def index(*args, data=None):
            return subprocess.check_output(["git", *args], input=data, env=env).decode().strip()

        index("read-tree", "HEAD")
        touched = set()
        for path, (dest, body) in mapped.items():
            if path in old:
                # Refuse to overwrite even a navigation edit outside the
                # shared migration rules on overlapping review paths.
                prior, base_text = transformed[path]
                require(body is not None and Path(prior).read_bytes() == base_text.encode(),
                        ("manual reconciliation required", path))
                if prior.startswith(prefix) and path.endswith(".zh-CN.md"):
                    require(dest == prefix + "reviews/" + edition + "/" + path[5:]
                            and dest not in current, dest)
                    copies[prior] = dest
                else:
                    require(dest == prior, path)
                before = prose("\n".join(git("show", f"{SNAPSHOT}:{path}")))
                after = prose("\n".join(git("show", f"{original}:{path}")))
                require(after + prose(base_text) == before + prose(body),
                        ("draft Markdown delta", path))
            else:
                require(dest not in current, ("new file collides", dest))
            require(dest not in touched, dest)
            touched.add(dest)
            mode, blob = incoming[path]
            if body is not None:
                blob = index("hash-object", "-w", "--stdin", data=body.encode())
            index("update-index", "--add", "--cacheinfo", f"{mode},{blob},{dest}")
        if copies:
            register = prefix + "README.md"
            links = [f"\n## Draft #{number} at {head}\n"]
            for prior, dest in sorted(copies.items()):
                links.append(f"- [{prior[len(prefix):]}]({dest[len(prefix):]})")
            content = Path(register).read_bytes() + ("\n".join(links) + "\n").encode()
            blob = index("hash-object", "-w", "--stdin", data=content)
            index("update-index", "--cacheinfo", f"100644,{blob},{register}")
            touched.add(register)
        candidate = index("write-tree")
        require(set(git("diff", "--no-renames", "--name-only", "HEAD", candidate)) == touched,
                "projected path delta")
        result = tree_files(candidate)
        for prior in copies:
            require(result[prior] == current[prior], ("archive overwritten", prior))
        print(f"#{number} preserved {len(copies)} earlier translations alongside the draft")
        if number == "38":
            check_report(candidate, incoming, result)
        unchanged = [p for p in changed if not p.endswith(".md") or p.startswith("docs/templates/")]
        for p in unchanged:
            require(result[mapped[p][0]] == incoming[p], ("changed review input", p))
        print(f"#{number} retained {len(unchanged)} source blobs including templates and data")
        print(f"#{number} replayed {len(changed)} paths, {len(touched)} including index updates")
        for start, label in [(head, "from-draft"), ("HEAD", "from-layout")]:
            patch = subprocess.check_output(["git", "diff", "--binary", "--full-index",
                                             "--no-renames", start, candidate])
            index("read-tree", start)
            index("apply", "--cached", "--whitespace=nowarn", "--check", data=patch)
            index("apply", "--cached", "--whitespace=nowarn", data=patch)
            require(index("write-tree") == candidate, ("patch replay", number, label))
            if os.environ.get("RUNNER_TEMP"):
                out = Path(os.environ["RUNNER_TEMP"]) / "review-patches"
                out.mkdir(exist_ok=True)
                (out / f"{number}-{label}.patch").write_bytes(patch)
                (out / f"{number}-{label}.txt").write_text(
                    f"start {git('rev-parse', start)[0]}\ntree {candidate}\n"
                    f"draft {head}\nlayout {git('rev-parse', 'HEAD')[0]}\n", encoding="utf-8")
        return candidate


def project_links(tree, validate=True):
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
        if validate and (work / "docs/archive/sections.tsv").exists():
            subprocess.run([sys.executable, "-I", str(Path(__file__).resolve())],
                           env=env, cwd=work, check=True)
        return Counter(map(tuple, json.loads(data)))


if __name__ == "__main__":
    count, broken = check_links()
    if "--inventory" in sys.argv:
        print(json.dumps(broken))
        sys.exit(0)
    check_layout()
    extra = Counter(broken) - inherited_templates()
    require(not extra, list(extra.items())[:5])
    if broken:
        print("Historical template references still unresolved:", len(broken))
    print("Local destinations checked", count)
    check_examples("--migration" in sys.argv)
    check_evidence()
    if "--migration" in sys.argv:
        check_migration()
