# NEWNAS · Input closure and bounded mapping

**Phase 3 · #7 · same-revision dependency repaired, complete input compiled.** The [independent snapshot](../../../examples/README.md) remains 2.2.0 / v6. An [independent check](#reverse-v05) against the NewNAS v0.5 draft found two length defects and a selector coverage gap. A1 and A4 remain open.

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
| §§4.2–4.5, three single-byte v6 IEs and AP | C3 bounds the value. AP tag 71 hex uses TLV-E. C6 consumes one or more entries to the parent end. | Each entry advances by 4 + L octets. A short tail cannot become a sibling. |
| §5.1, Entry #1–6 and Body #1–5 | C1 type, C3 two-octet length, C4 sibling key 256/512/768/4096 to intent/dialog/service/error, C2 body. Delegate only the value domain. C1 retains opaque bytes. | L counts 1 + 2 + 1 + 2 + payload octets. The payload ends with the entry. No callback or reassembly is inferred. |

Size probes use half-open octet offsets relative to the AP value. For lengths 7 and 8 the two payload spans are [10,11) and [21,23). Parent size 22 fails. L = 5 cannot hold the fixed body. One entry fits at most 65,525 payload octets in the two-octet outer length. This is a capacity bound. Key 257 falls outside this witness.

<a id="reverse-v05"></a>

## Independent reverse checks against v0.5

Source: NewNAS protocol specification v0.5 Draft, revision 34 of 2026-12-15. Record only clause locations and differences. The restricted original stays outside the repository. Later versions cannot replace this baseline. The [probe](../../../experiments/poc/phase3/check.py) checks 28 fields in eight structures and nested offsets against v6 descriptors. The preceding table describes the snapshot.

| Source | v6 comparison and counterexample | Decision |
|---|---|---|
| §§3.1–3.4, 6.3 | Four defined direction and ID combinations. Each direction has 254 representable codes outside the two IDs. With all optional IEs absent the five guards cannot exclude unknown IDs. | Dispatch known messages separately. Reject duplicates at all five sites. Preserve send order. Unordered, unknown and mandatory cases remain under OI-01/06. Never inherit NAS duplicate recovery. |
| §§4.2–4.4 | Tag 10 selects UE or network capability by direction. The use, IE and inner value each fix size at one. The specification allows 1–255. OS Type at tag 18 does have size one. | Two Schema defects. Each direction loses 254 lengths. Minimal hex counterexample `10 02 00 01`. Keep bytes identity, use the TLV extent, remove the fixed inner bit width and update both upper bounds. An outer edit alone still rejects. |
| §§4.5, 5.1–5.3 | Three high-byte classes and exact error code 1000 classify 769 keys. Four exact arms miss 765 keys with a nonzero low byte. Hex 0102 survives PB round-trip but cannot select a current body. | Preserve all 16 bits during classification. Match the error code exactly. Class recognition grants no subtype send permission. The four keys support a restricted witness only. |
| §§5.4–5.5, 6–7 | An empty payload gives L=6 and a ten-octet entry. Verify empty spans and successors for all four arms. | Permission for empty payloads is unsettled in v0.5. Separate checks must cover error text, direction, procedure correlation and fragmentation. Opaque bytes cannot guarantee these. |

The corrected scope is a SourceContract comparison. Both v6 and upstream remain intact. Profile review must confirm capability ranges, class selection, duplicate handling and support under OI-01 through OI-07. Compiler review must cover nested references, first failure, budget and actual plans.
