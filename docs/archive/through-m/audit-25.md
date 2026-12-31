[Study index](README.md) · [Original lines 1079–1092](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1079-L1092) · Historical evidence only


<a id="basis-nas"></a>
### 4.1.25 Optional branches, local ends and checks · PROPOSED

Use [the structural decision](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.md#basis) with [the branch ledger](audit-22.md#placement-matrix) and [the proof plan](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#basis-proof). A C4 non-value row is a proved absence. Impossible residuals fail the framing rule before projection.

| Case | Directional witness | Observable distinction |
|---|---|---|
| P01 | Keep the operation and physical count before selecting precedence and QFI. Use the signed-off direction domain only. | A missing required selected byte is a fault. Never try a shorter alternative or let the list consume a sibling. |
| P06 | Within C3 compute R=L−3−J after the priority octet. R=0 omits TAI. Otherwise require one exact LV with R=1+t and 7≤t≤112. | For J=2 and L=13, t=7 fits. A declared 8 would consume a sibling. |
| P08 | Complete the embedded S-NSSAI first. For S in {1,2,4,5,8}, R=L−1−S is 0 or 3. On send measure the selected value and verify the total. | With L=5, S=4 gives absence and S=1 requires the timer. Remaining input alone cannot decide. |
| P10 and scoped counts | C6 requires one physical record when selected. Any C2 cross-check must use the physical count, including a discarded record. | Two complete records can fill C3 exactly yet violate the count. An earlier framing fault wins. |

Finite arithmetic cross-checks compare residual decisions with independently written total-length equations. P06 covers 8,856 tuples with L=0–122, J=0–8 and eight sampled t values around the limits. P08 covers 153 pairs with L=0–16 and S=1–9. These are shape tests including invalid inputs. They assume earlier framing and do not establish membership, complete list validity or external interpretation.
