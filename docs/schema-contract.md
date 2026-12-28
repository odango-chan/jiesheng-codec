# Schema Contract and Normalized Execution Plan

**Status:** design baseline, pending review  
**Date:** 2026-12-28

## 1. Source inputs

The initial source format is:
- Protobuf FileDescriptorSet for structured message/value definitions;
- versioned typed custom options for wire-specific metadata;
- protocol registry/descriptor metadata required to identify messages and rules;
- explicit protocol profile and contract version.

Protobuf field numbers are not protocol bit offsets or IE identifiers unless a protocol contract explicitly says so. Protobuf serialization is not NAS/PFCP wire encoding.

The frontend must preserve field identity/path, scalar/message/enum type, numeric constraints, explicit presence, optionality, repeated cardinality, oneof membership, meaningful declaration/layout order, custom options, and provenance (source file, message, field, rule ID, contract version, protocol clause).

If the descriptor API cannot expose a required custom option without loss, Load fails or the frontend is extended. It must not silently ignore the option.

## 2. Normalized CoreSyntax

The normalized plan uses a small typed set of generic constructors. This is a semantic inventory, not a commitment to a specific Rust enum layout.

| Family | Required concepts |
|---|---|
| Primitive | fixed-width bits, octets, bounded integers, byte sequences |
| Sequence | ordered steps and explicit end |
| Length | fixed, prefixed, derived, bounded child region |
| Count | fixed, field-derived, marker/end-bounded repetition |
| Choice | oneof/alternative selection and discriminator |
| Presence | mandatory, optional, conditional, direction-specific |
| Condition | typed predicates over explicitly available values/context |
| Scope | current instance, parent/ancestor, repeated instance identity |
| Placement | anchor, ordered segments, coordinate/boundary contract |
| Nested | child message/value layout with parent boundary |
| Delegation | bounded payload handoff with explicit contract |
| Dispatch | deterministic message/IE selection |

Do not add a constructor merely because a protocol has a special case. Add one only when it represents a reusable wire-semantic concept not expressible compositionally by existing constructors.

## 3. Conditions and presence

Distinguish field absent, field present with zero/default value, unknown because required context is missing, and malformed/contradictory.

Every condition declares a typed expression, dependencies, direction (send/receive/both), unavailable-dependency behavior, and the point at which dependencies are available. Unknown must not collapse to false. Forward dependencies require a specified safe pre-read, shadow value, or deferred check; otherwise Load rejects the plan.

Encode and Decode presence are specified independently and may differ where protocol rules differ.

## 4. Lengths, counts, and boundaries

Every rule defines unit, width/range, origin, prefix/header/trailer inclusion, enclosing boundary, overflow behavior, zero/max behavior, and whether terminal omission is allowed.

A nested region receives an explicit bounded region. It cannot read/write beyond its parent. Count- and marker-driven repetition require a strict progress argument. A repeated step that can succeed without consuming input or reducing a finite count must be rejected or otherwise bounded by a proved rule.

## 5. Placement

Placement relates a logical anchor to ordered wire segments; it is not permission to scan remaining bytes for a plausible trailer.

Load establishes unique anchor identity/boundary, complete branch mapping, exactly-once execution, segment order, field ownership/non-overlap, bounded segment lengths, Encode/Decode boundary correspondence, and fail-closed rejection.

Where existing Layout steps uniquely establish a boundary, compile it statically. Do not add explicit Anchor syntax until a legal layout is shown that cannot be represented unambiguously. Missing/ambiguous boundaries are Load errors, not runtime guesses.

## 6. Oneof and shared discriminator

Distinguish the structured value's selected alternative from the wire discriminator. Specify discriminator bits, shared-octet ownership, legal absent/zero alternatives, unknown alternative behavior, branch boundaries, Encode selection, and Decode selection/consumption.

Shared-octet ownership uses explicit bit ranges and bit order. Updating one range preserves all disjoint ranges.

## 7. Delegated payloads

Delegation is allowed only with a known handoff boundary. Specify exact region, required profile/context, consumed-byte ownership, error propagation, resource accounting, and raw-byte retention/re-emission requirements. Unsupported or unbounded delegation is rejected.

## 8. Load outcomes

Load returns either an immutable plan with a supported-construct manifest and source provenance, or a typed error identifying source location and failed contract. Static contradictions and unsupported required constructs are rejected during Load. Dynamic facts are checked at Decode/Encode, with proof that the check precedes use.

## 9. Required design artifacts

Before freezing the source contract:
1. constructor-by-constructor grammar and typed parameters;
2. inventory of NAS-required constructs and source representations;
3. separate PFCP preliminary inventory;
4. source-to-plan preservation relation;
5. positive/negative examples for each constructor;
6. unsupported forms and rejection points;
7. Rust representation and executable acceptance tests for the supported implementation scope. An optional Lean representation may be added later; it is not a design-freeze or Rust-start gate.

A protocol descriptor is an instance of the generic language. If NAS and PFCP need different meanings for a construct, split it or parameterize its semantics explicitly; do not hide the difference in profile-specific runtime branches.

## 8. Schema, design, and runtime synchronization

The versioned DescriptorSet and typed custom options are the source representation of the accepted Schema contract; generated artifacts are derived and must be reproducible. For each wire-affecting option, maintain a stable requirement/construct ID and map it to:
- the protocol clause and contract version;
- the source descriptor field/extension/registry entry;
- the normalized CoreSyntax constructor and its static well-formedness rules;
- independent Encode/Decode/Reject/Resource semantics;
- the logical invariants and review evidence (optional Lean theorem mapping may be added later);
- the Rust loader/compiler and execution functions;
- positive, negative, malformed, and boundary test IDs.

A Schema change that alters wire meaning requires a design and formal-model review before runtime implementation. A Rust branch that interprets an option not documented here is a contract defect, not an implicit extension. Unknown wire-affecting options must fail closed until explicitly specified. Update this mapping whenever the descriptor format, option names/types, defaults, or normalization rules change.


## 10. Detailed mathematical contract

The constructor grammar and its complete direction-specific mathematical semantics are specified in [formal-verification/SEMANTIC-CONTRACTS.md](../formal-verification/SEMANTIC-CONTRACTS.md) §§1–4. That document defines typed identities and values, explicit presence/knowledge states, coordinate frames, bounded regions, Load preservation, and per-constructor Encode/Decode/rejection/resource behavior.

The Schema contract remains the authority for what source metadata must be represented. The semantic companion explains how accepted source constructs are interpreted by the generic model. Neither document permits an implementation branch to introduce undocumented wire semantics. Both remain proposals pending independent review.


## 11. First implementation slice: Wire and contiguous layout

The first concrete engineering contract is [Wire Primitives, Primitive Fields, and Sequence](wire-primitives-design.md). It defines the NAS source bit-coordinate conversion, canonical internal BitPos, bounded reads/writes, the initial 1..=64-bit numeric field profile, shared-octet ownership, cursor transitions, Sequence tail behavior, Rust API shape, and WIRE-001..WIRE-020 acceptance cases.

The NAS source coordinate and internal coordinate are deliberately different types. Schema coordinates are one-based octet plus LSB-numbered bit 1..8; the normalized plan uses zero-based absolute MSB-first BitPos. Convert once during Load and retain provenance. Do not let Rust runtime code reinterpret source coordinates on every access.


## 12. Engineering acceptance versus optional formalization

The current design gate is engineering-first. A construct is ready for Rust implementation when its source representation, normalized plan, state transitions, success/failure/boundary behavior, composition rules, Rust mapping, and executable tests are unambiguous and mutually consistent.

Lean definitions and T0–T8 theorem proofs are optional later assurance. They are not prerequisites for:
- reviewing the logic of a design;
- implementing a bounded, explicitly supported Rust vertical slice;
- running property tests, fuzzing, corpus replay, or Go differential tests.

The source-to-plan mapping remains mandatory even without Lean: every wire-affecting option must have a typed meaning or fail closed. A new NAS/PFCP message using already-supported constructors should require Schema conformance evidence, not a new hand-written engine proof.
