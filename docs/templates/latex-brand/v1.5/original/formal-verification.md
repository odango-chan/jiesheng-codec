> **Scope:** Proof plan only. The normative mathematical meanings of CoreSyntax, constructors, state transitions, composition, rejection, resources, EncSpec and DecSpec are owned by [semantic-contracts.md](../../design/schema/semantic-contracts.md). This document defines proof goals, assumptions, dependencies, evidence requirements, and acceptance criteria. Its summaries do not create a second semantic definition.

# Formal Model and Proof Obligations

**Status:** design baseline, pending review  
**Date:** 2026-12-30  
**Optional future proof assistant:** Lean 4 (not a current engineering gate)  
**Implementation target:** Rust

## 1. Objective

Prove generic Codec semantics once, then show that source descriptors are faithfully represented by normalized plans, supported constructs implement independent semantics, composition preserves properties, Rust refines the model, and NAS/PFCP descriptors satisfy generic and protocol-specific conformance obligations.

Go is a reference and differential-test target only. It is not the formal specification and does not define Lean semantics.

## 2. Independent specifications

Fix the following notation for the [semantic contracts](../../design/schema/semantic-contracts.md) and [Rust runtime design](../../design/generic-codec/rust-runtime.md).

- P fixes the language and Profile versions, supported constructors, value domains, call rules and charging rules. Q is the budget for one call.
- S is the source DescriptorSet with typed options and protocol metadata. I is the lowered CoreSyntax IR. D is the immutable ProfilePlan instantiated from I.
- x is a structured value and b is a bounded wire sequence. k is the exact end position in the declared unit. r denotes information to retain or report.
- c denotes internal facts derived from the source, plan, current input and progress. The V1 caller supplies no protocol Context. The base Codec retains SEMANTIC_ONLY metadata without evaluating it.

**EncSpec(P,S,c,x,b)** permits sending x as b. **DecSpec(P,S,c,b,x,k,r)** permits receiving b as x with end position k and retained or reported information r.

Derive each relation from the Schema and protocol semantics independently of Rust and Go. Neither implementation control flow nor observed output defines the expected result. A receive rule may permit a representation that the sender cannot generate. Q bounds execution and the completeness claim.

## 3. Proof obligations T0–T8

| Obligation | Required conclusion |
|---|---|
| T0 — Load fidelity and completeness | Every well-formed supported source must yield I and then D. Each stage preserves semantics and required metadata. |
| T1 — Well-formedness and rejection | Invalid references, ambiguous boundaries, contradictory layouts, and unsupported required semantics are rejected at the specified point. |
| T2 — Primitive reads/writes | Bit/byte operations have correct endian/bit-order interpretation, checked bounds, non-overlapping write preservation, and explicit cursor movement. |
| T3 — Layout composition | Sequence, choice, shared bits, repeated and nested layouts preserve regions, order, scope, boundaries, and progress. |
| T4 — Rule interpretation | Conditions, presence, references, lengths, counts, and consistency rules follow independent contracts; unknown facts fail closed. |
| T5 — Decode correctness and completeness | Every successful Decode satisfies DecSpec; every input required to be accepted within budget is accepted; required-invalid inputs are rejected. |
| T6 — Encode correctness and completeness | Every successful Encode satisfies EncSpec; every admissible value with a permitted representation is encoded within budget; prohibited values are rejected. |
| T7 — Conditional round-trip and canonicalization | Prove only round-trip properties justified by send/receive domain compatibility; define canonicalization independently where byte identity is not guaranteed. |
| T8 — Rust refinement, safety, and termination | Every Rust entry point and reachable branch corresponds to the model; all paths terminate within the stated resource contract and remain memory/bounds safe. |

Discharge T0 in two steps. For SourceContract(S) → I, prove faithful lowering and IR well-formedness. For I → D, prove valid Profile and message bindings and a valid static plan. Both steps preserve the independent send and receive relations. T1 requires explicit rejection at the specified stage when a required option is lost or a binding is ambiguous. No partial plan may be published.

The obligations link the source contract, model and Rust execution. Record their dependencies.

## 4. Correctness is not only round-trip

Separate Decode soundness, Decode completeness, Encode soundness, Encode completeness, conditional round-trip, canonicalization, safety, and termination.

Do not claim Encode(Decode(b)) = b for non-unique encodings or where receive-side skipping loses information. Do not claim Decode(Encode(x)) = x without defining value normalization and presence/default semantics.

For each input u and direction, define the set A(u) of permitted successful observations and the set E(u) of permitted failures independently. Must-succeed inputs cannot be rejected because the current implementation fails; must-reject inputs cannot be accepted. Observations include contract-visible values/bytes, consumption boundary, retained information, error category, and permitted side effects.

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

For an operation input u, distinguish source meaning, IR meaning, plan meaning and Rust observations RunRust(D,u). T0 covers both Load steps. T1 covers rejection. T2–T7 establish model properties. T8 requires Rust refinement, safety and termination.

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

Issues #5–#10 track engineering design. Derive obligations and counterexamples during design. Section 16 distinguishes this work from formal proof development and production implementation.

No Rust implementation is formally verified until T8 is discharged for the declared supported scope.

## 11. Dedicated audit and working instructions

Proof planning and proof-specific instructions are maintained under `docs/verification/formal/`. The migrated theorem inventories, traceability ledger, reviews, and historical proposals are maintained in this directory's `inventories/`, `traceability/`, `reviews/`, and `history/` subdirectories:

- [Formal proof instructions](AGENTS.md) define the scope and evidence rules for this proof-plan area.
- [Generic design instructions](../../design/generic-codec/AGENTS.md) define the engineering semantic-owner hierarchy and the project-wide implementation gate.
- [AUDIT-2026-12-28.md](reviews/AUDIT-2026-12-28.md) records the dedicated review of the current design and NAS proof baseline.
- The [traceability ledger](traceability/TRACEABILITY.md) records T0–T8, provisional F01–F08 mappings, abstract evidence, missing Rust implementations and audit closure criteria.

The 2026-12-28 audit decision is **NOT READY FOR FORMAL-DESIGN FREEZE — MAJOR CHANGES REQUIRED**. The key blocker is that the consolidated `CodecModel.lean` remains a type/contract skeleton: important semantics, support predicates, costs, and Rust refinement relations are placeholders. Existing kernel-checked Lean theorems remain valid evidence for their stated abstract models, but they do not close the whole Codec proof.

The audit also identifies the missing source DescriptorSet → normalized-plan preservation proof, insufficient value-domain typing, missing rejection/resource contracts, incomplete constructor semantics, and the missing T0–T8 ↔ F01–F08 crosswalk. These are design/proof gaps, not failures of the existing Lean CI.

No proof source or runtime implementation is changed by this audit.


## 12. Synchronizing design, Schema, proofs, Rust, and tests

For each stable requirement or constructor ID, use one [traceability row](traceability/TRACEABILITY.md). Link the protocol version and clause, DescriptorSet option, design section, CoreSyntax constructor, independent Load, Encode, Decode, rejection and resource contracts, Lean claims and assumptions, Rust module and function, and test IDs.

After a proposal and a compatibility decision, iterate on the [Language, semantics, Rust design and proof obligations](../../design/schema/language-implementation-proof.md) together. Derive preconditions, postconditions and invariants from representations, ownership, transitions, errors and resource limits. Feed counterexamples back into all affected designs.

For example, a slice can extend past its parent region. A valid slice index alone cannot justify a read. Record the parent end, the check before access, the failure cursor and a truncated test case under the same ID.

Apply §16 before implementation. Then test the authorized change, run CI on the exact commit, review all artifacts and update the ledger. If Lean is used, synchronize the independent model and affected obligations. Unrelated Lean work does not block an authorized change.

If artifacts disagree, stop and classify the discrepancy. Resolve it against the applicable standard and accepted Schema contract. Update all affected artifacts. Passing tests or matching Go cannot settle a conflict. A refactor must preserve observations.

Follow [the synchronization rules](../../design/generic-codec/AGENTS.md) §12 for authority, ownership, compatibility and PR checks. The ledger extends the theorem register. Its T0–T8 baseline records provisional F01–F08 links, scoped evidence, NOT_IMPLEMENTED Rust mappings and closure criteria. A link alone establishes no proof.

## 13. Historical Core model proposal (superseded)

The archived [Core Model proposal](history/core-model-design-2026-12-28.md) is retained for history only. The current normative typed-domain and independent-semantics design is [semantic-contracts.md](../../design/schema/semantic-contracts.md). This proof-plan document must be reconciled against that current owner, not the archived proposal.

This is a review proposal, not frozen Lean semantics. The reconciled legacy proof crosswalk is maintained in [formal-verification/TRACEABILITY.md](traceability/TRACEABILITY.md); the F01–F08 assets are reusable only within their explicitly proved abstract domains.


## 14. Exact Lean inventory and second-pass review

- [LEAN-THEOREM-INVENTORY.md](inventories/LEAN-THEOREM-INVENTORY.md) records all 375 theorem declarations in 88 modules at the exact NAS consolidated commit, compares them with the 357-entry explicit axiom-audit list, and identifies the 18 omissions.
- [REVIEW-2026-12-28.md](reviews/REVIEW-2026-12-28.md) records the second-pass findings on byte-domain soundness, generic/protocol dependency direction, descriptor-to-Load evidence, CoreSyntax closure, generic no-per-message theorem scope, Rust refinement method and audit coverage.

The review is author-side, not an independent third-party review. The CoreSyntax design remains CHANGES REQUIRED.


## 15. Link to the normative mathematical semantic contracts

The normative mathematical definitions are owned by [semantic-contracts.md](../../design/schema/semantic-contracts.md). This document derives proof obligations from those definitions; it does not reproduce their domains, constructor rules, or operational semantics. Any semantic change must trigger an explicit impact review of the affected T0–T8 obligations and assumptions.


## 16. Proof and implementation-design boundary

This proof plan grants no implementation authority. Follow the [generic design index](../../design/generic-codec/README.md), repository instructions and the Owner’s explicit decisions.

**Design.** Develop the Language, independent semantics, Rust design and feature-level obligations in parallel under shared IDs. Neither code nor a proof model may silently settle a specification ambiguity.

**Formal proof.** Formal proof development normally follows Owner acceptance of the complete design. Earlier bounded assurance experiments need separate explicit approval and the label **PROTOTYPE — NOT CONTRACT**. Experimental behavior cannot define the contract. Reuse Lean evidence only after matching its assumptions and domain to the accepted semantics.

**Production.** Even a small production slice requires reconciliation of the complete generic design, independent review, explicit Owner acceptance and explicit authorization to implement. Lean completion is optional for design acceptance. Acceptance alone proves neither T0–T8 nor Rust refinement.
