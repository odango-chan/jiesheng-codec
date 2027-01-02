# Repository Agent Instructions

This is the top-level instruction entry point for Jiesheng Codec.

## Project invariants

- Jiesheng is delivered as a cross-platform Python library. Its protocol-neutral, Schema-driven execution engine is implemented in Rust; Python is the stable public API.
- Protocol order is NAS first, PFCP second.
- The public lifecycle is Load / Decode / Encode. Do not add public Parse or Validate APIs without an explicit Owner decision.
- Protobuf DescriptorSets describe structured values. They do not define protocol wire encoding.
- Encode and Decode have independent semantics. Neither Go nor Rust behavior defines protocol truth.
- New messages using existing generic constructs require descriptor conformance evidence, not message-specific engine code or a fresh proof of the whole engine.
- Use the Jiesheng sources under `examples/`. Reproduce audits from the pinned local Schema snapshots under `tests/fixtures/upstream/NAS/` and `tests/fixtures/upstream/NEWNAS/`. Do not depend on a floating branch or require another repository to understand or load these examples.
- Preserve source provenance. Never silently refresh vendored Schema files.

## Phase gate

The Owner accepted #10 A and B and #59 batch 00. Authorization currently covers [#59 batch 01a](https://github.com/odango-chan/jiesheng-codec/issues/59) only. Keep changes within the private workspace, data conventions, tools, independent vectors and engineering checks. Wire execution, budgeting, error arbitration and subsequent batches require separate authorization. A completed chapter, example or CI run cannot expand that scope.

[Owner decision #55](https://github.com/odango-chan/jiesheng-codec/issues/55) authorizes Lean 4 work for all 22 A2/A3 obligations, starting with six, at the #10 A freeze. Follow the [scope and start rules](docs/engineering/verification/formal-verification.md#proof-start). Keep proofs under `formal/lean/`. Lean completion is optional for engineering acceptance. This mandate leaves #59 unchanged.

## Design convergence and assurance

- NAS is the first validation target. Optimize the generic Language for sufficient, unambiguous, composable semantics. Do not make minimal NAS authoring size, option count, or character count a freeze criterion.
- Classify each remaining finding as a Language expressiveness gap, generic semantic/compilation defect, protocol-profile conformance defect, or authoring-only improvement. The first three block acceptance when they affect the declared supported scope and lack a justified disposition. Authoring-only improvements are non-blocking backlog items.
- [#10 batch A](https://github.com/odango-chan/jiesheng-codec/issues/10) froze Language V1 at [32435381](https://github.com/odango-chan/jiesheng-codec/commit/324353811ead75630206fa61f230cd9049f1f6ea). Retain RC1 identifiers. Reopen only for a reproducible semantic counterexample, expressiveness gap or normative source error. Record version and impact, then recheck the affected paths. Preserve the [accepted engineering design](https://github.com/odango-chan/jiesheng-codec/commit/eb844ace93828a60fc0056adf5e7bd30dcb2baea).
- Use A0–A8 in the formal plan. Record A0 evidence on existing mappings. Keep A1 protocol requirements independent of A2 declaration interpretation and A3 composition. A4 compares them for the same Schema. A5 checks admission, A6 compilation, A7 Rust refinement and A8 the delivered Python interface and artifacts. Compose only compatible scoped claims. Preserve legacy IDs and evidence status. CI and bounded checks alone cannot prove them.
- Keep protocol details in the Schema. Do not create an A0 model, duplicate inventory or additional gate. Route authoring-only work to #34.
- Design and proof-obligation discovery may proceed concurrently. This does not authorize production implementation or require Lean completion before engineering-design acceptance. See `docs/engineering/verification/formal-verification.md`.

## Instruction hierarchy

1. This file: repository-wide invariants and phase gate.
2. `docs/AGENTS.md`: engineering and publication governance. Follow `docs/engineering/AGENTS.md` for all engineering owners and `docs/publications/AGENTS.md` for publications.
3. `docs/engineering/architecture/AGENTS.md`: specialist generic Codec engineering design and semantic contracts.
4. `docs/engineering/repository/AGENTS.md`: specialist repository/package/workspace/tooling architecture.
5. `docs/engineering/verification/AGENTS.md`: specialist formal proof design and proof obligations.

Read all applicable levels. A narrower instruction adds constraints; it does not silently override a higher-level invariant. The latest explicit Owner instruction takes precedence.

## Directory ownership

- `docs/engineering/architecture/`: protocol-neutral design. Runtime and its validation live in `docs/engineering/runtime/`.
- `docs/engineering/language/`: Language and normative semantics in `semantic-contracts.md`.
- `docs/engineering/repository/`: repository/package/workspace/tooling architecture.
- `docs/engineering/`: English contracts, decisions, protocol studies and assurance. Consult its register first.
- `docs/publications/`: bilingual LaTeX editions from fixed topic baselines. Templates are shared under `docs/templates/` when available.
- `docs/archive/poc/`: historical methods, plans and measured results. Source stays under `experiments/poc/`.
- `docs/engineering/verification/`: mathematical models, correctness properties, proof obligations, and proof strategy.
- `docs/engineering/profiles/`: protocol-instance validation plans, matrices, reports, and results.
- `docs/`: navigation and shared assets. Use `docs/archive/` for historical evidence. Historical translations have no update obligation.
- `references/`: transitional archive only. After migration, retain only externally authored original files that require in-repository retention for a concrete licensing, audit, or reproducibility reason. Project-authored inventories, theorem/Lean records, traceability, audits, reviews, and design history belong under their canonical `docs/` owner. Do not add new project-authored material to `references/`.
- `examples/`: reviewed Jiesheng Schema sources. Keep upstream snapshots and language witnesses under `tests/fixtures/`.
- `python/`: public Python package, only after the package/API design is accepted.
- `rust/`: production Rust workspace and crates, only after the phase gate is explicitly opened.
- `experiments/poc/`: isolated feasibility-only POC source. It is not production source and must not be imported by production crates.
- `docs/engineering/repository/`: canonical repository layout, Python packaging, Rust workspace, binding, tooling, and CI architecture.

## Branch workflow

- `main` is the reviewed stable baseline and eventual release source.
- `dev` is the long-lived integration branch for design and approved implementation work.
- Short-lived feature branches start from `dev` and target `dev` with PRs.
- Only reviewed release/acceptance PRs move `dev` into `main`.
- Keep `design/rust-generic-codec-20261228` for Draft PR #1; do not delete it while PR #1 references it. The `dev` branch was created from its exact reviewed HEAD so work can continue without breaking that PR.
- POC PRs #2 and #4 remain isolated until separately dispositioned.

## Change discipline

- Inspect branch, exact HEAD, PR state, and affected files before editing.
- Identify the canonical owner document for each changed topic before writing.
- Do not create a new document when the topic already has an owner.
- Avoid duplicating definitions, tables, or explanations. Link to the owner document.
- Keep design protocol-neutral. Do not add NAS/PFCP message-name branches to the generic core.
- Do not modify upstream Schema repositories as part of a local design task.
- Distinguish PROPOSED, SPECIFIED, REVIEWED, ACCEPTED, FROZEN, IMPLEMENTED, TESTED, and PROVED. Never imply one from another.
- Do not claim CI, tests, proofs, or review outcomes without exact evidence.
- Do not merge, release, tag, or change repository settings without explicit authorization.
