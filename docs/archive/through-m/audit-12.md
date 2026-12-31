[Study index](README.md) · [Original lines 580–627](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L580-L627) · Historical evidence only


<a id="qos-cases"></a>

### 4.1.12 NAS-R04 · COUNT, lists and suffixes · PROPOSED

Compare [TS 24.501 V19.6.2 Table 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1071), [filter constraints](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072) and [Note 1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076) to [Profile #27 §8](https://github.com/odango-chan/jiesheng-codec/pull/27), [LD-C](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-c) and [QC-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#count-proof). Only the IE structure is compared. A local failure does not itself choose a message disposition.

#### Source → IR → proposed specialization

Use Schema 2.4.0 at 73b5a7c, Registry v8 in 9b825fa. Join the [operation enum](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_common.proto#L136-L142), [QosRule fields](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L1031-L1176), [list selection and suffixes](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1601-L1743), [count](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1918-L1957), [length](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L2158-L2179) and [P01](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1864-L1890) by owner and field. QRI is the rule identifier. P is precedence and Q is the octet containing QFI. All offsets below count octets from the start of the value. Intervals exclude the end.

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

This sketch names field numbers. C4 binds the admissible interval before iteration. T is the residual length after the list. The [full](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L645-L663) and [identifier](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L24787-L24801) wrappers declare CONTAINER_END. The proposed use-site binding replaces only their outer stop with n. The [component loop](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L625-L637) keeps its own c-octet limit. No such count is inferred for the Non-3GPP Delay Budget wrapper.

Bind [Modification Request #10](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto#L199) to UE send and [Establishment Accept #7](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto#L1022) and [Modification Command #10](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm.proto#L2323) to network send. Check the carrier limit separately. Neither the wrapper type nor operation determines the sender.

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
- An isolated length and cursor calculation matched the 6 positive and 3 negative [P01 vectors](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/placement-vectors.json). All 44 strict prefixes of the six individual rule examples, including the empty prefix per example, failed exact completion. This tests framing only. No production Codec test, mechanized proof or Placement retirement follows.
