# Schema language design

Define naming, ASN.1 mapping, Protobuf representation and author extensibility. See [Type system](type-system.md) for execution contracts and [Language–Rust–formal assurance correspondence](language-implementation-proof.md) for the mapping into implementation and proof obligations. Original section identifiers are retained during migration.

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

The existing [compilation fixture](../generic-codec/fixtures/nas_options.proto) remains evidence for the previous syntax. The revised naming has not been compiled. Older option examples below are transitional and will be replaced, not a parallel normative syntax.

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

See [core/options.proto](../generic-codec/fixtures/layered/core/options.proto) for the eight candidate declarations. BOOLEAN, INTEGER, BIT_STRING, OCTET_STRING and SEQUENCE_OF use FieldOptions; ENUMERATED uses EnumOptions and WIRE_VALUE uses EnumValueOptions; SEQUENCE uses MessageOptions; CHOICE uses OneofOptions and CASE uses FieldOptions. BITS remains independent of type constraints. Complete examples and CI checks are pending. Unknown enum policy, variable BIT STRING logical length, signed encoding, boundaries and the full Choice selector contract remain open.

### 2.14–2.19 Type semantics and review

Moved to [Type system](type-system.md), the authoritative source for these sections.

## Inferred entry and occurrence roles (candidate N)

A type describes an abstract value. A field occurrence determines its wire role. A bounded region is an execution property, not a new ASN.1 type. SEQUENCE, SEQUENCE OF, CHOICE and typed length/count relationships provide the default structure. A reference alone does not specify an independent region, a public entry, or an opaque handoff.

Derive the entry set and occurrence bindings from message framing, list element types, selected alternatives, typed references and exact local boundaries. Use declaration order only within its proven region. A fixed-width leaf may be inlined; a typed child with an independent boundary remains a child even if its old entry reference is absent. Do not infer an outer IE role from the type name or from a historical registration list. A type used in both roles has two occurrence bindings.

Retain an explicit typed fact where the source does not uniquely determine the wire effect: nonlocal length carrier, shared selector octet, non-default length width, tagged dispatch, lookahead, explicit expansion, exceptional presence, unsupported or delegated domain. These are candidate semantic facts, not a requirement to retain their old spellings. Never infer sender or receiver policy from SIZE alone.

See [the full NAS M→N inventory](../../validation/nas/nas-schema-mapping.md#m-n-audit). This is PROPOSED; the number of generated plans is not the number of author-written declarations.

## Redundant facts versus missing semantics (candidate O)

PROPOSED. X.680 (2021) clauses 49 and 51 constrain abstract values and component presence; X.682 describes table/component relations; X.692 separates encoding controls. These are conceptual precedents, not a claim that NAS uses BER/PER/ECN. See [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en), [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en), [X.692](https://www.itu.int/rec/T-REC-X.692-202102-I/en).

A semantic fact has one authoring owner. Use SIZE for abstract extent with an explicit unit, typed LENGTH/COUNT for measurements, and a selector object set for type and framing. Put the physical carrier width, bit ownership and tag representation in encoding rules. A numerical range does not determine the width of its carrier. Two encodings of the same subtype may have different widths. A selector key range does not determine whether the key is supplied by a sibling or a new wire octet.

Distinguish derivation from relocation. Remove a supplementary fact only if independent existing inputs uniquely determine it. Preserve support status until the corresponding boundary and domain are proved. Do not remove a declarative predicate when optimizing its execution schedule. The [N→O fact ledger](../../validation/nas/n-o-facts.csv) proposes one actual duplicate removal and 21 relocations (two with open dependencies), plus two retained support facts. No new free-form layout language is proposed.

A bound used for measurement must identify the owner, unit and target. Separate a table's informative range from a normative constraint. Require independent authority for each inferred constraint. For an open type, distinguish the set of admitted keys, the subset selecting a wider length field and the phase transition between lists. The three sets need not coincide. An unknown key can be skipped only with a proven extent.

## P · Typed ownership (PROPOSED)

A component reference identifies a member of one enclosing type. A profile may annotate a field with a measured octet source or a carrier, a CHOICE with its selector encoding, and a SEQUENCE with a bounded prefix or two ordered lists. Keep support metadata on the owning type. Resolve references by declaration identity, including the enclosing type. A numeric field tag here is a source reference. It contributes no wire bits.

The [P witness](../../validation/nas/nas-schema-mapping.md#o-p-audit) uses experimental PB options. Count explicit annotations, embedded tables and generated backend hints separately. Reducing the number of auxiliary files establishes no lower bound on the information a profile must supply.
