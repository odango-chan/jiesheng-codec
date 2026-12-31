# Baseline and acceptance record

Publication: **Jiesheng Schema Language and Authoring Guide** / **《结绳 Schema 语言与编写指南》**

Working branch: `publication/schema-guide-20261231` · Target: `dev` · Status: drafting the first bilingual edition for Owner review.

This record was written after checking the live repository and Issue #40 on 2026-12-31. It pins the inputs used by this edition. It is not a new technical ruling and does not advance any acceptance status.

| Input | Fixed revision | What this edition uses it for |
|---|---|---|
| Publication branch base (start of edition) | `7a735abf5101b7697dfbc9a0894f085fdfcf49d1` | The #54 merge is the base of this work. The branch was cut from this exact commit. |
| Current `dev` at final inspection | `eb844ace93828a60fc0056adf5e7bd30dcb2baea` | After the branch started, `dev` merged #44 as a PROPOSED design proposal (`23363551`), #57 and #58. `examples/NAS/` and the root/docs/publications governance files are unchanged between `7a735ab` and this head; the edition remains pinned to its base. |
| Language V1 freeze | `324353811ead75630206fa61f230cd9049f1f6ea` | Declarations, typed constraints, encoding rules, admission and semantic contracts. |
| #7/#39 restricted acceptance | `a3561bf5e01bfa77fcb71779a4722d547c0aeb0c` | Accepted NAS restricted structural mapping and delegate handoff; no production or full-conformance claim. |
| Documentation governance | `9db1eaffd852e8167213223cb20b388e1d3dcca5` | Root, `docs/` and `docs/publications/` AGENTS.md. Current `dev` applies the same governance. |
| #54 merged candidate | `d81f0d287369b4aff1db3630acdd64aa3c27ec20`, merged by `7a735abf5101b7697dfbc9a0894f085fdfcf49d1` | Native Edition 2023 NAS example carrier and its isolated verification. |
| Upstream NAS snapshot | `73b5a7cba27c92217933cec87d414cf408812888` | Source identity of the vendored snapshot under `tests/fixtures/upstream/NAS/`. |

## 1. Current NAS Schema actually used

At `7a735abf5101b7697dfbc9a0894f085fdfcf49d1`, `examples/NAS/` contains **69 `.proto` files**:

- **58 entry files** under `entry/`, each carrying one `(codec.PROFILE)` root with `VERSION:"RC1"` and `RESTRICTED:true`.
- **11 shared files**: `core/options.proto`, `nas_5gmm.proto`, `nas_5gmm_common.proto`, `nas_5gmm_ies.proto`, `nas_5gsm.proto`, `nas_5gsm_common.proto`, `nas_5gsm_ies.proto`, `nas_common_ies.proto`, `nas_format.proto`, `nas_rc1.proto`, `nas_rules.proto`.
- The Git tree object for `examples/NAS` is `83f57040ccc6de653c5b97b7b4f554be11e41746`.

The package is `ca.protocol.nas.v1`, with the option package `ca.protocol.nas` and common option package `codec`. The module metadata records **Schema version 2.4.0**, **3GPP TS 24.501 V19.6.2**, and Registry v8. The ACL example files are Edition 2023; the language contract, not the syntax token `optional`, determines presence.

The import closure of `entry/AuthenticationRequest.proto` is:

`entry/AuthenticationRequest.proto` → `nas_5gmm.proto`, `nas_5gsm.proto`, `nas_rules.proto`, `core/options.proto`; transitively `nas_rc1.proto`, `nas_5gmm_common.proto`, `nas_5gmm_ies.proto`, `nas_5gsm_common.proto`, `nas_5gsm_ies.proto`, `nas_common_ies.proto`, `nas_format.proto`, and `google/protobuf/descriptor.proto`.

That is 12 local source files plus descriptor.proto. The main example uses a fresh include root per generation; NAS and NEWNAS are never compiled together.

## 2. Accepted, frozen, superseded and unaccepted

| Layer | Status | Evidence and consequence for this book |
|---|---|---|
| Language V1 | **FROZEN** at `32435381` | The typed option vocabulary, eight value/representation domains, encoding rules, admission and error contracts are fixed. The book explains them; it does not amend them. |
| NAS restricted structure and delegate handoff | **ACCEPTED IN LIMITED SCOPE** at `a3561bf5` | #7/#39 accepted the structural mapping and explicitly bounded delegate handoff. The public lifecycle stays Load / Decode / Encode. Accepted structure does not prove full protocol conformance, interoperability, reassembly or a production runtime. |
| Edition 2023 carrier | **MERGED AS AN ISOLATED EXAMPLE CARRIER** at `7a735ab` | #54 evaluates native Edition 2023 on all NAS example roots. The default is EXPLICIT; 406 annotations retain IMPLICIT. This is a Schema carrier choice and evidence about generated descriptors/classes, not approval of a production descriptor reader or migration. |
| Protobuf reader / production migration | **MERGED AS PROPOSED DESIGN; NOT DELIVERED** | #44 merged into `dev` at `23363551` as “已合入 dev · 设计提案 PROPOSED”. Its actual Python/Rust execution, renderer behaviour and formal discharge remain open under #9/#43. It is not production-reader or runtime acceptance and is not used as an accepted implementation contract here. |
| Production Codec and runtime | **NOT ACCEPTED** | The book labels Python observations as generated-class observations and wire layouts as contract derivations unless a run is explicitly recorded. It does not claim Encode/Decode execution by the production Codec. |
| Cross-platform wheel, IDE jump, formal proof | **NOT ESTABLISHED AS DELIVERED IN THIS EDITION** | Generated Python stubs and a local IDE/type-resolution check are authoring aids, not product acceptance. #54's isolated environment was Linux x64, CPython 3.14.11 and protobuf 7.37.1. |

## 3. #54 final ruling and review evidence

The final candidate at `d81f0d28` records the following in PR #54 and its merged files:

- `638` earlier scalar-presence changes plus `53` previously held scalars give **691 explicit-state changes**. The 53 are 5 fixed values, 1 measured length, 17 selectors and 30 indicator bits.
- **406 implicit overrides** remain: 198 header/spare slots, 98 derived/assertion values, 7 receive-only/storage values and 103 support/metadata fields. A separate 11 Checked-derived values remain explicit.
- The first candidate at `958c2275` used counts 638/459. That result is historical and **must not** be used as the current classification. The reviewed 691/406 account supersedes it. `experiments/poc/editions-53/nas.py` asserts the reviewed keys and roles.
- Four workflows at head `d81f0d287369b4aff1db3630acdd64aa3c27ec20` all concluded `success`: [Editions carrier study](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944723762), [Layered schema fixture](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944723841), [Documentation integrity](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944723773) and [Jiesheng Rust vs Go POC](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944723886). PR #54 reports three independent re-reviews supporting the isolated example and 201 artifacts.
- The test environment was Linux x64, CPython 3.14.11 and protobuf 7.37.1. The 691 pairs describe **observable states** such as absent vs. explicit `false`, `0` or empty bytes. They do **not** mean that 691 fields must always be assigned by a caller. Protocol M/C/O and input obligations are separate from Protobuf presence.

The merge commit itself is `7a735ab...`. A post-merge `Layered schema fixture` run [52968453280](https://github.com/odango-chan/jiesheng-codec/actions/runs/52968453280) also reports `success` at this commit.

## 4. Scope and excluded claims

The book is a NAS/NEWNAS first-stage authoring guide. Its executable authoring examples target the accepted, current `examples/NAS/` Schema. The protocol baseline is TS 24.501 V19.6.2. NEWNAS is a separate proto3 control with its own scope and is not used to fill gaps in the NAS examples.

PFCP and NGAP appear only as future-extension boundaries. PFCP has a bounded reuse study; NGAP has an architecture feasibility assessment. This edition does not present PFCP/NGAP Schemas, import closures, wire vectors or support claims.

This edition does not modify Language V1, the frozen upstream snapshot, the NAS/NEWNAS Schema, #38, #44 or product code. It will not merge, release or close Issue #40. The only publication outputs are under `docs/publications/schema-guide/` and its build workflow.

## 5. Reproducible publication checks

- **Python generated classes:** generated with `grpcio-tools 1.86.1` (embedded protoc 35.1) under CPython 3.14.7 and protobuf 7.37.1; the same pin is used by the current project requirements. A separate compatibility path uses protoc 37.1 for the PDF/Schema build. The observed output is saved with the example and reproduced by CI.
- **Wire examples:** the 7-byte Authentication Request baseline is compared with the bounded audit witness and re-derived from the merged Schema. The 24-byte variant adds optional RAND. They are **contract derivations**, not calls to a production Codec. See `examples.md`.
- **PDF build:** XeLaTeX with the pinned v1.5 theme assets in `theme/v1.5/`; fonts are checked against the 17-entry manifest. The CI build runs in a clean Ubuntu environment and uploads PDFs plus the overview artifacts.
- **Overview:** Python-pptx creates the editable 16:9 deck; LibreOffice produces its vector PDF in CI. Speaker notes and the follow-up deck plan live beside the overview source. Visual/technical review and known limits are recorded under `reviews/`.
