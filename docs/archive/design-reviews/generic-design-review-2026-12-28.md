# Generic Codec Engineering Design Review — 2026-12-28

**Status:** CHANGES REQUIRED — not frozen  
**Record type:** Historical review snapshot. Finding descriptions preserve the review-time state; current normative meanings are owned by [semantic-contracts.md](../../engineering/language/semantic-contracts.md), and later owner revisions supersede earlier descriptive wording.  
**Review target:** architecture, Schema contract, CoreSyntax/semantic contracts, Rust Runtime design, and first Wire/Primitive/Sequence slice  
**Acceptance objective:** assess whether the complete protocol-neutral design is internally consistent, maps to the existing NAS Schema with minimal changes, and is sufficiently precise to guide later Rust implementation. This review does not authorize implementation. Lean completion is not a gate.

## 1. Executive conclusion

The direction is sound enough to continue:
- protocol-neutral engine, NAS first and PFCP second;
- Protobuf DescriptorSet plus typed wire options as the source representation;
- Load compiles an immutable normalized ProfilePlan;
- Encode and Decode have independent protocol contracts;
- Go is reference/differential evidence, not the authority;
- Rust uses immutable ProfilePlans and per-call state;
- new messages using existing constructs should not require new engine logic or a bespoke proof.

However, the generic design is **not yet closed**. The current documents name the right concepts, but several constructor interactions and source-to-ProfilePlan details are not precise enough for an independent Rust engineer to implement without guessing. The first Wire/Primitive slice is much more concrete, but even that slice is not yet fully reconciled with the generic Primitive/Sequence definitions, and its expanded POC tests have not been verified by exact-head CI.

This review is an engineering design review, not a Lean-readiness review. It does not require theorem-prover encodings, a universal Rust verifier, or a TCB decision. However, the complete generic design must be accepted as a whole before any Rust implementation begins.

## 2. What is sufficiently established

| Area | Current assessment | Boundary |
|---|---|---|
| Overall lifecycle | Directionally sound | Exact Load input/output and public API still need closure |
| Protocol neutrality | Sound design principle | Must be enforced by actual Schema/profile mapping and module dependencies |
| Independent Encode/Decode | Correctly separated conceptually | Concrete per-constructor semantics and source oracle remain incomplete |
| Typed identity/presence/scope | Necessary concepts identified | Resolution, duplicate keys, and availability rules need worked examples |
| Wire bit coordinate | NAS Go source confirms one-based octet + LSB-numbered bit coordinate mapped to zero-based MSB-first absolute bit position | Rust adapter must validate source descriptor fields and preserve provenance |
| Fixed-width bit access | First slice is detailed enough to implement after API reconciliation | Numeric width 1..64 is only this POC profile, not the generic engine ceiling |
| Go reference boundary | Correct | Differential equality is not protocol correctness |
| NAS then PFCP | Correct sequence | NAS support inventory and PFCP independent inventory remain to be completed |

## 3. Findings requiring design changes

### GDR-001 — Primitive addressing conflicts with Sequence cursor semantics

**Severity:** BLOCKER for freezing CoreSyntax.

PrimitiveSpec currently includes a coordinate frame and start offset, while Sequence says each child starts at the previous child's returned cursor. The Wire slice also exposes explicit-position read_bits/write_bits while describing Sequence as cursor-driven. These are two different addressing models.

If a Sequence child carries an absolute start offset, it can ignore the predecessor cursor and create holes/overlaps. If it always uses the cursor, the PrimitiveSpec start offset is redundant or misleading.

**Recommended resolution:**
- A Primitive executed directly in Sequence is cursor-relative and consumes exactly its declared width/length.
- A positioned Primitive is represented as Placement containing a Primitive child and a typed coordinate frame/offset.
- The low-level wire helper may accept an explicit absolute BitPos, but only the layout interpreter decides whether that position comes from the Sequence cursor or Placement.
- Remove the independent start offset from the ordinary sequential PrimitiveSpec, or introduce an explicit AddressMode with mutually exclusive Sequential and Positioned variants and define its legality.

**Acceptance example:** two sequential 3-bit and 5-bit primitives begin at parent cursor 0 and end at 8; the same fields placed at offsets 0 and 8 do not become a Sequence merely because their offsets happen to be adjacent.

### GDR-002 — BoundedRegion does not fully define the parent cursor after the child

**Severity:** BLOCKER for variable-length implementation.

The document derives a child region from a prefix and defines Exact / AllowTrailingOpaque / ExplicitRemainder, but it does not state one unambiguous parent-cursor result for each policy. It also does not fully distinguish:
- prefix bits consumed by the parent;
- child region start/end;
- child actual consumed end;
- retained or explicitly decoded remainder;
- parent cursor after the entire BoundedRegion.

**Recommended resolution:**
- Define prefixEnd, childStart, childEnd, childConsumedEnd, and containerEnd as distinct positions.
- Exact: success only when childConsumedEnd = childEnd; parent returns containerEnd.
- AllowTrailingOpaque: child consumes its defined part; remainder [childConsumedEnd, childEnd) is returned as retained opaque data; parent returns containerEnd.
- ExplicitRemainder: the declared remainder child consumes exactly the remainder; parent returns containerEnd.
- If partial consumption is not permitted by a policy, reject rather than silently advancing the parent cursor.
- Encode must derive/validate the prefix from the exact child plus remainder representation; it must not trust a caller-supplied inconsistent length.

**Required examples:** prefix includes/excludes itself; zero length; maximum length; multiplication overflow; parent truncation; child under-consumption; child over-consumption; remainder retention and re-encode.

### GDR-003 — Choice selector acquisition and ownership are incomplete

**Severity:** HIGH.

Choice says the selector may be pre-read, but does not completely define whether selector bits are:
- part of the parent Sequence before Choice;
- owned by Choice and consumed once;
- physically elsewhere and obtained through Placement;
- shared with a branch field.

Without this, a selector can be read twice, counted twice in cursor consumption, or overwritten by the selected branch.

**Recommended resolution:** give SelectorSpec an explicit SelectorSource:
1. AtCursor(width) — Choice consumes selector first, then branch starts at selector end;
2. AvailableFact(FactId) — selector was already decoded/derived and Choice consumes no selector bits;
3. Positioned(PlacementRef) — selector is read at a declared positioned region and ownership is reconciled with the branch.

Exactly one mode is active. Define whether the selector is included in the selected branch region. Unknown selector, duplicate mapping, and branch-boundary mismatch must have explicit outcomes.

### GDR-004 — Presence says whether a child exists but does not fully define how Decode knows

**Severity:** HIGH.

RecvPresent(C,B,Env,scope) is a decision relation, but the contract needs to identify the source of the fact that determines presence. “No returns Absent and consumes zero bits” is only implementable if the fact is already available from a prior field, header, bounded count, or explicit invocation context.

**Recommended resolution:** every receive-side condition dependency must be classified as:
- earlier decoded field;
- bounded pre-read field with explicit non-overlap/ownership;
- enclosing boundary/count/terminator fact;
- explicit call context;
- deferred validation fact that is resolved before commit.

A dependency that has no source or is not yet available is Unknown and Load rejects it unless one of the bounded strategies is specified. Protobuf optionality alone never supplies wire presence.

### GDR-005 — Repeat termination is not precise for malformed remainders and terminators

**Severity:** HIGH.

The termination basis is named, but the end behavior is incomplete:
- RegionExhaustion does not say what happens when remaining bits are nonzero but shorter than the minimum next element;
- ExplicitTerminator does not say whether the terminator is consumed by Repeat or its parent;
- fixed/context count does not define trailing bytes after the declared number of elements;
- maximum-count and resource exhaustion precedence need one per-iteration rule.

**Recommended resolution:** each RepeatSpec declares elementMinimumConsumption, terminatorOwnership, and tailPolicy. RegionExhaustion succeeds only at exact end, unless an explicit remainder policy applies. A nonempty short remainder is truncation/malformed input, not silent loop termination. FixedCount/ContextCount returns the cursor after exactly n elements and delegates any remainder to the enclosing BoundedRegion/Sequence tail policy.

### GDR-006 — Placement's conditional ownership and gap policy remain open

**Severity:** BLOCKER for Placement support.

The model requires pairwise non-overlap for simultaneously active segments, but it does not define how simultaneous activity is established when conditions depend on runtime facts. It also does not define whether a gap is reserved, preserved, opaque, or forbidden for each direction.

**Recommended resolution:**
- Each segment has an activation predicate over already available typed facts.
- Load proves pairwise disjointness when predicates are simultaneously satisfiable, or proves mutual exclusion from the declared condition logic. If it cannot decide, reject the ambiguous ProfilePlan rather than assume exclusivity.
- Define separate Encode and Decode gap policies.
- Encode root coverage must classify every bit inside the encoded extent as field-owned, fixed reserved constant, explicitly preserved from a supplied base wire, or opaque-preserved.
- A permitted remainder outside the message extent is a framing rule, not an owner of an output bit.
- CopyFromBaseWire is legal only when the public Encode contract explicitly accepts a base wire image and specifies identity/compatibility. The current illustrative Encode API has no such parameter, so this policy is not yet implementable there.

### GDR-007 — WriteMap's single-owner type conflicts with shared ownership exception

**Severity:** HIGH.

The model defines WriteMap : BitPos → (Bit × OwnerId) but permits an already-owned bit when multiple owners prove compatible shared-bit behavior. A single OwnerId cannot record that condition without a separate canonical owner or owner set.

**Recommended resolution:** either:
- store BitPos → (Bit, NonEmptySet<OwnerId>) and define when the set may grow; or
- define a canonical physical-bit owner plus explicit alias/observer references that do not count as writers.

The second approach is usually safer: exactly one writer owns each output bit; other fields may observe/derive from it under a separately declared shared-discriminator contract.

### GDR-008 — Resource dimensions mix limits, extents, cumulative usage, and peak usage

**Severity:** HIGH.

q_in is described as input octets “available/consumed”; those are different quantities. q_out is “produced” but also a limit. q_alloc is allocated bytes without distinguishing cumulative allocation from peak live memory. q_desc is descriptor bytes inspected, which is a Load budget rather than a per-call Decode/Encode budget.

**Recommended resolution:** separate:
- configured Limits;
- actual cumulative Usage;
- peak HighWater;
- input/output extents supplied by the caller.

At minimum, define descriptor_bytes_scanned, input_octets_consumed, output_octets_written, max_nesting_depth, repeat_instances, evaluation_steps, cumulative_allocated_bytes, and peak_live_bytes. State which are charged during Load, Decode, Encode, and Delegate. Composition uses sum for cumulative values and max/parent-plus-child for peak depth/memory as appropriate.

Do not freeze numerical cost coefficients now. Freeze units, accounting semantics, and where charges occur first.

### GDR-009 — ProfilePlan is called a finite tree/graph but the induction and cycle rules assume a tree

**Severity:** HIGH.

The normalized ProfilePlan is described as a finite tree/graph, while the generic theorem proposes structural induction over D and Nested allows recursive nesting. Structural induction over an arbitrary cyclic graph is not justified by finiteness alone.

**Recommended resolution:** choose one:
- normalized ProfilePlan is a finite acyclic DAG, and recursive message references are expanded only under a bounded finite expansion policy; or
- ProfilePlan contains explicit recursive-reference nodes, with a well-founded execution measure and a proof/validation rule for every cycle.

Do not leave arbitrary cycles representable in the in-memory ProfilePlan.

### GDR-010 — SourceContract cannot classify unknown options unless the parser preserves them

**Severity:** BLOCKER for Load fidelity.

The contract requires unknown wire-affecting options to fail closed, but that requires the DescriptorSet parser to preserve unknown option fields/raw extension data and provenance. A high-level reflection API may expose registered extensions but may discard or fail to expose unknown custom options depending on how the descriptor was decoded.

The current POC test proves retrieval of one registered extension only. It does not prove unknown-option retention.

**Required work:** pin the DescriptorSet parser/library behavior; construct a descriptor containing an unknown extension; verify raw option bytes and field provenance survive parsing; define whether unknown options are rejected conservatively or classified by a versioned option registry. If unknown data is dropped before Load sees it, T0/source fidelity is impossible for that input.

### GDR-011 — Root output coverage includes a non-owner category and an unavailable input

**Severity:** HIGH.

PermittedRemainder is listed as a way to classify every output bit, but a remainder outside the encoded message extent is not an output bit. CopyFromBaseWire is listed even though the illustrative encode(plan, value, context, limits) API has no base-wire argument.

**Required correction:** define the message output extent independently from the enclosing stream/frame extent. Only bits inside the message output extent require ownership/fill/preserve classification. A trailing remainder belongs to the parent framing contract. Keep base-wire preservation out of the initial profile unless the API explicitly accepts and validates a compatible base image.

### GDR-012 — Generic Primitive and the first Rust slice do not yet agree on value/position modes

**Severity:** HIGH.

The Wire slice supports unsigned u64 fields at explicit BitPos and states that Sequence is contiguous. The generic Primitive includes signedness, length expressions, enum/range constraints, coordinate frame and start offset. It is not yet clear which fields are runtime parameters and which are compile-time normalized values, nor how a sequential Primitive obtains its position.

**Required correction:** define a normalized PrimitivePlan with:
- value codec/type;
- fixed or expression-derived width;
- explicit bit/byte order;
- addressing mode supplied by parent (SequenceCursor or PlacementRegion);
- static range/enum constraints;
- direction-specific presence wrapper;
- provenance.

The first POC supports only unsigned 1..=64-bit values. That is a local profile subset, not the generic value-model ceiling.

## 4. Cross-document contradictions corrected in this review

The following documentation gates were inconsistent with the user's engineering-first objective:
- Schema Contract required a corresponding Lean representation before freeze.
- Rust Runtime required independent Lean semantics/theorem obligations before implementing a path.
- Formal Verification Agent said to finish theorem inventory before adding Rust.
- Formal Verification overview described Lean as the immediate proof gate.

They have been corrected. The mandatory current path is now:

    protocol clause / source Schema option
      → engineering design contract / normalized CoreSyntax
      → Rust type, module and execution behavior
      → executable positive / negative / boundary / composition tests
      → exact-head CI and traceability

Lean/T0–T8 remains optional future assurance. The existing Lean evidence inventory is retained as background and is not discarded.

## 5. Actual status by constructor

The earlier column wording about whether a local slice “can start Rust” is superseded by the repository-wide gate in AGENTS.md. The status below is design maturity only; **no row authorizes implementation**.

| Construct | Design status | Implementation authorized? | Remaining gate |
|---|---|---|---|
| Wire bit coordinates | Concrete NAS mapping found in Go source | No — whole-design gate | Exact-head CI and source-coordinate tests |
| Primitive unsigned fixed width | Mostly specified | Yes, local subset | Resolve cursor-vs-position API; value model |
| Sequence | Partially specified | No — whole-design gate | Tail policy, cursor commit and composition examples |
| BoundedRegion / Length | Not closed | No | GDR-002 plus prefix/child/remainder examples |
| Choice / Dispatch | Not closed | No | GDR-003 and selector consumption/ownership |
| Presence / Condition | Not closed | No | GDR-004 and dependency availability |
| Repeat / Count | Not closed | No | GDR-005 and malformed remainder semantics |
| Placement | Not closed | No | GDR-006/007 and actual NAS examples |
| Nested / Scope | Partial | Only after bounded region/scope rules | Recursive ProfilePlan and identity resolution |
| OpaqueBytes | Partial | Small bounded byte slice later | retention and byte-alignment contract |
| Delegate | Not closed | No | trust, error and budget interface |
| Load / Descriptor bridge | Not closed | Parser spike only | GDR-010 and real DescriptorSet mapping |

## 6. Required next work, in dependency order

1. Reconcile Primitive/Sequence/Placement addressing (GDR-001, GDR-012). This is the first blocking semantic conflict.
2. Complete a minimal Sequence executor contract: initial cursor, child input/output, absent child, child failure, tail policy, parent cursor, Encode write ownership.
3. Design BoundedRegion fully (GDR-002), then implement it as the next Rust vertical slice.
4. Specify selector and condition fact acquisition (GDR-003/004) before Choice/Presence implementation.
5. Specify Repeat's exact termination and remainder behavior (GDR-005).
6. Use real NAS DescriptorSet artifacts to define Placement and Load mappings (GDR-006/010); do not invent option names or infer from Go branches.
7. Close resource accounting units and ProfilePlan recursion representation (GDR-008/009).
8. Reconcile all documents and add executable examples before declaring CoreSyntax stable.

## 7. Acceptance standard

The generic design may be called engineering-ready for the declared scope only when:
- every supported constructor has a unique, implementable addressing and cursor model;
- all region boundaries and parent cursor results are deterministic;
- conditions/selectors have explicit fact sources and availability rules;
- Repeat terminates and classifies all malformed remainder cases;
- Placement ownership and gaps are deterministic in both directions;
- unknown source options cannot disappear before Load;
- resource limits and usage have explicit units and accounting modes;
- ProfilePlans cannot contain unbounded/unchecked cycles;
- the actual Rust types/APIs and tests implement the same contract;
- NAS conformance evidence is independent of Go output.

A fixed-width POC passing does not close the generic design. A new NAS message using already-closed constructors should require Schema conformance and vectors, not engine redesign or a per-message theorem.

**Current decision: CHANGES REQUIRED. Architecture direction RETAINED AS A WORKING BASELINE (not Owner-accepted); CoreSyntax and complete generic semantics NOT FROZEN.**


## 8. Follow-up disposition after semantic-contract amendment

The following recommendations have now been incorporated into semantic-contracts.md. They are **specified in the proposal, not independently accepted or runtime-verified**:

| Finding | Follow-up | Remaining evidence |
|---|---|---|
| GDR-001 / GDR-012 | Primitive no longer owns an address; parent supplies Sequence cursor or Placement region | Worked mixed Sequence/Placement ProfilePlan and API review |
| GDR-002 | BoundedRegion now distinguishes prefixEnd, childStart/End, childConsumedEnd and containerEnd; parent returns containerEnd under declared policies | Worked fixtures for each TailPolicy and Encode prefix derivation |
| GDR-003 | SelectorSource now has AtCursor, AvailableFact, and Positioned modes | Concrete selector/branch example, selector ownership and cursor tests |
| GDR-004 | Receive-side dependencies must identify a fact source and exact pre-read/deferred effects | Actual NAS condition examples mapped to source fields/context |
| GDR-005 | Repeat now declares minimum element consumption, terminator ownership, and tail policy | Worked fixed-count, region-exhaustion, short-remainder, and terminator examples |
| GDR-007 | WriteMap now has one physical PrimaryWriterId; logical aliases observe/derive rather than writing the same bit | Shared discriminator/alias example and Encode ownership tests |
| GDR-008 | Limits, cumulative Usage, peak HighWater, and input/output extents are separated | Per-stage charge table and concrete budget examples |
| GDR-009 | Version 1 ProfilePlan is a finite acyclic DAG; arbitrary cycles are rejected | Load validation rule and decision on recursive descriptor schemas |
| GDR-010 | SourceContract now requires raw unknown-option bytes and provenance | Parser/library spike proving unknown extension retention |
| GDR-011 | Output extent is distinguished from framing remainder; base-wire preservation is excluded unless API accepts a compatible base image | Final public Encode API and root coverage test |

The document-level Lean-gate contradiction is also corrected. This does not close the semantic findings by itself: each still requires the evidence in the final column, and GDR-006 Placement remains an open blocker.

## 9. Current engineering decision

- **Architecture direction:** retained as a working baseline; this is not Owner acceptance of the complete design.
- **Wire coordinate convention:** independently checked against NAS Go wire.go comments and conversion formula.
- **Wire/Primitive/Sequence slice:** logically close to implementation-ready, pending a concrete parent-addressing API reconciliation, Sequence worked examples, and exact-head CI for the POC.
- **BoundedRegion:** specification amended, not yet worked through against actual NAS length-prefix layouts.
- **Choice/Presence/Repeat:** semantics tightened, but not yet validated against real NAS descriptors and conditions.
- **Placement and Load:** remain the main generic design blockers because they depend on real Schema option inventory, branch activation, unknown-option retention, and complete ownership/boundary policies.

Do not report the generic design as complete or the Rust POC as CI-passing until these gates are met.


### 9.1 Exact CI evidence clarification

The latest visible POC workflow run is [52228903081](https://github.com/odango-chan/jiesheng-codec/actions/runs/52228903081), whose workflow head was 9eb54af1395c8f3f14950ab18a6c7656a62ce8a3. It completed SUCCESS and ran the earlier four-test Rust suite. The bounded Region/value-range correction in src/lib.rs is commit 9d1aceb1db25adfb5f3258831d6369e67e92a357 and has no check runs; the current PR head is newer still. Therefore the visible SUCCESS does not validate the 10-test source currently in the branch.


### 9.2 Sequence contract made concrete

Added Section 18 to wire-primitives-design.md with:
- exact parent-supplied cursor rule;
- 3-bit + 5-bit worked decode/encode transitions over 0xB2;
- absent Presence child consuming zero bits;
- child-failure behavior and parent commit boundary;
- ExactEnd / ReturnRemainder / ExplicitRemainder terminal policies;
- illustrative Rust DecodeOutcome/SequencePlan interfaces;
- SEQ-001..SEQ-010 acceptance cases.

The generic CoreSyntax grammar and semantic rule are synchronized: Sequence now carries an explicit SequenceTailPolicy. This is still a design contract; no Sequence executor has been implemented.


## 10. Existing NAS Schema baseline and change minimization

The review baseline must now explicitly include the existing full NAS Schema in ca-schemas, commit 73b5a7cba27c92217933cec87d414cf408812888 (Schema 2.4.0, registry v8, 833 rules, 58 messages, 177 structurally complete IE definitions, DescriptorSet SHA-256 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca).

The design task is not to redesign or recreate NAS Schema. It is to map the existing descriptor and every wire-affecting option/rule to generic CoreSyntax. First test whether the current source can be represented directly or through deterministic, lossless Load normalization. Only then classify a genuine generic construct gap, a delegated/unsupported rule, or a verified Schema defect.

The current Schema's structural verification result (PASS=10017, FAIL=0, SKIP=73, PARTIAL=0) must not be reported as NAS Codec runtime correctness. The package records three INCOMPLETE rules, 258 external-context conditions as SEMANTIC_ONLY, no full NAS Decode/Encode runtime, and rights_status=review-required. These limitations must remain explicit in the mapping and conformance evidence.

Schema changes are out of scope by default. Any proposed change must identify a normative protocol requirement and the exact affected metadata. It must explain why existing constructs and lossless normalization cannot represent that requirement. Prefer the smallest additive, backward-compatible change. Keep any justified change in ca-schemas under a separate review and explicit authorization.

## 11. Updated overall design gate

The earlier review text about a bounded Rust slice proceeding after its local contract is closed is superseded. The current project gate is whole-design acceptance. No Rust implementation starts until the full constructor inventory, composition rules, Schema mapping, independent semantics, Rust-facing contracts, NAS/PFCP analysis, bilingual documentation, and independent overall review are complete and accepted by the Owner.



## 12. Focused review of the end-to-end derivation — 2026-12-28

An independent review of derivation-and-instantiation found and revised seven classes of issue. These edits close documentation-model conflicts only. They do not establish protocol coverage, semantic sufficiency, or implementation evidence.

| Finding | Documentation disposition | Remaining validation |
|---|---|---|
| DRI-001: Grammar, IR, and Plan were conflated | Separate CoreSyntax Grammar, CoreSyntax IR, and ProfilePlan; semantic contract defines D as ProfilePlan | Build real NAS/NEWNAS SourceContract-to-IR/ProfilePlan witnesses and reconcile denotation |
| DRI-002: Load output stage was ambiguous | IR is the lowering output; ProfilePlan is the final Load output; Load remains the only public entry point | Real DescriptorSet parsing/lowering/instantiation evidence, including failures |
| DRI-003: Requirement extraction lacked a reviewable method | Added pinned standards, atomic requirements, send/receive separation, conflict adjudication, and independent review steps | Produce a NAS Requirement Ledger with clause citations and independent sampling review |
| DRI-004: Schema Language lacked its own contract | Schema Contract now covers Options, Registry, Profile, versioning, unknown extensions, and static validation boundaries | Validate both real NAS and NEWNAS description contracts item by item |
| DRI-005: Source defect and handling were incorrectly mutually exclusive | Replaced with orthogonal Source Correctness and Handling dimensions | Migrate the NAS item-level mapping ledger and check legacy classifications |
| DRI-006: ProfilePlan granularity was unclear | V1 uses ProfilePlan + MessageEntry + shared subplans + CallState | Demonstrate real multi-message shared structures and concurrent call-state isolation |
| DRI-007: NEWNAS instance cross-validation was absent | NEWNAS is an independent Schema-contract/lowering check; PFCP remains the cross-protocol validation | Complete isolated NEWNAS Descriptor/Registry loading and item-level mapping |

Bidirectional completeness checks were also added. They cover not only Requirement→Schema→IR→ProfilePlan, but also orphan source items, orphan IR nodes, uncovered requirements, and unsupported derivations.

**Disposition:** DRI-001 through DRI-007 are specified at the documentation level and await technical validation. The overall design remains CHANGES REQUIRED, not accepted, and not frozen. C1–C11 sufficiency, complete NAS/NEWNAS mapping, PFCP reuse, unknown-option fidelity, and constructor composition remain open. This review does not authorize Rust implementation.
