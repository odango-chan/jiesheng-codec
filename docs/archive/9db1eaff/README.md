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

<a id="paused-reviews"></a>
## Review integration

Each projection uses the review's delta against this snapshot in a separate temporary Git index. #38 is active. The last published round-four baseline is 7f63ecfa. Preserve the report build root and templates. #44 at c3403f21 contributes runtime and cross-cutting design changes and measurements. Store incoming draft translations by PR and revision under the Chinese archive, with separate index entries. Keep the earlier manuscripts intact. Compare the Markdown additions and removals after normalizing paths. Neither projection updates a branch, executes draft code, accepts a design, or tests the two drafts together.

For PR #52, the documentation job reports the plain Git merge result separately. Its artifacts have a start commit and expected result tree per patch. Choose only one direction per review. On an isolated checkout of the exact draft use the from-draft patch to preview this layout. On the tested integration commit use from-layout to preview that review. Check the recorded start, run `git apply --index --check <patch>`, apply with `git apply --index <patch>`, then compare `git write-tree` to the recorded tree. Stop if either identity differs. Recompute after a head change. The patches describe file contents only. They do not record either Git parent. A future merge must preserve the draft history and use the reviewed tree as a comparison before resolving paths. Review before committing. Build both report editions under #38 and rerun runtime witnesses under #44 before accepting either review.

For historical reproduction use a full checkout of the PR validation revision, Git with merge-tree support, Python 3.10+ and Node. Run `python3 tools/check_docs.py --migration` for the original round-four projection. To repeat a successor projection set REPORT_HEAD to the full reviewed #38 commit. Set RUNNER_TEMP to a scratch directory to export both checked patch pairs outside Actions. The ordinary check works with a shallow checkout.

## Issue #37 and the fifth revision

[Assignment](https://github.com/odango-chan/jiesheng-codec/issues/37) · [Fourth revision](https://github.com/odango-chan/jiesheng-codec/tree/7f63ecfad013fb0c762dc9b3e0eb0693a5dc878a/docs/verification/formal/report) · [Archive](https://github.com/odango-chan/jiesheng-codec/tree/ca37b3e7852258c8ec4e16432fc5b0bbcca28a77/docs/assets/verification/formal/history/2026-12-30)

Keep DSH on its existing #38 branch and directory. An uncommitted working tree has no GitHub revision. Never apply these patches to that working tree. When DSH publishes a revision, discard the old patch pair. Rerun the #52 documentation workflow even if it was green. Pushing to #38 does not trigger #52. The full checkout resolves the report branch on each run. Match the draft and layout commits in the new artifact with both heads before use. The layout SHA is the Actions integration commit, not necessarily the PR head. A rewritten history or a change outside the reviewed scope requires manual reconciliation.

| Dependency | What to preserve or recheck |
|---|---|
| Normative sources | Both report indexes cite the same seven [#33 sources at 9b60882e](https://github.com/odango-chan/jiesheng-codec/tree/9b60882eb8e0475085da7514f666e724c1bd5b1a/docs). Keep appendix sources fixed. For current work consult the [English contract](../../engineering/language/semantic-contracts.md) and [ledger](../../engineering/verification/traceability/TRACEABILITY.md). The [Chinese manuscript](../zh-CN/design/schema/semantic-contracts.zh-CN.md) is historical. |
| Status | Date the report's language status to its original baseline. Separately cite [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) and [32435381](https://github.com/odango-chan/jiesheng-codec/commit/324353811ead75630206fa61f230cd9049f1f6ea). Freezing Language V1 does not close B, prove A1–A6 or settle A4-NAS-008 through 010. Cross-check both front matters, chapters 7 and 11, figures, overview, notes and PR description. |
| QC-04 | In both editions inspect lines 48 and 192 of the fourth revision of chapter 7 and the leaf conclusion in §7.5. With one byte per item and one required tail byte, the remaining need is n − i + 1. Capacity gives n ≤ L − 2. Exact consumption in this branch requires L = n + 2. Neither arithmetic fact establishes Allow. Check (3,1), (4,2) and (4,1) separately. The illustration does not certify a real [NAS instance](../../../examples/NAS/README.md). |
| Reproduction | Verify all 24 original file digests against the archive manifest, including Partition. Only navigation in the two history indexes may change. Keep both build scripts, the shared TikZ and all speaker notes unchanged during relocation. The overview generator reads speaker-notes.zh-CN.md for PowerPoint notes. Rebuild and review both reports, the overview PDF, editable PPTX and notes under #38. A file comparison alone cannot verify the fifth revision's mathematics or rendered layout. |
