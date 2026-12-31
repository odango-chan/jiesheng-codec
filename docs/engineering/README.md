# Engineering register

Use this table to select a task. Follow the owner for definitions, the decision record for rationale and the evidence for scope. The technical owners at their existing paths stay live while #38 and #44 are under review. Historical Chinese siblings are available for evidence review. They do not track changes.

<a id="status"></a>
## Status and scope

**[Language V1 · FROZEN](https://github.com/odango-chan/jiesheng-codec/issues/10)** at [32435381](https://github.com/odango-chan/jiesheng-codec/commit/324353811ead75630206fa61f230cd9049f1f6ea) after independent review and Owner acceptance. Batch A covers declarations, types, encoding rules, CoreSyntax, semantic contracts and the abstract source-to-IR relation. Later edits do not move that baseline. RC1 is still the artifact identifier. Preserve original option numbers and review evidence.

| Question | Decision to use |
|---|---|
| Is the whole engine ready? | **Batch B open.** [#9](https://github.com/odango-chan/jiesheng-codec/issues/9) and [#44](https://github.com/odango-chan/jiesheng-codec/pull/44) concern engineering design. Parser choice, physical layout, Rust behavior and Python delivery require their own evidence. No implementation authorization. |
| What do the older labels mean? | The generic register mixes batch A rows marked RC1 PROPOSED with overall design status. For those seven language boundaries the pinned #10 A decision controls. A working draft on a different revision cannot expand it. |
| Which protocols passed? | [#7, #8 and #46](../protocol-roadmap.md) accepted different scopes. Keep exclusions and delegated boundaries. |
| What was proved? | [#33](https://github.com/odango-chan/jiesheng-codec/pull/33) accepted the plan. Follow the [ledger](../verification/formal/traceability/TRACEABILITY.md#assurance-map) for each proposition. The historic plan header describes the earlier review stage. |

## Reading a change

Use the owner column for the first read. Follow the evidence in the last column when a dependency is affected. For example, an unknown option that disappears during extraction and a retained but unclassified option belong to different stages. Check [the artifact bridge](../design/schema/semantic-contracts.md#artifact-bridge), [A-F3 rejection](../design/schema/compilation-design.md#source-rejection) and [the targeted witness](../design/generic-codec/grammar-coverage.md#review-cuts). An unrelated storage comparison can stay in the archive.

## Where to change a definition

The generic register uses “this directory” for the wider design area. Follow its **Sole owner** column for the file to edit. Only Semantic Contracts defines the meaning of CoreSyntax, ProfilePlan and observable execution. Grammar Coverage records composition evidence. The formal ledger records claim status. Neither defines a second contract.

| Question | Owner | Recheck when changing it |
|---|---|---|
| What crosses the public boundary? | [Architecture](../design/generic-codec/architecture.md) · [requirements and trace](../design/generic-codec/derivation-and-instantiation.md) | [Design register](../design/generic-codec/README.md), [roadmap](../protocol-roadmap.md) |
| How is a value declared? | [Language](../design/schema/language-design.md) · [types](../design/schema/type-system.md) · [encoding](../design/schema/encoding-rules.md) | [Descriptor source](../design/generic-codec/schema-contract.md), [author fixtures](../design/generic-codec/fixtures/layered/) |
| What is legal and observable? | [Semantic Contracts](../design/schema/semantic-contracts.md) | [Constructor coverage](../design/generic-codec/grammar-coverage.md), [wire examples](../design/generic-codec/wire-primitives-design.md) |
| What is admitted and compiled? | [Compilation](../design/schema/compilation-design.md) | [Language, Rust and assurance](../design/schema/language-implementation-proof.md) |
| Who owns state, values and errors? | [Runtime](../design/generic-codec/rust-runtime.md) | [Runtime validation](validation/runtime/README.md), [open design #44](https://github.com/odango-chan/jiesheng-codec/pull/44) |
| How is Python delivered? | [Repository and binding design](../design/repository/repository-architecture.md) | [Directory ownership](../design/repository/directory-ownership.md), [repository register](../design/repository/README.md) and [instructions](../design/repository/AGENTS.md) |
| What needs proof? | [A0–A8 plan](../verification/formal/formal-verification.md) · [single ledger](../verification/formal/traceability/TRACEABILITY.md) | [Verification](../verification/README.md) · [Proof outline](../verification/formal/reviews/PROOF-OUTLINE-2026-12-30.md), [inventories and reviews](../verification/formal/README.md) |

## Evidence by task

- [Validation register](../validation/README.md) · [NAS](../validation/nas/README.md) · [NEWNAS](../validation/newnas/README.md) · [pinned source](../../examples/README.md)
- [PFCP reuse](profiles/pfcp/README.md) · [NGAP feasibility](profiles/ngap/architecture-assessment.md). Full protocol work remains scoped separately in #47 and #48.
- [Feasibility experiments](validation/poc/README.md) · [decision records](decisions/README.md) · [historical studies](archive/README.md)
- [Bilingual editions](../publications/README.md) · [sources by question](decisions/edition-sources.md) · [migration survey](archive/32435381/README.md) · [engineering instructions](AGENTS.md)

Run `python3 tools/check_docs.py` from the root to check local Markdown destinations and the indexed Git objects for all 55 studies, 127 tables and 54 worksheets. Stage evidence changes before running the object checks. The publication catalogue must lead through the decision index to the edition source map. Each study needs a direct entry there. Each archived CSV needs a direct citation in a study. A failure identifies the source path or missing record. This check cannot establish translation quality or protocol correctness.

For the split review, use `python3 tools/check_docs.py --migration` with full Git history, the two inspected review commits and Git supporting `merge-tree --write-tree`. This compares original tables and reconstructs study, worksheet and derivation excerpts with their expected link destinations. It uses the source revision and path to distinguish tables with identical filenames. It checks each review independently in a temporary index. It does not update any branch or combine the two reviews with one another.

## Retained integration paths

Two earlier bilingual requirements survive in [the architecture checklist](../design/generic-codec/architecture.md) and [the proposed CI plan](../design/repository/repository-architecture.md). Both files are under #44 review. Apply [the current documentation policy](../AGENTS.md) now. Reconcile the two lines when integrating those files. Keep the ledger’s historical check results intact.

Keep the current design, NAS and verification destinations while the reviews depend on them. When the affected reviews settle, recompute the path graph, update fixtures and workflow consumers with their owners, then move the connected documents as a unit. Rebuild the two report editions from their integrated build root before changing its location. Preserve the old commit URLs and keep the translation survey available. Publication authoring may use accepted topics independently of that directory work.
