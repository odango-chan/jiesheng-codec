# 结绳 Codec — 设计文档索引

**目录用途：** 当前工程设计的人类可读权威文档。  
**整体状态：** 进行中 · 尚未整体接受 · 尚未冻结。  
目录名称表示用途，不代表设计已经完成。

## 使用原则

每个技术主题只有一份权威定义文档。技术合同以其归属文档为准。评审报告记录问题，不替代合同定义。协议映射用于检查源覆盖，不等于通用引擎正确性证明。

## 文档登记表

| 主题 | 唯一权威文档 | 状态 | 中文版本 | 依赖 |
|---|---|---|---|---|
| 总体架构与生命周期 | [architecture.md](architecture.md) | SPECIFIED / 待整体评审 | [architecture.zh-CN.md](architecture.zh-CN.md) 已有 | Schema 合同、语义合同 |
| 源 Schema 与 Descriptor 合同 | [schema-contract.md](schema-contract.md) | SPECIFIED / 待整体评审 | [schema-contract.zh-CN.md](schema-contract.zh-CN.md) 已有 | 架构 |
| CoreSyntax 与规范化计划 | [core-model-design.md](core-model-design.md) | PROPOSED / 待统一 | 缺失 | Schema 合同、语义合同 |
| 构造语义与组合 | [semantic-contracts.md](semantic-contracts.md) | PROPOSED / 待统一 | 缺失 | Core 模型、Schema 合同 |
| 语法清单与源转换 | [grammar-coverage.md](grammar-coverage.md) | PROPOSED / 缺口未关闭 | [grammar-coverage.zh-CN.md](grammar-coverage.zh-CN.md) 已有 | 语义合同、NAS 映射 |
| 独立正确性与证明方案 | [formal-verification.md](formal-verification.md) | PROPOSED / 待统一 | 缺失 | 语义合同 |
| Rust Runtime 合同 | [rust-runtime.md](rust-runtime.md) | PROPOSED / 待统一 | 缺失 | 架构、语义合同 |
| Wire/Primitive/Sequence 具体设计 | [wire-primitives-design.md](wire-primitives-design.md) | SPECIFIED / 评审问题未关闭 | 缺失 | 语义合同 |
| NAS 源映射 | [nas-schema-mapping.md](nas-schema-mapping.md) | SPECIFIED / 覆盖缺口未关闭 | [nas-schema-mapping.zh-CN.md](nas-schema-mapping.zh-CN.md) 已有 | Schema 合同、语法 |
| NAS 外框 | [nas-framing.md](nas-framing.md) | PROPOSED / 待统一 | [nas-framing.zh-CN.md](nas-framing.zh-CN.md) 已有 | 架构、NAS 映射 |
| 协议路线图 | [../../protocol-roadmap.md](../../protocol-roadmap.md) | PROPOSED | [../../protocol-roadmap.zh-CN.md](../../protocol-roadmap.zh-CN.md) 已有 | 架构、协议映射 |
| 整体设计评审 | [reviews/generic-design-review-2026-12-28.md](reviews/generic-design-review-2026-12-28.md) | REVIEWED · 要求修改 | 缺失 | 全部设计权威文档 |

## 文档职责边界

- 架构文档负责项目目标、生命周期、组件边界和阶段门禁。
- Schema 合同负责 DescriptorSet、自定义选项及 Load 输入边界。
- Core 模型负责 CoreSyntax 语法和规范化计划数据模型。
- 语义合同负责构造行为、状态转换、组合、拒绝、资源及抽象正确性关系。
- 语法覆盖文档负责有限语法清单、源到构造的映射和覆盖统计，不重复定义构造语义。
- 形式化验证文档负责证明目标、假设、定理依赖和证明验收标准，不重新定义运行时语义。
- Rust Runtime 文档负责 Rust API 和实现精化合同，不引入新的线上语义。
- NAS 映射和外框文档只负责协议实例事实。
- 评审文档负责记录问题与裁决，不复制规范合同。

## 证据与本地示例

- NAS 和 NEWNAS 固定 Schema 副本：[examples/README.md](../../../examples/README.md)。
- 历史审计、定理清单、Lean 工件和追踪台账：[references/formal-verification/](../../../references/formal-verification/)。
- 源版本和提交记录保存在仓库内的 examples 来源登记表中。

## 整体验收门禁

只有全部权威文档完成统一、所有阻断/高优先级评审问题得到解决或有明确排除依据、完整 NAS 映射已对照本地固定 Schema 核验、PFCP 复用与差异分析完成，并通过独立整体评审后，才能提交 Owner 验收。

未经 Owner 明确批准，不得开始 Rust 实现。
