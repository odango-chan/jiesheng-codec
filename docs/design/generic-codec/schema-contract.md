> **Scope:** Source Descriptor/options/provenance contract and Load input boundary. Constructor execution and runtime semantics are owned by [semantic-contracts.md](semantic-contracts.md); do not duplicate or redefine them here.

# Schema Language, Descriptor, and Load Input Contract

[English](schema-contract.md) · [简体中文](schema-contract.zh-CN.md)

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

## 2. Schema concepts lowered to CoreSyntax

The source description is lowered into CoreSyntax IR using a small typed set of generic constructs. The families below identify wire-semantic concepts that the Schema must express; they are not a second constructor inventory. The candidate CoreSyntax constructors and their normative semantics are owned by [semantic-contracts.md](semantic-contracts.md). The proposed ASN.1-aligned TypeExpr/Component/Constraint/Presence/WirePlan vocabulary is described in §2.7 of that owner document. It is a target classification only; the current constructor grammar remains the execution baseline until the complete migration is reviewed.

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
| Delegate | bounded payload handoff with explicit contract |
| Dispatch | deterministic message/IE selection |

Do not add a constructor merely because a protocol has a special case. Add one only when it represents a reusable wire-semantic concept not expressible compositionally by existing constructors.

## 3. Conditions and presence

Distinguish field absent, field present with zero/default value, unknown because required context is missing, and malformed/contradictory.

Every condition declares a typed expression, dependencies, direction (send/receive/both), unavailable-dependency behavior, and the point at which dependencies are available. Unknown must not collapse to false. Forward dependencies require a specified safe pre-read, shadow value, or deferred check; otherwise Load rejects the plan.

Encode and Decode presence are specified independently and may differ where protocol rules differ.

## 4. Lengths, counts, and boundaries

Every length/count rule defines unit, width/range, origin, prefix/header/trailer inclusion, enclosing boundary, overflow behavior, zero/max behavior, and whether terminal omission is allowed. A wire Count is a framing/termination fact. Where the source contract proves that it equals the repeated element count, its bounds may imply a corresponding cardinality bound. This implication must be explicit and direction-correct. A Count rule is not a substitute for independent cardinality metadata when no wire Count exists.

A repeated field's source contract must be able to declare independent Encode and Decode element-cardinality bounds, each with a minimum and optional maximum. These bounds attach to the repeated field/list identity. They must not require inventing a wire Count field and must not overload a Count rule whose purpose is to read an explicit Count from the wire. If no direction-specific bound is declared, the semantic default is no additional protocol cardinality restriction; finite execution/resource limits still apply.

The source contract must also express Primitive value constraints separately for Encode and Decode. Each constraint identifies its direction, optional typed guard over declared in-message facts, allowed subset of the carrier type, and normative provenance. It must distinguish carrier representability from sender-admissible values and receiver-admissible values. Spare/Reserved handling must not be inferred from a numeric bound alone; the source contract must state whether such values are rejected, preserved, or handled by an upper semantic layer.

A nested region receives an explicit bounded region. It cannot read/write beyond its parent. Count- and marker-driven repetition require a strict progress argument. A repeated step that can succeed without consuming input or reducing a finite count must be rejected or otherwise bounded by a proved rule. Semantic cardinality bounds and operational iteration/resource limits are separate and both must be checked.


### 4.1 Candidate source shape — repeated cardinality

The source representation must bind cardinality metadata to the identity of one repeated field. A protocol-neutral conceptual shape is:

```
RepeatedCardinality {
  encode: CardinalityBounds
  decode: CardinalityBounds
}

CardinalityBounds {
  min_elements: Nat
  max_elements: Option<Nat>
}
```

This is a logical contract sketch, not a frozen Protobuf message or field-number assignment. The source may encode it as a typed field option or a typed Registry record, provided Load resolves it unambiguously to exactly one repeated field and preserves provenance.

Rules:
- Encode and Decode bounds are independently optional and independently validated.
- Omitted bounds mean no additional protocol cardinality restriction in that direction.
- The finite iteration/resource limit remains mandatory and is not inferred from max_elements.
- Bounds count logical repeated values, not octets, nested subfields, or Count-field bytes.
- A bound of [1,1] means exactly one value. It is valid even when the list is delimited only by a Length and has no wire Count.
- A CountRule may imply a cardinality bound only when its semantics prove that the Count equals the repeated element count. Load must record that derivation explicitly.

### 4.2 Candidate source shape — primitive value domains

A primitive value constraint must carry:

- direction: ENCODE or DECODE;
- optional typed guard over declared in-message facts;
- allowed set, represented as a typed numeric range/set or enum-value set;
- normative source reference and stable source identity.

The constraint set for a field is the conjunction of all applicable constraints for that direction. Load rejects empty intersections, malformed guards, unresolved references, or guards without a valid availability strategy. The allowed set must be a subset of the field's carrier domain.

Examples of the intended distinction:

| Field case | Encode domain | Decode domain |
|---|---:|---:|
| RTP Payload Type | 0..127 | 0..255 |
| Header Extension ID when Type is non-Spare | 1..255 | 1..255 |
| Header Extension ID when Type is Spare | no emitted Entry under the upper semantic policy | preserve the raw octet; upper layer ignores the Entry |

The final row is not an unconditional scalar range. It is a conditional protocol behavior. The base Codec preserves structurally readable values; the protocol layer decides whether to ignore the Entry.

### 4.3 Legacy unqualified ranges and migration

Existing source fields such as `value_min/value_max` do not identify Encode or Decode direction. They must not be silently reinterpreted as Encode-only or Decode-only.

For a future Schema contract version:
1. Introduce typed direction-specific value constraints and repeated cardinality metadata.
2. Classify each legacy range against its normative clause and receiver behavior.
3. Migrate it to ENCODE, DECODE, or an explicit BOTH constraint only when the standards analysis justifies that choice.
4. Preserve unresolved legacy ranges as non-executable audit metadata or reject a Load profile that requires their semantics. Do not guess.
5. Deprecate the unqualified range only after all supported instances have a reviewed migration.

NAS and NEWNAS remain separate SourceContracts. Their options and registries must be migrated independently, even though both lower to the same generic Primitive and Repeat semantics. Do not copy NAS-specific field numbers, option names, or registry payloads into NEWNAS by assumption.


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
7. Rust-facing representation contract and a complete acceptance-test specification for the declared scope. Tests are executed after implementation is authorized. An optional Lean representation may be added later; it is not a design-freeze or Rust-start gate.

A protocol descriptor is an instance of the generic language. If NAS and PFCP need different meanings for a construct, split it or parameterize its semantics explicitly; do not hide the difference in profile-specific runtime branches.

## 10. Schema, design, and runtime synchronization

The versioned DescriptorSet and typed custom options are the source representation of the accepted Schema contract; generated artifacts are derived and must be reproducible. For each wire-affecting option, maintain a stable requirement/construct ID and map it to:
- the protocol clause and contract version;
- the source descriptor field/extension/registry entry;
- the normalized CoreSyntax constructor and its static well-formedness rules;
- independent Encode/Decode/Reject/Resource semantics;
- the logical invariants and review evidence (optional Lean theorem mapping may be added later);
- the Rust loader/compiler and execution functions;
- positive, negative, malformed, and boundary test IDs.

A Schema change that alters wire meaning requires a design and formal-model review before runtime implementation. A Rust branch that interprets an option not documented here is a contract defect, not an implicit extension. Unknown wire-affecting options must fail closed until explicitly specified. Update this mapping whenever the descriptor format, option names/types, defaults, or normalization rules change.


## 11. Detailed Load and normalization contract

The constructor grammar and its complete direction-specific mathematical semantics are specified in [semantic-contracts.md](semantic-contracts.md) §§1–4. That document defines typed identities and values, explicit presence/knowledge states, coordinate frames, bounded regions, Load preservation, and per-constructor Encode/Decode/rejection/resource behavior.

The Schema contract remains the authority for what source metadata must be represented. The semantic companion explains how accepted source constructs are interpreted by the generic model. Neither document permits an implementation branch to introduce undocumented wire semantics. Both remain proposals pending independent review.


## 12. Worked example: Wire and contiguous layout

The first concrete low-level design contract is [Wire Primitives, Primitive Fields, and Sequence](wire-primitives-design.md). It defines the NAS source bit-coordinate conversion, canonical internal BitPos, bounded reads/writes, the initial 1..=64-bit numeric field profile, shared-octet ownership, cursor transitions, Sequence tail behavior, Rust API shape, and WIRE-001..WIRE-020 acceptance cases.

The NAS source coordinate and internal coordinate are deliberately different types. Schema coordinates are one-based octet plus LSB-numbered bit 1..8; the normalized ProfilePlan uses zero-based absolute MSB-first BitPos. Convert once during Load and retain provenance. Do not let Rust runtime code reinterpret source coordinates on every access.


## 13. Whole-design acceptance versus optional formalization

A locally complete constructor is not an implementation gate. Rust implementation starts only after the complete generic design is coherent, cross-document consistent, independently reviewed, and accepted by the Owner.

Lean definitions and T0–T8 theorem proofs are optional future assurance. They are not prerequisites for completing or reviewing the engineering design. The source-to-plan mapping remains mandatory: every wire-affecting option must have a typed meaning or fail closed.

A new NAS/PFCP message that uses already-supported constructs requires Schema conformance evidence. It does not require a new hand-written proof of the entire engine.


## 14. Existing NAS Schema baseline and change minimization

### 14.1 Baseline

The first real source instance is copied into `examples/NAS/`. Its exact source commit and schema identity are recorded in [examples/README.md](../../../examples/README.md).

| Item | Pinned value |
|---|---|
| Schema path | packages/ca/protocol/nas/v1/ |
| Schema version | 2.4.0 |
| Custom options | contracts/nascodec/v1/nas_options.proto |
| Rule registry | v8 / 833 rules |
| Messages | 58 (37 5GMM + 1 security wrapper + 20 5GSM) |
| IE definitions | 177 structurally complete |
| Content rows / IE occurrences | 669 / 427 |
| DescriptorSet | evidence/nas_schema.descriptor.pb |
| Descriptor SHA-256 | 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca |
| Structural verification | PASS 10017 / FAIL 0 / SKIP 73 / PARTIAL 0 |

This is a structurally comprehensive Schema, not a completed Codec runtime. The package records three INCOMPLETE rules and 258 external-context presence conditions marked SEMANTIC_ONLY. Full NAS binary Decode/Encode is not implemented there. Its rights status remains review-required. See the local [NAS Schema snapshot](../../../examples/NAS/README.md), [copied source files](../../../examples/NAS/schema/), and [provenance register](../../../examples/README.md).

### 14.2 Mapping before modification

The generic design must be tested against the existing Schema before changing that Schema. Create a source-to-CoreSyntax mapping for every wire-affecting custom option, message/field metadata item, and rule payload in the 833-rule registry. Include conditions, external-context dependencies, layout steps, length/count derivation, Placement, delegation, consistency, fixed/spare/shared bit regions, discriminators, and direction-specific rules.

Classify each item as: (1) directly represented; (2) represented after deterministic, lossless Load normalization; (3) requiring a new generic construct or precise extension; (4) intentionally delegated with known boundary; (5) explicitly unsupported/incomplete and rejected fail-closed; or (6) a verified Schema defect.

Do not infer support from the existence of an option field or successful Load. A rule kind is supported only when its Load, Decode, Encode, rejection, resource, and composition semantics are defined.

### 14.3 Minimal-change policy

Schema First starts with wire semantics and checks the source against them. Propose source corrections for errors, ambiguity, competing definitions and missing executable boundaries. Record the defect and migration impact even when Load can work around it. Do not redesign it to fit the first CoreSyntax proposal or a preferred Rust representation. Do not create a parallel NAS schema, duplicate rule catalogue, or message-specific Codec description.

Change the pinned local Schema snapshot only when the mapping audit proves a missing normative requirement, an unrepresentable semantic distinction, ambiguity/contradiction that cannot be resolved by lossless normalization, or a verified Schema correctness/provenance defect.

Before proposing a change, document the protocol clause, exact affected descriptor/rule, current representation, whether normalization preserves the contract, narrowest sound correction, compatibility impact, and required evidence updates. Preserve compatibility only if the corrected semantics permit it. Keep source corrections and local snapshot refreshes as separate, explicitly authorized reviews. Do not silently edit the pinned example.

### 14.4 Schema is a conformance fixture, not the generic language

NAS is the first real-world conformance fixture. It helps discover missing generic semantics. It does not define the names or internal structure of the generic engine. The generic model must preserve valid NAS semantics without NAS-specific branches. PFCP must be inventoried independently to test whether the same constructs remain protocol-neutral.



## 15. Schema Language contract boundary

The Schema Language is a versioned source-description contract. It consists of the accepted Protobuf Descriptor subset, typed Custom Options, Registry schemas and reference rules, Profile declarations, provenance metadata, and compatibility rules. It is not identical to any one protocol Schema instance and is not the CoreSyntax grammar.

The contract must specify:
- accepted Protobuf field types, cardinalities, explicit-presence forms, oneof and nesting rules;
- each Custom Option's stable identity, type, legal attachment points, required/optional status, default semantics, and version;
- Registry key uniqueness, payload typing, reference resolution, ordering, and version compatibility;
- Profile selection and the exact association among DescriptorSet, Options, Registry, and protocol baseline;
- unknown extension preservation and fail-closed classification;
- static validation and reproducible generated-artifact identity.

Classify changes correctly. A new message/field expressed by existing description capabilities changes a Schema Instance. A reusable Option or Registry semantic changes the Schema Language/Contract and requires versioning and review. A new CoreSyntax constructor changes the generic engine language and requires a separate generic-sufficiency argument. These are not interchangeable changes.

NAS and NEWNAS must be loaded as separate SourceContracts. The pinned NEWNAS snapshot is Schema 2.2.0 / Registry v6 for NewNAS 6G UL/DL Cooperation Protocol v0.5; the pinned NAS snapshot is Schema 2.4.0 / Registry v8 for 3GPP TS 24.501 V19.6.2. Their Options, common types, and Registries must never be mixed. See examples/README.md for exact provenance and include roots.
