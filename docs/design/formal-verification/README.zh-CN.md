# 结绳 Codec — 完整设计

本目录存放结绳 Codec 的完整、协议无关的工程设计。当前评审周期以本目录中的设计文件为准。

- 英文是默认规范版本，不添加语言后缀。
- 中文使用独立的 `.zh-CN.md` 文件。
- 两种语言的技术内容必须等价。
- 修改语义时，必须在同一变更中同步更新两个版本。
- 句子应简短。先说明背景、假设和定义，再给出规则与结论。
- 只有完整通用设计整体完成并通过评审后，才能开始 Rust 实现。

## 设计文档

1. [总体架构](architecture.zh-CN.md)
2. [Schema 合同与规范化执行计划](schema-contract.zh-CN.md)
3. [独立语义与形式化验证背景](formal-verification.zh-CN.md)
4. [核心模型设计](core-model-design.zh-CN.md)
5. [语义合同](semantic-contracts.zh-CN.md)
6. [Rust Runtime 设计](rust-runtime.zh-CN.md)
7. [Wire、Primitive 与 Sequence 设计](wire-primitives-design.zh-CN.md)
8. [通用设计审查](reviews/generic-design-review-2026-12-28.zh-CN.md)
9. [设计 Agent 指南](Agent.zh-CN.md)

## 证据工作区

历史审计、定理清单、Lean 工件和跨层追踪台账继续保留在仓库根目录的 `/formal-verification`。这些内容属于证据和工作记录，不能替代本目录中的设计文件。

## 当前阶段门禁

**当前仅处于设计阶段，尚未冻结。不能因为某个局部章节已经完整，就开始 Rust 实现。** 必须先完成全部通用设计，统一定义，并通过整体评审。
