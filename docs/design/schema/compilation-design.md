# Compilation and loading design

This document organizes how Schema declarations become executable descriptions: parsing, static checks, Descriptor construction, Load, and error ownership. This is a migration draft, not a frozen implementation contract.


## 8. Placement replacement design and audit boundary

Declare ordered fields, masks and bounds directly. Legacy layouts are offline evidence only.

| Legacy responsibility | Candidate expression |
|---|---|
| Fixed field position | Sequence and explicit width |
| Trailer after variable block | Sequence, Length, Boundary |
| Operation-selected block | Choice, Selector |
| Conditional trailer | Wire Condition and Presence Requirement |
| Shared octet | Contiguous bit fields and unique consumption |

The previous audit recorded 10 Placement rules, 24 segments and 27 target fields. Inventory does not establish complete replacement. Map each legacy layout to its candidate layout and retain unresolved QoS trailers and the [scope of the Extended LADN decision](../../validation/nas/nas-schema-mapping.md#placement-scope).

**Compilation order for new declarations**

```mermaid
flowchart LR
 A[New declaration] --> B[Explicit wire sequence]
 B --> C[Bounded variable block]
 C --> D[Conditional trailer]
 D --> E[Exact local end]
 classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class B,C,D,E wire
```

### 8.1 Replacement acceptance contract

Check both directions against independent protocol evidence, including first fault, accounting and publication.

<a id="ld-placement"></a>
#### LD-PT · Admission by use site · PROPOSED

1. Resolve fields in [declared order](language-design.md#placement-binding). Bind each start to the returned cursor and retain source identities.
2. Check a finite relation in both directions. For Decode require a unique action per reachable prefix key, including explicit unsupported outcomes. For Encode require a unique canonical row per admitted value shape. Validate composite keys explicitly. Reject a selector that needs the undecoded suffix to establish its own start.
3. Apply [LD-LB](#ld-extent) and prove [group coverage](semantic-contracts.md#placement-invariant). Bind the skip owner, reason, budget and continuation separately. If an optional field could equally be excess, reject the ambiguity. A spare mask never authorizes extra octets.
4. Admit the ordered schedule into ProfilePlan only for supported paths under LD-U. Preserve the first error, observable spans and charges. Distinguish a corrected source relation from equivalence to a defective one. See the [audit](../../validation/nas/nas-schema-mapping.md#placement-audit).

<a id="placement-domain"></a>
**Scope of LD-PT.** Key each decision by profile version, enclosing path, message direction, operation and selected branch. Bind direction from a trusted carrier independently of Encode or Decode. Generate a local offset only with a unique coordinate source. Record any profile interpretation of conflicting evidence and reject unresolved alternatives. A corrected predicate requires a versioned binding and a negative witness against the old relation.

Eliminating an inactive suffix only removes its reads and writes. Check [residual uniqueness](semantic-contracts.md#residual-split) before admitting the remaining owner. Prove the property across the declared input domain or restrict that domain explicitly under LD-U. A sample with an exact fit cannot restrict the domain. Fail Load for an unsupported required path. On supported paths reject contradictory context, truncation and invalid shapes without switching plans or publishing partial output.

<a id="placement-retirement"></a>
**C7 retired from the candidate.** Apply the [composition test](semantic-contracts.md#six-layout) per reachable path. In the [matrix](../../validation/nas/nas-schema-mapping.md#placement-matrix), ORDER and BIND require child contracts, LIMIT requires a restricted domain or projection, REVIEW and EXCLUDE do not supply normal paths. Reject unsupported source versions. For a recognized version reject a required legacy positioning instruction as UnsupportedRequiredConstruct. No importer, rewrite, fallback or legacy budget mode.

### 8.2 Review entry

Seven topics now have candidate design descriptions, but option declarations, compilable examples, the full expressiveness audit and whole-design consistency review remain incomplete. Do not freeze syntax or start production implementation. See the [NAS mapping ledger](../../validation/nas/nas-schema-mapping.md) and [Issue #25](https://github.com/odango-chan/jiesheng-codec/issues/25).

**Part II: Descriptor, Load and acceptance contracts**

## 9. Source inputs

The initial source format is:
- Protobuf FileDescriptorSet for structured message/value definitions;
- versioned typed custom options for wire-specific metadata;
- protocol registry/descriptor metadata required to identify messages and rules;
- protocol, encoding rule and contract version identified by the source. Load derives the supported profile without a separate caller argument.

Protobuf field numbers are not protocol bit offsets or IE identifiers unless a protocol contract explicitly says so. Protobuf serialization is not NAS/PFCP wire encoding.

The frontend must preserve field identity/path, scalar/message/enum type, numeric constraints, explicit presence, optionality, repeated cardinality, oneof membership, meaningful declaration/layout order, custom options, and provenance (source file, message, field, rule ID, contract version, protocol clause).

If the descriptor API cannot expose a required custom option without loss, Load fails or the frontend is extended. It must not silently ignore the option.

<a id="constraint-admission"></a>

**RV-01–RV-07 · Declarative constraint admission · PROPOSED**

Follow the [vocabulary audit](language-design.md#asn1-audit). The following checks apply before plan publication. They consume no message bits.

1. Resolve option version, owner, base type and applicability. Type-check each member and resolve references before merging restrictions. Reject unsupported forms in the required closure under LD-U. Preserve the original rule and source location.
2. Intersect a use-site restriction with its base domain. Keep units and signedness. Reject an empty required domain, incompatible operands, missing endpoints or a wire width that cannot represent required send values. Never narrow the raw receive space before reserved-value handling.
3. Check component order, uniqueness and presence eligibility. Reject `ABSENT` on a mandatory root field or two required alternatives of one `CHOICE`. Preserve the distinction between full and partial specifications. Keep independent evidence for the [three omission cases](type-system.md#asn1-values).
4. A value relation can drive a read only if an available prefix uniquely determines the next action and its extent is independently bounded. Check both truth values in the [flag example](encoding-rules.md#presence-subtype). Otherwise retain an exit check and require a separate layout decision. Reject a circular read.
5. Bound expression size and evaluation work. Preserve rule order, diagnostics, charges and rollback across normalization. For nested projections apply LD-M. A standard name alone supplies no executor.

### 9.1 RV-07 · Admission and evidence

Use the [source contract](../generic-codec/schema-contract.md) §§10–19 and [Load semantics](semantic-contracts.md) §2. Record the following decisions at each use site.

| Input | IR | ProfilePlan or rejection |
|---|---|---|
| Versioned option bytes, extension number, declaring type and field path | Preserve typed payload, raw identity and provenance. Classify before dropping anything. | **LD-X** Reject unclassified required metadata. If reflection erases extensions, retain a lossless wire view or reject the frontend. |
| Width, order, length unit, mapped field and selector | Resolve typed expressions, bounded origins, masks and consumer identity. | **LD-B** Bind checked slots. Reject ambiguous keys, cyclic span dependencies and unresolved ownership. |
| Directional rules and references | Separate metadata, layout guards and checks at exit. Bind the repeat index lexically. | **LD-F** Reject a later unavailable guard. Schedule a pure assertion only after all reads are available. |
| Entry references and shared definitions | Compute the required closure per use site and operation under [LD-U](#ld-u). | **LD-D** Reject recursion or an unsupported required descendant. Share code only with equivalent bindings. |

A diagnostic path classification cannot narrow the loaded source implicitly. If a required path is incomplete, reject the requested profile. A smaller profile needs an explicit versioned scope and proof that excluded paths cannot be selected as supported. Never drop an optional branch to obtain a successful Load.

For example, a [restricted C9 binding](../../validation/nas/incomplete-rule-impact-audit.md#support-cases) could yield this manifest fragment. The two rows concern handled entries only. Bind absence, frame errors, other fields and Encode independently. The notation illustrates the projection. It does not modify v8.

```text
scope = Restricted, root = 0xC9, direction = UL, operation = Decode
site = non_3gpp_delay_budget.delay_budgets[i], decision = flags.bit1
rule = R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT
0 -> continue(prefix, QFIPI, bounded QFIs)
1 -> Unsupported(C-NON-3GPP-DELAY-BUDGET-PF-LIST-BOUNDARY)
```

**LD-P.** For a known extension compare original bytes, typed interpretation, IR origin and bound node under the same descriptor identity. Repeat after reordering independent declarations and after changing an order-sensitive field. Require observation equivalence only for the former. No parser result is asserted here.

<a id="ld-r"></a>

### 9.2 LD-R · NAS-R01 · Receive binding (proposed)

1. Resolve the [§6.1 declarations](encoding-rules.md) from the versioned source contract and Profile at each use site. Index by receiver role, entry, parent occurrence scope, slot and rule identity. Keep direction, clause, edition and source provenance. Require a unique binding or identical outcomes across possible roles. No free caller context.
2. Lower to C6 with a typed event table, C4 scoped keys, C3 bounds and projected effective facts. Bind C2 checks to a named observation. Specialize the table and cost limits in ProfilePlan. Share only equivalent bindings. Keep counters and diagnostics per invocation.
3. Reject a missing required policy, overlapping active keys, ambiguous alias ownership, nonpositive N, N exceeding result capacity, ambiguous priorities, unsafe future dependencies or unbounded probes. Check every Skip has an independent positive span. FinishTail requires RegionExhaustion and a validated enclosing end. Reject any rule that catches resource or engine failures.
4. Require finite physical limits independently of N. Preserve the selected policy in the observation signature. Removing a required binding must fail Load. Changing only Strict to First(1) must distinguish two complete occurrences without changing Encode.

<a id="ld-s"></a>

### 9.3 LD-S · NAS-R02/R03 · Selector admission (proposed)

1. Preserve component order, type, width, format, source location, projection, case predicates, priority and miss policy in Descriptor. Resolve references to scoped facts. Specialize static components at each reachable use site. Reject an unbound direction, illegal shift, ambiguous instance or a cycle through the prefix or body.
2. In IR intersect presence, width, branch and action tables on their common typed domain. Preserve defaults and absence of L separately. Check disjointness or declared priority, coverage including misses, and the inverse send map. A width default supplies no branch. A fixed width conflicting with a dynamic rule needs explicit versioned precedence or corrected source. Do not guess precedence.
3. Prove one consuming edge for each shared span on each successful path, including skip. Check writer masks for full coverage and disjointness per active case. A Boolean sharing flag alone supplies neither a mask nor an owner. Reject a second consumer, a hole or a colliding writer.
4. Publish one immutable decision table per equivalent binding in ProfilePlan. Keep CaseId and source provenance through specialization. Compare the source and specialized decisions on every reachable partition. Block publication for the claimed scope if any required row lacks a typed branch or an authorized disposition. Report the source paths and a witness key.

See [§4.5](semantic-contracts.md#choice-key) and [receiver binding](#ld-r).

<a id="ld-table"></a>

#### 9.3.1 LD-TABLE · Finite object set admission · PROPOSED

Input is a [versioned relation](language-design.md#object-sets) and its use sites. Output is a resolved row set per binding for [local or entry C4](semantic-contracts.md#row-semantics). Apply LD-S and LD-U together.

1. Resolve class, object set, key arity, order, units, field types and target kind. Resolve a member within its bound union and an entry within its registry. Check references against the same class and set. Reject dangling, cross-alternative, conflicting or circular bindings. Preserve revision, source locations and stable CaseId through specialization.
2. Join independently declared predicates on the complete typed key within one owner. Check every reachable partition for one effective target, framing and disposition. A column default can fill only that column. A width default cannot supply a body. An unavailable direction may be eliminated only by proving equal decisions and observations for all possible bindings.
3. Prove each read is dominated by its evidence. Resolve the envelope before the family layout and the local row before its dependent L. Reject reliance on a later body to find that body's boundary. Preserve every required branch. A known missing branch requires LD-U scope treatment and cannot fall through to unknown.
4. Construct a forward index and a reverse multimap. Verify send coverage with explicit key evidence or justified aliases. Bound partitions, storage and lookup work. Exceeding the analysis limit blocks admission. Never silently drop rows. Publish both views atomically with the manifest, or report the binding, conflicting rows and a witness key when available.

<a id="ld-registry"></a>

#### 9.3.2 Registry migration checks · PROPOSED

Use the [source projection](language-design.md#registry-derivation) as a comparison candidate. Load still admits one versioned authority. The audit CSV is review evidence only. Never read it as an option, an allowlist or a dispatch table.

1. Match every old binding to its proposed value declaration and remaining executor effects, including nested and reverse references. Check scope, explicit presence, operand availability and operation. Missing or nonunique mappings block the replacement.
2. Compare constraints as relations on completed values. A cycle of mutually required presence may permit an exit check while providing no read order. A computed length used as a guard needs separate Encode and Decode dependency orders. Reject circular layout scheduling.
3. Apply LD-S and LD-TABLE to selected alternatives. Check the empty selection, uncovered keys, explicit fallback and reverse ambiguity. Preserve LD-U exclusions. Require independent evidence of order, region end, exact charges, failure path and publication before retiring a binding.

<a id="ld-layout-recovery"></a>
#### 9.3.3 LD-LC · Eligibility for generated schedules · PROPOSED

For each operation and reachable instance, compare [generated actions](encoding-rules.md#layout-recovery) with independently resolved source obligations. Validate the count relation even outside an explicit layout. Before inferring a default, exclude alternative sources and constants using complete case coverage. A field name, nearest integer or matching range cannot establish the link.

- Keep the source schedule when an inference premise is missing and an admissible explicit contract exists. A contradiction blocks migration. Apply LD-U if a reachable requirement remains unsupported. Never switch authority during a call.
- Check child dependencies to a fixed point. A self-reference cannot certify itself. Keep explicit children outside the closure. Check delegates, selectors, budget, region ends and error order separately. Use [LC-P1–P5](../../verification/formal/formal-verification.md#layout-count-proof) before retiring a redundant source.

<a id="ld-child-scope"></a>
#### 9.3.4 LD-CS · Child scope before expansion · PROPOSED

1. Resolve by Profile revision, operation, carrier, parent instance pattern, field and alternative. Check explicit use-site and type contracts for agreement. Permit a type-owned nested binding in its scope. Require a value-only binding at an IE import. Reject conflicting authorities. Never promote a list-specific binding by global type lookup.
2. Check all coincident guards for the same target, instance and direction. Prove the [return position](semantic-contracts.md#child-return) for each active alternative. Retain every nested delegate. Reject recursive cycles without a decreasing measure and enforce the depth budget independently.
3. Prove that the chosen region cannot consume a later active sibling. If two requirements claim the same remainder, block migration until the binding resolves the overlap. For missing capability apply LD-U. An excluded operation requires a reviewed cut before any dependent work, in both directions. Preserve the original explicit plan wherever admission requires it.

<a id="ld-extent"></a>
#### 9.3.5 LD-LB · Joint extent admission · PROPOSED

For each [binding](language-design.md#extent-binding), check both operations at the concrete carrier. Retain evidence for every omitted author parameter. Apply LD-C to direct counts and [the mapped relation](semantic-contracts.md#extent-invariant) to non-identity codes.

1. Resolve prefix ownership, width, unit, origin, target, guard, row and suffix. Track length bits separately from the measured start. Reject disagreement between independent declarations. Distinguish a dynamic width from a fixed fallback.
2. Prove Decode can locate each controlling fact in order. Prove Encode can select the shape and inverse before writing. Preserve ignored and reserved cases by direction. Reject a self-dependent measurement, an ambiguous inverse or a required row with no supported outcome.
3. Check the list stop and the item end independently. A carrier length is only an upper bound when a suffix remains. Require a progress witness and one exit per admissible case. Retain LD-U exclusions and the applicable error precedence. Never weaken an explicit count to exhaustion on failure.
4. Compare the [generated schedules](encoding-rules.md#extent-rules) to source and protocol obligations independently. Record the first conflicting row, field path and span. Block migration on unresolved discrepancies. A CSV entry cannot waive a check.

<a id="ld-c"></a>

### 9.4 LD-C · Case-specific COUNT admission · PROPOSED

1. Preserve source version, field numbers, instance path, count width, bounds, selector, list identity, termination and suffix owner. Distinguish a missing bound from explicit zero. A shared wrapper receives a separate binding per use site.
2. Join each reachable row with [§4.7.2](semantic-contracts.md#count-domain). Reject widened case bounds, an empty effective interval, a constant outside it, incompatible list or SIZE, unknown scope, or a count derived from the undecoded list itself on receive. Distinguish the wire count fact from the outgoing SIZE derivation.
3. Bind C4 selection to C6 DerivedCount under C3. A no-list case checks zero and bypasses C6. Bind the returned cursor to the C2 continuation. Reject a container-end loop before a sibling unless it has an independently certified end or a reviewed count-based replacement. Verify a unique suffix shape for every admitted remainder. Reject dependencies that need the suffix to find the list end and the list end to find the suffix.
4. Compare the original and proposed rows by key, count, presence and cursor effects. An uncovered required predicate or conflicting historical rule blocks the corresponding fidelity claim. Record a witness. Never synthesize a case minimum from a message name. See [NAS-R04](../../validation/nas/nas-schema-mapping.md#qos-cases).

<a id="ld-m"></a>

### 9.5 LD-M · Scoped match admission · PROPOSED

1. Preserve RuleId, source revision, owner, message role, send/receive applicability, projection, field path, guarded typed predicate, threshold and violation mapping. Resolve the role at each use site. Do not derive it from a shared value type or a caller flag.
2. Resolve each repeated step to a bounded C6 edge. Check C4 membership before reading its payload. Reject ambiguous owners, upward or cross-call paths, unguarded optional values, incomplete duplicate policies, overflow and a cap that loses a required distinction. Reject use of a summary to locate or size its own input.
3. Resolve [typed constraints](language-design.md#declarative-constraints) before generating an internal [CountWhere](semantic-contracts.md#match-count) at C2 exit over C6. Preserve the list-level union of exclusions. Derive 1 for each absence test and checked m + 1 for an inclusive upper bound m on the projected size. For m = 15 derive 16. Require an admitted projection definition and compatible item subtype for `CONSTRAINED BY`. Reject unbound definitions, unsupported reachable patterns and unrepresentable thresholds under LD-U. Do not interpret comments or accept author-supplied caps. Bind reset, Keep, merge and discard. Check visit, frame and path costs. Preserve rule order.
4. A source without the constraint cannot claim faithful coverage through an implementation convention. Keep [NAS-R05](../../validation/nas/nas-schema-mapping.md#flow-cases) as a versioned source proposal. Reject a claim of complete external-state validation by a message-only plan.

<a id="v1-closure"></a>
### Admission counterexample for LD-U · proposed

Apply [the dependency rule](semantic-contracts.md#v1-active) before inlining or interning. In each operation let a root have one local arm and one arm requiring an unavailable interface. Full fails Load. In a separate Restricted revision, bind an explicit cut to the second arm with a total supported selector before any unavailable action. Keep the local success witness. A late selector, an unknown required wire option, or another uncut path to the same missing interface still fails Load. Verify the published manifest against every root and operation. A Decode-only cut cannot authorize an Encode measurement. Never cache the result of a caller-specific guard on a shared type.

For a counted list inside a checked region, reserve the minimum mandatory suffix and validate the complete physical count. Prove the stop and the sibling start independently. Two feasible decompositions with different observations require disambiguating evidence or rejection of that binding. A preferred parse order alone is insufficient.

<a id="ld-u"></a>

### 9.6 LD-U · NAS-R06 · Atomic scope admission · PROPOSED

1. Resolve exactly one source identity, binding revision and compatible capability version. Default to `Full` over declared entries. Validate global integrity first. Reject unclassified wire options, stale case references, changed parents or conflicting outcomes. Record all differences from the parent, including missing roots and operations.
2. Build the [required closure](semantic-contracts.md#support-domain) before specialization. For each static elimination retain a checked impossibility argument. For each dynamic cut require an explicit `Restricted` row with a total deterministic predicate on reachable validated prefixes. Check disjointness and exhaustiveness after priority resolution. Require a supported positive witness per retained entry and operation. Reject an empty scope, holes and unresolved overlaps.
3. Check Decode reads and Encode selectors separately. The decision must dominate every path to the missing operation, including lookahead, measurement, allocation and shared calls. A selector behind an unknown width, or a continuation that needs the excluded end, fails admission. A mandatory protocol response cannot silently become a capability error. Charge all checks within finite limits.
4. Require every remaining obligation. On failure report the source site, operation, unsatisfied dependency and witness when available. Publish no subset. To remove an inseparable entry, submit a different reviewed source revision and recheck all shared dependencies. Never retry by dropping a root, a direction, an optional field or an adapter.
5. On success publish one immutable plan and its queryable manifest together. Bind source digest, parent, scope and capability versions. Each row records entry, path, traffic direction, operation, case, disposition, decision point, rule, reason and evidence. Preserve this projection across IR and plan specialization. Invalidate cached plans when any binding changes. See [runtime](../generic-codec/rust-runtime.md#support-plan) and [witnesses](../../validation/nas/incomplete-rule-impact-audit.md#support-cases).

<a id="ld-v"></a>

### 9.7 LD-V · NAS-R07 · Value adapter admission · PROPOSED

1. Join the descriptor identity, containing type, field number, use site, direction and operation to a versioned adapter binding. Record [role](language-design.md#value-authoring), effective presence support, case or wrapper, units, rule, observation requirements and source location. Distinguish real choices from synthetic optional fields. Preserve these distinctions in IR, cache identity and the plan manifest.
2. For any two allowed input histories with identical adapter observations require the same permitted outcomes, including acceptance, errors and bytes. On Decode require every promised distinction to survive export. Reject a lossy binding with a witness pair. A generated accessor and reflection on the same implicit field have the same limitation. A default-value test, an unknown-field scan or reserialization cannot recover prior intent.
3. Resolve each length or count owner and its measured path. Require an independent activation predicate and an acyclic Encode schedule. Reject a lost case, contradictory source ownership or an assertion that determines its own measure. Validate presence over the entire adapter chain. Reject an implicit intermediate that erases explicit zero.
4. Apply [LD-U](#ld-u) to the requested scope. Failure to support `Checked` rejects that request. Never silently convert to `OutputOnly`. A separately declared adapter may expose a narrower input surface under a distinct identity. Send and receive capability checks remain independent. See [NAS witnesses](../../validation/nas/nas-schema-mapping.md#value-cases).

<a id="ld-basis"></a>
### 9.8 LD-B · Structural admission · PROPOSED

Apply [§4.6.1](semantic-contracts.md#basis) after LD-F, LD-S and LD-V. Include the operation, selector evaluation order, result binding, frame owner and ordered rule list in sharing identity.

1. For optional layout bind the declared receive and send guards separately. Use one C4 with the value row, explicit non-value row and slot projection. Load checks that both successful decision outcomes map unambiguously, even when one is statically unreachable. Reject inferred defaults, unavailable guards and a wire key synthesized solely from object presence. Preserve required variants and entry selection. Use C6 for projection over tagged occurrences.
2. Mark every end as inherited or locally established. A local length prefix, scoped exactness obligation or independent tail requires its owner. Never drop the owner on the strength of an endpoint equality alone. Record how measurement, prefix consumption, tail handling and return compose in each direction.
3. Seal each C2 exit list at Load. Require the operator, finite projection, direction, evidence, witness ordering, accounting rule and any recovery mapping to be specified. Reject arbitrary predicates, unavailable active references, writes or calls. Preserve local and enclosing checks in their own phases. Reject a required intermediate check if no legal scoped sequence can host it.

<a id="ld-param"></a>
### 9.9 LD-PARAM · Parameter closure at Load · PROPOSED

Build the following evidence internally per use site, binding and operation. Apply [§3.2.1](semantic-contracts.md#closure) before plan publication. These checks derive from the new declaration, without a compatibility translator.

1. Enumerate every executable target, including branch bodies, typed calls, tail children and the bounded C10 endpoint. Walk all reachable cases, not just the sample path. Reject hidden nodes, unregistered operators, unresolved targets, resource-unbounded expansions and structural cycles. Check evaluation dependencies separately for Decode, Encode measurement and emission.
2. Resolve each fact to its producer, availability phase, type and instance. Prove availability under the consuming guard. Require checked finite ranges for sizes and visits. A conditional join exports only guaranteed facts. A streaming summary must preserve the declared projection and original diagnostic order.
3. Assign a unique owner to every acquisition, bit, boundary, marker, residual action, event mapping and physical ordinal. Bind table keys to stable fields before rank. Reject competing dispositions, an absent tail edge for ExplicitRemainder, an edge on another policy or a terminal skip under a count or marker stop.
4. Require a finite schedule template per phase with ordered preconditions, cost sites, reversible effects and continuations. A template describes the fixed implementation of its owner. It may not introduce instructions. Include the selected operator versions, order policy, projection, fault identity and accounting version in sharing and cache decisions. Preserve source identities after specialization.
5. Check every output order as a permutation of eligible occurrence identities within the scope, retaining duplicates as distinct occurrences. Reject omitted, repeated, foreign and decode-only identities. A value sort cannot establish this property. Apply LD-U to missing required semantics. Reject the requested unsupported binding atomically.

<a id="ld-quant"></a>
### 9.10 LD-QUANT · Derivation and measurement at Load · PROPOSED

Follow [the evidence matrix](language-design.md#quant-derive). Retain the source site, units, direction, phase, producer set, admissible range, proof of uniqueness or distinguishing pair, and selected owner. Classify every field of a binding as constant, generated calculation or explicit policy. An unresolved required fact cannot become a default. An empty intersection rejects. Deduplicate only equivalent bindings, including their fault, recovery and accounting contracts.

For measurement, intersect reachable rows with each operation's domain before counting. Keep aliases that affect inverse selection. Do not expand independent predicates into a Cartesian product just to report a higher baseline. Resolve direct semantic edges separately from the execution graph. Audit both projected and physical ranks. Preserve a witness for every retained row and a negative example at each reachable rejection site. A missing witness is a coverage gap. Record whether each number is structural, sampled or exhaustive over a bounded domain. See [the measurement contract](../generic-codec/grammar-coverage.md#measurement).

<a id="ld-budget"></a>
### 9.11 LD-BUDGET · Admission of a specialized schedule · PROPOSED

Bind the [cost version and logical order](semantic-contracts.md#budget-contract) before selecting a physical schedule. Keep the source owner and phase of each reachable transfer, entry, test, body and return. Reference shared definitions by use site. An occurrence index comes from the active call. Do not materialize all repetitions.

For a table that combines two guards, first prove that the second guard's inputs are available on exactly the required paths. Map each row back to the ordered requests, including absent slots. Bound table growth and intermediate storage. If this evidence is missing, retain the admitted ordinary plan. If the required underlying binding itself is unresolved, reject that binding at Load. No implicit legacy fallback. Verify with [BR-P1–P5](../../verification/formal/formal-verification.md#budget-proof).

<a id="ld-schedule"></a>
### 9.12 LD-SCHEDULE · Choosing a physical plan · PROPOSED

Start with the admitted six-form DAG and [LD-BUDGET](#ld-budget). Fix the direction, phase, owner, ordering, available facts, error sites and continuation. A schedule is an internal representation of the same ProfilePlan. It adds no grammar, second interpreter or user switch.

| Candidate | Construction | Admission boundary |
|---|---|---|
| A · Direct | Dispatch the ordinary typed owners. Keep shared children by reference. | Required reference and default when an optimization lacks evidence. |
| B · Paired decisions | When two successive optional slots use one validated key, map each reachable key to two projections. Resume the pair after the first child. Dispatch active bodies separately. | Both projections are pure functions of facts already available. Preserve their separate charge and publication sites. Bound the actual row set. Never enumerate an unrestricted product. |
| C · Static specialization | Bind a finite, existing handler template to fixed operands and source sites. Link local tests, transfers and spans inside it. Keep runtime values and errors dynamic. | Every internal step has a source mapping and an explicit exit. End the block at an unknown child, delegate, recovery action, new frame, repetition back edge or phase change. No arbitrary jump, unrolling or runtime code generation. |

**Selection algorithm.** Walk the DAG in dependency order. At each eligible entry compare a candidate with A on the same covered sites. Count shared definitions once, multiply visit bounds by the enclosing repeat bounds and retain separate occurrence identity. Require [prefix refinement](semantic-contracts.md#schedule-contract) before considering cost. Reject a candidate whose checked row count, build work, scratch, resident size or live-state bound exceeds the configured limit. Account for candidate construction itself. Do not exhaust a mandatory Load budget attempting an optional optimization.

Prefer C for a covered fixed pattern only when the handler already exists and its complete footprint fits. Consider B for a shared decision when bodies must remain separate. Keep A on ties, unknown costs or missing evidence. Do not layer B on C for the same work. An invalid required binding still fails Load. Never retry another schedule after execution starts.

**Publication.** Record the chosen kind, template revision, operand and site map, proof scope, size bounds and exit targets. Include direction, phase, support, cost version and template revision in plan identity. Recheck after sharing. Publish one immutable result. The [NAS study](../../validation/nas/nas-schema-mapping.md#schedule-nas) supplies local evidence only. It does not enable any production template.

<a id="ld-storage"></a>
### 9.13 LD-STORAGE · Building shared physical tables · PROPOSED

Apply the [storage contract](semantic-contracts.md#storage-contract) after resolving required support and before [schedule selection](#ld-schedule). Revalidate sharing after specialization. Preserve the immutable DAG. A physical table is internal to one ProfilePlan.

1. **Inventory.** Enumerate roots, each declared field, all alternatives and referenced definitions. Separate type references from rule dependencies. Check both graphs and reject unsupported cycles. Compute path multiplicities in topological order by adding the parent's count once per field edge. A repeated declaration contributes one edge. Do not expand paths in memory.
2. **Separate ownership.** Bind frame, tag and aliases, direction, presence, actual imports, tail policy, destination, diagnostic path and occurrence accounting at their owning sites. Keep targets and guard dependencies explicit. A shared definition must never close over the first incoming edge.
3. **Intern bottom up.** Intern constant data by typed equality. For each template compare ordered typed operands, child identities, ownership masks, region and scope parameters, costs and exits. Include the schedule, contract versions and projection policy. For a fully bound plan include resolved references and effective operation-specific policies. A hash only finds candidates. Compare complete keys on collision. Preserve distinct provenance by a checked use map. Do not coalesce different named types solely by shape.
4. **Place leaves.** Inline a single-owner fixed primitive when its typed operands fit the slot and the entire logical prefix remains recoverable. Otherwise keep the explicit node. Precompute relative coordinates only with a proven origin, checked extent, ownership masks and applicable guards. A static offset is an assertion on the current cursor. It cannot authorize a seek, whole-block access or skipping a check.
5. **Budget and publish.** Check element counts, range ends, byte products, alignment, build workspace and table limits before allocation. Reserve enough for the ordinary plan before trying optional compaction. Missing sharing evidence keeps a separate admitted binding. An unresolved required binding remains a Load failure. Revalidate all typed references, support decisions, source sites and directional exits before publishing.

Use [the physical records](../generic-codec/rust-runtime.md#storage-runtime) and [sizing method](../generic-codec/grammar-coverage.md#storage-count). Cache keys must include the resolved profile and versioned contract, representation, capability set and schedule. Sharing a cache entry never shares invocation state.

<a id="ld-residual"></a>
### 9.14 LD-RESIDUAL · Compiling rule payloads · PROPOSED

Apply the [residual contract](semantic-contracts.md#residual-contract) to resolved uses before physical pooling. Record each source ID, operation, imports, logical checkpoints, consumers and fallback.

1. Resolve the dependency closure first. Keep indirect uses. Retain applicability metadata through a versioned source index. Reject a required wire dependency on metadata alone. Keep delegated boundaries and admission failures explicit.
2. Bind static operands to typed slots. Fix constants and resolve aliases within the owning dispatch domain. Reject conflicts before publishing. Keep actual measurement, checks, unknown-key policy, operation and direction separate. A selected case may depend on the current instance.
3. For layout recovery compare ordered tuples, child imports, guards, exits and the unique terminal check. Start with verified leaves. Add a parent only when all required children have witnesses. A local match can call an explicit child only through a separately verified interface. Keep the original schedule otherwise.
4. For a finite check, establish domains from types and presence, then enumerate under a checked construction budget. Reuse a coordinate for the same resolved fact. Keep target presence in the state when it is itself an input. Preserve one-way implications. Validate every decoded cell against the independent binding relation. Keep the expression for unavailable facts, ambiguous references or unsupported cardinalities unless the original site itself fails admission.
5. Compare physical sizes only after testing equivalence at each consumer. Record the inverse coordinate map and original action order. An optional representation that exceeds the cap falls back to the admitted baseline before publication. Mandatory unresolved uses still fail Load. No invocation may retry a cheaper table after a semantic failure.

See [record sizes](../generic-codec/rust-runtime.md#residual-runtime) and [instance evidence](../../validation/nas/nas-schema-mapping.md#residual-nas).

<a id="ld-availability"></a>
### 9.15 LD-AVAILABILITY · Binding facts and schedules · PROPOSED

After source resolution, construct the [demand relation](semantic-contracts.md#availability-contract) per use. Share an immutable typed predicate definition between operations when their types, constants and expression order agree. Bind the following separately.

1. Resolve the target by owner and field number. Expand a choice to its bound members. Match a block to the bindings for its actual leaves. Retain each member's source and fallback. Separate tag recognition, selection, validation and applicability.
2. Resolve each field to a local slot, guarded child slot or explicit caller import. Pass a grandparent value through an intermediate frame when needed. Bind communication direction at a justified entry. Literal names end at Load. Reject ambiguous paths and missing required imports. No frame search by type at runtime.
3. Construct ordered control flow with separate success, absence and failure exits. Seed entry facts. At each join intersect definitely published facts over incoming paths, refining by the guard on each edge. A child fact is available only on its selected, committed path. At loop entry kill previous-element facts. On rollback restore the checkpoint's facts. Iterate to a fixed point on a finite set of site facts.
4. Reject unresolved required cycles unless an independent wire witness breaks the dependency. A bounded tail needs its own extent and empty, short and residual policies. Only checks independent of consumption may wait until exit. A tagged item may be framed without knowing the value needed to interpret its body. That alone does not authorize decoding or buffering a future-dependent body.
5. Decode schedules prefix reads before guarded consumers. Encode checks supplied shape, measures an independently bounded child when required, and verifies the derived prefix against that shape. Reject self-justifying measurement. Maintain branch identity, occurrence costs and rollback in both schedules. Keep distinct actions when evaluation reuse lacks evidence.

[Runtime](../generic-codec/rust-runtime.md#availability-runtime) · [Proof](../../verification/formal/formal-verification.md#availability-proof)

<a id="ld-cycles"></a>
### 9.16 LD-CYCLES · required facts by operation · proposed

1. Inventory every operand with its ordered guard, scope, relation and source. Keep applicability metadata outside wire scheduling. Resolve formal imports to actual slots per call. Include prerequisites for entering a child and for selecting a body. Distinguish repeated instances symbolically.
2. Build a conservative graph per operation. Add measurement dependencies on Encode. Find strongly connected components (SCCs), including singleton self-edges. A traversal costs O(V + E) on the materialized graph. Bound expansion separately. Acyclic components still need the publication check in [LD-AVAILABILITY](#ld-availability).
3. Within a candidate cycle, remove infeasible paths only with a guard proof. Otherwise split observation from interpretation or input shape from derived size. Record the [independent evidence](semantic-contracts.md#cycles-contract), its extent, lifetime and the checks retained. Recompute components. With consumer-to-producer edges, visit prerequisites first in reverse topological order of the condensation graph. Respect the original order of observable actions.
4. Require a decreasing rank for every remaining mandatory wait within an instance. For iteration prove bounded progress separately. If a feasible wait cycle remains, retain a justified reference schedule or exclude the affected operation and path from support. Report a shortest available cycle with field paths and missing evidence. An unbound import is a separate error. No speculative reads or fixed-point guesses.

[Coverage](../generic-codec/grammar-coverage.md#cycles-count) · [Proof obligations](../../verification/formal/formal-verification.md#cycles-proof)

<a id="ld-presence"></a>
### 9.17 LD-PRESENCE · Directional admission · PROPOSED

Resolve each [relation](semantic-contracts.md#presence-contract) against the actual parent guard, occurrence, source version, operation and effect. Preserve legacy scope in provenance. A proposed correction cannot be silently lowered as an equivalent rewrite.

1. Distinguish a layout selector, a value constraint, a sending obligation and a receive diagnosis. One source can supply several edges. Never compile a permission alone as a prohibition.
2. Require a producer for effective presence before a value test. Classify reserved, ignored, missing and defaulted selectors before complement. Prove ancestor implications on the reachable path.
3. Check joint guards for impossible required branches. Test both absent and present targets. An impossible path needs a recorded exclusion or a source finding. An unsupported required decision fails admission. Preserve non-executable metadata without creating a wait.
4. Reuse immutable expressions only when type and binding agree. Keep operation, diagnostic priority, recovery extent and charge site per use. Recheck SCCs and the first failing prefix after any change.

<a id="ld-joint"></a>
### 9.18 Joint checks before specialization · PROPOSED

Use the [site contract](semantic-contracts.md#joint-contract) after reference resolution. Give each repeated item a fresh scope. Build a relation per connected set of reads, targets and layout facts. Project a parent onto the keys shared with its child. Join on every shared key, including effective selector, direction and bound. For shared descendants keep separate incoming environments. A nonempty child and a nonempty parent can still have disjoint keys.

For each target try both polarities. Retain a witness or an exclusion with source IDs and assumptions. Recheck the cover after changing a guard. If an admitted mandatory use has no assignment under a proved live parent, reject that plan with the conflicting premises. If analysis limits interrupt optional specialization, keep the checked general path. A required read with no safe general schedule still fails admission. Budget this analysis at compilation. Bound intermediate relation sizes and avoid a global product.

Fold only when the witness domain is complete and the observable trace is preserved. Compare both set differences before and after a rule change. Shared predicate evaluation requires matching instance, authorization and failure prefix. Keep immutable logic reusable across sites. [Proof obligations](../../verification/formal/formal-verification.md#joint-proof)

<a id="ld-extent"></a>
### 9.19 Compiling region checks · PROPOSED

Apply [size and return semantics](semantic-contracts.md#extent-contract) after resolving units, references and parent sites. First intersect the framing capacity with declared bounds. Preserve any disagreement and source references. If wire width or measure origin remains disputed, reject the affected required plan. A smaller cap cannot settle a width conflict.

Propagate exact sets for small closed domains. For larger ones keep conservative intervals, stride residues and the unresolved predicates. Join correlated inputs before optimizing. Drop a case only on a sound exclusion. Emit a direct extent, counted return, authenticated remainder or explicit delegate according to available evidence. An outer limit alone cannot choose between different interior cuts.

For each inferred action retain the derivation, version and failure precedence. Compare against the original relation in both directions. Limit static work by the number of distinct site environments and the configured analysis budget. If approximation loses precision, preserve the checked dynamic guard. No generated decoder searches size tables at run time. See [proof obligations](../../verification/formal/formal-verification.md#extent-proof).

<a id="ld-rebuild"></a>
### 9.20 Rebuilding a plan from reduced source · PROPOSED

Separate migration from loading. Migration may inspect both sources. For each candidate erase its body, expand from the remaining bindings and compare its ordered tree with the original. Record the exact default version or retain a typed exception. A failed comparison keeps the explicit declaration. Then isolate the reduced input and rebuild the entire graph. Test edits that change incoming scopes. A successful local comparison cannot authorize a change in a parent.

Load receives the [retained declarations](language-design.md#rebuild-author), versioned defaults, stable origin map and execution contract. Resolve imports and owners, then expand into the ordinary validation path. Reject ambiguous owners, duplicate writers, dangling exceptions, unknown versions and unresolved ends before publication. Preserve unsupported domains. Validate each incoming environment, including direction, enclosing limit, selector, continuation and recovery. Bind logical event IDs before physical sharing. Key cached results by all semantic inputs, including policy versions.

Bound expansion by the admitted source size, generated steps and distinct binding environments. Charge static work to Load. Stop on exhaustion without publishing a partial plan. No validation oracle, old registry or source alternative is consulted at run time. The [comparison](../../validation/nas/nas-schema-mapping.md#rebuild-nas) tests record reconstruction. Actual lowering still owes [observational equivalence](semantic-contracts.md#rebuild-contract).

<a id="ld-syntax"></a>
### 9.21 Compiling compact declarations · PROPOSED

Use descriptor identity and qualified names, including the owning message, group and use site. Resolve the [typed field parameters](language-design.md#syntax-author) before graph sharing. Accept one source of each fact or prove all redundant declarations agree. Reject mixed old and new field options for this candidate. Recover PB declaration order separately from field numbers. Exclude synthetic optional groups when mapping real CHOICE groups. Resolve aliases in their nested scope. Preserve source references for every generated field, group, derived check and diagnostic.

Build forward and inverse tables in the declared domain. Validate component types, complete keys and row collisions. At the same key, distinguish an empty choice from a receive action. Retain acquisition guards. Do not assume the last declared row wins. For layout inference select the declared child policy before resolving child links. Reuse a named measure for a read only with a unique same-scope target, valid unit, direction, child limit and matching failure behavior. Recheck all caller environments after insertion or reordering.

Bound static expansion by fields, table cells and use-site environments. Check products before allocation. On exhaustion stop without publishing. Prefer symbolic guards when a dense table exceeds its limit and equivalence is established. Report the [audit](../../validation/nas/nas-schema-mapping.md#syntax-nas) separately from the remaining [descriptor verification](../../verification/formal/formal-verification.md#syntax-proof).

<a id="ld-inherit"></a>
### 9.22 Resolving inheritance before sharing · PROPOSED

On input retain descriptor presence where available. Record source spelling separately for distinctions erased by serialization. Resolve the selected prefix revision first. Check arity, order, qualified types, labels, group membership and tags against its exact signature. Reject a missing slot or duplicate writer. Overlay only permitted parameters. Resolve type defaults for direct component uses with matching units. Apply local endpoint and source overrides independently. Resolve the frame, carrier capacity, occurrence guard and enclosing limit separately.

Keep a typed provenance path from each emitted fact to its template, type or local declaration. A raw conflict remains visible after intersecting limits. A restricted branch retains its original restriction. Reject unsupported full coverage before plan publication. Reuse the body only after comparing effective inputs. Include versions, direction, overrides, recovery, entry and continuation in dependency invalidation. Bound generation by admitted declaration and site counts. Resolve references once per distinct environment. Exhaustion aborts Load atomically.

The [isolated comparison](../../validation/nas/nas-schema-mapping.md#inherit-pb) exercises positive descriptor expansion. The general loader still owes rejection and invalidation cases under [IH-P1–P6](../../verification/formal/formal-verification.md#inherit-proof).

<a id="ld-surface"></a>
### 9.23 Source diagnostics and descriptor admission · PROPOSED

Identify the exact option definitions and import closure before interpreting any extension. Pin their identity in the build manifest. Reject mismatched schemas and unknown required options. A repeated number across experimental packages cannot select an adapter. A descriptor-only client must not infer a source language from a successful parse.

1. Resolve assignment paths in source order. Record file, owner, tag, option path and span before any merge. Reject duplicate paths, incompatible arms and multiple roles. Preserve both locations. If uniqueness needs source evidence, require the checked build record or leave that guarantee unresolved.
2. Run the host compiler. Preserve its primary location and message. For an aggregate error, add the narrowest proven property span. Do not fabricate a column from an error string.
3. At Load, check role compatibility, required and forbidden parameters, tag capacity, positive widths, references and region authority before plan publication. Collect diagnostics by phase, declaration order and property order. Keep source warnings separate from execution errors.
4. Normalize once using the [surface contract](semantic-contracts.md#surface-contract). Key reusable compilation results by verified schema, policy and resolved parameters. Preserve the original field-to-source mapping outside execution nodes.

<a id="ld-bit"></a>
### 9.24 Resolving static bit coordinates · PROPOSED

1. Verify the option version and retain the presence map. Reject unknown directions, zero widths and invalid explicit coordinates. Distinguish independent local records, enclosing carriers, relative tails and unresolved dynamic placements.
2. Apply the profile width default before [allocation](encoding-rules.md#bit-encoding). With an anchor, resolve the MSB default **before** projecting a use site or interning a plan. An accessor returning zero for an absent property cannot supply this default.
3. Accept order inference only in a fully classified record. Check declaration order, every field width, anchors, fixed regions, group boundaries and exclusive masks. Exclude dynamic movement, real CHOICE, repetition and unresolved delegation from this candidate. Retain explicit layouts outside that subset. Preserve protobuf optional presence.
4. Keep source coordinates and resolved masks separately. Revalidate dependent sites after a reorder, insert, type/default change or fixed-region edit. Compare the complete resolved footprint before accepting an automated rewrite. Failure to compact leaves the explicit source available for its usual checks. An invalid explicit packing request is an admission error.

<a id="ld-scalar"></a>
### 9.25 Resolving common options and omitted presence · PROPOSED

Read the descriptor set with imports, field labels, explicit option presence and the complete registry. Bind the [syntax version](language-design.md#scalar-author) to the compilation unit. Do not infer the version from imports. A fully bare file can use the same defaults. Build a reverse index by fully qualified declaration and field. Check number and owner identity before mapping each use.

1. Reject competing options even if their numbers agree. Expand BITS to the single width property. Lift WIRE through the same typed parameter resolver as F. Validate ownership, bounds, width, anchor and type before sharing.
2. Inspect `proto3_optional` on an otherwise bare field. Use the two disjoint U cases. A message's ordinary presence and a synthetic oneof alone are insufficient. Resolve and attach the complete predicate, direction, relation and source. A missing, duplicate or weakened required link fails admission.
3. Resolve header and type defaults, then local exceptions and layout. Compare the [canonical record](semantic-contracts.md#scalar-contract) at every use. Preserve both field and binding source locations for diagnostics.

A deleted nonempty option can leave exactly the same text as a legitimate omission. Syntax alone cannot detect this loss. Require a reviewed resolved diff for migration. Invalidate dependents on changes to profile version, PACK, field shape, source order, predicate or imports. Without that control keep explicit markers. Trial extension numbers require allocation review before release.

<a id="ld-rel"></a>
### 9.26 Target indexes and CHOICE binding · PROPOSED

Activate [V](language-design.md#rel-author) only for an identified module version and its complete import closure. Build indexes before interning. Key field targets by fully qualified owner and field, checking tag and kind. Keep use path, effective direction and guard for instantiation. Reject a duplicate even when source order would give a deterministic winner.

| Evidence | Projection on fields without a protocol presence option |
|---|---|
| Length target | Derivation and its optional width-rule reference. |
| Count target | Counter relation. Index the primary list separately. Derive a sibling alias only for a unique same-owner pair without an explicit opt-out. |
| Repeated element type | Unique applicable layout for the exact qualified element. Exclude storage-only fields and singular uses. |
| Placement segment or consistency membership | Recover the rule identity for each named field. Preserve segment order and the original validation point. |
| Delegate | Keep the rule ID. Only a versioned profile can default the source of a delegated bytes field without fixed width. Preserve explicit exceptions. |

Read real oneof declarations separately from synthetic optional groups. Validate key scope, tag, payload type, domain and fallback. Reject duplicate keys, missing evidence for guarded arms, incompatible sources and out-of-domain codes. Apply no fallback to an unavailable key. Build both key-to-member and member-to-key constraints. Keep additional directional predicates on the selected member.

A missing incoming rule can leave a valid bare declaration. Check the migration against a reviewed inventory of expected typed targets, including absence and exclusions. Do not consult the old field options to reconstruct the new ones. Reject stale inventory, lost edges and conflicting explicit claims with both source locations. Invalidate dependent plans after any target, scope, guard or profile change. A [normalized diff](semantic-contracts.md#rel-contract) is essential at migration.

<a id="field-load"></a>
### 9.27 W expansion and admission · PROPOSED

Fix the [language version](language-design.md#field-author) and import closure. Preserve explicit zero and false. Distinguish prefixes, protocol presence, real choices, synthetic optional fields, repetition, bit layouts, singular layouts and ordinary fields. Reuse the [target indexes](#ld-rel). These changes apply only to W facts outside M/C/O.

1. Resolve replaceable defaults in field, immediate owner, profile order. Reject competing authorities at the same level. Record the winning level and shadowed source locations. Defaults do not cross into child types. Check rule kind, applicability and boundary readiness. Reject missing and mistyped references at Load. Preserve restricted domains for known incomplete rules.
2. For bound slots default bytes to DELEGATED and integers to WIRE. Ordinary singular members default to WIRE. An owner may specify ABSENT. Exclude prefixes, choice arms, repeated and optional members, explicit layouts, packed regions and derivation targets from that ordinary default. Otherwise retain V bit, derivation and missing-source rules. Explicit SOURCE takes precedence. Keep LENGTH and COUNT joins even with a WIRE source.
3. This version accepts only MIN_ITEMS of 1 on repeated fields. Restore the corresponding repetition marker. Retain V repetition defaults elsewhere. Never infer repetition solely from a counter minimum. Check the full signature targeted by a prefix override. Validate the scope of layouts, CASE, ORDER and sibling aliases.
4. Compare [effective facts](semantic-contracts.md#field-contract) before and after migration. A missing override can leave a valid declaration. Detect that loss through the migration comparison. Recheck all uses when a default changes. Withhold the replacement plan for incomplete closure or unresolved differences.

<a id="keys-load"></a>
### 9.28 Version-local rule keys and migration · PROPOSED

[Candidate K](language-design.md#keys-author) requires a pinned registry, closed imports and a selected option version. Build a key catalogue before [field expansion](#field-load). The naming algorithm belongs to this profile trial.

1. Include only delegation and element layout. Require original IDs matching `R-[A-Z0-9_-]+`. Strip leading `R-` and then an optional initial `DELEGATED-`. Replace hyphens with underscores. Prefix `D_` or `L_` by kind. Retain the original ID. Reject normalized duplicates. Never guess punctuation in reverse. For example, `R-A-B` and `R-A_B` collide within a kind.
2. Number generated symbols from 1 in ASCII order across the complete catalogue. Reserve 0. Emit only referenced symbols. At Load independently rebuild the full order from rule content. Check name, number and uniqueness for every emitted entry. Reject unknown numbers, wrong kinds, unresolved references and mismatched targets. Changes in the used subset cannot reorder other keys. Regenerate and check migration when the catalogue changes. Numbers have no cross-version identity.
3. Resolve owner defaults then apply occurrence overrides. A singular layout requires a unique match of parent step, field path, child message type and target rule. Repeated layouts in presence options must match the element type. Require readiness and authorized bounds for execution. Retain occurrence paths and declaration locations to diagnose both sides of a conflict.
4. Check [count pairing](encoding-rules.md#keys-wire) and size constraints. Compare [operational projections](semantic-contracts.md#keys-contract) by occurrence. Fail migration on a valid substitution with different meaning. Invalidate stale dependencies before publication. Failure publishes no partial plan.

Use a separate descriptor pool for each candidate. Identically named extensions may have different numbers or types across trials. Never read W option bytes directly as K.

<a id="rg-load"></a>
### 9.29 From Registry to reference graph · PROPOSED

Given a [closed module](language-design.md#rg-author) and pinned imports, load in this order.

1. Check ID uniqueness, one matching payload per kind and legal readiness. Preserve original IDs. The v8 delegation and layout keys keep K's 1..320. Prefix other normalized IDs by kind and rank them at 321..833. Reserve 0. Reject collisions, wrong numbers, wrong versions and dangling keys.
2. Map fully qualified types to layout rows. Publish legacy metadata under `IE`, `WIRE` or `IE_WIRE`. Default to no publication. A parent step may use an unpublished element. Join lengths, widths, counters, segments, constraints, conditions and alternate IEIs separately by role. Preserve paths, direction and original order.
3. Automatically bind only supported repeated elements with a unique layout. Singular delegation and singular layout publication require explicit targets. Locate each by module, full type, field number and role. Check membership, carrier, boundary and parent step. Reject ambiguous candidates, overlapping overrides and missing required relations.
4. Resolve typed foreign keys for each ordered step. Deduplicate edges only for reachability. Preserve explicit steps and condition operands. Check the source map. During migration compare an independent legacy projection item by item. Report even same-kind substitutions. Publish atomically after all checks.

The [experiment](../../validation/nas/nas-schema-mapping.md#rg-nas) extracts targets and publication roles once from K. Generation consumes enriched rows and stripped modules. The trial uses short names in one package and fixed formatting. Production design requires syntax trees and source spans.

<a id="rp-load"></a>
### 9.30 Conditional support domains · PROPOSED

[Reference closure](#rg-load) includes unselected paths. Check every reference, kind, operand availability and recursion bound at load. Distinguish missing references from registered incomplete contracts. Only a partial-support policy may publish plans containing incomplete paths.

Record the entry guard, independent evidence, first dependent operation and failure location for each incomplete occurrence. Evidence must precede that operation and be independent of the isolated child. With proof, check capability after selection and before first dependence. Otherwise reject at the earliest undecidable region. Never exempt an entire subtree or rule name. Shared plans retain per-occurrence guards. Cached decisions cannot cross paths.

<a id="cu-load"></a>
### 9.31 Compiling the selection table · PROPOSED

Resolve qualified sources, frames, direction and masks for each [selection group](language-design.md#cu-author). Factor the three source attributes only when they agree throughout the group, including omitted states. Compare explicit discriminators and equivalent predicates by set equality. Retain directional, ancestor and composite guards. Bind values, type, width, action, provenance and first capability dependency for each row.

Enumerate finite domains or use set operations. Check overlaps, gaps, missing inverses and projection conflicts separately. Never generate send keys from receive-only actions. Use fixed results for unit rows. Preserve the nonempty executable branch list of Choice. For a key alone with all unit rows, use a constrained key and static mapping. Reject unrepresentable cases at load.

<a id="jr-load"></a>
### 9.32 Recovering selection relations from the Registry · PROPOSED

Inputs are the typed Registry, occurrence graph and public members. Outputs are traceable rows and [runtime indexes](../generic-codec/rust-runtime.md#jr-runtime).

1. Reverse lookup conditions by qualified target path. Verify uniqueness by scope and applicable direction. Never break ties by overwrite order. Separate member discrimination from independent sending restrictions.
2. Within supported conjunctions intersect the field reads of guarded members. Only a unique common field can be the primary selector. Verify binding along every parent path including repeated instance ownership. Keep all additional predicates and complement domains.
3. Retain explicit sources for empty intersections, meaningful omissions, namespace changes and wire reads. Never skip an unsupported expression to infer a source from the remaining members. Reject conflicts with explicit sources at load.
4. Intersect by site, direction and operation. Check slices, lengths, counts and parents before deciding overlap and emptiness. Prune only proven contradictions. Carry unknowns and dependencies into the capability report. Keep reverse indexes from original paths to rows, rules and fields.

The [experiment](../../validation/nas/nas-schema-mapping.md#jr-nas) recovered source attributes. It did not synthesize protocol dispositions from predicates.

<a id="ot-load"></a>
### 9.33 Generating selectors and reverse indexes · PROPOSED

After [joint selection](#jr-load), resolve sources by evidence class. Retain rules, types and occurrence paths for each derivation. Check set agreement without search-order overrides.

1. Guard intersection supplies the primary source. Keep additional predicates. Embedded namespaces need independent evidence.
2. When a length derivation references a width rule, reuse its source only under a common-key contract for that region, a single field across width cases and a unique target group. Equal widths cannot establish a shared key.
3. Fuse an adjacent discriminator octet and value step for the same group into one wire read. A parent end cannot establish item length.
4. A typed association requires exactly one matching field available in advance on each reachable path. Repeated ancestors require instance qualification. Qualify types when short names collide.
5. Resolve the candidate set to one source. Reject missing evidence, conflicts, duplicate codes, fallback tags outside the group and known codes entering the complement. Equal codes in opposite directions can coexist. Preserve omission states in legacy projections.

See [instance data](../../validation/nas/nas-schema-mapping.md#ot-nas). The experiment covers a fixed snapshot. General expression equivalence remains outside its scope.

<a id="oc-load"></a>
### 9.34 Compiling object rows and compatibility projections · PROPOSED

Resolve the [source](#ot-load) for each active parent instance. Restrict by namespace, direction, key and guard. Check types, widths, member ownership, disjoint keys, complements and framing evidence within that scope. Recover keys from reachable branches with an equivalence over a single equality read. Preserve remaining operands of composite guards. Reject unexplained gaps and overlaps. Reverse lookup uses the member and the same scope.

Freeze selection before exporting historical kinds by qualified group. A missing kind required by a target version blocks that export only. Swapping legal keys can still pass structural checks. Check the independent protocol table and the prior projection separately. The [experiment](../../validation/nas/nas-schema-mapping.md#oc-tests) covers one package and a recognized condition fragment.

<a id="ub-load"></a>
### 9.35 Range expansion and path termination · PROPOSED

Expand explicit interval `[a,b]` into `(t,k+t−a)`. Check endpoints, key width and expansion budget first. Then check ownership, holes, conflicts and complements under the [object row contract](#oc-load). Recover singleton enum membership under equivalence through the descriptor of the field read. Preserve zero and attribute presence. Check action predicates and skippable bounds separately.

Collect reachable successors for every container-end loop. Use the current container end when successor guards exclude the active path. Otherwise require a narrower independent boundary. Reject plans lacking evidence. Assign one executor when both a full layout and Placement describe a slice. See [instances](../../validation/nas/nas-schema-mapping.md#ub-layout).

<a id="pe-load"></a>
### 9.36 Effective successors and independent bounds · PROPOSED

Build a guarded control flow graph in [single order](language-design.md#pe-author). Join skips, empty lists, payload-free alternatives and child returns. Check exactly-once coverage per path. Preserve scope across parent returns and loop iterations. Search for successors only within the same physical region.

Let `G` be current reachability. Propagate path conditions along zero-consumption edges. Record the first possible consumer per path. If `G ∧ path ∧ consumes` is satisfiable, the list cannot claim the shared remainder. Require a verified local length, a measurable finite count or an independently resolved child region. Apply the same requirement to unknown results. Never use a successor's unknown position to justify its predecessor's length.

Check disjoint masks and coverage per local origin. Coalesce adjacent masks only within one carrier with the same activation and proven bounds. Retain separate spare-bit rules. Admit execution only with proven boundaries and widths.

<a id="es-load"></a>
### 9.37 Compiling regions from declarations · PROPOSED

Generate a structured intermediate representation from the [type program](language-design.md#es-author).

1. Resolve qualified types, entry roles, protocol direction and real groups. Field identifiers serve only as join keys. Reject order ambiguity when import loses order.
2. Index length, count and presence bindings. Check units, origin, owner, availability phase and scope. A count terminates a list only in its instance. A parent use cannot establish a child type default.
3. Traverse declarations. Resolve the key and payload boundary for CHOICE. For a list select a finite count, verified independent end or justified lookahead marker. Matching a marker consumes nothing. Validate remainder use by [successor analysis](#pe-load).
4. Determine branches from binding targets, scope, presence relation and expression. One rule can contain mutually exclusive expressions. Joint evaluation across distinct expressions requires evidence. Retain each member's own condition check.
5. Check shared masks, closed bounds, progress and first failure location. Deny execution on paths missing evidence. Preserve provenance for types, fields and clauses. Include effective constraints and entry role in cache keys.

Check missing declarations, duplicate overrides, wrong targets and unused constraints separately. Never fill gaps from a historical program.
