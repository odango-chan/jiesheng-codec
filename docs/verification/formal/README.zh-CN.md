# 形式化验证框架

**状态：** 提案 · 不代表已经获得证明结果。

本目录负责研究如何证明通用 Codec 设计满足正确性要求，不重新定义 Codec 的构造器或 Runtime 语义。

[特性评审台账](traceability/TRACEABILITY.md#codec-review) · [联合评审](../../design/schema/language-implementation-proof.zh-CN.md)

[分方向存在性证明义务](formal-verification.zh-CN.md#presence-proof) · [NAS 见证](../../validation/nas/nas-schema-mapping.zh-CN.md#presence-nas)

[联合可满足性与可达性](formal-verification.zh-CN.md#joint-proof) · [NAS 审计](../../validation/nas/nas-schema-mapping.zh-CN.md#joint-nas)

[长度集合与子项归还](formal-verification.zh-CN.md#extent-proof) · [NAS 反例](../../validation/nas/nas-schema-mapping.zh-CN.md#extent-nas)

[重建义务](formal-verification.zh-CN.md#rebuild-proof) · [来源对照](../../validation/nas/nas-schema-mapping.zh-CN.md#rebuild-nas)

[精简 PB 及 ASN.1 关系](formal-verification.zh-CN.md#syntax-proof) · [字段对照](../../validation/nas/nas-schema-mapping.zh-CN.md#syntax-nas)

[隐式结构编译](formal-verification.zh-CN.md#es-proof) · [验证实例](../../validation/nas/nas-schema-mapping.zh-CN.md#es-tests)

[消除 Placement](formal-verification.zh-CN.md#pe-proof) · [验证实例](../../validation/nas/nas-schema-mapping.zh-CN.md#pe-tests)

[统一对象行与路径终止性](formal-verification.zh-CN.md#ub-proof) · [实例](../../validation/nas/nas-schema-mapping.zh-CN.md#ub-tests)

[对象集与空分支](formal-verification.zh-CN.md#oc-proof) · [实例证据](../../validation/nas/nas-schema-mapping.zh-CN.md#oc-tests)

[开放类型](formal-verification.zh-CN.md#ot-proof) · [实例证据](../../validation/nas/nas-schema-mapping.zh-CN.md#ot-tests)

[联合选择](formal-verification.zh-CN.md#jr-proof) · [实例证据](../../validation/nas/nas-schema-mapping.zh-CN.md#jr-tests)

[单值与未命中](formal-verification.zh-CN.md#cu-proof) · [实例证据](../../validation/nas/nas-schema-mapping.zh-CN.md#cu-tests)

[列表与不完整路径](formal-verification.zh-CN.md#rp-proof) · [实例证据](../../validation/nas/nas-schema-mapping.zh-CN.md#rp-tests)

[Registry 与列表存在性](formal-verification.zh-CN.md#rg-proof) · [NAS 反例](../../validation/nas/nas-schema-mapping.zh-CN.md#rg-tests)

[规则键、大小域与顺序](formal-verification.zh-CN.md#keys-proof) · [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#keys-tests)

[字段默认与使用位置覆盖](formal-verification.zh-CN.md#field-proof) · [NAS 差分](../../validation/nas/nas-schema-mapping.zh-CN.md#field-tests)

[规则关联与选择器作用域](formal-verification.zh-CN.md#rel-proof) · [NAS 试验](../../validation/nas/nas-schema-mapping.zh-CN.md#rel-tests)

[标量与角色义务](formal-verification.zh-CN.md#scalar-proof) · [有限测试](../../validation/nas/nas-schema-mapping.zh-CN.md#scalar-tests)

[位推导义务](formal-verification.zh-CN.md#bit-proof) · [掩码测试](../../validation/nas/nas-schema-mapping.zh-CN.md#bit-tests)

[PB 写法义务](formal-verification.zh-CN.md#surface-proof) · [全量对照](../../validation/nas/nas-schema-mapping.zh-CN.md#surface-nas)

[继承证明义务](formal-verification.zh-CN.md#inherit-proof) · [编译证据](../../validation/nas/nas-schema-mapping.zh-CN.md#inherit-pb)

[A1–A4 证明层次](formal-verification.zh-CN.md#assurance-layers) · [逐项归类](traceability/TRACEABILITY.md#v1-claims) · [构造器组合审计](../../design/generic-codec/grammar-coverage.zh-CN.md#v1-checks)

## 建议阅读顺序

1. [形式化模型与证明义务](formal-verification.zh-CN.md)
2. [通用 Codec 语义合同](../../design/schema/semantic-contracts.zh-CN.md)
3. [通用语法与源转换](../../design/generic-codec/grammar-coverage.zh-CN.md)
4. [协议实例验证](../../validation/README.zh-CN.md)

## 证据索引

- [定理清单](inventories/LEAN-THEOREM-INVENTORY.md)：定理声明、假设矩阵和定理族对账。
- [追溯台账](traceability/TRACEABILITY.md)：T0–T8 / F01–F08 的唯一跨工件追溯记录。
- [评审与审计](reviews/)：带日期的评审记录及其评审基线。
- [设计历史](history/)：仅用于历史比较的已替代提案。

## 职责范围

- 从语义合同中独立定义的 Load、Encode、Decode、拒绝与资源规格导出义务。
- 定义正确性性质和证明义务，包括 T0–T8。
- 建立构造器级证明策略，以及组合和归纳要求。
- 明确 Source → IR → Plan 和 Rust 精化的证明边界。
- 与语言、数学语义和 Rust 设计并行，从表示、所有权、状态、错误与资源合同导出特性义务。
- 区分通用引擎定理与每个 Profile 的符合性义务。
- 记录假设、排除项、反例和证据要求。

## 职责边界

通用设计中的 [semantic-contracts.md](../../design/schema/semantic-contracts.zh-CN.md) 是 CoreSyntax 和 ProfilePlan 语义的唯一权威定义。本目录只说明需要证明这些定义的哪些性质，不得建立另一套相互竞争的数学定义或实现定义。

Lean 是未来可选的证明工具。除非 Owner 改变当前决策，否则完成形式化证明不是工程设计验收的前置条件。
