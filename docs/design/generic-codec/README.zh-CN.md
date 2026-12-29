# 结绳 Codec — 通用设计

**状态：** 进行中 · 尚未整体接受 · 尚未冻结。

本目录负责通用 Codec 的协议无关工程设计。它定义引擎是什么、Schema 如何转换为可执行计划，以及引擎应如何工作。本目录是总体设计的主要权威位置。

## 联合设计评审

从[七个评审问题](../schema/language-implementation-proof.zh-CN.md)和[特性台账](../../verification/formal/traceability/TRACEABILITY.md#codec-review)开始。按同一 ID 检查四个视角。下方编号只表示阅读顺序。

[语言](../schema/language-design.zh-CN.md) · [类型](../schema/type-system.zh-CN.md) · [编码](../schema/encoding-rules.zh-CN.md) · [编译](../schema/compilation-design.zh-CN.md) · [Python / Rust](../repository/repository-architecture.zh-CN.md)

## 建议阅读顺序

1. [总体架构](architecture.zh-CN.md)
2. [整体推导与实例化](derivation-and-instantiation.zh-CN.md)
3. [Schema Language 与 Descriptor 合同](schema-contract.zh-CN.md)
4. [CoreSyntax 语法、转换与源覆盖](grammar-coverage.zh-CN.md)
5. [通用语义合同](../schema/semantic-contracts.zh-CN.md)
6. [Rust Runtime 精化设计](rust-runtime.zh-CN.md)
7. [Wire/Primitive/Sequence 工程示例](wire-primitives-design.zh-CN.md)
8. [NAS 验证](../../validation/nas/README.zh-CN.md)
9. [形式化验证框架](../../verification/formal/README.zh-CN.md)
10. [协议路线图](../../protocol-roadmap.zh-CN.md)

## 权威文档登记表

| 主题 | 唯一权威文档 | 状态 |
|---|---|---|
| 目标、生命周期、架构、阶段门禁 | [architecture.zh-CN.md](architecture.zh-CN.md) | 设计基线 / 等待整体评审 |
| 需求提取、整体推导和双向追踪 | [derivation-and-instantiation.md](derivation-and-instantiation.zh-CN.md) | 提案 / 等待整体评审 |
| 版本化源合同、Descriptor、Options、Registry 和来源 | [schema-contract.md](schema-contract.zh-CN.md) | 提案 / 需结合本地示例统一 |
| Language 原则、术语和作者声明 | [语言设计](../schema/language-design.zh-CN.md#asn1-principle) | 设计方向 / 选项绑定为提案 |
| 类型表示和值限制 | [类型体系](../schema/type-system.zh-CN.md) | 提案 |
| 线上声明和组合 | [编码规则](../schema/encoding-rules.zh-CN.md) | 提案 |
| 声明检查和计划准入 | [编译与加载](../schema/compilation-design.zh-CN.md) | 提案 |
| CoreSyntax 源转换和语法覆盖 | [grammar-coverage.md](grammar-coverage.zh-CN.md) | 提案 / 缺口未关闭 |
| CoreSyntax Grammar/IR、类型域、构造器、组合、拒绝、资源、EncSpec/DecSpec | [semantic-contracts.md](../schema/semantic-contracts.zh-CN.md) | 提案 / 待评审 |
| Rust API、所有权、错误、资源和精化映射 | [rust-runtime.md](rust-runtime.zh-CN.md) | 提案 / 未授权实施 |
| 四个视角与特性评审 | [设计对应关系](../schema/language-implementation-proof.zh-CN.md) | 提案 / 待联合评审 |
| Wire/Primitive/Sequence 工程示例 | [wire-primitives-design.md](wire-primitives-design.zh-CN.md) | 工程示例 / 从属于语义合同 |
| 整体设计评审 | [reviews/generic-design-review-2026-12-28.zh-CN.md](reviews/generic-design-review-2026-12-28.zh-CN.md) | 已评审 / 要求修改 |
| 文档一致性审查 | [reviews/document-consistency-audit-2026-12-28.md](reviews/document-consistency-audit-2026-12-28.md) | 部分通过 / 尚有开放项 |

## 文档职责边界

- 本目录负责通用 Codec 工程设计和协议无关的语义合同。
- 协议专属事实、映射和符合性结果放在 [docs/validation/](../../validation/README.zh-CN.md)。
- 数学证明目标、证明义务和证明策略放在 [docs/verification/formal/](../../verification/formal/README.zh-CN.md)。
- 语法审计负责源覆盖。Schema 语义合同负责语法、IR 与执行的数学含义。
- 评审报告记录问题和处置，不形成另一套规范定义。
- 历史证明证据见[形式化验证索引](../../verification/formal/README.zh-CN.md)。

## 本地协议输入

固定版本的 NAS 和 NEWNAS Schema 位于 [examples/](../../../examples/README.md)。设计和构建使用本地副本，不依赖其他仓库。

## 整体验收门禁

必须先完成整个通用设计的统一、独立评审，并由 Owner 明确接受，才能启动 Rust 实现。单独完成章节、构造器、工程示例或垂直切片都不构成实施授权。
