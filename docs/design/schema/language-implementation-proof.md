# Language, Rust implementation design, and formal assurance

**Status** · PROPOSED · Joint review pending.

## Review brief · 2026-12-29 · PROPOSED

**Question.** Can the next message expressed with supported constructs be added through Schema and instance evidence alone? A counterexample is a valid message that needs a name check in the engine, an external procedure flag, a guessed boundary or a new interpretation of an existing node. Record the smallest such input before proposing an extension.

**Assumptions.** One versioned source, one immutable plan per loaded Profile, bounded calls, independent sender and receiver contracts. NAS is the first instance. ASN.1 supplies terminology. The encoding profile determines bytes. A structural success says nothing about procedure state or the contents of an opaque value.

**Start with the [NAS worked case](../../validation/nas/nas-schema-mapping.md#nas-review).** Hide its suggested plan. Derive the expected value and end position directly from the wire layout. Derive target bytes independently from a second structured input. Then challenge the [composition matrix](../generic-codec/grammar-coverage.md), [Rust state](../generic-codec/rust-runtime.md), and [proof tasks](../../verification/formal/formal-verification.md) using the same ID. Record divergences in the [single ledger](../../verification/formal/traceability/TRACEABILITY.md#codec-review).

[RP-P1–P6 review](../../verification/formal/formal-verification.md#residual-proof) · Pick one site in the [rule ledger](../../validation/nas/nas-schema-mapping.md#residual-nas). Check [binding](compilation-design.md#ld-residual), [physical payload](../generic-codec/rust-runtime.md#residual-runtime) and fact availability before consumption separately. Passing a complete assignment does not authorize an early read.

[AV-P1–P6 review](../../verification/formal/formal-verification.md#availability-proof) · Trace a [target](../../validation/nas/condition-bindings-v8.csv) to its [producer](../../validation/nas/condition-operands-v8.csv). Check that [Load](compilation-design.md#ld-availability) justifies every demand path and that [runtime](../generic-codec/rust-runtime.md#availability-runtime) cannot read a stale instance after repetition, rollback or denied payment.

[PRS-P1–P6 review](../../verification/formal/formal-verification.md#presence-proof) · Compare the [231 bindings](../../validation/nas/nas-schema-mapping.md#presence-nas) with [directional admission](compilation-design.md#ld-presence) and [per-call evidence](../generic-codec/rust-runtime.md#presence-runtime). Check both differences even when totals match.

[JS-P1–P6](../../verification/formal/formal-verification.md#joint-proof) · Trace each [derived presence](language-design.md#joint-author) to [admission](compilation-design.md#ld-joint), [execution evidence](../generic-codec/rust-runtime.md#joint-runtime) and [path witnesses](../../validation/nas/nas-schema-mapping.md#joint-nas).

[EX-P1–P6](../../verification/formal/formal-verification.md#extent-proof) · Trace [region declarations](language-design.md#extent-author) through [admission](compilation-design.md#ld-extent), [bounded execution](../generic-codec/rust-runtime.md#extent-runtime) and [instance checks](../../validation/nas/nas-schema-mapping.md#extent-nas).

[RB-P1–P6](../../verification/formal/formal-verification.md#rebuild-proof) · [Defaults](language-design.md#rebuild-author) → [isolated expansion](compilation-design.md#ld-rebuild) → [logical events](../generic-codec/rust-runtime.md#rebuild-runtime) → [reconstruction evidence](../../validation/nas/nas-schema-mapping.md#rebuild-nas)

[SY-P1–P6](../../verification/formal/formal-verification.md#syntax-proof) · [Authoring](language-design.md#syntax-author) → [elaboration](compilation-design.md#ld-syntax) → [execution](../generic-codec/rust-runtime.md#syntax-runtime) → [field evidence](../../validation/nas/nas-schema-mapping.md#syntax-nas)

[ES-P1–P6](../../verification/formal/formal-verification.md#es-proof) · [Type program](language-design.md#es-author) → [Cardinality](type-system.md#es-types) → [Framing](encoding-rules.md#es-wire) → [Compilation](compilation-design.md#es-load) → [Semantics](semantic-contracts.md#es-contract) → [Execution](../generic-codec/rust-runtime.md#es-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#es-nas)

[PE-P1–P6](../../verification/formal/formal-verification.md#pe-proof) · [Single order](language-design.md#pe-author) → [Cardinality](type-system.md#pe-types) → [Framing](encoding-rules.md#pe-wire) → [Compilation](compilation-design.md#pe-load) → [Semantics](semantic-contracts.md#pe-contract) → [Execution](../generic-codec/rust-runtime.md#pe-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#pe-nas)

[UB-P1–P6](../../verification/formal/formal-verification.md#ub-proof) · [Unified rows](language-design.md#ub-author) → [Roles](type-system.md#ub-types) → [Framing](encoding-rules.md#ub-wire) → [Compilation](compilation-design.md#ub-load) → [Semantics](semantic-contracts.md#ub-contract) → [Execution](../generic-codec/rust-runtime.md#ub-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#ub-nas)

[OC-P1–P6](../../verification/formal/formal-verification.md#oc-proof) · [Member bindings](language-design.md#oc-author) → [Payload forms](type-system.md#oc-types) → [Framing](encoding-rules.md#oc-wire) → [Compilation](compilation-design.md#oc-load) → [Semantics](semantic-contracts.md#oc-contract) → [Execution](../generic-codec/rust-runtime.md#oc-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#oc-nas)

[OT-P1–P6](../../verification/formal/formal-verification.md#ot-proof) · [Object sets](language-design.md#ot-author) → [Open types](type-system.md#ot-types) → [Framing](encoding-rules.md#ot-wire) → [Compilation](compilation-design.md#ot-load) → [Semantics](semantic-contracts.md#ot-contract) → [Execution](../generic-codec/rust-runtime.md#ot-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#ot-nas)

[JR-P1–P6](../../verification/formal/formal-verification.md#jr-proof) · [Joint selection](language-design.md#jr-author) → [Evidence](type-system.md#jr-types) → [Framing](encoding-rules.md#jr-wire) → [Compilation](compilation-design.md#jr-load) → [Semantics](semantic-contracts.md#jr-contract) → [Execution](../generic-codec/rust-runtime.md#jr-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#jr-nas)

[CU-P1–P6](../../verification/formal/formal-verification.md#cu-proof) · [Selection](language-design.md#cu-author) → [Unit](type-system.md#cu-types) → [Framing](encoding-rules.md#cu-wire) → [Compilation](compilation-design.md#cu-load) → [Semantics](semantic-contracts.md#cu-contract) → [Execution](../generic-codec/rust-runtime.md#cu-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#cu-nas)

[LS-P1–P6](../../verification/formal/formal-verification.md#rp-proof) · [Lists](language-design.md#rp-author) → [Types](type-system.md#rp-types) → [Presence](encoding-rules.md#rp-wire) → [Path guards](compilation-design.md#rp-load) → [Semantics](semantic-contracts.md#rp-contract) → [Execution](../generic-codec/rust-runtime.md#rp-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#rp-nas)

[RG-P1–P6](../../verification/formal/formal-verification.md#rg-proof) · [G declarations](language-design.md#rg-author) → [Types](type-system.md#rg-types) → [Presence](encoding-rules.md#rg-wire) → [Catalogue](compilation-design.md#rg-load) → [Semantics](semantic-contracts.md#rg-contract) → [Execution](../generic-codec/rust-runtime.md#rg-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#rg-nas)

[BK-P1–P6](../../verification/formal/formal-verification.md#keys-proof) · [K declarations](language-design.md#keys-author) → [Types](type-system.md#keys-types) → [Order](encoding-rules.md#keys-wire) → [Catalogue](compilation-design.md#keys-load) → [Semantics](semantic-contracts.md#keys-contract) → [Execution](../generic-codec/rust-runtime.md#keys-runtime) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#keys-nas)

[FD-P1–P6](../../verification/formal/formal-verification.md#field-proof) · [W declarations](language-design.md#field-author) → [Types](type-system.md#field-types) → [Bounds](encoding-rules.md#field-wire) → [Expansion](compilation-design.md#field-load) → [Semantics](semantic-contracts.md#field-contract) → [Execution](../generic-codec/rust-runtime.md#field-runtime) → [Field evidence](../../validation/nas/nas-schema-mapping.md#field-nas)

[RL-P1–P6](../../verification/formal/formal-verification.md#rel-proof) · [Syntax](language-design.md#rel-author) → [Measures](encoding-rules.md#rel-encoding) → [Relations](semantic-contracts.md#rel-contract) → [Load](compilation-design.md#ld-rel) → [Runtime](../generic-codec/rust-runtime.md#rel-runtime) → [Evidence](../../validation/nas/nas-schema-mapping.md#rel-tests)

[SC-P1–P6](../../verification/formal/formal-verification.md#scalar-proof) · [Syntax](language-design.md#scalar-author) → [Types](type-system.md#scalar-types) → [Units](encoding-rules.md#scalar-encoding) → [Semantics](semantic-contracts.md#scalar-contract) → [Admission](compilation-design.md#ld-scalar) → [Execution](../generic-codec/rust-runtime.md#scalar-runtime) → [Evidence](../../validation/nas/nas-schema-mapping.md#scalar-tests)

[BT-P1–P6](../../verification/formal/formal-verification.md#bit-proof) · [Allocation](language-design.md#bit-author) → [Widths](type-system.md#bit-types) → [Masks](semantic-contracts.md#bit-contract) → [Load](compilation-design.md#ld-bit) → [Execution](../generic-codec/rust-runtime.md#bit-runtime) → [Evidence](../../validation/nas/nas-schema-mapping.md#bit-tests)

[PB-P1–P6](../../verification/formal/formal-verification.md#surface-proof) · [Authoring](language-design.md#surface-author) → [Normalization](semantic-contracts.md#surface-contract) → [Diagnostics](compilation-design.md#ld-surface) → [Execution](../generic-codec/rust-runtime.md#surface-runtime) → [Generated classes and navigation](../../validation/nas/nas-schema-mapping.md#surface-nas)

[IH-P1–P6](../../verification/formal/formal-verification.md#inherit-proof) · [Defaults](language-design.md#inherit-author) → [Load](compilation-design.md#ld-inherit) → [shared execution](../generic-codec/rust-runtime.md#inherit-runtime) → [compiled evidence](../../validation/nas/nas-schema-mapping.md#inherit-pb)

[DC-P1–P6 review](../../verification/formal/formal-verification.md#cycles-proof) · Trace [condition occurrences](../../validation/nas/dependency-reads-v8.csv) to [call paths](../../validation/nas/dependency-paths-v8.csv). Check independent evidence per component at [Load](compilation-design.md#ld-cycles). Verify first errors and charging at [execution](../generic-codec/rust-runtime.md#cycles-runtime). Review domain changes against Profile clauses separately.

### Seven decisions for review

| ID | Question | Proposed decision | Reopen if… |
|---|---|---|---|
| RV-01 | What determines a scalar or string? | Keep logical width, code mapping, storage and order distinct. | A non-byte-aligned value loses bits, or an unknown enum silently becomes zero. |
| RV-02 | Which state survives failure? | Commit a bounded child once. Keep charges and diagnostics on failure. | A failed child changes a parent nibble, advances the cursor or refunds work. |
| RV-03 | What controls presence? | Separate wire evidence, typed presence and applicability metadata. | A decision depends on missing caller state or a prior repetition. |
| RV-04 | Where should consistency run? | Add directional exit checks to SEQUENCE. Keep consumption decisions earlier. | A purported assertion selects layout or requires facts unavailable at exit. |
| RV-05 | Is a repeated field sufficient? | Keep physical order and derive effective fields. | A duplicate overwrites the first value, a marker is consumed twice or progress stops. |
| RV-06 | Which facts select the value? | Bind one typed tuple and decision per occurrence. Assign one consumer per span. Check the inverse on send. | Losing format or direction, inconsistent width or a second advance. |
| RV-07 | Where does protocol adaptation stop? | Bind profile rules at Load. Prove [ordered composition](semantic-contracts.md#six-layout) without C7. Use C1 bytes for raw bytes and C10 for contracted external interpretation. | A disputed placement, unsupported path or external value is silently treated as verified. |

**NAS-R01 · PROPOSED · re-review pending.** Follow RV-02/03/05/07 through [authoring §6.1](encoding-rules.md), [LD-R](compilation-design.md#ld-r), [semantics §4.7.1](semantic-contracts.md#receive-policy), [Rust §10.2.1](../generic-codec/rust-runtime.md#rx-frame), [proof tasks §12.2](../../verification/formal/formal-verification.md#rx-proof) and [NAS oracles](../../validation/nas/nas-schema-mapping.md#rx-cases). Challenge a malformed first occurrence followed by a valid duplicate. Inspect the effective field, physical span and charged work separately.

**RV-06 · NAS-R02/R03.** Trace the same CaseId across [declaration](encoding-rules.md#selector-authoring), [semantics](semantic-contracts.md#choice-key), [Load](compilation-design.md#ld-s), [Rust frame](../generic-codec/rust-runtime.md#selector-frame), [proof plan](../../verification/formal/formal-verification.md#selector-proof) and [NAS cases](../../validation/nas/nas-schema-mapping.md#selector-cases). Width and value selection must agree before the first dependent read.

**NAS-R04 · RV-03/05/07.** Connect [COUNT cases](encoding-rules.md#count-authoring) to [intervals and endpoints](semantic-contracts.md#count-domain), [LD-C](compilation-design.md#ld-c), [Rust frames](../generic-codec/rust-runtime.md#count-frame), [proof obligations](../../verification/formal/formal-verification.md#count-proof) and [NAS evidence](../../validation/nas/nas-schema-mapping.md#qos-cases). The selected list and its suffix have different owners.

**NAS-R05 · RV-03/04/05.** [Declare value sets](language-design.md#declarative-constraints) → [list union or projected size](encoding-rules.md#match-authoring) → [internal bounded matches](semantic-contracts.md#match-count) → [LD-M](compilation-design.md#ld-m) → [Rust](../generic-codec/rust-runtime.md#match-frame) → [FM-P1–P8](../../verification/formal/formal-verification.md#match-proof) → [NAS evidence](../../validation/nas/nas-schema-mapping.md#flow-cases). Reuse C2/C4/C6. Keep the external state obligation separate.

**NAS-R06 · RV-07 · PROPOSED.** [Scope](language-design.md#support-authoring) → [required closure](semantic-contracts.md#support-domain) → [LD-U](compilation-design.md#ld-u) → [Rust dispatch](../generic-codec/rust-runtime.md#support-plan) → [proof obligations](../../verification/formal/formal-verification.md#support-proof) → [branch cases](../../validation/nas/incomplete-rule-impact-audit.md#support-cases). Review Load rejection and execution exclusions separately.

**NAS-R07 · RV-01/02/05/07 · PROPOSED.** [Encode role](language-design.md#value-authoring) → [presence evidence](type-system.md#value-presence) → [derivation](encoding-rules.md#derived-input) → [observation relation](semantic-contracts.md#value-bridge) → [LD-V](compilation-design.md#ld-v) → [Rust adapter](../generic-codec/rust-runtime.md#value-adapter) → [proof plan](../../verification/formal/formal-verification.md#value-proof) → [NAS cases](../../validation/nas/nas-schema-mapping.md#value-cases). Compare absent, explicit zero and matching values at each boundary.

**NAS-R08 · RV-02/05/07 · PROPOSED.** [First fault](semantic-contracts.md#fault-contract) → [charge](semantic-contracts.md#charge-contract) → [input completeness](semantic-contracts.md#execution-adequacy) → [Rust unwind](../generic-codec/rust-runtime.md#failure-state) → [proof plan](../../verification/formal/formal-verification.md#failure-proof) → [AR-X](../../validation/nas/nas-schema-mapping.md#fault-cases). Compare the same input at adjacent budgets and the same budget at different extents.

### Review outcome and remaining evidence

**Author assessment · CHANGES REQUIRED before acceptance.** The contracts now make the following disagreements testable. GDR numbers refer to the previous [review](../generic-codec/reviews/generic-design-review-2026-12-28.md).

| Priority | Evidence owner | Decision needed for closure |
|---|---|---|
| Blocking · GDR-001/002/007/008/009/011/012 | [Semantics](semantic-contracts.md) §§2–7 and Rust §10 | Recheck nonzero entry, exact end, masks, bounded DAG execution, meter and rollback under simultaneous faults. Reject a trace that reaches outside its region. |
| Blocking · GDR-003/004/005/006 | [NAS evidence](../../validation/nas/README.md) | Disposition of C2/C6 extensions, the ten Placement cases, QoS tails, [all branch decisions](../../validation/nas/nas-schema-mapping.md#placement-matrix), TV conflicts, conditional and delegated paths. Require path-specific scope or exclusion. |
| Blocking · GDR-010 | [Source contract](../generic-codec/schema-contract.md) and [NEWNAS](../../validation/newnas/README.md) | Demonstrate extension preservation or explicit rejection on actual descriptor inputs. Compare a required unknown option with its stripped form. An identical accepted plan is a failure. |
| High · #8/#9 | [PFCP](../../validation/pfcp/README.md) and [package boundary](../repository/repository-architecture.md) | Confirm independent mapping assumptions, Python value fidelity, diagnostic limits and error parity across platforms. |

Record a decision per ID with revision, direction, example, earliest differing observation, contract owner and recheck. For rejection, include the smallest counterexample and affected callers. Only a separate independent review can decide overall acceptance. The [architecture gate](../generic-codec/architecture.md) still applies.

## 1. Core decision

Schema Language, mathematical semantics, Rust implementation design and formal verification are four concurrent views of one contract.

- Language design defines what authors can express and what declarations mean.
- Mathematical semantics gives that meaning a precise, implementation-independent definition.
- Rust design determines how to represent, compile, execute, reject, bound, and expose those meanings.
- Formal verification identifies claims, assumptions, proof obligations, and whether Rust refines the independent semantics.
- Tests and protocol validation provide executable witnesses and conformance evidence; they do not replace specifications or proofs.

A Rust design decision that exposes an unstated semantic choice feeds back into Language and semantic contracts. Formalization that exposes ambiguity feeds back into both Language and Rust design. Neither implementation convenience nor a proof assistant's current model becomes the specification by accident.

## 2. End-to-end correspondence

Schema Language → DescriptorSet / SourceContract → Load → CoreSyntax IR → immutable ProfilePlan → Rust Runtime.

In parallel:
- Schema Language → independent denotational semantics → EncSpec / DecSpec / Reject / Resource.
- IR and ProfilePlan → independent plan semantics.
- Independent semantics + plan semantics → proof obligations.
- Rust Runtime → observable execution traces and results.
- Proof obligations + Rust observations → refinement evidence.
- NAS standards → NAS Profile and independent NAS semantic mapping → instance conformance vectors.

These arrows are traceability obligations, not claims that every component is implemented or verified. Source, mathematical relations, and Rust observations remain independent artifacts.

## 3. Language-to-Rust mapping

| Language concept | Descriptor/source representation | Load / plan responsibility | Rust design responsibility | Formal obligation |
|---|---|---|---|---|
| Core type | Protobuf field/message/enum + typed option | Resolve type, presence and constraints | Typed value adapter and executor | Domain and value mapping |
| INTEGER / ENUMERATED | Width, representation, explicit wire mapping | Check ranges, uniqueness, representability | Checked conversion; no implicit enum cast | Domain preservation and injectivity where required |
| BIT STRING | Bytes + logical SIZE/length | Resolve bit count, order and padding | Bit-slice/value adapter | Logical-bit correspondence and padding |
| OCTET STRING | Bytes + SIZE/LENGTH/BOUNDARY | Resolve extent and parent bound | Bounded byte region | Exact extent and no parent escape |
| SEQUENCE | Message declaration and ordered fields | Compile ordered nodes and dependencies | Sequence executor | Order and frame composition |
| SEQUENCE OF | Repeated field + COUNT/SIZE/termination | Resolve termination and progress | Bounded repeat executor | Count, termination and progress |
| CHOICE | oneof + selector/CASE | Check selector availability and unique branch | Selector reader and branch executor | Unique selection and single consumption |
| CONDITION | Typed references and applicability metadata | Resolve dependencies; reject unresolved wire dependencies | Per-call fact evaluation | Availability and unknown-value behavior |
| LENGTH / BOUNDARY | Length source, unit, coverage and region | Compile parent/child regions and consistency checks | Checked cursor/region | Exact coverage and non-crossing |
| NAS framing / M-C-O / IE dispatch | NAS Profile options and registry metadata | Compile profile-specific framing/dispatch | Profile adapter; no NAS branches in generic core | NAS source-to-schema correspondence |

This is a crosswalk, not a claim that every candidate option or Rust module is implemented. Refine each row into stable requirement IDs and evidence.

**Review rule.** Apply the [Language principle](language-design.md#asn1-principle) before changing an existing row. Bind the same feature ID to the abstract value set, the [admission decision](compilation-design.md#constraint-admission), Rust observation and counterexample.

| ID | Independent comparison | Rejected shortcut |
| --- | --- | --- |
| RV-01 | [Named numbers, intervals and bit lengths](type-system.md#asn1-values) against checked conversion | Close the domain at the last named value or trim logical zeros. |
| RV-02 | Declared size unit against the encoded extent and parent end | Use a SIZE constraint as permission to consume a prefix. |
| RV-03/04 | [Allowed flag and address pairs](encoding-rules.md#presence-subtype) against the read guard, exit result and cursor | Derive equivalence from necessity or turn an unknown flag into false. |
| RV-05/06 | Size and active alternative against ordered occurrences and consumed spans | Use an item count as an octet count or a field number as a selector. |
| RV-07 | Compare both option versions with one declared source meaning | Accept a lossy translation on the strength of a matching name. |

**Finite design checks.** For RV-01, enumerate all 8 three-bit operation codes. The interval and exclusion agree on the normal domain. Both derived change domains equal 3–6. For the three-bit adapter, 8 of 256 octets have zero low padding. For RV-03, combine an absent, false or true flag with an absent address or lengths 0, 15, 16 and 17. The union and the known-flag guard with SIZE agree on all 15 cases. Only 2 pass. These checks compare predicates. They do not exercise a compiler or decoder.

**RV-06/07 · Shared selection relation.** [Object set](language-design.md#object-sets) → [wire binding](encoding-rules.md#relation-binding) → [C4 relation](semantic-contracts.md#row-semantics) → [LD-TABLE](compilation-design.md#ld-table) → [Rust indexes](../generic-codec/rust-runtime.md#row-index) → [REL-P1–P6](../../verification/formal/formal-verification.md#relation-proof) → [NAS cases](../../validation/nas/nas-schema-mapping.md#relation-cases). Check the forward and reverse directions separately.

**Registry migration · PROPOSED.** Preserve RuleId and binding path from [source projection](language-design.md#registry-derivation) through Descriptor and IR. At [Load](compilation-design.md#ld-registry), distinguish a complete-value predicate from an executable guard. The immutable Plan defines row selection, ordered actions and residual checks. Actual choices, presence and budget belong to each call. Trace [audit records](../../validation/nas/nas-schema-mapping.md#registry-asn1) to [RA-P1–P6](../../verification/formal/formal-verification.md#registry-proof).

**Generated layouts · PROPOSED.** Under [LD-LC](compilation-design.md#ld-layout-recovery) carry the source path, action identity and derivation witness into IR. Lower an admitted schedule through existing sequence, region and repeat nodes. Keep the selected count, iteration index and exclusive end per invocation. Compare explicit and generated plans under [LC-P5](../../verification/formal/formal-verification.md#layout-count-proof) including the failing action.

**Child scope · PROPOSED.** Under [LD-CS](compilation-design.md#ld-child-scope), bind the child plan, guard, prefix owner, return policy, delegate and continuation at each use site. Share immutable definitions only. A call frame holds the instance path, bound, staged result and budget reference. Restore the parent at the committed position. Trace [CS-P1–P5](../../verification/formal/formal-verification.md#child-scope-proof) through successful and failed exits.

**Joint extent · PROPOSED.** At [LD-LB](compilation-design.md#ld-extent) preserve a typed link from the source to each region, count and repeat node. The immutable plan holds the units, roles, selector tables and continuation. Keep wire observations, logical count, physical remainder, current limits and staged writes per call. Use checked conversions before sizing, entering a region or advancing the cursor. Relate both successful and failed transitions to [LB-P1–P5](../../verification/formal/formal-verification.md#extent-proof).

## 4. Four linked artifacts per feature

For every language feature or constructor, maintain:

1. **Language contract:** author-visible syntax, legal combinations, defaults, versioning and diagnostics.
2. **Mathematical contract:** abstract domain, source denotation, independent Encode/Decode relations, rejection, resources, progress and composition.
3. **Rust design contract:** descriptor extraction, normalized IR/Plan node, Rust types/modules/functions, ownership, state transitions, errors and limits.
4. **Evidence contract:** theorem/lemma IDs and assumptions, positive/negative vectors, tests, protocol clauses and CI evidence.

These do not have to be completed in rigid serial order. A feature can begin as a Language proposal and Rust design sketch. It becomes supported only when semantic decisions and static/dynamic responsibilities are explicit and evidence is recorded.

## 5. Shared lifecycle and ownership

| Stage | Input → output | Static/dynamic | Primary owner |
|---|---|---|---|
| Authoring | .proto + typed options | Static source | Language |
| Descriptor ingestion | DescriptorSet → loss-preserving source model | Static | descriptor / source contract |
| Load | Source → CoreSyntax IR → immutable ProfilePlan | Static | load / compiler |
| Decode | Bounded wire → structured value + consumed extent | Per-call dynamic | wire / layout / rules / value |
| Encode | Structured value → wire bytes | Per-call dynamic | value / layout / rules / wire |
| Protocol conformance | Standards + Profile + vectors → evidence | Static and executable | NAS/PFCP validation |
| Refinement assurance | Semantics + Plan + Rust observations → evidence | Cross-cutting | formal model / traceability |

The generic runtime must not depend on NAS message names. NAS Profile maps protocol-specific rules to generic Language constructs. Load resolves static references and compiles immutable plans. Decode/Encode own per-call cursor, facts, values, budgets and temporary output. Caller-supplied protocol context must not repair missing source semantics.

## 6. Rust design generates formal obligations

Rust design is a source of proof obligations: every representation and operation makes claims that can fail.

| Rust design decision | Required mathematical claim | Counterexample to exclude |
|---|---|---|
| BitPos / checked cursor | Cursor stays within current Region | Read beyond child end |
| Half-open Region | Child is contained in parent | Child end exceeds parent end |
| Presence enum | Absent differs from Present(default) | false collapsed into absent |
| Immutable ProfilePlan | Plan does not mutate during calls | One call mutates shared plan |
| Per-call CallState | Concurrent calls are isolated | Facts/cursor leak between calls |
| Checked arithmetic | Overflow cannot change accepted extent | Length multiplication wraps |
| Transactional writer | Failed Encode exposes no successful partial output | Partial bytes returned after late error |
| Repeat executor | Each iteration progresses or finite count decreases | Zero-width unbounded loop |
| Selector ownership | Selector bits consumed exactly once | Lookahead and branch double-consume |
| Error categories | Invalid/unsupported inputs reject at specified stage | Load ambiguity deferred to runtime |

For each claim define preconditions, postconditions, invariants, failure behavior and composition. Rust memory-safety arguments (borrowing, aliasing, initialization, panic and allocation) are additional obligations; they do not replace wire-semantic correctness.

## 7. Formal assurance proceeds concurrently and incrementally

Formalization starts alongside semantic and Rust design, not after all design work is finished.

- **Feature model:** define domains and relations for a new type/option/constructor; expose ambiguity and counterexamples early.
- **Load/compiler model:** state when DescriptorSet metadata is preserved, normalized, rejected or compiled into a plan.
- **Execution model:** define independent EncSpec and DecSpec, exact consumption, errors, budgets and composition.
- **Rust refinement model:** relate each implemented slice's Rust state transitions and outputs to the independent model. Incremental refinement is possible; it does not imply the whole Codec is proved.
- **Protocol conformance:** show NAS source clauses and message fields map to supported constructs and satisfy their assumptions. A new message using existing constructs needs instance-conformance evidence, not a new generic-engine proof.

The assurance chain is Source meaning → Load/Plan preservation → abstract execution correctness → Rust refinement → NAS instance conformance. Each arrow is a distinct obligation. Round-trip tests alone do not establish the chain.

## 8. Incremental feature workflow

1. State the protocol/language requirement and assign a stable ID.
2. Define the author-visible Schema declaration and legal/illegal examples.
3. Define independent mathematical semantics, Encode and Decode separately.
4. Design Descriptor → IR → Plan mapping.
5. Design Rust representation, module boundary, ownership and state transitions.
6. Derive proof obligations from semantics and Rust design; add counterexamples.
7. Add positive/negative tests and protocol vectors that distinguish plausible incorrect implementations.
8. Review all artifacts together; update the shared traceability ledger with exact paths, theorem IDs, Rust symbols, test IDs and commits.
9. Mark status as proposed, designed, implemented or verified. Never collapse these states.

This is iterative. Any step may expose a defect and return the feature for revision. Do not silently fill design gaps in code.

## 9. Stable traceability and change control

Use one stable requirement/feature ID across protocol clause/version, Schema option/field path, design section, mathematical definition, constructor, Descriptor-to-IR-to-Plan lowering, Rust module/type/function, theorem/assumptions, tests/vectors, CI run and commit.

Use the existing Formal Traceability Ledger as the shared index; do not create competing ledgers. A semantic change requires impact review across linked artifacts. A Rust-only refactor must show unchanged observations. A new constructor or changed semantics creates new proof obligations. A new message using existing constructs creates profile-conformance obligations.

## 10. Authorization boundary

This document authorizes coordinated design work and formal-obligation discovery, not production code implementation, semantic freeze, merge, release or proof-completion claims. Rust implementation design may proceed now in parallel with Language and mathematical design. Production implementation remains subject to the repository's existing engineering gate and explicit Owner authorization. Lean is a means to discharge selected obligations, not a prerequisite for discussing or designing them.

## 11. Evidence required before closure

1. Reconcile the eight-type Language candidate with historical CoreSyntax and current Descriptor fixtures.
2. Map each option to a loss-preserving source model, normalized IR node and immutable ProfilePlan node.
3. Review Rust Runtime types/modules against the mapping; identify missing or over-generalized abstractions.
4. Derive feature-level formal definitions and counterexamples from those mappings.
5. Recheck primitives, bounds, presence, Sequence, Repeat and Choice with NAS framing and delegated payloads throughout.
6. Update the shared traceability ledger before claiming any feature complete.

<a id="v1-review"></a>
### Freeze preparation · author review only

Use the [V1 decision rule](language-design.md#language-v1-convergence) and [one ledger](../../verification/formal/traceability/TRACEABILITY.md#v1-claims). This review brings [#28](https://github.com/odango-chan/jiesheng-codec/pull/28), [#32](https://github.com/odango-chan/jiesheng-codec/pull/32) and [#33](https://github.com/odango-chan/jiesheng-codec/pull/33) together with pinned [#27](https://github.com/odango-chan/jiesheng-codec/pull/27) and NAS audit evidence. The latter two inform counterexamples only. No source branch, Schema or evidence status is replaced.

| Class and owner | Finding and disposition | Evidence needed |
|---|---|---|
| Expressibility · Language · A1 | Ordered C7 replacement requires unique ownership. No general coverage claim for arbitrary seeks. | A required case outside the ordered domain needs a justified exclusion or a counterexample to every proposed encoding. |
| Generic semantics and compilation · #6 · A1/A3 | High. Distinguish end from delta and required from selected delegates. The review corrects the plan wording. Full with a missing feasible interface is blocked. | Recheck RV-02, SU-P1–6 and both directions with multiple callers. No opportunistic downgrade to Restricted. |
| Profile · #7 · A2 | High. Resolve the Relay LV/Type 6 conflict by an approved versioned binding. SOR preflight isolation does not admit a missing shape contract or fix positive criterion selection. | Independent directional witnesses and supported domain for both. Preserve zero, truncation and positive controls. The eight active-empty questions in U1 need per-use dispositions where in scope. |
| Profile · #7 · A2 | PFPI parsing with more than one legal partition cannot be settled by priority invented in the engine. | Require an independent discriminator or explicit exclusion with earlier decision. Check a following sibling. |
| Authoring · non-blocking | Defer removing the remaining SIZE, use roles and numeric limits when the explicit contract is sound. | A proposed rewrite needs A3 preservation only if adopted. An incorrect limit is still an A2 issue. |

**Phase boundary.** Keep #6 open for cross-review. #7 requires independent NAS and NEWNAS options and trace evidence. #8 needs independent PFCP evidence. #9 owns complete runtime closure. [#10](https://github.com/odango-chan/jiesheng-codec/issues/10) requires completion of phases 1–5 and an independent reviewer. [#31](https://github.com/odango-chan/jiesheng-codec/issues/31) tracks A4 bindings. Neither this preparation nor CI gives an independent verdict, Owner acceptance or implementation permission.
