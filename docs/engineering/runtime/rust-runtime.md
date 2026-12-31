> **Scope:** Rust-facing API, value model, presentation, ownership, errors, resources and refinement mapping. The normative wire and constructor semantics are owned by [semantic-contracts.md](../language/semantic-contracts.md). This document maps the proposed engineering contracts to Rust; it must not invent or redefine protocol behavior.

# Rust Runtime Design

[Current obligations](../verification/traceability/TRACEABILITY.md#assurance-map) · A7-COMMON-001 · A7-COMMON-002 · A7-COMMON-003 · A7-COMMON-004 · A7-COMMON-005 · A7-COMMON-006 · A7-COMMON-007 · A7-COMMON-008 · A7-COMMON-009 · A7-COMMON-010 · A7-COMMON-011

**Status:** design baseline, pending review  
**Date:** 2026-12-31

[C1–C11 responsibilities](#constructor-review) · [Initial view scope](#view-scope) · [One call](#runtime-flow) · [Value Model](#value-model) · [Physical representation](#value-storage) · [Ordered blocks and borrowing](#rank-layout) · [Private construction](#builder) · [Byte ownership](#payload) · [Formatted Output and three protocol examples](#formatted-output) · [Detail records](#detail-layout) · [Lifetime and budgets](#lifetime) · [Freeze review](#freeze-review) · [Public API](#public-api) · [Formats](#format-contract) · [Dump 2.0](#dump-layout) · [Markers](#format-decision) · [Complete examples](#format-examples)

## 1. Role and lifecycle

Rust is the target implementation language. Go is a reference baseline, not a blueprint. The runtime derives from the Schema source contract and the normative generic semantic contracts.

Semantic lifecycle:
- load(self-describing source, limits) -> immutable ProfilePlan or LoadError;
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
| layout | Sequence, choice, repeated, nested, bounded regions |
| rules | Wire-executable conditions, presence/layout rules, length/count, scoped references; preserve semantic-only condition metadata without execution |
| placement | Static ownership and anchor checks lowered to existing forms |
| value | Typed X and presence, with a separate PB binding |
| presentation | [Read-only views](#formatted-output), coordinate projection, visibility and view limits |
| error | Typed error categories and source/runtime locations |
| budget | Explicit limits, reservations, usage and peaks |
| profile | Bind profile metadata and contracted delegates at the boundary. Keep protocol-specific branches outside the core. |

Initially these can be modules in one crate. Split into workspace crates only when dependency direction or build isolation requires it.

## 3. Ownership and execution state

A loaded ProfilePlan is immutable and shareable (for example via Arc). Each Decode/Encode call owns its cursor, scope, budget, and output state; concurrent calls share no implicit mutable state.

Cursor operations are checked and bounded by the current parent region. Nested execution receives a child region and explicit scope; success restores the parent scope and bound with the actual return cursor. Failure restores the checkpoint after selecting the fault. Repeated instances have explicit identity/index. Conditions read only declared, available dependencies. Failed Encode does not return a successful partial wire message.

Avoid unsafe Rust in the core unless a measured need is demonstrated and a separate safety argument is reviewed. Prefer slices, checked arithmetic, explicit bounds, and typed errors.

## 4. Errors and support behavior

At minimum distinguish malformed/contradictory descriptor, unsupported required construct, unresolvable declared dependency, truncated input, invalid length/count, invalid discriminator/unknown required branch, bounds/overflow, value not encodable, resource budget exceeded, and delegated operation failure.

Use [Semantic Contracts §6.3](../language/semantic-contracts.md#fault-contract) for precedence and offsets. Unknown or unsupported required metadata fails closed. An enum variant does not establish support.

## 5. Protobuf integration

Protobuf supplies descriptors and a public binding for X. It dictates neither internal storage nor protocol bytes. Preserve scalar interpretation, explicit presence/default distinction, repeated order, oneof selection, nested identity, and required custom extensions.

Allow dynamic reflection at Load. Bind stable handles there. Keep repeated string lookup out of hot paths. Measure the choice of handle layout.

## 6. Concurrency and performance

An immutable ProfilePlan may be shared concurrently; call state is isolated. No hidden session state is kept. Shared caches require semantic-preservation arguments and concurrency tests.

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
9. ordered masks and C4 entry selection,
10. NAS adapter and real DescriptorSet conformance;
11. PFCP adapter after NAS generic boundaries stabilize.

Each step needs independent semantic examples, positive/negative/boundary tests, engineering design contract mapping and exact-head CI. Do not implement all constructs in one large port.

## 8. Design and proof synchronization

Rust implementation design proceeds concurrently with Language design and mathematical formalization. Every proposed Rust module and externally observable behavior must map to a stable requirement ID, source Schema construct, independent semantic definition, and proof obligation. Before implementing a semantic path, identify its source Schema option, design section, state/error/boundary contract, Rust type/function, theorem/lemma or explicit unproved obligation, and acceptance tests. Record exact symbols and commits in the shared traceability ledger. Rust design decisions may generate proof obligations; formal analysis may require Rust design changes. Neither is a one-way downstream activity. See [Language–Rust–formal assurance correspondence](../language/language-implementation-proof.md).

If code reveals that a design is incomplete, do not silently invent behavior. Stop at the boundary, document the missing decision, and obtain an explicit contract update before treating the behavior as supported. An authorized prototype must be isolated and labeled PROTOTYPE — NOT CONTRACT. After implementation, review the Schema/Rust/test diff together and record exact-head CI and compatibility impact. If Lean artifacts exist for the changed semantics, check them for drift as additional evidence. See [Generic Codec Design Agent instructions](../architecture/AGENTS.md) §12 and [Formal Verification Agent instructions](../verification/AGENTS.md).


## 9. Implementation-oriented semantic mapping

The mathematical contract is a design aid. Rust implementation must be driven by explicit state and ownership contracts, not by translating notation mechanically or copying Go control flow.

### 9.1 Core Rust representations

The following are proposed representations; names may change during implementation, but their invariants must remain.

| Semantic concept | Rust representation | Required invariant |
|---|---|---|
| Octet | `u8` newtype or validated byte boundary | Values are always 0..=255 by Rust type |
| Wire | Call-local Decode slice, private Encode buffer | A retained view needs an immutable owner or a copy. Publish only complete output. |
| BitPos | Checked bit position | Convert to a machine index only at the storage boundary. |
| Coordinate | `Coord { frame: FrameId, offset: BitCount }` | Bind unit and origin once. Resolve only against the live instance under [frame conversion](#frame-access). |
| Region | `Region { start: BitPos, end: BitPos }` | Half-open; start <= end <= parent/wire bound |
| Cursor | `Cursor { pos, region }` | Every read checks region before advancing |
| FieldId | stable source/message/field identity | Never confused with runtime repeated index |
| InstancePath | small owned path or stack-local path | Repeated instances remain distinguishable |
| Presence | `Absent \| Present(T)` | Present(default) differs from Absent |
| Knowledge | explicit enum inside CallState | NotYetAvailable/contradictory are not coerced to false; no caller-missing state |
| ProfilePlan | immutable owned graph, shared by `Arc<ProfilePlan>` if useful | No per-call mutable cursor/facts stored in ProfilePlan |
| CallState | per-invocation derived fact environment, cursor, budget and scratch values | Concurrent calls are isolated; no caller-supplied protocol Context |
| Write ownership | bit mask/interval ownership metadata | Active fields cannot silently overlap |
| Budget | Typed counters and limits | Cumulative usage and peaks never decrease. Live and held resources can fall. |

Use `usize` only at the memory/slice boundary. Keep semantic units explicit and use `checked_add`, `checked_mul`, and checked conversions before indexing or allocation. Do not use `wrapping_*` or unchecked casts for wire lengths and offsets.

### 9.2 Operation contracts for review

The public Python Codec holds the admitted plan. Rust receives an explicit immutable handle. The table states core obligations. See [Public API](#public-api) for the proposed Python calls, error families and lifetime rules under #9 and #13. No caller-supplied Profile, protocol Context, Parse or Validate step. Limits and optional presentation preferences cannot supply a missing wire fact.

| Operation | Required inputs and successful result | Rejection and lifetime |
|---|---|---|
| Load | One self-describing source with exact descriptors, versioned options, imports and registry contract, plus limits. Resolve one compatible profile. Return a handle with entry, operation and support scope, including exclusions. | No partial plan, support list or cache entry. A failed replacement leaves the prior generation intact. |
| Decode | One bounded immutable message and limits. Use the admitted ROOT or DISPATCH. [RC1 §4.3](../language/semantic-contracts.md) requires an exact octet-aligned root. Return a snapshot of X, K in bits equal to the full input bit length, and required R. | No successful prefix on trailing data. A call-local borrow cannot escape. Any retained range needs the owner or copy in [§21](#payload). No committed K on failure. |
| Encode | A compatible writable value and limits. Bind the entry and read X and assertions H once. Stabilize choices, order and delegate measurement evidence through writing. Return whole octets after extent, ownership, coverage and exit checks. | No implicit replay of R or Detail, no filling a missing choice, padding a partial root or exposing a partial writer. |
| Result views | Value JSON and tree read the snapshot. Select optional capture before Decode. Detailed views require matching evidence. PB export creates an independent object. | A downstream failure cannot change a committed Decode. A combined facade must state whether outputs publish together. Under a joint promise publish neither on failure. |

A partial stream or caller-selected root would need its own framing and admission contract. Do not infer it from internal cursor returns. A structured failure carries the bound phase, category, source or operation identity, indexed path, defined bit position and deficient dimension where applicable. Preserve accounting and rollback evidence even if the facade does not expose internal identifiers.

<a id="policy-refinement"></a>
**A7 choice and execution.** Apply [Semantic Contracts §16.3](../language/semantic-contracts.md#execution-adequacy). Bind the authorized policy and cost version to the checked plan or build configuration. Isolate per-call state. For choices expressed by MessageValue under an existing interface, preserve branch, explicit zero and absence. Do not invent an argument to repair a representation gap. Decode uses wire discriminators and cannot guess from hash iteration order.

Verify returns, errors and rollback at each exit. For failed precharge check the denied action, location and prior charges including recovered children. Pin the policy before comparing concrete Rust outputs. Testing membership of a single result in the allowed set cannot establish policy consistency.

### 9.3 Schedule, failure and publication

Load checks the finite invocation DAG in validation phase and source order. Break dependency ties by stable source identity. A call checks its handle, operation and bound entry without reinterpreting Schema. CallState owns the frame stack, guard facts, physical and effective indices, pending diagnostics, checkpoints, coverage, charges and private outputs. The schedule below applies [Semantic Contracts sections 6–7](../language/semantic-contracts.md#fault-contract) at each action. The error list in §4 gives no global ranking. A required fact missing at its scheduled read yields InvalidConditionState. Report a domain error at the field start, excess data at the first unconsumed bit and a static error without a wire position by source identity.

| Step | Decision and counterexample |
|---|---|
| Known facts | Follow the active dependency order. Check available facts, arithmetic and known domains before constructing an address. A disabled branch contributes no child access. Late evidence is not a false guard. |
| Containment | For an ordinary read crossing the tighter inner end report OutOfRegion. If the input ends first or both ends coincide report TruncatedInput at the first excluded bit. Do not look ahead for a preferred error. |
| Precharge | Before each protected action check the full ordered demand including reservations. Denial reports ResourceExhausted at the action start, with no effect of that action. Checking newly read data may itself require a paid step. An already terminal fault precludes later charges. |
| Execute and return | Use the selected child once. Restore the parent scope and bound, propagate the child's actual end q. The declared owner applies its tail policy and checks exactness where required. Root Exact precedes root exit assertions. A short self-delimiting child may leave a sibling. |
| Arbitrate and unwind | Resolve pending protocol diagnostics at their declared point by bound priority, physical position and stable rule. Stop immediately on unsafe access or denied precharge. Freeze the selected fault before undo. Restore cursor, facts, indices, values, evidence, bytes and writer masks. Keep paid work, first-touch coverage and peaks. |
| Recovery or commit | Only the authorized outer handler at an independently verified boundary can recover a classified event. It pays for recovery. Never recover a budget failure or support cut. A child commit is private to ancestors. Root publication is last. Protect a failure path requiring no fresh allocation or charge. |

<a id="constructor-review"></a>
### 9.4 Executable responsibilities and source trace

**PROPOSED · NOT_IMPLEMENTED · #9.** Trace a requirement through its use site even when it has no instruction of its own. The [support matrix](../architecture/grammar-coverage.md#support) owns the source forms and A3 obligations. The six execution forms are C1–C4, C6 and C10. C5 and C11 share C4, C7 resolves ownership in the ordered layout, C8 is a typed edge and C9 uses C1. Keep each source ID through specialization. No extra entry debit follows from a trace label.

For each admitted operation, join the pinned artifact, entry, source path and rule to the IR use, plan edge, direction, phase and original decision order. At run time extend that identity by the instance path and physical ordinal where applicable. Keep the effective index separately. A shared node address cannot stand for a use. A static rejection ends the trace at the source. A plan action without an original source needs its lowering justification.

**Proposed Rust responsibilities.** The names below identify internal operations for review. Each row binds the appropriate typed plan data to an isolated CallState. Decode stages a value or disposition and returns an exclusive bit position. Encode measures against the frozen input and records decisions for private emission. Both follow §9.3. The last column selects additional checks in the [single ledger](../verification/traceability/TRACEABILITY.md#constructor-cases). Read A6.009 as A6-COMMON-009, and likewise for the other layers. Apply the common checks below to every row.

| ID | Load and owner | Decode witness and distinguishing failure | Encode witness and distinguishing failure | Debit or state to inspect · additional obligations |
|---|---|---|---|---|
| C1 | `wire::scalar` and `wire::bit_slice` bind width, order, domain and mask. | RV-01 reads A3 as 5 then 3 over widths 3 and 5. A short input fails at the first excluded bit. | Write 5 and 3 to obtain A3. Reject 8 in the high slot. For Bits(3) accept A0 storage and reject A1. | Check bit work, newly covered octets and atomic slice storage. A6.006, A6.007 |
| C2 | `layout::sequence` binds slots in wire order and `rules::check_exit` binds the ordered folds. | RV-04 accepts adjacent a,b. On the framed-key domain detect the first broken pair in a,c,b even if projection hides c. Preserve the witness. | Emit the packet echo after the body. Reject a conflicting supplied echo at the equality check. Check a zero-width child even with no output. | Charge transitions, visited operands and comparisons. An exit cannot read wire. A6.009 |
| C3 | `layout::bounded` binds units, prefix ownership, suffix reservation and tail. | RV-02 enters at 16 in [8,48). Prefix 2 returns 40. Prefix 4 crosses the tighter ceiling at 48. | A-F2 emits 02 01 07 after clearing the received assertion. Reject stale 03 at its comparison. | Price extent derivation and tail separately. A denied tail prevents the later receive assertion. A6.006, A6.007 |
| C4 | `rules::select` binds the selector and structural inverse. `layout::branch` invokes the chosen edge. | R2 selects beta on probe two. With one step left after the key, deny beta at bit 24 before framing. | R1 sends key 0 with no arm as 00 and key 1 with selected zero as 01 00. Reject crossed requests. | For table send charge the inverse and forward visits once during measurement. Reuse the row. A6.008 |
| C5 | `rules::project` binds the optional C4 result to available wire facts. Reject a flag depending on its own guarded extent. | RV-03 retains a present zero on Yes. No returns the incoming child cursor. A required unavailable fact cannot become No. | Require the value on Yes. Reject even a supplied zero on No. Preserve submitted presence until that check. | Charge actual guard and references. On No keep prior peek charges, with no synthetic probe or child. A8.001 |
| C6 | `layout::repeat` binds the count domain, decreasing measure, stop rule and recovery boundary. | The packet keeps two of four. RV-05 First(1) consumes the second B without retaining it. Strict fails there. | Emit two retained items in the packet. Reject two outgoing singleton B values. R3 rejects an earlier marker inside proposed items. | Charge attempts including skips. Preserve physical history through recovery. Check tail and stop ownership. A5.005, A6.005, A7.006 |
| C7 | `placement::partition` resolves spans to C2 and active children. Preserve [group atomicity](#frame-access). `wire::claim` checks the physical write map. | RV-07 resumes after an empty block at its returned anchor. Reject a reachable gap at Load. | RV-01 joins E0 and 1F masks. Reject overlapping primary masks at Load. Check runtime coverage before publication. | Count a shared octet once per direction. Preserve each real operation and undo changed mask words on failure. A6.003, A6.009 |
| C8 | `layout::call` binds MessageId, imports, exports and continuation. Reject a cyclic value edge. | With successive parent flags 0 and 1 only the second child exports the guarded value. A cached flag from the first parent loses the second child. | Resume at the child's measured end before a sibling byte. Fail the enclosing exit after child success and expose neither child nor bytes. | Reserve the live frame, restore parent scope and ceiling, retain the failing path. A6.009, A7.009 |
| C9 | `wire::octets` binds checked extent, alignment, retention and replay rights. | RV-07 preserves 00 02 exactly. Deny two octets in a one-octet inner frame before copying. | Replay both bytes including 00. Missing required replay data fails. Present empty remains distinct from absent. | Preserve stipulated logical copy charges even when borrowing. Price actual copies and retained owners separately under [§23](#lifetime). No implicit inner call. A7.010, A8.001 |
| C10 | `profile::delegate` binds version, type, extent, error and settlement. Reject a missing required binding without invoking it. | RV-07 requires a typed result and exactly two input octets consumed. Reporting success after consuming only one breaches the contract. The extent applies to the input, not the size of the returned object. | Accept an exact bounded output. Reject a short result without retry or opaque fallback. Reuse contracted measurement evidence. | Apply [handoff accounting](#delegate-settlement). Settle once, even on failure. Mark unverifiable usage at the full reserved upper bound and stop. A7.010, A7.011 |
| C11 | `load::bind_entry` proves Unique dispatch. `rules::select` binds the C4 Entry and continuation. | A short key fails at acquisition. A complete miss follows its declared rule. RV-07 selects Unsupported at a known cut before child access. | For a writable row with unique key 05 emit 05 once after forward confirmation. Distinguish [static ambiguity from missing input](#entry-errors). | Preserve the original probe order and one advancing owner. No body charge at a cut. A5.004, A6.008, A8.005 |

**Common controls.** Use the [composition witnesses](../architecture/grammar-coverage.md#composition), [packet](../architecture/grammar-coverage.md#packet), [R1–R3](../architecture/grammar-coverage.md#rc1-regressions) and [freeze corrections](../architecture/grammar-coverage.md#review-cuts) with their stated scopes. Each fragment has its own assumptions. A generic row does not expand an admitted protocol domain.

- **Load.** `descriptor::extract` → `contract::resolve` → `load::admit` → `plan::build`. Apply A5.001–006 as applicable, A6.001–004 and A7.008–009. Check the [source rejection order](../language/compilation-design.md#source-rejection) with A-F3 before publication. Price scans, temporary state and overlapping generations. Start without a cross-load cache. A rejected replacement leaves existing handles usable.
- **Execution.** For each use check A6.006 on receive and A6.007 on send. Apply A7.001–005 and A7.009–011. At each scheduled action `budget::precharge` checks all eight dimensions in [contract order](../language/semantic-contracts.md#charge-contract). For a new prefix maximum, test the exact need and one less on that component with others sufficient. At the lower limit deny the first unaffordable action. Also test simultaneous deficits. A plateau cannot isolate a later action by lowering that limit.
- **Unwind.** `error::freeze` retains stage, code, phase, stable owner, source use, rule, indexed path and, where applicable, row, test ordinal, bit offset and deficient dimension before `layout::restore`. Check child return, recovery and ancestor failure separately. Release live occupancy, retain paid prefixes and peaks. Apply A8.002 and A8.005 at the public boundary. Use A7.007 only for compatible round trips after independent directional checks.

**Joint acceptance example.** Read the packet with its own binding. The body covers [24,136) bits. Four physical items yield two retained values. R explains [80,104) and [104,128). The trailing echo ends at K = 144. On the retained projection the send body occupies eight octets and the complete output occupies twelve. The prefix and count are framing here. Use SpanCase in A-F2 for a separately supplied Checked assertion. Compare the separately specified send bytes. Changing the received echo from 05 to 04 must undo the staged body at scope exit. Replaying all 18 input octets also fails the send comparison even if those bytes decode successfully.

<a id="entry-errors"></a>
#### C11 · At which stage can the key be resolved?

Apply the [send order](../language/semantic-contracts.md#candidate-keys) to an entry with two writable octet keys 05 and 06 leading to the same type T.

| Evidence | Required outcome | Observable work |
|---|---|---|
| Both keys fit the same request. No distinguishing column or approved canonical representative exists. | `load::bind_entry` rejects the ambiguous binding before publishing any plan. | No trial Encode, even if one body happens to fit. |
| The admitted binding requires an independent key. An otherwise valid request omits it. | Encode reports `MissingRequiredField`. A supplied key 256 fails its domain with `InvalidStructuredValue`. | Retain earlier charges. Neither reaches the inverse debit, row probes or body. |
| The key is 05. | Resolve the inverse once, confirm the original forward row and measure the selected body. | Reuse the decision. Only its owner emits the key once after measurement succeeds. |

<a id="frame-access"></a>
#### C1, C3, C7 and C8 · Frame and access ownership

Use [coordinate frames and units](../language/semantic-contracts.md) and [order and ownership](../language/encoding-rules.md). `placement::partition` binds each offset to a frame kind, source identity and unit. Convert octets to bits with checked arithmetic. Load rejects missing or incompatible bindings. A shared plan retains the relative expression for a dynamic origin.

`layout::call` installs the live message origin and extent in CallState for this occurrence. `layout::bounded` narrows the active region. `wire::to_abs` checks the instance and offset domain, adds the origin once with checked arithmetic and checks the requested span against the active bounds before access. Use an end position only as a boundary. A stale internal frame is an invariant failure. Freeze absolute locations for errors and retained evidence before popping the frame. Restore the parent on both exits. Do not let an escaped handle resolve against a later occurrence.

In RV-02 the parent begins at bit 8. A child message occupies [24,40). After its first octet, `AT_BIT=8` asserts absolute 32 against the returned cursor. It never seeks. Using the parent origin gives 16, inside the parent but outside this child. Reuse the same plan at child origin 48 with extent 16 and expect 56. Check both directions and reject reuse of the previous frame.

For `GROUP_BITS=8`, `wire::scalar` preflights the entire group, precharges the acquisition as one action, then acquires once and validates members left to right. Encode checks the members and assembles one private word with disjoint masks before its single write. Preserve separate scheduled checks and their charges. For a 4+4 split with only four bits inside a tighter inner region, fail containment at the first excluded bit before reading or charging either half. With all eight bits available but insufficient acquisition budget, refuse at the action start. Neither case stages a nibble or changes coverage. Retain any earlier entry charges. Two independent sequential fields can pay for the first nibble before the second fails. Matching final masks alone cannot justify that rewrite.

<a id="delegate-settlement"></a>
#### C10 · Reserve, execute and settle

For each operation and use, `load::admit` binds the interface revision, exact extent, request and reply types, error map, retention, transaction guarantees and a versioned cost schedule. Require enforceable finite limits, a maximum child demand per dimension and protected settlement and undo. Reject a missing required contract or irreversible visible effect. Allow pure or transactionally staged effects only. Keep any separate measurement charge and reuse its evidence. Apply the [eight dimensions](../language/semantic-contracts.md#charge-contract) independently of physical capacity.

`budget::precharge` admits the handoff and child reservation together. Denial leaves prior usage intact and makes no call. After admission `profile::delegate` invokes once with the reserved bounds. `budget::settle` converts the hold into verified usage once on either exit, releases unused capacity and accounts for child peaks over simultaneous parent occupancy. Stop on unverifiable usage, charge the full reservation as a marked upper bound and release the hold. A bound is never an observed peak.

For a verifiable report, map a contracted rejection using the pinned error map and checked child location. An unverifiable report stops at the handoff regardless of the claimed result. Treat this, a short success or a wrong type as a terminal delegate breach. Freeze the use, path, stage and defined location before unwind. Project the breach through DecodeError or EncodeError. Never skip, retry or fall back to opaque data. Undo staged effects on ancestor failure without refunding work or attained peaks.

**Settlement control.** Assume 4 evaluation steps already paid, 1 for handoff and a hold of 3 for the child. Fund all other requirements, including cleanup. Assume no other outstanding step holds at this event. At a cap of 7 deny the handoff with 4 spent. At 8 a short reply with verified usage 2 leaves 7 spent, releases 1 and publishes nothing. A valid reply followed by ancestor rejection keeps the same 7 plus later paid work. An unverifiable report leaves 8 marked as an upper bound. With a live parent of 4 bytes, a verified additional child peak of 2 and no higher earlier peak, record 6 bytes. Count no reservation twice.

**Batch B · first delivery restriction (B-F6).** Permit only pure computation and staged data wholly owned by the private result. Reject any required delegate with effects observable by another party, including transactional counters, callbacks or external writes, as UnsupportedRequiredConstruct at Load. No external commit protocol is implied. Native root success transfers private ownership to the binding. A failed Python delivery drops that result without retry, refund or caller publication. Successful delivery transfers it once. A later projection failure leaves the publication intact.

<a id="cost-one"></a>
#### Cost and selection revision 1 · B-F1

**PROPOSED · #9.** Fix the source closure, supported entry and direction, permitted responses, cost revision and selection policy before computing the [reference prefix](../language/semantic-contracts.md#schedule-bridge). Use the unique declared decision, including declared Priority, recovery and canonical representative where allowed. With several explicitly permitted sending alternatives use the first legal representative in declared order computable from current evidence. Reject a required binding lacking such a causal choice. Never resolve a forbidden ambiguity, including [C11](#entry-errors), by this policy. Keep the other legal outcomes in A6. No budget-dependent selection.

**Unit of refusal.** Each event below is one atomic vector in [§7 order](../language/semantic-contracts.md#charge-contract). Omitted components are zero. Apply §9.3 before the effect. A failed demand changes no component. Use the phase, source use, path, physical ordinal, operation and event ordinal before the effect. For wire access use its absolute start bit, for probes the selector entry, for exits the returned cursor and for Load the source path or artifact byte index without a wire offset. A semantic error retains its own §6 location. Release, unwind and diagnostic freeze are prepaid. Never combine successive events merely because their data are contiguous.

**Load.** Use [compilation order](../language/compilation-design.md#source-rejection). Fix declared artifact order and ascending byte order within each artifact. At entry admit one work step and 4,096 logical scratch bytes, including protected undo. Before parsing, acquire each descriptor byte as one event costing one scanned byte, one step and one retained byte. Parsing and interpreting that indexed copy add no scan debit. For a syntactically valid N-byte descriptor and scan limit N−1, with other funds ample, stop at index N−1 with N−1 scanned and N steps spent including entry. A zero scan limit stops at index 0 for N positive. With N available, the A-F3 source error remains eligible.

| Subsequent Load phase | Ordered work and logical storage |
|---|---|
| Index | Walk original envelopes in depth-first wire order. One step and 64 bytes per field occurrence at its key, including an enclosing message field. Skip opaque payload interiors. Charge each nested descent with one additional live depth and 64 frame bytes, released at return. |
| Resolve and validate | One step per attempted declaration, nested option, reference and static predicate in the prescribed phase and source order. One 64-byte record with each declaration or reference event. Validate the complete closure before pruning. For finite residual search visit candidates in declaration order then ascending domain order, one step per attempted assignment and per tested predicate. For each residual repetition requiring enumeration, use increasing iteration indices through the certified bound, one assignment event per index then the original predicates in order. A checked implementation summary must reproduce those logical cuts. For a repetition fully decided by the preceding static predicates no residual iteration is charged. A shortcut preserves the reference refusal sequence. |
| Lower and build | For each of IR and plan separately take one step and 128 bytes per logical source use, one step and 32 bytes per ordered edge or original decision row. Charge at the source occurrence before sharing, elimination or indexing. Check each admission invariant once for one step in dependency order. |
| Publish | One step to commit after all required bindings pass. Release scratch, temporary indexes and IR at this boundary. On any failure release the candidate and retain the prior generation. |

**Decode and Encode.** Start with a single call event of one step and 4,096 scratch bytes including cleanup. Use the incoming edge to enter the root message as well as nested calls. The schedule follows the original use tree, with checks and references at their semantic decision point. Count the following events only when visited.

| Event | Atomic charge and release |
|---|---|
| Message call, C8 | One step, one depth and 128 frame bytes until return. No second fee for the edge label. |
| Node, C2 and C3 | One step per execution node entry, one per C2 child transition including a disabled guard visit, one per boundary derivation, evaluated reference, predicate or exit comparison. A skipped child has no entry. Charge one step per attempted ComponentsTest row and per attempted test including its immediate operands. No extra synthetic comparison. |
| C1, C7 and C9 | One transfer event per scalar, bit slice, atomic group, prefix or octet span. Charge width in bits as steps for bit operations, length in octets for byte sequences even on loan. Add newly covered input or output octets to the same event. Count a scalar processed as one bit access of its full declared width. For an atomic group use its full width once, then separate one-step member domain checks in order on receive. Check send members before the single write. No per-member transfer. |
| C4, C5 and C11 | One step per inverse, original ordinary row, or direct guard predicate under [R2](../language/semantic-contracts.md#probe-order). Charge real references separately. No separate tuple-column, complement or already resolved Boolean fee. No synthetic entries for C5, C7, C8, C9 or C11. |
| C6 | One step and one instance per attempted item, including ignored items. A marker window of w bits costs w steps in one event, plus new coverage on receive. Apply the original window order even at the limit. One step per recovery decision and one per tail decision. Skips and residual consumption transfer the actual span once under the C1 rule. |
| C10 | One handoff step plus the entire child hold together under [settlement](#delegate-settlement). Apply the same rule for a separately contracted measurement. No duplicate owner debit for bytes already covered. |
| Finalization | One step per required coverage or equality check in its scheduled order. One step at root publication. The terminal marker itself is free. |

One check matching several descriptions costs once under the most specific row. Charge one step for each other explicit domain or constraint check. Pure checked address arithmetic and containment are included in the surrounding site. In Encode charge visits, decisions and checks during measurement, retaining a token per measured node. Charge each emission transfer in wire order, with one step per token read. No second entry, measurement, repeat or selection debit. Retain emission-only checks at their prescribed positions. A payload written from a measured delegate follows its contracted production and first-touch accounting.

**C2 folds.** For CountWhere use the completed projection at the owner exit. Walk declared tests in order and each collection in increasing retained index. One step per visited item, then one per evaluated reference and comparison in expression order, stopping at declared short circuits. Include the saturating update in the match decision. Immediately after the first match reaching each required threshold, before any later visit, atomically acquire one step and 32 bytes for its witness, referencing the stable occurrence path. Retain it through the owner decision and transfer it once if required in R or a diagnostic. Otherwise release it there. Continue visiting after saturation. Charge one step for each declared child summary merge in Keep order, including the saturating addition. Preserve original witness identity. A new threshold at merge uses the same immediate witness rule. Neither a physical fusion nor reusing a stored reference can remove a logical event. Charge the final threshold comparison separately after the fold. At the sixteenth EBI match with no steps left after comparison, refuse the witness at that occurrence before any upper-bound failure. No witness is stored on denial.

**Emission reads.** Build a logical tree with one token per successful measured occurrence of C1, C2, C3, C4, C6 or C10. Keep C1 members of a group distinct. Include composite nodes, zero-width nodes and a resolved C4 with no selected child. Exclude skipped descendants, eliminated source labels and call edges. Give each retained repetition its own measured subtree. An inline prefix, suffix or key owned by an existing node has no extra token. Sharing or fusing instructions cannot change this tree.

After the writer reservation, traverse once in depth-first preorder, root first. A node's first event is an independent atomic one-step read at its measured start, identified by its occurrence even when another node has the same start. Use it for every later action of that node without further token charges. Emit owned prefixes before children, visit children in measured wire order with ties in declaration then item order, then emit owned tails and run any emission-only exit checks. No second message-call, descent or transition debit for this traversal. Reserve traversal support during measurement within the retained tokens. For an atomic group read all member tokens in declaration order before the sole transfer at the group start. No token for the assembled word. Use each measured member start for its read. Never issue a transfer for an empty body.

**[Packet](../architecture/grammar-coverage.md#packet) cut.** After measuring twelve octets, acquire 24 logical bytes for output and masks without writing. At bits 0, 0 and 3 read the root C2, kind C1 and flags C1 respectively. Each costs one step. The next action writes A3 at bit 0 for eight steps and one newly covered output octet. With one step left and no output allowance, deny the kind read on steps. With three steps left and no output allowance, deny the group on output before steps. With ten steps and one octet left, deny the group on steps, leaving output usage zero. With eleven and one, pay the prefix and stage A3. All cuts assume other dimensions sufficient. No prefix is public.

**Storage units.** The root call event precedes the incoming message edge. A depth increment is one level. Each logical storage acquisition adds its byte count to cumulative allocation and to live occupancy together. Scratch remains live to root exit. With the corresponding node entry acquire 64 bytes for its private result or measurement token. At retention of a variable payload add its byte length once with acquisition, even on loan. Acquire 32 bytes with each required observation or recovery record. After measurement and before emission reserve the exact output octets and one mask byte per octet in one storage event. Keep records until root exit or the rollback removing them, including retained children. Release lowers live use only. Use [§23](#lifetime) separately for backing capacity. Implementations must bound actual storage, including all transient overhead, without shifting a logical refusal. A target that cannot back the schedule fails qualification.

<a id="error-one"></a>
#### Stable error projection · B-F4

**PROPOSED · revision 1.** Preserve the first applicable [semantic class](../language/semantic-contracts.md#fault-contract) as the public code unless a boundary below owns the failure. The operation selects LoadError, DecodeError or EncodeError. Preserve delegate stage inside the enclosing operation. A private diagnostic detail never substitutes for the public class.

| Cause at the first decision | Stable code and location |
|---|---|
| Illegal coordinate, zero numeric width, illegal width for the declared type or malformed option including Frame.99 | InvalidSource at its source occurrence. Keep the nested path. No wire bit. |
| Legal required feature outside the target, including a legal width outside the primitive implementation | UnsupportedRequiredConstruct at Load. A declared dynamic cut is Unsupported at the cut. |
| Conflicting primary ownership or a statically incomplete write map | ContradictoryOption for conflicting claims, InvalidSource for missing coverage. Use the first conflicting declaration or incomplete owner. |
| ValueOutOfRange, including RV-01 high three bits supplied as 8 | InvalidStructuredValue at the field start, bit 0 for the root example. Keep MissingRequiredField distinct. |
| Read past a boundary or unexpected tail | OutOfRegion at a tighter inner end, TruncatedInput at the input end including ties, TrailingInput at the first unconsumed bit. |
| Checked wire arithmetic overflow or budget denial | ArithmeticOverflow at the expression, or ResourceExhausted at the denied event with the first deficient dimension. A budget comparison uses subtraction. |
| Invalid internal cursor, short internal writer after adequate reservation, or broken delegate contract | InternalInvariantViolation for an impossible engine state. Use DelegateContractViolation at handoff for the external breach. A valid contracted rejection uses its bound class and checked child location. |

For an external error use the contracted mapping only after settlement. A private primitive OutputTooSmall cannot escape as a public argument fault. Before reservation apply the budget rule. After reservation use the internal writer rule. Keep absent position distinct from bit zero. Apply the [Python preflight](../repository/repository-architecture.md#preflight-order) to carrier failures separately.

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

## 10. Runtime design dependency order (design only)

The following is a dependency order for completing and reviewing Runtime design. It is not an implementation authorization. Rust design, mathematical semantics and formal obligations are refined together. Production code for a feature remains gated on that feature's accepted contract and explicit Owner authorization:

1. **Wire primitives:** checked Octet/BitPos/Region/Cursor, fixed-width read/write, MSB-first bit access, explicit scalar byte order.
2. **Worked semantic examples:** shared-octet fields, unaligned fields, lower/upper values, truncation, parent-boundary crossing, neighboring-bit preservation.
3. **Transactional execution contract:** a small immutable ProfilePlan with Sequence of Primitive nodes; Encode and Decode the same fixture and independently assert each field and consumed boundary.
4. **Descriptor-to-plan mapping:** load one actual DescriptorSet and show exactly how its fields/options compile into that plan.
5. **Variable region:** add one length-prefixed bounded child with overflow and truncation tests.
6. **Presence/Choice:** only after a real Schema example closes condition availability and selector semantics.
7. **Repeat/Nested:** add finite bounds and scope tests.
8. **Ordered layout** Check continuations, overlaps, holes and guarded ownership against the [matrix](../architecture/grammar-coverage.md#composition).
9. **NAS source mapping:** map the existing full NAS DescriptorSet and representative real messages to the complete generic design. Record independent field and byte expectations.
10. **PFCP source inventory:** independently map PFCP framing and IE semantics. Identify reuse and genuine generic gaps before design freeze. PFCP adapter implementation follows only after the whole-design gate.

For every design item, record the exact supported and unsupported semantics. A working fixed-width prototype is evidence for that subset only. It does not close the complete generic design.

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

The detailed contract for the initial low-level design example is [Wire Primitives, Primitive Fields, and Sequence](../architecture/wire-primitives-design.md). Use it to validate the consistency of the generic definitions. The WIRE-001..WIRE-020 cases are design acceptance examples. They do not authorize implementing this slice before the complete generic design is accepted.


## 13. Primitive POC status

The POC now has a BitRegion-bounded read/write path, explicit rejection of zero/oversized widths and out-of-range values, checked bit-capacity arithmetic, and negative tests for failed-write atomicity. This remains a microbenchmark/semantic POC, not the production generic Codec. Do not treat it as validated until an Actions run for the exact source commit executes the expanded tests.


## 14. Existing NAS Schema is the starting point

The runtime design must be checked against the Jiesheng sources under `examples/` and the pinned inputs under `tests/fixtures/upstream/`. Do not design replacement protocol schemas. Define how the vendored Descriptor inputs and typed options are loaded, normalized, represented in CoreSyntax, and either supported or rejected.

Do not add Schema-specific runtime branches. Do not ask the Schema to change merely because a proposed Rust API is inconvenient. Record a genuine source expressiveness gap separately and resolve it through the minimal-change process before implementation is authorized.

<a id="runtime-flow"></a>
## 15. What survives one call?

**PROPOSED · #9 / #43 · 2026-12-31.** Start with the [logical components](../architecture/architecture.md#output-boundary) at dev `43dc15b1`. This proposal refines ownership and observation. The [semantic contracts](../language/semantic-contracts.md#effective-occurrence) still decide outcomes. Use the accepted #7 scope. Closing #9 requires the #8 conclusions and the frozen Language V1 contract. Independent review and Owner acceptance under #10 remain pending.

Consider two identical list elements. They may share one compiled body. A receiver can keep the first and ignore the second. Which bytes belong to each? A plan node identifies neither occurrence. A generated object may contain only one element. Keep the following lifetimes separate.

| Owner | Construction and access | Release or publication |
|---|---|---|
| Load → ProfilePlan | Check descriptor identity, version, entry, capability and static source bindings. Share immutable type bodies. Retain the binding from each use to its source occurrence, role, branch and wire owner even after inlining. | Publish the entire admitted plan or a Load error. Plan handles keep metadata alive. No input or invocation state in the plan. |
| Decode → CallState | Borrow a stable bounded input. Own the frame stack, checked cursor, facts, core budget, provisional values and required evidence. Each child records its region, return point and transaction checkpoint. | Commit to the parent only after exit checks. Only root success publishes the decoded result. Root failure drops provisional data and returns the specified error. |
| Encode → CallState | Freeze one version of the caller's writable value and assertions for measurement and emission. Use the plan's scheduled checks and write ownership. | Commit bytes only after coverage checks. Release the writer on failure. Never consume presentation data as input. |
| Result → adapters | Own immutable committed values and required observations. Copy escaping borrowed data within core limits or hold a charged immutable owner. Separate editable PB objects from this snapshot. | Release each owner after its last reference. An exported object cannot refer to stack frames, mutable Python buffers or recycled indices. |

A child recovery first restores its checkpoint. Only the authorized handler may commit the specified retained evidence and resume at the certified end. Keep paid work and peaks. A failed probe leaves no visible child. An exhausted core budget follows core failure rules even when detail capture is available. A shared plan can serve concurrent calls because each invocation owns its own transaction and capture state.

<a id="value-model"></a>
## 16. Value Model and the PB boundary

Use the existing [value bridge](../language/semantic-contracts.md#value-bridge). On Decode success `DecodedMessage` represents `(X,K,R)`. X contains effective typed values. K is the exact consumption endpoint in the declared unit. R contains required observations and diagnostics. Physical occurrences are the semantic sequence W. W need not be materialized in full. An optional presentation record in §17 cannot replace R.

| Shape in X | Identity and projection | Discriminating case |
|---|---|---|
| Leaf | Bind the declared type and exact value. Preserve bit length and order for bit strings, bytes for octet strings and numeric identity for enums. Keep any required original code separately in R. | A zero-length octet string is present. A normalized enum label cannot recover a reserved receive code. |
| SEQUENCE | Resolve fields by stable use identity in declaration order. For presence-bearing positions use `Absent` or `Present(value)`. | A present zero and an empty message differ from absence. Unavailable execution knowledge never becomes absence. |
| CHOICE | VALUE binds a selected PB case even for an empty message. Keep independent keys and caller selections. | EMPTY has a CaseId without a payload arm. An unset oneof alone proves neither EMPTY nor absence. See [§24](#freeze-review). |
| SEQUENCE OF | Preserve effective order and duplicates. Keep optional container presence outside the vector. Address each retained item by its logical index within the parent. | With physical actions Keep, Ignore, Keep, indices 0 and 2 map to logical 0 and 1. The middle item has no value index. |
| Bounded or delegated content | Attach a typed child only if its declared execution returned one. Carry opaque content as bounded bytes under its own type. | A recognizable prefix does not authorize another decoder. |

**Binding decision.** Check the generated class against the admitted descriptor and entry. Use the binding table for field numbers, oneof cases and presence support. A bare repeated field collapses absent and present-empty. If that distinction is promised, require a presence-bearing container or reject the incapable binding at admission. Apply the same collision check to implicit scalars. An empty getter cannot supply lost evidence. A PB object alone need not encode K or R. The result adapter must preserve their promised projection alongside it. See [the existing NAS audit](../profiles/nas/nas-schema-mapping.md#pb-scalar-presence).

**Editions candidate · #53.** Bind effective presence from the selected descriptor revision and the actual generated class. A bare scalar under an explicit file default needs no extra spelling. The same field under an implicit default loses the assignment of zero. Validate the class, effective field features and true group membership together at Load, even if names and tags agree. Follow [the reader decision](../repository/repository-architecture.md#descriptor-review) independently of the direct Python path. On import observe parent and case first, then presence, then value. Preserve explicit false or zero at the original use and index. Honor only the agreed assertion mode. Never manufacture H from an ordinary flag or recover an omitted assignment from a getter. A fresh export must not set absent children by touching a mutable accessor. See the [NAS cases](../profiles/nas/nas-schema-mapping.md#editions-presence).

**Editing.** Read an outgoing object into writable X and internal assertions H. Follow `Input`, `OutputOnly`, `Checked` and `ImplicitAssertion` at each use. Converting a received result into a fresh editable value starts with no assertions. Direct submission of a checked object retains explicit assertions, including zero. If a two-byte value grows to three, a derived length becomes 3. An explicit checked 2 conflicts. The old receive length remains 2 in the original snapshot. Never mix a new PB value with old positions or silently resurrect an ignored IE. Fresh sends require no receive history.

<a id="formatted-output"></a>
## 17. Formatted Output from one Decode

### 17.1 Evidence and lifetime

[Event records and worked examples](#detail-layout)

A formatter sees a read-only projection of a single result. It has no cursor, writer, rule evaluator or delegate. A value view needs only X and the matching type metadata. A wire view additionally requires verified evidence for every displayed claim. Call the optional capture `Detail`. R remains mandatory even with `Detail` off. `Detail` is local to this result. Never join by type name, cached plan index or byte equality.

| Record | Required interpretation |
|---|---|
| Snapshot | Bind plan revision, entry, input owner, invocation and visibility policy. A retained slice holds an immutable owner or a bounded copy. Charge the whole backing allocation if pinned. Release with the last result or view. |
| Occurrence | Key by parent occurrence, source use and zero-based physical ordinal at that use. Record disposition and optional logical path into X. Store the selected branch and references to observed selector inputs. A selector reference does not consume its bits again. |
| Framing and pieces | Record the declared form, ordered T/L/V, count, padding or data pieces as applicable, and the source owner of each piece. Keep raw, interpreted and derived facts distinct. Derived-only facts have no physical span. A container summarizes children without claiming a second write. |
| Recovery | Link only committed evidence to the disposition. Keep diagnostic path, first error location when defined, evidence end and resume point separate. Display skipped bytes only as authorized raw evidence. |

Use [Wire coordinates](../architecture/wire-primitives-design.md). Every piece lists absolute half-open bit ranges `[start,end)` in value order, MSB first within the displayed octet. Preserve gaps. For a contiguous child starting at bit b, local `[i,j)` maps to `[b+i,b+j)` after checked arithmetic and parent containment. For fragmented data intersect with each mapped segment and translate separately. Without a certified mapping, show local coordinates with a frame label or mark the absolute position unavailable. Never invent a continuous range. Dump rows sort by absolute octet, then bit position, then recorded ordinal. A dash denotes a bit outside the piece.

### 17.2 Capture and publication

1. **Off by default.** Skip `Detail` and the display tree. Do not retain an input solely for display. A later request may use available facts from X, K and R. Report `unavailable` for missing detail. Never reparse or invoke a delegate to fill gaps.
2. **Opt in before execution.** Reserve a separate bounded allowance for capture work, records, depth and retained storage. Stage records with the current scope. Roll them back with that scope, preserving only authorized recovery facts. Publish `Detail` only after root success. On root failure publish only the specified core error, never a partial value or dump.
3. **Isolation.** Precharge each optional action. On a denied charge or recoverable allocation failure, stop capture, discard `Detail`, release optional storage and report `limited` separately on success. Core checks, charges, peaks, recovery and first error stay unchanged. Bound combined physical storage separately, including allocator overhead. If isolation cannot be guaranteed, disable capture before running the core. Never borrow from core reserves.
4. **Render after commit.** Check snapshot identity. Apply visibility before serializing any labels, derived summaries, raw bytes or diagnostics. Unknown visibility defaults to hidden. Mask overlapping parent and child views, including the hex column. Limit traversal, depth and UTF-8 output bytes. On overflow return `limited` with no partial document. A mismatched snapshot or failed renderer yields a view error only. The committed result stays usable.

For a [single preselected view](#single-view), private preparation can move earlier only under the separate equivalence obligation. The reusable result still follows step 4.

**View selection.** Value JSON and value trees walk X without capture. Detailed JSON and trees join effective items to physical occurrences by logical path and list authorized ignored occurrences separately. A bit dump additionally needs actual bit pieces. Distinguish `complete`, `unavailable`, `limited` and a view error for the requested projection. Redaction is a visibility decision per item. Judge completeness against the approved view. A dump requested from values alone must report unavailable detail rather than silently substitute a value tree.

### 17.3 Reading the AuthenticationRequest example

Use `7E 00 56 07 02 00 00` as a synthetic structural example for [NAS 2.4.0 / v8](../../../tests/fixtures/upstream/README.md). The [five complete documents](#format-nas) replace the initial excerpt that placed framing inside a value node. That draft did not distinguish the two orders or expand the low nibble. In [1.0](#format-contract), keep the typed node independent of its wire rows. The six records in [§22.4](#detail-layout) remain a smaller storage illustration. Do not use their size as the cost of all five documents.

### 17.4 Counterexamples for review

The PFCP and NGAP cases below use the 2026-12-29 example dumps only as presentation requirements. Offsets here are zero-based octets unless marked as bits. No captured payloads, interoperability claims or new protocol support are required.

| Case | Expected projection | Reject this shortcut |
|---|---|---|
| NAS · [#39 bounded example](https://github.com/odango-chan/jiesheng-codec/blob/c63547ff65592695b09b5761456d9f9b7e9e8a84/docs/validation/nas/nas-schema-mapping.md#a4-repair) | For the authorized QoS recovery case, show first error at bit 84, evidence end at octet 11 and resume point at octet 12. Check the parent guard independently. | Labeling bit 96 as the error, publishing a rolled-back child or presuming recovery on parent truncation. |
| PFCP · Session Establishment Request | Octet `0x21` at offset 0 splits flags. Two Create PDR groups have T/L headers at 52 and 212. Their V ranges are `[56,212)` and `[216,373)` for lengths 156 and 157. Nested PDR ID values occupy `[60,62)` and `[220,222)`. Preserve both parent paths and each nested TLV. | Keying by IE type merges the groups. Including the four header octets in V shifts the second boundary. |
| NGAP · initialUEMessage | Preserve the `initiatingMessage` CHOICE, first-octet masks `000-----` and `---00000`, procedureCode at 1, criticality at 2, then the open value and ordered protocolIEs with id, criticality and value. In this dump NAS-PDU has a length at 17 and payload `[18,63)`. When an authorized nested result exists, its local bit 0 maps to root bit 144. Otherwise retain opaque octets. | Assigning the entire first octet to CHOICE, interpreting alignment bits as a field or assuming every NAS-PDU has a decoded subtree. |

[Verification plan](../verification/formal-verification.md#output-proof) · Review the [public projections](#public-api), disclosure rules, allocation ceilings and serialization version under #9, #43 and #13. No implementation or format freeze.

<a id="value-storage"></a>
## 18. Physical representation of X · design review

**PROPOSED · #9 / #43.** Which representation should survive successful Decode and support a later, independent Encode? Compare the same [logical distinctions](#value-model), including caller choices. The [NAS audit](../profiles/nas/nas-schema-mapping.md#value-cost) supplies the shapes. The [verification plan](../verification/formal-verification.md#storage-proof) supplies the rejection criteria. No Rust layout, dependency or API is frozen.

### 18.1 What changes with the representation?

The plan owns immutable metadata, including the source use behind each inlined field. Each call owns its effective instances. Assign a local slot to an active field or selected VALUE arm. Omit absent slots. Empty containers retain a slot when their presence matters. The counts below describe an immutable snapshot with no discarded attempts. A transaction also needs temporary space until commit or rollback.

For one root let M count message instances including empty ones, N those with at least one occupied field, F occupied fields including list containers, L nonempty lists and E their total elements. U = F + E. An element that is itself a message contributes one element and one message. Its fields are counted within that message. A selected VALUE arm occupies one field. No extra oneof wrapper is charged. Use eight-byte alignment, 64-bit pointers and exact capacity in this first comparison. Count the root header in bytes and keep it inline in the result. Allocation counts below cover structural heap blocks only.

| Candidate | Explicit price assumption | Live bytes | Blocks |
|---|---|---:|---:|
| A · dynamic PB | A descriptor handle and field vector cost 32 per message. A sparse ordered entry costs 8 for key and flags plus 24 for value. Box each child. List cells cost 24. | 32M + 32F + 24E | M − 1 + N + L |
| B · typed Value Tree | One 24-byte node contains an 8-byte identity and tag plus a 16-byte payload or owned slice. Children sit in the parent slice. Each occupied record or list has its own child block. | 24(1 + U) | N + L |
| C · indexed arena | Reserve 64 for root, owner handles and table state. A 16-byte cell has a 32-bit plan-local key, 32-bit next sibling and 64-bit immediate or two checked 32-bit operands. A container carries first child and count. | 64 + 16U | 1 if U > 0, else 0 |

These are three specified designs. No size is attributed to a particular library. A pooled dynamic representation or a tree with smaller tags requires repricing. A dynamic implementation that needs an additional presence map must also pay for it. For all three add distinct backing bytes for variable payloads and any extra metadata, retained input, R, optional Detail, staging, conversion buffers and allocator costs. Charge shared allocations once for their whole retained capacity. Exact sizing assumes known counts. A prepass, if required, must be costed and justified independently.

### 18.2 Access, construction and failure

| Operation | A | B | C |
|---|---|---|---|
| Find one field among w occupied fields | Binary search by bound PB key plus descriptor resolution | Binary search by local slot | Up to w sibling probes without an index |
| List item i, zero based | Direct | Direct | At most i + 1 cell visits from head |
| Ordered traversal | Match PB keys to uses | Walk typed slices | Follow checked indices once |

Store A and B in the plan's lookup order, with a separate plan binding for declaration order. Do not infer wire order from PB tags. For C, use a single forward traversal for lists. Restarting at the head for each of 32 elements costs 528 visits instead of 32. At depth h, sum the per-level lookup costs. The plan may cache a field binding but cannot cache another call's element index. A dense side directory costs at least four bytes per indexed position under the C price. Count holes and parent offsets separately.

**C invariant.** Bind a cell to one result owner and its plan revision. Reserve a null link and check indices, lengths, offsets and products before narrowing. Store variable bytes by bounded ranges into one owned byte region or charge an additional segment table. Check count, reachability, acyclicity and branch membership. A staged child is invisible until committed. Preserve the prior tail, link, count and storage marks for each edited parent. Restore them on rollback before releasing the suffix. Do not reuse a handle across rollback. Capacity can remain live, and paid work and peaks persist. Out-of-order insertion, sorting and any final compaction require their own work and temporary bounds.

If a required case exceeds narrow indices, provide a proved wider path or exclude that configuration at admission and reopen coverage. Never convert index exhaustion into an ignored IE. For doubling growth from capacity c to 2c, a moving allocation can retain 3c cells during the copy. The bound must include this interval and failed attempts. Admission cannot silently shrink a promised input domain to make the representation fit.

### 18.3 Preservation and conversion

**Presence.** A must establish that its reflection path preserves every promised distinction before reading defaults. B and C encode membership by slot and choice by stable arm identity. All three must retain a present empty list independently from absence where required. No internal representation can recover information lost on entry through an implicit PB scalar or bare repeated field. An incapable binding requires a compatible explicit carrier or rejection under §16. Keep assertions H independent from receive evidence R.

**Python PB.** For a direct bridge visit each occupied field and list item once. Bind descriptor and class identities before conversion. A may reuse dynamic field metadata. B and C use plan-bound PB handles. None aliases a generated Python object. Preserve empty selected children, typed zeroes and list order. Import checks only the admitted carrier shape, type identity and staging limits. Snapshot supplied inputs and assertions as in [§25.2](#direct-import). Keep that snapshot stable through measurement and emission. The core decides protocol bounds, guards and assertion agreement at their scheduled steps. Export constructs the object privately and publishes it only on success. Charge actual object allocation, buffer copies and binding crossings separately. A PB serialization bridge adds a write and parse of an intermediate PB payload, potentially another sizing pass and a second live object. Verify representability before that path. It cannot carry K, R or Detail implicitly.

**Formatted output.** Use a common read-only visitor. A resolves dynamic fields, B traverses slices and C walks links. Stream value JSON and tree projections without constructing another value tree. A wire view joins committed occurrence evidence to logical paths once. An ignored item has no X slot. If declaration order differs from capture order, account for a join index or a bounded sort. Charge emitted UTF-8 bytes and masking independently. Never reconstruct physical coordinates by serializing PB.

**Decision for review.** Carry C forward for sequential Decode, rendering and PB export. Keep B as the comparison for small records and random access. Keep A for dynamic integration and as a potential primary store only if it passes the same presence and cost checks. Use one logical contract. Do not introduce automatic layout switching or require PB materialization on every call. Final selection depends on measured peaks, access patterns, adapter costs and the open proof obligations.

<a id="rank-layout"></a>
## 19. Can the plan replace both cell keys and links? · #44 candidate

**Proposal for the committed value.** In [§18](#value-storage) each cell carries a plan-local key and a sibling link. Both are redundant if a parent identifies an ordered block of children and the plan resolves each position. Keep the plan, entry, occurrence path and immutable result owner bound together. Retain physical order, ignored occurrences, selector evidence and original codes in R or Detail according to §17. Their order can differ from the effective value order. [NAS comparison](../profiles/nas/nas-schema-mapping.md#rank-cost) · [Proof obligations](../verification/formal-verification.md#rank-proof).

### 19.1 Addressing a child

At Load, bind each value-bearing use to a zero-based ordinal within its parent type. Give each real CHOICE arm its own ordinal. A synthetic presence marker adds no arm. Preserve the binding after sharing or inlining. Width w is the number of such positions in the bound shape. Do not use a PB field number, a wire discriminator or a physical plan node number as the ordinal. Metadata in the plan must determine the interpretation of each 64-bit word without inspecting the numeric value.

| Kind | One word in the parent block |
|---|---|
| Scalar | Validated immediate, including all 64 bits when required. Enum identity and signedness come from the binding. |
| Message | A 32-bit word offset and an inline 32-bit presence mask when w ≤ 32. Otherwise the offset addresses a prefix of ceil(w/64) mask words, with the remaining 32 bits reserved and zero. The root reference lives in the root header. |
| List | Word offset and element count, 32 bits each. Contiguous element words preserve order. A nested message element carries its own reference. |
| Octets | Byte offset and byte length, each 32 bits, under the bound byte owner. A fixed bit length can come from the plan. A variable bit count needs a bound companion value or extra storage. |

Let b be the first data word after any mask prefix and m the presence vector, with ordinal zero in its low bit. For ordinal i verify the owner and `0 ≤ i < w`. If m[i] is clear, return absent without reading a value. Otherwise read `b + rank(i)`, where rank counts set bits strictly below i. For list index j check `0 ≤ j < count` and read `base + j`. Check addition, multiplication by eight, containment and conversion before access. Avoid a full-width shift at word boundaries. High padding bits are zero. Lookup takes at most ceil(w/64) mask words per message and one element address per list level. A sequential visitor enumerates set bits once. Do not sum ranks repeatedly for a full traversal.

A present zero, a present empty list and a selected empty VALUE message all occupy a slot, even when their payload word is zero. A zero-size block can use offset zero with no dereference. Ordinary offset zero is also valid for nonempty data. Presence never comes from the offset. Reject two selected arms or missing required choices at the prescribed phase. If a caller choice has no unique ordinal, supply a dedicated binding or retain §18. This layout does not eliminate independent information. Every table must fit its checked address domain. A required larger input needs a wider layout, with the same observable behavior.

### 19.2 Building blocks without a second Decode

**Working decision.** Fix the building strategy per bound type at Load. Direct placement is a candidate when all members are plain, with no real choice, optional or repeated member. Verify separately that every successful instance fills every position. The syntactic screen alone cannot establish this. If a position may disappear through recovery or projection, use staging or reserve explicit holes and reprice the block. The committed interpretation must remain unambiguous.

1. Direct placement reserves the final block privately. Otherwise maintain a staging mask and either a slot per declaration or a packed sequence of occupied slots. In the latter, insertion at rank can shift later slots. Stage a child reference separately from the committed presence bit until its exit is accepted. Accumulate surviving list elements in order. Do not reserve received count as effective count without proof.
2. At an accepted frame exit append the packed sibling block in ordinal order to the result arena. Publish only its reference to the parent. Previously completed descendant blocks can precede it. Release that frame's scratch. Only root success exposes the snapshot. A failed trial cannot leave an ordinal occupied or a visible list item.
3. Each checkpoint records result and scratch marks, byte-owner marks, parent presence and counts, and pending R and Detail effects. Keep a private delta or log old values before changing any older cell. On rollback undo those changes before truncating new regions. Restoring length alone cannot undo an insertion in the middle. Restore required recovery evidence through the authorized handler. Paid work, peak usage and retained capacity persist. The cursor follows the existing recovery contract.
4. Never retain a raw pointer across growth. A temporary reference cannot escape its frame. Resolve stable source paths against committed blocks after placement. Neither a Python object nor a dump may retain offsets into freed scratch. Keep physical ordinals independent of packed indices, including when one received list element was ignored.

### 19.3 When can bytes be borrowed?

An unchanged contiguous octet-aligned value may refer to a stable immutable input owner after boundary and interpretation checks. A mutable export, fragmented field, transformed value or repacked bit string requires a bounded copy or separately admitted representation. Validate UTF-8 before exposing text. For a mix of borrowed and copied slices, one option is a checked logical address range for the input followed by a range for owned bytes. No slice crosses the split. Price the additional owner and test the combined bound. A 32-bit offset does not establish that the sum fits. Never discard a bit of the length to store an owner tag without a domain proof.

Compare incremental retained capacity, bytes copied and peak overlap separately. If R already pins the same backing allocation for the full lifetime, charge it once. If a view outlives R, account for the extension. Do not keep an entire mutable Python buffer alive by assumption. Export to a generated PB may still copy. On failure release provisional pins, including those acquired for optional Detail. If capture cannot be isolated from core capacity, decline capture under §17. A borrowed input must not make hidden bytes accessible through sibling or parent views.

<a id="builder"></a>
## 20. Building the ordered blocks in one Decode · #44

Keep the [eight-byte result](#rank-layout). Compare two construction strategies with the same visibility contract. Load can rule out a fast path. Only the occurrence binding and execution contract can admit it. A shared or inlined ProfilePlan node does not imply a shared value, mandatory presence or a fixed output count. [NAS evidence](../profiles/nas/nas-schema-mapping.md#builder-cost) · [Proof obligations](../verification/formal-verification.md#builder-proof).

### 20.1 Placement at a use site

1. **Empty.** Preserve the accepted parent bit, VALUE arm or list position even with zero child words. An ignored occurrence contributes no effective member. Keep required receive evidence independently.
2. **Private tail.** For a nonempty leaf of width w ≤ 32, require one bounded word per possible slot, a final decision per ordinal before close and exclusive use of the result tail. Reserve w words and one temporary mask together. Any payload storage must be separate. Record a bit only for an initialized, accepted value, including explicit zero. On close scan set ordinals from low to high, moving each word to its prefix rank. Drop unused space and the temporary mask after forming the inline reference. A late disposition can still discard the whole private block. Never expose the gaps.
3. **Staging by default.** If a child, delegate or side effect may append to that tail, or exclusivity is unknown, choose §19.2 before writing. Reserve tentative parent space separately from membership. Descendants can finish first. Close a list with its surviving elements in order. Close a record with any mask prefix followed by its sorted live words. Perform local checks and reserve all required capacity before the final overlap-safe transfer. Release only this frame's scratch. An older frame cannot be overwritten.

### 20.2 One allocation with two live ends

Compare independent vectors with one per-call allocation. Let p count result words from the front, q live scratch words from the back and C capacity. Check `p + q ≤ C`, byte size, offsets and resource limits before use. Address scratch by distance from the end. On growth preserve the prefix and move the live suffix to the new end, including on in-place expansion. Copy only initialized words. Recompute addresses after relocation. If a transfer releases scratch at the same time, prove that destination and unread source cannot interfere, including any order reversal. Otherwise price extra scratch or use the split layout.

The joint candidate requests at least eight words on first nonzero demand and may skip capacity levels. Price retained slack until the last owner releases the result. Split storage releases scratch earlier. Keep both for target review. Count suffix relocation, shifts, pinning and optional trimming separately. No second Decode or compulsory final copy is assumed.

### 20.3 Failure and publication

Checkpoint p, q, parent mask, insertion position, list count, changed older words and byte-owner, R and Detail marks. Before a fallible mutation, secure bounded undo space or keep the change private. On failure restore displaced words and parent metadata, discard new regions and release provisional pins. A failed allocation must leave the prior storage usable. After successful relocation roll back by logical offsets in the current storage. A failed ancestor also discards completed private descendants. Preserve authorized recovery evidence, consumed work and high-water marks. Physical growth grants no extra logical budget or cursor authority.

Only root success publishes references. Nested access, effective JSON and Python PB export see the same committed ordinals under either strategy. A wire dump still follows occurrence evidence, including ignored items. Scratch offsets never enter those interfaces. A smaller builder does not eliminate PB allocations or payload copies.

<a id="payload"></a>
## 21. Who owns a byte value? · #44

**Decision for review.** Use one bounded byte pool for owned payloads per result. Permit loans from one stable input backing under the conditions below. Keep the eight-byte slice of [§19](#rank-layout) and price the extra owner metadata separately. [NAS inventory and cost](../profiles/nas/nas-schema-mapping.md#payload-cost) · [Proof obligations](../verification/formal-verification.md#payload-proof).

### 21.1 Admission at an occurrence

1. Bind the plan, snapshot, occurrence and input owner. Resolve the selected branch, effective presence, delegate contract and exact consumed region inside the checked parent. Missing boundaries follow the existing rejection or recovery rule. Copying the parent remainder cannot repair a missing boundary.
2. A loan requires one contiguous octet interval, absolute bit start and length divisible by eight, and an identity projection to X on the admitted domain. Require immutable backing through the last read and permission to retain it. A read-only handle alone cannot establish this if another writer exists. Freeze unstable input before validation or reject that input contract. Never validate one generation and copy another.
3. Repack, concatenate or normalize into owned storage when required by the binding. Keep any required original observations in R. Ignored content has no X slice. Validate text separately. An effective empty value sets its membership or arm and uses the canonical empty pair (0,0) without pinning a source. Absence sets no bit.

### 21.2 Addressing and lifetime

Let I be the length of the authorized input window and O the initialized pool length. The input window may pin a much larger allocation. A nonempty pair (d,n) selects input when d < I and n ≤ I − d. Otherwise require d ≥ I, j = d − I ≤ O and n ≤ O − j. Resolve the corresponding owner before reading. Check arithmetic in a wider domain, including the window base, host limits and each 32-bit component. For this compact candidate require I + O ≤ 2³². If that bound cannot be maintained, choose all-owned addressing with I = 0 before publication if it fits, or follow the admitted resource failure path. Rebase every affected reference transactionally. Never reinterpret old offsets under a new split.

For a self-contained result whose input would otherwise be released, prefer copying unless retaining the full backing is explicitly budgeted. For a scoped read or a backing already required by core evidence for the entire result lifetime, prefer eligible loans. Decide for all slices of the same owner together. Never use optional Detail to justify a core loan. No mandatory second Decode. An independent child that outlives its parent must either retain the complete dependency set within budget or detach by copying and rebinding before release.

Track unique backing capacities over time. If an owner of capacity A would die at t₀ but a view survives until t₁, the extra retention is A over that interval, with cost A × (t₁ − t₀) in byte-time units. Compare this with the extra pool capacity and lifetime under copying. Price pins, pool slack, temporary overlap and growth separately. Logical work and error precedence remain those of the admitted plan.

### 21.3 Consumers and rollback

- **Rendering.** Value JSON can read committed slices directly. A dump needs authorized wire evidence. Wire fragments and X may share storage but have different coordinates and permissions. Check the visibility of overlapping parent, child and hex views before any emission. If a nested NAS payload in NGAP is reassembled, retain a fragment map for wire claims. A PFCP grouped IE does not grant access to all its children. Finish under the output limit before publishing a complete document.
- **Python PB.** Prefer direct projection into a private generated object. Model an independent destination copy per nonempty byte field. Count an intermediate Python bytes object or PB serialization separately if the chosen binding needs one. After success the generated object must survive result release. A borrowed view, if offered separately, must pin its own dependencies. On import, stabilize the complete editable value and assertions across measurement and write. Neither later mutation nor release may change the encoded snapshot.
- **Failure.** Extend [§20](#builder) with initialized byte marks and acquired owner references. Undo tentative references before releasing pins or truncating the pool. Keep separately committed recovery evidence valid. A failed formatter or PB export drops only its private state and added references. It cannot invalidate the committed result or release another consumer's owner.

<a id="detail-layout"></a>
## 22. Does a dump need a second tree? · #43 / #44

**Proposal.** Keep [§17](#formatted-output) as the observation contract. Use the committed value for value-only views. For a requested wire view first identify which facts the core already guarantees. Capture missing occurrence and wire facts in one optional, flat sequence in execution order. A tree is a traversal of that sequence. No second value tree, public event API or second Decode is required. [NAS costs](../profiles/nas/nas-schema-mapping.md#detail-cost) · [Proof obligations](../verification/formal-verification.md#detail-proof).

### 22.1 Why X, K and R can be insufficient

Consider two permitted orders of equal-length optional fields with the same effective values. If the core contract omits order and locations from R, the same X, K and R admit different dumps. A renderer cannot choose between them without additional evidence. An input owner by itself supplies neither the accepted path nor recovery decisions. Reuse a core fact only when its occurrence, role, coordinates, interpretation and owner lifetime match. A pointer to a matching R entry can replace its payload. The occurrence association still costs space unless the core also guarantees it.

**Off.** No optional table, stack, per-value annotation, input pin or capture allocation. A mode check, result status, shared plan data and mandatory R may still cost resources. A later view request pays its own rendering cost. If the requested facts are missing return `unavailable`. Never re-run a selector, inspect a skipped branch or invoke a delegate to fill a gap.

### 22.2 Candidate physical records

Bind the table to the immutable snapshot of §17.1. Positions are zero-based record indices. Each row has a tagged control word and three unsigned 32-bit words, 16 bytes in the model. Control distinguishes kind and applicable role, disposition and flags. The binding identifies the source use including the selected arm, independently of plan sharing. No raw pointers or duplicated labels.

| Kind | Three words | Meaning |
|---|---|---|
| Open | use, physical ordinal, past | The occurrence occupies [index,past). Close by setting the exclusive end. The nearest still open ancestor is its parent. |
| Piece | coordinate space, start bit, bit count | Attach to the current open occurrence. Preserve order, role and whether the range summarizes children. |
| Atom | use, start bit, bit count | One kept leaf at ordinal zero, one direct piece in the primary space, no children, extra facts or exceptional mapping. Its end is the next row. |
| Link | relation, target, argument | Typed reference to a committed selector, effective item, core evidence or nested mapping. References never consume bits. |

Use additional typed rows for diagnostics, each distinct recovery coordinate, ordered mapping segments, large quantities and explicit paths. A wide piece can use two rows, one for space and 64-bit start, one for the 64-bit count and reserved zero. Validate the pair before use. Check end arithmetic, owner bounds, row count, control domains and every reference. The 32-bit bit offset is narrower than [§21](#payload)'s byte address. Never truncate it. Unsupported detail widths or exhausted capture limits disable the whole optional capture with `limited`. A malformed published table is a view error.

### 22.3 Construction and reading

- Append an Open before its descendants. A leaf can be held privately until its final shape is known, then emitted as an Atom or expanded rows. Never shift published targets to fuse rows. An ordinary kept child resolves by parent and use. A list may reuse physical ordinal only with proven identity. For Keep, Ignore, Keep retain physical 0, 1, 2 and effective 0, absent, 1. Record remapping explicitly where needed. Equal values do not identify occurrences.
- Checkpoint table length, open stack, pending links, owners and any edits to older rows. On rollback undo old edits before truncation. Recreate only authorized recovery facts on the surviving scope. Never reuse an unresolved index across rollback. Precharge closing, cleanup and relocation. Failure of optional capture releases its own state once and disables later recording. A failed root publishes no table.
- Walk the nested intervals with a depth-bounded stack. At a row index pop all frames ending there before assigning the row. Check a single root covering the table and no crossing intervals. Subtrees can be skipped via `past` after validation. Detailed JSON in X order may need a bounded path index. A dump needs physical order. If piece order differs, sort checked references by space, absolute start and stable row order within each space. Price fragment splitting and any merge of overlapping rows separately. Never globally order unrelated local spaces as if they shared an origin.
- Resolve authorization before formatting. A summary, selector alias or overlapping parent may only narrow visibility. If any bit of a raw byte is hidden, suppress the whole hex cell and show only authorized bit positions. Keep redaction distinct from the dash for a bit outside a piece. Apply the same policy to names, lengths, diagnostics and derived labels. Charge all emitted UTF-8 bytes and publish only a complete approved document.

### 22.4 Reading the examples back

These are partial projections of [§17](#formatted-output), with no new protocol claims. The NAS excerpt uses a synthetic root for positions 3–6. The collapsed ng_ksi is a leaf only in this projection. An expanded child needs its own rows.

| Index | Record | Projection |
|---|---|---|
| 0 | Open · excerpt · 0 · 6 | [0,6) |
| 1 | Atom · spare · 24 · 4 | 0000---- |
| 2 | Atom · ng_ksi · 28 · 4 | ----0111 |
| 3 | Open · abba · 0 · 6 | LV · [3,6) |
| 4 | Piece · L · primary · 32 · 8 | 02 |
| 5 | Piece · V · primary · 40 · 16 | 00 00 |

**Budget cut.** The six-row excerpt requires 96 row bytes. With a limit of five rows the capture is discarded. A six-row allowance still needs 128 bytes of row capacity under the eight-row growth model, plus the header and other charges. Check logical record count and physical capacity independently. If only the last input octet is missing, the core's short-region decision takes precedence over either limit.

- **NAS.** Row 5 spans two display octets. With the lower nibble hidden, octet 3 has no raw hex and a combined bit view may show `0000????`. The recovery case stores three bit positions, 84, 88 and 96. The gap is not an accepted value.
- **PFCP.** Create PDR ordinals 0 and 1 have separate Open rows. Each PDR ID may have ordinal 0 under its own parent. Group V summaries [56,212) and [216,373) in octets contain [60,62) and [220,222) respectively. Swapping the parents fails containment. A group summary cannot authorize a hidden child.
- **NGAP.** Keep [0,3) and [3,8) distinct. For the authorized contiguous NAS-PDU, local [0,360) maps to root [144,504). As a separate fragmentation test, map local [0,8) to [144,152) and [8,16) to [176,184). Local [4,12) then yields [148,152) and [176,180). The gap must never enter a hex view through that child. Without a verified nested result keep the open payload opaque.

<a id="lifetime"></a>
## 23. Which allocations coexist at the peak? · #9 / #43 / #44

**First delivery proposal.** Share an immutable admitted plan and keep CallState private. Default to capture off. Preserve the [reusable snapshot](#view-scope) across every projection, including a failed PB export. Price optional evidence until its last owner releases it. [NAS estimates](../profiles/nas/nas-schema-mapping.md#lifetime-cost) · [Verification](../verification/formal-verification.md#lifetime-proof).

### 23.1 Ownership at each boundary

An allocation has an owner identity and generation, capacity and a set of live references. Account for its capacity once, including unused space. Separate live inline storage from heap requests. At a moving growth, admit the entire new capacity while the old one is still live. Retire the old allocation only after successful transfer. The maximum over time of these simultaneous capacities is the physical model peak. Summing each component's own maximum is generally only an allowance.

| Boundary | Live owners and release conditions |
|---|---|
| Load and reload | Count descriptor backing, parsing and IR storage, checked plan and scratch where they overlap. Retire temporary forms only after all bindings and required evidence have stable owners. Keep old plan generations while any call, result or view refers to them. A rejected candidate cannot replace the published plan. |
| Decode | Count the actual input backing, CallState, checked frames, facts, byte coverage, undo and protected failure storage. Add [joint value storage](#builder), [payload owners](#payload), required R and any isolated [Detail](#detail-layout). Scratch embedded in a value allocation is already counted. Include delegate peaks over the live parent baseline. |
| Root commit | Transfer X, K, R and successful optional evidence without copying their backing. Release frames, temporary pins and undo. A released scratch range inside a retained allocation does not reduce capacity. Failed roots publish only the specified failure observations. |
| Render and export | Release private scratch after the operation. Keep snapshot owners, including Detail and retained input, through subsequent reads. Price a retained document alongside the snapshot and any PB under construction. Failure of either projection leaves earlier publications valid. |
| Encode | An editable PB is a new input. Stabilize its values and assertions for both passes. Charge any import copy, measured state, writer, ownership coverage and destination. Keep received R and Detail out of the write path. If the original result is still referenced it remains in process memory. |

**Deferred ownership study only.** A future explicit one-shot policy could consume Detail after a successful render, releasing an input owner only if its final dependency ends. This alternative still allows PB export. It differs from the [single-document alternative](#single-view), which exposes no reusable value. Neither saving enters the first delivery budget. A failed render never publishes a prefix. Retain a still-valid capture for retry only under its admitted lifetime and budget. Explicitly account for an aggregate API that promises all-or-nothing publication of both outputs. Its private output buffers can coexist until both succeed. A generated PB never supplies the only copy of mandatory R.

**Descriptor storage.** Apply the [reader review](../repository/repository-architecture.md#descriptor-review). At each Load step sum capacities of distinct live owners for input, indexed ranges, both file representations, reflection indexes, dynamic option values, IR, new and retained plans, copied evidence and class metadata. Price overlapping Python imports separately where distinct. A small descriptor handle may pin the whole pool. Release temporary handles before declaring the steady state. Reserve the failure path independently. Record copied bytes and requests in addition to capacity. [NAS transfer comparison](../profiles/nas/nas-schema-mapping.md#descriptor-cases).

### 23.2 Budget preservation

Use the [eight ordered dimensions](../language/semantic-contracts.md#charge-contract) and [prefix contract](../language/semantic-contracts.md#budget-traces). Keep three accounts distinct.

1. **Core.** For a cumulative dimension check used + held + delta. For a peak dimension check max(high, live + held + delta). Apply checked comparisons in contract order before any effect. Denial changes no part of that action. Preserve prior work, first-touch coverage and peaks on rollback. Count a held delegate reservation once and reconcile on both exits. Protect cleanup before mutation. If reconciliation fails follow the conservative stop rule. Scope input length independently of consumption.
2. **Physical admission.** Bound every simultaneous allocation, including temporary duplication, native stack, allocator overhead, old generations and outstanding consumer handles. A reservation limits admission even before physical allocation. Converting a reservation to a live block must not count both. An allocation request count, a sum of requested capacities and the live peak answer different questions. None substitutes for a versioned logical charge. In particular, a borrowed C1 byte sequence cannot erase a stipulated copy charge without a new cost agreement or a proof of equal logical observations.
3. **Optional and downstream work.** Protect core capacity first. Limit capture, rendering and binding work independently within the shared physical ceiling. Decline optional capture before starting if isolation is impossible. If its reservation runs out during execution, discard optional state and preserve core behavior. A retained Python object can outlive all Codec calls. A process bound therefore needs an admitted limit on outstanding ownership or an explicit boundary to caller-owned memory.

For concurrency, take the union of live allocation identities across calls and retained results at each instant. Count a cached plan once per generation. Do not add a second full input for an alias in Detail. Distinct input copies, PB destinations and old plans remain distinct even when their bytes agree. A per-call limit alone cannot bound the number of retained results.

<a id="freeze-review"></a>

## 24. Rust architecture before freeze · #44

**Scope update.** [#39 at af86ecf5](https://github.com/odango-chan/jiesheng-codec/blob/af86ecf5f3cddad55129eabcffd08353a4a30eb2/docs/validation/README.md#phase3-review) was accepted and merged into dev. #7 closed for restricted NAS structures and delegate handoff, and single-message NEWNAS structures with bounded entries. The earlier review below records the evidence at that time. It does not reopen #7 or certify the renderer.

**Keep the design under review.** [#39 at 835d9cc4](https://github.com/odango-chan/jiesheng-codec/blob/835d9cc4d717397ade9f338fc090f4763901ca65/docs/validation/README.md#phase3-review) reports scoped evidence for #7 criteria 2–5. Criterion 1 was partial at that revision. Its 5,955 NAS and 70 NEWNAS declaration paths, 18,075 projected traces and 192,264 refusal thresholds do not establish reverse coverage from independent requirements. A shared omission survives a round trip through the same inventory. Keep the fixed inputs, candidate revisions and this review distinct.

**Update from [7760673d](https://github.com/odango-chan/jiesheng-codec/blob/7760673deaf01b502dcc8af2e20b206e9cf91c7b/experiments/poc/phase3/exit_checks.py).** [Schema checks](https://github.com/odango-chan/jiesheng-codec/actions/runs/52908920063) pass for the revised candidate. Index the three content guards separately at each of four callers. For the 7D/01 and 78 uses of the same body, keep bounds on the incoming edge. In the 7D witness a fully framed first occurrence can occupy the duplicate slot even when it contributes no value. Rolling back that fact with the child would admit an unauthorized replacement. Keep the disposition in the enclosing frame until its own commit or rollback. This is a scoped example, never a universal duplicate policy.

### 24.1 What carries over from the seven reviews?

| Round | Preserve across implementations | Remains conditional |
|---|---|---|
| 1 · §15–17 | One admitted call produces X, K and required R. Detail is optional. | NAS, PFCP and NGAP displays illustrate views only. |
| 2 · §18 | Distinguish presence, order, choice and ownership in all three candidates. | A cost comparison cannot select a public ABI. |
| 3 · §19 | Recover each occupied field from its use and rank. | Missing unique ordinals need another representation. |
| 4 · §20 | Keep the builder private through ancestor checks. | Direct writes need a final ordinal decision and reversible state. |
| 5 · §21 | An escaped byte range retains a stable immutable owner or copy. | Borrowing can pin the entire backing. |
| 6 · §22 | Bind optional records to the original execution. | Capture and rendering have separate limits. |
| 7 · §23 | Preserve every logical charge prefix and count overlapping owners once each. | Capacity estimates require calibration for each target and PB backend. |

### 24.2 Decisions at the interfaces

**Load → ProfilePlan.** Apply [support closure](../language/semantic-contracts.md#support-domain) per root, use path, direction, operation and reachable decision. Unknown reachability stays in scope. Full covers every required outcome. Restricted needs a source partition before lowering. Decide a cut from supported facts before the first missing action and stop with Unsupported. No skipping across it. Retain other uses of the same target. Reject incomplete closure at Load. A missing operation has no callable plan. A recognized exclusion at dispatch differs from an unknown key.

**Sharing.** Bind the exact descriptor and import closure, options, registry, admitted scope, delegate contracts, capability, selection and cost versions. Keep provenance from every use to IR and from every plan action back to the use or justified lowering step. Share bodies only with use-specific bounds, checks and error sites intact. Reject unresolved cycles in the invocation graph. Represent bounded iteration by C6. A cache hit must reproduce the promised Load checks, first refusal and publication behavior under the current limits. Otherwise bypass reuse. Never let a new generation reinterpret old results.

**CallState → public result.** Use §9.2–9.4. Keep the information required by a physical check until its decision even with capture off. For a bounded adjacent-pair check this may be one pending key and its origin, plus any required arbitration evidence. An ignored element can still affect the check. A false projection contributes no member and by itself consumes nothing. A C6 skip commits one verified physical extent and increments only the physical index. Both leave no effective member. Only prescribed observations escape in R.

**PB ↔ X.** Check descriptor identity, entry and field roles before applying defaults. Input supplies independent values. OutputOnly has no write authority. Checked validates explicit assertions including zero. Only use ImplicitAssertion under the agreed interpretation of defaults. Reject a binding that merges required distinctions. A VALUE arm with an empty message still selects its oneof. A [local EMPTY row](../language/semantic-contracts.md#unit-send) retains the independent key and unique CaseId, has no BranchId, PB payload or synthetic arm slot, and advances the body by zero. It cannot dispatch a root. Reject a missing key or any supplied payload on that row. Receiving a value need not make it sendable.

**Output.** A required fault or observation cannot depend on Detail. With the same core resources, capture off, exhausted and complete preserve the same core result. Reserve core resources independently. Use the [ordered view outcomes](#view-outcomes) for mixed missing evidence and exhausted limits. A view or PB failure cannot revoke a prior publication. Do not replay Decode, silently downgrade a dump, or reuse old positions after edits.

### 24.3 Freeze boundary

Keep Schema Language and Semantic Contracts unchanged for these cases. The [authoring rules](../language/encoding-rules.md#match-authoring) and [check basis](../language/semantic-contracts.md#basis) can express the two [NAS checks](../profiles/nas/nas-schema-mapping.md#freeze-witness). Carry the indexed bindings through the complete plan and verify the scheduled order. Reopen Language if an approved requirement has no lossless declaration. Reopen Semantic Contracts if one fixed declaration and policy still admit conflicting required observations, error sites or charge prefixes. A defective lowering or PB mapping goes back to its owner first.

Carry the accepted #7 limits forward and retain the limited [#8 and #46 findings](../profiles/README.md). Reconcile operation signatures, error projections, ownership and enforceable limits in #9 and #43 before independent #10 review and explicit Owner acceptance. Implementation needs separate authorization. Keep concrete A7 execution, installed A8 artifacts, measurements and interoperability as later evidence in the [verification plan](../verification/formal-verification.md#freeze-proof).

<a id="public-api"></a>

## 25. What can the Python caller keep, edit and send? · #9 / #43

**Proposed for review. No implementation.** The operation contracts in §9.2–9.3 govern Rust. This section selects one public shape for review with #13. Names below denote proposed operations and types. The [package boundary](../repository/repository-architecture.md) owns distribution and native integration. No Python class, format version or allocation ceiling is frozen.

A caller may only want the value. Another may need to inspect the wire after editing a generated message. A bare PB cannot carry the original positions or every ignored occurrence. Eagerly creating both representations also forces PB conversion on every Decode. Return one immutable snapshot. Request an independent editable object or a document only when needed.

### 25.1 Operations and results

| Proposed call | Successful result | Boundary |
|---|---|---|
| `load(schema_source, limits=None)` | `Codec` bound to one admitted revision, with read-only entry, operation, restriction and adapter capabilities | The source supplies the descriptor closure and versioned contracts. Load checks every promised binding. A failed replacement leaves existing handles intact. |
| `codec.decode(message_bytes, limits=None, *, capture=off)` | `DecodedMessage` with `value` (typed X), `consumed_bits` (K), `observations` (required R) and `capture_status` | Exactly one bounded message. Entry comes from ROOT or the declared wire decision. No expected PB class or direction hint. No successful prefix. |
| `codec.encode(value, limits=None)` | Complete immutable `bytes` | Accept a compatible typed X or an admitted generated message. Resolve the send entry from bound identity and declared keys. Do not try candidate encoders. No partial output. |
| `decoded.to_pb(T, *, limits=None)` | Fresh editable instance of the requested generated class T | T checks the result already selected. Conversion never selects a Decode branch. No alias to the snapshot or another export. |
| `decoded.format(view, *, limits=None)` | `ViewResult` with status, kind, format version and a complete document only on success | Reads this snapshot. Neither this method nor PB export runs another Codec operation. |

The last two calls are result projections. The names off, detail, wire and the view kinds in §25.3 denote options, not source code. X exposes its entry and type, ordered children, presence, choice identity, exact leaves and logical list indices. R exposes the promised observations and recovery diagnostics even when capture is off. Keep actual wire coordinates only where defined. Index physical occurrences separately from retained values. A snapshot, PB serialization, dictionary, JSON document or dump is not an implicit Encode input. Pass the value explicitly. A received X still has to satisfy send rules.

A caller inspecting a received generated message can use `codec.decode(message_bytes)` followed by `decoded.to_pb(T)`. The second operation has result type T, suitable for the generated field stubs. After editing, pass that instance to `codec.encode(value)`. For bit-level inspection choose `capture=wire` on the original Decode and request `decoded.format(dump)`. It still describes the received bytes. To inspect the new transmission use a separate call on the new bytes. No method implicitly decodes twice.

<a id="typed-send"></a>

**Fresh typed send · proposed scope.** For each entry advertising typed Encode, Load exposes a read-only bound root type through the entry metadata. Its value constructor takes named Input members from that type, recursively including typed children, an explicit case for each selected choice and ordered items. It constructs an immutable X without a prior Decode or a generated class. Preserve omission, supplied defaults, present empty wrappers and representation keys. Bind the revision and entry as part of the value. This is value construction within the existing API. It performs no protocol checks or wire work. For example, given a bound root type T with one Boolean Input named flag, construct T with flag set to false and pass that value to `codec.encode`. T with flag omitted carries a different presence state. Both constructions are independent of receive history.

This closed input supplies no assertions (H is empty). Reject extra keys, including derived assertion or readback slots, as shape errors even when the supplied value matches. Reject incompatible type or entry bindings before core execution. Missing required protocol content, inactive submitted Input and invalid combinations reach the ordinary Encode schedule. The core derives computed values. A caller wanting to assert a computed length must use an admitted assertion-capable binding. A typed-only deployment cannot promise that capability or PB export. Reject an unsatisfied required capability at Load. If the declared scope supports Decode only, do not advertise a send constructor. Passing a compatible decoded X also starts with empty H and never replays R.

<a id="direct-import"></a>

### 25.2 Direct generated-class binding

Bind the generated type to a verified descriptor and imports, option interpretation, field numbers, presence, oneof membership, role table, use and supported revision. A matching name alone is insufficient. Where two send entries cannot be distinguished by the allowed input, do not advertise that joint binding. Keep explicit unsupported cuts distinct from a binding mismatch. Missing PB support can leave a typed-only plan usable only when that smaller scope was declared in advance. Never silently remove a required mapping.

- **Export for editing.** Carry every independent choice and value that the binding promises. Start with absent assertions. Do not project received lengths, physical counts or spare bits into writable assertions. Preserve observations in R. If T cannot carry this X faithfully, fail conversion without constructing a substitute value. Successful export makes no sendability claim.
- **Direct send.** A newly constructed T needs no prior Decode. Snapshot the caller's input once. Walk present PB parents, the selected real oneof arm and actual list indices. At each such use record the observed presence and value under the [value bridge](../language/semantic-contracts.md#value-bridge). Input contributes X. Keep every submitted Input and Checked assertion even when its protocol guard will be false. Neither a getter default nor a predicted guard can erase a submission. Do not create children under absent parents. Do not read a shared OutputOnly getter. A closed record rejects an extra key. Checked preserves explicit zero in H. Only an admitted ImplicitAssertion can interpret zero as no assertion. Keep X, H and selected representation stable through measurement and emission. Never clear an assertion to make a send succeed.
- **Failure boundary.** Check class and carrier shape without executing protocol rules. Stage presence and raw typed values. Defer branch, length, count and assertion verdicts to the scheduled core step. A converter must not report a later mismatch ahead of an earlier core refusal. Reject bindings that would collapse mandatory distinctions before admitting them. See the [NAS cases](../profiles/nas/nas-schema-mapping.md#public-api-cases). If a precharge fails before a stale length comparison, report ResourceExhausted at that action with the paid prefix intact. With sufficient budget, an inactive Checked use with a supplied zero fails with InvalidStructuredValue at the comparison.

### 25.3 Capture and document selection

Use the reusable lifetime in [§23](#lifetime) for this proposal. Request `off`, `detail` (occurrences, roles and ranges) or `wire` (also retain authorized input for wire display) before Decode. Capture reports `off`, `complete` or `limited`. Failure to isolate or finish requested capture yields `limited` on core success. An invalid option is an argument error. Capture never grants disclosure rights.

| View | Evidence required by the requested projection | Published document |
|---|---|---|
| `value_json`, `value_tree` | X and its type binding | Ordered JSON or readable tree without wire claims |
| `detail_json`, `detail_tree` | Above plus matching occurrence, framing and disposition evidence | JSON or tree with approved physical observations |
| `dump` | Matching wire observations, bit fragments and stable bytes for the visible cells | Structured protocol dump following [§17](#formatted-output) |

<a id="view-outcomes"></a>
**View outcome order.** Validate the request and limits, resolve the exact version and apply [authority checks](#view-publication) before consulting private evidence. Decide the authorized projection first. A mismatched snapshot or inconsistent evidence is a view error. Keep the original capture mode and capture status separately. For a valid projection remove facts already supplied by X, K, R or matching committed evidence from the required set. Decide over the whole remaining set in this order.

1. If any required fact cannot exist or was outside the requested capture mode, return `unavailable`. This takes precedence even if another required record was lost to exhaustion.
2. If all missing facts were requested but capture could not be isolated or completed within its allowance, return `limited`. An unexplained omission from a supposedly complete capture is inconsistent evidence.
3. When nothing is missing, render privately even if unrelated capture was limited. Render exhaustion returns `limited`. A rendering fault yields `ViewError`. Only `complete` carries text. Count final UTF-8 bytes including escaping. Never truncate, downgrade, decode again or regenerate evidence. More render space can help only with retained evidence.

Every outcome is provisional until publication.

Version each document kind independently of the schema revision. Keep kind, version and status outside the text so pure JSON stays JSON. Reject unsupported requested versions. Apply the approved visibility policy before serialization, including aliases, derived summaries and overlapping bytes. Default to hiding unclassified data. A redacted complete view says nothing about access to the underlying typed result. Never use a renderer as the access check for PB or X.

For example, suppose X and R lack the required occurrence and bit records. A value tree can succeed with capture off. A dump is unavailable with capture off. With exhausted detail capture, a framed tree missing requested records is limited. A dump also needing uncaptured raw bytes is unavailable even on that same snapshot. Its capture status stays limited. If a wire request ran out of capture storage, the dump is limited even when the render budget is ample. A complete wire capture can still encounter a render limit. Keep the original capture status in all cases.

The view specifies a kind and optionally a version. An omitted version selects the published default for that kind on the bound revision. Each `ViewResult` reports the selected version even without text. A later library upgrade cannot change the defaults of a retained snapshot.

<a id="capture-choice"></a>

#### Should human-readable output use a second decoder?

**PROPOSED · one Decode, explicit capture, separate formatting.** Decide the evidence required before reading the wire. Choose the execution path once per call. A second public function with the same work has no demonstrated advantage. Avoid unconditional collection, per-field Python calls and eager strings. Keep one set of decoding rules and one fault order. An internal fast path for off may omit optional instrumentation if equivalence holds.

| Need | Before Decode | After success |
|---|---|---|
| Typed values, mandatory observations or later PB | Default off | No optional table, text or PB. Export only on demand. |
| Value JSON or tree | Default off | Format from X and its binding. Pay for rendering only when requested. |
| Framing, occurrences and positions | detail | Request detail JSON or tree. Release backing bytes that no owner needs. |
| Per-bit dump | wire | Keep authorized stable bytes and evidence. Format separately without a PB intermediate. |

An off result cannot promise a future dump. Apply the evidence and status rules above without replay. If sampling for diagnostics, select calls before Decode when wire evidence will be needed. A formatting refusal cannot revoke a successful Decode. The [paired NAS estimates](../profiles/nas/nas-schema-mapping.md#capture-cost) separate work from API naming. Compare dispatch strategies with the same evidence request, including no formatting, before specializing further. Measure native execution, Python delivery and rendering separately.

The [single-document comparison](#single-view) changes what a caller requests. It does not duplicate the decoder.

### 25.4 Limits, ownership and failure

**Limits.** Omitted limits select finite published defaults for the operation and revision. Reject negative, unknown or above-ceiling requests at the boundary. Zero is a real limit. Decode options separate core, input staging and optional capture allowances. Export and rendering have their own limits. No transfer from a protected core reservation. A valid small core limit reaches the [ordered precharge](../language/semantic-contracts.md#charge-contract). Retain the actual failing dimension and stage. Capacity refusal before the core is not a simulated core charge.

**Buffers.** Follow the [binding proposal](../repository/repository-architecture.md#python-rust-binding). Pin exact immutable bytes for the call. Snapshot supported mutable buffers and views before detaching. Import PB once. Keep every retained owner within its budget.

**Release.** Each call holds the plan generation independently. Simultaneous calls share no mutable call, capture or rendering state. Dropping the Codec releases its reference. A live call, snapshot or dependent value keeps its owners alive even after a reload. The last reference releases the corresponding retention. Detached PB, documents and bytes survive release of the snapshot. No implicit latest result, manual close or promise of immediate garbage collection. Account for retained owners as in §23. A consuming view or joint PB-plus-document operation needs a separate explicit contract.

**Python failure families proposed under `CodecError`.** Keep a stable operation, stage and code. Include source or entry identity, indexed path with index basis, bit offset and deficient dimension when defined. Missing position differs from bit zero. Omit private node IDs, borrowed pointers, arbitrary exception text and raw payload. A typed cause may carry a bounded approved delegate reason. Keep the originally selected fault through cleanup.

| Family | First responsible stage | Public effect |
|---|---|---|
| `ArgumentError`, `BindingError` | Invalid request shape, incompatible class, unstable carrier or staging refusal | No core entry on preflight failure. A failed export publishes no PB. |
| `LoadError` | Descriptor, required option, support or binding admission | No new plan or cache publication. |
| `DecodeError`, `EncodeError` | The core selects a failure including Unsupported, delegate breach or ResourceExhausted | Preserve the code and location. Publish no partial core result. A prescribed recovery stays in the result. |
| `BindingError` after core success | Construction of the public result fails | Discard the unpublished object, release private owners and report delivery failure. Never claim the wire failed or retry the core. |
| `ViewError` | Invalid view/version, denied projection, inconsistent evidence or rendering fault | No document. Neither normal unavailability nor an exhausted view allowance raises this exception. |

A successfully published snapshot survives subsequent projection failures. Bind a protected failure path before entering mutable work. Do not promise recovery from host termination or an exhausted interpreter incapable of delivering an exception. Review the [initial limits](#capacity-one) and backend. Installed evidence remains open. Confirm deployment policy against the [format decision](#format-decision). Check these against the [verification plan](../verification/formal-verification.md#public-api-proof).

<a id="view-scope"></a>
#### First delivery scope · #9 / #43

**PROPOSED.** Offer the reusable result in §25.1. A caller wanting only text chooses capture before Decode, formats the snapshot once and releases it. No PB export is required. Keep `decode_view` and `DecodedView` out of the initial public surface, stubs and compatibility promises. The [single-document study](#single-view) remains an alternative for a future request. A hidden switch to that result would lose the right to a second projection. Reconsider it only with a separately typed request, the [equivalence checks](../verification/formal-verification.md#single-view-proof), enforced resource isolation and a demonstrated benefit on supported targets.

| Request | Proposed supported default | Required behavior |
|---|---|---|
| `value_json`, `value_tree` | 1.0 each | Read the authorized value projection. An absent optional wire record alone cannot prevent a value view. |
| `detail_json`, `detail_tree` | 1.0 each | Resolve occurrences, owners and committed dispositions. Never infer missing offsets from an exported value. |
| `dump` | 2.0 | Use authorized observed bits and their physical order. Reject a request for the earlier 1.0 draft. |

For this proposal each kind supports exactly its listed version. Resolve omission against the snapshot generation. Enforce current restrictions even on older generations. A retired renderer or unsupported exact request fails with `ViewError`. Never select a different version on retry.

<a id="view-publication"></a>
**Authority and publication.** The deployment owner provisions the approved consumer classes and a versioned policy for each target, entry and view. Use the [trusted binding](../repository/repository-architecture.md#view-handoff). The caller already has permission to hold the core result. Formatting grants no logging-only access to X, K or R. Neither capture, a PB class nor a request can grant rights.

At request admission, intersect the immutable snapshot grant with current permissions and any narrower request. Deny an unapproved class uniformly with a generic `ViewError` before consulting evidence or its availability. Hide unclassified facts. Apply [dependency closure](#format-contract) before checking evidence. If a status, length, error or refusal threshold could distinguish protected data, withhold the entire affected class until the [two-run check](../verification/formal-verification.md#format-proof) is justified.

Authorize every public view outcome again at one publication point, including no-text statuses, cached hits and reportable failures after admission. If authority was revoked or cannot be confirmed, discard the candidate and expose only the same generic denial. Suppress path, cause, evidence status, size and budget details. Preserve the original first fault internally under its own access rules. The core snapshot and earlier publications are unchanged. A later grant cannot widen an existing snapshot.

**Cache scope.** Start without a rendered-document cache. Any later reuse must reapply authorization and reproduce cold status, errors and required limit checks under the current request, including work, temporary storage and final byte ceilings. Bypass the cache if equivalence cannot be established. No cached permission or successful prior render exempts a request.

**Capacity.** Every supported target must publish finite defaults and ceilings per operation and generation. Bind the cost and selection versions, units, supported entry scope and backing owners to that record. Record the supported budget configurations, sharing mode and promised sufficient calls under [§5.5](../language/semantic-contracts.md#budget-traces). Per-call ceilings must be backed by physical admission for concurrent and retained owners or an explicit caller-owned boundary under [§23](#lifetime). Missing or infeasible bounds disqualify the affected capability. A required capability must pass admission. A deployment cannot infer limits from a fixture maximum or silently remove an advertised capability.

| Limit domain | What must fit | Effect of exhaustion for a valid request |
|---|---|---|
| Core | Ordered logical demand, live frames and physical capacity for the supported budget, including recovery | Preserve the first core refusal and charged prefix. Publish no snapshot on terminal failure. |
| Optional capture | Evidence, retained input, temporary pages and undo records within a separate reserve | Keep the core result. Mark requested capture limited. A projection needing no lost evidence remains eligible. |
| Rendering | Work, private buffers, escaping, indentation, width adjustment and final UTF-8 bytes | Return limited without text. A larger allowance can reuse retained evidence. Never retry Decode. |
| Binding and delivery | Input staging, retained owners and simultaneous native and Python output allocations | Apply §25.4 at the failing boundary. Never convert delivery failure into a wire rejection or a truncated document. |

Validate request shape and ceilings before the corresponding operation. Omission selects a finite default. Zero authorizes zero units. Within an approved projection distinguish absent evidence from denied work as in §25.3. With other resources sufficient, a complete N-byte document requires at least N output bytes. Do not debit speculative text against final size. Bound its work and live storage separately. The [target record](#capacity-one) needs independent review and later measurement under the [platform contract](../repository/repository-architecture.md#python-rust-binding).

<a id="capacity-one"></a>
#### Initial target record · B-F2

**PROPOSED · capacity revision 1.** Apply [cost and selection revision 1](#cost-one) and this record separately to every [target row](../repository/repository-architecture.md#target-b1), loaded generation and admitted entry. Use the loader's fixed copy before a generation exists. Pin it for retained objects. Do not accept a source-supplied relaxation. One MiB is 1,048,576 bytes. Each cell gives default / ceiling in the stated units. A single zero means unused. Reject inapplicable overrides. Omitted applicable components use the default independently. Every integer from zero through its ceiling is supported. Do not clamp.

| Core operation | Descriptor MiB | Input MiB | Output MiB | Depth | Items | Steps | Allocated MiB | Live MiB |
|---|---|---|---|---|---|---|---|---|
| Load | 8 / 32 | 0 | 0 | 64 / 128 | 0 | 16777216 / 67108864 | 256 / 512 | 128 / 256 |
| Decode | 0 | 1 / 4 | 0 | 64 / 128 | 65536 / 262144 | 16777216 / 67108864 | 64 / 128 | 32 / 64 |
| Encode | 0 | 0 | 1 / 4 | 64 / 128 | 65536 / 262144 | 16777216 / 67108864 | 64 / 128 | 32 / 64 |

These are logical call limits. Input extent remains an independent framing fact. Use bytes at the API. Treat unsupported dimensions as fixed zero in the vector. The following independent envelopes apply in table order after core options. Use only stages reached by the operation.

| Stage | Work units | Peak private MiB | Retained or delivered MiB |
|---|---|---|---|
| Input staging for Load, Decode and Encode | 67108864 / 134217728 | 64 / 128 | 32 / 64 |
| Optional detail or wire capture | 4194304 / 16777216 | 32 / 64 | 16 / 32 |
| Render per format request | 16777216 / 67108864 | 64 / 128 | 4 / 16 |
| PB export per request | 8388608 / 33554432 | 64 / 128 | 32 / 64 |
| Public delivery per result | 67108864 / 134217728 | 128 / 256 | 64 / 128 |

For these stages count one unit per visited field, item, evidence record or text row and per byte read or produced by the reference conversion, including escaping. An unchanged pin consumes no transfer work. Price each logical input read and output write once per stage. Count render output as final UTF-8 bytes. Other retained amounts are capacities transferred or prolonged by the stage, counting a shared owner once. For public delivery count newly materialized wrapper and destination storage, keeping native source owners in their originating reserve. Include a retained backing even for a short slice. Already admitted shared plans are charged to generation ownership. Enforce each reservation before use. A public delivery of a snapshot counts optional owners only in the capture reserve, even on transfer. Apply §25.3 for optional failures, BindingError for staging, PB or delivery refusal and the core schedule for a logical refusal. Do not debit capture against mandatory delivery.

**Physical boundary.** Require an independently reserved physical arena or equivalent enforceable bound per operation. The initial admission ceiling is 2,048 MiB for Load and 1,024 MiB for each other invocation including both sides of conversions, stack, rollback and allocator overhead. Protect the mandatory path and delivery first, then isolate capture or mark it limited. An inability to secure mandatory capacity is a preflight BindingError. A host backs the stated invocation ceiling independently of the requested capture mode. An admitted optional pool cannot consume another call’s mandatory lease. Do not let optional work change a later core decision. Include capacity held by transferred references in the [owner union](#lifetime). The host owns admission across simultaneous calls, application buffers, old generations and retained handles. Charge each transfer against a host lease by reserving the transfer ceiling at preflight and retain the lease through the final dependent reference. No global process bound follows from these per-call caps. Without a sufficient lease reject before mutable work. Host contention cannot justify a smaller advertised logical envelope.

**Required calls before pricing.** The initial qualification commitment for each of the five rows uses the [58 separate entry files](https://github.com/odango-chan/jiesheng-codec/tree/cdd23751524b75023ee24598cbe43eba37538880/examples/NAS/entry) built individually by the [37.1 recipe](../../../examples/NAS/README.md). Use the [#7 send and receive table](../profiles/nas/nas-schema-mapping.md#phase3-exit) with the [Edition 2023 distinction rules](../profiles/nas/nas-schema-mapping.md#editions-presence). Require all 58 Load calls, including AuthenticationRequest, plus both operations per declared root subject to its exact directional restrictions. The six standalone seeds confer no public entry. Keep receive-only storage, the two restricted cuts, required recoveries and structural handoffs. No additional protocol procedures or external interpretation.

- For each such closure require Load rejection of each single broken import, missing required binding, unclassified extension, conflicting singular option and nested unknown Codec field, even on excluded paths. Use one deletion, substitution or insertion at each applicable original location, retaining the other declarations and repairing enclosing lengths. Bound added data to 256 bytes per mutant. Replay both A-F3 ordering controls as independent design fixtures outside the NAS service set. Also require rejection of each strict truncation that invalidates a required envelope. The required Load set includes these negatives and the original closures. It excludes unrelated descriptors and arbitrary padding. They still follow the same admission and budget rules. For example a 32 MiB plus one byte parseable descriptor with a final unknown option, ample staging and all other funds, stops at byte index 33,554,432 on the scan ceiling. It has no guarantee of reaching source validation.
- On the original roots require the independently classified structural successes, recoveries, malformed inputs and mandatory rejections of that table, in both directions as applicable, including declared Unsupported outcomes. Use a first service envelope of at most 65,536 supplied octets on receive. On send bound aggregate leaf payload to 65,536 octets counting each scalar at its declared host width rounded up, each presence-only leaf as one and each bytes or text occurrence at its actual octet length. Bound submitted occurrences including containers, assertions and repeated items to 16,384. Apply the send envelope before protocol checks, with no filter on measured output or observed cost. Include compatible invalid submissions such as inactive explicit zero and stale assertions. These are explicit service promises for review, not a new wire constraint. Beyond this envelope keep all original semantic obligations at sufficient budget and ordered refusal otherwise. Any independently required wider service takes precedence and must be priced before approval.
- Treat the entire set as a design obligation, including every admitted response under the pinned handoffs. Missing classification, a missing root, an unbounded required environment or an unachievable promise blocks qualification. An observed pass, a single probe or a narrowed implementation acceptance set cannot define membership.

**Service commitment.** Use [call mode](../language/semantic-contracts.md#budget-traces). Apply the same required calls above to every target. Include all legal policies under this revision and certified delegate response bounds. The product of the listed core ranges supplies the candidate budgets. Promise sufficiency at the ceiling vector for every required call, with admitted host capacity. This is stronger than separate reachability. Check that common vector explicitly. Smaller budgets follow the exact prefix rule. Defaults are an operating choice with no blanket success guarantee. Require a nonempty scope and verify every required pair, including negative paths, against the ceiling. If any fails, block the advertised target and revise the record under review. Never discard an expensive required input or infer support from a successful sample.

**Sizing basis.** Start with binary multiples for straightforward cuts. The [earlier NAS study](../profiles/nas/nas-schema-mapping.md#lifetime-cost) used a 1,253,971-byte inventory and at most 15 modeled path records. An 8 MiB scan and depth 64 leave room to test larger inputs. At 1 MiB of scalar transfers, eight steps per octet use half the default execution steps before checks. At 4 MiB they use half the ceiling. The 16 MiB UTF-8 ceiling permits a separate four-byte-per-character destination within the delivery allowance, subject to headers and overlap. These choices bound the qualification experiment. They are neither production measurements nor evidence that all profiles fit.

**Disclosure revision 1.** Use the [initial versions](#view-scope), one reusable snapshot and no rendered cache. The trusted deployment owner may register an authenticated full-inspection principal for a specific target, entry and generation with authority over all typed values, raw bytes, structure, lengths, diagnostics, recovery facts and derivatives of that entry. Only that class may receive the five views, including their evidence statuses. Require explicit authorization for every relevant fact. If any fact is unclassified or outside the grant, withhold the whole affected request class uniformly. No partial-privilege, anonymous, logging-only or cross-principal projections in the first target. Retain masked fixtures as design controls for future policies. The default without registration is generic denial. Recheck all admitted outcomes at [publication](#view-publication). A host lacking ordered revocation cannot advertise formatting. Approval of a concrete deployment and confidentiality evidence remain outstanding.

<a id="single-view"></a>

### 25.5 One document without a reusable value · #43 / #44

**DEFERRED for the initial public surface.** Keep §25.1 unchanged. Its caller can inspect X, export a PB and request several views later. A caller who chooses one document before Decode can give up those rights. Compare two physical realizations of that narrower request. They must agree on the logical decode, including everything needed to establish X, even if no complete X allocation survives or is ever built. This is still one execution of Decode.

| | A · snapshot then format | B · prepare the view during Decode |
|---|---|---|
| Work | Build X and required R. Collect only the evidence requested by the view. After success traverse the snapshot and render. | Keep live facts and bounded deferred records. Render settled fragments into private storage. Finish and publish after root success. |
| Advantage | Handles arbitrary legal order, late decisions, retries on a retained snapshot and multiple consumers. Failed decodes do no rendering. | Can omit value storage, optional event rows and a second traversal. No PB needed on either path. |
| Risk | Retained values and evidence may overlap the complete output. | Output overlaps input, CallState and unresolved decisions. A late fault can discard nearly a whole document. |

**Request boundary.** For review, `codec.decode_view(message_bytes, view, limits=None)` denotes a typed facade for a single projection. It selects the exact kind, version, disclosure and evidence requirements up front. It does not accept a second capture selector. It returns a proposed `DecodedView` carrying K, required R, capture status and one ViewResult, with no X handle, PB export, later formatting or implicit re-decode. The request requires the same authority for K and R as Decode. A restricted logging consumer needs its own approved projection. Future exposure requires a separate decision under the [initial scope](#view-scope). A can serve this facade without exposing its temporary snapshot. Ordinary Decode never returns a reduced result.

#### When may a value be discarded?

At Load, trace every use through the ordered plan, including alternatives, recovery edges and parent exits. For each reachable occurrence record its last possible reader and the scopes that can undo it. Keep typed facts for selectors, presence, declared order, lengths, counts, sibling checks, retained indices, delegation and diagnostics. Retain the raw owner or a bounded copy for pending slices. A parent check, a later duplicate or a policy dependency may extend the lifetime to the root. A value's final use is the last of its core, rollback, disclosure and presentation uses. Text cannot stand in for an unresolved typed fact.

Use B only for a plan, view and policy whose unresolved set, rollback storage, ordering and output growth have verified bounds. Choose the route before consuming input, independent of secrets. Prefer A when the proof, isolation or benefit is missing. Do not optimistically discard data and switch back by decoding again. Facts needed by the core use protected capacity, even if the view is cancelled. No new Schema directive, protocol branch or change to [semantic contracts](../language/semantic-contracts.md#charge-contract) follows.

| View | Earliest safe action inside B | Reason to defer or choose A |
|---|---|---|
| value_tree / value_json | Append a settled child in declared order. Keep ancestor and separator state. | An earlier absent child, final item count, selected empty branch or replacement may only be determined at close. Order on the wire is insufficient. |
| detail_tree / detail_json | Stage committed pieces under stable owners. | Parent summaries can precede children. JSON needs separate value, wire and event sequences. Price all segments plus final assembly. Prefer A until bounded. |
| dump | Append final rows in physical order once visibility, ancestry, role, labels and width are settled. Only the private padding step below may wait. | Hold a shared octet until every contributing bit is classified. Resolve gaps, continued scopes, noncontiguous pieces, local origins and the largest public row start per block. Input length alone cannot determine width. |

#### Commit and failure order

1. Check the request before execution. Run the same guards, cursor advances, delegates and ordered logical charges as A, including logical value costs. The renderer receives facts only. It never reads the cursor, executes rules or calls Python. Private preparation is a proposed exception to the timing of §17.2 step 4 for this request only. Authorization precedes formatting. Publication always follows root commit.
2. At each reversible scope checkpoint text length, pending records, path, indentation, separators, visibility and earlier edits. Restore all on recovery. Truncation alone cannot undo a patch to an earlier row. Preserve paid work and high-water marks. Reattach only authorized recovery observations. Defer output whose later suppression could change disclosure or a public limit result.
3. Isolate optional work. A speculative fragment cannot consume the final document allowance irreversibly. Count only the final authorized UTF-8 document against that limit. Bound temporary work separately. A late core failure wins over any pending rendering outcome. Discard all private output. No prefixes to a file, socket, iterator, logger or callback.
4. On success reproduce §25.3 capture and view status, including limited and unavailable, and §25.4 errors. Finish disclosure, check exact size, then deliver atomically. An optional failure cannot change K, R or the core fault. If the physical optimization can change a contracted status or first refusal at equal budgets, it is ineligible for that configuration. Releasing X never authorizes more core work.

**Review decision.** Retain A as reference. First qualify ordered dumps with bounded pending facts. Keep A for repeat use and as the default for value and detail documents pending target evidence. [NAS comparison](../profiles/nas/nas-schema-mapping.md#single-view-cost) · [Proof plan](../verification/formal-verification.md#single-view-proof).

For a preselected dump, [§25.7](#dump-release) permits tentative private lines with only the final left padding unresolved. All existing publication conditions remain in force.

<a id="last-reader"></a>

### 25.6 Releasing facts during a single dump · #43 / #44

**Decision for review.** Keep A as the reference and default for [§25.5](#single-view). Explore B as an internal strategy for a preselected dump only. [NAS sizing](../profiles/nas/nas-schema-mapping.md#last-reader-cost) separates values needed for later decisions from records waiting for final layout. At most 13 simultaneous fact slots in the sampled orders can coexist with a much larger storage requirement. Joint peaks reach 224 slots on local release or 778 on root release. These numbers belong to the study. They must never become constants in a protocol-neutral runtime.

**Evidence required at Load.** For each supported plan, entry, target, view version and policy, associate a stable operation and binding with its producer, typed fact, readers, owner, release condition, capacity and fallback. Keep this evidence separate from Schema syntax. A shared subplan may have different readers at different use sites. Identify an instance by its live scope, iteration, arm and origin. A declaration id alone loses distinct occurrences.

| Class | Retain through the last possible use |
|---|---|
| Guard and selector | Preserve unknown, absent, explicit zero, selected empty and ignored states where observable. Defer a check only when an independent boundary permits progress. |
| Region and sibling | Keep original order, counts, endpoints and aggregate state through relevant parent checks, duplicate handling, recovery and diagnostics. A child return alone proves none of these dead. |
| Bit and presentation | Resolve origin, all contributing bits, gaps, public label, continuation, column width and disclosure. A final local row may enter the private buffer only in final order with any necessary undo still live. |
| Ownership and recovery | Keep the owner of slices, delegated spans and previous versions through the last possible rollback, error projection or output read. Separately charge copied material. |

At a transition, complete the old reads and secure recovery state before reusing a slot. If old and new facts must coexist, split the transition and price both. A pending check must own every operand it will later need. Storing a name alone cannot reconstruct a discarded value. A sealed subtree may still require an ancestor undo record. Only root commit may publish. Core charges, first fault, optional view limits and failure atomicity follow §25.5.

**Selection.** Apply [the proof criteria](../verification/formal-verification.md#last-reader-proof) before considering savings. Use public information available before consumption. If the root is unknown, require one strategy safe across all possible roots or use A. A per-probe maximum cannot justify a production reservation. Reject B for an unbounded wait, an opaque reader without a contract, uncertain order or insufficient isolation. Do not switch by secret-dependent size or retry. A disabled view must leave enough protected capacity to finish core checks. No change to ordinary Decode, Python PB, Schema Language or Semantic Contracts.

<a id="dump-release"></a>

### 25.7 When can a dump row be retired? · #43 / #44

**Proposed refinement of [§25.6](#last-reader).** For a preselected [2.0 dump](#dump-layout), separate settling the content, retiring the source record, fixing the left margin and publishing the document. An ordered private suffix may replace a record before final alignment. The caller receives the whole document only after success. Keep A as default. [Cost and counterexamples](../profiles/nas/nas-schema-mapping.md#dump-release-cost) · [Proof plan](../verification/formal-verification.md#dump-release-proof).

#### What may leave the queue

Only drain a contiguous prefix in final physical order. For every surviving continuation it must have the same authorized text up to left padding. A continuation that discards it must be covered by a saved suffix boundary. Never jump an unknown earlier row. A source can be reclaimed only after its core, diagnostic, disclosure and undo readers have also finished or retain equivalent independent evidence.

| Boundary | Earliest sufficient evidence | What keeps it pending |
|---|---|---|
| Octet | Bind local origin to physical space and occurrence. Settle the selected contributors, fixed bits, gaps, disclosure and ordering of all eight positions. Decide the first hex cell once. | A later hidden bit can change the entire cell to XX. A structural header within the octet consumes no bits. Wait for the end of a maximal hidden run or keep a bounded run summary. |
| Nested value | Parent identity, opening label, arm, retained index, physical ordinal, separator and last-fragment annotation are settled for emitted rows. Save the actual ancestor chain. | A pending earlier sibling, count in a header, suppression, reparenting or delegate can change prior text. Hold the affected suffix. Preserve identity for a later [continued] even after releasing its prior row. |
| Event or space | Close a continuation before a gap, event, protection boundary or space change. Keep the label and suffix events in their specified positions. | Local coordinates alone cannot merge two carriers. Deferred events after the physical body need their own bounded storage. |

#### Delayed alignment without a row table

For one contiguous coordinate block keep the body start, count n of aligned nonempty lines, sum s of provisional offset widths and maximum w. Use checked arithmetic. Exclude title, separators, space labels and event trailers from n. Stage each approved offset with width u = max(3, decimal digits of its public row start). Use u = 3 for structure and continuation lines with blank offset columns. Keep LF framing and single-line escaping. The final width is w = max(3, all u). A hidden end, payload length or suppressed row cannot widen a column.

For a settled block the additional size is n × w − s ASCII spaces. If zero, do nothing. Otherwise secure the final capacity, walk the private block backwards by LF and prepend w − u spaces to each aligned line. Recover u only from the unambiguous leading offset field ending in `>` or the defined blank prefix. Ignore quoted content. Restrict this method to blocks where these classes are uniquely recognizable. No raw wire reread, second Decode or per-line offset vector is required. Budget one extra traversal and possible relocation. A new backing allocation may overlap the old one. A block with ambiguous framing needs another priced representation or A.

Never shift bytes across an active rollback mark. Align a closed block only when surviving marks precede the entire block and no later suffix must move. Otherwise wait and price the block directory, or exclude the route. Enforce the view limit on the exact surviving UTF-8 document before delivery. Separately bound tentative work and scratch. If a transient shortage could alter the reference outcome, the schedule lacks admission evidence.

#### Rollback and allocation

Before entering a recoverable region save the byte boundary, width state, pending front and tail, open carrier or run, path and continuation state, indices, separators and pending status. Save previous versions or delay any mutation before that boundary. Truncation alone works only for pure appends with restorable metadata. On recovery restore all of it, preserve paid work and high-water charges, then append only the authorized recovery observation. A root fault discards all output. A speculative wide row cannot permanently widen retained rows or force a view failure.

**Capacity choice.** Separate protected facts from optional presentation. A small initial area plus reusable fixed-size pages can avoid per-root physical reservation. Prove independent limits and availability for both pools, including checkpoints, pages retained after undo, owners and output growth. A resource guarantee may still require reservation authority. Discarding optional work cannot release logical core charges or manufacture a different limited result. Public configuration chooses the strategy before consumption. Unproved cases use A from the start. No API, format version, Schema or protocol-specific runtime branch changes.

<a id="format-contract"></a>

## 26. Formatted Output · final design review for #43

**Candidate, pending acceptance.** Fix the document shape and display conventions for review. [§25](#public-api) owns requests, status and lifetime. [§17](#formatted-output) owns the evidence and [§22](#detail-layout) a possible storage layout. None of these documents is an Encode input. The [complete examples](#format-examples) specify one authorized display of each fixture. They do not authorize release of packet captures.

### 26.1 One projection, two orders

Bind the request to one committed snapshot, entry, revision, view kind, version and disclosure policy. First decide which facts may be revealed, including structure. Then check the evidence needed for those facts. Build the following logical projection, without requiring a second tree in memory.

| View | Content and order | Excluded |
|---|---|---|
| `value_json`, `value_tree` | The same permitted X in declaration order, with effective list indices and selected arms. | Physical ordinals, raw framing, K, recovery history and offsets. |
| `detail_json`, `detail_tree` | The same value plus ordered occurrences, framing, pieces and permitted events. Keep ignored occurrences separate. | Uncommitted children and guessed wire facts. |
| `dump` | Authorized physical leaves and framing in wire order. Use paths to carry hierarchy. | Additional bit ownership for containers, derived values or aliases. |

A plan node can be shared. Its displayed occurrence cannot. In §27.1 the key identifier precedes `tsc` in the value, while `tsc` precedes it on the wire. Neither order may be substituted for the other. A physical ordinal is scoped to its parent and use. It is never a global IE number.

### 26.2 JSON contract

The document is one UTF-8 JSON object without a BOM. Reject duplicate member names, non-finite numbers, unpaired surrogates and invalid references. Object key order and insignificant whitespace do not carry meaning. Array order does. The result carries kind, version and status outside the text. Use the exact case of the following keys.

- **Value.** The root is a node. Each visible node has `name` and `kind`. Names are stable display identifiers within a binding. A SEQUENCE has ordered `children`. A SEQUENCE OF has ordered `items`, indexed from zero. A CHOICE names `arm` and has one selected child for VALUE. OPEN names the resolved `target` and carries one authorized child. Without a confirmed interpretation retain opaque OCTETS. No implicit nested decoding.
- **Presence.** A visible optional use requires `presence` equal to `absent` or `present`. An absent use has no content. Mandatory uses imply present. Present empty bytes use `hex` equal to the empty string. Empty lists use an empty `items` array. A selected empty message still has an empty `children` array. An EMPTY row has `caseId` and no arm or child. Retain the independent key at its own field. A field outside an agreed display scope has no row and cannot be inferred absent.
- **Leaves.** INTEGER and ENUM use `value` as an exact decimal string. An optional ENUM `label` interprets that number. An unknown code retains the number without a fabricated label. BOOLEAN uses a JSON Boolean, TEXT a JSON string. OCTETS uses uppercase even-length `hex` in byte order. BITS uses a binary `value` and decimal `bitLength` equal to its digit count. All integer quantities including endpoints and ordinals use decimal strings, no leading zeros or plus sign, zero written `0`. A derived annotation has `origin` equal to `derived` and no piece. A hidden content node retains only authorized identity, kind, presence if applicable and `state` equal to `redacted`. Never use null for these distinctions.
- **Detail.** Exactly `value`, `wire` and `events` at the top level. The first is the entire value document under the same authorization. The other two are arrays, empty when appropriate. Each wire row has `path`, local physical `ordinal`, `form` and ordered `pieces`. A path starts at the root (`$` alone), otherwise uses child names separated by dots and zero-based list indices in brackets. Items use their index in place of their type name. Use stable ASCII identifiers composed of letters, digits and underscores starting with a letter or underscore. Reject ambiguous aliases when binding the view. No PB field number or private pointer is a path.
- **Pieces.** `role` identifies T, L, V, alignment PAD or a concealed MASK. `bits` is a nonempty array of ordered half-open bit pairs in the root frame. A local-only piece must identify its `space`. Never mix incomparable origins. `observed` is an authorized unsigned decimal reading such as a tag or octet length. `summary` true marks an enclosing V covered by descendants, not another physical owner. Order rows by first start in each space, parent before child on ties, then stable occurrence order. Keep disjoint fragments in value order within a piece. Sort their split rows independently for dump output.
- **Events.** Use `parent`, `use`, `ordinal` and `disposition` in committed physical order. Reference an effective `path` only if it exists. A recovery can add `faultBit`, `evidenceEnd` and `resumeBit` separately. An undefined coordinate is omitted. A permitted optional fact with missing evidence can use `state` equal to `unavailable`. If a required visible fact lacks evidence apply §25.3 to the whole view. Do not manufacture an empty event list to hide a required failure.

<a id="ignored-occurrence"></a>

**Ignored list item with committed framing.** Only an occurrence with an effective path can own an ordinary wire row in detail JSON. For an ignored item, use one event keyed by the authorized parent occurrence, source use and physical ordinal. Use the retained parent's path for `parent`. There is no item `path`. If the approved projection includes verified framing, attach `form` and ordered `pieces` to that event together, using the piece rules above. Never duplicate those pieces in `wire`, retain a rolled-back child or infer inspected data from a resume point. If only disposition is authorized, omit both framing members. Apply §25.3 for missing required evidence and §26.4 for hidden or ambiguous ownership. This clarifies the unreleased candidate. Apply §26.5 to later changes.

Consider a root SEQUENCE with a list named `items` and dispositions Keep, Ignore, Keep. The two retained paths are `items[0]` at physical 0 and `items[1]` at physical 2. Suppose the middle occurrence has a verified tag 33 at [24,32) and length zero at [32,40). Its entire authorized framing appears once in this detail JSON event.

```json
{"parent":"$","use":"items","ordinal":"1","disposition":"ignored","form":"TLV","pieces":[{"role":"T","bits":[["24","32"]],"observed":"33"},{"role":"L","bits":[["32","40"]],"observed":"0"}]}
```

The detail tree appends the following event after the effective tree. The dump excerpt begins inside the open `items` list after its first kept item. At depth 2 give the local use and physical ordinal without brackets, then print the authorized pieces at depth 3 in physical order. Its event trailer carries the disposition once, without repeating the pieces. The next kept item still uses `[1] @2`. Neither value view gains a child.

```text
EVENT $ items @1 ignored TLV T=33[24,32) L=0[32,40)
```

```text
                            ..items @1  TLV
  3>  21  00100001  T         ..type = 33
  4>  00  00000000  L         ..length = 0 octets
```

```text
EVENT $ items @1 ignored
```

For the separate bounded recovery witness in §17.4, an illustrative `events` member uses a synthetic public use name. The corresponding event line follows the detail tree or dump after the physical rows. Keep the three positions in bits. A gap between the evidence end and resume point is neither an effective value nor proof that its bits were inspected.

```json
[{"parent":"$","use":"item","ordinal":"0","disposition":"ignored","faultBit":"84","evidenceEnd":"88","resumeBit":"96"}]
```

```text
EVENT $ item @0 ignored faultBit=84 evidenceEnd=88 resumeBit=96
```

For the fragmented example in §22.4 the `bits` array is `[["148","152"],["176","180"]]`. It contains eight bits, not a continuous 32-bit read. Keep the gap out of the logical value and retain its own physical owner.

### 26.3 Tree and dump typography

Use UTF-8, LF between lines, no terminal LF, tabs, color codes or trailing spaces. Never wrap or truncate within a document. Quote free text as JSON strings on one line. Escape control characters, line separators and directional controls. Labels are data. They cannot inject a new field, row or indentation level.

**Tree.** Use preorder with two spaces per depth. Show identifier or `[index]`, kind and any explicit presence. Use `->` for a selected arm or resolved target, `=` for a leaf, `0x` for octets and `0b` for bits. Empty octets end at `0x`. An empty list displays `[0 items]`. A missing optional ends with `absent`. Use `<redacted>` and `<unavailable>` as distinct markers. Detail appends `@ordinal form` and each role, optional reading and bit range on its owning line. Mark summary ranges with `+` after the role. Put standalone masks and committed events after the tree in separate rows. Keep the value order even if offsets decrease.

For the detail tree, print a bare V form just once. Put two spaces before `@`. Show the item name after its index and the quoted enum label after its number. Separate roles by one space.

<a id="dump-layout"></a>

#### Hierarchical dump · 2.0 candidate

[Early retirement and alignment](#dump-release) affects private preparation only. The output grammar and 2.0 examples remain unchanged.

[Read NAS](#dump-nas) · [Compare the two PFCP groups](#dump-pfcp) · [Follow the NGAP selection](#dump-ngap) · [Earlier flat examples](https://github.com/odango-chan/jiesheng-codec/blob/e3ff71275253345f2cd4ec527427a632d4c3be9e/docs/design/generic-codec/rust-runtime.md#format-examples)

**Review question.** Can a reader locate the owning instance, the bits and their meaning in one pass? In the earlier NGAP example the reader had to expand `@ie0` to understand two different `criticality` fields. In PFCP the group path repeated on every header octet. We keep the dotted field cues and structural lines of the supplied dumps. Use two visible dots at the start of each local label and two more spaces per level. This avoids counting long runs of dots. Keep full paths in detail JSON for precise lookup. No profile-specific rendering branch is needed.

| Reading task | Flat paths | Indented dump |
|---|---|---|
| NAS, octet 3 | Three copies of the raw octet and no explicit parent line | One hex cell. The `ng_ksi` header groups `tsc` and the three-bit identifier below it. |
| PFCP, octets 52 and 212 | Read a path suffix to distinguish two PDR IDs | Align the two indexed groups. Read T, L and V under the corresponding group and child. |
| NGAP, octets 16 and 17 | Resolve an alias and distinguish two suffixes | The outer length 46 is under `value`. The inner length 45 belongs to `NAS_PDU` one level deeper. |

**Left columns.** Use a monospaced font. For the three examples the zero-based starts are 0 for the offset field, 6 for hex, 10 for bits, 20 for the role and 26 for the first `..`. Each offset is a right-aligned decimal octet number of width W followed by `>`. W is the larger of 3 and the digits of the largest public row start in that coordinate block. A wider W shifts every later column by W−3. Separate cells by two ASCII spaces. Hex has width 2, bits 8 and role 4, left aligned. Strip trailing spaces. Never use a hidden extent to size a column.

**One byte, several owners.** Split at octet boundaries. Order by coordinate space, octet, first intersecting bit and stable row order. Start each local space with its authorized identifier. On the first row of an octet show its offset and hex cell once. A later part of that same octet leaves both cells blank, even across a structural line. A new octet always repeats both cells, even when equal to the last. No continuation across a space change, gap, masked run or event. The eight positions read MSB first. `0` and `1` are disclosed bits, `-` is outside this piece and `?` conceals a bit inside it. PAD accounts for alignment and never changes a typed value.

**Right column.** Put the root name and kind on the first line, separated by two spaces. The root has depth 0. Put the marker `..` at column `26 + (W−3) + 2(d−1)` for depth d ≥ 1. A node header gives the local name, two spaces and the visible form or kind. Prefer TLV or LV when present. A list header names the list and SEQUENCE OF. Start an element with its logical `[index]` and type name. Put one empty line before a subsequent sibling element starting a new octet. Descend through the actual committed parent chain. Returning to the same or a shallower depth ends prior sibling scopes. Do not infer ancestry from equal values or adjacent offsets.

**Labels and evidence.** A header without wire cells consumes no bits. A selected arm can share the selector row, as on NGAP octet 0. The selector remains the only owner of those bits. An OPEN target does not imply another Decode. Give each physical row its role. Put the local interpretation on the final row of a multi-octet piece. Use `type` and `length` for T and L, including the length unit. A framed scalar uses `value` under its frame. Display a direct leaf as `name = value`, including its quoted enum label when authorized. Show only agreed bounded interpretations. Never repeat an aggregate V over its descendants.

**Interrupted scopes.** Keep physical order for disjoint pieces. Reopen the visible ancestor chain from the longest common prefix of occurrence identities and mark a returning header `[continued]`. A reopened header adds no occurrence or charge to the core. Keep the physical ordinal separate from the logical index. Where the two differ, append the authorized physical ordinal. For example, `[1] @2` means the second retained item came from the third physical occurrence. A skipped occurrence has no invented logical index. Link its authorized event to the actual parent and use as in the [ignored item example](#ignored-occurrence). If an essential distinction is secret, collapse the protected scope or deny the view. Never move a surviving child to another parent.

Only the dump role column uses `*`. The [display mapping](#format-decision) leaves the V and L evidence in detail JSON and the detailed tree unchanged. Suppress protected roles before choosing a glyph.

**Concealed runs.** For each maximal aligned run of hidden octets with the same public owner and decision show offset a, `XX`, `????????` and `<redacted> [a,b)` in octets. Use V for a hidden value or MASK for an opaque gap under its nearest authorized parent. Do not cross visible boundaries. In JSON a standalone MASK row has `path`, `form` and one MASK piece, without an ordinal. In the detail tree list it as `MASK path [start,end)` in bits. If extent is private, suppress offsets, range length and revealing subsequent positions. Deny the coordinate-bearing view unless a safe projection was specified.

**What changes for a reader?** In the old excerpt the two lengths were attached to the following paths. Understanding `@ie0` required an earlier declaration.

```text
16>  2E  00101110  L @ie0.value = 46
17>  2D  00101101  L @ie0.value.NAS_PDU = 45
```

The [new NGAP dump](#dump-ngap) names the OPEN container before its length and the OCTETS child before its own length. Thus 46 includes one length octet and 45 content octets. In PFCP, the value at octet 221 belongs to `pdrId` in group [1], although that child has physical ordinal 0 within its parent. In NAS the structural line between the high and low nibbles consumes no new octet. Use these three questions for a side-by-side reading review. No user timing study has been run.

| Fixture | Lines, flat → indented | UTF-8 bytes, flat → indented | Longest line in columns, flat → indented |
|---|---:|---:|---:|
| NAS | 11 → 13 | 404 → 592 | 51 → 65 |
| PFCP | 26 → 32 | 1007 → 1194 | 45 → 52 |
| NGAP | 15 → 20 | 636 → 925 | 62 → 62 |

These ASCII examples total 2047 → 2711 bytes, including the PFCP separator line. The extra 664 bytes buy structure and explicit readings. Do not infer a production memory bound or a speedup. If the selected rendering exceeds its allowance, return `limited` without a document. Do not fall back to flat output, drop indentation, skip labels or cut a scope. Budget the active ancestor stack, width prepass over public row starts and every emitted space separately from Decode. A new coordinate block or context restart must identify its own parent and octet before any continuation.

### 26.4 Disclosure precedes formatting

Policy is bound to the snapshot. A request can only narrow it. Treat existence, name, value, discriminator, order, repetition count, extent, diagnostics and raw bits as separate permissions. Missing permission hides the fact. Follow dependencies through aliases, labels, counts, selected branches, parent ranges, checksums and embedded coordinates until no more visible facts become unsafe. A summary never widens a child permission. Remove the unsafe fact or collapse the enclosing structure to one fixed marker. If the promised shape cannot safely be delivered, return a generic ViewError without a document or sensitive reason.

For byte 3 of §27.1, hiding the low nibble hides both `tsc` and the identifier, any composite numeric label and the whole hex cell. If the split itself is public the following excerpt shows three bit rows and a structural header. If not, collapse the hidden half to one mask. Apply the same rule to the rendered explanation, event text, aggregate payloads and any cached document. A cache requires identical snapshot, view, version and effective permissions. Apply the [publication and cache rules](#view-publication) on reuse.

```text
  3>  XX  0000----  V     ..spare_half_octet_2 = 0
                          ..ng_ksi  SEQUENCE
          ----?---  V       ..tsc = <redacted>
          -----???  V       ..nas_key_set_identifier = <redacted>
```

The redacted state of a leaf hides V. Its L, T and range need independent disclosure decisions. If they imply a hidden value they cannot be shown. A redacted complete document is complete relative to the permitted projection. Missing optional capture, present empty content and concealed content are different. A formatter cannot restrict a caller already entitled to X or PB. Test the public status, emitted size and text for leaks. Treat timing and host-level channels separately. No constant-time claim follows.

When a limit or failure could reveal a private fact, deny that entire request class uniformly unless disclosure safety has been established across all permitted variations. Apply policy revocation before serving cached text. A pinned format default cannot preserve an obsolete permission.

### 26.5 Version compatibility

Use an exact pair of view kind and `major.minor` in the result. The two JSON and two tree views retain their 1.0 candidates. The new dump is a 2.0 candidate because its indentation, continuation and range syntax change the text contract. The earlier flat 1.0 draft is a comparison baseline. Neither number implies shipment. A request for 1.0 must never receive a 2.0 dump. Record the pair alongside saved text. No metadata line precedes JSON. Omission selects the bound default from §25.3. A version request must match exactly or fail with ViewError. Never silently return the nearest version. Compare results only after fixing schema, authorized projection and policy separately.

| Change | Decision |
|---|---|
| New optional descriptive JSON member with no effect on existing interpretation | New minor. Require an explicit version request or bound default. A reader may ignore only documented optional additions. |
| Rename, removal, scalar type, order semantics, new required kind, interpretation of absence, role, unit or redaction token | New major. Unknown mandatory semantics fail closed. |
| Tree indentation, column separators, bit order, range convention or line endings change | New major for that text kind. Keep the old renderer only while safe and supported. |
| Security correction, policy tightening or retired renderer | Never restore unsafe disclosure for compatibility. Apply current restrictions or refuse. A schema or locale change alone does not select another format. |

[Verification and decision gates](../verification/formal-verification.md#format-proof) · [NAS checks](../profiles/nas/nas-schema-mapping.md#format-cases)

<a id="format-decision"></a>

#### #43 review decision · role markers and disclosure

**Proposed for engineering acceptance.** Use the [initial version set and authority](#view-scope) with §26.5. The 2.0 draft here supersedes the earlier draft before release. The single `*` in the supplied NGAP dump identifies structural control bits. It has no privacy meaning. Choose the marker from the committed encoding role, never from a protocol name or a guess based on a bit pattern.

| Evidence | Dump role | Check |
|---|---|---|
| Explicit wire T, L or V, including nested TLV, LV and a direct V bit field | T, L or V | No star in the NAS or PFCP examples. A shared nibble is still a V. |
| Packed control without a T/L/V envelope, such as a CHOICE index or a packed length determinant | `*` | In the NGAP fixture the selector at [0,3) and the determinants at [128,136) and [136,144) are control. Keep the readings 46 and 45. |
| Ordinary payload, enumerated field, alignment, structural heading | V, V, PAD, no role respectively | No star for procedureCode, criticality, padding or the NAS-PDU contents. |

The two length markers are a display convention proposed for this fixture. The detail rows still identify the selector and measured lengths. Resolve the precise role from approved source and encoding metadata, together with the occurrence. Do not reclassify all L rows as controls. If the mapping is missing, apply the missing-evidence rule. No inferred PER support. Additional protocol applications require their own evidence.

**Separate policy.** Disclosure controls which bits and annotations are visible. A hidden hex cell uses `XX`, never an asterisk. Hidden bits use `?`. A MASK interval represents deliberately withheld input in a fixture with public boundaries. It is not a protocol field or a required feature of NAS or PFCP. With fully authorized evidence there are no such rows. Unavailable evidence never produces an invented masked run.

**Delivery.** The five view contracts, example windows, version refusal, recovery, visibility and budget controls are specified for review. The deployment owner must approve a disclosure policy and finite limits per target. Until then unclassified facts remain hidden and unsafe request classes are refused uniformly. The [binding contract](../repository/repository-architecture.md#python-rust-binding) preserves both delivery status and the original snapshot. Keep #43 open for acceptance under #9 and #10. No renderer or installed package has been validated.

<a id="format-examples"></a>

## 27. Complete documents for three display fixtures

Each of the 15 blocks is the entire text returned on `complete` for that view (JSON and trees 1.0, dump 2.0). The headings and Markdown fences are outside the document. JSON indentation is for review. No ellipsis stands for missing output. The root and approved extent belong to the fixture. The masked runs are actual output. The blocks are manually specified expectations, not runtime transcripts. Read [the input boundaries](#formatted-output) before using them as test data.

[AuthenticationRequest](#format-nas) · [Create PDR](#format-pfcp) · [Initial UE Message](#format-ngap)

<a id="format-nas"></a>

### 27.1 NAS · AuthenticationRequest

**Structural display only.** The [direction](../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto#L39) is network to UE. The [source IE note](../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto#L4823) reserves identifier 7 in this direction. With bits `111`, TSC does not apply. In all five documents `tsc = false` records the raw zero at bit 28 only. Do not use this fixture as a conforming send, a protocol acceptance test or an inference about a security context.

Use all seven octets `7E 00 56 07 02 00 00` from §17.3. Display the ten declared fields, including the three absent optionals. This fixture keeps the header and spare fields visible. Expand the low nibble as the [NAS schema](../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto) specifies. The two zero ABBA octets are synthetic data. A missing last octet cannot yield these documents.

#### value_json

```json
{
  "name":"AuthenticationRequest","kind":"SEQUENCE","children":[
    {"name":"extended_protocol_discriminator","kind":"ENUM","value":"126"},
    {"name":"security_header_type","kind":"ENUM","value":"0"},
    {"name":"spare_half_octet","kind":"INTEGER","value":"0"},
    {"name":"message_type","kind":"ENUM","value":"86"},
    {"name":"ng_ksi","kind":"SEQUENCE","children":[
      {"name":"nas_key_set_identifier","kind":"INTEGER","value":"7"},
      {"name":"tsc","kind":"BOOLEAN","value":false}
    ]},
    {"name":"spare_half_octet_2","kind":"INTEGER","value":"0"},
    {"name":"abba","kind":"SEQUENCE","children":[
      {"name":"value","kind":"OCTETS","hex":"0000"}
    ]},
    {"name":"authentication_parameter_rand","kind":"SEQUENCE","presence":"absent"},
    {"name":"authentication_parameter_autn","kind":"SEQUENCE","presence":"absent"},
    {"name":"eap_message","kind":"SEQUENCE","presence":"absent"}
  ]
}
```

#### value_tree

```text
AuthenticationRequest SEQUENCE
  extended_protocol_discriminator ENUM = 126
  security_header_type ENUM = 0
  spare_half_octet INTEGER = 0
  message_type ENUM = 86
  ng_ksi SEQUENCE
    nas_key_set_identifier INTEGER = 7
    tsc BOOLEAN = false
  spare_half_octet_2 INTEGER = 0
  abba SEQUENCE
    value OCTETS = 0x0000
  authentication_parameter_rand SEQUENCE absent
  authentication_parameter_autn SEQUENCE absent
  eap_message SEQUENCE absent
```

#### detail_json

```json
{
  "value":{
    "name":"AuthenticationRequest","kind":"SEQUENCE","children":[
      {"name":"extended_protocol_discriminator","kind":"ENUM","value":"126"},
      {"name":"security_header_type","kind":"ENUM","value":"0"},
      {"name":"spare_half_octet","kind":"INTEGER","value":"0"},
      {"name":"message_type","kind":"ENUM","value":"86"},
      {"name":"ng_ksi","kind":"SEQUENCE","children":[
        {"name":"nas_key_set_identifier","kind":"INTEGER","value":"7"},
        {"name":"tsc","kind":"BOOLEAN","value":false}
      ]},
      {"name":"spare_half_octet_2","kind":"INTEGER","value":"0"},
      {"name":"abba","kind":"SEQUENCE","children":[
        {"name":"value","kind":"OCTETS","hex":"0000"}
      ]},
      {"name":"authentication_parameter_rand","kind":"SEQUENCE","presence":"absent"},
      {"name":"authentication_parameter_autn","kind":"SEQUENCE","presence":"absent"},
      {"name":"eap_message","kind":"SEQUENCE","presence":"absent"}
    ]
  },
  "wire":[
    {"path":"extended_protocol_discriminator","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["0","8"]]}]},
    {"path":"spare_half_octet","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["8","12"]]}]},
    {"path":"security_header_type","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["12","16"]]}]},
    {"path":"message_type","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["16","24"]]}]},
    {"path":"spare_half_octet_2","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["24","28"]]}]},
    {"path":"ng_ksi","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["28","32"]],"summary":true}]},
    {"path":"ng_ksi.tsc","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["28","29"]]}]},
    {"path":"ng_ksi.nas_key_set_identifier","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["29","32"]]}]},
    {"path":"abba","ordinal":"0","form":"LV","pieces":[
      {"role":"L","bits":[["32","40"]],"observed":"2"},
      {"role":"V","bits":[["40","56"]],"summary":true}]},
    {"path":"abba.value","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["40","56"]]}]}
  ],
  "events":[]
}
```

#### detail_tree

```text
AuthenticationRequest SEQUENCE
  extended_protocol_discriminator ENUM = 126  @0 V[0,8)
  security_header_type ENUM = 0  @0 V[12,16)
  spare_half_octet INTEGER = 0  @0 V[8,12)
  message_type ENUM = 86  @0 V[16,24)
  ng_ksi SEQUENCE  @0 V+[28,32)
    nas_key_set_identifier INTEGER = 7  @0 V[29,32)
    tsc BOOLEAN = false  @0 V[28,29)
  spare_half_octet_2 INTEGER = 0  @0 V[24,28)
  abba SEQUENCE  @0 LV L=2[32,40) V+[40,56)
    value OCTETS = 0x0000  @0 V[40,56)
  authentication_parameter_rand SEQUENCE absent
  authentication_parameter_autn SEQUENCE absent
  eap_message SEQUENCE absent
```

<a id="dump-nas"></a>

#### dump

```text
AuthenticationRequest  SEQUENCE
  0>  7E  01111110  V     ..extended_protocol_discriminator = 126
  1>  00  0000----  V     ..spare_half_octet = 0
          ----0000  V     ..security_header_type = 0
  2>  56  01010110  V     ..message_type = 86
  3>  07  0000----  V     ..spare_half_octet_2 = 0
                          ..ng_ksi  SEQUENCE
          ----0---  V       ..tsc = false
          -----111  V       ..nas_key_set_identifier = 7
                          ..abba  LV
  4>  02  00000010  L       ..length = 2 octets
  5>  00  00000000  V
  6>  00  00000000  V       ..value = 0x0000
```

<a id="format-pfcp"></a>

### 27.2 PFCP · Session Establishment Request

The authorized window ends at octet 373, immediately after the second group. Keep the first flag octet, the two Grouped IE headers at 52 and 212 and both PDR ID headers from the supplied example. Replace their ID contents with synthetic 1 and 2. The prefix after the flags and the remainder of each group are concealed. The two displayed groups end at 56 + 156 = 212 and 216 + 157 = 373. The group V includes each nested header. Neither V includes its own header. This is a presentation fixture, not a claim about total packet length or a supported PFCP entry.

#### value_json

```json
{
  "name":"SessionEstablishmentRequest","kind":"SEQUENCE","children":[
    {"name":"version","kind":"INTEGER","value":"1"},
    {"name":"flags","kind":"BITS","value":"00001","bitLength":"5"},
    {"name":"createPdr","kind":"SEQUENCE OF","items":[
      {"name":"CreatePDR","kind":"SEQUENCE","children":[
        {"name":"pdrId","kind":"INTEGER","value":"1"}
      ]},
      {"name":"CreatePDR","kind":"SEQUENCE","children":[
        {"name":"pdrId","kind":"INTEGER","value":"2"}
      ]}
    ]}
  ]
}
```

#### value_tree

```text
SessionEstablishmentRequest SEQUENCE
  version INTEGER = 1
  flags BITS = 0b00001
  createPdr SEQUENCE OF
    [0] CreatePDR SEQUENCE
      pdrId INTEGER = 1
    [1] CreatePDR SEQUENCE
      pdrId INTEGER = 2
```

#### detail_json

```json
{
  "value":{
    "name":"SessionEstablishmentRequest","kind":"SEQUENCE","children":[
      {"name":"version","kind":"INTEGER","value":"1"},
      {"name":"flags","kind":"BITS","value":"00001","bitLength":"5"},
      {"name":"createPdr","kind":"SEQUENCE OF","items":[
        {"name":"CreatePDR","kind":"SEQUENCE","children":[
          {"name":"pdrId","kind":"INTEGER","value":"1"}
        ]},
        {"name":"CreatePDR","kind":"SEQUENCE","children":[
          {"name":"pdrId","kind":"INTEGER","value":"2"}
        ]}
      ]}
    ]
  },
  "wire":[
    {"path":"version","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["0","3"]]}]},
    {"path":"flags","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["3","8"]]}]},
    {"path":"$","form":"MASK","pieces":[{"role":"MASK","bits":[["8","416"]]}]},
    {"path":"createPdr[0]","ordinal":"0","form":"TLV","pieces":[
      {"role":"T","bits":[["416","432"]],"observed":"1"},
      {"role":"L","bits":[["432","448"]],"observed":"156"},
      {"role":"V","bits":[["448","1696"]],"summary":true}]},
    {"path":"createPdr[0].pdrId","ordinal":"0","form":"TLV","pieces":[
      {"role":"T","bits":[["448","464"]],"observed":"56"},
      {"role":"L","bits":[["464","480"]],"observed":"2"},
      {"role":"V","bits":[["480","496"]]}]},
    {"path":"createPdr[0]","form":"MASK","pieces":[{"role":"MASK","bits":[["496","1696"]]}]},
    {"path":"createPdr[1]","ordinal":"1","form":"TLV","pieces":[
      {"role":"T","bits":[["1696","1712"]],"observed":"1"},
      {"role":"L","bits":[["1712","1728"]],"observed":"157"},
      {"role":"V","bits":[["1728","2984"]],"summary":true}]},
    {"path":"createPdr[1].pdrId","ordinal":"0","form":"TLV","pieces":[
      {"role":"T","bits":[["1728","1744"]],"observed":"56"},
      {"role":"L","bits":[["1744","1760"]],"observed":"2"},
      {"role":"V","bits":[["1760","1776"]]}]},
    {"path":"createPdr[1]","form":"MASK","pieces":[{"role":"MASK","bits":[["1776","2984"]]}]}
  ],
  "events":[]
}
```

#### detail_tree

```text
SessionEstablishmentRequest SEQUENCE
  version INTEGER = 1  @0 V[0,3)
  flags BITS = 0b00001  @0 V[3,8)
  createPdr SEQUENCE OF
    [0] CreatePDR SEQUENCE  @0 TLV T=1[416,432) L=156[432,448) V+[448,1696)
      pdrId INTEGER = 1  @0 TLV T=56[448,464) L=2[464,480) V[480,496)
    [1] CreatePDR SEQUENCE  @1 TLV T=1[1696,1712) L=157[1712,1728) V+[1728,2984)
      pdrId INTEGER = 2  @0 TLV T=56[1728,1744) L=2[1744,1760) V[1760,1776)
MASK $ [8,416)
MASK createPdr[0] [496,1696)
MASK createPdr[1] [1776,2984)
```

<a id="dump-pfcp"></a>

#### dump

```text
SessionEstablishmentRequest  SEQUENCE
  0>  21  001-----  V     ..version = 1
          ---00001  V     ..flags = 0b00001
  1>  XX  ????????  MASK  ..<redacted> [1,52)
                          ..createPdr  SEQUENCE OF
                            ..[0] CreatePDR  TLV
 52>  00  00000000  T
 53>  01  00000001  T         ..type = 1
 54>  00  00000000  L
 55>  9C  10011100  L         ..length = 156 octets
                              ..pdrId  TLV
 56>  00  00000000  T
 57>  38  00111000  T           ..type = 56
 58>  00  00000000  L
 59>  02  00000010  L           ..length = 2 octets
 60>  00  00000000  V
 61>  01  00000001  V           ..value = 1
 62>  XX  ????????  MASK      ..<redacted> [62,212)

                            ..[1] CreatePDR  TLV
212>  00  00000000  T
213>  01  00000001  T         ..type = 1
214>  00  00000000  L
215>  9D  10011101  L         ..length = 157 octets
                              ..pdrId  TLV
216>  00  00000000  T
217>  38  00111000  T           ..type = 56
218>  00  00000000  L
219>  02  00000010  L           ..length = 2 octets
220>  00  00000000  V
221>  02  00000010  V           ..value = 2
222>  XX  ????????  MASK      ..<redacted> [222,373)
```

<a id="format-ngap"></a>

### 27.3 NGAP · initialUEMessage

Keep the supplied split at bit 3, procedureCode 15, criticality 1 and the NAS-PDU length at octet 17. Show a single IE in a synthetic list. Offsets 13–16 and the IE metadata there are illustrative replacements. The open value spans 46 octets, including the inner length. The 45 content octets occupy [18,63). Their extent is public here, the contents are not. There is no nested NAS result. OPEN to NAS_PDU identifies the octet-string type only. Do not assume a header from its first byte or add 144 twice to nested bit positions.

#### value_json

```json
{
  "name":"NGAP","kind":"CHOICE","arm":"initiatingMessage","children":[
    {"name":"initiatingMessage","kind":"SEQUENCE","children":[
      {"name":"procedureCode","kind":"INTEGER","value":"15"},
      {"name":"criticality","kind":"ENUM","value":"1","label":"ignore"},
      {"name":"value","kind":"OPEN","target":"initialUEMessage","children":[
        {"name":"initialUEMessage","kind":"SEQUENCE","children":[
          {"name":"protocolIEs","kind":"SEQUENCE OF","items":[
            {"name":"IE","kind":"SEQUENCE","children":[
              {"name":"id","kind":"INTEGER","value":"38"},
              {"name":"criticality","kind":"ENUM","value":"0","label":"reject"},
              {"name":"value","kind":"OPEN","target":"NAS_PDU","children":[
                {"name":"NAS_PDU","kind":"OCTETS","state":"redacted"}
              ]}
            ]}
          ]}
        ]}
      ]}
    ]}
  ]
}
```

#### value_tree

```text
NGAP CHOICE -> initiatingMessage
  initiatingMessage SEQUENCE
    procedureCode INTEGER = 15
    criticality ENUM = 1 "ignore"
    value OPEN -> initialUEMessage
      initialUEMessage SEQUENCE
        protocolIEs SEQUENCE OF
          [0] IE SEQUENCE
            id INTEGER = 38
            criticality ENUM = 0 "reject"
            value OPEN -> NAS_PDU
              NAS_PDU OCTETS = <redacted>
```

#### detail_json

```json
{
  "value":{
    "name":"NGAP","kind":"CHOICE","arm":"initiatingMessage","children":[
      {"name":"initiatingMessage","kind":"SEQUENCE","children":[
        {"name":"procedureCode","kind":"INTEGER","value":"15"},
        {"name":"criticality","kind":"ENUM","value":"1","label":"ignore"},
        {"name":"value","kind":"OPEN","target":"initialUEMessage","children":[
          {"name":"initialUEMessage","kind":"SEQUENCE","children":[
            {"name":"protocolIEs","kind":"SEQUENCE OF","items":[
              {"name":"IE","kind":"SEQUENCE","children":[
                {"name":"id","kind":"INTEGER","value":"38"},
                {"name":"criticality","kind":"ENUM","value":"0","label":"reject"},
                {"name":"value","kind":"OPEN","target":"NAS_PDU","children":[
                  {"name":"NAS_PDU","kind":"OCTETS","state":"redacted"}
                ]}
              ]}
            ]}
          ]}
        ]}
      ]}
    ]
  },
  "wire":[
    {"path":"$","ordinal":"0","form":"CHOICE","pieces":[
      {"role":"V","bits":[["0","3"]]},
      {"role":"PAD","bits":[["3","8"]]}]},
    {"path":"initiatingMessage.procedureCode","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["8","16"]]}]},
    {"path":"initiatingMessage.criticality","ordinal":"0","form":"V","pieces":[
      {"role":"V","bits":[["16","18"]]},
      {"role":"PAD","bits":[["18","24"]]}]},
    {"path":"initiatingMessage.value","form":"MASK","pieces":[{"role":"MASK","bits":[["24","104"]]}]},
    {"path":"initiatingMessage.value.initialUEMessage.protocolIEs[0].id","ordinal":"0","form":"V","pieces":[{"role":"V","bits":[["104","120"]]}]},
    {"path":"initiatingMessage.value.initialUEMessage.protocolIEs[0].criticality","ordinal":"0","form":"V","pieces":[
      {"role":"V","bits":[["120","122"]]},
      {"role":"PAD","bits":[["122","128"]]}]},
    {"path":"initiatingMessage.value.initialUEMessage.protocolIEs[0].value","ordinal":"0","form":"OPEN","pieces":[
      {"role":"L","bits":[["128","136"]],"observed":"46"},
      {"role":"V","bits":[["136","504"]],"summary":true}]},
    {"path":"initiatingMessage.value.initialUEMessage.protocolIEs[0].value.NAS_PDU","ordinal":"0","form":"LV","pieces":[
      {"role":"L","bits":[["136","144"]],"observed":"45"},
      {"role":"V","bits":[["144","504"]]}]}
  ],
  "events":[]
}
```

#### detail_tree

```text
NGAP CHOICE -> initiatingMessage  @0 CHOICE V[0,3) PAD[3,8)
  initiatingMessage SEQUENCE
    procedureCode INTEGER = 15  @0 V[8,16)
    criticality ENUM = 1 "ignore"  @0 V[16,18) PAD[18,24)
    value OPEN -> initialUEMessage
      initialUEMessage SEQUENCE
        protocolIEs SEQUENCE OF
          [0] IE SEQUENCE
            id INTEGER = 38  @0 V[104,120)
            criticality ENUM = 0 "reject"  @0 V[120,122) PAD[122,128)
            value OPEN -> NAS_PDU  @0 OPEN L=46[128,136) V+[136,504)
              NAS_PDU OCTETS = <redacted>  @0 LV L=45[136,144) V[144,504)
MASK initiatingMessage.value [24,104)
```

<a id="dump-ngap"></a>

#### dump

```text
NGAP  CHOICE
  0>  00  000-----  *     ..initiatingMessage  SEQUENCE
          ---00000  PAD
  1>  0F  00001111  V       ..procedureCode = 15
  2>  40  01------  V       ..criticality = 1 "ignore"
          --000000  PAD
                            ..value  OPEN
  3>  XX  ????????  MASK      ..<redacted> [3,13)
                              ..initialUEMessage  SEQUENCE
                                ..protocolIEs  SEQUENCE OF
                                  ..[0] IE  SEQUENCE
 13>  00  00000000  V
 14>  26  00100110  V               ..id = 38
 15>  00  00------  V               ..criticality = 0 "reject"
          --000000  PAD
                                    ..value  OPEN
 16>  2E  00101110  *                 ..length = 46 octets
                                      ..NAS_PDU  OCTETS
 17>  2D  00101101  *                   ..length = 45 octets
 18>  XX  ????????  V                   ..<redacted> [18,63)
```
