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
7. corresponding Lean representation.

A protocol descriptor is an instance of the generic language. If NAS and PFCP need different meanings for a construct, split it or parameterize its semantics explicitly; do not hide the difference in profile-specific runtime branches.