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
 A["Bound the IE value"] --> B{"At IE end?"}
 B -->|Yes| K["Check outer size and finish"]
 B -->|No| C["Read rule ID · 1 octet"]
 C --> D["Read rule length · 2 octets"]
 D --> E["Check and bind rule end"]
 E --> F["Read operation, DQR and count once"]
 F --> G["Check operation and count interval"]
 G --> J["Consume exactly n selected items"]
 J --> H["Resolve suffix from local remainder"]
 H --> I["Require exact rule end"]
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
  oneof filter_list {
    PacketFilterList full = 3;
    PacketFilterIdentifiers identifiers = 6;
  }
  optional uint32 precedence = 4;
  optional uint32 qfi = 5;
  optional bool segregation = 7;
}
```

The excerpt shows object shape. Field numbers are illustrative. A selected message wrapper can hold an empty repeated field. An unset oneof carries no list. Operation and direction constrain these alternatives. P and the QFI octet are separate presence decisions. Segregation and QFI share one octet. COUNT and rule length are derived on send. The option syntax and adapter handling of implicit scalars remain open.

| Contract | Requirement |
|---|---|
| Outer repetition | Each rule makes strict progress; stop at IE end |
| Rule length | Two-octet length bounds the body, excluding rule ID and length field |
| Filter Count | Four-bit count; operation determines element shape and legal cardinality |
| Trailer | Determine from operation and local boundary, never scan to guess |
| Encode | Derive the actual count and length. Check representability and every present assertion under [§6.3](#derived-input). |
| Decode | Child cannot exceed parent; consume exactly or apply explicit remainder policy |

Check count underflow, incomplete children, a length beyond the rule, a sibling consumed as a filter, and send overflow. For the source discrepancy on modification suffixes see [NAS-R04](../../validation/nas/nas-schema-mapping.md#qos-cases).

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

<a id="count-authoring"></a>

### 6.2 RV-05 · Count selected by a prior fact · PROPOSED

An author declares a count field, a selector and a finite set of cases. Each case supplies a source for Encode, an interval for both directions, an item layout and a continuation. This is illustrative notation for [§4.7.2](semantic-contracts.md#count-domain). It adds no Protobuf option.

```text
COUNT n WIDTH 4 RANGE 0..15 BY Fact(self.op)
  CASE Add     => SIZE(full),        RANGE 1..15, ITEM Full
  CASE Replace => SIZE(full),        RANGE 0..15, ITEM Full
  CASE Remove  => SIZE(identifiers), RANGE 1..15, ITEM Identifier
  CASE Keep    => CONST 0,           RANGE 0..0,  NO LIST
THEN Suffix(op, remaining_in_parent)
```

Decode validates n before starting the selected list. Encode counts only the selected output items. The parent owns the suffix. In this example Replace with an empty full list and Keep have equal encoded counts but different branch obligations.

<a id="derived-input"></a>

### 6.3 NAS-R07 · Derivation and assertions · PROPOSED

The structural excerpt in §6 omits writable length and count slots. Bind these C1 outputs to C3 and C6. Select the outgoing branch from independent evidence. Derive its count from the selected constant or emitted sequence. Measure the selected representation including the declared suffix. Apply the origin, unit, inclusion and width checks of [§4.4](semantic-contracts.md#value-bridge). Reuse the same decisions for writing.

A missing assertion never removes an active wire field. A matching assertion never activates an absent one. Where Decode uses the received length to select a shape, Encode needs an independent inverse from the outgoing shape. Reject a cycle that uses the proposed length to choose what to measure. Preserve explicit non-derived length inputs under their own consistency checks.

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

<a id="match-authoring"></a>

### 7.1 Constraints on repeated values · NAS-R05 · PROPOSED

The current CHOICE and SEQUENCE OF declarations expose the items. A constraint must also name the owner of the comparison. The following notation illustrates a [bounded match count](semantic-contracts.md#match-count) inside a SEQUENCE exit check. It introduces no Protobuf field and writes no bits.

```text
ON EXIT Description WHEN role = Request
  U = CountWhere(self.parameters[*], case Up   AND Up.value   = 0, cap=1)
  D = CountWhere(self.parameters[*], case Down AND Down.value = 0, cap=1)
  REQUIRE NOT (U = 1 AND D = 1)

ON EXIT Collection
  B = CountWhere(self.descriptions[*].parameters[*], case Identity, cap=16)
  REQUIRE B <= 15
```

The first owner is one description, even if another has the same identifier. The second owner is the enclosing collection. Bind the projection to outgoing items for Encode and effective items for Decode. Apply the declared failure policy for each operation. Omitted fields do not supply default values. A cap of 1 expresses existence. A cap of 16 distinguishes 15 from excess but cannot report an exact larger total.

The check observes completed values and cannot set a wire COUNT, extend a list, select a branch or read previous calls. See [Load](compilation-design.md#ld-m) and [the NAS binding and counterexamples](../../validation/nas/nas-schema-mapping.md#flow-cases).
