# Engineering register

Use this table to select a task. Follow the owner for definitions, the decision record for rationale and the evidence for scope. Use the [language index](language/README.md) for Language V1 and the [runtime register](runtime/README.md) for open engineering work. [Historical translations](../archive/zh-CN/README.md) retain their original scope.

<a id="status"></a>
## Status and scope

**[Language V1 · FROZEN](https://github.com/odango-chan/jiesheng-codec/issues/10)** at [32435381](https://github.com/odango-chan/jiesheng-codec/commit/324353811ead75630206fa61f230cd9049f1f6ea) after independent review and Owner acceptance. Batch A covers declarations, types, encoding rules, CoreSyntax, semantic contracts and the abstract source-to-IR relation. Later edits do not move that baseline. RC1 is still the artifact identifier. Preserve original option numbers and review evidence.

| Question | Decision to use |
|---|---|
| Is the whole engine ready? | [Batch B](https://github.com/odango-chan/jiesheng-codec/pull/58) froze the engineering design. [#59](https://github.com/odango-chan/jiesheng-codec/issues/59) authorizes only [01a infrastructure](repository/repository-architecture.md#rust-foundation). Wire behavior, source refinement and delivery require separate evidence. |
| What do the older labels mean? | The generic register mixes batch A rows marked RC1 PROPOSED with overall design status. For those seven language boundaries the pinned #10 A decision controls. A working draft on a different revision cannot expand it. |
| Which protocols passed? | [#7, #8 and #46](profiles/roadmap.md) accepted different scopes. Keep exclusions and delegated boundaries. |
| What was proved? | [#33](https://github.com/odango-chan/jiesheng-codec/pull/33) accepted the plan. Follow the [ledger](verification/traceability/TRACEABILITY.md#assurance-map) for each proposition. The historic plan header describes the earlier review stage. |

## Reading a change

Use the owner column for the first read. Follow the evidence in the last column when a dependency is affected. For example, an unknown option that disappears during extraction and a retained but unclassified option belong to different stages. Check [the artifact bridge](language/semantic-contracts.md#artifact-bridge), [A-F3 rejection](language/compilation-design.md#source-rejection) and [the targeted witness](architecture/grammar-coverage.md#review-cuts). An unrelated storage comparison can stay in the archive.

## Where to change a definition

The generic register uses “this directory” for the wider design area. Follow its **Sole owner** column for the file to edit. Only Semantic Contracts defines the meaning of CoreSyntax, ProfilePlan and observable execution. Grammar Coverage records composition evidence. The formal ledger records claim status. Neither defines a second contract.

| Question | Owner | Recheck when changing it |
|---|---|---|
| What crosses the public boundary? | [Architecture](architecture/architecture.md) · [requirements and trace](architecture/derivation-and-instantiation.md) | [Design register](architecture/README.md), [roadmap](profiles/roadmap.md) |
| How is a value declared? | [Language](language/language-design.md) · [types](language/type-system.md) · [encoding](language/encoding-rules.md) | [Descriptor source](architecture/schema-contract.md), [author fixtures](../../tests/fixtures/language/layered/) |
| What is legal and observable? | [Semantic Contracts](language/semantic-contracts.md) | [Constructor coverage](architecture/grammar-coverage.md), [wire examples](architecture/wire-primitives-design.md) |
| What is admitted and compiled? | [Compilation](language/compilation-design.md) | [Language, Rust and assurance](language/language-implementation-proof.md) |
| Who owns state, values and errors? | [Runtime](runtime/rust-runtime.md) | [Runtime validation](runtime/README.md), [open design #44](https://github.com/odango-chan/jiesheng-codec/pull/44) |
| How is Python delivered? | [Repository and binding design](repository/repository-architecture.md) | [Directory ownership](repository/directory-ownership.md), [repository register](repository/README.md) and [instructions](repository/AGENTS.md) |
| What needs proof? | [A0–A8 plan](verification/formal-verification.md) · [single ledger](verification/traceability/TRACEABILITY.md) · [Phase 1 Lean evidence](verification/traceability/TRACEABILITY.md#lean-phase-one) | [Verification](verification/scope.md) · [Proof outline](verification/reviews/PROOF-OUTLINE-2026-12-30.md), [inventories and reviews](verification/README.md) |

## Evidence by task

- [Validation register](profiles/README.md) · [NAS](profiles/nas/README.md) · [NEWNAS](profiles/newnas/README.md) · [Jiesheng examples](../../examples/README.md) · [pinned upstream source](../../tests/fixtures/upstream/README.md)
- [PFCP reuse](profiles/pfcp/README.md) · [NGAP feasibility](profiles/ngap/architecture-assessment.md). Full protocol work remains scoped separately in #47 and #48.
- [Feasibility experiments](../archive/poc/README.md) · [decision records](decisions/README.md) · [historical studies](../archive/README.md)
- [Bilingual editions](../publications/README.md) · [sources by question](decisions/edition-sources.md) · [migration survey](../archive/32435381/README.md) · [engineering instructions](AGENTS.md)

Run `python3 tools/check_docs.py` from the root to check local Markdown destinations and the indexed Git objects for all 55 studies, 127 tables and 54 worksheets. Stage evidence changes before running the object checks. The publication catalogue must lead through the decision index to the edition source map. Each study needs a direct entry there. Each archived CSV needs a direct citation in a study. A failure identifies the source path or missing record. This check cannot establish translation quality or protocol correctness.

For the split review, use `python3 tools/check_docs.py --migration` with full Git history, the two inspected review commits and Git supporting `merge-tree --write-tree`. This compares original tables and reconstructs study, worksheet and derivation excerpts with their expected link destinations. It uses the source revision and path to distinguish tables with identical filenames. It checks each review independently in a temporary index. It does not update any branch or combine the two reviews with one another.

## Review dependencies

Consult the [source and dependency map](../archive/9db1eaff/README.md) for the independent #38 and #44 rehearsals. The active [report revision](../archive/9db1eaff/README.md#issue-37-and-the-fifth-revision) needs a new projection after DSH commits. Recheck live heads before integration. Keep the report build root stable until both editions have been rebuilt.
