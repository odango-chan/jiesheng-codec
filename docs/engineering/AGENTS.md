# Engineering instructions

Read the root and docs instructions, then the [register](README.md) and the applicable specialist instructions. Follow architecture/AGENTS.md for language and runtime as well as architecture. Use English Markdown for living engineering documents. Keep original evidence in its source language.

1. Select the authority for the question. Check its status, baseline, scope and direct dependencies. Read the relevant historical sections when a decision, counterexample or measurement is at issue.
2. Update the definition once. Keep the applicable invariant, assumptions, failure behavior and boundaries beside the rule. Record why it changed in decisions and link the actual validation and proof records. Keep one claim ledger.
3. When shortening a document, move the full derivation first. Keep all candidate mechanisms, adverse examples, measurements, limits and rejection reasons accessible at stable revisions. Compare older translations for unique data. Record conflicts before removing text.
4. Trace changes through language, compilation, runtime, bindings, profile evidence and assurance where applicable. Identify affected publication chapters. Keep signed-off editions bound to their original evidence.
5. Run `python3 tools/check_docs.py` from the repository root and the applicable fixture checks. Report failures and untested scope.

Do not silently import research from a draft into an accepted contract. Use the snapshot in ../archive/32435381 for migration provenance only. Keep historical tables and excerpts immutable. Add a correction with its own source and rationale.
