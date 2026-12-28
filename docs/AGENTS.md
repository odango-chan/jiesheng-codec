# Documentation Agent Instructions

These rules apply to all content under `docs/**`. They supplement the repository root `AGENTS.md`.

## Documentation ownership

- `docs/design/formal-verification/` is the canonical location for the complete generic Codec engineering design.
- The repository-root `formal-verification/` directory is for proof evidence and working records, including dated audits, theorem inventories, Lean artifacts, and the cross-layer traceability ledger.
- `README.md` is an entry point. It links to canonical documents; it does not duplicate their detailed contracts.
- Do not create parallel copies of a design document in another directory. Historical paths may contain a short compatibility notice pointing to the canonical file.

## Language policy

The language policy depends on the artifact type.

### Agent instruction files

Agent instruction files are operational instructions for agents. They are **English-only**.

- Do not create `.zh-CN.md` translations for `AGENTS.md` files.
- Keep instructions concise, imperative, and directly actionable.
- Put global routing in the root `AGENTS.md`. Put documentation-wide rules here. Put specialist workflow in the specialist directory's `AGENTS.md`.

### Human-facing engineering design documents

Formal design documents are maintained as two separate files:

- English is the canonical default filename, with no `.en` suffix.
- Chinese uses the sibling `.zh-CN.md` suffix.
- Do not mix languages in one file.
- The Chinese version must be a complete technical counterpart, not a summary.
- Keep definitions, equations, assumptions, examples, constraints, and acceptance criteria equivalent.
- Update both language files in the same change set when semantics change. Record the English source commit in the Chinese file.

Do not apply the design-document bilingual rule to Agent instruction files, generated code, schemas, or machine-readable artifacts.

## Writing rules

- Use short, direct sentences. Split compound sentences that express multiple rules.
- Put background, purpose, scope, assumptions, and term definitions before detailed rules.
- Define every symbol before using it in a derivation.
- State preconditions, postconditions, boundaries, failure behavior, and observable effects explicitly.
- Use examples and counterexamples for non-trivial rules.
- Distinguish accepted decisions, proposals, unresolved questions, and historical evidence.
- Avoid generic filler and claims that are not backed by a concrete contract or evidence.

## Change procedure

1. Read the applicable local `AGENTS.md` and the current canonical document.
2. Identify all documents and language counterparts affected by the change.
3. Update the canonical English document and its Chinese counterpart together when the change is semantic.
4. Check links, section references, terminology, equations, and cross-document consistency.
5. Re-read the final files. Do not claim synchronization until both versions have been checked.

Do not start implementation because one document or one section is complete. Follow the project-wide design gate in the root `AGENTS.md`.
