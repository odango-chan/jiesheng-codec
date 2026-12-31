[Study index](README.md) · [Original lines 1049–1064](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1049-L1064) · Historical evidence only


<a id="six-audit"></a>
### 4.1.23 Ordered execution audit · PROPOSED

Apply the [composition contract](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#six-layout) directly to new declarations. C7 labels in historical inventories never enter the new execution plan.

| Use | Composition and observation | Exclusion or counterexample |
|---|---|---|
| P01 | C3 rule, C2 order, C6 count, C4 operation, C4 presence, C1 bits. Preserve the sibling after the last filter. | Reading until rule end consumes P. No retry. |
| P02, P09 | C1 masks and width, C2 order, C4 address branch and C4 guard. One advancing owner. | Charging one physical octet twice or accepting a prohibited uplink flag on an absent address. |
| P03, P07 | C2 chains checked C3 child ends. An entry commits only to its parent journal. | A one-short final LV cannot borrow the next entry. |
| P04, P05 | C6 keeps physical rank and C3 bounds the disposition. Check projection separately. | P05 flags 00, E=12. Equal ends can yield different lists. Reject unrestricted admission. |
| P06, P08 | C3 local remainder and C4 exact guard after complete child. | A short selected timer cannot become absent. |
| P10 | C4 deletion or flags, C4 optional blocks and C6 exact count. | Dropping a spare format cannot turn two physical records into one. |

No admitted positional case here requires arbitrary seeking. Unresolved branches stay restricted or excluded. This table addresses expressibility. The [finite model](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#six-proof) does not execute all 49 groups.
