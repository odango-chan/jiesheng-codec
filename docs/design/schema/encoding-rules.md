# Encoding rules

Define encoding contracts for selectors, counts, lengths, boundaries and conditions. Abstract types are defined in [Type system](type-system.md). NAS examples remain as design evidence, not dependencies of the generic rules. Original section identifiers are retained temporarily.

## 5. Choice and Selector

Choice describes mutually exclusive value structures. Selector supplies the wire evidence for branch selection. Define them independently. Standard Protobuf oneof expresses object exclusivity but does not generate a wire selector automatically.

For 5GS Mobile Identity, the low three bits of the first value octet identify the identity type. SUCI (1), 5G-GUTI (2) and IMEI (3) have distinct structures. The following illustrates three branches, not the complete identity-type set.

```proto
message MobileIdentityExcerpt {
  oneof identity {
    Suci suci = 1;
    FiveGGuti guti = 2;
    Imei imei = 3;
  }
}
```

```mermaid
flowchart TD
  A["Bounded Mobile Identity V"] --> B["Inspect low 3 bits of first octet"]
  B --> C{"Identity type"}
  C -->|1| D["SUCI"]
  C -->|2| E["5G-GUTI"]
  C -->|3| F["IMEI"]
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
| Encode | Check a supplied key or derive a unique or canonical key from the branch under fixed bindings |
| Shared octet | In this layout the parent probes and the branch consumes once. See §5.1 for parent ownership. |
| Unknown type | Explicit protocol profile handling; never guess structure |
| Boundary | Branch stays within parent; check remainder as declared |

The oneof above illustrates standard Protobuf object structure only. Typed Selector option spelling is not frozen. Field numbers 1/2/3 must not be interpreted as wire selector values. Missing first octet, selector/object disagreement and branch overrun are candidate negative cases. Compilation and tests have not been executed.

<a id="selector-authoring"></a>

### 5.1 RV-06 · Declaring a selector and its dependent framing

A field occurrence binds constants. Its type declares the remaining key sources. Each CASE determines both the framing and the oneof alternative. These two independent examples use schematic notation. They add no Protobuf options. All widths are bits.

```text
Head = parent.take(8)
CHOICE Unique KEY (Head & F0) >> 4
  CASE A => NoLength, Small(value = Head & 0F)
  MISS   => Reject

Entry(direction) = SEQUENCE { id UInt16BE, body CHOICE }
CHOICE Unique KEY (StaticLoad(direction), Fact(self.id))
  CASE (Up,   0023) => Prefix(8, octets, value), Support
  CASE (Down, 0023) => Prefix(16 BE, octets, value), Rules
  MISS              => Reject
```

In Head, A3 advances eight bits and returns Small(3). Compose A0 and 03 once on send. In Entry, both operations use the containing field's direction. Read the ID once. Choose the row before reading L. Decode only the next L octets as body. Encode measures the chosen body and writes L in the same row's width. No row may inspect the still unframed body to choose its own prefix. See [key semantics](semantic-contracts.md#choice-key) and [Load checks](compilation-design.md#ld-s).

## 6. SequenceOf, Count, Length and Boundary

SequenceOf describes an ordered collection of elements of the same type. Count limits element cardinality, Length limits encoded size, and Boundary limits accessible regions. Element counts and octet counts are not interchangeable. Protobuf repeated describes an object collection, not an automatic wire count or length.

In NAS QoS Rules, the outer IE length bounds the rule list. Each QoS Rule has its own length. The operation code and Packet Filter Count share an octet. The operation code determines packet-filter structure and trailer applicability.

![QoS Rules nested wire layout](../../assets/protocols/nas/qos-rules-layout.svg)

```mermaid
flowchart TD
 A["QoS Rules IE value boundary"] --> B["Repeat rules until outer end"]
 B --> C["Rule identifier · 1 octet"]
 C --> D["Rule length · 2 octets"]
 D --> E["Bounded rule body"]
 E --> F["Operation · DQR · Filter count"]
 F --> G["Operation-selected packet filter layout"]
 G --> H["Conditional precedence / QFI trailer"]
 H --> I["Check exact rule end"]
 I --> B
 classDef bound fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class A,E,I bound
```

```proto
message QosRulesExcerpt {
  repeated QosRule rules = 1;
}
message QosRule {
  uint32 identifier = 1 [(BITS) = 8];
  QosRuleBody body = 2;
}
message QosRuleBody {
  uint32 operation = 1 [(BITS) = 3];
  bool dqr = 2 [(BITS) = 1];
  repeated PacketFilter filters = 3;
  optional uint32 precedence = 4;
  optional uint32 qfi = 5;
}
```

This excerpt describes candidate object structure only. Options for the derived wire rule length and four-bit Filter Count are not frozen; the QFI trailer octet also contains other bits not fully defined here. Do not use this excerpt directly for encoding or decoding.

| Contract | Requirement |
|---|---|
| Outer repetition | Each rule makes strict progress; stop at IE end |
| Rule length | Two-octet length bounds the body, excluding rule ID and length field |
| Filter Count | Four-bit count; operation determines element shape and legal cardinality |
| Trailer | Determine from operation and local boundary, never scan to guess |
| Encode | Derived count and length must be representable and agree with object |
| Decode | Child cannot exceed parent; consume exactly or apply explicit remainder policy |

Negative cases: rule length exceeds parent, insufficient elements for count, repetition without progress, derived length overflow. The disputed trailer cases for QoS modification remain open; this section does not prejudge them. Tests have not been executed.

### 6.1 NAS-R01 · Directional occurrence policy (proposed)

At a collection use site declare the send multiplicity and order separately from its receiver policy. A versioned Profile can supply the policy for a group of sites with the same framing and requirements. Bind by stable identity. A Protobuf `repeated` field alone supplies neither policy.

| Parameter | Required distinction |
|---|---|
| `send` | Allowed cardinality, primary key and output order |
| `receive` | Strict or First(N) per resolved slot, key namespace, alias map and order predicate |
| `events` | Ordered typed cases for unknown keys, order, excess, local syntax or explicit value discard. Include the framing source and the default failure. |
| `tail` | Strict or FinishTail with residual predicate and enclosing end reference |
| `observations` | Required reasons, retention and physical or effective order for checks |

Example in design notation only. A bounded tagged sequence has a singleton slot B.

```text
B.send    = { min = 0, max = 1, key = primary }
B.receive = { limit = First(1), excess = Skip, syntax = SkipIfBounded }
scope.tail = Strict
```

Two complete spans can yield one value. An unbounded second span still fails. First(N) never raises an implementation budget or a send limit. See [§4.7.1](semantic-contracts.md#receive-policy) and [LD-R](compilation-design.md#ld-r). No new option number or source snapshot change is implied.

## 7. Condition and Constraint

Condition defines a declared predicate relation. Constraint limits values, lengths, counts or field relations. Only a wire-layout condition controls execution of a field layout. M/C/O are protocol classifications, not predicates.

| Rule | Contract |
|---|---|
| Wire Condition | Resolve before target; dependencies must be available |
| Presence Requirement | Declare necessity, prohibition or equivalence |
| Constraint | Check domains and relations without implicit cursor movement |
| Semantic-only | Preserve procedure applicability metadata without external Context |

In PDU Address, SI6LLA indicates whether the IPv6 link-local address is present. The address is 16 octets. Direction applicability and wire presence are separate.

```mermaid
flowchart TD
 A[Read SI6LLA] --> B{Indicator}
 B -->|1| C[Read 16 octets within boundary]
 B -->|0| D[No address field]
 C --> E[Check structural constraints]
 D --> E
```

```proto
message PduAddressExcerpt {
  bool si6lla = 1 [(BITS) = 1];
  optional bytes ipv6_link_local_address = 2;
}
```

Candidate contract: indicator 1 is equivalent to address presence; do not apply equivalence automatically to other C fields. Necessity does not imply converse prohibition. Unknown is not false. Dependencies have explicit scope; repeated instances are independent. The excerpt shows object structure only, not complete layout or final options; no compilation or tests were performed.
