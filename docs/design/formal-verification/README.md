# Jiesheng Codec — Complete Design

This directory contains the complete protocol-neutral engineering design for Jiesheng Codec. It is the design source of truth for the current review cycle.

- English is the default canonical file. It has no language suffix.
- Chinese is maintained as a separate, technically equivalent `.zh-CN.md` file.
- Each semantic change must update both language files in the same change set.
- Keep sentences short. Put background, assumptions, and definitions before rules and conclusions.
- Do not begin Rust implementation until the complete generic design is reviewed and accepted as a whole.

## Design documents

1. [Architecture](architecture.md) · [中文](architecture.zh-CN.md) · [Grammar, lowering and proof design](grammar-coverage.md)
2. [Schema contract and normalized plan](schema-contract.md) · [中文](schema-contract.zh-CN.md)
3. [Independent semantics and proof context](formal-verification.md)
4. [Core model design](core-model-design.md)
5. [Semantic contracts](semantic-contracts.md)
6. [Rust runtime design](rust-runtime.md)
7. [Wire, Primitive, and Sequence design](wire-primitives-design.md)
8. [Existing NAS Schema mapping](nas-schema-mapping.md) · [中文](nas-schema-mapping.zh-CN.md) · [Framing and conversion](nas-framing.md) · [Verification inventory](../../../formal-verification/nas-inventory/README.md)
9. [Protocol roadmap](../../protocol-roadmap.md) · [中文](../../protocol-roadmap.zh-CN.md)
10. [Generic design review](reviews/generic-design-review-2026-12-28.md)
11. [Formal design Agent instructions](AGENTS.md)

## Evidence workspace

Historical audits, theorem inventories, Lean artifacts, and the cross-layer evidence ledger remain under `/formal-verification`. They are evidence and working records. They do not replace the design documents in this directory.

## Current gate

**Design only. Not frozen. No Rust implementation is authorized by the presence of a locally complete section.** The whole generic design must be completed, reconciled, and reviewed before implementation begins.


## Chinese translation status

Complete Chinese counterparts are currently available for architecture.md, schema-contract.md, nas-schema-mapping.md, and the protocol roadmap. Chinese counterparts for formal-verification.md, core-model-design.md, semantic-contracts.md, rust-runtime.md, wire-primitives-design.md, and the generic design review remain pending. Do not treat the bilingual documentation set as complete until these are translated and cross-checked.
