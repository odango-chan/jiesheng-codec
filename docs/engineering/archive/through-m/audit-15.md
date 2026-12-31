[Study index](README.md) · [Original lines 732–761](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L732-L761) · Historical evidence only


<a id="fault-cases"></a>

### 4.1.15 NAS-R08 · AR-X first fault and rollback · PROPOSED

Use AR-D in §4.1.8. Fix Decode of [AuthenticationRequest.abba](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm.proto#L147-L158), an LV with [minimum V length 2](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_ies.proto#L2755-L2763). Assume sufficient work, depth, allocation and diagnostic capacity. No probe crosses bit 32 before checking L. The input cap q counts distinct covered octets. The physical input end E is in bits. Keep q independent of E.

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

Compare all 256 over-limit masks for an abstract eight-dimensional unit increment against the lowest failing index. Denial leaves all counters unchanged. Check all 65,536 byte and mask pairs with replacement bits from `53` and undo the selected bits. These are arithmetic checks only. ER-07–09 still require real state and failure injection under the [proof plan](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#failure-proof).
