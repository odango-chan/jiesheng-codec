# Protocol and Runtime Validation

**Status:** VALIDATION PLAN · evidence maturity is tracked per target.

This directory records how concrete protocol instances and runtime behavior are checked against the generic design. It does not define generic Codec semantics and it is not the formal proof framework.

| Target | Scope | Current location/status |
|---|---|---|
| NAS | Pinned Schema mapping, framing facts, rule readiness, protocol conformance evidence | [nas/](nas/README.md) |
| NEWNAS | Independent Schema-contract and lowering/conformance check | [newnas/](newnas/README.md) · plan not yet populated with results |
| PFCP | Independent second-protocol inventory and generic reuse/gap analysis | [pfcp/](pfcp/README.md) · not yet started |
| Runtime | Rust implementation tests, resource behavior, and performance evidence after implementation is authorized | [runtime/](runtime/README.md) · no production runtime yet |

## Boundary

- Protocol input snapshots belong under `examples/`.
- Protocol-specific validation plans, matrices, reports, and results belong here.
- Generic constructor semantics belong under `docs/design/generic-codec/`.
- Mathematical proof goals and proof evidence belong under `docs/verification/formal/` and `references/formal-verification/`, respectively.

A Schema structural check, a runtime test, and a formal proof are different evidence types. Never report one as another.
