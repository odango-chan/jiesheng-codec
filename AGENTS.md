# Repository Agent Instructions

This file is the main agent entry point for Jiesheng Codec. Keep it concise. It defines repository-wide invariants and routes work to the applicable local instructions.

## Project identity

Jiesheng Codec is a protocol-neutral, Schema-driven binary Codec engine implemented in Rust.

- Protocol order: NAS first, PFCP second.
- A full NAS Protobuf Schema already exists in odango-chan/ca-schemas. Use it as the first real design/conformance input. Do not rebuild NAS Schema.
- The existing Go implementation in `odango-chan/nas-codec` is reference evidence and a differential baseline. It is not the specification.
- Protobuf DescriptorSets describe structured values. They do not define NAS/PFCP wire encoding.
- The public lifecycle is Load / Decode / Encode. Do not introduce separate public Parse or Validate APIs without an explicit design decision.

## Current project phase: complete design before implementation

The project is in the generic design phase.

**Do not start or expand Rust implementation until the complete generic design has been completed, reconciled across documents, and accepted through an overall review.** A locally complete constructor, vertical slice, or chapter does not authorize implementation.

The design must cover:
- the full protocol-neutral constructor inventory and typed parameters;
- the semantics of each constructor in Load, Encode, Decode, rejection, and resource handling;
- constructor composition, nesting, scope, boundaries, cursor effects, and progress;
- source DescriptorSet/custom-option mapping into normalized CoreSyntax, starting from the pinned existing NAS Schema;
- a complete mapping and gap audit of the existing NAS Schema, with a strict minimal-change policy;
- the complete Rust-facing contract and error/resource behavior;
- NAS coverage as the first protocol instance and PFCP reuse/gap analysis;
- examples, counterexamples, acceptance criteria, and unresolved decisions.

Lean formalization is optional future assurance. It is not a prerequisite for completing the engineering design. Go behavior is reference evidence, not a substitute for independent semantics.

## Instruction routing

Read the narrowest applicable instructions before acting:

| Work | Required instructions |
|---|---|
| Any repository task | This file |
| Any documentation task under `docs/**` | `docs/AGENTS.md` |
| Formal-verification design, mathematical semantics, constructor contracts, or design review | `docs/design/formal-verification/AGENTS.md` |
| Historical proof evidence, theorem inventory, or traceability ledger | `docs/design/formal-verification/AGENTS.md` plus the relevant evidence file |

When instructions overlap, follow all applicable rules. The more specific file adds constraints; it does not silently override repository-wide invariants. The user's latest explicit instruction takes precedence.

## Engineering boundaries

- Keep the engine protocol-neutral. Do not add NAS/PFCP message-name branches to the generic core.
- Do not port Go line by line or preserve accidental Go abstractions.
- Derive protocol meaning from applicable standards and independently reviewed Schema metadata.
- New messages using already-designed constructors require descriptor conformance evidence, not a new engine implementation or a fresh proof of the engine.
- A genuinely new generic construct or changed semantic contract must be designed and reviewed before implementation.
- Do not change `nas-codec` or `ca-schemas` unless explicitly authorized.
- Audit the existing NAS Schema against wire requirements. Propose corrections for misleading or competing definitions even if Load can work around them. Do not alter it to accommodate an incomplete CoreSyntax proposal or a preferred Rust representation. Require a documented standards-based gap and the smallest justified correction.

## Change and evidence discipline

- Inspect the current branch, exact HEAD, PR state, and relevant files before reporting status.
- Keep design, Schema, implementation, and tests traceable. Do not make code the accidental source of semantic truth.
- Distinguish SPECIFIED, IMPLEMENTED, TESTED, PROVED, and ACCEPTED. They are not interchangeable.
- Do not claim CI, tests, proofs, or reviews passed without exact evidence.
- Do not merge, publish, release, tag, delete branches, or change repository settings without explicit authorization.
