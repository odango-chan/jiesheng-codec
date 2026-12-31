# Relocation after the documentation split

[Source at 9db1eaff](https://github.com/odango-chan/jiesheng-codec/tree/9db1eaffd852e8167213223cb20b388e1d3dcca5) · [All 498 source blobs and destinations](files.tsv) · [2,277 original local link occurrences](links.tsv) · [Earlier baseline](../32435381/README.md)

The path table records identity before the move. The link table includes fragment and image references. Read old paths, table keys and pinned URLs in their original revision. In particular, examples/NAS/schema in the original framing rows identifies the upstream input. Those rows are evidence and must keep their original identifiers.

| Input | Consumer | Check |
|---|---|---|
| [Upstream snapshots](../../../tests/fixtures/upstream/README.md) and [core options](../../../tests/fixtures/language/layered/core/options.proto) | [NAS preparation](../../../experiments/poc/nas-rc1/build.py) and [NEWNAS preparation](../../../experiments/poc/phase3/newnas_profile.py) | Original blob IDs, pins, generation and profile checks |
| [Jiesheng examples](../../../examples/README.md) | [Independent compilation](../../../tools/check_examples.py) | Source set and bytes, descriptors and Python outputs in isolated roots |
| [Profiles](../../engineering/profiles/README.md) | Phase 3 joins, placement vectors, proof ledger, PFCP witness | Preserve CSV identifiers, counterexamples and scope restrictions |
| [Decisions](../../engineering/decisions/README.md) | [Edition source map](../../engineering/decisions/edition-sources.md) and [publications](../../publications/README.md) | Keep alternatives, assumptions, mechanisms, costs, rejected cases and later corrections together |
| [Historic evidence](../README.md) | [Checker](../../../tools/check_docs.py) and [migration rules](../../../tools/relocate-docs.mjs) | Reconstruct excerpts from source revisions. Check the frozen owners, translations and data after rebasing local destinations. |

## Paused reviews

Each projection uses the review's delta against this snapshot in a separate temporary Git index. #38 at 7f63ecfa retains the report build root and template originals. #44 at c3403f21 contributes runtime and cross-cutting design changes and measurements. Neither projection updates a branch, executes draft code, accepts a design, or tests the two drafts together.

For PR #52, the documentation job reports the plain Git merge result separately. Its artifacts have a start commit and expected result tree per patch. Choose only one direction per review. On an isolated checkout of the exact draft use the from-draft patch to preview this layout. On the tested integration commit use from-layout to preview that review. Check the recorded start, run `git apply --index --check <patch>`, apply with `git apply --index <patch>`, then compare `git write-tree` to the recorded tree. Stop if either identity differs. Recompute after a head change. The patches describe file contents only. They do not record either Git parent. A future merge must preserve the draft history and use the reviewed tree as a comparison before resolving paths. Review before committing. Build both report editions under #38 and rerun runtime witnesses under #44 before accepting either review.

For historical reproduction use a full checkout of the PR validation revision, Git with merge-tree support, Python 3.10+ and Node. Run `python3 tools/check_docs.py --migration`. Set RUNNER_TEMP to a scratch directory to export both checked patch pairs outside Actions. The ordinary check works with a shallow checkout.
