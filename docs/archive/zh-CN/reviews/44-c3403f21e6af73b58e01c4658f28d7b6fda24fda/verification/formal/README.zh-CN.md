# 形式化验证框架

[当前证明义务](../../../../../../engineering/verification/traceability/TRACEABILITY.md#assurance-map) · A4-COMMON-003 · A4-COMMON-004 · A4-COMMON-005

**状态：** 提案 · 不代表已经获得证明结果。

本目录负责研究如何证明通用 Codec 设计满足正确性要求，不重新定义 Codec 的构造器或 Runtime 语义。证明义务与语言、Rust 实现设计并行推导，见[语言、Rust 与形式化保证的对应关系](../../design/schema/language-implementation-proof.zh-CN.md)。

[证明方法定稿](../../../../verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md) · [A0–A8 证明方案](formal-verification.zh-CN.md#assurance-layers) · [输入域覆盖](formal-verification.zh-CN.md#coverage-proof) · [编译等价与执行精化](formal-verification.zh-CN.md#choice-proof) · [既有义务](../../../../../../engineering/verification/traceability/TRACEABILITY.md#assurance-map) · [全链路核验](formal-verification.zh-CN.md#delivery-audit)

## 建议阅读顺序

1. [形式化模型与证明义务](formal-verification.zh-CN.md) · [格式化输出的非干扰与保真义务](formal-verification.zh-CN.md#output-proof) · [展示事件表](formal-verification.zh-CN.md#detail-proof) · [生命期与预算](formal-verification.zh-CN.md#lifetime-proof) · [冻结前评审](formal-verification.zh-CN.md#freeze-proof) · [公共接口](formal-verification.zh-CN.md#public-api-proof) · [安装绑定](formal-verification.zh-CN.md#binding-proof) · [工件保真](formal-verification.zh-CN.md#descriptor-proof) · [格式合同](formal-verification.zh-CN.md#format-proof) · [单文档投影](formal-verification.zh-CN.md#single-view-proof) · [释放与回退](formal-verification.zh-CN.md#last-reader-proof) · [转储记录释放](formal-verification.zh-CN.md#dump-release-proof) · [存储精化](formal-verification.zh-CN.md#storage-proof) · [位图寻址](formal-verification.zh-CN.md#rank-proof) · [私有构造](formal-verification.zh-CN.md#builder-proof) · [字节所有权](formal-verification.zh-CN.md#payload-proof)
2. [通用 Codec 语义合同](../../../../design/schema/semantic-contracts.zh-CN.md)
3. [通用语法与源转换](../../../../design/generic-codec/grammar-coverage.zh-CN.md)
4. [协议实例验证](../../../../validation/README.zh-CN.md)

## 证据索引

- [定理清单](../../../../../../engineering/verification/inventories/LEAN-THEOREM-INVENTORY.md)：定理声明、假设矩阵和定理族对账。
- [追溯台账](../../../../../../engineering/verification/traceability/TRACEABILITY.md)：T0–T8 / F01–F08 的唯一跨工件追溯记录。
- [评审与审计](../../../../../../engineering/verification/reviews/)：带日期的评审记录及其评审基线。
- [设计历史](../../../../../proof-history/)：仅用于历史比较的已替代提案。

## 职责范围

- 定义 Load、Encode、Decode、拒绝和资源行为的独立数学规格。
- 定义正确性性质和证明义务，包括 T0–T8。
- 建立构造器级证明策略，以及组合和归纳要求。
- 明确 Source → IR → Plan 和 Rust 精化的证明边界。
- 从 Rust 表示、所有权、状态转换、错误和资源合同同步推导逐项证明义务。
- 区分通用引擎定理与每个 Profile 的符合性义务。
- 记录假设、排除项、反例和证据要求。

## 职责边界

通用设计中的 [semantic-contracts.md](../../../../design/schema/semantic-contracts.zh-CN.md) 是 CoreSyntax 和 ProfilePlan 语义的唯一权威定义。本目录只说明需要证明这些定义的哪些性质，不得建立另一套相互竞争的数学定义或实现定义。

Lean 是未来可选的证明工具。除非 Owner 改变当前决策，否则完成形式化证明不是工程设计验收的前置条件。
