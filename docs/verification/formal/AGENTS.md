# Formal Verification Agent Instructions

**Applies to:** `docs/verification/formal/**`  
**Artifact type:** English-only operational guidance.  
**Status:** proof-design guidance; does not claim that any theorem has been proved.

## Mission

Define how properties of the generic Codec design are stated, decomposed, and eventually proved. The engineering design and all normative Codec semantics are owned by `docs/design/generic-codec/`. Protocol-instance validation is owned by `docs/validation/`.

## Required reading

1. Repository root `AGENTS.md`.
2. `docs/AGENTS.md`.
3. `docs/design/generic-codec/README.md`.
4. `docs/design/generic-codec/semantic-contracts.md`.
5. `docs/design/generic-codec/grammar-coverage.md`.
6. This directory's `README.md`.
7. The theorem inventory, assumption matrix, and theorem-family reconciliation under `inventories/`.
8. The canonical traceability ledger under `traceability/`.
9. Dated reviews/audits and superseded proposals under `reviews/` and `history/`.

## Rules

- Do not redefine CoreSyntax Grammar, CoreSyntax IR, ProfilePlan, constructor semantics, or Rust APIs. Link to the normative design owner.
- State proof assumptions, domains, preconditions, postconditions, observables, and exclusions explicitly.
- Keep Encode and Decode specifications independent. Do not use round-trip equality as the sole correctness criterion.
- Separate generic constructor/composition theorems from per-Profile conformance obligations.
- Do not derive protocol truth from Go/Rust implementation behavior or test fixtures.
- Distinguish proposed proof obligations, mechanized proofs, reviewed proofs, and test evidence.
- Lean is optional future assurance and is not an engineering-design acceptance prerequisite under the current project decision.
- Do not begin implementation or claim proof completion without explicit evidence and authorization.
- Human-facing documents require separate English and Chinese files. Agent instructions remain English-only.
