# 结绳 Codec — 完整设计

本目录存放结绳 Codec 的完整、协议无关的工程设计。当前评审周期以本目录中的设计文件为准。

- 英文是默认规范版本，不添加语言后缀。
- 中文使用独立的 `.zh-CN.md` 文件。
- 两种语言的技术内容必须等价。
- 修改语义时，必须在同一变更中同步更新两个版本。
- 句子应简短。先说明背景、假设和定义，再给出规则与结论。
- 只有完整通用设计整体完成并通过评审后，才能开始 Rust 实现。

## 设计文档

英文规范设计文件已集中到本目录，中文版将逐份完整翻译，并使用同名 `.zh-CN.md` 后缀文件。Agent 指令文件仅使用英文，不创建双语副本。翻译完成前，不创建摘要版或不完整的替代文件。

- [通用语法、转换与证明方案](grammar-coverage.zh-CN.md)
- [总体架构](architecture.zh-CN.md) · [English](architecture.md)
- [Schema 合同与规范化执行计划](schema-contract.zh-CN.md) · [English](schema-contract.md)
- [独立语义与形式化验证背景](formal-verification.md)
- [核心模型设计](core-model-design.md)
- [语义合同](semantic-contracts.md)
- [Rust Runtime 设计](rust-runtime.md)
- [Wire、Primitive 与 Sequence 设计](wire-primitives-design.md)
- [现有 NAS Schema 映射方案](nas-schema-mapping.zh-CN.md) · [English](nas-schema-mapping.md) · [外框与转换规则](nas-framing.zh-CN.md) · [形式化验证中间盘点表](../../../formal-verification/nas-inventory/README.md)
- [协议路线图](../../protocol-roadmap.zh-CN.md) · [English](../../protocol-roadmap.md)
- [通用设计审查](reviews/generic-design-review-2026-12-28.md)
- [形式化设计 Agent 指南（仅英文）](AGENTS.md)

## 证据工作区

历史审计、定理清单、Lean 工件和跨层追踪台账继续保留在仓库根目录的 `/formal-verification`。这些内容属于证据和工作记录，不能替代本目录中的设计文件。

## 当前阶段门禁

**当前仅处于设计阶段，尚未冻结。不能因为某个局部章节已经完整，就开始 Rust 实现。** 必须先完成全部通用设计，统一定义，并通过整体评审。


## 中文版本同步状态

目前已提供 architecture.md、schema-contract.md、nas-schema-mapping.md 和协议路线图的完整中文版本。formal-verification.md、core-model-design.md、semantic-contracts.md、rust-runtime.md、wire-primitives-design.md 和通用设计审查的中文版本仍待完成。完成翻译并逐项核对前，不得宣称整套设计文档已完成双语同步。

英文源提交 [ae2d8f0e](https://github.com/odango-chan/jiesheng-codec/commit/ae2d8f0e73fa926cfa7ed9e9bc2e99e21c59281c)。
