# Repository Architecture — Python Distribution and Rust Engine

**Status:** Accepted engineering baseline. [#59](https://github.com/odango-chan/jiesheng-codec/issues/59) tracks separate implementation authorizations.  
**Scope:** Source ownership, Python distribution, Rust workspace, binding boundary, tests, tooling, and CI.  
**Normative Codec semantics:** [Semantic Contracts](../language/semantic-contracts.md). This document must not redefine them.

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
│   ├── engineering/                # Contracts, decisions, profiles and assurance
│   ├── publications/               # Bilingual LaTeX editions
│   ├── assets/                     # Shared figures
│   └── archive/                    # Research and historical sources
├── examples/
│   ├── NAS/                        # Reviewed Jiesheng source
│   └── NEWNAS/                     # Separate import root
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
│   ├── fixtures/                   # Upstream snapshots and language witnesses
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

The public API should expose the Codec lifecycle and stable typed inputs/results. V1 loading accepts a self-describing `SchemaSource` (DescriptorSet plus its versioned custom-option/registry contract) and optional resource limits; it does not require a separate caller-supplied protocol Profile. The source identifies `protocolId`, `encodingRuleId`, and the required semantic-contract version. `codec.decode(binary)` and `codec.encode(value)` do not accept caller-supplied protocol Context. The engine derives protocol facts from the loaded plan and current operation. The caller supplies the bounded message bytes, not decoded protocol facts. It should not leak Rust ownership types, lifetimes, internal node identifiers, or PyO3 implementation details. The exact Python value model must be reconciled with the accepted generic semantic contracts before implementation.

[Public operations](../runtime/rust-runtime.md#public-api) define calls and results. The [binding](#python-rust-binding) specifies carrier types, capture, conversion and release.

### 3.2 Build backend and wheel strategy

Working proposal: use **Maturin + PyO3** for a mixed Python/Rust package. Configure the project root `pyproject.toml` with `python-source = "python"` and the extension module name `jiesheng_codec._native`. The binding crate is selected through the Maturin manifest path.

Build platform wheels for the [first delivery matrix](#target-b1) subject to separate approval and qualification.

The earlier Python 3.10 floor and abi3 strategy remain alternatives for a wider interpreter range. Use version-specific builds for the first matrix.

The release gate must install built wheels in clean environments and run public-API smoke tests. Source-tree tests alone do not prove that the wheel contains the extension and package metadata correctly.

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

The [technology review](#descriptor-review) compares typed descriptors, temporary reflection and independent raw evidence. The POC establishes only the behavior of its fixture.

The runtime-facing Descriptor contract is:

- The Python `Load` facade accepts the original serialized DescriptorSet bytes inside the caller’s SchemaSource and passes them to Rust Core.
- Rust Core parses and validates those bytes in memory. Its core contract does not accept filesystem paths and does not perform file I/O or invoke a generator.
- File acquisition, Schema generation, generated-output placement, provenance, and retention are governed exclusively by [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.2.
- DescriptorSet is structured Schema data consumed by the generic engine. It is not NAS/PFCP-specific generated application code. Any generated implementation-code exception is governed by the ownership policy and requires separate approval.

<a id="python-rust-binding"></a>

### 4.4 Python and Rust binding review · #13

**Proposed V1 boundary, no implementation authorization.** The [public operations](../runtime/rust-runtime.md#public-api) and [value bridge](../language/semantic-contracts.md#value-bridge) define outcomes. This section owns the transport of requests and results through the private extension. Use the current [assurance layers](../verification/formal-verification.md#assurance-layers). The earlier #13 reference to A5 for Python is historical. A5 establishes admission, A6 plan correspondence, A7 native execution and A8 the actual installed Python boundary. No obligation is retired.

The first proposed target is a GIL-enabled CPython main interpreter and a compatible PyO3 build. The portable contract excludes free-threaded builds, subinterpreters, interpreter finalization, process transfer and Python callbacks during native execution until separately qualified. Select compatible build tags and reject unsupported combinations before admitting calls. This is a scoped delivery proposal. See the [initial configuration](#target-b1) under #14 and #15.

#### 4.4.1 Public types and generated messages

| Boundary | Owner and typed result | Required conversion |
|---|---|---|
| Load | Caller owns SchemaSource and its exact serialized DescriptorSet bytes. The returned Codec owns a native plan handle and an interpreter-local binding table. | Keep the original descriptor bytes for lossless inspection. No Python parse and reserialization before Load. Check the versioned option, import and registry closure. A failed replacement publishes nothing. |
| Decode | Caller supplies one byte carrier. The immutable DecodedMessage owns X, K, required R and any committed optional capture. | No eager PB, dictionary or view. A read-only child retains the snapshot owners it needs. Never infer an entry from the expected export class. |
| Export | For generated Message subtype T, `decoded.to_pb(T)` takes `type[T]` and returns T. Each success gives a new caller-owned object. | Match the selected result before creating T. Export independent content, with no assertions. Keep K, R and wire evidence on the snapshot. Refuse lossy export. |
| Encode | Caller supplies a compatible typed value or generated message. Caller owns the returned immutable bytes. | Import once into a stable native (X,H) or pin the compatible native value. Use the same representation through measurement and write. Never consume R, a formatted document or a serialized PB as a send request. |
| Format | Snapshot and approved policy feed a private native render. Python owns the detached ViewResult. | Preserve kind, version and status. Deliver text only for complete. Delivery failure cannot invalidate the original result. |

**How to bind a class.** A deployment that promises PB support supplies an explicit class table with its source bundle. The Python side retains strong references to approved class objects. The native side sees verified identities and field metadata only. Match the schema revision, descriptor and imports, semantic options, entry, field numbers, kinds, cardinality, presence, real oneof membership and role per use. Verify the class against the approved generated artifact and its descriptor, not only its qualified name or object identity. Equivalent descriptor content need not have identical serialization. Never import a class named by untrusted input. No implicit default-pool lookup. Do not accept a foreign same-name class, dynamic proxy or subclass by duck typing. No protocol switch in PyO3.

Check every promised binding at Load. Reject a missing or ambiguous required binding. An explicitly typed-only source can operate without protocol-generated classes. Bind the [typed send constructor](../runtime/rust-runtime.md#typed-send) to each advertised send entry. Keep its immutable type descriptors and owners live through value use. Expose only the admitted capabilities in the Python surface. Construction accepts Input members and rejects extra keys as ArgumentError. Using a value with an incompatible binding raises BindingError. A required but unavailable assertion or PB capability fails Load. Do not silently narrow the entry to Decode only. A later call cannot expand the admitted type set. A matching child IE is not by itself a public entry. An old object can be submitted to another Codec only after that Codec independently admits the exact binding. Never reuse stale slot numbers across plans.

**Presence before value.** Use the binding to distinguish a field supporting HasField, a real oneof selected by WhichOneof, a repeated sequence and a permitted implicit scalar. Check presence before reading a default. Access to a child alone cannot establish its presence. When exporting a selected empty message explicitly set its presence, for example by SetInParent where supported. Keep list order and duplicates. A wrapper represents an optional list when absent and present-empty differ. Keep explicit Checked zero. Never consult a shared OutputOnly getter. Apply the approved ImplicitAssertion convention only at declared sites. Exclude unclassified PB fields or extensions from the supported mapping unless their disposition is defined and observable. If a backend cannot check a required distinction, reject that binding.

**Initial binding scope.** Follow the [view decision](../runtime/rust-runtime.md#view-scope). Expose formatting on DecodedMessage and retain the same typed snapshot after each render. Align the installed module and stubs. Attribute invalid limits to ArgumentError, denied views to ViewError and failed materialization to BindingError. A valid limited or unavailable result carries no text.

<a id="view-handoff"></a>
**View handoff.** The trusted host binds the consumer identity to its deployment registration and supplies an immutable versioned permission record. Pin the snapshot grant at Decode. Obtain current class and policy from the host's synchronized authority at format entry and publication. Do not accept a caller-selected identity or policy revision from Schema, view options or generated values. Missing identity, unknown policy or loss of authority fails closed for the view. No caller-supplied protocol context is introduced.

Before detaching, bind the candidate to the snapshot generation, principal, class and current authorization revision. Render against immutable data. Reattach and prepare any Python result or reportable exception privately. Include `limited`, `unavailable`, cache hits and delivery failures. The final authorization check and commitment to the caller must be one operation ordered against revocation. Use a native conditional commit against the trusted authority's monotonic revision. A changed revision, identity mismatch or failed check selects the pre-reserved generic denial. Expose no candidate text, status, path, exception chain or private reason on denial. Do not hold an engine lock across Python operations. Do not invoke Python callbacks between commit and handoff.

Revocation ordered before commit wins. A later revocation governs subsequent requests. Preserve the original internal cause through cleanup. Do not replace a completed Decode or disclose a protected diagnostic through exception context. If the host cannot guarantee this ordering, exclude the affected view capability. Apply the [runtime authorization rules](../runtime/rust-runtime.md#view-publication) even when no document was built.

**Deferred single-document proposal.** A [view-only request](../runtime/rust-runtime.md#single-view) fixes the view before Decode. Its proposed DecodedView is distinct from DecodedMessage. It has no value recovery, export or second formatting method. Both routes keep the input owner through its final read. No Python interaction during detached preparation. Attach for one atomic result or error. Account for native text and the Python string while both live. Stubs must expose the narrower result explicitly if adopted.

#### 4.4.2 Type hints and navigation

The facade ships its public annotations and `py.typed`. A private `_native.pyi` alone is insufficient. The application owns matching generated `_pb2.py` and `_pb2.pyi` files prepared together from the pinned inputs. Keep the class imports and stubs resolvable under the same module path. No generation during Load and no protocol modules embedded in the generic wheel. Apply [artifact governance](directory-ownership.md) to generated outputs.

Keep the return type of Decode as DecodedMessage for a multi-entry source. The bytes cannot statically select a generated class. A concrete class argument to export supplies T for type inference and checks the already selected entry at runtime. Widening the argument to a generic message class loses that static specificity. Encode can type-check the accepted carrier family, while the exact admitted entry and value domain remain runtime checks.

For acceptance, open a consumer project against a clean installation, outside the checkout. Require the concrete result type, nested-field completion, rejection of a misspelled field and a definition request resolving to the correct generated declaration. Record the interpreter, checker, language server, module path and symbol. Check a missing stub, stale field number and shadowed module separately. A missing stub fails the typing gate but is not a wire fault. Direct navigation to the original `.proto` requires separate source mapping and editor support. Do not promise it from a stub alone. See [NAS controls](../profiles/nas/nas-schema-mapping.md#binding-cases).

**SKILL Studio consumer.** Follow the [Skill Python use case](https://github.com/odango-chan/skill-studio-next/issues/8) for editor checks. In a real VS Code host, associate the selected Schema with its generated modules in the active workspace and interpreter. Use the existing Python language service. From a SKILL Python file check import, construction, direct Encode and typed export. Invoke Go to Definition on the message and a nested field. Expect the selected generated Python declaration or stub with the correct symbol and revision. Check completion and a diagnostic for a misspelling without running Load. Record the resolved URI and range. Repeat with two roots containing different revisions, then remove the association. No silent fallback to another root, stale symbols or changes to global settings. A CLI type check and a package browser probe cannot establish host behavior.

Codec supplies the typed boundary. The Schema publisher supplies matching artifacts. Studio owns discovery and reversible workspace association. For an optional jump to the original Schema require an unambiguous map from module, qualified symbol and field number to the matching source revision, URI and span. Distinguish the field use from its declared type. If stale or ambiguous, withhold the source jump and retain valid Python navigation. Studio integration is a separate acceptance track. It is neither a dependency of Load nor claimed by this review. [Studio baseline](https://github.com/odango-chan/skill-studio-next/blob/f997ee1598f7d28b4fa984681c4e9a0e3b3c82a0/extensions/skill-python/package.json).

#### 4.4.3 Call boundaries and concurrency

```mermaid
sequenceDiagram
    participant P as Python
    participant B as PyO3
    participant R as Rust Core
    P->>B: Load source, limits, bindings
    B->>R: Detached admission of frozen source
    R-->>B: Private plan or fault
    alt Plan and classes match
        B-->>P: Attach and publish Codec
    else Rejected
        B-->>P: Attach and report without replacement
    end
    P->>B: Decode with admitted handle
    B->>R: Detached call on stable bytes
    R-->>B: Committed snapshot or fault
    B-->>P: Attach and deliver result or exception
    P->>B: Encode independently supplied value
    B->>R: Detached measure and write on one snapshot
    R-->>B: Complete buffer or fault
    B-->>P: Attach and deliver bytes or exception
```

Each operation stands alone. With the GIL, validate the carrier, pin owners and import Python data. Detach for native planning, execution and rendering. Only Rust data and lifetime-checked immutable slices cross that interval. No Python object access, callbacks or reference release there. Reattach for publication, PB construction, exceptions and Python cleanup on every exit. Hold no engine lock across detach, reattachment, Python calls or finalizers. A failed handoff never retries the core.

Concurrent calls on one or different Codec instances share only immutable plans and admitted metadata. Each owns its CallState, quotas, checkpoints and pending output. The caller must exclude writes or invalidation during input capture, including aliases of PB children and buffer exporters. For synchronous calls keep inputs stable until return. Reject detected instability. The GIL alone cannot establish this precondition. Concurrent mutation outside this contract has no snapshot guarantee. No speedup is promised.

Start without a cross-load cache. Load creates a new generation. Pin it at call entry. The attached wrapper holds any required classes and input owners in that interpreter. Results or retained children keep precisely the owners needed for later reads and projections, even after Codec release. Drop the last dependency to release each owner. Detached exports need no plan. Do not promise prompt garbage collection. A future cache must also key on source closure, options, bindings, policy and limits, with interpreter-local class references and eviction safe for live generations.

#### 4.4.4 Copy budget and lifetime

Count copies of payload separately from object allocations. Apply the [owner union and phase peaks](../runtime/rust-runtime.md#lifetime) including Python owners, reserved capacity and transient overlap. The table specifies proposed binding work for one successful call. No hidden full-message intermediate is allowed in the adapter.

| Boundary | Binding work | Release and measurement |
|---|---|---|
| Load or Decode, exact built-in `bytes` of N octets | 0 staging copies. Keep a strong owner on the attached side through the last native read. | Validate the slice lifetime for the chosen backend. Never return a borrowed address. For retained X apply the [payload rule](../runtime/rust-runtime.md#payload). Retain an owner plus checked offsets only if covered. Otherwise copy eligible data into the pool before publication. |
| Decode, exact `bytearray` or live 1D C-contiguous `memoryview` with format B and item size 1 over built-in bytes or bytearray | 1 stable native copy of N octets for nonempty windows, including read-only views. Reject other exporters, released or strided views before copying. | Release the buffer export after snapshot. Reuse the stable allocation for authorized wire capture. No second full staging copy. |
| PB import or export | Traverse once per direction. At most one adapter transfer per bytes occurrence into the destination. Reuse compatible frozen native values. | Count getter temporaries, setters, repeated objects, strings and backend copies separately. No PB serialization bridge, dictionary or intermediate JSON. Free private staging on every failure. |
| Encode or Format | One transfer from the complete native buffer to immutable bytes or one conversion from final UTF-8 to text. | Reserve for both representations until delivery. Count Python text storage separately from document octets. |

For a 4096-byte window over 8 MiB, staging adds 4096 payload bytes while the caller still owns 8 MiB. Keeping only a 16-byte independent leaf without wire evidence can add 16 during overlap, then release the 4096. A whole immutable 4096-byte input instead adds 0 at entry but pinning it for that leaf would prolong 4096, not 16. These are payload calculations excluding headers, slack and allocator effects. Track actual allocations, copied bytes, peak live capacity and surviving owners at entry, commit, delivery and final release. Bound all sizes and reserve before allocation. Reject impossible staging without running the core. No fallback flattening, chunked re-decode or borrowing from the core reserve.

#### 4.4.5 Exceptions and compatibility

Adopt the [public hierarchy](../runtime/rust-runtime.md#public-api) under `CodecError`. Select the first responsible stage internally. For an admitted view apply the [publication check](#view-handoff) before exposing any outcome. Preserve operation, stage, stable code, authorized path, optional bit offset and exhausted dimension. An absent coordinate differs from bit 0. Exclude raw bytes, native identifiers and uncontrolled exception chains from public diagnostics.

| First outcome | Python result |
|---|---|
| Unsupported argument shape or invalid limit | `ArgumentError`. Wrong class at use, unstable source or staging refusal gives `BindingError`. |
| Load rejects a required binding or descriptor | `LoadError`. Preserve the old generation. |
| Native terminal fault | `DecodeError` or `EncodeError` with the selected cause, including Unsupported and ResourceExhausted. Never reorder a Checked conflict ahead of an earlier refusal. Prescribed recovery remains in R. |
| Invalid version, inconsistent evidence or denied projection | `ViewError`. Normal limited or unavailable returns a status without text. |
| Post-commit conversion or delivery failure | `BindingError` if reportable. Publish no partial object. Preserve earlier snapshots. |

Interpreter interrupts and unrecoverable allocation failures are outside codec fault selection. Preserve any deliverable interpreter failure after cleanup. A Rust refactor must preserve public imports, type relationships, binding behavior, ownership, status and structured fault observations for each supported build. Independently version [formats](../runtime/rust-runtime.md#format-decision). Review the [pinned proposal](#target-b1) before acceptance. Require [installed evidence](../verification/formal-verification.md#binding-proof).

External constraints, without version endorsement · [Python PB](https://protobuf.dev/reference/python/python-generated/) · [Presence](https://protobuf.dev/programming-guides/field_presence/) · [Typing](https://typing.python.org/en/latest/spec/distributing.html) · [memoryview](https://docs.python.org/3/library/stdtypes.html#memoryview.toreadonly) · [PyO3](https://docs.rs/pyo3/latest/pyo3/marker/struct.Python.html) · [CPython](https://docs.python.org/3/c-api/threads.html)

<a id="preflight-order"></a>
#### 4.4.6 Which error reaches Python first? · B-F5

**PROPOSED · binding revision 1.** For each §4.4.1 boundary use these phases in order. Stop at the first failure. A failed preflight performs zero core calls and publishes nothing. Retain the original snapshot or generation.

1. Validate call structure and carrier kind in signature order, including option shapes. Report ArgumentError. Reject malformed names first, then unexpected keys in Unicode scalar order. Never invoke a user comparison to break a tie.
2. Validate limits before identity or content. Reject unknown names first in the same lexical order. Visit known domains in [table order](../runtime/rust-runtime.md#capacity-one), then dimensions left to right. At each field check integer type excluding Boolean, nonnegativity and ceiling in order. Report ArgumentError, including for a bad limit paired with a foreign class.
3. Check generation, operation, entry and binding identity in that order when available. A foreign class or stale incompatible typed value gives BindingError. For format resolve the requested version and check authority under [view handoff](#view-handoff) before reading evidence. A required source binding is checked during Load admission and fails as LoadError. Never inspect the wire to select an entry here.
4. Admit staging and freeze inputs in argument order, following descriptor order, selected arm and increasing index. At each step check stable access, capacity, then transfer. Report BindingError on failure. Leave protocol decisions to the core. Apply the final authorization check to all admitted view outcomes.

For `to_pb` an object outside the generated-class carrier shape fails phase 1. A genuine same-name class from another revision with a negative limit fails phase 2. Repairing the limit alone reaches phase 3. See [error projection](../runtime/rust-runtime.md#error-one).

<a id="descriptor-review"></a>

### 4.5 Descriptor selection and Schema delivery · #13 / #14

**Design review at 42532fd1.** Separate three jobs. Generate artifacts outside Load. Extract an admitted source from the original bytes once per generation. Convert an individual Python value only on demand. DECIDED identifies an inherited requirement. PROPOSED identifies a recommendation for review. DEFERRED identifies an open decision with an owner and a gate. No production stack has been accepted.

**DECIDED · evidence.** Follow [source interpretation](../language/semantic-contracts.md#artifact-bridge), [compilation](../language/compilation-design.md) and [artifact ownership](directory-ownership.md). Distinguish the exact input, the original encoding of each unrecognized occurrence and the interpreted meaning of supported options. A successful typed read establishes only the last of these for the facts checked. [Serialization](https://protobuf.dev/programming-guides/serialization-not-canonical/) cannot serve as a general identity test.

#### 4.5.1 Candidate matrix

Versions below identify the reviewed sources. They do not identify a tested dependency lock. The [0.16.5 manifest](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/Cargo.toml) allows a range of 0.14 releases. Review the resolved versions again before adoption.

| Path | Descriptor and option behavior | Storage, dynamic use and disposition |
|---|---|---|
| A · prost / prost-types 0.14.3 | Standard FileDescriptorSet and modeled source info. [Derived decoding](https://github.com/tokio-rs/prost/blob/v0.14.3/prost-derive/src/lib.rs) skips unmatched tags. The [FieldOptions](https://docs.rs/prost-types/0.14.3/prost_types/struct.FieldOptions.html) field `uninterpreted_option` cannot recover an already encoded custom extension. | Owned typed graph and repeated containers. No general dynamic option resolver on this path. PROPOSED exclude as sole reader, including parsing here before building a pool. |
| B · prost-reflect 0.16.5 | [DescriptorPool::decode](https://docs.rs/prost-reflect/0.16.5/prost_reflect/struct.DescriptorPool.html) reads original bytes with defined extensions. The typed-set constructor has a different contract. [Option resolution](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/build/options.rs) decodes dynamically and re-encodes. [Unknown varints](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/dynamic/unknown.rs) can become numbers. | [File entries](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/mod.rs) hold internal and prost representations plus indexes. [Option buffers](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/types.rs) and [dynamic values](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/dynamic/fields.rs) add storage. Retain for the proto3 comparison only. Exclude this release from the Editions path (§4.5.2). |
| C · rust-protobuf / protobuf 3.7.2 | [Descriptor options](https://docs.rs/protobuf/3.7.2/protobuf/descriptor/struct.FieldOptions.html) have special fields. The [unknown store](https://github.com/stepancheg/rust-protobuf/blob/v3.7.2/protobuf/src/unknown.rs) groups by number and stores decoded numbers or owned byte vectors. Cross-number order and original varint spelling cannot be inferred from that store. | Price the descriptor graph, unknown collections and any reflection pool. Dynamic lookup, extension typing and source correspondence for this closure remain unverified. DEFERRED as a fallback under #14 before stack selection. |
| D · selective raw extraction with a fixed typed catalog | Preserve ranges while reading known declarations. Requires its own versioned descriptor coverage, merge rules, nesting limits, location and extension resolution. | Could avoid a general pool. Carries a second parser and equivalence burden. First reader to qualify for Edition 2023 under #14. Production selection remains open. |

The [historical experiment](../../archive/poc/benchmark-results-2026-12-28.md) reads `wire_hint` 51001 as `unsigned`. The reported 191,762 ns for descriptor loading and 706.93 ns for dynamic PB decode and encode are Rust medians on the demo. No Rust allocation count, NAS closure, Python transfer or library ranking follows. [NAS controls and accounting](../profiles/nas/nas-schema-mapping.md#descriptor-cases).

#### 4.5.2 PROPOSED · select the reader by admitted artifact version

**Revision under [#53](https://github.com/odango-chan/jiesheng-codec/issues/53).** The original proposal paired raw evidence with a temporary pool for typed extension resolution. Retain that comparator for proto3. In the [isolated carrier test](https://github.com/odango-chan/jiesheng-codec/actions/runs/52942542367/job/163912066972), prost-reflect 0.16.5 built the proto3 pool but panicked on both tiny Editions fixtures. The [unknown syntax path](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/build/names.rs#L52-L68) uses the next file index before insertion. Constructing the [diagnostic](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/error.rs#L775-L782) indexes that slot. Exclude this reader before opening an Editions pool. A future fix needs successful admission and rejection tests across the closure. Catching a panic alone cannot qualify a reader.

**Carrier and toolchain for bounded checks.** Prefer native Edition 2023, protoc 37.1 with its Python and stub generators, Python protobuf 7.37.1 on GIL CPython 3.14.11 and Rust 1.101.0 on Linux x64. Keep grpcio-tools 1.86.1 (protoc 35.1) as a separate regeneration control. These are experiment versions. Neither the supported Python floor nor a release lock follows. Record the compiler, descriptor definitions, effective feature defaults, flags, dependency resolution, artifact hashes and class table per generation. Keep the [three carrier variants](../profiles/nas/nas-schema-mapping.md#editions-presence) distinct from the four reader candidates.

**Reader D first for Editions.** Resolve supported file defaults and field overrides before binding. Reject unsupported editions, unresolved features, ambiguous imports or an incapable binding before publication. No implicit downgrade to proto3. The [probe](https://github.com/odango-chan/jiesheng-codec/blob/e2153602e0e2dd4cf8719f2bc1ece404519eb386/experiments/poc/editions-53/probe.rs) checks a restricted field projection. Equal counts cannot distinguish M from O or two reordered SEND records. Require typed meaning and ordered raw ranges, including nested payloads, against an independent catalog. Reconsider a general pool if it passes the same controls with lower measured total cost. Until a reader qualifies, keep the production path closed.

Apply these admission obligations to both candidates.

1. Pin one immutable input. Before normalization account for descriptor length, nesting, files, references, option occurrences and temporary storage. Validate file identity, closure and duplicate declarations before pool insertion can skip a file. Require the pinned descriptor definitions in the closure. [Option access](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/api.rs) can consult a global pool on missing definitions. Do not let ambient state satisfy a missing dependency.
2. Independently index the original option envelopes by artifact, file, descriptor path, nested field path, occurrence, field number, wire type and checked byte range. Keep the key and length prefix as well as the value. Descend using verified message types only. Keep opaque bytes opaque. Bound malformed lengths before taking a slice. Preserve missing versus explicit default and ordered repeats before singular merging. An index need not decode known payloads twice.
3. For D resolve the indexed occurrences with the pinned catalog and bounded typed decoders. For the proto3 comparator decode the same bytes into a fresh pool. Extract each owner's options once. Match against the approved catalog by version, extendee, full name, number, type and cardinality. Compare with the indexed occurrences under the declared merge rules. Reject logical duplicates, conflicts, unknown Codec fields at any depth, unresolved semantics or missing required provenance. Only independently classified irrelevant metadata can pass through, with exact raw evidence. Record absent source locations explicitly. An artifact offset cannot substitute for a source line.
4. Build the source contract in declared order with stable use identities. Map forward to IR and the immutable plan and back to the source. Transfer required raw ranges and provenance into owned storage or retain the entire priced backing. No borrowed pool handle in the plan, Python class table or errors. Release the pool, scratch and unneeded graph before publication where possible. A failed replacement publishes nothing. Preserve the prescribed first fault and charges across both passes. Inability to bound internal allocations or reconcile failures blocks adoption.

#### 4.5.3 PROPOSED · delivery and navigation

| Owner | Deliverable | Join condition |
|---|---|---|
| Schema publisher | Pinned sources, ordered include roots, imports, option definitions, registry, generator and flags. Separate the entry-specific DescriptorSet from any inventory. | Record exact artifact digests, dependency versions, profile, selected root and support scope. Preserve a source map when locations are promised. Check [option retention](https://protobuf.dev/programming-guides/proto2/#option-retention) explicitly. A source-only fact required for execution needs a reviewed runtime representation or generation fails. |
| Python types publisher | From the same source revision generate the entire importable module closure with [Python and stub output](https://protobuf.dev/reference/python/python-generated/). Pair `_pb2.py` and `_pb2.pyi` at each public path. Include [typing metadata](https://typing.python.org/en/latest/spec/distributing.html) in the installed types package as applicable. | Record module, qualified symbol, declaring type, field number, class identity and [runtime compatibility](https://protobuf.dev/support/cross-version-runtime-guarantee/). Match shared definitions reached from the root. Do not require executable entry metadata to occur on the generated message class. |
| Codec package | Typed public facade, private native extension and compatibility record. Accept caller-provided SchemaSource and explicit approved class bindings. | Resolve from the pinned delivery record and validate the reachable field graph. An equal name, a stub alone or successful import cannot establish a root. Reject a mismatched promised class at Load. No generation, discovery or filesystem access by Core. |
| SKILL Python | Use the workspace's interpreter and resolved generated module roots for the [editor checks](#python-rust-binding). | Record the actual runtime import and language-service target separately. Resolve both to the same revision. Static editing works without a loaded Codec. A missing stub fails the editor gate independently of wire handling. |

`--include_imports` concerns descriptors. List all required Python generator inputs explicitly or identify compatible installed dependencies. The facade's `py.typed` cannot supply a missing Schema stub. Distinguish an editor-visible Python name from a Protobuf fully qualified name. Scope each by its own mapping. For incompatible modules or descriptors with colliding identities, isolate environments and interpreter processes. A second Rust pool, a renamed Python import or a refreshed search path cannot alone isolate already registered classes. Never silently replace bindings on a live Codec.

#### 4.5.4 PROPOSED · value transfer

| Route | Data motion and intermediate owners | Verdict |
|---|---|---|
| Direct generated PB ↔ native value | At Load bind access by declaring type, field number and use site. While attached, follow [§25.2](../runtime/rust-runtime.md#direct-import). Snapshot all submitted Input and Checked slots by PB parent, selected real arm and index, including explicit defaults. Honor ImplicitAssertion only where bound and skip OutputOnly. Never filter by protocol activation or decide agreement during import. On export populate a fresh generated object from X. | Preferred. No complete PB serialization or Rust dynamic mirror per call. Retains interpreter work per visited field. A bytes getter may materialize a temporary. Count backend copies and repeated-item creation. |
| PB bytes ↔ Rust dynamic message ↔ X | Serialize, retain an intermediate buffer, parse and traverse. The reverse builds a dynamic object and serializes before Python parsing. Requires an available descriptor graph. | Comparison only. Fewer interpreter crossings may help some shapes. A buffer write, parse and extra graph cost remain. Presence already erased by an accessor, implicit field or merge cannot be reconstructed. |
| Generated Rust protocol structs | Duplicate the declared model, require protocol-specific build artifacts and map those structs to X. | Exclude from generic distribution. No benefit for Python type resolution. |
| Native typed value | Construct a fresh bound X or reuse a compatible frozen X. This route supplies empty H. Check binding at entry and send rules in core order. | Preferred when editing through PB is unnecessary. Format directly from the committed snapshot. |

For the direct route, repeated values preserve indices and duplicates. Visit only the selected real oneof member. Do not treat synthetic presence as a user choice. Freeze the import before detaching. Reattach before materializing any Python object. Validate Checked assertions at the scheduled comparison. If a backend cannot expose required distinctions or unknown-field policy, exclude the affected binding. Never fall back silently to serialization. The Rust reader is independent of Python completions. Compare routes for identical X, H, faults, ownership and budgets before measuring elapsed time.

#### 4.5.5 Distribution decisions and deadlines

- **PROPOSED · #14.** Keep §3.2 and the package names in §1. Start with version-specific GIL-enabled CPython wheels and a private PyO3 extension. Prefer wheels for supported consumers. A source build cannot substitute for a missing target. Five candidate platform pairs and m interpreter minors imply 5m builds versus 5 under one qualified [abi3](https://pyo3.rs/main/building-and-distribution.html) baseline, assuming one wheel per pair. Both need all 5m installation checks. No ABI promise for the private module.
- **PROPOSED · #14 and #13 before batch B acceptance.** Review [the qualification matrix](#target-b1) with #15. It replaces the deferred target list in this proposal. No deployment or release is approved.
- **PROPOSED · #15 evidence before release.** Bind each wheel digest and public version to reviewed source, locked dependencies, build flags, ABI, platform and compatible contract revisions. Version Schema artifacts separately. Reject mismatches before publication. Require clean installation outside the checkout and [cross-layer evidence](../verification/formal-verification.md#descriptor-proof). Any incompatible public change requires explicit versioning and migration review.

<a id="target-b1"></a>
#### 4.5.6 Engineering target for batch B · B-F3

**PROPOSED · delivery revision 1.** This is the configuration to qualify under #13–#15. Approval and installed evidence are outstanding. It specializes §§3.2 and 4.4 for the first delivery. Use one minor to keep the first matrix at five builds and five native installation jobs. With one minor, abi3 saves no builds. Revisit only after a second minor is requested and all buffer, lifetime, exception and detach operations work under its limited API.

- Use release GIL CPython 3.14, main interpreter only, with 3.14.11 as the initial qualification patch. Declare the minor range >=3.14,<3.15 and allow only reviewed patch/build identities in the target record, initially 3.14.11. Unknown builds fail the compatibility check before calls. Each new patch needs its own native checks. Use cp314-cp314 for the private module on each row. Exclude free threading, debug builds, abi3 for this extension, source fallback, published sdist and other combinations.
- Pin protoc 37.1 with its descriptor definitions and paired Python and pyi generators. Pin [protobuf 7.37.1](https://pypi.org/project/protobuf/7.37.1/#files) with the native upb backend for generated classes. Verify the actual backend before class admission. Reject pure Python substitution. The dependency has its own wheel tags. The regeneration comparator in §4.5.2 confers no compatibility.
- Select Rust 1.101.0, [PyO3 0.28.3](https://pyo3.rs/v0.28.3/building-and-distribution.html) with default features off and macros on, and [Maturin 1.12.6](https://pypi.org/project/maturin/1.12.6/) for a release cdylib. Use Maturin's extension build environment only for packaging. Audit the resolved feature graph for unexpected auto-initialization or ABI changes. Pin the compiler in rust-toolchain.toml, exact dependencies in the workspace manifest with Cargo.lock and locked builds, build backend in pyproject.toml and hashed Python resolutions in uv.lock. Record build image digest, SDK, linker, target, flags and generator digests under [artifact governance](directory-ownership.md). No lock or build is claimed here.

| Wheel platform | Build and supported system contract | Native check |
|---|---|---|
| manylinux_2_28_x86_64 | x86_64 GNU/Linux, glibc 2.28 floor, matching manylinux build image | auditwheel inspection and clean install at the floor |
| manylinux_2_28_aarch64 | aarch64 GNU/Linux, same glibc floor and image family | Same checks on native arm64 |
| win_amd64 | Windows 11 x64, MSVC v143, UCRT and x64 VC 14 runtime, matching python314.dll | Inspect DLL imports and test outside the developer shell |
| macosx_13_0_arm64 | Native Apple Silicon, deployment target macOS 13.0, matching SDK or newer | Check minimum OS and linked libraries on arm64 |
| macosx_13_0_x86_64 | Native Intel, same macOS 13.0 floor | Repeat on Intel without translation |

Use the same Linux baseline on both architectures to avoid two libc policies. Keep separate macOS binaries to test the actual instruction set. Allow only platform policy libraries on Linux, OS libraries and frameworks on macOS, and the specified runtime plus OS libraries on Windows. No host toolchain, separate libprotobuf or private library search path at runtime. Require native testing at the declared minimum. A missing runner or unavailable dependency blocks that row and any release claiming the matrix. No silent reduction of the five targets.

**Reader and binding.** Select D for the initial Edition 2023 path subject to §4.5.2 qualification. No fallback pool. Resolve only catalogued features against the pinned defaults and allowed overrides. Use the [reviewed NAS scopes](../profiles/nas/nas-schema-mapping.md#editions-presence) at the [integrated revision](https://github.com/odango-chan/jiesheng-codec/commit/cdd23751524b75023ee24598cbe43eba37538880) for qualification, one root closure at a time. Retain the existing operation masks, restrictions and structural handoffs. The [required call set](../runtime/rust-runtime.md#capacity-one) binds all 58 roots to the scoped qualification commitment without claiming full NAS support. Keep proto3 comparison, NEWNAS, PFCP and NGAP outside this delivery matrix. Admit matching generated and native typed inputs where the entry supports them. Require public PB classes for advertised PB operations. Reject unknown instance fields and unclassified extensions on import as BindingError. Reject the binding at Load if the backend cannot enforce this without a serialization bridge.

Bind §4.5.2 to [cost revision 1](../runtime/rust-runtime.md#cost-one). Per closure cap files at 512, import depth at 64, nested message depth at 64, reference edges and option occurrences at 1,048,576 each. Count original occurrences before merging, including unselected dependencies. Lengths must fit their containing slice. Enforce these structural ceilings during indexing before recursion or insertion. Exceeding a structural ceiling rejects the artifact as UnsupportedRequiredConstruct at its first offending path. A malformed envelope is InvalidSource. Apply the ordinary ordered resource cuts independently. Distinguish a prior generation loss from a detectable reader rejection. Require the [independent catalog checks](../verification/formal-verification.md#descriptor-proof) before enabling D.

**Distribution acceptance.** For each row join the wheel digest and tags to the reviewed A7 commit, locks, features, build recipe, runtime patch, backend, entry manifest and policy revisions. Link each manifest to the exact ordered source/import closure, registry, catalog, roles, generated classes and paired stubs in §4.5.3. Use the [same limits and capabilities](../runtime/rust-runtime.md#capacity-one) on all rows. Archive the installed inventory and test results with that row. A mismatched artifact blocks promotion.

For #15 the proposed local and CI qualification sequence per row is `maturin build --release --locked --interpreter python` with that row's deployment settings, tag and dependency inspection, then `python -m pip install --no-index --only-binary=:all: --require-hashes --find-links wheelhouse -r target.txt` with a generated per-row hash manifest in a clean environment. From outside the checkout run `python -I -m pytest --import-mode=importlib installed_checks` on the staged public tests. Require imports, stubs, backend identity, values, first faults, owner release, retained snapshots and policy rejection. Invoke on binding, build, artifact or policy changes and before release. Fail closed on any missing check. These are future acceptance commands. No production scaffolding is present.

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

1. **docs-check.yml** — Markdown, spelling, local links, engineering source integrity and bilingual parity for publication editions.
2. **rust-check.yml** — formatting, Clippy, Rust unit/integration tests, dependency policy.
3. **python-check.yml** — Ruff, Pyright, pytest, package metadata checks.
4. **wheel-build.yml** — platform wheel matrix, install built wheel, run Python API smoke tests.
5. **schema-check.yml** — runs on changes to `examples/**`, `tests/fixtures/upstream/**`, `tests/fixtures/language/**`, generator lock/configuration, or generation scripts; validates Schema provenance and generation according to the artifact lifecycle and deterministic-generation requirements in [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.2.
6. **poc.yml** — feasibility experiments only; path-filtered to `experiments/poc/**` and manual dispatch.
7. **release.yml** — tag/release process after Owner approval.

The current POC workflow's reproducibility tier and evidence limits are recorded in [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.7. This architecture document does not upgrade that evidence or authorize POC workflow changes.

The default PR gate should run the relevant deterministic checks without running the POC benchmark on documentation-only changes. Wheel builds should run on supported platforms before a release is considered.

<a id="assurance-ci"></a>
### 7.1 Batch 00 · How will an implementation change be accepted?

**Scope (#14, #15, #31, #59).** Documentation checks and the [layered fixture workflow](../../../.github/workflows/layered-schema-fixture.yml) retain their own triggers. Reproduce with `python3 tools/check_docs.py` and the checked-in fixture steps with their stated dependencies and temporary roots.

<a id="rust-foundation"></a>
#### How do I replay batches 01a and 01b?

The [Rust job](../../../.github/workflows/rust-check.yml) runs on PRs into dev or main, pushes to dev and manual dispatch. From a clean checkout with Docker on Linux x86_64, use the image identity from the job. The following command mounts the checkout and writes disposable caches, a virtual environment and Cargo output. Run it in a disposable clone.

```sh
image=$(awk '$1 == "container:" {print $2}' .github/workflows/rust-check.yml)
docker run --rm --platform linux/amd64 -v "$PWD:/repo" -w /repo "$image" bash tools/rust_ci.sh
git status --porcelain --untracked-files=all
```

The [bootstrap](../../../tools/rust_ci.sh) verifies uv, cargo-deny, rustup and the Rust distribution manifest. It compares the installed component records with the pinned hashes. The Python project is tooling only. `uv sync --locked --no-build` installs Nox from the hashed lock. Inside that environment `uv run --locked --no-build nox -s rust` runs the [same session](../../../noxfile.py) in both settings. The graph must contain one private core with no features or runtime or build dependencies. All other packages must come from the locked registry. The advisory check fetches current RustSec data and records its revision and time. A new advisory can change the verdict even for unchanged source.

The [core](../../../rust/crates/jiesheng-core/src/lib.rs) distinguishes absolute zero-based bit offsets, octet counts, half-open spans, stable root and use paths, and optional error locations. A span grants no access. Corpus setup checks the [shared inventory](directory-ownership.md#vector-v1) and malformed records before the [Rust tests](../../../rust/crates/jiesheng-core/tests/records.rs) consume the same bytes in both profiles. Use the full session for acceptance. Running `cargo test` alone omits digest admission and malformed-input checks. A rejected envelope fails setup. A well-formed record requesting 8 in three bits must pass setup with a private range-error expectation at bit zero. The [Rust replay](../../../rust/crates/jiesheng-core/tests/records.rs) now executes 22 unmetered primitive cases, including the seven from 01a, before inspecting each expected branch. Compare the return, exact cursor, bytes and ownership or the private fault, ordinal, absolute bit and unchanged state. No budget or publication machinery is present.

**01b supported scope.** The [wire module](../../../rust/crates/jiesheng-core/src/wire.rs) provides checked positions, regions and cursors. A live root has a distinct lifetime. Entering a child gives it a fresh origin and identity. Narrowing a bound preserves the origin and invalidates foreign cursors. Both exits restore parent access. [Scalar operations](../../../rust/crates/jiesheng-core/src/wire/scalar.rs) implement the [wire contract](../architecture/wire-primitives-design.md) and [encoding orders](../language/encoding-rules.md) for unsigned widths 1–64. The map stages changes to at most nine octets and their masks before committing a single explicit write. [Local tests](../../../rust/crates/jiesheng-core/tests/records/properties.rs) cover both field orders, independent binary numerals, late conflicts, gaps, exact tails and the [RV-02 controls](../runtime/rust-runtime.md#frame-access).

WIRE-017 and WIRE-019 cover local conflict and exact-end observations only. Load admission, complete Sequence behavior, signed and wide numeric forms, variable strings, typed values, metering and public fault projection remain outside this slice. The borrowed byte iterators and frame lifetime discipline need separate library and source correspondence review under [model admission](../verification/formal-verification.md#model-admission). No bounded or source claim is registered.

#### Inputs and lock owners

Apply [reproducibility tiers](directory-ownership.md) to the evidence being claimed. Use a separate locked environment per lane. A moving runner label is a scheduling hint, never the identity of the image that passed.

| Owner | Source and resolution rule |
|---|---|
| Core maintainer | Official Rust distribution 1.101.0 including rustfmt and Clippy in rust-toolchain.toml. Root workspace manifest selects features and crates.io versions. Commit Cargo.lock with checksums. Verify the resolved graph and reject POC edges, including build and development edges. |
| Schema maintainer | Upstream protoc 37.1 release, matching includes and generators per §4. Pin archive digests, roots, include order, flags and generation environment in the generation lock. Regenerate each root twice. Compare raw evidence and logical inventory. Keep grpcio-tools 1.86.1 / protoc 35.1 in a separate comparison environment. |
| Binding maintainer | [Target baseline](#target-b1) from official CPython 3.14.11 GIL and reviewed PyPI artifacts. Pin protobuf 7.37.1 upb, PyO3 0.28.3 via Cargo, Maturin 1.12.6 via pyproject.toml, and Python tooling including Nox via hashed uv.lock. Verify installed backend, interpreter and ABI. |
| Assurance maintainer | [T8 pins and trust review](../verification/formal-verification.md#rust-source). Freeze upstream revisions, toolchain archives, solver, Lake and backend dependency locks, build recipes and image digests in the proof environment. Do not replace the shipping toolchain. |
| CI maintainer | Use upstream release checksums and a reviewed tool lock for standalone binaries, including uv, cargo-deny, actionlint and typos. Lock markdownlint-cli2 and its complete dependency graph when enabled. Pin Actions by full commit and images by digest or immutable native image identity. Record advisory database revision and retrieval time. No floating fallback. |

Outside the 01a inputs above, no generated lock is implied. Before enabling a lane, require exact resolutions, licenses, provenance and a clean replay. Refresh pins by review with old and new evidence on the affected scope. A compiler, target or contract change also invokes the applicable frozen-design review.

#### Local and CI invocations

Use the same locked Nox session locally and in Actions. Only the Rust row is enabled here, limited to the 01a and 01b scope above. The remaining rows describe future sessions. Resolve named inputs from the reviewed manifest and archive the expanded command line. Start with the smallest applicable set, adding consumer checks as their batches arrive.

| Trigger and matrix | Session and principal commands | Required result |
|---|---|---|
| Documentation, workflows or tooling on Linux | `nox -s docs` runs `python3 tools/check_docs.py`, then `markdownlint-cli2`, `typos` and `actionlint` on their configured paths as enabled | Block broken references, affected text or workflow errors. Preserve the current fixture checks. |
| Schema, options, generator, imports or Reader D on Linux | `nox -s schema` replays locked generation per root and the independent raw/typed inventory, then compares deterministic outputs and negative mutations | Block provenance drift, lost extensions, wrong order and unexpected acceptance. A matching count cannot pass. |
| Core, locks or vectors on Linux x64, then each claimed target | `nox -s rust` runs `cargo fmt --all --check`, `cargo clippy --locked --workspace --all-targets -- -D warnings`, `cargo deny check`, `cargo test --locked -p jiesheng-core --no-default-features` and its `--release` counterpart | Block lint, dependency, vector, state, failure-prefix or profile discrepancies. Check the actual shipping feature graph separately. |
| Registered bounded items or callees on Linux x64 | `nox -s bounded` runs `cargo kani -p jiesheng-core --lib --no-default-features --exact --harness <qualified-name> --unwind <bound>` per registered case | Block the scoped check on a counterexample, unreachable success or refusal witness, failed unwind assertion, unsupported operation, timeout or missing result. |
| Registered source claims, tools, models or assumptions on Linux x64 | `nox -s refinement` records stable `cargo rustc --locked -p jiesheng-core --lib --target x86_64-unknown-linux-gnu --release --no-default-features -- --emit=mir`. From the core crate run `charon cargo --preset=aeneas --sysroot miri -- --locked --release --no-default-features --lib --target x86_64-unknown-linux-gnu`, then `aeneas -backend lean <file.llbc>`, then `lake build` in the isolated proof project. | Require correspondence review, complete axiom inventory and replay. Missing translation, a stale binding or an unchecked assumption blocks that claim. |
| Python, binding, shared vectors or core changes on qualified CPython | `nox -s python` runs `ruff format --check`, `ruff check`, `pyright`, `python -m pytest --cov=jiesheng_codec tests/python` | Block API, generated-class, stub, presence, ownership, projection or delivery regressions. Compare the same [vector bytes](directory-ownership.md#vector-v1). |
| All five rows on binding, build, artifact, policy, ABI, feature, dependency or packaging changes and before release | `nox -s package` must run the complete [§4.5.6 distribution acceptance sequence](#target-b1) for each row, including the pinned interpreter, binary-only hash-checked install and isolated installed tests. | Require native dependency and tag inspection, import origin, type navigation, capacity, lifetime and failure checks. Removing the wheel and leaving a hashed source distribution must fail. A policy-only change must trigger qualification. Any missing row blocks delivery. |

For the initial bounded suite quantify one octet over all 256 values, valid 3+5 writes in both orders, an invalid high value 8, and two successive precharges with exact, one-short, zero and simultaneous deficits. Record full integer widths, symbolic choices, explicit loop bounds per harness, assumptions and reachable witnesses. Derive unwind limits from the selected bodies including loop exit tests. Keep unwind checks enabled. Do not prune a failing path to achieve a pass.

<a id="verification-gates"></a>
#### What must fail even when a tool exits successfully?

**Harness identity and witnesses.** On the pinned native Linux x64 host require exactly one result for each registered package, library target, resolved features and [fully qualified harness](https://github.com/model-checking/kani/blob/64ba3483a3c3383f5d6d1b2fc3360fc9b2799567/kani-driver/src/args/mod.rs#L262-L264). Reject missing, duplicate or unexpected identities. Compare all required assertion and cover IDs with the manifest, including reachable success and refusal witnesses for the suite. Require every registered cover to be satisfied. [Substring selection](https://github.com/model-checking/kani/blob/64ba3483a3c3383f5d6d1b2fc3360fc9b2799567/kani-driver/src/metadata.rs#L203-L220) can select a different harness and [an unsatisfiable cover](https://github.com/model-checking/kani/blob/64ba3483a3c3383f5d6d1b2fc3360fc9b2799567/kani-driver/src/call_cbmc.rs#L1350-L1364) can coexist with overall success. Delete a harness but leave a near match, then separately make the denial branch unreachable. Both changes must fail the gate.

**Actual compiler inputs.** Before registering a proof, compare the following three records against the [source binding](../verification/formal-verification.md#rust-source). Capture compiler identity, target, profile, actual flags, resolved cfg and features, source and lock digests, sysroot identity and selected library bodies for each invocation. Keep separate build roots. Start with a locked dependency graph and reject graph or lock drift even where a tool has no lock switch.

| Build | Required comparison |
|---|---|
| Rust 1.101.0 | Require the release library with overflow checks explicitly on and panic unwind. Inspect the effective invocation. [Cargo forwards extra arguments only to the final target](https://doc.rust-lang.org/cargo/commands/cargo-rustc.html). Collect each relied-on dependency body separately or name its reviewed external contract. |
| Charon nightly | Set `CHARON_MIRI_SYSROOTS` to the approved full-MIR directory for the pinned nightly and target. Check its target subtree and digest before the run. Verify the [driver split](https://github.com/AeneasVerif/charon/blob/bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9/charon/src/bin/charon-driver/driver.rs#L228-L246). Target translation must use that exact root without code generation. Host build scripts and procedural macros must use the separately pinned host sysroot with code generation. Never pass the Miri directory as a generic custom sysroot. Record and verify both effective roots. Reject absence or [fallback to the normal sysroot](https://github.com/AeneasVerif/charon/blob/bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9/charon/src/bin/charon/toolchain.rs#L153-L220). Map pre- and post-transformation control flow. [Reconstructed operations](https://github.com/AeneasVerif/charon/blob/bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9/charon/src/options.rs#L318-L322) can lose unwind detail and the [preset](https://github.com/AeneasVerif/charon/blob/bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9/charon/src/options.rs#L599-L615) hides allocator detail. Check normal cleanup, panic exclusion and actual allocation independently. |
| Kani beta | Record the harness-only cfg and compare reachable production bodies. [Kani forces panic abort](https://github.com/model-checking/kani/blob/64ba3483a3c3383f5d6d1b2fc3360fc9b2799567/kani-driver/src/call_single_file.rs#L215-L234). Restrict the result to the checked bounds and paths. It supplies no evidence for panic unwinding. |

Change one feature, transitive dependency or sysroot at a time. Each mutation must invalidate the affected bindings before evidence can be reused. An unexplained difference blocks source attribution. A cached proof result cannot discharge a changed binding. Require a clean replay for qualification. Exercise the [early-write and destructor-only controls](../verification/formal-verification.md#event-simulation) even when the terminal state compares equal.

For PRs into dev and pushes to dev run affected lanes and downstream consumers. Changes to shared locks or an unclassified path require the full relevant matrix. Serialize by workflow and ref, cancel obsolete PR runs only. A reviewed manual run at an immutable SHA reproduces a failure or exercises all rows. Require the same checks for a future release candidate plus separate approval. Never release from this plan. Keep POC path/manual runs isolated at P0.

Gate each PR on applicable engineering checks and any already registered assurances it touches. An unregistered proof remains open and cannot be reported as passing. Lean completion is independent of engineering design acceptance. Retain the commit and tested tree, commands, locks, image and CPU, manifest digests, vector revisions, negative results, counterexamples, proof disclosures, logs, artifact hashes and review links. Record both PR head and tested merge tree. Preserve durable provenance, reviewed conclusions and reproduction inputs with the claim beyond transient job retention. Follow the transient output rules in Directory Ownership §3.2. Missing records require replay.

**Batch boundary.** Before 01 review the permitted subset, reference cuts, independent vector shape, reviewer responsibilities and negative gate criteria. The Owner authorized through the 01b primitive slice. Later slices need separate authorization. Require the actual locked builds, counterexample runs, correspondence and axiom checks when qualifying their respective lanes. Keep unqualified paths open. Native minimum-system checks gate the corresponding delivery claims.

#### Native floor preflight · 2026-12-31

Compare the [hosted runner catalog](https://docs.github.com/en/actions/reference/runners/github-hosted-runners), [runner images](https://github.com/actions/runner-images) and [manylinux images](https://github.com/pypa/manylinux) with §4. This is a catalog check. Repository entitlement, a matching private pool, immutable image identities and native installation have not been verified.

| Required row | Candidate and missing evidence |
|---|---|
| Linux x86_64 | ubuntu-24.04 with pinned quay.io/pypa/manylinux_2_28_x86_64. Qualify a separate clean glibc 2.28 installation environment. |
| Linux aarch64 | ubuntu-24.04-arm with pinned quay.io/pypa/manylinux_2_28_aarch64. Verify native CPU and the same clean floor. |
| Windows 11 x64 | Need an isolated Windows 11 x64 runner with MSVC v143, UCRT and the specified runtime. Hosted Server and Windows on Arm cannot certify this row. |
| macOS 13.0 arm64 | Need native Apple Silicon at the floor. A newer host can check build targeting only. |
| macOS 13.0 x86_64 | Need native Intel at the floor. Neither translation nor a newer Intel host verifies installation at 13.0. |

Before an installed claim check the actual OS, architecture, libc or SDK, runtime, interpreter patch, wheel tags and dependency hashes. Use isolated ephemeral environments for reviewed revisions. Never send untrusted PR code to privileged private runners. An unavailable floor stays blocked without narrowing the promised matrix.

## 8. Branch and change workflow

- `main`: reviewed stable baseline and eventual release source.
- `dev`: long-lived integration branch for repository design, approved implementation work, and cross-component integration.
- Short-lived branches are cut from `dev`; PRs target `dev`.
- Only reviewed release/acceptance PRs move `dev` into `main`.
- Keep the existing `design/rust-generic-codec-20261228` branch for Draft PR #1. GitHub's connected write surface does not provide a safe in-place branch rename; creating `dev` at the exact reviewed commit preserves the PR head and history. Do not delete the old branch while PR #1 references it.
- POC PRs #2 and #4 remain isolated from the production design branch until separately reviewed and dispositioned.

## 9. Decisions still requiring review

1. Approve or revise the [first delivery matrix](#target-b1) and its exclusions.
2. Reconsider abi3 only under the expansion condition in that matrix.
3. Rust Protobuf/Descriptor implementation and unknown-option preservation guarantees.
4. Independent review of the [Python boundary](#python-rust-binding), supported backend matrix and measured target limits.
5. Whether one Rust core crate remains sufficient after the first production vertical slice.
6. Static tool versions and exact CI job split.
7. Wheel compatibility and release policy.

No production implementation should begin solely because this directory proposal exists. The generic Codec semantic design and the repository/package architecture must both pass their respective review gates.
