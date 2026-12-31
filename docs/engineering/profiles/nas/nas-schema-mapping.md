# Existing NAS Schema Mapping Plan

[Current obligations](../../verification/traceability/TRACEABILITY.md#assurance-map) · A4-NAS-003 · A4-NAS-004 · A4-NAS-005 · A4-NAS-008 · A4-NAS-009 · A4-NAS-010

[Grammar, lowering and proof design](../../architecture/grammar-coverage.md)

**Status.** [Final scope for #7](#phase3-exit) reviewed. Full protocol conformance remains separate.  
**Local baseline:** `tests/fixtures/upstream/NAS/`, copied from source commit 73b5a7cba27c92217933cec87d414cf408812888  
**Purpose:** validate the generic Codec design against the existing NAS Schema while minimizing source changes.

[Framing and conversion](nas-framing.md) · [Verification inventory](inventory/README.md)

## 1. Background and scope

Jiesheng Codec does not need a new NAS Schema. A full 5GS NAS Protobuf Schema is vendored locally under `tests/fixtures/upstream/NAS/`.

This document defines how to use that Schema during generic design. It does not redefine NAS protocol semantics. It does not claim that the current Codec runtime supports the Schema.

The pinned baseline is:
- Schema version 2.4.0;
- custom-options contract contracts/nascodec/v1/nas_options.proto;
- registry v8 with 833 rules;
- 58 messages (37 5GMM, one security-protected wrapper, 20 5GSM);
- 177 structurally complete IE definitions;
- 669 message-content rows and 427 IE occurrences;
- DescriptorSet SHA-256 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca.

The package reports structural verification PASS=10017, FAIL=0, SKIP=73, PARTIAL=0. This is Schema evidence only. The package also records three INCOMPLETE rules and 258 SEMANTIC_ONLY conditions. The latter are higher-level protocol-applicability metadata, not caller inputs or wire-layout prerequisites of the base structural Codec; see [the Registry v8 audit](semantic-only-condition-audit.md). No full NAS binary Decode/Encode runtime exists, and rights_status=review-required.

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
| PLACEMENT | C2 + C3 / masks | Are anchors, segment order, shared-octet behavior, and exact boundaries expressible? |
| LENGTH_WIDTH | Primitive / Length | Can width selection and discriminator-dependent cases be represented as typed parameters? |
| ALTERNATE_IEI | Choice / Dispatch | Can primary and alternate wire selectors be represented without an IEI-specific core branch? |
| COUNT | Count / Repeat | Can count source, case selection, and list association be expressed generically? |
| LENGTH_DERIVATION | Length / BoundedRegion | Can measured region, origin, inclusion rules, and case-dependent derivation be represented? |
| CONSISTENCY | Value constraints / cross-field relations | Is this a generic relation contract, a Load constraint, or a Decode/Encode validation rule? |
| DELEGATED_STRUCTURE | Delegate / OpaqueBytes / BoundedRegion | Is the handoff boundary exact, and can bytes be preserved without claiming inner semantics? |

The table is a mapping agenda. The “Generic design area” column names both CoreSyntax constructors and semantic subfeatures. Length, Count, Condition, and Scope are not additional top-level C1–C11 constructors; their representation is governed by [semantic-contracts.md](../../language/semantic-contracts.md). The table is not evidence that these constructs are already supported by Jiesheng.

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

The current package records three INCOMPLETE rules across the full registry and 258 SEMANTIC_ONLY protocol-applicability conditions. These are typed higher-layer metadata, not 258 caller-supplied Context values. Their exact scope and non-use by wire layout are audited in [semantic-only-condition-audit.md](semantic-only-condition-audit.md). The three INCOMPLETE rule IDs and affected message/field paths are mapped separately in [incomplete-rule-impact-audit.md](incomplete-rule-impact-audit.md). Aggregate counts must not be used to infer whole-message support.

## 4.1 NAS-first audit — first evidence pass

**Disposition: PARTIAL INVENTORY / NOT A COMPLETE FIELD-BY-FIELD AUDIT.** This pass reads the pinned local NAS option contract, embedded Registry v8, existing framing inventory, and the mapping plan above. It establishes what the source model already declares and where the generic design must provide semantics. It does not establish that a runtime executes these rules correctly.

### 4.1.1 Reproduced source counts

The Registry v8 embedded in `tests/fixtures/upstream/NAS/schema/nas_rules.proto` contains 833 rule records. Counting the structured `kind` values in that pinned file gives:

| Rule kind | Count | Generic semantic candidate | First-pass disposition |
|---|---:|---|---|
| CONDITIONAL | 380 | Presence + Condition + typed fact/dependency lookup | 122 are wire-executable; 258 are SEMANTIC_ONLY metadata retained but not evaluated by the base structural Codec |
| ELEMENT_LAYOUT | 205 | Sequence + bounded regions + Choice + Repeat + Delegate | Normalize candidate; each step sequence and termination mode needs an explicit plan contract |
| DELEGATED_STRUCTURE | 115 | Bounded Delegate / OpaqueBytes | 113 are marked DELEGATED with boundary_known=true; two are INCOMPLETE with boundary_known=false. Do not equate a known boundary with validated inner contents |
| LENGTH_DERIVATION | 82 | Length + measured region + origin/inclusion policy | Normalize candidate; length origin, included bytes, units, width and parent bound must be explicit |
| COUNT | 28 | Count + Repeat | Normalize candidate; count source and list association must be explicit |
| PLACEMENT | 10 | C1–C4, C6 | Check each actual ownership partition under #7 |
| ALTERNATE_IEI | 8 | Dispatch alias / selector normalization | Normalize candidate; applies to receive selection and must define Encode's primary selector |
| LENGTH_WIDTH | 3 | Length-width selection | Normalize candidate; selector, direction, default and missing-case behavior must be explicit |
| CONSISTENCY | 2 | Cross-field relation / value constraint | Unresolved ownership between Load, Encode, Decode and higher-level semantic validation |

The counts above are source-registry counts, not unique generic constructors and not supported-runtime counts. The registry has 833 entries; the kind counts sum to 833. The three exact INCOMPLETE rule IDs are:

- `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`
- `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`
- `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`

Their exact message/field paths and conditional impact are now mapped in [the INCOMPLETE rule impact audit](incomplete-rule-impact-audit.md). None is a blanket failure for an entire NAS message.

The pinned registry contains 258 SEMANTIC_ONLY condition rules. Each has one binding and at least one external context flag. They describe higher-level protocol applicability, not wire framing. The base structural Codec preserves their typed metadata and does not evaluate them. The exact counts, scope/relation distribution, context-key inventory and wire-layout cross-check are recorded in [semantic-only-condition-audit.md](semantic-only-condition-audit.md) and its CSV extract.

### 4.1.2 Wire framing is already richer than BER TLV

The inventory covers nine observed frame shapes across 669 rows. It includes a tenth shape, T, with no occurrence.

| NAS frame shape | Rows | Essential wire behavior | Abstract semantic candidate |
|---|---:|---|---|
| T | 0 in current row inventory | Identifier-only occurrence | Dispatch/presence; no value payload |
| V-1 | 102 | Two fields share one octet; bit ownership selects a nibble | Sequence of bit fields / shared masks |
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
| Optional IE | O | Dispatch by tag. Absence consumes zero bytes. | Retain sender conditions separately. |
| Conditional IE | C | Recognize the actual tag and check the scope of static conditions separately. | Preserve condition direction and provenance. |
| Repeated IE/list | SequenceOf-like repetition, not necessarily ASN.1 SEQUENCE OF semantics | Count-, marker-, or parent-end termination; enforce progress and preserve order | Candidate mapping; each termination mode requires separate contract |
| V / TV / shared half-octet | BitString / fixed-width scalar | Absolute bit coordinates, MSB convention, shared-octet ownership | Check each actual use under #7 |
| TLV / TLV-E / LV / LV-E | Length-delimited field | Prefix width, big-endian interpretation, measured contents, parent containment | Framing examples exist; generic Length/BoundedRegion contract remains proposed |
| Alternate IEI | Selector alias / dispatch normalization | Accept declared alternate selector on Decode; emit prescribed primary selector on Encode | 8 registry rules; exact message-scoped alias behavior required |
| Placement segments/trailers | Layout metadata, not an ASN.1 type constructor | Anchor resolution, segment order, ownership, holes, overlap and exact end | 10 rules, apply RC1 §4.8 per use in #7 |
| Delegated payload | OpaqueBytes or bounded Delegate | Exact handoff region, retention, and whether the delegate must consume all bytes | 113 source-declared boundary-known rules; two incomplete rules; no claim of inner semantic validation |
| Unknown optional IE | Unknown extension/opaque field, if protocol contract permits | Preserve bytes, order and identity/selector as required; otherwise reject explicitly | Must be traced per message/profile; not inferable from a generic Unknown field |
| Security-protected NAS envelope | Envelope + bounded opaque payload | Separate outer header/sequence number/security fields from payload boundary | Existing source metadata; protected-payload interpretation is a separate layer |

“Choice-like” is a relationship at the abstract value level. It does not mean that NAS uses ASN.1 CHOICE tagging. A NAS discriminator may be a wire octet, a sibling field, an ancestor field, or an embedded IEI. Those are different wire plans for the same broad selected-alternative semantics.

#### Message table Presence and observed occurrence

[TS 24.007 V19.3.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.03.00_60/ts_124007v190300p.pdf#page=117) defines M, C and O. [TS 24.501 V19.6.2 §8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=780) uses these classes. Preserve the table entry under [NAS framing](nas-framing.md). Declare it once per occurrence. Shorthand must recover the class uniquely.

- **M · Mandatory**. The sender includes the IE. The receiver diagnoses a missing mandatory IE on detecting absence.
- **C · Conditional**. Record sender conditions and the receiver's message-local static conditions separately. These can establish missing or unexpected occurrences. Source both static conditions independently. They need not be complements.
- **O · Optional**. A procedure can still require the sender to include the IE. Presence or absence alone cannot trigger those presence errors. An encountered IE still needs its declared framing.

Separate protocol diagnosis from subsequent procedure actions. Keep source relations such as `NECESSARY_ONLY` without adding another set of Presence labels. See [condition relations §6.1](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.md).

#### Pinned snapshot cross-check

Select fields with `wire_role` from the 58 top-level messages in [5GMM](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto) and [5GSM](../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto). Exclude decoder-only evidence and helper types. Group by `presence`. Join each field's `condition_rule_id` to [Registry v8](../../../../tests/fixtures/upstream/NAS/schema/nas_rules.proto) by ID for `readiness`. Count occurrences. Other rules may apply even without a direct reference.

| Presence | No direct reference | EXECUTABLE | SEMANTIC_ONLY | Total |
|---|---:|---:|---:|---:|
| M | 304 | 0 | 0 | 304 |
| C | 0 | 3 | 0 | 3 |
| O | 77 | 27 | 258 | 362 |
| Total | 381 | 30 | 258 | 669 |

All 362 O and 3 C occurrences use Protobuf `optional` and `NAS_WIRE_ROLE_OPTIONAL_IE`. Classifying every condition reference as C would misclassify 285 O occurrences. These counts cover source declarations. Clause verification remains open for the full inventory.

| Clause and case | Decision to preserve | Counterexample or open question |
|---|---|---|
| §8.2.1 Table 8.2.1.1.1, ABBA and RAND | ABBA is M with LV framing. RAND is O with TV identifier `0x21` and a 16-octet value. The 5G AKA condition in §8.2.1.2 is procedure metadata. | Absence of RAND needs no authentication state. A truncated RAND still needs boundary checks even if the receiver later treats it as absent. |
| §§8.2.10.2, 8.2.11.2 and 8.2.30.5, PDU session ID | UL NAS TRANSPORT, DL NAS TRANSPORT and CONTROL PLANE SERVICE REQUEST all use C with TV identifier `0x12`. N1 SM or CIoT triggers the first two. CIoT triggers the third. | All three bindings use `BOTH` and `BICONDITIONAL`. The cited sender clauses support the forward requirement only. The reverse prohibition and receiver diagnosis need independent evidence. Mark them Unresolved. |
| §9.11.4.13 Table 9.11.4.13.1, QoS Rule tail | This is layout inside an IE. Bound the rule by its length. Finish the filters by operation and count. Creation requires Precedence and QFI. Deletion forbids both. | Operation 6 and deletion both have zero filters. Count alone cannot decide the tail. Equivalence for modification remains open. Never read into the next rule. |

This pass checks the mapping only. Preserve the snapshot and unresolved items.

#### Candidate field syntax for M, C and O

Use three [custom field options](https://protobuf.dev/programming-guides/proto2/#customoptions) with one shared value type. The option name records the source Presence column. The value records framing and an optional rule reference. Protobuf `optional` still describes the object. The [option grammar](https://protobuf.dev/reference/protobuf/proto3-spec/) requires assignment. A short form such as `[(nas.O).tv = 0x21]` works. For RAND, keep the reference as shown below.

This isolated example covers five formats. The empty IE types, field numbers and extension numbers are local to the experiment. No IDs are reserved. Set `PROTO_INCLUDE` to the directory containing `google/protobuf/descriptor.proto`.

`opts.proto`

```protobuf
syntax = "proto3";
package nas;
import "google/protobuf/descriptor.proto";
message Format {
  optional bool v = 1;
  optional bool lv = 2;
  optional uint32 tv = 3;
  optional uint32 tlv = 4;
  optional uint32 tlv_e = 5;
  string condition_ref = 6;
}
extend google.protobuf.FieldOptions {
  Format M = 58001;
  Format C = 58002;
  Format O = 58003;
}
```

`demo.proto`

```protobuf
syntax = "proto3";
package demo;
import "opts.proto";
message Abba {}
message Rand {}
message PduSessionIdentity2 {}
message AuthenticationRequest {
  Abba abba = 3 [(nas.M).lv = true];
  optional Rand rand = 4 [(nas.O) = {
    tv: 0x21
    condition_ref: "R-AUTHREQ-AUTHENTICATION-PARAMETER-RAND"
  }];
}
message UlNasTransport {
  optional PduSessionIdentity2 pdu_session_id = 11 [(nas.C) = {
    tv: 0x12
    condition_ref: "R-ULNASTRANSPORT-PDU-SESSION-ID"
  }];
}
```

```sh
protoc -I. -I"$PROTO_INCLUDE" --include_imports --descriptor_set_out=full.pb --python_out=. opts.proto demo.proto
protoc -I. -I"$PROTO_INCLUDE" --decode=google.protobuf.FileDescriptorSet opts.proto < full.pb
```

With `libprotoc 37.0`, the decoded Descriptor retains M/LV, O/TV (33), C/TV (18) and both references. Bare `[(nas.M)]` fails. The compiler accepts M and O together. In a separate experiment with a `oneof` inside `Format`, split assignments to `(nas.O).tv` and `(nas.O).tlv` left only the latter in the Descriptor. Independent `optional` members preserve both for rejection.

Apply [NAS framing](nas-framing.md) to each classified IE. Require one of M/C/O and one format. V and LV require true. Test tag presence separately from its allowed range. C needs a resolvable condition reference. O may retain one. Resolving the reference does not grant permission to execute it.

An isolated Descriptor check matched 13 expected outcomes. 6 shapes passed, including an explicit zero tag for presence testing only. 7 failed the check — missing class, mixed classes, empty format, false flag, two formats in one literal, two split formats and C without a reference. This checked reference shape only. Registry resolution, IE validity and production Load remain untested.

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
| NAS-GAP-03 | Wire-executable conditions vs SEMANTIC_ONLY applicability metadata | Define Load validation and lossless retention; never require caller Context for the base Codec; keep higher-level procedure validation separate |
| NAS-GAP-04 | Multiple length forms and origins | Define measured region, prefix inclusion, origin, unit, width selection, checked arithmetic and parent containment |
| NAS-GAP-05 | Repetition with count/marker/end | Define termination mode, progress, empty-element policy, count agreement and tail handling |
| NAS-GAP-06 | Placement and trailers | Verify each actual use against the RC1 ordered layout contract |
| NAS-GAP-07 | Unknown/alternate IE handling | Define per-profile receive acceptance, preservation, ordering and Encode selector policy |
| NAS-GAP-08 | Delegated payloads | Define exact handoff boundary, retention, delegate contract and full-consumption/remainder policy |
| NAS-GAP-09 | Consistency rules | Decide which relations are static Load checks, structural Encode/Decode checks, or higher-layer protocol validation |
| NAS-GAP-10 | Incomplete rules | Fail closed for affected message/field; no guessed layout and no claim of full-profile support |

#### NAS-GAP-05 and NAS-GAP-06 — termination and trailer order

Flatten nested steps in declaration order within each [Registry v8](../../../../tests/fixtures/upstream/NAS/schema/nas_rules.proto) layout. Count a referenced layout only in its own definition. The 205 layouts have 905 steps across seven of nine declared kinds. See [the step inventory](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.md). Of 80 repetitions, 53 use `CONTAINER_END`, 26 use `ELEMENT_COUNT` and 1 uses `NEXT_MARKER`.

- Only `ExtendedCagInformationListEntry.cag_ids` has a container-end repeat followed by further non-END steps in the same flattened layout. When `lci=1` and `caili=1`, use `length_of_cag_id_list` to bound the first list. Using the entire entry would consume the next length and list. Test zero as a negative case when this length is present.
- In `R-EPCO-CONTAINER-LAYOUT`, inspect two octets at an item boundary against eight markers. On a match such as `0x0023`, stop before the marker. Let `additional_parameters` consume it once. Test one remaining octet without reading across the parent limit.

All ten placements use `TRAILER_AFTER_BLOCK`. Resolve each anchor within its owner (eight fields and two oneofs). In segment order, compare targets with field references back to the same placement. All 24 segments and 27 target fields agree. For each matching layout, compare the ordered target list to the suffix of its field steps.

| Owner | Anchor | Segments | Fields | Layout with matching suffix |
|---|---|---:|---:|---|
| `QosRule` | `packet_filter_list` | 2 | 3 | `R-QOSRULE-LAYOUT` |
| `CipheringDataSet` | `c0` | 8 | 10 | `R-5GMM-CIPHERING-DATA-SET-LAYOUT` |
| `LadnInformationEntry` | `dnn_value` | 2 | 2 | `R-5GMM-LADN-INFORMATION-ENTRY-LAYOUT` |
| `NssrgValuesForSnssai` | `snssai` | 1 | 1 | `R-5GMM-NSSRG-VALUES-FOR-SNSSAI-ELEMENT` |
| `ExtendedCagInformationListEntry` | `cag_ids` | 2 | 2 | `R-5GMM-EXT-CAG-ENTRY-ELEMENT` |
| `NsagEntry` | `snssai_list` | 2 | 2 | `R-5GMM-NSAG-ENTRY-ELEMENT` |
| `ExtendedLadnEntry` | `dnn_value` | 4 | 4 | `R-5GMM-EXT-LADN-ENTRY-ELEMENT` |
| `OnDemandNssaiInformation` | `on_demand_snssai` | 1 | 1 | `R-ON-DEMAND-NSSAI-INFORMATION-LAYOUT` |
| `PduAddress` | `pdu_address_information` | 1 | 1 | — |
| `ProtocolDescriptionEntry` | `rtp_header_extension_information` | 1 | 1 | `R-PROTOCOL-DESCRIPTION-ENTRY-LAYOUT` |

Nine owners match in order (23 segments, 26 fields). This is a structural check. Keep one cursor owner. Before removing any placement, compare active paths, boundaries, masks, gaps, overlap, final cursor and failure behavior.

#### PduAddress — a missing constraint and a missing width

**Proposed.** The two [5GSM occurrences](../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto) are both O, TLV, IEI `0x29`. The following checks apply only after selecting this IE. The [type definition](../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto) provides the variant widths. TS 24.501 V19.6.2 tables 8.3.1.1.1, 8.3.2.1.1 and 9.11.4.10.1 provide the occurrence and direction constraints.

Use octets and a zero-based offset from the first **value** octet. Exclude the tag and length. Let `T` be bits 3–1, `S` bit 4 and `W` the selected variant width. Bits 8–5 are spare. Write zero there. The optional address starts at `1 + W`. The known fields occupy `1 + W + 16 × S` octets. A complete TLV adds two octets.

| T | Variant in wire order | W | Request, S=0 | Accept, S=0 | Accept, S=1 |
|---|---|---:|---:|---:|---:|
| 1 | IPv4 | 4 | — | 5 | 21 |
| 2 | IPv6 interface identifier | 8 | 9 | 9 | 25 |
| 3 | IPv6 interface identifier then IPv4 | 12 | — | 13 | 29 |

The Request occurrence `suggested_interface_identifier` has a nine-octet value. The UE-to-network direction requires `S=0`. The Accept occurrence `pdu_address` has a value range of 5–29. Cells show candidate structural sizes only. Procedure applicability, external state, reserved selectors and the handling of extra received octets are outside this matrix.

**Counterexample.** In a Request, compare `29 09 02 01 02 03 04 05 06 07 08` with the same bytes after changing `02` at TLV offset 2 to `0A`. The second variant asserts S but omits the address. The v8 rule `R-PDU-ADDRESS-SMF-LINK-LOCAL-PRESENCE` tests `present ⇔ (S=1 AND direction≠uplink)`. Both sides are false in the second case. This binding alone misses the prohibited flag.

Keep three decisions distinct in the candidate source contract.

1. Constrain the flag independently. Require `uplink ⇒ S=0` even when the address is absent. Direction comes from the enclosing message. An unknown direction cannot establish downlink.
2. On permitted paths the flag selects the tail. Give `smf_ipv6_link_local_address` a typed width of 16 octets. Its current field and placement provide no such width. Use the selected variant end, never the end of the parent minus 16.
3. Encode checks flag, selected variant, width and occurrence before emission. Decode bounds every read by the TLV. Do not borrow from the following IE. Keep a prohibited flag distinct from truncation. The receiver's subsequent procedure remains a separate question.

**Isolated check.** Enumerate two occurrences, eight T values, two S values, absent or present tail and declared value lengths 0–31. Of 2,048 combinations, set aside 1,280 reserved-selector cases. For the remaining 768, assume a present tail is 16 octets and require exact fit. Compare the matrix with the two occurrence ranges, the three typed widths and the v8 binding. There are seven matching positive shapes and one extra match in v8 under these assumptions. Adding the independent flag constraint removes that difference. The check covers the expression only. Decoder behavior remains untested.

#### Remaining nine placements — evidence by owner

**Proposed.** Apply [ordered segments](../../language/semantic-contracts.md#placement-invariant) to the preceding order inventory. The two LADN cases below have an initial static comparison of outer offsets. Preserve source placement records for traceability. No case authorizes automatic removal.

| Owner and TS 24.501 clause | Evidence and remaining decision |
|---|---|
| `LadnInformationEntry` §9.11.3.30 | Two one-octet length prefixes. After the DNN, read the TAI length and exactly its value. |
| `ExtendedLadnEntry` §9.11.3.96 | Insert one length and S-NSSAI before the TAI length. Figure 9.11.3.96.2 places the TAI block at n+1. The table heading repeats m+1, overlapping S-NSSAI. Follow the figure per the [P07 ruling](#p07-exit). |
| `NssrgValuesForSnssai` §9.11.3.82 | Each value is eight bits. End at the local block limit. The UE retains at most 16 values. With 17, skipping the last value must still advance to the block end. |
| `OnDemandNssaiInformation` §9.11.3.108 | Subtract the complete embedded S-NSSAI including its length. A remainder of 0 omits the timer. A remainder of 3 fits the fixed delegated timer. Other sizes cannot select an exact known layout. Load must establish the selection rule. Decode checks the actual remainder. |
| `ProtocolDescriptionEntry` §9.11.4.39 | Length 1 carries only the rule identifier. Otherwise PILPI selects the payload list. If present, its length starts at entry offset 4 with HEIPI clear or 6 with HEIPI set, including the two-octet entry prefix. An absent extension consumes nothing. |
| `ExtendedCagInformationListEntry` §9.11.3.86 | With LCI and CAILI set, the first list has its own length. The snapshot requires at least 4 octets there. For a four-octet first list the second length starts at offset 12 including the two-octet entry prefix. Ignore superfluous end octets as specified. Never reinterpret them as another entry. |
| `CipheringDataSet` §9.11.3.18C | Each shared pair covers `0xF0` and `0x0F`. The delegated start time has width 5. Zero TAI length omits the list. Check the key extent before C0 independently of the tail. |
| `NsagEntry` §9.11.3.87 | Priority takes one octet. The range 0–255 alone does not declare its width. Bind that width and bound the optional length-prefixed TAI block by the NSAG end. |
| `QosRule` §9.11.4.13 | The masks `0x40` and `0x3F` leave `0x80` spare. Bit 7 is also spare on downlink. Bind one octet for precedence and resolve the modification cases below. |

**Offset checks.** Start each LADN at buffer offset 3. Let d, s and t be the DNN, S-NSSAI and TAI value lengths. Walk the Registry length steps and compare every trailer start and end against the segment order. The entry sizes are `2+d+t` and `3+d+s+t`. Vary d over 1–100, t over 7–112 and s over {1, 2, 4, 5, 8}. All 10,600 and 53,000 respective shapes matched. A limit one octet short failed in each case. A limit one octet longer left one unconsumed octet. This last check concerns a single assigned span. A parent can contain further entries. Child content validity and production execution were outside the check.

**QoS check.** For each operation 1–6, enumerate the four combinations of precedence and QFI-octet presence. The two source rule groups with biconditional bindings admit 6 of 24. Applying only the create, delete and ordering requirements in table 9.11.4.13.1 and Note 1 admits 14. The eight differences are operations 3–6 with neither octet or precedence only. Keep them unresolved pending review of additional procedure constraints. Tail order cannot decide mandatory presence.

#### Step 7 decision — can the source omit Placement?

**Position evidence for ten cases.** Contiguous segments follow the block and admit [ordered composition](../../language/semantic-contracts.md#six-layout). Shared bits use C1, C2 and C4. C7 is historical. No snapshot deletion or proven migration follows.

Take the cursor immediately after the selected block as the first segment start. A skipped block returns its incoming cursor. Each active segment advances it by its checked width exactly once. Fields sharing one octet divide its bits and advance together. A missing segment has no field binding. A present zero-length segment can still have one. These rules give the same successive starts as an ordered list of adjacent segments by induction. The argument requires identical guards, widths, masks, limits and tail policy. It fails for an unaccounted gap, a nonlocal target or a second writer.

| Group | Cases in [the matrix](placement-vectors.json) | Decision on position and remaining work |
|---|---|---|
| `layout` | P03 LADN, P04 NSSRG, P07 Extended LADN, P10 protocol description | Existing length steps, the local block end or flags determine the cursor. See the [P07 ruling](#p07-exit). For P10 use the flags end when the extension is absent. |
| `bound` | P05 Extended CAG, P08 on-demand NSSAI | P05 binds the first repetition to its measured list when LCI is set. Otherwise CAILI must be clear and the entry supplies the limit. P08 requires the declared 0/3 remainder choice after the complete child. Neither predicate may be guessed from an optional field. |
| `width` | P01 QoS, P02 ciphering data, P06 NSAG, P09 PDU address | Supply or independently derive a checked octet width for precedence, key, priority and SMF address respectively (1, 16, 1, 16). P02 can use the fixed origin of octet 19 only after proving the preceding two octets and key fill the prefix without gaps. Resolve the other conditions below. |

- **P01.** The filter wrappers terminate at a container end. With a trailer, using the whole rule as that container can consume the tail. Bind the operation and count to the selected child. For full filters consume exactly the counted length-delimited items. For identifiers consume one octet per item. Operations 2 and 6 consume zero filter octets. Check each read against the rule limit. Preserve the unresolved modification policy separately.
- **P06.** After priority, a zero remainder omits the list. For a present list, require its length octet within the NSAG and check the 7–112 value range. In the exact known shape, the remainder must equal one plus that value. A nonzero remainder alone cannot establish presence.
- **P09.** Use the three typed Choice widths and the separate uplink constraint above. Never let a failed flag check change the location of the next IE.

**Load and execution.** Retain the original rule and field IDs as provenance. Load must reject an ambiguous plan before activation. Only one plan may own each bit and advance the cursor. Apply the direction-specific spare policy, including the remaining QFI bit. On Encode, measure selected children from the object, verify supplied counts and lengths, and check direction and masks before committing output. On Decode, validate each prefix and local limit before advancing. Bound iteration by count or positive progress within the region. A failure must not publish a partial value. A receiver rule for extra octets needs an explicit bounded remainder policy. It cannot be inferred from the test harness's exact slice.

**Evidence.** Recompiled the eight pinned NAS sources with `libprotoc 37.0`, including imports. Read the DescriptorSet with the matching custom options. Resolve each placement, anchor member, segment, field number and reverse reference. The [matrix](placement-vectors.json) records the 10 owners, 24 segments and 27 fields. `candidate` lists principal constructors. Formulas are explanatory only. `source_status` concerns the enclosing source mapping, including P09's flag gap. `Normalize` is a proposal subject to `requires`.

The isolated cursor model reads the hex inputs directly. Its expectations are relative to the owner start, using the value only for P09. `anchor_end` is exclusive. In `segment_octets`, null means absent and 0 means present with zero width. Negative reasons are test labels. They do not define public errors.

| Check | Result |
|---|---|
| 32 positive inputs at offsets 0 and 3 | 64 matched the anchor, every segment width and exact end. All 24 segments were nonempty in at least one case. |
| 20 negative inputs at both offsets | 40 rejected for the expected reason. |
| Every proper prefix of each positive input at both offsets | 768 rejected. Guarded reads stayed inside the supplied slice even with bytes beyond it. |
| One extra octet assigned to the exact owner slice for P01, P04, P05, P06, P08 and P10 | 42 outer length mismatches. This mutation does not change the declared length. |
| All 256 byte patterns for three shared segments | 768 mask checks matched, including unassigned bits. No inference about valid send values. |

These are synthetic boundary checks. They do not exercise production Encode or Decode, validate all child contents, or establish full equivalence of error and resource behavior. Step 8 must carry forward every unresolved item by rule ID.

### 4.1.6 Audit boundary and next work unit

Section 4.1.7 links every rule to a structural origin and checks all message tables. The following work remains open.

1. The three INCOMPLETE rules have been mapped to exact affected message/field paths and conditional scope. The SOR shape rule also has a deterministic TS 23.032 V19.0.0 length mapping identified; upstream Registry integration and tests remain pending. See [incomplete-rule-impact-audit.md](incomplete-rule-impact-audit.md).
2. The 258 SEMANTIC_ONLY rules have now been enumerated and their base-Codec boundary audited. Their protocol-procedure semantics may be analyzed by a future higher-level conformance project; this is not a blocker for stateless wire Decode/Encode.
3. A first-pass inventory now covers all 115 DELEGATED_STRUCTURE rules and their 123 field references. Independently verify the exact byte boundary, preservation behavior and delegate owner for the 113 source-declared DELEGATED rules; the two INCOMPLETE cases are tracked separately. See [delegated-structure-inventory.md](delegated-structure-inventory.md).
4. Layout step and termination counts were reproduced. Verify active bounds, marker lookahead and progress on each path.
5. The ten placements have per-owner evidence above. Review the SI6LLA and QoS differences. Check complete branch coverage, nested limits and failure behavior before eliminating any placement.
6. Review the nine caption differences, four capacity conflicts and conditional exceptions from the 669-row join.
7. For every mapped construct, specify independent Encode and Decode obligations and positive/negative/boundary witnesses.

**NAS-first gate:** do not begin PFCP or GTP detailed mapping until this NAS mapping/gap audit has been completed and independently reviewed. Do not begin Rust production implementation. Step 8 maps the 833 rules and 669 occurrences. It includes item 3 above, with 78 references without a local bit width and 45 explicit field widths. The three INCOMPLETE paths are now impact-mapped; their source Registry statuses remain unchanged pending upstream corrections.


### 4.1.7 Step 8 — structural mapping of the complete snapshot

**Proposed.** This pass checks identity, structural reachability and outer framing. It does not establish that every branch is feasible or every rule is correct. The inputs are the pinned Schema 2.4.0 and Registry v8 from §1. Compile all eight files with `libprotoc 37.0`, include roots `tests/fixtures/upstream/NAS/schema` and `tests/fixtures/upstream/NAS`, the standard includes and `--include_imports`. Decode the FileDescriptorSet with its own options. Do not mix in NEWNAS. The three linked extracts form one evidence set.

| Extract | Key and interpretation |
|---|---|
| [833 rules](schema-rules-v8.csv) | `rule_id` in `nascodec.v1.nas_file.rules`. Owners and outgoing rule references are separate. Constructor candidates follow [R1–R9](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.md). |
| [669 occurrences](schema-fields-v8.csv) | `field_path` in `ca.protocol.nas.v1` and sibling field number. Encoding order, field identity, primary IEI and aliases are separate. See [framing checks](nas-framing.md). |
| [2,148 origin/rule pairs](schema-paths-v8.csv) | One structural witness per origin and rule. `[]` marks repetition. `@R-…` records a dependency through a registry rule. Lists in the other extracts use a vertical bar. |

Start from each top-level field with a wire role. Follow its options, typed children, type options and referenced rules. Visit a child type once per origin. Traverse alternatives without asserting their guards. Exclude conflict citations from activation edges. Also start from IE types with no typed parent. These paths do not imply top-level dispatch support.

- 377 message fields lead to 795 unique rules through 2,105 pairs. The other 292 fields still have outer framing. Of 43 additional pairs from standalone IEs, five reach rules already seen. The remaining 38 rules occur only under `EcsAddress` (24), `UeParametersUpdateTransparentContainer` (13) and `TimeDuration` (1).
- 1,009 typed option references and 300 registry references resolve. The latter give 291 distinct directed pairs. Fourteen layout rules have only incoming registry references. Fourteen citations in conflict metadata are counted separately. Of 497 option references named `condition_rule_id`, 489 match condition bindings by message and field. Eight nested in alternate IEIs resolve to alias rules.
- The 905 steps include 606 ordinary field targets and 30 real oneof targets (29 variant selections and one discriminator). All 24 length-source field names resolve. All 306 field operands in binding expressions resolve by explicit or binding-local owner. This does not establish availability at the time of use.
- The three incomplete rules can be reached from six distinct message fields. Keep the guard on the affected branch only. See [the path audit](incomplete-rule-impact-audit.md).

**Handling and correctness are independent.** The source readiness stays unchanged. The 258 Direct candidates preserve procedure metadata without running it. The 456 Normalize candidates depend on typed bindings and boundaries. The 114 Delegate candidates include 113 structures and one layout. The three Unsupported entries represent incomplete paths. Retain the original two Generic gap entries with their [RC1 rulings](#p07-exit). Neither calls for a new protocol-specific instruction.

`Defective` is a proposed finding on a specific source relation. It marks the eight [TV boundary conflicts](delegated-structure-inventory.md) and the P09 uplink predicate. The other 824 remain `Unresolved` for full correctness. Blank review tags are not approval. In particular, a rule containing a wire predicate needs evidence for that use. Finish the 28 nested delegation traces and the standalone boundary, then check independent Encode, Decode and failure witnesses per rule. No source migration or design freeze follows from these counts.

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

<a id="pb-value-review"></a>
### 6.1 Can generated classes carry X directly? · Review draft, 2026-12-30

**Proposed for review.** Evaluate one business `.proto` for both Python generated classes and the structure of typed values X on the [pinned #33 snapshot][pb-base]. Start with the closed input interface. Callers supply independent choices and content. Encoding rules supply the remaining wire fields. Actual received values must remain observable. No snapshot change, generation of replacement classes or interface migration approval has occurred.

#### What earlier evidence covers

| Existing work | Delta under review |
|---|---|
| [#28 NAS-R07, VB-01–13][pb-vb] distinguished shared readback slots, checked assertions and closed inputs | Removing slots changes generated classes. An interface accepting an incorrect length and returning a specific diagnostic cannot automatically be equated with a closed input. If assertions are promised, preserve the Checked path or reject this rewrite. |
| [Ordered layout M][pb-m] and [receive audits N–R][pb-r] retained business fields and separated structure, receive evidence and procedure decisions | Reuse layout and recovery rules. Rebind rule identity, scope and error paths after removing fields. The public Codec gains no external Context. |
| [Parent limits in T][pb-t] and [the 94 lists and checks in U1][pb-u] covered branches, recovery and generation tools | Retain row numbers and unresolved cases. U1's 14,017 decode and 1,957 same-input encode comparisons and Pyright / Buf results apply only to the tested structures. Recheck changed entry points, fields and stubs. |

#### Can all 367 candidates move together?

Deduplicate by owner type and field number. Of 461 structures with 1,930 declarations, 176 structures contain candidates. The 367 comprise 152 fixed header fields, 46 spare half octets, 10 internal constants, 28 counts, 82 lengths, 17 branch selectors and 32 presence bits. The measure set includes VB's 109 derived markers plus [Non3gppDevice field 2][pb-device]. Read its 6 bits on receive and calculate the identifier size in octets on send. Probe 63 and 64 before packing.

**A static order exists.** Start with retained branches, explicit presence and lists. Connect candidate activation operands and measurement sources. Expand named measurements over the target subtree. For the remaining lengths, follow subsequent encoding order in the element and nested declarations. Keep distinct candidate-to-candidate dependencies. Use the payload branch to select the shared SOR or UPU variant and check the remaining shared bits for consistency. For 177 edges, four rounds remove 322, 29, 13 and 3 nodes with no cycle left. The last lengths cover the QoS Rule, SOR SNPN SI LS and Extended CAG entry.

This graph covers send-side declaration dependencies only. Of 231 executable condition bindings, 108 read candidates, 19 target them and 5 do both. Recheck the union of 122 bindings. Decode must still frame from wire evidence. Never infer the received count from the recovered effective list. Acyclicity does not establish complete guards, unique boundaries or fit within the parent for every reachable value.

#### Evidence needed to distinguish inputs

| Reused case | Distinctions to preserve in generated classes and encoding rules |
|---|---|
| [List 47][pb-list], SOR update with List Type 1 | One parent choice governs header and payload. An optional message distinguishes absence from a present empty list. Hold other bits fixed. Each AP state admits absence or 0–16 entries in the structural projection. Flattening to bare repeated collapses 36 states to 34. With AP = 1, absence emits no length and a present empty list emits zero. This check leaves U1's GAD delegation limitation open. |
| [Lists 71 and 74–78][pb-list], cross-level CHOICE | Retain the parent Session Type even when every device requests suspension. Each present child must agree. For 75–78 derive indicators from nonempty send lists subject to T's shared capacity. These four fall outside the 367. Active zero for 71 remains open. |
| [List 55][pb-list], Extended CAG | With the same ordinary ID, no additional item and both representations permitted, entry contents can occupy 8 or 10 octets. LCI survives the 367 removals. Preserve one representation choice if caller-selectable. A separate discrepancy remains. M's additional-only experiment allows zero ordinary list length. U1 uses the snapshot minimum of 4 with LCI = 1. Resolve scope before comparing implementations. |
| [Branch paths][pb-jr] and [bit ownership][pb-bt] | Screen 889 complete local coordinates for overlaps involving candidates. Of 43 pairs, mutually exclusive readings separate 30 in mobile identity and 1 in SOR. Distinct placement segments account for 12. For all 8 mobile identity variants, active masks in the first octet are disjoint and cover `0xFF`. Actual addresses, consumption and continuation still require proof for dynamic segments. |
| VB-02, 07, 10 and NI-P30 | The delete rule `01 00 01 40` carries an explicit zero count and ends at K = 32 bits. Send measurement cannot repair a malformed received prefix. Editing SOR from one entry to two leaves the original observation at 5 and emits length 10. Re-encoding must not automatically reinstate ignored items. Exact replay requires sufficient original evidence. |

#### Acceptance conditions for a single definition

Under the [semantic contracts][pb-sc], K denotes the consumption endpoint only. R holds required original observations and diagnostics. Caller-requestable representations travel with the input. Apply the [existing division of responsibility][pb-policy] for canonical forms and authorized policies. A new legal message must be constructible without an earlier R.

1. **A0–A4 · Representation.** Fix version, direction, entry and supported domain. Map from independent protocol requirements. Exhibit a PB representation for each required input. Preserve a distinction whenever equal projections would collapse different promised choices, observations or rejections. Check the disposition of every submittable value in reverse. Check all applicable constraints jointly on one declaration. Preserve the full permitted set for authorized implementation choices. Exhibit a collision on removing each retained choice. Claim irreducibility only within the agreed representation.
2. **A5–A6 · Compilation.** Resolve wire items by rule and use site after removing PB slots. Preserve instance indices, widths, offsets, units and diagnostic origin. Reject admission for dangling references or ambiguous branch reads. Require equivalence of the entire relation for the same Profile. Separate protocol corrections.
3. **A7–A8 · Delivery.** Measure and write from one stable input. Compare first failure, charges and atomic publication on failure. Check type, presence, branch, order and path in both directions for the agreed PB and X domains. Then check actual generated classes, stubs, reflection, navigation and installed packages. Assess conditional round trips of received projections separately from exact replay.

**Resume here.** Simulated removal leaves 1,563 declarations including 645 implicit-presence scalars, 109 ordinary message fields, 562 optional fields, 94 repeated fields and 153 oneof members. Of these, 7 scalars appear only via the decoder_only path `PduSessionModificationRequest.unknown_information_elements`. Retain them with R. See the [scalar presence review](#pb-scalar-presence) for the remaining 638. Check empty-class identity for `DeregistrationAcceptUeOriginating`, `DeregistrationAcceptUeTerminated` and `ConfigurationUpdateComplete`. Check unknown tags, payloads and independent boundaries separately. Joint recovery proof, full generation and replay for the new interface remain open.

Reuse VB-P1–P6, BT, LS, JR, ES and NI-P6, NI-P15, NI-P28–31 in the [traceability ledger][pb-trace]. Route in-scope information loss or incorrect disposition to #7 / #10 and authoring-only savings to #34. Retain INCOMPLETE, DELEGATED, SEMANTIC_ONLY and provenance rights limitations. Existing evidence status is unchanged.

[pb-base]: https://github.com/odango-chan/jiesheng-codec/tree/727aa335165579c0a9ac661bba09ca1212dad959/examples/NAS/schema
[pb-vb]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#value-cases
[pb-m]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#es-nas
[pb-r]: https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#q-r-audit
[pb-t]: https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#t-joint
[pb-u]: https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#u1-domain
[pb-device]: ../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto#L3228
[pb-list]: https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/t-u1-lists.csv
[pb-jr]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#jr-nas
[pb-bt]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#bit-nas
[pb-sc]: ../../language/semantic-contracts.md#domain-coverage
[pb-policy]: ../../language/semantic-contracts.md#execution-adequacy
[pb-trace]: ../../verification/traceability/TRACEABILITY.md#chain-audit

<a id="pb-scalar-presence"></a>
### 6.2 Which scalars can callers omit? · Review draft, 2026-12-30

**Proposed policy. Preserve explicit presence for editable scalars.** Establish what callers can express before choosing PB syntax. An implicit default is safe only when omission and an explicit default give the same value, representation choices, output and diagnostics in every permitted context for that direction, entry and parent branch, and the [contract][pb-sc] permits merging them. For a state outside the valid domain, check whether the API promises to detect and reject it. No such merge is approved here. For example, an active mandatory scalar in validated X can be read by value if it has no absent state and the entry has no omission diagnostic. This does not extend to unchecked input for that field. A builder can still set many fields from a complete input.

**Delta.** Reuse the §6.1 projection and the [#28 field ledger][ps-fields]. Select `label=plain`, `group=-`, `callee=0`, `storage_only=0` and exclude hits among the 367 candidates. Owner, tag, name and declared type match for 638/638 across 306 types. Expanding references from 58 messages and 6 standalone entries gives 2,845 and 47 structural positions respectively. Visit a repeated body once. This does not decide reachability. The declarations comprise 209 bool, 192 uint32, 4 uint64, 82 enum fields, 150 bytes and 1 string.

#### Closed send input

Rows count disjoint declarations. Clause numbers refer to [TS 24.501 V19.6.2][ps-ts]. Retain [T][pb-t] and [U1][pb-u] for parent regions and lists. All removals are candidates. Keep [VB][pb-vb] for entries preserving assertions and their rejection behavior.

| Count | Location | Caller input and encoding rules |
|---:|---|---|
| 5 | Four `psi_0` fields and `CagInformationListEntry.spare_bit_2` | Write 0 on NAS transmission. The CAG exception for USIM storage does not extend to NAS. See §9.11.3.13, .42, .44, .57 and .18A note 3. |
| 2 | CPOI and SLAPI | On this version's valid send domain, an included IE or selected parameter arm implies 1. Keep the parent selection even for an empty child. On reception CPOI 0 makes the IE effectively absent. For SLAPI 0 apply the existing [parameter disposition][ps-aa], removing this parameter and retaining valid neighbors. Keep contracted raw observations in R. See §9.11.4.23 and §9.11.2.17. |
| 7 | Four port flags for [lists 75–78][pb-list] and three `CipheringDataSet` lengths | Use nonempty lists in active send branches and check joint capacity. Measure actual c0, E-UTRA and NR payload octets with limits 16, 15 and 15 respectively. Preserve zero octets and payload presence. The three `length_from_field` references fall outside the original 82 LENGTH_DERIVATION rules. Read received prefixes independently. Do not generalize to list 71. |
| 75 | PSI 1–15 in the four bitmaps above and Paging Restriction | Accept the complete set of positions coded 1. Explicitly set all remaining positions in the selected bitmap to false. Handle an empty set, an absent parent and a partial raw PB separately. See §9.11.3.77. |
| 46 | M declarations for 43 dynamic header fields, 1 protected message body and 2 `QosFlowBitRate` fields | Require a value when active. The original [5GMM][ps-mm] and [5GSM][ps-sm] header policy mandates wire emission. An old class cannot recover omitted assignments. Record an interface change if the new entry reports them. |
| 41 | 37 condition reads or CHOICE sources plus the operation code and E bit of each of `QosFlowDescription` and `MappedEpsBearerContext` | [Condition operands][ps-op] read 38 distinct fields, with 12 discriminator sources, 9 overlapping and 4 port flags already separated. Absence cannot select the zero arm. For QoS Flow modification with the same nonempty list, E=0 extends and E=1 replaces. Count cannot determine E. See §9.11.4.12. |
| 12 | Fields 6–14 of `FiveGsmCapability` and three tails ending in `spare_octets` | Check group presence first. Spare contents can be zeroed. Preserve caller-selectable length and avoid padding to capacity. |
| 450 | Remaining 103 bool, 149 integers, 52 enum fields, 145 bytes and 1 string | Conservatively retain explicit presence. Lack of a condition read cannot justify a default. Across the table, 11 integers and 10 bytes fields have a positive local lower bound. Missing and out-of-range errors can differ. Layout, delegation and direction still constrain the others. |

If all first 14 candidates pass the joint review in §6.1, 624 scalars in this delta retain explicit presence, including the 75 positions a builder can populate together. The manual input count and minimality remain separate questions.

#### Three reproducible counterexamples

- **Short form and zero extension.** Both `FiveGsmCapability` sites allow 1–13 value octets. By the figure in §9.11.4.1 and the [existing capacity analysis][ps-cap], fields 6–12 share the second value octet and 13–14 share the third. Of 512 presence patterns, contiguous layout admits three. Both groups are absent, only the first is present, or both are present. Spare tails follow both groups. With implicit scalars alone and no group presence or length, a short form merges with its zero extension. This checks shape only. The SDNAEPC figure/table discrepancy remains open.
- **All-zero bitmap and absence.** Pack and read back each bitmap by the snapshot's octet and bit coordinates. Each has 32,768 sets, giving 163,840 local round trips without collision. The meaning of 1 varies by table. This checks position mapping alone and grants no validity to particular combinations. Build a fresh complete bitmap to avoid stale bits from merge updates.
- **Valid zero and prohibited send zero.** With a valid unit fixed, `QosFlowBitRate.value=0` supplies two value octets. An omitted assignment supplies no value. Unit code 0 has its own send restriction. Likewise a missing lower port limit cannot silently become 0. Preserve both states before range checks.

#### Python and X acceptance delta

Following the [presence rules][ps-pres], pair an empty PB fragment with an explicit default fragment for every actual tag. Explicit tags distinguish all 638 pairs. Simulated implicit read/write collapses all 638. This is a scalar representation check. It does not run Python or assume both states are valid NAS messages.

- **A4.** Check both identities on the agreed PB domain and corresponding X. For `read: PB → X` and `write: X → PB`, require `read(write(x)) = x` and `write(read(p)) ≡ p`. Compare type, presence, value, arm and order. Use a presence bit per such field and compose at the same parent, arm and list index. When both states are admitted, a value-only projection maps absence and the explicit default to the same object and has no inverse. Compare first error and path separately for promised rejections. Raw evidence of ignored items stays in R. Effective X alone cannot promise replay.
- **A5–A6.** Existing proto3 can use `optional`. [Editions][ps-ed] defaults to explicit presence. Check effective features and every intermediary. Distinguish synthetic oneofs from the 35 business oneofs in descriptors. Reject claims of lossless admission on VB-12 style loss. Neither syntax adds presence to bare repeated fields. List 47 still needs a wrapper.
- **A7–A8.** In [Python][ps-py], check parents, `WhichOneof` and `HasField` before reading. Assign explicit zeros, use a fresh object or `ClearField` for absence, and use `SetInParent` for empty children where needed. Retest generated classes and stubs, `FiveGsRegistrationType.for`, serialization hops, clearing and re-encoding edits. Reuse NI-P6, NI-P15 and VB-P1–P6. New classes and packages remain untested. Migration to Editions remains undecided.

<a id="editions-presence"></a>
#### Carrier decision for review · #53 / #54

**Scope.** Keep the §6.1 projection and §6.2 counts on their original inputs. The [first candidate](https://github.com/odango-chan/jiesheng-codec/commit/958c227508b334f03b7b58dea9462158871d76f1) reconstructed the 638 from the old ledger and exclusions. The old study supplied aggregate constraints but no signed list of 638 identities. The [revised example](https://github.com/odango-chan/jiesheng-codec/commit/e2153602e0e2dd4cf8719f2bc1ece404519eb386) changes only the additional observations described below. Its source comments reflect the selected notation. This experiment leaves the Language freeze, #7 scope, field numbers and NAS wire obligations intact.

| Carrier | Field interpretation | Expected observations on the new 691 pairs |
|---|---|---|
| A · original proto3 | Keep historical optional and real cases | 0 distinguishable |
| B · equivalent Edition 2023 | Inherit implicit, override originally explicit singular scalars | 0 distinguishable |
| C · native Edition 2023 | Inherit explicit, override only reviewed implicit slots | 691 distinguishable |

C retains the original 638 pairs (306 types, 2,845 + 47 positions) and adds the [53 held positions](https://github.com/odango-chan/jiesheng-codec/blob/e2153602e0e2dd4cf8719f2bc1ece404519eb386/experiments/poc/editions-53/exceptions.csv) from the projection candidates. The union covers 323 types and 3,024 + 50 structural positions under the original expansion method. None of these numbers counts required manual assignments. The 53 remain present in the source even when future builders could compute them. Their disposition for this comparison follows.

| Original hold | Candidate handling and falsifier |
|---|---|
| 5 fixed slots | Preserve explicit values at all five. Four are fixed zero. For FiveGsMobileIdentity tag 2, test identity codes 2 and 4 and an inactive code such as 1 against absent, 0, 30 and 31. Under the current guarded input, require 30 when active and absence when inactive. A missing active field and a supplied invalid zero cannot be distinguished by the old getter. Converting to a library constant would require a separate decision about writable inputs and errors. |
| 1 measured length | Non3gppDevice tag 2 names a length rule without the implicit derived marker. Keep presence and the existing length relation. Reject a disagreement with the actual outgoing payload under the contracted comparison. Do not infer permission to omit the input or ignore an assigned zero merely from the rule ID. |
| 17 selectors | Keep an independent input even when an arm often predicts it. Compare unset, zero case, valid nonzero case, unknown code and disagreement. In particular IPv6 prefix selected with an explicitly false indicator must remain distinguishable from an unset selector. |
| 30 indicators | Preserve the existing condition input. Test a present PCP of zero with absent, false and true flags. No inference of true on omission or conversion of false to no assertion. Changing the writable projection later needs joint recovery and rejection checks. |

The 30 indicators plus the IPv6 selector are booleans. None qualifies for ImplicitAssertion. Keep **406** implicit overrides separate by purpose. The existing adapter covers 198 header or spare slots and 98 derived unsigned slots under its zero convention. The other 11 derived Checked inputs retain explicit presence. Keep seven receive-only slots on their existing observation path. Of the 103 support slots, 101 belong to the NAS vocabulary and two to BitValue. For NasCountCase.constant under CONSTANT, a zero getter does not show whether zero was supplied. Verify that the selected rule permits this equivalence or reject a binding requiring evidence. Preserve exact artifact occurrences independently.

**Authoring.** For Edition 2023 inspect the effective file default first. Leave an editable scalar bare under EXPLICIT. If the file inherits IMPLICIT, write `[features.field_presence = EXPLICIT]` on that scalar. Under EXPLICIT, use an IMPLICIT override only when the agreed observations and promised rejections permit collapse. A singular message has presence already. RegistrationRequest tag 13 keeps (O) because O describes the NAS use. Dropping proto3 optional on a message cannot justify dropping presence on a scalar. See [the guide assignment](https://github.com/odango-chan/jiesheng-codec/issues/40) and [reader selection](../../repository/repository-architecture.md#descriptor-review).

**Bounded observation.** The [37.1 job](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944169367/job/163917529063) distinguished 691 of 691 pairs only in C. Each variant matched the expected effective presence and real group names for 2,288 fields including support types. Rust and Python agreed on 1,930 business fields for the restricted reader projection. The job rebuilt 58 individual roots twice per variant. The [35.1 control](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944169343) regenerated C and ran the earlier A4 checks against A. No Codec execution or proof status follows.

**Regression scope.** Compare every field's effective presence and real group against the original descriptor and independently pinned identities. Retain the signed-off language baseline separately. Swapping packet_filter_present and qfi_present on Non3gppDelayBudgetEntry preserves all aggregate counts. Only the former has a message wrapper. Require rejection of the swapped evidence and preserve the open List 71 case. Use the [assurance plan](../../verification/formal-verification.md#descriptor-proof) before transferring any broader claim.

[ps-fields]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/profileplan-fields.csv
[ps-op]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/condition-operands-v8.csv
[ps-mm]: ../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto#L45
[ps-sm]: ../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto#L55
[ps-aa]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#oc-nas
[ps-cap]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#scalar-nas
[ps-ts]: https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf
[ps-pres]: https://protobuf.dev/programming-guides/field_presence/
[ps-ed]: https://protobuf.dev/editions/features/#field_presence
[ps-py]: https://protobuf.dev/reference/python/python-generated/

<a id="value-cost"></a>
### 6.3 How much space does one value need? · #44 static audit

**Scope.** Compare [three physical representations](../../runtime/rust-runtime.md#value-storage) on identical declaration shapes from [NAS 2.4.0 / v8](../../../../tests/fixtures/upstream/README.md), source `73b5a7c`, #44 `4788004b`. Use [per-root data](value-storage-v8.csv) to reproduce the comparisons. These synthetic occupancies exercise storage. Conditions, recovery, derived-field elimination and procedure legality are deliberately not used to pick live fields. They are neither observed traffic nor a size bound for actual messages.

**Reconciliation.** Matched all 1,930 declarations across the seven application files to the [#28 field ledger][ps-fields] by owner, field number, name, type, label and real oneof group. The separate rule registry supplies no value roots. The [type ledger](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/profileplan-types.csv) has 58 messages, 177 IE and 226 auxiliary definitions. Following all arms and one symbolic element per repeated field reproduced each root's expanded counts. The messages reach 435 definitions. The six extra IE roots bring coverage to 461. The combined 1,839 message-type visits and 5,955 field paths include storage. Keep the decoder-only container at #100 and eight auxiliary fields outside the wire projection. Its storage and retained evidence still cost memory when used. The 459 wire types account for 1,921 declarations and 5,946 expanded field paths. The scalar projection in §6.2 counts a different object.

**Sharing boundary.** Reuse the [#28 size table](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/profileplan-size.csv) and [residual-rule study](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#residual-nas). The 1,730-head plan with 415 inline candidates costs 478,316 bytes under the original atom assumptions. Substituting the expression-preserving rule payload gives 478,316 − 139,280 + 63,800 = **402,836 bytes**. Treat these as alternative shared baselines. Neither is a measured RC1 plan. The three ABBA bindings can share a body. Its instances cannot share mutable values. The 55 structural visits to PlmnIdentity do not reserve 55 values for every call.

**Revision boundary.** [The #39 generator check](https://github.com/odango-chan/jiesheng-codec/blob/7e5af24bc3e9c0ab457dfcb4c84959e4ff2df6de/experiments/poc/nas-rc1/build.py) retains message descriptor equality after clearing corresponding options. This study reuses declaration shapes only. It does not rebuild #39 on #44. Revised length, direction or recovery rules can change live counts and R even with unchanged field shapes. Revalidate by revision.

#### Occupancy and reproducibility

- `S` keeps plain fields, takes the first declared arm and omits optional and repeated fields recursively. `0` includes optional fields, one item per repeated field and the first arm. `L` uses the last arm instead. Always exclude the nine storage fields. Empty messages still count. Use declaration order, not numeric tag order.
- To visit all 154 members of 35 groups, assign each root the largest product of group arities along any one field path, starting at 1. Run numeric probes j from zero to that product minus one. At a group of arity k take arm `j mod k` and pass the integer quotient to that child. Other edges keep j. Siblings start from their parent's unchanged index. Each path has enough residues to exercise its arms. The union of 2,320 numeric probes covers all 5,946 wire paths. This is path coverage, not a Cartesian product of sibling choices. Add S and L for 64 roots to obtain 2,448 rows. Probe 0 is already included.
- The CSV uses M, N, F, E, L and U from Runtime §18. Z counts leaves and Y the bytes/string subset. W is maximum occupied record width and H the maximum message-edge depth. `bytes` and `alloc` assume exact capacity. For `grow`, every nonempty vector starts at one and doubles. For occupancy n > 0 its capacity is the least power of two ≥ n and requests are 1 + ceil(log₂ n). Both are zero for empty vectors. CS and CE sum record and list capacities, req sums their requests. Substitute CS and CE for F and E in A and B. A adds M − 1 boxes to req. C grows one vector of U cells. `min8` changes its initial capacity to eight. Count requests including reallocations, independent of whether storage moves.

#### Equal-weight comparison across 58 messages

Each cell shows **structural bytes / allocation requests** summed over one call per root. The shared plan and external variable-length payloads are excluded. The six supplemental roots are separate. Totals are not a process peak.

| Probe / 探针 | U | A · PB | B · Tree | C · Arena |
|---|---:|---:|---:|---:|
| S | 463 | 18,880 / 190 | 12,504 / 121 | 11,120 / 58 |
| 0 | 3,956 | 158,320 / 2,326 | 96,336 / 1,323 | 67,008 / 58 |
| L | 3,413 | 136,584 / 1,996 | 83,304 / 1,140 | 58,320 / 58 |
| S · grow | 463 | 23,008 / 403 | 15,600 / 334 | 13,184 / 233 |
| 0 · grow | 3,956 | 188,464 / 3,706 | 118,944 / 2,703 | 87,936 / 353 |
| L · grow | 3,413 | 161,576 / 3,125 | 102,048 / 2,269 | 80,256 / 344 |
| 0 · extra 6 | 63 | 2,584 / 37 | 1,656 / 24 | 1,392 / 6 |

At probe 0, count M = 1,061, N = 1,045, F = 3,678 and E = L = 278. C reduces structural bytes by 57.7% versus A and 30.4% versus B at exact capacity. Exact C beats B iff U > 5. With doubling, C beats B at 44 roots, ties at eight and loses at six. In S the split becomes 36 / 0 / 22. Starting C at eight changes probe 0 from 87,936 / 353 to 88,192 / 183. This is a workload trade-off. The numeric sweep overweights roots with many choices and must not supply traffic weights.

**Cross-check.** The first pass expanded field-ledger paths top down. A second pass used the original declarations and aggregated subtrees by type and probe index, deriving capacities and request counts by iterative doubling. All numeric columns agreed across 2,448 rows. Both passes assume the same physical prices. They validate structure and arithmetic only.

#### Where the ranking changes

- **DeregistrationAcceptUeOriginating · 0.** Four fields give 160 / 120 / 128 bytes for A / B / C. All need one exact block. The arena header outweighs the cell savings. **RegistrationReject · 0** needs 130 cells. Rounding to 256 makes C cost 4,160 bytes versus 4,104 for growing B.
- **RegistrationAccept · 0.** The all-arm inventory has 326 type visits and 1,060 fields. Selecting first arms gives 223 messages, 715 fields, 67 list items, width 68 and depth 11. A / B / C require 31,624 / 18,792 / 12,576 structural bytes and 512 / 290 / 1 blocks. With 16 such snapshots and one 402,836-byte plan the subtotals are 908,820 / 703,508 / 604,052 bytes. This omits, among other things, 50 variable-length leaf payloads per snapshot. Root lookup may inspect 68 C cells versus at most seven binary-search probes in sorted A or B.
- **Index sensitivity.** At probe 0 an added four bytes per occupied C cell increases the total to 82,832 bytes. Eight bytes gives 98,656, exceeding B. A parallel table of four-byte indices avoids assuming that a 20-byte record retains eight-byte alignment. Include directory holes if indexing by declared position.
- **List stress outside the table.** In [ListOfPlmnsToBeUsedInDisasterCondition](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto) take 32 three-octet PLMNs with six scalar digits each. M = N = 33, F = 193, E = 32 and L = 1. For 96 wire value bytes the structural prices are 8,000 / 5,424 / 3,664 bytes and 66 / 34 / 1 blocks. Wire size cannot size the result store.

**Effect of shared costs.** If each of the 58 roots at probe 0 also retains 1 KiB of identical payload, C still saves 29,328 structural bytes versus B, now 18.8% of B including payload. If C alone must copy more than 29,328 additional bytes, the aggregate ordering reverses. Compare under the same input retention policy.

#### Presence, formatted output and Python costs

The original 1,930 declarations partition into 994 ordinary implicit scalars, 109 ordinary message fields, 579 optional fields, 94 repeated fields and 154 real oneof members. This includes the nine storage declarations. The 367-removal experiment in §6.1 left 645 implicit scalars including seven retained-only scalars. Its 638 editable candidates and the 14 further derivation candidates do not authorize any deletion here. Recheck the 98 implicit and 11 checked derived carriers in the joint edition. A compact slot cannot repair a PB input collision.

Probe 0 entails 3,956 non-root visits in a single value traversal. For direct PB export this decomposes into 2,675 leaf assignments, 725 singular child descents, 278 list openings and 278 element additions. Check 16 empty message instances for explicit presence. Copy or pin the actual byte lengths of the 297 variable leaves. An import scanning declared positions can cost more than an occupied walk. In S, RegistrationAccept inspects 73 declared fields across its two messages for ten occupied fields. These counts do not predict Python calls, copies or time.

For a display sensitivity case assume 24 bytes per occurrence and 16 per span, excluding backing bytes. With one of each per occupied position, RegistrationAccept adds 31,280 bytes to any layout. This exceeds its exact C structure. Sharing field names through the plan does not eliminate observation cost. Real selectors, split fields, ignored items and masking change these counts. Value-only output requires no such table. Formatting still costs traversal plus the emitted bytes and any sorting or join workspace.

<a id="rank-cost"></a>
### 6.4 Can we remove the sibling link? · #44 second layout study

**Decision for review.** Prefer [the mask and rank layout](../../runtime/rust-runtime.md#rank-layout) for immutable results. Keep the linked layout as a construction baseline. A smaller retained snapshot need not have a smaller build peak or fewer allocations. Join [the new table](value-rank-v8.csv) to [§6.3](#value-cost) by `scope, root, probe`. Use the same 2,448 synthetic inputs at `de217257`. These are static capacities. The shared plan, payload backings, R, Detail, execution frames, undo logs, Python objects and allocator overhead remain separate.

**Width.** Of 459 wire types, 455 have at most 32 positions. The exceptions are FiveGmmCapability (80), RegistrationAccept (68), ConfigurationUpdateCommand (51) and RegistrationRequest (50). The dense ordinal for RegistrationAccept.lp_wus_status is 67 even though its PB number is 131. Probe 0 needs both mask words to locate it. Probe S omits it. Distinguish bits 63 and 64 using FiveGmmCapability.a2_x_uu and mcsiu. FiveGsMobileIdentity.no_identity selects a real arm even though NoIdentity has zero fields. Five uint64 leaves preclude reserving a high flag bit merely because other values are narrow.

#### Retained result · bytes for 58 independent roots

| Probe | Linked 16 | Flat 8 | External masks | Inline ≤ 32 | Linked growth | Inline growth |
|---|---:|---:|---:|---:|---:|---:|
| S | 11,120 | 11,264 | 8,440 | 7,448 | 13,184 | 8,480 |
| 0 | 67,008 | 38,336 | 43,736 | 35,408 | 87,936 | 45,824 |
| L | 58,320 | 34,496 | 38,272 | 31,064 | 80,256 | 41,984 |

For each instance let w be its declared wire width in slots. Sum w into `decl`, ceil(w/64) into `mask_all` and that mask cost only where w > 32 into `spill`. Each result starts at 64 bytes. `C16` adds 16U. The following add eight bytes per word. `flat` uses decl + E + spill words including holes, `external` uses U + mask_all, `rank32` uses U + spill. For `_g` round the total words in each individual arena up to a power of two before summing. `rank_reads` counts the number of mask words for looking up each occupied field once from scratch. It excludes list indexing and plan binding.

In probe 0, 3,956 occupied words and six spill words give 58 × 64 + 8 × 3,962 = 35,408 bytes, **47.2% below C16**. All 2,448 rows shrink at exact capacity. The cut is 47.9% on the probe 0 growth comparison. Only the value area shrinks. Sharing one 402,836-byte plan and 16 probe 0 RegistrationAccept results gives 402,836 + 16 × 6,336 = 504,212 bytes versus 604,052 with C16. If reuse of the current ordinal binding fails and a separate four-byte map is added for all 1,930 declarations, add 7,720 bytes once. That hypothetical map alone exceeds the 6,240-byte saving on a single such result.

#### Staging changes the decision

Reserve a private scratch vector for records that need staging. Count its 24-byte header only when used. For each open frame, a scatter buffer reserves w + ceil(w/64) words. A sorted buffer reserves ceil(w/64) plus the occupied prefix including the current tentative field. Add one open element reference per active list in the single-element probes. Visit in declaration order and take the maximum simultaneous scratch words along the traversal (`temp`, `sorted_temp`). Count the prefix at child entry before it returns. Release the child buffer after appending its block. Reverse insertion could shift up to k(k−1)/2 slots per record with k occupied fields. The sum `shift_max` is a sensitivity bound for one insertion per member, not an observed cost.

The mixed case skips record scratch for 266 definitions containing only plain, non-group fields, including three empty types. Their 618 declaration positions have no holes **in these probes**. Count `direct_words` at each visit. Remaining records use sorted staging (`mixed_temp`, `mixed_shift`). This is a counterfactual until projection, recovery and binding have been checked. `rank32_build`, `sorted_build` and `mixed_build` add the scratch header and exact scratch reservation to exact retained bytes. There is no additional Decode pass in the model.

| Probe | Scatter build | Sorted build | Mixed build | Linked move | Mixed move | Linked / mixed requests |
|---|---:|---:|---:|---:|---:|---:|
| S | 16,952 | 13,104 | 10,928 | 17,920 | 15,536 | 233 / 414 |
| 0 | 50,504 | 48,088 | 45,432 | 130,048 | 80,080 | 353 / 609 |
| L | 45,408 | 43,000 | 40,576 | 118,528 | 73,744 | 344 / 596 |

For `_move`, let p and q be rounded result and scratch capacities in words. Add floor(max(p,q)/2) words to p + q to allow one old block during a moving doubling. Count 64 bytes plus any scratch header. Use eight-byte words for mask layouts and 16-byte cells with q = 0 for C16. This conservative allowance assumes serialized growth, immediate retirement and no extra attempts. It sums individual envelopes rather than predicting an RSS peak. Each vector requests 0 for zero capacity and 1 + log₂(capacity) otherwise. `requests` uses scatter, `sorted_requests` sorted staging and `mixed_requests` mixed staging.

**Counterexamples.** In S, RegistrationAccept has 73 declared positions across two records but occupies ten. Flat costs 664 bytes, inline 160. Scatter staging raises the latter to 792. The mixed reservation is 240, still above 224 for the retained linked result. With moving growth, 16 of 58 sparse roots have a higher mixed allowance than linked. In probe 0, all 58 have a lower mixed allowance, but total growth requests rise from 353 to 609. For a 32-item PLMN list the contiguous block makes retrieval by index direct. Counting a list word, 32 references and 192 digits gives 64 + 8 × 225 = 1,864 retained bytes. Each item's six digits keep their own ordinals.

#### Payload ownership and checks

Of 180 wire `bytes` declarations, 66 have explicit octet-multiple bit widths. Only 47 of the 66 also specify starting bit 8. One further field is a string. Neither count proves absolute alignment, contiguity or an unchanged projection. For ABBA with two value bytes in a 4,096-byte backing allocation, borrowing alone can retain 4,096 bytes where an exact copy retains two, before headers. If R must keep the entire backing for exactly as long, borrowing adds zero backing bytes. Count by owner lifetime across R, Detail and Python, including delayed release and copies at the boundary.

The field-ledger walk was checked against a subtree calculation from the seven source files. The latter checked membership and prefix rank at 89,077 positions across 19,171 distinct type/probe states, including absent positions. No discrepancy in structural counts or staging reservations was found. The review does not establish semantic eligibility of direct placement, zero-copy coverage or runtime performance.

<a id="builder-cost"></a>
### 6.5 Which records can use a private tail? · #44

**Scope.** Reconcile the seven sources with all 1,930 [#28 field rows][ps-fields] by owner, tag, name and declared type. Exclude nine storage-only declarations. Screen the 266 plain, ungrouped definitions from §6.4 against [condition bindings](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/condition-bindings-v8.csv) and [layout steps](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/sequence-steps-v8.csv). This V8 screen does not grant RC1 admission. [Construction contract](../../runtime/rust-runtime.md#builder) · [Verification](../../verification/formal-verification.md#builder-proof).

| Route | Types | Fields | Child edges | Delegated | Derived | Visits from 58 / 64 entries |
|---|---:|---:|---:|---:|---:|---:|
| tail | 225 | 472 | 0 | 87 | 15 | 1,005 / 1,023 |
| stage | 38 | 146 | 55 | 3 | 13 | 115 / 116 |
| empty | 3 | 0 | 0 | 0 | 0 | 44 / 44 |

[Per definition](value-placement-v8.csv), `order` lists PB tags in declaration order. `child_tags` and `condition_tags` mark subsets. Visits expand every arm once per path and one list element, adding six standalone entries for 64. `guard` counts direct bindings and `guarded_steps` counts their step references. Delegation, derivation, message roles and #28 inline counts can overlap. For sorting only, `screen` takes the first match in empty, guard, message, delegate, derived, all inline, other. The separate `route` column assumes private placement is available for every nonempty leaf. Recheck §20.1 per use. All definitions outside this screen use staging in the model.

**Presence counterexample.** Only `CipheringDataSet` has a direct condition among these definitions. Steps 14 and 15 refer to the same BOTH biconditional. Tag 11 gives the length. At zero length tag 12 `tais_list` is absent despite its plain PB declaration. With all other positions active the mask is `0x1FFF` instead of `0x3FFF`. Tags 13 and 14 occur earlier in declaration order. Removing just this subtree from RegistrationAccept probe 0 reduces 784 packed words to 768 without changing the rounded result capacity. This is a shape perturbation. Separately, [CPOI and SLAPI](#pb-scalar-presence) are both inline candidates. Zero removes the whole IE in one case and only the parameter in the other. Preserve valid siblings and required R. Neither the absence of a direct guard nor inlining guarantees a surviving slot.

**Hole check.** Across the 225 leaves of width at most 16, enumerate all 362,890 (type, mask) pairs. Compare left compaction of ordinal labels to filtering the original order. They agree on 2,875,349 surviving labels, including 2,512,684 displaced labels. There are 225 empty masks. This tests order and addressing only. It makes no claim that these masks are legal messages.

#### Reproducing the capacity model

Join [builder rows](value-builder-v8.csv) to [§6.4 rows](value-rank-v8.csv) on `scope,root,probe`. Keep the same 2,448 synthetic shapes with no holes in the screened records. The three route counts cover only the screen. `guard_visits` is a subset of `stage_visits`. `prior_*` preserves the earlier mixed hypothesis and its growth rule. Compare split and joint under identical new rules to isolate placement of scratch.

1. Start p = q = 0. Visit in declaration order. For a tail reserve w front words and one rear word in a single demand event, then release that rear word. Empty types add nothing. A staged record opens with m = ceil(w/64) rear words. Add one rear word per occupied position before descending, plus one per list element. Move the element words to the front at list close. At record close simultaneously release m + k rear words and add k live words plus m if w > 32 to the front. `transfer_words` counts list and record transfers, excluding growth, reversal and shifts.
2. Let P be final p, Q = max q, H = max(p + q). These are `packed_words`, `scratch_words`, `joint_words`. Exact reservations in bytes for these probes are `88 + 8(P + Q)` and `64 + 8H`. The split scratch header costs 24 bytes. For holes outside these probes replace P by max p when sizing the split builder.
3. Suffix 1 or 8 gives the minimum in words. From zero capacity, each unmet demand issues one request to the next power of two covering both demand and minimum. Drive split by p and q separately, joint by their sum. For each vector let C be final capacity and O the largest displaced capacity, zero if none. Allow one moving growth at a time and immediate retirement. Split `move` is `88 + 8(Cp + Cq + max(Op,Oq))`, joint `64 + 8(C + O)`. Retained bytes are 64 plus eight times Cp or C after releasing split scratch, without trimming.

| Probe / minimum | Requests split → joint | Moving allowance B | Retained B |
|---|---:|---:|---:|
| S / 8 | 146 → 84 | 16,432 → 11,136 | 9,024 → 9,472 |
| 0 / 1 | 545 → 344 | 81,784 → 67,712 | 45,824 → 46,528 |
| 0 / 8 | 311 → 186 | 81,840 → 67,520 | 45,952 → 46,528 |
| L / 8 | 304 → 179 | 76,464 → 63,680 | 42,112 → 43,968 |

**Decision.** Sum one call for each of 58 message roots, equally weighted. For 0 / 8 joint saves 40.2% of requests and 17.5% of summed moving allowances but retains 576 more bytes. 7 roots increase on both byte measures. AuthenticationRequest has P = 16 and H = 18, crossing a capacity boundary. Retention rises from 192 to 320 bytes and allowance from 408 to 448. RegistrationAccept has P/Q/H = 784/89/785. Requests fall from 13 to 8 at unchanged retention of 8,256 bytes. Evaluate joint first for construction and keep split as the retention control. No universal winner follows.

An independent source-subtree calculation checked 19,171 type/probe states and 250,373 demand snapshots against the field walk. Counts and capacities agree with a single reservation for leaf and mask. The sums exclude the same costs as §6.4, including undo space, payloads and Python. They do not measure RSS, elapsed time, allocator calls on a target or the cost of a legal traffic mix.

<a id="payload-cost"></a>
### 6.6 Which byte fields can share input? · #44

**Result.** No declaration alone licenses an unconditional loan. [§21](../../runtime/rust-runtime.md#payload) admits an occurrence only after checks. The [inventory](value-payload-v8.csv) matches 180 wire `bytes` declarations to [#28][ps-fields] by owner, tag, field and type. Exclude storage-only `UnknownInformationElement.value`. Count the one `string` declaration separately. The seven inputs and three V8 tables are unchanged between `c1702c10` and [#39 at 6fe9f1d2](https://github.com/odango-chan/jiesheng-codec/blob/6fe9f1d27d4e7a52eadb37670ff8e2b5e64b014d/docs/validation/nas/nas-schema-mapping.md#compilation-audit). Overlay its handoff decisions only. The walks cover every arm and one element per list, including unreachable shapes. [Proof scope](../../verification/formal-verification.md#payload-proof).

| Screen | Declarations | With delegate ID | Paths from 58 / 64 roots |
|---|---:|---:|---:|
| Check with nominal width | 78 | 40 | 229 / 237 |
| Check with equal bounds at direct uses | 12 | 12 | 41 / 41 |
| Check with further context | 83 | 50 | 384 / 389 |
| Repack TV-1 | 3 | 3 | 4 / 4 |
| Apply spare policy | 3 | 0 | 7 / 7 |
| Exclude unknown width | 1 | 1 | 4 / 4 |
| Total | 180 | 106 | 669 / 682 |

**Width evidence.** Under `gate=check`, use `nominal_octets` first, then equal bounds at an actual parent use, else leave the size open. The 669 paths here count expanded byte occurrences. The 669-row [message field table](schema-fields-v8.csv) counts all message-level fields.

- Of 66 octet-multiple `bit_width` fields, 47 spell out bit 8 and 15 more specify an octet with [default bit 8](../../../../tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto#L886). Four connection address fields have width only. None proves absolute alignment. Leave `FiveGsmCapability.spare_octets` to [spare handling](#pb-scalar-presence). The other 65 plus one equal octet range on the header MAC, six [registry widths](schema-rules-v8.csv), five TV-3 definitions and TimeDuration give 78. A nominal width is a pricing input, never permission to read beyond a short region.
- `outer_uses` counts direct message uses of single-field wrappers. `outer_equal` counts matching lower and upper value octet bounds there, excluding TV-1. After nominal widths, 12 wrappers add 41 positions and 100 octets. Do not propagate a site's bound to an arbitrary entry. Never infer size from [numeric bounds](../../../../tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto#L959) or comments. An unpriced row can have a fixed length under a more specific layout.
- Match all 106 byte references in the [123-row registry](delegated-structure-registry-v8.csv) by owner, field, rule and source line. Of these, 87 say `delegated` and 19 say `wire`. Two other byte arms under `ServiceLevelAaServerAddress` omit the source. Dispatch still controls selection. The `v8_evidence` column preserves the original rule classification. Apply [RC1 boundaries](https://github.com/odango-chan/jiesheng-codec/blob/6fe9f1d27d4e7a52eadb37670ff8e2b5e64b014d/docs/validation/nas/delegated-structure-inventory.md#a4-handoff) and [owner limits](https://github.com/odango-chan/jiesheng-codec/blob/6fe9f1d27d4e7a52eadb37670ff8e2b5e64b014d/docs/validation/nas/delegated-structure-inventory.md#owner-review) at each use. SOR needs the selected shape. [UnknownPacketFilterComponent](https://github.com/odango-chan/jiesheng-codec/blob/6fe9f1d27d4e7a52eadb37670ff8e2b5e64b014d/docs/validation/nas/incomplete-rule-impact-audit.md#a4-restricted) lacks a safe endpoint. Four structural visits imply no right to consume the remaining parent.

**Counterexample.** At the IMEISV Request position, `E5` yields the normalized byte `05` for handoff. Reusing the raw octet would include the tag. For all four TV-1 positions enumerate 256 octets each. The expected tag matches 64 cases and differs in 960. Each match recomposes exactly from the tag and low nibble. On send only 64 of the 1,024 (position, byte) pairs fit four bits. These checks concern the local mapping only. A different tag may select another IE. Keep the received octet for authorized dumps and the projected byte for PB.

#### Payload cost independent of slot capacity

Join [2,448 rows](value-payload-probes-v8.csv) to [§6.5](#builder-cost) on `scope,root,probe`. The source walk and field-ledger walk agree. For sensitivity only assign each unpriced occurrence t bytes. Let B(t) = nominal_B + site_B + t × unpriced + repack. This prices the checked candidates and one normalized byte per TV-1. Omit spare, excluded and text visits, which have separate columns. t = 16 is an artificial workload, even where it violates a field bound. No row certifies a legal packet.

| 58 messages | B(t) | B(16) | Per field / pool / pool after ideal loans |
|---|---:|---:|---:|
| S | 71 + 11t | 247 | 16 / 12 / 0 |
| 0 | 681 + 144t | 2,985 | 279 / 45 / 4 |
| L (last arm) | 613 + 168t | 3,301 | 282 / 47 / 4 |

The last column sums nonempty payload allocations with exact reservations. Per field counts each occurrence. Pool counts one per nonempty result. Ideal loans assume every checked occurrence passes and the backing is already retained throughout. Only repacking uses the pool. Growth, slot storage, owner metadata, R, Detail, rendering, PB and allocator overhead are extra. For probe 0, borrowing saves at most 2,981 pool bytes under these assumptions. Pinning a separate 4,096-byte backing per nonempty root after all other owners leave would instead retain 45 × 4,096 + 4 = 184,324 bytes versus 2,985 copied. This comparison assumes distinct backings and equal lifetimes.

**Python projection.** Under the same probe 0 and independent-copy assumption, direct PB export adds 279 field writes and 2,985 bytes copied, even with ideal Decode loans. A second full payload copy via temporaries raises cumulative export traffic to 5,970 bytes. With an owned Decode pool, direct export also totals 5,970 across both stages. A serialized bridge must account separately for framing and parsing. These are conditional copy counts, not measured object allocations or Python runtime guarantees.

<a id="detail-cost"></a>
### 6.7 What does optional Detail add? · #43 / #44

**Scope.** Price [§22 records](../../runtime/rust-runtime.md#detail-layout) separately from the committed value, R and payload ownership. Join the [event table study](detail-storage-v8.csv) to [§6.3](#value-cost) by `scope,root,probe`. The same 2,448 structural probes cover 5,946 wire paths. Source declarations and [#28 fields][ps-fields] agree on these counts. These synthetic records price a defined projection of occupied shapes. They are neither execution traces nor an upper bound. [Verification](../../verification/formal-verification.md#detail-proof).

**Frame accounting.** All 669 message sites match the [frame inventory](schema-fields-v8.csv). The 365 T pieces include 35 four-bit TV-1 tags and 330 full tags. The 335 L pieces include 209 one-octet and 126 two-octet lengths. Count a two-octet length once. Of the 669 V pieces, 242 are already leaf pieces and 427 are typed summaries. Never sum the lengths of summaries and their children as consumed bits.

For each probe count O = 1 + U occurrences, including the root and each list item. B = N + L counts parents with children, using the list count L of §6.3. Give each leaf one primary piece. Add one V summary per typed message site and one piece per observed top-level T and L. Thus D = Z + typed occurrences have facts and P = D + t + l pieces. Here lowercase t and l count tag and length roles. Fuse J simple leaves outside real oneof groups. Assume ordinal zero, identity association and no extra facts for them. Repeated fields in this inventory have message elements. Empty structures keep their occurrence.

| Alternative | Exact bytes | Exact nonempty allocations |
|---|---:|---:|
| Already sufficient core evidence | 0 additional | 0 |
| Independent boxed tree | 64 + 64O + 8(O−1) + 16P | O + B + D |
| Flat table | 64 + 16(O + P) | 1 |
| Table with Atom | 64 + 16(O + P − J) | 1 |

Each enabled model has a 64-byte inline header. A boxed node uses 16 bytes of metadata and two 24-byte vectors for child pointers and facts. Each edge uses one eight-byte pointer. The flat alternatives store rows in one vector. These are layout hypotheses. The zero row gives equivalent output only when every promised fact can be recovered from the existing snapshot. Never expand mandatory R just to move optional costs out of this table.

| 58 roots | Tree B | Flat B | Atom B | Atom rounded B | Tree exact / Atom growth requests |
|---|---:|---:|---:|---:|---:|
| S | 48,472 | 19,760 | 13,456 | 16,512 | 1,098 / 90 |
| 0 | 353,088 | 128,768 | 86,176 | 116,096 | 8,439 / 205 |
| L | 308,344 | 114,432 | 77,504 | 109,696 | 7,360 / 199 |

**Reproduction.** Sum one independent result per message root. For `g8` append one row at a time, request eight rows first and double to capacity C. Count `1 + log₂(C/8)` requests. For `packed_move8` add 8C bytes for the prior block if C > 8 and assume immediate retirement. Probe 0 has O = 4,014, P = 3,802 and J = 2,662. Exact savings are 75.6% against the boxed tree and 33.1% against the flat table. The sum of moving allowances is 171,776 bytes. It is not an RSS measurement.

**Limits.** Both tables round to the same capacity in 644 of 2,448 cases. AuthenticationReject probe 0 drops from 15 to 10 rows but both round to 16. RegistrationAccept drops from 1,461 to 973 rows, crossing from 2,048 to 1,024. An extra link or fragment generally adds one row. Expanding an Atom to add one fact costs two extra rows. Reprice nested envelopes, selector references, remapped indices, ignored and unknown occurrences, recovery, wide coordinates and fragments from actual evidence. Budget the capture stack, undo, owner lifetimes, sorting, output and allocator overhead separately. A four-byte index per piece alone would add 15,208 bytes across probe 0, before fragment expansion.

**Recovery control.** The [#39 guarded review](https://github.com/odango-chan/jiesheng-codec/blob/0f36a4988b76b1924e6568466a679586ebe0b8df/docs/validation/nas/nas-schema-mapping.md#guarded-review) retains physical rank for a malformed first 7D item. Its 1,597 compositions split into 620 endpoint handoffs, 976 escalations and one short parent. Never relabel the next item as first. A handoff does not prove downstream success. Preserve only the observations authorized on the actual committed path. This evidence concerns core behavior. None of those cases has been run through a Rust renderer.

<a id="lifetime-cost"></a>
### 6.8 Joint lifetime, allocations and budgets · #44

**Question.** When do the [§23 owners](../../runtime/rust-runtime.md#lifetime) overlap? Join [the lifetime ledger](runtime-lifetime-v8.csv) by `scope,root,probe` to sections 6.3–6.7. All 2,448 shapes reuse the seven V8 sources and [#28 field ledger][ps-fields]. Two walks agree on 505,970 ordered demand observations over the same 5,946 wire paths. These are illustrative prices in bytes and heap requests. They are not traffic percentiles, Rust measurements, Python layout guarantees or safe production limits. [Checks](../../verification/formal-verification.md#lifetime-proof).

#### Shared and private costs

- **Plan.** Take the [§6.3](#value-cost) shared sensitivity point G = 402,836 once, outside every CSV row. The original compact plan adds 75,480. With the [snapshot descriptor inventory](#joint-nas) of 1,253,971 bytes resident at publication, descriptor plus G is 1,656,807. Two overlapping generations of G plus that input are 2,059,643. Add actual parser, import, IR, validation, scratch and allocator storage live at that instant. Neither the descriptor count nor the 1,730 node heads gives a Load allocation count. The whole run peaks at the greater of the Load and service peaks if disjoint, or at their simultaneous owner union during reload.
- **CallState.** Use an existing 4,096-byte input backing I. Reserve d records from the maximum root path across all arms, counting one per message including the root and one per repeated edge. The maximum is 15. `active` records only the selected path maximum. Price C = 384 inline + one slab of 96d for control, counters, protected failure state and frames. Reserve 64 inline for the value header and 64 for K, R and owner bookkeeping. Base case has no additional R rows. An extra r observations cost one block of 24r when r > 0. These are scenario parameters. Additional facts, undo, coverage, native stack, external delegate and diagnostic storage require separate bounds.
- **Value.** X occupies 128 + `x_B` + `pool_B` including K and R. Use [§6.5](#builder-cost) joint growth from eight words. Both ends live in that allocation. Append [§6.6](#payload-cost) B(16) contributions individually into one pool, growing to the smallest covering power of two, minimum 16 bytes. Carry forward the spare, unsupported and text exclusions. Count each new capacity in cumulative requested bytes, including replacements. Release the previous block immediately after transfer.
- **Detail.** Use [§6.7](#detail-cost) Atom rows, eight rows initially. D includes the 64-byte header. Add one capture stack S = 16(d + 1) during Decode. Emit the root Open before entering the record. Reserve each staged parent position before its events. Emit a container or expanded leaf Open, then applicable T, L and typed V summaries. Reserve list element space before its Open. Descend in declaration order. Append owned bytes before the final leaf Piece or Atom. Transfer lists and records on exit as in §6.5. A private tail reserves all positions and its mask at entry. This fixes a stress schedule, independent of actual wire legality.
- **Consumers.** Let p count pieces. Charge a single rendering workspace S + 4p and a finished buffer O = 32p, each reserved once. O is a sensitivity input, independent of actual formatting. For an independent PB use [§18 A](../../runtime/rust-runtime.md#value-storage) only as a structural proxy. P = 32M + 32F + 24E + B(16). Price M + N + L + `per_field16` requests including a separately owned root. This model assumes direct export and one copy of each priced payload. Replace the proxy by target-specific object and arena measurements before sizing a Python service.

#### Peak reconstruction

`core_*` covers Decode with capture off. `off_*` adds direct PB export after input release. `decode_*` includes capture. At every growth add the full incoming block to the then-live capacities, including the outgoing block. Include I, C, 128 and, if enabled, 64 + S. Release C and capture scratch at commit. Then `decode_ret` = X + D + I. The model assumes Detail pins the original input and no other owner needs it after Detail release. `render` = X + D + I + S + 4p + O. The document survives export.

`keep_peak` is max(decode peak, render, X + D + I + O + P). For `once_peak` replace the last term with X + O + P after explicit consumption. `together_peak` permits PB construction while rendering scratch is live. `req` counts heap requests and `alloc` sums requested bytes. They exclude the existing input, inline storage and shared plan. One-shot and keep issue the same requests. `naive_decode` adds the largest displaced block to final capacities. In 1,876 rows this overstates the scheduled Decode peak.

| Message · probe 0 | Core Decode | With Detail | Render | Keep peak | Once peak | Keep requests |
|---|---:|---:|---:|---:|---:|---:|
| AuthenticationReject | 4,880 | 5,360 | 4,960 | 5,360 | 5,360 | 13 |
| AuthenticationRequest | 5,248 | 5,872 | 5,960 | 6,592 | 5,960 | 29 |
| RegistrationRequest | 11,440 | 19,824 | 32,476 | 44,727 | 32,476 | 175 |
| ConfigurationUpdateCommand | 11,936 | 34,848 | 40,048 | 57,782 | 40,048 | 378 |
| RegistrationAccept | 18,848 | 35,552 | 54,040 | 83,140 | 62,596 | 587 |

**RegistrationAccept · 0.** At the peak value growth, 4,096 input + 1,824 CallState + 128 headers + 320 Detail header and stack + 16,384 Detail rows + 512 pool + 4,096 old value + 8,192 new value = 35,552. Commit leaves 29,376. Export keeps 21,696 output and adds 32,068 PB. One-shot releases 16,448 Detail and 4,096 input first, reducing peak by 24.7%. Of 587 requests, 24 are Decode, two render and 561 the PB proxy. Requested bytes total 108,396. With Detail off, Decode plus PB peaks at 40,900. The PB share is model-dependent.

Across all probes the largest keep and one-shot peaks are 83,476 and 62,932 at RegistrationAccept probe 30. One-shot improves 1,464 rows and ties 984. For four simultaneous probe 0 RegistrationAccept peaks sharing G, keep costs 735,396 and one-shot 653,220. Retained handles outside those four calls are extra. Summing 58 independent peak values would not describe a single sequential call.

**Reading the ledger.** `decode_cause` labels the first largest overlap as x (value), b (byte pool) or d (Detail). `export_B` and `after_once` are live bytes during export with and without the optional owners. `packed_words` excludes spare capacity. Subtract 64 from `detail_B` for allocated row capacity. `page_req`, `seed_req` and `loan_req` cover the full pipeline including PB. The same output and PB are retained in the policy comparisons. None of the rows includes a second serialization bridge.

**Where to optimize first.** Across the 58 probe 0 roots the 3,404 requests consist of 362 core, 263 additional capture, 116 render and 2,663 PB proxy requests. Keeping only the completed dump avoids that last group when no PB is required. If the caller needs PB, compare the direct binding with its actual generated-class allocation trace. Do not introduce another internal PB tree to improve a proxy. Keep input lifetime, reservation failures and the selected class implementation visible in the comparison.

#### Which optimizations survive composition?

**Duplicate storage.** For 58 message roots at probe 0, 3,962 live value words occupy 31,696 of 42,816 reserved bytes excluding headers. Payload pools reserve 3,824 for 2,985 bytes. The other 11,120 and 839 bytes are slack. Distinguish slack from the 2,981 potential identity copies (`dup_B`), four repacked octets and the independent PB payload copy of 2,985. Detail stores coordinates and pins the input once. It does not allocate another raw packet. The PB structure represents the same effective data for an independent mutable consumer. Defer export if the consumer only requests a dump.

| Variant versus eight-unit growth | 58 roots · probe 0 | Counterexample or condition |
|---|---|---|
| `seed` · start X and Detail at 16 units | Requests 3,404 → 3,311. Requested bytes 648,449 → 641,281. | One-shot peak grows on 70 of 2,448 shapes. |
| `page` · page Detail after 64 rows | Requests 3,404 → 3,450. Requested bytes 648,449 → 557,281. | Decode peak falls in 808, ties in 1,613 and rises in 27. ServiceAccept probe 0 rises from 9,088 to 9,120. |
| `loan` · lend every checked field, keep the TV-1 pool | Requests 3,404 → 3,290. | One-shot peak rises in 527 cases. RegistrationAccept probe 0 saves 496 pool bytes but retains 4,096 input bytes, raising 62,596 to 66,196. |

Each variant changes one assumption. Page growth keeps the first 64 rows in place once full. Append fixed 1,024-byte pages and allocate a directory only for subsequent pages, starting with four eight-byte entries and doubling before adding each page that needs growth. A moving directory still needs overlap. The loan case assumes independent admission to keep the input for the life of X. `loan_ret` is the retained core including any such pin. Keep the contiguous table as baseline. Prefer explicit lifetime selection to a global change in page size or ownership.

**Sensitivity and reverse path.** For RegistrationAccept probe 0, halving or doubling only PB structure changes the one-shot peak to 54,040 or 94,220. A 65,536-byte input backing changes it to 115,480. Doubling frame price and adding 16 R rows raises the Detail Decode peak to 37,376. For an independent Encode stress case, keep the supplied PB, reuse one call slab and assume private import follows the core allocation schedule without I. After import hold X and C plus a 4,096-byte writer and an equally sized coverage mask. `encode_peak` = P + max(core_peak − I, core_ret + C + 8,192). Add two requests and 8,192 requested bytes to core totals. The example reaches 50,916 and 17 requests. This scenario assumes a writable value of matching shape. It cannot establish send admissibility, encoded length or an actual measurement schedule.

**Revision boundary.** Reuse the [#39 guarded and recovery audit](https://github.com/odango-chan/jiesheng-codec/blob/b5f4ae662d3b124b04a8202c76fae79a04534717/docs/validation/nas/nas-schema-mapping.md#guarded-review) and [updated tail decisions](https://github.com/odango-chan/jiesheng-codec/blob/b5f4ae662d3b124b04a8202c76fae79a04534717/docs/validation/nas/nas-schema-mapping.md#tail-acceptance). Preserve the distinction between an absent IPHC container and an explicit empty one, and between an absent ECS indicator and explicit zero. Do not charge or allocate a fictitious child on a disabled path. The 190,482 prefix intervals in that review concern declaration projections. Dynamic rereads, delegate settlement and recovery still need complete traces. A physical saving never establishes logical budget equivalence by itself.

<a id="freeze-witness"></a>

### 6.9 Which facts must survive execution? · #44

[Draft #39, NAS exit review](https://github.com/odango-chan/jiesheng-codec/blob/835d9cc4d717397ade9f338fc090f4763901ca65/docs/validation/nas/nas-schema-mapping.md#phase3-exit) supplies the requirements and P03 intervals. The following local checks challenge [the Rust boundary](../../runtime/rust-runtime.md#freeze-review). They add no protocol disposition and do not execute a codec.

**§9.11.3.39.** In one PayloadContainer apply AtMostOne to event_notification, multiple_payloads and payload_content. 4 of 8 Boolean masks pass, including all absent. Two members in different containers never constitute a pair here. Keep the C4 type decision separate. Missing evidence cannot select a default.

**§9.11.2.10.** Let A = 0040, B = 0070 and O = another completely framed parameter type. In one container every A must have an immediate successor B. B alone passes. Compare each adjacent pair and the last key, or remember the pending A and its position until the next key or end. The latter is equivalent because the only unresolved obligation after a valid prefix concerns its final A. Receive uses physical order before local ignores. Send uses emitted order. Never pair across a container end.

For each length n enumerate all 3ⁿ words and for each word all 2ⁿ subsequence masks. Compare the predicate on the original with the same predicate after filtering. False acceptance drops O in AOB. False rejection drops B in AB. These are adversarial masks for a local predicate. Neither skip authority, message acceptance nor traffic frequency follows from them.

| n | Words | Pass before filtering | Word × mask | False accept | False reject |
|---|---:|---:|---:|---:|---:|
| 0 | 1 | 1 | 1 | 0 | 0 |
| 1 | 3 | 2 | 6 | 1 | 0 |
| 2 | 9 | 5 | 36 | 7 | 1 |
| 3 | 27 | 12 | 216 | 49 | 7 |
| 4 | 81 | 29 | 1,296 | 320 | 44 |
| Σ | 121 | 49 | 1,555 | 377 | 52 |

The 429 differences rule out relying on filtered X or PB alone. Carry the required state with the owning CallState even with Detail disabled. Bind rule, direction, scope, projection, check point, arbitration and disposition to the original use. Reverse-map each scheduled check. A pending-key optimization must also preserve probe and refusal order.

**P03 · §9.11.3.30.** Place `02 01 61 07 00 00 F1 10 00 00 01` at octet 3. With parent end 14, field 2 occupies [4,6), field 3 starts at its return point 6 and field 4 occupies [7,14). Derive 02 and 07 on send. Changing 07 to 08 requests end 15. Given valid prior facts and adequate budget, predict OutOfRegion at bit 112 with input end 15, TruncatedInput at bit 112 with input end 14. Deny the read of field 3 instead and the failure is ResourceExhausted at bit 48 before learning 08. Do not enter field 4. These are [contract predictions](../../language/semantic-contracts.md#fault-contract) beyond the interval witness. TAI execution and emission remain unverified.

**[P07 and exit checks](https://github.com/odango-chan/jiesheng-codec/blob/835d9cc4d717397ade9f338fc090f4763901ca65/docs/validation/nas/nas-schema-mapping.md#p07-exit) · #39 evidence · [7760673d](https://github.com/odango-chan/jiesheng-codec/blob/7760673deaf01b502dcc8af2e20b206e9cf91c7b/experiments/poc/phase3/exit_checks.py).** The [fixture run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52908920063) passed. The NAS candidate descriptor pin changed from `bd695b52…` to `28433c31…`. Do not reuse the old plan by type name. Keep the earlier counts above tied to their own inputs.

- PayloadContainer has 12 guard bindings, three each in ControlPlaneServiceRequest, DlNasTransport, RegistrationRequest and UlNasTransport. On 4 × 19 × 8 = 608 cases, 192 with unavailable evidence cannot select, 52 select consistently and 364 contradict selection. For usable types 10, 15 and the remainder the required masks are 1, 2 and 4 respectively. Exclude 0, 13 and 14 before testing the complement. No all-absent success follows from mutual exclusion.
- AA uses four receive symbols and three send symbols through length 4. The adjacent test admits 156 of 341 and 49 of 121 respectively. These alphabets differ from the masked experiment. Neither result establishes the actual placement of the check relative to recovery.
- [P07 framing](https://github.com/odango-chan/jiesheng-codec/blob/7760673deaf01b502dcc8af2e20b206e9cf91c7b/experiments/poc/phase3/a4_acceptance.py) distinguishes Registration Accept 7D/01 value length 12–1,784 from Configuration Update 78 length 0–1,784. Add 3 for each inner or standalone TLV header. Only 78 carries an explicit empty value for deletion here. Preserve its distinction from absence without applying procedure state. Reject an empty 01 on send. The three P07 value segments span 1–100, 1–8 and 7–112 octets plus three single-octet prefixes. Thus one entry takes 12–223. Check 26 strict truncations across two origins. The 3,572 framing comparisons cover lengths 0 through 1,785 at both sites. A fit cannot validate a child body.
- The initial 1,597 recovery cases omitted 01. The [18 additional cases](https://github.com/odango-chan/jiesheng-codec/blob/7760673deaf01b502dcc8af2e20b206e9cf91c7b/experiments/poc/phase3/prefix_review.py) give 12 handoffs to 4B and 6 escalations on 7E. Keep the 459 refusal thresholds and 192 action rollbacks in this separate projection. In a bounded 7D, `01(0), 01(13), 03` retains only 03 in the framing projection. The malformed first 01 counts as seen. The second is a duplicate. Keep physical history, effective X and the outer successor distinct. Verify this against the complete plan before acceptance.

**Other scope restrictions.** Bind Relay LV 21–255 without probing LV-E. Type 11 m3 without valid route 24 remains unsupported for send. Cause 94 cannot supply it. Bind delegate versions and any domain affecting a branch or width. Receiving IPHC type alone or explicit ECS zero grants no automatic send permission.

**Restricted cuts.** For PFPI=1 with no independent endpoint, require the preceding QFI evidence first. Truncated `00 01 03` cannot be classified by a later unsupported cut. Stop at an unknown packet-filter component after its type if no boundary is authorized. Do not swallow the remainder or disable supported siblings. Keep [NEWNAS OI-01–07](https://github.com/odango-chan/jiesheng-codec/blob/835d9cc4d717397ade9f338fc090f4763901ca65/docs/validation/newnas/newnas-schema-mapping.md#phase3-exit) separate. In particular L=6 with present empty payload differs from absence, and a bounded single-entry handoff cannot authorize reassembly or NAS recovery.

<a id="public-api-cases"></a>

### 6.10 What must a generated object preserve? · #44

**Acceptance examples for the [proposed API](../../runtime/rust-runtime.md#public-api).** Retain the fixed v8 evidence in §6.1–6.2 separately from the [P07 revision](#freeze-witness). The following are expected observations. No generated class or installed wheel was exercised.

**Entry counterexample.** [#39 at 222ac3c2](https://github.com/odango-chan/jiesheng-codec/blob/222ac3c2045eb2ab67a5f594ab9471e4dfa0c93e/experiments/poc/phase3/support_scope.py) joins declared requirements to use paths and distinguishes 123 NAS handoff sites from 115 delegation rules. The [fixture check](https://github.com/odango-chan/jiesheng-codec/actions/runs/52912395365) verifies those links. Select a generated IE class known only as a library seed. A valid descriptor and a path in this inventory still confer no public Encode root. Require a bound entry. For a shared delegated type, report the invoking path in the public diagnostic rather than a shared rule alone. The join supplies traceability, not execution evidence.

| Input or action | Expected observation | Counterexample to reject |
|---|---|---|
| [ABBA excerpt](../../runtime/rust-runtime.md#formatted-output) with two content octets. Export two editable objects and change one to three octets within its admitted domain. | The original L at bits [32,40) stays 2. The second object remains unchanged. For a derived length without assertion the new measure is 3. | Recompute the old dump from edited PB or silently carry 2 into its new assertions. |
| §6.1 list 47 under the same selector, absent versus present empty | Keep both states through a presence-bearing container. The AP case with an active zero length still emits its length. | A bare repeated field collapses 36 structural projections to 34. Reject that binding if both states are promised. |
| P07, received `78 00 00` versus omitted 78 | Preserve explicit empty versus absent. An editor must retain this distinction. | Import the same empty list into 7D/01 and send it as deletion. Reject that send. |
| Bounded 7D with `01(0), 01(13), 03` under §6.9 | Only 03 survives the framing projection. Preserve required recovery facts independently. With approved evidence the detailed view can distinguish both 01 occurrences. | Recreate the lost physical list from PB or restore a duplicate after editing. |

**Why H matters.** In a synthetic Checked length slot vary the derived state and assertion independently. Assume a valid carrier, adequate budget and no earlier fault. A dash denotes absence. The table gives the local decision under [§4.4.1](../../language/semantic-contracts.md#value-bridge). It does not assign this role to an existing NAS field.

| Derived length / H | – | 0 | 2 | 3 |
|---|---|---|---|---|
| Inactive | No write | InvalidStructuredValue | InvalidStructuredValue | InvalidStructuredValue |
| 0 | 0 | 0 | InvalidLength | InvalidLength |
| 2 | 2 | InvalidLength | 2 | InvalidLength |
| 3 | 3 | InvalidLength | InvalidLength | 3 |

7 cells succeed, including the inactive no-write case. 6 yield InvalidLength and 3 InvalidStructuredValue. Erasing all H flips 9 decisions. Treating only explicit zero as absent flips 3. Repeat the same cells with a denial immediately before comparison. If no earlier fault is established, that refusal wins. This matrix checks the local relation only. It does not establish that all cells are reachable in any single message.

<a id="import-order-cases"></a>

#### Direct import and first refusal · #44

Reuse the 16 cells above and the reviewed [Edition 2023 cohort](#editions-presence). The following are local Encode expectations for the [direct bridge](../../runtime/rust-runtime.md#direct-import), subject to the stated parent and earlier decisions. Generated PB observations alone cannot establish these outcomes.

| Inputs varied at a fixed parent and index | Expected scheduled decision |
|---|---|
| [Delay entry](../../../../examples/NAS/nas_5gsm_ies.proto#L1285-L1293) with a valid delay, both flags explicitly false, absent packet filters and empty QFIs. Compare missing tag 4 with `number_of_qfis = 0`. | The [guard](../../../../examples/NAS/nas_rules.proto#L1267-L1306) disables the count. Absence gives no assertion and no write. Explicit zero is Checked and must reach the comparison as Present(0), giving InvalidStructuredValue if no earlier refusal. This uses PFPI false and makes no assumption about the active empty list. |
| [VLAN component](../../../../examples/NAS/nas_5gsm_ies.proto#L779-L782) with both flags false and DEI absent. Omit PCP, then submit `pcp = 0`. | PCP is ordinary Input in X. Preserve the submitted zero. Only the second input violates this [biconditional](../../../../examples/NAS/nas_rules.proto#L1598-L1612). Never erase an inactive submission or turn it into a Checked assertion. |
| Synthetic measured length 3 and Checked assertion 2. Deny the last required precharge before the comparison, then grant it with other limits sufficient. | First report ResourceExhausted at the earlier action with the original paid prefix. Only the second execution reaches InvalidLength. Neither publishes bytes. |
| Fresh [typed-only send](../../runtime/rust-runtime.md#typed-send) with the same admitted independent content as a new PB with no assertions. | Both start with empty H. Compare the core outcome under the same policy and core budget. An extra assertion key on the closed typed input fails shape checking, even for zero. |

<a id="format-cases"></a>

### 6.11 Display boundaries · #43 / #44

Use the [complete NAS fixture](../../runtime/rust-runtime.md#format-nas) from the fixed [AuthenticationRequest](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto) and [IE declarations](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto). Keep the three absent optionals in the value but give them no wire row. The two independent nibbles at octet 1 return 0. In octet 3, the high nibble is spare, bit 28 is false and [29,32) is 7. The LV length 2 owns [32,40). The child value alone owns [40,56). Neither the aggregate V nor the enclosing key adds coverage. As the [pinned IE](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto#L4823) records, 7 is reserved for this network-to-UE message and TSC is inapplicable. The five display controls preserve raw positions only. Exclude them from protocol success counts.

| Change | Expected result for review |
|---|---|
| Change the hidden low nibble between two admitted values. Keep the split visible. | Identical public rows under [§26.4](../../runtime/rust-runtime.md#format-contract), no raw cell or numeric alias. Hide the split too and require a single concealed group. |
| Delete the last octet of the mandatory ABBA value. | With adequate core budget, truncation at bit 48. No snapshot or dump even if capture would fit. |
| Insert the `ng_ksi` header after the high nibble, then hide the low nibble. | Keep octet 3 active. The first hex cell must be `XX` before either hidden row is written. The high mask is `0000----`, followed by `----?---` and `-----???`. No copied raw number or leaked label value. |
| Give the [hierarchical dump](../../runtime/rust-runtime.md#dump-nas) 591, 592 and 593 output bytes after complete capture. | Only 591 is limited. At 592 and 593 return the exact same 592-byte body. The flat draft's 404 bytes cannot be used for this decision. |
| Reuse the [bounded QoS recovery](../../runtime/rust-runtime.md#formatted-output) under its own scope. | Keep first fault 84, evidence end 88 and resume 96 distinct. No rolled-back child or invented value in the gap. Never attach the event to AuthenticationRequest. |

These cases use [the existing obligations](../../verification/formal-verification.md#format-proof). The fixture fixes a display projection, not the complete NAS acceptance domain.

<a id="binding-cases"></a>

### 6.12 SKILL Python with the NAS Schema · #13 / #44

Apply the [binding review](../../repository/repository-architecture.md#python-rust-binding) to the existing single-root example. Record [evidence](../../verification/formal-verification.md#binding-proof) by revision. These are expected results, pending installed and host tests.

| Action | Expected observation |
|---|---|
| Associate the generated NAS modules with a SKILL Python workspace. Select `nas_5gmm_pb2.AuthenticationRequest`. | Resolve the class in the active environment. Both direct construction and `decoded.to_pb(AuthenticationRequest)` expose `abba.value` and `ng_ksi.nas_key_set_identifier`. Jump from the latter field to its declaring Python symbol. Reject `abba.vlaue` statically. |
| Substitute a stale stub, then a same-name incompatible generated class. | The first can misdirect navigation even if decoding succeeds. The second must fail binding even if completion looks correct. Check the exact field number and imported type. |
| Read an absent `authentication_parameter_rand` child. Compare explicit presence before and after merely reading it. | A default accessor does not establish presence. Check selected empty and omitted alternatives separately from NAS legality. Reuse the 638 simulated pairs in §6.2 and the 36 → 34 projection in §6.10. |
| Reuse the 16 assertion cells in §6.10, the ABBA edit and a retained child after releasing Codec. | Detect 9 changed decisions if H is erased and 3 if only explicit zero disappears. The old dump still reads length 2 after editing one export to length 3. Check the surviving owner and release after the last child. |

The U1 comparisons (14,017 Decode and 1,957 Encode) and historical Pyright / Buf evidence cover their own artifacts. They cannot establish current SKILL Studio behavior, GIL safety or wheel conformance.

<a id="descriptor-cases"></a>

### 6.13 What crosses the PB boundary · #13 / #14 / #44

**Source inspection and model arithmetic.** Compare the [reader candidates](../../repository/repository-architecture.md#descriptor-review) under the [same verification plan](../../verification/formal-verification.md#descriptor-proof). Reuse the scoped #7 decision. The counts in sections 6.1–6.12 retain their original revisions. Keep the v8 snapshot, the [joint author candidate](#joint-nas) and the [#39 generation path](https://github.com/odango-chan/jiesheng-codec/blob/a3561bf5e01bfa77fcb71779a4722d547c0aeb0c/experiments/poc/nas-rc1/build.py) distinct. Do not promote a generated inventory to an executable root.

| Input | Independent expectation | Negative control |
|---|---|---|
| [NAS v8](../../../../tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto) and [NEWNAS](../../../../tests/fixtures/upstream/NEWNAS/nascodec/v1/nas_options.proto) | NAS declares 52210 on files, 52211 / 52212 / 52214 / 52215 on messages and 52213 on fields. NEWNAS shares 52210–52214. Verify each closure in isolation. | A shared number or module path does not identify a revision. Never resolve a missing definition from a previously loaded profile. |
| [AuthenticationRequest](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto) | Compare message code 86 and fields `ng_ksi` 5, `abba` 7 and `authentication_parameter_rand` 8. Resolve the ABBA use and its leaf separately. | Retaining the field numbers while dropping 52213 loses framing. Successful construction of the Python message cannot detect this loss. |
| [RC1 generation](../../../../experiments/poc/nas-rc1/build.py) and [core vocabulary](../../../../tests/fixtures/language/layered/core/options.proto) | File PROFILE 51012 selects the entry. Check MODULE 53210, BOUNDARY 53219, MESSAGE 53212 and field options COMPONENT 53213, M/O/C 53216–53218 and ordered SEND 53220. Compare the recorded 1,876 primary annotations, 20 SEND rows and 54 bare fields on that candidate. | Substitute snapshot options, drop a business import, collide M and O, or merge SEND rows. Compare each ordered occurrence and affected use. Bare fields alone do not imply corruption. |

**SKILL Python.** The reviewed `compile_set` passes `--include_imports` and `--python_out` with descriptor output. It does not request `--pyi_out` or `--include_source_info`. Its output alone cannot establish either stub delivery or source spans. Pair the generated import closure with stubs and check the [workspace cases](#binding-cases) against the selected entry, including the declaring symbol for `abba.value`. `FiveGsRegistrationType.for` collides with a Python keyword. Test name-based access and descriptor identity separately. Do not promise dot completion or a definition target for a string literal. Do not invent an alias or renumber the field. An optional Schema jump requires an independent source span.

#### Load and retention

The two historical inventories occupy 1,253,971 and 1,018,182 bytes. One redundant full copy adds that many payload bytes respectively. Their difference of 235,789 bytes is a revision difference, not a library saving. Neither size bounds an entry-specific closure or a reflection pool. Hold the §6.8 v8 scenario fixed. G = 402,836 and one retained inventory give 1,656,807 bytes. A second full copy makes 2,910,778 before indexes, pool, IR and Python. Two generations of G and one such inventory give 2,059,643. Do not add these mutually exclusive scenarios.

If only raw evidence keeps the input alive, compare retaining its entire capacity with the capacity of compacted disjoint ranges plus relocation metadata. During compaction both may coexist. If the caller keeps the same backing anyway, a retained slice adds no backing while lifetimes overlap. Measure class tables and Python module descriptors even after releasing the Rust pool.

**Index sensitivity.** For the author candidate, price only the 1,876 + 20 top-level field option occurrences. With a shared file owner and interned paths, six checked 32-bit words per occurrence (path ID, ordinal, field number, wire type, offset, length) cost 1,896 × 24 = 45,504 bytes. With 64-bit offsets and lengths the same six fields cost 60,672 bytes at a 32-byte stride. This excludes nested records, paths, imports, file and message options, padding beyond that stride and vector slack. A single exact reservation would take one request if the count were known. Neither a count pass nor the full index is free. Account for both or grow under a checked cap. These sizes describe the proposed auxiliary table, not a crate layout.

#### Recalculation of 2,448 structural probes

Recompute each unique `(scope,root,probe)` in the [v8 ledger](runtime-lifetime-v8.csv). Use the reusable view schedule. In bytes let B = decode_ret + out_B, P = pb_B and H₀ = max(decode_peak, render). All 2,448 rows satisfy export_B = B + P and keep_peak = max(H₀, B + P). For sensitivity only, price a temporary Rust dynamic graph Q at P with pb_req requests. Price one exact PB transport buffer W at ceil(P / 4) with one request. W is an assumed footprint independent of NAS length. It is not a measured serialization size. No growth or backend scratch is included.

| Schedule | Export peak term, also compare H₀ | Higher than direct | Max increase in bytes |
|---|---|---:|---:|
| Direct | B + P | 0 | 0 |
| Release Q before Python parse | B + W + max(Q,P) | 1,813 | 8,077 |
| Retain Q until delivery | B + W + Q + P | 2,385 | 40,385 |
| Release Q early but keep two copies of W through parse | B + 2W + max(Q,P) | 2,297 | 16,154 |

| Message · probe 0 | Direct | Early | Late | Two buffers | Requests, direct / one buffer / two buffers |
|---|---:|---:|---:|---:|---:|
| AuthenticationReject | 5,360 | 5,360 | 5,492 | 5,360 | 13 / 19 / 20 |
| AuthenticationRequest | 6,592 | 6,784 | 7,552 | 6,976 | 29 / 46 / 47 |
| RegistrationAccept | 83,140 | 91,157 | 123,225 | 99,174 | 587 / 1,149 / 1,150 |

For the 58 message roots at probe 0, sum requests per independent run. Direct uses 3,404. Adding pb_req and one request per run gives 6,125. A second buffer gives 6,183. The extra full buffer copy totals 40,337 modeled bytes. Early release changes overlap, not request count. AuthenticationReject shows a higher request count can leave the peak unchanged. Different Q, W or Python allocation policies can change the ranking. No timing or target allocation claim follows.

<a id="capture-cost"></a>

### 6.14 Decode without a PB export · #43 / #44

Compare [one Decode with optional evidence](../../runtime/rust-runtime.md#capture-choice). For each §6.8 row use core_peak for off, decode_peak for wire, and max(decode_peak, render) for wire followed by a dump. Do not use off_peak, which includes PB export. Count core_req, decode_req and decode_req + 2 requests respectively. Count cumulative requested bytes as core_alloc, decode_alloc and decode_alloc + sort_B + out_B. Reuse the same input and capacity assumptions.

| Probe 0 | Off peak (bytes) | Wire peak | Wire plus dump peak | Requests in order |
|---|---:|---:|---:|---|
| AuthenticationReject | 4,880 | 5,360 | 5,360 | 3 / 6 / 8 |
| AuthenticationRequest | 5,248 | 5,872 | 5,960 | 7 / 11 / 13 |
| RegistrationRequest | 11,440 | 19,824 | 32,476 | 13 / 21 / 23 |
| RegistrationAccept | 18,848 | 35,552 | 54,040 | 15 / 24 / 26 |

For 58 independent message roots at probe 0 the respective totals are 362 / 625 / 741 requests and 120,384 / 344,000 / 487,144 cumulative bytes. Across all 2,448 probes capture raises the modeled peak in 2,448 cases. Rendering raises it further in 820. Under the same copying policy, retaining only detail after commit costs core_ret + detail_B. Wire adds the 4,096-byte backing if otherwise releasable. For RegistrationAccept at probe 0 these retained sizes are 8,832 for off, 25,280 for detail and 29,376 for wire. A backing already pinned by X or R must not be counted twice.

These projections exclude shared G, interpreter delivery and any PB. The document buffer remains the §6.8 stress assumption. No actual dump size, value-only rendering time or throughput is inferred. Compare identical output demands when testing dispatch overhead. The figures support avoiding unnecessary capture. They do not establish a second public entry is faster.

<a id="single-view-cost"></a>

### 6.15 Is it cheaper to prepare a single document while decoding? · #44

**Paired capacity study.** Compare [A and B](../../runtime/rust-runtime.md#single-view) for the same single document. No PB, second decode, reusable result or external stream. A builds the normal result privately. B holds only required facts and private output. The two must deliver the same observations. [Qualification](../../verification/formal-verification.md#single-view-proof) remains open. Use §6.3's NAS 2.4.0 v8 inventory of 461 definitions and 1,930 declarations. The 1,921 wire declarations expand to 5,946 paths. This is a storage study of the original shapes, without extending #7 admission.

Join [lifetime](runtime-lifetime-v8.csv), [detail](detail-storage-v8.csv), [builder](value-builder-v8.csv), [values](value-storage-v8.csv) and [payload](value-payload-probes-v8.csv) by `(scope,root,probe)`. Each table contributes 2,448 unique matching rows. There are 2,418 probes for 58 message roots and 30 for 6 extra roots. The probes weight branch-rich structures heavily. Use probe 0 separately to count each message root once. Never interpret counts as traffic frequencies, passing executions or proven fast paths.

#### Fixed output capacity · bytes

Use §6.8 inputs. I = 4,096, C = call_B = 384 + 96d, S = 16(d + 1), N = occ, P = pieces. Reserve one output of W = 32P bytes for dump. Use an independent V = 32N for a value-only document. Both are stress prices. They predict neither escaped JSON size nor actual dump length. The 592-byte §6.11 example is a separate input. Keep the 128-byte inline allowance for result state and mandatory observations on both paths. No extra diagnostic rows here. Exclude the shared plan, allocator overhead and final Python conversion equally.

| Route | Native peak | Heap requests | Cumulative requested bytes |
|---|---|---|---|
| A · dump | max(decode_peak, decode_ret + S + 4P + W) | decode_req + 2 | decode_alloc + S + 4P + W |
| A · value | max(core_peak, core_ret + S + V) | core_req + 2 | core_alloc + S + V |
| B · dump | I + C + 128 + 3S + W + F | 3 | C − 384 + 3S + W + F |
| B · value | I + C + 128 + 3S + V + F | 3 | C − 384 + 3S + V + F |

B reserves one frame block, one combined scratch block and one output. Its 3S prices 16 bytes of rendering state and 32 bytes of checkpoints per level including the root allowance. F is any extra live fact, pending run, edit log or ordering storage outside those blocks' base sizes. In this sensitivity test it is reserved with scratch. A separate F block adds a request when nonempty. F = 0 assumes all residual needs fit, emission order is final and no complete secondary table is needed. F = 16N or 32N tests one extra record per occurrence. None is a safety bound. The probe sizes are known to the analyst. A live decoder cannot assume them in advance.

| Dump · probe 0 | A | B, F = 0 | B, F = 16N | A − B at F = 0 | Requests A / B |
|---|---:|---:|---:|---:|---:|
| SecurityModeReject | 5,104 | 5,136 | 5,248 | −32 | 6 / 3 |
| AuthenticationRequest | 5,960 | 5,648 | 5,920 | 312 | 13 / 3 |
| RegistrationRequest | 32,476 | 19,456 | 25,440 | 13,020 | 23 / 3 |
| RegistrationAccept | 54,040 | 28,512 | 41,040 | 25,528 | 26 / 3 |

B saves peak memory exactly when F is below the difference in that row. For RegistrationAccept, 4,096 + 1,824 + 128 + 768 + 21,696 = 28,512. Keeping 783 extra 32-byte records raises it to 53,568. Only 472 bytes remain before parity. For AuthenticationRequest, 17 such records already make B larger. SecurityModeReject loses even with F = 0.

| Scenario | B lower / equal / higher across 2,448 | Same comparison on 58 roots · probe 0 |
|---|---:|---:|
| Dump, F = 0 | 2,273 / 77 / 98 | 50 / 5 / 3 |
| Dump, F = 16N | 1,063 / 0 / 1,385 | 27 / 0 / 31 |
| Dump, F = 32N | 570 / 2 / 1,876 | 13 / 0 / 45 |
| Dump, both grow, F = 0 | 1,184 / 0 / 1,264 | 32 / 0 / 26 |
| Value, A releases I, F = 0 | 33 / 0 / 2,415 | 1 / 0 / 57 |
| Value, A also retains I, F = 0 | 520 / 0 / 1,928 | 8 / 0 / 50 |

**Why the reversal?** A can render values after releasing C and, if no dependency remains, I. For the retained variant add I only to A's render term. RegistrationRequest yields 16,576 or 20,672 versus B's 17,632. In a synchronous Python call with a live caller buffer the retained variant matters. Neither value path needs Detail. Detailed JSON and trees can require several pending sections. Do not reuse the dump savings for them.

#### Growth and performance

Let both dump buffers start at 256 bytes and double until capacity L covers W. During the final move replace W in the peak formula with L plus L/2 if growth occurred, otherwise L. Replace the single output request with 1 + log₂(L/256) requests totaling 2L − 256 bytes. This assumes old and new buffers coexist and all other stated storage is live. RegistrationAccept now peaks at 81,496 versus 55,968 with 33 versus 10 requests. Comparing growing B with fixed A instead gives 55,968 versus 54,040. A smaller model can lose to a better reservation schedule.

| 58 roots · independent runs at probe 0 | Requests A / B | Cumulative bytes A / B |
|---|---:|---:|
| Dump, fixed, F = 0 | 741 / 174 | 487,144 / 172,544 |
| Dump, fixed, F = 16N | 741 / 174 | 487,144 / 236,768 |
| Dump, both grow, F = 0 | 868 / 301 | 693,160 / 378,560 |
| Value, fixed, F = 0 | 478 / 174 | 255,104 / 179,328 |

The 58 runs contain 3,962 packed value words, 2,985 priced payload bytes and 4,014 + 3,802 − 2,662 = 5,154 packed evidence rows. B can remove some writes and rereads. It still parses the same fields and formats the same authorized bytes. Checkpointing, branch checks, field buffering, coverage and discarded rendering on late failure can dominate. In the growth scenario the old capacities sum to 156,416 bytes per route across the runs. This is copy exposure if every full old buffer moves, not an observed copy count. No throughput or latency follows from fewer requests.

**Eligibility is separate.** Group the 669 [message sites](schema-fields-v8.csv) by the first component of field_path. The 365 OPTIONAL_IE sites touch 39 roots. At probe 0, all 39 show a lower fixed dump peak at F = 0, only 24 at F = 16N and 28 under doubling at F = 0. The 35 four-bit identifiers and 30 message sites marked EXECUTABLE each touch 12 roots, with possible overlap. These are review flags. They say nothing about all nested uses or whether a given input reaches the site. Reuse §6.5's late `CipheringDataSet` decision, §6.11's shared byte and recovery, and the [#8 handoff](https://github.com/odango-chan/jiesheng-codec/pull/45) on ordered probes and charged rollback. Require last-reader evidence per use before enabling B.

<a id="last-reader-cost"></a>

### 6.16 Which facts must survive the next field? · #43 / #44

**Static interval study.** Replace the uniform per-occurrence allowance in [§6.15](#single-view-cost) with three explicit retention schedules. Keep the same v8 shapes, native byte prices and single dump request. The result is the minimum number of interchangeable slots for each specified interval set. A real decoder may use packed flags or need larger records and longer lifetimes. These are neither RC1 execution traces nor safe allocation limits. [Runtime decision](../../runtime/rust-runtime.md#last-reader) · [Verification](../../verification/formal-verification.md#last-reader-proof).

#### Inputs and filters

- Use the [field inventory](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/profileplan-fields.csv) in §6.3 declaration order to rebuild the 2,448 [lifetime probes](runtime-lifetime-v8.csv). Match `occ` on every row of the [detail ledger](detail-storage-v8.csv). Exclude the 9 storage declarations. The union reaches 1,921 wire declarations and 5,946 full paths. A repeated field contributes a list and one symbolic item when selected. The 58 messages and 6 extra roots remain separate.
- Join [expanded paths](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/dependency-paths-v8.csv) to [reads](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/dependency-reads-v8.csv) by edge. Of 1,190 paths, exclude 410 semantic-only and 3 encode-only reads. The remaining 777 include 739 value, 33 presence and 5 direction reads. Direction is an existing operation fact. Of the 777, 710 are earlier, 8 forward and 59 external by the source classification. No caller Context is required. The counting unit is an expanded operand.
- Match all 35 [CHOICE sources](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/choice-sources-v8.csv), 82 [length prefixes](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/length-boundary-v8.csv) and 28 [count sources](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/count-v8.csv). From the [bit pairs](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/bit-pairs-v8.csv) separate 1,034 shared field pairs, 214 mixed pairs and 2 fixed pairs. Both fields coexist in some probe for 1,028 of the 1,034. Absence of a witness for the other 6 does not prove exclusion. Keep the 39 overlap candidates outside simple mask sharing. They still need the original ownership and compatibility checks.

#### Reproduce the interval sets

Number successive events from zero. Open the owner, visit each non-storage field with distinct entry and exit events, recursively enclose the selected child, then close the owner. An omitted optional or list has entry and exit but no value record. At the first member of each real oneof, insert a group decision event for all members. Visit the selected member there and skip the other member declarations. Use the §6.3 branch and omission rules. The event numbers are synthetic order positions, never wire offsets.

| Reader | Retention interval in this model |
|---|---|
| Conditions | For a consumer in a visited owner, read at entry or at the shared choice decision. An unselected arm still has that decision marker. If a producer lies below an omitted branch use its nearest recorded ancestor as an absence marker. Hold the producer from exit to the reader. For a later source hold one pending check per consumer from the decision to the latest required source exit. |
| Tagged checks | Read at owner close. Also hold the target status from its field exit to that close. This includes the observed absence marker in a sparse probe. |
| Selector | Resolve the nearest named owner, including ancestors. Hold its field up to the group decision or defer the decision until the field exit. The local `$octet` discriminator has no separate cross-event slot. |
| Length and count | Keep each active prefix from exit until its declaring owner closes. This conservative choice covers child return and exit checks. A proved earlier release could shorten it. |
| Shared octet | For coexisting fields hold a mask from the earlier entry to the later exit. For mixed or fixed pairs reserve across the owner. Merge only by full owner occurrence and local carrier in this estimate. Verify actual origin equivalence before physical reuse. |

Use half-open intervals, freeing before allocating at the same event. Merge the uses of one fact key into its earliest start and latest end. Use full occurrence paths for field facts, separate keys for pending checks, decisions and masks. Ignore zero duration. A combined field slot assumes it can represent every required distinction. A missing producer cannot be inferred absent in production without independent boundary evidence.

- **H · facts.** Count simultaneous intervals above. A declaration-order sweep creates 50,194 merged intervals over all independent probes, including 20,557 masks. The largest simultaneous count is 13. A zero in 79 probes means no modeled cross-event fact, not zero CallState.
- **J · local release.** For each active root [OPTIONAL_IE](schema-fields-v8.csv) add one pending display slot at each active field entry in its subtree including itself, two for a list with one item. Release these slots at that IE's field exit. This assumes the entry can then be safely folded into private output. Take the peak jointly with H.
- **U · root release.** Keep the same display slots until root close. This stresses unresolved ordering or policy. Neither schedule prices arbitrary text copies, repeated multiplicity, an unbounded delegate or hidden prefixes. Do not add the separate maxima of H and the pending queue.

#### Checks and witnesses

Reverse only the root OPTIONAL_IE positions among themselves. Keep each subtree intact and all other positions fixed. Use this as an order perturbation with the same §6.15 baseline, without claiming legal wire order. H changes in 562 probes (42 higher, 520 lower), J in 570 and U in 711. RegistrationRequest probe 0 moves from 7 / 82 / 346 to 8 / 87 / 346. For each order and set, sort by start and assign the first reusable slot. All 2 × 2,448 × 3 = 14,688 counts agree with event sweeps. This checks packing on the constructed intervals only. It cannot detect missing readers.

Across the declaration-order probes the 772 non-direction operand paths produce 29,257 modeled reads in visited owners, with unselected-arm decision markers included. Of these, 528 have a later source. Grouping by waiting consumer leaves 522 pending checks in 522 probes. A short wait may still need the earlier operand, a retained input slice or its decision summary. The slot price assumes those fit or are already accounted for.

- **RegistrationAccept · 0.** Of 229 merged intervals, 13 first overlap at event 630 inside `sor_transparent_container`. Four condition facts (`clglsi`, `time_ind`, `laii`, `lvii`), three lengths and six masks are live. The largest IE holds 215 display records. J is 224, below 13 + 215. With 772 optional records U reaches 773, below 13 + 772.
- **EcsAddress · 0.** Two later reads share one pending `information_indicators` check [50,89) up to `ecs_supported_plmns_information_list` exit. The pending `additional_context_parameters_type` in PduSessionModificationRequest probe 0 lasts [216,219). The need for an independent parse boundary survives both short and long waits.
- **AuthenticationRequest · 0.** Parent carrier 4 [9,18) and `ng_ksi` carrier 1 [11,14) cost two keys. Local carrier numbers alone cannot establish physical identity. Test split origins and shared visibility before coalescing.

#### Incremental dump cost

Set F = 16q bytes over B₀ from §6.15. For example, four 32-bit words could hold a tagged key, instance, payload or reference and undo index if all fit. Referents, overflow storage and unpriced readers need separate accounting. Charge every slot outside C and 3S here to expose sensitivity. In a concrete layout subtract any proven overlap once. Keep the entire private output. H prices facts alone assuming all other deferral fits. J and U are alternative total q values, never supplements to H. These prices do not transfer to JSON or trees.

| Declaration order · probe 0 | H / J / U | A bytes | B₀ bytes | B(J) bytes | B(U) bytes |
|---|---:|---:|---:|---:|---:|
| AuthenticationRequest | 2 / 2 / 6 | 5960 | 5648 | 5680 | 5744 |
| RegistrationRequest | 7 / 82 / 346 | 32476 | 19456 | 20768 | 24992 |
| RegistrationAccept | 13 / 224 / 773 | 54040 | 28512 | 32096 | 40880 |
| ConfigurationUpdateCommand | 7 / 38 / 468 | 40048 | 19424 | 20032 | 26912 |
| SecurityModeReject | 0 / 0 / 0 | 5104 | 5136 | 5136 | 5136 |
| PduSessionModificationRequest | 7 / 22 / 157 | 15860 | 11040 | 11392 | 13552 |
| PduSessionEstablishmentAccept | 9 / 44 / 168 | 21596 | 12384 | 13088 | 15072 |

**Reservation.** Exact q is hindsight. For each root take the maximum for each schedule over that root's probes and both orders. Apply that same amount to every probe of the root as Jmax or Umax. These are sampled envelopes. Unseen multiplicities, orders, recovery, diagnostics, width decisions or delegates may exceed them. Keep the fixed and 256-byte doubling models of §6.15. Each cell counts lower / equal / higher B peak relative to A over 2,448 probes.

| q | Fixed | Both grow |
|---|---:|---:|
| H | 2,073 / 59 / 316 | 1,066 / 10 / 1,372 |
| J | 1,183 / 55 / 1,210 | 963 / 51 / 1,434 |
| U | 1,140 / 7 / 1,301 | 923 / 3 / 1,522 |
| Jmax | 1,145 / 9 / 1,294 | 925 / 7 / 1,516 |
| Umax | 1,101 / 13 / 1,334 | 896 / 7 / 1,545 |

At 32 bytes per Jmax slot only 977 fixed or 897 growing cases improve. For RegistrationAccept probe 0 the 16-byte Jmax price saves 40.6% at fixed capacity. Its sparse S has A = 6,880, B₀ = 7,168, B(J = 1) = 7,184 and B(Jmax = 224) = 10,752. SecurityModeReject loses even with zero slots. Never select by an observed size after discarding facts.

**Allocation and work.** For 58 independent message probes 0, Jmax totals 1,327 slots and Umax 3,692. At 16 bytes each, co-reserving scratch gives the following totals. Separate nonempty scratch adds 45 requests to either B column. These are cumulative requests, not simultaneous bytes.

| Requests / bytes | A | B(Jmax) | B(Umax) |
|---|---:|---:|---:|
| Fixed | 741 / 487,144 | 174 / 193,776 | 174 / 231,616 |
| Both grow | 868 / 693,160 | 301 / 399,792 | 301 / 437,632 |

These probes still start 1,078 fact intervals and, for J or U, 3,353 pending display records. Releasing earlier may reuse capacity without removing a single write. Measure actual writes, repeated updates, copying, late discard and latency separately. A cheaper allocation profile does not establish throughput.

**Screening result.** At 16 bytes per Jmax slot, 13 of 58 message roots improve strictly across all their probes with fixed output. Only IdentityRequest, Notification and SecurityModeCommand also do so with growth. Each has just 3 probes. Minimum growth margins are 128, 128 and 660 bytes. Switching only those roots for probe 0 would lower 741 fixed requests to 719 and 487,144 bytes to 481,064. Test these small margins before adding complexity. No production route is authorized.

<details>
<summary>Root envelopes and minimum fixed / growing savings in bytes (58 messages, then 6 extra roots)</summary>

| Root | Probes | Hmax | Jmax | Umax | min A − B(Jmax) | min growing A − B(Jmax) |
|---|---:|---:|---:|---:|---:|---:|
| AuthenticationFailure | 3 | 0 | 2 | 2 | -64 | -200 |
| AuthenticationReject | 3 | 0 | 2 | 2 | 0 | -128 |
| AuthenticationRequest | 3 | 2 | 2 | 6 | 96 | -196 |
| AuthenticationResponse | 3 | 0 | 2 | 4 | 0 | -176 |
| AuthenticationResult | 3 | 2 | 6 | 8 | 32 | -260 |
| ConfigurationUpdateCommand | 34 | 7 | 38 | 473 | -864 | -992 |
| ConfigurationUpdateComplete | 3 | 0 | 0 | 0 | 64 | -64 |
| ControlPlaneServiceRequest | 5 | 8 | 28 | 119 | -480 | -960 |
| DeregistrationAcceptUeOriginating | 3 | 0 | 0 | 0 | 64 | -64 |
| DeregistrationAcceptUeTerminated | 3 | 0 | 0 | 0 | 64 | -64 |
| DeregistrationRequestUeOriginating | 30 | 3 | 3 | 4 | -44 | -44 |
| DeregistrationRequestUeTerminated | 5 | 9 | 40 | 113 | -672 | -1152 |
| DlNasTransport | 3 | 7 | 8 | 17 | -160 | -640 |
| FiveGmmStatus | 3 | 0 | 0 | 0 | -32 | -96 |
| FiveGsmStatus | 3 | 0 | 0 | 0 | -32 | -96 |
| IdentityRequest | 3 | 2 | 2 | 2 | 160 | 128 |
| IdentityResponse | 30 | 3 | 3 | 3 | -36 | -76 |
| NetworkSliceSpecificAuthenticationCommand | 3 | 0 | 0 | 0 | 0 | -168 |
| NetworkSliceSpecificAuthenticationComplete | 3 | 0 | 0 | 0 | 0 | -168 |
| NetworkSliceSpecificAuthenticationResult | 3 | 0 | 0 | 0 | 0 | -168 |
| Notification | 3 | 2 | 2 | 2 | 160 | 128 |
| NotificationResponse | 3 | 1 | 18 | 18 | -256 | -384 |
| PduSessionAuthenticationCommand | 130 | 4 | 24 | 24 | -400 | -1012 |
| PduSessionAuthenticationComplete | 130 | 4 | 24 | 24 | -400 | -1012 |
| PduSessionAuthenticationResult | 130 | 4 | 24 | 26 | -576 | -1020 |
| PduSessionEstablishmentAccept | 130 | 13 | 44 | 178 | -704 | -960 |
| PduSessionEstablishmentReject | 130 | 8 | 28 | 49 | -704 | -768 |
| PduSessionEstablishmentRequest | 130 | 4 | 24 | 99 | -608 | -704 |
| PduSessionModificationCommand | 130 | 12 | 42 | 199 | -992 | -1120 |
| PduSessionModificationCommandReject | 130 | 4 | 24 | 24 | -640 | -1032 |
| PduSessionModificationComplete | 130 | 4 | 24 | 26 | -576 | -1020 |
| PduSessionModificationReject | 130 | 7 | 27 | 33 | -688 | -752 |
| PduSessionModificationRequest | 130 | 12 | 42 | 191 | -992 | -1120 |
| PduSessionReleaseCommand | 130 | 7 | 27 | 45 | -688 | -752 |
| PduSessionReleaseComplete | 130 | 4 | 24 | 26 | -576 | -1028 |
| PduSessionReleaseReject | 130 | 4 | 24 | 24 | -640 | -1032 |
| PduSessionReleaseRequest | 130 | 4 | 24 | 26 | -576 | -1028 |
| RegistrationAccept | 34 | 13 | 224 | 778 | -3872 | -4288 |
| RegistrationComplete | 8 | 13 | 224 | 224 | -3968 | -4096 |
| RegistrationReject | 6 | 10 | 41 | 127 | -912 | -976 |
| RegistrationRequest | 34 | 8 | 87 | 351 | -1456 | -1776 |
| RelayAuthenticationRequest | 3 | 0 | 0 | 0 | 128 | -172 |
| RelayAuthenticationResponse | 3 | 0 | 0 | 0 | 128 | -172 |
| RelayKeyAccept | 3 | 0 | 2 | 2 | 64 | -148 |
| RelayKeyReject | 3 | 0 | 2 | 2 | -64 | -200 |
| RelayKeyRequest | 58 | 5 | 5 | 5 | -144 | -528 |
| RemoteUeReport | 8 | 10 | 30 | 54 | -608 | -736 |
| RemoteUeReportResponse | 3 | 0 | 0 | 0 | 64 | -64 |
| SecurityModeCommand | 3 | 4 | 8 | 21 | 704 | 660 |
| SecurityModeComplete | 30 | 3 | 28 | 57 | -480 | -608 |
| SecurityModeReject | 3 | 0 | 0 | 0 | -32 | -96 |
| SecurityProtected5gsNasMessage | 3 | 0 | 0 | 0 | 48 | -16 |
| ServiceAccept | 5 | 2 | 18 | 78 | -416 | -544 |
| ServiceLevelAuthenticationCommand | 34 | 2 | 2 | 2 | -192 | -512 |
| ServiceLevelAuthenticationComplete | 34 | 2 | 2 | 2 | -192 | -512 |
| ServiceReject | 5 | 9 | 40 | 111 | -896 | -960 |
| ServiceRequest | 30 | 3 | 21 | 76 | -272 | -340 |
| UlNasTransport | 3 | 7 | 11 | 35 | -208 | -688 |
| EcsAddress | 6 | 5 | 5 | 5 | -128 | -288 |
| IntraN1ModeNasTransparentContainer | 3 | 2 | 2 | 2 | -64 | -96 |
| N1ModeToS1ModeNasTransparentContainer | 3 | 0 | 0 | 0 | 160 | -64 |
| S1ModeToN1ModeNasTransparentContainer | 3 | 2 | 2 | 2 | -32 | -96 |
| TimeDuration | 3 | 0 | 0 | 0 | 176 | -48 |
| UeParametersUpdateTransparentContainer | 12 | 4 | 4 | 4 | -208 | -384 |

</details>

<a id="dump-release-cost"></a>

### 6.17 Retiring dump records without a root-sized arena · #43 / #44

**Question.** Can we reduce live records, then allocate only the storage reached? Compare these decisions separately under [§6.16](#last-reader-cost). Use the same 2,448 v8 probes, 1,921 wire declarations, 5,946 paths, two schedules and H fact intervals. Reproduced H, J and U for every row in both orders. [Design](../../runtime/rust-runtime.md#dump-release) · [Validation](../../verification/formal-verification.md#dump-release-proof). These synthetic schedules do not establish a valid parse order, coverage of every wire row, the duration of actual rollbacks or a safe allocation limit.

#### From an IE to a carrier

Start with J's optional subtrees and list weights. Each display record now lives from its field entry a to its own exit, extended to the latest end of any blocking interval covering a. This holds subsequent records behind an unresolved earlier carrier. An open parent retains its own identity while its settled header and children may drain. Take a joint peak with H. J and U remain the controls. Test each proposed release against §25.7 before applying it to a real plan.

- For each owner occurrence and carrier take the span from earliest entry to latest exit over coexisting shared field pairs. Preserve separate ordering evidence for overlapping candidates. For mixed or fixed contributors start with the entire owner blocked. A narrowed mixed interval spans the earliest entry to latest exit of the named mixed contributors, including markers for omitted fields and unselected arms. This assumes every associated fixed contribution, origin and policy is settled in that interval. Keep the separate shared-field barrier and the original H mask lifetime even then.
- The 214 mixed pairs identify 107 distinct (owner type, local octet) keys in 104 types. Both fixed-only pairs also occur at mixed keys. Screen for keys with no overlap or fixed-only pair and only plain, ungrouped, non-delegated named endpoints starting at that carrier. Exclude keys with any field starting there whose bit width exceeds its starting bit position. This leaves 96 keys with 179 mixed pairs. These are structural candidates. A declared constant does not certify the received bits or authorize display.
- Starting from these 96, successively narrow `SorTransparentContainer.1`, `ExtendedCagInformationListEntry.6` and `ExtendedProtocolConfigurationOptions.1`. Call the 99-key scenario **N**. The other 8 retain whole-owner barriers. Test narrowing all 107 only as sensitivity. These substitutions are controlled comparisons, never runtime type switches.
- **N + parent** extends each optional-subtree record in a non-root owner at least to that direct owner's close. It stresses delayed local validation. **N + all** instead applies N to every active field including mandatory fields, using the same list weights. It tests the earlier assumption that non-optional presentation fits in existing scratch. It does not add a record for the root itself.

| Schedule | Largest joint slots, declaration / reverse | Sum of declaration peaks | Declaration probes below J |
|---|---:|---:|---:|
| U · root | 778 / 778 | 164,815 | 0 |
| J · IE | 224 / 224 | 52,605 | 0 |
| Whole mixed owners | 224 / 224 | 50,558 | 95 |
| 96 keys | 224 / 224 | 41,793 | 579 |
| 97 · add SOR | 40 / 41 | 38,237 | 602 |
| 98 · add CAG | 29 / 29 | 36,961 | 665 |
| 99 · N, add ePCO | 29 / 29 | 23,242 | 2,116 |
| 107 · sensitivity | 28 / 28 | 22,843 | 2,116 |
| N + parent | 82 / 87 | 41,971 | 1,922 |
| N + all | 29 / 29 | 25,063 | 2,112 |

**Witnesses.** RegistrationAccept probe 0 moves from 224 to 38 to 29. SOR's owner [462,978) contains a candidate [463,475). Prove the `sor_data_type` alternatives, optional `ap` and fixed contribution complete before processing the payload. The extended CAG entry [1457,1520) has a candidate [1476,1481) around `cag_only`, `lci` and `caili`. Validate both fixed contributions before releasing. The remaining 29-slot peak at event 233 includes `FiveGsNetworkFeatureSupport.4`. ePCO's configuration field and two fixed contributions precede its lists in this model. Narrowing this key lowers the sum by 13,719 slots without lowering the maximum. These sums compare independent runs, never simultaneous memory.

**Nested check.** RegistrationRequest probe 0 needs 14 joint slots with field exits alone, 17 with N and 82 with the direct-parent delay. For N the order change affects 570 probes. Separate event sweeps and reusable-slot assignment agree for each displayed new schedule in both orders. The two algorithms share the assumed intervals. Neither proves their completeness.

#### Price physical pages separately

Use declaration order and the fixed and doubling output models in [§6.15](#single-view-cost). Keep their output size proxy unchanged. Treat records as 16-byte references with already priced referents. Reserve four fact and four display slots with the workspace, plus 32 bytes for one block's alignment counters. Each pool independently adds pages of eight slots with a 16-byte header. Reuse freed slots and retain pages until return. For peak fact count H and separate peak display count Q let p(x) = ceil(max(0, x − 4) / 8). Extra requests = p(H) + p(Q). Add F = 160 + 144 × (p(H) + p(Q)) bytes to both B₀ peak and cumulative requests. These independent high-water marks can occur at different times. For J use the largest active IE count as Q, for U the entire optional count. The previous Jmax comparison retains its original co-reserved price.

| Probe | A | Previous Jmax | N + all H / Q | F | N + all fixed peak |
|---|---:|---:|---:|---:|---:|
| AuthenticationRequest · 0 | 5960 | 5680 | 2 / 4 | 160 | 5808 |
| RegistrationRequest · 0 | 32476 | 20848 | 7 / 12 | 448 | 19904 |
| RegistrationAccept · S | 6880 | 10752 | 1 / 6 | 304 | 7472 |
| RegistrationAccept · 0 | 54040 | 32096 | 13 / 28 | 880 | 29392 |
| SecurityModeCommand · 0 | 9688 | 7440 | 4 / 9 | 304 | 7616 |
| SecurityModeReject · 0 | 5104 | 5136 | 0 / 2 | 160 | 5296 |
| PduSessionModificationRequest · 0 | 15860 | 11712 | 7 / 9 | 448 | 11488 |

A joint peak of 29 on RegistrationAccept probe 0 does not price two isolated pools. H = 13 and Q = 28 require two and three extra pages, giving 28,512 + 880 = 29,392. Sparse S drops from 10,752 to 7,472 but still exceeds A. Across 2,448 probes this alternative is lower than Jmax in 1,822, equal in 133 and higher in 493. Comparing Jmax changes both schedule and allocation. Compare the paged rows to isolate the timing effect.

| Schedule | Fixed peak below / equal / above A, 2,448 | Below A with growth | Fixed requests / cumulative bytes, 58 message probes 0 |
|---|---:|---:|---:|
| A | — | — | 741 / 487,144 |
| Previous Jmax | 1,145 / 9 / 1,294 | 925 | 174 / 193,776 |
| U | 1,024 / 9 / 1,415 | 909 | 606 / 244,032 |
| J | 1,065 / 9 / 1,374 | 913 | 313 / 201,840 |
| N + parent | 1,066 / 9 / 1,373 | 913 | 264 / 194,784 |
| N | 1,230 / 137 / 1,081 | 925 | 216 / 187,872 |
| N + all | 1,204 / 134 / 1,110 | 925 | 225 / 189,168 |

The 58 N + all runs add 51 page requests and 16,624 bytes to the B₀ totals for either output policy. With output growth this gives 352 requests and 395,184 bytes against A's 868 and 693,160. This prices a single contiguous block with no extra replacement beyond the assumed output growth. A distinct final copy or additional live block state must be added if required.

**Sensitivity.** Under N + all, pages of 4, 8 or 16 slots give 251 / 225 / 219 fixed requests and 187,984 / 189,168 / 194,064 cumulative bytes for the 58. With eight-slot pages and 32-byte slots only 986 of 2,448 improve over fixed A. With 16-byte slots, if the §6.15 checkpoint allowance needs an additional 64 bytes per level including root, add 64(d + 1). Fixed improvements fall to 906 and cumulative bytes rise to 214,256. This is a stress price for saved versions. Unknown edits, multiple blocks, suppressed runs and retained delegates require independent bounds.

**Decision.** Under N + all with eight-slot pages and the base checkpoint allowance, only IdentityRequest, Notification and SecurityModeCommand improve over A in every one of their fixed probes. Only SecurityModeCommand retains this property with both outputs growing. Model savings cannot justify a dispatch rule. Measure page requests, reuse, rollback, final alignment and discarded text separately before any adoption.

#### Column and recovery witnesses

Count nonempty aligned lines after the title in the [NAS](../../runtime/rust-runtime.md#dump-nas), [PFCP](../../runtime/rust-runtime.md#dump-pfcp) and [NGAP](../../runtime/rust-runtime.md#dump-ngap) examples. There are 12, 30 and 19. The largest visible starts are 6, 222 and 18. All provisional widths are 3. Expect zero extra spaces and unchanged sizes of 592, 1,194 and 925 bytes. The empty PFCP separator stays empty. NAS byte 3 must wait for the nested low bits even though the first line represents the high half.

As a layout-only mutation replace the last NAS offset token by 999 then 1000, holding all other text fixed. The first document remains 592 bytes. The second stages 593 bytes with s = 37 and needs 12 × 4 − 37 = 11 more spaces, hence 604. Check budgets 603 / 604 / 605. Restore the checkpoint before that row and append the original row. Expect 592 again, even if a speculative width of 4 was seen. Repeat with a hidden range ending past 1000 but no such public start. For actual recovery use the separate 84 / 88 / 96 case in §6.11. These are expected results for the plan, with no new protocol claims.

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

<a id="joint-nas"></a>
## Joint NAS author edition · RC1 PROPOSED

From repository root use Python 3.14, the pinned tools (libprotoc 35.1), and a fresh destination. Read the [author guide](../../language/language-design.md#joint-author), [binding](../../language/encoding-rules.md#library) and [expansion](../../language/compilation-design.md#protocol-expand).

```sh
python -m pip install -r experiments/poc/nas-rc1/requirements.txt
python -B experiments/poc/nas-rc1/check.py ../nas-author
```

Start in `src/nas_5gmm.proto` at AuthenticationRequest. Read `src/nas_5gmm_ies.proto` for RAND and `src/nas_rules.proto` for the condition. The [generator](../../../../experiments/poc/nas-rc1/build.py) imports only the repository snapshot (source `73b5a7cba27c92217933cec87d414cf408812888`, 2.4.0, TS 24.501 V19.6.2, Registry v8) and common option definitions as project inputs. Its explicit migration decisions and these pinned inputs reproduce the edition. The snapshot remains read-only. Edit the resulting source in a separate tree for experiments. Rebuilding creates a new tree. Keep redistribution under review. NEWNAS stays separate.

For a single root use `src/entry/AuthenticationRequest.proto` and `profiles/AuthenticationRequest.pb`. `python.pb` is a combined inventory only. Add the generated `python/` directory to the Python import path in a fresh process. This object demonstrates assignment, with no execution or complete procedural validity claim.

```python
from nas_5gmm_pb2 import AuthenticationRequest
req = AuthenticationRequest()
req.ng_ksi.nas_key_set_identifier = 3
req.abba.value = b'\x00\x00'
req.authentication_parameter_rand.value = bytes(range(16))
```

**Header contract.** EPD and MESSAGE_CODE use the enclosing MESSAGE constants. PLAIN and SPARE emit zero. For these implicit PB scalars the candidate treats zero as no assertion, checks nonzero input against the derived value and retains received facts. An implicit explicit zero cannot be distinguished. This is an interface decision relative to the original raw object. No field was deleted. HEADER (session, transaction, protected security type, MAC and sequence where applicable) remains caller-supplied. No implicit derivation from names at run time. Encode derives the tag and prefix from occurrence and actual content. Decoding observes actual data. No authorization to guess an omitted procedure fact or silently drop a checked assertion. Preserve explicit optional zero and selected empty arms.

**Defaults.** The protocol binding derives row role from framing (tagged optional area or imperative part) except explicit header and spare roles. Header and spare content defaults to one octet of storage and wire source. Shared views take their declared bits. Explicit extents still apply. IE and framed field repetition default to single, explicit unspecified is retained on four headers. Inner components default to wire, or delegated with a delegation ID. `inherit` leaves the source to its enclosing layout and adds no new producer. Reject unresolved ownership. For message counts count M and O rows separately, exclude C and the decoder-only unknown container. Inherit specification and version from MODULE. `sources.json` preserves documentary field citations by qualified path. No boundaries depend on this index or note text.

**Independent scope changes.** [U1](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#u1-domain) motivates 19 send-site predicates. Retain numeric bounds. Add visible component tests to the outgoing interface. Check the identity arm and selector together. Keep IPv6 interface selection, SOR acknowledgement, unmapped slice components, list sizes, restriction bytes and EAP Request code on their respective sites. These are necessary local checks. Complete procedure validity and exact feasible sizes still need independent evidence. Do not generalize to reception.

```proto
optional FiveGsMobileIdentity imeisv = 5 [(O) = {iei: 0x77 format: TLV_E value_min_octets: 9 value_max_octets: 9}, (SEND) = {present:"imei_or_imeisv" selector:"type_of_identity" code:5}];
```

**Readiness.** Retain [258 procedure-only rules](semantic-only-condition-audit.md) as metadata. Preserve the [three incomplete source records](incomplete-rule-impact-audit.md). At the selected PFPI=1 delay entry with no independent end, or an unknown packet-filter component with no approved opaque-tail rule, stop as Unsupported before consuming an unbounded body. Known alternatives remain separate. For SOR, BOUNDARY supplies the TS 23.032 V19.0.0 §7.3 table 2a content width excluding the first octet. Index by its upper nibble. For code 5 use six times the low nibble for 3–15 points. Reject other counts and reserved codes before access. Check the parent extent. This refinement settles a length only. Keep the complete first octet and separate external validity.

**Length conflicts.** Keep all [four citations](nas-framing.md#conflicts). Under the restricted candidate, follow the table's single LV octet for Relay Key Request, intersect the stated bounds with 255 and reject 256. Never try a second width. For the three extended forms cap at 65535. Shorter lengths still require every child and protocol check. This proposes a deterministic table-first scope, leaving standards reconciliation open. The two-octet protected test payload requires independent evidence of Test Mode Control. A length alone cannot authorize it.

### Finite evidence and cost

The [check](../../../../experiments/poc/nas-rc1/check.py) reconstructs twice. All 69 source files compile. Each of 58 entry closures has one root and 833 ordered rules. Two builds agree on 201 artifacts. Preserve 37 mobility messages, one protected envelope, 20 session messages, 177 IE definitions and 427 typed IE uses. Of 670 root fields, 669 are table rows. The other is the decoder-only unknown container. The envelope's raw tail is a row outside the 427. Type edges reach 435 of 461 messages. The remaining 26, including six IE definitions, remain in `library-only.json` and compile without invented entry points. Restore the [four source maxima and two AA minima](nas-framing.md#conflicts) after inverse expansion. Also restore [two shared types and one occurrence minimum](nas-framing.md#length-decisions), restore the [owner deltas](delegated-structure-inventory.md#owner-review), then compare all 1,930 fields, retaining PB identity and checking the [bounded rule changes](#a4-repair). The 1,325 rule references include citations and reach all 833 IDs. No dangling ID, 489 unique condition targets. This checks structure, not execution of each payload. See `SHA256SUMS` for the actual build.

| Field options, populated members | Snapshot | RC1 |
|---|---:|---:|
| AuthenticationRequest | 113 | 41 |
| RegistrationRequest | 591 | 175 |
| FiveGsMobileIdentity | 138 | 78 |
| NasKeySetIdentifier | 10 | 6 |
| Total | 14045 | 6785 |

Count top-level populated payload members once per field, including classification and SEND predicates. Exclude both editions' five documentary keys. Count a repeated key once per payload. These are declarations, not time saved. All 1,930 original field annotations become 1,876 primary annotations plus 20 SEND rows. 54 fields are bare. No extra PB wrapper or access hop. For RAND read the row, IE and registry in three files as before. A new ordinary RAND use needs its PB declaration, classification, format, tag and any independent applicability binding. No second length or binding ID. A nested choice still needs the discriminator and the referenced condition. The expensive cross-file lookup remains for the predicate, now by owner and member. EAP has 22 uses. Changing its shared maximum from 1501 to 1500 changes one inherited endpoint. Changing only the AuthenticationRequest format from TLV_E to TLV changes one prefix, with 256 now unrepresentable. Both edits are in-memory controls.

LF bytes (snapshot → candidate at 4e938715, before two external edition pins) for seven business files 1,282,378 → 608,929, registry 1,173,503 → 1,175,870, options including common library and value enum 53,479 → 22,712. Add 16,406 entry bytes and 416,487 documentary index bytes. Inventory descriptors 1,253,971 → 1,015,025. The command also reports generator and check size. Summation must distinguish generated costs from author edits. These figures do not count plans. Revision-specific checks include group identities, source zero versus absence, imports, equal-length alternatives, two-layer SIZE, 256 shape selectors, EAP edits and ambiguous binding rejection. No full wire, A4 instance, Rust, FFI or proof result follows.

### Review controls

The first candidate (`5b69e58`) verified all targets only in the combined inventory. The 38 mobility/envelope closures each lacked 105 target bindings and the 20 session closures each lacked 296. Each entry now imports both business modules, the registry and the common vocabulary, while declaring just one PROFILE. Compare ordered rule payloads and resolve 489 binding targets, 784 absolute field references and 205 layout owners in **each** closure. Removing either business module in the two controls must fail. Relative references still require contextual checks at admission.

152 implicit header constants plus 46 spares use the library convention. Among 109 marked derived carriers 98 use ImplicitAssertion and 11 use Checked. Omission and a getter of zero on SnssaiValue.length_of_snssai_value give the same input. A stale nonzero length fails the equation. In Python use `setattr(req.five_gs_registration_type, "for", True)` on a RegistrationRequest to preserve the original keyword field. [Service-level device ID](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.11) has an explicit UTF-8 adapter with 1–255 octets. The single scalar é consumes two. The [relay occurrence](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34) and [IE definition](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) remain separate citations. The restricted failure points are in the library binding.

<a id="phase3-delta"></a>
## Phase 3 · What carries over to the accepted RC1 baseline?

**In progress · #7.** [#36](https://github.com/odango-chan/jiesheng-codec/pull/36) at `43dc15b1` accepts the authoring and composition baseline. The proposal labels above describe the original review. [Source versions](../../../../tests/fixtures/upstream/README.md) and [input hashes](../../../../experiments/poc/phase3/pins.json) identify NAS 2.4.0 / v8. These checks use the original inputs. The RC1 inventory and the [NEWNAS descriptors](../newnas/newnas-schema-mapping.md) have separate identities. Use [the existing ledger](../../verification/traceability/TRACEABILITY.md#assurance-map).

### Reuse by identity and scope

| Existing evidence | Delta for #7 |
|---|---|
| [M–N](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#m-n-audit), [N–O](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#n-o-audit), [O–P](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#o-p-audit) | Keep ownership, order and the 23 typed decisions. At a changed binding check the resulting owner, parent region and first error again. |
| [P–Q](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#p-q-audit), [Q–R](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#q-r-audit) | Keep 338 diagnostic rows and 99 procedure decisions by original identity. Reopen only changed recovery cuts, occurrence projections and budgets for A4-NAS-002 and A4-NAS-006. A historical Go outcome cannot decide them. |
| [S](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#s-length-audit), [T](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#t-joint) | Keep all four prefix conflicts and parent bounds. S preferred LV-E for Relay Key Request. RC1 selects LV at this site. Exclude the two-octet branch from this witness. Never retry it after a rejection. The standard conflict stays open. |
| [U1 endpoints](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/t-u1-endpoints.csv) and [lists](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/t-u1-lists.csv) | Match by path and endpoint side. Of 28 endpoints at 22 paths, 25 map to the 19 SEND sites. Keep the other three explicitly unresolved. Preserve all 94 row IDs and scopes (S 43, C 33, B 4, U 8, R 5, E 1). Do not transfer the historical 14,017 decode and 1,957 encode comparisons to RC1. |

The three retained minima belong to the mobile identities in DeregistrationRequestUeOriginating and RegistrationRequest and the port management information container in PduSessionEstablishmentRequest. See the [A4 delta](#a4-delta) for the subsequent scoped decisions. A SEND restriction cannot justify a receive rejection.

### Descriptor and mapping evidence

[Run the probe](../../../../experiments/poc/phase3/check.py) in a fresh Python 3.14 process with the [RC1 dependencies](../../../../experiments/poc/nas-rc1/requirements.txt). Use `python -B experiments/poc/phase3/check.py NAS` at the repository root. With libprotoc 35.1 and protobuf 7.37.1 the imported descriptor set has SHA-256 `4f03e8cc7839a8f3a3cc18b3a1e3be673a5ae3148ffc6942fbc16ae0d18fb6c3`. The serialized registry option has SHA-256 `d309af80ece750aa70441c55b9a03b050d98f247ed7936203025766caa06699a`.

For A5-COMMON-002 and A5-COMMON-003, 2,410 length-delimited options at 2,346 file, message and field hosts survived blind round-trip and typed reparse by owner, number and payload. DiscardUnknownFields erased them before registration. After registration a synthetic field option 52063 survived serialization but was invisible to ListFields. Retain the input and occurrence evidence through classification. Reject an unclassified wire option before publishing a plan. This is a Python observation. See the [subsequent raw probes](#phase3-witness) for byte spans and negative controls. The selected Rust parser remains unverified.

The [field index](schema-fields-v8.csv) joins in both directions by file, field path and number. All 669 rows match format, M/C/O, order, condition ID and recorded tags. Only PduSessionModificationRequest.unknown_information_elements (#100) lies outside the table. It is a receive container. All 833 [rule IDs](schema-rules-v8.csv) match kind and readiness. The four capacity conflicts match the existing flags. These comparisons cannot discover a missing requirement in both sources.

### Bounded witnesses and remaining work

| SourceContract | CoreSyntax and proposed ProfilePlan | Test or rejection |
|---|---|---|
| AuthenticationRequest.abba #7, table 8.2.1.1.1, LV, 2–255 value octets | C2 → C3 → C1. Read one length octet at p. Return p + 1 + n. Send measures the value before writing. | At n = 2 or 255 leave the following 0x21 untouched. Reject n = 1, a parent one byte short, or a 256-octet send. Directional ABBA checks remain under A4-NAS-007. |
| RelayKeyRequest.relay_key_request_parameters #6, descriptor 8.2.34.1.1, printed table 8.2.34.1, LV, source 21–65536 | Same frame with capacity intersection 21–255. Preserve the original conflict and its source. | 21 and 255 fit structurally. 20 and 256 do not. Delegated content may narrow the domain further. |

These are finite size and cursor checks. Under A4-NAS-001 the NAS profile reviewer must still reconcile independent requirements in both directions, including shared octets, QoS, CE-18 and conditional recovery. The compiler reviewer owns relative scope and orphan IR/plan checks under A5-COMMON-004, A6-COMMON-001 and A6-COMMON-002. No runtime, redistribution clearance or proof is claimed.

<a id="a4-delta"></a>
## A4 · Original counterexamples at 570ea14c

**#7 · finite checks, acceptance open.** [The probe](../../../../experiments/poc/phase3/a4_delta.py) reuses the #36 output directory. It reads the python.pb inventory, expands options at their actual sites and inspects rules. The inventory is for comparison only. Independent clauses and prior decisions below supply A1. The declarations of this revision supply A2–A3. Compare local structure, guards and cursor effects assuming a valid parent region, satisfied sibling premises and sufficient budget. The original checks reproduced the findings. [Revised checks](#a4-repair) require the same counterexamples to be resolved.

### Three retained U1 minima

Use the three keep rows in the [original endpoint table](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/t-u1-endpoints.csv). TS 24.501 V19.6.2 [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1) makes column six informative. All sizes below count value octets. Distinguish a necessary lower bound on valid transmissions from an attainable minimum and from a receive rejection policy.

| Occurrence | Additional independent evidence | Decision |
|---|---|---|
| five_gs_mobile_identity in [registration](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.6.1) and [UE-originating deregistration](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.12.1) | [Initial registration](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.2.2), [updates](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.3.2) and [deregistration](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.2.2.1) select identities by scenario. In [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) GUTI and the listed PEI forms exceed 4. IMSI SUCI has eight octets before scheme output. The other three SUCI formats use an NAI under TS 23.003 V19.6.0 for [NSI](https://itecspec.com/3gpp/rel-19/23.003/s/28.7.3), [GCI](https://itecspec.com/3gpp/rel-19/23.003/s/28.15.5) or [GLI](https://itecspec.com/3gpp/rel-19/23.003/s/28.16.5). A username, separator and realm take at least three octets in addition to the first octet. | Both minima of 4 are necessary bounds for these send branches. Attainability of 4 remains unproved. Keep both site restrictions. Value `11 61 62 63` meets the size but lacks the NAI separator. The one-octet No identity form falls outside these send selections. Do not narrow the shared type or infer all receive actions. |
| port_management_information_container in the [establishment request](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.1.1) | [§6.4.1.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.2) transfers DS-TT content. [TS 23.502 V19.7.0 §4.3.2.2.1 step 1](https://itecspec.com/3gpp/rel-19/23.502/s/4.3.2.2.1) links the container to port capabilities. [TS 24.539 V19.3.0 §5.2.3.1](https://itecspec.com/3gpp/rel-19/24.539/s/5.2.3.1), [§8.6.1](https://itecspec.com/3gpp/rel-19/24.539/s/8.6.1) and [§9.3](https://itecspec.com/3gpp/rel-19/24.539/s/9.3) supply a one-octet message type, two length octets and k two-octet names. | Capability size is 3 + 2k for 1 ≤ k ≤ 32765. Odd sizes 5–65533 are shape candidates only. Sizes 6 and 65535 fit the frame but fail that shape. Retain 5. Exclusive selection across every establishment scenario remains unproved. Keep 1 at the three modification sites. Do not impose parity on the [common IE](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.27). |

### A4-NAS-007 · ABBA and the preceding octet

The [request](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.1.1) uses M/LV. The [result](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.3.1) and [security mode command](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.25.1) use O/TLV with tag 0x38. The [type](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.10) bounds the value at 2–255 octets. Compare all 256 length codes per site with a successor and a one-octet-short parent. Check received value preservation and respective local ends of 1+n, 2+n and 2+n. In request octet 4, [ngKSI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.32) occupies the low half and the high half is spare. All 256 raw projections enter the LV at octet 5. This only checks positioning. Some spare and key values may be invalid.

The request send procedure in [§5.4.1.3.2](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.1.3.2) requires `02 00 00`. The structure can also express `02 00 01` and `03 00 00 00`. Both require unmodified reception. Inclusion on EAP success in the [result](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.3.2) and [security mode command](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.25.7) remains a procedure obligation. Framing matches. A complete send claim requires evidence that the procedure enforces these conditions.

### Reuse #28 decisions and test only whether RC1 remains affected

| Obligation and decision | RC1 counterexample | Proposed disposition |
|---|---|---|
| A4-NAS-001 · [SUCI](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#cu-nas) | Low three bits select 1. With spares clear, first octets `41/51/61/71` carry SUPI codes 4–7. [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) gives them the IMSI interpretation on receive. Neither raw arm matches. | Separate observed code from receive interpretation at the ancestor binding. Preserve the code without widening ordinary sends. |
| A4-NAS-002 · [CE-18](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#placement-audit) | Length 5 in [§9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) must cover positions 1–5. RC1 covers only 1 and 5. Affects configuration update command, network-initiated deregistration request, registration accept and reject. | Candidate SD guard {4,5,8} restores coverage. Reject when four remain. Never borrow from a successor. Whole-group recovery remains unchecked. |
| A4-NAS-003, A4-NAS-004, A4-NAS-005 · [QoS](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#qos-cases) | [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) operation 6, zero filters. The rule shared by establishment accept, modification command and modification request cannot satisfy both RC1 equivalences for `01 00 01 C0` or `01 00 02 C0 01`. The two-octet tail is the positive control. | Bound the rule first. Select the trailer by 0, 1 or 2 remaining octets. The second cannot occur alone. Successor `02 00 01 40` supplies no trailer bytes. These fragments test boundaries only. They do not establish complete procedural validity. |

These are pre-amendment findings. A4-NAS-006 retains the Q–R procedure boundary. A4-NAS-008 through 010 retain prior input and presence reviews. No original rule, production implementation or generic syntax was changed.

<a id="a4-repair"></a>
## #39 · NAS instance corrections and reverse coverage

**Scope.** The three counterexamples above describe 570ea14c. Use the [amended NAS rules](../../../../experiments/poc/nas-rc1/profile_delta.py) and [delta probe](../../../../experiments/poc/phase3/a4_delta.py) for subsequent results. Input remains v8 at 73b5a7c. Of 833 ordered payloads, 721 remain byte-identical. The other 112 comprise 49 structural changes, four summary corrections and 59 edition-only changes. See the [final review](#nas-acceptance) for the owner and Type 6 deltas. The first three fixes change six structured bindings and one summary. The delegation delta changes eight TV rules, one SOR shape binding and two layout summaries. AA changes one pairing rule. [Two routing corrections](#routing-delta) add one type presence read. [Other tagged changes](#tagged-closeout) affect 25 rules and add three reads. Keep the original documentary index for provenance and never execute stale assertions. Generic syntax and business PB identities remain unchanged. Each entry has 489 condition targets, 784 absolute field references and 205 layout owners. The SUCI split adds one target reference and one ancestor read. The [tail delta](#tail-acceptance) affects four rules and adds three directional target references.

| Obligation inherited from #28 | Change and observation |
|---|---|
| A4-NAS-001 · SUCI | Branch on the same ancestor's raw code. Send IMSI with 0, receive IMSI with 0 or 4–7. NAI uses 1–3 both ways. Check 32 first-octet SUCI projections per direction. Generated Python PB preserves all eight explicit codes including zero. Reject overlapping or unspecified directions. Full identity contents remain unchecked. |
| A4-NAS-002 · CE-18 | Set SD to {4,5,8}. For 16 lengths × 10 parent cuts, exact coverage with room succeeds only at {1,4,5,8}. Reverting 5 reproduces the hole. Test one group `68 07 00 50 01 02 03 04 05` at all four optional TLV sites. Change length to 06 and remove the last value octet. On entry overrun omit the entire optional IE at offset 8 without taking the successor. Group recovery is limited to this type 0, count code 0 case. |
| A4-NAS-003, A4-NAS-004, A4-NAS-005 · QoS Rules | Retain the [QC witness IDs](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#qos-cases). Operations 1 and 4 allow 0–15 items, 3 and 5 require 1–15, 2 and 6 require zero. Bind COUNT only at the two rule wrapper calls. P denotes precedence and Q the shared octet. Creation requires PQ, deletion has no trailer, modification admits empty, P or PQ. Check 128 operation/count combinations, 64 three-field presence patterns (14 legal) and 32 receive widths. Identifiers stop before P. Full items cannot borrow the next rule. |

**Recovery.** Reuse [Q row tail~U-0-1-50](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/p-q-adjudication.csv). In `2e0101c97a0005010002c150`, count contradiction is first at bit 84, evidence ends at octet 11 and processing resumes at 12. An appended successor changes nothing. Project the same local contents at three uses. With trusted framing, treat [optional syntax errors](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1) as absent, retain [mandatory errors](https://itecspec.com/3gpp/rel-19/24.501/s/7.5.1) and handle [conditional errors](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.2) separately. Stop on a short parent. Budget and unsupported results never become absence. Failure before an item or trailer commit publishes no staged rules. A4-NAS-006 only observes two orders with the same QRI. Procedure decisions remain with [Q–R](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#q-r-audit). No full diagnostic replay, complete budget equivalence or network QFI value check.

**Reverse check.** Select expectations independently from TS 24.501 V19.6.2 message tables. Check table, direction, type, M/O, format, tag, multiplicity and length. Column six is indicative under §8.1. Cover ten identity sites including nested [Relay](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1), four CE-18, three QoS, three ABBA and ten TV sites. Traverse generated type edges for 36 origin/rule pairs and compare [prior paths](schema-paths-v8.csv). Removing one site and misrouting another distinguishes missing and extra pairs. Type reach does not authorize SUCI at every site.

These 30 sites include two source prefix conflicts. The QoS value maximum of 65536 in [Establishment Accept](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) exceeds two-octet capacity. Relay's 65536 exceeds current one-octet capacity. Check the two mandatory Service-level-AA sites separately. The [four capacity decisions](nas-framing.md#conflicts) now apply to the generated profile. Retain all four source records. Restricted LV never retries LV-E. [Eight TV corrections](delegated-structure-inventory.md#a4-handoff) pass ten site checks. [SOR shapes and unknown components](incomplete-rule-impact-audit.md#a4-restricted) account for six source pairs. Two INCOMPLETE rules remain in the generated profile, one delegate and one layout. This closes only finite discrepancies. Full reverse coverage, unsupported handling, directional value domains and execution preservation remain open.

<a id="a4-closeout"></a>

## A4 · Independent reverse checks and remaining scope

**Evidence.** Reuse the #28 [source rows](schema-fields-v8.csv) and [structural pairs](schema-paths-v8.csv). Retain the M–U1 identifiers, samples and counterexamples. The new [check](../../../../experiments/poc/phase3/a4_scope.py) keys each printed caption and data row, independently locating positions from generated descriptors. All 669 keys across 58 tables match without duplicates, omissions or additions. Preserve 50 rows affected by nine caption differences. Keep decoder-only container #100 separate. Check direction, order, field number, M/C/O, format, tag, aliases, condition ID and 427 IE type clauses.

**Length.** The 519 finite whole-octet rows include four adjudicated capacity differences. Check the [47 open maxima n](nas-framing.md#open-v19) separately against the IE clauses. Another 102 rows use half octets. One protected envelope row retains the test-mode exception. Total 669. Following type references and rule dependencies produces 2,148 origin-rule pairs with both differences empty. This detects drift from the old inventory. Equality cannot reveal a clause absent from both the inventory and generated declarations.

| Existing obligation | Evidence this round | Still required |
|---|---|---|
| A4-NAS-001, A4-NAS-014, A4-NAS-015 | Table and pair checks above. Separate source and generated readiness. | [Scoped differences](#phase3-exit) linked. Keep structural references separate from runtime reachability. |
| A4-NAS-002, A4-NAS-012, A4-NAS-016 | [Restricted cuts](incomplete-rule-impact-audit.md#restricted-preservation) cover the two remaining rules. | Combine duplicates, unknowns, recovery and successors by direction. Compiler review of execution preservation. |
| A4-NAS-003 through A4-NAS-005, A4-NAS-007 | Reuse QoS, ABBA and Q scope and controls. | Retain bounded conclusions and add joint execution witnesses. |
| A4-NAS-006, A4-NAS-011, A4-NAS-013 | Separate [AA minimum and procedure projections](nas-framing.md#aa-direction). | Verify delegated domains and versions, procedure evidence and peer support for the [Relay convention](nas-framing.md#length-decisions). |
| A4-NAS-008 through A4-NAS-010 | Reuse the 367, 14 and 638 groups. | Revisit only joint recovery and absence semantics affected by mapping changes. |

Keep [same-version NEWNAS checks](../newnas/newnas-schema-mapping.md#reverse-v05) separate. These results leave #7 open. Common obligations and IR and plan witnesses still apply.

<a id="routing-delta"></a>

### Three executable conditions at open-length sites

Of 47 sites, 14 have no condition binding and 30 carry only semantic metadata. The other three use Additional information (IEI 0x24). Reuse [#28 decisions](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#presence-nas) and [ledger](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/presence-audit-v8.csv) entries 109, 114 and 122. Types below are decimal. All three fields are O. Send requirements cannot trigger missing-field errors on receipt.

| Site | Generated send condition | Procedure evidence and limit |
|---|---|---|
| [Uplink transport](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.10.7) | Retain 3, 12 ⇒ present. | For 7 and 11 check whether the [procedure](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.2.2) supplies routing information. |
| [Downlink transport](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3) | The old bidirectional set included 7. Check 3, 11, 12 ⇒ present on send only. | Under [§5.4.5.3.2 k and note 3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2), omit for type 7 terminating at the AMF and include the corresponding route for LMF forwarding. Type 11 case m3 specifies cause 94. Retain the message clause without inferring permission to omit. See [procedure boundary](#tagged-closeout). |
| [Control plane service request](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.30.10) | The bidirectional comparison lacked a parent guard. On send check present ⇒ the effective type in this message is present and equals 7. | A necessary condition only. Type 7 does not imply presence. Do not read an absent type as zero or borrow the small-data container type. |

The [delta probe](../../../../experiments/poc/phase3/a4_prose.py) reads scope, relation, target and four-bit code sets from generated bindings. Compare 32, 32 and 34 presence combinations respectively, including absent type for the last site. Both downlink type 7 shapes pass the common check. Five procedure examples test omission, provision and route substitution. No public Context is added. Isolated relations neither authorize reserved codes nor settle reverse requirements for other conditional fields.

<a id="tagged-closeout"></a>

### #28 rows 93–122 in the generated profile

**Delta.** Enumerate fields with an IEI and executable condition from the 58 roots. Join targets and rule IDs in both directions against the [#28 ledger](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/presence-audit-v8.csv). Reuse the original numbering without repeating the procedure survey. All 27 O sites among the 30 now check send only. Three already did, two changed in the previous section and 22 change here. Presence or absence alone never causes an O-field presence error on receipt. Syntax, procedure treatment and external permissions remain separate. [§11.2.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.4) requires sufficient static conditions independently for C presence and absence.

**Rows 108, 113 and 121.** [Uplink](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.10.2) and [downlink](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.2) require the outer PDU session ID at types 1 and 8. The [control plane request](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.30.5) triggers only for effective type 8. Keep BOTH and change the relation to SUFFICIENT_ONLY. Omission on send violates the condition. Report missing conditional information on receive under [§7.7.2](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.2) with different UE and network actions. Among 96 raw combinations, five are missing. The 43 converse prohibitions lack independent support, leaving 34 after excluding 0, 13 and 14. Removing the converse does not authorize transmission. Also check both absent-type control plane shapes. IDs inside [small data](https://itecspec.com/3gpp/rel-19/24.501/s/5.6.1.2.2) or [multiple payload](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) entries do not supply outer evidence.

**Rows 97 and 98.** Read [establishment reject](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.3.6) with the [procedure](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.4.1). Causes 50, 51, 57, 58 and 61 allow a re-attempt indicator without a back-off timer. Exclude them from the timer branch. Row 94 still applies. [Modification reject](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2) has a separate [congestion branch](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.2). Causes 26, 67 and 69 do not categorically exclude a back-off timer in the structural check. The [priority and emergency exclusions](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.1) apply at procedure level. Compare both branches and original row 100 by code, plus 12 priority and emergency combinations. Independent cause and indicator treatment remains applicable.

**Type 11 in row 114.** [Downlink send](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2) m2 requires the LMF route. Case m3 returns unforwarded UPP-CMI with [cause 94](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.4). It does not expressly waive [§8.2.11.3](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3). RC1 retains the routing requirement on send. Never synthesize missing routing information or claim support for an m3 send without it. On [receipt](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.3), cause 94 signals lack of authorization to the upper layer regardless of route presence. It does not select normal forwarding. Procedure behavior without either cause or route is outside this witness.

**Evidence.** The [probe](../../../../experiments/poc/phase3/a4_prose.py) checks actual scopes and condition trees. MAY prerequisites on send still describe restricted support without proving converse prohibitions. Known specification conflicts, independent external domains, other nested recovery and actual execution preservation remain recorded. The nas-rc1 Actions artifact includes generated source, Python classes, descriptors, 58 entries and SHA256SUMS.

<a id="nas-acceptance"></a>

## NAS A4 · Final review of the declared subset

**Decision.** Accept the structural checks below for the generated candidate. Keep full instance acceptance open. Reuse the [M–U1 inventory](#phase3-delta), #28 row 114, duplicate and ordering rules, and the [restricted branches](incomplete-rule-impact-audit.md#a4-restricted). The [new checks](../../../../experiments/poc/phase3/a4_acceptance.py) combine those cases at concrete field boundaries. These are descriptor projections and independent expected decisions. Neither external execution nor IR/Plan preservation follows from them.

| Question and source | Decision on RC1 | Limit of evidence |
| --- | --- | --- |
| [Owner ledger](delegated-structure-inventory.md#owner-review) | 115 rules and 123 fields matched. TimeDuration fixed at three, 3C extended to V = 7, PSI code domain made explicit. | The owner must still check flags, application values, selector-specific bindings and procedures. Keep unbounded filter components outside support. |
| [Registration Accept](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1), [unknown tags](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.4.1), [comprehension](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.5) | Outer 7D requires peer knowledge on send. In its own TLV-E namespace 01–04 are known. RC1 marks the unknown arm receive-only. Skip a bounded unknown 46, including apparent tags in its body. Escalate 7E/7F under [§7.5](https://itecspec.com/3gpp/rel-19/24.501/s/7.5) before publication. | Never reuse this exception table in an unrelated container. See the [site ruling](#p07-exit) for P07 on 01. The [IE](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) permits zero LADNs for deletion while this use lists total length at least 15. The witness does not admit empty 01 here. |
| [Order](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.2), [repetition](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.3), [local syntax](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.3.1) | An invalid 02 occupies the first occurrence. A second 02 cannot repair it. Process 03 then 04 once each. For 04 then 03 keep 04. Within a complete 7D, drop a short residual header or value, keep the valid prefix and resume at 4B. | A cut outer extent supplies no successor. Exhaustion stops without publishing prior results. These are finite combinations in a single parent. Earlier valid short forms require separate evidence. |
| [Relay use](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1), [shared IE](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89), [CP-PRUK ID](https://www.etsi.org/deliver/etsi_ts/123000_123099/123003/19.08.00_60/ts_123003v190800p.pdf) §28.7.11 | Keep [LV 21–255](nas-framing.md#length-decisions) at the use and 65535 as the shared maximum. The service code, nonce and UIT occupy 3 + 16 + 1. UIT 0 includes the two-byte SUCI length. UIT 1 leaves at most 235 bytes even though the NAI limit is 254. | Synthetic whole frames exercise both identities and mismatched peer widths. No detection, retry or global LV-E switch. Require a named peer profile accepting this LV contract and captures for both branches before claiming interoperability. Assignment and identity validity are external. |
| [Additional information](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3), [downlink m2/m3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2) | For type 11 retain the send trigger. The m3 return lists the payload and cause 94 without explicitly waiving 24. Require the procedure to supply usable routing information before emission. Absent, empty or oversized routing yields no supported send. | Never invent a route from cause 94. This is a conservative profile limit. The generic codec does not acquire procedure context. |
| [Receipt](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.3), [entry options](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39), [optional syntax](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1) | A valid 58 5E reports lack of authorization even with absent or malformed 24. Do not forward normally. Without either, there is no supported forwarding decision. The first occurrence consumes the slot. Count nested options before ignoring unknown 7E. A nested cause has its own length octet. | Three entries isolate route, missing route and cause 94. Never borrow a route from a sibling or the outer message. Reject cuts without reading the next entry. A present route alone proves no authorization. |

**Full instance acceptance evidence ([by phase](#phase3-exit)).** Protocol owners must resolve the recorded conflicts or explicitly accept the narrower profile. External owners supply value vectors. Integration supplies peer evidence. Compilation review must preserve the selected decisions, stopping points, first error and budget across admission and execution. No blanket NAS conformance decision or Phase 3 exit is implied.

<a id="phase3-witness"></a>

## Phase 3 · Evidence proposed for retention

**Reviewed subset. Full acceptance open.** Use the [joint review index](../README.md#phase3-review), [A4 limits](#nas-acceptance) and [existing obligations](../../verification/traceability/TRACEABILITY.md#assurance-map). Keep the pinned v8 input and the corrected RC1 author generation separate. The latter has descriptor SHA-256 `28433c3102e0f91b40babd4c5b99bf39a641e5cda2221f13c506f11059cbc55e`. A change of input, option family or generator calls for a comparison of the affected results.

**A5-COMMON-002 and A5-COMMON-003.** [Raw inspection](../../../../experiments/poc/phase3/source_spans.py) uses the pinned Python toolchain. The Actions artifact `phase3-NAS` carries the original schema.pb and source-spans.json. Each triple gives zero-based tag start, payload start and exclusive end in that descriptor set. Use the file and owner path, PB field number when applicable, extension number and extendee. Compare the raw occurrences with the blind scan and the typed payloads. All 2,410 extension occurrences and all 833 ordered registry rule slices agree. Different extensions may share a host.

Two singular message extensions can yield one visible field in Python. The byte check therefore uses the original input independently of reflection. Eleven controls reject duplicate extension and nested singular fields, unclassified outer and nested tags, wrong host and wire type, a short value, short or overflowing varints, field zero and an uninterpreted option. These controls target option regions. They certify neither a general parser nor malformed input handling by a future Rust implementation.

<a id="atomic-snapshot"></a>

**A5-COMMON-001 · Failure atomicity on fixed inputs.** The [whole descriptor-set check](../../../../experiments/poc/phase3/source_spans.py) stages a private Python object and replaces the result only at the end. Inject seven changes both before first publication and with an existing result. Truncate the last byte, append a partial varint, duplicate files, remove the registry, add an unclassified option, alter the last rule or rename a different file. Each snapshot sees 14 failures. Initial rejection publishes nothing. Replacement failure preserves object identity and contents. Valid input succeeds again after each batch. See `atomic_slot` in `source-spans.json`. The [original control](https://github.com/odango-chan/jiesheng-codec/actions/runs/52905707151) renamed the last file, which was the registry, and triggered missing-registry detection first. Renaming another file isolates digest drift. This covers Python staging for the two fixed inputs. Production parsing, concurrent publication and arbitrary artifacts remain open.

**A6-COMMON-001 and A6-COMMON-002.** [Selected witnesses](../../../../experiments/poc/phase3/plan_witness.py) in `phase3-NAS-RC1/plan-witness.json` link eight v8 field keys to generated facts, local constructor nodes and indexed slots with source back-pointers. The five roots are selected field uses. They are not five complete messages. Compare the original field key with the raw index, then check the candidate digest before reading bindings.

| Requirement | Mapping and reverse check | Limit |
|---|---|---|
| TS 24.501 §§8.2.1, 8.2.3, 8.2.25, 9.11.3.10 | Direct LV or TLV at positions 7, 8, 13. C3 keeps each tag, bound, order and condition reference. Lossless Normalize shares one C1 ABBA remainder. Compare 12 length and placement cases. | Delegate ABBA value interpretation. Optional-site procedure metadata remains external. |
| §9.11.4.13 and [QoS decision](#a4-repair) | C1 reads operation and count from their actual slices. Two C6 bindings retain distinct list owners. Check all 256 octets for list selection and selected count. | Use the corrected count rule. An absent list cannot establish whole-rule success or trailer validity. |

Check root reachability, ordered edges, constructors and arguments in both directions. Eight mutations cover an orphan IR node, extra plan slot, invalid index, changed order, lost binding, lost root, joint constructor drift and false origin. The reported eight slots measure this projection only. [Admission and compilation](../../language/compilation-design.md#ld-u) still require full guarded scope and orphan analysis, supported exits, recovery, first-error and charged-prefix preservation. No new Generic Gap is established by these samples. Treat the source defects, delegated values and unsupported branches as recorded in the A4 decisions.

<a id="compilation-audit"></a>

### RC1 declaration paths and bounded execution comparisons

Reuse the [pinned inputs and local witnesses](#phase3-witness). This adds structural evidence for A5-COMMON-004 and A6-COMMON-001/002/009. See the [tail decisions](#tail-acceptance) for the receive delta. See `scope-review.json` in `phase3-NAS-RC1` and the [checker](../../../../experiments/poc/phase3/scope_review.py).

**Counting unit.** Expand PB type references per entry, counting each CHOICE arm and list element type once. Include non-wire declarations. Compare the multiset of path, owning type and field number with a reverse traversal from shared slot roots. Check order, real oneof, child types and rule references. Five negative controls change a field number, order, group, child index or rule edge. All fail. No type is orphaned and no path is missing in this graph. Physical plan size and executable reachability are separate questions.

| Scope | RC1 observations | Decision |
|---|---|---|
| 461 types, 1,930 fields | 58 message roots reach 435 types and 5,873 field paths. Six independent IE entries add 26 types and 82 paths. Totals are 1,839 type occurrences and 5,955 paths. | The 26 match the library inventory. Standalone entries confer no message routes. |
| Rules and layouts | Message closure references 795 rules. Independent entries add 38. Across 205 layouts and 903 steps check 606 fields, 30 groups and 24 length references. | The 833 include citations and metadata. References confer no execution authority. |
| Conditions | 489 targets. Of 317 field references, 215 are relative and 102 named. Expansion yields 722 local, 52 ancestor, 53 child and 12 other branches under a common ancestor, totalling 839. | Resolve the nearest applicable owner on the call path. Reject absent or ambiguous candidates. All have structural locations. |
| Discriminators | 726 field sources include 691 siblings, 30 ancestors and five embedded IEIs. A further 104 use wire type octets. | Check owner relations per path. Wire evidence has no synthetic PB provider. |

**Read timing.** Compare encoding order at the first divergence. Metadata contributes 27 earlier and 11 later reads, all unscheduled. The other reads comprise 793 earlier and eight later. All eight apply to send only. Earlier still requires guard and readiness evidence. For the latter, check 36 assignments against actual RC1 directions, expressions and layouts. Reuse the M–U1 and #28 protocol decisions.

| Later source | Comparison | Scheduling constraint |
|---|---|---|
| RegistrationRequest and ControlPlaneServiceRequest, one each | #28 rows 104 and 120. Four cases per message. On send only, container presence requires type presence. | Check supplied presence during measurement. This implication permits type alone and adds no receive missing-field error. |
| IPHC configuration, four | §9.11.4.24. Four send assignments check co-presence of the additional type and container. Type occupies value octet 4. | Obtain an independent value end before locating the extension after three fixed octets. Entry cannot depend on reading the future container. With only the type byte left, retain the type and omit the container under the [tail decision](#tail-acceptance). |
| Standalone EcsAddress, two | §9.11.4.34. Eight send block assignments and 16 comparisons for EAMI, ESPILI and the two children inside a selected block. | Unspecified address hands the rest up. Otherwise first delimit the address and spatial validity contents. Use the remaining region for block detection, read children by their individual flags. Never default flags from an absent block. |

**First error and rollback.** The A6-COMMON-004/006 [budget comparison](../../../../experiments/poc/phase3/charge_cuts.py) reuses the §9.11.4.13 structural projection. At offsets 0 and 3, follow a valid rule by one of two success cases or seven faults. Append valid bytes outside the parent. Count only filter visits and rule staging. Sweep limits from zero to one above demand. Of 72 cases, 36 deny at the predicted bit, 28 return the structural error and eight commit both rules. Failures expose no partial value. The observed end stays within the parent. See `charge-cuts.json`.

Atomic failure in the selected parser and full compiler, guarded availability, delegation, recovery, all charge events and measurement versus emission remain open. These finite checks leave proof status unchanged.

<a id="guarded-review"></a>

### A5–A6 · Guarded reads, reverse mapping and recovery

**Review scope.** Reuse the [previous paths](#compilation-audit), M–U1 type and bit ownership, [#28 cycle classifications](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#cycles-nas) and A4 receive decisions. Fixed inputs are unchanged. The candidate incorporates the tail revisions below. The checks use generated RC1. Proof status for A5-COMMON-004/006 and A6-COMMON-001/002/004/006/009 stays unchanged.

**Bidirectional declaration coverage.** The [declaration IR](../../../../experiments/poc/phase3/declaration_image.py) records types, real groups, values or calls, repetition, PB options and expanded parameters. Preserve explicit defaults, repeated indices and extension identities in occurrence order. The plan indexes calls and parameters. Recover groups and fields from entries and compare against IR and input. Check 461 types, 1,930 fields, 35 real groups, 833 linked rules and 1,023 direct rule references. Each parameter position is used once. Nine mutations cover both field parameter forms, rule contents and references, guards, reads, IR root, entry and index. See `phase3-NAS-RC1/declaration-plan.json`. This IR represents declaration bindings. Full CoreSyntax evaluation, all recovery exits and a publishable ProfilePlan remain open.

**Guarded reads.** The [directional review](../../../../experiments/poc/phase3/directional.py) records 801 non-metadata field reads and 830 discriminator accesses. Of these, 1,442 have structurally earlier sources, 104 use wire type octets and eight use supplied send inputs. The remaining 77 comprise 57 condition reads and 20 selector reads. Count each BOTH reference once.

| Source | Count | Activation and unavailable values |
|---|---:|---|
| SUCI | 50 | 30 condition and 20 selector reads share the format of this identity. Enable only for type 1. Never borrow another occurrence of the ancestor type. |
| SOR | 10 | Update data and header bits share a guard. Five candidates occur in Registration Accept. Registration Complete excludes the other five since 17 octets cannot fit an update of at least 19. |
| Explicit parent presence | 9 | Four RTP flag, two control-plane type, two cause and one request type accesses. Check retention of the correct parent first. Stop the conjunction on absence or exclusion. |
| Optional payload type | 6 | Three each in registration and control-plane requests. Require a retained key from this call. Stop on pending evidence. No typed interpretation after absence or exclusion. Exclude 0, 13 and 14 before the complement. Apply the same key check to both mandatory carriers. |
| ECS | 2 | Read flags only with a known prefix and selected block. An unspecified address bypasses it. |

Under these premises 405 inactive cases skip the load. In 82 active cases a value from a different occurrence leaves the source unavailable. Supplying explicit zero in the right occurrence permits access. Value legality remains separate. Another 72 probes hold or exclude keys and 36 check payload branches. Availability of every earlier provider after arbitrary recovery remains open.

**Historical counterexamples resolved.** The [revised candidate](#tail-acceptance) retains type-only IPHC and explicit zero ECS indicators on receive. Send restrictions remain.

**Charges.** The [prefix checker](../../../../experiments/poc/phase3/prefix_review.py) compares source and indexed routes under the [budget contract](../../language/semantic-contracts.md#charge-contract). Project receive, measurement and emission separately on each declaration path. Count only transitions, selected arms, one element attempt and returns. Compare identity, increments, totals and active peaks per event. When demand rises from p to q, limits in [p,q) first fail here if all other prerequisites hold. Replay q−1 while constraining lower-priority dimensions too. Check first denial and unchanged paid prefix. The 17,865 projections have 172,089 events and 190,482 threshold intervals. Detect five trace mutations including shifted charges with identical totals.

**7D recovery.** Reuse the [independent A4 outcome oracle](../../../../experiments/poc/phase3/a4_acceptance.py). For §8.2.7.54.1 combine one to three items from short and long 02, 03, 04, unknown 46 with embedded tags, 7E and 7F with four tails. Add one truncated parent. Of 1,597 cases, 620 hand off to 4B at the verified end, 976 escalate and one stops on truncation. Count physical occurrences. A malformed first item consumes rank and cannot be replaced. Distinguish observations from retained values. Replay 38,677 dimension thresholds and separately inject failure before each of 15,990 actions. No partial values escape. This set excludes the 4B body and P07. [P07](#p07-exit) is counted separately. See `directional.json`.

**Remaining responsibility.** Compiler reviewers own atomic rejection in the selected parser and full constructor scheduling. Actual repetition, lookahead and rereads, delegate reservation and reconciliation, diagnostic storage and arbitrary recovery depth remain open. Charges use projection units. Static paths do not establish whole-packet feasibility. No A4 expansion or production implementation is authorized.

<a id="tail-acceptance"></a>

### IPHC and ECS · Receive boundary decisions

**Decision.** Reuse [#28 presence analysis](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#presence-nas). Two bidirectional pairings in [6fe9f1d2](https://github.com/odango-chan/jiesheng-codec/commit/6fe9f1d27d4e7a52eadb37670ff8e2b5e64b014d) overconstrained reception. The revised NAS Profile retains both shapes after independent framing. Send keeps a narrower reversible subset. This is a project receive decision. The clauses do not explicitly require every implementation to send or accept these shapes.

| TS 24.501 V19.6.2 evidence | Receive | Restricted send |
|---|---|---|
| [§9.11.4.24 figure and table](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.24) require the type when a container exists and cap the container at 251 octets. No converse is specified. | Value length 3 omits both. Length 4 retains only the type. Length 5–255 retains the type and 1–251 subsequent octets. In `66 04 00 00 01 00` the last byte is explicit type 0 with no container. | Both absent or both supplied. A present container has 1–251 octets. Reject explicit empty because its encoding would equal type alone. Never synthesize the container. |
| [§9.11.4.34 figure 1 and table 1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) use EAMI and ESPILI separately for each child. Neither bit is required to be set. | After independently locating the IPv4, IPv6 or FQDN address and spatial region, read indicators only with a remainder. The final octet of value `00 C0 00 02 01 00` is an explicit zero indicator. Removing it means no indicators. | Keep the prior requirement for at least one child with indicators. Each child follows its flag. Never read absent indicators as default zero. |

ECS remains standalone. Retain table 1 bit order and the conflict with figure 1. Address 15 hands up the remainder. Spare addresses cause whole-IE ignore. Never scan for indicators with an uncertain spatial end. This decides no delegate domain, procedural obligation or whole-message rejection. Unmodified receive-only structures must fail restricted send without silently removing fields.

**Declaration and checks.** The [generator delta](../../../../experiments/poc/nas-rc1/profile_delta.py) splits directions in two condition rules. Two layouts remove shared tail guards and retain ordered leaf fields. At each leaf, `TRAILER_OCTETS` measures from the current cursor to the independent value end. Recompute after the IPHC type. ECS children test address and indicator presence before reading this instance's flags. All eight later field dependencies now apply only to send. Count the three receive remainder tests separately. They use no future fields. Pinned inputs, field numbers and generic syntax stay unchanged.

The [indexed plan check](../../../../experiments/poc/phase3/tail_review.py) reads actual predicates. Four IPHC sites each cover 256 length codes, totalling 1,024 checks. For 1,012 valid lengths also check truncation and successor isolation. Send covers ten shapes. ECS covers 32 address/remainder combinations, 15 valid structures and 60 child truncations. Substituting each of three old guards exposes a difference. Generated PB separately checks zero enum, empty bytes, absence and a present all-zero submessage. See `tails` in `directional.json`. ROHC, PLMN contents and spatial validity are unchanged.

The former candidate digest starts with `7e6b6fca`. In the [initial run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52905263377), two builds agreed and the old digest prevented mixing evidence. Only the generated NAS digest changed after review. The original v8 and independent NEWNAS pins remain intact.

<a id="phase3-exit"></a>

### Final support scope for #7 · NAS

**Technical review complete. Recommend acceptance within this table.** Covers structural mapping, restricted admission and representative plan witnesses for pinned v8 and its RC1 author output. Reuse [M–U1 and #28](#phase3-delta), [table and rule reverse checks](#a4-closeout) and [prior counterexample rulings](#a4-repair). Business semantics, real execution and peer interoperability have separate acceptance. Preserve historical findings at their original versions.

| Scope and evidence | Supported send and receive behavior | Exclusions and stopping points |
|---|---|---|
| Entries and fields | 58 message roots and 6 standalone IE seeds. Map 669 rows by original caption, row and direction. #100 is receive storage only. | Standalone IEs acquire no message route. Structural reachability cannot establish execution for an input. Retain 258 procedure conditions as metadata only. |
| [U1 limits](#a4-delta) and [#28 occurrence relations](#tagged-closeout) | Retain site rulings 4, 4 and 5. Of rows 93–122, 27 O fields check send only and 3 C fields use positive triggers. | A send minimum alone cannot imply a general receive error. No converse. Higher layers decide procedure permissions. |
| [Relay and m3](#nas-acceptance) | Use only LV 21–255 at the Relay site, with shared cap 65535. Downlink type 11 m3 send requires valid route 24. Report unauthorized on valid cause 94 at receive. | No LV-E probing or width retry. Missing, empty or oversized routes exclude send. Cause 94 cannot create a route. Peer edition and both identity captures come later. |
| [Recovery](#guarded-review), [P07](#p07-exit) and [tails](#tail-acceptance) | The first physical occurrence consumes rank. The owning container determines ignore, escalation and successor. Bound 7D/01 and 78 separately. Retain type-only IPHC and explicit zero ECS indicator on receive. | Stop without a trusted outer end. No silent conversion of receive-only shapes to send. Keep both local C2 checks. |
| [Delegate contract](delegated-structure-inventory.md#phase3-contract) and [two INCOMPLETE rows](incomplete-rule-impact-audit.md#a4-restricted) | Hand off known spans only. Bound SOR by the selected shape. Preserve supported filter components and paths without PFPI. | At three QoS sites stop after the unknown component type. In Modification Request Delay Budget, check QFIs first and stop before the filter list at PFPI=1. This path never reaches the unknown component. Neither direction consumes or measures unbounded content. |

**Reverse lookup.** [#28 row 114](#routing-delta) and §5.4.5.3.2–3 share `DlNasTransport.additional_information` for the send occurrence and procedural disposition respectively. See `#28/114` and `5.4.5.3.2-3 / 8.2.11.3` in `support.obligations`. Field 9 points to both. Missing 24 on receive does not violate this O field's presence rule. See the [joint review](../README.md#phase3-review) for lookup instructions.

**Design treatment of two Generic gap rows.** [Candidate bindings](#p07-exit) have been checked against the following local [RC1 expectations](../../language/semantic-contracts.md#basis). Refer failure to the owning call’s recovery contract.

- §9.11.3.39 · `R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY` checks AtMostOne over event_notification, multiple_payloads and payload_content of one PayloadContainer. All absent passes exclusivity. Two present fails. C4 still selects independently on effective type. Missing selector evidence cannot match the complement.
- §9.11.2.10 · `R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING` follows the [AA direction ruling](nas-framing.md#aa-direction). Use wire order within one container before local ignores on receive and emitted order on send. Apply FollowedBy to parameter_type. Each 0040 needs an immediate 0070. A lone 0070 passes this check. A final 0040 or an intervening item fails. Infer neither reverse pairing nor whole-message rejection.

**P03 · Placement design witness.** Reuse the [§9.11.3.30 vectors](placement-vectors.json) and [LadnInformationEntry](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto). SourceContract retains `R-5GMM-LADN-INFORMATION-TAI-TRAILER`, ENTRY-LAYOUT and both length sources. C2 calls two C3 regions in order. In the plan #1 bounds #2, the actual end of #2 alone anchors #3, and #3 bounds the #4 TAI child call. Advance once per segment. Interpret the old C8 label as an RC1 message call edge.

- Place `02 01 61 07 00 00 F1 10 00 00 01` at offset 3 with exclusive parent end 14. #2 occupies [4,6), #3 starts at 6 and #4 occupies [7,14). Send derives 02 and 07 from actual sizes.
- Change only 07 to 08. Proposed end 15 exceeds 14. Fail before entering #4 without borrowing a successor byte. Anchoring #3 to the field start or adding a second trailer advance must also be detected.

The [local check](../../../../experiments/poc/phase3/plan_witness.py) records snapshot and candidate digests, 4 field keys, 5 local slots, IR backreferences and eight graph mutations separately under P03 in `phase3-NAS-RC1/plan-witness.json`. It checks the pair at offsets 0 and 3. An extra byte outside the parent prevents buffer capacity from masking overrun. Only spans and value lengths are checked. The TAI slot marks the called type and exact interval. Child contents and actual writing remain untested. [P07](#p07-exit) is checked separately. The [first run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52907343906) read the bases from a row. Read the shared suite property instead, keeping the vectors intact.

<a id="p07-exit"></a>

### P07 and two C2 exit checks · RC1 delta

**Site-specific length.** TS 24.501 V19.6.2 [§9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) allows zero entries. The three TLV-E header octets comprise one tag and two length octets. The shared [pinned v8](../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto) type allows 0–1784 value octets. The embedded arm omitted the site minimum. The [RC1 generator](../../../../experiments/poc/nas-rc1/build.py) adds bounds only on that arm, preserving the type, field identities and snapshot.

| Source and site | Admission and send | Receive and procedure boundary |
|---|---|---|
| Registration Accept [table 8.2.7.54.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1), [§8.2.7.54.2](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.2) | 01 inside 7D maps to Type6IeContainerEntry field 3. Total 15–1787, value 12–1784. Never send an empty list. | `01 00 00` cannot trigger deletion. Under [§7.7.3.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.3.1) ignore the delimited malformed optional occurrence, retain its physical rank and continue. No handoff after outer truncation. Procedures decide when to provide valid areas. |
| Configuration Update Command [table 8.2.19.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.19.1), [§8.2.19.37](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.19.37) | 78 maps to field 57. Total 3–1787. Preserve explicit empty `78 00 00`. | [§5.4.4.3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.4.3) distinguishes deletion from absence. Absence retains old information. The Codec owns no UE state. Nonempty values still require valid entry syntax. |

**Layout.** Follow figure 9.11.3.96.2 and the two child IE references in the table. TAI length starts at n+1. Repeating m+1 as in the heading would overwrite S-NSSAI. For DNN, S-NSSAI and TAI value lengths d, s, t the entry takes `3+d+s+t` octets. The existing domains bound its frame to 12–223 octets. This necessary condition cannot authorize invalid child lengths, DNN or TAI contents or unauthorized S-NSSAI.

Check the [original P07 pair](placement-vectors.json) and all strict prefixes of the positive at bases 0 and 3. At base 0 the three values occupy [1,3), [4,5), [6,13). [Both frames](../../../../experiments/poc/phase3/a4_acceptance.py) cover lengths 0–1785, giving 3,572 comparisons. The [plan projection](../../../../experiments/poc/phase3/prefix_review.py) adds 18 cases separately from the original 1,597. Twelve hand off to 4B and six escalate at 7E. See `composite.p07` in `directional.json` for repetitions, short values, upper bounds, 459 refusal thresholds and 192 action rollbacks.

**Two historical Generic gap rows.** The [check](../../../../experiments/poc/phase3/exit_checks.py) reads rules, slots and backreferences from the declaration plan. See `exits` in `directional.json`. Existing generic operations express both. Preserve v8 findings and [local predicates](#phase3-exit) without introducing instructions.

- [§9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) and [§9.11.3.40](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.40) · Mutual exclusion maps losslessly to AtMostOne. Among 8 presence masks, all absent passes this check. C4 separately selects one member in the same activation. The 12 bidirectional guards across four owners cover 16 raw codes plus absent, ignored and pending states crossed with 8 masks per site, giving 608 cases. Of these, 192 lack an effective key and 52 pass both local checks. Reserved codes 0, 13 and 14 cannot enter the delegated complement.
- [Table 9.11.2.10.1 note](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) · v8 imposed reverse pairing, a source defect. Retain the existing RC1 correction and bind FollowedBy only for this named rule. Check 341 wire sequences including an intervening unknown code and 121 emitted sequences of lengths 0–4. Received `40 60 70` fails before local ignores. Pairing cannot cross containers. Type projections alone cannot establish empty container validity, application domain or message disposition.

**Reproduction.** The [first run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52908533228) reproduced 201 artifacts across two builds. The old digest `bd695b52` prevented mixing evidence. Only the NAS candidate digest changed. The [next run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52908778314) exposed a fixed-width assumption in the check. Read one-octet widths from layout steps and compare explicit bit widths when present. Restricted scope approval for #7 and full execution verification remain separate.
