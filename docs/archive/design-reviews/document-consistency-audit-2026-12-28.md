# Documentation Consistency Audit — 2026-12-28

**Scope:** repository documentation, ownership, duplication, local Schema references, and relative links.  
**Audit status:** PARTIAL PASS · design acceptance remains blocked.  
**No implementation or proof work was started.**

## 1. Changes made in this audit

1. Re-established `semantic-contracts.md` as the sole normative owner for typed domains, CoreSyntax, constructor behavior, composition, rejection, resources, and independent Encode/Decode relations.
2. Restricted `formal-verification.md` to proof goals, assumptions, T0–T8 dependencies, evidence requirements, and proof acceptance. Its semantic summaries are not a second definition.
3. Restricted `wire-primitives-design.md` to a worked engineering slice. It is subordinate to the semantic owner.
4. Restricted `schema-contract.md` to source Descriptor/options/provenance and the Load input boundary.
5. Restricted `rust-runtime.md` to Rust API, ownership, error/resource, and refinement mapping.
6. Corrected stale NAS source references in the Chinese architecture, Schema contract, and NAS framing documents to use the vendored local snapshot.
7. Updated the specialist Agent instructions to use local NAS/NEWNAS examples and treat the Go implementation as optional, non-normative evidence.
8. Added an explicit English/Chinese document register and acceptance gate to the design index.
9. Preserved the earlier overlapping Core Model proposal as historical material under `references/formal-verification/design-history/`; it is no longer a normative design document.

## 2. Canonical ownership after cleanup

| Subject | Sole owner | Supporting material |
|---|---|---|
| Architecture/lifecycle/stage gates | `architecture.md` | `architecture.zh-CN.md` |
| Source Descriptor/options/Load input | `schema-contract.md` | local `examples/NAS` and `examples/NEWNAS` |
| CoreSyntax and all generic operational semantics | `semantic-contracts.md` | grammar inventory, worked slice |
| Source inventory and lowering coverage | `grammar-coverage.md` | historical extraction tables |
| NAS instance mapping | `nas-schema-mapping.md` | local NAS snapshot |
| NAS framing examples | `nas-framing.md` | local NAS snapshot and standard references |
| Proof goals and theorem dependency | `formal-verification.md` | Lean/history evidence under references |
| Rust refinement/API mapping | `rust-runtime.md` | no implementation until Owner gate |
| Wire/Primitive/Sequence worked example | `wire-primitives-design.md` | subordinate to semantic contracts |
| Independent review findings | `reviews/generic-design-review-2026-12-28.md` | dispositions link to owner documents |

## 3. Duplicate-content disposition

### Resolved by ownership clarification/archive

- The former `core-model-design.md` repeated typed domains, SourceContract/Load, CoreSyntax, independent operation relations, rejection/resource rules, and T0–T8 contracts already represented in the larger semantic/proof design set. It is retained as historical proposal material, not deleted and not treated as a second authority.
- `formal-verification.md` keeps the T0–T8 proof plan, but points semantic meaning to `semantic-contracts.md`.
- `wire-primitives-design.md` keeps concrete worked traces and test cases, but cannot override the semantic owner.
- `schema-contract.md` no longer claims ownership of constructor runtime semantics.

### Still requires detailed editorial reconciliation

- The review report, grammar coverage, NAS mapping, and framing documents contain some explanatory restatements. These are acceptable only as summaries or instance-specific evidence. Any formula or normative rule that differs from `semantic-contracts.md` must be removed or corrected.
- `formal-verification.md` still contains historical model amendments. They must remain explicitly historical/proof-planning context and must not be cited as a second semantic definition.
- The English and Chinese Schema contract files are not yet fully equivalent. The English file contains a detailed Load/normalization contract section that is not fully mirrored in the Chinese file. This remains open.

## 4. Local Schema and dependency policy

- NAS and NEWNAS source files are pinned copies under `examples/`.
- Their options contracts, common types, and rule registries are isolated.
- Design documents should link to local files for Schema-specific claims.
- External links are retained only for normative standards, source provenance, and repository history.
- Static import closure was checked. The only non-vendored imports are the standard Protobuf descriptor definition (`google/protobuf/descriptor.proto`).
- A complete `protoc` descriptor build has not yet been run in this audit. Static import closure is not a compile-pass claim.
- Vendoring does not resolve the source package's separate rights-review status.

## 5. Open consistency items

1. Add Chinese counterparts for `semantic-contracts.md`, `formal-verification.md`, `rust-runtime.md`, `wire-primitives-design.md`, and the overall review report, or obtain an explicit Owner decision to keep them English-only.
2. Bring `schema-contract.zh-CN.md` into technical parity with the English owner, including the detailed Load/normalization contract and corrected local source metadata.
3. Finish checking every formula and constructor statement in the review report and NAS-specific documents against `semantic-contracts.md`.
4. **DONE for `docs/`:** all relative Markdown file links across the documentation set were checked against the repository tree. One broken review-report link and several stale moved-path links were corrected. The final pass found no missing local file targets. Links inside the full historical `references/` corpus and every embedded heading anchor were not exhaustively checked.
5. Compile NAS and NEWNAS independently with `protoc` when the toolchain is available; never combine their overlapping package/options namespaces in one invocation.
6. Reconcile the exact local Schema file set and provenance against the source snapshots before declaring the examples build-ready.

## 6. Validation boundary

This audit is a document-structure and consistency pass. It is not:
- acceptance or freeze of the generic design;
- proof of C1–C11 sufficiency or composition;
- a Lean proof;
- a successful protoc build;
- authorization to begin Rust implementation.

**Overall result:** ownership and directory duplication have been materially reduced. The remaining open items above prevent declaring the documentation set fully consistent or ready for Owner acceptance.


## 7. Second-pass validation update

- The remaining cross-project Schema links in the NAS mapping, NAS framing, specialist Agent instructions, and Rust worked-design reference were replaced with local snapshot paths or generic historical-reference wording.
- The old Core Model document was moved out of the normative design directory. Current documents now point to the archive only as historical provenance.
- The document register now identifies `semantic-contracts.md` as the sole semantic authority.
- Relative Markdown file links in `docs/` were checked against the exact branch tree. One broken link to the overall review report was corrected. No missing local file targets remain in the final pass.
- Protobuf compilation remains unrun. Import closure was checked statically only.


## 8. Chinese counterpart completion — 2026-12-28

The following complete human-facing Chinese counterparts have now been added:

- `semantic-contracts.zh-CN.md`
- `formal-verification.zh-CN.md`
- `rust-runtime.zh-CN.md`
- `wire-primitives-design.zh-CN.md`
- `reviews/generic-design-review-2026-12-28.zh-CN.md`

The English and Chinese design index registers now link each pair. Agent instruction files remain English-only as required.

The Chinese files preserve the source document's technical sections, formulas, constructor names, acceptance examples, statuses, and open decisions. They are separate sibling files; they do not mix languages in one document.

A focused side-by-side terminology and equation audit remains necessary after the next semantic-design revision. These translations do not change the design status or close any technical review finding.


## 9. Third-pass consistency update — 2026-12-28

- The derivation owner now distinguishes CoreSyntax Grammar, CoreSyntax IR, and ProfilePlan. The semantic owner defines ProfilePlan and per-call CallState; architecture and Schema contract now use the same Load output.
- The Schema Language's own versioned contract boundary is stated in both language files.
- Requirement extraction now has an explicit standards-first procedure and separate sender/receiver interpretations.
- Source correctness and handling disposition are orthogonal; the old mutually exclusive classification is superseded.
- NEWNAS is explicitly a separate Schema-instance/lowering validation target, with the pinned v6 contract kept isolated from NAS v8.
- Bidirectional completeness checks are part of the derivation traceability contract.
- These are document-level reconciliations. Actual NAS/NEWNAS ledgers, descriptor parser fidelity, and PFCP evidence remain outstanding.

Chinese/English parity has been updated for the changed owner documents. A final link/heading/term audit is still required; no CI, protoc build, runtime test, or proof is claimed by this documentation pass.


## 10. Fourth-pass owner reconciliation — 2026-12-28

- README table row boundaries and ownership bullets were repaired after a literal escaped newline was found in the index files.
- Schema Contract English/Chinese section numbering and the Chinese detailed Load/normalization section are now aligned.
- The old single-choice source disposition was removed from the derivation table; source correctness is separate from handling.
- Semantic Contracts no longer authorize a bounded Rust implementation slice. The whole-project gate is explicit and consistent with both Agent instruction levels.
- Architecture now places the Load internal stages under the public lifecycle section. Load returns ProfilePlan; CoreSyntax IR remains an internal intermediate artifact.
- Relative Markdown targets in the 12 changed owner/index/review files resolve against the current branch tree. This check validates file/directory targets, not every heading anchor.

The audit is still partial: full NAS/NEWNAS requirement ledgers, parser unknown-option retention, PFCP reuse/gap analysis, protoc compilation, and independent technical review remain open.


## 11. Phase 1 reconciliation — 2026-12-28

The current Phase 1 pass reconciled the document ownership and terminology issues found after the fourth pass.

### Resolved in this pass

1. Removed the stale `CORE-MODEL-DESIGN.md` dependency from the semantic-contract owner. The archived Core Model proposal is historical evidence only. The semantic owner now links to the current Schema/derivation inputs and the separate formal proof plan.
2. Renamed the Schema Contract to **Schema Language, Descriptor, and Load Input Contract** (Chinese counterpart updated). Its section 2 now describes Schema concepts lowered into CoreSyntax IR and explicitly states that its table is not a competing constructor inventory.
3. Reconciled the object names across Architecture, Derivation, Schema Contract, Semantic Contracts, Rust Runtime, and Formal Plan: **CoreSyntax Grammar → CoreSyntax IR → ProfilePlan**. Public Load returns ProfilePlan; CallState remains per invocation.
4. Removed duplicated ProfilePlan definitions from the derivation workflow. It now summarizes the instantiation bindings and links normative object structure/invariants to `semantic-contracts.md`.
5. Corrected Rust Runtime wording that implied the semantic contract was already accepted. It now treats the semantic definitions as proposed engineering contracts and identifies the correct generic-design and formal-proof Agent instructions.
6. Corrected the formal-plan workspace description. Current proof planning is under `docs/verification/formal/`; historical audits and theorem inventories remain under `references/formal-verification/`. The formal plan no longer repeats the engineering-design task sequence or design acceptance checklist.
7. Reconciled the architecture status in both design indexes: it is a design baseline pending overall review, not an accepted/specification-complete state.
8. Updated the English and Chinese counterparts together for all technical changes.
9. Reconciled the overall review report with the current semantic owner. The report is explicitly a historical review snapshot; its finding descriptions are preserved for traceability, while current semantics and statuses defer to the normative owner. Replaced executable-object uses of generic `Plan` with `ProfilePlan` and clarified that the architecture is retained as a working baseline, not Owner acceptance.
10. Clarified the NAS mapping tables: Length, Count, Condition, and Scope are semantic subfeatures, not extra top-level C1–C11 constructors. Aligned the C10 constructor label to `Delegate` in the Schema and NAS mapping tables.

### Validation performed

- Re-read the root, documentation, generic-design, and formal-proof Agent instructions before editing.
- Checked the English/Chinese heading counts for the affected pairs: design index 6/6; Architecture 19/19; Derivation 40/40; Schema Contract 20/20; Semantic Contracts 87/87; Rust Runtime 20/20; Formal index 4/4; Formal plan 17/17.
- Checked relative Markdown file/directory targets across all 47 Markdown files under `docs/`. No broken local file or directory targets were found.
- Checked all embedded Markdown anchors across the documentation set. The only nonempty local anchors are nine source-line anchors in `nas-framing.md`; each target file and referenced line was fetched successfully. No unresolved heading anchors were found.
- Checked English/Chinese heading counts for the review report (27/27) and NAS mapping (12/12), in addition to the owner-document pairs listed above.
- Reviewed the overall design review and NAS mapping terminology against the semantic owner. Historical findings remain clearly historical; the mapping column distinguishes constructors from semantic subfeatures; no competing normative constructor definition was found.
- Checked the affected documents for the stale `CORE-MODEL-DESIGN.md` dependency, obsolete `docs/design/formal-verification/` path, stale `formal-verification/` workspace wording, and misleading accepted-contract wording. No such stale statements remain in the checked files.
- Exact design-content HEAD reviewed for Phase 1 closure: `2997a576abda2d86ed064e5fe97c87fd90ad2ea2`. This audit update is a subsequent documentation commit.
- No CI, protoc compilation, Rust tests, Lean proofs, or runtime tests were run. These are not claimed.

### Remaining before Phase 1 closure

No outstanding documentation-ownership, terminology, bilingual-parity, local-link, or anchor-check blocker remains within the scope of Issue #5.

Protobuf compilation, Schema provenance revalidation, NAS/NEWNAS requirement remapping, and technical constructor sufficiency are separate work. They are not claimed as completed here and remain governed by their later validation/design phases.

**Phase 1 status: READY FOR OWNER ACCEPTANCE.** Issue #5 can be closed after the exact-head status and PR state are verified. The overall Codec design remains PROPOSED / CHANGES REQUIRED / not frozen; this Phase 1 closure does not authorize Rust implementation or Lean proof work.
