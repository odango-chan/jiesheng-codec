# Jiesheng Codec · Detailed proof plan

**PROPOSED · Owner review.** This plan explains how to derive a claim and when to withhold it. [Outline](reviews/PROOF-OUTLINE-2026-12-30.md) fixes the layers. [Semantic Contracts](../../design/schema/semantic-contracts.md) owns all meanings. [Ledger](traceability/TRACEABILITY.md#assurance-map) owns identifiers, assumptions and evidence. A number identifies a question, never proof status.

<a id="joint-adequacy-review"></a>
<a id="assurance-layers"></a>
## 1.1 What must meet at delivery

Fix a claim record with protocol and Language editions, roles, directions, entry points, support, representation convention, observations, costs, external assumptions and exclusions. Bind each concrete artifact when it enters the argument. A change invalidates every dependent use until equivalence or renewed evidence is shown. Analyze Encode and Decode independently. A decoder and encoder with the same reversed bit order can round-trip the wrong bytes.

```mermaid
flowchart TD
 H["A0-NAS-001 · Human review"] --> P["A1-NAS-001 · Protocol relation"]
 S["A2-COMMON-001 · Declaration"] --> C["A3-COMMON-001 · Source composition"]
 P --> W["A4-COMMON-006 · One witness"]
 C --> W
 S --> L["A5-COMMON-001 · Admission"]
 C --> E["A6-COMMON-001 · Equivalence"]
 C --> L
 L --> E
 E --> R["A7-COMMON-003 · Rust simulation"]
 R --> D["A8-COMMON-004 · Delivered claim"]
 W --> D
```

A1–A7 give statements suitable for mathematical or machine checking. A0 interpretation, unresolved external assumptions, audited build facts and platform tests stay visible in the conclusion. A4 can fail even if every compilation and execution check passes. A declaration accepting only A omits required B even when its own success domain is implemented exactly.

**How to read the evidence.** A0–A8 and the numbering rule follow #35. The ledger preserves #28, #32 and M–U1 as scoped evidence, including failures. Recheck a reused theorem against the exact premises, data model, observation and axiom inventory. A local Lean lemma, an allowlist entry or a Go test cannot close a Rust claim. Use #6 for the generic basis, #7 for actual mappings, #10 for whole-design review, #31 for implementation refinement and #34 for spelling only. The old A0–A5 labels apply only at the cited revisions.

## A0 · Human evidence and scope

For NAS start with TS 24.501 V19.6.2 and the applicable pinned edition of TS 24.007. Record that edition and any amendments before relying on them. Separate NAS 2.4.0 Registry v8 from NEWNAS 2.2.0 v6 in the [snapshot manifest](../../../examples/README.md). Neither inventory fixes the protocol universe.

Start a worklist at each promised role, procedure, message, direction and standalone entry. Follow normative references through tables, notes, IE definitions, shared encodings, defaults, exceptions and error procedures. Key visits by edition, clause and applicability context. Revisit a cycle when its context grows. Close only at a fixed point or a justified boundary. On the existing mapping record provenance, applicability, obligation, owner of delegated content, exclusions, conflicts and reasons. A second reader retraces from the roots independently and checks every exclusion and reverse citation. Unresolved applicable edges block the affected claim. Machines can check recorded edges, coverage and version consistency. They cannot certify that readers found every natural-language requirement.

## A1 · Independent protocol specification

Use [§5.4](../../design/schema/semantic-contracts.md#independent-domains). From the reviewed record Γ, partition all candidate inputs by responsibility before choosing S. Include missing, malformed, overlong, duplicate, forbidden and exceptional cases, including requests requiring an entry error. Preserve unspecified and unresolved cells separately. For each rule give a trigger and an observable predicate. A duty restricts outcomes to those satisfying it, a prohibition removes outcomes, and permission admits alternatives within the remaining constraints. Apply an exception only to the named rule on its justified guard. Split on caller choices. Do not use parsing success, examples, Go behavior or a second copy of the Schema as the oracle.

```mermaid
flowchart LR
 A["A0-COMMON-001 · Reviewed clauses"] --> B["A1-COMMON-001 · Guards and complement"]
 B --> C["A1-COMMON-002 · Joint outcome"]
 C --> D["A1-COMMON-003 · Uniform strategy"]
 B --> X["Open gap or conflict"]
 C --> X
 D --> X
```

Prove the disjunction of cells covers the domain, and test intersections before removing any overlap. On each cell quantify over every input and construct **one observation satisfying every active rule**. Pairwise intersections of {a,b}, {b,c}, {a,c} are nonempty while the triple intersection is empty. Return the conflicting rules and a witness to A0. For online decisions prove a single admissible strategy exists on indistinguishable prefixes, respecting memory, ordering, commitments and external information. Two completions requiring different immediate choices from the same available facts refute that strategy. Per-input nonemptiness alone proves no causal implementation. The strategy witnesses feasibility and leaves all authorized alternatives in the specification.

For each rule claimed applicable, exhibit a triggering input after exception and priority resolution, including a witness for each effective exception. Otherwise prove unreachability independently and revisit the scope at A0, or leave the obligation open. A universal default can conceal a special case guarded by x=2 on a one-bit domain.

## A2 · From spelling to interpretation

Read [Language](../../design/schema/language-design.md), [types](../../design/schema/type-system.md), [encoding](../../design/schema/encoding-rules.md) and [grammar coverage](../../design/generic-codec/grammar-coverage.md) together. For each promised construct exhibit a legal spelling. Induct on declarations and the import graph. Resolve names by scope and type, distinguish absence from explicit defaults, apply only declared inheritance and override precedence, and check units, ordered members, references and cycles. Prove any two valid derivations agree up to irrelevant naming. Equal-priority conflicts without a rule have no unique interpretation. Carry source positions into the use graph. An abbreviation needs equality after expansion. Minimal spelling belongs to #34. Actual extraction belongs to A5.

Require existence as well as uniqueness modulo the stated equivalence. For every legal author-facing abstract combination a, construct a legal spelling t by structural induction in its binding environment and prove that interpreting t yields a. For example, a list wrapped as a CHOICE arm must distinguish active empty from inactive without introducing wire bytes. Establish rejection criteria for illegal combinations separately.

```text
Legal_L(t) ⇒ ∃! S. Interpret_L(t,S)
WF(L,S) ≡ ∃ t. Legal_L(t) ∧ Interpret_L(t,S)
```

## A3 · Constructor lifting

Use [§8.4](../../design/schema/semantic-contracts.md#constructor-lift). For an interpreted node n and continuation k write Local for the rule premises there. Calls ranges over all enabled child occurrences with their induced continuations, including handlers. Rank decreases on recursive calls or internal back edges. Compare the parent rule with the assembly of its child derivations in both directions.

```text
Local(n,k) ∧ Rank(n,k) ∧ (∀ (m,h) ∈ Calls(n,k). C(m,h))
  ⇒ C(n,k)
```

```mermaid
flowchart TD
 P["A3-COMMON-002 · Primitive"] --> F["A3-COMMON-003 · Frame"]
 F --> T["A3-COMMON-004 · Continuation"]
 R["A3-COMMON-008 · Repeat rank"] --> G["A3-COMMON-009 · Recovery"]
 T --> C["A3-COMMON-001 · Root contract"]
 G --> C
 B["A3-COMMON-012 · Paid prefix"] --> C
```

**Proof.** Generalize over the parent frame, pending siblings, authorized environment responses and remaining budget. Induct on source height, then on remaining local work. For recursive semantic calls use a well-founded call rank within the admitted syntax. At entry an exhaustive rule gives an exit or a smaller call. Substitute its Post into the next Pre for every outcome. Concatenate ordered traces, translating offsets and live resource baselines. At return apply the frame lemma. At failure unwind to the designated handler or root. Inverting the first rule of any derivation excludes invented alternatives. Conversely build the derivation for each enabled case by extending its prefix with a compatible continuation. A dead prefix must have a specified error or be proved impossible. This gives nonemptiness, all-path safety and termination separately.

| Rule | Local proof at each use |
|---|---|
| Primitive, shared bits | Induct on width against an independent bit formula. Check bounds before addition. Prove disjoint primary masks, complete cover, alias agreement and preservation of every other bit, even on rollback. |
| SEQUENCE, Nested | Induct on the remaining suffix. Transfer the exact cursor and only available facts. Restore scope and parent limit. Discharge the declared tail, including any returned remainder. |
| CHOICE, dispatch | Partition reachable typed keys including misses, ambiguity and short probes. Prove one consumer and no effects from inactive branches. Check inverse or canonical send keys independently. |
| Presence, Condition | Prove guard availability and scope before use. Separate false, unavailable and invalid. Absence preserves cursor. Do not use semantic-only facts as wire guards. |
| Length, region | Convert units once. Reserve required suffix space. Prove containment, exact return and independence from bytes outside the frame. For Encode measure selected content without assuming its own length, then prove fit and written size. |
| SEQUENCE OF, count | Track physical occurrences, complete parses and the effective ordered projection separately. Decrease remaining count, region or a bounded marker measure. Verify stop ownership, zero, last, excess, malformed tail and empty elements. |
| Delegate, opaque | Check range, capability and response type. Assume only the stated termination, effect and cost bounds. Preserve unknown data as required. Cover unavailable and failing delegates. |

For an ignored occurrence between siblings compare the suffix at the **original** endpoint after charging the attempted work. Preserve earlier siblings and raw ordering without publishing ignored facts. If the parent itself is incomplete the local recovery premise may fail. If the suffix fails, undo the whole uncommitted result while retaining mandated diagnostics and paid work. Reparse after deleting the occurrence changes both offsets and budget. A6 later reasons about the plan graph and A7 about concrete steps. Neither induction supplies a missing source lemma.

At the root prove Pre for the initial state of every mapped request, including malformed input. The entry invariant requires a valid call frame, never successful parsing. Project the valid terminal derivations onto exactly Outₛ in both directions at logical cost, and onto the budgeted observations for each Q. Prove separately that no maximal path is stuck or infinite. A vacuous Pre or a single successful path cannot establish this bridge.

<a id="language-adequacy"></a>
<a id="single-witness"></a>
<a id="coverage-proof"></a>
## A4 · From obligations back to the root

**State the target before generating checks.** Fix Γ, Language L, runtime profile, support, directions, budget contract and the representation convention. Bind M and π to the same candidate by that convention before examining outcomes. Use [§§5.4–5.5](../../design/schema/semantic-contracts.md#domain-coverage). WF denotes A2 well-formedness. Budget denotes the separate §5.5 budget comparison, with reachability checked separately. For the fixed candidate prove the bracket first.

```text
∃ S. [ WF(L,S) ∧ MapOK(S,Γ) ∧ Reverse(S,Γ) ∧ Reach(S,Γ)
       ∧ ∀ d ∈ {Encode, Decode}. ∀ u ∈ JΓ(d).
           Conforms(S,Γ,d,u) ∧ ∀ Q ∈ Supported. Budget(S,Γ,d,u,Q) ]
```

Account for all of IΓ, including requests assigned to entry rejection outside JΓ. Verify this assignment independently at A4 and its realization at A8. No mandatory value may disappear there. For every required input find a representation. For **each** alias show a nonempty outcome set and check **every** outcome against **all** active requirements. If several inputs map to the same request the shared outcomes must satisfy all of them. Reverse starts from the independent public inventory, including extensions with their own dispositions. No success filter is admissible.

```mermaid
flowchart TD
 A["A1-COMMON-002 · Active requirements"] --> G["A4-COMMON-003 · Coverage"]
 B["A3-COMMON-001 · All exits"] --> G
 M["A4-COMMON-001 · Representation"] --> G
 G --> D["A4-COMMON-004 · Decomposition"]
 D --> O["Open leaves and assumptions"]
 D --> F["Discharged leaves or explicit premises"]
 T["A4-COMMON-010 · Sufficient budget"] --> R
 I["A4-COMMON-011 · Root entry"] --> R
 F --> R["A4-COMMON-005 · Checked reconstruction"]
 V["A4-COMMON-002 · Reverse"] --> R
 R --> E["A4-COMMON-006 · Witness"]
```

Retain one legal source text t and import closure witnessing WF throughout. For Reach range over every required source call and alias under the fixed support promise. Exhibit and fix an admissible causal policy and its cost schedule before the calls, for each policy promised, and cover all contracted delegate environments without looking ahead. For each such call prove there exists a sufficient supported budget under its independent charge schedule. If a common configuration is promised, exhibit one budget sufficient for all calls and environments in that promise. The universal Budget check alone passes on an empty set. A7-COMMON-011 must realize the same commitments with actual platform budgets, including Load and required rejections under §16.3. A4 never assumes the platform proof.

**A4-COMMON-010 · A4-COMMON-011** Check budget existence and the A3 root-entry bridge before closing the generated cases.

### A4-COMMON-003 · Generation coverage

1. Derive a checklist from the **syntax of the root formula**, including both existential witnesses, universal exclusions, direction, cost and reverse goals. Independently enumerate A1 rules and complements, and A2 use paths from each root, tagging branch, enclosing region, selector, occurrence index, continuation, error and recovery exit. A shared type may have different uses. Represent arbitrary iterations by an indexed invariant with base, step and exit.
2. Join on compatible contexts while retaining unmatched requirements and extra uses. Generate obligations for every reachable joint guard and exit, including missing representations, empty derivations, invalid inputs, alternate spellings, budget cuts and handler failure. A missing path is a residual goal. Do not take an inner join of successful traces.
3. Independently check an origin for each generated sequent and a child or explicit residual for each source rule premise. Prove coverage by induction on formula formation and A3 rule cases. Leaves account for all atoms. At branches prove guard disjunction, at sequences include each predecessor exit, at loops check invariant initiation, preservation and every stop. Check the dual traversal from public requests. Retain the unsplit parent whenever this certificate is incomplete.

### A4-COMMON-004 · Sound decomposition

For each sequent with hypotheses H and goal G record a rule and children. Require a proof of the implication below, universally closed over the original variables. Each child implication includes its own quantified variables. Check substitutions, freshness and witness scope. New hypotheses require evidence from the parent context or a separate premise.

```text
(⋀ᵢ (Hᵢ ⇒ Gᵢ)) ⇒ (H ⇒ G)
```

| Rule | Required bridge |
|---|---|
| Cases | Prove H implies the union of guards. On an overlap retain every active constraint or justify priority. Close a discarded cell only by contradiction from independent premises. |
| Witness | Construct a common representation or outcome, then check all conjuncts on it. Separate witnesses for incompatible conjuncts cannot be combined. Universal inclusion needs an arbitrary result, including failures. |
| Projection | Prove lossless recombination on shared keys and parent constraints, or retain the full relation. Two lists each fitting alone may overflow together. Independent bits permitting 0 and 1 do not establish that 01 belongs to {00,11}. |
| Composition | Instantiate A3 at the exact path. Supply child preconditions, the cross-field invariant and every return or failure continuation. A cyclic dependency needs a decreasing induction or a simultaneous invariant with a proved base and step. |

### A4-COMMON-005 · Reconstruction

Replay the proof graph bottom up. For a leaf check its proof in the stated context. For an internal node apply the saved implication to reconstructed children. Induction on graph height yields the original sequent, comparing the final conclusion to the independently saved root up to bound names. Inductive back edges require their own checked rank. For any input take a covering cell, obtain the common witnesses, then specialize the universal argument at an arbitrary representation and result. Repeat in reverse from every exposed source request and replay the cost cases. A count of discharged leaves proves none of these implications.

A human proof needs inspectable steps. Trusted external premises remain in the conclusion with their owner and domain. An undecided branch, solver timeout, unproved exclusion or missing delegate contract leaves every dependent conclusion open. Solvers need not decide the language. A checked counterexample refutes the affected claim. A finite sample supports only that sample.

### A4-COMMON-006 · Relative expressiveness

Introduce the existential using the same checked S for all entries, valid and invalid inputs, exceptions and both directions. This proves expressibility for Γ under the declared boundary. It does not quantify over other standards or promise that every legal S conforms. Failure of this S refutes this witness only. To claim a language gap exclude every permitted encoding of the requirement under the fixed convention.

**Reusable result.** A new message using only established constructors supplies its own A0–A4 evidence and proves every use-site premise. Instantiate the same generic loading, compilation and runtime theorems only where versions, observations, resources and trust assumptions agree. A new wire rule invalidates affected instances until the rule and dependent paths are justified.

### A4-NAS-003 · QoS Rules worked path

[Existing audit](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#qos-cases) · [QosRule](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1031-L1176) · [Registry](../../../examples/NAS/schema/nas_rules.proto#L1601-L1743). Use byte offsets from the IE value and half-open intervals. This is a conditional structural example.

1. **A0 → A1.** Read TS 24.501 table 9.11.4.13.1, note 1, filter rules, use-site directions and applicable procedures independently. Partition by operation, count n, filter kind, remaining bytes and validity. Under the audited structural reading, operations 1,3,4 select full filters, 5 selects identifiers and 2,6 have no list. Test zero separately for 3 and 5. Distinguish an active empty list from no list. Distinguish Precedence P alone, P followed by the QFI octet Q, neither, and the invalid Q-only shape. Keep higher procedure restrictions open.
2. **A2 → A3.** Resolve rule ID, two-byte big-endian length L, shared control bits, alternatives #6/#7 and tail #8–10. The pinned wrappers use container end. Binding just the outer filter loop to n is a candidate correction. Never assume the correction in a proof about the snapshot. The inner component loop still ends at its own length.
3. **A4-NAS-005.** Under the count binding, prove by induction that after i complete items the cursor equals 4 plus the sum of their widths, never exceeds 3+L and leaves room for the required suffix. Base i=0 follows from the control byte after verifying L≥1 and the full frame. For the step check child width against remaining capacity before adding, consume exactly that width and decrease n−i. For identifiers the width is one. With QC-04, `01 00 03 A1 03 09`, n=1, item [4,5) leaves [5,6) for P. A loop to region end could steal P. In QC-05 changing the component length from 1 to 2 at offset 5 would cross endpoint 7. Reject that child before reading the next rule. Message recovery requires its own authorization.
4. **A4-NAS-004 → A4-NAS-001.** Independently measure the transmit list and tail, reject a sixteenth item before narrowing and check direction-specific reserved bits. Recombine with selector, parent length, sibling, failure, mapping and budget cases. If all other cells close, reconstruction yields the root for that one version. Here the source allows 6 of 24 tail combinations against 14 under the limited table reading. The eight differences and zero-count cases prevent an unconditional conclusion pending procedure review.

**Replaying the local proof.** Restrict the root to the identifier branch with an available complete frame, a permitted count, a valid prefix and a fixed tail policy. Do not assume the correct split. Generate children for the shared control byte, every index below n, exit at n, tail guard, error exits and budget cuts. The induction in step 3 gives a unique list end 4+n. For L=3 and n=1 the remainder is one byte, so under the table-only reading the sole successful tail is P. The Decode representation is the unchanged slice. Its projection must contain the identifier followed by P, no Q, and K=6. With an independently allowed send value the measured body is 1+1+1=3. Reject the sibling case with fewer than n identifier bytes by the pre-read bound, without claiming that all message-level failures are terminal. A source forcing both P and Q on that one-byte remainder leaves an explicit failed inclusion whenever only success is permitted. The certificate therefore reconstructs this conditional cell for the corrected rules and retains the snapshot mismatch. It cannot close the other branches by analogy.

## A5 · Actual admission

Apply [§§2.5–2.6](../../design/schema/semantic-contracts.md#artifact-bridge) and [Compilation Design](../../design/schema/compilation-design.md). First relate pinned imports, options, defaults, descriptors and the generated DescriptorSet to A2. Loss of a width option may yield another valid artifact. Demand evidence at generation when the reader cannot distinguish them. Check actual parsing against all observable bytes and metadata, including raw corruption. Prove support closure, unambiguous count references, units and static checks. Classify every load independently. Outcomes must be nonempty. Every outcome of an admitted logical load publishes a complete well-formed plan. Every mandatory rejection has the prescribed diagnostic and publishes nothing, even transiently. Check resource denial separately.

**A5-COMMON-006** For each A3 use prove that SourceWF(P,S) implies the static parts of Local and Rank under the registered assumptions. For each dynamic guard identify the check before the dependent effect and its failure exit. A6 preserves these checks and A7 executes them. Reject an exhaustion loop admitting zero progress without another valid rank. V1 rejects recursive schema cycles. Bounded iteration does not authorize a recursive declaration.

<a id="choice-proof"></a>
## A6 · Preserve the full relation

For SourceContract → CoreSyntax IR and IR → each ProfilePlan separately construct a forward and reverse derivation simulation under [§16.4](../../design/schema/semantic-contracts.md#compilation-equivalence). Induct on the lowering rule and plan DAG, indexed by occurrence and continuation. Match entry identity, bindings, provenance, outcomes, rejections, recovery, error priority and observable cost prefixes. Optimization must preserve both simulations, including shared nodes, fused checks and policy precomputation. Losing B from {A,B} violates equality even if execution always picks A. A6 transports the A3 meaning without deciding whether it meets Γ.

```mermaid
flowchart LR
 G["A5-COMMON-002 · Generator"] --> L["A5-COMMON-003 · Reader"]
 L --> A["A5-COMMON-001 · Load"]
 A --> I["A6-COMMON-001 · Source ↔ IR"]
 I --> P["A6-COMMON-002 · IR ↔ Plan"]
 P --> S["A7-COMMON-003 · Fixed policy"]
 S --> F["A8-COMMON-002 · FFI"]
 F --> M["A8-COMMON-005 · Actual mapping"]
 M --> W["A8-COMMON-004 · Installed calls"]
 K["A8-COMMON-003 · Build evidence"] --> W
```

## A7 · Rust refinement

Bind the [runtime](../../design/generic-codec/rust-runtime.md#policy-refinement), build, configuration, cost version and realizable policy σ **before** quantifying over calls. Under [§16.3](../../design/schema/semantic-contracts.md#execution-adequacy) prove per-input progress to permitted success or required error with enough resources. With every supported budget compare the first denied precharge, prior detectable errors, peak and cumulative use, rollback and publication. Demonstrate that adequate resources are possible. Do not resolve ambiguous decoding by policy.

Relate buffers, cursor, call frames, masks, facts, loop indices and pending writes to the plan state. Prove initialization, step simulation under the same σ, decreasing silent steps and matching terminal observations on **all** maximal paths. Check Load separately, plus allocation, checked arithmetic, aliasing, panic boundaries, isolation and concurrency. Execution cannot switch to another permitted outcome after seeing a failure. Conditional round trips require compatible domains, normalization and preservation premises in both directions.

<a id="delivery-audit"></a>
## A8 · Python and delivery

Load, Decode and Encode are the public calls. For the promised generated PB domain prove read(write(x)) = x and write(read(p)) ≡ p, modulo only authorized representation differences. Check message and field identity, presence, explicit zero, empty bytes and messages, ordered lists, active empty versus absent, CHOICE, and caller-selected encodings. Keep required invalid-input diagnostics outside this isomorphism. A4 checks the abstract map. A8 checks the actual classes, version, adapter and stable input across measurement and writing.

**A4-NAS-008 · A4-NAS-009 · A4-NAS-010** [Mapping §§6.1–6.2](../../validation/nas/nas-schema-mapping.md#pb-scalar-presence) keeps 367 candidates separate from 14 additional candidates (5+2+7). The 638 pairs break down as 14+75+46+41+12+450. The simulated collapse of absence and explicit defaults supplies counterexamples to an unrestricted inverse. The remaining 624 is conditional. No deletion is approved. Require joint recovery, no lost choices or diagnostics, and distinguish the seven decoder-only observations. X carries effective values, K the endpoint and R required evidence. Human Readable display and original wire replay are separate claims.

For each platform trace installed wheel, ABI, dependencies and generated modules to the reviewed build and loaded artifacts. Check FFI lifetime, ownership, exception translation, early rejection, resource limits and atomicity. Follow each call back to the same A4 witness and compose total representation, A5 admission, A6 equivalence and A7 progress and simulation with A4 inclusion. Repeat for each supported schema. A broken link limits the claim to the last evidenced object.

**A8-COMMON-005** Prove each actual request transformation belongs to the prebound M and each exit realizes π on its specified domain. Check success, recovery, K, R, diagnostics and the assigned entry rejections separately. Two adapters swapping 1 and 2 in both directions satisfy both inverse laws while violating M. For multiple entries require either a uniquely bound entry or proved wire dispatch. If identical bytes can denote two distinct entry requests without such a distinction, withhold the affected delivery claim. No caller Context is inferred.

### Retained design checks · finite evidence

**Finite counterexample check.** Take three observations `success A, success B, rejection`. There are seven nonempty permission sets. Each of two ordered representation slots is absent or carries one of eight outcome subsets. An empty subset represents a present input with no derivation. Classify by the first failed condition of §5.5. Of 567 combinations, 7 lack representation, 119 have an empty outcome set, 324 have unauthorized outcomes and 117 pass. All passing cases satisfy the four-set inclusions in §5.5. In 24 other cases all four sets coincide despite unauthorized outcomes, such as returning B when A was prescribed. This enumeration tests only those finite criteria. Mapping fidelity, real protocols and implementations remain separate obligations.


**Choice.** Take three outcomes A, B and C. Each source and plan set ranges over seven nonempty subsets. Fix one input and sufficient budget. Abstract policy and Rust each return one of three results. Classify 7 × 7 × 3 × 3 = 441 cases by first failure.

| Check | Cases | Interpretation |
|---|---:|---|
| Different source and plan sets | 378 | In 36 cases both executions return the same shared member, concealing the defect in an output comparison |
| Policy result outside plan | 27 | Compilation equivalence alone cannot validate policy |
| Rust differs from bound policy | 24 | In 12 cases the Rust result still belongs to the plan set |
| All three pass | 12 | Nine have multiple allowed results and fail the old per-result reachability obligation |

**Budget.** Two precharges cost 1–4 units each, giving 16 schedules. Compare ordered pairs under initial budgets 0–8. Observe completion or the first denied step and the amount charged. Of 256 pairs, 16 coincide throughout, 28 have equal totals but differ observably and 212 have unequal totals. Observations differ in 1,528 of 2,304 comparisons. At budget 1, schedules (1,2) and (2,1) deny steps two and one, with prior charges 1 and 0 respectively.

These enumerations isolate choice and cost separately. They do not cover real code, all inputs, multidimensional composition, delegation or concurrency. Also review exact fit, one unit short, simultaneous deficits, static faults before precharge, charging after recovery, unavailable platform budgets and rollback.

- Two candidates independently pass or fail forward and reverse checks. Each passing set has four possibilities, giving 16 pairs. Separate existential tests accept nine pairs. A common witness exists for seven. In the other two, different candidates cover opposite directions.
- Fix sufficient budget. For valid and mandatory-rejection inputs enumerate the eight subsets of equivalent plan, incorrect plan and prescribed rejection. The three previous §2.5 formulas alone accept six cases. The new conditions admit two. The four differences are simultaneous success and rejection for a valid source and three ways a rejected source can also publish plans.

<a id="abba-domain"></a>
### A4-NAS-007 · NAS instance audit · ABBA in Authentication Request

**Scope.** Only this occurrence in TS 24.501 V19.6.2. Assume the remaining message, entry, parent bounds and budget meet their preconditions. Fragments start at the length octet. Zero-based octet endpoints point just past the fragment.

| Evidence | Independent finding |
|---|---|
| A0–A1 · [Table 8.2.1.1.1](https://itecspec.com/3gpp/24.501/s/8.2.1.1) and [§9.11.3.10](https://itecspec.com/3gpp/24.501/s/9.11.3.10) | Mandatory LV here. The full Type 4 IE occupies 4–257 octets. Subtract one IEI and one length octet for 2–255 value octets. This occurrence omits the IEI, so the endpoint is one plus the value length. Notes 1 and 2 call for using the received length and contents |
| A0–A1 · [§5.4.1.3.2](https://itecspec.com/3gpp/24.501/s/5.4.1.3.2) | In this release the sending network in this procedure must use `02 00 00`. That does not restrict reception to the same fragment |
| A2–A3 · [NAS 2.4.0](../../../examples/README.md) · [occurrence](../../../examples/NAS/schema/nas_5gmm.proto#L147-L158) · [type](../../../examples/NAS/schema/nas_5gmm_ies.proto#L2755-L2776) · [Registry v8](../../../examples/NAS/schema/nas_rules.proto#L24564-L24576) | The occurrence specifies mandatory LV, one length octet and 2–255 value octets. The type delegates the bytes and the rule marks a known boundary. This supports framing review only. Runtime fidelity and procedure enforcement need separate evidence |

**Directional A4 counterexamples.** On reception, `02 00 01` and `03 00 00 00` require the original two and three value octets with local endpoints 3 and 4 respectively. Changing the receive maximum to 2 loses the latter. Zeroing a nonzero value violates the outcome constraint even with an unchanged success domain. If the parent ends after `03 00 00`, the value is incomplete. Normal reception no longer applies and no byte may be borrowed. Check the precise diagnostic separately under applicable error rules.

**Limits.** Static comparison supports the framing and length range here. TS 33.501 content interpretation, whole-message disposition and execution remain unproved. A claim of procedural send conformance requires identifying and verifying the layer enforcing the constant. The generic Codec's ability to encode that value alone cannot close this obligation.

## 16. Proof and implementation-design boundary

This proof plan grants no implementation authority. Follow the [generic design index](../../design/generic-codec/README.md), repository instructions and the Owner’s explicit decisions.

**Design.** Develop the Language, independent semantics, Rust design and feature-level obligations in parallel under shared IDs. Neither code nor a proof model may silently settle a specification ambiguity.

**Formal proof.** Formal proof development normally follows Owner acceptance of the complete design. Earlier bounded assurance experiments need separate explicit approval and the label **PROTOTYPE — NOT CONTRACT**. Experimental behavior cannot define the contract. Reuse Lean evidence only after matching its assumptions and domain to the accepted semantics.

**Production.** Even a small production slice requires reconciliation of the complete generic design, independent review, explicit Owner acceptance and explicit authorization to implement. Lean completion is optional for design acceptance. Acceptance alone proves neither T0–T8 nor Rust refinement.
