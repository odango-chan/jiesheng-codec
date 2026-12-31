# Core Formal Model Design — Typed Domains and Independent Semantics

**Status:** design proposal for review; not an accepted/frozen specification  
**Date:** 2026-12-28  
**Target:** protocol-neutral Jiesheng Codec in Rust; NAS first, PFCP second  
**Related:** `formal-verification.md`, `schema-contract.md`, `Agent.md`, `../traceability/TRACEABILITY.md`, `../reviews/AUDIT-2026-12-28.md`

## 1. Purpose and decision boundary

This document turns the first audit findings into a concrete design for the *shape* of the formal model. It does not implement Lean definitions and does not freeze the final CoreSyntax constructor set. Its immediate purpose is to remove the known modeling ambiguities before anyone writes more theorem modules or ports the Go implementation to Rust.

The formal model must answer five different questions without circularity:

1. **What does the source protocol description mean?** This comes from the versioned Schema contract and independently interpreted protocol clauses.
2. **What normalized plan does Load produce?** This is a source-to-plan preservation question.
3. **Which values and byte strings are valid?** Encode and Decode have separate, independent domains and observations.
4. **What must be rejected, and what resources may be consumed?** Failure, error stage, boundaries, cost and termination are part of the contract.
5. **Does the concrete Rust program implement that model?** This is a separate refinement theorem over exact source paths.

Go remains a useful behavior reference and differential-test oracle for known cases. It is not the semantic authority, and a Go-oriented Lean theorem is not a Rust refinement theorem.

## 2. Semantic dependency graph

The intended proof dependency is:

```text
Protocol clauses + versioned DescriptorSet + typed custom options
                         |
                         v
                SourceContract S
                         |
             LoadSpec / Load relation
                         |
                         v
                NormalizedPlan D
                         |
       independent plan semantics / CoreSyntax
             /           |             \
            v            v              v
        EncSpec        DecSpec       Reject/Resource
            \            |              /
             \           v             /
              generic constructor + composition proofs
                         |
                         v
                Rust refinement relation
                         |
                         v
            NAS adapter conformance (first)
                         |
                         v
            PFCP adapter conformance (second)
```

Each arrow is a proof obligation. In particular, a theorem about a hand-authored CoreSyntax tree cannot be counted as a Load theorem unless the source descriptor and the actual loader output are connected to that tree.

## 3. Typed domains: eliminate ambiguous representations

The current `CodecModel.lean` uses `List Nat` for wire bytes and `List (Nat × Nat)` for messages. Those are too weak: a byte can be greater than 255, a field has no declared type or stable descriptor identity, and absent/present-zero/unknown are not represented distinctly.

The replacement model should use the following abstract domains. The exact Lean encoding (structures, inductives, `Fin`, `Array`, or finite maps) remains an implementation choice, but the invariants below are mandatory.

### 3.1 Wire and positions

- **Octet:** a value in the closed range 0–255, represented by `Fin 256` or an equivalent type with a proved range invariant.
- **Wire:** a finite ordered sequence of Octets. There is no implicit modulo conversion from Nat to Octet.
- **BitPos:** a non-negative bit coordinate into a Wire. The canonical formal coordinate is MSB-first, where bit position 0 is the most-significant bit of octet 0.
- **OctetPos:** a byte coordinate. Conversion between OctetPos and BitPos is explicit and proved; it is never inferred from an unlabelled Nat.
- **Region:** a half-open interval `[start, end)` in BitPos, with `start ≤ end ≤ wireBitLength`. A child region must be contained in its parent.
- **Cursor:** a position plus its active region. Every successful primitive states the exact cursor transition. Failed operations do not silently advance it.

Use bit positions as the canonical internal unit because NAS contains bit-level fields. Public APIs and protocol adapters may expose octet consumption where appropriate, but conversion and alignment conditions must be explicit. The decoded observation must state whether the consumed end is bit-aligned.

### 3.2 Stable field and rule identity

A field cannot be identified only by an arbitrary Nat. Use stable identities tied to the source contract, for example:

- source file / descriptor identity;
- fully qualified message name;
- Protobuf field number and name;
- custom rule/extension identity where a wire rule is not identical to a Protobuf field;
- contract and Schema version.

A normalized `FieldId` must retain provenance back to this source identity. Repeated runtime instances additionally need an instance path/index; a schema field identity is not a runtime instance identity.

Rule IDs, region IDs, branch IDs and delegation interface IDs must be distinct typed identities, not interchangeable Nats.

### 3.3 Typed values and presence

Use a typed value algebra derived from Protobuf field descriptors (unsigned/signed integer, boolean, enum, bytes, text if supported, nested message, repeated collection, and oneof selection). Do not encode every field as an untyped integer pair.

Presence and evaluation knowledge are separate:

| State | Meaning | Must not be confused with |
|---|---|---|
| Absent | The field is not present in this message instance | Present with zero/default |
| Present(value) | The field is explicitly represented, including zero/default | Absent |
| Known(value) | A condition dependency has been evaluated and its value is available | Merely declared in the Schema |
| ExplicitlyAbsent | A condition dependency is known not to be present | Unknown |
| NotYetAvailable | A dependency exists but cannot be evaluated at this point | False / absent |
| ExternalInputMissing | A required call-context fact was not supplied | A protocol field omission |
| Malformed/Contradictory | Supplied data violates the source or runtime contract | A normal value state |
| Unsupported | The requested source construct is outside the declared engine language | Malformed wire input |
| ResourceExhausted | A valid operation cannot proceed within the supplied budget | Unsupported semantics |

Malformed, unsupported and resource-exhausted are outcomes/errors, not values in the decoded message.

The condition evaluator must be at least three-valued (true / false / unknown), with the reason for unknown retained. A missing external input must not be converted to false. A malformed contradiction must not be treated as unknown.

### 3.4 Context and maps

The current association-list context permits duplicate keys while lookup silently selects the first. Replace it with a finite map or an association list carrying a proved uniqueness invariant. Each key has a declared type and provenance. Distinguish:
- protocol-message facts;
- lexical scope facts;
- explicit caller-supplied invocation context;
- loader-time static facts.

These namespaces must not accidentally shadow or satisfy one another.

## 4. SourceContract and Load semantics

### 4.1 SourceContract

The source model must represent at least:

- DescriptorSet identity, version and source provenance;
- message and field identities, types, cardinality, explicit presence and oneof membership;
- meaningful declaration/layout order;
- all typed custom options/extensions that can affect wire meaning;
- protocol registry/dispatch metadata;
- protocol clause references and interpretation version;
- unknown options, including whether they are wire-affecting or required to interpret a declared construct.

Unknown wire-affecting metadata must fail closed. It cannot be discarded during parsing or normalization.

### 4.2 Load relation

Define a relation (or a total function plus a separately specified result relation):

`LoadSpec(S, D, result)`

where `S` is a SourceContract and `D` is an immutable NormalizedPlan.

The successful relation must require:
1. every source field/rule that affects wire meaning is represented in the plan;
2. stable identity and provenance are preserved;
3. types, presence, oneof membership, ordering and custom-option meaning are preserved;
4. all references resolve according to the declared scope rules;
5. all regions, offsets, widths, lengths and dispatch selectors are well-formed;
6. every constructor is in the declared supported language;
7. unsupported or contradictory required semantics are rejected rather than omitted.

State Load soundness and completeness separately:

- **Load soundness:** if Load succeeds with plan D, D denotes the same wire-relevant meaning as S.
- **Load completeness:** if S is well-formed and every required construct is supported under profile P, Load can produce a corresponding D.

The proof must not define source meaning by executing the Rust or Go loader. Source and plan interpretations are independent.

### 4.3 Source-to-plan preservation

Define `MeaningSource(S)` and `MeaningPlan(D)` independently. The preservation theorem should establish observational equivalence for the declared protocol semantics, not merely structural similarity between descriptors and syntax trees.

At minimum, compare:
- accepted Encode values and permitted bytes;
- accepted Decode bytes and decoded values;
- consumption boundaries and retained information;
- rejection classes/stages for unsupported or contradictory source constructs;
- resource-relevant structural bounds where the source contract constrains them.

A real DescriptorSet vertical slice is required before declaring T0 complete.

## 5. CoreSyntax: a small typed grammar with explicit semantics

The final grammar should be minimal and compositional. The following is a candidate semantic inventory, not a commitment to the current Lean inductive constructors.

| Semantic family | Required meaning | Static obligations |
|---|---|---|
| Primitive field | Fixed-width bits/octets, bounded integer, signedness and byte/bit order | Width/range, coordinate and region bounds |
| Sequence | Ordered composition of child operations | Deterministic order and cursor composition |
| Bounded region | Child execution within an explicit parent-derived region | Unit, origin, header inclusion, overflow and exact/trailing policy |
| Choice | Discriminator/oneof/guard-selected branch | Selection uniqueness or explicit priority/equivalence |
| Presence | Mandatory/optional/conditional with direction-specific rules | Dependency availability and absent-vs-zero semantics |
| Condition | Typed expression over declared facts | Type correctness, dependency set and unknown behavior |
| Repetition | Fixed/count/marker/boundary-bounded repetition | Finite bound or strict progress measure |
| Placement region | Anchor plus ordered segments in a declared coordinate frame | Coverage, disjointness/ownership, widths and bounds |
| Nested message | Child plan under a parent region and instance identity | Parent containment and scope correctness |
| Opaque bytes | Preserve uninterpreted bytes without claiming inner semantics | Explicit length and boundary |
| Delegation | Transfer a bounded payload to a separately specified codec/interface | Interface contract, exact boundary and receipt/result semantics |
| Dispatch | Select a message plan from explicit selector/header facts | Registry uniqueness and unknown-selector rejection |

Two pairs in the current skeleton require a deliberate decision rather than accidental duplication:

- `bitfieldPlacement` and `absolutePlacement`: unify them if both are one field placed in a coordinate frame; retain distinct constructors only if their operational semantics or proof obligations differ in a way that cannot be represented by a typed coordinate-frame parameter.
- `opaquePreserve` and `delegatedBoundary`: these are not automatically duplicates. Opaque preservation treats bytes as uninterpreted data; delegation invokes another codec under a contract. Keep them separate unless a formal counterexample shows equivalent observations.

Every constructor must define, independently for Encode and Decode:
- input/output value relation;
- region and cursor transition;
- condition/presence dependencies;
- failure/rejection behavior;
- progress and resource charge;
- composition rule;
- source custom-option mapping.

A constructor is not specified merely because it appears in an inductive type.

## 6. Independent operation specifications

Define the protocol-level specification independently from the engine's execution relation.

### 6.1 Encode

`EncSpec(P, S, C, X, B)`

means: under profile P, source contract S, invocation context C and structured value X, the protocol permits encoding exactly to wire B.

The relation must define:
- admissible value types and field identities;
- required/forbidden fields and direction-specific presence;
- value ranges and enum/oneof constraints;
- permitted byte order, bit order and layout;
- length/count values and all derived fields;
- whether multiple wire representations are permitted;
- observable output and any canonical encoding rule.

### 6.2 Decode

`DecSpec(P, S, C, B, X, K, R)`

means: under the same independent protocol contract, bytes B may be decoded as value X, with consumed end K and retained information R.

It must define:
- admissible wire inputs;
- exact region/consumption boundary;
- absent vs present-zero vs unknown semantics;
- repeated ordering and instance identity;
- handling of unknown/reserved/unsupported values;
- retained/skipped information where contractually observable;
- whether trailing bytes are permitted by the enclosing contract.

Decode must not be defined as “whatever Encode can produce”. Encode and Decode domains may differ.

### 6.3 Engine execution relations

Define separate operational relations over the normalized plan:

- `ExecEncode(D, C, budget, X, outcome)`
- `ExecDecode(D, C, budget, B, outcome)`

These describe the formal engine semantics, not Rust yet. They must not call the implementation.

Then prove:

- **Encode soundness:** every successful ExecEncode outcome satisfies EncSpec.
- **Encode completeness:** every value in the explicitly declared admissible Encode domain has at least one permitted encoding and the engine can produce a permitted result within budget.
- **Decode soundness:** every successful ExecDecode outcome satisfies DecSpec, including exact consumed end and retained information.
- **Decode completeness:** every wire input in the explicitly declared admissible Decode domain is accepted and decoded according to DecSpec within budget.

Completeness is always relative to a declared profile, supported constructor set, context and budget. Never state “all NAS” without fixing those domains and versions.

## 7. Rejection semantics

Define a separate `RejectSpec` rather than treating any returned error as success.

It must distinguish at least:
- invalid/contradictory DescriptorSet or custom options (Load stage);
- unsupported required constructor/option (Load stage);
- missing required invocation context;
- malformed/truncated/out-of-bound wire input;
- invalid structured value for Encode;
- unknown/ambiguous discriminator or branch;
- arithmetic overflow;
- resource budget exhaustion;
- internal invariant failure (should be unreachable for a well-formed plan and valid call).

For each class, specify:
- whether rejection is mandatory or permitted;
- earliest required rejection stage;
- observable error category;
- cursor/consumption behavior;
- whether partial output is observable (default: no successful partial output);
- error precedence when multiple faults coexist.

The proof must include both must-accept and must-reject witnesses. An always-rejecting engine is not complete; an always-accepting engine is not sound. A model theorem must not be discharged vacuously by an empty supported domain.

## 8. Resource and termination semantics

Keep resource cost and termination separate, but compositional.

The budget dimensions should cover at least descriptor bytes, input octets, output octets, nesting depth, repeated items, evaluation steps and allocated bytes. For each constructor define its charge and how child charges compose.

- Additive dimensions (for example total evaluated steps or allocated bytes) need an explicit cumulative composition rule.
- Peak dimensions (for example maximum nesting depth) need a max/stack-depth composition rule, not an accidental sum.
- Input/output size dimensions are constrained by actual input/output and must not be returned as all-zero constants.
- Budget checking must happen before an operation can exceed the declared limit or expose partial success.

Define a well-founded progress measure for recursive/nested/repeated execution. Each repeated iteration must either consume a finite declared count, consume a strictly positive amount from a bounded region, or decrease another explicit well-founded measure. A marker-driven loop that can succeed without progress is not admissible.

The formal resource model must specify the outcome when a budget is insufficient. It must not claim whole-runtime termination from Lean totality over an unrelated finite-list helper.

## 9. Trace and observable result

A trace is useful only if its observations are defined. Specify which of the following are contract-visible:
- successful bytes or decoded typed value;
- exact consumed end and its unit;
- retained/unknown data;
- error class and stage;
- resource usage or budget exhaustion;
- partial output/side effects (preferably prohibited).

Do not make internal step numbers part of the protocol contract unless required. Trace safety must be a predicate over concrete events, not `True`.

## 10. Rust refinement boundary

After the abstract model and a minimal Rust vertical slice are stable, define representation relations for:
- Lean Octet ↔ Rust `u8`;
- Lean Wire ↔ Rust byte slice / owned buffer;
- BitPos/Region/Cursor ↔ Rust cursor and bounded slice;
- FieldId/typed values/presence ↔ generated Protobuf and runtime value representation;
- BudgetVec ↔ Rust budget counters;
- formal outcomes/errors ↔ Rust result/error enums.

For each public Rust entry point and reachable constructor path, prove or explicitly leave unproved:
- returned success simulates the formal execution relation;
- returned error satisfies RejectSpec and error mapping;
- no out-of-bounds access, integer overflow or panic on declared inputs;
- no successful partial output on failure;
- resource charges and termination satisfy the declared contract.

A Go theorem or Go/Rust differential test may guide the proof but does not discharge this relation.

## 11. Design closure order (implementation is out of scope)

The model is intended to guide the complete generic Codec design. It is not a plan to implement or prove one constructor at a time.

Complete the design in this order:

1. **Source baseline:** inspect the existing full NAS DescriptorSet, typed options, rule registry, identity, and readiness evidence.
2. **Base domains:** define bounded octets, typed identities, typed values, presence/knowledge states, unique contexts, positions, regions, and budgets.
3. **Complete constructor inventory:** specify Primitive, Sequence, BoundedRegion, Length, Count, Choice, Presence, Condition, Scope, Repeat, Placement, Nested, OpaqueBytes, Delegation, Dispatch, and Load.
4. **Constructor contracts:** define typed parameters, Load checks, independent Encode/Decode behavior, errors, boundaries, ownership, resource use, and progress.
5. **Composition:** specify all required pairwise and nested interactions. Include shared discriminators, conditional fields, repeated scopes, trailers, delegated payloads, and failure propagation.
6. **Schema mapping:** map every existing NAS wire-affecting option and rule payload to CoreSyntax. Classify lossless normalization, generic gaps, delegation, unsupported rules, and actual Schema defects.
7. **Protocol-neutrality check:** inventory PFCP independently. Identify reusable semantics and genuine gaps without importing NAS assumptions.
8. **Rust contract:** define public APIs, plan representation, per-call state, ownership, errors, budgets, concurrency, and module responsibilities. Do not write Rust production code.
9. **Whole-design review:** check mathematical consistency, examples/counterexamples, cross-document references, and implementation completeness. Resolve findings before design freeze.

Lean theorem development and Rust refinement proofs are later assurance activities. They are not the current design task and do not authorize an early implementation slice.

The existing NAS DescriptorSet is a real conformance fixture. A selected NAS message may be used as a worked design example. It is not a reason to hard-code that message or to start implementing it before the whole-design gate.


## 12. Exit criteria for this design

This design is ready for independent review when:

- all domain types and invariants are specified;
- SourceContract and Load soundness/completeness are formalized;
- CoreSyntax constructor inventory is closed and duplicate concepts justified;
- EncSpec and DecSpec are independent and non-vacuous;
- RejectSpec specifies must-accept/must-reject behavior and error observations;
- ResourceSpec defines actual charges, budget outcomes and progress;
- every constructor and required composition has concrete valid, invalid, and boundary examples;
- the existing NAS DescriptorSet and its wire-affecting options/rules are mapped to CoreSyntax, with all gaps classified;
- PFCP has an independent preliminary inventory and reuse/gap analysis;
- the future Rust API and runtime responsibilities are derivable without inventing semantics;
- all cross-document definitions and references are consistent;
- an independent reviewer accepts the complete engineering design.

**No theorem-prover completion claim is made by this document.** Its purpose is to validate the logical structure of the engineering design. Lean translation is optional future assurance. It is not a prerequisite for design review or acceptance.


## 13. Second-pass review amendments — 2026-12-28

The author-side technical cross-check is recorded in [REVIEW-2026-12-28.md](../../engineering/verification/reviews/REVIEW-2026-12-28.md). It is not an independent third-party review. The current proposal remains **CHANGES REQUIRED** and is not frozen.

The amendments below are mandatory constraints for the next revision:

### 13.1 Normative semantics and generic theorem scope

The normative protocol clauses are the semantic authority. The DescriptorSet is a machine-readable representation of those rules; Load translates it into a normalized Plan. Neither Go nor Rust behavior may define protocol validity.

The central correctness theorems must quantify over all finite, well-formed source contracts/plans whose constructs are within the frozen supported profile. A new message using existing constructors must not require a new hand-authored Lean theorem. Its Schema is checked by the generic Load/profile theorem's preconditions and generated conformance checks. A genuinely new semantic construct requires a new constructor semantics and proof. Protocol-standard interpretation remains evidence-backed, but it is not a bespoke engine proof per message.

### 13.2 Bounded wire domain and coordinates

The canonical wire domain is a sequence of bounded octets (for example `Fin 256`), not `List Nat`. Existing `List Nat` results remain arithmetic/model evidence until a range-preserving bridge is proved for both Encode and Decode.

The formal coordinate model must define:
- a canonical absolute bit coordinate;
- explicit octet-relative, segment-relative and placement-local coordinate frames;
- conversion functions and inverse/bounds theorems;
- bit order within an octet independently from byte order across octets.

A bare `Nat` must not silently represent coordinates in different frames.

### 13.3 Load and protocol adapter direction

The neutral generic core must not import CIoT/NAS/PFCP-specific modules. Protocol-specific extraction, DescriptorSet fixtures and instance conformance modules depend on the neutral core, never the reverse.

A hand-authored descriptor snapshot proves only properties of the snapshot. T0 requires a source-artifact-to-formal-SourceContract-to-actual-Load-output relation and a generic preservation theorem. The selected CIoT vertical slice is a validation witness, not the theorem's quantifier.

### 13.4 CoreSyntax constructor closure

Before freezing the constructor set, define each constructor's Encode, Decode, reject, cursor/region, resource and composition semantics. Resolve whether bitfield placement and absolute placement are one constructor with typed coordinate frames or distinct operations; likewise distinguish opaque preservation from delegated decoding by their observable contracts. The grammar must be the smallest closed language required by the Schema contract, not a transcription of current implementation branches.

### 13.5 Rust refinement method

T8 is not implementation-ready until the proof method and trusted computing base are specified. The design must name the supported Rust subset/edition/toolchain, unsafe policy, overflow/panic semantics, slice/index/aliasing/allocation model, contract mapping to the Lean execution relation, verifier assumptions and exact-source binding. Tests and bounded checks are supporting evidence, not a general source-refinement theorem.

### 13.6 Context uniqueness

The current association-list context representation can contain duplicate fact IDs while lookup returns the first. The final model must use a finite map or prove unique keys at construction, and must separate protocol, lexical, Load-time and caller-supplied fact namespaces.

### 13.7 Theorem inventory and audit coverage

At NAS consolidated commit `e87ce8adf53550152b2f3858e69aecd599a373fd`, 88 Lean modules contain 375 theorem declarations. The current workflow explicitly axiom-audits 357; 18 declarations are not individually included. See [LEAN-THEOREM-INVENTORY.md](../../engineering/verification/inventories/LEAN-THEOREM-INVENTORY.md). This is an audit-coverage gap, not evidence of false results. The next CI improvement should generate the full theorem list and audit all declarations automatically.

**Freeze gate:** do not translate the complete CoreSyntax into Lean or claim T0–T8 closure until the above amendments are incorporated, all theorem signatures and assumptions are inventoried, and an independent reviewer accepts the revised design.


## 14. Quantified theorem contracts — the no-per-message proof boundary

This section turns the project objective into explicit theorem contracts. It is a **design-level contract**, not Lean implementation and not a freeze of the current CoreSyntax. Names below are obligation names, not committed Lean identifiers.

### 14.1 Domains and relations

Let:
- P be a versioned protocol profile with a finite supported CoreSyntax constructor set;
- S be a SourceContract containing a DescriptorSet, typed custom options, registry metadata and normative provenance;
- D be a normalized immutable Plan;
- C be an explicitly typed invocation context;
- X be a typed structured value;
- B be a bounded Wire (sequence of Octets in 0..255);
- K be the consumed end in the declared coordinate unit;
- R be contractually retained information;
- Q be a multi-dimensional resource budget.

The semantic relations are independent:
- MeaningSource(P,S) is derived from normative protocol clauses and the reviewed source contract;
- MeaningPlan(P,D) is defined by the formal CoreSyntax semantics;
- EncSpec(P,S,C,X,B) defines permitted Encode behavior;
- DecSpec(P,S,C,B,X,K,R) defines permitted Decode behavior;
- RejectSpec defines mandatory rejection classes, stages and observations;
- ResourceSpec defines per-constructor charges, budget composition and progress.

No relation above may be defined by calling Go or Rust implementation code.

### 14.2 T0 — generic Load soundness and completeness

SourceWF(P,S) means that source identity/provenance is valid; all wire-affecting metadata is represented; all required constructs belong to the supported profile; references, scopes, lengths, regions, conditions and dispatch rules satisfy the static contract; and no unknown required wire-affecting option is silently discarded.

PlanWF(P,D) is the corresponding normalized-plan well-formedness relation.

**T0-Sound (universal):**

```text
forall P S D,
  ProfileOK(P) and SourceWF(P,S) and Load(P,S) = Ok(D)
  implies PlanWF(P,D)
      and ObsEq(MeaningSource(P,S), MeaningPlan(P,D))
```

**T0-Complete (universal):**

```text
forall P S,
  ProfileOK(P) and SourceWF(P,S)
  implies exists D,
    Load(P,S) = Ok(D)
    and ObsEq(MeaningSource(P,S), MeaningPlan(P,D))
```

**T0-Reject:** if a required source construct is unsupported, a wire-affecting option is unknown, or source metadata is contradictory, Load returns the specified error and does not produce a weakened Plan.

ObsEq compares Encode domain/output, Decode domain/value/consumed end/retained data, rejection classes/stages and source-constrained resource bounds. Structural equality of descriptor fields is insufficient.

### 14.3 T1 — well-formedness, support and fail-closed behavior

- **T1-WF:** every successful Load result satisfies PlanWF.
- **T1-Support:** every Plan node is in the declared profile and has a complete constructor contract; no required node is downgraded to opaque or ignored without explicit source semantics.
- **T1-Reject:** every source-level contradiction or unsupported required construct is rejected at the earliest specified stage. Conversely, a well-formed supported source is not rejected merely because it is unfamiliar to the implementation.

These require nonempty accepted and rejected witnesses. “Always reject” cannot satisfy completeness; “always accept” cannot satisfy soundness.

### 14.4 T2–T4 — generic constructor and composition theorems

For every constructor c in the frozen profile, prove its local Encode, Decode, reject, cursor/region, progress and resource contracts under explicit well-formedness premises.

- **T2-Primitive:** bounded Octet/Wire operations, bit and byte order, typed coordinate conversions, range checks, cursor transitions, and preservation of unowned neighboring bits.
- **T3-Composition:** if child plans satisfy their contracts and their declared regions/ownership conditions compose, the composed sequence/region/placement plan satisfies the corresponding contract. Include nested and repeated constructors only with explicit parent bounds and a well-founded progress measure.
- **T4-Rules:** condition/presence, length/count and scoped-reference evaluation is deterministic under typed, available dependencies; unknown facts remain unknown; invalid or ambiguous references reject as specified.

A proof for one fixed field layout is a lemma instance, not the universal constructor theorem.

### 14.5 T5 and T6 — independent whole-plan Decode and Encode

**T5-Decode-Sound:**

```text
forall P S D C Q B X K R,
  Loaded(P,S,D) and ContextWF(P,D,C) and BudgetOK(Q,B)
  and ExecDecode(D,C,Q,B) = Success(X,K,R)
  implies DecSpec(P,S,C,B,X,K,R)
```

**T5-Decode-Complete:**

```text
forall P S D C Q B,
  Loaded(P,S,D) and ContextWF(P,D,C)
  and BudgetSufficient(Q,B) and DecodeAdmissible(P,S,C,B)
  implies exists X K R,
    ExecDecode(D,C,Q,B) = Success(X,K,R)
    and DecSpec(P,S,C,B,X,K,R)
```

**T6-Encode-Sound:**

```text
forall P S D C Q X B,
  Loaded(P,S,D) and ContextWF(P,D,C) and ValueAdmissible(P,S,C,X)
  and ExecEncode(D,C,Q,X) = Success(B)
  implies EncSpec(P,S,C,X,B)
```

**T6-Encode-Complete:**

```text
forall P S D C Q X,
  Loaded(P,S,D) and ContextWF(P,D,C)
  and BudgetSufficientForEncode(Q,D,X) and ValueAdmissible(P,S,C,X)
  implies exists B,
    ExecEncode(D,C,Q,X) = Success(B)
    and EncSpec(P,S,C,X,B)
```

If multiple permitted encodings exist, the engine chooses one allowed by the declared canonicalization policy. Decode and Encode are independent; neither is defined as the inverse of the other. Each requires positive, negative, truncated/boundary and unsupported witnesses.

**T5-Reject:** for every input classified by RejectSpec as malformed, truncated, out-of-region, ambiguous or unsupported at Decode time, ExecDecode returns the required error class/stage and the specified cursor/consumption observation. It must not return a successful partial value.

**T6-Reject:** for every structured value classified by RejectSpec as prohibited, ill-typed, out-of-range or missing required context at Encode time, ExecEncode returns the required error class/stage and exposes no successful partial wire output.

The must-reject domains must be disjoint from the admissible domains under the explicit contract. Where multiple faults coexist, the contract fixes error precedence; the theorem must not select whichever error is easiest for the implementation.

### 14.6 T7 — conditional round-trip and canonicalization

Round-trip theorems are derived corollaries, not the primary correctness definition.

- **Value round-trip:** for X in the Encode-admissible domain, Decode(Encode(X)) returns the contractually normalized value, with the specified consumed end and retained data.
- **Wire round-trip:** for B in the Decode-admissible canonical-wire domain, Encode(Decode(B)) returns B only when the protocol contract requires a unique canonical representation.
- Where the protocol permits multiple representations, prove semantic equivalence rather than byte identity.

The premises must explicitly state compatible Encode/Decode domains, context, profile, budget and normalization relation. Do not claim unconditional Decode(Encode(X)) = X or Encode(Decode(B)) = B.

### 14.7 T8 — Rust source refinement

For a pinned Rust source revision r, define representation relations Rep_r between formal and concrete inputs, plans, values, contexts, budgets and outcomes.

- **T8-Encode/Decode-Refinement:** for every public entry point and reachable constructor path, concrete Rust execution simulates the abstract execution relation and therefore satisfies the independent EncSpec/DecSpec/RejectSpec.
- **T8-Safety:** on declared inputs, no out-of-bounds access, integer overflow, invalid memory access, data race or panic is possible except where the API contract explicitly exposes a recoverable error.
- **T8-Resource:** concrete resource counters respect ResourceSpec and the supplied budget; recursion/repetition terminates under the proved progress measure.

The theorem is bound to the exact source commit, compiler/toolchain, target, feature flags and verifier configuration. The trusted computing base is documented. Unit tests, fuzzing, Kani bounded checks and Go differential tests are supplementary evidence, not substitutes for this refinement relation.

### 14.8 The no-per-message theorem

The core correctness theorem is universally quantified over S and D, not specialized to a message name:

```text
forall P S D,
  ProfileOK(P) and SourceWF(P,S) and Load(P,S) = Ok(D)
  implies GenericPlanCorrect(P,S,D)
```

GenericPlanCorrect is the conjunction of T0–T7 under the constructor contracts of the supported profile. T8 is added only after Rust refinement is established.

Adding a message that uses existing constructors therefore requires:
1. a new SourceContract/DescriptorSet instance and normative traceability;
2. generated or executable checks that the instance satisfies SourceWF and the supported-profile preconditions;
3. positive/negative/boundary conformance vectors and independent field-level expectations;
4. recorded Load and runtime results.

It does **not** require a new hand-authored Lean theorem about that message. The universal generic theorem already quantifies over it. A new proof obligation is created only when the source requires a constructor or semantic rule outside the frozen profile, or when a protocol-specific claim is not reducible to the already-verified source contract.

### 14.9 Non-vacuity and evidence gates

Every theorem family must demonstrate:
- at least one nonempty accepted case;
- at least one required rejected case;
- boundary cases at lower/upper limits and parent-region edges;
- an explicit budget-sufficient case and budget-exhausted case where resources apply;
- a counterexample test for every excluded assumption;
- no placeholder predicate equal to True, zero-cost implementation, or always-rejecting operation standing in for semantics.

These theorem contracts are ready for mathematical review, not proof implementation. Their definitions, constructor set, assumptions and source-to-plan relation still require independent acceptance.


## 15. Detailed semantic contracts

The constructor-by-constructor mathematical definitions, operational judgments, coordinate and region laws, Load preservation, independent Encode/Decode relations, rejection/error semantics, resource accounting, progress measures, generic composition theorem, T0–T8 contracts, and explicit open decisions are now specified in [semantic-contracts.md](../../engineering/language/semantic-contracts.md).

That document is the detailed semantic companion to this design proposal. It supersedes informal summaries where it gives a more precise contract, but it remains **PROPOSED — NOT FROZEN**. In particular, the supported Protobuf subset, placement coverage policy, exact error precedence, numerical cost model, delegated-codec trust boundary, and Rust verification method still require decisions and independent review. Do not translate the whole grammar into Lean or begin production Rust implementation on the strength of this proposal alone.


## 16. Detailed design example — Wire, Primitive, Sequence

The detailed low-level contract is [wire-primitives-design.md](../../engineering/architecture/wire-primitives-design.md). Use it as one worked example when checking the consistency of the complete CoreSyntax. It does not define an implementation sequence or authorize Rust work. It explicitly distinguishes NAS descriptor coordinates (one-based octet, LSB-numbered bit) from internal zero-based MSB-first BitPos, defines bounded operations and the 64-bit numeric scope of the initial slice, and separates contiguous Sequence from positioned Placement.

Review this design example for logical consistency and concrete examples. Do not start a Rust prototype until the complete generic design is accepted.


## 17. Existing NAS Schema and model preservation

The model must be evaluated against the existing NAS Schema baseline in ca-schemas, not against a newly invented NAS description. See architecture.md §14 and schema-contract.md §13 for the pinned commit, DescriptorSet identity, current coverage, and limitations.

The source-to-model relation must account for every wire-affecting custom option and rule payload. A source item may be represented directly or normalized losslessly. It may be explicitly delegated or rejected when unsupported. It must never be silently discarded or weakened.

A missing generic semantic construct is a generic design issue. It is not automatically a Schema defect. A Schema change is proposed only after proving that the protocol requirement cannot be represented by the existing metadata plus lossless normalization and composition. Preserve the current NAS Schema by default.
