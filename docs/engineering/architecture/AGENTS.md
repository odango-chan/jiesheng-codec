# Generic Codec Design Agent Instructions

**Applies to:** `docs/engineering/architecture/**`, `docs/engineering/language/**` and `docs/engineering/runtime/**`  
**Artifact type:** English-only agent instructions. Engineering documents follow the single-source policy in `../../AGENTS.md`.  
**Status:** working instructions for the design phase. Language V1 is frozen within #10 A. Engineering readiness remains open.

## 1. Mission and project context

Jiesheng Codec is delivered as a cross-platform Python library. Its protocol-neutral binary Codec execution engine is implemented in Rust. NAS is the first protocol target. PFCP is the second. The Python package and Rust workspace architecture is owned separately by `../repository/repository-architecture.md`.

The design must establish a reusable engine. Adding a new message that uses existing generic constructs should require a Schema/Descriptor instance and conformance evidence. It should not require a message-specific engine branch or a new proof of the entire engine.

The first NAS source instance is vendored under `tests/fixtures/upstream/NAS/`. Its source commit, Schema 2.4.0 identity, Registry v8 (833 rules), and copied file list are recorded in `tests/fixtures/upstream/README.md`. NEWNAS is separately vendored under `tests/fixtures/upstream/NEWNAS/` with its own options contract and Registry v6. Use these local snapshots as the design inputs. Do not require another repository to read or validate them.

The historical Go Codec may be consulted for behavior, edge cases, regression vectors, differential testing, and performance comparisons. It is optional reference evidence, not normative truth and not a prerequisite for reading the local design or Schema snapshots.

The current task is to complete the engineering design. It is not to implement Rust code. It is not necessary to complete Lean proofs before the design can be reviewed.

## 2. Mandatory stage gate

**Complete the entire generic design before starting Rust implementation.**

This is a project-wide gate. Do not interpret a complete local section or a bounded vertical slice as permission to implement.

Rust implementation may begin only after all of the following are true:

1. Every required generic constructor has a complete contract.
2. Constructor composition and interactions are specified.
3. Load, Encode, Decode, rejection, and resource behavior are coherent across the whole design.
4. The source Schema/Descriptor-to-CoreSyntax IR and ProfilePlan mapping is complete.
5. Rust API, ownership, errors, boundaries, and resource contracts are implementable from the design.
6. NAS-first coverage and PFCP reuse/gap analysis are documented.
7. Cross-document terminology, equations, assumptions, and references are reconciled.
8. An overall independent review accepts the complete design.
9. The Owner explicitly authorizes the transition to implementation.

Until then, work only on design, examples, counterexamples, traceability, and review. Do not create Rust implementation slices or expand runtime code.

## 3. Select the reading scope

Read the root, docs and engineering instructions, this file, the [engineering register](../README.md) and the relevant row in [the generic register](README.md). Check the exact branch, HEAD, PR, decision and relevant CI evidence. Choose the owner and affected dependents before editing. Include the corresponding specialist instructions.

| Task | Start with | Extend the review when |
|---|---|---|
| Authoring or type notation | Language or Type System and the relevant fixture | A change affects meaning, generated presence, selectors or lowering |
| Framing, selection, admission or cost | The relevant Encoding Rules or Compilation section, the affected Semantic Contracts clauses and the matching composition row | A shared dependency, error prefix, recovery boundary or debit changes |
| Protocol evidence | The affected mapping and its exact pinned input, clause and support decision | A premise, release, input closure, finding or supported domain changes |
| Runtime or Python design | The affected runtime or repository owner and applicable abstract contract | A value, error, ownership boundary, resource cost or public observation changes |
| Evidence or publication history | The decision and original section, counterexamples and associated tables | An alternative, source or disposition is missing or inconsistent |

Follow dependencies in both directions until all affected paths are covered. Include the relevant ledger rows and tests for any semantic impact. For a cross-cutting review or proposed reopening, read the full affected contracts together, including Semantic Contracts §§1–8 and 16. For overall acceptance use the complete §13 process, including architecture, derivation, inputs, all constructors, runtime, protocol evidence, prior findings and unresolved proof obligations. Keep the stage gate unchanged.

## 4. Design scope

The design must cover all generic constructs required by the declared NAS scope and likely PFCP reuse. The inventory is not limited to the first implemented or benchmarked slice.

At minimum, reconcile these families:

- Primitive bit and byte operations;
- fixed-width and variable-width values;
- Sequence and ordered layout;
- Length and Count;
- bounded regions and nested values;
- Choice, oneof, and wire discriminators;
- Presence and conditional fields;
- condition expressions and dependency availability;
- Scope and references to current, parent, ancestor, and repeated instances;
- Repeat and termination/progress rules;
- Placement, anchors, segments, trailers, and shared-octet ownership;
- Dispatch and message/IE selection;
- delegated or opaque payloads;
- Load-time static checks and immutable execution-plan construction;
- error precedence, resource budgets, and termination.

This list is a minimum review inventory. Do not assume that naming a construct defines its semantics. A construct is designed only when its parameters, state effects, failure behavior, and composition rules are explicit.

## 5. Contract required for every constructor

For each constructor, document:

1. Background and the wire-semantic problem it solves.
2. Typed inputs and parameter constraints.
3. Source Schema representation.
4. Normalized CoreSyntax representation.
5. Load-time validation and compilation behavior.
6. Encode preconditions, output relation, and failure behavior.
7. Decode preconditions, result relation, consumed boundary, and failure behavior.
8. Presence/value effects and information preservation.
9. Cursor, region, scope, and ownership effects.
10. Length/count calculations and checked arithmetic.
11. Resource cost and termination/progress argument.
12. Parent, sibling, nested, repeated, and branch composition.
13. Unsupported forms and exact rejection stage.
14. Positive, negative, malformed, and boundary examples.
15. Acceptance criteria and traceability IDs.

Do not leave a rule as an informal phrase such as “handles nested data” or “uses the remaining bytes.” Define the exact boundary and observable behavior.



## 5.1 Canonical compilation objects and terminology

Use these terms consistently in every design change:

- **CoreSyntax Grammar:** the protocol-neutral constructor language, including typed parameters, well-formedness, and composition rules. It is not a tree or executable plan.
- **CoreSyntax IR:** the internal, protocol-neutral intermediate representation produced by deterministic, lossless Schema lowering. It retains source provenance and typed dependencies. It is not a public Load API and is not executable.
- **ProfilePlan:** the immutable executable plan returned by the single public Load operation for one Profile. It contains a DispatchTable, MessageEntry values, shared immutable nodes/subplans, metadata tables, and provenance.
- **MessageEntry:** a concrete message/IE entry inside a ProfilePlan. It is not an independently loaded Plan.
- **CallState:** per-invocation Decode/Encode state. It must never be stored in or mutate a shared ProfilePlan.

The Load pipeline is Descriptor frontend → SourceContract validation → Schema-to-CoreSyntax-IR lowering → IR-to-ProfilePlan instantiation/static checks → Loaded(ProfilePlan) or typed LoadError. Do not describe the direct output of lowering as a Plan. Do not introduce additional public Parse, Validate, or intermediate-load APIs.

V1 ProfilePlan is a finite DAG. Shared immutable subplans may have multiple parents. Arbitrary cycles and recursive Schema are rejected unless a separate recursive-reference contract is accepted. A message entry may reference a shared nested subplan; do not duplicate the same shared structure per message.

For every source item, record two independent classifications:
1. Source correctness: Verified / Defective / Unresolved.
2. Handling: Direct / Normalize / Delegate / Generic gap / Unsupported.

Do not combine Schema defect with the handling states. Generic gap is not automatic authorization to add a constructor. Unsupported describes the current Profile boundary, not protocol invalidity.

The end-to-end derivation document owns the standards-first Requirement Ledger and bidirectional traceability. Requirement extraction must not be inferred from existing Schema, Go behavior, or fixtures. Keep sender obligations separate from receiver admissible domains.

## 6. Composition is a first-class design obligation

A collection of individually plausible constructors is not yet a coherent Codec language.

Specify and review interactions, including:

- Sequence with conditional Presence;
- Choice with shared discriminators and shared octets;
- Repeat within fixed, length-bounded, and marker-bounded regions;
- Nested values inside bounded parent regions;
- Placement with Sequence, Length, trailers, and optional fields;
- forward and backward condition dependencies;
- references across repeated instances and lexical scopes;
- delegated payloads at exact handoff boundaries;
- nested failures and cursor rollback/commit behavior;
- resource exhaustion during partial traversal or output construction.

For each interaction, state whether it is supported, rejected at Load, or rejected at Encode/Decode. Explain why. Include a composition matrix and representative counterexamples.

## 7. Independent semantics

Define the following independently from Rust and Go implementation behavior:

- `LoadSpec`: which source descriptions are valid and supported, and which normalized plan they denote;
- `EncSpec`: which structured values are admissible and which wire outputs are permitted;
- `DecSpec`: which wire inputs are admissible, the decoded value, consumed boundary, and retained information;
- `RejectSpec`: invalid and unsupported cases, rejection stage, and observable error contract;
- `ResourceSpec`: budgets, accounting, progress, and termination behavior.

Encode and Decode are separate specifications. They may be asymmetric.

Distinguish absent, present-with-zero, unknown/not-yet-available, malformed, contradictory, unsupported, and resource-exhausted states. Do not collapse unknown into false or absence.

Round-trip properties are derived only on justified compatible domains. They are not the primary definition of correctness.

## 8. Rust design mapping

The Rust design must be detailed enough to guide implementation without inventing semantics during coding.

Specify:

- public Load/Decode/Encode interfaces;
- internal plan and constructor representation;
- immutable versus per-call state;
- cursor and bounded-region abstractions;
- value bridge to Protobuf dynamic messages;
- error categories and precedence;
- atomic output and failure behavior;
- resource budget interfaces;
- concurrency and thread-safety assumptions;
- source provenance and diagnostics;
- mapping from each design contract to Rust modules/types/functions, initially marked NOT_IMPLEMENTED where absent.

Do not write Rust production code during this phase.

## 9. NAS and PFCP separation

NAS is the first conformance target. PFCP is the second independent reuse test.

- Derive NAS metadata from applicable standards and reviewed Schema sources.
- Use NAS examples to expose generic semantics, not to hard-code NAS identities into the core.
- Inventory PFCP independently. Do not assume NAS-specific conditions, presence, framing, or descriptor facts transfer.
- Reuse a generic constructor contract only when its assumptions match.
- Record genuine abstraction gaps. Design a new generic construct only when composition of existing constructs cannot express the protocol behavior cleanly and unambiguously.

A new message using supported constructs requires conformance checks. It does not require a fresh proof of the generic engine.

## 10. Go reference policy

Use Go to:
- inspect current behavior;
- identify edge cases and regression cases;
- compare equivalent Decode/Encode workloads;
- run differential tests after implementation is authorized.

Do not use Go to:
- define the protocol standard;
- define EncSpec or DecSpec;
- settle ambiguous Schema semantics by majority behavior;
- justify Go-specific architecture;
- claim correctness because Rust matches Go.

Resolve disagreements using standards, independently reviewed Schema metadata, and explicit design contracts.

## 11. Document organization and language

Use the [engineering register](../README.md) for active owners, decisions and historical evidence. Keep one living English Markdown contract per topic. Follow the publication instructions for bilingual LaTeX. Keep original-language evidence, including failed alternatives.

Use short, direct sentences. Put scope, assumptions and definitions before rules. Preserve equations, examples and their limitations.

## 12. Cross-document synchronization

A semantic decision may affect several design documents. Update every affected document in the same change set.

At minimum, check:
- architecture ↔ schema contract;
- Schema contract ↔ CoreSyntax;
- CoreSyntax ↔ semantic contracts;
- semantic contracts ↔ Rust runtime;
- constructor contracts ↔ composition matrix;
- generic design ↔ NAS/PFCP roadmap;
- affected decisions ↔ evidence and publication impact;
- design requirements ↔ the traceability ledger.

Do not duplicate full contracts across documents. Assign each topic one canonical owner document and link to it from other documents.

When the implementation phase is eventually authorized, design changes must precede or accompany code changes. The implementation must refine the accepted contract. Code must not silently redefine it.

## 13. Review process and exit criteria

Work through the design in this order:

1. Confirm the complete construct inventory.
2. Complete each constructor contract.
3. Complete constructor composition and interaction matrix.
4. Complete source Schema to CoreSyntax IR and ProfilePlan mapping.
5. Complete independent Load/Encode/Decode/rejection/resource semantics.
6. Complete Rust API and runtime mapping.
7. Map the existing full NAS Schema to CoreSyntax and classify every option/rule kind and known limitation.
8. Reconcile NAS evidence and PFCP reuse/gap analysis.
9. Run cross-document consistency review.
10. Run an independent overall design review.
11. Resolve findings and repeat the overall review.

The design is not ready for implementation until every required item is either fully specified or explicitly excluded with a justified boundary, all blocking/high findings are resolved, the complete document set is consistent, and the Owner accepts the overall design.

Lean theorem completion is not required for this engineering design gate. Do not overfit the design to Lean syntax. Keep the mathematical definitions precise enough to guide implementation and permit later formalization.

## 13.1 Language V1 convergence

Treat finite expressibility, unambiguous composition, independent semantic contracts and deterministic compilation as the Language acceptance criteria. Use NAS/NEWNAS and PFCP evidence according to the approved scope. No requirement to eliminate every redundant occurrence constraint, SIZE, explicit bound, or duplicate declaration. Such authoring changes are non-blocking if a correct explicit expression already exists.

Classify new findings under the [root change rules](../../../AGENTS.md). Check the exact #10 A baseline and preserve the original evidence and exclusions. Route spelling-only changes to #34.

Use A0–A8 as defined in `../verification/formal-verification.md` and preserve existing traceability IDs. Keep A1 requirements independent of A2–A3 source semantics. Apply Semantic Contracts §§5.4–5.5 at A4 before composing with A5–A8. Do not duplicate the Schema in a protocol model.

## 14. Required status language

Use these states precisely:

- `PROPOSED`: candidate design, not accepted;
- `SPECIFIED`: contract is written but not yet accepted overall;
- `REVIEWED`: review has been performed; findings may remain;
- `ACCEPTED`: Owner accepts the design scope and contract;
- `FROZEN`: the named scope is fixed at an accepted revision. Always state the scope. Language freeze alone does not authorize implementation;
- `IMPLEMENTED`: code exists;
- `TESTED`: specified tests ran with recorded evidence;
- `PROVED`: a stated theorem was checked under recorded assumptions.

Do not use one state to imply another.


## 15. Existing NAS Schema and minimal-change discipline

The NAS source model is already present. Do not treat this project as a request to author NAS Schema again.

Use the repository-local pinned snapshots under `tests/fixtures/upstream/NAS/` and `tests/fixtures/upstream/NEWNAS/`. Inspect the actual `.proto` files, each matching `nas_options.proto`, embedded rule registries, and locally retained readiness/conformance evidence. Do not require a checkout of the source repository.

Before suggesting a Schema change:
1. Map the existing option/rule to a generic construct.
2. Check whether deterministic, lossless Load normalization is sufficient.
3. Check whether composition of existing generic constructs is sufficient.
4. Identify the exact normative protocol requirement that remains unrepresented.
5. Propose the narrowest sound correction. If normalization masks a source defect, record the defect and its migration impact. Preserve compatibility only when correct.
6. Record the compatibility, descriptor, registry, generation, and evidence impact.

Do not change the vendored Schema snapshots as a shortcut for an incomplete generic design. Do not change field numbering, option meanings, defaults, or rule payloads to match a preferred Rust implementation. Keep any justified source correction and local snapshot refresh separate from Jiesheng Codec design work, record exact provenance, and obtain explicit authorization.

The existing Schema's structural coverage must not be confused with runtime completeness. Preserve its recorded INCOMPLETE rules, SEMANTIC_ONLY external-context conditions, delegated boundaries, and rights-status caveats in the conformance matrix. A successful DescriptorSet Load is not proof of Decode/Encode correctness.


## 16. Mandatory document ownership protocol

Before any documentation change:
1. Read the repository root `AGENTS.md` and `docs/AGENTS.md`.
2. Read this file and the document register in `README.md`.
3. Identify the single canonical owner document for the topic.
4. List all dependent documents and edition baselines that may be affected.
5. If the topic has no owner, or two documents claim ownership, stop. Update the register and obtain an explicit ownership decision before drafting.

After any documentation change:
1. Update the canonical owner first.
2. Update affected engineering dependents in the same change when meaning changes.
3. Check for duplicate definitions, conflicting symbols, stale counts, stale source commits, inconsistent status labels, and broken relative links.
4. Re-read the final versions. Check publication impact without silently revising a pinned edition.
5. Report: owner document, changed files, dependents checked, publication impact, unresolved conflicts, and validations actually run.

Never create a new design document merely to avoid editing an existing owner. Never copy a technical contract into a review, index, mapping, or evidence file. Those files may summarize it briefly and link to the owner.

## 17. Directory boundaries

- The registered design owners include `docs/engineering/architecture/` and `docs/engineering/language/`. Only the latter owns semantic contracts.
- Formal proof methods and obligations belong under `docs/engineering/verification/`.
- Follow the validation register for protocol and runtime evidence.
- All human-facing documentation belongs under `docs/`.
- Project evidence remains under its engineering owner or archive. Reserve `references/` for external originals.
- Jiesheng sources belong under `examples/`. Keep pinned originals under `tests/fixtures/upstream/`.
- Do not place current normative design contracts under `references/`.
- Do not require another repository to read, build, or validate the pinned NAS and NEWNAS example inputs.

## 18. Document consistency gate

Before declaring a documentation task complete, check:
- every technical topic has one owner in the document register;
- no duplicate or obsolete moved-notice documents remain;
- status words match the actual maturity of the content;
- constructor names and typed parameters match the CoreSyntax owner;
- symbols, units, bit/octet coordinates, and boundary conventions agree;
- Load, Encode, Decode, rejection, and resource semantics agree;
- Schema baseline commit, schema version, and registry generation are explicit;
- local links resolve within this repository;
- external links are used only for provenance or standards that cannot be copied;
- engineering changes identify publication impact and each revised publication is technically equivalent in both languages.

This checklist is a required gate. Passing the checklist does not itself mean the design is accepted or frozen.
