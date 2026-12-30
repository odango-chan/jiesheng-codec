# Language、Rust 实现设计与形式化保障的对应关系

**状态** · 提案 · 等待联合评审。

## 评审摘要 · 2026-12-29 · 提案

**研究问题。** 下一条仅使用已支持构造的消息，能否只增加 Schema 和实例证据？如果合法消息迫使引擎判断消息名、读取外部过程标志、猜测边界或改变已有节点含义，就找到了反例。提议扩展前先记录最小输入。

**假设。** 源合同有版本。每个加载的 Profile 对应一个不可变计划。调用有界。发送和接收合同独立。首先检验 NAS。术语参考 ASN.1，字节由编码 Profile 决定。结构成功不推导过程状态或不透明值内部合法性。

**先读 [NAS 实例](../../validation/nas/nas-schema-mapping.zh-CN.md#nas-review)。** 暂时遮住候选计划。先从线缆布局推导字段值和终点，再从另一份结构值独立推导目标字节。用同一 ID 检查[组合矩阵](../generic-codec/grammar-coverage.zh-CN.md)、[Rust 状态](../generic-codec/rust-runtime.zh-CN.md)和[证明义务](../../verification/formal/formal-verification.zh-CN.md)。差异登记在[唯一台账](../../verification/formal/traceability/TRACEABILITY.md#codec-review)。

[RP-P1–P6 评审](../../verification/formal/formal-verification.zh-CN.md#residual-proof) · 从[逐规则台账](../../validation/nas/nas-schema-mapping.zh-CN.md#residual-nas)选取一个位置。分别核对[绑定](compilation-design.zh-CN.md#ld-residual)、[物理载荷](../generic-codec/rust-runtime.zh-CN.md#residual-runtime)及消费前的事实可用性。完整赋值通过不授予提前读取权限。

[AV-P1–P6 评审](../../verification/formal/formal-verification.zh-CN.md#availability-proof) · 从[目标](../../validation/nas/condition-bindings-v8.csv)追到[生产者](../../validation/nas/condition-operands-v8.csv)。核对[加载](compilation-design.zh-CN.md#ld-availability)是否在每条取值路径上建立依据，再验证[运行时](../generic-codec/rust-runtime.zh-CN.md#availability-runtime)在重复、回滚和拒付后不会读取旧实例。

[PRS-P1–P6 评审](../../verification/formal/formal-verification.zh-CN.md#presence-proof) · 将 [231 个绑定](../../validation/nas/nas-schema-mapping.zh-CN.md#presence-nas)与[分方向准入](compilation-design.zh-CN.md#ld-presence)及[调用内证据](../generic-codec/rust-runtime.zh-CN.md#presence-runtime)对照。即使总量一致，也要核对两个方向的差集。

[JS-P1–P6](../../verification/formal/formal-verification.zh-CN.md#joint-proof) · 从[存在性推导](language-design.zh-CN.md#joint-author)追溯到[准入](compilation-design.zh-CN.md#ld-joint)、[执行证据](../generic-codec/rust-runtime.zh-CN.md#joint-runtime)和[路径见证](../../validation/nas/nas-schema-mapping.zh-CN.md#joint-nas)。

[EX-P1–P6](../../verification/formal/formal-verification.zh-CN.md#extent-proof) · 从[区域声明](language-design.zh-CN.md#extent-author)追溯到[准入](compilation-design.zh-CN.md#ld-extent)、[有界执行](../generic-codec/rust-runtime.zh-CN.md#extent-runtime)及[实例核验](../../validation/nas/nas-schema-mapping.zh-CN.md#extent-nas)。

[RB-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rebuild-proof) · [默认规则](language-design.zh-CN.md#rebuild-author) → [隔离展开](compilation-design.zh-CN.md#ld-rebuild) → [逻辑事件](../generic-codec/rust-runtime.zh-CN.md#rebuild-runtime) → [重建证据](../../validation/nas/nas-schema-mapping.zh-CN.md#rebuild-nas)

[SY-P1–P6](../../verification/formal/formal-verification.zh-CN.md#syntax-proof) · [书写](language-design.zh-CN.md#syntax-author) → [展开](compilation-design.zh-CN.md#ld-syntax) → [执行](../generic-codec/rust-runtime.zh-CN.md#syntax-runtime) → [字段证据](../../validation/nas/nas-schema-mapping.zh-CN.md#syntax-nas)

[ES-P1–P6](../../verification/formal/formal-verification.zh-CN.md#es-proof) · [类型程序](language-design.zh-CN.md#es-author) → [基数](type-system.zh-CN.md#es-types) → [分帧](encoding-rules.zh-CN.md#es-wire) → [编译](compilation-design.zh-CN.md#es-load) → [语义](semantic-contracts.zh-CN.md#es-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#es-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#es-nas)

[PE-P1–P6](../../verification/formal/formal-verification.zh-CN.md#pe-proof) · [单一顺序](language-design.zh-CN.md#pe-author) → [基数](type-system.zh-CN.md#pe-types) → [分帧](encoding-rules.zh-CN.md#pe-wire) → [编译](compilation-design.zh-CN.md#pe-load) → [语义](semantic-contracts.zh-CN.md#pe-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#pe-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#pe-nas)

[UB-P1–P6](../../verification/formal/formal-verification.zh-CN.md#ub-proof) · [统一对象行](language-design.zh-CN.md#ub-author) → [角色](type-system.zh-CN.md#ub-types) → [分帧](encoding-rules.zh-CN.md#ub-wire) → [编译](compilation-design.zh-CN.md#ub-load) → [语义](semantic-contracts.zh-CN.md#ub-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#ub-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#ub-nas)

[OC-P1–P6](../../verification/formal/formal-verification.zh-CN.md#oc-proof) · [成员关联](language-design.zh-CN.md#oc-author) → [载荷形式](type-system.zh-CN.md#oc-types) → [分帧](encoding-rules.zh-CN.md#oc-wire) → [编译](compilation-design.zh-CN.md#oc-load) → [语义](semantic-contracts.zh-CN.md#oc-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#oc-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#oc-nas)

[OT-P1–P6](../../verification/formal/formal-verification.zh-CN.md#ot-proof) · [对象集](language-design.zh-CN.md#ot-author) → [开放类型](type-system.zh-CN.md#ot-types) → [分帧](encoding-rules.zh-CN.md#ot-wire) → [编译](compilation-design.zh-CN.md#ot-load) → [语义](semantic-contracts.zh-CN.md#ot-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#ot-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#ot-nas)

[JR-P1–P6](../../verification/formal/formal-verification.zh-CN.md#jr-proof) · [联合选择](language-design.zh-CN.md#jr-author) → [证据](type-system.zh-CN.md#jr-types) → [分帧](encoding-rules.zh-CN.md#jr-wire) → [编译](compilation-design.zh-CN.md#jr-load) → [语义](semantic-contracts.zh-CN.md#jr-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#jr-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#jr-nas)

[CU-P1–P6](../../verification/formal/formal-verification.zh-CN.md#cu-proof) · [选择表](language-design.zh-CN.md#cu-author) → [单值](type-system.zh-CN.md#cu-types) → [分帧](encoding-rules.zh-CN.md#cu-wire) → [编译](compilation-design.zh-CN.md#cu-load) → [语义](semantic-contracts.zh-CN.md#cu-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#cu-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#cu-nas)

[LS-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rp-proof) · [列表](language-design.zh-CN.md#rp-author) → [类型](type-system.zh-CN.md#rp-types) → [存在性](encoding-rules.zh-CN.md#rp-wire) → [路径门控](compilation-design.zh-CN.md#rp-load) → [语义](semantic-contracts.zh-CN.md#rp-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#rp-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#rp-nas)

[RG-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rg-proof) · [G 声明](language-design.zh-CN.md#rg-author) → [类型](type-system.zh-CN.md#rg-types) → [存在性](encoding-rules.zh-CN.md#rg-wire) → [键目录](compilation-design.zh-CN.md#rg-load) → [语义](semantic-contracts.zh-CN.md#rg-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#rg-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#rg-nas)

[BK-P1–P6](../../verification/formal/formal-verification.zh-CN.md#keys-proof) · [K 声明](language-design.zh-CN.md#keys-author) → [类型](type-system.zh-CN.md#keys-types) → [顺序](encoding-rules.zh-CN.md#keys-wire) → [键目录](compilation-design.zh-CN.md#keys-load) → [语义](semantic-contracts.zh-CN.md#keys-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#keys-runtime) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#keys-nas)

[FD-P1–P6](../../verification/formal/formal-verification.zh-CN.md#field-proof) · [W 声明](language-design.zh-CN.md#field-author) → [类型](type-system.zh-CN.md#field-types) → [边界](encoding-rules.zh-CN.md#field-wire) → [展开](compilation-design.zh-CN.md#field-load) → [语义](semantic-contracts.zh-CN.md#field-contract) → [执行](../generic-codec/rust-runtime.zh-CN.md#field-runtime) → [逐字段证据](../../validation/nas/nas-schema-mapping.zh-CN.md#field-nas)

[RL-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rel-proof) · [语法](language-design.zh-CN.md#rel-author) → [测量](encoding-rules.zh-CN.md#rel-encoding) → [关系](semantic-contracts.zh-CN.md#rel-contract) → [加载](compilation-design.zh-CN.md#ld-rel) → [运行时](../generic-codec/rust-runtime.zh-CN.md#rel-runtime) → [证据](../../validation/nas/nas-schema-mapping.zh-CN.md#rel-tests)

[SC-P1–P6](../../verification/formal/formal-verification.zh-CN.md#scalar-proof) · [语法](language-design.zh-CN.md#scalar-author) → [类型](type-system.zh-CN.md#scalar-types) → [单位](encoding-rules.zh-CN.md#scalar-encoding) → [语义](semantic-contracts.zh-CN.md#scalar-contract) → [准入](compilation-design.zh-CN.md#ld-scalar) → [执行](../generic-codec/rust-runtime.zh-CN.md#scalar-runtime) → [证据](../../validation/nas/nas-schema-mapping.zh-CN.md#scalar-tests)

[BT-P1–P6](../../verification/formal/formal-verification.zh-CN.md#bit-proof) · [排位](language-design.zh-CN.md#bit-author) → [位宽](type-system.zh-CN.md#bit-types) → [掩码](semantic-contracts.zh-CN.md#bit-contract) → [加载](compilation-design.zh-CN.md#ld-bit) → [执行](../generic-codec/rust-runtime.zh-CN.md#bit-runtime) → [证据](../../validation/nas/nas-schema-mapping.zh-CN.md#bit-tests)

[PB-P1–P6](../../verification/formal/formal-verification.zh-CN.md#surface-proof) · [写法](language-design.zh-CN.md#surface-author) → [归一化](semantic-contracts.zh-CN.md#surface-contract) → [诊断](compilation-design.zh-CN.md#ld-surface) → [执行](../generic-codec/rust-runtime.zh-CN.md#surface-runtime) → [生成类和跳转](../../validation/nas/nas-schema-mapping.zh-CN.md#surface-nas)

[IH-P1–P6](../../verification/formal/formal-verification.zh-CN.md#inherit-proof) · [默认值](language-design.zh-CN.md#inherit-author) → [加载](compilation-design.zh-CN.md#ld-inherit) → [共享执行](../generic-codec/rust-runtime.zh-CN.md#inherit-runtime) → [编译证据](../../validation/nas/nas-schema-mapping.zh-CN.md#inherit-pb)

[DC-P1–P6 评审](../../verification/formal/formal-verification.zh-CN.md#cycles-proof) · 从[条件出现](../../validation/nas/dependency-reads-v8.csv)追至[调用路径](../../validation/nas/dependency-paths-v8.csv)。检查[加载](compilation-design.zh-CN.md#ld-cycles)是否逐分量给出独立证据。核对[执行](../generic-codec/rust-runtime.zh-CN.md#cycles-runtime)的首错与计费。合法域变化另查 Profile 条文。

### 七项评审裁决

| ID | 问题 | 建议裁决 | 重新打开的条件 |
|---|---|---|---|
| RV-01 | 标量、串如何定值？ | 分开逻辑宽度、码点映射、存储与顺序。 | 非整字节值丢位，或未知枚举静默变成零。 |
| RV-02 | 失败后保留什么？ | 有界子项只提交一次。失败保留计费和诊断。 | 失败改动父半字节、推进游标或退还工作量。 |
| RV-03 | 谁决定存在性？ | 区分线缆证据、类型化存在性与适用性元数据。 | 判定需要调用方补充状态或误读前一重复实例。 |
| RV-04 | 何时检查一致性？ | 给 SEQUENCE 增加分方向退出断言。消费决策必须提前完成。 | 断言反过来选择布局，或退出时依赖仍不可用。 |
| RV-05 | 重复字段够用吗？ | 保留物理顺序并导出有效字段。 | 重复项覆盖首值、标记消费两次或循环失去进展。 |
| RV-06 | 哪些事实选择值？ | 每个出现实例绑定一个类型化元组和一项决策。每段只有一个消费者。发送时检查逆映射。 | 格式或方向丢失、宽度冲突、重复推进。 |
| RV-07 | 协议适配止于何处？ | Load 绑定 Profile 规则。证明不含 C7 的[有序组合](semantic-contracts.zh-CN.md#six-layout)。原始字节用 C1 字节序列，有合同的外部解释用 C10。 | 争议布局、不支持路径或外部值被静默当作已验证。 |

**NAS-R01 · 提案 · 待复审。** 沿 RV-02/03/05/07 核对[编写规则 §6.1](encoding-rules.zh-CN.md)、[LD-R](compilation-design.zh-CN.md#ld-r)、[语义 §4.7.1](semantic-contracts.zh-CN.md#receive-policy)、[Rust §10.2.1](../generic-codec/rust-runtime.zh-CN.md#rx-frame)、[证明任务 §12.2](../../verification/formal/formal-verification.zh-CN.md#rx-proof)与 [NAS 判据](../../validation/nas/nas-schema-mapping.zh-CN.md#rx-cases)。用首项畸形、后项有效的重复输入分别检查有效字段、物理区间及计费。

**RV-06 · NAS-R02/R03。** 沿[声明](encoding-rules.zh-CN.md#selector-authoring)、[语义](semantic-contracts.zh-CN.md#choice-key)、[加载](compilation-design.zh-CN.md#ld-s)、[Rust 帧](../generic-codec/rust-runtime.zh-CN.md#selector-frame)、[证明方案](../../verification/formal/formal-verification.zh-CN.md#selector-proof)及[NAS 案例](../../validation/nas/nas-schema-mapping.zh-CN.md#selector-cases)追踪同一 CaseId。首次依赖读取前，宽度和值分支必须一致。

**NAS-R04 · RV-03/05/07。** 从 [COUNT 分支](encoding-rules.zh-CN.md#count-authoring)关联到[区间和终点](semantic-contracts.zh-CN.md#count-domain)、[LD-C](compilation-design.zh-CN.md#ld-c)、[Rust 帧](../generic-codec/rust-runtime.zh-CN.md#count-frame)、[证明义务](../../verification/formal/formal-verification.zh-CN.md#count-proof)和 [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#qos-cases)。所选列表与尾部由不同节点负责。

**NAS-R05 · RV-03/04/05。** [声明值集](language-design.zh-CN.md#declarative-constraints) → [列表并集或投影大小](encoding-rules.zh-CN.md#match-authoring) → [内部有界匹配](semantic-contracts.zh-CN.md#match-count) → [LD-M](compilation-design.zh-CN.md#ld-m) → [Rust](../generic-codec/rust-runtime.zh-CN.md#match-frame) → [FM-P1–P8](../../verification/formal/formal-verification.zh-CN.md#match-proof) → [NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#flow-cases)。复用 C2/C4/C6。外部状态义务单独保留。

**NAS-R06 · RV-07 · 提案。** [范围](language-design.zh-CN.md#support-authoring) → [必需闭包](semantic-contracts.zh-CN.md#support-domain) → [LD-U](compilation-design.zh-CN.md#ld-u) → [Rust 分发](../generic-codec/rust-runtime.zh-CN.md#support-plan) → [证明义务](../../verification/formal/formal-verification.zh-CN.md#support-proof) → [分支案例](../../validation/nas/incomplete-rule-impact-audit.zh-CN.md#support-cases)。分别评审 Load 拒绝及执行排除。

**NAS-R07 · RV-01/02/05/07 · 提案。** [编码角色](language-design.zh-CN.md#value-authoring) → [存在性证据](type-system.zh-CN.md#value-presence) → [派生](encoding-rules.zh-CN.md#derived-input) → [观察关系](semantic-contracts.zh-CN.md#value-bridge) → [LD-V](compilation-design.zh-CN.md#ld-v) → [Rust 适配](../generic-codec/rust-runtime.zh-CN.md#value-adapter) → [证明方案](../../verification/formal/formal-verification.zh-CN.md#value-proof) → [NAS 案例](../../validation/nas/nas-schema-mapping.zh-CN.md#value-cases)。逐边界比较缺失、显式零及相符值。

**NAS-R08 · RV-02/05/07 · 提案。** [首错](semantic-contracts.zh-CN.md#fault-contract) → [预扣](semantic-contracts.zh-CN.md#charge-contract) → [逐输入完备性](semantic-contracts.zh-CN.md#execution-adequacy) → [Rust 回退](../generic-codec/rust-runtime.zh-CN.md#failure-state) → [证明方案](../../verification/formal/formal-verification.zh-CN.md#failure-proof) → [AR-X](../../validation/nas/nas-schema-mapping.zh-CN.md#fault-cases)。对同一输入比较相邻预算，对同一预算比较不同范围。

### 自审结论与剩余证据

**作者自审 · 验收前仍需修改。** 当前合同已能逐项检验以下分歧。保留[上一轮评审](../generic-codec/reviews/generic-design-review-2026-12-28.zh-CN.md)作为历史记录。

| 优先级 | 证据归属 | 关闭所需裁决 |
|---|---|---|
| 阻断 · GDR-001/002/007/008/009/011/012 | [语义](semantic-contracts.zh-CN.md) §2–7、Rust §10 | 复核非零入口、精确终点、掩码、有界 DAG 执行及多错误下计费和回滚。出现越界轨迹即否决。 |
| 阻断 · GDR-003/004/005/006 | [NAS 证据](../../validation/nas/README.zh-CN.md) | 裁决 C2/C6 扩展、十项 Placement、QoS 尾部、[逐分支准入](../../validation/nas/nas-schema-mapping.zh-CN.md#placement-matrix)、TV 冲突、条件和委托路径。逐路径明确支持或排除。 |
| 阻断 · GDR-010 | [源合同](../generic-codec/schema-contract.zh-CN.md)及 [NEWNAS](../../validation/newnas/README.zh-CN.md) | 用真实描述符证明扩展保留或明确拒绝。对比未知必需选项及其被剥离版本。二者都被接受且计划相同即失败。 |
| 高 · #8/#9 | [PFCP](../../validation/pfcp/README.zh-CN.md)及[包边界](../repository/repository-architecture.zh-CN.md) | 确认独立映射前提、Python 值保真、诊断限制和跨平台错误一致性。 |

逐 ID 记录版本、方向、样例、首个不同观察、合同归属和复核结果。否决时附最小反例及受影响调用方。整体结论须由独立评审给出。仍遵循[架构门禁](../generic-codec/architecture.zh-CN.md)。

## 1. 核心决策

Schema Language、数学语义、Rust 实现设计和形式化验证是同一合同的四个并行视角。

- **Language 设计**规定作者能够表达什么，以及每种声明意味着什么。
- **数学语义**给出独立于实现的精确定义。
- **Rust 实现设计**决定如何安全、高效地表示、编译、执行、拒绝和约束这些语义。
- **形式化验证**识别需要证明的主张、前提条件，以及 Rust 实现是否精化了独立语义。
- **测试与协议验证**提供可执行见证和符合性证据，但不能替代独立规格或证明。

Rust 设计暴露出未声明的语义选择时，必须反馈到 Language 和语义合同。形式化定义发现歧义时，也必须反馈到 Language 和 Rust 设计。不能让实现便利或证明工具当前的模型悄悄变成规范。

## 2. 端到端对应关系

Schema Language → DescriptorSet / SourceContract → Load → CoreSyntax IR → 不可变 ProfilePlan → Rust Runtime。

并行建立：
- Schema Language → 独立指称语义 → EncSpec / DecSpec / Reject / Resource。
- IR 和 ProfilePlan → 独立 Plan 语义。
- 独立语义 + Plan 语义 → 证明义务。
- Rust Runtime → 可观察执行轨迹与结果。
- 证明义务 + Rust 可观察行为 → 精化证据。
- NAS 标准 → NAS Profile 和独立 NAS 语义映射 → 实例符合性向量。

箭头表示必须建立可追溯关系，不表示所有模块已经实现或证明。Schema 源、数学关系和 Rust 可观察行为必须保持为相互独立的工件。

## 3. Language 到 Rust 的映射

| Language 概念 | Descriptor / 源表示 | Load / Plan 职责 | Rust 设计职责 | 形式化义务 |
|---|---|---|---|---|
| 核心类型 | Protobuf field/message/enum + 类型化 Option | 解析类型、存在性和约束 | 类型化 Value Adapter 与执行器 | 定义域和值映射 |
| INTEGER / ENUMERATED | 位宽、表示方式、显式线上映射 | 检查范围、唯一性、可表示性 | 安全转换；禁止隐式 enum cast | 定义域保持及必要时的单射性 |
| BIT STRING | bytes + 逻辑 SIZE/长度合同 | 解析位数、位序、填充策略 | 位串对象适配与位操作 | 逻辑位对应及填充 |
| OCTET STRING | bytes + SIZE/LENGTH/BOUNDARY | 确定消费范围及父边界 | 有界字节 Region | 范围精确性、不越界 |
| SEQUENCE | Message 声明及字段顺序 | 编译有序节点和依赖 | Sequence 执行器 | 顺序及 Frame 组合 |
| SEQUENCE OF | repeated field + COUNT/SIZE/终止条件 | 解析终止方式和进展条件 | 有界重复执行器 | 计数、终止和进展 |
| CHOICE | oneof + Selector/CASE | 检查选择器可用性及分支唯一性 | 选择器读取和分支执行器 | 唯一选择及单次消费 |
| CONDITION | 类型化字段引用及适用性元数据 | 解析依赖图；拒绝未解析的线上依赖 | Per-call 状态中的事实求值 | 可用性、未知值语义 |
| LENGTH / BOUNDARY | 显式长度来源、单位、覆盖范围 | 编译父子 Region 和一致性检查 | Checked Cursor / Region | 精确覆盖、不越过父边界 |
| NAS framing / M-C-O / IE 分派 | NAS Profile Options 和 Registry 元数据 | 编译 Profile 专用 framing/dispatch | Profile Adapter；通用 Core 不写 NAS 分支 | NAS 源规范到 Schema 的对应 |

此表是映射基线，不代表每个候选 Option 或 Rust 模块已经实现。每一行都需要细化为稳定需求编号和具体证据。

**评审规则。** 修改已有行前使用 [Language 原则](language-design.zh-CN.md#asn1-principle)。同一特性 ID 关联抽象值集、[准入决定](compilation-design.zh-CN.md#constraint-admission)、Rust 观察结果和反例。

| ID | 独立对照 | 应排除的简化 |
| --- | --- | --- |
| RV-01 | [命名数值、区间和位长](type-system.zh-CN.md#asn1-values)与受检转换对照 | 将最后一个命名值当作域上限，或裁去逻辑尾零。 |
| RV-02 | 声明的大小单位与编码范围、父区域终点对照 | 仅凭 SIZE 约束就消费前缀。 |
| RV-03/04 | [标志和地址的合法组合](encoding-rules.zh-CN.md#presence-subtype)与读取守卫、退出结果和游标对照 | 从必要性推出等价，或把未知标志转成假。 |
| RV-05/06 | 大小和活动分支与有序出现项及已消费位段对照 | 将元素个数当成八位组数，或将字段号当作选择器。 |
| RV-07 | 将两个选项版本与同一源含义对照 | 仅因同名就接受有损转换。 |

**有限设计检查。** RV-01 枚举全部 8 个三位操作码。区间和排除表达的正常域一致。两种推导的修改域均为 3–6。三位适配器的 256 个八位组中，8 个满足低位填充为零。RV-03 将标志缺失、假、真分别与地址缺失或长度 0、15、16、17 组合。并集与已知标志守卫加 SIZE 的结果在全部 15 组上一致，仅 2 组通过。这些检查仅比较谓词，未执行编译器或解码器。

**RV-06/07 · 公共选择关系。** [对象集](language-design.zh-CN.md#object-sets) → [线上绑定](encoding-rules.zh-CN.md#relation-binding) → [C4 关系](semantic-contracts.zh-CN.md#row-semantics) → [LD-TABLE](compilation-design.zh-CN.md#ld-table) → [Rust 索引](../generic-codec/rust-runtime.zh-CN.md#row-index) → [REL-P1–P6](../../verification/formal/formal-verification.zh-CN.md#relation-proof) → [NAS 案例](../../validation/nas/nas-schema-mapping.zh-CN.md#relation-cases)。正向与反向分别核验。

**Registry 迁移 · 提案。** 从[源投影](language-design.zh-CN.md#registry-derivation)到 Descriptor 和 IR 均保留 RuleId 与绑定路径。[Load](compilation-design.zh-CN.md#ld-registry) 区分完整值谓词与可执行守卫。不可变 Plan 保留选行、顺序动作和剩余检查的定义。实际选择、存在状态和预算均属于单次调用。将[审计记录](../../validation/nas/nas-schema-mapping.zh-CN.md#registry-asn1)追溯至 [RA-P1–P6](../../verification/formal/formal-verification.zh-CN.md#registry-proof)。

**生成布局 · 提案。** 按 [LD-LC](compilation-design.zh-CN.md#ld-layout-recovery) 将源路径、动作身份及推导见证带入 IR。准入调度沿用现有序列、区域及重复节点。选定计数、迭代序号及排他终点归单次调用所有。按 [LC-P5](../../verification/formal/formal-verification.zh-CN.md#layout-count-proof) 比较显式和生成计划，包含失败动作。

**子项作用域 · 提案。** 按 [LD-CS](compilation-design.zh-CN.md#ld-child-scope) 在使用点绑定子计划、守卫、前缀归属、返回策略、委托和后续动作。仅共享不可变定义。调用帧保存实例路径、边界、暂存结果和预算引用。父项在提交位置恢复。按 [CS-P1–P5](../../verification/formal/formal-verification.zh-CN.md#child-scope-proof) 追溯成功和失败出口。

**联合边界 · 提案。** [LD-LB](compilation-design.zh-CN.md#ld-extent) 保留从源定义到各区域、计数和重复节点的类型化关联。不可变计划保存单位、角色、选择表和后续动作。线上观察、逻辑数量、剩余物理次数、当前上限和暂存写入归单次调用。测长、进入区域及推进游标前使用受检转换。将成功与失败转换均关联至 [LB-P1–P5](../../verification/formal/formal-verification.zh-CN.md#extent-proof)。

## 4. 每项语义特性需要四类关联工件

每个 Language 特性或构造器都维护四种相互关联的描述：

1. **Language 合同：** 作者可见语法、合法组合、默认值、版本及诊断。
2. **数学合同：** 抽象定义域、源指称、独立 Encode/Decode 关系、拒绝条件、资源/进展规则及组合性质。
3. **Rust 设计合同：** Descriptor 提取、规范化 IR/Plan 节点、Rust 类型/模块/函数、所有权、状态转换、错误和限制。
4. **证据合同：** 定理/引理编号与假设、正反例、测试、协议条款和 CI 证据。

不要求四类工件严格串行完成。一个特性可以从 Language 提案和 Rust 设计草图并行开始；但只有语义决策明确、静态与动态职责分离、相关证据有记录后，才能标记为受支持。

## 5. 共享生命周期与职责边界

| 阶段 | 输入 → 输出 | 静态或动态 | 主要职责方 |
|---|---|---|---|
| 作者编写 | .proto + 类型化 Options | 静态源 | Language |
| Descriptor 接入 | DescriptorSet → 无损源模型 | 静态 | descriptor / source contract |
| Load | 源模型 → CoreSyntax IR → 不可变 ProfilePlan | 静态 | load / compiler |
| Decode | 有界线上输入 → 结构化值 + 消费范围 | 每次调用动态执行 | wire / layout / rules / value |
| Encode | 结构化值 → 线上字节 | 每次调用动态执行 | value / layout / rules / wire |
| 协议符合性 | 标准条款 + Profile + 向量 → 覆盖与证据 | 静态及可执行验证 | NAS/PFCP validation |
| 精化保障 | 语义 + Plan + Rust 行为 → 证明/证据 | 横向贯穿 | formal model / traceability |

通用 Runtime 不得依赖 NAS 消息名称。NAS Profile 将协议专用规则映射到通用 Language 构造。Load 解析静态引用并编译不可变 Plan。Decode/Encode 各自拥有 Cursor、Facts、Values、Budget 和临时输出。不能依赖调用方传入隐式协议 Context 来弥补源定义缺失。

## 6. Rust 实现设计如何产生形式化义务

Rust 设计不是形式化工作的下游文书。每种表示和操作都隐含可失败的主张，因此它本身就是形式化义务的来源。

| Rust 设计决策 | 必须成立的数学主张 | 需要排除的典型反例 |
|---|---|---|
| BitPos / Checked Cursor | Cursor 始终位于当前 Region 内 | 子边界之外多读一位 |
| 半开 Region | 子 Region 包含于父 Region | 子终点超过父终点 |
| Presence 枚举 | Absent 与 Present(default) 不同 | false 被折叠成缺失 |
| 不可变 ProfilePlan | 调用期间 Plan 不改变 | 某次调用修改共享 Plan |
| Per-call CallState | 并发调用彼此隔离 | Facts/Cursor 泄漏 |
| Checked Arithmetic | 溢出不能改变接受的范围 | 长度乘法回绕 |
| Transactional Writer | Encode 失败不暴露成功的部分输出 | 后续报错但返回部分字节 |
| Repeat 执行器 | 每轮有进展或有限计数递减 | 零宽无界循环 |
| Selector 所有权 | Selector 位恰好消费一次 | Lookahead 与分支重复消费 |
| 错误分类 | 非法/不支持输入在规定阶段拒绝 | Load 歧义被拖到 Runtime |

每个主张都需要定义前置条件、后置条件、不变量、失败行为和组合规则。Rust 的内存安全论证（借用、别名、初始化、panic、分配）是额外的实现义务，不能替代线上语义正确性。

## 7. 形式化保障与设计并行分层推进

形式化工作与语义设计、Rust 设计同步启动，不需要等全部设计完成后才开始。随着设计推进，保障范围逐层扩展：

- **特性级模型：** 新类型/Option/构造器设计时定义数学域和关系，尽早暴露歧义与反例。
- **Load/编译模型：** 说明 DescriptorSet 元数据何时保持、规范化、拒绝或编译进 Plan。
- **执行模型：** 独立定义 EncSpec 和 DecSpec、精确消费、错误、资源预算和组合。
- **Rust 精化模型：** 针对每个实现切片，将 Rust 状态转换和输出关联到独立模型。可以增量建立，不代表整个 Codec 已经证明。
- **协议实例符合性：** 证明 NAS 源条款及消息字段映射到受支持构造并满足其假设。使用既有构造的新消息需要实例符合性证据，不需要重新证明通用引擎。

整体保障链：源语义 → Load/Plan 保持性 → 抽象执行正确性 → Rust 精化 → NAS 实例符合性。每个箭头都是独立义务。仅有往返测试不能证明这条链。

## 8. 增量工作流程

1. 声明协议/语言需求并分配稳定 ID。
2. 定义作者可见的 Schema 声明及合法/非法示例。
3. 独立定义数学语义，分别定义 Encode 和 Decode。
4. 设计 Descriptor → IR → Plan 映射。
5. 设计 Rust 表示、模块边界、所有权和状态转换。
6. 从语义和 Rust 设计共同推导证明义务，并补充反例。
7. 添加正反例测试及能区分常见错误实现的协议向量。
8. 联合评审全部工件；在统一追溯台账登记准确路径、定理编号、Rust 符号、测试编号和提交。
9. 标记特性状态：提议、已设计、已实现、已验证；不能混为一谈。

这是迭代流程。第 2–6 步可能发现设计缺陷并返回修订，不能通过在代码中静默填补缺口继续推进。

## 9. 统一追溯身份与变更控制

使用稳定需求/特性 ID 关联协议条款及版本、Schema Option/字段路径、设计章节、数学定义及构造器、Descriptor → IR → Plan 转换规则、Rust 模块/类型/函数、定理/引理及假设、正反例测试与协议向量、CI 运行和源码提交。

统一使用现有 Formal Traceability Ledger，不另建相互竞争的台账。语义合同变更必须审查全部关联工件。Rust 纯重构必须证明可观察行为不变。新增构造器或改变构造器语义会产生新的证明义务；新增一个使用既有构造器的消息，则产生 Profile 符合性义务。

## 10. 范围与授权边界

本篇允许并行开展 Language、Rust 实现设计和形式化义务梳理，不代表授权生产代码实现、语义冻结、合入、发布或宣称证明完成。Rust 实现设计现在即可推进；生产实现仍受仓库现有整体工程门禁和 Owner 明确授权约束。Lean 是闭合特定证明义务的工具，不是讨论或设计这些义务的前置条件。

## 11. 关闭前所需证据

1. 将八种核心类型候选 Language 与历史 CoreSyntax、现有 Descriptor Fixture 对齐。
2. 为每个 Option 定义无损 Source Model、规范化 IR 节点和不可变 ProfilePlan 节点。
3. 按映射表审查 Rust Runtime 类型/模块，识别缺失或过度抽象。
4. 从这些映射推导特性级形式化定义和反例。
5. 将 NAS 封装和委托负载贯穿 Primitive、Boundary、Presence、Sequence、Repeat、Choice 的复核。
6. 在宣称任何特性完成前，更新统一追溯台账。

<a id="v1-review"></a>
### 冻结准备（仅作者自查）

采用 [V1 裁决规则](language-design.zh-CN.md#language-v1-convergence)与[统一台账](../../verification/formal/traceability/TRACEABILITY.md#v1-claims)。本次对齐 [#28](https://github.com/odango-chan/jiesheng-codec/pull/28)、[#32](https://github.com/odango-chan/jiesheng-codec/pull/32)、[#33](https://github.com/odango-chan/jiesheng-codec/pull/33)，并引用固定版本的 [#27](https://github.com/odango-chan/jiesheng-codec/pull/27) 和 NAS 审计证据。后两者只提供反例线索。保留原分支、Schema 和证据状态。

| 分类与归属 | 发现和处置 | 所需证据 |
|---|---|---|
| 表达能力 · Language · A1 | 有序组合替代 C7 要求归属唯一。未声称覆盖任意跳转。 | 对超出有序域的必需用例，须给出有依据的排除，或逐一反驳候选表达。 |
| 通用语义及编译 · #6 · A1/A3 | 高。区分终点与增量、必需委托与选中委托。已修订证明方案表述。Full 缺少可行分支的必需接口时阻塞。 | 用多个调用方复核 RV-02、SU-P1–6 及两个方向。禁止临时降为 Restricted。 |
| 协议 Profile · #7 · A2 | 高。Relay 的 LV 与 Type 6 冲突需要经接受的版本绑定。隔离 SOR 预检既不能准入缺失的形状合同，也不能修复正向条件分支选择。 | 两者均需独立分方向见证和支持域。保留零、截断、正常值对照。U1 八个活动空列表问题在范围内时须按位置处置。 |
| 协议 Profile · #7 · A2 | PFPI 存在多个合法分解时，引擎不能自行设定优先级。 | 要求独立判别证据，或在更早的决策点显式排除。检查后继字段。 |
| 书写优化 · 不阻塞 | 若显式合同正确，推迟删除剩余 SIZE、使用角色和数字端点。 | 采纳改写时才要求 A3 保持。错误的限制仍属于 A2。 |

**阶段边界。** #6 留待交叉复核。#7 要求 NAS 与 NEWNAS 独立的选项及追踪证据。#8 需要独立 PFCP 证据。#9 负责运行时整体收口。[#10](https://github.com/odango-chan/jiesheng-codec/issues/10) 要求前五阶段完成及独立评审人。[#31](https://github.com/odango-chan/jiesheng-codec/issues/31) 跟踪 A4 绑定。本次准备和 CI 均不产生独立裁决、Owner 接受或实施授权。
