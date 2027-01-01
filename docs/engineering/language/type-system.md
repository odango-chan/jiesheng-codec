# RC1 · Values and representations

> **Language V1 · FROZEN** · [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) · [32435381](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/type-system.md)  
> Logical types, presence and representation constraints. The physical value representation remains an engineering decision.

[Options](language-design.md) · [Frames](encoding-rules.md) · [Contracts §§1,4](semantic-contracts.md)

A legal value must fit the PB host, the logical domain and the wire capacity. Load rejects inconsistent declarations. Encode checks before publishing. Decode checks after acquiring the owned bits. Width w counts bits. SIZE uses the unit of the value. FIXED selects a singleton. RANGE is inclusive with at least one endpoint. Missing bounds use the domain limits, 0 and 2⁶⁴−1 for sizes. A missing SIZE adds no bound. A bound does not allocate space or prove reachability.

| Type | Host and interpretation | Boundary |
|---|---|---|
| BOOLEAN | bool, BITS 1. false ↔ 0, true ↔ 1. Optional BOOLEAN.VALUE restricts both ways. | VALUE false rejects 1. |
| INTEGER | uint32/64 use unsigned binary. int32/64 and sint32/64 require SIGNED_VALUE or SIGNED_RANGE, selecting two’s complement. BITS 1…host width. | Four bits encode −3 as 1101. −9 fails. Three unsigned bits with MAX 8 fail Load. |
| ENUMERATED | Declared enum with ENUMERATED.REJECT_UNKNOWN true. BITS 1…64. Bijection between unique PB numbers and explicitly assigned fitting WIRE_VALUE codes. | Object 1 → code 5. Reject unmapped code 1 and unknown PB numbers. |
| BIT STRING | BIT_STRING with SIZE.FIXED n on bytes. Variable length uses codec.BitValue with bit_length n and bytes data, plus a bounded extent. | A0 at n=3 emits 101. A1 fails padding. |
| OCTET STRING | bytes with OCTET_STRING. SIZE counts octets. Fixed or independently framed. Opaque content stays exact. | Empty is valid at FIXED 0. Odd bit remainder fails. |
| SEQUENCE | Message product in source order, including each real oneof as one position. Empty marked messages are singleton values, lowering to empty C2 with identity, scope and checks. | A higher tag can precede a lower one. No implicit padding. |
| SEQUENCE OF | repeated T with SEQUENCE_OF. Element constraints apply per item. SIZE counts active projected values. | COUNT 1 may keep zero after authorized skip. SIZE.RANGE.MIN 1 then fails. |
| CHOICE | Real oneof with CHOICE. Tagged sum, including a selected default. Explicit EMPTY row retains a separate key. | Neither an unset required group nor an unexpected payload for EMPTY is legal. |

For unsigned integers the domain is [0,2ʷ−1]. For signed use [−2^(w−1),2^(w−1)−1]. Send x modulo 2ʷ only after checking. When the top bit is set subtract 2ʷ on signed receive. INTEGER selects exactly one matching singleton or range. Unsigned without INTEGER uses the entire width. Reserved codes require explicit DENY, EMPTY, receive-only or raw rows where a distinction is needed. REJECT_UNKNOWN false alone cannot express preservation. Store exactly ceil(n/8) bytes for a bit string, MSB first with unused low bits zero. The count member is object metadata.

## Field fragments

```protobuf
bool f = 1 [(codec.BITS)=1, (codec.BOOLEAN).VALUE=false];
sint32 i = 2 [(codec.BITS)=4, (codec.INTEGER).SIGNED_RANGE={MIN:-8 MAX:7}];
bytes b = 3 [(codec.BIT_STRING).SIZE.FIXED=3];
codec.BitValue v = 4 [(codec.BIT_STRING).SIZE.RANGE={MAX:31},
                      (codec.FRAME)={PREFIX_BITS:8 UNIT:BITS}];
bytes o = 5 [(codec.OCTET_STRING).SIZE.FIXED=0];
repeated uint32 xs = 6 [(codec.BITS)=8, (codec.SEQUENCE_OF).COUNT.FIXED=2];
```

See [enum and inline choice](../../../tests/fixtures/language/layered/nas/core_examples.proto) and [nested sequences](../../../tests/fixtures/language/layered/packet.proto). The older library fixtures are declaration fragments without a Profile root. The eight names distinguish domains or composition. Length, presence, an external call and a nullary case add no new payload domain.

## Presence at the PB boundary

An unguarded implicit scalar supplies its value even when zero. A required message or optional input needs presence. Synthetic optional oneofs only carry presence. A true arm is present even with zero, empty bytes or an empty message. Guarded singular inputs require observable presence. A repeated container cannot distinguish absent from active empty. Use an optional wrapper or an independent flag when that observation matters. On inactive lists require zero supplied items. On active lists apply SIZE even at zero. Preserve the guard or wrapper in X.

A native DERIVE field is Checked unless OUTPUT_ONLY. Checked needs explicit presence and compares a supplied zero. OutputOnly reads no caller value. Do not silently discard writable fields. See [§4.4.1](semantic-contracts.md#value-bridge) and the [638 cases](../profiles/nas/nas-schema-mapping.md#pb-scalar-presence).

An [EMPTY singleton](semantic-contracts.md#unit-send) is represented by a separate key together with an unset group. For a required optional uint32 key, absence fails and explicit zero can select the singleton. A selected payload, even zero, conflicts with that row. Implicit scalars retain the default rules above.

## Typed constraints at a use

[Batch](../../../experiments/poc/nas-rc1/study.proto) gives two lists of 1–8 values. Each token has 16 octets, each word 16 bits. The eight-bit count owns a physical prefix. Without a string kind or an unambiguous library binding, bare bytes has no wire domain. A fixed bool uses BOOLEAN.VALUE. Boolean in the study is a named singleton with a PB .value access, no extra wire wrapper. Reuse that wrapper only if this restriction and PB presence are wanted.

NAS SEND specializes WITH COMPONENTS on a message use. A row is a conjunction, rows are alternatives, no rows add no test. Resolve immediate members only. Require observable singular presence for present/absent, an enum plus an assigned number for selector/code, a bool for clear (false), bytes or repeated for member (octets or items), inclusive min_size/max_size and a nonempty byte value for first_octet (0–255). Require a test, paired parameters, compatible hosts, unique paths within each predicate and a satisfiable intersection. Check the active outgoing child before publication. Preserve its input and the original receive relation. This is a scoped send refinement. A nine-octet EUI-64 cannot satisfy the IMEISV use even if a forged selector says 5.

**NAS adapter.** Apply §4.4.1 ImplicitAssertion to EPD, MESSAGE_CODE, PLAIN and SPARE and to implicit uint32 value_source "derived" carriers with a unique count or length binding. For an optional derived field use Checked. An incoming value remains observable. Clear a stale nonzero assertion before requesting recomputation. Keep every ordinary input unchanged. A supplied 0 on an optional field asserts zero. Binding an implicit field where that distinction is required is an error.

The only string adapter in this edition is explicit COMPONENT utf8 true on a singular string. Project Unicode scalar sequences to OCTET STRING using shortest-form UTF-8, no normalization or BOM insertion. Invert strictly after a bounded C1 read, preserving all valid scalars including an initial BOM. Reject missing, false, incompatible or duplicate adapters at Load. Reject invalid, surrogate, overlong, incomplete or out-of-range sequences as value failures. Measure encoded octets before writing. Precharge input visits and bounded output storage before conversion. Publish nothing on failure.

<a id="authoring-types"></a>
## Proposed V1 type defaults

**PROPOSED · [scope](language-design.md#authoring-v1).** Preserve PB host types, presence at both wrapper levels, and explicit defaults. A single unsigned wrapper with one independently established w-bit binary slot and no narrower restriction already limits its value to 0 through 2^w − 1. Equal local endpoints add no value distinction. Omission cannot remove a separate failure site, a debit, an override or a source obligation. Keep a narrower digit domain, a reserved value and a required minimum list size. The bit count of the largest named enumerator is insufficient evidence of its wire width.

**Text.** The explicit-only string rule above still governs the frozen edition. For the proposed edition, an encoding family may give the [bounded text default](encoding-rules.md#authoring-text). Where applicable, an omitted adapter supplies exactly the conversion, rejection, measurement, budget and failure behavior of the explicit true adapter above. Keep omission distinct in the extracted artifact. An explicit true selects the same conversion once. False, duplicate, conflicting and incompatible declarations remain errors. Outside that default, omission still fails. A PB string alone makes no assertion about a protocol alphabet.

For an independent bound of 255 octets, 85 copies of U+754C fit and 86 exceed the bound. An initial U+FEFF is data. A present empty value differs from an absent field even when the former fails a size minimum. A malformed byte sequence fails in its bounded value region. No normalization, replacement character or resynchronization is introduced.

<a id="sized-values"></a>
### Proposed V1 shorthand for fixed values

Within the [proposed edition](language-design.md#authoring-v1), a shared declaration may package one existing constrained value. Resolve that declaration by identity and check its member and constraints. A spelling such as UInt4 does not make an arbitrary message a numeric type. No prefix matching, new extension, alias file or runtime dispatch is involved.

| Shorthand | Abstract value | Existing representation and NAS interpretation |
|---|---|---|
| Boolean | BOOLEAN | One bool, false or true, one bit |
| UIntN | INTEGER (0..2ᴺ−1) | One unsigned host with BITS N, 1 ≤ N ≤ 64 and within host capacity. Emit exactly N bits, high bit first |
| BitN | BIT STRING (SIZE (N)) | One bytes value with BIT_STRING.SIZE.FIXED N. Count significant bits, preserve leading zeroes, require zero unused low bits in the PB container |
| Fixed octets | OCTET STRING (SIZE (k)) | One bytes value constrained to k octets. Preserve all octets. A size in bits divisible by eight does not by itself select this type |

These are library conventions. N and k stand for concrete sizes. The NAS encoding family fixes the unsigned representation. ASN.1 subtype notation alone does not prescribe that encoding. A four-bit unsigned 10 and the four-bit string 1010 have equal transmitted bits. Their PB values are the integer 10 and the single octet A0 respectively. The octet 0A is invalid storage for that bit string because its unused low bits are nonzero. UInt1, Boolean and Bit1 have different value domains even when they occupy one bit. An enum retains its symbolic identity, unknown-code policy and independent wire map.

Use a shared type when the same meaning recurs. Do not generate one wrapper per field, range or protocol role. Keep narrower independent constraints such as 0..9 on a four-bit decimal digit. A fixed opaque octet sequence needs no conversion to a number or a bit string. A singleton that already consumes an independently fixed whole region needs no additional width carrier.

For a proposed transparent value wrapper the outer presence occupies the old slot. A present outer message must have a present inner value, including for zero, false and all-zero octets. An empty wrapper has no scalar preimage and fails value admission. Neither implicit PB defaults nor the absence of an outer field can stand in for it. Do not migrate an implicit derived field by this rule. This proposal is confined to proven value correspondences and does not silently change existing structured wrappers.

<a id="direct-pb-domain"></a>
### Proposed V1 revision · direct PB value domains

The [direct source](language-design.md#direct-pb) uses ordinary nested PB enum declarations for finite endpoints. Their members declare constants. They add neither a data field nor a choice arm. In a business product, `Size` narrows the cardinality of the sole repeated field and `Range` narrows the sole singular UIntN field. Require exactly one eligible target outside a union. An ambiguous owner cannot use this shorthand. No field spelling or field number selects a target.

The two forms in this candidate require exactly three distinct symbols, the zero sentinel SIZE_UNSET or RANGE_UNSET, MIN and MAX. The sentinel supplies no bound. Require positive ordered endpoints within the independently established host and transfer domains. The candidate uses distinct endpoint numbers and no aliases. These two finite forms do not specify arbitrary constraints. A local domain must be a nonempty subset of its inherited domain. It cannot authorize a wider wire value or an alternative receive action.

For example, the NS-AoS list narrows 1..65535 to 1..300 without changing its prefix. The supported packet filter quantity narrows a UInt11 to 17..1024. Both constraints apply to semantic values even if the PB API admits a wider value. Wire interpretation belongs to [direct transfer](encoding-rules.md#direct-pb-transfer).
