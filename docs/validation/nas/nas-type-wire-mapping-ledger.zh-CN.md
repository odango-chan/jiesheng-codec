# NAS TypeExpr / Component / WirePlan 映射台账

**状态：** 首批有源代码依据的代表性映射。不是完整字段清单，也不代表 Runtime 已支持。  
**基线：** 仓库内 NAS Schema 2.4.0、Registry v8、TS 24.501 V19.6.2；DescriptorSet SHA-256 为 `858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca`。  
**目的：** 将类别级映射提案转化为具体、可追溯的实例，再扩展到全部 58 个消息和 177 个 IE 定义。

相关资料：
- [NAS 源映射方案](nas-schema-mapping.zh-CN.md)
- [双平面构造器 Lowering 合同](../../design/generic-codec/semantic-contracts.zh-CN.md#逐构造器-lowering-合同)
- [NAS 盘点表 20：字段合同字典](../../../references/formal-verification/nas-inventory/20.md)
- [NAS 盘点表 34：代表性切片](../../../references/formal-verification/nas-inventory/34.md)
- [NAS Framing 清单](../../../references/formal-verification/nas-inventory/framing.md)

## 1. 台账规则

每一行必须区分四件事：

1. **协议含义：** 规范实际定义的抽象值。
2. **TypeExpr：** 值的结构，与线上位置无关。
3. **Component / Constraint：** 字段身份、Presence、值域、关系、来源和方向相关规则。
4. **WirePlan：** Identifier/Selector 提取、宽度、位/字节序、边界、Cursor/Placement 和终止方式。

不能仅凭 Protobuf 存储类型推断 TypeExpr，也不能从 TypeExpr 推断线缆宽度。Registry 的 readiness 标签也不证明 Runtime 已执行对应规则。

源描述正确性和处理方式是两个独立维度：
- 源正确性：`Verified`、`Defective`、`Unresolved`。
- 处理方式：`Direct`、`Normalize`、`Delegate`、`Generic gap`、`Unsupported`。

Descriptor 能解析，不代表该行就是 `Verified`。必须核对协议条款、源路径和实际解释是否一致。

## 2. 代表性消息和 IE 映射

### 2.1 Registration Request——有序消息与共享 Header Octet

**来源：** TS 24.501 V19.6.2 §8.2.6、表 8.2.6.1.1；`examples/NAS/schema/nas_5gmm.proto:743–860`。该消息声明 7 个 Mandatory IE 和 43 个 Optional IE。Header 中的 `security_header_type` 与 `spare_half_octet` 占用同一个 Octet 的两个半字节。

| 源路径/字段 | 协议含义 | 候选 TypeExpr | Component / Constraint | WirePlan | 判定 |
|---|---|---|---|---|---|
| `RegistrationRequest` | 有序的 5GMM 消息值 | `Sequence(Component*)` | 消息身份、EPD=5GMM、消息类型 0x41、方向 UE→network；稳定 FieldId | 按声明的 encoding order 组合 `SequenceLayout`；消息 Dispatch 独立属于 ProfilePlan | 候选映射；完整字段台账仍未完成 |
| `extended_protocol_discriminator` | 协议族码点 | `Enumerated` | FieldId；允许的 EPD 值域 | Header 位置的单 Octet PrimitiveEncoding | 需依据 TS §9.2 核对 |
| `security_header_type` | 安全 Header 类型码点 | `Enumerated` | 四位值域；普通明文 NAS 消息具有相应值约束 | Octet 2、MSB 坐标 4 的四位字段 | 需核对码点和值域中的 Reserved 处理 |
| `spare_half_octet` | 必须编码为零的 Reserved 位 | 无需公开值 TypeExpr；作为所属 Component 的固定/Reserved 约束 | 固定值 0；来源 TS §9.5 | Octet 2、MSB 坐标 8 的四位固定区域；与 SecurityHeaderType 不重叠 | 不能建模成可任意赋值的普通整数 |
| `message_type` | NAS 消息选择码点 | `Enumerated` | FieldId；Registration Request 的值为 0x41 | 单 Octet PrimitiveEncoding；提取后用于 ProfilePlan Dispatch | 需核对 Profile Registry 中的 Selector 唯一性 |
| `requested_t3512_value` | 可选定时器 IE | TypeExpr 应依据声明的 `GprsTimer3` 定义确定；检查该定义前不能假设它是标量 | Optional Component；IEI 0x3B；TLV；一字节 Length；条件规则 `R-REGREQ-REQUESTED-T3512-VALUE` | Optional IE Dispatch + TLV Region；按声明的消息内事实求值条件 | 源路径和条件引用已确定；抽象类型及条件真值表仍需逐条款闭合 |

**重要区分：** 两个 Header 半字节是不同的逻辑字段，但共享同一个物理 Octet。TypeExpr 分类不决定位位置。Spare 字段是 Wire 约束，不是用户可控制的整数。

### 2.2 QoS Rule——有界列表、由 Operation 选择的 Choice 和 Trailer Placement

**来源：** TS 24.501 V19.6.2 §9.11.4.13、图 9.11.4.13.2；`nas_5gsm_ies.proto:1020–1110`；`nas_rules.proto:518–584` 和 `1850–1915`。

| 源路径/字段 | 协议含义 | 候选 TypeExpr | Component / Constraint | WirePlan | 判定 |
|---|---|---|---|---|---|
| `QosRule` | 一条 QoS Rule 的值 | `Sequence(Component*)` | Rule ID、Length、Operation、DQR、Filter Count、Variant List 和 Trailer 字段 | `SequenceLayout`，组合有界子 Region 和 Block 后 Placement | 候选映射；复杂组合代表实例 |
| `qos_rule_identifier` | QoS Rule 标识 | 根据规范码点语义决定使用 `Integer` 或 `Enumerated` | 源元数据值域 0..255；说明指出 0 表示未分配，1..255 为已分配标识 | 单 Octet PrimitiveEncoding | 数值与枚举的分类仍需语义决策 |
| `length_of_qos_rule` | Length 字段之后的字节数 | 不产生新 TypeExpr；属于定界参数字段 | 派生值；规则 `R-LENGTH-QOSRULE` | 两字节 Length Determinant；Region 限定后续内容；根据源定义不包含 Length 字段自身 | 核对边界及 16-bit 物理上限和 Owner 冲突 |
| `rule_operation_code` | Operation 选择器 | `Enumerated` | 三位值域；Reserved Operation 按 TS 处理 | Octet 4 的三个位；同时作为 Packet Filter Choice 的 Selector 来源 | 核对合法码点和 Reserved 的 Fail-closed 行为 |
| `dqr` | DQR 布尔标志 | `Boolean` | 一位 Component | 与其他字段共享 Operation Octet | 共享 Octet 所有权必须互斥 |
| `number_of_packet_filters` | Packet Filter 数量 | `Integer` | 0..15；由所选 Operation/List 派生；规则 `R-COUNT-QOSRULE-PACKET-FILTERS` | 同一 Octet 的四个位；需要 Count/List 一致性 | Operation 分支未确定前，不能直接将 Count 等同于列表 Cardinality |
| `packet_filter_list` oneof | 根据 Operation 表示 Identifier、完整 Filter 或不带 List | `Choice(Alternative*)`；缺席由 Component Presence 表示，不虚构空分支 | Selector 来源为兄弟字段 `rule_operation_code`；条件规则 `R-QOSRULE-PACKET-FILTER-LIST-VARIANT` | `ChoiceLayout` 选择分支；各分支子计划具有精确边界 | Selector 映射有源依据；仍需完成分支真值表及无 List 情况的 Encode/Decode 矩阵 |
| `qos_rule_precedence`、`segregation`、`qos_flow_identifier` | 位于变长 Packet Filter Block 之后的 Trailer 值 | 根据各字段协议定义，分别决定 Integer/Boolean/Enumerated | Segment 到 FieldId 映射；QFI 和 Segregation 共享第二个 Trailer Octet | 以 `packet_filter_list` 为 Anchor 的 `Placement(TRAILER_AFTER_BLOCK)`；两个有序 Segment | Placement 源定义存在；Operation 分支及 Skip/Callback 行为仍需专门反例 |

源 Placement 规则 `R-QOSRULE-TRAILER-OCTETS` 声明了 `packet_filter_list` 之后的两个有序 Segment：先 Precedence，再 Segregation 和 QFI。这不是通用绝对偏移操作符，而是有界、相对 Anchor 的 Trailer 计划。

### 2.3 Service-level-AA Container / Parameter——重复值、嵌入式 IEI 和 0/1/2 字节 Length

**来源：** TS 24.501 V19.6.2 §9.11.2.10、表 9.11.2.10.1；`nas_5gsm_ies.proto:2530–2655`；`nas_rules.proto:130–194`。

| 源路径/字段 | 协议含义 | 候选 TypeExpr | Component / Constraint | WirePlan | 判定 |
|---|---|---|---|---|---|
| `ServiceLevelAaContainer` | 有序 Parameter 容器 | `parameters` 的值为 `SequenceOf(ServiceLevelAaParameter)`；只有协议确实要求不透明暴露时，外层 Container 才考虑 OctetString 表示 | Repeated Component；规则 `R-SERVICE-LEVEL-AA-PARAMETER-LAYOUT`；Pairing Consistency 规则 | 由外层 IE Length 限定 Region；`SequenceOfLayout(CONTAINER_END)` | 候选映射；需核对父 IE 合同和 Container 终点 |
| `parameters[]` | 重复 Parameter 项 | `SequenceOf(ServiceLevelAaParameter)` | 有序实例、InstancePath/索引；Consistency 规则 `R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING` | 重复执行 Entry 计划，直到 Container End | 不虚构 Count；此规则没有独立 Count Determinant |
| `parameter_type` | 嵌入式 IEI / Parameter Selector | 如果规范定义为有限码点集合，则使用 `Enumerated` | Selector 值域和 oneof Alternative 映射 | 单 Octet Selector；同时决定 Value 分支和 Length Width | 核对完整枚举域及 Unknown Selector 策略 |
| `length` | 根据 Parameter Type 决定是否出现的可选 Length Determinant | 不产生 TypeExpr 构造器；属于定界元数据 | 派生值；Presence 和宽度由 `R-SERVICE-LEVEL-AA-PARAMETER-LENGTH-WIDTH` 控制 | 0x0A 为 0 字节；0x10/20/30/40/50 为 1 字节；0x70 为 2 字节 | Registry 中存在精确分支；仍需验证默认分支完整性和匹配唯一性 |
| `value` oneof | Parameter 对应的负载分支 | `Choice(Alternative*)` | 每个 Alternative 由 `parameter_type` 选择；具有分支约束 | Selector 后执行 `ChoiceLayout`；Value 定界取决于对应 Length Width 分支 | 逐个依据各 IE 定义核对 Alternative 的 TypeExpr |
| Type 0x0A 半字节 Value | Type 1 值与 Selector Octet 共享 | 被选 IE 的 Value TypeExpr 保持原定义；不自动变成 BitString | Selector 和 Value 之间显式共享 Octet 所有权 | Length Determinant 宽度为零；低半字节在 Selector Octet 中定位 | 必须保持共享 Octet Mask 和精确 Cursor 消费 |
| `UnknownServiceLevelAaParameter.contents` | 未知嵌入式 Parameter 的字节 | `OctetString` | Delegate/Retention 来源；规则 `R-DELEGATED-UNKNOWN-SERVICE-LEVEL-AA-PARAM` | 使用所选 Length 有界截取字节 | 该显式 Unknown Value Fallback 不证明通用 DELEGATE Layout Step 可执行 |

**重要：** Type 0x0A 没有独立 Length Octet。Value 与 Parameter Type Octet 共享。零宽度 Determinant 是 WirePlan 事实，不改变抽象 Value 类型。

### 2.4 NAS Framing 清单——外层格式属于 WirePlan，不属于抽象类型

669 条 Framing 记录包含真实消息字段出现项，以及 V、V-1、V-3、TV、LV、TLV、LV-E 和 TLV-E 外框。它们不是 TypeExpr 构造器。每个出现项都必须映射到：

- 该 Value 已有的 TypeExpr；
- 记录 IE 身份、Presence、约束和来源的 Component；
- 描述 IEI/类似 Tag 的 Selector、Length 宽度、测量区域和精确父边界包含关系的 WirePlan。

NAS IEI 与 BER Tag 不可互换。外观上存在相似的封装，不代表 Identifier 或 Length 语义相同。

## 3. 跨字段的源模型映射决策

| 源概念 | Type 平面 | Component / Constraint 平面 | Wire 平面 | 不得混淆 |
|---|---|---|---|---|
| Protobuf scalar | 按规范语义选择 Integer / Enumerated / Boolean 等 | Carrier 值域和方向可接受值域 | 宽度、位映射和字节序 | Protobuf 类型与协议抽象类型 |
| Protobuf bytes | OctetString；只有源语义明确时才使用结构类型 | SIZE 和保留策略 | 有界 Octet 区域 | bytes 存储与 Opaque/Delegate 语义 |
| Protobuf message | Sequence / Choice / SequenceOf / TypeRef | 子身份和词法 Scope | 对应 Layout / Region / Placement | 每个 message 都是 Sequence |
| Optional / Conditional | 子 TypeExpr 不变 | PresenceSpec 和独立 Encode/Decode 谓词 | 父布局决定包含/跳过 | Presence 与消费字节的节点 |
| Repeated | 值确为有序集合时使用 SequenceOf | Cardinality 和实例身份 | 终止、进展和限制 | 列表基数与线缆终止方式 |
| Length / Count | 子 TypeExpr 不变 | 类型化 Determinant 引用和值约束 | Region / SequenceOfLayout 终止 | Length、SIZE、Count |
| Placement | 不产生新的抽象值类型 | Segment 到 Component 映射和所有权 | 定位/相对 Anchor 的 WirePlan | 抽象顺序与物理偏移 |
| Dispatch | 不产生消息值 TypeExpr | Profile/Message Selector 身份 | ProfilePlan.DispatchTable | 顶层路由与值级 Choice |
| Delegation | 已知时使用声明的值类型 | 接口、来源和方向 | 有界 Delegate 或 OpaqueBytes | 不透明保留与调用其他 Codec |

## 4. 首批完成状态

| 工作单元 | 当前证据 | 状态 |
|---|---|---|
| Registration Request 代表切片 | 固定源代码行、TS 条款、盘点表 34、共享 Header 和 T3512 条件引用 | PARTIAL——仅覆盖选定字段 |
| QoS Rule 代表切片 | 固定源代码和规则、Length/Count/Choice/Placement 引用、盘点表 34/50 | PARTIAL——复杂分支和边界矩阵仍待完成 |
| Service-level-AA 代表切片 | 固定源代码、精确 Length Width 分支、重复 Layout 和 Consistency 规则 | PARTIAL——所有 Value Alternative 和协议条款仍需逐分支核对 |
| 669 条 Framing 出现项 | 已有带源路径和外框推导的 Framing 清单 | INVENTORIED——尚未逐行关联 TypeExpr/Component/Constraint/WirePlan |
| 177 个 IE 定义 | 已有 Descriptor 快照和盘点表 | INVENTORIED——不是完整的协议语义 TypeExpr 映射 |
| 833 条 Registry 规则 | 已有 Registry 和审计清单 | INVENTORIED——不是完整的源到模型执行台账 |
| 258 条 SEMANTIC_ONLY 条件 | 已有汇总审计 | 仍需按外部事实命名空间、Scope 和上层消费者逐条分类 |
| 114 条 DELEGATED 规则 | 已有聚合 readiness 和源定义 | 仍需逐条记录精确边界、值域和委托责任方 |
| 10 条 PLACEMENT 规则 | 已有 Placement 全量盘点 | 仍需逐条映射 Anchor/Segment 到 Component 和 WirePlan，并保留已知缺口 |
| 3 条 INCOMPLETE 规则 | 映射方案中已有准确 Rule ID | 仍需保持受影响源路径和 Profile 阻断范围的闭合，明确标为 Unsupported/Unresolved |

## 5. 下一轮扩展顺序

不要一次性无差别填完 177 个 IE 定义。按源依赖和语义风险扩展：

1. 完成 Registration Request 全部字段/IE 出现项关联，包括消息级 Selector、7 个 Mandatory 字段、43 个 Optional 字段，以及每条 Condition 的 readiness。
2. 完成 QoS Rule 的 Operation × oneof × Count × Length × Trailer 矩阵。必须覆盖无 List 和 Trailer 缺席情况。
3. 完成 Service-level-AA 的 Parameter Type × Length Width × oneof Alternative 矩阵，包括 0x0A 共享 Octet 和 Unknown Value Fallback。
4. 将全部 10 条 Placement 规则关联到具体 Anchor/Segment Component 路径。
5. 按外部事实命名空间和协议过程枚举全部 258 条 SEMANTIC_ONLY 条件。它们继续排除在基础结构 Codec 执行之外。
6. 按精确边界和责任方枚举全部 114 条 DELEGATED 规则。不能把 DELEGATED readiness 等同于通用 Delegate 可执行。
7. 使用相同的行结构扩展到剩余 58 个消息和 177 个 IE 定义。
8. 最后依据 NAS 完整性评审 TypeExpr 和 WirePlan 通用语法是否充分。

本台账是设计工件。不授权启动 Rust 正式实现、修改 Schema、调整 Registry 字段号或实施形式化证明。
