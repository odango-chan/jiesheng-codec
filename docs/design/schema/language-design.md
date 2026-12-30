# Schema language design

Define naming, ASN.1 mapping, Protobuf representation and author extensibility. See [Type system](type-system.md) for execution contracts and [Language–Rust–formal assurance correspondence](language-implementation-proof.md) for the mapping into implementation and proof obligations. Original section identifiers are retained during migration.

<a id="language-v1-convergence"></a>
## 0. Language V1 convergence and scope

The Language must express the declared protocol requirement domain without ambiguity. It must provide composable semantics and deterministic compilation. A correct explicit declaration is sufficient. A shorter equivalent spelling is an authoring improvement, not a Language acceptance condition.

Classify findings as expressiveness gaps, generic semantic/compilation defects, protocol-profile defects, or authoring-only improvements. Resolve the in-scope correctness blockers or state justified support exclusions. Defer authoring-only changes. Keep syntax counts, declaration counts, semantic coverage and physical plan size separate.

Review the complete Language, Type System, Encoding Rules, Semantic Contracts, Compilation Design and Runtime contracts before requesting V1 freeze. NAS evidence supports NAS-scoped adequacy; other protocol claims require their own evidence. Freeze requires independent overall review and explicit Owner acceptance. Reopen frozen syntax or semantics only for an evidenced expressiveness gap or semantic counterexample. See [proof layers](../../verification/formal/formal-verification.md#assurance-layers).

[Recommended Schema syntax · proposal U](#scalar-author) · [Rule links and CHOICE · proposal V](#rel-author) · [Removing NAS.F · W proposal](#field-author) · [Rule keys and SIZE · K proposal](#keys-author) · [Single-source Registry · G proposal](#rg-author) · [Active lists](#rp-author) · [Unit rows](#cu-author)

<a id="asn1-principle"></a>

## Language design principle · ASN.1 terminology and declarative constraints

**Decision.** For every type, component, constraint and reusable definition, start with its set of abstract values. Reuse the ASN.1 definition and name when the meaning matches. Describe the supported subset explicitly. Introduce the smallest protocol-neutral extension only after a concrete protocol case exposes a difference. Keep protocol-specific facts in the Profile. This principle applies to the entire Language. The option shapes and new bindings below remain **PROPOSED**.

1. **Declare once.** Protobuf is the authoring format. Use native structure first. Add typed options only for missing information. ASN.1 notation here specifies meaning for review. Keep one source of truth and one path to CoreSyntax IR.
2. **Preserve the level.** A constraint restricts values at its declared owner. Layout determines which bits are consumed. The receiving Profile determines recovery. A default, a tag or a list size cannot silently supply any of the other decisions.
3. **Check equivalence before naming.** Compare presence, units, order, multiplicity, unknown values and direction. For each difference record a witness, the missing information, the owning layer and the rejection point. Reuse an existing expression whenever it preserves those observations.
4. **Keep execution internal.** Authors declare allowed values and necessary wire facts. Load derives checks, counters and their schedule. A new spelling alone introduces no constructor, runtime callback or protocol branch.

Use [the vocabulary audit](#asn1-audit), [type examples](type-system.md#asn1-values), [the presence example](encoding-rules.md#presence-subtype) and [Load checks](compilation-design.md#constraint-admission) together. NAS remains the first test of expressiveness.

## 1. Option naming and scope

Use standard ASN.1 spelling in prose, for example `BIT STRING` and `SEQUENCE OF`. In Protobuf option identifiers replace spaces with underscores, as in `BIT_STRING` and `SEQUENCE_OF`. Keep `oneof`, `repeated` and `optional` in native syntax. Use snake_case for business fields. Names such as `Bit3` and `UInt3` belong to the reusable type library. A type name implies no layout.

Use uppercase for typed options and framing names. After explicit import, prefer short names such as `(BITS)` and `(NAS.M) = { form: TLV }` where they resolve uniquely. Qualify ambiguous or unrelated packages. See §2.12 for the layered package candidate. The following CI evidence uses the earlier nas package.

CI verified: protoc 3.21.12; uppercase BITS and M.TLV; qualified/unqualified descriptor byte equality in nas and nas.fivegmm; unrelated package rejection. [CI evidence](https://github.com/odango-chan/jiesheng-codec/actions/runs/52433002744).

This result covers only the minimal POC, not the complete option catalog or editor semantic highlighting.

<a id="support-authoring"></a>

### 1.1 NAS-R06 · Declaring coverage · PROPOSED

Use the versioned source binding once. Its default `Full` covers every declared entry and operation with the specified outcomes. A separate `Restricted` revision names its parent, retained entries and excluded cases. Each case identifies the root, use site, traffic direction, operation, selector predicate, decision point, reason and source rule. Reference existing typed facts and CaseIds. No second field catalogue, new Protobuf keyword, caller flag or inferred fallback is implied.

For example, one entry may retain the absent case and the clear flag case while excluding the set flag case on Decode. Encode needs its own binding. A missing typed implementation cannot authorize opaque delivery. See [support semantics](semantic-contracts.md#support-domain) and [Load](compilation-design.md#ld-u).

## 2. Fundamental semantics and ASN.1 mapping

Use ITU-T X.680 terminology for abstract types. Protobuf supplies object structure and language bindings. Type options supply semantics absent from native constructs. The protocol profile interprets encoding parameters. Naming alignment does not imply BER or PER encoding.

| Abstract type | Protobuf | Type option | Value constraint or relation | Wire facts |
| --- | --- | --- | --- | --- |
| BOOLEAN | bool | BOOLEAN | Single value | BITS, code mapping |
| INTEGER | uint32 / int32 / uint64 / int64 | INTEGER | Single value, range | BITS, representation |
| ENUMERATED | enum | ENUMERATED | Declared members | BITS, WIRE_VALUE |
| BIT STRING | bytes + logical length if variable | BIT_STRING | SIZE in bits | Bit order, extent |
| OCTET STRING | bytes | OCTET_STRING | SIZE in octets | Fixed extent or LENGTH / BOUNDARY |
| SEQUENCE | message | SEQUENCE | Ordered components, presence | Layout, dependencies |
| SEQUENCE OF | repeated | SEQUENCE_OF | SIZE in elements, WITH COMPONENT | COUNT or bounded end |
| CHOICE | oneof | CHOICE | One selected alternative | Selector, CASE, consumption owner |

NULL, SET and SET_OF are terminology reservations, not current support commitments. Tagged optional NAS fields are not automatically ASN.1 SET. SIZE constrains abstract value size; it is not a wire LENGTH prefix. OPTIONAL, DEFAULT and M/C/O describe distinct abstract presence, default and protocol occurrence semantics. CONDITION, DELEGATE, BOUNDARY and T/L/V are encoding or protocol extensions, not ASN.1 basic types.

The [earlier fixture](../generic-codec/fixtures/nas_options.proto) and [layered fixture](../generic-codec/fixtures/layered/core/options.proto) test different option versions. The [audit](#asn1-audit) identifies the differences. Compilation of either fixture does not establish coverage of this design.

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
  option (SEQUENCE) = true;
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
| SEQUENCE | Field order, termination | Overlap, omission, trailing data |
| CHOICE / Selector | Ordered typed key components, case predicates, framing, branch or receive action, span owner | Missing component, ambiguous key, conflicting framing, overrun |
| SEQUENCE OF / COUNT | Element type, source, admissible interval per case, termination and owner of the remainder | Forbidden zero, count mismatch, ambiguous end, no progress |
| Length / Boundary | Unit, width, inclusion, parent boundary | Overflow, truncation, remainder |
| Presence / Condition | M/C/O, recognition, predicate scope and purpose | Absence, unknown, forward dependency |
| Constraint | Operands, direction, owner, projection, bounded path, predicate and check point | Wrong instance, unavailable operand, violation or unbounded traversal |
| Delegate | Region, profile, local parameters, consumption contract | Unbounded, unsupported, consumption mismatch |

Defaults require an explicit versioned contract. Resolve condition, length and selector dependencies before use. See [composition](encoding-rules.md) and [admission](compilation-design.md).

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

<a id="asn1-audit"></a>

#### 2.4.1 Language-wide vocabulary audit · PROPOSED

Scope covers the eight core types in §2, constraints, composition, name resolution and the two option fixtures. References use the 02/2021 editions of [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en), [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en), [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) and [X.683](https://www.itu.int/rec/T-REC-X.683-202102-I/en). A matching term establishes neither an implemented option nor acceptance of all forms allowed by the standard.

**Reuse in the abstract model**

| Reference | Adopted meaning | Authoring consequence |
| --- | --- | --- |
| X.680 §§18–20, 22–23, 25–26, 29 | The eight type names in §2 and their value categories | Use `SEQUENCE OF` for ordered repetition and `CHOICE` for one active alternative. Preserve duplicates in a list. |
| X.680 §§49–51.5 | Single value, contained subtype, value range and `SIZE` | Name reusable subsets. Restrict the base type at a use site. `VALUE`, `FIXED` and `RANGE` are Protobuf representations of these ideas. |
| X.680 §25, §51.8 | `OPTIONAL` permits omission. `PRESENT` and `ABSENT` can restrict a permitted choice of presence. | Apply `WITH COMPONENTS` to named members. Use `WITH COMPONENT` for every list element. See the [SI6LLA example](encoding-rules.md#presence-subtype). |
| X.680 §50 | `UNION`, `INTERSECTION`, `EXCEPT` and `ALL EXCEPT` operate on values in a common parent domain. | Preserve nesting. A restriction on a field intersects its type domain. An exclusion uses its left operand, or the parent domain for `ALL EXCEPT`. |

**Map only the matching part**

| Reference | Reusable concept | Limit or extension |
| --- | --- | --- |
| X.680 §§13–16, §25.5, X.683 | Definitions, references and parameterization | Use Protobuf imports and qualified types. A nested header retains its path. `COMPONENTS OF` would expand components. Defer expansion and general type parameters. |
| X.680 §§19, 22 | Named numbers and named bits | Optional vocabulary for documentation and display. Names alone cannot constrain the domain, assign a wire code or permit trimming significant zeros. See [examples](type-system.md#asn1-values). |
| X.680 §25.12 | `DEFAULT` gives omission the specified abstract value. | Require this equivalence before using the term. Preserve observed absence separately where needed. Never infer a default from a Protobuf scalar getter. |
| X.681 §§9–14 and X.682 §10 | Information objects, table constraints and component relations | [§2.6.2](#object-sets) proposes a finite subset. General information object notation remains deferred. |
| X.682 §11 | `CONTAINING` and `ENCODED BY` describe encoded contents. | Reserve these names for matching contents constraints. The latter requires an object identifier. An opaque payload, a Profile reference or a delegate name alone supplies no such guarantee. |
| X.682 §9 | `CONSTRAINED BY` introduces a user-defined constraint. | The [EBI projection](encoding-rules.md#match-authoring) needs a typed project definition. A standard keyword cannot define the traversal. |

**Keep the existing project terms**

| Layer | Terms | Reason |
| --- | --- | --- |
| Wire | `BITS`, `WIRE_VALUE`, `COUNT`, `LENGTH`, `BOUNDARY`, `END` | Width, code, count source, length coverage, region and stopping point are independent of the value set. `END` here refers to the local region. |
| Selection | Selector, `CASE`, `CONDITION`, dispatch | X.680 §30 selection types reference a named alternative's type. They do not read a discriminator or schedule a conditional field. |
| Profile | M/C/O, T/L/V, IEI, duplicate and recovery policies | X.680 §31.2 tags and ASN.1 extension markers cannot specify NAS framing, repetition or recovery. A tagged collection alone justifies neither `SET` nor `SET OF`. |
| Execution | `DELEGATE`, opaque bytes, cursor, budget, `CountWhere` | Bind the source to the existing plan and failure contracts. Authors declare the payload and its boundary. |

#### 2.4.2 Fixture reconciliation · PROPOSED

Compare the two fixtures in §2 with the following target. Keep the pinned inputs unchanged. Version the translation explicitly. An ambiguous or lossy translation blocks admission.

| Existing spelling | Target and review decision |
| --- | --- |
| `OCTETS = 16` | Use `OCTET_STRING.SIZE.FIXED = 16` for a fixed octet value. Retain a separate length contract if the original also delimits input. |
| `SEQUENCE = DECLARATION_ORDER` | The layered fixture uses `SEQUENCE = true` for ordered structure. Preserve the source order explicitly. |
| `SELECTOR` on a oneof | Use `CHOICE` for the value and retain selector metadata. The layered offset/width pair covers only the simple probe. Composite selection remains an open binding. |
| `SEQUENCE_OF.BOUNDARY = END` | `SEQUENCE_OF.END = true` can express termination at a known local end. Keep a separate enclosing region. A simultaneous count and length requires both checks. |
| `SIGNED_RANGE`, `UNSIGNED_RANGE`, `MIN`, `MAX` | Keep signedness and explicit endpoints. These field names carry concrete numbers. ASN.1 `MIN` and `MAX` denote unspecified endpoints under §51.4.4. Missing options cannot stand for those bounds. |

### 2.5 Constraints and encoding parameters

| ASN.1 concept | Candidate representation | Boundary |
|---|---|---|
| Single value, value range | VALUE, RANGE | Does not determine wire width |
| SIZE | SIZE | Bits for BIT STRING, octets for OCTET STRING, elements for collections |
| OPTIONAL, DEFAULT | Native presence and explicit default contract | Distinct from M/C/O; defaults do not automatically determine wire omission |
| WITH COMPONENT, WITH COMPONENTS | All items, or named fields and alternatives | See §2.6.1 for the difference from a wire presence condition |
| FROM, PATTERN | Alphabet and pattern constraints | Defer until required by a protocol |
| Extension markers, general set algebra, table constraints | Defer forms outside §§2.6.1–2.6.2 | No commitment to complete X.680/X.682 support |

BITS, LENGTH, COUNT, selector metadata and BOUNDARY describe the wire. A SIZE constraint supplies no prefix. Keep a value violation distinct from an indeterminate boundary. Review each option's type and attachment point before compilation. Avoid aliases for the same meaning.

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

The shared SIZE option currently proposes fixed sizes and closed intervals. Zero is valid. Both numeric endpoints must be present with MIN no greater than MAX. LENGTH still needs an explicit encoding unit. The bytes container alone cannot determine BIT STRING logical length.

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
  option (SEQUENCE) = true;
  bytes value = 1 [(OCTET_STRING).SIZE.FIXED = 16];
}
message VariableValue {
  option (SEQUENCE) = true;
  bytes value = 1 [(OCTET_STRING).SIZE.RANGE = { MIN: 4 MAX: 16 }];
}
```

RAND is a real NAS example; VariableValue is synthetic. No second shorthand for fixed size is proposed. Existing BITS/OCTETS fixtures remain until coordinated migration and CI verification.

<a id="declarative-constraints"></a>

### 2.6.1 One declarative constraint model · PROPOSED

Declare the permitted values of a type or a particular use of that type. A reusable type can have stricter constraints at a request site. Keep one source declaration in typed Protobuf options. The [ASN.1 examples](encoding-rules.md#match-authoring) describe its meaning for review. They require no second input file or expression parser.

| ASN.1 reference | Meaning in this proposal | Candidate option mapping |
| --- | --- | --- |
| `SIZE (0..15)` | Bound the size of the value to which it is attached | `SIZE.RANGE = { MIN: 0 MAX: 15 }` |
| `WITH COMPONENT` | Every element of this list satisfies the nested constraint | `WITH_COMPONENT` |
| `WITH COMPONENTS`, `PRESENT`, `ABSENT` | Restrict named components or alternatives | `WITH_COMPONENTS`, `PRESENT`, `ABSENT` |
| `UNION`, `INTERSECTION`, `EXCEPT`, `ALL EXCEPT` | Combine admissible value sets within one parent domain | `UNION`, `INTERSECTION`, `EXCEPT`, `ALL_EXCEPT` |
| `CONSTRAINED BY` | Apply a declared constraint to a typed projection of occurrences | `CONSTRAINED_BY` with a projection and the same `SIZE` node |

[ITU-T X.680 (02/2021) §§50–51](https://www.itu.int/rec/T-REC-X.680-202102-I/en) defines the value-set notation. [X.682 (02/2021) §9](https://www.itu.int/rec/T-REC-X.682-202102-I/en) supplies the user-defined constraint notation. The projection rule is a versioned project definition. Bind its owner, repeated path, item subtype and size in typed data. A comment, a type name alone or an arbitrary callback cannot supply this binding.

For nested repetitions limit the initial proposal to the two shapes in §7.1 of Encoding Rules. For ordinary components see [presence restrictions](encoding-rules.md#presence-subtype). For integers see [finite domains](type-system.md#asn1-values). General set expressions remain deferred. `CountWhere`, saturation limits and exit timing belong to the plan. Wire `COUNT` and `LENGTH` keep their existing roles.

Use an explicit partial specification (`...`) when other components must remain unrestricted. In a full specification, omitted components that can be constrained absent are implicitly absent. For a SEQUENCE, name components once in declaration order. For a CHOICE, at most one alternative can be required present. See X.680 §§51.8.6–51.8.10.

<a id="object-sets"></a>

### 2.6.2 One declared relation for Dispatch and CHOICE · RV-06/07 · PROPOSED

**Decision.** Declare which typed keys admit which targets once per binding. Derive the lookup and the value check from the same rows. Retain separate evidence for how to acquire the key, how to consume the payload and which object to publish. This proposal covers finite, closed sets at a fixed revision.

| Role | Author declares | Derived responsibility |
| --- | --- | --- |
| Registry | Named object set, class, revision, rows and their provenance | Resolve the subset applicable to this use. Preserve unrelated rules separately. |
| Selector | Ordered bindings from typed components to key columns | Obtain evidence in the current scope. A relation alone reads no bits. |
| Dispatch | A relation whose target is an entry or a scoped IE | Compile C4 with a target index and a handoff boundary. |
| CHOICE | A relation whose target is a local alternative | Compile C4 and check the selected `oneof` member. A receive action may produce no value. |

**Standard meaning.** [X.681 (02/2021) §§9–14](https://www.itu.int/rec/T-REC-X.681-202102-I/en) describes the information object class, objects, object sets, associated table and field types. A type field gives an open type. A finite set of permitted types can be represented by a closed Protobuf union only after a checked mapping to members. A member number, a payload type and a key remain distinct identities.

[X.682 (02/2021) §§10.1–10.21](https://www.itu.int/rec/T-REC-X.682-202102-I/en) distinguishes a simple table constraint on one column from a component relation selecting compatible rows. The following abstract fragment assumes body types supplied by the enclosing module. It omits wire framing and the protected envelope. Decimal codes correspond to the [NAS cases](../../validation/nas/nas-schema-mapping.md#relation-cases).

```asn1
NAS-ENTRY ::= CLASS {
    &epd INTEGER,
    &mt INTEGER,
    &Body
}

NasEntries NAS-ENTRY ::= {
    { &epd 126, &mt 65,  &Body RegistrationRequestBody } |
    { &epd 126, &mt 86,  &Body AuthenticationRequestBody } |
    { &epd 126, &mt 88,  &Body AuthenticationRejectBody } |
    { &epd 46,  &mt 194, &Body EstablishmentAcceptBody } |
    { &epd 46,  &mt 201, &Body ModificationRequestBody }
}

PlainMessage ::= SEQUENCE {
    epd  NAS-ENTRY.&epd  ({NasEntries}),
    mt   NAS-ENTRY.&mt   ({NasEntries}{@epd}),
    body NAS-ENTRY.&Body ({NasEntries}{@epd,@mt})
}
```

The EPD selects a family. The allowed message types then depend on EPD. The body must agree with both. Testing three columns independently would accept the tuple (126, 86, AuthenticationRejectBody). The relation rejects it. No column is declared `UNIQUE` here. In X.681 that keyword identifies an individual field. The project checks the tuple within its scope.

**Limits of reuse**

- In this subset the referenced components use value fields of the same class and set. Resolve `@epd` from the outermost textual structure and `@.id` from the innermost enclosing SEQUENCE or SET. Do not search by name across live frames. A reference cannot reach another alternative of the same CHOICE.
- Under §§10.17–10.18 an absent referencing component satisfies the relation alone. A present one requires its referenced components. Independent presence constraints still apply. An unread key is unavailable evidence, never proof of absence.
- For a constrained type field, §10.21 requires one selected row when an identifier field is referenced. Otherwise multiple rows can satisfy the standard. The executable subset requires one effective decision before any dependent read. Physical order, masks, width, direction, error handling and inverse encoding require [project bindings](encoding-rules.md#relation-binding).
- The existing Registry also carries length, presence and other rules. Extract only relations backed by typed fields. Preserve their references to those rules. Do not convert the whole Registry into CHOICE declarations or add an ASN.1 parser.

<a id="registry-derivation"></a>

### 2.6.3 Deriving constraints from Registry rules · PROPOSED

Distinguish three questions in every source migration. Can the declared relationship be restated as a standard value constraint? Can the relationship be inferred from a type without the original predicate? Can a redundant source be retired without changing execution? Record evidence for each question separately. The [NAS audit](../../validation/nas/nas-schema-mapping.md#registry-asn1) answers the first and identifies limited order evidence for the second.

Let P mean that the target is present and C mean that its declared condition holds. Evaluate only on known facts. Use X.680 §§50–51.8 to combine typed subsets at the common owner.

| Relationship | Allowed values | Witness distinguishing the relation |
| --- | --- | --- |
| Necessary only | `¬P ∨ C` | C can hold with the target absent. |
| Sufficient only | `¬C ∨ P` | P can hold when C is false. |
| Biconditional | `(P ∧ C) ∨ (¬P ∧ ¬C)` | Both mismatches fail. |

**Registration Request.** In [the T3512 binding](../../../examples/NAS/schema/nas_rules.proto#L19716-L19757) a supplied timer requires both other fields. The reduced ASN.1 view uses illustrative payload types. The tags distinguish the three optional components in this example only.

```asn1
TimerView ::= SEQUENCE {
    mico  [0] INTEGER OPTIONAL,
    t3324 [1] INTEGER OPTIONAL,
    t3512 [2] INTEGER OPTIONAL
}
AllowedTimerView ::= TimerView (
    WITH COMPONENTS { ..., t3512 ABSENT }
    UNION
    WITH COMPONENTS { ..., mico PRESENT, t3324 PRESENT }
)
```

Five of eight presence masks pass. Requiring equivalence would lose the case where both prerequisites are present but the timer is absent. This relation limits values. It cannot decide when to consume a tagged IE. Retain the original predicate as provenance until [equivalence and execution checks](../../verification/formal/formal-verification.md#registry-proof) close.

For alternative selection prefer an [object set](#object-sets) only after establishing the typed key, same-row membership and missing-key policy. For a partial component restriction, preserve unmentioned alternatives. Treat `CONSTRAINED BY` as a way to name a remaining project obligation. Its presence alone never counts as direct derivation.

<a id="layout-surface"></a>
### 2.6.4 Minimum declarations for layouts and counts · PROPOSED

Use SEQUENCE for ordered components. Use SEQUENCE OF with SIZE for list cardinality (X.680 §51.5). A reduced view of the NR CGI list illustrates the boundary. The item below abstracts its internal bit layout.

```asn1
NrCgiView ::= OCTET STRING (SIZE (8))
NrCgiList ::= SEQUENCE (SIZE (1..300)) OF NrCgiView
```

SIZE alone leaves the count prefix unspecified. In the [NAS binding](../../validation/nas/nas-schema-mapping.md#layout-count-audit) an unsigned 16-bit prefix counts the emitted items. Bind it once to the list. Expose the derived count only under the existing assertion contract. A trailing list without a count needs a certified end or an explicit termination rule.

| Author intent | Declaration surface |
| --- | --- |
| Mandatory sequence or typed child | Use type order and the unique child binding. Generate the local schedule when [recovery](encoding-rules.md#layout-recovery) succeeds. |
| Single counted list | State bounds once. Bind a count source, width and list. Generate the default count equation. |
| Operation selects content | Use the existing selector rows with list or constant, guard and continuation. |
| Physical structure | Retain explicit placement, shared ownership, length measurement, region or marker policy as applicable. |

No new keyword is proposed. Preserve stable IDs in compiled evidence even when the author omits a redundant step list. These examples do not change the external Protobuf grammar.

<a id="child-declaration"></a>
### 2.6.5 Calling a child type · PROPOSED

An ordinary typed member may omit a repeated child layout ID when the selected type supplies its own unambiguous nested binding. Reuse it at the current occurrence. A field that imports an IE value must identify the value contract and the enclosing length owner. Do not import the outer tag or length a second time. Preserve explicit bindings that govern only a list element or one alternative.

Ask three questions independently. Which declaration authorizes the child? How does this occurrence end? Which value domains still belong to external contracts? Type names and a unique Registry search hit alone supply none of these guarantees. See [encoding](encoding-rules.md#child-extent), [admission](compilation-design.md#ld-child-scope) and [NAS examples](../../validation/nas/nas-schema-mapping.md#child-scope-audit). The audit labels introduce no author keywords.

<a id="extent-binding"></a>
### 2.6.6 One binding for LENGTH, COUNT and BOUNDARY · PROPOSED

Declare one relation per use site and selected case. Name the measured value or region once. Associate its wire fields, units, owner and next action with that target. Omit facts uniquely implied by the type and an admitted encoding profile. Preserve independent evidence for each quantity.

| Author declares | Compiler derives |
| --- | --- |
| SEQUENCE OF and SIZE | Permitted cardinality of that particular value projection. |
| LENGTH with unit, origin and inclusion | Encode measurement and Decode bound when the same region is certified. |
| COUNT with source and optional table | Wire code, logical count and physical repetition target for the chosen row. |
| BOUNDARY with scope and continuation | A checked endpoint or a counted return. Infer an exact end only when ownership is unique. |

**Example.** This X.681 fragment shows selected rows for a compressed run. The key is the pair of kind and code. The last row is a receive alias. The first and second rows illustrate how the same code can select different physical counts.

```asn1
COUNT-ROW ::= CLASS {
    &kind INTEGER,
    &code INTEGER,
    &logical INTEGER,
    &physical INTEGER,
    &send BOOLEAN
}

CountExamples COUNT-ROW ::= {
    { &kind 0, &code 2,  &logical 3,  &physical 3, &send TRUE } |
    { &kind 1, &code 2,  &logical 3,  &physical 1, &send TRUE } |
    { &kind 1, &code 15, &logical 16, &physical 1, &send TRUE } |
    { &kind 1, &code 31, &logical 16, &physical 1, &send FALSE }
}
```

Use [same-row constraints](#object-sets) on the abstract projections. The two count columns and the send flag are relation data. They add no wire fields. Author the canonical rows and accepted receive aliases once. Encode selects a unique permitted inverse. For a compressed run keep the logical count as an input or derive it from an independently validated expanded value. Reject an ambiguous inverse.

**Complete binding example.** Consider a length-prefixed value containing a sequence of partial lists. The rows below are review notation for declarations already available to the author. The count map is the proposed addition to the encoding profile.

| Target | Declaration | Inferred handoff |
| --- | --- | --- |
| IE value | LENGTH in octets after the prefix, SEQUENCE OF partial lists | BOUNDARY at the checked value end. |
| Partial list | CHOICE by kind, COUNT from the same header via the object set | Next partial at the selected body's actual return. No second length. |
| Kind 0 or 1 | One PLMN followed by the selected physical number of 3-octet TACs | Code 2 yields 13 or 7 octets including the header. Both represent 3 logical entries. |

SIZE constrains values. X.681 supplies the object set and X.682 relates columns. The profile fixes bit placement, measurement origin, composite-key uniqueness, receive limits and continuation. Leave those facts explicit wherever the encoding contract does not determine them.

The [encoding contract](encoding-rules.md#extent-rules) supplies wire effects. The [complete NAS cases](../../validation/nas/nas-schema-mapping.md#extent-audit) include ignored and reserved codes. These are design examples. No new author keyword, external Protobuf option or general expression evaluator is introduced.

<a id="placement-binding"></a>
### 2.6.7 Deriving a suffix · PROPOSED

Use the declared SEQUENCE order when the encoding rules bind it to wire order. A variable child returns the next position. A shared group advances once. Neither field numbers nor object iteration establish this order. Use an X.681 object set for a finite relation and X.682 constraints to relate its columns. For example, a selector and checked local remainder may select one of (absent, absent), (present, absent), (present, present) for two unit fields. Encode selects by the supplied field pattern instead. Reject the fourth pattern in this example.

The relation supplies admissible combinations. The profile supplies wire widths, direction, end ownership and [receive policy](encoding-rules.md#tail-action). Do not infer permission to discard from OPTIONAL, SIZE or extensibility. No new keyword is proposed.

<a id="placement-exit"></a>
**Authoring decision.** Omit independent Placement syntax for the [audited ordered suffixes](../../validation/nas/nas-schema-mapping.md#placement-matrix). Keep the profile's declaration of widths, masks and scope. An unresolved count or receive action must remain explicit. Adding a positional keyword would not resolve those facts. No compatibility frontend is required. [C7 is absent from the candidate](semantic-contracts.md#six-layout).

<a id="optional-projection"></a>
### 2.6.8 Optional values and validation scope · PROPOSED

Keep OPTIONAL and the distinction between Absent and Present. Declare the field once. Specify evidence for both operations, the bounded owner and any containing value constraint. The compiler derives the [C4 result map](semantic-contracts.md#basis) from this information. The author need not write a Boolean tag, an empty alternative, a callback or an assertion node. The absence of a value never implies an unrecognized key.

For a flag followed by an optional number, a clear flag allows absence, while a set flag requires the number even when it is zero. If the flag is transmitted, its declared owner still reads or writes it. A completed-value constraint may reject a conflicting pair. It cannot supply a flag that is unavailable when deciding whether to read the number. See [admission](compilation-design.md#ld-basis).

<a id="parameter-source"></a>
### 2.6.9 What an author must declare · PROPOSED

Declare the selector evidence, length unit and origin, constrained value relation, repeat stop, recovery permission and required output order where they affect the protocol. Leave branch addresses, iteration counters, cost sites, coverage maps and rollback machinery to Load and the runtime. A value constraint cannot install a reader or a recovery action. For example, a declaration that limits a projected list to one value says nothing about consuming a second framed occurrence. The receive policy must independently authorize that consumption.

The [parameter closure check](compilation-design.md#ld-param) adds no executable author extension. An unsupported relationship needs an explicit design review. Neither an embedded script nor an old Schema rule is a fallback.

<a id="quant-derive"></a>
### 2.6.10 Derivation by evidence · PROPOSED

An author supplies protocol facts once, directly or via a versioned binding. Use the supported [constraint vocabulary](#declarative-constraints) within the existing source language. No extra ASN.1 input, generated rule IDs or execution script is required. For each parameter distinguish a static result, a generated runtime calculation with explicit prerequisites, and an author decision. A smaller plan does not remove a fact from the third column.

| Domain | Derive statically or generate after the listed evidence | Require from author or Profile |
|---|---|---|
| SelectorSpec | A closed object set and component relation can generate reachable rows, check collisions and build an inverse where unique. A declared flag relation can generate a Boolean projection. | Key source, bit ownership, namespace, precedence, direction, unknown treatment and any canonical alias. A value CHOICE alone supplies no tag. |
| BoundarySpec | SIZE and units give admissible extents. A fixed octet count gives an exact span. With wire order and a unique child return, derive the next cursor. Measure a present value on send. | Unit mapping, determinant representation, byte order, origin, inclusion, exactness and permission for residual loss. A range alone is no prefix. |
| ExitCheck | Lower supported WITH COMPONENT(S), presence, range or set constraints to guarded tests. For an upper bound m on a specified projection derive saturation at checked m+1. | Owner, direction, physical versus effective projection, failure mapping and semantics of any external constraint. Do not infer a read order from a postcondition. |
| RepeatSpec | SEQUENCE OF gives an element type. Intersect declared count ranges and case constraints. Derive a minimum width or progress bound when available. | Count encoding or stop evidence, marker ownership, occurrence ranks, recovery and treatment of incomplete tails. SIZE on kept values cannot define physical attempts. |
| ResultBinding | Resolve field identity, cardinality, explicit presence capability and typed slot shape. From a declared order derive a checked permutation of eligible occurrences. | Alias resolution, output order, duplicate policy, replay guarantees and distinctions the adapter must preserve. A default scalar cannot prove absence. |

A static computation must be unique across all admitted interpretations of its inputs. A dynamic computation needs a unique value at its actual phase. When two legal alternatives still share the available evidence, require a discriminator or exclude the case. For example a fixed three-octet optional field has a known width but its presence may still be undecidable. See [the measured cases](../../validation/nas/nas-schema-mapping.md#quant-nas).

<a id="budget-author"></a>
### 2.6.11 Optional fields and cost · PROPOSED

Declare presence, dependencies, and when a shape is known. An absent result can require work even when it consumes no bits. Equivalent spellings of the same normalized declaration must reach the same [logical requests](semantic-contracts.md#budget-contract) under one cost version. No field option selects a cheaper schedule. A table specialization is a [Load decision](compilation-design.md#ld-budget).

<a id="schedule-language"></a>
### 2.6.12 Schedule independence · PROPOSED

The author supplies dependencies, presence, bounds and the phase when each fact becomes available. Do not expose [A/B/C](compilation-design.md#ld-schedule) through a Schema option. Two optional fields may share an existing fact. Field adjacency alone cannot authorize an early read. If a later guard uses the first body's result, preserve that dependency even when both fields have fixed width.

<a id="presence-author"></a>
### 2.6.13 Authoring directional presence · PROPOSED

For each [presence relation](semantic-contracts.md#presence-contract), identify the target, active parent, fact source, direction and intended effect. Record evidence for required and forbidden cases separately. For example, an outer optional tag may be required for a sender with a matching selector. The tag remains optional for receive diagnosis. A bit inside its value can still determine the exact width of a mandatory child. The same condition text cannot stand in for all three declarations. Preserve current Protobuf field numbers and option meanings. No new syntax is accepted here.

<a id="joint-author"></a>
### 2.6.14 Derived presence · PROPOSED

Declare a selector and its alternatives once. If a presence predicate repeats the same comparison, retain its source identity and derive its evaluation from the authorized selection. A sender restriction needs its own implication. A length validates an extent only within the named unit and scope. A count of zero can select an empty SEQUENCE OF. Preserve that distinction from an unselected arm. A sample with no observed alternative cannot authorize a narrower declaration. See [joint checks](compilation-design.md#ld-joint).

<a id="extent-author"></a>
### 2.6.15 Authoring a measured region · PROPOSED

State the measurement unit, prefix, covered value and any selector that changes width. Associate a count with its list and logical-to-physical mapping. Let declaration order supply the next sibling when the previous child has a proved end. Derive capacity checks from enclosing extents. Keep protocol maxima, local ignore policy and optional arm activation explicit. A zero-length arm can carry meaning even when it has no encoded body. [Compilation](compilation-design.md#ld-extent)

<a id="rebuild-author"></a>
### 2.6.16 Omitting redundant bodies · PROPOSED

A declaration can name a relation and request a versioned default. Preserve its owner, role, unit, identity and use-site bindings. Require explicit opt-in. A missing import or unresolved reference remains an error. A plain SEQUENCE can supply order. A CHOICE supplies alternatives. A SEQUENCE OF supplies an element type. Each still needs its encoding decisions. Keep selectors, exceptional minima, named measured fields and stop conditions where defaults lose information.

A coherent authoring form binds a measurement to a named sibling. A positional replacement can silently move when another sibling is inserted. Keep that representation internal to the [source comparison](../../validation/nas/nas-schema-mapping.md#rebuild-nas). The [loader](compilation-design.md#ld-rebuild) expands before verification. No new public keyword or message field number is approved here.

<a id="syntax-author"></a>
### 2.6.17 A compact field declaration · PROPOSED

Use the [ASN.1 vocabulary](#object-sets) for abstract relations. Keep the native [Protobuf oneof](https://protobuf.dev/programming-guides/proto3/#oneof) for storage alternatives. Bind a single typed key relation to the group. An absent member, an explicit unknown alternative and an ignored occurrence are distinct. A repeated component needs its own occurrence and completion rules. Do not collapse independent optional fields to a oneof merely because a constraint rejects multiple values. That change can discard the evidence needed to detect the error.

The [NAS proposal](../../validation/nas/nas-schema-mapping.md#syntax-pb) uses [custom options](https://protobuf.dev/programming-guides/proto2/#customoptions) with a common parameter type. Select at most one field extension. M, C and O supply mandatory, conditional and optional presence in the source contract. F attaches parameters without asserting a presence category. Native optional controls host presence. Keep it independent. Uppercase names are qualified by the imported package. A number on the right of a field name remains its PB tag.

**Expansion defaults for this revision.** Count declaration slots from one. A group occupies one slot. An explicit order replaces the slot number for that field alone. It does not shift later slots. Keep original reserved numbers. Infer the ordinary condition link from a unique typed target. Join aliases separately. No target match supplies no link. Multiple matches require disambiguation. Require a resolved guard where the field contract demands one.

* Form and role use the [encoding map](encoding-rules.md#syntax-encoding). Keep source and role presence explicit. A length or count link defaults the source to derived. An explicit source wins. Default a repeated field to an optional list and a framed field to no repetition. Apply the supplied multiplicity last. UNSET restores absence.
* The parameters `layout`, `count`, `length`, `width`, `tail`, `delegate` and `check` name typed rules. A tail link also marks variable position. `counted_by` is a sibling field. A selector defaults to the current owner and sibling scope. An explicit origin supersedes it. Only ancestor selection imports the named ancestor. Keep member codes independent of field numbers.
* Preserve declaration presence even for false or zero. Reject conflicting carriers, unsupported combinations and invalid scopes during [loading](compilation-design.md#ld-syntax). The candidate option fields are separate from the public message fields. The new option package and numbers require review before adoption.

<a id="inherit-author"></a>
### 2.6.18 Type defaults, shared headers and site overrides · PROPOSED

A type provides reusable facts about a value. A site binds that value to its carrier. A prefix is a named set of parameter assignments on existing fields. Its selection is explicit at the message. Preserve the field names, tags, labels, types, groups and reservations. The [compiled NAS example](../../validation/nas/nas-schema-mapping.md#inherit-pb) keeps the public header flat. No field-name convention triggers inclusion.

* Inherit a missing endpoint only from the selected type in the same unit and region. Preserve a supplied zero. A constraint on the type remains binding. Report a conflicting source interval independently. An override cannot extend physical capacity.
* Keep form, identifier, tag width decisions, occurrence conditions, placement and error policy bound to the occurrence. A unique observed form provides evidence for review. It creates no default for future uses.
* Keep type defaults separate from a value-level ASN.1 DEFAULT. Omitted authoring metadata implies neither a value nor field absence. Distinguish an absent option, an inherited value and an explicit suppression in the source map.

The [field option](#syntax-author) remains the carrier of local arguments. In the NAS trial `option (NAS.PREFIX) = MM` selects the common prefix. Use `(NAS.M) = { form: LV }` for a mandatory length-prefixed site with inherited endpoints. The alternative `(NAS.M).LV` needs a different option definition. Retain the compiled form here. Do not introduce a wrapper class to express bit width. See [Load](compilation-design.md#ld-inherit).

<a id="surface-author"></a>
### 2.6.19 Selecting a PB authoring surface · PROPOSED

A surface is a spelling of the same typed parameters. Hold [defaults](#inherit-author), protocol policy, public field declarations and the rule registry fixed. The [NAS comparison](../../validation/nas/nas-schema-mapping.md#surface-nas) uses three mutually exclusive import environments. The letters here are local to this comparison.

| Surface | Syntax for the same binding | Contract |
|---|---|---|
| A | `(NAS.O) = { form: TLV iei: 0x20 }` | One aggregate. Write form at the framed site unless a selected prefix supplies it. |
| B | `(NAS.O).TLV = { iei: 0x20 }` | Path selects a typed arm. INNER marks an unframed presence role. F uses the body directly. A single F parameter uses a dotted leaf. |
| C | `(NAS.O) = TLV, (NAS.IEI) = 0x20` | Independent extensions. INNER records presence without framing. No presence extension means no declared role. |

Recommend **A** for new declarations after review. Keep native scalar, enum, repeated and oneof syntax. Choose zero or one field extension. Keep an empty role marker when the role itself is meaningful. Write the frame first, then its identifier, local bounds, bit coordinates and rule references. Use one space between properties. Wrap long aggregates at property boundaries. Zero, false and UNSET require explicit presence when overriding a default. A prefix never consumes a field number.

B shortens many framed sites. A single form in a single aggregate makes a duplicate visible to the tested compiler. Separate dotted assignments can erase the earlier choice on readback. C repeats the namespace for each attribute. Treat B and C as experiments. Do not mix packages with overlapping extension numbers. Never expose a new value wrapper solely to spell a bit width. The profile owns names and the [compiler](compilation-design.md#ld-surface) owns rejection and versioning.

<a id="bit-author"></a>
### 2.6.20 Static bit allocation · PROPOSED

Keep [aggregate A](#surface-author). A profile can opt a complete, anchored record into one allocation direction. This selects **positions at compilation**. It never changes the significance of a value or authorizes a read. With no selection, declaration order supplies no coordinates. Keep existing unlocated fields under their layout contract.

* LOW allocates from the least significant free end of an octet. HIGH allocates from the most significant end and can continue across octets. The [encoding rules](encoding-rules.md#bit-encoding) define anchors and barriers.
* Use the [typed width contract](type-system.md#bit-types). Omit an empty parameter-only option when the record and scalar type determine everything. P preserves empty presence markers. See [the two exceptions in U](#scalar-author).
* An explicit anchor includes an octet. In this profile a missing MSB at an anchor means bit 8. A predicted slot omits both coordinates. Reject a lone MSB. Keep order separate from field numbers and from the runtime presence pattern.

The [NAS experiment](../../validation/nas/nas-schema-mapping.md#bit-nas) adds one message extension. Its spelling and number are experimental. A change of direction, order or width invalidates the affected owner and its use sites. Review the resolved layout diff before migration.

<a id="scalar-author"></a>
### 2.6.21 Recommended Schema syntax · U · PROPOSED

Use [aggregate A](#surface-author) with [static allocation P](#bit-author). U extracts common parameters and permits two scoped omissions. Start with native proto3 declarations. Keep names, numbers, reserved intervals, presence, order and real oneof groups. The following complete IE uses the trial imports. See [compiled examples and migration costs](../../validation/nas/nas-schema-mapping.md#scalar-nas).

```protobuf
syntax = "proto3";
package ca.protocol.nas.v1;

import "nascodec/v1/nas_options.proto";
import "nas_compact.proto";
import "nas_scalar.proto";

message NasKeySetIdentifier {
  option (nascodec.v1.nas_ie) = {
    name: "NAS key set identifier"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.32"
    table: "9.11.3.32.1"
    value_min_octets: 1
    value_max_octets: 1
    repetition: NAS_IE_REPETITION_NOT_REPEATED
  };
  option (NAS.PACK) = LOW;

  uint32 nas_key_set_identifier = 1 [(BITS) = 3];
  bool tsc = 2;
  reserved 3 to 22;
}
```

**Choose the value type first.** BOOLEAN maps to `bool`. The unsigned INTEGER subset uses `uint32` or `uint64`. ENUMERATED uses `enum` with a separate code policy. OCTET STRING uses `bytes`. A BIT STRING backed by bytes also needs a logical bit count and padding policy. Use `string` only with a defined text encoding. Keep Boolean and BitN as design notation. Wrapper messages would change assignment and presence. See [type and constraint rules](type-system.md#scalar-types).

| Structure | Declaration | Additional evidence |
|---|---|---|
| SEQUENCE | `message` | Declaration order within the layout. Field numbers identify PB members. |
| SEQUENCE OF | `repeated` | Element layout, progress, repetition and an independent stop condition. |
| CHOICE | `oneof` | Effective selector, code domain, scope, branch window and unknown case. A synthetic optional group supplies no selector. |
| Open dispatch | [Object set](#object-sets) | Unique key and result type. A component relation binds the governing instance. Keep opaque and ignored outcomes distinct. |
| Constraints | [Typed predicates](#declarative-constraints) | Resolve field targets and direction in the Registry. Preserve necessity, sufficiency, diagnostics and applicability separately. |

**Choose at most one field option.** Import the public definitions in package `ca.protocol`. Use the short name in a descendant package when unique. Otherwise qualify it. The NAS package owns the frames and roles. Read the rows in order.

| Decision | Spelling | Admission |
|---|---|---|
| Fully determined | bare | Native field, [inherited header](#inherit-author), proven packed slot or one of the two omissions below. |
| Protocol presence | `(NAS.M)`, `(NAS.C)`, `(NAS.O)` | Mandatory, conditional or optional at this use. Put all local overrides inside the same aggregate. |
| Width only | `(BITS) = 3` | Positive bit width of an unsigned integer or enum in a verified packed record. |
| Common placement or bounds | `(WIRE) = { at: 5 bits: 10 }` | Nonempty subset of `at msb bits lo hi`. Validate against the type. |
| Other field facts | `(NAS.F)` | No M/C/O role. Keep links, provenance, overrides and any common parameters together. |

**Empty roles.** Only a versioned U profile may recover a bare `proto3_optional` field this way. Recover O for a packed Boolean with no condition binding. Recover C for an unpacked message with exactly one EXECUTABLE, BOTH, BICONDITIONAL target binding. Require the same owner, field and reviewed defaults. Reject unresolved bare optionals. Keep explicit roles for unreviewed modules, changing relations and nonempty overrides. See [admission](compilation-design.md#ld-scalar).

**Parameter dictionary.** Uppercase names select options and constants. Lowercase names describe typed properties. Use [frame and unit rules](encoding-rules.md#scalar-encoding). Keep explicit zero, false and UNSET overrides. A missing property inherits only a documented default.

| Keys | Meaning |
|---|---|
| `form iei min_octets max_octets` | V, TV, TV4, LV, LV_E, TLV, TLV_E. Identifier and local bounds on V. |
| `at msb bits lo hi` | Local octet, high bit, physical span, inclusive lower and upper constraints. |
| `role source order` | HEADER or SPARE, WIRE or DELEGATED or ABSENT override, explicit slot order. |
| `layout count counted_by length width tail delegate check` | Element layout, count rule, sibling counter field, length derivation, length-width rule, placement, delegation and consistency. Only the counter names a sibling here. |
| `selector code code_kind origin ancestor` | Governing field, case value, discriminator domain, lookup scope and named ancestor. |
| `multiplicity decode_only value_bits omit_li` | UNSET, REQUIRED_LIST or OPTIONAL_LIST override, storage policy, enclosing value span and suppression of a length-indicator annotation. |

Select `NAS.PREFIX` from MM, SM and PROTECTED only on an exact header match. `NAS.PACK` is OFF unless LOW or HIGH is proven for the owner. Keep the existing `nascodec.v1` options `nas_file nas_message nas_ie nas_wire nas_envelope` for registry, message, IE, fixed regions and envelope. Use [rule declarations](#syntax-author) for the residual grammar. U adds no executable constructor. SIZE remains a [typed constraint experiment](../../validation/nas/nas-schema-mapping.md#scalar-tests). The current proposal keeps physical widths in bits.

#### Reading a complete message and a CHOICE

These declarations belong to their respective modules. Retain the original metadata text for traceability. A historical reference to field metadata in the header policy now resolves through the prefix. The Authentication Request illustrates mandatory V and LV, plus optional TV, TLV and TLV_E. Its EAP field still has a registry link. The QoS parameter illustrates case selection by code. Keep the separate direction rule `R-QFD-EPS-BEARER-IDENTITY-MO` for the audit. For a list, fixed spare area and conditional branch see [the delay-budget example](../../validation/nas/nas-schema-mapping.md#scalar-nas).

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
  reserved 900 to 999;
}

message QosFlowParameter {
  QosFlowParameterIdentifier identifier = 1 [(WIRE) = { at: 1 bits: 8 }];
  uint32 length = 2 [(NAS.F) = { at: 2 bits: 8 length: "R-LENGTH-QOS-FLOW-PARAMETER-CONTENTS" }];
  oneof value {
    FiveQi five_qi = 3 [(NAS.F) = { selector: "identifier" code: 0x01 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    QosFlowBitRate gfbr_uplink = 4 [(NAS.F) = { selector: "identifier" code: 0x02 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    QosFlowBitRate gfbr_downlink = 5 [(NAS.F) = { selector: "identifier" code: 0x03 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    QosFlowBitRate mfbr_uplink = 6 [(NAS.F) = { selector: "identifier" code: 0x04 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    QosFlowBitRate mfbr_downlink = 7 [(NAS.F) = { selector: "identifier" code: 0x05 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    AveragingWindow averaging_window = 8 [(NAS.F) = { selector: "identifier" code: 0x06 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    EpsBearerIdentityParameter eps_bearer_identity = 9 [(NAS.F) = { selector: "identifier" code: 0x07 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    UnknownQosFlowParameter unknown = 15 [(NAS.F) = { selector: "identifier" }];
  }
}
```

<a id="rel-author"></a>
### 2.6.22 V · Shared CHOICE selectors and structural rule links · PROPOSED

V extends [U](#scalar-author) for modules with a closed, versioned registry. Choose one source for each fact. Keep protocol presence declarations unchanged. Within a real PB oneof, put the common selector on the group. Keep the wire code on its arm. For a length or count, let the registry identify the field by a typed reference. Keep overrides local. See [the complete audit](../../validation/nas/nas-schema-mapping.md#rel-nas).

#### Information object view

Use the [X.681 table and X.682 component relation](#object-sets) as the semantic model. Project a row from the resolved key, alternative identity, payload type and applicable conditions. Bind the referencing value to its governing instance. The PB subset uses a finite table for each group. It requires a unique active result at Load or a proven disjoint guard partition. A table does not define the source bytes or the receive action.

```protobuf
message QosFlowParameter {
  QosFlowParameterIdentifier identifier = 1 [(WIRE) = { at: 1 bits: 8 }];
  uint32 length = 2 [(WIRE) = { at: 2 bits: 8 }];

  oneof value {
    option (NAS.SELECT) = { selector: "identifier" code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID otherwise: 15 };
    FiveQi five_qi = 3 [(NAS.CASE) = 0x01];
    QosFlowBitRate gfbr_uplink = 4 [(NAS.CASE) = 0x02];
    QosFlowBitRate gfbr_downlink = 5 [(NAS.CASE) = 0x03];
    QosFlowBitRate mfbr_uplink = 6 [(NAS.CASE) = 0x04];
    QosFlowBitRate mfbr_downlink = 7 [(NAS.CASE) = 0x05];
    AveragingWindow averaging_window = 8 [(NAS.CASE) = 0x06];
    EpsBearerIdentityParameter eps_bearer_identity = 9 [(NAS.CASE) = 0x07];
    UnknownQosFlowParameter unknown = 15;
  }
}
```

This is a complete declaration in the NAS module. The original imports, supporting types and registry are required. Here the selector is a sibling. Code `0x01` maps to tag 3. Several codes share QosFlowBitRate. The selected member remains part of the value. `otherwise: 15` identifies the PB member used for an unmatched code when policy permits. Preserve the actual code separately. `0x07` still has an independent directional condition. A length rule resolves to the field named `length` by exact registry reference.

| Form | Resolution |
|---|---|
| `NAS.SELECT` | OneofOptions. Use `selector` for a sibling. Use `origin` and `ancestor` for a named outer scope. A wire type octet has its own origin and no fabricated sibling. |
| `code_kind` | Domain for explicitly coded arms. Never assign it to an uncoded fallback. Preserve zero as a code. |
| `NAS.CASE` | FieldOptions shorthand for a sole `code`. Use `NAS.F` with `code` when retaining width, delegation or source. |
| `guarded: true` | For this subset, derive each known key from a unique executable equality or singleton membership on the governing field. Prove completeness on the declared known set. Retain the predicate. |
| `otherwise` | Optional group-local fallback tag. Require a real member, no code and no conflicting binding. Missing fallback leaves a partial map. |

#### Length, count and layout

The following consecutive fields belong to QosFlowDescription. The existing header, spare regions and operation field stay in the owner.

```protobuf
uint32 number_of_parameters = 4 [(WIRE) = { at: 3 msb: 6 bits: 6 lo: 0 hi: 63 }];
repeated QosFlowParameter parameters = 5;
```

The count rule names both ends. Recover the list layout by its exact element type and the sibling back-reference by the same-owner relation. `local_counter: false` preserves an absent back-reference while leaving the count rule active. Keep a singular layout link explicit. Never infer scope from field proximity. The [loader](compilation-design.md#ld-rel) validates the [measurement contract](encoding-rules.md#rel-encoding). A version without complete registry evidence must retain explicit links.

<a id="field-author"></a>
### 2.6.23 W · Field declarations by purpose · PROPOSED

[Variant V](#rel-author) collects several properties in `NAS.F`. W removes that extension and every use in a versioned, closed module. Keep native fields, real oneofs, tags, M/C/O and the registry. Combine options with different purposes. Each fact has one authority at each level. These [tested excerpts](../../validation/nas/nas-schema-mapping.md#field-nas) omit imports and existing message options. The last two lines belong inside the original message and choice respectively.

```protobuf
message Abba {
  bytes value = 1 [(NAS.BIND) = "R-DELEGATED-ABBA"];
}

message OperatorDefinedDnnCriteria {
  uint32 number_of_dnn_pairs = 1 [(WIRE) = { at: 1 bits: 8 lo: 1 hi: 255 }];
  repeated OperatorDefinedDnnValue dnn_pairs = 2 [(NAS.MIN_ITEMS) = 1];
}

// Tmgi
bytes mbms_service_id = 2 [(WIRE) = { at: 2 bits: 24 }, (NAS.BIND) = "R-DELEGATED-TMGI", (NAS.SOURCE) = WIRE];

// ServiceLevelAaServerAddress.address
bytes fqdn = 5 [(NAS.BIND) = "R-DELEGATED-FQDN", (NAS.CASE) = 4, (NAS.SOURCE) = WIRE];
```

| Author intent | W notation and limits |
|---|---|
| Domain ownership | `NAS.BIND` references a fixed external domain rule. Use `NAS.DEFAULT_BIND` when direct fields of a record share that rule. An occurrence may override a replaceable default binding. A rule ID grants no I/O authority. |
| Value origin | `NAS.SOURCE` overrides the source default. Even fixed-width bytes can be wire values. `NAS.DEFAULT_SOURCE` only applies to ordinary members. `ABSENT` denotes missing origin metadata. The field itself may be present. |
| List | Native repeated preserves order. Propose `NAS.MIN_ITEMS = 1` only for lists confirmed nonempty when active. The trial maps only the old REQUIRED_LIST flag. `NAS.LOCAL_COUNTER = false` suppresses the sibling alias while retaining the count rule. |
| Composition and exceptions | Combine `NAS.CASE` with WIRE, BIND or SOURCE. Preserve code zero. `NAS.ORDER`, `NAS.LAYOUT`, `NAS.DECODE_ONLY` and `NAS.VALUE_BITS` specify order, singular layout, decode-only storage and outer value width respectively. `NAS.PREFIX_REPETITION = UNSET` retains unspecified repetition on the prefix. |

This is a limited mapping of [open types and constraints](type-system.md#field-types). Declaration defaults never supply missing protocol values. Select one syntax version. Reject legacy F and duplicate authorities across separate options and M/C/O. Extension numbers are experimental. Retain V as a control.

<a id="keys-author"></a>
### 2.6.24 K · Rule keys by kind and common SIZE · PROPOSED

[W](#field-author) gives individual exceptions separate extensions. K preserves native fields, M/C/O and CHOICE SELECT and CASE. Limit the trial to closed, versioned modules. These [compiled excerpts](../../validation/nas/nas-schema-mapping.md#keys-nas) omit imports and message metadata. The last three lines belong in their original messages.

```protobuf
message Abba {
  bytes value = 1 [(NAS.BIND) = D_ABBA];
}

message OperatorDefinedDnnCriteria {
  uint32 number_of_dnn_pairs = 1 [(WIRE) = { at: 1 bits: 8 lo: 1 hi: 255 }];
  repeated OperatorDefinedDnnValue dnn_pairs = 2 [(SIZE).min = 1];
}

// Tmgi
bytes mbms_service_id = 2 [(WIRE) = { at: 2 bits: 24 }, (NAS.BIND) = D_TMGI, (NAS.SOURCE) = WIRE];

// ReceivedMbsInformation
Tmgi tmgi = 8 [(NAS.BIND) = L_MBS_TMGI_SESSION_ID_LAYOUT];

// RemoteUeContextList
repeated RemoteUeContext remote_ue_contexts = 2 [(WIRE).counter_alias = false];
```

| W declarations | K rule |
|---|---|
| DEFAULT_BIND, DEFAULT_SOURCE, PREFIX_REPETITION | Use `.bind`, `.source` and `.prefix_repetition` under the owner's `NAS.DEFAULTS`. Keep these dimensions independent. They apply only to eligible direct members. |
| BIND, LAYOUT | Use `NAS.BIND` for a generated rule key. Inside a presence option use the same enum in `bind`. D_ denotes delegation and L_ layout. Check actual rule content and target type. A use needing both explicit links lies outside the single-key syntax. Keep its previous version. |
| SOURCE | Override origin independently, even without a binding. Keep source inside M/C/O. Reject duplicate authorities for the same property. |
| MIN_ITEMS | Use `(SIZE).min = 1` on a repeated field. Only this form enters the v8 trial. For conditional presence evaluate activity before applying size. |
| ORDER | Omit list order under the [adjacent count conditions](encoding-rules.md#keys-wire). Retain the explicit order on the preceding counter. |
| LOCAL_COUNTER, DECODE_ONLY, VALUE_BITS | Use `WIRE.counter_alias`, `WIRE.decode_only` and `WIRE.value_bits`. Preserve false, decode-only status and outer span. Keep arbitrary rule references out of WIRE. |

For example, `option (NAS.DEFAULTS).bind = D_PLMN_IDENTITY;` shares one rule among six digits. The generator owns the symbols. Recompile options and consumers when switching versions. Never mix legacy extension numbers.

<a id="rg-author"></a>
### 2.6.25 G · Registry as the single declaration source · PROPOSED

[K](#keys-author) selects keys at use sites. G keeps rule identity, body, explicit targets and layout publication roles in one row. Fields still define application types, tags, presence and wire properties. Generate symbols, forward and inverse indexes and the legacy projection. Generated artifacts are read-only.

These input excerpts use `target` and `publish` in the experimental `registry.in`. Full rows also carry structured bodies and readiness. Standard Protobuf tools consume generated modules.

```text
    id: "R-DELEGATED-ABBA"
    target: "Abba#1"
    kind: NAS_RULE_KIND_DELEGATED_STRUCTURE

    id: "R-ALTERNATIVE-NSSAI-LAYOUT"
    kind: NAS_RULE_KIND_ELEMENT_LAYOUT
    publish: IE
```

```protobuf
message Abba {
  bytes value = 1;
}

// ExtendedCagInformationListEntry
repeated ExtendedCagIdWithAdditionalInfo additional_info_items = 9 [(NAS.C) = {}, (SIZE).min = 1];
```

The first example selects an external domain by target. The second recovers layout and trailer from element type and segment membership. Preserve the conditional role and active item count. Reject ambiguous targets. Expand `Owner#*` over frozen direct members only. Review new members. Preserve origin, alias exceptions and selectors.

Adopt the [generated index](compilation-design.md#rg-load) for review. Keep K as the editing view where direct field navigation matters. G's [IDE tests](../../validation/nas/nas-schema-mapping.md#rg-tests) cover generated rows to enum members. Field-to-source navigation needs a definition provider.

<a id="rp-author"></a>
### 2.6.26 Active lists and branches without payloads · PROPOSED

`repeated` declares a value container. `SIZE` constrains the active item count. Parent presence, a flag or an operation activates the list. Where an empty list clears state, retain an optional parent or independent indicator. Generated classes cannot substitute list truthiness for parent presence.

Distinguish payload, defined payload-free, reserved and known unsupported branches in the [selection table](type-system.md#rp-types). A payload-free branch retains its code and allows an unset payload oneof. Reject surplus encode input. Declare the receive action for reserved codes separately. An arbitrary lookup miss cannot establish a payload-free branch.

For example, distinguish absence, presence with 0 items and presence with 1 header-only item. See the [full audit](../../validation/nas/nas-schema-mapping.md#rp-nas).

<a id="cu-author"></a>
### 2.6.27 CHOICE tables and unit rows · PROPOSED

A table can bind selection, value type and framing together. Borrow columns from [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) information object classes. An object set lists allowed associations. Following [X.682 §10](https://www.itu.int/rec/T-REC-X.682-202102-I/en) component relations, constrain key and value to the same row. This table is conceptual. Actions, boundaries and transmit restrictions belong to the Profile.

| Key | Type | PB mapping | Receive |
|---|---|---|---|
| 1 | INTEGER (0..255) | Select numeric member, including 0 | Read 1 octet |
| 2, 3 | NULL | Retain independent key, payload unset | Read 0 octets |
| Other | None | Export no member | Ignore item only with authorization and independent framing |

Factor the common source at group level. Retain remaining predicates and scopes for composite keys. Generate associations where the Registry uniquely determines the row. A complement needs normative authority for NULL or discard. Keep existing empty message members. No new PB keyword is needed. See the [member audit](../../validation/nas/nas-schema-mapping.md#cu-nas).

<a id="jr-author"></a>
### 2.6.28 Occurrence and joint selection · PROPOSED

A [selection table](#cu-author) relates keys to values. A type may occur in different directions and parent branches. The Profile resolves the use site and its direction before applying the object set visible there. Direction follows the message sender. Encoding and decoding can both process that same direction.

Model columns after X.681 information object classes. A row records namespace, use role, direction, key predicate, value type or no-value action, framing and clause source. Following X.682 component relations, bind controlling fields and value in one instance to the same row. Several fields may determine a row together. The Profile still specifies receive normalization, error handling and shared bit layout. Transfer syntax stays unchanged.

Declare each unique Registry association once. Generate reverse references and selection indexes. Keep explicit declarations to resolve ambiguity. Omitting a selector must preserve public `oneof`, field numbers, class names and type navigation. See [generation gates](compilation-design.md#jr-load).

<a id="ot-author"></a>
### 2.6.29 H · Open types bound by object sets · PROPOSED

[Earlier V](#rel-author) places a selector on the oneof. The [H experiment](../../validation/nas/nas-schema-mapping.md#ot-nas) moves deterministic associations into the Registry. In this module remove `NAS.SELECT` and member source attributes. Keep `oneof`, independent member numbers and `NAS.CASE`. No new PB keyword is needed.

Use [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) information object classes to organize the key domain, key, payload type, framing contract and direction. Use [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) component relations to associate controlling fields and open type in one instance. Choose the object set by namespace, role and direction before key lookup. Direction comes from a protocol message or explicit entry binding. Never infer it from calling Encode or Decode.

Reuse the V QosFlowParameter example. Remove its common selector line and retain all members. Add this line to the experimental Registry input.

```text
domain QosFlowParameter.value type=QosFlowParameterIdentifier code_kind=QOS_FLOW_PARAMETER_ID otherwise=15
```

Here type binds a unique controlling enum type. The code_kind supports legacy descriptor projection. The otherwise tag identifies a candidate carrier. This line uses the experimental input format. Member name, order and empty options cannot create an undeclared fallback. Ambiguity requires explicit qualification. See [load rules](compilation-design.md#ot-load).

<a id="oc-author"></a>
### 2.6.30 I · Binding members through information object sets · PROPOSED

[H](#ot-author) removes repeated selector sources. I removes the `NAS.CASE` extension and author-side `code_kind`. Keep native `oneof`. Adapt information object sets from [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) and table and component relation constraints from [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en). This example is Registry input.

```text
domain Non3gppDevice.connection_information type=Non3gppPduSessionType map=4:1,5:2,6:3,7:5
```

The left side is a group-local PB field number. The right side is a decimal protocol key. Resolve the member and open type by field number. The last entry selects Ethernet. Declaration order must have no effect. Omit a mapping when a singleton condition determines the key uniquely. Restore historical kinds only on compatibility export. See [per-entry measurements](../../validation/nas/nas-schema-mapping.md#oc-nas).

<a id="ub-author"></a>
### 2.6.31 J · Bindings and dispositions in one object set · PROPOSED

[I](#oc-author) retains a separate action table. J declares members, residual targets and dispositions within the same qualified group. Remove the last 6 inline `code` attributes. Preserve native `oneof` and member numbers. One Registry line follows.

~~~text
domain QosFlowParameter.value type=QosFlowParameterIdentifier otherwise=15 map=3-9:1 on=unsupported:unknown:L8:deny:skip:9.11.4.12
~~~

`3-9:1` declares a closed interval and its first key. Tags 3 through 9 map to 1 through 7. Never fill missing tags by declaration order. `on` records predicate, class, bound, send, receive and clause in that order. Interpret predicates in their qualified domain. Confirm length before skipping. See [costs and limits](../../validation/nas/nas-schema-mapping.md#ub-nas).

<a id="pe-author"></a>
### 2.6.32 L · Single wire order · PROPOSED

Declare one order per sequence. A complete layout owns the order. Otherwise use declaration order and fold a real CHOICE into one position. Ignore synthetic optional groups. Protobuf tags identify members. Never sort by tag. Importers must preserve declaration order.

Remove `Placement`, trailer anchors, segment numbers and callbacks. No reconstruction of old rules is required. Keep guards, length and count sources, bit masks and delegation bounds. Prefer existing type or use-site constraints for fixed widths. Require evidence for missing widths. See [NAS instances](../../validation/nas/nas-schema-mapping.md#pe-nas).

<a id="es-author"></a>
### 2.6.33 M · Deriving ordered programs from types · PROPOSED

Extend [L](#pe-author) by removing explicit `ELEMENT_LAYOUT`. Authors provide types and facts affecting wire interpretation. Use SEQUENCE, SEQUENCE OF and CHOICE from [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en). Draw constraint concepts from [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en). Each protocol specifies its transfer syntax.

Traverse members in declaration order. A real CHOICE occupies one position. A list references its element type. Scope exit implies return. Retain entry roles, independent bounds, bit sharing and joint evaluation where types do not determine them uniquely. Key these facts by type or use site. They cannot introduce a second order. Forbid references to generated step numbers.

In [NAS](../../validation/nas/nas-schema-mapping.md#es-nas), `ProtocolDescriptionEntry` has independent guards on the header extension and payload list. Authors omit steps and end markers. The compiler still emits two conditional tests.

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
| SEQUENCE_OF | SIZE, repeated-value constraints (§2.6.1) | COUNT, LENGTH, BOUNDARY |
| CHOICE | Branch constraints | Selector, CASE |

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

<a id="value-authoring"></a>

#### 2.8.1 NAS-R07 · Who supplies a value? · PROPOSED

For each use site distinguish the received wire field, the structured Decode result and the writable Encode input. A real wire length may be a read-only observation. A writable field may carry zero. A field number, `optional`, and a derivation rule each answer different questions. See [Protobuf presence](https://protobuf.dev/programming-guides/field_presence/).

| Encode role | Author's declaration in the versioned binding | Example |
|---|---|---|
| `Input` | Supply a typed value. State whether the default suffices or assignment must be observable. | An operation or a conditional trailer |
| `OutputOnly` | Name the derivation and its units. Exclude the result from writable inputs. | An implicit `uint32` length in a shared message |
| `Checked` | Derive the result and allow an optional equality assertion with independent presence. | An `optional uint32` count with an explicit assertion contract |

These are [binding roles](type-system.md#value-presence). Reuse existing source metadata and explicit mapping rules. They add no keyword, wire octet or public operation. A Checked binding may use a separate presence-bearing input representation. Passing it through an implicit scalar first loses the distinction.

### 2.9 Basic type candidate examples

These structural excerpts use the layered option spelling. `BITS` remains separate from `INTEGER` and `BOOLEAN`. A shared Boolean wrapper is optional. Apply §2.8.1 wherever supplied zero and omission must be distinguished. The full contracts have no compilation evidence yet.

```protobuf
message Boolean {
  option (SEQUENCE) = true;
  bool value = 1 [(BITS) = 1];
}
message NasKeySetIdentifier {
  option (SEQUENCE) = true;
  Boolean tsc = 1;
  uint32 key_set_identifier = 2 [(BITS) = 3];
}
message AuthenticationParameterRand {
  option (SEQUENCE) = true;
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
  option (SEQUENCE) = true;
  bool value = 1 [(BITS) = 1];
}
message UInt3 {
  option (SEQUENCE) = true;
  uint32 value = 1 [(BITS) = 3];
}
// nas/types.proto (excerpt)
message NasKeySetIdentifier {
  option (SEQUENCE) = true;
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

This excerpt omits syntax, core imports and layout. The parent-package check in §2.13 covers the fixture only.

### 2.13 Unified core type option candidate

Parent-package short-name resolution (CI 52437773952) and the direct SEQUENCE option (CI 52437894178) passed. Separate WRAPPER and LAYOUT are no longer current candidates. Reusable types use explicit SEQUENCE and retain object nesting.

See [core/options.proto](../generic-codec/fixtures/layered/core/options.proto) for the eight candidate declarations. BOOLEAN, INTEGER, BIT_STRING, OCTET_STRING and SEQUENCE_OF use FieldOptions; ENUMERATED uses EnumOptions and WIRE_VALUE uses EnumValueOptions; SEQUENCE uses MessageOptions; CHOICE uses OneofOptions and CASE uses FieldOptions. BITS remains independent of type constraints. Complete examples and CI checks are pending. Unknown enum policy, variable BIT STRING logical length, signed encoding, boundaries and the full Choice selector contract remain open.

### 2.14–2.19 Type semantics and review

Moved to [Type system](type-system.md), the authoritative source for these sections.
