# Repository Architecture Agent Instructions

**Applies to:** `docs/engineering/repository/**`  
**Artifact type:** English-only operational instructions. Engineering contracts use English Markdown.

## Mission

Define repository ownership, package distribution, Python/Rust boundaries, build/test tooling, and CI. This area does not define Codec wire semantics and does not authorize production implementation.

## Reading scope

Read the root, docs and engineering instructions, the [engineering register](../README.md) and [this register](README.md). For artifact location, migration, provenance or Git policy start with [Directory Ownership](directory-ownership.md). For APIs, build boundaries, bindings or distribution start with [Repository Architecture](repository-architecture.md). Read both when they interact. Follow affected consumers through the generic design, relevant semantic clauses and tests. Read [POC evidence](../../archive/poc/README.md) for claims about experiments or dependency isolation.

## Rules

- Keep the final product boundary Python-first. Rust is an internal execution engine; the PyO3 extension is private.
- Keep POC source under `experiments/poc/`. Never treat it as production source or silently reuse its API as the production contract.
- Treat `directory-ownership.md` as the canonical owner for artifact placement, classification, Git tracking, provenance, generated-output policy, and POC/production dependency boundaries. Do not redefine those rules in `repository-architecture.md` or indexes.
- When a repository artifact is added, moved, generated, or reclassified, update `directory-ownership.md` and its dependent indexes in the same change.
- Keep Jiesheng Schema sources under `examples/`, original snapshots under `tests/fixtures/upstream/`, project-authored historical documentation/evidence under its canonical `docs/` owner, and externally authored original materials requiring in-repository retention under `references/`. Keep human-facing documentation under `docs/` and language-neutral golden vectors under `tests/vectors/`.
- Do not create empty production source trees or implement the Codec before the generic design and repository/package architecture are accepted and the Owner explicitly authorizes implementation.
- Prefer the smallest crate/package split that preserves clear dependency direction. Do not create one crate per constructor or protocol without demonstrated need.
- Keep one authoritative configuration per tool. Every CI check must have a documented local command and a clear failure class.
- Treat Python API, supported interpreter/platform matrix, PyO3 ABI strategy, Protobuf stack, and wheel policy as explicit decisions. Do not silently freeze proposals.
- Keep bilingual LaTeX editions on their cited baseline. Keep this instruction file English-only.
- Inspect exact branch, HEAD, PR, and workflow state before changes. Never merge, release, tag, or change repository settings without explicit Owner authorization.

## Branch workflow

- `main`: reviewed stable baseline and eventual releases.
- `dev`: long-lived integration branch for design and approved implementation.
- Short-lived branches start from `dev` and PR into `dev`.
- Reviewed release/acceptance PRs move `dev` to `main`.
- Preserve the design branch while Draft PR #1 references it. POC PRs #2 and #4 remain separately dispositioned.
