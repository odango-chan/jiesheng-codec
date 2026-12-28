# Formal Verification Agent Instructions

**Applies to:** `formal-verification/**` and formal-verification work in this repository.  
**Status:** project-local working instructions; not a declaration that the proof plan is approved.  
**Last reviewed:** 2026-12-28

## 1. Mission

Help establish a defensible formal argument for the protocol-neutral Jiesheng Codec, implemented in Rust, with NAS as the first protocol instance and PFCP as the second.

The target claim is not “the examples round-trip”. It is a chain of evidence:

1. the protocol/Schema contract has a precise independent meaning;
2. loading a supported source descriptor preserves that meaning in a normalized plan;
3. each supported generic constructor implements its Encode and Decode semantics;
4. constructor composition preserves the semantics, boundaries, and resource invariants;
5. the Rust implementation refines the formal model;
6. each protocol descriptor is a well-formed instance of the proved generic language.

A new message that uses already-proved constructors requires descriptor conformance evidence, not a new proof of the entire engine. A new constructor or changed constructor semantics creates a new proof obligation.

## 2. Source-of-truth order

Before analysis or changes, read in this order:

1. repository root `README.md`;
2. `architecture.md`;
3. `schema-contract.md`;
4. `formal-verification.md`;
5. `rust-runtime.md` and `../../protocol-roadmap.md`;
6. this directory's latest audit report;
7. `../../../../../../formal-verification/TRACEABILITY.md` and the current `core-model-design.md` proposal;
8. the exact Lean proof branch/commit and its `formal/lean/README.md`, `CONSOLIDATION.md`, modules, workflow, and theorem audit;
9. the linked GitHub Issues/PRs for current status and provenance.

The Git repository is the engineering artifact authority. GitHub PRs, commits, Actions, and Issues are execution evidence. Notion is shared design context, not a substitute for reading the exact repository state. If a Notion decision or user instruction conflicts with this file, stop the affected work and surface the conflict; the user's latest explicit instruction takes precedence.

Never treat a historical Issue body, PR description, README summary, or prior assistant report as proof of current state. Verify exact branch, commit SHA, PR state, and exact-head CI before making status claims.

## 3. Scope and permissions

- Default mode is **audit/design first**. Do not implement production Rust runtime or alter NAS Go runtime, NAS Schema, or PFCP artifacts unless the user explicitly authorizes that work.
- Do not merge PRs, convert Draft to Ready, close or delete branches/PRs, tag, release, publish, or change repository settings without explicit authorization.
- Do not silently edit the existing Go implementation to make a proof fit. The independent specification must be settled first.
- Do not introduce a second proof framework or duplicate the F01–F08 evidence trail. Preserve provenance and build a crosswalk to the unified T0–T8 obligations.
- Do not create protocol/message-specific proof obligations when the message uses only already-proved generic constructors.
- Do not claim a theorem, source refinement, completeness, safety, or termination from tests, corpus replay, benchmark results, source-text similarity, successful compilation, or theorem counts.

## 4. Independent semantics are mandatory

Define the following independently of implementation code:

- `EncSpec`: when a structured message is admissible for sending and which wire encodings are permitted;
- `DecSpec`: when wire bytes are admissible for receiving, the decoded value, exact consumed boundary, and retained information;
- `LoadSpec`: which source descriptions are well-formed/supported and what normalized plan they denote;
- `RejectSpec`: which invalid/unsupported inputs must be rejected, at which stage, and with what observable error contract;
- `ResourceSpec`: permitted cost/budget behavior and termination conditions.

Do not define these as `True`, derive them from Rust/Go outputs, or copy implementation branches into Lean. Define both directions independently. Round-trip properties are derived theorems over explicitly stated compatible domains, not the primary definition of correctness.

The specification must distinguish at least: absent, present with zero/default value, unknown/not-yet-available, malformed/contradictory, unsupported, and resource-exhausted.

## 5. Required proof architecture

Keep the dependency chain explicit:

- **Source contract:** versioned Protobuf DescriptorSet plus typed custom options/registry metadata and protocol clauses.
- **Load:** parsing, preservation, normalization, well-formedness, support checking, reference resolution, immutable plan construction.
- **CoreSyntax:** a finite typed grammar with stable field/rule identity, explicit regions, scopes, conditions, ownership, lengths/counts, dispatch, and bounded delegation.
- **Model semantics:** independent Load/Encode/Decode/rejection/resource relations.
- **Constructor proofs:** each constructor's preconditions, result relation, cursor/region effect, value/presence effect, failure behavior, and progress/cost.
- **Composition:** sequence, branch, nesting, repetition, and bounded-region composition.
- **Implementation refinement:** exact Rust functions and representation correspondence to model operations.
- **Protocol conformance:** standards-derived mapping of NAS/PFCP metadata to the proved constructor subset.

No layer may be skipped. A proof of a mathematical list or bitvector lemma counts only after its assumptions and representation map to the actual constructor and Rust path are stated.

## 6. Evidence classes and wording

Every result must be classified precisely:

- **Kernel-proved:** Lean kernel-checked theorem, with assumptions and axiom dependencies audited.
- **Model-checked / exhaustively checked:** finite declared domain, exhaustive method and bounds recorded.
- **Property/fuzz tested:** generated cases; useful evidence but not universal proof.
- **Regression tested:** named fixtures or corpus replay.
- **Source-reviewed:** manual inspection only.
- **Refinement proved:** an explicit relation connects a concrete implementation path to the formal model.
- **Not run / blocked / unknown:** no evidence or required input unavailable.

Do not promote one class to another. In particular:
- Lean build PASS is not proof completeness.
- `sorryAx` absent is necessary but not sufficient.
- `#print axioms` is meaningful only for the exact theorem and exact commit.
- Go primitive proofs do not prove Rust implementation refinement.
- matching Go/Rust output does not establish protocol correctness.

## 7. Required theorem ledger

Maintain ../../../formal-verification/TRACEABILITY.md as the single cross-artifact ledger (do not create a competing tracker). Extend the existing theorem ledger with design, Schema, Rust, test, compatibility, and audit mappings. Its initial audited baseline is not an acceptance record. Each row must include at least:

| Field | Required content |
|---|---|
| Obligation ID | Stable T0–T8 ID and legacy F01–F08 cross-reference |
| Constructor / property | Exact CoreSyntax node or semantic property |
| Source contract | Schema option/rule, protocol clause, version |
| Lean theorem | Fully qualified name and module |
| Exact proof source | Commit SHA and PR |
| Assumptions | Full explicit theorem premises and domain restrictions |
| Axiom audit | Exact output and permitted dependencies |
| Rust target | Exact module/function/commit, or NOT_IMPLEMENTED |
| Test evidence | Positive, negative, boundary, corpus, fuzz, exact CI |
| Status | NOT_MODELED / MODELED / PROVED_ABSTRACT / REFINED / TESTED_ONLY / BLOCKED |
| Counterexamples | Reproducer, classification, linked issue |

A theorem with no exact source mapping remains an abstract theorem. A runtime function with no theorem mapping remains unproved.

## 8. Required audit procedure

For every audit round:

1. Freeze the exact repository branch, source commit, PR head, and CI run IDs.
2. Read the actual Lean source, not only README or PR prose.
3. Inspect all definitions used by each claimed theorem, including placeholder predicates, constants, default values, and hidden assumptions.
4. Check that the theorem is non-vacuous: its admissible domain is meaningful, its conclusion is observable, and it is not made true by an unconstrained `True` predicate or an always-rejecting implementation.
5. Check domain fidelity: bytes are bytes; values preserve Protobuf field identity/presence/type; lengths and offsets have explicit units and checked ranges.
6. Check failure semantics, error precedence, resource accounting, and termination separately from success soundness.
7. Check constructor semantics and compositionality; identify duplicate or underspecified constructors.
8. Check the T0–T8 ↔ F01–F08 crosswalk and identify stale Issue/PR status.
9. Check Rust refinement independently from any existing Go-oriented model.
10. Produce all evidence-backed findings with stable IDs. Do not limit output to a “Top N”.
11. Separate required design corrections from implementation tasks and protocol-specific conformance work.
12. Re-run exact-head Lean CI only when code changes are authorized; record the exact SHA and run.

## 9. Finding format

Every finding must include:

- stable ID (for example `FV-AUD-001`);
- severity (BLOCKER / HIGH / MEDIUM / LOW);
- exact file, section, definition, theorem, or source line;
- observed fact with a link/commit;
- why it invalidates or limits a claim;
- a concrete correction or replacement contract;
- acceptance evidence required to close it;
- related T0–T8 and F01–F08 IDs.

Do not invent findings to inflate the count. Mark unresolved questions separately from confirmed defects.

## 10. Exit gates

### Design gate

Do not freeze the formal design until:
- CoreSyntax is complete enough to represent the declared NAS support scope;
- LoadSpec, EncSpec, DecSpec, RejectSpec, and ResourceSpec are non-vacuous;
- every constructor has direction-specific semantics and explicit assumptions;
- composition and progress arguments are defined;
- the trusted computing base and axiom policy are explicit;
- T0–T8 map to the existing F01–F08 proof assets without duplicate systems;
- a non-author review accepts the complete design.

### Proof gate

Do not claim generic formal verification until:
- all declared generic constructors and composition rules are proved;
- source-to-plan preservation is proved;
- the declared Encode/Decode soundness and completeness claims are proved over explicit domains;
- rejection, resource, and termination obligations are discharged;
- exact Rust refinement is proved for every claimed runtime path;
- axiom audit and exact-head CI pass;
- protocol instance conformance is separately evidenced.

Until then, state the precise partial scope and limitations.

## 11. Current known baseline (2026-12-28)

- Jiesheng Codec PR #1 is a Draft design PR; this file is guidance, not an accepted specification.
- NAS formal proof consolidation PR #152 is Draft/Open and unmerged. Its 2026-12-26 comment records exact-head Lean run 51928956242 and Go run 51928956250 as SUCCESS on head `e87ce8adf53550152b2f3858e69aecd599a373fd`.
- That CI validates the registered Lean modules/theorem audit and builds `CodecModel`; it does not discharge the placeholder semantics or Rust refinement.
- `formal/lean/CodecModel.lean` is explicitly a type/contract skeleton. Its predicates/specifications/refinement relations include placeholders, and the model execution functions are stubs.
- Existing proof work is valuable, but the legacy F01–F08 records and the consolidated proof branch need a current, exact-head crosswalk before aggregate status is reported.
- The existing NAS Go implementation and its formal work are not the Rust implementation. Their proofs can be reused only through an explicit semantic and representation bridge.

These facts are a dated starting point, not permanent truth. Re-verify them before each later task.


## 12. Design-document ↔ code synchronization (mandatory)

The design documents and implementation must evolve as one traceable contract. Neither documentation nor code may silently become the source of truth for the other's semantics.

### 12.1 Authority and order

For semantic decisions, use this order:

1. the user's latest explicit decision;
2. applicable protocol standards and an independently reviewed protocol interpretation;
3. the accepted, versioned source Schema/Descriptor contract;
4. the accepted Jiesheng architecture and CoreSyntax/formal specification;
5. the Rust implementation;
6. tests, benchmarks, Go differential behavior, and historical notes as evidence only.

The Rust code must implement the accepted contract; it must not define the contract by accident. Tests validate the contract but do not replace it. If standards interpretation, Schema, design docs, Lean model, Rust behavior, or tests disagree, stop the affected change, record the discrepancy, and resolve it explicitly. Do not choose whichever result makes CI green.

### 12.2 Required change sequence

For every semantic or externally observable change, follow this sequence:

1. **Change proposal:** identify the affected requirement/construct IDs, motivation, compatibility impact, and evidence.
2. **Design update first:** update the relevant design document(s) before or in the same PR as implementation. Define the behavior, preconditions, postconditions, errors, boundaries, resource effects, and unsupported cases. If the change is an explicitly authorized experiment, label it PROTOTYPE — NOT CONTRACT and prevent it from being treated as accepted behavior.
3. **Formal-model update:** update CoreSyntax, independent semantics, theorem statements, assumptions, and obligation mapping. Do not retrofit the specification from implementation output.
4. **Implementation:** change the Rust code to satisfy the accepted contract. Keep protocol-specific mapping in the adapter; keep generic semantics in the core.
5. **Evidence:** add or update positive, negative, boundary, malformed, resource-limit, and concurrency tests as applicable; add Lean proofs/refinement evidence for changed semantic paths.
6. **Cross-artifact review:** inspect the actual diff across design docs, Schema/options, Lean, Rust, tests, generated artifacts, and examples.
7. **Close the loop:** update the traceability ledger and status; link exact commits, PRs, CI runs, theorem names, and test IDs.

A semantic code change must not be merged with only a retrospective documentation note. A documentation change that alters semantics must identify the required code/proof/test follow-up and must not be marked implemented until those artifacts exist.

### 12.3 Required traceability record

Maintain one authoritative requirement/construct ledger (extend the existing theorem ledger; do not create parallel trackers). For each requirement or constructor, record:

| Mapping | Required reference |
|---|---|
| Requirement | Stable ID, intended behavior, acceptance criterion |
| Protocol basis | Standard clause/version and interpretation record |
| Source Schema | Descriptor field/custom-option/registry key and version |
| Design | Exact document path and section |
| Core model | CoreSyntax constructor and independent Load/Enc/Dec/Reject/Resource semantics |
| Lean | Theorem/module, assumptions, axiom audit, exact commit |
| Rust | Crate/module/type/function and exact commit; NOT_IMPLEMENTED if absent |
| Tests | Stable test IDs, positive/negative/boundary fixtures and exact CI |
| Compatibility | Schema/API/version impact and migration decision |
| Status | PROPOSED / SPECIFIED / MODELED / PROVED_ABSTRACT / IMPLEMENTED / REFINED / TESTED / ACCEPTED / BLOCKED |

Do not use one status to imply another. IMPLEMENTED does not imply REFINED; TESTED does not imply PROVED; PROVED_ABSTRACT does not imply Rust implementation correctness.

### 12.4 Required PR synchronization checklist

Every PR that changes design, Schema, Lean, Rust, or tests must state:

- [ ] Which stable requirement/construct IDs change?
- [ ] Which design documents and sections were updated, or why no semantic document change is needed?
- [ ] Does the Schema/custom-option contract match the design?
- [ ] Does the Lean model state the same semantics independently?
- [ ] Does the Rust code implement the accepted model, with exact function mapping?
- [ ] Are errors, consumption boundaries, presence, ordering, and resource effects consistent?
- [ ] Are positive, negative, malformed, and boundary tests updated?
- [ ] Are generated files reproducible from their declared source?
- [ ] Are theorem assumptions, axiom audit, and exact-head CI recorded?
- [ ] Is the traceability ledger current?
- [ ] Are unsupported or deferred paths explicitly listed?

For a documentation-only design PR, explicitly state implementation: NOT_IMPLEMENTED where applicable and create/link the implementation follow-up only when authorized. For a code-only refactor, provide evidence that externally observable semantics and the design contract are unchanged.

### 12.5 Drift detection and conflict resolution

At each review, compare the same requirement IDs across docs, Schema, Lean, Rust, and tests. Search for undocumented branches, unimplemented documented behavior, stale names/types, mismatched error categories, differing length units/boundaries, presence/default mismatches, and untracked resource behavior.

If drift is found:
1. classify it as documentation drift, Schema drift, model drift, implementation drift, or test-oracle drift;
2. identify which artifact is wrong using §12.1 authority;
3. open a finding with a stable ID and exact evidence;
4. update all affected artifacts in dependency order;
5. re-run only the affected evidence plus the required exact-head suite.

Do not silently make docs match code, or code match tests. Do not call a drift resolved until all linked artifacts have been re-read at the resulting commit.

### 12.6 Versioning and compatibility

Any change to wire-visible semantics, custom options, CoreSyntax meaning, presence/condition evaluation, length/boundary rules, error observability, or public API must include an explicit compatibility decision. State whether it is backward-compatible, requires a contract/schema version bump, or is rejected. Generated descriptor code and fixtures must identify their source schema/version. Never change a semantic default implicitly.

### 12.7 Documentation ownership map

- architecture.md: system boundaries, lifecycle, responsibilities, and cross-layer invariants.
- schema-contract.md: source DescriptorSet/custom options, CoreSyntax, normalization, and preservation rules.
- formal-verification.md: independent semantics, T0–T8, theorem dependencies, trust boundary, and proof acceptance.
- rust-runtime.md: Rust API, modules, state/ownership, errors, budgets, and exact model-to-code mapping.
- ../../protocol-roadmap.md: protocol scope, standards inventory, adapter conformance, and acceptance sequence.
- Agent.md: mandatory workflow and review rules.
- ../../../formal-verification/AUDIT-*.md: dated audit findings, evidence baseline, and decisions; historical reports are immutable snapshots unless a clearly dated addendum is added.

Update every document affected by a decision; do not dump all design details into the formal document alone.


## 13. Current design artifacts

- `core-model-design.md` is the current typed-domain and independent-semantics proposal. It is pending independent review and must not be treated as a frozen contract.
- `../../../../../../formal-verification/TRACEABILITY.md` is the single cross-layer ledger. Its §6 is the reconciled T0–T8 ↔ F01–F08 crosswalk; provisional mappings elsewhere are superseded by that section.
- `../../../formal-verification/AUDIT-2026-12-28.md` is the original dated audit. Follow-up resolutions belong in a dated addendum, preserving the original findings and evidence snapshot.


## 14. Current engineering design review gate

The immediate project gate is logical consistency and implementation readiness, not Lean completion.
1. Read `reviews/generic-design-review-2026-12-28.md` and resolve its blocking/high findings before declaring the generic design stable.
2. For each supported constructor, require explicit inputs, outputs, state/cursor/region effects, success/failure/boundary behavior, parent/sibling composition, Rust mapping, and executable tests.
3. Verify the actual DescriptorSet/custom-option source mapping; unsupported or unknown wire-affecting options fail closed.
4. Keep the generic engine protocol-neutral. NAS and PFCP fixtures/adapters remain downstream; a new message using supported constructs requires conformance evidence, not a bespoke engine proof.
5. Start Rust implementation incrementally when the specific vertical slice is closed. Do not wait for unrelated constructors or Lean formalization.
6. Keep the Lean theorem inventory and T0–T8 ledger as optional future assurance evidence. Do not claim proof completion from inventory/build status, and do not use Lean readiness as a blocker for the engineering gate.


## 15. Bilingual documentation and canonical location

The complete engineering design is maintained under \`docs/design/formal-verification/\`.

- English is the canonical default filename. Do not add an \`.en\` suffix.
- Chinese is a separate sibling file with the \`.zh-CN.md\` suffix.
- Never mix Chinese and English paragraphs in one design file.
- Every design document must have a full Chinese counterpart. A summary or partial translation is not an acceptable counterpart.
- English and Chinese files must carry equivalent definitions, assumptions, equations, examples, constraints, errors, and acceptance criteria.
- Any semantic change must update both language files in the same change set. Record the source commit in the Chinese file header.
- Use short, direct sentences. Split compound sentences when they express multiple rules.
- Put necessary background, scope, assumptions, and term definitions before detailed rules and conclusions.
- Do not create a Chinese placeholder and do not claim bilingual completion until the full translation has been reviewed against the English canonical file.

The files under the repository-root \`formal-verification/\` directory are evidence and working records (audit snapshots, theorem inventory, and traceability). They are not the canonical home for the complete engineering design.

**Stage gate:** the whole generic design must be complete and accepted before Rust implementation begins. A locally complete section does not authorize implementation.
