# Encoding rules

Define encoding contracts for selectors, counts, lengths, boundaries and conditions. Abstract types are defined in [Type system](type-system.md). NAS examples remain as design evidence, not dependencies of the generic rules. Original section identifiers are retained temporarily.

## 5. CHOICE and Selector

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

The use site binds constants. The type declares the remaining key sources. Each value row determines both framing and the local alternative. The two fragments below illustrate the normalized plan, with widths in bits. For author declarations see [§5.2](#relation-binding).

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

<a id="relation-binding"></a>

### 5.2 Shared declaration for entry and alternative selection · PROPOSED

The [object set](language-design.md#object-sets) defines the rows. A use-site binding supplies an ordered key and identifies a target kind. An entry names a message layout. A member names an alternative of the bound `oneof`. The member descriptor supplies its type. Both use the same relation. A simple inline `CASE` is a single-key row. Do not give the same use site two sources of cases.

The option descriptor fixes the row schema in this subset. A set has a version-qualified name and a declared key signature. `selector` occurrences supply columns in signature order. Every row must have that exact signature. `entry` and `member` are mutually exclusive references resolved in the binding's namespace. The alternative can be selected by several keys. Bare names in the examples assume unique resolution. Reference names do not supply wire codes.

**Candidate Protobuf excerpts.** The examples assume repeated file options for object sets and a Profile-level dispatch binding. They show selected rows only. Names are resolved references. The option descriptors, remaining rows, region rules and policy declarations are outside these excerpts.

```protobuf
option (OBJECT_SET) = {
  name: "Plain5gmm"
  column { unsigned_bits: 8 }
  row { key: 0x56 entry: "AuthenticationRequest" }
  row { key: 0x58 entry: "AuthenticationReject" }
};
option (DISPATCH) = {
  object_set: "Plain5gmm"
  selector { field: "message_type" }
};

option (OBJECT_SET) = {
  name: "IdentityVariants"
  column { unsigned_bits: 3 }
  row { key: 2 member: "five_g_guti" }
  row { key: 3 member: "imei_or_imeisv" }
  row { key: 5 member: "imei_or_imeisv" }
};
message IdentityExcerpt {
  optional FiveGsMobileIdentityType type_of_identity = 1;
  oneof identity {
    option (CHOICE) = {
      object_set: "IdentityVariants"
      selector { field: "type_of_identity" }
    };
    FiveGsGutiIdentity five_g_guti = 12;
    ImeiOrImeisvIdentity imei_or_imeisv = 13;
  }
}
```

The first use assumes the plain 5GMM header has already been established. Its selector refers to the header owner. The entry continues after that header. Bind already-read fields into the result once. The second use refers to the current identity instance. The raw code is retained because the same member accepts 3 and 5. Code 0, when bound to an empty member, still selects that member.

For these use sites the declared signatures are one unsigned 8-bit code and one unsigned 3-bit code respectively. The ePCO signature below is direction followed by an unsigned 16-bit ID. A missing column cannot act as a wildcard. A typed zero is a real key. In the abbreviated examples no unlisted key is authorized by omission.

**Composite key.** The next excerpt binds the Additional list of ePCO. The first component is a typed constant from the containing message. The second is a field of this item. The row supplies the length form before the child is read. The two DL members below are required design targets missing from the pinned union.

```protobuf
option (OBJECT_SET) = {
  name: "AdditionalBodies"
  column { binding: MESSAGE_DIRECTION }
  column { unsigned_bits: 16 }
  row { direction: UL key: 0x0023 member: "qos_rules_two_octet_length_support" length_bits: 8 }
  row { direction: DL key: 0x0023 member: "qos_rules_value" length_bits: 16 }
  row { direction: UL key: 0x0024 member: "qos_flow_descriptions_two_octet_length_support" length_bits: 8 }
  row { direction: DL key: 0x0024 member: "qos_flow_descriptions_value" length_bits: 16 }
};
```

```protobuf
// Inside the value oneof of AdditionalParameter
option (CHOICE) = {
  object_set: "AdditionalBodies"
  selector { binding: MESSAGE_DIRECTION }
  selector { field: "container_identifier" }
};
```

Here `direction` and `key` are the two columns of the row key. The Profile fixes the list phase, big-endian order, octet unit and value-only coverage. Encode and Decode are independent of UL and DL. Neither operation accepts caller direction. Reject an unresolved static direction unless all admissible directions give the same complete decision. A new row cannot override a conflicting legacy width. See [Load](compilation-design.md#ld-table) and [cases](../../validation/nas/nas-schema-mapping.md#relation-cases).

## 6. SEQUENCE OF, COUNT, LENGTH and BOUNDARY

A `SEQUENCE OF` preserves order and multiplicity. `SIZE` restricts the number of values. `COUNT` supplies a repetition count where present. `LENGTH` measures a declared encoded extent. `BOUNDARY` limits access. A Protobuf `repeated` field supplies only the object collection. See [Language vocabulary](language-design.md#asn1-audit).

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

<a id="layout-recovery"></a>
### 6.4 Reconstructing a local schedule · PROPOSED

The source is an ordered type plus independently established encoding contracts. The old step list is a comparison oracle only. A successful reconstruction yields a candidate for [Load](compilation-design.md#ld-layout-recovery). These conditions are sufficient and deliberately conservative.

1. Walk declared positions. Keep field and instance identity. For ordinary mandatory positions generate FIELD. Resolve the child by its declared binding at this use site under [LD-CS](compilation-design.md#ld-child-scope). Keep an opaque delegate as a call with its own preconditions. End once at the declared boundary.
2. For a length action require independent width and measurement. Normalize a missing step width only from the bound scalar. A named target can supply the local link. A tail measurement needs proof of the exact span before it can delimit an individual field. Keep raw length reads separate from derived outputs.
3. For a repeated position require a unique earlier count scalar in the same instance, a reverse reference on the list, known unsigned width, equal active guards and matching domains. Read the wire count on Decode. Derive it from emitted occurrences on Encode. Retain operation overrides under §6.2, the [derivation contract](#derived-input) and LD-C.
4. Preserve the active region, suffix owner and failure location. For exhaustion require a unique end and progress. For marker termination retain width, finite marker set, match ownership and short-input policy. Look ahead only at item boundaries. A short prefix with remaining input cannot be treated as a successful match.

Compare tuples after resolving references. Keep signedness, units, padding, off-path effects, actual bounds, stable action IDs and diagnostics in the full contract. The [static audit](../../validation/nas/nas-schema-mapping.md#layout-count-audit) checks a projection. It does not certify these remaining effects.

<a id="child-extent"></a>
### 6.5 Choosing the child extent · PROPOSED

Bind the [child declaration](language-design.md#child-declaration) and its continuation together. The continuation is the remaining active work in this parent. Select the following policy for each direction and case.

| Evidence | Action | Rejection witness |
| --- | --- | --- |
| Fixed extent, counted items with established ends or guarded children with unique returns | Recurse in the current bound. Return the actual next position. Retain all nested checks. | A count with unknown individual item widths and no way to find the next item. |
| Independent length | The declared owner reads or emits the prefix once. Open the exact payload region after the prefix. Preserve the sibling suffix. | Re-reading an imported value length or using a parent limit instead of the child end. |
| Final remainder | Use the enclosing end only if every active continuation consumes zero bits in this region. Keep any required validation. | A conditional suffix becomes active on one selector row. |
| Grouped external value | Assign one span to the group. Member projections may visit its bits in declaration order without moving the parent again. | Charging or advancing once for every view of the same block. |

A count code can be a finite relation between wire code, logical cardinality and encoded occurrences. Declare each dimension and the inverse send domain. For compressed runs, preserve the logical count when the physical list alone cannot recover it. Do not lower a non-identity mapping to the default COUNT equality. Without a supported mapping keep that case outside inference. See [return semantics](semantic-contracts.md#child-return).

<a id="extent-rules"></a>
### 6.6 One declaration, independent checks · PROPOSED

Resolve the [binding](language-design.md#extent-binding) at the selected occurrence. Identify the prefix owner, measured span, list projection, element contract, stopping rule, remainder policy and continuation. Generate two schedules from the same declaration.

| Evidence | Decode | Encode |
| --- | --- | --- |
| Length only | Form a checked region. For exhaustion require a uniquely framed, progressing item on every iteration. | Measure the selected span in exact units. Check representability and any supplied assertion. |
| Count only | Resolve the physical target. Return after exactly that many framed items within the active bound. | Determine the physical target from emitted items. Validate the logical count and select the send code. |
| Both | Use count as the finite iteration measure and length as a hard limit. On a shared exact list span require both to agree at exit. | Derive each quantity independently. Reject inconsistent row, span or count. |
| Neither | Require fixed extent, certified inherited end or an explicit termination contract. | Require the same framing ownership and an unambiguous continuation. |

**Origin and extent.** The first measured bit can follow the whole shared header. The end of the length bits alone does not establish this origin. A named-field length excludes siblings unless explicitly included. With an outer length and an inner count, resume at the actual inner return. Enforce outer exactness only after the declared suffix. Explicitly absent prefixes have no read or write. Present zero consumes the prefix.

**Dependency order.** Decode reads available discriminators before selecting widths and obtaining bounds. A discriminator inside the body may refine a check after a safe region is established. Encode selects from value evidence before measuring. A derived scalar cannot be its own sole shape witness. Unknown widths, circular dependencies and competing ends go to [Load](compilation-design.md#ld-extent). Use [the joint invariant](semantic-contracts.md#extent-invariant) for progress and suffix preservation.

**Receive exceptions.** The table covers normal completion. A declared terminal rule may stop at a logical limit and skip to the certified owner end. A separate tail rule may ignore proven excess after a complete known body. Both must declare their trigger, scope, observable result and cost. Neither grants a retry after an arbitrary error.

<a id="tail-action"></a>
### 6.7 Conditional suffix and excess · PROPOSED

On Encode select the permitted presence pattern from values and context, measure every selected segment and check the owner length before writing. Emit no receive-only excess. On Decode stop the child independently, then use available selectors and the certified local remainder. A missing anchor contributes zero width. A selected zero-width field still binds a value. Never find an optional boundary by scanning for plausible bytes.

| Declared receive action | Result |
|---|---|
| Exact completion | Require equality at the local end. |
| Ignore local excess | Keep the complete known part. Record only the terminal residual and resume at this owner's end. |
| Discard framed occurrence | Export no value from that occurrence. Resume at its certified end under the [receive contract](semantic-contracts.md#receive-policy). |
| Stop at a logical limit | Retain the authorized projection and consume only to the designated enclosing end. |

A local excess policy gives no authority to discard a malformed required child, an interior hole or a sibling. An absent decision blocks that use at Load. A failed checked read follows the declared error path.

## 7. CONDITION and value constraints

Condition defines a declared predicate relation. Constraint limits values, lengths, counts or field relations. Only a wire-layout condition controls execution of a field layout. M/C/O are protocol classifications, not predicates.

| Rule | Contract |
|---|---|
| Wire Condition | Resolve before target; dependencies must be available |
| Presence Requirement | Declare necessity, prohibition or equivalence |
| Constraint | Check domains and relations without implicit cursor movement |
| Semantic-only | Preserve procedure applicability metadata without external Context |

<a id="presence-subtype"></a>

**PDU Address · RV-03 · PROPOSED.** For this reduced value, SI6LLA determines whether a 16-octet IPv6 link-local address is present. Assume a known flag and a use site where the relation applies. The X.680 view specifies the allowed combinations.

```asn1
AddressView ::= SEQUENCE {
    si6lla BOOLEAN,
    linkLocal OCTET STRING (SIZE (16)) OPTIONAL
}
ConsistentAddress ::= AddressView (
    WITH COMPONENTS { ..., si6lla (TRUE),  linkLocal PRESENT }
    UNION
    WITH COMPONENTS { ..., si6lla (FALSE), linkLocal ABSENT }
)
```

The following diagram shows the resulting wire decision. Check the flag before reading the address. A missing or unknown flag cannot select the absent case.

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
  optional bool si6lla = 1 [(BITS) = 1];
  optional bytes ipv6_link_local_address = 2 [(OCTET_STRING).SIZE.FIXED = 16];
}
```

The two `optional` fields preserve object evidence. Require the flag even when false. Only the address may be absent in the abstract value. On Encode, reject a missing flag, a contradictory presence or an invalid size. On Decode, a true flag with only 15 octets available fails the bounded read. A false flag consumes no address. Never infer the flag from the remaining bytes.

Bind the relationship once. If both directions of the equivalence hold and the flag is available first, Load may derive the layout guard and the value check from that binding. A one-way implication cannot justify this derivation. A separate direction restriction can still reject a locally consistent pair. These fragments omit the full NAS layout and the proposed component-option descriptor.

<a id="match-authoring"></a>

### 7.1 Declarative constraints on repeated values · NAS-R05 · PROPOSED

Use the [shared constraint model](language-design.md#declarative-constraints). These ASN.1 fragments describe a reduced view of validated parameters. The tags distinguish alternatives in this illustration only. The NAS parameter ID, length and value encoding remain unchanged.

#### 7.1.1 MFBR in one requested description · X.680 §§50, 51.3, 51.8

```asn1
Rate ::= SEQUENCE { unit INTEGER, magnitude INTEGER }
Parameter ::= CHOICE {
    up       [0] Rate,
    down     [1] Rate,
    identity [2] INTEGER,
    other    [3] OCTET STRING
}
Parameters ::= SEQUENCE OF Parameter

UpZero ::= Parameter (WITH COMPONENTS {
    ..., up (WITH COMPONENTS { ..., magnitude (0) }) PRESENT
})
DownZero ::= Parameter (WITH COMPONENTS {
    ..., down (WITH COMPONENTS { ..., magnitude (0) }) PRESENT
})

NoUpZero   ::= Parameters (WITH COMPONENT (ALL EXCEPT UpZero))
NoDownZero ::= Parameters (WITH COMPONENT (ALL EXCEPT DownZero))
RequestParameters ::= Parameters (NoUpZero UNION NoDownZero)
```

Bind `RequestParameters` to the parameter list of each applicable request description. Either the entire list has no zero uplink MFBR or the entire list has no zero downlink MFBR. A missing direction supplies no zero. A zero in each direction in the same list violates both alternatives, in either order. Moving `UNION` inside `WITH COMPONENT` would let each item choose a different alternative and admit the forbidden pair.

#### 7.1.2 EBI across descriptions of one IE · X.680 §51.5 and X.682 §9

```asn1
FlowDescription ::= SEQUENCE { parameters Parameters }
FlowDescriptions ::= SEQUENCE OF FlowDescription
EbiParameter ::= Parameter (WITH COMPONENTS { ..., identity PRESENT })
EbiOccurrences ::= SEQUENCE (SIZE (0..15)) OF EbiParameter

LimitedFlows ::= FlowDescriptions (CONSTRAINED BY {
    -- Project each identity parameter in this IE once, in order. --
    EbiOccurrences
})
```

`EbiOccurrences` is the type parameter. The project binds a logical sequence to it. From the current IE traverse `descriptions[*].parameters[*]` in order. Retain each `EbiParameter` occurrence with its path, including equal values. Check that sequence against the declared type. A `SIZE` on `FlowDescriptions` would count descriptions. No projected field is transmitted or needs to be allocated.

The following candidate Protobuf field illustrates the second binding. It uses the existing field names. The meaning of the projection is fixed by the option version. No option descriptor or fixture is changed here.

```proto
repeated QosFlowDescription qos_flow_descriptions = 1 [
  (SEQUENCE_OF).CONSTRAINED_BY = {
    projection {
      path: "parameters"
      item { WITH_COMPONENTS { field: "eps_bearer_identity" PRESENT: true } }
    }
    SIZE { RANGE { MIN: 0 MAX: 15 } }
  }
];
```

The annotated field supplies the outer repeated step. Resolve each `path` entry as one field name relative to its element type. The `item` subtype selects matching occurrences for the projection only. The surrounding list still permits other alternatives. Load resolves these names to `#1[*].#5[*]` and case `#9`. Invalid names or types fail admission. No string contains executable syntax.

Both constraints inspect proposed outgoing items or effective received items. Check direction and disposition separately. Local success leaves the UE-wide limit open. See [semantics](semantic-contracts.md#match-count), [Load](compilation-design.md#ld-m) and [NAS cases](../../validation/nas/nas-schema-mapping.md#flow-cases).

<a id="presence-encoding"></a>
### 7.2 What a condition controls · PROPOSED

Apply the [directional contract](semantic-contracts.md#presence-contract) to the active occurrence. A selector can choose an empty list. Its count can be zero without reversing that selection. A tagged item has a physical observation and a later effective disposition. Test its value only after the latter authorizes use. Keep an implication on sending separate from a static diagnosis on receipt. A shared octet has one consumption decision even when two value fields depend on it.

<a id="joint-encoding"></a>
### 7.3 Count, extent and a following sibling · PROPOSED

Let b be the cursor at list entry, e its enclosing limit and n its item count. Each item returns a checked end within e. After n returns the cursor c satisfies b ≤ c ≤ e. If n is zero then c = b. Validate e − c against the admissible remaining shapes before reading them. Requiring c = e needs a proof that no suffix remains. A shared final octet costs one extent even when it carries multiple values. See [the site contract](semantic-contracts.md#joint-contract).

<a id="extent-encoding"></a>
### 7.4 Capacity and divisibility · PROPOSED

Let r be the remaining extent, s a proved lower bound on required suffix space and m a positive minimum item width in the same unit. Check r ≥ s before subtraction. A count n can fit only if n ≤ floor((r − s) / m). With several lists reserve a common suffix once and check the sum of the selected minima. Do not allocate each list against the full parent.

Under strict exhaustion a fixed stride must divide the exact item region. Test zero separately against cardinality. For a counted list with zero-width items prove termination by count. A remainder loop requires positive progress. A receive rule that ignores a suffix still needs evidence for its start. See [compilation](compilation-design.md#ld-extent).

<a id="rebuild-encoding"></a>
### 7.5 Derivation requires a measurement scope · PROPOSED

Let a bounded record contain an indicator, payload of size p and trailing region of size t. A named measure yields p. A remainder measure yields p + t. They agree exactly when t is zero in the same unit. Prove this at every use before substituting a remainder. Even then preserve the read limit and error position. If p = 2 and t = 8, both 2 and 10 fit an octet. A width check alone accepts either measure.

Decode establishes the authorized end before reading the payload. Encode measures the designated value independently before validating the indicator. For a list, distinguish the representable count, permitted cardinality and wire transformation. Use the [expansion check](compilation-design.md#ld-rebuild) before dropping a binding.

<a id="syntax-encoding"></a>
### 7.6 Separating value shape and framing · PROPOSED

In the [field proposal](language-design.md#syntax-author), min_octets and max_octets bound the value only. lo and hi preserve field limits in the source unit. at, msb and bits describe the starting octet, high bit and width. Preserve a separate value_bits when present. The following mapping belongs to the [NAS example](../../validation/nas/nas-schema-mapping.md#syntax-pb).

| Form | Category | Identifier bits | Length octets |
|---|---:|---:|---:|
| V, four bits | 1 | — | 0 |
| V, other | 3 | — | 0 |
| TV4 | 1 | 4 | 0 |
| TV | 3 | 8 | 0 |
| LV / TLV | 4 | — / 8 | 1 |
| LV_E / TLV_E | 6 | — / 8 | 2 |

TV4 expands to TV. Category 1 also supplies a four-bit value. HEADER and SPARE suppress the length annotation. Otherwise emit the indicated width, including NONE for zero, unless omit_li preserves an absent annotation. Only omission of a zero-width annotation is admitted here. Default a framed mandatory field to mandatory IE and other framed fields to optional IE in this projection. Keep explicit header and spare roles. A table lookup supplies no permission to consume the next octet.

<a id="inherit-encoding"></a>
### 7.7 Inheriting a value bound · PROPOSED

Apply a value-octet default before adding the selected frame. A tag changes total extent. A shared nibble uses the already authorized carrier. It cannot debit another full octet merely because another component also appears. Preserve the original positions, masks and ownership of the charge. A header template has no independent wire event.

Decode a length only within the parent. Before entering the child check the selected bounds and available remainder in the original order. Encode measures the actual child independently. Check representability before narrowing a length, and never truncate a supplied value to fit. If a one-octet interval permits 256 in the source, retain the conflict. Do not turn it into a second indicator read. See [the NAS cases](../../validation/nas/nas-schema-mapping.md#inherit-nas).

<a id="bit-encoding"></a>
### 7.8 Anchors and allocation direction · PROPOSED

Let o be the one-based octet in the active region, m the one-based MSB counted from its low bit, and w the positive width. Define s = 8(o−1) + 8−m. A field occupies [s,s+w). Read from m down to 1, then from 8 down to 1 in successive octets. Its last octet is ceil((s+w)/8). Compute with checked arithmetic. Preserve the active region and actual parent limit. A relative tail has its own origin. A missing octet outside an allocated record supplies no origin.

Start at octet 1 with eight free bits. An explicit anchor overrides the prediction. It resets the next position using the actual end. Reserve fixed masks before checking positions. Do not skip holes implicitly. Reject any predicted collision, out-of-range position or missing required anchor.

* HIGH uses the next stream offset, initially zero. After a field the offset is s+w.
* LOW uses the next octet and the number u of low bits already allocated there. Initially u = 0. Predict m = u+w only when m ≤ 8. After a single-octet field set u = m. At m = 8 advance one octet and reset u. An explicit crossing disables prediction until the next anchor.
* Allocation runs once over declarations. A missing optional value cannot shift a later slot. Test available carriers separately at runtime. For two disjoint masks in one carrier, merge only authorized bits. A shared physical acquisition is charged once. Preserve each logical event and its original priority.

[Admission](compilation-design.md#ld-bit) · [Concrete carriers](../../validation/nas/nas-schema-mapping.md#bit-carriers)

<a id="scalar-encoding"></a>
### 7.9 Units and named parameters · PROPOSED

Resolve the [value constraint](type-system.md#scalar-types) independently of the wire interval. `BITS(n)` in design notation expands to `bits: n` inside the common specification. At a fixed anchor use `start = 8 × (at − 1) + (8 − msb)`. The half-open interval ends at `start + bits`. Check arithmetic, masks, active parent and allocation direction under [§7.8](#bit-encoding). A span gives no authority to extend the parent.

At an IE use site `min_octets max_octets` constrain the value region after removing T and L. `value_bits` applies to the enclosing value. `length` binds derivation, `width` selects the length field width rule and `bits` describes a physical span. A length rule can change which width applies. `omit_li` suppresses metadata only. `count` binds the count relation and `counted_by` identifies its sibling. SIZE cannot infer the counter transform, stop condition or cost of ignored attempts.

Only a fixed, aligned, direct octet slice with exact occupancy and no transformation can equate a value size n with a width of 8n. Check the product before conversion. The [S trial](../../validation/nas/nas-schema-mapping.md#scalar-nas) tests the conversion of coordinates only. Keep short tails, padding, delegates and CHOICE windows explicit.

<a id="rel-encoding"></a>
### 7.10 Structured association preserves the measured region · PROPOSED

An omitted link under [V](language-design.md#rel-author) preserves the entire referenced rule. Resolve the owner instance, direction and effective discriminator before selecting a case. A length may measure the following octets, a named field or a constant. Carry the width selector, origin, inclusion policy and active parent. Check representability and checked addition. A value-source override survives even when a derivation is available.

Count selects an encoded list or a constant. An alternate list can have another owner. Resolve its guarded use path before counting. Keep count bounds, transforms, minimum progress and stopping evidence independent. Decode authorizes each read within the current end. Encode measures the active input and checks any supplied counter. Preserve failure order and the charge schedule. A resolved counter grants no additional bytes.

<a id="field-wire"></a>
### 7.11 Consumption of externally owned values · PROPOSED

A [binding](language-design.md#field-author) identifies the domain owner. The current position and authorized end delimit the available region. Require fixed width, explicit length or a unique remainder before delegation. Members sharing a domain consume their own masks. Account for a record-wide span once. Retain separate spare-bit rules where a carrier exceeds the value width.

Decode checks parent extent and remaining budget before each consumption and verifies progress. An unknown end cannot absorb a successor. Encode independently measures active members and output extent. Check explicit counts, transforms, aliases and short tails. Reject outside the supported domain when no executable boundary exists. Decode-only storage emits no bytes.

<a id="keys-wire"></a>
### 7.12 Order and alias after a counter · PROPOSED

In a [versioned module](language-design.md#keys-author), omit an order override only when the list immediately follows a conditional counter in the same owner, the counter has explicit positive order n and both the unique COUNT target and repeated step identify that pair. Check scope and guards. Require representable, conflict-free n + 1 and agreement with the old order during migration. Without an anchor keep the existing order rule. Reject conflicting evidence. Neither field tags nor arm count supplies an anchor.

Suppressing an alias removes only the projected sibling name. Retain the count constraint, active region and stop rule. Decode checks parent, count and progress at each step. Encode independently measures the active list and checks any supplied count. Decode-only storage emits nothing. Measure outer width and member masks separately without double charging.

<a id="rg-wire"></a>
### 7.13 Empty lists, counts and receive actions · PROPOSED

Establish a valid boundary after [activation](semantic-contracts.md#rg-contract). Distinguish wire count, logical cardinality, items read and items retained. Interpret count codes by branch first. Even an ignored suffix must stay inside a verified parent boundary. Charge resources for skipped bytes. Never rewrite the raw value from the retained count.

Preserve optional parent presence. Measure absence, explicit empty values and nonempty sequences separately before encode commit. Empty values still carry the relevant header or indicator. An empty list alone cannot justify ignoring the IE. Leave storage and timer effects to protocol procedures. See the [34 decisions](../../validation/nas/nas-schema-mapping.md#rg-size).

<a id="rp-wire"></a>
### 7.14 Item progress and external boundaries · PROPOSED

Validate the enclosing region and interpret the count or terminator first. Distinguish count code from cardinality. A count bounds iterations. Each variable item still needs an independent boundary. A container-end loop requires wire cursor progress on every successful iteration. The item header can provide that progress for a payload-free branch.

For an independently delimited unknown item, skip only the authorized region and charge it. A known parent end cannot make the whole remainder one unknown child. Verify available input before checked arithmetic and range tests. Preserve existing error precedence and atomic commit on failure.

<a id="cu-wire"></a>
### 7.15 Selector header, unit and suffix · PROPOSED

Read or reuse the selector header. Keep the masked key separate from the raw octet. An independent length L fixes the item end e. At payload start p the available extent is `e − p`. A unit consumes 0. Require `w ≤ e − p` before consuming a fixed width w. A short value cannot borrow from the next item. Only explicit IgnoreSuffix permits ignoring the gap after a successful value up to e. A spare item needs separate authority for whole-item disposition. Without an independent end, forbid skipping. Measure only the selected value and authorized transmit material. See the [contract](semantic-contracts.md#cu-contract).

<a id="jr-wire"></a>
### 7.16 Direction, shared octets and local bounds · PROPOSED

Resolve parent region, namespace and message direction first. An inactive parent or exhausted list cannot borrow a selector from the next field. Read a shared octet once. Extract each component with its declared mask and bit order. Fix component order in the composite key. Preserve other bits for adjacent fields and diagnostics.

When the key selects the length width, resolve key and direction before reading length. Let R be the remaining extent. Check header width h against R before testing `L ≤ R − h`. Interpret the payload within an independent item end. Check item count, progress and parent end. Ignore only up to a proven boundary. Propagate a diagnostic without an independent item end. Never scan for a guessed next item.

On send, solve all slice constraints before writing the shared header once. Conflicting assignments, key/member mismatch and length overflow fail before output commit. See the [instance](../../validation/nas/nas-schema-mapping.md#jr-nas).

<a id="ot-wire"></a>
### 7.17 Independent framing of open items · PROPOSED

Distinguish three kinds of evidence. A complete shared header can fix the whole item width. A checked length field can supply an item end. A parent end alone bounds only its parent region. In the last case never assign the remaining bytes to an unknown child.

Interpret the initial octet in its namespace before selecting width, checking length and applying [disposition](semantic-contracts.md#ot-contract). Reserved or unknown diagnostics may be recorded early. A known disposition cannot bypass boundary checks. Counted lists advance by raw items. Discarding one never increases the pending count. Truncation consumes no sibling region.

<a id="oc-wire"></a>
### 7.18 Trailers after empty branches · PROPOSED

A logical block can end after a consumed member or after establishing that no member applies. Either path triggers trailer processing exactly once. Require an active parent, a resolved choice, consistent count and independent boundary. Limit the current element by its length first. Never borrow from the next element.

Read optional segments as a contiguous prefix. A later segment implies the earlier one. Measure using explicit presence on send. Preserve explicit zero. A necessary condition only restricts admissibility. Require additional evidence if the residual length cannot determine a unique prefix. See [operation 6](../../validation/nas/nas-schema-mapping.md#oc-qos).

<a id="ub-wire"></a>
### 7.19 Relative coordinates and successor positions · PROPOSED

Use [logical block completion](#oc-wire). Apply the contiguous prefix rule only where specified. Independent presence bits can omit an earlier field and retain a later one. Measure segment coordinates from the actual segment start. Declare sequential scalar wire widths explicitly. A value maximum cannot prove width. Each bit of a shared octet needs field, constant or spare evidence. Prove actual consumption separately for delegates and nested structures.

<a id="pe-wire"></a>
### 7.20 Order and regions · PROPOSED

Lengths typically measure octets. COUNT measures elements. SIZE constrains units of its own type. Check inclusion, bias, alignment and parent limits first. Deriving a count from a fixed stride requires exact division. Check variable items individually. Keep an end per nesting level.

An absent predecessor transfers control directly to the next guard. Skip permitted trailing extensions only within their independently delimited child region. Ignoring cannot repair a length beyond the parent. See [receive projection](semantic-contracts.md#pe-contract).

<a id="es-wire"></a>
### 7.21 Wire evidence for implicit traversal · PROPOSED

[Generated order](language-design.md#es-author) establishes precedence only. Resolve the length value, physical width of its field and measured region separately. A length slice can constrain a successor without occupying a separate octet. Reuse a declared whole-octet width only when no dynamic width selection applies.

External discriminators, shared carriers and separate type octets have distinct origins. Before lookahead, check the read width. Compare only keys admitted for the direction. Return the entire candidate header to the successor at list exit. Skipping an unknown key requires independent length.
