# ASN.1-Aligned Type Model and Encoding-Rule Architecture

**Status:** PROPOSED · architecture review required · not accepted · not frozen  
**Owner:** abstract type/value model and encoding-rule separation  
**Current target:** BER profile design first; no production implementation authorized  
**Future objective:** add PER without redesigning the abstract type/value model or common runtime lifecycle

[English](type-system-and-encoding-rules.md) · [简体中文](type-system-and-encoding-rules.zh-CN.md)

## 1. Purpose and ownership

Jiesheng needs one stable semantic model for structured values and multiple independent ways to represent those values on the wire.

ASN.1 provides a mature abstract type system. BER and PER are encoding rules over ASN.1 values. They are not competing type systems. This separation is the reference architecture for Jiesheng.

The proposed direction is:

1. Use an ASN.1-aligned abstract type and value vocabulary.
2. Specify BER as the first encoding-rules profile.
3. Preserve type, constraint, presence, extension, and open-type information needed by a future PER profile.
4. Keep NAS and PFCP as protocol-specific wire dialects. They are not BER and must not be relabelled as BER.
5. Map every source description and wire dialect into a canonical semantic model through explicit, loss-preserving mappings.
6. Share runtime lifecycle and infrastructure. Keep profile-specific wire semantics and execution plans independent where required.

This document owns the abstract type/value model, encoding-rule separation, BER semantic inventory, and future-PER information requirements. It does not redefine CoreSyntax constructor execution. That remains owned by [Generic Semantic Contracts](semantic-contracts.md). Descriptor and metadata requirements remain owned by [Schema Contract](schema-contract.md). Exact NAS/PFCP facts remain owned by protocol validation documents.

This is a proposal. A candidate mapping does not establish support or correctness.

## 2. Objects that must remain distinct

| Object | Meaning | Example |
|---|---|---|
| Abstract type | Shape and domain of values | INTEGER, SEQUENCE, CHOICE |
| Abstract value | Value inhabiting a type, including observable presence/extension information | integer 12; selected CHOICE alternative |
| Component property | Modifies a component of a constructed type | OPTIONAL, DEFAULT |
| Type constraint | Restricts values or sizes | INTEGER (0..255), SIZE (1..16) |
| Tagging | Associates an ASN.1 tag with a type/component | context-specific tag |
| Encoding rules | Map abstract values to/from wire bits or octets | BER, PER |
| Protocol wire dialect | Defines protocol-specific framing/layout | NAS T/LV/TLV-E |
| CoreSyntax | Protocol-neutral language for executable wire behavior | SequenceLayout, BoundedRegion |
| ProfilePlan | Immutable compiled plan for one profile | BER or NAS message plan |
| CallState | Mutable state for one Encode/Decode call | bit cursor, region stack |

ASN.1 is not BER. BER is not a generic synonym for TLV. Protobuf Descriptor is neither ASN.1 nor an encoding rule.

A Protobuf-described NAS field does not become a BER value merely because the internal model uses ASN.1-aligned names. Its NAS wire representation must remain intact.

## 3. Canonical naming policy

Use ASN.1 names when abstract semantics match. Use qualified names when an internal object is related but semantically different.

### 3.1 Abstract type vocabulary

| ASN.1 term | Canonical type name | Decision |
|---|---|---|
| INTEGER | Integer | Preserve |
| BOOLEAN | Boolean | Preserve |
| NULL | Null | Preserve |
| REAL | Real | Preserve |
| ENUMERATED | Enumerated | Preserve |
| BIT STRING | BitString | Preserve |
| OCTET STRING | OctetString | Preserve |
| OBJECT IDENTIFIER | ObjectIdentifier | Preserve |
| Character String types | CharacterString with a specific string-kind parameter | Preserve repertoire distinctions |
| SEQUENCE | Sequence | Preserve |
| SET | Set | Preserve |
| CHOICE | Choice | Preserve |
| SEQUENCE OF | SequenceOf | Preserve |
| SET OF | SetOf | Preserve |
| Referenced type | TypeReference | Preserve reference identity |
| Open type | OpenType | Preserve selector/object-set relationship |
| Tagged type | TaggedType | Preserve tag class, number, and tagging mode |

Do not use Primitive as the public abstract type name for all scalar types. Primitive is an encoding/implementation classification in some contexts, not a replacement for ASN.1 type identity.

### 3.2 Component properties and semantic nodes

| ASN.1 concept | Canonical semantic name | Reason |
|---|---|---|
| Required component | RequiredComponent | Component property |
| OPTIONAL | OptionalComponent | Component property |
| DEFAULT | DefaultComponent(value) | Component property with default |
| Constraints | TypeConstraint / ComponentConstraint | Restriction attached to type/component |
| Extension marker | Extensibility | Type evolution property |
| Extension additions | ExtensionAddition | Component/alternative metadata |
| BER identifier | BERIdentifier | BER wire object |
| BER length | BERLength | BER wire object |
| BER contents | BERContents | BER wire object |
| BER end-of-contents | BEREndOfContents | BER wire terminator |
| Sequence wire execution | SequenceLayout | Execution plan, not abstract Sequence |
| Choice wire selection | ChoiceSelection | Profile-specific selection behavior |
| Bit placement | BitFieldPlacement | Layout behavior, not ASN.1 type |
| Bounded child | BoundedRegion | Wire boundary behavior |
| Retained opaque payload | OpaquePayload | Preservation behavior, not automatically OctetString |
| External handoff | DelegatedValue / DelegateCall | Runtime boundary |
| Message selection | MessageDispatch | Profile entry selection |

Names should expose the nearest ASN.1 concept without falsely asserting equivalence. The crosswalk in §8 records the relationship.

## 4. Abstract type and value model

### 4.1 Required inventory

The following is the minimum ASN.1 inventory to review. It is not a claim that all ASN.1 is supported in the first release.

| Family | Constructs | Initial disposition |
|---|---|---|
| Basic scalar | BOOLEAN, INTEGER, NULL, REAL, ENUMERATED | Define model; select numeric domains explicitly |
| String-like | BIT STRING, OCTET STRING | Define bit/byte lengths and contents |
| Identifiers | OBJECT IDENTIFIER, RELATIVE-OID | Define or explicitly defer |
| Character/time | ASN.1 character string families and time types | Preserve kind/repertoire; support subset or reject |
| Constructed | SEQUENCE, SET, CHOICE | Core abstract constructors |
| Collections | SEQUENCE OF, SET OF | Preserve ordered/unordered distinction |
| Components | named components, OPTIONAL, DEFAULT, COMPONENTS OF | Separate component identity and property |
| Tagging | universal/application/context/private; explicit/implicit; tagging defaults | Preserve complete source semantics |
| Constraints | value, SIZE, alphabet, range, union/intersection, extensible constraints | Typed constraint model; profile-specific lowering |
| References | type references, recursive references, parameterized types | Explicitly decide recursion/parameterization |
| Extensibility | extension marker, root/extension components | Preserve known and unknown extension state |
| Open types | information-object/object-set relationships | Preserve selector and payload relationship |

Every row must ultimately be classified as SUPPORTED, SUPPORTED_WITH_RESTRICTIONS, DEFERRED, or UNSUPPORTED. Unsupported input must fail Load with provenance, or be preserved as explicitly opaque metadata when safe. Wire-affecting information must never be silently discarded.

### 4.5 Complete ASN.1 built-in type inventory (X.680:2021)

The previous family-level list was not exhaustive. The following inventory follows the BuiltinType alternatives in ITU-T X.680 (02/2021), clause 17.2. It is a source-language inventory, not a support promise. The status column is deliberately unassessed until each type has an abstract-value contract, BER mapping, source-metadata path, and tests.

| X.680 built-in notation | Canonical semantic family | Required distinctions | Initial Jiesheng disposition |
|---|---|---|---|
| BIT STRING | BitString | bit length, unused trailing bits, named bits where declared | Model required; BER mapping required |
| BOOLEAN | Boolean | abstract truth value; BER contents validity | Model required; BER mapping required |
| CHARACTER STRING | CharacterString(kind, repertoire) | restricted/unrestricted repertoire, character encoding, size constraints | Subtypes unassessed |
| CHOICE | Choice | alternative identity, root/extension alternative, selected value | Model required |
| DATE | Date(kind) | calendar representation and subtype identity | Deferred pending value model |
| DATE-TIME | DateTime(kind) | date/time components, timezone/precision semantics | Deferred pending value model |
| DURATION | Duration(kind) | component/range semantics and lexical form | Deferred pending value model |
| EMBEDDED PDV | EmbeddedPdv | identification, data-value descriptor, octet payload | Deferred; X.680/X.690 mapping required |
| ENUMERATED | Enumerated | symbolic identity and assigned integer; extensibility | Model required |
| EXTERNAL | External | direct-reference, indirect-reference, data-value descriptor, encoding choice | Deferred; structured model required |
| INSTANCE OF | InstanceOf(object class/set) | information-object class and governing object set | Deferred; X.681 Annex C required |
| INTEGER | Integer | arbitrary precision signed integer and subtype constraints | Model required |
| OID-IRI / RELATIVE-OID-IRI (IRType / RelativeIRType) | InternationalizedResourceIdentifier / RelativeIRI | Unicode/IRI arc semantics; do not conflate with OID arcs | Deferred pending value model |
| NULL | Null | single abstract value | Model required |
| OBJECT CLASS FIELD TYPE | ObjectClassFieldType | field governor and object-set resolution | Deferred; X.681 §14.1 required |
| OBJECT IDENTIFIER | ObjectIdentifier | arc sequence, root-arc restrictions | Model required |
| OCTET STRING | OctetString | byte length and contents | Model required |
| REAL | Real | ASN.1 real value domain, special values, decimal/binary forms | Deferred pending numeric model |
| RELATIVE-OID | RelativeObjectIdentifier | relative arc sequence | Deferred pending value model |
| SEQUENCE | Sequence | component identity/order, extension region, component properties | Model required |
| SEQUENCE OF | SequenceOf | ordered collection and element type | Model required |
| SET | Set | component identity, unordered abstract components, BER component ordering rules | Model required |
| SET OF | SetOf | unordered collection semantics; BER encoding order distinct from DER canonical order | Model required |
| PREFIXED TYPE (tagged type notation) | TaggedType | tag class/number, explicit/implicit mode, tagging environment/default | Model required; exact lowering required |
| TIME | Time(kind) | permitted lexical forms, timezone and precision | Deferred pending value model |
| TIME-OF-DAY | TimeOfDay | time components, timezone/precision semantics | Deferred pending value model |

The exact spellings and grammar productions must be checked against the pinned X.680 text during clause-level review. In particular, X.680 uses PrefixedType for tagged/prefixed types; TaggedType is Jiesheng's canonical wrapper name, not a claim that TaggedType is itself the ASN.1 BuiltinType production.

This inventory must be extended with non-built-in but semantically significant grammar features: referenced types and values, constrained types, COMPONENTS OF, extension addition groups, information object classes/sets, parameterization, and recursive definitions. These are not to be flattened into ordinary scalar types.

No row is currently declared SUPPORTED. Model required means the semantic domain must be designed; it does not mean the BER encoder/decoder is implemented or accepted.


### 4.2 Abstract values preserve encoding-relevant distinctions

The value model must not flatten distinctions that a profile may need. At minimum, it must represent:

- absent component;
- present component equal to DEFAULT;
- present component with a non-default value;
- unknown value because a required external fact is unavailable;
- known extension addition;
- unknown extension addition and retained encoded payload, where supported;
- selected CHOICE root alternative;
- selected CHOICE extension alternative;
- ordered SequenceOf values;
- SetOf values with set semantics rather than accidental declaration order;
- open-type selector and associated payload.

Whether explicitly supplied DEFAULT must differ from omitted DEFAULT depends on the source/value API and encoding-rule contract. State the observable contract; do not assume equivalence.

Absence, defaulting, unknown, malformed, and unsupported are separate states. A boolean presence flag is insufficient wherever it loses required information.

### 4.3 Constraints are semantic inputs, not post-decode checks only

A constraint defines the admissible abstract value domain. An encoding-rules profile may also use it to choose a wire representation.

For INTEGER (0..255), the abstract range applies under every encoding rule. PER may use the finite range to determine a constrained whole-number representation. BER encodes the integer using BER integer contents; it does not use that same constrained bit-width rule.

For SIZE (1..16), the constraint restricts a string/collection domain. PER may use the bound to select a length representation. BER uses BER length encoding for the contents.

Therefore:
- constraints belong to the canonical type/component model;
- constraint evaluation is shared semantic infrastructure where possible;
- the effect of constraints on wire bits/octets belongs to the selected profile.

The selected constraint model must cover value ranges, SIZE, permitted alphabet, unions, intersections, exclusions, and extensibility. Arbitrary prose predicates are not typed constraints.

### 4.4 Extensibility and open types

The canonical model must retain extension markers and distinguish root from extension components/alternatives. It must not erase unknown additions because the current Schema does not know their types.

An OpenType needs at least:
- governing selector/value;
- relationship between selector and type/object set;
- payload boundary;
- decode/opaque-retain/reject policy;
- provenance and resolution rule.

A raw byte slice without its selector and boundary is not a complete OpenType representation.

## 5. Encoding-rules profile architecture

An encoding-rules profile is a versioned semantic contract defining how a canonical abstract value is encoded and decoded.

A profile owns supported types/constraints, wire representation, tag/selector rules, length/count representation, bit/octet order, alignment, extension handling, Encode admissibility, Decode acceptance, errors, boundaries, resources, lowering, and executable-plan requirements.

The same abstract type may lower to different execution plans under different profiles. Share plan infrastructure where possible; do not require one universal wire plan.

### 5.1 BER is the first profile

BER is a first-class profile, not the universal internal wire model.

For the supported BER subset, specify:

### 5.1.1 Universal tag assignment inventory

The following universal tag assignments are taken from X.680:2021, Table 1. They are part of the ASN.1 type/tag baseline. BER identifier encoding is specified by X.690 §8.1.2. A tag number alone is not a complete identifier: class and primitive/constructed form also matter.

| Universal tag | ASN.1 type or assignment | Canonical semantic family | Review note |
|---:|---|---|---|
| 0 | Reserved for encoding rules | BEREndOfContents | EOC is an encoding-rule terminator, not an ordinary ASN.1 value type |
| 1 | BOOLEAN | Boolean | Primitive BER contents |
| 2 | INTEGER | Integer | Arbitrary precision abstract integer |
| 3 | BIT STRING | BitString | Contents include unused-bit count |
| 4 | OCTET STRING | OctetString | Primitive and constructed BER forms require separate review |
| 5 | NULL | Null | Empty contents |
| 6 | OBJECT IDENTIFIER | ObjectIdentifier | Arc encoding and validity |
| 7 | ObjectDescriptor | ObjectDescriptor / CharacterString subtype | Do not omit from the tag inventory merely because it is legacy |
| 8 | EXTERNAL and INSTANCE OF | External / InstanceOf | Same universal tag; abstract type identity comes from the ASN.1 source |
| 9 | REAL | Real | Special values and binary/decimal forms |
| 10 | ENUMERATED | Enumerated | Integer-like contents, distinct abstract type |
| 11 | EMBEDDED PDV | EmbeddedPdv | Structured identification plus data value |
| 12 | UTF8String | CharacterString(UTF8String) | Character repertoire/encoding is type-specific |
| 13 | RELATIVE-OID | RelativeObjectIdentifier | Relative arc sequence |
| 14 | TIME | Time | TIME useful subtypes share this tag where specified |
| 15 | Reserved for future editions | Reserved | Must not be assigned by this implementation |
| 16 | SEQUENCE and SEQUENCE OF | Sequence / SequenceOf | Constructed encoding |
| 17 | SET and SET OF | Set / SetOf | Constructed encoding; abstract set semantics remain distinct |
| 18 | NumericString | CharacterString(NumericString) | Repertoire-specific validation |
| 19 | PrintableString | CharacterString(PrintableString) | Repertoire-specific validation |
| 20 | TeletexString (T61String) | CharacterString(TeletexString) | Legacy repertoire; explicit support decision |
| 21 | VideotexString | CharacterString(VideotexString) | Explicit support decision |
| 22 | IA5String | CharacterString(IA5String) | Repertoire-specific validation |
| 23 | UTCTime | Time(UTCTime) | Legacy time type; X.690 §11.8 rules |
| 24 | GeneralizedTime | Time(GeneralizedTime) | X.690 §11.7 rules |
| 25 | GraphicString | CharacterString(GraphicString) | Repertoire-specific validation |
| 26 | VisibleString (ISO646String) | CharacterString(VisibleString) | Repertoire-specific validation |
| 27 | GeneralString | CharacterString(GeneralString) | Explicit support decision |
| 28 | UniversalString | CharacterString(UniversalString) | Character repertoire and code point validation |
| 29 | CHARACTER STRING | CharacterString | Constructed/contents semantics require dedicated review |
| 30 | BMPString | CharacterString(BMPString) | BMP repertoire and code point validation |
| 31 | DATE | Date | X.690 §8.26 |
| 32 | TIME-OF-DAY | TimeOfDay | X.690 §8.26 |
| 33 | DATE-TIME | DateTime | X.690 §8.26 |
| 34 | DURATION | Duration | X.690 §8.26 |
| 35 | OID-IRI | InternationalizedResourceIdentifier | Not ObjectIdentifier |
| 36 | RELATIVE-OID-IRI | RelativeIRI | Not RelativeObjectIdentifier |

The table is an inventory, not a claim that every row is supported. It also prevents a common error: universal tag 8 is shared by EXTERNAL and INSTANCE OF, and tags 16/17 are shared by SEQUENCE/SEQUENCE OF and SET/SET OF respectively. The source type definition is needed to recover abstract type identity.

### 5.1.2 BER does not use ASN.1 constraints to choose encodings

X.690:2021 explicitly states that constraint notation is ignored when determining BER encodings. It also states that extensibility markers in CHOICE, SEQUENCE, and SET are ignored for BER encoding, with extension additions treated as if they were in the extension root.

This has a direct architectural consequence:

- Constraints remain part of the canonical abstract type and value-validity model.
- BER must not use PER-style constrained whole-number widths, constrained length determinants, or extension bitmaps.
- The BER wire encoder uses the type's BER encoding rules and tag/length/content structure.
- Constraint validation is a separate semantic obligation. The design must decide whether it belongs to the generic value-construction boundary, Load-time constant checking, Encode precondition, Decode postcondition, or an explicitly separate validation operation. Do not silently imply that X.690 performs subtype constraint checking.
- The abstract distinction between root and extension additions must remain in the type model even though BER's encoding choice does not use PER extension bitmaps.

The BER profile contract must explicitly distinguish (a) whether a value belongs to the ASN.1 constrained abstract domain, (b) whether its octets are a valid BER representation, and (c) whether the decoded value is accepted by the Jiesheng source contract. These are three separate predicates.


| BER element | Required semantics |
|---|---|
| Identifier octets | Tag class, primitive/constructed bit, tag number, low/high-tag-number forms |
| Length octets | Short, long, indefinite forms; length-of-length limits and malformed forms |
| Contents | Exact content octets and type-specific interpretation |
| Primitive encoding | Type-specific primitive contents and validity constraints |
| Constructed encoding | Nested encodings and constructed string forms where BER permits |
| Indefinite length | Constructed-only use, matching end-of-contents, bounded termination |
| End-of-contents | Exact 00 00 terminator semantics; not ordinary payload |
| Tagging | Universal/application/context-specific/private classes; explicit/implicit tagging |
| Nested values | Parent/child boundaries, exact consumption, malformed/truncated handling |
| SET / SET OF | BER ordering kept distinct from DER canonical ordering |
| Unknown tags | Profile-defined retention/rejection with exact boundary/type knowledge |

Specify BER against ITU-T X.690 / ISO/IEC 8825-1. DER and CER are not included merely because they share the standard family. They require separate profiles and their own canonicalization/validation rules.

Do not define one generic Tag or Length node and let every profile reinterpret it. Use profile-qualified wire concepts such as BERIdentifier and BERLength. Use neutral abstractions only where semantic contracts genuinely coincide.

### 5.1.3 BER wire structure and type-level contracts

This is the first engineering clause map against X.690:2021. It records sender choices and receiver obligations. It does not yet freeze the supported subset.

#### A. Identifier, Length, Contents, and EOC

An ordinary BER encoding contains Identifier, Length, and Contents octets in that order. End-of-Contents (EOC) octets appear only when required by an indefinite-length encoding. Length counts Contents octets only. It excludes Identifier, Length, and EOC octets.

| Element | X.690:2021 | Encode contract | Decode contract |
|---|---|---|---|
| Identifier | 8.1.2 | Encode class, primitive/constructed bit, and tag number. Tag 0–30 uses low-tag form; larger tags use base-128 high-tag form. | Preserve full tag identity. Reject truncated or malformed high-tag forms and invalid reserved encodings. |
| Definite short Length | 8.1.3.3–8.1.3.4 | One octet represents content length 0–127. | Consume exactly that many contents octets within the parent boundary. |
| Definite long Length | 8.1.3.3, 8.1.3.5 | Initial octet gives the number of following length octets; those octets encode an unsigned big-endian length. The all-ones length-of-length marker is prohibited. | Reject truncation, prohibited length-of-length, arithmetic overflow, or a content extent beyond parent/input bounds. |
| Indefinite Length | 8.1.3.6 | Encoded as 0x80; permitted only for constructed encodings. | Parse complete nested encodings until the EOC belonging to the current constructed level. |
| EOC | 8.1.5 | 00 00 terminates an indefinite-length constructed value. | Legal only as the terminator of the currently open indefinite value. It is not a general child value and cannot terminate a definite-length parent. |
| Contents | 8.1.4 and type clauses | Contents follow the ASN.1 type and effective tagging. | Validate type-specific contents and consume exactly the declared extent. |

BER permits alternative encodings. X.690 §7.3 requires a BER-conforming receiver to support all alternatives permitted by BER. A BER decoder must not reject a legal representation merely because the encoder prefers another representation. Resource limits may reject inputs exceeding a configured budget, but must report a resource-limit outcome, not malformed BER.

The first profile must set explicit limits for tag number, length-of-length, content length, nesting depth, total allocation, and work. These are implementation budgets, not changes to X.690. A syntactically valid value beyond a configured budget is resource-limited, not malformed.

#### B. Type-specific primitive/constructed rules

The P/C bit is part of Identifier. The type clause determines which forms are legal.

| ASN.1 type | X.690 clause | BER rule |
|---|---:|---|
| BOOLEAN | 8.2 | Primitive; exactly one contents octet. FALSE is zero; TRUE may be any non-zero octet. |
| INTEGER | 8.3 | Primitive; one or more octets; signed two's-complement; redundant sign octets prohibited. |
| ENUMERATED | 8.4 | Encoded as its associated INTEGER value; abstract type remains distinct. |
| REAL | 8.5 | Primitive; zero and negative zero have specified handling; non-zero values use specified binary or decimal form. |
| BIT STRING | 8.6 | Primitive or constructed. Primitive contents begin with unused-bit count (0–7), followed by data bits. Constructed form recursively contains ordered BIT STRING segments. |
| OCTET STRING | 8.7 | Primitive or constructed. Primitive contents are value octets. Constructed form recursively contains ordered OCTET STRING segments. |
| NULL | 8.8 | Primitive; zero contents octets. |
| SEQUENCE | 8.9 | Constructed; components appear in declaration order. OPTIONAL/DEFAULT components may be absent. |
| SEQUENCE OF | 8.10 | Constructed; element encodings appear in collection order. |
| SET | 8.11 | Constructed; BER sender chooses component order. OPTIONAL/DEFAULT components may be absent. |
| SET OF | 8.12 | Constructed; element order need not be preserved by encode/decode. |
| CHOICE | 8.13 | Encoded as the selected alternative; identifier tag is the selected type's tag. |
| Tagged / prefixed type | 8.14 | Effective tag and explicit/implicit behavior follow the ASN.1 tagged-type definition. Do not blindly wrap every value in another TLV. |
| OpenType | 8.15 | Encode the complete encoding of the selected governing ASN.1 type; selector/object-set resolution is required before the payload can be interpreted. |
| InstanceOf | 8.16 | Encoded using the specified UNIVERSAL 8 implicit SEQUENCE structure with type-id and explicitly tagged value. |
| EmbeddedPdv | 8.17 | Encoded according to the X.680 EMBEDDED PDV structure; data-value octets use the identified transfer syntax. |
| External | 8.18 | Encoded using the specified UNIVERSAL 8 implicit SEQUENCE and its optional references/descriptor plus encoding CHOICE. |
| ObjectIdentifier | 8.19 | Primitive; ordered base-128 subidentifier encoding, with the first two arcs combined and minimal subidentifier octets. |
| RelativeObjectIdentifier | 8.20 | Primitive; ordered base-128 relative subidentifier encoding. |
| InternationalizedResourceIdentifier / RelativeIRI | 8.21 / 8.22 | Dedicated OID-IRI and relative OID-IRI contents rules; not OBJECT IDENTIFIER aliases. |
| Restricted CharacterString types | 8.23 | Type-specific repertoire and contents rules; not arbitrary unchecked bytes. |
| Unrestricted CharacterString | 8.24 | Separate contents rules from restricted character strings. |
| Useful Types (GeneralizedTime, UTCTime, ObjectDescriptor) | 8.25 | Encode as the corresponding X.680 definitions; do not import DER-only restrictions from clause 11 into BER. |
| TIME and useful time types | 8.26 | TIME, DATE, TIME-OF-DAY, DATE-TIME, and DURATION have dedicated contents rules. |
| DER time restrictions | 11.7 / 11.8 | These clauses restrict GeneralizedTime/UTCTime under DER; they are not the BER type-encoding clauses. |

This is a clause map, not a claim that every row has a complete Jiesheng contract. The full standards matrix must also cover ObjectDescriptor, EXTERNAL, EMBEDDED PDV, CHARACTER STRING, all character repertoires, OID-IRI forms, and source-defined tagged/open types. Every row needs exact subclauses, valid/invalid examples, sender alternatives, Decode acceptance, and resource behavior.

#### C. Constructed string semantics

Constructed BIT STRING and OCTET STRING are segmentation representations of one abstract string, not generic nested-value containers.

- Segment order is significant; segment boundaries have no abstract significance.
- Each segment is encoded using the same universal string type.
- For BIT STRING, every segment except possibly the last has a bit length divisible by eight.
- Decode concatenates segment payloads into one abstract value.
- Decode validates segment type/order, unused-bit count, padding, and aggregate boundaries.
- Where the type clause permits primitive and constructed forms, BER Decode accepts both.

The abstract value must not expose BER segment boundaries as application-level collection elements. Segmentation belongs to the BER wire representation and Decode trace.

#### D. Constructed types and tagging

- SEQUENCE preserves declaration order. Decode maps child encodings to component identities and handles absent OPTIONAL/DEFAULT components using the source type and tag-resolution rules.
- SET has unordered abstract components. BER permits sender-chosen component order. Decode identifies components by tags and handles ambiguous or duplicate assignments under the ASN.1 type contract.
- SEQUENCE OF preserves element order. SET OF does not promise order preservation.
- CHOICE adds no wrapper by itself; the selected alternative is encoded directly.
- IMPLICIT tagging replaces the effective tag while retaining the underlying type's contents and primitive/constructed behavior as specified. EXPLICIT tagging adds a constructed wrapper containing the complete inner encoding.
- Tag derivation, nested tagging, and AUTOMATIC TAGS must be specified from X.680/X.690, not guessed from a tag number.

The BER profile must model component identity independently of observed wire order. ASN.1 SET must not inherit NAS SequenceLayout semantics.

#### E. BER, DER, and CER are separate profiles

Do not accidentally apply DER-only rules to BER. For example, X.690 §11.6 orders SET OF component encodings for DER, and §§11.7–11.8 impose canonical time-string restrictions for GeneralizedTime and UTCTime. Those are not BER acceptance restrictions. BER useful-type encoding is specified in §8.25; newer TIME-family encoding is specified in §8.26. This distinction must be represented in profile-specific Encode/Decode contracts.

BER permits sender alternatives, including definite/indefinite lengths for constructed values and primitive/constructed string forms where allowed. DER and CER add canonical restrictions. They are separate profiles, not a stricter decoder switch.

For this design, BER is the only first profile. DER/CER are out of scope. BER Encode may choose one documented legal representation. BER Decode must accept all legal alternatives in the supported type subset and within configured resource limits. Future DER/CER support requires separate contracts and conformance tests.

### 5.1.4 Initial BER worked vectors and rejection cases

These vectors make the clause map executable and expose the difference between BER acceptance and a single preferred encoder representation. They are design fixtures; they are not yet a committed test suite.

| Case | Bytes (hex) | Expected abstract result / decision | Basis |
|---|---|---|---|
| BOOLEAN FALSE | 01 01 00 | Decode FALSE | X.690 8.2 |
| BOOLEAN TRUE, encoder-preferred example | 01 01 FF | Decode TRUE | X.690 8.2 |
| BOOLEAN TRUE, alternate legal contents | 01 01 01 | Decode TRUE; a BER decoder must not require FF | X.690 7.3, 8.2.2 |
| INTEGER 0 | 02 01 00 | Decode integer zero | X.690 8.3 |
| INTEGER 127 | 02 01 7F | Decode 127 | X.690 8.3 |
| INTEGER 128 | 02 02 00 80 | Decode 128; leading 00 is required to keep the value positive | X.690 8.3 |
| INTEGER -128 | 02 01 80 | Decode -128 | X.690 8.3 |
| NULL | 05 00 | Decode NULL | X.690 8.8 |
| SEQUENCE { INTEGER 1, INTEGER 2 } | 30 06 02 01 01 02 01 02 | Decode ordered components 1 then 2 | X.690 8.9 |
| Same SEQUENCE, indefinite length | 30 80 02 01 01 02 01 02 00 00 | Decode same value; EOC closes this constructed value | X.690 8.1.3.6, 8.1.5, 8.9 |
| Constructed OCTET STRING containing segments AB and empty | 24 06 04 02 41 42 04 00 | Decode one OCTET STRING value AB; segment boundary is not abstract data | X.690 8.7 |
| BIT STRING with five data bits 10100 | 03 02 03 A0 | Decode a five-bit value; unused-bit count is 3 | X.690 8.6 |
| SET with BOOLEAN TRUE and INTEGER 2, sender-selected order | 31 06 02 01 02 01 01 01 | Decode a SET value independent of component transfer order | X.690 8.11 |
| CHOICE selects INTEGER 5 | 02 01 05 | Decode the selected INTEGER alternative; no CHOICE wrapper | X.690 8.13 |
| EXPLICIT context tag [0] around INTEGER 5 | A0 03 02 01 05 | Decode context-specific constructed wrapper then inner INTEGER | X.690 8.14; X.680 tagging contract |
| IMPLICIT context tag [0] replacing INTEGER tag | 80 01 05 | Decode context-specific primitive tag as INTEGER under the source type | X.690 8.14; X.680 tagging contract |

The following are must-reject fixtures for a BER decoder, subject to the exact input context:

| Malformed input | Expected decision | Reason |
|---|---|---|
| 01 00 | Reject | BOOLEAN contents must contain exactly one octet |
| 01 02 00 00 | Reject | BOOLEAN contents length is not one |
| 02 02 00 7F | Reject | INTEGER has redundant positive sign octet |
| 02 02 FF 80 | Reject | INTEGER has redundant negative sign octet |
| 04 80 41 00 00 | Reject | Primitive OCTET STRING cannot use indefinite length |
| 04 82 01 | Reject | Truncated long-form Length |
| 00 00 as a top-level data value | Reject | EOC is not an ordinary value encoding |
| Definite parent whose child crosses its declared end | Reject | Child extent exceeds parent boundary |
| Indefinite parent with no matching EOC before input end | Reject | Unterminated constructed value |

The SET vector deliberately demonstrates that BER does not impose DER's tag-sorted SET ordering. The BOOLEAN TRUE alternate vector demonstrates that a receiver must accept permitted non-zero TRUE octets, not only the encoder's preferred FF. The indefinite SEQUENCE demonstrates that EOC is scoped to the active indefinite constructed value.

For every vector, the eventual test record must include: source ASN.1 definition, expected typed value, exact consumed byte count, final cursor, error category (if rejected), and the profile/resource budget used. A successful Decode followed by Encode equality is not the sole oracle: the decoded field identities and abstract values must be checked independently.


### 5.2 PER is a future independent profile

PER is specified by ITU-T X.691 / ISO/IEC 8825-2. It is not a BER variant and does not use BER Identifier/Length/Contents framing.

The architecture must preserve information needed by a future PER profile, including:

- aligned PER and unaligned PER as distinct variants;
- bit-oriented input/output and explicit bit-order conventions;
- constrained, semi-constrained, and unconstrained whole-number handling;
- constrained and unconstrained lengths;
- length determinants and fragmentation;
- OPTIONAL/DEFAULT presence maps;
- CHOICE root alternatives and extension alternatives;
- SEQUENCE extension markers, extension presence bitmaps, and extension additions;
- SIZE and permitted-alphabet constraints;
- alignment rules and normally-small forms;
- open types and unknown extension payload retention.

These belong to PER profile semantics. They must not be placed in BER primitives or added as unconditional generic constructors. PER is not implemented in this phase. The design must show that the canonical model and source metadata retain all information a later PER profile needs.

## 6. Shared runtime boundary

Share lifecycle and infrastructure, not incompatible wire semantics.

| Shared infrastructure | Profile-specific semantics |
|---|---|
| Load orchestration and provenance | BER/PER/NAS/PFCP source lowering |
| Immutable plan ownership/cache | Profile-specific executable plan nodes |
| Per-call lifecycle | BER octet operations vs PER bit operations |
| Resource budget framework | Profile-specific cost units/accounting |
| Error envelope and diagnostics | Profile-specific malformed-wire errors |
| Abstract value bridge | Profile-specific value representation |
| Dispatch framework | BER tag, PER alternative, NAS message/IE selection |

The cursor design must support a canonical bit position and checked octet-aligned operations. A byte-only cursor is insufficient for PER. A generic bit cursor alone is also insufficient: bit order, alignment, fragmentation, extension handling, and constrained-number semantics remain explicit profile rules.

Keep the canonical type graph, abstract value, source contract/provenance, profile-specific plan, and per-call state distinct.

## 7. Source representation and Protobuf boundary

Protobuf DescriptorSet is a source representation for structured values. It is not a complete ASN.1 type system and does not define BER/PER wire behavior.

| Protobuf representation | Candidate canonical meaning | Limitation |
|---|---|---|
| bool | Boolean | Usually direct value-domain correspondence |
| signed/unsigned integer scalar | Integer | Exact ASN.1 range and encoding constraints need metadata |
| enum | Enumerated | Numeric assignments, extensibility, unknown-value policy |
| bytes | OctetString | Does not represent BIT STRING |
| message | Sequence-like structured value | Does not imply ASN.1 SET, tagging, or BER constructed encoding |
| oneof | Choice-like selection | Preserve selector and presence semantics |
| repeated field | SequenceOf candidate | Not SetOf without explicit set semantics |
| optional/presence | Component presence candidate | Distinguish proto2/proto3 presence/default behavior |
| custom options | Typed metadata | Versioning, validation, provenance required |

Protobuf does not directly encode all ASN.1 information: SET-vs-SEQUENCE intent, tagging defaults, explicit/implicit tagging, subtype constraints, extension markers/additions, object-set/open-type relationships, many string/time distinctions, and ASN.1 parameterization.

Where required, SourceContract must carry typed, versioned metadata with provenance. Each item needs source, normative meaning, canonical destination, profile use, validation, and missing/unknown/conflict behavior.

Do not infer ASN.1 semantics from superficially similar Protobuf constructs. Mark a mapping DIRECT only when semantics match. Otherwise use PARAMETERIZED, EXPANSION, EXTENSION_REQUIRED, DEFERRED, or UNSUPPORTED.

## 8. Crosswalk: ASN.1, BER, CoreSyntax, and historical C1–C11

This is a reconciliation proposal, not constructor approval.

| ASN.1 concept | BER concept | Canonical abstract/encoding name | Historical C node | Relationship |
|---|---|---|---|---|
| INTEGER / BOOLEAN / ENUMERATED | Primitive TLV | Integer / Boolean / Enumerated; BERPrimitiveContents | C1 Primitive | Related; C1 is a generic wire operation, not the type |
| SEQUENCE | Constructed encoding | Sequence; SequenceLayout | C2 Sequence | Abstract type and execution order related, not identical |
| Bounded child contents | Length-delimited contents | BoundedRegion; BERLength | C3 BoundedRegion | No ASN.1 type counterpart |
| CHOICE | Selected alternative | Choice; ChoiceSelection | C4 Choice | Abstract branch structure shared; wire selection is profile-specific |
| OPTIONAL / DEFAULT | Presence/omission encoding | OptionalComponent; DefaultComponent | C5 Presence | Related; Presence alone does not express DEFAULT |
| SEQUENCE OF / SET OF | Repeated element encodings | SequenceOf / SetOf; Repetition | C6 Repeat | Related; generic repetition is broader |
| Component layout | BER tag/content placement | TaggedType; BERIdentifier | C7 Placement | Not equivalent; layout operation |
| Nested constructed type | Nested TLVs | Nested Sequence / Set / type reference | C8 Nested | Type composition, not independent abstract type |
| OCTET STRING | BER octet contents | OctetString; OpaquePayload only when deliberately uninterpreted | C9 OpaqueBytes | Related but not equivalent |
| Open Type / external type | Profile-dependent encapsulated/opaque contents | OpenType; DelegatedValue | C10 Delegate | Related only with typed selector/boundary contract |
| Message/profile entry | Tag-driven selection where applicable | MessageDispatch | C11 Dispatch | Runtime routing, not ASN.1 type |

Historical C1–C11 IDs may remain in audit records. They are not the canonical type vocabulary and are not eleven peer ASN.1 constructors.

### 8.1 Historical CoreSyntax candidate reconciliation

| Historical candidate | Canonical treatment |
|---|---|
| Sequence | Abstract Sequence plus SequenceLayout for wire execution |
| BoundedContainer | BoundedRegion encoding semantic |
| VariantChoice | Abstract Choice plus ChoiceSelection |
| Optional / Presence | OptionalComponent / DefaultComponent; profile-specific presence encoding |
| Repetition | SequenceOf / SetOf where collection semantics apply; otherwise Repetition |
| BitfieldPlacement | BitFieldPlacement encoding semantic |
| SharedBitmaskRegion | Shared bit ownership/layout constraint; not an ASN.1 type |
| AbsolutePlacement | Coordinate/placement semantic; not an ASN.1 type |
| OpaquePreserve | OpaquePayload retention policy |
| DelegatedValueDomain | OpenType only with selector/type relation; otherwise DelegatedValue |

No one-to-one mapping is presumed. One old node may split into several concepts. Several nodes may compose. Some concepts have no ASN.1 counterpart.

## 9. Protocol dialects are separate from BER

NAS and PFCP map their own normative wire semantics into the canonical value model and profile execution abstractions. They are not BER instances.

### 9.1 NAS mapping agenda

These are mapping targets, not claims of BER equivalence.

| NAS form | Candidate canonical mapping | Required evidence |
|---|---|---|
| T | IE presence/selector and protocol-specific tag semantics | IEI width, presence, consumption |
| V | Fixed-width value region | Width, bit order, field ownership |
| TV | Protocol IEI plus fixed value region | Selector match and shared-octet behavior |
| LV | Protocol length prefix plus bounded value region | Width, unit, origin, inclusion, child boundary |
| TLV | Protocol IEI plus length prefix and bounded region | IEI match and independent length semantics |
| LV-E | Extended protocol length prefix plus bounded region | Prefix width, byte order, maximum |
| TLV-E | Extended protocol IEI plus length prefix and bounded region | IEI width, length width, exact boundary |
| Shared/spare octet | BitFieldPlacement and explicit bit ownership | Disjoint/conditional ownership and neighbor preservation |
| Conditional field | OptionalComponent plus typed condition/fact availability | Direction, dependency timing, absent-vs-unknown |
| Count/repetition | SequenceOf where value semantics match, plus profile Repetition | Count source, order, termination, progress |
| Delegated/opaque payload | OpenType or OpaquePayload/DelegatedValue | Boundary, selector, retention, trust contract |

Exact NAS mappings remain owned by [NAS framing and conversion](../../validation/nas/nas-framing.md) and [Existing NAS Schema Mapping](../../validation/nas/nas-schema-mapping.md). Protocol clauses and actual source metadata decide the mapping. Similar names do not prove equivalence.

### 9.2 PFCP mapping agenda

PFCP is an independent reuse test. Its mapping must inspect:
- IE type identifier and length field;
- whether length includes or excludes header fields;
- grouped IE framing and nested boundaries;
- repeated/grouped child ordering;
- conditional and optional fields;
- enterprise/vendor-specific identifiers;
- unknown IE retention and ordering;
- message header and body boundaries.

Do not assume NAS and PFCP length/count rules share the same origin, inclusion, unit, or boundary. Exact PFCP mapping remains open until normative analysis is complete.

## 10. Mapping matrix contract

Every source-to-canonical mapping row must include:

1. source standard/Descriptor item and version;
2. source representation and provenance;
3. ASN.1 abstract type or protocol-dialect construct, if applicable;
4. canonical type/value/component semantic;
5. BER lowering, or NOT_APPLICABLE;
6. future PER information dependency, not a PER implementation;
7. CoreSyntax/IR and ProfilePlan mapping;
8. runtime responsibility;
9. independent Encode obligation;
10. independent Decode obligation and consumed boundary;
11. information-preservation result;
12. status: DIRECT, PARAMETERIZED, EXPANSION, EXTENSION_REQUIRED, DEFERRED, or UNSUPPORTED;
13. missing/unknown/conflict behavior;
14. source clause and evidence reference.

Every supported source construct must preserve all information needed by the canonical model and selected profile. Otherwise Load rejects it or explicitly retains it as opaque metadata under a defined contract.

Round-trip tests alone do not establish mapping correctness. Expected values, field identity, presence, constraints, extension behavior, and wire boundaries require independent evidence.

## 11. Future PER-readiness gate

The architecture may claim PER-READY only when an independent reviewer can trace representative ASN.1 definitions containing all of the following through the source representation and canonical model:

- constrained INTEGER and unconstrained integer;
- SIZE-constrained string and collection;
- OPTIONAL and DEFAULT components;
- extensible SEQUENCE and CHOICE;
- extension additions and unknown additions;
- open type with a governing selector;
- ordered and unordered collection semantics.

The reviewer must show that all required type, value, constraint, presence, extension, and selector information survives Load. The reviewer must also show that a future PER profile can own bit alignment, length determinants, fragmentation, presence maps, and extension encoding without redesigning the canonical type/value model or common runtime lifecycle.

The following do not prove PER readiness by themselves:
- a BitCursor type;
- a PER enum variant;
- arbitrary untyped byte retention;
- BER round-trip tests;
- ASN.1 names in an API without preserved semantics.

PER implementation and proof are outside this design task.

## 12. Open decisions and next work

The following remain open and must not be guessed:

1. Exact ASN.1 subset supported by the first Jiesheng release.
2. Canonical abstract value representation and observable default/presence distinctions.
3. Constraint expression grammar and supported forms.
4. Extensibility and unknown-extension retention contract.
5. Open-type/object-set subset and selector resolution.
6. BER subset, including constructed strings, indefinite lengths, unknown tags, and malformed encodings.
7. Whether recursive/parameterized ASN.1 types are supported or rejected in V1.
8. Exact Protobuf metadata contract needed to preserve non-Protobuf ASN.1 semantics.
9. Complete mapping of current C1–C11 and historical CoreSyntax candidates.
10. Full NAS mapping and independent PFCP mapping.
11. Profile-specific plan shape and shared runtime boundary.

### Required sequence

1. Review the type/value/profile boundary and agree the canonical vocabulary.
2. Complete the ASN.1 type/constraint/presence/extension inventory.
3. Complete the BER semantic contract against X.690.
4. Audit C1–C11 and historical CoreSyntax against the canonical vocabulary.
5. Complete NAS and PFCP dialect mappings from their own normative sources.
6. Update Schema Contract, Semantic Contracts, Architecture, and Rust Runtime to remove conflicting assumptions.
7. Run an independent cross-document review.
8. Obtain Owner acceptance before implementation.

**Current decision: PROPOSED. The type model, encoding profiles, constructor inventory, and implementation are not frozen.**

## 13. Pinned normative baseline and references

The design baseline for this proposal is the 2021 ASN.1 family. Use the following editions for the first clause-level audit:

| Standard | Pinned edition | Role in this design |
|---|---|---|
| ITU-T X.680 / ISO/IEC 8824-1 | 02/2021 | Basic notation, built-in types, values, tagging notation, extensibility grammar |
| ITU-T X.681 / ISO/IEC 8824-2 | 02/2021 | Information object classes, objects, object sets, open-type governing relationships |
| ITU-T X.682 / ISO/IEC 8824-3 | 02/2021 | Constraint notation and semantics |
| ITU-T X.683 / ISO/IEC 8824-4 | 02/2021 | ASN.1 parameterization |
| ITU-T X.690 / ISO/IEC 8825-1 | 02/2021 plus Erratum 1 (09/2021) | BER first profile; CER/DER are separate profiles and are not included by implication |
| ITU-T X.691 / ISO/IEC 8825-2 | 02/2021 | Future PER readiness only; not implemented in this phase |

The 2021 X.680 clause 17.2 BuiltinType inventory is the basis of §4.5. The X.690 profile must be specified against the 2021 edition and its published Erratum 1. Do not mix clauses from superseded editions without recording a compatibility reason.

The following are adjacent encoding-rule families, not in scope for this phase: X.692 Encoding Control Notation, X.693 XML Encoding Rules, and X.696 Octet Encoding Rules. Their existence reinforces that an encoding-rule family is a profile choice over abstract values; it is not the abstract type system itself.

Official references:
- ITU-T X.680 (02/2021): https://www.itu.int/rec/T-REC-X.680-202102-I/en
- ITU-T X.681 (02/2021): https://www.itu.int/rec/T-REC-X.681-202102-I/en
- ITU-T X.690 (02/2021): https://www.itu.int/rec/T-REC-X.690-202102-I/en
- ITU-T X.690 (2021) Erratum 1 (09/2021): https://www.itu.int/itu-t/recommendations/rec.aspx?lang=en&rec=14779

This edition pin is a design baseline, not a clause-by-clause conformance claim. Acceptance still requires a standards traceability matrix containing exact clause references, applicable restrictions, Encode behavior, Decode acceptance, rejection behavior, and test vectors.
