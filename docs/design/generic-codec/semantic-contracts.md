> **Normative owner:** This is the single source of truth for typed semantic domains, CoreSyntax meaning, constructor execution, composition, rejection, resources, and independent Encode/Decode relations. Other documents may summarize or apply these contracts, but must not redefine them. Where another design document conflicts, this document owns the semantics and the conflicting document must be reconciled.

# Generic Codec Semantic Contracts — Detailed Mathematical Definition

**Status:** detailed design amendment; proposed, not frozen  
**Date:** 2026-12-28  
**Scope:** protocol-neutral Codec semantics; NAS first, PFCP second  
**Related design inputs:** [Schema source contract](schema-contract.md); [end-to-end derivation](derivation-and-instantiation.md).  
**Proof-plan reference:** [Formal model and proof obligations](../../verification/formal/formal-verification.md).

This document replaces semantic sketches with explicit domains, constructor rules, invariants, state transitions, and correctness arguments. Its primary purpose is an engineering-level logical consistency review and a reliable design input for detailed Schema work and Rust implementation. It is not written to require Lean, and it does not claim that the definitions have been implemented or machine-proved.

## 0. Decision boundary and notation

A profile P is a versioned declaration of the supported constructors, option interpretations, value types, context facts, resource limits, and protocol adapter interfaces. The profile is finite. The generic correctness claim is quantified over every finite source contract and normalized plan satisfying that profile, not over a list of known message names.

Three kinds of statements are distinct:
1. Definition: fixes the meaning of an object or relation.
2. Assumption/precondition: restricts a theorem's quantified domain and must be independently justified.
3. Theorem obligation: a proposition to be proved; writing it here is not evidence that it has been proved.

No semantic definition may be weakened to a trivially true predicate, an empty admissible domain, an all-zero cost, or an operation that always rejects. Every major relation must have a successful witness and a rejected witness.

Let S be a source contract, D a normalized plan, C an invocation context, X a typed value, B a wire value, Q a resource budget, and O an observable outcome.

## 1. Primitive mathematical domains

### 1.1 Bits, octets, and wire values

Define Bit = {0,1}. Define Octet = { n : Nat | n < 256 }, equivalently Fin 256. A wire value is a finite sequence of octets:

    Wire := List Octet

There is no implicit conversion from Nat to Octet. Conversion from an integer succeeds only with a proof that 0 ≤ n < 256. Overflow is an error, never modular truncation unless a specific protocol constructor explicitly defines modular arithmetic.

Define bit length:

    bitLength(B) := 8 * length(B)

The canonical absolute bit coordinate is zero-based and MSB-first. For absolute bit position p:

    octetIndex(p) := p / 8
    bitIndexMSB(p) := p mod 8
    bitAt(B,p) := bit (7 - bitIndexMSB(p)) of B[octetIndex(p)]

bitAt is defined only when p < bitLength(B). Bit numbering within an octet is independent of the byte order used to interpret multi-octet scalar values.

For an unsigned big-endian bit field of width w starting at p:

    readBE(B,p,w) := Σ(i=0..w-1) bitAt(B,p+i) * 2^(w-1-i)

Little-endian or protocol-specific scalar interpretation must be a separately named function with its own inverse theorem. It must not be selected by silently changing bitAt.

### 1.2 Coordinate frames

A bare Nat is not a sufficient coordinate type. Define:

    Coord := { frame : FrameId, offset : Nat }

FrameId identifies one of AbsoluteWire, ParentRegion(regionId), Segment(segmentId), Placement(anchorId), or FieldLocal(fieldId).

Each frame has an explicit origin in absolute BitPos. Conversion to absolute position is:

    toAbs(frame, offset) := origin(frame) + offset

It is defined only if the frame is live and the offset is within its declared extent. The inverse conversion is defined only for positions inside that frame.

Required laws:
- toAbs/fromAbs are inverse on valid frame members;
- frame containment is preserved;
- coordinate addition cannot cross a frame boundary without explicit conversion;
- bit/octet conversion preserves alignment conditions;
- descriptor offsets declare their frame and unit.

An octet offset is never silently interpreted as a bit offset.

### 1.3 Regions and cursors

A region is a half-open absolute bit interval:

    Region := { id : RegionId, start : BitPos, end : BitPos }
    RegionWF(R) := R.start ≤ R.end

Containment is R1 ⊆ R2 iff R2.start ≤ R1.start and R1.end ≤ R2.end. Two regions are disjoint iff R1.end ≤ R2.start or R2.end ≤ R1.start.

Empty regions are permitted only for constructors whose semantics explicitly permit zero-width consumption.

A cursor is:

    Cursor := { pos : BitPos, limit : BitPos, region : RegionId }

CursorWF requires pos ≤ limit and that the active region owns [pos,limit). Every successful primitive returns an exact cursor position. Failed operations do not expose an advanced cursor unless the public contract explicitly makes partial consumption observable; default behavior is atomic failure with no committed cursor/output.

### 1.4 Typed identities

Use disjoint identity types, not interchangeable integers:
- SourceId: descriptor file, descriptor-set digest, schema version;
- MessageId: fully qualified message identity within SourceId;
- FieldId: MessageId plus field number/name and source provenance;
- RuleId: stable custom-option/rule identity;
- NodeId: normalized plan node identity;
- RegionId, SegmentId, AnchorId, BranchId, FactId, InterfaceId.

A runtime occurrence identity is separate:

    InstancePath := List (FieldId × Nat)

The Nat in InstancePath is a repeated-item index, not a schema field identity. Field identity and occurrence identity must survive Decode and remain available to field-level assertions.

### 1.5 Typed values and presence

Define a closed value algebra derived from the accepted Protobuf subset:

    Value :=
      UInt(width, Nat)
    | SInt(width, Int)
    | Bool(Bool)
    | Enum(EnumId, Int)
    | Bytes(List Octet)
    | Text(ValidatedText)
    | Message(MessageId, FieldMap)
    | Repeated(FieldId, List Value)
    | OneOf(OneOfId, BranchId, Value)

A FieldMap is a finite map keyed by FieldId; duplicate field keys are impossible by construction. Every value satisfies the field's declared carrier type and representability constraints. Protocol value admissibility is direction-specific and is defined by PrimitiveSpec in §3.3; it is not an unconditional property of the Value algebra.

Field presence is:

    Presence(A) := Absent | Present(A)

Present(0), Present(false), and Present(empty bytes) are distinct from Absent. Presence is not inferred from a default scalar value.

Condition evaluation uses a separate knowledge domain:

    Knowledge(A) :=
      Known(A)
    | KnownAbsent
    | NotYetAvailable
    | ExternalInputMissing
    | Contradictory(reason)

NotYetAvailable is not false. ExternalInputMissing is not a protocol field omission. Contradictory is not unknown. Unsupported and ResourceExhausted are execution outcomes, not field values.

### 1.6 Context and scope

A context is a typed finite map keyed by (namespace, FactId, InstancePath), where namespace is one of StaticLoad, ProtocolMessage, LexicalScope, or CallerInput. The map has unique keys. Lookup returns Knowledge and never silently chooses among duplicates.

Scope resolution follows the declared lexical chain: current instance, nearest parent/ancestor as specified, then explicitly permitted external namespace. Sibling scopes are not visible unless the source contract explicitly declares an export/import relation.

A condition may read only facts in its declared dependency set. Each dependency has a type, namespace, scope rule, direction, and availability point.

## 2. Source contract and Load semantics

### 2.1 SourceContract

A SourceContract is the tuple:

    S = (sourceId, profileVersion, descriptorGraph,
         typedOptions, registry, clauseMap, unknownOptionsRaw)

unknownOptionsRaw retains every unrecognized option/extension's field number, wire type, raw encoded value, descriptor path, and source artifact provenance. A parser that discards unknown option bytes cannot satisfy this SourceContract.

It contains:
- exact DescriptorSet identity and digest;
- message/field/enum types, cardinality, explicit presence, oneof membership;
- meaningful declaration and wire-layout ordering;
- every typed custom option and extension that can affect wire meaning;
- message dispatch and protocol registry metadata;
- source provenance and applicable normative clause references;
- unknown options, with explicit classification of whether they can affect wire meaning.

A descriptor field number is not a wire offset or protocol IE identifier unless an explicit reviewed mapping says so.

### 2.2 Independent source meaning

MeaningSource(P,S) is an independently defined interpretation of normative protocol clauses and the reviewed source contract. It denotes:
- admissible structured values for Encode;
- permitted wire representations for those values;
- admissible received wire values;
- decoded typed values and field/occurrence identities;
- consumed boundaries and retained/skipped information;
- mandatory rejection cases and observable error categories;
- structural/resource limits that belong to the profile contract.

MeaningSource must not call Load, Rust, Go, or test fixtures to decide protocol meaning. Fixtures are witnesses to the independently stated relation.

### 2.3 Source well-formedness and support

Define SourceWF as a conjunction of separately defined static predicates:

    SourceWF(P,S) :=
      IdentityWF(S)
      ∧ DescriptorGraphWF(S)
      ∧ TypedOptionsWF(P,S)
      ∧ ReferenceWF(S)
      ∧ ScopeWF(S)
      ∧ LayoutWF(P,S)
      ∧ ConditionWF(P,S)
      ∧ LengthCountWF(P,S)
      ∧ DispatchWF(P,S)
      ∧ ProvenanceWF(S)
      ∧ UnknownOptionPolicy(P,S)

Each conjunct must have a constructive definition and negative examples. In particular:
- references resolve uniquely under declared scope rules;
- every wire-affecting option is understood or causes rejection;
- every required source construct belongs to the supported profile;
- lengths, counts, units, offsets, and boundaries are non-contradictory;
- condition dependencies are typed and have a defined availability strategy;
- branch selection is deterministic or declares a deterministic priority policy;
- the source graph is finite and recursive/repeated execution has a well-founded bound.

Do not use a single opaque predicate whose implementation is unconstrained.

### 2.4 Normalized plan

A normalized plan is an immutable finite tree/graph:

    D = (profileId, rootNodes, nodeTable, fieldTable,
         ruleTable, regionTable, dispatchTable, provenance)

Version 1 Plan is a finite acyclic graph (DAG); arbitrary cycles are rejected during Load. Shared immutable subplans may be referenced by multiple parents. Recursive protocol schemas require an explicit future recursive-reference constructor with a bounded execution contract; they are not represented by unchecked graph cycles.

Every plan node has:
- stable NodeId and source provenance;
- a typed constructor and typed parameters;
- explicit child ordering;
- explicit region/frame ownership;
- a statically checked dependency set;
- source-option references;
- a declared supported-semantics version.

The plan contains no unresolved source references, untyped offsets, duplicate identity keys, unknown required options, or implicit runtime guesses.

PlanWF(P,D) is the corresponding normalized invariant and must make every execution judgment well-defined.


### 2.4.1 Three distinct objects: Grammar, IR, and Plan

To avoid conflating a language definition, a syntax tree, and an executable plan, use these three distinct objects. They are artifacts of different stages, not three public APIs:

| Object | Definition | Bound to a concrete protocol instance? | Executable? |
|---|---|---:|---:|
| CoreSyntax Grammar | Constructor set, typed parameters, well-formedness rules, and composition rules | No | No; it is the language definition |
| CoreSyntax IR | Protocol-neutral normalized structure produced by deterministic, lossless lowering of Schema; retains typed parameters, dependencies, and provenance | Retains source identity but not runtime message-entry binding | No; it is a compiler intermediate representation |
| Plan | Immutable executable structure produced after reference resolution, Profile/message binding, static checks, and precomputation | Yes | Yes; Runtime executes it |

Load remains the only public loading operation. Its internal stages are Descriptor frontend, Source Contract validation, Schema-to-CoreSyntax-IR lowering, and IR-to-Plan instantiation. Public Load returns only Loaded(ProfilePlan) or a typed LoadError. CoreSyntax IR may be exported for diagnostics, audit, and tests, but it is not a second public loading API.

The symbol D in §2.4 of semantic-contracts.md and in the architecture denotes a **ProfilePlan**, not CoreSyntax Grammar or CoreSyntax IR. A ProfilePlan may contain shared message entries and reusable subplans.

### 2.1.2 Plan granularity

V1 Load returns one ProfilePlan, not separately compiled and duplicated plans for every message. A ProfilePlan contains at least:

- Profile identity, version, and provenance;
- DispatchTable: unique mapping from message/IE entry keys to MessageEntry;
- MessageEntry: concrete message root, boundary contract, and message-level metadata;
- NodeTable: shared immutable normalized nodes;
- Field/Rule/Region/Placement metadata tables;
- subplan references and complete provenance relations.

A MessageEntry may reference a shared NestedValuePlan. A shared structure is normalized once within a ProfilePlan; multiple references must not create semantically divergent copies. Any future cross-Profile cache requires a complete Profile/Schema/Registry/semantic-version cache key and a separately specified lifecycle.

Each Decode/Encode invocation creates its own CallState: Cursor, current MessageEntry, InstancePath, fact environment, repeat index, temporary output/value, and resource accounting. CallState never mutates the shared ProfilePlan. The ProfilePlan is a DAG whose nodes may have multiple parents, but arbitrary cycles are forbidden. Recursive Schema is rejected at Load in V1 unless an explicit recursive-reference contract is separately accepted.

### 2.5 Load relation and preservation

Use a relation rather than defining source meaning by implementation behavior:

    LoadSpec(P,S,D,result)

where result is Loaded(D) or LoadError(error, sourceLocation).

Load soundness:

    ∀P,S,D.
      ProfileOK(P) ∧ SourceWF(P,S) ∧ LoadSpec(P,S,D,Loaded(D))
      → PlanWF(P,D) ∧ ObsEq(MeaningSource(P,S), MeaningPlan(P,D))

Load completeness:

    ∀P,S.
      ProfileOK(P) ∧ SourceWF(P,S)
      → ∃D. LoadSpec(P,S,D,Loaded(D))
           ∧ ObsEq(MeaningSource(P,S), MeaningPlan(P,D))

Load rejection:

    ∀P,S.
      RequiredUnsupported(P,S) ∨ ContradictorySource(S)
      ∨ UnknownWireAffectingOption(S)
      → LoadSpec(P,S,_,LoadError(requiredErrorClass,_))

ObsEq is observational equivalence, not descriptor-tree equality. It compares:
1. Encode admissible domains and permitted wire results;
2. Decode admissible domains, values, consumed ends, and retained information;
3. mandatory rejection classes/stages;
4. contract-visible resource limits and structural bounds.

Load completeness is relative to SourceWF and the finite supported profile. It does not require accepting malformed descriptors.

### 2.6 Actual DescriptorSet bridge

For a real protocol instance, the evidence chain is:

    source DescriptorSet bytes/digest
      → parsed source representation
      → formal SourceContract S
      → actual loader output D_actual
      → formal normalized plan D
      → proof/check that D_actual represents D

A manually authored Lean snapshot proves only facts about that snapshot. It is not Load evidence. Extraction/parsing must preserve custom options and provenance and be reproducible from the pinned source artifact.

### 2.7 Core vocabulary and ASN.1-aligned type model

**Status: PROPOSED; not accepted or frozen.** This section defines target terminology and semantic layers. It does not authorize implementation or Schema migration. Existing §4 contracts remain the detailed execution baseline until this proposal is reconciled with every dependent section.

#### 2.7.1 Standards basis and scope

Use ASN.1 as the primary reference for abstract type names, component composition, and constraints. Use 3GPP standards as the source of IE, M/O/C, identifier, and wire-layout requirements. Treat BER, DER, and PER as encoding-rule families, not as mandatory wire formats for NAS, GTP, or PFCP.

References: ITU-T X.680 (basic notation/types), X.681 (information object classes/sets), X.682 (constraints), X.683 (parameterization), X.690 (BER/CER/DER), X.691 (PER), 3GPP TS 24.501 (5GS NAS), and TS 29.244 (PFCP). This is an ASN.1-aligned subset, not a commitment to implement the complete ASN.1 language or complete BER/PER in V1.

#### 2.7.2 Five concepts that must remain distinct

| Concept | Question | Semantic owner |
|---|---|---|
| Abstract Type | What values can be represented? | TypeExpr |
| Component | Where does a typed value occur in a containing type? | Component metadata |
| Constraint | Which values/structures are admissible? | ConstraintSet |
| Presence | Does a component occur in this direction/context? | PresenceSpec |
| Wire Encoding | Which bits/octets represent the value? | WirePlan / encoding-rule profile |

A 3GPP Information Element (IE) is a protocol-level component/descriptor, not a new abstract data type. An IE may carry an INTEGER, BIT STRING, OCTET STRING, SEQUENCE, CHOICE, or repeated structure. Its protocol identity and occurrence metadata do not redefine its value type.

#### 2.7.3 ASN.1-aligned TypeExpr vocabulary

| ASN.1 term | Jiesheng TypeExpr | Abstract meaning | Separate wire/constraint facts |
|---|---|---|---|
| BOOLEAN | Boolean | Two-valued logical value | Width and bit position |
| INTEGER | Integer | Mathematical integer | Signedness, width, byte/bit order, value domain |
| ENUMERATED | Enumerated | Named integer alternatives | Code mapping and extension policy |
| BIT STRING | BitString | Bit vector | Bit length and bit order |
| OCTET STRING | OctetString | Octet sequence | Octet length |
| NULL | Null | Null value | Protocol framing may still exist |
| SEQUENCE | Sequence | Ordered named components | Physical layout/Placement |
| CHOICE | Choice | Exactly one selected alternative | Selector source and branch framing |
| SEQUENCE OF | SequenceOf | Ordered collection of values | Termination, cardinality, execution limits |
| Type reference | TypeRef(TypeId) | Reuse a declared type | Shared-node identity and scope |

Use Integer/Enumerated for numeric values and named codepoints. Use BitString when bit identity and bit length are part of the abstract value. A four-bit NAS numeric field is not automatically a BitString merely because it occupies four wire bits.

SequenceOf is the V1 collection candidate because order is observable in NAS. Defer SET and SET OF until a NAS/PFCP requirement justifies them and the design defines order-insensitive equality, wire ordering/canonicalization, and duplicate handling. Do not silently interpret a repeated Protobuf field as SET OF.

REAL, OBJECT IDENTIFIER, character-string families, and other ASN.1 types are outside the initial binary subset unless protocol evidence requires them. The type model must remain extensible.

#### 2.7.4 Component, Presence, and Condition

A Component is a named occurrence of a type:

```
Component {
  field_id
  type: TypeExpr
  presence: PresenceSpec
  constraints: ConstraintSet
  wire_binding: WireBinding
  provenance
}
```

Presence is a Component property, not a data type or standalone value constructor:

```
PresenceSpec :=
    Required
  | Optional
  | Conditional(Condition)
  | Defaulted(DefaultValue)
```

Required means the component must occur in the applicable direction. Optional means it may be absent without a protocol condition. Conditional means occurrence follows a typed predicate and an explicit fact-availability strategy. Defaulted means absence denotes a specified abstract value and follows the encoding rule's omission behavior; it is not an alias for Optional.

3GPP M/O/C maps to Required/Optional/Conditional. This mapping does not assume identical sender and receiver behavior. Encode and Decode presence predicates remain independent. Protobuf optionality does not determine wire presence.

Condition is a typed Boolean expression over declared facts (equality, membership, presence, negation, conjunction, disjunction). Each reference identifies field/instance scope, direction, and availability strategy. Unknown is not False. External procedure/session applicability metadata is not silently promoted to a wire-level Condition.

#### 2.7.5 Constraint vocabulary

| Constraint | Applies to | Meaning |
|---|---|---|
| ValueRange / ValueSet | Integer, Enumerated | Admissible abstract values |
| SIZE | BitString, OctetString, SequenceOf | Abstract length in the type's unit |
| Cardinality | SequenceOf | Direction-specific element-count bounds |
| ComponentConstraint | Sequence / Choice | Constraints on named components/alternatives |
| RelationConstraint | Multiple components | Typed cross-field relation |
| ExtensionPolicy | Extensible types/alternatives | Unknown extension handling |

SIZE is not a wire Length determinant. SIZE constrains an abstract value; a Length determinant frames a wire region. SequenceOf cardinality is not automatically a wire Count. A Count implies cardinality only when the source contract proves it counts exactly those elements and the implication is direction-correct.

CarrierDomain, EncodeDomain, and DecodeDomain remain independent. A receiver may preserve a representable Spare/Reserved codepoint even when Encode must not emit it.

#### 2.7.6 Wire vocabulary: BER and 3GPP

| Wire term | Generic role | Important distinction |
|---|---|---|
| Tag | BER identifier: class, number, primitive/constructed bit | Not interchangeable with NAS IEI |
| Identifier / IEI | Protocol selector or IE identity | NAS/GTP/PFCP encode identifiers differently |
| Length determinant | Frames a value/region | BER Length, PER length determinant, and protocol Length fields differ |
| Count determinant | Carries a repeated-element count | Not abstract SIZE/Cardinality |
| Selector | Selects a CHOICE branch or dispatch entry | May be pre-read, at-cursor, or positioned |
| Region | Explicit bounded interval | Generic execution boundary |
| Placement | Positions fields/segments in a coordinate frame | Layout, not abstract type |
| ByteOrder / BitOrder | Numeric and bit-coordinate interpretation | Wire properties |
| Terminator | Ends a marker-terminated region/list | Protocol wire behavior |

BER Tag and 3GPP IEI may both identify content, but their structures and semantics differ. They may lower to a shared selector/identifier role only if their distinct wire contracts remain explicit. Do not force all protocols into one universal TLV node.

NAS Type 1/2/3/4/6 IE formats and GTP/PFCP TV/TLV variants are source-level wire patterns. Lower them compositionally into values, selectors, length/count determinants, regions, and placement. They are not abstract types or protocol-specific Runtime constructors.

#### 2.7.7 Extension, unknown values, opaque data, and delegation

Keep distinct:
- ASN.1 extensibility: future additions permitted by a type's extension contract;
- Spare/Reserved: protocol-defined codepoints/bits with explicit sender/receiver handling;
- Unknown IE/identifier: identifier not mapped by the current Profile;
- OpaqueBytes: bounded bytes whose inner structure is not interpreted, with explicit retention policy;
- Delegate: bounded handoff to another Codec under an explicit interface/error contract;
- Open type: abstract type selected through an information-object/table relation.

Open type is not synonymous with OpaqueBytes or Delegate. It is not assumed to be a V1 constructor until a concrete NAS/PFCP mapping requires it. Unknown extension preservation must not be inferred from Spare handling.

#### 2.7.8 Reclassification of the current eleven constructors

| Current constructor | Proposed layer/name | Proposed disposition |
|---|---|---|
| Primitive | Primitive Type + primitive WirePlan | Keep a primitive execution node; its abstract type is Boolean/Integer/Enumerated/BitString/OctetString/Null. Do not rename every leaf Scalar. |
| Sequence | Sequence Type / sequential layout | Keep; abstract component order and physical layout are separate. |
| BoundedRegion | Region / length framing | Keep as a WirePlan boundary; Length is a determinant/expression, not a type. |
| Choice | Choice Type + selector WirePlan | Keep; selector source and branch mapping are wire metadata. |
| Presence | Component.PresenceSpec | Remove as a standalone constructor after all dependent contracts migrate. |
| Repeat | SequenceOf Type + repeat WirePlan | Abstract collection becomes SequenceOf; termination/cardinality/limits remain separate wire semantics. |
| Placement | Placement WirePlan | Keep as physical layout, not abstract value type. |
| Nested | TypeRef / shared subplan reference | Replace special nested constructor; preserve instance Scope and boundaries. |
| OpaqueBytes | OctetString + opaque retention policy | Keep bounded opaque operation; Opaque is not an ASN.1 primitive type. |
| Delegate | Delegate WirePlan | Keep explicit Codec handoff boundary. |
| Dispatch | ProfilePlan.DispatchTable | Move message/IE entry routing outside TypeExpr and ordinary PlanNode; use Choice for in-message alternatives. |

This is a target classification, not an approved deletion/rename list. Existing contracts remain authoritative until dependent sections and mappings are reconciled. This proposal changes no Schema field, option number, Registry entry, or Rust symbol.

#### 2.7.9 Target two-plane model

```
TypeExpr
  = Boolean | Integer | Enumerated | BitString | OctetString | Null
  | Sequence(Component*)
  | Choice(Alternative*)
  | SequenceOf(TypeExpr)
  | TypeRef(TypeId)

Component
  = FieldId × TypeExpr × PresenceSpec × ConstraintSet
    × WireBinding × Provenance

WirePlan
  = PrimitiveEncoding(TypeExpr, PrimitiveWireSpec)
  | SequenceLayout(OrderedBindings)
  | ChoiceLayout(SelectorSpec, BranchPlans)
  | SequenceOfLayout(Termination, Cardinality, ElementPlan)
  | Region(BoundarySpec, ChildPlan, TailPolicy)
  | Placement(SegmentPlan*)
  | OpaqueBytes(LengthSpec, RetentionPolicy)
  | Delegate(InterfaceId, BoundarySpec, InterfaceContract)

ProfilePlan
  = DispatchTable × MessageEntry* × SharedNodeTable × Provenance
```

This is a conceptual target, not frozen grammar. TypeExpr alone does not determine bit positions, byte order, Tag/IEI representation, or Length framing. WirePlan supplies those facts without changing the abstract type.

#### 2.7.10 Adoption sequence and non-goals

Before replacing the current execution grammar:
1. Map the pinned NAS Schema standards-first into TypeExpr, Component, constraints, and WirePlan.
2. Check NEWNAS independently; do not infer its options/Registry from NAS.
3. Complete the PFCP reuse/gap inventory.
4. Reconcile every current constructor contract and composition example against the two-plane model.
5. Synchronize grammar coverage, Schema requirements, Rust mapping, and formal vocabulary.
6. Obtain independent review and explicit Owner acceptance.

This proposal does not turn Jiesheng into a general ASN.1 compiler; require NAS/GTP/PFCP to use BER/PER; equate Tag with IEI, SIZE with Length/Count, or OPTIONAL with 3GPP Conditional; or authorize Schema migration, Rust implementation, or formal proof work.

### 2.7.11 Constructor-by-constructor lowering contract

This matrix makes the proposed two-plane split operational. The Type plane describes the abstract value. The Wire plane describes its physical representation. One current PlanNode may lower to several target objects. Lowering must preserve observable behavior; it is not a mechanical rename.

| Current node | Type plane | Component / constraint plane | WirePlan plane | Required preservation |
|---|---|---|---|---|
| C1 Primitive(PrimitiveSpec) | Boolean, Integer, Enumerated, BitString, OctetString, or Null, selected by abstract value semantics | FieldId; directional Carrier/Encode/Decode domains; enum mapping; reserved policy; provenance | PrimitiveEncoding(type, width, unit, signedness, byte/bit order, bit mapping); parent supplies position | Preserve representable carrier set, independent Encode/Decode domains, bit ownership, width/unit, sign interpretation, and exact consumed extent. Storage type alone never chooses abstract type. |
| C2 Sequence(children, tail) | Sequence(Component*) when it represents an abstract ordered structure | Component order, FieldId identity, per-component Presence/Constraint | SequenceLayout(ordered bindings, cursor/tail policy); may contain regions or positioned segments | Preserve semantic order, cursor threading, atomic failure, exact tail/remainder behavior, and single-writer ownership. Abstract SEQUENCE does not imply contiguous wire layout. |
| C3 BoundedRegion(boundary, child, tail) | No new abstract type; child retains its TypeExpr | Length/Count source references and value constraints; provenance | Region(boundary expression, unit, origin, inclusion, child plan, tail policy) | Preserve checked arithmetic, prefix/header inclusion, parent containment, exact child end, and explicit trailing-data handling. Type SIZE cannot replace wire boundary. |
| C4 Choice(selector, branches) | Choice(Alternative*) | Alternative identities, branch constraints, selector-to-alternative mapping | ChoiceLayout(selector source, extraction/ownership, branch plans, unknown/ambiguity policy) | Preserve exactly-one or declared priority semantics, selector consumption/position, selector/value agreement, unknown handling, branch bounds, and selector bit ownership. |
| C5 Presence(spec, child) | No new TypeExpr; child type is unchanged | Component.PresenceSpec = Required / Optional / Conditional / Defaulted; independent Encode and Decode predicates/dependencies | No standalone wire operator after normalization; parent layout conditionally includes or skips child WirePlan | Preserve absent vs present-zero vs Unknown; Unknown is not False; absent consumes/writes nothing; present executes child; retain direction asymmetry and fact-availability/pre-read/deferred-check rules. |
| C6 Repeat(spec, element) | SequenceOf(element TypeExpr) | Repeated Component identity; directional cardinality; element constraints; order/duplicate policy | SequenceOfLayout(termination, optional count binding, element plan, progress, tail policy, iteration/resource limit) | Preserve list order and instance indices; distinguish termination, semantic cardinality, and operational limit; reconcile FieldCount with list length; never truncate; prove positive progress or finite count. |
| C7 Placement(spec, segments) | Usually no new type; segments bind existing Components/TypeExprs | Segment-to-FieldId bindings, branch predicates, shared-bit alias/ownership declarations | Placement(anchor, coordinate frame, ordered segments, regions, masks, coverage/gap policy) | Preserve anchor uniqueness, coordinate conversion, active-path bounds, pairwise bit ownership, exactly-once execution, semantic order independent of physical offset, and neighboring-bit preservation. |
| C8 Nested(messageId, child) | TypeRef(TypeId) for a reusable declared type; otherwise inline Sequence/Choice/SequenceOf | Declared type identity, child FieldIds, lexical Scope and InstancePath rules | Shared subplan/reference plus bounded child Region; recursion/depth measure if supported | Preserve parent boundary, child identity, lexical isolation, Scope restoration, finite execution, and atomic nested failure. TypeRef itself implies no wire wrapper. |
| C9 OpaqueBytes(length, retention) | OctetString; opaque is an interpretation/retention policy, not an ASN.1 type | Exact byte identity, retention/exposure policy, provenance | OpaqueBytes(length boundary, retention policy), or equivalent bounded octet-copy operation | Preserve exact bytes and length where required, including leading zeroes; do not inspect inner structure or claim delegated validation. |
| C10 Delegate(interface, length, contract) | InterfaceContract-declared input/output TypeExpr; not an untyped escape hatch | Interface/Profile/version identity, direction support, value contract, provenance | Delegate(interface, exact bounded region, error/resource/retention contract) | Preserve exact input slice and consumed extent; prohibit sibling escape; account for remainder, errors, and budget; state external trust/proof assumptions. |
| C11 Dispatch(spec, registry) | No message-value TypeExpr by itself; selected entry has its own TypeExpr | Profile/message/IE identities, selector domain, aliases, Registry provenance | ProfilePlan.DispatchTable before MessageEntry execution; local Choice only if observationally equivalent | Preserve unique key resolution, selector extraction, alias normalization, unknown/ambiguous rejection, selected boundary, and Encode MessageId-to-key consistency. |

#### Normalization rules

1. TypeExpr is not a PlanNode alias. ASN.1 abstract Sequence and wire SequenceLayout are related but not identical.
2. Presence is metadata, not a wire value. It may cause a parent layout to skip a child, but consumes no selector or bytes by itself.
3. SequenceOf is an abstract ordered collection. A RepeatSpec is still needed to define wire termination and collection boundaries.
4. Region is a boundary, not a type. A bounded OCTET STRING may have both an OctetString TypeExpr and a Region/Length WirePlan.
5. Placement is orthogonal to abstract structure. A Sequence may be contiguous; Placement can map logical components to non-contiguous or shared-octet regions.
6. Dispatch belongs to ProfilePlan routing. Do not place top-level message dispatch in the value-level Choice namespace unless selector, errors, boundary, and observations are proven equivalent.
7. TypeRef reuses a definition; it is not Nested's wire wrapper. Length, Tag, Identifier, and enclosing boundary are separate.
8. OpaqueBytes and Delegate remain distinct. One copies uninterpreted bytes; the other invokes another codec and returns a typed delegated result.
9. Length, Count, Condition, Scope, and Selector are typed parameters/relations, not new TypeExpr constructors.

### 2.7.12 Worked abstract lowering patterns

These are schematic patterns, not mappings of particular NAS IEs. Concrete mapping requires a pinned Schema fragment and normative clause.

**A. Fixed-width numeric field**

~~~text
Component(field_id, Integer, Required, ValueRange, wire_binding)
  -> PrimitiveEncoding(Integer, width, signedness, byte_order, bit_order)
~~~

A four-bit numeric code remains Integer or Enumerated according to its abstract meaning. Width belongs to PrimitiveWireSpec. If the abstract value is a four-bit flag vector, BitString is appropriate.

**B. Conditional child in an ordered structure**

~~~text
Sequence(
  Component(A, Integer, Required, ...),
  Component(B, OctetString, Conditional(cond), ...)
)
  -> SequenceLayout(
       A: PrimitiveEncoding(...),
       B: conditionally included child WirePlan
     )
~~~

Resolve condition dependencies and direction before committing the branch. When B is absent, it contributes no wire bits and no fabricated default. Encode and Decode may use different predicates.

**C. Length-delimited repeated values**

~~~text
Component(items, SequenceOf(ItemType), presence, cardinality, ...)
  -> Region(length_determinant,
       SequenceOfLayout(RegionExhaustion, ItemWirePlan, progress, limits))
~~~

The outer Region defines the exact byte/bit boundary. SequenceOf defines the abstract ordered list. SequenceOfLayout defines termination and progress. Cardinality and resource limits remain independent. Do not invent a Count field if the protocol uses only a length boundary.

**D. In-message CHOICE**

~~~text
Component(payload, Choice(Alternative*), presence, constraints, ...)
  -> ChoiceLayout(selector_source, branch_map, branch_wire_plans)
~~~

The selector may be consumed at the current cursor, read from an available fact, or read from a positioned region. It must not be confused with the top-level ProfilePlan Dispatch key.

### 2.7.13 Migration gate and unresolved design obligations

This matrix is a proposed target mapping. It does not prove that every current constructor can be represented by the proposed grammar. Before replacing C1–C11, close these obligations:

| Obligation | Required evidence | Status |
|---|---|---|
| Type identity and recursive references | TypeId allocation, alias/cycle rules, shared-node identity, recursion policy | OPEN |
| Component identity and repeated instances | Stable FieldId plus InstancePath/index semantics; duplicate/unknown handling | OPEN |
| Presence normalization | Proof that wrapper removal preserves Encode/Decode predicates, Unknown behavior, cursor, and atomicity | OPEN |
| Sequence versus Placement | Counterexamples and a disjoint decision rule for cursor order versus positioned layout | OPEN |
| Choice versus Dispatch | Equivalence conditions and explicit non-equivalent registry behavior | OPEN |
| Region/Length/Count composition | Unit, origin, prefix inclusion, exactness, Count-to-cardinality implication | OPEN |
| OpaqueBytes versus OctetString | Exact retention and public-value contract; whether opaque operation can be a WirePlan policy | OPEN |
| Delegate trust boundary | Versioned interface, errors, budget, consumed extent, external proof assumptions | OPEN |
| Schema source representation | Lossless mapping from current Protobuf options/Registry; no premature field-number changes | OPEN |
| NAS-first completeness | Standards-backed mapping of pinned NAS source inventory with unresolved entries explicit | OPEN |
| PFCP reuse | Independent PFCP requirements and counterexample-based gap analysis | OPEN |
| Rust representation | TypeExpr/WirePlan Rust types and ownership without collapsing semantic layers | OPEN |

A row in this matrix is not evidence that its obligation is complete. The next artifact must be a source-backed NAS mapping ledger: each relevant NAS source item links its standard requirement, TypeExpr/Component/Constraint, WirePlan, lowering rule, and unresolved decision. Only after this ledger and the PFCP gap review are accepted should the grammar, Rust mapping, and proof inventory be rewritten.

## 3. Minimal CoreSyntax grammar

### 3.1 Grammar

The candidate closed grammar is:

    PlanNode :=
      Primitive(PrimitiveSpec)
    | Sequence(NonEmptyList PlanNode, SequenceTailPolicy)
    | BoundedRegion(BoundarySpec, PlanNode, TailPolicy)
    | Choice(SelectorSpec, NonEmptyList Branch)
    | Presence(PresenceSpec, PlanNode)
    | Repeat(RepeatSpec, PlanNode)
    | Placement(PlacementSpec, List Segment)
    | Nested(MessageId, PlanNode)
    | OpaqueBytes(LengthSpec, RetentionPolicy)
    | Delegate(InterfaceId, LengthSpec, InterfaceContract)
    | Dispatch(DispatchSpec, Map Selector PlanNode)

This is a proposed semantic grammar. A constructor is accepted only after its full contract in §4 is defined and reviewed.

### 3.2 Constructor minimization decisions

**Placement:** use one Placement constructor with a typed coordinate frame (absolute, parent-relative, anchor-relative, or segment-relative). Do not keep separate bitfieldPlacement and absolutePlacement constructors merely because historical runtime paths differ. A primitive field placed at a frame-relative coordinate is Primitive plus Placement. A distinct constructor requires a counterexample showing an observable semantic difference that cannot be expressed by the common form.

**OpaqueBytes versus Delegate:** retain these as distinct. OpaqueBytes treats the region as uninterpreted bytes and preserves/re-emits them according to policy. Delegate invokes another codec under a declared interface contract and returns a typed delegated result. They differ in value domain, semantics, error propagation, and trust boundary.

**Length and Condition:** these are typed expressions/parameters, not free-standing execution constructors. Their evaluation has independent semantics and is consumed by BoundedRegion, Repeat, Presence, Choice, or Primitive.

**Scope:** scope is an identity/resolution discipline on values and facts, not a wire operation. It is represented in typed references and context lookup.

**Dispatch:** may normalize to Choice if selector read, errors, boundaries, and observations are equivalent. Keep a source-level Dispatch constructor only if it has a distinct registry/unknown-selector contract; normalization must preserve provenance.

### 3.3 Primitive specification

PrimitiveSpec contains FieldId, declared carrier type, width/length expression and unit, signedness, scalar byte order, within-octet bit order, direction-specific value-domain constraints, reserved-bit policy, and source provenance. It does not own a wire address: its parent supplies the start position. Sequence supplies its current cursor; Placement supplies a validated positioned region. This prevents a Primitive's embedded absolute offset from bypassing Sequence cursor order.

Separate representability from protocol admissibility:

- `CarrierDomain(T,w)` is the set of values representable by the declared type and wire width. For an unsigned w-bit field it is `{n | 0 ≤ n < 2^w}`.
- `EncodeDomain` is the subset that the protocol permits the sender to place on the wire.
- `DecodeDomain` is the subset of carrier values that the receiver-side field contract permits the Codec to return as a decoded field value.

The domains are independent. Neither is inferred from the other, and DecodeDomain is not the image of EncodeDomain. A field may therefore have a wider DecodeDomain than EncodeDomain. For example, a receiver may need to preserve a representable Spare codepoint even though a sender must not emit it.

A value-domain constraint is typed as `(direction, guard, allowedSet, provenance)`. Direction is Encode or Decode. The guard is either unconditional or a typed predicate over declared in-message facts; it is not an implicit caller Context. The allowedSet is a subset of CarrierDomain. Multiple applicable constraints are conjunctive. Contradictory constraints are rejected at Load. If a guard depends on a fact not yet available, the plan must declare a bounded pre-read or a deferred check completed before commit; otherwise Load rejects it. Unknown is never treated as false.

Encode checks the structured value against EncodeDomain before writing any bits for that field. Decode first reads the carrier representation within the bounded region, then checks DecodeDomain before committing the decoded value. A failed Decode-domain check returns InvalidStructuredValue/InvalidConditionState as specified and commits neither a partial field nor its parent result.

A protocol codepoint described as Spare and required to be ignored is not automatically outside DecodeDomain. If the base Codec can structurally decode and preserve it, the upper protocol-semantic layer performs the ignore action. Example: for an 8-bit RTP Payload Type whose sender domain is 0..127 and whose receive wire carrier is 0..255, Decode preserves values 128..255 for the upper layer; Encode rejects them. Reserved-bit policy remains separate: it governs fixed bit regions and must not be conflated with a scalar value range. The contract must state whether a reserved value is rejected, retained, or interpreted by an upper layer.

A primitive field has no implicit default width, endian, presence, padding rule, or value domain. An omitted Encode/Decode bound means no additional protocol range restriction beyond CarrierDomain; it does not remove the finite execution/resource limits. Presence is represented by an enclosing Presence node or an explicit direction-specific wrapper.

## 4. Independent constructor semantics

### 4.1 Execution states and outcomes

Define Encode state:

    EState = (D, C, Region, ValueEnv, WriteMap, Q_remaining)

WriteMap is a finite partial map BitPos → (Bit × PrimaryWriterId). Every physical output bit has exactly one writer. Multiple logical fields may observe or derive from the same bit only through an explicit alias/selector relation; they do not each write that bit. Disjoint fields in the same octet have distinct bit positions and therefore distinct owners. Conflicting writes to one bit are rejected during Load or Encode before mutation.

Define Decode state:

    DState = (D, C, Region, Cursor, ValueEnv, RetainedMap, Q_remaining)

The operational relations are:

    D ; C ; R ; X ; Q ⊢ enc ⇓ Success(W,Q')
    D ; C ; R ; B ; Q ⊢ dec ⇓ Success(X,K,Ret,Q')

or a typed failure:

    ... ⊢ enc/dec ⇓ Failure(stage,error,observation,Q')

These relations describe the formal engine, not Rust. Independent protocol relations EncSpec and DecSpec are defined in §5.

An execution is valid only when the active region is well-formed and within its parent, all references are typed and in scope, all reads/writes are within the active region, the budget is sufficient before the next charge, and each successful child returns the exact boundary required by its parent.

### 4.2 Primitive fixed-width field

For an unsigned primitive of width w, the parent supplies start position p: Sequence supplies its current cursor; Placement supplies the start of the segment's validated region. Value n is admissible iff 0 ≤ n < 2^w and [p,p+w) is inside the active region.

Encode writes the independently defined bits_BE(n,w) to [p,p+w). Decode reads those bits and returns the value and consumed end p+w. The primitive's explicit byte/bit-order parameters select another separately defined read/write pair where required. The low-level wire function accepts an explicit absolute BitPos, but this does not make the semantic Primitive independently positioned.

Required theorems:
- read-after-write returns the original value on the field region;
- write-after-read preserves original bits for admissible fields;
- neighboring bits outside the owned region are unchanged;
- no operation succeeds outside the parent region;
- invalid values and truncated fields reject at the specified stage;
- returned cursor is exactly p+w.

For signed primitives, define a specific two's-complement or protocol-specified interpretation and prove its inverse only on the declared representable range. Do not infer signedness from a Protobuf storage type alone.

### 4.3 Ordered Sequence

For Sequence([n1,...,nk], tail), children execute in declared semantic order. If child i starts at cursor ci and consumes di bits:

    c1 = parent.start
    c(i+1) = ci + di
    ck+1 ≤ parent.end

Each child receives exactly the previous child's returned cursor. An absent Presence child returns the same cursor. A child may not override this cursor with a hidden absolute offset. Decode composition threads the exact cursor and ValueEnv; later children see only values the contract says are available.

SequenceTailPolicy is one of: ExactEnd (require final cursor = parent.end); ReturnRemainder (return [finalCursor,parent.end) to the parent, which must explicitly consume or retain it); or ExplicitRemainder(child) (execute a declared child over the exact remainder and require it to finish at parent.end). At the root, ReturnRemainder is accepted only if the public framing contract explicitly exposes or handles the remainder.

Encode composition unions child WriteMaps only when each physical bit has one PrimaryWriterId. At the root, every bit inside the declared message output extent must be field-owned, a declared reserved constant, or supplied by an explicitly supported preservation policy; holes are not silently zero-filled. A remainder outside the message extent is governed by the parent framing contract, not treated as an output-bit owner.

Sequence is the constructor for contiguous cursor-driven composition. A layout whose children occupy non-contiguous or anchor-relative positions must use Placement rather than pretending to be a sequential cursor layout. Sequence succeeds iff every child and the tail policy succeed. A failure commits neither a successful partial value nor a successful partial wire result. The parent sees one atomic success or one typed failure.

Composition theorem: if every child satisfies its local contract, each child starts at the predecessor's exact end, all child regions are within the parent, and write ownership is compatible, then Sequence satisfies the aggregate contract and ends at the sum of child consumption widths.

### 4.4 BoundedRegion and length semantics

BoundarySpec contains source expression, unit (bits or octets), origin (after prefix, at field start, parent start, or another explicit anchor), inclusion policy (prefix/header/trailer), arithmetic width and overflow policy, exactness policy, and maximum permitted length.

Let evalLen(C,Env) return Known(n), Unknown(reason), or Invalid(error). Unknown is never coerced to zero.

For a prefix-derived region, let h be prefix width and n the decoded prefix value. Child region is [childStart, childStart + unitScale*n), after checked multiplication/addition, and must be contained in the parent.

Decode reads the prefix and defines prefixEnd, childStart, childEnd, and containerEnd as distinct positions. It checks arithmetic and parent containment before executing the child under [childStart,childEnd). Let childConsumedEnd be the child's returned end.

For Exact policy, success requires childConsumedEnd = childEnd. For AllowTrailingOpaque, [childConsumedEnd,childEnd) is returned as retained opaque data. For ExplicitRemainder, a declared remainder child must consume exactly [childConsumedEnd,childEnd). In all three cases, the successful BoundedRegion returns parent cursor containerEnd; no policy silently ignores trailing bits. If partial consumption is not permitted, reject.

Encode independently derives or validates the prefix from the exact child plus remainder representation. If derived, caller-supplied disagreement is an Encode error. Prefix inclusion, child origin, and whether the prefix itself belongs to the enclosing region are explicit BoundarySpec fields.

Required theorems: no overflow, prefix/child boundary agreement, no overread/overwrite, exact end under Exact, and rejection of truncation or inconsistent caller-supplied length.

### 4.5 Choice and discriminator

SelectorSpec defines selector type, exactly one SelectorSource, branch mapping, unknown selector behavior, unique-vs-priority selection, and branch-specific region contract. SelectorSource is one of: AtCursor(width), which Choice consumes before the branch; AvailableFact(FactId), which was already decoded/derived and consumes no additional bits; or Positioned(PlacementRef), which reads a declared positioned region with explicit ownership and cursor effects.

For a unique choice, exactly one branch predicate is true. Zero matches is NoBranch; multiple matches is AmbiguousBranch. For priority choice, priority order is part of the source contract and the first true branch is selected. Unknown dependencies produce UnknownSelection, not false.

Encode selects the branch from the typed OneOf value or declared selector and verifies they agree. Decode reads the selector under a bounded pre-read rule, chooses the corresponding branch, and returns selected BranchId and value. Branch execution cannot reinterpret or overwrite selector bits unless shared ownership is explicit.

Required theorems: deterministic selection, selector/OneOf consistency, no branch ambiguity, unknown selector rejection, and branch-local boundary preservation.

### 4.6 Presence and conditional fields

PresenceSpec contains separate send and receive predicates:

    SendPresent(C,X,scope) : Decision
    RecvPresent(C,B,Env,scope) : Decision

Decision is Yes, No, or Unknown(reason). A condition evaluator is a typed partial interpretation over Knowledge values.

Encode:
- Yes requires Present value and encodes the child;
- No requires Absent and emits no child bits;
- Unknown fails with MissingContext/UnavailableDependency;
- contradictory value/predicate combinations fail.

Decode:
- Yes requires the child to be present and decodable within its boundary;
- No returns Absent and consumes no child bits;
- Unknown fails unless declared pre-read/deferred-check semantics resolves it;
- a field is not present merely because bytes remain.

A Protobuf-optional field is not automatically optional on the wire. Direction-specific protocol rules determine presence.

Every receive-side dependency identifies its fact source: an earlier decoded field, bounded pre-read field, enclosing boundary/count/terminator, explicit invocation context, or deferred validation resolved before commit. A dependency without a declared source is Unknown. Forward references are permitted only if safe pre-read, shadow-value acquisition, or deferred validation before commit is declared with exact region/ownership/cursor effects. Otherwise Load rejects the plan.

### 4.7 Repeat

RepeatSpec separates three independent concerns: termination, semantic cardinality, and operational execution limits. It declares:

1. Exactly one finite termination basis:
   - FixedCount(n);
   - FieldCount(countFieldRef), where the referenced count is a declared in-message field available under the plan's dependency/Scope rules;
   - RegionExhaustion(boundary, positiveProgress);
   - ExplicitTerminator(terminator, terminatorOwnership).
2. Direction-specific cardinality bounds:
   - `EncodeCardinality = [encodeMin, encodeMax]`;
   - `DecodeCardinality = [decodeMin, decodeMax]`.
   Each minimum is a Nat. Each maximum is either a Nat or unbounded. Bounds apply to the number of repeated values, not to the width of the list or to a separate wire Count field.
3. A finite `iterationLimit` and the resource budget. These are operational safety limits, not protocol cardinality declarations.
4. `elementMinimumConsumption` and a tail policy.

The termination basis determines when iteration stops. FieldCount reads a declared count value from the current message/instance graph; it does not read caller-supplied session or procedure Context. On Decode, the count is read from the declared field. On Encode, the corresponding count value is derived or checked against the repeated list under the separate CountRule/field contract. Cardinality determines whether the resulting number of elements is protocol-admissible in that direction. A wire Count can imply a cardinality bound only when the source contract proves that it equals the repeated element count and its bounds apply in that direction; it is not a substitute for independent cardinality metadata in general. The iterationLimit/resource budget prevents excessive work. None substitutes for another.

For Encode, the repeated value list is checked against EncodeCardinality and iterationLimit before output mutation or allocation proportional to the list. A list outside EncodeCardinality fails with InvalidCount. Exceeding the operational iterationLimit or resource budget fails with ResourceExhausted.

For Decode, each decoded element increments the observed element count. A known count that already exceeds DecodeCardinality.max is rejected as InvalidCount before allocating or traversing the repeated body. When the count is not known in advance (RegionExhaustion or ExplicitTerminator), the decoder checks the maximum before entering the next iteration. At termination it checks DecodeCardinality.min and max before committing the list to its parent. Exceeding iterationLimit/resource budget is ResourceExhausted, not InvalidCount. Decode must not truncate a list to satisfy a cardinality bound.

For FixedCount(n) and FieldCount(countFieldRef), the resolved count controls termination and must be reconciled with the observed list length. FieldCount may reference only an explicitly declared wire/message field with a valid availability strategy. It is not a caller Context input and is not itself the cardinality policy. A count can be structurally readable but semantically outside DecodeCardinality. When a CountRule proves count equals list length, its count bounds may additionally imply a corresponding element bound; that implication must be explicit in the normalized plan and must not be assumed from field names or notes. For RegionExhaustion, success still requires exact arrival at the declared boundary; a nonempty remainder shorter than the minimum next element is TruncatedInput/InvalidRemainder, not normal termination. ExplicitTerminator declares whether Repeat consumes the terminator or returns its start to the parent; it cannot be consumed twice.

Each iteration returns a strictly greater cursor position, consumes one remaining finite count, or decreases another explicit well-founded measure. A marker loop cannot succeed without progress. Empty elements are rejected unless a finite count decreases and the protocol cardinality/termination contract permits them.

Decode returns an ordered list of values and unique InstancePath indices. Encode preserves the order of the supplied list. A maximum cardinality and the operational iteration/resource limits are checked independently.

Worked example — a length-bounded list with exactly one entry and no wire Count:

- Termination: `RegionExhaustion(listEnd, positiveProgress)`, where `listEnd` comes from the enclosing two-octet Length boundary.
- Cardinality: Encode `[1,1]`; Decode `[1,1]`.
- There is no Count field and no CountRule reference.
- Encode rejects an empty or two-entry structured list with InvalidCount before writing the list.
- Decode rejects an empty bounded list at termination. If a second entry is encountered, it rejects before entering that next iteration. It never truncates the list to one entry.

This is the intended generic representation for any protocol list whose boundary comes from a Length while its normative element count is independently constrained.

Required theorem obligations:
- Encode succeeds only for lists within EncodeCardinality.
- Decode succeeds only for lists within DecodeCardinality and the declared termination/boundary contract.
- For every successful execution, the number of instances equals the produced/decoded list length.
- The iterationLimit and resource budget bound execution even when the protocol maximum is unbounded.
- Induction on remaining count/region measure proves termination and parent-boundary preservation; no duplicate instance identity exists.

### 4.8 Placement

PlacementSpec contains one stable AnchorId and its derivation, coordinate frame, ordered SegmentId list, each segment's start/width/boundary/owner set/branch condition, exactly-once execution policy, coverage/gap policy, and shared-bit mask policy.

The anchor must be established by a unique statically justified source or specified pre-read. A runtime scan for a plausible trailer is not a valid anchor rule.

Each active segment converts to an absolute half-open region. Load proves bounds and ownership. For every pair of simultaneously active segments, either regions are disjoint or an explicit shared-bit mask contract proves disjoint bit ownership. Inactive conditional segments do not reserve bytes unless the contract says they do.

Encode writes each owned bit exactly once; Decode reads each segment under the same active-branch and boundary contract. Semantic segment order is explicit and is not inferred from physical offset order. Child results are joined by FieldId and InstancePath, not list position alone.

Required theorems: anchor uniqueness, coordinate conversion correctness, pairwise ownership, exactly-once execution, Encode/Decode boundary correspondence, and preservation of unowned neighboring bits.

### 4.9 Nested message

Nested(MessageId, child) executes child under a subregion contained in the parent and under an extended lexical scope/InstancePath. The child cannot resolve sibling fields or escape to an unrelated parent. On return, parent scope and boundary are restored.

The nested value carries the declared MessageId. Recursive nesting is accepted only if runtime input is finite and the execution measure decreases (for example remaining bounded bytes, explicit depth budget, or finite child count).

Required theorem: child soundness plus region containment and scope extension implies parent-level nested soundness; child failure does not commit a partial nested value.

### 4.10 OpaqueBytes

OpaqueBytes(length, retentionPolicy) reads or writes exactly the declared bounded byte region without interpreting its contents. The value is a typed byte sequence with exact length. Retention policy determines whether bytes are preserved for re-emission, exposed to the caller, or discarded only when the protocol contract permits loss.

OpaqueBytes does not invoke another codec and makes no claim about inner message validity. Its semantics are exact boundary, byte preservation where required, and bounded resource use.

### 4.11 Delegate

Delegate(interfaceId, length, contract) transfers an exactly bounded region to a separately specified codec interface. InterfaceContract defines input/output value types, accepted profile/version, exact input region and consumed boundary, retained raw-byte policy, error mapping and precedence, resource budget allocation/returned usage, and supported directions.

The delegated implementation is outside the generic core proof unless separately verified. The generic engine can prove boundary isolation and contract composition only if interface assumptions are explicit. The delegate cannot consume bytes outside its assigned region or return success with an unaccounted remainder.

Delegation creates an explicit trust boundary; it must not be mislabeled as opaque preservation.

### 4.12 Dispatch

DispatchSpec defines selector extraction, selector domain, unique registry mapping, and unknown/ambiguous behavior. Load proves registry keys unique under the profile. Decode reads only selector region, selects one plan, then decodes the remainder under the selected message boundary. Encode requires the value's MessageId to map to exactly one selector and emits the selector consistently.

Dispatch may normalize to Choice only if selector read, errors, boundaries, and observations are equivalent. Unknown selectors fail closed.

## 5. Independent protocol specifications

### 5.1 Encode specification

EncSpec(P,S,C,X,B) holds iff:
1. X is well-typed for S and satisfies protocol send-side value constraints;
2. required/forbidden field and oneof conditions hold;
3. every scalar, enum, length, count and discriminator value is permitted;
4. B has protocol-defined field order, bit/byte interpretation, reserved bits and boundaries;
5. derived lengths/counts agree with encoded content;
6. encoding is permitted by normative source meaning;
7. canonicalization rules are satisfied if the profile requires canonical output.

EncSpec is a relation, not necessarily a function: a protocol may permit multiple byte encodings. If implementation chooses one canonical encoding, CanonEnc(P,S,C,X,B) is a separately specified subrelation of EncSpec.

### 5.2 Decode specification

DecSpec(P,S,C,B,X,K,R) holds iff:
1. B is a bounded wire sequence and the relevant input region is declared;
2. wire structure is admissible under receive-side protocol rules;
3. X preserves field types, FieldIds, oneof selection, repeated order and InstancePaths;
4. absent, present-zero, unknown and retained data are distinguished;
5. K is the exact consumed end in the declared unit;
6. R contains exactly the information the contract requires to retain or report;
7. trailing bytes are accepted only under the enclosing boundary policy.

Decode admissibility is not defined as the image of Encode. Receive-side protocol rules may accept representations that the sender would not generate, or reject values that are structurally encodable.

### 5.3 Engine execution and correctness

Define independent engine relations:

    ExecEnc(P,D,C,Q,X,B,Qused)
    ExecDec(P,D,C,Q,B,X,K,R,Qused)

They are derived by constructor rules in §4 and do not call implementation code.

Soundness:

    ExecEnc(...) → EncSpec(...)
    ExecDec(...) → DecSpec(...)

Completeness, relative to explicit admissible domains and sufficient budgets:

    ValueAdmissible(P,S,C,X) ∧ BudgetSufficientEnc(...)
      → ∃B,Qused. ExecEnc(...) ∧ EncSpec(...)

    WireAdmissible(P,S,C,B) ∧ BudgetSufficientDec(...)
      → ∃X,K,R,Qused. ExecDec(...) ∧ DecSpec(...)

For every repeated field, these admissible domains include the direction-specific cardinality contract from RepeatSpec. For every primitive field, they include the direction-specific value domain from PrimitiveSpec. These are independent constraints: satisfying a wire Count/termination rule does not imply cardinality admissibility, and fitting a carrier width does not imply protocol value admissibility.

Completeness is not claimed outside the frozen supported profile, explicit context, and resource domain.

## 6. Rejection and error semantics

### 6.1 Error algebra

Use a typed error algebra with at least:
- InvalidSource / ContradictoryOption;
- UnsupportedRequiredConstruct;
- UnresolvedReference / AmbiguousReference;
- MissingInvocationContext;
- InvalidStructuredValue / MissingRequiredField;
- UnknownOrAmbiguousSelector;
- TruncatedInput / OutOfRegion / TrailingInput;
- InvalidLength / InvalidCount / ArithmeticOverflow;
- InvalidConditionState;
- ResourceExhausted(resourceKind);
- InternalInvariantViolation.

Each error records stage (Load, Encode, Decode, Delegate), stable source/node identity where available, and optional absolute bit offset. InternalInvariantViolation is unreachable under theorem preconditions and is not a catch-all for malformed input.

### 6.2 Must-accept and must-reject domains

For each direction define:
- A(u): inputs that must succeed;
- R(u): inputs that must reject;
- U(u): inputs outside the supported profile or missing required external assumptions.

A and R are disjoint. U is not silently accepted. The contract states whether U is mandatory rejection or outside the theorem's quantified scope; public API should normally reject unsupported required semantics.

    ∀u. A(u) ∧ BudgetSufficient(u) → Success
    ∀u. R(u) → Failure(requiredClass, requiredStage)

An implementation that always rejects fails completeness. An implementation that accepts every input fails soundness.

### 6.3 Error precedence and atomicity

When multiple faults coexist, define deterministic precedence. Proposed stage order:
1. static Load contradictions/unsupported required metadata;
2. missing invocation context required before execution;
3. boundary/length arithmetic failure before child execution;
4. malformed/truncated child data;
5. semantic value/condition mismatch;
6. resource exhaustion at the first operation whose pre-charge cannot be satisfied;
7. internal invariant violation only for violated proved invariants.

The final precedence must be checked against protocol/API requirements and may be refined, but cannot be left to incidental branch order. Resource checks are operational preconditions: before an operation performs a read, write, allocation, or iteration, it checks and charges the required budget. If that pre-charge fails, ResourceExhausted is returned before that operation can reveal a later malformed/value error. Errors that can be established statically before entering that operation (for example a checked length arithmetic overflow) are reported before its child budget is charged. Therefore precedence is defined per judgment rule and evaluation phase, not as a vague global ranking of every possible pair of faults.

Default atomicity:
- failed Encode exposes no successful partial Wire;
- failed Decode exposes no successful partial structured value;
- failed child does not commit parent ValueEnv or cursor;
- consumed diagnostic budget may be reported, but does not convert failure into success.

## 7. Resource and termination semantics

### 7.1 Budget vector

Separate configured Limits, actual cumulative Usage, peak HighWater, and caller-supplied input/output extents. Do not mix an extent (input length) with consumption (input octets read), or a configured maximum with actual usage.

The minimum accounting dimensions are:
- descriptor_bytes_scanned (Load cumulative usage/limit);
- input_octets_consumed (Decode cumulative usage, bounded by supplied input extent);
- output_octets_written (Encode cumulative usage, bounded by configured output limit);
- max_nesting_depth (peak depth);
- repeat_instances (cumulative count);
- evaluation_steps (cumulative count);
- cumulative_allocated_bytes;
- peak_live_bytes.

A LoadLimits, DecodeLimits, and EncodeLimits view may expose only relevant dimensions, but the underlying units and aggregation rules must be shared. Actual Usage and HighWater are compared against Limits; input/output extents remain separate caller facts.

### 7.2 Composition

For cumulative dimensions (descriptor bytes scanned, input octets consumed, output octets written, total steps, repeated items, cumulative allocation), sequential composition adds child usage with checked arithmetic.

For peak dimensions (maximum nesting depth and peak live bytes), composition uses the maximum concurrent live requirement; sequential siblings do not have their peaks summed, while parent plus active child state is accounted together.

Input/output extents are caller-supplied bounds, not usage counters. A delegated child receives an explicit sub-budget; parent and child accounting reconcile exactly without double counting or omission.

### 7.3 Constructor charges

Every constructor has a fixed entry/dispatch charge, per-field/bit/byte charge where applicable, per-iteration charge for Repeat, child-composition rule, precondition check before exceeding any budget, and defined ResourceExhausted result.

Numerical coefficients are profile/runtime cost-model parameters. Their units and monotonicity are fixed by contract; values must be calibrated and versioned. Formal correctness proves actual usage does not exceed the declared accounting model, not that a machine-time estimate is exact.

### 7.4 Progress and termination

Define a well-founded measure μ over execution configurations, for example:

    μ(config) = (remainingPlanDepth,
                 remainingFiniteCount,
                 remainingRegionBits,
                 remainingWorkFuel)

A recursive transition strictly decreases μ under the relevant lexicographic order, or consumes a finite explicit count. Marker-driven repetition consumes positive bits per successful iteration or decreases another finite measure. A successful zero-consumption loop is forbidden.

Prove every recursive call is on a structurally smaller child or smaller bounded subregion; every repetition has finite bound and strict progress; every condition/length evaluator is structurally recursive or fuel-bounded; budget exhaustion occurs before exceeding a limit. Termination is distinct from bounded resource use.

## 8. Composition invariants and generic theorem

### 8.1 Execution invariant

For a plan node executing in parent region R, maintain:

    Inv(D,C,R,state) :=
      RegionWF(R)
      ∧ all active reads ⊆ R
      ∧ all active writes ⊆ R
      ∧ all value references are typed and in scope
      ∧ all fact lookups are unique and namespace-correct
      ∧ all written bits have valid ownership
      ∧ all child regions ⊆ R
      ∧ usage ≤ supplied budget
      ∧ execution measure is well-founded

This is not one opaque global predicate. Each conjunct has preservation lemmas for each constructor.

### 8.2 Frame property

For a child operation over region Rchild inside Rparent:
- it reads only Rchild;
- it writes only bits owned by Rchild;
- it preserves every unowned bit in Rparent;
- it does not alter values/facts outside declared lexical scope;
- it returns to the parent with the declared cursor and scope.

This is the central reusable composition lemma for Sequence, BoundedRegion, Nested, Placement, and Delegate.

### 8.3 Generic plan correctness theorem

For every finite Plan D whose nodes are in profile P and satisfy PlanWF:

    ∀P,D,C,Q,X,B.
      ProfileOK(P) ∧ PlanWF(P,D) ∧ ContextWF(P,D,C)
      ∧ BudgetSufficient(Q,D,C,X,B)
      → ExecEnc/ExecDec satisfies independent specs,
        RejectSpec, ResourceSpec, and frame invariants

Prove by structural induction over D, using local constructor theorems and composition lemmas. Repeat and Delegate add explicit well-founded/interface premises.

This is the no-per-message theorem. It quantifies over arbitrary finite plans in the supported language, not a list of known message names.

## 9. T0–T8 theorem statements and dependency order

### T0 — Source-to-plan preservation

T0-Sound and T0-Complete are the theorems in §2.5. T0-Reject establishes fail-closed handling of unknown required options and unsupported source constructs.

Dependencies: source model, typed custom options, descriptor extraction bridge, PlanWF, MeaningSource, MeaningPlan.

### T1 — Well-formedness and support

Prove every successful Load result is PlanWF; every accepted plan node is in ProfileOK; every unsupported or contradictory required node is rejected; and no semantic metadata is silently discarded.

Dependencies: T0, static constructor validators, scope/reference/condition well-formedness.

### T2 — Primitive operations

Prove bounded Octet operations, coordinate conversions, bit/byte order, checked read/write, exact cursor movement, overflow safety, and neighboring-bit preservation.

Dependencies: §1 domains and Primitive.

### T3 — Layout composition

Prove Sequence, BoundedRegion, Placement, Nested and Repeat preserve local semantics, frame, boundaries, ownership and progress.

Dependencies: T2, constructor local theorems, region algebra, progress measure.

### T4 — Rule semantics

Prove deterministic typed condition evaluation, availability and scope, direction-specific presence, length/count derivation, reference resolution and fail-closed unknown handling.

Dependencies: typed values/context, T1, expression evaluator.

### T5 — Decode

Prove Decode soundness, completeness over WireAdmissible, exact consumption, retention, and must-reject behavior.

Dependencies: T0–T4, independent DecSpec and RejectSpec.

### T6 — Encode

Prove Encode soundness, completeness over ValueAdmissible, field/bit ownership, derived length/count consistency, and must-reject behavior.

Dependencies: T0–T4, independent EncSpec and RejectSpec.

### T7 — Conditional round-trip/canonicalization

Derive value round-trip over the compatible normalized-value domain and wire round-trip only over canonical wire values. Prove semantic equivalence where multiple wire encodings are permitted.

Dependencies: T5, T6, explicit normalization and canonicalization relation.

### T8 — Rust refinement

For a pinned Rust source revision, prove simulation of abstract Encode/Decode relations, error mapping, safety, budget accounting, and termination for every claimed public path.

Dependencies: T0–T7, Rust representation relations, selected verification method and TCB.

### Dependency graph

    standards + DescriptorSet
              |
             T0
              |
             T1
              |
        +-----+-----+
        |           |
       T2          T4
        |           |
        +-----+-----+
              |
             T3
              |
        +-----+-----+
        |           |
       T5          T6
        |           |
        +-----+-----+
              |
             T7
              |
             T8

T2 and T4 may be developed in parallel after base domains are fixed. T3 consumes both. T5 and T6 are independent direction-specific results and may be proved in parallel after constructor semantics are stable. T7 is derived only after both are established. T8 is tied to exact Rust paths and cannot be inferred from Lean-only results.

## 10. No-per-message proof rule and conformance workflow

For a new message M that uses only already-proved constructors:
1. pin its normative protocol clauses and version;
2. add its DescriptorSet/custom-option instance and provenance;
3. run generated SourceWF/ProfileOK checks;
4. run Load and verify the actual normalized plan against the formal plan relation;
5. run independent positive, negative, malformed, and boundary conformance vectors;
6. record descriptor instance and evidence in the single traceability ledger.

No new hand-authored Lean theorem about M is required. The generic theorem already quantifies over every well-formed supported source/plan. A new theorem is required only if M exposes a genuinely new semantic constructor, a changed constructor meaning, or a protocol claim not covered by the accepted generic contract.

This does not mean protocol interpretation can be skipped. The normative clause-to-option mapping must still be reviewed. The distinction is between reviewing a new protocol instance and reproving the generic engine.

## 11. Rust refinement design boundary

T8 requires more than a type representation map. Before implementation, select and pin:
- Rust edition and compiler/toolchain;
- allowed language subset and feature flags;
- unsafe-code policy (prefer forbid unsafe in verified core);
- integer overflow behavior and checked arithmetic policy;
- indexing/slicing and panic policy;
- allocation and ownership model;
- concurrency model if shared mutable state is introduced;
- source-level verifier or translation method;
- proof artifact binding to exact source commit;
- verifier/compiler/toolchain trusted computing base.

The representation relation must cover Octet↔u8, Wire↔slice/buffer, Region/Cursor↔checked cursor, typed values↔Protobuf/dynamic values, budgets↔counters, and formal outcomes↔Rust Result/error enums.

Candidate tools such as Kani or property/fuzz testing may provide bounded or empirical evidence, but they are not automatically a universal source-refinement proof. The selected method must state exactly what is proved, assumed, and trusted. Until selected, T8 is a mathematically stated obligation but not an implementation-ready proof plan.

## 12. Trusted computing base and axiom policy

The proof report must enumerate:
- Lean kernel and compiler version;
- imported axioms and classical principles used by each theorem;
- DescriptorSet parser and custom-option extraction code;
- generated Protobuf code and schema compiler;
- any Lean/Rust serialization or proof-certificate bridge;
- Rust compiler, verifier, linker and target assumptions;
- external delegated codec implementations;
- protocol interpretation assumptions.

For each item state whether it is inside the formal proof, verified by another artifact, trusted by explicit assumption, tested/reviewed only, or excluded from the claim. The TCB is not silently empty.

Axiom audit must enumerate every theorem declaration at the exact source commit. A manually maintained allowlist that omits declarations is not complete evidence.

## 13. Required witnesses and counterexamples

Each constructor and theorem family must have:
- one successful nonempty Encode witness;
- one successful nonempty Decode witness;
- one must-reject witness;
- lower and upper boundary witnesses;
- one parent-boundary crossing attempt;
- one unknown/missing-context witness where conditions apply;
- one budget-sufficient and one budget-exhausted witness;
- one composition witness with sibling/neighbor preservation assertion;
- counterexamples for every premise excluded from the theorem.

Witnesses validate non-vacuity and expose mistakes; they do not replace universal proof.

## 14. Open decisions that must not be hidden

These remain unresolved and must be decided with evidence before the design gate:
1. exact supported Protobuf scalar/message/enum/oneof subset and map semantics;
2. exact SourceContract serialization and typed custom-option versioning;
3. whether Dispatch remains primitive or normalizes to Choice;
4. exact Placement segment coverage/gap and simultaneous-branch ownership rules;
5. exact text/UTF-8 normalization and malformed-text behavior if Text is supported;
6. exact error precedence where normative/API constraints do not determine it;
7. numerical cost coefficients and stable resource-accounting version;
8. delegated codec trust and proof interface;
9. Rust verifier/toolchain and TCB (future assurance decision; not required for current engineering design acceptance);
10. exact canonicalization relation for each protocol profile.

These are design decisions, not details to guess in Lean. Where a standard or accepted Schema determines an answer, cite that authority and close the decision. Otherwise define the profile policy and compatibility impact.

## 15. Acceptance checklist for independent review

The design is not ready to freeze until a reviewer can answer yes to all:
- [ ] Every domain has a precise type, unit, identity, and well-formedness condition.
- [ ] Every coordinate conversion has domain/codomain, inverse/bounds laws, and no implicit frame mixing.
- [ ] Source meaning is independent of Load and runtime behavior.
- [ ] Load soundness, completeness, and rejection are separate and non-vacuous.
- [ ] Actual DescriptorSet extraction and custom-option preservation are in the proof chain.
- [ ] CoreSyntax is minimal, finite, typed, and constructor semantics are complete.
- [ ] Every constructor has Encode, Decode, cursor/region, failure, resource, progress, and composition rules.
- [ ] Encode and Decode specifications are independent over explicit admissible domains.
- [ ] Must-accept and must-reject domains are disjoint and have witnesses.
- [ ] Error precedence and atomicity are explicit.
- [ ] Resource usage distinguishes additive, peak, and input/output dimensions.
- [ ] Every recursive/repeated path has a well-founded progress measure.
- [ ] Generic theorem quantifiers cover new messages without per-message Lean proofs.
- [ ] Every construct has concrete worked success, failure, boundary, and composition examples sufficient to guide Rust implementation.
- [ ] Rust types, APIs, module responsibilities, and executable acceptance tests are specified for the current implementation slice.
- [ ] T0–T8 dependencies and legacy F01–F08 reuse boundaries are recorded as optional future formalization, not an engineering prerequisite.
- [ ] Rust refinement method, source binding, and TCB are specified.
- [ ] Every theorem declaration is included in exact-head axiom audit.
- [ ] A non-author reviewer accepts the logical consistency and implementation detail before the supported Rust slice is treated as ready.

**Disposition:** detailed mathematical proposal for review. No CoreSyntax freeze, no production Rust implementation, no proof-completion claim.


## 16. Relational closure: source meaning, plan meaning, and execution

The earlier sections name three semantic layers. They must remain distinct; otherwise Load preservation and interpreter correctness can collapse into a circular statement.

### 16.1 Source denotation

Define MeaningSource(P,S) as a semantic record:

    SourceMeaning(P,S) = {
      send : C × X × B → Prop,
      receive : C × B × X × K × R → Prop,
      rejectLoad : S × LoadErrorClass → Prop,
      rejectSend : C × X × EncodeErrorClass → Prop,
      rejectReceive : C × B × DecodeErrorClass → Prop,
      resourceBound : C × InputShape × ResourceBound → Prop
    }

ResourceBound is a tuple of upper limits in the seven declared resource dimensions in §7.1. It records units and whether each component is cumulative, peak, or an input/output extent. A bound is meaningful only together with its unit and accounting mode.

The fields are relations, not executable callbacks. They are derived from the normative clauses and accepted typed options. The notation C × X × B → Prop is a relation signature, not a total function returning a Boolean computed by the implementation.

### 16.2 Plan denotation

Define PlanEnc(P,D,C,X,B), PlanDec(P,D,C,B,X,K,R), PlanReject(P,D,C,input,error), and PlanResource(P,D,C,input,usage) by structural denotation of the normalized constructors in §3–§4.

MeaningPlan(P,D) is the record containing exactly those four relations. Its definition is recursive over the finite plan syntax and the explicit expression/condition semantics. It is not defined by invoking the Rust interpreter, Go implementation, or the operational Exec relations.

This is a crucial separation:
- MeaningSource states what the protocol/source contract permits.
- MeaningPlan states what the normalized generic language means.
- ExecEnc/ExecDec state how the abstract interpreter executes that plan.
- RustRun states what the concrete Rust program does.

### 16.3 Operational execution relation

Define ExecEnc(P,D,C,Q,X,B,U) and ExecDec(P,D,C,Q,B,X,K,R,U), where U is actual abstract resource usage. These are small-step or big-step operational relations over the execution states in §4.1.

Their successful rules are derived from the constructor judgments. Their failure rules produce a typed stage/error/observation. The operational relation must not be defined as PlanEnc or PlanDec by abbreviation; their equivalence is a theorem.

Interpreter soundness:

    ExecEnc(P,D,C,Q,X,B,U)
      → PlanEnc(P,D,C,X,B) ∧ UsageOK(U,Q)

    ExecDec(P,D,C,Q,B,X,K,R,U)
      → PlanDec(P,D,C,B,X,K,R) ∧ UsageOK(U,Q)

Interpreter completeness:

    PlanEnc(P,D,C,X,B) ∧ BudgetSufficientEnc(P,D,C,Q,X,B)
      → ∃U. ExecEnc(P,D,C,Q,X,B,U)

    PlanDec(P,D,C,B,X,K,R) ∧ BudgetSufficientDec(P,D,C,Q,B)
      → ∃U. ExecDec(P,D,C,Q,B,X,K,R,U)

The completeness theorem is relative to the declared supported profile, well-formed plan, context, and sufficient budget. It does not say that execution must succeed when the budget is insufficient.

### 16.4 Exact observational equivalence

ObsEq(MeaningSource(P,S), MeaningPlan(P,D)) means all of the following, with the same profile and contract version:

**Encode equivalence**

    ∀C,X,B.
      SourceEnc(P,S,C,X,B) ↔ PlanEnc(P,D,C,X,B)

**Decode equivalence**

    ∀C,B,X,K,R.
      SourceDec(P,S,C,B,X,K,R) ↔ PlanDec(P,D,C,B,X,K,R)

**Rejection equivalence**

For each source-level and operation-level invalid class, the source and plan relations agree on mandatory rejection class, stage, and contract-visible location/consumption behavior. If the protocol does not prescribe an exact error label, the profile may define an abstract error class, but the mapping must be stable and documented.

**Resource equivalence**

The plan may have a conservative implementation budget, but it must not weaken any protocol/profile hard bound. If exact resource equivalence is not meaningful at the source level, T0 must state a refinement inequality instead:

    PlanUsageBound(P,D,input) ≤ DeclaredProfileLimit(P,S,input)

The inequality direction and units must be fixed. Resource claims cannot be omitted from ObsEq without an explicit scope exclusion.

### 16.5 Admissible and rejected domains

Define:

    ValueAdmissible(P,S,C,X) := ∃B. SourceEnc(P,S,C,X,B)
    WireAdmissible(P,S,C,B) := ∃X,K,R. SourceDec(P,S,C,B,X,K,R)

Define MustRejectEnc(P,S,C,X,e) and MustRejectDec(P,S,C,B,e) independently from the successful relations. They identify values/wires that the normative contract requires the Codec to reject with class e or a permitted refinement of e.

Required consistency laws:

    ValueAdmissible(P,S,C,X) → ¬∃e. MustRejectEnc(P,S,C,X,e)
    WireAdmissible(P,S,C,B) → ¬∃e. MustRejectDec(P,S,C,B,e)

If the normative protocol intentionally permits overlapping interpretations or context-dependent classification, the context and selector must be included in the relation so the domains are disjoint after conditioning. Do not hide ambiguity by choosing a branch in the implementation.

For every input outside both the admissible and must-reject domains, the profile must explicitly classify it as unsupported, unspecified, or outside the theorem scope. It cannot be silently treated as admissible.

### 16.6 Full proof chain

The mathematical correctness argument is the composition of three independent bridges:

    SourceContract S
       |  T0: Load + source/plan preservation
       v
    Normalized Plan D
       |  T2–T4: constructor denotation and composition
       v
    MeaningPlan(P,D)
       |  interpreter soundness/completeness
       v
    ExecEnc / ExecDec
       |  T8: Rust simulation/refinement
       v
    Rust observations

At the same time, protocol adequacy proves:

    MeaningPlan(P,D) ≈ MeaningSource(P,S)

and MeaningSource is independently related to the normative protocol clauses.

T5/T6 therefore have two explicit subclaims:
1. Plan adequacy: PlanEnc/PlanDec agree with the independent source/protocol relations for a plan loaded from S.
2. Interpreter adequacy: ExecEnc/ExecDec implement PlanEnc/PlanDec under sufficient budgets.

This prevents a theorem from being “proved” merely because the executor and its oracle share the same implementation-derived definition.

### 16.7 Required separation of theorem families

The theorem ledger must distinguish at least these families:

| Family | Mathematical statement | Must not be confused with |
|---|---|---|
| Source semantics | MeaningSource follows normative clauses and accepted options | Descriptor parser output |
| Load preservation | Source meaning equals normalized-plan meaning | Structural field-name copying |
| Constructor denotation | Each CoreSyntax node has a defined PlanEnc/PlanDec meaning | Merely declaring an inductive constructor |
| Composition | Parent plan denotation is the lawful composition of child denotations | A list append lemma with no plan mapping |
| Interpreter correctness | Exec simulates the Plan denotation | Rust source refinement |
| Protocol adequacy | A concrete NAS/PFCP descriptor maps into the supported profile | A bespoke proof of the whole engine per message |
| Rust refinement | Concrete Rust observations simulate Exec | Differential tests or Kani bounded checks |

## 17. Mathematical self-review of this amendment

This amendment closes several previously implicit distinctions, but it does not yet close the design gate. The following review items remain material:

1. **Denotation definitions need a final Lean encoding.** The relations are now separated at the mathematical level; an independent reviewer must check that their Lean definitions are not aliases of one another or derived from implementation output.
2. **Source meaning requires clause-level instantiation.** The generic definitions are protocol-neutral. The NAS profile must show how actual normative clauses and typed options instantiate them without adding per-message engine branches.
3. **Protobuf subset remains open.** The value algebra is a candidate; map fields, groups, extensions, unknown fields, proto2/proto3 presence, enum openness, and floating-point/decimal treatment need an explicit accept/reject decision.
4. **Placement remains profile-sensitive.** Coverage, holes, inactive segment ownership, and overlapping branch regions need concrete legal and illegal examples from the source contract before the constructor can be frozen.
5. **Error precedence is proposed, not normative.** The suggested ordering must be reconciled with API and protocol requirements and then turned into a deterministic relation.
6. **Resource units are specified but coefficients are not.** The formal cost model can prove accounting consistency only after the unit and charge policy are versioned; it cannot prove a wall-clock performance target.
7. **Delegate is conditionally compositional.** The generic theorem must state the delegated codec's assumptions and must not claim correctness of an unverified delegate.
8. **Rust refinement remains a separate open design decision.** The source-level verification method, supported subset, exact compiler assumptions, and TCB have not been selected.
9. **Axiom audit completeness is external to this document.** The 375-declaration NAS inventory and 18 omitted explicit audit entries remain a separate NAS proof-repository remediation; this design PR does not modify that repository.
10. **The universal quantifier is profile-bounded.** “Any Schema” means any finite, well-formed SourceContract expressible in the accepted profile, not arbitrary protocol syntax or unknown wire-affecting options.

The next review must challenge these definitions with counterexamples, not merely confirm that all headings are present. At minimum, use: a shared-octet field pair; an optional field whose condition depends on a later field; a length prefix with overflow/truncation; a marker repetition that can make zero progress; a Placement with a hole and an overlapping conditional segment; an unknown discriminator; an unknown wire-affecting custom option; and one delegated region. Each example must be classified as accepted with a derivation or rejected with a specified rule and stage.

**Disposition remains PROPOSED — NOT FROZEN.** The document is now detailed enough for a substantive mathematical review, but the open decisions and counterexample review above are mandatory before translating the full grammar into Lean.


## 18. Counterexample review: concrete classifications

The following cases are mandatory review witnesses. They test whether the proposed rules decide difficult inputs without relying on implementation intuition. The examples are schematic; protocol-specific acceptance still requires a normative clause and source-option mapping.

| Case | Concrete shape | Required classification | Rule that decides it | Required observable result |
|---|---|---|---|---|
| Shared octet, disjoint fields | Field A owns bits [0,3); field B owns [3,8) of the same octet | Accept if both ranges use the same declared absolute coordinate frame and their bit ownership is disjoint | Placement/Primitive ownership | Both values recovered; writes to one range preserve the other range |
| Shared octet, overlapping fields | A owns [0,4); B owns [3,8) and both are active | Reject at Load unless a specific shared-bit contract proves compatible ownership | PlacementWF | ContradictoryLayout/OverlappingOwnership; no plan is emitted |
| Mutually exclusive overlap | A and B overlap physically but their guards are statically proven mutually exclusive and the branch contract selects exactly one | May accept only if the exclusivity proof and branch ownership are part of the plan contract | Choice + Placement | Exactly one branch executes; no simultaneous write/read ownership |
| Optional field depends on a later field | Field X presence depends on flag Y, but Y occurs later in wire order | Accept only with a declared bounded pre-read, shadow value, or deferred check before commit; otherwise reject at Load | Presence dependency availability | No speculative optional consumption; missing/unknown dependency is not treated as false |
| Length multiplication overflow | Prefix n is valid in its own field but n × unitScale exceeds the declared arithmetic range | Reject before child execution | BoundedRegion checked arithmetic | ArithmeticOverflow at Decode/Encode; no child reads/writes |
| Truncated length region | Prefix declares a child region ending beyond parent.end | Reject at Decode before entering child | BoundedRegion parent containment | TruncatedInput/OutOfRegion; no successful partial child value |
| Zero-progress marker repetition | Child returns success with the same cursor and marker remains absent | Reject the plan at Load if no other finite decreasing measure exists; if discovered dynamically, fail rather than loop | Repeat progress premise | NonProgress/InvalidCount; bounded termination |
| Empty fixed-count elements | FixedCount(n) with n finite and child consumes zero bits | Not automatically a termination failure: allowed only if the protocol contract permits empty elements, n is bounded, and each iteration decreases remaining count | Repeat finite-count rule | Exactly n distinct InstancePaths; budget charges n iterations |
| Placement hole | Declared segments leave a gap in the parent region | Accept only if gap policy explicitly defines reserved constant, preserved input, opaque retention, or permitted unconsumed remainder; otherwise reject | Placement coverage/gap policy + parent TailPolicy | No implicit zero-fill or silent discard |
| Unknown discriminator | Selector bytes map to no branch | Reject at Decode; never select a default branch unless the source contract explicitly defines one | Choice/Dispatch unknown-selector rule | UnknownOrAmbiguousSelector at selector boundary |
| Unknown wire-affecting option | Descriptor contains an unrecognized custom option that may alter field layout or presence | Reject at Load | UnknownOptionPolicy | UnsupportedRequiredConstruct/UnknownWireOption with source location |
| Bounded delegation | Delegate receives [a,b), returns success after consuming only [a,c) where c < b and no remainder policy exists | Reject delegated result | InterfaceContract exact-consumption rule | DelegateBoundaryMismatch; parent does not commit |
| Opaque preservation | OpaqueBytes receives [a,b) and retention policy is Preserve | Accept bytes as uninterpreted data, without claiming inner validity | OpaqueBytes | Exact bytes and length preserved; no delegated semantic claim |

### 18.1 Consequences of the witnesses

1. **Shared-octet correctness is bit ownership, not byte ownership.** Two fields may share an octet if their bit sets are disjoint. Byte-level disjointness would be too strong; unqualified overlap would be unsound.
2. **Forward conditions are an availability problem, not a Boolean-expression problem.** The grammar must state when a fact becomes known and how a pre-read/deferred check is bounded and reconciled with ordinary field order.
3. **Length validity has two separate checks.** The arithmetic result must fit its declared integer domain, and the resulting region must fit its parent. Passing one does not imply the other.
4. **Termination and zero-width semantics are not identical.** A finite fixed count can terminate even when each element is zero-width, but that may still be prohibited by protocol semantics or resource policy. Marker-driven repetition requires positive progress or another decreasing measure.
5. **Placement holes are semantic.** They must be classified as reserved, preserved, opaque, or intentionally unconsumed. “The cursor skips it” is not a specification.
6. **Opaque and delegated bytes remain distinct.** OpaqueBytes preserves uninterpreted data; Delegate transfers a bounded region to another semantic contract.

These witnesses do not close the open profile decisions in §14. They define the questions a reviewer must answer and the consequences of each answer.

## 19. Review disposition after counterexample pass

This pass finds the proposed model structurally capable of classifying the listed cases, but several classifications remain conditional on profile choices: Placement gap policy, mutually exclusive branch proof, empty fixed-count element legality, exact error precedence, and Delegate's interface trust contract.

No counterexample in this table is a theorem or CI result. The next independent review must either derive each accepted case from the constructor rules or show that the relevant SourceWF/PlanWF predicate rejects it. A prose assertion without a derivation is insufficient.

**Status remains PROPOSED — NOT FROZEN.**


## 20. Intended use: engineering logic review before implementation

The acceptance target for this phase is **a coherent, implementable semantic design**, not a Lean development.

A reviewer should be able to take any supported construct and answer, without consulting the current Go implementation:

1. What input data and context does it consume?
2. What exact value or wire bits does it produce?
3. What cursor, region, scope, and presence state changes?
4. Which preconditions must hold before execution?
5. What malformed or contradictory cases must be rejected, and at which stage?
6. What state is committed on success, and what remains unchanged on failure?
7. How does it compose with its parent and siblings?
8. What Rust data structure and function should implement it?
9. Which examples and tests would expose a wrong implementation?

A construct is logically ready when its normal path, boundary cases, failure path, and composition behavior are all unambiguous and mutually consistent. It does not need a Lean theorem at this stage. Lightweight mathematical notation is used to remove ambiguity, not to force a theorem-prover encoding.

### 20.1 Evidence expected at this phase

For each constructor and cross-cutting rule, maintain:
- a plain-language semantic contract;
- a state-transition description or pseudocode;
- at least one successful worked example with before/after state;
- negative and boundary examples with expected error/stage;
- parent/child composition examples;
- Rust type/function mapping;
- test cases that can be implemented and run;
- unresolved decisions explicitly marked with owner/evidence needed.

The worked examples must include actual bit/byte layouts where relevant. A statement such as “preserves neighboring bits” must be demonstrated on a concrete octet with masks and expected output.

### 20.2 What is not a gate now

Lean translation, T0–T8 theorem completion, selection of a universal source-level Rust verifier, and compiler-correctness proofs are not prerequisites for engineering-design acceptance. They remain optional future assurance. This does not waive the whole-project design gate below.

### 20.3 Implementation authorization

No Rust implementation slice is authorized while the repository is in the design/reconciliation phase. A locally complete constructor or a working POC is not an exception. The complete constructor inventory and composition contracts, independent Load/Encode/Decode/Reject/Resource semantics, Schema-to-CoreSyntax-IR/Plan mapping, NAS and NEWNAS instance validation, PFCP reuse/gap analysis, Rust API/ownership/error/resource contracts, bilingual consistency, and independent overall review must all be complete. The Owner must then explicitly accept the whole design and authorize implementation.

## 21. Relationship to the Wire/Primitive worked design

The Wire/Primitive document is retained as a design example and evidence artifact. It is not an implementation authorization and does not override the whole-project gate in §20.3 or the repository Agent instructions. Any implementation-oriented wording in that document must be read as a proposed mapping, not permission to write or expand Rust code. Its contracts must be reconciled with the complete generic design before the Owner can authorize implementation.


## 22. Engineering review disposition — 2026-12-28

The current semantic proposal is a useful architecture and vocabulary baseline, but it is not yet a closed implementation contract. The engineering review findings and required decisions are tracked in [GENERIC-DESIGN-REVIEW-2026-12-28.md](reviews/generic-design-review-2026-12-28.md).

In particular, do not treat the current equations as sufficient merely because they are quantified. The review must resolve cursor/addressing consistency between Primitive and Sequence, exact parent cursor behavior for BoundedRegion/Choice/Repeat, selector and presence fact acquisition, termination on malformed remainders, Placement branch/gap/ownership semantics, root output coverage, resource units/accounting, and the actual DescriptorSet-to-plan mapping.

The semantic proposal remains PROPOSED and NOT READY for implementation. Lean translation, T0–T8 proof completion, and selection of a universal Rust verifier/TCB are not prerequisites for the engineering-design review, but the complete generic design and explicit Owner authorization are mandatory before any Rust implementation.
