# 结绳 Codec — 设计文档索引

**状态：** 进行中 · 尚未整体接受 · 尚未冻结。  
本索引是权威文档归属登记表。每个主题只有一份规范性权威文档。

## 建议阅读顺序

1. [总体架构](architecture.zh-CN.md)
2. [整体推导与实例化](derivation-and-instantiation.zh-CN.md)
3. [Schema 与 Descriptor 合同](schema-contract.zh-CN.md)
4. [语法覆盖](grammar-coverage.zh-CN.md)与 [NAS 映射](nas-schema-mapping.zh-CN.md)
5. [通用语义合同](semantic-contracts.zh-CN.md)
6. [独立证明方案](formal-verification.zh-CN.md)
7. [Rust 精化合同](rust-runtime.zh-CN.md)
8. [Wire/Primitive 工程设计](wire-primitives-design.zh-CN.md)
9. [协议路线图](../../protocol-roadmap.zh-CN.md)

## 规范性文档登记表

| 主题 | 唯一权威文档 | 状态 | 中文版本 | 依赖 |
|---|---|---|---|---|
| 目标、生命周期、架构、阶段门禁 | [architecture.md](architecture.md) | SPECIFIED / 等待整体评审 | [architecture.zh-CN.md](architecture.zh-CN.md) | Schema、语义 |
| 从协议需求经 Schema/CoreSyntax 到 Plan 实例化的整体推导 | [derivation-and-instantiation.md](derivation-and-instantiation.md) | PROPOSED / 尚未整体评审 | [derivation-and-instantiation.zh-CN.md](derivation-and-instantiation.zh-CN.md) | 架构、Schema、语法、NAS 映射、语义 |\n| Schema Language 版本、DescriptorSet、选项、Registry、来源和 Load 输入 | [schema-contract.md](schema-contract.md) | PROPOSED / 需结合本地示例统一 | [schema-contract.zh-CN.md](schema-contract.zh-CN.md) | 架构、整体推导 |
| CoreSyntax Grammar/IR、Plan、类型域、构造行为、组合、拒绝、资源、EncSpec/DecSpec | [semantic-contracts.md](semantic-contracts.md) | PROPOSED / 待评审 | [semantic-contracts.zh-CN.md](semantic-contracts.zh-CN.md) | Schema 合同 |
| 源清单、转换映射、覆盖统计 | [grammar-coverage.md](grammar-coverage.md) | PROPOSED / 缺口未关闭 | [grammar-coverage.zh-CN.md](grammar-coverage.zh-CN.md) | 语义、NAS 映射 |
| NAS 映射与就绪状态 | [nas-schema-mapping.md](nas-schema-mapping.md) | SPECIFIED / 缺口未关闭 | [nas-schema-mapping.zh-CN.md](nas-schema-mapping.zh-CN.md) | Schema、语法 |
| NAS 外框事实与示例 | [nas-framing.md](nas-framing.md) | PROPOSED / 待核对源文件 | [nas-framing.zh-CN.md](nas-framing.zh-CN.md) | 语义、本地 NAS |
| T0–T8 证明目标和验收 | [formal-verification.md](formal-verification.md) | PROPOSED / 不代表已有证明 | [formal-verification.zh-CN.md](formal-verification.zh-CN.md) | 语义 |
| Rust API、所有权、错误/资源、精化映射 | [rust-runtime.md](rust-runtime.md) | PROPOSED / 不代表获准实施 | [rust-runtime.zh-CN.md](rust-runtime.zh-CN.md) | 架构、语义 |
| Wire/Primitive/Sequence 工程示例 | [wire-primitives-design.md](wire-primitives-design.md) | 工程示例 / 从属于语义合同 | [wire-primitives-design.zh-CN.md](wire-primitives-design.zh-CN.md) | 语义 |
| NAS 优先、PFCP 后续路线 | [../../protocol-roadmap.md](../../protocol-roadmap.md) | PROPOSED | [../../protocol-roadmap.zh-CN.md](../../protocol-roadmap.zh-CN.md) | 架构、映射 |
| 独立设计评审 | [reviews/generic-design-review-2026-12-28.md](reviews/generic-design-review-2026-12-28.md) | REVIEWED · 要求修改 | [reviews/generic-design-review-2026-12-28.zh-CN.md](reviews/generic-design-review-2026-12-28.zh-CN.md) | 全部权威文档 |
| 文档一致性审查 | [reviews/document-consistency-audit-2026-12-28.md](reviews/document-consistency-audit-2026-12-28.md) | 部分通过 · 尚有开放项 | 缺失 | 全部文档 |
| POC/基准测试证据 | [../../poc-plan.md](../../poc-plan.md)、[../../benchmark-methodology.md](../../benchmark-methodology.md)、[../../benchmark-results-2026-12-28.md](../../benchmark-results-2026-12-28.md) | 仅作为证据 | 无需翻译 | 无 |

## 文档职责边界

- 架构文档负责目标、生命周期、组件边界和阶段门禁。
- 整体推导文档负责从协议需求到 Schema、CoreSyntax 和具体 Plan 的端到端推理路径，不重新定义各层详细合同。\n- Schema 合同负责源 Descriptor、选项、来源及 Load 输入边界。
- 语义合同是 CoreSyntax Grammar/IR、ProfilePlan、类型域、构造执行、组合、拒绝、资源及独立编解码关系的唯一规范性定义。
- 语法覆盖只负责统计和映射，不重新定义语义。\n- NAS 映射只记录固定 NAS Schema 的逐项事实和处置，不负责跨层推导流程。
- NAS 映射和外框只记录协议实例事实。
- 形式化验证根据语义合同提出证明义务，不复制出另一套定义。
- Rust Runtime 只负责将合同映射到 Rust API 和精化义务。
- Wire/Primitive/Sequence 是工程示例；若与语义合同冲突，以语义合同为准。
- 评审报告记录问题和处置，不替代规范合同。

## 历史与辅助资料

- 早期存在重叠的 [Core Model 方案](../../../references/formal-verification/design-history/core-model-design-2026-12-28.md)仅作为历史记录，不再是第二套语义定义。
- 历史审计、定理清单、Lean 工件和追踪台账位于 [references/formal-verification/](../../../references/formal-verification/)。
- POC 和基准报告属于实验依据，不定义协议语义，也不能证明通用引擎正确。

## 本地示例

- NAS 和 NEWNAS 固定 Schema：[examples/README.md](../../../examples/README.md)。
- 设计和构建使用本地副本。外部提交仅用于记录不可变来源。

## 整体验收门禁

Owner 接受设计前，必须完成全部权威文档统一、处理阻断/高优先级评审问题、核对本地 NAS 映射、独立分析 PFCP 复用与差异、补齐或明确豁免缺失的中文版本，并通过独立整体评审。

未经 Owner 明确批准，不得开始 Rust 实现。
