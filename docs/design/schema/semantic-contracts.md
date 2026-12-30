> **Normative owner:** This is the single source of truth for typed semantic domains, CoreSyntax meaning, constructor execution, composition, rejection, resources, and independent Encode/Decode relations. Other documents may summarize or apply these contracts, but must not redefine them. Where another design document conflicts, this document owns the semantics and the conflicting document must be reconciled.

> Migration note: This document preserves historical mathematical contracts and open decisions. See [Type system](type-system.md) and [Encoding rules](encoding-rules.md) for current candidates. Historical CoreSyntax and T0–T8 are not frozen definitions of the new language; reconciliation is required. NAS expressiveness is the current priority, not Rust refinement proofs.


# Generic Codec Semantic Contracts — Detailed Mathematical Definition

**Status:** detailed design amendment; proposed, not frozen  
**Date:** 2026-12-28  
**Scope:** protocol-neutral Codec semantics; NAS first, PFCP second  
**Related design inputs:** [Schema source contract](../generic-codec/schema-contract.md); [end-to-end derivation](../generic-codec/derivation-and-instantiation.md).  
**Proof-plan reference:** [Formal model and proof obligations](../../verification/formal/formal-verification.md).

This document replaces semantic sketches with explicit domains, constructor rules, invariants, state transitions, and correctness arguments. Its primary purpose is an engineering-level logical consistency review and a reliable design input for detailed Schema work and Rust implementation. It is not written to require Lean, and it does not claim that the definitions have been implemented or machine-proved.

## Current candidate versus historical baseline

The eleven historical CoreSyntax constructors remain an audit baseline, not a mandatory inventory for the new language. The [Schema contract](../generic-codec/schema-contract.md) owns source-language definitions.

New Schemas do not require independent Placement syntax. Prefer lowering the 10 Placement rules and 24 segments in NAS Registry v8 to ordered Sequence, conditions, lengths and local boundaries. Preserve field ownership, execution multiplicity, branches, consumed regions and bidirectional semantics. Never guess trailer positions.

Until the full audit and compositional equivalence review are complete, Placement constructors, semantics and proof obligations below remain historical baseline material and open decisions, not final requirements. If composition cannot express a legal layout, provide a concrete counterexample before deciding whether to retain an independent constructor. Neither constructor count nor implementation is authorized for freeze.

## 0. Decision boundary and notation

A Runtime Profile P is the finite, versioned capability contract implemented by the Codec runtime: supported constructors, option semantics, value algebra, resource dimensions, and protocol encoding-rule adapters. P is an implementation/runtime contract, not a per-call or per-Load user-supplied protocol selector. The SourceContract identifies its protocol and encoding-rule family and declares the required semantic version. Load resolves that declaration against the runtime's supported profiles. If it cannot resolve exactly one compatible profile, or the source omits information needed to do so, Load fails explicitly; the caller must not supply protocol facts to compensate. Generic correctness is quantified over every finite SourceContract and normalized plan accepted by a supported P, not over a list of known message names.

Three kinds of statements are distinct:
1. Definition: fixes the meaning of an object or relation.
2. Assumption/precondition: restricts a theorem's quantified domain and must be independently justified.
3. Theorem obligation: a proposition to be proved; writing it here is not evidence that it has been proved.

No semantic definition may be weakened to a trivially true predicate, an empty admissible domain, an all-zero cost, or an operation that always rejects. Every major relation must have a successful witness and a rejected witness.

Let S be a source contract, D a normalized plan, C the per-call internal execution fact environment, X a typed value, B a wire value, Q a resource budget, and O an observable outcome. C is created and populated by the engine from S, D, the current input/value, and execution progress; it is never supplied by the public caller.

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

A FieldMap is a finite map keyed by FieldId; duplicate field keys are impossible by construction. Every value satisfies the field's declared type and range.

Field presence is:

    Presence(A) := Absent | Present(A)

Present(0), Present(false), and Present(empty bytes) are distinct from Absent. Presence is not inferred from a default scalar value.

Condition evaluation uses a separate knowledge domain:

    Knowledge(A) :=
      Known(A)
    | KnownAbsent
    | NotYetAvailable
    | Contradictory(reason)

NotYetAvailable is not false. It means a declared dependency has not yet been produced by the current execution schedule and may be resolved by an explicitly specified pre-read or deferred check. Contradictory is not unknown. A dependency that can only be satisfied by an out-of-band caller fact is not a runtime Knowledge state: it is outside the V1 Codec contract and must be rejected during Load unless handled by a separate protocol/security layer. Unsupported and ResourceExhausted are execution outcomes, not field values.

### 1.6 Execution facts and scope

The execution fact environment is a typed finite map keyed by (namespace, FactId, InstancePath). V1 namespaces are StaticLoad, ProtocolMessage, and LexicalScope. There is no CallerInput namespace. StaticLoad facts are fixed by the validated source/plan; ProtocolMessage facts are derived from the current message's wire/value; LexicalScope facts are produced by active parent/child execution. The map has unique keys. Lookup returns Knowledge and never silently chooses among duplicates.

Scope resolution follows only the declared internal scope chain: current instance and the specified nearest parent/ancestor. Sibling scopes are not visible unless the source contract explicitly declares an internal export/import relation. No lookup falls back to caller-provided or hidden session state.

A condition may read only facts in its statically declared dependency set. Each dependency has a type, internal namespace, scope rule, direction, and availability point. Only a wire-executable dependency may control wire layout, field boundaries, repetition, consumption, or branch selection. Every such dependency must be derivable from the source contract and current message/value; otherwise Load rejects the affected plan. A source condition explicitly classified as SEMANTIC_ONLY is different: it is retained as typed protocol-applicability metadata and is not evaluated by the base structural Codec. Its external facts do not become Decode/Encode dependencies, even when its declared scope includes Decode. A separate protocol-conformance layer may evaluate that metadata against its own procedure/state model; V1 does not pass that state into the generic Codec.

## 2. Source contract and Load semantics

### 2.1 SourceContract

A SourceContract is the tuple:

    S = (sourceId, protocolId, encodingRuleId, semanticContractVersion,
         descriptorGraph, typedOptions, registry, clauseMap, unknownOptionsRaw)

unknownOptionsRaw retains every unrecognized option/extension's field number, wire type, raw encoded value, descriptor path, and source artifact provenance. A parser that discards unknown option bytes cannot satisfy this SourceContract.

It contains:
- protocolId and encodingRuleId, which identify the protocol and its wire encoding rules from the source itself;
- required semanticContractVersion and applicable Registry identity/version;
- exact DescriptorSet identity and digest;
- message/field/enum types, cardinality, explicit presence, oneof membership;
- meaningful declaration and wire-layout ordering;
- every typed custom option and extension that can affect wire meaning;
- message dispatch and protocol registry metadata;
- source provenance and applicable normative clause references;
- unknown options, with explicit classification of whether they can affect wire meaning.

A descriptor field number is not a wire offset or protocol IE identifier unless an explicit reviewed mapping says so.

### 2.2 Independent source meaning

MeaningSource(P,S) is an independently defined interpretation of normative protocol clauses and the reviewed source contract. It separates two different contracts:

**Wire meaning**, which is the domain of the base structural Codec:
- wire-encodable structured values and their permitted wire representations;
- admissible received wire values;
- decoded typed values and field/occurrence identities;
- consumed boundaries and retained/skipped information;
- mandatory wire-level rejection cases and observable error categories;
- structural/resource limits that belong to the profile contract.

**Protocol-applicability metadata**, which is retained but not evaluated by the base Codec:
- typed SEMANTIC_ONLY condition expressions;
- their stable rule/field identities, scope, presence relation, and normative references;
- the external procedure/applicability facts named by those expressions.

A higher-level protocol-conformance component may interpret this metadata against its own procedure-state model. That component and its state are outside the generic Codec API and outside the base Codec's Encode/Decode correctness relation. Do not conflate wire-decodability with full protocol-semantic validity.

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
      ∧ WireConditionWF(P,S)
      ∧ SemanticMetadataWF(S)
      ∧ LengthCountWF(P,S)
      ∧ DispatchWF(P,S)
      ∧ ProvenanceWF(S)
      ∧ UnknownOptionPolicy(P,S)

Each conjunct must have a constructive definition and negative examples. In particular:
- references resolve uniquely under declared scope rules;
- every wire-affecting option is understood or causes rejection;
- every required source construct belongs to the supported profile;
- lengths, counts, units, offsets, and boundaries are non-contradictory;
- every wire-executable condition dependency is typed and has an internal availability/derivation strategy;
- SEMANTIC_ONLY metadata is well-typed, uniquely referenced, and preserved without execution; it must not be referenced by a wire-layout execution step;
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

**Scope:** scope is an identity/resolution discipline on values and facts, not a wire operation. It is represented in typed references and execution fact-environment lookup.

**Dispatch:** may normalize to Choice if selector read, errors, boundaries, and observations are equivalent. Keep a source-level Dispatch constructor only if it has a distinct registry/unknown-selector contract; normalization must preserve provenance.

### 3.3 Primitive specification

PrimitiveSpec contains FieldId, declared value type, width/length expression and unit, signedness, scalar byte order, within-octet bit order, range/enum constraints, reserved-bit policy, and source provenance. It does not own a wire address: its parent supplies the start position. Sequence supplies its current cursor; Placement supplies a validated positioned region. This prevents a Primitive's embedded absolute offset from bypassing Sequence cursor order.

A primitive field has no implicit default width, endian, presence, or padding rule. Presence is represented by an enclosing Presence node or an explicit direction-specific wrapper.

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

### 4.6 Presence, wire conditions, and semantic-only applicability

The base Codec executes only a **WirePresenceSpec**. It contains separate send and receive predicates derived from the source contract and the current value/message:

    SendWirePresent(C,X,scope) : Decision
    RecvWirePresent(C,B,Env,scope) : Decision

Decision is Yes, No, or Unknown(reason). A wire-condition evaluator is a typed partial interpretation over engine-derived Knowledge values. It must not read caller-supplied procedure state.

Encode:
- Yes requires the field value to be Present and encodes the child;
- No requires the field value to be Absent and emits no child bits;
- Unknown fails with InvalidConditionState/UnavailableDependency;
- contradictory value/wire-predicate combinations fail.

Decode:
- actual IEI/tag/selector and framing determine whether an optional wire field is present;
- a wire-executable condition may further constrain a declared layout/conditional block using internally derived facts;
- an absent optional field returns Absent and consumes no child bits;
- a field is not present merely because bytes remain.

A Protobuf-optional field is not automatically optional on the wire. Wire presence is determined by the declared wire format, dispatch, and wire-executable conditions.

A source condition marked SEMANTIC_ONLY is **not** a WirePresenceSpec. Preserve it as typed ProtocolApplicabilityMetadata, including its expression, scope, presence relation, field identity, and rule identity. The base Codec does not evaluate it. Its scope may say encode or both; this is metadata for a higher-level protocol validator, not a request for public Decode/Encode Context. In particular, the NAS presence-relation truth table is protocol-semantic metadata and is not applied by the base structural Codec.

Every wire-executable receive-side dependency identifies an internal derivation source: an earlier decoded field, bounded pre-read field, enclosing boundary/count/terminator, or deferred validation resolved before commit. There is no explicit invocation-context source. A wire dependency without an internal derivation is rejected by Load; it must not be deferred to the caller. A SEMANTIC_ONLY condition may contain external procedure facts, but it is retained and not evaluated. Forward references in wire execution are permitted only if safe pre-read, shadow-value acquisition, or deferred validation before commit is declared with exact region/ownership/cursor effects. Otherwise Load rejects the plan.

### 4.7 Repeat

RepeatSpec has exactly one finite termination basis:
- FixedCount(n);
- DerivedCount(expr, maximum);
- RegionExhaustion(boundary, positiveProgress);
- ExplicitTerminator(terminator, maximum, terminatorOwnership).

It also declares elementMinimumConsumption and a tail policy. RegionExhaustion succeeds only at the exact declared boundary; a nonempty remainder shorter than the minimum next element is TruncatedInput/InvalidRemainder, not normal termination. FixedCount/DerivedCount executes exactly n elements and returns its resulting cursor to the parent, whose tail policy decides any remainder. ExplicitTerminator declares whether Repeat consumes the terminator or returns its start to the parent; it cannot be consumed twice.

Each iteration returns a strictly greater cursor position, consumes one remaining finite count, or decreases another explicit well-founded measure. A marker loop cannot succeed without progress. Empty elements are rejected unless a finite count decreases.

Decode returns an ordered list of values and unique InstancePath indices. Encode requires the number of values to agree with declared count/length rules. A maximum count and resource budget are checked before allocating or iterating.

Required theorem: induction on remaining count/region measure proves termination and parent-boundary preservation; successful iteration count equals produced/decoded instance count; no duplicate instance identity exists.

### 4.8 Placement (historical baseline; replacement pending)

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
1. X is well-typed for S and satisfies wire-level send-side value constraints;
2. required/forbidden field and oneof conditions required by the wire contract hold;
3. every scalar, enum, length, count and discriminator value is permitted;
4. B has protocol-defined field order, bit/byte interpretation, reserved bits and boundaries;
5. derived lengths/counts agree with encoded content;
6. B is permitted by the normative wire meaning of the source contract;
7. canonicalization rules are satisfied if the profile requires canonical output.

EncSpec is a relation, not necessarily a function: a protocol may permit multiple byte encodings. If implementation chooses one canonical encoding, CanonEnc(P,S,C,X,B) is a separately specified subrelation of EncSpec.

### 5.2 Decode specification

DecSpec(P,S,C,B,X,K,R) holds iff:
1. B is a bounded wire sequence and the relevant input region is declared;
2. wire structure is admissible under receive-side wire rules, including dispatch and wire-executable layout conditions;
3. X preserves field types, FieldIds, oneof selection, repeated order and InstancePaths;
4. absent, present-zero, unknown and retained data are distinguished;
5. K is the exact consumed end in the declared unit;
6. R contains exactly the information the contract requires to retain or report;
7. trailing bytes are accepted only under the enclosing boundary policy.

Decode admissibility is not defined as the image of Encode. Receive-side wire rules may accept representations that the sender would not generate, or reject values that are structurally encodable. SEMANTIC_ONLY protocol-applicability conditions are not part of this base Decode relation.

### 5.3 Engine execution and correctness

Define independent engine relations:

    ExecEnc(P,D,C,Q,X,B,Qused)
    ExecDec(P,D,C,Q,B,X,K,R,Qused)

They are derived by constructor rules in §4 and do not call implementation code.

Soundness:

    ExecEnc(...) → EncSpec(...)
    ExecDec(...) → DecSpec(...)

Completeness, relative to explicit admissible domains and sufficient budgets:

    WireValueAdmissible(P,S,C,X) ∧ BudgetSufficientEnc(...)
      → ∃B,Qused. ExecEnc(...) ∧ EncSpec(...)

    WireAdmissible(P,S,C,B) ∧ BudgetSufficientDec(...)
      → ∃X,K,R,Qused. ExecDec(...) ∧ DecSpec(...)

Completeness is not claimed outside the frozen supported Runtime Profile, well-formed plan, engine-derived execution environment, and resource domain.

## 6. Rejection and error semantics

### 6.1 Error algebra

Use a typed error algebra with at least:
- InvalidSource / ContradictoryOption;
- UnsupportedRequiredConstruct;
- UnresolvedReference / AmbiguousReference;
- UnresolvableDeclaredDependency;
- InvalidStructuredValue / MissingRequiredField;
- UnknownWireDiscriminator / AmbiguousWireDispatch;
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
- U(u): inputs outside Runtime support or whose wire-required facts cannot be derived from the Schema/current input. Such wire interpretations are explicitly rejected by Load/Decode/Encode; they are not repaired with caller-supplied Context. SEMANTIC_ONLY applicability metadata is not a missing wire fact and does not by itself make an input unsupported.

A and R are disjoint. U is not silently accepted. The contract states whether U is mandatory rejection or outside the theorem's quantified scope; public API should normally reject unsupported required semantics.

    ∀u. A(u) ∧ BudgetSufficient(u) → Success
    ∀u. R(u) → Failure(requiredClass, requiredStage)

An implementation that always rejects fails completeness. An implementation that accepts every input fails soundness.

### 6.3 Error precedence and atomicity

When multiple faults coexist, define deterministic precedence. Proposed stage order:
1. static Load contradictions/unsupported required metadata;
2. statically unresolvable dependencies are rejected at Load; a dependency unexpectedly unavailable at execution is InvalidConditionState;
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
      ProfileOK(P) ∧ PlanWF(P,D) ∧ ExecutionEnvWF(P,D,C)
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

Dependencies: typed values and engine-derived execution environment, T1, expression evaluator.

### T5 — Decode

Prove Decode soundness, completeness over WireAdmissible, exact consumption, retention, and must-reject behavior.

Dependencies: T0–T4, independent DecSpec and RejectSpec.

### T6 — Encode

Prove Encode soundness, completeness over WireValueAdmissible, field/bit ownership, derived length/count consistency, and wire-level must-reject behavior.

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
- one unresolved-dependency witness where conditions apply;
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
      sendWire : C × X × B → Prop,
      receiveWire : C × B × X × K × R → Prop,
      semanticMetadata : TypedSemanticOnlyMetadata(S),
      rejectLoad : S × LoadErrorClass → Prop,
      rejectWireSend : C × X × EncodeErrorClass → Prop,
      rejectWireReceive : C × B × DecodeErrorClass → Prop,
      resourceBound : C × InputShape × ResourceBound → Prop
    }

ResourceBound is a tuple of upper limits in the seven declared resource dimensions in §7.1. It records units and whether each component is cumulative, peak, or an input/output extent. A bound is meaningful only together with its unit and accounting mode.

The fields are relations, not executable callbacks. They are derived from the normative clauses and accepted typed options. The notation C × X × B → Prop is a relation signature, not a total function returning a Boolean computed by the implementation.

### 16.2 Plan denotation

Define PlanEnc(P,D,C,X,B), PlanDec(P,D,C,B,X,K,R), PlanReject(P,D,C,input,error), and PlanResource(P,D,C,input,usage) by structural denotation of the normalized constructors in §3–§4.

MeaningPlan(P,D) contains the wire send/receive, load/send/receive rejection, and resource relations, plus the preserved typed semantic-only metadata. Its execution relations are defined recursively over the finite wire-plan syntax and wire-executable condition semantics. Semantic-only metadata is preserved by a separate lossless mapping; it is not converted into an executable plan node. MeaningPlan is not defined by invoking the Rust interpreter, Go implementation, or the operational Exec relations.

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

The completeness theorem is relative to the declared supported Runtime Profile, well-formed plan, engine-derived execution environment, and sufficient budget. It does not say that execution must succeed when the budget is insufficient.

### 16.4 Exact observational equivalence

ObsEq(MeaningSource(P,S), MeaningPlan(P,D)) means all of the following, with the same profile and contract version. Encode/Decode equivalence is wire-level only; protocol-applicability conditions are not evaluated by the base Codec.

**Encode equivalence**

    ∀C,X,B.
      SourceWireEnc(P,S,C,X,B) ↔ PlanEnc(P,D,C,X,B)

**Decode equivalence**

    ∀C,B,X,K,R.
      SourceWireDec(P,S,C,B,X,K,R) ↔ PlanDec(P,D,C,B,X,K,R)

**Rejection equivalence**

For each wire-level source and operation invalid class, the source and plan relations agree on mandatory rejection class, stage, and contract-visible location/consumption behavior. Higher-level SEMANTIC_ONLY applicability failures are outside this rejection equivalence. If the protocol does not prescribe an exact error label, the profile may define an abstract error class, but the mapping must be stable and documented.

**Semantic metadata preservation**

Every SEMANTIC_ONLY rule and binding in S is preserved in D with the same stable rule/field identity, typed expression, scope, presence relation, and normative reference. Preservation does not imply evaluation or protocol-conformance approval.

**Resource equivalence**

The plan may have a conservative implementation budget, but it must not weaken any protocol/profile hard bound. If exact resource equivalence is not meaningful at the source level, T0 must state a refinement inequality instead:

    PlanUsageBound(P,D,input) ≤ DeclaredProfileLimit(P,S,input)

The inequality direction and units must be fixed. Resource claims cannot be omitted from ObsEq without an explicit scope exclusion.

### 16.5 Admissible and rejected domains

Define:

    WireValueAdmissible(P,S,C,X) := ∃B. SourceWireEnc(P,S,C,X,B)
    WireAdmissible(P,S,C,B) := ∃X,K,R. SourceWireDec(P,S,C,B,X,K,R)

Define MustRejectEnc(P,S,C,X,e) and MustRejectDec(P,S,C,B,e) independently from the successful relations. They identify values/wires that the normative contract requires the Codec to reject with class e or a permitted refinement of e.

Required consistency laws:

    WireValueAdmissible(P,S,C,X) → ¬∃e. MustRejectEnc(P,S,C,X,e)
    WireAdmissible(P,S,C,B) → ¬∃e. MustRejectDec(P,S,C,B,e)

If the normative protocol intentionally permits overlapping interpretations, the source contract must define a deterministic wire-derived discriminator or an explicit protocol adapter rule that makes the domains disjoint. V1 does not resolve wire ambiguity using caller-supplied context or selectors. If the input cannot determine a unique interpretation under the declared encoding rules, Decode rejects it as ambiguous; the implementation must not guess.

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

1. What wire input does it consume, and how are all dependencies derived from the source and current execution?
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

The current semantic proposal is a useful architecture and vocabulary baseline, but it is not yet a closed implementation contract. The engineering review findings and required decisions are tracked in [GENERIC-DESIGN-REVIEW-2026-12-28.md](../generic-codec/reviews/generic-design-review-2026-12-28.md).

In particular, do not treat the current equations as sufficient merely because they are quantified. The review must resolve cursor/addressing consistency between Primitive and Sequence, exact parent cursor behavior for BoundedRegion/Choice/Repeat, selector and presence fact acquisition, termination on malformed remainders, Placement branch/gap/ownership semantics, root output coverage, resource units/accounting, and the actual DescriptorSet-to-plan mapping.

The semantic proposal remains PROPOSED and NOT READY for implementation. Lean translation, T0–T8 proof completion, and selection of a universal Rust verifier/TCB are not prerequisites for the engineering-design review, but the complete generic design and explicit Owner authorization are mandatory before any Rust implementation.

## Occurrence-level region and policy obligations (proposal)

An occurrence has a proven start, local limit, selected type and continuation. If a child finishes successfully, its cursor is within its assigned region; a sibling begins at the specified continuation, not at the parent's limit by default. Repetition must progress or terminate. Zero elements consume zero element bytes; the outer framing may still be present.

A cardinality constraint on the sender is not necessarily a rejection predicate on received bytes. Define independent sender admission, receiver projection/skip, bounded cursor return, and canonical value projection. For receiver caps, validate enough framing to skip only the rejected remainder of the exact enclosing region. Preserve the following sibling. Separate semantic value equality from byte equality when a reserved/spare bit or an ignored region is normalized. Diagnostic changes need explicit disposition rather than implicit acceptance.

These proposed obligations specialize existing region, repetition, presence and error contracts. They do not introduce NAS names into the generic core. See [the NAS evidence](../../validation/nas/nas-schema-mapping.md#m-n-audit).

### Receiver quota with exact remainder

Let R = [s,e) be an independently established local region. Let k be a sender count limit and a receiver retention limit for this occurrence. Let c be the current cursor. The proposed sender relation admits only lists of length at most k. The receiver relation iterates the element decoder while the retained count is less than k and c is less than e. Each successful element advances c and satisfies the child relation. A child error before reaching k is a failure, not a skip. At count k, a policy of ignoring the remainder consumes only [c,e), without invoking another child. If c reaches e earlier, terminate normally. Return cursor e and the retained list. Never use this policy on an unbounded or shared sibling region. A marker/count-terminated list requires a separately justified skip contract.

The skipped span participates in the accepted region/resource accounting. Check budget before the skip and keep failure atomicity, cursor and provenance per the ordinary region contract. If budget/region proof is insufficient, fail closed. The result need not preserve ignored bytes on re-encoding. This rule is a candidate specialization of Repeat and receiver projection, not a new abstract value type.

## Directional domains and difference adjudication (proposed)

Define four separate domains for each typed occurrence: representable wire values W, admissible sender values T, structurally decodable values R, and the procedure-level compliant domain C. T and R are not generally equal. A reserved value can belong to W and R while being outside T. R membership does not imply C membership. A structural Decode result must retain sufficient value/presence evidence for the caller; it does not perform a stateful protocol response.

For an explicitly ignored spare field, define a semantic projection and a distinct canonical transmit value. Preserve raw wire evidence separately if required by the output contract. A structural contradiction (for example an operation-specific count of zero encoded as nonzero) is not a reserved-value policy. It cannot be made legal by relaxing a value exclusion.

Within a proven region, an optional trailing carrier may be absent only at a valid prefix boundary. All bit slices of a present carrier share presence. If the second carrier requires the first, enforce the implication. Reject a truncated carrier or an ambiguous boundary before consuming a sibling. For multiple simultaneously invalid conditions, choose a stable, documented error priority and offset. A protocol that specifies invalidity but not an internal diagnostic does not settle this implementation contract.

The NAS examples and their limits are in [N→O validation](../../validation/nas/nas-schema-mapping.md#n-o-audit). Do not encode specific NAS field names in the generic core.

### Bounded receive projection

Let E contain the raw span, direction, occurrence and any diagnosis. Define a separate projection P(E) into the receiver's semantic view. P may expose the value, mask ignored bits or omit an invalid occurrence. A raw parse that returns a number cannot authorize its publication. A structural error alone cannot authorize recovery.

Omission requires a trusted end e within the parent, a recoverable syntax class and an applicable occurrence rule. Retain E even on omission. Resume at e, charge the consumed span once and leave the suffix unchanged. A failure of framing, budget or admission cannot be converted to absence through this rule. A more specific procedure can still require a response based on E. The generic projection does not commit the procedure outcome.

### Measured child and ordered units (PROPOSED)

For a parent ending at e, let b be the child start and n the declared octet count. Check b ≤ e and n ≤ e − b before constructing the child view. A successful child must consume exactly n octets. Reserve the following fields for the parent. A value explicitly supplied as a measurement must agree with the encoded child size. If the source model cannot distinguish absent from explicit zero, require a separate presence witness or an input model that excludes supplied lengths. Do not infer presence from a scalar default.

For ordered lists distinguish an ignored unit from ignored contents. The former omits the unit. The latter can preserve the indicator while discarding its payload. Preserve the original span and the phase that follows it. Bound checks take priority over any such recovery. See [encoding rules](encoding-rules.md).

### Recovery and error selection within a bounded occurrence (PROPOSED)

Assume an admitted plan, a parent end and a rule for the current use. Track three coordinates separately. The evidence anchor is an absolute bit index from the most significant bit of octet zero. A missing bit may have the end index. The detection frontier is the exclusive end of the inspected prefix. The resume point is the verified end of the recovery scope. The last two coordinates use octets for aligned spans. A pending resume point cannot serve as a successful return cursor.

Apply §6.3 at each operation. First reject an extent already known to be impossible. Reserve the operation's entire charge before inspecting new data. Evaluate a controlling field as soon as its operands are available. A contradiction there precedes dependent tail errors. Record secondary facts only inside a proven region and under budget. For example, an impossible count can be decisive before a later reserved value. Transmit exclusions alone cannot select a receive error.

An authorized recovery discards tentative fields in its scope. Consume only the unpaid remainder. Preserve phase, evidence and cumulative work. Drop temporary storage while retaining both peaks. If a later sibling fails, discard the whole pending result, including projected units and the public cursor. Keep diagnostic usage observable. A failed reservation leaves all counters at their previous values. Encode stages its own bytes and checks its own obligations. An ignored input span gives no permission to replay its bytes. See the [bounded experiment](../../validation/nas/nas-schema-mapping.md#p-q-audit).

<a id="ordered-reception"></a>

### Observation, projection and procedure (PROPOSED)

The public decoder receives bytes under a loaded plan and limits. It requires no session state. An occurrence contributes evidence with a path, ordinal, span, direction, observed control values and diagnostic coordinates. Distinguish absent, observed, ignored, incomplete and unavailable evidence. Never manufacture list elements from a contradicted count. Preserve encounter order even when the semantic view omits an occurrence.

The generic engine executes the framing, checks and bounded recovery selected by the profile. The profile owns local namespaces, directional syntax, occurrence policy and applicability of any skip. The caller owns application state and response choices. A caller may need a diagnostic record even on failure. Such a record cannot authorize a partial value. Publication of a complete decode does not commit application effects.

Keep wire order, clause priority and operation dependencies distinct. Apply local prerequisites before dependent checks. Preserve simultaneous observations. An earlier terminal disposition prevents later effects. Within an ordered list, use the provisional state after the previous operation. A rule referring to the original state must explicitly select the initial snapshot. A predicate over the resulting set waits for all relevant operations. Distinct lists have no implicit global ordering. Unspecified ties remain explicit policy choices.

### Cost of nested scopes (PROPOSED)

Use §7 units. For a successful region let H be bytes still owned by its parent on return. Let P be peak additional live bytes above the incoming baseline. Let D count additional stack frames. Before a child starts, B is the local live set including retained earlier results. Update the parent's peak with max(previous peak, B + child P). After return replace B by B + child H minus released storage. Count shared ownership only once. Include simultaneous source and destination storage during a copy. An omitted child returns H = 0 for discarded data. Account separately for retained evidence.

For a parent holding one frame, depth is the maximum of one and one plus each child depth. Add actual cumulative work, including recovery. A delegated limit reserves capacity. Merge actual usage once, return unused capacity and keep peaks. Check additions before arithmetic. On failure apply the same equations to the executed prefix and release tentative storage. For example, a parent holding 2 bytes and two children each peaking at 4 bytes and retaining 1 byte reaches 7 bytes. Taking only the largest child yields 6 and undercharges.

See [NAS evidence](../../validation/nas/nas-schema-mapping.md#q-r-audit) and [proof obligations](../../verification/formal/formal-verification.md#reception-r).
