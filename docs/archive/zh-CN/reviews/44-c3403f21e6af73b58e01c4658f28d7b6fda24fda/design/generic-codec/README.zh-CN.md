# 结绳 Codec — 通用设计

**状态：** 进行中 · 尚未整体接受 · 尚未冻结。

本目录负责通用 Codec 的协议无关工程设计。它定义引擎是什么、Schema 如何转换为可执行计划，以及引擎应如何工作。本目录是总体设计的主要权威位置。

[从 RC1 写法开始](../../../../design/schema/language-design.zh-CN.md) · [报文与组合矩阵](../../../../design/generic-codec/grammar-coverage.zh-CN.md#composition) · [证明影响](../schema/language-implementation-proof.zh-CN.md)

## 建议阅读顺序

1. [总体架构](architecture.zh-CN.md)
2. [整体推导与实例化](../../../../design/generic-codec/derivation-and-instantiation.zh-CN.md)
3. [Schema Language 与 Descriptor 合同](../../../../design/generic-codec/schema-contract.zh-CN.md)
4. [CoreSyntax 语法、转换与源覆盖](../../../../design/generic-codec/grammar-coverage.zh-CN.md)
5. [通用语义合同](../../../../design/schema/semantic-contracts.zh-CN.md)
6. [Rust Runtime 精化设计](rust-runtime.zh-CN.md)
7. [Wire/Primitive/Sequence 工程示例](../../../../design/generic-codec/wire-primitives-design.zh-CN.md)
8. [NAS 验证](../../../../validation/nas/README.zh-CN.md)
9. [形式化验证框架](../../verification/formal/README.zh-CN.md)
10. [协议路线图](../../../../protocol-roadmap.zh-CN.md)

## 权威文档登记表

| 主题 | 唯一权威文档 | 状态 |
|---|---|---|
| 目标、生命周期、架构、阶段门禁 | [architecture.zh-CN.md](architecture.zh-CN.md) | 设计基线 / 等待整体评审 |
| 需求提取、整体推导和双向追踪 | [derivation-and-instantiation.md](../../../../design/generic-codec/derivation-and-instantiation.zh-CN.md) | 提案 / 等待整体评审 |
| Descriptor、注册表版本与输入边界 | [源合同](../../../../design/generic-codec/schema-contract.zh-CN.md) | RC1 提案 |
| 作者语法 / 类型约束 / 编码参数 / 编译步骤 | [语言](../../../../design/schema/language-design.zh-CN.md) / [类型](../../../../design/schema/type-system.zh-CN.md) / [编码](../../../../design/schema/encoding-rules.zh-CN.md) / [编译](../../../../design/schema/compilation-design.zh-CN.md) | RC1 提案 |
| Language、Rust 和证明义务的关联 | [对应关系](../schema/language-implementation-proof.zh-CN.md) | 提案 |
| 构造裁决、覆盖与组合矩阵 | [矩阵](../../../../design/generic-codec/grammar-coverage.zh-CN.md) | RC1 提案 |
| 类型域、构造器、组合、拒绝、资源、EncSpec/DecSpec | [semantic-contracts.md](../../../../design/schema/semantic-contracts.zh-CN.md) | 提案 / 待评审 |
| Rust API、所有权、错误、资源、[值模型](rust-runtime.zh-CN.md#value-model)、[物理表示](rust-runtime.zh-CN.md#value-storage)、[有序块](rust-runtime.zh-CN.md#rank-layout)、[私有构造](rust-runtime.zh-CN.md#builder)、[字节所有权](rust-runtime.zh-CN.md#payload)、[格式化输出](rust-runtime.zh-CN.md#formatted-output)、[展示事件表](rust-runtime.zh-CN.md#detail-layout)、[生命期与预算](rust-runtime.zh-CN.md#lifetime)、[冻结前评审](rust-runtime.zh-CN.md#freeze-review)、[公共接口](rust-runtime.zh-CN.md#public-api)、[格式合同](rust-runtime.zh-CN.md#format-contract)、[分层转储 2.0](rust-runtime.zh-CN.md#dump-layout) · [标记](rust-runtime.zh-CN.md#format-decision) · [完整示例](rust-runtime.zh-CN.md#format-examples)及精化映射 | [rust-runtime.md](rust-runtime.zh-CN.md) | 提案 / 未授权实施 |
| Python、PyO3 与 SKILL Python 跳转 | [仓库架构](../repository/repository-architecture.zh-CN.md#python-rust-binding) | 提案 / #13 |
| Wire/Primitive/Sequence 工程示例 | [wire-primitives-design.md](../../../../design/generic-codec/wire-primitives-design.zh-CN.md) | 工程示例 / 从属于语义合同 |
| 整体设计评审 | [reviews/generic-design-review-2026-12-28.zh-CN.md](../../../../design/generic-codec/reviews/generic-design-review-2026-12-28.zh-CN.md) | 已评审 / 要求修改 |
| 文档一致性审查 | [reviews/document-consistency-audit-2026-12-28.md](../../../../../design-reviews/document-consistency-audit-2026-12-28.md) | 部分通过 / 尚有开放项 |

## 文档职责边界

- 本目录负责通用 Codec 工程设计和协议无关的语义合同。
- 协议专属事实、映射和符合性结果放在 [docs/validation/](../../../../validation/README.zh-CN.md)。
- 数学证明目标、证明义务和证明策略放在 [docs/verification/formal/](../../verification/formal/README.zh-CN.md)。
- 语义合同是 CoreSyntax Grammar/IR、ProfilePlan、类型域、构造执行、组合、拒绝、资源语义及独立 Encode/Decode 关系的唯一权威定义。
- 评审报告记录问题和处置，不形成另一套规范定义。
- 历史清单、定理工件和导入证据仍位于 [docs/verification/formal](../../../../../../engineering/verification/README.md)。

## 本地协议输入

固定版本的 NAS 和 NEWNAS Schema 位于 [examples/](../../../../../../../tests/fixtures/upstream/README.md)。设计和构建使用本地副本，不依赖其他仓库。

## 整体验收门禁

必须先完成整个通用设计的统一、独立评审，并由 Owner 明确接受，才能启动 Rust 实现。单独完成章节、构造器、工程示例或垂直切片都不构成实施授权。
