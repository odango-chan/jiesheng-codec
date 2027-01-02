# Language V1 RC1 · Writing a Schema

> **Language V1 · FROZEN** · [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) · [32435381](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/language-design.md)  
> Author declarations and extension meanings. The option numbers and RC1 artifact version stay fixed.

<a id="language-v1-convergence"></a>
Write proto3 values and attach typed options. A field number identifies a member. The bits on the wire follow the declaration and its framing rules. One descriptor closure describes one Profile. Load, Decode and Encode remain the public operations.

## Start with one byte

```protobuf
syntax = "proto3";
package sample;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".sample.Header" };
message Header {
  option (codec.SEQUENCE) = true;
  uint32 kind = 9 [(codec.BITS) = 3, (codec.LAYOUT).GROUP_BITS = 8];
  uint32 flags = 2 [(codec.BITS) = 5];
}
```

Write 5 as 101 and 3 as 00011. The result is A3. Receive the group once, then extract both fields. Value 8 cannot fit in kind. Changing flags to four bits leaves a hole. Load rejects the layout. A spare bit needs an explicit field, for example BOOLEAN with VALUE false and BITS 1.

Read the [type table](type-system.md), [encoding rules](encoding-rules.md) and [admission procedure](compilation-design.md). The [option descriptor](../../../tests/fixtures/language/layered/core/options.proto) fixes the exact member types, numbers, repetition and oneof alternatives. Its extension numbers are experimental. Pin this declaration with all imports. The [complete packet](../../../tests/fixtures/language/layered/packet.proto) compiles with that same import root.

<a id="support-authoring"></a>
## Which options go where

For explicit common declarations use the codec package. Short names work only when protoc resolves the same extension. Capitalized names below refer to descriptor members. A required parameter below is a Language condition even if proto3 can omit it.

| Host / 宿主 | Extension → type | Rule |
|---|---|---|
| FileOptions | PROFILE → Profile | Exactly once across the closure. VERSION = "RC1" and either ROOT (absolute message) or DISPATCH (entry ChoiceOptions). SET declares reusable tables. RESTRICTED defaults false. |
| MessageOptions | SEQUENCE → bool, CHECK → repeated Check | true for ordered messages. A pure choice wrapper (one real group and no other slots) may omit SEQUENCE and then lowers directly to C4. With the marker it also has a C2 frame. CHECK belongs to a sequence and runs in source order. |
| FieldOptions | BITS → uint32, BOOLEAN → BooleanOptions, INTEGER → IntegerOptions, BIT_STRING → BitStringOptions, OCTET_STRING → OctetStringOptions | Width and at most one matching scalar constraint. Exactly one string kind on bytes. |
| FieldOptions | SEQUENCE_OF → SequenceOfOptions, CASE → uint64 | First exactly on repeated fields. Second only on inline choice arms. |
| FieldOptions | FRAME → Frame, WHEN → Guard, DERIVE → Derivation, LAYOUT → Layout, DELEGATE → string | Local boundary, presence, value source, physical layout, versioned external interface respectively. |
| OneofOptions | CHOICE → ChoiceOptions | Required on real groups only. |
| EnumOptions / EnumValueOptions | ENUMERATED → EnumeratedOptions / WIRE_VALUE → uint64 | One policy per enum, one code per value. |

No package defaults. Importable message and enum definitions carry their own constraints. A use adds outer framing, guards or list bounds. Intersect constraints, never replace an inner width. No last-wins rule. Reject false structural tags, empty required alternatives, duplicate assignments (including aggregate plus leaf), unknown codec options, inapplicable parameters and simultaneous sources for one fact. Identifiers and references must be nonempty. END, REST and REMAINING_BITS select their alternatives only with true. Omitted flags are false unless a rule requires presence. Explicit zero and false remain present. Optional parameters without a stated default contribute no rule.

Resolve PB names through the fixed imports and descriptor identities. In strings use exact file-visible absolute type names with leading dot, unique Profile table names and case-sensitive proto field names. A path starts at the enclosing message, ascends one lexical message for each leading ../ and descends via dots through unique singular members. Only declared paths import facts, at each actual use. No parent at a root, implicit lookup, list indexing, previous iteration or catch-all search. Guard optional and branch reads. A child exports its completed value and specified observations only.

<a id="object-sets"></a>
## Object sets and choices

For inline CHOICE give BIT_WIDTH (1–64), BIT_OFFSET (default 0 from the next wire bit) and distinct fitting CASE values. Peek inside the independently bounded first carrier owned by every selected arm. Each arm must consume those bits. On send compare with the actual carrier. A missing arm, an unmatched code or an arm that would read the next sibling fails.

For a table use TABLE and exactly one key source. PREFIX_BITS owns one unsigned prefix and requires exactly one column of identical width (1–64). Alternatively supply KEY expressions in column order, using already available facts, static constants or bounded PEEK views. Require one unsigned expression per column. Reject wrong arity, type or impossible constants at Load. Reject a dynamic result outside its column before matching, including OTHERWISE. Never truncate. In the latter mode the caller or selected arm owns the bits. Never combine with inline CASE. Entry DISPATCH uses a table with ENTRY targets, static or wire evidence only and unique selection. The root type constrains send. A protocol direction is a fixed use-site fact (a constant column or distinct table), independent of the operation.

ObjectSet requires NAME, nonempty WIDTH (1–64 per unsigned column) and ROW. Each row needs a unique ID and a fitting KEY tuple, or a single OTHERWISE per table. Optional MASK has the same arity, defaults to all ones and matches x & mask = key, with zero outside the mask in key. Local tables either have disjoint predicates or distinct PRIORITY on every ordinary row, lowest first. Subtract earlier domains before checking reachability. OTHERWISE matches only the complete complement. No match rejects.

VALUE (default) names exactly one MEMBER by group field number or ENTRY by absolute name. Optional row FRAME wraps the selected body once. EMPTY has no target or body and requires an independently retained key with unset oneof. DENY rejects. UNSUPPORTED terminates an explicitly restricted branch before its missing dependency. SKIP requires a checked frame in the enclosing occurrence policy. Non-value actions have no target. To preserve unknowns use an explicit bounded bytes member with retained key. RECEIVE_ONLY prohibits sending that row. LIMIT, FIRST and local failure mappings apply only to VALUE members inside a repeated pure-choice wrapper. SKIP uses the same wrapper. DENY, UNSUPPORTED and EMPTY have no FRAME or occurrence policy. EMPTY must use a retained KEY source, never a consumed prefix alone. Require at least one executable target per table and a unique reachable sending key per writable request. Resolve aliases to the same slot before rank. Require a unique writable key for each sending request, including any supplied key. Recheck the forward lookup. Never guess from the first row.

Use EMPTY only in local tables. Independent retained fields must recover the entire key. Apply field presence rules even at key zero. On send verify the retained key. A writable EMPTY emits only the original fields, with no additional tag and with oneof unset. Decode may retain a receive-only EMPTY. See the [singleton inverse](semantic-contracts.md#unit-send).

## Scope

The eight types borrow ASN.1 value, SIZE, range, component and object-set concepts. EMPTY models a selected singleton. An open value uses a finite table. No automatic BER/PER, implicit string conversion, map, recursive value type, floating point, arbitrary callback, seek or procedure-state lookup. Preserve semantic-only protocol requirements on the mapping as metadata. They cannot choose consumption. The NAS library binds M/C/O explicitly. Historical Placement and layout programs require checked expansion. See [history](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md).

<a id="joint-author"></a>
## Read a NAS table

```proto
Abba abba = 7 [(M) = {format: LV}];
optional AuthenticationParameterRand authentication_parameter_rand = 8 [(O) = {iei: 0x21 format: TV}];
optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(O) = {iei: 0x20 format: TLV}];
optional EapMessage eap_message = 10 [(O) = {iei: 0x78 format: TLV_E value_max_octets: 1500}];
```

These four fields are consecutive lines in the generated AuthenticationRequest. Import `nas_rc1.proto` from `ca.protocol.nas.v1`. The parent `ca.protocol.nas` supplies M/C/O, the format and the IEI. LV-E and TLV-E use underscores in identifiers. The EAP site narrows its maximum. RAND inherits 16 octets. Its conditional citation stays on the unique registry binding. The O is intentional. See [build, values and limits](../profiles/nas/nas-schema-mapping.md#joint-nas).

We compared two declarations for these same PB objects. Repeating width, length, source and condition ID on each field made edits local but introduced competing facts. Binding formats and typed definitions once also works for the nested mobile identity. Use the latter. A shared rule must expose its binding, expansion and diagnostics. The [common descriptor](../../../tests/fixtures/language/layered/core/options.proto) stays available for explicit descriptions and the [protocol library](encoding-rules.md#library) supplies named combinations. The compiler consumes one unambiguous declaration for each fact.

<a id="principles"></a>
## Design principles · decision history

Owner directions Q1 B and Q2 B+C favor ASN.1 vocabulary alongside native PB and named types. Q3 B favors explicit imports and parent packages. Q4 prefers each standard's terms. Q5 minimizes caller input while preserving observable facts and authorized choices. The [freeze decision](https://github.com/odango-chan/jiesheng-codec/issues/10) covers the reviewed V1 scope. Route spelling improvements to [#34](https://github.com/odango-chan/jiesheng-codec/issues/34). Keep the original decision codes for traceability.

| ID | Decision |
|---|---|
| P01 | Pin the release, entry, role and direction. State the required success, rejection and recovery independently of the implementation. |
| P02 | Reuse qualified decisions. Reopen affected premises on evidence, conflict or an uncovered case. Keep failures. |
| P03 | Share execution. Version each protocol library. NAS first, PFCP as a portability check. Never branch on protocol names in the engine. |
| P04 | Prefer X.680 types and constraints, X.681 object sets, X.682 component relations and X.683 parameters. Specify the used subset. No implicit BER/PER. |
| P05 | Use standard protoc, imports, options and generated classes. Resolve real and synthetic groups separately. Field numbers identify members. |
| P06 | Separate value, constraint, representation and occurrence. Name units, endpoints and physical versus logical counts. |
| P07 | Retain the eight [type domains](type-system.md). Count type expressions, extensions, uses and plan nodes separately. |
| P08 | Keep intrinsic facts on reusable types. Intersect use constraints. Reject empty intersections. Justify every wrapper. |
| P09 | Follow the protocol tables. Prefer local names when resolution is unique. Keep useful explicit terms. |
| P10 | One authority per fact. Infer only from timely, independent and unique premises. Preserve valid choices and observations. |
| P11 | Remove mechanical repetition. Count library, registry, tools, navigation and API costs. Compare errors, recovery, charges and atomicity too. |
| P12 | Separate authoring from lowering and per-call state. Keep Load, Decode and Encode. No procedure context at the boundary. |
| P13 | Pin evidence, versions and policy. Require a unique interpretation or reject. Preserve all permitted outcomes. |
| P14 | Protect ownership, progress, successors, first error and denial, rollback and commit across every optimization. |
| P15 | Use real cases and distinguishing controls. Separate compilation, finite checks, review, acceptance, implementation and proof. |

<a id="option-decisions"></a>
## Decisions on the 18 common extensions

Retain their distinct responsibilities. A library may supply them by expansion. The count is incidental. The table uses Options hosts, a positive and a distinguishing negative, then the relevant constructor or assurance layer. Check the exact [declarations](../../../experiments/poc/nas-rc1/study.proto) and the [ledger](../verification/traceability/TRACEABILITY.md#assurance-map). Rejection occurs at the earliest stage with evidence, including a value check at run time. Apply the presence and collision rules above to every row.

| Option | Host | PB or ASN.1 basis and decision | Allow / distinguish or reject | Duty |
|---|---|---|---|---|
| PROFILE | File | Pin version and entry once. No traffic inference. | ROOT / ROOT + DISPATCH | A2 A5 |
| SEQUENCE | Message | PB product gives order. Keep explicit frame for checks and empty products. | true / false | C2 A3 |
| BITS | Field | PB integer width is storage. Give wire width unless bound by library. | 3 / 0 | C1 A2 |
| OCTET_STRING | Field | SIZE counts octets. Infer in an octet-only library slot. | 16 / BIT_STRING too | C1 A2 |
| BOOLEAN | Field | Use bool directly. Retain fixed truth only as needed. | VALUE false / received 1 | C1 A3 |
| INTEGER | Field | Retain signed interpretation or a narrower subtype. | u3 MAX 6 / 8 | C1 A3 |
| BIT_STRING | Field | Give logical bit count. PB bytes alone loses padding identity. | 3 bits A0 / A1 | C1 A3 |
| ENUMERATED | Enum | Require unknown policy. An open PB enum gives storage only. | REJECT_UNKNOWN true / false alone | C1 A2 |
| SEQUENCE_OF | Field | Use repeated for the list. Retain termination, limits and projection. | COUNT 2 / no stop | C6 A3 |
| CASE | Field | Inline CHOICE label, independent of PB number. Omit with a table. | 0 / duplicate | C4 A5 |
| WIRE_VALUE | EnumValue | Keep explicit code when no total library mapping exists. | 0 / collision | C1 A6 |
| CHOICE | Oneof | Real sum plus selection. Synthetic presence never dispatches. | one key / two sources | C4 A3 |
| FRAME | Field | Separate extent from SIZE. Protocol terms bind common prefixes. | u8 length 255 / 256 | C3 A3 |
| WHEN | Field | Independent guards. Derive only from executable conditions. | earlier flag / late read | C4 A3 |
| DERIVE | Field | Use for unique equations. Keep observed carriers and assertions. | physical 4 / kept 2 substituted | C1 A6 |
| LAYOUT | Field | Group physical accesses. PB order alone cannot partition shared units. | 3+5 / 3+4 in 8 | C2 A3 |
| DELEGATE | Field | Use for real bounded external calls. Preserve opaque data directly otherwise. | exact return / short return | C10 A5 |
| CHECK | Message | Ordered exit assertion on completed facts. Keep separate from activation. | echo equal / mismatch | C2 A6 |

<a id="authoring-v1"></a>
## Proposed V1 revision for structural declarations

**PROPOSED · [#68](https://github.com/odango-chan/jiesheng-codec/pull/68).** This section applies only under the [revision boundary](../architecture/schema-contract.md#authoring-revision). It adds no extension number, entry point, registry, or new surface notation. The explicit RC1 rules above remain the baseline for existing inputs.

Start with the abstract value. Use ASN.1 SEQUENCE for an ordered product, CHOICE for a named alternative and SEQUENCE OF for a list. Use the PB message, real oneof and repeated field as their structural carriers. A member needs no COMPONENT merely to belong to its parent. Preserve the meaning of any explicit fact. In particular, dropping a carrier for a required explicit fact makes the declaration incomplete.

| Declaration | Structure obtained once | Independent information still required |
|---|---|---|
| Ordered message | One product in declaration order. A real group occupies one slot. | Presence obligations, framing, checks, fixed regions and any exceptional placement |
| Real oneof | Named alternatives with separate member identities | Selection key, where it comes from, its relation to each arm, empty and unknown cases |
| Repeated field | Ordered members of one element type | Count or other unique stop, extent, progress, size domain and skip policy |
| Constrained scalar or octet value | Host and [type interpretation](type-system.md#authoring-types) | Width or size where independent, legal values and direction-specific treatment |

Use [the structural expansion](compilation-design.md#authoring-expansion) only when each independent fact is available. A tagless PB union does not supply a wire discriminator. An ordered list does not promise a count prefix. ASN.1 SIZE constrains values. It supplies neither a transmission unit nor a length codec. Do not infer a field's protocol role from its spelling or PB number. Keeping the same instruction tree under CHOICE, SEQUENCE or a side table would retain the same authoring burden.

For example, a product containing a header, a real choice and a repeated suffix keeps exactly that order. A separate count for the suffix must still bind to it. If two lengths are possible and neither is uniquely bound, reject admission. See the [decision and witnesses](../decisions/README.md#authoring-decision).

In the [sized value proposal](type-system.md#sized-values), UIntN abbreviates a constrained INTEGER and BitN abbreviates a fixed BIT STRING. Boolean keeps its own two-value semantics. A member with such a type inherits its value representation once. Do not reinterpret an enumeration, counter, field reference or byte sequence by matching its name. The public library must justify its size by reuse and must not contain NAS member lists.

<a id="direct-pb"></a>

### Proposed V1 revision · direct Editions authoring

The [complete trial](../../../examples/NAS-Protobuf/README.md) uses Protobuf as the sole source language. ASN.1 supplies the concepts of a product, an alternative, a list and a constrained value. No translation stage or ASN.1 compiler participates. RC1 remains frozen. Compile this independent proposal in its own descriptor pool. The [earlier experiment](https://github.com/odango-chan/jiesheng-codec/commit/9c88e12fc0399483fcb2d1b450c3046c1adcf251) showed how to organize values but put the source boundary in the wrong place.

A message is an ordered product. A real oneof occupies one product position. Its field identities are independent of any transfer key. A repeated field supplies an ordered collection. Explicit presence distinguishes an absent box from an inner zero. A present value box with no value needs rejection. A singleton prefix has no writable scalar. A missing mandatory oneof can be constructed in PB and still needs validation. Comments and generated code have no authority over admission.

This proposal permits an exact enum symbol relation under [these conditions](encoding-rules.md#direct-pb-transfer). It carries actual numeric protocol assignments. Reject ambiguous, missing and partial evidence for a proposed interpretation. This is a new profile convention, not an inference available to older editions. No code generation callback, per-member rule file or production interpreter is introduced.

In the [current candidate](../../../examples/NAS-Protobuf/README.md), authors use native message, oneof and repeated for SEQUENCE, CHOICE and SEQUENCE OF. Use [local subtypes](type-system.md#direct-pb-domain) for independent limits and [public positions](encoding-rules.md#direct-pb-transfer) for shared encoding facts. The annotated reading copy is optional and has no input role.
