> **Scope:** Proof plan only. The normative mathematical meanings of CoreSyntax, constructors, state transitions, composition, rejection, resources, EncSpec and DecSpec are owned by [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md). This document defines proof goals, assumptions, dependencies, evidence requirements, and acceptance criteria. Its summaries do not create a second semantic definition.

# Formal Model and Proof Obligations

**Status:** design baseline, pending review  
**Date:** 2026-12-28  
**Optional future proof assistant:** Lean 4 (not a current engineering gate)  
**Implementation target:** Rust

## 1. Objective

Prove generic Codec semantics once, then show that source descriptors are faithfully represented by normalized plans, supported constructs implement independent semantics, composition preserves properties, Rust refines the model, and NAS/PFCP descriptors satisfy generic and protocol-specific conformance obligations.

Go is a reference and differential-test target only. It is not the formal specification and does not define Lean semantics.

<a id="assurance-layers"></a>
### 1.1 Assurance layers and dependency boundaries

The object of each claim is explicit. These are proof-dependency layers, not a rigid serial schedule for design work.

| Layer | Claim and required evidence | Existing obligations |
|---|---|---|
| A1 Language adequacy | For an independently defined requirement domain, exhibit lawful expressions with the required semantics. Prove generic well-formed composition, progress, and independent abstract Encode/Decode contracts. NAS witnesses do not prove unrestricted protocol coverage. | T1–T7 abstract model claims; additional coverage obligations |
| A2 Profile conformance | Compare a specific Schema/Profile with an independent protocol model, per direction and support domain. Account for invalid inputs, recovery, procedure exclusions, and external delegates. | Instance obligations in §9; dependencies on A1 |
| A3 Compilation correctness | Show source/Descriptor ingestion, lowering to IR, instantiation to Plan and optimizations preserve the selected contract. Separate intentional Profile corrections from preservation. Preserve rejection, diagnostics and logical costs where required. | T0, static components of T1, preservation obligations using T2–T7 |
| A4 Implementation refinement | Relate actual Rust source and state transitions to accepted plan and operation semantics. Bind exact source, build assumptions and trusted boundaries, including Python/FFI. | T8, concrete realization of T0–T7 |

End-to-end correctness is derived by composing compatible A1–A4 results, not by creating a competing theorem series. Soundness and completeness are separate. Where a delegate or procedure is outside scope, state the assumption and limit the claim. A changed language, Profile, compiler or implementation invalidates its dependent claims, not automatically all other layers.

Keep T0–T8, F01–F08 and existing feature-level IDs. Assign primary layer, dependencies, exact artifact and version, scope, assumptions, observables and evidence type in the existing ledger. A cross-layer obligation may have separate subclaims. A test, corpus replay, bounded enumeration, model proof, and implementation refinement proof are distinct. No migration of an ID changes its proof status.

Design closure requires precise obligations and explicit in-scope blockers, not mechanized proof completion or the shortest possible Schema. Authoring-only simplifications are non-blocking. If adopted, their preservation obligations belong to A3. Do not use the number of eliminated declarations or newly added proof obligations as a correctness measure. Formal obligation discovery remains concurrent with design; proof execution and production implementation retain the existing authorization boundaries.

## 2. Independent specifications

Let P be a fixed language/Profile version, supported constructor set, value domain, call contract, and resource budget; S a source DescriptorSet plus typed custom options and protocol metadata; I the CoreSyntax IR produced by lossless lowering; D the instantiated ProfilePlan; x a structured value; b wire bytes; c explicit per-call context.

- **EncSpec(P,S,c,x,b):** the protocol description permits sending value x as bytes b.
- **DecSpec(P,S,c,b,x,k,r):** the protocol description permits receiving bytes b as value x, consuming exactly k units and retaining r as required.

These relations are defined from the reviewed Schema language and protocol semantics. They do not call Rust/Go functions, copy implementation control flow, or use implementation output as expected answers. Encode and Decode are independent and need not be inverses over all inputs.

## 3. Proof obligations T0–T8

| Obligation | Required conclusion |
|---|---|
| T0 — Load fidelity and completeness | Every well-formed supported SourceContract lowers to I and instantiates to D; both stages preserve source semantics and required metadata, or reject explicitly. |
| T1 — Well-formedness and rejection | Invalid references, ambiguous boundaries, contradictory layouts, and unsupported required semantics are rejected at the specified point. |
| T2 — Primitive reads/writes | Bit/byte operations have correct endian/bit-order interpretation, checked bounds, non-overlapping write preservation, and explicit cursor movement. |
| T3 — Layout composition | Sequence, choice, shared bits, repeated and nested layouts preserve regions, order, scope, boundaries, and progress. |
| T4 — Rule interpretation | Conditions, presence, references, lengths, counts, and consistency rules follow independent contracts; unknown facts fail closed. |
| T5 — Decode correctness and completeness | Every successful Decode satisfies DecSpec; every input required to be accepted within budget is accepted; required-invalid inputs are rejected. |
| T6 — Encode correctness and completeness | Every successful Encode satisfies EncSpec; every admissible value with a permitted representation is encoded within budget; prohibited values are rejected. |
| T7 — Conditional round-trip and canonicalization | Prove only round-trip properties justified by send/receive domain compatibility; define canonicalization independently where byte identity is not guaranteed. |
| T8 — Rust refinement, safety, and termination | Every Rust entry point and reachable branch corresponds to the model; all paths terminate within the stated resource contract and remain memory/bounds safe. |

The Load proof boundary is explicit: SourceContract(S) is lowered to I, then instantiated as D = ProfilePlan. Prove lowering fidelity and well-formedness separately from Profile/message binding and static-plan validity. EncSpec/DecSpec remain independent semantic relations; the executable plan must preserve the source relation through both Load stages.

These obligations form one dependency graph from source contract to model semantics to Rust execution, not unrelated module checklists.

## 4. Correctness is not only round-trip

Separate Decode soundness, Decode completeness, Encode soundness, Encode completeness, conditional round-trip, canonicalization, safety, and termination.

Do not claim Encode(Decode(b)) = b for non-unique encodings or where receive-side skipping loses information. Do not claim Decode(Encode(x)) = x without defining value normalization and presence/default semantics.

For each input and direction, independently define A(u), permitted successful observations, and E(u), permitted failures. Must-succeed inputs cannot be rejected because the current implementation fails; must-reject inputs cannot be accepted. Observations include contract-visible values/bytes, consumption boundary, retained information, error category, and permitted side effects.

Resource budgets are contract inputs, not post-hoc descriptions. Specify input/output size, nesting depth, repeated count, and intermediate allocation limits.

## 5. Construct-level proof strategy

Prove each generic constructor and its composition rule:
1. fixed bit/octet fields;
2. bounded variable-length fields;
3. ordered sequence;
4. shared-octet/disjoint bit regions;
5. discriminator/oneof;
6. condition/presence;
7. length/count derivation;
8. repeated elements;
9. nested layouts/lexical scope;
10. Placement/anchor segments;
11. message dispatch;
12. bounded delegated payload.

Each proof states preconditions, success relation, cursor/region effect, value-environment effect, failure behavior, progress/resource measure, Encode theorem, Decode theorem, composition theorem, and unsupported cases.

A theorem about abstract list append is reusable only after the concrete plan constructor and Rust execution path are connected to that abstraction.

## 6. Composition and induction

Use structural induction over the normalized plan and explicit decreasing measures for recursion/repetition. Where Layout and Rule evaluation mutually depend, use a lexicographic measure such as remaining plan depth and remaining finite work.

Prove that predecessor outputs satisfy successor preconditions; the successor starts at the exact predecessor boundary; regions do not corrupt other owners; parent boundary/scope are restored; every branch progresses, terminates, or returns a permitted error.

Forward references require specified pre-read, shadow-value, or deferred-check semantics. Otherwise T1 rejects the plan.

## 7. Source-to-plan and Rust refinement

The chain has three independently defined layers:
1. source semantics ⟦S⟧src;
2. normalized-plan semantics ⟦D⟧plan;
3. Rust observations RunRust(D,u).

T0 establishes source-to-plan preservation. T2–T7 establish generic model properties. T8 establishes Rust simulation/refinement and safe termination.

Identify trusted components explicitly, including Protobuf DescriptorSet parsing and Lean/Rust interchange if outside the proved core. Do not silently assume generated Protobuf code preserves custom options.

## 8. Reuse existing Lean work

Existing Lean modules and theorem PRs are proof assets, not a completed top-level proof:
- bit/byte, fixed-width field, shared-buffer, length-prefix, and sequence-append lemmas may be reusable;
- PR #150 sequential Core append results are candidate composition lemmas;
- CodecModel.lean in PR #151/#152 is a contract/type skeleton, not a discharged semantic model;
- abstract lemmas must be mapped to normalized constructors and Rust execution sites before counting toward T0–T8.

Maintain a theorem ledger: theorem, exact source commit, assumptions, construct, T0–T8 target, used-by theorem, Rust function, tests, status, and counterexamples. Optimize for closing the dependency graph, not theorem count.

## 9. Protocol instance obligations

For each NAS/PFCP descriptor, independently map standard clauses to metadata, establish well-formedness/support, show required paths are represented, and verify legal/illegal examples. Corpus replay and field assertions are conformance evidence, not substitutes for proofs.

A new message using existing constructors does not require reproving the engine. A new constructor or changed constructor semantics does.

## 10. Current status and next formal gate

Useful local Lean proofs exist, but the generic top-level model, complete constructor semantics, source-to-plan theorem, and Rust refinement are not closed. PR #152 is a consolidation Draft and explicitly marks CodecModel.lean as a skeleton.

Engineering-design closure is tracked separately in GitHub Issues #5–#10. This proof-plan document does not own or duplicate that task sequence. Formal proof development is deferred until the Owner accepts the complete engineering design, unless the Owner separately authorizes a bounded assurance experiment. Lean remains optional and is not an engineering-design acceptance gate.

No Rust implementation is formally verified until T8 is discharged for the declared supported scope.

## 11. Dedicated audit and working instructions

Proof planning and proof-specific instructions are maintained under `docs/verification/formal/`. The migrated theorem inventories, traceability ledger, reviews, and historical proposals are maintained in this directory's `inventories/`, `traceability/`, `reviews/`, and `history/` subdirectories:

- [Formal proof instructions](AGENTS.md) define the scope and evidence rules for this proof-plan area.
- [Generic design instructions](../../design/generic-codec/AGENTS.md) define the engineering semantic-owner hierarchy and the project-wide implementation gate.
- [AUDIT-2026-12-28.md](reviews/AUDIT-2026-12-28.md) records the dedicated review of the current design and NAS proof baseline.

The 2026-12-28 audit decision is **NOT READY FOR FORMAL-DESIGN FREEZE — MAJOR CHANGES REQUIRED**. The key blocker is that the consolidated `CodecModel.lean` remains a type/contract skeleton: important semantics, support predicates, costs, and Rust refinement relations are placeholders. Existing kernel-checked Lean theorems remain valid evidence for their stated abstract models, but they do not close the whole Codec proof.

The audit also identifies the missing source DescriptorSet → normalized-plan preservation proof, insufficient value-domain typing, missing rejection/resource contracts, incomplete constructor semantics, and the missing T0–T8 ↔ F01–F08 crosswalk. These are design/proof gaps, not failures of the existing Lean CI.

No proof source or runtime implementation is changed by this audit.


## 12. Synchronizing design, Schema, proofs, Rust, and tests

Formal correctness depends on all artifacts describing the same contract. For each stable requirement/constructor ID, maintain one traceability row linking protocol clause/version, source DescriptorSet option, design-document section, CoreSyntax constructor, independent Load/Enc/Dec/Reject/Resource semantics, Lean theorem and assumptions, Rust module/function, and test IDs.

Semantic changes follow an iterative, concurrent design loop: proposal and compatibility decision → Language contract + independent mathematical semantics + Rust implementation design → derived proof obligations and counterexamples → implementation slice (only after its applicable engineering gate) → tests and exact-head CI → cross-artifact review and ledger update. Rust implementation design is not deferred until formalization is complete; it proceeds alongside Language and semantic design. Each proposed Rust representation, state transition, ownership rule, error path and resource bound can generate new mathematical obligations. Formalization can in turn expose ambiguity and send both designs back for revision. If/when Lean is used, update its independent model and obligations without making unrelated Lean work a prerequisite for a bounded Rust slice. An explicitly authorized experiment may precede the design only when clearly marked PROTOTYPE — NOT CONTRACT; experimental behavior must not become an accepted semantic oracle.

A successful test or Rust/Go match cannot resolve a disagreement in the specification. If docs, Schema, Lean, Rust, or tests disagree, stop and classify the drift; resolve it against the protocol standard and accepted Schema contract, then update every affected artifact. Code-only refactors must show that observable behavior is unchanged.

The required PR checklist, authority order, compatibility rules, and artifact ownership map are defined in [AGENTS.md](../../design/generic-codec/AGENTS.md) §12. The traceability ledger is an extension of the theorem ledger, not a second tracker.


The initial cross-artifact ledger is maintained in [formal-verification/TRACEABILITY.md](traceability/TRACEABILITY.md). It records the T0–T8 baseline, provisional F01–F08 crosswalk, existing abstract proof evidence, explicit NOT_IMPLEMENTED Rust mappings, and audit-finding closure conditions. The F-unit mapping is provisional and must not be presented as proof completion.


## 13. Historical Core model proposal (superseded)

The archived [Core Model proposal](history/core-model-design-2026-12-28.md) is retained for history only. The current normative typed-domain and independent-semantics design is [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md). This proof-plan document must be reconciled against that current owner, not the archived proposal.

This is a review proposal, not frozen Lean semantics. The reconciled legacy proof crosswalk is maintained in [formal-verification/TRACEABILITY.md](traceability/TRACEABILITY.md); the F01–F08 assets are reusable only within their explicitly proved abstract domains.


## 14. Exact Lean inventory and second-pass review

- [LEAN-THEOREM-INVENTORY.md](inventories/LEAN-THEOREM-INVENTORY.md) records all 375 theorem declarations in 88 modules at the exact NAS consolidated commit, compares them with the 357-entry explicit axiom-audit list, and identifies the 18 omissions.
- [REVIEW-2026-12-28.md](reviews/REVIEW-2026-12-28.md) records the second-pass findings on byte-domain soundness, generic/protocol dependency direction, descriptor-to-Load evidence, CoreSyntax closure, generic no-per-message theorem scope, Rust refinement method and audit coverage.

The review is author-side, not an independent third-party review. The CoreSyntax design remains CHANGES REQUIRED.


## 15. Link to the normative mathematical semantic contracts

The normative mathematical definitions are owned by [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md). This document derives proof obligations from those definitions; it does not reproduce their domains, constructor rules, or operational semantics. Any semantic change must trigger an explicit impact review of the affected T0–T8 obligations and assumptions.


## 16. Proof and implementation-design boundary

This file is a proof plan, not an engineering task list or production implementation authorization. Engineering-design completion and acceptance are governed by [the generic design index](../../design/generic-codec/README.md), the repository Agent instructions, and the Owner's explicit decision.

Rust implementation design and feature-level formalization proceed alongside Language and mathematical semantic design. They share the same stable requirement IDs and traceability ledger. Rust design is expected to expose concrete representations, ownership, state transitions, errors and resource behavior; each creates claims to formalize. Formal analysis is expected to challenge those claims with preconditions, postconditions, invariants and counterexamples. Neither view may silently resolve an ambiguity in the other.

This concurrent design work does not authorize production implementation. A bounded Rust implementation slice still requires the applicable engineering design gate and explicit Owner authorization. Existing Lean artifacts remain historical or scoped evidence until their assumptions and domains are shown to match the accepted semantic contracts.

Lean completion is not required to accept engineering design. Conversely, design acceptance does not imply that any T0–T8 theorem has been proved or that Rust refines the model.
