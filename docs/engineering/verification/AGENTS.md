# Formal Verification Agent Instructions

**Applies to:** `docs/engineering/verification/**`  
**Artifact type:** English-only operational guidance.  
**Status:** proof-design guidance; does not claim that any theorem has been proved.

## Mission

Define how properties of the generic Codec design are stated, decomposed, and eventually proved. The engineering design is under `docs/engineering/architecture/` and `docs/engineering/language/`. The latter owns the normative semantic contracts. Follow the [validation register](../profiles/README.md) to locate each protocol or runtime evidence owner.

## Reading scope

Read the root, docs and engineering instructions and consult the [engineering register](../README.md) and [formal register](README.md). For a claim, start with its [ledger entry](traceability/TRACEABILITY.md#assurance-map), plan section and normative owner. Follow its assumptions, dependent claims and affected examples. For a constructor include the [composition row](../architecture/grammar-coverage.md#composition) and its [semantic contract](../language/semantic-contracts.md). Read the theorem inventories for changes to theorem identity, dependencies, axiom scope or proof tooling. Read prior reviews and history for a disputed decision, historical identifier or changed premise. Whole-plan review still covers the complete ledger, inventories, assumptions and unresolved findings.

## Assurance decomposition

Follow §1.1 of `formal-verification.md` and the assurance map in `traceability/TRACEABILITY.md`.

- A0 records source evidence on existing mappings, with material conflicts, decisions and uncertainty.
- A1 fixes the protocol inputs and obligations independently. Check coverage, consistency and realizability without duplicating the Schema.
- A2 checks declaration interpretation and expressibility of author-facing constructs. A3 checks abstract semantics and composition.
- A4 applies Semantic Contracts §§5.4–5.5 to a pinned declaration in each direction. Keep missing representations, unauthorized observations and exclusions visible. One candidate failure does not establish a Language gap.
- A5 checks actual extraction, admission and rejection. A6 checks source-to-IR and IR-to-plan preservation and optimization fidelity.
- A7 binds Rust state and traces to abstract contracts at a pinned revision and configuration.
- A8 connects the public Python API, FFI and installed wheel to the relevant Rust build and platform.
- Retain legacy A0–A5 labels with their source revision. Follow the proposition when assigning current responsibility.

Compose only matching domains, assumptions, observations and evidence. Retain T0–T8, F01–F08 and feature IDs. Qualify collisions by source revision and section. Record primary claim, dependencies, affected scope and status. Recheck affected claims after change. Keep authoring-only work in #34. Require preservation for any adopted rewrite. Apply the proof and implementation-design boundary to proof and production work.

## Rules

- Do not redefine CoreSyntax Grammar, CoreSyntax IR, ProfilePlan, constructor semantics, or Rust APIs. Link to the normative design owner.
- State proof assumptions, domains, preconditions, postconditions, observables, and exclusions explicitly.
- Keep Encode and Decode specifications independent. Do not use round-trip equality as the sole correctness criterion.
- Separate generic constructor/composition theorems from per-Profile conformance obligations.
- Do not derive protocol truth from Go/Rust implementation behavior or test fixtures.
- Distinguish proposed proof obligations, mechanized proofs, reviewed proofs, and test evidence.
- Follow the [layer-specific start rules](formal-verification.md#proof-start). #55 authorizes all 22 A2 and A3 obligations, starting with six. Record partial results in the single ledger and audit every named Lean proof. Engineering acceptance does not require completion.
- Do not begin implementation or claim proof completion without explicit evidence and authorization.
- Use English Markdown for engineering and retain historical evidence in its original language. Use paired LaTeX for publication. Agent instructions remain English-only.
