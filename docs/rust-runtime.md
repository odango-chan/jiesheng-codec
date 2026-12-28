# Rust Runtime Design

**Status:** design baseline, pending review  
**Date:** 2026-12-28

## 1. Role and lifecycle

Rust is the target implementation language. Go is a reference baseline, not a blueprint. The runtime derives from the normalized Schema contract and formal model.

Semantic lifecycle:
- load(DescriptorSet, contract metadata, profile, limits) -> immutable Plan or LoadError;
- decode(Plan, bounded input, context, budget) -> Decoded or DecodeError;
- encode(Plan, value, context, budget) -> Encoded or EncodeError.

Load normalizes, resolves static references, compiles plans, and fails closed. Decode/Encode perform direction-specific dynamic evaluation. No independent public Validate or Parse stage.

## 2. Proposed module responsibilities

| Module | Responsibility |
|---|---|
| descriptor | Parse DescriptorSet and retain custom options/extensions |
| contract | Typed source contract and version compatibility |
| core | Protocol-neutral CoreSyntax and stable field identities |
| load | WF/support checks and source-to-plan compilation |
| plan | Immutable compiled plan |
| wire | Checked bit/byte access, endian operations, bounded cursor |
| layout | Sequence, choice, repeated, nested, bounded regions |
| rules | Conditions, presence, length/count, scoped references |
| placement | Compiled anchor/segment plans and static uniqueness checks |
| value | Dynamic Protobuf/value mapping and presence preservation |
| error | Typed error categories and source/runtime locations |
| budget | Explicit limits and monotonic accounting |
| profile | NAS/PFCP metadata adapters; no protocol-specific core branches |

Initially these can be modules in one crate. Split into workspace crates only when dependency direction or build isolation requires it.

## 3. Ownership and execution state

A loaded Plan is immutable and shareable (for example via Arc). Each Decode/Encode call owns its cursor, scope, budget, and output state; concurrent calls share no implicit mutable state.

Cursor operations are checked and bounded by the current parent region. Nested execution receives a child region and explicit scope; returning restores parent state. Repeated instances have explicit identity/index. Conditions read only declared, available dependencies. Failed Encode does not return a successful partial wire message.

Avoid unsafe Rust in the core unless a measured need is demonstrated and a separate safety argument is reviewed. Prefer slices, checked arithmetic, explicit bounds, and typed errors.

## 4. Errors and support behavior

At minimum distinguish malformed/contradictory descriptor, unsupported required construct, missing call context, truncated input, invalid length/count, invalid discriminator/unknown required branch, bounds/overflow, value not encodable, resource budget exceeded, and delegated operation failure.

Error precedence and externally visible offsets are specified independently. Unknown or unsupported required metadata fails closed. An enum variant does not establish support.

## 5. Protobuf integration

Protobuf is the structured value model and descriptor source, not the protocol wire format. Preserve scalar interpretation, explicit presence/default distinction, repeated order, oneof selection, nested identity, and required custom extensions.

Dynamic reflection may be used at Load boundaries. Hot Decode/Encode paths may use compiled field handles/indexes to avoid repeated name lookup, but this is a performance hypothesis to measure, not a premature requirement.

## 6. Concurrency and performance

An immutable Plan may be shared concurrently; call state is isolated. No hidden session state is kept. Shared caches require semantic-preservation arguments and concurrency tests.

Optimize after correctness boundaries are explicit: benchmark checked wire primitives; descriptor load and plan compilation separately; warm Decode and Encode separately; measure allocations/peak memory; profile representative NAS; compare equivalent Go workloads on controlled runners.

## 7. Implementation sequence

1. checked wire cursor and bit/byte primitives;
2. DescriptorSet parsing and custom-option retention;
3. normalized CoreSyntax and Load checks;
4. fixed and sequential layout;
5. bounded variable-length fields;
6. shared bits and discriminator/oneof;
7. condition/presence engine;
8. repeated/nested scope;
9. Placement and message dispatch;
10. NAS adapter and real DescriptorSet conformance;
11. PFCP adapter after NAS generic boundaries stabilize.

Each step needs independent semantic examples, positive/negative/boundary tests, Lean lemma mapping, and exact-head CI. Do not implement all constructs in one large port.

## 7. Design and proof synchronization

Every Rust module and externally observable behavior must map to an accepted design requirement and formal construct. Before implementing a semantic path, identify its source Schema option, design section, independent Lean semantics/theorem obligation, error and boundary contract, and acceptance tests. Record the exact Rust module/type/function and commit in the shared traceability ledger.

If code reveals that a design is incomplete, do not silently invent behavior. Stop at the boundary, document the missing decision, and obtain an explicit contract update before treating the behavior as supported. An authorized prototype must be isolated and labeled PROTOTYPE — NOT CONTRACT. After implementation, review the docs/Schema/Lean/Rust/test diff together and record exact-head CI and compatibility impact. See [Formal Verification Agent instructions](../formal-verification/AGENT.md) §12.
