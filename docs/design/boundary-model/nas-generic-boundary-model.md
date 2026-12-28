# NAS-First Generic Codec Boundary Model and Runtime Contracts

**Status: DESIGN DRAFT / REVIEW REQUIRED**  
**Tracking:** Issue #23; NAS delegated-boundary audit PR #22  
**Scope:** Generic boundary model, Schema mapping, Decode/Encode contracts, static validation, and proof obligations  
**Non-goals:** No Schema, Registry, Rust Runtime, or Lean changes in this phase; no PFCP/GTP mapping.

## 1. Problem and design goals

The previous pass completed a Schema source-contract inventory for 78 delegated field references in Registry v8. The inventory shows that the absence of a fixed `bit_width` does not imply that a parser should consume the remainder of its parent. Actual boundaries may come from fixed width, IE length, internal length, count plus element layout, conditional presence, or an explicit parent-termination rule.

The objective is not to add 78 Runtime branches for 78 fields. It is to define a small set of composable and verifiable generic boundary primitives. NAS IE framing remains NAS-specific. The generic engine executes only explicit boundary contracts.

Goals:

1. A child parser cannot read outside the range granted by its caller.
2. Every successful parse reports its actual consumed length.
3. A parent explicitly chooses complete consumption or prefix consumption under a defined sequence layout.
4. Unknown semantics may be preserved when the byte boundary is known.
5. Unknown boundaries fail closed. The parser must not scan, guess, or absorb later fields.
6. Encode validates independently. Decode success and round-trip equality are not substitutes for Encode correctness.
7. Protobuf is a structured Schema/data carrier, not the NAS wire format. ASN.1 type and constraint concepts may inform the design, but NAS must not be modeled as BER.

## 2. Terminology and boundary ownership

### 2.1 Keep three responsibilities separate

| Layer | Responsibility | Examples |
|---|---|---|
| Wire Framing | Locate the start and end of an on-wire IE / field | NAS LV, TV, TLV, TLV-E |
| Structural Layout | Arrange child fields within an already bounded parent range | ordered fields, conditional fields, count + element layout, choice |
| Semantic Decoder | Interpret the meaning of an already sliced value | EAP, DNN/APN, Timer, LCS application value |

One layer must not invent information for another. A semantic parser does not search for the next NAS IEI. A discriminator does not provide a length. A count does not provide the boundary of a variable-length element.

### 2.2 Every parser owns exactly one input range

Let the parent grant the child the half-open range:

`S = [start, end)`

The child may access only S. NAS also contains half-octet fields that share an octet, so the model must support bit-addressable ranges rather than assuming every field begins on an octet boundary. A successful result should report an absolute consumption position or consumed bit count:

`DecodeResult<T> = (value: T, consumed_bits: usize)`

with:

`0 <= consumed_bits <= |S|_bits`

Design decision: a bit cursor should be the generic core's underlying position representation, with an efficient octet-aligned fast path. Only layouts that explicitly declare PackedFields / FixedBits need bit-level operations; ordinary byte-oriented protocols should not pay a per-field bit-operation cost. This covers NAS Type 1 TV and provides a foundation for future bit-oriented wire backends such as PER. An octet-aligned parser may expose a convenience consumed-octets view, but it must retain the bit offset for half-octet IEs. A child must never report a consumption position beyond S. A parent must not give the entire message buffer to a parser that is only authorized to process one IE value.

### 2.3 Boundary categories are not a single enum

The eight categories from the audit are contract labels across different dimensions, not mutually exclusive wire-format variants:

- FixedWidth
- LengthDelimited
- CountDelimited
- ParentRemainder / ConsumeRest
- ConditionalFixedWidth
- DiscriminatorSelected
- UnknownButBounded
- UnknownBoundary / NotEstablished

They compose. Examples:

- Conditional + FixedWidth: a fixed two-octet field present only when a condition holds.
- DiscriminatorSelected + FixedWidth: a choice selects one branch, each with a fixed width.
- CountDelimited + ElementLayout: count determines the number of elements; element layout determines each element's byte consumption.
- LengthDelimited + DiscriminatorSelected: the parent first slices a bounded value, then a child discriminator selects its internal structure.
- UnknownButBounded + LengthDelimited: semantics are unknown, but the outer length gives a safe slice to preserve.

Therefore, the Runtime core should use composable boundary expressions / layout nodes, not a `BoundaryKind` enum with eight exclusive variants.

## 3. Unified boundary model

### 3.1 Boundary expressions

The following conceptual model is recommended. These are design semantics, not a demand to copy these names directly into Rust enums or Protobuf messages.

| Concept | Meaning | Required contract |
|---|---|---|
| Fixed(n) | Consume exactly n octets | n > 0 unless zero width is explicitly allowed; check remaining input |
| FixedBits(n) | Consume exactly n bits | Check bit range; declare bit order and shared-octet rules |
| PackedFields(widths, order) | Multiple fields share one or more octets | Declare each field's bit offset/width; do not silently round each field up to a separate octet |
| LengthOf(field, unit, bias) | Child range is derived from a previously parsed length field | Parse the length first; declare unit, bias, and included range |
| CountOf(field) + Element(layout) | Parse the declared number of elements | Bound count; each element must have an independently determinable boundary |
| ParentEnd | Consume the remaining range of the current parent | Only a statically provable terminal node may use it |
| Choice(discriminator, branches) | Select a branch from a discriminator | Every branch must define its own complete boundary contract |
| Conditional(condition, node) | Condition determines whether the node exists | Condition source and evaluation point are explicit |
| OpaqueWithin(parent-bound) | Do not interpret inner semantics; preserve the current bounded slice | Never cross the parent slice; do not claim inner structure was validated |

LengthOf must further state whether the length includes itself, the IEI, only the value, or another region; whether its unit is octets or bits; and whether a fixed bias applies. A vague `length_field` reference is insufficient. Conversion between bit lengths and octet lengths must explicitly define alignment and remainder handling; it must not silently round up.

CountOf answers only “how many”. It does not answer “how long is each element”. If Element(layout) is variable length, each element needs its own length, fixed layout, provable termination rule, or an explicit parent segmentation rule. Without one, the layout is incomplete.

### 3.2 Parent and child ranges

The parent first establishes a bounded slice through framing, then passes only that slice to the child:

1. Read the minimum header required for framing.
2. Verify the complete length field is available.
3. Check minimum/maximum length, integer overflow, and parent remaining capacity.
4. Calculate the child range.
5. Pass only that range to the child parser.
6. Validate the actual consumed length against the selected consumption policy.

Nested lengths must narrow the range at every level. A child cannot reread the original message buffer to bypass its parent's boundary.

### 3.3 Strict conditions for ConsumeRest

`ParentEnd` / `ConsumeRest` is not the default for “no bit_width”. It is allowed only when all conditions hold:

- The current parent's end was established by trusted framing.
- The node is terminal in that parent's layout.
- No later sibling requires independent parsing.
- The terminal rule comes from the protocol or explicit Schema layout, not sample-based inference.
- Encode can generate the node under the same parent-boundary contract.

Static validation must reject a layout with a parseable sibling after ConsumeRest. ConsumeRest cannot establish a parent boundary that does not already exist.

## 4. Decode contract

### 4.1 Interface semantics

The Runtime should distinguish two consumption modes:

- `decode_prefix(input, start_bit, context) -> (value, consumed_bits)`: parse a prefix and return the actual consumption position. Use only where the parent layout defines what follows.
- `decode_exact(input, start_bit, bit_length, context) -> value`: require the child to consume the entire granted bit slice. Trailing bits produce an explicit error.

Octet-aligned parsing may expose a convenience `consumed_octets` interface, but it cannot replace the underlying bit cursor.

Both may share an internal parser, but callers must not depend on implicit “consume the rest” behavior.

### 4.2 Success invariants

For an input slice of N bits, a successful result must satisfy:

`0 <= consumed_bits <= N`

Additionally:

- Every read stays within the slice.
- All length arithmetic uses checked operations.
- An incomplete length field fails.
- A declared length beyond the parent remainder fails.
- An excessive count fails before allocation or iteration.
- Reported consumed_bits equals the actual bit-cursor delta.
- Exact mode requires consumed_bits = N.
- Framing that requires octet alignment checks that the bit offset is zero.
- Half-octet fields correctly handle the shared octet's high/low nibble and the protocol-defined bit order.

### 4.3 The only legitimate source of prefix consumption

Prefix mode must be explicitly selected by the parent layout. For example, a parent may parse two adjacent fields in a fixed sequence, where the first has a fixed width and the second is defined by the parent's remainder. A child parser's incidental success does not implicitly authorize trailing bytes.

### 4.4 Handling unknown content

There are three cases:

1. **UnknownButBounded**: the current value range is established by a NAS IE length or another trusted boundary. Raw bytes may be preserved with an unknown/uninterpreted semantic status.
2. **UnknownBranchButBounded**: the outer range is known, but the discriminator is unsupported. Preserve the complete bounded branch if protocol policy allows, or return an unsupported-discriminator error. Do not guess the inner structure.
3. **UnknownBoundary**: the length of unknown content cannot be determined and no provable termination rule exists. Fail closed. Do not scan for a later byte that resembles an IEI.

“Bytes preserved” does not mean “semantics validated”, nor does it prove that the message is safe to forward. Forwarding policy belongs to a separate upper layer.

## 5. Encode contract

Encode is an independent correctness obligation from Decode.

Recommended sequence:

1. Validate required fields, conditional presence, and discriminator/branch consistency.
2. Calculate or validate each child value length.
3. Recompute on-wire LengthOf fields; do not trust caller-supplied derived lengths.
4. Check protocol minima/maxima, length-field width, and integer overflow.
5. Check that Count matches the actual element count.
6. Check that ConsumeRest is terminal in the layout.
7. Emit bytes only after preflight checks succeed, so a failure cannot leave partial output that looks complete.

For nested structures, determine the inner encoded length first, then calculate outer framing lengths from the resulting region. The inclusion rule for each length must come from the concrete protocol wire plan.

Encode must not silently pad, truncate, or reorder fields merely to make output decodable, unless the protocol and Schema explicitly require that normalization.

## 6. Mapping NAS wire plans and Protobuf Schema

### 6.1 Core principle

Protobuf field numbers, message nesting, and optional presence are Schema data-model constructs. They are not NAS IEIs, NAS on-wire field order, or NAS length fields.

The NAS wire plan must explicitly carry the on-wire contract, including:

- NAS IE format: TV, LV, TLV, TLV-E, fixed header fields, etc.;
- IEI and IEI bit width;
- length-indicator position, width, unit, and included range;
- value minimum/maximum length;
- field presence conditions;
- wire ordering / repetition;
- inner layout, count, discriminator, and parent boundary;
- external semantic reference and version status.

Protobuf carries message structure and option metadata. Runtime maps Protobuf values to a NAS wire plan through explicit NAS metadata. It must not infer wire order or IEI from Protobuf field numbers.

### 6.2 Recommended mapping

| NAS source contract | Generic model | Protobuf / NAS metadata responsibility |
|---|---|---|
| Type 1 TV | FixedBits(4) + packed NAS TV framing | Half-octet IEI and half-octet value bit offset/order |
| Type 3 TV fixed value | NAS TV framing + Fixed(n octets) | Full-octet IEI and following fixed-width value |
| Type 4 TLV | LengthOf(IE length) | IEI, length indicator, value bounds |
| Type 6 TLV-E | LengthOf(16-bit IE length) | Two-octet length and inclusion rule |
| Mandatory LV | LengthOf(prefix) | Value length and range constraints |
| Count + repeated element | CountOf + Element(layout) | Count source, maximum, element layout |
| Choice / discriminator | Choice | Complete discriminator-to-branch mapping |
| Conditional IE | Conditional + framing node | Condition rule and dependencies |
| Terminal field | ParentEnd | Explicit terminal marker and static validation |
| Unknown but bounded value | OpaqueWithin | Raw bytes and unknown semantic status |
| Unknown and unbounded value | NotEstablished | Schema error/blocker; no executable consumption path |

An existing `DELEGATED_STRUCTURE` rule must not be interpreted directly as `ConsumeRest`. It means that the field's internal structure is handled by a delegated structure rule; that delegated structure still requires a bounded input contract.


### 6.3 Relationship to ASN.1

ASN.1 concepts such as abstract types, CHOICE, constraints, sequences, and repeated structures can inform a common vocabulary for data semantics and constraints. This does not make NAS an ASN.1 BER protocol, nor does it make BER TLV the universal wire framing.

NAS is the current priority. Future PER or other wire encodings should add their own wire-plan / codec backend and reuse abstract structure, constraints, and boundary validation contracts. NAS wire details must not be embedded into the generic type system.

### 6.4 The descriptor is input; the Compiled Wire Plan is the Runtime execution object

The current NAS Protobuf contract already uses custom options to carry wire metadata. This does not encode the NAS wire format into Protobuf itself. It explicitly associates the NAS structure with its wire rules.

The existing nascodec.v1 contract provides these entry points:

| Descriptor location | Existing option | Responsibility |
|---|---|---|
| FileOptions | (nas_file) | Schema identity/version, specification references, complete rule registry |
| MessageOptions | (nas_message) | Top-level NAS message identity, direction, message type, field-number policy |
| MessageOptions | (nas_ie) | Normative identity and length contract for one IE value-part message |
| MessageOptions | (nas_wire) | Fixed bit regions, message value width, layout-rule reference |
| MessageOptions | (nas_envelope) | Security/transparent envelope role, selector, and payload boundary |
| FieldOptions | (nas) | IEI, format, category, order, presence, bit coordinates, and length/condition/choice/count/placement/delegation references |

Rules are not scattered in free-form text. They are registered under stable IDs in (nas_file).rules and serialized into the same FileDescriptorSet. Runtime does not need a sidecar JSON rule file. Notes, summaries, and field names are not executable rule sources.

**The Runtime should not interpret the descriptor ad hoc for every field.** The Loader should perform one deterministic compilation:

1. Parse the FileDescriptorSet and register all custom-option extensions.
2. Read (nas_file); validate schema version, rules-registry version, and rule-ID uniqueness.
3. Traverse message and field descriptors and build stable fully qualified message/field indexes.
4. Resolve every rule reference. Check target existence, kind compatibility, reference scope, and executable readiness.
5. Compile the Protobuf message tree, field options, and structured rules into an internal Compiled Wire Plan.
6. Run static boundary validation on the Compiled Wire Plan. Enable Encode/Decode only after all required checks pass.

The Compiled Wire Plan is the Runtime's read-only execution object. It is an in-memory execution plan deterministically compiled from the descriptor, not a second authoritative Schema, persisted IR, or manually maintained sidecar file. The Loader may build indexes and precompute offsets, but it must not change the wire semantics declared by the descriptor. Identical descriptor bytes, Engine contract version, and LoadOptions must produce equivalent Compiled Wire Plans.

### 6.5 Mapping Protobuf metadata to the generic boundary model

| Existing NAS option / rule | Compiled generic model | Constraint |
|---|---|---|
| format, category, iei, iei_width_bits, length_indicator | NAS-specific Wire Framing node | Interpreted only by the NAS backend; never generalized into a universal BER/TLV assumption |
| value_min_octets, value_max_octets | Value Bounds | Checked separately from IEI/length indicator; bounds describe the value part, excluding outer IEI/LI |
| bit_octet, bit_msb, bit_width, value_bits | BitRange / FixedBits | bit_octet is 1-based; bit_msb is 1-based with 1 as the least significant bit and 8 as the most significant bit, defaulting to 8. A field consumes from bit_msb down to bit 1 in the first octet, then from bit 8 down to bit 1 in each following octet. bit_octet is value-part-relative by default, but field-relative when variable_position=true; do not reverse bit order independently |
| NasFixedBitRegion in (nas_wire) | FixedBits(value) | Explicit Encode/Decode checks for unmodelled spare/reserved bits |
| encoding_order | Ordered Layout | Used only as explicitly declared wire order; never replaced by Proto field number or descriptor declaration order |
| presence, condition_rule_id, NasConditionRule | Conditional(PresenceRelation, Predicate) | Preserve necessary/sufficient/biconditional relations; SEMANTIC_ONLY is retained for higher-level procedure validation and is not evaluated by the base structural Codec |
| repetition, count_rule_id, NasCountRule | Repeat + CountOf | Validate count together with element layout; a count does not automatically delimit variable-length elements |
| element_layout_rule_id, NasElementLayoutRule, NasLayoutStep | Ordered Composite Layout | FIELD, LENGTH_FIELD, ONE_OF_VARIANT, REPEATED_ELEMENT, CONDITIONAL_BLOCK, DELEGATED_PAYLOAD, and END each have defined semantics |
| length_derivation_rule_id, NasLengthDerivationRule | LengthOf(measure, scope, inclusion) | Establish length unit, measured range, and whether the length field includes itself |
| length_width_rule_id, NasLengthWidthRule | Length Prefix Width Selection | Discriminator/direction cases must resolve uniquely; a default must not conceal a missing case |
| discriminator*, NasDiscriminatorSourceKind | Choice(selector, variants) | Selector source and message scope must resolve; every branch has its own boundary |
| placement_rule_id, NasPlacementRule, NasPlacementSegment | ParentLayoutPosition / Placement | Variable position must not be mistaken for ParentEnd; shared octets are interpreted with bit coordinates |
| delegation_rule_id, NasDelegatedRule | Delegated(Boundary, SemanticOwner) | boundary_known=false or readiness=INCOMPLETE must not produce an executable consumption path |
| decoder_only | NonWireField | Decoder-side evidence only; never included in Encode wire layout |
| NasEnvelopeMetadata | Envelope + Bounded Payload | Both envelope selector and payload boundary must be explicit; never infer them from message names |
| NasRuleDefinition.readiness | Rule Execution Gate | EXECUTABLE / EXECUTABLE_WITH_CONTEXT / DELEGATED / INCOMPLETE / SEMANTIC_ONLY require distinct handling; INCOMPLETE fails closed and SEMANTIC_ONLY is not evaluated by the base structural Codec |

The current NAS contract's length measures use octets. Although the generic model supports bit slices, this does not mean the current NAS Descriptor expresses bit-length prefixes. The bit cursor primarily handles bit fields, shared octets, and exact consumption positions. If a future protocol requires bit-length prefixes, extend that wire backend and descriptor contract explicitly.

This mapping does not add a parallel Boundary enum to every Protobuf field. Existing custom options are the NAS source contract. The Loader compiles them into a generic, protocol-neutral internal model. The generic model is not written back into Protobuf, and NAS Schema does not need to adopt the generic Codec's internal type names.

### 6.6 Three concrete mapping examples

**Example A: Type 1 TV half-octet field**

- For an OPTIONAL_IE occurrence, format/category declares NAS Type 1 TV; iei plus iei_width_bits=4 declares the half-octet IEI width; value_bits=4 declares the value width in the other half of the same octet. PduSessionType in the current 5GSM PDU Session Establishment Request and RequestType in 5GMM UL NAS Transport are concrete Schema examples.
- However, TYPE_1 category does not mean every field has an IEI. A half-octet message-header field may have wire_role HEADER and share an octet with a SPARE_HALF_OCTET field; such a field has no IEI and must be compiled from wire_role and bit coordinates without inventing an IEI.
- bit_octet/bit_msb/bit_width describe field coordinates inside the value part. If the field is the complete half-octet value, its coordinates must agree with that value-part definition.
- The compiled result is one packed framing node sharing an octet, not “a full IEI octet followed by a value octet”.

**Example B: Type 4 TLV DNN**

- The occurrence's format/category/iei/length_indicator describe NAS TLV framing.
- value_min_octets/value_max_octets constrain the complete DNN value part.
- Inner APN label lengths are interpreted by the DNN semantic parser inside the bounded slice granted by the outer NAS IE.
- The outer NAS IE length and inner APN label lengths are not merged. No inner read may cross the DNN slice.

**Example C: Count + variable-length elements**

- NasCountRule binds the count field to the repeated list and defines the count source.
- NasElementLayoutRule defines each element's layout and termination.
- If the element layout has no per-element length, fixed width, provable terminator, or other computable boundary, the compiler must reject that execution path. A known count does not allow the parent remainder to be divided evenly among elements.

### 6.7 Descriptor static checks and unresolved paths

The Loader / Descriptor validator must check at least:

1. Every top-level NAS message field has an explicit wire role consistent with presence, IEI, format, and order; decoder-only fields are excluded from wire output.
2. Every IEI width, IE category, IE format, length-indicator, and wire_role combination is valid. A Type 1 OPTIONAL_IE shares an octet between IEI/value; HEADER/SPARE_HALF_OCTET fields are instead composed by bit coordinates. Neither may compile into two independent octets.
3. Every field bit range is inside its parent value range and does not overlap another field unless an explicit sharing/composition rule allows it; all coordinates follow the bit-coordinate contract.
4. Every rule ID is unique; every reference resolves; rule kinds match; reference targets and scopes are valid.
5. LengthOf fully identifies the length field, measured region, unit, inclusion rule, and width rule. Length arithmetic uses checked operations.
6. CountOf binds the count field to the repeated list; the element layout independently determines every element boundary.
7. Choice has one resolvable discriminator source, non-overlapping cases, and a clear boundary for every branch.
8. ConsumeRest / ParentEnd is bound only to a known local parent slice and is terminal in that layout.
9. Delegated payload declares its boundary; semantic delegation cannot expand the slice granted by the parent.
10. INCOMPLETE rules, unknown boundaries, missing length cases, and ambiguous selectors block execution of the affected message.
11. SEMANTIC_ONLY conditions retain their complete expressions and normative references, but the base structural Codec must not require procedure state or mistake them for executable structural-presence conditions.
12. When variable_position=true, the bit_octet origin must be interpreted relative to the field's own start, as required by the option contract; it must not be interpreted relative to the whole IE value.
13. A single current NasFixedBitRegion covers a bit range within one octet. A reserved run spanning octets must be declared and validated one octet at a time.

Known evidence gaps for Non-3GPP Delay Budget, Unknown Packet Filter Component, SOR GAD, and Time Duration must remain NOT ESTABLISHED / INCOMPLETE. A Descriptor field, rule ID, or delegated marker does not prove that its boundary is closed.

### 6.8 Current Descriptor / Runtime evidence boundary

The current ca-schemas NAS package has the nascodec.v1 custom-option contract, a FileDescriptorSet, 833 rules (Registry v8), and generated-artifact drift checks. There is automated evidence for Schema structure coverage and rule-reference checks. This does not mean the generic Codec Runtime is fully implemented.

The historical Codec probe exercised Descriptor loading and a limited vector set only for the 0xC9 PDU Session Modification Request family. It did not execute full 5GMM/5GSM Decode/Encode or prove a complete Rule Interpreter. The full-schema README explicitly lists the full Descriptor Runtime as not implemented. This design therefore specifies the contract that a Loader / Compiled Wire Plan must satisfy; it does not relabel existing Schema CI or the historical Loader POC as Runtime PASS.

The current rule registry also contains SEMANTIC_ONLY conditions. Their complete expressions are retained in the Descriptor, but the base structural Codec does not evaluate conditions that require procedure or external context. Structural parsing, procedure applicability validation, and higher-level business decisions must remain separate layers.

**This revision does not propose any new Protobuf option fields.** First validate coverage using the existing nascodec.v1 contract. Only if a per-entry Descriptor review proves that a boundary contract cannot be represented should a minimal, backward-compatible option extension be proposed. Do not extend the Descriptor merely to make the abstract model look complete.

## 7. Representative NAS examples

### 7.1 LV

LV framing reads a one-octet length L and establishes a value slice of length L. The value parser sees only that slice. Decode checks the minimum/maximum and parent remaining length. This is not ParentEnd.

### 7.2 TV: Type 1 and Type 3 must be distinguished

TV has no separate length field, but the on-wire layouts differ by IE category.

#### 7.2.1 Type 1 TV (half octet)

A Type 1 TV IEI occupies one half octet, and its value occupies the other half of the same octet. They share one octet. Schema must declare the IEI nibble position, value nibble position, and bit order. Runtime must use a bit cursor; it must not model this as “one full IEI octet followed by one value octet”. The audit contains this layout for IMEISV Request, Non-3GPP NW Provided Policies, and Release Assistance Indication.

#### 7.2.2 Type 3 TV (full-octet IEI)

A Type 3 TV IEI occupies one full octet, followed by a value of at least one octet. The exact width comes from the IE type contract. If the value is fixed at one octet, framing is a full-octet IEI plus Fixed(1). The parser must not treat the rest of the message as the value. Type 3 TV and Type 1 TV cannot share an undifferentiated “TV = IEI + value” layout.

### 7.3 TLV and TLV-E

TLV and TLV-E each read their own NAS framing length and establish a bounded value slice. Their length-field widths differ; neither is BER TLV. The value parser must not consume the outer IEI or length again.

### 7.4 Fixed-width timer

The current NAS Schema source audit declares the value metadata for GPRS Timer / Timer 2 / Timer 3 as exactly one octet, and the corresponding occurrences agree with that boundary: Type 3 TV has no value-length field; Type 4 TLV has an outer IE length, but the value is still required to be exactly one octet. The audit also found that the field notes in the three common structures incorrectly say “variable-length octet string”. This text conflict is recorded as a Schema documentation defect and remains pending a Schema revision. Timer bit-field and time-unit semantics still require separate verification against the pinned TS 24.008 edition.

### 7.5 Count + Element Layout

If count = 3, Runtime must parse three elements. Each element layout must independently determine its consumption. If an element is variable length but has no internal length, fixed width, or termination condition, count alone is insufficient.

### 7.6 Discriminator-selected branch

Parse the discriminator, then select exactly one branch. Every branch must define a boundary contract. An unknown discriminator must not trigger trial parsing of every branch until one happens to succeed.

### 7.7 EAP dual length

NAS Type 6 framing first slices the EAP value. The EAP parser then checks EAP's own Packet Length. The EAP parser may access only the NAS slice; the EAP internal Length cannot replace the NAS IE Length. Handling bytes beyond the EAP Length must follow the specific carrying rules; do not automatically classify them as padding.

### 7.8 Unknown bounded and unknown boundary

An unknown IE value fully bounded by a TLV length may be preserved as opaque bytes. An unknown Packet Filter Component may have no determinable width from its component type. Even if the Packet Filter parent is bounded, the inner component boundary cannot be inferred; parsing must stop at that layer.

### 7.9 Known incomplete paths

- Non-3GPP Delay Budget: PFPI-selected entries lack per-entry count/length, so the end of each entry cannot be derived.
- Unknown Packet Filter Component: the unknown component type has no width contract, so the next component cannot be located.
- SOR GAD: the shape-type-to-width mapping and specification edition are not pinned; this path cannot currently be marked complete.
- Time Duration: no actual occurrence was found in the current NAS 5GMM / 5GSM message files, and the IE definition has no value bounds. Its use-site contract remains unestablished.

Keep these as explicit NOT ESTABLISHED / BLOCKED items. Do not make the inventory green by defaulting them to ParentEnd.

### 7.10 Representative coverage cross-check against the 78-entry audit

The following are not 78 new Runtime special cases. They map observed structures from the audit to the same composable model contracts. Each occurrence must still retain its own IEI, length/count source, and parent range.

| Audited structure | Representative entries | Model coverage |
|---|---|---|
| Type 1 TV half-octet | IMEISV Request, Non-3GPP NW Provided Policies, Release Assistance Indication | FixedBits + PackedFields; shared octet |
| Type 3 TV full-octet IEI | EPS NAS Security Algorithms, Time Zone, Time Zone and Time, GPRS Timer occurrences | NAS TV framing + FixedWidth |
| Type 4 TLV / Type 6 TLV-E | ABBA, AUTN, NAS Message Container, SOR Secured Packet, ATSSS Container | LengthOf + bounded child slice |
| Fixed field positioned by parent layout | Ciphering Data Set Validity Start Time | ParentLayoutPosition + FixedWidth; not ParentEnd |
| Nested local lengths | PCO, ePCO, AUN3 key content, Non-3GPP Device Identifier, ECS FQDN | Nested LengthOf; each layer narrows its slice |
| Count + fixed element | URSP Connection Capability Identifier | CountOf + Fixed(1) element |
| Count + variable element | Non-3GPP Delay Budget | CountOf is insufficient; missing per-entry boundary remains NOT ESTABLISHED |
| Parent-local remainder | Payload Container Entry Contents, CP-PRUK ID, IPHC trailing container, ECS Unspecified Address Information | ParentEnd; consumes only the already bounded local parent slice |
| Discriminator-selected | N3IWF Identifier, Service-level-AA Server Address, SOR shape | Choice + independent boundary contract per branch |
| Unknown but bounded | Unknown Type 6 IE, Unknown QoS Flow Parameter, Unknown ePCO Additional Parameter | OpaqueWithin; preserve bytes bounded by outer length |
| Unknown inner boundary | Unknown Packet Filter Component | UnknownBoundary; stop parsing the current child structure |
| Dual lengths | EAP Message, DNN/APN labels | Outer NAS LengthOf + inner protocol length parser; neither substitutes for the other |
| Conditional presence + fixed width | MBS Start Time, MBS Back-off Timer, Slice Deregistration Inactivity Timer | Conditional + FixedWidth; message/entry condition controls presence |

The representative cross-check confirms that the model needs bit-level packing, octet framing, nested lengths, count/layout, choice, conditional presence, parent-local termination, opaque bounded values, and unresolved boundaries. Adding bit-level packing is necessary to cover the Type 1 TV and 4-bit value layouts found in the audit. This table selects representatives by model category; it is not a 78-row occurrence traceability matrix. The detailed per-entry source evidence remains in the delegated-boundary audit. This table is not evidence that these occurrences have passed Runtime tests.

## 8. Static Schema / Descriptor validation

Before any Runtime execution, static validation should reject at least:

1. LengthOf references a missing, unreadable-at-that-point, or incompatible length field.
2. A length rule omits unit, inclusion range, or bias.
3. A declared maximum cannot be represented by the length-field width.
4. A repeated Count node lacks an Element Layout.
5. A variable-length element has no internal boundary or provable termination condition.
6. A Choice has no branches or conflicting discriminator values.
7. A Conditional depends on a missing field or invalid evaluation order.
8. A parseable sibling follows ConsumeRest.
9. A child maximum consumption exceeds the parent-authorized range.
10. An unknown boundary is declared as an executable delegated decoder.
11. Encode and Decode derive length from inconsistent sources.
12. A fixed width conflicts with value min/max bounds.
13. A half-octet IE omits the bit positions or bit order of its IEI/value.
14. Bit-to-octet conversion omits alignment rules or silently drops/pads a remainder.
15. An octet-aligned child structure is invoked at a non-zero bit offset.

Static validation should report rule ID, message/field path, failed contract, and source specification reference. A generic “unsupported” result is insufficient.

## 9. Runtime error taxonomy

The following error semantics should be distinguished. Final Rust type names remain an implementation-design decision.

| Error category | Trigger |
|---|---|
| TruncatedInput | Insufficient input while reading a header or value |
| LengthOutOfBounds | Declared length exceeds parent remainder |
| LengthConstraintViolation | Length below/above protocol bounds |
| ArithmeticOverflow | Length, offset, or count arithmetic overflows |
| CountLimitExceeded | Element count exceeds static/runtime maximum |
| InvalidDiscriminator | Unknown or disallowed discriminator |
| MissingConditionalField | A required-by-condition field is absent |
| UnexpectedTrailingBytes | Exact mode did not consume the full slice |
| BoundaryNotEstablished | Schema cannot establish the consumption range |
| UnsupportedSemanticValue | Framing is known but inner semantics are unsupported |
| EncodeConstraintViolation | Structure, length, or branch violates Encode contract |

Errors must preserve actionable context, but must not scan beyond the authorized range to recover.

## 10. Validation obligations and test matrix

Boundary behavior requires separate Decode, Encode, and static-validation evidence. Decode→Encode byte equality must not be the sole proof.

| Capability | Decode positive | Decode negative | Encode check | Static validation |
|---|---|---|---|---|
| FixedWidth | Exactly N octets | Fewer than N | Output exactly N octets | Width/bounds consistent |
| FixedBits / PackedFields | Correct nibble/bit offset | Truncation, misalignment, invalid spare bits | Preserve bit layout and shared octet | Bit positions/order/alignment explicit |
| LengthDelimited | Valid length slice | Truncation, overrun, overflow | Recompute length and enforce max | Valid length source |
| Count + Layout | N valid elements | Excessive count, truncated element | Count equals element count | Every element boundary closes |
| Conditional | True/false paths | Missing field/conflicting presence | Presence matches condition | Dependencies/order valid |
| Choice | Every valid branch | Unknown discriminator | Encode selected branch only | Unambiguous branch mapping |
| ConsumeRest | Complete parent remainder | Later sibling / unknown parent | Emit only as terminal node | Termination provable |
| Opaque bounded | Preserve exact slice | Outer length overrun | Preserve raw bytes if policy requires | Bounded source exists |
| Unknown boundary | Explicit failure | No guessed recovery | No fabricated encoding | Executable path rejected |

Cross-layer properties include:

- A child parser never consumes beyond its input slice.
- No nested layer consumes beyond its parent's authorized bit range.
- A half-octet IEI/value has no bit overlap or incorrect octet alignment.
- Length arithmetic cannot wrap at integer boundaries.
- Invalid input cannot cause panic, out-of-bounds access, or unbounded allocation.
- Derived Encode length equals the actual emitted byte count.
- Exact Decode success implies consumed equals the input slice length.
- Opaque-value preservation proves byte retention only, not semantic correctness.
- Differential / corpus tests are supporting evidence, not substitutes for protocol-contract checks.

## 11. Implementation sequence and gates

After design review, split implementation into the following steps:

1. **G1 — Boundary Model Freeze**: freeze boundary expressions, parent/child slices, consumption modes, and error semantics.
2. **G2 — Descriptor Mapping**: define mapping from Protobuf / NAS metadata to the abstract boundary model and implement static rejection rules.
3. **G3 — Minimal Runtime Primitives**: implement bounded reader, checked length/count, consumed result, and exact/prefix contracts.
4. **G4 — NAS Framing Integration**: integrate NAS LV, TV, TLV, TLV-E, and fixed-header framing.
5. **G5 — Delegated Structure Integration**: integrate only delegated layouts with established boundaries; unresolved paths remain blocked.
6. **G6 — Proof-oriented Tests**: add positive/negative boundary cases, overrun, truncation, overflow, unknown-branch, and corpus regression tests.
7. **G7 — NAS Review Gate**: independently review protocol mapping, Schema contracts, and Runtime evidence before considering other protocols.

Each gate should have its own Issue, acceptance criteria, and evidence. Passing a design document does not imply Runtime acceptance.

## 12. Current disposition

- 78/78 means the Schema source-contract inventory was reviewed. It does not mean all 78 protocol semantics or Runtime paths were verified.
- The eight boundary categories are composable contract labels, not eight mutually exclusive Runtime variants.
- The generic Runtime safety foundation is bounded slice + consumed length + exact/prefix policy.
- NAS framing, generic structural layout, and delegated semantic decoding must remain separate.
- UnknownButBounded may be preserved within its boundary; UnknownBoundary must fail closed.
- NAS remains the first priority. PFCP/GTP are outside this phase.
- This document is a design draft. The model is not frozen, implementation is unchanged, and no Runtime validation is claimed.

## 13. References

- NAS delegated parent-boundary audit: PR #22 (Chinese and English reports)
- NAS generic mapping / incomplete-rule audit: Issue #20
- 3GPP TS 24.501: NAS message and IE framing / semantics
- 3GPP TS 24.007 V19.3.0 Release 19 §11.2.1: Type 1 / 3 / 4 / 6 IE categories and V/TV/LV/TLV/LV-E/TLV-E framing
- RFC 3748 §4: EAP packet format and packet length
- 3GPP TS 23.003 §9.1: APN / DNN label structure
- 3GPP TS 24.008: GPRS Timer encodings

Use the editions pinned by the relevant focused audits for external specifications. This design does not treat unpinned references as protocol evidence.
