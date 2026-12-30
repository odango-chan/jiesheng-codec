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

## 2. How do we establish expressive completeness for a protocol?

### From human judgment to an independent mathematical specification

**Reuse the mathematical definitions in Semantic Contracts. Derive protocol constraints independently.** For the same input, distinguish what the standard permits and requires from what the declarations can produce.

| Layer | Reuse | Determine for this case |
|---|---|---|
| Common semantics | Definitions of structured values, byte strings, presence, consumption endpoints, retained information, errors and budgets | Observations and units relevant to the requirement |
| Protocol specification | The form of send and receive relations and rejection conditions | Direction, premises, required behavior and allowed outcomes for each clause |
| Schema semantics | Interpretation rules for fields, alternatives, repetition and nesting | Behavior derived from the actual declarations, checked against each protocol constraint |

Turn each decision into a conditional proposition linked to its source. For each applicable direction, identify the inputs triggering the rule, then constrain permitted outcomes and required behavior. Add only protocol-specific constraints. There is no need to duplicate NAS types or write a reference codec.

For example, the receive relation `DecSpec` already provides the input byte string `B`, structured value `X`, consumption endpoint `K` and retained information `R`. Both `DecSpec` and the send relation `EncSpec` take a source declaration parameter. Independently check any condition that depends on the declaration under review against the standard before accepting it as a protocol requirement. Record a semantic gap if existing definitions cannot distinguish cases for which the protocol requires different outcomes.

**Example · Ignoring an IE locally.** Suppose reviewers establish that the receiver must ignore an invalid value in a particular class of IE and continue parsing. This example illustrates how to translate that judgment.

| Element | Constraint |
|---|---|
| Premises | The only defect in message `B` is the IE value. The standard independently determines the IE’s end offset `e`. A valid IE follows immediately. The message ends at offset `b`. Offsets are in bytes and budget is sufficient. |
| Required behavior | Decoding must succeed. The invalid value has no effect. The next IE’s value in `X` must match the protocol interpretation starting at `e`, with final `K = b`. Check `R` against independently justified retention or reporting rules. |
| Counterexample and limit | Success that loses the next IE still violates the specification. A length exceeding the parent boundary falls outside the premises. Apply the boundary error rule separately. |

**Review yields checked constraints and their applicability conditions.** Reviewers check the premises and conclusion against the original clause and supply an input that triggers the rule. This guards against a claim that holds only because its premises never apply. Taking `e` directly from the Schema’s length calculation could reproduce the same error on both sides.

Fix direction and budget. Let $H(B)$ denote the premises above, $\mathcal{A}(B)$ the outcomes permitted by the standard, and $D_S(B)$ all possible outcomes derived from the actual declaration $S$, including failures. This local notation uses the contract’s existing successes and errors. The machine-checked proof must establish the following for all messages.

$$
\forall B,\quad H(B) \Rightarrow \varnothing \ne D_S(B) \subseteq \mathcal{A}(B).
$$

Here $\mathcal{A}(B)$ contains only successes satisfying the table. Nonemptiness prevents a declaration with no outcomes from passing. Inclusion rules out both wrongful rejection and a “success” that loses the next IE. If conflicting constraints make $\mathcal{A}(B)$ empty for a qualifying input, the proof also fails. Termination of concrete code requires a separate implementation proof.

### From one constraint to the whole protocol

First establish correct values, bit order and bounds for primitive fields. Assuming each component meets its contract, prove that SEQUENCE elements hand off correctly, CHOICE has enough information at the decision point, SEQUENCE OF terminates correctly and nested structures stay within bounds. This reasoning from fields to complete messages is **structural induction**.

Induction covers existing constructs. Check each protocol constraint against the actual declarations, verify composition premises at each occurrence and check joint consistency. Trace restrictions found only in the Schema to a protocol or API requirement to prevent the declarations from silently narrowing the valid input domain.

- **Is every outcome permitted?** Check consumption endpoints, retained information, rejection and recovery as well as successful values and bytes.
- **Does every obligation hold?** With sufficient budget, all inputs requiring success must succeed. Preserve mandatory rejection and local recovery. Where multiple encodings are permitted, select one according to the contract.

If **one well-formed Schema using only generic language constructs satisfies all constraints for every applicable input**, it conforms. That concrete expression also establishes expressive completeness for this scope. A failed Schema rules out only that formulation.

## 3. How does the argument reach the product?

The two paths share mathematical definitions. Expected behavior and actual declarations have independent sources.

```mermaid
flowchart TD
    P["Clauses and reviewed decisions"] -->|Derive constraints| R["Independent specification"]
    C["Semantic Contracts"] -->|Mathematical definitions| R
    C -->|Construct semantics| M["Meaning of declarations"]
    S["Actual Schema"] --> M
    R --> J["Check outcomes and obligations"]
    M --> J
    J --> L["Schema conforms and language suffices"]
    J -->|Compilation preserves meaning| D["ProfilePlan meets specification"]
    D -->|Code follows the model| E["Rust engine conforms"]
    E -->|Interface and artifact checks| F["Python delivery assurance"]
```

| Evidence | Responsibility and limits |
|---|---|
| Independent human review | Check that the scope, interpretation of clauses and mathematical constraints correspond faithfully. |
| Automated checks | Check references, bidirectional mappings, gaps and conflicts. An inventory alone cannot rule out missing source clauses. |
| Machine-checked proof | Establish generic construct properties and actual Schema conformance. Prove loading accepts or rejects as required and that translation through the intermediate representation to the optimized ProfilePlan preserves meaning and required metadata. Prove the abstract executor follows the plan. Separately prove the pinned Rust code follows the model, terminates safely, charges correctly, reports the correct first error and offset, and commits no partial results on failure or budget exhaustion. |
| Engineering validation | Review and test values, presence, branches, exceptions and lifetimes across Python and Rust via PyO3. Verify wheel provenance per platform and test after installation. |

Code-level proof of the Go reference implementation and conversion-only Python wrappers and PyO3 bindings can wait. Include any logic affecting protocol decisions in the core proof. Make trust assumptions for tools, runtimes and external delegates explicit and verify their boundaries.

Combine conclusions only if versions, input domains, delegation assumptions and per-call budgets match. **Machine-checked proofs of Rust do not extend automatically to a Python package supported only by review and tests.**

## 4. Extending the approach from NAS to PFCP and NGAP

**Standardize the representation of abstract values, boundaries, errors and budgets and use a common proof method. Establish scope, encoding rules and send and receive behavior independently for each protocol.** Reuse a theorem only when the operation’s meaning, units and premises match. Identical type names do not guarantee identical wire encoding.

| Protocol and role | Potential reuse | Independent checks or additional proofs |
|---|---|---|
| NAS · first target | Bit fields, sequences, alternatives, repetition and bounded regions | Shared octets, IE framing, M/C/O, directional constraints and receive error handling |
| PFCP · next cross-check | Length bounds, nested scopes and termination of repetitions under the same premises | Derive requirements independently from TS 29.244. Check that grouped IE lengths cover complete encodings of embedded IEs, that repetition and conditions for same-type IEs use the correct scope, and that exit restores the parent scope. |
| NGAP · later extension | General properties of ASN.1 abstract values, alternatives, lists and bounded reads and writes | Derive requirements from TS 38.413 for ASN.1 definitions and X.691 for aligned PER (APER). Prove constraint-dependent widths, length handling, alignment, extension bits and the mappings that select open types by procedure code or IE identifier. |

For example, PFCP grouped IE lengths count octets. When PER encodes a SEQUENCE OF element count, that count cannot be treated as a byte length. The former requires the children to fill the declared region exactly. The latter requires the specified number of elements to be decoded while respecting the parent bound at each step.

**Reuse criterion.** If only instances or parameters change, independently check the protocol mapping, arguments and theorem premises, then reuse established generic properties. For new encoding behavior, define and prove it at the encoding-rule layer first. Recheck affected compositions, compilation, Rust paths and interfaces. Extend the common contract only when its semantics cannot express the requirement, then recheck existing protocols.

This draft reviews the method only. Machine-checked proofs and protocol extensions are future objectives.
