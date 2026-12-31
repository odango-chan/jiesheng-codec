# Review record — Issue #41

**Publication artifact status:** Draft. This is not Owner acceptance and not publication approval. The engineering design decisions it cites are accepted separately by #10 A/B; this edition's own review remains open.

## Review types and limitation

All review records in this directory distinguish the author's mechanical/self check from independent review.

- `self-check.md` — author mechanical, link, PDF and layout checks. Not independent.
- `independent-technical-review.md` — AI-assisted independent technical review. Not a human review, not the Owner.
- `bilingual-layout-review.md` — AI-assisted independent bilingual and layout review. Not human proofreading.

AI-assisted review is genuine independent context separation from the author, but it is not human domain review. The final Draft PR must still be reviewed by the Owner and by human technical and editorial reviewers before release.

## Recorded findings and dispositions

### Independent technical review

- Initial review at dev `7a735ab`: **P0 1, P1 4, P2 7**. The P0 was stale repository status (#10 A/B, #44, #53, #56). The P1s were broken commit-pinned paths, the audit-11 0x7B misidentification, Lean snapshot freshness/labels, and the absent clean-CI record.
- Follow-up at dev `eb844ace`: **P0 0**. All status statements were refreshed; all `ghsrc` path/commit pairs were repaired and checked (84 instances / 25 unique pairs / 0 invalid). The ePCO 0x7B witness, audit 50 details, audit 53 owner count, RAND/TV example and D05 chapter reference were corrected.
- Remaining technical follow-up items at that snapshot: A3 denominator, “current” snapshot wording, Lean reuse split and the not-yet-recorded CI run. The A3 denominator is now 3/18; snapshot references are labelled “last fully audited” and the unsupported reuse split was removed. The GitHub Actions clean PDF build is pending: the prepared workflow is in `ci/language-design-edition.yml`, but the session token lacks `workflow` scope to install it. This is recorded as an unresolved delivery item in `evidence/build-record.md`.
- Clean GitHub Actions **documentation** validation passed for Draft PR #63 at head `12b1a1d` ([run 52992692463](https://github.com/odango-chan/jiesheng-codec/actions/runs/52992692463)). It does not build the LaTeX PDFs; the clean PDF build remains the one unresolved delivery item recorded in `evidence/build-record.md` (prepared workflow cannot be installed with the current token's scopes).
- No unresolved technical P0/P1 is known after these corrections except that explicitly recorded CI-installation limitation. The reviewer's historical text is retained above its addenda; do not read an earlier section as the current status.

### Independent bilingual/layout review

- Initial review: **P0 0, P1 3, P2 5**. P1-1 and P1-2 were mismatched candidate labels in Figure 2 and the overview; P1-3 was two Chinese D06 mistranslations.
- Follow-up: P1-1, P1-2 and P1-3 resolved; the overview/PPTX status labels were re-reviewed; Figure 5's arrow/label overlap, supporting-record baseline and Chinese status labels were recorded as P2 residuals.
- Status-refresh re-review at dev `eb844ace`: **P0 0, P1 0**. The book statuses are aligned in both languages and in the overview/PPTX. Residual P2s were dispositioned: Figure 5's filter-end label was repositioned and both PDFs rebuilt; build record/self-check were refreshed; Chinese “#53 closed” labels were translated as “已关闭”.
- The final independent re-review after those last P2 edits is in the addendum section of the same report where present; any later build is covered by `evidence/build-record.md` and the author's final mechanical validation.

## Verification entry points

- Build and test: `../evidence/build-record.md` and the prepared workflow `../ci/language-design-edition.yml` (not yet installed).
- Chapter evidence: `../SOURCES.md` (readable map) and Appendix B of either PDF (complete table).
- Key decisions: `../DECISIONS.md` and Appendix A of either PDF.
- Artifacts: `../dist/` (review copies) and the clean-CI workflow artifacts.
