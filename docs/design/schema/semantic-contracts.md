> **Normative owner:** This is the single source of truth for typed semantic domains, CoreSyntax meaning, constructor execution, composition, rejection, resources, and independent Encode/Decode relations. Other documents may summarize or apply these contracts, but must not redefine them. Where another design document conflicts, this document owns the semantics and the conflicting document must be reconciled.

> Migration note: This document preserves historical mathematical contracts and open decisions. See [Type system](type-system.md) and [Encoding rules](encoding-rules.md) for current candidates. Historical CoreSyntax and T0–T8 are not frozen definitions of the new language; reconciliation is required. NAS expressiveness is the current priority, not Rust refinement proofs.


# Generic Codec Semantic Contracts — Detailed Mathematical Definition

[Current obligations](../../verification/formal/traceability/TRACEABILITY.md#assurance-map) · A3-COMMON-001 · A3-COMMON-009 · A4-COMMON-005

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

Never substitute a tautology, artificially restricted inputs, fictitious zero cost or unconditional rejection for the specification. Give applicable success and rejection witnesses for major relations. Where a result class is independently impossible, prove unreachability and record the basis without inventing contrary behavior.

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

MeaningSource(P,S) interprets S using only P's language, typed options and encoding rules. Clause references provide traceability. Preserve what the declaration says even when it contradicts the standard, for comparison in [§5.5](#domain-coverage). Distinguish two components.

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

Source meaning is independent of actual Load, Rust, Go and fixtures. See [§5.4](#independent-domains) for the separate independence of protocol requirements.

### 2.3 Source well-formedness and support

Language well-formedness checks syntax and abstract constructs against language rules. SourceWF(P,S) additionally requires P to support the required semantics. Establish the following static criteria independently of actual loading.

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

where result is Loaded(D) or LoadError(e).

LoadSpec describes the logical disposition before budget truncation. Actual loading must realize it with sufficient budget. Check denied charges, precedence and publication for all budgets under [§16.3](#execution-adequacy).

<a id="load-totality"></a>
**Totality and exclusivity.** Fix a valid Profile P. InScope(P,S) covers all candidates reaching source checks, including contradictory and unsupported ones. Determine SourceWF independently under §2.3. RejectSource includes contradictions, unsupported required constructs, unknown wire-affecting options and other prescribed rejections. Prove exclusive and exhaustive classification (⊕). Never infer rejection rules from loader returns. Section 2.6 checks raw artifacts that fail before a candidate exists.

Let Outcomes(P,S) collect every possible result for the same logical load, including every possible published plan and all failures. It projects LoadSpec existentially over its plan argument. Use an absent plan marker on failure. The failure observation e includes stage, class, available location and externally visible publication trace. A returned error alone cannot rule out earlier publication. RequiredLoadError checks the first fault. NoPublication excludes partial publication. All laws below use this scope.

```text
∀ P,S. ProfileOK(P) ∧ InScope(P,S) ⇒
    (SourceWF(P,S) ⊕ RejectSource(P,S)) ∧ Outcomes(P,S) ≠ ∅

∀ P,S,D. ProfileOK(P) ∧ InScope(P,S) ∧ Loaded(D) ∈ Outcomes(P,S) ⇒
    SourceWF(P,S) ∧ PlanWF(P,D) ∧ ObsEq(MeaningSource(P,S), MeaningPlan(P,D))

∀ P,S,e. ProfileOK(P) ∧ InScope(P,S) ∧ LoadError(e) ∈ Outcomes(P,S) ⇒
    RejectSource(P,S) ∧ RequiredLoadError(P,S,e) ∧ NoPublication(e)
```

Thus a valid source yields at least one plan and every result is an equivalent plan. A required rejection can yield only prescribed failures. Multiple physical layouts are possible. One correct layout cannot excuse unchecked exits. Separately prove safe termination of actual loading at every budget, prescribed disposition with sufficient budget, and first denied charge with no publication on exhaustion.

ObsEq is observational equivalence, not descriptor-tree equality. It compares:
1. Encode admissible domains and permitted wire results;
2. Decode admissible domains, values, consumed ends, and retained information;
3. mandatory rejection classes/stages;
4. contract-visible resource limits and structural bounds.

Load completeness is relative to SourceWF and the finite supported profile. It does not require accepting malformed descriptors.

### 2.6 Actual DescriptorSet bridge

<a id="artifact-bridge"></a>
**Independent interpretation and actual reading.** Pin source, imports, option definitions, generator version, arguments and actual DescriptorSet. Use A2 language interpretation as the expectation. Check preservation of all relevant distinctions in the artifact, then agreement of actual parsing and static checks with that source contract. A DescriptorSet alone supports a claim about that artifact only. A digest identifies the artifact.

- Detectable corruption, invalid references or ambiguity must be rejected at the specified stage without publication.
- If a generator loses an option yet emits the same artifact as another legal source, the artifact alone cannot distinguish intent. This defeats source-to-artifact fidelity. The loader cannot guess. Without a trusted generation assumption or independent verification, the source-level claim stays open.
- For every actual published plan, derive the expected semantics from independently interpreted S. Check S → I, I → D and representation of D by the actual plan. Never derive the expected plan from actual output.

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

These relations describe the formal engine. Sections 5.1–5.2 define source successes. Sections 5.4–5.5 define independent protocol requirements and conformance.

The active region must be well-formed and inside its parent. References must be typed and in scope. Confine accesses to the active region. Successful children return the precise required boundary. A charged action requires successful precharge. Denial is itself a valid terminal transition checked under §16.3. Insufficient budget cannot exclude that execution.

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

Required theorem: induction on remaining count/region measure proves termination and parent-boundary preservation; count completions on the declared basis, with equality to effective list size only for one retained value per completion (§8.4); no duplicate instance identity exists.

### 4.8 Placement (historical baseline; replacement pending)

PlacementSpec contains one stable AnchorId and its derivation, coordinate frame, ordered SegmentId list, each segment's start/width/boundary/owner set/branch condition, exactly-once execution policy, coverage/gap policy, and shared-bit mask policy.

The anchor must be established by a unique statically justified source or specified pre-read. A runtime scan for a plausible trailer is not a valid anchor rule.

Each active segment converts to an absolute half-open region. Load proves bounds and ownership. For every pair of simultaneously active segments, either regions are disjoint or an explicit shared-bit mask contract proves disjoint bit ownership. Inactive conditional segments do not reserve bytes unless the contract says they do.

Encode writes each owned bit exactly once; Decode reads each segment under the same active-branch and boundary contract. Semantic segment order is explicit and is not inferred from physical offset order. Child results are joined by FieldId and InstancePath, not list position alone.

Required theorems: anchor uniqueness, coordinate conversion correctness, pairwise ownership, exactly-once execution, Encode/Decode boundary correspondence, and preservation of unowned neighboring bits.

### 4.9 Nested message

Nested(MessageId, child) executes child under a subregion contained in the parent and under an extended lexical scope/InstancePath. The child cannot resolve sibling fields or escape to an unrelated parent. On return, parent scope and boundary are restored.

The nested value carries the declared MessageId. V1 rejects recursive declaration cycles. Any future explicitly approved recursive nesting requires finite input and a decreasing execution measure (for example remaining bounded bytes, explicit depth budget, or finite child count).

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

## 5. Source specifications and independent protocol requirements

`EncSpec` and `DecSpec` denote `sendWire` and `receiveWire` in §16.1, also written `SourceWireEnc` and `SourceWireDec`. They describe successful outcomes allowed by the declaration. Section 5.4 independently determines what the protocol requires.

### 5.1 Encode specification

EncSpec(P,S,C,X,B) holds iff:
1. X is well-typed for S and satisfies wire-level send-side value constraints;
2. required/forbidden field and oneof conditions required by the wire contract hold;
3. every scalar, enum, length, count and discriminator value is permitted;
4. B has source-defined field order, bit/byte interpretation, reserved bits and boundaries;
5. derived lengths/counts agree with encoded content;
6. B is permitted by the normative wire meaning of the source contract;
7. canonicalization rules are satisfied if the profile requires canonical output.

`EncSpec` may admit multiple encodings. A mandated canonical form is an independently specified `CanonEnc` restriction applied at both source and plan. Under implementation discretion, a concrete choice binds [execution under §16.3](#execution-adequacy) without narrowing the source relation.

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

The following are corollaries of [§16.3](#execution-adequacy) on source success domains. Fix D correctly loaded from S, matching internal facts and an authorized policy σ. Entry and requested choices travel with the input. Enoughσ denotes sufficient budget to reach the prescribed endpoint.

```text
WireValueAdmissible(P,S,C,X) ∧ Enoughσ(Encode,X,Q)
  ⇒ ∃ B,U. ExecEnc(P,D,C,Q,X,B,U) ∧ EncSpec(P,S,C,X,B)
WireAdmissible(P,S,C,B) ∧ Enoughσ(Decode,B,Q)
  ⇒ ∃ X,K,R,U. ExecDec(P,D,C,Q,B,X,K,R,U) ∧ DecSpec(P,S,C,B,X,K,R)
```

Completeness is not claimed outside the frozen supported Runtime Profile, well-formed plan, engine-derived execution environment, and resource domain.

<a id="independent-domains"></a>
### 5.4 Protocol and source input domains

**Proposed · 2026-12-30.** Let Γ fix the reviewed protocol edition, applicable references and decisions, role, entry, promised scope, interface and delegation boundaries. Γ denotes the protocol specification of [#35](../../verification/formal/reviews/PROOF-OUTLINE-2026-12-30.md). P here always denotes the Runtime Profile. Direction d ranges over Encode and Decode. Fix Γ before evaluating a candidate S. Both sides use the mathematical objects and units of §1 and derive their constraints independently.

| Direction | Protocol candidates UΓ(d) | Source candidates Uₛ(d) |
|---|---|---|
| Decode | All finite byte strings and regions submittable at this entry, including empty, truncated, unknown, overrun, duplicate and mandatory recovery cases | The same bytes and region. Expose a missing entry or branch as a gap or actual rejection. Never filter on parse success |
| Encode | Candidate structured values described by the protocol and interface, including required values, prohibited combinations and invalid requests with promised diagnostics. Retain absence, explicit zero, branch, order and requested choices | Requests expressible under S's types, presence and input contract, including submittable constraint violations. Check unrepresentable protocol values at the mapping boundary |
| Load (separate) | Separately classify valid, contradictory and unsupported sources by the language and interface contracts | A5 checks actual entry and diagnostics. Load success cannot select the send or receive obligations |

**Protocol (A0–A1).** Account for every part of UΓ(d) as a local obligation, another layer's responsibility, unspecified, justified exclusion or unresolved. Record scope, reasons and sources, including any interface rule filling a gap. Delegation retains local framing, handoff, errors and retention duties. Unresolved in-scope cases block the affected claim. Let IΓ(d) contain the inputs requiring local disposition, including mandatory rejection. Report the partition of UΓ alongside IΓ.

For each u ∈ IΓ(d), use independent guards Hᵢ(u) to identify effective rules. Resolve documented exceptions and precedence first. Intersect the remaining constraints to obtain the allowed observations AllowΓ(d,u). Require at least one effective rule and a nonempty intersection. An uncovered input is a gap. Required success excludes rejection. Required rejection constrains the stage and error. Local recovery constrains the effect of the bad value, siblings, endpoint and reporting. Keep all authorized alternatives. Include caller-controlled choices in the input and cover each choice.

Let EΓ(d,u) contain the rules effective after precedence, and Allowedᵢ(d,u) the observations allowed by rule i. Let JΓ(d) be the part of IΓ(d) preassigned by Γ to the source model. The designated entry must supply evidence for the rest.

```text
∀ d ∈ {Encode, Decode}, u ∈ IΓ(d):
    EΓ(d,u) ≠ ∅
    AllowΓ(d,u) = ⋂ { Allowedᵢ(d,u) | i ∈ EΓ(d,u) }
    AllowΓ(d,u) ≠ ∅
```

**Source (A2–A3).** For v ∈ Uₛ(d), derive Outₛ(d,v) from P, S and v by the language and encoding rules. Include all successes, local recoveries, rejections and explicit unsupported outcomes. Success uses §§5.1–5.2 and rejection uses §§6 and 16.5. C contains only internal facts derived by rule from this input. Never select a favorable C or filter results with Γ. Leave a missing derivation empty. The source, compiled artifacts, execution traces, samples and source-derived boundaries cannot determine IΓ, Hᵢ or AllowΓ. Independently justify shared computations against the clauses. Changing S under fixed Γ must leave all three invariant.

<a id="domain-coverage"></a>
### 5.5 Coverage across domains and outcome constraints

**Representation.** Fix an input relation M(d,u,v) and observation projection π. Write M(d,u) for all corresponding v. Decode preserves bytes, start, limit and units. Encode changes representation only. It cannot prebuild the wire for the Schema or collapse inputs requiring incompatible results. In reverse, account for every source request claimed as supported by a corresponding protocol input covering its meaning or an independently justified extension, invalid request or exclusion. Omitting a reachable extra behavior from M cannot exempt it from review.

Fix M from the interface and field correspondence before comparison. Prove fidelity and coverage of all contracted aliases. If one v represents multiple u, its results must satisfy their requirements simultaneously. M must preserve every choice exposed by the interface.

Let Vₛ(d) contain all requests the interface can submit to S for this scope, enumerated independently from the interface contract. Let Xₛ(d) contain independently classified requests outside this protocol claim with separate disposition evidence. Check that M ranges within Vₛ(d) and excludes Xₛ(d), then establish reverse coverage.

```text
∀ d ∈ {Encode, Decode}, v ∈ Vₛ(d) ∖ Xₛ(d):
    ∃ u ∈ JΓ(d). M(d,u,v)
```

**Observations.** Define π on every outcome. Preserve all bytes or justified equivalences, values and presence, branches, order, multiplicity, exact endpoint K and unit, retained R, recovery, first error stage and offset, and failure atomicity required by Γ. Erase only justified representation differences. Never decode again, invent fields or discard errors after comparison. For invalid requests that the interface must reject before reaching the source model, separately require the responsible entry to prove rejection without publication. This exception cannot excuse an unrepresentable required value.

**Conformance (A4).** For each direction and input assigned to the source model, π[T] denotes the pointwise image of T. Check representation fidelity, reverse coverage above and the conditions below jointly for the same S and prebound M and π. A4 checks responsibility boundaries and interface premises. A8 separately verifies actual entry behavior. A4 assumes no successful loading or delivery.

```text
∀ d ∈ {Encode, Decode}, u ∈ JΓ(d):
    M(d,u) ≠ ∅
    ∀ v ∈ M(d,u):
        Outₛ(d,v) ≠ ∅
        π[Outₛ(d,v)] ⊆ AllowΓ(d,u)
```

Γ fixes the assignment in advance. Record local conclusions separately. Delivered conformance also requires verification of actual entries. If success is the only allowed disposition, nonemptiness and inclusion force success. The same argument forces prescribed rejection. Where two equivalent encodings are permitted without a caller choice, one suffices. Sections 16.3 and 16.4 govern execution and compilation respectively.

**Budget.** First check logical send and receive behavior above. Separately compare usage-bearing observations for each contracted one-call budget Q under predeclared charging, precharge and §6.3 precedence. Sufficient budgets must preserve logical disposition. Show the required bound is attainable or report the unmet support promise. With insufficient budget check the first failure point, usage to failure, termination and no partial publication. Neither infer sufficiency from success nor remove inputs from IΓ using a resource limit.

**Admissibility corollary.** Fix one direction and restrict to inputs assigned to the source model. MustOKΓ contains inputs allowing only success. MayOKΓ contains those allowing at least one success. SomeOKₛ contains protocol inputs with a success for some corresponding representation. AllOKₛ requires at least one representation, at least one result per representation and only successes for all of them. Replacing success by rejection of a specified class gives the analogous law.

```text
MustOKΓ ⊆ AllOKₛ ⊆ SomeOKₛ ⊆ MayOKΓ
```

The left inclusion follows from representation, nonemptiness and exclusion of failure for required successes. The right follows from authorization of every success. The middle uses nonemptiness. The endpoints coincide only when the protocol settles success versus failure for every input. Even equal sets can hide a wrong value or lost sibling, which still violates §5.5.

#### What the A4 predicates quantify over

Fix Γ, the interface and the representation convention before choosing S. For each direction partition IΓ by responsibility into JΓ and the named other entry domains Bᵣ. Record a disposition and evidence obligation for every excluded source request in Xₛ and every Bᵣ request. The interface inventory supplies the complete alias relation Alias, including requested choices, and the required observation coordinates F. Write in and out for independent readings of those coordinates on the two sides, modulo only the approved equivalences above. Include all §6 exits and, for budgeted observations, §7 usage.

```text
MapOK(S,Γ,M,π) ≡ ∀ d.
    IΓ(d) = JΓ(d) ⊎ ⨆ᵣ Bᵣ(d)
  ∧ Xₛ(d) ⊆ Vₛ(d) ⊆ Uₛ(d)
  ∧ (∀ z ∈ Xₛ(d) ∪ ⋃ᵣ Bᵣ(d). z ∈ dom(disposition_d))
  ∧ AliasOK(d) ∧ M_d = Alias_d ⊆ JΓ(d) × (Vₛ(d) ∖ Xₛ(d))
  ∧ (∀ (u,v) ∈ M_d. inΓ(d,u) = inₛ(d,v))
  ∧ (∀ o ∈ Exitsₛ(d). ∃! y. π_d(o) = y
       ∧ ∀ f ∈ F(d). outΓ(f,y) = outₛ(f,o))
Reverse(S,Γ,M) ≡ ∀ d. Vₛ(d) ∖ Xₛ(d) ⊆ range(M_d)
Conforms(S,Γ,M,π,d,u) ≡ M(d,u) ≠ ∅ ∧
  ∀ v ∈ M(d,u). Outₛ(d,v) ≠ ∅ ∧ π_d[Outₛ(d,v)] ⊆ AllowΓ(d,u)
```

**Alias and exit scope · A4-COMMON-001.** Before evaluating M, derive RepΓ(d,u,v) from the independently reviewed interface clauses for field identity, units, presence, exposed choices and all allowed spellings. For Decode require the same bytes, start and bound. For Encode require the same typed request before wire construction. Preserve evidence of the inventory and its exclusions.

```text
AliasOK(d) ≡ ∀ u ∈ JΓ(d), v ∈ Vₛ(d).
  ((u,v) ∈ Alias_d ⇔ RepΓ(d,u,v))
Exitsₛ(d) = ⋃ { Outₛ(d,v) | (u,v) ∈ M_d }
```

Prove both directions of AliasOK. Equality of M and a list cannot certify the list. Exitsₛ includes every logical exit of every mapped representation, including errors. For each service check extend the projection to all tagged budgeted observations in Obsₛ for those calls, preserving usage, denial and rollback. An exit reached only from Xₛ or an early rejection in Bᵣ stays with its designated entry. A shared exit remains in scope when reachable from M. Tag entry types and mark inapplicable coordinates absent. A8 checks the actual interface.

<a id="budget-traces"></a>
#### How much does a call need?

Suppose two reads cost 2 and 3 units. A budget of 4 pays for the first read. The second stops before reading. The caller sees a denial at the second position, 2 units used and no published value. If the first read already determined a terminal error, there is no second charge.

**Two independent derivations.** Fix S, Γ, M, π, cost version κ, a causal policy σ and a delegate environment e with fixed responses. For a required call c = (d,u,v), start §8.4 at the root for (d,v). Runsₛ(q,c) denotes all maximal §4 source derivations at these bindings. With q = ∞ record each precharge without enforcing a limit. With q = Q enforce §§6–7 before the action. The input extent is unchanged. The trace includes the ordered events, positions, pre/post states and effects through the first terminal exit.

```text
Rₛ = { (d,u,v) | u ∈ JΓ(d), (u,v) ∈ M_d }
Total(q,c) ≡ Runsₛ(q,c) ≠ ∅ ∧
  (∀ ρ ∈ Runsₛ(q,c). Finite(ρ) ∧ Terminal(ρ))
Tr(c) = { trace(ρ) | ρ ∈ Runsₛ(∞,c), Finite(ρ), Terminal(ρ) }
Obsₛ(σ,e,c,Q) = { obs(ρ) | ρ ∈ Runsₛ(Q,c), Finite(ρ), Terminal(ρ) }
```

Terminal means a specified success or terminal failure, including denial in budgeted mode. A recovered error continues the run. A stuck state is never terminal. Total checks even paths absent from the two sets. obs is the §4.1 exit including §6 diagnostics, §7 usage and publication, before π. Compute Obsₛ without invoking Cut.

**Prefix requirement.** Number the events of t from 1 through f, including an explicit terminal marker even for an immediate rejection. Number 0 denotes entry with zero usage. Charge any required initial allocation as an event. Before event i, U is cumulative spending, L is live occupancy (including depth), and H is high water. The §7 schedule κ specifies the incremental precharge a and additional concurrent peak p, including outstanding reservations exactly once. A noncharging marker adds zero. Fold actual debits and releases in order to obtain the next state. A release cannot reduce paid work or a high-water mark.

```text
final(t) = f = length(t)
Need(t,0) = 0
req(t,i) = (Uᵢ₋₁ + aᵢ, max(Hᵢ₋₁, Lᵢ₋₁ + pᵢ))
Need(t,i) = max(Need(t,i−1), req(t,i))             (1 ≤ i ≤ f)
J(t,Q) = { i ∈ 1..f | Need(t,i) ≰ Q }
full(t) = (exit(t,f), usage(t,f), publication(t,f))
denied(t,j,Q) = (ResourceExhausted(site(t,j),dim(t,j,Q)), usage(t,j−1), ∅)
Cut(t,Q) = full(t)                 if J(t,Q) = ∅
         = denied(t,min J(t,Q),Q)    otherwise
```

All comparisons and maxima are componentwise in the units of §7. Here denied is evaluated at the displayed Q. site is the stage, path and offset before j. dim is the first component with req(t,j) above Q in the fixed diagnostic order. usage(t,i) is (Uᵢ,Hᵢ). exit includes all §5.5 observations and diagnostics. publication is the committed result, empty on failure. Denial unwinds the call to its entry frame under §6.3 without executing j. Account for any rollback work in advance or prove it requires no further debit. An undefined cost, priority or rollback rule leaves the obligation open.

```text
Enoughσ,e(c,Q) ≡ Total(∞,c) ∧ Tr(c) ≠ ∅
  ∧ (∀ t ∈ Tr(c). Need(t,final(t)) ≤ Q)
Budget(S,Γ,σ,e,c,Q) ≡ Total(∞,c) ∧ Total(Q,c) ∧ Tr(c) ≠ ∅
  ∧ Obsₛ(σ,e,c,Q) = { Cut(t,Q) | t ∈ Tr(c) }
  ∧ (∀ o ∈ Obsₛ(σ,e,c,Q). UsageOK(usage(o),Q) ∧ FrameOK(o)
       ∧ (∃! y. π_d(o) = y ∧ ∀ f ∈ F(d). outΓ(f,y) = outₛ(f,o)))
```

**Prefix argument to discharge.** Relate initial states, then induct on the common paid prefix. The same history enables the same choices and precharge under σ, e and κ. An affordable event preserves the relation and updates usage by §7.2. Otherwise both sides must stop at the same first unpaid event. In the reverse direction extend each paid prefix along the logical rules, including recovery, to a terminal trace. Prove prefix extension and termination independently. A strategy using a future response or switching on remaining funds breaks the premise. The plan correspondence is a separate obligation in [§16.3](#execution-adequacy).

#### Who shares the same configuration?

Record T before checking any outcomes. Σ lists realizable policies, E the admissible response environments and B the supported configurations. Each Q supplies the applicable vector for the call kind. A is the independently advertised set of sufficient call/configuration pairs. Include every covered alias. A promise stated as a threshold contributes every supported pair meeting it. A can be empty only when no such guarantee is made. A missing advertised configuration fails the domain check.

```text
T = (Σ, E, B, κ, mode, A)
Policies(T) = Σ       Envs(T) = E
mode ∈ { call, pair, policy, global }
single(T) ≡ mode ≠ call
promised(T,c,Q) ≡ (c,Q) ∈ A
Reach(σ,e,R,B) ≡ R ≠ ∅ ∧ B ≠ ∅ ∧ (∀ c ∈ R. ∃ Q ∈ B. Enoughσ,e(c,Q))
Uniform(σ,e,R,B) ≡ Reach(σ,e,R,B) ∧ (∃ Q ∈ B. ∀ c ∈ R. Enoughσ,e(c,Q))
Service(S,Γ,T) ≡ Σ ≠ ∅ ∧ E ≠ ∅ ∧ Rₛ ≠ ∅ ∧ B ≠ ∅ ∧ A ⊆ Rₛ × B
  ∧ (∀ σ ∈ Σ, e ∈ E.
       Reach(σ,e,Rₛ,B) ∧ (single(T) ⇒ Uniform(σ,e,Rₛ,B))
       ∧ (∀ c ∈ Rₛ, Q ∈ B. Budget(S,Γ,σ,e,c,Q)
           ∧ (promised(T,c,Q) ⇒ Enoughσ,e(c,Q))))
  ∧ (mode = policy ⇒ (∀ σ ∈ Σ. ∃ Q ∈ B. ∀ e ∈ E, c ∈ Rₛ. Enoughσ,e(c,Q)))
  ∧ (mode = global ⇒ (∃ Q ∈ B. ∀ σ ∈ Σ, e ∈ E, c ∈ Rₛ. Enoughσ,e(c,Q)))
```

In call mode a budget may vary by call. In pair mode it must work for all calls at one fixed (σ,e). In policy mode it also spans all environments for that policy. In global mode even the policy cannot change the configuration. These are alternatives for specifying a guarantee. Choose the mode from the external contract. If unknown, leave the guarantee open.

A4-COMMON-010 checks the declared source envelope. A7-COMMON-011 repeats the budget and sharing checks on each platform with actual RequiredCalls, including Load and mandatory rejection, and PlatformBudgets. Preserve the same mode, cost version and advertised guarantees. Never pool platforms.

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

A, R and U below belong to the source and engine contracts. They cannot define the protocol inputs of §5.4. Define them separately in each direction.
- A(d,u): inputs that must succeed;
- R(d,u): inputs that must reject;
- U(d,u): inputs outside Runtime support or whose wire-required facts cannot be derived from the Schema/current input. Such wire interpretations are explicitly rejected by Load/Decode/Encode; they are not repaired with caller-supplied Context. SEMANTIC_ONLY applicability metadata is not a missing wire fact and does not by itself make an input unsupported.

A and R are disjoint. U is not silently accepted. The contract states whether U is mandatory rejection or outside the theorem's quantified scope; public API should normally reject unsupported required semantics.

For classified source inputs under §16.5, A is the corresponding success domain and R comes from mandatory rejection. Here d is the direction and u the complete input in that direction. R denotes logical rejection, distinct by position from retained Decode information. Apply [§16.3](#execution-adequacy) for sufficient budgets. A denied precharge before the first fault triggers exhaustion under §6.3.

```text
∀ d,u,Q. A(d,u) ∧ Enoughσ(d,u,Q) ⇒ Success
∀ d,u,Q. R(d,u) ⇒ ¬Success
∀ d,u,Q. R(d,u) ∧ Enoughσ(d,u,Q) ⇒ Failure(requiredClass,requiredStage)
```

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

Fix a Profile P, any finite well-formed D, legitimately derived C and a realizable authorized policy. For every classified input and supported budget prove [§16.3](#execution-adequacy). Soundness, safety, termination, resource bounds and frame invariants hold throughout. Only completion at success or prescribed rejection carries the respective budget sufficiency premise.

Prove by structural induction over D, using local constructor theorems and composition lemmas. Repeat and Delegate add explicit well-founded/interface premises.

This is the no-per-message theorem. It quantifies over arbitrary finite plans in the supported language, not a list of known message names.

<a id="constructor-lift"></a>
### 8.4 Source composition / parameterized contract

**Proposed.** For either direction fix the interpreted occurrence n, its lexical environment and parent continuation k. A state a carries the §4.1 components relevant to the direction, with source bindings in place of D before lowering. Include instance path, physical position, pending effects, diagnostics and §7 accounting. A trace records ordered decisions, effects and attempted charges, including denial. The logical relation omits budget truncation. For each Q use the same charging rules up to the first denial.

Let Pre be the declared entry invariant. Let Runs contain all maximal derivations of §4 under the declared environment, including delegated responses. Post checks the matching exit clause, §8.2 frame, resource prefix, and either a continuation-ready state or a terminal failure under §6. A stuck derivation has no valid exit. The contract is a property to prove. It adds no outcome to §5.

```text
C(n,k) ≡ ∀ a. Pre(n,k,a) ⇒
  Runs(n,a) ≠ ∅ ∧ ∀ ρ ∈ Runs(n,a). Finite(ρ) ∧ Post(n,k,a,ρ)
```

For each parent rule require exhaustive guards, frame-compatible entry to every invoked child, transfer from **every** child exit to its rule successor or terminal clause, and well-founded internal steps. Require construction of a derivation for each declared alternative under its own guard and comparison back to the same rule. Inactive paths have no child effects. A failed child never commits. Only a distinct authorized enclosing action may recover. Administrative steps cannot choose an outcome by consulting a future value.

#### The induction step · A3-COMMON-001

Suppose a field returns at bit 11. Starting the next field at bit 8 can satisfy both field contracts in isolation. The parent has to pass **that exit**, including its offset and charges, to the next field.

Fix direction, bindings, delegate assumptions and mode (logical or a given budget). A configuration c = (n,k,a) carries the rule phase, continuation stack and state. Write Entry(c) for Pre(n,k,a), Runs(c) for the runs above with k explicit and Post(c,ρ) for their exit test. C₀(c) is the consequent in C for this state. Decompose §4 at one control transfer. An action either ends with a finite trace t or emits a finite prefix p and goes to b. A call pushes its return point. Return, iteration, local steps, propagation and recovery are transfers too. Pending checks travel in k.

Let Act(c) enumerate the enabled rule instances, including every response and alternative. First(c) independently unfolds the first step of the operational relation, retaining action labels. A stuck state has no step. Link(c,p,b) checks the exact state update, §8.2 frame and §7 charge prefix. On failure it checks rollback before any authorized recovery. The operator · joins traces, translating offsets and peak baselines.

```text
Calls(c) = { (p,b) | next(p,b) ∈ Act(c) }
Local(c) ≡ Act(c) = First(c) ≠ ∅
  ∧ (∀ end(t) ∈ Act(c). Post(c,t))
  ∧ (∀ (p,b) ∈ Calls(c). Entry(b) ∧ Link(c,p,b)
       ∧ ∀ ρ. Post(b,ρ) ⇒ Post(c,p·ρ))
Rank(c) ≡ ∀ (p,b) ∈ Calls(c). μ(b) ≺ μ(c)
C₀(c) ≡ Runs(c) ≠ ∅ ∧ ∀ ρ ∈ Runs(c). Finite(ρ) ∧ Post(c,ρ)
```

Equality of steps includes both directions of trace construction. Every end or next followed by any maximal suffix is a run, and every maximal run factors this way. Check this by unfolding the corresponding §4 rule, including failure. An unlisted branch, a guessed future value or a transfer without a rule invalidates Local.

Choose **one** well-founded order and μ for the entire machine. For example, give pending tasks well-founded ranks and order their finite multiset by replacing one rank with finitely many strictly smaller ranks. A sequence must account for its suffix before calling the first child. A loop task can use a lexicographic rank (static nesting level, remaining count or bounded extent, phase). Both the body and the next iteration must be smaller than the task they replace. Charge return work to an explicit pending task. Check each transition, including a zero-width step or a failed recovery. A reset to a larger phase requires a decrease earlier in the tuple. If this ranking fails, exhibit another one or leave Rank open.

**Conditional lifting lemma.** If every entry satisfies Local and Rank, every entry satisfies C₀. Induct on μ. There is a first action. An end has the required postcondition. For each transfer, Entry and strict decrease give a nonempty set of finite, valid suffixes by induction. Prefixing constructs a run for every enabled choice. Conversely, factor any maximal run at its first action. Its suffix is finite by the same induction and Link and the postcondition implication give the parent exit. Quantify over a to recover C(n,k). This argument still requires a Local and Rank proof for each constructor.

#### Root correspondence · A4-COMMON-011

For every mapped (d,v), including malformed requests, construct the initial configuration c₀ and prove Entry(c₀). Let obs extract the full exit, before protocol projection. Use the logical mode first.

```text
{ obs(ρ) | ρ ∈ Runs(c₀) } = Outₛ(d,v)
```

Prove ⊆ by inverting the first rule of each finite run and applying the matching §5 or §6 clause to its subderivations. Prove ⊇ by induction on the independent source derivation, exhibiting the enabled action and joining its premises in order, including all recovery and rejection cases. Repeat with precharge events for each Q against the cut relation in §5.5, fixing the same policy on both sides when applicable. C alone cannot justify the reverse inclusion. A missing case leaves this bridge open.

<a id="effective-occurrence"></a>
#### Occurrences and recovery

At each repeated use distinguish the ordered wire evidence W, complete structural parses and effective values X. Bind aliases and rank by the declared identity, scope and counting basis. A bounded ignored occurrence may advance physical position without producing a value. Preserve its specified observations in R. Publish only facts authorized by the disposition. A duplicate cannot silently replace a prior value. Unknown, unsupported, malformed and absent cases require separate rules. K records the exact endpoint in the declared unit. R does not supply missing application input.

An enclosing recovery rule requires independently established bounds within an available parent, a matching use, error and priority, and permission to resume. Roll back provisional writes, facts and values. Preserve prior siblings, required evidence, paid work and peaks. Resume at the certified endpoint with the original input and remaining budget. A short child inside a complete region differs from a truncated parent. Never borrow from a sibling, treat exhaustion as an ignored item, or infer a boundary from successful reparsing. Without these premises propagate the failure to the next authorized handler or root. Recovery itself can fail.

A readable rendering may label effective values and retained observations separately. It cannot create facts or imply byte replay. Re-encoding uses the admitted transmit value and requested choices. A byte identity requires a separate lossless or canonical-domain theorem. No particular recovery policy, rendering API or new input mode is selected here.

## 9. T0–T8 theorem statements and dependency order

### T0 — Source-to-plan preservation

T0-Sound and T0-Complete use the results in §2.5 and stepwise equivalence in §16.4. Route the historical T0-Reject claim to T1 and retain its name for traceability.

Dependencies: source model, typed custom options, descriptor extraction bridge, PlanWF, MeaningSource, MeaningPlan.

### T1 — Well-formedness and support

Prove exclusive and exhaustive input classification. Check required options and support. Reject detectable invalid inputs under §§2.5–2.6 without partial publication. T0 checks plan well-formedness and metadata preservation on success.

Dependencies include independent language admission rules, artifact interpretation and well-formedness criteria for scope, references and conditions.

### T2 — Primitive operations

Prove bounded Octet operations, coordinate conversions, bit/byte order, checked read/write, exact cursor movement, overflow safety, and neighboring-bit preservation.

Dependencies: §1 domains and Primitive.

### T3 — Layout composition

Prove preservation of local semantics, frames, ownership and progress for Sequence, Choice, BoundedRegion, Placement, Nested, Repeat and delegation boundaries.

Dependencies: T2, T4, constructor local theorems, region algebra, progress measure.

### T4 — Rule semantics

Prove deterministic typed condition evaluation, availability and scope, direction-specific presence, length/count derivation, reference resolution and fail-closed unknown handling.

Dependencies include typed values, abstract fact availability and expression semantics. T1 checks static premises at instantiation. Prove runtime availability separately.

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

Fix the Rust revision, configuration and policy. For Load establish admission, rejection and publication. For Encode/Decode prove every concrete path refines §16.3 under that policy, including errors, budgets, safety and termination.

Dependencies follow the claim. Use T0 and T1 for loading, adding T5 for reception and T6 for sending. Bind representation relations, verification method and trusted base throughout. Add T7 only for a claimed round trip.

### Dependencies

| Use | Prerequisite |
|---|---|
| A3 · Abstract composition | T2 and the abstract rules of T4 can proceed in parallel. T3 uses both. Induct over the structure interpreted at A2, listing premises explicitly |
| A4 · Instance check | Verify composition premises and independent requirements for one source declaration. No actual Load, Plan or Rust success is assumed |
| A5–A6 · Loading and preservation | T1 checks admission against independent static rules. Under these premises T0 preserves A3 meaning. Refine the checker implementation separately |
| A7 · Execution | T5 and T6 connect source, plan and execution in their own direction. T8 checks concrete paths. Derive T7 only from compatible results in both directions |

A3 abstract results use declared premises only. T1 establishes them for an actual extraction and cannot define them retrospectively. Abstract model evidence alone gives no Rust proof credit.

## 10. No-per-message proof rule and conformance workflow

For a new message M that uses only already-proved constructors:
1. pin normative clauses, edition and the independent inputs and dispositions of §5.4,
2. add its DescriptorSet/custom-option instance and provenance;
3. run SourceWF/ProfileOK checks and separately check both directions of representation and all outcomes under §5.5,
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
- [ ] Mutating S preserves protocol inputs, guards and expected observations. Evidence covers forward and reverse checks, rejection and recovery in §5.5.
- [ ] Load soundness, completeness, and rejection are separate and non-vacuous.
- [ ] Actual DescriptorSet extraction and custom-option preservation are in the proof chain.
- [ ] CoreSyntax is minimal, finite, typed, and constructor semantics are complete.
- [ ] Every constructor has Encode, Decode, cursor/region, failure, resource, progress, and composition rules.
- [ ] Encode and Decode specifications are independent over explicit admissible domains.
- [ ] Required success and rejection are disjoint. Each applicable class has a witness and each empty class has independent unreachability evidence.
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

Distinguish the protocol requirements of §5.4, source meaning, plan meaning and execution. Check conformance and compilation preservation separately.

### 16.1 Source denotation

Define MeaningSource(P,S) as a semantic record:

    MeaningSource(P,S) = {
      sendWire : C × X × B → Prop,
      receiveWire : C × B × X × K × R → Prop,
      semanticMetadata : TypedSemanticOnlyMetadata(S),
      rejectLoad : S × LoadErrorClass → Prop,
      rejectWireSend : C × X × EncodeErrorClass → Prop,
      rejectWireReceive : C × B × DecodeErrorClass → Prop,
      resourceBound : C × InputShape × ResourceBound → Prop
    }

ResourceBound is a tuple of upper limits in the accounting dimensions in §7.1. It records units and whether each component is cumulative, peak, or an input/output extent. A bound is meaningful only together with its unit and accounting mode.

The fields are relations, not executable callbacks. They are derived from S under P and its typed options. The notation C × X × B → Prop is a relation signature, not a total function returning a Boolean computed by the implementation.

### 16.2 Plan denotation

Define PlanEnc(P,D,C,X,B), PlanDec(P,D,C,B,X,K,R), PlanReject(P,D,C,input,error), and PlanResource(P,D,C,input,usage) by structural denotation of the normalized constructors in §3–§4.

MeaningPlan(P,D) contains the wire send/receive, load/send/receive rejection, and resource relations, plus the preserved typed semantic-only metadata. Its execution relations are defined recursively over the finite wire-plan syntax and wire-executable condition semantics. Semantic-only metadata is preserved by a separate lossless mapping; it is not converted into an executable plan node. MeaningPlan is not defined by invoking the Rust interpreter, Go implementation, or the operational Exec relations.

This is a crucial separation:
- AllowΓ states what the protocol and interface permit.
- MeaningSource states what the source permits.
- MeaningPlan states what the normalized generic language means.
- ExecEnc/ExecDec state how the abstract interpreter executes that plan.
- RustRun states what the concrete Rust program does.

<a id="execution-adequacy"></a>
### 16.3 Per-input completeness and deterministic execution

**Proposed · 2026-12-30.** Apply [the per-input principle from #28](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#execution-adequacy) with the A6 and A7 distinction in [#35](../../verification/formal/reviews/PROOF-OUTLINE-2026-12-30.md). The previous formulas required an execution for each PlanEnc or PlanDec result. If one input allows A and B while execution always produces A, the former obligation for B fails with ample budget. V1 checks each call.

**Fixed parameters.** Fix P, a well-formed D, bindings and cost version. Direction d is Encode or Decode. Input u includes the agreed entry, value or bounded wire, caller-controlled choices and their presence. Use only legitimately derived C. Prove the claims for each conforming delegate environment under matching interaction assumptions and responses. With variable external responses, uniqueness is conditional on fixed responses. No future response may be anticipated and callers supply no Context.

**Choice authority.** Let Perm(d,u) contain B allowed by PlanEnc or (X,K,R) allowed by PlanDec. Successful recovery must respect required siblings, endpoint and reporting. Preserve these distinctions across layers.

| Case | Constraint |
|---|---|
| Caller can specify branch or encoding | Include the choice in u. Cover absence, explicit values and illegal combinations separately. A request for B permits only results honoring it |
| Contract requires one canonical form | Apply CanonEnc at source under §5.1. A6 preserves the restriction |
| Contract grants implementation discretion | Fix a lawful policy σ in advance across inputs. One authorized encoding can suffice. A6 still preserves every permitted result |
| Decode has conflicting interpretations | Use wire evidence and declared discriminators under §16.5. Reject residual ambiguity as specified. σ cannot guess a branch |

**Execution relation.** σ is a versioned deterministic decision rule using only facts available at the decision. It must be defined and realizable over the promised domain. The implementation may choose the policy within any contractual constraints. Fix it before quantifying over inputs. Never choose a policy after seeing a test result. Selection belongs semantically to A7. Precomputation during compilation requires proof of §16.4.

Derive Runσ(d,u,Q,o) from §4 transitions and §§6–7 charging and failure rules. The terminal observation o includes result, error, consumption, retention, usage and publication effects. ExecEnc and ExecDec are its successful projections. Never define execution by picking an answer directly from Perm. Success(o,y) denotes success with result y. FrameOK covers boundaries, ownership and failure atomicity. RequiredFailure checks the prescribed first error, stage, path, offset and rollback. A and R are the logical required-success and required-rejection classes of §6.2. Enoughσ is defined below.

```text
∀ d,u,Q. ∃! o. Runσ(d,u,Q,o)
∀ d,u,Q,o. Runσ(d,u,Q,o) ⇒ UsageOK(usage(o),Q) ∧ FrameOK(o)
∀ d,u,Q,o,y. Runσ(d,u,Q,o) ∧ Success(o,y) ⇒ y ∈ Perm(d,u)
∀ d,u,Q. A(d,u) ∧ Enoughσ(d,u,Q)
           ⇒ ∃ o,y. Runσ(d,u,Q,o) ∧ Success(o,y) ∧ y ∈ Perm(d,u)
∀ d,u,Q,o. R(d,u) ∧ Runσ(d,u,Q,o) ⇒ ¬∃ y. Success(o,y)
∀ d,u,Q,o. R(d,u) ∧ Enoughσ(d,u,Q) ∧ Runσ(d,u,Q,o)
             ⇒ RequiredFailure(d,u,o)
```

Also prove stepwise policy compliance. Let h be a reachable abstract history and Enabled(h) its allowed actions. At each policy decision require σ(h) to belong to Enabled(h) and every execution to take that action. Each decision must retain a compliant continuation. Final membership in Perm alone does not exclude policy drift.

Quantify over classified calls and all supported budgets. Handle declared unsupported calls under §6.2. A unique terminal observation can coexist with divergence. Separately prove termination of every maximal execution under §7.4. Promised stability across calls requires isolation and policy consistency. A future interpreter claiming to enumerate every alternative needs separate reachability and cost proofs per result.

**Budget and first error.** Derive a logical schedule independently through successful commit or the required first terminal fault f. Authorized recovery continues charging. Needσ(d,u,i) is the componentwise maximum required to admit every prefix through event i, including reservations, peaks and checks. Fix the input extent. Use §7 units. Budget only truncates this schedule at precharge. Neither observed execution nor a cheaper alternative defines sufficiency.

```text
Enoughσ(d,u,Q) ⇔ Needσ(d,u,f) ≤ Q
j = min { i ≤ f | Needσ(d,u,i) ≰ Q }
```

If the set is nonempty, return ResourceExhausted precisely at j. Report the first deficient dimension in the specified order and its site. Retain prior charges, skip the denied action and publish no partial result. Otherwise reach f. A determined rejection precedes any later action. Apply the same principle to Load admission, rejection and publication using the separate loading schedule.

<a id="schedule-bridge"></a>
#### From a source trace to a plan execution · obligation

Here the request argument of Runσ is the plan input w bound to source representation v, not the protocol request u in c = (d,u,v). Use the [§5.5 prefix calculation](#budget-traces) on the plan’s own unbounded schedule τ at fixed D, σ, e and κ. Its terminal index f is final(τ). The precharge history includes the check for the terminal fault when it costs work. No event follows that fault.

```text
Needσ(d,w,i) := Need(τ,i)
PlanObs(d,w,Q) := { project(o) | Runσ(d,w,Q,o) }
PlanObs(d,w,Q) = Obsₛ(σ,e,c,Q) = { Cut(t,Q) | t ∈ Tr(c) }
Enoughσ(d,w,Q) ⇔ Enoughσ,e(c,Q)
```

Only the first two lines are definitions. project uses the fixed §16.4 representation correspondence, retaining errors, usage and commitment. The last two lines require the same S bound by A5, the A4 root and budget obligations, A6 simulation in both directions and §16.3 execution adequacy. Compare each plan schedule with its matched source trace and conversely. When schedules are not unique use Needσ per schedule and require sufficiency on all of them.

At entry the requirements agree. At each matched observable precharge, §16.4 must preserve both the prefix requirement and the paid usage, including baseline translations for nested peaks. Induction gives equal Need at matched prefixes and at the final markers. Silent steps require proof that no budget can distinguish them. Thus either both sides reach the same exit or the first denial agrees in position, usage and rollback. Match by checkpoint, not raw instruction number. A cheaper unmatched alternative or a change of policy cannot supply the witness. Load uses its own schedule under §2.5.

**Nonvacuous budgets.** RequiredCalls includes promised loading, sending, reception and mandatory rejection. d(u) includes the operation kind. PlatformBudgets denotes supported platform budget configurations. Require nonempty sets as in §5.5. The first law applies per call. The second is the pair condition. For policy or global mode also apply the stronger §5.5 quantifiers. Fix policy and delegation assumptions for both. Every sufficient budget must meet the obligation.

```text
∀ u ∈ RequiredCalls. ∃ Q ∈ PlatformBudgets. Enoughσ(d(u),u,Q)
∃ Q ∈ PlatformBudgets. ∀ u ∈ RequiredCalls. Enoughσ(d(u),u,Q)
```

Suppose two legal outputs cost 2 and 4 units. Under a policy selecting the second, budget 3 exhausts. If the interface promises completion at 3, the policy fails. Shrinking the domain cannot repair the claim. Future selection based on remaining budget requires independent choice, cost and feasibility rules with corresponding budget proofs.

**Rust refinement.** For a fixed revision, configuration, policy and representation mapping, every concrete path must terminate safely and project to the Runσ observation for the same input and budget. Internal steps may differ. Never reselect σ per comparison. Rust returning legal B under a policy fixed to A violates that refinement. Switching to B requires rebinding the policy and verifying the affected promises.

<a id="compilation-equivalence"></a>
### 16.4 Observational equivalence of compilation

**A6 comparison.** Check source model to IR, IR to Plan and each optimization separately for the same version, supported entry, direction, requested choice and input bounds. Align values, field identities, coordinates and reachable internal facts through independently verified representation maps. The same letters below denote corresponding objects. Compare full relations for all related C. An extra branch or missing result on either side breaks equivalence.

```text
∀ C,X,B.     SourceWireEnc(P,S,C,X,B)     ⇔ PlanEnc(P,D,C,X,B)
∀ C,B,X,K,R. SourceWireDec(P,S,C,B,X,K,R) ⇔ PlanDec(P,D,C,B,X,K,R)
```

These are the success components after composing the steps. Each step also requires the following checks.

- **Choice and recovery.** Preserve requestable inputs, defaults, canonical forms and the permitted policy space. If the source allows {A,B}, a plan allowing only {A} fails even when current execution never produces B. Sharing nodes or precomputing a fixed policy requires an independent account of why the plan still denotes the original relation. Preserve the ignored region, subsequent behavior, exact endpoint and reporting on recovery.
- **Rejections and checks.** Preserve rejection domains, effects of mandatory checks, first error class, stage, path, position and publication boundary both ways. Compare abstract errors through fixed class maps. Removing a check instruction requires preservation of every observable effect of that check.
- **Metadata.** Preserve identity, expression, scope, presence relation and normative reference for each SEMANTIC_ONLY rule and binding. The base Codec does not execute procedure conditions.
- **Resources.** For the same cost version and each supported budget, fix the same authorized policy and delegate assumptions. Compare §16.3 logical observations including completion or first denied charge, charged prefix and rollback. Bound refinement applies only to explicitly unobservable physical costs that cannot alter those behaviors. Check actual usage ≤ PlanUsageBound ≤ DeclaredProfileLimit per dimension with fixed units and aggregation. A bound alone cannot establish equivalence for every budget.

Restrict comparison to one policy only if the source contract prescribes it. For multiple authorized policies, compare both sides under each matching policy. Coincidentally identical bytes cannot establish relational equivalence. A concrete Rust build need only meet §16.3 for its bound, authorized policy.

### 16.5 Source admissibility and rejection domains

The following predicates are existential projections of source success only. A source theorem can hold despite a missing mandatory protocol branch. Check protocol coverage separately under [§5.5](#domain-coverage).

    WireValueAdmissible(P,S,C,X) := ∃B. SourceWireEnc(P,S,C,X,B)
    WireAdmissible(P,S,C,B) := ∃X,K,R. SourceWireDec(P,S,C,B,X,K,R)

Define MustRejectEnc(P,S,C,X,e) and MustRejectDec(P,S,C,B,e) independently for inputs the source contract requires rejecting with class e or a permitted refinement. Lack of a success derivation supplies no rejection evidence.

Required consistency laws:

    WireValueAdmissible(P,S,C,X) → ¬∃e. MustRejectEnc(P,S,C,X,e)
    WireAdmissible(P,S,C,B) → ¬∃e. MustRejectDec(P,S,C,B,e)

If the normative protocol intentionally permits overlapping interpretations, the source contract must define a deterministic wire-derived discriminator or an explicit protocol adapter rule that makes the domains disjoint. V1 does not resolve wire ambiguity using caller-supplied context or selectors. If the input cannot determine a unique interpretation under the declared encoding rules, Decode rejects it as ambiguous; the implementation must not guess.

For every input outside both the admissible and must-reject domains, the profile must explicitly classify it as unsupported, unspecified, or outside the theorem scope. It cannot be silently treated as admissible. Source classification cannot change Γ. A required protocol case remains a conformance gap.

### 16.6 Full proof chain

The [proof plan](../../verification/formal/formal-verification.md#assurance-layers) tracks two relations separately.

1. **A0–A4.** Derive Γ from clauses and source meaning from declarations. Establish protocol conformance by §5.5.
2. **A5–A8.** For that same declaration, check actual loading and admission, §16.4 equivalence from source through IR to Plan, abstract execution and Rust refinement, Python interface and delivered artifacts. Faithful compilation can preserve a wrong declaration.

T2–T4 support constructor meaning and composition. T0 and T1 check Load preservation and rejection. T8 binds Rust. The source results of T5/T6 have two steps.

1. **Plan adequacy.** PlanEnc/PlanDec agree with the independent source relations for a plan loaded from S.
2. **Execution adequacy.** Every required input reaches its prescribed disposition with sufficient budget. Section 16.3 applies at all budgets.

This prevents a theorem from being “proved” merely because the executor and its oracle share the same implementation-derived definition.

### 16.7 Required separation of theorem families

The theorem ledger must distinguish at least these families:

| Family | Mathematical statement | Must not be confused with |
|---|---|---|
| Source semantics | MeaningSource interprets S by the language rules | Protocol expectations or actual parser output |
| Load preservation | Source meaning equals normalized-plan meaning | Structural field-name copying |
| Constructor denotation | Each CoreSyntax node has a defined PlanEnc/PlanDec meaning | Merely declaring an inductive constructor |
| Composition | Parent plan denotation is the lawful composition of child denotations | A list append lemma with no plan mapping |
| Interpreter correctness | Every call terminates with authorized observations and all required dispositions covered | Generating every allowed alternative |
| Protocol adequacy | A fixed declaration covers required behavior under Γ with no unauthorized outcomes by §5.5 | Profile admission alone or reproving the entire engine |
| Rust refinement | Every concrete path simulates execution under the fixed policy | Checking only membership in the plan's allowed set |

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
