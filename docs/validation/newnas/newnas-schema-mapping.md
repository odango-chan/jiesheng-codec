# NEWNAS · Input closure and bounded mapping

**Phase 3 · #7 · same-revision dependency repaired, complete input compiled.** The [independent snapshot](../../../examples/README.md) remains 2.2.0 / v6. The NewNAS v0.5 clause labels below come from the Schema. Independent protocol text is missing, so A1 and A4 remain open.

## Input defect and repair

[Both directions originally failed](https://github.com/odango-chan/jiesheng-codec/actions/runs/52878337536/job/163700615783) to resolve ExtendedProtocolDiscriminator. The [entry](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_newnas.proto) at b29c833f imported only the options and 5GMM common types. The temporary enum fixture isolated this fault. Its historical descriptor digest was `372d8d3d7e430bee6b98f7f223581501416885f8ff9b575b3cbd335a8c317b14` with 37 options.

[The repair](https://github.com/odango-chan/jiesheng-codec/commit/b92f1251f472c7076ba2f3325d2ba596f1c61323) includes the [complete 5GSM common file](../../../examples/NEWNAS/schema/nas_5gsm_common.proto) byte for byte from the same revision. The [entry](../../../examples/NEWNAS/schema/nas_newnas.proto#L10) adds only its direct import. Protocol fields, rules and v8 inputs are unchanged. Use [these hashes](../../../experiments/poc/phase3/pins.json) and [dependencies](../../../experiments/poc/nas-rc1/requirements.txt). Run `python -B experiments/poc/phase3/check.py NEWNAS` from the repository root in a fresh Python 3.14 process.

Only the negative control in [the probe](../../../experiments/poc/phase3/check.py) removes the dependency and import. It verifies the original entry SHA-256, both failures at lines 56 and 185, and the absence of descriptor output. The positive check compiles the actual repository files, checks the dependency, enum origin and both field types, and round-trips EPD 126 through both generated objects. [Build record](https://github.com/odango-chan/jiesheng-codec/actions/runs/52879705877/job/163705141685).

## Repaired descriptors

libprotoc 35.1 / protobuf 7.37.1 yield descriptor SHA-256 `29131f6a117f0821343d1287800e99e201964328c32f39e29bc46edb75d0985a`. The serialized registry option digest remains `20d19036a647194d869f389f457012153315a22d8e9027d86b331c34fa49c85c`. The [option checks](../nas/nas-schema-mapping.md#phase3-delta) retain 38 options at 38 hosts. Of 496 rule IDs, eight are NEWNAS-specific and 488 are shared inventory. The entry source has 28 fields in eight messages.

| SourceContract | CoreSyntax and proposed ProfilePlan | Scope or counterexample |
|---|---|---|
| §§3.1–3.2, UL/DL #1–4 | Direct. C2 with four C1 octets. EPD 7E, full 00, E1 or E2, Message ID. | A four-bit security header changes the boundary. Protected wrappers are excluded. |
| §3.3, UL #5–7 and DL #5–6 | Normalize four conditions to five C4 guards in both directions. Match by owner and field. | ID 1 permits capabilities and UL OS type. ID 2 permits AP. Permission alone never forces presence. |
| §§4.2–4.5, three single-byte IEs and AP | C3 bounds the value. AP tag 71 hex uses TLV-E. C6 consumes one or more entries to the parent end. | Each entry advances by 4 + L octets. A short tail cannot become a sibling. |
| §5.1, Entry #1–6 and Body #1–5 | C1 type, C3 two-octet length, C4 sibling key 256/512/768/4096 to intent/dialog/service/error, C2 body. Delegate only the value domain. C1 retains opaque bytes. | L counts 1 + 2 + 1 + 2 + payload octets. The payload ends with the entry. No callback or reassembly is inferred. |

Size probes use half-open octet offsets relative to the AP value. For lengths 7 and 8 the two payload spans are [10,11) and [21,23). Parent size 22 fails. L = 5 cannot hold the fixed body. One entry fits at most 65,525 payload octets in the two-octet outer length. This is a capacity bound. Key 257 falls outside this witness.

The profile reviewer still needs independent evidence for OI-01 through OI-07 (presence, OS codes, flags, reassembly, empty payload, unknown IDs and maxima), unknown selectors, recovery and directional behavior. The compiler reviewer must check all nested references, reverse coverage, error order and budget before accepting any plan. Neither the compilation check nor the size projections establish executable conformance.
