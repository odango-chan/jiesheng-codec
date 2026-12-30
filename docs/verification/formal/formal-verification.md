> **Scope:** Proof plan only. The normative mathematical meanings of CoreSyntax, constructors, state transitions, composition, rejection, resources, EncSpec and DecSpec are owned by [semantic-contracts.md](../../design/schema/semantic-contracts.md). This document defines proof goals, assumptions, dependencies, evidence requirements, and acceptance criteria. Its summaries do not create a second semantic definition.

# Formal Model and Proof Obligations

**Status:** design baseline, pending review  
**Date:** 2026-12-29  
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

Fix the following notation for the [semantic contracts](../../design/schema/semantic-contracts.md) and [Rust runtime design](../../design/generic-codec/rust-runtime.md).

- P fixes the language and Profile versions, supported constructors, value domains, call rules and charging rules. Q is the budget for one call.
- S is the source DescriptorSet with typed options and protocol metadata. I is the lowered CoreSyntax IR. D is the immutable ProfilePlan instantiated from I.
- x is a structured value and b is a bounded wire sequence. k is the exact end position in the declared unit. r denotes information to retain or report.
- c denotes internal facts derived from the source, plan, current input and progress. The V1 caller supplies no protocol Context. The base Codec retains SEMANTIC_ONLY metadata without evaluating it.

**EncSpec(P,S,c,x,b)** permits sending x as b. **DecSpec(P,S,c,b,x,k,r)** permits receiving b as x with end position k and retained or reported information r.

Derive each relation from the Schema and protocol semantics independently of Rust and Go. Neither implementation control flow nor observed output defines the expected result. A receive rule may permit a representation that the sender cannot generate. Q bounds execution and the completeness claim.

Use absolute end k. Consumption from start p is k−p in the same unit.

## 3. Proof obligations T0–T8

| Obligation | Required conclusion |
|---|---|
| T0 — Load fidelity and completeness | Every well-formed supported source yields I and D when fully funded. Preserve declared relations and metadata. |
| T1 — Well-formedness and rejection | Invalid references, ambiguous boundaries, contradictory layouts, and unsupported required semantics are rejected atomically at the specified point under §§4 and 12.8. |
| T2 — Primitive reads/writes | Bit/byte operations have correct endian/bit-order interpretation, checked bounds, non-overlapping write preservation, and explicit cursor movement. |
| T3 — Layout composition | Sequence, choice, shared bits, repeated and nested layouts preserve regions, order, scope, boundaries, and progress. |
| T4 — Rule interpretation | Conditions, presence, references, lengths, counts, and consistency rules follow independent contracts; unknown facts fail closed. |
| T5 — Decode | Every success satisfies DecSpec. Each admissible input yields a permitted observation with sufficient budget. Mandatory rejection follows §12.8. |
| T6 — Encode | Every success satisfies EncSpec. Each admissible input yields a permitted encoding with sufficient budget. Apply the adapter contract and §12.8. |
| T7 — Conditional round-trip and canonicalization | Prove only round-trip properties justified by send/receive domain compatibility; define canonicalization independently where byte identity is not guaranteed. |
| T8 — Rust refinement | Simulate all exits including the failed action, error position, rollback and retained usage. Prove memory safety, bounds and termination for all budgets. |

Discharge T0 in two steps. For SourceContract(S) → I, prove faithful lowering and IR well-formedness. For I → D, prove valid Profile and message bindings and a valid static plan. Both steps preserve the independent send and receive relations. T1 requires explicit rejection at the specified stage when a required option is lost or a binding is ambiguous. No partial plan may be published.

The obligations link the source contract, model and Rust execution. Record their dependencies.

## 4. Correctness is not only round-trip

Separate Decode soundness, Decode completeness, Encode soundness, Encode completeness, conditional round-trip, canonicalization, safety, and termination.

Do not claim Encode(Decode(b)) = b for non-unique encodings or where receive-side skipping loses information. Do not claim Decode(Encode(x)) = x without defining value normalization and presence/default semantics.

Use [§6.2](../../design/schema/semantic-contracts.md#fault-contract) consistently. A(u) and R(u) are input predicates. Keep the set of permitted successes separate. A mandatory rejection excludes success at every budget. The specified terminal diagnosis requires enough budget to reach it. Otherwise the first denied action decides the result. Compare public results and internal evidence separately.

Keep input/output extents distinct from the [eight accounting dimensions](../../design/schema/semantic-contracts.md#charge-contract). Prove the prefix bound independently from the observed run, including temporary reservations, cleanup and peaks.

## 5. Construct-level proof strategy

The following proof topics cover [six forms and their shared contracts](#minimal-proof).

1. fixed bit/octet fields;
2. bounded variable-length fields;
3. ordered sequence;
4. shared-octet/disjoint bit regions;
5. discriminator/oneof;
6. condition/presence;
7. length/count derivation;
8. repeated elements;
9. message edges and lexical scope,
10. Ordered spans and mask composition under C1–C4 and C6,
11. C4 entry selection,
12. C10 bounded external handoff.

Each proof states preconditions, success relation, cursor/region effect, value-environment effect, failure behavior, progress/resource measure, Encode theorem, Decode theorem, composition theorem, and unsupported cases.

A theorem about abstract list append is reusable only after the concrete plan constructor and Rust execution path are connected to that abstraction.

## 6. Composition and induction

Use structural induction over the normalized plan and explicit decreasing measures for recursion/repetition. Where Layout and Rule evaluation mutually depend, use a lexicographic measure such as remaining plan depth and remaining finite work.

Prove that predecessor outputs satisfy successor preconditions; the successor starts at the exact predecessor boundary; regions do not corrupt other owners; parent boundary/scope are restored; every branch progresses, terminates, or returns a permitted error.

Forward references require specified pre-read, shadow-value, or deferred-check semantics. Otherwise T1 rejects the plan.

## 7. Source-to-plan and Rust refinement

Distinguish source denotation, plan denotation, operational execution and Rust observations. T0 compares the full declared source and plan relations. T2–T4 establish local semantics and composition. T5/T6 establish execution soundness, [per-input completeness](../../design/schema/semantic-contracts.md#execution-adequacy) and rejection. T7 requires compatible directions. T8 simulates the selected execution and proves safe termination.

Identify trusted components explicitly, including Protobuf DescriptorSet parsing and Lean/Rust interchange if outside the proved core. Do not silently assume generated Protobuf code preserves custom options.

<a id="assurance-join"></a>
### 7.1 Preconditions for composition (proposed)

A1 fixes independent requirements and permitted observations. A2 checks the coverage and exclusions of one Profile by direction. A3 preserves that source meaning across S, I and D. A4 maps a specific build to D. Match revision, operation, entry, role, region, budget units, error priority, evidence projection and delegate assumptions first. Compose only on the common domain. Report a coverage gap if it loses a promised success. An empty intersection cannot justify acceptance. Showing that success implies protocol permission establishes soundness. Constructing an allowed outcome for each required input establishes completeness. Check rejection and resource refusal separately.

For a parent [8,48), start at 16 and read eight prefix bits to reach 24. For two octets k=40 and the operation consumed 24 bits. Four octets fail at boundary 48 even with more input outside. This witness checks end-position meaning. It cannot establish a protocol's unit or a check before access in Rust.

The [single ledger](traceability/TRACEABILITY.md#v1-claims) disambiguates the OC obligations by original section and retains the original scope of NI-P1 through NI-P31. Experiment identifiers below serve traceability.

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

### 12.1 Proof tasks generated by the proposed representations

Let `R(r,m)` relate Rust state r to model state m. It equates plan identity, live frame paths, logical cursor, initialized owned bits, facts, projected values and charges. Capacity and allocation addresses are unobservable. Assume an admitted finite plan, checked host conversions and explicit delegate contracts. Each row is **NOT_MODELED** for this revision.

| ID | Obligation and proof method | Refutation test |
|---|---|---|
| RV-01 | Induct on width. For each admitted write, reading with the same order recovers the input and the complement mask is unchanged. Prove the independent bit equation first. | Matching reversed reader and writer can round-trip the wrong byte. |
| RV-02 | Given a well-formed checkpoint, induct on the journal suffix. Successful completion restores the parent frame at the specified end. Failure restores entry data and masks with monotone cumulative usage. | Undoing length alone corrupts a shared byte. |
| RV-03 | Induct over lexical bindings. Two environments equal on the declared read set produce the same decision. Distinguish absence, default and unavailable facts. | A previous instance changes a later decision. |
| RV-04 | Induct over the staged prefix. Show the pairing scan agrees with the two neighbor predicates. A pending key at exit fails. No check can change the cursor. | A non-adjacent pair passes a set-based check. |
| RV-05 | Induct on remaining count or region. Separate case domains, child limits and continuation ownership (§12.4) from ordered projection (§12.2). | A derived zero violates a positive minimum, a suffix is counted as an item or a loop fails to progress. |
| RV-06 | Partition complete typed keys. Prove one decision for framing and branch, one physical consumer and no inactive branch effects. | An ID-only selector chooses the wrong width, or parent and branch both advance. |
| RV-07 | For every reachable use site, compare source and IR observations, then IR and bound nodes. Induct on DAG height. Assume only the declared delegate postcondition. Check both directions and unsupported paths separately. | Sharing across two sites loses the error path or changes a bound. |

For T8, start in R. Each Rust step must simulate a model step or a finite internal sequence with decreasing work. At termination compare public results and required trace events independently. For concurrency, commute steps of two calls with disjoint mutable footprints and immutable plan reads. A shared mutable cache or stateful delegate invalidates that argument until separately justified. T7 remains restricted to compatible domains.

<a id="rx-proof"></a>

### 12.2 NAS-R01 · Proof plan for receiver recovery

**PROPOSED · NOT_MODELED.** Use the [semantic owner](../../design/schema/semantic-contracts.md#receive-policy), [Rust checkpoints](../../design/generic-codec/rust-runtime.md#rx-frame) and [independent oracles](../../validation/nas/nas-schema-mapping.md#rx-cases). Assume an admitted finite plan, stable input, declared receiver role, checked arithmetic and independently justified framing. Prove the bounds of each actual span. Assuming complete framing of every input would exclude the residual and truncation cases.

Let W be the framed prefix, a the loop entry, p its current position, E the enclosing end, and d the consumed terminal residual width, initially zero. Let kept and skipped count Keep and Skip in W. For this contiguous loop prove the following invariant at each committed boundary.

```text
a ≤ p ≤ E
p − a = sum(width(w) for w in W) + d
size(W) = kept + skipped
d > 0 ⇒ p = E
counted(n) ⇒ d = 0 ∧ remaining + size(W) = n
```

Suffix bytes already belong to their enclosing item. Sum only sibling spans at one depth. Separately prove exact agreement of effective fields, presence, physical paths, exported facts, required diagnostics, first fatal error and metering.

| Obligation | Proof step and falsifier |
|---|---|
| RX-P1 · T0/T1 | Compare source and bound decisions over the finite case partition, including default and overlapping keys. Removing the receiver policy must not silently yield Strict. |
| RX-P2 · T2/T3 | Induct on remaining count or bits. Split into end, full frame, authorized residual and failure. Prove disjoint coverage and exact sibling resumption. Vary the first byte after E without changing the inner result. |
| RX-P3 · T3/T4 | Induct on W. Resolve aliases before the rank step. Show each field equals the stable Keep subsequence and has at most N entries under First(N). An ignored occurrence may affect rank but cannot supply a value fact. Reset the hypothesis at each nested scope. |
| RX-P4 · T5 | Append a bounded ignorable excess duplicate to a successful prefix with sufficient budget and no newly failing exit or higher priority rule. Extend the enclosing extent consistently. Existing projected fields and facts stay fixed. The local end grows by its width. The log gains one reason and charges never fall. Reversing unequal first and second values distinguishes last-wins. |
| RX-P5 · T6/T7 | Vary ignored payloads while fixing effective values and the send policy. Require identical canonical output where admissible. Reject excess send attempts independently. No unconditional inverse from projection to wire. |
| RX-P6 · T8 | Simulate probe, tentative decode, local undo, skip and root unwind. Inject a failed charge before each effect, including diagnostic allocation. Prove no partial output, exact first failure position, no double charge and preserved cumulative work and peaks. |

NAS conformance must independently justify the scope, precedence and action for every policy row. Generic proofs cannot establish the 3GPP interpretation. Pair every positive witness with a changed ordering, extent, role or budget. Record protocol disputes separately from failed simulation.

<a id="selector-proof"></a>

### 12.3 NAS-R02/R03 · Selector proof plan · PROPOSED

Use [§4.5](../../design/schema/semantic-contracts.md#choice-key), [LD-S](../../design/schema/compilation-design.md#ld-s) and the [Rust frame](../../design/generic-codec/rust-runtime.md#selector-frame). For T0/T1 take a versioned finite source and the reachable use sites. For T2–T8 assume an admitted plan, well-scoped facts, a valid parent region and a bounded budget. Success completeness assumes sufficient resources. Include truncated inputs, missing facts and insufficient budget in the error domain.

| Obligation | Argument and observable postcondition | Falsifier |
| --- | --- | --- |
| SP-01 · T0/T1 | Partition by use site, format, direction and predicate intersections. For every reachable key k show `source(u,k) = IR(u,k) = specialized(u,k)` on CaseId, action, width, branch and ownership. Prove Unique invariant under permutation. For priority use first-match subtraction. | Drop direction or equate Nibble A and Octet 0A. Reject a conflicting plan even if L=0. |
| SP-02 · T2/T3 | Split on parent versus branch owner. After a successful shared read the attributed delta is w. For each mask mᵢ prove `out AND mᵢ = contributionᵢ` by disjointness, then prove unchanged bits outside the span. | Two identical writers, a gap, a second advance or a changed neighbor. |
| SP-03 · T3/T4 | Induct over dependencies. Freeze the row before L. For an octet length n and value start q require `n ≤ (E−q) div 8` before forming the end. Prove list handoff has zero delta and decreases the number of remaining phases. | Treat NoLength as zero L, probe past E or switch back to an earlier list. |
| SP-04 · T5 | Compare with independent DecSpec by case. Observe list, typed value or skip, extent and failure offset. Vary inactive branches without changing the result, charges or facts. Induct on Keep projection for forward pairing. | An ignored item becomes a fact, an unsupported row becomes a miss, or an unpaired second key fails a forward-only check. |
| SP-05 · T6/T7 | Start from the send domain and EncSpec. Show the inverse or canonical key selects the requested branch under the fixed binding. Check measured L independently. Restrict re-encoding to the canonical projection. | Accept a wrong-direction object or reproduce received spare bits. |
| SP-06 · T8 | Relate each Rust frame to the model checkpoint. Decrease remaining component and row work. Inject failure before each charge, claim and commit. Prove restored cursor, facts and output, retained charges, and isolation of concurrent opposite bindings. | A leaked claim, refunded work or shared mutable CaseId changes a sibling. |

The [NAS cases](../../validation/nas/nas-schema-mapping.md#selector-cases) instantiate these obligations. Check the source independently against the cited tables. A finite width comparison proves neither branch coverage nor procedure compliance. Mechanization, Rust refinement and independent re-review are pending.

<a id="relation-proof"></a>

#### 12.3.1 RV-06/07 · Object sets and executable selection · PROPOSED

**Question.** When does a [component relation](../../design/schema/language-design.md#object-sets) justify a deterministic decision before the payload is available? Use [§4.12.1](../../design/schema/semantic-contracts.md#row-semantics) for the definitions and [LD-TABLE](../../design/schema/compilation-design.md#ld-table) for admission. Keep SP-01–06 for the physical execution.

**Premises.** Fix a closed, versioned source and an admitted binding u. Independently interpret its rows from typed declarations. For a complete reachable key k, let M be the matching effective rows. Restrict the following equivalence to a present, required payload with present references and a supported value row. Let r be the sole member of M.

```text
M(u,k) = {r}
Allowed(u,k,x) ⇔ accepts(r,x)
lookup(plan,u,k) = Value(r.id)
```

**Argument.** For the first equivalence, the existential witness must equal r by uniqueness. Conversely r witnesses membership. For lookup, prove that each source row maps to exactly its preimage in the index by partitioning the reachable key domain. Compare the entire decision, including width and owner, after resolving the ID. Equality of payload types alone is insufficient. Prove separate cases for absence, miss, non-value actions and unsupported domains. A relation admitting two bodies for one key refutes deterministic lowering without an extra premise.

| Obligation | Proof method and observations | Falsifier |
| --- | --- | --- |
| REL-P1 · T0 | Compare same-row membership with the source relation, including absent references and an absent referencing component. Preserve the physical owner path. | Independently validating columns admits a mismatched body. |
| REL-P2 · T0/T1 | Prove index soundness and completeness on each reachable partition. Permuting unordered rows preserves CaseId and decisions. Check the required closure before publishing. | Duplicate key, untyped DL target or order-dependent lookup. |
| REL-P3 · T2/T3/T4 | Induct on prefix dependencies. Two inputs agreeing on acquired evidence choose the same next action regardless of the unread suffix. Preserve span claims across entry transfer and local return. | Read the third protected octet as a plain code or consume a shared head twice. |
| REL-P4 · T5 | Compare DecSpec independently for value, miss, short key, unsupported row and selected-body failure. Check target identity, extent, first error and any authorized recovery. | Treat a short key as unknown or retry the opposite direction. |
| REL-P5 · T6/T7 | Use EncSpec to classify zero, one and multiple inverse candidates. Require a unique authorized emitted key after explicit evidence or alias equivalence. Recheck forward selection. | Codes 3 and 5 share #13. First-match emission changes the identity kind. |
| REL-P6 · T8 | Simulate [both indexes](../../design/generic-codec/rust-runtime.md#row-index) and the continuation. Bound lookup work. Inject failures before transfers and commits. Check charges, rollback and isolation. | A failed dispatch leaks header facts or a cached DL row changes a UL call. |

**Scope.** Apply the generic argument only to admitted entries. The [NAS evidence](../../validation/nas/nas-schema-mapping.md#relation-cases) must independently establish row provenance, completeness for each claim and correct carrier direction. No proof of full X.681/X.682 support, complete NAS coverage or execution equivalence follows from the finite counts. All six obligations remain open.

<a id="count-proof"></a>

### 12.4 NAS-R04 · Operation-dependent COUNT and composition · PROPOSED

Use [§4.7.2](../../design/schema/semantic-contracts.md#count-domain), [LD-C](../../design/schema/compilation-design.md#ld-c) and the [Rust frame](../../design/generic-codec/rust-runtime.md#count-frame). Keep the generic constructor proof separate from the NAS interpretation. T0/T1 start from a versioned source, including rejected plans. For T2–T8 assume admitted rows, scoped facts, a valid parent region, checked arithmetic and deterministic child specifications. The claimed success domain requires sufficient budget.

| Obligation | Proof step and postcondition | Distinguishing case |
| --- | --- | --- |
| QC-P1 · T0/T1 | Partition by direction and selector. Compare source, IR and plan on list identity, interval, derivation, endpoint and suffix. Require a separate clause-to-source comparison. A faithful lowering can preserve a source defect. | (3,0), (5,0) and the eight suffix differences must remain visible until source reconciliation. |
| QC-P2 · T2/T4 | Prove extraction and assembly preserve all disjoint masks. Split the count equation from membership in D. Establish that no list and an empty selected list have different observations at zero. | Toggle DQR. Compare empty Replace, absent Keep and empty Add. |
| QC-P3 · T3 | Induct on n−i under the interval invariant. At zero return pᵢ without reading. In the step, substitute the child's exact width and protected upper bound to recover the next invariant. Induct again on remaining component bits and remaining parent bits for exhaustion loops. | Overlong child, zero-width component, following rule used as input. |
| QC-P4 · T3/T5 | For independent DecSpec, prove unique decomposition by child framing and the residual suffix map. Conversely a legal decomposition fits every reserved minimum, so no bound rejects it. Prove exact parent consumption and independence from bytes after its end. | Q without P has no physical one-octet interpretation. Appending a sibling cannot fix a short filter. |
| QC-P5 · T6/T7 | Start from EncSpec. By induction over emitted items show measured width equals written width. Apply direction and presence constraints before narrowing the counts and lengths. Restrict inverse claims to common domains and canonical spare bits. | A 16th item, a supplied inactive list, a network zero identifier or a wrapped length. |
| QC-P6 · T8 | Relate completed physical count, instance path, parent limit, child borrows, charges and staged output to each model step. Inject failure before reservation, item read, suffix and commit. Prove no partial publication, diagnostic offset preservation and no refund. | A failed filter leaves facts in a sibling, consumes P on retry or refunds work. |

**Instance obligations.** Use the [NAS rows and witnesses](../../validation/nas/nas-schema-mapping.md#qos-cases). Show that each component set is reset for the next filter. Check sender prohibitions independently from NAS-R01 receiver dispositions. With insufficient resources require no success or partial result. A specific structural diagnostic assumes enough budget to observe it. The finite comparisons exclude procedure state, unsupported components and runtime refinement. No proof is discharged here.

<a id="match-proof"></a>

### 12.5 NAS-R05 · Scope, bounded matching and composition · PROPOSED

Use [§4.3.2](../../design/schema/semantic-contracts.md#match-count), [LD-M](../../design/schema/compilation-design.md#ld-m), the [Rust frame](../../design/generic-codec/rust-runtime.md#match-frame) and [NAS witnesses](../../validation/nas/nas-schema-mapping.md#flow-cases). T0/T1 compare a declared source with its lowering. For the remaining obligations assume admitted bindings, finite typed projections, a valid owner region and explicit receiver policies. Successful completion requires sufficient budget. Include unavailable facts, malformed children and exhaustion in the failure domain.

| Obligation | Argument and observation | Counterexample |
| --- | --- | --- |
| FM-P1 · T0/T1 | Trace role, owner path, alternative, value slot, declared constraint and disposition into IR and plan. Verify the derived cap and comparison. Compare the source independently with the clause. | A network permission becomes mandatory presence. A global counter replaces a per-description check. |
| FM-P2 · T2/T4 | Prove the typed guard dominates the payload read. For positive rate scales, a decoded rate is zero iff its magnitude is zero. Prove a nonselected, absent or discarded item gives no witness. | Unit zero versus magnitude zero. Equal payload under a different ID. |
| FM-P3 · T3/T4 | Induct over the ordered effective prefix. The accumulator equals the capped match count. The witness sequence is the first k matching physical paths. Prove the merge lemma below. | Deduplication, double merge, losing the first excess position. |
| FM-P4 · T3/T5 | Compare DecSpec to a per-owner existential pair and a separate collection sum. Split Keep, authorized Skip and failure. Observe original indices, offending offset, effective IE presence, parent end and retained charges. | Combining zero witnesses across siblings or dropping only the offending rate when the optional IE owns recovery. |
| FM-P5 · T6/T7 | Start from EncSpec over proposed output items. Show direction and rate checks precede publication, and measurement plus emission contributes once. Restrict inverse properties to the common send and receive domain. | A discarded parameter reappears or a prohibited EBI reaches output. |
| FM-P6 · T8 | Simulate frame entry, staging, merge, discard and exit. Decrease remaining path work and list measures. Inject failure before each charge, copy and commit. Prove rollback, isolation and checked saturation. | Concurrent calls share a counter or a later malformed item is hidden after saturation. |

**Merge lemma.** Let A and B be consecutive sequences of matching paths and take(k,X) retain the first k entries. For concatenation ++,

```text
take(k, A ++ B) = take(k, take(k,A) ++ take(k,B))
min(k, a+b) = min(k, min(k,a) + min(k,b))
```

Split on whether A already reaches k. Otherwise exactly k−size(A) places remain. Apply the same argument inductively to committed children. Order matters for witnesses. Equal totals do not establish equal diagnostics. The two existence flags reset at each description and never use this merge across descriptions.

**FM-P7 · Scope limitation.** Fix identical message bytes and plan. Let two admissible prior states differ in the number of retained contributions outside this message. An independent addition to 14 and 15 gives different answers to the UE bound. A deterministic function of those bytes and plan returns one answer. Therefore a local pass cannot imply global compliance without a completeness premise. The arithmetic example is conditional on admissible states and an independent addition. The procedure layer must establish that premise, identity scope and update semantics. This is an external obligation, outside the Codec refinement theorem. All tasks remain proposed.

**FM-P8 · T0/T1 · Declarative constraints.** Interpret [the source value sets](../../design/schema/encoding-rules.md#match-authoring) independently of the plan. Prove both directions of [§4.3.2](../../design/schema/semantic-contracts.md#match-count) for every admitted projection, including the empty sequence.

1. A list belongs to the first subtype exactly when no item belongs to `UpZero`. Repeat for `DownZero`. Union takes the disjunction of the two list membership tests. Use FM-11 to refute exchanging universal quantification with disjunction.
2. Prove an order-preserving bijection between retained matching paths and projected positions, including repeated equal values. Split the size at 15 and 16. Use FM-12 to distinguish parent size from projected size. Show that an unbound projection in FM-13 cannot enter the executable domain.
3. Check that Load derives each threshold and preserves the scope, role and RuleId. Reuse FM-P1–P6 for witness order, charges and recovery. A Boolean equivalence alone cannot discharge those obligations or FM-P7. The finite comparisons are evidence for the proposed semantics only.

<a id="support-proof"></a>

### 12.6 NAS-R06 · RV-07 · Load and partial support · PROPOSED

Fix the source and parent identities, coverage declaration B, capability version P, limits and independent [source semantics](../../design/schema/semantic-contracts.md#support-domain). Let N be the required closure. For a retained entry and operation e let X be its calls. Let C be calls reaching an explicit exclusion first under sufficient budget. Let A and F be the ordinary successes (including specified recoveries) and terminal protocol or value failures. Prove `X = A ⊎ F ⊎ C` under invocation preconditions. The executable ordinary domain is `X ∖ C`. Exclusion behavior remains inside the theorem.

| Obligation | Proof method and required observation | Falsifier |
|---|---|---|
| SU-P1 · T0/T1 | Under sufficient Load budget prove `Loaded ⇔ ProfileOK ∧ SourceWF` against the independently defined closure. Derive both directions for [LD-U](../../design/schema/compilation-design.md#ld-u). Iterate the finite dependency relation to saturation. Exhibit a predecessor chain for each missing requirement. Compare the manifest through source, IR and plan. | SU-01 yields a salvaged subset or a stale scope passes. |
| SU-P2 · T1/T3/T4 | Prove total disjoint selection on reachable prefixes. Induct on the dispatch graph and remaining repetition bound. Each cut dominates every use of the missing body. Prove static exclusions by site-specific impossibility. | A late selector, cross-site sharing or skipped duplicate enters a missing child. |
| SU-P3 · T2/T3/T5 | For each completed entry show containment, positive progress and exact next start. For C require the same first decision, path and location as the independent source, without reading the suffix. Preserve earlier framing failures. | SU-02–09. Move the flag past the count, consume a guessed tail or commit an earlier item. |
| SU-P4 · T5/T6/T7 | Prove Decode and Encode completeness on their own A sets. Require failure on F and typed `Unsupported` on C. Restrict inverse claims to pairs satisfying both directions and the existing fidelity relation. | SU-10–12. Infer Encode from Decode, inner coverage from opaque bytes or compliance from disputed minima. |
| SU-P5 · T8 | Simulate [terminal dispatch](../../design/generic-codec/rust-runtime.md#support-plan) with an invocation checkpoint. Prove no output or sibling effects, no budget refund and termination. Vary the budget immediately before and at the cost through the decision. | Earlier exhaustion becomes `Unsupported`, or another call observes staged state. |
| SU-P6 · T0/T5/T6 | Compare two revisions on common ordinary traces with identical field, policy and boundary bindings and sufficient budgets. Couple steps to preserve values, wire, ends and errors modulo scope identity. Check costs separately. | A newly supported GAD case changes an acknowledgement, or restricting PFPI changes a QFI-only result. |

[Static witnesses](../../validation/nas/incomplete-rule-impact-audit.md#support-cases) check only selected projections. Independent source reconciliation, proof, execution and review remain open. An unavailable full plan cannot serve as the reference oracle.

<a id="value-proof"></a>

### 12.7 NAS-R07 · Value adapter fidelity · PROPOSED

Fix source and adapter identity, operation, declaration, direction, instance path, limits and a well-formed plan. Use the independent [observation and Encode relation](../../design/schema/semantic-contracts.md#value-bridge). Start from an immutable input snapshot. Assume sufficient budget for success claims and through the indicated failure for exact diagnostics. Keep wire, writable content, assertion evidence, and received observations separate.

**Necessary condition.** Let `obs_a(h)` be what the admitted interface sees after history h. Let `Req(h)` contain the contractually permitted observable results. For faithful preservation of the whole relation require `obs_a(h₁) = obs_a(h₂) ⇒ Req(h₁) = Req(h₂)`. For even a single deterministic implementation two disjoint required result sets at the same observation are impossible. In VB-01 omission must succeed and explicit zero must fail for a checked length of 1. The implicit accessor yields 0 twice. This refutes that binding independently of any encoder.

| Obligation | Proof and observable | Falsifier |
|---|---|---|
| VB-P1 · T0/T1 | Carry [LD-V](../../design/schema/compilation-design.md#ld-v) roles, presence evidence and declaration identity through every conversion, IR and plan. Construct the projection for each supported representation. | VB-01, VB-12 or cache reuse across roles |
| VB-P2 · T2/T3/T4 | Induct on selected subtrees and emitted lists. Derive length from endpoint differences and count from occurrences or the selected constant. Neither depends on assertion values. Include inactive and active zero cases. | VB-05, VB-08, VB-09 or overflow hidden by narrowing |
| VB-P3 · T5 | Derive observations directly from DecSpec. Prove export preserves each required presence, value, case, order and physical end. Test malformed prefixes before any send normalization. | VB-02, VB-07, VB-13 or loss of the active zero count |
| VB-P4 · T6 | Prove every emitted result satisfies AdapterEnc and every admitted input with a permitted encoding succeeds. Hold X fixed. Vary only a shared readback slot and prove invariance. Split checked assertions by presence and equality. | VB-03–06 or accepting a stale assertion in VB-10 |
| VB-P5 · T7 | On the compatible subset compare normalized writable content after projection. Prove no obligation to recover assertion history by exhibiting two histories with identical bytes. Check retained receive evidence separately. | Requiring a deleted assertion to reappear or forcing the original physical count after recovery |
| VB-P6 · T8 | Simulate [snapshot, measure and write](../../design/generic-codec/rust-runtime.md#value-adapter) on one stable input. Compare error class, stage, indexed path, expected and observed values, charges and rollback. | VB-11, a mutation between passes, or any partial publication |

[VB-01–13](../../validation/nas/nas-schema-mapping.md#value-cases) separate profile witnesses from reusable obligations. The static comparison checks a finite projection. Runtime conformance, independent review and proof remain open.

<a id="failure-proof"></a>

### 12.8 NAS-R08 · RV-02/05/07 · Failure and resource proof plan · PROPOSED

Fix the source and plan revision, applicable phase, policy, invocation preconditions, limits and delegate assumptions. For Load assume valid invocation framing but allow invalid descriptors. For execution assume an admitted plan but allow malformed input. Use independently derived reference events. The proof must include zero limits, failed first charges and errors occurring after successful children.

| ID | Proof strategy and postcondition | Refutation test |
|---|---|---|
| ER-P1 · T0/T1 | Prove classified domains disjoint. Preserve field, source and rule identity and all permitted outcomes through lowering. Induct over Load phases with atomic publication. | ER-08 publishes a prefix or diagnoses a declaration never scanned. |
| ER-P2 · T2/T4 | Induct on the charged prefix. Until the first denial, the bounded and reference runs agree on observations and effects. At denial no refused effect occurs. Compare the required dimension, stage and site. | ER-01–05. Reveal an unread length or report an absent byte as exhausted. |
| ER-P3 · T3/T4 | Induct over frame depth and pending receive actions. Prove first terminal selection, bounded deferred ordering, exact local continuation and rollback across committed children. | ER-07/09. A recoverable event consumes a sibling or masks a denied charge. |
| ER-P4 · T5/T6 | For all Q prove no success on R. With prefix funding require the specified diagnosis. On A require a permitted success with sufficient Q. For a two-output relation compare a permitted deterministic choice, a third output and an always-failing implementation. | Only the first implementation can meet both soundness and completeness. Check ER-02 against ER-06 independently. |
| ER-P5 · T3/T8 | Prove componentwise bounds after each transition. Compose cumulative increments on fresh coverage and peaks at concurrent occupancy. Check ties, held allowance, release, failed delegate settlement and the decreasing progress measure. | ER-10. Sum sibling peaks, refund spent work or debit just one component of a denied vector. |
| ER-P6 · T8 | Relate [Rust checkpoints](../../design/generic-codec/rust-runtime.md#failure-state) to the model at each exit. Compare class, stage, resource, indexed path, defined bit position, restored cursor, data, masks, facts, publication, cumulative usage, peaks and settled holds. Include fused steps and isolation of simultaneous calls. | Same error label with wrong location, leaked header, lost high-water mark or unrelated call affected. |

For every new positive component maximum in the reference prefix, run at that threshold and one unit below it with the other dimensions sufficient. If a peak repeats, underfunding may stop at its earlier occurrence. Check the earliest denial. Raising limits cannot change a fully funded terminal observation under the fixed policy. [ER-01–10](../../validation/nas/nas-schema-mapping.md#fault-cases) are witnesses. Calibration, executable injection, independent review and proof remain open.

<a id="registry-proof"></a>
### 12.9 Registry v8 · Equivalence and migration · PROPOSED

**Claim under review.** Fix a source version, operation, binding path, instance and support domain. Let `S` denote the independent interpretation of a source rule. Let `A` be the proposed ASN.1 value restriction and `R` the retained effects. Compare `S` against the composition of `A` and `R`. First compare complete values. Then compare schedules and observable outcomes. Check normative correctness against protocol clauses separately. A faithful translation may preserve a source defect.

[Audit and counting rules](../../validation/nas/nas-schema-mapping.md#registry-asn1) · [Individual obligations](../../validation/nas/registry-asn1-v8.csv) · [Load gate](../../design/schema/compilation-design.md#ld-registry)

| ID | Required result | Falsifying witness |
| --- | --- | --- |
| RA-P1 · T0/T1 | Reconcile all 833 IDs, kinds, readiness and 291 distinct dependency edges. Cover every use site and nested reference exactly once per binding. Check actual scope, operation, target and independent fact availability. | A matching ID in a sibling instance or a lost second target. |
| RA-P2 · T0/T4 | For every complete assignment prove both inclusions between source and candidate accepted sets. For SPLIT restore the omitted premises before comparison. Preserve optional, nested and explicit zero states. | Requiring T3512 when both prerequisites hold, scheduling mutual IPHC presence as read guards, or rejecting the all-absent R8 mask. |
| RA-P3 · T0/T1/T4/T6 | Prove same-row selection, key coverage, disjointness, scoped fallback and inverse consistency under LD-TABLE. Preserve aliases and the designated transmit code. | Inverting a shared Mobile Identity member without distinguishing 3/5, or closing N3QAI over only 15 of 16 members. |
| RA-P4 · T2/T3/T4 | Match action order and regions by induction on layout steps. Relate COUNT to actual items, LENGTH to measured bits and units. Preserve placement, progress, adjacency, consumption and end checks. | Same SEQUENCE order but a shifted shared bit, an extra trailing octet or a missing zero-count branch. |
| RA-P5 · T1/T5/T6 | Prove non-interference of 258 metadata rules with structural execution. Retain 114 handoff contracts and the LD-U exclusions for 3 incomplete rules in both directions. | Enforcing the message-only part of a mixed condition, or accepting a delegate solely on size. |
| RA-P6 · T5/T6/T7/T8 | Compare both versions with independent EncSpec and DecSpec on the same inputs and budgets. Match support, value, bytes where required, failure priority, witness, cost, rollback and publication under §12.8. | Equal successful round trips but a different first failure or leaked output at the budget boundary. |

**Finite replay for RA-P2.** Evaluate the source tree on typed inputs. Independently represent each permitted pair of known condition `C` and target presence `P` by bit `2*C+P`. Use masks 13 for necessary, 11 for sufficient and 9 for equivalence. Intersect constraints at shared coordinates. Enumerate the unset union and all declared alternatives. Separate unavailable facts before indexing. Never substitute false for unknown. Check R8 by cardinality against pairwise exclusion.

**Evidence boundary.** The 21,810 finite comparisons yielded 7,588 accepted states and zero differences. Order checks cover 83 field positions in 28 definitions. Neither result establishes reachable wire states or runtime refinement. Retain source IDs, counterexamples and independent review decisions. Require all applicable obligations before switching authority. No proof is marked complete.

<a id="layout-count-proof"></a>
### 12.10 R2 and R6 · Refining RA-P4 · PROPOSED

Fix the source, operation, active instance, support domain, enclosing region, budget and observation contract. Compare an independently interpreted schedule with the candidate generated under [LD-LC](../../design/schema/compilation-design.md#ld-layout-recovery). Prove each direction against its own specification. Keep protocol corrections separate from equivalence claims.

| ID | Obligation and method | Negative witness |
| --- | --- | --- |
| LC-P1 · T0/T1 | Induct over declaration positions and block paths. Relate every source step to an action or justified structural expansion. Preserve order, active targets, provenance and the single terminal transition. | Merge adjacent blocks sharing a condition ID or read a discriminator twice. |
| LC-P2 · T2/T3 | Prove disjoint field and fixed spans, exact declared coverage, bit interpretation and child simulation. Induct on child closure depth. Import independent delegate contracts. | A missing fixed nibble, an extra read or a child whose boundary remains unsupported. |
| LC-P3 · T3/T4 | For each branch prove a unique stop, checked containment, progress and preservation of the continuation cursor. Split marker hit, miss, short input and exact end. Show guard facts are available before consumption. | A wrapper consumes the suffix, a lookahead consumes a marker, or an absent length borrows a sibling end. |
| LC-P4 · T1/T3/T4 | Apply the [count domain](../../design/schema/semantic-contracts.md#count-domain). Prove equality of intervals and selected sources per operation. Induct on remaining physical occurrences. Count kept and excluded complete items, never a terminal residual. Encode counts emitted items. | URSP zero, switched N3QAI lists, absent versus selected empty or an ignored item that fails to advance the count. |
| LC-P5 · T5–T8 | Relate the two plans at each committed action and failed attempt under §12.8. Compare independent EncSpec and DecSpec results, errors, charges, rollback and publication. Include budgets just below and at each action cost. | Equal values but earlier budget exhaustion, a changed path or emitted bytes after failure. |

**Finite arithmetic witness.** For an isolated exact [NR CGI region](../../../examples/NAS/schema/nas_rules.proto#L10913-L11008), enumerate every 16-bit count `n`. For each take capacities `16 + 64*n + d` bits with `d` in `{-1,0,1}`. Compare the R6 interval and exact size equation with the field interval and division of the remainder by 64. Require quotient `n` and zero remainder. Across 196,608 pairs, 300 pass and none differ. This tests an isolated size predicate. A larger parent with a suffix is outside the premise.

**Status.** [Static evidence](../../validation/nas/nas-schema-mapping.md#layout-count-audit) covers local tuples, selected spans and scalar domains. The URSP discrepancy remains open. No execution, independent review or mechanized proof is asserted. Apply each obligation wherever its effect occurs, including inside retained children.

<a id="child-scope-proof"></a>
### 12.11 Child scope · Refining LC-P2 and LC-P3 · PROPOSED

Fix the admitted source revision, operation, occurrence path, enclosing region, budget and observation contract. Assume the independently checked guard and child contracts for that path. Prove that replacing an explicit field call by its [resolved child](../../design/schema/compilation-design.md#ld-child-scope) preserves each permitted observation and rejection. For an unsupported child prove the cut instead of assuming the missing contract.

| ID | Proof method | Concrete challenge |
| --- | --- | --- |
| CS-P1 · T0/T1 | Prove unique authority by path and operation. Check target-specific guards and exclude sibling evidence. | Borrow a disaster-list binding for CS-03 or evaluate an unrelated MID guard. |
| CS-P2 · T2/T3 | Induct on the active sequence and remaining occurrences. Preserve the [return position](../../design/schema/semantic-contracts.md#child-return), single prefix ownership and the untouched suffix. | Let an inner TAC loop consume the next partial header or a MID tag consume SDES. |
| CS-P3 · T2/T4 | Prove disjoint group projection and retained value checks. Separate logical counts from physical consumption in both directions. | Advance by 3 octets for each PLMN digit or derive a logical count of 1 from one compressed TAC. |
| CS-P4 · T1/T5/T6 | Split SOR update and acknowledgement. Check all selector cases for disjoint ownership. Show LD-U dominates every excluded shape attempt on both localized paths. | Secure remainder plus AP, or an inferred shape end taken from the enclosing record. |
| CS-P5 · T5–T8 | Simulate child entry, return and all failing steps. Compare EncSpec and DecSpec independently. Check path, first fault, depth, work, rollback and publication at each budget threshold. | A nested error leaks a partial child or a shared view changes the coverage charge. |

**Evidence.** Link the [28 sites](../../validation/nas/child-scope-v8.csv) to [static checks](../../validation/nas/nas-schema-mapping.md#child-scope-audit). The 96 TAI, 8 SOR guard, 34 SOR length and 8,192 MID cases examine distinct local claims. They do not establish full protocol validity, runtime refinement or mechanized proof. The SOR overlap and inner TAI boundary require explicit resolution before migration.

<a id="extent-proof"></a>
### 12.12 Joint length, count and boundary obligations · PROPOSED

Fix the [snapshot and joins](../../validation/nas/nas-schema-mapping.md#extent-audit), operation, carrier occurrence, branch, parent region, support and budgets. Relate the [generated actions](../../design/schema/encoding-rules.md#extent-rules) to an independent interpretation of the source. Separately check each interpretation against the release clauses. Record discrepancies before claiming migration.

| ID | Method and required result | Counterexample to reject or isolate |
| --- | --- | --- |
| LB-P1 · T0/T1 | Apply [LD-LB](../../design/schema/compilation-design.md#ld-extent) by case. Prove unique ownership, unit, width, availability and continuation for each direction. Resolve the [carrier](../../validation/nas/boundary-sites-v8.csv) at each call. | Reuse a direct IE end at a nested site or infer a missing prefix from zero. |
| LB-P2 · T2/T4 | Prove checked bounds equivalent to unbounded arithmetic. Establish exact inverse measurement for each selected interval. Check placement and complete coverage separately. | Start after a nibble, include a sibling, or accept the CE-18 gap. |
| LB-P3 · T3/T5 | Induct on remaining physical occurrences or unconsumed bits using the [invariant](../../design/schema/semantic-contracts.md#extent-invariant). Prove termination, whole items, exact handoff and suffix preservation for fixed and variable items. | CE-03/52 consume a QoS suffix, CE-32 consumes the next prefix, or a zero-width exhaustion step repeats. |
| LB-P4 · T0/T4/T6/T7 | Partition the finite key space. For every admissible send input prove a unique send row and recovery of its declared projection where reception is compatible. Separate absent, zero, ignored, reserved and receive aliases. | Infer one logical TAC from one compressed record, emit an alias, or demand byte identity after normalization. |
| LB-P5 · T5–T8 | Simulate success and every failing action against DecSpec and EncSpec separately. Test one below and at each positive budget threshold. Preserve LD-U, first error, position, charges, rollback and publication under §12.8. | A failed count retries by exhaustion, an excluded branch runs, or a failed write exposes its prefix. |

**Finite checks performed.** The following counts describe arithmetic or structural predicates only.

1. Expand the R4 defaults and cases of the [82 lengths](../../validation/nas/length-boundary-v8.csv). Exclude one absent prefix. For 104 present rows of width `w`, take lower bound `lo` (default 0) and upper bound `hi` capped by the field maximum. Deduplicate nonnegative `{0,lo-1,lo,lo+1,hi-1,hi,hi+1,2^w-1,2^w}` per row. Set `b=24`, `E=b+8L+d`, `d∈{-1,0,1}` in bits. Compare interval and exact integer containment with width, bounds and division before multiplication. Of 1,941 cases, 832 pass. No differences.
2. For 16 fixed strides in the [53 loops](../../validation/nas/container-end-v8.csv), compare repeated subtraction with exact fit at `n*strideBits+d` for `n=0..255` and the same offsets. Of 12,288 cases, 4,096 fit. No differences. For Extended CAG test four flag pairs and all content lengths 4..65,533. Fix the additional list to 7 octets when present. Compare removal of headers and that list with the branch equations in [PR #27](https://github.com/odango-chan/jiesheng-codec/pull/27). Of 262,120 cases, 49,143 fit. No differences. Other additional lengths and receive disposition remain open.
3. Enumerate [384 type/code pairs](../../validation/nas/partial-count-map-v8.csv). Check physical spans of the 224 mapped rows using minimum items for the variable list. Each of 112 receive aliases maps back to an ordinary key. Keep 32 ignored and 128 reserved rows separate. Enumerate 16 length codes in each rejected NSSAI layout. For extended length 5 the [guards](../../../examples/NAS/schema/nas_rules.proto#L4976-L5055) leave positions 2–4 uncovered. [PT-P1](#placement-proof) checks the corrected relation separately. Block unchanged v8 on that branch.

4. For each mapped row enumerate prior logical totals from 0 through the limit `H` (16 or 8). Compare truncating the logical projection with incrementally retaining physical items or a compressed run. Of 3,552 cases, 2,552 exceed the limit. No differences. Separately prove that terminal skips preserve the IE end and never count skipped bytes as parsed occurrences. For Extended CAG compare exact size 10 with declared size 11 at LCI=1, CAILI=0, A=4. Require an identified receive tail of 1 octet only in the latter case. This last pair is a proposed test.

Full release comparison, independent review, runtime execution and mechanized proof remain open.

<a id="placement-proof"></a>
### 12.13 Placement, conditional suffixes and local excess · PROPOSED

Assume checked extents, trusted profile facts and the [LD-PT](../../design/schema/compilation-design.md#ld-placement) admission conditions. Prove generic composition separately from the [NAS instances](../../validation/nas/nas-schema-mapping.md#placement-audit). A corrected row targets the standard, with a negative witness against the old predicate.

| Obligation | Required argument and falsifier |
|---|---|
| PT-P1 · T0/T1 | Establish coverage and uniqueness of directional keys and field bindings. Reject the CE-18 interior hole, duplicate keys and circular ends. |
| PT-P2 · T2/T3 | Induct on [ordered groups](../../design/schema/semantic-contracts.md#placement-invariant) at arbitrary offsets. Compare masks, absent versus empty, checked widths and final cursor. A shared pair must not advance twice. |
| PT-P3 · T4/T6 | Prove EncSpec independently by selected row and prefix measurement. Reject missing SD at 5, QFI alone and prohibited uplink flags before publication. Do not emit skipped input. |
| PT-P4 · T5/T7 | Prove DecSpec by owner depth and disposition. Vary bytes outside the owner. Require the same local outcome and unchanged sibling. Distinguish a retained prefix, discarded item and aggregate cut. |
| PT-P5 · T5–T8 | At the [receiver checkpoint](../../design/generic-codec/rust-runtime.md#rx-frame), inject truncation and one-unit budget deficits before each advance and skip. Compare first error, path, charges and rollback. No retry as excess. |

**Finite checks run.** For 8 types × 16 causes × 16 lengths, restrict to type 0 with causes 0–3 or type 1 with cause 3, lengths 1/4/5/8 and no mapping for cause 2. Of 2,048 keys, 18 select shapes. Four show gaps in v8 and zero in the candidate. The other keys are outside this structural check. Compare six QoS operations × remainders 0..4 against the three ordered suffix shapes (30 matches). Sum the supplied segment widths from the anchor in 32 positive vectors at offsets 0 and 3 (64 exact ends).

At starts 0 and 3, vary known width 1..32 octets, declared minus known −1..3, parent minus declared end −1..1 and exact versus local excess. Byte stepping and interval checks agree in 1,920 cases (640 pass). For prefixed CAG lists vary item and entry excess independently over 0..3 with a five-octet known item and four plain ID octets. All 16 span fixtures preserve the following sentinel. These are arithmetic and inventory checks. Independent review, procedure conformance, production tests and machine proofs remain open.

<a id="placement-scope-proof"></a>
#### 12.13.1 Directional admission witnesses · PROPOSED

Refine PT-P1–P5 using the [operation matrix](../../validation/nas/nas-schema-mapping.md#placement-scope) and [Load domain](../../design/schema/compilation-design.md#placement-domain). Assume validated carrier bounds and checked arithmetic. Compare independent EncSpec and DecSpec outcomes, including retained values, excluded spans, continuation and charges.

| Obligation | Proof target | Finite evidence run |
|---|---|---|
| PT-P2/P3/P4 · P07 | Induct over three LVs at arbitrary base. Prove adjacent distinct prefixes, no overlap and the same exclusive end as the sum of emitted widths. A shorter parent cannot borrow the next byte. | Enumerated 100 DNN lengths × 5 S-NSSAI lengths × 106 TAI lengths. All 53,000 opaque envelopes agreed with the offset equations. All 53,000 one-short limits failed with bytes still accessible beyond the bound. |
| PT-P1/P3/P4 · P09 | Prove the carrier binds direction uniquely. Require the flag law separately from tail presence. Show that the corrected relation rejects the v8 uplink witness. Recover the typed variant and tail without consuming another IE. | Two sites × three directions (including unknown) × eight types × two flags × five tail states (absent or 0/15/16/17 octets) × lengths 0..31. Of 15,360 tuples, seven match the exact structural oracle. With the same size checks the old predicate adds only Request, type 2, flag 1, absent tail, length 9. |
| PT-P1/P2/P4 · P05 | Prove absence of both targets for 00 independently of list completion. Apply [residual uniqueness](../../design/schema/semantic-contracts.md#residual-split). Compare projections for equal ends. A prefix or independent domain restriction must justify the chosen split. | For all 65,530 sizes E=4..65,533, 16,383 fit exact strides. In the separate relaxed model allowing zero IDs and arbitrary excess, 65,526 sizes have multiple splits. Even with positive counts, 65,522 sizes have at least two. Directly enumerated splits for E−4 up to 64. |

The P05 models overlap. These counts are not frequencies of valid messages. The P09 oracle assumes the IE has already been selected. P07 excludes content validation. PT-P5 still requires fault injection at each boundary, including a contradictory direction before access, a missing final octet and insufficient skip budget. Check first error and rollback without fallback. No mechanized proof, release-wide conformance or runtime result follows.

<a id="matrix-proof"></a>
#### 12.13.2 Branch coverage before retirement · PROPOSED

Use [49 branch groups](../../validation/nas/nas-schema-mapping.md#placement-matrix) with [the preceding three witnesses](#placement-scope-proof). These rows partition local schedule decisions under their stated assumptions. They do not enumerate all values, contexts or errors.

| Refinement | Required proof | Finite structural checks run |
|---|---|---|
| PT-P1/P3/P4 · P01 | Given an independently bounded filter end, prove a bijection between admitted presence patterns and exact remainders per operation. Compare old and corrected domains separately. Prove that context checks cannot add missing bytes. | Six operations × 16 counts × four patterns give 158 structural matches in 384 tuples. Of these, 94 modification tuples omit PQ in whole or in part. No procedure acceptance follows. |
| PT-P2/P3 · P02 | Compose the two nibble partitions, the contiguous fixed prefix and the five-octet delegated span. Prove byte coverage separately from mask applicability and IE length. | c=0..16, both masks 0..15 octets, t=0 or 7..112. All 465,664 segment sums agree with the end formula, including shapes excluded for send. |
| PT-P2/P4 · P03/P04 | Show that the next entry starts after the complete LV or local block even when excess values are dropped. Compare retained ranks separately. | 10,600 DNN/TAI length pairs preserve a sentinel. For five S sizes × block lengths 3..255, checked retained plus skipped spans when k≥1. |
| PT-P1/P4 · P06/P08 | Prove the residual relation functional only after a complete child. Test zero without a read and a one-short selected field without borrowing. | J=2..80, L=5..196, t=0..255 when residual positive. Of 3,074,048 probes, 8,374 fit. All 79 zero cases omit the list. P08 checks five S sizes × L=2..12. Ten fit. L alone collides at 5,6,9. |
| PT-P2/P4 · P10 | Prove no flag access on deletion. For updates compare the two independent indicators and the single physical record before applying nested receive policies. | 514 non-delete size shapes cover both extension states, absence or k=0..255. Mutated the selected list length by ±1. Count zero is a width test only. |

PT-P5 remains open for production fault injection. Vary the base, budget, child failure and bytes beyond the local end. Require identical physical ownership, first error, charged spans and rollback on the shared domain. For a corrected relation require the intended divergence and no silent fallback. Test procedure state, semantic masks, configured membership, delegates and receive projections independently.

<a id="six-proof"></a>
### 12.14 Refinement after removing C7 · PROPOSED

Target independent EncSpec, DecSpec and the [canonical schedule](../../design/schema/semantic-contracts.md#six-layout) for new declarations. Compare per direction and budget. Old formats and dispatch costs are outside the target. See the [NAS audit](../../validation/nas/nas-schema-mapping.md#six-audit) and [Rust design](../../design/generic-codec/rust-runtime.md#ordered-runtime).

| ID | Proof obligation | Counterexample |
|---|---|---|
| OC-P1 · T0–T3 | Prove order, end, scope, child completeness and termination uniquely determined per reachable guard and instance path. | Checking byte two before byte one changes the first fault if both fail. |
| OC-P2 · T2/T4 | Prove primary mask partition, read-only observation, neighbor preservation and one advance at all bases and legal widths. | A shared observer writes again or an atomic eight-bit read becomes two four-bit reads. |
| OC-P3 · T5/T6 | Simulate each §6 action in order. Prove values, output, rejection, pending diagnostic priority and first fault position independently. | Charging before the inner bound test can report an erroneous budget failure. |
| OC-P4 · T5–T8 | Match eight-dimensional requirements, coverage, reservations, cumulative use and peaks at every prefix. Test each positive threshold and one below for the first deficient dimension. | Equal bytes need not imply equal budget outcomes. |
| OC-P5 · T3/T8 | Induct on transaction nesting. Child commits remain reversible by ancestors. Keep diagnostics and charges. Publish only on root success. | A parent exit failure after child success leaks tentative bytes or facts. |

**Budget counterexample.** Give each entry, transition, predicate, historical active segment and processed bit one step. One selected octet in an illustrative historical schedule costs 1+1+1+1+8=12 (C7, predicate, segment, C1, bits). Direct composition costs 1+1+1+1+1+8=13 (C2, transition, C4, predicate, C1, bits). With other budgets sufficient, 12 steps distinguish them. This counterexample assumes those charges and is not a runtime measurement.

**Finite model run.** Compare event sequences from direct formulas and recursive construction for a synthetic exact region. C2 contains an eight-bit header, 0..2 four-bit items, an optional four-bit zero and an 8/16-bit tail. Use preselected branches and a shared small action executor. Vary base bit 0..7, two choices, two presence states, three counts and two directions. Charge one step plus processed bits per event, one model allocation unit per scalar and physical octets by union. These costs are local to the model.

All 11,072 comparisons met model expectations. Success and exact budget each contributed 192, single deficits 1,088, post-action aborts 1,824, simultaneous deficits 192, truncation or region crossings 7,488 and trailing data 96. Separately checked 256 offset ends from 32 historical vectors and 6,144 cases on three shared masks. An independent two-nibble journal model covered 6,144 cases (eight offsets, 256 values, rollback after zero or one write or success after two).

Full descriptors, dynamic selection, all recovery paths, holds and delegates, real memory peaks and execution of all 49 groups remain unverified. No mechanized proof, independent review or production validation is claimed.

<a id="minimal-proof"></a>
### 12.15 Minimum under fixed structural contracts · PROPOSED

Use [the six forms](../../design/schema/semantic-contracts.md#minimal-core) and [NAS witnesses](../../validation/nas/nas-schema-mapping.md#minimal-nas). Define the reference over independent declarations, directional rules and an explicit environment of allowed interface responses. Fix the new cost schedule before optimization. For every admitted input, continuation, environment and limit, relate the declaration and plan at each observable action. Require equal success and rejection domains and observations in both directions. An internal step may stutter only if it cannot charge, fail, affect a later action or publish. Compare external traces under the same responses.

| ID | Required proof | Distinguishing test |
|---|---|---|
| MC-P1 · T0/T1/T3 | Induct on definition height and then repeat rank. Relate imports, path, end, exports and parent restoration on all exits. | Two calls share a definition. Reusing the first frame leaks facts. Returning the ceiling loses a suffix. |
| MC-P2 · T2/T5–T7 | Prove length safety by subtraction and pointwise byte equality by index. Split absence, empty, exposed, retained and discarded cases. Limit replay to its domain. | 00 02, empty under exhaustion, stale borrow or discard followed by required replay. |
| MC-P3 · T0/T1/T4–T7 | Refine REL-P1–P6 by key dependency order. Match the selected entry, evidence, ownership, continuation and reverse key. | Short key vs miss, alias tie, known exclusion, failed selected branch or double debit for a peek. |
| MC-P4 · T3/T5/T6/T8 | Prove five local forms’ traces invariant under a change of external response. Exhibit two permitted responses that C10 distinguishes. Prove handoff refinement conditional on the interface including extent, purity, error map and cap. | Equal local input with different results or usage. Denied reservation invokes nobody. A short return never falls back. |
| MC-P5 · T0–T8 | Lift MC-P1–P4 through OC-P1–P5 by continuation induction. Simulate holds, eight dimensions, first failure and rollback at each prefix. | Underfund each demand by one, tie two dimensions, fail after child success, or move a charge before the bound check. |

**Finite check.** Two language grammars and five obligation IDs. Synthetic cases cover all 65,793 byte strings of length 0–2, 3,072 forward key cases, 24 reverse cases and duplicate rejection. Compare a flat schedule to a generator for two calls and a suffix in 2,448 runs with a shared executor, step limits 0–16 and optional ancestor failure. Two further witnesses distinguish external responses in Decode and Encode. The model uses one work unit per event plus copied bytes or mock child work, with two units reserved for a call.

For a zero-length child, a denied call and a denied return can share the same path and position. Compare the action as well. This checks selected finite schedules. It does not establish the general lower bound, real adapter behavior, all ledger dimensions, protocol coverage, Lean proofs or Rust refinement.

<a id="basis-proof"></a>
### 12.16 Structural irreducibility · PROPOSED

This refines §12.15 and the placement witnesses of §12.14 for [the revised C4 signature](../../design/schema/semantic-contracts.md#basis). The earlier schedules are historical experiments. Reuse their lemmas only after checking the changed result binding. Keep source truth independent of plan execution. Quantify over operation, binding, input, continuation, environment and all eight limits. Use identical external responses across comparisons.

Let D be an admitted directional declaration and L(D) its lowering. At every observable prefix relate the cursor and active ends, facts with presence and indices, ownership and coverage, staged values and masks, diagnostics, holds, usage and live state. Prove both inclusions of the observable trace sets. Internal table projections may be erased only if infallible, uncharged and incapable of changing future observations. Require independent Load rejection for unrepresentable declarations. Relate failures by stage, first action, rule, indexed path, location where defined, deficient dimension and state after unwind.

| ID | Required argument | Distinguishing context |
|---|---|---|
| IR-P1 · T0/T1/T4 | Prove unique directional guards, total maps on resolved results, lexical readiness and absence-safe joins. Prove the inactive row cannot evaluate a child. | Unknown, semantic-only evidence, forward cycle or an inactive missing key read by eager evaluation. |
| IR-P2 · T3–T7 | Split on guard fault, No and Yes. Fault uses the same prefix. No returns the same cursor and slot state. Yes invokes the child induction hypothesis once. Match inverse membership on send. | Absent vs present zero/empty, a charged peek, an excluded occurrence or an extra key probe. |
| IR-P3 · T1–T3/T5/T6 | Induct under the narrower C3 ceiling. Prove containment before every effect, exact or authorized tail, restoration and measured send prefix. | L=1 with a two-octet demand and an available sibling. Also test underfill and overflow of a one-octet prefix. |
| IR-P4 · T3–T6 | Induct over ordered C2 checks after the local tail, and over each finite projection. Keep first witness and visits after saturation. Refine streaming summaries on Keep and rollback. | Two violations, later malformed body, earlier local tail fault, parent tail after successful child, or early publication. |
| IR-P5 · T0–T8 | Substitute equivalent traces in C2, C3, C4, C6, typed calls and C10 under identical responses. Test every charge threshold and one below, ties, ancestor abort and cleanup. | Equal output with a changed attempt count, lost held allowance, moved charge or retained speculative fact. |
| IR-P6 · T0/T3/T8 | For each retained action show that the other restricted interfaces lack that effect, or supply a simulation. Audit parameters and helpers for a hidden evaluator. | Disallow replacing a C3 check with a late assertion, a C6 loop with a callback, or an external response with fabricated metadata. |

**Finite evidence.** A directional reference and a C4 row generator produced identical events and model observations in 1,344 Decode and 5,376 Encode cases. Vary Yes/No/unknown, empty or one-byte width, available extent, tail, two ordered checks, parent abort and budgets 0–6. Encode also varies absent, empty, zero and one. Both schedules share a small executor. Entry, guard and each check cost one step, access costs one plus size. A duplicate guard fails an otherwise successful absence with two steps.

Of 500 bounded reads at four bases, delaying the bound until after access changed 80 observations. Check 5,180 send measurements including counts 255 and 256. Compare 3,279 saturated folds with direct indexed counts, including excluded occurrences. The [NAS shape checks](../../validation/nas/nas-schema-mapping.md#basis-nas) exercise local equations only. The finite run does not cover full descriptors, short-circuit expression trees, every resource dimension, real calls, recovery or Rust. IR-P1–P6 are open. No mechanized minimality theorem follows.

<a id="closure-proof"></a>
### 12.17 Parameter closure and cost of composition · PROPOSED

Refine IR-P5/P6 using [closed domains](../../design/schema/semantic-contracts.md#closure), [Load checks](../../design/schema/compilation-design.md#ld-param), [execution sites](../../design/generic-codec/rust-runtime.md#closure-runtime) and [NAS cases](../../validation/nas/nas-schema-mapping.md#closure-nas). Keep the directional source relation and cost schedule independent of the implementation. Parameter closure is an admission theorem, not a claim that every existing source fits.

For a well-formed plan define Sites by traversing every typed edge and instantiating the fixed actions permitted at each owner. Include denied, exceptional and local recovery transitions. At runtime an action instance also carries its phase and physical path. Require every emitted effect to belong to Sites with one owner. Prove conversely that every required source action has a matching site on its selected path. This second direction excludes an implementation that simply refuses all work. Absence of an execution tag alone proves neither property.

| ID | Lemma and induction | Counterexample |
|---|---|---|
| CL-P1 · T0/T1 | Induct on the typed graph and phase dependencies. Check references, all tail edges, operator bounds and shared helpers. No parameter can create a call. | A tail that calls an ancestor or two references that double the unfolded cost at each level. |
| CL-P2 · T2/T4–T7 | Induct on ordered evidence and selected row. Prove boundary derivation, reverse admissibility, one acquisition per claim and no transfer on incomplete evidence. | A truncated key becomes a miss or a row consumes the same prefix again. |
| CL-P3 · T3–T6 | Induct on local tail and ordered checks, then finite projection length. Match first witness, visit charges and recoverable rule identity. | Early rejection from a streaming fold hides a later body fault. |
| CL-P4 · T3–T7 | Induct on the remaining physical count or extent. Match ranks before body, local rollback, retained values, terminal residual and outgoing identity permutation. | A bad first alias promotes a second. A terminal skip pays count debt or equal payloads mask a missing identity. |
| CL-P5 · T5/T6/T8 | Compose by continuation and checkpoint depth. Relate all eight budget dimensions, coverage, reservations, peaks, retained diagnostics, external trace and root publication at every prefix. | A helper probes twice, refunds a failed body, catches exhaustion or returns a tentative slot after ancestor failure. |
| CL-P6 · T0–T8 | For each proposed fusion, specialization or sharing, prove two-way trace inclusion for the same admitted observations and interface responses. Count graph and proof cases separately from execution costs. | Same bytes and node count with different first refusal, ownership, retained data or external calls. |

**Proof sketch.** Induct first on acyclic plan height including tail children. Use a nested decreasing measure for C6 and structural induction for expressions, ordered checks and bounded folds. At each step match the enabled action, its prerequisites and the entire demand. A denied charge matches before the effect. A local recovery matches the checkpoint and progress obligation. A terminal fault unwinds with identical spent usage. For C10 assume the same contracted response and bound. Silent projections may stutter only when total, uncharged and invisible to all continuations. Apply §16.4 of the semantic contracts separately to each direction.

**Finite evidence.** A synthetic checker accepts 108 data combinations, rejects 540 injected parameter operations and 540 invalid edge or shared-layer combinations, and tests 108 progress decisions. Compare a direct physical-prefix relation with an incremental ranked plan on seven symbols, lengths 0–4, count and exhaustion modes. All 5,602 event sequences match. A shared executor checks 68,917 budget cases and 1,450 ancestor aborts. Each non-fault event costs one model step. A probe covers one octet, a completed frame adds another and a terminal residual covers one. Check 3,069 outgoing order and capacity cases. Four mutations distinguish retained-only rank, incomplete key fallback, early exit and a duplicate probe. These counts describe different and overlapping test domains.

The finite checker exercises a toy subset. It does not execute the compiler, exhaust all operators, prove the full ledger, compare production performance or discharge CL-P1–P6. See [complexity assessment](../../design/generic-codec/grammar-coverage.md#complexity-audit).

<a id="quant-proof"></a>
### 12.18 Proof branches and budget counterexamples · PROPOSED

Use the [definition of R/E/A/F/K/P/B](../../design/generic-codec/grammar-coverage.md#measurement), [instance results](../../validation/nas/nas-schema-mapping.md#quant-nas) and [scalar budget lemma](../../design/schema/semantic-contracts.md#quant-observation). The reference is a controlled expression of common rules. The induction targets the new source contract. Historical budget matching is excluded.

| ID | Obligation | Required negative control |
|---|---|---|
| QM-P1 · T0/T1 | Prove the compared binding domains and evidence phases agree. Show coverage or list uncovered rows and faults. Distinguish a selector row from a joined combination. | Inflate the old count by Cartesian expansion or omit the invalid send pattern. |
| QM-P2 · T2–T4 | Prove each [inferred parameter](../../design/schema/language-design.md#quant-derive) unique at its use. For any unsupported inference give two interpretations with the same evidence. | A SIZE range selects LV, total length alone selects a suffix, or singleton syntax authorizes loss. |
| QM-P3 · T3/T5–T7 | Refine the directional relation by case and continuation. For the sampled P partition, distinguish the selection history and first rejection. Then split further by value, path, owner and residual when the conclusion depends on them. | Equal projected histories with a different wire key, bit mask, failure offset or discarded interval. |
| QM-P4 · T5/T6/T8 | Induct over each B prefix. Match the failed request, earlier usage, holds, peaks, live release and publication under exact threshold, one below and simultaneous deficits. | A funded absence becomes exhaustion. Equal totals hide an earlier debit. |
| QM-P5 · T0–T8 | Justify each shared proof by a simulation over its actual domain. Retain separate obligations for failed paths, ancestor rollback and contracted external effects. | Counting fewer syntax cases as fewer proven theorems without checking their premises. |

**Counting procedure.** For each operation collect distinct pairs of decision history and terminal class before budget injection. Separately, before every charged action collect the trace through that request and the successful selections strictly before it. Deduplicate equal prefixes within the fragment and operation. The sample yields 81 ordinary leaves in each model and 199 versus 245 refusal prefixes. P and B are different partitions. Do not add them to count theorems. The 225 one-sided refusals are input-budget witnesses, not 225 distinct prefixes. A repeated occurrence can visit one site several times.

**Status.** Input partitions and totals are reproducible finite observations. The two schedules share semantic actions and use a toy scalar debit model. Agreement at full funding is conditional on those choices. The comparison omits the remaining ledger dimensions, compiler specialization, repeated-body internals, external calls and full protocol evidence. It establishes neither a lower bound on proof effort nor a speedup. QM-P1–P5 remain open.

<a id="budget-proof"></a>
### 12.19 Budget refinement after constructor reduction · BR-P1–P5 · PROPOSED

Use the [versioned contract](../../design/schema/semantic-contracts.md#budget-contract). Fix an admitted Profile, direction, input, continuation and cost version. Quantify over reachable entry states, including outstanding holds, covered ranges and active ancestors. The reference is the independent directional specification with that cost version. The eleven-form comparison is a falsification experiment. A pass on it cannot discharge refinement.

| ID | Claim and proof method | Counterexample to retain |
|---|---|---|
| BR-P1 · T0/T1 | Prove the version, site map and ordering are total on the admitted domain. Derive requests from source facts. Show that specialization needs no future input. | Fuse two decisions by inspecting a later invalid length before the first charge. |
| BR-P2 · T2–T4 | Relate pending commits, cursor, occurrence, physical ownership, holds, usage, live state and peaks at matched logical sites. Induct on the finite plan and remaining repetition bound. Prove each silent interval terminates. | Same total, but a transfer was moved before a failing test. |
| BR-P3 · T5/T6 | For each direction prove the funded branch and the refused branch of each request. Check equality at the threshold, one below when positive, and simultaneous deficits by dimension priority. Preserve the fault before unwind. | For demands 1 then 1 versus a single 2, budget 1 leaves one prior debit only in the former. Both refuse. |
| BR-P4 · T3/T8 | Compose the return with an arbitrary admitted sibling. Reconcile frame release, rollback, no refunds, retained coverage and delegate settlement. Check specialization against ordinary composition and the source separately. | Both local results succeed at cost 1 versus 2. Budget 2 with a sibling costing 1 separates them. |
| BR-P5 · T0/T5/T6/T8 | For cross-version comparisons state exactly which observations are projected away. Publish aggregate checks and conditional trace evidence separately. Exercise success, ordinary rejection and exhaustion. | Matching all final scalar totals still permits a different first refused dimension or earlier publication. |

**Induction step.** At related states, derive equal next logical requests or equal ordinary terminals. Equal precharge state and ordered dimension tests give the same first failure or authorize both. In the former case prove no action effects and match cleanup. In the latter case preserve the relation after the committed debit and action, including ordinary faults. Apply the induction hypothesis to the remaining continuation. This requires the local simulation lemmas, not just monotone totals.

**Finite check.** From [the reconstructed rows](../../validation/nas/nas-schema-mapping.md#budget-audit), compare the two integer intervals for each input and check unsigned and signed sums independently. Vary validation order as a negative control. Moving width validation before presence on a malformed send can remove a witness. Require ordered absolute logs to verify the jointly refused prefixes. No vector proof follows from a scalar sweep. All five obligations remain open.

<a id="schedule-proof"></a>
### 12.20 ProfilePlan scheduling · PS-P1–P6 · PROPOSED

Refine [BR-P1–P5](#budget-proof) using the [schedule relation](../../design/schema/semantic-contracts.md#schedule-contract). For each admitted direction and phase, let S be the independent versioned source schedule and X a chosen physical binding. For every reachable related start, legal continuation and budget vector, require equal projected observations for S and X. Fix any authorized nondeterministic choices consistently or prove the specified refinement inclusion. Compare A with S independently. Agreement with A alone can preserve a shared error.

| ID | Required local argument | Falsifier |
|---|---|---|
| PS-P1 · T0/T1 | Prove the binding covers each required exit once. Preserve provenance, ownership, operand types, phase and support after DAG sharing. | Reuse a receive row on send or share occurrence state. |
| PS-P2 · T2–T4 | Prove A by structural induction. For B, factor two guard functions through a previously available key. Prove that the second projection is stable under the first child's admitted effects. | Two states with the same key require different second results after the first body. |
| PS-P3 · T2–T4 | For C, give the site map and a decreasing bound on silent progress. Split on every internal fault and branch, including untaken bodies. Prove aligned yields at each external boundary. | Specialization drops an absent transfer or reads a future byte. |
| PS-P4 · T5/T6 | Apply BR-P3 to every logical request before the next effect. Compare the ordered vector, failure dimension, site and committed prefix. | Bulk debit, changed check order or premature diagnostic. |
| PS-P5 · T3/T7/T8 | Compose by the length of the remaining block, then the bounded continuation. Check sibling exhaustion, parent failure, repetition, reservations and peak restoration rules. | Releasing a child refunds cumulative work, or the parent loses its high-water mark. |
| PS-P6 · T0/T8 | Bound table construction, cache sharing, resident bytes, scratch and execution separately. Require measured evidence for any performance claim. | Fewer entries but a larger table, deeper live stack or incomplete fallback binding. |

**B proof step.** Split on first refusal, first ordinary fault and first success. Only success reaches the second logical decision. Stability permits substitution of its projected result there. It does not permit an earlier debit or publication. For C use the same argument at every mapped site. An omitted step is admissible only under the silent-transition criterion. If both simulations give equality, transitivity through S relates A to the optimization. Two inclusions into a permissive S alone do not imply equality.

**Evidence boundary.** The [NAS comparison](../../validation/nas/nas-schema-mapping.md#schedule-nas) checks a finite projection. Its mutants exercise PS-P3/P4. It omits actual byte contents, allocation, holds, nontrivial peak state, external effects and independent validation of the charging model. All six obligations remain open. No mechanized proof is claimed.

<a id="storage-proof"></a>
### 12.21 Storage and reuse · ST-P1–P6 · PROPOSED

Use [U and the sharing contract](../../design/schema/semantic-contracts.md#storage-contract) and [PS-P1–P6](#schedule-proof). Fix a supported operation, source and cost version. Start from the independently admitted unshared meaning. Relate it to the tables by the **use path**, never the address of a shared record. Quantify over reachable callers, valid continuations, deficient budgets and arbitrary legal interleavings of separate invocations.

| ID | Obligation and argument | Negative control |
|---|---|---|
| ST-P1 · T0/T1 | Show every required site and exit has a well-typed representation. Prove the expansion recurrence by induction over topological order, including repeated uses of the same child. | Mark a definition visited and accidentally omit its second use or a standalone root. |
| ST-P2 · T0/T2 | Reverse each pooled reference. Recover typed constants and resolve per-site names and provenance. Prove structural equality after collision checks. | Equal option text with different enum types, or a collision that selects another key. |
| ST-P3 · T3/T4 | Prove a body lemma parameterized by imports, direction, ceiling, checkpoint and continuation. Instantiate it separately at every use. Prove the binding supplies the parameters. | Read an untagged instance with the tagged caller's header or reuse a stale parent end. |
| ST-P4 · T2/T5/T6 | Compare an inline leaf to its explicit owner at each prefix, including absent and truncated paths. Check bit partition, first failure and retained charges. | Read a later byte eagerly because coordinates are contiguous. |
| ST-P5 · T3/T7/T8 | Prove separation of immutable tables from both call states. Preserve rank, scope, rollback and ledger under nested calls and interleaving. | Cache a cursor in a shared body or charge two visits once. |
| ST-P6 · T0/T8 | Check range arithmetic and layout on the target. Reconcile table lengths, reachable attachments, shared allocations and live build buffers with measured capacity. | Count only an index, omit its payload, or multiply a common allocation by the number of handles. |

For a leaf, ST-P2 and ST-P4 recover the next action. For a parent, apply ST-P3 to each smaller child with the current imports. For repetitions induct separately on the remaining finite bound. Resume the caller under the original continuation and use PS-P4 for every refused prefix. ST-P5 permits reuse of the lemma across visits, never reuse of a prior result. This is a proof plan. [The NAS counts](../../validation/nas/nas-schema-mapping.md#storage-nas) check structural premises only. All six obligations remain open.

<a id="residual-proof"></a>
### 12.22 Residual rule payloads · RP-P1–P6 · PROPOSED

Use the [binding contract](../../design/schema/semantic-contracts.md#residual-contract) and [Load procedure](../../design/schema/compilation-design.md#ld-residual). Fix source, Profile, cost version, operation and reachable use. Compare independent pre-lowering judgments with the decoded representation. Quantify over continuations and budgets, including refusal at each charge. Reuse ST-P1–P6 and the schedule lemmas.

| ID | Required argument | Negative control |
|---|---|---|
| RP-P1 · T0/T1 | Induct on reachable dependency edges. Preserve IDs, support, delegation and rejection. Prove that excluded metadata cannot supply a wire operand. | A hidden edge reaches an applicability-only rule. |
| RP-P2 · T2/T3 | Substitute only fixed operands. Compare measure, direction, bounds and first failure at each use. | A constant width suppresses a truncation check. |
| RP-P3 · T2/T4 | Prove the coordinate map bijective on the declared product. Decode each bit against the source relation. Prove implication polarity, shared inputs and unset states. | A necessary condition becomes sufficient or an unbound member disappears. |
| RP-P4 · T3/T5 | Prove decision availability before consumption separately from complete-state validation. For every partial key preserve unknown, fallback, inverse selection and precedence. | Two completions permit different branches. |
| RP-P5 · T4/T6 | Induct on recovered children. Match every step, terminal boundary, cursor and rollback. Use a child interface lemma at each explicit exit. | A local match skips a child error or consumes a marker. |
| RP-P6 · T7/T8 | Simulate both operations at every cost prefix. Bound table construction and indexing. Account for live fallback data. | A bitmap reports a later error first or is counted without its retained expression. |

Compose RP-P1 and RP-P2 at Load. Use RP-P3 only at sites justified by RP-P4. Lift the result through RP-P5 and compare resource traces with RP-P6. The [finite NAS checks](../../validation/nas/nas-schema-mapping.md#residual-nas) cover complete assignments only. They establish neither a scheduling theorem nor an implementation result.

<a id="availability-proof"></a>
### 12.23 Predicate availability and scheduling · AV-P1–P6 · PROPOSED

Fix an admitted use, operation, ordered source expression, imports and cost version. Compare the [availability contract](../../design/schema/semantic-contracts.md#availability-contract) against independently decoded control edges for every reachable prefix. A full value oracle only covers the total-input subcase of RP-P3.

| ID | Proof method | Counterexample |
|---|---|---|
| AV-P1 · T0/T1 | Resolve each operand and every actual import to exactly one typed producer. Prove frame correspondence by induction on calls. | Two live ancestors have the same declared type. |
| AV-P2 · T2/T3 | Prove that definitely published facts hold at each demand by induction over guarded edges, joins, iteration and rollback. | Reading a child after its absence was established. |
| AV-P3 · T2/T5 | Induct on ordered expressions. Compare demanded operand sequence, short circuit, first Unknown, result and denied charges. | Eager evaluation of a protected right operand. |
| AV-P4 · T3/T4 | Compare target vectors and wire actions over each reachable completion. Break cycles only with an independent extent or discriminator proof. | One shared block Boolean activates mutually exclusive members. |
| AV-P5 · T4/T6 | Prove each operation independently. Show that measurement terminates without using its own output. Check tagged framing independently of applicability. | A relation generates a missing tagged value or a derived prefix selects itself. |
| AV-P6 · T7/T8 | Relate cached and uncached visits under all budgets. Preserve occurrence identity, exits, retained costs and invalidation. | A previous list item or rolled-back frame supplies the next answer. |

Compose AV-P1–P3 before RP-P4. Apply AV-P4 and AV-P5 at consumers and AV-P6 at sharing boundaries. The [NAS checks](../../validation/nas/nas-schema-mapping.md#availability-nas) exercise finite models. Physical reachability, full budgets and implementation refinement remain open.

<a id="cycles-proof"></a>
### 12.24 Dependency cycles and independent evidence · DC-P1–P6 · proposed

Fix a Schema version, operation, support domain, receiver role, cost version and admissible invocation. Use the [decision contract](../../design/schema/semantic-contracts.md#cycles-contract) and [Load analysis](../../design/schema/compilation-design.md#ld-cycles). For each reachable guarded prefix, require a justified next action or a specified exit. For unchanged semantics prove equality to the independent directional specification for every budget. Compare result, progress, committed state, first error and path, retained charges and fallback. A change of domain needs a separate Profile argument.

| ID | Proof plan | Negative witness |
|---|---|---|
| DC-P1 · T0/T1 | Induct over calls and ordered operands. Map each actual mandatory wait to a graph edge or a proved prerequisite path. Preserve direction, guard and iteration identity. | Dropping the containing slot hides a child dependency. |
| DC-P2 · T2/T3 | Check mutual reachability within components and acyclicity of the condensation. Include self-edges. Prove each pruned guard unsatisfiable at the same instance. | Merging callers connects unrelated occurrences. |
| DC-P3 · T3/T4 | Apply the equal-prefix test to every admitted completion. Prove bound ownership, publication and unique advancement before splitting observation from interpretation. | A valid length with two possible selectors. |
| DC-P4 · T4/T6 | For Encode prove structural descent for measurement from input alone. Show the derived prefix agrees with the emitted extent before commitment. For Decode derive the bound independently from the frame. | A size calculation queries the selection controlled by that size. |
| DC-P5 · T5/T7 | Give each residual wait a strictly smaller prerequisite rank. Compose by rank and bounded iteration. Simulate the source checkpoint sequence including refusal, truncation and rollback. | A late validation changes the first failure or charges twice. |
| DC-P6 · T0/T8 | Per Profile compare the old and proposed domains against independent clauses. Partition changed inputs by sender obligation, receiver action and canonical projection. | A send prohibition becomes a mandatory receive branch. |

Apply AV-P1–P3 before DC-P3. Use DC-P4 with AV-P5 and DC-P5 with AV-P6. A graph with no cycles can still read an absent value. [NAS evidence](../../validation/nas/nas-schema-mapping.md#cycles-nas) checks finite graphs and candidate vectors. It excludes production execution, unbounded proofs and approval of changed domains.

<a id="presence-proof"></a>
### 12.25 Directional presence · PRS-P1–P6 · PROPOSED

Refine DC-P6 under [the semantic contract](../../design/schema/semantic-contracts.md#presence-contract). Fix the source and standard editions, active path, role, operation, resource model and observable boundary. Let D be the stated finite or symbolic input domain. Let S and T be the old and proposed accepted subsets of D. Let W be the independently extracted allowed set for the stated effect. A partial reading supplies positive and negative witnesses, not a closed W.

| Goal | Method | Refutation |
|---|---|---|
| PRS-P1 · T0 | Map each source binding to its actual occurrence and clause. Distinguish message, nested tag and inner branch. Prove ancestor guards before comparing a child. | A list length is demanded outside the selected list. |
| PRS-P2 · T1/T4 | Enumerate both target states per active predicate. For each excluded cell show the exact directional obligation. Check joint feasibility with sibling guards and legal header values. | A required prerequisite is impossible for every permitted cause. |
| PRS-P3 · T3/T4 | Induct over bounded observations in precedence order. Publish only effective facts. For equal effective inputs prove equal static diagnostics under the same profile. | An ignored duplicate changes a later branch or a missing value becomes zero. |
| PRS-P4 · T6 | For each structural input quantify over compatible procedure states. Supply witnesses for every admitted shape and coverage for every state-specific permission on the claimed projection. | Two endpoints require different sender choices with identical visible selectors. |
| PRS-P5 · T5/T6/T7 | Compare S minus T and T minus S separately with W. For recovery compare sets of allowed actions, raw spans, effective values and consumption. Restrict round trips to compatible domains. | Equal counts hide a swap or a local ignore becomes whole-message failure. |
| PRS-P6 · T8 | Repeat after source migration. Simulate observation, first failure, cost prefix and rollback for every budget cut on unchanged paths. Justify each changed outcome by its witness. | Correct final membership with a speculative read or double charge. |

For a closed W prove both T ⊆ W and W ⊆ T on D. For partial evidence record a violation if a required witness is absent or a forbidden witness is accepted. Leave remaining cases open. Mutate one implication, one effective-value gate and one parent guard separately. Require detection by the corresponding witness. [NAS comparisons](../../validation/nas/nas-schema-mapping.md#presence-nas) are finite design evidence only. They do not discharge path reachability, all procedure states, binary correctness or execution refinement.

<a id="joint-proof"></a>
### 12.26 Joint satisfiability and path reachability · JS-P1–P6 · PROPOSED

Use the [site semantics](../../design/schema/semantic-contracts.md#joint-contract), [compilation checks](../../design/schema/compilation-design.md#ld-joint), [encoding rule](../../design/schema/encoding-rules.md#joint-encoding) and [runtime contract](../../design/generic-codec/rust-runtime.md#joint-runtime). Extend PRS-P1–P6 and DC-P1–P6. Absence of cycles says nothing about membership. Assume resolved types, explicit units, bounded regions and a fixed operation. Record whether each projected set is exact, an upper bound, a lower bound or a scenario. Mixed approximations support scenario results only.

| ID | Gate | Claim and falsification test |
|---|---|---|
| JS-P1 | T0–T1 | Map each source occurrence, predicate and parent to a scoped variable. Preserve direction and raw versus effective values. Swap sibling item scopes and require a mismatch. |
| JS-P2 | T2–T3 | Prove selector exclusivity and conditional coverage. Show the sum of item widths and remaining sibling widths fits the declared measure. Test zero count with a live wrapper, truncated items and maximum plus one. |
| JS-P3 | T3–T4 | Prove the join preserves exactly the shared keys. For each claimed member construct a parent extension. For exclusion show the upper bound has no member under that polarity. Try a live parent and child with incompatible selectors. |
| JS-P4 | T4 | Check satisfiability with the target both forced and suppressed. For each inconsistency retain a conflicting subset. Remove each premise before claiming minimality. Separate disabled parents from forbidden children. Test a missing mandatory alternative. |
| JS-P5 | T4–T7 | For each revision compare both directional differences against an independent specification. Project switch sets only after proving factor interfaces complete. Require a counterexample when one of a coupled pair is omitted. Test send and receive independently before round trips. |
| JS-P6 | T5–T8 | Relate general and specialized execution on covered inputs and the fallback elsewhere. Match value, cursor, bounded recovery, first error, charge prefix and rollback for every budget cut. Mutate a child to consume its outer remainder. Require detection before sibling publication. |

For JS-P3, project any concrete derivation to its parent and child tuples. This gives the forward inclusion. For the converse, induct over the layout. Combine extensions only when they agree on every shared observation. For a list, induct over the count and carry the remaining bound. For a choice, supply a unique selected branch or an authorized empty case. Opaque callees need independent extent and failure contracts. A missing extension keeps the result open.

The [NAS experiment](../../validation/nas/nas-schema-mapping.md#joint-nas) supplies finite witnesses and counterexamples. Rebuild with independently extracted declarations and procedure domains. Recheck the parent key sets after changes. The experiment discharges no machine proof, implementation refinement or whole-design gate.

<a id="extent-proof"></a>
### 12.27 Extent and return proofs · EX-P1–P6 · PROPOSED

Use the [site model](../../design/schema/semantic-contracts.md#extent-contract), [capacity rule](../../design/schema/encoding-rules.md#extent-encoding), [loader](../../design/schema/compilation-design.md#ld-extent) and [runtime](../../design/generic-codec/rust-runtime.md#extent-runtime). Extend JS-P1–P6. Fix operation, occurrence, units, direction, recovery policy and resource limits. Require an independent account of which bytes each constructor owns.

| ID | Gate | Required result and negative control |
|---|---|---|
| EX-P1 | T0–T2 | Reconcile wire and value lengths across all framing forms. Prove the prefix representable before narrowing. Mutate the LI width and add a phantom tag to a tagless occurrence. |
| EX-P2 | T2–T4 | Show every concrete extent belongs to its upper approximation. For exact sets construct a value for each length. Join correlated alternatives on common observations. Swap a selector or fill a length gap and require detection. |
| EX-P3 | T3–T4 | Prove count conversion, body cardinality and the shared lower bound including suffixes. Test maximum, maximum plus one, zero, ignored aliases and two lists competing for one region. |
| EX-P4 | T3–T5 | For two compatible continuations of an authorized prefix, prove identical next reads, charges and exits. At a direct cut prove identical return positions. Hide an inner LI, reverse adjacent widths or give the first child the parent end. |
| EX-P5 | T5–T7 | Prove independent Decode containment and Encode measure/write agreement. Prove progress by remaining space or decreasing count. Test local ignore beside a following sibling. Compare round trips only on the declared common domain. |
| EX-P6 | T1–T8 | Under each declared assumption compare generated and explicit guards. Preserve value, first fault, cursor, cost prefix and committed state for every resource cut. Mutate early allocation and move a check ahead of its authorizing evidence. |

For EX-P2 induct over constructors. Addition is sound by projecting both child derivations. Completeness requires a shared environment and compatible witnesses. For repetition use induction on the physical count. For EX-P4 split a collision by the earliest legal observation. If no such observation exists, retain the ambiguity as an admission failure. For EX-P5 use independent arithmetic over mathematical naturals and prove the checked machine operations refine it.

The [NAS ledger](../../validation/nas/nas-schema-mapping.md#extent-nas) compares two evaluators of common formulas. It supplies bounded evidence. It cannot certify an unobserved delegate, receiver policy, full protocol domain or implementation. No proof status changes.

<a id="rebuild-proof"></a>
### 12.28 Proof of reconstruction · RB-P1–P6 · PROPOSED

Fix a source snapshot, [expansion](../../design/schema/compilation-design.md#ld-rebuild) version, permitted use sites and [execution contract](../../design/schema/semantic-contracts.md#rebuild-contract). Let F denote full declarations and R their reduced form. Prove equality of admitted domains and of observations for every admitted environment, operation, input, starting budget and permitted continuation. Compare load rejections separately. A protocol correction requires a separate domain difference. Never hide one inside equivalence.

| Obligation | Claim and falsification test |
|---|---|
| RB-P1 · T0–T1 | Expansion is deterministic, finite and independent of erased data. Vary every erased body while holding R fixed. Reject unresolved owners or version drift. |
| RB-P2 · T1–T4 | Induct on ordered typed trees and linked environments. Preserve scope, units, readiness, binding identity, CHOICE exclusivity and termination. Delete a named target or a count minimum. |
| RB-P3 · T3–T5 | Decode preserves authorized reads, occurrence order, selected arms, recovery and parent limit. Truncate each interval and append a sibling outside the child. |
| RB-P4 · T3–T4, T6 | Encode preserves independent measures, presence, explicit zero, bounds, bytes and failure atomicity. Supply a conflicting length and inject a late parent fault. |
| RB-P5 · T5–T7 | Induct on the admitted prefix. Match requests before effects, including simultaneous exhaustion. Compare failure site, retained usage and rollback. Extend successful returns with arbitrary siblings. Use round trips only as a corollary. |
| RB-P6 · T8 | Relate every lowered Rust execution to the reference independently. Bound expansion, allocation and silent transitions. Perturb sharing and source maps. Reject stale plans and compare first errors on failing loads. |

**Composition.** First prove that expansion of R and normalization of F yield the same relation, including origins. Then use a common deterministic lowering or prove a simulation for each independent lowering. At each step split on authorization, refusal, admitted failure and success. A refusal has no effect. An admitted failure keeps its charge. A return passes the remaining allowance to the related continuation. Preserve the decreasing measure across any internal steps.

**Evidence limit.** The [NAS comparison](../../validation/nas/nas-schema-mapping.md#rebuild-nas) checks one finite source projection, scalar functions and selected event paths. The event templates share a tariff. An independent reference, invalid-source campaign, full directional byte semantics and Rust refinement remain open. No obligation is marked proved.

<a id="syntax-proof"></a>
### 12.29 Compact PB and object relations · SY-P1–P6 · PROPOSED

Fix the full source, candidate imports, a default revision, permitted directions and error policy. Compare the [typed projection](../../design/schema/semantic-contracts.md#syntax-contract) under the same execution contract. Keep intended changes to protocol validity in a separate comparison. Denote unavailable evidence separately from all values. Require the following obligations before extending a field-level result to executable plans.

| ID | Obligation and negative control |
|---|---|
| SY-P1 · T0–T1 | Compile both descriptor sets independently. Map qualified fields, numbers, types, labels, real groups, reserved ranges and explicit defaults. Test quoted delimiters, nested aliases, synthetic optional groups and conflicting imports. |
| SY-P2 · T1–T4 | Prove expansion unique and total on the admitted domain. Preserve zero, absence, wire role, order, unit and nearest scope. Inject a duplicate binding, an unresolved delegate and a changed list lower bound. |
| SY-P3 · T4 | Compare each component constraint with its truth relation. Prove key acquisition separately. Compare each object set with all candidate members including absence in both directions. Test empty results, duplicate keys and many-to-one aliases. |
| SY-P4 · T2–T5 | Induct on bounded regions. Show the same read intervals, marker handling, progress, ignored bytes and parent return for each prefix. Move the discriminator into the next region and truncate a named child. |
| SY-P5 · T6–T7 | Prove independent measurement, emitted identifiers and inverse member selection. Compare conflicting supplied values and an ambiguous inverse. Establish round trips only inside the admitted domain. |
| SY-P6 · T5–T8 | Relate lowered executions at each logical request. Quantify over budgets and continuations. Compare retained usage, first error and origin, rollback and publication. Fail a parent after a successful child. Bound static expansion separately. |

**Evidence.** The [finite comparison](../../validation/nas/nas-schema-mapping.md#syntax-nas) exercises field parsing, expansion, known-guard algebra and finite keys. Its generated lines and parser share conventions. Descriptor compatibility, independent semantic oracles, complete traces and Rust refinement remain open. Compose with [RB-P1–P6](#rebuild-proof) after discharging these assumptions. No machine proof is claimed.

<a id="inherit-proof"></a>
### 12.30 Inheritance and header preservation · IH-P1–P6 · PROPOSED

Fix the source, compiler and default revisions. For every entry, direction and admitted site, compare the [inherited declaration](../../design/schema/semantic-contracts.md#inherit-contract) with its explicit reference. Require equivalent load admission and separately preserve reported conflicts. Assume a valid source map for distinctions absent from the serialized descriptor. Test that assumption by removing one explicit zero and one nested alias.

| ID | Claim and falsification |
|---|---|
| IH-P1 · T0–T1 | Preserve module and class identity, field shape, reservations, explicit presence, oneof groups and PB observations. Substitute a wrapper for a scalar and compare bytes and access. |
| IH-P2 · T1–T3 | Expand a prefix exactly once on a matching signature. Change a tag or half-octet order. Reject binding drift before publication. |
| IH-P3 · T2–T4 | Resolve each endpoint in its own unit and caller. Prove independence from sibling overrides. Widen a use, change a type revision, remove an explicit suppression and require revalidation. |
| IH-P4 · T3–T5 | Induct on authorized Decode prefixes. Preserve the selected frame, effective guards, read ranges and recovery. Truncate before each boundary and append an unrelated sibling. |
| IH-P5 · T3–T4, T6–T7 | Prove independent Encode measurement and representability. Compare output and failure on overflow or conflicting length. Establish round trips only on the supported domain. |
| IH-P6 · T5–T8 | For all initial budgets and continuations compare event identity, paid prefix, first refusal or ordinary fault, cursor and publication. Interleave calls with different bindings and test late parent rollback. |

[CI and finite probes](../../validation/nas/nas-schema-mapping.md#inherit-pb) supply evidence for a fixed toolchain and local models. They narrow the open [SY obligations](#syntax-proof) for this candidate. They provide no proof of equivalence for arbitrary descriptors, Rust or all platforms. Only a complete simulation may discharge the execution claims.

<a id="surface-proof"></a>
### 12.31 PB source and toolchain observations · PB-P1–P6 · PROPOSED

Fix the source version, import closure, policy, generators and tool configurations. Use an independent original descriptor as the reference. Quantify over supported declarations and directions. Keep rejected inputs in a separate domain. Use the [surface relation](../../design/schema/semantic-contracts.md#surface-contract) before applying [IH](#inherit-proof).

| ID | Obligation and falsification |
|---|---|
| PB-P1 · T0–T1 | By cases on absent, framed and unframed slots, prove unique extraction and preservation of every supplied parameter. Mutate an empty marker and a zero endpoint. |
| PB-P2 · T0–T2 | Preserve host shape and generated field access. Compare member types and serializations. Change a scalar to a wrapper, move a member into a group and remove explicit presence. |
| PB-P3 · T1–T4 | Classify each conflict by earliest observable stage. Require owner and cause. Test repeated paths, two roles, wrong tag width and a missing discriminator. Preserve unsupported status. |
| PB-P4 · T3–T5 | Induct over authorized Decode transitions with equal observations. Preserve effective selectors, read bounds, local ignore, recovery and the first failing event under truncation. |
| PB-P5 · T3–T4, T6–T7 | Independently simulate Encode measurement, range checks and publication. Preserve explicit zero, absent arms and overflow. Restrict round trips to the supported domain. |
| PB-P6 · T5–T8 | For every continuation and budget, preserve event identity, charge order, cursor, rollback and publication. Perturb priority and fail a parent after a child returns. Relate generated bindings and runtime separately. |

[Tool probes](../../validation/nas/nas-schema-mapping.md#surface-nas) are finite evidence. Definition lookup also depends on workspace layout, indexes and server version. Record target URI and symbol location. Never infer protocol correctness from navigation, generated code or a shared normalizer.

<a id="bit-proof"></a>
### 12.32 Bit inference and mask ownership · BT-P1–P6 · PROPOSED

Fix the [effective layout relation](../../design/schema/semantic-contracts.md#bit-contract), profile mapping, import closure, declaration order, region origins and budget policy. For every admitted site and activation compare against the original explicit description. Prove the following independently of the converter. Keep rejection cases outside the admitted domain.

| ID | Obligation and negative witness |
|---|---|
| BT-P1 · T0–T2 | Preserve the host shape and complete code map. Check single-bit Boolean prerequisites. Narrow an enum to the named-code floor and mutate an absent MSB to explicit zero. |
| BT-P2 · T1–T3 | Induct on declarations with an anchor reset case. Show each ordered bit list is unchanged. Exercise a gap, a reordered flag and a crossing followed by an unanchored LOW field. |
| BT-P3 · T3–T4 | Prove one active writer per bit and bounded fixed masks. Intersect numeric selector sets under the same scope. Mutate an alias to enable both arms and remove a nonzero fixed region. |
| BT-P4 · T5 | Prove extraction independently by bit index for every authorized prefix. Vary relative origins, omit a predecessor and truncate at each touched octet. Preserve range and local recovery. |
| BT-P5 · T6–T7 | Prove representability checks, scatter, untouched bits and publication independently. Try a value just outside the width. Establish round trips only in the supported domain. |
| BT-P6 · T5–T8 | For all budgets and continuations preserve event order, charged prefix, first error and parent rollback. Double-charge a carrier or reverse priorities. Refine fragments to bounded runtime operations. |

[Finite NAS checks](../../validation/nas/nas-schema-mapping.md#bit-tests) cover one snapshot, physical masks and local event models. They do not discharge the universal quantifiers or establish a Rust refinement.

<a id="scalar-proof"></a>
### 12.33 Common scalar options and role reconstruction · SC-P1–P6 · PROPOSED

Fix the profile version, source and target declaration graphs, complete registry, import closure, directions and resource schedule. Let E expand [U](../../design/schema/language-design.md#scalar-author) under [loader admission](../../design/schema/compilation-design.md#ld-scalar). Require `E(U(P)) ≡ P` for the admitted migration domain and `E(E(x)) = E(x)` on canonical facts. Composition with the earlier bit and inheritance obligations then relates the migration to the snapshot. The target observation is the [ordered trace](../../design/schema/semantic-contracts.md#scalar-contract).

| Obligation | Required argument and falsifier |
|---|---|
| SC-P1 · T0–T1 | Construct a bijection preserving package, declaration, tag, reserved ranges, labels, real alternatives, generated API and use-site identity. Mutate a tag or insert a scalar wrapper. Check descriptor and stub witnesses separately. |
| SC-P2 · T1–T2 | Prove unit checking, exact arithmetic and preservation of the accepted value set. Vary a padded bit string, a multibyte element, empty size, zero width and overflow. Reject unit confusion before execution. |
| SC-P3 · T1–T4 | Show that each omitted role has unique evidence and preserves the original predicate under every operand valuation. Remove or duplicate a binding, switch direction or weaken the relation. Check unknown operands and absent versus present-empty. |
| SC-P4 · T2–T4 | Prove equal relative anchors, masks, element order and active child windows by layout induction. Vary short parents, shared bits, guards, aliasing, selector scope and count transforms. Change an import and check invalidation. |
| SC-P5 · T5–T7 | Couple Decode and Encode steps by the original event sequence. At each cut preserve budget, failure ordering, cursor, recovery and uncommitted state. Test truncation, invalid values, repeated charging and priority reversal. Restrict round-trip claims to the supported fidelity domain. |
| SC-P6 · T0–T8 | Compose expansion, plan sharing and [runtime refinement](../../design/generic-codec/rust-runtime.md#scalar-runtime). Check every entry path with an independent observer. Inject a stale compiled dependency and a late publication fault. Require no visible partial output. |

[Finite evidence](../../validation/nas/nas-schema-mapping.md#scalar-tests) covers concrete declarations, known guard operands and local traces. Closure requires a proof or an explicit bounded claim per obligation. Successful navigation does not establish wire semantics. No obligation is marked proved.

<a id="rel-proof"></a>
### 12.34 Rule associations and selector scope · RL-P1–P6 · PROPOSED

Fix a closed registry and import graph, reviewed migration inventory, native descriptor identities, supported use paths, directions and budgets. Compare explicit and expanded declarations using [the association relation](../../design/schema/semantic-contracts.md#rel-contract). First establish local equivalence for every active occurrence. Lift it by composition over the ordered layout, then by simulation of the shared plan.

| Obligation | Claim and falsification |
|---|---|
| RL-P1 · T0–T1 | Prove complete typed target joins and preservation of host identity. Delete or duplicate a rule. Change an owner or replace a real group with a synthetic one. Require [admission](../../design/schema/compilation-design.md#ld-rel) to fail before publication. |
| RL-P2 · T1–T4 | Compare row scan with both lookup directions for each resolved key and active scope. Preserve tag, payload, presence, guard, fallback and unresolved outcome. Swap same-type members, drop a zero code or substitute a tag. |
| RL-P3 · T2–T4 | Prove [measure and count](../../design/schema/encoding-rules.md#rel-encoding) equality for defaults and cases. Vary the direction, count origin, constant, alternate list, width and absent alias. Require equal parent authorization and progress. |
| RL-P4 · T3–T5 | Couple Decode by authorized reads, active branch, value, cursor, first diagnostic and local recovery. Truncate every prefix. Add a following sentinel and shorten only the child. |
| RL-P5 · T3–T4, T6–T7 | Independently couple Encode by selected key, measured input, conflict checks and emitted bytes. Vary an explicit zero, mismatched arm, oversized value or conflicting length. Limit round trips to the supported fidelity domain. |
| RL-P6 · T0–T8 | Preserve event order, charges, source attribution, rollback and [execution identity](../../design/generic-codec/rust-runtime.md#rel-runtime) through sharing. Invalidate a stale target and inject failure at every charge and commit point. Compare independent traces. |

The [NAS run](../../validation/nas/nas-schema-mapping.md#rel-tests) provides bounded witnesses. The comparison uses a shared observer for several slices. It does not close protocol conformance or independent implementation refinement. All obligations remain open.

<a id="field-proof"></a>
### 12.35 Eliminating the aggregate field option · FD-P1–P6 · PROPOSED

Establish the [expansion contract](../../design/schema/semantic-contracts.md#field-contract) for supported modules. Fix version, import closure, rules, direction, use instance and initial budget. Read the source explicitly. Expand the candidate from its own descriptors. Check migration completeness with an independent inventory. Prove occurrence lemmas first. Induct over ordered composition and bounded repetition. Lift through shared plans by simulation. All obligations remain open.

| ID | Claim and falsification |
|---|---|
| FD-P1 · T0–T1 | Expansion is a deterministic partial function. Compare types, tags, real choices and host presence. Add competing authorities, remove an owner override or change rule kind. Distinguish invalid sources from valid but inequivalent migrations. |
| FD-P2 · T1–T3 | Preserve domain owner, origin and authorized window separately. Split on fixed, measured, unique remainder and unknown bounds. Challenge per-field rounding with shared masks, spare bits and unknown ends. |
| FD-P3 · T2–T4 | Preserve active list size domains, order, duplicates, count maps and stop criteria. Challenge absence, empty lists, zero-length elements, adjacent minima, overflow, constants and suppressed aliases. The profile must establish the link between REQUIRED and nonemptiness separately. |
| FD-P4 · T3–T5 | Simulate Decode on arbitrary prefixes and parent regions. Compare values, presence, disposition, cursor and first error. Drop SOURCE, change code zero or let an unknown delegate consume a successor. |
| FD-P5 · T3–T6 | Independently prove the Encode domain, measure, bits and failure atomicity for arbitrary supplied structures. Include conflicting counts and incompatible arms outside the image of successful Decode. |
| FD-P6 · T6–T8 | Compare resource traces, first error and rollback at each budget cut. Prove shared types cannot leak overrides across uses. Relate each path to host and runtime refinement. |

[Finite evidence](../../validation/nas/nas-schema-mapping.md#field-tests) covers selected inputs. The shared Go engine may accept the same erroneous interpretation on both sides. Tests do not prove external protocols, all invalid inputs, cross-version loading or Rust refinement.

<a id="keys-proof"></a>
### 12.36 Rule keys, size domains and order · BK-P1–P6 · PROPOSED

Target [observable equivalence after rule key substitution](../../design/schema/semantic-contracts.md#keys-contract). Fix the complete original registry, option version, import closure and support domain. Compare original IDs against reconstruction from candidate descriptors. Establish catalogue and occurrence lemmas, induct over ordered layout and bounded repetition, then simulate the shared plan. All obligations are open.

| Obligation | Goal and falsification |
|---|---|
| BK-P1 · T0–T1 | Prove injective naming and stable restriction of full-catalogue numbers to any subset. Change punctuation, duplicate symbols, swap numbers and add unused keys. Recheck catalogue changes. |
| BK-P2 · T1–T3 | Compare row identity, kind, scope, external boundary and readiness. Put a layout key in a domain slot. Substitute a wrong rule with matching kind and width. Detect the latter through an independent migration inventory. |
| BK-P3 · T2–T4 | Prove SIZE intersection equals predicate conjunction per guard. Distinguish inactivity, empty lists, zero-length elements, explicit zero and upper-bound overflow. Establish the profile premise relating required status to active nonemptiness separately. |
| BK-P4 · T2–T5 | Prove that counter, repeated step and list pair within one instance. Establish unique order continuation without overflow. Insert a field, change a guard, disable an alias and delete a parent layout reference. |
| BK-P5 · T3–T6 | Preserve Decode and Encode independently for arbitrary input prefixes and supplied structures. Check overrun, conflicting counts, error priority, publication atomicity and every charge. |
| BK-P6 · T6–T8 | Prove cache separation by catalogue and effective occurrence. Trace host presence and diagnostic locations. Interleave versions and overrides. Review runtime refinement independently. |

[Finite tests](../../validation/nas/nas-schema-mapping.md#keys-tests) cover a specific snapshot and counterexamples. Keep the open assumptions of [FD-P1–P6](#field-proof). Compilation, navigation and same-engine comparisons cannot establish protocol conformance.

<a id="rg-proof"></a>
### 12.37 Registry and list presence · RG-P1–P6 · PROPOSED

Target [reference closure and active domains](../../design/schema/semantic-contracts.md#rg-contract). Fix module version and external contracts. Establish index preservation, induct over ordered steps and bounded iteration, then simulate both directions. All obligations remain open.

| Obligation | Proof target and falsification |
|---|---|
| RG-P1 · T0–T1 | Show mutual inversion of rows, nonzero keys and version-local numbers. Vary order, punctuation, kind and version to detect collisions and wrong numbers. |
| RG-P2 · T1–T3 | Equate forward and inverse relations per role. Check direct roots and transitive closure. Delete each row, swap same-carrier domains, add homonyms and new wildcard members. |
| RG-P3 · T2–T4 | Recover publications, paths, step multiplicity, presence guards and status. Test hidden layouts and dual publication. Coverage cannot imply executability. |
| RG-P4 · T2–T5 | Prove inactive, empty, first, upper, excess and truncated cases per list. Cross indicators, empty items, spare codes and receive skips. Verify parent bounds and strict progress. |
| RG-P5 · T4–T6 | Prove bidirectional observational equality at equal budgets. Include exhaustion, delegate failure, precedence and rollback. Renumbering must preserve original diagnostics. |
| RG-P6 · T5–T7 | Prove the amended domain separately. Use explicit empty values in 12 and 27 as new paths. Keep 13..16 open. Require absence and clear to remain distinct through Python round trips. |

[Finite evidence](../../validation/nas/nas-schema-mapping.md#rg-tests) cannot cover every input. For early failures, first prove isolation of incomplete branches. Then check local semantics and whole messages separately.

<a id="rp-proof"></a>
### 12.38 Lists and incomplete paths · LS-P1–P6 · PROPOSED

Use the [activation and retention contract](../../design/schema/semantic-contracts.md#rp-contract). Fix module, direction, input domain, external contracts and budget. First prove reference and selection properties. Induct over regions and iteration. Simulate encode measurement, writing and decode separately. All obligations remain open.

| Obligation | Goal and falsification |
|---|---|
| LS-P1 · T0–T2 | Close all static references. Defer capability checks only until first dependence. Place the same incomplete child on selected and unselected paths and compare failure sites. |
| LS-P2 · T2–T4 | Distinguish absence, explicit empty, payload-free items and all ignored. Construct equal retained counts with different raw counts. |
| LS-P3 · T2–T5 | Each successful item advances or consumes a finite count. Check shared first octets, unconsumed markers, cuts and overflow. Falsify uniqueness with two partitions of identical bytes. |
| LS-P4 · T3–T6 | Selector partitions are total and disjoint. Legal payload-free cases cannot read another octet. Apply prescribed handling of spare codes only inside independent bounds. |
| LS-P5 · T4–T7 | Verify send domains separately from receive actions. Local skips cannot cross parents or refund costs. Check empty, excess and clear encode preconditions. |
| LS-P6 · T5–T8 | Compare values, bytes, remainder, errors, budgets and commits on common domains. List newly successful cases and changed failures separately on extended domains. Check noninterference under inactive substitution. |

[Instance evidence](../../validation/nas/nas-schema-mapping.md#rp-tests) separates clause review, finite models and reference execution. A manually limited ancestor set cannot prove general path isolation.

<a id="cu-proof"></a>
### 12.39 Selection, unit and miss · CU-P1–P6 · PROPOSED

Use the [unit contract](../../design/schema/semantic-contracts.md#cu-contract). Fix Profile, direction, evidence order, bounded region, capabilities and cost version. Split by row, then induct over regions and lists. All obligations remain open.

| Obligation | Goal and counterexample |
|---|---|
| CU-P1 · T0–T2 | Factoring and expansion preserve each member, scope, omitted state and provenance. Mutate the ancestor and check homonymous fields |
| CU-P2 · T2–T3 | Direct predicates and table lookup agree on reachable complete keys. Preserve tuples, masks, direction and priority. Removing a component should expose overlaps or holes |
| CU-P3 · T3–T4 | A decoded unit has one row, empty payload span and retained selection evidence. Separate it pairwise from absence, explicit zero, spare and unavailable |
| CU-P4 · T3–T4 | Encode validates key and member independently on the send domain. Measurement agrees with writing. Never guess a many-to-one inverse. Test conflicting members and receive-only rows |
| CU-P5 · T4–T5 | Item and suffix skips stay authorized with equal ends and successor parses. Prove progress, budget and failure atomicity before composing neighbors. Follow a short value with a complete item |
| CU-P6 · T4–T5 | Inactive delegates never run. Selected unavailable delegates cannot fall back. Observe loss, error positions and cost traces. Derive exact replay only on the invertible subset |

[Instance tests](../../validation/nas/nas-schema-mapping.md#cu-tests) cover selected finite domains only. Receive normalization needs its own equivalence and permitted canonical transmit domain.

<a id="jr-proof"></a>
### 12.40 Proof plan for joint selection · JR-P1–P6 · PROPOSED

Use the instance semantics of the [joint contract](../../design/schema/semantic-contracts.md#jr-contract) as reference. Fix Profile, external capabilities, direction, error order and cost version. Induct on parent path length and then on remaining items in bounded lists. Prove send and receive separately.

| Obligation | Property and counterexamples |
|---|---|
| JR-P1 | Target reversal and operand intersection restore the same ordered predicates and sources. Exclude homonymous ancestors, multiple bindings, misuse of direction predicates and lost omission states |
| JR-P2 | Projection preserves every complete witness. Pruning requires contradiction. Exclude keys from inactive parents, empty lists and prior instances. A branch hit alone cannot prove existence |
| JR-P3 | Shared header read and write projections agree. Non-selector bits do not affect selection. Constrained bits are compatible. At most one effective row exists per direction, operation and instance. Test reused directional codes and lost components |
| JR-P4 | Resolve length width before the item end. Preserve remaining extent, count and strict progress by induction. Truncation, overflow and unknowns cannot consume siblings. Prove skip bounds and failure atomicity |
| JR-P5 | Receive interpretation is idempotent and preserves raw codes. Send keys satisfy an independent transmit domain. Prove effective value agreement. Prove byte round trips only on the reversible subset. Distinguish reserved, unknown and unit |
| JR-P6 | Compare interpreter and indexed plan on results, consumption, error position, disposition and cost under identical input and budget. Establish simulation by layer. Record protocol changes with separate difference witnesses. A new acceptance domain cannot prove equivalence to the old one |

[Finite experiments](../../validation/nas/nas-schema-mapping.md#jr-tests) cover only the listed projections and samples. Remaining work includes delegation contracts, per-path witnesses or unsatisfiability certificates, budget boundaries and failure paths. All six proofs remain open.

<a id="ot-proof"></a>
### 12.41 Open types and source omission · OT-P1–P6 · PROPOSED

Use the [open type contract](../../design/schema/semantic-contracts.md#ot-contract). Fix Profile revision, object set, direction, external capabilities and budget. Assume trusted input supplies reviewed protocol roles. Prove source refinement first, then induct over bounded regions and lists. Compare cursor, effective value, raw diagnostics, output bytes and cost.

| Obligation | Goal and counterexample |
|---|---|
| OT-P1 | On every active path source omission preserves instance, slice and read time. A unique field can still bind the wrong role. Require independent protocol evidence |
| OT-P2 | For each namespace and direction, key classes are disjoint and exhaustive. Separate logical keys from wire aliases. A direction change cannot inherit the previous row |
| OT-P3 | Only a proven boundary permits local skip. Varying arbitrary bytes after a fixed region cannot affect its result. Test an unknown component followed by a recognizable identifier |
| OT-P4 | Dropping an optional region on receive yields the effective value for its absence. Raw counts, cost and diagnostics may differ. Prove siblings unchanged. Separately prove no send output for reserved keys |
| OT-P5 | Unsupported, reserved and unknown dispatch obey separate contracts. Prove the complement cannot absorb known errors or authorize sending raw contents |
| OT-P6 | Compare original and generated declarations first. For policy revisions state the difference domain and preservation outside it. Verify failure order, rollback and resource limits independently for decode and encode |

[Finite validation](../../validation/nas/nas-schema-mapping.md#ot-tests) covers only the listed snapshot, control domains and probes. General expressions, arbitrary nesting, all budgets and protocol procedures remain unproved.

<a id="oc-proof"></a>
### 12.42 Object sets, dispositions and empty branches · OC-P1–P6 · PROPOSED

Extend the [observational contract](../../design/schema/semantic-contracts.md#oc-contract) under the parent, direction and framing assumptions of [OT](#ot-proof). All obligations remain open.

| ID | Property and counterexample |
|---|---|
| OC-P1 | Partition reachable keys. Prove ownership, uniqueness and reversible lookup. Swapping legal keys requires independent protocol correspondence evidence |
| OC-P2 | Singleton substitution preserves all guards. Zero is a valid key. Reordering or removing legacy kinds preserves selection. Export restores option presence |
| OC-P3 | Separate classification, payload and action. Bound ignores. Check duplicates against raw history. An ignored first occurrence cannot revive a later duplicate |
| OC-P4 | Separate shared header keys, reserved values and spare bits. Prove idempotence, effective value preservation, no output on rejection and sibling stability |
| OC-P5 | Every active block ends exactly once, even with zero count and no member. Prove unique trailer prefixes, length conservation and atomic truncation |
| OC-P6 | Prove two-way simulation of compatibility and refinement on unchanged domains for protocol revisions separately. Compare error priority, budgets and rollback. Delegate state to procedures |

[Finite experiments](../../validation/nas/nas-schema-mapping.md#oc-tests) supply counterexamples and regression inputs. General proofs and runtime conformance remain open.

<a id="ub-proof"></a>
### 12.43 Unified object rows and path termination · UB-P1–P6 · PROPOSED

Extend the [contract](../../design/schema/semantic-contracts.md#ub-contract) under the scope and boundary assumptions of [OC](#oc-proof). All obligations remain open.

| ID | Property and counterexample |
|---|---|
| UB-P1 | Prove key and member inversion within an active domain. Reject unsupported type defaults under shared payloads, direction changes or multiple meanings |
| UB-P2 | Prove equivalence of ranges and enumerated rows. Check overflow, holes, overlap, order, zero keys and expansion budgets |
| UB-P3 | Enum recovery preserves all guards. Round-trip actions with bounds, dispositions, raw counts and provenance. Prove predicate coverage and disjointness separately |
| UB-P4 | Prove successor unreachability or provide an independent bound. Check absent conditional lengths, empty lists and adjacent entries |
| UB-P5 | Each segment has one executor. Local masks are disjoint and complete. Empty selections and independent presence bits cannot skip, repeat or overrun reads |
| UB-P6 | Prove migration simulation, protocol revisions and error atomicity separately. Framing does not imply legal cardinality. Compare budgets and diagnostic priority |

[Experiments](../../validation/nas/nas-schema-mapping.md#ub-tests) supply finite instances and counterexamples only.

<a id="pe-proof"></a>
### 12.44 Placement elimination · PE-P1–P6 · PROPOSED

The [semantics](../../design/schema/semantic-contracts.md#pe-contract) assume a bounded region and complete field evidence. Use a normative sequential interpretation as reference. The old engine supplies counterexamples only. All obligations remain open.

| ID | Target and method |
|---|---|
| PE-P1 | Induct on guarded sequences. Prove exactly one visit per active role after expansion. Substituting tag order for declaration order should yield a counterexample. |
| PE-P2 | Induct on nested regions. Prove conservative first-consumer analysis. Empty branches and zero iterations must reach the join. Unknown paths cannot authorize remainder consumption. |
| PE-P3 | Check finite masks. Prove disjointness per origin, explicit spare policy and a single read or write commit. Changing a prefix length must preserve local slices. |
| PE-P4 | Prove checked length addition cannot overflow. Match counts to strides. Prove suffix preservation after a valid self-delimiting prefix. Corrupt internal lengths may change segmentation. Never assume recovery of the next item. |
| PE-P5 | Under equal direction, selection key, budget and canonical domain, prove measured length equals written length and reading after writing recovers the value. Prove overrun and truncation publish no partial result. Compare first error location and resource traces. |
| PE-P6 | Prove ordered receive projection, local skip within a verified interval and independent per-key quotas. Prove idempotence for repeatable projections. Check raw accounting and outer error disposition separately. |

[Finite instances](../../validation/nas/nas-schema-mapping.md#pe-tests) test specific premises only. Later refine Rust plan construction, measurement, reading and writing to these relations.

<a id="es-proof"></a>
### 12.45 Implicit structural compilation · ES-P1–P6 · PROPOSED

Target [observational equivalence](../../design/schema/semantic-contracts.md#es-contract). Assume a resolved finite type graph, verified region facts and unique roles. All obligations remain open. Retain resource, atomicity and suffix requirements from [PE](#pe-proof).

| Obligation | Method and counterexample |
|---|---|
| ES-P1 | Induct on ordered members. Prove exactly one visit per declaration and only the active CHOICE member. Swapping tags and swapping declarations should have different effects. |
| ES-P2 | Induct on guard paths. Compare true, false and unknown states. Equal rule identities do not imply equal binding expressions. Joint groups preserve member predicates. |
| ES-P3 | Prove shared length units, widths and regions for reading, measuring and writing. Eliminate explicit widths only with equal independent evidence. Test shared nibbles and directional widths. |
| ES-P4 | Induct on remaining extent or finite count. Prove progress and unique partition. Lookahead must preserve the successor header. Two partitions of one payload refute inferring list end solely from self-delimiting items. |
| ES-P5 | Simulate type interpretation with the generated program on a common valid domain. Compare error source, offset, budgets and state on failure. Renaming must preserve the reference graph. |
| ES-P6 | Treat specification corrections as a separate relation. Prove local skip, retention caps and direction decisions preserve unrelated regions. Use both common-input differentials and positive and negative correction cases. |

The [NAS experiment](../../validation/nas/nas-schema-mapping.md#es-tests) supplies finite evidence only. Rust plan construction, optimization and execution still require refinement proofs.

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
