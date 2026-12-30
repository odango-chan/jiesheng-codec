# How to establish correctness for Jiesheng Codec

**Proof method finalized · 2026-12-30**　For supported protocol editions, encoding rules and platforms, the goal is for `load`, `decode` and `encode` in the Python package to **produce only permitted outcomes and deliver every required behavior given sufficient budget.** We distinguish assumptions established by review, goals for machine-checked proof and the scope of delivery tests. Prove sending and receiving separately. Limit round-trip claims to compatible domains.

## Proof outline

A0–A8 identify the subjects of verification. Arrows show dependencies and allow parallel work. A0–A1 establish requirements from standards. A2–A3 establish the meaning of declarations from the language. A4 compares the two. A5–A8 check that the actual tools and product preserve that meaning.

```mermaid
flowchart TD
    A0["A0 Extract requirements"] --> A1["A1 Independent protocol specification"]
    A1 --> A4["A4 Conformance and expressive completeness"]
    A2["A2 Syntax and declaration interpretation"] -->|What this Schema declares| A4
    A3["A3 Abstract constructs and composition"] -->|Permitted behavior| A4
    A2 -->|Independent interpretation and admission rules| A5["A5 Parsing, static checks and admission"]
    A3 -->|Construct premises| A5
    A5 -->|Checked source model| A6["A6 Compilation and plan preservation"]
    A3 -->|Expected behavior| A6
    A6 --> A7["A7 Rust refinement"]
    A7 --> A8["A8 Python interface and delivery"]
    A4 -->|Verified declaration and scope| Z["Correctness for the specified protocol and release"]
    A8 -->|Actual artifact and assurance limits| Z
```

**Composition condition.** A4 can establish that a declaration conforms. A5–A8 can establish that the product faithfully processes the supplied declaration. Product conformance requires the declaration verified in A4 to fall within the supported product scope and match the one used by the shipped artifact, with consistent versions, directions, input domains, budgets and external assumptions.

## A0 · Extract protocol requirements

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

### Determine the protocol input domain independently

Before examining the candidate declarations, establish the inputs to check by edition, direction and scope of responsibility. Include ordinary messages, mandatory rejections and required tolerance on receive. On send, include required structured values and values forbidden for transmission. Assess loading separately against the language and API contracts for valid, contradictory and unsupported declarations. Justify every exclusion independently. Leave unresolved cases open.

**Counterexample.** Suppose the protocol requires acceptance of A and B, but the Schema omits B. A proof restricted to messages the Schema accepts could pass by checking A alone. An independent input domain still includes B, exposing the omission as wrongful rejection or a missing outcome. Determine budget sufficiency from an agreed charging rule, independently of whether execution succeeded.

## A1 · Establish the independent protocol specification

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

## A2 · Interpret concrete Schema syntax and declarations

Fix the language version, imports, namespaces and option definitions. Independently derive the expected types, references, parameters, constraints and required metadata from the language rules. Together they form the source model (SourceContract). Its meaning is independent of storage choices in the actual loader.

- **What does the author declare?** Each valid form must have a unique interpretation. Qualified names and legal short forms referring to the same definition must agree. Specify defaults, explicit values and override precedence. State when to reject ambiguity, conflicts and invalid combinations.
- **Can the author write it?** For each abstract construct and legal combination promised to authors, exhibit a valid spelling and check its interpretation. Compiler-only nodes need no separate syntax.

## A3 · Establish the semantics of abstract constructs and composition

Given the interpreted source model, use the common semantic contracts to derive permitted encoding, decoding, rejection, recovery and consumption boundaries. These behaviors are independent of spelling. Actual execution cannot define the expected behavior.

First establish values, bit order and bounds for primitive fields. Assuming the contracts of the children, prove that SEQUENCE connects them correctly, CHOICE has enough information at the decision point, SEQUENCE OF terminates correctly and nesting respects bounds. This builds the argument up to complete messages by **structural induction**. Each composition theorem identifies its static premises and runtime checks. A5 verifies the static premises, A6 preserves runtime checks and A7 proves correct execution.

### One field, three questions

Suppose `(BITS)` is the imported field-width option in scope. Consider `uint32 code = 1 [(BITS) = 3];`. Here `1` is the field number.

| Layer | Claim | Error exposed |
|---|---|---|
| A2 · Spelling | Name resolution gives an unsigned integer with a declared width of 3 bits. | Treating a short form and a qualified name as equivalent when they resolve to different options. |
| A3 · Behavior | Under the selected encoding rule and with enough space, 3 bits represent 0–7 and success advances exactly 3 bits. | Inserting unintended byte alignment between two bit fields. |
| A5 · Actual extraction | Recover the field and width from the actual DescriptorSet and check type and width as specified. | Losing the option on input and using the host type width. |

Even if all three claims hold, a protocol requirement of 4 bits at this position would make this Schema fail A4.

## A4 · Establish instance conformance and expressive completeness

### Which distinctions must the mappings preserve?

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

### How can one instance establish expressive completeness?

Induction covers existing constructs. Check each protocol constraint against the actual declarations and verify composition premises at each occurrence. Trace restrictions found only in the Schema to a protocol or API requirement to prevent the declarations from silently narrowing the valid input domain.

- **Is every outcome permitted?** Check consumption endpoints, retained information, rejection and recovery as well as successful values and bytes.
- **Does every obligation hold?** Check all required inputs against the protocol without narrowing the scope to implementation resource limits. All inputs requiring success must succeed. Preserve mandatory rejection and local recovery. Where several encodings are permitted, choose one as authorized by the contract.

Fix the reviewed protocol specification $P$, the representation mappings and the language version including its encoding rules. Let $L$ be the set of all well-formed Schemas expressible in that version. Write $\operatorname{Conforms}(S,P)$ when declaration $S$ meets both requirements above together across all applicable inputs. Expressive completeness for this scope means

$$
\exists S\in L,\quad \operatorname{Conforms}(S,P).
$$

Proving this property for one actual Schema establishes both its conformance and the language’s expressive power for that protocol scope. **The same declaration** must handle every input and rule combination. Choosing a different declaration per input would not suffice. A failed Schema rules out only that formulation. The NAS result does not automatically extend to PFCP or NGAP.

## A5 · Verify actual parsing, static checks and admission

A5 and A6 jointly verify one public `load` call. The checked source model marks their logical boundary even if the implementation fuses steps. A5 checks actual input against the declaration interpretation from A2 and static premises from A3. A6 verifies compilation from that model.

1. **Source to artifact.** For a DescriptorSet attributed to a particular `.proto`, pin the source, imports, option definitions and tool version. Interpret the source independently under A2 and check that the generated artifact preserves every distinction affecting behavior. For invalid source, check the specified rejection in the source tool. A loader accepting only a DescriptorSet need not recheck source syntax. The internal correctness of external `protoc` may be an explicit trust assumption. State the scope checked. For direct DescriptorSet input with no evidence of source correspondence, the claim covers only that artifact.
2. **Artifact to source model.** Check the actual parser’s types, fields, references, options, explicit presence and required metadata. Never derive expectations from the loader’s own output. If generation drops an option but leaves valid bytes, the loader alone cannot recover the author’s intent.
3. **Admission and rejection.** Fix the scope in advance from the language version and support contract. Given sufficient budget, admit every supported well-formed declaration. Reject malformed inputs, contradictions and unsupported required semantics as specified, with the required phase and error class. Publish no partial plan. Preserve checks that depend on message data for runtime.

## A6 · Establish compilation and plan preservation

Prove **observational equivalence** separately from the source model to CoreSyntax IR, from IR to ProfilePlan and across each optimization. Preserve permitted send and receive relations, required rejection and recovery, observable effects of runtime checks and required metadata in both directions. Check resources in the agreed units and bounds. Relate these models to the actual plan produced. A handwritten snapshot establishes properties of that snapshot alone.

**Joint conclusion of A5 and A6.** In the agreed environment with sufficient budget, actual `load` must produce an equivalent plan for every supported well-formed declaration. Equivalence conditional on success alone would allow a loader to reject everything.

## A7 · Establish Rust refinement

From ProfilePlan to the abstract executor and then to the pinned Rust revision and configuration, prove that each step makes only permitted choices and fulfills all obligations. Bind the argument to real code paths. Verify safety, termination, charging, the first error and its offset, and failure atomicity. A5 and A6 own the functional requirements for loading and compilation. A7 connects the model guarantees to the concrete code.

**One choice has different consequences at different layers.** Suppose the protocol allows encoding A or B and gives callers no right to choose. A Schema prescribing only A can conform. If the Schema explicitly permits both, a compiler that removes B from the plan breaks observational equivalence. If the plan retains both and lets the implementation choose, Rust can refine it by always producing A. If callers can request B, always producing A violates an obligation.

**Available budget.** For each required call, including loading, sending, receiving and required rejection, prove that the platform can supply at least one budget sufficient under the agreed accounting rules. Prove termination and required behavior for every supported sufficient budget. A fixed-budget promise requires the same budget to cover all calls. If a valid message requires 100 units and the platform supplies at most 80, that message falls outside what the platform can deliver. Even under a shortfall, execution must terminate safely and handle exhaustion as specified.

## A8 · Verify the Python interface and delivery

Relate Python calls through PyO3 to the Rust revision checked in A7. Check values, absence versus explicit zero, selected alternatives, exceptions and lifetimes. Verify each platform’s wheel against its source, dependencies, build configuration and ABI, then install and test it. Include interface logic affecting protocol decisions in the core proof.

| Evidence | What it can establish |
|---|---|
| Independent human review | Establish scope and fidelity of interpretations and specifications. Make trust assumptions for tools, runtimes and external delegates explicit. |
| Automated checks | Check references, mappings, gaps and conflicts. An inventory cannot rule out omitted clauses. |
| Machine-checked proof | Under formalized premises, establish specification properties, expressibility, instance conformance, loading and compiler preservation, and implementation refinement. |
| Engineering validation | Provide evidence for the actual generated artifacts, bindings and installed packages checked. Code-level proof of the Go reference implementation, conversion-only Python wrappers and PyO3 bindings can wait. |

**Machine-checked proofs of Rust do not extend automatically to a Python package supported only by review and tests.**

## How does the argument extend to PFCP and NGAP?

**Standardize the representation of abstract values, boundaries, errors and budgets and use a common proof method. Establish scope, encoding rules and send and receive behavior independently for each protocol.** Reuse a theorem only when the operation’s meaning, units and premises match. Identical type names do not guarantee identical wire encoding.

### Verify fidelity from normative sources to internal representations

Both paths may start from the same standard. If one unchecked converter generates both the expected specification and the candidate declarations, agreement establishes only internal consistency. Prove that the translation preserves meaning or check it against the original definitions using a method independent of that converter. Record any unchecked part as an explicit assumption or gap.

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

## Identifiers and ownership

Use **`layer-scope-serial`**. For example, `A4-NAS-001` denotes the NAS-specific item in layer A4 with serial 001. These examples have no formal assignments yet.

| Layer | Example identifier | Subject |
|---|---|---|
| A0 · Extraction | `A0-NAS-001` | Coverage of root standards and applicable references, with sources and decisions |
| A1 · Protocol specification | `A1-NAS-001` | Coverage, consistency and feasibility of receive rules |
| A2 · Concrete syntax | `A2-COMMON-001` | Equivalent legal spellings resolve to the same option |
| A3 · Abstract semantics | `A3-COMMON-001` | Progress and termination of bounded repetition |
| A4 · Conformance | `A4-NAS-001` | The actual declaration preserves the next IE after locally ignoring an invalid one |
| A5 · Admission | `A5-COMMON-001` | The actual parser preserves the width option and checks validity |
| A6 · Compilation | `A6-COMMON-001` | Plan optimization preserves runtime checks |
| A7 · Rust refinement | `A7-COMMON-001` | No partial commit on budget exhaustion |
| A8 · Delivery | `A8-COMMON-001` | Python bindings distinguish absence from explicit zero |

**Classify the claim.** `COMMON` covers claims independent of specific protocol clauses, reusable when their premises hold. Use `NAS`, `PFCP` or `NGAP` for claims that depend on specific clauses or instances. A general theorem illustrated with a NAS sample remains common. Checking its premises for that NAS instance belongs to NAS. Record applicable encoding rules such as APER separately.
- **Record dependencies by claim.** Each item has one primary layer. A0 identifiers track human evidence without adding theorems. Assign separate identifiers to distinct claims about the same rule. For example, A5 references the interpretation rule from A2. A5 proves that actual extraction agrees with it.
- **Retain traceability.** Start at `001` independently per layer and scope. Never recycle retired numbers. Assign a new identifier to a changed claim and link its predecessor. Track revision, direction, dependencies, evidence and status separately. Preserve earlier A0–A5 classifications and identifiers such as T0–T8 by source revision, section and original identifier. Remap by claim. Matching numbers alone cannot transfer conclusions or evidence.

## Semantic Contracts issues for later reconciliation

**These two issues remain open for contract review.** Finalizing the method leaves the existing contract definitions unchanged.

| Location | Current wording and risk | Open contract decision |
|---|---|---|
| §2.2, §5, §16.5 | `MeaningSource`, `EncSpec` and `DecSpec` depend on source declarations. `WireAdmissible` and `WireValueAdmissible` derive from source relations. Using them to define mandatory protocol inputs could exclude counterexamples to an incorrect declaration. | Separate the protocol and source contract domains. Specify their correspondence, independent basis and required coverage directions. |
| §5.1, §16.3–§16.4 | §16.3 requires a corresponding execution for every `PlanEnc` outcome with sufficient budget. This exceeds the requirement to choose any one legal encoding. §16.4 separately requires equivalent source and plan send and receive relations. | Decide whether the abstract executor represents all permitted choices, where deterministic selection occurs and which choices the API must preserve. Implementation refinement cannot replace compiler equivalence. |

This decision finalizes the A0–A8 proof method and numbering convention. Individual proofs, protocol extensions and migration of previous records remain future work.
