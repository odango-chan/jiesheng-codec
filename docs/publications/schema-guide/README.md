# 《结绳 Schema 语言与编写指南》 · Jiesheng Schema Language and Authoring Guide

**Status: Draft for Owner review.** Working branch `publication/schema-guide-20261231`; target `dev`. This branch is not merged or released and Issue #40 remains open.

This directory contains the first bilingual edition of the authoring guide for protocol engineers who already read 3GPP NAS message tables. The two editions are independent books, not mirror-language appendices. They share the same cases, vector figures, checked code, source/evidence map and baseline.

The main thread is `AuthenticationRequest`: TS 24.501 V19.6.2 table 8.2.1.1.1 → the current Schema → a concrete structured value → **7 NAS octets without RAND / 24 octets with RAND**. ABBA LV/TLV and QoS Rules supply the use-site and composition cases. Chapter 5 is the standalone presence chapter **“Is omitted the same as written 0?”**.

## Read the edition

| Deliverable | Where |
|---|---|
| Chinese PDF, complete Chinese TeX | [jiesheng-schema-guide.zh-CN.pdf](out/jiesheng-schema-guide.zh-CN.pdf) · [main.zh-CN.tex](main.zh-CN.tex) · [zh-CN/](zh-CN/) |
| English PDF, complete English TeX | [jiesheng-schema-guide.en.pdf](out/jiesheng-schema-guide.en.pdf) · [main.en.tex](main.en.tex) · [en/](en/) |
| One-slide 16:9 Chinese overview | [overview PPTX](out/jiesheng-schema-guide.overview.pptx) · [vector PDF](out/jiesheng-schema-guide.overview.pdf) |
| Speaker notes and follow-up deck plan | [speaker notes](overview/speaker-notes.md) · [follow-up plan](overview/follow-up-plan.md) |
| English terminology ↔ figure correspondence | [terminology map](overview/terminology-map.md) |
| Source and deliverables archive | [schema-guide-sources.tar.gz](out/schema-guide-sources.tar.gz) |
| CI build summary | [build-summary.json](out/build-summary.json) · [tool versions](out/tool-versions.txt) |

The editable overview uses native shapes and text only (51 shapes at this revision); its PDF is vector text plus vector drawings. The speaker notes are also embedded in the PPTX.

## Frozen and accepted inputs

| Input | Revision | What it controls |
|---|---|---|
| Working-branch base (start of edition) | `7a735abf5101b7697dfbc9a0894f085fdfcf49d1` | #54 is merged. All examples and source line references were checked here. |
| Current `dev` at final inspection | `eb844ace93828a60fc0056adf5e7bd30dcb2baea` | `dev` later merged #44 as PROPOSED design (`23363551`), #57 and #58; `examples/NAS/` and the governance files are unchanged from the branch base. |
| Language V1 freeze | `324353811ead75630206fa61f230cd9049f1f6ea` | Declarations, encodings, admission and semantic contracts. Not modified. |
| #7/#39 restricted acceptance | `a3561bf5e01bfa77fcb71779a4722d547c0aeb0c` | Bounded NAS structure mapping and delegate handoff. Not full protocol conformance. |
| #54 final reviewed candidate | `d81f0d287369b4aff1db3630acdd64aa3c27ec20` | Edition 2023 carrier; 691 explicit-state pairs / 406 retained implicit exceptions. |
| Publication governance | `9db1eaffd852e8167213223cb20b388e1d3dcca5` | Root, `docs/` and `docs/publications/` AGENTS.md. |
| LaTeX v1.5 theme | `ca37b3e7852258c8ec4e16432fc5b0bbcca28a77` | Vendored `theme/v1.5/`; 17 fonts verified by SHA-256. |
| PPT v0.9 reference | `94f053d1a6b6909e30dd362fc9f92ac35fff4088` | Brand palette, 16:9 density and white-background conventions. |

The current `examples/NAS/` Schema closure has 58 entry files and 11 shared files (69 `.proto` files total), package `ca.protocol.nas.v1`, Schema 2.4.0, TS 24.501 V19.6.2, Registry v8. The Authentication Request import closure is documented in [baseline.md](baseline.md) and Chapter 1.

## What this edition demonstrates

- Reading a NAS table into M/C/O occurrences, formats, IEIs, field numbers and value bounds without confusing them.
- Writing an entry, imports and reusable type declarations in the current NAS option style; scalar/enum, bit view, SEQUENCE, CHOICE (`oneof` + selector), SEQUENCE OF and external delegation.
- Use-site binding: one `Abba` type is M LV in Authentication Request and O TLV with IEI `0x38` at the other two sites.
- QoS Rules composition: six operation codes, selected list, count, rule length, packet-filter content length, trailers, parent boundary, and the restricted unknown-component branch.
- Presence: Edition 2023 default EXPLICIT; field-level override; the final 691/638+53 and 406/198+98+7+103 account; 11 Checked-derived values remaining explicit; M/C/O versus PB presence versus caller duty.
- Reproducible generated-class evidence for unset, explicit false/0, empty child, ClearField, PB round-trip, selected empty oneof, empty list, fixed-value 30 and the 5GSM header boundary.
- Error ownership: protoc, Load, Encode, Decode, Unsupported, Delegate and procedure-level semantic conditions.

## Not accepted in this edition

The book does **not** claim production evidence for any of the following:

- a production Descriptor Reader or cross-platform toolchain;
- the production Jiesheng Codec Encode/Decode runtime, rollback or budget behavior;
- a cross-platform wheel, full IDE navigation product or complete pyright delivery;
- full NAS protocol conformance, real AMF/UE interoperability or reassembly;
- NEWNAS coverage beyond its separate scope;
- PFCP or NGAP Schema/support. PFCP #47 and NGAP #48 remain deferred; only their extension boundaries are named.

#54's isolated verification (Linux x64, CPython 3.14.11, protobuf 7.37.1, generated descriptors/classes and finite projections) is not production acceptance. #44 later merged into `dev` at `23363551` as a PROPOSED design proposal; actual Python/Rust execution, renderer behaviour and formal discharge remain open, and it is not production-runtime acceptance.

## Reproduce

### Python checks

The pinned compatibility environment is CPython 3.14.x, `grpcio-tools==1.86.1` (embedded protoc 35.1) and `protobuf==7.37.1`.

```sh
PYTHON=python sh docs/publications/schema-guide/examples/generate_nas_python.sh /tmp/nas_py
PYTHONPATH=/tmp/nas_py python docs/publications/schema-guide/examples/authentication_request/assign_value.py
python docs/publications/schema-guide/examples/presence/run_presence_probe.py
python docs/publications/schema-guide/examples/authentication_request/derive_wire.py
python docs/publications/schema-guide/examples/qos_rules/check_rule_shapes.py
```

Each command has a committed expected transcript under `examples/`; CI compares them byte for byte. The helper scripts are explicitly teaching/support code, not the Jiesheng Codec.

### Book and overview builds

With XeLaTeX and the theme fonts available:

```sh
python docs/publications/schema-guide/scripts/sync_code.py --check
python docs/publications/schema-guide/scripts/build.py --lang all --keep-build
python docs/publications/schema-guide/scripts/build_overview.py
```

`build.py` copies the pinned v1.5 theme into a fresh per-language build directory, verifies/downloads the 17 font manifest entries, compiles XeLaTeX three times without shell escape, rejects missing glyphs/undefined references/duplicate labels, and writes the PDFs to `out/`. Locally Tectonic 0.15.0 is used when XeLaTeX is absent; CI uses XeLaTeX and is the formal artifact source.

### GitHub Actions

[`.github/workflows/schema-guide.yml`](../../../.github/workflows/schema-guide.yml) runs on publication-branch pushes and Draft PRs to `dev`. The final clean build run is recorded in this README and the PR. It:

1. verifies the snippet manifest and replays all Python/helper transcripts;
2. builds both XeLaTeX PDFs from the pinned theme;
3. installs the theme fonts for LibreOffice and generates the editable PPTX + vector PDF;
4. validates searchability, embedded fonts, bookmarks, 16:9 overview geometry and editable slide content;
5. records tool versions, packages the sources and uploads the publication artifacts.

The formal artifact build is [run 52986420577](https://github.com/odango-chan/jiesheng-codec/actions/runs/52986420577) (success, head `db002e8`). Its artifact is [`schema-guide-publication`](https://github.com/odango-chan/jiesheng-codec/actions/runs/52986420577/artifacts); the committed `out/` PDFs, PPTX, vector overview, source/deliverables archive, summary and tool record are copied from that artifact. Tool versions: XeTeX 3.141592653-2.6-0.999995 (TeX Live 2023/Debian), Python 3.14.11, protobuf 7.37.1, grpcio-tools 1.86.1, python-pptx 1.0.2, LibreOffice 24.2.7.2, pdftotext 24.02.0.

## Source map and evidence

| Record | Use |
|---|---|
| [baseline.md](baseline.md) | Verified SHAs, Schema file counts, acceptance boundaries and non-claims. |
| [outline.md](outline.md) | Chapter structure, deliverables and phase plan. |
| [glossary.md](glossary.md) | Chinese/English terminology used by the editions. |
| [examples.md](examples.md) | E1–E6 example inventory, concrete values and observed evidence. |
| [sources.csv](sources.csv) | Complete eight-column chapter source map: both sections, alternatives, owner at commit, evidence, assumptions, ruling, limits. |
| [src map appendix](zh-CN/chapters/91-sources.tex) / [EN](en/chapters/91-sources.tex) | Readable printed form of the map. |
| `shared/code/sources.csv` | Each displayed snippet → full source path and exact line range; `sync_code.py --check` enforces it. |
| [PINS.txt](PINS.txt) | Short pin list for automated checking. |

## Review, layout and limitations

- [Technical review](reviews/technical-review.md) — independent AI review against the frozen/current sources.
- [Bilingual consistency review](reviews/bilingual-consistency.md) — independent AI reviewer comparing both editions, the figures and the overview.
- [Trial writing](reviews/trial-writing.md) — cold-read AI draft/review of PDU Session Release Request, including the mistake it repaired and the gaps it exposed.
- [Layout and build QA](reviews/layout-qa.md) — rendered-page checks, LaTeX log checks, font/search/bookmark checks and CI evidence.

All three reviewers were independent AI subagents, not external human reviewers. Their findings and fixes are recorded; Owner review and any external human review remain pending.

Known limits: production runtime/toolchain claims are outside this edition; PFCP/NGAP are boundary notes only; the local Tectonic PDFs are not the formal CI PDFs; the slide is one overview page, with only a plan for a future full deck. Pagination depends on language line breaking and need not match between editions; in this build both PDFs are 49 pages, with aligned section order, cases, numbers and conclusions.
