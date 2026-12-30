# Compilation and loading design

This document organizes how Schema declarations become executable descriptions: parsing, static checks, Descriptor construction, Load, and error ownership. This is a migration draft, not a frozen implementation contract.


## 8. Placement replacement design and audit boundary

Placement is a legacy Schema mechanism for layouts of logically non-contiguous fields, not an independent protocol value type. The candidate language favors explicit wire order, local boundaries and conditions. Object order may differ from wire order, but mapping must be explicit and unique.

| Legacy responsibility | Candidate expression |
|---|---|
| Fixed field position | Sequence and explicit width |
| Trailer after variable block | Sequence, Length, Boundary |
| Operation-selected block | Choice, Selector |
| Conditional trailer | Wire Condition and Presence Requirement |
| Shared octet | Contiguous bit fields and unique consumption |

The previous audit recorded 10 Placement rules, 24 segments and 27 target fields. Inventory does not establish complete replacement. Map each legacy layout to its candidate layout and retain unresolved QoS trailer and Extended LADN questions.

![Placement replacement structure](../../assets/protocols/nas/placement-replacement.svg)

```mermaid
flowchart LR
 A[Legacy Placement] --> B[Explicit wire sequence]
 B --> C[Bounded variable block]
 C --> D[Conditional trailer]
 D --> E[Exact local end]
 classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class B,C,D,E wire
```

### 8.1 Replacement acceptance contract

For each supported legacy layout, compare independent protocol evidence, legacy and candidate field mappings, bit order, lengths, predicates and error boundaries. Check expected Encode bytes and Decode fields independently; round-trip agreement is insufficient. Historical synthetic checks are not production Codec tests. Do not mark incomplete mappings as passed.

### 8.2 Review entry

Seven topics now have candidate design descriptions, but option declarations, compilable examples, the full expressiveness audit and whole-design consistency review remain incomplete. Do not freeze syntax, remove legacy Placement execution paths or start production implementation. See the [NAS mapping ledger](../../validation/nas/nas-schema-mapping.md) and [Issue #25](https://github.com/odango-chan/jiesheng-codec/issues/25).

**Part II: Descriptor, Load and acceptance contracts**

## 9. Source inputs

The initial source format is:
- Protobuf FileDescriptorSet for structured message/value definitions;
- versioned typed custom options for wire-specific metadata;
- protocol registry/descriptor metadata required to identify messages and rules;
- explicit protocol profile and contract version.

Protobuf field numbers are not protocol bit offsets or IE identifiers unless a protocol contract explicitly says so. Protobuf serialization is not NAS/PFCP wire encoding.

The frontend must preserve field identity/path, scalar/message/enum type, numeric constraints, explicit presence, optionality, repeated cardinality, oneof membership, meaningful declaration/layout order, custom options, and provenance (source file, message, field, rule ID, contract version, protocol clause).

If the descriptor API cannot expose a required custom option without loss, Load fails or the frontend is extended. It must not silently ignore the option.

## Entry closure and boundary-sensitive lowering (candidate N)

Construct the typed occurrence graph before emitting CoreSyntax IR. A root is a reachable occurrence with a valid entry contract; a repeated element, a selected child and a top-level IE are not interchangeable. Compute a finite closure. Preserve independent child bounds and the return cursor. Reject an ambiguous carrier, unresolved reference, unbounded sibling consumer or non-progressing repetition during Load. The generated subplan may be shared but its occurrence-specific parameters and failure provenance must remain distinct.

Normalize effective call edges, not the syntactic presence of a child-plan ID. Derive a length target only when its identity, unit, extent and continuation are unique. Recognize fixed-width bytes as bounded consumption. For a list wrapper compute the local count/extent; the outer IE quota is not the budget of each element. A list that can legally be empty must not acquire a phantom element.

The N experiment emits 218 plans and 932 steps from type and use-site facts. It maps all 205 historical plans and 905 steps, adding 13 wrappers/entries. A selective projection of a wrapper is a reference-engine control, not a language requirement. The admission gate remains open for receive caps, direction-specific policy, precise diagnostics and resource behavior. See [NAS evidence](../../validation/nas/nas-schema-mapping.md#m-n-audit).

## Single-owner derivation (candidate O)

Resolve typed field bindings before emission. If a bytes occurrence has a unique, independently established fixed-octet delegated boundary, its generated exact consumption is the delegated extent. Reject missing, conflicting or unit-incompatible bound information when needed for admission. Do not read a historical layout as the evidence of the bound. For example a fixed one-octet delegated identifier and SIZE(1) are not two independent facts. A change to the delegated boundary changes the derived extent. Retain the original source and rule provenance.

The O witness removes the duplicated size from the candidate supplementary input and reconstructs the generated bound through the typed delegation binding. It compares generated plan shapes, publication, and tags with N before using the same reference backend. It does not claim that the remaining 23 facts are minimal, or that moving physical widths into types makes their semantics implicit. See [the execution evidence](../../validation/nas/nas-schema-mapping.md#n-o-audit).

A complete derivation witness compares all emitted rules including readiness, entry bindings and tags. Dropping a fact in isolation measures sensitivity of this generator. A changed plan can still be equivalent under a different schedule. Test correlated fields together when they describe one measurement. Resolve the receive action at the occurrence after validating the outer bound. Keep procedure evidence outside the shared type plan.

## P · Independent lowering (PROPOSED)

Resolve each typed relation before scheduling. Reject a missing target, duplicate measurement owner, competing units or a malformed prefix. A declared length targeting a nested CHOICE controls exactly that child's span. Preserve the enclosing end and resume immediately after the child. Select the active alternative within that bound. During Encode, measure its bytes once and reject any conflicting supplied length.

If the object set has an absent case and each alternative has its own predicate, individual branch checks may implement selection. Preserve a shared outer predicate when present. Reordering still requires unique selection, equivalent errors and equivalent resource accounting. A backend projection unable to represent directional widths is useful only as a comparison control. See the [P evidence](../../validation/nas/nas-schema-mapping.md#o-p-audit).

## Q · Lowering recovery (PROPOSED)

At Load, bind a recoverable error class to a use, a proven end and a publication scope. Reject ambiguous ownership or an unbounded skip. Keep the type plan shared. Preserve the order of header reservation, extent check, control validation, child work and commit. Do not hoist a dependent tail read above its guard. A fused reader must preserve each failing reservation and the associated position. Require an explicit representation for retained indicators even when the comparison backend lacks the alternative. See [contracts](semantic-contracts.md) and [NI-P13–15](../../verification/formal/formal-verification.md#recovery-q).

## R · Separate plans and procedure consumers (PROPOSED)

Bind presence, framing, local table, ordinal limits, evidence retention and recovery scope at the use. Share the type body. Verify effective length against the representable length domain before building the child schedule. Surface a conflicting declared endpoint and require an explicit choice for a contradictory width. Do not probe alternative widths after failure.

Lower nested calls to bounded frames with a checkpoint, pending fields and ownership of live storage. Preserve the evidence order separately from the selected error. Expose observations to the consumer after the parse outcome is fixed. Protocol responses, timers and state transitions cannot feed back into shared decoding. A lowering which changes the first failing charge or loses evidence requires a new refinement argument. See [contract](semantic-contracts.md#ordered-reception).

<a id="bound-inference"></a>
### Inference and conflict handling (S, proposed)

Keep the source interval, occurrence override, encoding capacity and enclosing residual as separate facts. Preserve provenance, unit and direction. At Load, bind a unique encoding form. A disagreement on prefix width needs an explicit profile decision or a failed binding. Length magnitude, decode success and available bytes cannot resolve it. Never retry with another width.

Reconstruct omitted limits from the chosen type. For an explicitly closed product, a partition of the entire bit span by mandatory fields and fixed regions yields one exact size. Require a zero origin, adjacent coverage, known widths and octet alignment. Reject overlaps and gaps. Do not extrapolate from an observed prefix. Keep branch-specific bounds until guards are resolved. At a join retain the union or mark an interval as conservative. Keep a tighter use constraint unless both directional domains prove it redundant.

Propagate [measurement](encoding-rules.md#length-measurement) through named targets and independent regions. Reject inconsistent hard bounds. Record an informative excess separately. A compiler may omit a redundant runtime test only if its failure point, charges and evidence are unreachable or preserved. The Rust plan can share a value body while each call stores the chosen form, residual expression and source reference. Generated Python types retain the same field identities.

<a id="joint-load"></a>
### Evidence for removing an endpoint (T, proposed)

At Load record the occurrence, direction, guard, unit, source and derivation for each candidate. Temporarily remove the endpoint under review. Recompute the domain using only independent premises. An inherited endpoint can disappear from the source if expansion reconstructs the selected contract. A corrected type limit, a relaxed receive rule or a new branch restriction changes the profile. Report each separately.

Preserve the constraints behind a [joint domain](type-system.md#joint-domain) as a shared expression plus occurrence bindings. In the Rust design check subtraction before division and use checked products and sums. A conservative bound may prune impossible combinations. It cannot license allocation, acceptance or early failure out of wire order. Require the delegate's exact extent, ownership and progress contract before erasing a boundary. Fail Load on conflicting mandatory bindings. Keep unresolved external syntax outside the structural guarantee. Recheck Python field identity and navigation independently.

<a id="derive-u"></a>
### Removing constraints (U1, proposed)

Resolve the use against one immutable object set. In the proposed Rust design, retain the row index, guard, count map, recovery scope and source reference in the compiled plan. Shared type code takes the row index from its caller. No new public argument is required. Resolve optionality before entering a child. Never infer a role from a field name, input length or a failed parse.

Remove the target predicate from the premises. Search the remaining domain intersected with its negation. A witness blocks deletion. An empty intersection justifies removal only in the tested model and direction. A missing external contract or incomplete search leaves it open. Preserve validation order and error attribution even for a derived predicate. For a finite analysis, retain length bitmaps by count and branch. Keep predecessor data when claiming constructive witnesses. Do not allocate these tables on every decode. Report numeric endpoints, SIZE clauses, role bindings and serialized costs separately. See [NI-P28–31](../../verification/formal/formal-verification.md#refine-u).
