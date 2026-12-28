# Existing NAS Schema Mapping Plan

[Grammar, lowering and proof design](../../design/generic-codec/grammar-coverage.md)

**Status:** contract, rule links and layout inventory checked. Clause-level review pending  
**Local baseline:** `examples/NAS/`, copied from source commit 73b5a7cba27c92217933cec87d414cf408812888  
**Purpose:** validate the generic Codec design against the existing NAS Schema while minimizing source changes.

[Framing and conversion](nas-framing.md) · [TypeExpr / Component / WirePlan mapping ledger](nas-type-wire-mapping-ledger.md) · [Verification inventory](../../../references/formal-verification/nas-inventory/README.md)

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
| ELEMENT_LAYOUT | Sequence / Nested / Repeat / Length / Choice / Delegate | Can ordered steps, nested blocks, repeated elements, and explicit termination be normalized compositionally? |
| PLACEMENT | Placement / positioned regions | Are anchors, segment order, shared-octet behavior, and exact boundaries expressible? |
| LENGTH_WIDTH | Primitive / Length | Can width selection and discriminator-dependent cases be represented as typed parameters? |
| ALTERNATE_IEI | Choice / Dispatch | Can primary and alternate wire selectors be represented without an IEI-specific core branch? |
| COUNT | Count / Repeat | Can count source, case selection, and list association be expressed generically? |
| LENGTH_DERIVATION | Length / BoundedRegion | Can measured region, origin, inclusion rules, and case-dependent derivation be represented? |
| CONSISTENCY | Value constraints / cross-field relations | Is this a generic relation contract, a Load constraint, or a Decode/Encode validation rule? |
| DELEGATED_STRUCTURE | Delegate / OpaqueBytes / BoundedRegion | Is the handoff boundary exact, and can bytes be preserved without claiming inner semantics? |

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

## 4.1 NAS-first audit — first evidence pass

**Disposition: PARTIAL INVENTORY / NOT A COMPLETE FIELD-BY-FIELD AUDIT.** This pass reads the pinned local NAS option contract, embedded Registry v8, existing framing inventory, and the mapping plan above. It establishes what the source model already declares and where the generic design must provide semantics. It does not establish that a runtime executes these rules correctly.

### 4.1.1 Reproduced source counts

The Registry v8 embedded in `examples/NAS/schema/nas_rules.proto` contains 833 rule records. Counting the structured `kind` values in that pinned file gives:

| Rule kind | Count | Generic semantic candidate | First-pass disposition |
|---|---:|---|---|
| CONDITIONAL | 380 | Presence + Condition + typed fact/dependency lookup | Normalize candidate; 258 rules are SEMANTIC_ONLY and must remain outside base structural execution |
| ELEMENT_LAYOUT | 205 | Sequence + bounded regions + Choice + Repeat + Delegate | Normalize candidate; each step sequence and termination mode needs an explicit plan contract |
| DELEGATED_STRUCTURE | 115 | Bounded Delegate / OpaqueBytes | 114 are marked DELEGATED; one is INCOMPLETE. Do not equate a known boundary with validated inner contents |
| LENGTH_DERIVATION | 82 | Length + measured region + origin/inclusion policy | Normalize candidate; length origin, included bytes, units, width and parent bound must be explicit |
| COUNT | 28 | Count + Repeat | Normalize candidate; count source and list association must be explicit |
| PLACEMENT | 10 | Placement + region/segment ownership | Generic capability candidate; shared-octet and segment overlap/gap semantics need review |
| ALTERNATE_IEI | 8 | Dispatch alias / selector normalization | Normalize candidate; applies to receive selection and must define Encode's primary selector |
| LENGTH_WIDTH | 3 | Length-width selection | Normalize candidate; selector, direction, default and missing-case behavior must be explicit |
| CONSISTENCY | 2 | Cross-field relation / value constraint | Unresolved ownership between Load, Encode, Decode and higher-level semantic validation |

The counts above are source-registry counts, not unique generic constructors and not supported-runtime counts. The registry has 833 entries; the kind counts sum to 833. The three exact INCOMPLETE rule IDs are:

- `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`
- `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`
- `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`

The pinned registry contains 258 SEMANTIC_ONLY condition rules. These describe external procedure/context applicability and must not be evaluated as if they were purely structural field-presence rules by the base Codec.

### 4.1.2 Wire framing is already richer than BER TLV

The current framing inventory classifies 669 message-content rows into ten observed frame shapes:

| NAS frame shape | Rows | Essential wire behavior | Abstract semantic candidate |
|---|---:|---|---|
| T | 0 in current row inventory | Identifier-only occurrence | Dispatch/presence; no value payload |
| V-1 | 102 | Two fields share one octet; bit ownership selects a nibble | Sequence of bit fields / shared Placement |
| V-3 | 175 | Fixed-width value, no tag or length | Fixed-width primitive |
| V-tail | 1 | Value consumes the declared remaining parent region | Bounded remainder / explicit tail policy |
| TV-1 | 35 | Tag and value share an octet | Tagged selector + bit field |
| TV-3 | 21 | Full tag followed by fixed-width value | Tagged fixed-width value |
| LV-4 | 8 | One-octet length followed by value | Length + bounded value |
| TLV-4 | 201 | One-octet IEI, one-octet length, value | Tagged + Length + bounded value |
| LV-E-6 | 18 | Two-octet big-endian length followed by value | Length + bounded value |
| TLV-E-6 | 108 | IEI, two-octet big-endian length, value | Tagged + Length + bounded value |

These counts sum to 669. The framing source is [nas-framing.md](nas-framing.md). T is a defined protocol format but has no row in this particular message-content inventory; do not infer that the format is unsupported.

This inventory demonstrates why “ASN.1-inspired” must describe the abstract type vocabulary only. NAS's T/V/TV/LV/TLV/LV-E/TLV-E framing is not BER Identifier/Length/Contents. Even where both use a tag and a length, their tag domains, length semantics, boundaries, and field placement are independently defined.

### 4.1.3 First-pass mapping from NAS source semantics

| Concrete NAS source feature | Abstract type/semantic relationship | Wire-plan responsibility | Status from this pass |
|---|---|---|---|
| Message and IE value structures | Sequence-like ordered record | Preserve declaration/order metadata and exact parent region | Candidate mapping; verify each concrete structure |
| Protobuf oneof with discriminator metadata | Choice-like selected alternative | Read selector from wire, sibling, ancestor or embedded IEI; enforce branch boundary | Candidate mapping; selector source is typed in NAS options |
| Optional IE | Optional field | Absence consumes zero bytes; presence is decided by IE dispatch, not by guessing from remaining bytes | Existing framing contract; full generic composition review pending |
| Conditional IE | Optional + PresenceCondition | Evaluate only when all declared facts are available; preserve SEMANTIC_ONLY as higher-layer metadata | Partial; external-context rules not base Codec execution |
| Repeated IE/list | SequenceOf-like repetition, not necessarily ASN.1 SEQUENCE OF semantics | Count-, marker-, or parent-end termination; enforce progress and preserve order | Candidate mapping; each termination mode requires separate contract |
| V / TV / shared half-octet | BitString / fixed-width scalar | Absolute bit coordinates, MSB convention, shared-octet ownership | Framing examples exist; full Placement composition review pending |
| TLV / TLV-E / LV / LV-E | Length-delimited field | Prefix width, big-endian interpretation, measured contents, parent containment | Framing examples exist; generic Length/BoundedRegion contract remains proposed |
| Alternate IEI | Selector alias / dispatch normalization | Accept declared alternate selector on Decode; emit prescribed primary selector on Encode | 8 registry rules; exact message-scoped alias behavior required |
| Placement segments/trailers | Layout metadata, not an ASN.1 type constructor | Anchor resolution, segment order, ownership, holes, overlap and exact end | 10 rules; generic gap/overlap policy still needs closure |
| Delegated payload | OpaqueBytes or bounded Delegate | Exact handoff region, retention, and whether the delegate must consume all bytes | 114 delegated rules; no claim of inner semantic validation |
| Unknown optional IE | Unknown extension/opaque field, if protocol contract permits | Preserve bytes, order and identity/selector as required; otherwise reject explicitly | Must be traced per message/profile; not inferable from a generic Unknown field |
| Security-protected NAS envelope | Envelope + bounded opaque payload | Separate outer header/sequence number/security fields from payload boundary | Existing source metadata; protected-payload interpretation is a separate layer |

“Choice-like” is a relationship at the abstract value level. It does not mean that NAS uses ASN.1 CHOICE tagging. A NAS discriminator may be a wire octet, a sibling field, an ancestor field, or an embedded IEI. Those are different wire plans for the same broad selected-alternative semantics.

### 4.1.3.1 Mapping the NAS inventory into the two-plane model

The previous table identifies broad source families. This overlay makes the separation explicit. It is a category-level mapping agenda, not a completed 833-rule or 669-row field ledger.

| NAS source evidence | Candidate TypeExpr | Component / Constraint | WirePlan | Evidence status / caveat |
|---|---|---|---|---|
| Protobuf scalar field used as a numeric code/value | Integer or Enumerated | Stable FieldId; carrier and directional value domains; enum code map | PrimitiveEncoding with explicit width, signedness, byte/bit order and position binding | Protobuf storage type is not enough to choose Integer vs Enumerated or infer wire width |
| Protobuf field representing a bit vector/flags | BitString only when bit identity/length are abstractly significant; otherwise Integer/Enumerated may be correct | FieldId; SIZE in bits where applicable; reserved-bit policy kept separate | PrimitiveEncoding plus explicit bit-coordinate/ownership binding | Requires protocol-clause review; wire width alone does not prove BitString |
| Protobuf bytes field | OctetString | FieldId; SIZE in octets; retention/interpretation policy | Primitive octet operation, Region, OpaqueBytes, or Delegate according to semantics | Bytes storage alone does not establish opacity or delegation |
| Protobuf message field | Sequence, Choice, SequenceOf, or TypeRef according to its declared abstract structure | Child Components, identities, constraints and lexical scope | SequenceLayout / ChoiceLayout / SequenceOfLayout / bounded child Region | Do not assume every message is a Sequence; inspect oneof, repeated fields and reusable definitions |
| Protobuf repeated field | SequenceOf when the protocol value is an ordered collection | Repeated Component identity; independent Encode/Decode cardinality; duplicate/order contract | SequenceOfLayout with explicit termination, progress and resource limit | Protobuf repetition alone does not establish wire termination or protocol cardinality |
| Protobuf oneof + NAS discriminator metadata | Choice | Alternative identity, branch constraints and selector mapping | ChoiceLayout with AtCursor / AvailableFact / Positioned selector source | The selector can be outside the oneof payload; preserve source-specific ownership and boundary |
| IE presence/category metadata | Existing value TypeExpr unchanged | Component.PresenceSpec: Required / Optional / Conditional; Defaulted only if source semantics support it | Parent layout include/skip decision; no independent byte-consuming Presence node | M/O/C mapping is semantic; Encode and Decode rules remain separate |
| CONDITIONAL rules | Existing field TypeExpr unchanged | Typed Condition, direction, fact identity/scope, and source classification | Conditional child inclusion only when facts determine framing; otherwise semantic metadata remains outside base WirePlan | SEMANTIC_ONLY external applicability is not a wire predicate |
| IE format / IEI / alternate IEI | No new abstract type | IE identity, selector domain, alias relation and profile scope | Identifier extraction, length framing and ProfilePlan.DispatchTable / ChoiceLayout as appropriate | NAS T/V/TV/LV/TLV formats are not BER TLV |
| LENGTH_WIDTH / LENGTH_DERIVATION / COUNT | Child TypeExpr unchanged | Typed determinant reference, unit, value range, cardinality implication only when justified | Region boundary / SequenceOfLayout termination | Length, Count and SIZE/Cardinality are distinct; no implicit conversion |
| PLACEMENT / shared octet / trailer | Existing Component types | Segment-to-FieldId bindings, active-path conditions, shared-bit ownership | Placement with anchor, coordinate frame, regions and masks | Requires per-rule anchor/overlap/gap review |
| DELEGATED_STRUCTURE | Declared delegated TypeExpr if known; otherwise bounded OctetString value | Interface identity, supported directions, retention and provenance | OpaqueBytes only if no inner codec runs; Delegate if another codec is invoked | DELEGATED readiness does not prove inner payload semantics |
| Unknown optional IE | Profile-defined unknown value representation; possibly retained OctetString | Unknown identifier identity, order, duplicate and retention policy | Bounded unknown-IE capture under the enclosing IE framing | Accept/preserve behavior must be justified per Profile; do not infer from ASN.1 extension terminology |

#### Classification rules for the field-level ledger

1. Determine the abstract value from the normative protocol definition first. Use Protobuf type only as a storage/descriptor clue.
2. Record Component identity, Presence, constraints, and provenance independently from the TypeExpr.
3. Record every wire fact separately: selector/identifier, width, unit, byte/bit order, boundary origin, inclusion, placement, and tail policy.
4. Distinguish a numeric code from a bit vector. A small width does not make a numeric field a BitString.
5. Distinguish a bounded OctetString from OpaqueBytes. Opacity is a policy about interpretation and retention.
6. Distinguish repeated-value order/cardinality from wire termination. A list may be bounded by a parent Length without a Count field.
7. Distinguish message dispatch from in-message Choice. Only normalize them when their complete observations and errors are equivalent.
8. Attach one of Verified / Defective / Unresolved to source correctness and one of Direct / Normalize / Delegate / Generic gap / Unsupported to handling. These dimensions remain independent.

The next field-level ledger must retain the source path and normative clause for every row. Rows without a clause or exact source path remain Unresolved; they must not be promoted to Verified merely because the descriptor parses.

### 4.1.4 What the NAS source contract already provides

The pinned `nascodec.v1` options contract explicitly declares:
- seven IE formats: V, T, TV, LV, TLV, LV-E and TLV-E;
- IE categories and independent presence values (mandatory, optional, conditional);
- wire roles (header, spare half-octet, mandatory IE, optional IE);
- repetition classifications;
- length indicator widths including NONE, one octet and two octets;
- discriminator kinds and discriminator sources (wire type octet, sibling field, ancestor field, embedded IEI);
- nine rule kinds and five rule-readiness states;
- structured layout steps, placement segments, condition expressions, count/length derivations, consistency rules and delegated boundaries.

This is strong source-model coverage. It is not proof that all option combinations are semantically valid, that all rules are executable, or that the generic engine already implements them.

### 4.1.5 Generic capability gaps and decisions exposed

The first pass identifies the following design questions. They are not automatic authorization to add constructors.

| ID | Question / likely gap | Required design decision |
|---|---|---|
| NAS-GAP-01 | Shared octet and half-octet fields | Define bit ownership, shared cursor consumption, read-modify-write and overlap rules independently of byte-level Sequence |
| NAS-GAP-02 | Selector source diversity | Define one generic Choice/Dispatch contract parameterized by selector source and scope, or justify separate plan nodes; no NAS-specific runtime branch |
| NAS-GAP-03 | Conditions with unavailable/external facts | Separate structural presence from procedure applicability; specify KnownAbsent, NotYetAvailable and ExternalInputMissing behavior |
| NAS-GAP-04 | Multiple length forms and origins | Define measured region, prefix inclusion, origin, unit, width selection, checked arithmetic and parent containment |
| NAS-GAP-05 | Repetition with count/marker/end | Define termination mode, progress, empty-element policy, count agreement and tail handling |
| NAS-GAP-06 | Placement and trailers | Define coordinate frames, anchors, segment ownership, holes, mutually exclusive overlap and exact parent consumption |
| NAS-GAP-07 | Unknown/alternate IE handling | Define per-profile receive acceptance, preservation, ordering and Encode selector policy |
| NAS-GAP-08 | Delegated payloads | Define exact handoff boundary, retention, delegate contract and full-consumption/remainder policy |
| NAS-GAP-09 | Consistency rules | Decide which relations are static Load checks, structural Encode/Decode checks, or higher-layer protocol validation |
| NAS-GAP-10 | Incomplete rules | Fail closed for affected message/field; no guessed layout and no claim of full-profile support |

### 4.1.6 Audit boundary and next work unit

This pass is a source-inventory and semantic-family audit. It does **not** yet enumerate every one of the 833 rules against its concrete message/field path, nor every one of the 669 rows against an independently re-derived normative clause. The following remain open:

1. Resolve the three INCOMPLETE rules to exact affected message/field paths and their blocking scope.
2. Enumerate all 258 SEMANTIC_ONLY condition rules and group them by external fact namespace and protocol procedure.
3. Reconcile all 114 DELEGATED rules with their exact byte boundary and delegate owner.
4. Map all 205 ELEMENT_LAYOUT rules to the nine declared step kinds and classify termination modes.
5. Audit all 10 PLACEMENT rules for anchors, segments, shared-octet ownership, holes and overlap.
6. Join the 669 framing rows to stable Descriptor field paths and concrete source clause references.
7. For every mapped construct, specify independent Encode and Decode obligations and positive/negative/boundary witnesses.

**NAS-first gate:** do not begin PFCP or GTP detailed mapping until this NAS mapping/gap audit has been completed and independently reviewed. Do not begin Rust production implementation. The immediate next work unit is item 1 above: resolve the three INCOMPLETE rule IDs and determine their exact impact on NAS message coverage.


### 4.1.7 Exact impact of the three INCOMPLETE rules

The three rules were traced from the registry into the pinned message/IE source definitions. Their impact is not “three whole protocol messages are unsupported”; each blocks a specific structural branch or value path.

| Rule ID | Concrete source path | Why the boundary/shape is incomplete | Strict behavior | What would close the gap |
|---|---|---|---|---|
| `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` | `Non3gppDelayBudget.delay_budgets[]` → `Non3gppDelayBudgetEntry.packet_filter_present` → conditional `packet_filters` | Each entry has a 2-octet delay value and a flag octet. The optional QFI list has an explicit count. The optional packet-filter list, however, has neither a count nor a per-entry length. The referenced PacketFilterList framing relies on a QoS-rule operation/count that this IE does not carry. Concatenated delay-budget entries therefore do not provide a determinable boundary for this branch. | Fail closed when PFPI selects the packet-filter-list branch. Do not guess a count or consume the remainder as if it belonged to this entry. Other fields/branches are not automatically invalidated by this one rule. | Normative clarification or a verified discriminator/boundary source that makes the packet-filter list end derivable per entry. A generic Repeat/Choice constructor cannot manufacture missing wire information. |
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | `PacketFilterComponent.component.unknown` → `UnknownPacketFilterComponent.value` | The component type octet is known, but the unknown type's value width is defined by that type. The schema does not know the type's length rule, so it cannot locate the next component. The enclosing packet-filter region may bound the overall contents, but that alone does not identify internal component boundaries when further components follow. | Preserve the type octet and uninterpreted bytes only when an independently known boundary makes the value unambiguous (for example, a proven final remainder case). Otherwise stop decoding this packet-filter contents region / reject the affected unknown branch. Do not continue parsing at a guessed offset. | Add the normative type-to-width rule for the unknown component, or a proven enclosing grammar rule that uniquely delimits it. The current descriptor explicitly says the external type owner is unidentified; no generic decoder can infer it. |
| `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` | `SorGeographicalAreaDescriptions.descriptions[]` → `SorGeographicalAreaDescription.type_of_shape` + `shape_description` | The outer list has an explicit one-octet count. Each entry has a one-octet shape type, but the following description width is defined by TS 23.032 Table 2a / §7.3. The NAS source does not pin the TS 23.032 version or carry the complete type-to-width mapping; at least one shape is variable-width. Thus the start is known but the end of each item is not. | Fail closed for the affected geographical-area-description sequence until each shape type's width/termination is known. The outer count alone cannot determine the byte boundary of each entry. | Pin the applicable TS 23.032 edition and transcribe/validate its type-to-width and variable-shape rules into an explicit typed mapping or delegate contract. Confirm exact consumption for each shape before enabling the path. |

#### Scope conclusion

- These are **three localized capability/source-boundary blockers**, not evidence that the entire 5GMM or 5GSM message set is unsupported.
- The first blocks the packet-filter-present branch of Non-3GPP Delay Budget entries; its QFI-counted branch has a separate explicit count.
- The second blocks safe continuation after an unknown packet-filter component unless its value boundary is independently known.
- The third blocks parsing entries whose shape-description width cannot be derived from the pinned source contract.
- All three are currently recorded with fail-closed behavior. They must remain visible in the NAS support matrix until their source facts are resolved.
- A new generic constructor is not the default remedy. These cases primarily expose missing or unresolved protocol boundary facts. The engine must not invent them.

The next audit action is to identify the exact enclosing IE/message paths for these fields and determine whether each rule blocks the whole enclosing IE, only the affected branch, or only forward continuation after an unknown element. This scope must be grounded in the relevant parent layout and normative clauses before a support claim is made.


### 4.1.8 ELEMENT_LAYOUT rule and step-kind census

A structured pass over all 205 ELEMENT_LAYOUT rule blocks counted nested step occurrences and repetition termination declarations. This is a source census, not a runtime execution result.

| Layout step kind | Declared in options contract | Occurrences in 205 rules | Audit note |
|---|---:|---:|---|
| FIELD | Yes | 447 | Most common value/field emission step |
| REPEATED_ELEMENT | Yes | 80 | Every occurrence declares a termination mode |
| END | Yes | 205 | One terminal step per layout rule in this registry |
| LENGTH_FIELD | Yes | 79 | Must be reconciled with the 82 LENGTH_DERIVATION rules; these are different inventories |
| ONE_OF_VARIANT | Yes | 29 | Choice-like branch emission; discriminator source must be traced separately |
| CONDITIONAL_BLOCK | Yes | 64 | Presence/condition composition |
| DISCRIMINATOR_OCTET | Yes | 1 | Explicit wire discriminator step is rare; most selectors are carried by field metadata/oneof declarations |
| FIXED_OCTETS | Yes | 0 | Declared step kind but unused in current Registry v8 layouts; fixed/reserved bit regions are represented elsewhere |
| DELEGATED_PAYLOAD | Yes | 0 | Declared step kind but unused in current Registry v8 layouts; delegation is currently represented through field/rule metadata |

The 80 repeated-element steps partition exactly by termination declaration:

| Termination | Occurrences | Consequence |
|---|---:|---|
| ELEMENT_COUNT | 26 | Count must be resolved and checked against the bounded parent region |
| CONTAINER_END | 53 | The current parent end is the termination boundary; the element plan must guarantee progress |
| NEXT_MARKER | 1 | The marker is a grammar-level boundary; lookahead width, marker ownership and collision behavior must be explicit |

The only NEXT_MARKER occurrence is `R-EPCO-CONTAINER-LAYOUT`. It separates the protocol-options list from the additional-parameters list using a two-octet container identifier. This is not equivalent to a BER EOC marker: it is a NAS-specific semantic discriminator whose values are defined by the NAS rule.

Two important reconciliation points follow:

1. The 79 LENGTH_FIELD steps and 82 LENGTH_DERIVATION rules are not expected to have equal counts. A single derivation may be referenced by multiple layouts, and some derivations are attached to field metadata outside an ElementLayout step. The audit must join by stable rule ID, not compare totals.
2. The zero occurrences of FIXED_OCTETS and DELEGATED_PAYLOAD do not prove that fixed regions or delegated data are absent. The source contract also carries fixed_bit_regions, value-source/delegation metadata and DELEGATED_STRUCTURE rules. Their ownership and execution path must be traced through those other declarations before any step kind is removed or declared redundant.

The next detailed pass should classify each of the 205 layout rules by: root element message, ordered nested step tree, referenced condition/count/length/delegation rules, selector source, termination, exact parent boundary, and Encode/Decode behavior. The aggregate counts above are only a navigation index.


### 4.1.9 Recursive ElementLayout census and reference closure

The full recursive tree was counted, not just the outer step list. The 205 rules contain **905 step occurrences**. The maximum nesting depth is two. The 82 nested steps all occur inside CONDITIONAL_BLOCK steps.

| Step kind | Total | Outer level | Nested in a block | Generic lowering candidate |
|---|---:|---:|---:|---|
| FIELD | 447 | 378 | 69 | Primitive, Nested, or a field-backed bounded value; inspect field metadata before choosing |
| REPEATED_ELEMENT | 80 | 74 | 6 | Repeat + element subplan; count, container-end, or marker termination |
| END | 205 | 205 | 0 | Terminal assertion against the element's already-established boundary |
| LENGTH_FIELD | 79 | 74 | 5 | Length primitive + BoundedRegion; derivation and width are separate inputs |
| ONE_OF_VARIANT | 29 | 27 | 2 | Choice branch selected through Protobuf oneof plus NAS discriminator metadata |
| CONDITIONAL_BLOCK | 64 | 64 | 0 | Presence wrapping an ordered child Sequence |
| DISCRIMINATOR_OCTET | 1 | 1 | 0 | Choice selector read/write at the declared wire position |
| FIXED_OCTETS | 0 | 0 | 0 | Declared but not used as an ElementLayout step in Registry v8 |
| DELEGATED_PAYLOAD | 0 | 0 | 0 | Declared but delegated boundaries are currently carried by field/rule metadata |

The 82 nested steps comprise 69 FIELD, 6 REPEATED_ELEMENT, 5 LENGTH_FIELD and 2 ONE_OF_VARIANT steps. They are not a third or separate grammar. They are child operations inside a conditional block. Therefore lowering a CONDITIONAL_BLOCK to a bare boolean guard is insufficient: it must lower to Presence(condition, Sequence(children)) and preserve the child sequence's cursor and region contract.

#### Layout graph and source references

| Check | Result |
|---|---:|
| Unique ElementLayout rules | 205 |
| Unique `element_message` values | 205 |
| Direct source references from the seven NAS message/IE files | 245 occurrences / 191 unique rules |
| Nested `element_layout_rule_id` references inside the registry | 145 occurrences / 105 unique rules |
| Rules covered by the union of direct and nested references | 205 / 205 |
| Rules referenced only by a parent layout | 14 |
| Rules referenced directly by a message/field, but not as a nested child | 100 |
| Unreferenced layout rules | 0 |
| Unresolved nested layout references | 0 |
| Cycles in the ElementLayout reference graph | 0 |

The 14 nested-only rules are legitimate child layouts. They must not be mistaken for orphan definitions. The 100 direct-only rules are entry layouts that are not referenced as children by another ElementLayout. The remaining 91 rules participate in both roles. All 205 have a traceable entry point or parent edge.


A typed-reference check also covered the non-layout rule edges in all 905 steps:

| Reference | Occurrences | Resolution |
|---|---:|---|
| `element_layout_rule_id` | 145 | All resolve to an existing ELEMENT_LAYOUT rule |
| `length_derivation_rule_id` | 84 | All resolve to an existing LENGTH_DERIVATION rule |
| `count_rule_id` | 31 | All resolve to an existing COUNT rule |
| `condition_rule_id` | 64 | All resolve to an existing CONDITIONAL rule |

In addition, all 48 FIELD steps that reference a nested layout name a field present in their `element_message`. All 27 `length_from_field` references (24 on FIELD and 3 on CONDITIONAL_BLOCK) resolve to a sibling field in that message. No unresolved typed reference was found in these audited edges.

This establishes reference closure for the current local registry. It does not establish normative correctness or Runtime support.

### 4.1.10 Concrete lowering obligations and two unresolved source contracts

The step census exposes several composition requirements that a generic lowering pass must preserve.

1. **FIELD is not synonymous with Primitive.** Of 447 FIELD steps, 48 carry an `element_layout_rule_id`, and 24 carry `length_from_field`. The lowering decision must inspect the field's value type, nested layout, length source, and region. A blanket FIELD → Primitive translation loses nested framing and sibling-derived lengths.

2. **Repeat is structurally complete in the source.** All 80 REPEATED_ELEMENT steps have an element-layout reference and an explicit termination. The 26 ELEMENT_COUNT steps all have a count-rule reference. The other 53 use CONTAINER_END. The single NEXT_MARKER step is `R-EPCO-CONTAINER-LAYOUT`; it has a two-octet marker and eight declared marker values. The marker is not consumed by that repeated list. Load must resolve the marker set and prove a positive progress/boundary rule for the repeated child.

3. **Conditional layout blocks are structurally executable.** All 64 CONDITIONAL_BLOCK steps have a condition-rule reference, and all 64 references resolve to EXECUTABLE rules. None refers to SEMANTIC_ONLY. This is distinct from the 258 SEMANTIC_ONLY field-applicability conditions in the registry. The base structural Codec must not expand its evaluation scope to those external procedure conditions.

4. **Choice selection is distributed across source metadata.** The 29 ONE_OF_VARIANT steps name the selected oneof field. The member discriminator value, discriminator kind, and discriminator source are carried by the member's field metadata. Two steps set `shares_discriminator_octet`. Lowering must join the oneof declaration, branch metadata, and selector source; the step alone is not a complete Choice specification.

5. **Length width is not always a property of the step.** All 79 LENGTH_FIELD steps reference a length-derivation rule. 53 also state an explicit step width (38 one-octet and 15 two-octet). The remaining 26 obtain width from the length field metadata and/or a linked LENGTH_WIDTH rule: 24 have a field `bit_width` declaration, while two use a discriminator/direction-dependent width rule. This split is not itself a defect, but the precedence among these sources must be explicit in lowering.

#### Unresolved width precedence: AdditionalParameter.length

The local source contains a concrete unresolved declaration:

- Layout: `R-EPCO-ADDITIONAL-PARAMETER-LAYOUT`
- Field: `AdditionalParameter.length`
- Field metadata: `bit_width: 8` and `length_width_rule_id: R-EPCO-CONTAINER-LENGTH-WIDTH`
- Width rule: selects one or two octets according to `container_identifier` and message direction; for MS-to-network, container identifiers 0041H, 0051H and 0056H select two octets.

The options contract describes `bit_width` as the field's wire width and separately says the referenced length-width rule governs the field. It does not state an explicit precedence rule between these two declarations. The layout step itself does not provide a width. Therefore this must remain **UNRESOLVED** until the source contract states whether the width rule overrides the field's `bit_width`, whether the latter is erroneous, or whether the two fields have different intended meanings. Do not silently choose eight bits or silently override it.

#### Required dynamic-width composition: ServiceLevelAaParameter.length

`R-SERVICE-LEVEL-AA-PARAMETER-LAYOUT` is a second concrete composition case. The embedded parameter type selects a length width of NONE, one octet, or two octets. For type 0AH, there is no length field and the selected value shares the parameter-type octet; other listed types carry a one- or two-octet length. The source marks the oneof value with `shares_discriminator_octet: true`.

The generic plan must represent this as one selector-dependent composition. It must not unconditionally emit/read a length prefix. The NONE case must also preserve exact bit ownership and cursor consumption of the shared octet.

#### END does not create a boundary

Every layout has one END step, but END carries no width or boundary source. Its source comment says it marks the end of the element. The normalized plan must treat END as a terminal assertion against a boundary established by the enclosing message, length, count, fixed-width field, marker, or parent region. END must not itself consume the parent's remaining bytes or invent an element length. If the enclosing source does not establish a unique end, Load must reject the affected plan as incomplete/ambiguous.

#### Current disposition

- The 905-step tree and all 205 layout references are structurally closed in the pinned source.
- Most step families have direct candidates in the existing C1–C11 grammar, but this is not proof that every composition is already fully specified.
- The width precedence for `AdditionalParameter.length` and the exact END-to-parent-boundary lowering remain open design/source-contract decisions.
- The ServiceLevel AA NONE/one/two-octet case is a mandatory composition witness for Choice, LengthWidth, BoundedRegion and shared-octet ownership.
- No new constructor is justified by this census alone. Resolve the source contract and composition rules first.


#### Normative cross-check for EPCO length width

The direction-dependent width rule is not an inference from the local Schema. The pinned Registry rule `R-EPCO-CONTAINER-LENGTH-WIDTH` was compared with the official ETSI publication of 3GPP TS 24.008 V19.5.0:

- In §10.5.6.3, Figure 10.5.136 NOTE, the two-octet container identifiers for network-to-MS are `0023H`, `0024H`, `0030H`, `0031H`, `0032H`, `0041H`, `0051H`, and `0056H`.
- For MS-to-network, the two-octet identifiers are `0041H`, `0051H`, and `0056H`.
- NOTE 2 states that when one of these two-octet containers is included, Extended Protocol Configuration Options under §10.5.6.3A shall be used.

The local `R-EPCO-CONTAINER-LENGTH-WIDTH` rule matches these identifier sets and directions exactly. The dynamic width rule is therefore supported by the pinned normative source. The remaining issue is only how the source Schema's `bit_width: 8` annotation on `AdditionalParameter.length` interacts with the linked dynamic width rule. The mapping must preserve the dynamic 8/16-bit wire width; it must not reduce the protocol rule to a fixed one-octet length.

Normative source: [ETSI TS 124 008 V19.5.0, §10.5.6.3, Figure 10.5.136 (PDF p. 658)](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=658) and [NOTE 2 / Extended PCO (PDF p. 675)](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=675).

### 4.1.11 Placement rule and segment audit

All ten PLACEMENT rules were traced to their field metadata and parent messages.

| Property | Result |
|---|---:|
| Placement rules | 10 / 10 EXECUTABLE |
| Placement kind | 10 TRAILER_AFTER_BLOCK; 0 ABSOLUTE_OFFSET |
| Ordered segments | 24 |
| Segment field references | 25 |
| Distinct parent messages | 10 |
| Anchors resolving in the parent message | 10 / 10 |
| Anchors that are ordinary fields | 8 |
| Anchors that are Protobuf oneof groups | 2 |
| Segment numbers contiguous from 1 | 10 / 10 rules |
| Duplicate field references | 0 |
| Fields marked `variable_position=true` | 25 / 25 |
| `shares_octet_with_previous=true` segments | 0 |

The ten parent messages are `QosRule`, `CipheringDataSet`, `LadnInformationEntry`, `NssrgValuesForSnssai`, `ExtendedCagInformationListEntry`, `NsagEntry`, `ExtendedLadnEntry`, `OnDemandNssaiInformation`, `PduAddress`, and `ProtocolDescriptionEntry`.

#### Three legal shared-octet segment examples

The source has no segment-to-previous-segment shared-octet declaration. It does have three segments containing multiple logical fields that occupy disjoint bit ranges of the same octet:

| Placement rule / segment | Fields | Bit ranges |
|---|---|---|
| `R-QOSRULE-TRAILER-OCTETS` / segment 2 | `segregation`, `qos_flow_identifier` | bit 7; bits 6..1 |
| `R-5GMM-CIPHERING-DATA-SET-TRAILER` / segment 1 | E-UTRA spare bits, E-UTRA length | bits 8..5; bits 4..1 |
| `R-5GMM-CIPHERING-DATA-SET-TRAILER` / segment 3 | NR spare bits, NR length | bits 8..5; bits 4..1 |

These are intra-segment shared-octet cases. They are represented by multiple fields in one segment and their bit coordinates. They are not represented by `shares_octet_with_previous`, which concerns the relationship between adjacent segments. The generic Placement/Primitive ownership rule must assign disjoint bit owners and reject overlapping active writes.

#### Anchor and ElementLayout composition

- Eight anchors are ordinary fields. Two anchors are oneof groups: `QosRule.packet_filter_list` and `PduAddress.pdu_address_information`.
- Eight layout-backed cases have the anchor and trailer fields in the expected order in their ElementLayout.
- `QosRule` has an ElementLayout, but the `packet_filter_list` oneof is represented by two consecutive FIELD steps for `packet_filter_identifiers` and `packet_filters`. The Placement anchor names the oneof group, not either member. Lowering must recognize the two alternatives as one Choice node and place the trailer after that Choice.
- `PduAddress` has no dedicated ElementLayout rule in this Registry. Its source message orders `pdu_session_type_value`, `si6lla`, the `pdu_address_information` oneof, and the optional SMF link-local address through `encoding_order` 1–4. The Placement rule anchors after the oneof. This is a distinct lowering path: the generic compiler must derive the ordered Sequence and Choice from the Descriptor and field metadata, then attach Placement to the Choice boundary. It must not require a NAS-specific branch.

For the other eight layout-backed messages, the anchor and ordered segment fields align with the ElementLayout field sequence. All 25 segment fields resolve in their parent message and carry the matching Placement rule ID.

#### Placement lowering contract exposed by NAS

The source Placement rule provides the placement kind, `after_block` name, segment order, field membership, and inter-segment shared-octet flag. The field metadata provides variable-position status, bit coordinates where applicable, value width/length/delegation, presence, and encoding order.

A deterministic lowering must therefore:

1. Resolve `after_block` to a Field node or a complete Choice node, not merely to a raw field-name string.
2. Resolve each segment's fields to the same parent message and preserve their declared order.
3. Derive each segment start from the anchor end and preceding segment extents. A variable-width field must supply a unique end through its own length, nested plan, or bounded parent.
4. Interpret `bit_octet` / `bit_msb` relative to the segment origin where the source contract says so. Construct a bit-owner map and reject overlapping active owners.
5. Distinguish intra-segment shared-octet fields from `shares_octet_with_previous` between segments.
6. Reject unresolved anchors, missing field references, ambiguous extents, gaps not permitted by the profile, and overlapping segment ownership at Load or the earliest stage where the facts become known.

The current NAS inventory does not exercise ABSOLUTE_OFFSET or inter-segment shared-octet placement. Their generic contracts still require independent witnesses; they must not be claimed as NAS-tested.

#### Current Placement disposition

The ten NAS Placement rules are source-complete at the registry/reference level. They do not justify a new constructor. They do expose two mandatory lowering witnesses: a Placement anchored after a Choice represented by oneof member FIELD steps (`QosRule`), and a Placement anchored after a Choice in a message without a dedicated ElementLayout (`PduAddress`). Shared-octet ownership must be checked with the three disjoint-bit examples above. Placement remains PROPOSED until its hole, overlap, inactive-branch, cursor, and resource contracts are independently reviewed.


### 4.1.12 Protobuf oneof-to-Choice representation census

The seven NAS message/IE source files contain **35 oneof groups with 154 member fields**. They do not all use the same ElementLayout representation.

| Source representation | Groups | Member fields | Mapping obligation |
|---|---:|---:|---|
| Explicit `ONE_OF_VARIANT` step whose `field` names the oneof group | 29 | 130 | Lower the group to one Choice using the step and its selector contract |
| Member alternatives listed as separate FIELD steps | 2 | 8 | Group the FIELD steps by the Protobuf oneof declaration before lowering; do not treat them as independent optional fields |
| No ElementLayout rule for the oneof's message | 4 | 16 | Build the Choice from the Descriptor oneof and typed field metadata; derive order from the source metadata |

The 29 `ONE_OF_VARIANT` steps correspond to 29 distinct oneof groups, not 29 individual alternatives. The two member-step cases are:

- `QosRule.packet_filter_list`: `packet_filter_identifiers` and `packet_filters` appear as consecutive FIELD steps. Both are selected by the sibling `rule_operation_code`. The Placement rule anchors after the oneof group.
- `RemoteUeProtocolAndAddressInformation.address_information`: its six alternatives appear as FIELD steps. They must still form one exclusive Choice, not six independently optional fields.

The four groups without a dedicated ElementLayout rule are:

- `FiveGsMobileIdentity.identity`
- `SuciIdentity.suci_content`
- `ServiceLevelAaServerAddress.address`
- `PduAddress.pdu_address_information`

These are not automatically unsupported. They demonstrate that ElementLayout is not the only source of wire structure. The Descriptor's oneof membership, field `encoding_order`, discriminator source, condition and nested message metadata may together define the Choice. The PDU Address case is also the oneof anchor used by `R-PDU-ADDRESS-SMF-LINK-LOCAL-PLACEMENT`.

#### Choice normalization rules required by the census

1. A Protobuf oneof group is one value-level exclusive choice. It must not be lowered as a set of unrelated Optional fields merely because the ElementLayout lists member FIELD steps.
2. `ONE_OF_VARIANT.field` identifies the oneof group. The selected branch's wire discriminator may be supplied by a sibling field, ancestor field, embedded IEI, wire type octet, or an explicit condition. These sources are not interchangeable.
3. If the oneof has no ElementLayout, the normalizer must establish a deterministic ordered parent Sequence from the accepted field metadata and recursively lower each alternative. It must reject a missing or ambiguous selector/boundary rather than infer one from Protobuf field numbers.
4. Encode must require exactly one selected member when the protocol contract requires a choice. Decode must select exactly one branch from the declared wire selector and reject unknown/ambiguous values according to the profile's unknown-branch policy.
5. The branch's value layout and the selector's physical ownership must be separate. A discriminator may be a sibling/ancestor field already consumed by the parent and must not be emitted a second time by the Choice branch.

Sections 4.1.13 and 4.1.14 separate selector coverage from boundary and semantic checks.


#### First selector traces: six representative oneof groups

The following six groups have now been traced far enough to identify the selector and the required Choice composition. This is a partial trace, not completion of all 35 groups.

| Group | Selector source | Branches / condition | Generic composition and open point |
|---|---|---|---|
| `QosRule.packet_filter_list` | Sibling `rule_operation_code` | Modify-and-delete selects packet-filter identifiers; create/add/replace selects full packet filters. Delete-existing and modify-without-modifying carry no list. | Presence(condition) around a two-branch Choice. The zero-list operations must not be represented as an empty selected branch unless the value contract explicitly says so. |
| `RemoteUeProtocolAndAddressInformation.address_information` | Composite sibling facts: `protocol_used`, `udp_port_range_for_ipv4_indicator`, `tcp_port_range_for_ipv4_indicator` | Six branches cover IPv4 with no/UDP/TCP/both port ranges, IPv6, and Ethernet. Unstructured and No-IP-info protocols carry no address-information branch. | Presence + Choice with a composite selector expression. `protocol_used` alone is insufficient for the four IPv4 alternatives. |
| `FiveGsMobileIdentity.identity` | Sibling `type_of_identity` | Seven variants: 5G-GUTI, IMEI/IMEISV, SUCI, 5G-S-TMSI, MAC, EUI-64, and No Identity. | Choice with an empty No-Identity branch. The type-dependent bits in the first value octet are separate conditional bit fields and must not be absorbed into the later identity payload. |
| `SuciIdentity.suci_content` | Ancestor `FiveGsMobileIdentity.supi_format` | IMSI format selects SUCI-IMSI; NAI/GCI/GLI formats select SUCI-NAI. | Choice requires ancestor-scope resolution. This is a concrete test of typed cross-message field references and scope, not a sibling-only selector. |
| `ServiceLevelAaServerAddress.address` | Sibling `address_type` | Values 1–4 select IPv4, IPv6, IPv4v6, and FQDN. The FQDN branch delegates its coding to TS 23.003. | Choice + Delegate. The source notes that other address-type values are spare and ignored, but has no explicit unknown oneof branch. The decoder's byte-consumption/retention behavior for those values still needs a normative decision. |
| `PduAddress.pdu_address_information` | Sibling `pdu_session_type_value` | IPv4 selects 4 octets, IPv6 selects 8 octets, IPv4v6 selects 12 octets. | Choice + Placement. Reserved selector values have no branch in the current source mapping; their Decode policy must be explicit and must not fall through to an arbitrary branch. |

Two conclusions follow:

1. Choice selector is not necessarily one scalar field. The Remote UE example requires a tuple of protocol and indicator bits. The SUCI example requires an ancestor-scoped field. The Service-level-AA example uses a discriminator value carried by a sibling field. These must share one typed selector model without collapsing their source scopes.
2. A oneof can be optional at the wire level. QoS Rule and Remote UE have protocol states in which no alternative is present. The generic grammar must represent Presence around Choice, rather than requiring every in-memory oneof to select a branch on every message.




### 4.1.13 Full census of the 29 explicit ONE_OF_VARIANT groups

This pass enumerated every Protobuf oneof in the seven NAS message/IE files and joined it to its ElementLayout step. The result is **29 explicit ONE_OF_VARIANT steps covering 29 oneof groups and 130 member fields**. The step identifies the oneof field. It does not itself carry the selector. Selector metadata is attached to the member fields and, where needed, to referenced Condition rules.

| Message.oneof | Selector source | Selection form |
|---|---|---|
| `SuciImsiContent.scheme_output` | Sibling `protection_scheme_id` | Condition-selected scheme output |
| `PartialTrackingAreaIdentityList.content` | Sibling `type_of_list` | Condition-selected list representation |
| `CiotSmallDataContainer.contents` | Sibling `data_type` | Selector and selected value share one octet |
| `OperatorDefinedAccessCategoryCriteriaComponent.criteria_value` | Sibling `criteria_type` | Condition-selected criterion |
| `ServiceAreaListPartialList.content` | Sibling `type_of_list` | Condition-selected list representation |
| `SorTransparentContainer.bit4_flag` | Sibling `sor_data_type` | Conditional flag alternative |
| `SorTransparentContainer.bit3_flag` | Sibling `sor_data_type` | Conditional flag alternative |
| `SorTransparentContainer.bit2_flag` | Sibling `sor_data_type` | Conditional flag alternative |
| `SorTransparentContainer.payload` | Sibling `sor_data_type` | Conditional payload alternative |
| `SorCmciRule.criterion_value` | Sibling `criterion_type` | Condition-selected criterion |
| `UeParametersUpdateTransparentContainer.bit2_flag` | Sibling `upu_data_type` | Conditional flag alternative |
| `UeParametersUpdateTransparentContainer.payload` | Sibling `upu_data_type` | Conditional payload alternative |
| `UeParametersUpdateDataSet.data_set` | Sibling `data_set_type` | Condition-selected data set |
| `PeipsAssistanceInformationTypeParameter.information_value` | Sibling `type_of_information` | Condition-selected information |
| `RelayKeyRequestParameters.ue_id` | Sibling `ue_id_type` | Condition-selected UE ID |
| `N3iwfIdentifier.identifier_entry` | Sibling `n3iwf_identifier_type` | Condition-selected identifier |
| `Type6IeContainerEntry.value` | Embedded IEI field `iei` | IEI-selected value; includes an explicit unknown branch condition |
| `LpWuspsAssistanceInformationType.value` | Sibling `type_of_information` | Condition-selected value |
| `AdditionalParameter.value` | Sibling `container_identifier` | Identifier-selected value |
| `PacketFilterComponent.component` | Wire type octet | Separate DISCRIMINATOR_OCTET step plus Choice |
| `QosFlowParameter.value` | Sibling `identifier` | Identifier-selected value |
| `MulticastMbsSessionInformation.multicast_mbs_session_id` | Sibling `type_of_multicast_mbs_session_id` | Explicit discriminator values 1, 2 and 3 |
| `ServiceLevelAaParameter.value` | Sibling `parameter_type` | Embedded IE type; one branch may share the type octet |
| `Non3gppDevice.connection_information` | Ancestor `Non3gppDeviceInformation.pdu_session_type` | Ancestor-scoped selector |
| `Ipv6ConnectionInformation.ipv6_address_or_prefix` | Sibling `ipv6_prefix_present` | Bit-selected address or prefix |
| `Ipv4v6ConnectionInformation.ipv6_address_or_prefix` | Sibling `ipv6_address_or_prefix_presence` | Bit-selected address or prefix |
| `RemoteUeId.remote_ue_id` | Ancestor `RemoteUeContext.remote_ue_id_type` and `remote_ue_id_format` | Composite ancestor-scoped selector |
| `EcsAddress.ecs_address` | Sibling `type_of_ecs_address` | Condition-selected address |
| `N3qaiParameter.contents` | Sibling `identifier` | Identifier-selected parameter contents |

#### Typed selector and condition closure

| Check | Result |
|---|---:|
| Member fields | 130 |
| `discriminator_source_kind` declarations | 130 / 130 |
| Sibling-field sources | 92 |
| Ancestor-field sources | 7 |
| Embedded-IEI sources | 5 |
| Wire-type-octet sources | 26 |
| Sibling source fields resolved in their message | 92 / 92 |
| Ancestor source fields resolved in the declared ancestor message | 7 / 7 |
| Embedded IEI source fields resolved | 5 / 5 |
| Explicit discriminator values | 59 |
| Duplicate explicit values within the same oneof | 0 |
| Member `condition_rule_id` references | 77 |
| Distinct referenced Condition rules | 24 |

All 24 referenced Condition rules resolve to `NAS_RULE_KIND_CONDITIONAL` and have EXECUTABLE readiness. Every oneof member named by a condition is present in that rule's bindings. All checked bindings use `NAS_CONDITION_SCOPE_BOTH` and `NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL`.

The member metadata falls into four combinations:

| Member metadata | Count | Meaning |
|---|---:|---|
| Discriminator + Condition | 11 | Both the selector value and the condition must agree |
| Discriminator only | 48 | The typed discriminator selects the branch |
| Condition only | 66 | The structured Condition expression selects the branch |
| Neither | 5 | The member is an implicit unknown/fallback branch |

Nineteen groups have no explicit discriminator values at all. Their branch selection is expressed by the structured Condition rules. This is valid source representation; it does not justify inventing discriminator values from Protobuf field numbers or declaration order.

The five members with neither an explicit discriminator nor a condition are exactly the fallback members `AdditionalParameter.unknown`, `PacketFilterComponent.unknown`, `QosFlowParameter.unknown`, `ServiceLevelAaParameter.unknown`, and `N3qaiParameter.unknown_parameter`. They must be interpreted as catch-all branches only where the source's unknown-value contract establishes that behavior. They are not ordinary default branches.

The six forward-compatibility unknown members in the complete explicit-Choice census are those five plus `Type6IeContainerEntry.unknown`. The Type 6 unknown branch is different: its Condition rule explicitly selects it when the embedded IEI is NOT IN the four typed IEIs.

#### Selector ownership and shared-octet cases

The source exposes four physical selector patterns. The normalized Choice must retain which component owns the selector bytes.

1. **Previously consumed sibling/ancestor selector.** The selector is a field in the same or an enclosing message. The Choice branch must not emit or consume it a second time.
2. **Embedded IEI.** `Type6IeContainerEntry.iei` is consumed before the length and value. Choice uses that already-read IEI.
3. **Wire type octet.** `PacketFilterComponent` has a separate `DISCRIMINATOR_OCTET` step before its Choice. Known branch discriminator values are written/read by that selector step, not again by the branch payload.
4. **Shared selector octet.** `CiotSmallDataContainer.contents` uses the lower five bits of the same octet whose upper three bits carry `data_type`. `ServiceLevelAaParameter.value` shares the parameter-type octet in the type-1 IE case where the selected length width is NONE. These require bit-level ownership and a conditional zero-length-prefix path.

The two `shares_discriminator_octet=true` flags occur on these CIoT and Service-level-AA Choice steps. They are not generic permission to overlap fields. The bit ranges and selected length-width case must establish the exact shared-octet contract.

#### Unknown branch boundaries and fail-closed behavior

| Unknown branch | Boundary source | Disposition |
|---|---|---|
| `Type6IeContainerEntry.unknown` | Two-octet entry length | Explicit NOT-IN condition; opaque value remains bounded |
| `AdditionalParameter.unknown` | Container length and `R-EPCO-CONTAINER-LENGTH-WIDTH` | Opaque value is bounded; width is selected by identifier/direction, with the rule's default for other identifiers |
| `QosFlowParameter.unknown` | One-octet parameter length | Opaque contents are bounded |
| `ServiceLevelAaParameter.unknown` | `R-SERVICE-LEVEL-AA-PARAMETER-LENGTH-WIDTH` | Default width is one octet; known type 0AH is the zero-width shared-octet case |
| `N3qaiParameter.unknown_parameter` | One-octet parameter-contents length | Opaque contents are bounded |
| `PacketFilterComponent.unknown` | No component-value length is known for an untyped component type | `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` is INCOMPLETE and has `boundary_known=false`; strict Decode must stop rather than guess where the next component begins |

The enclosing packet-filter-contents length bounds the entire component sequence. It does not establish the boundary of an unknown component inside that sequence. Therefore it cannot justify continuing to parse later components after an unknown component type. This is an intentional fail-closed forward-compatibility limit, not evidence that known packet-filter component alternatives are structurally untyped.

#### Additional selector gaps that must remain explicit

- `RemoteUeId.remote_ue_id` uses both `remote_ue_id_type` and `remote_ue_id_format`. The combination CP-PRUK ID + 64-bit-string format is not specified by the source rule. It has no selected branch and must fail closed. Do not route it to the 64-bit UP-PRUK branch.
- The Choice step itself contains only the oneof field name. The normalizer must join the Protobuf oneof declaration, each member's discriminator/source metadata, any referenced Condition rule, and the enclosing layout's selector-octet ownership. Treating the step as a self-contained Choice definition is insufficient.
- The current pass checks source-reference closure and structured binding consistency. It does not independently prove that all selector values and Condition expressions match the normative tables. That remains part of the protocol-to-schema semantic review.

#### Current explicit Choice disposition

The 29 explicit Choice groups are structurally traceable. Their selector-source references and Condition bindings are closed. Their semantics require four distinct selector ownership modes, conditional presence, composite and ancestor-scoped predicates, and bounded versus unbounded unknown alternatives.

No new CoreSyntax constructor is justified by this census. The existing grammar must demonstrate a composition of Choice, Presence, Field/Primitive, BoundedRegion, Delegate, and bit ownership. The unknown packet-filter component remains an explicit fail-closed case. The CP-PRUK/64-bit-string combination remains an explicit unsupported selector combination.

### 4.1.14 Six choices without a ONE_OF_VARIANT step

This audit uses the pinned [registry](../../../examples/NAS/schema/nas_rules.proto), [5GMM IEs](../../../examples/NAS/schema/nas_5gmm_ies.proto), [5GSM IEs](../../../examples/NAS/schema/nas_5gsm_ies.proto) and [options contract](../../../examples/NAS/nascodec/v1/nas_options.proto). Counts refer only to oneof members. Conditions on surrounding fields are counted separately from branch selection.

Five groups supply 20 member references to five rules. All 20 bindings are BOTH and BICONDITIONAL. The sixth group supplies four explicit discriminators. Together with §4.1.13 this gives **35 groups, 154 members, 97 condition references to 29 rules, and 63 members with explicit discriminator values**. Eleven members occur in both sets. Five occur in neither. These counts establish coverage of the declarations only.

| Group and source | Encode obligation | Decode boundary and negative case |
|---|---|---|
| `QosRule.packet_filter_list` · `R-QOSRULE-PACKET-FILTER-LIST-VARIANT` | Operations 1/3/4 count full filters. Operation 5 counts identifiers. Operations 2/6 select no member and derive zero per `R-COUNT-QOSRULE-PACKET-FILTERS`. | Read exactly the derived count within the rule. An absent list consumes zero octets. Reject a nonzero count for 2/6 before reading any trailer. |
| `RemoteUeProtocolAndAddressInformation.address_information` · `R-REMOTE-UE-ADDRESS-INFORMATION-VARIANT` | For IPv4, match the UDP and TCP flags to no ranges, UDP, TCP or both. Emit UDP first when both are set. | IPv6 selects a /64 prefix. Ethernet selects a MAC address. Unstructured and No IP info consume no address. A missing second range cannot downgrade the two-range branch. |
| `FiveGsMobileIdentity.identity` · `R-5GMM-MOBILE-IDENTITY-VARIANT` | Select one of seven members. Preserve present zero values in the upper five bits under `R-5GMM-MOBILE-IDENTITY-OCTET1-BITS`. | Read the low three type bits and the dependent upper bits from one octet. No Identity selects an empty payload. An unset oneof loses this selection. |
| `SuciIdentity.suci_content` · `R-5GMM-MOBILE-IDENTITY-SUCI-VARIANT` | Resolve `supi_format` from the enclosing FiveGsMobileIdentity instance. IMSI selects the structured branch. NAI/GCI/GLI select the NAI branch. | For IMSI reserve seven fixed octets before scheme output. Reject truncation or missing ancestor context. Never borrow a format from another identity. |
| `ServiceLevelAaServerAddress.address` · `address_type` | Match 1/2/3/4 to IPv4/IPv6/IPv4v6/FQDN. Type 3 writes 32 then 128 bits. | Bound type 4 before invoking `R-DELEGATED-FQDN`. Types 1/2 use bytes without a local fixed width. A parent limit alone cannot check exact size. |
| `PduAddress.pdu_address_information` · `R-PDU-ADDRESS-INFORMATION-VARIANT` | Types 1/2/3 write 4/8/12 octets. Type 3 writes the interface identifier before IPv4. | After the first octet, advance once by the selected width. The next zero-based value offset is 5/9/13. Never consume the trailer as address data. |

#### Proposed checks and unresolved contracts

- **QoS rule (§9.11.4.13).** Start just after the length field. Under the pinned `R-QOSRULE-PRECEDENCE` and `R-QOSRULE-QFI-OCTET` biconditionals, operation 6 requires both trailer octets. Operation 2 excludes both. `R-QOSRULE-TRAILER-OCTETS` places them at the list end even when the list consumes nothing. Candidate bodies are `C0 01 01` (length 3, precedence 1, segregation 0, QFI 1) and `40` (length 1). Compare with `C0` and `C0 01`. Both fail the pinned bindings. Whether modification permits omission needs independent review against TS 24.501 V19.6.2.
- **PDU address (§9.11.4.10).** `R-PDU-ADDRESS-SMF-LINK-LOCAL-PRESENCE` tests SI6LLA = 1 and direction other than MS-to-network. This predicate alone cannot reject an uplink flag of 1 with no trailer. Check flag legality separately. `R-PDU-ADDRESS-SMF-LINK-LOCAL-PLACEMENT` establishes order. The 16-octet size appears in prose. Require typed evidence before enforcing it. For type 3 with the trailer enabled, compare 28/29/30 total value octets against the intended 29.
- **EPS bearer identity (§9.11.4.12, explicit group).** `QosFlowParameter.value` selects this member at identifier 0x07. `R-QFD-EPS-BEARER-IDENTITY-MO` makes presence equivalent to a non-uplink direction. Applied to all members, a downlink 0x01 would also require the 0x07 member. Check whether evaluation is restricted to the selected branch. Preserve the uplink prohibition. Do not silently weaken the binding.

These are unexecuted design vectors. At Load, report unresolved widths and condition scope before admitting the affected paths. On a failed branch, stay inside the enclosing limit and publish no partial value or output. No additional generic constructor follows from this inventory.

### 4.1.15 Protocol review of four choice contracts

This review compares the pinned Schema with TS 24.501 V19.6.2. Links below lead to a version-labelled reproduction of the clauses. The comparison covers local wire structure. Procedure state and the validity of a requested session change are outside its scope. The findings below update the open questions in §4.1.14.

#### QoS rule trailers

[Figure 9.11.4.13.2, table 9.11.4.13.1 and NOTE 1](https://www.itecspec.com/3gpp/24.501/s/9.11.4.13) distinguish creation, deletion and modification. Let P mean the precedence octet is present. Let Q mean the shared segregation/QFI octet is present. A pair lists P then Q. A one means present. The table mandates both for creation and excludes both for deletion. It does not impose the creation requirement on modifications. The diagram marks both octets conditional. Q requires P. The modification rows below are the resulting structural interpretation.

| Operation | Filter count | Wire pairs | Pinned pairs |
|---|---:|---|---|
| 1 create | 0–15 | 11 | 11 |
| 2 delete rule | 0 | 00 | 00 |
| 3 add filters | 1–15 | 00, 10, 11 | 11 |
| 4 replace filters | 0–15 | 00, 10, 11 | 11 |
| 5 delete filters | 1–15 | 00, 10, 11 | 11 |
| 6 leave filters unchanged | 0 | 00, 10, 11 | 11 |

**Finding — the Schema presence conditions are too restrictive, and the exact bindings are identified.** The truth-table check extracted the operation sets from the three biconditional bindings in `R-QOSRULE-PRECEDENCE` and `R-QOSRULE-QFI-OCTET`; all three use {1,3,4,5,6}. Both Q-field bindings also require P. Across six operations × four P/Q pairs, the protocol structure allows six combinations and the current bindings allow six, but the eight additional combinations rejected by the current bindings are exactly `00` and `10` for each of the four modification operations. This is static evaluation of the predicates, not a Codec execution result.

**Minimum correction contract:** operation 1 (create) requires `P=1,Q=1`; operation 2 (delete rule) requires `P=0,Q=0`; operations 3–6 (modify) allow `00`, `10`, and `11`, while forbidding `01` (Q without P). `segregation` and `qos_flow_identifier` are two fields in the same wire octet and must be present or absent together. Encode must preserve presence separately from value; an explicit zero is not absence. Decode first consumes the counted packet-filter list, then reads the trailer within the QoS Rule's declared length: 0/1/2 remaining octets mean `00/10/11`; all other lengths and operation-conflicting combinations are rejected. One trailer octet is Precedence; two trailer octets are Precedence followed by Segregation/QFI. Operation 6 vectors `C0`, `C0 01`, and `C0 01 01` are candidate witnesses for zero, one, and two trailer octets. The list-end anchor does not change; the trailer begins at the actual list end. **The pinned Schema is not changed and the Codec has not been run.**

#### PDU address

[Figure and table 9.11.4.10.1](https://www.itecspec.com/3gpp/24.501/s/9.11.4.10) define PDU Session Type values 1/2/3 as IPv4/IPv6/IPv4v6 and mark all other values **Reserved**. Unlike the Service-level-AA Spare Type, the table does not say that a received Reserved value shall be ignored. The known address-information widths are 4/8/12 octets; SI6LLA=1 adds a 16-octet trailer, and SI6LLA must be 0 in the UE-to-network direction. A Reserved selector must not fall through to any known oneof branch or inherit the Service-level-AA ignore policy. Strict decoding should reject the known-structure interpretation of this IE. Because PDU Address is TLV, the outer Length can still be used to skip the whole IE safely; it does not reveal the internal layout of the reserved value or authorize interpreting its contents. Validate known-variant widths and the SI6LLA trailer independently.

[5GSM occurrences](../../../examples/NAS/schema/nas_5gsm.proto) expose two distinct gaps. The Accept range 5–29 admits a 28-octet type 3 value with the flag set at the range check alone. The Request field `suggested_interface_identifier` fixes the length at 9. A first byte of `0A` followed by eight identifier octets meets that bound. The present direction predicate allows the trailer to be absent in this uplink case despite the illegal flag. Specify a typed 128-bit trailer width and check the flag independently of field presence. Keep the external sender condition separate.

#### EPS bearer identity

[Table 9.11.4.12.1 and parameter coding](https://www.itecspec.com/3gpp/24.501/s/9.11.4.12) prohibit UE transmission of parameter 0x07. Downlink does not require 0x07 in every parameter. The same description type occurs in Modification Request, Establishment Accept and Modification Command. Preserve identifier selection. Express the direction restriction as a necessary condition on 0x07. A downlink 0x01 selects 5QI without requiring EPS bearer identity. Uplink 0x07 violates the sender rule. A global biconditional fails the first case. Selected-branch evaluation avoids that conflict, but the scope needs explicit specification. This finding does not establish a runtime failure or a receiver discard policy.

#### Service-level-AA server address

[Table 9.11.2.12.1](https://www.itecspec.com/3gpp/24.501/s/9.11.2.12) states that types 1/2/3 carry address payloads of exactly 4/16/20 octets; type 4 delegates FQDN coding to TS 23.003 §19.4.2.1. All other address-type values are Spare and **shall be ignored if received**. This is not the same as an unknown branch whose boundary is unavailable: the IE is TLV and its outer Length bounds the complete Value. For a Spare Type, the receiver ignores the IE semantically; it must not interpret the remaining bytes as IPv4/IPv6/FQDN or construct a known address value. The message decoder can safely advance over the remaining Value using the already-known TLV length. The open enum can retain the raw numeric value, but the oneof has no Unknown branch; enum/Choice alone does not express the receive-side ignore-whole-IE policy.

Types 1/2/3 still need exact branch-width checks (4/16/20 octets, each tested short/exact/long); the broad IE Value range 2–255 cannot replace them. Preserve IPv4-before-IPv6 order for type 3 and bounded delegation for type 4. Do not generalize this ignore policy to the PDU Address Reserved PDU Session Type, for which the specification has no equivalent received-value instruction.

All corrections are proposals for separate Schema review. No changes to the pinned inputs or generic grammar follow automatically.

### 4.1.17 PacketFilterComponent protocol review (TS 24.501 §9.11.4.13)

This review statically compares the 25 known Component Types, their Value layouts, and the unknown-type boundary in the pinned Schema against TS 24.501 V19.6.2 §9.11.4.13, table 9.11.4.13.1 and figures 9.11.4.13.5–9.11.4.13.8. The specification states that every Component Value has a fixed length except the (S)RTP type. All other Type Identifier values are Reserved. Lengths below count the Component Value only, excluding its preceding one-octet Type Identifier.

| Type | Component | Value length | Schema representation | Static review |
|---:|---|---:|---|---|
| `01` | Match-all | 0 | `MatchAllComponent`, `value_octets=0` | Matches; direction and exclusivity constraints still need validation |
| `10` | IPv4 remote address | 8 | IPv4 4 + mask 4 | Matches |
| `11` | IPv4 local address | 8 | IPv4 4 + mask 4 | Matches |
| `21` | IPv6 remote address/prefix | 17 | IPv6 16 + prefix 1 | Matches |
| `23` | IPv6 local address/prefix | 17 | IPv6 16 + prefix 1 | Matches |
| `30` | Protocol identifier/Next header | 1 | 8-bit | Matches |
| `40` | Single local port | 2 | 16-bit | Matches |
| `41` | Local port range | 4 | two 16-bit values | Matches |
| `50` | Single remote port | 2 | 16-bit | Matches |
| `51` | Remote port range | 4 | two 16-bit values | Matches |
| `60` | Security parameter index | 4 | 32-bit | Matches |
| `70` | Type of service/Traffic class | 2 | two 8-bit values | Matches |
| `80` | Flow label | 3 | 20-bit + 4 spare bits | Width and spare bits represented |
| `81` | Destination MAC address | 6 | 48-bit | Matches |
| `82` | Source MAC address | 6 | 48-bit | Matches |
| `83` | 802.1Q C-TAG VID | 2 | 12-bit + 4 spare bits | Width and spare bits represented |
| `84` | 802.1Q S-TAG VID | 2 | 12-bit + 4 spare bits | Width and spare bits represented |
| `85` | 802.1Q C-TAG PCP/DEI | 1 | PCP 3-bit + DEI 1-bit + 4 spare bits | Width and spare bits represented |
| `8A` | Extended 802.1Q C-TAG PCP/DEI | 1 | two presence bits, optional PCP/DEI, 2 spare bits | Single-octet layout represented; test presence combinations |
| `86` | 802.1Q S-TAG PCP/DEI | 1 | PCP 3-bit + DEI 1-bit + 4 spare bits | Width and spare bits represented |
| `8B` | Extended 802.1Q S-TAG PCP/DEI | 1 | two presence bits, optional PCP/DEI, 2 spare bits | Single-octet layout represented; test presence combinations |
| `87` | Ethertype | 2 | 16-bit | Width matches; cross-component value constraints remain |
| `88` | Destination MAC address range | 12 | two 48-bit addresses | Order and width match |
| `89` | Source MAC address range | 12 | two 48-bit addresses | Order and width match |
| `91` | (S)RTP multiplexed media identification information | Variable | Entry Count + Entry Length + Presence Octet + conditional fields | Length/count/field-order rules exist; the at-least-one presence-bit constraint was not found |

#### 1. Fixed-length branches

The fixed-width fields reviewed match the normative Value lengths. The first-octet spare regions for Flow Label, VID, PCP/DEI and Extended PCP/DEI are represented by `fixed_bit_regions`; Flow Label and VID also declare numeric ranges. This is a static Descriptor/rule review, not an executed byte-level Codec test.

Test each fixed branch with lengths N-1, N and N+1 octets. Only N should pass structural decoding. Short values must fail as truncated. Long values must be handled using the enclosing Packet Filter Contents boundary and the next-Component parsing rule; they must not consume bytes belonging to a subsequent Component. Match-all needs a separate N=0 test: the Type Octet is still present on the wire, so the entire Component is not zero-length.

#### 2. Variable-length (S)RTP branch

The pinned Schema already contains:
- `number_of_entries` and `R-COUNT-RTP-MMII-ENTRIES`;
- `length_of_value_part` for each Entry;
- the Entry Presence Octet;
- conditional SSRC, Payload Type, MID, SDES Header Extension ID and RTCP Packet Type fields;
- a length prefix for MID itself;
- fixed spare bits.

`R-RTP-MMII-ENTRY-FIELD-ORDER` binds each field's presence to its indicator. `R-LENGTH-RTP-MMII-ENTRY` and `R-LENGTH-RTP-MMII-MID-TAG` derive the respective lengths.

However, TS 24.501 NOTE 4 additionally requires at least one of SSRCPI, PTPI, MITPI, RSHEMPI and RPTPI to be set in every Entry. The rules found in the current descriptor contain the five individual presence conditions, but no combined “at least one is set” condition. This must be tracked as a protocol constraint; five independent presence rules do not imply it.

#### 3. Packet Filter cross-component constraints outside the Choice

The specification also constrains combinations of Components within one Packet Filter. A review of the current `nas_rules.proto` did not find corresponding Conditional Rules for:

- No Component Type may occur more than once in a Packet Filter.
- IPv4 remote address and IPv6 remote address/prefix are mutually exclusive.
- IPv4 local address and IPv6 local address/prefix are mutually exclusive.
- Single local port and local port range are mutually exclusive.
- Single remote port and remote port range are mutually exclusive.
- Destination MAC address and destination MAC address range are mutually exclusive.
- Source MAC address and source MAC address range are mutually exclusive.
- If Match-all is present, no other Component may be present and Packet Filter Contents Length must equal one.
- Match-all must not be used with Downlink-only Packet Filter Direction.
- If Ethertype is neither `0800` nor `86DD`, no IP Packet Filter Component may be present.
- (S)RTP Component must not be present in a Packet Filter without an IP Packet Filter Component.

These are cross-member/cross-field Packet Filter constraints, not reasons to add Choice branches. First determine whether existing Condition Rules can express them; if so, add NAS rules with the correct scope rather than extending CoreSyntax. The specification refers valid Component combinations to TS 23.501. Before implementing these constraints, pin the corresponding TS 23.501 version and clauses in the evidence ledger.

#### 4. Reserved Type and Unknown branch

TS 24.501 table 9.11.4.13.1 explicitly marks all other Component Type Identifier values as Reserved. It does not instruct the receiver to ignore them in the same way as the Service-level-AA Spare Type.

Therefore:
- Strict Decode must not map a Reserved Type to any known branch.
- A Reserved Type has no generic Value length, so the next Component's start cannot be derived safely.
- Even when the total Packet Filter Contents length is known, that gives only the end of the complete Contents, not the internal end of the unknown Component.
- On a Reserved Type, strict Decode must fail closed and stop parsing subsequent Components in that Packet Filter.
- Encode must not emit a Reserved Type as an arbitrary extension. A future type must first be registered with its type and boundary in an updated protocol/Schema Descriptor.

The current `UnknownPacketFilterComponent` Delegate is INCOMPLETE with `boundary_known=false`, consistent with stopping strict Decode. It is a forward-compatibility placeholder, not permission from TS 24.501 to transmit Reserved Type values.

#### 5. Selector-octet ownership still needs verification

`R-PACKET-FILTER-COMPONENT-ELEMENT` executes a one-octet `DISCRIMINATOR_OCTET` followed by `ONE_OF_VARIANT`. Known members obtain their discriminator from member metadata. The Unknown member has no discriminator, while `UnknownPacketFilterComponent.type_identifier` is itself declared as a wire field.

The rule note says the Unknown branch carries its own `type_identifier` as the Type Octet, although the layout already contains a separate Type Octet step. Static Schema text alone does not prove that Load/Normalizer/Runtime binds this field to the already-consumed selector rather than consuming or encoding another octet. **This is not a confirmed Codec defect; it is an ownership question that must be closed by the mapping contract and byte-level tests.**

Required vectors include:
- Known Match-all: `01`, total length 1 octet.
- Known IPv4 remote: `10` + 8-octet Value, total length 9 octets.
- Known RTP: `91` + variable Value; verify Entry Count, Entry Length and all Presence fields.
- Reserved Type: Type Octet only; Decode must stop within this Packet Filter Contents and must not treat the next byte as a known Value.
- Encode Unknown: reject the Reserved Type unless a future protocol version and Descriptor explicitly register its length and branch.

#### Current disposition

- The 25/25 known Type Identifier values match the current Protobuf Choice members. Static fixed-width Value lengths match the normative descriptions.
- The (S)RTP length/count structure has corresponding rules, but the “at least one Presence bit” rule was not found.
- Several cross-Component combination constraints have no matching rule in the current rule search. Treat these as candidate Schema/Rule semantic gaps until the complete Descriptor and TS 23.501 references are checked.
- Reserved Types must fail closed. The current Unknown branch is only an incomplete forward-compatibility placeholder, not a normative arbitrary extension.
- Ownership between the Selector Octet and Unknown `type_identifier` needs verification; comments alone do not prove correctness.
- No pinned Schema was changed, no Codec was executed, and no new CoreSyntax constructor was proposed.

### 4.1.16 Protocol-semantic audit ledger for all 35 Choice groups

This section separates structural closure from protocol-semantic verification. **Complete member references do not prove that selector values, branch lengths, or receiver behavior for unknown values have passed protocol review.** The pinned inputs contain 35 Choice groups and 154 members. This ledger tracks each group without marking unreviewed items as PASS.

| # | Choice group | Selector source / selection mechanism | Current protocol-audit status |
|---:|---|---|---|
| 1 | `SuciImsiContent.scheme_output` | Sibling `protection_scheme_id` | Structural closure only; verify scheme values, output lengths, and empty/unknown schemes |
| 2 | `PartialTrackingAreaIdentityList.content` | Sibling `type_of_list` | Structural closure only; verify list types, element counts, and termination boundary |
| 3 | `CiotSmallDataContainer.contents` | `data_type` in a shared octet | Structural closure only; verify selector bit ranges, shared-octet ownership, and payload lengths |
| 4 | `OperatorDefinedAccessCategoryCriteriaComponent.criteria_value` | Sibling `criteria_type` | Structural closure only; verify Criterion values and each selected payload encoding |
| 5 | `ServiceAreaListPartialList.content` | Sibling `type_of_list` | Structural closure only; verify list types, PLMN/TAC combinations, and element boundaries |
| 6 | `SorTransparentContainer.bit4_flag` | Sibling `sor_data_type` | Structural closure only; verify the data-type/flag condition |
| 7 | `SorTransparentContainer.bit3_flag` | Sibling `sor_data_type` | Structural closure only; verify the data-type/flag condition |
| 8 | `SorTransparentContainer.bit2_flag` | Sibling `sor_data_type` | Structural closure only; verify the data-type/flag condition |
| 9 | `SorTransparentContainer.payload` | Sibling `sor_data_type` | Structural closure only; verify payload type, ordering, and container boundary |
| 10 | `SorCmciRule.criterion_value` | Sibling `criterion_type` | Structural closure only; verify Criterion values, combination constraints, and lengths |
| 11 | `UeParametersUpdateTransparentContainer.bit2_flag` | Sibling `upu_data_type` | Structural closure only; verify the data-type/flag condition |
| 12 | `UeParametersUpdateTransparentContainer.payload` | Sibling `upu_data_type` | Structural closure only; verify payload type, ordering, and container boundary |
| 13 | `UeParametersUpdateDataSet.data_set` | Sibling `data_set_type` | Structural closure only; verify Data Set type values and branch boundaries |
| 14 | `PeipsAssistanceInformationTypeParameter.information_value` | Sibling `type_of_information` | Structural closure only; verify information-type values and branch payloads |
| 15 | `RelayKeyRequestParameters.ue_id` | Sibling `ue_id_type` | Structural closure only; verify UE ID types and identity-format selection |
| 16 | `N3iwfIdentifier.identifier_entry` | Sibling `n3iwf_identifier_type` | Structural closure only; verify IPv4/IPv6/IPv4v6/FQDN lengths and delegation boundary |
| 17 | `Type6IeContainerEntry.value` | Embedded IEI `iei` | Structural closure only; Unknown is selected by NOT-IN and Entry Length is bounded; verify all known IEI mappings |
| 18 | `LpWuspsAssistanceInformationType.value` | Sibling `type_of_information` | Structural closure only; verify information-type values and payload boundaries |
| 19 | `AdditionalParameter.value` | Sibling `container_identifier` | Structural closure only; verify EPCO identifiers, Length Width, and Unknown consumption boundary |
| 20 | `PacketFilterComponent.component` | Wire Type Octet | Partial review; unknown Component has no independent length and must fail closed; verify every known type/value/length |
| 21 | `QosFlowParameter.value` | Sibling `identifier` | Partial review; scope risk for EPS Bearer Identity 0x07 direction rule identified; other identifiers/lengths remain |
| 22 | `MulticastMbsSessionInformation.multicast_mbs_session_id` | Sibling `type_of_multicast_mbs_session_id` | Structural closure only; verify type values 1/2/3, address lengths, and empty-branch behavior |
| 23 | `ServiceLevelAaParameter.value` | Sibling `parameter_type`; some branches share the Type Octet | Structural closure only; verify Type-1/Type-4, zero-width branch, Length Width, and shared-octet behavior |
| 24 | `Non3gppDevice.connection_information` | Ancestor `Non3gppDeviceInformation.pdu_session_type` | Structural closure only; verify ancestor context, PDU type, and connection-information branch |
| 25 | `Ipv6ConnectionInformation.ipv6_address_or_prefix` | Sibling `ipv6_prefix_present` | Structural closure only; verify flag polarity, address/prefix lengths, and exact consumption |
| 26 | `Ipv4v6ConnectionInformation.ipv6_address_or_prefix` | Sibling `ipv6_address_or_prefix_presence` | Structural closure only; verify flag polarity, address/prefix lengths, and exact consumption |
| 27 | `RemoteUeId.remote_ue_id` | Ancestor `remote_ue_id_type` + `remote_ue_id_format` | Partial review; CP-PRUK + 64-bit-string has no defined branch and must be rejected; verify other combinations |
| 28 | `EcsAddress.ecs_address` | Sibling `type_of_ecs_address` | Structural closure only; verify ECS type values, FQDN delegation, and branch lengths |
| 29 | `N3qaiParameter.contents` | Sibling `identifier` | Structural closure only; verify identifiers, parameter lengths, and unknown-parameter boundary |
| 30 | `QosRule.packet_filter_list` | Sibling `rule_operation_code` | Partial review; operation 1–6 list selection mapped; eight false trailer rejections identified; list branches still need execution tests |
| 31 | `RemoteUeProtocolAndAddressInformation.address_information` | Composite sibling facts `protocol_used` + UDP/TCP flags | Structural closure only; verify six IPv4/IPv6/Ethernet branches and no-address cases |
| 32 | `FiveGsMobileIdentity.identity` | Sibling `type_of_identity` | Structural closure only; verify seven identity types, first-octet bit reuse, and empty No-Identity branch |
| 33 | `SuciIdentity.suci_content` | Ancestor `FiveGsMobileIdentity.supi_format` | Structural closure only; verify IMSI/NAI/GCI/GLI selection, ancestor-instance binding, and lengths |
| 34 | `ServiceLevelAaServerAddress.address` | Sibling `address_type` | Partial review; meanings of 1/2/3/4 and Spare=ignore verified; exact widths and Codec behavior remain |
| 35 | `PduAddress.pdu_address_information` | Sibling `pdu_session_type_value` | Partial review; types 1/2/3, Reserved handling, SI6LLA direction, and 16-octet trailer reviewed; exact lengths/runtime behavior remain |

#### Current audit disposition

- **35/35** Choice groups are listed; the prior structural inventory reports closure for all 154 members.
- **6/35** groups have partial protocol-semantic review records: QoS Rule, PDU Address, Service-level-AA Server Address, QosFlowParameter, PacketFilterComponent, and RemoteUeId. “Partial” does not mean the whole group passed.
- **29/35** groups have not completed value-by-value normative review. Closed structural bindings do not replace selector-table verification.
- No unfinished item is marked PASS. This ledger does not justify a new CoreSyntax constructor.
- Continue group by group: verify selector values from the normative table, then each branch's wire length/order, then receiver behavior for Unknown/Reserved/Spare and the enclosing boundary. Each group needs positive, absent, invalid-selector, short, long, and Encode/Decode comparison vectors.
- This remains audit/design work. It does not authorize changes to the pinned Schema, Runtime, or Rust implementation.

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

### 4.1.18 QoS Flow Parameter and N3QAI protocol review (TS 24.501 §9.11.4.12 / §9.11.4.36)

This review covers QoS Flow Description parameters and the N3QAI grouping, QFI list and parameter structure. The baseline is TS 24.501 V19.6.2. Contents for N3QAI identifiers 07H–0DH also refer to TS 24.502 §9.3.1.1 table 9.3.1.1-2; the pinned baseline does not identify the exact edition of that external specification.

#### 1. Three-octet QoS Flow Description header

| Field | Wire position | Current Schema | Review |
|---|---|---|---|
| QFI | Octet 1, bits 6..1; bits 8..7 spare | 6-bit, range 1..63 | Matches |
| Operation Code | Octet 2, bits 8..6; bits 5..1 spare | 3-bit enum + spare | Matches |
| E bit | Octet 3, bit 7; bit 8 spare | 1-bit bool + spare | Bit layout matches |
| Number of Parameters | Octet 3, bits 6..1 | 6-bit count, 0..63 | Matches |

The parameter list is controlled by the count. Each parameter consists of Identifier(1) + Contents Length(1) + Contents(N). The current layout and length derivation rule match figures 9.11.4.12.3/9.11.4.12.4.

**Finding: the joint E-bit/Count constraint has no independent rule.** Current `R-COUNT-QOS-FLOW-PARAMETERS` enforces Count=0 only for Delete. Other operations derive the count from the list. The specification additionally requires:
- Create: E=0 is Reserved; E=1 indicates that the parameter list is included and Count must be non-zero.
- Delete: E=0 and Count=0; E=1 is Reserved.
- Modify: E=0 means extension; E=1 means replacement. Count must be non-zero in either case.
- General rule: Count=0 when E indicates that the parameter list is not included. Count must be non-zero when E indicates inclusion, extension or replacement.

The current Count Rule alone cannot prove E/Count validity. Add or complete a Conditional Rule/consistency rule over `operation_code`, `e_bit` and `number_of_parameters`. This expresses a protocol constraint and does not require a new CoreSyntax constructor.

#### 2. QoS Flow Parameter Identifier and Value lengths

| Identifier | Parameter | Normative Contents length | Current Schema representation | Review |
|---:|---|---:|---|---|
| `01` | 5QI | 1 | 8-bit `FiveQi` | Width matches; full value-domain semantics need review |
| `02` | GFBR uplink | 3 | 8-bit Unit + 16-bit Value | Matches |
| `03` | GFBR downlink | 3 | 8-bit Unit + 16-bit Value | Matches |
| `04` | MFBR uplink | 3 | 8-bit Unit + 16-bit Value | Matches |
| `05` | MFBR downlink | 3 | 8-bit Unit + 16-bit Value | Matches |
| `06` | Averaging window | 2 | 16-bit | Matches |
| `07` | EPS bearer identity | 1 | 4-bit EBI + 4 spare bits | Matches |

GFBR/MFBR Unit=0 has direction-dependent semantics: a sender must not use 0 to signal a transmitted value; a receiver interprets received 0 as 1 Kbps under NOTE 2. Current Schema comments distinguish send and receive meanings and do not impose a value restriction that would incorrectly reject received 0. Preserve this distinction.

The current 5QI `value_min=1` and `value_max=255` only exclude 0. They do not distinguish Reserved, Spare, Operator-specific and undefined values in the specification. This can describe the 8-bit wire range, but it is not a complete proof of 5QI semantic validity. Do not claim that all values 1..255 are defined standardized 5QIs. Preserve the raw 8-bit value and classify it according to the normative value domain and receiver handling.

For an unsupported Parameter Identifier, the specification requires the receiving entity to discard the corresponding parameter. The current Unknown branch retains raw Contents under the outer Length. This supports lossless generic Codec Parse/Encode; the protocol entity must still implement discard semantics. Byte preservation by the Codec does not mean the application adopts an unknown parameter.

#### 3. EPS Bearer Identity direction constraint

The specification prohibits the UE from including the EBI parameter in any Mobile Originated 5GSM Message. Current `R-QFD-EPS-BEARER-IDENTITY-MO` uses a message-direction condition and has the correct direction: the branch is forbidden for MS-to-Network and is not prohibited by this rule for Network-to-MS.

However, the current Rule Summary uses PDU SESSION MODIFICATION REQUEST as its example, making the stated scope narrower than the normative rule. Verify whether the same `QosFlowParameter` is reused by all relevant message contexts, and ensure direction is supplied by the actual enclosing message context rather than hard-bound to one message name. This is a rule-scope/context completeness check, not a confirmed wire-layout error.

#### 4. N3QAI grouping and wire layout

The N3QAI IE Value is a concatenation of one or more N3QAI Blocks. Each Block contains:

1. Number of QFIs: 1 octet;
2. QFI List: the corresponding number of QFI octets;
3. Number of N3QAI Parameters: 1 octet;
4. Parameter List: the corresponding number of Parameters.

Each Parameter consists of Identifier(1) + Contents Length(1) + Contents(N). Current `R-N3QAI-LAYOUT`, `R-N3QAI-ENTRY-LAYOUT`, both Count Rules, Parameter Layout and Length Rule cover these levels. N3QAI IE Value has a minimum of 6 octets, corresponding to a minimum complete IE length of 9 octets. Current `value_min_octets: 6` is correct, not a length mismatch.

#### 5. N3QAI Parameter Identifiers and delegation boundary

| Identifier | Parameter | Current representation | Review |
|---:|---|---|---|
| `01` | 5QI | Reuses `FiveQi` | Correct reuse |
| `02`–`05` | GFBR/MFBR UL/DL | Reuses `QosFlowBitRate` | Correct reuse |
| `06` | Averaging window | Reuses `AveragingWindow` | Correct reuse |
| `07`–`0D` | Resource type, Priority, PDB, PER, MDBV, DL/UL packet loss rate | Delegated Contents | NAS boundary is explicit; value structure delegated to TS 24.502 |
| `0E` | ARP | 1 octet, range 1..15 | Matches |
| `0F` | Periodicity | Raw bytes bounded by outer Length | NAS boundary matches; numeric width/encoding semantics need further normative evidence |

TS 24.501 explicitly states that Contents for 07H–0DH follow TS 24.502 table 9.3.1.1-2. The current Delegated Rule correctly marks the NAS parameter boundary as known, while the external value domain remains unresolved. “Boundary known” must not be reported as “contents semantics proven”.

Unsupported N3QAI Parameter Identifiers must be discarded by the receiving entity. The length prefix lets the Codec skip an unknown parameter and continue with subsequent parameters in the same list. Preserve raw bytes for generic Parse/Encode if needed; perform discard at the protocol-consumption layer.

#### 6. N3QAI QFI spare-value handling risk

TS 24.501 table 9.11.4.36.1 states: QFI 0 is Reserved; 1..63 are QFIs; all other values are Spare, and the UE shall ignore a Spare value when received.

Current `N3qaiQosFlowIdentifier.qos_flow_identifier` is a complete 8-bit field but also sets `value_min: 1` and `value_max: 63`. If these constraints participate in Decode/Parse rejection, they would incorrectly reject Spare values 64..255 that the specification says to ignore, potentially preventing subsequent QFIs/parameters from being parsed. If they are only used for Encode/business constraints, that separation must be explicit; they must not be treated as the generic parser's valid input boundary.

Record this as a **high-priority semantic risk; runtime impact unproven**:
- Parse must be able to read and preserve the complete 8-bit QFI octet.
- The protocol-consumption layer treats 1..63 as usable QFIs.
- Values 64..255 are ignored as Spare without disrupting subsequent Block boundaries.
- Value 0 is Reserved and must not be conflated with Spare's “ignore” semantics.
- Encode should still emit only valid QFI values under the protocol's sending rules. Express this separately in the Encode contract and receive semantics.

#### 7. Current disposition

- The QoS Flow Description header, parameter layout and fixed widths of known parameters are largely consistent.
- **The E-bit/Number-of-Parameters joint constraint lacks an independent rule**. This is a confirmed Schema/Rule coverage gap.
- The 5QI min/max is not a complete normative value-domain description.
- The EBI direction restriction has the right direction, but its message-context coverage needs verification.
- N3QAI grouping, dual counts, parameter length boundaries and known Identifier mappings have corresponding rules. The IE Value minimum of 6 octets is correct.
- N3QAI 07H–0DH have known NAS boundaries, but the exact TS 24.502 edition and value domains remain unresolved.
- **N3QAI QFI values 64..255 may be rejected prematurely by current min/max metadata**. Confirm where Runtime consumes this metadata.
- This round updates audit documentation only. No pinned Schema, Registry, Runtime or Rust code was changed. No Codec was executed; no runtime defect is claimed as reproduced.

### 4.1.19 Remote UE Context List protocol review (TS 24.501 §9.11.4.29)

This round reviews the Remote UE Context List IE, an individual Remote UE Context, Remote UE ID variants, and the protocol/address information block. The normative baseline is TS 24.501 V19.6.2. External references include TS 23.003 (NAI), TS 33.503 (PRUK ID), TS 24.554 §11.3.33 (HPLMN ID), and TS 24.007 (IE length formats). Not all referenced editions are pinned by the current TS 24.501 baseline. Conclusions are therefore limited to boundaries and encodings explicitly defined by NAS.

#### 1. Outer IE structure and minimum length

The IE is Type 6, with a minimum complete IE length of 16 octets and maximum of 65538 octets. A Type 6 IE consists of IEI, a two-octet Length and Value. Therefore the minimum Value is 13 octets. Current Schema `value_min_octets: 13` is correct.

The Value consists of:
1. Number of Remote UE Contexts: 1 octet;
2. That many Remote UE Contexts;
3. Each Context starts with a 1-octet Context Length.

Current `R-REMOTE-UE-CONTEXT-LIST-LAYOUT`, `R-COUNT-REMOTE-UE-CONTEXTS` and `R-REMOTE-UE-CONTEXT-LAYOUT` cover this structure. The Count range 1..255 is consistent with the IE minimum requiring at least one minimum-size Context.

Context Length is interpreted as the number of octets following the length field. TS 24.501 shows the length field but does not explicitly state whether it includes itself. The current Schema adopts the following-octets convention and records that assumption. This convention is consistent with other self-delimiting entries in the same specification, but it must remain an explicit assumption rather than being presented as a verbatim normative statement.

#### 2. Remote UE ID type and format

| ID Type | ID Format | Current Schema variant | Review |
|---|---|---|---|
| UP-PRUK ID | NAI | UTF-8 NAI string | NAS type/format combination matches; NAI contents delegated to TS 23.003 |
| CP-PRUK ID | NAI | UTF-8 NAI string | Matches; NAI contents delegated to TS 23.003 |
| UP-PRUK ID | 64-bit string | 8-octet binary value | Matches |
| CP-PRUK ID | 64-bit string | No oneof branch selected | This combination is not defined by TS 24.501; keep unresolved rather than guessing its format |
| IMEI | Format bit does not select the variant | 5GS Mobile Identity Value Part | Current branch selected by ID Type; contents delegated to §9.11.3.4 |
| IMEISV | Format bit does not select the variant | 5GS Mobile Identity Value Part | Same as above |

Remote UE ID Length is one octet and is derived from the octet count of the raw ID contents. The IMEI Value Part is 8 octets, IMEISV is 9 octets, the 64-bit string is 8 octets, and NAI uses its UTF-8 byte length. Current `R-LENGTH-REMOTE-UE-ID` records these length sources.

**Cross-condition requiring review:** `R-REMOTE-UE-ID-VARIANT` leaves CP-PRUK + 64-bit string undefined. However, `R-REMOTE-UE-HPLMN-ID-PRESENCE` includes both UP-PRUK and CP-PRUK in the condition “PRUK ID + 64-bit string implies HPLMN ID present”. The HPLMN description in the table uses the generic term “PRUK ID”, while the preceding ID-content description explicitly defines the 64-bit string encoding only for UP-PRUK. Under the current rules, CP-PRUK + 64-bit string may require an HPLMN ID but has no selected Remote UE ID content variant. Do not assume this combination is either valid or invalid. Reconcile the two conditions using the applicable definitions in TS 33.503 / TS 24.554 or a normative clarification. Record this as an **open specification interpretation / condition-consistency risk**.

#### 3. Remote UE ID type octet

Bit 4 of the second Context octet is ID Format; bits 3..1 are ID Type; bits 8..5 are Spare. Current Schema bit widths and fixed-zero region match.

ID Type codes:
- 001: UP-PRUK ID;
- 010: CP-PRUK ID;
- 011: IMEI;
- 100: IMEISV;
- All other codes are Reserved.

Current enum marks 000 and 101..111 as Reserved. The field preserves the complete 3-bit wire space. Reserved codes must not be mistaken for an unknown length format. Receive handling for Reserved ID Types belongs in the protocol-layer contract; the generic Parser only needs to read the bits and preserve the Context Length boundary.

#### 4. Protocol octet: previously recorded normative text conflict

The Protocol Octet follows the Remote UE ID:
- bits 3..1: Protocol Used;
- bit 4: TPRI4I;
- bit 5: UPRI4I;
- bits 8..6: Spare.

Current Schema follows figure 9.11.4.29.2 and the individual UPRI4I/TPRI4I table entries: UPRI4I is bit 5, TPRI4I is bit 4, Protocol is bits 3..1, and bits 8..6 are Spare.

However, another sentence in table 9.11.4.29.2 says bits 4..8 are Spare, contradicting the bit 4/bit 5 indicator fields in the same table and the figure. Existing `C-REMOTE-UE-CONTEXT-PROTOCOL-SPARE-BITS` records the conflict and sets `DO_NOT_ENFORCE_PENDING_REVIEW`. Review of the published specification text confirms that the conflict remains. There is insufficient evidence to remove the conflict record or change the current figure-based mapping.

Protocol Used codes are 000 No IP info, 001 IPv4, 010 IPv6, 100 Unstructured and 101 Ethernet; other values are Reserved. Current enum mapping matches.

#### 5. Address Information variants

| Protocol / Indicator | Address Information | Current Schema |
|---|---|---|
| IPv4, UDP=0, TCP=0 | IPv4 Address (4 octets) | `ipv4_address_information` |
| IPv4, UDP=1, TCP=0 | IPv4 + UDP Port Range (8 octets) | `ipv4_udp_port_range_information` |
| IPv4, UDP=0, TCP=1 | IPv4 + TCP Port Range (8 octets) | `ipv4_tcp_port_range_information` |
| IPv4, UDP=1, TCP=1 | IPv4 + UDP Range + TCP Range (12 octets) | `ipv4_udp_tcp_port_range_information` |
| IPv6 | /64 Prefix (8 octets) | `ipv6_address_information` |
| Ethernet | MAC Address (6 octets) | `ethernet_address_information` |
| Unstructured / No IP info | No Address Information | No address oneof branch |

When both port ranges are present, the normative order is IPv4 Address, UDP Port Range, then TCP Port Range. Each Port Range is Lowest Port(2) + Highest Port(2). Current Schema field order and fixed lengths match.

Current `R-REMOTE-UE-ADDRESS-INFORMATION-VARIANT` selects the oneof using Protocol Used and, for IPv4, the two indicator bits. For IPv6, Ethernet, Unstructured and No IP info, the indicator bits must not be reinterpreted as IPv4 port fields. The specification does not explicitly require these two bits to be forced to zero for non-IPv4 protocols. No such restriction is added in this round. Handling of Reserved Protocol Used codes remains a protocol-layer concern; parsing must not guess an address length to continue.

#### 6. HPLMN ID

HPLMN ID is an optional fixed 3-octet field. It is encoded as the Value Part of the PLMN ID IE in TS 24.554 §11.3.33, starting from its second octet. Current Schema fixed length and Delegated Rule correctly distinguish “NAS boundary known” from “external value domain delegated”.

The TS 24.554 reference in TS 24.501 does not pin an exact edition. PLMN content semantics therefore remain Delegated and must not be reported as independently proven. Its presence condition remains subject to the CP-PRUK + 64-bit string cross-condition issue in section 2.

#### 7. Current disposition

- Remote UE Context List Value minimum of 13 octets is correct, corresponding to a 16-octet minimum complete Type 6 IE.
- Context Count, individual Context Length and Remote UE ID Length have corresponding structure/derivation rules. The Context Length inclusion convention is an explicit design assumption.
- NAI, UP-PRUK 64-bit, IMEI and IMEISV variants match combinations explicitly defined by NAS; CP-PRUK + 64-bit string remains undefined.
- Protocol Octet bit mapping follows the figure and individual table entries. The contradictory Spare-bit sentence is covered by the existing Conflict record; do not enforce it.
- IPv4's four address/port combinations, IPv6 /64, Ethernet MAC and no-address protocols are represented consistently.
- HPLMN ID is fixed at 3 octets and its contents are delegated to TS 24.554; the edition is not pinned.
- **New finding: the CP-PRUK + 64-bit string ID-variant rule and HPLMN ID Presence Rule have a cross-condition consistency risk.** Resolve with normative evidence before deciding.
- This round updates audit documentation only. No pinned Schema, Registry, Runtime or Rust code was changed. No Codec was executed; no runtime defect is claimed as reproduced.

### 4.1.20 Protocol Description IE protocol review (TS 24.501 §9.11.4.39)

This round reviews the Protocol Description IE, Protocol Description Entry, RTP Header Extension Information, RTP Payload Information List, and its Payload Type list. The normative baseline is TS 24.501 V19.6.2 §9.11.4.39. The IE provides the UE with protocol description for UL PDU Set based handling.

#### 1. Outer IE boundary

Protocol Description is a Type 6 IE. Its normative minimum complete IE length is 6 octets. The IEI plus the two-octet Length occupy 3 octets, so the minimum Value is 3 octets. Current Schema `value_min_octets: 3` is correct; `value_max_octets: 65535` matches the two-octet Length Value limit.

The Value is a concatenation of Protocol Description Entries, with no outer Count. Each Entry has its own two-octet Length. Using the end of the IE Value as the list terminator is therefore correct. Current `R-PROTOCOL-DESCRIPTION-LAYOUT` and `R-PROTOCOL-DESCRIPTION-ENTRY-LAYOUT` represent this structure.

#### 2. Protocol Description Entry and deletion semantics

Each Entry is structured as follows:

1. Length: 2 octets;
2. QoS Rule Identifier (QRI): 1 octet;
3. Flag Octet when Length > 1: 1 octet;
4. RTP Header Extension Type + ID when HEIPI=1: 2 octets;
5. RTP Payload Information List when PILPI=1: a two-octet Length followed by its contents.

Length counts the octets after the Length field. TS 24.501 NOTE 1 explicitly states:
- Length = 1: the Entry contains only QRI and deletes the Protocol Description associated with that QoS Rule;
- Length > 1: adds or replaces the corresponding Entry.

Current `R-LENGTH-PROTOCOL-DESCRIPTION`, `R-PROTOCOL-DESCRIPTION-FLAGS-OCTET`, and Entry Layout match this behavior. Length has a minimum of 1. QRI permits 0..255; the Schema note distinguishes 0 (no QoS Rule Identifier assigned) from 1..255 (identifies a QoS Rule).

#### 3. Flag Octet and conditional blocks

Flag Octet bit assignments:

| Bits | Field | Meaning |
|---|---|---|
| 8..7 | Spare | Coded as 0 |
| 6 | PILPI | RTP Payload Information List presence indicator |
| 5 | HEIPI | RTP Header Extension Information presence indicator |
| 4..1 | Transport Protocol | RTP / SRTP |

Current Schema bit offsets, widths, fixed-zero Spare region, and Layout order match.

`R-PROTOCOL-DESCRIPTION-FLAGS-OCTET` selects the Flag Octet when Entry Length != 1. HEIPI and PILPI independently control their corresponding blocks through `R-PROTOCOL-DESCRIPTION-HEADER-EXTENSION-PRESENCE` and `R-PROTOCOL-DESCRIPTION-PAYLOAD-INFORMATION-LIST-PRESENCE`. Both conditions require Flags to be present and are correctly expressed.

The RTP Header Extension block follows the Flag Octet. The Payload Information List follows the Header Extension block, or directly follows the Flag Octet when the Header Extension is absent. Current Placement Rule `R-PROTOCOL-DESCRIPTION-PAYLOAD-INFORMATION-LIST-PLACEMENT` expresses this variable position.

#### 4. Transport Protocol and Spare handling

Transport Protocol is in Flag Octet bits 4..1:
- 0001: RTP;
- 0010: SRTP;
- Other values: Spare; the corresponding Protocol Description Entry shall be ignored.

The current enum preserves the 0, 1, 2 and 3..15 code space. The wire representation does not lose Reserved values. Ignoring an Entry with a Spare value is protocol semantics; it must not be turned into a structural parse failure in the base Codec. Current enum notes retain the ignore semantics without turning them into an executable condition. Preserving the raw value in the base Codec and ignoring the Entry in the protocol-processing layer is the correct layering.

#### 5. RTP Header Extension Information

This block is fixed at 2 octets:
- RTP Header Extension Type: 1 octet;
- RTP Header Extension ID: 1 octet.

Current Schema fixed length and field order are correct. Type 00000001 means RTP Header Extension for PDU Set Marking; other values are Spare and the corresponding Entry is ignored.

**Conditional value-domain risk:** The specification applies the ID range 1..255 only when the Header Extension Type is non-Spare. Current Schema sets `value_min: 1` and `value_max: 255` unconditionally on the ID field. If Decode enforces this range unconditionally, a wire value with a Spare Type and ID 0 may be rejected, although the specification says to ignore the corresponding Protocol Description Entry. The base Codec should first read and preserve both raw octets. The conditional value domain and the action of ignoring the Entry belong to upper-layer protocol semantics.

#### 6. RTP Payload Information List

The List is structured as:
1. List Length: 2 octets;
2. RTP Payload Information Entry;
3. End of content determined by List Length.

Each RTP Payload Information Entry is structured as:
1. RTP Payload Format: 1 octet;
2. Number of RTP Payload Types: 1 octet;
3. That many RTP Payload Type octets.

Current `R-LENGTH-RTP-PAYLOAD-INFORMATION-LIST`, `R-RTP-PAYLOAD-INFORMATION-LIST-LAYOUT`, `R-RTP-PAYLOAD-INFORMATION-LAYOUT`, and `R-COUNT-RTP-PAYLOAD-TYPES` cover nested length, Entry structure, and Payload Type Count.

**Confirmed Schema constraint gap:** TS 24.501 V19.6.2 table 9.11.4.39.1 NOTE 2 states that the RTP Payload Information List **shall contain only one RTP Payload Information entry** in this Release. Current Schema models `rtp_payload_information` as repeated and terminates at Container End. It has no Count Rule or min/max constraint to enforce exactly one Entry. The field note records “only one”, but a note is not a machine-executable constraint. This is a confirmed rule-coverage gap.

**Correction to the previous recommendation: the existing `NasCountRule` cannot directly express this constraint.** Its `count_field` is required. The rule binds an explicitly encoded wire Count field to the repeated list it counts. The Protocol Description List has no separate Count field; its boundary is determined by the two-octet Length. Do not invent a Count field, and do not misuse `R-COUNT-RTP-PAYLOAD-TYPES` for the number of List Entries.

Likewise, `NasLayoutStep.count_rule_id` means count-driven repetition, not a general collection-cardinality constraint. Field-level `repetition` offers only NOT_REPEATED / REPEATED_OPTIONAL / REPEATED_REQUIRED and cannot express exactly one.

The correct conclusion is: **the Schema rule vocabulary has a capability gap**. The generic Schema contract needs a repeated-element cardinality constraint independent of a wire Count (for example, `min_elements` / `max_elements` bound to the list field, or a separate Cardinality Rule). The generic Repeat constructor must define this constraint for both Encode and Decode. The NAS instance can then declare exactly one element. The representation should first be reviewed in the generic design; do not add a NAS-only rule as a local workaround. Retaining the Protobuf repeated field is reasonable.

#### 7. Payload Format and Payload Type Spare semantics

RTP Payload Format:
- 00000001: H.264/AVC;
- 00000010: H.265/HEVC;
- Other values: Spare; the corresponding RTP Payload Information Entry shall be ignored.

Current enum preserves the full 8-bit code space and records Spare semantics. Structural coverage is consistent.

RTP Payload Type is a one-octet wire field. The normative usable values are 0..127; 128..255 are Spare and the UE shall ignore a Spare value.

**Direction semantics are not yet specified clearly:** Current Schema defines the field as 8-bit and also sets `value_max: 127`. NAS says 128..255 are Spare and the UE shall ignore the value; it does not require the base structural decoder to reject the whole message. The NAS options comment defines `value_min/value_max` as the field's valid value domain, but provides no Encode/Decode direction marker or conditional expression. The generic design distinguishes `ValueAdmissible` from `WireAdmissible` and includes range constraints in PrimitiveSpec, but it does not yet state how one range declaration is consumed direction by direction. We therefore cannot claim that Runtime rejects the value, nor claim that the range affects Encode only. The direction contract must be explicit: Encode's sendable domain is 0..127; Decode's wire carrier domain is 0..255, preserving 128..255 in the decoded value so the protocol semantic layer can ignore the Spare value as required.

#### 8. Applicability of the IE in NAS messages

Protocol Description IE appears in PDU SESSION ESTABLISHMENT ACCEPT and PDU SESSION MODIFICATION COMMAND. Whether the network provides it depends on procedure/network decisions, not on fields inside the IE.

The current message-level rules at both locations are `SEMANTIC_ONLY` and depend on external procedure state supplied by the caller. This matches the project's layering decision: the base Codec needs no Context; it parses the IE wire structure. Message/procedure conformance belongs to a separate protocol semantic layer.

#### 9. Current disposition

- Type 6 IE minimum complete length is 6 octets, corresponding to a 3-octet minimum Value; current Schema is correct.
- Entry Length, QRI, delete/add/replace semantics, Flag Octet, and HEIPI/PILPI conditional blocks have corresponding rules.
- Spare values for Transport Protocol, Header Extension Type, and Payload Format are recorded with their ignore scope; the base Codec must not turn “ignore” into structural parse failure.
- Header Extension ID range 1..255 is conditional on Type being non-Spare; current field metadata does not express that condition. Verify the hard-constraint consumer path.
- **Confirmed gap:** The current Schema vocabulary cannot machine-express the RTP Payload Information List cardinality of “exactly one Entry”. The existing Count Rule cannot be reused because the List has no wire Count field.
- **Generic contract gap:** Encode/Decode direction semantics for `value_min/value_max` are not defined. RTP Payload Type should allow Decode to preserve the full 8-bit wire value while limiting Encode's sendable domain to 0..127.
- Message-level IE applicability remains SEMANTIC_ONLY; the base Codec does not need external Context.
- This round updates audit documentation only. No Schema, Registry, Runtime or Rust changes were made, and no Codec was executed. These are static Schema audit findings, not reproduced runtime failures.


#### 10. Generic metadata contract review and evidence boundary

This round inspected the pinned local `examples/NAS/nascodec/v1/nas_options.proto`, the NAS Registry, generic `semantic-contracts.md`, `rust-runtime.md`, and the repository phase gate.

- The repository has no production Rust Runtime. The Runtime validation directory explicitly remains blocked by the project phase gate. There is therefore no production `value_min/value_max` execution path to inspect. The risks above must not be described as reproduced runtime defects.
- The comments for `NasFieldMetadata.value_min/value_max` define a field's valid value domain, but provide no Encode/Decode direction marker or conditional expression.
- `NasCountRule.count_field` is required, and `count_rule_id` is attached to an explicit Count field. It cannot express a list-cardinality bound when no wire Count exists.
- `NasLayoutStep.count_rule_id` also drives repeated-element consumption from an explicit Count. `NasIeRepetition` cannot express exact cardinality.
- Generic PrimitiveSpec already lists range/enum constraints, and the generic correctness model distinguishes Encode's ValueAdmissible from Decode's WireAdmissible. However, directional range consumption, Spare-value preservation, and upper-layer ignore behavior still need explicit generic contracts.

The conclusion is therefore refined from “Runtime may reject” to “**the Schema metadata vocabulary and directional semantics contract are not yet closed**.” The next step is to complete generic Repeat cardinality and Primitive value-domain direction semantics before returning to the NAS Schema instance. No Schema options, Registry, Runtime, or Rust code were changed.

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
