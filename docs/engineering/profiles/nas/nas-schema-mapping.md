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
