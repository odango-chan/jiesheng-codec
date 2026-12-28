# NAS TypeExpr / Component / WirePlan Mapping Ledger

**Status:** Initial source-backed representative ledger. Not a complete field census and not a runtime-support claim.  
**Baseline:** vendored NAS Schema 2.4.0, Registry v8, TS 24.501 V19.6.2, DescriptorSet SHA-256 `858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca`.  
**Purpose:** Turn the category-level mapping proposal into concrete, traceable examples before expanding to all 58 messages and 177 IE definitions.

Related sources:
- [NAS source mapping plan](nas-schema-mapping.md)
- [Two-plane constructor lowering contract](../../design/generic-codec/semantic-contracts.md#constructor-by-constructor-lowering-contract)
- [NAS inventory worksheet 20 — field contract dictionary](../../../references/formal-verification/nas-inventory/20.md)
- [NAS inventory worksheet 34 — representative slices](../../../references/formal-verification/nas-inventory/34.md)
- [NAS framing inventory](../../../references/formal-verification/nas-inventory/framing.md)

## 1. Ledger rules

Every row must distinguish four things:

1. **Protocol meaning:** what abstract value the normative protocol defines.
2. **TypeExpr:** the value shape, independent of its wire location.
3. **Component / Constraint:** field identity, presence, value domain, relationships, provenance and direction-specific rules.
4. **WirePlan:** identifier/selector extraction, width, bit/octet order, boundary, cursor/placement and termination.

Do not infer TypeExpr from Protobuf storage type alone. Do not infer wire width from TypeExpr. Do not treat a registry readiness label as proof that the runtime executes the rule.

Source correctness and handling are separate axes:
- Source correctness: `Verified`, `Defective`, `Unresolved`.
- Handling: `Direct`, `Normalize`, `Delegate`, `Generic gap`, `Unsupported`.

A row is not `Verified` merely because its Descriptor parses. The protocol clause, source path, and interpretation must agree.

## 2. Representative message and IE mappings

### 2.1 Registration Request — ordered message and shared header octet

**Source:** TS 24.501 V19.6.2 §8.2.6, table 8.2.6.1.1; `examples/NAS/schema/nas_5gmm.proto:743–860`. The message declares 7 mandatory and 43 optional IEs. The header fields `security_header_type` and `spare_half_octet` occupy opposite halves of the same octet.

| Source path / field | Protocol meaning | TypeExpr candidate | Component / Constraint | WirePlan | Disposition |
|---|---|---|---|---|---|
| `RegistrationRequest` | Ordered 5GMM message value | `Sequence(Component*)` | Message identity, EPD=5GMM, message type 0x41, direction UE→network; stable FieldIds | `SequenceLayout` over declared encoding order; message dispatch is a separate ProfilePlan concern | Candidate mapping; full field ledger remains open |
| `extended_protocol_discriminator` | Protocol-family code | `Enumerated` | FieldId; allowed EPD domain | One-octet PrimitiveEncoding at header position | Verify against TS §9.2 |
| `security_header_type` | Security header code | `Enumerated` | Four-bit value domain; message role plain NAS implies value constraints | Four-bit field at octet 2, MSB coordinate 4 | Verify code domain and reserved handling |
| `spare_half_octet` | Reserved bits, coded as zero | No public value TypeExpr required; fixed/reserved constraint on the containing component | Fixed value 0; provenance TS §9.5 | Four-bit fixed region at octet 2, MSB coordinate 8; disjoint from SecurityHeaderType | Do not model as an ordinary freely assignable integer |
| `message_type` | NAS message selector value | `Enumerated` | FieldId; value 0x41 for Registration Request | One-octet PrimitiveEncoding; used by ProfilePlan Dispatch after extraction | Verify selector uniqueness in profile registry |
| `requested_t3512_value` | Optional timer IE | TypeExpr follows the declared `GprsTimer3` definition; do not assume scalar until that definition is inspected | Optional Component; IEI 0x3B; TLV; one-octet length; condition rule `R-REGREQ-REQUESTED-T3512-VALUE` | Optional IE dispatch + TLV Region; condition evaluated with declared message-local facts | Source path and condition are identified; abstract type and exact condition truth table need clause-level closure |

**Important separation:** the two header half-octets share one physical octet but remain distinct logical fields. Their TypeExpr classification does not define bit placement. The spare field is a wire constraint, not a user-controlled integer.

### 2.2 QoS Rule — bounded list, operation-dependent Choice, and trailer Placement

**Source:** TS 24.501 V19.6.2 §9.11.4.13, figure 9.11.4.13.2; `nas_5gsm_ies.proto:1020–1110`; `nas_rules.proto:518–584` and `1850–1915`.

| Source path / field | Protocol meaning | TypeExpr candidate | Component / Constraint | WirePlan | Disposition |
|---|---|---|---|---|---|
| `QosRule` | One QoS rule value | `Sequence(Component*)` | Rule identifier, length, operation, DQR, filter count, variant list and trailer fields | `SequenceLayout` plus a bounded child Region and post-block Placement | Candidate mapping; complex composition representative |
| `qos_rule_identifier` | QoS rule identity | `Integer` or `Enumerated` after normative code-domain decision | 0..255 in source metadata; note says 0 means no identifier assigned, 1..255 are assigned | One-octet PrimitiveEncoding | Numeric-vs-enumerated classification remains a semantic decision |
| `length_of_qos_rule` | Length of bytes after the length field | No new TypeExpr; a determinant component | Derived value; rule `R-LENGTH-QOSRULE` | Two-octet length determinant; Region bounds following content; exact inclusion excludes the length field per source comment | Verify boundary and maximum against the physical 16-bit limit and Owner conflict |
| `rule_operation_code` | Operation selector | `Enumerated` | Three-bit domain; reserved operation codes must be handled per TS | Three bits in octet 4; source for the packet-filter Choice | Verify legal values and fail-closed reserved behavior |
| `dqr` | Boolean DQR flag | `Boolean` | One-bit component | One bit in the same operation octet | Shared-octet ownership must be disjoint |
| `number_of_packet_filters` | Packet-filter count | `Integer` | 0..15; derived from selected operation/list; rule `R-COUNT-QOSRULE-PACKET-FILTERS` | Four bits in the same octet; count/list agreement | Do not conflate count with the list's abstract cardinality until operation cases are resolved |
| `packet_filter_list` oneof | Operation-dependent representation: identifiers, full filters, or no list | `Choice(Alternative*)`; absence is represented by Component presence, not a fabricated empty branch | Selector source is sibling `rule_operation_code`; condition rule `R-QOSRULE-PACKET-FILTER-LIST-VARIANT` | `ChoiceLayout` selects the branch; branch subplans have exact bounds | Selector mapping is source-backed; branch truth table and no-list case require exact Encode/Decode matrix |
| `qos_rule_precedence`, `segregation`, `qos_flow_identifier` | Trailer values after variable packet-filter block | Integer/Boolean/Enumerated classification per each field's protocol definition | Segment-to-FieldId mapping; QFI and segregation share the second trailer octet | `Placement(TRAILER_AFTER_BLOCK)` anchored after `packet_filter_list`; two ordered segments | Placement source exists; operation cases and skip/callback behavior require dedicated counterexamples |

The source Placement rule `R-QOSRULE-TRAILER-OCTETS` declares two ordered segments after `packet_filter_list`: precedence, then segregation plus QFI. This is not a general absolute-offset operator. It is a bounded, anchor-relative trailer plan.

### 2.3 Service-level-AA Container / Parameter — repeated values, embedded IEI, and 0/1/2-octet length

**Source:** TS 24.501 V19.6.2 §9.11.2.10, table 9.11.2.10.1; `nas_5gsm_ies.proto:2530–2655`; `nas_rules.proto:130–194`.

| Source path / field | Protocol meaning | TypeExpr candidate | Component / Constraint | WirePlan | Disposition |
|---|---|---|---|---|---|
| `ServiceLevelAaContainer` | Container of ordered parameters | `SequenceOf(ServiceLevelAaParameter)` as the value of `parameters`; outer container remains an OctetString-like bounded value only if protocol definition requires opaque exposure | Repeated Component; rule `R-SERVICE-LEVEL-AA-PARAMETER-LAYOUT`; pairing consistency rule | Region bounded by outer IE length; `SequenceOfLayout(CONTAINER_END)` | Candidate mapping; verify parent IE contract and container end |
| `parameters[]` | Repeated parameter entries | `SequenceOf(ServiceLevelAaParameter)` | Ordered instances with InstancePath/index; consistency rule `R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING` | Repeated entry plan terminating at container end | Count is not invented; no separate Count determinant is present in this rule |
| `parameter_type` | Embedded IEI / parameter selector | `Enumerated` if the normative parameter-type domain is a finite code set | Selector domain and oneof alternative mapping | One-octet selector; drives both value branch and length-width selection | Verify complete enum domain and unknown-selector policy |
| `length` | Optional length determinant, conditional on parameter type | No TypeExpr constructor; determinant metadata | Derived; presence and width are controlled by `R-SERVICE-LEVEL-AA-PARAMETER-LENGTH-WIDTH` | Width 0 for 0x0A; 1 octet for 0x10/20/30/40/50; 2 octets for 0x70 | Exact cases are present in Registry; validate default/case totality and no ambiguous match |
| `value` oneof | Parameter-specific payload alternative | `Choice(Alternative*)` | Each alternative keyed by `parameter_type`; branch-specific constraints | `ChoiceLayout` after selector; value framing depends on selected length-width case | Verify each alternative's TypeExpr against its own IE definition |
| Type 0x0A half-octet value | Type 1 value shares the selector octet | Referenced value TypeExpr remains that of the selected IE; not automatically a new BitString | Explicit shared-octet ownership between selector and value | Zero-octet length determinant; low half-octet value placement in the selector octet | Must preserve shared-octet mask and exact cursor consumption |
| `UnknownServiceLevelAaParameter.contents` | Unknown embedded parameter bytes | `OctetString` | Delegation/retention provenance; rule `R-DELEGATED-UNKNOWN-SERVICE-LEVEL-AA-PARAM` | Bounded byte slice using the selected length | This explicit unknown-value fallback is not proof that generic DELEGATE layout steps execute |

**Important:** Type 0x0A has no separate length octet. The value shares the parameter-type octet. The zero-width determinant is a WirePlan fact; it does not change the abstract value type.

### 2.4 NAS framing inventory — outer format is WirePlan, not abstract type

The 669-row framing inventory records concrete message occurrences and their V, V-1, V-3, TV, LV, TLV, LV-E and TLV-E framing. These are not TypeExpr constructors. Each occurrence must map to:
- an existing TypeExpr for the value;
- a Component with IE identity, Presence, constraints and provenance;
- a WirePlan that describes IEI/tag-like selector, length width, measured region, and exact parent containment.

NAS IEI and BER Tag are not interchangeable. Similar visual framing does not establish identical identifier or length semantics.

## 3. Cross-cutting source-to-model decisions

| Source concept | Type plane | Component / Constraint plane | Wire plane | Do not conflate |
|---|---|---|---|---|
| Protobuf scalar | Integer / Enumerated / Boolean / other by normative meaning | Carrier range and directional admissibility | Width, bit mapping and byte order | Protobuf type vs protocol abstract type |
| Protobuf bytes | OctetString or a structured value only when source semantics say so | SIZE and retention policy | bounded octet region | bytes storage vs opaque/delegated semantics |
| Protobuf message | Sequence / Choice / SequenceOf / TypeRef | child identity and lexical scope | corresponding layout/region/placement | every message vs Sequence |
| Optional / Conditional | child TypeExpr unchanged | PresenceSpec and independent Encode/Decode predicates | parent decides include/skip | Presence vs a byte-consuming node |
| Repeated | SequenceOf when ordered collection semantics apply | cardinality and instance identity | termination, progress and limits | list cardinality vs wire termination |
| Length / Count | child TypeExpr unchanged | typed determinant reference and value constraints | Region / SequenceOfLayout termination | Length vs SIZE vs Count |
| Placement | no new abstract value type | segment-to-component mapping and ownership | positioned/anchor-relative WirePlan | abstract order vs physical offset |
| Dispatch | no message-value TypeExpr | profile/message selector identity | ProfilePlan.DispatchTable | top-level routing vs value-level Choice |
| Delegation | declared value type where known | interface, provenance and direction | bounded Delegate or OpaqueBytes | opaque preservation vs invoking another Codec |

## 4. Initial completion ledger

| Work unit | Current evidence | Status |
|---|---|---|
| Registration Request representative slice | Pinned source lines, TS clause, inventory worksheet 34, shared header and T3512 condition references | PARTIAL — selected fields only |
| QoS Rule representative slice | Pinned source lines and rules, length/count/choice/placement links, inventory worksheets 34/50 | PARTIAL — complex branch and boundary matrix still open |
| Service-level-AA representative slice | Pinned source lines and exact length-width cases, repeated layout and consistency rule | PARTIAL — all value alternatives and protocol clauses still need per-variant review |
| 669 framing occurrences | Existing framing inventory with source paths and outer-format derivation | INVENTORIED — not yet joined to TypeExpr/Component/Constraint/WirePlan for every row |
| 177 IE definitions | Existing inventory and Descriptor snapshot | INVENTORIED — not a completed protocol-semantic TypeExpr mapping |
| 833 Registry rules | Existing Registry and audit inventory | INVENTORIED — not a complete source-to-model execution ledger |
| 258 SEMANTIC_ONLY conditions | Aggregate audit exists | Need per-rule fact namespace, scope and higher-layer consumer ledger |
| 114 DELEGATED rules | Aggregate readiness and source definitions exist | Need per-rule exact boundary, value domain, and delegate-owner ledger |
| 10 PLACEMENT rules | Full Placement inventory exists | Need each anchor/segment mapped to Component and WirePlan, preserving known gaps |
| 3 INCOMPLETE rules | Exact rule IDs are recorded in the mapping plan | Need affected source path and profile-blocking closure retained as explicit Unsupported/Unresolved |

## 5. Next expansion order

Do not try to fill all 177 IE definitions in one undifferentiated pass. Expand by source dependency and semantic risk:

1. Complete the full Registration Request field/IE-occurrence join, including its message-level selector, all 7 mandatory fields, all 43 optional fields, and each condition's readiness.
2. Complete QoS Rule's operation × oneof × count × length × trailer matrix. Include no-list and absent-trailer cases.
3. Complete Service-level-AA's parameter-type × length-width × oneof alternative matrix, including 0x0A shared-octet and unknown-value fallback.
4. Join all 10 Placement rules to concrete anchor/segment Component paths.
5. Enumerate all 258 SEMANTIC_ONLY conditions by external fact namespace and protocol procedure. Keep them outside base structural Codec execution.
6. Enumerate all 114 DELEGATED rules by exact boundary and named owner. Do not equate DELEGATED readiness with executable generic Delegate support.
7. Expand to remaining 58 messages and 177 IE definitions using the same row schema.
8. Only then perform a completeness review of the generic TypeExpr and WirePlan grammar against NAS.

This ledger is a design artifact. It does not authorize Rust production implementation, Schema mutation, Registry renumbering, or formal-proof implementation.
