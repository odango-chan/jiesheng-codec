# Existing NAS Schema Mapping Plan

[Grammar, lowering and proof design](../../design/generic-codec/grammar-coverage.md)

**Status:** contract, rule links and layout inventory checked. Clause-level review pending  
**Local baseline:** `examples/NAS/`, copied from source commit 73b5a7cba27c92217933cec87d414cf408812888  
**Purpose:** validate the generic Codec design against the existing NAS Schema while minimizing source changes.

[Framing and conversion](nas-framing.md) · [Verification inventory](../../../references/formal-verification/nas-inventory/README.md)

## 1. Background and scope

Jiesheng Codec does not need a new NAS Schema. A full 5GS NAS Protobuf Schema is vendored locally under `examples/NAS/`.

This document defines how to use that Schema during generic design. It does not redefine NAS protocol semantics. It does not claim that the current Codec runtime supports the Schema.

The pinned baseline is:
- Schema version 2.4.0;
- custom-options contract contracts/nascodec/v1/nas_options.proto;
- registry v8 with 833 rules;
- 58 messages (37 5GMM, one security-protected wrapper, 20 5GSM);
- 177 structurally complete IE definitions;
- 669 message-content rows and 427 IE occurrences;
- DescriptorSet SHA-256 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca.

The package reports structural verification PASS=10017, FAIL=0, SKIP=73, PARTIAL=0. This is Schema evidence only. The package also records three INCOMPLETE rules, 258 external-context conditions as SEMANTIC_ONLY, no full NAS binary Decode/Encode runtime, and rights_status=review-required.

## 2. Mapping objective

For every wire-affecting source item, establish a traceable mapping:

Protocol clause and profile
→ NAS custom option / field metadata / rule payload
→ normalized generic CoreSyntax
→ independent Load / Encode / Decode / Reject / Resource contract
→ future Rust design responsibility
→ acceptance examples and evidence.

Record two independent dimensions for every source item: source correctness (Verified / Defective / Unresolved) and handling (Direct / Normalize / Delegate / Generic gap / Unsupported). A source item may be defective and still require a generic capability gap. Do not combine these dimensions into one mutually exclusive list.

Handling is classified as follows:
1. Direct: represented directly by an existing generic construct.
2. Normalize: converted by deterministic, lossless Load normalization.
3. Generic gap: requires a new protocol-neutral construct or a precise extension.
4. Delegate: payload contents are external, but the boundary and byte ownership are explicit.
5. Unsupported: explicitly rejected at the documented stage.

Do not classify a rule as supported merely because its option message exists or Load accepts the DescriptorSet.

## 3. Source inventory

### 3.1 Descriptor and metadata layers

Inspect these source artifacts together:
- eight NAS .proto source files under packages/ca/protocol/nas/v1/;
- public typed options in contracts/nascodec/v1/nas_options.proto;
- embedded rule registry in (nas_file).rules;
- descriptor identity sidecar and exact DescriptorSet bytes;
- generated Python types and generator drift checks;
- full-schema verification, rule readiness, conformance, and coverage evidence.

Do not use generated code as a second schema source. The .proto files and pinned DescriptorSet are the source artifacts. Generated code is a derived view.

### 3.2 Rule registry

The source contract defines nine rule kinds:

| NAS rule kind | Generic design area to evaluate | Initial mapping question |
|---|---|---|
| CONDITIONAL | Condition / Presence | Are expression types, dependencies, direction, and unavailable-fact behavior represented without NAS-specific logic? |
| ELEMENT_LAYOUT | Sequence / Nested / Repeat / Length / Choice / Delegation | Can ordered steps, nested blocks, repeated elements, and explicit termination be normalized compositionally? |
| PLACEMENT | Placement / positioned regions | Are anchors, segment order, shared-octet behavior, and exact boundaries expressible? |
| LENGTH_WIDTH | Primitive / Length | Can width selection and discriminator-dependent cases be represented as typed parameters? |
| ALTERNATE_IEI | Choice / Dispatch | Can primary and alternate wire selectors be represented without an IEI-specific core branch? |
| COUNT | Count / Repeat | Can count source, case selection, and list association be expressed generically? |
| LENGTH_DERIVATION | Length / BoundedRegion | Can measured region, origin, inclusion rules, and case-dependent derivation be represented? |
| CONSISTENCY | Value constraints / cross-field relations | Is this a generic relation contract, a Load constraint, or a Decode/Encode validation rule? |
| DELEGATED_STRUCTURE | Delegation / OpaqueBytes / BoundedRegion | Is the handoff boundary exact, and can bytes be preserved without claiming inner semantics? |

The table is a mapping agenda. The “Generic design area” column names both CoreSyntax constructors and semantic subfeatures. Length, Count, Condition, and Scope are not additional top-level C1–C11 constructors; their representation is governed by [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md). The table is not evidence that these constructs are already supported by Jiesheng.

### 3.3 Layout step inventory

The NAS layout language currently declares:

| Layout step | Generic design area | Required semantic questions |
|---|---|---|
| FIXED_OCTETS | Primitive / Reserved region | Constant value, ownership, and whether the region is emitted or merely checked |
| FIELD | Primitive / Value bridge | Field identity, position, width, value constraints, and cursor source |
| LENGTH_FIELD | Length / BoundedRegion | Prefix width, measured region, prefix inclusion, overflow, and parent cursor |
| DISCRIMINATOR_OCTET | Choice / Dispatch | Selector ownership, consumption, and shared-bit rules |
| ONE_OF_VARIANT | Choice | Branch selection, branch boundary, and selected-value presence |
| REPEATED_ELEMENT | Repeat / Nested | Element plan, count or terminator, progress, and tail behavior |
| CONDITIONAL_BLOCK | Presence / Condition / Sequence | Fact availability, absent consumption, and nested cursor behavior |
| END | Sequence / BoundedRegion | Exact terminal boundary and parent cursor result |
| DELEGATED_PAYLOAD | Delegation / OpaqueBytes | Handoff boundary, ownership, retention, and re-emission |

### 3.4 Other wire metadata

The mapping must also cover:
- field identity, Protobuf type, enum domain, numeric range, byte-length range;
- wire role: header, spare half-octet, mandatory IE, optional IE, decoder-only;
- IEI, IEI width, IE format/category, length indicator and length-width rule;
- encoding order, message direction, optionality and condition rule reference;
- bit coordinate, bit width, fixed/spare bit regions and multi-octet continuation;
- discriminator kind, value, and source (wire type, sibling, ancestor, embedded IEI);
- count and length-derivation references;
- Placement rule references and variable-position metadata;
- consistency and delegated-structure references;
- security-envelope role, selector terms, and opaque payload boundary;
- specification conflicts and their explicit validator treatment;
- unknown IE collection and wire-position/order preservation.

## 4. Readiness must remain explicit

The source registry distinguishes:
- EXECUTABLE;
- EXECUTABLE_WITH_CONTEXT (legacy classification; inspect actual semantics);
- DELEGATED;
- INCOMPLETE;
- SEMANTIC_ONLY.

The mapping must preserve these distinctions.

In particular:
- INCOMPLETE must not become a guessed layout.
- SEMANTIC_ONLY external procedure-state conditions must not be silently evaluated by the base structural Codec.
- DELEGATED means the wire boundary is known while inner payload semantics belong elsewhere.
- A known boundary does not imply the delegated payload is semantically validated.
- Successful Load does not imply Decode/Encode execution support.

The current package records three INCOMPLETE rules across the full registry and 258 external-context conditions as SEMANTIC_ONLY. The mapping report must identify the exact rule IDs and affected messages/fields. It must not turn the aggregate counts into an assumption about which messages are supported.

## 5. NAS-to-CoreSyntax mapping deliverable

Create a machine-readable mapping matrix and a human-readable design report.

Each row must include:
- stable source item ID (field path, option, rule ID, or layout step ID);
- source file and descriptor path;
- protocol clause / contract provenance;
- source type and relevant parameters;
- proposed CoreSyntax constructor and typed parameters;
- normalization steps, if any;
- Load validation and rejection behavior;
- Encode semantics;
- Decode semantics and consumed boundary;
- error and resource behavior;
- composition dependencies;
- source correctness (Verified / Defective / Unresolved); handling (Direct / Normalize / Delegate / Generic gap / Unsupported);
- positive, negative, malformed, and boundary examples;
- linked design section and acceptance IDs.

The first pass inventories all option/rule kinds. The second pass maps every concrete rule and field occurrence. Do not manually duplicate all 833 rules into prose. Keep the machine-readable source inventory linked to the pinned DescriptorSet.

## 6. Minimal-change decision procedure

Schema First starts with wire semantics and checks the source against them. Propose source corrections for errors, ambiguity, competing definitions and missing executable boundaries. Record the defect and migration impact even when Load can work around it.

Before proposing a source Schema change, answer all questions:
1. What exact normative requirement is not represented?
2. Which existing field option, rule payload, or layout step was evaluated?
3. Can Load normalize the current source deterministically and without semantic loss?
4. Can existing generic constructs express the behavior compositionally?
5. Is the issue instead a missing generic construct or an incomplete Jiesheng design?
6. Which typed correction resolves the defect, and what migration is required?
7. What descriptor, registry, generator, consumer, and evidence versions would change?

Only a verified source-schema defect or proven expressiveness gap can justify a change. A preferred Rust type, runtime convenience, or incomplete CoreSyntax proposal cannot.

Any justified Schema correction must be proposed separately. Keep the vendored snapshot unchanged until an explicit, provenance-recorded refresh is approved.

## 7. Completion criteria

This mapping is complete when:
- every wire-affecting NAS option, field metadata item, rule, and layout step has a disposition;
- all 833 rule definitions are accounted for without assuming they are all executable;
- all external-context, delegated, and incomplete cases are identified by stable ID;
- all required generic constructs and composition cases are derived from concrete Schema examples;
- every proposed generic extension has a protocol-neutral justification;
- every proposed Schema change has a documented necessity and minimal diff;
- the mapping is consistent with architecture.md, schema-contract.md, semantic-contracts.md, and protocol-roadmap.md.

This is a design deliverable. It does not authorize Rust implementation.
