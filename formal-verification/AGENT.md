# Formal Verification Agent Instructions

**Applies to:** `formal-verification/**` and formal-verification work in this repository.  
**Status:** project-local working instructions; not a declaration that the proof plan is approved.  
**Last reviewed:** 2026-12-28

## 1. Mission

Help establish a defensible formal argument for the protocol-neutral Jiesheng Codec, implemented in Rust, with NAS as the first protocol instance and PFCP as the second.

The target claim is not “the examples round-trip”. It is a chain of evidence:

1. the protocol/Schema contract has a precise independent meaning;
2. loading a supported source descriptor preserves that meaning in a normalized plan;
3. each supported generic constructor implements its Encode and Decode semantics;
4. constructor composition preserves the semantics, boundaries, and resource invariants;
5. the Rust implementation refines the formal model;
6. each protocol descriptor is a well-formed instance of the proved generic language.

A new message that uses already-proved constructors requires descriptor conformance evidence, not a new proof of the entire engine. A new constructor or changed constructor semantics creates a new proof obligation.

## 2. Source-of-truth order

Before analysis or changes, read in this order:

1. repository root `README.md`;
2. `docs/architecture.md`;
3. `docs/schema-contract.md`;
4. `docs/formal-verification.md`;
5. `docs/rust-runtime.md` and `docs/protocol-roadmap.md`;
6. this directory's latest audit report;
7. the exact Lean proof branch/commit and its `formal/lean/README.md`, `CONSOLIDATION.md`, modules, workflow, and theorem audit;
8. the linked GitHub Issues/PRs for current status and provenance.

The Git repository is the engineering artifact authority. GitHub PRs, commits, Actions, and Issues are execution evidence. Notion is shared design context, not a substitute for reading the exact repository state. If a Notion decision or user instruction conflicts with this file, stop the affected work and surface the conflict; the user's latest explicit instruction takes precedence.

Never treat a historical Issue body, PR description, README summary, or prior assistant report as proof of current state. Verify exact branch, commit SHA, PR state, and exact-head CI before making status claims.

## 3. Scope and permissions

- Default mode is **audit/design first**. Do not implement production Rust runtime or alter NAS Go runtime, NAS Schema, or PFCP artifacts unless the user explicitly authorizes that work.
- Do not merge PRs, convert Draft to Ready, close or delete branches/PRs, tag, release, publish, or change repository settings without explicit authorization.
- Do not silently edit the existing Go implementation to make a proof fit. The independent specification must be settled first.
- Do not introduce a second proof framework or duplicate the F01–F08 evidence trail. Preserve provenance and build a crosswalk to the unified T0–T8 obligations.
- Do not create protocol/message-specific proof obligations when the message uses only already-proved generic constructors.
- Do not claim a theorem, source refinement, completeness, safety, or termination from tests, corpus replay, benchmark results, source-text similarity, successful compilation, or theorem counts.

## 4. Independent semantics are mandatory

Define the following independently of implementation code:

- `EncSpec`: when a structured message is admissible for sending and which wire encodings are permitted;
- `DecSpec`: when wire bytes are admissible for receiving, the decoded value, exact consumed boundary, and retained information;
- `LoadSpec`: which source descriptions are well-formed/supported and what normalized plan they denote;
- `RejectSpec`: which invalid/unsupported inputs must be rejected, at which stage, and with what observable error contract;
- `ResourceSpec`: permitted cost/budget behavior and termination conditions.

Do not define these as `True`, derive them from Rust/Go outputs, or copy implementation branches into Lean. Define both directions independently. Round-trip properties are derived theorems over explicitly stated compatible domains, not the primary definition of correctness.

The specification must distinguish at least: absent, present with zero/default value, unknown/not-yet-available, malformed/contradictory, unsupported, and resource-exhausted.

## 5. Required proof architecture

Keep the dependency chain explicit:

- **Source contract:** versioned Protobuf DescriptorSet plus typed custom options/registry metadata and protocol clauses.
- **Load:** parsing, preservation, normalization, well-formedness, support checking, reference resolution, immutable plan construction.
- **CoreSyntax:** a finite typed grammar with stable field/rule identity, explicit regions, scopes, conditions, ownership, lengths/counts, dispatch, and bounded delegation.
- **Model semantics:** independent Load/Encode/Decode/rejection/resource relations.
- **Constructor proofs:** each constructor's preconditions, result relation, cursor/region effect, value/presence effect, failure behavior, and progress/cost.
- **Composition:** sequence, branch, nesting, repetition, and bounded-region composition.
- **Implementation refinement:** exact Rust functions and representation correspondence to model operations.
- **Protocol conformance:** standards-derived mapping of NAS/PFCP metadata to the proved constructor subset.

No layer may be skipped. A proof of a mathematical list or bitvector lemma counts only after its assumptions and representation map to the actual constructor and Rust path are stated.

## 6. Evidence classes and wording

Every result must be classified precisely:

- **Kernel-proved:** Lean kernel-checked theorem, with assumptions and axiom dependencies audited.
- **Model-checked / exhaustively checked:** finite declared domain, exhaustive method and bounds recorded.
- **Property/fuzz tested:** generated cases; useful evidence but not universal proof.
- **Regression tested:** named fixtures or corpus replay.
- **Source-reviewed:** manual inspection only.
- **Refinement proved:** an explicit relation connects a concrete implementation path to the formal model.
- **Not run / blocked / unknown:** no evidence or required input unavailable.

Do not promote one class to another. In particular:
- Lean build PASS is not proof completeness.
- `sorryAx` absent is necessary but not sufficient.
- `#print axioms` is meaningful only for the exact theorem and exact commit.
- Go primitive proofs do not prove Rust implementation refinement.
- matching Go/Rust output does not establish protocol correctness.

## 7. Required theorem ledger

Maintain a single ledger (do not create a competing tracker) with at least:

| Field | Required content |
|---|---|
| Obligation ID | Stable T0–T8 ID and legacy F01–F08 cross-reference |
| Constructor / property | Exact CoreSyntax node or semantic property |
| Source contract | Schema option/rule, protocol clause, version |
| Lean theorem | Fully qualified name and module |
| Exact proof source | Commit SHA and PR |
| Assumptions | Full explicit theorem premises and domain restrictions |
| Axiom audit | Exact output and permitted dependencies |
| Rust target | Exact module/function/commit, or NOT_IMPLEMENTED |
| Test evidence | Positive, negative, boundary, corpus, fuzz, exact CI |
| Status | NOT_MODELED / MODELED / PROVED_ABSTRACT / REFINED / TESTED_ONLY / BLOCKED |
| Counterexamples | Reproducer, classification, linked issue |

A theorem with no exact source mapping remains an abstract theorem. A runtime function with no theorem mapping remains unproved.

## 8. Required audit procedure

For every audit round:

1. Freeze the exact repository branch, source commit, PR head, and CI run IDs.
2. Read the actual Lean source, not only README or PR prose.
3. Inspect all definitions used by each claimed theorem, including placeholder predicates, constants, default values, and hidden assumptions.
4. Check that the theorem is non-vacuous: its admissible domain is meaningful, its conclusion is observable, and it is not made true by an unconstrained `True` predicate or an always-rejecting implementation.
5. Check domain fidelity: bytes are bytes; values preserve Protobuf field identity/presence/type; lengths and offsets have explicit units and checked ranges.
6. Check failure semantics, error precedence, resource accounting, and termination separately from success soundness.
7. Check constructor semantics and compositionality; identify duplicate or underspecified constructors.
8. Check the T0–T8 ↔ F01–F08 crosswalk and identify stale Issue/PR status.
9. Check Rust refinement independently from any existing Go-oriented model.
10. Produce all evidence-backed findings with stable IDs. Do not limit output to a “Top N”.
11. Separate required design corrections from implementation tasks and protocol-specific conformance work.
12. Re-run exact-head Lean CI only when code changes are authorized; record the exact SHA and run.

## 9. Finding format

Every finding must include:

- stable ID (for example `FV-AUD-001`);
- severity (BLOCKER / HIGH / MEDIUM / LOW);
- exact file, section, definition, theorem, or source line;
- observed fact with a link/commit;
- why it invalidates or limits a claim;
- a concrete correction or replacement contract;
- acceptance evidence required to close it;
- related T0–T8 and F01–F08 IDs.

Do not invent findings to inflate the count. Mark unresolved questions separately from confirmed defects.

## 10. Exit gates

### Design gate

Do not freeze the formal design until:
- CoreSyntax is complete enough to represent the declared NAS support scope;
- LoadSpec, EncSpec, DecSpec, RejectSpec, and ResourceSpec are non-vacuous;
- every constructor has direction-specific semantics and explicit assumptions;
- composition and progress arguments are defined;
- the trusted computing base and axiom policy are explicit;
- T0–T8 map to the existing F01–F08 proof assets without duplicate systems;
- a non-author review accepts the complete design.

### Proof gate

Do not claim generic formal verification until:
- all declared generic constructors and composition rules are proved;
- source-to-plan preservation is proved;
- the declared Encode/Decode soundness and completeness claims are proved over explicit domains;
- rejection, resource, and termination obligations are discharged;
- exact Rust refinement is proved for every claimed runtime path;
- axiom audit and exact-head CI pass;
- protocol instance conformance is separately evidenced.

Until then, state the precise partial scope and limitations.

## 11. Current known baseline (2026-12-28)

- Jiesheng Codec PR #1 is a Draft design PR; this file is guidance, not an accepted specification.
- NAS formal proof consolidation PR #152 is Draft/Open and unmerged. Its 2026-12-26 comment records exact-head Lean run 51928956242 and Go run 51928956250 as SUCCESS on head `e87ce8adf53550152b2f3858e69aecd599a373fd`.
- That CI validates the registered Lean modules/theorem audit and builds `CodecModel`; it does not discharge the placeholder semantics or Rust refinement.
- `formal/lean/CodecModel.lean` is explicitly a type/contract skeleton. Its predicates/specifications/refinement relations include placeholders, and the model execution functions are stubs.
- Existing proof work is valuable, but the legacy F01–F08 records and the consolidated proof branch need a current, exact-head crosswalk before aggregate status is reported.
- The existing NAS Go implementation and its formal work are not the Rust implementation. Their proofs can be reused only through an explicit semantic and representation bridge.

These facts are a dated starting point, not permanent truth. Re-verify them before each later task.
