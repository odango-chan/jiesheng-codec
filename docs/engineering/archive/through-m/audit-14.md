[Study index](README.md) · [Original lines 688–731](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L688-L731) · Historical evidence only


<a id="value-cases"></a>

### 4.1.14 NAS-R07 · Structured value fidelity · PROPOSED

#### Source inventory

At 9b825fa scan all 8 proto files under the pinned NAS schema directory. For each field marked `value_source: "derived"` retain owner, number, name, cardinality and direct rule ID. Join to the target of the corresponding length or count rule by ID, owner and field. Count each declaration once. Exclude list consumers and layout references. All 109 marked fields are `uint32` with distinct matching rules in 95 owner messages.

| Source | Implicit length | Optional length | Implicit count | Optional count | Total |
|---|---:|---:|---:|---:|---:|
| [5GMM](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_ies.proto) | 50 | 5 | 13 | 0 | 68 |
| [5GSM](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto) | 25 | 1 | 10 | 5 | 41 |
| v8 | 75 | 6 | 23 | 5 | 109 |

For the shared object, 98 implicit slots are `OutputOnly` candidates. The 11 explicit slots can represent `Checked` but require review of their conditional activation. [LD-V](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#ld-v) also checks whether a Decode observation can be exported without loss. Counts of eligible declarations give no adapter pass rate.

**Reverse join.** The 82 length and 28 count rules yield one additional target. [Non3gppDevice field 2](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L3226-L3246) declares wire provenance and [R-LENGTH-NON-3GPP-DEVICE-ID](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L2310-L2325) measures field 3. Under the [option definitions](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/nascodec/v1/nas_options.proto#L929-L933), preserve both facts. Propose reading the low 6 bits on Decode and deriving the octet count on Encode with a read-only shared slot. Check 63 versus 64 before packing. The 2 spare bits supply no extra capacity. Require reviewed ownership before admitting this binding. No snapshot was changed.

#### Independent oracles

Fix the [QoS rule](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L1029-L1124) deletion case and sufficient budget. Vary one input while keeping other fields admissible. [Length](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L2158-L2179) and [count](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L1918-L1957) follow independently from the selected operation. Test generated and reflected access separately. The checked alternative uses a separate explicit field or typed map. It is never reconstructed from the implicit message.

| ID | Probe | Required observation |
|---|---|---|
| VB-01 | Protobuf field 2 omitted versus fragment `10 00` | Both implicit getters yield 0. Checked admission fails. Explicit presence preserves the two states. These bytes are Protobuf tags and values only. |
| VB-02 | Decode NAS `01 00 01 40` | QRI 1, L=1, operation 2, DQR false, N=0 present, list unset, no trailer, end bit 32. |
| VB-03 | Shared v8 fields 2 and 5, each omitted or set to 0, 1 or 2 | All yield VB-02 bytes. Neither slot selects or bounds the body. Caller storage is unchanged. |
| VB-04 | Checked length omitted, 0, 1, 2 | Success, `InvalidLength`, success, `InvalidLength`. Compare at field 2 with expected 1 octet. |
| VB-05 | Checked count omitted, 0, 1, 2 | Success, success, `InvalidCount`, `InvalidCount`. Compare at field 5 with expected 0 items. |
| VB-06 | Closed input record supplies field 2 or 5 | Reject the key before measurement, including a matching value. No output. |
| VB-07 | NAS `01 00 00 40` or `01 00 01 41` | Reject the rule locally for L=0 or N=1 respectively. Never repair incoming values from the object. Apply the enclosing receive policy separately. |
| VB-08 | Select empty list on deletion or supply precedence 0 | Reject the active case or forbidden field. A default value cannot hide its presence. |
| VB-09 | [SOR list](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_ies.proto#L7805-L7828) selected, [AP=1](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L7254-L7294), no entries | An omitted or zero assertion emits `00`. AP=0 with omission emits no prefix. AP=0 with explicit zero fails. |
| VB-10 | Edit VB-09 from one entry to two | New length 10. Stale checked 5 fails. Clearing the assertion allows recomputation. Original observation remains 5. |
| VB-11 | Two rules, only second assertion wrong | Report index 1 and field, retain charges, commit neither rule. Masking the first slot cannot mask the second. |
| VB-12 | Explicit zero passes through an implicit message before checking | Reject the claimed lossless adapter chain at Load. Display JSON and reserialization cannot restore the missing evidence. |
| VB-13 | SC-06 / SC-08, [AdditionalParameter field 2](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L728-L744) | An implicit readback can represent the mandatory UL length 0 because the selected layout proves presence. When SC-08 retains the received length 1, a new UL support indication still emits 0. Do not promote the observation to an assertion. |

#### Static comparison and limits

For VB-03–06 form the Cartesian product of the four histories per slot. Across 48 abstract inputs the shared, checked and closed projections accept 16, 4 and 1 respectively. For each accepted case independently pack QRI, L16BE and `2 << 5` with DQR and count zero. All match VB-02.

For each possible active result in a 16-bit length or 4-bit count, compare typed key membership against the predicate “absent or equal” for the same four histories. All 262,208 comparisons agreed. This checks equality only. It includes zero lengths as arithmetic inputs and does not establish their NAS legality. No generated binding, reflection runtime, full message replay or mechanized proof was executed. See [VB-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#value-proof).
