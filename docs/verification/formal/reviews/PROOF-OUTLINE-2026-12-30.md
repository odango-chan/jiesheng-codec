# How to establish correctness for Jiesheng Codec

**Method proposed for review**　For the supported protocol editions, encoding rules and platforms, establish two properties of `load`, `decode` and `encode` in the installed Python package. **Every outcome complies with the protocol and API contracts. Given sufficient budget, every required behavior is delivered.** Prove sending and receiving separately. Limit round-trip claims to compatible domains.

## 1. How do we check for missing protocol requirements?

**Derive requirements from the protocol before checking the Schema.** An inventory derived from the Schema cannot reveal an entirely omitted rule.

For NAS, start from TS 24.501 (messages, IEs and directional behavior) and TS 24.007 (general L3 encoding rules). Fix the editions and the responsibilities of the public Codec.

- **Clause coverage.** Review applicability section by section in both root standards. Include table notes, exceptions, annexes and procedural clauses affecting encoding or decoding. Record the direction, conditions and expected behavior of each applicable requirement. Justify exclusions. For delegated behavior, identify the boundary and the obligations retained by the Codec.
- **Reference closure.** Follow internal and cross-standard references from applicable clauses, resolving the target edition and conditions of use. For example, a rule for IEIs may have different exceptions at message level and inside a container. Preserve cycles in the reference graph and expand only new clauses or conditions until no new items emerge.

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

If **one Schema satisfies all requirements and their combinations for every applicable input**, that Schema conforms. Its existence also establishes expressive completeness for that scope. A failed candidate rules out only that candidate.

## 3. How does the argument reach the public API?

The arrows show logical dependencies. The work can proceed in parallel.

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

- **Loading and compilation**　Every valid supported Schema must load. Reject contradictions and unsupported required rules as specified. Preserve meaning and required metadata from source through the intermediate representation to the optimized ProfilePlan.
- **Rust implementation**　Match loading and execution steps to abstract rules. Prove correct reads, writes, budget charges, error handling and safe termination on every path. On failure, including budget exhaustion, check the first error, offset and budget consumed. Publish no partial result.
- **Python delivery**　Verify that PyO3 conversions preserve values, presence, selected branches and exception meaning in both directions. Check wheel provenance per platform and verify the public API after installation.

With matching versions, input domains, delegation assumptions and per-call budgets, trace each outcome back to its justification and each required behavior forward to delivery. PFCP and NGAP may reuse composition proofs under the same premises. Each needs independent coverage review and proofs for additional rules.
