> **Scope:** Rust-facing API, ownership, error, resource, and refinement mapping only. The normative wire and constructor semantics are owned by [semantic-contracts.md](../schema/semantic-contracts.md). This document maps the proposed engineering contracts to Rust; it must not invent or redefine protocol behavior.

# Rust Runtime Design

**Status:** design baseline, pending review  
**Date:** 2026-12-29

## 1. Role and lifecycle

Rust is the target implementation language. Go is a reference baseline, not a blueprint. The runtime derives from the Schema source contract and the normative generic semantic contracts.

Semantic lifecycle:
- load(DescriptorSet, contract metadata, limits) -> immutable ProfilePlan or LoadError;
- decode(ProfilePlan, bounded input, budget) -> Decoded or DecodeError;
- encode(ProfilePlan, value, budget) -> Encoded or EncodeError.

The source contract identifies its protocol and encoding-rule family. Load resolves the compatible Runtime Profile from that source declaration and the runtime's built-in capability set. There is no separate caller-supplied `profile` argument in V1. Public Decode/Encode have no caller-supplied protocol Context. Wire-executable facts and dependencies are derived from the loaded plan, current input/value, and per-call execution progress. Typed `SEMANTIC_ONLY` condition metadata is preserved but not evaluated by the base structural Codec; any procedure-state evaluation belongs to a separately scoped protocol-conformance layer. An unresolved dependency required for wire execution is rejected by Load; it is not passed into the generic engine.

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
| layout | Sequence, Choice, Repeat, message edges, bounded regions |
| rules | Wire-executable conditions, presence/layout rules, length/count, scoped references; preserve semantic-only condition metadata without execution |
| value | Dynamic Protobuf/value mapping and presence preservation |
| error | Typed error categories and source/runtime locations |
| budget | Explicit limits and monotonic accounting |
| profile | NAS/PFCP metadata adapters; no protocol-specific core branches |

Initially these can be modules in one crate. Split into workspace crates only when dependency direction or build isolation requires it.

## 3. Ownership and execution state

A loaded ProfilePlan is immutable and shareable (for example via Arc). Each Decode/Encode call owns its cursor, scope, budget, and output state; concurrent calls share no implicit mutable state.

Cursor operations are checked and bounded by the current parent region. Nested execution receives a child region and explicit scope; returning restores parent state. Repeated instances have explicit identity/index. Conditions read only declared, available dependencies. Failed Encode does not return a successful partial wire message.

Avoid unsafe Rust in the core unless a measured need is demonstrated and a separate safety argument is reviewed. Prefer slices, checked arithmetic, explicit bounds, and typed errors.

## 4. Errors and support behavior

At minimum distinguish malformed/contradictory descriptor, unsupported required construct, unresolvable declared dependency, truncated input, invalid length/count, invalid discriminator/unknown required branch, bounds/overflow, value not encodable, resource budget exceeded, and delegated operation failure.

Error precedence and externally visible offsets are specified independently. Unknown or unsupported required metadata fails closed. An enum variant does not establish support.

## 5. Protobuf integration

Protobuf is the structured value model and descriptor source, not the protocol wire format. Preserve scalar interpretation, explicit presence/default distinction, repeated order, oneof selection, nested identity, and required custom extensions.

Dynamic reflection may be used at Load boundaries. Hot Decode/Encode paths may use compiled field handles/indexes to avoid repeated name lookup, but this is a performance hypothesis to measure, not a premature requirement.

## 6. Concurrency and performance

An immutable ProfilePlan may be shared concurrently; call state is isolated. No hidden session state is kept. Shared caches require semantic-preservation arguments and concurrency tests.

Optimize after correctness boundaries are explicit: benchmark checked wire primitives; descriptor load and plan compilation separately; warm Decode and Encode separately; measure allocations/peak memory; profile representative NAS; compare equivalent Go workloads on controlled runners.

## 7. Implementation sequence

Consider this order only after independent whole-design review, Owner acceptance and explicit authorization. Design proceeds concurrently by feature.

1. checked wire cursor and bit/byte primitives;
2. DescriptorSet parsing and custom-option retention;
3. normalized CoreSyntax and Load checks;
4. fixed and sequential layout;
5. bounded variable-length fields;
6. shared bits and discriminator/oneof;
7. condition/presence engine;
8. repeat and message edge scopes;
9. ordered region and mask checks, followed by message dispatch binding,
10. NAS adapter and real DescriptorSet conformance;
11. PFCP adapter after NAS generic boundaries stabilize.

Each step needs independent semantic examples, positive/negative/boundary tests, engineering design contract mapping and exact-head CI. Do not implement all constructs in one large port.

## 8. Design and proof synchronization

Rust implementation design proceeds concurrently with Language design and mathematical formalization. Every proposed Rust module and externally observable behavior must map to a stable requirement ID, source Schema construct, independent semantic definition, and proof obligation. Before implementing a semantic path, identify its source Schema option, design section, state/error/boundary contract, Rust type/function, theorem/lemma or explicit unproved obligation, and acceptance tests. Record exact symbols and commits in the shared traceability ledger. Rust design decisions may generate proof obligations; formal analysis may require Rust design changes. Neither is a one-way downstream activity. See [Language–Rust–formal assurance correspondence](../schema/language-implementation-proof.md).

If code reveals that a design is incomplete, do not silently invent behavior. Stop at the boundary, document the missing decision, and obtain an explicit contract update before treating the behavior as supported. An authorized prototype must be isolated and labeled PROTOTYPE — NOT CONTRACT. After implementation, review the Schema/Rust/test diff together and record exact-head CI and compatibility impact. If Lean artifacts exist for the changed semantics, check them for drift as additional evidence. See [Generic Codec Design Agent instructions](AGENTS.md) §12 and [Formal Verification Agent instructions](../../verification/formal/AGENTS.md).


## 9. Implementation-oriented semantic mapping

The mathematical contract is a design aid. Rust implementation must be driven by explicit state and ownership contracts, not by translating notation mechanically or copying Go control flow.

### 9.1 Core Rust representations

The following are proposed representations; names may change during implementation, but their invariants must remain.

| Semantic concept | Rust representation | Required invariant |
|---|---|---|
| Octet | `u8` newtype or validated byte boundary | Values are always 0..=255 by Rust type |
| Wire | borrowed `&[u8]` for Decode; owned `Vec<u8>` for completed Encode | No unbounded read; output is not exposed on failure |
| BitPos | `BitPos(u64)` | Unit is bits; checked arithmetic only |
| Region | `Region { start: BitPos, end: BitPos }` | Half-open; start <= end <= parent/wire bound |
| Cursor | `Cursor { pos, region }` | Every read checks region before advancing |
| FieldId | stable source/message/field identity | Never confused with runtime repeated index |
| InstancePath | small owned path or stack-local path | Repeated instances remain distinguishable |
| Presence | `Absent` or `Present(T)` | Use only when the binding preserves the distinction. |
| Knowledge | explicit enum inside CallState | NotYetAvailable/contradictory are not coerced to false; no caller-missing state |
| ProfilePlan | immutable owned graph, shared by `Arc<ProfilePlan>` if useful | No per-call mutable cursor/facts stored in ProfilePlan |
| CallState | per-invocation derived fact environment, cursor, budget and scratch values | Concurrent calls are isolated; no caller-supplied protocol Context |
| Write ownership | bit mask/interval ownership metadata | Active fields cannot silently overlap |
| Budget | `BudgetState` tracks usage, occupancy, peaks, holds and coverage | Cumulative charges and peaks survive unwind. |

Use `usize` only at the memory/slice boundary. Keep semantic units explicit and use `checked_add`, `checked_mul`, and checked conversions before indexing or allocation. Do not use `wrapping_*` or unchecked casts for wire lengths and offsets.

### 9.2 Proposed API shape

The public surface should remain small:

```rust
pub fn load(
    descriptors: &[u8],
    contract: &SchemaContract,
    limits: LoadLimits,
) -> Result<Arc<ProfilePlan>, LoadError>;

pub fn decode(
    plan: &ProfilePlan,
    input: &[u8],
    limits: DecodeLimits,
) -> Result<DecodedMessage, DecodeError>;

pub fn encode(
    plan: &ProfilePlan,
    value: &MessageValue,
    limits: EncodeLimits,
) -> Result<Vec<u8>, EncodeError>;
```

These signatures are illustrative, not frozen. No caller-supplied DecodeContext or EncodeContext is part of the V1 API. The execution fact environment is owned by CallState and derived from the plan and current operation. Limits distinguish configured ceilings from actual usage. Decode returns consumed length/bit position and retained information required by the framing contract; the exact public result type must be chosen before implementing partial-message or concatenated-stream use cases.

### 9.3 Internal execution pattern

Use an explicit per-call state, for example:

```rust
struct DecodeState<'a> {
    input: &'a [u8],
    cursor: Cursor,
    facts: FactEnv,
    values: ValueEnv,
    retained: RetainedData,
    budget: BudgetState,
}

struct EncodeState<'a> {
    cursor: Cursor,
    facts: FactEnv,
    values: &'a MessageValue,
    writer: BitWriter,
    budget: BudgetState,
}
```

A constructor implementation should follow the same sequence:
1. use the immutable plan already checked by Load and derive the current facts;
2. derive its bounded child region with checked arithmetic;
3. charge budget before the corresponding read/write/allocation/iteration;
4. execute the child in an isolated sub-state or checkpoint;
5. verify exact consumption and ownership;
6. commit child values/cursor/output only after success.

A checkpoint/rollback mechanism may be used internally, but the public API must not expose a partial successful result after failure. Do not clone the entire output buffer on every node merely to obtain atomicity; choose a stack-scoped writer checkpoint or staged region buffer and benchmark it.

### 9.4 Mapping nodes and shared responsibilities to modules

| Node or responsibility | Main Rust module | Key implementation responsibility |
|---|---|---|
| Primitive | wire/value | checked scalar and bit-field access |
| Sequence | layout | ordered child execution and cursor threading |
| BoundedRegion | layout/wire | checked prefix, child region and tail policy |
| Choice | layout/rules | deterministic selector and branch execution |
| C4 optional result | rules/value | direction-specific condition and Absent/Present |
| Repeat | layout/budget | finite termination and per-instance identity |
| Ordered fields | layout/wire | certified cursor, ownership and exact coverage |
| message edge | layout/value | child scope, message identity and parent restoration |
| C1 bytes | layout/value | exact bounded raw-byte preservation |
| Delegate | adapter | bounded interface and error/budget reconciliation |
| C4 entry index | profile/load/layout | scoped key lookup and MessageEntry selection |

### 9.5 Rust-specific safety and performance rules

- Prefer safe Rust in the generic core; require a measured performance case and separate review before any `unsafe`.
- Never index a slice until the corresponding checked region has been validated.
- Avoid converting arbitrary `u64` lengths to `usize` without `try_from`.
- Avoid allocating from an untrusted count before validating both its maximum and budget.
- Keep immutable ProfilePlan data separate from per-call mutable state.
- Do not use string-based field lookup in the hot path after Load has compiled stable field handles.
- Keep bit-order and scalar-endian operations separately named and independently tested.
- Make Encode output transactional: return the completed `Vec<u8>` only after all nodes and final coverage checks succeed.
- Benchmark only after equivalent semantics and corpus are fixed; compare warm Decode/Encode separately and report allocations as well as throughput.

## 10. Observable Rust behavior for review

**PROPOSED · NOT_IMPLEMENTED.** Names in the [ledger](../../verification/formal/traceability/TRACEABILITY.md#codec-review) denote design responsibilities. The [semantic contract](../schema/semantic-contracts.md) decides results. §§7 and 9 describe engineering dependencies. All seven features can change this design before the whole-design gate.

### 10.1 Load and representation

The Python handle owns an immutable `Arc<ProfilePlan>`. Its private binding passes a borrowed plan into each call. `descriptor::read` retains raw extension bytes and source paths alongside typed values until classification is complete. `load::lower` resolves stable references into typed IR. `plan::bind` interns equivalent subplans only when parameters, binding sites and observation policies agree. Keep each use site's provenance even when sharing code. Reject cycles and unresolved wire metadata before publishing the handle.

A field handle binds descriptor identity, containing type, field number, use site, value kind, effective presence and Encode role. Check identity before lookup. Read a total implicit input scalar as a value, including its default. If assignment itself matters, require a presence-bearing representation. Preserve repeated order and real oneof identity. No borrowed Python buffer or mutable reflection object escapes into the plan.

<a id="value-adapter"></a>

#### 10.1.1 NAS-R07 · From object to `MessageValue` · PROPOSED

[LD-V](../schema/compilation-design.md#ld-v) binds an immutable per-site role. `MessageValue` carries ordinary content and any checked assertions identified by field and occurrence. They are part of one value argument. `DecodedMessage` retains the received observations independently. No public validation method, caller Context or mutable plan slot is needed.

| Adapter | Ingress rule | Failure witness |
|---|---|---|
| Shared Protobuf object, generated or reflected | Omit `OutputOnly` slots from the read set, even when nonzero. Expose their roles to the caller. Use the presence API before reading any `Checked` value. | A stale readback of 2 changes a derived value of 1. |
| Presence-bearing Protobuf input | Use explicit presence directly, including zero. Reject a mismatched descriptor. A distinct checked projection needs its own binding. | A getter without a presence query converts an absent assertion into zero. |
| Rust typed input or Python typed mapping | Use `Presence<T>` or key membership. Reject undeclared keys, writes to read-only keys, nulls and invalid types. Do not coerce a Boolean into an integer. | A truthiness check loses zero, false or empty bytes. |

1. Snapshot the necessary input under budget or borrow an immutable view for both passes. Validate the role, active case and required fields. Keep assertions separate from selection facts. Reject a missing required input as `MissingRequiredField` and a forbidden key as `InvalidStructuredValue`.
2. Compute a checked measure per indexed path. Apply [§4.4.1](../schema/semantic-contracts.md#value-bridge) before publication. On mismatch keep the derivation rule, path, expected and actual numbers and unit. No source bit offset is implied for an object error. Unwind under §10.2.
3. Emit from the same snapshot. Check staged end against measure, then commit once. Never patch caller storage. Budget the snapshot, comparison, staging and rollback data. A mutable object cannot be reread between measurement and emission to change the result.

On Decode retain active zero observations even if a projected Protobuf object serializes no zero tag. When converting a decoded result into new writable content, preserve active cases and repeated order and drop derived observations from the input projection. A direct submission of an explicit checked field is still an assertion. The display JSON in §10.3 has no implicit Encode contract.

### 10.2 Checkpoints and errors

Each frame saves the entry position, region, scope depth, value and retention marks, fact-log mark, and writer mark. The writer journals the original byte **and ownership mask** before the first change to an existing byte in that frame. Truncating the vector alone cannot undo a low-nibble write. Child commit keeps undo records needed by ancestors. Failure replays edits backwards, discards appended bytes and staged values, restores cursor and scope, and preserves actual charges. Budget the journal before mutation.

| Event | Rust result to inspect | Distinguishing case |
|---|---|---|
| RV-01/02 | `wire::take` advances only after checked bounds and charge. `wire::put` stages a masked write. | Write 3 into A0, then fail a sibling. Restore A0 and mask F0, including after a nested commit. |
| RV-03/04 | `rules::resolve` uses bound scope and index. `layout::finish` checks the tail and exit predicates before export. | Missing fact in item 2 cannot borrow item 1’s zero. Preserve failure path before unwinding. |
| RV-05/06 | `layout::repeat` charges before starting each item. `layout::select` separates a borrowed fact from a consuming read. | Check the marker without taking it twice. Reusing a selector must leave the cursor unchanged. |
| RV-07 | `plan::dispatch` returns a scoped entry. `adapter::handoff` passes a bounded view and a sub-budget. | Reject a short return or unaccounted usage. Restore the parent before returning a typed failure. |

Capture phase, category, source identity, instance path and optional absolute bit position before rollback. A delegated error keeps its inner cause and translates the local position once. Enforce [§§6–7](../schema/semantic-contracts.md) even if a faster implementation fuses nodes. Shared ownership alone gives no isolation guarantee. Interleave two calls on one plan, exhaust one budget and require the other call to match isolated execution, including ordered facts and errors.

<a id="rx-frame"></a>

#### 10.2.1 NAS-R01 · Receiver checkpoints · PROPOSED

`plan::bind` freezes the policy, slot map and recovery owner in the use-site plan. `layout::repeat` owns a per-call frame with scope identity, next physical index, per-slot ranks, ordering state, optional remaining count and a mark into the diagnostic log. Only `CallState` owns mutable storage. See [§4.7.1](../schema/semantic-contracts.md#receive-policy).

| Phase | Rust obligation |
|---|---|
| Probe | Check for end before attempting an item. Pre-charge an attempt once, including attempts that later skip or finish a residual. Peek through a bounded view. Use checked subtraction before slicing. |
| Stage | Keep the tentative outer slot and rank outside the child checkpoint. Dispatch only the chosen body. A typed local event carries its owner, rule and certified end. Propagate any other error. |
| Recover | Undo child edits including nested diagnostics and live allocations. Skip known excess without allocating its payload. On suffix discard keep the valid prefix. Reserve diagnostic storage and charge uncovered bytes before advancing. |
| Commit | Advance once and update the physical ordinal for a complete item only. Keep the original index on surviving values. A residual closes the frame without an item. A later fatal error unwinds all tentative output while preserving failure position and cumulative charges. |

`DecodedMessage` exposes effective values and required ordered disposition records through retained data. Never synthesize skipped fields in JSON or re-encode them from diagnostics. Interleave two calls on one plan. Failure to reserve the second record in one call must not affect the other's counters or outcome.

<a id="selector-frame"></a>

#### 10.2.2 RV-06 · Selector state and ownership · PROPOSED

The immutable `SelectorPlan` stores ordered component readers, predicates, miss action and rows keyed by CaseId. A row contains a framing rule, branch reference or disposition, and a span ownership map. The bound frame end is computed per call. Reuse a plan only after comparing the effective static bindings, scopes, direction, rules, limits and fallback. A type name or hash match alone is insufficient. Shared code can serve two directions with different rows.

<a id="row-index"></a>

**RV-06/07 · Proposed index.** [LD-TABLE](../schema/compilation-design.md#ld-table) resolves descriptor references before publication. Store each immutable decision once. Forward entries and reverse candidate lists point to its stable row identity. The target distinguishes a local member, an entry and a non-value action. A branch key alone cannot identify the owning union.

Keep the current binding, acquired spans and selected row in the call frame. Transfer claims and header facts once at dispatch. On a local choice return to the enclosing continuation. Charge lookup, candidate checks and frame work, including misses. A failed transfer restores the checkpoint and retains charges. No shared mutable last-row cache or retry under a different direction.

| Call-local state | Transition and checks |
| --- | --- |
| `SelectorFrame` | Save parent checkpoint and instance path. Acquire a bounded `SpanView(start, width, raw)`. A parent take records a consumed span. A probe leaves a pending claim. |
| `Decision` | Resolve the tuple once. Freeze CaseId for presence, L and branch. Check L arithmetic and child end before borrowing the child region. Never publish a tentative fact outside its frame. |
| `SpanClaim` | Only the designated consumer can move a pending claim to consumed. Verify the exact start and width. Borrowed projections have no mutable cursor. Commit requires all claims discharged, including skip paths. |
| `BitWriter` | Stage checked contributions and a written mask. Reject a second writer even for identical bits. Merge once under the span mask. Preserve neighbors in both edge octets of an unaligned span. |

On error, retain the diagnostic offset. Undo tentative facts, claims, cursor and staged output including edge masks. Retain spent budget. Drop views at frame exit. Sibling instances and concurrent calls have separate frames. Only [receiver recovery](#rx-frame) may turn an eligible failure into a bounded skip. No retry under a different binding.

<a id="count-frame"></a>

#### 10.2.3 RV-05 · Bounded count execution · PROPOSED

`CountPlan` belongs to the immutable selected row. It stores the domain, scoped count slot, optional item plan, minimum widths and continuation. A per-call `RepeatFrame` holds the instance path, parent limit, n, completed count, cursor and checkpoint. Keep the physical index separate from the length of the result vector.

- **Enter.** Resolve the row once. Check n, available space and budget before reserving storage. Represent no list separately from a selected empty list. Neither schedules an item at zero.
- **Step.** Charge before work. Borrow a bounded child cursor under [§4.7.2](../schema/semantic-contracts.md#count-domain). A child may narrow it again. Drop the borrow before committing its end and incrementing the physical index. A failed item cannot fall through to the suffix.
- **Exit.** Return the exact list end to the sequence. Validate its suffix, then close the parent region. Scope all component facts to their own item. Publish only after parent checks. On failure unwind tentative items, facts and staged writes. Retain diagnostics and charges under [receiver recovery](#rx-frame).
- **Send.** Validate branch identity, checked item count and measured lengths before writing a shared control octet. Use checked integer conversions. Reuse the selected row across measurement and emission. No inactive vector contributes a length or consumes budget for its elements.

<a id="match-frame"></a>

#### 10.2.4 RV-03/04/05 · Scoped summaries · PROPOSED

[LD-M](../schema/compilation-design.md#ld-m) builds `MatchPlan` from the declared subtype or projected size. For NAS-R05 use two independent presence flags per description and one count capped at 16 per IE. The value 15 is the declared bound. The value 16 identifies the first excess. These are internal observations. They add no fields to the public value and consume no wire COUNT slot.

`MatchPlan` stores the resolved owner, repeated edges, typed branch guard, comparison, cap and diagnostic rule. It is immutable. `MatchFrame` belongs to one call and one owner path. It stores a bounded counter and witness paths. A path uses original physical indices. No borrowed payload survives its child frame.

1. At entry initialize each counter to zero. Stage contributions only after length, branch, value and occurrence checks. A skipped item consumes its authorized extent without adding a match. A selected send alternative contributes once, even if measurement and emission visit it twice.
2. At child exit run local checks in declared order. Publish no local flags to a sibling. On Keep merge only the requested parent contribution. To preserve the first excess witness, retain at most the first k matching paths in order per staged summary. With parent count a<k, a crossing child supplies its (k−a)th match. A final count alone cannot locate that match.
3. Check [§4.3.2](../schema/semantic-contracts.md#match-count) before owner commit. On failure restore the checkpoint, including tentative merged paths. Preserve the finding and charges. An outer skip discards all inner contributions. A saturated counter does not license early success, dropping later faults or skipping charges.

For fixed plans, charge per visited edge, predicate, merge and witness copied. Bound live path storage by the sum of cap × maximum path size over active summaries. Reject plans beyond configured limits. Never store these counters in a shared ProfilePlan or retain them across calls.

<a id="support-plan"></a>

#### 10.2.5 RV-07 · Excluded cases · PROPOSED

`ProfilePlan` owns the [LD-U manifest](../schema/compilation-design.md#ld-u). A bound dispatch edge selects an ordinary node or `Unsupported(CaseId)`. Keep the latter as a terminal result with no missing child pointer. Reuse ordinary Selector and presence checks. Preserve each caller's origin when sharing a node. Keep the message path, element indices and charges per invocation.

- Decode validates the enclosing frame and acquires the discriminator once. Apply any earlier prescribed occurrence handling. An ignored duplicate never enters the child. At a cut report scope, operation, rule, indexed path and start bit of the deciding field. Stop before reading excluded bytes. No delegate, scan, skip or sibling follows.
- Encode validates the selected variant and selector agreement before measuring its body. Missing or conflicting selection facts follow the value error contract. A selected cut fails even during sizing. Report the value path without inventing a bit offset. A Decode exclusion alone says nothing about Encode.
- On either cut unwind to the call checkpoint. Discard tentative facts, counters, values, spans and output, including earlier successes. Return no committed cursor or bytes. Keep spent budget and the diagnostic. Earlier fatal checks or failed charges win. Keep `UnsupportedRequiredConstruct` for Load and `Unsupported` for a recognized exclusion. Neither permits NAS-R01 recovery.

<a id="failure-state"></a>

#### 10.2.6 NAS-R08 · Terminal failure and accounting · PROPOSED

Keep the [logical checkpoint](../schema/semantic-contracts.md#fault-contract) separate from the [accounting state](../schema/semantic-contracts.md#charge-contract). Keep both per call. A diagnostic retains stable identifiers and indices without borrowing discarded storage. It records the failed action, stage, class, optional dimension and absolute bit position where defined. Capture these before changing the cursor. Preserve delegate-local cause and translate the origin only once.

| Transition | Required behavior |
|---|---|
| Check | Use already admitted facts. Check arithmetic and containment before the next read. Do not look at the next byte. |
| Charge | Compute all increments and required holds without mutating counters. A refused charge changes none. A fused operation must preserve the first failing substep and all earlier charges. |
| Stage | Secure journal entries before changing bytes or masks. Update the charged coverage separately from reversible ownership. A successful child keeps its undo records until its ancestors commit. |
| Recover | Only a bound receive disposition may undo a child and advance to a verified endpoint. Retain prior work and charge skip and reporting. Exhaustion unwinds the call. |
| Fail | Release live frames, scratch space and unused holds. Retain cumulative usage, high-water marks and the selected diagnostic. Never allocate or re-enter a delegate to report a terminal failure. |

Load publishes no partial plan or cache entry. Decode publishes no partial value, retention or end. Encode restores prior bytes and masks and discards appended data. A private writer that returns a vector publishes it only on root success. For T8 compare both the public result and the internal accounting trace. This does not require an extra public API.

### 10.3 Decoded result and optional views

V1 proposes one complete bounded message per call. `DecodedMessage` owns the typed value, consumed bit count and required retained data. A partial stream needs a separate framing decision. Views are derived from the result. They do not change wire acceptance or add another protocol operation.

For tool output, use field names, explicit choice labels, ordered arrays, uppercase hex bytes and decimal strings for 64-bit integers. Omit absent fields and keep false, zero and empty values. Preserve logical bit length. A diagnostic view may add `SEQUENCE`, `CHOICE`, `SEQUENCE OF`, T/L/V spans and offsets when captured. Never reconstruct original spans from canonical re-encoding. Without captured spans report them unavailable. Raw bytes require explicit display opt-in and a separate size cap.

With branch `short` selected and payload zero, the candidate JSON value is `{"mode":{"short":0}}`. A missing optional `mode` yields `{}`. A diagnostic record for a synthetic `21 01 00` TLV can state `SEQUENCE / mode / CHOICE short / T[0,8) L[8,16) V[16,24)`. Presentation alone cannot guarantee lossless replay.

<a id="ordered-runtime"></a>
#### Ordered layout execution · PROPOSED

Use the [C1–C4 and C6 contract](../schema/semantic-contracts.md#six-layout). No placement handler, anchor lookup table, seek opcode or old Schema translator is part of the candidate. Bind immutable masks, source sites, child order, end expressions and checks in ProfilePlan. Store the active cursor, parent limit, tentative ownership, instance path and marks only in CallState.

Reuse the [failure protocol](#failure-state). A child success merges into the parent journal. Keep the parent's mark until its own exit checks and charges succeed. Restore staged bytes including untouched neighbor bits on abort. Retain cumulative use and peak evidence outside the journal. A fused read must observe the same first excluded bit and the same ordered precharges as its canonical actions. Disable fusion when this cannot be demonstrated.

<a id="minimal-runtime"></a>
### 10.4 Six executable forms · PROPOSED

Follow [§§4.9–4.12](../schema/semantic-contracts.md#minimal-core) within Load, Decode and Encode. Preserve MessageEntry and DispatchTable as immutable binding data. The following operations carry no additional node entry charge.

- C4 uses the scoped index through plan::dispatch. Freeze evidence and target in the invocation. Charge actual probes in the canonical order. Registry entries require unique matches even if local choices allow priority.
- A message edge checks depth, frame storage and rollback capacity before entry. A shared definition cannot cache the caller's path or return position. Release a frame on every exit. Surviving values remain live under the parent.
- C1 checks the byte extent before borrowing, allocating or writing. Charge new physical coverage once, steps for work, allocation and concurrent live storage separately. A view may replace a copy only with equivalent observable charges and lifetime.
- C10 alone calls adapter::handoff. Reserve before transfer, check the response before advancing and use §7.3 even for a failed child. Roll back provisional data on a later suffix error. Retain the call record and spent usage. No retired tag, compatibility parser or indirect execution table enters the plan.

<a id="basis-runtime"></a>
### 10.5 Executing a projected slot inside a region · PROPOSED

Use [LD-B](../schema/compilation-design.md#ld-basis) and [IR-P1–P6](../../verification/formal/formal-verification.md#basis-proof). Keep the projection in immutable C4 data. Evaluate only demanded evidence in the current frame. A direct Boolean indexes its outcome without a second lookup. On No stage the absence bit and bypass the child. On Yes stage only after the selected child succeeds. Preserve the field site for errors. Never create a dummy value, frame or physical occurrence for No.

A C3 guard installs a checked ceiling before entering the body. C2 runs its own tail and ordered checks while that ceiling is live. On success return to C3 for its tail, restore the parent limit and resume. On failure preserve the original witness, roll back child state and retain charges. Check exhaustion at the actual failing action even if its cursor is identical to the preceding one. A streamed check cannot publish or change the order of failures.

<a id="closure-runtime"></a>
### 10.6 Ownership across parameter boundaries · PROPOSED

Use [LD-PARAM](../schema/compilation-design.md#ld-param) to enumerate the immutable graph. Include optional tail edges in depth, liveness and cycle checks. The helpers below run only at an owner's scheduled site. Do not implement a second interpreter in a table, a trait object supplied by a profile, or a recovery callback.

For a keyed C6 occurrence, reserve the attempt, acquire the C4 evidence once and validate the selected frame before body access. Bind the current physical rank, then apply the local event rule. A preclassified Skip never enters the body. On a listed local violation retract the body checkpoint, retain its costs and settle the excluded span once. On Keep stage the indexed slot and permitted facts. Check projection capacity before mutation. The outer checkpoint covers both outcomes. A later fault leaves no returned prefix. A failed charge is never recoverable by a row.

On send validate membership, direction and order, measure in the bound dependency order, then emit through the designated owner. A measurement that re-enters a delegate, a sort that changes stable occurrence order, or a fused exit that changes a refusal point requires rejection unless the independent schedule explicitly permits it. Compare the full prefix at each checked action under [the proof plan](../../verification/formal/formal-verification.md#closure-proof).

<a id="quant-runtime"></a>
### 10.7 Counting actual work · PROPOSED

The [finite comparison](../../validation/nas/nas-schema-mapping.md#quant-nas) is a design experiment. Future instrumentation should distinguish a site from its visits. Record the operation, phase, frame, owner and rule, requested vector, admitted debit, first fault and publication decision. Include the absent path, failed attempts, frame lifetime and peak storage. Keep physical coverage separate from work done while inspecting the same span.

To evaluate fusing adjacent optional decisions, first replay the canonical new schedule with exact and deficient budgets. A constant index can share selection evidence. It may not read an inactive child, skip a charged transition or advance a diagnostic. Compare output, retained values and failures before measuring time. Keep instrumentation internal. No public API change.

<a id="budget-runtime"></a>
### 10.8 Preserving logical charges during fusion · PROPOSED / NOT_IMPLEMENTED

Follow [LD-BUDGET](../schema/compilation-design.md#ld-budget). One physical lookup may supply multiple decisions. Advance the logical charge position in CallState separately. Do not reserve the sum in advance. At each request apply §7 of the [semantic contracts](../schema/semantic-contracts.md#charge-contract) before exposing its effects. Stop on the first failed request. Keep the original occurrence and source location for unwind.

A fused pair with two unit requests and one unit left must reach the second request with the first unit spent. If the first action itself rejects, never request the second. Compare ordinary and specialized plans at each prefix, including both-denied cases. Report measured time and peak storage separately from logical debits. No public API or production change.

<a id="schedule-runtime"></a>
### 10.9 Executing a selected template · PROPOSED / NOT_IMPLEMENTED

Use [the compiled binding](../schema/compilation-design.md#ld-schedule). Share immutable operands and site identifiers only. Keep occurrence, current logical site, temporary selection and checkpoint in CallState. In B the paired result must survive a child return without leaking to another instance. In C a local branch may use a fixed target. Call the same ordered precondition, charge and effect operations as A. Never enter an inactive body or publish a later slot on an earlier fault.

Measure the peak while the parent is live. Include the pending projection and resume state in B, template temporaries in C, and any extra stack or allocator capacity. A target that adds observable allocation or depth must satisfy [the same ledger](../schema/semantic-contracts.md#schedule-contract) or stay disabled. For future evaluation compare cold Load and repeated execution separately. Record resident plan and shared code bytes, peak scratch, branch counts and latency on the same workload. Keep every refusal and rollback in correctness comparisons.

<a id="storage-runtime"></a>
### 10.10 Physical representation of ProfilePlan · PROPOSED / NOT_IMPLEMENTED

Use immutable contiguous tables with typed indices under one plan owner. Distinguish TypeId, NodeId, FieldId, binding and source indices even at equal widths. Keep table references relative to their owner. An inline operation retains a stable logical ID through its use map. No per-edge reference counting or per-field heap object is required by this design.

The [sizing experiment](../../validation/nas/nas-schema-mapping.md#storage-nas) assumes 32-bit words. The following is a packing hypothesis. No native Rust layout or persistent format is fixed.

| Record | Words | Proposed contents |
|---|---:|---|
| Type | 6 | Identity, field start and count, body or empty marker, parameter reference, provenance |
| Node | 4 | Kind and flags, typed operand reference, child or range reference, logical site |
| Field | 8 | Tag, owner, declaration type, parameter block, child or inline opcode, order and flags, directional binding base, source |
| Directional binding | 3 | Reader or writer policy, scope and frame arguments, continuation or disposition |
| Dispatch row | 3 | Normalized key reference, target, policy or inverse link |
| Rule | 6 | Identity, kind and status, operand start and count, adjacency reference, source |
| Parameter | 2 | Typed label and flags, immediate value or resolved reference |
| Support index | 3 | Origin, rule, decision reference |

Variable operands use checked ranges into the appropriate tables. Store large literals separately. Mapping to an index does not discharge the referenced payload. Reject overflow before narrowing. Convert to host indices only after bounds checks. No reliance on pointer layout, enum padding or unaligned native reads. Keep typed rules and mandatory provenance reachable for the plan lifetime. Exclude temporary interning maps from the steady state and include them in the Load peak.

For validation record actual record sizes, alignment, lengths, capacities, retained descriptor and dictionary bytes, allocator overhead, build peak and per-call peak independently. Compare single and multiple live handles. Account for a common allocation once. Preserve logical charges when a cache hit avoids physical work.

<a id="residual-runtime"></a>
### 10.11 Rule operands and finite relations · PROPOSED / NOT_IMPLEMENTED

Reuse the rule header and its source reference. The operand range is typed by a representation tag. Candidate sizes below use 32-bit words and 4-byte alignment. They price payloads within the [accounting model](grammar-coverage.md#residual-count).

| Payload | Words | Contents |
|---|---:|---|
| Fixed width or width table | 2 + 2 per case | Key slot and default with flags. Each bounded case packs direction and key, then width and policy. |
| Alias | 4 | Owner, primary key, alternate key, width and operation flags |
| Length without cases | 4 | Prefix, extent source, measure with flags, width binding |
| Count without cases | 6 | Count and list slots, minimum, maximum, source, scope binding |
| Recovered sequence | 2 + 2 per step | Owner and mode, then source site and slot or terminal sentinel |
| Finite check | 4 + 2 per coordinate or member, plus data | Mode and counts, key domain, state domain, data offset. Each descriptor carries a resolved slot and typed flags with width or ordinal. |

For K keys and S target states, a bitmap needs ceil(K × S / 32) words per rule. Check k < K and s < S for nonnegative indices before computing i = k × S + s. Read bit i mod 32 in word floor(i / 32), least significant bit first. Check all products and ranges before allocation and indexing. Zero padding has no semantic state. A dense mask uses one word per key for S ≤ 32. Runs use pairs of start and mask. Exceptions use pairs of key and mask with a default in the header instead of the data offset when data follows the descriptors. Order and case limits are checked at Load. Use a wider admitted representation on overflow or reject if none exists.

A lookup alone cannot report a failed binding or replay a prefix. Keep the original diagnostic and charge schedule where required. Price extra schedules, wide keys and referenced data separately. Never turn a missing coordinate into zero. See [compilation](../schema/compilation-design.md#ld-residual).

<a id="availability-runtime"></a>
### 10.12 Typed condition operands · PROPOSED / NOT_IMPLEMENTED

A predicate owns ordered tests and typed constants. Its use binds a target, operation, slot map, charge sites and exits. Each test reads one value, presence fact or communication direction. It has explicit Yes and No successors. A failed demand leaves at the current logical site. A [finite relation](#residual-runtime) can serve a completed check only after the [availability analysis](../schema/compilation-design.md#ld-availability).

- Use checked slot indices and import ordinals. A parent populates imports from the current instance at the verified checkpoint. An absent child has no readable value slot. Keep unresolved, absent and present states distinct.
- Keep published results in CallState. Prefer passing a selected decision directly to its consumers. A reused result requires the same predicate, bound inputs, operation, frame instance, element ordinal, live checkpoint and fact versions. Invalidate on mutation, rollback and scope exit. Never memoize a failed or unavailable read as No.
- Keep logical visits, original charge points and diagnostics even on a physical cache hit. If those cannot be reconstructed, execute the original tests separately. Bound any cache in the call budget. No global result cache is required.

<a id="cycles-runtime"></a>
### 10.13 Execution after dependency analysis · proposed / unimplemented

[Load](../schema/compilation-design.md#ld-cycles) retains the schedule and checked slot references in the immutable plan. Keep graph traversal state in the builder. Keep current bounds, cursor, occurrence and fact version in CallState.

- Decode validates the end against the parent before computing the remainder. A bounded frame may have an unavailable selector. Only a retained occurrence publishes its typed key. If deferral is authorized, retain a bounded range and its owner under budget. Invalidate it on rollback or scope exit. Never retry using an ignored duplicate.
- Encode takes presence from the supplied instance. Measure a selected shape independently, check agreement with the derived prefix and only then commit the dependent output. Reject a measurement that re-enters its own pending selection.
- Preserve original debit, error path and rollback at each logical action. A later check may observe a value only after commitment. No runtime SCC solver or global pending queue is required.

<a id="presence-runtime"></a>
### 10.14 Presence evidence at a use site · PROPOSED / NOT_IMPLEMENTED

The [contract](../schema/semantic-contracts.md#presence-contract) needs the observed span, effective disposition and selected value in invocation-local state. Reuse current occurrence slots where proven sufficient. On Decode, suppress publication of ignored values. A diagnostic can retain a bounded span without exposing that value as an operand. Return the diagnosis to the caller. Network actions belong to the procedure. On Encode, check supplied presence and parent legality before committing bytes. Preserve the first failing checkpoint and budget prefix on every exit. No new public argument, per-field allocation requirement or state in ProfilePlan follows.

<a id="joint-runtime"></a>
### 10.15 Executing a specialized site · PROPOSED / NOT_IMPLEMENTED

A loaded [specialization](../schema/compilation-design.md#ld-joint) depends on an entry and a live occurrence. Bind the direction at entry and the item index on descent. Use the checked general path for uncovered cases. Never reuse a prior item's outcome. An omitted comparison leaves its required evidence, fault location and budget event in order.

On Decode keep the outer end as a hard cap. Stop a counted child after its last complete item. Check remaining length before exposing a sibling. On Encode derive the count and measure the selected items before publishing a prefix. On truncation, overflow or budget exhaustion preserve the specified first failure and rollback boundary. Exercise empty lists with a nonempty tail and a second item whose selector changes. No invocation searches the static witness tables.

<a id="extent-runtime"></a>
### 10.16 Enforcing a child budget · PROPOSED / NOT_IMPLEMENTED

For Decode apply the [capacity rule](../schema/encoding-rules.md#extent-encoding) before allocating for a count, at the first authorized point in the original error order. Validate remaining bytes again after a variable child returns. Preserve the index and evidence of the current occurrence. On an uncounted remainder loop every accepted item must advance. A rejected child cannot commit a sibling read. Keep any authorized local skip within its owning region.

For Encode measure the selected representation with checked arithmetic. Include a conditional prefix only when active. Validate width and joint capacity before publication. Inject truncation, allocation failure and budget cuts at each child boundary. Compare the original cursor, committed output prefix, first failure and rollback. Auxiliary state belongs to the invocation. Keep the immutable plan independent of packet lengths.

<a id="rebuild-runtime"></a>
### 10.17 Executing reconstructed declarations · PROPOSED / NOT_IMPLEMENTED

The immutable plan needs ordered events, source identities, action operands and recovery targets after [expansion](../schema/compilation-design.md#ld-rebuild). Discard the authoring mode once validation and diagnostics are bound. Use the same execution path for generated and explicit actions. Store the active limit, budget, continuation, staged output and pending diagnostic per call. The plan may share an operation while preserving a distinct caller and origin.

For the [local model](../../validation/nas/nas-schema-mapping.md#rebuild-nas), exhaust both octets and work immediately before a span. Report the octet refusal without advancing or charging. Inject an ordinary fault after a charged event. Restore the cursor and suppress publication while keeping its cost. Repeat after returning to a parent. A compiler that collapses these cases changes the [contract](../schema/semantic-contracts.md#rebuild-contract).

<a id="syntax-runtime"></a>
### 10.18 Retaining evidence across syntax changes · PROPOSED / NOT_IMPLEMENTED

After [loading](../schema/compilation-design.md#ld-syntax), the runtime sees resolved operations and immutable lookup rows. Keep the source site, wire key, selected member, active limit and receive disposition distinct. Evaluate a guard only with authorized evidence. A missing key never authorizes a speculative read. Keep each occurrence until the applicable duplicate policy has run. A host union may already have lost the earlier member.

Keep per-call evidence out of the shared table. A failed admission preserves cursor and usage. A paid action that subsequently fails follows the original rollback contract. Before Encode, resolve the allowed inverse using the supplied key or an authorized canonical choice. Reject ambiguity before committing output. The [field audit](../../validation/nas/nas-schema-mapping.md#syntax-nas) leaves allocation and budget equivalence open.

<a id="inherit-runtime"></a>
### 10.19 Executing a shared prefix · PROPOSED / NOT_IMPLEMENTED

Use [resolved bindings](../schema/compilation-design.md#ld-inherit). Keep body operations and prefix masks immutable. A call owns its active limit, cursor, remaining allowances, selected occurrence, scratch value and pending diagnostics. Sharing a type must not transfer an identifier, remaining length or paid event from another occurrence. Do not add a template entry fee. Preserve the original charge site for every shared carrier. On failure return the same first error and origin. Keep paid usage, unwind the same scope and publish no partial value.

The [Python comparison](../../validation/nas/nas-schema-mapping.md#inherit-pb) tests the generated message surface. Raw option readers require the revised descriptor import. The independent Rust lowering still requires [refinement evidence](../../verification/formal/formal-verification.md#inherit-proof).

<a id="surface-runtime"></a>
### 10.20 Consuming normalized bindings · PROPOSED

After [admission](../schema/compilation-design.md#ld-surface), execution receives resolved arguments, stable field identities and policy references. Keep diagnostic origins in a separate immutable table keyed by use site. No syntax switch, extra read or budget charge belongs in a traversal. Preserve failure order before formatting source details. A host-language keyword may require an accessor in a binding. It cannot rename a field, add a carrier or alter a plan node. Test the [binding and execution obligations](../../verification/formal/formal-verification.md#surface-proof) independently.

<a id="bit-runtime"></a>
### 10.21 Executing resolved bit layouts · PROPOSED

Consume the [compiled positions](../schema/compilation-design.md#ld-bit) without a direction switch per field. Store immutable relative spans or mask fragments. Keep the active origin, available limit, acquired carriers and staged writes local to the call. Reuse only under the same origin, instance and lifetime. Check availability before a load. Never shift by the host word size. Use bounded fragments for wider values. Preserve sibling bits, fixed values and parent rollback. Coalescing a physical load must preserve logical first failure and all prior charges. No new public API or execution budget dimension follows.

<a id="scalar-runtime"></a>
### 10.22 Scalar normalization at the loader boundary · PROPOSED

The [loader](../schema/compilation-design.md#ld-scalar) resolves common options and role evidence before interning. Share immutable type kernels only with identical execution parameters. Keep use-specific path, direction, parent, guard and error provenance at the calling edge. Preserve typed measures through checked conversion. Do not key execution on author spelling or add a role lookup per packet.

Decode keeps parent authorization before access. Encode measures active content independently and stages masked writes. Preserve the original charge order and commit boundary. Inject failure at every charge, check and publication point under [SC-P5–P6](../../verification/formal/formal-verification.md#scalar-proof). This is a design obligation.

<a id="rel-runtime"></a>
### 10.23 Executing resolved associations · PROPOSED

The [loader](../schema/compilation-design.md#ld-rel) resolves rule strings and group metadata once. Use immutable typed indices at execution. Share payload kernels without merging arm identity, effective source or failure path. Keep the active ancestor instance and parent end in the invocation. No additional public argument is required.

A selector lookup consumes no extra wire octet. Preserve any original key acquisition and charges. Decode keeps unknown, ignored and unsupported exits distinct. Encode validates the member and measures the selected child before publishing. Inject a late failure after staging and check rollback under [RL-P5–P6](../../verification/formal/formal-verification.md#rel-proof).

<a id="field-runtime"></a>
### 10.24 Runtime representation of field overrides · PROPOSED

After [Load expansion](../schema/compilation-design.md#field-load), share immutable type bodies. Store effective source, binding index, repetition, alias and boundary references in occurrence slots. Represent absent source separately. Keep declaration locations for diagnostics. Python retains native members and repeated containers. Verify any presence unavailable from the host before conversion.

Use checked indexes and the active parent region for I/O. Never redispatch by rule string. Unsupported uses take the specified rejection path. Decode borrows a bounded slice. Encode commits staged output after validation. Preserve failure charges and publication boundaries in both directions. See [FD-P5–P6](../../verification/formal/formal-verification.md#field-proof).

<a id="keys-runtime"></a>
### 10.25 Rule indexes and occurrence slots · PROPOSED

The [loader](../schema/compilation-design.md#keys-load) resolves checked symbols into immutable rule references tagged by kind. Partition shared plans by validated catalogue identity. Retain origin, alias, size domain, order and authorized region in each occurrence slot. Python application messages keep native classes and repeated containers. Generated key enums belong to option modules only. The host must never encode an enum ordinal in a protocol message.

Execute resolved references directly. Lookup consumes no wire data. Decode checks bounds and progress incrementally. Encode measures before commit. Preserve the specified diagnostic path, charges and rollback. See [BK-P6](../../verification/formal/formal-verification.md#keys-proof).

<a id="rg-runtime"></a>
### 10.26 Runtime boundary for the Registry · PROPOSED

Resolve rows and intern original IDs at [load](../schema/compilation-design.md#rg-load). Bind type, occurrence, role and step to stable plan slots. Distinguish executable, semantic-only, delegated and incomplete domains. Generated keys cannot widen support. Access slots directly at runtime. Store declaration provenance and reverse IDE indexes separately. Avoid per-packet string lookup.

The Python adapter reads parent presence or indicators before the sequence. Repeated containers have no independent presence. The Rust design retains parent presence, regional remainder and raw count until commit. Never expose partial values on failure. See [RG-P1–P6](../../verification/formal/formal-verification.md#rg-proof).

<a id="rp-runtime"></a>
### 10.27 Path and count slots · PROPOSED

Under the [compilation design](../schema/compilation-design.md#rp-load), type plans share the reference graph. Instances keep parent presence, selection, limit, raw count and retained count separately. Check selected external capabilities on demand. A payload-free branch allocates no dummy bytes. A local skip discards only affected staged values and retains resource charges. Encode checks branch compatibility during measurement. Python reads parent presence and never calls `HasField` on a repeated field. See [LS-P1–P6](../../verification/formal/formal-verification.md#rp-proof).

<a id="cu-runtime"></a>
### 10.28 Unit projection · PROPOSED, NOT_IMPLEMENTED

Shared rows store CaseId, action and an optional child index. CallState holds the raw key, region end, selection and checkpoint per instance. For an explicit empty member Python uses `SetInParent()` and `WhichOneof`. The independent key form checks evidence before accepting an unset payload. For receive-only discard track raw count, retained count and loss separately to prevent unintended transmission. Restrict re-encoding when the value bridge loses a required distinction. Allocate no wire placeholder for a unit. See [obligations](../../verification/formal/formal-verification.md#cu-proof).

<a id="jr-runtime"></a>
### 10.29 Joint selection indexes · PROPOSED, NOT_IMPLEMENTED

ProfilePlan shares predicates, slices, framing plans and child types. A site references allowed rows, direction and region. Keep audit Cartesian products out of runtime tables. Look up candidates by sparse key or small bit domain, then test remaining predicates.

CallState keeps raw header, interpreted key, item end and checkpoint by parent instance and list index. Siblings cannot inherit selection state. Read and charge once. On ignore discard staged children and retain costs incurred. Preserve the first failure location on overrun. Recovery requires a verified independent boundary. Generated Python classes still expose the original members. Reverse indexes locate declarations and generation evidence. See [proof obligations](../../verification/formal/formal-verification.md#jr-proof).

<a id="ot-runtime"></a>
### 10.30 Executing open items · PROPOSED, NOT_IMPLEMENTED

Extend [shared indexes](#jr-runtime). Store object set reference, key acquisition, boundary source and disposition table in the plan. Track item end, raw count and effective count per instance in call state. Publish staged values after their owning region completes. Ignore rolls back values while retaining byte and work charges. Check reserved domains and carrier permissions during send measurement. Ordinary encoding does not recover ignored items from diagnostics. See [proof plan](../../verification/formal/formal-verification.md#ot-proof).

<a id="oc-runtime"></a>
### 10.31 Object tables and block completion · PROPOSED, NOT_IMPLEMENTED

Reuse the shared indexes for [open items](#ot-runtime). Compile forward key and reverse member tables. Keep legacy kinds in the exporter. Call frames retain active bounds, raw occurrence history and trailer progress. Empty branches create no synthetic member. Schedule trailers only on first completion of the logical block. Check remaining length before reading. Discard staged output on failure while retaining resource charges. Reuse the same decision for measurement and writing. See [wire rules](../schema/encoding-rules.md#oc-wire).

<a id="ub-runtime"></a>
### 10.32 Path-dependent trailer scheduling · PROPOSED, NOT_IMPLEMENTED

Keep expanded rows, available bounds and successor guards in the compiled plan. Expand ranges only at load time. A runtime frame retains the parent end, list end and segment origin. Restore the parent end after closing a child region. Dispatch completion for empty blocks too. Execute enabled successors once. Measurement follows the same branch. Keep type-specific diagnostic interventions outside the generic runtime. See [compilation constraints](../schema/compilation-design.md#ub-load).

<a id="pe-runtime"></a>
### 10.33 Shared ordered plan · PROPOSED, NOT_IMPLEMENTED

Rust measurement, writing and reading traverse one [guarded plan](../schema/compilation-design.md#pe-load). Each active frame holds cursor, region end, carrier origin and budget. Measure lengths from values. Check remaining capacity before borrowing a child slice. Commit the child end and restore the parent region. Record the first failing field and absolute offset. Publish no partial value before atomic commit.

No trailer scheduler or old rule export is needed. Keep NAS type-name branches out of the runtime. Diagnostic interventions on the validation branch isolate counterexamples only.

<a id="es-runtime"></a>
### 10.34 Structural traversal program · PROPOSED, NOT_IMPLEMENTED

The Rust loader compiles [resolved types and constraints](../schema/compilation-design.md#es-load) into shared subplans. Authors provide no instructions. Reading, measurement and writing share role, selection and region descriptors. Keep output positions separate from input evidence. Allocate length, count, lookahead and budget state per invocation. Map provenance to a type or use site. Charge skipped child regions too.

Reject unresolved dependencies at compile time. Preserve precise causes for independently isolated unsupported paths. Never guess skip lengths from NAS type names. The experimental Go backend serves differential testing only. Rust need not generate historical rule tables.

<a id="v1-source"></a>
### A4 binding and invalidation · design only

[The ledger](../../verification/formal/traceability/TRACEABILITY.md#v1-claims) owns claim IDs. All targets below are proposed responsibilities. No production symbol, build or implementation proof exists for this revision.

| Claims | Proposed target | Required simulation and negative case |
|---|---|---|
| T0, T1, SU-P1 | descriptor::read, load::lower, plan::bind | Preserve extension bytes, provenance, S → I → D and site closure. Lost required option or late cut publishes no handle. |
| T2, T3, RV-02 | wire::take, wire::put, layout | Relate bit positions, parent limits, scopes and ownership masks. Check before access. Compare cursor, offset, undo and usage after a failing sibling. |
| T4, T5, T6, T7 | rules, layout, value, error, budget | Compare selection, ordered projection, Encode measurement and emission, retained evidence, first refusal and charges. Test inverse only on compatible inputs. |
| T8, SU-P5, ST-P5 | plan, call state, delegate boundary and Python adapter | Isolate simultaneous calls. No unselected invocation. Check terminal failure, presence, lifetime, cancellation and release of reservations across the ABI. |

For each build record crate, qualified symbol, source and generated-code revisions, target, toolchain, flags, dependency lock, extraction or verified wrapper, and correspondence with the shipped body. Start from related states. Each concrete transition must match an abstract step or bounded internal work with a decreasing rank. Relate every exit including failure and prove termination. Track unverified compiler, parser, unsafe code, delegates, PyO3, CPython ABI, linker and wheel packaging as explicit trust assumptions. Recheck affected dependencies on any change to those inputs. A changed parser can invalidate T0 realization even when source text is unchanged. CI and model lemmas alone do not close T8.

## 11. Whole-design engineering acceptance (not Lean acceptance)

A local Rust slice is not an implementation gate. The complete generic design is ready for implementation only when:
- its input/output types and units are unambiguous;
- its state transitions and ownership rules are explicit;
- success, failure, boundary, and composition examples are worked;
- the design does not contradict adjacent constructor rules;
- error and atomicity behavior are defined;
- the corresponding Rust API/module boundary is clear;
- tests can distinguish a correct implementation from plausible incorrect implementations.

Lean encoding and universal theorems are optional future strengthening. They are not prerequisites for the whole-design engineering acceptance gate. Owner acceptance and explicit authorization are still required.


## 12. First detailed wire-design reference

The detailed contract for the initial low-level design example is [Wire Primitives, Primitive Fields, and Sequence](wire-primitives-design.md). Use it to validate the consistency of the generic definitions. The WIRE-001..WIRE-020 cases are design acceptance examples. They do not authorize implementing this slice before the complete generic design is accepted.


## 13. Primitive POC status

The POC now has a BitRegion-bounded read/write path, explicit rejection of zero/oversized widths and out-of-range values, checked bit-capacity arithmetic, and negative tests for failed-write atomicity. This remains a microbenchmark/semantic POC, not the production generic Codec. Do not treat it as validated until an Actions run for the exact source commit executes the expanded tests.


## 14. Existing NAS Schema is the starting point

Use the pinned NAS and NEWNAS snapshots in `examples/` for requirements and counterexamples. Load targets the new source contract only. Record the new declaration or exclusion per requirement without reading legacy descriptors at runtime.

Do not add Schema-specific runtime branches. Do not ask the Schema to change merely because a proposed Rust API is inconvenient. Record a genuine source expressiveness gap separately and resolve it through the minimal-change process before implementation is authorized.
