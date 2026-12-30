# Language V1 RC1 · Writing a Schema

<a id="language-v1-convergence"></a>
**PROPOSED · #6.** Write proto3 values and attach typed options. A field number identifies a member. The bits on the wire follow the declaration and its framing rules. One descriptor closure describes one Profile. Load, Decode and Encode remain the public operations.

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

Read the [type table](type-system.md), [encoding rules](encoding-rules.md) and [admission procedure](compilation-design.md). The [option descriptor](../generic-codec/fixtures/layered/core/options.proto) fixes the exact member types, numbers, repetition and oneof alternatives. Its extension numbers are experimental. Pin this declaration with all imports. The [complete packet](../generic-codec/fixtures/layered/packet.proto) compiles with that same import root.

<a id="support-authoring"></a>
## Which options go where

Use the codec package. Short names work only when protoc resolves the same extension. Capitalized names below refer to descriptor members. A required parameter below is a Language condition even if proto3 can omit it.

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

The eight types borrow ASN.1 value, SIZE, range, component and object-set concepts. EMPTY models a selected singleton. An open value uses a finite table. No automatic BER/PER, implicit string conversion, map, recursive value type, floating point, arbitrary callback, seek or procedure-state lookup. Preserve semantic-only protocol requirements on the mapping as metadata. They cannot choose consumption. Historical M/C/O, Placement and layout programs are evidence for mapping, not additional RC1 extensions. See [history](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md).
