> **Normative owner:** This is the single source of truth for typed semantic domains, CoreSyntax meaning, constructor execution, composition, rejection, resources, and independent Encode/Decode relations. Other documents may summarize or apply these contracts, but must not redefine them. Where another design document conflicts, this document owns the semantics and the conflicting document must be reconciled.

> Migration note: This document preserves historical mathematical contracts and open decisions. See [Type system](type-system.md) and [Encoding rules](encoding-rules.md) for current candidates. Historical CoreSyntax and T0–T8 are not frozen definitions of the new language; reconciliation is required. NAS expressiveness is the current priority, not Rust refinement proofs.


# Generic Codec Semantic Contracts — Detailed Mathematical Definition

**Status:** detailed design amendment; proposed, not frozen  
**Date:** 2026-12-29  
**Scope:** protocol-neutral Codec semantics; NAS first, PFCP second  
**Related design inputs:** [Schema source contract](../generic-codec/schema-contract.md); [end-to-end derivation](../generic-codec/derivation-and-instantiation.md).  
**Proof-plan reference:** [Formal model and proof obligations](../../verification/formal/formal-verification.md).

This document replaces semantic sketches with explicit domains, constructor rules, invariants, state transitions, and correctness arguments. Its primary purpose is an engineering-level logical consistency review and a reliable design input for detailed Schema work and Rust implementation. It is not written to require Lean, and it does not claim that the definitions have been implemented or machine-proved.

## Current candidate versus historical baseline

The eleven historical CoreSyntax constructors remain an audit baseline, not a mandatory inventory for the new language. The [Schema contract](../generic-codec/schema-contract.md) owns source-language definitions.

**Current candidate · PROPOSED.** Six executable forms retain IDs C1–C4, C6 and C10. C5, C7, C8, C9 and C11 are retired. Ordered layout uses [five structural forms and the shared execution contract](semantic-contracts.md#six-layout). Historical evidence does not require an old Schema reader, translator or fallback.

This decision covers the [ordered audit domain](../../validation/nas/nas-schema-mapping.md#placement-matrix). Reject a required layout outside the supported domain at Load. References to historical Placement below identify proof questions and counterexamples only. Independent review and implementation authorization remain open.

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

FrameId identifies one of AbsoluteWire, ParentRegion(regionId), or FieldLocal(fieldId).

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
- RegionId, BranchId, FactId, InterfaceId.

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
      ∧ RequiredConstructsSupported(P,S)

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

<a id="support-domain"></a>

#### 2.3.1 RV-07 · Required paths and support domains · PROPOSED

Let B be the [coverage binding](language-design.md#support-authoring) in S.typedOptions, fixed by source identity. P supplies versioned capabilities. Index each obligation by root, use-site path, traffic direction, Decode or Encode, and reachable case. A case specifies its observable result, including prescribed rejection, recovery, bounded opaque delivery or contracted delegation where applicable. Metadata requires preservation only.

1. `Full` requires every declared outcome. Optional presence induces both feasible alternatives. Lack of samples proves neither unreachable. A case may be removed from reachability only by a checked contradiction with the site's domain. Treat undecided reachability conservatively.
2. `Restricted` specifies a distinct source meaning before lowering. On every retained entry, partition reachable decisions into original outcomes and explicit terminal cuts. Use the effective disjoint cells after any declared priority. Each cut must be decidable from supported prerequisites before the first unavailable operation. It stops the invocation. It needs no endpoint of the excluded body. It cannot resume after that body.
3. Let `N0` contain admitted entry dispatches and their promised results. Compute `N(i+1) = N(i) ∪ deps_B(N(i))` on finite use sites, summarizing bounded repetitions by their body and invariant. Follow all feasible execution and data edges. Include checks, guard acquisition, limits, failure effects, enclosing continuations, Encode measurement and emission. A cut requires its guard and terminal action only. A shared target needed on another edge remains required.
4. At the least fixed point N, `RequiredUnsupported(P,S)` means some obligation in N lacks a capability in P for its entire admitted parameter domain. `RequiredConstructsSupported(P,S)` is its negation. Check the other SourceWF conjuncts independently. Check layout closure on the explicitly scoped source, including every decision prefix. Preserve excluded references and provenance. Unknown wire options, broken references and contradictions still fail. A cut cannot be inferred from a readiness tag.

With sufficient Load budget, [LD-U](compilation-design.md#ld-u) admits the whole request or publishes nothing. Loading B establishes only its own contract. Fidelity to the standard and coverage of a larger parent require separate evidence.

### 2.4 Normalized plan

A normalized plan is an immutable finite tree/graph:

`D = (profileId, rootNodes, nodeTable, fieldTable, ruleTable, regionTable, dispatchTable, supportManifest, provenance)`

`supportManifest` is the immutable projection of B and the checked closure described in [LD-U](compilation-design.md#ld-u). PlanWF requires every advertised case to agree with its reachable decision edge and every exclusion to have no executable continuation. A statically impossible case carries its evidence instead of an edge.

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
- Field/Rule/Region/FieldMask metadata tables;
- subplan references and complete provenance relations.

Normalize a shared structure once as a template. Each MessageEntry binds its own static parameters. A NestedValuePlan may be shared only for equivalent bindings, including selector outcomes, framing, observations and receive policy (§4.5). Retain each use site's provenance. A future cross-Profile cache also needs complete Profile, Schema, Registry and semantic-version identity and its own lifecycle.

Each Decode/Encode invocation creates its own CallState: Cursor, current MessageEntry, InstancePath, fact environment, repeat index, temporary output/value, and resource accounting. CallState never mutates the shared ProfilePlan. The ProfilePlan is a DAG whose nodes may have multiple parents, but arbitrary cycles are forbidden. Recursive Schema is rejected at Load in V1 unless an explicit recursive-reference contract is separately accepted.

### 2.5 Load relation and preservation

Use a relation rather than defining source meaning by implementation behavior:

    LoadSpec(P,S,D,result)

where result is Loaded(D) or LoadError(error, sourceLocation).

For these judgments assume sufficient Load budget to evaluate the source. Otherwise apply §§6–7 at the first unaffordable operation. Success additionally requires `LoadSpec(P,S,D,Loaded(D)) ⇒ ProfileOK(P) ∧ SourceWF(P,S)`. With fixed input, limits and capability version, a success and a rejection cannot coexist. Multiple internal representations must have equal observations.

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
3. required rejection stage, class, rule, path, defined location and failure effects under [§6.2](#fault-contract),
4. contract-visible resource limits, structural bounds, scope identity and each exclusion's decision, location and publication effects.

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
    | Sequence(NonEmptyList PlanNode, SequenceTailPolicy, Optional TailEdge, List ExitCheck)
    | BoundedRegion(BoundarySpec, PlanNode, TailPolicy, Optional TailEdge)
    | Choice(SelectorSpec, NonEmptyList Branch, ChoiceResult)
    | Repeat(RepeatSpec, PlanNode, ResultBinding)
    | Delegate(InterfaceId, LengthSpec, InterfaceContract)

This is a proposed semantic grammar. A constructor is accepted only after its full contract in §4 is defined and reviewed.

**PROPOSED.** Bind C2 checks, C4 results and C6 projections explicitly under §§4.3.1–2, [4.6.1](#basis) and 4.7.1. Their types are disjoint. No legacy Schema defaults apply.

### 3.2 Constructor minimization decisions

**Ordered layout.** No Placement node or positioned selector exists. See [§4.8](#six-layout).

See [the minimum and its assumptions](#minimal-core) for message edges, byte sequences, external calls and entry selection.

**Length and Condition:** these are typed expressions/parameters, not free-standing execution constructors. Their evaluation has independent semantics and is consumed by BoundedRegion, Repeat, Choice, or Primitive.

**Scope:** scope is an identity/resolution discipline on values and facts, not a wire operation. It is represented in typed references and execution fact-environment lookup.

<a id="closure"></a>
#### 3.2.1 Parameter and shared contract closure · PROPOSED

**Criterion.** For each admitted operation, every effect has one owner and one scheduled site. Each possible call is visible in the plan graph. Each parameter has a closed type and a finite evaluation rule. Removing a name while leaving an independent interpreter in an option fails this test. The following restrictions refine §3.1 for new declarations. No old Schema front end is required.

```text
TailEdge = (site, PlanNode)
CheckOp = ScalarTest | AtMostOne | AdjacentPairs | FollowedBy | Threshold
RepeatSpec = (stop, minimum, occurrencePolicy, terminalPolicy)
stop = FixedCount | DerivedCount | RegionExhaustion | ExplicitTerminator
occurrencePolicy = Strict(limits) | Classified(frame, ranks, events)
terminalPolicy = StrictEnd | FinishTail(residualTest, rule)
outputOrder = Declared | CheckedInput | Canonical
```

These are type families. The arguments and constraints below and in §4 are mandatory. A policy, row, path or identifier cannot contain a PlanNode, expression language extension or unlisted callback. Branches, message references and tail edges are graph edges. Load enumerates them, validates types and continuation sites, and rejects cycles. Only C6 may repeat a body. The external endpoint of C10 remains separately bound. Reuse of a definition does not merge execution sites.

**Expression boundary.** Use typed literals, scoped available facts, checked span or measure observations, fixed mask projections, comparisons, ordered Boolean operators, finite table maps and checked integer arithmetic with declared units. Bind each operator to its precise width, overflow, rounding, availability, evaluation order and cost rule. A partial result can be unavailable or invalid. A finite acyclic expression can still be ill-timed. Cap depth, expanded visits and intermediate sizes, including repeated use of shared terms. Reject any unbound operator. A probe, child measurement, list fold or lookup that can fail or charge has a visible owner step. Expressions may consume the resulting evidence only. Caching may not change the first fault or refusal.

| Parameter | Permitted information | Owner and excluded behavior |
|---|---|---|
| SelectorSpec | Typed ordered evidence, finite predicates, mode, row IDs and one declared miss row or reject. A row names a checked branch or a non-value outcome. | C4 owns probes, row selection and transfer. An owning prefix is consumed once. A view advances nothing. Incomplete evidence never reaches miss. No retry, arbitrary destination, hidden body or priority inferred from row order. |
| BoundarySpec | Checked length source, units, origin, inclusion, arithmetic limits and a reference to the single selected end policy. | C3 schedules acquisition or use of evidence, measure, containment, child and settlement. Prefix access uses a single designated writer or reader. No seek, recursive measurement, implicit consumption or conflicting tail policy. |
| ExitCheck | Ordered guarded references and CheckOp over the owner's named projection. Threshold uses the capped CountWhere fold of §4.3.2 and a fixed comparison or finite Boolean combination. | C2 runs checks in the declared phase. Traversal uses finite downward paths over completed data, without recursion into plans. Preserve visits, first witness and error order. No early control, arbitrary iterator, write or catch. |
| RepeatSpec | Exactly one stop basis, minimum, marker ownership where applicable, ranked occurrence rules and finite local event rows. | C6 owns attempts, stop, Keep, Skip and terminal FinishTail under §4.7.1. Only a mapped recoverable event with certified extent may unwind a child locally. No retry, resynchronization scan or error-class wildcard. |
| ResultBinding | Ordered list or field IDs, singleton/list/optional shapes and declared order, checked input permutation or a statically fixed canonical order. | C6 stages projection on Keep. It validates outgoing order and derives the emission schedule before writing. No predicate, comparator callback, replacement, reclassification, reparse or silent loss. |

**Bound the subdomains.** ScalarTest uses only the typed expression fragment above on already acquired fields. A classification row is a finite tuple of phase, field or miss, bounded rank interval, optional rule-specific event and priority, with an outcome from the owner's fixed actions. A frame reference points to checked framing evidence. It cannot name another parser. Require one effective outcome for each admitted event and propagate all unmatched faults. FinishTail is available only under RegionExhaustion. Its residual test uses certified evidence and cannot search for a new end. For CheckedInput, validate a permutation of eligible indexed occurrences. Preserve the required order within repeated fields. Canonical uses a fixed field order with stable occurrences, never a user comparison routine.

**Resolve overlaps once.** The C4 row identifies the length form and selected region binding. It cannot run a second boundary evaluator. When inside C6, C4 identifies a matched row or a complete miss. The owning frame establishes the span once. C6 alone classifies that occurrence and settles its ordinal. A pre-body Skip consumes only the authorized span. Outside C6 a bounded non-value disposition belongs to its declared C4 site. The alias key resolves to a stable field before rank. First(N) counts physical occurrences including ignored ones. The result mapping sees only committed Keep contributions, with physical indices. An excluded item has no value to project. Bind one recovery owner per event. Never let projection consume or drop wire bytes.

**Tail and call closure.** SequenceTailPolicy and TailPolicy are tags. ExplicitRemainder requires exactly one typed TailEdge on C2 or C3, executed once in the remaining span before that owner's exit. All other tags forbid the edge. IgnoreSuffix is a bounded receive disposition with no child (§4.4). An ordinary remainder value uses a real child edge. Reject an edge hidden in a policy or referencing an ancestor. ChoiceResult is a fixed row projection. PrimitiveSpec cannot install an inner decoder. InterfaceContract cannot supply arbitrary fallback or restart control.

**Shared contracts.** The common layer may check bounds, evaluate the fixed expressions, maintain facts, paths, masks, coverage and budgets, stage effects, record diagnostics and commit or unwind the requested scope. It cannot independently probe, choose a target, advance a cursor, start a body, prescribe recovery, invoke an external codec or publish early. Each observable request carries its owner, operation, site, indexed path, phase and rule. Check prerequisites and charges in §§6–7 order. Include failed probes, projection work, occurrence attempts, bounded traversal, reservations and cleanup. No double debit for the same action. Each charged lookup, comparison, projection, merge or visit has an explicit cost site. The infallible Boolean result map of §4.6.1 adds no lookup. Terminal failure preserves spent work, coverage and peaks. It releases live state and retracts provisional exports and output.

### 3.3 Primitive specification

PrimitiveSpec contains FieldId, declared value type, width/length expression and unit, signedness, scalar byte order, within-octet bit order, range/enum constraints, reserved-bit policy, and source provenance. It does not own a wire address: its parent supplies the start position. Sequence supplies its current cursor within the validated region. This prevents a Primitive's embedded absolute offset from bypassing Sequence cursor order.

For a byte sequence, use the [length and retention rules of §4.10](#minimal-core). Scalar width and signedness do not apply. A checked zero count is legal only if declared.

A primitive field has no implicit default width, endian, presence, or padding rule. Presence is represented by a C4 result binding or a C6 occurrence projection.

## 4. Independent constructor semantics

### 4.1 Execution states and outcomes

Define Encode state:

    EState = (D, C, Region, Cursor, ValueEnv, WriteMap, Q_remaining)

WriteMap is a finite partial map BitPos → (Bit × PrimaryWriterId). Every physical output bit has exactly one writer. Multiple logical fields may observe or derive from the same bit only through an explicit alias/selector relation; they do not each write that bit. Disjoint fields in the same octet have distinct bit positions and therefore distinct owners. Conflicting writes to one bit are rejected during Load or Encode before mutation.

Define Decode state:

    DState = (D, C, Region, Cursor, ValueEnv, RetainedMap, Q_remaining)

For a node in region R, p is the absolute entry bit position. K is the absolute position returned to the parent after the tail policy. W denotes the staged write map and Ret the retained data. The root starts at zero.

    D ; C ; R ; p ; X ; Q ⊢ enc ⇓ Success(W,K,Q')
    D ; C ; R ; p ; B ; Q ⊢ dec ⇓ Success(X,K,Ret,Q')

or a typed failure:

    ... ⊢ enc/dec ⇓ Failure(stage,error,observation,Q')

These relations describe the formal engine, not Rust. Independent protocol relations EncSpec and DecSpec are defined in §5.

Every action requires a well-formed contained region and typed, scoped references. Check bounds and charge before each effect. A refused charge is a valid terminal transition with no corresponding effect. Each successful child returns the boundary required by its parent.

### 4.2 Primitive fixed-width field

For an unsigned primitive of width w, the parent supplies start position p: Sequence supplies its current cursor. Value n is admissible iff 0 ≤ n < 2^w and [p,p+w) is inside the active region.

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

    parent.start ≤ c1 = entry.pos ≤ parent.end
    c(i+1) = ci + di
    c(k+1) = entry.pos + Σ(i=1..k) di ≤ parent.end

Each child receives exactly the previous child's returned cursor. A C4 absence decision returns the same cursor. A child may not override this cursor with a hidden absolute offset. Decode composition threads the exact cursor and ValueEnv; later children see only values the contract says are available.

For NAS-R01 the enclosing Repeat owns any skipped span. Its cursor delta includes that span even when the resulting presence is Absent. A zero-width C4 absence cannot own it.

SequenceTailPolicy is one of: ExactEnd (require final cursor = parent.end); ReturnRemainder (return [finalCursor,parent.end) to the parent, which must explicitly consume or retain it); or ExplicitRemainder (execute a declared child over the exact remainder and require it to finish at parent.end). At the root, ReturnRemainder is accepted only if the public framing contract explicitly exposes or handles the remainder.

Encode composition unions child WriteMaps only when each physical bit has one PrimaryWriterId. At the root, every bit inside the declared message output extent must be field-owned, a declared reserved constant, or supplied by an explicitly supported preservation policy; holes are not silently zero-filled. A remainder outside the message extent is governed by the parent framing contract, not treated as an output-bit owner.

Sequence is the constructor for contiguous cursor-driven composition. Reject any required start that cannot be derived from the current cursor and explicit intervening fields. Sequence succeeds iff all children, the tail policy and every applicable exit check succeed. A failure commits neither a successful partial value nor a successful partial wire result. The parent sees one atomic success or one typed failure.

Composition theorem: if all applicable exit checks hold, every child satisfies its local contract, each child starts at the predecessor's exact end, all child regions are within the parent, and write ownership is compatible, then Sequence satisfies the aggregate contract and ends at the entry position plus all child widths, including any explicit tail.

### 4.3.1 RV-04 · Scope exit

`ExitCheck = (RuleId, directions, CheckOp, ordered references)`. Load binds references to lexical slots and an instance path rule. It rejects ambiguous bindings, unbounded lookups and exit results that control earlier consumption. At a branch join, unconditional facts are the intersection of available facts. A branch-local value needs a presence guard.

Evaluate in declared order after the tail check and before committing the scope. On Decode, value and presence checks use effective fields. An order check must bind either framed keys or effective keys (§4.7.1). On Encode check the proposed outgoing projection. True consumes zero bits. False returns `InvalidConditionState` with the rule and first offending path. Unavailable dependencies are errors. Failure discards staged writes, exports and retained bytes. Charges survive.

- `AtMostOne(F)` holds iff the sum of presence indicators over distinct slots in F is at most one. The empty selection passes this check. A required Choice must independently select one branch.
- `AdjacentPairs(X,a,b)` uses ordered keys X and distinct constants a and b. At every index i, key a requires a following b and key b requires a preceding a. Both neighbors must exist when required. Other keys remain unconstrained. Scan once in order with one pending index. A one-way relation requires a separate source mode.

- `FollowedBy(X,a,b)` requires only ∀i < size(X), X[i]=a ⇒ i+1 < size(X) ∧ X[i+1]=b. Check pending a at exit. Bind X explicitly to wire order, effective receive order or emitted order. Never infer the converse or silently weaken AdjacentPairs.
- Charge one check plus each inspected slot or key. Empty check lists add no work. A cycle or an absent direction policy is a Load error.

<a id="match-count"></a>

### 4.3.2 RV-03/04/05 · Bounded matches at scope exit · PROPOSED

**Expressiveness.** C2 supplies a check point. C4 exposes a typed alternative. C6 preserves ordered occurrences and physical indices. The existing COUNT terminates a list. AtMostOne tests distinct presence slots. Pair checks inspect neighboring keys. None of these definitions specifies how to select a subset by payload value across nested repetitions. A placeholder for a typed predicate does not specify that computation.

Keep the constructor grammar. Lower the [declared value constraints](encoding-rules.md#match-authoring) into one internal C2 ExitCheck operation. Let s be one owner instance. Let π be a fixed, finite, downward field path with explicit repeated steps. Let X be its ordered projection from s, retaining multiplicity and original paths. On receive include effective items only. On send use proposed emitted items only. Let P be a total typed test on one reached item, and k a positive, representable static cap derived by Load.

```text
CountWhere(s, π, P, k) = min(k, Σ(i < size(X)) indicator(P(X[i])))
a₀ = 0
aᵢ₊₁ = if P(X[i]) and aᵢ < k then aᵢ + 1 else aᵢ
merge(a,b) = if b ≥ k − a then k else a + b
```

- Use branch membership, guarded scalar comparisons and finite Boolean combinations. A different active alternative fails its guard without reading the inactive value. A missing required value in an active branch is an error. An absent optional collection contributes zero only under an explicit empty projection. Unknown knowledge never becomes zero.
- Compare the result only at thresholds preserved by saturation. Existence uses k=1. An upper bound m requires k>m. Reject exact-total uses that can exceed k. Two tests sharing an owner may combine their results. A parent may combine a declared child summary exactly once on Keep. Never read a closed sibling frame or group by equal field values.
- This is an exit observation. It changes no wire position, layout or list termination. Evaluate the reference predicate over the completed projection. A streaming implementation must agree on result, witness, error order and metering. After saturation continue normal framing, validation and charging.
- Keep the first path reaching each threshold. For a forbidden conjunction of two existence facts report the later of their first witnesses in traversal order and retain both paths. A failed upper bound points to the first excess match. Charge each visited step, comparison, merge and required witness under §7. Use bounded path storage.

**Equivalence at the owner.** Let U and D be the positions of the two zero subtypes in one request list. Let B be the ordered EBI occurrences under one IE. These are independent mathematical definitions before lowering.

```text
X ∈ RequestParameters  ⇔  U = ∅ ∨ D = ∅
                       ⇔  min(1, |U|) = 0 ∨ min(1, |D|) = 0
B ∈ EbiOccurrences     ⇔  0 ≤ |B| ≤ 15
                       ⇔  min(16, |B|) ≤ 15
```

The first equivalence uses universal quantification over each complete list before union. The second assumes every projected item has the required subtype. Saturation preserves these truth values. Diagnostic paths, cost and recovery still need separate refinement arguments.

**Failure.** A false check carries its RuleId and witness under §4.3.1. Only a declared receive mapping from that specific violation to a local syntax event may invoke [§4.7.1](#receive-policy). Missing dependencies, resource errors and other failures cannot be caught by matching the error class alone. On rollback discard contributions, never spent budget. A larger domain outside s requires a separate evidence obligation.

### 4.4 BoundedRegion and length semantics

BoundarySpec contains source expression, unit (bits or octets), origin (after prefix, at field start, parent start, or another explicit anchor), inclusion policy (prefix/header/trailer), arithmetic width and overflow policy, a reference to the owner’s exactness policy, and maximum permitted length.

Let evalLen(C,Env) return Known(n), Unknown(reason), or Invalid(error). Unknown is never coerced to zero.

For a prefix-derived region, let h be prefix width and n the decoded prefix value. Child region is [childStart, childStart + unitScale*n), after checked multiplication/addition, and must be contained in the parent.

Decode reads the prefix and defines prefixEnd, childStart, childEnd, and containerEnd as distinct positions. It checks arithmetic and parent containment before executing the child under [childStart,childEnd). Let childConsumedEnd be the child's returned end.

For Exact policy, success requires childConsumedEnd = childEnd. For AllowTrailingOpaque, [childConsumedEnd,childEnd) is returned as retained opaque data. For ExplicitRemainder, a declared remainder child must consume exactly [childConsumedEnd,childEnd). In all three cases, the successful BoundedRegion returns parent cursor containerEnd; no policy silently ignores trailing bits. If partial consumption is not permitted, reject.

**NAS-R01.** A Profile may supply `IgnoreSuffix` on receive. A typed layout must identify a complete valid prefix ending at p and authorize the extra bits. Stage its value, charge and record [p,childEnd) when nonempty, then consume through childEnd. A short required prefix or an unverified legacy layout cannot use this rule. Never apply it to a failed child or to Encode.

Encode measures the selected child and any declared send remainder independently. Use BoundarySpec for origin, inclusion, unit and prefix ownership. Validate a non-derived input prefix against that measure. For derived fields apply the contract below. Prove containment, exactness, checked arithmetic and rejection of truncation independently of the input adapter.

<a id="value-bridge"></a>

#### 4.4.1 NAS-R07 · Observation and Encode input · PROPOSED

Fix the versioned adapter a, operation, use site and indexed path p. Write `read_a(o) = (X,H)` for a successful projection of object o into typed writable content X and a finite map H of assertions. H is internal to the value adapter. Each entry is `Absent` or `Present(n)`. Ordinary `Input` fields belong to X. Object shape errors fail projection. No external facts are supplied.

- `OutputOnly` gives `H[p] = Absent` for every value in a shared readback slot. Do not consult its getter. A closed input record has no such writable key. Attempting to add the key is a shape error, including when its value matches.
- `Checked` maps absence to no assertion and every explicit assignment, including zero, to a typed assertion. This requires independent presence evidence. Missing presence capability is a binding defect. Reject an incapable binding at [Load](compilation-design.md#ld-v).

Derive `M(X,p)` from the outgoing branch alone. Its result is inactive, an active representable value m, or a typed failure. For a length apply §4.4. For a count apply §4.7.2. When both bind the same list, check count before the containing length. Inactive means no wire slot. An active zero still owns its prescribed bits.

| M | H[p] | Decision |
|---|---|---|
| inactive | `Absent` | Emit nothing at p. |
| inactive | `Present(n)` | `InvalidStructuredValue` even for n=0. |
| active m | `Absent` or `Present(m)` | Emit m once. |
| active m | `Present(n)`, n ≠ m | `InvalidLength` or `InvalidCount` at p. |
| failure | any | Preserve the first scheduled error. No assertion can repair overflow or an invalid branch. |

Let `Agree(X,H)` require the successful rows at all bound paths. Define `AdapterEnc(a,o,B) ⇔ ∃ X,H. read_a(o) = (X,H) ∧ Agree(X,H) ∧ EncSpec(P,S,C,X,B)` for fixed P,S,C. Use the same selected representation for measurement and emission. This relation specifies accepted bytes. §6 determines first failure, rollback and budget precedence.

Decode independently checks actual incoming fields and bounds. Preserve the received observations required by DecSpec, including an active zero. Explicit conversion to writable content clears readback observations and starts with no assertions. A checked object submitted directly keeps its explicit assertions. Received lengths and physical counts can differ from a new send after editing, normalization or receive recovery. Never overwrite the received evidence.

<a id="child-return"></a>
#### 4.4.2 Nested field return and ownership · PROPOSED

For a chosen path let `p` be the initial bit position, `E` the enclosing exclusive end and `s` the certified minimum bits needed for the active suffix. Evaluate the field guard in the current instance. An inactive call consumes no bits and publishes no child value. Unknown required evidence follows the existing fault contract. For an active call prove `p ≤ E` and `s ≤ E-p` before subtraction.

- **Recursive return.** The child determines a unique `q` with `p ≤ q ≤ E-s`. Resume at `q`. A minimum suffix bound only rules out impossible extents. It cannot establish `q` by itself. A repeat needs an independent progress measure.
- **Exact return.** Let `b` be the payload start after any owned prefix, `u` the unit in bits and `n` the declared length. Check `q=b+u*n` with checked arithmetic and `p ≤ b ≤ q ≤ E-s`. The exact child closes at `q`. If the parent already consumed a prefix then `b=p` at child entry. A permitted terminal remainder uses `q=E` only under the [termination policy](encoding-rules.md#child-extent).
- **Shared projection.** For a partitioned block, prove pairwise disjoint owned spans and exact union over the block. Allow read-only views under the shared-bit contract. Count physical coverage once and charge actual work separately. Keep the external value predicate.

Encode selects from independent evidence, measures the chosen payload and checks the prefix and suffix separately. Successful child completion stages a value and next position for the parent. On failure apply the enclosing transaction and retained-cost rules. No guessed end, partial publication or retry through another binding is allowed.

<a id="extent-invariant"></a>
#### 4.4.3 Joint extent and repetition invariant · PROPOSED

Let `b` be the first measured bit, `u>0` bits per unit, `L` the measured length and `E` the containing limit. For a known nonnegative length check `b ≤ E` and `L ≤ floor((E-b)/u)` before computing `e=b+u*L` in checked arithmetic. Encode from a span only if `e ≥ b` and `e-b` is divisible by `u`. The resulting integer must satisfy the active width and all constraints.

A typed relation `M(row,op,c,k,n)` binds case, operation, wire code, logical count and physical occurrences. Require one supported outcome for each admitted input. Test the code against its width, the logical count against its own domain and the physical target against the item contract. Apply SIZE to the declared value projection. When receive filtering changes cardinality, check that projection separately. Only the identity case equates all three quantities.

Let `p` be the list start and `q_i` the position after `i` complete physical occurrences. Let `a` be a certified lower bound on item bits and `s` a lower bound for the active suffix inside `e`. For a counted child maintain the following facts using checked arithmetic.

```text
b ≤ p = q_0 ≤ q_i ≤ e ≤ E
0 ≤ i ≤ n
(n-i)*a + s ≤ e-q_i
i = kept_i + excluded_i
```

If no length is bound use the inherited limit for safety. Exact list coverage requires `q_n=e` only when the list owns the entire remaining region under Exact. Otherwise give `q_n` to the continuation and check its result against the owner policy. A minimum bound cannot define an endpoint. Counted loops decrease `n-i`. Exhaustion loops decrease `e-q_i` strictly for every completed item. Only a declared terminal transition can consume a residual without an item. No count credit is given for a failed attempt.

**Declared receive limit.** Let `H` cap the logical projection across one enclosing value and `r` be its current size. For `0≤r≤H`, admit at most `t=min(k,H-r)` more logical values. Derive the required physical prefix from the selected representation. Use this prefix as the loop target in the invariant only if the receive contract authorizes cutting the list. Preserve the original target as an observation. A terminal skip requires an independently checked end and charges the skipped span. It cannot justify an incomplete required prefix or count unread items.

<a id="placement-invariant"></a>
#### 4.4.4 Ordered segment invariant · PROPOSED

Let s₀ be the returned anchor cursor and e the independently checked owner end in bits. For each active group i of width wᵢ require `0 ≤ wᵢ ≤ e−sᵢ` before advancing to `sᵢ₊₁=sᵢ+wᵢ`. Partition the interval into disjoint field and explicit spare masks. An absent group leaves the cursor unchanged and binds nothing. Induction over the finite groups gives complete, unique ownership from s₀ through the last known bit. The base case requires s₀ within the owner.

Let k be the final cursor. Exact requires k=e. For authorized local excess require successful completion of all selected groups, a unique k and a checked charge for [k,e). Record a nonempty residual once under [the receive relation](#receive-policy), without an occurrence or value. Resume at e. The parent's next field retains its bounds. If k depends on guessing how much excess to skip, the derivation fails. Encode ends at k and measures only the emitted span. Apply the enclosing transaction to any failure.

<a id="residual-split"></a>
#### 4.4.5 Unprefixed fixed-stride list before excess · PROPOSED

Use one unit throughout. Let R be the checked remaining extent, w a positive stride, m a nonnegative count and x a nonnegative terminal excess. Intersect `w·m+x=R` with the independently authorized count, item and excess constraints. A successful projection requires a unique split. Distinct counts change the exported occurrences and charged spans even if the owner end agrees.

With unrestricted counts and excess there are `floor(R/w)+1` arithmetic splits. Exact completion requires x=0 and divisibility. An independent count fixes x by checked subtraction. An explicit rule `0≤x<w` selects quotient and remainder uniquely. Width alone implies no such rule. An empty solution set fails. Multiple solutions block automatic selection. Generate a constant-space arithmetic check when justified, without scanning alternative parses. Encode starts with a known count and measures the emitted fields independently.

### 4.5 Choice and discriminator

<a id="choice-key"></a>

**RV-06 · NAS-R02/R03 · PROPOSED.** A local CHOICE selects a value branch or an explicit non-value disposition. An entry CHOICE selects a typed target under §4.12. Its selector computes one typed key. A physical field may supply only part of that key. The selected case must fix framing before any dependent length or branch input is consumed. The following contract covers a scalar as a one-component tuple.

#### 4.5.1 Key and decision

```text
SelectorSpec = (nonempty ordered components, cases, mode, onMissRow)
key = (eval(c1), …, eval(ck))
decision = (CaseId, optional BranchId, lengthForm, regionRule, ownership, disposition)
lengthForm = NoLength | Prefix(width, unit, origin) | Bound(reference)
```

Each component has a domain, source and optional projection. Sources are a typed StaticLoad constant, `AvailableFact(FactId, InstancePath)`, `AtCursor(width)`, or a bounded shared-span view. AtCursor owns an independent prefix. A fact, constant or view advances zero bits. Multiple components reading one span reuse one acquisition. The key includes the format or namespace where equal numeric codes would otherwise collide.

Resolve components in dependency order within the current instance. Decode may only use facts already available or safe bounded probes whose address and extent are independent of this decision. Reject cycles and missing required derivations at Load. An unexpectedly unavailable fact at execution is InvalidConditionState. It cannot select a fallback. A static message direction survives both operations. Calling Encode or Decode does not determine that direction.

In Unique mode require disjoint predicates on reachable complete keys. For masked patterns on one word, with values already masked, intersection is possible exactly when `((v1 XOR v2) AND m1 AND m2) = 0`. Check other components and domain restrictions before reporting a conflict. Priority mode requires an explicit total order and chooses the first true case. Check effective domains after subtracting earlier cases. Never infer priority from declaration order.

Select a single row before evaluating any dependent presence, length width or branch. All consumers reference the same CaseId. Apply regionRule after checking the selected prefix or bound. A missing L, an encoded zero L and an empty value have different observations. A non-value action has no BranchId. Only a **complete unmatched key** may use onMissRow. Bind rejection (UnknownWireDiscriminator), explicitly bounded retention or authorized skip (§4.7.1). An ambiguous match, unsupported known row, malformed selected value or resource failure never triggers another case.

#### 4.5.2 Shared spans

Let p be the bit position at the span owner, E the exclusive active end and w the width. Require `0 < w ≤ E − p` after checking p lies in the region. Number bit positions from the first wire bit. For a word x assembled in declared order, a contiguous mask m starting at shift s from the least significant bit yields `(x AND m) >> s`. Check width, shift and range before extraction or insertion. Preserve the original span separately from the normalized fact.

- **Parent consumes.** The parent advances to p+w once. A branch reads the shared bits through the saved view. Its continuation starts at p+w or after a separately declared prefix. No rewind.
- **Branch consumes.** The parent probes without advancing. The selected branch starts at p, claims the same span once and continues at p+w. A registered skip must own the span on its path. On every successful path the sum of cursor deltas attributable to this span is w.
- **Encode.** Assign one primary writer per active bit. Masks for the key, value, constants and spare bits are pairwise disjoint and cover the owned span. Combine checked contributions by bitwise OR and preserve all external bits. Observers may overlap but never write. One owner commits the assembled span.

#### 4.5.3 Directional agreement and failure

Encode fixes the static tuple components first. Derive writable components from the selected oneof only if its inverse is unique or a canonical send key is declared. Otherwise require an explicit typed key. Validate every supplied field and the forward decision against the branch, encoded width, measured extent and transmit domain. Direction is never synthesized from a branch. For required variants reject absent, conflicting or nonrepresentable choices before publishing output.

Decode reports the selected branch and its bounded value, the fixed result of a [unit row](#cu-contract), or the explicitly bound non-value disposition. A candidate row uses only the current frame. Check each read, probe, comparison and allocation against §7. Charge work for probes and count newly covered wire octets once. Bound lookup by the finite case table. On failure preserve the failing path and bit position, restore the checkpoint including masks and facts, and keep charges. Only an enclosing authorized receiver rule can recover at a certified end.

### 4.6 C4 optional result and Presence, wire conditions, and semantic-only applicability

For optional layout, C4 evaluates a **WirePresenceSpec**. It contains separate send and receive predicates derived from the source contract and the current value/message:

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
- a genuine miss consumes no child bits. A recognized span excluded by §4.7.1 still consumes wire space. An optional singleton without a kept occurrence projects to Absent in either case.
- a field is not present merely because bytes remain.

A Protobuf-optional field is not automatically optional on the wire. Wire presence is determined by the declared wire format, dispatch, and wire-executable conditions.

A source condition marked SEMANTIC_ONLY is **not** a WirePresenceSpec. Preserve it as typed ProtocolApplicabilityMetadata, including its expression, scope, presence relation, field identity, and rule identity. The base Codec does not evaluate it. Its scope may say encode or both; this is metadata for a higher-level protocol validator, not a request for public Decode/Encode Context. In particular, the NAS presence-relation truth table is protocol-semantic metadata and is not applied by the base structural Codec.

Every wire-executable receive-side dependency identifies an internal derivation source: an earlier decoded field, bounded pre-read field, enclosing boundary/count/terminator, or deferred validation resolved before commit. There is no explicit invocation-context source. A wire dependency without an internal derivation is rejected by Load; it must not be deferred to the caller. A SEMANTIC_ONLY condition may contain external procedure facts, but it is retained and not evaluated. Forward references in wire execution are permitted only if safe pre-read, shadow-value acquisition, or deferred validation before commit is declared with exact region/ownership/cursor effects. Otherwise Load rejects the plan.

<a id="basis"></a>
#### 4.6.1 Structural reduction and observable actions · PROPOSED

**Counting rule.** A PlanNode introduces an independently composable execution rule. A typed result map can project a selected outcome using static data. A frame can enforce an inherited limit. Neither can choose another plan, run user code or reschedule an effect. An observation with its own metered failure point remains in the semantics even when it needs no node. Compare Load, Decode and Encode with the same directional declaration, input, budget and continuation as in [§4.8](#six-layout). New declarations require no legacy importer.

**C5 decision.** Required-variant C4 alone cannot express Absent. An empty value branch produces a case, and a 0/1 Repeat changes occurrence accounting. Extend the common C4 signature in §3.1 with a closed result map. Reuse the existing non-value row and the shared condition evaluator. This changes the previous fixed-signature assumption. Presence(A) remains the public value type. No executable C5 remains.

```text
ChoiceResult = Variant | Entry | Project(slot, valueRow, noValueRow)
guard(op, facts, object-or-wire) ⇓ Yes | No | fault
Yes → (valueRow, child, Present(childResult))
No  → (noValueRow, no BranchId, Absent)
```

Variant and Entry retain their existing §4.5 and §4.12 results. Project uses one ordinary child. The Branch list holds only the executable target. The SelectorSpec rows carry the CaseIds and refer to that child or to no BranchId. Resolve the result map at Load. It has no evaluator of its own. The disjoint complete decision rows share one logical binding. A non-value row has no plan. No is a positive result of the declared guard. It is never an unclassified miss. A typed Boolean expression over the allowed evidence in §§4.5–4.6 may be a selector component. Preserve ordered short-circuit evaluation, bounded lookahead, three-valued logic and any deferred assertion at its original phase. An unresolved layout dependency cannot be deferred past access. Reject an unsupported guard at Load. Unknown at execution propagates the original dependency error before selection.

| Decision | Decode | Encode |
|---|---|---|
| Yes | Run the child once at the authorized cursor. Stage Present, including zero or empty. A malformed child fails. | Require Present before child execution. Use the actual send predicate. |
| No | Stage Absent. No child, child facts, writer, iteration or cursor delta. | Require Absent. Emit no child data. Reject an explicit zero. |
| Fault | Preserve the evidence failure, rule, path and location. | No default, invented key or speculative child. |

Only the slot status is available on both paths. An independently owned indicator keeps its own consumption. A bounded peek retains its charge even on No. A recognized excluded occurrence is still owned by C6. It can project to Absent after consumption. Do not invert the slot into a transmitted Boolean. For a tagged or ordinary alternative keep §4.5 and its actual key ownership. A semantic-only condition never drives the selector.

For a direct guard, enter C4 once and charge the actual predicate and references once. Mapping an already resolved Boolean to its outcome is part of the decision. No additional table probe, synthetic tag, empty child or C5 entry exists. Charge any real key probe under §7. At a budget sufficient only for entry and one simple predicate, an extra probe would reject a valid absence. This is why replacing C5 with an arbitrary two-case table is unsound.

**C3 decision.** Every access uses the shared containment check. A region that only forwards the inherited limit and performs no separate action needs no node in the declaration. An established schedule may erase a wrapper only if checks, costs and diagnostic identity remain equivalent. An active C3 derives and validates a new end, restricts *all* child actions, settles the tail and restores the outer continuation. On Encode it also controls measurement, origin, prefix ownership and representability. Moving this program onto a child edge retains a C3-equivalent operator.

For example, take an octet prefix L=1, two available body/sibling octets and a child demanding two octets atomically. A parent-only check allows a read into the sibling. A final equality check fails too late, after coverage or even an external call. A correct plan refuses at the child boundary before the effect. Conversely a one-octet child in a two-octet Exact body fails at its own tail even when the parent could consume the spare byte. Static origin and extent alone cannot settle both cases.

**C2 decision.** The exit list is an explicit, ordered, fallible validation phase. It is a closed family of typed assertions over the specified projection, including the bounded folds of §§4.3.1–2. Permit only declared operators with fixed evaluation and charging rules. Every reference and visited element costs work as specified. No wire access, cursor change, independent plan call, exported fact, dynamic loop body, callback or earlier branch control is allowed. The only outcomes are pass or the declared fault with witness. The enclosing receive policy alone may recover a specifically mapped violation. An empty list adds no action.

Complete children and the local tail first. Check in order, stopping at the first failure, then commit to the parent provisionally. For a child C2 inside C3 the enclosing C3 tail comes *after* child return. Preserve these separate owners. Moving a streamed witness ahead of a later malformed child changes first fault. Dropping a check accepts a forbidden tuple. Moving it after commit leaks exports. An assertion needing its own intervening execution point requires an explicitly scoped sequence with a valid boundary, or rejection. No stand-alone Assert or programmable hook is admitted.

**Composition test.** Let the shape be C3(C2(C4(optional X), Y, local checks)). When X is absent, Y starts at the incoming cursor. If Y is malformed its fault precedes every local check. If both children and the C2 tail succeed but a check rejects, the C3 tail never runs. If only the C3 tail fails, discard both staged children and their exports, retaining the charged checks. A C2 with one child may be flattened only when its boundary, facts, exit phase and cost are preserved. Restricting one use site does not remove the general constructor.

**Other candidates.** Under these interfaces C1 is the only local scalar/byte access with a primary mask. A 3-bit writer must preserve its five neighbors. C2 alone sequences heterogeneous siblings and joins their facts at an ordered exit. C4 alone selects exactly one continuation without attempting the others. C6 alone supports a data-dependent series of physical attempts, gaps and termination under a decreasing measure. Unrolling one fixed list cannot reproduce general count, rank and attempt charges. C10 retains [external response dependence](#minimal-core). These are separation witnesses for this design, not a universal lower bound over all possible languages.

### 4.7 Repeat

RepeatSpec has exactly one finite termination basis:
- FixedCount(n);
- DerivedCount(expr, maximum);
- RegionExhaustion(boundary, positiveProgress);
- ExplicitTerminator(terminator, maximum, terminatorOwnership).

Specify elementMinimumConsumption and a tail policy. RegionExhaustion succeeds only at the exact end. A nonempty short tail fails under Strict. Only the explicit terminal transition in §4.7.1 can consume a certified residual without producing an element. FixedCount and DerivedCount require exactly n complete physical elements. The parent checks any remainder. ExplicitTerminator assigns the marker to Repeat or its parent, never both.

Each iteration returns a strictly greater cursor position, consumes one remaining finite count, or decreases another explicit well-founded measure. A marker loop cannot succeed without progress. Empty elements are rejected unless a finite count decreases.

Decode returns an ordered projection. Preserve original physical indices in InstancePath even when projection leaves gaps. Encode independently checks outgoing cardinality, lengths and order. Check physical bounds and budget before allocation or iteration.

Prove termination and containment by induction on the remaining count or region. Complete physical occurrences have unique identities. Their count equals the number kept plus the number excluded. Attempts and terminal residuals are accounted separately.

### 4.7.1 RV-05 · Occurrences and projection

**NAS-R01 · PROPOSED · RV-02/03/05/07.** C6 has `ResultBinding = OrderedList | Occurrences(slotMap, slotShape, outputOrder)`. Either form takes a receive policy in RepeatSpec. Strict is the default for ordinary lists and dispatch. It rejects excess singletons, unmatched keys without fallback and invalid tails. A Profile requiring recovery must bind it explicitly. A registered opaque fallback retains the specified data. Ignoring alone never promises replay.

The C6 occurrence policy in RepeatSpec owns multiplicity and treatment of classified unknowns. C4 resolves scoped keys and aliases. The [closed domains](#closure) separate those decisions from slot projection.

<a id="receive-policy"></a>

Within one parent instance, let W be the ordered sequence of completely framed occurrences. Each records physical index i from zero, received key if any, resolved field or unknown, absolute span [s,e), disposition and only a kept value if applicable. An unkeyed list uses its element slot. Aliases resolve to the same field before counting. Counts reset for every enclosing instance. Keep tag spaces separate.

- `rank(i,f) = 1 + count(j < i with field(j) = f)`. The proposed First(N) mode counts framed occurrences, including ones later ignored. Test before decoding the value. Excess entries get Skip, never replacement. A rejected or ignored first value cannot promote a later one. Strict uses the declared multiplicity with rejection.
- `X[f] = [w.value for w in W if w.field = f and w.action = Keep]` in physical order. Apply the field's singleton, list or presence representation to that sequence. Only Keep exports values and value facts. A guard reading a possibly excluded value requires a presence guard. A later miss cannot clear a previous Keep.
- R records the ordered disposition for excluded spans with source rule, path, reason, key if known and interval. Required retention is separately budgeted. No raw value is implied. A terminal residual has no item index or count credit. K includes every committed span.

#### Local transition · NAS-R01

1. At a declared item boundary s, use the scoped framing rule and charged reads to establish e independently of value acceptance. Require checked arithmetic and containment in the parent and input. A raw length may establish the span even when the value violates a semantic size constraint. Never scan for a plausible next key.
2. Apply the bound ordered classification, including any higher-priority mandatory fault. Skip bypasses the body. Otherwise stage the child inside [s,e). On success Keep commits its value once. On an explicitly listed local syntax event, roll back only that child's values, facts, nested counters, retained data and cursor. Record Skip at the owner. Never catch an arbitrary child error.
3. Both outcomes commit the outer ordinal once and place the parent at e. Require e > s for skipped items. Pre-charge work, new wire coverage and mandatory diagnostics before commit. Do not refund earlier reads or charge the same physical octet twice. All transitions remain tentative until root success.
4. Only an exhaustion loop with an independently validated enclosing end E may bind FinishTail. At s < E, if the declared residual predicate holds, charge and record [s,E), then return E once. No child read beyond E, fabricated item, count completion or missing marker is permitted. This is explicit consumption under Exact.
5. Unavailable bounds without a certified terminal rule, input truncation of the enclosing frame, overflow, unsupported semantics, missing dependencies, ambiguous dispatch, delegate contract faults, exhausted budget and invariant failures propagate. No partial message escapes. Apply §6.3 to the first failure left after local classification.

**Send.** Use one primary send key per writable field. Validate the supplied order against outgoing fields or use declared canonical order. Derive counts from emitted values. Reject excess or inconsistent send occurrences. Never emit decode-only entries or replay skipped spans from R. Byte identity requires compatible domains and an explicit lossless contract.

<a id="count-domain"></a>

### 4.7.2 RV-05 · Case-dependent COUNT and list endpoints · PROPOSED

**Scope.** The intersection below is the direct-count case. For [mapped counts](#extent-invariant), restrict code, logical count, physical target and projected SIZE separately. Apply the iteration invariant to the physical target.

A [selector](#choice-key) row binds an item plan or no list, a send count source, a closed interval and a continuation. The count belongs to the current instance. Let w be the unsigned count width in bits, G the rule-wide interval, B the case interval (default G) and S the list SIZE interval (unconstrained when absent).

```text
D = [0, 2^w − 1] ∩ G ∩ B ∩ S
NoList ⇒ n = 0
Selected(items) ⇒ n = physicalCount(items)
```

Intersect a constant source with its singleton as well. A missing interval inherits its parent. An explicit [0,0] stays a singleton. A selected empty list can satisfy the count equation without satisfying D. An absence or a wrong alternative cannot be converted into an empty selected list. Resource limits may block an invocation without changing D.

**Decode.** Check the received n against D before entering C6. Let p₀ be the list start, R the exclusive parent limit, a the certified minimum item width and t the minimum suffix width, all in bits. At entry to iteration i maintain the following invariant for 0 ≤ i ≤ n.

```text
completed = i                 remaining = n − i
pᵢ = p₀ + Σ(j < i) widthⱼ
p₀ ≤ pᵢ ≤ R                  (n − i)·a + t ≤ R − pᵢ
```

For i < n restrict the next child to at most `R − t − (n−i−1)·a`. Compute by checked arithmetic. Check feasibility by subtraction and division before any machine multiplication. For a=0 use only the suffix bound and the decreasing finite count. The ceiling protects later items. It does not supply the current item's exact end. Each variable item needs its own deterministic framing. Commit one physical item per successful iteration. Do not extend the loop to replace an ignored item.

At i=n return pₙ without probing a sibling. The continuation must uniquely interpret [pₙ,R) and exhaust it under the declared policy. An independently declared exact list end must equal pₙ. A parent ceiling alone does not require pₙ=R. Failure restores the owning checkpoint under §4.7.1. The first failing position and charges survive.

**Encode.** Resolve the alternative independently. Count emitted items, validate D and any observable count assertion, then measure each item and the suffix. Check each narrowing conversion and the full parent equation before publishing. An implicit scalar with no presence information cannot establish a caller assertion. A constant zero never discards supplied items.

<a id="six-layout"></a>
### 4.8 Composition without C7 · PROPOSED

**Domain.** For each reachable operation, direction and guard valuation, require a unique finite wire order inside the active region [b,e). Each primary span starts at the preceding returned cursor. Every bit traversed has an explicit owner or a declared receive disposition. Conditions depend only on available facts, typed input, current bounded selectors or already acquired views. Local ends and stopping tests are independently justified. Reject missing proofs for a required path at Load, including cycles, arbitrary seeks, unresolved excess and conflicting writers. A static offset can be an assertion on the derived cursor. It cannot move it.

| Constructor | Contribution to this contract |
|---|---|
| C1 Primitive | Acquire or emit the next typed bits. Constants and spares own their stated ranges. A saved, bounded view is read-only. |
| C2 Sequence | Pass the exclusive end and visible facts to the next child. Join disjoint writes and run ordered exit checks. The variable child end supplies the former anchor. |
| C3 BoundedRegion | Establish a checked local ceiling and apply the declared exit policy. The outer limit cannot resolve an ambiguous inner split. |
| C4 Choice | Select one alternative. Apply §4.5.2 for one advancing owner and shared projections. Reuse a physical range across exclusive alternatives only. |
| C4 optional result | Decide availability before access. An absent field returns the incoming cursor. Preserve present zero separately. |
| C6 Repeat | Return after the selected count or verified stop. Keep physical indices and per-instance scopes. Prove progress or a decreasing bound. |

**Bit ownership.** Flatten only in the required evaluation order. Within a w-bit group the primary masks, including spare bits, must partition the group. Sequential subfields may use separate C1 operations when their check points agree with the declaration. If a full group must be acquired atomically, use a single typed acquisition with existing shared views and one checked assembly on send. No implicit multi-field primitive, extra seek or hidden second acquisition is allowed. Exclude a group if the declared projections or atomicity cannot be represented. For example a 4+4 split cannot replace an atomic eight-bit read on a four-bit input if it charges or exports the first nibble.

**Observation.** Compare the independent directional specification with the candidate schedule for the same input, path, limit, context and budget. Match values with presence, span owners, retained and discarded ranges, end, output and untouched neighbors. On failure match the first diagnostic, stage, rule, path, dimension and position where defined. In both cases match cumulative and peak usage, coverage and publication. Internal node identities are not field identities.

**Schedule.** The five structural names alone do not specify errors, charges or rollback. Apply [§6](#fault-contract) and [§7](#charge-contract) to the canonical new plan before optimization. Count its actual entries, transitions, assessments and attempts. Do not charge a historical segment. A fused implementation must preserve every observable check and debit boundary, including refusal before data access. Equal total cost is insufficient. A reordered first read, or a second debit for observing a shared octet, can change the first fault. The old dispatch budget is outside the equivalence claim.

**Induction.** At each child boundary relate the consumed prefix, cursor, available facts, physical coverage, tentative outputs, marks, pending diagnostics and accounting. C1 extends the prefix inside its mask. C2 chains the relation. C3 narrows and restores the bound. C4 decisions preserve the selected path. C6 repeats the step under its decreasing measure. Failure freezes the diagnostic and unwinds through reversible child commits. Keep spent work, previous coverage and attained peaks. Release live state as specified. No failed call publishes a prefix. The proof assumes the other child contracts, including message edges, C1 byte sequences, C10 delegates and C4 entry selection where present.

<a id="minimal-core"></a>
### 4.9 Message edges · former C8 Nested

**Decision · PROPOSED.** Use C1–C4, C6 and C10. This is a minimum relative to the following interface. Fix the five structural contracts including [C4 result binding](#basis). Permit finite typed data, ordinary child calls, the existing resource ledger and transaction. A parameter cannot run a program, initiate I/O or supply an independent control loop. Count a new observable action even if hidden inside a helper. Compare both directions under every admitted continuation and initial budget. There is no legacy Schema input or old node cost to reproduce.

A PlanNode child position can refer to an immutable definition. Every message-valued edge carries its checked MessageId, field or entry identity, import and export lists and result type. Load rejects unresolved, cyclic or ill-typed edges. At invocation reserve the live frame, extend InstancePath with the site and physical occurrence coordinates, and open a checkpoint. Start a fresh fact environment with only declared imports. Invoke the selected root at p under the inherited ceiling E or the narrower C3 bound. A detached edge cannot run.

On success return the unique q of §4.4.2, stage a MessageId-tagged value and only permitted exports, restore parent scope and ceiling, release the frame and resume at q. Exact consumption belongs to the specified owner. For a self-delimiting child followed by a byte, returning E would steal the sibling. On failure freeze the inner path and fault before unwinding. A successful child remains reversible until root commit. Sharing a definition never shares per-call facts. Inlining must preserve these same operations, including live depth.

### 4.10 C1 byte sequences · former C9 OpaqueBytes

PrimitiveSpec admits a byte sequence with a checked octet length n, alignment rule and retention policy alongside the fixed scalars of §4.2. Require p within the region and 0 ≤ n ≤ floor((E−p)/8) before forming q=p+8n. Resolve length and alignment under §§6–7. A remainder length needs a certified owner end and exclusive use of that span. Decode returns the ordered octets of [p,q) under that policy. Encode requires exactly n supplied octets and writes each once. No endian conversion, scalar coercion, inner validation or external call occurs.

Preserve requires exact replay including leading zeros. Exposure and replay rights are separate. A retained view needs a valid immutable lifetime, otherwise copy and account for it. An authorized discard records coverage and disposition without fabricating a value or promising replay. Missing required replay data rejects Encode. For n=0 a present empty value remains distinct from absence where allowed. It gives no progress to an exhaustion loop. Converting 00 02 to integer 2 or projecting discarded input to empty loses observations.

### 4.11 C10 Delegate · retained effect

Bind the interface, profile and version, operations, value types, raw retention, exact extent, error mapping and resource contract at Load. Reject missing required bindings before execution. Load never invokes the codec. On a selected Decode pass only the checked slice. On Encode pass a typed input and bounded private output. Reserve the sub-budget before invoking. Require a typed result, exact consumption or production, and valid usage. Account for any contracted measurement separately and reuse its evidence. No implicit second invocation, retry or opaque fallback is allowed.

Map child errors with path and checked location. A short success, invalid usage or wrong type violates the contract. Reconcile certified usage once, release reservations and live state, and keep spent work and peaks on failure. For unverifiable usage stop and retain the full reservation as a marked upper bound under §7.3. Exclude interfaces without enforceable limits or with irreversible visible effects. Only pure or transactionally staged effects can survive ancestor rollback rules. The core proof assumes the interface guarantees and cannot certify an external implementation.

**Separation witness.** Fix the same declaration, key, byte 02 and ample budget. An interface admitting two interpretations can return typed value A with one work unit in one environment and B with two in another. Alternatively one binding can report a mapped rejection. The five local forms with identical visible data have identical traces by structural induction. They cannot observe which external response occurred. Passing the response through a callback recreates the handoff. If an entire value relation is local and closed, compile it locally. A profile without external calls uses only the five structural forms.

<a id="v1-active"></a>
### Required, selected and executed dependencies · proposed clarification

Apply [support closure](#support-domain) to a versioned operation and site before constructing a plan. A declared but unselected child may still be required for another feasible input or caller. Verify all required interfaces at Load. Checking a binding never executes it. An unresolved required interface precludes publication even if a particular sample avoids it. Only a proved impossible edge or an explicitly authorized terminal cut can remove that dependency at this site. Keep global source integrity checks.

At execution enter only the selected child. An absent branch has no child read, allocation, reservation or delegate call. The decision itself still pays its declared costs. A terminal cut reports Unsupported at the decision and cannot advance across an unknown body. Preserve earlier faults. Undo tentative state, preserve charged usage and publish no partial result. Apply the same distinction before any measurement on Encode. A bounded skip requires an independent end and explicit recovery semantics. A cut supplies neither.

Count code, complete physical occurrence, retained value and logical contribution have separate meanings. A certified discard advances the physical boundary and may leave zero retained items. Perform a wire nonempty check against the wire domain. A minimum on retained cardinality requires its own contract. A zero-width absent choice cannot consume an exhaustion iteration. For a zero-width counted item require an explicit empty-item contract and strict decrease of the finite count.

### 4.12 C4 entry selection · former C11 Dispatch

Compile a finite registry to the C4 SelectorSpec and typed branch edges. DispatchTable remains immutable index data in ProfilePlan. At Load prove unique effective rows per site and operation, including alias and prefix rules. Entry lookup uses Unique mode. Reject overlap, unresolved targets and ambiguous continuation. Use staged C4 choices for dependent keys. At execution acquire only required evidence once, including direction where bound. A short prefix fails at acquisition. Only a complete unmatched key reaches the declared miss rule. A registered bounded fallback is a match. A known excluded target and a malformed selected body keep distinct failures.

Freeze the row, provenance, entry or scoped IE identity, owner of each selector bit and continuation. Invoke that edge with the remaining authorized region and facts, then resume its continuation once. A peek advances nothing. Only the designated owner consumes or emits. Encode resolves SendKeys below before writing the key. A local variant tag alone loses entry identity and may select the wrong suffix. No independent dispatcher, ordered trial or new public API is required.

<a id="row-semantics"></a>

#### 4.12.1 Common relation, separate executions · RV-06/07 · PROPOSED

Fix a revision and binding u consisting of the entry, owner path, phase, static facts and operation. Let R be the finite source rows applicable to u. A row r has a stable identity, typed key predicate P, target and framing, ownership and disposition metadata. The dynamic key k is defined only after its dependencies succeed. Let x be an output candidate on Decode or a supplied value on Encode.

```text
M(u,k) = { r ∈ R | P(r,u,k) }
Allowed(u,k,x) ⇔ ∃ r ∈ M(u,k), accepts(r,x)
SendKeys(u,x) = { k | ∃ r ∈ M(u,k), choose(u,k) = Value(r.id)
                       and accepts(r,x) and writable(u,k,x) }
```

Here `accepts` checks target membership and the row's value constraints. `writable` checks static components, representation and all supplied evidence. `Allowed` describes a present payload with present references. Apply [the separate absence clauses](language-design.md#object-sets) before this relation. These expressions operate on values without reading the cursor.

- **Decode.** On a complete key, `choose` uses the unique row or the site's declared miss policy. Incomplete input, unavailable evidence, an unsupported known target and a malformed selected body have distinct failure paths. None is a miss. An explicit non-value action is separate from `Allowed`. Freeze one row before any dependent width or read. Only the owning edge advances.
- **Encode.** Empty `SendKeys` rejects. With several keys require further typed evidence or a declared canonical choice among semantically equivalent aliases. Recheck the forward decision. Canonicalization may never erase a meaningful distinction. Do not rely on map iteration order.
- **Uniqueness.** This subset uses disjoint effective rows. If an existing C4 priority rule is imported, first subtract earlier domains as in §4.5.1 and prove preservation of the declared priority behavior. An unordered object set supplies no priority. Ambiguous reachable rows fail admission even if trial parsing could distinguish their bodies.

A local C4 publishes an alternative or a projected slot state according to its result binding. An entry C4 binds a new target and its continuation. Sharing an index requires identical key domains and applicable rows. Replacing one executor with the other additionally requires equal entry identity, results, cursor, bit claims, diagnostics, cost and rollback under §16.

## 5. Independent protocol specifications

### 5.1 Encode specification

EncSpec(P,S,C,X,B) holds iff:
1. X is well-typed for S and satisfies wire-level send-side value constraints;
2. required/forbidden field and oneof conditions required by the wire contract hold;
3. every scalar, enum, length, count and discriminator value is permitted;
4. B has protocol-defined field order, bit/byte interpretation, reserved bits and boundaries;
5. derived lengths and counts agree with emitted content. Adapter assertions are checked by [§4.4.1](#value-bridge).
6. B is permitted by the normative wire meaning of the source contract;
7. canonicalization rules are satisfied if the profile requires canonical output.

EncSpec is a relation, not necessarily a function: a protocol may permit multiple byte encodings. If implementation chooses one canonical encoding, CanonEnc(P,S,C,X,B) is a separately specified subrelation of EncSpec.

### 5.2 Decode specification

DecSpec(P,S,C,B,X,K,R) holds iff:
1. B is a bounded wire sequence and the relevant input region is declared;
2. wire structure is admissible under receive-side wire rules, including dispatch and wire-executable layout conditions;
3. X preserves effective field types, FieldIds, oneof selection, repeated order and physical InstancePaths under §4.7.1.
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

Fix the supported scope, well-formed plan and internally derived environment. Completeness is per input as in [§16.3](#execution-adequacy). Rejection safety, termination, frame integrity and the budget bound apply even when the next charge fails.

## 6. Rejection and error semantics

### 6.1 Error algebra

Use a typed error algebra with at least:
- InvalidSource / ContradictoryOption;
- `UnsupportedRequiredConstruct` at Load and `Unsupported` at a declared execution cut, with distinct stages.
- UnresolvedReference / AmbiguousReference;
- UnresolvableDeclaredDependency;
- InvalidStructuredValue / MissingRequiredField;
- UnknownWireDiscriminator / AmbiguousWireDispatch / ExcessOccurrence / InvalidRemainder / MandatoryInformationError / ConditionalInformationError
- TruncatedInput / OutOfRegion / TrailingInput;
- InvalidLength / InvalidCount / ArithmeticOverflow;
- InvalidConditionState;
- ResourceExhausted(resourceKind);
- InternalInvariantViolation.

Record stage (Load, Encode, Decode or Delegate), class, stable source or node identity, indexed path and absolute bit position when defined. Include the failed resource dimension on exhaustion. A position describes the failing event. It never commits a cursor. InternalInvariantViolation is unreachable under theorem preconditions.

<a id="fault-contract"></a>

### 6.2 Must-accept and must-reject domains

For each direction define:
- A(u) requires success when its execution budget is sufficient.
- R(u) excludes success at every budget.
- U(u) records a support gap. Within a loaded entry, `U_cut` consists of calls whose first terminal decision under sufficient budget selects a declared exclusion. It is a subset of R, disjoint from malformed-input rejection. Require `Unsupported` at that decision. No inference about the excluded suffix follows.

A and R are disjoint. On retained entries the ordinary execution domain excludes `U_cut` and still includes protocol errors and prescribed recoveries. Omitted entry/operation pairs have no callable plan. A supported dispatcher recognizing such a pair must return `Unsupported` at entry. An unknown discriminator follows its own rule. An unresolvable required wire fact blocks Load. No caller Context can supply it. SEMANTIC_ONLY metadata alone causes no exclusion.

**NAS-R08 · RV-02 · Proposed rejection contract.** Fix a well-formed invocation, input u, plan, direction, versioned charge schedule and selection policy. Classify u from the independent source contract. For Load take the source as input and use its validation order. Vary the finite nonnegative budget Q without changing the input extent or policy.

Use the reference schedule without resource cutoffs, ending at success or the first terminal decision f. Let `Need(u,j)` be the componentwise maximum of the [admission requirements](#charge-contract) through event j, including reservations. Include the check that resolves f. Exclude later work. For accepted inputs include final commit. Define `BudgetToFirstFault(u,Q)` by `Need(u,f) ≤ Q` and `BudgetSufficient(u,Q)` analogously through success. These predicates must be derived before observing any implementation result.

```text
∀u,Q. A(u) ∧ BudgetSufficient(u,Q) → Success(allowed observation)
∀u,Q. R(u) → ¬Success
∀u,Q. R(u) ∧ BudgetToFirstFault(u,Q) → Failure(required observation at f)
j = min { i in schedule(u) ∣ Need(u,i) ≰ Q }
j exists → Failure(ResourceExhausted, firstDeficientDimension(j), site(j))
```

For each u,Q in either domain the last rule applies exactly when the set is nonempty. A later protocol violation cannot replace a refused charge. Conversely, a later unaffordable action cannot hide an already determined terminal fault. An authorized local recovery is a charged step along the enclosing path. Mandatory rejection concerns the enclosing outcome after such dispositions. A support gap cannot trigger recovery.

### 6.3 Error precedence and atomicity

**RV-02 · Proposed observable order.** Follow the admitted schedule until a terminal decision. For Load use validation phase, then source order within a phase. Respect dependency order with stable source identity as tie-breaker. A failed Load precludes execution. For deferred receive diagnosis, compare pending protocol faults at the prescribed decision point by bound priority, physical position and stable rule identity. Resolve each admitted step as follows.

1. Check available dependencies and perform checked arithmetic. Reject overflow before forming an address. Check declared lengths and counts against their domains.
2. Check containment. For a read beyond the available input report `TruncatedInput`. Crossing a tighter inner limit reports `OutOfRegion` even when more input exists. If both are crossed, the tighter limit wins, with truncation on equal limits. Report the first excluded bit.
3. Pre-charge the next operation before touching data. On refusal report `ResourceExhausted` at its start. Validate the acquired value only after a successful read. If its check has a separate charge, that charge must also succeed. Run selected children, tail checks and exit checks in order. Never inspect an unselected child to choose an error.

Use the start of the offending field for a value or length-domain error, the first unconsumed bit for unexpected trailing data and the source identity alone for static errors without a wire location. An execution-time missing fact is `InvalidConditionState`. A broken engine invariant cannot describe a malformed input.

For §4.7.1, perform the framing checks with the receive width and available extent. Check terminal residual eligibility by subtraction before forming a child address. Apply value-specific limits only to a selected body. Bind each recoverable event to its originating rule and frame. Strict reports ExcessOccurrence at the excess item start and InvalidRemainder at the start of an invalid tail within a fully available region. Higher-priority protocol faults detectable later require staged diagnostics and a bounded inspection schedule. A failed charge or unsafe extent stops inspection immediately. Never infer a fault from unread bytes.

**Failure atomicity.** Freeze the selected diagnostic before unwind. Restore the failing frame's cursor, region, facts, indices, value and retention marks, staged bytes and ownership masks. A child commit remains reversible by its ancestors. Only a classified recovery can resume from a verified outer boundary. A terminal failure unwinds to call entry and publishes no plan, structured result, retained payload, wire bytes or committed end. Preserve the diagnostic and accounting evidence independently of public trace visibility.

Reserve bounded error storage and the cost of undo before the protected effects. Even the first refused charge has a fixed, allocation-free failure path. After a terminal decision, unwind cannot demand a new charge or replace the cause. Optional diagnostic formatting is outside this decision. A required diagnostic allocation during a still pending receive decision is a normal charged event.

## 7. Resource and termination semantics

<a id="charge-contract"></a>

### 7.1 Budget vector

Separate configured Limits, actual cumulative Usage, peak HighWater, and caller-supplied input/output extents. Do not mix an extent (input length) with consumption (input octets read), or a configured maximum with actual usage.

Use these eight dimensions in the listed order to break simultaneous charge failures. Keep zero for dimensions unused in a stage.
- descriptor_bytes_scanned (Load cumulative usage/limit);
- input_octets_consumed (Decode cumulative usage, bounded by supplied input extent);
- output_octets_written (Encode cumulative usage, bounded by configured output limit);
- max_nesting_depth (peak depth);
- repeat_instances (cumulative count);
- evaluation_steps (cumulative count);
- cumulative_allocated_bytes;
- peak_live_bytes.

LoadLimits, DecodeLimits and EncodeLimits may expose stage-specific views of the same six cumulative and two peak dimensions. Extents are independent facts. A short input violates framing. An insufficient read allowance on an available octet violates the resource contract.

### 7.2 Composition

For the six cumulative dimensions add checked increments. For input and output only charge physical octets newly covered in the current call and direction. A peek and later read of the same octet incur separate work but one input octet. Preserve coverage through rollback. A retry charges work again.

For peak dimensions (maximum nesting depth and peak live bytes), composition uses the maximum concurrent live requirement; sequential siblings do not have their peaks summed, while parent plus active child state is accounted together.

Input/output extents are caller-supplied bounds, not usage counters. A delegated child receives an explicit sub-budget; parent and child accounting reconcile exactly without double counting or omission.

### 7.3 Constructor charges

Every constructor has a fixed entry/dispatch charge, per-field/bit/byte charge where applicable, per-iteration charge for Repeat, child-composition rule, precondition check before exceeding any budget, and defined ResourceExhausted result.

Numerical coefficients are profile/runtime cost-model parameters. Their units and monotonicity are fixed by contract; values must be calibrated and versioned. Formal correctness proves actual usage does not exceed the declared accounting model, not that a machine-time estimate is exact.

**RV-02 · Candidate accounting events.** Count one step per node entry, predicate or reference evaluation, key probe and exit comparison. C1 scalars charge work per bit processed, C2 each child transition, C3 each boundary derivation, C4 each actual selector probe or evaluated guard, C6 one instance per attempted iteration, each message call one live frame, C1 byte sequences work per copied byte and C10 one handoff plus reconciled child usage. Charge a shared action once, even if several nodes observe its result.

**NAS-R08 · Atomic charge.** For one scheduled action, build the complete demand before any debit. For cumulative dimension i use `usedᵢ + heldᵢ + deltaᵢ`. For a peak use `max(highᵢ, liveᵢ + heldᵢ + deltaᵢ)`. Here live denotes current depth or live bytes. Count a delegated reservation only once. Test by checked subtraction against the limit. Account for all holds, including protected cleanup. Arithmetic overflow in a wire expression remains a separate §6.3 error.

- On denial choose the first failing dimension in §7.1. Apply none of this action's increments, reads, writes, allocations or coverage changes. Keep prior successful charges. The comparison itself is covered by the enclosing step or fixed entry check.
- On admission commit the charge before its effect. Release lowers current occupancy only. Preserve cumulative charges and attained peaks on error. A hold reduces availability until released or converted into usage. Never count the conversion twice.
- For C10 cap the child by its reservation. Reconcile reported usage once on success or failure, including parent occupancy at child peaks. Release unused allowance. If usage is unverifiable, stop at the handoff, retain the full reservation as a conservative charge and mark it as an upper bound. Never report an inferred peak as an exact measurement.

### 7.4 Progress and termination

Define a well-founded measure μ over execution configurations, for example:

    μ(config) = (remainingPlanDepth,
                 remainingFiniteCount,
                 remainingRegionBits,
                 remainingWorkFuel)

A recursive transition strictly decreases μ under the relevant lexicographic order, or consumes a finite explicit count. Marker-driven repetition consumes positive bits per successful iteration or decreases another finite measure. A zero-width iteration needs an independently decreasing finite count and explicit permission for empty elements.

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

This is the central reusable composition lemma for Sequence, BoundedRegion, message edges, and Delegate.

### 8.3 Generic plan correctness theorem

For every admitted finite plan, well-formed invocation and budget Q, prove termination, success soundness, rejection safety, frame preservation, atomic failure and componentwise accounting. Apply [§6.2](#fault-contract) to obtain conditional success completeness and exact diagnosis. A failed charge must produce its own specified failure even when there is too little budget to classify the input.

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

Prove Sequence, BoundedRegion, message edges and Repeat preserve local semantics, frame, boundaries, ownership and progress.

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

Compare normalized writable content and required observations separately. An omitted assertion and a matching one can produce identical bytes. Decode cannot reconstruct the caller's assertion history.

Dependencies: T5, T6, explicit normalization and canonicalization relation.

### T8 — Rust refinement

For a pinned Rust revision simulate Load and each admitted Encode/Decode path. Preserve required results, failure stage, class, resource dimension, rule, path and defined position. Relate the restored checkpoint, absence of publication and retained usage, peaks and outstanding reservations on every exit. Prove safety and termination for every budget.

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
3. whether entry C4 preserves registry and continuation observations;
4. exact ordered span coverage/gap and simultaneous-branch ownership rules;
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
- [ ] Verify six additive counters, two peaks, reservation settlement and separate input/output extents.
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
      rejectLoad : S × Fault → Prop,
      rejectWireSend : C × X × Fault → Prop,
      rejectWireReceive : C × B × Fault → Prop,
      resourceBound : C × InputShape × ResourceBound → Prop
    }

`Fault` describes the required terminal diagnosis under [§6.2](#fault-contract), including any permitted refinements. A failed charge has its own operational observation. `ResourceBound` records the eight bounds in [§7.1](#charge-contract), six cumulative and two peak. Input/output extents stay separate.

The fields are relations, not executable callbacks. They are derived from the normative clauses and accepted typed options. The notation C × X × B → Prop is a relation signature, not a total function returning a Boolean computed by the implementation.

### 16.2 Plan denotation

Define PlanEnc(P,D,C,X,B), PlanDec(P,D,C,B,X,K,R), PlanReject(P,D,C,input,error), and PlanResource(P,D,C,input,usage) by structural denotation of the normalized constructors in §3–§4.

MeaningPlan(P,D) contains the wire send/receive, load/send/receive rejection, and resource relations, plus the preserved typed semantic-only metadata. Its execution relations are defined recursively over the finite wire-plan syntax and wire-executable condition semantics. Semantic-only metadata is preserved by a separate lossless mapping; it is not converted into an executable plan node. MeaningPlan is not defined by invoking the Rust interpreter, Go implementation, or the operational Exec relations.

This is a crucial separation:
- MeaningSource states what the protocol/source contract permits.
- MeaningPlan states what the normalized generic language means.
- ExecEnc/ExecDec state how the abstract interpreter executes that plan.
- RustRun states what the concrete Rust program does.

<a id="execution-adequacy"></a>

### 16.3 Operational execution and input completeness

Fix P,D,C and a declared deterministic selection and charging policy. Let `Allowed(d,u)` be the denotational set for direction d and input u. Its elements are B for PlanEnc or triples (X,K,R) for PlanDec. Use the selected canonical subrelation when required. `Run(d,u,Q,o)` relates an invocation to terminal observation o via the §4 transitions and §§6–7. Its successful projections are ExecEnc and ExecDec in §5.3. Do not define Run by selecting from the specification.

```text
∀d,u,Q. ∃!o. Run(d,u,Q,o)
∀d,u,Q,o. Run(d,u,Q,o) → UsageOK(usage(o),Q)
∀d,u,Q,o,y. Run(d,u,Q,o) ∧ success(o,y) → y ∈ Allowed(d,u)
∀d,u,Q. Allowed(d,u) ≠ ∅ ∧ BudgetSufficient(u,Q)
         → ∃o,y. Run(d,u,Q,o) ∧ success(o,y) ∧ y ∈ Allowed(d,u)
```

Read these judgments on the admitted, classified domain. The first line requires a unique terminal observation, including failures. Separately exclude divergent traces by §7.4. The last line quantifies over inputs. It does not require each permitted result to be generated. If two distinct encodings are permitted and the policy always emits the first, both remain in the source and plan relations. The one successful result suffices unless the binding requires the other canonical form. An always-failing execution violates completeness.

T0 retains equality of the full source and plan relations under §16.4. T5/T6 require the judgments above and [§6.2](#fault-contract) on all failures. An optional nondeterministic interpreter claiming every permitted result reachable must prove reverse inclusion separately with per-result costs. No such surjectivity is assumed for V1 or inherited by Rust. T8 simulates the chosen execution, including its charged prefix and unwind.

### 16.4 Exact observational equivalence

ObsEq(MeaningSource(P,S), MeaningPlan(P,D)) means all of the following, with the same profile and contract version. Encode/Decode equivalence is wire-level only; protocol-applicability conditions are not evaluated by the base Codec.

**Encode equivalence**

    ∀C,X,B.
      SourceWireEnc(P,S,C,X,B) ↔ PlanEnc(P,D,C,X,B)

**Decode equivalence**

    ∀C,B,X,K,R.
      SourceWireDec(P,S,C,B,X,K,R) ↔ PlanDec(P,D,C,B,X,K,R)

**Rejection equivalence**

For each rejected input preserve the required diagnostic, indexed path, location and failure effects. Prove this comparison through the terminal decision with its prefix budget. At lower budgets compare the first refused charge against the independent cost schedule. Where only an abstract protocol class is given, pin its refinement. SEMANTIC_ONLY applicability is outside the comparison.

**Semantic metadata preservation**

Every SEMANTIC_ONLY rule and binding in S is preserved in D with the same stable rule/field identity, typed expression, scope, presence relation, and normative reference. Preservation does not imply evaluation or protocol-conformance approval.

**Resource equivalence**

The plan may have a conservative implementation budget, but it must not weaken any protocol/profile hard bound. If exact resource equivalence is not meaningful at the source level, T0 must state a refinement inequality instead:

    PlanUsageBound(P,D,input) ≤ DeclaredProfileLimit(P,S,input)

The inequality direction and units must be fixed. Resource claims cannot be omitted from ObsEq without an explicit scope exclusion.

<a id="quant-observation"></a>
#### 16.4.1 What a cost comparison can refute · PROPOSED

Fix a cost version and initial budget. An observation includes the first refused action and previous successful debits. A single budget that allows one plan to complete but denies its substitute refutes all-budget equivalence. Even equal totals are insufficient if the two schedules debit at different fault boundaries. For one scalar budget, fully funded demands a and b with nonnegative increments distinguish completion from exhaustion at every integer q with min(a,b) ≤ q < max(a,b). Completion here includes reaching a required rejection. This interval does not count differences where both refuse.

The [two-vocabulary measurement](../generic-codec/grammar-coverage.md#measurement) compares illustrative schedules and explicitly projects away some effects. Agreement of the reduced traces does not prove §16.4. Require full refinement only against the chosen new directional source and cost contract. No old Schema or old budget compatibility follows.

<a id="budget-contract"></a>
#### 16.4.2 Which budget must a plan preserve? · PROPOSED

Distinguish a **language choice** from a **plan substitution**. For a fixed Profile, operation and cost version, take the ordered logical requests from the directional source rules in §7, before specialization. Each request identifies its source site, dynamic occurrence, phase, owner, full delta and failure location. The rules use only facts available at that point. Their unit prices and ordering cannot be recovered from the optimized Plan. Bind an explicit version before claiming exact budget equivalence.

For the six-form candidate, retain the §7.3 entry and transfer charges. A reached optional child has a C2 transfer and C4 entry even on absence. Charge its actual test once. Absence consumes no body bytes. A rejected preliminary shape check reaches no later slot. A message edge retains frame and transaction obligations without a separate C8 entry. These are logical costs. An extra implementation lookup cannot change the contract. Its physical work still needs a bound.

Within that version, require §16.4 on **every reachable prefix**, including the budget left to a sibling. For a failed precharge, preserve the failed request, first deficient dimension, previous debits, unwind and publication. No partial effect or refund is allowed. Only a finite internal step with no observable effect or independent resource demand may silently intervene. A conservative bound alone discharges a safety obligation, never this substitution obligation.

Across versions, report directional protocol behavior under sufficient resources separately from budget compatibility. Changing the price of absence requires a new cost decision even if the wire language is unchanged. Do not silently raise a caller limit, shift a check past a fault or compensate on a later path. See [schedule decision](../generic-codec/grammar-coverage.md#budget-choice) and [proof plan](../../verification/formal/formal-verification.md#budget-proof).

<a id="schedule-contract"></a>
#### 16.4.3 Refinement of a physical schedule · PROPOSED

The [logical order](#budget-contract) belongs to the source and cost version. A physical block is a bounded implementation of a sequence of those sites. A dispatch is entry into a handler. Neither a handler boundary nor a cache hit creates a new logical event. Implementations must separately bound their own work and storage.

For one operation, relate source and scheduled states by the next source site and occurrence, phase, pending decision, cursor and ceilings, visible facts, staged effects, checkpoints and §7 ledger. A compressed representation may differ only through a stated projection onto this state. Use the following test at every reachable prefix.

1. A silent transition preserves the projection, performs no input or delegate access and decreases a finite internal bound. It cannot allocate outside the declared accounting contract or disclose a later outcome.
2. The next visible transition matches the same precondition or containment fault, or requests the same vector for the same site. A refusal preserves previously admitted debits. After admission compare the actual effect and ordinary fault in §6.3 order. Advance to related successors.
3. Match both return and unwind under every admitted continuation. Compare field presence, owned spans, values or bytes, release, retained charges, first error and publication. A shared physical entry cannot cause two observations to commit together.

For example, two decisions can use a previously validated shape. A later presence bit cannot become visible if the earlier body fails. If the second decision instead requires a byte owned by that body, an eager joint lookup violates item 1. Keep the separate evidence phases. See [admission](compilation-design.md#ld-schedule) and [simulation](../../verification/formal/formal-verification.md#schedule-proof).

<a id="storage-contract"></a>
#### 16.4.4 Sharing a definition without sharing an occurrence · PROPOSED

A logical node defines an executable rule. A physical header locates its implementation. A field slot binds a declaration within an owner. A use edge supplies the caller-specific binding. A dynamic occurrence additionally has its invocation path and physical index. The header count can change while the logical sites remain unchanged.

Let U expand the immutable tables into ordered, typed occurrences, by following the admitted edges with their bindings. U is a reasoning operation. It does not enumerate repetition counts or allocate a tree at Load. A packed plan is admissible only when U recovers the required source sites, types, imports, exits and dispositions and satisfies the [schedule relation](#schedule-contract) in each direction.

- A literal block carries no authority to resolve a field, select a target or read a frame. Resolve all site-specific identifiers in typed bindings before publication.
- A body template may be shared across different frames when all differences are explicit operands and the template is correct for every admitted binding. Sharing a **bound** body also requires equal effective decisions, including support, delegate, fault and accounting behavior. Otherwise split it.
- An inline leaf keeps its logical identity through owner and slot. Reach it only through the original guard and checkpoint. Preserve its type, bit ownership, precharge, fault site and continuation. An exposed child entry or an independently addressable continuation needs its own representation.
- No mutable cursor, occurrence rank, result, checkpoint or ledger cell belongs to a shared table. Equal storage never implies one access, one debit or one successful validation for two uses.

A child that reads a preceding length from its caller cannot retain the first caller's end. Use a fresh import on every call. If the caller cannot supply it, fail admission of the required binding. See [Load](compilation-design.md#ld-storage) and [proof obligations](../../verification/formal/formal-verification.md#storage-proof).

<a id="residual-contract"></a>
#### 16.4.5 What remains after binding a rule · PROPOSED

A binding fixes the Profile, operation, use path and static imports. Its residual is the work that still depends on invocation facts. Removing a source wrapper, fixing an operand and proving a check redundant are three separate decisions.

For each admitted binding b and reachable prefix p, let D(b,p) contain every legal continuation of that prefix, including resource failures and malformed input allowed at entry. A constant result requires the same result throughout D(b,p). Erasing the action additionally requires identical observations with the action skipped. Apply the [schedule contract](#schedule-contract) at every prefix, including the point of denied payment. A known width leaves a dynamic bounds check. A known true predicate can still have a charge or a failing import. Preserve these events at their original sites. An empty domain needs an independent reachability argument.

A finite relation A(k,s) records whether complete key k and target state s satisfy **one rule**. For predicate q and target presence t, necessary means t implies q. Sufficient means q implies t. Biconditional requires both. Conjoin bindings and preserve the declared choice domain. Multiple allowed states are possible. Missing knowledge is distinct from observed absence. A relation may replace a completed check only if its inputs are available and its ordered failure and charge behavior is recoverable. Choosing a consuming branch earlier requires a separate witness of unique selection or explicit fallback for every reachable partial input. Encode also needs a justified inverse or an explicit supplied key.

Moving applicability data off the execution path preserves its identity, lookup and support status. It cannot supply a structural fact. See [Load](compilation-design.md#ld-residual) and [proof obligations](../../verification/formal/formal-verification.md#residual-proof).

<a id="availability-contract"></a>
#### 16.4.6 When a predicate may control consumption · PROPOSED

A producer publishes a typed fact at a logical checkpoint in a specific occurrence. A consumer is one target binding, operation and decision point. Separate the predicate, the declared presence relation and the authority to choose a wire action. The complete relation in [§16.4.5](#residual-contract) is a comparison oracle. Its existence alone does not activate an assertion in the base Codec.

A demanded fact is available when its producer has completed on **every path reaching that demand**, in the same live instance or through an explicit import. The producer must dominate the demand under the applicable guard. Its result must survive until use. Publication may follow a checked probe whose bounds and address are independent of this decision. Reading a later field to justify its own consumption is circular. A known absence can answer a presence test. It cannot provide a scalar zero. An unresolved dependency is Unknown. At a required decision propagate the original failure or InvalidConditionState/UnavailableDependency. Never select a miss row on that basis.

Evaluate ordered operands on demand. For the proposed strict order, ALL stops on No, ANY on Yes, NOT preserves Unknown. A demanded Unknown stops immediately. Do not issue later loads to resolve it. A guard on a child presence may therefore protect a child value read. A complete-assignment table cannot silently replace this order.

For multiple targets, preserve the ordered vector of decisions. A common gate may replace the vector only if equality holds for all reachable prefixes, including failure and cost effects, or if it routes to a second proven selector. Reusing a rule ID gives no such proof. A previously selected branch can impose an extra constraint without acquiring selection authority. Apply [the loading procedure](compilation-design.md#ld-availability).

<a id="cycles-contract"></a>
#### 16.4.7 Independent evidence for a decision · proposed

A dependency points from a consumer to a required fact. A forward reference compares source positions. A wait arises only when the current action requires a fact that has yet to be published. Keep frame observation, effective presence after disposition, selected value, measured size and final consistency distinct. A later presence test may constrain a complete value without controlling any read.

Fix an operation, invocation, checkpoint and guard. For a proposed first action in a cyclic component, require a witness computed within the current bounds from already committed facts or independent input. Its producers must avoid the actions they justify. For every pair of admissible completions with the same observable prefix and witness, the next authorized action must agree. Include its range, debit point and failure exit. Apply this test at each step. A length can justify taking a slice while leaving its interpretation unresolved. Equal bytes with two source meanings require a declared projection or a restricted domain.

Retain the original relation and its authority at the specified checkpoint. Moving a check past an observable failure needs separate justification. If the relation changes, version the Schema and establish conformance independently. [Load analysis](compilation-design.md#ld-cycles) checks the candidate schedule.

<a id="presence-contract"></a>
#### 16.4.8 Directional presence relations · PROPOSED

Fix an active occurrence, operation and checkpoint. Let Q be a resolved predicate. Let P denote supplied presence on send or effective presence on receive. Let A be the parent path condition. Evaluate the local relation only under A. A skipped child contributes no absence fact outside its declared scope. Raw observation, a selected empty collection, an ignored item and an unresolved import have distinct representations.

A sufficient relation excludes (Q,P)=(1,0). A necessary relation excludes (0,1). Equivalence excludes both. Share the predicate only. Each excluded cell needs evidence for its operation and effect. A permission at Q establishes neither exclusion. A recommendation is not a hard constraint. For a flag-selected body, check P=flag on the active path. Validate forbidden flag values independently. A false body predicate cannot certify its parent.

For a tagged occurrence, first admit and delimit the frame. Apply recognition, ordering, duplicate and syntax policy before publishing an effective value. In the absence of a more specific rule, an optional occurrence contributes no presence diagnosis. A conditional occurrence has independent static triggers R for required and F for forbidden. Missing is R and not P. Unexpected is F and P. Require disjoint triggers or an explicit precedence contract. Do not derive F as the complement of R. Unknown authorizes neither decision. Resolve it at the declared checkpoint or take the declared unavailable path. Run policy at the narrowest authorized boundary. A diagnostic and the action selected by the procedure are separate observables.

Let h range over eligible procedure states compatible with the same structural facts x. The structural projection of a state-dependent permission is the union of permitted shapes over h. It cannot exclude a shape with a compatible witness. Enforce a universal obligation only with evidence across those states. Keep stronger state-specific checks outside the public call. This abstraction does not authorize synthesizing a missing field or guessing a discriminator.

A presence decision alone consumes no input. Charge the declared logical checks once, even on failure. Commit a bounded skip only with a proven end. Otherwise follow existing failure precedence and rollback. No extra lookahead or visible partial output follows from this rule. [Admission](compilation-design.md#ld-presence) · [Proof](../../verification/formal/formal-verification.md#presence-proof)

<a id="joint-contract"></a>
#### 16.4.9 Reachability under a parent contract · PROPOSED

A use site fixes an entry, operation, direction, parent path and item scope. Let D contain admissible states for this site. Let A authorize entering the parent. Let R combine selector, measure, count, value and directional constraints. Let P denote target presence. Evaluate R only on active operands. Define W(b) = {s ∈ D | A(s) ∧ R(s) ∧ P(s) = b}. A repeated descent needs an existing item. An absent parent never supplies a zero payload.

If both W sets have members, keep the decision. If exactly one is empty in a complete domain, specialize at this site. If both are empty, test D ∩ A first. An inactive ancestor and an inconsistent active contract need different findings. If coverage is partial, record the bound and retain the general path. An overapproximation can establish exclusion by emptiness. A sampled witness needs extension to the concrete domain before it establishes protocol reachability.

Keep structural membership, send legality and receive disposition separate. A rejected send value can still have a bounded receive action. No static query moves the cursor or spends an invocation budget. [Joint verification](../../verification/formal/formal-verification.md#joint-proof)

<a id="extent-contract"></a>
#### 16.4.10 Size feasibility and authorized return · PROPOSED

For a fixed operation and entry, let D contain admissible input states and let H be the already authorized observations. Let S be the set of occupied extents under D, in a declared unit. Let K(h) collect the next child return positions compatible with observation h, for h in H. A nonempty S establishes only existence in the model. Direct return requires a single supported cut and identical pre-return effects on all compatible states. When an additional read is authorized, refine h first. If no action is justified, the plan remains unsupported at that use.

For independent consecutive children add sets pairwise. For alternatives use the union over selected arms. For a list repeat the item relation with the decoded count. If two children share a selector, first join on that selector. Independent addition then gives an upper approximation only. Count the whole occupied storage unit once for packed fields. Include outer headers in the parent sum and exclude the prefix from its own measure unless the contract says otherwise.

A region of total length 5 with child widths 2 and 3 has two possible orders. Their size sets coincide. An authorized inner prefix can decide the order. No size test alone permits a lookahead outside the region. See [verification](../../verification/formal/formal-verification.md#extent-proof).

<a id="rebuild-contract"></a>
#### 16.4.11 Equivalence after expansion · PROPOSED

Let D be the retained declarations, V the expansion version and K the execution contract. K fixes direction, admissible imports, logical events, charges, tie order, recovery and commit. Define X(V,D) as a partial expansion to ordered typed relations with stable origins. Require unique bindings and a complete mapping for every observable position. Compare successful load domains as well as rejection, cause and origin for invalid inputs to Load.

For fixed K, relate states by current owner, limits, selected arm, logical continuation, staged value, cursor, budget and diagnostics. Match each visible transition in both directions. Internal transitions must terminate without visible effect. For each input and initial budget compare the first failing request, charged prefix, recovered scope, terminal value or error and publication. At a successful child return quantify over every permitted continuation. Equality of expanded records is sufficient for identical inputs to a deterministic lowering. Equality of behavior across different lowerings requires this simulation. See [RB-P1–P6](../../verification/formal/formal-verification.md#rebuild-proof).

<a id="syntax-contract"></a>
#### 16.4.12 Equivalence of authoring forms · PROPOSED

For a complete typed key k let A(k) be the set of admitted members, including absence as a distinct possibility. A component relation is interchangeable with a finite lookup only when both admit the same members for every k under the same parent and direction. For deterministic selection require exactly one outcome, or a separate disposition for empty rows. Preserve excluded, unknown, ignored and deferred outcomes. Compare the full inverse relation for Encode. A keyed type alone cannot choose among multiple codes for one member.

Let G mean a known guard and P target presence. Sufficiency excludes only G true with P absent. Necessity excludes only P present with G false. An unavailable operand cannot be substituted by false. Equality on known pairs must be extended to acquisition, effect order, recovery and diagnostics before applying the [reconstruction contract](#rebuild-contract). See [SY-P1–P6](../../verification/formal/formal-verification.md#syntax-proof).

<a id="inherit-contract"></a>
#### 16.4.13 Inheritance at a use site · PROPOSED

Let D be optional type defaults, S the site declarations, T the hard type domain, C the set representable by the carrier and P the enclosing permission. For each endpoint choose S when supplied, otherwise D when eligible. An unresolved required endpoint fails admission. Record the selected source. Call the resulting declared interval I. For a supported use the effective lengths lie in I ∩ T ∩ C ∩ P. The intersection is a necessary filter. It cannot settle an incompatible format or demonstrate that every included length is attainable.

For each supported caller compare expansion against its own explicit reference. Require equal field identity, source-sensitive guards, bounds and continuation. A type shared across callers may have disjoint allowed intervals. A local specialization may narrow a default without changing another caller. A changed default invalidates dependent expansions even if the type name remains stable. Extend this relation to first error, paid prefix and rollback by the [reconstruction contract](#rebuild-contract).

<a id="surface-contract"></a>
#### 16.4.14 Surface equivalence · PROPOSED

For a versioned syntax s, let N_s map a checked declaration to a typed partial parameter map, or to a diagnostic. The map distinguishes missing, explicit zero, false and explicit suppression. Let H retain host module, type, field identities, presence, grouping, reservations and order. Let R resolve defaults and references under the same profile and policy versions. Compare H and R(N_s) by stable field identity. Check provenance separately. Raw extension bytes, file spans and generated helper types can differ.

For legal inputs require equal bindings, residual obligations and conflicts. For rejected inputs require a mapped cause and owner before publication. An earlier compiler rejection may refine a later admission error. Test that correspondence separately. If descriptor decoding discarded a duplicate, no function of that descriptor alone can distinguish the two sources. Require source evidence for such a guarantee. Execution equivalence still requires [directional simulation](../../verification/formal/formal-verification.md#surface-proof).

<a id="bit-contract"></a>
#### 16.4.15 Static bit layout relation · PROPOSED

Compare the explicit and inferred records at a common origin. For each field and active branch require the same carrier identity, authorization predicate, ordered bit indices, read and write masks, value mapping, fixed-bit policy and event ownership. Equal width or equal union of masks is insufficient. Swapping two adjacent flags preserves both and exchanges their values. Retain source presence independently of effective equality.

For a carrier x, mask M and aligned value v, a write yields (x AND NOT M) OR (v AND M) within the carrier width. Writes commute on disjoint masks. This says nothing about commuting checks, errors or charges. For overlapping masks require mutually exclusive active writers or a separately justified alias contract. A shorter active parent truncates authorization. It never changes slot allocation. See [BT-P1–P6](../../verification/formal/formal-verification.md#bit-proof).

<a id="scalar-contract"></a>
#### 16.4.16 Erasure of scalar abbreviations · PROPOSED

Fix a version, resolved registry, use path and direction. Compare each normalized field by identity, host presence, effective role, value predicate with unit, ordered wire intervals and masks, selector, guard, extent, delegation, recovery and ordered charge sites. Retain source attribution separately. Define erasure only for [admitted inputs](compilation-design.md#ld-scalar).

For an inferred C with predicate g, the local satisfaction test is `present ⇔ g` in each admitted direction. O supplies no such equation. Keep independent framing and reception rules. If an operand is unavailable, preserve the original dependency or failure exit. Never substitute false. For a packed optional Boolean distinguish absence from a present zero and keep the allocated slot fixed.

The target is equality of the observable trace for each input and initial budget. Compare ordered attempts, consumption, value or output bytes, remaining resources, first error with path and offset, and publication or rollback. Equal declarations alone leave composition and runtime refinement open. See [SC-P1–P6](../../verification/formal/formal-verification.md#scalar-proof).

<a id="rel-contract"></a>
#### 16.4.17 Equivalence of rule associations · PROPOSED

Fix a closed registry, source version, direction and occurrence path. Let J be the partial join from a typed field use and rule kind to a rule, and T the partial relation from an effective selector and active predicates to a member with its payload type. Admission requires uniqueness on the supported domain. Compare J including undefined entries and the ordered rule payloads. Compare T including fallback, no match and unresolved evidence as distinct outcomes.

Under [admission](compilation-design.md#ld-rel) require equal J, equal T, identical bounds, masks, measurement origins, repetition, presence and event schedules. Decode must choose the same authorized extent and action. Encode must verify the supplied arm, key and measured extent independently. Preserve raw unknown keys where required. Apply [ordered trace equality](#scalar-contract) to success and failure. Equal payload types alone cannot identify a member. See [RL-P1–P6](../../verification/formal/formal-verification.md#rel-proof).

<a id="field-contract"></a>
#### 16.4.18 Conservativity of field defaults · PROPOSED

Fix version, direction, guard, use path and parent region. Let E denote [Load expansion](compilation-design.md#field-load). Its result includes host identity, domain rule and readiness, source including absence, repetition, effective size domain and unit, position, boundary, alias, choice code and existing [associations](#rel-contract). Retain documentary origins in a separate diagnostic map. For type domain A and occurrence restriction B, the active domain is A ∩ B. An occurrence may replace only designated defaults. It cannot widen hard constraints or promote unknown boundaries to executable ones.

If E agrees at each reachable use and child plans, order, error priority and charge points agree, require DecSpec(V) = DecSpec(W) and separately EncSpec(V) = EncSpec(W) under every equal budget. Observe decoded values, presence, end and disposition. Observe the accepted input domain and encoded bits for supplied inputs. For both compare first error, path, remaining resources and visible state on failure. Compare corresponding locations through the source map. Text offsets may vary. Metadata agreement checks only some premises.

<a id="keys-contract"></a>
#### 16.4.19 Observable equivalence after key substitution · PROPOSED

Fix support domain, version, direction and occurrence path. Let R map original IDs to rule bodies and readiness. Let N map valid symbols to original IDs. For every reference k require R(N(k)) to select the same row as the original reference, including its full target and boundary. Distinguish unbound and bound but unready. A key alone never changes origin. Retain role, guards, list restrictions, order, aliases, outer span and direction in the [field projection](#field-contract).

Given equal occurrence projections and composition order, and child plans preserving the state relation, require separate simulations of Decode for each input prefix and Encode for each supplied structure. Compare authorization, value or output bits, end, disposition, first error and budget at each step. Preserve the specified visible state on failure. Two catalogues may assign the same number to different rules. Equal widths cannot justify sharing their evaluation results.

<a id="rg-contract"></a>
#### 16.4.20 Reference closure and active domains · PROPOSED

Let `J(r)` be ordered role-bearing references and `P(r)` the set of type publications. Fix version, imports, occurrence, supported domain and budget. Require equal original identities, payloads, readiness, `J(r)` and `P(r)` after reconstruction. Fields and rules form a many-to-many relation. Require uniqueness only for functional roles. Equal endpoints cannot collapse two execution steps.

Let `A` denote a reached active list and `n` its regional item count. Evaluate the parent and indicators first. Skip SIZE on inactive paths while still checking illegal residue. For active paths check `lo ≤ n ≤ hi`, count mapping, boundaries and progress. Presence with zero items requires a parent or indicator witness. Absence and clear must encode distinctly.

[Migration equivalence](../../verification/formal/formal-verification.md#rg-proof) retains the old domain. Protocol amendments must identify newly accepted inputs and expected outcomes separately. On the remaining common domain compare values, bytes, remainder, failure prefix, error order, budget and commit state.

<a id="rp-contract"></a>
#### 16.4.21 Activation, retention and local failure · PROPOSED

Fix direction, parent region, selector evidence, external contracts and budget. Let `n` count actual items and `k` retained items. Successful decode satisfies `0 ≤ k ≤ n`. Where an empty sequence triggers clear, require parent presence and `n = 0`. The fact that `k = 0` is insufficient. Encode checks input cardinality against the send domain. Receive skips cannot widen it.

Claim observational preservation under inactive substitution only if both plans have equal selection, boundaries and cost on this path and the substituted child is never read or executed. Replacing early rejection with entry into a local path changes support and diagnostics. Record these differences separately from migration equivalence.

<a id="cu-contract"></a>
#### 16.4.22 Selected alternatives without payloads · CU · PROPOSED

Refine the Variant result in [§4.5](#choice-key). Let k be the complete key of this instance, r its uniquely selected row and p the cursor after the selector header. A declared unit row has the fixed projection `(r.CaseId, ())`. It produces one logical value without a child plan or BranchId. The payload ends at p. Retain the raw key. Optional absence, unavailable evidence, empty bytes and receiver discard do not produce this projection. Unavailable evidence retains its dependency error.

| Case | Decode | Encode |
|---|---|---|
| Explicit empty member | Set member presence | Require that selection. Derive the key only with a unique inverse or a declared canonical send key |
| Independently retained key | Record the row with the payload slot unset | Require independent key evidence and an unset slot. Reject conflicts, extra payload or default zero without evidence |
| Receive interpretation or discard | Interpret the raw key by row or revert staged values in the authorized scope and advance to its certified end | Check the send domain independently. Reject receive-only keys |

First check header ownership, bounds and selection. Charge logical selection, value projection and covered header work for a unit row. It performs no payload access or external call. Reject positive fixed extent without authorized tail handling. The region owner charges suffixes and skips. Keep §7 diagnostic order and rollback on failure. Fidelity requires a recoverable raw key. After receive loss, claim only the declared observational equivalence. Never resend an all-ignored list as a clear request.

<a id="jr-contract"></a>
#### 16.4.23 Joint reachability · JR · PROPOSED

Fix occurrence s, message direction d, operation o and instance i. A requires present ancestors, active alternatives and valid list indices. B requires consistent shared slices, representable lengths, counts and region bounds. N interprets raw key k only under explicit receive rules. G denotes the guard of row r.

`Reach(r,s,d,o) ⇔ ∃ i,k,value. A ∧ B ∧ G(r,s,d,o,N(k),value)`

Quantify within the supported domain. An inactive instance reads no key. An active instance requires a unique row or explicit miss action. A candidate table hit satisfies only part of the conjunction. Keep unknowns when procedure premises are missing. Contradictions require conflicting constraints. A reachability witness needs a consistent parent chain, wire image and actual consumption.

Encoding first checks the transmit domain and inverse key evidence. Decoding keeps the raw key and interpretation. Require byte round trips only in the faithful domain with complete evidence and no ignores or normalization. Otherwise verify effective values and dispositions separately. Neither ignore nor failure may commit partial children.

<a id="ot-contract"></a>
#### 16.4.24 Open types and disposition · OT · PROPOSED

Fix an active instance under [joint selection](#jr-contract). Let D be representable keys in this object set, K defined keys, R reserved keys and X other explicitly forbidden or specially handled keys. Resolve overlaps first. Open candidates are at most `D ∖ (K ∪ R ∪ X)`. Defined keys lacking current support remain in K. Return a capability diagnostic or perform the specified receive action under an explicit contract.

Let p start the item and e be its end established independently from a trusted header and parent region. Skip only with authority and `p < e ≤ parentEnd`. A successful skip sets the cursor to e, omits the item from the effective value and preserves raw diagnostics. Without e propagate to the region owning an independent boundary. Never infer e by speculative parsing of a sibling.

Reserved keys cannot become unit rows. Reject on send without output commit. Select receive disposition by role. For a whole optional region discard all its staged members. Preserve siblings and costs incurred. Declaration migration must preserve complete observations on identical inputs. Record inputs affected by disposition changes separately.

<a id="oc-contract"></a>
#### 16.4.25 Observational equivalence for object rows · OC · PROPOSED

Let `resolve(scope,key)` return a unique object row or an explicit disposition. Establish the boundary before applying the action. Local ignore retains consumption, raw count, occurrence history and budget charges. Withdraw the effective item. Report an unresolved boundary to the ancestor that owns it. Never guess a synchronization point from later bytes.

Compatibility compares type, value, presence, consumption, output and structured errors. Prove normalization idempotence and sibling isolation separately for receive changes. Require canonical encoding only for effective values satisfying send preconditions. See [proof obligations](../../verification/formal/formal-verification.md#oc-proof).

<a id="ub-contract"></a>
#### 16.4.26 Scoped binding and effective end · UB · PROPOSED

Let `E` be the verified bound of the current instance. Give a list the whole remainder only when no consuming step follows on the active path. With an independent bound `B ≤ E` the loop consumes only up to `B`. Complete the logical block even after zero iterations. Execute each enabled successor once. Item cardinality and framing are independent obligations. See [proof plan](../../verification/formal/formal-verification.md#ub-proof).

<a id="pe-contract"></a>
#### 16.4.27 Single consumption and receive projection · PE · PROPOSED

Given a verified interval `[p,E)`, disabled steps act as identity. An enabled carrier uses `p` as local origin. Advance once after all slices. A variable step returns the verified end `q`. The next operation starts at `q`. A child cannot consume successor bytes. Empty operations follow finite control edges. Each iteration must advance or strictly decrease a bounded measure.

Let `R` be the decoded structure and `P(R)` the result of receive disposition. Verify the skip extent before applying policy. Account for bytes scanned and skipped. Excluding ignored items from a retention quota requires specification support. Require value round trips only on the shared canonical send domain. A lossy projection cannot recover the input bytes. See [obligations](../../verification/formal/formal-verification.md#pe-proof).

<a id="es-contract"></a>
#### 16.4.28 Observational equivalence for generated programs · ES · PROPOSED

Let `D` be resolved declarations, `A` protocol facts and `C(D,A)` the generated program. Reference semantics interprets types directly. Compose subinterpreters using the [region contract](#pe-contract). Require equal observations for identical inputs, directions and budgets on paths with sufficient evidence.

Read observations include structure, alternatives, presence, unconsumed suffix and resource use. Write observations include measurement, bytes and resource use. Failure observations include category, first source, offset and absence of partial commits. Allow bijective renaming of generated symbols. Normalize omitted widths only where independent evidence supplies the same width. Preserve distinct scopes, receive dispositions and errors.

If the same input admits two local partitions, require independent boundary evidence or mark the path unsupported. Shortest, longest and first success cannot establish uniqueness. See [verification](../../verification/formal/formal-verification.md#es-proof).

### 16.5 Admissible and rejected domains

Define:

    WireValueAdmissible(P,S,C,X) := ∃B. SourceWireEnc(P,S,C,X,B)
    WireAdmissible(P,S,C,B) := ∃X,K,R. SourceWireDec(P,S,C,B,X,K,R)

Define `MustRejectEnc(P,S,C,X,e)` and `MustRejectDec(P,S,C,B,e)` independently of successful relations. They forbid success for all budgets. They require e or its declared refinement when the budget covers the deciding prefix under §6.2.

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
2. Interpreter adequacy requires soundness and per-input completeness under §16.3, plus the failure and accounting laws of §§6–7 for all budgets.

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
4. **Layout depends on the Profile.** Prove coverage and mutual exclusion for overlapping alternatives. Reject unowned gaps and simultaneous writers.
5. **Error precedence remains proposed.** Check §6.3, simultaneous limit priority and deferred receive decisions against each applicable Profile and API before freezing them.
6. **Resource units are specified but coefficients are not.** The formal cost model can prove accounting consistency only after the unit and charge policy are versioned; it cannot prove a wall-clock performance target.
7. **Delegate is conditionally compositional.** The generic theorem must state the delegated codec's assumptions and must not claim correctness of an unverified delegate.
8. **Rust refinement remains a separate open design decision.** The source-level verification method, supported subset, exact compiler assumptions, and TCB have not been selected.
9. **Axiom audit completeness is external to this document.** The 375-declaration NAS inventory and 18 omitted explicit audit entries remain a separate NAS proof-repository remediation; this design PR does not modify that repository.
10. **The universal quantifier is profile-bounded.** “Any Schema” means any finite, well-formed SourceContract expressible in the accepted profile, not arbitrary protocol syntax or unknown wire-affecting options.

The next review must challenge these definitions with counterexamples, not merely confirm that all headings are present. At minimum, use: a shared-octet field pair; an optional field whose condition depends on a later field; a length prefix with overflow/truncation; a marker repetition that can make zero progress; an ordered layout with a hole and an overlapping conditional segment; an unknown discriminator; an unknown wire-affecting custom option; and one delegated region. Each example must be classified as accepted with a derivation or rejected with a specified rule and stage.

**Disposition remains PROPOSED — NOT FROZEN.** The document is now detailed enough for a substantive mathematical review, but the open decisions and counterexample review above are mandatory before translating the full grammar into Lean.


## 18. Counterexample review: concrete classifications

The following cases are mandatory review witnesses. They test whether the proposed rules decide difficult inputs without relying on implementation intuition. The examples are schematic; protocol-specific acceptance still requires a normative clause and source-option mapping.

| Case | Concrete shape | Required classification | Rule that decides it | Required observable result |
|---|---|---|---|---|
| Shared octet, disjoint fields | Field A owns bits [0,3); field B owns [3,8) of the same octet | Accept if both ranges use the same declared absolute coordinate frame and their bit ownership is disjoint | ordered layout/Primitive ownership | Both values recovered; writes to one range preserve the other range |
| Shared octet, overlapping fields | A owns [0,4); B owns [3,8) and both are active | Reject simultaneous primary writers at Load | MaskPartition | ContradictoryLayout/OverlappingOwnership; no plan is emitted |
| Mutually exclusive overlap | A and B overlap physically but their guards are statically proven mutually exclusive and the branch contract selects exactly one | May accept only if the exclusivity proof and branch ownership are part of the plan contract | Choice + ordered layout | Exactly one branch executes; no simultaneous write/read ownership |
| Optional field depends on a later field | Field X presence depends on flag Y, but Y occurs later in wire order | Accept only with a declared bounded pre-read, shadow value, or deferred check before commit; otherwise reject at Load | Presence dependency availability | No speculative optional consumption; missing/unknown dependency is not treated as false |
| Length multiplication overflow | Prefix n is valid in its own field but n × unitScale exceeds the declared arithmetic range | Reject before child execution | BoundedRegion checked arithmetic | ArithmeticOverflow at Decode/Encode; no child reads/writes |
| Truncated length region | Prefix declares a child region ending beyond parent.end | Reject at Decode before entering child | BoundedRegion parent containment | TruncatedInput/OutOfRegion; no successful partial child value |
| Zero-progress marker repetition | Child returns success with the same cursor and marker remains absent | Reject the plan at Load if no other finite decreasing measure exists; if discovered dynamically, fail rather than loop | Repeat progress premise | NonProgress/InvalidCount; bounded termination |
| Empty fixed-count elements | FixedCount(n) with n finite and child consumes zero bits | Not automatically a termination failure: allowed only if the protocol contract permits empty elements, n is bounded, and each iteration decreases remaining count | Repeat finite-count rule | Exactly n distinct InstancePaths; budget charges n iterations |
| ordered layout hole | Declared segments leave a gap in the parent region | Accept only if gap policy explicitly defines reserved constant, preserved input, opaque retention, or permitted unconsumed remainder; otherwise reject | ordered layout coverage/gap policy + parent TailPolicy | No implicit zero-fill or silent discard |
| Unknown discriminator | Selector bytes map to no branch | Reject at Decode; never select a default branch unless the source contract explicitly defines one | Choice unknown-selector rule | UnknownOrAmbiguousSelector at selector boundary |
| Unknown wire-affecting option | Descriptor contains an unrecognized custom option that may alter field layout or presence | Reject at Load | UnknownOptionPolicy | UnsupportedRequiredConstruct/UnknownWireOption with source location |
| Bounded delegation | Delegate receives [a,b), returns success after consuming only [a,c) where c < b and no remainder policy exists | Reject delegated result | InterfaceContract exact-consumption rule | DelegateBoundaryMismatch; parent does not commit |
| Opaque preservation | A C1 byte sequence receives [a,b) and retention policy is Preserve | Accept bytes as uninterpreted data, without claiming inner validity | C1 bytes | Exact bytes and length preserved; no delegated semantic claim |

### 18.1 Consequences of the witnesses

1. **Shared-octet correctness is bit ownership, not byte ownership.** Two fields may share an octet if their bit sets are disjoint. Byte-level disjointness would be too strong; unqualified overlap would be unsound.
2. **Forward conditions are an availability problem, not a Boolean-expression problem.** The grammar must state when a fact becomes known and how a pre-read/deferred check is bounded and reconciled with ordinary field order.
3. **Length validity has two separate checks.** The arithmetic result must fit its declared integer domain, and the resulting region must fit its parent. Passing one does not imply the other.
4. **Termination and zero-width semantics are not identical.** A finite fixed count can terminate even when each element is zero-width, but that may still be prohibited by protocol semantics or resource policy. Marker-driven repetition requires positive progress or another decreasing measure.
5. **ordered layout holes are semantic.** They must be classified as reserved, preserved, opaque, or intentionally unconsumed. “The cursor skips it” is not a specification.
6. **Opaque and delegated bytes remain distinct.** C1 preserves uninterpreted data; Delegate transfers a bounded region to another semantic contract.

These witnesses do not close the open profile decisions in §14. They define the questions a reviewer must answer and the consequences of each answer.

## 19. Review disposition after counterexample pass

This pass finds the proposed model structurally capable of classifying the listed cases, but several classifications remain conditional on profile choices: ordered layout gap policy, mutually exclusive branch proof, empty fixed-count element legality, exact error precedence, and Delegate's interface trust contract.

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

In particular, do not treat the current equations as sufficient merely because they are quantified. The review must resolve cursor/addressing consistency between Primitive and Sequence, exact parent cursor behavior for BoundedRegion/Choice/Repeat, selector and presence fact acquisition, termination on malformed remainders, ordered layout branch/gap/ownership semantics, root output coverage, resource units/accounting, and the actual DescriptorSet-to-plan mapping.

The semantic proposal remains PROPOSED and NOT READY for implementation. Lean translation, T0–T8 proof completion, and selection of a universal Rust verifier/TCB are not prerequisites for the engineering-design review, but the complete generic design and explicit Owner authorization are mandatory before any Rust implementation.
