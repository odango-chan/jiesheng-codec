# Repository Architecture — Python Distribution and Rust Engine

**Status:** Proposed repository architecture. This document does not authorize production implementation.  
**Scope:** Source ownership, Python distribution, Rust workspace, binding boundary, tests, tooling, and CI.  
**Normative Codec semantics:** `../generic-codec/semantic-contracts.md`. This document must not redefine them.

## 1. Product and runtime boundary

Jiesheng Codec is delivered to application developers as a cross-platform Python library. Rust is the implementation language for the generic execution engine, not the public package interface.

The intended distribution is the Python distribution `jiesheng-codec`, imported as `jiesheng_codec`. The public API is Python-first and versioned independently from internal Rust modules. The compiled extension is private (for example, `jiesheng_codec._native`). Users should not need to call PyO3 or Rust APIs directly.

Responsibilities:

| Layer | Owns | Must not own |
|---|---|---|
| Python package | Stable public API, Python typing, ergonomic input/output adapters, Python exceptions, package metadata | A second implementation of wire/layout semantics |
| Rust binding crate | Narrow conversion between Python objects/bytes and the Rust core; exception translation | Protocol-specific branches or a competing Codec model |
| Rust core | Descriptor loading, source validation, CoreSyntax lowering/instantiation, Load/Decode/Encode execution, wire access, resource accounting | Python runtime or Python package policy |
| Schema examples | Pinned protocol source artifacts and provenance | Runtime implementation |
| Tests/vectors | Independent expected fields, boundaries, bytes, errors and resource outcomes | Deriving expected answers from the implementation under test |

The Python facade must remain usable as the stable compatibility boundary if the Rust internal module layout changes. The binding must not expose internal Rust structs as the public Python contract.

## 2. Proposed repository layout

```text
.
├── .github/
│   └── workflows/                 # CI, wheel build, release, docs checks
├── .cargo/                        # Shared Cargo configuration
├── docs/
│   ├── design/
│   │   ├── generic-codec/          # Normative generic Codec engineering design
│   │   └── repository/             # This repository/package/tooling design
│   ├── experiments/poc/            # POC reports and benchmark records
│   ├── validation/                 # NAS, NEWNAS, PFCP and runtime validation
│   └── verification/formal/        # Formal proof plan and proof instructions
├── examples/
│   ├── NAS/                        # Pinned NAS Schema snapshot
│   └── NEWNAS/                     # Pinned NEWNAS Schema snapshot
├── experiments/
│   └── poc/
│       ├── rust/                   # Isolated feasibility-only Rust project
│       ├── go/                     # Isolated Go comparison baseline
│       └── fixtures/               # POC-only descriptor source/artifacts
├── python/
│   └── jiesheng_codec/             # Public Python package
├── rust/
│   └── crates/
│       ├── jiesheng-core/          # Protocol-neutral Codec engine; tests/fixtures/ is Rust-only
│       └── jiesheng-python/        # Private PyO3 extension
├── tests/
│   ├── python/                     # Python API/binding tests
│   │   └── fixtures/               # Python-only harness data; no protocol oracle
│   └── vectors/                    # One canonical language-neutral corpus for all languages
├── benches/                        # Production-engine benchmarks
├── tools/                          # Maintainer validation/generation tools
├── scripts/                        # Reproducible developer/CI entry points
├── references/                     # Transitional; external original materials only after migration
├── Cargo.toml                      # Rust workspace root
├── pyproject.toml                  # Python build metadata and Python tool config
├── rust-toolchain.toml             # Rust toolchain/channel/components
├── rustfmt.toml                    # Rust formatting policy
├── deny.toml                       # Dependency/license/advisory policy
├── noxfile.py                      # Cross-platform unified task entry points
├── uv.lock                         # Pinned Python development-tool environment
└── README.md
```

This is the target layout, not a requirement to create empty production directories immediately. Production source directories are created when the design gate authorizes implementation. Do not restore a root `src/` containing POC code.

## 3. Python package and binary distribution

### 3.1 Public package

Proposed import structure:

```text
python/jiesheng_codec/
├── __init__.py
├── _api.py             # Public Load / Decode / Encode facade
├── _models.py          # Python-facing typed values and result models
├── _errors.py          # Stable Python exception hierarchy
├── _native.pyi         # Private extension typing surface, if needed
└── py.typed
```

The public API should expose the Codec lifecycle and stable typed inputs/results. It should not leak Rust ownership types, lifetimes, internal node identifiers, or PyO3 implementation details. The exact Python value model must be reconciled with the accepted generic semantic contracts before implementation.

### 3.2 Build backend and wheel strategy

Working proposal: use **Maturin + PyO3** for a mixed Python/Rust package. Configure the project root `pyproject.toml` with `python-source = "python"` and the extension module name `jiesheng_codec._native`. The binding crate is selected through the Maturin manifest path.

Build platform wheels in CI for the supported OS/architecture matrix. Initial candidates are Linux x86_64/aarch64, Windows x86_64, and macOS arm64/x86_64. The exact matrix and manylinux baseline must be confirmed against the supported deployment environments.

Evaluate PyO3's stable ABI (`abi3`) to reduce the number of Python-version-specific wheels. Do not enable it until the minimum supported Python version and the required C/Python APIs are fixed. A provisional Python support floor of 3.10 may be evaluated, not treated as frozen.

The release gate must install built wheels in clean environments and run public-API smoke tests. Source-tree tests alone do not prove that the wheel contains the extension and package metadata correctly.

### 3.3 Public API contract

The public API is Python-first. The following is the V1 conceptual contract, not a frozen implementation signature. `ProfileSelector` identifies one profile and its contract version; `MessageSelector` is a stable `MessageKey` used only when dispatch cannot determine the entry from the wire/context. `ReadableBuffer` is restricted by §3.6.

```python
def load(descriptor_set: ReadableBuffer, *, profile: ProfileSelector,
         limits: LoadLimits | None = None) -> Codec: ...

class Codec:
    def close(self) -> None: ...
    def decode(self, data: ReadableBuffer, *,
               context: DecodeContext | None = None,
               message: MessageSelector | None = None,
               limits: DecodeLimits | None = None) -> DecodedMessage: ...
    def encode(self, value: MessageValue, *,
               context: EncodeContext | None = None,
               limits: EncodeLimits | None = None) -> bytes: ...
```

Contract:

1. `load` is the only public loading operation. It consumes caller-supplied serialized DescriptorSet bytes and a typed profile selector. It returns a `Codec` owning one complete immutable ProfilePlan. It never returns CoreSyntax IR or a partially loaded object.
2. Decode uses the ProfilePlan DispatchTable when the wire and supplied context identify exactly one message. `message` is an explicit out-of-band selector only when the selected profile requires it. If selection is missing or ambiguous, Decode raises a typed error; it never guesses.
3. Encode receives a `MessageValue` carrying its stable message identity. It returns complete immutable bytes only after successful execution. Partial output is never success.
4. `DecodedMessage` contains the `MessageValue`, exact consumed `BitCount`, and contractually retained information. Octet-aligned profiles derive consumed octets without rounding. Trailing input is not silently discarded; the consumed boundary remains observable.
5. `MessageValue` is an immutable protocol-neutral value tree. Message/field identities are stable keys, not display names. It preserves Absent versus Present(default), Choice/OneOf branch, repeated order, and opaque/unknown data where required by the profile.
6. `DecodeContext` and `EncodeContext` are typed fact containers, not arbitrary string-to-object maps. They may be omitted only if all required facts are available from the plan and current message. Missing caller facts produce a typed error before use.
7. Limit objects are typed and dimensioned. Their units and enforcement stages follow the normative ResourceSpec. Exact defaults and final Python class layout remain open until the generic type/value/resource contracts are accepted.

The abstract type/value vocabulary belongs to [the proposed generic type and encoding-rule design in PR #18](https://github.com/odango-chan/jiesheng-codec/pull/18) when accepted. Presence, identity, ProfilePlan, and execution observations belong to [semantic contracts](../generic-codec/semantic-contracts.md). This document defines only the Python boundary and must not create a second value algebra.

### 3.4 Python values and conversion

A plain nested `dict[str, object]` is not the normative value model: names can collide across scopes, and ordinary dictionaries cannot express all identity, presence, branch, and retained-data distinctions.

| Boundary object | Python form | Rust Core form | Required conversion |
|---|---|---|---|
| Message identity | immutable `MessageKey` | typed `MessageId` / entry key | Preserve source/profile identity; never resolve by display name alone |
| Field identity | immutable `FieldKey` | typed `FieldId` | Preserve declaring message, field number, provenance |
| Scalar | validated scalar or immutable wrapper | closed `Value` variant | Check signedness, width, enum domain and constraints; no narrowing |
| Presence | explicit `Absent` / `Present(value)` | `Presence<Value>` | Never infer absence from zero, false, empty bytes or default |
| Choice | explicit branch and value | typed branch identity and value | Preserve branch even when alternatives share a value type |
| Repetition | ordered immutable sequence | ordered `Vec<Value>` | Preserve order and occurrence identity |
| Bytes/opaque | immutable `bytes` | owned byte buffer | Preserve exact bytes and retention policy |
| Context fact | typed key/value/knowledge | typed fact key and `Knowledge<Value>` | Preserve Known, KnownAbsent, NotYetAvailable, ExternalInputMissing, Contradictory |
| Decode observation | `DecodedMessage` | result + consumed boundary + retained map | Preserve exact bit boundary and retained data |
| Limits | typed limit object | typed ResourceSpec limits | Validate units and ranges before execution |

Final Python class names and the use of built-in scalar leaves versus immutable wrappers are not frozen here. The accepted abstract type/value design must decide them once. Conversion must be bijective over the supported public value domain: no identity, presence, branch, order, integer range, or retained bytes may be lost.

Python objects are converted while holding the GIL. Rust worker code must not access Python objects after GIL release. The Core receives owned values/buffers for execution and never stores borrowed Python references in ProfilePlan or CallState.

### 3.5 Codec ownership and lifetime

- The Python `Codec` wrapper owns a Rust handle to immutable `Arc<ProfilePlan>`.
- ProfilePlan owns normalized nodes, dispatch/message tables, field/rule metadata, provenance, and any raw unknown-option data required by the accepted SourceContract.
- ProfilePlan never stores a borrowed pointer into the caller's DescriptorSet. It may retain the digest and minimal owned source fragments needed for audit/diagnostics.
- Each Decode/Encode pins or clones the plan handle and creates a fresh Rust `CallState`. Cursor, facts, repeat index, output, temporary values, and budget usage are call-local.
- No mutable state lives on Codec or ProfilePlan. One call cannot change another call's behavior.
- Releasing the last Python Codec reference releases its handle. An in-flight native call keeps its own handle, so the plan is dropped only after the last call completes.
- V1 has no process-global ProfilePlan cache. Repeated calls on one Codec reuse its plan. Loading the same DescriptorSet twice may create independent plans. Cross-instance deduplication is deferred.

A future shared cache requires a complete key: DescriptorSet digest, SourceContract version, profile identity/version, registry/options, and semantic/runtime compatibility. Entries are immutable; eviction cannot invalidate live Codec objects; concurrent initialization/failure publication must be deterministic. File name, protocol name, or partial digest is not a valid key.

### 3.6 Buffers, copies, and resource limits

V1 accepts:
- `bytes`: immutable storage may be borrowed during a native call while a strong Python reference pins its lifetime.
- `bytearray`: accepted, but copied to Rust-owned memory before releasing the GIL.
- `memoryview`: accepted only if one-dimensional, byte-sized and C-contiguous; copied before GIL release. Reject non-contiguous, multi-dimensional or non-byte views.
- Other buffer exporters: deferred pending a separate lifetime/interoperability review.

| Operation | V1 behavior |
|---|---|
| Load from `bytes` | May borrow during parsing; plan owns all retained data |
| Load from mutable input | Copy before native execution |
| Decode from `bytes` | Borrow for the call; never retain the borrow |
| Decode from `bytearray` / `memoryview` | Copy before GIL release to prevent mutation races |
| Python value → Rust value | Convert to Rust-owned typed values; copy byte leaves |
| Rust Decode result → Python | Build Python-owned immutable values; copy retained byte leaves |
| Rust Encode output → Python `bytes` | One final copy/ownership conversion; no partial output escapes |

This is not a zero-copy API promise. Any later zero-copy path must specify pinning, mutability, aliasing, lifetime, alignment and thread-safety before implementation.

Load/Decode/Encode limits must cover at least descriptor/input/output bytes or bits, descriptor graph/message/field counts, normalized plan-node count, nesting depth, retained unknown/payload bytes, repeated-item count, and ResourceSpec-defined work/allocation budgets. Units and checked arithmetic are mandatory. Numeric defaults, maxima and error precedence belong to ResourceSpec and are not invented here. Reject over-limit work before unbounded allocation/traversal.

### 3.7 Stable Python errors

Rust module paths, debug strings and internal node identifiers are not public API.

| Python exception | Meaning |
|---|---|
| `CodecError` | Base class for contract-visible failures |
| `ClosedCodecError` | Method called after the Codec has been closed |
| `LoadError` | Load cannot produce a valid ProfilePlan |
| `InvalidDescriptorError` | Malformed/contradictory Descriptor or SourceContract |
| `UnsupportedFeatureError` | Required construct/metadata outside supported profile |
| `IncompatibleProfileError` | Profile/version/registry incompatibility |
| `DecodeError` | Receive-side execution failure |
| `TruncatedInputError` | Required data missing within active boundary |
| `InvalidWireValueError` | Input violates selected profile's wire rules |
| `InvalidLengthError` | Invalid length/count or boundary overrun |
| `InvalidDiscriminatorError` | No unique permitted branch/message |
| `EncodeError` | Send-side execution failure |
| `InvalidValueError` | Value outside send-admissible domain |
| `MissingContextError` | Required typed caller fact unavailable |
| `ResourceLimitError` | Declared resource ceiling reached |
| `InternalCodecError` | Unexpected internal failure contained at FFI boundary |

The final inheritance tree may share subclasses, but stage and semantic category remain queryable. Where applicable, stable attributes include stage, category, message key, field/instance path, source location, bit offset, limit name, observed amount and permitted amount. Unknown attributes are omitted, not fabricated.

Python argument-shape/type errors use `TypeError`; caller-supplied invalid scalar/limit arguments detected before Codec execution may use `ValueError`. Once a well-shaped request enters Codec semantics, use the Codec hierarchy. Rust panics must never unwind across FFI. Do not expose Rust backtraces, pointers, internal addresses or unstable module paths by default.

### 3.8 Concurrency and GIL

- One Codec instance is safe for concurrent Decode, concurrent Encode, and mixed Decode/Encode calls with independent inputs, contexts and values. ProfilePlan is immutable and shared; CallState is never shared.
- Separate Codec instances share no mutable message state, cursor, context, output buffer or call budget.
- Validate/convert Python objects with the GIL held. Release the GIL only around pure Rust Load/Decode/Encode execution. Reacquire it before creating Python results/exceptions.
- Never invoke Python callbacks, logging hooks, custom converters or user methods while the GIL is released.
- Copy mutable input before GIL release. Borrow immutable `bytes` only while its owning Python reference is pinned for the whole native call.
- Rust objects shared across threads must satisfy `Send + Sync`. Interior mutability must be call-local or separately synchronized, with evidence that it does not change semantic observations.
- V1 does not promise cancellation. Resource budgets and bounded operations define termination; interruption must not leave shared state partially mutated.
- This policy allows independent native work without GIL serialization; it does not promise parallel Python bytecode execution.

### 3.9 Load / Decode / Encode data flow

The binding is an adapter, not a second engine. The three operations share one immutable plan and create isolated per-call state:

```mermaid
sequenceDiagram
    participant App as Python application
    participant API as Python facade
    participant FFI as Private PyO3 binding
    participant Core as Rust generic Core
    App->>API: load(DescriptorSet bytes, profile, limits)
    API->>FFI: validate Python arguments
    FFI->>FFI: pin immutable bytes or copy mutable buffer
    FFI->>Core: load(source bytes, typed contract, limits)
    Core->>Core: parse; validate; lower; instantiate ProfilePlan
    Core-->>FFI: Arc<ProfilePlan> or LoadError
    FFI-->>API: Codec handle or mapped exception
    Note over API,Core: Codec owns immutable ProfilePlan
    App->>API: codec.decode(input, context, selector)
    API->>FFI: convert context; validate/copy buffer
    FFI->>Core: decode(plan, input, context, limits)
    Core->>Core: fresh CallState; execute DecSpec
    Core-->>FFI: MessageValue + consumed BitCount + retained data
    FFI-->>API: DecodedMessage or mapped exception
    App->>API: codec.encode(MessageValue, context)
    API->>FFI: convert typed value/context
    FFI->>Core: encode(plan, value, context, limits)
    Core->>Core: fresh CallState; execute EncSpec
    Core-->>FFI: complete output or EncodeError
    FFI-->>API: immutable Python bytes or mapped exception
```

The application never sees ProfilePlan, CallState, Rust lifetimes, PyO3 handles or internal node IDs. Decode/Encode semantics remain owned by the generic design, not this conversion diagram.

### 3.10 Public compatibility policy

- The supported import is `jiesheng_codec`; the compiled module name `jiesheng_codec._native` is private. Users must not import or depend on private extension symbols.
- The Python facade, public value/context/limit types, documented exception classes, and documented result fields form the compatibility surface. Rust crate names, structs, enums, lifetimes, node IDs, and module layout do not.
- Follow semantic versioning for the Python distribution. Additive optional parameters and new documented result metadata may be minor changes. Removing/renaming public symbols, changing accepted value meaning, changing exception categories, or changing default behavior incompatibly requires a major release and migration notes.
- Bug fixes must not silently broaden Decode acceptance or alter Encode output where the selected profile contract makes the representation observable. Profile-specific acceptance/versioning is separate from the Python package version.
- Descriptor/SourceContract/profile versions are validated by Load. A Python package upgrade does not silently rewrite or upgrade caller-supplied DescriptorSet bytes.
- The minimum Python version, `abi3` decision, and wheel platform matrix remain open packaging decisions in §9; they do not change the boundary rules above.

### 3.11 Contract test requirements

Tests run against the installed wheel (and may additionally run against an editable install). They must not import Rust Core internals from Python tests.

| Test family | Required observations |
|---|---|
| Public API | Imports, signatures, typing metadata, documented result fields and exception classes match the public contract |
| Value conversion | Identity, presence/default, Choice branch, repeated order, integer bounds and retained bytes survive Python↔Rust conversion |
| Buffer behavior | bytes borrowing lifetime; bytearray/memoryview copying; rejection of unsupported/non-contiguous views; mutation cannot race native Decode |
| Lifetime | Codec close is idempotent; context-manager exit closes; closed calls fail; in-flight calls retain the plan; dropping the last reference releases it |
| Concurrency | Same-instance and separate-instance parallel calls; Decode/Encode mix; no CallState leakage; close racing with call start has the specified linearization |
| GIL | A long native call does not hold the GIL for its full execution; no Python callback runs in released-GIL code |
| Errors | Rust error categories map to stable Python classes and attributes; no partial Encode output; no panic crosses FFI |
| Resources | Every configured limit is enforced at its declared stage and unit; over-limit inputs fail before unbounded allocation |
| Packaging | Clean-environment wheel install, import, native module loading, platform tag and public API smoke tests |

A test may assert performance only when it records a reproducible benchmark setup and measured result. This design makes no throughput, latency, or zero-copy claim.

## 4. Rust workspace and binding boundary

Use a Cargo workspace at the repository root, with production crates below `rust/crates/`.

### 4.1 Initial crate split

Start with two crates only:

- `jiesheng-core`: protocol-neutral implementation. Internal modules may be divided by semantic responsibility (descriptor/source contract, syntax/plan, wire, execution, errors, resources) without making each module a crate.
- `jiesheng-python`: PyO3 module that depends on `jiesheng-core` and exposes a narrow private extension to Python.

Do not pre-create separate crates for every constructor, protocol, wire primitive, or descriptor component. Split crates only when dependency direction, independent reuse, compilation cost, or ownership boundaries demonstrate a concrete need.

### 4.2 Dependency direction

```text
Python public facade
        │
        ▼
Private PyO3 extension (jiesheng-python)
        │
        ▼
Protocol-neutral Rust core (jiesheng-core)
        │
        ▼
Descriptor / Schema / CoreSyntax / Wire / Runtime internals
```

The Rust core must not depend on Python. The Python binding must not contain protocol-specific NAS/PFCP logic. Protocol support is data-driven through pinned Schema/Descriptor inputs and generic contracts.

### 4.3 Protobuf handling

The repository uses Protobuf as the Schema/model representation. It is not the NAS/PFCP wire format. Descriptor parsing, unknown-option retention, option interpretation, and conversion into CoreSyntax are generic engine responsibilities.

The exact Rust Protobuf stack (for example, `prost` plus `prost-reflect`, or another Descriptor-preserving implementation) remains a design decision. It must be selected using the requirements for custom options, unknown fields/options, source locations, deterministic loading, and Python value interoperability. The feasibility POC's dependency choice is not automatically the production choice.

The runtime-facing Descriptor contract is:

- The Python `Load` facade accepts caller-supplied serialized DescriptorSet bytes and passes them to Rust Core.
- Rust Core parses and validates those bytes in memory. Its core contract does not accept filesystem paths and does not perform file I/O or invoke a generator.
- File acquisition, Schema generation, generated-output placement, provenance, and retention are governed exclusively by [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.2.
- DescriptorSet is structured Schema data consumed by the generic engine. It is not NAS/PFCP-specific generated application code. Any generated implementation-code exception is governed by the ownership policy and requires separate approval.

## 5. Test and benchmark layout

- Rust unit and integration tests are colocated with the owning Rust crate.
- Python tests under `tests/python/` validate the installed/editable public package, packaging, and binding boundary. They must not import Rust internals directly.
- The canonical cross-language vector corpus, language-local harness fixtures, provenance, independent Decode/Encode oracles, POC-fixture promotion, and test-data Git policy are governed exclusively by [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.3. The vector file format remains a separate prerequisite decision; this document does not define it.
- Production benchmarks belong under `benches/` after the production API boundary and benchmark method are approved. Measure Load separately from warm Decode and Encode.
- POC measurements remain feasibility evidence only. They are not production benchmarks or conformance evidence.

The directory-ownership document is the sole authority for whether generated DescriptorSets, wheels, build output, benchmark scratch output, and test fixtures are tracked or ignored. This architecture document does not restate those Git policies.

## 6. Static tooling and configuration

Keep tool configuration discoverable at the repository root and avoid multiple competing configurations.

| Area | Proposed tool/config | Gate |
|---|---|---|
| Rust formatting | `rustfmt`, root `rustfmt.toml` | `cargo fmt --check` |
| Rust lint | Clippy, workspace lint policy in `Cargo.toml` | `cargo clippy --workspace --all-targets -- -D warnings` |
| Rust dependency/security | `cargo-deny`, `deny.toml`; advisory audit | CI |
| Python formatting/lint | Ruff in `pyproject.toml` | `ruff format --check`, `ruff check` |
| Python typing | Pyright in `pyproject.toml` | strict checks for public package |
| Python tests | pytest and coverage in `pyproject.toml` | unit + package API tests |
| Package build | Maturin | build wheel and install-wheel smoke test |
| Markdown | markdownlint-cli2 | docs lint |
| Spelling | typos with a small explicit project dictionary | CI |
| Workflow syntax | actionlint | CI |
| Protobuf | pinned `protoc` and generation scripts | generated drift/provenance check |
| Unified entry points | `noxfile.py` (run with Nox) | `nox -s fmt lint test package ci` |

Apply the CI reproducibility tiers and controls in [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.7. Use `noxfile.py` as the cross-platform task entry point rather than requiring GNU Make on every developer platform. Pin Python development tools with `uv.lock`. Avoid adding every available checker at once; each tool must have a clear failure class and a documented local command.

## 7. CI design

Separate the workflows by responsibility:

1. **docs-check.yml** — Markdown, spelling, local links, bilingual document parity.
2. **rust-check.yml** — formatting, Clippy, Rust unit/integration tests, dependency policy.
3. **python-check.yml** — Ruff, Pyright, pytest, package metadata checks.
4. **wheel-build.yml** — platform wheel matrix, install built wheel, run Python API smoke tests.
5. **schema-check.yml** — runs on changes to `examples/**`, generator lock/configuration, or generation scripts; validates Schema provenance and generation according to the artifact lifecycle and deterministic-generation requirements in [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.2.
6. **poc.yml** — feasibility experiments only; path-filtered to `experiments/poc/**` and manual dispatch.
7. **release.yml** — tag/release process after Owner approval.

The current POC workflow's reproducibility tier and evidence limits are recorded in [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.7. This architecture document does not upgrade that evidence or authorize POC workflow changes.

The default PR gate should run the relevant deterministic checks without running the POC benchmark on documentation-only changes. Wheel builds should run on supported platforms before a release is considered.

## 8. Branch and change workflow

- `main`: reviewed stable baseline and eventual release source.
- `dev`: long-lived integration branch for repository design, approved implementation work, and cross-component integration.
- Short-lived branches are cut from `dev`; PRs target `dev`.
- Only reviewed release/acceptance PRs move `dev` into `main`.
- Keep the existing `design/rust-generic-codec-20261228` branch for Draft PR #1. GitHub's connected write surface does not provide a safe in-place branch rename; creating `dev` at the exact reviewed commit preserves the PR head and history. Do not delete the old branch while PR #1 references it.
- POC PRs #2 and #4 remain isolated from the production design branch until separately reviewed and dispositioned.

## 9. Decisions still requiring review

1. Minimum Python version and supported OS/architecture matrix.
2. Maturin/PyO3 packaging details and whether `abi3` is suitable.
3. Rust Protobuf/Descriptor implementation and unknown-option preservation guarantees.
4. Exact Python class names and scalar wrappers, pending acceptance of the abstract type/value model in PR #18.
5. Whether one Rust core crate remains sufficient after the first production vertical slice.
6. Static tool versions and exact CI job split.
7. Wheel compatibility and release policy.
8. Whether `memoryview` remains limited to contiguous one-dimensional byte views in V1.
9. Public profile/message selector representation and the exact Python class layout for `MessageValue` / Context.
10. Numeric default resource budgets and the final shared error inheritance tree, owned by the generic ResourceSpec.

No production implementation should begin solely because this directory proposal exists. The generic Codec semantic design and the repository/package architecture must both pass their respective review gates.
