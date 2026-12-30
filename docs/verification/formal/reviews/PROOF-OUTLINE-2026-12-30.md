# How to establish correctness for Jiesheng Codec

**Method proposed for review**　For the supported protocol editions, encoding rules and platforms, establish two properties of `load`, `decode` and `encode` in the installed Python package. **Every outcome complies with the protocol and API contracts. Given sufficient budget, every required behavior is delivered.** Prove sending and receiving separately. Limit round-trip claims to compatible domains.

## 1. How do we check for missing protocol requirements?

**Derive requirements from the protocol before checking the Schema.** An inventory derived from the Schema cannot reveal an entirely omitted rule.

For NAS, start from TS 24.501 (messages, IEs and directional behavior) and TS 24.007 (general L3 encoding rules). Fix the editions and the responsibilities of the public Codec.

- **Clause coverage.** Review applicability section by section in both root standards. Include table notes, exceptions, annexes and procedural clauses affecting encoding or decoding. Record the direction, conditions and expected behavior of each applicable requirement. Justify exclusions. For delegated behavior, identify the boundary and the obligations retained by the Codec.
- **Reference closure.** Follow internal and cross-standard references from applicable clauses, resolving the target edition and conditions of use. Preserve cycles in the reference graph and expand only new clauses or conditions until no new items emerge.

Cross-check structure and behavior. Enumerate finite categories explicitly defined by the standards. Check inferred categories against the clauses individually. Keep unclassified requirements open.

| NAS dimension | Typical checks |
|---|---|
| Message organization and IE framing | Header, M/C/O, IEI, T, V, TV, LV, TLV, LV-E, TLV-E and their legal type combinations |
| Values and composition | Bit fields, shared octets, enumerations, octet strings, sequences, alternatives, repetition and nesting |
| Boundaries and dependencies | Fixed sizes, length prefixes, counts, parent endpoints, selectors, presence conditions and cross-field constraints |
| Receive behavior | Acceptance, rejection, ignoring or local recovery for unknown or duplicate IEs, invalid lengths and reserved values |

**Reference closure establishes only that the tracing rules yield no new items.** Trace clauses to requirements to find omissions, and requirements back to clauses to verify their basis. Claim complete extraction within scope only after resolving all material open issues and independently reviewing the scope, interpretation and reasons for exclusion.

## 2. How do we establish that the language can express these requirements?

First prove correct values, bit order and bounds for primitive fields. Assume each component meets its contract. Show that SEQUENCE elements hand off correctly, CHOICE has enough information at the decision point, SEQUENCE OF strictly decreases the remaining count or space and stops at the right boundary, and nested structures stay in bounds. This reasoning from fields to complete messages is **structural induction**.

Structural induction explains how existing constructs compose. Also locate the declarations for each protocol requirement, verify the premises at every occurrence and check for erroneous acceptance, rejection or transmission. If a rule appears only in the Schema, check its protocol or API basis before admitting it as a requirement.

If **one Schema satisfies all requirements and their combinations for every applicable input**, that Schema conforms. Its existence also establishes expressive completeness for that scope. A failed candidate rules out only that candidate. PFCP and NGAP can reuse proofs under the same premises. Each protocol still needs its own coverage review.

## 3. Which claims need human review, machine-checked proof or engineering validation?

The arrows show logical dependencies. Machine-checked proofs are future objectives. Only the method is under review.

```mermaid
flowchart TD
    P["Root standards and scope"] -->|Clause coverage and reference closure| R["Reviewed requirements"]
    R -->|Check each requirement| S["Actual Schema conforms"]
    C["Primitive and composition proofs"] --> S
    S -->|Concrete solution| L["Language covers the scope"]
    S -->|Compilation preserves meaning| D["Execution plan conforms"]
    D -->|Execution follows the plan| E["Rust behavior conforms"]
    E -->|Interface preserves behavior| F["Python package conforms"]
```

| Evidence | Claim and limits |
|---|---|
| Independent human review | Confirm scope, editions, interpretation, exceptions, exclusions and reasons for delegation. Check that the formal rules faithfully capture the standard. |
| Automated checks | Check reference closure, bidirectional mappings, gaps and conflicts. Passing every check on an inventory cannot by itself rule out clauses omitted from it. |
| Machine-checked proof · Model | Prove primitive and composition properties for all applicable inputs. Verify that the actual Schema meets the premises. Prove that sending, receiving, rejection and recovery meet the formalized requirements. |
| Machine-checked proof · Compilation | Prove the acceptance and rejection conditions for loading. Preserve meaning and required metadata from source through the intermediate representation to the optimized ProfilePlan. |
| Machine-checked proof · Rust | Separately prove that the pinned loading and execution code follows the model, terminates safely, charges the budget correctly, reports the correct first error and offset and commits no partial result on failure or exhaustion. |
| Engineering validation · Python delivery | Review and test values, presence, selected branches, exceptions and lifetimes in both directions between Python and Rust via PyO3. Verify wheel provenance per platform and exercise the public API after installation. |

For example, reviewers determine from the standard whether to ignore a malformed IE locally or reject the whole message. A machine-checked proof must establish that disposition for every input satisfying the premises. Installation tests cover only the cases exercised.

**What can wait?** Proof of the Go reference implementation and other language versions outside the delivery scope can wait. Code-level proofs of the Python wrapper and PyO3 binding can wait if they only convert interface data. Their interface behavior still needs validation. Any logic affecting protocol decisions belongs in the core proof scope. Toolchain, runtime and external delegate internals can remain outside the proof if trust assumptions are explicit and versions and boundary behavior are checked.

Combine claims only when versions, input domains, delegation assumptions and per-call budgets match. **A machine-checked proof of Rust does not automatically cover a Python package supported only by review and tests.**
