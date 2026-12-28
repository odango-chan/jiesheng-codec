# Formal Verification Traceability Ledger

**Status:** initial audit baseline; not an acceptance record  
**Last reconciled:** 2026-12-28  
**Authority:** this is the single cross-artifact requirement/theorem ledger required by formal-verification/AGENT.md. Extend this file; do not create parallel T0–T8/F01–F08 trackers.

## 1. Evidence baseline

- Jiesheng design PR: [#1](https://github.com/odango-chan/jiesheng-codec/pull/1), Draft/Open, unmerged.
- NAS proof consolidation: [nas-codec PR #152](https://github.com/odango-chan/nas-codec/pull/152), Draft/Open, unmerged.
- Consolidated proof branch: `integration/formal-codec-proof-consolidated-20261226`.
- Exact-head evidence recorded in PR #152 discussion: head `e87ce8adf53550152b2f3858e69aecd599a373fd`; Lean [run 51928956242](https://github.com/odango-chan/nas-codec/actions/runs/51928956242) SUCCESS; Go [run 51928956250](https://github.com/odango-chan/nas-codec/actions/runs/51928956250) SUCCESS.
- The CI result proves the listed Lean modules build and the registered theorem audit passes. It does not discharge the placeholder semantic predicates or establish Rust refinement.
- Jiesheng has no production Rust Codec implementation at this baseline. Every Rust mapping is therefore NOT_IMPLEMENTED unless a later exact source path is recorded.

## 2. Obligation ledger

| ID | Obligation / intended claim | Design source | Legacy mapping (provisional) | Existing Lean evidence | Rust target | Current status |
|---|---|---|---|---|---|---|
| T0 | Load fidelity and completeness: accepted DescriptorSet/custom options preserve meaning in immutable normalized plan | docs/schema-contract.md §§1–8; docs/formal-verification.md §§2, 3 | F06 candidate; confirm against theorem inventory | No source DescriptorSet model, Load relation, or source-to-plan preservation theorem identified in audited CodecModel | descriptor / contract / load — NOT_IMPLEMENTED | BLOCKED — semantic bridge absent |
| T1 | Well-formedness, support classification, and fail-closed rejection | docs/schema-contract.md §§2–8; docs/formal-verification.md §§3–5 | F06 candidate; confirm exact mapping | CodecModel WF/support predicates are placeholders; existing registry/validation lemmas are abstract and not yet cross-mapped | load / error — NOT_IMPLEMENTED | BLOCKED — no non-vacuous unified contract |
| T2 | Primitive reads/writes, bit/byte order, bounds, cursor and neighboring-bit preservation | docs/formal-verification.md §5; docs/rust-runtime.md §§2–4 | F01 candidate | Abstract bit/byte, field, ByteArray, and Go-like byte-loop theorems exist in NAS Lean chain; exact theorem inventory and assumptions still need crosswalk | wire — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only; no Rust refinement |
| T3 | Layout composition, regions, sequence, choice, repeated/nested layout and Placement | docs/schema-contract.md §§2, 4–6; docs/formal-verification.md §§3, 5 | F03/F05/F06 candidates | Abstract append, field-list, Placement, scope, and selected CIoT lemmas exist; complete constructor composition not established | layout / placement — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only |
| T4 | Conditions, presence, references, lengths/counts and scope interpretation | docs/schema-contract.md §§3–4; docs/formal-verification.md §§3, 5 | F02/F04/F05 candidates | Abstract condition/presence, length/count, readiness and scope lemmas exist; unified semantics and all assumptions not reconciled | rules / value — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only |
| T5 | Decode soundness/completeness and required rejection behavior | docs/formal-verification.md §§2–4 | F02/F04/F06/F07/F08 candidates | CodecModel DecSpec is True; ModelDecode is an always-rejecting stub; no non-vacuous top-level Decode contract | decode — NOT_IMPLEMENTED | BLOCKED — no semantic model theorem |
| T6 | Encode soundness/completeness and prohibited-value rejection | docs/formal-verification.md §§2–4 | F02/F04/F06/F07/F08 candidates | CodecModel EncSpec is True; ModelEncode is an always-rejecting stub; no non-vacuous top-level Encode contract | encode — NOT_IMPLEMENTED | BLOCKED — no semantic model theorem |
| T7 | Conditional round-trip and canonicalization only on justified compatible domains | docs/formal-verification.md §§3–4 | F07 candidate | Selected abstract round-trip lemmas exist; no whole-plan theorem tied to independent EncSpec/DecSpec and normalization | encode / decode — NOT_IMPLEMENTED | BLOCKED — top-level domain and normalization absent |
| T8 | Rust refinement, safety, error mapping, resource bounds and termination | docs/rust-runtime.md §§1–6; docs/formal-verification.md §§4, 7–8 | F01/F02/F08 candidates | CodecModel refinement/error/resource predicates are placeholders; NAS proof assets model Go-oriented paths, not Rust | all runtime modules — NOT_IMPLEMENTED | NOT_STARTED / BLOCKED — Rust runtime and refinement absent |

**Important:** the F01–F08 mapping above is provisional. It is a navigation hypothesis, not a reconciled mapping or proof-completion status. Do not use it to claim any F-unit is closed.

## 3. Audit findings mapped to obligations

| Finding | Severity | Main affected obligations | Closure condition |
|---|---|---|---|
| FV-AUD-001 — placeholder semantics | BLOCKER | T0, T1, T5, T6, T8 | Non-vacuous independent specifications and successful/invalid vertical-slice theorems |
| FV-AUD-002 — missing source-to-plan preservation | BLOCKER | T0, T1 | DescriptorSet model, Load relation, preservation theorem, negative descriptors |
| FV-AUD-003 — empty Rust refinement | BLOCKER | T8 | Exact Rust representation relation and refinement theorems |
| FV-AUD-004 — weak value/wire domains | HIGH | T2–T5, T7 | Typed bounded bytes/values/presence/identity and well-formed contexts |
| FV-AUD-005 — rejection behavior unspecified | HIGH | T1, T5, T6, T8 | Must-accept/must-reject domains, stage/error contract and rejection proofs |
| FV-AUD-006 — resource/termination placeholders | HIGH | T3, T4, T8 | Constructor cost/progress semantics, composition and runtime refinement |
| FV-AUD-007 — constructor semantics incomplete | HIGH | T1–T7 | Closed grammar, evaluator relations, per-constructor Encode/Decode/failure/cost rules |
| FV-AUD-008 — missing T/F crosswalk | HIGH | T0–T8 | Exact theorem/module/assumption/commit inventory and reconciled F-unit mapping |
| FV-AUD-009 — Go/Rust migration boundary | MEDIUM | T0, T5, T6, T8 | Exact baseline and API/behavior compatibility matrix |
| FV-AUD-010 — trust boundary incomplete | MEDIUM | T0, T8 | Reviewed TCB and axiom/toolchain policy |

## 4. Mandatory row update rules

For every status change, include:
- exact repository, branch, commit SHA, and PR;
- exact design document section and Schema/standard version;
- exact Lean theorem/module and all assumptions, or an explicit NOT_MODELED;
- exact Rust module/type/function and commit, or NOT_IMPLEMENTED;
- exact positive, negative, boundary, malformed, and resource test IDs as applicable;
- exact CI run IDs and conclusions;
- reviewer and review date;
- counterexample or linked finding if blocked.

A CI run on a different SHA does not update the current row. A proof in an abstract model does not change the Rust status. A new message using existing constructors updates protocol-conformance evidence only; it does not create a new generic-engine proof obligation unless it introduces a new construct or changes semantics.

## 5. Immediate next actions

1. Reconcile the exact F01–F08 theorem inventory against the PR #152 consolidated head and its source PR ancestry.
2. Close the design of typed source/value/wire domains and the CoreSyntax constructor inventory.
3. Replace placeholder Load/WF/support semantics and define the DescriptorSet-to-plan relation.
4. Define independent non-vacuous EncSpec, DecSpec, RejectSpec, and ResourceSpec.
5. Only after the design gate is reviewed, implement a small Rust vertical slice and prove its refinement.

No action in this ledger authorizes merging, releasing, modifying NAS Go/Schema, or starting a production Rust implementation.
