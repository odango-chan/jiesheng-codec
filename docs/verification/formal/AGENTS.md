# Formal Verification Agent Instructions

**Applies to:** `docs/verification/formal/**`  
**Artifact type:** English-only operational guidance.  
**Status:** proof-design guidance; does not claim that any theorem has been proved.

## Mission

Define how properties of the generic Codec design are stated, decomposed, and eventually proved. The engineering design and all normative Codec semantics follow the `docs/design/generic-codec/` register, including the authoritative contracts in `docs/design/schema/`. Protocol-instance validation is owned by `docs/validation/`.

## Required reading

1. Repository root `AGENTS.md`.
2. `docs/AGENTS.md`.
3. `docs/design/generic-codec/README.md`.
4. `docs/design/schema/semantic-contracts.md`.
5. `docs/design/generic-codec/grammar-coverage.md`.
6. This directory's `README.md`.
7. The theorem inventory, assumption matrix, and theorem-family reconciliation under `inventories/`.
8. The canonical traceability ledger under `traceability/`.
9. Dated reviews/audits and superseded proposals under `reviews/` and `history/`.

## Assurance decomposition

Organize claims by what is being established, not by the NAS authoring experiment that discovered them:

1. Language adequacy: expressibility for a stated independent requirement domain; unambiguous well-formed composition and abstract semantics.
2. Profile conformance: independently grounded protocol model versus a specific Schema/Profile, including direction, supported/excluded domains, reception and delegation.
3. Compilation correctness: preservation under Descriptor ingestion, lowering, instantiation and optimization; rejection, observable errors and logical resource behavior.
4. Implementation refinement: actual Rust symbols/revisions refine the accepted abstract plan and operation contracts, with explicit trust boundaries and Python/FFI correspondence.
5. End-to-end correctness: composition of the four layers under compatible domains, assumptions and evidence; not a separate duplicate theorem family.

Retain T0–T8, F01–F08 and existing feature-level IDs. Classify each obligation by primary layer, dependencies, scope, observables and evidence status in the canonical ledger. Separate authoring-only simplifications from correctness blockers. A shorter Schema is not a theorem goal unless a specific transformation needs preservation evidence. Proof discovery is concurrent; completion and implementation authorization remain gated.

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
