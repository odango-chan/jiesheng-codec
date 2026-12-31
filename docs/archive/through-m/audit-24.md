[Study index](README.md) · [Original lines 1065–1078](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1065-L1078) · Historical evidence only


<a id="minimal-nas"></a>
### 4.1.24 Six forms against NAS · PROPOSED

Use [the reduced grammar](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#minimal-core) and [MC-P1–P5](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#minimal-proof). These are directional witnesses for new declarations. The historical inventory does not become compiler input.

| Witness | Required observation | Reject the reduction if |
|---|---|---|
| Authentication Request #1–4, #7 | C4 selects the entry. C2 owns order, C1 consumes the header. C3 limits Abba to [40,56) in §4.1.8. Its message edge returns 56 with C1 bytes 00 00. | A second header debit, lost MessageId, coercion to zero or an implicit external call. |
| Repeated scoped IE | Give each physical attempt its own frame under C6. A later parent failure reverses successful exports. | A prior occurrence supplies a missing fact, the child consumes the suffix or a failed attempt refunds work. |
| Envelope and aliases | Preserve the complete bounded payload. Use C4 to select the wrapper and resolve authorized send aliases separately by site. | A short prefix becomes unknown, a replay drops a zero or a known excluded entry falls through. |
| R9 · 115 rows | 60 delimited + 10 remainder + 43 fixed give 113 boundary-known rows. Classify local scalars, raw bytes and required external results separately per direction. | Inferring 113 C10 calls from framing alone. The two unresolved boundaries remain outside admission. |

No total count of admissible external bindings follows from those totals. A missing required interpretation cannot be replaced by a raw pass-through. A failure at a selected delegated child remains attributable to that child even after rollback.
