# NAS 验证

**状态：** 已有映射基线 · 条款级复核和完整符合性验证仍未完成。

## 权威文档

- [NAS Schema 映射](nas-schema-mapping.zh-CN.md)：源清单、规则就绪状态、逐项映射要求和最小修改流程。
- [NAS 外框事实](nas-framing.zh-CN.md)：外框类别、字节/位消费规则和来源样例。
- [SEMANTIC_ONLY 条件审计](semantic-only-condition-audit.zh-CN.md)：Registry v8 分类、无 Context 边界和 258 条规则的机器可读清单。
- [INCOMPLETE 规则影响审计](incomplete-rule-impact-audit.zh-CN.md)：Registry v8 三条不完整规则的准确嵌套消息/字段路径及条件覆盖范围。
- [Delegated Structure 清单](delegated-structure-inventory.zh-CN.md)：Registry v8 就绪状态/边界计数，以及 115 条 Delegated Structure 规则的 123 个字段级引用。

## 证据索引

[规则](schema-rules-v8.csv) · [字段](schema-fields-v8.csv) · [入口路径](schema-paths-v8.csv) · [第 8 项读表说明](nas-schema-mapping.zh-CN.md)

[Registry v8 ASN.1 审计](nas-schema-mapping.zh-CN.md#registry-asn1) · [833 条逐项裁决](registry-asn1-v8.csv) · [证明方案](../../verification/formal/formal-verification.zh-CN.md#registry-proof)

[规则载荷与决策表](nas-schema-mapping.zh-CN.md#residual-nas) · [逐规则字节](registry-payload-v8.csv) · [步骤](registry-steps-v8.csv) · [位图](registry-decisions-v8.csv)

[条件取值与调度](nas-schema-mapping.zh-CN.md#availability-nas) · [规则](condition-rules-v8.csv) · [目标](condition-bindings-v8.csv) · [操作数](condition-operands-v8.csv) · [条件块](condition-blocks-v8.csv) · [导入](condition-imports-v8.csv)

[分方向存在性与 M/C/O](nas-schema-mapping.zh-CN.md#presence-nas) · [231 个绑定](presence-audit-v8.csv) · [2,519 个对照](presence-vectors-v8.csv)

[联合可满足性](nas-schema-mapping.zh-CN.md#joint-nas) · [710 个位置](joint-paths-v8.csv) · [11 个修订开关](joint-switches-v8.csv)

[长度集合与子项边界](nas-schema-mapping.zh-CN.md#extent-nas) · [205 个布局](extent-spectra-v8.csv) · [888 条路径](extent-paths-v8.csv) · [7,494 个探针](extent-edges-v8.csv)

[声明重建](nas-schema-mapping.zh-CN.md#rebuild-nas) · [833 个标识](rebuild-manifest-v8.csv) · [315 条结构检查](rebuild-checks-v8.csv) · [230 条轨迹](rebuild-traces-v8.csv)

[保留语法](nas-schema-mapping.zh-CN.md#syntax-nas) · [PB 示例](nas-schema-mapping.zh-CN.md#syntax-pb) · [653 条规则](syntax-rules-v8.csv) · [1,930 条声明](syntax-declarations-v8.csv)

[M · 取消显式布局](nas-schema-mapping.zh-CN.md#es-nas) · [205 个类型](sequence-owners-v8.csv) · [905 步](sequence-steps-v8.csv) · [约束](sequence-facts-v8.csv) · [接收](sequence-receive-v8.csv)

[L 与顺序执行](nas-schema-mapping.zh-CN.md#pe-nas) · [24 段](choice-recovery-v8.csv) · [差分](choice-direct-v8.csv) · [接收处置](choice-quota-v8.csv)

[J 与路径终止性](nas-schema-mapping.zh-CN.md#ub-nas) · [59 项](choice-bindings-v8.csv) · [205 条布局](choice-layouts-v8.csv) · [24 段](choice-placements-v8.csv) · [探针](choice-anchors-v8.csv)

[I 与对象集](nas-schema-mapping.zh-CN.md#oc-nas) · [57 项](choice-cases-v8.csv) · [处置](choice-actions-v8.csv) · [线缆对照](choice-tails-v8.csv)

[H 与开放类型](nas-schema-mapping.zh-CN.md#ot-nas) · [35 组来源](choice-sources-v8.csv) · [开放项](choice-open-v8.csv) · [15 个保留键](choice-policy-v8.csv)

[联合选择](nas-schema-mapping.zh-CN.md#jr-nas) · [35 组](choice-joint-v8.csv) · [171 条路径](choice-paths-v8.csv) · [571 个保留键](choice-reserved-v8.csv)

[35 组 CHOICE](nas-schema-mapping.zh-CN.md#cu-nas) · [154 个成员](choices-v8.csv) · [接收对照](nas-schema-mapping.zh-CN.md#cu-tests)

[94 个列表](nas-schema-mapping.zh-CN.md#rp-nas) · [逐项清单](repeated-v8.csv) · [未完成分支与反例](nas-schema-mapping.zh-CN.md#rp-tests)

[Registry 单一来源](nas-schema-mapping.zh-CN.md#rg-nas) · [833 行](registry-targets-v8.csv) · [34 个列表](nas-schema-mapping.zh-CN.md#rg-size) · [清单](list-size-v8.csv) · [差分回放](nas-schema-mapping.zh-CN.md#rg-tests)

[W 扩展审计](nas-schema-mapping.zh-CN.md#keys-nas) · [五种声明对照](binding-options-v8.csv) · [CI 与重放](nas-schema-mapping.zh-CN.md#keys-tests)

[移除 NAS.F](nas-schema-mapping.zh-CN.md#field-nas) · [230 个位置](field-options-v8.csv) · [差分与覆盖](nas-schema-mapping.zh-CN.md#field-tests)

[规则审计](nas-schema-mapping.zh-CN.md#rel-nas) · [字段](rel-fields-v8.csv) · [选择组](rel-choices-v8.csv) · [关联](rel-links-v8.csv) · [边界](rel-extents-v8.csv) · [码域](rel-domains-v8.csv)

[公共选项](nas-schema-mapping.zh-CN.md#scalar-nas) · [字段](scalar-fields-v8.csv) · [所有者](scalar-types-v8.csv) · [角色](scalar-roles-v8.csv) · [大小试验](scalar-sizes-v8.csv) · [属性](scalar-params-v8.csv)

[位布局审计](nas-schema-mapping.zh-CN.md#bit-nas) · [字段](bit-fields-v8.csv) · [所有者](bit-types-v8.csv) · [枚举](bit-enums-v8.csv) · [固定区](bit-fixed-v8.csv) · [配对](bit-pairs-v8.csv)

[三种 PB 写法](nas-schema-mapping.zh-CN.md#surface-nas) · [逐字段声明](surface-fields-v8.csv) · [变异样例](surface-errors-v8.csv)

[继承与 Python 证据](nas-schema-mapping.zh-CN.md#inherit-nas) · [头部示例](nas-schema-mapping.zh-CN.md#inherit-pb) · [461 个所有者](inherit-inventory-v8.csv) · [1,930 个字段](inherit-fields-v8.csv) · [427 个位置](inherit-domains-v8.csv)

[前向依赖与 SCC](nas-schema-mapping.zh-CN.md#cycles-nas) · [读取](dependency-reads-v8.csv) · [路径](dependency-paths-v8.csv) · [图](dependency-graphs-v8.csv) · [有环分量](dependency-cycles-v8.csv) · [向量](dependency-vectors-v8.csv)

[布局与计数审计](nas-schema-mapping.zh-CN.md#layout-count-audit) · [205 条布局](element-layout-v8.csv) · [28 条计数](count-v8.csv)

[嵌套子项作用域](nas-schema-mapping.zh-CN.md#child-scope-audit) · [28 个字段裁决](child-scope-v8.csv)

[长度、计数与边界联合审计](nas-schema-mapping.zh-CN.md#extent-audit) · [82 条长度](length-boundary-v8.csv) · [53 个循环](container-end-v8.csv) · [126 个绑定](boundary-sites-v8.csv) · [384 组映射](partial-count-map-v8.csv)

- [Placement 分段与边界样例](placement-vectors.json)收录十条规则的候选表达、输入与预期位置。
- [NAS 源清单](inventory/README.zh-CN.md)：54 张编号工作表、外框明细和源工作簿来源信息。
- [NAS 语法源记录](grammar/README.zh-CN.md)：Options、Rule、Layout Step 和引用记录。

## 输入

使用本地固定版本 [examples/NAS](../../../examples/NAS/README.md)，来源记录见 [examples/README.md](../../../examples/README.md)。不得依赖外部浮动分支作为输入。

## 证据边界

已有 Descriptor/Schema 结构验证结果只属于 Schema 证据，不能证明完整 NAS 二进制 Decode/Encode 正确，也不能证明通用引擎正确。所有就绪报告都必须保留 INCOMPLETE、SEMANTIC_ONLY、DELEGATED 和权利状态方面的限制。

通用构造器及其语义由[通用 Codec 总体设计](../../design/generic-codec/README.zh-CN.md)负责。证明义务由[形式化验证框架](../../verification/formal/README.zh-CN.md)负责。
