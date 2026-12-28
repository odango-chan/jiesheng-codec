# Generic Codec Design Derivation: From Protocol Requirements to Schema, CoreSyntax, and Plan Instantiation

[English](derivation-and-instantiation.md) · [简体中文](derivation-and-instantiation.zh-CN.md)

**Status: PROPOSED — derivation workflow; not globally reviewed, accepted, or frozen**  
**Scope:** Jiesheng generic binary Codec. NAS is the first full analysis target. PFCP is an independent cross-protocol validation target.  
**Ownership:** This document owns the end-to-end derivation workflow: how protocol requirements become Schema descriptions, how those descriptions lower to generic syntax, and how concrete messages instantiate into Plans. It does not redefine Schema, CoreSyntax, or NAS rule semantics.

---

## 1. Why this document exists

The current design set separately records architecture, Schema input contracts, NAS source inventories, grammar classifications, NAS mappings, CoreSyntax semantics, and formal proof goals. It does not yet present one coherent derivation path connecting them.

Earlier work proposed C1–C11 and began defining constructor semantics, composition, and T0–T8 proof goals. That order can make the eleven constructors appear to be fixed premises, with NAS rules subsequently fitted into them.

The reasoning must run in the opposite direction:

1. Extract required wire behavior from protocol standards.
2. Derive the description capabilities needed to express that behavior.
3. Determine whether the Schema language can express those requirements without loss.
4. Derive generic constructs and composition rules from the Schema descriptions.
5. Instantiate concrete message definitions into Plans.
6. Independently define and validate the Encode/Decode behavior of those Plans.

Until sufficiency is established, C1–C11 are a **candidate constructor set**, not an accepted complete grammar. Completed inventory mapping does not establish grammar sufficiency. Defining each constructor locally does not establish correctness of all compositions.

## 2. Design objects and terminology

Keep these objects distinct:

| Object | Meaning | Main question |
|---|---|---|
| Protocol standard | Normative source for messages, fields, wire encoding, conditions, boundaries, and meaning | What does the protocol require? |
| Protocol requirement model | Structured requirements, constraints, direction, scope, and provenance extracted from standards | How are requirements recorded completely and unambiguously? |
| Schema language | Protobuf Descriptors, typed Custom Options, Registry, and related machine-readable description mechanisms | How can requirements be represented? |
| Protocol Schema instance | Concrete messages, IEs, fields, and rules described using the Schema language, such as NAS | What does this protocol Schema actually say? |
| CoreSyntax | Protocol-neutral, finite, typed, composable intermediate grammar | Which abstract operations does the generic engine understand? |
| Plan | Immutable compiled and instantiated execution plan for concrete messages/values, with resolved references and parameters | What is the execution structure for this concrete message? |
| Execution semantics | Independent Load, Encode, Decode, Reject, and Resource contracts | How must a Plan behave? |
| Runtime | Rust engine that executes the contracts | Does the implementation refine the independent contracts? |

Important distinctions:

- Protobuf is the basis for Schema description and structured values. It is not the NAS/PFCP wire format.
- NAS Schema is an instance of the Schema language. It is not CoreSyntax.
- CoreSyntax is a generic intermediate grammar. It is not a concrete NAS message Plan.
- A Plan is a compiled result with concrete message identity, parameters, references, boundaries, and provenance. It is not another hand-authored protocol definition.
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
G. Immutable Plan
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
3. **CoreSyntax plus concrete definition to Plan:** message instantiation. Reusable syntax is bound to concrete message/field identities, references, parameters, and scopes to produce an immutable executable plan.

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

- field identity, type, value domain, and explicit Presence;
- declaration order and structural relationships;
- wire width, bit/byte order, identifiers, and formats;
- length, count, prefix/trailer, and measured region;
- condition expression, direction, dependencies, and fact-availability time;
- Choice/oneof/selector;
- Repeat, termination, and progress;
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
9. Produce a Plan or a typed, source-locatable Load error.

Load must not guess, discard unknown fields, silently apply defaults, or weaken conditions merely to succeed.

### 6.2 One primary disposition for every source item

Every wire-affecting source item receives exactly one primary disposition:

| Disposition | Meaning |
|---|---|
| Direct | Directly represented by an existing CoreSyntax constructor or parameter |
| Normalize | Represented through deterministic, lossless normalization |
| Generic gap | Existing constructs and their composition cannot express it; a generic extension must be justified |
| Delegate | Content is handled by an external contract with explicit length, boundary, ownership, and error interface |
| Unsupported | Explicitly rejected at a specified stage; not claimed as supported |
| Schema defect | Source description is demonstrably missing, conflicting, ambiguous, or incorrect and requires correction |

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

## 8. Stage F: Instantiate message Plans from CoreSyntax

### 8.1 CoreSyntax versus Plan

CoreSyntax defines generic constructor kinds, parameter types, and composition rules. It may contain reusable subplans or templates.

A Plan is the instantiated result for concrete protocol definitions. It binds at least:

- concrete message/IE/field identities;
- concrete field types and value domains;
- concrete order and branch mapping;
- concrete length, count, and boundary sources;
- concrete conditions and fact references;
- concrete Scope and repeated-instance identities;
- concrete Placement coordinates, segments, and ownership;
- unknown/opaque-data policies;
- source provenance and Profile/Schema/Registry versions.

A Plan is immutable after Load. Per-call Cursor, repeat index, decoded facts, output buffer, and resource counters belong to the Encode/Decode call state and must not mutate the shared Plan.

### 8.2 Instantiation procedure

For a message definition, the conceptual procedure is:

1. Select the Dispatch entry using message type, direction, and wire selector.
2. Resolve message fields and structural definitions.
3. Organize mandatory ordered regions as Sequence.
4. Bind Primitive for fixed values, bit fields, and byte fields.
5. Build BoundedRegion for length prefixes and measured content.
6. Bind Choice and Selector sources for branches/oneofs.
7. Bind Presence and fact dependencies for conditional fields.
8. Bind Repeat, Count, termination, and order policy for lists/repeated IEs.
9. Build Nested structures and isolated Scopes.
10. Build Placement for positioned fields, shared octets, and segments.
11. Represent unknown/uninterpreted payloads using OpaqueBytes or bounded Delegate.
12. Run static checks and emit an immutable Plan with provenance.

This is the conceptual lowering order. It does not require the in-memory Plan to use the same tree shape. Dependency graphs, pre-reads, and branch layouts must be defined by the semantic contracts.

### 8.3 Plan-instance acceptance evidence

For each representative message, provide:

- original protocol requirements and clauses;
- source Schema fragment;
- lowered CoreSyntax;
- structured Plan representation;
- key field identities, boundaries, Cursor behavior, fact dependencies, and ownership;
- Decode trace and result;
- Encode trace and result;
- malformed, unknown, absent, duplicate, truncated, and boundary counterexamples;
- traceability in both directions from source to Plan.

Select at least one fixed ordered message, one message with length/condition/repetition, and one with shared bits/Placement/nesting. Select actual messages from the pinned NAS baseline according to coverage value; do not invent Schema features for a demonstration.

## 9. Stage G: Independent execution contracts for Plans

Only after Plan instantiation is defined should its execution behavior be specified.

- **LoadSpec:** which source descriptions are supported, how Plans are produced, and when Load rejects.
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

Detailed counts, references, and rule/step mappings are owned by [Grammar Coverage](grammar-coverage.md). Per-item disposition and readiness for the pinned NAS instance are owned by [NAS Schema Mapping](nas-schema-mapping.md). This document does not duplicate those details.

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

`Protocol Requirement → PFCP Schema → CoreSyntax → Plan → EncSpec/DecSpec`

Classify each PFCP capability as:

- directly reusable from NAS-derived contracts because all assumptions match;
- expressible by existing composition but requiring new parameters or instantiation rules;
- exposing a generic syntax gap that requires justification;
- protocol adaptation or bounded delegation;
- explicitly unsupported in the current scope.

Do not reuse semantics because names match. Do not add a generic constructor merely because PFCP has a field NAS lacks. Only independent requirements and counterexamples justify an abstraction gap.

## 13. Traceability from requirements to correctness evidence

Maintain one traceability relation:

`Requirement ID → Standard Clause → Schema Source → Lowering Rule → CoreSyntax Node → Plan Node → EncSpec/DecSpec → Rust Contract → Tests / Proof`

Each edge requires independent evidence:

| Relation | Required evidence |
|---|---|
| Standard → requirement model | Correct clause interpretation, scope, and direction |
| Requirement → Schema | All wire-relevant requirements are represented without omission, mistranscription, or unjustified defaults |
| Schema → CoreSyntax | Lossless, deterministic, type-correct lowering; unsupported items explicitly rejected |
| CoreSyntax → Plan | Correct binding of message identity, parameters, references, Scope, boundaries, and provenance |
| CoreSyntax composition | Preservation of boundaries, ownership, fact availability, progress, and resource invariants |
| Plan → DecSpec/EncSpec | Each direction independently satisfies its protocol contract |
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
8. Representative messages have complete Schema-to-CoreSyntax-to-Plan instantiations.
9. Load, Encode, Decode, Reject, and Resource contracts are coherent.
10. PFCP requirements and reuse/gap analysis are independently complete.
11. English/Chinese documents, terminology, equations, counts, and evidence agree.
12. An independent overall review passes and the Owner explicitly accepts the design.

Before this list is met, do not claim C1–C11 are sufficient, NAS is fully supported, the generic Codec is proved correct, or Rust production implementation may begin.

## 15. Document ownership and dependencies

This document is the sole owner of the end-to-end derivation workflow from protocol requirements through Schema, CoreSyntax, and Plan instantiation. Other documents retain these boundaries:

| Document | Sole responsibility | How this document uses it |
|---|---|---|
| [Architecture](architecture.md) | Goals, lifecycle, components, and phase gates | Supplies system boundaries |
| [Schema Contract](schema-contract.md) | Descriptor, options, provenance, Load inputs, normalization constraints | Defines Schema input contract |
| [Grammar Coverage](grammar-coverage.md) | Source counts, rule/step inventories, lowering coverage | Supplies detailed inventory |
| [NAS Schema Mapping](nas-schema-mapping.md) | Per-item mapping, disposition, and readiness for pinned NAS source | Supplies protocol-instance evidence |
| [Semantic Contracts](semantic-contracts.md) | CoreSyntax types, constructor semantics, composition, independent relations | Defines exact target syntax meaning |
| [NAS Framing](nas-framing.md) | NAS framing facts, boundaries, and examples | Supplies outer-frame facts |
| [Formal Verification](formal-verification.md) | Proof obligations derived from accepted contracts | Defines later proof plan |
| [Rust Runtime](rust-runtime.md) | Mapping accepted contracts to Rust APIs/state | Defines implementation refinement |
| [PFCP Roadmap](../../protocol-roadmap.md) | PFCP sequencing and scope after NAS | Defines cross-validation order |

This document does not copy the complete definitions or inventories owned by these documents. If its summary conflicts with an owner document, revise the owner first and then synchronize this document.

---

**Current decision:** This document establishes the end-to-end derivation workflow. Its status remains PROPOSED. It does not change the acceptance status of existing constructors, Schema, or proof contracts. It does not authorize Rust implementation or start Lean proofs.
