# How to establish correctness for Jiesheng Codec

**Method proposed for review**　For supported protocol editions, encoding rules and platforms, establish that the Python package’s `load`, `decode` and `encode` **produce only permitted outcomes and deliver every required behavior given sufficient budget.** Prove sending and receiving separately. Limit round-trip claims to compatible domains.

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

Enumerate categories explicitly listed by the standard. Check inferred categories against the clauses. Reference closure only establishes that following references yields no new items. Check clauses for omissions, trace requirements back to their sources, resolve material open questions and independently review scope and interpretation.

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

### Constraint 3. Prove that semantic mappings preserve required distinctions

The protocol and Schema may represent a value differently. First identify observable behavior from the protocol and API contract, then fix the correspondence between representations. Verify the mapping itself. Never adjust it to fit an individual test result.

- **Input mapping.** Decode the same bounded message. For encoding, prove that every required protocol value has a Schema representation. Values requiring mutually exclusive behavior must remain distinguishable after conversion. If the API rejects invalid inputs early, check the error and phase.
- **Outcome mapping.** Use $\pi$ to project Schema outcomes onto protocol observations. Define it for every possible outcome, including errors. Remove only justified representation differences. Preserve required presence, alternatives, multiplicity, order, exact endpoints and error information. Never decode the original message again to fill in missing fields or use sorting or deduplication to hide required distinctions.

For example, an omitted length may require derivation while an explicit zero requires validation. Mapping both to zero makes them indistinguishable to the engine. Correct internal arithmetic cannot make that mapping valid.

Return to the local ignore example. Fix direction and budget. The subscript $P$ denotes independently reviewed protocol requirements and $S$ denotes the candidate declarations. Let $I_P$ be the independently established protocol input domain, $H_P(B)$ the clause premises and $\mathcal{A}_P(B)$ the outcomes permitted by the clause. Derive $D_S(B)$, including failures, solely by interpreting those declarations under the language rules. Compare afterwards. Filtering out nonconforming results with the protocol requirements before comparison would invalidate the proof.

$$
\forall B\in I_P,\quad H_P(B)\Rightarrow
\left(D_S(B)\ne\varnothing\ \land\ \pi[D_S(B)]\subseteq\mathcal{A}_P(B)\right).
$$

$\pi[D_S(B)]$ maps every outcome. This example requires success, so the permitted set excludes rejection. Nonemptiness rules out a declaration with no result. Inclusion rules out wrongful rejection and a “success” that loses the next IE. Inputs outside these premises still require another applicable rule or a justified exclusion. Termination of concrete code requires a separate implementation proof.

### From one constraint to the whole protocol

First establish correct values, bit order and bounds for primitive fields. Assuming each component meets its contract, prove that SEQUENCE elements hand off correctly, CHOICE has enough information at the decision point, SEQUENCE OF terminates correctly and nested structures stay within bounds. This reasoning from fields to complete messages is **structural induction**.

Induction covers existing constructs. Check each protocol constraint against the actual declarations, verify composition premises at each occurrence and check joint consistency. Trace restrictions found only in the Schema to a protocol or API requirement to prevent the declarations from silently narrowing the valid input domain.

- **Is every outcome permitted?** Check consumption endpoints, retained information, rejection and recovery as well as successful values and bytes.
- **Does every obligation hold?** With sufficient budget, all inputs requiring success must succeed. Preserve mandatory rejection and local recovery. Where multiple encodings are permitted, select one according to the contract.

If **one well-formed Schema using only generic language constructs satisfies all constraints for every applicable input**, it conforms. That concrete expression also establishes expressive completeness for this scope. A failed Schema rules out only that formulation.

## 3. How does the argument reach the product?

### Constraint 4. Distinguish conformance, observational equivalence and implementation refinement

The table proposes a division of proof obligations. Contract wording that needs reconciliation is recorded at the end.

| Compared objects | Relation | Proof obligation |
|---|---|---|
| Protocol specification and actual Schema | Conformance | Compare over the independent domain using verified mappings. Forbid unauthorized outcomes and preserve every required behavior. |
| Schema, CoreSyntax IR and ProfilePlan | Observational equivalence | Prove that each translation and optimization preserves allowed send and receive relations, rejection behavior and required metadata in both directions. Check resource use against the units and bounds in the contract. |
| ProfilePlan, abstract executor and Rust | Implementation refinement | At each step, permit only authorized choices, preserve mandatory behavior, and establish safety, termination and failure atomicity. |

**One choice has different consequences at different layers.** Suppose the protocol allows encoding A or B and gives callers no right to choose. A Schema prescribing only A can conform. If the Schema explicitly permits both, a compiler that removes B from the plan breaks observational equivalence. If the plan retains both and lets the implementation choose, Rust can refine it by always producing A. If callers can request B, always producing A violates an obligation.

```mermaid
flowchart TD
    P["Protocol clauses and API contract"] --> R["Independent domain and constraints"]
    C["Semantic Contracts"] -->|Mathematical definitions| R
    C -->|Construct semantics| M["Meaning of declarations"]
    S["Actual Schema"] --> M
    R --> J["Prove conformance using verified mappings"]
    M --> J
    J --> L["Language covers this scope"]
    J -->|Observational equivalence| D["Plan meets specification"]
    D -->|Implementation refinement| E["Rust behavior conforms"]
    E -->|Interface and artifact checks| F["Python delivery assurance"]
```

| Evidence | Responsibility and limits |
|---|---|
| Independent human review | Check that the scope, interpretation of clauses and mathematical constraints correspond faithfully. |
| Automated checks | Check references, bidirectional mappings, gaps and conflicts. An inventory alone cannot rule out missing source clauses. |
| Machine-checked proof | Prove generic construct properties, instance conformance, mapping fidelity and the relations above. Separately show that loading accepts or rejects as required, and that the pinned Rust code charges correctly, reports the correct first error and offset, and commits no partial results on failure or budget exhaustion. |
| Engineering validation | Review and test values, presence, branches, exceptions and lifetimes across Python and Rust via PyO3. Verify wheel provenance per platform and test after installation. |

Code-level proof of the Go reference implementation and conversion-only Python wrappers and PyO3 bindings can wait. Include any logic affecting protocol decisions in the core proof. Make trust assumptions for tools, runtimes and external delegates explicit and verify their boundaries.

Combine conclusions only if versions, input domains, delegation assumptions and per-call budgets match. **Machine-checked proofs of Rust do not extend automatically to a Python package supported only by review and tests.**

## 4. Extending the approach from NAS to PFCP and NGAP

**Standardize the representation of abstract values, boundaries, errors and budgets and use a common proof method. Establish scope, encoding rules and send and receive behavior independently for each protocol.** Reuse a theorem only when the operation’s meaning, units and premises match. Identical type names do not guarantee identical wire encoding.

### Constraint 5. Verify fidelity from normative sources to internal representations

Both paths may start from the same standard. If one unchecked converter generates both the expected specification and the candidate declarations, agreement establishes only internal consistency. Prove that the translation preserves meaning or check it against the original definitions using a method independent of that converter. Record any unchecked part as an explicit assumption or gap.

For the loading path, pin the source version. Check parsed types, options, references and rules against the DescriptorSet bytes, then check the intermediate representation and the plan actually loaded. A handwritten model snapshot cannot establish this correspondence.

| Protocol and role | Potential reuse | Independent checks or additional proofs |
|---|---|---|
| NAS · first target | Bit fields, sequences, alternatives, repetition and bounded regions | Shared octets, IE framing, M/C/O, directional constraints and receive error handling |
| PFCP · next cross-check | Length bounds, nested scopes and termination of repetitions under the same premises | Derive requirements independently from TS 29.244. Check that grouped IE lengths cover complete encodings of embedded IEs, that repetition and conditions for same-type IEs use the correct scope, and that exit restores the parent scope. |
| NGAP · later extension | General properties of ASN.1 abstract values, alternatives, lists and bounded reads and writes | Derive requirements from TS 38.413 for ASN.1 definitions and X.691 for aligned PER (APER). Prove constraint-dependent widths, length handling, alignment, extension bits and the mappings that select open types by procedure code or IE identifier. |

For example, PFCP grouped IE lengths count octets. When PER encodes a SEQUENCE OF element count, that count cannot be treated as a byte length. The former requires the children to fill the declared region exactly. The latter requires the specified number of elements to be decoded while respecting the parent bound at each step.

**PFCP · Check information preservation through multiplicity.** Suppose a group permits two IEs of the same type and the receiver must retain both. An implementation that skips the second may still get the length and cursor right and terminate safely. Derive the multiplicity requirement independently for this level. Preserve both instances in the mapping and compare positions when order matters. Check each parent group separately to prevent merging across scopes.

**NGAP · Check translation with an extension marker.** Check constraints, extension markers and identifier-to-open-type bindings against the standard ASN.1 modules and information object sets. Independently determine observable bit order and boundaries using APER. If one converter drops an extension marker on both paths, agreement cannot pass a check against the original definition. Cover root values, extension values and the prescribed handling of unknown extensions where applicable.

**Reuse criterion.** If only instances or parameters change, independently check the protocol mapping, arguments and theorem premises, then reuse established generic properties. For new encoding behavior, define and prove it at the encoding-rule layer first. Recheck affected compositions, compilation, Rust paths and interfaces. Extend the common contract only when its semantics cannot express the requirement, then recheck existing protocols.

## 5. Semantic Contracts issues for later reconciliation

**Record only. Reconcile after the proof method is approved.** These issues concern the relationship between the existing contract and this proposal. No contract definition has changed.

| Location | Current wording and risk | Decision after approval |
|---|---|---|
| §2.2, §5, §16.5 | `MeaningSource`, `EncSpec` and `DecSpec` depend on source declarations. `WireAdmissible` and `WireValueAdmissible` derive from source relations. Using them to define mandatory protocol inputs could exclude counterexamples to an incorrect declaration. | Separate the protocol and source contract domains. Specify their correspondence, independent basis and required coverage directions. |
| §5.1, §16.3–§16.4 | §16.3 requires a corresponding execution for every `PlanEnc` outcome with sufficient budget. This exceeds the requirement to choose any one legal encoding. §16.4 separately requires equivalent source and plan send and receive relations. | Decide whether the abstract executor represents all permitted choices, where deterministic selection occurs and which choices the API must preserve. Implementation refinement cannot replace compiler equivalence. |

This draft reviews the method only. Machine-checked proofs and protocol extensions are future objectives.
