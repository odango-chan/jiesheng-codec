# Outline

Publication title: **《结绳 Schema 语言与编写指南》** / **Jiesheng Schema Language and Authoring Guide**

Subtitle: 从 NAS 消息表到 Schema、结构值与线上字节 / From a NAS message table to Schema, structured values and wire bytes.

The two editions are independent books with matching numbering, cases, figures and conclusions. The Chinese edition is not a commentary on the English edition, and the English edition does not rely on Chinese terms.

## Front matter

- Cover, edition notice and reading guide.
- Baseline and acceptance box: Language V1 freeze, #7/#39 restricted acceptance, #54 carrier ruling, unaccepted production parts.
- How to read the evidence labels: **accepted contract**, **generated-class run**, **contract derivation**, **not run**.

## Main chapters

| No. | 中文 | English | Main case and outcome |
|---|---|---|---|
| 1 | 从一条消息表开始 | Start from one message table | Authentication Request: extract the row structure, bind fields at their use sites and compute the 7-byte base and 24-byte RAND-present wire layouts. |
| 2 | 从声明到结构 | From declarations to structure | Read the Edition 2023 entry file. Explain Protobuf carrier vs. NAS wire encoding, field numbers vs. IEIs, and scalar, enum, BitN, SEQUENCE, CHOICE, SEQUENCE OF and reuse. |
| 3 | T/L/V 与使用位置 | T/L/V and the use site | Compare the same ABBA value as mandatory LV in Authentication Request and optional TLV with IEI 0x38 at the other accepted sites. Explain RAND TV, AUTN TLV and EAP TLV-E. |
| 4 | 组合、条件、计数与边界 | Composition, conditions, counting and boundaries | QoS Rules: rule wrapper, operation/count selection, packet-filter list, derived rule length, trailer placement and parent-boundary failure. |
| 5 | **没写，和写了 0 一样吗？** | **Is omitted the same as written 0?** | The independent presence chapter. M/C/O vs. Protobuf presence; #54 691/406 ruling; explicit/IMPLICIT override; Python cases for unset, explicit false, explicit 0, empty child, ClearField, round-trip, oneof and empty list. Includes Registration Request field 13. |
| 6 | Encode、Decode 与错误归属 | Encode, Decode and who owns the error | Load admission, Encode input errors, Decode first error and rollback, Unsupported vs. ordinary syntax error, semantic-only procedure conditions. |
| 7 | 用 Python 生成类编写结构值 | Authoring values with generated Python classes | Generate modules and stubs, assign values, check presence, inspect oneofs, avoid treating PB bytes as NAS wire, and use IDE navigation with its limits. |
| 8 | 从工作流到下一次发布 | From the workflow to the next edition | The end-to-end checklist, a short future-extension boundary for PFCP/NGAP, and the conditions for reopening a decision. |

## Appendices

- **A. Syntax quick reference** — task-oriented and keyword-oriented lookup; includes the single presence decision path required by Issue #40 §2.1.
- **B. Chapter source and evidence map** — each chapter, alternatives, owner at a fixed commit, evidence/counterexample, ruling and open limits.
- **C. Reproducible builds and example inventory** — tool versions, clean build commands, generated-file closure, wire derivation and limitations.
- **D. Exercises and answers** — one unseen M scalar, one O submessage and one conditionally present list, with answers and rationale.
- **References** — fixed standards, repository decisions, acceptance records, #54 CI evidence and templates.

## Delivered artifacts

1. `out/jiesheng-schema-guide.zh-CN.pdf` and full TeX source.
2. `out/jiesheng-schema-guide.en.pdf` and full TeX source.
3. `out/jiesheng-schema-guide.overview.pptx` (editable 16:9, Chinese) and `out/jiesheng-schema-guide.overview.pdf` (vector PDF).
4. `overview/speaker-notes.md` and `overview/follow-up-plan.md`.
5. `shared/` figure and reference sources; `sources.csv` and this record.
6. GitHub Actions build record and artifacts.

## Phase completion criteria

Phase 1 is complete when this outline, `baseline.md`, `glossary.md` and `examples.md` exist with pinned SHAs. Phase 2 is complete when both books compile with the shared diagrams and code examples. Phase 3 is complete when technical review, bilingual review and layout checks have recorded findings and dispositions. Phase 4 is complete when the clean CI build passes, artifacts are available and a Draft PR targets `dev` without merging.

