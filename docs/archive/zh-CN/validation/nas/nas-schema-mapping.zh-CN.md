# 现有 NAS Schema 映射方案

[当前证明义务](../../../../engineering/verification/traceability/TRACEABILITY.md#assurance-map) · A4-NAS-003 · A4-NAS-004 · A4-NAS-005 · A4-NAS-008 · A4-NAS-009 · A4-NAS-010

[通用语法、转换与证明方案](../../design/generic-codec/grammar-coverage.zh-CN.md)

**状态。** [#7 最终支持范围](#phase3-exit)已评审。完整协议符合性另验。  
**本地基线：** `examples/NAS/`，复制自来源提交 73b5a7cba27c92217933cec87d414cf408812888  
**目的：** 在尽量减少源 Schema 修改的前提下，使用现有 NAS Schema 验证通用 Codec 设计。

[外框与转换规则](nas-framing.zh-CN.md) · [形式化验证中间盘点表](inventory/README.zh-CN.md)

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

该包还记录了 3 条 INCOMPLETE 规则和 258 条 SEMANTIC_ONLY 条件。后者是更高层协议适用性元数据，不是基础结构 Codec 的调用方输入，也不是线缆布局前置条件；详见 [Registry v8 条件审计](semantic-only-condition-audit.zh-CN.md)。完整 NAS 二进制 Decode/Encode Runtime 尚未实现。rights_status 仍为 review-required。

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
| PLACEMENT | C2 + C3 / 掩码 | 能否表达锚点、分段顺序、共享八位组和精确边界？ |
| LENGTH_WIDTH | Primitive / Length | 长度宽度选择和依赖判别字段的分支能否表达为类型化参数？ |
| ALTERNATE_IEI | Choice / Dispatch | 主、备用线缆选择值能否表达，而不在核心引擎中增加 IEI 专用分支？ |
| COUNT | Count / Repeat | 计数来源、分支选择和列表关联能否通用表达？ |
| LENGTH_DERIVATION | Length / BoundedRegion | 被测量区域、起点、包含规则和条件推导能否表达？ |
| CONSISTENCY | Value constraints / cross-field relations | 这是通用关系合同、Load 约束，还是 Decode/Encode 校验规则？ |
| DELEGATED_STRUCTURE | Delegate / OpaqueBytes / BoundedRegion | 交接边界是否精确？能否保留字节而不声称理解内部语义？ |

该表是映射工作清单。“通用设计领域”一列同时列出 CoreSyntax 构造器和语义子特征。Length、Count、Condition、Scope 不构成 C1–C11 之外的顶层构造器；其表达方式以 [semantic-contracts.zh-CN.md](../../design/schema/semantic-contracts.zh-CN.md) 为准。该表不表示 Jiesheng 已经支持这些构造器。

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

当前完整 Schema 在全量注册表中记录了 3 条 INCOMPLETE 规则，以及 258 条 SEMANTIC_ONLY 协议适用性条件。它们是类型化的高层元数据，不是 258 个需要调用方传入的 Context 值。准确范围及其不参与线缆布局的证据见 [semantic-only-condition-audit.zh-CN.md](semantic-only-condition-audit.zh-CN.md)。三条 INCOMPLETE 规则的准确 ID 和受影响消息/字段路径另见 [incomplete-rule-impact-audit.zh-CN.md](incomplete-rule-impact-audit.zh-CN.md)。不能根据汇总数量推断整条消息是否支持。

## 4.1 NAS 优先审计——第一轮证据盘点

**结论：部分清单已核实，尚未完成逐字段审计。** 本轮检查了固定版本的 NAS 选项合同、内嵌 Registry v8、现有 Framing 清单和上述映射方案。目标是确认源模型已经声明了什么，以及通用设计需要提供哪些语义。本轮不能证明 Runtime 能正确执行这些规则。

### 4.1.1 已复核的源计数

`examples/NAS/schema/nas_rules.proto` 中的 Registry v8 包含 833 条规则。对固定文件中的结构化 `kind` 字段计数如下：

| 规则类型 | 数量 | 通用语义候选 | 第一轮判定 |
|---|---:|---|---|
| CONDITIONAL | 380 | Presence + Condition + 类型化事实/依赖查询 | 122 条可执行；258 条作为 SEMANTIC_ONLY 元数据保留，但基础结构 Codec 不执行 |
| ELEMENT_LAYOUT | 205 | Sequence + 有界区域 + Choice + Repeat + Delegate | 候选为 Normalize；必须明确每个步骤序列和终止模式的 Plan 合同 |
| DELEGATED_STRUCTURE | 115 | 有界 Delegate / OpaqueBytes | 113 条标记为 DELEGATED 且 boundary_known=true；2 条为 INCOMPLETE 且 boundary_known=false。边界已知不等于内部内容已验证 |
| LENGTH_DERIVATION | 82 | Length + 被测量区域 + 起点/包含策略 | 候选为 Normalize；必须明确长度起点、包含字节、单位、宽度和父边界 |
| COUNT | 28 | Count + Repeat | 候选为 Normalize；必须明确计数来源和列表关联 |
| PLACEMENT | 10 | C1–C4、C6 | #7 核实各实例归属划分 |
| ALTERNATE_IEI | 8 | Dispatch 别名/选择器规范化 | 候选为 Normalize；必须同时定义接收选择和 Encode 主选择器 |
| LENGTH_WIDTH | 3 | 长度宽度选择 | 候选为 Normalize；必须明确选择器、方向、默认值和缺失分支行为 |
| CONSISTENCY | 2 | 跨字段关系/值约束 | 归属尚未确定：Load、Encode、Decode 还是更高层语义校验 |

以上是源 Registry 计数，不是通用构造器数量，也不是 Runtime 支持数量。九类计数之和为 833。三条 INCOMPLETE 规则的准确 ID 是：

- `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`
- `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`
- `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`

它们的准确消息/字段路径和条件影响范围已记录在 [INCOMPLETE 规则影响审计](incomplete-rule-impact-audit.zh-CN.md)。三条规则都不意味着整条 NAS 消息无条件失败。

固定 Registry 中有 258 条 SEMANTIC_ONLY 条件规则。每条规则有一个 Binding，且至少包含一个外部 Context Flag。它们描述更高层协议适用性，不定义线缆封装。基础结构 Codec 保留其类型化元数据，但不执行这些条件。准确数量、Scope/Relation 分布、Context Key 清单和线缆布局交叉检查见 [semantic-only-condition-audit.zh-CN.md](semantic-only-condition-audit.zh-CN.md) 及其 CSV 清单。

### 4.1.2 NAS 线上封装已经比 BER TLV 更丰富

669 条记录实际出现九种外框形态。清单还列出出现次数为零的 T。

| NAS 格式 | 记录数 | 核心线上行为 | 抽象语义候选 |
|---|---:|---|---|
| T | 当前记录清单中为 0 | 仅标识符出现 | Dispatch/Presence；没有值负载 |
| V-1 | 102 | 两个字段共享一个 Octet，通过位所有权选择半字节 | 位字段序列 / 共享掩码 |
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
| Optional IE | O | 按标签分派。缺失时消费 0 字节。 | 单独保留发送条件。 |
| Conditional IE | C | 按实际标签识别出现情况，另查静态条件的适用范围。 | 保留条件的方向和来源。 |
| 重复 IE/列表 | 类似 SequenceOf 的重复结构，但不必然等同 ASN.1 SEQUENCE OF | 按 Count、Marker 或父区域结束终止；检查进度并保留顺序 | 候选映射；各终止模式需要独立合同 |
| V / TV / 共享半字节 | BitString / 定宽标量 | 绝对位坐标、MSB 约定、共享 Octet 所有权 | 各实际使用点由 #7 核验 |
| TLV / TLV-E / LV / LV-E | 长度限定字段 | 前缀宽度、大端解释、测量内容和父边界包含关系 | 已有 Framing 示例；通用 Length/BoundedRegion 合同仍为提案 |
| Alternate IEI | 选择器别名 / Dispatch 规范化 | Decode 接受声明的备用标识；Encode 输出规定的主标识 | Registry 中有 8 条规则；需明确按消息限定的别名行为 |
| Placement 分段/Trailer | 布局元数据，不是 ASN.1 类型构造器 | Anchor 解析、分段顺序、所有权、空洞、重叠和精确结束位置 | 10 条规则，#7 逐位置应用 RC1 §4.8 |
| Delegated Payload | OpaqueBytes 或有界 Delegate | 精确交接区域、保留策略、委托方是否必须消费全部字节 | 113 条源声明边界已知规则，2 条不完整规则；不能声称内部语义已验证 |
| 未知 Optional IE | 未知扩展/不透明字段，前提是协议合同允许 | 按需保留字节、顺序、身份/选择器，否则明确拒绝 | 必须逐消息/Profile 追踪；不能仅靠通用 Unknown 字段推断 |
| 安全保护 NAS Envelope | Envelope + 有界不透明负载 | 区分外层 Header/Sequence Number/安全字段与负载边界 | 已有源元数据；受保护负载解释属于独立层 |

“Choice-like”描述的是抽象值层面的关系，不代表 NAS 使用 ASN.1 CHOICE Tagging。NAS Discriminator 可能来自线上 Octet、兄弟字段、祖先字段或嵌入式 IEI。这些是同一类广义分支选择语义对应的不同 Wire Plan。

#### 消息表的 Presence 与实际出现情况

[TS 24.007 V19.3.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.03.00_60/ts_124007v190300p.pdf#page=117) 定义 M、C、O。[TS 24.501 V19.6.2 §8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=780) 沿用这三类。按[NAS 外框](nas-framing.zh-CN.md) 保留原表分类。每个使用位置只声明一次。写法可以简化，但必须能唯一还原分类。

- **M · Mandatory**。发送方必须携带。接收方发现缺失时诊断必选 IE 缺失。
- **C · Conditional**。分别记录发送条件和接收方仅凭本消息可判断的静态条件。接收方可据此诊断缺失或意外出现。两类静态条件分别取证，不能预设互为取反。
- **O · Optional**。协议过程仍可要求发送方携带。接收方不能仅凭出现或缺失诊断上述存在性错误。字段出现后仍须按其格式识别边界。

协议诊断与后续过程动作分开处理。保留 `NECESSARY_ONLY` 等源关系，不引入另一组 Presence 名称。见[条件关系 §6.1](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.zh-CN.md)。

#### 固定副本的交叉核对

从 [5GMM](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto) 和 [5GSM](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto) 的 58 个顶层消息中选取带 `wire_role` 的字段。排除仅供解码留证的字段和辅助类型。按 `presence` 分组，用字段的 `condition_rule_id` 关联 [Registry v8](../../../../../tests/fixtures/upstream/NAS/schema/nas_rules.proto) 的 `readiness`。下表按字段出现位置计数。无直接引用仍可能受其他规则约束。

| Presence | 无直接引用 | EXECUTABLE | SEMANTIC_ONLY | 合计 |
|---|---:|---:|---:|---:|
| M | 304 | 0 | 0 | 304 |
| C | 0 | 3 | 0 | 3 |
| O | 77 | 27 | 258 | 362 |
| 合计 | 381 | 30 | 258 | 669 |

362 个 O 和 3 个 C 都使用 Protobuf `optional` 和 `NAS_WIRE_ROLE_OPTIONAL_IE`。若将有条件引用的字段全部标成 C，会误改 285 个 O。统计覆盖源声明，尚未逐行核准全部条款。

| 条款与实例 | 应保留的判断 | 反例或待核项 |
|---|---|---|
| §8.2.1 表 8.2.1.1.1，ABBA 与 RAND | ABBA 为 M，按 LV 读取。RAND 为 O，按 TV 的 IEI `0x21` 和 16 字节值识别。§8.2.1.2 的 5G AKA 条件为过程元数据。 | 缺 RAND 时不索要认证状态。遇到截断的 RAND 时，不能把它当作从未出现而跳过边界检查。 |
| §§8.2.10.2、8.2.11.2、8.2.30.5，PDU session ID | UL NAS TRANSPORT、DL NAS TRANSPORT 和 CONTROL PLANE SERVICE REQUEST 均为 C，TV 的 IEI 为 `0x12`。前两处的触发条件为 N1 SM 或 CIoT，第三处为 CIoT。 | 三条源绑定均为 `BOTH` 和 `BICONDITIONAL`。所引发送条款只支持正向要求。反向禁止和接收诊断仍需独立依据，标记为 Unresolved。 |
| §9.11.4.13 表 9.11.4.13.1，QoS Rule 尾部 | 这是 IE 内部布局。先按规则长度限定范围，再按操作和数量读完过滤器。新建要求 Precedence 与 QFI，删除禁止两者。 | 操作码 6 和删除的过滤器数量都为零。不能仅凭零数量决定尾部。修改操作的源等价关系仍待核对，禁止越过本条规则读取。 |

本次只核对映射。保留固定副本和未决项。

#### M、C、O 字段写法候选

用三个[自定义字段选项](https://protobuf.dev/programming-guides/proto2/#customoptions)共用一个值类型。选项名记录原表的 Presence 列，值记录编码格式和可选的规则引用。Protobuf 的 `optional` 仍描述对象的存在性。[选项语法](https://protobuf.dev/reference/protobuf/proto3-spec/)要求赋值。无引用时可简写为 `[(nas.O).tv = 0x21]`。RAND 需要保留下例中的引用。

这个独立示例覆盖五种格式。空 IE 类型、字段号和扩展号仅用于试验，未预留正式编号。将 `PROTO_INCLUDE` 指向包含 `google/protobuf/descriptor.proto` 的目录。

`opts.proto`

```protobuf
syntax = "proto3";
package nas;
import "google/protobuf/descriptor.proto";
message Format {
  optional bool v = 1;
  optional bool lv = 2;
  optional uint32 tv = 3;
  optional uint32 tlv = 4;
  optional uint32 tlv_e = 5;
  string condition_ref = 6;
}
extend google.protobuf.FieldOptions {
  Format M = 58001;
  Format C = 58002;
  Format O = 58003;
}
```

`demo.proto`

```protobuf
syntax = "proto3";
package demo;
import "opts.proto";
message Abba {}
message Rand {}
message PduSessionIdentity2 {}
message AuthenticationRequest {
  Abba abba = 3 [(nas.M).lv = true];
  optional Rand rand = 4 [(nas.O) = {
    tv: 0x21
    condition_ref: "R-AUTHREQ-AUTHENTICATION-PARAMETER-RAND"
  }];
}
message UlNasTransport {
  optional PduSessionIdentity2 pdu_session_id = 11 [(nas.C) = {
    tv: 0x12
    condition_ref: "R-ULNASTRANSPORT-PDU-SESSION-ID"
  }];
}
```

```sh
protoc -I. -I"$PROTO_INCLUDE" --include_imports --descriptor_set_out=full.pb --python_out=. opts.proto demo.proto
protoc -I. -I"$PROTO_INCLUDE" --decode=google.protobuf.FileDescriptorSet opts.proto < full.pb
```

使用 `libprotoc 37.0` 编译并回读 Descriptor，保留了 M/LV、O/TV（33）、C/TV（18）和两条引用。裸写 `[(nas.M)]` 编译失败。同一字段同时写 M 和 O 却能通过编译。另一次试验在 `Format` 内使用 `oneof`，分开给 `(nas.O).tv` 和 `(nas.O).tlv` 赋值，Descriptor 只留下后者。独立的 `optional` 成员能保留两者，便于拒绝冲突。

对每个有分类的 IE 应用 [NAS 外框](nas-framing.zh-CN.md)。M/C/O 三选一，格式也只能选一个。V 和 LV 必须为 true。标签是否填写与取值是否合法分别检查。C 需要可解析的条件引用，O 也可以保留引用。解析出引用后仍需单独判断能否执行。

独立的 Descriptor 检查符合全部 13 项预期。6 种形态通过，其中显式零标签仅用于测试存在性。7 种形态被检查器拒绝，包括没有分类、多个分类、空格式、假值标记、同一字面量写两种格式、分开写两种格式、C 缺少引用。试验只检查了引用的形式，未验证 Registry 解析、IE 合法性和生产 Load。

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
| NAS-GAP-03 | Wire-executable 条件与 SEMANTIC_ONLY 适用性元数据 | 定义 Load 校验和无损保留；基础 Codec 不要求调用方 Context；更高层过程校验独立处理 |
| NAS-GAP-04 | 多种 Length 格式和起点 | 定义测量区域、前缀包含规则、起点、单位、宽度选择、溢出检查和父边界包含关系 |
| NAS-GAP-05 | Count/Marker/End 重复 | 定义终止模式、进度、空元素策略、计数一致性和尾部处理 |
| NAS-GAP-06 | Placement 和 Trailer | 按 RC1 有序布局合同逐位置核验 |
| NAS-GAP-07 | 未知/备用 IE 处理 | 定义各 Profile 的接收范围、保留策略、顺序和 Encode 选择器策略 |
| NAS-GAP-08 | Delegated Payload | 定义精确交接边界、保留策略、委托合同和全量消费/剩余数据策略 |
| NAS-GAP-09 | Consistency Rule | 决定哪些关系属于 Load 静态检查、Encode/Decode 结构检查或高层协议校验 |
| NAS-GAP-10 | Incomplete Rule | 对受影响消息/字段 Fail Closed；不能猜测布局，也不能声称完整 Profile 支持 |

#### NAS-GAP-05 和 NAS-GAP-06 的终止条件与尾字段顺序

在 [Registry v8](../../../../../tests/fixtures/upstream/NAS/schema/nas_rules.proto) 的每个布局内按声明顺序展开嵌套步骤。被引用的布局只在自身定义处计数。205 个布局共 905 步，用到九种声明中的七种。见[步骤清单](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.zh-CN.md)。80 处重复中，53 处按 `CONTAINER_END` 终止，26 处按 `ELEMENT_COUNT` 终止，1 处按 `NEXT_MARKER` 终止。

- 按容器结束的重复中，只有 `ExtendedCagInformationListEntry.cag_ids` 在同一展开布局内还有后续非 END 步骤。当 `lci=1` 且 `caili=1` 时，第一段列表要受 `length_of_cag_id_list` 限制。若使用整个条目的终点，就会吞掉下一段长度和列表。该长度字段出现时，将零长度作为反例测试。
- `R-EPCO-CONTAINER-LAYOUT` 在元素边界前瞻两个字节，检查八种标记。遇到 `0x0023` 等匹配值时停在标记之前，由 `additional_parameters` 消费一次。还需测试只剩一个字节时不会越过父边界。

十条 Placement 都使用 `TRAILER_AFTER_BLOCK`。在所属类型内解析锚点，得到八个字段和两个 oneof。按分段顺序核对目标与字段对同一 Placement 的反向引用，24 个分段和 27 个目标字段全部对应。若有对应布局，再把有序目标列表与布局字段步骤的后缀比较。

| 所属类型 | 锚点 | 分段数 | 字段数 | 后缀匹配的布局 |
|---|---|---:|---:|---|
| `QosRule` | `packet_filter_list` | 2 | 3 | `R-QOSRULE-LAYOUT` |
| `CipheringDataSet` | `c0` | 8 | 10 | `R-5GMM-CIPHERING-DATA-SET-LAYOUT` |
| `LadnInformationEntry` | `dnn_value` | 2 | 2 | `R-5GMM-LADN-INFORMATION-ENTRY-LAYOUT` |
| `NssrgValuesForSnssai` | `snssai` | 1 | 1 | `R-5GMM-NSSRG-VALUES-FOR-SNSSAI-ELEMENT` |
| `ExtendedCagInformationListEntry` | `cag_ids` | 2 | 2 | `R-5GMM-EXT-CAG-ENTRY-ELEMENT` |
| `NsagEntry` | `snssai_list` | 2 | 2 | `R-5GMM-NSAG-ENTRY-ELEMENT` |
| `ExtendedLadnEntry` | `dnn_value` | 4 | 4 | `R-5GMM-EXT-LADN-ENTRY-ELEMENT` |
| `OnDemandNssaiInformation` | `on_demand_snssai` | 1 | 1 | `R-ON-DEMAND-NSSAI-INFORMATION-LAYOUT` |
| `PduAddress` | `pdu_address_information` | 1 | 1 | — |
| `ProtocolDescriptionEntry` | `rtp_header_extension_information` | 1 | 1 | `R-PROTOCOL-DESCRIPTION-ENTRY-LAYOUT` |

九个类型的字段顺序匹配，涉及 23 个分段、26 个字段。本轮只检查结构。游标只能由一处推进。删除任何 Placement 前，还要逐分支核对生效路径、边界、位掩码、空洞、重叠、最终游标和失败行为。

#### PduAddress 的取值约束与宽度缺口

**候选。** [5GSM 的两个使用位置](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto)均为 O、TLV，IEI 为 `0x29`。以下检查只在选中该 IE 后执行。[类型定义](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto)给出各分支宽度。位置与方向约束见 TS 24.501 V19.6.2 表 8.3.1.1.1、8.3.2.1.1 和 9.11.4.10.1。

单位为字节，从**值部分**首字节起按零计数，排除标签和长度。用 `T` 表示第 3 至 1 位，`S` 表示第 4 位，`W` 表示所选分支宽度。第 8 至 5 位是备用位，发送时写零。可选地址起点为 `1 + W`。已知字段占 `1 + W + 16 × S` 字节。完整 TLV 再加两个字节。

| T | 分支及线上顺序 | W | 请求，S=0 | 接受，S=0 | 接受，S=1 |
|---|---|---:|---:|---:|---:|
| 1 | IPv4 | 4 | — | 5 | 21 |
| 2 | IPv6 接口标识 | 8 | 9 | 9 | 25 |
| 3 | IPv6 接口标识后接 IPv4 | 12 | — | 13 | 29 |

请求中的 `suggested_interface_identifier` 值长固定为 9 字节。UE 发往网络时要求 `S=0`。接受消息中的 `pdu_address` 值长范围为 5–29 字节。表格只列候选结构尺寸。过程适用性、外部状态、保留选择值及额外接收字节的处理均不在此矩阵内。

**反例。** 在请求中取 `29 09 02 01 02 03 04 05 06 07 08`，再把 TLV 偏移 2 的 `02` 改为 `0A`。第二组将 S 置位，却没有尾地址。v8 规则 `R-PDU-ADDRESS-SMF-LINK-LOCAL-PRESENCE` 判断 `存在 ⇔ (S=1 且方向非上行)`。第二组的等式两侧均为假，单靠该绑定无法发现禁止的置位。

候选源合同分别表达三个判断。

1. 单独约束标志位。即使地址缺失也要求 `上行 ⇒ S=0`。方向来自所属消息。方向未知时不能推定下行。
2. 在允许的路径上按标志位选择尾部。为 `smf_ipv6_link_local_address` 明确声明 16 字节的类型化宽度。当前字段与 Placement 都未提供该宽度。起点取所选分支的终点，不能用父区域终点减 16 倒推。
3. Encode 在输出前核对标志、所选分支、宽度和使用位置。Decode 每次读取都受 TLV 边界限制，不能借用下一个 IE 的字节。区分禁止置位和数据截断，接收方后续过程另行判断。

**独立检查。** 枚举两个使用位置、八种 T、两种 S、尾部有无和声明值长 0–31。共 2,048 组，单列 1,280 组保留选择值。对其余 768 组，假设尾部存在时为 16 字节，并要求已知字段恰好填满。将表格与两个位置的长度范围、三种类型宽度及 v8 绑定比较。有七种共同满足的形态。在这些假设下，v8 绑定额外放过一组。补上独立标志约束后差异消失。这里验证了表达式，尚未运行实际解码器。

#### 其余九条 Placement 的逐项依据

**候选。** 按 [有序段合同](../../design/schema/semantic-contracts.zh-CN.md#placement-invariant) 继续核对前面的顺序清单。已对下列两种 LADN 的外层偏移做了首轮静态核对。保留源 Placement 记录以供追溯。本轮不自动删除任何规则。

| 所属类型与 TS 24.501 条款 | 已核对依据与待决项 |
|---|---|
| `LadnInformationEntry` §9.11.3.30 | 两个长度前缀各一字节。读完 DNN 后读取 TAI 长度，按该长度消费值部分。 |
| `ExtendedLadnEntry` §9.11.3.96 | 在 TAI 长度前插入长度及 S-NSSAI。图 9.11.3.96.2 将 TAI 段放在 n+1。表中小标题重复使用 m+1，会与 S-NSSAI 重叠。按图比较，见[P07 裁决](#p07-exit)。 |
| `NssrgValuesForSnssai` §9.11.3.82 | 每项八位，止于当前块边界。UE 最多保留 16 项。遇到 17 项时，跳过末项仍要推进到块尾。 |
| `OnDemandNssaiInformation` §9.11.3.108 | 扣除包含长度的完整内嵌 S-NSSAI。余 0 字节时没有定时器，余 3 字节时能容纳定宽委托的定时器。其他余量无法精确匹配已知布局。Load 需确定该选择规则，Decode 检查实际余量。 |
| `ProtocolDescriptionEntry` §9.11.4.39 | 长度为 1 时只有规则标识。其他情况下由 PILPI 决定是否带载荷列表。若携带，从含两字节长度前缀的条目起点算，HEIPI 清零时列表长度在偏移 4，置位时在偏移 6。缺失的扩展不占字节。 |
| `ExtendedCagInformationListEntry` §9.11.3.86 | LCI 和 CAILI 均置位时，第一段列表有独立长度。固定副本要求其至少 4 字节。第一段为 4 字节时，从含两字节长度前缀的条目起点算，第二段长度位于偏移 12。按条文忽略条目末尾的多余字节，不能把它们当作下一条目。 |
| `CipheringDataSet` §9.11.3.18C | 两组共享字段的掩码均为 `0xF0` 和 `0x0F`。委托的起始时间宽 5 字节。TAI 长度为零时省略列表。还需独立核对 C0 前的密钥边界。 |
| `NsagEntry` §9.11.3.87 | 优先级占一字节。仅有 0–255 的值域不能声明宽度。需绑定该宽度，再用 NSAG 终点限制带长度前缀的可选 TAI 段。 |
| `QosRule` §9.11.4.13 | 掩码 `0x40` 和 `0x3F` 留出备用位 `0x80`。下行时第 7 位也为备用位。需为 Precedence 绑定一字节宽度，并核对下述修改操作。 |

**偏移检查。** 将每条 LADN 放在缓冲区偏移 3。d、s、t 分别为 DNN、S-NSSAI 和 TAI 的值长。按 Registry 长度步骤推进，将各尾部起点和终点与分段顺序对照。两类条目长度分别为 `2+d+t` 和 `3+d+s+t`。d 遍历 1–100，t 遍历 7–112，s 取 {1, 2, 4, 5, 8}。两类分别有 10,600 和 53,000 种形态，偏移全部相符。边界缩短一字节时均失败，放宽一字节时均剩余一字节。最后一项只检查分配给单条记录的区域，父容器仍可有后续条目。未检查子字段内容合法性，也未运行生产实现。

**QoS 检查。** 对操作 1–6 分别枚举 Precedence 与 QFI 所在字节有无的四种组合。源规则的两项双向约束在 24 组中允许 6 组。仅应用表 9.11.4.13.1 和注 1 的新建、删除及先后顺序要求时，允许 14 组。八组差异均位于操作 3–6，分别是两个字节都不带或只带 Precedence。其他过程约束仍待审查。仅凭尾字段顺序不能判定必带性。

#### 第 7 项对省略 Placement 的判断

**十项位置证据。** 连续段位于块后，可用[有序组合](../../design/schema/semantic-contracts.zh-CN.md#six-layout)表达。共享位按 C1、C2 和 C4 归属。C7 只作历史标识。不得据此删除快照规则或推断已证迁移。

以所选块结束时的游标作为首段起点。跳过的块返回进入时的游标。每个生效段按核定宽度推进一次。共享一个字节的字段分配各自的位，合起来只推进一次。缺失段不绑定字段，已出现的零长段仍可绑定字段。按段归纳，每一步的起点都与相邻分段的顺序定义相同。前提是条件、宽度、掩码、边界和尾部策略一致。存在未说明的空洞、跨区域定位或重复写入时，该推导不成立。

| 分组 | [矩阵](../../../../engineering/profiles/nas/placement-vectors.json)中的实例 | 位置判断和剩余工作 |
|---|---|---|
| `layout` | P03 LADN、P04 NSSRG、P07 Extended LADN、P10 协议描述 | 已有长度步骤、局部块终点或标志可确定游标。P07 见[后续裁决](#p07-exit)。P10 的头扩展缺失时取标志字段终点。 |
| `bound` | P05 Extended CAG、P08 按需 NSSAI | P05 在 LCI 置位时用独立列表长度限制第一段重复。否则 CAILI 必须清零，使用条目边界。P08 在完整子项后需要显式声明余量为 0 或 3 的选择。两处均不能从可选字段猜条件。 |
| `width` | P01 QoS、P02 加密数据集、P06 NSAG、P09 PDU 地址 | 分别为Precedence、密钥、优先级和 SMF 地址补充或独立推导可核验的字节宽度，依次为 1、16、1、16。P02 只有证明前两个字节和密钥无空洞地占满前缀，才能用第 19 字节的固定起点推导宽度。其他条件见下文。 |

- **P01。** 过滤器包装类型按容器结束。存在尾部时，若直接使用整条规则的终点，就可能把尾部读进列表。将操作和数量绑定到所选子项。完整过滤器按数量读取各自带长度的元素，标识列表按每项一字节读取。操作 2 和 6 的过滤器均占零字节。每次读取受本条规则边界限制。修改操作的尾部存在性仍单独待审。
- **P06。** 优先级后余量为零则无列表。列表出现时，需保证 NSAG 内还有长度字节，并检查值长在 7–112 之间。精确匹配已知布局时，余量必须等于一加该值。仅凭余量非零不能认定列表出现。
- **P09。** 使用三种 Choice 分支的类型化宽度和前述独立上行约束。不能因为标志校验失败而改变下一 IE 的位置。

**加载与执行。** 保留源规则和字段标识以便追溯。Load 必须在激活前拒绝有歧义的计划。每个位只归一个写入方，游标只推进一次。按方向应用备用位策略，包括 QFI 所在字节的剩余位。Encode 从对象测量所选子项，核对传入的数量和长度，提交前检查方向与掩码。Decode 先核对前缀和局部边界再推进。迭代受数量限制，或要求每一步在区域内取得正进度。失败时不提交部分值。接收方对多余字节的处理需要显式的有界余量策略，不能从试验使用的精确切片推断。

**证据。** 用 `libprotoc 37.0` 重新编译固定副本的八个 NAS 源文件，包含导入项。用匹配的自定义选项回读 DescriptorSet，逐条解析 Placement、锚点成员、分段、字段号与反向引用。[矩阵](../../../../engineering/profiles/nas/placement-vectors.json)记录了 10 个所属类型、24 个分段和 27 个字段。`candidate` 列出主要构造器。公式仅供解释。`source_status` 针对所属源映射，包含 P09 的标志约束缺口。`Normalize` 是满足 `requires` 后的候选处理方式。

独立游标模型直接读取十六进制输入。预期位置相对所属类型起点计算，P09 只取值部分。`anchor_end` 是锚点之后第一个字节的偏移。`segment_octets` 中 null 表示缺失，0 表示已出现但宽度为零。反例原因是试验标签，不定义公开错误码。

| 检查 | 结果 |
|---|---|
| 32 个正例分别从偏移 0 和 3 开始 | 64 次均匹配锚点、每段宽度和精确终点。24 个分段都至少有一个非空样例。 |
| 20 个反例使用两个起点 | 40 次均按预期原因拒绝。 |
| 每个正例在两个起点处逐字节截短，包含空输入 | 768 次均拒绝。即使切片后仍有数据，受监测的读取也没有越界。 |
| 对 P01、P04、P05、P06、P08、P10 的精确所属区域多分配一个字节 | 42 次外层长度不符。该变体保持声明长度不变。 |
| 三个共享分段各遍历 256 种字节取值 | 768 次掩码核对均相符，含未分配位。不能据此推断合法发送值。 |

以上是合成边界检查，未运行生产 Encode 或 Decode，未验证全部子字段内容，也未证明错误及资源行为完全等价。第 8 项按规则 ID 接续所有未决项。

### 4.1.6 审计边界与下一工作单元

§4.1.7 已将每条规则关联到结构入口，并核对全部消息表。以下工作仍待完成。

1. 三条 INCOMPLETE 规则已映射到准确的受影响消息/字段路径和条件范围。SOR Shape 规则也已找到确定性的 TS 23.032 V19.0.0 长度映射；仍待上游 Registry 集成和测试。详见 [incomplete-rule-impact-audit.zh-CN.md](incomplete-rule-impact-audit.zh-CN.md)。
2. 已枚举全部 258 条 SEMANTIC_ONLY 规则，并审计了它们与基础 Codec 的边界。其协议过程语义可由未来更高层符合性项目分析；这不阻断无状态线缆 Decode/Encode。
3. 第一轮清单已覆盖全部 115 条 DELEGATED_STRUCTURE 规则及其 123 个字段引用。仍需独立核验 113 条源状态为 DELEGATED 的规则的准确字节边界、保留行为和委托责任方；两条 INCOMPLETE 规则单独跟踪。详见 [delegated-structure-inventory.zh-CN.md](delegated-structure-inventory.zh-CN.md)。
4. 已复核布局步骤和终止方式的计数。逐路径验证生效边界、标记前瞻和进度。
5. 前文已逐项核对十条 Placement。复审 SI6LLA 与 QoS 的差异。取消任何 Placement 前，核对完整分支覆盖、嵌套边界和失败行为。
6. 复审 669 行核对发现的九处表号差异、四处容量冲突和条件例外。
7. 为每种映射构造分别定义 Encode/Decode 合同及正向、反向、边界见证。

**NAS 优先门槛：** 在 NAS 映射/缺口审计完成并经过独立评审之前，不启动 PFCP 或 GTP 的详细映射，也不启动 Rust 生产实现。第 8 项映射 833 条规则及 669 个字段出现位置。其中包含上文清单第 3 项的 78 个无本地位宽的引用和 45 个显式字段宽度。三条 INCOMPLETE 路径已完成影响范围映射；其源 Registry 状态在上游修正前保持不变。


### 4.1.7 第 8 项全量结构映射

**候选。** 本轮检查标识、结构可达性和外框，不据此判定所有分支都能触发或所有规则都正确。输入为 §1 的固定副本 Schema 2.4.0 和 Registry v8。用 `libprotoc 37.0` 编译八个源文件，包含路径为 `examples/NAS/schema`、`examples/NAS` 和标准头文件目录，使用 `--include_imports`。以同一副本的选项回读 FileDescriptorSet。隔离 NEWNAS。以下三张表配套使用。

| 摘录 | 主键与含义 |
|---|---|
| [833 条规则](../../../../engineering/profiles/nas/schema-rules-v8.csv) | `nascodec.v1.nas_file.rules` 中的 `rule_id`。直接引用方与规则向外引用分列。候选构造器见 [R1–R9](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.zh-CN.md)。 |
| [669 个字段出现位置](../../../../engineering/profiles/nas/schema-fields-v8.csv) | `ca.protocol.nas.v1` 下的 `field_path` 与同级字段号。编码顺序、字段标识、主 IEI 及别名分开记录。见[外框核对](nas-framing.zh-CN.md)。 |
| [2,148 个入口与规则配对](../../../../engineering/profiles/nas/schema-paths-v8.csv) | 每个入口和规则组合保留一条结构路径。`[]` 表示重复，`@R-…` 表示经过某条注册规则的依赖。另两张表用竖线分隔多值。 |

从带线缆角色的顶层字段出发，依次追踪选项、子类型、类型选项及引用的规则。每个入口对同一子类型只访问一次。遍历各分支时不假设其条件成立。冲突记录中的引文不作为执行引用。另外，从没有类型化父项的独立 IE 出发。存在这些路径不代表支持顶层消息分派。

- 377 个消息字段通过 2,105 个配对关联到 795 条不同规则。其余 292 个字段仍有外框。独立 IE 另有 43 个配对，其中五个指向已见规则。余下 38 条只出现在 `EcsAddress`（24）、`UeParametersUpdateTransparentContainer`（13）和 `TimeDuration`（1）下。
- 1,009 处类型化选项引用和 300 处规则间引用全部解析。后者去重为 291 对有向关系。14 条布局规则只通过其他规则被引用。冲突元数据中的 14 处引文另计。选项中 497 处名为 `condition_rule_id` 的引用有 489 处按消息和字段匹配条件绑定，另八处位于备用 IEI 下，指向别名规则。
- 905 个步骤含 606 个普通字段目标和 30 个真实 oneof 目标，后者含 29 处分支选择和一处判别字节。24 处长度来源字段均可解析。条件绑定表达式中 306 处字段操作数都能按显式或当前绑定的所属类型定位。是否能在使用时取得值仍需检查。
- 三条不完整规则可从六个不同的消息字段到达。只在受影响的分支设置保护。见[影响路径审计](incomplete-rule-impact-audit.zh-CN.md)。

**处理方式与正确性分开判断。** 保持源就绪状态不变。258 条 Direct 候选只保留过程元数据。456 条 Normalize 候选依赖类型化绑定和边界。114 条 Delegate 候选包含 113 条结构和一条布局。三条 Unsupported 对应不完整路径。保留两条 Generic gap 的原始分类，见[RC1 增量裁决](#p07-exit)。两者均未要求增加协议专用指令。

`Defective` 仅表示对特定源关系的候选缺陷判断，标记八条 [TV 边界冲突](delegated-structure-inventory.zh-CN.md)和 P09 上行谓词。其余 824 条在完整正确性上保留 `Unresolved`。复核标签为空不代表通过。尤其需要为条件控制线缆布局的用法提供证据。后续先追踪 28 个嵌套委托引用和独立入口边界，再逐条核对 Encode、Decode 和失败样例。本轮统计不触发源迁移或设计冻结。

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

<a id="pb-value-review"></a>
### 6.1 生成类能否直接承载 X？ · 2026-12-30 评审稿

**提案，待评审。** 在 [#33 的固定快照][pb-base] 上，评估用一份业务 `.proto` 同时定义 Python 生成类与类型化值 X 的结构。建议先评审「封闭输入」这一种入口。调用方只提供独立选择和内容，编码规则负责其余线上字段。仍须能观察实际接收值。尚未修改快照、生成新类或批准接口迁移。

#### 旧证据能支持什么

| 已有工作 | 本次只追踪的差异 |
|---|---|
| [#28 NAS-R07，VB-01–13][pb-vb] 已区分共享只读槽、可校验断言和封闭输入 | 移除槽会改变生成类。原来能提交错误长度并获得专门诊断的入口，不能直接宣称与封闭输入等价。若承诺保留断言，沿用 Checked 路径或拒绝此次改写。 |
| [M 有序布局][pb-m] 与 [N–R 接收审计][pb-r] 保留业务字段，分开核对结构、接收证据和过程决定 | 复用布局与恢复规则。字段移走后须重新绑定规则身份、作用域和错误路径。公共 Codec 不新增外部 Context。 |
| [T 的父区约束][pb-t]、[U1 的 94 个列表和验证范围][pb-u] 已覆盖分支、恢复和生成工具 | 沿用原行号和未决状态。U1 的 14,017 次解码、1,957 次同输入编码比较及 Pyright / Buf 结果只适用于受测结构。原入口、字段及存根改变后需重新核对。 |

#### 367 项能否一起移走

按所属类型和字段号去重。461 个结构、1,930 个声明中，176 个结构涉及候选。固定头 152、备用半字节 46、内部定值 10、计数 28、长度 82、分支选择值 17、存在位 32。合计 367。沿用 VB 的 109 个派生标记，另计 [Non3gppDevice 字段 2][pb-device]。其 6 位值在接收时读取，发送时从标识符字节数计算。63 与 64 是打包边界。

**静态检查可排出顺序。** 以保留的分支、显式存在状态和列表为输入。为候选连接激活条件的操作数与测量来源。命名测量沿目标子树展开，其余沿当前元素后续编码顺序及嵌套声明展开。仅保留候选之间的不同依赖对。SOR、UPU 以载荷分支确定共同选择，其他共享位再检查一致性。177 条边分四轮消去 322、29、13、3 项，无残环。末轮为 QoS Rule、SOR SNPN SI LS 和 Extended CAG 条目长度。

该图只检查发送侧声明依赖。231 个可执行条件绑定中，108 个读取候选，19 个以候选为目标，交集 5 个。改写须复核并集 122 个绑定。解码时仍按线上证据定界，不能用恢复后的有效列表倒推原计数。图中无环不能证明守卫完备、边界唯一或所有可达值均能装入父区。

#### 能区分两种输入的最小证据

| 复用的案例 | 生成类和编码规则必须保留的区别 |
|---|---|
| [列表 47][pb-list]，SOR 更新，List Type 为 1 | 同一父级选择控制头和载荷。列表缺失和显式空列表须用可选子消息区分。固定其他位，AP 两态各有缺失或 0–16 项。36 种结构投影压平成裸 repeated 后仅余 34 种。AP 为 1 时，前者没有长度，后者写零。此检查不解除 U1 的 GAD 委托限制。 |
| [列表 71、74–78][pb-list]，跨层 CHOICE | 所有设备都暂停时，仍须知道父级 Session Type。每个出现的子分支均须与它相符。75–78 可由非空发送列表决定存在位，仍沿用 T 的共同容量约束。这四项未计入 367。71 的活动零项仍未决。 |
| [列表 55][pb-list]，Extended CAG | 同一普通 ID、无附加项且允许两种表示时，条目内容可长 8 或 10 字节。367 项保留 LCI。若调用方可选，须保留一次表示选择。另有一处分歧，M 的仅附加列表实验允许普通列表长零，U1 按快照给 LCI 为 1 的普通列表设下界 4。先裁决支持域，再比较实现。 |
| [分支路径][pb-jr] 与 [位归属][pb-bt] | 对 889 个完整局部坐标声明筛查涉及候选的重叠。43 对中，移动身份 30 对、SOR 1 对由互斥解释分开，另外 12 对使用不同定位段。移动身份 8 种首字节的活动掩码均无交叠且并集为 `0xFF`。动态段仍须证明实际地址、消费和后继。 |
| VB-02、07、10 和 NI-P30 | 删除规则 `01 00 01 40` 的计数零确实出现，K 为 32 位。错误前缀不能被发送测量修复。SOR 从一项改两项，原观察仍为 5，新长度为 10。忽略项不因重编码自动复活。原样重放另需足够的原始证据。 |

#### 同一份定义的验收条件

按[语义合同][pb-sc]，K 只表示消耗终点。用 R 保留合同要求的原始观察与诊断。可请求的表示选择随输入传递。规范形式与授权策略沿用[既有分工][pb-policy]。不得依赖旧 R 才能新建合法消息。

1. **A0–A4 · 表达。** 在同一版本、方向、入口和支持域中，从独立协议要求建立映射。对每个必需输入给出 PB 表达。若两个输入投影相同而承诺的选择、结果或拒绝不同，保留区别。反向检查每个可提交值的处置。对同一份声明联合检查全部适用约束。实现获准任选时保留完整允许集。对剩余选择给出删去后发生碰撞的实例，只主张约定表示下不可再删。
2. **A5–A6 · 编译。** 移走 PB 槽后，按规则和使用位置解析线上项，保持实例索引、宽度、偏移、单位和诊断来源。旧字段引用悬空或分支读值不唯一时拒绝准入。目标为同一 Profile 的完整关系等价。协议修正另列。
3. **A7–A8 · 交付。** 同一稳定输入上测量和写出。比较首错、费用和失败时无部分发布。对约定的 PB 与 X 双向检查类型、存在性、分支、次序及路径。再检验真实生成类、存根、反射、跳转和安装包。接收投影的条件往返与逐字节回放分开验收。

**续审入口。** 模拟移除后余 1,563 个声明，含 645 个隐式存在标量、109 个普通消息字段、562 个 optional、94 个 repeated、153 个 oneof 成员。其中 7 个标量只经 `PduSessionModificationRequest.unknown_information_elements` 的 decoder_only 路径出现，随 R 保留。其余 638 项见[标量存在性评审](#pb-scalar-presence)。用 `DeregistrationAcceptUeOriginating`、`DeregistrationAcceptUeTerminated` 和 `ConfigurationUpdateComplete` 检查空类的消息身份。对未知分支另查标识符、内容和独立边界。未完成新接口的联合恢复证明、全量生成与回放。

沿用[追溯台账][pb-trace]的 VB-P1–P6、BT、LS、JR、ES 和 NI-P6、NI-P15、NI-P28–31。范围内的信息丢失或错误处置须回到 #7 / #10。仅缩短写法归 #34。保留 INCOMPLETE、DELEGATED、SEMANTIC_ONLY 及来源权利限制。既有证据状态不变。

[pb-base]: https://github.com/odango-chan/jiesheng-codec/tree/727aa335165579c0a9ac661bba09ca1212dad959/examples/NAS/schema
[pb-vb]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#value-cases
[pb-m]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#es-nas
[pb-r]: https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#q-r-audit
[pb-t]: https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#t-joint
[pb-u]: https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#u1-domain
[pb-device]: ../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto#L3228
[pb-list]: https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/t-u1-lists.csv
[pb-jr]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#jr-nas
[pb-bt]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#bit-nas
[pb-sc]: ../../design/schema/semantic-contracts.zh-CN.md#domain-coverage
[pb-policy]: ../../design/schema/semantic-contracts.zh-CN.md#execution-adequacy
[pb-trace]: ../../../../engineering/verification/traceability/TRACEABILITY.md#chain-audit

<a id="pb-scalar-presence"></a>
### 6.2 哪些标量可以省填？ · 2026-12-30 评审稿

**建议统一保留可编辑标量的显式存在性。** 先确定调用方能表达什么，再确定 PB 写法。只有在同一方向、入口和父分支下，省略与显式默认值在所有允许的上下文中均有相同的值、可选表示、输出和诊断，且[合同][pb-sc]允许合并时，才可使用隐式默认值。若某状态不在合法域，还须核对是否承诺识别并拒绝它。当前没有一项获准直接合并。例如，若某个激活的必填标量在已验证的 X 中只有值、没有缺失态，且入口不承诺识别漏填，按值读取即可。该结论不适用于同一字段的未校验输入。构造器仍可根据完整输入一次填好多个字段。

**增量范围。** 复用 §6.1 的投影和 [#28 字段表][ps-fields]。筛选 `label=plain`、`group=-`、`callee=0`、`storage_only=0`，排除 367 项中的命中项。按类型、字段号、名称和声明类型匹配 638/638，涉及 306 个类型。58 个消息和 6 个独立入口沿类型引用展开，分别得到 2,845 和 47 个结构位置。重复体只展开一次，未判定路径可达性。共 209 个 bool、192 个 uint32、4 个 uint64、82 个枚举字段、150 个 bytes 和 1 个 string。

#### 封闭发送入口的分组裁决

下表按声明互斥计数。[TS 24.501 V19.6.2][ps-ts] 的条款号用于复核实例。列表与父区仍依 [T][pb-t] 和 [U1][pb-u] 裁决。所有移除项均为候选。保留断言及其拒绝行为的入口仍按 [VB][pb-vb] 处理。

| 项数 | 定位 | 用户输入与编码规则 |
|---:|---|---|
| 5 | 四个 `psi_0` 和 `CagInformationListEntry.spare_bit_2` | NAS 发送写 0。CAG 的 USIM 例外不外推到 NAS。见 §9.11.3.13、.42、.44、.57 和 .18A 注 3。 |
| 2 | CPOI 和 SLAPI | 在本版合法发送域，出现 IE 或选中参数分支即写 1。保留父级选择，即使子消息为空。接收 CPOI 为 0 时按 IE 缺失处理，SLAPI 为 0 时沿用[参数级裁决][ps-aa]，去掉本参数并保留相邻有效参数。按约保留原始观察到 R。见 §9.11.4.23、§9.11.2.17。 |
| 7 | [列表 75–78][pb-list] 的四个端口存在位和 `CipheringDataSet` 的三个长度 | 对已激活的发送分支取列表非空性，仍检查共同容量。按 c0、E-UTRA 和 NR 载荷的实际字节数测量，上限依次为 16、15、15。保留载荷中的零字节与载荷存在性。三处 `length_from_field` 未计入原 82 条 LENGTH_DERIVATION。接收仍读前缀。不得外推到列表 71。 |
| 75 | 上述四张 PSI 位图及 Paging Restriction 的 PSI 1–15 | 接受完整的置 1 位置集合。对已选择的位图显式写出其余位置为 false。空集合、父级缺失及原始 PB 只填一部分须分别处理。见 §9.11.3.77。 |
| 46 | 声明为 M 的 43 个动态头字段、1 个受保护消息正文和 2 个 `QosFlowBitRate` 字段 | 激活后检查必填。[5GMM][ps-mm] 和 [5GSM][ps-sm] 原头部策略规定线上必发。旧类已丢失的漏填信息无法恢复。新入口若报告漏填，须记录接口变化。 |
| 41 | 37 个条件读值或 CHOICE 来源，外加 `QosFlowDescription` 和 `MappedEpsBearerContext` 各自的操作码与 E 位 | [条件操作数][ps-op]读值 38 项，判别来源 12 项，重合 9 项，已移出 4 个端口位。缺失不得触发零分支。QoS Flow 修改时相同非空列表配 E=0 表示扩展，E=1 表示替换。计数不能决定 E。见 §9.11.4.12。 |
| 12 | `FiveGsmCapability` 字段 6–14 及三处以 `spare_octets` 结尾的尾部 | 先检查整组存在性。备用内容可清零，若调用方可选长度则保留长度选择。不能用固定容量补满。 |
| 450 | 余下 103 个 bool、149 个整数、52 个枚举字段、145 个 bytes 和 1 个 string | 保守保留显式存在性。没有条件读取该字段，也不足以认定可以补默认值。全表中 11 个整数和 10 个 bytes 带正下界。它们可分别产生缺失与越界两种诊断。其余项仍受布局、委托及方向约束。 |

前 14 项若全部通过 §6.1 的联合复核，余 624 个标量保留显式存在性，含 75 个可整组构造的位。这个数只覆盖本轮增量。它不代表用户必填数或最小性证明。

#### 三个可以复核的反例

- **短形和全零长形。** 两处 `FiveGsmCapability` 的值长均为 1–13 字节。按 §9.11.4.1 图和[已有容量分析][ps-cap]，字段 6–12 同占第二个值字节，13–14 同占第三个。枚举 512 种存在模式，连续布局只留三种，分别为两组都缺、仅第一组出现、两组都出现。备用尾部只能跟在两组之后。若只有隐式标量且不保留组存在性或长度，短形与追加全零字节的长形会合并。此处只检查形状，SDNAEPC 的图表差异仍未解决。
- **全零位图与缺失。** 按快照的八位组、位号分别打包再逆读五组位图，每组 32,768 个集合，共 163,840 次局部往返无碰撞。不同表中 1 的业务含义不同。该结果只验证位置映射，不授权全部取值。构造时新建完整位图，避免合并更新留下旧位。
- **合法零和禁发零。** 固定合法单位，`QosFlowBitRate.value=0` 有两个值字节，漏填没有给出该值。单位编码 0 又有独立的发送限制。类似地，端口下界缺失不能静默补 0。应在值域验证前保留两态。

#### Python 与 X 的验收差异

按[存在性规则][ps-pres]对每个实际字段号构造空 PB 片段和显式默认值片段。638 对均可由显式标记区分，模拟隐式读写后 638 对均合并。该检查覆盖标量表示，未执行 Python，也未假定两态均为合法 NAS 消息。

- **A4。** 只对约定 PB 值域和相应的 X 检查双向恒等。取 `read: PB → X`、`write: X → PB`，要求 `read(write(x)) = x` 和 `write(read(p)) ≡ p`。等价比较类型、存在性、值、分支及顺序。逐字段用存在标记区分缺失和已赋值，再按同一父级、分支和列表索引组合。若两态均在域内且只留标量值，缺失与已赋默认值映到同一对象，逆函数不存在。对承诺拒绝的输入另比首错和路径。忽略项的原始记录留在 R，不能要求仅凭有效 X 重放。
- **A5–A6。** 现有 proto3 可用 `optional`。[Editions][ps-ed] 默认显式，仍需检查最终生效的特性和全部中转。按描述符区分合成 oneof 与 35 个业务 oneof。出现 VB-12 式丢失时拒绝无损准入。两种语法都不能给裸 repeated 增加存在性，列表 47 仍需包装。
- **A7–A8。** [Python][ps-py] 先查父级、`WhichOneof` 和 `HasField`，再取值。写入时显式赋零，缺失用新对象或 `ClearField`，空子消息可用 `SetInParent`。需复测生成类及存根、`FiveGsRegistrationType.for`、序列化中转、清除和修改后重编码。沿用 NI-P6、NI-P15 与 VB-P1–P6。未运行新类或交付包，未决定迁移 Editions。

[ps-fields]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/profileplan-fields.csv
[ps-op]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/condition-operands-v8.csv
[ps-mm]: ../../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto#L45
[ps-sm]: ../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto#L55
[ps-aa]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#oc-nas
[ps-cap]: https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#scalar-nas
[ps-ts]: https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf
[ps-pres]: https://protobuf.dev/programming-guides/field_presence/
[ps-ed]: https://protobuf.dev/editions/features/#field_presence
[ps-py]: https://protobuf.dev/reference/python/python-generated/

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

英文源提交 [ae2d8f0e](https://github.com/odango-chan/jiesheng-codec/commit/ae2d8f0e73fa926cfa7ed9e9bc2e99e21c59281c)。

<a id="joint-nas"></a>
## NAS 作者稿联合候选 · RC1 PROPOSED

在仓库根使用 Python 3.14、固定工具（libprotoc 35.1）和全新目标目录。先看[作者指南](../../design/schema/language-design.zh-CN.md#joint-author)、[绑定](../../design/schema/encoding-rules.zh-CN.md#library)和[展开](../../design/schema/compilation-design.zh-CN.md#protocol-expand)。

```sh
python -m pip install -r experiments/poc/nas-rc1/requirements.txt
python -B experiments/poc/nas-rc1/check.py ../nas-author
```

从 `src/nas_5gmm.proto` 的 AuthenticationRequest 开始。RAND 见 `src/nas_5gmm_ies.proto`，条件见 `src/nas_rules.proto`。[生成器](../../../../../experiments/poc/nas-rc1/build.py)的项目输入仅为仓库快照（来源 `73b5a7cba27c92217933cec87d414cf408812888`、2.4.0、TS 24.501 V19.6.2、Registry v8）及公共选项定义。显式迁移裁决与固定输入共同重建本版。快照只读。在独立目录试改生成源码。重建写入新目录。再分发状态仍待复核。NEWNAS 独立保留。

单根使用 `src/entry/AuthenticationRequest.proto` 和 `profiles/AuthenticationRequest.pb`。`python.pb` 仅为合并清单。新进程把生成的 `python/` 目录加入 Python 导入路径。下面演示对象赋值，不声称已执行或已满足完整过程要求。

```python
from nas_5gmm_pb2 import AuthenticationRequest
req = AuthenticationRequest()
req.ng_ksi.nas_key_set_identifier = 3
req.abba.value = b'\x00\x00'
req.authentication_parameter_rand.value = bytes(range(16))
```

**头部合同**　EPD 和 MESSAGE_CODE 读取所属 MESSAGE 常量。PLAIN 和 SPARE 发送零。对这些隐式 PB 标量，候选把零视为不作断言，非零输入与推导值比较，接收保留观察。显式写入隐式标量的零无法区分。这是相对于原始对象的接口裁决。未删除字段。HEADER（适用的会话、事务、保护头类型、MAC、序号）仍由调用方提供。运行时不按名字推导。发送从使用位置与实际内容推出标签和前缀，接收观察真实数据。不猜测缺失过程事实，不静默丢弃可检查断言。保留 optional 显式零和已选空分支。

**缺省**　除明确的头部和备用角色外，协议绑定从外框确定带标签可选区或命令区。头部与备用缺省占一八位组存储，值来自线上。共享视图按声明位数，显式跨度仍生效。IE 与带外框字段缺省为单次，四个头字段保留显式未指定。内部成员默认来自线上，有委托 ID 时默认委托。`inherit` 交所在布局决定来源，不增加生产者。拒绝未解决的所有权。消息计数分别统计 M 与 O 表行，排除 C 和仅接收的未知项容器。规范和版本继承 MODULE。`sources.json` 按限定路径保存字段说明及出处。边界不依赖索引或说明文字。

**范围变化单列**　[U1](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#u1-domain)提供 19 个发送位置的依据。保留数字边界，新增可见的发送组件检查。身份分支和选择值联合检查。IPv6 接口选择、SOR 确认、无映射切片组件、列表大小、限制字节及 EAP Request 码均在各自位置绑定。这些只是必要的局部检查。完整过程合法性和精确可行长度仍需独立证据。不得推广到接收。

```proto
optional FiveGsMobileIdentity imeisv = 5 [(O) = {iei: 0x77 format: TLV_E value_min_octets: 9 value_max_octets: 9}, (SEND) = {present:"imei_or_imeisv" selector:"type_of_identity" code:5}];
```

**就绪状态**　保留 [258 条过程条件](semantic-only-condition-audit.zh-CN.md)为元数据。保留[三条原始不完整记录](incomplete-rule-impact-audit.zh-CN.md)。选中缺独立终点的 PFPI=1 时延项，或无已批准原样尾部规则的未知包过滤组件，在消费无界内容前以 Unsupported 停止。已知分支单独处理。SOR 由 BOUNDARY 给出 TS 23.032 V19.0.0 §7.3 表 2a 的内容长度，不含首八位组。按高半字节索引。码 5 取低半字节的点数乘六，允许 3–15 点。其他点数及保留码在访问前拒绝。核对父边界。此细化仅解决长度。保留完整首八位组，外部合法性另查。

**长度冲突**　保留[四项出处](nas-framing.zh-CN.md#conflicts)。受限候选对 Relay Key Request 采用表中单八位组 LV，原边界与 255 取交集，拒绝 256。不得试第二种宽度。三处扩展格式上限为 65535。较短长度仍须通过各子项和协议检查。这是表优先的确定性范围提案，标准冲突仍待协调。保护封装的两八位组测试载荷须独立证明属于 Test Mode Control，长度本身不能授权。

### 有限证据与成本

[检查器](../../../../../experiments/poc/nas-rc1/check.py)重建两次。全部 69 个源码文件可编译。58 个入口闭包各有一个根和 833 条有序规则。两次构建的 201 个产物一致。保留 37 个移动性消息、一个保护封装、20 个会话消息、177 个 IE 定义和 427 个具名 IE 出现项。670 个根字段中有 669 个表行，另一项是仅接收的未知容器。封装原样尾部计表行，未计入 427。按类型边可达 461 个消息类型中的 435 个。其余 26 个含六个 IE，记录在 `library-only.json` 中并一起编译，不虚构入口。反展开后按[四处来源记录](nas-framing.zh-CN.md#conflicts)恢复四处上限和两处 AA 下限，另还原[两个共享类型和一处位置下限](nas-framing.zh-CN.md#length-decisions)，还原[委托差异](delegated-structure-inventory.zh-CN.md#owner-review)后再比较全部 1,930 个字段，保留 PB 身份，逐条核对[限定的规则差异](#a4-repair)。1,325 次规则引用含出处，覆盖全部 833 个编号。无悬空 ID，条件目标 489 个且唯一。这里只检查结构，尚未逐条执行载荷。实际构建摘要见 `SHA256SUMS`。

| 字段选项已填成员 | 快照 | RC1 |
|---|---:|---:|
| AuthenticationRequest | 113 | 41 |
| RegistrationRequest | 591 | 175 |
| FiveGsMobileIdentity | 138 | 78 |
| NasKeySetIdentifier | 10 | 6 |
| 总数 | 14045 | 6785 |

每字段统计载荷顶层已填成员，包括分类和 SEND 谓词。两版均排除五个说明键。重复键按每个载荷一次。数字反映声明量，未测工时。原有 1,930 个字段标注变为 1,876 个主标注加 20 行 SEND。54 个字段裸写。无新增 PB 包装或访问层。RAND 仍查表行、IE 和规则表三个文件。新增普通 RAND 使用点只需 PB 声明、分类、格式、标签和独立适用条件绑定。无需重复长度或绑定 ID。嵌套选择仍要判别依据和条件。谓词仍需跨文件查找，改按宿主与成员定位。EAP 有 22 个位置，把公共上限从 1501 改至 1500 仅改变一个继承端点。仅把 AuthenticationRequest 的 TLV_E 改为 TLV 只改变一个前缀，256 随即无法表示。两次修改均为内存对照。

LF 字节数（快照 → 补录两条外部版次前的 4e938715）分别为七个业务文件 1,282,378 → 608,929，注册表 1,173,503 → 1,175,870，含公共库与值枚举的选项 53,479 → 22,712。另计入口 16,406 字节和说明索引 416,487 字节。清单描述符 1,253,971 → 1,015,025。命令还报告生成器与检查器大小。合计时区分生成成本和作者改动。未统计计划。版本检查包含组身份、源零值与缺席、导入、等长分支、双层 SIZE、256 个形状选择值、EAP 改写和歧义绑定拒绝。不能据此推断完整线缆行为、A4 实例、Rust、FFI 或证明结果。

### 复核对照

首版（`5b69e58`）只在合并清单核实全部目标。38 个移动性及封装闭包各缺 105 个目标绑定，20 个会话闭包各缺 296 个。现在每个入口同时导入两个业务模块、规则表和公共词汇，只声明一个 PROFILE。**每个**闭包都比较有序规则载荷，并解析 489 个绑定目标、784 个绝对字段引用和 205 个布局宿主。两次对照分别移去一个业务模块，均须失败。相对引用仍需准入时按上下文核查。

152 个隐式头常量和 46 个备用位采用协议库约定。109 个标记派生载体中 98 个使用 ImplicitAssertion，11 个使用 Checked。SnssaiValue.length_of_snssai_value 省略与读到零形成相同输入。过时的非零长度不能通过方程。Python 的 RegistrationRequest 可用 `setattr(req.five_gs_registration_type, "for", True)` 保留原关键字字段。[服务级设备标识](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.11)明确绑定 UTF-8，1–255 八位组，单个标量 é 占两个。[中继使用位置](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34)和 [IE 定义](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89)分别保留出处。受限失败点见协议库绑定。

<a id="phase3-delta"></a>
## 第三阶段 · RC1 验收后哪些证据仍有效？

**进行中 · #7。** [#36](https://github.com/odango-chan/jiesheng-codec/pull/36) 已在 `43dc15b1` 验收作者稿及组合基线。上文的提案标记保留原评审状态。[来源版本](../../../../../tests/fixtures/upstream/README.md)及[输入摘要](../../../../../experiments/poc/phase3/pins.json)固定 NAS 2.4.0 / v8。本次检查以原始输入为准。RC1 合并清单和 [NEWNAS 描述符](../newnas/newnas-schema-mapping.zh-CN.md)各用独立身份。沿用[原台账](../../../../engineering/verification/traceability/TRACEABILITY.md#assurance-map)。

### 按身份和适用范围复用

| 既有证据 | #7 只补查的部分 |
|---|---|
| [M–N](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#m-n-audit)、[N–O](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#n-o-audit)、[O–P](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#o-p-audit) | 保留归属、顺序和 23 项类型化裁决。绑定变化时复查所有者、父区域与首错。 |
| [P–Q](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#p-q-audit)、[Q–R](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#q-r-audit) | 按原始身份保留 338 条诊断和 99 条过程裁决。A4-NAS-002、A4-NAS-006 只重开恢复切点、出现投影和预算有变化的部分。历史 Go 结果不能代替裁决。 |
| [S](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#s-length-audit)、[T](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#t-joint) | 保留四处前缀冲突与父区上界。S 倾向 Relay Key Request 使用 LV-E。RC1 在该处采用 LV。本见证排除双字节分支，拒绝后不得换宽重试。标准冲突仍待协调。 |
| [U1 端点](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/t-u1-endpoints.csv)与[列表](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/t-u1-lists.csv) | 按路径和端点方向关联。22 个路径的 28 个端点中，25 个对应 19 个 SEND 使用位置。另三项显式未决。保留 94 个原行号及适用范围（S 43、C 33、B 4、U 8、R 5、E 1）。历史 14,017 次解码及 1,957 次编码对照不能转记为 RC1 结果。 |

三个保留下限涉及 DeregistrationRequestUeOriginating 和 RegistrationRequest 的移动身份，以及 PduSessionEstablishmentRequest 的端口管理信息容器。后续分范围裁决见 [A4 增量](#a4-delta)。SEND 限制不能推出接收拒绝。

### 描述符与映射证据

使用全新 Python 3.14 进程与 [RC1 依赖](../../../../../experiments/poc/nas-rc1/requirements.txt)。在仓库根执行[检查器](../../../../../experiments/poc/phase3/check.py)命令 `python -B experiments/poc/phase3/check.py NAS`。libprotoc 35.1 和 protobuf 7.37.1 下，包含导入的描述符集 SHA-256 为 `4f03e8cc7839a8f3a3cc18b3a1e3be673a5ae3148ffc6942fbc16ae0d18fb6c3`。注册表选项序列化后的 SHA-256 为 `d309af80ece750aa70441c55b9a03b050d98f247ed7936203025766caa06699a`。

A5-COMMON-002 与 A5-COMMON-003 的检查覆盖 2,346 个文件、消息及字段宿主上的 2,410 个长度定界选项。未注册时往返，注册后按宿主、编号及载荷逐项复读，结果一致。注册前 DiscardUnknownFields 将其清空。注册后注入字段选项 52063，序列化仍保留，ListFields 不可见。分类完成前保留输入和出现证据。影响线缆的未知选项未分类时，须在发布计划前拒绝。这是 Python 观察。原始字节区间与负控见[后续核对](#phase3-witness)。选定的 Rust 解析器仍需验证。

[字段索引](../../../../engineering/profiles/nas/schema-fields-v8.csv)按文件、路径和字段号双向关联。669 行的格式、M/C/O、顺序、条件编号和已记录标签均匹配。表外只有接收容器 PduSessionModificationRequest.unknown_information_elements（#100）。833 个[规则编号](../../../../engineering/profiles/nas/schema-rules-v8.csv)均匹配种类和就绪状态。四处容量冲突与已有标记一致。双方同时遗漏的协议要求无法由此发现。

### 有界见证与后续工作

| SourceContract | CoreSyntax 与候选 ProfilePlan | 检查或拒绝 |
|---|---|---|
| AuthenticationRequest.abba #7，表 8.2.1.1.1，LV，值长 2–255 八位组 | C2 → C3 → C1。在 p 读一个长度八位组，返回 p + 1 + n。发送先测量后写出。 | n 为 2 或 255 时保留后继 0x21。拒绝 n 为 1、父区短一字节或发送 256 八位组。ABBA 分方向检查仍属 A4-NAS-007。 |
| RelayKeyRequest.relay_key_request_parameters #6，描述符 8.2.34.1.1，原表 8.2.34.1，LV，来源 21–65536 | 相同外框与容量取交集得到 21–255。保留原始冲突及出处。 | 21、255 在结构上可容纳，20、256 不可容纳。委托内容可能进一步收窄范围。 |

本次只做有限长度和游标检查。A4-NAS-001 仍由 NAS Profile 评审者双向核对独立要求，涉及共享字节、QoS、CE-18 和条件恢复。编译评审者负责 A5-COMMON-004、A6-COMMON-001 和 A6-COMMON-002 下的相对作用域及孤立 IR、计划节点检查。未主张运行时支持、再分发许可或证明完成。

<a id="a4-delta"></a>
## A4 · 570ea14c 的原始反例

**#7 · 有限核对，尚未验收。** [检查器](../../../../../experiments/poc/phase3/a4_delta.py)复用 #36 的生成目录，读取 python.pb 清单，按真实使用位置展开选项并读取规则。清单仅供核对。A1 来自下列独立条款和既有裁决，A2–A3 来自同版声明。比较对象限于局部结构、守卫和游标。假定父区有效、其他字段满足前提、预算充足。原检查要求复现差异。[修订检查](#a4-repair)要求排除相同反例。

### U1 的三个保留下限

沿用[端点原表](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/t-u1-endpoints.csv)的三条 keep。TS 24.501 V19.6.2 [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1) 明确第六列长度只供参考。以下数值均为值八位组。分开判断有效发送值的必要下界、可达到的最短值和接收拒绝策略。

| 使用位置 | 新增独立依据 | 裁决 |
|---|---|---|
| [注册](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.6.1)与 [UE 发起去注册](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.12.1) 的 five_gs_mobile_identity | [初始注册](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.2.2)、[更新](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.3.2)、[去注册](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.2.2.1)按场景选择身份。[§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4)中 GUTI、所列 PEI 均超过 4，IMSI 型 SUCI 在方案输出之前已有 8。其余三种 SUCI 用 [NSI](https://itecspec.com/3gpp/rel-19/23.003/s/28.7.3)、[GCI](https://itecspec.com/3gpp/rel-19/23.003/s/28.15.5)、[GLI](https://itecspec.com/3gpp/rel-19/23.003/s/28.16.5) 的 NAI（TS 23.003 V19.6.0）。用户名、分隔符和域名至少占三个八位组，另有首字节。 | 两个 4 均可作所列发送分支的必要下界。未证明 4 可达。保留位置约束。值 `11 61 62 63` 满足长度但缺少 NAI 分隔符。No identity 的一字节形式不适用这些发送选择。不能据此收紧共享类型或推导所有接收处置。 |
| [建立请求](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.1.1)的 port_management_information_container | [§6.4.1.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.2)规定传递 DS-TT 提供的内容。[TS 23.502 V19.7.0 §4.3.2.2.1 步骤 1](https://itecspec.com/3gpp/rel-19/23.502/s/4.3.2.2.1)将其关联到端口能力。[TS 24.539 V19.3.0 §5.2.3.1](https://itecspec.com/3gpp/rel-19/24.539/s/5.2.3.1)、[§8.6.1](https://itecspec.com/3gpp/rel-19/24.539/s/8.6.1)及 [§9.3](https://itecspec.com/3gpp/rel-19/24.539/s/9.3)给出能力消息的一字节类型、两字节长度和 k 个双字节名称。 | 能力形状的值长为 3 + 2k，1 ≤ k ≤ 32765。5–65533 的奇数仅为形状候选。6 和 65535 可装入外框但不符合该形状。保留 5。未证明所有建立场景都唯一选择此消息。三个修改位置仍保留 1，不将奇偶约束下推到[公共 IE](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.27)。 |

### A4-NAS-007 · ABBA 与前一字节

[请求](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.1.1)为 M/LV，[结果](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.3.1)和[安全模式命令](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.25.1)为 O/TLV，标签 0x38。[类型](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.10)给出值长 2–255。三处各比较所有 256 个长度码、后继和短一字节父区。检查正常接收保留原值，局部终点分别为 1+n、2+n、2+n。请求第 4 字节低半为 [ngKSI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.32)，高半为备用。256 种原始字节的切片都从第 5 字节进入 LV。仅检查位置，不表示每种备用位和键值都合法。

[§5.4.1.3.2](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.1.3.2) 的请求发送过程要求 `02 00 00`。结构仍可表示 `02 00 01` 和 `03 00 00 00`，两者须能按原值接收。[结果](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.3.2)和[安全模式命令](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.25.7)遇到 EAP 成功时的包含义务仍由过程层负责。外框比较通过。完整发送符合性须另证过程层实际保证这些条件。

### 沿用 #28 的裁决，只检验 RC1 是否仍受影响

| 义务与原裁决 | RC1 反例 | 处置建议 |
|---|---|---|
| A4-NAS-001 · [SUCI](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#cu-nas) | 共享首字节低三位为 1。备用位清零的 `41/51/61/71` 对应 SUPI 格式 4–7。按 [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) 接收时按 IMSI 解释，两个原始分支谓词均未命中。 | 在祖先绑定处区分原码和接收解释。保留原码，普通发送域不扩大。 |
| A4-NAS-002 · [CE-18](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#placement-audit) | [§9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) 的长度 5 应覆盖位置 1–5。RC1 只覆盖 1、5。影响配置更新命令、网络发起去注册请求、注册接受和拒绝。 | SD 守卫候选 {4,5,8} 恢复覆盖。父区只剩 4 时拒绝，禁止借用后继。未验证整组恢复。 |
| A4-NAS-003、A4-NAS-004、A4-NAS-005 · [QoS](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#qos-cases) | [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 操作 6、过滤器数 0。在建立接受、修改命令及修改请求引用的同一规则中，`01 00 01 C0` 与 `01 00 02 C0 01` 都不满足 RC1 的两个双向守卫。两字节尾为正控。 | 先限定规则终点，再由剩余 0、1、2 字节选择尾部。第二字节不能单独出现。后继 `02 00 01 40` 不提供尾部。该片段只验证边界，不推论完整过程有效。 |

以上为修订前状态。A4-NAS-006 仍沿用 Q–R 的过程边界。A4-NAS-008 至 010 保留既有输入与存在性审计。未变更原始规则、生产实现或通用语法。

<a id="a4-repair"></a>
## #39 · NAS 实例整改与反向覆盖

**范围。** 以上三项反例固定在 570ea14c。后续以[修订后的 NAS 规则](../../../../../experiments/poc/nas-rc1/profile_delta.py)和[增量检查](../../../../../experiments/poc/phase3/a4_delta.py)为准。输入仍为 73b5a7c 的 v8。833 条有序载荷中 721 条逐字节一致。另有 49 条结构修订、四条说明修订和 59 条仅调整版次。委托与 Type 6 增量见[最终评审](#nas-acceptance)。原三项涉及六条结构化修订和一条说明。委托增量涉及八条 TV、一个 SOR 形状绑定和两条布局说明。AA 另修改一个配对规则。[两条路由条件修订](#routing-delta)增加一次类型存在性读取。[其余标签修订](#tagged-closeout)涉及 25 条，增加三次读取。保留原始说明索引用于追溯，不执行其中的旧断言。通用语法和业务 PB 身份不变。每个入口有 489 个条件目标、784 次绝对字段引用和 205 个布局宿主。SUCI 拆分增加目标与祖先读取各一次。[尾部修订](#tail-acceptance)涉及四条规则，增加三个方向目标引用。

| 承接 #28 的义务 | 改动与实测 |
|---|---|
| A4-NAS-001 · SUCI | 同一祖先的原码控制分支。发 IMSI 用 0，收 IMSI 接受 0、4–7，NAI 两向为 1–3。两方向各检查 32 个 SUCI 首字节投影。生成的 Python PB 往返保留八种显式格式码，包括零。方向重叠和未指定均拒绝。未验证完整身份内容。 |
| A4-NAS-002 · CE-18 | SD 改为 {4,5,8}。16 种长度 × 10 个父区切点只在 {1,4,5,8} 精确覆盖且空间充足时通过。撤销 5 会重现缺口。四处可选 TLV 均对照单组 `68 07 00 50 01 02 03 04 05`。长度改为 06 并移去最后一个值字节，条目越界时省略整个可选 IE，停在偏移 8，不借后继。范围限类型 0、计数码 0 的该组恢复。 |
| A4-NAS-003、A4-NAS-004、A4-NAS-005 · QoS Rules | [QC 见证](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#qos-cases)沿用原编号。操作 1、4 允许 0–15 项，3、5 要求 1–15，2、6 必须零项。只在规则的两个包装调用点绑定 COUNT。P 为优先级，Q 为共享字节。新建要求 PQ，删除无尾，修改允许空、P、PQ。核对 128 种操作与计数、64 种三字段存在性（14 种合法）、32 种接收余量。标识列表在 P 前停止。完整项不得借后继规则。 |

**恢复。** 复用 [Q 的 tail~U-0-1-50](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/p-q-adjudication.csv)。在 `2e0101c97a0005010002c150` 中，首错为计数矛盾，位偏移 84，证据止于字节 11，恢复到 12。附加后继不改变结果。以相同局部内容对照三处使用点。在可信外框内，[可选语法错误](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1)按缺席处理，[必选错误](https://itecspec.com/3gpp/rel-19/24.501/s/7.5.1)保留为必选错误，[条件错误](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.2)另判。父区不完整时停止。预算和未支持域不转成缺席。子项前或尾部提交前失败不发布暂存规则。A4-NAS-006 仅观察同一 QRI 两种顺序，过程决策沿用 [Q–R](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#q-r-audit)。未重放整套诊断，未验证完整预算等价或网络侧 QFI 取值。

**反查。** 从 TS 24.501 V19.6.2 消息表选取独立期望，按表号、方向、类型、M/O、格式、标签、重数和长度核对。第六列按 §8.1 作参考。身份 10 处（含 [Relay](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) 嵌套）、CE-18 四处、QoS 三处、ABBA 三处、TV 十处。沿生成类型边反查 36 个入口与规则配对，并与[原路径](../../../../engineering/profiles/nas/schema-paths-v8.csv)比较。删一处、错接一处的负控可区分漏项和多项。身份类型可达不代表每个位置都允许 SUCI。

上述 30 处含两处原始前缀矛盾。[建立接受](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) 的 QoS 值上限 65536 超过两字节容量。Relay 的 65536 超过当前一字节容量。另查两处 Service-level-AA 位置。[四处容量裁决](nas-framing.zh-CN.md#conflicts)已接入生成版。四项来源均保留。受限 LV 不自动改读 LV-E。[八条 TV 修订](delegated-structure-inventory.zh-CN.md#a4-handoff)通过十处位置核对。[SOR 形状表与未知组件](incomplete-rule-impact-audit.zh-CN.md#a4-restricted)覆盖六个源配对。生成版仍有两条 INCOMPLETE，即一个委托和一个布局。本节只补有限差异。完整独立要求反查、未支持域处置、方向相关值域和实际执行保持仍待证。

<a id="a4-closeout"></a>

## A4 · 独立要求反查与剩余范围

**证据边界。** 沿用 #28 的[原文表行](../../../../engineering/profiles/nas/schema-fields-v8.csv)和[结构关联](../../../../engineering/profiles/nas/schema-paths-v8.csv)，保留 M–U1 的原编号、样本和反例。新增[检查](../../../../../experiments/poc/phase3/a4_scope.py)将印刷表号与数据行号组成键，从生成描述符独立取得位置。58 张表的 669 个键无重复、遗漏或新增。保留九个表号差异所涉及的 50 行。仅解码的 #100 容器单列。核对方向、顺序、字段号、M/C/O、格式、标签、别名、条件 ID 及 427 个 IE 类型条款。

**长度。** 519 行有限整字节范围含四处已裁决的容量差异。[47 行上限 n](nas-framing.zh-CN.md#open-v19)另按 IE 正文核对。102 行为半字节。保护封装的一行保留测试模式例外。以上合计 669。逐项追踪类型引用和规则依赖得到 2,148 对来源与规则，两个方向差集均为空。这只能发现相对旧清单的漂移。原清单和生成版同时漏掉的条款无法靠集合相等检出。

| 原义务 | 本轮处理 | 验收仍需 |
|---|---|---|
| A4-NAS-001、A4-NAS-014、A4-NAS-015 | 完成上述表行和关联核对。区分原始与生成就绪状态。 | [本轮差集](#phase3-exit)已关联。保留结构引用与动态可达的区别。 |
| A4-NAS-002、A4-NAS-012、A4-NAS-016 | [受限切点](incomplete-rule-impact-audit.zh-CN.md#restricted-preservation)覆盖两条剩余规则。 | 按方向组合重复、未知、恢复与后继。编译评审核对实际保持。 |
| A4-NAS-003 至 A4-NAS-005、A4-NAS-007 | 沿用 QoS、ABBA 和 Q 的作用域与反例。 | 保持有界结论，补联合执行见证。 |
| A4-NAS-006、A4-NAS-011、A4-NAS-013 | [AA 下限和过程投影](nas-framing.zh-CN.md#aa-direction)已分离。 | 核对外部值域与版本、过程证据及[Relay 约定](nas-framing.zh-CN.md#length-decisions)的对端互通。 |
| A4-NAS-008 至 A4-NAS-010 | 沿用 367、14、638 三组结果。 | 仅在映射变化时重查受影响的联合恢复和缺席语义。 |

[NEWNAS 同版核对](../newnas/newnas-schema-mapping.zh-CN.md#reverse-v05)单列。上述结果不关闭 #7，不替代通用义务或 IR 与计划见证。

<a id="routing-delta"></a>

### 开放长度位置的三条可执行条件

47 处中 14 处无条件绑定，30 处只带语义元数据。其余三处都是 Additional information（IEI 0x24）。沿用 [#28 的裁决](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#presence-nas)及[台账](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/presence-audit-v8.csv)第 109、114、122 项。下表类型均为十进制。三处均为 O，发送要求不产生接收缺失错误。

| 位置 | 生成版的发送条件 | 过程证据与限制 |
|---|---|---|
| [上行传输](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.10.7) | 保留 3、12 ⇒ 存在。 | 7、11 另看[过程](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.2.2)是否提供路由信息。 |
| [下行传输](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3) | 原双向集合含 7。改为只在发送时检查 3、11、12 ⇒ 存在。 | [§5.4.5.3.2 k 及注 3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2) 中，7 在 AMF 终止时省略，在 LMF 转发时携带对应路由。类型 11 的 m3 规定原因 94，未据此推断可省略，保留消息条款，见[过程边界](#tagged-closeout)。 |
| [控制面业务请求](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.30.10) | 原双向比较未先检查父字段。改为只在发送时检查存在 ⇒ 本消息有效类型存在且为 7。 | 这是必要条件。不能由 7 推出必带。类型缺失不读取默认零，不借用小数据容器的类型。 |

[增量检查](../../../../../experiments/poc/phase3/a4_prose.py)从生成绑定读取作用域、关系、目标和四位码集。分别比较 32、32、34 个存在性组合。控制面额外含类型缺失。下行 7 的两种形状均通过公共检查，再用五个过程实例检验省略、提供及路由值替换。公共接口不增加 Context。这里只验证单条关系，未授权保留码，也未关闭其他条件字段的逆向要求。

<a id="tagged-closeout"></a>

### #28 第 93–122 项在生成版的裁决

**差集。** 从当前 58 个根枚举带 IEI 且绑定可执行条件的字段，与 [#28 台账](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/presence-audit-v8.csv)按目标和规则 ID 双向匹配。只取原编号，不重做过程调查。30 处中 27 个 O 均只检查发送，含原有 3 个、前节修订 2 个、本次修订 22 个。接收不因 O 出现或缺失诊断存在性错误。语法错误、过程处置与外部许可仍分开判断。[§11.2.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.4) 分别要求 C 的存在和不存在有充分静态条件。

**第 108、113、121 项。** [上行](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.10.2)与[下行](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.2)在类型 1、8 要求外层 PDU session ID。[控制面](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.30.5)只由有效类型 8 触发。保留 BOTH，关系改为 SUFFICIENT_ONLY。发送缺失违反条件。接收按 [§7.7.2](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.2) 报条件缺失，后续 UE 与网络处置有别。96 个原始组合有 5 个缺失，另 43 个反向禁止没有独立依据，排除 0、13、14 后为 34 个。去掉反向推断不授权这些发送。另测控制面类型缺失两种形状。[小数据](https://itecspec.com/3gpp/rel-19/24.501/s/5.6.1.2.2) 内的 ID 和[多载荷](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39)条目不充当外层证据。

**第 97、98 项。** [建立拒绝](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.3.6)与[过程](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.4.1)合读。50、51、57、58、61 允许无退避定时器携带重试指示，带定时器分支排除这五值。第 94 项的限制仍适用。[修改拒绝](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2)另有[拥塞分支](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.2)。26、67、69 在结构层不一律禁带退避定时器。[高优先级及紧急例外](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.1)在过程层禁止。逐码对照两个分支、原第 100 项及 12 个优先级和紧急组合。保留原因码及指示内容的独立处置。

**第 114 项的类型 11。** [下行发送](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2) m2 要求 LMF 路由，m3 退回未转发的 UPP-CMI 并带[原因 94](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.4)。m3 没有明确豁免 [§8.2.11.3](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3)。RC1 保留发送必带路由，缺少真实路由时不合成，也不宣称覆盖这类 m3 发送。[接收](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.3)在原因 94 时向上层报告未授权，路由有无均不改为普通转发。无原因且缺路由的过程行为不在见证内。

**证据。** [检查器](../../../../../experiments/poc/phase3/a4_prose.py)核对实际作用域和条件树。发送的 MAY 前提仍是受限支持域，未证明反向禁令。保留已知的协议矛盾、独立委托值域、其他嵌套恢复和真实执行保持义务。Actions 的 nas-rc1 工件包含生成源码、Python 类、描述符、58 个入口和 SHA256SUMS。

<a id="nas-acceptance"></a>

## NAS A4 · 声明子集最终验收评审

**结论。** 生成候选通过下列范围的结构检查，完整实例验收仍开放。沿用 [M–U1 清单](#phase3-delta)、#28 第 114 行、重复与乱序规则以及[受限分支](incomplete-rule-impact-audit.zh-CN.md#a4-restricted)。[新增检查](../../../../../experiments/poc/phase3/a4_acceptance.py)只在实际字段边界组合这些情形。证据来自描述符投影与独立预期，不能推导外部执行或 IR/Plan 保持。

| 问题与条文 | RC1 裁决 | 证据边界 |
| --- | --- | --- |
| [委托清单](delegated-structure-inventory.zh-CN.md#owner-review) | 115 条规则、123 个字段对齐。TimeDuration 固定三字节，3C 扩至 V = 7，PSI 码域显式化。 | 标志、应用值、分支绑定和过程仍由委托方核验。宽度未知的过滤组件继续排除。 |
| [Registration Accept](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1)、[未知标签](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.4.1)、[必须理解](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.5) | 发送外层 7D 需事先知道对端能正确处理。其内部独立 TLV-E 表只有 01–04 已知。RC1 将未知分支限定为接收。定界完整的未知 46 连同值内伪标签跳过。遇 7E/7F 按[§7.5](https://itecspec.com/3gpp/rel-19/24.501/s/7.5)上报，之前不发布结果。 | 不把例外表套到其他容器。01 的 P07 见[分位置裁决](#p07-exit)。[IE 定义](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96)允许零个 LADN 表示删除，此位置表列总长至少 15。本例不据此放行空 01。 |
| [顺序](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.2)、[重复](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.3)、[局部语法](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.3.1) | 首个 02 畸形仍占首次位置，后一个 02 不补救。正序 03、04 各处理一次，先 04 后 03 只取 04。完整 7D 内的短尾头或残值丢弃，保留有效前缀并从 4B 继续。 | 外层被截断时无可信后继。预算耗尽时停止，不发布中间结果。这里只覆盖单个父区的有限组合。早期合法短格式另需依据。 |
| [Relay 使用位置](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1)、[共享 IE](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89)、[CP-PRUK ID](https://www.etsi.org/deliver/etsi_ts/123000_123099/123003/19.08.00_60/ts_123003v190800p.pdf) §28.7.11 | 使用位置保留 [LV 21–255](nas-framing.zh-CN.md#length-decisions)，共享上限 65535。服务码、随机数与 UIT 共 3 + 16 + 1 字节。UIT 0 携带两字节 SUCI 内长。UIT 1 至多剩 235 字节，即使 NAI 自身上限为 254。 | 合成整帧覆盖两种身份及对端宽度不一致。禁止探测、重试或全局切至 LV-E。互通验收须指明采用此 LV 约定的对端版本并提交两分支抓包。标识分配与合法性由外部负责。 |
| [附加信息](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3)、[下行 m2/m3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2) | 类型 11 保留发送触发条件。m3 退回载荷并携带原因 94，条文未明确豁免 24。发出前由过程层提供可用路由。缺失、为空或超长均不支持发送。 | 不得根据原因 94 虚构路由。这是保守的 Profile 支持边界，公共 Codec 不引入过程上下文。 |
| [接收](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.3)、[条目选项](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39)、[可选项语法](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1) | 有效 58 5E 即使遇到缺失或畸形的 24 也报告未授权，不作正常转发。两者皆无时不支持转发判定。首次出现即占位。嵌套选项先计数再忽略未知 7E，嵌套原因另有长度字节。 | 三条目分别带路由、缺路由、带原因 94。不从相邻条目或外层借路由。截断时不读下一条。路由存在本身不证明已授权。 |

**完整实例验收证据（[分阶段要求](#phase3-exit)）。** 协议评审需消解所列冲突或明确接受收窄范围。委托方提供值域向量，集成方提供对端证据。编译评审还需验证准入和执行保持上述行为、停止位置、首错与预算。暂不宣告 NAS 全域符合或第三阶段完成。

<a id="phase3-witness"></a>

## 第三阶段 · 建议保留的验收证据

**受限范围已评审，完整验收待定。** 关联[统一评审索引](../README.zh-CN.md#phase3-review)、[A4 边界](#nas-acceptance)与[既有证明义务](../../../../engineering/verification/traceability/TRACEABILITY.md#assurance-map)。固定 v8 输入与修订后的 RC1 作者版分开。后者描述符 SHA-256 为 `28433c3102e0f91b40babd4c5b99bf39a641e5cda2221f13c506f11059cbc55e`。输入、选项族或生成器变更时，按影响范围复核。

**A5-COMMON-002 与 A5-COMMON-003。** [原始字节核对](../../../../../experiments/poc/phase3/source_spans.py)使用固定 Python 工具链。Actions 工件 `phase3-NAS` 提供原始 schema.pb 和 source-spans.json。每个三元组依次为描述符集内从零开始的标签起点、载荷起点和排他终点。按文件与宿主路径、适用时的 PB 字段号、扩展号及被扩展类型定位。原始出现项与未注册扫描、类型化载荷对照。2,410 处扩展和 833 个有序注册规则区间均一致。不同扩展可属于同一宿主。

两个同名单值消息扩展在 Python 中可能只显示一个字段。因此字节核对独立读取原始输入。11 项负控覆盖重复扩展、嵌套单值重复、外层及嵌套未分类标签、宿主错误、线型错误、值截断、变长整数截断或溢出、零字段号和未解释选项。负控范围限于选项区域，尚未验证通用解析器或未来 Rust 实现对畸形输入的处理。

<a id="atomic-snapshot"></a>

**A5-COMMON-001 · 固定输入的失败原子性。** [完整描述符集检查](../../../../../experiments/poc/phase3/source_spans.py)使用私有 Python 对象暂存并在最后替换结果。分别在首次加载和已有有效结果时注入七种输入变化。末字节截断、追加未完成的变长整数、文件重复、注册表缺失、未分类选项、末条规则变化和非注册表文件改名分别检查。每套 14 次失败。首次失败不发布，替换失败保留原对象和内容。两轮后均能重新接纳固定输入。见 `source-spans.json` 中的 `atomic_slot`。[初版负控](https://github.com/odango-chan/jiesheng-codec/actions/runs/52905707151)误将末尾的注册表改名，先触发缺注册表。改用其他文件后才覆盖独立摘要漂移。此证据只覆盖两套固定输入的 Python 暂存过程。没有验证生产解析器、并发发布或任意工件的失败原子性。

**A6-COMMON-001 与 A6-COMMON-002。** `phase3-NAS-RC1/plan-witness.json` 的[局部见证](../../../../../experiments/poc/phase3/plan_witness.py)从八个 v8 字段键关联到生成事实、局部构造器节点和带来源回指的索引槽位。五个根指五个使用位置，不代表五条完整消息。先按字段键比对原始索引，再核实候选摘要后读取绑定。

| 协议要求 | 映射与反查 | 边界 |
|---|---|---|
| TS 24.501 §§8.2.1、8.2.3、8.2.25、9.11.3.10 | 位置 7、8、13 直接映射 LV 或 TLV。C3 分别保留标签、边界、顺序及条件引用。无损规范化后共享一个 C1 ABBA 余量节点。核对 12 个长度与位置组合。 | ABBA 值域委托。可选位置的过程元数据仍属外部。 |
| §9.11.4.13 和 [QoS 裁决](#a4-repair) | C1 按实际位段读取操作和计数。两处 C6 绑定保留各自的列表宿主。遍历 256 个字节核对列表选择与所选计数。 | 使用修订后的计数规则。没有选中列表不能推出整条规则成功或尾部合法。 |

双向检查根可达性、有序边、构造器和参数。八项变异覆盖孤立 IR、额外槽位、非法索引、顺序改变、绑定丢失、根丢失、两层构造器同时漂移和错误回指。八个槽位只计本次投影。[准入与编译](../../design/schema/compilation-design.zh-CN.md#ld-u)仍需全域带守卫作用域和孤立项核对、受支持出口、恢复、首错及计费前缀保持。样例未证实新增通用能力缺口。原始缺陷、委托值域和不支持分支沿用 A4 裁决。

<a id="compilation-audit"></a>

### RC1 全量声明路径与有限执行对照

沿用[固定输入和局部见证](#phase3-witness)。本轮只补 A5-COMMON-004、A6-COMMON-001/002/009 的结构证据，接收域增量单列于[尾部裁决](#tail-acceptance)。见 `phase3-NAS-RC1` 的 `scope-review.json` 和[检查程序](../../../../../experiments/poc/phase3/scope_review.py)。

**计数单位。** 按 PB 类型引用从各入口展开，CHOICE 每臂和列表元素类型各计一次。字段路径包含非线缆声明。以路径、所属类型和字段号为键，与共享槽位图从入口反查的多重集比较。核对顺序、真实 oneof、子类型和规则引用。改变字段号、顺序、分组、子索引或规则边，五项负控均被拒绝。图中没有孤立类型或遗漏路径。这里不计物理计划大小，也不假定每条路径可以执行。

| 范围 | RC1 实测 | 裁决 |
|---|---|---|
| 461 类型，1,930 字段 | 58 个消息入口到达 435 类型、5,873 条字段路径。另 6 个独立 IE 入口补 26 类型、82 条路径。共 1,839 次类型出现，5,955 条路径。 | 后 26 类型与已存库清单一致。独立入口不能据此变为消息路由。 |
| 规则与布局 | 消息闭包引用 795 条规则，独立入口新增 38 条。205 个布局、903 步，核对 606 个字段、30 处分组和 24 个长度来源引用。 | 833 条包含出处引用和元数据。引用不授予执行权。 |
| 条件 | 489 个目标。317 次字段引用含相对 215、具名 102。展开后本层 722、祖先 52、子级 53、同一祖先下其他分支 12，共 839 次。 | 在调用路径上查找最近的适用宿主，拒绝缺失或有歧义的候选。全部找到结构位置。 |
| 判别来源 | 726 次字段来源含同级 691、祖先 30、内嵌 IEI 5。另有 104 次线缆类型字节。 | 逐路径核对宿主关系。线缆证据不虚构 PB 来源。 |

**读取时机。** 比较两条路径首个分叉处的编码顺序。元数据 27 次在前、11 次在后，均不调度。其余 793 次在前、8 次在后，后者均为发送读取。前者仍须证明守卫成立及值已就绪。后者按 RC1 的实际方向、表达式和布局核对以下 36 组，不复审 M–U1 和 #28 已裁决的协议要求。

| 较晚来源 | 对照 | 调度限制 |
|---|---|---|
| RegistrationRequest 与 ControlPlaneServiceRequest 各 1 次 | #28 行 104、120。两个消息各 4 组。仅发送时，容器存在要求类型存在。 | 计量时检查输入存在性。该单向规则不禁止只有类型，也不增加接收缺失错误。 |
| IPHC 配置 4 次 | §9.11.4.24。4 组验证发送类型与容器同现。类型占值第 4 字节。 | 接收先取得独立值区终点，再定位三字节固定部分后的扩展。不能先读未来容器来决定是否进入。仅剩类型字节时按[尾部裁决](#tail-acceptance)保留类型和容器缺席。 |
| 独立 EcsAddress 2 次 | §9.11.4.34。8 组核对发送指示块条件，16 组核对已选块中的 EAMI、ESPILI 与两子项的关系。 | 未指定地址时余量交上层。已指定时须先界定地址和空间有效性内容，再由剩余区间识别指示块，按标志分别读子项。缺少指示块不能读取默认标志。 |

**首错和回滚。** A6-COMMON-004/006 的[预算对照](../../../../../experiments/poc/phase3/charge_cuts.py)沿用 §9.11.4.13 的结构投影。在偏移 0、3 先放一条合法规则，第二条从两种成功候选和七种故障中选取，并在父区外追加有效字节。仅计过滤器访问和规则暂存。逐个检查从零到所需预算再多一步的上限。72 组中 36 次在预计位点拒绝计费、28 次返回原结构错误、8 次完整提交。失败均无部分值，观察终点未越过父区。见 `charge-cuts.json`。

仍须在选定解析器和完整编译链上验证失败原子性、受守卫的可用性、委托、恢复、全部计费事件以及发送计量与写出的一致性。上述有限检查不改变证明状态。

<a id="guarded-review"></a>

### A5–A6 · 守卫、计划反查与恢复

**评审范围。** 沿用[上一轮路径](#compilation-audit)、M–U1 的类型与位归属、[#28 的循环分类](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#cycles-nas)和 A4 已裁决的接收策略。固定输入未变，候选采用下列尾部修订。以下检查使用生成的 RC1 候选。A5-COMMON-004/006 与 A6-COMMON-001/002/004/006/009 的证明状态不变。

**声明双向覆盖。** [声明 IR](../../../../../experiments/poc/phase3/declaration_image.py)记录类型、真实组、值或子调用、重复、原始 PB 选项和展开参数。按出现顺序保留显式默认、重复下标和扩展身份。计划以整数引用调用和参数。由入口反向还原分组和字段，再与 IR 和输入逐项核对。检查 461 个类型、1,930 个字段、35 个真实组、833 条关联规则和 1,023 处直接规则引用。每个参数位置恰好使用一次。九项负控覆盖两类字段参数、规则内容与引用、守卫、读取表、IR 根、入口与索引。见 `phase3-NAS-RC1/declaration-plan.json`。这里的 IR 表达声明绑定。完整 CoreSyntax 求值、每条恢复出口和可发布 ProfilePlan 仍待验证。

**受守卫读取。** [方向检查](../../../../../experiments/poc/phase3/directional.py)将 801 次非元数据字段读取和 830 次判别取证分开计入同一张表。1,442 次来源结构在前，104 次直接取线缆类型字节，8 次按发送输入求值。其余 77 次包括 57 次条件读取和 20 次选择器读取，分类如下。方向为 BOTH 的引用只计一次。

| 来源 | 次数 | 启用依据及未取得值时的处置 |
|---|---:|---|
| SUCI | 50 | 30 次条件、20 次选择器共用本次身份的格式。仅身份类型 1 启用。不得借用同型祖先的另一实例。 |
| SOR | 10 | 更新分支和头部位的守卫相同。Registration Accept 有 5 次候选。Registration Complete 的 17 字节上限容不下至少 19 字节的更新，排除另 5 次。 |
| 显式父级存在 | 9 | RTP 标志 4 次、控制面类型 2 次、原因 2 次、请求类型 1 次。先看对应父级是否保留。缺席或已忽略时停止合取求值。 |
| 可选载荷类型 | 6 | 注册和控制面各 3 次。先取同次调用的有效键。未决时停止，缺失或被忽略时不做类型化解释。0、13、14 不能通过补集进入普通载荷。另对两个必选载体做相同的键检查。 |
| ECS | 2 | 已知前缀且已选指示块时才读标志。未指定地址不进入该块。 |

在已列前提下，405 个未启用情形跳过。82 个启用情形在仅有其他实例的值时报告不可用，补入本实例显式零后可取值。可取值不表示值合法。另有 72 次键未决或排除、36 次载荷分支对照。未证明所有先行来源在任意恢复后均可取值。

**历史反例已裁决。** [新候选](#tail-acceptance)在接收时分别保留 IPHC 仅类型和 ECS 显式零指示。发送限制继续生效。

**计费。** [前缀检查](../../../../../experiments/poc/phase3/prefix_review.py)在[预算合同](../../design/schema/semantic-contracts.zh-CN.md#charge-contract)下比较源路径与索引路径。每条声明路径分别投影接收、计量和写出。只计进入、选臂、一次元素尝试和返回。按事件比较身份、增量、累计值和在用峰值。某维需求从 p 增至 q 时，在其他前提满足时，限制位于 [p,q) 会在此步首次失败。每次用 q−1 回放，同时压低后序维度的额度，核对首个失败维度和未变的已付前缀。17,865 条投影、172,089 个事件、190,482 个阈值区间。五项轨迹变异全部检出，含总费用相同而扣费时机不同的反例。

**7D 组合恢复。** 复用 [A4 的独立结果判定](../../../../../experiments/poc/phase3/a4_acceptance.py)。在 §8.2.7.54.1 下，从长短两种 02、03、04、含伪标签的未知 46、7E、7F 中取一至三项，组合四种尾部，另测一次父区截断。1,597 组中 620 组在已验证终点交接 4B，976 组上抛，1 组截断停止。按物理出现计数。畸形首项仍占用名次，后项不能替换。观察记录与保留值分别处理。逐维回放 38,677 个拒付阈值，另在 15,990 个动作前逐一注入失败，均不返回部分值。本组未执行 4B 正文或 P07。[P07 增量](#p07-exit)单列。见 `directional.json`。

**剩余责任。** 编译评审方须给出选定解析器的原子拒绝和完整构造器调度。还需覆盖实际重复次数、前瞻与重读、委托预留和核账、诊断存储及任意深度恢复。上述成本是投影单位。静态路径不保证可构造整包。没有证据授权扩大 A4 或启动生产实现。

<a id="tail-acceptance"></a>

### IPHC 与 ECS · 接收边界裁决

**结论。** 沿用 [#28 的存在性分析](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#presence-nas)。旧候选 [6fe9f1d2](https://github.com/odango-chan/jiesheng-codec/commit/6fe9f1d27d4e7a52eadb37670ff8e2b5e64b014d) 的两个双向同现关系过强。修订后的 NAS Profile 在独立定界后保留两种接收形状。发送仍取较窄的可逆子集。这是项目对接收结构的裁决，条文未明确要求所有实现发送或接受这两种形状。

| TS 24.501 V19.6.2 依据 | 接收 | 受限发送 |
|---|---|---|
| [§9.11.4.24 图及表](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.24)规定有容器时须有类型，容器最多 251 字节。未给出逆向义务。 | 值长 3 时两项缺席。4 时只保留类型。5–255 时保留类型和其后 1–251 字节。例 `66 04 00 00 01 00` 的末字节是显式类型 0，容器缺席。 | 两项缺席或同时提供。存在的容器限 1–251 字节。显式空串会与仅类型产生同一编码，故拒绝。不得凭空补容器。 |
| [§9.11.4.34 图 1 与表 1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34)分别以 EAMI、ESPILI 决定两个子项，未要求至少一位置位。 | IPv4、IPv6、FQDN 的地址和空间范围已独立定位后，有余量才读指示。例值 `00 C0 00 02 01 00` 末字节为显式零指示。省去末字节表示无指示。 | 保留原有子项同现限制。子项各自符合标志。禁止按缺省零访问缺席指示。 |

ECS 仍是独立 IE。沿用表 1 的位序，保留与图 1 相反的记录。地址 15 上交余量，备用地址忽略整项。空间条件边界不明时不得搜索指示字节。以上不决定委托值域、过程义务或整包拒绝。接收专属结构原样送入受限编码时应失败，禁止静默丢弃字段。

**从声明到检查。** [生成修订](../../../../../experiments/poc/nas-rc1/profile_delta.py)分别拆分两条条件规则的方向，两个布局去掉共用的尾块守卫，保留各叶字段及顺序。`TRAILER_OCTETS` 在每个叶子进入前取当前游标到独立值终点的差。读取 IPHC 类型后重新求余量。ECS 子项先检查地址及指示存在，再读本实例标志。8 次较晚的字段依赖现均限发送。3 个接收余量测试单独计数。它们不以未来字段为来源。未改固定快照、字段号或通用语法。

[索引计划检查](../../../../../experiments/poc/phase3/tail_review.py)从实际规则读取谓词。四个 IPHC 位置各覆盖 256 个长度码，共 1,024 次。1,012 个合法长度另查截断和后继隔离。发送覆盖 10 组形状。ECS 核对 32 个地址与余量组合、15 个有效结构和 60 个子项截断。三个旧守卫替换均暴露差异。生成 PB 另查零枚举、空字节串、缺席及存在的全零子消息。见 `directional.json` 的 `tails`。未重新裁决 ROHC、PLMN 内容或空间有效性。

旧候选摘要以 `7e6b6fca` 开头。[首次运行](https://github.com/odango-chan/jiesheng-codec/actions/runs/52905263377)的两次构建一致，旧候选摘要阻止了证据混用。复核后只更新 NAS 生成版摘要。原始 v8 与独立 NEWNAS 摘要未变。

<a id="phase3-exit"></a>

### #7 最终支持范围 · NAS

**技术评审完成，建议按本表验收。** 仅覆盖固定 v8 与对应 RC1 作者版的结构映射、受限准入和代表性计划见证。沿用 [M–U1 与 #28](#phase3-delta)、[表行及规则反查](#a4-closeout)和[原反例裁决](#a4-repair)。业务语义、真实执行及对端互通分别验收。历史表格中的未决状态按原版本保留。

| 范围与依据 | 支持的收发行为 | 排除及停止点 |
|---|---|---|
| 入口及字段 | 58 个消息根，另 6 个独立 IE 种子。669 行按原表号、行号和方向定位。#100 仅为接收存储。 | 独立 IE 不自动注册为消息。结构可达不代表任一输入可执行。258 条过程条件仅保留元数据。 |
| [U1 下限](#a4-delta)与 [#28 出现关系](#tagged-closeout) | 沿用 4、4、5 的位置裁决。第 93–122 项中 27 个 O 只检查发送，3 个 C 按正向触发。 | 不把发送下限用作通用接收错误，不补逆命题。未获授权的过程仍由上层决定。 |
| [Relay 与 m3](#nas-acceptance) | Relay 位置只取 LV 21–255，共享上限 65535。下行类型 11 发送 m3 需要有效路由 24。接收有效原因 94 时报告未授权。 | 禁止探测 LV-E 或换宽重试。路由缺失、为空或超长不支持发送。原因 94 不能生成路由。对端版次和两类身份抓包后验。 |
| [恢复](#guarded-review)、[P07](#p07-exit)及[尾部](#tail-acceptance) | 首次物理出现占位。按所属容器决定局部忽略、上抛和后继。7D/01 与 78 分开定界。接收保留 IPHC 仅类型和 ECS 显式零指示。 | 外层终点不可信时停止。不得把接收专属形状静默改写后发送。保留两个 C2 局部检查。 |
| [委托合同](delegated-structure-inventory.zh-CN.md#phase3-contract)和[两条 INCOMPLETE](incomplete-rule-impact-audit.zh-CN.md#a4-restricted) | 仅交接已知区间。SOR 按选中形状定界。保留已支持的过滤组件和不选 PFPI 的分支。 | 三处 QoS 入口读到未知组件类型即停。修改请求的 Delay Budget 先核对 QFI，再在 PFPI=1 时于过滤列表前停。后者不会再次到达未知组件。两个方向均不消费或测量无界部分。 |

**反查例。** [#28 第 114 项](#routing-delta)和 §5.4.5.3.2–3 共用 `DlNasTransport.additional_information`，分别约束发送出现和过程处置。见 `support.obligations` 的 `#28/114` 与 `5.4.5.3.2-3 / 8.2.11.3`。字段 9 的回指保留两项依据。接收缺 24 不构成该 O 字段的存在性错误。完整查询方法见[统一评审](../README.zh-CN.md#phase3-review)。

**两条 Generic gap 的设计处置。** [候选绑定](#p07-exit)已核对以下 [RC1 检查](../../design/schema/semantic-contracts.zh-CN.md#basis)的局部预期。失败交给所属调用的恢复合同。

- §9.11.3.39 · `R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY` 在同一个 PayloadContainer 的 event_notification、multiple_payloads、payload_content 上检查 AtMostOne。全缺席通过互斥检查，两项存在则失败。C4 仍须按有效类型独立选支。缺失的选择证据不能当作补集命中。
- §9.11.2.10 · `R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING` 按[既有 AA 方向裁决](nas-framing.zh-CN.md#aa-direction)，接收在局部忽略前取同一容器的线序，发送取发出顺序。对 parameter_type 用 FollowedBy。0040 后须紧接 0070。单独 0070 通过此项，末尾 0040 或中隔其他项失败。禁止推导逆向配对或整包拒绝。

**P03 · Placement 设计见证。** 复用 [§9.11.3.30 的原向量](../../../../engineering/profiles/nas/placement-vectors.json)及 [LadnInformationEntry](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto)。SourceContract 保留 `R-5GMM-LADN-INFORMATION-TAI-TRAILER`、ENTRY-LAYOUT 和两条长度来源。C2 依序调用两个 C3。计划中 #1 定界 #2，#2 实际终点是 #3 的唯一锚点，#3 定界 #4 的 TAI 子调用。两段均只推进一次。原向量的 C8 标注按 RC1 消息调用边解释。

- 从偏移 3 放入 `02 01 61 07 00 00 F1 10 00 00 01`，父区排他终点为 14。#2 占 [4,6)，#3 在 6，#4 占 [7,14)。发送由两段实长派生 02、07。
- 仅改 07 为 08，拟定终点 15 超过 14。在进入 #4 前失败，不能借用后继。把 #3 锚到字段起点或另加一次尾部推进也应检出。

[局部检查](../../../../../experiments/poc/phase3/plan_witness.py)在 `phase3-NAS-RC1/plan-witness.json` 的 P03 下单列原始和候选摘要、4 个字段键、5 个局部槽位、IR 回指和八项图变异。偏移 0、3 各检查上述一对向量。父区后另放一个字节，确保越界不能靠缓冲区容量通过。仅验证区间及值长，TAI 调用槽只标明被调类型和精确区间。未执行子正文或实际写出。P07 [另行验证](#p07-exit)。[首次运行](https://github.com/odango-chan/jiesheng-codec/actions/runs/52907343906)误从行内读取基址，已改读向量集的公共属性，未改原向量。

<a id="p07-exit"></a>

### P07 与两条 C2 退出检查 · RC1 增量裁决

**位置决定长度。** TS 24.501 V19.6.2 [§9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) 允许零项。TLV-E 的三字节头包含一个标签及两个长度字节。[固定 v8](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto) 的共享类型允许值长 0–1784，嵌入分支未给位置下限。[RC1 生成修订](../../../../../experiments/poc/nas-rc1/build.py)只在该分支补齐范围，不改类型、字段身份或固定快照。

| 来源与位置 | 准入及发送 | 接收及过程边界 |
|---|---|---|
| Registration Accept [表 8.2.7.54.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1)、[§8.2.7.54.2](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.2) | 7D 内的 01 对应 Type6IeContainerEntry 字段 3。总长 15–1787，值长 12–1784。不得发送空列表。 | `01 00 00` 不触发删除。按[§7.7.3.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.3.1) 忽略已定界的错误可选项，保留首次出现名次，继续下一项。外层截断不交接。是否应提供有效区域由过程层决定。 |
| Configuration Update Command [表 8.2.19.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.19.1)、[§8.2.19.37](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.19.37) | 78 对应字段 57。总长 3–1787。保留 `78 00 00` 的显式空值。 | [§5.4.4.3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.4.3) 区分删除与缺席。缺席保留旧信息。Codec 不维护 UE 状态。非空时仍须通过条目语法。 |

**布局。** 依图 9.11.3.96.2 和表内两个子 IE 的编码引用，TAI 长度从 n+1 开始。小标题重复的 m+1 会覆盖 S-NSSAI。每项按 DNN、S-NSSAI 和 TAI 值长 d、s、t 占用 `3+d+s+t` 字节。沿用原长度域，单项外框 12–223 字节。区间只给必要条件。不得据此放行非法子长度、DNN、TAI 内容或未授权的 S-NSSAI。

[原 P07 向量](../../../../engineering/profiles/nas/placement-vectors.json)在基址 0 和 3 各查正反例和全部严格前缀。基址 0 时三个值区间依次为 [1,3)、[4,5)、[6,13)。[两处外框](../../../../../experiments/poc/phase3/a4_acceptance.py)各查值长 0–1785，共 3,572 次。[计划投影](../../../../../experiments/poc/phase3/prefix_review.py)另查 18 组，保留原 1,597 组统计。12 组交接 4B，6 组遇 7E 上抛。重复、短值、上限、459 个拒付阈值和 192 次动作回滚结果见 `directional.json` 的 `composite.p07`。

**两条历史 Generic gap。** [检查程序](../../../../../experiments/poc/phase3/exit_checks.py)从声明计划取规则、槽位和回指，结果见 `directional.json` 的 `exits`。两条均已有通用表达。保留 v8 原判及[局部谓词](#phase3-exit)，不增加通用指令。

- [§9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) 与 [§9.11.3.40](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.40) · 互斥规则可无损映射为 AtMostOne。8 个存在掩码中全缺席通过此项。C4 在同次调用另选唯一成员。四个宿主的 12 个双向守卫，按每处 16 个原码与缺席、忽略、未决三种状态交叉 8 个掩码，共 608 组。192 组无有效键，52 组通过局部联合判定。保留码 0、13、14 不得落入委托补集。
- [表 9.11.2.10.1 注](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) · v8 强制反向配对，属于源缺陷。沿用 RC1 已有修正，仅该具名规则绑定 FollowedBy。接收含中间未知码的线序与发送序列分别核对长度 0–4 的 341 和 121 个局部序列。接收 `40 60 70` 在忽略中间项前已失配。不得跨容器续配。这些是参数类型投影，不能判定空容器合法、应用值有效或整包处置。

**复现。** [首轮](https://github.com/odango-chan/jiesheng-codec/actions/runs/52908533228)两次构建的 201 个工件一致，旧摘要 `bd695b52` 阻止混用。只更新 NAS 候选摘要。[下一轮](https://github.com/odango-chan/jiesheng-codec/actions/runs/52908778314)暴露检查误取固定位宽。修正为读取布局步骤的单字节长度，存在显式位宽时另查一致性。保留 #7 受限范围确认和完整执行验证。
