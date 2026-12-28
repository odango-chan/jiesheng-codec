# Generic Codec Design Derivation: From Protocol Requirements to Schema, CoreSyntax, and ProfilePlan Instantiation

[English](derivation-and-instantiation.md) · [简体中文](derivation-and-instantiation.zh-CN.md)

**Status: PROPOSED — derivation workflow; not globally reviewed, accepted, or frozen**  
**Scope:** Jiesheng generic binary Codec. NAS is the first full analysis target. PFCP is an independent cross-protocol validation target.  
**Ownership:** This document owns the end-to-end derivation workflow: how protocol requirements become Schema descriptions, how those descriptions lower to generic syntax, and how concrete messages instantiate into ProfilePlans. It does not redefine Schema, CoreSyntax, or NAS rule semantics.

---

## 1. Why this document exists

The current design set separately records architecture, Schema input contracts, NAS source inventories, grammar classifications, NAS mappings, CoreSyntax semantics, and formal proof goals. It does not yet present one coherent derivation path connecting them.

Earlier work proposed C1–C11 and began defining constructor semantics, composition, and T0–T8 proof goals. That order can make the eleven constructors appear to be fixed premises, with NAS rules subsequently fitted into them.

The reasoning must run in the opposite direction:

1. Extract required wire behavior from protocol standards.
2. Derive the description capabilities needed to express that behavior.
3. Determine whether the Schema language can express those requirements without loss.
4. Derive generic constructs and composition rules from the Schema descriptions.
5. Instantiate concrete message definitions into ProfilePlans.
6. Independently define and validate the Encode/Decode behavior of those ProfilePlans.

Until sufficiency is established, C1–C11 are a **candidate constructor set**, not an accepted complete grammar. Completed inventory mapping does not establish grammar sufficiency. Defining each constructor locally does not establish correctness of all compositions.

## 2. Design objects and terminology

Keep these objects distinct:

| Object | Meaning | Main question |
|---|---|---|
| Protocol standard | Normative source for messages, fields, wire encoding, conditions, boundaries, and meaning | What does the protocol require? |
| Protocol requirement model | Structured requirements, constraints, direction, scope, and provenance extracted from standards | How are requirements recorded completely and unambiguously? |
| Schema language | Protobuf Descriptors, typed Custom Options, Registry, and related machine-readable description mechanisms | How can requirements be represented? |
| Protocol Schema instance | Concrete messages, IEs, fields, and rules described using the Schema language, such as NAS | What does this protocol Schema actually say? |
| CoreSyntax Grammar | Constructor set, typed parameters, well-formedness, and composition rules | Which generic expressions are permitted? |
| CoreSyntax IR | Protocol-neutral intermediate representation after lossless Schema lowering | How is the source description normalized? |
| ProfilePlan | Immutable compiled and instantiated execution plan for concrete messages/values, with resolved references and parameters | What is the execution structure for this concrete message? |
| Execution semantics | Independent Load, Encode, Decode, Reject, and Resource contracts | How must a ProfilePlan behave? |
| Runtime | Rust engine that executes the contracts | Does the implementation refine the independent contracts? |

Important distinctions:

- Protobuf is the basis for Schema description and structured values. It is not the NAS/PFCP wire format.
- NAS Schema is an instance of the Schema language. It is not CoreSyntax.
- CoreSyntax is a generic intermediate grammar. It is not a concrete NAS message ProfilePlan.
- A ProfilePlan is a compiled result with concrete message identity, parameters, references, boundaries, and provenance. It is not another hand-authored protocol definition.
- Encode and Decode have independent contracts. Round-trip success is not a substitute for defining either contract.

## 3. End-to-end derivation

```
Protocol standard / version / profile
              |
              v
A. Protocol requirement extraction and classification
              | requirement IDs, clauses, direction, boundaries
              v
B. Schema description language
              | Protobuf types + typed Custom Options + Registry
              v
C. Concrete protocol Schema instance
              | NAS messages, IEs, fields, rules, layouts
              v
D. Load compilation and lossless normalization
              | type checks, reference resolution, provenance
              v
E. CoreSyntax
              | generic constructors and composition
              v
F. Message/value instantiation
              | concrete parameters, scopes, dispatch, boundaries
              v
G. Immutable ProfilePlan
              |
              +---------------------+
              v                     v
           Decode                 Encode
              |                     |
              v                     v
        Wire -> Value          Value -> Wire
              +----- independent contracts -----+
```

There are three distinct transformation boundaries:

1. **Standard to requirement model:** protocol analysis and standards review. The output is traceable requirements, not protocol behavior guessed from Protobuf.
2. **Schema to CoreSyntax:** Load compilation/lowering. The output is normalized protocol-neutral syntax. Wire-relevant semantics must be preserved; otherwise Load rejects the source.
3. **CoreSyntax plus concrete definition to ProfilePlan:** message instantiation. Reusable syntax is bound to concrete message/field identities, references, parameters, and scopes to produce an immutable executable plan.

An implementation may perform the latter two steps within one Load operation. The design contracts and acceptance evidence must still distinguish them.

## 4. Stage A: Extract requirements from protocol standards

### 4.1 Do not infer the protocol from existing Schema fields

Requirement analysis starts from the applicable protocol standard, version, and profile. Existing Schema, Go Codec behavior, and test samples are objects to be checked or supporting evidence; they do not replace the standard.

Each requirement should record at least:

- stable Requirement ID;
- standard document, version, clause, and applicability;
- message/field/IE identity;
- send direction, receive direction, or bidirectional requirement;
- wire representation: width, bit/byte order, field order, identifier, length, count, and boundary;
- presence and branch conditions and their fact dependencies;
- repeat, nesting, Placement, shared-bit, and retention requirements;
- invalid input, unknown value, missing information, and error behavior;
- whether it affects byte boundaries, value interpretation, information preservation, or only upper-layer semantics;
- current evidence, unresolved interpretation, and status.

### 4.2 Requirement categories are not constructor categories

First classify protocol behavior without assuming a constructor count. At minimum, inspect these dimensions:

| Requirement dimension | Typical questions |
|---|---|
| Atomic representation | How are bits, octets, integers, enums, and reserved constants represented? |
| Order and regions | What determines field order? Who bounds a child region? |
| Branching and identification | How are messages, IEs, oneofs, or alternate encodings identified? |
| Presence and conditions | When is a field mandatory, optional, or forbidden? When are condition facts available? |
| Repetition and collections | How are counts determined? Are items ordered, repeatable, or reorderable? |
| Position and sharing | Are fields sequential? Do fields share an octet or bits? |
| Nesting and scope | Which message instance, ancestor, or repeated item does a reference identify? |
| Retention and delegation | Must unknown/uninterpreted content be preserved? Where is the handoff boundary? |
| Cross-field constraints | What consistency, exclusion, or pairing relations apply across fields? |
| Resources and progress | What bounds, progress measures, and termination rules apply? |

One protocol requirement may involve several dimensions. One dimension may require a composition of generic constructs. The classification is for understanding requirements, not for declaring a constructor.

### 4.3 Stage A output

Produce a protocol requirement ledger and classification. Every requirement must cite a standard source or be explicitly marked unresolved. An existing Schema field does not prove that the requirement was transcribed correctly.

## 5. Stages B/C: Schema language and protocol instance

### 5.1 Two separate levels

The Schema language is the description mechanism. It includes:

- Protobuf messages, fields, enums, types, and structural relationships;
- typed Custom Options;
- versioned registries and rule payloads;
- rule references, provenance, and generation/validation conventions.

A protocol Schema instance uses that mechanism to describe one protocol's concrete content: messages, IEs, fields, formats, rules, and layouts.

Review these questions separately:

- Can the Schema language express this class of protocol requirement?
- Does the current NAS Schema use those capabilities correctly?
- Does the concrete Schema omit, conflict with, or ambiguously state any protocol requirement?
- Is the issue a missing generic description capability or a defect in this protocol instance?

### 5.2 Minimum completeness of the Schema description

Every wire-relevant fact must be represented as typed, traceable metadata or explicitly rejected at Load. Coverage includes:

- field identity, carrier type/representability, direction-specific Encode/Decode value domains, conditional guards, and explicit Presence;
- declaration order and structural relationships;
- wire width, bit/byte order, identifiers, and formats;
- length, count, prefix/trailer, and measured region;
- condition expression, direction, dependencies, and fact-availability time;
- Choice/oneof/selector;
- Repeat termination, direction-specific element cardinality, operational iteration limits, and progress;
- Placement, anchors, bit masks, and ownership;
- Nested, Scope, and references;
- unknown/opaque retention and Delegate contract;
- standard provenance, Schema version, Registry version, and original source information.

Wire optionality must not be inferred from Protobuf optionality. Protocol boundaries must not be guessed from field types or remaining bytes.

### 5.3 Policy for the existing Schema

Map and review the existing Schema before rewriting it. Propose a minimal Schema change only when a normative requirement cannot be represented by the current description plus lossless normalization. Review the change separately, including its standard clause, affected metadata, compatibility, and migration impact.

## 6. Stage D: Compile Schema into CoreSyntax

This is the boundary from protocol description to the generic engine.

### 6.1 Compiler responsibilities

Load compilation must:

1. Read the DescriptorSet, typed options, Registry, and version information.
2. Preserve unknown option data and provenance, or reject when relevant information has been lost or cannot be classified.
3. Establish stable identities for messages, fields, IEs, rules, and repeated instances.
4. Check types, value domains, rule payloads, and reference targets.
5. Resolve rule dependencies, direction, Scope, and fact availability.
6. Lower source descriptions into normalized CoreSyntax.
7. Check static constraints for boundaries, ownership, branch exclusivity, repeat progress, and resources.
8. Preserve source locations, standard clauses, Schema versions, and rule IDs.
9. Produce CoreSyntax IR, then instantiate Profile/message entries into a ProfilePlan; any stage failure returns a typed, source-locatable Load error.

Load must not guess, discard unknown fields, silently apply defaults, or weaken conditions merely to succeed.

### 6.2 Source-item handling

Every wire-affecting source item receives one handling classification. Source correctness is recorded independently; see §15.3.

| Disposition | Meaning |
|---|---|
| Direct | Directly represented by an existing CoreSyntax constructor or parameter |
| Normalize | Represented through deterministic, lossless normalization |
| Generic gap | Existing constructs and their composition cannot express it; a generic extension must be justified |
| Delegate | Content is handled by an external contract with explicit length, boundary, ownership, and error interface |
| Unsupported | Explicitly rejected at a specified stage; not claimed as supported |

The existence of an option type, a resolvable rule ID, or successful Load is not sufficient evidence of runtime support.

### 6.3 Lowering correctness

Each lowering rule records:

- source input and preconditions;
- target CoreSyntax structure;
- preserved facts, order, boundaries, bit ownership, and value domains;
- new or derived facts and their provenance;
- Decode and Encode interpretations;
- failure conditions and rejection stage;
- positive, negative, and boundary examples;
- Requirement IDs, Schema source locations, and target node IDs.

A lowering must not merge distinct valid source semantics into one target behavior without an explicit equivalence argument.

## 7. Stage E: Derive and review generic CoreSyntax

### 7.1 Candidate C1–C11

The current candidates are listed below. This is a review starting point, not an accepted sufficiency result.

| Candidate | Constructor | Requirement area currently targeted |
|---|---|---|
| C1 | Primitive | Atomic bit/octet/value representation |
| C2 | Sequence | Ordered composition and state threading |
| C3 | BoundedRegion | Length, regions, and boundaries |
| C4 | Choice | Branch selection |
| C5 | Presence | Conditional occurrence |
| C6 | Repeat | Lists, counts, and repetition |
| C7 | Placement | Positioning, shared bits, and region ownership |
| C8 | Nested | Nested structures and instance scopes |
| C9 | OpaqueBytes | Retention of uninterpreted bytes |
| C10 | Delegate | External structural delegation |
| C11 | Dispatch | Message/IE identification and dispatch |

Whether these constructs should be split, merged, parameterized, or extended must be decided from requirements and composition counterexamples.

For example, cross-field consistency may be a zero-consumption assertion at a Sequence scope boundary rather than a new wire-layout constructor. An optional IE collection is not solved merely by naming Repeat and Dispatch: ordering, reordering, duplicates, unknown items, original-order retention, and projection into structured fields must also be specified.



#### C1–C11 and the proposed two-plane model

C1–C11 remain the names of the current execution candidates. They must not be read as ASN.1 abstract types. The target correspondence is owned by [semantic-contracts.md](semantic-contracts.md) §2.7.11.

| Candidate | Current execution responsibility | Target model interpretation |
|---|---|---|
| C1 Primitive | Read/write one typed carrier within a bounded region | TypeExpr leaf plus PrimitiveEncoding WirePlan |
| C2 Sequence | Ordered cursor/state composition | Sequence(Component*) plus SequenceLayout where the wire layout is contiguous |
| C3 BoundedRegion | Establish and enforce a child boundary | Region WirePlan; child TypeExpr remains unchanged |
| C4 Choice | Select and execute one alternative | Choice TypeExpr plus ChoiceLayout selector/branch mapping |
| C5 Presence | Conditionally execute or omit a child | Component.PresenceSpec plus parent-layout inclusion rule |
| C6 Repeat | Iterate elements under termination/cardinality/limits | SequenceOf TypeExpr plus SequenceOfLayout |
| C7 Placement | Position segments and enforce bit ownership | Placement WirePlan over existing Components |
| C8 Nested | Enter a bounded child and isolate its instance scope | TypeRef or inline composite TypeExpr plus bounded child plan and InstancePath |
| C9 OpaqueBytes | Preserve uninterpreted bounded bytes | OctetString TypeExpr plus opaque retention/interpretation policy |
| C10 Delegate | Invoke an external codec on an exact bounded slice | Interface-declared TypeExpr plus Delegate WirePlan |
| C11 Dispatch | Select a ProfilePlan entry by protocol key | ProfilePlan.DispatchTable; not a value TypeExpr |

This reclassification does not settle whether every old node can be removed from the normalized execution grammar. Presence removal, Choice/Dispatch normalization, and TypeRef/Nested equivalence each require observational-preservation arguments. The migration obligations are explicitly OPEN in semantic-contracts.md §2.7.13.

Update the conceptual instantiation sequence accordingly: classify abstract types and Components first; attach direction-specific constraints and presence; derive wire bindings and boundaries; then build the execution WirePlan and bind the ProfilePlan DispatchTable. Do not begin by assigning a C1–C11 node to every source item.

### 7.2 Sufficiency questions

For every protocol requirement, answer:

1. Can one constructor express it directly?
2. If not, can multiple constructors express it compositionally and unambiguously?
3. Does the composition preserve order, presence, boundaries, bit ownership, and unknown information?
4. Are all required facts available when execution reaches the node?
5. Can both independent Encode and Decode behavior be expressed?
6. Can any input cause ambiguity, nontermination, boundary violation, or silent information loss?
7. Can multiple constructs claim the same requirement or contradict one another?

A requirement without a precise answer must not be marked covered.

### 7.3 Do not add counts across abstraction layers

The current NAS inventory contains seven outer-frame formats, nine rule kinds, nine declared Layout step kinds, and eleven candidate CoreSyntax constructors. These belong to different abstraction layers. They are not thirty parallel grammar forms, and comparing their counts cannot prove sufficiency.

## 8. Stage F: Instantiate a ProfilePlan from CoreSyntax IR

### 8.1 CoreSyntax versus ProfilePlan

CoreSyntax defines generic constructor kinds, parameter types, and composition rules. It may contain reusable subplans or templates.

The normative structure, lifecycle, and invariants of ProfilePlan are defined in [semantic-contracts.md](semantic-contracts.md) §2.4. The following list summarizes the bindings required by the instantiation workflow; it does not define a second ProfilePlan contract.

For one concrete protocol Profile, instantiation binds at least:

- concrete message/IE/field identities;
- concrete field types and value domains;
- concrete order and branch mapping;
- concrete length, count, and boundary sources;
- concrete conditions and fact references;
- concrete Scope and repeated-instance identities;
- concrete Placement coordinates, segments, and ownership;
- unknown/opaque-data policies;
- source provenance and Profile/Schema/Registry versions.

ProfilePlan immutability and per-call state isolation are normatively specified in [semantic-contracts.md](semantic-contracts.md) §2.4.

### 8.2 Instantiation procedure

For a message definition, use the following conceptual procedure. It deliberately classifies abstract values before choosing wire execution nodes:

1. Select the applicable protocol message definition and its standard-backed requirements. Keep the top-level message selector as a ProfilePlan routing concern; do not yet lower it to a value-level Choice.
2. Resolve source fields, reusable definitions, stable FieldIds, and declared type identities.
3. Classify each abstract value as Boolean, Integer, Enumerated, BitString, OctetString, Null, Sequence, Choice, SequenceOf, or a declared TypeRef. Record why that type is correct from protocol semantics.
4. Build Component records and attach direction-specific PresenceSpec, value/structural constraints, provenance, and cross-field relations.
5. Resolve facts and dependency availability for Conditional presence and guarded constraints. Declare pre-read or deferred-check behavior where needed; reject unresolved framing dependencies.
6. Derive wire bindings independently: primitive width/order, identifier/selector extraction, length/count determinants, region origins, inclusion rules, and exact boundaries.
7. Build WirePlan composition: SequenceLayout for cursor-driven contiguous order; ChoiceLayout for in-message alternatives; SequenceOfLayout for repeated values; Region for bounded content; Placement for positioned/shared-bit segments.
8. Bind TypeRef/shared subplans and lexical InstancePath rules for nested values. Keep any outer length/tag/identifier wrapper separate from the referenced type.
9. Select OpaqueBytes only when the inner value is intentionally uninterpreted. Select Delegate only when another codec is actually invoked under an explicit interface contract.
10. Build and validate the ProfilePlan.DispatchTable, including unique keys, aliases, unknown-selector policy, and MessageId-to-selector Encode mapping.
11. Run Load-time checks for type/reference well-formedness, component identity, condition availability, region bounds, bit ownership, cardinality, progress, and resource limits.
12. Emit an immutable ProfilePlan with full source provenance and separate TypeExpr, Component/Constraint, WirePlan, and dispatch representations.

This is a conceptual derivation order, not a required in-memory tree shape or execution order. Selector pre-reads, fact dependencies, and positioned segments may require a dependency graph. The semantic contracts must define those dependencies without conflating TypeExpr with WirePlan.

### 8.3 ProfilePlan-instance acceptance evidence

For each representative message, provide:

- original protocol requirements and clauses;
- source Schema fragment;
- lowered CoreSyntax;
- structured ProfilePlan representation;
- key field identities, boundaries, Cursor behavior, fact dependencies, and ownership;
- Decode trace and result;
- Encode trace and result;
- malformed, unknown, absent, duplicate, truncated, and boundary counterexamples;
- traceability in both directions from source to ProfilePlan.

Select at least one fixed ordered message, one message with length/condition/repetition, and one with shared bits/Placement/nesting. Select actual messages from the pinned NAS baseline according to coverage value; do not invent Schema features for a demonstration.

## 9. Stage G: Independent execution contracts for ProfilePlans

Only after ProfilePlan instantiation is defined should its execution behavior be specified.

- **LoadSpec:** which source descriptions are supported, how ProfilePlans are produced, and when Load rejects.
- **DecSpec:** for bounded wire input and context, which structured values, consumed boundary, and retained information are permitted.
- **EncSpec:** for structured values and context, which values are send-admissible and which wire outputs are permitted.
- **RejectSpec:** the stage at which invalid, ambiguous, unsupported, truncated, and contradictory inputs are rejected.
- **ResourceSpec:** per-stage limits, cumulative usage, high-water marks, progress, and termination.

Decode must not infer optional presence from remaining bytes. Encode must not infer wire omission from a default structured value. Unknown, absent, present-with-zero, unavailable facts, and malformed states remain distinct.

## 10. Current NAS analysis baseline

The pinned NAS Schema is recorded under `examples/NAS/`. Its source commit is `73b5a7cba27c92217933cec87d414cf408812888`, Schema 2.4.0, Registry v8 (833 rules), 58 messages, and 177 structurally complete IE definitions. DescriptorSet SHA-256:

`858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca`

The current grammar inventory also records:

| Layer | Inventory | Interpretation |
|---|---:|---|
| Contract roots | 6 kinds | NAS Schema custom-option entry types, not six CoreSyntax constructors |
| Messages | 58 | Protocol instances |
| IE definitions | 177 | Reusable IE definitions |
| Outer frames | 7 formats | Also grouped into five categories and nine legal combinations; outer wire structure |
| Rules | 9 kinds, 833 definitions | Rule kinds and rule instances |
| Layout | 9 declared step kinds | 905 recursive steps across 205 layouts; seven kinds observed |
| CoreSyntax | 11 candidates | Generic grammar hypothesis, not yet proven sufficient |

These counts span different layers and must not be added. They describe inventory scope. They do not show that every protocol clause has been reviewed or that all 833 rules are executable.

Preserve the known limitations:

- Rule readiness: EXECUTABLE 458, DELEGATED 114, SEMANTIC_ONLY 258, INCOMPLETE 3.
- Three INCOMPLETE rules still need their protocol boundary/structure issues resolved.
- The 258 SEMANTIC_ONLY external-context conditions are not resolved wire conditions.
- Schema structural validation PASS=10017, FAIL=0, SKIP=73, PARTIAL=0 is structural Schema evidence only.
- A complete NAS binary Decode/Encode Runtime has not been implemented.
- rights_status remains review-required.

Detailed counts, references, and rule/step mappings are owned by [Grammar Coverage](grammar-coverage.md). Per-item disposition and readiness for the pinned NAS instance are owned by [NAS Schema Mapping](../../validation/nas/nas-schema-mapping.md). This document does not duplicate those details.

## 11. How to read the current NAS mapping

Existing mappings are **candidate lowering relations**, not sufficiency conclusions:

| NAS source structure | Current generic candidate | Must still be validated |
|---|---|---|
| V/fixed-width fields | Primitive, with Sequence supplying the Cursor when ordered | Bit order, value domain, Presence, exact consumption |
| TV/TLV/LV outer formats | Primitive + Sequence + BoundedRegion, composed per concrete format | Identifier/length ownership, units, prefix inclusion, tail policy |
| ONE_OF_VARIANT | Choice | Selector source, branch exclusivity, unknown-branch policy |
| CONDITIONAL / CONDITIONAL_BLOCK | Presence + Condition, possibly a scope-exit assertion | Fact source, direction, unknown dependency, cross-field consistency |
| REPEATED_ELEMENT | Repeat, possibly composed with Nested/Dispatch | Ordering, reordering, duplicates, count/termination, unknown retention |
| PLACEMENT | Placement | Activation conditions, bit ownership, shared octets, gaps, directional differences |
| Nested messages/IEs | Nested + Scope | Parent boundary, referenced instance identity, recursive termination |
| DELEGATED_STRUCTURE | OpaqueBytes or Delegate plus explicit boundary | Whether inner values are understood, error/resource contract, exact retention |
| Message/IE identification and aliases | Dispatch | Key uniqueness, alias normalization, independent receive/send mapping |

For example, TLV must not be permanently defined as a new generic constructor, nor should all TLVs be assumed to have identical semantics. For each concrete NAS format, verify identifier width, length width, measured region, IE content, boundaries, and directional behavior before choosing constructors and parameters.

## 12. Independent PFCP cross-validation

PFCP is the second protocol sample, not an appendix to the NAS mapping.

Extract PFCP requirements independently from its applicable standards and Schema. Repeat the same traceability path:

`Protocol Requirement → PFCP Schema → CoreSyntax → ProfilePlan → EncSpec/DecSpec`

Classify each PFCP capability as:

- directly reusable from NAS-derived contracts because all assumptions match;
- expressible by existing composition but requiring new parameters or instantiation rules;
- exposing a generic syntax gap that requires justification;
- protocol adaptation or bounded delegation;
- explicitly unsupported in the current scope.

Do not reuse semantics because names match. Do not add a generic constructor merely because PFCP has a field NAS lacks. Only independent requirements and counterexamples justify an abstraction gap.

## 13. Traceability from requirements to correctness evidence

Maintain one traceability relation:

`Requirement ID → Standard Clause → Schema Source → Lowering Rule → CoreSyntax Node → ProfilePlan Node → EncSpec/DecSpec → Rust Contract → Tests / Proof`

Each edge requires independent evidence:

| Relation | Required evidence |
|---|---|
| Standard → requirement model | Correct clause interpretation, scope, and direction |
| Requirement → Schema | All wire-relevant requirements are represented without omission, mistranscription, or unjustified defaults |
| Schema → CoreSyntax | Lossless, deterministic, type-correct lowering; unsupported items explicitly rejected |
| CoreSyntax → ProfilePlan | Correct binding of message identity, parameters, references, Scope, boundaries, and provenance |
| CoreSyntax composition | Preservation of boundaries, ownership, fact availability, progress, and resource invariants |
| ProfilePlan → DecSpec/EncSpec | Each direction independently satisfies its protocol contract |
| Specification → Rust | Rust state transitions refine the abstract contract |
| Specification → tests/proofs | Positive, negative, boundary, composition, and required formal obligations cover the declared scope |

T0–T8 must be derived from this evidence chain. They must not replace protocol analysis, Schema sufficiency, or CoreSyntax derivation.

Formal proof objects must also remain layered: source-description validity, lowering preservation, local constructor properties, composition closure, independent Encode/Decode properties, and Rust refinement are distinct claims—not one undifferentiated “Codec completeness proof.”

## 14. Design-phase exit criteria

The complete design may be submitted for overall acceptance only when all of the following are complete or explicitly excluded with justification:

1. NAS scope and applicable standard versions are fixed.
2. The protocol requirement ledger has sources, directions, boundaries, and explicit unresolved items.
3. Schema-language capability and concrete NAS Schema correctness have been reviewed separately.
4. Every wire-relevant source option, field metadata item, rule, and Layout step has exactly one disposition.
5. Each source structure has an explicit Schema-to-CoreSyntax lowering contract.
6. C1–C11 have been re-derived from requirements and composition counterexamples and adjusted where necessary.
7. Optional IE collections, cross-field consistency, unknown retention, reordering, and repetition have explicit contracts.
8. Representative messages have complete Schema-to-CoreSyntax-to-ProfilePlan instantiations.
9. Load, Encode, Decode, Reject, and Resource contracts are coherent.
10. PFCP requirements and reuse/gap analysis are independently complete.
11. English/Chinese documents, terminology, equations, counts, and evidence agree.
12. An independent overall review passes and the Owner explicitly accepts the design.

Before this list is met, do not claim C1–C11 are sufficient, NAS is fully supported, the generic Codec is proved correct, or Rust production implementation may begin.

## 15. Document ownership and dependencies

This document is the sole owner of the end-to-end derivation workflow from protocol requirements through Schema, CoreSyntax, and ProfilePlan instantiation. Other documents retain these boundaries:

| Document | Sole responsibility | How this document uses it |
|---|---|---|
| [Architecture](architecture.md) | Goals, lifecycle, components, and phase gates | Supplies system boundaries |
| [Schema Contract](schema-contract.md) | Descriptor, options, provenance, Load inputs, normalization constraints | Defines Schema input contract |
| [Grammar Coverage](grammar-coverage.md) | Source counts, rule/step inventories, lowering coverage | Supplies detailed inventory |
| [NAS Schema Mapping](../../validation/nas/nas-schema-mapping.md) | Per-item mapping, disposition, and readiness for pinned NAS source | Supplies protocol-instance evidence |
| [Semantic Contracts](semantic-contracts.md) | CoreSyntax types, constructor semantics, composition, independent relations | Defines exact target syntax meaning |
| [NAS Framing](../../validation/nas/nas-framing.md) | NAS framing facts, boundaries, and examples | Supplies outer-frame facts |
| [Formal Verification](../../verification/formal/formal-verification.md) | Proof obligations derived from the normative semantic definitions | Defines later proof plan |
| [Rust Runtime](rust-runtime.md) | Mapping engineering contracts to Rust APIs/state | Defines implementation refinement |
| [PFCP Roadmap](../../protocol-roadmap.md) | PFCP sequencing and scope after NAS | Defines cross-validation order |

This document does not copy the complete definitions or inventories owned by these documents. If its summary conflicts with an owner document, revise the owner first and then synchronize this document.


## 15.1 Unified decision on design objects and Load stages

### Three distinct objects

The object definitions and invariants are owned by [semantic-contracts.md](semantic-contracts.md) §§2.4 and 3. This section uses the objects only to identify the derivation boundaries:

| Object | Role in this workflow | Normative owner |
|---|---|---|
| CoreSyntax Grammar | Language accepted by lowering | [Semantic Contracts §3](semantic-contracts.md) |
| CoreSyntax IR | Output of Schema-to-CoreSyntax lowering | [Semantic Contracts §2.4](semantic-contracts.md) |
| ProfilePlan | Final Load result after instantiation and static checks | [Semantic Contracts §2.4](semantic-contracts.md) |

Load is the only public loading operation. Its internal stages are Descriptor frontend, Source Contract validation, Schema-to-CoreSyntax-IR lowering, and IR-to-ProfilePlan instantiation. Public Load returns only Loaded(ProfilePlan) or a typed LoadError. IR may be exported for diagnostics, audit, and tests, but is not a second public API.

### ProfilePlan granularity

V1 loads one ProfilePlan for the selected Profile. The exact contents, shared-subplan rules, CallState isolation, DAG constraint, and recursive-Schema policy are normatively defined in [semantic-contracts.md](semantic-contracts.md) §2.4. The derivation workflow must bind every selected message entry and shared reference before Load succeeds.

### Internal Load-stage contract

| Stage | Input | Output | Example failure |
|---|---|---|---|
| Descriptor frontend | Raw DescriptorSet artifact | Descriptor Graph retaining unknown options and provenance | Unknown extension bytes are lost |
| Source Contract validation | Descriptor Graph, Options, Registry, Profile | Validated SourceContract | Type, version, provenance, or reference mismatch |
| Lowering | SourceContract | CoreSyntax IR | Cannot represent semantics losslessly; unknown required option |
| Instantiation and static checks | IR, Profile, Dispatch/shared structures | ProfilePlan | Message-key collision, unresolved reference, boundary/ownership conflict |
| Load return | Result above | Loaded(ProfilePlan) or LoadError | Any stage failure returns no partially executable plan |

Therefore Schema-to-CoreSyntax directly produces IR, not ProfilePlan. IR-to-ProfilePlan is a later internal Load stage. The public lifecycle remains Load/Decode/Encode only.

## 15.2 Independent method for protocol-requirement extraction

The requirement ledger starts from clauses in a pinned standards baseline. It must not infer requirements from Schema, Go behavior, or test fixtures. Each atomic requirement records at least: standard document/version/clause, normative wording and quotation location, applicable Profile/message/direction, preconditions, wire fields/boundaries, sender obligation, receiver admissible domain, mandatory rejection domain, dependencies/conflicts with other clauses, interpretation rationale, review status, and evidence provenance.

The extraction procedure is:
1. Pin standard versions, corrigenda, applicable Profiles, and normative clause scope.
2. Decompose compound clauses into independently decidable atomic requirements while preserving clause relations.
3. Interpret sender obligations and receiver admissible domains separately. “Must send” does not automatically mean “receiver must reject absence.”
4. Express conditions as typed predicates with fact sources, scope, and availability points.
5. Specify wire representation, consumed boundary, unknown values, repetition/reordering, and error behavior.
6. Mark conflicts, version differences, and ambiguous wording Unresolved; do not invent a resolution.
7. Have an independent reviewer verify the Requirement Ledger against the original clauses before Schema mapping.

Statuses distinguish at least Extracted, Reviewed, Disputed, and Unresolved. Fixtures are witnesses or counterexamples, not normative authority. The existence of a Schema field is not evidence that requirement extraction is correct.

## 15.3 Source correctness and handling are orthogonal

The former single mutually exclusive classification that mixed Schema defect with Direct/Normalize/etc. is retired. Record two dimensions for every source item:

- **Source correctness:** Verified / Defective / Unresolved, judged against reviewed protocol requirements for accuracy, completeness, and lack of ambiguity.
- **Handling:** Direct / Normalize / Delegate / Generic gap / Unsupported, describing how the current generic description and engine handle the item.

An item may be both Defective and Generic gap, or Verified and Unsupported. A Generic gap does not automatically authorize a constructor extension. Unsupported is a current Profile boundary, not a claim that the protocol requirement is invalid. Both dimensions may be Unresolved.

## 15.4 Scope and versioning of the Schema Language

The Schema Language is a versioned description contract, not merely a collection of Protobuf files. It comprises at least a Protobuf Descriptor subset, typed Custom Options, Registry structure/reference rules, Profile declaration, provenance metadata, and compatibility rules. It must define allowed type/cardinality/oneof usage, Option types and defaults, Registry uniqueness and reference resolution, version compatibility, unknown-extension retention, static validation, and generated-artifact identity.

A new protocol message or field that does not change description capability is a Schema Instance change. A reusable Option/Registry semantic change is a Schema Language/Contract change and must be versioned and reviewed. A new CoreSyntax constructor is a generic engine-language change with a higher acceptance bar. Do not collapse these into “add a Schema field.” Detailed source-input contracts remain owned by [Schema Contract](schema-contract.md).

## 15.5 Independent role of NEWNAS

NEWNAS is a second Schema-instance validation target. It neither replaces NAS nor serves as PFCP. It tests whether a different NAS-family description contract lowers into the same protocol-neutral CoreSyntax without NEWNAS-specific core branches.

The pinned local input is examples/NEWNAS: source commit b29c833f08218cb7d8f8616739a103a0f014f582, Schema 2.2.0, NewNAS 6G UL/DL Cooperation Protocol v0.5, Registry v6 (496 shared registry rules, including eight NEWNAS-specific rules). It must be loaded separately from NAS Schema 2.4.0 / Registry v8. Never mix Options, common types, or registries. The check focuses on Source Contract adaptation and lowering generality. Do not assume semantic equivalence merely because both belong to a NAS family. Snapshot provenance and isolation are owned by examples/README.md.

## 15.6 Bidirectional completeness checks

Traceability must check not only whether each extracted requirement has a Schema/ProfilePlan mapping, but also the reverse direction:

| Direction | Required question |
|---|---|
| Standard → Requirement | Have all normative requirements in scope been extracted? |
| Requirement → Schema | Has any wire meaning been omitted, mistranscribed, or added without authority? |
| Schema → Requirement | Are there wire descriptions without normative support, conflicts, or unjustified defaults? |
| Schema → CoreSyntax IR | Is lowering deterministic, lossless, and type-correct? |
| CoreSyntax IR → Schema | Can every behavior-affecting IR node be traced to source metadata or an explicit derivation rule? |
| IR → ProfilePlan | Are message entries, parameters, scopes, shared subplans, and boundaries bound correctly? |
| ProfilePlan → execution contracts | Do Decode/Encode separately satisfy protocol admissible domains, output domains, and rejection domains? |

The complete key is: Requirement ID → Standard Clause → Schema Source → Lowering Rule → CoreSyntax IR Node → ProfilePlan/MessageEntry → EncSpec/DecSpec → Rust Contract → Tests/Proof. Reverse checks report orphan source items, orphan IR nodes, uncovered requirements, and unsupported derivations.


---

**Current decision:** This document establishes the end-to-end derivation workflow. Its status remains PROPOSED. It does not change the acceptance status of existing constructors, Schema, or proof contracts. It does not authorize Rust implementation or start Lean proofs.
