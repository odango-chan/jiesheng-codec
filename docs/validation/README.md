# Protocol and Runtime Validation

**Status:** VALIDATION PLAN · evidence maturity is tracked per target.

This directory records how concrete protocol instances and runtime behavior are checked against the generic design. It does not define generic Codec semantics and it is not the formal proof framework.

| Target | Scope | Current location/status |
|---|---|---|
| NAS | Pinned Schema mapping, framing facts, rule readiness, protocol conformance evidence | [nas/](nas/README.md) |
| NEWNAS | Independent Schema-contract and lowering/conformance check | [newnas/](newnas/README.md) · pinned snapshot and v0.5 RC1 candidate checked separately, instance acceptance pending |
| PFCP | Independent second-protocol inventory and generic reuse/gap analysis | [pfcp/](pfcp/README.md) · not yet started |
| Runtime | Rust implementation tests, resource behavior, and performance evidence after implementation is authorized | [runtime/](runtime/README.md) · no production runtime yet |

<a id="phase3-review"></a>

## Phase 3 · Joint review

[Issue #7](https://github.com/odango-chan/jiesheng-codec/issues/7) · [Draft #39](https://github.com/odango-chan/jiesheng-codec/pull/39). **Freeze proposal only.** Retain the pinned inputs, restricted A4 comparisons and finite Python evidence. Full instance acceptance and phase exit remain open. Keep M–U1 and #28 identities. Recheck changes against their affected paths.

| Existing exit criterion | Status and owner |
|---|---|
| Bidirectional wire coverage | Partial. [NAS](nas/nas-schema-mapping.md#nas-acceptance) and [NEWNAS](newnas/newnas-schema-mapping.md#a4-acceptance) reviewers own missing independent requirements and approval of restricted domains. |
| Option retention or rejection | Both fixed inputs passed option checks and [atomic rejection in Python](nas/nas-schema-mapping.md#atomic-snapshot). Production parsing remains open. |
| Source, IR and plan witnesses | [NAS](nas/nas-schema-mapping.md#guarded-review) and [NEWNAS](newnas/newnas-schema-mapping.md#guarded-review) cover declaration IR, guards, structural charges and selected compositions. Full executable plans and all-path resource preservation remain open. |
| Open items and evidence owners | Protocol owners decide conflicts. Delegate and integration owners supply value vectors, peer captures and reassembly evidence. See the two A4 reviews. |
| Matrices, gaps and provenance | Retain the linked mappings, [pins](../../experiments/poc/phase3/pins.json) and per-run source and plan artifacts. Remaining omissions follow the coverage row. |

**Exit review.** [IPHC and ECS](nas/nas-schema-mapping.md#tail-acceptance) now have separate receive and send decisions. #7 stays open pending full admission and execution evidence, approval of restricted domains and interoperability evidence.

## Boundary

- Protocol input snapshots belong under `examples/`.
- Protocol-specific validation plans, matrices, reports, extracted inventories, and schema/grammar analysis belong here. This includes the migrated NAS inventory under `docs/validation/nas/inventory/` and grammar records under `docs/validation/nas/grammar/`.
- Generic constructor semantics belong under `docs/design/generic-codec/`.
- Mathematical proof goals and formal proof evidence belong under `docs/verification/formal/`. Protocol-specific NAS inventories and grammar mapping are validation inputs under `docs/validation/nas/`.

A Schema structural check, a runtime test, and a formal proof are different evidence types. Never report one as another.
