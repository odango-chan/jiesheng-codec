# Repository Architecture — Python Distribution and Rust Engine

**Status:** Proposed repository architecture. This document does not authorize production implementation.  
**Scope:** Source ownership, Python distribution, Rust workspace, binding boundary, tests, tooling, and CI.  
**Normative Codec semantics:** `../language/semantic-contracts.md`. This document must not redefine them.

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
├── formal/lean/                   # Language proofs and axiom checks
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

Conceptual Python surface:

```python
codec = jiesheng_codec.load(schema_source, limits=None)
decoded = codec.decode(message_bytes, limits=None)
encoded = codec.encode(message_value, limits=None)
```

The exact argument classes remain subject to the SourceContract and resource design. There is no `profile=` or `context=` argument in the V1 public API.

### 3.2 Build backend and wheel strategy

Working proposal: use **Maturin + PyO3** for a mixed Python/Rust package. Configure the project root `pyproject.toml` with `python-source = "python"` and the extension module name `jiesheng_codec._native`. The binding crate is selected through the Maturin manifest path.

Build platform wheels in CI for the supported OS/architecture matrix. Initial candidates are Linux x86_64/aarch64, Windows x86_64, and macOS arm64/x86_64. The exact matrix and manylinux baseline must be confirmed against the supported deployment environments.

Evaluate PyO3's stable ABI (`abi3`) to reduce the number of Python-version-specific wheels. Do not enable it until the minimum supported Python version and the required C/Python APIs are fixed. A provisional Python support floor of 3.10 may be evaluated, not treated as frozen.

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

1. **docs-check.yml** — Markdown, spelling, local links, engineering source integrity and bilingual parity for publication editions.
2. **rust-check.yml** — formatting, Clippy, Rust unit/integration tests, dependency policy.
3. **python-check.yml** — Ruff, Pyright, pytest, package metadata checks.
4. **wheel-build.yml** — platform wheel matrix, install built wheel, run Python API smoke tests.
5. **schema-check.yml** — runs on changes to `examples/**`, `tests/fixtures/upstream/**`, `tests/fixtures/language/**`, generator lock/configuration, or generation scripts; validates Schema provenance and generation according to the artifact lifecycle and deterministic-generation requirements in [Directory Ownership and Artifact Governance](directory-ownership.md), section 3.2.
6. **poc.yml** — feasibility experiments only; path-filtered to `experiments/poc/**` and manual dispatch.
7. **release.yml** — tag/release process after Owner approval.
8. **[language-lean.yml](../../../.github/workflows/language-lean.yml)** — check proof sources for [Phase 1](../verification/formal-verification.md#proof-start) on PRs to dev.

<a id="lean-check"></a>
### Lean kernel and assumption checks

With Python 3 and the [pinned Lean](../../../formal/lean/lean-toolchain) on PATH, run `python3 formal/lean/check.py` at the repository root. The driver reads the version and compiles the modules in order with fresh local outputs. A version or source inventory mismatch, a Lean error, a missing required declaration, an unexpected axiom report or an unapproved dependency fails the job. Use top-level named `theorem` declarations, one namespace per file. The driver checks all 22 ledger identifiers against named Lean entry points, module links and historical routing counts. It audits named proofs with `#print axioms` and separately traverses each compiled module with `Lean.collectAxioms`, including private and generated theorems. Local axioms fail even if unused. Review all declaration and driver changes together. A source scan cannot certify arbitrary Lean metaprograms.

The job checks the PR head. It records the revision, input hashes and tool versions. The hosted image is mutable. This is non-hermetic proof replay, with no timing, release or implementation claim. Keep build products ephemeral and attach the exact run to the review.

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
4. Python-facing value model and error mapping.
5. Whether one Rust core crate remains sufficient after the first production vertical slice.
6. Static tool versions and exact CI job split.
7. Wheel compatibility and release policy.

No production implementation should begin solely because this directory proposal exists. The generic Codec semantic design and the repository/package architecture must both pass their respective review gates.
