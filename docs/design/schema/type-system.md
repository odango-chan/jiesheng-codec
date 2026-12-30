# Type system

Define candidate object semantics, wire semantics and composition contracts for eight core types. Examples specify expected outcomes, not executed Codec tests. Definitions are not frozen.

## 1. Primitive types: presence and strings

Object presence, abstract value and wire presence are separate decisions. Ordinary proto3 scalars cannot distinguish unset from default; use optional, oneof or presence-bearing message fields when required. The contract determines whether a mandatory default is encodable; false or zero never implies absence.

| Type | Object representation | Abstract constraint | Wire encoding |
|---|---|---|---|
| BOOLEAN | bool | VALUE | Explicit 0/1 mapping and width |
| Fixed BIT STRING | bytes | SIZE (bits) | Logical bits only, no implicit padding |
| Variable BIT STRING | bytes and logical bit count | SIZE (bits) | Explicit length source or determinate boundary |
| OCTET STRING | bytes | SIZE (octets) | Fixed width, explicit length or bounded remainder |

The candidate variable bit-string object contains bytes data and uint64 bit_length. bit_length is object metadata, not automatically a wire field. Require data length equal to ceil(bit_length/8) and zero unused low bits. Zero length is allowed only when constraints permit it; an empty object differs from an absent field. Decode derives logical bit count from protocol length or boundary, never trailing zeros.

| Expected vector | Decision |
|---|---|
| BOOLEAN false, 1 bit | 0 |
| BOOLEAN true, 1 bit | 1 |
| BIT STRING data=A0, bit_length=3 | 101 |
| BIT STRING data=A0, bit_length=5 | 10100 |
| BIT STRING data=A1, bit_length=3 | Reject nonzero padding |
| BIT STRING empty data, bit_length=0 | Valid if SIZE permits |
| OCTET STRING SIZE=16, actual 15 octets | Reject |
| OCTET STRING SIZE=16, actual 16 octets | Valid, no automatic length prefix |

Load rejects variable fields without a determinate consumption extent. Decode must not cross parent boundaries; Encode checks logical length, object length and constraints. LENGTH must specify unit, coverage and source; SIZE does not generate LENGTH. These are candidate semantics and expected vectors, not executed runtime checks.

<a id="value-presence"></a>

### 1.1 RV-01 · Evidence at the adapter boundary · PROPOSED

Fix the [role](language-design.md#value-authoring) and the exact input representation at Load. Distinguish the following observations before applying field conditions.

| Representation | Available evidence | Admission condition |
|---|---|---|
| Implicit scalar | Value only, including the default | Allow a total value or `OutputOnly`. Reject any need for assignment history or a nullable assertion. |
| Explicit scalar or message | Presence bit plus value | Read presence first. Keep `Present(0)`, `Present(false)`, empty bytes and an empty message distinct from absence. |
| Real oneof | Unset or active case and payload | A default payload keeps its case. A synthetic proto3 optional oneof supplies presence only. |
| Repeated | Ordered sequence, possibly empty | Use an enclosing case or wrapper when absent differs from selected empty. |
| Typed field map | Membership and typed value | Check membership before lookup. Reject duplicate logical keys before materializing the map. A null value has no implicit conversion to absence or zero. |

A required total scalar always contributes its value, subject to the ordinary range check. A required presence-bearing field that is absent fails Encode. A forbidden field fails even when its supplied value is zero. If inactive storage remains visible, the binding must specify how it is masked or rejected without losing any required distinction.

## 2. Primitive types: enums and integers

Open Protobuf enums permit undeclared int32 object values, but this does not make unknown NAS wire codes valid enum object values. See [Protobuf Enum Behavior](https://protobuf.dev/programming-guides/enum/).

| Case | Candidate handling |
|---|---|
| Known wire code | Recover the object enum using explicit mapping |
| Missing WIRE_VALUE | Load rejects encodable members; explicitly exclude object-only placeholders |
| Duplicate wire code or object number | Load rejects in the minimal subset to avoid inverse ambiguity |
| Unknown wire code | Apply explicit protocol receive rules; never implicitly map to zero |
| Lossless unknown preservation | Use an explicit raw numeric branch or integer object representation; never cast directly to enum |
| Mapping exceeds width | Load rejects |

If object number 1 maps to wire 5, unknown wire 1 cannot be stored directly as object number 1: re-encoding would produce 5. REJECT_UNKNOWN=false is insufficient to define preservation. The current fixture checks only the reject-policy declaration. Define unknown policy and object representation explicitly rather than relying on Protobuf open enums.

Integer encoding is independent of Protobuf serialization. The candidate fixed-width subset supports unsigned binary and two's complement; signed representation must be explicit, not inferred from sint32 ZigZag. For width w, the unsigned domain is [0, 2^w−1], and the two's complement domain is [−2^(w−1), 2^(w−1)−1]. Load checks width 1–64, native object capacity, endpoint presence and order, and containment of the constraint domain in the encoding domain. Arbitrary precision is outside this subset.

| Example | Expected |
|---|---|
| Unsigned 3 bits, value 7 | 111 |
| Unsigned 3 bits, value 8 | Encode rejects |
| Two's complement 4 bits, value −3 | 1101 |
| Two's complement 4 bits, value −9 | Encode rejects |
| Unsigned 3 bits, RANGE 0–8 | Load rejects |

These are candidate contracts and expected vectors, not executed runtime tests. Preserve NAS-specific receive handling of reserved values; transmit and receive rules may differ.

<a id="asn1-values"></a>

### 2.1 Named values, subtypes and logical bits · PROPOSED

Apply the [Language principle](language-design.md#asn1-principle) to these illustrative X.680 definitions. The integer examples model an operation code. The bit names are synthetic.

```asn1
OperationCode ::= INTEGER { create(1), delete(2) } (0..7)
NormalOperation ::= OperationCode (1..6)
ChangeOperation ::= NormalOperation (3..6)
NormalByExclusion ::= OperationCode (ALL EXCEPT (0 UNION 7))
ChangeByIntersection ::= OperationCode ((1..6) INTERSECTION (3..7))
ChangeByExclusion ::= NormalOperation (ALL EXCEPT (1 UNION 2))
Flags ::= BIT STRING { first(0), third(2) } (SIZE (3))
```

- X.680 §19. The names describe 1 and 2. The value 3 still belongs to `OperationCode`. A closed `ENUMERATED` with just two members would lose it. A wire code for an enumerated member still requires an explicit mapping.
- X.680 §§50–51. Over 0–7 the two normal definitions coincide. Prefer the simple interval. Intersecting the normal domain with 3–7 yields 3–6. Excluding 1 and 2 from the normal domain gives the same result. Reserved 0 and 7 remain representable for receive classification. A normal subtype cannot decide their disposition.
- X.680 §22. Bit positions start at zero. The unnamed middle bit may be set. For `010` preserve all three logical bits and the separate padding contract. Named-bit conventions can allow trailing-zero changes under ASN.1 encodings. The NAS adapter must preserve the declared length. A named bit supplies no permission to discard a spare bit.

### 2.2 Omission, defaults and explicit zero · PROPOSED

| Declaration | Omitted | Explicit zero |
| --- | --- | --- |
| `x INTEGER OPTIONAL` | No component value | Present value 0 |
| `x INTEGER DEFAULT 0` | Abstract value 0 | Same abstract value 0 |
| `x INTEGER (0)` in a mandatory root component | Invalid | Satisfies the value constraint |

Use [the adapter contract](#value-presence) for observed presence and derived values. A Protobuf getter returning 0 cannot select one of these three contracts. A checked length supplied as 0 is still an assertion. A missing assertion contributes no equality test.

<a id="bit-types"></a>
### 2.3 Width evidence · PROPOSED

A Boolean can default to one bit only for a profile that assigns false and true to the two single-bit codes. Require a wire binding or a checked static allocation context. A host Boolean alone carries no such rule. Keep explicit mappings for other encodings, including multi-bit indicators. An absent optional Boolean and a present false value remain distinct whenever presence is observable.

For a nonnegative identity code map with greatest assigned code h, max(1, bit_length(h)) is a lower bound. Reserved numbers, unmapped codes, range holes, future extensions and carrier padding require independent treatment. Neither a host enum reservation nor a restricted send domain establishes the receive width. Require explicit width or a separately justified fixed carrier. See the [enumeration audit](../../validation/nas/nas-schema-mapping.md#bit-enums).

<a id="scalar-types"></a>
### 2.4 Public scalars and constrained values · PROPOSED

Separate the value set, its host representation and its wire span. Under ITU-T X.680 (02/2021) §51.5.2–4, SIZE counts bits for BIT STRING, octets for OCTET STRING, characters for character strings and components for SEQUENCE OF or SET OF. INTEGER uses a value restriction. `INTEGER (0..7)` fits in 3 bits and can also occupy a full octet. A Boolean has two values. Its single-bit default requires [wire evidence](#bit-types).

Elaborate `lo hi` only after resolving the type and measurement. For unsigned integers constrain the value. For a confirmed octet string constrain the octet count. Preserve the original bounds until the profile confirms the unit. A bytes carrier alone cannot distinguish a bit string, packed digits or raw octets. Reject an unknown unit, negative size, reversed range, empty intersection or unrepresentable endpoint. Distinguish absent, present-empty and zero. A zero size can be legal even when a zero-width read is invalid.

Keep primitive PB access and existing enum classes. A wrapper would introduce nested presence and a different generated API. Preserve unknown and reserved codes through the profile decision. See [recommended declarations](language-design.md#scalar-author) and [unit controls](../../validation/nas/nas-schema-mapping.md#scalar-tests).

<a id="field-types"></a>
### 2.5 Open types and list minima · PROPOSED

A type field in [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) clause 14.2 can obtain its actual type from an information object set. A component relation in [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) clause 3.4.1 can relate a key in the current instance to that row. A static external domain reference supplies only a binding. Interpret an open type only with an available key, unique row, resolved payload type and independently established boundary. Without the inner type, retain a bounded raw value only where policy permits. External validity remains unknown.

Under [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en) clauses 26 and 51.5, `SEQUENCE SIZE (1..MAX) OF T` constrains the member count of an active list. Intersect type and occurrence constraints. SIZE on T applies to each element separately. Distinguish absence, an empty list and a zero-length element. If the host merges the first two, require independent presence evidence or reject mappings that depend on the distinction. A type-level source default is separate from ASN.1 component DEFAULT.

<a id="keys-types"></a>
### 2.6 Key types and constraint units · PROPOSED

Following [X.681 §14.2](https://www.itu.int/rec/T-REC-X.681-202102-I/en) and [X.682 §10.7](https://www.itu.int/rec/T-REC-X.682-202102-I/en), interpret rule keys through an information object set's associated table. A row carries the original ID, kind, payload contract or layout target and readiness. A static key selects one row. Dynamic open types also need an instance selector, a unique applicable type and an authorized region. Enum numbers never enter NAS wire data. Origin belongs to the occurrence. Distinguish an absent binding, absent source and unknown payload.

Apply [X.680 §51.5.4](https://www.itu.int/rec/T-REC-X.680-202102-I/en) and [list constraints](#field-types) after identifying the parent type and size unit. Count elements for an active list. Let [a,b] be the type interval and [p,q] the occurrence interval. Use [max(a,p),min(b,q)]. Reject inverted results. Inherit the parent upper bound when omitted. Keep explicit zero distinct from omission. The trial verifies only the legacy required-list marker mapping. Never derive byte length, count encoding, iteration termination or inactive list presence from that marker.

<a id="rg-types"></a>
### 2.7 Rule rows and associated tables · PROPOSED

Model an information object class after [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) with `&id UNIQUE`, kind, body type, status and targets. The object set supplies versioned rows. `&id UNIQUE` is conceptual shorthand. Following the component relation constraint in [X.682 §10](https://www.itu.int/rec/T-REC-X.682-202102-I/en), the discriminator and dependent value must have support in the same applicable row.

Resolve static rule references at load. A dynamic open type also needs an instance selector, a bounded payload and an unknown-value policy. Byte carriers and similar names cannot establish type association. Relation indexes and publication roles are project design choices. Under [X.680 §51.5.4](https://www.itu.int/rec/T-REC-X.680-202102-I/en), count elements for `SEQUENCE OF` and octets for octet strings. Distinguish no elements, one empty element and an absent parent.

<a id="rp-types"></a>
### 2.8 Container and selector domains · PROPOSED

Under [X.680 §51.5.4](https://www.itu.int/rec/T-REC-X.680-202102-I/en), the size unit for `SEQUENCE OF` is an element. Keep raw count, retained count, wire bytes and procedure action distinct. Discarding every item cannot itself trigger clear.

A defined branch without payload may use a semantic unit value. It adds no public type or extra octets. The table must distinguish this from no match, absence and incomplete contracts. An external span function must say whether it includes the selector header.

<a id="cu-types"></a>
### 2.9 Unit values and keys · PROPOSED

NULL in [X.680 `3.8.51, 24](https://www.itu.int/rec/T-REC-X.680-202102-I/en) has one value. Use it to describe the payload domain of a [unit row](semantic-contracts.md#cu-contract). Rows and raw keys distinguish alternatives sharing this domain. Encoding rules determine wire cost. The public type set stays unchanged. For empty messages exclude hidden fixed spans, delegation and tails separately. An empty string remains a value of a payload type.

<a id="jr-types"></a>
### 2.10 Selection evidence types · PROPOSED

Keep the raw key, receive interpretation and public member distinct. The raw key includes ordered slices and instance ownership. The interpretation applies only in the declared receive domain. Several raw keys may share a public member. Equal member types do not identify keys.

Model inactive parent, selected unit, receive ignore, reserved and unsupported separately. Only the first two allow a declared absence of a child value. Ignored objects stay outside the effective value. Reservation classifies a code. Its disposition still depends on the region. Unsupported cases keep a capability diagnostic. See the [joint contract](semantic-contracts.md#jr-contract).

<a id="ot-types"></a>
### 2.11 Open type carriers · PROPOSED

The type field in the [object set](language-design.md#ot-author) supplies the value type once the key is known. Known branches keep static members. Unrecognized bounded content enters a raw carrier only when declared. This carrier preserves namespace, raw key and bounded bytes. Public membership alone grants no encoding authority. An unset oneof cannot distinguish reserved, ignored and valid unit outcomes.

<a id="oc-types"></a>
### 2.12 Member types and disposition · PROPOSED

An [object set](language-design.md#oc-author) binds protocol keys to members. Payloads can be typed values, selected zero-octet values or explicit absence of a member. The first two have member identity. Absence still needs a legal key and parent evidence. Ignore is a receive action. Unknown, reserved, spare and comprehension-required are classifications. Preserve diagnostic slices separately. A fallback field cannot grant send permission.

<a id="ub-types"></a>
### 2.13 Payload types and protocol roles · PROPOSED

[Object rows](language-design.md#ub-author) distinguish uses of the same type. Local and remote endpoints, uplink and downlink or distinct rate roles may share one type. Reverse encoding needs at least member identity and active scope. A type default requires proof that all legal uses share role, direction and key. A single current use cannot establish this.

<a id="pe-types"></a>
### 2.14 Presence, cardinality and retention · PROPOSED

[Single order](language-design.md#pe-author) preserves field roles. An optional `SEQUENCE OF` can require `SIZE(1)` when present. Absence and an explicit empty list are distinct states. A retention cap does not constrain raw scan length. Scope retention to the governing key and current instance. Never infer wire width from an integer value range.

<a id="es-types"></a>
### 2.15 Structural types and entry roles · PROPOSED

A type can be an IE value, nested structure or repeated element. Equal shape does not establish equal regions or delegation. Distinguish independent entry, inline interpretation, atomic value and external delegation. Reuse shape through type references. Add only underdetermined roles or boundaries at use sites. List SIZE constrains cardinality alone. See [compilation](compilation-design.md#es-load).

## 3. Composite types

| Type | Execution rule | Load check |
|---|---|---|
| SEQUENCE | Execute ordered members in declaration order; consume conditional members only when true | Dependencies available before use; determinate boundaries |
| SEQUENCE_OF | Repeat elements using explicit Count or local end boundary | Unambiguous termination; progress for uncounted loops |
| CHOICE | Read selector within local bounds and execute the unique matching branch | Unique representable CASE, available selector, explicit consumption ownership |

SEQUENCE declaration order is independent of Protobuf field numbers. NAS optional tagged IE dispatch order is defined by the NAS profile, not forced into declaration order. An unresolved condition is not false. Children cannot cross parent boundaries.

SEQUENCE_OF SIZE constrains cardinality without emitting a Count field. A prefix, earlier fact, constant or bounded end may terminate repetition. Preserve the difference between a selected empty collection and an absent branch. An allowed zero executes no child. A positive minimum excludes zero even if the count field represents it. Count controls item completion within the active limit. Only the owner of a region checks its final remainder. Zero-width items require a decreasing bounded count. Exhaustion loops require positive progress. See [§4.7.2](semantic-contracts.md#count-domain).

A [bounded match count](semantic-contracts.md#match-count) is a check-local natural in [0,k]. It has no wire field or object slot. Its input is an ordered collection of typed occurrences. Equal values at different physical paths remain different occurrences. Selecting a branch establishes access to that branch's payload only.

A CHOICE holds exactly one active value alternative. A Selector produces one typed key, possibly a tuple. Each component has a domain and a source. Keep bit width and format when numeric values coincide. A shared view borrows bits from one physical owner. The parent may consume and lend the view, or probe and let the branch consume. An independent prefix has its own consumer. Encode checks the full key against the object. An authorized skip creates no oneof member. See [§4.5](semantic-contracts.md#choice-key).

[Object set bindings](language-design.md#object-sets) preserve three distinctions. One type can appear in two members. One member can have two selector codes. A selected empty member is a value, while an unset union has no selected member. Resolve the member by its descriptor identity within the owner. If different codes have different meanings, retain the code as typed evidence for Encode.

| Candidate vector | Expected |
|---|---|
| SEQUENCE: field numbers 10, 2; values A, B, four bits each | AB, declaration order |
| Count=0, empty list | Valid if SIZE permits |
| Count=2, only one complete element | Decode rejects |
| `Checked` count assertion 1, two emitted items | Encode rejects the mismatch. A read-only count supplies no assertion. |
| Bounded list element consumes no bits | Load rejects non-progress loop |
| CHOICE lookahead low three bits=1, CASE=1 | Select branch, consume once |
| Object CASE=2, explicit selector=1 | Encode rejects |
| Unknown CASE without determinate boundary | No guessing branch width |

These are candidate execution contracts, not runtime test results. All eight core types now have initial semantic refinements. Next reconcile option declarations with contracts and unify the NAS profile. This does not establish full NAS expressiveness.

## 4. Reusable type library

The library belongs to the author reuse layer and adds no core constructors. See [bits.proto](../generic-codec/fixtures/layered/common/bits.proto) for candidate Bit1–Bit8 definitions. Authors may define any supported width without mandatory predefined types.

| Type | Abstract semantics | Example |
|---|---|---|
| Boolean | Boolean value | true |
| Bit3 | Three-bit string | 101 |
| UInt3 | Unsigned integer | 5 |
| Octets16 | Fixed octet string | 16 octets |
| Spare4 | Protocol spare bits | NAS profile-defined |

Candidate fixed BIT STRING object representation: N logical bits occupy ceil(N/8) bytes, MSB-first and left aligned, with zero unused low bits in the last byte. Bit3 value 101 is A0, not 05. Only three logical bits are written to the wire, without object padding. Reject incorrect object length or nonzero padding. Variable-length strings require an independent logical length; byte length is insufficient. This object contract awaits review; CI checks declarations only, not codec execution.

## 5. Declaration checks and coverage

[CI 52438361936](https://github.com/odango-chan/jiesheng-codec/actions/runs/52438361936) checks Bit1–Bit8; [CI 52438483582](https://github.com/odango-chan/jiesheng-codec/actions/runs/52438483582) checks the unified eight-type [examples](../generic-codec/fixtures/layered/nas/core_examples.proto). Both passed compilation and descriptor checks, not runtime correctness.

| Type | Checked declaration | Open contract |
|---|---|---|
| BOOLEAN | Explicit false presence | Wire mapping and absent objects |
| INTEGER | Unsigned range | Signed encoding, range/width compatibility |
| ENUMERATED | Explicit mapping | Unknown values, duplicate or missing mappings |
| BIT_STRING | Fixed SIZE | Variable logical length, bit order |
| OCTET_STRING | Fixed SIZE | Variable length and boundaries |
| SEQUENCE | Explicit declaration | Order, conditions and boundary composition |
| SEQUENCE_OF | Count prefix | Termination, progress, count consistency |
| CHOICE | Selector and CASE | Selector availability, unknown branches, consumption ownership |

Enum example: object number 0 maps to wire 000; object number 1 maps to WIRE_VALUE 5, or 101 (3 bits). Object numbers do not determine wire codes. Load must distinguish absent mappings from explicit zero. Unknown values require protocol-defined handling; do not reject all reserved values by default.

Fixed Bit3 examples: A0, E0 and 00 are valid; A1 (nonzero padding), 05 (not left aligned) and A000 (wrong length) are invalid. These are expected results under the candidate object contract, not executed Codec tests.

Close these contracts before adding core types. Prioritize enum unknown values and signed integers, then lengths and boundaries, selectors and the NAS profile.

## 6. Option consistency review

Compare the current [options.proto](../generic-codec/fixtures/layered/core/options.proto) against Sections 1–3. Passing CI establishes compilation of existing declarations, not expressibility of open contracts.

![Core option coverage](../../assets/schema/core-option-coverage.svg)

| Type | Declared | Open contract |
|---|---|---|
| BOOLEAN | VALUE + BITS | Presence and mapping |
| INTEGER | VALUE / RANGE + BITS | Explicit signed representation |
| ENUMERATED | WIRE_VALUE / REJECT_UNKNOWN | Unknown-value policy |
| BIT_STRING | SIZE | Variable bit-count binding |
| OCTET_STRING | SIZE | LENGTH / BOUNDARY |
| SEQUENCE | SEQUENCE | Conditions and local bounds |
| SEQUENCE_OF | SIZE / COUNT / END | Independent length bound |
| CHOICE | BIT_OFFSET / BIT_WIDTH / CASE | Source and consumption ownership |

Remediation principles:

1. Keep the eight core types; add no parallel constructors.
2. Add an independent integer representation parameter; do not infer wire two's complement from a Protobuf scalar.
3. REJECT_UNKNOWN alone is insufficient. Distinguish rejection, protocol mapping and explicit raw representation; the latter two require object contracts.
4. Keep LENGTH and BOUNDARY independent of the SEQUENCE_OF termination oneof so count and length constraints can coexist.
5. For CHOICE, check component availability, CASE domains, a unique consumer per span and one writer per active bit.
6. Distinguish explicit zero from absent BITS, WIRE_VALUE and CASE using descriptor presence; zero width is invalid. END=false and SEQUENCE=false are not valid enabling declarations.

Track these gaps alongside the NAS instances. Reconcile declaration versions using the [fixture audit](language-design.md#asn1-audit). New positive and negative compilation checks remain open.

## 7. Proof obligation index

| Type | Obligation |
|---|---|
| BOOLEAN | T-Bool: presence and value mapping |
| INTEGER | T-Int: encoding domain, value domain and mapping |
| ENUMERATED | T-Enum: explicit mapping and unknown values |
| BIT_STRING | T-Bits: logical bit count and padding |
| OCTET_STRING | T-Octets: length and bounds |
| SEQUENCE | T-Seq: order, conditions and bound composition |
| SEQUENCE_OF | T-List: count, termination and progress |
| CHOICE | T-Choice: unique selection and consumption ownership |

Obligations remain open. NAS expressiveness also requires independent protocol mappings and transmit/receive equivalence evidence.
