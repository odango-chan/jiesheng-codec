# Repository Architecture Agent Instructions

**Applies to:** `docs/design/repository/**`  
**Artifact type:** English-only operational instructions. Human-facing architecture documents use separate English and Chinese files.

## Mission

Define repository ownership, package distribution, Python/Rust boundaries, build/test tooling, and CI. This area does not define Codec wire semantics and does not authorize production implementation.

## Required reading

1. Repository root `AGENTS.md`.
2. `docs/AGENTS.md`.
3. This directory's `README.md`.
4. `repository-architecture.md`.
5. `directory-ownership.md`.
6. `docs/design/generic-codec/README.md` and `semantic-contracts.md`.
7. `docs/experiments/poc/README.md` and the POC evidence it links to.

## Rules

- Keep the final product boundary Python-first. Rust is an internal execution engine; the PyO3 extension is private.
- Keep POC source under `experiments/poc/`. Never treat it as production source or silently reuse its API as the production contract.
- Treat `directory-ownership.md` as the canonical owner for artifact placement, classification, Git tracking, provenance, generated-output policy, and POC/production dependency boundaries. Do not redefine those rules in `repository-architecture.md` or indexes.
- When a repository artifact is added, moved, generated, or reclassified, update `directory-ownership.md` and its dependent indexes in the same change.
- Keep protocol Schema snapshots under `examples/`, project-authored historical documentation/evidence under its canonical `docs/` owner, and externally authored original materials requiring in-repository retention under `references/`. Keep human-facing documentation under `docs/` and language-neutral golden vectors under `tests/vectors/`.
- Do not create empty production source trees or implement the Codec before the generic design and repository/package architecture are accepted and the Owner explicitly authorizes implementation.
- Prefer the smallest crate/package split that preserves clear dependency direction. Do not create one crate per constructor or protocol without demonstrated need.
- Keep one authoritative configuration per tool. Every CI check must have a documented local command and a clear failure class.
- Treat Python API, supported interpreter/platform matrix, PyO3 ABI strategy, Protobuf stack, and wheel policy as explicit decisions. Do not silently freeze proposals.
- Synchronize English and Chinese human-facing documents. Keep this instruction file English-only.
- Inspect exact branch, HEAD, PR, and workflow state before changes. Never merge, release, tag, or change repository settings without explicit Owner authorization.

## Branch workflow

- `main`: reviewed stable baseline and eventual releases.
- `dev`: long-lived integration branch for design and approved implementation.
- Short-lived branches start from `dev` and PR into `dev`.
- Reviewed release/acceptance PRs move `dev` to `main`.
- Preserve the design branch while Draft PR #1 references it. POC PRs #2 and #4 remain separately dispositioned.
