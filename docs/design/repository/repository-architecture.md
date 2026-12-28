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

The generation and runtime boundary is fixed at the repository-architecture level:

- DescriptorSet generation is an external preparation/build step. It uses the pinned Schema snapshot and a separately pinned generator toolchain. The Codec library does not bundle or invoke `protoc`.
- The caller supplies serialized DescriptorSet bytes to the Python `Load` facade. The Python facade passes the bytes to Rust Core; Core parses and validates them in memory. Rust Core does not accept filesystem paths as its core contract and does not perform file I/O or generation.
- Local/CI generated output is transient under the ignored `target/schema/<snapshot-id>/` path. CI may retain it as a run-scoped artifact with provenance metadata. It is not checked into the source tree by default.
- No protocol-specific generated Rust/Python model code is compiled into the package from NAS/PFCP Schema snapshots. DescriptorSet is data consumed by the generic engine, not generated application code.
- A future Python file-loading convenience API would be an outer I/O adapter only. It must read the bytes and delegate to the same byte-based Load contract. This convenience API is not part of the initial required contract.

## 5. Test, vector and benchmark ownership

- Rust unit and integration tests live with the owning Rust crate. Crate-local `tests/fixtures/` may contain only Rust harness/setup data.
- Public Python API, packaging, and binding-boundary tests live under `tests/python/`. Python-only harness/setup data may live under `tests/python/fixtures/`. Test the installed/editable public package boundary; do not import Rust internals from Python tests.
- `tests/vectors/<protocol>/<message>/<case-id>/` is the single canonical, language-neutral conformance corpus. Rust and Python test suites consume it read-only. Do not copy the same wire bytes or expected protocol outcomes into language-specific fixture directories.
- Keep Decode and Encode oracles independent: Decode vectors assert independently expected field identity/presence/typed value and consumed boundary from exact wire bytes; Encode vectors assert exact expected wire bytes from an independently specified semantic input. Round-trip tests are supplementary and cannot replace either oracle.
- Every vector must carry normative/contract provenance, stable identity, relevant Schema snapshot identity/hash, exact bytes, and an independent review record. Expected results must not be generated from the implementation under test or the historical Go baseline. Changes require evidence-backed review.
- The on-disk vector manifest must reuse the generic Codec's approved language-neutral value model. Its exact serialization and versioned file schema are a separate design decision required before the future `tests/vectors/` directory is created.
- POC-only fixtures remain under `experiments/poc/fixtures/`. A POC fixture can enter the canonical corpus only through a separate reviewed promotion that establishes normative provenance and independently authored expected outcomes. POC results alone are not conformance evidence.
- Production packages must never load repository test vectors or test fixtures at runtime.
- Pinned protocol Schema snapshots remain under `examples/`; they are not generated output.
- DescriptorSet generation output is written to ignored `target/schema/<snapshot-id>/` and is transient. The production library receives caller-supplied serialized DescriptorSet bytes; it does not invoke a generator or read a path in Rust Core.
- Production benchmarks live under `benches/` and measure Load separately from warm Decode and Encode.
- Historical feasibility POCs live only under `experiments/poc/`. They are not imported by production crates and are not conformance evidence.

Generated DescriptorSets, wheel files, build output, benchmark scratch output, and test caches are not committed unless a specific reproducibility requirement justifies a checked-in artifact. Pinned source Schema and provenance records are committed.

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

Use one version source per tool. Apply the CI reproducibility tiers defined in the ownership policy: production and decision-grade workflows pin Actions to full commit SHAs and pin exact toolchain/container versions; an exploratory P0 workflow may remain floating only when its non-hermetic status and evidence limits are explicit. Use `noxfile.py` as the cross-platform task entry point rather than requiring GNU Make on every developer platform. Pin Python development tools with `uv.lock`. Avoid adding every available checker at once; each tool must have a clear failure class and a documented local command.

## 7. CI design

Separate the workflows by responsibility:

1. **docs-check.yml** — Markdown, spelling, local links, bilingual document parity.
2. **rust-check.yml** — formatting, Clippy, Rust unit/integration tests, dependency policy.
3. **python-check.yml** — Ruff, Pyright, pytest, package metadata checks.
4. **wheel-build.yml** — platform wheel matrix, install built wheel, run Python API smoke tests.
5. **schema-check.yml** — runs on changes to `examples/**`, generator lock/configuration, or generation scripts; verifies pinned provenance, generates DescriptorSets into `target/schema/<snapshot-id>/`, validates generation success by generating twice in clean output directories and comparing SHA-256 hashes, and may upload run-scoped artifacts. Byte-for-byte drift comparison is required only if an approved checked-in baseline exists.
6. **poc.yml** — feasibility experiments only; path-filtered to `experiments/poc/**` and manual dispatch.
7. **release.yml** — tag/release process after Owner approval.

The current `poc.yml` is a P0 exploratory exception, not a hermetic workflow. Its recorded tool versions are descriptive only. Do not use its results as decision-grade performance evidence. Before POC results are promoted into an implementation decision or public performance claim, a separate change must harden it to P1 as specified in the directory-ownership policy. This governance PR does not change the POC workflow.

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
