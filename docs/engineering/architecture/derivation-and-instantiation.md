# Generic Codec Design Derivation: From Protocol Requirements to Schema, CoreSyntax, and ProfilePlan Instantiation

[English](derivation-and-instantiation.md) · [Historical Chinese Markdown](../../archive/zh-CN/design/generic-codec/derivation-and-instantiation.zh-CN.md)

**Status: PROPOSED — derivation workflow; not globally reviewed, accepted, or frozen**  
**Scope:** Jiesheng generic binary Codec. NAS is the first full analysis target. PFCP is an independent cross-protocol validation target.  
**Ownership:** This document owns the end-to-end derivation workflow: how protocol requirements become Schema descriptions, how those descriptions lower to generic syntax, and how concrete messages instantiate into ProfilePlans. It does not redefine Schema, CoreSyntax, or NAS rule semantics.

---

## 1. Why this document exists

Trace each protocol obligation to the source declaration, meaning, executable binding and acceptance evidence. The [engineering register](../README.md) locates each owner.

Earlier work proposed C1–C11 and began defining constructor semantics, composition, and T0–T8 proof goals. That order can make the eleven constructors appear to be fixed premises, with NAS rules subsequently fitted into them.

The reasoning must run in the opposite direction:

1. Extract required wire behavior from protocol standards.
2. Derive the description capabilities needed to express that behavior.
3. Determine whether the Schema language can express those requirements without loss.
4. Derive generic constructs and composition rules from the Schema descriptions.
5. Instantiate concrete message definitions into ProfilePlans.
6. Independently define and validate the Encode/Decode behavior of those ProfilePlans.

[#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) accepted C1–C4, C6 and C10 for the declared V1 scope. A new profile must justify each use and composition against its own requirements. The existing inventory cannot establish sufficiency for every protocol.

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

For each requirement, record the declaration, first stage with enough evidence to decide it, normalized occurrence, plan binding and observable failure. Use [Compilation Design §§1–4](../language/compilation-design.md#ld-v) for the ordered checks and [Semantic Contracts §2.6](../language/semantic-contracts.md#artifact-bridge) for actual artifact fidelity. Loss of option bytes and rejection of a retained but unknown codec option have [different owning stages](../language/compilation-design.md#source-rejection).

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

### 7.1 V1 coverage

Use the [constructor matrix](grammar-coverage.md#support) to connect the original eleven needs to the retained six forms. The [reduction argument](../language/semantic-contracts.md#minimal-core) gives the assumptions. A new case first tests composition under those assumptions. Reopen a frozen contract only through [#10](https://github.com/odango-chan/jiesheng-codec/issues/10).

For example, a cross-field check may fit the Sequence exit. A collection of optional IEs still needs ordering, duplicates, unknown-item treatment, original-order retention and a projection. Test those behaviors independently.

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

The current NAS inventory contains seven outer-frame formats, nine rule kinds, nine declared Layout step kinds, and eleven historical CoreSyntax constructors. These belong to different abstraction layers. They are not thirty parallel grammar forms, and comparing their counts cannot prove sufficiency.

## 8. Stage F: Instantiate a ProfilePlan from CoreSyntax IR

### 8.1 CoreSyntax versus ProfilePlan

CoreSyntax defines generic constructor kinds, parameter types, and composition rules. It may contain reusable subplans or templates.

The normative structure, lifecycle, and invariants of ProfilePlan are defined in [semantic-contracts.md](../language/semantic-contracts.md) §2.4. The following list summarizes the bindings required by the instantiation workflow; it does not define a second ProfilePlan contract.

For one concrete protocol Profile, instantiation binds at least:

- concrete message/IE/field identities;
- concrete field types and value domains;
- concrete order and branch mapping;
- concrete length, count, and boundary sources;
- concrete conditions and fact references;
- concrete Scope and repeated-instance identities;
- derived cursor positions, mask partitions and scope ownership;
- unknown/opaque-data policies;
- source provenance and Profile/Schema/Registry versions.

ProfilePlan immutability and per-call state isolation are normatively specified in [semantic-contracts.md](../language/semantic-contracts.md) §2.4.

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
9. Bind message edges with isolated scopes.
10. Check ordered C1–C4 and C6 composition. Exclude unsupported positions before instantiation.
11. Represent unknown/uninterpreted payloads using C1 bytes or bounded Delegate.
12. Run static checks and emit an immutable ProfilePlan with provenance.

This is the conceptual lowering order. It does not require the in-memory ProfilePlan to use the same tree shape. Dependency graphs, pre-reads, and branch layouts must be defined by the semantic contracts.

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
- **DecSpec:** for bounded wire input and internally derived facts, which structured values, consumed boundary, and retained information are permitted.
- **EncSpec:** for structured values and internally derived facts, which values are send-admissible and which wire outputs are permitted.
- **RejectSpec:** the stage at which invalid, ambiguous, unsupported, truncated, and contradictory inputs are rejected.
- **ResourceSpec:** per-stage limits, cumulative usage, high-water marks, progress, and termination.

Decode must not infer optional presence from remaining bytes. Encode must not infer wire omission from a default structured value. Unknown, absent, present-with-zero, unavailable facts, and malformed states remain distinct.

## 10. NAS evidence

Use the [pinned source register](../../../tests/fixtures/upstream/README.md) for input identity and the [NAS mapping](../profiles/nas/nas-schema-mapping.md) for the source census. The old digest in the mapping describes a historical DescriptorSet. The [vendored input](schema-contract.md) contains source files. Establish the generated artifact identity for the exact closure under review. Keep NAS and NEWNAS separate.

## 11. Reading the NAS mapping

Start with the [accepted scope](../profiles/README.md#phase3-review), then trace an occurrence to its source clause and [framing facts](../profiles/nas/nas-framing.md). For a TLV, verify tag width, length width, measured region, content and directional boundaries before applying the [composition matrix](grammar-coverage.md#composition). A successful mapping alone cannot certify runtime support.

[Earlier counts, candidate mappings and alternatives](../../archive/32435381/derivation.md) retain their original scope.

## 12. Independent PFCP cross-validation

The [#8 assessment](../profiles/pfcp/pfcp-schema-mapping.md#exit-review) covers selected reuse cases. Apply this method to new scope under [#47](https://github.com/odango-chan/jiesheng-codec/issues/47).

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
| ProfilePlan → DecSpec/EncSpec | Preserve declared behavior in each direction (A6). Compare with independent requirements at A4. |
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
6. C1–C4, C6 and C10 have been re-derived from requirements and composition counterexamples and adjusted where necessary.
7. Optional IE collections, cross-field consistency, unknown retention, reordering, and repetition have explicit contracts.
8. Representative messages have complete Schema-to-CoreSyntax-to-ProfilePlan instantiations.
9. Load, Encode, Decode, Reject, and Resource contracts are coherent.
10. PFCP requirements and reuse/gap analysis are independently complete.
11. The engineering owners agree on terminology, equations, counts and evidence. Each publication checks both languages against its own baseline.
12. An independent overall review passes and the Owner explicitly accepts the design.

These criteria govern the overall engineering review. Language acceptance alone cannot establish complete NAS support, discharge proof obligations or authorize production implementation.

## 15. Document ownership and dependencies

This document is the sole owner of the end-to-end derivation workflow from protocol requirements through Schema, CoreSyntax, and ProfilePlan instantiation. Other documents retain these boundaries:

| Document | Sole responsibility | How this document uses it |
|---|---|---|
| [Architecture](architecture.md) | Goals, lifecycle, components, and phase gates | Supplies system boundaries |
| [Schema Contract](schema-contract.md) | Descriptor, options, provenance, Load inputs, normalization constraints | Defines Schema input contract |
| [Grammar Coverage](grammar-coverage.md) | Constructor and composition coverage | Supplies joint premises |
| [NAS Schema Mapping](../profiles/nas/nas-schema-mapping.md) | Per-item mapping, disposition, and readiness for pinned NAS source | Supplies protocol-instance evidence |
| [Semantic Contracts](../language/semantic-contracts.md) | CoreSyntax types, constructor semantics, composition, independent relations | Defines exact target syntax meaning |
| [NAS Framing](../profiles/nas/nas-framing.md) | NAS framing facts, boundaries, and examples | Supplies outer-frame facts |
| [Formal Verification](../verification/formal-verification.md) | Proof obligations derived from the normative semantic definitions | Defines later proof plan |
| [Rust Runtime](../runtime/rust-runtime.md) | Mapping engineering contracts to Rust APIs/state | Defines implementation refinement |
| [PFCP Roadmap](../profiles/roadmap.md) | PFCP sequencing and scope after NAS | Defines cross-validation order |

This document does not copy the complete definitions or inventories owned by these documents. If its summary conflicts with an owner document, revise the owner first and then synchronize this document.


## 15.1 Load trace

Use [Semantic Contracts §2.4](../language/semantic-contracts.md#plan-objects) for the Grammar, IR and ProfilePlan distinction. Link the requirement to the checked source, IR occurrence and selected plan entry. For rejection, cite the [first observable stage](../language/compilation-design.md#source-rejection) and show that no partial plan escapes. Verify each use of a shared subplan separately.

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

Classify the change under [Schema Contract §23](schema-contract.md#change-class). Record the affected instance, language rule or constructor and its compatibility impact. For a language change, attach the concrete counterexample or normative source correction to the [freeze ruling](https://github.com/odango-chan/jiesheng-codec/issues/10).

## 15.5 Independent role of NEWNAS

NEWNAS is a second Schema-instance validation target. It neither replaces NAS nor serves as PFCP. It tests whether a different NAS-family description contract lowers into the same protocol-neutral CoreSyntax without NEWNAS-specific core branches.

The pinned local input is tests/fixtures/upstream/NEWNAS: source commit b29c833f08218cb7d8f8616739a103a0f014f582, Schema 2.2.0, NewNAS 6G UL/DL Cooperation Protocol v0.5, Registry v6 (496 shared registry rules, including eight NEWNAS-specific rules). It must be loaded separately from NAS Schema 2.4.0 / Registry v8. Never mix Options, common types, or registries. The check focuses on Source Contract adaptation and lowering generality. Do not assume semantic equivalence merely because both belong to a NAS family. Check the [local dependency repair](../../../tests/fixtures/upstream/README.md) and [scoped result](../profiles/newnas/newnas-schema-mapping.md#phase3-exit) before reusing the upstream identity.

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
