# Directory Ownership and Artifact Governance

**Status:** Repository governance for the accepted design. Implementation currently covers batches 01a and 01b.  
**Scope:** Directory ownership, artifact classification, Git tracking, provenance, generated outputs, and dependency boundaries.  
**Semantic authority:** Generic semantics remain owned by [Semantic Contracts](../language/semantic-contracts.md). This document does not redefine them.

## 1. Governing rules

For every artifact, define its canonical path, owner, classification, Git policy, provenance, and whether production code may depend on it.

- Each technical topic and artifact class has one canonical owner. Indexes link to owners; they do not duplicate contracts.
- Source inputs, generated outputs, test evidence, historical references, and build products remain distinguishable.
- Production code may depend only on approved production source and pinned runtime inputs. It must not import POC code, historical evidence, benchmark output, or developer tooling.
- Generated artifacts are reproducible outputs, not authoritative source. Record their generator, inputs, and tool versions.
- Vendored Schema snapshots are source inputs with immutable provenance. They are not generated DescriptorSets.
- Do not create future production directories before the repository-wide design/implementation gate is explicitly opened.

## 2. Directory ownership matrix

| Canonical path | Accountable owner | Purpose | Classification | Git policy | Production dependency |
|---|---|---|---|---|---|
| docs/ | Documentation Area owner | Engineering and publication navigation, operational instructions and shared assets | Documentation source tree | Track canonical documents and indexes; no duplicate contracts | No |
| docs/engineering/ | Engineering topic owners | English Markdown, registered owners, rationale and review evidence | Design and evidence | Track one living definition. Retain previous translations as sources | No |
| docs/archive/ | Originating reviewers | Historical arguments, counterexamples, source manifests and immutable measurements | Evidence only | Preserve source commit, blob and original scope | No |
| docs/publications/ | Edition editors | Bilingual LaTeX books, shared figures, source maps and reviewed PDFs | Publication | Track TeX, sources and approved editions. Exclude intermediate files | No |
| docs/templates/ | Publication maintainers | Shared brand and build inputs when integrated | Publication assets | Preserve versions and licenses | No |
| docs/engineering/runtime/ | Runtime owner | Execution design and future validation | Engineering | Track design and review scope | No |
| docs/engineering/language/ | Language owners | Syntax, semantics and compilation | Design | Track the English contract | No |
| docs/engineering/architecture/ | Generic Codec Design owner | Generic architecture, constructor coverage and derivation | Normative design source | Track reviewed docs and evidence indexes | No runtime import; implementation conforms to it |
| docs/engineering/repository/ | Repository Architecture owner | Repository, package, workspace, build, and tooling architecture | Normative repository design | Track engineering source and index | No |
| docs/engineering/verification/ | Formal Verification owner | Formal models, properties, proof obligations, proof strategy | Formal-design source | Track plans and reports; distinguish executed proof artifacts | No |
| docs/engineering/profiles/ | Protocol Validation owner | Protocol-instance/runtime validation plans, matrices, reports | Validation source/evidence | Track plans and reviewable reports; identify raw-data location | Test/validation only |
| docs/archive/poc/ | POC Documentation owner | POC reports and reproduction guidance | POC documentation | Track reports/methods with exact baseline | No |
| docs/engineering/verification/scope.md, docs/engineering/profiles/README.md, and scoped README.md files | Verification / Validation area owner | Navigation/status indexes for their owning areas | Documentation index | Track; links to canonical owners and must not duplicate contracts | No |
| docs/engineering/profiles/roadmap.md | Architecture / Planning owner | Cross-protocol sequencing and scope roadmap | Project roadmap | Track English source and link to semantic and validation owners | No |
| docs/ other documentation | Documentation area owner | Human-facing project records and guides without a narrower owner | Documentation source | Track and index under nearest owner | No |
| Root AGENTS.md and docs/**/AGENTS.md | Repository Maintainers / Area Maintainers | Operational instructions and routing rules; English-only | Agent instruction | Track; update only with cross-scope review | No |
| docs/engineering/repository/README.md | Repository Architecture owner | Repository-architecture document register | Documentation index | Track engineering register, navigation only | No |
| references/ (transitional) and references/README.md | Repository Archive owner | Transitional mixed historical archive during migration; after migration, only externally authored original materials that cannot be represented by a citation remain here | Transitional mixed archive → external-source archive after migration | No new project-authored analysis or evidence may be added. Preserve provenance, license, source version, and integrity metadata. Remove only after migration and link audit are accepted | No |
| examples/ | Schema owners | Reviewed Jiesheng NAS and NEWNAS sources and provenance | Reproducible author examples | Track .proto and READMEs. Verify regeneration and independent compilation | No runtime import |
| tests/fixtures/upstream/ | Protocol evidence owners | Original NAS and NEWNAS Schema snapshots | Pinned inputs | Keep provenance, registry, notices, import adjustments and hashes | Test only |
| tests/fixtures/language/ | Language owners | Core options and compilation witnesses | Test inputs | Track sources and checks | Test only |
| experiments/ | POC Maintainers | POC maintainers — isolated feasibility experiments and their source, fixtures, and reproducibility material | Experimental workspace | Track source and small fixtures; keep generated/run outputs separate; no production dependency | Prohibited |
| experiments/poc/ | POC Maintainers | POC maintainers — isolated Go/Rust feasibility source and POC-only fixtures | Experimental source/input | Track source and small fixtures; ignore generated outputs by default | Prohibited |
| python/ (future) | Python Package owner (future) | Public jiesheng_codec Python package | Production source | Create only after architecture and implementation gates | Yes; public package |
| rust/crates/jiesheng-core/ | Rust Core owner | Private data conventions and unmetered wire primitives | Internal Rust source | Track authorized source and manifest | Yes |
| rust/crates/jiesheng-python/ (future) | Rust Core / Binding owner (future) | Private PyO3 binding | Production source | Create only after gates | Built into Python package; not public Rust API |
| tests/python/ (future) | Python Test owner (future) | Public Python API, packaging/binding boundary, Python-specific behavior tests; may contain Python-only harness fixtures | Test source / local fixture | Track authored tests and minimal language-specific fixtures; must consume shared vectors rather than copy them | Test-only |
| tests/python/fixtures/ (future) | Python Test owner (future) | Python-only harness setup data; not an independent protocol oracle | Test fixture | Track only when small, stable, and not derivable; generated data stays under target/ | Test-only |
| tests/vectors/ | Cross-language Conformance owner | Canonical language-neutral wire vectors and independently reviewed expected outcomes shared by Rust and Python tests | Test input/evidence | Track reviewed cases, provenance, exact bytes, and direction-specific expected outcomes; never auto-regenerate expected results from the implementation | Test-only; not loaded at runtime |
| Crate-local tests/ | Rust Crate Maintainer | Rust crate unit/integration tests and Rust-only harness fixtures | Test source / local fixture | Track authored tests and minimal Rust-only fixtures; consume shared vectors by reference, do not copy them | Test-only |
| Crate-local tests/fixtures/ (future) | Rust Crate Maintainer (future) | Rust-only harness setup data; not an independent protocol oracle | Test fixture | Track only when small, stable, and not derivable; generated data stays under target/ | Test-only |
| benches/ (future) | Performance Engineering owner (future) | Production-engine benchmarks | Benchmark source | Track code/methodology; not transient output | Benchmark-only |
| experiments/poc/rust/, experiments/poc/go/ | POC Maintainers | Standalone feasibility implementations | Experimental source | Track POC source/manifests | Prohibited |
| experiments/poc/fixtures/ | POC Fixture owner | POC-only source fixtures such as demo.proto | Experimental input | Track source; ignore generated DescriptorSet | Prohibited |
| tools/ | Developer Tooling owner | Maintainer validation, audit, generation utilities | Developer tooling source | Track source and pinned dependencies | No runtime dependency |
| scripts/ (future) | Developer Tooling owner (future) | Reproducible developer/CI entry points | Developer tooling source | Track scripts and document side effects | No runtime dependency |
| .github/ | Release / CI Maintainers | Release/CI maintainers — repository automation, issue/PR templates, security and contribution configuration | Repository automation/configuration | Track reviewed configuration; scope each child directory by function | No runtime dependency |
| .github/workflows/ | Release / CI Maintainers | Release/CI maintainers — CI, validation, packaging, release automation | Automation source | Track workflows; pin actions and toolchains according to the applicable reproducibility tier | CI/release only |
| .cargo/ (future) | Build / Toolchain owner (future) | Shared Cargo configuration | Build configuration | Track reviewed configuration | Build-time only |
| Root Cargo.toml, Cargo.lock, rust-toolchain.toml, rustfmt.toml, deny.toml | Build / Toolchain owner | Rust workspace/toolchain policy | Build/tool configuration | Track pinned or governed configuration | Build-time only |
| Root pyproject.toml, uv.lock, noxfile.py | Repository Maintainers | Developer task environment only | Build/tool configuration | Track metadata and lockfile | Build/test-time only |
| target/, .venv/, dist/, build/, caches | Build System owner | Compiler, environment, packaging scratch output | Build artifact/cache | Ignore; regenerate | No |
| results/, benchmark output, temporary profiles | Test / Benchmark Run owner | Run-specific measurement output | Transient evidence | Do not commit by default; publish CI artifacts with run/commit/environment metadata | No |
| Generated DescriptorSets | Schema Generation owner | Serialized descriptor data generated from pinned Schema sources | Generated runtime input | Ignore by default; commit only with documented need and approval | Supplied as runtime input bytes; not compiled into the package |
| Generated implementation code (if any) | Owning implementation area | Generated source required to implement the generic engine, not protocol-specific models | Generated source | Ignore by default; commit only with documented need and approval | Compile only after explicit architecture approval |
| Wheel and sdist files | Release Engineering owner | Python distribution outputs | Release/build artifact | Do not commit to source tree; publish versioned artifacts | Installed by consumers |
| Root README.md | Repository Maintainers | Repository entry point and navigation | Documentation index | Track; link to canonical indexes and owner documents | No |
| .gitignore | Repository Maintainers | Ignore rules for generated/build/transient artifacts | Repository configuration | Track; keep aligned with the artifact policy and actual generated paths | No |

### 2.1 Engineering and publication boundary

Use the [engineering register](../README.md) to locate canonical English sources and the [publication catalogue](../../publications/README.md) for reader editions. The [dependency register](../../archive/9db1eaff/README.md) records the old paths and review baselines. Historical paths in §3.5 belong to their own revisions.

Changing a design does not revise a historical publication. Each edition cites its accepted scope, commit, alternatives, evidence and exclusions. Corrections to a definition require an engineering decision. Preserve superseded text, data and counterexamples. Keep previous translations as evidence until their distinct information has been accounted for. Never infer current status from a historical translation.

## 3. Source, generated, reference, and evidence rules

### 3.1 Pinned Schema source

Use [examples](../../../examples/README.md) for author-facing Jiesheng source. Compare the exact tracked sources with an independent rebuild before accepting an update. Generated Python and descriptors remain build products.

- tests/fixtures/upstream/NAS/ and tests/fixtures/upstream/NEWNAS/ contain repository-local source snapshots.
- Each snapshot records upstream repository, exact commit, source path, Schema/protocol version, registry generation, included dependencies, and relevant notices.
- Refresh only from an exact source commit. Record old/new hashes and compatibility impact in the same change.
- Never refresh from a moving branch or silently alter protocol semantics to accommodate the engine.
- Schema source snapshots are distinct from DescriptorSet binaries generated from them.

### 3.2 Generated DescriptorSets and code

Keep four artifacts and stages distinct:

1. **Schema source:** tracked `.proto` files under `examples/<protocol>/`, bound to the accepted mapping and pinned inputs.
2. **Generation:** an external preparation step. A separately versioned and pinned `protoc` toolchain (including plugins and include roots) turns the source into a serialized `FileDescriptorSet`. The production Codec library does not invoke `protoc` and does not generate DescriptorSets during `Load`.
3. **Generated output:** local and CI generation output is transient and is written under the ignored repository-root `target/schema/<snapshot-id>/` directory. It is never a source-of-truth location. CI may upload it as a run-scoped artifact for diagnosis; it must record the commit, source snapshot identity, generator version, command, include roots, and SHA-256. Do not commit this output by default.
4. **Runtime input:** the caller supplies the serialized DescriptorSet bytes to the Python public API. The Python layer passes those bytes to Rust Core. Rust Core parses and validates the bytes in memory. Core does not resolve paths, read files, invoke external tools, or fetch schemas. A Python convenience function that reads a file, if later approved, remains an I/O adapter and must pass the resulting bytes through the same Load contract.

The initial production boundary is therefore:

`pinned .proto source → pinned external generation → caller-owned DescriptorSet bytes → Python Load facade → Rust Core Load`.

The library does not accept a schema directory as an implicit source of truth, and it does not silently regenerate missing DescriptorSets. Callers may prepare the bytes with their own build pipeline and choose their own storage/distribution mechanism.

- The DescriptorSet is a runtime input, not a compiled-in protocol-specific code artifact. Do not generate NAS/PFCP-specific Rust or Python model code into the package as part of this pipeline. Generated code needed internally to implement the Protobuf Descriptor format is a separate implementation dependency and is not generated from a protocol snapshot.
- Record generation command, include roots, generator/plugin versions, source commit, and input hashes in the generation manifest or CI report.
- Generated DescriptorSets and generated code are ignored by default. Tracking one requires a concrete consumer/reproducibility justification, owner approval, and a documented update/drift policy.
- The `schema-check` workflow runs on every pull request that changes `examples/**`, `tests/fixtures/upstream/**`, `tests/fixtures/language/**`, the generator lock/configuration, or generation scripts. It verifies pinned source provenance, generates into `target/schema/<snapshot-id>/`, validates generation success, runs the same generation twice in clean output directories and compares SHA-256 hashes to prove deterministic output for the pinned inputs/toolchain, and publishes a run-scoped artifact when useful. It does not claim a byte-for-byte drift comparison against a checked-in DescriptorSet unless an approved checked-in baseline exists.
- If an approved DescriptorSet baseline is introduced later, CI must regenerate it and compare bytes or hashes on every change to its source, generator, or generation configuration.
- Never hand-edit generated files. Fix the source or generator.
- A POC DescriptorSet belongs only to its POC fixtures and cannot be reused as a production Schema artifact.

### 3.3 Golden vectors and test fixtures

**One canonical oracle, multiple test consumers.** Rust and Python must consume the same language-neutral vector corpus. They must not maintain separate copies of protocol wire inputs or expected protocol outcomes.

- Canonical cross-language vectors belong under `tests/vectors/<protocol>/<message>/<case-id>/`. Batches 01a and 01b use the [v1 decision](#vector-v1) for unmetered primitives under `common/`. [SHA256SUMS](../../../tests/vectors/SHA256SUMS) binds the exact case bytes with LF endings from [.gitattributes](../../../.gitattributes). Keep the independent inventory digest in the [admission check](../../../tools/check_vectors.py) tied to the reviewed PR record.
- A vector case must identify its protocol/message, stable case ID, source standard clause or independently reviewed contract, exact Schema snapshot identity/hash where applicable, and relevant generation provenance. Keep raw wire bytes exact and immutable.
- Keep Decode and Encode assertions directionally independent. A Decode case supplies wire input and independently authored expected field identity, presence, typed value, and consumed boundary (or an explicitly expected error). An Encode case supplies a semantic input and independently authored expected wire bytes (or an explicitly expected error). A Decode→Encode round trip is supplementary only; it is not a substitute for either directional oracle.
- Expected outcomes must be derived from normative protocol/contract evidence and independently reviewed. Never generate or refresh expected outcomes by running the implementation under test, the historical Go baseline, or a round-trip test. A vector change requires its evidence and review record.
- The physical manifest/serialization format must reuse the generic Codec's approved language-neutral value model. Do not invent a second semantic type system in the repository-architecture document.
- Python-specific fixtures belong under `tests/python/fixtures/`; Rust-only fixtures belong under the owning crate's `tests/fixtures/`. These are harness/setup data only. They must not duplicate shared protocol vectors or serve as an independent protocol oracle.
- Both language test suites read shared vectors from `tests/vectors/` without copying or mutating them. Test runners may materialize temporary derived files under ignored `target/`.
- POC-only inputs remain under `experiments/poc/fixtures/`. Promoting a POC input requires a separate reviewed change that establishes normative provenance and independently authored expected outcomes; do not symlink or silently reuse POC artifacts as production conformance vectors.
- Production packages must not load repository test vectors or test fixtures at runtime.

<a id="vector-v1"></a>
#### 3.3.1 Independent vector format v1 · batch 00 decision (#11, #12, #59)

Choose one UTF-8 JSON object in `case.json` per case, without BOM or duplicate keys. One operation and one expected outcome per file. Hash the exact reviewed bytes with SHA-256 in the evidence record. No self-hash. This version describes the test envelope only. Interpret values by the [value bridge](../language/semantic-contracts.md#value-bridge), errors by the [fault contract](../language/semantic-contracts.md#fault-contract) and resources by the [charge contract](../language/semantic-contracts.md#charge-contract).

| Required member | Contents |
|---|---|
| `version`, `id`, `revision`, `operation` | Literal string `1`, stable path-relative case identity, positive decimal revision, one of `primitive`, `load`, `decode`, `encode`. Split opposite directions even for the same example. |
| `basis` | Protocol, message, use, clause or contract link with full revision, derivation and exclusions. For a mutation include the parent digest and the exact changed bytes or assertion. |
| `binding` | Root, direction, policy, cost revision, input extent and unit, eight named limits in contract units, and Schema and descriptor identities. Record source digests, imports in order, compiler, flags, generation recipe and output digests. Use explicit null for inapplicable Schema identities in primitive cases. Keep the fixture family pinned. Include `scenario` as defined below, null when inapplicable. |
| `input` | Primitive operation, starting image, span, arguments and initial state, or exact Load descriptor input and prior generation, or raw Decode wire, or independently supplied Encode X and H. Never derive one direction from the other. |
| `expect` | Exactly one of `ok` or `error`. Success gives the primitive return and post-state, admitted inventory and generation relation, Decode X/K/R with endpoint unit, or exact Encode wire and meaningful extent. Failure gives the first contract error with stage, phase, class, code, owner, path, rule, ordinal, coordinate and denied dimension where applicable. Record unchanged or restored state and zero publication on terminal failure. |
| `trace` | Ordered reference events with use and occurrence, demand, decision, holds, usage and high-water after each step. Include recovery, settlement, rollback and publication. Keep the denied event separate from the paid prefix. An isolated unmetered primitive may use an empty array. |

Write octets as even-length lowercase hex without separators, including empty bytes as the empty string. Give bit strings their logical length. Use canonical decimal strings for integers, including IDs that are numbers, without a plus sign, leading zeroes or negative zero. Use JSON booleans for booleans. Keep offsets absolute in the specified unit with the origin identified. Use null for no coordinate, never for bit 0. Object order carries no meaning. Use arrays for ordered fields, list elements, traces, diagnostics and source occurrences.

At each typed slot record the stable field number and use path, presence, and the value governed by its declaration. An absent slot has no value member. Preserve selected arm identity, present zero, an empty record and an empty list separately where representable. Keep assertions in H distinct from X and reception facts in R. Reject unknown versions, extra or missing members, incompatible branches, unresolved identities, noncanonical values and stale digests as corpus errors before calling the Codec. A deliberately invalid Codec input must still have a valid envelope.

For generated Load inputs reference the locked generation recipe and exact output digest. Record nonoverlapping edits by zero-based offset in the original image, in ascending order. Check the old bytes before substitution. Reconstruct the edited image from these original spans and their replacements, then check the final digest before calling Load. Keep generated descriptors transient under §3.2. A digest mismatch is a setup failure, even when the intended test expects rejection.

**First corpus boundary.** The following closed records specify the batch 01 scalar, coordinate and budget cases. All listed keys are required. Use null only for an inapplicable slot. Extend the operation-specific records by review before admitting other shapes. Do not supply arbitrary extension keys or use a case ID to choose behavior.

| Record | Members and interpretation |
|---|---|
| Provenance and binding | `basis` has `protocol, message, use, source, revision, derivation, exclusions, mutation`. Use a pinned contract for generic primitives. A non-null mutation has `parentDigest, change`. `binding` has `root, direction, policy, costRevision, extent, unit, limits, schema, descriptor, scenario, metered`. The Boolean `metered` distinguishes isolated unmetered wire operations from cost-revision checks. Use null for primitive schema and descriptor. Use zero-based event ordinals and occurrence indices within the test record. Preserve contract-defined physical ordinals separately in the path. Each budget vector names all eight §7.1 keys with zeroes for unused dimensions. |
| Primitive request | `input` has `initial, actions`. The state has `image, mask, cursor, end, usage, holds, live, peaks`. Image and mask use octets, cursor and exclusive end use bits. Keep the physical extent separate. Usage, holds, live and peaks are vectors. Supply ordered actions with `op, start, width, value, octet, bitNumberLSB, demand`. `read` and `write` use zero-based start and width in bits. The latter adds the value. For this first set fix unsigned MSB-first bit fields and big-endian aligned multi-octet integers. Resolve other orders separately before adding cases. `coordinate` uses one-based octet and bit number. `precharge` takes a demand vector. Unused arguments are null. |
| Outcome | `expect.ok` has `returns, state` with ordered action results and the complete final state. Return unsigned decimal strings for reads and absolute bit positions, null for a successful write or precharge. Alternatively `expect.error` has `stage, phase, class, code, owner, path, rule, ordinal, bit, dimension, state, published`. Use false for published. Keep applicable contract facts, including the post-undo state. Use null for an absent coordinate or dimension. |
| Reference event | Every `trace` entry has `phase, use, occurrence, path, ordinal, op, bit, demand, decision, dimension, state`. Identify equal-cursor events separately by path and ordinal. For a metered event include the full demand, decision and resulting state. Include the denied event with its unchanged ledger. Check first charge, later refusal and already paid cleanup separately. |

**First-touch coverage.** Start every metered wire case at call entry with empty input and output coverage and zero consumed and written octets. Reconstruct each prefix by replaying the ordered actions against one physical buffer identity per direction. Compute new octets from absolute spans and prior paid marks. A wire action takes no caller-supplied demand. Charge its work again on a retry but count a previously paid octet only once, including after rollback. A denied transfer adds no mark. Never infer coverage from the cursor, write mask or usage count. In the independent derivation record the resulting input and output octet sets at each metered event. Reject a case that starts mid-call without the prefix. An isolated precharge arithmetic case may take explicit demand and counters because it makes no wire access.

For example, with a two-octet input, one octet allowed and sufficient steps, reading bit 0 after a paid peek at bit 0 succeeds. Reading bit 0 after a paid peek at bit 8 fails on new input coverage. Both histories can have cursor 0 and one octet consumed. This is a primitive accounting example with independent probe offsets, not a new layout operation. It exercises the [§7.2 control](../language/semantic-contracts.md#charge-contract). Represent the initial non-advancing access as `peek` with the same arguments and return as `read`. Include an ordered prefix for each history. The peek leaves the cursor fixed.

Keep malformed envelopes distinct from valid cases that deliberately ask to write 8 into three bits or overflow an address. Rust checks private primitive state and traces. Python validates the same corpus and compares only public observations of applicable operations. Parsing a primitive case confers no execution coverage. Never expose private bookkeeping to make a public test pass.

<a id="delegate-scenario"></a>
**C10 · Independent response input for batch 05c.** For a delegated case require `binding.scenario` with `revision, digest, replies`. Hash the exact UTF-8 byte span of the embedded replies array, including brackets and internal whitespace, with SHA-256 in lowercase hex. Cite the independently reviewed derivation in basis. Verify both the reply digest and the separately approved full-case digest before execution. Each entry has `use, occurrence, ordinal, operation, replyType, payload, extent, unit, reportedUsage, evidence`. Match an actual request to its indexed site and invocation in order. Fix the type, payload, returned extent and raw usage evidence independently of the expected outcome. No test driver may read expect or trace to create replies or inject a verdict on verifiability. Use the admitted delegate contract to evaluate the evidence. Keep this arrangement in the test harness, outside the public API.

Reject an unresolved source, digest mismatch or duplicate site key as a setup error. Preserve deliberately short, wrong-type and unverifiable replies as valid stimuli. Fail the test on unexpected, repeated or out-of-order calls. Leave replies unused when admission denies a call and compare the actual invocation count to the independent trace. Before accepting 05c cases, review the concrete reply payload and evidence encoding against the chosen interface revision.

Apply the [settlement control](../runtime/rust-runtime.md#delegate-settlement) in both directions with 4 steps paid, handoff 1 and child hold 3. At cap 7 require zero calls and 4 spent. At cap 8 require one call. A short reply with verifiable usage 2 costs 7 in total and releases 1. With unverifiable usage mark 8 as an upper bound. Neither failure publishes. Vary type independently of extent. Compare the physical peak separately and preserve paid work on later ancestor failure.

**First review set.** Use WIRE-001–009 and 012–016 for bit order, edges, full width, overflow and coordinates. Split WIRE-010/011 by primitive and admission scope. Check WIRE-020 after validation. Carry WIRE-017–019 to Load and complete frame tests. For B2, derive the high three bits from 101 and the low five from 10010. Independently compose A3 from 5 and 3 for RV-01. Include the rejected high value 8 with an unchanged writer. Pin parent versus tighter child limits before choosing a truncation code. For Packet keep the 18-octet receive case distinct from the 12-octet send case and its four refusal or staging cuts. See the [claim bindings](../verification/traceability/TRACEABILITY.md#rust-binding).

The case author supplies the derivation before observing the implementation. A reviewer independent of both the case and the affected implementation recomputes bytes, boundaries, outcome and charges from the cited source. Record reviewer, reviewed digest, decision and revision in the PR evidence. A maintainer checks both consumers against the same bytes and malformed envelopes. Any changed expectation needs a new revision, prior digest, reason and fresh review. Preserve discrepancies for adjudication. Do not refresh a golden result to make a test pass. See [PR #62](https://github.com/odango-chan/jiesheng-codec/pull/62) for the separate review of the first seven records. [PR #64](https://github.com/odango-chan/jiesheng-codec/pull/64) retains those bytes and adds 15 cases using the same closed v1 shape. A suffix on a WIRE identifier separates directions or bound variants. The source rule remains the original table row. The logical end can exceed physical extent in a truncation or capacity probe. [Rust property tests](../../../rust/crates/jiesheng-core/tests/records/properties.rs) exercise domains and state transitions directly without defining another fixture format.

### 3.4 Project evidence versus external references

- Project-authored analysis, extracted inventories, theorem matrices, Lean inventories, traceability tables, audit reports, review reports, and design-history records are project documentation/evidence. Their canonical home is under docs/, owned by the relevant verification, validation, or design area.
- references/ is reserved for externally authored original material that must be retained as a file (for example, a licensed source document or an immutable upstream artifact). Ordinary external standards and web pages should be cited by stable identifier/URL; do not copy them into the repository without a concrete licensing and retention rationale.
- A project-authored report does not become an external reference merely because it is historical, generated from another source, or used as proof input.
- Historical project evidence remains immutable in meaning: relocation must preserve bytes/content and provenance. Corrections or new conclusions are recorded as a new revision/report, with the original retained in version history or a clearly linked archive.
- During migration, references/ is transitional. Do not add new project-authored material there. Do not delete evidence; move it with Git history where possible and update every inbound link.

### 3.5 Migration record for the former references tree

**Status: completed on 2026-12-28 in Issue #19 / PR #21.** The 69 project-authored Markdown files formerly under `references/formal-verification/` were relocated to their canonical `docs/` owners in one Git-tree migration commit, reusing the original blob objects. Link repairs and owner indexes were updated in the same PR. No evidence was deleted or rewritten. The table below records the source-to-destination mapping used by the completed migration.

| Source path before migration | Canonical destination | Reason / handling |
|---|---|---|
| references/formal-verification/nas-inventory/ | docs/validation/nas/inventory/ | Protocol-specific extracted inventory and schema-field analysis; preserve all numbered records and source traceability |
| references/formal-verification/nas-grammar/ | docs/validation/nas/grammar/ | NAS grammar/rule mapping inputs; preserve the current options/refs/rules/steps split |
| references/formal-verification/LEAN-THEOREM-INVENTORY.md | docs/verification/formal/inventories/ | Formal theorem-assistant inventory |
| references/formal-verification/THEOREM-ASSUMPTION-MATRIX.md | docs/verification/formal/inventories/ | Formal assumptions and theorem coverage evidence |
| references/formal-verification/THEOREM-FAMILY-RECONCILIATION.md | docs/verification/formal/inventories/ | Theorem-family reconciliation evidence |
| references/formal-verification/TRACEABILITY.md | docs/verification/formal/traceability/ | Formal proof/evidence traceability |
| references/formal-verification/AUDIT-*.md and REVIEW-*.md | docs/verification/formal/reviews/ | Dated formal-design audit/review records; retain date and reviewed baseline |
| references/formal-verification/design-history/ | docs/verification/formal/history/ | Superseded formal-model design records; label status as historical/superseded |

The migration PR verifies the source/destination file counts, unchanged blob identity for untouched files, Git rename similarity for files with link-only edits, local link resolution, owner indexes, and retained source provenance. External consumers must use the new canonical paths; no compatibility stubs are retained.

### 3.6 POC boundary

- POC source, fixtures, and run outputs stay under experiments/poc/ or as explicitly identified CI artifacts.
- Production crates and Python packages must not depend on POC modules, manifests, generated outputs, or fixtures.
- POC CI is path-scoped to POC inputs/workflows or manual dispatch. Documentation-only changes do not trigger benchmarks.
- POC results may motivate a production decision, but must be re-evaluated against production requirements and recorded in the relevant design issue.

### 3.7 CI reproducibility tiers

Classify each workflow by the strength of evidence it is allowed to produce. Recording a version after installation is not pinning it.

| Tier | Purpose | Required controls | Permitted claim |
|---|---|---|---|
| P0 — Exploratory | Fast feasibility checks and early comparisons | May use floating hosted runners and tool channels. Must record the commit, runner image/OS, resolved compiler/tool versions, dependency state, commands, and input/output hashes. Clearly label the run non-hermetic. | Directional findings only. Not a reproducible benchmark baseline, release gate, or conformance evidence. |
| P1 — Decision-grade | Performance comparisons or evidence used to select an implementation/architecture | Pin Actions to full commit SHAs; pin exact Go/Rust/protoc versions and plugins; commit Go and Cargo dependency lock state; use locked/frozen dependency resolution; pin the runner/container image (prefer an image digest); record CPU/OS/toolchain/input hashes; repeat runs on controlled equivalent hardware and report dispersion. | Reproducible, reviewable comparison within the declared environment. Hardware variability and measurement uncertainty must still be reported. |
| P2 — Production/release | Required checks and release artifacts | All P1 controls, plus supported-platform matrix, clean build/install verification, artifact provenance and checksums, and release approval. Use immutable action references and immutable toolchain/container identifiers. | Production CI/release evidence for the declared platform matrix. |

**Current POC workflow classification:** `.github/workflows/poc.yml` is explicitly **P0 — Exploratory / non-hermetic**. It currently uses `ubuntu-latest`, apt's current `protobuf-compiler`, Go `1.26.x`, Rust `stable`, and Actions major-version tags (`checkout@v4`, `setup-go@v5`, `upload-artifact@v4`; the Rust toolchain action also uses a moving `stable` channel). The workflow records resolved versions after installation, but that does not make the inputs pinned. The inspected POC tree has no committed `go.sum` or `Cargo.lock`; the Go module pins its direct Protobuf module version and the Rust manifest pins its direct `prost-reflect` version, but transitive resolution is not locked by a committed lockfile.

This is an accepted, bounded exception for exploratory POC runs. Do not describe existing POC results as hermetic or use them as decision-grade performance evidence. Before using a POC result to select the production implementation, publish a cross-language performance claim, or establish a regression baseline, open a separate POC-toolchain hardening change that upgrades the workflow to P1. That change must add and enforce lockfiles, pin exact tools and Actions, pin the execution image, and repeat measurements on controlled equivalent hardware. It must not be folded into this directory-governance PR because Issue #12 explicitly excludes POC behavior changes. Until then, POC runs remain useful for directional feasibility only.

## 4. Git tracking policy

Track authored source, tests, small stable fixtures, documentation, provenance records, lockfiles, reviewed build configuration, pinned Schema snapshots/notices, and independently reviewed golden vectors.

Ignore by default compiler output, target/, virtual environments, caches, temporary profiles, generated DescriptorSets, wheel/sdist build output, benchmark scratch files, and run-specific results/ directories.

The [ignore rules](../../../.gitignore) cover Cargo output, developer environments and Python caches as well as existing POC outputs. Extend them when packaging starts.

A generated-artifact exception requires: a concrete consumer and reason regeneration is insufficient; generator/tool versions and source inputs; an owner and update policy; CI drift validation where feasible; and review approval.

## 5. Dependency boundary

Allowed data/build flow (not a source-code import relationship):
- Pinned .proto Schema sources → separately pinned external Descriptor-generation toolchain → serialized DescriptorSet bytes supplied by the caller → Python Load facade → in-memory Rust Core Load/Descriptor processing → ProfilePlan/Production Codec.
- Local/CI generation output is transient under ignored `target/schema/<snapshot-id>/`; it is not a production source dependency or a checked-in runtime asset by default.

Allowed source-code dependency direction:
- Python public package → Private binding → Rust Core.
- Tests → Public package/Rust crate APIs.
- Benchmarks → Production APIs.
- Developer tools → Source, tests, and pinned inputs.
- POC → POC-only fixtures and dependencies.

Prohibited:
- Production code importing from experiments/, references/, docs/, tests/, benches/, tools/, or scripts/.
- Production runtime depending on developer-local paths, floating external branches, CI artifacts, or generated POC files.
- Promoting POC source to production dependency without a separately reviewed design and migration decision.

This expresses repository ownership, not a new Codec semantic contract. Runtime loading semantics remain owned by the generic Codec design.

## 6. Creation gates for future directories

These are proposals, not instructions to create empty trees:

- python/ and rust/: require acceptance of generic Codec design and repository/package architecture, followed by explicit Owner implementation authorization.
- tests/vectors/: may be created after the vector format and independent-oracle ownership are defined; this does not authorize Runtime implementation.
- benches/: may be created after production API boundaries exist and benchmark methodology is approved. POC benchmarks remain under experiments/poc/.
- tools/ and scripts/: create only when a reproducible maintainer/CI task needs a tracked entry point.
- .cargo/ and root build configuration: create with the first authorized Rust workspace change, not as empty scaffolding.

## 7. Current repository inventory

Historically, at reviewed baseline dev HEAD 15b28be068dee3da6913c2a201cb842faa65d7ea, the top-level structure is organized around .github/, docs/, examples/, experiments/, and references/, with root governance files AGENTS.md, README.md, and .gitignore. The docs tree also contains specialist Agent instruction files; these are operational English-only files, not human-facing bilingual design documents. Area README files are navigation indexes, while examples/README.md is the canonical vendored-Schema provenance register. Production python/, rust/, tests/, benches/, tools/, and scripts/ trees are absent and must remain absent until their gates open.

The existing experiments/poc/fixtures/demo.proto is tracked source. Its generated demo.descriptor.pb is ignored. POC run output under results/ is ignored and may be uploaded as a CI artifact.

In the current layout, [examples](../../../examples/README.md) contains Jiesheng sources. The [upstream register](../../../tests/fixtures/upstream/README.md) identifies the original inputs. The tools directory also hosts the [01a tool bootstrap](../../../tools/rust_ci.sh) and corpus controls. The [workspace](../../../Cargo.toml) excludes the POC. The [relocation inventory](../../archive/9db1eaff/files.tsv) maps each previous file to its current destination.

The earlier [inventory](../../archive/32435381/README.md) predates the first documentation split. Do not infer that an absent future directory should be created.

## 8. Change protocol

Before adding or moving an artifact:
1. Identify its classification and canonical owner.
2. Check whether a canonical owner document already exists.
3. Record provenance and dependency direction.
4. Check whether the destination directory creation gate is open.
5. Update the owner index and dependent docs in the same change.

After the change:
1. Check local links and references.
2. Check engineering dependencies and publication impact. Compare the two languages for a revised edition.
3. Check that no prohibited dependency was introduced.
4. Record exact branch/HEAD, changed paths, commands, results, and NOT RUN items.

This document owns repository artifact placement and tracking policy. It does not own generic Codec semantics, protocol requirements, or formal proof obligations.
