# NEWNAS · Input closure and bounded mapping

**Phase 3 · #7 · raw input blocked, import witness tested.** This record checks [the independent 2.2.0 / v6 snapshot](../../../examples/README.md). NewNAS v0.5 clause labels below come from the Schema. They do not independently establish A1 or A4.

## Reproduce the input defect

With [these hashes](../../../experiments/poc/phase3/pins.json) and [dependencies](../../../experiments/poc/nas-rc1/requirements.txt), run `python -B experiments/poc/phase3/check.py NEWNAS` from the repository root in a fresh Python 3.14 process. [Original failure](https://github.com/odango-chan/jiesheng-codec/actions/runs/52878337536/job/163700615783). The [UL](../../../examples/NEWNAS/schema/nas_newnas.proto#L56) and [DL](../../../examples/NEWNAS/schema/nas_newnas.proto#L185) EPD fields both reference ExtendedProtocolDiscriminator. The [imported file](../../../examples/NEWNAS/schema/nas_5gmm_common.proto) does not define it. Both source blobs match [the upstream entry](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_newnas.proto) and [its import](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_5gmm_common.proto) at b29c833f. The [5GSM file](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_5gsm_common.proto) defines the enum but is missing from the snapshot and the entry imports.

**Schema Defect → reject before Load.** There is no raw full descriptor hash, IR or plan. The [probe](../../../experiments/poc/phase3/check.py) requires both diagnostics and no descriptor output. In a temporary copy only, it imports the three enum values from the same revision through a minimal fixture. No v8 input participates. The snapshot maintainer must review the full same-version dependency and direct import, preserve provenance, and retest the original route after an authorized correction. Merely extending the include path cannot import a symbol.

## Witness only

libprotoc 35.1 / protobuf 7.37.1 yield descriptor SHA-256 `372d8d3d7e430bee6b98f7f223581501416885f8ff9b575b3cbd335a8c317b14` and serialized registry option SHA-256 `20d19036a647194d869f389f457012153315a22d8e9027d86b331c34fa49c85c`. The same [option checks](../nas/nas-schema-mapping.md#phase3-delta) preserve 37 payloads at 37 hosts. Of 496 registry IDs, eight are NEWNAS-specific. The other 488 are shared inventory, outside this witness. The entry source defines 28 fields across eight messages.

| SourceContract | CoreSyntax and proposed ProfilePlan | Scope or counterexample |
|---|---|---|
| §§3.1–3.2, UL/DL #1–4 | Direct. C2 with four C1 octets. EPD 7E, full 00, E1 or E2, Message ID. | A four-bit security header changes the boundary. Protected wrappers are excluded. |
| §3.3, UL #5–7 and DL #5–6 | Normalize four conditions to five C4 guards in both directions. Match by owner and field. | ID 1 permits capabilities and UL OS type. ID 2 permits AP. Permission alone never forces presence. |
| §§4.2–4.5, three single-byte IEs and AP | C3 bounds the value. AP tag 71 hex uses TLV-E. C6 consumes one or more entries to the parent end. | Each entry advances by 4 + L octets. A short tail cannot become a sibling. |
| §5.1, Entry #1–6 and Body #1–5 | C1 type, C3 two-octet length, C4 sibling key 256/512/768/4096 to intent/dialog/service/error, C2 body. Delegate only the value domain. C1 retains opaque bytes. | L counts 1 + 2 + 1 + 2 + payload octets. The payload ends with the entry. No callback or reassembly is inferred. |

Size probes use half-open octet offsets relative to the AP value. For lengths 7 and 8 the two payload spans are [10,11) and [21,23). Parent size 22 fails. L = 5 cannot hold the fixed body. One entry fits at most 65,525 payload octets in the two-octet outer length. This is a capacity bound. Key 257 falls outside this witness.

The profile reviewer still needs independent evidence for OI-01 through OI-07 (presence, OS codes, flags, reassembly, empty payload, unknown IDs and maxima), unknown selectors, recovery and directional behavior. The compiler reviewer must check all nested references, reverse coverage, error order and budget before accepting any plan. Neither the fixture nor the size projections establish executable conformance.
