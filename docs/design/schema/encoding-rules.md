# Encoding rules

Define protocol-neutral contracts for selectors, counts, lengths, boundaries and conditions. Abstract types are defined in [Type System](type-system.md), and mathematical meaning is owned by [Semantic Contracts](semantic-contracts.md). Protocol-specific examples and source mappings live in [NAS Profile](nas-profile.md). Original section identifiers are retained temporarily.

## 5. Choice and Selector

Choice describes mutually exclusive value structures. Selector supplies the wire evidence for branch selection. Define them independently. Standard Protobuf oneof expresses object exclusivity but does not generate a wire selector automatically.

A protocol Profile may derive Choice selection from a discriminator contained in the bounded value. The discriminator's source, bit range, branch mapping, unknown-value policy and consumption ownership are profile-specific; see [NAS Profile](nas-profile.md) for one worked instance.

```proto
message ChoiceValue {
  oneof value {
    BranchA branch_a = 1;
    BranchB branch_b = 2;
  }
}
```

```mermaid
flowchart TD
  A["Bounded value region"] --> B["Read declared discriminator"]
  B --> C{"Discriminator"}
  C -->|1| D["Branch A"]
  C -->|2| E["Branch B"]
  C -->|3| F["Profile-defined branch"]
  C -->|Other| G["Profile-defined handling"]
  D --> H["Check branch boundary"]
  E --> H
  F --> H
  classDef val fill:#d1fae5,stroke:#0d9488,color:#064e3b
  class D,E,F val
```

| Contract | Requirement |
|---|---|
| Selector | Low three bits of local first octet; remain within parent boundary |
| Decode | Safely inspect selector; execute only the selected branch |
| Encode | Derive selector from oneof branch; agree with internal branch fields |
| Shared octet | Inspection does not consume; branch layout consumes exactly once |
| Unknown type | Explicit protocol profile handling; never guess structure |
| Boundary | Branch stays within parent; check remainder as declared |

The oneof above illustrates standard Protobuf object structure only. Typed Selector option spelling is not frozen. Field numbers 1/2/3 must not be interpreted as wire selector values. Missing first octet, selector/object disagreement and branch overrun are candidate negative cases. Compilation and tests have not been executed.

## 6. SequenceOf, Count, Length and Boundary

SequenceOf describes an ordered collection of elements of the same type. Count limits element cardinality, Length limits encoded size, and Boundary limits accessible regions. Element counts and octet counts are not interchangeable. Protobuf repeated describes an object collection, not an automatic wire count or length.

In a nested repeated structure, an outer boundary may bound the list while each element has a local length. A selector or operation field may affect the element layout and trailer applicability. The Profile must define the exact nesting and each boundary independently.

```mermaid
flowchart TD
 A["Parent boundary"] --> B["Repeat elements until parent end"]
 B --> C["Element identifier"]
 C --> D["Element length"]
 D --> E["Bounded rule body"]
 E --> F["Element header and count"]
 F --> G["Selected child layout"]
 G --> H["Conditional trailer"]
 H --> I["Check exact rule end"]
 I --> B
 classDef bound fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class A,E,I bound
```

```proto
message BoundedCollection {
  repeated Element elements = 1;
}
message Element {
  uint32 identifier = 1;
  ElementBody body = 2;
}
message ElementBody {
  uint32 discriminator = 1;
  repeated Child children = 2;
  optional uint32 trailer = 3;
}
```

This excerpt describes candidate object structure only. The Profile must provide the element-length source, count width and unit, discriminator layout, trailer policy and exact region; those source-specific parameters are not inferred here. Do not use this excerpt directly for encoding or decoding.

| Contract | Requirement |
|---|---|
| Outer repetition | Each rule makes strict progress; stop at IE end |
| Rule length | Two-octet length bounds the body, excluding rule ID and length field |
| Filter Count | Four-bit count; operation determines element shape and legal cardinality |
| Trailer | Determine from operation and local boundary, never scan to guess |
| Encode | Derived count and length must be representable and agree with object |
| Decode | Child cannot exceed parent; consume exactly or apply explicit remainder policy |

Negative cases: rule length exceeds parent, insufficient elements for count, repetition without progress, derived length overflow. Protocol-specific trailer cases remain a Profile decision and must be grounded in normative source evidence. Tests have not been executed.

## 7. Condition and Constraint

Condition defines a declared predicate relation. Constraint limits values, lengths, counts or field relations. Only a wire-layout condition controls execution of a field layout. M/C/O are protocol classifications, not predicates.

| Rule | Contract |
|---|---|
| Wire Condition | Resolve before target; dependencies must be available |
| Presence Requirement | Declare necessity, prohibition or equivalence |
| Constraint | Check domains and relations without implicit cursor movement |
| Semantic-only | Preserve procedure applicability metadata without external Context |

In a protocol-specific address structure, a flag may control whether a bounded address field is present. The Profile must specify address width and direction restrictions independently; see [NAS Profile](nas-profile.md) for the SI6LLA audit example.

```mermaid
flowchart TD
 A[Read declared condition input] --> B{Predicate}
 B -->|true| C[Read bounded optional field]
 B -->|false| D[No field in this branch]
 C --> E[Check profile constraints]
 D --> E
```

The generic condition contract distinguishes wire presence, protocol requirement and higher-level applicability. A concrete Profile must define predicate evidence, scope, available facts and branch layout. A requirement when the predicate is true does not imply prohibition when false. Unknown is not false. Repeated instances have independent scope. No compilation or tests were performed.
