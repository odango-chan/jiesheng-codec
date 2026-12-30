> **Scope:** Proof plan only. The normative mathematical meanings of CoreSyntax, constructors, state transitions, composition, rejection, resources, EncSpec and DecSpec are owned by [semantic-contracts.md](../../design/schema/semantic-contracts.md). This document defines proof goals, assumptions, dependencies, evidence requirements, and acceptance criteria. Its summaries do not create a second semantic definition.

# Formal Model and Proof Obligations

**Status:** design baseline, pending review  
**Date:** 2026-12-30  
**Optional future proof assistant:** Lean 4 (not a current engineering gate)  
**Implementation target:** Rust

## 1. Objective

Establish protocol requirements and verify that the actual declaration expresses them together. Reuse generic constructor results under their premises. Separately check preservation through compilation, Rust and Python delivery.

Go is a reference and differential-test target only. It is not the formal specification and does not define Lean semantics.

<a id="joint-adequacy-review"></a>
### Proof outline and audit finding

Follow the [final outline in #35](reviews/PROOF-OUTLINE-2026-12-30.md). **These are proposed cross-protocol obligations.** [Semantic Contracts §§5.4–5.5](../../design/schema/semantic-contracts.md#independent-domains) alone defines the inputs, outcomes and coverage relation.

**Why the old premise falls short.** Suppose the standard requires receiving A and B. A declaration accepts only A and the engine implements it faithfully. WireAdmissible in Semantic Contracts §16.5 contains just A, so §5.3 source completeness holds. A4 still fails on B. A missing representation, no derivation and a wrong rejection violate representation coverage, nonempty outcomes and inclusion respectively. Conversely, accepting a prohibited C also violates inclusion. Compilation preservation and round trips cannot supply this check.

<a id="assurance-layers"></a>
### 1.1 A0–A8 dependencies and evidence

| Layer | Question to discharge |
|---|---|
| A0 · Requirements | Pin edition, entry, role, direction, clauses and reference closure. Check omissions from clauses and provenance from mappings. Independently review exclusions and conflicts. Retain human assumptions |
| A1 · Protocol specification | Establish rule coverage, joint consistency and realizability. Use only the protocol, public interface and justified responsibilities |
| A2 · Declaration interpretation | Check legal spelling, defaults, precedence, unique meaning and author access to promised constructs for a fixed language version |
| A3 · Abstract semantics | Establish composition using T2–T4. Derive send, receive, rejection, recovery and costs separately from the same source model |
| A4 · Instance conformance | Compare A0–A1 expectations against A2–A3 results. Establish each condition in §5.5. Preserve missing mappings and extra restrictions |
| A5 · Load admission | Check source files, DescriptorSet and actual extraction against A2. Verify support, rejection stage and no partial plan publication |
| A6 · Compilation preservation | T0 establishes equivalence of full permitted relations both ways at each step. Preserve required metadata, errors, recovery and budget observations. A5 and A6 cover one load |
| A7 · Rust refinement | Establish abstract execution per input under a fixed policy, then relate every Rust path to it. Check revision, configuration, termination, errors and costs |
| A8 · Interface and artifacts | Check Python/FFI representation, early rejection, exceptions and lifetime. Bind each platform wheel to ABI, dependencies, build and installation checks |

**Composition.** Start from any promised call and recover the A8 representation or prescribed early rejection. Trace A7, A6 and A5 to the very same supported declaration checked at A4. Observation preservation and transitivity of inclusion exclude unauthorized outcomes. Separately establish an outcome by total representation, successful admission, progress, termination and complete delivery paths. Inclusion alone admits a diverging implementation. Match versions, directions, observations, delegation assumptions and one-call budgets throughout. See [§7.1](#choice-proof) for multiple outcomes.

<a id="language-adequacy"></a>
#### How one declaration witnesses expressiveness

<a id="single-witness"></a>
**A3 to A4.** A3 proves a conditional statement. If each child satisfies its contract and the handoff, branching, boundary, progress and scope premises hold, the parent meets its composition contract. At A4 instantiate every reachable occurrence of the same A2 source model with its actual parameters. Discharge the premises on every path. Compare the complete root outcomes with A1. Shared type results are reusable. Occurrence premises remain necessary.

**Composition counterexample.** Two items independently allow lengths 1 or 2. Their parent must consume exactly 3 units with no overhead. Two lengths of 2 pass individually and overrun together. If the protocol requires both (1,2) and (2,1), a safe declaration allowing only the former misses the latter. A3 supplies the composition condition for the first problem. A4 detects the second gap.

**Bind one declaration.** Establish independent A0–A1 scope and consistency first. Fix language version L, encoding rules and representation conventions. WF(L) denotes language well-formedness only. Under [Semantic Contracts §5.5](../../design/schema/semantic-contracts.md#domain-coverage), MapOK checks input correspondence, projection fidelity and responsibility boundaries for this declaration. Reverse checks reverse coverage. Conforms checks nonempty representation, nonempty results and authorization of all results for one input. Bind the maps to S using the same conventions independently of execution outcomes.

```text
∃ S ∈ WF(L).
    MapOK(S,Γ) ∧ Reverse(S,Γ) ∧
    (∀ d ∈ {Encode, Decode}. ∀ u ∈ JΓ(d). Conforms(S,Γ,d,u))
```

For a particular candidate substitute that candidate throughout. Another existential witness cannot establish its conformance. A8 separately checks early rejections preassigned to the interface by Γ. An empty source scope with only interface work cannot establish protocol expressiveness. If a declaration is expressible but unsupported at runtime, retain the expressiveness result and stop short of a delivery claim.

The six [historical ledger](traceability/TRACEABILITY.md#assurance-map) keys A1.1–A1.6 correspond in order to A0–A1, A2, A3, A3, A4 and A4 today.

| Review question | Evidence and possible refutation |
|---|---|
| A1.1 · What must be covered? | Use A0 references and the existing mapping to identify required distinctions, combinations and exclusions independently of available syntax. If only successfully loaded Schemas define R, omitted requirements disappear. |
| A1.2 · Can the author state the distinctions? | Give typed expressions for values, presence, framing, constraints and references. Use independent primitive meanings (T2). If two cases need disjoint outcomes but every allowed expression identifies them, exhibit that pair as an expressiveness gap. |
| A1.3 · Can they coexist? | Apply T3 to sequence, choice, repetition, nesting and shared regions. Show that every exit satisfies the next entry, each bit has the intended owner and the parent scope is restored. Two individually correct children can consume the same octet twice. |
| A1.4 · Can each decision be made in time? | Use T4 and §6. For each direction check the scope, source and availability of selectors, counts, lengths and guards. Show a decreasing measure or a bounded decision rule. A branch located by its own unknown length needs independent evidence or a defined resolution. Rejecting an ambiguous declaration alone does not express a required case. |
| A1.5 · Does the expression have the required meaning? | Check source send and receive obligations independently, then pass them to T5 and T6. Check permitted results, mandatory coverage, rejection, recovery, exact consumption and costs. Include negative cases. T7 only applies on its compatible domain. An always-reject relation can satisfy success soundness vacuously. |
| A1.6 · Does the argument cover R? | Map every family to a witness and every required composition to applicable rules with discharged premises. Use structural induction and the progress measure for arbitrary nesting or repetition in scope. List unclassified cases and missing premises. Finite examples support only their checked domain. |

One failed spelling refutes that candidate. A Language gap requires ruling out the permitted alternatives or showing a missing semantic rule. Keep an unresolved search open. Minimality is a separate question.

**Worked composition.** In a synthetic sequence the first octet of a value selects a branch. The branch consumes that octet and a sibling follows the value. A typed CHOICE alone covers only historical A1.2. Under [the selector contract](../../design/schema/encoding-rules.md), inspect within bounds without advancing, consume once in the branch, then return at the exact end. If the selector is unavailable on an empty value, the sibling cannot supply it. For Encode the selected branch must determine a consistent selector. Check both directions and the empty case before generalizing to nested sequences. This tests a composition rule without defining a second NAS Schema.

## 2. Independent specifications

Fix the following notation for the [semantic contracts](../../design/schema/semantic-contracts.md) and [Rust runtime design](../../design/generic-codec/rust-runtime.md).

- P fixes the language and Profile versions, supported constructors, value domains, call rules and charging rules. Q is the budget for one call.
- S is the source contract interpreted by the language. A5 separately checks source files, the DescriptorSet with options and actual parsing. I is the lowered CoreSyntax IR. D is the immutable ProfilePlan instantiated from I.
- x is a structured value and b is a bounded wire sequence. k is the exact end position in the declared unit. r denotes information to retain or report.
- c denotes internal facts derived from the source, plan, current input and progress. The V1 caller supplies no protocol Context. The base Codec retains SEMANTIC_ONLY metadata without evaluating it.

**EncSpec(P,S,c,x,b)** permits sending x as b. **DecSpec(P,S,c,b,x,k,r)** permits receiving b as x with end position k and retained or reported information r.

Both are source success relations. Γ independently determines protocol expectations. Q bounds a single execution and cannot select the protocol scope.

<a id="coverage-proof"></a>
### 2.1 Establishing coverage

1. **Account for scope (A0).** On existing mappings record edition, clause, guard, direction, responsible layer, permitted observations and reasons for exclusions. Give a reachability witness or an unreachability argument for each requirement. Reference closure establishes only that no new references remain. Complete extraction and faithful interpretation of prose require independent review.
2. **Check jointly (A1).** Partition by guards, including overlaps and complements. If a zero first bit requires acceptance and a zero second bit requires rejection, `00` conflicts and `11` is uncovered. Individual witnesses cannot establish joint consistency. For all inputs indistinguishable at a decision, check for a common feasible strategy with viable continuations. If only external procedure state distinguishes them, justify a layer boundary or report an interface gap. Keep the public Codec free of Context.
3. **Derive independently (A2–A3).** Pin the declaration, imports and encoding rules. Induct over constructor preconditions and postconditions, checking parent bounds, consumption, scope, sibling entry and decreasing measures. If one octet must follow an LV, `01 AA BB` leaves BB and `02 AA BB` exhausts the parent. Check both success and error paths. Mutate candidate lengths, selectors or presence conditions. Protocol inputs, guards and expectations must remain unchanged.
4. **Exclude counterexamples per cell (A4).** Search separately for required inputs without representation, representations without outcomes, any unauthorized result and unjustified source inputs in reverse. One witness refutes the corresponding claim. Exhaust finite domains. For symbolic partitions prove coverage and unsatisfiability of each counterexample condition. Use induction for arbitrary depth. Timeouts, unexplained delegation, shared unverified computations and sampling cannot establish universal claims.
5. **Combine.** Take any input. Coverage places it in an applicable cell. Nonempty representation and outcomes in that cell provide a disposition. Apply inclusion to every result of every representation. Generalize over all cells. Check early entry rejection and reverse mapping separately. Concurrent constraints on one input must hold on the same outcome. Check first error and exhaustion under the agreed budget and record the scope affected by unresolved cases.

**Finite counterexample check.** Take three observations `success A, success B, rejection`. There are seven nonempty permission sets. Each of two ordered representation slots is absent or carries one of eight outcome subsets. An empty subset represents a present input with no derivation. Classify by the first failed condition of §5.5. Of 567 combinations, 7 lack representation, 119 have an empty outcome set, 324 have unauthorized outcomes and 117 pass. All passing cases satisfy the four-set inclusions in §5.5. In 24 other cases all four sets coincide despite unauthorized outcomes, such as returning B when A was prescribed. This enumeration tests only those finite criteria. Mapping fidelity, real protocols and implementations remain separate obligations.

## 3. Proof obligations T0–T8

| Obligation | Required conclusion |
|---|---|
| T0 — Load fidelity and completeness | With sufficient budget every well-formed supported source must yield I and then D. Preserve full meaning both ways and required metadata in both steps. |
| T1 — Well-formedness and rejection | Invalid references, ambiguous boundaries, contradictory layouts, and unsupported required semantics are rejected at the specified point. |
| T2 — Primitive reads/writes | Bit/byte operations have correct endian/bit-order interpretation, checked bounds, non-overlapping write preservation, and explicit cursor movement. |
| T3 — Layout composition | Sequence, choice, shared bits, repeated and nested layouts preserve regions, order, scope, boundaries, and progress. |
| T4 — Rule interpretation | Conditions, presence, references, lengths, counts, and consistency rules follow independent contracts; unknown facts fail closed. |
| T5 — Decode correctness and completeness | Check DecSpec, required success, recovery and rejection on source inputs. Separately check all protocol receive obligations at A4, including inputs the declaration fails to accept. |
| T6 — Encode correctness and completeness | Check EncSpec, required success and prohibited-value rejection on source inputs. A4 separately checks representation of required protocol values and authorization of every output. |
| T7 — Conditional round-trip and canonicalization | Prove only round-trip properties justified by send/receive domain compatibility; define canonicalization independently where byte identity is not guaranteed. |
| T8 — Rust refinement, safety and termination | Verify actual loading. Each send and receive path refines execution under the bound policy. All paths terminate safely, preserving charges and failure atomicity. |

T0 checks S → I and I → D separately. T1 rejects detectable errors and ambiguity at the specified stage. If option loss during generation cannot be detected from the bytes, expose the gap in A5 source correspondence. Never publish a partial plan on rejection.

For T5/T6 prove success or required rejection per input with sufficient budget. Check soundness, safety, progress and first denied charges across budgets. Track A4 conformance, A6 equivalence and A7 refinement separately in the [ledger](traceability/TRACEABILITY.md#assurance-map).

## 4. Correctness is not only round-trip

Separate Decode soundness, Decode completeness, Encode soundness, Encode completeness, conditional round-trip, canonicalization, safety, and termination.

Do not claim Encode(Decode(b)) = b for non-unique encodings or where receive-side skipping loses information. Do not claim Decode(Encode(x)) = x without defining value normalization and presence/default semantics.

Separate the source success and rejection obligations of Semantic Contracts §6.2, the allowed results of §16.3 and the protocol expectations of §5.4 per direction. Check values or bytes, consumption boundary, retained information, errors and authorized effects.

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

Reuse an abstract list lemma at A3 after checking its premises. Applying it to a concrete plan requires A6 correspondence. Extending it to Rust additionally requires A7 refinement.

## 6. Composition and induction

At A3 induct over the source structure interpreted at A2. Separately prove source-to-plan preservation at A6. At A7 induct over the actual plan and steps. Use decreasing measures for recursion and repetition. For mutually dependent layout and rule evaluation prove strict decrease of a lexicographic measure such as depth and finite work remaining.

Prove that predecessor outputs satisfy successor preconditions; the successor starts at the exact predecessor boundary; regions do not corrupt other owners; parent boundary/scope are restored; every branch progresses, terminates, or returns a permitted error.

Forward references require specified pre-read, shadow-value, or deferred-check semantics. Otherwise T1 rejects the plan.

## 7. Source-to-plan and Rust refinement

For an operation input u, distinguish source meaning, IR meaning, plan meaning and Rust observations RunRust(D,u). T0 covers both Load steps. T1 covers rejection. T2–T7 establish model properties. T8 requires Rust refinement, safety and termination.

Identify trusted components explicitly, including Protobuf DescriptorSet parsing and Lean/Rust interchange if outside the proved core. Do not silently assume generated Protobuf code preserves custom options.

<a id="choice-proof"></a>
### 7.1 Proving correctness with multiple allowed outcomes

Apply [Semantic Contracts §16.3](../../design/schema/semantic-contracts.md#execution-adequacy) and [§16.4](../../design/schema/semantic-contracts.md#compilation-equivalence). Fix the complete request u, declaration version and delegation assumptions. Suppose A and B are distinct observable alternatives.

| Claim | Proof method | Refutation |
|---|---|---|
| A4 · Conformance | Check required inputs and all results under §2.1. Where the protocol grants discretion, a declaration may allow only A | The caller can specify B but the map erases the choice |
| A5–A6 · T0/T1 | Check actual extraction and admission. Prove inclusion both ways for every result at each step, preserving rejection, recovery, charging and metadata | Source allows A and B but the plan allows only A, even if A round-trips |
| A7 · T5/T6 | Fix a lawful policy. Induct over constructors for step invariants. Prove termination of all paths by a well-founded measure and prescribed disposition by budget prefixes | One execution succeeds while others diverge, wrongly reject or lose siblings |
| A7 · T8 | Pin source, configuration and policy. Relate initial states, steps, final states and commit points. Exclude infinite stuttering in extra internal steps | The bound policy fixes A yet Rust returns legal B |
| A8 · Delivery | Check choice, absence, exceptions and artifact identity per actual entry. An existing value or branch may express a choice | Python converts request B to default A |

**Derivation.** Take any mandatory success request and sufficient budget. A4 gives representation and authorized source outcomes. Separately establish support, artifact fidelity and sufficient Load budget. A5 and A6 together ensure successful actual loading and preservation of the allowed relation both ways. A7 proves a permitted result under the fixed policy and preservation of that observation on every concrete Rust path. A8 returns through the verified map, giving an authorized outcome and a completed call. For required rejection use the first-error and no-publication proofs. For insufficient budget prove the first denied precharge. Caller selection of B is a distinct request with its own obligation. No call has to emit every candidate.

**Interacting choices.** Two fields each permitting 0 and 1 can produce 01 when chosen independently, even if the whole value permits only 00 and 11. Prove that each choice retains a compliant continuation and uses only facts available at decision time. Decode ambiguity cannot become implementation discretion. In [ABBA](#abba-domain), replacing a received nonzero value by zero violates retention regardless of sending conventions.

### 7.2 Finite counterexample checks

**Choice.** Take three outcomes A, B and C. Each source and plan set ranges over seven nonempty subsets. Fix one input and sufficient budget. Abstract policy and Rust each return one of three results. Classify 7 × 7 × 3 × 3 = 441 cases by first failure.

| Check | Cases | Interpretation |
|---|---:|---|
| Different source and plan sets | 378 | In 36 cases both executions return the same shared member, concealing the defect in an output comparison |
| Policy result outside plan | 27 | Compilation equivalence alone cannot validate policy |
| Rust differs from bound policy | 24 | In 12 cases the Rust result still belongs to the plan set |
| All three pass | 12 | Nine have multiple allowed results and fail the old per-result reachability obligation |

**Budget.** Two precharges cost 1–4 units each, giving 16 schedules. Compare ordered pairs under initial budgets 0–8. Observe completion or the first denied step and the amount charged. Of 256 pairs, 16 coincide throughout, 28 have equal totals but differ observably and 212 have unequal totals. Observations differ in 1,528 of 2,304 comparisons. At budget 1, schedules (1,2) and (2,1) deny steps two and one, with prior charges 1 and 0 respectively.

These enumerations isolate choice and cost separately. They do not cover real code, all inputs, multidimensional composition, delegation or concurrency. Also review exact fit, one unit short, simultaneous deficits, static faults before precharge, charging after recovery, unavailable platform budgets and rollback.

<a id="delivery-audit"></a>
### 7.3 Joint checks from declaration to installed package

**Audit disposition · proposed.** Both paths meet at the same declaration. For a delivery claim pin protocol edition, entry and direction, source and imports, artifact, source model, runtime capabilities, cost version, platform and delegation assumptions. Establish identity and semantic correspondence at every generation, extraction, compilation and delivery step. Digests identify artifacts only. If the product loads multiple declarations, each declaration claimed conformant needs its own A4 evidence.

| Interface | Counterexample to exclude | Required evidence |
|---|---|---|
| A0–A1 → A4 | A rule never fires or a missing declaration is excluded as unsupported | Independent scope, guard coverage, joint realizability, unresolved items and delegated responsibilities |
| A2–A3 → A4 | Each requirement has a spelling but the spellings cannot coexist | A [single witness](#single-witness) and all occurrence premises |
| A2 → A5 | Generation loses an option and produces another legal source's artifact | [§2.6 artifact correspondence](../../design/schema/semantic-contracts.md#artifact-bridge). Separate source and artifact assurance |
| A5 → A6 | One valid input can produce a correct plan or fail | [§2.5 exclusive outcomes](../../design/schema/semantic-contracts.md#load-totality). Preserve relations both ways on all successful exits and publish nothing on failures |
| A6 → A7 | Only a handwritten plan or retrospectively chosen policy works | Check representation and implementation of each actual published plan. Fix a lawful policy and cost contract before quantifying calls and budgets |
| A4 and A8 | A4 checks one declaration while the installed wheel loads another, or the binding loses a choice | Relate the artifact to its build, configuration and loaded input. Check input maps, projections, errors and lifetime per call |

**Delivery in both directions.** For every required request prove availability of a public representation or prescribed early rejection. For every reachable interface representation and execution path also prove correspondence to that request, use of the same verified plan and authorized observations. One correct Python representation can hide a broken alias. For pre-call rejection check stage, diagnostics and no publication without assuming Rust was invoked. Verify one-call budgets for loading and for each send and receive separately. One successful load cannot establish budget availability for every call.

**Counterexample checks.** These finite checks examine the previous formulas only. They exercise no real loader.

- Two candidates independently pass or fail forward and reverse checks. Each passing set has four possibilities, giving 16 pairs. Separate existential tests accept nine pairs. A common witness exists for seven. In the other two, different candidates cover opposite directions.
- Fix sufficient budget. For valid and mandatory-rejection inputs enumerate the eight subsets of equivalent plan, incorrect plan and prescribed rejection. The three previous §2.5 formulas alone accept six cases. The new conditions admit two. The four differences are simultaneous success and rejection for a valid source and three ways a rejected source can also publish plans.

**Evidence boundary.** Record human A0 interpretation, generator assumptions, abstract theorems, code proofs, build provenance and platform tests separately. Stop each claim at the last evidenced object if a link is missing. A Rust proof cannot establish a machine proof of a Python package by itself. No implementation, protocol-wide or release acceptance follows here.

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

<a id="abba-domain"></a>
### 9.1 NAS instance audit · ABBA in Authentication Request

**Scope.** Only this occurrence in TS 24.501 V19.6.2. Assume the remaining message, entry, parent bounds and budget meet their preconditions. Fragments start at the length octet. Zero-based octet endpoints point just past the fragment.

| Evidence | Independent finding |
|---|---|
| A0–A1 · [Table 8.2.1.1.1](https://itecspec.com/3gpp/24.501/s/8.2.1.1) and [§9.11.3.10](https://itecspec.com/3gpp/24.501/s/9.11.3.10) | Mandatory LV here. The full Type 4 IE occupies 4–257 octets. Subtract one IEI and one length octet for 2–255 value octets. This occurrence omits the IEI, so the endpoint is one plus the value length. Notes 1 and 2 call for using the received length and contents |
| A0–A1 · [§5.4.1.3.2](https://itecspec.com/3gpp/24.501/s/5.4.1.3.2) | In this release the sending network in this procedure must use `02 00 00`. That does not restrict reception to the same fragment |
| A2–A3 · [NAS 2.4.0](../../../examples/README.md) · [occurrence](../../../examples/NAS/schema/nas_5gmm.proto#L147-L158) · [type](../../../examples/NAS/schema/nas_5gmm_ies.proto#L2755-L2776) · [Registry v8](../../../examples/NAS/schema/nas_rules.proto#L24564-L24576) | The occurrence specifies mandatory LV, one length octet and 2–255 value octets. The type delegates the bytes and the rule marks a known boundary. This supports framing review only. Runtime fidelity and procedure enforcement need separate evidence |

**Directional A4 counterexamples.** On reception, `02 00 01` and `03 00 00 00` require the original two and three value octets with local endpoints 3 and 4 respectively. Changing the receive maximum to 2 loses the latter. Zeroing a nonzero value violates the outcome constraint even with an unchanged success domain. If the parent ends after `03 00 00`, the value is incomplete. Normal reception no longer applies and no byte may be borrowed. Check the precise diagnostic separately under applicable error rules.

**Limits.** Static comparison supports the framing and length range here. TS 33.501 content interpretation, whole-message disposition and execution remain unproved. A claim of procedural send conformance requires identifying and verifying the layer enforcing the constant. The generic Codec's ability to encode that value alone cannot close this obligation.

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

Use one [traceability row](traceability/TRACEABILITY.md) per claim under the final convention. A requirement or constructor can link multiple claims, each with one primary layer. Link the protocol version and clause, DescriptorSet option, design section, CoreSyntax constructor, independent Load, Encode, Decode, rejection and resource contracts, Lean claims and assumptions, Rust module and function, and test IDs.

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
