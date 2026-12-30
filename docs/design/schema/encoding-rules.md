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
| Encode | Derive selector from oneof branch; agree with internal branch fields |
| Shared octet | Inspection does not consume; branch layout consumes exactly once |
| Unknown type | Explicit protocol profile handling; never guess structure |
| Boundary | Branch stays within parent; check remainder as declared |

The oneof above illustrates standard Protobuf object structure only. Typed Selector option spelling is not frozen. Field numbers 1/2/3 must not be interpreted as wire selector values. Missing first octet, selector/object disagreement and branch overrun are candidate negative cases. Compilation and tests have not been executed.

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

## 8. Directional framing of two ordered lists (PROPOSED)

Assume one trusted parent end and disjoint key classes. A unit has a key, length and value. Resolve the direction at the use site. Determine membership before selecting the length width. Accept a transition to the second list only on positive membership evidence. Reject a known first-list key after that transition. For an unclassified key, require a common bounded frame across all remaining interpretations. When the profile permits skipping, keep the raw span and leave the phase unchanged. Otherwise stop without committing a partial unit.

A one-octet length may belong to either list. A zero-length value still consumes its header. For example, a unit of the second list with an empty value followed by a first-list key violates order even when both use the same width. Charge each header and value once. Keep local phase and cursor changes tentative until both extent and disposition are known. See [semantic contracts](semantic-contracts.md).

## 9. Recovery scope after dispatch (PROPOSED)

After §8 has located a unit, consult the rule for the selected type and direction. Distinguish four actions. Keep a valid value. Keep an indicator while ignoring its contents. Discard a bounded embedded message. Omit the enclosing optional occurrence on an applicable syntax fault. Each action needs separate evidence. An unsupported key with a defined skip rule differs from a supported key carrying malformed data.

For an ignored embedded message, continue with the next unit in the same list. Check that unit independently. A malformed successor can invalidate the pending enclosing value. A length extending beyond the parent cannot borrow from the next occurrence. See [error selection](semantic-contracts.md) and the [two-fault examples](../../validation/nas/nas-schema-mapping.md#p-q-audit).

## 10. Nested recovery boundaries (PROPOSED)

Assume the current use has an independently verified outer end. Record its physical presence and ordinal before projection. An invalid but bounded optional child can be skipped to its own end under an applicable rule. If the final fragment cannot form a child, only an explicit suffix rule permits consuming the remainder to the trusted enclosing end. Do not scan forward for a plausible tag. A missing outer end, exhausted budget or missing implementation cannot use this permission.

Re-enter the enclosing namespace on exit. Apply occurrence limits to the physical sequence if the profile requires the first occurrence. A malformed first occurrence then uses its slot. A subsequent duplicate cannot silently repair it. Keep a physically present container whose projected list is empty distinguishable from a missing container. Revalidate the send domain separately. See [reception](semantic-contracts.md#ordered-reception).

<a id="length-measurement"></a>
### Measuring a bounded value (S, proposed)

A length field measures a specified region in a specified unit. Resolve its width from the selected form or a disjoint selector rule before reading it. For a direct unsigned octet count of b bits, capacity is 2^b − 1. In the NAS mapping, LV and TLV use 8 bits. LV-E and TLV-E use 16 bits. Zero counts zero octets. V and TV have no such field. These limits do not specify a tag or the length of the whole IE.

Let R be verified remaining octets before the child header. Let H be its actual header cost and S the minimum disjoint suffix still owed. Check H ≤ R and S ≤ R − H first. The content bound is the minimum of the applicable [domain](type-system.md#length-domain), occurrence limit, direct capacity and R − H − S. A negative residual is infeasible even for an empty child. A suffix bound constrains feasible complete encodings. It does not move a receive error ahead of the prescribed read order.

For a named measurement use the named span. For a following measurement use the selected region after the length. Include the length itself only under an explicit rule. Apply constant cases before deriving a count. Check offsets, divisibility and representability before conversion. Resolve packed spans in bits before octet alignment. Check that the selected child consumes exactly its owned span or uses an authorized recovery. Never borrow a sibling. On Encode reject an out-of-range measure before narrowing. On Decode keep the actual declared extent for diagnostics. An exhausted resource budget has its own error.

<a id="joint-region"></a>
### Lists sharing a region (T, proposed)

For a selected branch let R be its capacity in octets. Reserve the fixed fields and all active determinants once. For each list i let kᵢ count elements and mᵢ be a guaranteed charge per element in these units. Their total minimum charge Σ kᵢmᵢ must fit the residual. An inactive list owes neither its optional counter nor any items. A zero minimum cannot justify division. Prove progress separately or require a finite count. A reserved code mapped to a count uses the mapped count for consumption.

On send enforce the selected count, element syntax and actual total before publishing. On receive use the declared end. A rule to retain the first k items and skip the rest applies only after k complete items, within that independently bounded region. A malformed kth item still needs its own disposition. Never infer that policy for a different role with the same send limit. Keep skipped bytes and resource charges according to the selected evidence contract.

<a id="wire-count-u"></a>
### Counts before and after recovery (U1, proposed)

Given a checked end and a selected row, separate raw count code, logical count, complete wire items and retained values. Decode the code with the selected mapping. Where an unused code maps to the maximum, encoding emits the canonical code. A count of segments need not equal the sum of their contributions. Never spend a shared parent budget twice.

Use a local cursor until an optional item is complete. If its child is absent at a permitted boundary, read no discriminator or count. A partial child cannot select absence. Apply a prefix rule only to its named owner. On an instruction to ignore a complete IE, discard staged children and resume at its checked end. Preserve any required evidence and all work charges. A missing end precludes this recovery. A sender checks the complete input before publishing any bytes. Eight short items followed by a ninth can fit the same length envelope as eight long items. A byte limit cannot enforce a quota.
