# Documentation Agent Instructions

Applies to every file under `docs/**`. This file supplements the repository root `AGENTS.md`.

## Ownership and location

- Route work through `engineering/README.md` or `publications/README.md`. Engineering rules also govern the registered design, verification, validation, experiment and roadmap files outside `engineering/`. The existing #38 report subtree follows its own build and publication review until integrated.
- The generic Codec engineering design is owned by `docs/design/generic-codec/` and `docs/design/schema/`. The normative semantics live in `docs/design/schema/semantic-contracts.md`. Repository/package/workspace/tooling architecture is owned by `docs/design/repository/`. Formal proof methods are owned by `docs/verification/formal/`. Protocol-instance and runtime validation follow the validation register, including moved studies under `docs/engineering/`.
- Every technical topic has exactly one canonical owner document. The document registers in `docs/design/generic-codec/README.md`, `docs/design/repository/README.md`, `docs/verification/formal/README.md`, and `docs/validation/README.md` are authoritative for their respective scopes.
- `README.md` files are indexes. They summarize navigation and status; they do not duplicate technical contracts.
- `docs/engineering/validation/poc/` owns POC methods and links the original measured report under `docs/experiments/poc/`. POC source code belongs under `experiments/poc/`, never under `docs/` or production source directories.
- Project-authored research, inventories, theorem matrices, Lean inventories, traceability records, audits, reviews, and design-history documents belong under the responsible engineering owner or its indexed archive. Historical status does not make project-authored material an external reference.
- `references/` is reserved for externally authored original files that must be retained in-repository for licensing, audit, or reproducibility reasons. Cite ordinary external standards and web sources by stable identifier/URL instead of copying them without a concrete retention rationale.
- The current top-level `references/` tree is transitional. Do not add new project-authored material there. Existing project-authored records are migrated only through a separately reviewed, history-preserving change after the ownership policy is accepted; do not delete evidence.
- Do not create parallel copies, compatibility stubs, or moved notices unless an external link migration explicitly requires one. Update internal links instead.
- Prefer repository-local copies for project schemas, examples, and historical artifacts. External project repositories may be cited for immutable provenance only; they must not be runtime, build, or reading dependencies when the source can be vendored. Normative standards remain external references.

## Reading status

Check the [engineering register](engineering/README.md) for scope before interpreting older status labels. The #10 A ruling applies to the seven listed language boundaries at its pinned revision. A chapter can also contain proposed engineering decisions and unproved claims. Use the original artifact identifier for fixture checks. Use the ledger for proof status. Read the corresponding archived text only for provenance or decisions affected by the task.

## Integration with existing design drafts

The language policy below supersedes the paired Markdown wording in the retained [architecture checklist](design/generic-codec/architecture.md) and the proposed docs-check job in [repository architecture](design/repository/repository-architecture.md). Engineering review checks a single English contract and its dependents. Bilingual parity belongs to the corresponding LaTeX edition. The independent engineering review and Owner implementation decision still apply. Preserve historic bilingual checks in the ledger as evidence of their original revision.

Once the split is adopted, track older bilingual delivery requirements separately from engineering edits. For #9 and #43 keep one runtime contract and preserve the paired runtime and presentation deliverables for publication. For #31 retain the single refinement ledger. Its checklist names paired formal and runtime Markdown files. Record the replacement edition and chapter references for both pairs at integration, with the same theorem mapping, evidence revisions and proof status in both languages. For #47 and #48 use the [validation register](validation/README.md) for profile work and deliver both language editions when each topic is accepted. Reconcile these outstanding requirements in the corresponding review before closing it. An English edit alone cannot discharge a bilingual deliverable. Leave the active #38 and #44 reviews on their assigned baselines and preserve #10 A's original review evidence.

## Mandatory change protocol

Before editing:
1. Read root `AGENTS.md`, this file, and the specialist `AGENTS.md` when applicable.
2. Find the topic in the document register.
3. Name its canonical owner and list dependent documents that may be affected.
4. If no owner exists or ownership conflicts, stop and resolve the register first. Do not create a new file as a workaround.

After editing:
1. Update every affected dependent document in the same change.
2. Record the engineering impact on decisions, claims, evidence and future editions. Synchronize both languages within a publication revision.
3. Check definitions, symbols, units, constructor names, status labels, source baselines, examples, cross-references, and relative links.
4. Report changed files, owner document, dependents checked, edition impact, unresolved conflicts, and validations actually run.
5. Do not claim consistency merely because the checklist was completed; record any unresolved item.

## Language policy

Use one English Markdown source per living engineering topic. Preserve original-language evidence and earlier `.zh-CN.md` files as historical records. Never infer that they describe the latest English revision. Inspect both versions before retiring, excerpting or resolving conflicting evidence. Record unique facts before removal. Do not translate every engineering change. Author complete bilingual LaTeX editions when the corresponding topic is accepted. Keep published editions on their cited revision.

Do not create Chinese copies of `AGENTS.md` or other operational instruction files.

## Writing rules

- State purpose, scope, assumptions, and definitions before rules and conclusions.
- Use short, direct sentences.
- Define every symbol before use.
- Specify preconditions, postconditions, boundaries, cursor/state effects, failure behavior, and resource behavior.
- Use concrete examples and counterexamples for non-trivial rules.
- Mark decisions as proposed, reviewed, accepted, or unresolved.
- Do not repeat a definition owned by another document. Link to it.
- Preserve detailed derivations and evidence. Simplify duplication, not substance.

## Convergence reporting

- Report Language constructs, Schema authoring declarations, supported protocol semantics, and physical Plan size as separate measures. Do not sum unlike measures or use authoring reduction as an engineering freeze gate.
- Keep A0 source evidence, A1–A8 claims and their scoped composition aligned with the formal plan. Cite A0 on existing mappings without duplicating Schema fields. Classify existing obligations in the canonical traceability ledger rather than creating a parallel series for each authoring experiment.
- Record the exact supported scope, assumptions, changed domains, evidence kind, and unresolved blockers. Preserve prior evidence, including failed tests and superseded candidates. Separate intentional protocol corrections from semantics-preserving normalization.

## Review gate

No design section being locally complete authorizes implementation. Follow the repository-wide phase gate, `docs/design/generic-codec/AGENTS.md`, and `docs/verification/formal/AGENTS.md` as applicable.
