# Existing NAS Schema Mapping Plan

[Grammar, lowering and proof design](../../design/generic-codec/grammar-coverage.md)

**Status:** contract, rule links and layout inventory checked. Clause-level review pending  
**Local baseline:** `examples/NAS/`, copied from source commit 73b5a7cba27c92217933cec87d414cf408812888  
**Purpose:** validate the generic Codec design against the existing NAS Schema while minimizing source changes.

[Framing and conversion](nas-framing.md) · [Verification inventory](inventory/README.md)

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

The current package records three INCOMPLETE rules across the full registry and 258 SEMANTIC_ONLY protocol-applicability conditions. These are typed higher-layer metadata, not 258 caller-supplied Context values. Their exact scope and non-use by wire layout are audited in [semantic-only-condition-audit.md](semantic-only-condition-audit.md). The three INCOMPLETE rule IDs and affected message/field paths are mapped separately in [incomplete-rule-impact-audit.md](incomplete-rule-impact-audit.md). Aggregate counts must not be used to infer whole-message support.

## 4.1 NAS-first audit — first evidence pass

**Disposition: PARTIAL INVENTORY / NOT A COMPLETE FIELD-BY-FIELD AUDIT.** This pass reads the pinned local NAS option contract, embedded Registry v8, existing framing inventory, and the mapping plan above. It establishes what the source model already declares and where the generic design must provide semantics. It does not establish that a runtime executes these rules correctly.

### 4.1.1 Reproduced source counts

The Registry v8 embedded in `examples/NAS/schema/nas_rules.proto` contains 833 rule records. Counting the structured `kind` values in that pinned file gives:

| Rule kind | Count | Generic semantic candidate | First-pass disposition |
|---|---:|---|---|
| CONDITIONAL | 380 | Presence + Condition + typed fact/dependency lookup | 122 are wire-executable; 258 are SEMANTIC_ONLY metadata retained but not evaluated by the base structural Codec |
| ELEMENT_LAYOUT | 205 | Sequence + bounded regions + Choice + Repeat + Delegate | Normalize candidate; each step sequence and termination mode needs an explicit plan contract |
| DELEGATED_STRUCTURE | 115 | Bounded Delegate / OpaqueBytes | 113 are marked DELEGATED with boundary_known=true; two are INCOMPLETE with boundary_known=false. Do not equate a known boundary with validated inner contents |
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

Their exact message/field paths and conditional impact are now mapped in [the INCOMPLETE rule impact audit](incomplete-rule-impact-audit.md). None is a blanket failure for an entire NAS message.

The pinned registry contains 258 SEMANTIC_ONLY condition rules. Each has one binding and at least one external context flag. They describe higher-level protocol applicability, not wire framing. The base structural Codec preserves their typed metadata and does not evaluate them. The exact counts, scope/relation distribution, context-key inventory and wire-layout cross-check are recorded in [semantic-only-condition-audit.md](semantic-only-condition-audit.md) and its CSV extract.

### 4.1.2 Wire framing is already richer than BER TLV

The inventory covers nine observed frame shapes across 669 rows. It includes a tenth shape, T, with no occurrence.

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
| Optional IE | O | Dispatch by tag. Absence consumes zero bytes. | Retain sender conditions separately. |
| Conditional IE | C | Recognize the actual tag and check the scope of static conditions separately. | Preserve condition direction and provenance. |
| Repeated IE/list | SequenceOf-like repetition, not necessarily ASN.1 SEQUENCE OF semantics | Count-, marker-, or parent-end termination; enforce progress and preserve order | Candidate mapping; each termination mode requires separate contract |
| V / TV / shared half-octet | BitString / fixed-width scalar | Absolute bit coordinates, MSB convention, shared-octet ownership | Framing examples exist; full Placement composition review pending |
| TLV / TLV-E / LV / LV-E | Length-delimited field | Prefix width, big-endian interpretation, measured contents, parent containment | Framing examples exist; generic Length/BoundedRegion contract remains proposed |
| Alternate IEI | Selector alias / dispatch normalization | Accept declared alternate selector on Decode; emit prescribed primary selector on Encode | 8 registry rules; exact message-scoped alias behavior required |
| Placement segments/trailers | Layout metadata, not an ASN.1 type constructor | Anchor resolution, segment order, ownership, holes, overlap and exact end | 10 rules; generic gap/overlap policy still needs closure |
| Delegated payload | OpaqueBytes or bounded Delegate | Exact handoff region, retention, and whether the delegate must consume all bytes | 113 source-declared boundary-known rules; two incomplete rules; no claim of inner semantic validation |
| Unknown optional IE | Unknown extension/opaque field, if protocol contract permits | Preserve bytes, order and identity/selector as required; otherwise reject explicitly | Must be traced per message/profile; not inferable from a generic Unknown field |
| Security-protected NAS envelope | Envelope + bounded opaque payload | Separate outer header/sequence number/security fields from payload boundary | Existing source metadata; protected-payload interpretation is a separate layer |

“Choice-like” is a relationship at the abstract value level. It does not mean that NAS uses ASN.1 CHOICE tagging. A NAS discriminator may be a wire octet, a sibling field, an ancestor field, or an embedded IEI. Those are different wire plans for the same broad selected-alternative semantics.

#### Message table Presence and observed occurrence

[TS 24.007 V19.3.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.03.00_60/ts_124007v190300p.pdf#page=117) defines M, C and O. [TS 24.501 V19.6.2 §8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=780) uses these classes. Preserve the table entry under [source contract §3](../../design/generic-codec/schema-contract.md). Declare it once per occurrence. Shorthand must recover the class uniquely.

- **M · Mandatory**. The sender includes the IE. The receiver diagnoses a missing mandatory IE on detecting absence.
- **C · Conditional**. Record sender conditions and the receiver's message-local static conditions separately. These can establish missing or unexpected occurrences. Source both static conditions independently. They need not be complements.
- **O · Optional**. A procedure can still require the sender to include the IE. Presence or absence alone cannot trigger those presence errors. An encountered IE still needs its declared framing.

Separate protocol diagnosis from subsequent procedure actions. Keep source relations such as `NECESSARY_ONLY` without adding another set of Presence labels. See [condition relations §6.1](../../design/generic-codec/grammar-coverage.md).

#### Pinned snapshot cross-check

Select fields with `wire_role` from the 58 top-level messages in [5GMM](../../../examples/NAS/schema/nas_5gmm.proto) and [5GSM](../../../examples/NAS/schema/nas_5gsm.proto). Exclude decoder-only evidence and helper types. Group by `presence`. Join each field's `condition_rule_id` to [Registry v8](../../../examples/NAS/schema/nas_rules.proto) by ID for `readiness`. Count occurrences. Other rules may apply even without a direct reference.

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

Apply [Schema contract §3.3](../../design/generic-codec/schema-contract.md) to each classified IE. Require one of M/C/O and one format. V and LV require true. Test tag presence separately from its allowed range. C needs a resolvable condition reference. O may retain one. Resolving the reference does not grant permission to execute it.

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
| NAS-GAP-06 | Placement and trailers | Define coordinate frames, anchors, segment ownership, holes, mutually exclusive overlap and exact parent consumption |
| NAS-GAP-07 | Unknown/alternate IE handling | Define per-profile receive acceptance, preservation, ordering and Encode selector policy |
| NAS-GAP-08 | Delegated payloads | Define exact handoff boundary, retention, delegate contract and full-consumption/remainder policy |
| NAS-GAP-09 | Consistency rules | Decide which relations are static Load checks, structural Encode/Decode checks, or higher-layer protocol validation |
| NAS-GAP-10 | Incomplete rules | Fail closed for affected message/field; no guessed layout and no claim of full-profile support |

#### NAS-GAP-05 and NAS-GAP-06 — termination and trailer order

Flatten nested steps in declaration order within each [Registry v8](../../../examples/NAS/schema/nas_rules.proto) layout. Count a referenced layout only in its own definition. The 205 layouts have 905 steps across seven of nine declared kinds. See [the step inventory](../../design/generic-codec/grammar-coverage.md). Of 80 repetitions, 53 use `CONTAINER_END`, 26 use `ELEMENT_COUNT` and 1 uses `NEXT_MARKER`.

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

**Proposed.** The two [5GSM occurrences](../../../examples/NAS/schema/nas_5gsm.proto) are both O, TLV, IEI `0x29`. The following checks apply only after selecting this IE. The [type definition](../../../examples/NAS/schema/nas_5gsm_ies.proto) provides the variant widths. TS 24.501 V19.6.2 tables 8.3.1.1.1, 8.3.2.1.1 and 9.11.4.10.1 provide the occurrence and direction constraints.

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

**Proposed.** Apply [Schema contract §5](../../design/generic-codec/schema-contract.md) to the preceding order inventory. The two LADN cases below have an initial static comparison of outer offsets. Preserve source placement records for traceability. No case authorizes automatic removal.

| Owner and TS 24.501 clause | Evidence and remaining decision |
|---|---|
| `LadnInformationEntry` §9.11.3.30 | Two one-octet length prefixes. After the DNN, read the TAI length and exactly its value. |
| `ExtendedLadnEntry` §9.11.3.96 | Insert one length and S-NSSAI before the TAI length. Figure 9.11.3.96.2 places the TAI block at n+1. The table heading repeats m+1, overlapping S-NSSAI. Use the figure for this comparison and keep the discrepancy open. |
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

**Proposed for the ten v8 rules only.** Every rule orders contiguous segments after a block. All ten have a candidate sequential representation. No example requires a separate author-facing keyword for a trailer. This conclusion concerns positions. It gives no permission to delete the pinned rules or remove [C7](../../design/generic-codec/grammar-coverage.md) from the generic model. C7 still describes projections onto a shared region and other positioned fields.

Take the cursor immediately after the selected block as the first segment start. A skipped block returns its incoming cursor. Each active segment advances it by its checked width exactly once. Fields sharing one octet divide its bits and advance together. A missing segment has no field binding. A present zero-length segment can still have one. These rules give the same successive starts as an ordered list of adjacent segments by induction. The argument requires identical guards, widths, masks, limits and tail policy. It fails for an unaccounted gap, a nonlocal target or a second writer.

| Group | Cases in [the matrix](placement-vectors.json) | Decision on position and remaining work |
|---|---|---|
| `layout` | P03 LADN, P04 NSSRG, P07 Extended LADN, P10 protocol description | Existing length steps, the local block end or flags determine the cursor. Keep the P07 figure/table conflict open. For P10 use the flags end when the extension is absent. |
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

**Proposed.** This pass checks identity, structural reachability and outer framing. It does not establish that every branch is feasible or every rule is correct. The inputs are the pinned Schema 2.4.0 and Registry v8 from §1. Compile all eight files with `libprotoc 37.0`, include roots `examples/NAS/schema` and `examples/NAS`, the standard includes and `--include_imports`. Decode the FileDescriptorSet with its own options. Do not mix in NEWNAS. The three linked extracts form one evidence set.

| Extract | Key and interpretation |
|---|---|
| [833 rules](schema-rules-v8.csv) | `rule_id` in `nascodec.v1.nas_file.rules`. Owners and outgoing rule references are separate. Constructor candidates follow [R1–R9](../../design/generic-codec/grammar-coverage.md). |
| [669 occurrences](schema-fields-v8.csv) | `field_path` in `ca.protocol.nas.v1` and sibling field number. Encoding order, field identity, primary IEI and aliases are separate. See [framing checks](nas-framing.md). |
| [2,148 origin/rule pairs](schema-paths-v8.csv) | One structural witness per origin and rule. `[]` marks repetition. `@R-…` records a dependency through a registry rule. Lists in the other extracts use a vertical bar. |

Start from each top-level field with a wire role. Follow its options, typed children, type options and referenced rules. Visit a child type once per origin. Traverse alternatives without asserting their guards. Exclude conflict citations from activation edges. Also start from IE types with no typed parent. These paths do not imply top-level dispatch support.

- 377 message fields lead to 795 unique rules through 2,105 pairs. The other 292 fields still have outer framing. Of 43 additional pairs from standalone IEs, five reach rules already seen. The remaining 38 rules occur only under `EcsAddress` (24), `UeParametersUpdateTransparentContainer` (13) and `TimeDuration` (1).
- 1,009 typed option references and 300 registry references resolve. The latter give 291 distinct directed pairs. Fourteen layout rules have only incoming registry references. Fourteen citations in conflict metadata are counted separately. Of 497 option references named `condition_rule_id`, 489 match condition bindings by message and field. Eight nested in alternate IEIs resolve to alias rules.
- The 905 steps include 606 ordinary field targets and 30 real oneof targets (29 variant selections and one discriminator). All 24 length-source field names resolve. All 306 field operands in binding expressions resolve by explicit or binding-local owner. This does not establish availability at the time of use.
- The three incomplete rules can be reached from six distinct message fields. Keep the guard on the affected branch only. See [the path audit](incomplete-rule-impact-audit.md).

**Handling and correctness are independent.** The source readiness stays unchanged. The 258 Direct candidates preserve procedure metadata without running it. The 456 Normalize candidates depend on typed bindings and boundaries. The 114 Delegate candidates include 113 structures and one layout. The three Unsupported entries represent incomplete paths. Two Generic gap entries need a decision on the proposed C2 exit assertion for pairing and mutual exclusion. Neither calls for a new protocol-specific instruction.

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

<a id="m-n-audit"></a>
## M → N supplement audit (2026-12-30)

**PROPOSED / finite POC TESTED / normative closure OPEN.** Evidence: [run 52676126499](https://github.com/odango-chan/jiesheng-codec/actions/runs/52676126499), head `7b982bedb7ec1bc02d807923d83074ef23d52df3`. Reference Go 3cadb105; pinned Schema 73b5a7c / Registry v8. Candidate source M is generated and the T backend materializes legacy layouts for reference execution; the refined 24-fact input is called N. No production source or vendored Schema changed.

### Inventory and reduction

The [228-row fact ledger](m-n-facts-v8.csv) joins every source fact to its historical layout owner's clause and readiness. It records candidate dispositions, not individual clause acceptance. 129 role, 14 entry and one binding declaration (144 total) require no explicit supplement under the candidate. Of 84 other facts, 60 are inferred and 24 remain. Explicit input falls from 228 to 24 (-89.47%) and 9,043 to 1,137 bytes (-87.43%). Retained: 6 guards; 4 length-source links; 4 length widths; 2 shared octets; 2 expansions; 2 readiness states; one each size, scalar, tag, lookahead. 205 historical layouts / 905 steps are all covered by 218 generated plans / 932 steps. Thirteen new wrappers/entries are not extra author declarations. Effective call-edge normalization matches historical programs for the 205 owners. This is not a proof of observable behavior.

### Differential evidence

A selective wrapper projection reproduces 13,928 Decode outcomes and all 1,897 same-input Encode outcomes, including historical errors. The explicit wrapper plus measured-length preflight allows the isolated empty Extended LADN correction (one intentional Encode difference; all Decode outcomes unchanged). Across 408 corpus rows the final combined candidate still reports 339 exact, 3 changed re-encodes, 19 send errors and 47 matched rejects. No new corpus Decode/Encode differential. Prefix (8,442) and append (598) probes agree with reference. The [416-row difference ledger](m-n-policy-differences.csv) contains all changed observations: 370 diagnostic, 29 Decode gains, 4 Decode losses, 11 Encode differences, 2 value differences. They are not 416 distinct defects, nor automatically acceptable changes.

| Family | Observations | Candidate disposition |
|---|---:|---|
| Extended CAG | 4 | 2 gains, 2 diagnostic changes; stride and presence policy review |
| QoS rule | 399 | 392 suffix, 2 qos6, 1 qos, 4 successor probes; independent Rx/Tx and diagnostics open |
| Nested type-6 LADN | 1 | explicit empty list correction |
| Received MBS/TMGI | 12 | 4 gains, 4 changed diagnostics on truncation, 4 Encode corrections |

### Clause checks and residual differences

Target: [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf). The official PDF body was not accessible in this session. The corresponding clause mirror, rather than a full official-edition comparison, was used for the following focused checks.

- [9.11.3.96](https://itecspec.com/3gpp/24.501/s/9.11.3.96): transmit 0–8 entries; each child has its own DNN, S-NSSAI and TAI length. At reception retain the first eight and skip the remaining octets of the IE. This is not symmetric SIZE rejection. The ninth-entry, malformed eighth-entry and following-sibling oracle must be checked separately. The old phantom byte for an explicitly empty list is not required.
- [9.11.4.13](https://itecspec.com/3gpp/24.501/s/9.11.4.13): create requires both tail octets; delete requires neither; modify supports prefix lengths 0/1/2 subject to operation/count constraints. Downlink segregation is spare; network sender cannot assign QRI/QFI zero. Precedence 80 is reserved, but that alone does not prove the receiver must reject. Four success-to-reject differences and all 370 diagnostic changes require an explicit independent rejection/offset oracle (including the 364 QoS diagnostic changes).
- [9.11.3.86](https://itecspec.com/3gpp/24.501/s/9.11.3.86): ordinary CAG IDs occupy four octets each; the LCI/CAILI flags delimit separate lists. Empty ordinary-list cases and ignoring superfluous bytes must follow the exact entry region. Do not infer a receive rejection solely from the sender constraint. Cases still returning UNSUPPORTED_RULE are not conformance passes.
- [9.11.4.30](https://itecspec.com/3gpp/24.501/s/9.11.4.30) and [9.11.4.31](https://itecspec.com/3gpp/24.501/s/9.11.4.31): requested and received TMGI use the referenced TS 24.008 form. The received source/destination pair is present together under IPAE; each address is 4 or 16 octets from IPAT. A fixed address never consumes the next entry. The 526 MBS probes include 14 exact successful round trips and 512 rejected cases. The latter have not all been independently adjudicated.
- [9.11.3.82](https://itecspec.com/3gpp/24.501/s/9.11.3.82) independently demonstrates a receive cap (16 NSSRG values) and bounded skipping. Generalize the mechanism, not message-specific Go branches.

### Public model and gate

Python 3.12.3/protobuf 4.21.12 generated 461 model classes and 1,930 fields. M/L/T stub AST equivalence covers 501 classes including support declarations; all 1,930 normalized field entries are compared. Actual Pyright queries hit 461 classes, 1,929 fields and one keyword access shim (`for`). Buf hit all 427 message sites and 618 Registry rows; group-index navigation is checked separately. The M source directory contains the N facts; T is a compatibility projection for testing only. These checks do not establish production Python/Rust package behavior.

Language and compilation proposal: [language](../../design/schema/language-design.md), [compilation](../../design/schema/compilation-design.md), [semantics](../../design/schema/semantic-contracts.md). Proof plan: [NI-P1–P6](../../verification/formal/formal-verification.md). Retain the 24 facts as candidates until individually justified against source clauses; do not claim that 204 inferred facts are already normatively proved. Independent review, exact receiver policies, unsupported-domain closure and resource/diagnostic refinement remain open.

### Second-pass disposition of retained facts

The 24 explicit rows in the fact ledger now carry focused clause-mirror review notes. The number 24 is a count of the current sidecar input, not a minimality theorem or a demand for 24 new language features. Keep the information, not the historical syntax.

- Four length widths and one fixed SIZE belong to carrier/value type declarations. This relocates information; it does not remove it.
- Three ciphering length links should be typed LENGTH relations to the actual following values. The fourth source fact (Remote UE ID) and the scalar override expose competing representations of one length carrier. Reconcile ownership before eliminating either.
- Shared CIoT/AA octets, tags and two expansions require a unique bit partition or selector/object-set mapping, not a manual program-entry binding.
- Six guards should become typed occurrence presence or branch/phase relations. A guard scheduling switch is not the same as the condition's meaning.
- ePCO's width table must not substitute for container-membership and phase dispatch; unknown alternatives require an independent bounded policy.
- INCOMPLETE and DELEGATED describe the Profile support domain, not abstract type syntax. Preserve the two status facts until independently discharged.

The 144 inferred facts rely on existing typed source metadata, including IE/WIRE framing roles and use positions; ASN.1 abstract types alone cannot determine NAS encoding roles. The closure inferred 23 local scheduling adjustments in the generated backend. Neither the generated compatibility projection nor its message-name-specific test overlays should be included in the normative Runtime. The subsequent O experiment tests a separate fixed-extent inference.

### Receive quota intervention

[Run 52684501061](https://github.com/odango-chan/jiesheng-codec/actions/runs/52684501061) (head `5c04cf9d57d3bff23340312984cff23e2a205c17`) cross-checked 24 real Registration Accept/Type-6 paths against the independent LADN oracle: 22 matched; the ninth entry was retained and malformed bytes after eight caused unexpected rejection. The eighth truncated record was correctly rejected. The [24-row receiver ledger](m-n-ladn-receiver.csv) records before and after observations.

[Run 52685041704](https://github.com/odango-chan/jiesheng-codec/actions/runs/52685041704) (head `a0e435aaf40c01e5bb6fcd4de16a3e07c1151f18`) verifies the isolated bounded-remainder intervention: 24/24 matched, a ninth transmit item was rejected, and the preceding 416-observation ledger still matched exactly after full regression. The policy is configured for this independently bounded occurrence in the test overlay. It is not production Runtime code or evidence of generic resource correctness. The whole supported domain and the other receiver policies remain open.

<a id="n-o-audit"></a>

## N→O fact ownership and directional decisions

**PROPOSED, finite experiment.** N baseline `4948bd31`. Fixed Schema 73b5a7c and Go reference 3cadb105. Test declaration reduction, diagnostic decoding and the receive view independently. The latter two do not affect the reduction count. [Structural and differential replay](https://github.com/odango-chan/jiesheng-codec/actions/runs/52687296452) · [Removal and reception experiments](https://github.com/odango-chan/jiesheng-codec/actions/runs/52688355450).

### Independence of the 24 facts

The [fact ledger](n-o-facts.csv) records each original value, clause, proposed owner and counterexample. Remove only the duplicate SIZE on ConnectionCapabilityIdentifier.identifier. TS 24.501 figure 9.11.4.38.2 assigns one octet per identifier. Reconstruct it from the list element type, sole byte-string field and linked R-DELEGATED-URSP-CC-ID-VALUE. Missing or non-fixed bounds yield no inference. Conflicting bindings, unknown extent and zero width fail. Changing the delegated extent to two changes the inference to two.

| Input | Supplementary facts | Normalized text bytes |
|---|---:|---:|
| M | 228 | 9,043 |
| N | 24 | 1,137 |
| O | 23 | 1,088 |

The reduction from M is 205 facts (89.91%) and 87.97% of text bytes. From N it is one fact (4.17%) and 4.31% of bytes. Count only supplementary inputs. Relocation into types or encoding rules earns no deletion credit. O and N have equal generated rules, publication and bindings across 218 plans and 932 steps. Each of 23 individual removals changes at least one generated rule. Removing both Remote UE declarations together also changes the plan. This measures dependence in the current generator.

- 19 facts can move to explicit type or encoding relations. They cover four measurement sources, four physical widths, six presence conditions, two shared octets, two branch scopes and one tag. Abstract SIZE, declaration order and key ranges cannot recover these facts alone.
- Two more have unresolved dependencies. Under §9.11.4.29, octet 7 delimits the Remote UE ID beginning at octet 8. Check ID formats and successors before unifying length ownership. §9.11.4.6 refers to TS 24.008 §10.5.6.3A and hence §10.5.6.3. Figure 10.5.136 gives eight downlink keys with two-octet lengths. Only 0041, 0051 and 0056 (hex) use them uplink. 0023 cannot define a bidirectional transition. Validate length width, list membership and unknown skipping independently.
- Retain two support facts. ASN.1 types cannot determine INCOMPLETE or DELEGATED.

### Decisions for 416 observations

The [observation ledger](n-o-policy-adjudication.csv) retains original keys, bytes, prior and N results. tx and rx judge the same input separately. kind identifies the original observation. status flags interpretive decisions. STRUCTURE_OK covers field structure only. rx denotes the generic optional IE view after independent framing. Under TS 24.501 §§7.1, 7.7.1 and TS 24.007 §11.4.2 a reserved value or a violation of value syntax makes the IE syntactically incorrect. Treat a bounded invalid optional IE as absent. An outer overrun cannot use that recovery. For nested Type 6, §7.7.3.1 limits recovery to the affected inner optional IE.

| Clause and case | Observations | Transmission | Evidence and generic receive view |
|---|---:|---|---|
| §9.11.4.13 nonzero operation 6 count | 360 | Require zero | Preserve count fault and omit 7A. Of these, 120 also carry 80 and 30 also carry DL QFI zero. Count once |
| Modification tail and note 1 | 19 | Allow 0/1/2 octet prefixes. The second requires the first | Stop at the current rule end without borrowing from the next |
| Reserved precedence 80 | 8 D + 4 E | Prohibit | Keep number as evidence only and omit 7A |
| QFI zero | 4 | Network must not send. No matching UL prohibition in this field clause | Unassigned. Preserve zero and presence. Check flow context separately |
| DL bit 7, TS 24.007 §11.1.4 | 4 | Send zero | Mask spare bit and preserve evidence. UL means segregation |
| §9.11.4.31 and TS 24.008 §10.5.6.13 | 8 | TMGI value length 3 or 6. With IPAE send a pair of 4 or 16 byte addresses | Ignore IPAT when IPAE is clear. Preserve next item |
| MBS destination short by one byte | 4 | Prohibit incomplete pair | Outer extent complete, inner value truncated. Omit optional 71 |
| §9.11.3.86 empty ordinary list with additional IDs | 2 | Check LCI, CAILI and lengths separately | Keep valid additional list |
| Both lists empty, entry length 6 | 2 | Note 2 requires length 4 | Interpret as syntax fault and omit 71. LCI selects a defined length field, so we do not classify it as surplus trailing octets. This is a profile interpretation |
| §9.11.3.96 empty LADN | 1 | Encode explicit empty as 01 0000 | Preserve empty value and sibling 04 0000 |

Column 6 in §8.1 gives informative lengths. The 15–1787 indication in §8.2.7.54.1 cannot by itself exclude empty values. §9.11.3.96 explicitly permits 0–8 entries and a minimum of three octets. Check inclusion under §8.2.7.54.2 separately. An empty list need not satisfy an obligation to provide valid service areas.

7A is optional in §§8.3.7.1 and 8.3.9.1. Apply §§6.4.2.2 and 6.4.2.4 to existing rules and network handling for UL requests. For DL commands apply §6.3.2.4 in order. Retain evidence for b(2), b(5) and note 5A. A nonzero count alone does not prove actual filter presence. The generic view cannot decide cause #84 or commit other IEs in the command.

### Validation and limits

- Structural control uses the N-pairs wrapper folding experiment. All 13,928 decodes and 1,897 same-input encodes matched the reference, including matching failures. This control reproduces the historical empty-value defect. The complete policy differs from the reference.
- The original 416 comprise 370 diagnostic changes, 29 decode gains, four losses, 11 encode changes and two value changes. O diagnostic decoding against the same reference gives 306, 33, zero, 11 and two, totaling 352. Of 128 changed observations, 64 converge to the reference. The 352 count does not measure outstanding protocol defects.
- The 416 observations cover 407 distinct messages. The generic view omits an IE in 374, retains it in 31 and masks a spare bit in two. Cutting one outer byte per row leaves no safe skip boundary. A real 7B ePCO following each of 368 invalid QoS decode cases re-encodes unchanged after omitting 7A. The 256 precedence values × two directions × two DQR settings × two tail lengths give 2,048 tests. Eight reserved cases fail transmission. The remaining 2,040 round-trip exactly. The projection re-parses a buffer. In-place recovery, budget and error offsets remain unproved.
- All 58 message types load. Python generation covers 461 classes and 1,930 fields. Pyright reaches 461 classes, 1,929 fields and one keyword adapter. Buf reaches 427 occurrences and 618 row targets. Among 408 external samples, 339 round-trip exactly, three normalize, 19 fail encoding and 47 fail decoding. The 8,442 prefixes and 598 append cases agree with the reference. Full Schema coverage does not exhaust inputs or procedure states. See [proof obligations](../../verification/formal/formal-verification.md).

### Pinned standards

CI verifies SHA-256 and clause anchors in these official PDFs. Page numbers use PDF order. Anchors fix the evidence. The table above records the interpretation.

- [ETSI TS 124 501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) · PDF 653, 778–780, 802, 821, 849, 853, 1022, 1030–1031, 1071–1072, 1076, 1098–1099, 1113 · `7ecc04ee5d129aaed34748bbe117d64b5bf60c45547c4f6ea7f5a3d0026c543a`
- [ETSI TS 124 007 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf) · PDF 119 · `708502ece5dc2233593f1bcf253e458c9c86b63bf02f561a88083018981ba3dd`
- [ETSI TS 124 008 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf) · PDF 658, 660, 682, 707 · `2bb9cc2a0292561771223812b39ed3a2b88adfa0e60de52acab7d9ae8cb1060e`

<a id="o-p-audit"></a>

## O→P · Independent typed input

**PROPOSED.** Start from O `d3d1ce46`, Schema 73b5a7c and Go 3cadb105. Use the same three pinned standards as [N→O](#n-o-audit). The question is whether a compiler can load the full candidate without the 23-line supplement. Distinguish the native framing test from the comparison projection for Go.

### Ownership and cost

[All 23 decisions](o-p-ownership.csv) have one record each. The migration writes real PB options on the owning declarations. A separate process reads the resulting descriptor without any facts file. It resolves 618 existing rules over 461 structures and 1,930 fields. The comparison process alone reads the old facts and the decision ledger.

| O inputs | P treatment | Explicit option occurrences |
|---|---|---:|
| 2 Remote UE overrides | Remove both. Use the existing measured target | 0 |
| 2 branch expansions | Derive from an absent case, branch predicates and no shared outer guard | 0 |
| 3 QoS tail switches | One ordered prefix. Fields 9 and 10 share the second octet after field 8 | 1 |
| 1 ePCO lookahead | Replace with ordered lists and a directional object set | 1 |
| 15 other inputs | 3 octet sources, 4 widths, 3 selector encodings, 3 presence modes, 2 support limits | 15 |

There are zero standalone supplement lines and 17 option occurrences. One occurrence can contain a table. The compiler still produces 21 internal scheduling parameters plus the already derived fixed extent. Retain the predicates and both support limits. The field numbers in the prefix follow QosRule declarations. They contribute no tag bytes.

| Bytes | O | P expanded | P compact |
|---|---:|---:|---:|
| Message sources alone | 523,127 | 529,670 | 524,490 |
| All schema-directory PB sources | 1,572,260 | 1,579,985 | 1,574,889 |
| Separate supplement | 1,088 | 0 | 0 |
| DescriptorSet | 913,188 | 915,319 | 914,687 |

Exclude unchanged external option imports, generators and test oracles. O does not load the directional audit CSV as a profile input. P includes its key ranges and directional exceptions. The compact form saves 5,096 PB bytes against expanded P. It adds 1,541 bytes against O including its supplement. The compiled descriptor grows by 1,499 bytes. This is a source-ownership improvement with a measurable cost.

### Remote UE context

TS 24.501 §9.11.4.29 figure 9.11.4.29.2 gives the ID extent in octet 7. The ID starts in octet 8. Use R-LENGTH-REMOTE-UE-ID as the sole authority and return to the protocol octet at the measured end. The enclosing context has a separate end. O and the P comparison projection agree on 217 complete rules. Only RemoteUeContext changes. Both generate 218 plans, 932 steps and equal entry bindings.

Exercise UP and CP NAI (including multibyte UTF-8), IMEI, IMEISV and binary UP-PRUK with HPLMN. Test one context, a second context with IPv4, and a disconnected-list sibling. All 15 round-trip. Both backends reject the 30 selected ±1 mutations. Some fail at the following field. A corrupt length need not be detectable at its own offset. Identity contents, other selector combinations and the port indicator versus spare-bit conflict remain outside this evidence.

### ePCO

TS 24.501 §9.11.4.6 refers to TS 24.008 §10.5.6.3A and hence §10.5.6.3. Figure 10.5.136 and table 10.5.154 distinguish list membership from length width. Compare all 69 listed keys in each direction. The network uses two length octets for 0023, 0024, 0030, 0031, 0032, 0041, 0051 and 0056 in hex. Only the last three use two uplink. UL 0004 is explicitly unsupported. Classify 23 UL and 11 DL reserved keys separately.

The native P framing witness checks 131,072 direction/key pairs with a successor, header cuts and a transmit decision at the framing layer. It tests reverse order, long values, parent overflow and unsupported skips. For UL 0001, 0023, 0024, 0031 and 0032, send an empty indicator. Ignore unexpected contents on reception and retain the next unit. A bounded unknown unit alone does not establish the start of the second list. Assuming a common one-octet length for unlisted units is specific to this pinned profile. Require new evidence before extending it.

All 44 targeted ePCO frames reach the correct next boundary in P. The Go comparison adapter can represent only the historical eight-key marker. It round-trips 12 and rejects 32, including empty UL 0023. Round-trip alone does not establish the selected list. These inputs probe framing and include synthetic payloads. No claim is made that all 32 rejections are protocol errors or that delegated payload codecs are complete.

### Reproduction and decision

[Expanded P](https://github.com/odango-chan/jiesheng-codec/actions/runs/52692823064) · [Compact P](https://github.com/odango-chan/jiesheng-codec/actions/runs/52693124795). Inspect the typed-p Schema, rules, table and checks.csv in the workflow artifacts. The Python class ASTs agree. Pyright resolves 461 classes, 1,929 fields and one keyword adapter. Buf resolves 427 occurrences, 618 rule rows and all 17 new annotations. Numeric option values are checked by the compiler. They are outside the IDE reference count.

The comparison adapter preserves the [352 historical observations](#n-o-audit). It cannot validate native ePCO semantics. Retain P as a design candidate pending content dispatch, rejection priority, resource and procedure checks. See [NI-P11 and NI-P12](../../verification/formal/formal-verification.md).

[Direct O/P comparison](https://github.com/odango-chan/jiesheng-codec/actions/runs/52693529294) includes 89 extra probes. All 14,017 decode outcomes and 1,957 same-input encode outcomes agree, including identical failures. Both Go paths reconstruct a cleared ID length in 15 cases and silently overwrite all 15 conflicting lengths. Agreement conceals that failure of the proposed input contract.

A separate preflight measures the selected raw byte-string branch before calling the encoder. It tests a missing, correct, explicitly zero and off-by-one supplied length on each of the 15 complete cases. Only the first two may emit bytes. The zero case relies on an explicit input-presence witness that the implicit PB scalar alone cannot retain. This check is local to the first connected context in the fixtures. It does not change the reference encoder or the public API.

<a id="p-q-audit"></a>

## P→Q · First error and receiver recovery

**PROPOSED.** Q is a finite receiver experiment over P at `93c2b896`. Keep Schema 73b5a7c, Go 3cadb105 and the typed P declarations fixed. The [338 decisions](p-q-adjudication.csv) identify exact wires and diagnostics. L and P are raw comparison results. The 306 changes are failures on both sides. The other 32 rows are P adapter rejections. Join on probe identity and wire before aggregating. The adapter cannot determine protocol truth.

### Sources and decision boundary

Use TS [24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf), [24.007 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf), [24.008 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf) and [24.193 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124100_124199/124193/19.05.00_60/ts_124193v190500p.pdf). CI pins the four digests and checks selected passages. Clause interpretation remains a review decision.

Apply 24.501 §§7.1, 7.7.1 and 24.007 §11.4.2 to an independently bounded optional occurrence. Use a more specific inner rule first. Check the actual message tables in §§8.2.7.1, 8.3.7.1 and 8.3.9.1. The ledger separates first-unit transmission, local action, concurrent evidence and final generic view. PRESENT can contain only a surviving sibling. ABSENT removes the occurrence. Neither decides message acceptance. Preserve evidence for §§6.3.2.4 and 6.4.2.4. In particular, respect the sequence of UE checks, b) 2), b) 5) and note 5A where applicable. A structural count error alone cannot select cause 84.

### Diagnostic decisions

Use absolute zero-based [coordinates](../../design/schema/semantic-contracts.md). The code, anchor and read schedule below are project choices. An old local offset or −1 has no implicit absolute meaning.

| Rows | Sender constraint and evidence | First diagnostic and receiver |
|---:|---|---|
| 300 | §9.11.4.13 operation 6 requires count zero. Both directions, both DQR values, counts 1–15 and five suffixes (empty, 00, 01, 50, 0000) | Count at bit 84, frontier 11. Omit 7A. Keep 60 concurrent reserved precedence values and 30 DL zero QFI transmit exclusions. A dependent tail cannot replace this error |
| 4 | §9.11.4.31 and 24.008 §10.5.6.13. TMGI length 3 or 6, address width 4 or 16. Destination short by one | First missing bit at eight times the outer end. Omit 71. Destination starts at octet 10 plus both widths. Never borrow a following tag |
| 2 | §9.11.3.86 note 2. Both lists empty requires length 4. LCI selects a real zero length field in the observed length 6 entry | Entry length at bit 64, frontier 16. Omit 71 including any following entry. Treating these bytes as a selected field is a profile interpretation |

Example `2e0101c97a0005010002c150` has count 1 and reserved precedence 80. The count controls the tail. P reports a local offset of 5. Q records bit 84, frontier 11 and resume 12. A budget failure before the control read exposes no count. A later failed skip still aborts publication.

### ePCO decisions

24.501 §9.11.4.6 delegates to 24.008 §§10.5.6.3A and 10.5.6.3.1, figure 10.5.136 and table 10.5.154. Each cell covers the empty value and single octet 78, in that order. IDs are hexadecimal. Width is one octet for the first five UL keys and two for all others. Assume supported keys. A receiver lacking support applies the corresponding unit skip rule. A known syntax violation without a narrower disposition triggers optional omission in this profile.

| ID | UL request | DL command | Content authority |
|---|---|---|---|
| 0023 | Keep indicator / discard contents only | Both short, rule needs at least 4 | 24.501 §9.11.4.13 |
| 0024 | Same indicator rule | Both short, flow needs at least 3 | 24.501 §9.11.4.12 |
| 0030 | Missing control / reserved ST 8 and spare LL 11 | Missing control / ASI set without status. Spare bits do not decide | 24.193 §§6.1.6.2–3. The handover exception for PDN Connectivity Request does not apply here |
| 0031 | Same indicator rule | Missing type / unassigned type without a parameter | 24.008 §10.5.6.3.1. Reject 78 under the selected type set. No universal reserved-value rule inferred |
| 0032 | Same indicator rule | Missing selector / ignore ECS on spare selector 8 | 24.501 §9.11.4.34. Prefer explicit ignore once bounded and readable, even below the normal minimum. Interpretive |
| 0041 | Empty / ignore unknown 78 | Same | 24.501 §§9.11.2.10, 7.6.1. Unknown non-comprehension-required IEI, no length follows. Stop at the enclosing unit end. This scope is interpretive. Do not manufacture a length or emit the unknown parameter |
| 0051 | Both lack the four-octet EAP header | Same | 24.501 §9.11.2.2 |
| 0056 | Ignore both short policy messages | Same | 24.501 D.5, D.6.1 and D.8.2.1. PTI alone cannot contain a complete message type |

Of 32 first units, 4 are valid, 4 retain an indicator despite forbidden content, 4 discard a short policy message, 2 discard an unknown AA parameter, 1 ignores ECS and 17 trigger omission. The original 0001 successor has zero length. UL permits the request. DL needs a 16-octet IPv6 address. Record this second fault even after a primary omission. Thus 11 UL views retain ePCO and 21 total views omit it. With a valid DL successor, 4 additional views retain it (0032/78, 0041/78 and both 0056). An ignored value gives no authority to send it.

### Test method and limits

Run the NAS defaults workflow on this audit branch. Inspect q-trace.csv and q-0.log / q-1.log in joint-results. The opt-in overlay attaches at the first optional occurrence in the reference reader. The driver restricts eligibility to the audited shapes. The decoder uses input bytes and the enclosing direction. It has no access to expected rows. It advances the existing reader once and leaves ordinary suffix decoding and message validation in place. As a control only, decode the mandatory prefix plus the sibling separately. Compare its fields and regenerated bytes. The raw wire stays unchanged. A separate canonical ePCO span represents retained units that the historical PB alternatives cannot express.

For every row test a complete sibling, a cut sibling, an outer cut with and without header allowance, retry and six exact and one-short resource limits in each direction. Append 7B after the QoS or MBS occurrence, 7D after CAG and 7A after ePCO. Force each inner successor across the ePCO end with a real outer sibling present. Test all proper step prefixes. Failure may report diagnostic work but exposes no completed message, public cursor or partial send buffer.

In trace order count input consumed or output written, steps, repeated instances, cumulative allocation, peak live bytes and depth. Count a reservation as one step. Charge an occurrence and each unit for logical 16-byte scope storage. Reuse the unit slot. Charge retained bytes separately. Encode charges one private result allocation, each nonempty part and each octet written. Independently reconstruct these vectors from the fixtures. The boundary covers the audited occurrence and the send assembly. It excludes fixture selection, tracing, surrounding Go work, PB allocation and actual heap overhead. [NI-P13–15](../../verification/formal/formal-verification.md#recovery-q) remain open.

### Measured scope

The disabled hook reproduces all 14,017 P decode observations and 1,957 same-input encode outcomes. With recovery active, 1,957 values and 11,422 rejections remain equal. All 1,957 same-input encode outcomes remain equal. Exactly 638 raw failures become generic receiver views. In addition to the 338 ledger entries, 300 operation 6 cases have the same count contradiction with suffixes 503f, 0101, 0141, 0181 and ff3f. The grid has 2 directions × 2 DQR values × 15 counts × 10 suffixes. The extra 300 were outside the diagnostic delta set. Check every wire and multiplicity. The 408 external samples still have 339 exact round trips, 47 decode failures, 19 encode failures and 3 different outputs.

The 338 detailed trials cover 338 sibling successes and late aborts, 16 repaired DL controls, 2,028 single-axis shortfalls per direction and 1,538 decode plus 2,142 send step prefixes. The full Schema includes 58 messages, 461 structures and 1,930 declarations. Python generation and navigation remain under the P gates. This supports equality on the unchanged domain and a scoped change on the remaining cases. It establishes neither unconditional equivalence nor conformance of a general ePCO backend.

<a id="q-r-audit"></a>

## Q→R · Receiver evidence and procedure decisions

**PROPOSED.** Start at Q `92335238`. Use the [pinned editions](#p-q-audit), in particular TS 24.501 V19.6.2 and TS 24.007 V19.5.0. The [99 decisions](q-r-procedure.csv) cover 30 modification slots (including void b4 and separate b7A/B), 20 establishment slots and 49 cross-cutting or procedural rows. Each row identifies wire evidence, an application guard, a decision and its authority. Unprefixed a–d are §6.3.2.4. E denotes §6.4.1.3. The ledger specifies the boundary for these cases. It does not implement every NAS procedure.

### Which layer decides

| Owner | Inputs and outputs | Exclusion |
|---|---|---|
| Public Codec | Load resolves the use. Decode checks bounds, preserves sequence, presence, evidence and usage, and executes the selected bounded projection. Encode checks representability and explicit local send constraints | No session lookup, timer or protocol cause |
| NAS profile | Direction, M/C/O, local IEI table, repetition policy, conditional predicates over message content and recoverable scopes | A sender condition alone cannot require the receiver to reject |
| Procedure | Receiver role, protocol state, PTI history, capabilities, resource admission, existing and provisional rules, final flow associations and responses | A diagnostic alone cannot commit state |

Apply §§7.1–7.8 in precedence order. Distinguish the short message gate, transaction and session identity, type and state, mandatory errors, non-imperative handling, conditional errors and semantic fallback. A retransmission can repeat an earlier response. An inactive session can require status 43. Neither is observable from a bare identifier. Preserve network alternatives and SHOULD strength. §7.1 also qualifies network handling by error thresholds. The UE fallback in §7.8 is status 95 only when no specific semantic reaction applies.

Under 24.007 §11.2.5 a static sufficient condition may establish required presence or absence. An optional IE cannot violate presence just by appearing or being missing. §§7.7.2 and 7.7.3.2 escalate diagnosed conditional errors to the message even inside a container. UE ignores and returns status 100. The network may try processing or ignore with a recommended status. §§7.5.1–3 distinguish ordinary mandatory faults from message-specific release, completion or rejection. The Registration Request EPS NAS message container has presence and length checks only under §7.5.2.

### QoS order and counterexamples

Apply §6.3.2.3 separately within rules, flow descriptions and mapped EPS bearer contexts. Maintain original and tentative state. A filter deletion can refer to the original rule. A precedence collision in a5 refers to the pre-command rule. a7 uses the rule present when detected. GBR checks can require the resulting set, a 5QI lookup or the QFI fallback. No single sort by QRI, QFI or cause preserves these differences.

With an existing nondefault rule 1 outside NB-N1, the two commands below have identical operations in opposite orders. Assume all other gates pass. Both survive raw Go decoding and byte-exact encoding.

| Wire | Procedure witness |
|---|---|
| `2e0100cb7a000801000140010001c0` | Delete then modify. a8 rejects with 83. Discard the provisional deletion |
| `2e0100cb7a0008010001c001000140` | Modify then delete. Complete and commit deletion |

For an existing default rule the first delete invokes a4 and release 83. Repeated deletion of an absent rule can succeed under a11. A malformed count proves no particular list was observed. Keep b5 as a possible coding diagnosis. Do not infer b2 from count alone (note 5A), consume a guessed filter or send cause 84 unconditionally. The generic optional view and the retained diagnosis remain separate. Which surviving diagnosis is actionable after §7 is a procedure decision.

Apply c/d checks to the specified continuation paths in b3, b7 and b8. For b7 the alternative must be another valid rule. For b8 a valid flow can also qualify. The witness uses the residual rejection branch when the continuation guard fails. A command-internal duplicate filter and a collision with an old filter have different outcomes. §6.3.2.4 note 4 discards all command effects on a rejecting fault. §6.3.2.3 note 3 prevents a mapped bearer fault alone from discarding the authorized QoS lists. Defer corrections until the specified completion point. Note 6 permits combining eligible corrections. Cause choice is left to the UE. Implementation capacity and Codec budget exhaustion have independent meanings.

Establishment has its own checks for initial, initial emergency and MA requests and the specified existing-session transfer or handover cases. Under §§8.3.2.1 and 8.3.9.1 the same authorized rules body is mandatory LV-E on establishment and optional TLV-E on modification. An establishment duplicate filter on the default rule can require release 45. A duplicate in the modification command requires rejection 45. §6.4.2.2 uses unassigned identifiers for new requested rules and flows. The SMF decides a rejection under §6.4.2.4.1. Do not transpose UE responses onto this path.

### Container and length audit

Only Registration Accept binds Type6IeContainer. §§8.2.7.54.1 and 9.11.3.98 give 7D a local TLV-E namespace. IDs 01–04 select Extended LADN, location validity and the two Partial NSSAI uses. Zero length can be legal for 01, 03 and 04 under §§9.11.3.96 and 9.11.3.103. Key 02 requires at least 14 value octets under §9.11.3.100. Under 24.007 §11.2.5, 7E/7F are comprehension required. A network sending 7D must account for earlier receiver behavior. Do not use the outer tag table inside the container.

The 264 original-reader controls use a real following 4B IE. Of the 252 unknown keys, 250 skip their own bounded units and 2 escalate. The other 12 cases cover valid entries, a local outer-tag collision, repeated or reordered entries, concurrent faults, inner syntax and incomplete tails. Under §7.7.3.1 a complete invalid optional child is absent locally. An incomplete final child consumes the remaining parent bytes. A truncated parent cannot borrow the following IE. The witness uses physical first occurrence and table order under §§7.6.4.2–3 and 8.1. The trace retains both the malformed first entry and its ignored duplicate. A projected empty list emits no optional container in this trial. Raw evidence still records its presence. These choices need review for overlapping faults. The conditional inner rule is tested as a decision only. All four actual uses are optional.

Keep Q's reversed siblings as cursor stress tests. R follows MBS with 5A, ePCO with 74, CAG with 7D and QoS with 7B. The 74 payload checks the outer contract only. No TS 24.539 validation is implied. Do not extend the Type 6 IE container recovery rule to an arbitrary TLV-E, ePCO or opaque delegate.

Across 427 message IE sites, four upper bounds exceed their carrier. §8.1 makes column 6 informative. Under 24.007 §§11.2.1.1.1–4 the value ceiling for Type 6 is 65,535. Apply that ceiling to the LV-E authorized rules and the two Service-level-AA sites (§§8.3.2.1, 8.3.17.1, 8.3.18.1). Check 65,535 and 65,536 separately. Relay Key Request already records a conflict. §8.2.34.1 specifies LV, limiting the pinned occurrence to 255. §9.11.3.89 specifies Type 6 with two length octets. Keep this width unresolved for production. Do not infer LV-E by retry. The audit leaves upstream declarations untouched.

### Reproduction and limits

Use the NAS defaults workflow and joint-results. Inspect r-sites.csv, r-widths.csv, r-routing.csv, r-decisions.csv, r-establishment.csv, r-container.csv, r-cost.csv and r-replay.log. The two decision matrices take diagnosed predicates as inputs. The 2,880 modification combinations include irrelevant flags and the void slot. The 128 precedence subsets exercise a selected UE path. They do not enumerate reachable sessions.

The Q and R campaign uses 58 messages, 461 structures and 1,930 fields. Compare 14,017 decode observations and 1,957 same-input encode outcomes against the same P baseline. Preserve all 638 bounded changes. Compare their PB values, evidence, cursors, normalized output and costs directly. Of these, 300 route to UE review, 300 to SMF review and 38 to other projections. All 338 original traces match with ordered siblings. The 264 new container controls are a separate experiment. Python generation, Pyright and Buf checks remain enabled.

The declaration graph has 737 reference edges and maximum depth 12 counting the root. In each direction instantiate each edge once, including alternatives. These 922 synthetic schedules test [cost composition](../../design/schema/semantic-contracts.md#ordered-reception). Compare stack execution with composed effects, then compare inline and residual-limit execution in 6,454 trials. Enumerate 3,238 ordered trees with keep/omit choices through 6 nodes, 37,492 failure positions and a depth 4,096 chain. This exercises retained siblings and rollback. Synthetic units do not measure heap usage, legal message counts or all delegated codecs. See [NI-P16–19](../../verification/formal/formal-verification.md#reception-r).

[CI #115](https://github.com/odango-chan/jiesheng-codec/actions/runs/52698801162)

<a id="s-length-audit"></a>
## S · Length limits and Relay Key Request (proposed)

The input is the R experiment over the pinned NAS schema. V counts content octets. A total in a message includes its actual tag and length prefix. TS 24.501 V19.6.2 §8.1 treats column 6 as informative. TS 24.007 V19.5.0 §§11.2.1.1.1–4 give the form and length encoding. The following decisions concern physical limits. They do not make every shorter value valid.

| Mandatory occurrence | Source in TS 24.501 | Decision |
| --- | --- | --- |
| Relay Key Request parameters | §8.2.34.1 LV 22–65537 versus §9.11.3.89 Type 6 | Keep both interpretations explicit. LV caps V at 255. The proposed LV-E caps V at 65535. |
| Establishment Accept, authorized QoS rules | §8.3.2.1 LV-E 6–65538 and §9.11.4.13 Type 6 total 7–65538 | V 4–65535. Without IEI the total is 6–65537. Preserve the following Session-AMBR. |
| Service-level Authentication Command, AA container | §8.3.17.1 LV-E 5–65538 and §9.11.2.10 Type 6 total 4–65538 | Cap V at 65535. Under §6.3.1a.2 send the supplied payload. Include its type when supplied. |
| Service-level Authentication Complete, AA container | §8.3.18.1 LV-E 5–65538 and §9.11.2.10 | Same cap. Under §6.3.1a.3 send the upper-layer payload and echo the type when received. |

### Why the Relay width needs a decision

The pinned ETSI PDFs reproduce the conflicting row and definition on PDF pages 794/980 (V18.14.0), 835/1024 (V19.6.2) and 839/1028 (V19.8.0). The LV interpretation follows the format column. The LV-E proposal follows the explicit Type 6 definition and figure 9.11.3.89.1 with two length octets. The total 65537 is consistent with the latter. The lower total 22 would leave only 20 content octets in LV-E. This covers the service code, nonce and UIT octet (3 + 16 + 1) without any identifier. Keep 21 as a comparison floor only. Require an explicit binding before execution. No automatic fallback or standards correction is implied.

* UIT 0. Under §§9.11.3.89 and 9.11.3.4, start the identity at octet 2. The nested two-octet length survives. Identity contents have a physical ceiling of 233 under LV or 65513 under LV-E after 20 + 2 octets. Validate the selected SUCI separately.
* UIT 1. TS 33.503 V19.2.0 specifies the NAI representation. TS 23.003 V19.6.0 §28.7.11 caps that NAI at 254 octets. For this binding V is bounded by min(carrier, 20 + 254), hence 255 or 274. This is a safe ceiling. Neither attainability nor identifier syntax follows. The Go delegate accepts opaque data. Its 65535 stress case tests framing alone.
* The sole IE without either endpoint is TimeDuration. TS 24.501 §9.11.2.19 references TS 24.301 §9.9.3.68. V19.6.0 gives Type 4 total 5, hence V 3. Record this as an external contract candidate. The current bytes declaration and unversioned delegation alone cannot establish the result.

### What can be omitted

Read the raw 833 rules, the P declarations and the R execution projection independently. Generate S declarations and Python stubs. Compare field identities, reconstituted type limits and every effective form and interval with the Go projection. The latter uses the R engine with isolated descriptor changes. This is a validation adapter.

| Population | Result |
| --- | --- |
| 58 messages, 177 IEs, 226 helpers | 461 structures, 1930 fields, 737 reference edges. 154 CHOICE arms and 94 repeated fields. 34 have SIZE. |
| 177 IE types | 88 equal endpoint pairs, 88 unequal pairs, 1 delegated absence. Only 4 products passed the strict scalar coverage test and matched the old pair. |
| 427 uses, 854 possible endpoints | 407 lower and 390 upper endpoints already inherited. After 3 upper corrections, 800 inherit (93.68%). Keep 20 lower and 34 upper overrides at 48 sites. |
| 218 layouts, 932 steps | 167 calls by layout ID, 15 steps with a named length source. Audit 28 count rules and 5 count cases independently. |
| 82 measurements | 68 following regions and 14 named targets. None include their own length. Keep the constant 1 when deleting an existing QoS rule. |
| 79 statically sized determinants | 4, 6, 8, 16 and 24 bits occur 2, 1, 48, 26 and 2 times. Their direct maxima are 15, 63, 255, 65535 and 16777215. |
| 3 width rules | Fold the ePCO protocol-option default to 8 bits. Keep 16 ePCO container cases and 7 AA cases. The latter also admit an absent indicator. |

The declarations contain 98 enums, 680 entries and 185 explicit scalar range pairs. Starting separately from messages and IEs gives 348 syntactic paths from 70 roots covering all 82 measurements. Of 94 lists, 8 have both SIZE and a default count target binding, 26 only SIZE, 20 only that binding and 40 neither. Check cases, region ends and delegation separately before concluding a list is unbounded.

A two-octet bound is unsafe for both 24-bit ECS determinants viewed in isolation. An enclosing frame can still impose a much smaller limit. For the rejected S-NSSAI lengths the 4-bit ceiling of 15 leaves the independent maxima 4 and 8 intact. S retained NSSAI 72 versus 144 and EAP 1500 versus 1501. [T](#t-joint) revises that disposition. Equality of observed samples cannot justify erasing them.

Under the closed-product hypothesis the four candidates are EthernetHeaderCompressionConfiguration, FiveGsAdditionalRequestResult, FiveGsDrxParameters and NbN1ModeDrxParameters. Each supplies both bounds from bit coverage after erasure. Require separate evidence of closure before adopting the rule outside the experiment. P to S removes 8 type endpoints (352 → 344) and 3 slot endpoints (75 → 72, includes slots outside the 427). Total 427 → 416, down 2.58%. The measured source files shrink from 524490 to 524246 bytes. The descriptor set shrinks from 914687 to 914659 bytes. The Relay width decision remains explicit. These are declaration counts, unrelated to the earlier 416 behavioral differences.

### Independent controls

TS 24.501 §9.11.2.10 table note and figure 9.11.2.10.5 require an associated payload immediately after its type. §§9.11.2.13 and 9.11.2.15 define the components. For a single payload, subtract 3 octets for its tag and length. If preceded by the type, subtract another 3. The largest payload contents are 65532 and 65529 respectively. Other parameters reduce both. A type-only or interrupted pair fails. In the directed control, payload alone succeeds in both messages. The old symmetric check over-rejects 10 targeted cases. Preserve the implication in the structural profile. The decision to supply or echo a type belongs to the procedure.

The AA IE itself can carry a one-octet pending indication. Keep the occurrence floor of 3 only as a control. The separate floor-1 experiment restores 4 short structural round trips. A pending indication alone does not discharge the payload obligation. A single payload needs at least 4 content octets or 7 with the type. Neither sending rule alone authorizes a receive rejection.

### Replay and reproducibility

Run the NAS open types and selector audit workflow. The nas-relations artifact holds generated sources, descriptors and stubs. In joint-results inspect s-types, s-fields, s-enums, s-lists, s-sites, s-steps, s-paths, s-measurements, s-cases and s-counts (CSV). Paths enumerate syntactic references through alternatives. They do not assert joint reachability. Compare s-reference, s-lv, s-wide, s-aa and s-directed probes and the per-input s-wide-errors.csv. Each width is tested without fallback.

* With LV fixed, correcting the four ceilings preserves all 14017 Decode and 1957 same-input Encode observations in the campaign, including the 638 Q recoveries. The LV-E alternative preserves successful values, acceptance and same-input encodings there. Strong diagnostic equivalence fails for [37 rejections](r-s-relay.csv) (1 sample, 34 prefixes, 2 extensions).
* The old LV reader sees length zero. With LV-E, 1 incomplete indicator fails at offset 4 and 33 short bodies fail at offset 6. In 3 complete regions V is 33. After the first 20 octets the 13 remaining start with 01 02, declaring 258 with only 11 available. All fail inside the identity. The engine reports 13 in its child diagnostic. Keep that observation separate from an absolute cursor. Bytes appended after the outer region cannot complete the child.
* Run 90 probes per arm across five arms. In a synthetic SUCI control keep the 13 content octets and insert the inner length. Set outer V to 35. In each matching LV and LV-E profile, an inner length of 12 leaves trailing octets, 13 round-trips exactly and 14 fails the length check. Keep the original sample unchanged.
* Targeted probes exhibit different successful domains. A 21-octet opaque body can round-trip with its own width and fail with the other. At 255 and 65535 test the last encodable value and grow the object on Encode. Check rejected calls publish no partial result and leave input bytes intact. The QoS stress list uses repeated identifiers to exercise framing. It is outside a valid session procedure.
* The arithmetic control checks 1647020 parent, header, suffix and length combinations, exhaustive through 16 bits for the listed widths plus edge cases at 24 bits. Pyright resolves 461 classes, 1929 fields and 1 shim. Buf resolves 427 IE uses. Stub syntax trees match P. These finite checks do not establish equality for every input, budget or external delegate.

See [wire rules](../../design/schema/encoding-rules.md#length-measurement) and [NI-P20–23](../../verification/formal/formal-verification.md#length-s).

[CI #124](https://github.com/odango-chan/jiesheng-codec/actions/runs/52703024915)

<a id="t-joint"></a>
## T · Joint reachability of lengths, delegates and lists

**Proposed.** Start at [S](#s-length-audit) with LV-E selected and the directed AA rule. The target is the selected profile without a compatibility requirement. A representable size, a specification limit and a constructible size answer different questions. All lengths below exclude the enclosing tag and length unless stated. The standard baseline is [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf). Its [§8.1](https://itecspec.com/3gpp/24.501/s/8.1) makes the message length column informative.

### Disposition of all 54 endpoints

The [ledger](s-t-endpoints.csv) covers 20 lower and 34 upper limits at 48 uses. It records the S values even when T supersedes them. A type correction at a previously inheriting use also counts as a change in behavior.

| Decision | Endpoints | Reason |
|---|---:|---|
| Inherit | 21 | [§9.11.2.2](https://itecspec.com/3gpp/24.501/s/9.11.2.2) gives 7–1503 including three header octets. EAP contents are 4–1500 even in LV-E. T replaces the S union. Only Relay Authentication Request loses 1501. |
| Widen the structural input | 5 | Two AA uses inherit 1. Two LP-WUSPS uses and Registration Accept LADN inherit 0. These are experiments on structure. Sending content can require more. |
| Retain until a role selects a branch | 16 | Five fixed identities give ten endpoints. Suggested interface identifier gives two. Slice authentication gives three. SOR acknowledgement gives one. |
| Split by direction | 3 | Two allowed and one requested NSSAI still carry 72 in the control. Replace by an eight-item send obligation and separate receive dispositions. |
| Keep explicit for review | 9 | Four access restrictions, three identity minima, the EAP Request minimum and the port management minimum. |

* Under §§8.2.6.12, 8.2.7.2, 8.2.19.3, 8.2.16 and 8.2.26.2, select the identity role before adding its header. GUTI is 1+10, S-TMSI 1+6 and IMEISV 1+8. The separate [non-IMEISV PEI](https://itecspec.com/3gpp/24.501/s/8.2.26.4) send cases give {7,9} for MAC and EUI-64. A lower bound of 4 cannot pick the identity. Registration and deregistration also need their own sets. Avoid applying send restrictions to every received selector.
* [§9.11.4.10](https://itecspec.com/3gpp/24.501/s/9.11.4.10) gives 1+8 for the suggested IPv6 identifier with SI6LLA clear. [§9.11.2.8](https://itecspec.com/3gpp/24.501/s/9.11.2.8) gives {1,4} for a home-only slice without mapping. A 1–4 interval admits holes. [§8.2.8.2](https://itecspec.com/3gpp/24.501/s/8.2.8.2) selects the SOR acknowledgement with a one-octet header and 16-octet MAC.
* [§5.5.4.4](https://itecspec.com/3gpp/24.501/s/5.5.4.4) and [RFC 3748 §4.1](https://www.rfc-editor.org/rfc/rfc3748.html#section-4.1) justify a five-octet EAP Request minimum with Type. Do not impose this on Success or Failure. [TS 24.301 §9.9.3.3a](https://itecspec.com/3gpp/24.301/s/9.9.3.3a) allows an empty body but requires the first pair together. Keep {2,3} for carrying a restriction. [§9.11.4.27](https://itecspec.com/3gpp/24.501/s/9.11.4.27) delegates the port message to TS 24.539 §8. The minimum 5 requires the selected DS-TT message, not just the NAS frame.
* [§9.11.2.10](https://itecspec.com/3gpp/24.501/s/9.11.2.10) allows a one-octet AA parameter. [§9.11.3.111](https://itecspec.com/3gpp/24.501/s/9.11.3.111) marks octet 3 optional. The reference still invokes the child on empty LP-WUSPS and fails with TRUNCATED instead of INVALID_LENGTH. Select the child only for one remaining octet. No empty request or negotiated send is authorized by this test. [§9.11.3.30](https://itecspec.com/3gpp/24.501/s/9.11.3.30) permits zero LADNs while describing a positive list. Keep the structural empty case separate from the [registration obligation](https://itecspec.com/3gpp/24.501/s/8.2.7.12).

The compiled T experiment removes 26 declarations. Type endpoints stay at 344 and slot endpoints fall from 72 to 46, including slots outside the 427 uses. Total 416 → 390 (−6.25%). The measured sources shrink from 524246 to 523818 bytes and the descriptor from 914659 to 914586. The 21 inherited maxima preserve the old effective limit at those uses. The five relaxations and the inherited Relay change are profile substitutions. None of the other 28 removals is booked.

### Joint constraints and witnesses

* [§9.11.3.38](https://itecspec.com/3gpp/24.501/s/9.11.3.38). The IE permits 8320 content octets. At most 32 definitions of 1+255 yield 8192. A witness uses different category codes and precedences. Each body has three header octets, a selector, a count and 50 five-octet S-NSSAI pairs. Check every prefix from 0 through 8192, a 33rd item and a false count. A single component has at most 250 octets after its count. This gives 125 short S-NSSAI pairs or 14 OS identifiers with empty application values. Requiring one application octet lowers 14 to 13. A nonempty [APN label](https://itecspec.com/3gpp/23.003/s/9.1) lowers the DNN count ceiling to 83. Other components and the optional suffix spend the same budget.
* [§9.11.3.101](https://itecspec.com/3gpp/24.501/s/9.11.3.101). The stated 16 slices cannot all fit in 255 octets. Following the figures, the shortest entry costs 1+2+1+17 = 21. Twelve fit. Eleven short entries and one with SD fill 255. Thirteen need at least 273. One shortest slice leaves 251 octets for at most 14 windows. [§9.11.3.100](https://itecspec.com/3gpp/24.501/s/9.11.3.100) instead reaches 16 × (2+9+2+300×8) = 38608 in the location model.
* [§9.11.3.9](https://itecspec.com/3gpp/24.501/s/9.11.3.9). A partial list carrying k identities costs 4+3k, 7 or 1+6k. Sum logical identities across lists. With 16 the maximum is 112. Eight octets are unreachable. [Partial NSSAI](https://itecspec.com/3gpp/24.501/s/9.11.3.103) allows 15 identities per list, yielding 105 and then 7 × (9+1+105) = 805. The inherited 112 alone misses this constraint. LADN has structural lengths {0} ∪ [10,1712]. Requiring at least one nonempty APN label raises its first positive bound to 11. External naming semantics remain separate.
* [§9.11.3.37](https://itecspec.com/3gpp/24.501/s/9.11.3.37). Each length-prefixed S-NSSAI costs 2, 3, 5, 6 or 9. Nine short entries fit 72. The reference accepts them and rejects nine long ones. For allowed NSSAI retain eight complete entries then ignore the remaining bounded octets. For configured or pending retain sixteen. Do not extrapolate this receive rule to requested NSSAI. For [Alternative NSSAI](https://itecspec.com/3gpp/24.501/s/9.11.3.97) the positive branch has one to eight pairs. Preserve explicit zero for clearing under [§5.4.4.2](https://itecspec.com/3gpp/24.501/s/5.4.4.2) and §5.5.1.3.4.
* For [non-3GPP devices](delegated-structure-inventory.md#device-t) assume a nonempty d-octet identifier. Let a count address bytes, c count active port lists and p count all ranges in the selected connection. Require 2+d+a+c+4p ≤ 255. For d=1 the IPv4 branch without an explicit address fits 62 ranges. IPv6 with a full address fits 58. A dual branch with both addresses and both counts fits 57 total. Both lists cannot independently spend that 57. The 1520 parameter cases test every active split at each frontier and the next total under both widths.

### Reproduction and limits

Inspect the nas-relations typed-t sources and the joint-results s-t-* CSV files. Paths record alternatives, not satisfiability. The list report joins SIZE, COUNT including case targets, source guards, nested lists and delegates. The conditional ceilings use the weakest enclosing capacity across paths and a positive octet charge for progressing lists. They omit unresolved siblings. The evidence-only list has no send bound. Preserve the eight unresolved cardinalities, four branch-dependent cases and incomplete children. The domains file gives exact sets only in its specified projections. Repeated identifiers do not establish procedure legality.

Compare s-directed.log and s-t.log with the same directed AA rule. Compare s-t-seven.log separately. The Go probes use synthetic delegated contents. The empty LP-WUSPS and NSSAI controls expose reference limitations. They do not certify a generic runtime. See [Load](../../design/schema/compilation-design.md#joint-load) and [NI-P24–27](../../verification/formal/formal-verification.md#joint-t).

[CI #129](https://github.com/odango-chan/jiesheng-codec/actions/runs/52706639833) checked 1660 paths (1197 message, 463 IE). Of 94 lists, 55 reach delegated fields and 37 have nested lists. There are 29 COUNT targets for 28 rules. Of 54 endpoints, 37 reach delegates and seven of those also reach lists. These sets overlap. Conditional ceilings exist for 93 lists. The 55 field references under lists involve 48 distinct delegate rules.

The S-directed and T observation multisets matched across 14017 decode and 1957 same-input encode comparisons including 638 recoveries. Pyright resolved 461 classes, 1929 fields and one adapter. Buf resolved 427 uses. Of 69 targeted cases per arm, 32 and 36 respectively round-tripped exactly. The reference also round-tripped 8200 octets with 33 definitions, violating the count. An 8192-byte cap alone would still admit 33 small definitions. For a suspended device it entered an absent connection, so test the width separately with a present address. The extended controls add the small counterexample, active addresses, an isolated seven-bit descriptor and 850 receive prefix cases. No source snapshot or production code changes.

<a id="u1-domain"></a>
## U1 · Reachability by branch, count and recovery (proposed)

Start from [T](#t-joint). Reduce independent declarations while preserving the facts that determine branches, boundaries and receiver outcomes. Only audit outputs change. Check messages and IEs against [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf). CI locates clause numbers in the body of the hash-pinned PDF. Interpretation needs separate review. For ePCO see [TS 24.008 §10.5.6.3](https://itecspec.com/3gpp/24.008/s/10.5.6.3). Lengths below are value octets. Counts require an owning region.

### Use endpoints

The [endpoint ledger](t-u1-endpoints.csv) covers 22 fields. Apply [subtypes and object relations](../../design/schema/type-system.md#refine-u). The experiment models relations with explicit roles. A general ASN.1 compiler remains outside its scope.

| Endpoints | Semantics retained | Decision |
| ---: | --- | --- |
| 10 | Three GUTI uses, 5G-S-TMSI, IMEISV | Select the identity per §9.11.3.4. Including the first octet gives 11, 7 and 9 respectively. Check the arm as well. |
| 6 | Suggested IPv6 interface identifier, SOR acknowledgement, three slice authentication uses | §§9.11.4.10, 9.11.3.51 and 9.11.2.8 give 9 without an extra address, 17 for acknowledgement and only 1 or 4 without mapped components. |
| 3 | Two allowed uses and one requested use | §9.11.3.37 gives 2 through 72 except 67, 70 and 71 for sending one through eight items. Reception depends on role. |
| 5 | Four uses carrying restriction bits and one EAP Request | The restriction flags in [TS 24.301 §9.9.3.3A](https://itecspec.com/3gpp/24.301/s/9.9.3.3a) need the second value octet. A request in [RFC 3748 §4.1](https://www.rfc-editor.org/rfc/rfc3748#section-4.1) needs a four-octet header and Type. Substitute these minima only with the respective subcontracts established. |
| 1 | Non-IMEISV PEI | Select MAC or EUI-64 under [§8.2.26.4](https://itecspec.com/3gpp/24.501/s/8.2.26.4), giving 7 or 9. This proposed revision tightens the inherited maximum too. A nine-octet IMEISV fails this role. |
| 3 | Registration and UE-originated deregistration identity, port management | Keep 4, 4 and 5 pending evidence. [§5.5.1.2.2](https://itecspec.com/3gpp/24.501/s/5.5.1.2.2) and [§5.5.2.2.1](https://itecspec.com/3gpp/24.501/s/5.5.2.2.1) depend on available identities. Minimum length across SUCI grammars remains open. [TS 24.539 §§8.6.1 and 9.3](https://itecspec.com/3gpp/rel-19/24.539/s/8.6.1) give 1+2+2k for capability with k≥1. [§6.4.1.2](https://itecspec.com/3gpp/24.501/s/6.4.1.2) forwards a DS-TT supplied container without establishing a unique message kind there. |

Numeric endpoints fall from 344+46 to 344+21. Nineteen derived endpoints, five conditional endpoints and one revision remove 25 numbers. This adds 19 bindings to 11 roles. Only an independent object relation that determines a role can eliminate its binding. The 25 numbers do not represent 25 eliminated protocol facts.

### Lists and optional components

The [94 rows](t-u1-lists.csv) preserve order, path, clause, guard and disposition. The 43 S rows project local structural counts only. The 33 C rows add assumptions about external syntax, scenario or minimum cost. The four B rows split by branch. The eight U rows analyze positive counts with active zero unresolved. The five R rows give relaxed bounds only. The E row holds receive evidence only. Charge is the item cost. Budget is the available or relaxed region in that scenario. Quota is an independent limit or count capacity. Ceiling is the smaller of the integer quotient and quota. Local witnesses may repeat minimum shapes. They do not establish identifier uniqueness, all delegate memberships or procedure feasibility. Intersect ancestor and sibling constraints before combining results. Independent maxima cannot be added.

* For 7, 8, 9, 18, 20, 24, 26, 28, 29, 31 and 33, a sole list consumes the full region with an independent positive IE minimum. Drop eleven SIZE.min declarations. In 28 every unknown entry might be ignored. Never reapply nonemptiness to retained values. Remove two overstrict minima separately in 12 and 27. [TS 23.122 Annex C.4.1](https://www.etsi.org/deliver/etsi_TS/123100_123199/123122/18.07.01_60/ts_123122v180701p.pdf) permits SOR-CMCI with no rules. [§5.4.4.2](https://itecspec.com/3gpp/24.501/s/5.4.4.2) requires explicit zero-length Alternative NSSAI for clearing. Absence does not clear.
* In 8, 18 and 19 retain the first eight cumulative rejections. Decode the four-bit code in 19 as min(code+1,8). Use 16 for the corresponding five-bit codes in 10, 11, 36 and 37. Seven octets of consecutive TACs can represent several identities. Separate the all-PLMN arm in 9. In 21 retain the first 16 per slice. In 24 at most 4 of 32 blocks carry TAI lists. The original 80 octets in 25 can hold 40 short entries. A limit of 16 follows with distinct membership in the configured set.
* In 31 and 32 each window costs 17, 18 or 26. A block has up to 251 available octets for at most 14 windows. At least 21 per slice excludes 13 in 255. In 55, LCI=0 omits only the length. With LCI=1 the current Schema requires at least one ordinary ID. CAILI=1 costs another two length octets and at least seven contents octets. Both lists cannot consume the whole region. See [T](#t-joint) for the same issue in 75–78.
* For 61, [§9.11.4.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.8) defines create E with a note excluding zero in this release, yet also says to ignore E on create and delete. The sender candidate selects E=1 on create and E=0 on delete. This does not imply receiver rejection. In 67, §9.11.4.12 reserves create E=0 and delete E=1. Both modifications need positive counts. Four and six bits are count capacities. In 63 and 64 apply the explicit zero cases for deletion and unchanged filters in §9.11.4.13 first. Create and replace allow zero. Add needs positive counts. Removing filters uses the identifier list. The PFPI path has no such four-bit count.
* Preserve separate gates for SI and SI-LS in 13–16, QFIPI in 71, MSAI in 81, MSCI in 82 and the PLMN subregion in 86. Neither a starred first item nor a count proves active zero is legal. The one-octet length in 81 fits 31 eight-octet CGIs. A set in 82 costs 24 or 42. Component exclusions in 34, data sets in 52, TMGI and address variants in 68 and 80 and the multi-entry PFPI partition in 70 still need complete membership contracts. Keep constraints justified only by relaxed bounds.
* In 72 and 73 each report has a count octet. A single report fits up to 254 identifiers. At most 127 shortest reports fit. A zero count in [§9.11.4.38](https://itecspec.com/3gpp/24.501/s/9.11.4.38) discards the entire IE. In 91 this release permits one item and a spare format discards the item. A spare value in 92 discards only the value. For 45 the experiment classifies a 33rd definition as an optional IE syntax error under [§7.7.1](https://itecspec.com/3gpp/24.501/s/7.7.1). This proposed interpretation rolls back the IE only in a complete frame. The prefix policy of 44 does not apply.

### Verification scope

[CI #134](https://github.com/odango-chan/jiesheng-codec/actions/runs/52710161471) covers 461 structures, 1930 fields and 427 sites. List SIZE declarations fall from 34 to 21. Counting numeric endpoints, list SIZE declarations and new bindings once each gives 424 versus 405. This excludes role definitions. Protocol PB files shrink from 523818 to 523705 bytes. Including support declarations, source grows from 1574217 to 1574320 and descriptors from 914586 to 914735. Prefer reusing existing object relations. Keep the new role enum experimental.

Compare Python stub syntax trees excluding only the wire_p_pb2 import. Pyright resolves 461 classes, 1929 fields and one adapter. Buf resolves 427 sites and 36 wirep options. The experiment emits 2092 length bitmap rows and 24 operation projections. Bit n marks reachable length n under the row assumptions. For 55 count records the maximum per arm and the bitmap unions all ordinary ID counts in that arm. Full messages have not been constructed for every row. The 351279 local integer checks and 12696 branch checks give finite evidence.

Against the seven-bit T control, both interval expansion and the directional experiment preserve the observation multiset over 14017 decodes and 1957 same-input encoding comparisons, including 638 recoveries. The interval adapter cannot express every branch guard. Test the remaining guards as predicates separately. Exactly 11 of 75 shared directed cases change. One empty LP-WUSPS and four suspended connections now round-trip exactly. Four oversized allowed NSSAIs retain eight items. Two excess definition cases roll back the IE. Eight further cases check following IEs and independent sender overflow. See u1-* and s-u1.csv in joint-results and the [proof obligations](../../verification/formal/formal-verification.md#refine-u).

[CI #135](https://github.com/odango-chan/jiesheng-codec/actions/runs/52710783357) separately relaxed 12 and 27 on the directional descriptor. Full replay still showed no observation delta. Among nine controls, explicit empty Alternative NSSAI in Registration Accept and Configuration Update changed from missing mandatory entries to exact round trips. Absence and a complete pair round-trip. Half a pair remains truncated. All four SOR probes on both sides return INCOMPLETE_RULE during preflight of an unselected GAD delegate. Separately test empty CMCI with the existing ancestor preflight isolation. Selecting the unimplemented contract must still fail. Isolated success cannot certify full receiver conformance.
