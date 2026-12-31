# Protocol and Runtime Validation

**Accepted scopes.** [#7](#phase3-review) covers NAS and NEWNAS mappings, [#8](../engineering/profiles/pfcp/pfcp-schema-mapping.md#exit-review) covers PFCP reuse and [#46](../engineering/profiles/ngap/architecture-assessment.md) covers architectural feasibility. [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) froze Language V1. Full protocol interoperability and batch B remain open.

Use this register to find the evidence for each protocol instance and for runtime behavior. It does not define generic Codec semantics and it is not the formal proof framework.

| Target | Scope | Current location/status |
|---|---|---|
| NAS | Pinned Schema mapping, framing facts, rule readiness, protocol conformance evidence | [nas/](nas/README.md) |
| NEWNAS | Independent Schema-contract and lowering/conformance check | [newnas/](newnas/README.md) · pinned snapshot and v0.5 RC1 candidate checked separately, single-message structure accepted |
| PFCP | Independent second-protocol inventory and generic reuse/gap analysis | [pfcp/](../engineering/profiles/pfcp/README.md) · [#8 accepted in scope](../engineering/profiles/pfcp/pfcp-schema-mapping.md#exit-review) |
| NGAP | ASN.1 and PER architecture challenge, no protocol integration | [#46 accepted architecture assessment](../engineering/profiles/ngap/architecture-assessment.md) |
| Runtime | Rust implementation tests, resource behavior, and performance evidence after implementation is authorized | [runtime/](../engineering/validation/runtime/README.md) · no production runtime yet |

<a id="phase3-review"></a>

## Phase 3 · Final exit review

[Issue #7](https://github.com/odango-chan/jiesheng-codec/issues/7) · [#39](https://github.com/odango-chan/jiesheng-codec/pull/39) · [dev a3561bf5](https://github.com/odango-chan/jiesheng-codec/commit/a3561bf5e01bfa77fcb71779a4722d547c0aeb0c) · **Accepted within scope. #7 is closed.** The five criteria below apply to the NAS and NEWNAS support lists. The lists preserve the recommendations at merge. Full conformance and overall engineering sign-off remain separate.

| Original #7 criterion | Finding | Evidence and remaining action |
|---|---|---|
| 1 · Bidirectional wire trace | Met within scope | [NAS](nas/nas-schema-mapping.md#phase3-exit) covers 1,930 fields, 5,955 paths and 833 rules. [NEWNAS](newnas/newnas-schema-mapping.md#phase3-exit) covers 28 fields, 70 paths and 8 local rules. Total 6,025 declaration paths. Retain 488 imports for identity only. |
| 2 · Unknown options | Met within scope | Each version has separate [raw spans and Python rejection evidence](nas/nas-schema-mapping.md#atomic-snapshot). Reject unclassified options. Never borrow extension definitions across versions. |
| 3 · Real positive and negative witnesses | Representative coverage met | [ABBA, QoS](nas/nas-schema-mapping.md#phase3-witness) and [AP](newnas/newnas-schema-mapping.md#phase3-witness) witness sharing, conditions, repetition, nesting, lengths, counts and delegation boundaries. [P03](nas/nas-schema-mapping.md#phase3-exit) covers the Placement anchor and failure point. |
| 4 · Open items and evidence owners | Tracking met | Both instance reviews assign protocol, compilation, delegate and integration responsibilities with limits, evidence and status. External acceptance retains its original status. |
| 5 · Matrix, gaps and provenance | Deliverables met | Retain [input digests](../../experiments/poc/phase3/pins.json), both mappings and gap tables. #39 links source spans, candidate digests and plan artifacts by commit. Keep original defects distinct from candidate repairs. |

**How to verify.** Follow the [check](../../experiments/poc/phase3/support_scope.py) in the same Actions run. Read `support` in `scope-review.json` from `phase3-NAS-RC1` or `phase3-NEWNAS`. Check the separate fixed and candidate digests first.

1. Start from independent clauses and find send and receive dispositions and sites under `obligations`. NAS also uses `origins` for 669 original coordinates plus receive-only #100 and `rule_origins` for 2,148 existing pairs. NEWNAS preserves each original OI status.
2. Join owner and field under `fields` to the pinned file, PB number and extension number in `source-spans.json` from `phase3-NAS` or `phase3-NEWNAS`. Compare expanded candidate facts with IR, node, group, arm and parameter indices in `declaration-plan.json`. Resolve rules by `rule_index` in that plan only. Indices cannot cross commits.
3. Follow calls from plan entries back to every field path. Nested fields inherit a message site or standalone entry. No declaration orphans or missing in-scope backreferences remain. Each profile rejects three mutations involving a wrong parameter, a missing obligation link and a wrong delegate. Count paths, clauses and executions separately. Structural reachability cannot establish runtime availability. Equal inventories cannot rule out shared omissions.

**Review boundary.** Reuse the independently reviewed clauses and counterexamples in M–U1, #28 and #39. Complete only the missing links. This verdict excludes actual execution, delegate semantics and cross-message procedures. Revisit affected items only on version, binding or scope changes or a counterexample.

**Before design sign-off.** #7 checks the design and representative witnesses for A5 admission and both A6 preservation steps. Guard availability, boundaries, error order, recovery, charging and failure atomicity need definite contracts. The 18,075 structural traces and 192,264 refusal thresholds in [NAS](nas/nas-schema-mapping.md#guarded-review) and [NEWNAS](newnas/newnas-schema-mapping.md#guarded-review) support only their projections. Use the [protocol roadmap](../protocol-roadmap.md) for deferred work and the [engineering register](../engineering/README.md) for current authority.

**Later acceptance.** Verify the selected parser, actual compilation and execution, recovery at arbitrary repetition and depth, rereads, delegate reservation and settlement, diagnostics, first error and every budget prefix during implementation. Track A7 Rust and A8 Python under #31. Verify peers, external value domains and procedures during interoperability testing. Revisit affected A4–A6 findings if evidence changes accepted bytes or outcomes.

## Boundary

- Protocol input snapshots belong under `examples/`.
- Use the location in the target row above for validation plans, matrices, reports, inventories and schema analysis. NAS and NEWNAS stay here. PFCP and NGAP use their respective engineering profile directories. Runtime evidence goes under engineering/validation/runtime. The [NAS inventory](nas/inventory/README.md) links the [54 archived worksheets](../engineering/archive/nas-workbook/README.md). The [grammar evidence](nas/grammar/README.md) remains separate.
- [Semantic Contracts](../design/schema/semantic-contracts.md) owns constructor behavior. The [matrix](../design/generic-codec/grammar-coverage.md#support) records coverage.
- Mathematical proof goals and formal proof evidence belong under `docs/verification/formal/`. Protocol-specific NAS inventories and grammar mapping are validation inputs under `docs/validation/nas/`.

A Schema structural check, a runtime test, and a formal proof are different evidence types. Never report one as another.
