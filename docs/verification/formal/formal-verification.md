> **Scope:** Proof plan only. The normative mathematical meanings of CoreSyntax, constructors, state transitions, composition, rejection, resources, EncSpec and DecSpec are owned by [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md). This document defines proof goals, assumptions, dependencies, evidence requirements, and acceptance criteria. Its summaries do not create a second semantic definition.

# Formal Model and Proof Obligations

**Status:** design baseline, pending review  
**Date:** 2026-12-28  
**Optional future proof assistant:** Lean 4 (not a current engineering gate)  
**Implementation target:** Rust

## 1. Objective

Prove generic Codec semantics once, then show that source descriptors are faithfully represented by normalized plans, supported constructs implement independent semantics, composition preserves properties, Rust refines the model, and NAS/PFCP descriptors satisfy generic and protocol-specific conformance obligations.

Go is a reference and differential-test target only. It is not the formal specification and does not define Lean semantics.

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

## Entry inference and occurrence refinement (NI-P1–P6)

PROPOSED. The contract owner is [language](../../design/schema/language-design.md) and [semantics](../../design/schema/semantic-contracts.md). The [NAS evidence ledger](../../validation/nas/nas-schema-mapping.md#m-n-audit) is finite test evidence only.

- NI-P1 (T0): deterministic, finite entry closure from a well-formed typed occurrence graph; reject ambiguous roots, carrier links and unresolved dependencies.
- NI-P2 (T0–T3): effective call equivalence under removal of redundant declarations, including role, bound, cursor return, condition/choice selection and provenance. A syntactic omission is not a deletion of the child.
- NI-P3 (T2–T6): independent Encode and Decode relations for zero, fixed, measured and repeated children. Exact regions do not steal a sibling or fabricate an empty-list element.
- NI-P4 (T5–T8): direction-sensitive sender range and receiver projection, local skip, malformed boundaries, deterministic errors and canonicalization; distinguish exact and semantic equality.
- NI-P5 (T7–T8): maintain region budget, progress, atomic failure and resource equivalence across shared and inlined plans.
- NI-P6 (adapter): preserve public class/field identity, presence and CHOICE; check generated declarations and actual definition targets independently of wire equivalence.

For each obligation record assumptions, supported domain, counterexamples and evidence. Test 0/1/2/8/9 entries, nested truncation and following siblings, opposite directions, and fixed-width children adjacent to variable bounded regions. Use independent versioned standard requirements; the historical Go engine is not the oracle. The 416 observed differences are partitioned in the ledger and do not prove policy correctness. No mechanized proof or Rust refinement result is claimed.

## Single-owner and directional refinement (NI-P7–P9)

PROPOSED. Extends NI-P1–P6 without redefining the [semantic contract](../../design/schema/semantic-contracts.md).

- NI-P7 (T0–T3): for a well-formed source with a unique typed fixed boundary, replacing a duplicate extent by derivation preserves the normalized consumption and provenance. Test missing, conflicting, changed and non-fixed bounds. The old layout must not be an input to the derivation.
- NI-P8 (T5, T6, T8): prove sender and structural receiver refinements separately against their respective domains. A sender exclusion alone cannot prove receiver rejection. Preserve structural evidence for procedure-level processing. Reserved value, spare normalization, illegal count, and incomplete field are distinct cases.
- NI-P9 (T1, T3, T7, T8): for each observable mismatch, check structural outcome, value/presence, region end, normalized/raw relation, rejection phase/code/offset, budget consumption and failure atomicity independently. A count contradiction can justify invalidity without proving error priority. Test co-invalid cases, following siblings, exact and short budgets, and omitted versus explicitly zero carriers.

The [416-row ledger](../../validation/nas/n-o-policy-adjudication.csv) provides finite witnesses and unresolved conditions. It does not prove receiver procedure conformance, diagnostic equivalence, total domain equality or implementation refinement. A successful CI is necessary evidence for this POC but not proof completion.

### NI-P10 (T3, T5–T8) · Optional occurrence recovery

Fix a direction, occurrence and a finite parent. Suppose a validated envelope splits the input into prefix u, optional span x and suffix v. Assume adequate budget, no higher-priority fault and an applicable recovery rule. If x has an eligible syntax fault, prove that projection omits precisely x. Preserve the reason, original span and occurrence for later procedure checks. Compare continuation with decoding v at its original offset, with the same residual budget. Count x once. Prove no read or write outside the authorized region. A missing end, an unsupported rule, an exhausted budget or a mandatory occurrence must not use this lemma.

Test the [NAS witness](../../validation/nas/nas-schema-mapping.md#n-o-audit) with a following IE, an outer cut and co-invalid values. Distinguish physical byte equality, projected value equality and procedure equivalence. The finite harness re-parses a projected buffer. It establishes neither original cursor and budget preservation nor a general implementation theorem. These obligations remain open.

### NI-P11 and NI-P12 · Typed ownership and phase (PROPOSED)

NI-P11 (T0–T4, T6). Assume unique local references and a finite parent. Prove that a single measurement relation replaces both a scalar override and a suppressed source binding. Show that Decode consumes the measured child exactly, preserves following spans and fails atomically on overrun. Show independently that Encode measures the selected branch, checks representability and rejects conflicting input. Vary the number of bytes per character and the fixed-size alternative. A changed length can describe another valid message. Rejection of selected mutations is only finite evidence.

NI-P12 (T1–T8). For disjoint classes, prove monotone phase, positive progress, unique directional width and suffix preservation by induction on remaining parent bytes. Split unsupported, reserved, unclassified and malformed cases. Test crossing a phase in reverse, equal widths across distinct phases, an incomplete length and a value exceeding its parent. Compare transmit admissibility separately from receive projection. Prove budget and error refinement for each lowering before transferring results to a runtime. The [P experiment](../../validation/nas/nas-schema-mapping.md#o-p-audit) checks selected observables. Both theorems remain open.

<a id="recovery-q"></a>

### NI-P13–15 · Bounded recovery (PROPOSED, open)

Use the [contract](../../design/schema/semantic-contracts.md) and [lowering](../../design/schema/compilation-design.md). Assume admitted plans, finite limits, checked arithmetic, a deterministic direction and an authorized recovery scope. The [NAS trials](../../validation/nas/nas-schema-mapping.md#p-q-audit) instantiate the hypotheses. Their field decisions require independent clause review.

* NI-P13 (T1–T6). Induct over the remaining parent extent. Prove that recovery advances exactly to the certified end. The residual slice must alias the same input at that offset. Preserve the enclosing phase, duplicate state, pending earlier siblings and raw evidence. Compare the following sibling with a fresh control under the same residual environment and limits. Refute a rule that consumes the next tag as a missing value.
* NI-P14 (T2–T8). Relate each reference operation to its lowering. Couple pre-charge, inspected prefix, primary code, bit anchor, frontier and secondary evidence. A failed charge precedes an unread contradiction. A known impossible span precedes child entry. Prove additive cumulative usage and live-set and depth maxima at each prefix. A fused implementation must simulate the same first failing prefix, including exact limits and ties.
* NI-P15 (T3–T8). Decode publishes either one complete view and final cursor or no value and no cursor. Encode independently validates its input and publishes an entire buffer or none. Prove rollback under a fault after each provisional write, recovery or sibling. Release local reservations and retain consumed work and peaks. A retry with a fresh budget must agree with an isolated call. Separate semantic projection from verbatim reproduction.

Still required are a proof for arbitrary nesting, every limit combination, delegates, carrier presence and production allocation ownership. The finite tests omit procedure outcomes and cannot close these obligations.

<a id="reception-r"></a>

### NI-P16–19 · Ordered reception and effects (PROPOSED, open)

Assume a finite admitted plan, deterministic direction, disjoint bounded frames, a selected receive policy, exact arithmetic within checked limits and delegates that report observable effects. Use the [semantic contract](../../design/schema/semantic-contracts.md#ordered-reception). Keep protocol hypotheses in the [case ledger](../../validation/nas/q-r-procedure.csv).

* NI-P16 (T1–T6). Fix bytes, plan and limits. Vary session history, capacity and response policy. Prove identical public observations, projections, diagnostics and costs. Show that different upper-layer results can follow. Disprove any consumer that infers observed list members solely from a contradictory count.
* NI-P17 (T2–T7). Induct on list prefixes. Maintain the original snapshot, provisional state and queued effects. Distinguish tests of original, current and final values. On rejection discard tentative changes in the specified scope. A committed corrective action cannot execute before its prescribed phase. Cross-list constraints need a separate dependency argument. A global sort by identifier would fail the order witness.
* NI-P18 (T2–T8). Induct on nesting and remaining bytes. At each step prove a unique namespace, physical ordinal, safe end and positive progress. Preserve earlier diagnostic evidence when selecting a higher-priority disposition. Prove that recovered suffixes are reachable only with an authorized scope. A short final fragment inside a verified parent and a physically short parent require different derivations.
* NI-P19 (T2–T8). Use the same induction for Decode and Encode separately. For a leaf, check the reservation and ownership transfer. At a call, subtract cumulative usage, current live bytes and active depth from their respective limits. Apply the child hypothesis to the residual limits. Lift its peaks by the live baseline and depth. Merge its retained ownership before the next sibling. At failure substitute the executed prefix, unwind and prove equality of the first failed charge and absence of publication. This argument extends to any finite height if each child decreases the well-founded measure. A resource cap alone does not prove progress of zero-width loops.

The [R tests](../../validation/nas/nas-schema-mapping.md#q-r-audit) provide counterexample searches. Guarded outcomes assume the diagnosis. Runtime allocator identity, evidence storage, all delegate contracts, state-machine reachability and the general induction remain unproved.

<a id="length-s"></a>
### S · Size refinement (proposed, open)

Assume a finite selected layout, unique framing, progress, faithful scalar mappings, checked arithmetic and stated delegate contracts. Use the [inference rules](../../design/schema/compilation-design.md#bound-inference). Interpret lengths mathematically before narrowing. The proof parameter includes the chosen profile and direction.

* NI-P20. Prove coverage by induction on the abstract type. Lift primitive sizes to disjoint bit spans. Combine feasible products, union alternatives and iterate the count relation. Bound all attainable sizes. Claim an exact endpoint only with a witness. For a closed product prove that the reconstructed partition has no omissions, overlaps or extensions.
* NI-P21. For Encode, prove that each selected determinant represents the specified measure. Reserve the enclosing suffix and account for shared bits once. Compare output, first error, charges and publication with the explicit plan. Include capacity plus one, a gap in a union and a nested value that fits alone but exceeds its parent.
* NI-P22. For Decode, induct on bounded reads. Preserve prefix width, declared end, cursor, evidence, first failing charge and recovery scope. Distinguish a short indicator, a short outer body and an invalid child of a complete parent. Prove identical ordered values or identical failure with no partial publication.
* NI-P23. Split constraint erasure from profile substitution. Require observational equality under fixed framing and fixed receive policy. For changed framing partition the input into both-success, both-fail and each one-sided domain. One differing diagnostic refutes strong equivalence. A one-way adjacency implication requires a separate witness with the second component alone.

The [NAS audit](../../validation/nas/nas-schema-mapping.md#s-length-audit) exercises finite instances. It does not settle conflicting normative sources, delegate validity or unbounded refinement. No mechanized proof is claimed.

<a id="joint-t"></a>
### NI-P24–P27 · joint reachability (proposed, unproved)

Use the [domain](../../design/schema/type-system.md#joint-domain) and [region](../../design/schema/encoding-rules.md#joint-region) contracts under fixed profile and direction.

* NI-P24. Show every admitted encoding projects inside the inferred upper set after removing the tested premise. For a claimed maximum exhibit an assignment and independently measure its emitted bytes. Without external membership, qualify the result by that assumption.
* NI-P25. Induct on the logical count and residual. Preserve all active counters, offsets, branch guards and disjoint ownership. Include compressed runs, optional counters, shared selectors and a pair of separately feasible but jointly impossible lists. Require strict progress or a decreasing finite count.
* NI-P26. For Decode prove the retained prefix, ordered evidence, skipped extent, first error, sibling cursor and charges. Test an invalid last retained item against an invalid first ignored item. For Encode independently prove rejection of an excess item before publication. A receive policy does not weaken the send obligation.
* NI-P27. Compare expanded plans with the corrected profile held fixed, including partial-result exclusion, budgets and diagnostics. Partition intentional changes by direction and compare both old and new success sets. Preserve Python field identifiers separately. Exclude procedure state and unverified external syntax.

The [T campaign](../../validation/nas/nas-schema-mapping.md#t-joint) supplies finite examples only.

<a id="refine-u"></a>
### NI-P28–31 · Use constraints (proposed, unproved)

Fix a direction, a release and a resolved object set. Use the [subtype model](../../design/schema/type-system.md#refine-u).

* NI-P28. Prove existence and uniqueness of the selected row or an explicit unknown-key disposition. Prove equivalence of the component predicate before and after specialization. Include equal-length arms with different keys.
* NI-P29. Without the target premise, prove both inclusions for every claimed exact projection by induction on count and remaining region. Supply a legal predecessor for each member. Bound-only results need soundness alone. Do not reuse a projected bound as its own premise.
* NI-P30. Relate count codes, completed items and retained values through recovery. Prove cursor confinement, isolation of siblings, evidence order, budget monotonicity and atomic failure. Include an absent child, an empty active child and a partial child.
* NI-P31. Compare independent sender and receiver observations for the same Profile, including failure priority. For a changed Profile identify the counterexample and intended disposition instead. The [U1 campaign](../../validation/nas/nas-schema-mapping.md#u1-domain) supplies finite evidence. It does not prove the Rust refinement.
