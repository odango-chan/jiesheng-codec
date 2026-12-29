> **Scope:** Source Descriptor/options/provenance contract and Load input boundary. Constructor execution and runtime semantics are owned by [semantic-contracts.md](semantic-contracts.md); do not duplicate or redefine them here.

# Schema Language, Descriptor, and Load Input Contract

[English](schema-contract.md) · [简体中文](schema-contract.zh-CN.md)

**Status:** design baseline, pending review  
**Date:** 2026-12-29

## Design scope

NAS is the primary design target. ASN.1 informs type and semantic naming, but NAS does not use BER. PFCP, GTP and PER are outside the current acceptance scope.

- [Generic execution semantics](semantic-contracts.md)
- [Grammar coverage and lowering](grammar-coverage.md)
- [NAS examples, Placement replacement and full audit](../../validation/nas/nas-schema-mapping.md)

The audit baseline is Schema 2.4.0 / Registry v8 (833 rules and 669 message field occurrences). Nested delegation boundaries, condition operand availability and final full mapping dispositions remain open. Candidate mappings are not verified conclusions. Placement remains a legacy-input mapping concept under audit, not a required new-language constructor. Production implementation and design freeze remain deferred.

**Part I: Schema authoring language**

This part defines Schema authoring rules. Examples are design drafts; compilation and protocol tests remain pending except for the stated CI checks.

## 1. Option naming and scope

Candidate convention: uppercase protocol options and framing names (BITS, M, C, O, TLV, LV_E); snake_case business fields. With definitions in package nas and messages in nas or a child package, prefer unqualified names after explicit import, e.g. `(BITS)` and `(M).TLV`. Other packages use qualified names. No custom syntax sugar.

CI verified: protoc 3.21.12; uppercase BITS and M.TLV; qualified/unqualified descriptor byte equality in nas and nas.fivegmm; unrelated package rejection. [CI evidence](https://github.com/odango-chan/jiesheng-codec/actions/runs/52433002744).

This result covers only the minimal POC, not the complete option catalog or editor semantic highlighting.

## 2. Fundamental semantics and ASN.1 mapping

Use ITU-T X.680 terminology for abstract types. Protobuf supplies object structure and language bindings. Type options supply semantics absent from native constructs. The protocol profile interprets encoding parameters. Naming alignment does not imply BER or PER encoding.

| ASN.1 type | Protobuf representation | Candidate type option | Encoding parameter examples |
|---|---|---|---|
| BOOLEAN | bool | BOOLEAN | BITS |
| INTEGER | uint32 / int32 / uint64 | INTEGER | BITS, range |
| ENUMERATED | enum | ENUMERATED | BITS, numeric mapping |
| BIT STRING | bytes | BIT_STRING | SIZE, bit order |
| OCTET STRING | bytes | OCTET_STRING | SIZE |
| NULL | empty message | NULL | profile-defined |
| SEQUENCE | message | SEQUENCE | DECLARATION_ORDER |
| SEQUENCE OF | repeated | SEQUENCE_OF | COUNT, BOUNDARY |
| CHOICE | oneof | CHOICE | SELECTOR, CASE |
| SET | message | SET | pending |
| SET OF | repeated | SET_OF | pending |

NULL, SET and SET_OF are terminology reservations, not current support commitments. Tagged optional NAS fields are not automatically ASN.1 SET. SIZE constrains abstract value size; it is not a wire LENGTH prefix. OPTIONAL, DEFAULT and M/C/O describe distinct abstract presence, default and protocol occurrence semantics. CONDITION, DELEGATE, BOUNDARY and T/L/V are encoding or protocol extensions, not ASN.1 basic types.

The existing [compilation fixture](fixtures/nas_options.proto) remains evidence for the previous syntax. The revised naming has not been compiled. Older option examples below are transitional and will be replaced, not a parallel normative syntax.

![ASN.1 abstract types](../../assets/schema/asn1-schema-layers.svg)

### 2.1 Authoring rules

Use standard Protobuf message, enum, oneof, repeated and explicit presence. Describe wire framing through typed nas custom options. Field numbers are not bit offsets. T/V/TV/LV/TLV/LV-E/TLV-E are framing combinations, not value types. M/C/O classify protocol occurrences, not object cardinality.

### 2.2 Example: plain 5GMM header

**Plain 5GMM header bit layout**

```mermaid
block-beta
columns 8
EPD["EPD · 8 bits"]:8
Spare["Spare · 4 bits"]:4 SHT["Security header type · 4 bits"]:4
MT["Message type · 8 bits"]:8
classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
class EPD,SHT,MT wire
```

The header fields are defined as follows.

```proto
message Plain5gmmHeader {
  uint32 extended_protocol_discriminator = 1 [(BITS) = 8];
  uint32 spare = 2 [(BITS) = 4];
  uint32 security_header_type = 3 [(BITS) = 4];
  uint32 message_type = 4 [(BITS) = 8];
}
```

The wire occupies three octets. The second octet has spare in its high nibble and security header type in its low nibble. The profile must still declare fixed-value constraints for EPD, spare and security header type; this example omits those constraints. Complete compilable examples for the other types remain open.


### 2.3 Semantic parameters and checks

The table specifies information required for each semantic family. A type, field option or profile may supply a parameter, but its source must be unambiguous. These are design requirements, not implemented option declarations. Load must not guess undeclared wire behavior.

| Semantics | Required information | Error and boundary coverage |
|---|---|---|
| Boolean / Integer / Enumerated | Width, signedness, numeric mapping | Unknown enum, range, zero presence |
| Bits / Octets | Bit count or length source, bit order | Truncation, padding, parent boundary |
| Sequence | Field order, termination | Overlap, omission, trailing data |
| Choice / Selector | Selector source, branch mapping, consumption ownership | Unknown selector, conflict, overrun |
| SequenceOf / Count | Element type, count source, termination | Zero count, no progress, count mismatch |
| Length / Boundary | Unit, width, inclusion, parent boundary | Overflow, truncation, remainder |
| Presence / Condition | M/C/O, recognition, predicate scope and purpose | Absence, unknown, forward dependency |
| Constraint | Operands, relation, direction, check point | Violation, unavailable operand |
| Delegate | Region, profile, local parameters, consumption contract | Unbounded, unsupported, consumption mismatch |

Defaults apply only when specified by the versioned contract. Protobuf defaults do not automatically become NAS wire defaults. Condition, length and selector dependencies must be available before use. Sections 3–8 define composition; sections 9–16 define Load checks.

### 2.4 ASN.1 type coverage and support scope

The catalog follows X.680 terminology without claiming complete ASN.1 implementation. Priorities below follow NAS needs; the full protocol audit determines actual requirements.

| Family | Types | Current scope |
|---|---|---|
| Basic values | BOOLEAN, INTEGER, ENUMERATED, BIT STRING, OCTET STRING | Define first |
| Composition | SEQUENCE, SEQUENCE OF, CHOICE | Define first |
| Other composition | SET, SET OF | Reserve; tagged unordered IEs are not automatically SET |
| Other basic values | NULL, REAL, OBJECT IDENTIFIER, RELATIVE-OID | No current support commitment |
| Strings | UTF8String, NumericString, PrintableString, IA5String, VisibleString, BMPString, UniversalString, etc. | No new constructor yet; analyze actual character sets and encoding contracts |
| Time | UTCTime, GeneralizedTime, TIME and date/time types | No new constructor yet; NAS time fields do not automatically use ASN.1 time encoding |
| Special types | EXTERNAL, EMBEDDED PDV, CHARACTER STRING, OID-IRI, RELATIVE-OID-IRI | Defer |
| Open types | Value types selected by a type identifier or context | Analyze explicit Selector or bounded Delegate only; no external procedure state |

### 2.5 Constraints and encoding parameters

| ASN.1 concept | Candidate representation | Boundary |
|---|---|---|
| Single value, value range | VALUE, RANGE | Does not determine wire width |
| SIZE | SIZE | Bits for BIT STRING, octets for OCTET STRING, elements for collections |
| OPTIONAL, DEFAULT | Native presence and explicit default contract | Distinct from M/C/O; defaults do not automatically determine wire omission |
| WITH COMPONENTS | Structured field constraints | Separate from conditional presence; define check point |
| FROM, PATTERN | Alphabet and pattern constraints | Defer until required by a protocol |
| Extension markers, set operations, table constraints | Reserve semantic mappings | No commitment to complete X.680/X.682 support |

BITS, LENGTH, COUNT, SELECTOR and BOUNDARY are encoding parameters. SIZE does not generate a length prefix. COUNT is not automatically a collection size constraint. Constraint violation and indeterminate boundary are distinct errors. Do not introduce synonymous options for the same semantics. Review concrete option types and field names together before compilation.

![SIZE versus LENGTH](../../assets/schema/size-length-comparison.svg)

Example: RAND has a fixed value size of 16 octets; TV framing does not generate L. A hypothetical TLV field may use an 8-bit length prefix and constrain the value to 4–16 octets. Lengths 3 and 17 are representable by the prefix but violate SIZE. This TLV is synthetic, not a specific NAS IE. COUNT and collection SIZE differ similarly: the former defines wire count, the latter constrains cardinality.

### 2.6 ASN.1 standards and shared SIZE constraint

| Standard | Design reference |
|---|---|
| X.680 | Abstract types and subtype constraints |
| X.681 | Information objects and open types |
| X.682 | General constraints and component relations |
| X.683 | Parameterization and reuse |
| X.690 | BER/CER/DER encoding |
| X.691 | PER encoding |

Under [X.680 (2021) §51.5.2–51.5.4](https://www.itu.int/rec/T-REC-X.680-202102-I/en), the parent type determines the SIZE unit.

| Type | SIZE unit |
|---|---|
| BIT STRING | bit |
| OCTET STRING | octet |
| SEQUENCE OF / SET OF | element |
| Character String | character, not octet |

The shared constraint currently proposes only fixed sizes and closed intervals. Zero is valid; both range endpoints must be explicitly present, with MIN no greater than MAX. Full ASN.1 set operations are deferred. LENGTH still requires an encoding unit. The logical bit count of BIT STRING cannot be inferred solely from its bytes container length.

Candidate definitions (not compiled):

```protobuf
message SizeRange {
  optional uint64 MIN = 1;
  optional uint64 MAX = 2;
}
message SizeConstraint {
  oneof constraint {
    uint64 FIXED = 1;
    SizeRange RANGE = 2;
  }
}
message OctetStringOptions {
  SizeConstraint SIZE = 1;
}
// FieldOptions extension, provisional number.
extend google.protobuf.FieldOptions {
  OctetStringOptions OCTET_STRING = 50011;
}
```

```protobuf
message AuthenticationParameterRand {
  bytes value = 1 [(OCTET_STRING).SIZE.FIXED = 16];
}
message VariableValue {
  bytes value = 1 [(OCTET_STRING).SIZE.RANGE = { MIN: 4 MAX: 16 }];
}
```

RAND is a real NAS example; VariableValue is synthetic. No second shorthand for fixed size is proposed. Existing BITS/OCTETS fixtures remain until coordinated migration and CI verification.

### 2.7 Shared numeric constraints and option layering

INTEGER's abstract domain is independent of wire width. Candidate integer constraints reuse fixed-value and closed-interval shapes. Signed and unsigned domains remain distinct to avoid truncating uint64 bounds to sint64. BOOLEAN needs only a Boolean fixed value. ENUMERATED constrains enum members; enum numbers are not automatically wire codes.

```protobuf
message SignedRange {
  optional sint64 MIN = 1;
  optional sint64 MAX = 2;
}
message UnsignedRange {
  optional uint64 MIN = 1;
  optional uint64 MAX = 2;
}
message IntegerConstraint {
  oneof constraint {
    sint64 SIGNED_VALUE = 1;
    uint64 UNSIGNED_VALUE = 2;
    SignedRange SIGNED_RANGE = 3;
    UnsignedRange UNSIGNED_RANGE = 4;
  }
}
```

![Option layering](../../assets/schema/type-option-architecture.svg)

| Type option | Abstract constraints | Independent encoding parameters |
|---|---|---|
| BOOLEAN | VALUE | BITS, Boolean code mapping |
| INTEGER | VALUE / RANGE | BITS, signed representation, bit order |
| ENUMERATED | Member set | BITS, explicit code mapping |
| BIT_STRING | SIZE | Bit order, logical bit count |
| OCTET_STRING | SIZE | LENGTH, BOUNDARY |
| SEQUENCE | Component constraints | Order, local boundary |
| SEQUENCE_OF | SIZE | COUNT, LENGTH, BOUNDARY |
| CHOICE | Branch constraints | SELECTOR, CASE |

Example: QFI has a 6-bit wire width. This represents 0–63 but does not establish that all values are protocol-valid. The abstract admissible domain requires independent protocol evidence. Synthetic negative examples: an unsigned 8-bit field with RANGE 4–16 can represent 3, but it violates the constraint; 256 cannot be encoded. Missing or reversed endpoints must be rejected at Load. This candidate covers only 64-bit integers, not the full ASN.1 INTEGER domain. Not compiled.

### 2.8 Native Protobuf and type option responsibilities

Do not duplicate structures already expressed by native syntax. Type options supplement protocol abstract semantics; encoding parameters remain independent. These are candidate decisions, not implemented features.

| Type | Native representation | Additional semantics |
|---|---|---|
| BOOLEAN | bool | Fixed value and code mapping only when needed |
| INTEGER | int32/int64/uint32/uint64/sint32/sint64 | Protocol domain, wire width and signed representation |
| ENUMERATED | enum | Explicit wire code mapping and unknown-value policy |
| BIT_STRING | bytes or shared wrapper | Logical bit count and trailing padding |
| OCTET_STRING | bytes | SIZE constraint; no redundant type declaration when unconstrained |
| SEQUENCE | message | Explicit wire order and field layout |
| SEQUENCE_OF | repeated | SIZE and wire termination |
| CHOICE | oneof | Selector and branch code mapping |

Native field numbers do not define wire order, IEI or selector values. Native repeated does not generate NAS Count. Native bytes does not generate NAS Length. Protobuf defaults are not protocol defaults. A message is not automatically a SEQUENCE; distinguish wrappers from message containers.

### 2.9 Basic type candidate examples

The following excerpts illustrate target syntax; unified option declarations have not been compiled. BITS is an independent encoding parameter, not duplicated inside INTEGER or BOOLEAN options. A shared Boolean wrapper is reusable but not mandatory for every bool field.

```protobuf
message Boolean {
  bool value = 1 [(BITS) = 1];
}
message NasKeySetIdentifier {
  Boolean tsc = 1;
  uint32 key_set_identifier = 2 [(BITS) = 3];
}
message AuthenticationParameterRand {
  bytes value = 1 [(OCTET_STRING).SIZE.FIXED = 16];
}
```

The NAS KSI excerpt contains a 1-bit TSC and a 3-bit identifier. The Boolean wrapper adds no NAS length or tag; 0/1 encoding is assumed here, pending the complete profile contract. RAND values of 15 or 17 octets violate SIZE. KSI value 8 exceeds the 3-bit representation; width alone does not establish protocol applicability of 0–7. These are structural excerpts, not complete NAS messages.

### 2.10 Layered type definitions and author extensibility

Keep core semantics minimal. Schema authors may freely define, compose and reuse types without mandatory predefined wrappers. A new type reducible to supported core semantics requires no Codec change.

![Type layers](../../assets/schema/schema-type-layers.svg)

| Layer | Responsibility | Owner |
|---|---|---|
| L0 | Standard native Protobuf syntax | Protobuf |
| L1 | Core options, constraints and encoding contracts | Codec |
| L2 | Reusable types such as Boolean and UInt3 | Schema authors or shared libraries |
| L3 | Protocol types and messages | Protocol schema authors |

Core options and reusable types must reside in separate files. Shared libraries are optional; authors may supply their own. The following layout is illustrative, not mandatory for every author.

```text
schema/
  core/
    options.proto
    constraints.proto
  common/
    types.proto
  nas/
    options.proto
    types.proto
    messages.proto
```

```protobuf
// common/types.proto (excerpt)
message Boolean {
  bool value = 1 [(BITS) = 1];
}
message UInt3 {
  uint32 value = 1 [(BITS) = 3];
}
// nas/types.proto (excerpt)
message NasKeySetIdentifier {
  Boolean tsc = 1;
  UInt3 key_set_identifier = 2;
}
```

Wrapper messages are not true typedefs. Python access remains ksi.key_set_identifier.value. Lower wrappers using explicit layout contracts, never name or single-field heuristics. Wrapping adds no implicit NAS tag, length or padding; explicitly declared encoding still applies. Load checks references, finite expansion, boundaries and constraint composition; reject unsupported or indeterminate layouts. Reuse must not introduce external procedure Context. Examples omit package/import; actual cross-package references follow standard Protobuf resolution. Not compiled.

### 2.11 Layered type POC and minimal layout semantics

[CI 52437163817](https://github.com/odango-chan/jiesheng-codec/actions/runs/52437163817) passed at commit 5019bea. The isolated fixture checks cross-file references, option resolution, nested wrapper references, SIZE.FIXED and Python object access. This does not establish NAS codec correctness.

WRAPPER and a single-field SEQUENCE can have identical wire layouts. If the object retains nesting and no extra flattening or conversion semantics are required, a separate WRAPPER constructor is unnecessary. The simplification candidate uses explicit SEQUENCE throughout; a wrapper is an ordinary author-defined single-field message. Do not infer layout from field count. Removing WRAPPER requires a comparative fixture and semantic contract review; the current POC retains it.

### 2.12 Separate file responsibilities from namespaces

Organize files by responsibility and packages by type visibility; they need not correspond. Reusable types and protocol definitions may occupy separate files in the same package. Prefer standard Protobuf name resolution and concise type names in protocol fields. Cross-file references still require explicit imports; importing a file does not import a namespace. Do not duplicate shared types or introduce syntax sugar to avoid qualification.

Candidate shared layout: core options and cross-protocol reusable types occupy package codec in separate files; NAS, PFCP and GTP occupy child packages of codec. Authors may define additional types in their own packages. Use fully qualified names when resolving collisions. Final package organization depends on CI verification.

```protobuf
// common/types.proto
package codec;
// Boolean and UInt3 definitions

// nas/types.proto
package codec.nas;
import "common/types.proto";
message NasKeySetIdentifier {
  Boolean tsc = 1;
  UInt3 key_set_identifier = 2;
}
```

This name-resolution excerpt omits syntax, core option imports and layout declarations; CI for this candidate is pending.

### 2.13 Unified core type option candidate

Parent-package short-name resolution (CI 52437773952) and the direct SEQUENCE option (CI 52437894178) passed. Separate WRAPPER and LAYOUT are no longer current candidates. Reusable types use explicit SEQUENCE and retain object nesting.

See [core/options.proto](fixtures/layered/core/options.proto) for the eight candidate declarations. BOOLEAN, INTEGER, BIT_STRING, OCTET_STRING and SEQUENCE_OF use FieldOptions; ENUMERATED uses EnumOptions and WIRE_VALUE uses EnumValueOptions; SEQUENCE uses MessageOptions; CHOICE uses OneofOptions and CASE uses FieldOptions. BITS remains independent of type constraints. Complete examples and CI checks are pending. Unknown enum policy, variable BIT STRING logical length, signed encoding, boundaries and the full Choice selector contract remain open.

### 2.14 Optional reusable library and fixed BIT STRING

The library belongs to the author reuse layer and adds no core constructors. See [bits.proto](fixtures/layered/common/bits.proto) for candidate Bit1–Bit8 definitions. Authors may define any supported width without mandatory predefined types.

| Type | Abstract semantics | Example |
|---|---|---|
| Boolean | Boolean value | true |
| Bit3 | Three-bit string | 101 |
| UInt3 | Unsigned integer | 5 |
| Octets16 | Fixed octet string | 16 octets |
| Spare4 | Protocol spare bits | NAS profile-defined |

Candidate fixed BIT STRING object representation: N logical bits occupy ceil(N/8) bytes, MSB-first and left aligned, with zero unused low bits in the last byte. Bit3 value 101 is A0, not 05. Only three logical bits are written to the wire, without object padding. Reject incorrect object length or nonzero padding. Variable-length strings require an independent logical length; byte length is insufficient. This object contract awaits review; CI checks declarations only, not codec execution.

### 2.15 Unified core type checks and semantic gaps

[CI 52438361936](https://github.com/odango-chan/jiesheng-codec/actions/runs/52438361936) checks Bit1–Bit8; [CI 52438483582](https://github.com/odango-chan/jiesheng-codec/actions/runs/52438483582) checks the unified eight-type [examples](fixtures/layered/nas/core_examples.proto). Both passed compilation and descriptor checks, not runtime correctness.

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

### 2.16 Enum mapping and integer representation contracts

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

### 2.17 BOOLEAN, BIT STRING and OCTET STRING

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

### 2.18 Execution contracts for composite types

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

### 2.19 Option declaration and semantic contract review

Compare the current [options.proto](fixtures/layered/core/options.proto) against §§2.16–2.18. Passing CI establishes compilation of existing declarations, not expressibility of open contracts.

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

## 3. Common types and reuse

**Registration Request shared octet (example at end of section)**

```mermaid
block-beta
columns 8
TSC["TSC"] KSI["Key set ID · 3 bits"]:3 FOR["FOR"] RT["Registration type · 3 bits"]:3
NG["ngKSI"]:4 REG["5GS registration type"]:4
classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
class TSC,KSI,NG wire
```

Standard Protobuf has no scalar type aliases. Common types can use message wrappers or enums. Declare wire width on internal fields or through typed occurrence options. A wrapper message does not automatically add a NAS length prefix.

| Type | Source representation | Wire contract |
|---|---|---|
| Boolean | bool or common message | Explicit width and truth mapping |
| Spare | Common fixed-width message | Fixed transmit value; independent receive policy |
| Integer | uint32/uint64 or common message | Width, range, signedness |
| Enumerated | enum | Numeric mapping and unknown-value policy |
| Bits | bytes or integer | Bit count, order and trailing padding |
| Octets | bytes | Fixed or bounded length |

Type definitions:

```proto
message Boolean {
  bool value = 1 [(BITS) = 1];
}
message Spare4 {
  uint32 value = 1 [(BITS) = 4];
}
message NasKeySetIdentifier {
  Boolean tsc = 1;
  uint32 key_set_identifier = 2 [(BITS) = 3];
}
message RegistrationTypeAndKsi {
  NasKeySetIdentifier ng_ksi = 1;
  Boolean follow_on_request = 2;
  uint32 registration_type = 3 [(BITS) = 3];
}
```

The final structure illustrates the Registration Request shared octet: ngKSI in the high nibble and registration type (including FOR) in the low nibble. Expand wrapper types in internal field order. Spare4 transmit-zero constraints, receive policy and explicit bool presence rules remain to be specified. This example has not been compiled with protoc and does not change the production Schema.

## 4. NAS framing and occurrence classification

**T/L/V framing (V width depends on the IE)**

![NAS T/L/V](../../assets/protocols/nas/nas-tlv-layout.svg)

T identifies type, L gives length, and V carries the value. Framing belongs to a field occurrence, not its reusable value type. The same value type may use different framing in different messages.

| Format | T | L | V boundary |
|---|---|---|---|
| V | None | None | Fixed width or explicit local layout |
| TV-1 | High nibble | None | Low nibble |
| TV | 1 octet | None | Known fixed width |
| LV | None | 1 octet | L octets |
| TLV | 1 octet | 1 octet | L octets |
| LV-E | None | 2 octets | L octets |
| TLV-E | 1 octet | 2 octets | L octets |

L excludes T and L itself. Extended lengths use network byte order. The IE contract limits legal lengths; prefix capacity alone does not establish validity. Normalization must distinguish TV-1 from ordinary TV.

M, C and O classify protocol occurrences. M is not Protobuf required; C does not imply prohibition when its predicate is false; O may carry a condition reference. Define wire recognition separately from logical relations.

Candidate shorthand examples (Mobile Identity in Registration Request and RAND in Authentication Request, shown separately, not complete messages):

```proto
message RegistrationRequestExcerpt {
  MobileIdentity mobile_identity = 1 [(M).LV_E = true];
}
message AuthenticationRequestExcerpt {
  AuthenticationParameterRand rand = 1 [(O) = { TV: 0x21 }];
}
```

RAND has a fixed 16-octet V; TV adds no length field. A candidate positive vector is 21 followed by 16 value octets; a missing value octet must be rejected. Mobile Identity LV-E bounds its child region with a two-octet length. Types and extension declarations must be defined with the final profile; compilation and protocol tests have not been run. The condition chapter owns concrete C predicate syntax; no additional option is invented here.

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

## 10. CoreSyntax lowering

Sections 2–8 define the source language. The table specifies semantic information required after Load, not a second source language or execution constructor catalog. See [semantic-contracts.md](semantic-contracts.md) for execution semantics.

| Family | Required concepts |
|---|---|
| Primitive | fixed-width bits, octets, bounded integers, byte sequences |
| Sequence | ordered steps and explicit end |
| Length | fixed, prefixed, derived, bounded child region |
| Count | fixed, field-derived, marker/end-bounded repetition |
| Choice | oneof/alternative selection and discriminator |
| Presence | occurrence class, object presence and wire evidence |
| Condition | typed predicates, dependency sources and execution purpose |
| Scope | current instance, parent/ancestor, repeated instance identity |
| Nested | child message/value layout with parent boundary |
| Delegate | bounded payload handoff with explicit contract |
| Dispatch | deterministic message/IE selection |

Add a constructor only for reusable wire semantics that existing constructors cannot express compositionally.

## 11. Load contract for conditions and presence

### 11.1 One declaration, separate decisions

A protocol table classifies an information element at one occurrence. Protobuf describes whether the object can distinguish absence from zero. The wire layout identifies the actual occurrence. All three facts can describe the same field.

| Question | Evidence retained at Load | Invalid inference |
|---|---|---|
| How does the protocol classify it? | Preserve occurrence Presence, version and clause. Expand shorthand only under an explicit source contract. | Neither `optional`, a tag nor a condition reference determines the class. |
| When is inclusion required or prohibited? | Record sender and receiver evidence, predicate, logical relation and scope separately. | Requiring a field when a condition holds does not establish that it is forbidden otherwise. |
| How is it recognized? | Record the fixed position, tag, selector or bounded layout decision. | A logical relation supplies no length and grants no permission to read the next octet. |
| Who evaluates it? | Record purpose, readiness and dependency sources. | Neither `EXECUTABLE` nor `BOTH` alone creates a layout branch. |

### 11.2 Lowering and rejection

Preserve the typed expression, target path, rule identity and dependency availability point. Record message direction separately from Encode/Decode scope. The base Codec executes only rules with an explicit wire purpose and facts derivable from the current message or value. Preserve `SEMANTIC_ONLY` in full. It reads no external state, moves no cursor and selects no branch.

Distinguish absence, present zero, unknown, malformed and contradictory states. Unknown cannot stand for false. Load rejects a mapping if the object cannot represent a required distinction. Forward dependencies require a specified safe pre-read or shadow value. Only checks that do not affect parsing may wait until before commit. Load rejects a plan if framing remains ambiguous or depends on procedure state.

[Lowering §6.1](grammar-coverage.md) maps conditional relations. [Execution §4.6](semantic-contracts.md) owns presence decisions. [NAS mapping §4.1.3](../../validation/nas/nas-schema-mapping.md) gives protocol instances.

### 11.3 Candidate shorthand for a classified field

A versioned source profile may combine a presence class, framing and a rule reference in a typed field option. Normalize them into the separate decisions of §11.1. Use the declared extension identity and type. No new runtime operation follows from the spelling.

For fields covered by the shorthand, Load requires exactly one class and one explicit framing alternative. Reject conflicting declarations, empty alternatives and unresolved references. Preserve explicit zero separately from absence. The profile specifies which classes require a reference. References alone never select a class. Keep the candidate isolated from existing source contracts under §23.

## 12. Load contract for lengths, counts, and boundaries

Every rule defines unit, width/range, origin, prefix/header/trailer inclusion, enclosing boundary, overflow behavior, zero/max behavior, and whether terminal omission is allowed.

A nested region receives an explicit bounded region. It cannot read/write beyond its parent. Count- and marker-driven repetition require a strict progress argument. A repeated step that can succeed without consuming input or reducing a finite count must be rejected or otherwise bounded by a proved rule.

## 13. Layout lowering acceptance criteria

Section 8 defines Placement replacement. This section specifies Load acceptance criteria for layout lowering.

Load must establish unique boundaries, complete branches, exactly-once field execution, order, non-overlapping ownership and Encode/Decode boundary correspondence. Reject ambiguity. Never scan remaining bytes to guess trailers.

See [NAS mapping](../../validation/nas/nas-schema-mapping.md) for individual mappings and audit status.

## 14. Oneof and shared discriminator

Distinguish the structured value's selected alternative from the wire discriminator. Specify discriminator bits, shared-octet ownership, legal absent/zero alternatives, unknown alternative behavior, branch boundaries, Encode selection, and Decode selection/consumption.

Shared-octet ownership uses explicit bit ranges and bit order. Updating one range preserves all disjoint ranges.

## 15. Delegated payloads

Delegation is allowed only with a known handoff boundary. Specify exact region, required profile and parameters derived from the current value or region (no external procedure state), consumed-byte ownership, error propagation, resource accounting, and raw-byte retention/re-emission requirements. Unsupported or unbounded delegation is rejected.

## 16. Load outcomes

Load returns either an immutable plan with a supported-construct manifest and source provenance, or a typed error identifying source location and failed contract. Static contradictions and unsupported required constructs are rejected during Load. Dynamic facts are checked at Decode/Encode, with proof that the check precedes use.

## 17. Required design artifacts

Before freezing the source contract:
1. constructor-by-constructor grammar and typed parameters;
2. inventory of NAS-required constructs and source representations;
3. separate PFCP preliminary inventory;
4. source-to-plan preservation relation;
5. positive/negative examples for each constructor;
6. unsupported forms and rejection points;
7. Rust-facing representation contract and a complete acceptance-test specification for the declared scope. Tests are executed after implementation is authorized. An optional Lean representation may be added later; it is not a design-freeze or Rust-start gate.

A protocol descriptor is an instance of the generic language. If NAS and PFCP need different meanings for a construct, split it or parameterize its semantics explicitly; do not hide the difference in profile-specific runtime branches.

## 18. Schema, design, and runtime synchronization

The versioned DescriptorSet and typed custom options are the source representation of the accepted Schema contract; generated artifacts are derived and must be reproducible. For each wire-affecting option, maintain a stable requirement/construct ID and map it to:
- the protocol clause and contract version;
- the source descriptor field/extension/registry entry;
- the normalized CoreSyntax constructor and its static well-formedness rules;
- independent Encode/Decode/Reject/Resource semantics;
- the logical invariants and review evidence (optional Lean theorem mapping may be added later);
- the Rust loader/compiler and execution functions;
- positive, negative, malformed, and boundary test IDs.

A Schema change that alters wire meaning requires a design and semantic-model review before runtime implementation. A Rust branch that interprets an option not documented here is a contract defect, not an implicit extension. Unknown wire-affecting options must fail closed until explicitly specified. Update this mapping whenever the descriptor format, option names/types, defaults, or normalization rules change.

## 19. Detailed Load and normalization contract

The constructor grammar and its complete direction-specific mathematical semantics are specified in [semantic-contracts.md](semantic-contracts.md) §§1–4. That document defines typed identities and values, explicit presence/knowledge states, coordinate frames, bounded regions, Load preservation, and per-constructor Encode/Decode/rejection/resource behavior.

The Schema contract remains the authority for what source metadata must be represented. The semantic companion explains how accepted source constructs are interpreted by the generic model. Neither document permits an implementation branch to introduce undocumented wire semantics. Both remain proposals pending independent review.

## 20. Worked example: Wire and contiguous layout

The low-level design contract is [Wire Primitives, Primitive Fields, and Sequence](wire-primitives-design.md). It defines the NAS source bit-coordinate conversion, canonical internal BitPos, bounded reads/writes, the initial 1..=64-bit numeric field profile, shared-octet ownership, cursor transitions, Sequence tail behavior, Rust API shape, and WIRE-001..WIRE-020 acceptance cases.

The NAS source coordinate and internal coordinate are deliberately different types. Schema coordinates are one-based octet plus LSB-numbered bit 1..8; the normalized ProfilePlan uses zero-based absolute MSB-first BitPos. Convert once during Load and retain provenance. Do not let Rust runtime code reinterpret source coordinates on every access.

## 21. Whole-design acceptance versus optional formalization

A locally complete constructor is not an implementation gate. Rust implementation starts only after the complete generic design is coherent, cross-document consistent, independently reviewed, and accepted by the Owner.

Lean definitions and T0–T8 theorem proofs are optional future assurance. They are not prerequisites for completing or reviewing the engineering design. The source-to-plan mapping remains mandatory: every wire-affecting option must have a typed meaning or fail closed.

A new NAS/PFCP message that uses already-supported constructs requires Schema conformance evidence. It does not require a new hand-written proof of the entire engine.

## 22. Existing NAS Schema baseline and change minimization

### 22.1 Baseline

The first real source instance is copied into `examples/NAS/`. Its exact source commit and schema identity are recorded in [examples/README.md](../../../examples/README.md).

| Item | Pinned value |
|---|---|
| Upstream commit | `73b5a7cba27c92217933cec87d414cf408812888` |
| Local snapshot path | examples/NAS/schema/ |
| Schema version | 2.4.0 |
| Local custom options | examples/NAS/nascodec/v1/nas_options.proto |
| Rule registry | v8 / 833 rules |
| Messages | 58 (37 5GMM + 1 security wrapper + 20 5GSM) |
| IE definitions | 177 structurally complete |
| Content rows / IE occurrences | 669 / 427 |
| DescriptorSet | Not included in the vendored source snapshot |
| Descriptor SHA-256 | Not applicable to the source-only snapshot |
| Structural verification | PASS 10017 / FAIL 0 / SKIP 73 / PARTIAL 0 |

This is a structurally comprehensive Schema, not a completed Codec runtime. The package records three INCOMPLETE rules and 258 external-context presence conditions marked SEMANTIC_ONLY. Full NAS binary Decode/Encode is not implemented there. Its rights status remains review-required. Historical structural audit data is retained in references/formal-verification. See the local [NAS Schema snapshot](../../../examples/NAS/README.md), [copied source files](../../../examples/NAS/schema/), and [provenance register](../../../examples/README.md).

### 22.2 Mapping before modification

The generic design must be tested against the existing Schema before changing that Schema. Create a source-to-CoreSyntax mapping for every wire-affecting custom option, message/field metadata item, and rule payload in the 833-rule registry. Include conditions, external-context dependencies, layout steps, length/count derivation, Placement, delegation, consistency, fixed/spare/shared bit regions, discriminators, and direction-specific rules.

Classify each item as: (1) directly represented; (2) represented after deterministic, lossless Load normalization; (3) requiring a new generic construct or precise extension; (4) intentionally delegated with known boundary; (5) explicitly unsupported/incomplete and rejected fail-closed; or (6) a verified Schema defect.

Do not infer support from the existence of an option field or successful Load. A rule kind is supported only when its Load, Decode, Encode, rejection, resource, and composition semantics are defined.

### 22.3 Minimal-change policy

Schema First starts with wire semantics and checks the source against them. Propose source corrections for errors, ambiguity, competing definitions and missing executable boundaries. Record the defect and migration impact even when Load can work around it. Do not redesign it to fit the first CoreSyntax proposal or a preferred Rust representation. Do not create a parallel NAS schema, duplicate rule catalogue, or message-specific Codec description.

Change the pinned local Schema snapshot only when the mapping audit proves a missing normative requirement, an unrepresentable semantic distinction, ambiguity/contradiction that cannot be resolved by lossless normalization, or a verified Schema correctness/provenance defect.

Before proposing a change, document the protocol clause, exact affected descriptor/rule, current representation, whether normalization preserves the contract, narrowest sound correction, compatibility impact, and required evidence updates. Preserve compatibility only if the corrected semantics permit it. Keep source corrections and local snapshot refreshes as separate, explicitly authorized reviews. Do not silently edit the pinned example.

### 22.4 Schema is a conformance fixture, not the generic language

NAS is the first real-world conformance fixture. It helps discover missing generic semantics. It does not define the names or internal structure of the generic engine. The generic model must preserve valid NAS semantics without NAS-specific branches. PFCP must be inventoried independently to test whether the same constructs remain protocol-neutral.

## 23. Schema Language contract boundary

The Schema Language is a versioned source-description contract. It consists of the accepted Protobuf Descriptor subset, typed Custom Options, Registry schemas and reference rules, Profile declarations, provenance metadata, and compatibility rules. It is not identical to any one protocol Schema instance and is not the CoreSyntax grammar.

The contract must specify:
- accepted Protobuf field types, cardinalities, explicit-presence forms, oneof and nesting rules;
- each Custom Option's stable identity, type, legal attachment points, required/optional status, default semantics, and version;
- Registry key uniqueness, payload typing, reference resolution, ordering, and version compatibility;
- Profile selection and the exact association among DescriptorSet, Options, Registry, and protocol baseline;
- unknown extension preservation and fail-closed classification;
- static validation and reproducible generated-artifact identity.

Classify changes correctly. A new message/field expressed by existing description capabilities changes a Schema Instance. A reusable Option or Registry semantic changes the Schema Language/Contract and requires versioning and review. A new CoreSyntax constructor changes the generic engine language and requires a separate generic-sufficiency argument. These are not interchangeable changes.

NAS and NEWNAS must be loaded as separate SourceContracts. The pinned NEWNAS snapshot is Schema 2.2.0 / Registry v6 for NewNAS 6G UL/DL Cooperation Protocol v0.5; the pinned NAS snapshot is Schema 2.4.0 / Registry v8 for 3GPP TS 24.501 V19.6.2. Their Options, common types, and Registries must never be mixed. See examples/README.md for exact provenance and include roots.

