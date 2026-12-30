# How to establish correctness for Jiesheng Codec

**Method proposed for review**　For supported protocol editions, encoding rules and platforms, the goal is for `load`, `decode` and `encode` in the Python package to **produce only permitted outcomes and deliver every required behavior given sufficient budget.** We distinguish assumptions established by review, goals for machine-checked proof and the scope of delivery tests. Prove sending and receiving separately. Limit round-trip claims to compatible domains.

## 1. How do we establish coverage of protocol requirements?

For NAS, fix the applicable editions of TS 24.501 and TS 24.007 and the responsibilities of the public Codec. Derive requirements independently from the standards before checking the Schema.

- **Clause coverage.** Review message tables, IE definitions, notes, exceptions, annexes and procedural clauses affecting coding, section by section. Justify exclusions and identify delegation boundaries and retained obligations.
- **Reference closure.** Follow internal and cross-standard references from applicable clauses. Preserve cycles and deduplicate by edition, clause and applicability conditions until no new items emerge.

| NAS dimension | Typical checks |
|---|---|
| Messages and IE framing | Header, M/C/O, IEI, T, V, TV, LV, TLV, LV-E, TLV-E and their legal type combinations |
| Values and composition | Bit fields, shared octets, enumerations, octet strings, sequences, alternatives, repetition and nesting |
| Boundaries and dependencies | Fixed sizes, length prefixes, counts, parent endpoints, selectors, presence conditions and cross-field constraints |
| Receive behavior | Acceptance, rejection, ignoring or local recovery for unknown or duplicate IEs, invalid lengths and reserved values |

Enumerate categories explicitly listed by the standard. Check inferred categories against the clauses. Reference closure only establishes that following references yields no new items. Check clauses for omissions, trace requirements back to their sources, resolve material open questions and independently review scope and interpretation. **Human reviewers establish complete extraction and faithful interpretation as premises. Machines can check only what the specification captures.**

### Constraint 1. Determine the protocol input domain independently

Before examining the candidate declarations, establish the inputs to check by edition, direction and scope of responsibility. Include ordinary messages, mandatory rejections and required tolerance on receive. On send, include required structured values and values forbidden for transmission. Assess loading separately against the language and API contracts for valid, contradictory and unsupported declarations. Justify every exclusion independently. Leave unresolved cases open.

**Counterexample.** Suppose the protocol requires acceptance of A and B, but the Schema omits B. A proof restricted to messages the Schema accepts could pass by checking A alone. An independent input domain still includes B, exposing the omission as wrongful rejection or a missing outcome. Determine budget sufficiency from an agreed charging rule, independently of whether execution succeeded.

## 2. How do we establish expressive completeness for a protocol?

### Constraint 2. Share mathematical definitions and establish each side independently

**Reuse the mathematical definitions in Semantic Contracts. Derive protocol constraints independently.** For the same input, distinguish what the standard permits and requires from what the declarations can produce.

| Layer | Reuse | Determine for this case |
|---|---|---|
| Common semantics | Definitions of structured values, byte strings, presence, consumption endpoints, retained information, errors and budgets | Observations and units relevant to the requirement |
| Protocol specification | The form of send and receive relations and rejection conditions | Direction, premises, required behavior and allowed outcomes for each clause |
| Schema semantics | Interpretation rules for fields, alternatives, repetition and nesting | Behavior derived from the actual declarations, checked against each protocol constraint |

Turn each decision into a conditional proposition linked to its source. For each applicable direction, identify the inputs triggering the rule, then constrain permitted outcomes and required behavior. Add only protocol-specific constraints. There is no need to duplicate NAS types or write a reference codec.

For example, the receive relation `DecSpec` already provides the input byte string `B`, structured value `X`, consumption endpoint `K` and retained information `R`. Both `DecSpec` and the send relation `EncSpec` take a source declaration parameter. Independently check any condition that depends on the declaration under review against the standard before accepting it as a protocol requirement. Record a semantic gap if existing definitions cannot distinguish cases for which the protocol requires different outcomes.

**Independence check.** Fix the protocol, API contract and scope. Deliberately corrupt a length, condition or selector in the Schema. The protocol input domain, triggers, expected boundaries and permitted outcomes must stay unchanged. If expectations change, investigate shared extraction or calculation logic that has not been independently verified.

**Example · Ignoring an IE locally.** Suppose reviewers establish that the receiver must ignore an invalid value in a particular class of IE and continue parsing. This example illustrates how to translate that judgment.

| Element | Constraint |
|---|---|
| Premises | The only defect in message `B` is the IE value. The standard independently determines the IE’s end offset `e`. A valid IE follows immediately. The message ends at offset `b`. Offsets are in bytes and budget is sufficient. |
| Required behavior | Decoding must succeed. The invalid value has no effect. The next IE’s value in `X` must match the protocol interpretation starting at `e`, with final `K = b`. Check `R` against independently justified retention or reporting rules. |
| Counterexample and limit | Success that loses the next IE still violates the specification. A length exceeding the parent boundary falls outside the premises. Apply the boundary error rule separately. |

**Review yields checked constraints and their applicability conditions.** Reviewers check the premises and conclusion against the original clause and supply an input that triggers the rule. This guards against a claim that holds only because its premises never apply. Taking `e` directly from the Schema’s length calculation could reproduce the same error on both sides.

### Can the specification guide the codec as a whole?

After finding examples for individual rules, check all rules together over the independent input domain. Suppose the receiver must accept if the first bit is 0 and reject if the second bit is 0. Each rule has a witness, yet `00` triggers both and `11` triggers neither.

| Check | Condition for passing |
|---|---|
| Coverage | Each input has an applicable rule or a documented basis for classifying it as unspecified, delegated or out of scope. Unresolved cases remain open. |
| Consistency | After applying priorities and exceptions, each input requiring action admits at least one outcome satisfying all applicable requirements together. |
| Feasibility | The interface inputs and facts available at the decision point suffice to determine a compliant action. Cases indistinguishable at that point must admit a common action. |

For example, suppose the same message at the same entry point requires acceptance in one external procedure state and rejection in another. A generic codec with no Context cannot make that decision. Check the clauses to determine whether the upper layer owns it. If the codec remains responsible, record an interface gap. Reclassifying the rule as metadata cannot establish coverage.

### Constraint 3. Prove that semantic mappings preserve required distinctions

The protocol and Schema may represent a value differently. First identify observable behavior from the protocol and API contract, then fix the correspondence between representations. Verify the mapping itself. Never adjust it to fit an individual test result.

- **Input mapping.** Decode the same bounded message. For encoding, prove that every required protocol value has a Schema representation. Values requiring mutually exclusive behavior must remain distinguishable after conversion. If the API rejects invalid inputs early, check the error and phase.
- **Outcome mapping.** Use $\pi$ to project Schema outcomes onto protocol observations. Define it for every possible outcome, including errors. Remove only justified representation differences. Preserve required presence, alternatives, multiplicity, order, exact endpoints and error information. Never decode the original message again to fill in missing fields or use sorting or deduplication to hide required distinctions.

For example, an omitted length may require derivation while an explicit zero requires validation. Mapping both to zero makes them indistinguishable to the engine. Correct internal arithmetic cannot make that mapping valid.

**Mappings may only change representation.** Suppose Python computes the IEI and length and assembles the message before handing it to a Schema with a single `bytes` field. Correct output establishes only byte forwarding. Language constructs and encoding rules within the proof scope must express all layout, selection, length, condition, constraint and error-handling decisions assigned to this layer. State external delegates’ responsibilities and assumptions separately. Credit only verified interface and boundary properties.

Return to the local ignore example. Fix direction and budget. The subscript $P$ denotes independently reviewed protocol requirements and $S$ denotes the candidate declarations. Let $I_P$ be the independently established protocol input domain, $H_P(B)$ the clause premises and $\mathcal{A}_P(B)$ the outcomes permitted by the clause. Derive $D_S(B)$, including failures, solely by interpreting those declarations under the language rules. Compare afterwards. Filtering out nonconforming results with the protocol requirements before comparison would invalidate the proof.

$$
\forall B\in I_P,\quad H_P(B)\Rightarrow
\left(D_S(B)\ne\varnothing\ \land\ \pi[D_S(B)]\subseteq\mathcal{A}_P(B)\right).
$$

$\pi[D_S(B)]$ maps every outcome. This example requires success, so the permitted set excludes rejection. Nonemptiness rules out a declaration with no result. Inclusion rules out wrongful rejection and a “success” that loses the next IE. Inputs outside these premises still require another applicable rule or a justified exclusion. Termination of concrete code requires a separate implementation proof.

### From one constraint to the whole protocol

First establish correct values, bit order and bounds for primitive fields. Assuming each component meets its contract, prove that SEQUENCE elements hand off correctly, CHOICE has enough information at the decision point, SEQUENCE OF terminates correctly and nested structures stay within bounds. This reasoning from fields to complete messages is **structural induction**.

Induction covers existing constructs. Check each protocol constraint against the actual declarations and verify composition premises at each occurrence. Trace restrictions found only in the Schema to a protocol or API requirement to prevent the declarations from silently narrowing the valid input domain.

- **Is every outcome permitted?** Check consumption endpoints, retained information, rejection and recovery as well as successful values and bytes.
- **Does every obligation hold?** Check all required inputs against the protocol without narrowing the scope to implementation resource limits. All inputs requiring success must succeed. Preserve mandatory rejection and local recovery. Where several encodings are permitted, choose one as authorized by the contract.

**How can one Schema establish expressive completeness?** Fix the reviewed protocol specification $P$, the representation mappings and the language version including its encoding rules. Let $L$ be the set of all well-formed Schemas expressible in that version. Write $\operatorname{Conforms}(S,P)$ when declaration $S$ meets both requirements above together across all applicable inputs. Expressive completeness for this scope means

$$
\exists S\in L,\quad \operatorname{Conforms}(S,P).
$$

Proving this property for one actual Schema establishes both its conformance and the language’s expressive power for that protocol scope. **The same declaration** must handle every input and rule combination. Choosing a different declaration per input would not suffice. A failed Schema rules out only that formulation. The NAS result does not automatically extend to PFCP or NGAP.

## 3. How does the argument reach the product?

### Constraint 4. Distinguish conformance, observational equivalence and implementation refinement

The table proposes a division of proof obligations. Contract wording that needs reconciliation is recorded at the end.

| Compared objects | Relation | Proof obligation |
|---|---|---|
| Protocol specification and actual Schema | Conformance | Compare over the independent domain using verified mappings. Forbid unauthorized outcomes and preserve every required behavior. |
| Schema, CoreSyntax IR and ProfilePlan | Observational equivalence | Prove that each translation and optimization preserves allowed send and receive relations, rejection behavior and required metadata in both directions. Check resource use against the units and bounds in the contract. |
| ProfilePlan, abstract executor and Rust | Implementation refinement | At each step, permit only authorized choices, preserve mandatory behavior, and establish safety, termination and failure atomicity. |

**One choice has different consequences at different layers.** Suppose the protocol allows encoding A or B and gives callers no right to choose. A Schema prescribing only A can conform. If the Schema explicitly permits both, a compiler that removes B from the plan breaks observational equivalence. If the plan retains both and lets the implementation choose, Rust can refine it by always producing A. If callers can request B, always producing A violates an obligation.

**How do we rule out claims that pass because execution is impossible?**

- **Actual loading.** Determine support from the version and API contract first. For every well-formed declaration in scope, the actual `load` must succeed in the agreed environment with sufficient budget and return a plan observationally equivalent to the source. Proving only that successful loads yield correct plans would let a loader reject everything. Reject contradictory declarations and unsupported required semantics as specified, without publishing a partial plan.
- **Available budget.** For each required call, including loading, sending, receiving and required rejection, prove that the platform can supply at least one budget sufficient under the agreed accounting rules. Prove termination and required behavior for every supported sufficient budget. A fixed-budget promise requires the same budget to cover all calls. If a valid message requires 100 units and the platform supplies at most 80, that message falls outside what the platform can deliver. Even under a shortfall, execution must terminate safely and handle exhaustion as specified.

```mermaid
flowchart TD
    P["A0 Clauses and API contract"] --> R["Independent domain and checked constraints"]
    C["Semantic Contracts"] -->|Mathematical definitions| R
    C -->|Construct semantics| M["A1 Generic properties and declaration semantics"]
    S["Actual Schema"] --> M
    R --> J["A2 Conformance under verified mappings"]
    M --> J
    J -->|One declaration as witness| L["A1 Expressive completeness for this scope"]
    J -->|Successful load and observational equivalence| D["A3 Plan meets specification"]
    D -->|Refinement and budget guarantees| E["A4 Rust behavior conforms"]
    E -->|Interface and artifact checks| F["A5 Python delivery assurance"]
```

| Evidence | Responsibility and limits |
|---|---|
| Independent human review | Check that the scope, interpretation of clauses and mathematical constraints correspond faithfully. |
| Automated checks | Check references, bidirectional mappings, gaps and conflicts. An inventory alone cannot rule out missing source clauses. |
| Machine-checked proof | Check coverage, consistency and decision inputs for formalized rules. Prove generic properties, mapping fidelity, instance conformance, loading, compiler preservation, budget guarantees and implementation refinement. For the pinned Rust version, prove correct charging, first error and offset, and no partial commit on failure. |
| Engineering validation | Review and test values, presence, branches, exceptions and lifetimes across Python and Rust via PyO3. Verify wheel provenance per platform and test after installation. |

Code-level proof of the Go reference implementation and conversion-only Python wrappers and PyO3 bindings can wait. Include any logic affecting protocol decisions in the core proof. Make trust assumptions for tools, runtimes and external delegates explicit and verify their boundaries.

Combine conclusions only if versions, input domains, delegation assumptions and per-call budgets match. **Machine-checked proofs of Rust do not extend automatically to a Python package supported only by review and tests.**

## 4. Extending the approach from NAS to PFCP and NGAP

**Standardize the representation of abstract values, boundaries, errors and budgets and use a common proof method. Establish scope, encoding rules and send and receive behavior independently for each protocol.** Reuse a theorem only when the operation’s meaning, units and premises match. Identical type names do not guarantee identical wire encoding.

### Constraint 5. Verify fidelity from normative sources to internal representations

Both paths may start from the same standard. If one unchecked converter generates both the expected specification and the candidate declarations, agreement establishes only internal consistency. Prove that the translation preserves meaning or check it against the original definitions using a method independent of that converter. Record any unchecked part as an explicit assumption or gap.

For the loading path, pin the source version and check that the actual DescriptorSet corresponds to the very Schema whose conformance was established. Check parsed types, options, references and rules against the bytes, then check the intermediate representation and the plan actually loaded. A handwritten model snapshot cannot establish this correspondence.

| Protocol and role | Potential reuse | Independent checks or additional proofs |
|---|---|---|
| NAS · first target | Bit fields, sequences, alternatives, repetition and bounded regions | Shared octets, IE framing, M/C/O, directional constraints and receive error handling |
| PFCP · next cross-check | Length bounds, nested scopes and termination of repetitions under the same premises | Derive requirements independently from TS 29.244. Check that grouped IE lengths cover complete encodings of embedded IEs, that repetition and conditions for same-type IEs use the correct scope, and that exit restores the parent scope. |
| NGAP · later extension | General properties of ASN.1 abstract values, alternatives, lists and bounded reads and writes | Derive requirements from TS 38.413 for ASN.1 definitions and X.691 for aligned PER (APER). Prove constraint-dependent widths, length handling, alignment, extension bits and the mappings that select open types by procedure code or IE identifier. |

For example, PFCP grouped IE lengths count octets. When PER encodes a SEQUENCE OF element count, that count cannot be treated as a byte length. The former requires the children to fill the declared region exactly. The latter requires the specified number of elements to be decoded while respecting the parent bound at each step.

**PFCP · Check information preservation through multiplicity.** Suppose a group permits two IEs of the same type and the receiver must retain both. An implementation that skips the second may still get the length and cursor right and terminate safely. Derive the multiplicity requirement independently for this level. Preserve both instances in the mapping and compare positions when order matters. Check each parent group separately to prevent merging across scopes.

**NGAP · Check translation with an extension marker.** Check constraints, extension markers and identifier-to-open-type bindings against the standard ASN.1 modules and information object sets. Independently determine observable bit order and boundaries using APER. If one converter drops an extension marker on both paths, agreement cannot pass a check against the original definition. Cover root values, extension values and the prescribed handling of unknown extensions where applicable.

**Reuse criterion.** If only instances or parameters change, independently check the protocol mapping, arguments and theorem premises, then reuse established generic properties. For new encoding behavior, define and prove it at the encoding-rule layer first. Recheck affected compositions, compilation, Rust paths and interfaces. Extend the common contract only when its semantics cannot express the requirement.

**Preserve existing commitments when extending the language.** For example, when NGAP support introduces APER, prove that loading, sending, receiving, rejection and resource guarantees still meet the original contract for existing NAS versions, declarations and input domains. Prove isolation of the new paths or re-establish affected properties. An intentional semantic change requires a distinct version and an explicit impact assessment before prior results can be reused.

## 5. How do identifiers show the assurance layer and scope?

Use **`layer-scope-serial`**. For example, `A2-NAS-001` denotes the NAS-specific item in layer A2 with serial 001. The examples below illustrate the proposed convention. No identifiers have been assigned.

| Layer | Question | Illustrative identifier and subject |
|---|---|---|
| A0 · Sources and decisions | What supports this requirement? | Keep the clause, edition and any necessary decision on the relevant entry. No separate proof identifier. |
| A1 · Expressive power | Can the fixed language express the requirements? | `A1-COMMON-001` Progress conditions for bounded repetition. `A1-NAS-001` Whether one declaration covers all required NAS combinations. |
| A2 · Instance conformance | Does the selected Schema and Profile combination meet the protocol? | `A2-NAS-001` Continue parsing after a local ignore. `A2-PFCP-001` Preserve multiplicity within a group. `A2-NGAP-001` Preserve extension markers. |
| A3 · Loading and compilation | Do actual loading and transformations preserve meaning? | `A3-COMMON-001` Supported well-formed declarations load successfully and yield equivalent plans. |
| A4 · Rust refinement | Does the concrete implementation fulfill its contract? | `A4-COMMON-001` No partial commit on budget exhaustion. |
| A5 · Interface and delivery | Does the installed artifact preserve the API contract? | `A5-COMMON-001` Python bindings distinguish absence from explicit zero. |

- **Classify the claim.** `COMMON` covers claims independent of specific protocol clauses, reusable when their premises hold. Use `NAS`, `PFCP` or `NGAP` for claims that depend on specific clauses or instances. A general theorem illustrated with a NAS sample remains common. Checking its premises for that NAS instance belongs to NAS. Record applicable encoding rules such as APER separately.
- **Link dependencies.** Layers identify what is checked. They impose no execution order. General construct properties from A1 can support A2. A2 conformance of an actual declaration can supply the witness for the overall A1 existence claim. A2 must never assume that claim. Assign each item to one layer by its primary question. Give distinct claims in different layers separate identifiers and record dependencies.
- **Keep identifiers stable.** Start at `001` independently for each layer and scope. Never recycle retired numbers. Give a changed claim a new identifier linked to its predecessor. Track revision, direction, evidence and status separately. Retain subquestions such as A1.1–A1.6 and original identifiers such as T0–T8 as cross-references. Distinguish historical entries by source revision, section and original identifier.

## 6. Semantic Contracts issues for later reconciliation

**Record only. Reconcile after the proof method is approved.** These issues concern the relationship between the existing contract and this proposal. No contract definition has changed.

| Location | Current wording and risk | Decision after approval |
|---|---|---|
| §2.2, §5, §16.5 | `MeaningSource`, `EncSpec` and `DecSpec` depend on source declarations. `WireAdmissible` and `WireValueAdmissible` derive from source relations. Using them to define mandatory protocol inputs could exclude counterexamples to an incorrect declaration. | Separate the protocol and source contract domains. Specify their correspondence, independent basis and required coverage directions. |
| §5.1, §16.3–§16.4 | §16.3 requires a corresponding execution for every `PlanEnc` outcome with sufficient budget. This exceeds the requirement to choose any one legal encoding. §16.4 separately requires equivalent source and plan send and receive relations. | Decide whether the abstract executor represents all permitted choices, where deterministic selection occurs and which choices the API must preserve. Implementation refinement cannot replace compiler equivalence. |

This draft reviews the method only. Machine-checked proofs and protocol extensions are future objectives.
