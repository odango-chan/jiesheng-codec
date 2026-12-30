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

## 3. Composite types

| Type | Execution rule | Load check |
|---|---|---|
| SEQUENCE | Execute ordered members in declaration order; consume conditional members only when true | Dependencies available before use; determinate boundaries |
| SEQUENCE_OF | Repeat elements using explicit Count or local end boundary | Unambiguous termination; progress for uncounted loops |
| CHOICE | Read selector within local bounds and execute the unique matching branch | Unique representable CASE, available selector, explicit consumption ownership |

SEQUENCE declaration order is independent of Protobuf field numbers. NAS optional tagged IE dispatch order is defined by the NAS profile, not forced into declaration order. An unresolved condition is not false. Children cannot cross parent boundaries.

SEQUENCE_OF SIZE constrains element count and does not generate Count. Count prefixes, field references, fixed counts and bounded end are candidate termination sources. Zero count executes no elements. When both count and length bounds exist, satisfy both; exhaustion cannot silently accept a short count. Zero-width elements are permitted only with finite resource-bounded counts. Remainder loops must make positive progress on every iteration.

CHOICE selectors may come from previously parsed fields or bounded lookahead. Lookahead consumes no bits; the branch consumes the shared selector field. An independent selector prefix is consumed by the outer structure, not again by the branch. Encode checks agreement between selected object branch and selector. Unknown branches follow explicit protocol rules; never guess or skip an indeterminate width.

| Candidate vector | Expected |
|---|---|
| SEQUENCE: field numbers 10, 2; values A, B, four bits each | AB, declaration order |
| Count=0, empty list | Valid if SIZE permits |
| Count=2, only one complete element | Decode rejects |
| Count=1, object list has two elements | Encode rejects explicit count disagreement |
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
5. Distinguish CHOICE field reference, independent prefix and bounded lookahead; specify consumption ownership and avoid duplicate CASE declarations.
6. Distinguish explicit zero from absent BITS, WIRE_VALUE and CASE using descriptor presence; zero width is invalid. END=false and SEQUENCE=false are not valid enabling declarations.

These are expressibility gaps, not established Codec defects. Revise candidate options and positive/negative CI fixtures before the NAS profile. Do not change production code or freeze definitions.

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

<a id="length-domain"></a>
### Units and attainable sizes (S, proposed)

A constraint selects abstract values. The encoding rule maps a selected value to occupied bits. A use binds a form and a containing region. Keep these three inputs separate.

| ASN.1 construct | Information available before encoding | Additional evidence for wire size |
| --- | --- | --- |
| BOOLEAN, INTEGER range, ENUMERATED | Values and alternatives | Representation, mapping and field width |
| BIT STRING, OCTET STRING | SIZE in bits or octets | Alignment, padding and sharing |
| SEQUENCE OF | SIZE in elements | Count mapping, progress and element sizes |
| SEQUENCE | Components and presence | Order, guards, shared bits and extension boundary |
| CHOICE | One selected alternative | Selector ownership and alternative framing |

Use X.680 (02/2021) §§51.4, 51.5.4 and 51.8 for range, SIZE and inner constraints. Keep X.682 relations with their governing objects. An integer range of 0..255 permits a two-octet representation. A SIZE of 2 elements can consume 3 octets when their sizes are 1 and 2.

For each direction, take the union over reachable selections. Sum disjoint spans only within a feasible selection. For example, the alternatives of lengths 1 and 3 leave a hole at 2. Their interval is a safe bound only. A shared selector is charged once. Preserve the distinction between absent and present with zero content. A delegated or extensible suffix needs a size contract before an exact maximum can be inferred. See [wire measurement](encoding-rules.md#length-measurement).

<a id="joint-domain"></a>
### Joint reachability (T, proposed)

Fix a profile, direction, occurrence, active guards and enclosing region. A physical capacity counts representable units. An allowed set also imposes the applicable specification. A reachable size requires a complete assignment, including siblings and delegated values. A maximum requires an upper bound and a member at that bound. State whether the witness covers framing, external syntax or a complete procedure.

Write A(k) for attainable octet lengths with k logical items. For independent elements, start at A(0) = {0} and add one allowed element length per step. When one element represents several items, advance by its decoded multiplicity. Carry the selector, remaining budget and any shared state across the step. Project away that state only after checking the parent. For example, two lists that share five octets and cost two per item can each hold two in isolation. They cannot both hold two. Keep the joint inequality.

An opaque dependency with only a lower bound permits a conditional ceiling. It supplies no existence witness. An empty active list, an absent field and an ignored suffix have different observations. See [measurement](encoding-rules.md#joint-region).

<a id="refine-u"></a>
### Use constraints and count projections (U1, proposed)

A use selects a subtype. Use [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en) CHOICE and WITH COMPONENTS to require an arm and exclude incompatible siblings. An optional subtree that is absent has no active child count. A present SEQUENCE OF with SIZE (0) is a value. A count field and a sequence length may use different units. Keep the identifier, the selected type and its constraints in the same [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) information object. Apply the [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) table or component relation after resolving its key. A single key cannot select two incompatible rows in the same scope. Keep an explicit policy for unknown keys.

For example, selecting the first of two arms of size 7 and 9 excludes size 9. Allowing either excludes 8. Another arm of size 9 stays excluded even if the size test passes. These are abstract constraints. They imply no ASN.1 transfer syntax. A use binding remains an authored fact unless the surviving object relation uniquely entails it.

For a region made entirely of complete items, an independently established positive value length excludes zero wire items. This implication fails with an independent header, padding, an opaque remainder or a bound obtained from that very SIZE. A retained list may still be empty after recovery. See [measurement](encoding-rules.md#wire-count-u).
