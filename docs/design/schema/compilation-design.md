# Compilation and loading design

[Current obligations](../../verification/formal/traceability/TRACEABILITY.md#assurance-map) · A5-COMMON-001 · A5-COMMON-002 · A5-COMMON-003 · A5-COMMON-004 · A5-COMMON-005 · A6-COMMON-001 · A6-COMMON-002 · A6-COMMON-003 · A6-COMMON-004 · A6-COMMON-005

This document organizes how Schema declarations become executable descriptions: parsing, static checks, Descriptor construction, Load, and error ownership. This is a migration draft, not a frozen implementation contract.


## 8. Placement replacement design and audit boundary

Placement is a legacy Schema mechanism for layouts of logically non-contiguous fields, not an independent protocol value type. The candidate language favors explicit wire order, local boundaries and conditions. Object order may differ from wire order, but mapping must be explicit and unique.

| Legacy responsibility | Candidate expression |
|---|---|
| Fixed field position | Sequence and explicit width |
| Trailer after variable block | Sequence, Length, Boundary |
| Operation-selected block | Choice, Selector |
| Conditional trailer | Wire Condition and Presence Requirement |
| Shared octet | Contiguous bit fields and unique consumption |

The previous audit recorded 10 Placement rules, 24 segments and 27 target fields. Inventory does not establish complete replacement. Map each legacy layout to its candidate layout and retain unresolved QoS trailer and Extended LADN questions.

![Placement replacement structure](../../assets/protocols/nas/placement-replacement.svg)

```mermaid
flowchart LR
 A[Legacy Placement] --> B[Explicit wire sequence]
 B --> C[Bounded variable block]
 C --> D[Conditional trailer]
 D --> E[Exact local end]
 classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class B,C,D,E wire
```

### 8.1 Replacement acceptance contract

For each supported legacy layout, compare independent protocol evidence, legacy and candidate field mappings, bit order, lengths, predicates and error boundaries. Check expected Encode bytes and Decode fields independently; round-trip agreement is insufficient. Historical synthetic checks are not production Codec tests. Do not mark incomplete mappings as passed.

### 8.2 Review entry

Seven topics now have candidate design descriptions, but option declarations, compilable examples, the full expressiveness audit and whole-design consistency review remain incomplete. Do not freeze syntax, remove legacy Placement execution paths or start production implementation. See the [NAS mapping ledger](../../validation/nas/nas-schema-mapping.md) and [Issue #25](https://github.com/odango-chan/jiesheng-codec/issues/25).

**Part II: Descriptor, Load and acceptance contracts**

## 9. Source inputs

The initial source format is:
- Protobuf FileDescriptorSet for structured message/value definitions;
- versioned typed custom options for wire-specific metadata;
- protocol registry/descriptor metadata required to identify messages and rules;
- explicit protocol profile and contract version.

Protobuf field numbers are not protocol bit offsets or IE identifiers unless a protocol contract explicitly says so. Protobuf serialization is not NAS/PFCP wire encoding.

The frontend must preserve field identity/path, scalar/message/enum type, numeric constraints, explicit presence, optionality, repeated cardinality, oneof membership, meaningful declaration/layout order, custom options, and provenance (source file, message, field, rule ID, contract version, protocol clause).

If the descriptor API cannot expose a required custom option without loss, Load fails or the frontend is extended. It must not silently ignore the option.

Use [artifact correspondence](semantic-contracts.md#artifact-bridge) to distinguish generation loss from extraction failure. When two sources produce the same legal artifact, the loader can check only that artifact. Verify [rejection and no publication](semantic-contracts.md#load-totality) for all detectable errors.

<a id="choice-preservation"></a>
### 9.1 Preserving choices during Load

Check each step under [Semantic Contracts §16.4](semantic-contracts.md#compilation-equivalence). A5 verifies that actual extraction distinguishes absence, defaults and explicit choices. A6 traces each legal outcome from source to IR, IR to plan and across optimization. Check for extra results in reverse. A precomputed preferred encoding needs independent evidence for representation of the original relation and agreement of the precomputation with the specified policy. Keeping only the preference with no way to recover full meaning loses declaration information.

Check error precedence, recovery and commit boundaries under identical bindings and budgets. Changing the observable first denied action breaks equivalence even if ample budgets yield equal bytes. See [§16.3](semantic-contracts.md#execution-adequacy) for execution obligations.
