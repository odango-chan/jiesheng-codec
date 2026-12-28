# NAS field framing and conversion

[Grammar, lowering and proof design](grammar-coverage.md)

PROPOSED · Sources include the [v1.11 inventory](../../../formal-verification/nas-inventory/README.md), [Google Docs tables](../../../formal-verification/nas-inventory/docs.md) and [669 recomputed rows](../../../formal-verification/nas-inventory/framing.md).

## 1. Counting formats

[TS 24.007 V19.3.0 §11.2.1.1 Table 11.1 and §11.2.1.1.4](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.03.00_60/ts_124007v190300p.pdf) defines seven format names and five categories. V and TV each have two categories, yielding nine allowed pairs. Six names and eight pairs occur here. Splitting one wrapper tail by boundary source leaves its V label unchanged.

Read format, category, iei, iei_width_bits, length_indicator, value_bits, bit coordinates, value_min/max_octets, wire_role and presence together in the [options contract](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/contracts/nascodec/v1/nas_options.proto#L40). T identifies, L measures value bytes, V carries the value. Let t be the numeric IEI, x a nibble, k a fixed octet count and n the actual value length in octets. Brackets concatenate. u8 and u16be denote unsigned lengths. Row keys are local indexes.

Frame | Rows | Encode | Decode and consumption | Frame example (hex)
---|---:|---|---|---
T-2 | 0 | `[t]` | record presence only, 1 octet | `21 (fixture)`
V-1 | 102 | `slot(4, x)` | select half by bit_msb, a pair consumes 1 | `A5 → A / 5`
V-3 | 175 | `[V(k)]` | read and consume k | `2E`
V-tail | 1 | `[V(n)]` | take n remaining bytes to parent end | `[8..end]`
TV-1 | 35 | `16t + x` | match high t, extract low x, consume 1 | `C5 → C / 5`
TV-3 | 21 | `[t,V(k)]` | match full tag, read k, consume 1+k | `12 01`
LV-4 | 8 | `[u8(n),V(n)]` | read one length octet, consume 1+n | `02 00 00`
TLV-4 | 201 | `[t,u8(n),V(n)]` | match t then LV, consume 2+n | `10 01 00`
LV-E-6 | 18 | `[u16be(n),V(n)]` | read a,b, n=256a+b, consume 2+n | `00 04 01 00 01 40`
TLV-E-6 | 108 | `[t,u16be(n),V(n)]` | match t then LV-E, consume 3+n | `7A 00 04 01 00 01 40`

Examples check framing only. T uses a synthetic description. The LV-E and TLV-E examples share a QoS rule. Inner 00 01 measures only 40. Outer 00 04 measures the whole rule. Changing the inner length cannot extend the outer region. Lists, opcodes and trailers belong to the value plan in [sheet 44](../../../formal-verification/nas-inventory/44.md).

## 2. Conversion and composition

1. Load selects ordered fields or tagged dispatch using role and presence. Store presence separately. An optional miss consumes nothing. Parent dispatch handles unknown tags. Resolve aliases by explicit rules and emit the prescribed primary tag. Reject duplicate or overlapping active keys, conflicting categories or missing boundaries. Keep absent tags distinct from numeric zero.

2. V-1 uses a shared region and bit placement. Each of 51 pairs covers opposite halves of one octet. Registration Request R05 is low and R06 high. Declaration order cannot assign the high half. One octet of storage does not consume eight bits per field. TV-1 reads or writes once. TV-3 and V-3 require known k.

3. The four length forms compose Sequence, a tag match when statically specified, Length and BoundedRegion. Let p be the offset, e the parent end and h the total prefix width. Check 0 ≤ p ≤ e and h ≤ e−p before reading n. Require n ≤ e−p−h. Restrict the value plan to [p+h,p+h+n), with exact consumption or explicit remainder retention. Commit at p+h+n.

4. Encode independently measures the value, checks width, resolved occurrence and value domains and budget, writes the prefix and checks bytes written. Decode checks budget and receive rules before allocation. Failures expose no partial result. Separate empty from absent. Reject 256 for u8 and 65536 for u16be. TLV-E can span 65538 octets. 10 01 is truncated, 10 00 falls below R09’s minimum, and 00 04 with only three bytes left cannot borrow a sibling.

5. The [wrapper](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7293) already binds opaque_payload to field 6 with TO_ENVELOPE_END in nas_envelope. The header spans seven octets. For exclusive envelope end e relative to zero, check e ≥ 7 before testing 2 ≤ e−7 ≤ 65535. Retain [7,e) as C9. Emit unchanged without a length prefix. No new Schema field is required.

<a id="conflicts"></a>

## 3. Four non-executable upper bounds

Four declarations exceed prefix capacity among 669 rows. All three IE definitions record spec_conflicts with DO_NOT_ENFORCE_PENDING_REVIEW. Retain the source range and conflict ID. Physical capacity alone cannot authorize every shorter input.

Occurrence | IE definition | Declared value | Prefix capacity | Action
---|---|---|---|---
[RelayKeyRequest.relay_key_request_parameters](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L8287) | [9.11.3.89](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm_ies.proto#L12156) | 21–65536 | LV 255 | resolve LV vs Type 6 and minimum first
[PduSessionEstablishmentAccept.authorized_qos_rules](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L1022) | [9.11.4.13](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm_ies.proto#L988) | 4–65536 | LV-E 65535 | separate evidence and executable domain, IE max 65535
[ServiceLevelAuthenticationCommand.service_level_aa_container](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3559) | [9.11.2.10](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm_ies.proto#L2539) | 3–65536 | LV-E 65535 | separate evidence and executable domain, IE max 65535
[ServiceLevelAuthenticationComplete.service_level_aa_container](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3652) | [9.11.2.10](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm_ies.proto#L2539) | 3–65536 | LV-E 65535 | separate evidence and executable domain, IE max 65535

Keep transcribed bounds in provenance. Bind the resolved width, domain and boundary source separately in the execution plan. Revise the Schema if it cannot distinguish them. Never truncate, silently widen or execute a disputed upper bound. Block affected paths with unresolved width. Enforce physical representability even under a dispute.

## 4. Reusable obligations

Use [sheet 30](../../../formal-verification/nas-inventory/30.md) numbering. [Sheet 15](../../../formal-verification/nas-inventory/15.md) differs. T0/T1 cover mapping and static validity. T2 covers bit operations and endianness. T3 preserves cursor and parent invariants under composition. T4 covers presence. T5/T6 check reception and transmission independently using bytes and structured values. T7 derives round trips only on compatible domains. T8 concerns Go refinement and termination, with no transfer to Rust. Recheck protocol, options and composition assumptions per new field.
