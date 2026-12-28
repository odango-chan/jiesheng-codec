# 现有 NAS Schema 映射方案

[通用语法、转换与证明方案](../../design/generic-codec/grammar-coverage.zh-CN.md)

**状态：** 已核对合同、规则引用和布局清单，逐条协议语义仍待复核  
**本地基线：** `examples/NAS/`，复制自来源提交 73b5a7cba27c92217933cec87d414cf408812888  
**目的：** 在尽量减少源 Schema 修改的前提下，使用现有 NAS Schema 验证通用 Codec 设计。

[外框与转换规则](nas-framing.zh-CN.md) · [TypeExpr / Component / WirePlan 映射台账](nas-type-wire-mapping-ledger.zh-CN.md) · [形式化验证中间盘点表](../../../references/formal-verification/nas-inventory/README.md)

## 1. 背景与范围

Jiesheng Codec 不需要重新设计一套 NAS Schema。本仓库 `examples/NAS/` 已包含完整的 5GS NAS Protobuf Schema 副本。

本文规定如何在通用设计过程中使用这份 Schema。本文不重新定义 NAS 协议语义，也不表示当前 Codec Runtime 已经支持这份 Schema。

当前固定基线如下：
- Schema 版本：2.4.0；
- 自定义选项合同：contracts/nascodec/v1/nas_options.proto；
- 规则注册表：v8，共 833 条规则；
- 消息：58 个（37 个 5GMM、1 个安全保护封装、20 个 5GSM）；
- IE 定义：177 个，结构完整；
- 消息内容行：669 行；IE 出现项：427 项；
- DescriptorSet SHA-256：858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca。

该包报告的结构验证结果为 PASS=10017、FAIL=0、SKIP=73、PARTIAL=0。这些数字只代表 Schema 验证结果，不代表 Codec Runtime 正确性。

该包还记录了 3 条 INCOMPLETE 规则、258 条标记为 SEMANTIC_ONLY 的外部上下文条件。完整 NAS 二进制 Decode/Encode Runtime 尚未实现。rights_status 仍为 review-required。

## 2. 映射目标

为每个影响线缆格式的源定义建立可追溯映射：

协议条款和 Profile
→ NAS 自定义选项、字段元数据或规则负载
→ 规范化通用 CoreSyntax
→ 独立的 Load / Encode / Decode / Reject / Resource 合同
→ 后续 Rust 设计职责
→ 验收示例和证据。

每个源项目必须分别记录两个正交维度：源描述正确性（Verified / Defective / Unresolved）和处理方式（Direct / Normalize / Delegate / Generic gap / Unsupported）。同一项可以既是 Defective，也需要 Generic gap。不得将两个维度合并成互斥分类。

处理方式定义如下：

1. Direct：由现有通用构造器直接表达。
2. Normalize：通过确定性、无损的 Load 规范化转换。
3. Generic gap：需要新增协议无关构造器，或精确定义现有构造器的扩展。
4. Delegate：负载内容由外部规范定义，但边界和字节所有权明确。
5. Unsupported：在文档规定的阶段明确拒绝。

不能因为选项消息存在，或者 DescriptorSet 能成功 Load，就将规则认定为已支持。

## 3. 源清单

### 3.1 Descriptor 和元数据层

需要联合检查以下源工件：
- packages/ca/protocol/nas/v1/ 下的 8 个 NAS .proto 源文件；
- contracts/nascodec/v1/nas_options.proto 中的公开类型化选项；
- (nas_file).rules 中嵌入的规则注册表；
- DescriptorSet 身份侧文件和 DescriptorSet 原始字节；
- 生成的 Python 类型和生成漂移检查；
- 完整 Schema 验证、规则就绪状态、一致性及覆盖率证据。

不得将生成代码当作第二份 Schema。真正的源工件是 .proto 文件和固定版本的 DescriptorSet。生成代码只是派生视图。

### 3.2 规则注册表

源合同定义了 9 种规则：

| NAS 规则类型 | 需要评估的通用设计领域 | 初始映射问题 |
|---|---|---|
| CONDITIONAL | Condition / Presence | 能否表达条件类型、依赖、方向和依赖不可用时的行为，而不引入 NAS 专用逻辑？ |
| ELEMENT_LAYOUT | Sequence / Nested / Repeat / Length / Choice / Delegate | 有序步骤、嵌套块、重复元素和显式终止能否组合式规范化？ |
| PLACEMENT | Placement / positioned regions | 能否表达锚点、分段顺序、共享八位组和精确边界？ |
| LENGTH_WIDTH | Primitive / Length | 长度宽度选择和依赖判别字段的分支能否表达为类型化参数？ |
| ALTERNATE_IEI | Choice / Dispatch | 主、备用线缆选择值能否表达，而不在核心引擎中增加 IEI 专用分支？ |
| COUNT | Count / Repeat | 计数来源、分支选择和列表关联能否通用表达？ |
| LENGTH_DERIVATION | Length / BoundedRegion | 被测量区域、起点、包含规则和条件推导能否表达？ |
| CONSISTENCY | Value constraints / cross-field relations | 这是通用关系合同、Load 约束，还是 Decode/Encode 校验规则？ |
| DELEGATED_STRUCTURE | Delegate / OpaqueBytes / BoundedRegion | 交接边界是否精确？能否保留字节而不声称理解内部语义？ |

该表是映射工作清单。“通用设计领域”一列同时列出 CoreSyntax 构造器和语义子特征。Length、Count、Condition、Scope 不构成 C1–C11 之外的顶层构造器；其表达方式以 [semantic-contracts.zh-CN.md](../../design/generic-codec/semantic-contracts.zh-CN.md) 为准。该表不表示 Jiesheng 已经支持这些构造器。

### 3.3 Layout 步骤清单

NAS Layout 语言目前定义了以下步骤：

| Layout 步骤 | 通用设计领域 | 必须明确的语义问题 |
|---|---|---|
| FIXED_OCTETS | Primitive / Reserved region | 固定值、所有权，以及该区域是实际输出还是仅用于检查 |
| FIELD | Primitive / Value bridge | 字段身份、位置、宽度、值约束和 Cursor 来源 |
| LENGTH_FIELD | Length / BoundedRegion | 前缀宽度、测量区域、是否包含前缀、溢出和父 Cursor |
| DISCRIMINATOR_OCTET | Choice / Dispatch | 选择字段所有权、消费规则和共享位规则 |
| ONE_OF_VARIANT | Choice | 分支选择、分支边界和所选值的存在性 |
| REPEATED_ELEMENT | Repeat / Nested | 元素计划、计数或终止符、进度和尾部行为 |
| CONDITIONAL_BLOCK | Presence / Condition / Sequence | 事实可用性、Absent 消费量和嵌套 Cursor 行为 |
| END | Sequence / BoundedRegion | 精确结束边界和父 Cursor 返回值 |
| DELEGATED_PAYLOAD | Delegation / OpaqueBytes | 交接边界、所有权、保留和重新输出 |

### 3.4 其他线缆元数据

映射还必须覆盖：
- 字段身份、Protobuf 类型、枚举域、数值范围、字节长度范围；
- Wire Role：Header、Spare Half-Octet、Mandatory IE、Optional IE、Decoder-only；
- IEI、IEI 宽度、IE 格式和类别、长度指示及长度宽度规则；
- 编码顺序、消息方向、可选性和条件规则引用；
- 位坐标、位宽、固定/保留位区域及跨八位组延续；
- Discriminator 类型、取值和来源（线缆类型、兄弟字段、祖先字段、嵌入式 IEI）；
- Count 和 Length Derivation 引用；
- Placement 规则引用和变长位置元数据；
- Consistency 和 Delegated Structure 引用；
- 安全封装角色、选择项和不透明负载边界；
- 规范冲突及其明确的 Validator 处理方式；
- 未知 IE 集合及其线缆位置、顺序保留规则。

## 4. 必须保留规则就绪状态

源注册表区分：
- EXECUTABLE；
- EXECUTABLE_WITH_CONTEXT（历史分类，需要检查实际语义）；
- DELEGATED；
- INCOMPLETE；
- SEMANTIC_ONLY。

映射必须保留这些区别。

特别是：
- INCOMPLETE 不能被转换为猜测出来的布局。
- SEMANTIC_ONLY 外部过程状态条件不能由基础结构 Codec 静默执行。
- DELEGATED 表示线缆边界已知，而内部负载语义属于其他规范。
- 边界已知不代表委托负载的内部语义已经得到验证。
- Load 成功不代表 Decode/Encode 已具备执行能力。

当前完整 Schema 在全量注册表中记录了 3 条 INCOMPLETE 规则，并有 258 条 SEMANTIC_ONLY 外部上下文条件。映射报告必须列出具体规则 ID 和受影响的消息、字段。不能只根据总数推断哪些消息已支持。

## 4.1 NAS 优先审计——第一轮证据盘点

**结论：部分清单已核实，尚未完成逐字段审计。** 本轮检查了固定版本的 NAS 选项合同、内嵌 Registry v8、现有 Framing 清单和上述映射方案。目标是确认源模型已经声明了什么，以及通用设计需要提供哪些语义。本轮不能证明 Runtime 能正确执行这些规则。

### 4.1.1 已复核的源计数

`examples/NAS/schema/nas_rules.proto` 中的 Registry v8 包含 833 条规则。对固定文件中的结构化 `kind` 字段计数如下：

| 规则类型 | 数量 | 通用语义候选 | 第一轮判定 |
|---|---:|---|---|
| CONDITIONAL | 380 | Presence + Condition + 类型化事实/依赖查询 | 候选为 Normalize；其中 258 条为 SEMANTIC_ONLY，必须排除在基础结构执行之外 |
| ELEMENT_LAYOUT | 205 | Sequence + 有界区域 + Choice + Repeat + Delegate | 候选为 Normalize；必须明确每个步骤序列和终止模式的 Plan 合同 |
| DELEGATED_STRUCTURE | 115 | 有界 Delegate / OpaqueBytes | 114 条标记为 DELEGATED，1 条为 INCOMPLETE。边界已知不等于内部内容已验证 |
| LENGTH_DERIVATION | 82 | Length + 被测量区域 + 起点/包含策略 | 候选为 Normalize；必须明确长度起点、包含字节、单位、宽度和父边界 |
| COUNT | 28 | Count + Repeat | 候选为 Normalize；必须明确计数来源和列表关联 |
| PLACEMENT | 10 | Placement + 区域/分段所有权 | 通用能力候选；共享 Octet、分段重叠和空洞语义仍需审查 |
| ALTERNATE_IEI | 8 | Dispatch 别名/选择器规范化 | 候选为 Normalize；必须同时定义接收选择和 Encode 主选择器 |
| LENGTH_WIDTH | 3 | 长度宽度选择 | 候选为 Normalize；必须明确选择器、方向、默认值和缺失分支行为 |
| CONSISTENCY | 2 | 跨字段关系/值约束 | 归属尚未确定：Load、Encode、Decode 还是更高层语义校验 |

以上是源 Registry 计数，不是通用构造器数量，也不是 Runtime 支持数量。九类计数之和为 833。三条 INCOMPLETE 规则的准确 ID 是：

- `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`
- `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`
- `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`

固定 Registry 中有 258 条 SEMANTIC_ONLY 条件规则。这些规则描述外部过程/上下文适用性，基础 Codec 不能把它们当作纯结构字段存在性条件执行。

### 4.1.2 NAS 线上封装已经比 BER TLV 更丰富

现有 Framing 清单将 669 条消息内容记录划分为十种实际出现的格式：

| NAS 格式 | 记录数 | 核心线上行为 | 抽象语义候选 |
|---|---:|---|---|
| T | 当前记录清单中为 0 | 仅标识符出现 | Dispatch/Presence；没有值负载 |
| V-1 | 102 | 两个字段共享一个 Octet，通过位所有权选择半字节 | Bit Field 序列 / 共享 Placement |
| V-3 | 175 | 固定宽度值，没有 Tag 或 Length | 定宽 Primitive |
| V-tail | 1 | 值消费声明的父区域剩余部分 | 有界剩余区域 / 显式尾部策略 |
| TV-1 | 35 | Tag 和 Value 共享一个 Octet | Tagged Selector + Bit Field |
| TV-3 | 21 | 完整 Tag 后跟定宽 Value | Tagged 定宽值 |
| LV-4 | 8 | 一个 Octet 的 Length 后跟 Value | Length + 有界 Value |
| TLV-4 | 201 | 一个 Octet IEI、一个 Octet Length、Value | Tagged + Length + 有界 Value |
| LV-E-6 | 18 | 两个 Octet 大端 Length 后跟 Value | Length + 有界 Value |
| TLV-E-6 | 108 | IEI、两个 Octet 大端 Length、Value | Tagged + Length + 有界 Value |

以上数量之和为 669。来源见 [nas-framing.md](nas-framing.zh-CN.md)。T 是协议定义的格式，但没有出现在这份特定消息内容清单中。不能据此推断 T 不受支持。

这份清单说明，“ASN.1-inspired”只能描述抽象类型词汇。NAS 的 T/V/TV/LV/TLV/LV-E/TLV-E 不是 BER 的 Identifier/Length/Contents。即使都存在 Tag 和 Length，其标识符域、长度语义、边界和字段位置也必须独立定义。

### 4.1.3 NAS 源语义到通用模型的第一轮映射

| NAS 源特征 | 抽象类型/语义关系 | Wire Plan 职责 | 本轮状态 |
|---|---|---|---|
| 消息和 IE Value 结构 | 类似 Sequence 的有序记录 | 保留声明顺序元数据和精确父区域 | 候选映射；仍需逐个核实具体结构 |
| 带 Discriminator 元数据的 Protobuf oneof | 类似 Choice 的选中分支 | 从 Wire、兄弟字段、祖先字段或嵌入 IEI 读取选择器；约束分支边界 | 候选映射；NAS Options 已类型化声明选择器来源 |
| Optional IE | Optional 字段 | 缺失时消费 0 字节；通过 IE Dispatch 判定存在，不能根据剩余字节猜测 | Framing 合同已有；通用组合审查待完成 |
| Conditional IE | Optional + PresenceCondition | 仅在声明的事实可用时求值；SEMANTIC_ONLY 保留为高层元数据 | 部分完成；外部上下文规则不由基础 Codec 执行 |
| 重复 IE/列表 | 类似 SequenceOf 的重复结构，但不必然等同 ASN.1 SEQUENCE OF | 按 Count、Marker 或父区域结束终止；检查进度并保留顺序 | 候选映射；各终止模式需要独立合同 |
| V / TV / 共享半字节 | BitString / 定宽标量 | 绝对位坐标、MSB 约定、共享 Octet 所有权 | 已有 Framing 示例；完整 Placement 组合审查待完成 |
| TLV / TLV-E / LV / LV-E | 长度限定字段 | 前缀宽度、大端解释、测量内容和父边界包含关系 | 已有 Framing 示例；通用 Length/BoundedRegion 合同仍为提案 |
| Alternate IEI | 选择器别名 / Dispatch 规范化 | Decode 接受声明的备用标识；Encode 输出规定的主标识 | Registry 中有 8 条规则；需明确按消息限定的别名行为 |
| Placement 分段/Trailer | 布局元数据，不是 ASN.1 类型构造器 | Anchor 解析、分段顺序、所有权、空洞、重叠和精确结束位置 | 10 条规则；通用空洞/重叠策略尚待闭合 |
| Delegated Payload | OpaqueBytes 或有界 Delegate | 精确交接区域、保留策略、委托方是否必须消费全部字节 | 114 条委托规则；不能声称内部语义已验证 |
| 未知 Optional IE | 未知扩展/不透明字段，前提是协议合同允许 | 按需保留字节、顺序、身份/选择器，否则明确拒绝 | 必须逐消息/Profile 追踪；不能仅靠通用 Unknown 字段推断 |
| 安全保护 NAS Envelope | Envelope + 有界不透明负载 | 区分外层 Header/Sequence Number/安全字段与负载边界 | 已有源元数据；受保护负载解释属于独立层 |

“Choice-like”描述的是抽象值层面的关系，不代表 NAS 使用 ASN.1 CHOICE Tagging。NAS Discriminator 可能来自线上 Octet、兄弟字段、祖先字段或嵌入式 IEI。这些是同一类广义分支选择语义对应的不同 Wire Plan。

### 4.1.3.1 将 NAS 清单映射到双平面模型

上一张表识别了宽泛的源结构类别。本节进一步明确两个平面的职责。这是类别级映射工作清单，并不表示已经完成 833 条规则或 669 条记录的逐项台账。

| NAS 源证据 | 候选 TypeExpr | Component / Constraint | WirePlan | 证据状态与注意事项 |
|---|---|---|---|---|
| 用作数值/码点的 Protobuf 标量字段 | Integer 或 Enumerated | 稳定 FieldId；Carrier 和方向值域；枚举码点映射 | PrimitiveEncoding，明确宽度、符号、字节/位序和位置绑定 | 不能仅凭 Protobuf 存储类型选择 Integer/Enumerated，也不能推断线上宽度 |
| 表示位向量/标志的 Protobuf 字段 | 只有当位身份/位长属于抽象语义时才使用 BitString；否则可能是 Integer/Enumerated | FieldId；适用时以 bit 为单位的 SIZE；Reserved 位策略独立 | PrimitiveEncoding 加显式位坐标/所有权绑定 | 需要规范条款核对；线上宽度本身不能证明应使用 BitString |
| Protobuf bytes 字段 | OctetString | FieldId；以 octet 为单位的 SIZE；保留/解释策略 | 根据语义选择 Primitive octet 操作、Region、OpaqueBytes 或 Delegate | bytes 存储形式本身不能证明 Opaque 或 Delegate |
| Protobuf message 字段 | 根据声明的抽象结构选择 Sequence、Choice、SequenceOf 或 TypeRef | 子 Component、身份、约束和词法 Scope | SequenceLayout / ChoiceLayout / SequenceOfLayout / 有界子 Region | 不能假设每个 message 都是 Sequence；必须检查 oneof、repeated 和可复用定义 |
| Protobuf repeated 字段 | 协议值为有序集合时使用 SequenceOf | Repeated Component 身份；独立 Encode/Decode 基数；重复项/顺序合同 | SequenceOfLayout，明确终止、进展和资源限制 | Protobuf repeated 本身不能证明线上终止方式或协议基数 |
| Protobuf oneof + NAS Discriminator 元数据 | Choice | Alternative 身份、分支约束和 Selector 映射 | ChoiceLayout，Selector 来源为 AtCursor / AvailableFact / Positioned | Selector 可能位于 oneof 负载之外；必须保留来源特定的所有权和边界 |
| IE Presence/Category 元数据 | 现有值 TypeExpr 不变 | Component.PresenceSpec：Required / Optional / Conditional；只有源语义支持时才使用 Defaulted | 父布局决定包含/跳过；Presence 本身不消费字节 | M/O/C 是语义映射；Encode 和 Decode 规则仍独立 |
| CONDITIONAL 规则 | 现有字段 TypeExpr 不变 | 类型化 Condition、方向、事实身份/Scope 和源分类 | 只有事实能决定定界时才影响条件子节点包含；否则保留为基础 WirePlan 之外的语义元数据 | SEMANTIC_ONLY 外部适用性不是线缆谓词 |
| IE 格式 / IEI / Alternate IEI | 不产生新的抽象类型 | IE 身份、Selector 值域、别名关系和 Profile Scope | Identifier 提取、长度定界，以及按情况使用 ProfilePlan.DispatchTable / ChoiceLayout | NAS T/V/TV/LV/TLV 格式不是 BER TLV |
| LENGTH_WIDTH / LENGTH_DERIVATION / COUNT | 子 TypeExpr 不变 | 类型化 Determinant 引用、单位、值域；只有有依据时才推导基数 | Region 边界 / SequenceOfLayout 终止 | Length、Count 与 SIZE/Cardinality 不同，不得隐式转换 |
| PLACEMENT / 共享 Octet / Trailer | 现有 Component 类型 | Segment 到 FieldId 的绑定、活动路径条件、共享位所有权 | 带 Anchor、坐标系、Region 和 Mask 的 Placement | 需要逐条审查 Anchor、重叠和空洞 |
| DELEGATED_STRUCTURE | 已知时使用声明的委托 TypeExpr；未知时使用有界 OctetString 值 | 接口身份、支持方向、保留策略和来源 | 内部不调用其他 Codec 时使用 OpaqueBytes；实际调用其他 Codec 时使用 Delegate | DELEGATED 就绪状态不代表内部负载语义已验证 |
| Unknown Optional IE | 由 Profile 定义的未知值表示；可能保留为 OctetString | 未知标识身份、顺序、重复和保留策略 | 在外层 IE 定界下捕获有界未知 IE | 必须按 Profile 证明接受/保留行为；不能从 ASN.1 Extension 术语推断 |

#### 字段级台账的分类规则

1. 首先根据协议规范定义确定抽象值。Protobuf 类型只能作为存储/Descriptor 线索。
2. 将 Component 身份、Presence、约束和来源追踪独立于 TypeExpr 记录。
3. 单独记录所有 Wire 事实：Selector/Identifier、宽度、单位、字节/位序、边界起点、包含规则、Placement 和尾部策略。
4. 区分数值码点和位向量。宽度较小不代表数值字段就是 BitString。
5. 区分有界 OctetString 和 OpaqueBytes。Opaque 是关于解释和保留的策略。
6. 区分重复值顺序/基数与线缆终止方式。列表可以由父 Length 定界，而没有 Count 字段。
7. 区分消息 Dispatch 与消息内部 Choice。只有完整观察和错误行为等价时才允许规范化。
8. 源正确性使用 Verified / Defective / Unresolved，处理方式使用 Direct / Normalize / Delegate / Generic gap / Unsupported。两个维度保持独立。

下一份字段级台账必须为每一行保留源路径和规范条款。缺少条款或准确源路径的项目保持 Unresolved；不能仅因 Descriptor 能解析就升级为 Verified。

### 4.1.4 NAS 源合同已经提供的能力

固定版本的 `nascodec.v1` Options 合同明确声明了：
- 七种 IE 格式：V、T、TV、LV、TLV、LV-E、TLV-E；
- IE Category，以及独立的 Presence 值（Mandatory、Optional、Conditional）；
- Wire Role（Header、Spare Half-Octet、Mandatory IE、Optional IE）；
- Repetition 分类；
- Length Indicator 宽度，包括 NONE、一个 Octet 和两个 Octet；
- Discriminator 类型和来源（Wire Type Octet、Sibling Field、Ancestor Field、Embedded IEI）；
- 九种 Rule Kind 和五种 Rule Readiness；
- 结构化 Layout Step、Placement Segment、Condition Expression、Count/Length Derivation、Consistency Rule 和 Delegated Boundary。

这说明源模型覆盖面较强。但它不能证明所有选项组合在语义上有效，不能证明所有规则都可执行，也不能证明通用引擎已经实现这些能力。

### 4.1.5 暴露出的通用能力缺口与设计决策

第一轮审计暴露出以下问题。它们不是自动新增构造器的授权。

| ID | 问题/潜在缺口 | 必须作出的设计决定 |
|---|---|---|
| NAS-GAP-01 | 共享 Octet 和半字节字段 | 定义位所有权、共享 Cursor 消费、读改写和重叠规则，不能只依赖字节级 Sequence |
| NAS-GAP-02 | 多种 Selector 来源 | 定义一个按来源和作用域参数化的通用 Choice/Dispatch 合同，或论证需要独立 Plan 节点；不能增加 NAS 专用 Runtime 分支 |
| NAS-GAP-03 | 依赖不可用/外部事实的 Condition | 分离结构存在性和过程适用性；定义 KnownAbsent、NotYetAvailable、ExternalInputMissing 行为 |
| NAS-GAP-04 | 多种 Length 格式和起点 | 定义测量区域、前缀包含规则、起点、单位、宽度选择、溢出检查和父边界包含关系 |
| NAS-GAP-05 | Count/Marker/End 重复 | 定义终止模式、进度、空元素策略、计数一致性和尾部处理 |
| NAS-GAP-06 | Placement 和 Trailer | 定义坐标系、Anchor、Segment 所有权、空洞、互斥重叠和父区域精确消费 |
| NAS-GAP-07 | 未知/备用 IE 处理 | 定义各 Profile 的接收范围、保留策略、顺序和 Encode 选择器策略 |
| NAS-GAP-08 | Delegated Payload | 定义精确交接边界、保留策略、委托合同和全量消费/剩余数据策略 |
| NAS-GAP-09 | Consistency Rule | 决定哪些关系属于 Load 静态检查、Encode/Decode 结构检查或高层协议校验 |
| NAS-GAP-10 | Incomplete Rule | 对受影响消息/字段 Fail Closed；不能猜测布局，也不能声称完整 Profile 支持 |

### 4.1.6 审计边界与下一工作单元

本轮是源清单和语义类别审计。**尚未**逐条将 833 条规则关联到具体消息/字段路径，也没有对 669 条记录逐一重新推导规范条款。以下工作仍未完成：

1. 将三条 INCOMPLETE 规则解析到准确的受影响消息/字段路径，并确定阻断范围。
2. 枚举全部 258 条 SEMANTIC_ONLY Condition，按外部事实命名空间和协议过程分类。
3. 将全部 114 条 DELEGATED 规则与精确字节边界及委托责任方关联。
4. 将 205 条 ELEMENT_LAYOUT 规则映射到九种 Layout Step，并分类终止模式。
5. 审计全部 10 条 PLACEMENT 规则的 Anchor、Segment、共享 Octet 所有权、空洞和重叠。
6. 将 669 条 Framing 记录关联到稳定 Descriptor 字段路径和具体规范条款。
7. 为每种映射构造分别定义 Encode/Decode 合同及正向、反向、边界见证。

**NAS 优先门槛：** 在 NAS 映射/缺口审计完成并经过独立评审之前，不启动 PFCP 或 GTP 的详细映射，也不启动 Rust 生产实现。下一工作单元是第 1 项：解析三条 INCOMPLETE 规则，确定它们对 NAS 消息覆盖范围的实际影响。


### 4.1.7 三条 INCOMPLETE 规则的准确影响

已将三条规则从 Registry 追踪到固定版本的消息/IE 源定义。它们的影响不是“整个三个协议消息都不支持”，而是分别阻断特定结构分支或值路径。

| 规则 ID | 具体源路径 | 边界/结构为何不完整 | 严格行为 | 如何补齐 |
|---|---|---|---|---|
| `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` | `Non3gppDelayBudget.delay_budgets[]` → `Non3gppDelayBudgetEntry.packet_filter_present` → 条件字段 `packet_filters` | 每个 Entry 包含 2 个 Octet 的 Delay Value 和 1 个 Flag Octet。可选 QFI 列表有明确 Count。但可选 Packet Filter List 没有 Count，也没有每个 Entry 独立的 Length。其引用的 PacketFilterList 布局依赖 QoS Rule 的 Operation/Count，而该 IE 不携带这些信息。因此，多个 Delay Budget Entry 连续出现时，无法确定这个分支的边界。 | PFPI 选择 Packet Filter List 分支时 Fail Closed。不能猜测 Count，也不能把剩余全部字节当成当前 Entry 的内容。该规则不自动否定其他字段/分支。 | 需要规范澄清，或经过验证的判别/边界来源，使每个 Entry 的 Packet Filter List 结束位置可推导。通用 Repeat/Choice 构造器不能凭空产生线上缺失的信息。 |
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | `PacketFilterComponent.component.unknown` → `UnknownPacketFilterComponent.value` | Component Type Octet 已知，但未知类型的 Value 宽度由该类型自身定义。Schema 不知道该类型的长度规则，因此无法定位下一个 Component。外层 Packet Filter 区域可以限定整体内容，但如果后面还有 Component，仅有外层边界仍不足以确定内部组件边界。 | 只有在独立已知的边界使 Value 唯一确定时，才可保留 Type Octet 和不解释的字节（例如已证明是最后一个剩余区域）。否则必须停止解析该 Packet Filter Contents 区域，或拒绝受影响的 Unknown 分支。不能从猜测的偏移继续解析。 | 补充规范规定的未知 Component Type 到宽度规则，或证明存在能够唯一确定边界的外层语法。当前 Descriptor 明确记录外部类型责任方未知；通用 Decoder 无法自行推断。 |
| `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` | `SorGeographicalAreaDescriptions.descriptions[]` → `SorGeographicalAreaDescription.type_of_shape` + `shape_description` | 外层列表有一个 Octet 的显式 Count。每个 Entry 有一个 Octet 的 Shape Type，但后续 Description 的宽度由 TS 23.032 Table 2a / §7.3 定义。NAS 源定义没有固定 TS 23.032 版本，也没有携带完整的 Type-to-Width 映射；至少一种 Shape 是变长的。因此只能确定起点，无法确定每个 Entry 的结束位置。 | 在每种 Shape Type 的宽度/终止规则明确之前，对受影响的地理区域描述序列 Fail Closed。外层 Count 不能单独确定每个 Entry 的字节边界。 | 固定适用的 TS 23.032 版本，并将 Type-to-Width 和变长 Shape 规则转录、验证为明确的类型化映射或 Delegate 合同。启用路径前，必须确认每种 Shape 的精确消费边界。 |

#### 影响范围结论

- 这是**三个局部能力/源边界阻断项**，不代表整个 5GMM 或 5GSM 消息集都不受支持。
- 第一项阻断 Non-3GPP Delay Budget Entry 中 PFPI 置位的分支；其按 QFI Count 的分支有独立的显式计数。
- 第二项阻断未知 Packet Filter Component 后的安全继续解析，除非其 Value 边界可以独立确定。
- 第三项阻断无法根据固定源合同推导 Shape Description 宽度的 Entry 解析。
- 当前三项均要求 Fail Closed。在源事实解决之前，必须继续保留在 NAS 支持矩阵中。
- 默认补救措施不是增加通用构造器。这些案例主要暴露协议边界事实缺失或未解决。引擎不能自行编造这些事实。

下一步审计需要继续识别这些字段所在的准确外层 IE/消息路径，并判断每条规则究竟阻断整个外层 IE、仅阻断受影响分支，还是只阻断未知元素之后的继续解析。必须结合父级 Layout 和规范条款确定范围，不能提前宣称支持。


### 4.1.8 ELEMENT_LAYOUT 规则和 Step Kind 盘点

对全部 205 个 ELEMENT_LAYOUT 规则块进行结构化统计，计算嵌套 Step 出现次数和 Repeat 终止声明。这是源清单统计，不是 Runtime 执行结果。

| Layout Step Kind | Options 合同中已声明 | 205 条规则中的出现次数 | 审计说明 |
|---|---:|---:|---|
| FIELD | 是 | 447 | 最常见的字段/值输出步骤 |
| REPEATED_ELEMENT | 是 | 80 | 每个出现项都声明了终止模式 |
| END | 是 | 205 | 当前 Registry 中每条 Layout Rule 都有一个结束步骤 |
| LENGTH_FIELD | 是 | 79 | 需要与 82 条 LENGTH_DERIVATION 规则关联；两者是不同清单 |
| ONE_OF_VARIANT | 是 | 29 | 类似 Choice 的分支输出；还需单独追踪 Discriminator 来源 |
| CONDITIONAL_BLOCK | 是 | 64 | Presence/Condition 组合 |
| DISCRIMINATOR_OCTET | 是 | 1 | 显式线上 Discriminator Step 很少；多数选择器通过字段元数据/oneof 声明 |
| FIXED_OCTETS | 是 | 0 | 已声明但当前 Registry v8 Layout 未使用；固定/保留位区域在其他位置表达 |
| DELEGATED_PAYLOAD | 是 | 0 | 已声明但当前 Registry v8 Layout 未使用；当前委托通过字段/规则元数据表达 |

80 个 REPEATED_ELEMENT Step 按终止声明恰好分为：

| 终止模式 | 出现次数 | 语义要求 |
|---|---:|---|
| ELEMENT_COUNT | 26 | 必须解析 Count，并检查其与父有界区域的一致性 |
| CONTAINER_END | 53 | 当前父区域结束位置是终止边界；元素计划必须保证进度 |
| NEXT_MARKER | 1 | Marker 是语法边界；必须明确 Lookahead 宽度、Marker 所有权和冲突行为 |

唯一的 NEXT_MARKER 出现在 `R-EPCO-CONTAINER-LAYOUT`。它使用两个 Octet 的 Container Identifier 分隔 Protocol Options 列表和 Additional Parameters 列表。这不是 BER 的 EOC Marker，而是由 NAS 规则定义取值的协议专属语义判别符。

由此产生两个重要的对账要求：

1. 79 个 LENGTH_FIELD Step 和 82 条 LENGTH_DERIVATION 规则不应被要求数量相等。一个 Derivation 可能被多个 Layout 引用；部分 Derivation 也可能通过 ElementLayout 之外的字段元数据引用。必须按稳定 Rule ID 关联，不能比较总数。
2. FIXED_OCTETS 和 DELEGATED_PAYLOAD 出现次数为 0，并不能证明固定区域或委托数据不存在。源合同还定义了 fixed_bit_regions、value-source/delegation 元数据和 DELEGATED_STRUCTURE 规则。删除 Step Kind 或认定其冗余之前，必须先追踪这些声明的所有权和执行路径。

下一轮详细审计应逐条为 205 条 Layout Rule 分类：根 Element Message、有序嵌套 Step 树、引用的 Condition/Count/Length/Delegation 规则、Selector 来源、终止模式、精确父边界，以及独立的 Encode/Decode 行为。以上聚合计数只能用于导航，不能代替逐条映射。


### 4.1.9 ElementLayout 递归清单与引用闭包

本轮统计了完整递归树，而不只是最外层 Step。205 条规则共包含 **905 个 Step 出现项**。最大嵌套深度为两层。82 个嵌套 Step 全部位于 CONDITIONAL_BLOCK 内。

| Step 类型 | 总数 | 外层 | 块内嵌套 | 通用 Lowering 候选 |
|---|---:|---:|---:|---|
| FIELD | 447 | 378 | 69 | Primitive、Nested 或字段绑定的有界值；必须先检查字段元数据 |
| REPEATED_ELEMENT | 80 | 74 | 6 | Repeat + 元素子计划；按 Count、Container End 或 Marker 终止 |
| END | 205 | 205 | 0 | 对已经确定的元素边界执行结束断言 |
| LENGTH_FIELD | 79 | 74 | 5 | Length Primitive + BoundedRegion；Derivation 和 Width 是独立输入 |
| ONE_OF_VARIANT | 29 | 27 | 2 | 通过 Protobuf oneof 和 NAS Discriminator 元数据选择 Choice 分支 |
| CONDITIONAL_BLOCK | 64 | 64 | 0 | Presence 包裹有序子 Sequence |
| DISCRIMINATOR_OCTET | 1 | 1 | 0 | 在声明的线上位置读写 Choice Selector |
| FIXED_OCTETS | 0 | 0 | 0 | 已声明，但 Registry v8 的 ElementLayout Step 未使用 |
| DELEGATED_PAYLOAD | 0 | 0 | 0 | 已声明，但当前通过字段/规则元数据表达委托边界 |

82 个嵌套 Step 包含 69 个 FIELD、6 个 REPEATED_ELEMENT、5 个 LENGTH_FIELD 和 2 个 ONE_OF_VARIANT。它们不是第三种独立语法，而是 Conditional Block 内部的子操作。因此，不能把 CONDITIONAL_BLOCK 仅仅 Lowering 成一个布尔 Guard。它必须表示为 Presence(condition, Sequence(children))，并保留子 Sequence 的 Cursor 和 Region 合同。

#### Layout 图与源引用

| 检查项 | 结果 |
|---|---:|
| 唯一 ElementLayout 规则 | 205 |
| 唯一 `element_message` | 205 |
| 七个 NAS 消息/IE 源文件中的直接引用 | 245 次 / 191 条唯一规则 |
| Registry 内部的嵌套 `element_layout_rule_id` 引用 | 145 次 / 105 条唯一规则 |
| 直接引用和嵌套引用合并覆盖 | 205 / 205 |
| 仅由父 Layout 引用的规则 | 14 |
| 直接由消息/字段引用、但不作为嵌套子项的规则 | 100 |
| 没有引用入口的 Layout 规则 | 0 |
| 无法解析的嵌套 Layout 引用 | 0 |
| ElementLayout 引用图中的循环 | 0 |

14 条仅被父 Layout 引用的规则是合法的子布局，不能误判为孤立定义。100 条仅被直接引用的规则是入口布局，没有被其他 ElementLayout 作为子项引用。其余 91 条同时承担两种角色。全部 205 条都有可追踪的入口或父级引用。


此外，还对 905 个 Step 中的非 Layout 规则引用进行了类型化核对：

| 引用类型 | 次数 | 解析结果 |
|---|---:|---|
| `element_layout_rule_id` | 145 | 全部指向现有 ELEMENT_LAYOUT 规则 |
| `length_derivation_rule_id` | 84 | 全部指向现有 LENGTH_DERIVATION 规则 |
| `count_rule_id` | 31 | 全部指向现有 COUNT 规则 |
| `condition_rule_id` | 64 | 全部指向现有 CONDITIONAL 规则 |

另外，48 个引用嵌套布局的 FIELD Step，其字段名全部存在于对应的 `element_message` 中。27 个 `length_from_field` 引用（24 个位于 FIELD，3 个位于 CONDITIONAL_BLOCK）也全部解析到同一消息中的兄弟字段。在本轮检查的这些引用边中，没有发现无法解析的类型化引用。

这证明当前本地 Registry 的引用关系已经闭合，但不能证明规范正确性，也不能证明 Runtime 已支持。

### 4.1.10 具体 Lowering 合同与两个尚未解决的源合同问题

Step 统计暴露出若干通用 Lowering 必须保留的组合语义。

1. **FIELD 不等于 Primitive。** 447 个 FIELD 中，48 个带有 `element_layout_rule_id`，24 个带有 `length_from_field`。Lowering 必须检查字段值类型、嵌套布局、长度来源和 Region。把所有 FIELD 统一转换为 Primitive，会丢失嵌套封装和兄弟字段派生长度。

2. **Repeat 的源结构完整。** 80 个 REPEATED_ELEMENT 全部有元素布局引用和明确终止方式。26 个 ELEMENT_COUNT 全部带有 Count Rule 引用。其余 53 个使用 CONTAINER_END。唯一的 NEXT_MARKER 位于 `R-EPCO-CONTAINER-LAYOUT`，使用两个 Octet 的 Marker，并声明八个 Marker 值。该 Marker 不由当前重复列表消费。Load 必须解析 Marker 集合，并证明重复子项具有正向进度和明确边界。

3. **Conditional Layout Block 的结构条件可执行。** 64 个 CONDITIONAL_BLOCK 全部具有 Condition Rule 引用，且全部解析到 EXECUTABLE 规则。没有一个引用 SEMANTIC_ONLY。这与 Registry 中 258 条 SEMANTIC_ONLY 字段适用性条件不同。基础结构 Codec 不能因此扩大到执行外部过程状态条件。

4. **Choice 选择信息分散在源元数据中。** 29 个 ONE_OF_VARIANT Step 指定被选中的 oneof 字段。分支的 Discriminator Value、Kind 和 Source 位于 oneof 成员的字段元数据中。两个 Step 设置了 `shares_discriminator_octet`。Lowering 必须关联 oneof 声明、分支元数据和 Selector 来源；Step 本身不是完整的 Choice 规格。

5. **Length Width 不总是 Step 自身的属性。** 79 个 LENGTH_FIELD 全部引用 Length Derivation Rule。其中 53 个还显式声明 Step Width（38 个单 Octet，15 个双 Octet）。其余 26 个从 Length 字段元数据和/或关联的 LENGTH_WIDTH Rule 获取宽度：24 个具有字段 `bit_width` 声明，另有两个使用 Discriminator/Direction 决定宽度。这种分布本身不是缺陷，但 Lowering 必须明确这些来源的优先级。

#### 尚未解决的宽度优先级：AdditionalParameter.length

本地源定义存在一个具体的未决声明：

- Layout：`R-EPCO-ADDITIONAL-PARAMETER-LAYOUT`
- 字段：`AdditionalParameter.length`
- 字段元数据：`bit_width: 8` 和 `length_width_rule_id: R-EPCO-CONTAINER-LENGTH-WIDTH`
- Width Rule：根据 `container_identifier` 和消息方向选择一个或两个 Octet；MS-to-network 方向下，0041H、0051H、0056H 选择两个 Octet。

Options 合同将 `bit_width` 定义为字段的线上宽度，同时单独说明引用的 Length Width Rule 控制该字段。但合同没有明确规定这两个声明之间的优先级。Layout Step 本身也没有提供宽度。因此，在源合同明确以下哪种解释之前，必须保持 **UNRESOLVED**：Width Rule 覆盖字段 `bit_width`、字段 `bit_width` 本身有误，或两个字段具有不同的预期含义。不能静默选择 8 位，也不能静默覆盖它。

#### 必须验证的动态宽度组合：ServiceLevelAaParameter.length

`R-SERVICE-LEVEL-AA-PARAMETER-LAYOUT` 是另一个具体组合案例。嵌入式 Parameter Type 决定 Length Width 为 NONE、一个 Octet 或两个 Octet。对于类型 0AH，不存在 Length 字段，选中的 Value 与 Parameter Type Octet 共享；其他列出的类型携带一个或两个 Octet 的 Length。源定义将 oneof Value 标记为 `shares_discriminator_octet: true`。

通用 Plan 必须将其表达为一个由 Selector 决定的组合，不能无条件写入或读取 Length Prefix。NONE 分支还必须保持共享 Octet 的精确位所有权和 Cursor 消费语义。

#### END 不会创建边界

每条 Layout 都有一个 END Step，但 END 不携带宽度或边界来源。源注释说明它标记元素结束。Normalized Plan 应将 END 作为对已由外层消息、Length、Count、定宽字段、Marker 或父 Region 确定的边界执行的终止断言。END 本身不能消费父区域剩余字节，也不能凭空创建元素长度。如果外层源合同无法确定唯一结束位置，Load 必须将受影响的 Plan 作为不完整或有歧义拒绝。

#### 当前判定

- 固定版本源中的 905 个 Step 和全部 205 条 Layout 引用已经实现结构闭包。
- 大多数 Step 家族在现有 C1–C11 Grammar 中有直接候选，但这不代表所有组合语义已经完整规定。
- `AdditionalParameter.length` 的宽度优先级，以及 END 到父边界的 Lowering 规则，仍是开放的设计/源合同决策。
- ServiceLevel AA 的 NONE/单/双 Octet 案例必须作为 Choice、LengthWidth、BoundedRegion 和共享 Octet 所有权的组合见证。
- 仅凭本轮统计，不授权增加新构造器。先解决源合同和组合规则。


#### EPCO Length Width 的规范交叉核对

方向相关的宽度规则不是从本地 Schema 推测出来的。本轮将固定 Registry 中的 `R-EPCO-CONTAINER-LENGTH-WIDTH` 与 ETSI 正式发布的 3GPP TS 24.008 V19.5.0 进行了核对：

- §10.5.6.3 Figure 10.5.136 NOTE 规定，Network-to-MS 方向下使用双 Octet 长度的 Container Identifier 为 `0023H`、`0024H`、`0030H`、`0031H`、`0032H`、`0041H`、`0051H` 和 `0056H`。
- MS-to-network 方向下，使用双 Octet 长度的 Identifier 为 `0041H`、`0051H` 和 `0056H`。
- NOTE 2 规定，包含上述双 Octet 长度 Container 时，应使用 §10.5.6.3A 的 Extended Protocol Configuration Options。

本地 `R-EPCO-CONTAINER-LENGTH-WIDTH` 规则与这些 Identifier 集合及方向完全一致。因此，动态宽度规则有固定规范依据。剩余问题仅在于源 Schema 中 `AdditionalParameter.length` 的 `bit_width: 8` 标注如何与关联的动态宽度规则共同解释。映射必须保留动态的 8/16 位线上宽度，不能把协议规则降格为固定单 Octet 长度。

规范来源：[ETSI TS 124 008 V19.5.0，§10.5.6.3，Figure 10.5.136（PDF 第 658 页）](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=658)，以及 [NOTE 2 / Extended PCO（PDF 第 675 页）](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=675)。

### 4.1.11 Placement 规则与 Segment 审计

已将全部十条 PLACEMENT 规则追踪到字段元数据和父消息。

| 属性 | 结果 |
|---|---:|
| Placement 规则 | 10 / 10 EXECUTABLE |
| Placement 类型 | 10 条 TRAILER_AFTER_BLOCK；0 条 ABSOLUTE_OFFSET |
| 有序 Segment | 24 |
| Segment 字段引用 | 25 |
| 不同父消息 | 10 |
| 在父消息中可解析的 Anchor | 10 / 10 |
| 普通字段 Anchor | 8 |
| Protobuf oneof Group Anchor | 2 |
| Segment 编号从 1 开始连续 | 10 / 10 条规则 |
| 重复字段引用 | 0 |
| 标记为 `variable_position=true` 的字段 | 25 / 25 |
| `shares_octet_with_previous=true` 的 Segment | 0 |

十个父消息分别为：`QosRule`、`CipheringDataSet`、`LadnInformationEntry`、`NssrgValuesForSnssai`、`ExtendedCagInformationListEntry`、`NsagEntry`、`ExtendedLadnEntry`、`OnDemandNssaiInformation`、`PduAddress` 和 `ProtocolDescriptionEntry`。

#### 三个合法的共享 Octet Segment 案例

源定义没有声明 Segment 与前一个 Segment 共享 Octet。但存在三个 Segment，其中多个逻辑字段占用同一个 Octet 的互不重叠位区间：

| Placement 规则 / Segment | 字段 | 位区间 |
|---|---|---|
| `R-QOSRULE-TRAILER-OCTETS` / Segment 2 | `segregation`、`qos_flow_identifier` | bit 7；bits 6..1 |
| `R-5GMM-CIPHERING-DATA-SET-TRAILER` / Segment 1 | E-UTRA Spare Bits、E-UTRA Length | bits 8..5；bits 4..1 |
| `R-5GMM-CIPHERING-DATA-SET-TRAILER` / Segment 3 | NR Spare Bits、NR Length | bits 8..5；bits 4..1 |

这些是 Segment 内部共享 Octet 的情况。源定义通过一个 Segment 中的多个字段及其位坐标表达。它们不是由 `shares_octet_with_previous` 表达的；后者描述相邻 Segment 之间的关系。通用 Placement/Primitive 所有权规则必须分配互不重叠的位所有权，并拒绝活动字段之间的位重叠写入。

#### Anchor 与 ElementLayout 组合

- 八个 Anchor 是普通字段。两个 Anchor 是 oneof Group：`QosRule.packet_filter_list` 和 `PduAddress.pdu_address_information`。
- 八个具有 ElementLayout 的简单案例中，Anchor 和 Trailer 字段都按预期顺序出现在 ElementLayout 中。
- `QosRule` 有 ElementLayout，但 `packet_filter_list` oneof 被表示为两个连续的 FIELD Step：`packet_filter_identifiers` 和 `packet_filters`。Placement Anchor 指向 oneof Group，而不是其中某个成员。Lowering 必须将两个分支识别为一个 Choice Node，并将 Trailer 放在该 Choice 之后。
- `PduAddress` 在当前 Registry 中没有专门的 ElementLayout 规则。源消息通过 `encoding_order` 1–4 排列 `pdu_session_type_value`、`si6lla`、`pdu_address_information` oneof 和可选的 SMF Link-Local Address。Placement 规则锚定在 oneof 之后。这是另一条 Lowering 路径：通用 Compiler 必须根据 Descriptor 和字段元数据生成有序 Sequence 与 Choice，再将 Placement 关联到 Choice 边界。不能增加 NAS 专属分支。

其余八个具有 ElementLayout 的消息中，Anchor 和有序 Segment 字段均与 ElementLayout 字段顺序一致。全部 25 个 Segment 字段都存在于父消息中，并带有匹配的 Placement Rule ID。

#### NAS 暴露出的 Placement Lowering 合同

源 Placement Rule 提供 Placement 类型、`after_block` 名称、Segment 顺序、字段成员关系和 Segment 间共享 Octet 标记。字段元数据提供 variable-position 状态、适用时的位坐标、Value 宽度/长度/委托信息、Presence 和 Encoding Order。

因此，确定性 Lowering 必须：

1. 将 `after_block` 解析为 Field Node 或完整 Choice Node，不能只保留原始字段名字符串。
2. 将每个 Segment 的字段解析到同一个父消息，并保留声明顺序。
3. 根据 Anchor 结束位置和前序 Segment 的长度推导当前 Segment 起点。变长字段必须通过自身 Length、嵌套 Plan 或有界父区域提供唯一结束位置。
4. 当源合同如此规定时，将 `bit_octet` / `bit_msb` 解释为相对 Segment 起点的坐标。建立位所有权映射，并拒绝活动所有权重叠。
5. 区分 Segment 内部共享 Octet 的字段，以及 Segment 之间的 `shares_octet_with_previous`。
6. 在 Load 阶段或相关事实最早可知的阶段，拒绝无法解析的 Anchor、缺失字段引用、边界不确定、不允许的空洞以及 Segment 所有权重叠。

当前 NAS 清单没有覆盖 ABSOLUTE_OFFSET 或 Segment 间共享 Octet。它们的通用合同仍需独立见证，不能声称已经由 NAS 测试。

#### 当前 Placement 判定

十条 NAS Placement 规则在源 Registry 和引用层面完整。它们不构成新增构造器的理由，但暴露出两个必须验证的 Lowering 见证：其一，Placement 锚定在由 oneof 成员 FIELD Step 表示的 Choice 之后（`QosRule`）；其二，Placement 锚定在没有专门 ElementLayout 的消息中的 Choice 之后（`PduAddress`）。共享 Octet 所有权必须使用上面的三个互不重叠位区间案例核对。Placement 在空洞、重叠、非活动分支、Cursor 和资源合同经过独立评审前，仍保持 PROPOSED。


### 4.1.12 Protobuf oneof 到 Choice 的表示清单

七个 NAS 消息/IE 源文件中共有 **35 个 oneof Group，包含 154 个成员字段**。它们并非全部使用相同的 ElementLayout 表示方式。

| 源表示方式 | Group 数量 | 成员字段数 | 映射要求 |
|---|---:|---:|---|
| 显式 `ONE_OF_VARIANT` Step，且 `field` 指向 oneof Group | 29 | 130 | 根据 Step 和 Selector 合同将整个 Group Lowering 为一个 Choice |
| 成员分支分别列为 FIELD Step | 2 | 8 | Lowering 前必须根据 Protobuf oneof 声明将 FIELD Step 分组，不能视为互相独立的 Optional 字段 |
| oneof 所在消息没有 ElementLayout 规则 | 4 | 16 | 根据 Descriptor oneof 和类型化字段元数据构造 Choice，并从源元数据确定顺序 |

29 个 `ONE_OF_VARIANT` Step 对应 29 个不同的 oneof Group，不是 29 个独立分支。两个采用成员 FIELD Step 的案例是：

- `QosRule.packet_filter_list`：`packet_filter_identifiers` 和 `packet_filters` 以连续 FIELD Step 出现。两个分支均由兄弟字段 `rule_operation_code` 选择。Placement 规则锚定在整个 oneof Group 之后。
- `RemoteUeProtocolAndAddressInformation.address_information`：六个分支分别以 FIELD Step 出现。它们仍然必须构成一个互斥 Choice，不能视为六个独立 Optional 字段。

没有专门 ElementLayout 规则的四个 Group 是：

- `FiveGsMobileIdentity.identity`
- `SuciIdentity.suci_content`
- `ServiceLevelAaServerAddress.address`
- `PduAddress.pdu_address_information`

它们不能直接判定为不支持。这说明 ElementLayout 并不是线上结构的唯一来源。Descriptor 的 oneof 成员关系、字段 `encoding_order`、Discriminator 来源、Condition 和嵌套消息元数据，可能共同定义 Choice。PDU Address 也是 `R-PDU-ADDRESS-SMF-LINK-LOCAL-PLACEMENT` 使用的 oneof Anchor。

#### 这份清单要求的 Choice 规范化规则

1. Protobuf oneof Group 表示一个值层面的互斥选择。即使 ElementLayout 将成员列为多个 FIELD Step，也不能把它们 Lowering 为互不相关的 Optional 字段。
2. `ONE_OF_VARIANT.field` 标识 oneof Group。选中分支的线上 Discriminator 可能来自兄弟字段、祖先字段、嵌入 IEI、线上 Type Octet 或显式 Condition。这些来源不能混为一谈。
3. 如果 oneof 没有 ElementLayout，Normalizer 必须根据被接受的字段元数据建立确定的父级有序 Sequence，并递归 Lowering 各个分支。Selector 或边界缺失/歧义时必须拒绝，不能根据 Protobuf 字段编号推测。
4. 当协议合同要求必须选择一个分支时，Encode 必须要求恰好一个成员被选中。Decode 必须根据声明的线上 Selector 选择唯一分支，并按照 Profile 的 Unknown Branch 策略拒绝未知或有歧义的取值。
5. 分支 Value Layout 与 Selector 的物理所有权必须分离。Discriminator 可能是已经由父级消费的兄弟/祖先字段，Choice 分支不能再次输出它。

§4.1.13 和 §4.1.14 分别记录选择器覆盖情况与边界、语义检查。


#### 首批 Selector 追踪：六个代表性 oneof Group

目前已将以下六个 Group 追踪到足以确认 Selector 和 Choice 组合方式的程度。这只是部分追踪，不代表 35 个 Group 已全部完成。

| Group | Selector 来源 | 分支 / 条件 | 通用组合与待决事项 |
|---|---|---|---|
| `QosRule.packet_filter_list` | 兄弟字段 `rule_operation_code` | Modify-and-delete 选择 Packet Filter Identifier；Create/Add/Replace 选择完整 Packet Filter。Delete-existing 和 Modify-without-modifying 不携带列表。 | Presence(condition) 包裹双分支 Choice。无列表操作不能随意表示成一个已选中的空分支，除非 Value 合同明确如此规定。 |
| `RemoteUeProtocolAndAddressInformation.address_information` | 复合兄弟事实：`protocol_used`、`udp_port_range_for_ipv4_indicator`、`tcp_port_range_for_ipv4_indicator` | 六个分支覆盖 IPv4 无端口范围、UDP、TCP、UDP+TCP，IPv6 和 Ethernet。Unstructured 和 No-IP-info 不携带 Address Information 分支。 | Presence + Choice，Selector 是复合表达式。仅使用 `protocol_used` 无法区分四种 IPv4 分支。 |
| `FiveGsMobileIdentity.identity` | 兄弟字段 `type_of_identity` | 七种变体：5G-GUTI、IMEI/IMEISV、SUCI、5G-S-TMSI、MAC、EUI-64 和 No Identity。 | Choice 包含空的 No-Identity 分支。Value Octet 1 中与类型相关的位字段独立于后续 Identity Payload，不能合并到 Payload 中。 |
| `SuciIdentity.suci_content` | 祖先字段 `FiveGsMobileIdentity.supi_format` | IMSI Format 选择 SUCI-IMSI；NAI/GCI/GLI Format 选择 SUCI-NAI。 | Choice 需要祖先作用域解析。这是跨消息类型化字段引用和 Scope 的具体验证案例，不是普通兄弟字段 Selector。 |
| `ServiceLevelAaServerAddress.address` | 兄弟字段 `address_type` | 取值 1–4 分别选择 IPv4、IPv6、IPv4v6 和 FQDN。FQDN 分支委托 TS 23.003 定义其编码。 | Choice + Delegate。源定义说明其他 Address Type 值属于 Spare 并忽略，但没有显式 Unknown oneof 分支。这些取值下 Decoder 如何消费/保留字节，仍需规范裁决。 |
| `PduAddress.pdu_address_information` | 兄弟字段 `pdu_session_type_value` | IPv4 选择 4 个 Octet，IPv6 选择 8 个 Octet，IPv4v6 选择 12 个 Octet。 | Choice + Placement。当前源映射没有为 Reserved Selector 值定义分支；必须明确 Decode 策略，不能任意落入某个分支。 |

由此得到两个结论：

1. Choice Selector 不一定是单个标量字段。Remote UE 案例需要协议类型和指示位组成的元组；SUCI 案例需要祖先作用域字段；Service-level-AA 案例使用兄弟字段携带的 Discriminator Value。它们必须共享一个类型化 Selector 模型，同时保留不同的来源和作用域。
2. oneof 在线上可以是可选的。QoS Rule 和 Remote UE 都存在协议规定不携带任何分支的状态。通用 Grammar 必须允许 Presence 包裹 Choice，不能要求每个内存 oneof 在每条消息中都必须选择分支。




### 4.1.13 29 个显式 ONE_OF_VARIANT Group 的完整清单

本轮枚举了七个 NAS 消息/IE 源文件中的全部 Protobuf oneof，并将其与 ElementLayout Step 关联。结果为：**29 个显式 ONE_OF_VARIANT Step，覆盖 29 个 oneof Group 和 130 个成员字段**。Step 标识 oneof 字段，但自身不携带 Selector。Selector 元数据位于成员字段上；必要时还需要关联 Condition Rule。

| Message.oneof | Selector 来源 | 选择方式 |
|---|---|---|
| `SuciImsiContent.scheme_output` | 兄弟字段 `protection_scheme_id` | Condition 选择 Scheme Output |
| `PartialTrackingAreaIdentityList.content` | 兄弟字段 `type_of_list` | Condition 选择列表表示 |
| `CiotSmallDataContainer.contents` | 兄弟字段 `data_type` | Selector 与选中 Value 共用一个 Octet |
| `OperatorDefinedAccessCategoryCriteriaComponent.criteria_value` | 兄弟字段 `criteria_type` | Condition 选择 Criterion |
| `ServiceAreaListPartialList.content` | 兄弟字段 `type_of_list` | Condition 选择列表表示 |
| `SorTransparentContainer.bit4_flag` | 兄弟字段 `sor_data_type` | Condition 选择 Flag 分支 |
| `SorTransparentContainer.bit3_flag` | 兄弟字段 `sor_data_type` | Condition 选择 Flag 分支 |
| `SorTransparentContainer.bit2_flag` | 兄弟字段 `sor_data_type` | Condition 选择 Flag 分支 |
| `SorTransparentContainer.payload` | 兄弟字段 `sor_data_type` | Condition 选择 Payload 分支 |
| `SorCmciRule.criterion_value` | 兄弟字段 `criterion_type` | Condition 选择 Criterion |
| `UeParametersUpdateTransparentContainer.bit2_flag` | 兄弟字段 `upu_data_type` | Condition 选择 Flag 分支 |
| `UeParametersUpdateTransparentContainer.payload` | 兄弟字段 `upu_data_type` | Condition 选择 Payload 分支 |
| `UeParametersUpdateDataSet.data_set` | 兄弟字段 `data_set_type` | Condition 选择 Data Set |
| `PeipsAssistanceInformationTypeParameter.information_value` | 兄弟字段 `type_of_information` | Condition 选择 Information |
| `RelayKeyRequestParameters.ue_id` | 兄弟字段 `ue_id_type` | Condition 选择 UE ID |
| `N3iwfIdentifier.identifier_entry` | 兄弟字段 `n3iwf_identifier_type` | Condition 选择 Identifier |
| `Type6IeContainerEntry.value` | Embedded IEI 字段 `iei` | IEI 选择 Value；包含显式 Unknown 分支条件 |
| `LpWuspsAssistanceInformationType.value` | 兄弟字段 `type_of_information` | Condition 选择 Value |
| `AdditionalParameter.value` | 兄弟字段 `container_identifier` | Identifier 选择 Value |
| `PacketFilterComponent.component` | Wire Type Octet | 独立 DISCRIMINATOR_OCTET Step + Choice |
| `QosFlowParameter.value` | 兄弟字段 `identifier` | Identifier 选择 Value |
| `MulticastMbsSessionInformation.multicast_mbs_session_id` | 兄弟字段 `type_of_multicast_mbs_session_id` | 显式 Discriminator 值 1、2、3 |
| `ServiceLevelAaParameter.value` | 兄弟字段 `parameter_type` | Embedded IE Type；一个分支可能与 Type Octet 共用 |
| `Non3gppDevice.connection_information` | 祖先字段 `Non3gppDeviceInformation.pdu_session_type` | 祖先作用域 Selector |
| `Ipv6ConnectionInformation.ipv6_address_or_prefix` | 兄弟字段 `ipv6_prefix_present` | 按 Bit 选择 Address 或 Prefix |
| `Ipv4v6ConnectionInformation.ipv6_address_or_prefix` | 兄弟字段 `ipv6_address_or_prefix_presence` | 按 Bit 选择 Address 或 Prefix |
| `RemoteUeId.remote_ue_id` | 祖先字段 `RemoteUeContext.remote_ue_id_type` 和 `remote_ue_id_format` | 复合祖先作用域 Selector |
| `EcsAddress.ecs_address` | 兄弟字段 `type_of_ecs_address` | Condition 选择 Address |
| `N3qaiParameter.contents` | 兄弟字段 `identifier` | Identifier 选择 Parameter Contents |

#### 类型化 Selector 与 Condition 闭包

| 检查项 | 结果 |
|---|---:|
| 成员字段 | 130 |
| 声明 `discriminator_source_kind` | 130 / 130 |
| 兄弟字段来源 | 92 |
| 祖先字段来源 | 7 |
| Embedded IEI 来源 | 5 |
| Wire Type Octet 来源 | 26 |
| 兄弟字段引用在所属消息中解析成功 | 92 / 92 |
| 祖先字段引用在声明的祖先消息中解析成功 | 7 / 7 |
| Embedded IEI 字段引用解析成功 | 5 / 5 |
| 显式 Discriminator 值 | 59 |
| 同一 oneof 内重复的显式值 | 0 |
| 成员字段上的 `condition_rule_id` 引用 | 77 |
| 不同 Condition Rule | 24 |

全部 24 条被引用的 Condition Rule 均解析到 `NAS_RULE_KIND_CONDITIONAL`，且 Readiness 为 EXECUTABLE。每个被 Condition 引用的 oneof 成员都存在于该规则的 Bindings 中。已检查的 Binding 全部使用 `NAS_CONDITION_SCOPE_BOTH` 和 `NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL`。

成员元数据分为四种组合：

| 成员元数据 | 数量 | 含义 |
|---|---:|---|
| Discriminator + Condition | 11 | Selector 值与 Condition 必须同时满足 |
| 仅 Discriminator | 48 | 由类型化 Discriminator 选择分支 |
| 仅 Condition | 66 | 由结构化 Condition 表达式选择分支 |
| 两者都没有 | 5 | 隐式 Unknown/Fallback 分支 |

19 个 Group 完全没有显式 Discriminator 值。它们的分支选择完全由结构化 Condition Rule 表达。这是有效的源表示方式。不能据此从 Protobuf 字段编号或声明顺序推造 Discriminator 值。

既没有显式 Discriminator、也没有 Condition 的五个成员，分别是 `AdditionalParameter.unknown`、`PacketFilterComponent.unknown`、`QosFlowParameter.unknown`、`ServiceLevelAaParameter.unknown` 和 `N3qaiParameter.unknown_parameter`。只有在源合同明确规定 Unknown Value 处理时，才能将其解释为 Catch-all 分支。它们不是普通默认分支。

完整显式 Choice 清单中共有六个向前兼容 Unknown 成员。除上述五个外，还有 `Type6IeContainerEntry.unknown`。Type 6 的 Unknown 分支不同：其 Condition Rule 明确规定，当 Embedded IEI 不属于四种已知 IEI 时选择该分支。

#### Selector 所有权与共享 Octet

源定义暴露出四种物理 Selector 模式。Normalized Choice 必须保留 Selector 字节由哪个组件拥有。

1. **已由兄弟/祖先字段消费的 Selector。** Selector 是同一消息或外层消息中的字段。Choice 分支不能再次输出或消费它。
2. **Embedded IEI。** `Type6IeContainerEntry.iei` 在 Length 和 Value 之前消费。Choice 使用已经读取的 IEI。
3. **Wire Type Octet。** `PacketFilterComponent` 在 Choice 前有独立的 `DISCRIMINATOR_OCTET` Step。已知分支的 Discriminator 值由该 Selector Step 读写，不能由分支 Payload 再读写一次。
4. **共享 Selector Octet。** `CiotSmallDataContainer.contents` 使用同一个 Octet 的低五位；该 Octet 的高三位携带 `data_type`。`ServiceLevelAaParameter.value` 在选中的 Length Width 为 NONE 的 Type-1 IE 场景下，与 Parameter Type Octet 共用。两者都需要位级所有权和条件化的零长度前缀路径。

`shares_discriminator_octet=true` 只出现在 CIoT 和 Service-level-AA 这两个 Choice Step 上。它不代表允许任意字段重叠。必须由位区间和选中的 Length Width 分支确定准确的共享 Octet 合同。

#### Unknown 分支边界与 Fail-Closed 行为

| Unknown 分支 | 边界来源 | 判定 |
|---|---|---|
| `Type6IeContainerEntry.unknown` | 两 Octet Entry Length | 显式 NOT-IN Condition；Opaque Value 有明确边界 |
| `AdditionalParameter.unknown` | Container Length 和 `R-EPCO-CONTAINER-LENGTH-WIDTH` | Opaque Value 有边界；宽度由 Identifier/Direction 选择，其他 Identifier 使用规则默认值 |
| `QosFlowParameter.unknown` | 单 Octet Parameter Length | Opaque Contents 有明确边界 |
| `ServiceLevelAaParameter.unknown` | `R-SERVICE-LEVEL-AA-PARAMETER-LENGTH-WIDTH` | 默认宽度为一个 Octet；已知 Type 0AH 是零宽度共享 Octet 分支 |
| `N3qaiParameter.unknown_parameter` | 单 Octet Parameter Contents Length | Opaque Contents 有明确边界 |
| `PacketFilterComponent.unknown` | 未知 Component Type 不提供 Value 长度 | `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` 为 INCOMPLETE，且 `boundary_known=false`；严格 Decode 必须停止，不能猜测下一个 Component 的起点 |

外层 Packet Filter Contents Length 只能界定整个 Component 序列，不能确定其中未知 Component 的单独边界。因此，不能据此在遇到未知 Component Type 后继续解析后续 Component。这是有意的 Fail-Closed 向前兼容限制，不代表已知 Packet Filter Component 分支没有结构定义。

#### 必须明确保留的其他 Selector 缺口

- `RemoteUeId.remote_ue_id` 同时使用 `remote_ue_id_type` 和 `remote_ue_id_format`。源规则没有规定 CP-PRUK ID + 64-bit-string format 的组合。该组合没有可选分支，必须 Fail Closed。不能把它送入 64-bit UP-PRUK 分支。
- Choice Step 自身只有 oneof 字段名。Normalizer 必须关联 Protobuf oneof 声明、每个成员的 Discriminator/Source 元数据、引用的 Condition Rule，以及外层 Layout 的 Selector Octet 所有权。不能把 Step 当作自包含的 Choice 定义。
- 本轮检查的是源引用闭包和结构化 Binding 一致性。尚未独立证明所有 Selector 值和 Condition 表达式都与规范表格一致。该项仍属于协议到 Schema 的语义审查。

#### 当前显式 Choice 判定

29 个显式 Choice Group 都有可追踪的结构定义。Selector 来源引用和 Condition Binding 已闭合。其语义需要四种不同的 Selector 所有权模式、条件 Presence、复合/祖先作用域谓词，以及有边界和无边界的 Unknown 分支。

本轮清单不支持增加新的 CoreSyntax 构造器。现有 Grammar 必须通过 Choice、Presence、Field/Primitive、BoundedRegion、Delegate 和位所有权的组合表达这些情况。未知 Packet Filter Component 仍是明确的 Fail-Closed 案例。CP-PRUK/64-bit-string 仍是明确的不支持 Selector 组合。

### 4.1.14 未使用 ONE_OF_VARIANT Step 的六组选择

本轮核对固定版本的[规则表](../../../examples/NAS/schema/nas_rules.proto)、[5GMM IE](../../../examples/NAS/schema/nas_5gmm_ies.proto)、[5GSM IE](../../../examples/NAS/schema/nas_5gsm_ies.proto)和[选项合同](../../../examples/NAS/nascodec/v1/nas_options.proto)。统计范围仅含 oneof 成员。外围字段的条件不计入分支选择。

其中五组共有 20 处成员引用，指向五条规则。20 个绑定均为 BOTH 和 BICONDITIONAL。第六组有四个显式判别值。合并 §4.1.13 后，共有 **35 组、154 个成员、97 处条件引用、29 条被引用规则，63 个成员有显式判别值**。11 个成员同时具有两种元数据。5 个成员两者都没有。上述统计仅确认声明覆盖范围。

| 分组与来源 | Encode 要求 | Decode 边界与反例 |
|---|---|---|
| `QosRule.packet_filter_list` · `R-QOSRULE-PACKET-FILTER-LIST-VARIANT` | 操作码 1/3/4 统计完整过滤器。操作码 5 统计标识符。操作码 2/6 不选成员，按 `R-COUNT-QOSRULE-PACKET-FILTERS` 推导计数为零。 | 在规则边界内按计数读取。列表缺席时消耗零字节。操作码 2/6 的计数非零时，在读取尾段前拒绝。 |
| `RemoteUeProtocolAndAddressInformation.address_information` · `R-REMOTE-UE-ADDRESS-INFORMATION-VARIANT` | IPv4 按 UDP 和 TCP 标志选择无端口范围、仅 UDP、仅 TCP 或两者都有。两者都有时先写 UDP。 | IPv6 选择 /64 前缀。Ethernet 选择 MAC 地址。Unstructured 和 No IP info 不消耗地址字节。缺少第二段端口范围时不能降级为单段。 |
| `FiveGsMobileIdentity.identity` · `R-5GMM-MOBILE-IDENTITY-VARIANT` | 七个成员中选择一个。按 `R-5GMM-MOBILE-IDENTITY-OCTET1-BITS` 保留高五位中已出现但值为零的字段。 | 从同一字节读取低三位类型和依赖该类型的高五位。No Identity 选中空载荷。将 oneof 留空会丢失该选择。 |
| `SuciIdentity.suci_content` · `R-5GMM-MOBILE-IDENTITY-SUCI-VARIANT` | 从当前外层 FiveGsMobileIdentity 实例解析 `supi_format`。IMSI 选择结构化分支。NAI/GCI/GLI 选择 NAI 分支。 | IMSI 在方案输出前需要七个固定字节。截断或缺少祖先上下文时拒绝。不得借用其他身份实例的格式。 |
| `ServiceLevelAaServerAddress.address` · `address_type` | 1/2/3/4 依次对应 IPv4、IPv6、IPv4v6、FQDN。类型 3 先写 32 位，再写 128 位。 | 类型 4 在调用 `R-DELEGATED-FQDN` 前先限定边界。类型 1/2 的 bytes 字段本身未声明固定位宽。仅有父级上限无法校验精确长度。 |
| `PduAddress.pdu_address_information` · `R-PDU-ADDRESS-INFORMATION-VARIANT` | 类型 1/2/3 分别写 4/8/12 字节。类型 3 先写接口标识符，再写 IPv4。 | 首字节之后按所选宽度推进一次。以值区起点为零，下一偏移为 5/9/13。不得把尾段当成地址数据。 |

#### 建议检查与待决合同

- **QoS 规则（§9.11.4.13）。** 从长度字段之后开始计数。按固定版本中 `R-QOSRULE-PRECEDENCE` 和 `R-QOSRULE-QFI-OCTET` 的双向条件，操作码 6 必须携带两个尾字节。操作码 2 两者都不带。即使列表不消耗字节，`R-QOSRULE-TRAILER-OCTETS` 仍以列表结束位置定位尾段。候选规则体为 `C0 01 01`（长度 3、优先级 1、Segregation 0、QFI 1）和 `40`（长度 1）。对照组 `C0` 和 `C0 01` 均不满足当前绑定。修改操作是否允许省略尾字段，仍需独立核对 TS 24.501 V19.6.2。
- **PDU 地址（§9.11.4.10）。** `R-PDU-ADDRESS-SMF-LINK-LOCAL-PRESENCE` 检查 SI6LLA 等于 1 且方向非终端到网络。仅靠这个谓词无法拒绝上行标志为 1 且无尾段的情况。需单独检查标志合法性。`R-PDU-ADDRESS-SMF-LINK-LOCAL-PLACEMENT` 确定顺序。16 字节长度见于文字说明。执行该约束前需找到类型化依据。类型 3 启用尾段时，比较值区总长 28/29/30 字节，目标长度为 29。
- **EPS 承载标识（§9.11.4.12，显式分组）。** `QosFlowParameter.value` 在标识符为 0x07 时选择该成员。`R-QFD-EPS-BEARER-IDENTITY-MO` 将该成员出现与非上行方向设为等价。如果对所有成员求值，下行 0x01 也会被要求携带 0x07 成员。需核实求值是否仅限于已选分支。保留上行禁用约束，不得静默弱化绑定。

以上均为尚未执行的设计向量。Load 在准入相关路径前应报告未解决的宽度和条件作用域问题。分支失败时不得越过父级边界，也不得发布部分值或输出。本轮盘点没有给出新增通用构造器的依据。

### 4.1.15 四处分支合同的协议核对

本轮将固定版 Schema 与 TS 24.501 V19.6.2 对照。以下链接指向标有版本号的条文转载页。核对范围限于局部线上结构。流程状态、会话修改请求的业务合法性不在范围内。以下结论更新 §4.1.14 的待决项。

#### QoS 规则尾段

[图 9.11.4.13.2、表 9.11.4.13.1 及注 1](https://www.itecspec.com/3gpp/24.501/s/9.11.4.13) 区分新建、删除和修改。P 表示优先级字节出现。Q 表示 Segregation 与 QFI 共用的字节出现。组合按 P、Q 排列，1 表示出现。表中要求新建时两个字节都带，删除规则时都不带。条文没有将新建的必带要求扩展到修改操作。图中两个字节均标为条件出现。Q 出现要求 P 出现。下表修改操作的组合由此推导。

| 操作码与操作 | 过滤器计数 | 线上结构允许的组合 | 固定版允许的组合 |
|---|---:|---|---|
| 1 新建 | 0–15 | 11 | 11 |
| 2 删除规则 | 0 | 00 | 00 |
| 3 新增过滤器 | 1–15 | 00、10、11 | 11 |
| 4 替换过滤器 | 0–15 | 00、10、11 | 11 |
| 5 删除过滤器 | 1–15 | 00、10、11 | 11 |
| 6 不改变过滤器 | 0 | 00、10、11 | 11 |

**结论：Schema 条件过严，已定位到具体绑定。** 真值表检查从 `R-QOSRULE-PRECEDENCE` 和 `R-QOSRULE-QFI-OCTET` 的三个双向绑定提取操作码集合，三者均为 {1,3,4,5,6}；Q 的两个字段绑定还要求 P 存在。六种操作 × 四种 P/Q 组合中，协议结构允许 6 种、当前绑定也允许 6 种，但当前绑定拒绝的另外 8 种恰好是四种修改操作各自的 `00`、`10` 两种省略组合。该结果是对条件表达式的静态求值，不是 Codec 执行结果。

**最小修订合同：** 操作 1（新建）要求 `P=1,Q=1`；操作 2（删除规则）要求 `P=0,Q=0`；操作 3–6（修改）允许 `00`、`10`、`11`，但禁止 `01`（Q 不得在 P 缺席时出现）。`segregation` 与 `qos_flow_identifier` 是同一线上 Octet 的两个字段，必须共同出现或共同缺席。Encode 必须保留 presence 与数值的区别，不能把显式零值当成缺席。Decode 应先按计数字段读取过滤器列表，再在 QoS Rule 自身声明的长度边界内读取尾段：剩余 0/1/2 Octet 分别表示 `00/10/11`；其他长度或与操作码冲突的组合拒绝。单个尾 Octet 是 Precedence；两个尾 Octet 依次是 Precedence、Segregation/QFI。操作 6 的 `C0`、`C0 01`、`C0 01 01` 可分别作为 0/1/2 尾 Octet 的候选见证。列表结束锚点不变，尾段从列表实际结束位置开始。**尚未修改固定 Schema，也未运行 Codec。**

#### PDU 地址

[图和表 9.11.4.10.1](https://www.itecspec.com/3gpp/24.501/s/9.11.4.10) 将 PDU Session Type 1/2/3 分别定义为 IPv4/IPv6/IPv4v6，其他取值明确为 **Reserved**；与 Service-level-AA Spare Type 不同，该表没有规定收到 Reserved 值时应忽略。已知类型的 PDU Address Information 分别为 4/8/12 Octet，SI6LLA=1 时另有 16-Octet 尾段；SI6LLA 在 UE-to-network 方向必须为 0。因此，Reserved selector 不得落入任一已知 oneof 分支，也不得套用 Service-level-AA 的忽略策略。严格解码应拒绝该 IE 的已知结构解释；由于 PDU Address 是 TLV，外层 Length 可用于安全跳过整个 IE，但不能据此推断未知类型内部布局或继续解释其内容。已知类型长度与 SI6LLA 尾段仍须独立校验。

[5GSM 消息中的引用](../../../examples/NAS/schema/nas_5gsm.proto) 显示两个不同的问题。Accept 只检查 5–29 字节范围时，会放过标志置位但总长仅 28 字节的类型 3。Request 的 `suggested_interface_identifier` 限定为 9 字节。首字节 `0A` 后接八字节接口标识符即可满足该长度。此时上行标志非法，但现有方向谓词允许尾段缺席。建议用类型化元数据声明尾段为 128 位，并独立检查标志合法性。外部发送方条件单独处理。

#### EPS 承载标识

[表 9.11.4.12.1 及参数编码](https://www.itecspec.com/3gpp/24.501/s/9.11.4.12) 禁止终端发送参数 0x07。下行没有要求每个参数都携带 0x07。Modification Request、Establishment Accept 和 Modification Command 共用同一描述类型。保留标识符对分支的选择。建议将方向限制表达为 0x07 出现的必要条件。下行 0x01 选择 5QI，无须携带 EPS 承载标识。上行 0x07 违反发送规则。全局求值的双向条件会误拒第一例。仅对已选分支求值可避免冲突，但需明确规定作用域。此处尚未证实运行时故障，也不能据此推导接收端丢弃策略。

#### Service-level-AA 服务端地址

[表 9.11.2.12.1](https://www.itecspec.com/3gpp/24.501/s/9.11.2.12) 明确规定：类型 1/2/3 的地址载荷分别为 4/16/20 Octet；类型 4 的 FQDN 按 TS 23.003 §19.4.2.1 编码。其他 Address Type 值是 Spare，**收到时必须忽略**。因此这不是“未知分支长度无法确定”的同类问题：该 IE 是 TLV，外层 Length 已经限定整个 Value 区域。对 Spare Type，接收端应忽略该 IE 的语义，不得将剩余字节解释为 IPv4/IPv6/FQDN，也不得构造已知地址值；消息级 Decoder 可以依据已知 TLV 长度安全越过该 IE 的剩余 Value。当前 open enum 可以保留原始数值，但 oneof 没有 Unknown 分支，单靠 enum/Choice 仍不足以表达“忽略整个 IE”的接收策略。

类型 1/2/3 仍需分别验证载荷长度恰好为 4/16/20 Octet（各测少一、恰好、多一）；IE Value 长度范围 2–255 不能代替分支级宽度检查。类型 3 保留 IPv4 在前、IPv6 在后的顺序；类型 4 保留有边界的 Delegate。该结论不应外推到 PDU Address 的 Reserved PDU Session Type，后者没有同样的“收到时忽略”规范语句。

上述修订均为待单独评审的 Schema 建议。本轮不据此直接修改固定输入或通用语法。

### 4.1.17 PacketFilterComponent 协议逐项核对（TS 24.501 §9.11.4.13）

本轮按 TS 24.501 V19.6.2 §9.11.4.13 表 9.11.4.13.1、图 9.11.4.13.5–9.11.4.13.8，对固定 Schema 的 25 个已知 Component Type、对应 Value 结构和未知类型边界进行静态核对。规范明确：除 (S)RTP 类型外，Component Value 均为固定长度；其他 Type Identifier 值均为 Reserved。下表中的长度只计算 Component Value，不含前置的 1-Octet Type Identifier。

| Type | Component | Value 长度 | Schema 表达 | 静态核对 |
|---:|---|---:|---|---|
| `01` | Match-all | 0 | `MatchAllComponent`，`value_octets=0` | 一致；仍需验证方向限制及单独出现约束 |
| `10` | IPv4 remote address | 8 | IPv4 4 + mask 4 | 一致 |
| `11` | IPv4 local address | 8 | IPv4 4 + mask 4 | 一致 |
| `21` | IPv6 remote address/prefix | 17 | IPv6 16 + prefix 1 | 一致 |
| `23` | IPv6 local address/prefix | 17 | IPv6 16 + prefix 1 | 一致 |
| `30` | Protocol identifier/Next header | 1 | 8-bit | 一致 |
| `40` | Single local port | 2 | 16-bit | 一致 |
| `41` | Local port range | 4 | 两个 16-bit | 一致 |
| `50` | Single remote port | 2 | 16-bit | 一致 |
| `51` | Remote port range | 4 | 两个 16-bit | 一致 |
| `60` | Security parameter index | 4 | 32-bit | 一致 |
| `70` | Type of service/Traffic class | 2 | 两个 8-bit | 一致 |
| `80` | Flow label | 3 | 20-bit + 4 spare bits | 宽度/保留位有表达 |
| `81` | Destination MAC address | 6 | 48-bit | 一致 |
| `82` | Source MAC address | 6 | 48-bit | 一致 |
| `83` | 802.1Q C-TAG VID | 2 | 12-bit + 4 spare bits | 宽度/保留位有表达 |
| `84` | 802.1Q S-TAG VID | 2 | 12-bit + 4 spare bits | 宽度/保留位有表达 |
| `85` | 802.1Q C-TAG PCP/DEI | 1 | PCP 3-bit + DEI 1-bit + 4 spare bits | 宽度/保留位有表达 |
| `8A` | Extended 802.1Q C-TAG PCP/DEI | 1 | 两个 Presence bit、可选 PCP/DEI、2 spare bits | 单 Octet 结构已表达；需执行 Presence 组合测试 |
| `86` | 802.1Q S-TAG PCP/DEI | 1 | PCP 3-bit + DEI 1-bit + 4 spare bits | 宽度/保留位有表达 |
| `8B` | Extended 802.1Q S-TAG PCP/DEI | 1 | 两个 Presence bit、可选 PCP/DEI、2 spare bits | 单 Octet 结构已表达；需执行 Presence 组合测试 |
| `87` | Ethertype | 2 | 16-bit | 宽度一致；值与其他 Component 的组合约束尚未表达 |
| `88` | Destination MAC address range | 12 | 两个 48-bit 地址 | 顺序和宽度一致 |
| `89` | Source MAC address range | 12 | 两个 48-bit 地址 | 顺序和宽度一致 |
| `91` | (S)RTP multiplexed media identification information | Variable | Entry Count + Entry Length + Presence Octet + 条件字段 | 有长度/计数/字段顺序规则；至少一个 Presence bit 置 1 的约束尚未找到 |

#### 1. 固定长度分支

已核对的固定长度字段与规范的 Value 长度相符。Flow Label、VID、PCP/DEI 和 Extended PCP/DEI 的首 Octet 保留位由 `fixed_bit_regions` 表达；Flow Label 和 VID 也声明了数值范围。该结果是 Descriptor/规则静态核对，不是实际 Codec 的字节级测试。

建议测试每个固定分支的长度为 N-1、N、N+1 Octet：仅 N 应通过结构解码；不足应截断失败，超出应由外层 Packet Filter Contents 边界和下一个 Component 解析规则共同处理，不得吞掉后续 Component。Match-all 的 N=0 需要单独测试：线上仍必须有 Type Octet，不能把整个 Component 当成零长度。

#### 2. (S)RTP 变长分支

固定 Schema 已包含：
- `number_of_entries` 和 `R-COUNT-RTP-MMII-ENTRIES`；
- 每个 Entry 的 `length_of_value_part`；
- Entry Presence Octet；
- SSRC、Payload Type、MID、SDES Header Extension ID、RTCP Packet Type 的条件字段；
- MID 自身的长度前缀；
- 固定 spare bits。

`R-RTP-MMII-ENTRY-FIELD-ORDER` 负责 Presence 与字段出现的双向绑定；`R-LENGTH-RTP-MMII-ENTRY` 和 `R-LENGTH-RTP-MMII-MID-TAG` 负责长度推导。

但 TS 24.501 NOTE 4 另要求每个 Entry 的 SSRCPI、PTPI、MITPI、RSHEMPI、RPTPI 至少一个为 1。当前检索到的规则包含五个字段各自的 Presence 条件，未找到“至少一个置 1”的组合约束。应增加一个协议条件审计项，不能把五条独立 Presence 规则误认为已覆盖该约束。

#### 3. Choice 成员以外的 Packet Filter 组合约束

规范还定义了同一个 Packet Filter 内多个 Component 的合法组合。对照当前 `nas_rules.proto`，本轮检索确认以下协议条件尚未找到对应 Conditional Rule：

- 每种 Component Type 在一个 Packet Filter 中不得重复出现；
- IPv4 remote 与 IPv6 remote 二选一；
- IPv4 local 与 IPv6 local 二选一；
- Single local port 与 Local port range 二选一；
- Single remote port 与 Remote port range 二选一；
- Destination MAC address 与 Destination MAC address range 二选一；
- Source MAC address 与 Source MAC address range 二选一；
- Match-all 存在时不得有其他 Component，且 Packet Filter Contents Length 必须为 1；
- Match-all 不得与 Downlink-only Packet Filter Direction 同时出现；
- Ethertype 不为 `0800` 或 `86DD` 时，不得出现任何 IP Packet Filter Component；
- (S)RTP Component 不得在没有 IP Packet Filter Component 的 Packet Filter 中出现。

这些是 Packet Filter 内的跨成员/跨字段约束，不是增加 Choice 分支的理由。应先判断现有 Condition Rule 能否表达；如果可以，补充 NAS 规则及作用域，不扩展 CoreSyntax。协议还将 Component Type 与有效组合定义关联到 TS 23.501；实施这些组合约束前，应把对应 TS 23.501 版本和条款固定到证据清单。

#### 4. Reserved Type 与 Unknown 分支

TS 24.501 表 9.11.4.13.1 明确将其他所有 Component Type Identifier 标为 Reserved。它没有规定接收端应像 Service-level-AA Spare Type 那样忽略未知值。

因此：
- 严格 Decode 不得将 Reserved Type 映射为任一已知分支；
- 由于 Reserved Type 没有通用 Value 长度，不能安全推导下一个 Component 的起点；
- 即使 Packet Filter Contents 总长度已知，也只能确定整个 Contents 的终点，不能确定未知 Component 的内部终点；
- 遇到 Reserved Type 时，严格 Decoder 必须 Fail Closed，不能继续解析该 Packet Filter 中后续 Component；
- Encode 不得把 Reserved Type 当作合法的任意扩展类型输出。未来新增类型必须先通过更新后的协议/Schema Descriptor 注册其类型和边界。

当前 `UnknownPacketFilterComponent` 的 Delegate 已标记 INCOMPLETE、`boundary_known=false`，这与严格 Decode 停止的策略一致。但它是一个向前兼容的保留结构，不代表 TS 24.501 允许发送 Reserved Type。

#### 5. Selector Octet 所有权仍需明确验证

`R-PACKET-FILTER-COMPONENT-ELEMENT` 先执行 1-Octet `DISCRIMINATOR_OCTET`，再执行 `ONE_OF_VARIANT`。已知成员的 discriminator 元数据来自成员字段。Unknown 成员没有 discriminator，而 `UnknownPacketFilterComponent.type_identifier` 又声明为 wire 字段。

规则注释称 Unknown 分支携带自己的 `type_identifier` 作为 Type Octet，但布局已经有一个独立 Type Octet Step。仅凭 Schema 静态文本，尚不能证明 Load/Normalizer/Runtime 会将 Unknown 分支的 `type_identifier` 绑定到已消费的 Selector，而不是再次消费或编码一个 Octet。**这不是已确认的 Codec 缺陷，而是必须通过映射合同和字节级测试关闭的所有权问题。**

至少需要以下向量：
- 已知 Match-all：`01`，总长 1 Octet；
- 已知 IPv4 remote：`10` + 8-Octet Value，总长 9 Octet；
- 已知 RTP：`91` + 变长 Value，验证 Entry Count、Entry Length 和各 Presence 字段；
- Reserved Type：只提供 Type Octet，Decode 应在该 Packet Filter Contents 内停止，不能把下一个字节当作已知 Value；
- Encode Unknown：应拒绝 Reserved Type，除非未来协议版本和 Descriptor 明确注册其长度及分支。

#### 当前裁决

- 25/25 已知 Type Identifier 的数值映射与当前 Protobuf Choice 成员一致；固定长度 Value 的静态宽度与规范表述一致。
- (S)RTP 的长度/计数结构已有对应规则，但“至少一个 Presence bit”尚未找到规则。
- 多项跨 Component 组合约束尚未找到对应规则，应列为 Schema/Rule 语义缺口候选，待核对完整 Descriptor 和 TS 23.501 引用后确认。
- Reserved Type 必须 Fail Closed；当前 Unknown 分支只能视为未完成的前向兼容占位，不能当作规范许可的任意扩展。
- Selector Octet 与 Unknown `type_identifier` 的所有权需要验证，不能仅凭注释判定正确。
- 本轮没有修改固定 Schema、没有执行 Codec，也没有提出新增 CoreSyntax 构造器。

### 4.1.16 35 个 Choice Group 的协议语义审计台账

本节将结构闭包与协议语义核对分开。**成员引用完整不等于 Selector 值、分支长度和接收端未知值策略已经通过协议审计。** 当前固定输入包含 35 个 Choice Group、154 个成员。以下矩阵为逐组审计台账，不把未核对项标成 PASS。

| # | Choice Group | Selector 来源 / 选择机制 | 当前协议审计状态 |
|---:|---|---|---|
| 1 | `SuciImsiContent.scheme_output` | 兄弟字段 `protection_scheme_id` | 仅结构闭包；需核对保护方案值、输出长度及空/未知方案 |
| 2 | `PartialTrackingAreaIdentityList.content` | 兄弟字段 `type_of_list` | 仅结构闭包；需逐项核对列表类型、元素计数及终止边界 |
| 3 | `CiotSmallDataContainer.contents` | 共享 Octet 的 `data_type` | 仅结构闭包；需核对 Selector 位区、共享 Octet 所有权及各载荷长度 |
| 4 | `OperatorDefinedAccessCategoryCriteriaComponent.criteria_value` | 兄弟字段 `criteria_type` | 仅结构闭包；需核对 Criterion 类型值和每种值的载荷编码 |
| 5 | `ServiceAreaListPartialList.content` | 兄弟字段 `type_of_list` | 仅结构闭包；需核对列表类型、PLMN/TAC 组合及元素边界 |
| 6 | `SorTransparentContainer.bit4_flag` | 兄弟字段 `sor_data_type` | 仅结构闭包；需核对数据类型与该位的条件关系 |
| 7 | `SorTransparentContainer.bit3_flag` | 兄弟字段 `sor_data_type` | 仅结构闭包；需核对数据类型与该位的条件关系 |
| 8 | `SorTransparentContainer.bit2_flag` | 兄弟字段 `sor_data_type` | 仅结构闭包；需核对数据类型与该位的条件关系 |
| 9 | `SorTransparentContainer.payload` | 兄弟字段 `sor_data_type` | 仅结构闭包；需核对 payload 类型、顺序及容器边界 |
| 10 | `SorCmciRule.criterion_value` | 兄弟字段 `criterion_type` | 仅结构闭包；需核对 Criterion 取值、组合约束及长度 |
| 11 | `UeParametersUpdateTransparentContainer.bit2_flag` | 兄弟字段 `upu_data_type` | 仅结构闭包；需核对数据类型与该位的条件关系 |
| 12 | `UeParametersUpdateTransparentContainer.payload` | 兄弟字段 `upu_data_type` | 仅结构闭包；需核对 payload 类型、顺序及容器边界 |
| 13 | `UeParametersUpdateDataSet.data_set` | 兄弟字段 `data_set_type` | 仅结构闭包；需核对 Data Set 类型及各分支边界 |
| 14 | `PeipsAssistanceInformationTypeParameter.information_value` | 兄弟字段 `type_of_information` | 仅结构闭包；需核对信息类型值和分支载荷 |
| 15 | `RelayKeyRequestParameters.ue_id` | 兄弟字段 `ue_id_type` | 仅结构闭包；需核对 UE ID 类型及不同身份格式的选择规则 |
| 16 | `N3iwfIdentifier.identifier_entry` | 兄弟字段 `n3iwf_identifier_type` | 仅结构闭包；需核对 IPv4/IPv6/IPv4v6/FQDN 的长度与委托边界 |
| 17 | `Type6IeContainerEntry.value` | Embedded IEI `iei` | 仅结构闭包；已确认 Unknown 分支由 NOT-IN 条件选择且 Entry Length 有界；仍需核对全部已知 IEI 对应关系 |
| 18 | `LpWuspsAssistanceInformationType.value` | 兄弟字段 `type_of_information` | 仅结构闭包；需核对信息类型值及载荷边界 |
| 19 | `AdditionalParameter.value` | 兄弟字段 `container_identifier` | 仅结构闭包；需核对 EPCO Identifier、Length Width 和 Unknown 消费边界 |
| 20 | `PacketFilterComponent.component` | Wire Type Octet | 部分核对；已确认未知 Component 无独立长度，必须 Fail Closed；已知类型的全部值/长度仍待逐项核对 |
| 21 | `QosFlowParameter.value` | 兄弟字段 `identifier` | 部分核对；EPS Bearer Identity 0x07 的方向约束已识别作用域风险；其他 Identifier/长度仍待核对 |
| 22 | `MulticastMbsSessionInformation.multicast_mbs_session_id` | 兄弟字段 `type_of_multicast_mbs_session_id` | 仅结构闭包；需核对 1/2/3 类型值、地址长度及空分支行为 |
| 23 | `ServiceLevelAaParameter.value` | 兄弟字段 `parameter_type`，部分分支共享 Type Octet | 仅结构闭包；需核对 Type-1/Type-4、零宽度分支、Length Width 与共享 Octet |
| 24 | `Non3gppDevice.connection_information` | 祖先字段 `Non3gppDeviceInformation.pdu_session_type` | 仅结构闭包；需核对祖先上下文、PDU 类型和连接信息分支 |
| 25 | `Ipv6ConnectionInformation.ipv6_address_or_prefix` | 兄弟字段 `ipv6_prefix_present` | 仅结构闭包；需核对标志极性、地址/前缀长度和精确消费量 |
| 26 | `Ipv4v6ConnectionInformation.ipv6_address_or_prefix` | 兄弟字段 `ipv6_address_or_prefix_presence` | 仅结构闭包；需核对标志极性、地址/前缀长度和精确消费量 |
| 27 | `RemoteUeId.remote_ue_id` | 祖先字段 `remote_ue_id_type` + `remote_ue_id_format` | 部分核对；CP-PRUK + 64-bit-string 组合无定义分支，必须拒绝；其他组合仍待核对 |
| 28 | `EcsAddress.ecs_address` | 兄弟字段 `type_of_ecs_address` | 仅结构闭包；需核对 ECS 类型值、FQDN 委托及各分支长度 |
| 29 | `N3qaiParameter.contents` | 兄弟字段 `identifier` | 仅结构闭包；需核对 Identifier、参数长度和未知参数边界 |
| 30 | `QosRule.packet_filter_list` | 兄弟字段 `rule_operation_code` | 部分核对；操作 1–6 的列表选择已映射；尾字段条件误拒 8 种组合已确认，列表各分支仍需执行验证 |
| 31 | `RemoteUeProtocolAndAddressInformation.address_information` | 复合兄弟字段 `protocol_used` + UDP/TCP 标志 | 仅结构闭包；需核对六种 IPv4/IPv6/Ethernet 分支与无地址分支 |
| 32 | `FiveGsMobileIdentity.identity` | 兄弟字段 `type_of_identity` | 仅结构闭包；需核对七种身份类型、首 Octet 位复用及空 No-Identity 分支 |
| 33 | `SuciIdentity.suci_content` | 祖先字段 `FiveGsMobileIdentity.supi_format` | 仅结构闭包；需核对 IMSI/NAI/GCI/GLI 的选择、祖先实例绑定及长度 |
| 34 | `ServiceLevelAaServerAddress.address` | 兄弟字段 `address_type` | 部分核对；1/2/3/4 的分支含义及 Spare=ignore 已确认；精确宽度和 Codec 行为仍待验证 |
| 35 | `PduAddress.pdu_address_information` | 兄弟字段 `pdu_session_type_value` | 部分核对；1/2/3 的类型、Reserved 策略、SI6LLA 方向和 16-Octet 尾段已核对；精确长度/运行时行为仍待验证 |

#### 当前审计结论

- **35/35** Choice Group 已纳入台账；154 个成员的结构引用闭包已有前序统计。
- **6/35** Group 已有部分协议语义核对记录：QoS Rule、PDU Address、Service-level-AA Server Address、QosFlowParameter、PacketFilterComponent、RemoteUeId。这里的“部分”不代表整个 Group 已通过。
- **29/35** Group 尚未完成逐值规范核对。结构绑定成功不能代替规范值表核对。
- 本台账没有将任何未完成项标为 PASS，也没有推导出新增 CoreSyntax 构造器的理由。
- 下一步按协议条款逐组核对：先核对 Selector 取值表，再核对每个分支的线缆长度/顺序，最后核对 Unknown/Reserved/Spare 的接收行为和外层边界。每组均需正向、缺失、非法 Selector、短长度、长长度及 Encode/Decode 对照向量。
- 当前工作仍是审计和设计，不授权修改固定 Schema、Runtime 或 Rust 实现。

## 5. NAS 到 CoreSyntax 的映射交付物

需要形成机器可读映射矩阵和人工可读设计报告。

每一行必须包括：
- 稳定源项目 ID（字段路径、选项、规则 ID 或 Layout Step ID）；
- 源文件和 Descriptor 路径；
- 协议条款及合同来源；
- 源类型和相关参数；
- 拟采用的 CoreSyntax 构造器及类型化参数；
- 必要时的规范化步骤；
- Load 校验和拒绝行为；
- Encode 语义；
- Decode 语义和消费边界；
- 错误及资源行为；
- 组合依赖；
- 源描述正确性（Verified / Defective / Unresolved）；处理方式（Direct / Normalize / Delegate / Generic gap / Unsupported）；
- 正向、反向、畸形和边界示例；
- 关联设计章节和验收 ID。

第一轮盘点全部选项和规则类型。第二轮映射每条具体规则和字段出现项。不要将 833 条规则全部手工复制到正文。机器可读清单应关联到固定版本的 DescriptorSet。

## 6. 最小修改决策流程

Schema First 要求先从协议确定线上语义，再检查现有描述。错误、歧义、相互冲突的定义和缺失的执行边界都应提出源修订。即使 Load 能绕过，仍要记录缺陷和迁移影响。

提出 Schema 修改前，必须回答：
1. 哪条具体规范要求尚未表达？
2. 检查过哪些现有字段选项、规则负载或 Layout Step？
3. Load 能否对当前源定义进行确定性、无语义损失的规范化？
4. 现有通用构造器能否通过组合表达该行为？
5. 问题究竟是通用构造器缺失，还是 Jiesheng 设计尚不完整？
6. 哪种类型化修改可以消除缺陷，需要如何迁移？
7. 哪些 Descriptor、Registry、Generator、Consumer 和证据版本需要变化？

只有经过验证的源 Schema 缺陷或确定的表达能力缺口，才能成为修改理由。不能因为偏好的 Rust 类型、Runtime 实现便利或 CoreSyntax 设计不完整而修改 Schema。

任何合理的 Schema 修正都必须单独提出和评审。在明确批准并记录来源之前，保持仓库内固定副本不变。

### 4.1.18 QoS Flow Parameter 与 N3QAI 协议逐项核对（TS 24.501 §9.11.4.12 / §9.11.4.36）

本轮检查 QoS Flow Description 的参数结构，以及 N3QAI 的分组、QFI 列表和参数结构。基线为 TS 24.501 V19.6.2。N3QAI 的 07H–0DH 参数内容还引用 TS 24.502 §9.3.1.1 表 9.3.1.1-2；当前基线没有固定该外部规范的具体版本。

#### 1. QoS Flow Description 的三字节头部

| 字段 | 线缆位置 | 当前 Schema | 核对 |
|---|---|---|---|
| QFI | Octet 1，bits 6..1；bits 8..7 spare | 6-bit，范围 1..63 | 一致 |
| Operation Code | Octet 2，bits 8..6；bits 5..1 spare | 3-bit enum + spare | 一致 |
| E bit | Octet 3，bit 7；bit 8 spare | 1-bit bool + spare | 位布局一致 |
| Number of Parameters | Octet 3，bits 6..1 | 6-bit count，0..63 | 一致 |

参数列表由 Count 控制；每个参数是 Identifier(1) + Contents Length(1) + Contents(N)。当前布局和长度推导规则与图 9.11.4.12.3/9.11.4.12.4 一致。

**发现：E bit 与 Count 的联合约束没有独立规则。** 当前 `R-COUNT-QOS-FLOW-PARAMETERS` 只对 Delete 操作强制 Count=0，其他操作按列表长度计数。规范还明确要求：
- Create：E=0 Reserved；E=1 表示参数列表存在，Count 必须非零。
- Delete：E=0、Count=0；E=1 Reserved。
- Modify：E=0 表示扩展，E=1 表示替换；两种情况下 Count 均必须非零。
- 一般规则：E 表示参数列表不包含时 Count=0；E 表示参数列表包含、扩展或替换时 Count 非零。

因此当前 Count Rule 不能单独证明 E/Count 合法性。需要新增或补齐一个针对 `operation_code`、`e_bit`、`number_of_parameters` 的 Conditional Rule/一致性规则。该规则只表达协议约束，不需要增加 CoreSyntax 构造器。

#### 2. QoS Flow Parameter Identifier 与 Value 长度

| Identifier | 参数 | 规范 Contents 长度 | 当前 Schema 表达 | 核对 |
|---:|---|---:|---|---|
| `01` | 5QI | 1 | 8-bit `FiveQi` | 位宽一致；需补充完整值域语义审计 |
| `02` | GFBR uplink | 3 | 8-bit Unit + 16-bit Value | 一致 |
| `03` | GFBR downlink | 3 | 8-bit Unit + 16-bit Value | 一致 |
| `04` | MFBR uplink | 3 | 8-bit Unit + 16-bit Value | 一致 |
| `05` | MFBR downlink | 3 | 8-bit Unit + 16-bit Value | 一致 |
| `06` | Averaging window | 2 | 16-bit | 一致 |
| `07` | EPS bearer identity | 1 | 4-bit EBI + 4 spare bits | 一致 |

GFBR/MFBR 的 Unit=0 具有方向性语义：发送端不得用 0 表示发送值；接收端按 NOTE 2 解释为 1 Kbps。当前 Schema 注释已区分发送和接收含义，未设置会错误拒绝接收值 0 的值域限制。这一点应保留。

5QI 的当前 `value_min=1`、`value_max=255` 只排除了 0，不能表达规范中 Reserved、Spare、Operator-specific 及未定义值的区别。它可作为 8-bit 线缆范围，但不能作为完整 5QI 语义合法性证明。不要将“所有 1..255 都是已定义标准 5QI”写入结论。应保留原始 8-bit 值，再按规范值域和接收端处理规则分类。

对于未知 Parameter Identifier，规范要求接收实体丢弃不支持的参数。当前 Unknown 分支以外层 Length 保留原始 Contents，有利于通用 Codec 做无损 Parse/Encode；协议实体层仍须执行 discard 语义。两者不是冲突：Codec 的字节保真不等于业务层采用未知参数。

#### 3. EPS Bearer Identity 的方向约束

规范规定 UE 不得在任何 Mobile Originated 5GSM Message 中包含 EBI 参数。当前 `R-QFD-EPS-BEARER-IDENTITY-MO` 使用消息方向条件，语义方向是正确的：MS-to-Network 时禁止该分支，Network-to-MS 时不因该条规则禁止。

但当前 Rule Summary 以 PDU SESSION MODIFICATION REQUEST 为例，描述范围偏窄。应核实同一 `QosFlowParameter` 是否被所有相关消息上下文复用，并确保方向由实际消息上下文提供，而不是固定绑定到单个消息名。该点是规则适用范围/上下文完整性检查，不是当前已确认的位布局错误。

#### 4. N3QAI 分组与线缆结构

N3QAI IE Value 是一个或多个 N3QAI Block 的串接。每个 Block 的结构为：

1. Number of QFIs：1 Octet；
2. QFI List：按 Count 携带对应数量的 QFI Octet；
3. Number of N3QAI Parameters：1 Octet；
4. Parameter List：按 Count 携带对应数量的 Parameter。

每个 Parameter 为 Identifier(1) + Contents Length(1) + Contents(N)。当前 `R-N3QAI-LAYOUT`、`R-N3QAI-ENTRY-LAYOUT`、两个 Count Rule、Parameter Layout 和 Length Rule 已覆盖该层级。N3QAI 的 IE Value 最小 6 Octets，对应完整 IE 最小长度 9 Octets；当前 `value_min_octets: 6` 正确，不是长度差错。

#### 5. N3QAI Parameter Identifier 与委托边界

| Identifier | 参数 | 当前表达 | 核对 |
|---:|---|---|---|
| `01` | 5QI | 复用 `FiveQi` | 复用方向正确 |
| `02`–`05` | GFBR/MFBR UL/DL | 复用 `QosFlowBitRate` | 复用方向正确 |
| `06` | Averaging window | 复用 `AveragingWindow` | 复用方向正确 |
| `07`–`0D` | Resource type、Priority、PDB、PER、MDBV、DL/UL packet loss rate | Delegated Contents | NAS 长度边界明确；值结构委托 TS 24.502 |
| `0E` | ARP | 1-Octet，范围 1..15 | 一致 |
| `0F` | Periodicity | 按外层 Length 读取原始字节 | NAS 边界一致；数值宽度/编码语义仍需协议依据确认 |

TS 24.501 明确说明 07H–0DH 的 Contents 格式遵循 TS 24.502 表 9.3.1.1-2。当前 Delegated Rule 正确标识了 NAS 参数长度可确定，但外部值域仍未完整展开。不能把“边界已知”误写成“内容语义已证明”。

未知/不支持的 N3QAI Parameter Identifier 应由接收实体丢弃。当前长度前缀使 Codec 能跳过未知参数并继续读取同一参数列表中的后续项。建议保留原始字节用于通用 Parse/Encode；在协议消费层执行 discard。

#### 6. N3QAI QFI 的 Spare 值处理风险

TS 24.501 表 9.11.4.36.1 规定：QFI 0 Reserved；1..63 为 QFI；其他值为 Spare，UE 收到 Spare 值时应忽略该值。

当前 `N3qaiQosFlowIdentifier.qos_flow_identifier` 是完整 8-bit 字段，但同时设置 `value_min: 1`、`value_max: 63`。如果这些约束参与 Decode/Parse 拒绝逻辑，就会错误拒绝规范要求忽略的 64..255 Spare 值，并丢失后续 QFI/参数的可解析性。如果它们只用于 Encode/业务约束，则需要明确区分，不得将其作为通用解析的合法输入边界。

因此登记为 **高优先级语义风险，运行时影响待证实**：
- Parse 必须能够读取并保留完整 8-bit QFI Octet；
- 协议处理层识别 1..63 为可用 QFI；
- 64..255 按规范忽略该 QFI 值，不得破坏该 Block 后续字段的边界；
- 0 按 Reserved 处理，不应与 Spare 的“忽略”语义混为一谈；
- Encode 仍应按协议要求只输出有效 QFI 值，具体约束应在 Encode 合同与接收语义中分别表达。

#### 7. 本轮裁决

- QoS Flow Description 头部、参数布局和已知参数的固定宽度表达基本一致。
- **E bit 与 Number of Parameters 的组合约束缺少独立规则**，是已确认的 Schema/Rule 覆盖缺口。
- 5QI 的 min/max 不是完整的协议值域描述。
- EBI 的方向限制方向正确，但需核实消息上下文覆盖范围。
- N3QAI 的分组、双 Count、参数长度边界和已知 Identifier 映射已有规则；IE Value 最小 6 Octets 正确。
- N3QAI 07H–0DH 的 NAS 边界已知，但 TS 24.502 具体版本和值域尚未闭合。
- **N3QAI QFI 64..255 Spare 值可能被当前 min/max 元数据提前拒绝**；需确认元数据的 Runtime 消费位置。
- 本轮仅更新审计文档；未修改固定 Schema、Registry、Runtime 或 Rust。没有执行 Codec，不宣称运行时缺陷已复现。

### 4.1.19 Remote UE Context List 协议逐项核对（TS 24.501 §9.11.4.29）

本轮审计 Remote UE Context List IE、单个 Remote UE Context、Remote UE ID 变体，以及协议/地址信息块。规范基线为 TS 24.501 V19.6.2。外部引用包括 TS 23.003（NAI）、TS 33.503（PRUK ID）、TS 24.554 §11.3.33（HPLMN ID）和 TS 24.007（IE 长度格式）。这些引用在当前 TS 24.501 基线中未全部固定版本，因此只对 NAS 明确给出的边界和编码作确定性结论。

#### 1. IE 外层结构与最小长度

规范定义为 Type 6 IE，完整 IE 长度最小 16 Octets、最大 65538 Octets。Type 6 外层由 IEI、2-Octet Length 和 Value 组成，因此 Value 最小 13 Octets。当前 Schema 的 `value_min_octets: 13` 正确。

Value 结构为：
1. Number of Remote UE Contexts：1 Octet；
2. 按该 Count 携带 Remote UE Context；
3. 每个 Context 以 1-Octet Context Length 开始。

当前 `R-REMOTE-UE-CONTEXT-LIST-LAYOUT`、`R-COUNT-REMOTE-UE-CONTEXTS` 与 `R-REMOTE-UE-CONTEXT-LAYOUT` 已覆盖这一级结构。Count 约束为 1..255，与 IE 最小长度要求至少存在一个最小 Context 一致。

Context Length 按“长度字段之后的 Octets 数”解释。TS 24.501 图表给出了长度字段，但未明确说明长度是否包含自身。当前 Schema 采用后续 Octets 计数，并已记录该解释假设。该约定与同一规范中其他自定界条目的实现方式一致，但仍应保留为显式假设，不应伪装成规范逐字规定。

#### 2. Remote UE ID 类型与格式

| ID Type | ID Format | 当前 Schema 变体 | 核对 |
|---|---|---|---|
| UP-PRUK ID | NAI | UTF-8 NAI 字符串 | NAS 类型/格式组合一致；NAI 内容委托 TS 23.003 |
| CP-PRUK ID | NAI | UTF-8 NAI 字符串 | 一致；NAI 内容委托 TS 23.003 |
| UP-PRUK ID | 64-bit string | 8-Octet 二进制值 | 一致 |
| CP-PRUK ID | 64-bit string | 未选择任何 oneof 分支 | TS 24.501 未定义该组合；保持未决，不猜测其格式 |
| IMEI | Format bit 不参与选择 | 5GS Mobile Identity Value Part | 当前分支按 ID Type 选择，内容委托 §9.11.3.4 |
| IMEISV | Format bit 不参与选择 | 5GS Mobile Identity Value Part | 同上 |

Remote UE ID Length 是 1-Octet，按 ID 原始内容的 Octet 数派生。IMEI 的 Value Part 为 8 Octets，IMEISV 为 9 Octets；64-bit string 为 8 Octets；NAI 按 UTF-8 字节长度计算。当前 `R-LENGTH-REMOTE-UE-ID` 记录了这些长度来源。

**待核对的交叉条件：** `R-REMOTE-UE-ID-VARIANT` 将 CP-PRUK + 64-bit string 留作未定义组合；但 `R-REMOTE-UE-HPLMN-ID-PRESENCE` 将 UP-PRUK 和 CP-PRUK 两种类型都纳入“PRUK ID + 64-bit string 时出现 HPLMN ID”的条件。规范表格的 HPLMN 描述使用泛称“PRUK ID”，而前面的 ID 内容描述只明确给出了 UP-PRUK 的 64-bit string 编码。当前规则在 CP-PRUK + 64-bit string 情况下可能要求 HPLMN ID，却没有可选的 Remote UE ID 内容变体。不能擅自将其解释为合法或非法；需要基于 TS 33.503 / TS 24.554 的适用定义或规范澄清，统一这两个条件。该项登记为 **规范解释待决 / 条件一致性风险**。

#### 3. Remote UE ID Type Octet

第二个 Context Octet 的 bit 4 是 ID Format，bits 3..1 是 ID Type，bits 8..5 是 Spare。当前 Schema 的位宽与固定零区域一致。

ID Type 定义：
- 001：UP-PRUK ID；
- 010：CP-PRUK ID；
- 011：IMEI；
- 100：IMEISV；
- 其他编码 Reserved。

当前 enum 将 000 与 101..111 标记为 Reserved。该字段保留完整 3-bit 线缆空间；不要把 Reserved 编码误当作未知长度格式。对 Reserved ID Type 的接收策略仍应由协议层合同决定，通用 Parser 只负责读取位字段和维持 Context Length 边界。

#### 4. Protocol Octet：已记录的规范文本冲突

Protocol Octet 位于 Remote UE ID 之后：
- bits 3..1：Protocol Used；
- bit 4：TPRI4I；
- bit 5：UPRI4I；
- bits 8..6：Spare。

当前 Schema 按图 9.11.4.29.2 和表中 UPRI4I/TPRI4I 的逐项定义实现：UPRI4I 在 bit 5，TPRI4I 在 bit 4，Protocol 在 bits 3..1，bits 8..6 为 Spare。

但表 9.11.4.29.2 另有一句文字称 bits 4..8 为 Spare，与同表的 bit 4/bit 5 指示字段以及图示相矛盾。现有 `C-REMOTE-UE-CONTEXT-PROTOCOL-SPARE-BITS` 已记录冲突，并设置 `DO_NOT_ENFORCE_PENDING_REVIEW`。本轮核对公开规范文本后，确认该冲突仍存在；没有足够依据删除冲突记录或改变当前图示映射。

Protocol Used 的编码为 000 No IP info、001 IPv4、010 IPv6、100 Unstructured、101 Ethernet；其余值 Reserved。当前枚举映射一致。

#### 5. Address Information 变体

| Protocol / Indicator | Address Information | 当前 Schema |
|---|---|---|
| IPv4，UDP=0、TCP=0 | IPv4 Address（4 Octets） | `ipv4_address_information` |
| IPv4，UDP=1、TCP=0 | IPv4 + UDP Port Range（8 Octets） | `ipv4_udp_port_range_information` |
| IPv4，UDP=0、TCP=1 | IPv4 + TCP Port Range（8 Octets） | `ipv4_tcp_port_range_information` |
| IPv4，UDP=1、TCP=1 | IPv4 + UDP Range + TCP Range（12 Octets） | `ipv4_udp_tcp_port_range_information` |
| IPv6 | /64 Prefix（8 Octets） | `ipv6_address_information` |
| Ethernet | MAC Address（6 Octets） | `ethernet_address_information` |
| Unstructured / No IP info | 不携带 Address Information | 无地址 oneof 分支 |

双端口范围同时存在时，规范顺序为 IPv4 Address、UDP Port Range、TCP Port Range。每个 Port Range 为 Lowest Port(2) + Highest Port(2)。当前 Schema 的字段顺序和固定长度一致。

当前 `R-REMOTE-UE-ADDRESS-INFORMATION-VARIANT` 用 Protocol Used 和 IPv4 两个指示位选择 oneof 变体。对于 IPv6、Ethernet、Unstructured 和 No IP info，指示位的语义不应被擅自扩展为 IPv4 端口字段；规范没有明确要求对非 IPv4 协议把这两个 bit 强制归零。本轮不新增该限制。Reserved Protocol Used 编码的业务处理仍属于协议层，不应通过猜测地址长度来继续解析。

#### 6. HPLMN ID

HPLMN ID 为可选的固定 3-Octet 字段，编码为 TS 24.554 §11.3.33 PLMN ID IE 的 Value Part，从其第二 Octet 开始。当前 Schema 的固定长度和 Delegated Rule 正确区分了“NAS 边界已知”和“外部值域委托”。

TS 24.501 对 TS 24.554 的引用未固定具体版本，因此 PLMN 内容语义仍是 Delegated，不应声称已完成独立证明。其出现条件与第 2 节指出的 CP-PRUK + 64-bit string 交叉问题一起保留。

#### 7. 本轮裁决

- Remote UE Context List 的 Value 最小长度 13 Octets 正确，对应完整 Type 6 IE 最小长度 16 Octets。
- Context Count、单 Context Length、Remote UE ID Length 均有对应结构/派生规则；Context Length 的包含约定属于显式设计假设。
- Remote UE ID 的 NAI、UP-PRUK 64-bit、IMEI、IMEISV 变体与 NAS 明确规定的组合一致；CP-PRUK + 64-bit string 仍未定义。
- Protocol Octet 的 bit 映射按图和字段逐项定义实现。表格中的 Spare 位句子冲突已被现有 Conflict 记录覆盖，继续保持不强制执行。
- IPv4 四种地址/端口组合、IPv6 /64、Ethernet MAC 及无地址协议的结构表达一致。
- HPLMN ID 固定 3 Octets，内容委托 TS 24.554；版本未固定。
- **新登记：CP-PRUK + 64-bit string 的 ID 变体规则与 HPLMN ID Presence Rule 之间存在交叉条件不一致风险。** 需补充规范依据后裁决。
- 本轮仅更新审计文档；未修改固定 Schema、Registry、Runtime 或 Rust。未执行 Codec，不宣称运行时缺陷已复现。

### 4.1.20 Protocol Description IE 协议逐项核对（TS 24.501 §9.11.4.39）

本轮核对 Protocol Description IE、Protocol Description Entry、RTP Header Extension Information、RTP Payload Information List 及其 Payload Type 列表。规范基线为 TS 24.501 V19.6.2 §9.11.4.39。该 IE 用于向 UE 提供 UL PDU Set based handling 的协议描述。

#### 1. IE 外层边界

Protocol Description 是 Type 6 IE，规范给出的完整 IE 最小长度为 6 Octets。Type 6 IE 的 IEI + 2-Octet Length 占 3 Octets，因此 Value 最小长度为 3 Octets。当前 Schema 的 `value_min_octets: 3` 正确；`value_max_octets: 65535` 与 2-Octet Length 的 Value 上限一致。

Value 是 Protocol Description Entry 的串接，不带外层 Count。每个 Entry 自带 2-Octet Length，因此以 IE Value 结束作为列表终止条件是正确的。当前 `R-PROTOCOL-DESCRIPTION-LAYOUT` 与 `R-PROTOCOL-DESCRIPTION-ENTRY-LAYOUT` 对应这一结构。

#### 2. Protocol Description Entry 与删除语义

每个 Entry 的结构为：

1. Length：2 Octets；
2. QoS Rule Identifier（QRI）：1 Octet；
3. 当 Length > 1 时，Flag Octet：1 Octet；
4. HEIPI=1 时，RTP Header Extension Type + ID：2 Octets；
5. PILPI=1 时，RTP Payload Information List：包含 2-Octet Length 及其内容。

Length 统计 Length 字段之后的 Octets。规范 NOTE 1 明确：
- Length = 1：Entry 仅含 QRI，表示删除该 QoS Rule 对应的 Protocol Description；
- Length > 1：表示添加或替换对应 Entry。

当前 `R-LENGTH-PROTOCOL-DESCRIPTION`、`R-PROTOCOL-DESCRIPTION-FLAGS-OCTET` 与 Entry Layout 对该行为的映射一致。Length 最小值为 1，QRI 允许 0..255；Schema 注释区分了 0（未分配 QoS Rule Identifier）与 1..255（标识 QoS Rule）。

#### 3. Flag Octet 与条件块

Flag Octet 位定义：

| 位 | 字段 | 含义 |
|---|---|---|
| 8..7 | Spare | 编码为 0 |
| 6 | PILPI | RTP Payload Information List 存在指示 |
| 5 | HEIPI | RTP Header Extension Information 存在指示 |
| 4..1 | Transport Protocol | RTP / SRTP |

当前 Schema 位偏移、宽度、Spare 固定零区域与 Layout 顺序一致。

`R-PROTOCOL-DESCRIPTION-FLAGS-OCTET` 以 Entry Length != 1 选择 Flag Octet；HEIPI/PILPI 分别通过 `R-PROTOCOL-DESCRIPTION-HEADER-EXTENSION-PRESENCE` 和 `R-PROTOCOL-DESCRIPTION-PAYLOAD-INFORMATION-LIST-PRESENCE` 控制对应块是否出现。两个条件均要求 Flags 已存在，表达正确。

RTP Header Extension 块在 Flag Octet 之后；Payload Information List 在 Header Extension 块之后，若 Header Extension 不存在则紧随 Flag Octet。当前 Placement Rule `R-PROTOCOL-DESCRIPTION-PAYLOAD-INFORMATION-LIST-PLACEMENT` 已表达这一可变位置关系。

#### 4. Transport Protocol 与 Spare 值处理

Transport Protocol 位于 Flag Octet bits 4..1：
- 0001：RTP；
- 0010：SRTP；
- 其他值：Spare；对应 Protocol Description Entry 应被忽略。

当前枚举保留 0、1、2 和 3..15 的编码空间，结构表示没有丢失 Reserved 值。Spare 值的“忽略整个 Entry”属于协议语义，不应被误做成基础 Codec 的结构解析失败。当前规则/注释已记录忽略语义，但没有把它变成独立的可执行条件；基础 Codec 保留原始值，协议处理层负责忽略 Entry，是合理分层。

#### 5. RTP Header Extension Information

该块固定 2 Octets：
- RTP Header Extension Type：1 Octet；
- RTP Header Extension ID：1 Octet。

当前 Schema 的固定长度和字段顺序正确。Type 00000001 表示 RTP Header Extension for PDU Set Marking；其他值为 Spare，对应 Entry 忽略。

**条件值域风险：** 规范对 ID 的 1..255 约束仅适用于 Header Extension Type 非 Spare 的情况。当前 Schema 在 ID 字段上直接设置 `value_min: 1`、`value_max: 255`，没有表达 Type 条件。若该范围被 Decode 无条件执行，Type 为 Spare 且 ID 为 0 的线缆值可能被错误拒绝；规范要求忽略的是对应 Protocol Description Entry。基础 Codec 应先读取并保留两个原始 Octet。条件有效值域及忽略 Entry 的动作属于上层协议语义。

#### 6. RTP Payload Information List

该 List 结构为：
1. List Length：2 Octets；
2. RTP Payload Information Entry；
3. 以 List Length 界定内容结束。

每个 RTP Payload Information Entry 的结构为：
1. RTP Payload Format：1 Octet；
2. Number of RTP Payload Types：1 Octet；
3. 该数量个 RTP Payload Type Octets。

当前 `R-LENGTH-RTP-PAYLOAD-INFORMATION-LIST`、`R-RTP-PAYLOAD-INFORMATION-LIST-LAYOUT`、`R-RTP-PAYLOAD-INFORMATION-LAYOUT` 与 `R-COUNT-RTP-PAYLOAD-TYPES` 覆盖了嵌套长度、Entry 结构和 Payload Type Count。

**明确的 Schema 约束缺口：** TS 24.501 V19.6.2 表 9.11.4.39.1 NOTE 2 规定，本 Release 的 RTP Payload Information List **shall contain only one RTP Payload Information entry**。当前 Schema 将 `rtp_payload_information` 建模为 repeated，并以 Container End 终止，没有 Count Rule 或 min/max 限制来保证恰好一个 Entry。字段注释虽然记录“only one”，但注释不是机器可执行约束。这是本轮确认的规则覆盖缺口。

**对上一版建议的修正：现有 `NasCountRule` 不能直接承担这个约束。** `NasCountRule` 的 `count_field` 是必填字段，其用途是把线缆中显式编码的 Count 字段绑定到被计数的 repeated list。Protocol Description List 没有独立 Count 字段；它由 2-Octet Length 界定。因此，不能虚构一个 Count 字段，也不能把 `R-COUNT-RTP-PAYLOAD-TYPES` 错用到 List Entry 数量上。

当前 `NasLayoutStep.count_rule_id` 同样表示显式 Count 驱动的重复读取，不是一般的集合基数约束。字段级 `repetition` 只有 NOT_REPEATED / REPEATED_OPTIONAL / REPEATED_REQUIRED，也不能表达恰好一个。

正确结论是：**Schema 规则表达能力存在缺口**。需要在通用 Schema 合同中增加与线缆 Count 无关的重复元素基数约束（例如绑定 list field 的 `min_elements` / `max_elements`，或独立 Cardinality Rule），并在通用 Repeat 构造器中定义 Encode 与 Decode 两个方向的约束。NAS 实例再声明本字段恰好一个。具体表示法应先进入通用设计评审，不能只在 NAS Schema 中临时加一个 NAS 专属规则。保留 Protobuf repeated 结构是合理的。

#### 7. Payload Format 与 Payload Type 的 Spare 语义

RTP Payload Format：
- 00000001：H.264/AVC；
- 00000010：H.265/HEVC；
- 其他值：Spare；对应 RTP Payload Information Entry 应被忽略。

当前枚举保留了完整 8-bit 空间，并标明 Spare 语义，结构覆盖一致。

RTP Payload Type 的线缆字段是 1 Octet。规范有效值为 0..127；128..255 是 Spare，UE 应忽略该值。

**方向语义尚未定义清楚：** 当前 Schema 将字段定义为 8-bit，同时设置 `value_max: 127`。NAS 规范说 128..255 为 Spare，UE 应忽略该值；并不是要求基础结构解码器拒绝整个报文。Schema options 注释将 `value_min/value_max` 定义为字段有效值域，但没有说明它们分别约束 Encode、Decode，还是两者。通用设计虽区分 `ValueAdmissible` 与 `WireAdmissible`，PrimitiveSpec 也包含 range constraints，但当前文档尚未明确单一 range 在两个方向上的消费规则。因此目前不能断言 Runtime 会拒绝，也不能断言它只影响 Encode。必须先补齐方向合同：Encode 的可发送值域为 0..127；Decode 的线缆承载域为 0..255，解码后保留 128..255，由协议语义层按规范忽略该值。

#### 8. IE 在 NAS 消息中的适用性

Protocol Description IE 出现在 PDU SESSION ESTABLISHMENT ACCEPT 与 PDU SESSION MODIFICATION COMMAND。其是否由网络提供，取决于过程/网络决策，而不是由 IE 内部字段推导。

当前两处消息级规则均为 `SEMANTIC_ONLY`，依赖调用方提供的外部过程状态。这与本项目已确定的分层一致：基础 Codec 不需要 Context；它解析 IE 的线缆结构。消息/过程符合性由独立协议语义层处理。

#### 9. 本轮裁决

- Type 6 IE 最小完整长度 6 Octets，对应 Value 最小 3 Octets；当前 Schema 正确。
- Entry Length、QRI、删除/新增/替换语义、Flag Octet 和 HEIPI/PILPI 条件块均有对应规则。
- Transport Protocol、Header Extension Type、Payload Format 的 Spare 值及忽略范围已被记录；基础 Codec 不应把“忽略”变成结构解析失败。
- Header Extension ID 的 1..255 是依赖 Type 非 Spare 的条件值域；当前字段元数据未显式表达该条件，需核查硬约束消费路径。
- **确认缺口：** 当前 Schema 词汇无法机器表达 RTP Payload Information List“恰好一个 Entry”的基数约束；现有 Count Rule 不能复用，因为该 List 没有线缆 Count 字段。
- **通用合同缺口：** `value_min/value_max` 尚未定义 Encode/Decode 方向语义。RTP Payload Type 应允许 Decode 保留完整 8-bit 线缆值，同时将 Encode 可发送值限制为 0..127。
- 消息级 IE 适用性保持 SEMANTIC_ONLY；基础 Codec 无需引入外部 Context。
- 本轮仅更新审计文档；未修改 Schema、Registry、Runtime 或 Rust，也未执行 Codec。以上缺口是静态 Schema 审计发现，不代表已复现运行时失败。


#### 10. 通用元数据合同核查与证据边界

本轮检查了本地固定的 `examples/NAS/nascodec/v1/nas_options.proto`、NAS Registry、通用 `semantic-contracts.md`、`rust-runtime.md` 和仓库阶段约束。

- 当前仓库没有生产 Rust Runtime；Runtime 验证目录明确标记为项目阶段门禁阻断。因此目前没有可供核对的实际 `value_min/value_max` 执行代码，不能把上述风险描述成已复现的运行时缺陷。
- `NasFieldMetadata.value_min/value_max` 的注释仅定义为字段有效值域，没有 Encode/Decode 方向标记或条件表达式。
- `NasCountRule` 的 `count_field` 是必填字段，且 `count_rule_id` 挂在显式 Count 字段上。它不能表达没有线缆 Count 的列表基数限制。
- `NasLayoutStep.count_rule_id` 也服务于按显式 Count 读取 repeated elements；`NasIeRepetition` 无法表达精确基数。
- 通用 PrimitiveSpec 已列出 range/enum constraints，通用正确性定义也区分 Encode 的 ValueAdmissible 与 Decode 的 WireAdmissible；但范围约束的方向消费、Spare 值保留和上层忽略行为仍需在通用合同中明确。

因此本轮结论从“Runtime 可能拒绝”收敛为“**Schema 元数据表达能力和方向语义合同尚未闭合**”。下一步应先在通用设计中补齐 Repeat 基数约束与 Primitive 值域方向语义，再回到 NAS Schema 实例化。没有修改 Schema options、Registry、Runtime 或 Rust。

## 7. 完成标准

满足以下条件时，映射工作才算完成：
- 每个影响线缆格式的 NAS 选项、字段元数据、规则和 Layout Step 都有明确处理状态；
- 833 条规则均被纳入清单，但不假设它们全部可执行；
- 所有外部上下文、委托和不完整情况均按稳定 ID 标识；
- 所有必要的通用构造器和组合场景都有具体 Schema 示例支撑；
- 每个通用扩展都有协议无关的理由；
- 每个 Schema 修改提议都有明确必要性和最小差异说明；
- 映射结果与 architecture.md、schema-contract.md、semantic-contracts.md 和 protocol-roadmap.md 保持一致。

这是设计交付物，不授权启动 Rust 实现。

