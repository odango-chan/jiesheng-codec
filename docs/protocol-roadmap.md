# Protocol Roadmap — NAS First, PFCP Second

[English](protocol-roadmap.md) · [简体中文](protocol-roadmap.zh-CN.md)

**Status:** design baseline, pending review  
**Date:** 2026-12-28

## 1. Why this order

NAS is first because existing Schema, Go Codec, corpus, regression vectors, and formal-analysis work provide a substantial reference set. PFCP is second because it tests whether the generic engine supports a materially different protocol without NAS assumptions.

The engine is not NAS-shaped. Generic constructs are defined from reusable wire semantics; each protocol mapping is independently derived from its standards.

## 2. NAS phase

Inputs:
- the full NAS Protobuf Schema snapshot under `examples/NAS/`, copied from source commit 73b5a7cba27c92217933cec87d414cf408812888;
- applicable 3GPP NAS and lower-layer framing clauses;
- real and synthetic golden vectors with provenance/licensing;
- historical Go behavior and regression evidence, which are not required to read or validate the local Schema examples.

Start from the existing Schema. Do not rebuild the NAS model. Audit its 58 message definitions, 177 IE definitions, 833 rule registry entries, typed custom options, DescriptorSet, and existing conformance/readiness evidence. Map the existing metadata into generic CoreSyntax before proposing changes. Inventory message dispatch/headers, bit fields/shared octets, V/LV/TV/TLV/TLV-E and applicable extensions, fixed/variable values, optional/conditional presence, oneof/discriminator, length/count derivation, repeated/nested structures, Placement/anchors/trailers, security/delegated payload boundaries, direction-specific rules, and unknown/reserved/unsupported values.

For every existing Schema option and rule kind, report source expressibility, normalization, Load, Decode, Encode, rejection/resource semantics, design status, and evidence. Schema First starts with wire semantics and checks the source against them. Propose source corrections for errors, ambiguity, competing definitions and missing executable boundaries. Record the defect and migration impact even when Load can work around it. Preserve compatibility only if the corrected semantics permit it. Do not change the pinned local Schema snapshot merely to fit a preferred Rust model. A message is not fully supported if any reachable required path is unsupported or tested in only one direction.

### Representative design examples

Choose examples from the existing real DescriptorSet after inventory. Use them to validate the complete design. These examples do not authorize implementation before the whole-design gate. They must include:
- standards-derived field expectations independent of Go;
- field-by-field Decode assertions, not only Decode→Encode;
- Encode byte assertions;
- round-trip where justified;
- malformed/truncated/boundary cases;
- exact consumed-end and parent-boundary checks;
- optional Lean construct/lemma mapping;
- Rust/Go differential replay as supplementary evidence.

### NAS acceptance

Accept the declared scope only when required constructs are expressible; Load accepts valid descriptors and rejects invalid/unsupported ones; Decode and Encode independently meet specifications; declared message paths have execution coverage; clauses and field metadata are independently reviewed; correctness claims are limited to the actual independent design and conformance evidence; corpus and synthetic tests have no unexplained differences.

A full inventory of 58 messages is adapter conformance, not 58 separate proofs of the generic engine.

## 3. PFCP phase

Complete the PFCP preliminary inventory and reuse/gap analysis during the whole-design phase. Start PFCP adapter implementation only after the whole generic design is accepted and the NAS generic engine boundaries are stable.

Independently identify PFCP version and normative clauses; inventory message headers/types, IE type/length framing, grouped/repeated/conditional IEs and vendor extensions; map fields to Protobuf values/custom metadata; identify reusable CoreSyntax constructs and genuine gaps; create PFCP golden vectors and independent field assertions.

Reuse generic bit/byte, bounded-region, sequence, repetition, nested-scope, choice, and engine theorems only where assumptions match. Do not reuse NAS field constraints, dispatch tables, condition/presence facts, descriptor conformance, or NAS-specific external-context assumptions.

If PFCP needs a new generic construct, define and review it before implementation. Optional formal proofs may follow.

## 4. Scope exclusions

NGAP, GTP, SBI, and other protocols are not delivery targets in this phase. They must not expand committed scope before NAS and PFCP establish the architecture.

## 5. Milestones

| Milestone | Deliverable | Exit condition |
|---|---|---|
| R0 | Generic architecture/contract | Reviewed boundaries and non-goals |
| R1 | CoreSyntax and WF model | Typed grammar, independent semantics, rejection matrix |
| R2 | Existing NAS Schema mapping | Complete option/rule-to-CoreSyntax inventory, lossless normalization decisions, gaps and explicit unsupported set |
| R3 | Whole generic design | Complete constructors, composition, independent semantics, Rust contracts, NAS mapping, PFCP reuse analysis, and independent overall review; Owner acceptance and design freeze |
| R4 | Rust generic engine | Implement the frozen protocol-neutral design with tests and refinement evidence |
| R5 | NAS conformance | Existing full NAS DescriptorSet, independent field/byte assertions, Decode/Encode coverage, and explicit unsupported set |
| R6 | PFCP adapter/conformance | Independent PFCP mapping, reuse report, and any justified generic-design amendments |

Each milestone closes with a reviewable artifact, exact commit, tests, known limitations, and a decision to proceed, revise, or block. Code compilation alone does not close a milestone.

## 6. NAS Schema change-control rule

The full NAS Schema already exists. The NAS roadmap is therefore a Schema-to-engine mapping and conformance task, not a new Schema authoring task.

The local design baseline is `examples/NAS/`, copied from source commit 73b5a7cba27c92217933cec87d414cf408812888, Schema 2.4.0, Registry v8. Provenance and current limitations are recorded in `examples/README.md` and the Schema Contract.

Do not modify the pinned local source snapshot while the generic design is being completed. First produce the complete mapping and gap report. If a Schema correction is necessary, propose it separately, justify the smallest possible change, and review an explicit snapshot refresh. A generic-engine design gap must not be disguised as a Schema gap.
