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
| ELEMENT_LAYOUT | Sequence / message edge / Repeat / Length / Choice / Delegate | Can ordered steps, nested blocks, repeated elements, and explicit termination be normalized compositionally? |
| PLACEMENT | Placement / positioned regions | Are anchors, segment order, shared-octet behavior, and exact boundaries expressible? |
| LENGTH_WIDTH | Primitive / Length | Can width selection and discriminator-dependent cases be represented as typed parameters? |
| ALTERNATE_IEI | Choice / Dispatch | Can primary and alternate wire selectors be represented without an IEI-specific core branch? |
| COUNT | Count / Repeat | Can count source, case selection, and list association be expressed generically? |
| LENGTH_DERIVATION | Length / BoundedRegion | Can measured region, origin, inclusion rules, and case-dependent derivation be represented? |
| CONSISTENCY | Value constraints / cross-field relations | Is this a generic relation contract, a Load constraint, or a Decode/Encode validation rule? |
| DELEGATED_STRUCTURE | Delegate / C1 bytes / BoundedRegion | Is the handoff boundary exact, and can bytes be preserved without claiming inner semantics? |

The table is a mapping agenda. The “Generic design area” column names both CoreSyntax constructors and semantic subfeatures. Length, Count, Condition, and Scope are not additional top-level CoreSyntax constructors; their representation is governed by [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md). The table is not evidence that these constructs are already supported by Jiesheng.

### 3.3 Layout step inventory

The NAS layout language currently declares:

| Layout step | Generic design area | Required semantic questions |
|---|---|---|
| FIXED_OCTETS | Primitive / Reserved region | Constant value, ownership, and whether the region is emitted or merely checked |
| FIELD | Primitive / Value bridge | Field identity, position, width, value constraints, and cursor source |
| LENGTH_FIELD | Length / BoundedRegion | Prefix width, measured region, prefix inclusion, overflow, and parent cursor |
| DISCRIMINATOR_OCTET | Choice / Dispatch | Selector ownership, consumption, and shared-bit rules |
| ONE_OF_VARIANT | Choice | Branch selection, branch boundary, and selected-value presence |
| REPEATED_ELEMENT | Repeat / message edge | Element plan, count or terminator, progress, and tail behavior |
| CONDITIONAL_BLOCK | Presence / Condition / Sequence | Fact availability, absent consumption, and nested cursor behavior |
| END | Sequence / BoundedRegion | Exact terminal boundary and parent cursor result |
| DELEGATED_PAYLOAD | Delegation / C1 bytes | Handoff boundary, ownership, retention, and re-emission |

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
| DELEGATED_STRUCTURE | 115 | Bounded Delegate / C1 bytes | 113 are marked DELEGATED with boundary_known=true; two are INCOMPLETE with boundary_known=false. Do not equate a known boundary with validated inner contents |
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
| Delegated payload | C1 bytes or bounded Delegate | Exact handoff region, retention, and whether the delegate must consume all bytes | 113 source-declared boundary-known rules; two incomplete rules; no claim of inner semantic validation |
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
| §9.11.4.13 Table 9.11.4.13.1, QoS Rule | Finish exactly the selected number of filters. Use the remaining rule extent to distinguish no tail, precedence only or both octets. | Zero filters do not decide the suffix. [NAS-R04](#qos-cases) separates the source discrepancy from procedure restrictions. |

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
- The eight NEXT_MARKER values in `R-EPCO-CONTAINER-LAYOUT` are a historical subset. Use [§4.1.11](#selector-cases) to test list identity, end, short ID and zero-consumption handoff.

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
| `ExtendedLadnEntry` §9.11.3.96 | Insert one length and S-NSSAI before the TAI length. Figure 9.11.3.96.2 places the TAI block at n+1. The table heading repeats m+1, overlapping S-NSSAI. Use [the n+1 decision](#placement-scope) for both directions. |
| `NssrgValuesForSnssai` §9.11.3.82 | Each value is eight bits. End at the local block limit. The UE retains at most 16 values. With 17, skipping the last value must still advance to the block end. |
| `OnDemandNssaiInformation` §9.11.3.108 | Subtract the complete embedded S-NSSAI including its length. A remainder of 0 omits the timer. A remainder of 3 fits the fixed delegated timer. Other sizes cannot select an exact known layout. Load must establish the selection rule. Decode checks the actual remainder. |
| `ProtocolDescriptionEntry` §9.11.4.39 | Length 1 carries only the rule identifier. Otherwise PILPI selects the payload list. If present, its length starts at entry offset 4 with HEIPI clear or 6 with HEIPI set, including the two-octet entry prefix. An absent extension consumes nothing. |
| `ExtendedCagInformationListEntry` §9.11.3.86 | With LCI and CAILI set, the first list has its own length. The snapshot requires at least 4 octets there. For a four-octet first list the second length starts at offset 12 including the two-octet entry prefix. Ignore superfluous end octets as specified. Never reinterpret them as another entry. |
| `CipheringDataSet` §9.11.3.18C | Each shared pair covers `0xF0` and `0x0F`. The delegated start time has width 5. Zero TAI length omits the list. Check the key extent before C0 independently of the tail. |
| `NsagEntry` §9.11.3.87 | Priority takes one octet. The range 0–255 alone does not declare its width. Bind that width and bound the optional length-prefixed TAI block by the NSAG end. |
| `QosRule` §9.11.4.13 | The masks `0x40` and `0x3F` leave `0x80` spare. Bit 7 is also spare on downlink. Bind one octet for precedence and resolve the modification cases below. |

**Offset checks.** Start each LADN at buffer offset 3. Let d, s and t be the DNN, S-NSSAI and TAI value lengths. Walk the Registry length steps and compare every trailer start and end against the segment order. The entry sizes are `2+d+t` and `3+d+s+t`. Vary d over 1–100, t over 7–112 and s over {1, 2, 4, 5, 8}. All 10,600 and 53,000 respective shapes matched. A limit one octet short failed in each case. A limit one octet longer left one unconsumed octet. This last check concerns a single assigned span. A parent can contain further entries. Child content validity and production execution were outside the check.

**QoS check.** See [§4.1.12](#qos-cases) for the count and suffix cross-check. The table-level result does not settle additional procedure constraints.

#### Step 7 decision — can the source omit Placement?

**Position result.** All ten rules order adjacent segments after a block. New declarations can describe these positions directly. Old snapshots are evidence only. See [execution audit](#six-audit).

Take the cursor immediately after the selected block as the first segment start. A skipped block returns its incoming cursor. Each active segment advances it by its checked width exactly once. Fields sharing one octet divide its bits and advance together. A missing segment has no field binding. A present zero-length segment can still have one. These rules give the same successive starts as an ordered list of adjacent segments by induction. The argument requires identical guards, widths, masks, limits and tail policy. It fails for an unaccounted gap, a nonlocal target or a second writer.

| Group | Cases in [the matrix](placement-vectors.json) | Decision on position and remaining work |
|---|---|---|
| `layout` | P03 LADN, P04 NSSRG, P07 Extended LADN, P10 protocol description | Existing length steps, the local block end or flags determine the cursor. Apply the P07 figure coordinate. For P10 use the flags end when the extension is absent. |
| `bound` | P05 Extended CAG, P08 on-demand NSSAI | P05 binds the first repetition to its measured list when LCI is set. Otherwise CAILI must be clear and the entry supplies the limit. P08 requires the declared 0/3 remainder choice after the complete child. Neither predicate may be guessed from an optional field. |
| `width` | P01 QoS, P02 ciphering data, P06 NSAG, P09 PDU address | Supply or independently derive a checked octet width for precedence, key, priority and SMF address respectively (1, 16, 1, 16). P02 can use the fixed origin of octet 19 only after proving the preceding two octets and key fill the prefix without gaps. Resolve the other conditions below. |

- **P01.** Replace container exhaustion at this use site only after reconciling the source with [the counted list contract](#qos-cases). The selected list returns its endpoint to the two suffix segments. The enclosing rule end is a ceiling.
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
- [NAS-R06](incomplete-rule-impact-audit.md#support-cases) counts 7 structural pairs across 6 message fields. The acknowledgement cannot select update data. PFPI excludes a later component decision. Apply [LD-U](../../design/schema/compilation-design.md#ld-u) before claiming any executable scope.

**Handling and correctness are independent.** The source readiness stays unchanged. The 258 Direct candidates preserve procedure metadata without running it. The 456 Normalize candidates depend on typed bindings and boundaries. The 114 Delegate candidates include 113 structures and one layout. The three Unsupported entries represent incomplete paths. Two Generic gap entries need a decision on the proposed C2 exit assertion for pairing and mutual exclusion. Neither calls for a new protocol-specific instruction.

`Defective` is a proposed finding on a specific source relation. It marks the eight [TV boundary conflicts](delegated-structure-inventory.md), the P09 uplink predicate and the CE-18 SD guard. The other 823 remain `Unresolved` for full correctness. Blank review tags are not approval. In particular, a rule containing a wire predicate needs evidence for that use. Finish the 28 nested delegation traces and the standalone boundary, then check independent Encode, Decode and failure witnesses per rule. No source migration or design freeze follows from these counts.

<a id="nas-review"></a>

### 4.1.8 RV-01–07 · A message traced in both directions

**Design witness · not a runtime result.** Compare [TS 24.501 V19.6.2, pp. 779–780](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=781), figure 9.11.3.32.1, [AuthenticationRequest](../../../examples/NAS/schema/nas_5gmm.proto) and [NasKeySetIdentifier / Abba](../../../examples/NAS/schema/nas_5gmm_ies.proto). Table 8.2.1.1.1 gives the occurrence layout. The first half-octet in a pair occupies the low nibble. Bit positions below start at zero from the most significant bit. The selected structural case excludes optional IEs. §§8.2.1.2–5 still govern actual procedure applicability.

| Source | Proposed IR → plan | AR-D · decode `7E 00 56 0D 02 00 00` |
|---|---|---|
| #1–4 · `nas_message`, `nas` | C4 bounded peek → one MessageEntry. C2/C1 consume the header once. | [0,24) → EPD 126, spare 0, security header type 0, message type 86. |
| #5 `ng_ksi`, #6 `spare_half_octet_2` | Bind source positions to disjoint masks. Preserve source identities despite physical order. | [24,28) spare 0, [28,29) `tsc=true`, [29,32) `nas_key_set_identifier=5`. |
| #7 `abba`, `R-DELEGATED-ABBA` | C3 one-octet L counts V only. A message edge enters Abba. C1 preserves raw content. | L [32,40) = 2, V [40,56) = 00 00. End 56. No claim about external security semantics. |
| #8–10 · 21 TV, 20 TLV, 78 TLV-E (hex) | C6/C4. Preserve three applicability bindings without execution. | RAND, AUTN and EAP absent. No optional bytes consumed. |

- **AR-E.** Start from message identity 86, EPD 126, plain header, zero spare bits, false TSC, identifier 3, two zero ABBA octets and absent options. The fourth octet is `(0 << 3) + 3`. The size of V gives L=2. Require `7E 00 56 03 02 00 00`. An identifier of 8 fails before truncating it to three bits.
- **AR-X.** Compare [the same malformed value at adjacent budgets](#fault-cases). Record both the detection position and charged prefix. No failure commits a partial message.
- **AR-T.** Append `20 10` and sixteen opaque octets. Require T [56,64), L [64,72), V [72,200). For `21` followed by sixteen octets, the corresponding TV ends at 192 without L. The latter is a boundary comparison only. The RAND delegation conflict stays open.

### 4.1.9 Source reconciliation and competing interpretations

Static comparison at `9b825fa3c61c2a7cc7b39a11663bb8852c2178a5`. Extract rule IDs from the [registry](../../../examples/NAS/schema/nas_rules.proto). Compare sets with [rules](schema-rules-v8.csv). Join [paths](schema-paths-v8.csv) by origin kind, origin and rule ID. All 833 distinct rules occur in the 2,148 distinct associations. All 2,105 message-field origins resolve to [fields](schema-fields-v8.csv). The other 43 rows use standalone IE origins. This checks keys, not path feasibility.

Match direct `nas` declarations within `nas_message` by file, message, field, field number, type and encoding order. Normalize scalar names to descriptor spelling. All 669 wire rows match. The 670th declaration is [PduSessionModificationRequest.unknown_information_elements](../../../examples/NAS/schema/nas_5gsm.proto) #100. It is `decoder_only`. **PM-X** requires that this collection never emits a wire occurrence. It cannot by itself authorize skipping an unknown IE with no known boundary.

**RV-04 · Two Generic gap rows remain open.** Bind `R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY` to the three presence slots of PayloadContainer. Zero selected slots pass exclusivity alone. Two fail even if bytes agree. A separate selection rule decides completeness. For `R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING`, [0040,0070] passes and [0040,0020,0070] fails under the adjacent one-to-one source policy. [0070] distinguishes a converse constraint from a forward-only rule. Check the normative direction before accepting the stronger relation. Neither hypothesis changes Registry v8.

<a id="rx-cases"></a>

### 4.1.10 NAS-R01 · Receiver oracles · PROPOSED

These cases challenge [#29](https://github.com/odango-chan/jiesheng-codec/pull/29) against the proposed [NAS Profile §4.2](https://github.com/odango-chan/jiesheng-codec/pull/27) and [generic contract](../../design/schema/semantic-contracts.md#receive-policy). Check [TS 24.501 §§7.1–7.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=773), [Table 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076) and [TS 24.007 §§11.2.4–5, 11.4.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=115) independently of the engine. Offsets are zero-based bits relative to each fragment. Use sufficient budget and UE reception unless varied. Outer processing and higher-layer procedure validity are outside these local witnesses.

| ID | Input and scope | Required observation and contrast |
|---|---|---|
| RX-01 | Configuration Update Command `7E 00 54 D1 D2` | Keep #5 from [24,32), ACK=1 and RED=0. Skip excess [32,40). End 40, two attempts. Reverse D1/D2 to get ACK=0 and RED=1. An independent canonical send with just the first value gives `7E 00 54 D1`. |
| RX-02 | AR-D + `20 10` + 16 × `00` + `20 10` + 16 × `11` | Keep the first AUTN at [56,200). Skip [200,344). Reject two outgoing singleton occurrences. Remove the last byte and require truncation at 336. |
| RX-03 | Registration Accept `7D 00 04 01 00 00 FF 4B 01 01` | Keep empty Extended LADN [24,48). FinishTail [48,56). Read #102 at 56, `rec_req=true`, end 80. Changing the outer L to 8 requires truncation at 80. |
| RX-04 | (S)RTP `02 02 02 80 02 02 60` | Physical count 2. Skip [8,32) for payload type 128. Keep index 1 with type 96, end 56. Change 80 to 7F to keep both. Truncating the last entry cannot satisfy count 2. |
| RX-05 | Registration Accept `4B 00 4B 01 01` | Given a confirmed syntax error for empty #102 and no compatible earlier layout, skip the first as malformed and the second as excess. Absent at 40. Proposed mixed-case interpretation. Change the first item to `4B 01 00` for present false at 48. |
| RX-06 | Registration Accept `7D 00 07 4B 00 01 01 01 00 00 4B 01 01` | Inner unknown TLV-E [24,56) cannot select outer #102. Keep the inner 01 at [56,80) and the outer 4B through 104. Change the inner unknown to 7E for CR rejection. |
| RX-07 | Authentication Request optional tail `70 00 01 D1 10 01 00 F0` | Unknown non-CR spans end at 32, 56 and 64. No facts. Replacing 10 by 0F triggers mandatory-information handling. A known out-of-order non-CR item uses its actual width and contributes no value. |
| RX-08 | Registration Accept `4B 02 01 FF` | Known prefix gives `rec_req=true`. Ignore suffix [24,32), end 32. Remove FF and the enclosing span is truncated at 24. |
| RX-09 | Synthetic scoped slots A, alias a, First(2) | A1 a2 A3 keeps indices 0,1. A nested instance restarts at 0. An optional syntax event drops one bounded slot. Change only its class to C or M to obtain ConditionalInformationError or MandatoryInformationError. |
| RX-10 | RX-01 with repeat budget 1 | The second attempt fails at 32 with ResourceExhausted. No partial output or refund. Also fail the diagnostic allocation separately and check the same atomicity. With adequate budget Strict rejects excess while First(1) succeeds. |

**Sources.** Compare [5GMM declarations](../../../examples/NAS/schema/nas_5gmm.proto), [Type 6 container](../../../examples/NAS/schema/nas_5gmm_ies.proto#L12948) and [(S)RTP entries](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1820). RX-01 through RX-08 depend on receiver rules at their specific use sites. RX-09 is synthetic. RX-10 varies budget or policy separately. The snapshot lacks the full action table. These candidate bindings do not describe a loaded v8 execution.

**Additional contrasts.** For RX-07 disorder use Registration Accept `4B 01 01 7D 00 03 01 00 00`. Check against the table order of #101 before #102. Keep #102 then skip out-of-order non-CR #101, ending at 72. For RX-03 also try `7D 00 06 01 00 00 02 00 01 4B 01 01`. The second inner header declares one unavailable octet. Finish at 72 and read the outer 4B there, ending at 96. Never borrow 4B.

**Finite arithmetic checks · 2026-12-29.** Independently compare physical-rank filtering with prefix selection then filtering. Enumerate lengths 0–6 over two valid values, one malformed optional value and one unrelated ignored key, with N=1,2,3. All 16,383 combinations agree. Compare outer mask classification and inner TLV-E classification for all 256 octets. Outer counts are 128 single-octet, 112 TLV and 16 TLV-E. CR counts are 18 outer and 2 inner. For every remaining size r=0–255 and L16=0–65535, compare the guarded subtraction with mathematical total width. All 16,777,216 pairs agree. At r below 3, length is a dummy enumeration input and cannot be read. These checks cover arithmetic and projection only. The vectors above remain runtime NOT_RUN.

<a id="selector-cases"></a>

### 4.1.11 NAS-R02/R03 · Shared and directional selection · PROPOSED

Use [Profile #27](https://github.com/odango-chan/jiesheng-codec/pull/27), [key semantics](../../design/schema/semantic-contracts.md#choice-key) and [SP-01–06](../../verification/formal/formal-verification.md#selector-proof). The following fragments start at bit 0. Ends are exclusive. Check list, branch, facts, cursor and error independently of re-encoding. A boundary probe carries no claim about the complete procedure or embedded value.

**Source → IR → bound row.** The [registry](../../../examples/NAS/schema/nas_rules.proto#L808) declares sharing at lines 808 and 3809. The [5GSM source](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2581-L2602) reads eight bits, while field #8 expects logical 0A. Resolve both presence and width rules through the formatted key. Check the same ownership model on [5GMM](../../../examples/NAS/schema/nas_5gmm_ies.proto#L3676-L3717).

```text
AA     = take8(b) → classify(b) → Nibble(A) → (AA-Pending, NoLength, #8, view(b,01))
CIoT   = take8(b) → (b & E0) >> 5 → 1 → (SMS, Bound(parent), view(b,1F), rest)
ePCO   = (phase, StaticLoad(direction), Fact(item.id)) → (CaseId, L, branch, action)
Req#13 = (Additional, UL, 0023) → (UL23, L8,  SupportRules #3, ignoreExtraContents)
Acc#19 = (Additional, DL, 0023) → (DL23, L16, RulesValue,      exactChild)
```

The last two rows instantiate [Modification Request](../../../examples/NAS/schema/nas_5gsm.proto#L259-L275) and [Establishment Accept](../../../examples/NAS/schema/nas_5gsm.proto#L1193-L1209). The DL row is a required design target. The [v8 value union](../../../examples/NAS/schema/nas_5gsm_ies.proto#L724-L807) offers UL #3/#4 for 0023/0024 and no corresponding typed DL pair. Neither the unknown member nor the fixed 8-bit annotation repairs that conflict. Reject full-scope Load until a versioned correction.

| ID | Input or mutation | Expected observation |
| --- | --- | --- |
| SC-01 | `A1 50 01 01` | Pending, no L. Next IEI at 8, L at 16, service status at [24,32). |
| SC-02 | `AF`, `A0`, `0A` | AF sends canonically as A1. A0 has a reserved value. 0A misses the nibble key. Neither latter input yields a valid pending fact. |
| SC-03 | `F2` | Select 5G-GUTI #12 by 2, preserve upper bits for the child. This prefix alone cannot succeed as a complete identity. |
| SC-04 | `20 01`, `20` | CIoT SMS body [8,16) versus missing body. Keep the separate 3/2/3 range dispute open for the other layout. |
| SC-05 | `40, Ignore, 70` / `70` | Effective FollowedBy passes both. Wire adjacency fails the first. Bidirectional AdjacentPairs fails the second. |
| SC-06 | `7B 00 04 80 00 23 00` | UL23, L8=0, end 56. Under DL the second L octet is missing at 56. No retry. |
| SC-07 | `7B 00 09 80 00 23 00 04 01 00 01 40` | DL23, L16=4, RulesValue [64,96). No second IE header. |
| SC-08 | `7B 00 05 80 00 23 01 FF` | UL ignores contents [56,64). Never deliver FF as a DL value. |
| SC-09 | Replace 23 by 24 in SC-06/07 | UL support #4 versus DL flow descriptions. Check framing before value validity. |
| SC-10 | `7B 00 04 80 00 0D 00` | UL DNS IPv4 request in Additional. Handoff at 32, ID consumed once, end 56. |
| SC-11 | `7B 00 01 80` / `7B 00 02 80 00` | End at 32 without probe versus short ID at 32. Never borrow the next IE. Apply only certified outer recovery. |
| SC-12 | Encode DL23 with UL support, or write bit 01 twice | Reject branch disagreement before output. Reject duplicate ownership at Load. |
| SC-13 | Interleave UL23 and DL23. Fail after a probe or mask merge. | Keep separate CaseIds. Restore the failed frame, preserve diagnostic position and spent work. |

**Static checks at 9b825fa.** These are finite comparisons. SC-01–13 remain unexecuted Codec cases.

- Against [TS 24.501 Table 9.11.2.10.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=876), partition all 256 heads into 16 A-, 5 short L, 1 long L and 234 other codes. Of the 16, eight carry SLAPI=1 and only A1 also clears spare. Each 3-bit projection (07 or E0) maps 32 heads to each code.
- For F0/0E/01, combine 8 offsets × 256 source octets × 256 surrounding patterns. All 524,288 insertions preserve external bits. Compare the intersection formula to enumeration for masks 00,01,07,0E,0F,1F,E0,F0,F8,FF and every normalized pattern pair (143,641 comparisons). Compare pending-state scanning with the projected forward predicate for 5,461 sequences of length 0–6 over ignore, 40, 70 and other. No mismatches.
- Match the 15 direct 7B sites in nas_5gsm.proto (7 UL, 8 DL). Compare the 16 registry rows plus default with [TS 24.008 V19.5.0 §10.5.6.3](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) over 131,072 direction/ID pairs. L16 applies to 0041,0051,0056 both ways and additionally 0023,0024,0030,0031,0032 DL. All widths agree. This says nothing about legality or typed branch coverage.
- Per direction the container table covers 0001–002B, 0030–0032, 0035–0041, 0047–004A, 0050–0052, 0056–0058 and FF00–FFFF (325 codes including reserved and operator codes). These do not intersect the four checked protocol IDs C021, C023, C223, 8021. The 65,207 remaining codes are unclassified by this comparison. Do not infer rejection or complete namespace coverage.

<a id="relation-cases"></a>

#### RV-06/07 · One relation across NAS selection sites · PROPOSED

**Evidence boundary.** Use the [declared relation](../../design/schema/language-design.md#object-sets), [admission checks](../../design/schema/compilation-design.md#ld-table), [REL-P1–P6](../../verification/formal/formal-verification.md#relation-proof) and [Profile #27 §§3.3.1, 7.3](https://github.com/odango-chan/jiesheng-codec/pull/27). This comparison uses the vendored 73b5a7c snapshot at 9b825fa and the width note in TS 24.008 cited above. The TS 24.501 V19.6.2 message and identity bindings here are source observations. Independent clause confirmation for this audit remains open.

**Static extraction and arithmetic**

1. Read each `nas_message` block in [5GMM](../../../examples/NAS/schema/nas_5gmm.proto) and [5GSM](../../../examples/NAS/schema/nas_5gsm.proto). Parse decimal and hexadecimal literals numerically. Keep the [envelope](../../../examples/NAS/schema/nas_5gmm.proto#L7277-L7309) separate. The ordinary code sets equal the nonzero message-type enum sets in [5GMM](../../../examples/NAS/schema/nas_5gmm_common.proto#L42-L83) and [5GSM](../../../examples/NAS/schema/nas_5gsm_common.proto#L49-L69). This checks sets, not the meaning of each name.
2. Compare a linear scan of applicable rows with an index at `256 × EPD + messageType` over all 65,536 pairs of octets after plain-header classification. There are 37 + 20 unique hits, 65,479 misses and no disagreement. A miss here describes only this snapshot. The current codes happen to be disjoint across families. This cannot justify omitting the family or its header layout.
3. In the five-row Language example form the product of 2 EPDs, 5 message codes and 5 bodies. All 50 pass separate column tests. Only 5 are rows. For the [identity enum](../../../examples/NAS/schema/nas_5gmm_ies.proto#L1126-L1135), [members](../../../examples/NAS/schema/nas_5gmm_ies.proto#L1347-L1443) and [typed conditions](../../../examples/NAS/schema/nas_rules.proto#L3351-L3449), keys 0–7 map to fields 18, 14, 12, 13, 15, 13, 16, 17. All 256 first octets agree on the low-bit decision. Of 56 code/member pairs, 8 match. This excludes upper-bit and carrier legality checks.
4. Recheck [the width rule](../../../examples/NAS/schema/nas_rules.proto#L38-L142) across 131,072 pairs. Exactly 11 use L16. For the four proposed 0023/0024 rows, cross 2 directions, 2 IDs, 2 widths and 4 distinct target members. Exactly 4 of 32 tuples satisfy the target design. The two DL members remain absent from v8.

**Required execution witnesses · NOT RUN**

| ID | Input or mutation | Required observation |
| --- | --- | --- |
| REL-01 | `7E 00 56` vs `7E 00 58` | Distinct entries at bit 24. The first prefix still needs a body. |
| REL-02 | `7E 01 56` vs `7E 00` | Protected path without dispatch on 56 versus short key. Neither permits a plain unknown fallback. |
| REL-03 | Offer Authentication Reject under key 7E/56 on Encode | Reject the cross-row combination before publication. |
| REL-04 | Registration Request #7, first identity octet F2 | Select #12. Check high bits within the same octet. Preserve one consuming edge. |
| REL-05 | Shared member #13 with key 3, 5 or no distinguishing evidence | Preserve each supplied code. Reject unresolved inversion. A selected #18 is distinct from no member. |
| REL-06 | Bind SC-06 and SC-07 to their carriers | UL support and DL rules use different widths and targets. Reject a full typed claim with either DL target missing. |
| REL-07 | Permute rows, then add a competing body for key 7E/56 | Permutation is invisible. The duplicate blocks admission even if one body would fail to parse. |
| REL-08 | Optional payload absent, then present without a required reference. Inject failure after entry transfer. | Relation alone passes the absent case. Reject the missing reference when present. On failure discard staged facts and retain charges. |

<a id="qos-cases"></a>

### 4.1.12 NAS-R04 · COUNT, lists and suffixes · PROPOSED

Compare [TS 24.501 V19.6.2 Table 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1071), [filter constraints](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072) and [Note 1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076) to [Profile #27 §8](https://github.com/odango-chan/jiesheng-codec/pull/27), [LD-C](../../design/schema/compilation-design.md#ld-c) and [QC-P1–P6](../../verification/formal/formal-verification.md#count-proof). Only the IE structure is compared. A local failure does not itself choose a message disposition.

#### Source → IR → proposed specialization

Use Schema 2.4.0 at 73b5a7c, Registry v8 in 9b825fa. Join the [operation enum](../../../examples/NAS/schema/nas_5gsm_common.proto#L136-L142), [QosRule fields](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1031-L1176), [list selection and suffixes](../../../examples/NAS/schema/nas_rules.proto#L1601-L1743), [count](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957), [length](../../../examples/NAS/schema/nas_rules.proto#L2158-L2179) and [P01](../../../examples/NAS/schema/nas_rules.proto#L1864-L1890) by owner and field. QRI is the rule identifier. P is precedence and Q is the octet containing QFI. All offsets below count octets from the start of the value. Intervals exclude the end.

```text
C6 until IE end → C2(QRI #1, L16BE #2, C3(L octets, Exact))
C3 body → C2(control #3/#4/#5, C4(op), C4(P #8), C4(Q #9/#10), exit)
1,3,4 → #7 C6(n, Full(header, c8, C3(c, C6(components), Exact)))
5     → #6 C6(n, Identifier8)
2,6   → NoList, n=0
1     → Full[0,15],  T={2}       2 → NoList,     T={0}
3     → Full[1,15],  T={0,1,2}   4 → Full[0,15], T={0,1,2}
5     → Ids[1,15],   T={0,1,2}   6 → NoList,     T={0,1,2}
```

This sketch names field numbers. C4 binds the admissible interval before iteration. T is the residual length after the list. The [full](../../../examples/NAS/schema/nas_rules.proto#L645-L663) and [identifier](../../../examples/NAS/schema/nas_rules.proto#L24787-L24801) wrappers declare CONTAINER_END. The proposed use-site binding replaces only their outer stop with n. The [component loop](../../../examples/NAS/schema/nas_rules.proto#L625-L637) keeps its own c-octet limit. No such count is inferred for the Non-3GPP Delay Budget wrapper.

Bind [Modification Request #10](../../../examples/NAS/schema/nas_5gsm.proto#L199) to UE send and [Establishment Accept #7](../../../examples/NAS/schema/nas_5gsm.proto#L1022) and [Modification Command #10](../../../examples/NAS/schema/nas_5gsm.proto#L2323) to network send. Check the carrier limit separately. Neither the wrapper type nor operation determines the sender.

#### Independent observations

| ID | Input or mutation | Required observation with sufficient budget |
| --- | --- | --- |
| QC-01 | `01 00 03 60 01 01` / `01 00 03 A0 01 01` | COUNT=0 in the control octet at offset 3 violates both minima. No item or suffix access. |
| QC-02 | `01 00 03 20 01 01` / `01 00 01 80` | Empty selected Full in both. End of list 4, rule ends 6 and 4. |
| QC-03 | `01 00 01 40` / `01 00 03 C0 01 01` | No list. First rule ends at 4. Second takes PQ and ends at 6. Changing L to 2 and appending P to deletion fails. |
| QC-04 | `01 00 03 A1 03 09` | One identifier 3 at [4,5), P=9 at [5,6). No Q. The identifier loop stops before 09. |
| QC-05 | `01 00 04 61 20 01 01 02 00 01 40` | Rules [0,7) and [7,11). First contents [6,7). Change c at 5 to 02. Reject the first child before reading the next QRI. |
| QC-06 | `01 00 06 21 20 01 01 01 01` | Filter ends at 7. Preserve PQ at [7,9). Changing c to 02 would steal P. Zero c also fails. |
| QC-07 | `01 00 04 C0 01 01 01` / `01 00 01 40 FF` | Three residual bytes inside the rule versus an incomplete next rule. Reject at different scopes. |
| QC-08 | `20 01 01` → `10 01 01` / `20 02 01 01` | Full filter fragments. Reject downlink-only match-all and duplicate match-all. Equal component types in different filters do not violate local uniqueness. |
| QC-09 | Network send QRI 1 → 0 or present QFI 1 → 0 | Reject each change independently before output. Check UE send separately. For Q=41 hex preserve segregation on uplink and treat bit 7 as spare on downlink receive. |
| QC-10 | Send 15 → 16 identifiers, Q without P, or an inactive empty wrapper | Reject overflow, invalid shape and wrong branch independently. Never truncate n or publish partial bytes. |
| QC-11 | Fail before a child charge or suffix commit | Preserve the first failure path, position and charges. Restore cursor and tentative facts. No sibling inherits the previous count. |

#### Reproducible finite comparisons

- Enumerate 6 operations × 16 counts. The v8 source selection with global bounds admits 66 pairs. The table admits 64. Only (3,0) and (5,0) differ. Reassemble all 256 control octets from the three masks. Exactly 128 meet the operation and count test across both DQR values.
- Enumerate the four (P,Q) presence pairs for each operation. The v8 biconditionals admit 6 of 24. The IE table and Note 1 admit 14. The eight differences are absence of both or P alone for operations 3–6. Joining the two table predicates by operation yields 158 of 384 triples. No procedure permission follows from this count.
- For each of the 64 pairs, start with the set {0}. Add one width from 3–257 per full item, or 1 per identifier. Add control width 1 and each admitted T. Compare set membership for every 16-bit L with the interval formed by the minimum and maximum sums. All 4,194,304 comparisons agreed. 91,598 passed the arithmetic bound. This ignores component semantics and outer limits.
- An isolated length and cursor calculation matched the 6 positive and 3 negative [P01 vectors](placement-vectors.json). All 44 strict prefixes of the six individual rule examples, including the empty prefix per example, failed exact completion. This tests framing only. No production Codec test, mechanized proof or Placement retirement follows.

<a id="flow-cases"></a>

### 4.1.13 NAS-R05 · QoS Flow Descriptions · PROPOSED

**Question.** Can the current source and generic model express both a value relation inside a repeated description and a total across descriptions? Compare [TS 24.501 V19.6.2 Table 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063), [Notes 1–2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066), [Profile #27 §8.5](https://github.com/odango-chan/jiesheng-codec/pull/27) and [FM-P1–P8](../../verification/formal/formal-verification.md#match-proof).

#### Source evidence before extending the language

Use Schema 2.4.0 at 73b5a7c, Registry v8 in 9b825fa. Join the [description](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1999-L2109), [value union](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2111-L2227), [seven parameter IDs](../../../examples/NAS/schema/nas_5gsm_common.proto#L213-L221) and [layouts](../../../examples/NAS/schema/nas_rules.proto#L692-L763). Bind role and direction by occurrence. The three direct 79 sites are [Modification Request #11](../../../examples/NAS/schema/nas_5gsm.proto#L217-L232), [Establishment Accept #18](../../../examples/NAS/schema/nas_5gsm.proto#L1175-L1190) and [Modification Command #12](../../../examples/NAS/schema/nas_5gsm.proto#L2365-L2380). All use optional TLV-E. Their SEMANTIC_ONLY applicability conditions do not implement parameter checks.

| Source → current IR | Evidence and gap |
| --- | --- |
| [COUNT](../../../examples/NAS/schema/nas_rules.proto#L1960-L1986) → C6 | Count emitted items or use zero on delete. A global 0–63 does not impose create and modify minima or E. Specialize [LD-C](../../design/schema/compilation-design.md#ld-c) by (operation,E). |
| Parameter ID → C4 and [typed values](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2265-L2323) | IDs 04/05 select #6/#7 with magnitude #2. ID 07 selects #9. Per-item types do not relate two items. An opaque unknown member cannot supply an MFBR or EBI fact. |
| [MO condition](../../../examples/NAS/schema/nas_rules.proto#L1837-L1860) → C4 | BOTH and BICONDITIONAL refer to the EBI alternative. The required send implication is `hasEBI ⇒ direction ≠ MO`. Unconditional equivalence falsely requires EBI on network send. If evaluated only inside the selected case, the absent case is unreachable there. Establish guard placement before claiming a runtime fault. |
| [Existing consistency kinds](../../../examples/NAS/nascodec/v1/nas_options.proto#L694-L728) → C2 | Pairing and exclusion alone cannot distinguish equal key lists with different magnitudes or count selected grandchildren. [COUNT sources](../../../examples/NAS/nascodec/v1/nas_options.proto#L619-L624) count constants or encoded elements. Neither gives a filtered aggregate. |

**Proposed plan.** [Declare the constraints](../../design/schema/encoding-rules.md#match-authoring) once. Map `up`, `down` and `identity` to #6, #7 and #9. Map `magnitude` to #2 within the active rate. [LD-M](../../design/schema/compilation-design.md#ld-m) derives the internal [CountWhere](../../design/schema/semantic-contracts.md#match-count) expressions below. The field numbers identify the existing wire tree. This source proposal does not replace a v8 rule.

```text
C3(IE value) → C2(C6(#1 descriptions until end), check B)
description[i] → C2(QFI #1, op #2, E #3, n #4, C6(#5 parameters, n), check U,D)
parameter[j] → C2(ID #1, L8 #2, C3(L8, C4(ID), Exact))
U = CountWhere(description[i], #5[*], case #6 AND #6.#2 = 0, 1)
D = CountWhere(description[i], #5[*], case #7 AND #7.#2 = 0, 1)
B = CountWhere(IE, #1[*].#5[*], case #9, 16)
request → NOT(U = 1 AND D = 1)
local bound → B ≤ 15
```

Use the same projection for the two local flags. Compute B independently over accepted owners. A known malformed value cannot fall back to the unsupported-ID discard. The full UE predicate needs external state. Do not substitute the number of distinct QFIs, the number of descriptions or a sum of successive message counts.

#### Observations for independent review

Hexadecimal fragments use zero-based octet offsets and exclusive ends. Hold request applicability fixed for rate comparisons. Each case isolates its predicate. No complete procedure acceptance is inferred.

| ID | Input or change | Required observation |
| --- | --- | --- |
| FM-01 | `79 00 0D 01 60 02 04 03 01 00 00 05 03 01 00 00 7B 00 01 80` | One description [3,16). Zero magnitudes start at 9 and 14. Reject send. On optional receive report syntax at bit 112, roll back the IE and resume at bit 128 before 7B. |
| FM-02 | FM-01, octet 15 → 01 | Same keys, counts, units and widths. The downlink rate becomes nonzero. No dual-zero violation. |
| FM-03 | `79 00 10 01 60 01 04 03 01 00 00 02 60 01 05 03 01 00 00` | Descriptions [3,11) and [11,19) pass this check separately. No cross-instance pairing. |
| FM-04 | `79 00 10 01 60 03 04 03 01 00 00 FE 01 FF 05 03 01 00 00` | With FE unsupported, discard [8,11). Physical count 3. Witness indices 0 and 2. Diagnose at offset 17, resume at 19. |
| FM-05 | Swap 04 and 05 in FM-01, then separately replace 04 with 02 | Reversal retains the violation. A guaranteed rate does not match. Unit 00 on receipt with magnitude 0001 still gives a positive rate. |
| FM-06 | `01 20 40`, `01 40 00`, `01 60 00` | Only deletion satisfies the header predicate. Nonempty extension has E=0. Malformed L8 cannot create a zero fact. |
| FM-07 | `07 01 50` | EBI 5. UE-originated 5GSM send fails. Network absence passes this direction check. A receive action needs separate authority. |
| FM-08 | 16 distinct description paths, one typed EBI each except the last. Add one there. | 15 → 16. First excess path is description index 15. This tests occurrences only, independent of identity allocation or uniqueness. |
| FM-09 | 14 prior contributions plus one new, versus 15 plus the same new one | Local contribution 1 in both. External totals 15 and 16. Replacing one existing contribution with one leaves the total unchanged. |
| FM-10 | Stage a child crossing the threshold, then undo it. Repeat with budget failure. | No leaked match or witness. An authorized discard retains charges. Resource failure aborts without publication. |
| FM-11 | List containing only `UpZero` and `DownZero` | Each item separately avoids one subtype. The complete list avoids neither. Only the list-level union rejects the pair. |
| FM-12 | 16 descriptions with 0, 15 or 16 EBI occurrences in total | The local size check passes, passes and fails respectively. Applying it to descriptions would fail all three. |
| FM-13 | Remove the projection binding, keeping the type name and comment | Load cannot admit this as an executable constraint. |

#### Finite evidence and limits

- FM-11 uses the seven events and lengths 0–6 below. The union of two whole-list exclusions agrees with the two saturated flags on all 137,257 words. Moving the union inside the element test misses 44,814 violations.
- FM-12 enumerates 0–18 descriptions and every possible prefix contributing one EBI per description, followed by zero contributions. All 190 pairs agree with saturation at 16. A size limit on descriptions falsely rejects 48. These are abstract checks of the local predicate only. No ASN.1 or Protobuf compiler was run. FM-13 is a planned negative test.
- For operations 1–3 compare both E values and all 64 counts. The header predicate admits 63 + 1 + 126 = 190 of 384. The isolated v8 count source and range admit 258. The 68 differences include E and minimum checks. This does not describe actual decoder behavior.
- Enumerate lengths 0–6 over seven events (uplink and downlink MFBR each zero or positive, EBI, other and discarded). Compare two first-witness flags with independent existence tests on 137,257 words. For 937,924 cuts including empty sides, reset both flags at the cut. Flattening the two descriptions falsely reports 72,030 violations. These are abstract projections, including repeated events, without a claim of wire legality.
- Compare all 65,536 binary contribution patterns over 16 descriptions. For three child sizes in 0–16, compare both merge orders with the first 16 paths of direct concatenation, then omit the middle child. All 4,913 triples agree. These comparisons and the FM-01–04 offset arithmetic do not run the Codec or discharge formal obligations.

<a id="value-cases"></a>

### 4.1.14 NAS-R07 · Structured value fidelity · PROPOSED

#### Source inventory

At 9b825fa scan all 8 proto files under the pinned NAS schema directory. For each field marked `value_source: "derived"` retain owner, number, name, cardinality and direct rule ID. Join to the target of the corresponding length or count rule by ID, owner and field. Count each declaration once. Exclude list consumers and layout references. All 109 marked fields are `uint32` with distinct matching rules in 95 owner messages.

| Source | Implicit length | Optional length | Implicit count | Optional count | Total |
|---|---:|---:|---:|---:|---:|
| [5GMM](../../../examples/NAS/schema/nas_5gmm_ies.proto) | 50 | 5 | 13 | 0 | 68 |
| [5GSM](../../../examples/NAS/schema/nas_5gsm_ies.proto) | 25 | 1 | 10 | 5 | 41 |
| v8 | 75 | 6 | 23 | 5 | 109 |

For the shared object, 98 implicit slots are `OutputOnly` candidates. The 11 explicit slots can represent `Checked` but require review of their conditional activation. [LD-V](../../design/schema/compilation-design.md#ld-v) also checks whether a Decode observation can be exported without loss. Counts of eligible declarations give no adapter pass rate.

**Reverse join.** The 82 length and 28 count rules yield one additional target. [Non3gppDevice field 2](../../../examples/NAS/schema/nas_5gsm_ies.proto#L3226-L3246) declares wire provenance and [R-LENGTH-NON-3GPP-DEVICE-ID](../../../examples/NAS/schema/nas_rules.proto#L2310-L2325) measures field 3. Under the [option definitions](../../../examples/NAS/nascodec/v1/nas_options.proto#L929-L933), preserve both facts. Propose reading the low 6 bits on Decode and deriving the octet count on Encode with a read-only shared slot. Check 63 versus 64 before packing. The 2 spare bits supply no extra capacity. Require reviewed ownership before admitting this binding. No snapshot was changed.

#### Independent oracles

Fix the [QoS rule](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1029-L1124) deletion case and sufficient budget. Vary one input while keeping other fields admissible. [Length](../../../examples/NAS/schema/nas_rules.proto#L2158-L2179) and [count](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957) follow independently from the selected operation. Test generated and reflected access separately. The checked alternative uses a separate explicit field or typed map. It is never reconstructed from the implicit message.

| ID | Probe | Required observation |
|---|---|---|
| VB-01 | Protobuf field 2 omitted versus fragment `10 00` | Both implicit getters yield 0. Checked admission fails. Explicit presence preserves the two states. These bytes are Protobuf tags and values only. |
| VB-02 | Decode NAS `01 00 01 40` | QRI 1, L=1, operation 2, DQR false, N=0 present, list unset, no trailer, end bit 32. |
| VB-03 | Shared v8 fields 2 and 5, each omitted or set to 0, 1 or 2 | All yield VB-02 bytes. Neither slot selects or bounds the body. Caller storage is unchanged. |
| VB-04 | Checked length omitted, 0, 1, 2 | Success, `InvalidLength`, success, `InvalidLength`. Compare at field 2 with expected 1 octet. |
| VB-05 | Checked count omitted, 0, 1, 2 | Success, success, `InvalidCount`, `InvalidCount`. Compare at field 5 with expected 0 items. |
| VB-06 | Closed input record supplies field 2 or 5 | Reject the key before measurement, including a matching value. No output. |
| VB-07 | NAS `01 00 00 40` or `01 00 01 41` | Reject the rule locally for L=0 or N=1 respectively. Never repair incoming values from the object. Apply the enclosing receive policy separately. |
| VB-08 | Select empty list on deletion or supply precedence 0 | Reject the active case or forbidden field. A default value cannot hide its presence. |
| VB-09 | [SOR list](../../../examples/NAS/schema/nas_5gmm_ies.proto#L7805-L7828) selected, [AP=1](../../../examples/NAS/schema/nas_rules.proto#L7254-L7294), no entries | An omitted or zero assertion emits `00`. AP=0 with omission emits no prefix. AP=0 with explicit zero fails. |
| VB-10 | Edit VB-09 from one entry to two | New length 10. Stale checked 5 fails. Clearing the assertion allows recomputation. Original observation remains 5. |
| VB-11 | Two rules, only second assertion wrong | Report index 1 and field, retain charges, commit neither rule. Masking the first slot cannot mask the second. |
| VB-12 | Explicit zero passes through an implicit message before checking | Reject the claimed lossless adapter chain at Load. Display JSON and reserialization cannot restore the missing evidence. |
| VB-13 | SC-06 / SC-08, [AdditionalParameter field 2](../../../examples/NAS/schema/nas_5gsm_ies.proto#L728-L744) | An implicit readback can represent the mandatory UL length 0 because the selected layout proves presence. When SC-08 retains the received length 1, a new UL support indication still emits 0. Do not promote the observation to an assertion. |

#### Static comparison and limits

For VB-03–06 form the Cartesian product of the four histories per slot. Across 48 abstract inputs the shared, checked and closed projections accept 16, 4 and 1 respectively. For each accepted case independently pack QRI, L16BE and `2 << 5` with DQR and count zero. All match VB-02.

For each possible active result in a 16-bit length or 4-bit count, compare typed key membership against the predicate “absent or equal” for the same four histories. All 262,208 comparisons agreed. This checks equality only. It includes zero lengths as arithmetic inputs and does not establish their NAS legality. No generated binding, reflection runtime, full message replay or mechanized proof was executed. See [VB-P1–P6](../../verification/formal/formal-verification.md#value-proof).

<a id="fault-cases"></a>

### 4.1.15 NAS-R08 · AR-X first fault and rollback · PROPOSED

Use AR-D in §4.1.8. Fix Decode of [AuthenticationRequest.abba](../../../examples/NAS/schema/nas_5gmm.proto#L147-L158), an LV with [minimum V length 2](../../../examples/NAS/schema/nas_5gmm_ies.proto#L2755-L2763). Assume sufficient work, depth, allocation and diagnostic capacity. No probe crosses bit 32 before checking L. The input cap q counts distinct covered octets. The physical input end E is in bits. Keep q independent of E.

| ID | Bytes following `7E 00 56 0D` | E / q | Expected observation | Charged octets |
|---|---|---|---|---:|
| ER-01 | `01 00` | 48 / 4 | `ResourceExhausted(input_octets_consumed)` at 32, L unread | 4 |
| ER-02 | `01 00` | 48 / 5 | `InvalidLength` at 32, no V read | 5 |
| ER-03 | ∅ | 32 / 4 | `TruncatedInput` at 32 before the charge for L | 4 |
| ER-04 | `03 00 00` | 56 / 5 | `TruncatedInput` at 56, required end 64 | 5 |
| ER-05 | `02 00 00` | 56 / 5 | `ResourceExhausted` at 40 on first V access | 5 |
| ER-06 | `02 00 00` | 56 / 7 | AR-D success, end 56 | 7 |

For ER-01–05 keep stage Decode and field 7. Roll back to call entry, with no committed end or value. Record the position before unwind. A failure to inspect L must not reveal its value. For ER-04 a tighter synthetic child limit of 48 yields `OutOfRegion` at 48. A limit equal to E yields truncation at E. The synthetic limit tests generic containment only.

#### Cross-operation counterexamples

- **ER-07 · Encode.** Stage a write of 3 into the low nibble of `A0` with prior owner mask `F0`. Commit that child, then fail a sibling. Restore `A0` and `F0` and discard appended data. Preserve earlier work and the first output octet charge. No bytes escape.
- **ER-08 · Load.** Take a valid prefix followed by a contradictory declaration. Deny the scan before the contradiction becomes observable, then allow it. Require exhaustion then the static diagnostic at its source path. Neither publishes a plan or a cache entry.
- **ER-09 · Recovery.** Stage a locally ignorable event under NAS-R01. Deny the required skip charge. The call stops with exhaustion, even if the child state was already undone. A deferred protocol diagnosis cannot displace it.
- **ER-10 · Allocation.** Keep 4 live bytes. Allocate and release 3, then request 5. With peak cap 8 the failed allocation leaves cumulative and peak at 7. With cap 9 expect 12 cumulative and peak 9. Keep the cumulative limit sufficient.

#### Reproducible finite comparison

At the L boundary vary L and the number r of available following octets independently over 0–255. Set q to 4 or 5. Compare the ordered predicates `q < 5`, `L < 2`, `L > r` and otherwise ready against a separate index walk that stops before charging V. Compare class, bit position and charged octets. All 131,072 cases agreed. There were 65,536 denied reads, 512 invalid lengths, 32,639 truncations and 32,385 cases ready for V. Readiness says nothing about the remainder of the message.

Compare all 256 over-limit masks for an abstract eight-dimensional unit increment against the lowest failing index. Denial leaves all counters unchanged. Check all 65,536 byte and mask pairs with replacement bits from `53` and undo the selected bits. These are arithmetic checks only. ER-07–09 still require real state and failure injection under the [proof plan](../../verification/formal/formal-verification.md#failure-proof).

<a id="registry-asn1"></a>

### 4.1.16 Registry v8 · ASN.1 expressibility audit · PROPOSED

**Question.** Which rule effects can be expressed as standard value relations? Which facts can be recovered from the existing field declarations? What still requires an explicit contract? The distinction matters. A presence constraint can express a rule once supplied. Knowing the field types alone does not tell us which predicate to choose.

**Result.** Of 833 definitions, 82 have a direct value-level representation in the reviewed subset. A separate 28 have a recoverable field order. No whole rule is approved for removal. Classification is a conservative sufficient test. A rejected shape may admit a richer standard representation after further analysis.

**Inputs and unit.** At 9b825fa, parse the typed [Registry](../../../examples/NAS/schema/nas_rules.proto) and [option contract](../../../examples/NAS/nascodec/v1/nas_options.proto) with the seven other pinned Schema files from 73b5a7c. Match the [audit CSV](registry-asn1-v8.csv) one-to-one to the [existing inventory](schema-rules-v8.csv) by `rule_id`. All 833 IDs, kinds and readiness values agree. All 291 distinct dependency edges resolve. Count a multi-binding rule once. Exclude notes, prose summaries and conflict citations from rule evaluation.

| Rule family | VALUE | ORDER | SPLIT | WIRE | META | HANDOFF | OPEN | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| R1 CONDITIONAL | 81 | 0 | 41 | 0 | 258 | 0 | 0 | 380 |
| R2 ELEMENT_LAYOUT | 0 | 28 | 175 | 0 | 0 | 1 | 1 | 205 |
| R3 PLACEMENT | 0 | 0 | 0 | 10 | 0 | 0 | 0 | 10 |
| R4 LENGTH_WIDTH | 0 | 0 | 0 | 3 | 0 | 0 | 0 | 3 |
| R5 ALTERNATE_IEI | 0 | 0 | 0 | 8 | 0 | 0 | 0 | 8 |
| R6 COUNT | 0 | 0 | 28 | 0 | 0 | 0 | 0 | 28 |
| R7 LENGTH_DERIVATION | 0 | 0 | 0 | 82 | 0 | 0 | 0 | 82 |
| R8 CONSISTENCY | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 2 |
| R9 DELEGATED_STRUCTURE | 0 | 0 | 0 | 0 | 0 | 113 | 2 | 115 |
| **Total** | **82** | **28** | **244** | **104** | **258** | **114** | **3** | **833** |

#### Decision procedure and evidence columns

First preserve SEMANTIC_ONLY as META, DELEGATED as HANDOFF and INCOMPLETE as OPEN. Partition the 458 EXECUTABLE definitions by the tests below. Their verdicts are independent of the older `handling` and `source_status` columns. All nine existing defect findings remain visible through the join. Eight concern HANDOFF and one concerns SPLIT. A status of EXECUTABLE describes the source. It grants no admission to a new plan.

The CSV records source lines, verdict, reason, proposed ASN.1 view, retained responsibility and a structured evidence summary. Plus-separated reason codes may overlap within one row. The final columns record input assignments, total states, accepted states, differences, assignments without a selected member, unbound members and the primary [proof task](../../verification/formal/formal-verification.md#registry-proof). Blank counts mean untested or inapplicable. Every row also requires RA-P1 and RA-P6.

#### VALUE · 82 value relations

Use the [Language rules](../../design/schema/language-design.md#registry-derivation) and the [object set subset](../../design/schema/language-design.md#object-sets). Check every binding before crediting an R1 rule. Require BOTH, an explicit optional or oneof target, no derived target or operand, and no direction dependency. Read values only from unconditional scalar slots. Presence tests can inspect explicit presence. Allow local references and a single unambiguous mandatory child of the referenced type. Retain the full expression tree and the direction of each implication.

- 81 R1 rules contain 158 bindings. By target, 39 use local component constraints, 18 use nested constraints on a mandatory child, and 24 relate a key to oneof alternatives. By implication, 61 rules are biconditional, 14 necessary only and 6 sufficient only. These two breakdowns describe the same population.
- Of the 24, 10 select a member for every tested raw key. Another 13 leave some keys without a selected member. The 837 such assignments include reserved codes and legitimate absent lists. They are not 837 defects. The [N3QAI rule](../../../examples/NAS/schema/nas_rules.proto#L11963-L12212) constrains 15 of 16 members. Its [unknown member #18](../../../examples/NAS/schema/nas_5gsm_ies.proto#L6699-L6707) needs a separate disposition. Preserve that partial relation with component constraints. Do not infer a complete table.
- The final group contains 1 VALUE rule for [R8 mutual exclusion](../../../examples/NAS/schema/nas_rules.proto#L6081-L6103). All three fields may be absent under this rule alone. A mandatory CHOICE would reject that case. Keep the separate selection obligation.

**Recount by candidate notation.** Group by the CSV column `asn1_view`. The 59 `WITH_COMPONENTS` entries cover 39 local constraints, 18 nested constraints, 1 partial N3QAI relation and 1 R8 exclusion. The 23 `COMPONENT_RELATION` entries include 10 total and 13 partial key matches. For partial matches apply the same-row relation of the object set only on the selected domain. Preserve permitted absence outside it with a separate value constraint. Restricting all keys to table membership would change the accepted set. The additional 10 `TABLE_INDEX_ONLY` entries cover 2 width rules and 8 alias rules, all under WIRE.

**Finite check.** Resolve enum literals numerically. Enumerate all bit patterns of each compared scalar and both states of presence operands. Share one coordinate for each repeated reference. Cross these with every target presence mask, or an unset union and each member in turn. Compare the typed expression evaluator against the allowed presence sets. Across 6,057 R1 input assignments the 21,802 states yield 7,584 passes and zero differences. For R8 compare three pairwise exclusions with a population count of at most one on 8 masks. Of these, 4 pass. Taken together 21,810 states yield 7,588 passes. These are predicate checks. They exclude unknown facts, physical reachability and execution.

#### ORDER, SPLIT and WIRE · remaining executable effects

- **ORDER · 28.** Require plain wire fields in declaration order, consecutive encoding order, only simple FIELD steps covering every field exactly once and a terminal END. Compare all 83 field positions. SEQUENCE recovers the order. Widths, bit positions, boundary, step identity and diagnostics still need evidence.
- **SPLIT · R1.** Of 41 rules, first classify 16 with unresolved or optional paths (PATH), then 19 involving derived data (DERIVED), 3 restricted to one operation (OP), 2 using direction (DIR) and 1 with implicit target presence (IMPLICIT). LIST and GUARD flag additional list-presence or guarded-value evidence. A [TMGI length](../../../examples/NAS/schema/nas_rules.proto#L491-L516) cannot derive itself from the field whose presence it decides.
- **SPLIT · R2/R6.** Descend into all nested steps. Of 175 remaining executable layouts, first assign 34 conditional, then 22 variant, 69 repeated, 27 length-bearing and 23 other field layouts. For 28 count rules recover SIZE only on the counted projection. Preserve 25 ordinary count sources and 3 operation-dependent decisions. A zero count need not materialize an empty list.
- **WIRE · 104.** Keep 10 anchor placements, 3 width selections, 8 IEI aliases, 82 length derivations and 1 adjacency rule. A table can index an alias or a width. It cannot supply the send primary, measured region, bit ownership or recovery policy. For the [pairing rule](../../../examples/NAS/schema/nas_rules.proto#L1892-L1916) keep the distinction between v8 adjacency and the proposed directional obligation after receiver filtering.

#### Remaining domains and migration limits

- **META · 258.** All contain context flags. 234 use only flags and 24 also inspect message fields. Retain the entire predicate as [procedure metadata](semantic-only-condition-audit.md). Extracting a local conjunct and enforcing it alone can change admissibility.
- **HANDOFF · 114.** Keep one opaque layout and [113 delegated structures](delegated-structure-inventory.md). Of these structures, 43 have fixed sizes, 60 are length delimited and 10 use the enclosing remainder. A size alone cannot validate the delegated value.
- **OPEN · 3.** Apply [the existing impact audit](incomplete-rule-impact-audit.md) to the delay-budget entry, unknown packet-filter component and SOR shape description. No inference of support or fallback follows from a partial shape.

**Review order.** First compare VALUE relations and ORDER witnesses in a shadow model. Preserve the original rule IDs. Check send and receive independently before switching authority. In particular [QoS precedence](../../../examples/NAS/schema/nas_rules.proto#L1644-L1673) can be expressed faithfully even if its protocol interpretation needs correction under NAS-R04. No source change, runtime execution or full protocol conformance is certified here.

<a id="layout-count-audit"></a>
### 4.1.17 Recovering ELEMENT_LAYOUT and COUNT · PROPOSED

**Question.** Hide the R2 schedule and the R6 payload being tested. What can the existing field declarations and independently retained contracts reconstruct? This refines [the 833-rule audit](#registry-asn1) on the same snapshot. Join [205 layouts](element-layout-v8.csv) and [28 counts](count-v8.csv) by rule ID to the original inventory. Keep the old decisions. The new columns measure different properties.

#### Method and accounting

1. Project each message in declaration order. Collapse oneof members to their named position. Require one encoding order per position and strictly increasing orders across positions. Gaps are allowed. Compare the ordered names against leaves after recursively expanding all blocks. All 205 pass the order check. 202 match the leaf names. QosRule and RemoteUeProtocolAndAddressInformation enumerate alternatives individually. PacketFilterComponent splits the discriminator from the body.
2. Count every step once at its definition. The 636 leaves comprise 447 FIELD, 79 LENGTH_FIELD, 80 REPEATED_ELEMENT, 29 ONE_OF_VARIANT and 1 DISCRIMINATOR_OCTET. Add 64 CONDITIONAL_BLOCK and 205 final END steps for 905 nodes. All 128 explicit child references agree with the field type. Of these, 80 repeat and 48 descend through a field.
3. Reconstruct plain fields, unique typed children, field-bound R7 lengths and independently inferred counts under the [projection rules](../../design/schema/encoding-rules.md#layout-recovery). Compare each normalized tuple in order. Require exactly one terminal END. Retain source step IDs separately. Never infer execution from prose or an ID spelling.

#### Layout decisions in priority order

| Decision | Rows | What still needs evidence |
| --- | ---: | --- |
| DELEGATED / INCOMPLETE | 1 + 1 | Keep UnknownAdditionalParameter opaque. Non3gppDelayBudgetEntry lacks an independent entry end. |
| REVIEW | 34 | Inspect step-only information, ownership or an ambiguous lowering before automatic replacement. |
| CONTROL | 38 | Keep guard scope or selection explicit. 18 contain only choice among these two effects, 17 only blocks and 3 both. |
| BIND | 62 | Retain 47 region stops, 7 layouts with extra count inputs, 7 tail length links and 1 width table. |
| COMPOSE | 33 | Recover the local actions from existing length, child and count bindings. Retain their contracts. |
| PLAIN | 36 | Recover the local FIELD sequence and END. Check physical extents and delegates separately. |

**Reproduce REVIEW.** After the readiness gate, assign the first applicable group below. Flags in the CSV are cumulative. These groups identify missing evidence. They do not imply 34 language extensions.

| Flags | Rows | Required decision |
| --- | ---: | --- |
| MARKER / NONFINAL | 2 | Certify lookahead ownership or the end of a non-final list. |
| EXPANSION / SHARE | 5 | Establish discriminator and branch actions or shared bit ownership. |
| NO_GUARD / RAW_LINK | 4 | Identify a presence witness or a raw length dependency. |
| WIDTH / ACTION / OCTETS | 5 | Supply a length width or preserve a distinct action or step extent. |
| NOTE_REVIEW | 1 | Resolve the step annotation as an explicit obligation. |
| CHILD_SCOPE | 17 | A typed child has a layout definition but the FIELD step lacks an explicit child call. Resolve at the use site. |

Check CONTROL next for remaining choices, blocks or optional targets. BIND covers remaining non-inferred stops, count inputs, placement, width tables or tail links. For the rest, any generated child, count or length action selects COMPOSE. Plain fields select PLAIN.

**Local replay.** The 69 candidates match all 168 leaf tuples. The 33 compositions use 12 length actions, 13 counted loops and 32 child references including loop bodies. These counts overlap. Start with candidates without explicit children. Repeatedly admit candidates whose explicit children are all admitted. The least fixed point contains 60 definitions. The other 9 retain a dependency outside this set. For example, [multiple payloads](../../../examples/NAS/schema/nas_rules.proto#L6212-L6238) reaches [an entry](../../../examples/NAS/schema/nas_rules.proto#L6259-L6301) whose optional IE still has an explicit tail link. Closure covers R2 edges only. [SOR](../../../examples/NAS/schema/nas_rules.proto#L8491-L8561) still depends on an incomplete shape delegate.

**Fixed spans.** For 30 of 36 plain layouts, use zero-based bit start `8*(octet-1)+8-msb` and the declared width. Across 66 fields and 9 fixed regions the spans cover 1,256 bits in aggregate. From each local origin to its highest occupied bit there are no holes or overlaps. Of the 30, 8 retain delegate checks and 22 have no field delegate. The other 6 plain layouts lack a complete fixed map. No enclosing size, value validity or reachability follows.

**Reconciliation.** Of the earlier 28 ORDER rows, 26 are PLAIN. ConsecutiveTacList needs a decision on child expansion. FeatureAuthorizationIndication carries the spare-tail obligation in a step note. The other 43 local candidates previously counted as SPLIT include delegated fields or retained bindings. Do not add 69 to 28.

#### Residuals and counterexamples

- **Termination.** Of 80 loops, 26 use ELEMENT_COUNT, 53 use CONTAINER_END and 1 uses NEXT_MARKER. A final field alone cannot certify exhaustion. In [Extended CAG](../../../examples/NAS/schema/nas_rules.proto#L9088-L9166) the first list has a possible successor. A conditional length needs a separate end witness on the absent path. For [ePCO](../../../examples/NAS/schema/nas_rules.proto#L209-L250), retain the two-octet lookahead and eight markers. A match leaves the marker for the next list.
- **Length.** All 79 length steps have matching R7 identifiers. Two ordinary FIELD steps also have R7 links, in Non3gppDevice and RemoteUeContext. The link alone cannot select an action. Among 24 explicit length-to-value links, 11 name the measured field, 10 measure a following tail and 3 read ordinary wire lengths in [CipheringDataSet](../../../examples/NAS/schema/nas_rules.proto#L3954-L4009). For the latter, a received limit does not authorize synthesis on send.
- **Guards.** The 64 blocks cover 82 leaves. 80 match their field condition ID directly. Two choices match through all members. [IPv6](../../../examples/NAS/schema/nas_rules.proto#L24859-L24910) uses the same rule ID for two successive blocks with different targets. Do not merge blocks by ID. NsagEntry, OnDemandNssaiInformation and LpWuspsAssistanceInformation each have an optional field without a block or condition ID. Preserve explicit presence evidence.

#### COUNT decisions and independent range sweep

| Decision | Rows | Minimum declaration |
| --- | ---: | --- |
| CASE | 3 | [QoS Rules, QoS Flow and Mapped EPS](../../../examples/NAS/schema/nas_rules.proto#L1917-L2016) need an operation table. Keep 4 constant-zero overrides and 1 switch to identifiers. |
| LINK | 5 | Bind the count source explicitly for both [N3QAI lists](../../../examples/NAS/schema/nas_rules.proto#L11819-L11858), RTP payload types, Remote UE contexts and MBS security key sets. N3QAI parameter count also lacks field bit width. |
| RANGE | 1 | [URSP](../../../examples/NAS/schema/nas_rules.proto#L2137-L2156) needs SIZE (1..255) on the counted projection. Decide the receive treatment of zero separately. |
| INFER | 19 | A unique local reverse link, prior derived scalar and matching domain recover the default equation. Preserve the link. |

Of 19, 13 feed simple unguarded loops and 5 have paired guards. One guarded count belongs to [the incomplete entry](../../../examples/NAS/schema/nas_rules.proto#L817-L876). The remaining [RTP MMII count](../../../examples/NAS/schema/nas_rules.proto#L2017-L2036) is field-bound without a parent R2. The other count absent from the 26 loops belongs to QosRule. Its selected [filter wrapper](../../../examples/NAS/schema/nas_rules.proto#L644-L664) or [identifier wrapper](../../../examples/NAS/schema/nas_rules.proto#L24786-L24806) uses region exhaustion. Require a proven list end before any suffix.

Enumerate every unsigned bit pattern independently for the 27 fields with width. Intersect the representable interval with explicit scalar bounds. Compare membership against the R6 global interval. Across 71,280 pairs of rule and value, only URSP zero differs. The missing width stays untested. This sweep excludes operation overrides, presence, budgets and protocol validity.

**Reading the ledgers.** In R2, `observed` is a compact action trace. `local_projection` records field, action, R7, normalized length width, length source, child type and count source in that order. `span_gap_overlap` reports bit extent, gaps and overlaps. The binding list summarizes direct references. See the source for full branches. In R6, `reverse` names the scalar on the list. Blank test fields mean untested. Flags may overlap. See [LC-P1–P5](../../verification/formal/formal-verification.md#layout-count-proof).

<a id="child-scope-audit"></a>
### 4.1.18 CHILD_SCOPE · Resolving nested fields · PROPOSED

**Scope.** Use the pinned v8 snapshot of §4.1.16. Join [the 205 layouts](element-layout-v8.csv) to §4.1.17 by parent rule ID. Of 20 rows carrying CHILD_SCOPE, CipheringDataSet already falls under RAW_LINK. ExtendedCagInformationListEntry and ExtendedLadnEntry fall under WIDTH. The remaining 17 parents contain 28 ordinary FIELD calls to 24 child types without a step-level child ID. Count one declaration per parent and field number. Shared carrier paths do not create extra rows.

**Reconstruction.** Resolve the declared field type, member options and step path independently. Check the target and binding on every guard. Of 28 calls, 7 are mandatory, 20 have matching block and field guards, and 1 uses the field guard alone (MID). All 21 guarded sites have a bidirectional presence relation in the snapshot. Evaluate the matching target only. Require the correct instance even for equal rule IDs.

At 22 sites the [nested type](../../../examples/NAS/nascodec/v1/nas_options.proto#L1046-L1057) declares `layout_rule_id`. The 3 TAI sites import the [IE value part](../../../examples/NAS/nascodec/v1/nas_options.proto#L1094-L1098) via `value_layout_rule_id`. The 3 PLMN sites have neither. [FIELD](../../../examples/NAS/nascodec/v1/nas_options.proto#L500-L518) does not grant the fallback specified for ONE_OF_VARIANT. Apply the [source and extent checks](../../design/schema/compilation-design.md#ld-child-scope) before allowing implicit recursion.

#### Primary decision by field

| Decision | Sites | Cases and required limits |
| --- | ---: | --- |
| INLINE | 11 | Fixed widths CS-04/07. Counted children CS-08/09/19/23/24/25. Flag-controlled sequences CS-11/20/21. Return the actual cursor. Preserve inner bounds and all support cuts. |
| REGION | 13 | Child prefix CS-01/12–18. Parent prefix CS-05/26/28. Certified IE tail CS-06. Conditional prefix or tail CS-10. |
| GROUP | 3 | CS-02/03/27 retain a single external PLMN value contract over a fixed block. |
| BLOCK | 1 | CS-22 cannot enter a shape body without a supported end rule. Preserve the existing exclusion. |

[Field ledger](child-scope-v8.csv) gives the source line under `examples/NAS/schema/`, parent and child rule ranges in `nas_rules.proto`, guard, extent source, next declared position and potential delegate IDs. Blank child layout means no authorized child ID. The next position may be inactive. The labels are review outcomes only. They do not authorize loading the parent or deleting the 17 layouts.

**Delegation is an independent dimension.** Starting at each child, follow typed message fields including every alternative and list item. Deduplicate delegate IDs per site. Exclude siblings of the starting field. The resulting graph has 9 distinct delegate IDs. Of 28 sites, 20 can reach a delegate, including 5 INLINE, 11 REGION, all 3 GROUP and 1 BLOCK. Of those, 6 can reach the same incomplete GAD rule. Reachability is a conservative structural upper bound. It does not imply activation.

#### NAS evidence and challenges

**PLMN and TAI.** The [disaster list](../../../examples/NAS/schema/nas_5gmm_ies.proto#L11426-L11431) binds its own element rule. Do not attach it by type name to the two TAC variants or SnpnIdentity. The [PLMN delegate](../../../examples/NAS/schema/nas_rules.proto#L24705-L24721) covers six disjoint four-bit digits, exactly 24 bits once. Preserve digit placement, filler and external value checks. In ConsecutiveTacList only the first TAC adds 24 bits. In SnpnIdentity the following 48-bit NID is a sibling with a separate contract.

**TAI boundary witness.** The [five-bit code](../../../examples/NAS/schema/nas_5gmm_ies.proto#L2545-L2556) has no R6 binding. For UE receive let `k=min(code+1,16)`. With a one-octet header, the candidate spans in octets for `00`, `01`, `10` are `4+3k`, `7`, `1+6k`. Check all 96 type/code pairs against explicit component widths. All agree. With a seven-octet next partial list, greedy consumption by the inner repeated child crosses the boundary in all 64 cases for `00` and `10`. This is a cursor counterexample independent of aggregate validity. Reserve `11` for explicit disposition. On send use the inverse `code=k-1` only for valid counts. Preserve the supplied logical count for consecutive TACs.

The [LADN](../../../examples/NAS/schema/nas_rules.proto#L4188-L4224) and [NSAG](../../../examples/NAS/schema/nas_rules.proto#L9746-L9772) steps use `length_from_field` on a structured value. Its [option comment](../../../examples/NAS/nascodec/v1/nas_options.proto#L564-L568) describes bytes. Require an explicit structured-region binding. [Partial NSSAI](../../../examples/NAS/schema/nas_rules.proto#L11297-L11322) needs a distinct proof that the R7 tail equals the sole child. Preserve its separate 15-identity limit pending clause review. All three need an inner partial-list end and a reviewed count map. A length of 7..112 alone is insufficient.

**RTP MID.** The [field guard](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1932) selects a one-octet prefix and its body. Enumerate 32 flag masks and 256 candidate tag lengths, ignoring the length coordinate when absent. Sum declared widths and compare with one flag octet, four optional SSRC octets, three optional singleton octets and optional MID prefix plus body. All 8,192 sums agree. Of these, 88 exceed the outer eight-bit value length. Check both bounds before advancing to any SDES or RTCP suffix.

**SOR.** Evaluate [secured packet](../../../examples/NAS/schema/nas_rules.proto#L7119-L7147), [list and additional parameters](../../../examples/NAS/schema/nas_rules.proto#L7148-L7220) on all 8 update combinations of list type, indication and AP. With type 0 and AP 1, both indication values select the [remainder delegate](../../../examples/NAS/schema/nas_rules.proto#L8873-L8887) and a following field. Block that overlap. For a selected type 1 list, AP 0 permits only the certified final remainder. AP 1 binds the eight-bit prefix and leaves the next field intact. For 0..16 entries, all 34 local spans agree with `5*n+AP` octets. Test the empty list with and without its prefix.

CS-11/14/17/18/20/22 can reach the [shape exclusion](incomplete-rule-impact-audit.md). Keep the two localized list paths distinct. Apply LD-U before the first unsupported operation. Zero iterations do not by themselves authorize a previously excluded path. A future size table still requires source adoption and tests.

**Evidence limit.** The snapshot targets TS 24.501 V19.6.2. [ETSI V18.11.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/18.11.01_60/ts_124501v181101p.pdf) §§9.11.3.9 and 9.11.3.51 note 3 corroborate the TAI mapping and AP restriction on list type in an earlier release. Direct review against the target edition remains open. These finite checks support [CS-P1–P5](../../verification/formal/formal-verification.md#child-scope-proof) only as static evidence.

<a id="extent-audit"></a>
### 4.1.19 LENGTH, COUNT and BOUNDARY · Joint audit · PROPOSED

**Question.** Can a use site declare its framing once and generate both schedules? On the same v8 snapshot as [§4.1.16](#registry-asn1), join [R7](length-boundary-v8.csv) to the typed field, R2 action, condition and width selector. Join each [CONTAINER_END step](container-end-v8.csv) to its owner, child and [immediate carriers](boundary-sites-v8.csv). The [count map](partial-count-map-v8.csv) is a separate proposed relation. None of the files is runtime input.

#### Length authority

All 82 rule IDs resolve to one field each. The [source vocabulary](../../../examples/NAS/nascodec/v1/nas_options.proto#L656-L687) measures octets. Of 68 tail defaults, one has a constant override. Another 14 measure a named value. Exclude the prefix itself. Classify each rule once below.

| Class | Rows | Required binding |
| --- | ---: | --- |
| TAIL | 60 | Fixed-width prefix and following element tail. Preserve actual origin, placement and child checks. |
| CASE | 1 | QoS Rule deletion requires length 1. Read the operation inside the bounded region before checking the override. |
| WIDTH_RULE | 3 | Resolve R4. A selected absent prefix is distinct from an encoded zero. |
| SHARED | 2 | Start after the full length and cause octet. |
| TAIL_GUARD / FIELD_ONLY | 1 + 1 | SOR AP controls the prefix. ECS FQDN lacks a local R2 schedule. |
| NAMED / NAMED_GUARD | 8 + 4 | Measure one named value. Resolve its active guard before consuming the prefix. |
| NAMED_FIELD | 2 | Keep ordinary FIELD actions for the 6-bit device identifier length and 8-bit Remote UE ID length. Only the latter is marked derived. |

Against R2 there are 79 LENGTH_FIELD, 2 FIELD and 1 field-only bindings. Of 82 sources, 81 are derived and 1 is wire. For the 79 without R4, widths 4/6/8/16/24 bits occur 2/1/48/26/2 times respectively. Width may come from the step. Do not infer it from an interval. A classification describes the source effect, not authorization to remove it.

#### Loop end and item end

Count by parent rule and step ID. The 53 steps have 52 owners. Extended CAG contributes two steps. Join by owner and ordered target, then separately by item type and immediate parent field. A reference to R7 records a possible span. Check the selected path and actual inclusion before assigning ownership.

| Primary stop candidate | Loops | Scope and condition |
| --- | ---: | --- |
| LOCAL | 16 | Exhaust the certified local remainder after earlier fields. For CE-31 subtract the inner S-NSSAI length and value from the containing block. |
| IE | 25 | A direct TLV, TLV-E or LV-E occurrence supplies the value end. Rebind nested calls separately. |
| IMPORT | 2 | CE-20 uses the criteria length before the optional category. CE-24 inherits only the selected UPU list tail after fixed fields. |
| GUARDED | 3 | CE-25 selects the SOR prefix or certified tail. CE-32/33 split Extended CAG under LCI and CAILI. |
| MAPPED_COUNT | 5 | CE-06/07/18/22/23 need a mapped count inside the outer list. The outer IE end alone overreads into the next partial list. |
| OP_COUNT | 2 | CE-03/52 use the selected QoS filter count before the suffix. Keep the delay-budget call to CE-03 excluded. |

The independent item analysis yields 16 fixed strides, 27 items with a local R7, 3 partial-list headers, 2 branch selectors, 2 counted records and 3 composed records. A local R7 may cover only a subfield. For example CE-12 needs the DNN and the following TAI list. A fixed stride requires exact divisibility under strict exhaustion. Preserve positivity, required multiplicity and all exclusions separately.

**Join cardinalities.** Of 82 length rules, 20 appear in the owner column, 29 in the item column and 17 in the immediate carrier column. Their union is 53 distinct rules. The other 29 lack this direct join. They may still matter through deeper children. The 53 distinct rules and 53 loop steps are different sets.

The 126 loop-to-field pairs cover 125 distinct immediate carrier fields. Of these pairs, 37 are TLV, 48 TLV-E, 2 LV-E and 39 nested. CE-04/05/14/37/40 have both direct and nested uses. These are static edges, not expanded message paths. For each row read `source` under `examples/NAS/schema/`. The `local_r7`, `item_r7` and `carrier_r7` columns correspond to the reverse loop columns in the length file.

#### Partial-list mapping and migration blockers

The [typed count table](partial-count-map-v8.csv) enumerates all type and count codes in three families. UE receipt has 112 normal rows, 112 aliases, 32 ignored counts and 128 reserved type rows. Only normal rows supply canonical send keys. Alias rows record their normalized inverse. Ignored counts require a separate send policy. A reserved type retains its explicit disposition. These classifications cover the two columns only.

- **TAI and Service Area.** Apply [the earlier TAI witness](#child-scope-audit) to kinds 00/01/10. For Service Area kind 11 consume the three-octet body even though the count is ignored. Keep the allowed-type check. For ordinary TAI kind 11 is reserved.
- **Extended rejected NSSAI.** [Partial headers](../../../examples/NAS/schema/nas_rules.proto#L4835-L4875) of type 0/1 carry a four-bit count code `c`. Receive `min(c+1,8)` entries after the optional timer. For send require 1..8 and subtract one. Sum variable item lengths including each shared header. No fixed stride follows from the count.
- **CE-18 counterexample.** Enumerate all 16 length nibbles per layout, evaluate the [three extended predicates](../../../examples/NAS/schema/nas_rules.proto#L4976-L5055), then require exact coverage of positions 1 through L after the header. Ordinary rejected NSSAI covers 1/4. Extended covers 1/4/8. At 5 only positions 1 and 5 are occupied. The current SD guard excludes 5. Do not pack the fields together, invent padding or silently consume the gap. See the [layout decision and migration gate](#placement-audit).
- **Extended CAG.** For [CE-32/33](../../../examples/NAS/schema/nas_rules.proto#L9088-L9243), use the case table in [PR #27](https://github.com/odango-chan/jiesheng-codec/pull/27). The additional list guard alone cannot reject an illegal flag pair. Check that pair before deriving either list boundary.

**Release checks.** See [LB-P1–P5](../../verification/formal/formal-verification.md#extent-proof). Checked TS 24.501 V19.6.2 [TAI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=917), [Service Area](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=969), [Extended rejected NSSAI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1009) and [Extended CAG](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1021). The table gives nominal targets before IE-wide UE limits of 16 TAIs or 8 rejected entries. For Service Area type 11 send allowed type 0 and normalize 1 to 0 on receipt. Enforce consistent effective type. For Extended rejected NSSAI check cause 3 for type 001 and exclude mapped fields for cause 2. Require explicit SD for length 5. For Extended CAG separate exact send sizes from authorized excess at both entry and additional-item ends. A full release comparison remains open.

<a id="placement-audit"></a>
### 4.1.20 CE-18, Placement and receive tails · PROPOSED

**CE-18 decision.** Apply TS 24.501 V19.6.2 §9.11.3.75 figure .4 and table .1 to the contiguous body after x. Its widths are 1, 3, 1, 3 in order. The possible cumulative ends are 1, 4, 5 and 8. At 5, SD occupies x+2 through x+4 and mapped SST occupies x+5. Note 2 requires a complete SD when started. The position of mapped SST and exact coverage require that start. The no-SD substitution requires both mapped fields and an unassociated serving SD. It does not supply missing input at 5. See [Profile decision](https://github.com/odango-chan/jiesheng-codec/pull/27).

Classify the [v8 SD predicate](../../../examples/NAS/schema/nas_rules.proto#L4976-L5002) as Defective for this case. Preserve the original rule. Its [four message paths](schema-paths-v8.csv) start in Configuration Update Command, UE-terminated Deregistration Request, Registration Accept and Registration Reject. Require a reviewed binding with SD for {4,5,8} or explicitly exclude the affected path. At L=5, truncation after four body octets fails even if another byte exists outside the bound. An interior gap cannot use a tail exception.

**Placement.** Rejoined all [ten rules](registry-asn1-v8.csv) to [field numbers and masks](placement-vectors.json), reverse references and [layout steps](element-layout-v8.csv). Nine have an ordered suffix after the anchor or its alternatives (23 segments, 26 fields). P09 needs a new explicit sequence for the remaining segment and field. The following rows classify what can be generated once the listed facts are supplied. No rule is cleared for removal.

| ID | Derivable position | Required evidence or restriction |
|---|---|---|
| P01 | Counted filter end, then 0/1/2 octets | [Operation rows](#qos-cases), procedure and direction. Never admit QFI alone. |
| P02 | Successive lengths after c0 | Check 16-octet key before c0, paired nibbles, delegated widths and zero TAI case. |
| P03 | DNN end, then TAI LV | Check each LV locally and bind the nested TAI extent. |
| P04 | S-NSSAI end to block end | UE retention is separate from the physical end. |
| P05 | LCI selects first bound, CAILI selects second LV | Exclude 01. Without LCI, require independent evidence of the final ID before skipping. |
| P06 | One priority octet after S-NSSAI list | Remainder 0 or 1+L with L in 7..112. Verify the list prefix. |
| P07 | DNN, S-NSSAI, TAI in order | Use n+1. Retain the conflicting heading in the [audit](#placement-scope). |
| P08 | Complete S-NSSAI end | Only the declared 0/3 remainder selects absent/timer. |
| P09 | Selected variant end | Supply sequence, 16-octet width and independent uplink SI6LLA check. |
| P10 | Flags end plus 0 or 2 extension octets | Length 1 stops after the identifier. Otherwise HEIPI moves the cursor and PILPI selects the list independently. |

**Local excess.** The five explicit superfluous-octet clauses below were identified in the target chapter 9 text. Each row authorizes only the end of its named contents. Separate the [receive action](../../design/schema/encoding-rules.md#tail-action) from the computation of that end.

| Length rule in nas_rules.proto | TS figure or table | Required completion before skip |
|---|---|---|
| [CMCI rule](../../../examples/NAS/schema/nas_rules.proto#L7538-L7551) | 9.11.3.51.8 | Timer, type and selected criterion. A spare type discards the rule separately. |
| [SNPN-SI](../../../examples/NAS/schema/nas_rules.proto#L7716-L7729) | 9.11.3.51.9 | CLSI/CLGI and every selected LV. |
| [SNPN-SI-LS](../../../examples/NAS/schema/nas_rules.proto#L7960-L7973) | 9.11.3.51.9A | CLSLSI/CLGLSI and selected LVs. Review the sentence ending in SI despite the LS length and figure. |
| [Extended CAG entry](../../../examples/NAS/schema/nas_rules.proto#L9167-L9180) | 9.11.3.86.1 | Both selected lists. No propagation into either list. |
| [Additional item](../../../examples/NAS/schema/nas_rules.proto#L9418-L9431) | 9.11.3.86.4 | ID, flags and selected validity. SVII=1 discards the item separately. |

For example, with plain length 4 and additional list length 8, a single item of content length 6 with both validity flags clear has one excess octet after its five known octets. Entry content length 21 leaves one more after that list. Consuming both skips at item level crosses a boundary. See [PT-P1–P5](../../verification/formal/formal-verification.md#placement-proof).

<a id="placement-scope"></a>
### 4.1.21 Placement admission by operation · PROPOSED

The [NAS Profile](https://github.com/odango-chan/jiesheng-codec/pull/27) supplies the release decisions. Apply [LD-PT](../../design/schema/compilation-design.md#ld-placement) separately for local position and complete owner. The table records eligibility for generation, without claiming production support or authorizing removal of v8.

| Source path | Encode | Decode | Limit |
|---|---|---|---|
| [P07](../../../examples/NAS/schema/nas_rules.proto#L10433-L10578) | Generate three adjacent LVs | Generate checked sequential reads | Profile must bind n+1. Child and aggregate checks remain. |
| [P09](../../../examples/NAS/schema/nas_rules.proto#L11701-L11757) | Generate only after corrected binding | Same restriction, with a bounded TLV | Never accept unchanged v8 as equivalent. Require a known carrier, typed 16-octet width and independent flag constraint. |
| [P05](../../../examples/NAS/schema/nas_rules.proto#L9088-L9369) flags 00 | Suppress suffix, measure emitted IDs | Suppress suffix. Require unique ID end to admit the owner. | No general excess-tolerant split from E alone. |
| P05 flags 10/11 | Derive end of first list from emitted size | Use validated plain length, then additional LV only for 11 | Exact lists inside the entry. Handle entry and item excess separately. |
| P05 flags 01 | Reject | Outside supported shapes | No inference of a missing prefix. Receiver recovery needs its own authority. |

**P07.** Figure 9.11.3.96.2 and table .1 require separate S-NSSAI and TAI length/value pairs. Reusing m+1 aliases the two prefixes and moves the second read back by 1+S octets. Even equal prefix bytes would have two owners. For D=3, S=1, T=7 the zero-based prefix positions are 0, 4 and 6. The next entry starts at 14. A limit at 13 fails before the final value completes. No fallback to position 4. The largest envelope is 223 octets. Eight such entries plus a three-octet TLV-E header yield 1,787, matching §9.11.3.96. This arithmetic does not certify any child content.

**P09.** Join direction and field number using [both carriers](schema-fields-v8.csv). Separate the outer sufficient-only condition from the inner biconditional. For the Request value starting with 0x0A, type 2 and s=1, eight following bytes and no tail, the old condition makes absence consistent. Reject that uplink flag even if bytes follow the TLV. Changing the site to Accept does not repair the short value. Its selected known size is 25. Do not infer a downlink context from the absence of an uplink fact.

**P05.** Write flags in LCI, CAILI order. For 00, only the first four content octets have fixed ownership. Table 9.11.3.86.1 note 2 fixes the sent length when there is no allowed ID. Note 4 permits plain IDs without a prefix. Neither supplies the received count. With E=12 and residual bytes `00 00 00 01 00 00 00 02`, the [split relation](../../design/schema/semantic-contracts.md#residual-split) permits (2,0) and (1,4) even if at least one ID is required. Both resume at the same next entry but export different values. This counterexample concerns the information available to the compiler. It does not certify either excess interpretation as a valid transmission. See [scope tests](../../verification/formal/formal-verification.md#placement-scope-proof).

<a id="placement-matrix"></a>
### 4.1.22 All ten placements by branch · PROPOSED

The [49-row matrix](placement-admission-v8.csv) joins [the ten v8 rules](registry-asn1-v8.csv) to [24 segments and 27 fields](placement-vectors.json). Keys are (ID, branch), before specialization by carrier. Each slash separates successive segments. A dash denotes absence, including inactive targets on excluded rows. Width zero consumes nothing. Offsets are relative to the owner, excluding the P09 TLV header. Expressions document the arithmetic, not executable options. Unlisted keys have no normal schedule. Retain explicit reserved and receive actions.

- ORDER uses the selected sequence and checked child ends. BIND also needs the stated typed width, corrected predicate, count, cardinality or remainder relation. Both are candidate local schedules only.
- LIMIT requires a restricted domain or retention action. REVIEW lacks a resolved disposition. EXCLUDE provides no ordinary branch. None authorizes unconditional migration. Encode counts are ORDER 9, BIND 33, LIMIT 0, REVIEW 0, EXCLUDE 7. Decode counts are 8, 33, 2, 2, 4 respectively.

| ID | Rows | Derivation and condition for use |
|---|---:|---|
| P01 | 14 | [Operation and count](#qos-cases) give F physical filter octets. At 4+F select T=0/1/2. Only operations 3–6 have all three shapes. P8 denotes an eight-bit precedence. Eight shapes differ from v8. |
| P02 | 8 | Branch on nonzero E-UTRA, NR and TAI lengths e,n,t after c0 of length c. Both masks absent fails applicability. Presence alone does not prove an assigned bit. |
| P03 | 1 | After D DNN octets stop exactly at 2+D+t. The nested TAI contract is still required. |
| P04 | 3 | For block content L and S-NSSAI value size S, k=L−1−S. Exclude zero, keep 1..16, and on UE receipt skip excess to this block end. |
| P05 | 4 | [LCI/CAILI](#placement-scope) select plain length A and optional additional content B. Row 00 suppresses both targets even when the unrestricted ID split is blocked. |
| P06 | 3 | For list content J and NSAG content L, R=L−3−J after priority. Omit, consume one exact LV or reject. |
| P07 | 1 | [Figure interpretation](#placement-scope) gives DNN, S-NSSAI and TAI value lengths D,S,t in succession. |
| P08 | 3 | After the embedded LV, R=L−1−S selects absence, three timer octets or rejection. |
| P09 | 7 | [One uplink and six downlink shapes](#placement-scope). No source layout. Bind the carrier and independent flag law before replacing the anchor. |
| P10 | 5 | Delete, or four HEIPI/PILPI pairs H,P. For a present list, length B must cover exactly one physical record before any filtering. |

**Witnesses.** In P01 the UE's rule-change request, network command and establishment acceptance have different preconditions. [§6.3.2.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=652) narrows the command domain. In particular QC-02's empty replacement is a framing witness only. Preserve the [Profile decisions in PR #27](https://github.com/odango-chan/jiesheng-codec/pull/27).

P02's first positive vector has e=n=0. Keep its eight-segment span expectation, exclude it as send evidence. The key occupies 16 octets by both the 128-bit declaration and 18−2 adjacent positions. Its UTC delegate owns five octets. The local end is 29+c+e+n+t. The 33-octet short IE witness still fails the outer minimum.

For P06, J=2 and L=5 leave no TAI. L=13 requires t=7. A declared 8 cannot borrow the next entry. For P08, L=5 permits S=4 alone or S=1 followed by a timer. Totals 6 and 9 are also ambiguous without S. For P10, the v8 [payload loop](../../../examples/NAS/schema/nas_rules.proto#L12363-L12422) can exhaust multiple records. Enforce §9.11.4.39 note 2 separately. Two complete records may fill the region and still fail.

<a id="six-audit"></a>
### 4.1.23 Ordered execution audit · PROPOSED

Apply the [composition contract](../../design/schema/semantic-contracts.md#six-layout) directly to new declarations. C7 labels in historical inventories never enter the new execution plan.

| Use | Composition and observation | Exclusion or counterexample |
|---|---|---|
| P01 | C3 rule, C2 order, C6 count, C4 operation, C4 presence, C1 bits. Preserve the sibling after the last filter. | Reading until rule end consumes P. No retry. |
| P02, P09 | C1 masks and width, C2 order, C4 address branch and C4 guard. One advancing owner. | Charging one physical octet twice or accepting a prohibited uplink flag on an absent address. |
| P03, P07 | C2 chains checked C3 child ends. An entry commits only to its parent journal. | A one-short final LV cannot borrow the next entry. |
| P04, P05 | C6 keeps physical rank and C3 bounds the disposition. Check projection separately. | P05 flags 00, E=12. Equal ends can yield different lists. Reject unrestricted admission. |
| P06, P08 | C3 local remainder and C4 exact guard after complete child. | A short selected timer cannot become absent. |
| P10 | C4 deletion or flags, C4 optional blocks and C6 exact count. | Dropping a spare format cannot turn two physical records into one. |

No admitted positional case here requires arbitrary seeking. Unresolved branches stay restricted or excluded. This table addresses expressibility. The [finite model](../../verification/formal/formal-verification.md#six-proof) does not execute all 49 groups.

<a id="minimal-nas"></a>
### 4.1.24 Six forms against NAS · PROPOSED

Use [the reduced grammar](../../design/schema/semantic-contracts.md#minimal-core) and [MC-P1–P5](../../verification/formal/formal-verification.md#minimal-proof). These are directional witnesses for new declarations. The historical inventory does not become compiler input.

| Witness | Required observation | Reject the reduction if |
|---|---|---|
| Authentication Request #1–4, #7 | C4 selects the entry. C2 owns order, C1 consumes the header. C3 limits Abba to [40,56) in §4.1.8. Its message edge returns 56 with C1 bytes 00 00. | A second header debit, lost MessageId, coercion to zero or an implicit external call. |
| Repeated scoped IE | Give each physical attempt its own frame under C6. A later parent failure reverses successful exports. | A prior occurrence supplies a missing fact, the child consumes the suffix or a failed attempt refunds work. |
| Envelope and aliases | Preserve the complete bounded payload. Use C4 to select the wrapper and resolve authorized send aliases separately by site. | A short prefix becomes unknown, a replay drops a zero or a known excluded entry falls through. |
| R9 · 115 rows | 60 delimited + 10 remainder + 43 fixed give 113 boundary-known rows. Classify local scalars, raw bytes and required external results separately per direction. | Inferring 113 C10 calls from framing alone. The two unresolved boundaries remain outside admission. |

No total count of admissible external bindings follows from those totals. A missing required interpretation cannot be replaced by a raw pass-through. A failure at a selected delegated child remains attributable to that child even after rollback.

<a id="basis-nas"></a>
### 4.1.25 Optional branches, local ends and checks · PROPOSED

Use [the structural decision](../../design/schema/semantic-contracts.md#basis) with [the branch ledger](#placement-matrix) and [the proof plan](../../verification/formal/formal-verification.md#basis-proof). A C4 non-value row is a proved absence. Impossible residuals fail the framing rule before projection.

| Case | Directional witness | Observable distinction |
|---|---|---|
| P01 | Keep the operation and physical count before selecting precedence and QFI. Use the signed-off direction domain only. | A missing required selected byte is a fault. Never try a shorter alternative or let the list consume a sibling. |
| P06 | Within C3 compute R=L−3−J after the priority octet. R=0 omits TAI. Otherwise require one exact LV with R=1+t and 7≤t≤112. | For J=2 and L=13, t=7 fits. A declared 8 would consume a sibling. |
| P08 | Complete the embedded S-NSSAI first. For S in {1,2,4,5,8}, R=L−1−S is 0 or 3. On send measure the selected value and verify the total. | With L=5, S=4 gives absence and S=1 requires the timer. Remaining input alone cannot decide. |
| P10 and scoped counts | C6 requires one physical record when selected. Any C2 cross-check must use the physical count, including a discarded record. | Two complete records can fill C3 exactly yet violate the count. An earlier framing fault wins. |

Finite arithmetic cross-checks compare residual decisions with independently written total-length equations. P06 covers 8,856 tuples with L=0–122, J=0–8 and eight sampled t values around the limits. P08 covers 153 pairs with L=0–16 and S=1–9. These are shape tests including invalid inputs. They assume earlier framing and do not establish membership, complete list validity or external interpretation.

<a id="closure-nas"></a>
### 4.1.26 Who owns the decision? · PROPOSED

Apply [LD-PARAM](../../design/schema/compilation-design.md#ld-param) to each binding. The following existing witnesses distinguish classifications from result projection. They carry their original coverage limits.

| Witness | Required trace | Forbidden shortcut |
|---|---|---|
| REL-02 | Resolve the envelope before the entry. The short plain prefix has incomplete evidence. | Treating either input as a complete plain miss. |
| RX-01 and RX-10 | Two physical attempts. Keep D1, charge and exclude D2 under First(1). With one attempt funded, fail before the second body. | Decoding both and retaining just the first output, or refunding the excluded attempt. |
| RX-05 | Under the proposed local syntax mapping, malformed #102 spends rank one. The valid second frame is excess. Absent at bit 40. | Ranking Keep results promotes the second. The mixed interpretation remains open. |
| FM-01 and FM-02 | C2 records the dual-zero witness at bit 112. Only the declared optional receive mapping may unwind the IE and resume at the certified end 128. Changing the last magnitude removes the violation. | Letting the fold skip bytes or treating Encode as recoverable. |
| P06 and P08 | C3 fixes the local end. C4 resolves the authorized residual alternative once. | Retrying absence or using the parent suffix as body data. |

A bounded check can recompute header lengths, octet locations and ordinal counts from these examples. It cannot establish the underlying release interpretation or authorize additional recovery.

<a id="quant-nas"></a>
### 4.1.27 Six NAS slices measured in both directions · PROPOSED

Apply the [counting rules and pinned baselines](../../design/generic-codec/grammar-coverage.md#measurement). D means Decode, E in the operation column means Encode. N counts inputs. A is cumulative. A single value means equal counts. An arrow compares the eleven-form model with the six-form model. These results apply to the specified local decisions only.

| Slice | Op | N | R | E | A | F | K | P | B |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| REL | D | 4 | 2 | 4 | 15 | 2 | 4 | 4 | 4 |
| REL | E | 3 | 2 | 4 | 13 | 1 | 4 | 3 | 4 |
| ABBA | D | 5 | 0 | 7 | 27→25 | 3 | 8→7 | 4 | 8→7 |
| ABBA | E | 4 | 0 | 6 | 24→22 | 1 | 8→7 | 2 | 8→7 |
| P01 | D | 72 | 10 | 13 | 384→466 | 2 | 11→13 | 24 | 61→83 |
| P01 | E | 72 | 10 | 13 | 384→466 | 2 | 11→13 | 24 | 61→83 |
| P06 | D | 8 | 2 | 11 | 62→68 | 3 | 11→12 | 5 | 11→12 |
| P06 | E | 5 | 2 | 7 | 39→45 | 1 | 9→10 | 3 | 9→10 |
| P08 | D | 25 | 2 | 5 | 85→100 | 1 | 7→8 | 3 | 7→8 |
| P08 | E | 25 | 2 | 5 | 125→155 | 1 | 7→8 | 3 | 7→8 |
| RX | D | 4 | 3 | 9 | 41 | 0 | 8 | 3 | 13 |
| RX | E | 3 | 1 | 5 | 10 | 1 | 6 | 3 | 6 |
| **Sum** | D+E | 230 | 36 | 89 | 1,209→1,426 | 18 | 94→100 | 81 | 199→245 |

**What was counted.** The sample is purposive. It isolates entry selection, bounded bytes and a child frame, three distinct trailer shapes, and physical occurrence handling. It excludes the external codec, whole-message parsing, procedure authorization and unlisted invalid cases. Set semantics are fixed independently of the old Registry bindings.

| Slice | Input partitions and boundary | Structural schedule |
|---|---|---|
| REL | REL-01 plain 7E 00 with 56/58, short 7E 00 and a key outside this two-entry set. Send the two identities and one out-of-set identity. Stop at entry transfer. | C11 becomes C4. One acquisition and lookup. No assertion that FF is globally unknown. |
| ABBA | Authentication Request #7 only. Decode (L, available) = (missing,0), (1,1), (2,1), (2,2), (255,255). Send lengths 1,2,255,256. Preserve bytes. | Keep C3, frame and byte access. C8 entry disappears. C9 becomes C1. No security interpretation. |
| P01 | Operations 1–6 × counts 0,1,15 × residual 0–3 on receive or absent/P/PQ/Q on send. Import the measured filter end. Use §4.1.12 structural intervals. | One C7 with two guarded segments becomes C2 with two projected C4 slots. Include the operation row and count check. Exclude filter internals. |
| P06 | J=2. Decode (L,t) = (5,–), (6,–), (13,7), (13,8), (13,6), (12,6), (118,112), (119,113). Send absent,6,7,112,113. | One mandatory priority octet, then one guarded LV. Validate shape before accessing t. Exclude TAI content. |
| P08 | S=1,2,4,5,8 × residual 0–4 or outgoing absent,0,2,3,4 bytes. Enter after the embedded child. | One guarded three-octet raw segment. Hold the timer interpretation outside the experiment. |
| RX | RX-01 tail only under First(1). Empty, D1, D1 D2, D2 D1. Send zero, one or two occurrences using D1 as the primary example. | C6 retains physical ranks. C11 becomes C4. Skip the second complete frame. No malformed-body recovery in this slice. |

**Reconstruction.** The placement reference charges one C7 entry, predicates and each active segment transition. The new schedule charges one C2 entry, one transition per declared slot and one C4 entry per optional slot, including absence. Keep the same predicate, body and validation work. The comparison never executes both C5 and a C7 guard for the same test. Identical inner work outside the measured sites is omitted on both sides.

**Attribution.** P01 contributes +164 actions, P06 +12, P08 +45, ABBA −4, REL and RX zero. Longest single trace is 15 on both sides (RX). Charged visits rise from 1,192 to 1,409. Of 230 inputs, 101 cost more, four cost less and 125 tie. The distribution is a test design, not traffic frequency. Equal R/E/F/P follows from sharing the semantic decisions. It supplies no independent proof of the lowering.

**Sensitivity.** Delete only the modeled structural entries and transfers on both sides. Both then have 952 actions, 935 charged visits, 64 charge sites and 142 refusal prefixes. With the structural schedule restored, sweep each input from zero units to the larger of its two demands inclusive. In 225 of 1,643 pairs one side alone refuses for budget. For P08 with S=1 and zero residual, four units suffice in the reference and six in the candidate. For ABBA with L=2 and two octets available, seven suffice only in the candidate. These are counterexamples to fixed-budget equivalence under these costs.

<a id="budget-audit"></a>
### 4.1.28 Why exactly 225 one-sided denials? · Reconstructed finite audit

**Evidence boundary.** The [snapshot](https://github.com/odango-chan/jiesheng-codec/commit/94f6b77ebc89d53864cec34ee25e7d33c4ac442a) supplies §4.1.27 partitions, totals and two specific thresholds. It does not supply the original ordered requests per input. The aggregate identities below follow directly. The [230-row reconstruction](budget-delta-nas.csv) is one explicit realization of the scheduling assumptions. It reproduces the differences without assigning invented absolute charges. It cannot recover the original first denied instruction.

**Independent checks.** Let a and b be the scalar demands through the ordinary terminal in the eleven- and six-form schedules. Count integer q from zero through max(a,b). Sum max(a,b) = 1,643 − 230 = 1,413. Thus only six refuses in 1,413 − 1,192 = **221** pairs. Only eleven refuses in 1,413 − 1,409 = **4**. Both refuse in 1,192 + 1,409 − 1,413 = **1,188**. Both reach a terminal in **230**. This last category includes ordinary errors. The net increase is 217. The symmetric difference is 225. The 46 extra distinct refusal prefixes in §4.1.27 count a different object.

**Mechanism.** Fix common tests and accesses through the first ordinary fault. Let s count reached optional slots, t their active transitions in the reference and h removed C8 entries. One C7 entry cancels one C2 entry. Mandatory transfers cancel. Each reached optional slot has a C2 transfer and C4 entry. Its guard is common. Hence **b − a = 2s − t − h = s + (s − t) − h**. The first s counts extra entries. The second term counts absent transfers. A present but malformed body can incur the transition before failing validation.

| Slice | Op | Inputs | s | t | h | Changed inputs | Only six refuses | Only eleven refuses |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| REL + RX | D+E | 14 | 0 | 0 | 0 | 0 | 0 | 0 |
| ABBA | D | 5 | 0 | 0 | 2 | 2 | 0 | 2 |
| ABBA | E | 4 | 0 | 0 | 2 | 2 | 0 | 2 |
| P01 | D | 72 | 56 | 30 | 0 | 28 | 82 | 0 |
| P01 | E | 72 | 56 | 30 | 0 | 28 | 82 | 0 |
| P06 | D | 8 | 5 | 4 | 0 | 5 | 6 | 0 |
| P06 | E | 5 | 5 | 4 | 0 | 5 | 6 | 0 |
| P08 | D | 25 | 10 | 5 | 0 | 10 | 15 | 0 |
| P08 | E | 25 | 25 | 20 | 0 | 25 | 30 | 0 |
| Total | D+E | 230 | 157 | 93 | 4 | 105 | 221 | 4 |

**How to reproduce each row.** Use §4.1.27 order. The CSV key is (slice, op, input). Slash separates input components. A dash means unavailable. The local terminal is a coarse classification at full funding. It makes no claim about the enclosing message.

1. REL and RX retain their schedule costs. ABBA removes a child entry only after the LV checks allow the body. This occurs at lengths 2 and 255 with enough bytes on receive and at both legal send sizes.
2. P01 uses operation/count/tail. Apply §4.1.12 count bounds before tail validation. In each direction 24 fail count and 20 fail shape before slot dispatch. The other 28 reach both slots. Absent, P and PQ have multiplicities 9, 8 and 11. Their deltas are 4, 3 and 2. Thus 9×4 + 8×3 + 11×2 = 82. Receive residual 3 and send Q alone never enter. The count depends on this ordering.
3. P06 uses L/t on receive and the supplied length or absence on send. At J=2 only L=5 or 13–118 reaches the slot. One absent and four present visits per direction cost 2 + 4 = 6 extra. Receive 13/8 and 13/6 fail after selection. Send 6 and 113 also fail after selection.
4. P08 uses S/residual or S/supplied size. Only residual 0 or 3 reaches receive dispatch. Send selects by presence before checking width. Per S this gives 2 + 1 on receive and 2 + 4 on send. Present sizes 0, 2 and 4 fail. Present zero differs from absence.

**Relative sweep.** For each row subtract the common demand. Sweep from zero through max(t+h,2s). Test the two thresholds independently. For each one-sided denial store u = q − min(a,b) in `relative_q`, separated by vertical bars. Absolute q is the lower full demand plus u. Ties have no u. The histogram of (delta, inputs) is (−1,4), (0,125), (1,33), (2,34), (3,16), (4,18). There are 105 Decode and 120 Encode differing pairs. Of these, 206 distinguish exhaustion from local success and 19 from ordinary rejection (P06 contributes 4, P08 send contributes 15). This terminal split is conditional on the ordering above.

**Counterfactual controls.** Remove only the extra optional entry price and 64 + 4 = 68 differing pairs remain. Remove only the absent transfer price and 157 + 4 = 161 remain. Remove both and four remain. Restoring a C8 entry as well matches scalar totals by construction. None of these controls authorizes skipping work. For P08 with S=1 and zero residual, q=4,5 separates the schedules. For ABBA 2/2, q=7 separates them in reverse. No single additive correction preserves all thresholds.

**Order control.** Move only the P08 send width rejection for present malformed sizes ahead of slot dispatch in both models. This requires an already available size. The 15 inputs lose one delta each. The differing count falls to 210, including four ordinary rejections. The alternatives still reject these sizes at full funding. This distinguishes the proposed ordering from one nearby choice without establishing uniqueness. Do not move the check in an admitted plan on this evidence.

**Limit.** Agreement on exhaustion alone says nothing about the first refused site in the 1,188 joint refusals. Future runs must retain ordered requests, absolute demands, ordinary faults and return state per input under a pinned version. Compare [logical prefixes](../../design/schema/semantic-contracts.md#budget-contract) before claiming substitution. No Rust or whole-message benchmark is inferred.

<a id="schedule-nas"></a>
### 4.1.29 ProfilePlan schedule comparison · Finite design experiment

**Question.** Can [A, B and C](../../design/schema/compilation-design.md#ld-schedule) reduce handler entries while preserving the [logical prefix](../../design/schema/semantic-contracts.md#schedule-contract)? Reuse only the input keys and local classifications of [§4.1.28](#budget-audit) at [67138b7](https://github.com/odango-chan/jiesheng-codec/commit/67138b7353591d27e8076cd2bbab7cfc6b03e8c3). This experiment defines a new, explicit local event alphabet. Its work total cannot be compared directly with 1,409. It covers three tail fragments and keeps three control fragments on A. It excludes filter contents, actual delegated decoding, whole-message errors and production timings.

#### Physical comparison

Count one entry for the local head, even if it rejects. A adds one per reached optional handler and one per selected body, including a failing body. B replaces the two P01 handlers with one resumable pair indexed by the checked tail class. The masks for absent, P and PQ are 00, 10 and 11 in P/Q order. Preserve both decisions and independent child calls. C models one fixed local handler per directional fragment. It inlines the local checks and span operations. Exits and internal branches remain. Treat the body spans as atomic local operations here. A real external call would split the block. Count entries once per input at full funding, without the test continuation.

| Fragment | Inputs | A | B | C | Work in each | Budget cases |
|---|---:|---:|---:|---:|---:|---:|
| P01 | 144 | 316 | 260 | 144 | 780 | 5,184 |
| P06 | 13 | 31 | 31 | 13 | 72 | 7,470 |
| P08 | 50 | 110 | 110 | 50 | 185 | 1,285 |
| REL + ABBA + RX | 23 | 23 | 23 | 23 | 45 | 7,892 |
| Total | 230 | 480 | 424 | 230 | 1,082 | 21,831 |

B saves 56 entries, all from P01. C saves 250 conditional on all six local bindings being available. The one-entry result follows from the chosen template boundary. It does not remove the 157 reached optional tests or their debits. For Decode P01 4/0/2 the entries are 5, 4 and 1. All retain 11 work units and two octets. Work limit 4 with adequate byte capacity admits pT and refuses pE. An advance debit for both would instead refuse at pT.

**Static inventory.** Exclude the unchanged controls. Count a distinct site by fragment, operation and name. P01, P06 and P08 keep 22, 16 and 11 logical sites respectively. Per direction A has 5+3+3 headers, B has 4+3+3, C has 1+1+1. Both directions give 22, 20 and 6. B adds six mask rows before sharing. Under the [size model](../../design/generic-codec/grammar-coverage.md#schedule-size), B saves space only if 2H > 6M + K and C only if 16H > K, each using its own K. If H=8, M=4 and K=0, B grows by 8 bytes. C can absorb less than 128 extra bytes for a net saving. These are hypothetical prices. No byte layout or peak memory result is assumed.

#### Reproduction and failure checks

Read [the per-input ledger](profileplan-schedule-nas.csv). Its key is (slice, op, input). The sites column lists the funded reference path in order. A plus suffix gives the octet charge, equals the symbolic result and an exclamation mark the local fault. T, E and G after a slot name denote transfer, entry and guard. Each site costs one work unit except the pre-access failures key!entry, L!missing and end!short. Each rank site also costs one instance. Octets use the input dimension on D and the output dimension on E. Other dimensions are fixed inactive. Symbolic spans preserve length and owner only.

- P01 checks operation, count and tail before the pair. C uses zero-count operations {1,2,4,6} or positive-count operations {1,3,4,5} and tail bitsets 4,1,7,7,7,7 indexed by operation. Tail indices 0–3 follow §4.1.27. A uses the direct intervals. B uses the common head and projects the mask at the original sites.
- P06 at J=2 processes priority first. D checks the residual before the slot, then reads L, checks range, checks extent and visits V when selected. C compares total length with 5 or 13–118 and then t+6. E checks selected t before L and V. P08 checks receive shape before selection. E records presence first and checks width only inside the selected body.
- REL uses an imported key, ABBA a bounded length and span, RX a physical rank and one octet per occurrence. These unchanged controls exercise the harness only. An empty receive list has no event.

Generate the ordered paths separately for the specialized tails and compare every site, request, symbolic result and local error against A. B shares A's body rules. Then use one common precharge model. For each path let W, X and R be funded work, octets and instances. Sweep the Cartesian product [0,W] × [0,X] × [0,R] in integers. Check octets, instances, then work atomically. A denied site has no effect. An admitted ordinary error retains its charge. Compare the terminal class and site, prefix length, retained use, committed local end and publication flag. Failure restores the entry cursor and publishes nothing.

Run the return alone (6,670 cases). For each of the 96 successful local paths also append one sibling charging one octet and one step (8,060), then separately a one-step parent fault (7,101). Recompute the bounds for each run. No mismatch appeared against A in 21,831 cases per candidate, including 13,939 on the three targets. Shared charging rules cannot independently validate themselves. Equal event sequences establish only the modeled observations.

**Negative controls.** On the original return grid, omit T on absence (238 different outcomes), precharge pT and pE together at pT (116), or reject malformed P08 send widths before the slot (75). The miss columns count these differences separately. A moved refusal site counts even when both sides fail. Do not sum the columns as distinct inputs.

**Wider path check.** Without budget injection compare funded traces on 30,735 local inputs. P01 uses six operations, counts 0–15 and four tails per direction (768). P06 D uses L=5–119 with all t=0–255 only for L=13–118 and one unavailable marker otherwise (27,145). E uses absence or t=0–255 (257). P08 uses five S values and 0–255 on D and E, plus absence on E (2,565). All three schedules agree, with 550 local successes. This includes deliberately malformed shapes. It supplies no clause-level acceptance, general equivalence or runtime speed claim.

<a id="storage-nas"></a>
### 4.1.30 Physical inventory of the full NAS snapshot · PROPOSED

**Question.** How much storage could sharing save before selecting production bindings? Use [the review baseline](https://github.com/odango-chan/jiesheng-codec/commit/2e5f28aea481f1a0bf483cf2eede4cec301ea934), [Schema 2.4.0 at 73b5a7c](../../../examples/README.md), Registry v8 and [the physical record proposal](../../design/generic-codec/rust-runtime.md#storage-runtime). This is a static source census and a conditional size model. The final executable plan is still undetermined.

[Types](profileplan-types.csv) · [Field slots](profileplan-fields.csv) · [Rules](profileplan-rules.csv) · [Bytes by section](profileplan-size.csv)

#### Coverage and independent counts

Read all eight protocol files and the matching options contract. Count application messages separately from option definitions. Resolve each declared type. Check field path, file, number, normalized type and order against all 669 wire rows. The single decoder-only field #100 and the eight fields of its two helper types retain storage but add no wire node. Of 1,930 declarations, 1,921 remain in the structural inventory. They include 735 typed child edges and 1,186 leaves. A child edge targets a body directly. It needs no wrapper node of its own.

- 58 messages reach 435 of 461 definitions, including the helpers. Of 177 IE definitions, 164 occur directly and seven more occur only below another type. The other six IE roots add 26 definitions. See the extra column. These roots provide inventory coverage only. They do not create new message codes.
- Follow all alternatives once per syntactic edge. Count a repeated field once. The longest path has 11 edges. For 58 roots, 64 coverage roots and all 235 message plus IE roots, type visits are 1,810, 1,839 and 2,468. Use 64 below. Both a root traversal and a sum of bottom-up subtree sizes give 1,839 type visits, 5,955 slots and 6,860 local headers. The 58-root case alone would miss 96 shared local headers.
- Match 833 Registry IDs, 291 distinct dependency edges and 2,148 origin/rule pairs. Count 1,023 type and field rule references including 14 plural rule_ids entries. They directly name 820 distinct rules. Do not discard indirectly reached rules. Retain the original 458 executable, 114 delegated, 258 semantic-only and three incomplete classifications. They are source statuses.

#### What can be shared?

427 message IE sites reduce to 164 declared target types. Of them 96 have several callers, 18 have several frame forms and 86 have several sampled binding keys. The 380 keys use target type, traffic direction, frame, role, presence, primary IEI, IEI width, aliases, minimum and maximum, condition and alias rules. They omit full scope and continuation. Equality is insufficient for bound-plan reuse.

ABBA is LV in Authentication Request and TLV in Authentication Result and Security Mode Command. Share a checked value template. Keep all three bindings. PlmnIdentity appears 55 times. Its six digits still require their group contract. Sharing its seven local headers could avoid 378 duplicates. A fully expanded Registration Accept alone visits 326 types and 1,060 fields. Never inline that subtree at every caller.

**Node convention.** For each nonempty wire body reserve one sequence header. The three empty types retain markers only. Reserve one leaf header per scalar or enum use, including placeholders for derived and delegated cases. Add one choice per declared oneof, one repeat per repeated declaration, one bounded frame for each LV, LV-E, TLV or TLV-E message field and one IE selector per message with identifiers. Add one profile dispatcher. Shared count = 456 + 1,186 + 35 + 93 + 335 + 39 + 1 = **2,145**. This estimates the physical skeleton. Guards, nested boundaries, projections and rule steps are priced as data. Any independently scheduled nodes they require after lowering must be added. Do not interpret the count as accepted CoreSyntax.

**Inlining screen.** Require a plain singular wire bool, uint32 or uint64 outside oneof, with no direct rule, tag or conditional presence, explicit positive bit octet, starting bit 1–8 and positive width within the scalar. 415 fields in 170 types qualify for evaluation. Their slots and error sites remain. Requiring all fields to pass and sorting the intervals with fixed regions from bit zero gives 51 contiguous bodies covering 1,912 bits. Use start = 8(octet−1)+8−msb. This proves coordinate coverage only. An overlapping mask, independent child exit, unresolved guard or changed failure prefix blocks the corresponding optimization.

#### Size calculation

| Model | Type rows | Slots | Physical headers | Parameter records | Bytes | KiB |
|---|---:|---:|---:|---:|---:|---:|
| Per-path copies | 1,839 | 5,955 | 6,861 | 34,678 | 852,036 | 832.1 |
| Shared templates | 461 | 1,930 | 2,145 | 34,678 | 518,108 | 506.0 |
| Typed pooling and inline candidates | 461 | 1,930 | 1,730 | 30,534 | 478,316 | 467.1 |
| Split direct IE bindings | 677 | 2,577 | 2,272 | 30,534 | 528,404 | 516.0 |

All alternatives share the original option inventory and rule tables. Apply [the counting method](../../design/generic-codec/grammar-coverage.md#storage-count). For type, field, header and parameter counts T, F, N and A, variable bytes are **24T + 56F + 16N + 8A**. Each field has 32 bytes plus two 12-byte phase references. The fixed part reserves the following.

- 320 bytes for the directory and 8 × 480 for the non-field option roots. Use 4-byte alignment with the single wide literal in its own 8-byte slot.
- Two 12-byte lookup entries per key for 58 message identities including the wrapper and 365 primary IEIs plus eight aliases. Reserve 24 bytes per rule, 4 per dependency edge and two 12-byte support indices per origin/rule pair. These are explicit capacity assumptions. A support index alone does not store every case or establish support.

**Parameter census.** Inside 2,410 option aggregates count each nested opening and each scalar once, excluding outer delimiters. The 43,539 items include 8,861 annotation items set aside by key (specification, field_number_policy, iei_mapping_policy, name, clause, table, mandatory_header_presence_policy, spec_clause, spec_table, spec_ref, notes, rules_registry_description, descriptor_identity_policy, summary, context_description). This is a storage partition. Keep required diagnostics and provenance reachable. The remaining 34,678 include 17,410 Registry items with 905 step openings, 14,679 field items and 2,589 others. These counts price operand capacity. They are not an instruction format.

Compare ordered field label/value sequences after this partition, retaining alternate IEI groups. The 1,245 literal groups would use 9,783 items. But 37 groups span different declared types, including two message type enums. Add declared type, singular/optional/repeated label and oneof membership flag to the key. The 1,379 typed blocks require 10,535 items. All original sequences compare equal after reverse lookup. Actual group identity, paths and resolved operands remain site-specific. The typed screen costs 6,016 bytes over literal-only pooling. It saves 33,152 bytes over unpooled fields. Removing 415 separate headers saves another 6,640 bytes. With pooling alone the estimate is 484,956 bytes.

**Sensitivity.** The last row clones just the immediate IE body for each extra sampled key. It adds 216 type rows, 647 slots and 542 compact headers while sharing descendants. The 50,088-byte penalty exceeds the 39,792-byte saving from pooling and inlining combined. Neither row is a bound. For a separate text-retention scenario, 7,717 distinct quoted option lexemes including delimiters occupy 634,198 UTF-8 bytes. Add two padding bytes, 8 bytes per string index and 8 per annotation. The resulting 766,824-byte annex raises the compact scenario to 1,245,140 bytes. It is an optional accounting scenario, not a full descriptor or a license to drop metadata.

**Checks and decision.** Reconstructing the 64-root graph from (type, tag, declared_type) gives 5,955 distinct root/tag paths and 5,192 unshared compact local headers. Field block 4 has identical literals on the two #4 message type enums. Their typed block IDs differ. Five of the 51 contiguous types still have rule references. These are negative controls against unsafe merges. Prefer shared templates and typed pools. They account for 367,080 of the 373,720 bytes saved against expansion. Keep inline selection conditional on the logical site proof. Parameter records still cost 244,272 bytes. The next useful measurement is typed operand payload size after complete lowering.

**Limit.** Count both operations on one shared skeleton. Add any operation-specific splits, unrepresented decision rows, retained descriptors, enum maps, external bindings, actual provenance and allocator overhead before reporting resident memory. Measure Load peak and per-call state separately. No Rust size, performance result or full support claim follows. Use [the storage obligations](../../verification/formal/formal-verification.md#storage-proof) before enabling a merge.

<a id="residual-nas"></a>
### 4.1.31 What remains after compiling Registry v8 · PROPOSED

**Question and baseline.** Start with the [sharing model](#storage-nas) at [472a4db](https://github.com/odango-chan/jiesheng-codec/commit/472a4dbea6be4f1a636f8455585fe9f321e7992a). Read Schema 2.4.0 from 73b5a7c, its [rules](../../../examples/NAS/schema/nas_rules.proto) and [options](../../../examples/NAS/nascodec/v1/nas_options.proto). Parse nested blocks and repeated keys by source range, excluding comments. Join [atom counts](profileplan-rules.csv) and [value relations](registry-asn1-v8.csv) by ID. All 833 IDs, kinds, statuses and per-rule parameter and descriptive counts match. Deduplicating parent and referenced ID pairs gives 291 edges.

[Bytes per rule](registry-payload-v8.csv) · [Step destinations](registry-steps-v8.csv) · [Complete bitmaps and coordinates](registry-decisions-v8.csv) · [Accounting](../../design/generic-codec/grammar-coverage.md#residual-count) · [Proof obligations](../../verification/formal/formal-verification.md#residual-proof)

#### What Load can determine

Apply the [compilation procedure](../../design/schema/compilation-design.md#ld-residual) separately to definitions, bindings and actual checks. **0** complete runtime obligations are approved for deletion here. This does not require interpreting all 458 executable source rules. Count each definition once.

| Status or family | Count | Destination and remaining work |
|---|---:|---|
| SEMANTIC_ONLY | 258 | No dependency edge points to them. Keep expressions outside the base execution area. Preserve queryable source version, bindings and support status without adding Context. |
| DELEGATED / INCOMPLETE | 114 / 3 | Retain delegation and unresolved status respectively. Includes one delegated and one incomplete layout. Block admission where required boundaries lack evidence. |
| Executable conditions | 122 | 81 finite relation candidates. Keep original dependencies and evaluation order for 41. |
| Executable layouts | 203 | Recover 60 in closure and 9 locally only. Retain explicit schedules for 134. |
| Width / alias | 3 / 8 | One constant of one octet. Two tables retain 16 + 7 cases and defaults. Bind eight aliases by message. Check the primary key separately on send. |
| Length | 82 | 81 have no cases. Bind prefix and measurement source, including three width references. Retain the deletion constant case for QosRule. |
| Count | 28 | 25 have no cases, including 19 INFER, 5 LINK and 1 RANGE. Three retain cases. |
| Placement / consistency | 10 / 2 | Keep segments, commit order, adjacent pairing or mutual exclusion. |

Thus 1 + 81 + 25 = **107** definitions admit a fixed width or field parameter shape. Only the first directly supplies an unconditional width result. The others still require measurement, range checks and exit reconciliation. Representation does not resolve [COUNT](count-v8.csv) or [LENGTH](length-boundary-v8.csv) binding gaps. The URSP count slot represents zero but the present count has lower bound 1. For ePCO, 0023 uses one octet uplink and two downlink. Encode and Decode cannot stand for communication direction.

#### Accounting for 905 steps

Traverse conditional blocks in preorder within each [layout](element-layout-v8.csv). For 69 PLAIN or COMPOSE candidates check order and child type against [field slots](profileplan-fields.csv). Compare target, kind, length rule, effective width, length source, child type, count source and terminal END. All 168 leaves and 69 terminal entries match. Start with candidates without child references. Repeatedly add candidates whose explicit children are already included. This closure covers layout edges only.

| Recovery condition | FIELD | LENGTH_FIELD | REPEATED_ELEMENT | END | Other | Total |
|---|---:|---:|---:|---:|---:|---:|
| 60 inside closure | 130 | 10 | 7 | 60 | 0 | 207 |
| 9 local only | 13 | 2 | 6 | 9 | 0 | 30 |
| Remaining 136 | 304 | 67 | 67 | 136 | 94 | 668 |

**Budget for 698 explicit steps first.** This includes 30 steps in the 9 local candidates. With individual child interface evidence the estimate falls to 668. The other 94 steps comprise 64 blocks, 29 choices and one discriminator octet. The inventory includes 9 + 2 steps in incomplete and delegated layouts. All 905 logical sites remain traceable. A recovered END still checks the endpoint. Sum each explicit column to reproduce the estimates. Neither establishes a minimum.

#### Checking each cell of the condition tables

Recompute 158 bindings across 81 VALUE conditions. Resolve decimal and hexadecimal literals by declared enum. Concatenate keys from low to high bits in first-reference order. V denotes a raw value within its width and P a presence bit. Use one coordinate per fact. Read target presence from the state if referenced. MASK uses binding order starting at the low bit. UNION uses 0 for unset followed by members in declaration order. Conjoin using the [implication directions](../../design/schema/semantic-contracts.md#residual-contract). Independently check each accepted count against the previous ledger. Pack and read back every bit.

| Use | Rules | States | Accepted | Bytes saved over expressions |
|---|---:|---:|---:|---:|
| Direct block reference | 29 | 2,312 | 354 | 3,060 |
| oneof relation | 24 | 9,942 | 1,671 | 7,076 |
| Other presence masks | 28 | 9,548 | 5,559 | 2,452 |
| Total | 81 | 21,802 | 7,584 | 12,588 |

There are 6,057 key assignments and 0 bitmap readback differences. The CSV stores hexadecimal words in order under words_hex. T3512 yields 0xD5. When both prerequisites hold, absence and presence are allowed. IPHC yields 0x09, allowing both absent or both present. This cannot tell the reader whether to enter the block. The 64 blocks reference 56 distinct rules. Of these sites 29 are in the first row above. The other 35 use 27 SPLIT rules. The 24 choice relations include 10 total key matches, 13 partial matches and one relation with an unbound member. Preserve N3QAI #18. Check field guards even without a block reference.

**Storage comparison.** The [candidate formats](../../design/generic-codec/rust-runtime.md#residual-runtime) share 81 headers of 16 bytes, 97 key coordinates and 159 member descriptors at 8 bytes each for the latter two groups. This totals 3,344 bytes. Table prices below include that cost. Expressions are priced separately. Add 144 bytes once per model for 18 readiness_note references.

- Original expressions cost 18,800 bytes. A 32-bit mask per key costs 27,572 bytes. Coalescing adjacent equal masks in first-reference order gives 1,386 runs at 14,432 bytes. Use the most frequent mask as default, choosing the smaller mask on ties. The 755 exceptions give 9,384 bytes.
- Enumerate 216 within-rule key coordinate permutations without changing read order. Choose dense, run or exception format per rule, breaking ties in that order. Counts are 42, 7 and 32 respectively, costing 5,184 bytes. Four rules change physical key order. Run counts for the two re-attempt indicators fall from 496 and 490 to 14 and 18. physical_order is zero-based with the low coordinate first.
- A uniform bitmap rounds each rule up to 32 bits per word. Its 717 words plus descriptors cost 6,212 bytes. Every bitmap is smaller than its expression. Selecting among the three mask formats saves only another 1,028 bytes. Prefer a single bitmap format initially. Keep expressions wherever the complete relation cannot recover first failure or the charge prefix.

#### Replacing payloads on the same basis

Of the original 478,316 bytes, the parameter pool accounts for 244,272 bytes. Registry contributes 17,410 × 8 = 139,280 bytes. Hold the remaining 339,036 bytes fixed, including 833 rule headers, 291 dependencies, support indexes and non-Registry parameters. Each row corresponds to a separate column in the per-rule CSV.

| Column | Replacement | Rule payload B | Body B | KiB |
|---|---|---:|---:|---:|
| src | Previous atom model | 139,280 | 478,316 | 467.1 |
| hot | Move out 5,469 metadata-only atoms | 95,528 | 434,564 | 424.4 |
| raw | Remove five duplicate atoms per remaining 575 definitions | 72,528 | 411,564 | 401.9 |
| pack | Bind simple operands, widths and aliases. Recover closure. Keep expressions. | 63,800 | 402,836 | 393.4 |
| loc | pack plus nine local layouts | 62,944 | 401,980 | 392.6 |
| bitmap | pack replacing all 81 relations | 51,212 | 390,248 | 381.1 |
| mixed | pack selecting among three mask formats | 50,184 | 389,220 | 380.1 |
| local_bitmap | loc replacing all 81 relations | 50,356 | 389,392 | 380.3 |

The five atoms are the rule opening, ID, kind, readiness and payload opening. Recover them from the existing header and range. Savings of 8,728 bytes from raw to pack come from widths 736, aliases 192, lengths 1,656, counts 1,200 and closed layouts 4,944. Keep atom pricing elsewhere. Recovering just the nine local layouts saves another 856 bytes.

**Decision.** Use pack as the expression-preserving comparison point. The bitmap scenario assumes all affected uses satisfy RP-P1–P6. It saves 18.41% relative to src. Keeping every expression alongside its bitmap costs 409,048 bytes. Keeping the metadata-only atoms resident adds 43,752 bytes. Avoid double counting retained descriptors. Extra schedules, resolved paths, diagnostics, dictionaries, alignment and allocator costs still require measurement. No Schema rule was removed. Rust residency and execution equivalence remain unverified.

<a id="availability-nas"></a>
### 4.1.32 When conditions become available · PROPOSED

**Question.** Which facts are available before the target is read? Use [Registry v8](../../../examples/NAS/schema/nas_rules.proto) at [ce0af51](https://github.com/odango-chan/jiesheng-codec/commit/ce0af510a2cd0e515742feb6c03f92ed1e95f477). The [option contract](../../../examples/NAS/nascodec/v1/nas_options.proto#L422-L446) distinguishes a binding expression from a presence relation. The structural layer retains the relation. Only predicates with separate wire authority control consumption. These are scheduling candidates. They do not admit operations.

[Rules](condition-rules-v8.csv) · [Targets](condition-bindings-v8.csv) · [Operands](condition-operands-v8.csv) · [Block masks](condition-blocks-v8.csv) · [Callers and direction](condition-imports-v8.csv) · [Proof](../../verification/formal/formal-verification.md#availability-proof)

#### From rules to actual uses

Read 1,930 field options across seven structural files. Reverse-check target type, field, number and rule ID for 122 EXECUTABLE conditions. All 231 bindings match. Group by block leaf, other oneof member, tagged message item, other explicit step and remaining field. These groups have 56, 27, 30, 6 and 3 rules with 84, 93, 30, 11 and 13 bindings respectively. There are 228 BOTH and 3 Encode-only bindings. Relations comprise 204 biconditionals, 18 necessary and 9 sufficient conditions.

| Primary source | Rules | Bindings | Limitation |
|---|---:|---:|---|
| LOCAL | 67 | 166 | Prior local fields. Check encoding order and explicit step order. |
| PREFIX | 10 | 11 | Length read during Decode. Another rule spans owner and child. |
| PRESENCE | 1 | 2 | QoS trailer depends on actual precedence presence. |
| ANCESTOR | 6 | 10 | Use the current instance of the selected ancestor. |
| PREFIX + ANCESTOR | 1 | Included in the respective rows | Time window and recurrence have one target each, counted under PREFIX and ANCESTOR. |
| GUARDED | 2 | 2 | Read a child value only after flags is committed and present. |
| DIRECTION | 2 | 2 | Import entry direction. Selection and field conditions still apply. |
| CALLER | 1 | 3 | PayloadContainerType is a sibling in the carrier. |
| TAIL | 2 | 5 | Internal dependencies need separate boundary evidence. |
| TAG_CHECK / ENCODE_ONLY | 27 + 3 | 27 + 3 | IEI and framing control recognition. Send-only items stay out of the receive schedule. |

The first seven rows cover **89 rules and 193 bindings** with candidate prior or imported producers. This is not a count of authorized early reads. For 26 targets in six types the discriminator input shares the declared octet. Verify independent readable masks and a single advancing owner first. Path counts follow declaration edges up to roots. They do not count reachable visits.

**Qualification of the previous model.** Of the 81 finite relations, 22 concern tagged items. The full bitmap is an audit oracle. It cannot introduce structural rejection or determine which IE to read. The 381.1 KiB total remains a scenario assuming all replacements. Keep the expression-preserving 393.4 KiB as a design comparison point.

#### Paths and operations

The 270 operands include 247 value reads, 21 presence tests and 2 direction reads. Paths comprise 222 local, 30 direct child, 12 parent, 1 grandparent, 3 carrier sibling and 2 entry direction reads. Bind ordered paths and field numbers without searching names at invocation. Of the child reads 21 use fixed children and 9 use optional children. Of these, 5 have explicit prior presence tests, 2 are internal ECS dependencies and 2 are discussed below.

- The same identity type guards supi_format and the SUCI branch. The SOR list length imports ap from its grandparent through update_data. Pass facts on the current branch only. A matching type in another live frame is insufficient.
- Each of the three PayloadContainer targets has four callers. In UL and DL NAS Transport #5 precedes #7. Both #34 and #35 in Registration Request and #9 and #10 in Control Plane Service Request are optional. Declaration order cannot prove that an effective type was published. Only an actually retained and resolved key may select a body. Missing, ignored or pending types must not select raw payload by default. Control Plane Service Request also has pdu_session_id and additional_information without explicit type presence guards. Mark them NO_EXPLICIT_GUARD. Absence cannot substitute for zero.
- Two direction reads lead to five message paths. Compare [Table 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) with the [QFD rule](../../../examples/NAS/schema/nas_rules.proto#L1836-L1862). The identifier selects 07H. UE transmission is restricted. Applying the biconditional unconditionally to each parameter would require 07H even for downlink 01H. Retain the source relation and review reception separately. Apply P09 to the other two PduAddress paths.
- 12 bindings read derived lengths. Encode first obtains an independently measurable shape and then checks the predicate. In 11 other bindings the target itself is derived. Establish its scope before derivation. Shared expressions have independent schedules. Resolving all declared keys does not establish dynamic availability.

#### Entry into 64 blocks

Two choices among 82 leaves expand to two bindings each, giving 84 targets. Of these blocks 41 use prior local fields, 11 length prefixes, 5 ancestor imports, 2 guarded child reads, 3 carrier imports and 2 tail witnesses. The first four groups total 59. Both local decisions in Non3gppDelayBudgetEntry have inputs but its layout remains INCOMPLETE.

For the first 62 blocks reuse identical coordinates in first-reference order. Enumerate 67,842 raw assignments. Form the mask in binding order starting at the low bit. In masks, 5x1 means decimal mask 5 occurs once. For 57 blocks only all or none were selected. The other 5 blocks contain 53 partially selected assignments. Raw enumeration includes reserved codes without filtering for physical reachability.

| Block | Masks | Partial selections |
|---|---|---:|
| MBS addresses | 0, 5, 10 | 2 |
| MBS timers | 0, 1, 2 | 2 |
| ECS spatial validity | 0, 1, 2, 4 | 45 |
| IPv6 address or prefix | 1, 2 | 2 |
| IPv6 address or prefix within IPv4v6 | 0, 1, 2 | 2 |

Neither tail can derive its first read from its bindings alone. The following entry contracts are candidates.

- [IPHC figure and table](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082) and [container note](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085). At the four TLV sites check the remaining IE value after three fixed octets. Zero means no tail. With at least two octets, read one type octet and delegate the rest, up to 251 octets. For one remaining octet reconcile the specification's container-implies-type condition, the source biconditional and explicit empty-container representation separately. Never borrow from the next IE.
- [ECS figure](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1102) and [table](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105). Handle whole-item ignore for spare address types and handoff for unspecified type first. Only after a known address and spatial extent end may a proven tail supply the indicator octet. EAMI and ESPILI independently select subsequent fields. If both bits are zero with the indicator present, record the discrepancy between the source relation and reception policy. This standalone IE has no message caller yet.

#### Expression and order checks

The 41 SPLIT rules have 73 bindings and 88 operands, comprising 79 field values, 7 presence facts and 2 directions. All can be expressed by typed tests and ordered edges. This covers expression shape only. Across all bindings group by owner, operation scope, relative path, fact kind, comparison, constants and ordered tree. There are 199 groups. Of these 22 have multiple targets, covering 54 bindings. Grouping within each rule yields 215 groups. Apply the [reuse contract](../../design/generic-codec/rust-runtime.md#availability-runtime) before sharing computation.

1. Enumerate each binding by input width. Presence and direction use one bit each. Direction 0 means uplink and 1 downlink. Compare the source tree with typed postfix evaluation. Among 82,506 assignments 67,457 predicates were true with 0 differences. SPLIT contributes 69,144 assignments. No target-state product is included. This is distinct from the preceding relation experiment.
2. Replace each atom with Yes, No or Unknown. Compare short-circuit source traversal with control edges constructed backwards from the postfix tree. In edges the first operand starts evaluation. Each pair gives true/false successors. Numbers refer to operands starting at 1 and Y/N denote exits. Unknown stops in place. Of 987 combinations 381 returned Unknown and 294 skipped at least one read. Deny each next read in turn and also check the complete prefix. Across 2,130 comparisons there were 0 differences in result, read order or stopping point.
3. These are finite model experiments. No production Codec ran. Full budgets, diagnostics, commit and rollback, physical inputs and missing-source policies remain subject to [AV-P1–P6](../../verification/formal/formal-verification.md#availability-proof).

<a id="cycles-nas"></a>
### 4.1.33 Forward dependencies and strongly connected components · proposed

Can a condition authorize its own first read? Use the [fixed input](https://github.com/odango-chan/jiesheng-codec/tree/a338fabeb38e0b115931f9d6f6705a8b22eb42e5/examples/NAS) and [availability inventory](#availability-nas). Compare the next action with independent evidence. Treat a change of accepted values as a Schema review item. No source files were changed.

[Operand occurrences](dependency-reads-v8.csv) · [Rooted paths](dependency-paths-v8.csv) · [Graph counts](dependency-graphs-v8.csv) · [Cyclic members](dependency-cycles-v8.csv) · [Candidate vectors](dependency-vectors-v8.csv) · [DC-P1–P6](../../verification/formal/formal-verification.md#cycles-proof)

#### Population and forward references

All 380 conditional rules match 489 distinct target fields by owner, name and rule ID. The 122 executable rules cover 231 bindings. The 258 semantic rules cover 258. Of the 680 ordered operands, 267 read values, 39 test presence, 372 refer to 256 distinct procedure keys and 2 read message direction. Procedure keys stay outside the public Codec.

Compare encoding_order within the owner. For a direct child compare its containing slot. The 240 local and 50 child references give 274 earlier and 16 later operands. The other 390 comprise 12 parent, 1 grandparent, 3 sibling imports and 374 non-field operands. Earlier position alone cannot prove publication.

| Later operand | Occurrences | Decision |
|---|---:|---|
| IPHC type → container | 1 | Bound the tail independently. |
| ECS indicators → methods and list | 2 | Establish the indicator position first. |
| Registration and Control Plane type → payload | 2 | Retain a sender implication. Frame by tag. |
| Control Plane CIoT small data → other optional items | 11 | One SEMANTIC_ONLY rule. Its absence tests stay in the procedure layer. |

#### Reconstructing the graphs

Use consumer → prerequisite. Count distinct ordered pairs for SCCs. Keep parallel reads for semantics. RULE includes isolated rules and links to a referenced field's condition owner if present. DECL uses target and ref, with common named leaves for context keys and direction. Other graphs include only edge endpoints. Number each graph's components from 1 by lexicographically sorted member lists. Both Tarjan and Kosaraju returned identical partitions for all 15 graphs.

Expand 58 message and 6 independent roots along declared child slots, with one symbolic occurrence per repeated path. This visits 1,839 types and 5,955 field positions. Join paths by edge to recover all 680 operands across 1,190 occurrences. PATH uses consumer → producer. ALL adds consumer → gate for 52 child and 12 sibling reads. Each sibling also adds body → gate. The 3 alternatives at each of 4 carriers share that last edge. No blanket parent-to-descendant edges are assumed.

D retains executable BOTH bindings. E also includes the 3 Encode-only bindings. For a derived length read in E, add producer → consumer as a conservative measurement dependency when reverse names its length rule. These 12 bindings involve 9 FOLLOWING_OCTETS_IN_ELEMENT rules and yield 32 rooted edges. This projection covers reads of conditions and these immediate size dependencies. It excludes a global analysis of all layout, delegation and error paths.

| Graph | Vertices | Edges | SCCs | Cyclic SCCs | Members in cycles |
|---|---:|---:|---:|---:|---:|
| RULE | 380 | 38 | 380 | 2 | 2 |
| DECL | 842 | 678 | 841 | 1 | 2 |
| PATH | 1,510 | 1,188 | 1,506 | 4 | 8 |
| ALL | 1,522 | 1,247 | 1,514 | 7 | 15 |
| D | 1,005 | 815 | 997 | 7 | 15 |
| E | 1,010 | 853 | 970 | 29 | 69 |
| D_FIX | 1,019 | 829 | 1,019 | 0 | 0 |
| E_FIX | 1,056 | 867 | 1,056 | 0 | 0 |

RULE has self-edges for IPHC and ECS. DECL sees only IPHC. ECS reads two bits inside a child. Adding the child slot closes the return paths. Importing the effective type at each payload site exposes two further cycles. These are candidate waits under an eager reading of all relations.

For FIX, replace each forward executable edge t → p by t → independent evidence for t. Keep check(t) → t and check(t) → p as observations with the original authority. Decode uses a verified remainder or retained tag. Encode uses the supplied shape. For SIZE replace only the reverse edge p → t by p → input shape of t. These added leaves are hypotheses. They require the [publication and rank proofs](../../design/schema/compilation-design.md#ld-cycles). No wire action follows from metadata alone.

Withdrawing one class at a time restores 4 IPHC, 1 ECS and 2 TAG components in each operation. Withdrawing SIZE restores 22 more on Encode. For example, measure the supplied TMGI contents as 3 or 6 octets, then check MCC/MNC presence against the length. The extended rejected S-NSSAI has 3 reads sharing one prefix per occurrence. The time window also measures the nested recurrence end. Verify independent measurement before enabling the schedule. No field rewrite follows from these size cycles alone.

#### Four decisions against TS 24.501 V19.6.2

**IPHC.** [Figure 9.11.4.24.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082) and the [container note](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085) give a fixed 3-octet base and container ⇒ type. The converse and a universal nonempty container do not follow. [Type 0](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1084) maps to profile 0x0000. Its [IR header](https://www.rfc-editor.org/rfc/rfc5795.html#section-5.4.1) ends at the CRC. An optional IP packet belongs to the payload. This supports caution about a universal minimum. It gives no independent NAS send permission.

Replace the mutual entry test in the [layout and condition](../../../examples/NAS/schema/nas_rules.proto#L1101-L1209) with a bounded optional tail. For a complete TLV with value length L, classify L below 3 as short, 3 as base only, 4 as type with zero following octets and 5 through 255 as type plus L−4 octets (at most 251). Example fragment `66 04 00 00 01 00` ends at the type. Decode proposes one type-only projection. No fabricated empty field or read into the next IE. Encode preserves the declared type and refuses a second spelling with explicit empty bytes unless normalization is agreed. Keep origination of this shape outside strict support pending profile evidence. Review this projection against v8 before activation.

**ECS.** Use [table 9.11.4.34.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105) for the low address nibble and high spatial nibble. Record the reversed [figure](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1102) as a conflict. Spare address types ignore the IE. Address 15 passes the remainder up. For 0, 1 and 2 first bound IPv4, IPv6 or length-prefixed FQDN. Spatial 0 consumes nothing. For 1 through 3 validate the 2-octet length and extent. Ignore unknown spatial conditions locally. Require independent proof of their extent before continuing. Never search for an apparent flag byte.

Change the [indicator relation](../../../examples/NAS/schema/nas_rules.proto#L14147-L14256) and [layout](../../../examples/NAS/schema/nas_rules.proto#L13904-L13978). Within a proven tail, no remainder means no indicator. Otherwise read one octet. Bit 1 selects a methods octet and bit 2 selects the list with its 3-octet length. Check both extents. A selected but truncated child stays a truncation at this boundary. Preserve a present 00 with no children. The table supplies no requirement for a set bit. The v8 reverse implication would exclude that shape. Encode checks the two flags against explicit children and preserves indicator presence. This is an independent IE root.

**PayloadContainer.** [Registration Request](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787) and [Control Plane Service Request](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=832) use optional TV 8- before optional TLV-E 7B. [§8.2.6.17A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=790) and §8.2.30.3 require a type when sending a payload. Keep the [registration](../../../examples/NAS/schema/nas_rules.proto#L18959-L18986) and [control plane](../../../examples/NAS/schema/nas_rules.proto#L24152-L24179) implications as sender checks. By [TS 24.007 V19.5.0 §11.2.4–5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116), optional absence alone cannot diagnose a missing conditional IE. Apply [§7.6.2–3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) and [§7.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=778) before publishing. For non-CR disorder and unpermitted repeats the UE must ignore the offending or subsequent occurrence. The network should follow suit. Bind that network policy explicitly here. A late ignored type cannot repair an earlier payload. A duplicate cannot replace the retained key.

Require a retained typed import for all [body alternatives](../../../examples/NAS/schema/nas_rules.proto#L6013-L6080). UL and DL NAS Transport use mandatory #5 before #7. The optional sites use #34 before #35 and #9 before #10. Frame a complete 7B independently. While pending, stop or use separately authorized bounded deferral. If no effective key survives, retain only a bounded diagnostic and mark typed interpretation unsupported. Never infer a value from the procedure or take NOT_IN on absence. Under [table 9.11.3.40.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=960), separate reserved 0, 13 and 14 before the complement. Keep their disposition with the carrier policy. For admitted keys, 10 selects event, 15 multiple and the remaining defined codes select the raw shape. Check applicability separately.

Guard [PDU session ID](../../../examples/NAS/schema/nas_rules.proto#L24208-L24237) and [additional information](../../../examples/NAS/schema/nas_rules.proto#L24331-L24360) by effective type presence. §8.2.30.5 supplies a positive obligation at 8 for the C field. Require separate evidence for the reverse exclusion. [§8.2.30.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=833) permits the O field at 7. Do not test a missing value as zero. Report applicable conditional errors to the procedure layer.

**QoS flow parameter.** The [identifier table](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063) selects the CHOICE. An unsupported identifier discards that parameter. [07H](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) takes one octet with identity in the high nibble and zero spare bits on send. Replace the [BOTH biconditional](../../../examples/NAS/schema/nas_rules.proto#L1836-L1862) with ENCODE NECESSARY_ONLY and a distinct sender constraint forbidding 07H in mobile-originated 5GSM. The [option contract](../../../examples/NAS/nascodec/v1/nas_options.proto#L422-L446) gives metadata alone no enforcement power. Keep receive disposition independent. Enforcing the old relation per parameter would reject all 6 downlink IDs 01H through 06H, including 5QI. This defect has no dependency cycle.

#### Schema change scope

Locate rules by their starting lines. The review covers 8 conditional IDs. Preserve field numbers. Update associated layout references separately. Prove equivalence independently for scheduling-only changes.

| Condition lines | Proposal | Negative test |
|---|---|---|
| 1170, 14147, 1836 | Revise 3 relations for container implies type, independent indicator presence and send direction. | Type alone, zero flags, downlink 5QI. |
| 6013, 24208, 24331 | Add effective-key guards and absence exits to 3 rules. Review the reverse session ID constraint separately. | A discarded type enters the complement. |
| 18959, 24152 | Keep 2 sufficient relations. Identify sender duties and receiver disposition. | Missing O triggers a conditional error. |

#### Limits of the finite checks

The 1,622 vector rows cover 256 IPHC length codes, 1,280 ECS combinations (16 × 16 × 5), 72 carrier states and 14 identifier/direction pairs. For ECS assume a valid known prefix and a proven extent before any flag read. For payloads enumerate 16 codes per carrier, missing at all sites, ignored and pending only at optional sites. These are isolated shape decisions. They neither approve every combination for transmission nor exercise a production decoder. Still test every truncated prefix, ignored and repeated tags, competing errors, refusal at each debit, rollback and identical prefixes with different completions.

<a id="presence-nas"></a>
### 4.1.34 Which presence tests can drive a decision? · PROPOSED

[231 bindings](presence-audit-v8.csv) · [2,519 finite comparisons](presence-vectors-v8.csv) · [Semantics](../../design/schema/semantic-contracts.md#presence-contract) · [Proof plan](../../verification/formal/formal-verification.md#presence-proof)

**Question and scope.** Does each executable predicate justify the same structural decision, sending obligation and receiving action? The unit is a rule ID and binding ordinal, independent of reuse. In §4.1.33 the 8 rules cover the cycle review only. This review includes conditions outside cycles.

**Sources.** Use [NAS 2.4.0](../../../examples/README.md), ca-schemas `73b5a7c`, Registry v8. Read [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) by clause through the release-specific links in the ledger. Use [TS 24.007 V19.5.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116) for M/C/O and [TS 24.008 V19.5.0 §10.5.6.13](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=707) for TMGI. Section numbers without a document number refer to TS 24.501. Match the message table and its conditions under [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1). For inner bindings read the figure, value table, notes and enclosing layout. A conditional field option inside a structure does not give it message-level C status. In table 8.2.7.54.1.1 the four assigned type 6 tags are O at that nested site. Rule 72 selects their variants.

**Reconstruction.** Join [rules](condition-rules-v8.csv), [targets](condition-bindings-v8.csv) and ordered [operands](condition-operands-v8.csv) to [the registry](../../../examples/NAS/schema/nas_rules.proto). Resolve enum literals from the pinned files. Match owner, field, number, scope and relation. Use 12 message tables to match IEI and class for all 30 tagged targets. The ledger numbers 1–122 follow registry order. They are review indices, not field numbers. Its English evidence fields are shared machine data. Each row records the predicate, source, table or figure, sender basis, receiving scope and primary action. Additional clauses qualify the local reading. Direction 0 means UL in the operand ledger.

| Site | Bindings | Raw assignments | Passing send pairs | Failing receive pairs if enforced |
|---|---:|---:|---:|---:|
| Inner equivalence | 201 | 77,192 | 77,192 | 77,192 |
| O, BOTH, sufficient | 6 | 286 | 561 | 11 |
| O, BOTH, necessary | 18 | 4,948 | 5,967 | 3,929 |
| O, ENCODE, sufficient | 3 | 32 | 48 | 0 |
| C, BOTH, equivalence | 3 | 48 | 48 | 48 |
| Total | 231 | 82,506 | 83,816 | 81,180 |

For each operand of width w enumerate 0 through 2^w−1. Use the product within one binding, then sum across bindings. Evaluate the postfix expression on each tuple. All 231 domain sizes and true counts agree with the earlier ledger. There are 67,457 true tuples. Pair each tuple with absent and present. This gives 165,012 pairs. For N tuples with T true, equivalence passes N, necessity passes N+T and sufficiency passes 2N−T. ENCODE has no receive check. This is a counterfactual enforcement experiment. [The option contract](../../../examples/NAS/nascodec/v1/nas_options.proto) preserves relation metadata. These counts do not describe observed Codec rejections. Raw products include reserved codes, unreachable ancestors and values paired with missing parents.

**Receive projection.** The 27 O sites include 24 BOTH. Enforcing them would add 3,940 unsupported presence diagnoses. The 3 C sites are PDU session ID with IEI 12H. Valid triggers are 1/8 on UL and DL NAS TRANSPORT and 8 on CONTROL PLANE SERVICE REQUEST. There are 5 positive missing-ID cells. The other 43 are reverse exclusions without independent support in the cited clauses. Removing reserved types 0/13/14 leaves 34 reverse cells. Restricting the control-plane example further to 2/7/8 leaves 24 across the three sites. Neither subset establishes message reachability. Missing, ignored or unresolved types lie outside the numeric product. Keep those paths distinct. Do not infer a ban or blanket permission.

**Primary dispositions.** Read the action column as one review priority per binding. The last column counts the 204 equivalences. Secondary requirements still apply.

| Action | All | Equivalences |
|---|---:|---:|
| KEEP · retain on its stated domain | 130 | 127 |
| COMPOSE · add or verify joint constraints | 14 | 14 |
| GUARD · qualify input or parent | 12 | 12 |
| RX_POLICY · separate local handling | 33 | 33 |
| OPEN · conflicting or incomplete text | 5 | 5 |
| REVISE · change predicate, domain or obligation | 13 | 10 |
| TX_SCOPE · retain implication on send | 9 | 0 |
| TX_REVIEW · check exclusivity of permission | 12 | 0 |
| SPLIT_C · prove each direction separately | 3 | 3 |

The 24 O/BOTH rows need a scope decision even where another action takes priority. They split into 9 TX_SCOPE, 12 TX_REVIEW and 3 REVISE. Of the 18 necessary guards, 96/99/100/101 have explicit exclusivity. The 12 TX_REVIEW rows express a permission or purpose that alone cannot prove exclusivity. Rows 97/98 need additional branches. Retain the T3512 guard as a candidate, never as a requirement to send. Rows 102/103/109 already restrict checking to send.

#### Comparing independent domains

Read each row below as a separate projection. The CSV lists every input and both membership bits. The SOR bit means a length read. PAYLOAD means assignment of a known body. These results cannot be added into a message count.

| Test and indices | Inputs | Old → candidate | Reason |
|---|---:|---:|---|
| EST 94+97 | 1,024 | 743 → 748 | Cause × timer × ordinary indicator. Add five timerless cases. |
| MOD 98+99 | 1,024 | 501 → 506 | Cause × timer × congestion indicator. Restore a conditional congestion branch. |
| LCS 114 | 4 | 2 → 2 | One addition and one removal despite equal totals. |
| SUPI 18 | 16 | 4 → 8 | Exactly one of IMSI and NAI. Receive codes 4–7 use IMSI. |
| TAIL 11+12 | 24 | 6 → 14 | Four modifications each recover zero or one tail octet. |
| EBI 14 | 14 | 7 → 13 | Per parameter, six ordinary DL identifiers cease to require EBI. |
| LINK 76 | 8 | 4 → 3 | Remove UL with SI6LLA set and no address. |
| SD 28–30 | 16 | 3 → 4 | At cause 0 restore length 5 with exact offsets. |
| PAYLOAD 35 | 16 | 16 → 13 | Exclude reserved types before complement. |
| IPHC 2 | 256 | 252 → 253 | Type alone at length 4 is a receive candidate. |
| ECS 92 | 5 | 4 → 5 | Known address, proven boundary, allow an explicit zero indicator. |
| SOR 46+48 | 8 | 1 → 1 | Parent already requires list type and indication. |
| CAG 65 | 8 | 4 → 3 | Forbid CAILI without LCI on send, even with no pair. |
| POS 108/113/121 | 96 | 48 → 91 | Positive-only sensitivity on raw type codes. Reverse remains open. |

**EST.** [§8.3.3.6](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.3.6) gives one permission. [§6.4.1.4.1](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.4.1) separately permits the ordinary indicator without a timer at 50/51/57/58/61. Add this disjunct to the existing guard under row 94. At cause 50 an absent timer and present indicator are sufficient to expose the omission. [§6.4.1.4.3](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.4.3) contains general timerless ignore wording and a specific RATC instruction for these causes. Preserve the IE. Resolve the scope of the general instruction before assigning other bits to the procedure. Both readings exclude a presence-only rejection.

**MOD.** [§8.3.8.2](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2) lists a non-congestion permission. Treating it as exclusive makes the timer required by [§8.3.8.2A](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2a) unreachable at 67/69. [§6.4.2.4.1](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.1) gives a separate general permission and restrictions. [§6.4.2.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.2) handles timers for 26/67/69. In an eligible ordinary procedure add one timer case for 26 and two each for 67/69. Do not add a congestion indicator for 26. On receipt with timer, 26 ignores both indicators, 67 ignores the ordinary one, 69 ignores its RATC and EPLMNC bits. High priority and emergency exclusions stay in the procedure. This is a narrow repair, not a complete whitelist.

**LCS.** [§8.2.11.3](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3) includes type 7. [§5.4.5.3.2 case k and note 3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2) distinguish AMF termination from LMF routing. [§5.4.5.3.3 j](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.3) consumes routing when provided. Retain the static positive check for 3/11/12. At 7 allow both shapes in the structural layer. Apply omission for AMF and inclusion for LMF at the procedure layer. The four cells compare endpoint-aware sending. This layer cannot be reconstructed from type 7 alone.

**Inner decisions.** Row 18 needs [SUPI interpretation](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) before CHOICE. Row 76 needs [a zero-bit send constraint](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) even when no body exists. Rows 11/12 compare contiguous tails under [§9.11.4.13 note 1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13). Do not treat structural candidates as complete send permissions. At 28 use 4/5/8 for SD. Also check [§9.11.3.75 notes 5–7](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75). Cause 2 excludes mapping and timer-list type 1 requires cause 3. The flag tests alone cannot check these. At 48 the parent in [the layout](../../../examples/NAS/schema/nas_rules.proto#L7074) already supplies both guards. At 65 the converse error remains possible under [§9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86). An absent child cannot legalize a forbidden parent header.

**Limits and migration.** The 13 priority edits span 11 rules (2, 11, 12, 14, 18, 28, 76, 92, 97, 98, 114). OPEN covers the DEI bit conflict at 9 and the CP-PRUK question at 81/83 for 64-bit format. ECS nibble order remains separately disputed. Preserve original observations. Keep the old ledger as the snapshot result. Reissue typed rules, linked layouts, descriptor and generation evidence together after review. Preserve field numbers. Recompute paths, SCCs, schedule, budget and first error after migration. The other 258 procedure rules, delegated and incomplete shapes, rights review, binary execution and machine proofs are outside this result.

<a id="joint-nas"></a>
### 4.1.35 Joint satisfiability and reachability · PROPOSED

Can a binding be true and false under the same enclosing contract? Can a revision disable another alternative? Start with the pinned snapshot and the §4.1.34 set of 11 candidates. Evaluate active parents before their children. Keep the original message direction. An occurrence is a static root and field path. A repeated occurrence represents a distinguished item, with a positive enclosing count. Each row asks a separate existential question.

[710 paths](joint-paths-v8.csv) · [82 local models](joint-stats-v8.csv) · [523 witnesses](joint-witnesses-v8.csv) · [64 conditional blocks](joint-blocks-v8.csv) · [2,048 revision sets](joint-switches-v8.csv) · [222 tail cases](joint-tails-v8.csv) · [2,268 capacity cases](joint-capacity-v8.csv)

#### Method and assumptions

Join [the previous ledger](presence-audit-v8.csv) of 122 rules and 231 bindings to [operands](condition-operands-v8.csv), [expanded paths](dependency-paths-v8.csv) and [field tags](profileplan-fields.csv). Deduplicate operand occurrences by target path. The expansion starts at 58 messages and 6 standalone roots. Of the resulting sites, 322 are uplink, 368 downlink and 20 standalone. 183 sites have executable conditional ancestors. Another dimension records 68 sites under independently selected CHOICE arms. Among 359 sites below repeated fields, require a live item at each indicated depth. These sets overlap.

Join by owner on the path for [length](length-boundary-v8.csv) and [count](count-v8.csv). Of 82 length declarations, 50 occur at 321 sites. Of 28 count declarations, 13 occur at 127 sites. An owner hit can describe a sibling. It establishes review scope only. The path columns give first source lines, outer value bounds and the parent rule. Semantic-only carrier rules remain hypotheses. Preserve an unknown width, for example the N3QAI parameter count. Never infer a wire width from a logical range.

For each model enumerate `dimensions`. The grid reconstructs deterministic equivalences directly. Enumerate free presences and disputed targets. Use the ordered postfix predicates and relation directions in §4.1.34. For inactive reads use NA and suppress dependent selection. In particular an absent request cannot satisfy an exclusion by default. Apply CHOICE exclusivity. Permit no value when the selector has an empty case, including 8, 10, 52 and 82. For 14 explicitly select EBI by ID. Share the tail octet in 12. Use one effective type for 35 and the enclosing message. Match an active list length in 48 to its parent AP. Require a positive filter count on descent through 10.2. Require a nonempty TAI witness under 22. For 73.2 check recurrence in the same tuple.

In the paths ledger `0` means absent only, `1` present only, `01` both and `-` an inactive parent. A blank witness means the requested state has no representative here. Version 0 is the snapshot relation and 1 the proposed projection. Combine witness IDs with `+` along one path. A target bit denotes presence. A selector read is a value in its own scope. Thus the presence of AP in 40 differs from the value of AP in 47. The witness alone omits unrelated siblings, opaque bytes and procedure state.

#### Reachability

| Domain | 01 | 0 | 1 | – |
|---|---:|---:|---:|---:|
| B₀ | 229 | 2 | 0 | 0 |
| B₁ | 230 | 1 | 0 | 0 |
| P₀ | 492 | 131 | 35 | 52 |
| P₁ | 495 | 130 | 33 | 52 |

B takes the union per binding over active occurrences. P counts individual paths. The 52 inactive paths split into 24 SUCI descendants in 6 identity carriers and 28 update descendants under SOR acknowledgement. The 130 absent-only and 33 present-only sites are conditional on the selected slices. No active path lost its last witness. Only rows 564 and 626 gain absence and row 609 gains presence. Other changes alter joint assignments inside an unchanged marginal domain.

The two original absent-only bindings have different causes. 72.5 handles unassigned tags outside the four known send tags. Keep the receive fallback. For 99, [§8.3.8.2A](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2a) requires a timer and cause 67 or 69 when present. Rule 98 forbids the timer for both. Removing either implication breaks this contradiction. With revised 98, W466 uses 67 and the timer. Under [§8.3.8.4](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.4) rule 100 still forbids ordinary re-attempt there. No joint assignment enables both indicators. Cause 26 adds the timer alone. Preserve the procedure qualifications of [§6.4.2.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.2).

#### Revision experiment

Apply the 13 reviewed binding edits. The 11 bits below run from least to most significant. The local `subset_counts` column uses the same order restricted to that model. A table entry counts tuples in one model. Sites sharing a model do not multiply its count.

| Rule | Model | V0 | V1 | Δ |
|---|---|---:|---:|---:|
| 2 | IPHC | 252 | 253 | +1 |
| 11 + 12 | QoS | 64 | 158 | +94 |
| 14 | UL / DL | 1134 / 189 | 1134 / 1323 | 0 / +1134 |
| 18 | SUPI | 4 | 8 | +4 |
| 28 | SD | 14 | 18 | +4 |
| 76 | UL / DL | 2 / 6 | 1 / 6 | −1 / 0 |
| 92 | ECS | 49 | 61 | +12 |
| 97 | EST | 229 | 239 | +10 |
| 98 | MOD | 116 | 121 | +5 |
| 114 | DL | 2184 | 2288 | +104 |

Across 63,113 local grid points the checksum rises from 15,085 to 16,452 with 1,368 additions and 1 removal. These are heterogeneous projections. Never count them as messages or estimate a traffic rate. For each of 2,048 masks project the bits onto each of 82 models and look up its surviving count. No model becomes empty. This tests local compatibility. Only the two endpoints also have the full path witness comparison. A common assignment across every model, carrier and procedure remains unproved.

**Boundary interactions.** For 2 use the independent value length. At 4 only the type follows. For 92 take three parsed addresses times four spatial codes times five tails, plus one opaque unspecified case. A zero indicator contributes 12 new shapes. Address nibble order remains open. For 18 normalize codes 4–7 on receive before branch selection. Preserve the raw code. For 28 with list type 0 and length 5 allow causes 0/1/3. With type 1 allow cause 3. The measure is 1 + 3·SD + mapped-SST + 3·mapped-SD using presence bits. Correct the stale summary of `R-5GMM-EXTENDED-REJECTED-NSSAI-ENTRY-LENGTH` alongside the predicate. It omits SD at 5. Retain the typed following-octets measure and [§9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) notes.

**Counted return.** Under [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13), operations 1/4 admit counts 0–15, 2/6 require 0 and 3/5 require 1–15. Apply the specific zero cases before the general wording. Of 64 pairs, 47 are modifications. Create requires two tail octets and delete excludes both. For modification test residual lengths 0/1/2. A detached final octet fails note 1. Updating only 11 gives 111 cases and misses the one-octet option. Updating only 12 also gives 111 and misses the empty option. In 1,024 switch sets exactly one is updated. Ship the two decisions together if approved.

Let n be the count, F the measured filter bytes, L the length after the rule length prefix and t the tail width. Require L = 1 + F + t. The tail ledger uses F = n for IDs and 3n as a representative full-filter size. Varying F shifts the cursor equally. `R-PACKET-FILTER-LIST-LAYOUT` and `R-PACKET-FILTER-IDENTIFIERS-LAYOUT` use CONTAINER_END. If this consumes the entire rule remainder, a selected wrapper conflicts with a positive tail in the old set of 64 cases (62 conflicts) and the revised set of 158 cases (108 conflicts). Example operation 4, n = 0, L = 2. Return immediately after the operation byte. The remaining byte is precedence. Give the selected wrapper its count and enforce the outer bound throughout. Retain the independent unresolved filter boundary in 3.

**Direction and procedure.** For 14, [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) gives 3 active operation/E pairs and counts 1–63. Delete with E clear and zero count has no parameter. Distinguish a single parameter among 7 identifiers. Other slots remain symbolic. The 6 restored downlink identifiers thus give 6 × 189 extra tuples. A direction cannot select a CHOICE arm. For 75/76 the uplink carrier has 9 octets and IPv6 subtype. Type widths are 4/8/12 plus a header and any 16-octet suffix. Remove the uplink SI6LLA = 1 with no suffix. Keep the downlink cases separate under [§9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10). For 97 the five additional causes pair with either state of the SSC field. For 114 at type 7 the 104 structural additions are two timer states times 52 cause/threshold combinations. Reapply the endpoint test of §4.1.34 before sending. Do not infer those combinations are individually sendable.

**Capacity.** In the dual-stack case of [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41), let d range over 1–63 identifier octets. Address widths A and B take 0/4/0 and 0/16/17 respectively in selector order. Exclude reserved code 3. Flags f and g require corresponding counts i and j in 1–255 when set and zero as an absent placeholder otherwise. The following-octet limit requires 2 + d + A + B + f + g + 4(i+j) ≤ 255. Of 37,158,912 count and header combinations, 797,461 fit. This is capacity alone. With both flags set and remaining capacity for k ranges, the positive ordered pairs number k(k−1)/2. Summing feasible j for each i gives the same result. For d = 8, A = 4, B = 17 the base is 33. Counts 28 + 27 fit at 253. Counts 28 + 28 need 257. Check the sum before reserving memory.

#### Derivation and limits

* Across 29 CHOICE groups containing 97 bindings, 11 have explicit numeric discriminators. At 7.1–2, 8.4–5, 72.1–4 and 74.1–2 the declared source and selected-value test agree in 1,052 width assignments. Generate the test once after domain and recovery selection. Keep 14 separate. Grouping snapshot expressions by owner, scope, relation, postfix and routed operands gives 199 representatives. 22 repeated groups have 32 extra uses. `expr_rep` proposes shared logic only. Keep every source location, charge and diagnostic.
* Of 64 blocks, 48 have a single target. Of the other 16, 9 have a common presence bit. Keep separate leaf decisions in 2, 7, 8, 84, 87, 91 and 92. A single physical step may select two alternatives. Masks follow binding order. Whole-block gating at IPHC length 4 loses `10` and at ECS indicator zero loses `100`. Preserve existing field numbers.
* For 22 combine partial lists of n identities using widths 4 + 3n, 7 or 1 + 6n, total identities at most 16. Include the empty case to get 101 distinct lengths. For 31 use 3 + criteria bytes + PSAC ≤ 255. For 70/71 use a header and one length per indicated field. For 78–80 deletion has length 1. Otherwise use 2 + 2H + P(4+n) with extension flag H and list flag P. The list has one representative entry. Zero counts in raw ranges remain boundary probes. For 81–83 require a selected ID body. CP-PRUK with format 1 still lacks an arm. Adding HPLMN cannot create that body.
* Review slices are explicit in the model dimensions. For 16/17 use carrier roles and lengths per [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4), [§5.4.2.3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.2.3) and [§5.5.2.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.2.2.1). For 25/74 use requested probability and assigned subgroup per [§5.5.1.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.3.4). An empty removal bypasses the selector. For 35 test payload type 5 at registration, control-plane types 2/7/8, UL assigned types except 10 and all assigned DL types. These choices limit the experiment. Keep permissive procedure alternatives open. Use the figure reading for 9 and the stated mode slices for 13. Do not prune untested variants. Preserve local ignore, reserved codes, delegated bodies and unresolved diagnostics separately.

**Cross-check.** Re-evaluate the retained tuples using direct Boolean cases for each postfix shape and an independent spelling of the edits. All 109,953 target evaluations agree. Recompute both differences from sets of tuples. For 2,303 populated path states verify the witness version, local model and requested target bit. These checks use the same domains. They cannot detect a shared omission in those domains.

The [proof plan](../../verification/formal/formal-verification.md#joint-proof) requires independent validation of witness extension and exclusions. Recheck actual layouts, effective types, error order and budgets after migration. No production execution or proof is claimed.

<a id="extent-nas"></a>
### 4.1.36 Which lengths fit and where does a child end? · PROPOSED

This review asks whether a value fits its parent and whether the decoder can determine its end from observations already authorized. Those questions are independent. A length may have several structural decompositions. A later selector may distinguish them. Preserve the raw snapshot, field numbers and §4.1.35 candidates. Keep send validation, typed shape and receive recovery separate.

**Coverage.** Join Registry v8 by rule ID and source line to the 905 layout steps. The following 432 records overlap by construction. The path column counts structural occurrences before dynamic filtering. Expand the 58 messages and 6 standalone roots. All 1,839 type occurrences agree with the previous type inventory.

| Ledger | Records | Occurrences |
|---|---:|---:|
| [E · ELEMENT_LAYOUT](extent-spectra-v8.csv) | 205 | 888 |
| [L · LENGTH_DERIVATION](extent-binds-v8.csv) | 82 | 254 |
| [C · COUNT](extent-counts-v8.csv) | 28 | 83 |
| [CE · CONTAINER_END](extent-loops-v8.csv) | 53 | 226 |
| [B · CONDITIONAL_BLOCK](extent-blocks-v8.csv) | 64 | 155 |

The [path ledger](extent-paths-v8.csv) distinguishes 118 direct LV or TLV sites, 768 nested or other sites and 2 standalone layout roots. 462 paths traverse CHOICE and 705 traverse repeated fields. Only a direct value bound is intersected with a complete local layout here. The ancestor columns record necessary joins. A structural path alone cannot prove activation. The [126 carrier pairs](extent-sites-v8.csv) record immediate edges. Repeated root expansion gives a different count.

#### Reproduction and limits

The two expression ledgers describe a finite projection in octets, with horizon 256 inclusive. Use their numeric IDs within this audit. E measures an entire local layout. L measures the selected value or suffix, excluding its own prefix. For shared octets count the complete storage unit once. The small postfix expressions are audit notation only.

* A literal is a singleton. `a..b` includes both endpoints. E and L references substitute the named set. `+` adds every pair of sizes. `|` takes union. `*a:b` repeats the top set between a and b times. Zero repetitions give length zero. `~CAP` filters by an inclusive maximum and `>MIN` by an inclusive minimum. Intersect with `scope` last. `sizes` lists disjoint runs. A missing maximum is clipped to the horizon.
* S = {1,2,4,5,8} per [§9.11.2.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.8). T uses the normal TAI cases of [the count map](partial-count-map-v8.csv). Start at zero. For each partial list of k identities add 4 + 3k, 7 or 1 + 6k. Keep positive totals through 16 identities. This yields 100 distinct byte lengths. Parent-specific alias and ignore actions still apply. X ranges over the entire horizon for an unconstrained payload. Preserve correlated facts in separate cases when two operands share a selector.
* SHAPE records a structural size calculation within the stated shape assumptions. SLICE includes a widened, bounded, delegated or scenario-dependent choice. HOLD marks a projection that touches an explicitly blocked boundary or one of its dependencies. The labels are conservative review decisions. `depends` lists flagged inputs. Exact widths for relayed or shared subfields are hypotheses until admitted. The strict calculations omit ignored suffixes. The receive policy may still consume them.

| Projection | SHAPE | SLICE | HOLD |
|---|---:|---:|---:|
| E | 98 | 95 | 12 |
| L | 31 | 47 | 4 |

Recompute by sorted finite sets and by bit shifts with Boolean union. All 287 expressions agree on 73,759 membership tests. Restricting the horizon to 128 reproduces each corresponding prefix. These computations share formulas. An omitted constraint can affect both. Among the 31 L rows marked SHAPE, 24 have gaps. Of 3,601 in-scope lengths, 1,383 have no strict shape in those projections. Empty cells in sampled domains cannot justify protocol rejection.

#### Carrier contradictions

Compare the [335 length-bearing uses](extent-frames-v8.csv) against [TS 24.007 V19.5.0 §11.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=103). Ordinary LI occupies one byte. Extended LI occupies two. An LV has no tag. The field ledger reports value octets. The message tables report the full IE. Four maxima overflow their current prefix.

| TS 24.501 V19.6.2 | Format | Table | Value max | Capacity |
|---|---|---:|---:|---:|
| [§8.3.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) · Authorized QoS rules | LV-E | 6–65538 | 65536 | 65535 |
| [§8.3.17.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.17.1) · Service-level-AA Command | LV-E | 5–65538 | 65536 | 65535 |
| [§8.3.18.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.18.1) · Service-level-AA Complete | LV-E | 5–65538 | 65536 | 65535 |
| [§8.2.34.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) · Relay Key Request | LV | 22–65537 | 65536 | 255 |

For the three LV-E sites retain the quoted table bounds as provenance. Intersect the executable value domain with 65535. Its full LV-E extent is at most 65537. Compare [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) and [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10). For [Relay Key Request](../../../examples/NAS/schema/nas_5gmm.proto#L8287), [§9.11.3.89](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) specifies Type 6 with the LI at octets 2 and 3. LV-E fits the figure. Its fixed value prefix is 3 + 16 + 1 before the ID. The table minimum of 22 leaves no ID under LV-E. Do not infer an empty ID or repair only the maximum. Require explicit version adjudication before admitting the affected framing. An input starting `01 00` requests different extents under the two interpretations. Never retry by guessing.

Three further comparisons matter.

* [Requested mapped NSSAI](../../../examples/NAS/schema/nas_5gmm.proto#L1359) in [§8.2.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.6.1) has TLV size 3–42. In [§9.11.3.31B](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.31b) it has size 4–42 and one or more entries. The smallest entry is one length and one SST. Propose value minimum 2. A one-byte value containing `01` cannot borrow its SST from the next IE.
* [§9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) bounds Ciphering key data at 2675 total, hence 2672 value octets and at most 16 sets. The open message upper range alone admits 65535. Bind the tighter IE maximum independently of the raw length fields inside a set.
* [§9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) allows up to 32 definitions. Each definition has a one-byte LI and at most 255 following bytes. Under exact concatenation the value cannot exceed 8192 even though both carriers allow 8320. Preserve the advertised bound and derive the tighter structural ceiling. No receive tail permission follows from the difference.

#### Can the outer size identify a cut?

For each CE site forget the item selector and prefix. Enumerate a residual r from 0 to 256. For every positive pair a,b in the projected item set with a + b = r, retain the first return a. Count once per loop and r whenever two distinct returns exist. The [probe ledger](extent-tests-v8.csv) keeps the test-specific meaning of `accept`. It is a count of matches to the stated rule.

* For 16 stride loops, 1,603 of 4,112 residuals are divisible. Apply cardinality and tail policy separately. An even residual of zero does not establish a mandatory item.
* All 37 other loops admit multiple first returns in their local size projections. This gives 6,126 loop/residual pairs. In 28 loops one item and two items can also have the same total. These collisions discard evidence deliberately. They do not establish ambiguity of the same bytes. CE-39 admits 35 = 17 + 18 = 18 + 17. The first window LI distinguishes the cuts. CE-03 and CE-52 instead need the operation-selected count before the suffix. CE-29 and CE-30 must retain the unresolved shape delegate.
* A known local length may describe just one field. At CE-12 read the DNN and then the TAI LV. At CE-20 stop before the optional category. At CE-32 with LCI clear require independent evidence before treating trailing bytes as padding. A bound does not by itself identify the last ID under an ignore policy.

[Binding order](extent-blocks-v8.csv) gives 48 single-target, 9 shared and 7 split blocks. B4 and B55 change masks for IPHC and ECS. Keep the leaf tests. [CHOICE](extent-choice-v8.csv) spans 35 groups and 154 arms. 86 use predicates alone, 52 use numeric keys alone, 11 carry both and 5 need residual recovery. No explicit key repeats within a group. Derive 10 repeated comparisons under the earlier equivalence checks. Keep the EBI restriction separate. A positive residual still requires a valid selected body.

#### COUNT and width

The 28 count domains contain 6,291 rule/value pairs. Compare n times a conservative minimum item width to the available budget. The selected parent cases in 9 domains screen out 1,324 pairs. For the other 19 this particular check adds no reduction. Enforce operation, presence and designated list separately. [Edge probes](extent-edges-v8.csv) record individual cases.

| COUNT | Upper bound | Assumptions |
|---|---:|---|
| C4 | 84 | [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13). In the 255-byte component region subtract the component tag and count. Each selected media entry takes at least 3 including LI, flags and a required value. |
| C6 / C7 / C8 / C9 | 62 / 58 / 62 / 62 | Use a 1-byte device ID as the minimum in this slice. Include the selected connection header, required address and range count. A port range occupies 4. The last two maxima cannot be combined. |
| C10 | 254 | [§9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38). Count plus identifiers must fit 255. Keep the receive ignore for zero. |
| C11 / C12 / C13 | 250 / 14 / 125 | From 255 subtract 3 definition bytes and 2 component bytes. Minimum item sizes 1/17/2. Allow zero content for the first two only as a capacity relaxation. With PSAC subtract one more byte. |

**New joint guard.** In E20 under [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41), let L be the device length and d the identifier length. Check L ≥ 1 + d before subtraction. Residual zero requests suspension. Skip the entire connection CHOICE. With positive residual dispatch on the session type, then validate the region. A mandatory four-way dispatch would reject suspension. At d = 1 and L = 2 the value terminates after the ID. The four-byte outer minimum is reachable in this projection. The ID content is outside the experiment.

**Width and offset.** [C25](../../../examples/NAS/schema/nas_5gsm_ies.proto#L6437) lacks a typed bit width. [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) fixes it at 8 bits. At zero-based offset 1 + q after the QFI count and q entries, read exactly one byte for the parameter count p. Minimum extent is 2 + q + 2p before typed parameter payloads. Preserve the aggregate minimum of 6 separately. For C24 and C25 keep both reverse links. Compare [typed length cases](extent-width-v8.csv) for known parameters. The exact-body rows constrain content width. Other rows give framing ceilings.

**Direction.** [TS 24.008 V19.5.0 §10.5.6.3](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) gives different LI widths by ID and direction. Scan 131,072 pairs. There are 3 wide uplink IDs and 8 wide downlink IDs. Across 7 uplink and 8 downlink uses, 85 site/ID pairs disagree with an unconditional one-byte reading. Keep the selector authoritative over the default. L7 is constant. In L13 under [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) classify A− by high nibble before the logical 0A lookup. Of 256 initial bytes, literal dispatch differs on 17, covering A0–AF and 0A. Keep the original low nibble. Unknown tags require a separate receive policy.

#### Nested capacities and interpretation

Use the [packing ledger](extent-packing-v8.csv). Each row fixes an item count and computes reachable lengths by repeated set addition before the indicated cap.

* At [§9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) let s be the S-NSSAI LV size in {2,3,5,6,9}. A location entry occupies 4 + s + 8n with n in 1–300. The five residues modulo 8 differ. All 1,500 pairs give distinct sizes from 14 to 2413. The 16 largest entries fit exactly in 38608. This equality checks arithmetic. Validate both transmitted fields.
* At [§9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) a time entry occupies 2 + s plus windows of 17, 18 or 26. With 255 value octets, at most 12 minimum entries of 21 fit, even with a stated limit of 16. For one entry at minimum s the window budget is 251. It fits at most 14 minimum windows. Enumerating 4,080 triples with at most 15 windows across the five LV sizes gives 5 empty cases, 2,261 fitting and 1,814 overflowing. The entry has 230 distinct fitting lengths.
* At [§9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) L68 is s plus 0 or 3. The only totals are 2/3/5/6/8/9/12. At 5/6/9 read the inner LI before deciding on the timer. At 5, both 2 + 3 and 5 + 0 fit. Never infer timer presence from total size alone.
* Under [§9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87), E129 can reach 197 octets including LI. A 3140-byte value fits 15 such entries. Adding a sixteenth requires 3152. The 32-entry limit still applies independently. For L51 the projected list of at most 16 unmapped LV items of width 2 or 5 in 2–80 allows 74 lengths.
* Under [§9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86), assume the pinned nonempty plain list when LCI is set. A 65533-byte entry value reserves 4 fixed bytes and 2 LI bytes. Round the remaining 65527 down to a multiple of 4, giving 65524. With CAILI reserve another 2 + 7 first, giving 65516. With the smallest plain list the extra list can use at most 65521. The case of only enhanced IDs needs separate adjudication. Never relax a typed minimum solely from this inequality.

#### Migration decision

Of the 69 earlier locally reconstructible layouts, 60 have closed explicit descendants. Intersecting that set with SHAPE gives 48 first review candidates, comprising 31 PLAIN and 17 COMPOSE. The other 12 include 10 scenario cases and 2 on the geographical-description path. Closure of references does not prove a safe extent. Keep the original decisions. Check all incoming contracts before sharing code or removing redundant annotations.

**First derivation review.** Intersect existing local decisions with the size evidence. For lengths, require TAIL or NAMED and SHAPE on both the length and its owner. For counts require INFER with both owner and element marked SHAPE. For loops require fixed stride, local or carrier remainder and SHAPE on the owner. For blocks require a shared mask and SHAPE on the owner. This yields 20 length computations, 11 list counts, 6 divisibility checks and 5 shared presence evaluations. Keep the determining region, operation and recovery bindings. These are overlapping opportunities. None authorizes deletion of a source rule. In particular C6–C9 still require the joint parent budget.

Retain the delegated body E4, incomplete delay budget E18 and geographical extent E114 as explicit obligations. HOLD propagates conservatively even for branches a given occurrence may bypass. The [joint proof plan](../../verification/formal/formal-verification.md#extent-proof) requires concrete extension, independent Decode and Encode tests, malformed prefixes and recovery comparisons. The bounded size sets neither validate all packets nor authorize implementation.

<a id="rebuild-nas"></a>
### 4.1.37 Can reduced declarations reconstruct a plan? · PROPOSED

#### Inputs and unit of comparison

Use snapshot `687276c`. Keep the five type files identified by the [type ledger](profileplan-types.csv), all 461 structures, 1,930 fields, enums, options and use sites. Use [Registry v8](../../../examples/NAS/schema/nas_rules.proto) as A. Preserve its rule order. Remove only the rule envelope for separate accounting and the descriptive keys `notes`, `summary` and `spec_ref` from the compared bodies. Keep all other values, including repeated order, cases, references and readiness notes. Extract layout step IDs in preorder for diagnostic lookup. The result is a typed projection of plan inputs. Physical scheduling and node sharing are independent of the source alternatives here.

* A retains every body. B tries whole-body defaults only for the 48 layouts, 20 measurements and 11 counts selected by the [extent review](#extent-nas). C tries all 315 bodies in these families and permits explicit exceptions. Match against A only when preparing the migration and scoring its output.
* One explicit body means one ID with any supplied payload. One step means one supplied layout operation including nested operations. One atom means one scalar value in a body. Include replacement indices. Exclude key names, containers, file syntax and join keys. The counts measure different things and cannot be added.

| Supplied content | A | B | C |
|---|---:|---:|---:|
| Complete bodies | 833 | 757 | 554 |
| Partial bodies | 0 | 0 | 99 |
| Explicit bodies | 833 | 757 | 653 |
| Executable subset | 458 | 382 | 278 |
| Layout / length / count | 205 / 82 / 28 | 158 / 64 / 17 | 108 / 18 / 9 |
| Steps | 905 | 757 | 314 |
| Atoms in scope | 2,716 | 2,251 | 1,091 |
| Atoms across the registry | 8,877 | 8,412 | 7,252 |

Every variant retains 833 identities with kind and readiness, 205 owner bindings and 905 diagnostic labels. That is 3,609 additional scalar values in the common catalogue. Of the owner bindings, 110 also appear as matching `layout_rule_id` on the type. Keep the owner map explicit for this experiment. Keep all 82 length links, 28 count links, 22 reverse list links and 489 field condition links. With one dense mode per ID for B and C only, the comparable totals become 12,486 / 12,854 / 11,694. B can increase this cost. With KEEP implicit and one mode on each changed row they become 12,486 / 12,097 / 11,140. These are logical values. They cannot predict lines, encoded bytes or plan memory.

#### Rebuild without the original registry

Read the [manifest](rebuild-manifest-v8.csv). Project only `id, kind, status, owner`, the selected mode and a separate `loc` vector. The other columns are results. Join [common bodies](rebuild-shared-v8.csv) with exactly one supplement, [B](rebuild-conservative-v8.csv) or [C](rebuild-compact-v8.csv). Body cells are JSON with scalar tokens stored as strings. A repeated key becomes an ordered array when it occurs more than once. Each input was serialized, parsed and expanded separately. The expander receives the type projection, catalogue and selected payloads. It cannot consult A, the other supplement, audit classes, step labels, or test outcomes to select operations.

1. KEEP copies the supplied body. AUTO has no payload. Generate defaults only for EXECUTABLE. Resolve a unique linked length field. Measure following octets within its element. NAMED supplies the measured field on that same owner. For COUNT resolve a unique count field and a unique repeated sibling pointing back to it. Count encoded elements. Use the declared limits, falling back to zero and the unsigned bit maximum. MIN overrides the lower bound.
2. For a layout use stable order by `encoding_order`, falling back to tag. Emit ONE_OF_VARIANT once at the first member of each group. Emit LENGTH_FIELD for a length link, using a fixed indicator for 8 or 16 bits. Otherwise emit FIELD or REPEATED_ELEMENT. Prefer a field layout link, then a unique child owner. Follow a reverse count link to supply ELEMENT_COUNT. Wrap a linked ordinary slot in its own CONDITIONAL_BLOCK. Append END. A repeated slot lacking termination is an unfinished candidate.
3. PATCH requires the same top-level arity. Replace each listed zero-based position with its entire supplied subtree. During packing choose this form only if it costs fewer atoms. Never execute an unfinished candidate. Restore labels after expansion. Sort object keys for comparison. Preserve every array and compare all nested values with A, then check the [independent step inventory](registry-steps-v8.csv).

#### Where the defaults lose information

B recovers 47 + 18 + 11 = 76 bodies. E45 loses the read bound on `dnn_value`. L17 and L18 lose the named target. In L18 take a DNN of 2 octets followed by a one-octet indicator and 7 octets of TAI data. The named measure is 2. The tail measures 10. Both fit the scalar range 1–100. Equal lengths in a final position cannot justify changing the relation in a reused type.

C recovers 97 + 64 + 19 = 180 whole bodies. Of the remaining 135, 127 differ and 8 lack a base. Direct layout matches include 65 SHAPE, 30 SLICE and 2 HOLD (E113 and E114). Preserve the admission decision. C keeps 24 full layouts including E4 and E18. Across 84 layouts it replaces 120 subtrees. It keeps L2 and the width links L7/L8/L13 in full. It supplies 14 named targets. It keeps C1–C3 and C24–C28 in full. C10 still needs minimum 1 because zero fits its field. The [omission ledger](rebuild-omissions-v8.csv) removes each of the 135 individual exceptions separately. Every removal changes a typed tree. Only 8 change the number of diagnostic slots. This establishes sensitivity of this representation. It does not establish minimality under all equivalent rewrites.

All 9 registry families remain. The other 518 bodies include 380 conditions, 115 delegations, 10 placements, 8 alternate identifiers, 3 width rules and 2 consistency rules. All 7 observed layout operations still occur explicitly. In A/B/C order, FIELD occurs 447/355/144 times, REPEATED_ELEMENT 80/74/64, LENGTH_FIELD 79/76/30, ONE_OF_VARIANT 29/29/6, CONDITIONAL_BLOCK 64/64/45, END 205/158/24 and DISCRIMINATOR_OCTET 1/1/1. Expanding a CHOICE slot preserves the separately declared selector. Repetition alone never selects an end condition.

#### Checks and decision

Both reconstructions match all 833 records and 905 steps. [Per-rule probes](rebuild-checks-v8.csv) compare ordered subtrees and scalar checks. For each length or count, split defaults and explicit width or value cases. Intersect the unsigned representation with declared bounds. Use the linked layout width when absent on a length field. C25 uses the declared maximum on its unsigned host. Try every integer from zero through the upper bound plus one. Record an absent width separately. Check any constant against the proposed measure. Across 106 length cases and 33 count cases, 36,122,026 and 6,462 comparisons per candidate produced zero differences. L80 and L81 alone account for 33,554,434 length checks. This tests scalar functions, without asserting reachability of any enclosing message.

Use only the 230 input keys from the [schedule experiment](#schedule-nas) to regenerate [local traces](rebuild-traces-v8.csv). Hold its directional templates and policy fixed. Read the ABBA bounds from the type. Bind P01 to the ordered placement segments and count maximum, P06 to the nested length range and P08 to the delegated timer width through the rebuilt layout. P01 still uses the candidate operation and tail matrix. REL and RX are controls. Those policies, the event order and tariff are shared inputs. No registry record uniquely specifies them.

Compare generated sites with the stored paths before sweeping budgets. Per candidate, 6,670 returns, 8,060 sibling continuations and 7,101 parent failures give 21,831 comparisons. Compare the admitted prefix, first error and site, retained usage, cursor and publication. There are 192 successes, 21,409 budget failures and 230 ordinary failures. No differences were observed. Checking work first changes 2,747 outcomes. Refunding on ordinary failure changes 228. Two ordinary failures have no paid prefix. Both mutations preserve the source declarations. Thus declarations alone are insufficient for behavioral equivalence.

**Decision.** Start migration review with B. Target whole-body defaults and named exceptions from C. Replacing its positional edits with the 84 original layouts also rebuilt A exactly. This retains 638 full and 15 partial bodies, 527 steps and 7,613 atoms. The extra 213 steps cost 361 atoms and avoid an editing dependency on numeric positions. Keep positional edits as experiment data. Preserve independent source maps and the [versioned expansion contract](../../design/schema/compilation-design.md#ld-rebuild). See the [remaining proof obligations](../../verification/formal/formal-verification.md#rebuild-proof). This experiment generated neither executable Rust plans nor whole-message conformance results.

<a id="syntax-nas"></a>
### 4.1.38 What still needs NAS syntax? · PROPOSED

#### Scope and counting rule

Fix `d05cf51` and the original v8 semantics. Join the [reconstruction manifest](rebuild-manifest-v8.csv) to the [ASN.1 audit](registry-asn1-v8.csv) by rule ID. Take C excluding AUTO. Use the variant retaining complete layouts in place of ordinal edits. The [653-row ledger](syntax-rules-v8.csv) assigns each ID to one primary responsibility. Every rule retains its ID, readiness, provenance and applicable receive or transmit policy. This measures declarations at the current abstraction level. It does not bound the smallest possible grammar.

| Route | Records | Meaning |
|---|---:|---|
| PROCESS | 258 | Procedure applicability. Keep outside generic execution. |
| DELEGATION | 114 | 113 external domains and one opaque layout. Keep the handoff contract. |
| OPEN | 3 | Two unresolved delegation boundaries and E18. Preserve restrictions. |
| VALUE | 82 | 59 component constraints and 23 object relations. Authors still supply the relation. |
| DEFAULT | 11 | Recovered from declared scope and measurement choices. |
| PROFILE | 185 | Remaining executable rules with NAS wire or policy facts. |

The last three routes partition 278 executable bodies. Under these assumptions 642 IDs still need supplied content, including 267 executable IDs. Of these, 185 retain profile-specific effects. Including the separate 114 handoffs gives 299. Do not turn this number into a count of keywords. Of 11 previously proposed corrections, 6 enter VALUE and 5 enter PROFILE. The revision column flags them. Expressibility preserves the old relation, including any old defect.

#### Component constraints and object sets

Read the [component table](syntax-predicates-v8.csv) as pairs (guard truth, target presence). For a known guard, intersect the appropriate alternatives with the parent type using partial WITH COMPONENTS. For an implication from guard to presence the allowed pairs are 00, 01, 11. The reverse implication admits 00, 10, 11. Equality admits 00 and 11. The 58 conditional rules contain 86 bindings. Testing the four pairs per binding and all 8 masks for the separate three-field exclusion gives 352 checks with zero differences at this Boolean layer. This does not validate acquisition of the guard. Keep the extra N3QAI member outside the constrained subset.

For Registration Request this abstract constraint applies to the sending obligation only. Use abstract component names here. Preserve both optional PB fields and their independent receive treatment.

```asn1
RegistrationTx ::= RegistrationRequest
  (WITH COMPONENTS { ..., payload-container ABSENT } |
   WITH COMPONENTS { ..., payload-container-type PRESENT })
```

In the [object table](syntax-sets-v8.csv), form the Cartesian product of the key bit domains. Resolve symbolic enums to numeric codes. For each tuple evaluate the source predicates and compare all candidate members including absence with lookup by the complete tuple. Preserve owner, group, member number and target type. Across 23 sets, 1,174 keys and 5,590 key/member checks agree. Of these keys 337 select an arm and 837 select none. An empty result does not decide validity. The QoS operations 2 and 6 allow no list. Raw keys 0 and 7 also have no selected list but need independent disposition. An explicit unknown arm is different. Type6IeContainerEntry key 255 selects member 7.

This X.681 class and set represent the four mapped ECS alternatives. The X.682 component relation below uses a projected pair. Its use presumes a valid selector. The receive action, indication tail and nibble order remain external.

```asn1
ADDRESS ::= CLASS { &code INTEGER UNIQUE, &Value }
Addresses ADDRESS ::= {
  { &code 0,  &Value EcsIpv4Address } |
  { &code 1,  &Value EcsIpv6Address } |
  { &code 2,  &Value EcsFqdnAddress } |
  { &code 15, &Value EcsUnspecifiedAddressInformation }
}
SelectedAddress ::= SEQUENCE {
  code ADDRESS.&code({Addresses}),
  value ADDRESS.&Value({Addresses}{@code})
}
```

#### Residual layout and encoding facts

Of 108 retained layouts set aside E4 and E18. For each of the [106 executable layouts](syntax-layouts-v8.csv) try the [prior default](#rebuild-nas) and the following alternatives. Compare the exact ordered tree before attaching the original step IDs. DIRECT uses only explicitly bound child layouts. A sole registered use of a type elsewhere cannot force that use here. This recovers 9 bodies including E31. INFER_NAMED retains unique child resolution and restores the read bound of a uniquely named target on the same owner. This recovers E41 and E45. L17 remains necessary for E45. Together the 11 bodies account for 63 steps. Removing them from 527 leaves 464 steps before any further factoring. Keep an explicit expansion choice per affected owner.

For 92 other layouts flatten the guard blocks and require the same unique ordered field or group names as the base. The [named differences](syntax-slots-v8.csv) contain 122 field clauses and 13 group specifications. Apply set and drop to named operands, then rebuild the contiguous groups from their names. An empty group specification removes the default grouping. Preserve single and repeated child shapes and the final END. Exact subtree comparison succeeds for all 92. This is a diagnostic representation. Retain whole layouts for E9, E13 and E181 where the ordered names differ. In E13 the discriminator and variant use the same name at two distinct steps.

The 185 PROFILE records comprise 95 layouts, 41 scoped guards, 18 measurements, 9 count bindings, 10 placements, 8 IEI aliases, 3 width rules and 1 pairing rule. A table can factor the alias and width rows. It still needs direction, defaults, missing-key policy and wire effects. Preserve the [placement branch matrix](placement-admission-v8.csv). SIZE alone cannot impose adjacency. For example, interleaving another element between a required pair keeps cardinality unchanged under permutation.

#### Exhaustive field comparison

Read the five type files from [the type inventory](profileplan-types.csv). Track quoted text and nested option scopes. A string in Abba includes `];`. An early delimiter would lose the delegation. Inside `alternate_iei` the condition ID names the alias. It cannot replace the outer condition ID. Join ordinary conditions by the exact qualified owner and field. Resolve the 8 aliases separately inside the correct message family and direction by message code, primary IEI and width. Keep the original file metadata, conflict dispositions and citations as provenance. Preserve all imports and the [original option definitions](../../../examples/NAS/nascodec/v1/nas_options.proto).

Generate a candidate line for every field, parse it back, expand the [declared defaults](../../design/schema/language-design.md#syntax-author) and compare with the source. Compare name, tag, declared type, label and oneof group independently of the scalar count. Normalize numeric spelling. Exclude notes and citation-only fields. See [all declarations](syntax-declarations-v8.csv) and [19 example owners](syntax-types-v8.csv). The line column refers to the original source. The first_loss column records the earlier trial. The diff column records the final result.

The first 23 parameters recover the 143 example fields but miss 87 fields across 43 owners in the full snapshot. Extend the vocabulary by 6 parameters and give explicit source priority over the derived default. The `origin` entries cover 9 ancestor, 5 embedded IEI and 26 wire discriminators. Only ancestors need the additional owner column. Multiplicity covers 34 required lists, 4 absent annotations and one optional wrapper carrying repeated data. Preserve 2 decoder-only marks, 5 absent indicators, and one independent value width. The decoder-only wrapper overlaps the multiplicity cases. A Non3gppDevice length retains WIRE despite a derivation link.

| Measure | Examples | Full snapshot |
|---|---:|---:|
| Owners / fields | 19 / 143 | 461 / 1,930 |
| Native oneof groups | 3 | 35 |
| Order differs from tag | 56 | 366 |
| Condition links restored | 77 | 489 |
| Original field metadata scalars | 1,284 | 14,149 |
| Candidate values including extension markers | 690 | 9,574 |
| Final field differences | 0 | 0 |

The proposed interface uses four field extensions and one Slot with 29 named parameters. The candidate uses 309 M, 179 C, 478 O and 962 F markers. Two fields use no marker. Count 7,646 parameter assignments plus 1,928 markers. This saves 4,575 scalar occurrences under this convention. It excludes the shared Profile, option definitions, message metadata, source maps and compiler defaults. In [single-parameter omissions](syntax-ablate-v8.csv) all 7,646 removals changed an observation. Separately erase the marker while keeping its parameters in the model. Of 1,928 trials, 966 lose presence information. F acts only as the carrier. This measures sensitivity to these defaults, without proving minimality.

<a id="syntax-pb"></a>
#### Complete candidate PB declarations

The first block defines a proposed `nas_compact.proto` import. Its extension numbers are illustrative and unallocated. The following blocks replace the corresponding definitions inside the named original files in package `ca.protocol.nas.v1`. Add `import "nas_compact.proto"` in each such file. Retain the original imports, definitions outside the selection and the same Profile. Do not concatenate these declarations with their originals. For the 19 owners compare 14 reserved ranges and 17 message option blocks after excluding notes, citation-only spec_ref and the file-level policy explanations. The 77 restored condition links include 49 process links. No procedure lookup enters the codec.

These are review declarations in their existing import context. The comparison used a dedicated field parser. No protoc compilation, generated API check, byte replay or implementation proof is claimed. See [verification work](../../verification/formal/formal-verification.md#syntax-proof).

```protobuf
syntax = "proto3";
package NAS;
import "google/protobuf/descriptor.proto";
import "nascodec/v1/nas_options.proto";

message Slot {
  enum Form { FORM_UNSPECIFIED = 0; V = 1; TV = 2; TV4 = 3; LV = 4; LV_E = 5; TLV = 6; TLV_E = 7; }
  enum Role { ROLE_UNSPECIFIED = 0; HEADER = 1; SPARE = 2; }
  enum Source { SOURCE_UNSPECIFIED = 0; WIRE = 1; DELEGATED = 2; }
  enum Multiplicity { UNSET = 0; REQUIRED_LIST = 1; OPTIONAL_LIST = 2; }
  optional Form form = 1;
  optional uint32 iei = 2;
  optional uint32 min_octets = 3;
  optional uint32 max_octets = 4;
  optional uint32 at = 5;
  optional uint32 msb = 6;
  optional uint32 bits = 7;
  optional uint64 lo = 8;
  optional uint64 hi = 9;
  optional Role role = 10;
  optional Source source = 11;
  optional uint32 order = 12;
  optional string layout = 13;
  optional string count = 14;
  optional string counted_by = 15;
  optional string length = 16;
  optional string width = 17;
  optional string tail = 18;
  optional string delegate = 19;
  optional string check = 20;
  optional string selector = 21;
  optional uint32 code = 22;
  optional nascodec.v1.NasDiscriminatorKind code_kind = 23;
  optional nascodec.v1.NasDiscriminatorSourceKind origin = 24;
  optional string ancestor = 25;
  optional Multiplicity multiplicity = 26;
  optional bool decode_only = 27;
  optional uint32 value_bits = 28;
  optional bool omit_li = 29;
}
extend google.protobuf.FieldOptions {
  optional Slot M = 58001;
  optional Slot C = 58002;
  optional Slot O = 58003;
  optional Slot F = 58004;
}
```

##### [nas_5gmm.proto](../../../examples/NAS/schema/nas_5gmm.proto)

```protobuf
message AuthenticationRequest {
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV min_octets: 2 max_octets: 255 }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 min_octets: 16 max_octets: 16 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 min_octets: 16 max_octets: 16 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 min_octets: 4 max_octets: 1500 }];
  reserved 900 to 999;
}

message RegistrationRequest {
  option (nascodec.v1.nas_message) = {
    name: "REGISTRATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.6"
    table: "8.2.6.1.1"
    message_type_code: 65
    extended_protocol_discriminator: 126
    direction: "UE to network"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 43
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  FiveGsRegistrationType five_gs_registration_type = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 4 bits: 4 }];
  NasKeySetIdentifier ng_ksi = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 }];
  FiveGsMobileIdentity five_gs_mobile_identity = 7 [(NAS.M) = { form: LV_E min_octets: 4 max_octets: 65535 }];
  optional NasKeySetIdentifier non_current_native_nas_key_set_identifier = 13 [(NAS.O) = { form: TV4 iei: 0x0C min_octets: 1 max_octets: 1 }];
  optional FiveGmmCapability five_gmm_capability = 14 [(NAS.O) = { form: TLV iei: 0x10 min_octets: 1 max_octets: 13 }];
  optional UeSecurityCapability ue_security_capability = 15 [(NAS.O) = { form: TLV iei: 0x2E min_octets: 2 max_octets: 8 }];
  optional Nssai requested_nssai = 17 [(NAS.O) = { form: TLV iei: 0x2F min_octets: 2 max_octets: 72 }];
  optional FiveGsTrackingAreaIdentity last_visited_registered_tai = 18 [(NAS.O) = { form: TV iei: 0x52 min_octets: 6 max_octets: 6 }];
  optional S1UeNetworkCapability s1_ue_network_capability = 19 [(NAS.O) = { form: TLV iei: 0x17 min_octets: 2 max_octets: 13 }];
  optional UplinkDataStatus uplink_data_status = 20 [(NAS.O) = { form: TLV iei: 0x40 min_octets: 2 max_octets: 32 }];
  optional PduSessionStatus pdu_session_status = 21 [(NAS.O) = { form: TLV iei: 0x50 min_octets: 2 max_octets: 32 }];
  optional MicoIndication mico_indication = 25 [(NAS.O) = { form: TV4 iei: 0x0B min_octets: 1 max_octets: 1 }];
  optional UeStatus ue_status = 27 [(NAS.O) = { form: TLV iei: 0x2B min_octets: 1 max_octets: 1 }];
  optional FiveGsMobileIdentity additional_guti = 28 [(NAS.O) = { form: TLV_E iei: 0x77 min_octets: 11 max_octets: 11 }];
  optional AllowedPduSessionStatus allowed_pdu_session_status = 29 [(NAS.O) = { form: TLV iei: 0x25 min_octets: 2 max_octets: 32 }];
  optional UeUsageSetting ue_usage_setting = 30 [(NAS.O) = { form: TLV iei: 0x18 min_octets: 1 max_octets: 1 }];
  optional FiveGsDrxParameters requested_drx_parameters = 31 [(NAS.O) = { form: TLV iei: 0x51 min_octets: 1 max_octets: 1 }];
  optional EpsNasMessageContainer eps_nas_message_container = 32 [(NAS.O) = { form: TLV_E iei: 0x70 min_octets: 1 max_octets: 65535 }];
  optional LadnIndication ladn_indication = 33 [(NAS.O) = { form: TLV_E iei: 0x74 min_octets: 0 max_octets: 808 }];
  optional PayloadContainerType payload_container_type = 34 [(NAS.O) = { form: TV4 iei: 0x08 min_octets: 1 max_octets: 1 }];
  optional PayloadContainer payload_container = 35 [(NAS.O) = { form: TLV_E iei: 0x7B min_octets: 1 max_octets: 65535 }];
  optional NetworkSlicingIndication network_slicing_indication = 36 [(NAS.O) = { form: TV4 iei: 0x09 min_octets: 1 max_octets: 1 }];
  optional FiveGsUpdateType five_gs_update_type = 38 [(NAS.O) = { form: TLV iei: 0x53 min_octets: 1 max_octets: 1 }];
  optional MobileStationClassmark2 mobile_station_classmark_2 = 39 [(NAS.O) = { form: TLV iei: 0x41 min_octets: 3 max_octets: 3 }];
  optional SupportedCodecList supported_codecs = 44 [(NAS.O) = { form: TLV iei: 0x42 min_octets: 3 max_octets: 255 }];
  optional NasMessageContainer nas_message_container = 45 [(NAS.O) = { form: TLV_E iei: 0x71 min_octets: 1 max_octets: 65535 }];
  optional EpsBearerContextStatus eps_bearer_context_status = 49 [(NAS.O) = { form: TLV iei: 0x60 min_octets: 2 max_octets: 2 }];
  optional ExtendedDrxParameters requested_extended_drx_parameters = 51 [(NAS.O) = { form: TLV iei: 0x6E min_octets: 1 max_octets: 2 }];
  optional GprsTimer3 t3324_value = 52 [(NAS.O) = { form: TLV iei: 0x6A min_octets: 1 max_octets: 1 }];
  optional UeRadioCapabilityId ue_radio_capability_id = 54 [(NAS.O) = { form: TLV iei: 0x67 min_octets: 1 max_octets: 255 }];
  optional MappedNssai requested_mapped_nssai = 55 [(NAS.O) = { form: TLV iei: 0x35 min_octets: 1 max_octets: 40 }];
  optional AdditionalInformationRequested additional_information_requested = 56 [(NAS.O) = { form: TLV iei: 0x48 min_octets: 1 max_octets: 1 }];
  optional WusAssistanceInformation requested_wus_assistance_information = 57 [(NAS.O) = { form: TLV iei: 0x1A min_octets: 1 max_octets: 1 }];
  optional N5gcIndication n5gc_indication = 58 [(NAS.O) = { form: TV4 iei: 0x0A min_octets: 1 max_octets: 1 }];
  optional NbN1ModeDrxParameters requested_nb_n1_mode_drx_parameters = 61 [(NAS.O) = { form: TLV iei: 0x30 min_octets: 1 max_octets: 1 }];
  optional UeRequestType ue_request_type = 62 [(NAS.O) = { form: TLV iei: 0x29 min_octets: 1 max_octets: 1 }];
  optional PagingRestriction paging_restriction = 67 [(NAS.O) = { form: TLV iei: 0x28 min_octets: 1 max_octets: 33 }];
  optional ServiceLevelAaContainer service_level_aa_container = 68 [(NAS.O) = { form: TLV_E iei: 0x72 min_octets: 1 max_octets: 65535 }];
  optional Nid nid = 69 [(NAS.O) = { form: TLV iei: 0x32 min_octets: 6 max_octets: 6 }];
  optional PlmnIdentity ue_determined_plmn_with_disaster_condition = 70 [(NAS.O) = { form: TLV iei: 0x16 min_octets: 3 max_octets: 3 }];
  optional PeipsAssistanceInformation requested_peips_assistance_information = 71 [(NAS.O) = { form: TLV iei: 0x2A min_octets: 1 max_octets: 1 }];
  optional GprsTimer3 requested_t3512_value = 73 [(NAS.O) = { form: TLV iei: 0x3B min_octets: 1 max_octets: 1 }];
  optional UnavailabilityInformation unavailability_information = 74 [(NAS.O) = { form: TLV iei: 0x3C min_octets: 1 max_octets: 7 }];
  optional Non3gppPathSwitchingInformation non_3gpp_path_switching_information = 75 [(NAS.O) = { form: TLV iei: 0x3F min_octets: 1 max_octets: 1 }];
  optional Aun3Indication aun3_indication = 76 [(NAS.O) = { form: TLV iei: 0x56 min_octets: 1 max_octets: 1 }];
  optional LpWuspsAssistanceInformation requested_lp_wusps_assistance_information = 77 [(NAS.O) = { form: TLV iei: 0x64 min_octets: 1 max_octets: 1 }];
  reserved 900 to 999;
}

message RegistrationReject {
  option (nascodec.v1.nas_message) = {
    name: "REGISTRATION REJECT"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.9"
    table: "8.2.9.1.1"
    message_type_code: 68
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 5
    optional_ie_count: 15
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  FiveGmmCause five_gmm_cause = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 }];
  optional GprsTimer2 t3346_value = 6 [(NAS.O) = { form: TLV iei: 0x5F min_octets: 1 max_octets: 1 }];
  optional GprsTimer2 t3502_value = 7 [(NAS.O) = { form: TLV iei: 0x16 min_octets: 1 max_octets: 1 }];
  optional EapMessage eap_message = 8 [(NAS.O) = { form: TLV_E iei: 0x78 min_octets: 4 max_octets: 1500 }];
  optional RejectedNssai rejected_nssai = 9 [(NAS.O) = { form: TLV iei: 0x69 min_octets: 2 max_octets: 40 }];
  optional CagInformationList cag_information_list = 10 [(NAS.O) = { form: TLV_E iei: 0x75 min_octets: 0 max_octets: 65535 }];
  optional ExtendedRejectedNssai extended_rejected_nssai = 11 [(NAS.O) = { form: TLV iei: 0x68 min_octets: 3 max_octets: 88 }];
  optional RegistrationWaitRange disaster_return_wait_range = 12 [(NAS.O) = { form: TLV iei: 0x2C min_octets: 2 max_octets: 2 }];
  optional ExtendedCagInformationList extended_cag_information_list = 13 [(NAS.O) = { form: TLV_E iei: 0x71 min_octets: 0 max_octets: 65535 }];
  optional GprsTimer3 lower_bound_timer_value = 14 [(NAS.O) = { form: TLV iei: 0x3A min_octets: 1 max_octets: 1 }];
  optional FiveGsTrackingAreaIdentityList forbidden_tais_for_the_list_of_five_gs_forbidden_tracking_areas_for_roaming = 15 [(NAS.O) = { form: TLV iei: 0x1D min_octets: 7 max_octets: 112 }];
  optional FiveGsTrackingAreaIdentityList forbidden_tais_for_the_list_of_five_gs_forbidden_tracking_areas_for_regional_provision_of_service = 16 [(NAS.O) = { form: TLV iei: 0x1E min_octets: 7 max_octets: 112 }];
  optional N3iwfIdentifier n3iwf_identifier = 17 [(NAS.O) = { form: TLV iei: 0x3E min_octets: 5 max_octets: 255 }];
  optional TnanInformation tnan_information = 18 [(NAS.O) = { form: TLV iei: 0x4D min_octets: 1 max_octets: 255 }];
  optional ExtendedFiveGmmCause extended_five_gmm_cause = 19 [(NAS.O) = { form: TLV iei: 0x62 min_octets: 1 max_octets: 1 }];
  optional AccessTechnologyUtilizationControl access_technology_utilization_control = 20 [(NAS.O) = { form: TLV iei: 0x63 min_octets: 2 max_octets: 3 }];
  reserved 900 to 999;
}
```

##### [nas_5gmm_ies.proto](../../../examples/NAS/schema/nas_5gmm_ies.proto)

```protobuf
message Abba {
  option (nascodec.v1.nas_ie) = {
    name: "ABBA"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.10"
    table: "9.11.3.10.1"
    value_min_octets: 2
    value_max_octets: 255
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    definition_source: "3GPP TS 33.501 Release 19 (non-specific reference [24]; exact version not established; clause not cited by TS 24.501 V19.6.2)"
  };
  bytes value = 1 [(NAS.F) = { delegate: "R-DELEGATED-ABBA" source: DELEGATED }];
  reserved 2 to 20;
}

message NsagEntry {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-NSAG-ENTRY-ELEMENT"
  };
  uint32 length_of_nsag = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 5 hi: 196 length: "R-5GMM-NSAG-ENTRY-LENGTH" }];
  uint32 nsag_identifier = 2 [(NAS.F) = { at: 2 msb: 8 bits: 8 lo: 0 hi: 255 source: WIRE }];
  NsagSnssaiList snssai_list = 3 [(NAS.F) = { source: WIRE }];
  uint32 nsag_priority = 4 [(NAS.F) = { lo: 0 hi: 255 tail: "R-5GMM-NSAG-ENTRY-TRAILERS" source: WIRE }];
  optional NsagTaiList tai_list = 5 [(NAS.O) = { tail: "R-5GMM-NSAG-ENTRY-TRAILERS" source: WIRE }];
  reserved 6 to 25;
}

message NsagTaiList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-NSAG-TAI-LIST-ELEMENT"
  };
  uint32 length = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 7 hi: 112 length: "R-5GMM-NSAG-TAI-LIST-LENGTH" }];
  FiveGsTrackingAreaIdentityList tai_list = 2 [(NAS.F) = { source: WIRE }];
  reserved 3 to 22;
}

message PayloadContainer {
  option (nascodec.v1.nas_ie) = {
    name: "Payload container"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.39"
    table: "9.11.3.39.1"
    value_min_octets: 1
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    value_layout_rule_id: "R-5GMM-PAYLOAD-CONTAINER-LAYOUT"
  };
  optional PayloadContainerEventNotification event_notification = 1 [(NAS.C) = { check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: WIRE }];
  optional PayloadContainerMultiplePayloads multiple_payloads = 2 [(NAS.C) = { check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: WIRE }];
  optional bytes payload_content = 3 [(NAS.C) = { delegate: "R-5GMM-PAYLOAD-CONTAINER-DELEGATED-CONTENT" check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: DELEGATED }];
  reserved 4 to 23;
}

message PayloadContainerType {
  option (nascodec.v1.nas_ie) = {
    name: "Payload container type"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.40"
    table: "9.11.3.40.1"
    value_min_octets: 1
    value_max_octets: 1
    repetition: NAS_IE_REPETITION_NOT_REPEATED
  };
  PayloadContainerTypeValue payload_container_type_value = 1 [(NAS.F) = { at: 1 msb: 4 bits: 4 source: WIRE }];
  reserved 2 to 21;
}

message LadnInformationEntry {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-LADN-INFORMATION-ENTRY-LAYOUT"
  };
  uint32 length_of_dnn_value = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 1 hi: 100 length: "R-5GMM-LADN-INFORMATION-DNN-LENGTH" }];
  bytes dnn_value = 2 [(NAS.F) = { lo: 1 hi: 100 source: WIRE }];
  uint32 length_of_tracking_area_identity_list = 3 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 7 hi: 112 length: "R-5GMM-LADN-INFORMATION-TAI-LENGTH" tail: "R-5GMM-LADN-INFORMATION-TAI-TRAILER" }];
  FiveGsTrackingAreaIdentityList tracking_area_identity_list = 4 [(NAS.F) = { tail: "R-5GMM-LADN-INFORMATION-TAI-TRAILER" source: WIRE }];
  reserved 5 to 24;
}

message ConsecutiveTacList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-TAI-LIST-CONSECUTIVE-LAYOUT"
  };
  PlmnIdentity plmn = 1 [(NAS.F) = { source: WIRE }];
  TrackingAreaCode first_tac = 2 [(NAS.F) = { source: WIRE }];
  reserved 3 to 22;
}
```

##### [nas_5gsm_ies.proto](../../../examples/NAS/schema/nas_5gsm_ies.proto)

```protobuf
message QosRule {
  uint32 qos_rule_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 0 hi: 255 source: WIRE }];
  uint32 length_of_qos_rule = 2 [(NAS.F) = { at: 2 msb: 8 bits: 16 length: "R-LENGTH-QOSRULE" }];
  QosRuleOperationCode rule_operation_code = 3 [(NAS.F) = { at: 4 msb: 8 bits: 3 source: WIRE }];
  bool dqr = 4 [(NAS.F) = { at: 4 msb: 5 bits: 1 source: WIRE }];
  uint32 number_of_packet_filters = 5 [(NAS.F) = { at: 4 msb: 4 bits: 4 lo: 0 hi: 15 count: "R-COUNT-QOSRULE-PACKET-FILTERS" }];
  oneof packet_filter_list {
    PacketFilterIdentifiers packet_filter_identifiers = 6 [(NAS.C) = { selector: "rule_operation_code" }];
    PacketFilterList packet_filters = 7 [(NAS.C) = { selector: "rule_operation_code" }];
  }
  optional uint32 qos_rule_precedence = 8 [(NAS.C) = { lo: 0 hi: 255 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 8 }];
  optional bool segregation = 9 [(NAS.C) = { at: 1 msb: 7 bits: 1 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 9 }];
  optional uint32 qos_flow_identifier = 10 [(NAS.C) = { at: 1 msb: 6 bits: 6 lo: 1 hi: 63 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 10 }];
  reserved 11 to 31;
}

message PacketFilterList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-PACKET-FILTER-LIST-LAYOUT"
  };
  repeated PacketFilter packet_filters = 1 [(NAS.F) = { layout: "R-PACKET-FILTER-ELEMENT" }];
}

message ExtendedProtocolConfigurationOptions {
  option (nascodec.v1.nas_ie) = {
    name: "Extended protocol configuration options"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.4.6"
    table: "9.11.4.6"
    value_min_octets: 1
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    definition_source: "3GPP TS 24.008 V19.5.0 clause 10.5.6.3A"
    value_layout_rule_id: "R-EPCO-CONTAINER-LAYOUT"
  };
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 1
      value: 1
    }
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 7
      bit_width: 4
      value: 0
    }
  };
  uint32 configuration_protocol = 1 [(NAS.F) = { at: 1 msb: 3 bits: 3 source: WIRE }];
  repeated ProtocolConfigurationOption protocol_options = 2 [(NAS.F) = { layout: "R-EPCO-PROTOCOL-OPTION-LAYOUT" }];
  repeated AdditionalParameter additional_parameters = 3 [(NAS.F) = { layout: "R-EPCO-ADDITIONAL-PARAMETER-LAYOUT" }];
  reserved 4 to 15;
}

message ProtocolConfigurationOption {
  uint32 protocol_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 16 source: WIRE }];
  uint32 length = 2 [(NAS.F) = { at: 3 msb: 8 bits: 8 length: "R-LENGTH-PCO-OPTION-CONTENTS" width: "R-EPCO-PROTOCOL-OPTION-LENGTH-WIDTH" }];
  bytes contents = 3 [(NAS.F) = { delegate: "R-DELEGATED-PCO-UNIT-CONTENTS" source: WIRE }];
}

message AdditionalParameter {
  uint32 container_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 16 source: WIRE }];
  uint32 length = 2 [(NAS.M) = { at: 3 bits: 8 length: "R-LENGTH-EPCO-ADDITIONAL-CONTENTS" width: "R-EPCO-CONTAINER-LENGTH-WIDTH" }];
  oneof value {
    EpcoSupportIndicator qos_rules_two_octet_length_support = 3 [(NAS.F) = { selector: "container_identifier" code: 0x0023 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    EpcoSupportIndicator qos_flow_descriptions_two_octet_length_support = 4 [(NAS.F) = { selector: "container_identifier" code: 0x0024 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    ServiceLevelAaContainer service_level_aa_container = 5 [(NAS.F) = { selector: "container_identifier" code: 0x0041 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    UnknownAdditionalParameter unknown = 15 [(NAS.F) = { selector: "container_identifier" }];
  }
}

message EcsAddress {
  option (nascodec.v1.nas_ie) = {
    name: "ECS address"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.4.34"
    table: "9.11.4.34.1"
    value_min_octets: 5
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    value_layout_rule_id: "R-ECS-ADDRESS-LAYOUT"
    spec_conflicts {
      id: "C-ECS-ADDRESS-TYPE-NIBBLE-ORDER"
      clause: "3GPP TS 24.501 V19.6.2 clause 9.11.4.34, table 9.11.4.34.1"
      clause_assertion: "Table 9.11.4.34.1 places the type of ECS address in bits 1 to 4 of octet 4 and the type of spatial validity condition in bits 5 to 8 of octet 4."
      table: "3GPP TS 24.501 V19.6.2 figure 9.11.4.34.1"
      table_assertion: "Figure 9.11.4.34.1 draws the type of ECS address in the left (more significant) nibble of octet 4 and the type of spatial validity condition in the right (less significant) nibble."
      schema_resolution: "The schema follows the explicit bit positions of table 9.11.4.34.1: type of ECS address in bits 4 to 1 (bit_msb 4, width 4) and type of spatial validity condition in bits 8 to 5 (bit_msb 8, width 4) of value octet 1."
      validator_treatment: NAS_SPEC_CONFLICT_TREATMENT_DO_NOT_ENFORCE_PENDING_REVIEW
      rule_ids: "R-ECS-ADDRESS-LAYOUT"
    }
  };
  EcsAddressType type_of_ecs_address = 1 [(NAS.F) = { at: 1 msb: 4 bits: 4 source: WIRE }];
  EcsSpatialValidityConditionType type_of_spatial_validity_condition = 2 [(NAS.F) = { at: 1 msb: 8 bits: 4 source: WIRE }];
  oneof ecs_address {
    EcsIpv4Address ipv4_address = 3 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsIpv6Address ipv6_address = 4 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsFqdnAddress fqdn_address = 5 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsUnspecifiedAddressInformation unspecified_address_information = 6 [(NAS.C) = { selector: "type_of_ecs_address" }];
  }
  optional EcsGeographicalValidityContents geographical_validity_contents = 7 [(NAS.C) = {}];
  optional EcsTrackingAreaValidityContents tracking_area_validity_contents = 8 [(NAS.C) = {}];
  optional EcsCountryWideValidityContents country_wide_validity_contents = 9 [(NAS.C) = {}];
  optional EcsInformationIndicators information_indicators = 10 [(NAS.C) = {}];
  optional EcsAuthenticationMethods ecs_authentication_methods = 11 [(NAS.C) = {}];
  optional EcsSupportedPlmnsInformationList ecs_supported_plmns_information_list = 12 [(NAS.C) = {}];
  reserved 13 to 32;
}

message EcsInformationIndicators {
  option (nascodec.v1.nas_wire) = {
    value_octets: 1
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 6
      value: 0
    }
  };
  bool ecs_authentication_methods_indicator = 1 [(NAS.F) = { at: 1 msb: 1 bits: 1 source: WIRE }];
  bool ecs_supported_plmns_information_list_indicator = 2 [(NAS.F) = { at: 1 msb: 2 bits: 1 source: WIRE }];
  reserved 3 to 22;
}

message Tmgi {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-MBS-TMGI-SESSION-ID-LAYOUT"
  };
  uint32 length_of_tmgi_contents = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 3 hi: 6 length: "R-LENGTH-TMGI-CONTENTS" }];
  bytes mbms_service_id = 2 [(NAS.F) = { at: 2 msb: 8 bits: 24 delegate: "R-DELEGATED-TMGI" source: WIRE }];
  optional bytes mcc_mnc = 3 [(NAS.C) = { at: 5 msb: 8 bits: 24 delegate: "R-DELEGATED-TMGI-MCC-MNC" source: DELEGATED }];
}

message Ipv4ConnectionInformation {
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 6
      value: 0
    }
    layout_rule_id: "R-IPV4-CONNECTION-INFORMATION-LAYOUT"
  };
  bool ipv4_address_present = 1 [(NAS.F) = { at: 1 msb: 1 bits: 1 source: WIRE }];
  bool ipv4_port_range_present = 2 [(NAS.F) = { at: 1 msb: 2 bits: 1 source: WIRE }];
  optional bytes ipv4_address = 3 [(NAS.C) = { bits: 32 source: WIRE }];
  optional uint32 number_of_ipv4_port_ranges = 4 [(NAS.C) = { bits: 8 count: "R-COUNT-NON-3GPP-IPV4-PORT-RANGES" }];
  repeated PortRange ipv4_port_ranges = 5 [(NAS.F) = { layout: "R-NON-3GPP-DEVICE-PORT-RANGE-ELEMENT" counted_by: "number_of_ipv4_port_ranges" }];
}
```

<a id="inherit-nas"></a>
### 4.1.39 Inherited bounds and flat headers · PROPOSED

#### Scope and method

Fix the [previous field comparison](#syntax-nas) at `6b9cfd4`. The nine source files used in the isolated CI branch match that snapshot. Match every field by qualified owner and tag. Preserve name, type, native presence, oneof membership, reservations and declaration order. A type-level interval is a value-octet default only on a direct message IE. A prefix supplies options on existing fields. Neither operation inserts a PB field. Read [the type inventory](inherit-inventory-v8.csv), [candidate declarations](inherit-fields-v8.csv) and [use sites](inherit-domains-v8.csv) together.

The 461 owners include 58 messages, 177 IE definitions, 224 nested structures and 2 auxiliary types. All 1,930 fields participate, including 9 storage-only fields. Of 177 IE types, 164 have direct occurrences and 13 do not. TimeDuration has no type interval. Do not invent a default for it. The inventory column `unconditional` means only that all observed direct ranges match. It confers no execution permission.

#### Cumulative authoring cost

Count supplied field metadata scalars and extension markers as before. Include one prefix selection per message starting at H2. The per-field columns exclude this shared marker. The type totals include it. Hold the registry and existing type declarations fixed.

| Variant | Values | Saved at this step |
|---|---:|---:|
| Original source | 14,149 | — |
| H0 · Previous Slot | 9,574 | 4,575 |
| H1 · Independent endpoints | 8,777 | 797 |
| H2 · Shared prefix | 7,213 | 1,564 |
| H3 · Inner bit source | 6,516 | 697 |

H3 compared with H0 saves 31.94% and 53.95% against the original field metadata count. It contains 6,458 field values plus 58 prefix selections. Compare 1,351 shorter field declarations, 577 equal and 2 longer by scalar count. The [13 template rows](inherit-prefixes-v8.csv) cost another 90 parameter and mode values if stored once. Charging three signature values per row and three template identifiers as well yields 6,648. This is a sensitivity estimate. It excludes compiler logic, imports and other common metadata. It does not predict runtime memory or encoding time.

H1 uses 427 sites. Both endpoints match at 378. A strict subset appears at 46. Three have an upper endpoint above the type maximum. Of the 49 differing rows, 12 supply only a minimum, 29 only a maximum and 8 both. Of 854 endpoints, 57 remain explicit. Among direct types, 152 always match and 12 have overrides. Another experiment could move the single observed frame of each of 78 reused types into a default. This replaces 255 assignments with 78, a theoretical saving of 177. Keep frames visible. There are 18 multi-frame types and 20 types with multiple distinct nonempty IEIs. A new use can differ even when existing uses agree.

H2 uses [37 MM, 20 SM and one protected prefix](inherit-headers-v8.csv). Their first 233 fields cost 1,630 markers and parameters before factoring. Four SM fields in PduSessionModificationRequest retain `multiplicity: UNSET`. Their four F markers and four arguments cost 8. The 8 additional spare halves outside the prefixes stay local. Rejecting a substituted tag at the third field in each signature caught all 58 mutations in the static check.

H3 defaults an unframed bit field with neither a length nor a count rule to WIRE. Preserve explicit DELEGATED and explicit sources on derived links. Remove 699 redundant WIRE values. Add ABSENT to preserve the lack of source metadata on ProtocolDescriptionEntry.flags and its RTP header extension information. ABSENT here concerns metadata only. Neither field becomes absent on the wire by this annotation.

#### Counterexamples and bounds

ABBA inherits 2–255 at all three sites. Authentication Request uses LV. Authentication Result and Security Mode Command use TLV with IEI 0x38. The EAP type has a 4–1501 envelope. Of 22 occurrences, 21 use 4–1500 and RelayAuthenticationRequest uses 5–1501. For RegistrationRequest.additional_guti the type range 1–65535 contracts to 11–11. Blind inheritance would admit 65,534 extra scalar lengths at this site alone. See [Authentication Request](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.1) and the [EAP definition](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.2).

For each site scan zero through one above the greatest of the two declared maxima and the physical cap. Fixed frames use their fixed extent. The 8,376,965 site/length pairs give no difference after expansion. Of these 5,563,501 pass the interval and cap checks. Replacing every occurrence by the type alone changes 393,502 raw decisions. After the cap, 48 sites admit 393,499 extra pairs with none lost. These counts exclude structural reachability. There are four cap conflicts. Preserve the [existing framing holds](#extent-audit). The three LV-E rows exceed 65535 by one. The remaining LV row, Relay Key Request, matches its type at 21–65536 yet exceeds 255 by 65,281. The [message table](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34) and [Type 6 statement](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) still need reconciliation. Keep the reported interval, carrier capacity and release decision distinct.

<a id="inherit-pb"></a>
#### Compiled example and evidence

Import [nas_compact.proto](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/nas_compact.proto) beside the original options. The candidate adds a message extension and a source enum member to the [previous field proposal](#syntax-pb). This example omits explanatory message policy strings for display. The [CI fixture](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/fields.csv) retains the original enclosing options. AuthenticationRequest falls from 65 to 27, RegistrationRequest from 263 to 147. The flat public members remain directly accessible.

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
  reserved 900 to 999;
}
```

[GitHub Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52549175460) ran the [comparison](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/compare.py) at `d6a1651` on Ubuntu 24.04 with protoc 3.21.12, Python 3.12.3 and protobuf 4.21.12. From the checkout run `/usr/bin/python3 experiments/poc/nas-defaults/compare.py` with those dependencies. Failure means an input, compilation, API or observation mismatch. The script builds the two trees separately in temporary directories. It compares 461 module/class identities and option-stripped message shapes and 1,930 field probes in independent interpreters. It checks assignment, presence queries, active arms, deterministic PB bytes, reparse and clear. Reconstructing from compiled options matches 1,930 normalized field records, 427 sites, 489 ordinary condition links and 8 separately scoped aliases. Raw custom option descriptors differ. Protobuf also collapses an implicit enum zero and explicit NONE. The text comparison preserves 5 omissions separately.

The negative fixture changes field 3 from uint32 to a wrapper containing field 1. At value 1 the PB bytes change from `18 01` to `1A 02 08 01`. Keep the original scalar when preserving the Python interface. Only the logical width may be factored.

#### Directional checks

At each compiled site probe zero, both endpoints and their neighbors, the carrier maximum and its successor. Use only representable Decode indicators and fixed extents. Test full and one-short value regions when possible. Encode checks representability before range. Decode observes the carrier before the range and remaining span. Count a shared half octet once in isolation. Each event requests one work unit and the applicable octets. Sweep work from zero through path cost. Probe zero, each cumulative octet cost and one below it. Add sibling success and late parent failure after local success.

For 3,735 Decode and 2,567 Encode inputs, 235,380 comparisons agree on event sequence, first error, retained usage, committed cursor and publication. Reversing budget priority changes 34,429 outcomes. Separately replay the [230 prior inputs](inherit-traces-v8.csv) against expanded fields with original rules (B_diff) and reconstructed rules (C_diff). Both match across 21,831 budget combinations per comparison. These are bounded models sharing tariffs. They exclude complete NAS execution, concrete delegate behavior, generated stubs and other platforms. For subsequent stub checks see the [surface study](#surface-nas). See [IH-P1–P6](../../verification/formal/formal-verification.md#inherit-proof).

<a id="surface-nas"></a>
### 4.1.40 Comparing three complete PB surfaces · PROPOSED / finite tests

#### Scope and reproducibility

R denotes the pinned Schema 2.4.0 at ca-schemas `73b5a7c` with Registry v8. Keep all 833 rules and the [H3 defaults](#inherit-nas). Only the authoring surface varies across A, B and C. The [converter](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/surfaces.py) builds independent import trees. It replaces every field option from [the H3 declarations](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/fields.csv) and preserves surrounding definitions. Join by source, owner and tag. Check the name too. The 1,930 rows span 458 nonempty owners. Include three empty messages from the descriptors to reach 461. The 436 framed declarations include 427 direct IE sites.

[CI run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52554993514) · [Workflow](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/.github/workflows/nas-defaults.yml) · [Navigation probes](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/navigate.py) · [Field ledger](surface-fields-v8.csv) · [Compiler diagnostics](surface-errors-v8.csv)

Run the following from the verification commit on Ubuntu with its recorded dependencies. The CI artifact [`nas-surfaces`](https://github.com/odango-chan/jiesheng-codec/actions/runs/52554993514/artifacts/18159765363) carries the source trees and stubs. Regenerate after expiry. Compile each variant alone. They reuse the same option numbers for different descriptors. The [language proposal](../../design/schema/language-design.md#surface-author) selects one spelling for review.

```sh
P=experiments/poc/nas-defaults
/usr/bin/python3 "$P/surfaces.py" trial
/usr/bin/python3 "$P/navigate.py" trial py
/usr/bin/python3 "$P/navigate.py" trial buf
```

#### Length and review effort

Use single-line ASCII declarations without indentation or newline. Count through the semicolon. Percentiles use nearest rank. Count quoted strings as single tokens, words as tokens and each remaining non-space symbol separately. Width, repeated names and tokens are proxies. No human reading time or preference was measured. Source bytes sum the top-level schema directory, including the changing option definition and fixed rules. They exclude the unchanged imported options outside it. Descriptor bytes include imports.

| Metric | A · aggregate | B · dotted | C · split |
|---|---:|---:|---:|
| Field characters | 165,044 | 163,558 | 181,382 |
| Framed subset | 42,128 | 39,485 | 42,088 |
| Median / P95 / max | 79 / 153 / 288 | 78 / 153 / 288 | 88 / 173 / 313 |
| Over 80 / 100 / 120 | 936 / 564 / 298 | 904 / 539 / 293 | 1,155 / 690 / 406 |
| Tokens | 41,594 | 41,502 | 52,474 |
| Field extension occurrences | 1,699 | 1,699 | 5,056 |
| Fields with multiple extensions | 0 | 0 | 1,537 |
| Option definition bytes | 1,691 | 2,830 | 1,771 |
| Source bytes | 1,795,879 | 1,795,532 | 1,812,297 |
| Descriptor bytes | 1,019,669 | 1,021,759 | 1,023,472 |

Relative to A, B shortens 561 fields and lengthens 297. It saves 2,643 characters on framed fields and adds 1,157 elsewhere. Its net saving is 1,486 characters (0.90%) or 347 bytes with the option file. C shortens 495 and lengthens 1,204. Its net cost is 16,338 characters (9.90%). Of 854 explicit bit widths, just six are the only parameter. All six still carry a conditional role. Keep the coordinates where supplied. A width alone cannot place a shared carrier.

<a id="surface-pb"></a>
#### Complete declarations in the existing message module

Each block replaces the same type in `nas_5gmm.proto` with an additional `import "nas_compact.proto";` for its variant. The original policy strings below document the old extension. They remain unchanged as migration evidence. Rewrite their option references and migrate reflection consumers before adopting a new option package. Keep provenance separately. The experiment excludes clause, table, delegation prose, notes and reference strings from field equality.

#### A

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };

  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
}
```

#### B

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };

  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M).V = { at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M).V = { min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M).LV = {}];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O).TV = { iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O).TLV = { iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O).TLV_E = { iei: 0x78 max_octets: 1500 }];
}
```

#### C

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };

  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = V, (NAS.AT) = 4, (NAS.MSB) = 4, (NAS.BITS) = 4];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = V, (NAS.MIN_OCTETS) = 1, (NAS.MAX_OCTETS) = 1, (NAS.AT) = 4, (NAS.MSB) = 8, (NAS.BITS) = 4, (NAS.ROLE) = SPARE, (NAS.SOURCE) = WIRE];
  Abba abba = 7 [(NAS.M) = LV];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = TV, (NAS.IEI) = 0x21];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = TLV, (NAS.IEI) = 0x20];
  optional EapMessage eap_message = 10 [(NAS.O) = TLV_E, (NAS.IEI) = 0x78, (NAS.MAX_OCTETS) = 1500];
}
```

#### Diagnostics and the discriminating counterexample

Compile one mutation per file with an independent positive control. Use the first diagnostic on the mutated line. All three reject 8 of 13 cases. Seven are shared failures (unknown host type, tag zero, unknown extension, bad form, unknown property, nonnumeric identifier, duplicate identifier). Four shared acceptances require separate checks (missing tag, tag 256, two roles and width zero). A and C reject a repeated form. B rejects an identifier on LV because Body has no identifier property. The [39 rows](surface-errors-v8.csv) preserve statuses and columns.

```protobuf
uint32 test = 1 [(NAS.O).TLV = { iei: 33 }, (NAS.O).TV = { iei: 33 }];
```

With protoc 3.21.12 this compiles. Python `WhichOneof("kind")` reports only TV. The normalized object cannot establish unique source selection. Check raw assignments before merging. This concerns the option carrier. It does not disqualify a value-level ASN.1 CHOICE. For the unknown property, nonnumeric identifier and duplicate identifier, A reports column 28 each time, B reports 32 each time and C reports 33, 45 and 49. These are positions in the precise single-line fixtures. C localizes the offending option more narrowly at the cost of repeated qualifiers.

#### Generated access and IDE navigation

On Ubuntu 24.04 use protoc 3.21.12 with `--python_out` and `--pyi_out`, Python 3.12.3 and protobuf 4.21.12. Run each import closure in a fresh interpreter. Match 461 class identities and option-stripped message descriptors. For every field check the tag, presence behavior, grouping, assignment, deterministic serialization, parse and clear. All 1,930 probes match R per candidate. All 501 class definitions in the five generated stub modules have identical syntax trees across variants. The count includes generated classes outside the message set. Imports and extension helpers may differ.

Use `textDocument/definition` over stdio. Pyright 1.1.405 resolves 461 classes and 1,929 direct fields in each of R, A, B and C to the expected stub file, line and symbol. The exception predates conversion. Field 2 of FiveGsRegistrationType is named `for`. Python rejects `x.for` and the stub lacks that annotated member. The test uses `setattr` and reads false and true through the following typed helper. One additional request per tree resolves to the helper. No public rename is proposed.

```python
from nas_5gmm_ies_pb2 import FiveGsRegistrationType

def get_for(x: FiveGsRegistrationType) -> bool:
    return getattr(x, "for")
```

Buf 1.76.0 resolves the tested PB references in the following table. Each target must be in the correct file and start with the expected symbol. Type references also check the defining line. Extensions include 58 prefixes. Parameter probes count lowercase names, including form in A. C puts property names in extensions. The form probes cover actual framing values, excluding INNER. These are separate server queries. No direct jump from a Python reference into a proto file, editor UI, completion quality or other operating system was tested.

| Reference hits / queries | A | B | C |
|---|---:|---:|---:|
| IE type | 427/427 | 427/427 | 427/427 |
| Other message type | 310/310 | 310/310 | 310/310 |
| Extension | 1,757/1,757 | 1,757/1,757 | 5,114/5,114 |
| Parameter | 4,759/4,759 | 4,323/4,323 | — |
| Frame | 436/436 | 436/436 | 436/436 |

#### Cross-language boundaries and decision

[Generated consumers](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/consumers.py) compile with javac 17 and g++ 13 in C++17 mode. For R, A, B and C, each language resolves all 461 generated types. Each consumes 1,930 single-field vectors from the Python baseline, finds the expected field by tag and name, checks presence or list size and reserializes identical PB bytes. The sole empty Python probe assigns zero to `PayloadContainerEventNotificationIndicator.type_of_event_notification_indicator`. Its enum reserves 1 through 255. Substitute 1 only in the cross-language vectors to observe unknown-enum transport. This value must not be used as a positive NAS witness. The tests cover PB message interoperability. Extension reflection, JSON, application binaries, NAS wire bytes, Rust and Go require separate evidence.

Each candidate reproduces the normalized field metadata, 427 site projections, 489 ordinary condition references and eight aliases. For each comparison, the [same local model](#inherit-pb) reports no difference over 3,735 Decode inputs, 2,567 Encode inputs and 235,380 budget cuts. Reversing priority changes 34,429 results. No new execution rights follow. Retain all four length conflicts, delegated boundaries, incomplete rules and external semantic conditions. The field projection shares a reconstruction function. Full NAS engine validation and [proof](../../verification/formal/formal-verification.md#surface-proof) remain open.

Prefer A. It keeps the existing H3 spelling, has one grouped option per annotated field, rejects repeated forms within that aggregate and yields the smallest candidate descriptor. Choose source-aware checks for ambiguous assignments across aggregates. Reconsider B only with pre-merge checks and measured editorial benefit. C is useful for isolated property diagnostics. Its expansion on multi-parameter sites argues against adopting it globally. No decision authorizes a migration.

<a id="bit-nas"></a>
### 4.1.41 Static bit allocation on NAS · PROPOSED / finite tests

R is the pinned Schema 2.4.0 from ca-schemas `73b5a7c` with Registry v8. A is [the aggregate candidate](#surface-nas) with H3 defaults. P adds the [typed default and opt-in allocation](../../design/schema/language-design.md#bit-author). All three retain the 833 rules and the original storage declarations. The bit inventory starts at A. Header coordinates already supplied by the prefix are excluded. Fixed regions are counted separately.

#### Inventory and cost

The [854 rows](bit-fields-v8.csv) cover [295 owners](bit-types-v8.csv). Of these fields, 813 carry all three parameters, 28 have an octet and width and 13 have only a width among these parameters. Of 841 anchored fields, 832 are local and nine use a relative tail. Keep the latter origin explicit. Never give an unlocated field a speculative first octet.

| Parameter | A | Derived | P explicit |
|---|---:|---:|---:|
| bits | 854 | 362 | 492 |
| at | 841 | 326 | 515 |
| msb | 813 | 617 | 196 |
| Total | 2,508 | 1,305 | 1,203 |

For MSB, 326 predictions include 45 positions at bit 8. Another 291 anchors default to bit 8. Equivalently, remove 336 explicit values equal to 8 then 281 predictions unequal to 8. The 41 previously omitted MSBs contribute no savings. Explicit positions retained in P include technically inferable positions that cost more to abbreviate. The table describes this candidate, with no minimality claim.

| Step over 1,930 fields | Characters | Incremental saving |
|---|---:|---:|
| A | 165,044 | — |
| Boolean default | 162,148 | 2,896 |
| Also default MSB | 159,796 | 2,352 |
| P fields alone | 153,101 | 6,695 |
| P with 55 direction declarations | 154,425 | −1,324 |

Use the previous single-line comparison. Net saving is 10,619 characters (6.43%). Exactly 701 fields shorten, 1,229 stay equal and none grow. Field lines over 100 characters fall from 564 to 548. P95 falls from 153 to 150. Including option definitions and the fixed rules, top-level source bytes fall from 1,795,879 to 1,785,546. The DescriptorSet including imports falls from 1,019,669 to 1,016,398 bytes. None of these is a runtime memory or throughput estimate.

The three parameters alone shrink 52.03%. With direction selectors counted, 1,258 entries remain. The broader [H3 metric](#inherit-nas) also counts extension markers. Remove 1,305 assignments and 166 empty F markers, add 55 selectors and retain 58 prefixes. The total goes from 6,516 to 5,100 (−21.73%). This metric excludes the shared option library.

<a id="bit-enums"></a>
#### Which widths survive

All 362 Boolean fields use one bit here. Preserve native optionality and all presence roles. Keep the widths on 293 uint32, five uint64, 66 bytes, 24 nested values and 104 enum fields. Of 163 integer fields with explicit upper bounds, 129 match the minimum positive bit width and 34 have wider carriers. A constrained value can still occupy a larger slot.

The [enum ledger](bit-enums-v8.csv) records named codes and reserved intervals for 93 enum types. Compare bit lengths with a one-bit floor. The highest named code matches 54 fields and narrows 50. Including PB reservation endpoints matches 82 and still narrows 22. QosFlowParameterIdentifier reaches 7 but occupies 8 bits. A 3-bit read would shift the next field. PB naming may include placeholders. Reserved numbers protect the schema namespace. Neither set defines legal NAS transmission or unknown-code handling. Preserve the existing mapping and receive policy.

<a id="bit-carriers"></a>
#### Order, shared carriers and fixed bits

Evaluate all nonempty owners. Among the 295 with bit declarations, exclude 13 with framing, 28 with real choices and 119 with rule or placement dependencies, in this order. The remaining 135 have 454 fields. With a blind cumulative offset and no resets, HIGH misplaces 361 fields. LOW misplaces 80 including non-fitting slots. Neither direction alone recovers 13 owners. Compare the explicit, LOW and HIGH costs per eligible owner. Include the directive and any anchors. Favor explicit on a tie, then LOW. Reconstruct using [the checked allocation algorithm](../../design/schema/encoding-rules.md#bit-encoding).

Select LOW for 51 owners (315 predictions across 328 fields), HIGH for four (11 of 15). Keep the other 80 eligible owners explicit. Of the 515 remaining octet positions, 387 are in excluded owners, 111 are in unselected eligible owners and 17 reset the position within selected owners. No optionality is inferred. The following complete declaration keeps the original IE and fixed region. Bit 8 remains explicitly fixed at zero.

```protobuf
message FiveGsRegistrationResult {
  option (NAS.PACK) = LOW;
  option (nascodec.v1.nas_ie) = {
    name: "5GS registration result"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.6"
    table: "9.11.3.6.1"
    value_min_octets: 1
    value_max_octets: 1
    repetition: NAS_IE_REPETITION_NOT_REPEATED
  };
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 1
      value: 0
      spec_ref: "TS 24.501 9.11.3.6"
      notes: "spare/fixed bits: Spare"
    }
  };
  FiveGsRegistrationResultValue five_gs_registration_result_value = 1 [(NAS.F) = { bits: 3 }];
  bool sms_allowed = 2;
  bool nssaa_performed = 3;
  bool emergency_registered = 4;
  bool disaster_roaming_registration_result_value = 5;
}
```

The [pair ledger](bit-pairs-v8.csv) compares masks at the same local origin. Of 1,289 pairs sharing an octet, 1,034 field pairs are disjoint, 214 field-to-fixed pairs are disjoint and two fixed pairs are disjoint. The remaining 39 overlap. They cover 24 fields in six owners. FiveGsMobileIdentity contributes 32 pairs, SorTransparentContainer three, and UeParametersUpdateTransparentContainer, PeipsAssistanceInformationTypeParameter, N3iwfIdentifier and LpWuspsAssistanceInformationType one each. Each pair has the same selector and disjoint numeric sets under the original biconditional guards. No simultaneous match occurs in 536 pair/code checks. This is a local exclusivity check. Unassigned codes still need their own policy. Retain every selector and explicit placement.

All [250 fixed regions](bit-fixed-v8.csv) remain explicit. Of these 248 specify zero. ExtendedProtocolConfigurationOptions specifies 1 and EcsMcc specifies 15. The 19 field names containing spare or reserved are a separate search aid. A name does not determine a fill or a receive action. Among the 841 anchored positions, 143 cross octets. Of these, 136 are integral octet widths and seven have non-integral widths. The 36-bit nr_cell_id in SnssaiLocationValidityNrCgi is the only crossing whose start P predicts. Keep its following anchor after the hole. Preserve the 20-bit flow label and 12-bit VLAN identifier at MSB 4. Never treat relative tails as absolute overlaps.

<a id="bit-tests"></a>
#### Toolchain, execution slices and limits

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52557244243) · [Source trees and stubs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52557244243/artifacts/18158708491) · [Candidate rows](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/packed.csv) · [Descriptor resolver](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/packed.py) · [Independent regeneration](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/rebuild_bits.py) · [Mask tests](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/bit_vectors.py) · [Navigation](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/navigate.py)

Run the [workflow](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/.github/workflows/nas-defaults.yml) on Ubuntu 24.04. Use protoc 3.21.12, Python 3.12.3, protobuf 4.21.12, Pyright 1.1.405 and Buf 1.76.0. A separate octet/free-space implementation regenerates all 1,930 P declarations from A. The packed-coordinate resolver uses only the compiled descriptors. It does not consult the original coordinates. The comparison retains the baseline exclusions for provenance strings.

* The first site comparison exposed five differences. RegistrationRequest, DeregistrationRequestUeOriginating, ServiceRequest, ControlPlaneServiceRequest and PduSessionEstablishmentAccept read a missing MSB as zero. Resolve the profile default before projecting sites. P then has 28 source-presence differences in reconstructed metadata, all originally absent MSBs at known octets. Keep their spelling in the ledger. Effective fields and 427 sites match, including 489 condition references and eight aliases. Raw custom options differ.
* R, A and P agree on 461 class identities, message shapes, 1,930 field probes and 501 stub class trees. For A and P each, Pyright resolves 461 classes, 1,929 direct fields and the existing `for` helper. Buf resolves 427 IE types, 310 other message references, 1,646 extension references, 3,454 parameter keys, 436 forms and all 55 packing selections in P. These are language-server requests. The previous Java and C++ tests cover A. They were not rerun for P.

* For 55 selected owners, vary the 111 optional or conditional sites with full, empty-optional and single-omission patterns. Check 170 distinct owner/pattern cases at 1,609 ends. These exercise static occupancy, including patterns outside the protocol domain. Omission must never shift a following slot.
* Compare bit-by-bit masks with octet fragments for 841 anchors and 250 fixed regions. Supply the 13 unlocated widths with synthetic starts 1, 2 and 17. Compare 474,880 extraction cases, 14,968 writes, 64,000 fixed-byte comparisons and 320,000 pair-byte merges. Each extraction varies one byte through its domain with the others zero. Writes vary edge values and four background bytes. Dynamic entry authorization remains outside this test.

* Use the [existing local tariff](#inherit-pb) with one work unit per check or action and one byte per newly acquired carrier. Test each pre-acquisition truncation, success, late parent failure and Encode overflow. Include disjoint two-mask continuations. Across 4,115 Decode paths and 5,245 Encode paths plus pair continuations, 372,805 budget cuts preserve the local first failure, usage, cursor and publication. Reversing priority changes 18,392 outcomes. Charging a shared carrier twice changes 2,500 targeted outcomes. Forcing bit 8 changes 509 tested masks. Separately the 427 envelope comparisons match across 235,380 cuts. Both sides share the event observer. These finite checks do not validate the full NAS engine, every error composition or a machine proof. Track [BT-P1–P6](../../verification/formal/formal-verification.md#bit-proof).

<a id="scalar-nas"></a>
### 4.1.42 Common options and presence inference · PROPOSED / finite tests

R is ca-schemas `73b5a7c`, Schema 2.4.0, Registry v8. P is the [packed baseline](#bit-nas). [U](../../design/schema/language-design.md#scalar-author) moves field facts into public options and recovers empty roles. S also substitutes a local octet parameter. Keep the [rule language study](#syntax-nas) separate. All 833 rules stay in place. No correction to a disputed protocol relation enters this comparison.

#### Population and reduction

[461 owners](scalar-types-v8.csv) include 58 messages, 177 IEs and 226 supporting types. Retain 3 empty definitions. The [1,930 field pairs](scalar-fields-v8.csv) contain 737 message references including 94 repeated fields, 258 enum fields, 386 uint32, 5 uint64, 362 bool, 181 bytes and 1 string. Preserve 35 actual oneof groups. Compare all 427 direct IE sites.

| Step | Field characters | With PACK | Top-level proto bytes | Descriptor bytes with imports |
|---|---:|---:|---:|---:|
| P | 153,101 | 154,425 | 1,785,546 | 1,016,398 |
| Remove empty roles only | 151,331 | 152,655 | — | — |
| Then use WIRE only for common facts | 150,987 | 152,311 | — | — |
| U including BITS | 150,607 | 151,931 | 1,783,477 | 1,016,038 |
| S including octet conversion | 150,576 | 151,900 | 1,783,474 | 1,016,065 |

Count each single-line field without indentation, comments or line terminator. The 55 PACK declarations add 1,324 characters. Unchanged prefix and type options enter the source byte column only. Intermediate rows measure text. U shortens 462 fields across 177 owners. The other 1,468 stay identical. Savings are 1,770 + 344 + 380 = 2,494 characters or 1.62% including PACK. Counts over 80, 100 and 120 characters change from 891, 548 and 268 to 880, 544 and 268. P95 stays at 150. Long rule identifiers remain.

Of 800 F aggregates, 344 move to common syntax. WIRE covers 306 fields across 73 bool, 113 uint32, 2 uint64, 82 enum, 32 bytes and 4 nested windows. BITS covers 38 widths across 23 uint32, 1 uint64 and 14 enum fields. The nested windows carry RemoteUePortRange. Their children keep their own layout. Of 185 bound pairs, 170 constrain unsigned fields and 15 belong to bytes. Preserve units. Only 57 pairs move to WIRE.

Classify the remaining 456 F fields by the first property outside the common set in declaration order. Layout accounts for 93, delegation 105, length 75, count 23, tail 12, selector/code/origin 76, source 66, multiplicity 4, decode-only 1 and enclosing width 1. This partition avoids double counting. It gives an upper bound for this design. It does not establish minimal syntax.

U leaves 515 bare fields, 344 public options and 1,071 NAS field options comprising 76 M, 370 O, 169 C and 456 F. NAS occurrences fall from 1,533 to 1,071. All annotated fields fall from 1,533 to 1,415. The field extension vocabulary grows from 4 to 6. Retain 2 message options and 5 existing outer option names. All [29 property names](scalar-params-v8.csv) remain, with 5 shared. Counting one per extension, aggregate property, PREFIX and PACK gives P = 1,533 + 3,454 + 58 + 55 = 5,100 and U = 1,415 + 2,625 + 791 + 58 + 55 = 4,944. Counting the 38 direct BITS values again gives 4,982. No width fact disappears.

#### Where to stop

Among 66 bytes fields with explicit widths, the [32 substitutions](scalar-sizes-v8.csv) all need an anchor. Of the rest, 32 carry delegation or selection and 2 carry C alone with width. For N3iwfIpv4v6Address.ipv4_address, S rewrites `at: 1 bits: 32` as `at: 1 size: 4`. It saves 31 field characters and 3 source bytes over U. The descriptor grows by 27 bytes. FiveGsmCapability.spare_octets starts at 4 with an 80-bit span under a parent allowing 1 to 13 octets. Treating that capacity as a required 10-octet value would erase short forms. Keep U.

[118 empty roles](scalar-roles-v8.csv) cost 15 characters each. Of 579 native optional fields, 478 are O, 99 are C and 2 are M. Guessing O misclassifies 101. Of 489 target bindings, 179 are C, 285 are O and 25 are F. Guessing C misclassifies 310. Ordinary message presence also occurs for RemoteUeContext fields 5 and 6 without the optional label.

* Under the [U admission rule](../../design/schema/compilation-design.md#ld-scalar), recover O for 72 FiveGmmCapability, 20 FiveGsNetworkFeatureSupport and 16 UeSecurityCapability slots. For example, `optional bool eea7 = 17;` keeps explicit false distinct from absence.
* Recover C in Non3gppDelayBudgetEntry for 1 field, in ReceivedMbsInformation for 3 and in EcsAddress for 6. The ECS result includes the disputed indicator relation. Restore explicit roles and rerun admission when revising that relation. Reproducing v8 does not resolve the protocol issue.

The following complete owners use the imports, sibling types and registry of the compiled module. The AMF set identifier crosses an octet boundary. The last packet-filter field receives its guard through `R-NON-3GPP-DELAY-BUDGET-PACKET-FILTERS`. The preceding count and element declarations retain their links.

```protobuf
message FiveGsGutiIdentity {
  option (NAS.PACK) = LOW;
  uint32 mcc_digit_1 = 1 [(BITS) = 4];
  uint32 mcc_digit_2 = 2 [(BITS) = 4];
  uint32 mcc_digit_3 = 3 [(BITS) = 4];
  uint32 mnc_digit_3 = 4 [(BITS) = 4];
  uint32 mnc_digit_1 = 5 [(BITS) = 4];
  uint32 mnc_digit_2 = 6 [(BITS) = 4];
  uint32 amf_region_id = 7 [(BITS) = 8];
  uint32 amf_set_id = 8 [(WIRE) = { at: 5 bits: 10 }];
  uint32 amf_pointer = 9 [(WIRE) = { at: 6 msb: 6 bits: 6 }];
  uint32 five_g_tmsi = 10 [(WIRE) = { at: 7 bits: 32 }];
  reserved 11 to 30;
}

message Non3gppDelayBudgetEntry {
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 3
      bit_msb: 8
      bit_width: 6
      value: 0
      spec_ref: "TS 24.501 figure 9.11.4.37.2"
      notes: "bits 8..3 of the flag octet are spare and coded as zero"
    }
  };
  uint32 non_3gpp_delay_budget_value = 1 [(WIRE) = { at: 1 bits: 16 }];
  bool packet_filter_present = 2 [(WIRE) = { at: 3 msb: 1 }];
  bool qfi_present = 3 [(WIRE) = { at: 3 msb: 2 }];
  optional uint32 number_of_qfis = 4 [(NAS.C) = { bits: 8 count: "R-COUNT-DELAY-BUDGET-QFIS" }];
  repeated QosFlowIdentifierValue qfis = 5 [(NAS.F) = { layout: "R-NON-3GPP-DELAY-BUDGET-QFI-ELEMENT" counted_by: "number_of_qfis" }];
  optional PacketFilterList packet_filters = 6;
}
```

<a id="scalar-tests"></a>
#### Reproduction and limits

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52560270367) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52560270367/artifacts/18159299673) · [Workflow](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/.github/workflows/nas-defaults.yml) · [WIRE / BITS](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/nas_scalar.proto) · [R / P / U / S](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/scalars.py) · [SIZE / O / C](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/size_probe.py) · [Masks](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/scalar_vectors.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/navigate.py)

The workflow compiles four isolated trees with protoc 3.21.12. Compare generated Python identities for 461 classes, 1,930 field probes and 501 top-level stub class ASTs. Compare normalized metadata and IE sites with R. All match. The 28 raw MSB differences after reconstruction are inherited from P. A missing high bit at an anchor defaults to 8. Raw options, comments and serialized descriptors are outside the equality claim. The compiled rule file matches byte for byte.

Pyright 1.1.405 resolves 461 classes and 1,929 direct fields per P, U and S tree. `FiveGsRegistrationType.for` needs a helper because of the Python keyword. Buf 1.76.0 resolves 344 public option uses, 791 public properties, 1,184 NAS extensions, 2,625 NAS properties, 427 IE references, 310 other message references, 436 forms and 55 PACK values in each of U and S. These are definition requests to language servers. GUI behavior and direct Python-to-proto navigation remain untested.

* In an isolated SIZE fixture, accept 4 octets, 4 elements, 9 bits stored in 2 bytes and 0 octets with explicit units. Reject integer SIZE, octets on a list and a missing unit in the semantic check. PB accepts a short token. The constraint requires a separate check. Also reject 8 role and 6 width or unit mutations.
* In U, round-trip 324 Boolean presence states and 20 message states through PB. Check 80 abstract guard cells and reject 40 lost-evidence mutations. Independently read the target predicates from each compiled registry. Enumerate PRESENT and the full numeric operand widths including reserved codes. The 10 guards yield 908 assignments with 126 true. Both directions and both presence values give 3,632 matching local decisions. Dropping the relation admits 1,816 extra cells. These include potentially unreachable combinations. They do not count legal packets.

For each of U and S, reproduce P's bit inventory. Repeat [the mask experiment](#bit-tests) for 474,880 extractions and 14,968 writes. The 372,805 local budget cuts and 235,380 envelope cuts agree on the observed outcomes. Reversing priority changes 18,392 local outcomes. Double charging changes 2,500 targeted outcomes. These checks share an observer. They cover local consumption, first failure and publication within the model. Full engine equivalence, malformed-message composition, runtime refinement and [SC-P1–P6](../../verification/formal/formal-verification.md#scalar-proof) remain open.

<a id="rel-nas"></a>
### 4.1.43 Rule targets, object sets and residual F · PROPOSED / finite tests

Fix ca-schemas `73b5a7c`, Schema 2.4.0 and Registry v8 with 833 unchanged rules. Starting from [U](#scalar-nas), transform exactly the [456 F positions](rel-fields-v8.csv). [V](../../design/schema/language-design.md#rel-author) keeps the other 1,474 declarations unchanged. Compile all 461 owners, 1,930 fields and 427 IE uses. The migration CSV supplies candidate text. The resolver uses compiled descriptors and the registry to reconstruct facts.

#### Association audit

The [383 occurrences](rel-links-v8.csv) count layout, delegate, length, width, count, counted_by, tail and check separately. There are 338 on F and 45 on M/C/O. Keep the latter explicit for this experiment. The F projection recovers 209 rule IDs and 22 sibling names. It preserves 107 explicit links. Condition references remain governed by the previous reverse index.

| Property on F | U | Derived | Explicit in V | Evidence |
|---|---:|---:|---:|---|
| layout | 93 | 92 | 1 | Unique element layout for a repeated message |
| length | 75 | 75 | 0 | Length target |
| width | 1 | 1 | 0 | Link inside the derivation |
| count | 23 | 23 | 0 | Count target |
| tail | 17 | 17 | 0 | Placement segment membership |
| check | 1 | 1 | 0 | Consistency member |
| counted_by | 22 | 22 | 0 | Same-owner primary list |
| delegate | 106 | 0 | 106 | No inverse field key in the delegation payload |

All 205 layout definitions have distinct element type keys. Singular use is insufficient evidence. ReceivedMbsInformation.tmgi names a layout. MulticastMbsSessionInformation.tmgi uses the same type under CHOICE without this link. Retain the singular exception. Of 68 delegated bytes fields on F without fixed width, 57 default to DELEGATED and 11 retain WIRE. This is a versioned source convention. The rule identifier alone cannot establish it. Keep the explicit wire source of Non3gppDevice.length_of_non_3gpp_device_identifier despite the derivation.

The [110 extent rows](rel-extents-v8.csv) include 82 lengths. Of these, 68 measure following octets by default and 14 measure a named value. Preserve the operation-dependent constant and all 3 width links. Of 28 count rules, 22 have a primary sibling alias. Another 5 same-owner primary lists lack the alias. Set `local_counter: false` there. The remaining QoS Rule crosses into PacketFilterList. It can count PacketFilterIdentifiers instead or use zero. A sibling inferred by proximity loses these alternatives.

#### CHOICE and residual syntax

The [35 real groups](rel-choices-v8.csv) contain 154 arms. The 25 conditional groups with 77 arms retain their explicit presence declarations. The other 10 groups with 77 arms use SELECT. Of 57 explicit codes, 52 take CASE and 5 keep code in F with other facts. N3qaiParameter obtains 15 keys from singleton IN guards. Keep 5 fallback member tags across the groups. Never treat every uncoded arm as a fallback. The [per-group domain](rel-domains-v8.csv) distinguishes a missing map entry from a fallback. Receiver policy is separate.

| Metric | U | V |
|---|---:|---:|
| NAS.F | 456 | 230 |
| WIRE | 306 | 408 |
| NAS.CASE | 0 | 52 |
| Bare fields | 515 | 587 |
| Annotated fields | 1,415 | 1,343 |
| Field characters | 150,607 | 131,781 |
| PACK and SELECT characters | 1,324 | 2,674 |
| Comparable total | 151,931 | 134,455 |
| Top-level proto bytes | 1,783,477 | 1,766,505 |
| Descriptor bytes with imports | 1,016,038 | 1,007,377 |
| Field length P95 | 150 | 123 |
| Fields over 120 characters | 268 | 115 |

Count single-line declarations without indentation, comments or line endings. Include 55 PACK declarations and charge all 10 new SELECT statements. Unchanged prefixes and the option library enter only the source byte metric. Across 192 owners, 335 fields shorten and 121 of the F positions stay unchanged. No field grows. Net savings are 18,826 − 1,350 = 17,476 characters. This is 11.50% overall. Against the original 52,101 F characters, the reduction is 33.54%. CHOICE accounts for 6,154 net characters. Using an F code aggregate instead of CASE would add 364 characters by text substitution.

Classify the remaining 230 F positions by first matching purpose in this order. Delegation accounts for 106, singular layout 1, multiplicity 37, suppressed alias 5, order 2, combined code 4, decode-only 1, enclosing width 1 and remaining source 73. The F reduction includes 102 moves to WIRE and 52 to CASE. Only 72 field annotations disappear. The vocabulary gains a group option, a field option and a local counter override. Keep U for modules without a reliable inventory.

<a id="rel-tests"></a>
#### Reproduction and evidence boundary

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52565647718) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52565647718/artifacts/18163346924) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/.github/workflows/nas-defaults.yml) · [SELECT / CASE](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/select.inc) · [R / P / U / V](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relations.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relation_lsp.py) · [QoS / CHOICE / COUNT](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relation_vectors.py)

* Run protoc 3.21.12, Python 3.12.3 and protobuf 4.21.12 on four isolated trees. Match 461 class identities, 1,930 field probes, 501 stub class ASTs, normalized metadata and IE sites against R. The shape test removes field and message options plus exactly 10 SELECT annotations, verifying no other group option bytes remain. Keep the inherited 28 default MSB differences before normalization. The serialized rule file is unchanged.
* Pyright 1.1.405 resolves 461 classes, 1,929 direct fields and 1 helper for the keyword `for` in U and V. Buf 1.76.0 resolves 1,020 NAS extensions, 1,771 NAS field properties, 27 group properties at the Selection definition, 446 public options, 1,168 public properties, 427 IE types, 310 other message references, 436 forms and 55 PACK values in V. String contents and implicit rule edges have no demonstrated native definition jump. Use the link ledger to follow them. No GUI test.

* Compare direct row scan with indexed lookup over 66,834 codes including reserved values. Match 72 known rows, 66,503 fallback projections and 259 unmapped cases. Compare 278,072 key/member compatibility pairs for Encode. Substituting PB tags changes 111 decisions. Reject 10 duplicate-key controls. These numbers count structural cases, including unreachable ones.
* Compare explicit and indexed extent targets over 128 default or operation paths and 36 width cases. Check 1,719 local scenarios per direction and 34,380 budget cuts. The same event observer charges one work unit per action and a synthetic staging unit for nonempty lengths. Parent capacity is in measured units. This is a bounded diagnostic model. The 220 missing or duplicate target controls exercise inventory comparison and index uniqueness.

* Independently construct QoS Flow Parameter bytes and Encode inputs for all 256 identifiers. Compare 1,039 decodes and 1,039 encodes, including opaque unknowns. Check 66,151 truncated prefixes, 292 short child windows, 1,039 supplied-length conflicts and 747 overflow attempts. A following sentinel must remain outside the consumed value. This slice excludes operation legality, direction policy and receiver disposal.
* Repeat [mask and frame checks](#bit-tests) with 474,880 extractions, 14,968 writes, 372,805 local cuts and 235,380 envelope cuts per candidate. All tested observations match. This leaves full execution, malformed composition and independent resource refinement open under [RL-P1–P6](../../verification/formal/formal-verification.md#rel-proof).

<a id="field-nas"></a>
### 4.1.44 W · Cost and evidence for removing NAS.F · PROPOSED / finite tests

Pin [NAS 2.4.0](../../../examples/README.md) at ca-schemas `73b5a7c`, Registry v8. R denotes the original snapshot. [V](#rel-nas) is the previous candidate. [W](../../design/schema/language-design.md#field-author) removes the extension definition and every reference. Rewrite only [230 fields](field-options-v8.csv) in 177 owners. Leave the other 1,700 field declarations intact. Retain all 833 rules in each version. The matrix assigns each use to one primary category. Several properties can coexist.

| Category | Fields | Now bare | Field characters saved |
|---|---:|---:|---:|
| Domain | 106 | 0 | 1,141 |
| Ordinary source | 73 | 58 | 1,871 |
| Active list | 33 | 0 | 726 |
| Header | 4 | 4 | 144 |
| Alias off | 5 | 0 | 35 |
| Composite arm | 4 | 0 | -16 |
| Order | 2 | 0 | 14 |
| Singular layout | 1 | 0 | 7 |
| Decode only | 1 | 0 | 7 |
| Outer width | 1 | 0 | -7 |
| Total | 230 | 62 | 3,922 |

#### Declaration cost

* Of 230 declarations, 213 shrink and 17 grow. 62 lose all field options. 168 retain 222 option occurrences including 98 BIND, 56 WIRE, 33 MIN_ITEMS, 20 SOURCE and 15 others. Bare fields increase from 587 to 649. Annotated fields fall from 1,343 to 1,281. Remove one extension definition and introduce eight field and three message extensions. The net increase is ten extension kinds.
* Using V's single-line convention, field characters fall from 131,781 to 127,859. PACK and SELECT cost 2,674. Four new owner declarations cost 198. The comparable total falls from 134,455 to 130,731, saving 3,724 (2.77%). Savings against U at 151,931 are 13.95%. P95 remains 123. Fields over 120 characters fall from 115 to 112.
* Top-level proto bytes including option libraries fall from 1,766,505 to 1,763,357. Descriptor bytes with imports fall from 1,007,377 to 1,007,131. File size savings are small. Review W for clarity of independent properties. Keep extension numbers provisional and the snapshot unchanged.

#### Delegation and value origin

[All 123 references](delegated-structure-inventory.md) cover 115 rules. Keep the other 17 uses inside M/C/O as in V. The 106 F references cover 100 rules. Of these uses, 59 are length-delimited, 41 fixed, four unique remainders and two incomplete. Preserve INCOMPLETE for SOR shape descriptions and unknown packet filter components. Neither may silently consume a successor. Static BIND cannot replace open-type dispatch. ABBA retains one LV and two TLV uses of the same domain.

* Two DEFAULT_BIND declarations cover eight fields. Compared with appending BIND at each site, 356 characters fall to 122, saving 234. Each RegistrationWaitRange timer occupies one octet. Six PlmnIdentity nibbles share three octets. The NrCgi cell ID uses 36 bits with a spare final nibble in a five-octet carrier. Three of 41 fixed sites lack local bit widths. Seven of the other 38 cannot substitute rule octets for field width directly.
* The 93 bytes fields have 77 DELEGATED and 16 WIRE sources. The 13 integers have 12 WIRE and 1 DELEGATED. Carrier defaults need 17 overrides. Setting every source to DELEGATED would change 28. Three further SOURCE options preserve two IPv6 prefix arms and the six-bit identifier length in Non3gppDevice. Keep its length derivation.
* Of 73 ordinary origin sites, 58 need only the default, 14 keep bounds and one retains explicit source and bit layout. The bounds cover 13 bytes fields and 1 integer. Preserve their original limits and unit obligations. A universal octet interpretation is unsafe. Preserve missing origin on two ordinary RemoteUeContext children. Fixed-width members remain unaffected.
* The [first failed run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52636903655) exposed five fixed-width bytes with implicit WIRE origin. These are Tmgi.mbms_service_id, RemoteUeId64BitString.pruk_id_64bit and the key_domain_id, msk_id and msk members of MbsSecurityKeysSet. After correction, deleting each of 20 explicit SOURCE options individually produced an observable difference.

#### Repetition and use-site exceptions

Of 94 repeated fields, 34 carry the required-list flag. This trial covers 33. The remaining field is conditional ExtendedCagInformationListEntry.additional_info_items. Ten of 28 COUNT rules have minimum one. Only eight match required lists in this trial. UrspRuleEnforcementReport.connection_capability_identifiers and RemoteUeContextList.remote_ue_contexts retain optional repetition. Conversely, 25 of 33 lack that positive minimum evidence. Inferring the flag from the counter minimum would introduce 27 differences across these groups. Each active list must still meet applicable count bounds.

The 94 sites use 88 element types. The 33 required lists in scope use 30 element types. Moving repetition to each element type would remove only three declarations and affect future uses. Prefer the occurrence or a named list type.

Keep five suppressed sibling aliases, two order overrides, one singular layout, one decode-only store and one outer width. Preserve UNSET for all four PduSessionModificationRequest header members together. Retain V choices. The five composite arms include FQDN counted under delegation. CASE coexists with width or origin.

<a id="field-tests"></a>
#### Reproduction and evidence limits

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52637980546) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52637980546/artifacts/18194970035) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/.github/workflows/nas-defaults.yml) · [Options](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/orthogonal.inc) · [W](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/orthogonal.py) · [Vectors](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/field_vectors.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/relation_lsp.py) · [Projection](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/project.py) · [Replay](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/replay.go)

1. Compile in isolation with protoc 3.21.12, Python 3.12.3 and protobuf 4.21.12. All 461 message classes, 1,930 field probes, 501 stub class ASTs, 427 IE occurrences and normalized field metadata agree. W and V also agree on raw operational projections. Comparison with R excludes documentation origins and retains the existing 28 default-MSB normalizations. Descriptor files differ in bytes.
2. Pyright 1.1.405 resolved 461 classes, 1,929 direct members and one helper for `for`. Buf 1.76.0 resolved 960 NAS extensions, 1,388 properties, 27 selection properties, 502 public options, 1,286 public properties, 427 IE types, 310 other types, 436 frames and 55 PACK values. These are language-server definition requests. GUI behavior and navigation inside rule strings remain untested.
3. Check 152 extractions, 608 writes and 1,488 short prefixes on delegated bits. Independent fixtures cover PLMN `130062`, timer range `0103` and cell ID `1234567890`. Under the active nonempty assumption, test 1,155 list capacity cases per direction. Rerun 66,834 selector codes, 278,072 reverse compatibility checks, 82 length and 28 count associations, and 1,039 QoS parameter wire cases per direction. Local budget models retain [V's limitations](#rel-tests).
4. Compare R with a descriptor whose v8 field options are populated from W's own normalized output using the [Go reference engine](https://github.com/odango-chan/nas-codec/tree/3cadb1057beb3359c482086eae0d3fa986ab2e21). Supply [408 plain_hex inputs](https://github.com/odango-chan/skill-studio-next/blob/1b57bae367fff9d3caeb6e319bd444233f681e9e/testdata/nas-codec/samples.csv) with empty options. Compare decoded message type and deterministic PB value. Load the same structured input into each descriptor and compare encoded bytes. Compare error code, offset, rule ID and kind, field, context key and message type. No differential mismatch occurred.
5. Both runs produced 361 successful decodes and 47 rejections. Same-input Encode succeeded 342 times and rejected 19. Exactly 339 reproduced the input bytes. Three identical outputs across variants differed from the original. Counting data rows from one, row 303 NotificationResponse changed from 4 to 3 octets, row 405 ServiceRequest went from 29 to 29 and row 407 UlNasTransport from 40 to 40. Totals agree with the [archived classification](https://github.com/odango-chan/skill-studio-next/blob/1b57bae367fff9d3caeb6e319bd444233f681e9e/testdata/nas-codec/replay/858133E342/new/summary.json).
6. No differences across 8,442 proper prefixes and 598 appended inputs from 299 unique inputs. Both rejected 58 empty and 670 single-field default constructions. These constructions may collapse to identical PB values.
7. Successful decodes span 55 messages. Recursive PB traversal observed 589 distinct populated field declarations. These include 44 rewritten sites (31 domains, nine origins and four headers). The other 186 include all 33 required lists. Implicit zero can disappear from traversal. CSV unobserved does not imply unreachable. External domains, full list semantics, malformed combinations, resource traces and production Rust remain open under [FD-P1–P6](../../verification/formal/formal-verification.md#field-proof).

<a id="keys-nas"></a>
### 4.1.45 Consolidating W extensions · PROPOSED / finite tests

Pin [ca-schemas 73b5a7c](../../../examples/README.md), Schema 2.4.0 and Registry v8. R is the original snapshot. [W](#field-nas) removed 1 F extension from V and introduced 8 field and 3 message extensions for a net increase of 10. Audit all 11 additions. Compile all 461 message types and 1,930 fields per variant. Keep all 833 rules and application field tags.

#### Alternatives and cost

* X groups owner defaults and retains string IDs. BIND also accepts a singular layout. Use common SIZE, WIRE properties and adjacent counter order.
* Y generates 101 typed rule keys on top of X. Keep SOURCE independent.
* Z combines Y's key and origin into a Binding. 17 sites can share a declaration. Another 3 specify only origin. Key-only sites gain a property path.
* [K](../../design/schema/language-design.md#keys-author) extends Y to the 17 delegations and 1 conditional list layout in M/C/O. Preserve presence and trailer rules. Use 117 symbols covering 115 delegations and 2 layouts.

| Variant | Extensions | Field option uses | Bare fields | Comparable characters | Top-level proto bytes | Descriptor bytes with imports |
|---|---:|---:|---:|---:|---:|---:|
| W | 20 | 1,335 | 649 | 130,731 | 1,763,357 | 1,007,131 |
| X | 13 | 1,332 | 651 | 130,537 | 1,763,171 | 1,007,146 |
| Y | 13 | 1,332 | 651 | 129,585 | 1,765,805 | 1,007,060 |
| Z | 12 | 1,315 | 651 | 129,945 | 1,766,209 | 1,007,266 |
| K | 13 | 1,333 | 651 | 129,357 | 1,766,120 | 1,007,004 |

Count extensions in the experimental common and NAS option libraries only. A field can use multiple extensions. Comparable characters include fields, PACK, SELECT and 4 owner declarations as in W. Complete source bytes include generated enums. K costs 126,497 + 2,674 + 186 = 129,357. Against W this saves 1,374 characters (1.05%). Extension definitions fall by 7 (35%). Field option uses fall by just 2. Including generated code, top-level proto files grow by 2,763 bytes and descriptors shrink by 127 bytes. Field P95 falls from 123 to 121. Fields over 120 characters fall from 112 to 106.

Review K first. It has the shortest application declarations and navigable enum members for all explicit delegation references. Prefer X if minimizing complete source size. Z has the fewest extensions but costs 360 more declaration characters than Y. Separate origin is easier to express without a key. Extension count alone cannot establish semantic simplicity.

The [comparison](binding-options-v8.csv) covers W's original 230 sites, 18 sites in presence options, 2 inherited members of RemoteUeContext and 4 message defaults. K rewrites 159 fields across 137 owners. 153 fields shrink, 6 grow and 1,771 stay unchanged. Registry line numbers refer to the [pinned registry](../../../examples/NAS/schema/nas_rules.proto). Check each site by original ID.

#### What can be omitted

1. W uses 3 extensions in 4 message declarations. Independent DEFAULTS properties preserve explicit UNSET and ABSENT. Owner declarations shrink from 198 to 186 characters.
2. K has 119 symbol references across 99 standalone bindings, 18 inside presence options and 2 owner defaults. Expansion yields 123 delegations and 2 explicit layouts. Among 48 FIELD child layout steps, ReceivedMbsInformation.tmgi needs the explicit singular layout. Copying every parent step would add 47 singular associations. Child type alone cannot require an explicit field link.
3. The 123 domain sites reference 115 IDs. Only 4 IDs occur repeatedly and their sources agree across those occurrences in this snapshot. This does not establish a functional dependency of origin on rule. Of 20 standalone SOURCE options, 17 override carrier defaults. The 2 IPv6 prefixes and the Non3gppDevice identifier length lack delegation keys. Removing each of the 20 individually changes effective origin.
4. Across 94 repeated fields, express 33 MIN_ITEMS and 1 conditional REQUIRED_LIST as `(SIZE).min = 1`. Keep the [count versus repetition counterexamples](#field-nas). Leave 13 bytes bounds with unresolved unit obligations outside SIZE. Enforce size and COUNT separately.
5. Of 28 counter pairs, 27 share an owner and 26 are adjacent declarations. Only 2 preceding conditional counters specify order. Recover IPv6 and dual-stack port list orders as 5 + 1 and 10 + 1 respectively. The 5 suppressed aliases are also adjacent but lack this order evidence. Removing any suppression restores a sibling alias. Retain 1 decode-only list and 1 Boolean with a 4-bit outer span and 1-bit member.

#### Number stability

[Initial subset sorting](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641632516) passed within each module. Across sets, 98 of 101 shared keys changed number. D_ABBA moved from 26 to 32. Assign experimental numbers from the [complete catalogue](../../design/schema/compilation-design.md#keys-load) of 115 domains and 205 layouts. All 101 shared keys now agree. D_ABBA is 32 in both sets. A new version still requires migration. Never use the number as a protocol code.

<a id="keys-tests"></a>
#### Reproduction and evidence limits

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641929959) · [proto / pyi / CSV / keymap](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641929959/artifacts/18196106920) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/.github/workflows/nas-defaults.yml) · [X/Y/Z/K](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/bindings.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/relation_lsp.py) · [Projection](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/project.py) · [Replay](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/replay.go)

* Compile X/Y/Z/K separately with protoc 3.21.12, Python 3.12.3 and protobuf 4.21.12. Application classes, field API, shape, raw operational projections and 427 IE sites agree with W. Normalized metadata and 501 application stub class ASTs agree with R. Use W's provenance exclusions and default MSB rules. The option library ABI changes.
* Pyright 1.1.405 resolved 461 classes, 1,929 fields and 1 helper for `for` in each variant. Buf 1.76.0 resolved 101 rule key uses each in Y and Z and 119 in K. Check definition file, line and symbol. K also resolved 918 NAS extensions, 1,387 properties, 542 public options, 1,327 public properties, 4 defaults, 27 selection properties, 427 IE types, 310 other types, 436 frames and 55 PACK values. Navigation ends at generated enum members. Use the ledger for registry bodies. GUI behavior remains untested.
* Inject wrong numbers for 101, 101 and 117 keys in Y, Z and K respectively. All were rejected. K controls include 6 broken count links, 3 broken layout links, collisions, invalid keys, kind and SIZE errors. Check 1,190 local capacity cases over 34 lists. Of 400 finite interval pairs, 290 intersect and 110 are disjoint. Rerun 66,834 selector checks, 278,072 reverse compatibility checks, 1,719 extent scenarios per direction, 34,380 budget cuts and 1,039 QoS parameter wire cases per direction for K.
* Following the [W Go reference method](#field-tests), project each candidate independently to v8 input. Compare each against R on 408 samples and identical structured Encode inputs. Messages, outputs and compared error properties match. Each has 47 Decode rejections, 19 Encode rejections, 339 byte-identical reproductions and 3 re-encodings that differ from input. No differential mismatch on 8,442 proper prefixes, 598 appended inputs, 58 empty constructions and 670 single-field constructions.
* Successful decodes populate 589 distinct fields including 29/159 K rewrites. The remaining 130 were unobserved. All 34 SIZE lists were unobserved in successful samples. Implicit zeros can be invisible. Neither unreachability nor full semantic equivalence follows. The 2 incomplete delegated boundaries remain restricted. See [BK-P1–P6](../../verification/formal/formal-verification.md#keys-proof).

<a id="rg-nas"></a>
### 4.1.46 G · Registry authority and list audit · PROPOSED / finite tests

Fix [K](#keys-nas) at Schema 2.4.0, Registry v8, 58 messages, 177 IE types and 226 helpers. Which links follow from existing payloads? After supplying irreducible targets, can application fields omit duplicate rule keys?

#### Declaration authority

The [ledger](registry-targets-v8.csv) connects [source rows](../../../examples/NAS/schema/nas_rules.proto), kinds, readiness, generated keys, numbers, extra targets, layout types, publication roles, field references and ordered outgoing edges. `@` marks a role. Vertical bars separate items. The legacy nested alternate IEI reference also uses the name condition. Count by target kind. E means executable, S semantic only, D delegated and I incomplete.

| Kind | Rows | Field references | Outgoing occurrences | Status |
|---|---:|---:|---:|---|
| CONDITIONAL | 380 | 489 | 0 | 122 E + 258 S |
| ELEMENT_LAYOUT | 205 | 94 | 297 | 203 E + 1 D + 1 I |
| DELEGATED_STRUCTURE | 115 | 123 | 0 | 113 D + 2 I |
| LENGTH_DERIVATION | 82 | 82 | 3 | 82 E |
| COUNT | 28 | 28 | 0 | 28 E |
| PLACEMENT | 10 | 27 | 0 | 10 E |
| ALTERNATE_IEI | 8 | 8 | 0 | 8 E |
| LENGTH_WIDTH | 3 | 3 | 0 | 3 E |
| CONSISTENCY | 2 | 4 | 0 | 2 E |
| Total | 833 | 858 | 300 | 458 E + 258 S + 114 D + 3 I |

* The [associated table](../../design/schema/type-system.md#rg-types) generates all 833 nonzero symbols and version-local numbers. Preserve the 117 numbers used by K. The 300 foreign key occurrences span 291 distinct ordered pairs. They reference 128 layouts, 79 lengths, 26 counts, 64 conditions and 3 widths. Keep step order and selections in the bodies. Evidence does not justify removing all internal foreign keys.
* The 205 layouts have unique types. Only WIRE is published by 109 rows, only IE by 40, both by 1 and neither by 55. Reconstructing 151 legacy IDs takes 150 publication markers. SorTransparentContainer publishes both. Type matching alone would incorrectly publish PlmnIdentity.
* Fields reach 716 rows and type publication adds 103. These 819 roots reach the other 14 in one step. Each single-row removal has a missing reference witness. This establishes structural reachability. Execution remains gated by readiness.
* Reverse joins recover 27 strings on 24 M/C/O fields comprising 10 trailers, 7 lengths, 5 counts, 3 consistency checks and 2 widths. They also recover 1 conditional repeated layout. Removing 119 explicit keys moves 118 targets into rows. The 115 individual delegation targets and 2 owner defaults expand to 123 delegations. Keep a separate singular layout target for `ReceivedMbsInformation.tmgi`. The 48 singular parent steps cannot all be published back to fields.
* Substituting `D_TMGI` at `Abba#1` passes carrier and kind checks. The independent legacy projection detects the wrong binding. Names, summaries and byte types cannot recover external domains. Retain 20 origin overrides, 5 counter alias exceptions and 34 SIZE markers.

#### Savings and cost

| Comparable measure | K | G |
|---|---:|---:|
| Fields in scope | 1,930 | 1,930 |
| Field option uses | 1,333 | 1,234 |
| Bare fields | 651 | 709 |
| Field length P95 / over 120 characters | 121 / 106 | 118 / 86 |
| Field, PACK, SELECT and owner characters | 129,357 | 123,653 |
| Old type reference lines / new target and publication characters | 8,552 | 6,926 |
| Sum of preceding two rows | 137,909 | 130,579 |
| Generated top-level proto bytes | 1,766,120 | 1,857,734 |
| Descriptor bytes with imports | 1,007,004 | 1,049,234 |

Rewrite 139 fields. The application side saves 5,704 characters. With LF, charge 4,303 target characters and 2,623 publication characters and remove the old type lines. Selected declarations save 7,330 characters (5.32%). The denominator excludes unchanged Registry bodies. Complete generated files grow by 91,614 bytes and descriptors by 42,230 bytes. The trial adds 1 generated file option ROW. K option definitions remain for the adapter. Review [G as the single source](../../design/schema/language-design.md#rg-author) and keep the complete navigation table in tooling. A trimmed runtime package remains unmeasured.

<a id="rg-size"></a>
#### Clause audit of 34 lists

Use [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf). Links below point to corresponding clauses of this edition. Check each [field and layout](list-size-v8.csv). Gates assume a reached parent. IE means that IE is present. Local cardinalities remain subject to parent boundaries, item widths and business constraints. `*` omits an upper bound here. `?` leaves the lower bound open. Evidence supports active nonemptiness in 28 cases comprising 15 text, 3 count mappings and 10 figure or length inferences. There are 2 zero counterexamples and 4 open cases. A receive retention limit alone cannot justify message rejection.

| No. | Field | Clause | Gate | Items | Evidence and treatment |
|---:|---|---|---|---|---|
| 1 | `OperatorDefinedAccessCategoryCriteria.components` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `criteria` | `1..*` | text · The outer list allows 0 definitions. Selected criteria require a component. |
| 2 | `OperatorDefinedDnnCriteria.dnn_pairs` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `DNN` | `1..255` | text · One octet counts DNN length/value pairs. |
| 3 | `OperatorDefinedOsAppCriteria.app_ids` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `OS_APP` | `1..255` | text · One octet counts app entries. Measure embedded octets separately. |
| 4 | `OperatorDefinedSnssaiCriteria.snssai_pairs` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `S_NSSAI` | `1..255` | text · Count S-NSSAI length/value pairs. |
| 5 | `PayloadContainerEventNotification.indicators` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `event` | `1..255` | text · Event notification requires an indicator. Handle extensions separately. |
| 6 | `PayloadContainerMultiplePayloads.entries` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `multiple` | `1..255` | figure · Figure .2 starts at entry 1. Match the total. Review single-entry transmission separately. |
| 7 | `PduSessionReactivationResultErrorCause.entries` | [9.11.3.43](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.43) | `IE` | `1..256` | figure · Minimum 5 includes header 3. Each pair uses 2 octets. Capacity follows from 515. |
| 8 | `RejectedNssai.rejected_snssais` | [9.11.3.46](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.46) | `IE` | `1..*` | text · At least 1 rejection. UE keeps the first 8 and ignores the rest. |
| 9 | `ServiceAreaList.partial_lists` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `IE` | `1..*` | text · At least one partial list. The aggregate limit is 16 TAIs. UE retains the first 16. |
| 10 | `ServiceAreaListPlmnTacs.tacs` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `type=00` | `1..16` | count · Nonconsecutive TACs. Wire 0 means 1. Receive 16..31 as 16. |
| 11 | `ServiceAreaListDifferentPlmnTais.tais` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `type=10` | `1..16` | count · Same mapping for TAIs across PLMNs. Branch 11 ignores the count. |
| 12 | `SorCmci.rules` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `AP+SI` | `0..*` | zero · Figure .7 distinguishes absence from length 0. Preserve zero rules under C.4.1. |
| 13 | `SorSnpnList.snpn_identities` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSI+CLSI` | `?..*` | open · Starred first item in figure .10. Each takes 9 octets. Nonempty presence remains open. |
| 14 | `SorGinList.gins` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSI+CLGI` | `?..*` | open · GIN stride is 9 in figure .12. The flag cannot establish a lower bound. |
| 15 | `SorSnpnInfoList.snpn_infos` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSLI+CLSLSI` | `?..*` | open · The first item in figure .10A is starred. Figure .10B has its own length. |
| 16 | `SorGinInfoList.gin_infos` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSLI+CLGLSI` | `?..*` | open · The first item in figure .12A is starred. Figure .12B has its own length. |
| 17 | `SorTacList.tacs` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TA+TAC` | `1..255` | text · Figure .11F and table .5 require TACs for selected tracking area data. Apply note 2 on missing indication. |
| 18 | `ExtendedRejectedNssai.partial_lists` | [9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) | `IE` | `1..*` | text · At least one partial list. UE keeps the first 8 rejected slices. |
| 19 | `ExtendedRejectedNssaiPartialList.rejected_snssais` | [9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) | `partial` | `1..8` | count · Add 1 to codes 0..7. Receive 8..15 as 8. |
| 20 | `NssrgInformation.nssrg_values_for_snssai` | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | `IE` | `1..*` | figure · Figure .1 and minimum 7 support a first entry. Check configured set completeness separately. |
| 21 | `NssrgValuesForSnssai.nssrg_values` | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | `per_slice` | `1..16` | text · Each slice requires a value. UE retains only the first 16. |
| 22 | `ExtendedCagInformationListEntry.additional_info_items` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `LCI+CAILI` | `1..*` | figure · Figure .3 requires a first item. The outer IE can clear. Ignore the affected entry on SVII. |
| 23 | `ExtendedCagTimeValidityInformation.time_periods` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `TVII` | `1..255` | figure · Figure .5 requires a first period plus 1 count octet. Figure .4 shows a different endpoint. |
| 24 | `NsagInformation.nsag_entries` | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | `IE` | `1..32` | figure · First NSAG and minimum 9 octets. At most 32 entries. |
| 25 | `NsagSnssaiList.snssais` | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | `NSAG` | `1..*` | text · At least one configured slice per group. TAI list is optional. |
| 26 | `SnpnList.snpn_identities` | [9.11.3.92](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.92) | `IE` | `1..15` | figure · Subtract 2 from 11..137 total octets and divide by 9. |
| 27 | `AlternativeNssai.entries` | [9.11.3.97](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.97) | `RA_or_CUC` | `0..8` | zero · Clear with length 0. Updates carry 1..8 pairs. Absence is distinct. |
| 28 | `Type6IeContainer.entries` | [9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) | `IE` | `1..*` | figure · First TLV-E in figure .2 takes at least 3 octets. Container minimum is 6. |
| 29 | `SnssaiLocationValidityInformation.entries` | [9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) | `IE` | `1..16` | figure · First entry and minimum 17 octets. At most 16 slices. |
| 30 | `SnssaiLocationValidityNsAos.nr_cgis` | [9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) | `NS_AoS` | `1..300` | text · Count uses 2 octets. This release limits NR CGIs to 300. |
| 31 | `SnssaiTimeValidityInformation.entries` | [9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) | `IE` | `1..16` | text · Time validity covers 1..16 slices. |
| 32 | `SnssaiTimeValidityBlock.time_windows` | [9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) | `time_block` | `1..*` | figure · Figure .3 requires the first window. Recurrence in figure .4 is optional. |
| 33 | `OnDemandNssai.information` | [9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | `IE` | `1..16` | text · An information entry is required. Its timer is optional. |
| 34 | `PacketFilter.components` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `full_filter` | `1..*` | text · Only full filters require components. A deletion identifier list does not activate this bound. |

**12** · [TS 23.122 V19.6.0 C.4.1](https://itecspec.com/3gpp/rel-19/23.122/s/c.4.1) requires stopping the relevant timers on receiving zero rules over N1. Plain text with the store instruction also requires deleting stored rules. Allow 0 items in `SorCmci.rules`. Preserve SI and the two-octet length. Keep absence distinct from clear. Timers and storage belong to procedures.

**27** · [5.5.1.2.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.2.4) / [5.5.1.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.3.4) / [5.4.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.4.2) require length 0 Alternative NSSAI when all replaced slices become available. Apply [4.6.2.2](https://itecspec.com/3gpp/rel-19/24.501/s/4.6.2.2) on reception without mappings. Amend `C-9.11.3.97-ALTERNATIVE-NSSAI-MIN-LENGTH` and the layout description. Keep optional parent presence. Encode clear as `4C 00` and updates as 1..8 pairs. Reject incomplete pairs.

**13..16** · Indicators govern presence. All four first entries are starred. The existing length minimum 9 and required repetition cannot serve as protocol evidence for each other. Retain the legacy mapping pending review of transmission, deletion and zero lengths. Reconcile the diagram endpoints for 23 as well. The frozen snapshot stays unchanged.

<a id="rg-tests"></a>
#### Differential results and counterexamples

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52645471913) · [Artifacts](https://github.com/odango-chan/jiesheng-codec/actions/runs/52645471913/artifacts/18196867397) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/.github/workflows/nas-defaults.yml) · [Registry](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/registry.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/relation_lsp.py) · [v8](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/project.py) · [Go](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/replay.go)

1. Extract targets once from K. Generate G from stripped modules and augmented rows. Compile separately. Use [K's method](#keys-tests) to check 461 application types, 1,930 fields, 501 stub class ASTs, 427 IE sites and normalized metadata. Exclude only the 2 relocated delegation defaults from owner option comparison. The original Registry descriptor matches. Test 0, 1 and 2 elements for each of 34 lists in 102 Python round trips. No repeated field supports `HasField`.
2. Pyright resolved 461 classes, 1,929 fields and 1 keyword helper. Buf resolved 427 IE types, 310 other types and 833 generated row-to-enum definitions. Application declarations lose the previous 119 explicit key references. Direct field-to-original-row navigation and GUI behavior remain untested. The ledger supplies source lines.
3. G reruns 66,834 selector checks, 278,072 reverse checks, 1,719 extent cases per direction, 34,380 budget cuts and 1,039 wire cases per direction. Project G to v8 by the [Go reference method](#field-tests). Compare against R on 408 samples (299 unique, 55 successfully decoded message types), 8,442 prefixes, 598 appended inputs, 58 empty and 670 single-field inputs. No differential mismatch. Both show 47 decode rejections, 19 encode rejections, 339 exact reproductions and 3 re-encodings differing from input. Successful samples populate 589 distinct fields including 30 of the 139 rewrites and none of the 34 lists.
4. Append an empty suffix, `4c00`, `4c0401010102`, `4c0100` and `4c04010101` to each of `7e00420101` and `7e0054`. Both R and G reject decoding clear and encoding explicitly empty parents with `MISSING_MANDATORY`. Absence and single pairs round-trip exactly.
5. A separate experiment changes only 12 and 27 to optional repetition. Both clear cases decode, re-encode and encode from explicit parents. Bad lengths and truncation still fail. Aggregate results on 408 samples stay unchanged. This run uses the same amended descriptor on both sides. Compare outputs to the previous trial. It establishes neither domain equivalence nor an independent maximum of 8.
6. All 10 SOR probes in both trials first hit `INCOMPLETE_RULE` for `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` before reaching cardinality checks. Whole-message acceptance remains unverified. See [RG-P1–P6](../../verification/formal/formal-verification.md#rg-proof).

<a id="rp-nas"></a>
### 4.1.47 All lists and incomplete paths · PROPOSED / finite tests

Use the [G baseline](#rg-nas). Count each owner and field number once. Join original declarations, G descriptors, counts, conditions, termination and applicable clauses. Rows 1..34 retain the [previous clause review](#rg-size). Rows 35..94 cover all remaining optional repetitions. See the [94-row ledger](repeated-v8.csv).

| Local decision after activation | Required 34 | Optional 60 | Total |
|---|---:|---:|---:|
| N · Support for positive minimum | 28 | 35 | 63 |
| Z · Empty value or structural room for zero | 2 | 15 | 17 |
| B · Branch-dependent | 0 | 4 | 4 |
| D · Different send and receive actions | 0 | 1 | 1 |
| U · Open minimum | 4 | 4 | 8 |
| E · Decode evidence only | 0 | 1 | 1 |

N has 29 textual, 6 count-mapping and 28 diagram or length cases. Of 35 optional N rows, 16 owners already have positive IE length minima. Check item widths, other fields and activation before adding 35 SIZE constraints. Structural Z candidates do not imply deletion. Row 73 in D requires a positive identifier count on send. On zero, ignore the entire URSP reports IE, beyond the individual report. Row 91 requires exactly one active item.

The 80 explicit loops comprise 53 container-end, 26 counted and 1 next-marker loop. Other cases include 12 direct regions, 1 direct count and 1 evidence collection. The 28 COUNT rules cover 29 targets. QoS operations switch between full filters and identifiers. Count relations overlap loop termination. `DIRECT_END` indicates no explicit owner loop and framing by a parent region. Individual progress still requires verification.

#### Clause decisions for the other 60 rows

Use TS 24.501 V19.6.2 by default and TS 24.008 V19.5.0 for 58..59. IE means that IE is present. `*` adds no upper bound here. `?` means insufficient evidence. Intersect maxima with parent limits, field widths, occurrences and version. Figure evidence is structural inference. Rows 63..64 follow operation branches. Text requires positive counts for other operations yet requires empty lists on rule deletion and unchanged filters. Preserve the conflict for the existing branch review.

| ID | Field | Clause | Gate | Class and items | Evidence and limits |
|---:|---|---|---|---|---|
| 35 | `FiveGsTrackingAreaIdentityList.partial_tracking_area_identity_lists` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `IE` | N · `1..16` | text · At least one partial list. Aggregate limit of 16 TAIs. |
| 36 | `NonConsecutiveTacList.tacs` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `type00` | N · `1..16` | count · Nonconsecutive TACs use parent code plus 1. Receive spare codes as 16. |
| 37 | `DifferentPlmnTaiList.tai_entries` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `type10` | N · `1..16` | count · Same mapping across PLMNs. Bound by the partial list. |
| 38 | `CagInformationList.entries` | [9.11.3.18A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18a) | `IE` | Z · `0..*` | text · No subscription requires content length 0. |
| 39 | `CagInformationListEntry.cag_ids` | [9.11.3.18A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18a) | `entry` | Z · `0..*` | text · No permitted IDs leaves length 4. Split the remainder into units of 4. |
| 40 | `CipheringKeyData.ciphering_data_sets` | [9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | `IE` | N · `1..16` | text · At least one data set. |
| 41 | `LadnIndication.ladn_dnn_values` | [9.11.3.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.29) | `IE` | Z · `0..8` | text · Empty indication allowed. Apply receive rules to excess. |
| 42 | `LadnInformation.entries` | [9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | `IE` | Z · `0..8` | text · Allow empty deletion. Each update carries a DNN and area. |
| 43 | `MappedNssai.mapped_snssai_contents` | [9.11.3.31B](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.31b) | `IE` | N · `1..*` | text · At least one mapped item. |
| 44 | `Nssai.snssai_values` | [9.11.3.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.37) | `IE` | N · `1..*` | text · Requested or allowed limit 8. Retain first 16 for configured or pending. |
| 45 | `OperatorDefinedAccessCategoryDefinitions.definitions` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `IE` | Z · `0..32` | text · Outer definitions may be empty. Check nested criteria separately. |
| 46 | `PayloadContainerEntry.optional_ies` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `entry` | Z · `0..15` | count · A 4-bit optional IE count. |
| 47 | `SorPlmnAccessTechnologyList.entries` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `LI+list` | Z · `0..16` | text · Distinguish no indication from an empty list. |
| 48 | `SorTimeValidityInformation.time_periods` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TimeInd` | N · `1..255` | figure · First period unstarred in figure .11A. Count excludes itself. |
| 49 | `SorGeographicalAreaDescriptions.descriptions` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `GADI` | N · `1..255` | figure · First item in figure .11C. Shape determines span. |
| 50 | `SorTaiOfPlmnList.tais` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TAIPI` | N · `1..255` | text · At least one selected PLMN tracking area item. |
| 51 | `SorTaiOfSnpnList.tais` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TAISI` | N · `1..255` | text · At least one selected SNPN tracking area item. |
| 52 | `UeParametersUpdateListData.update_data_sets` | [9.11.3.53A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.53a) | `UPU-list` | Z · `0..*` | figure · Starred first set in figure .2. Structural candidate only. |
| 53 | `ListOfPlmnsToBeUsedInDisasterCondition.plmn_ids` | [9.11.3.83](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.83) | `IE` | Z · `0..85` | figure · Minimum 2 is header only. Group by 3 octets. |
| 54 | `ExtendedCagInformationList.entries` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `IE` | Z · `0..*` | text · Note 1 sets length to 0 without subscription. |
| 55 | `ExtendedCagInformationListEntry.cag_ids` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `LCI` | B · `branch` | text · May omit when no ID is permitted. Review the positive explicit length separately. |
| 56 | `ExtendedLadnInformation.ladns` | [9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | `IE` | Z · `0..8` | text · Zero entries can remove extended LADN data. |
| 57 | `PartialNssai.entries` | [9.11.3.103](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.103) | `IE` | Z · `0..7` | text · Note 3 specifies clear despite the general purpose. |
| 58 | `ExtendedProtocolConfigurationOptions.protocol_options` | [10.5.6.3](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) | `ePCO` | Z · `0..*` | figure · Stop the protocol segment before a container marker. |
| 59 | `ExtendedProtocolConfigurationOptions.additional_parameters` | [10.5.6.3](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) | `ePCO` | Z · `0..*` | figure · Protocol units can exhaust the region. A zero-byte payload can still form an item. |
| 60 | `MappedEpsBearerContexts.contexts` | [9.11.4.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.8) | `IE` | N · `1..*` | figure · Minimum 7 includes a first context. |
| 61 | `MappedEpsBearerContext.eps_parameters` | [9.11.4.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.8) | `op+E` | B · `branch` | text · Modification requires entries. Creation E-bit text conflicts with the ignore clause. |
| 62 | `RequestedQosRules.qos_rules` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `IE` | N · `1..*` | figure · Minimum 7 includes one rule. |
| 63 | `PacketFilterIdentifiers.identifiers` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `delete_filters` | N · `1..15` | count · Read identifiers by parent count on filter deletion only. |
| 64 | `PacketFilterList.packet_filters` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `op_or_PFPI` | B · `branch` | text · Create and replace allow 0..15. Add requires 1..15. Delay budget lacks this count. |
| 65 | `RtpMultiplexedMediaIdentificationInformation.entries` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `type91` | N · `1..255` | figure · First item unstarred in figure .5. |
| 66 | `RequestedQosFlowDescriptions.qos_flow_descriptions` | [9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) | `IE` | N · `1..*` | figure · Minimum 6 includes a first description. |
| 67 | `QosFlowDescription.parameters` | [9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) | `op+E` | B · `branch` | text · Absent parameters imply 0. Inclusion, extension and replacement require positive counts. |
| 68 | `RequestedMbsContainer.multicast_mbs_session_information` | [9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) | `IE` | N · `1..*` | text · Request joining or leaving at least one session. |
| 69 | `ServiceLevelAaContainer.parameters` | [9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) | `IE` | N · `1..*` | figure · First parameter required. Ignoring unknown types leaves wire count unchanged. |
| 70 | `Non3gppDelayBudget.delay_budgets` | [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) | `IE` | N · `1..*` | figure · Minimum 8 octets. Establish individual limits first. |
| 71 | `Non3gppDelayBudgetEntry.qfis` | [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) | `QFIPI` | U · `?..255` | open · Indicator gates both fields. Zero count remains unresolved. |
| 72 | `UrspRuleEnforcementReports.reports` | [9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) | `IE` | N · `1..*` | text · At least one report. |
| 73 | `UrspRuleEnforcementReport.connection_capability_identifiers` | [9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) | `report` | D · `1..255` | text · Send positive count. On zero ignore the entire reports IE. |
| 74 | `Non3gppDeviceInformation.devices` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `IE` | N · `1..*` | text · At least one device identifier. |
| 75 | `Ipv4ConnectionInformation.ipv4_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I4PRPI` | N · `1..255` | text · IPv4 flag requires a port range. |
| 76 | `Ipv6ConnectionInformation.ipv6_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I6PRPI` | N · `1..255` | text · IPv6 flag requires a port range. |
| 77 | `Ipv4v6ConnectionInformation.ipv4_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I4PRPI` | N · `1..255` | text · Independent IPv4 activation in dual stack. |
| 78 | `Ipv4v6ConnectionInformation.ipv6_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I6PRPI` | N · `1..255` | text · Independent IPv6 activation in dual stack. |
| 79 | `RemoteUeContextList.remote_ue_contexts` | [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | `IE` | N · `1..255` | figure · First remote context and explicit count. |
| 80 | `ReceivedMbsContainer.received_mbs_information` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `IE` | N · `1..*` | figure · Minimum 9 includes one information item. |
| 81 | `NrCgiList.nr_cgis` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `MSAI` | U · `?..*` | open · First NR CGI is starred. Length and flag alone do not settle zero. |
| 82 | `MbsSecurityContainer.mbs_security_keys_sets` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `MSCI` | U · `?..255` | open · First key set is starred. Review zero count separately. |
| 83 | `EcsTrackingAreaValidityContents.tracking_areas` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `area` | N · `1..*` | figure · Figure .2 starts with a TAI. No spatial constraint has a separate empty branch. |
| 84 | `EcsCountryWideValidityContents.mccs` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `country` | N · `1..*` | figure · Figure .2 starts with an MCC. |
| 85 | `EcsSupportedPlmnsInformationList.supported_plmn_information` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `ESPILI` | N · `1..*` | figure · Figure .4 has a first supported PLMN. |
| 86 | `EcsSupportedPlmnInformation.ecsp_information` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `PLMN` | U · `?..*` | open · First ECSP in figure .5 is starred. No independent zero rule found. |
| 87 | `N3qai.n3qai_entries` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `IE` | N · `1..*` | figure · Minimum 9 includes a first block. |
| 88 | `N3qaiEntry.qfis` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `N3QAI` | N · `1..255` | figure · List starts at mandatory octet 5 in figure .2. |
| 89 | `N3qaiEntry.parameters` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `N3QAI` | N · `1..255` | figure · First parameter unstarred in figure .3. Unsupported parameters may be discarded on receipt. |
| 90 | `ProtocolDescription.entries` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `IE` | N · `1..*` | figure · A deletion still takes one entry with description length 1. |
| 91 | `RtpPayloadInformationList.rtp_payload_information` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `PILPI` | N · `1..1` | text · Note 2 requires exactly one entry this release. Ignore a spare-format entry. |
| 92 | `RtpPayloadInformation.rtp_payload_types` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `RTP` | N · `1..255` | figure · First type unstarred. Domain 0..127. Ignore spare values. |
| 93 | `EcnMarkingForL4sIndication.entries` | [9.11.4.40](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.40) | `IE` | Z · `0..255` | figure · Minimum 2 permits empty framing. No clear action inferred. |
| 94 | `UnknownInformationElements.elements` | evidence | `decode` | E · `NA` | metadata · Decode evidence only. Never emit. |

#### The 3 incomplete rules

* `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`. With PFPI at 0 in [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37), the fixed header and QFIPI-gated counted segment locate the next entry. Still check parent length and count. At PFPI 1 the QoS operation count from [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) is unavailable. The structural witness `00 0a 01 11 02 30 06 12 01 01 13 02 30 11` admits one 14-octet entry with 3 filters or two entries of 7 + 7 octets with 1 filter each. The middle `12 01 01` can be a match-all filter or the next header. This demonstrates framing ambiguity only. Never guess without independent evidence.
* `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`. Table 9.11.4.13.1 matches all 25 assigned branches. The remaining 231 codes are reserved. Components have no common length. Parent filter length supplies only the parent end. A reserved code cannot absorb later components. Without explicit enclosing skip authority, keep the strict path unsupported.
* `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`. [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) refers to [TS 23.032 V19.0.0 §7.2–7.3](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21). Under the external diagrams, the upper 4 bits select shape. For type 5 the low 4 bits give n points in 3..15 and total length `1 + 6n`. The other ten defined types have total octets `0→7, 1→8, 3→11, 8→9, 9→14, A→13, B→13, C→18, D→13, E→18`. Subtract 1 if NAS already consumed the first octet. Preserve raw type_of_shape and split its bits. Of 256 first octets, 173 yield spans, 80 are reserved and 3 have invalid counts. All 2,699 proper prefixes fall short. Span checks cannot certify spare bits, coordinates or geography. Review external version and embedding before adoption.

<a id="rp-tests"></a>
#### SOR causal experiment and regression

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52653533018) · [Artifact](https://github.com/odango-chan/jiesheng-codec/actions/runs/52653533018/artifacts/18200845623) · [Python](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/list_domains.py) · [Overlay](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/list_paths.py) · [Go](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/replay.go)

The [reference walk](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/message.go#L763) collects reachable rules. It can defer delegation below real oneofs. Entering a selected child restarts the walk on an ordinary path. Conditional optional subtrees still enter [execution preflight](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/message.go#L1022). This can reject an entire item before reading GADI.

A build overlay defers only early GAD checks in SorUpdateData, SorAdditionalParameters, SorSnpnSiLs, SorSnpnInfoList and SorGinInfoList. Readiness and the reference repository remain unchanged. Compare 19 whole-message probes. Fixed external octets are structural placeholders.

| Configuration | Exact re-encode | Rejected |
|---|---:|---:|
| Original preflight, original minima | 0 | 19 |
| Original preflight, relax 12 and 27 | 0 | 19 |
| Scoped preflight, original minima | 2 | 17 |
| Scoped preflight, relax 12 and 27 | 4 | 15 |

* Under scoped preflight, suffixes `01 00 00` and `03 00 00` move from missing mandatory to exact re-encoding after relaxing minima. This matches zero-rule framing in [TS 23.122 C.4.1](https://itecspec.com/3gpp/rel-19/23.122/s/c.4.1). Empty 13..16 still return `VALUE_RANGE`. The GAD control still returns `INCOMPLETE_RULE` at location assistance before shape parsing. This does not establish isolation for every inactive path.
* The 15 rejections also include 1 outer length error, `ONEOF_SELECTION` for 6 valid payload-free codes and 1 spare, and 2 SST cases with `UNSUPPORTED_RULE`. Under table 9.11.3.51.3, `04..08, FF` retain the rule header with no payload. Skip the bounded rule for `09`. Current [selection](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_oneof.go#L644) treats both as unmatched. The [scalar reader](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_oneof.go#L872) requires coordinates which SST lacks. Evaluate SST at octet 5 of the rule with 8 bits, checking the child limit first. Retest valid and missing-octet inputs.
* The separate local model supplies only the rule header to 256 selectors. It yields 6 payload-free, 247 skip-rule and 3 missing-payload cases. Test local truncation, surplus suffix and continuation after skipping. All ignored cannot trigger empty-list clear.
* Check 93 wire lists, 2 directions and 0..301 items for 56,172 local decisions. These yield 33,068 allows, 15,855 rejects, 7,248 deferrals and 1 IE skip. This tests ledger consistency. Inferences retain their evidence grades.
* For 94 fields run Python round trips at 0, 1 and 2 items for 282 checks. Rerun G checks on 461 classes, 1,930 fields, 501 stub classes, 427 IE sites and 833 generated keys. Original R and G show no differential mismatch on 408 samples. Successful samples populate only 8 lists. Compare aggregate observations separately for the overlay and relaxed descriptors. No per-message equivalence claim across builds. See [LS-P1–P6](../../verification/formal/formal-verification.md#rp-proof).

<a id="cu-nas"></a>
### 4.1.48 Full CHOICE domains and unit values · PROPOSED / finite tests

Use [G](#rg-nas) with Schema 2.4.0, Registry v8 and 461 definitions. Can the source be declared once? What happens when no member matches? Clause numbers refer to TS 24.501 V19.6.2 unless stated. EPCO uses TS 24.008 V19.5.0.

#### Selection and cost

The [154 members](choices-v8.csv) form 35 real groups after excluding synthetic optional groups. Every real group in this snapshot has at least 2 members. CSV empty marks only the three verified empty types. In predicate a vertical bar denotes a set, ! exclusion and & conjunction. Count hits per member and group_misses once per group.

| Item | Result |
|---|---|
| Source kind, field and message | 154 + 128 + 123 = 405 occurrences, grouped into 35 + 34 + 33 = 102, saving 303 (74.8%). Deterministic serialization agrees after per-member reconstruction |
| Declaration evidence | 86 condition only, 52 discriminator only, 11 both and 5 residual. Of the dual declarations 10 agree as sets. QoS flow 07H has a separate transmit direction restriction (§9.11.4.12). Downlink does not imply mandatory presence |
| Selection domains | 33 single-component and 2 composite groups. Direct predicates and Cartesian product tables agree on 68,032 keys and 350,584 key/member pairs including unset. No overlaps. Every member has structural hits |
| Outcome | 420 explicit hits (including the 252 Type 6 complement), 66,503 residual candidates and 1,109 misses across 19 groups. The remaining 16 groups have no holes |

The denominator covers three v8 attributes. G already uses SELECT for 10 groups. The other 25 can also share sources. This experiment uses normalized metadata. Savings overlap earlier work and do not estimate repository bytes. Both evaluators share extracted predicates. Counts use raw logical field widths before parent reachability, shared keys across groups, wire masks and direction. Send pairs compare only structural membership. Unset has no automatic match.

#### Clause classification of 1,109 misses

| Action | Count | Basis and change |
|---|---:|---|
| Defined key with no payload | 17 | [SOR](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) 04–08 and FF give 6. QoS Rule operations 2 and 6 give 2 with count 0 (§9.11.4.13). IPv4v6 I6APPI=0 gives 1 (§9.11.4.41). Remote UE protocols 0 and 4 each have 4 indicator pairs (§9.11.4.29). The last 8 imply no address only. The spare-bit conflict at bits 4–5 remains open |
| Interpret on receive | 4 | [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) interprets SUPI formats 4–7 as IMSI. Current SUCI predicates cover only 0–3. Add receive rows, retain original codes and check ancestor conditions. Keep the transmit domain separate |
| Ignore on receive | 516 | Spare SOR rules 247, spare CIoT data types 5 (§9.11.3.18B), whole ECS address IEs 12 (§9.11.4.34), spare service-level AA server address types 252 (§9.11.2.12). Scope follows each clause. ECS 15 passes remaining contents up |
| Reserved | 571 | Under §9.11.3, SUCI scheme .4 gives 9, TAI .9 gives 1, access category .38 gives 253, UPU .53A gives 11, PEIPS .80 gives 6, N3IWF .93 gives 252 and LP-WUSPS .111 gives 6. Under §9.11.4, PDU .10 gives 5, QoS .13 gives 2, Remote UE .29 gives 8 + 12, MBS .30 gives 1 and non-3GPP .41 gives 4 + 1. Reservation alone does not determine the receive action |
| Unspecified combination | 1 | [§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) leaves CP-PRUK ID with 64-bit format without a value encoding. Keep unsupported |

There are 4 existing explicit unit members. NoIdentity retains 1 contents octet (§9.11.3.4). MatchAllComponent retains the component type (§9.11.4.13). Two EpcoSupportIndicator members retain 0023H or 0024H and zero length. Only uplink indicators use this form. Ignore excess contents on receipt. The same downlink codes can carry values. Select by direction first ([§10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1), §10.5.6.3A). A single PB member can also represent multiple keys such as IMEI and IMEISV. Preserve inverse evidence.

#### Unknown members and partial support

* The 5 residual members cover EPCO 65,533, packet filter components 231, QoS flow 249, service-level AA 249 and N3QAI 241. These are structural candidates only. Resolve EPCO direction and length width first. Packet filter components lack independent extent and remain [INCOMPLETE](#rp-nas). Match `A-` by high nibble. Comparing the logical AA key 0AH directly to the full octet is unsound. §9.11.2.10 requires ignoring unknown parameters. Framing still needs evidence.
* §9.11.4.12 and §9.11.4.36 discard unsupported parameters. Count the Type 6 NOT_IN row separately. Under §7.6.4.1, 8.2.7.54.1 and 9.11.3.98 use container namespace, comprehension requirements and TLV-E extent. Do not import outer IEI coding. Known incomplete delegates cannot use an unknown row.

<a id="cu-tests"></a>
#### Receive experiment and regression

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52655922525) · [CSV + PB](https://github.com/odango-chan/jiesheng-codec/actions/runs/52655922525/artifacts/18200049540) · [choice.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/choice.py) · [sor_regions.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/sor_regions.py) · [unit.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/unit.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/replay.go)

Use complete Registration Accept frames after [prior](#rp-tests) GAD preflight deferral and two minimum changes. Fixed external contents are structural placeholders. Sweep 256 codes with only timer and type. Separately supply one complete SST octet.

| Unit enabled | SST coordinates (5,8,8) supplied | Exact header-only replays | Complete SST 0 and 1 |
|---|---|---:|---|
| No | No | 0 | UNSUPPORTED_RULE |
| No | Yes | 0 | Both exact |
| Yes | No | 6 | UNSUPPORTED_RULE |
| Yes | Yes | 6 | Both exact |

With both enabled, 247 spare codes still yield ONEOF_SELECTION and 3 short payloads yield TRUNCATED. Forcing SST on type 04 yields CONDITION_VIOLATION. A separate receive-only build skips excess within the rule length, retains raw rule headers and filters the semantic view separately. It ignores all 247 spares, retains 6 units and still rejects 3 short values. Raw `[4,9,5]` retains `[4,5]`. `00030104aa00020105` yields `[4,5]`. `0002010200020104` fails on the first rule as truncated. Empty after filtering cannot establish clear.

The independent Python framing model accepts 9 and rejects 1,015 of 1,024 send pairs. It checks 768 neighbor cases, 3,096 truncations and 8 short values before a complete item. All 154 G members pass setting, serialization, selection and clearing. All 501 stub classes match. Pyright resolves 461 classes, 1,929 fields and 1 keyword accessor. Buf resolves 427 sites and 833 rule keys.

Unmodified R/G projections compare 408 samples, 8,442 prefixes, 598 appended inputs and encode diagnostics on the same Go reference. Of the samples, 361 decode and 47 reject. Of the 342 encode successes, 339 match bytes. There are 19 encode rejections. No differences were observed between projections. Interventions change support and are counted separately. Full parent paths, procedure conformance, budget equivalence and lossy replay remain unverified. See [obligations](../../verification/formal/formal-verification.md#cu-proof).

<a id="jr-nas"></a>
### 4.1.49 Joint CHOICE reachability and direction · Proposal and finite tests

Use the [member baseline](#cu-nas), Schema 2.4.0, Registry v8 and reference Go 3cadb105. Clauses below refer to TS 24.501 V19.6.2 unless stated. U means sent by the UE, D sent by the network and I an independent IE entry. Sender role is independent of codec operation.

#### From type graph to occurrences

* The [35 groups](choice-joint-v8.csv) use real oneofs. The [171 paths](choice-paths-v8.csv) list outer role, outer value length interval, repetition depth and condition references on path fields. Length field capacity caps the upper bound. Lists are symbolic. Recheck parents and bounds per instance.
* The 58 messages reach 435 definitions, 31 groups and 167 paths (76 U, 91 D). Adding 6 standalone IE roots covers 461 definitions. UPU and ECS supply the extra 4 groups. Delegated payloads do not automatically create typed PB edges.
* Each of 6 identity sites excludes 2 SUCI subpaths. SOR acknowledgement excludes 1 CMCI path. Packet filter partitioning remains open on 1 non-3GPP delay budget path. This leaves 157 candidates. Absent optional parents, empty lists and zero-length clears read no nested key.
* Multiply paths by explicit logical keys, including the 252 Type 6 complement values and excluding fallback. Count shared headers separately per group. Selected sender roles and necessary gates give 1,137 → 980, down 157 (13.8%). Distinct members summed per path give 674. These counts exclude new corrective rows. Retained candidates may still violate procedure, delegated payload or joint length constraints.

#### Generated relations and retained declarations

Reverse the 489 target bindings in the Registry under the [compilation rules](../../design/schema/compilation-design.md#jr-load) to restore 97 member condition references. The unique intersection of member guard reads supplies a primary selector in 27 groups covering 92 members, including both Remote UE groups. The intersection identifies only the primary source. Keep composite guards, complements, direct codes and direction restrictions.

Retain sources for 8 groups. Type6IeContainerEntry preserves its internal namespace and omission state. PacketFilterComponent reads a wire octet. QosFlowParameter has only a direction constraint. AdditionalParameter, MulticastMbsSessionInformation, ServiceLevelAaParameter, ServiceLevelAaServerAddress and Non3gppDevice lack a unique predicate source.

Counting source kind, field and owning message gives 405 → 102 → 21. This saves another 81 (79.4%) after grouping and 384 (94.8%) against v8. The denominator is normalized metadata attributes. Do not add savings to G line, byte or condition-key reductions. Clearing and rebuilding sources and condition keys on 154 members reproduces G's Go input byte for byte under deterministic serialization.

#### Directional reuse in EPCO

Apply §9.11.4.6 and TS 24.008 V19.5.0 [§10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) and §10.5.6.3A. Resolve protocol versus container namespace first. The table uses hexadecimal container codes. Width w counts octets in the item length field.

| Code | U | D | w U/D |
|---|---|---|---|
| 0023 | Support indicator | QoS rules | 1/2 |
| 0024 | Support indicator | QoS flow descriptions | 1/2 |
| 0030 | ATSSS request | ATSSS response | 1/2 |
| 0031 | DNS security indicator | DNS security information | 1/2 |
| 0032 | ECS support indicator | ECS address | 1/2 |
| 0041 / 0051 / 0056 | AA / SDNAEPC EAP / UE policy | Same | 2/2 |

* Other lengths default to width 1. Registry widths agree over 131,072 directional keys. Width does not determine payload meaning. Across 7 U and 8 D paths remove only 16 downlink indicator bindings, 45 → 29. Keep downlink codes and add bounded value rows. Negotiated support is a procedure premise.
* Send 0023/0024 uplink with zero length. Ignore excess contents on receipt. Downlink carries values. Modeling lengths 0–7 followed by 0041 gives 2 indicators, 14 ignored contents, 9 meeting the minimum and 7 short. All 224 cuts stayed bounded. Never infer the item end from the next identifier.
* Go round-trips empty contents both ways. Excess uplink contents and downlink shape probes `010006313101010101` and `012041010109` give `INVALID_LENGTH`. A 0032 downlink probe gives `ONEOF_SELECTION`. In §9.11.4.34 the ECS figure and table disagree on nibble order. Swapping changes the member or hit state for 108 of 256 headers. Require an explicit layout decision.

#### Identity chain and SUCI

Apply [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4), §5.5.1.2.2, §5.5.1.3.2, §5.5.2.2.1 and §9.11.3.89. Retain SUCI candidates in primary registration identity, UE-initiated deregistration, identity response and the SUCI branch of relay key request. Exclude additional GUTI, two assigned GUTIs, the service request temporary identity and both PEI sites in security mode complete. Project by representative length and role. Exclude 5G-S-TMSI from primary registration and deregistration identity. The three layers give 80 → 28, 40 → 16 and 70 → 28.

1. Interpret SUCI only if the low 3 bits equal 1. Send bits 8 and 4 as zero. Bits 5–7 give SUPI format. Formats 1–3 select NAI without reading a scheme. Interpret 4–7 as 0 on receive. Keep raw codes and preserve the ordinary transmit domain.
2. IMSI schemes 0, 1, 2 and 12–15 have structural branches. Codes 3–11 are reserved. All 4 × 16 original identity responses reported trailing bytes. Rewriting interpretation bits in a copy gave 28 structural round trips and 36 selection failures. This tests neither scheme contents nor raw preservation. Across 4 sites normalization adds 144 potential reserved paths outside the 927.
3. Relay request selects the UE ID before entering an identity with its own length. Resolve the LV in §8.2.34 against type 6 and the two-octet diagram in §9.11.3.89. With v8's 1-byte outer length, `20 + 2 + n ≤ 255` limits n to 233. Do not use the table maximum of 65537 directly.

#### Remote UE composite keys

[§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) figure and table .2 apply to both connected and disconnected uplink lists. Rebind both keys per entry.

* Use the low 3 ID bits and bit 4 together. Format 0 of types 1 and 2 selects NAI. Only type 1 format 1 defines a 64-bit string with HPLMN. Type 2 format 1 lacks a value encoding. An HPLMN condition cannot supply it. Types 3 and 4 map to IMEI and IMEISV. Matching both format bits does not authorize both on send.
* The low 3 protocol bits, UDP bit 5 and TCP bit 4 form the other key. IPv4 takes `4 + 4U + 4T` bytes with UDP before TCP. An IPv6 prefix takes 8, Ethernet takes 6 and protocols 0 and 4 carry no address. The table also marks bits 4–8 spare. Prefer the figure and four detailed IPv4 branches for review. Leave port flags on other protocols open.
* Partition 16 × 32 headers in order into 352 with a reserved value, 20 undefined, 84 pending non-IPv4 flags, 21 IPv4 with ports and 35 unflagged candidates. Go round-trips 224, including 84 reserved protocols. Here 84 = 7 × 12, a different set from the pending flags.
* The v8 entry body length is `3 + n + address + h` with h equal to 0 or 3. Enumerating nonempty NAI octet strings by length and fixed identities gives 9,878 in 11–255, 296 too long and 126 too short. A list value minimum of 13 cannot entail an entry minimum of 11. Entry sizes 6/11 and 11/6 fail range checks and 11/11 passes. This counterexample is arithmetic only. For both lists test counts 0, 1, 2 and length ±1. Only correct bounds pass.

#### Joint restrictions on other groups

| Groups and clauses | Parent, direction or local shape |
|---|---|
| SOR §9.11.3.51, UPU §9.11.3.53A, transport §9.11.3.39–40 | The 4 SOR and 2 UPU groups reuse bit 1 of their respective headers. Downlink update is 0 and uplink acknowledgement is 1. Acknowledgement body 17, update prefix 19. Only updates reach CMCI or data sets. Transport types 4 and 6 omit the initial 3 IE octets. All 8 outer probes pass including 4 directional conflicts |
| PEIPS / LP-WUSPS §5.3.25, §5.3.27, §9.11.3.80, §9.11.3.111 | Project request probability 1 and negotiated or updated subgroup ID 0 on send. Each group gives 6 → 3. LP-WUSPS update length 0 reads no key. Check value domains separately |
| TAI / service area §9.11.3.9, §9.11.3.49 | Receive count code c as min(16,c+1). Partial list lengths for types 0, 1, 2 are 4+3n, 7, 1+6n. Type 3 is reserved in TAI. In service area ignore its count and interpret the allowed bit as 0. Aggregate storage limit 16 |
| PDU §6.4.1.2, §9.11.4.10 | The suggested interface identifier in establishment request uses IPv6 with SI6LLA 0 and length 9. Downlink shapes use 5, 9, 13 plus optional 16. Shapes still require session checks |
| Non-3GPP device §9.11.4.41 | Parent session selects connection type. IPv6 further selects address or prefix. Of 64 dual-stack headers, 28 include reserved indicators. Expand the rest with port counts 1 and 255. With one identifier byte 36 fit and 45 overflow |
| ODACD §9.11.3.38, N3QAI §9.11.4.36 | One DNN component with count and common length 1–255 gives 1,171 fitting cases, 21 outer-only overflows and 63,833 criteria overflows. With one QFI and parameter count and common width 0–255, 65,278 fit total bounds, 257 are short and 1 overflows. Individual value constraints remain separate |
| CIoT §9.11.3.18B, N3IWF §9.11.3.93, MBS §9.11.4.30 | Ignore spare uplink CIoT types. Downlink N3IWF IP values take 4, 16, 20 bytes with FQDN bounded separately. Uplink MBS shares the low 2 ID type bits with the operation in one octet. Source and destination addresses occur together |
| AA §9.11.2.10, §9.11.2.12, Type 6 §9.11.3.98 | AA matches 16 A- headers by high nibble. Select an address only within the address parameter. Type 6 requires the inner IEI and TLV-E end. Outer IEI cannot substitute |

#### QoS direction counterexample and rule proposals

[§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) gives 512 combinations of operation, count and two tail presence bits. Exclude in order 128 reserved operations, 120 nonzero counts for operations 2/6, 51 create or delete tail conflicts and 8 zero counts for operations 3/5. This leaves 205 structural candidates. Create and replace-all allow zero filters. Deleting filters takes an identifier list. Establishment accept keeps only create for normal sending under §6.4.1.3. After supplying the PDU address, Go still round-trips delete and operations 0 and 7. Create probes hit `R-QOSRULE-TRAILER-OCTETS`.

[§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) gives 189 active flow operation, E and count combinations, 1 deletion without a list and 834 exclusions. UE transmission of parameter 07H is forbidden. Replace the biconditional in `R-QFD-EPS-BEARER-IDENTITY-MO` by `present(07H) ⇒ D` and select the parameter type by identifier. Propose `NECESSARY_ONLY / ENCODE` for sending. Decide receive errors separately by procedure.

Changing only the relation with BOTH or switching to ENCODE removes 4 erroneous downlink mandatory diagnostics. The modification command with 5QI is the independent counterexample. The other 3 establishment accept probes also contain erroneous rule operations. BOTH still rejects uplink 07H during decode. ENCODE permits decode and rejects re-encoding. Exclude these changes from migration equivalence.

#### Per-key reserved disposition

The [571 records](choice-reserved-v8.csv) use the 14 groups from the [clause classification](#cu-nas). Rows include clause, ordered key, candidate site distribution, full probe, zero-based byte offset, hexadecimal raw octet and Go observation. Independent offsets and masks read back every key. Test one representative frame per key. The routes column counts retained paths and review identifies the review entry point. D- in outcome denotes decode failure regardless of message direction.

| Clause | Control | Reserved keys (decimal) | Count |
|---|---|---|---:|
| [9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) | SUCI scheme | 3–11 | 9 |
| [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | TAI | 3 | 1 |
| [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | ODACD | 3–255 | 253 |
| [9.11.3.53A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.53a) | UPU | 0, 6–15 | 11 |
| [9.11.3.80](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.80) | PEIPS | 2–7 | 6 |
| [9.11.3.93](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.93) | N3IWF | 0, 5–255 | 252 |
| [9.11.3.111](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.111) | LP-WUSPS | 2–7 | 6 |
| [9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | PDU | 0, 4–7 | 5 |
| [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | QoS | 0, 7 | 2 |
| [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | Remote ID | {0,5,6,7} × {0,1} | 8 |
| [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | Remote protocol | {3,6,7} × {0,1} × {0,1} | 12 |
| [9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) | MBS | 0 | 1 |
| [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | PDU type | 0, 4, 6, 7 | 4 |
| [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | I6APPI | 3 | 1 |

[TS 24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) includes reserved values in IE syntax errors. Check specific clauses, version compatibility and excess suffix exceptions before assigning responsibility under TS 24.501 [§7.5](https://itecspec.com/3gpp/rel-19/24.501/s/7.5) and [§7.7](https://itecspec.com/3gpp/rel-19/24.501/s/7.7). The common Codec returns bounded evidence and disposition. It sends no procedure message.

| Site | Incidences | Receive review |
|---|---:|---|
| O | 871 | §7.7.1 treats the optional IE as absent. Do not silently drop only an inner member. A guard does not turn O into C |
| M | 36 | 9 SUCI schemes across 4 sites. Under §7.5.1 the network may attempt treatment or ignore, with cause #96 recommended on ignore |
| T6 | 3 | §7.7.3.1 treats the bounded inner optional IE as absent. Preserve siblings in the same container |
| Q-O / Q-M | 4 / 2 | Check direction, default rule and syntax under §6.4.1.3, §6.3.2.4 and §8.3.7. Distinguish QoS #84, filter #45 and semantic #83. On the §7.5.3 establishment accept error path the UE requests release with #96 |
| I-IE | 11 | UPU needs a downlink update handoff contract. Outer success cannot establish inner acceptance |

Total 927 incidences. Of 560 typed probes, 532 failed selection, 13 left trailing bytes (PDU 5, Remote ID 8) and 15 round-tripped exactly. The last group covers QoS operations 0 and 7, Remote protocols 3, 6 and 7 with 4 flag pairs each, and I6APPI=3. Classify reserved codes before allowing empty payloads. The remaining 11 UPU probes round-tripped only at the outer layer. All 11 nearby controls round-tripped. A separate 231 reserved packet filter identifiers reaching fallback all gave `UNSUPPORTED_RULE`. They lie outside the 571 misses and have no independent component length for skipping.

<a id="jr-tests"></a>

#### Differential verification and scope

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276) · [CSV / PB](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276/artifacts/18203106896) · [Go logs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276/artifacts/18202309326) · [joint.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/joint.py) · [cones.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/cones.py) · [joint_vectors.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/joint_vectors.py) · [verdict.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/verdict.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/replay.go)

* Check extraction and reconstruction for 33 groups times 256 octets, giving 8,448 checks. Test direct wire reads and two-octet EPCO separately. Logical key count remains 68,032.
* G passed for 461 Python classes and 1,930 fields. Set, serialize and read 830 member instances along paths and clear 2,571 parent edges. Pyright located 461 classes, 1,929 fields and 1 keyword adapter. Buf located 427 sites and 833 rules. These are language server tests. Editor access to the new reverse index remains unimplemented.
* Comparing R with reconstructed G, 325 of 1,653 targeted probes decode and re-encode exactly and 1,328 are rejected. Message type, deterministic PB value, encoded result and structured diagnostics agree. The 408 corpus rows contain 299 distinct inputs, 361 successful decodes, 342 successful encodes and 339 exact round trips. Compare another 8,442 prefixes and 598 appended samples. No migration differences observed.
* [JR-P1–P6](../../verification/formal/formal-verification.md#jr-proof) remain open. Prioritize splitting EPCO rows, SUCI receive interpretation and the QoS send constraint. Keep Remote flags, ECS bit order, relay length and delegated payloads open. Equivalence covers declaration reconstruction. Protocol corrections need separate acceptance domains.

<a id="ot-nas"></a>
### 4.1.50 H · Eliminating explicit SELECT and framing open types · Proposal and finite tests

Use the fixed [joint audit](#jr-nas) inputs. R is the original snapshot, G the preceding Registry projection and H the [candidate without explicit selectors](../../design/schema/language-design.md#ot-author). Preserve v8 behavior first and test protocol corrections separately. Clauses refer to TS 24.501 V19.6.2 unless stated. TS 24.007 and TS 24.008 use V19.5.0.

#### Full declarations and recoverable information

G has 10 SELECT options covering 77 members. Only 7 overlap the previous 8 exceptions. Both IPv6 choices and N3QAI already have guards. The 5 Type 6 members still carry embedded source declarations. H removes 92 member source attributes across 25 groups plus all 10 SELECT options and the extension definition. It keeps 57 CASE options.

[Evidence for 35 groups](choice-sources-v8.csv) lists source, legacy kind, fallback tag and member count. Guard intersection supplies 28 fields including Type 6 which still needs an embedded namespace marker. Width links supply 2, a discriminator octet step supplies 1 and explicit enum type associations supply 4.

| Previous 8 groups | Source evidence and limits |
|---|---|
| AdditionalParameter | Length derivation refers to a width rule. All 16 directional rows read container_identifier. Separate protocol and container first |
| ServiceLevelAaParameter | The width rule reads parameter_type. The A- value shares the key header |
| PacketFilterComponent | The layout reads 1 discriminator octet immediately before the same group. No sibling field |
| Type6IeContainerEntry | Guard intersection gives iei. Specify embedded scope and preserve omission of the legacy owner attribute |
| QosFlowParameter | Bind QosFlowParameterIdentifier. Keep the 07H direction constraint separate |
| MulticastMbsSessionInformation | Bind MulticastMbsSessionIdType. Under §9.11.4.30 the low 2 bits select ID type and bits 3–4 hold operation. Width cannot select a field |
| ServiceLevelAaServerAddress | Bind ServerAddressType. Spare values have a receive action under §9.11.2.12 |
| Non3gppDevice | Bind Non3gppPduSessionType in the immediate parent instance. Do not search across device lists |

H adds 11 domain lines to the same Registry input. Keep 4 type associations, 1 namespace marker, 9 legacy kinds and 5 fallback targets. A row may carry several columns. These additions count toward cost. The original 833 rules stay unchanged. Generated links use file options. The experiment covers a fixed single package and checked expression fragment. The original 833 rules alone cannot entail all semantics.

| Measure in bytes | G | H | H − G |
|---|---:|---:|---:|
| Message and IE inputs | 528,540 | 524,283 | −4,257 |
| Registry input | 1,180,429 | 1,181,436 | +1,007 |
| Combined inputs above | 1,708,969 | 1,705,719 | −3,250 |
| Generated PB sources in schema directory | 1,857,734 | 1,854,618 | −3,116 |
| Descriptor set including imports | 1,049,234 | 1,047,791 | −1,443 |

The message input delta comprises 1,400 for SELECT and 2,857 for member attributes. Combined net savings are 0.19% with original comments. Each layer uses an independent denominator. Compiler code is excluded. The main benefit is removing repeated sources. Keep the [V example](../../design/schema/language-design.md#rel-author) for migration comparison.

#### Five fallback members and independent bounds

The [member table](choices-v8.csv) gives logical domains. The 5 fallback members have 66,503 logical hits. The table separates candidate carriers and protocol receive actions. Type 6 has a separate explicit complement.

| Group | Fallback hits | Bounds and revision |
|---|---:|---|
| AdditionalParameter | 65,533 | Resolve length width by direction and ID. Ignore unsupported units only in an established container domain. Downlink 0023H and 0024H must leave the indicator branches |
| PacketFilterComponent | 231 | [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) defines 25 codes and reserves the rest. Never skip an unknown component independently |
| QosFlowParameter | 249 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) defines 01–07. Length takes 1 byte. Discard unsupported parameters individually and consume their raw count |
| ServiceLevelAaParameter | 249 | A- in [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) covers 16 headers. Only 234 full octets are unlisted. Frame by IEI shape first |
| N3qaiParameter | 241 | [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) defines 01–0F. Discard unsupported parameters by their 1-byte contents length and preserve following parameters for the same QFI list |

**EPCO.** Under [TS 24.008 §10.5.6.3A](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3a) and [table 10.5.154](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1), each direction lists 69 individual container codes. Uplink reserves 23 and marks 0004H unsupported. Downlink reserves 11. FF00H–FFFFH covers 256 operator codes. Track protocol IDs C021H, C023H, C223H and 8021H separately. The remaining 65,207 values are unlisted in the model. This does not classify them all as containers or reserved. Protocol units have a 1-byte length. See the [direction table](#jr-nas) for container widths. Never trial both lengths to guess the phase.

**Packet filters.** The filter length covers all components. Of the known codes, 24 have fixed value lengths. Code 91H uses entry count and internal lengths. Match-all 01H must occupy the entire filter of length 1. Follow each reserved identifier with 40H and two bytes. All 231 probes reported unsupported. The 40H might be unknown data. It cannot establish a port field. Escalate to the filter and owning rule. Distinguish filter syntax from rule syntax under §6.4.1.3 and §6.3.2.4.

**AA.** Modeling the 5GS shapes in [TS 24.007 §11.2.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.4) gives 112 single octets, 107 short lengths and 15 extended lengths among unlisted values. This establishes framing only. Check disposition scope under §7.6.1 and §9.11.2.10 separately. The low 4 bits of A- are outside the identifier. [§9.11.2.17](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.17) sets bits 2–4 to zero on send and reserves zero in bit 1. Of 16 headers, 8 have that low bit clear. A0 gives an additional reserved-bit counterexample. Use A1 as the ordinary sending control.

**Type 6.** [§9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) permits inner IEIs 00–FF, all TLV-E. Under [table 8.2.7.54.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1), total lengths for 01, 02, 03, 04 are 15–1787, 17–38611, 3–808, 3–808 respectively. Even a high bit of 1 requires a two-byte length.

[§7.6.4](https://itecspec.com/3gpp/rel-19/24.501/s/7.6) and [TS 24.007 §11.2.5](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.5) split 252 complement values into 250 bounded ignores and 2 comprehension-required IEIs (7E, 7F). Escalate the latter to §7.5. Older receivers have separate compatibility considerations for 7C and 7D. Process only the first occurrence when repetition is unauthorized. Ignore out-of-order items without comprehension requirements. For malformed known optional items roll back only that item under §7.7.3.1. Revise the blanket ignore description of R-TYPE-6-IE-CONTAINER-VARIANT. Raw retention cannot authorize retransmission.

#### Disposition experiment for 15 reserved keys

The [per-key ledger](choice-policy-v8.csv) records clause, enclosing field, zero-based offset, raw octet, input, send decision, receive projection and control with a sibling IE. Keys are decimal. Hexadecimal frames are synthetic.

| Control domain | Site | Clause and decision |
|---|---|---|
| Operations 0, 7 | Uplink modification request 7A | §9.11.4.13 reserves these values in bits 6–8. Operations 2 and 6 have specific zero-filter rules. A reserved operation cannot imply an absent list |
| Protocols 3, 6, 7 × 4 flag pairs | Uplink Remote UE Report 76 | The low 3 bits establish reservation in [§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29). Order keys by protocol, UDP and TCP. The conflict on bits 4 and 5 cannot change these 12 findings. Only protocols 0 and 4 explicitly omit the address |
| I6APPI = 3 | Uplink modification request 7C | [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) reserves 11 in dual-stack bits 4–5. Codes 00, 01 and 10 give no value, address and prefix respectively |

* [TS 24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) classifies reserved values as syntax errors. [§8.3.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7) and [§8.3.19](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.19) list these occurrences as O. Apply the general rule in [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) to remove the whole optional IE in the effective view. Preserve evidence for the procedure layer. A static key cannot choose a §6.4.2.4 rejection cause. Downlink authorized rules and mandatory IEs require separate decisions.
* The reference round-trips all 15 exactly. An isolated adapter inspects decoded enum fields and rejects before sending with no output. On receive it clones the message and clears the offending IE. Test each original and a version with a sibling IE. All 30 match control values and bytes with that IE absent. The original object stays unchanged. This experiment handles successfully decoded fixtures only. Recovery inside a generic decoder remains unimplemented.
* Of 11 nearby controls, 9 round-trip exactly. For operation 6 the reference reports missing precedence without a tail and invalid length with two tail octets. Neither reaches the adapter. Separate AA and both EPCO directions also round-trip A0 exactly. A2–AF re-encode as A0 or A1. This bit-domain issue lies outside the 15 and remains uncorrected in the adapter.

<a id="ot-tests"></a>

#### Experiment checks

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232) · [PB / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232/artifacts/18203447771) · [Go / IDE](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232/artifacts/18203023805) · [domains.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/domains.py) · [open_rows.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/open_rows.py) · [h_nav.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/h_nav.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/replay.go)

1. Compare R and H classes, fields, oneof shapes and presence directly. The G versus H shape comparison finds oneof option changes in exactly 10 messages. All 1,930 normalized fields and 501 stub class syntax trees agree. Reject 8 malformed contracts. Substituting equal-width MbsOperation still resolves but changes 3 sources. Protocol review must check semantic roles.
2. Pyright locates 461 classes, 1,929 fields and 1 keyword adapter. A generated index separately tests 34 source fields, 149 ordinary members and 5 fallback members. The wire octet has no PB field. Buf locates 427 IE sites and 833 rule keys. Direct navigation from Registry strings is untested.
3. The framing model checks 132,048 adjacent pairs and 527,270 cuts. EPCO assumes the container phase. The Type 6 model also tests 252 complement keys, repetition, order, short length and truncation. Go round-trips all complement entries followed by 03, including 7E and 7F. Another short 01 followed by 04 changes on re-encode.
4. [Open item observations](choice-open-v8.csv) cover 1,388 probes, 280 successful decodes, 265 byte round trips and 1,108 rejections. All 249 unknown flow parameters fail selection. The 241 N3QAI probes report unsupported. Both EPCO directions reject all 76 middle-item shape probes each. Fixed contents do not establish valid payloads. There are 4 separate single-item controls. A rejection class alone cannot establish root cause.
5. With the same reference engine, R and H agree on the new probes, the previous 1,653 probes, 408 original rows, 8,442 prefixes and 598 appended samples. The original corpus still has 47 decode failures, 19 encode failures and 339 exact round trips. Compare message type, deterministic PB values, encoded results and structured errors. Count policy experiments separately. [OT-P1–P6](../../verification/formal/formal-verification.md#ot-proof) remain open.

<a id="oc-nas"></a>
### 4.1.51 I · Removing CASE and defining object dispositions · Proposal and finite tests

Use the [H](#ot-nas) inputs and versions. R is the original snapshot. I is the [object set candidate](../../design/schema/language-design.md#oc-author). Test compatibility and protocol changes separately. Unqualified clauses refer to TS 24.501 V19.6.2.

#### Accounting for 57 field options and 11 domains

The [member ledger](choice-cases-v8.csv) records PB numbers, types, sources, decimal keys, conditions and historical kinds. [H sources](choice-sources-v8.csv) cover all 35 groups. Codes in this table are hexadecimal. Join on qualified group name.

| H domain | CASE | Independent evidence and retained facts in I |
|---|---:|---|
| Ipv6ConnectionInformation | 2 | [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) I6ATI 0 address, 1 prefix. Recover by equality and remove domain |
| Ipv4v6ConnectionInformation | 2 | Same clause. I6APPI 1 address, 2 prefix, 0 absent, 3 reserved. Remove domain |
| AdditionalParameter | 3 | [24.008 table 10.5.154](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) 0023, 0024, 0041. Keep residual 15. First two are uplink indicators and downlink values |
| PacketFilterComponent | 25 | Check each code in [table 9.11.4.13.1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13). Tags 19–22 give 8A, 86, 8B, 87. Keep residual 99. Never guess length |
| QosFlowParameter | 7 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) 01–07. Keep enum and residual 15. UE cannot send 07 in mobile-originated 5GSM messages |
| ServiceLevelAaParameter | 7 | §9.11.2.10 10, 20, 30, 40, 70, A-, 50. Keep residual 15. A- occupies the high nibble |
| ServiceLevelAaServerAddress | 4 | [§9.11.2.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.12) 01–04. Keep enum. Multiple members share bytes |
| MulticastMbsSessionInformation | 3 | [§9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) 1–3. Keep enum separate from operation bits |
| Non3gppDevice | 4 | §9.11.4.41 1, 2, 3, 5. Keep immediate parent type association. Leave out reserved 4 |
| N3qaiParameter | 0 | [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) Keep residual 18. Discard unsupported parameters by length |
| Type6IeContainerEntry | 0 | [§9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) Keep embedded namespace. Preserve the H split of 250 and 2 |

Remove 57 CASE uses and the extension definition. Recover 4 from guards. Move 53 explicit associations into 7 domains. Keep 9 domains with 4 types, 5 residual targets and 1 embedded flag. Move 9 code_kind assignments with 8 distinct values to a separate v8 exporter. The original 833 rules remain unchanged. Two inline LP-WUSPS and four Type 6 code attributes lie outside these 57 entries.

| Bytes with original comments | H | I | I − H |
|---|---:|---:|---:|
| Message and IE inputs | 524,283 | 523,187 | −1,096 |
| Registry | 1,181,436 | 1,181,281 | −155 |
| Combined above | 1,705,719 | 1,704,468 | −1,251 |
| Generated PB source | 1,854,618 | 1,854,438 | −180 |
| Descriptors with imports | 1,047,791 | 1,047,330 | −461 |

Author inputs shrink by 0.073% from H and 4,501 bytes from G. The additional [action table](choice-actions-v8.csv) has 25 data rows and 1,683 bytes. Packaging it gives 1,706,151 bytes, 432 more than H. Account separately for 1,134 bytes of compatibility code. Compiler and test code are outside declaration costs. Independent selection and receive semantics motivate the proposal.

#### Scope of common action rows

Group and qualified domain select a row. Columns give classification, required bound, send constraint, receive action and clause. Identify shape before classifying known and unknown keys. Reserved values can occur inside known types. Match-all selects a zero-octet member. Operation 6 selects no list. Discard still counts a raw occurrence. Never automatically resend ignored items.

Domain labels abbreviate qualified predicates. CI checks row ownership, uniqueness and disposition constraints. Dedicated evaluators exercise AA and operation 6. Remaining cases retain the domain evidence in [H](#ot-nas). There is no general predicate solver. Residual carriers do not authorize arbitrary skips. In particular, filter components lack independent bounds and require escalation.

#### The 16 AA low nibbles

1. [Table 9.11.2.10.1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) applies §7.6.1, 7.6.3 and 7.7.1 to individual parameters. A- is a single-octet type. Separate known key recognition from bit 1 validity.
2. [§9.11.2.17](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.17) reserves SLAPI zero. [24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) classifies it as a syntax error. Deny A0, A2, A4, A6, A8, AA, AC and AE on send. Remove this parameter from the effective view under [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7). Retain raw history and valid siblings.
3. [24.007 §11.1](https://itecspec.com/3gpp/rel-19/24.007/s/11.1) permits either received spare bit. Set bits 2–4 to zero on send. A1, A3, A5, A7, A9, AB, AD and AF can all indicate pending. Canonical send emits only A1.
4. [§7.6.3](https://itecspec.com/3gpp/rel-19/24.501/s/7.6) limits unauthorized repetition. Record first occurrence. A0 A1 does not revive the second. A1 A0 retains the first. Unknown B0 does not consume A1. Truncated 70 commits no local result. Do not synthesize an empty container when all parameters were ignored.

Test standalone 72 and EPCO 0041 under both [§8.3.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7) and [§8.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.9). The old engine accepts all 64. The revised model removes 32, normalizes 28 and preserves 4. Add 14 adjacent or truncated cases. Direction defines the fixtures. Procedure permission to send these containers remains outside the test.

<a id="oc-qos"></a>
#### QoS operation 6 and trailer segments

[Table 9.11.4.13.1 and figure 9.11.4.13.2](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) give high bits 110, DQR at bit 5 and count 0 in the low nibble. The filter list is empty. Preserve the R-COUNT-QOSRULE-PACKET-FILTERS constant and R-QOSRULE-PACKET-FILTER-LIST-VARIANT branches. Complete the logical block even without a member.

| Operation | Precedence and QFI segment presence | Rule |
|---|---|---|
| 1 | 11 | Creation requires both |
| 2 | 00 | Deletion forbids both |
| 3–6 | 00, 10, 11 | Modification structurally permits contiguous prefixes. Note 1 excludes 01 |

6 × 4 gives 24 abstract combinations. This structural reading permits 14. The old equivalences admit 6. The difference is 8. For operation 6 the 3 lengths are 1, 2 and 3, counting from the operation octet. One trailer byte is precedence only. This does not establish procedural permission for an empty modification. [§6.3.2.4](https://itecspec.com/3gpp/rel-19/24.501/s/6.3.2.4) also checks prior rule existence, DQR consistency and resulting precedence. A key alone cannot determine a procedural cause.

Split permission from obligation in R-QOSRULE-PRECEDENCE and R-QOSRULE-QFI-OCTET. Preserve creation and deletion constraints. Treat the second segment atomically. Declare width 8 for the first segment and exclude decimal 80. In the second segment bit 8 is spare. Bit 7 carries the uplink segregation request and is spare downlink. The low 6 bits carry QFI. The network must not send zero. Uplink zero only denotes unassigned. Explicit zero differs from absence.

**Isolated causal controls.** In [decode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/decode.go) and [encode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/encode.go) layout skips fields owned by Placement. [placement_segment.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/placement_segment.go) matches a field anchor against the selected member. Operation 6 skips both members and loses the trailer trigger.

Use uplink 2e0101c9, IE 7A, QRI 01 and operation C0. Recompute both lengths for each row. Necessary-only conditions are diagnostic interventions. Global relaxation would weaken creation requirements.

| Cumulative intervention | No tail | Tail 01 | Tail 0101 |
|---|---|---|---|
| I compatibility | MISSING_MANDATORY | INVALID_LENGTH | INVALID_LENGTH |
| 3 bindings necessary only | exact | INVALID_LENGTH | INVALID_LENGTH |
| Complete empty block and test remaining length | exact | UNSUPPORTED_RULE | UNSUPPORTED_RULE |
| Precedence coordinates 1/8/8 | exact | exact | INVALID_DESCRIPTOR |
| Account for spare bit 8 of segment two | exact | exact | exact |

The 16 interventions cross 4 execution paths and 4 descriptors. The old path ends at octet 4 against a declared end of 6 with both trailers. Restoring the trigger exposes missing width in the first segment, then uncovered relative bit 0 in the second. Accounting for its spare high bit also restores the two-trailer case followed by a deletion rule. Tail 0181 normalizes to 0101. This diagnostic experiment still accepts reserved precedence in 50 and 503F and rejects uplink 0000 with a QFI lower bound of 1. The independent model below handles these separately. Do not ship the diagnostic descriptors.

<a id="oc-tests"></a>
#### Reproduction and limits

[Isolated scripts](https://github.com/odango-chan/jiesheng-codec/tree/d291f817adff3c0cf0b8cf1956a764a6e75d4a71/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52664308788) · [Wire ledger](choice-tails-v8.csv)

1. Cover 58 messages, 461 structures, 1,930 fields, 35 groups with 154 members and 833 rules. H and I match on normalized options, positions and result inventories. Compare 501 generated class stub trees against R. Reject 7 malformed tables. A valid key swap passes structure and changes 2 entries in the differential.
2. Pyright resolves 461 classes, 1,929 direct fields and 1 shim. The generated index resolves 34 sources, 149 ordinary members and 5 fallback members. Buf resolves 833 rule keys and 427 IE sites. Numeric mappings and raw Registry text have no native definition navigation.
3. Compare R and I through the same Go engine on messages, deterministic PB, encoded output and structured errors. No migration differences across 408 samples, 8,442 prefixes, 598 appended cases, previous suites of 1,653 and 1,388 probes and 794 new probes. Original samples still have 47 decode failures, 19 encode failures, 3 differing re-encodings and 339 exact matches.
4. The old engine accepts 74 and rejects 720 new probes. The ledger records 792 protocol comparisons excluding 2 deletion controls. The 704 operation 6 grid cases cover both directions, both DQR values, 16 counts and 11 tails. The old path rejects all. The independent structural model rejects 674, preserves 24 and normalizes 6. Of 10 adjacent rule tests, 6 retain the next boundary and 4 fail. Also test 8 direction and tail presence combinations, 512 cases each for precedence and final byte, and 12 truncated prefixes.
5. The profile model covers only the listed fragments. The effective column gives a parameter body or current rule. Raw input preserves the complete message. Message paths establish direction. General equivalence, full procedural conformance and Rust correctness remain unproved. [OC-P1–P6](../../verification/formal/formal-verification.md#oc-proof) remain open.

<a id="ub-nas"></a>
### 4.1.52 J · Type reuse, unified dispositions and effective ends · Proposal and finite tests

Use the [I](#oc-nas) snapshots, releases and differential criteria. J tests [unified object rows](../../design/schema/language-design.md#ub-author). Use TS 24.501 V19.6.2. Does type determine the wire key? Separately, where does a successor start when the preceding block is absent?

#### Recovering bindings by role

In the [59-entry ledger](choice-bindings-v8.csv), set denotes 53 explicit associations and guard denotes 6 recovered enum cases. type_keys lists keys for the payload type among the 53. all_type_uses counts uses across 1,930 fields. scalar12 denotes PB bytes and scalar13 denotes uint32.

| Payload types | Types | Members | Finding |
|---|---:|---:|---|
| One key and one current use | 22 | 22 | No reuse benefit. A separate declaration just moves the same information |
| One key with other uses | 4 | 4 | ServiceLevelAaContainer, Tmgi, FiveQi and AveragingWindow occur 12, 2, 2 and 2 times. Other sites do not inherit the current role |
| Two keys | 10 | 20 | Includes both EPCO support indicators and remote and local ports |
| Three keys | 1 | 3 | bytes in AA server addresses |
| Four keys | 1 | 4 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) QosFlowBitRate uses 02–05 for GFBR, MFBR and direction |

Of 38 payload types, 12 have conflicts affecting 27 members. Even qualifying by group cannot disambiguate roles inside one group. Keep 53 semantic associations. Compress only explicitly consecutive tags and keys. The 6 ranges cover 26 entries. With 27 singletons this gives 33 written terms. Consecutiveness is explicit. Never extrapolate extensions.

* In [§9.11.3.111](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.111) the high 3 LP-WUSPS bits select 0 and 1. Interpret the low 5 separately. Subgroup ID 31 remains reserved.
* Recover embedded Type 6 keys 01–04 from singleton IN in [table 8.2.7.54.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1). Keys 03 and 04 share a payload type. Preserve separate residual and comprehension checks.

#### Costs and compatibility scope

Merge [25 dispositions](choice-actions-v8.csv) into the Registry. Domain lines rise from 9 to 13 with 7 member tables, 4 enum links, 5 residual targets, 1 embedded flag and 25 actions. Reconstruct all 25 rows after loading. Compare by group and predicate independent of file order. Preserve the original 833 rules.

| Bytes | I with separate actions | J | J − I |
|---|---:|---:|---:|
| Message and IE inputs | 523,187 | 523,127 | −60 |
| Registry | 1,181,281 | 1,182,586 | +1,305 |
| Separate action input | 1,683 | 0 | −1,683 |
| Combined author inputs | 1,706,151 | 1,705,713 | −438 |
| Generated PB source | 1,854,438 | 1,858,158 | +3,720 |
| Descriptors with imports | 1,047,330 | 1,049,031 | +1,701 |

Grouping saves 291 bytes, ranges save 87 and removing inline code saves 60. J adds 1,245 bytes against I without the action input. J descriptors carry actions. Native navigation cannot resolve numeric mappings. Prioritize scoped relations and readability. Ranges are optional.

<a id="ub-layout"></a>
#### Complete layout and Placement inventory

The [205 layouts](choice-layouts-v8.csv) refer to 205 element types. Registry labels 203 executable, UnknownAdditionalParameter delegated and Non3gppDelayBudgetEntry incomplete. The 905 steps comprise 447 fields, 205 ends, 80 repeated elements, 79 lengths, 64 conditional blocks, 29 variants and 1 discriminator octet. Recursive traversal checks 297 step references. Conditional blocks occur in 35 layouts at maximum depth 1.

The 53 CONTAINER_END occurrences span 52 layouts. Only cag_ids has a later potentially consuming step. Ordinary FIELD steps outside Placement expose 1 scalar with missing width. The overlap screen found no conflict among coordinate-bearing fields outside choices and Placement in the same layout. It does not compare nested coordinate spaces.

The [10 Placement rules](choice-placements-v8.csv) contain 24 segments and 27 fields. Matching element layouts exist for 9 owners. PduAddress takes a separate value path. Evidence comprises 5 fully covered fixed segments, 3 layout lengths, 7 children, 2 lists, 3 byte strings, 1 delegate, 2 unlocated scalars and 1 bit gap. A blank layout column indicates no direct layout for that owner.

| Owner and source | Segments | Evidence and decision |
|---|---:|---|
| [QosRule §9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | 2 | Complete the empty block for [operation 6](#oc-qos). Precedence width 8. The high bit of segment two is spare |
| [CipheringDataSet §9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | 8 | c0 length at most 16. Each length nibble shares its octet with a spare nibble. Delegate 5 time octets. Zero TAI length has meaning |
| [LadnInformationEntry §9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | 2 | DNN and TAI lists carry their own lengths. Consecutive entries have independent bounds |
| [NssrgValuesForSnssai §9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | 1 | Note 3 limits values to 16. Retain the first 16 of 17 on receive. The old engine replays all |
| [ExtendedCagInformationListEntry §9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | 2 | LCI controls length. CAILI implies LCI. Note 4 permits ordinary IDs when the length is absent |
| [NsagEntry §9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | 2 | Read 1 priority octet at the actual S-NSSAI list end. Determine TAI by remaining entry length |
| [ExtendedLadnEntry §9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | 4 | Bound DNN, S-NSSAI and TAI independently. Single and paired entries round-trip |
| [OnDemandNssaiInformation §9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | 1 | Optional timer spans 3 octets. Absent and complete pass. Residual 1 or 2 octets truncate |
| [PduAddress §9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | 1 | SI6LLA indicates 16 octets. Clear it uplink. Probes cover downlink structure only |
| [ProtocolDescriptionEntry §9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | 1 | HEIPI and PILPI are independent. Length 1 deletes. Note 2 requires exactly 1 entry in a present list |

#### Two independent empty-block counterexamples

**Extended CAG.** Order bits as LCI, CAILI. At 00 the ordinary ID list can use this entry end. At 10 its length bounds the list. At 11 first bound the ordinary list, then use the second length for the additional list. At 01 the implication from CAILI to LCI fails. Never cross the current entry end even with another PLMN following.

The original [decode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/decode.go) and [encode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/encode.go) reject a nonfinal list without an independent list length. Supplying evidence that the successor is inactive at 00 raises exact matches from 4 to 14 among 24 probes. The 10 additional matches include 6 with 00 first and 4 with 00 in the next entry. Keep 6 invalid flag controls. Another 4 explicit zero lengths fail the minimum of 4. Note 2 sets entry contents length to 4 if there are no allowed IDs. An explicit zero ordinary list with additional IDs alone needs separate adjudication.

**RTP.** Of 29 probes, 17 ordinary, adjacent or deletion controls round-trip. Missing extensions and short lists account for 8 rejections. The 4 two-item counterexamples also round-trip despite the release's send cardinality. An independent parser first bounds both lengths, consumes types by each count and requires exactly 1 item in a present list. This does not imply mandatory rejection of the whole received message.

<a id="ub-tests"></a>
#### Verification and evidence limits
[Scripts](https://github.com/odango-chan/jiesheng-codec/tree/e72669c86322fb0242355eead167f64c9b1e24b4/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52666976690) · [103 probes](choice-anchors-v8.csv)

**Compatibility migration.** Cover 58 messages, 461 structures, 35 choices and 154 members. Compare 1,930 normalized fields, positions and result inventories between I and J. R and J have identical syntax trees for 501 generated class stubs. Pyright resolves 461 classes, 1,929 direct fields and 1 shim. The generated index resolves 34 sources, 149 ordinary members and 5 residual members. Buf resolves 833 rule keys and 427 IE sites.

Use the same Go engine for R and J. Compare deterministic PB, message type, encoded output and structured errors. No migration differences across 408 samples, 8,442 prefixes, 598 appended cases, prior suites of 1,653, 1,388 and 794 probes and 103 new probes. Of the new probes, 37 round-trip exactly, 65 fail decode and 1 fails encode. The original 408 still have 47 decode failures, 19 encode failures, 3 changed encodings and 339 exact matches.

**Layered interventions.** In the ledger legacy denotes the unmodified result. cag_nsag_absolute changes CAG termination and NSAG priority coordinates only. relative_widths then positions priority at the actual cursor and supplies sequential count width and length ranges for two fixed byte strings. fixed_named adds fixed bit coordinates and recognizes both named lengths in ordinary LADN boundary analysis. All columns use the same inputs.

* Cross NSAG priority 0, 1 and 255 with TAI and sibling presence. All 12 initially fail on missing width. An absolute first-octet coordinate makes all 12 fail the TAI length check. The current cursor restores all 12 exact round trips.
* In [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) the N3QAI parameter count follows a variable QFI list. Supply width 8 without a fixed start. Of 12 probes, 7 recover exact round trips and 5 fail the outer length check first.
* Separate syntax from procedure applicability. PDU address fixtures use a synthetic deletion rule to isolate the following IE. The c0 group uses opaque synthetic bytes only. The expect column records fixture intent. Neither structure nor probe certifies protocol validity. Exact only denotes byte equality.
* Two ordinary LADN entries decode. On encode [layout_nested.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_nested.go) conservatively treats byte strings without fixed coordinates as potentially consuming the parent remainder. Recognizing bounds only after checking the respective DNN and TAI length references restores this round trip.
* The independent PDU address value path cannot execute a sequential Placement segment. Setting length to 16 alone fails. Segment coordinates 1/8/128 restore 3 downlink structural cases with a trailer. Session state and address allocation conditions remain untested.
* CipheringDataSet remains open. Synthetic c0 lengths 0 and 1 fail the minimum IE total of 34. Lengths 2 and 16 still report truncation after supplying a fixed field width. Trace segment origin, parent limit and final cursor per entry. These observations do not justify changing the lower bound of c0 itself.

Exact counts by column are 37, 47, 66 and 70. The last column gains 33 over baseline. The remaining 33 include negative controls and unresolved paths. This suite retains original QoS operation 6 controls. See [I](#oc-qos) for dedicated interventions. RTP double entries and excess NSSRG values remain counterexamples. Exact matches cannot measure conformance.

**Scope.** The importer migrates I inputs. J compiles actions from its own Registry. Comparing 25 rows checks declaration recovery. Disjointness and completeness of all predicates remain open. The compiler experiment covers one package, qualified groups and recognized singleton conditions. Name-specific interventions are diagnostic only. Keep them outside production dispatch. Original Go, frozen Schema and Rust runtime remain unchanged. [UB-P1–P6](../../verification/formal/formal-verification.md#ub-proof) remain open.

<a id="pe-nas"></a>
### 4.1.53 L · Conditions for eliminating Placement · Proposed

Use the [J](#ub-nas) input snapshots. Compile in [single order](../../design/schema/language-design.md#pe-author). Target an independent new Schema. No old rule IDs, segment reconstruction or saved anchors are required. Use the historical engine to locate deltas. Clauses below refer to TS 24.501 V19.6.2 unless specified otherwise.

#### Order audit

Generate streams from 823 rules first. Then check members and immediate predecessors against the historical table. Fold real CHOICE groups and ignore synthetic optional groups. Identify candidate shared carriers by contiguous coordinates. This static check does not prove guard compatibility. Segment indices below only cross-reference the [ledger](choice-recovery-v8.csv). Positions start at 1. Neighbours denote lexical order only.

| Owner | Segments | Clause | Independent evidence and effective successor |
|---|---|---|---|
| QosRule | 1–2 | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | Join filter alternatives. Use operation and rule remainder. Precedence takes 1 octet. The next carrier holds spare, segregation and 6 QFI bits. Creation takes both. Deletion takes neither. See [I](#oc-qos) for modifications. |
| CipheringDataSet | 1–8 | [9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | Two local length carriers and their masks, fixed delegation, duration, TAI length and value. No outer length per set. |
| LadnInformationEntry | 1–2 | [9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | Separate length prefixes bound DNN and TAI. A child return permits another entry. |
| NssrgValuesForSnssai | 1 | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | After S-NSSAI take only the current record remainder. |
| ExtendedCagInformationListEntry | 1–2 | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | A live successor requires a separately bounded ordinary list. Respect explicit length even without a successor. |
| NsagEntry | 1–2 | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | Read 1 priority octet after the bounded S-NSSAI list. Keep TAI inside this entry. |
| ExtendedLadnEntry | 1–4 | [9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | DNN, S-NSSAI and TAI each have an independent bound. |
| OnDemandNssaiInformation | 1 | [9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | Timer takes 0 or 3 octets in the known format. Never borrow from the next record. At most 16 entries. |
| PduAddress | 1 | [9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | Sole declaration-order case. Test SI6LLA after CHOICE. |
| ProtocolDescriptionEntry | 1 | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | Header extension may be absent. Test PILPI independently. |

#### Independent boundaries and receipt

Use the SIZE distinction from [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en). Account separately for octet length, list cardinality and receive retention. Send restrictions and receive projections below are design conclusions. Execution checks cover the local paths in the [policy vectors](choice-quota-v8.csv).

**RTP** · Figures 9.11.4.39.2–4, table and notes 1–2. Length 1 carries only QRI and deletes the entry. Above 1 add or replace. HEIPI guards a 2-octet extension. PILPI guards a list with a 2-octet length. If present, the list measures bytes and this release requires exactly 1 information item. Count types inside the item independently. The mandatory first type in the figure and single-octet count give a send range of 1–255. Single-item list contents measure 2 plus the type count.

Transport and format each define only 1 and 2. Spare transport ignores the description entry. Spare format ignores only the information item. Ignore individual type values above 127. For extension type 1 the ID is 1–255. Do not transfer spare-format policy to extension types. A second complete item inside the explicit list violates release cardinality. There is no specific keep-first instruction.

**NSSRG** · Figure 9.11.3.82.2, table and notes 1–3. Total length 7–4099. Bound each record by its 1-octet length. Subtract the S-NSSAI length octet and value length from the record content length. Each value takes 1 octet. Send 1–16 per key. The UE retains the first 16 in order. Consume and ignore remaining values for that key without terminating the record early. Associate mapped keys with mapped HPLMN SST and optional SD. Configured-set completeness belongs above the codec. The model uses raw keys for repeated records. Mapped-key normalization is untested.

**Extended CAG** · Figures 9.11.3.86.1–5, table and notes 1–5. No subscription gives content length 0. At most one entry per PLMN. No allowed ID means entry content length 4 with only PLMN and flags. Do not encode this state as a 6-octet entry with an empty length prefix. Clear both LCI and CAILI without enhanced support.

* LCI 0 requires CAILI 0. Ordinary IDs may still occur. Read strides of 4 octets. Ignore a shorter trailing remainder. Another complete stride is an ID. LCI 1 introduces a 2-octet length divisible by 4. With additional IDs only, ordinary length 0 is consistent with optional fields in the figure. Keep this as a stated interpretation. No explicit zero-length example was found.
* CAILI 1 introduces a separate 2-octet list length. The figure shows at least 1 item. Each item has its own 2-octet length and at least 5 content octets. Any nonzero value in the 6 SVII bits skips that item to its end. Otherwise TVII 1 introduces a 1-octet count and 16 octets per period. Use 1–255 from the figure and Schema. Use the COUNT structure in figure 9.11.3.86.5 to interpret duration. The single span in figure 9.11.3.86.4 cannot fix the total. Ignore verified item and entry tails separately.

Under [8.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.9) for 73 and [8.2.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7) for 70 and 71 these IEs are optional TLV-E in the tested messages. Apply specific dispositions first. Use [24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) to distinguish internal syntax errors from ignorable extra tails and valid earlier short forms. Treat a syntactically incorrect optional IE as absent under [7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) when its outer bound is reliable. Never guess recovery with an unknown outer bound.

<a id="pe-tests"></a>
#### Validation, counterexamples and scope

* PDU Address contains 1 header octet, a 4/8/12-octet branch and an optional 16 octets. Only keys 1, 2 and 3 are defined. Uplink send requires SI6LLA 0. Evaluate the guard before taking bytes. Never infer presence from remaining length. The local model enumerates 8 keys, 2 flags and 30 post-header lengths. Of 480 cases, 6 fit the exact structure and 474 are reserved, short or excessive. This exact check covers the known structure. It does not exercise outer extension policy, address allocation or direction checks.
* CipheringDataSet measures `29 + c + e + n + t` octets. The constant is `2 + 16 + 1 + 1 + 1 + 5 + 2 + 1`. The low 5 bits give c0 length up to 16. Each posSIB length takes the low 4 bits. Each nibble pair shares one origin. The time delegation fixes 5 octets. TAI length 0 covers the serving PLMN. Do not derive a c0 lower bound from the total IE length 34–2675. The UE ignores the remaining IE octets after 16 sets.
* Use 17 × 16 × 16 × 2 combinations. TAI contents measure 0 or 7. An independent model checks reassembly and next-set position on 8704 cases. It rejects 483072 isolated proper prefixes and c0 length 17. This is structural only. Two empty masks fail the note requiring applicability to at least one posSIB. Mask spare bits, time domains, TAI internals and excess-set disposition remain unproved by this model.
* In J's fixed-width diagnostic, c0 lengths 2 and 16 leave first-set cursors at 27/31 and 41/45. Two length carriers and duration still use absolute positions. The cursor falls short by 4 octets. The next iteration then has only 4 octets and reports truncation at offset 2. The reported field is a symptom. With local origins read the high and low nibbles on the same octet and consume it once.

#### Schema dispositions

| Site | Current evidence | New constraint or disposition |
|---|---|---|
| RTP | Repeated information. Type count 0–255. | Information SIZE(1) when present. Send 1–255 types. COUNT measures raw types. Canonical send list length is 3–257 octets. |
| NSSRG | Record length 3–255 with required values. | Keep the structural minimum. Apply send and receive caps per key. Do not impose SIZE(1..16) before receive parsing. |
| CAG | Explicit ordinary length 4–65532. Additional list minimum 7 and item content minimum 5. | Check ordinary stride. Review the zero-length exception for additional IDs only. Keep additional list and item minima. Tighten maxima by parent bounds. Validate the item boundary before applying SVII. |

The 33 local vectors cover RTP 12, NSSRG 7 and CAG 14. CAG results give ordinary ID count, retained additional IDs, ignored item tail bytes and entry tail bytes in order. NSSRG results separate keys. RTP and CAG check untouched adjacent sentinels. NSSRG checks the next key within one input. Boundary failure reports inability to finish the local read. The reference engine does not install these receive policies.

#### Full inventory

Keep 58 messages, 461 structures, 1930 fields, 35 CHOICE groups, 205 layouts and 905 steps. Retain 300 rule dependency references and 291 distinct edges. Remove 10 Placement rules, 24 segments and their 27 member references. J already removed field-side trailer references. After normalization 27 fields lose only their placement association and variable-position flag.

| Measure | J | L | Reduction |
|---|---:|---:|---:|
| Registry rules | 833 | 823 | 10 |
| Field inputs B | 523127 | 523127 | 0 |
| Registry B | 1182586 | 1172562 | 10024 |
| Author inputs B | 1705713 | 1695689 | 10024 |
| Generated PB source B | 1858158 | 1846910 | 11248 |
| all.pb including imports B | 1049031 | 1042905 | 6126 |

L includes removal of stale prose. Charging 172 B for 5 tested width facts brings inputs to 1695861 B, a net reduction of 9852 B or about 0.58%. The PDU suffix and fixed opaque field each take 16 octets. QoS precedence, NSAG priority and N3QAI parameter count take 1 octet each. The last is an adjacent control. File sizes exclude experiment code, future receive-policy syntax and runtime memory.

Generated Python matches 501 class stub ASTs in R. Classes, API, shape and 427 use sites match J. Pyright resolves 461 classes, 1929 direct fields and 1 shim. The generated index resolves 34 selector sources, 149 members and 5 residual targets. Buf resolves 427 sites and 823 rule rows. Index tests do not establish native editor support for all domain semantics.

#### Differential method

[Validation branch](https://github.com/odango-chan/jiesheng-codec/tree/b9d67579c32a7223096b568318d1564510a0d17a/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52670184563) · [Per-case results](choice-direct-v8.csv). Compare against J on the unmodified [Go snapshot](https://github.com/odango-chan/nas-codec/tree/3cadb1057beb3359c482086eae0d3fa986ab2e21). On direct import the old loader treats two local nibbles as occupying one absolute position. The two LADN lengths also conflict. Retain this failure as a negative control.

* `loader_only` isolates the old coordinate check for CipheringDataSet, LadnInformationEntry, QosRule and NsagEntry. First check known masks independently per local carrier in the ordered streams for these 4 types. No Placement is reconstructed. This check cannot establish all dynamic bounds.
* `local_origins` adds widths, shared carrier origins, effective CAG successors, PDU absence and known LADN and data-set lengths. Retain the N3QAI intervention. Use isolated build overlays. Differences between columns include other corrections. Do not attribute them all to Placement removal. Never move experimental type-name tests into production.
* Separate processes use identical wire inputs. Compare type, deterministic PB and diagnostics including code, offset, rule and field. Encode identical PB inputs from successful J decodes on both sides. Compare bytes, nil output and diagnostics. Check candidate round trips separately for newly accepted inputs. Free text, internal cost traces and complete application effects are outside the comparison.

Compare J with the local-origin experiment. Count each suite independently without deduplication across suites. Encoding denominators count J decode successes. No suite lost a successful decode or produced a different value on a shared success.

| Input | Total | Same value | Same rejection | Changed error | Newly accepted | Equal same-input encode |
|---|---:|---:|---:|---:|---:|---:|
| Corpus | 408 | 361 | 31 | 16 | 0 | 361/361 |
| Prefix | 8442 | 492 | 7517 | 433 | 0 | 492/492 |
| Append | 598 | 243 | 327 | 28 | 0 | 243/243 |
| G | 1653 | 325 | 1048 | 279 | 1 | 325/325 |
| H | 1388 | 280 | 636 | 472 | 0 | 280/280 |
| I | 794 | 74 | 8 | 690 | 22 | 74/74 |
| J | 103 | 38 | 28 | 2 | 35 | 37/38 |
| L | 16 | 0 | 0 | 0 | 16 | — |

All 16 corpus changes concern QoS `packet_filters`. The code remains `UNSUPPORTED_RULE`. The old trailer rule position −1 becomes field position 4. Actual replay has 339 byte-exact results, 3 changed encodings, 19 encode failures and 47 decode failures. Loader isolation alone loses 7 successes on G and trades 3 losses for 3 gains on J. Deleting declarations alone is insufficient.

Byte-exact results on the 103 J probes rise from 37 to 73. The only shared-input encoding difference is the double LADN case changing from rejection to success. All 6 PDU cases and 16 L data-set cases round-trip. The latter cross 4 length tuples for c0 and both masks with 2 TAI variants and single or paired sets. Consecutive sets use different IDs. Check the PDU guard before writing too. Otherwise absence is validated as an empty string. Remainder analysis must recognize the four named data-set lengths and the fixed time delegation.

**Remove Placement from the new syntax.** Keep independent evidence for lengths, widths and presence. Reference execution still accepts 4 double RTP items and preserves NSSRG value 17. The old minimum still blocks additional-only CAG entries. For QoS operation 6, 2 short tails still report truncation. Newly accepted cases lack individual conformance verdicts. These differences preclude full-domain equivalence. Production implementation and [PE-P1–P6](../../verification/formal/formal-verification.md#pe-proof) remain open.

<a id="es-nas"></a>
### 4.1.54 M · Compiling all layouts from declarations · Proposed

Start from [L](#pe-nas). Test whether [ordered structural compilation](../../design/schema/language-design.md#es-author) can replace explicit layouts. Keep 58 messages, 461 structures, 1930 fields and 35 CHOICE groups. Drop all authored layout rules and steps. Entry, scope and value-domain evidence must remain resolvable. No historical keys, step numbers or compatibility export are required.

The [owner inventory](sequence-owners-v8.csv) indexes 56 primary clauses across TS 24.501 V19.6.2 and TS 24.008 V19.5.0. Each row identifies the audit topic and clause link. The [step ledger](sequence-steps-v8.csv) preserves order, guards and boundary evidence. The plan_equal verdict covers program structure only. Checking primary clauses cannot establish all delegated and procedural semantics.

#### Measurement and inference

| Step | Count | Evidence |
|---|---:|---|
| FIELD | 447 | Declaration order, slices, source and nesting roles. Includes 48 former explicit child links. |
| LENGTH_FIELD | 79 | Join length rules by field. Distinguish values, prefixes and dynamic widths. |
| REPEATED_ELEMENT | 80 | 53 region ends, 26 counts and 1 lookahead. |
| ONE_OF_VARIANT | 29 | CHOICE and selector source. Another 2 groups expand by member and 4 are outside these programs. |
| DISCRIMINATOR_OCTET | 1 | Separate type octet for PacketFilterComponent. |
| CONDITIONAL_BLOCK | 64 | Binding expression, scope, presence relation and joint evaluation. |
| END | 205 | End of structural scope. |

Grouping guards by rule ID alone yields 898 steps and loses 7 branch boundaries. PayloadContainer shares a rule across event notification, multiple payloads and ordinary content. IPv4 and IPv6 addresses, prefixes and port lists can share rules too. After splitting by expression, retain 9 joint-evaluation links for IP header compression, ReceivedMbsInformation and EcsAddress. Joint evaluation still checks individual predicates.

The [residual inventory](sequence-facts-v8.csv) has 228 facts. There are 45 former layout owners without local additions. Facts are unordered and keyed by type or use site. This is a reproducible upper bound. Minimality remains unproved.

| Fact | Count | Meaning |
|---|---:|---|
| role / entry / bind | 129 / 14 / 1 | Entry-role overrides, standalone entries and a use-site binding. Start with 87 list element types excluding decode-only bags. |
| atomic / expand | 31 / 2 | Atomic values and member expansion. A type reference need not imply recursive execution. |
| from / width / scalar / size | 16 / 5 / 2 / 1 | Length-source overrides, widths, scalar lengths and fixed extent. |
| guard / joint | 11 / 9 | Standalone field guards and joint evaluation. |
| shared / tag8 / lookahead / counter | 2 / 1 / 1 / 1 | Shared nibbles, type octet, marker set and parent count scope. |
| status | 2 | Retain delegation and incomplete status. |

A minus sign suppresses the default inference at that site. Never guess length from field-name spelling. Entry, grouping and override evidence comes from migration. Plain PB types alone do not establish all semantics.

<a id="es-tests"></a>
#### Validation and independent counterexamples

Migrate L once. Recompile M from the reduced inputs to derive programs independently. Test backend T passes the generated result to the same experimental Go engine with fresh symbols. T is excluded from author inputs and the product. Read L programs as oracles only during comparison. Compare conditional trees, order, guards, shared bits, length sources, counts, termination, references and admission status. Ignore step names and prose. Supply omitted widths only for known whole octets with no dynamic width.
| Input | L | M | Reduction |
|---|---:|---:|---:|
| Registry rules | 823 | 618 | 205 |
| Authored steps | 905 | 0 | 905 |
| Field inputs B | 523127 | 523127 | 0 |
| Registry B | 1172562 | 924643 | 247919 |
| Widths and supplementary facts B | 172 | 9215 | −9043 |
| Total author inputs B | 1695861 | 1456985 | 238876 |
| Generated PB source B | 1846910 | 1572260 | 274650 |
| all.pb including imports B | 1042905 | 913188 | 129717 |

Author inputs fall by 14.09%. Removed descriptions, references and notes account for 66631 B. Charging all those bytes back still saves 172245 B. Measure declaration files only. The two PB rows exclude side inputs and lowered programs. Audit ledgers, backend and runtime memory are separate. Execution retains 905 logical steps.

Generated class stub ASTs agree 501/501 across L, M and T. All 1930 normalized fields and entry associations match. Pyright resolves 461 classes and 1929 fields directly plus 1 shim. The generated index resolves 34 selector sources, 149 ordinary members and 5 residual targets. Buf resolves 427 sites and 618 rule rows. Native navigation for supplemental facts remains untested.

| Suite | Inputs | Equal values and same-input encodes | Same rejection and diagnostic |
|---|---:|---:|---:|
| Corpus | 408 | 361 | 47 |
| Prefixes | 8442 | 492 | 7950 |
| Appends | 598 | 243 | 355 |
| G | 1653 | 326 | 1327 |
| H | 1388 | 280 | 1108 |
| I | 794 | 96 | 698 |
| J | 103 | 73 | 30 |
| L | 16 | 16 | 0 |

There are 13402 decode comparisons and 1887 same-input encode comparisons without cross-suite deduplication. Compare deterministic PB, value type, output bytes, nil output and structured diagnostics. Corpus replay gives 339 byte-identical cases, 3 changes and 19 encode failures. The experiment inherits L's local origins and diagnostic interventions. Budget traces and production Rust are untested.

#### Specification corrections and limits

Run corrections separately from the equivalence table. Distinguish normative text, interpretation and actual test scope.

**QoS** · [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) table and note 1. The second suffix octet requires precedence before it. Creation requires both, deletion neither and modifications permit lengths 0, 1 and 2. Across 6 operations and 4 carrier-presence combinations, 14 are structurally admissible. Operation 6 requires filter count 0. Its empty branch still reaches the suffix. Decimal 80 or `0x50` is reserved precedence. The network may send neither zero QRI nor zero QFI. Downlink segregation is spare. Structural permission for uplink zero remains subject to [procedure conditions](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.2).

**Non-3GPP Delay Budget** · [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) figure and table. Follow the figure in placing the QFI count after flags. The table reference to octet 4 overlaps the delay value in the figure. QFIPI guards the count and list. Consume the raw count. Value 0 is reserved, 1–63 are assigned and spares have a specific ignore rule. Check the successor over 256 values.

Witness `000101310230113201013303400050` in the subset with PFPI 1 and QFIPI 0. After the first 3-octet header one can read 3 filters measuring 4, 3 and 5. Alternatively split after octet 7. The middle `320101` can be a bidirectional match-all filter or the delay and flags of another entry. Both partitions consume 15 octets. The referenced filter format supplies no count for this list. Keep INCOMPLETE without external framing. This witness concerns structural partitioning only.

**EPCO** · [24.008 §10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) and [§10.5.6.3A](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3a). Width exceptions cover 8 downlink keys and 3 uplink keys. Enumerating 65536 keys gives 5 direction-dependent differences. Legal container key `0001` has a 1-octet length and falls outside the historical 8 lookahead values. Never infer complete boundaries from width exceptions. The new design requires directional container and protocol identifier sets. Ignore unsupported bounded units locally. Never guess ambiguous classes or lengths. The structural comparison retains the old marker set. Replacement by the complete set remains unverified.

The [receive ledger](sequence-receive-v8.csv) covers 58 cases using [L framing](#pe-tests). An invalid outcome denotes local failure. Decide outer disposition separately under [24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) and [24.501 §7.7](https://itecspec.com/3gpp/rel-19/24.501/s/7.7).

* [RTP](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) has 29 inputs including 4 double entries. Require SIZE(1) when present. Distinguish skip at description, information item and individual type levels.
* The 5 [NSSRG](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) inputs include a 17-value counterexample. Retain only the first 16. Separately check all 256 [S-NSSAI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.8) length codes. Use local keys for 1 and 4, mapped keys for 2, 5 and 8. Two local slices mapped to one HPLMN key share a quota. Check keys with and without SD.
* For 24 [Extended CAG](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) inputs, interpret ordinary length using the figure and notes 2 and 4. Allow ordinary length 0 when LCI and CAILI are set and the additional list is nonempty. With no allowed IDs require content length 4. This enables 2 additional-only round trips. The zero-length exception remains an interpretation.
* For a connection capability count of 0 ignore the whole [URSP](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) reports IE. Test 5 additional local vectors including suffix preservation and truncation.
**Experimental results** · [Pinned experiment](https://github.com/odango-chan/jiesheng-codec/tree/6d3b9135c38b474f945dee5f426bbe9f8afc270f/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52672773656). Separate Go disposition tests raise byte-exact J results from 73/103 to 77/103. The gains are 2 additional-only CAG cases and 2 short QoS tails. All 3 suffix lengths for operation 6 pass. Among 794 I cases, 112 decode, 110 encode and 48 preserve bytes. Uplink `0000` round-trips structurally. Sending the same downlink tail fails. Downlink `0141` normalizes to `0101`. Both directions reject `50` and `503f` at precedence. Experimental engine diagnostics do not prescribe final error categories.

**Decision** · Remove explicit layouts from author syntax. Preserve separate states for 203 executable programs, 1 delegated program and 1 incomplete program. Separate the boundary of UnknownAdditionalParameter from content interpretation. Successful generation cannot authorize unknown content. Disposition experiments still span local models and Go overlays. Complete EPCO classification, unbounded filter lists, procedural conditions and [ES-P1–P6](../../verification/formal/formal-verification.md#es-proof) remain open.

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
