# Language, Rust implementation design, and formal assurance

[Current obligations](../verification/traceability/TRACEABILITY.md#assurance-map) · A3-COMMON-001 · A4-COMMON-005 · A4-COMMON-006 · A8-COMMON-004

**Status:** Working design contract; proposed, not frozen.

## RC1 · What changes for assurance

The [support matrix](../architecture/grammar-coverage.md#support) connects each requirement to its declaration, source facts, abstract rule, IR, plan and A3 instance. Apply the [single ledger](../verification/traceability/TRACEABILITY.md#assurance-map) without changing evidence grades.

**A2.** Induct over the finite declaration graph. Scalar cases have unique host, width and constraint. Resolve references in their use-site environments. At a product preserve one order, at a sum one effective partition, at a list one physical stop and one projection. Ambiguity or missing alternatives fail admission. Conversely choose fresh legal PB names and tags, realize leaves with the type table, wrap products and lists as messages, and attach guards, frames, row sets and checks at the owning occurrence. Use a wrapper when PB forbids a repeated arm. Preserve its identity and cost in the original requirement or prove transparency. A legal witness also needs the fixed imports, host capacity, extension presence and simultaneous compatibility of all constraints. A successful example alone does not establish A2-COMMON-002.

**A3–A4.** Start with independent requests including malformed inputs, every permitted recovery, all supported budgets and promised service. Fix one declaration, import closure, direction, representation M and projection π. In [the packet](../architecture/grammar-coverage.md#packet) split first on group availability, guard and frame, then count and each effective row. Keep a complement for missing evidence, invalid values, truncation, overflow, denial and failure during recovery. Gen carries these obligations, including the final echo. Split requires coverage and a reconstruction implication for both directions under the same bindings. Apply [§8.5](semantic-contracts.md#constructor-lift) at each transition. Join W, X, K, R, masks and paid prefixes, then compare the entire result sets under §§5.4–5.5. A branch that can send a list and a separate branch that can signal empty do not jointly represent a required selected empty list. Require Reach separately and Uniform where promised. Open leaves remain open.

**A5–A8.** Recheck extraction for the explicit RC1 options. Recheck projection, scheduling, sharing and charged failures at both lowering steps. Bind Rust to one preselected policy per input domain. Actual PB objects must preserve explicit defaults, selected arms, repeated order and wrapper presence. Compare each real request and result to the prebound mapping, including exclusions and diagnostics. R cannot restore deleted writable input. Keep [367 candidates, the extra 14 and 638 scalar cases](../profiles/nas/nas-schema-mapping.md#pb-value-review) conditional. No blanket removal, replay or ABI claim.

**#10 recheck.** Check R1 success and R2 candidate scheduling separately. Split field measurement by direction. Option admission precedes lowering. See the [proof cuts](../verification/formal-verification.md#review-cuts) and [ledger](../verification/traceability/TRACEABILITY.md#review-cuts).

<a id="rc1-recheck"></a>

### Local proof obligations for R1–R3 · open

Fix the same source artifact, direction, site, cost version and available evidence. For every admitted binding, input and supported budget, discharge the following under the [semantic contracts](semantic-contracts.md#closure) separately for source to IR, IR to plan and each optimization. Compose under §8.5 preserving the continuation, transaction and first denial.

- **R1 · A3-COMMON-005, A6-COMMON-001.** Split absent key, explicit zero, other keys and payload selection. Prove singleton transmission iff an independent key selects writable EMPTY and the group is unset. Preserve CaseId, zero body advance and one key write. Receive also admits receive-only rows. Distinguish missing key from zero through actual PB presence.
- **R2 · A3-COMMON-012, A6-COMMON-004, A6-COMMON-008.** Induct over original row prefixes. For complete keys show index depth equals first hit rank or the ordinary row count on miss. At each cut compare paid events, first denied row, path, position and suppressed effects. Include failed inverse queries with no forward check. Comparing final winners alone is insufficient.
- **R3 · A3-COMMON-008, A6-COMMON-005, A6-COMMON-007.** For items with compatible send and receive boundaries induct on physical index to show absence of early hits iff the first stop is at the intended end. Split ownership to prove cursor return, single transfer and coverage. Separately prove bounded peeks and rollback on shortage, excess, collision or denial. [Finite controls](../architecture/grammar-coverage.md#rc1-regressions) leave proof grades unchanged.

## 1. Core decision

Language design, Rust implementation design, and formalization are concurrent views of one evolving contract, not three sequential projects.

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
| [C1–C11 responsibility](../runtime/rust-runtime.md#constructor-review) | [Per-use simulation](../verification/formal-verification.md#constructor-proof) at each decision, charge and return | Shared child loses its caller or a removed form acquires a debit |
| BitPos / checked cursor | Cursor stays within current Region | Read beyond child end |
| Half-open Region | Child is contained in parent | Child end exceeds parent end |
| Presence enum | Absent differs from Present(default) | false collapsed into absent |
| Immutable ProfilePlan | Plan does not mutate during calls | One call mutates shared plan |
| Per-call CallState | Concurrent calls are isolated | Facts/cursor leak between calls |
| [Use and physical ordinal](../runtime/rust-runtime.md#value-model) | Shared plans preserve occurrence and effective order | A skipped item leaves its successor at a stale index |
| [Physical representation](../runtime/rust-runtime.md#value-storage) | [Storage refinement](../verification/formal-verification.md#storage-proof) preserves presence, references and committed prefixes | A stale index remains in bounds after rollback but names another instance |
| [Mask and ordered block](../runtime/rust-runtime.md#rank-layout) | [Rank and borrowing](../verification/formal-verification.md#rank-proof) preserve arm identity and view bounds | An absent member reads its successor or a slice crosses two owners |
| [Private construction](../runtime/rust-runtime.md#builder) | [Compaction and rollback](../verification/formal-verification.md#builder-proof) preserve accepted order and parent state | A moved suffix exposes a stale child after rollback |
| [Byte ownership](../runtime/rust-runtime.md#payload) | [Slice refinement](../verification/formal-verification.md#payload-proof) preserves projected bytes through release | A shared tag leaks into PB or an exported view outlives its backing |
| [Optional event table](../runtime/rust-runtime.md#detail-layout) | [Tree reconstruction](../verification/formal-verification.md#detail-proof) preserves instance and role | An ignored item is rebound to a surviving sibling |
| [Lifetime and admission](../runtime/rust-runtime.md#lifetime) | [Owner and prefix obligations](../verification/formal-verification.md#lifetime-proof) separate capacity from logical charges | A loan extends raw retention or changes first refusal |
| [Freeze review](../runtime/rust-runtime.md#freeze-review) | [A0–A8](../verification/formal-verification.md#freeze-proof) binds each layer to its evidence | A physical check reads filtered values or an excluded path executes |
| [Public API](../runtime/rust-runtime.md#public-api) | [Request and delivery](../verification/formal-verification.md#public-api-proof) check X and H separately | Treating explicit zero as absent, or reporting failed delivery as a wire error |
| [Formats](../runtime/rust-runtime.md#format-contract) | [Cross-view obligations](../verification/formal-verification.md#format-proof) check both orders, disclosure and version selection | A misplaced label despite identical bits, or disclosure through a parent or size threshold |
| [Frames and settlement](../runtime/rust-runtime.md#frame-access) | [Targeted checks](../verification/formal-verification.md#refinement-controls) distinguish admission, denial and paid failure | A reused origin reads the wrong field or rollback refunds a delegate call |
| [View publication](../runtime/rust-runtime.md#view-publication) | [Projection checks](../verification/formal-verification.md#projection-controls) preserve repeat access and current authority | A denied class learns the previous status on a cache hit |
| [Deferred single document](../runtime/rust-runtime.md#single-view) | [Projection equivalence](../verification/formal-verification.md#single-view-proof) | An early discard changes a late check or an output prefix escapes before root commit |
| [Last use](../runtime/rust-runtime.md#last-reader) | [Safe reuse](../verification/formal-verification.md#last-reader-proof) | A late operand, ancestor undo or disclosure decision still needs a released slot |
| [Retiring dump records](../runtime/rust-runtime.md#dump-release) | [Closure and alignment](../verification/formal-verification.md#dump-release-proof) | A late bit, index or width changes an earlier row after rollback |
| [Python binding](../repository/repository-architecture.md#python-rust-binding) | [A8 checks](../verification/formal-verification.md#binding-proof) connect the installed class, declaration, request and delivery | The stub names one revision and the runtime loads another, or a default getter loses presence |
| [Descriptor selection](../repository/repository-architecture.md#descriptor-review) | [A5 extraction through A8 delivery](../verification/formal-verification.md#descriptor-proof) | A typed field survives but an extension disappears or its original encoding changes |
| [Optional capture](../verification/formal-verification.md#output-proof) | Erasure preserves core behavior | A display charge masks the first core error |
| Checked arithmetic | Overflow cannot change accepted extent | Length multiplication wraps |
| Transactional writer | Failed Encode exposes no successful partial output | Partial bytes returned after late error |
| Repeat executor | Each iteration progresses or finite count decreases | Zero-width unbounded loop |
| Selector ownership | Selector bits consumed exactly once | Lookahead and branch double-consume |
| Error categories | Invalid/unsupported inputs reject at specified stage | Load ambiguity deferred to runtime |

For each claim define preconditions, postconditions, invariants, failure behavior and composition. Rust memory-safety arguments (borrowing, aliasing, initialization, panic and allocation) are additional obligations; they do not replace wire-semantic correctness.

## 7. Formal assurance proceeds concurrently and incrementally

Formalization starts alongside semantic and Rust design, not after all design work is finished.

- **Feature model:** define domains and relations for a new type/option/constructor; expose ambiguity and counterexamples early.
- **Load and compilation model.** A5 distinguishes source-to-artifact mismatch, extraction failure and admission rejection. A6 checks all published plans. See [joint checks](../verification/formal-verification.md#delivery-audit).
- **Execution model.** Derive [fixed-policy execution](semantic-contracts.md#execution-adequacy) from transitions. Check per-input completeness, rejection, recovery and first denied charge. Separately prove [full compilation equivalence](semantic-contracts.md#compilation-equivalence).
- **Rust refinement model.** Map every concrete path to abstract execution under the same policy for a fixed revision and configuration. Record scope and unverified paths per slice.
- **Protocol conformance:** show NAS source clauses and message fields map to supported constructs and satisfy their assumptions. A new message using existing constructs needs instance-conformance evidence, not a new generic-engine proof.

Use [A0–A8](../verification/formal-verification.md#assurance-layers). A0 records clauses and A1 fixes independent requirements. A2 interprets declarations and A3 derives composition. A4 checks the actual declaration under [Semantic Contracts §5.5](semantic-contracts.md#domain-coverage). A5 checks admission, A6 compilation preservation, A7 Rust refinement and A8 Python/FFI and artifacts. Compose matching claims only. Round trips alone cannot establish conformance.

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

## Joint edition obligations

For fixed source, direction, active path and policy, prove [expansion](semantic-contracts.md#expansion-domain) functional or explicitly rejected. Reconstruct all supplied and inherited facts with units and occurrence provenance at A2. At A3 show preservation of child exit order, ownership and rollback. At A4 reassess any changed domain independently, especially the SEND refinements, implicit headers and shape-width binding. A5 rejects conflicting owners and unresolvable references. A6 compares full outcome sets and each charged prefix before and after indexing under the same sharing scope. A7 needs actual bindings and A8 requires the matching descriptor pool and packaged call behavior. The [author build](../profiles/nas/nas-schema-mapping.md#joint-nas) gives finite evidence only.

## Proposed V1 authoring impact

For the [source revision](semantic-contracts.md#authoring-relation) use the [existing ledger](../verification/traceability/TRACEABILITY.md#assurance-map). A2 needs unique typed completion and preserved raw omission. A3 reuses the constructor contracts only with identical frame, scope, ownership and resource premises. A4 must independently establish protocol text encoding, width and boundary per direction. A5 must distinguish edition selection from generator loss, reject ambiguity and test the changed missing-adapter domain. A6 compares both relations and charged prefixes under §16.4. Include a negative case for each competing interpretation and a budget cut before text conversion.

The [isolated audit](../../../experiments/poc/nas-authoring-34/component_audit.py) exercises field images and local counterexamples. It does not implement admission. No A7 or A8 credit, ledger promotion, production consumer change or publication rebaseline follows. A future author guide must identify the selected edition and separate PB structure from wire obligations.

### Evidence for proposed shorthand

The [residual experiment](../../../experiments/poc/nas-authoring-34/residual.py) selects only the retained sites of the preceding audit. It recompiles a temporary source closure and compares the two descriptor pools, value images, short input, presence and a subset of fixed prefixes. A2 requires real type identity and matching units. A4 must still establish whether opaque data are octets or significant bits and prove count, selector and extent relations. A5 must exclude empty wrappers from the scalar image. A6 requires the [lifted correspondence](semantic-contracts.md#correspondence-for-proposed-value-shorthand), including invalid inputs, recovery, coordinates and budgets. No new evidence is claimed for the production loader or runtime. The CSV and JSON results are one-way reports.

### Physical counts and measured extents

The [relation experiment](../../../experiments/poc/nas-authoring-34/relations.py) checks a derivative of the temporary full corpus. It compares inferred facts against untouched source facts before consulting the archived studies. A2 still requires unique evidence and A3 must preserve [physical and retained sequences](semantic-contracts.md#authoring-physical) through composition. A4 checks direction, empty operations and unsupported alternatives independently against the protocol. A5 rejects ambiguous units or keys. A6 checks the original failure schedule and charged prefixes. Local frame probes and successful descriptor round trips do not discharge these universal obligations.

### Direct Editions source · proposal under #68

[Descriptor checks](../../../experiments/poc/nas-authoring-34/protobuf_author.py) start from five authored files with no source comments. Generated classes, enum symbol assignments, prefix ownership and mutations are probed before a separate historical compilation. The two descriptor pools are isolated. The comparison counts root and IE bindings, checks the original occurrence payloads and reports unchecked properties. No external file participates in interpreting the new schema.

The [finite protocol probes](../../../experiments/poc/nas-authoring-34/pb_witnesses.py) measure a restricted alphabet and include generated Python oneofs for QoS. Demonstrating discrimination after a mutation is weaker than proving runtime behavior. A2 still requires unique evidence, A3 composition through choices and lists, A4 independent direction and error domains, A5 rejection of unsupported interpretation, and A6 equivalent failure coordinates, resource prefixes and publication. Empty selections, unknown codes, annotation-only bounds, partial octets and receive projection remain explicit negative controls. These experiments supply no production proof.

The [adoption check](../../../experiments/poc/nas-authoring-34/adoption.py) isolates three deliberate differences from the pre-adoption control. A2 requires independent subtype and width evidence. A3 requires consumption of the bounded NS-AoS list and ownership of each UAS bit. A4 separates a canonical send value from handling of received spare bits. Compare the rest of the descriptor only after testing these differences. The review exercises PB states, finite NAS examples and structural correspondence across all roots. It does not discharge general A2–A6 obligations, authorize new RC1 inputs or change a Rust implementation batch.
