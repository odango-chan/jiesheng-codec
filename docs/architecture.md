# Jiesheng Codec — Architecture

**Status:** design baseline, pending review  
**Date:** 2026-12-28  
**Scope:** protocol-neutral Rust Codec; NAS first, PFCP second

## 1. Objective

Jiesheng is a generic binary Codec engine driven by a protocol description. It loads a supported description, decodes wire bytes into structured values, and encodes structured values into protocol wire bytes.

The core must not know NAS/PFCP message names or protocol-specific field identities. It knows generic constructs and their parameters. Protocol adapters map standards and protocol metadata into those constructs.

The success criterion is that adding a message which uses only already-supported constructs requires a correct Schema/Descriptor instance and conformance evidence—not a new engine implementation or a fresh proof of the engine.

## 2. Design principles

1. Protocol-neutral core; no message-specific branches.
2. Standards and independently reviewed Schema contracts define correctness; neither Go nor Rust output does.
3. Encode and Decode have separate specifications and may be asymmetric.
4. Load checks static properties and compiles an immutable plan; per-call state belongs to Decode/Encode.
5. Ambiguous boundaries, unsupported required constructs, and unresolved references fail closed.
6. Every field, nested container, repeated item, delegated payload, and message has an explicit region and consumption rule.
7. Prove generic constructs and composition once; validate protocol descriptors against those contracts.
8. Microbenchmarks are feasibility signals; only equivalent real protocol workloads support end-to-end comparisons.

## 3. Public lifecycle

### Load

Input: Protobuf DescriptorSet plus versioned typed custom options/registry metadata required by the selected protocol profile.

Output: immutable validated execution plan or typed load error.

Load preserves field identity, type, presence, ordering, and wire-affecting metadata; resolves static references/scopes; compiles layouts, conditions, length/count rules, dispatch and Placement plans; rejects contradictions, ambiguity, incompleteness, and unsupported required constructs; records profile and contract versions. It must not silently drop unknown metadata that can affect wire semantics.

### Decode

Input: immutable plan, bounded wire input, explicit call context required by contract, and resource budget.

Output: structured value plus contractually observable consumption/retention information, or typed error.

Decode reads only within the current parent boundary; distinguishes absent, zero, unknown, and malformed; applies receive-side conditions; preserves repeated ordering; rejects ambiguous framing and truncated required content; and never infers optional presence merely from remaining bytes.

### Encode

Input: immutable plan, structured value, explicit call context required by contract, and resource budget.

Output: protocol wire bytes or typed error.

Encode independently enforces send-side admissibility; writes only authorized regions; calculates lengths/counts consistently; preserves required order/reserved bits/canonicalization; and never returns partial output as a successful message.

There is no separate public Parse or Validate operation. Static checks belong to Load; value/input-dependent checks belong to Decode or Encode.

## 4. Logical component model

| Component | Responsibility |
|---|---|
| Descriptor frontend | Read Protobuf descriptors and custom options without semantic loss |
| Contract normalizer | Convert source metadata into protocol-neutral CoreSyntax |
| Load checker | Well-formedness, support, references, ambiguity, static bounds |
| Plan compiler | Immutable plans and precomputed dispatch/Placement information |
| Wire primitives | Checked bit/byte access, offsets, lengths, bounded cursors |
| Layout interpreter | Sequence, fixed/variable fields, choice, repeated and nested regions |
| Rule engine | Conditions, presence, counts, length derivation, scoped references |
| Protocol profile | Standard-derived protocol metadata and explicit external contracts |
| Value bridge | Normalized values and Protobuf dynamic messages |
| Error/resource layer | Typed errors, progress, budget accounting, safe termination |

These are responsibility boundaries, not a requirement to create one Rust crate per component. A single crate is preferred initially unless dependency direction or build isolation requires a workspace.

## 5. Source description and execution plan

Let S be the source DescriptorSet plus custom contract metadata, and D the normalized execution plan. The compiler must provide traceability:
- every wire-relevant source field maps to a stable field identity;
- every wire-affecting option is represented in D or causes Load failure;
- source ordering, presence, oneof membership, and nested ownership are preserved;
- every plan node carries source provenance;
- unsupported rules are never silently weakened.

Do not introduce a second free-form DSL by default. First determine whether Protobuf descriptors plus typed custom options can express each required construct unambiguously. Add syntax only after documenting a real semantic gap and alternatives.

## 6. State and execution boundaries

The engine is stateless across calls. A call may hold cursor and parent end, current message/field instance, repeated index, decoded values available to conditions, lexical scope, bounded write set/output, and resource counters.

No previous-call protocol history is implicit. If a protocol decision depends on session history, the caller supplies the required fact or handles it outside the Codec.

A child layout cannot cross its parent boundary. Returning from a child restores parent scope and cursor contract. Repeated execution requires a strict progress measure such as remaining count or bounded bytes.

## 7. Protocol adapters

**NAS first.** NAS exercises bit-level headers, shared octets, IE framing, conditional presence, oneof/discriminator, length/count derivation, nested/repeated structures, Placement, security wrappers, and directional rules. Its adapter maps applicable 3GPP semantics and versioned NAS options into generic constructs; it does not add a NAS parser to the core.

**PFCP second.** PFCP independently maps its message framing, IE types/lengths, grouped/repeated IEs, conditional rules, and protocol-specific semantics. It reuses a generic theorem only where construct semantics and assumptions are identical. NAS field constraints and descriptor facts do not transfer.

## 8. Go reference boundary

The Go implementation in odango-chan/nas-codec is used to inspect existing behavior, discover edge cases, reuse regression vectors, run differential tests, and compare equivalent performance workloads.

It is not used to define EncSpec/DecSpec, decide protocol meaning against standards, justify Go-specific abstractions, or turn matching outputs into proof.

Disagreements are triaged against standards, independently reviewed Schema metadata, and explicit golden expectations. The result may require changing Rust, Go, or Schema.

## 9. Support evidence

For each construct, report separately: protocol clause; source expressibility; Load behavior; Decode; Encode; independent semantics; Lean theorem; Rust refinement; positive/negative/boundary/differential tests. A code branch or enum variant alone does not mean supported. Unsupported forms are listed and rejected.

## 10. Current status

The repository contains the first measurement POC. Production Rust architecture, complete source contract, formal semantics, and protocol adapters are design work, not implemented features. The initial benchmark is not evidence of end-to-end NAS performance.

## 11. Design-to-implementation synchronization

The architecture and Rust implementation are a single traceable contract, not independent descriptions. A semantic change must update the relevant design section and formal obligation before or in the same PR as the Rust implementation. Each requirement/constructor must map to its source Schema option, CoreSyntax semantics, Lean obligation, Rust module/function, and tests in one traceability ledger.

If the implementation and design disagree, do not assume the implementation is correct. Resolve the conflict against the protocol standard and accepted source contract, update the formal model independently, then align Rust and tests. Code-only changes are acceptable only for demonstrated behavior-preserving refactors. Every PR must state the affected requirement IDs, document sections, exact Rust paths, proof/test evidence, and compatibility decision. See [Formal Verification Agent instructions](../formal-verification/AGENT.md) §12.


## 12. Engineering acceptance clarification

The generic architecture is not considered complete merely because the layers are named. The current acceptance gate is a logically consistent and implementable contract: source Schema mapping, normalized-plan semantics, constructor state transitions, failure/boundary behavior, composition, Rust API mapping, and executable tests. Lean theorem development is optional future assurance, not a prerequisite for the first bounded Rust implementation slices.
