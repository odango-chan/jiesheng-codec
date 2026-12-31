# NAS 验证

**状态：** 已有映射基线 · 条款级复核和完整符合性验证仍未完成。

[第三阶段增量核对](nas-schema-mapping.zh-CN.md#phase3-delta) · [A4 使用位置与反例](nas-schema-mapping.zh-CN.md#a4-delta) · [三项整改与反向覆盖](nas-schema-mapping.zh-CN.md#a4-repair) · [A4 反查与剩余项](nas-schema-mapping.zh-CN.md#a4-closeout) · [委托边界](delegated-structure-inventory.zh-CN.md#a4-handoff)

[NAS A4 最终评审](nas-schema-mapping.zh-CN.md#nas-acceptance) · [委托版次与值域](delegated-structure-inventory.zh-CN.md#owner-review)

[SOR 形状与过滤器受限范围](incomplete-rule-impact-audit.zh-CN.md#a4-restricted)

[四处长度前缀裁决](nas-framing.zh-CN.md#conflicts) · RC1 使用位置已限定容量，保留 Relay 规范分歧。

## 权威文档

- [NAS Schema 映射](nas-schema-mapping.zh-CN.md)：源清单、规则就绪状态、逐项映射要求和最小修改流程。
- [NAS 外框事实](nas-framing.zh-CN.md)：外框类别、字节/位消费规则和来源样例。
- [SEMANTIC_ONLY 条件审计](semantic-only-condition-audit.zh-CN.md)：Registry v8 分类、无 Context 边界和 258 条规则的机器可读清单。
- [INCOMPLETE 规则影响审计](incomplete-rule-impact-audit.zh-CN.md)：Registry v8 三条不完整规则的准确嵌套消息/字段路径及条件覆盖范围。
- [Delegated Structure 清单](delegated-structure-inventory.zh-CN.md)：Registry v8 就绪状态/边界计数，以及 115 条 Delegated Structure 规则的 123 个字段级引用。

[生成类与 X 的联合评审稿](nas-schema-mapping.zh-CN.md#pb-value-review) · 复用 M–U1 的证据，核对移除派生字段后的接口变化。

## 证据索引

[规则](../../../../engineering/profiles/nas/schema-rules-v8.csv) · [字段](../../../../engineering/profiles/nas/schema-fields-v8.csv) · [入口路径](../../../../engineering/profiles/nas/schema-paths-v8.csv) · [第 8 项读表说明](nas-schema-mapping.zh-CN.md)

- [Placement 分段与边界样例](../../../../engineering/profiles/nas/placement-vectors.json)收录十条规则的候选表达、输入与预期位置。
- [NAS 源清单](inventory/README.zh-CN.md)：54 张编号工作表、外框明细和源工作簿来源信息。
- [NAS 语法源记录](grammar/README.zh-CN.md)：Options、Rule、Layout Step 和引用记录。

## 输入

使用本地固定版本 [examples/NAS](../../../../../tests/fixtures/upstream/NAS/README.md)，来源记录见 [examples/README.md](../../../../../tests/fixtures/upstream/README.md)。不得依赖外部浮动分支作为输入。

## 证据边界

已有 Descriptor/Schema 结构验证结果只属于 Schema 证据，不能证明完整 NAS 二进制 Decode/Encode 正确，也不能证明通用引擎正确。所有就绪报告都必须保留 INCOMPLETE、SEMANTIC_ONLY、DELEGATED 和权利状态方面的限制。

通用构造器及其语义由[通用 Codec 总体设计](../../design/generic-codec/README.zh-CN.md)负责。证明义务由[形式化验证框架](../../verification/formal/README.zh-CN.md)负责。
