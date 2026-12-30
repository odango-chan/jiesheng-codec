# 现有 NAS Schema 映射方案

[通用语法、转换与证明方案](../../design/generic-codec/grammar-coverage.zh-CN.md)

**状态：** 已核对合同、规则引用和布局清单，逐条协议语义仍待复核  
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
| PLACEMENT | 10 | Placement + 区域/分段所有权 | 通用能力候选；共享 Octet、分段重叠和空洞语义仍需审查 |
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
| Optional IE | O | 按标签分派。缺失时消费 0 字节。 | 单独保留发送条件。 |
| Conditional IE | C | 按实际标签识别出现情况，另查静态条件的适用范围。 | 保留条件的方向和来源。 |
| 重复 IE/列表 | 类似 SequenceOf 的重复结构，但不必然等同 ASN.1 SEQUENCE OF | 按 Count、Marker 或父区域结束终止；检查进度并保留顺序 | 候选映射；各终止模式需要独立合同 |
| V / TV / 共享半字节 | BitString / 定宽标量 | 绝对位坐标、MSB 约定、共享 Octet 所有权 | 已有 Framing 示例；完整 Placement 组合审查待完成 |
| TLV / TLV-E / LV / LV-E | 长度限定字段 | 前缀宽度、大端解释、测量内容和父边界包含关系 | 已有 Framing 示例；通用 Length/BoundedRegion 合同仍为提案 |
| Alternate IEI | 选择器别名 / Dispatch 规范化 | Decode 接受声明的备用标识；Encode 输出规定的主标识 | Registry 中有 8 条规则；需明确按消息限定的别名行为 |
| Placement 分段/Trailer | 布局元数据，不是 ASN.1 类型构造器 | Anchor 解析、分段顺序、所有权、空洞、重叠和精确结束位置 | 10 条规则；通用空洞/重叠策略尚待闭合 |
| Delegated Payload | OpaqueBytes 或有界 Delegate | 精确交接区域、保留策略、委托方是否必须消费全部字节 | 113 条源声明边界已知规则，2 条不完整规则；不能声称内部语义已验证 |
| 未知 Optional IE | 未知扩展/不透明字段，前提是协议合同允许 | 按需保留字节、顺序、身份/选择器，否则明确拒绝 | 必须逐消息/Profile 追踪；不能仅靠通用 Unknown 字段推断 |
| 安全保护 NAS Envelope | Envelope + 有界不透明负载 | 区分外层 Header/Sequence Number/安全字段与负载边界 | 已有源元数据；受保护负载解释属于独立层 |

“Choice-like”描述的是抽象值层面的关系，不代表 NAS 使用 ASN.1 CHOICE Tagging。NAS Discriminator 可能来自线上 Octet、兄弟字段、祖先字段或嵌入式 IEI。这些是同一类广义分支选择语义对应的不同 Wire Plan。

#### 消息表的 Presence 与实际出现情况

[TS 24.007 V19.3.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.03.00_60/ts_124007v190300p.pdf#page=117) 定义 M、C、O。[TS 24.501 V19.6.2 §8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=780) 沿用这三类。按[源合同 §3](../../design/generic-codec/schema-contract.zh-CN.md) 保留原表分类。每个使用位置只声明一次。写法可以简化，但必须能唯一还原分类。

- **M · Mandatory**。发送方必须携带。接收方发现缺失时诊断必选 IE 缺失。
- **C · Conditional**。分别记录发送条件和接收方仅凭本消息可判断的静态条件。接收方可据此诊断缺失或意外出现。两类静态条件分别取证，不能预设互为取反。
- **O · Optional**。协议过程仍可要求发送方携带。接收方不能仅凭出现或缺失诊断上述存在性错误。字段出现后仍须按其格式识别边界。

协议诊断与后续过程动作分开处理。保留 `NECESSARY_ONLY` 等源关系，不引入另一组 Presence 名称。见[条件关系 §6.1](../../design/generic-codec/grammar-coverage.zh-CN.md)。

#### 固定副本的交叉核对

从 [5GMM](../../../examples/NAS/schema/nas_5gmm.proto) 和 [5GSM](../../../examples/NAS/schema/nas_5gsm.proto) 的 58 个顶层消息中选取带 `wire_role` 的字段。排除仅供解码留证的字段和辅助类型。按 `presence` 分组，用字段的 `condition_rule_id` 关联 [Registry v8](../../../examples/NAS/schema/nas_rules.proto) 的 `readiness`。下表按字段出现位置计数。无直接引用仍可能受其他规则约束。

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

对每个有分类的 IE 应用 [Schema 合同 §3.3](../../design/generic-codec/schema-contract.zh-CN.md)。M/C/O 三选一，格式也只能选一个。V 和 LV 必须为 true。标签是否填写与取值是否合法分别检查。C 需要可解析的条件引用，O 也可以保留引用。解析出引用后仍需单独判断能否执行。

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
| NAS-GAP-06 | Placement 和 Trailer | 定义坐标系、Anchor、Segment 所有权、空洞、互斥重叠和父区域精确消费 |
| NAS-GAP-07 | 未知/备用 IE 处理 | 定义各 Profile 的接收范围、保留策略、顺序和 Encode 选择器策略 |
| NAS-GAP-08 | Delegated Payload | 定义精确交接边界、保留策略、委托合同和全量消费/剩余数据策略 |
| NAS-GAP-09 | Consistency Rule | 决定哪些关系属于 Load 静态检查、Encode/Decode 结构检查或高层协议校验 |
| NAS-GAP-10 | Incomplete Rule | 对受影响消息/字段 Fail Closed；不能猜测布局，也不能声称完整 Profile 支持 |

#### NAS-GAP-05 和 NAS-GAP-06 的终止条件与尾字段顺序

在 [Registry v8](../../../examples/NAS/schema/nas_rules.proto) 的每个布局内按声明顺序展开嵌套步骤。被引用的布局只在自身定义处计数。205 个布局共 905 步，用到九种声明中的七种。见[步骤清单](../../design/generic-codec/grammar-coverage.zh-CN.md)。80 处重复中，53 处按 `CONTAINER_END` 终止，26 处按 `ELEMENT_COUNT` 终止，1 处按 `NEXT_MARKER` 终止。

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

**候选。** [5GSM 的两个使用位置](../../../examples/NAS/schema/nas_5gsm.proto)均为 O、TLV，IEI 为 `0x29`。以下检查只在选中该 IE 后执行。[类型定义](../../../examples/NAS/schema/nas_5gsm_ies.proto)给出各分支宽度。位置与方向约束见 TS 24.501 V19.6.2 表 8.3.1.1.1、8.3.2.1.1 和 9.11.4.10.1。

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

**候选。** 按 [Schema 合同 §5](../../design/generic-codec/schema-contract.zh-CN.md) 继续核对前面的顺序清单。已对下列两种 LADN 的外层偏移做了首轮静态核对。保留源 Placement 记录以供追溯。本轮不自动删除任何规则。

| 所属类型与 TS 24.501 条款 | 已核对依据与待决项 |
|---|---|
| `LadnInformationEntry` §9.11.3.30 | 两个长度前缀各一字节。读完 DNN 后读取 TAI 长度，按该长度消费值部分。 |
| `ExtendedLadnEntry` §9.11.3.96 | 在 TAI 长度前插入长度及 S-NSSAI。图 9.11.3.96.2 将 TAI 段放在 n+1。表中小标题重复使用 m+1，会与 S-NSSAI 重叠。本轮按图比较，保留图表差异待审。 |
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

**候选结论，仅限 v8 的十条规则。** 每条规则都把相邻分段依次放在某个块之后。十条都有顺序组合的候选表达，目前没有实例要求作者为尾部单独写一个关键字。该判断只针对位置，不授权删除固定副本的规则或移除通用模型的 [C7](../../design/generic-codec/grammar-coverage.zh-CN.md)。共享区域的位投影及其他定位字段仍可使用 C7。

以所选块结束时的游标作为首段起点。跳过的块返回进入时的游标。每个生效段按核定宽度推进一次。共享一个字节的字段分配各自的位，合起来只推进一次。缺失段不绑定字段，已出现的零长段仍可绑定字段。按段归纳，每一步的起点都与相邻分段的顺序定义相同。前提是条件、宽度、掩码、边界和尾部策略一致。存在未说明的空洞、跨区域定位或重复写入时，该推导不成立。

| 分组 | [矩阵](placement-vectors.json)中的实例 | 位置判断和剩余工作 |
|---|---|---|
| `layout` | P03 LADN、P04 NSSRG、P07 Extended LADN、P10 协议描述 | 已有长度步骤、局部块终点或标志可确定游标。P07 的图表冲突仍待审。P10 的头扩展缺失时取标志字段终点。 |
| `bound` | P05 Extended CAG、P08 按需 NSSAI | P05 在 LCI 置位时用独立列表长度限制第一段重复。否则 CAILI 必须清零，使用条目边界。P08 在完整子项后需要显式声明余量为 0 或 3 的选择。两处均不能从可选字段猜条件。 |
| `width` | P01 QoS、P02 加密数据集、P06 NSAG、P09 PDU 地址 | 分别为Precedence、密钥、优先级和 SMF 地址补充或独立推导可核验的字节宽度，依次为 1、16、1、16。P02 只有证明前两个字节和密钥无空洞地占满前缀，才能用第 19 字节的固定起点推导宽度。其他条件见下文。 |

- **P01。** 过滤器包装类型按容器结束。存在尾部时，若直接使用整条规则的终点，就可能把尾部读进列表。将操作和数量绑定到所选子项。完整过滤器按数量读取各自带长度的元素，标识列表按每项一字节读取。操作 2 和 6 的过滤器均占零字节。每次读取受本条规则边界限制。修改操作的尾部存在性仍单独待审。
- **P06。** 优先级后余量为零则无列表。列表出现时，需保证 NSAG 内还有长度字节，并检查值长在 7–112 之间。精确匹配已知布局时，余量必须等于一加该值。仅凭余量非零不能认定列表出现。
- **P09。** 使用三种 Choice 分支的类型化宽度和前述独立上行约束。不能因为标志校验失败而改变下一 IE 的位置。

**加载与执行。** 保留源规则和字段标识以便追溯。Load 必须在激活前拒绝有歧义的计划。每个位只归一个写入方，游标只推进一次。按方向应用备用位策略，包括 QFI 所在字节的剩余位。Encode 从对象测量所选子项，核对传入的数量和长度，提交前检查方向与掩码。Decode 先核对前缀和局部边界再推进。迭代受数量限制，或要求每一步在区域内取得正进度。失败时不提交部分值。接收方对多余字节的处理需要显式的有界余量策略，不能从试验使用的精确切片推断。

**证据。** 用 `libprotoc 37.0` 重新编译固定副本的八个 NAS 源文件，包含导入项。用匹配的自定义选项回读 DescriptorSet，逐条解析 Placement、锚点成员、分段、字段号与反向引用。[矩阵](placement-vectors.json)记录了 10 个所属类型、24 个分段和 27 个字段。`candidate` 列出主要构造器。公式仅供解释。`source_status` 针对所属源映射，包含 P09 的标志约束缺口。`Normalize` 是满足 `requires` 后的候选处理方式。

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
| [833 条规则](schema-rules-v8.csv) | `nascodec.v1.nas_file.rules` 中的 `rule_id`。直接引用方与规则向外引用分列。候选构造器见 [R1–R9](../../design/generic-codec/grammar-coverage.zh-CN.md)。 |
| [669 个字段出现位置](schema-fields-v8.csv) | `ca.protocol.nas.v1` 下的 `field_path` 与同级字段号。编码顺序、字段标识、主 IEI 及别名分开记录。见[外框核对](nas-framing.zh-CN.md)。 |
| [2,148 个入口与规则配对](schema-paths-v8.csv) | 每个入口和规则组合保留一条结构路径。`[]` 表示重复，`@R-…` 表示经过某条注册规则的依赖。另两张表用竖线分隔多值。 |

从带线缆角色的顶层字段出发，依次追踪选项、子类型、类型选项及引用的规则。每个入口对同一子类型只访问一次。遍历各分支时不假设其条件成立。冲突记录中的引文不作为执行引用。另外，从没有类型化父项的独立 IE 出发。存在这些路径不代表支持顶层消息分派。

- 377 个消息字段通过 2,105 个配对关联到 795 条不同规则。其余 292 个字段仍有外框。独立 IE 另有 43 个配对，其中五个指向已见规则。余下 38 条只出现在 `EcsAddress`（24）、`UeParametersUpdateTransparentContainer`（13）和 `TimeDuration`（1）下。
- 1,009 处类型化选项引用和 300 处规则间引用全部解析。后者去重为 291 对有向关系。14 条布局规则只通过其他规则被引用。冲突元数据中的 14 处引文另计。选项中 497 处名为 `condition_rule_id` 的引用有 489 处按消息和字段匹配条件绑定，另八处位于备用 IEI 下，指向别名规则。
- 905 个步骤含 606 个普通字段目标和 30 个真实 oneof 目标，后者含 29 处分支选择和一处判别字节。24 处长度来源字段均可解析。条件绑定表达式中 306 处字段操作数都能按显式或当前绑定的所属类型定位。是否能在使用时取得值仍需检查。
- 三条不完整规则可从六个不同的消息字段到达。只在受影响的分支设置保护。见[影响路径审计](incomplete-rule-impact-audit.zh-CN.md)。

**处理方式与正确性分开判断。** 保持源就绪状态不变。258 条 Direct 候选只保留过程元数据。456 条 Normalize 候选依赖类型化绑定和边界。114 条 Delegate 候选包含 113 条结构和一条布局。三条 Unsupported 对应不完整路径。两条 Generic gap 需要裁决 C2 退出时的断言方案，以表达配对和互斥。两者均未要求增加协议专用指令。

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

<a id="m-n-audit"></a>
## M → N 补充事实审计（2026-12-30）

**PROPOSED / 有限 POC 已测试 / 协议裁决未闭合。** 证据：[CI 52676126499](https://github.com/odango-chan/jiesheng-codec/actions/runs/52676126499)，提交 `7b982bedb7ec1bc02d807923d83074ef23d52df3`。参考 Go 3cadb105；固定 Schema 73b5a7c / Registry v8。候选源位于 M，T 后端生成历史 Layout 供参考执行；精简后的 24 条事实称为 N。不修改生产源码或固定 Schema 副本。

### 清单与精简

[228 条事实清单](m-n-facts-v8.csv)逐条关联历史布局所有者的协议章节及就绪状态。记录候选裁决，不代表每条协议已经验收。129 条 role、14 条 entry、1 条绑定，共 144 条，在候选中均无需显式补充。其余 84 条中推导 60 条、保留 24 条。显式输入由 228→24（-89.47%），9,043→1,137 字节（-87.43%）。保留：6 个 guard、4 个长度来源、4 个长度宽度、2 个共享八位组、2 个展开、2 个就绪状态，以及 size、scalar、tag、lookahead 各 1。205 个旧布局 / 905 个步骤均由 218 个生成计划 / 932 个步骤覆盖。新增 13 个包装或入口不是新增手写声明。205 个原计划的规范化有效调用边一致，但这不是可观察行为的证明。

### 差分证据

选择性折叠包装复现全部 13,928 次 Decode 结果和 1,897 次同输入 Encode 结果，包括历史错误。保留显式包装并修正测量长度预检后，隔离出 Extended LADN 空列表修复（1 次预期 Encode 差异，Decode 全部一致）。408 条外部样本的最终组合候选仍为 339 精确、3 重编码变化、19 发送错误、47 一致拒绝。外部样本未出现新增 Decode/Encode 差分。8,442 个前缀和 598 个追加向量与参考一致。[416 条差异清单](m-n-policy-differences.csv)包含所有观测变化：370 诊断、29 Decode 新成功、4 Decode 新拒绝、11 Encode、2 值变化。它们并非 416 个独立缺陷，也不代表修订均合理。

| 类别 | 观测数 | 候选裁决 |
|---|---:|---|
| Extended CAG | 4 | 2 新成功、2 诊断变化；步长及存在性政策待复核 |
| QoS rule | 399 | 392 尾字段、2 qos6、1 qos、4 后继向量；独立收发及诊断待裁决 |
| 嵌套 type-6 LADN | 1 | 显式空列表修复 |
| Received MBS/TMGI | 12 | 4 新成功、4 截断诊断变化、4 Encode 修正 |

### 条文及剩余差异

目标版本：[TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf)。本次无法读取官方 PDF 正文，以下重点核对采用对应条款镜像，不代表已完成官方版本逐条对照。

- [9.11.3.96](https://itecspec.com/3gpp/24.501/s/9.11.3.96)：发送 0–8 条；每条 DNN、S-NSSAI、TAI 各自定界。接收保留前 8 条并跳过该 IE 剩余八位组。不能用双向 SIZE 拒绝。第 9 条、第 8 条畸形及后继同级字段需独立验证。旧路径显式空列表多写一个字节没有协议依据。
- [9.11.4.13](https://itecspec.com/3gpp/24.501/s/9.11.4.13)：新建需两个尾八位组；删除均无；修改允许 0/1/2 字节前缀，仍受操作与计数约束。下行 segregation 为备用位；网络发送方不能分配 QRI/QFI 0。优先级 80 为保留值，但不能据此直接证明接收方必须拒绝。4 次成功变拒绝及全部 370 条诊断变化需独立拒绝与偏移 oracle（其中 QoS 诊断变化 364 条）。
- [9.11.3.86](https://itecspec.com/3gpp/24.501/s/9.11.3.86)：普通 CAG ID 各占四字节；LCI/CAILI 标志区分列表。普通列表为空及忽略多余字节必须遵循精确条目区域。不能单从发送约束推导接收拒绝。仍返回 UNSUPPORTED_RULE 的用例不属于协议通过。
- [9.11.4.30](https://itecspec.com/3gpp/24.501/s/9.11.4.30) 与 [9.11.4.31](https://itecspec.com/3gpp/24.501/s/9.11.4.31)：请求、接收 TMGI 使用引用的 TS 24.008 格式。接收地址对由 IPAE 联合存在，IPAT 决定每地址 4 或 16 字节。定宽地址不可吞掉后继条目。526 个 MBS 向量包括 14 个精确回环及 512 个拒绝；拒绝尚未全部独立裁决。
- [9.11.3.82](https://itecspec.com/3gpp/24.501/s/9.11.3.82) 独立显示接收上限（16 个 NSSRG 值）与有界跳过。应提炼机制，不移植 Go 中按消息名处理的分支。

### 公共模型与门禁

Python 3.12.3/protobuf 4.21.12 生成 461 个模型类、1,930 个字段。M/L/T 的 stub AST 等价包含 501 个类（含支持声明）；比对全部 1,930 个规范化字段。Pyright 真实查询命中 461 类、1,929 字段和 1 个关键字访问 shim（`for`）。Buf 命中全部 427 个消息使用位置、618 个 Registry 行；另有分组索引跳转测试。M 源目录包含 N 事实，T 仅为测试兼容投影。这些检查不能证明生产 Python/Rust 包行为。

语言与编译提案：[语言](../../design/schema/language-design.zh-CN.md)、[编译](../../design/schema/compilation-design.zh-CN.md)、[语义](../../design/schema/semantic-contracts.zh-CN.md)。证明方案：[NI-P1–P6](../../verification/formal/formal-verification.zh-CN.md)。24 条事实保留为候选，等待逐条协议论证；不能声称 204 条推导事实已获规范证明。独立评审、精确接收政策、不支持域闭合及资源与诊断精化仍未完成。

### 24 条保留事实二次裁决

事实清单的 24 条显式记录均已附重点条款镜像复核意见。24 是当前补充输入数量，不是最小性定理，也不表示必须新增 24 种语言特性。保留信息，不保留历史语法。

- 4 个长度宽度和 1 个固定 SIZE 归入载体或值类型声明。这是迁移信息，不是取消信息。
- 3 个 Ciphering 长度来源应表达为指向实际后续值的类型化 LENGTH 关系。第 4 个来源（Remote UE ID）与 scalar 覆盖揭示同一长度载体的竞争表达。先收敛权威定义，再删除旧事实。
- CIoT/AA 共用八位组、标签以及 2 个展开需要唯一比特分区或 Selector/对象集映射，而非手写程序入口绑定。
- 6 个 guard 应归入类型化使用位置存在性或分支/阶段关系。Guard 调度开关不等于条件含义。
- ePCO 的宽度表不能代替容器成员关系与阶段分派；未知分支需要独立有界政策。
- INCOMPLETE 与 DELEGATED 描述 Profile 支持域，而非抽象类型语法。独立解决之前保留两条状态事实。

144 条推导依赖既有类型化源元数据，包含 IE/WIRE 外框角色和使用位置；仅凭 ASN.1 抽象类型不能决定 NAS 线上角色。生成后端闭包推导了 23 项局部调度修正。生成的兼容投影及按消息名标识的测试 Overlay 均不应进入规范 Runtime。下文 O 实验进一步验证固定范围推导。

### 接收上限干预验证

[CI 52684501061](https://github.com/odango-chan/jiesheng-codec/actions/runs/52684501061)（提交 `5c04cf9d57d3bff23340312984cff23e2a205c17`）将 24 个实际 Registration Accept/Type-6 路径和独立 LADN oracle 对照。22 项匹配；第 9 条错误保留；前 8 条后的畸形余部错误导致拒绝。第 8 条截断被正确拒绝。[24 条接收清单](m-n-ladn-receiver.csv)记录整改前后观测。

[CI 52685041704](https://github.com/odango-chan/jiesheng-codec/actions/runs/52685041704)（提交 `a0e435aaf40c01e5bb6fcd4de16a3e07c1151f18`）验证隔离的有界余部干预：24/24 匹配，第 9 条发送被拒绝；全量回归后此前 416 条差异仍逐项完全匹配。测试 Overlay 对此独立定界使用位置配置政策，不属于生产 Runtime，也不表示通用资源正确性已证明。完整支持域和其他接收政策仍开放。

<a id="n-o-audit"></a>

## N→O 补充事实和收发裁决

**PROPOSED，有限实验。** N 基线为 `4948bd31`。使用固定 Schema 73b5a7c 和 Go 参考引擎 3cadb105。分开验证声明精简、原始解码策略和接收视图。后两项不会改变第一项的精简计数。[结构与差分回放](https://github.com/odango-chan/jiesheng-codec/actions/runs/52687296452) · [逐项删除与接收实验](https://github.com/odango-chan/jiesheng-codec/actions/runs/52688355450)。

### 24 条事实的独立性

[逐条事实台账](n-o-facts.csv)列出原值、条款、目标权威及反例。只删除 ConnectionCapabilityIdentifier.identifier 的重复 SIZE。TS 24.501 图 9.11.4.38.2 为每个标识符分配一个八位组。生成器从列表元素类型、唯一字节字段及绑定的 R-DELEGATED-URSP-CC-ID-VALUE 重建它。缺失或非固定边界不能推导。冲突、边界未知和零宽均失败。将委托改为 2 时推导值随之变为 2。

| 输入 | 补充事实 | 规范化文本字节 |
|---|---:|---:|
| M | 228 | 9,043 |
| N | 24 | 1,137 |
| O | 23 | 1,088 |

相对 M 少 205 条（89.91%），文本减少 87.97%。相对 N 少 1 条（4.17%），文本减少 4.31%。只计补充输入，未把迁移到类型或编码规则的信息当作删除。O 与 N 的完整生成规则、发布和绑定相同，包含 218 个计划、932 步。逐项删去其余 23 条，每次均改变至少一条生成规则。两条 Remote UE 声明一起删除也改变计划。该测试只说明当前生成器依赖它们。

- 19 条可迁往明确的类型或编码关系。包括 4 个测量来源、4 个物理宽度、6 个存在性条件、2 个共享八位组、2 个分支范围和 1 个标签。抽象 SIZE、成员顺序和键范围不足以恢复它们。
- 另 2 条需要先解决依赖。§9.11.4.29 的 Remote UE ID 以第 7 八位组指定从第 8 八位组开始的范围。合并长度权威前需验证不同 ID 格式及后继。§9.11.4.6 引用 TS 24.008 §10.5.6.3A，再引用 §10.5.6.3。图 10.5.136 指定下行 8 个双八位组长度键，上行只有 0041、0051、0056（十六进制）。0023 不能充当双向切换条件。键宽、键所属列表及未知值跳过分别验证。
- 2 条支持状态保留。INCOMPLETE 和 DELEGATED 不由 ASN.1 类型决定。

### 416 条观测的裁决

[逐条台账](n-o-policy-adjudication.csv)保留原始键、字节、旧结果与 N 结果。tx 和 rx 是同一输入的两个判断，kind 标明原始观测方向。status 标出解释性裁决。STRUCTURE_OK 只描述字段结构。rx 是独立定界后的通用可选 IE 视图。依据 TS 24.501 §§7.1、7.7.1 和 TS 24.007 §11.4.2，保留值或违反值部语法会使 IE 语法非法。已定界的非法可选 IE 按缺失处理。外层越界不得据此恢复。嵌套 Type 6 适用 §7.7.3.1，恢复范围限于出错的内层可选 IE。

| 条款与情形 | 观测 | 发送约束 | 接收证据与通用视图 |
|---|---:|---|---|
| §9.11.4.13 操作 6 非零计数 | 360 | 计数必须为零 | 保留计数错误，省略 7A。另有 120 条同时含 80，30 条同时含下行 QFI 零，不重复计数 |
| 修改操作尾部及注 1 | 19 | 允许 0、1、2 八位组前缀，第二个依赖第一个 | 按当前规则终点停止，不借用下一条 |
| 保留优先级 80 | 8 D + 4 E | 禁发 | 原始数值仅作证据，省略 7A |
| QFI 零 | 4 | 网络禁发。该字段未同样禁止上行 | 表示未分配。保留零值及存在性，另查流上下文 |
| 下行 bit 7，TS 24.007 §11.1.4 | 4 | 发送零 | 屏蔽备用位，保留原始证据。上行为 segregation |
| §9.11.4.31、TS 24.008 §10.5.6.13 | 8 | TMGI 值长 3 或 6。IPAE 置位时成对发送 4 或 16 字节地址 | IPAE 为零时忽略 IPAT，保留后继条目 |
| MBS 目的地址短一字节 | 4 | 不完整，禁发 | 外框完整但值截断，省略可选 71 |
| §9.11.3.86 普通列表空，附加列表非空 | 2 | 分别检查 LCI、CAILI 和长度 | 保留合法附加列表 |
| 两列表均空，条目长 6 | 2 | 注 2 要求长 4 | 本方案按语法错误省略 71。LCI 选中的长度字段有明确定义，未按多余尾字节处理。此处为解释性裁决 |
| §9.11.3.96 空 LADN | 1 | 显式空值写成 01 0000 | 保留空值及后继 04 0000 |

§8.1 第 6 列为资料性长度。§8.2.7.54.1 的 15–1787 不能单独排除空值。§9.11.3.96 明确允许 0–8 条及最短 3 八位组。§8.2.7.54.2 的包含义务仍单独检查。不得据此认定空列表满足提供有效服务区的过程要求。

§§8.3.7.1、8.3.9.1 中 7A 均可选。上行请求按 §§6.4.2.2、6.4.2.4 检查已有规则及网络处置。下行命令按 §6.3.2.4 顺序检查，保留 b(2)、b(5) 和注 5A 所需的原始证据。非零计数并不证明实际出现了过滤器。不能仅凭通用投影决定是否发送原因 #84，或是否提交同一命令的其他 IE。

### 验证及边界

- 结构对照采用 N-pairs 的包装折叠控制。13,928 次解码和 1,897 次同输入编码均与参照一致，包括相同失败。此对照也保留历史空值错误。完整策略与参照不等价。
- 原 416 条为 370 条诊断变化、29 条新增解码成功、4 条解码成功转失败、11 条编码变化、2 条值变化。O 原始诊断实验相对同一参照为 306、33、0、11、2，共 352 条。128 项观测改变，其中 64 项与参照重新一致。352 不是剩余协议缺陷数。
- 416 条观测对应 407 个不同报文。通用视图按报文计为 374 个省略、31 个保留、2 个屏蔽备用位。逐行缩短外框一字节均无安全跳过边界。368 个异常 QoS 解码样本追加真实 7B ePCO，省略 7A 后后继重编码一致。256 个优先级 × 两个方向 × 两种 DQR × 两种尾长共 2,048 项，8 项保留值禁发，其余 2,040 项精确往返。投影实验重新解析缓冲区，未证明原地恢复、预算及错误偏移。
- 全部 58 种消息可加载。461 个 Python 类、1,930 个字段通过生成检查。Pyright 跳转命中 461 个类、1,929 个字段和 1 个关键字适配目标。Buf 命中 427 个使用位置和 618 个行目标。408 个外部样本中 339 个原字节往返、3 个规范化、19 个编码失败、47 个解码拒绝。8,442 个前缀和 598 个追加样本与参照一致。全量 Schema 覆盖不等于穷尽所有输入或过程状态。参见[证明义务](../../verification/formal/formal-verification.zh-CN.md)。

### 固定标准

CI 核验以下官方 PDF 的 SHA-256 和条款锚点。页码按 PDF 文件顺序。锚点检查用于固定证据，条文解释见上表。

- [ETSI TS 124 501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) · PDF 653, 778–780, 802, 821, 849, 853, 1022, 1030–1031, 1071–1072, 1076, 1098–1099, 1113 · `7ecc04ee5d129aaed34748bbe117d64b5bf60c45547c4f6ea7f5a3d0026c543a`
- [ETSI TS 124 007 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf) · PDF 119 · `708502ece5dc2233593f1bcf253e458c9c86b63bf02f561a88083018981ba3dd`
- [ETSI TS 124 008 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf) · PDF 658, 660, 682, 707 · `2bb9cc2a0292561771223812b39ed3a2b88adfa0e60de52acab7d9ae8cb1060e`

<a id="o-p-audit"></a>

## O→P · 独立类型化输入

**PROPOSED。** 基线为 O `d3d1ce46`、Schema 73b5a7c、Go 3cadb105。沿用 [N→O](#n-o-audit) 固定的三份标准。本轮检查编译器能否在没有 23 行补充文件时加载完整候选。分别检验原生定界实验和 Go 对照投影。

### 声明归属及成本

[23 条决策](o-p-ownership.csv)逐项对应。迁移工具在所属声明上写入真实 PB 选项。独立进程读取生成的描述符，不读取补充文件。它解析 461 个结构、1,930 个字段上的 618 条既有规则。只有对照进程读取旧事实及决策台账。

| O 输入 | P 处理 | 显式选项出现次数 |
|---|---|---:|
| 2 条 Remote UE 覆盖 | 删除两条，使用已有测量目标 | 0 |
| 2 条分支展开 | 依据缺失情形、逐分支谓词及无公共外层保护条件推导 | 0 |
| 3 条 QoS 尾字段开关 | 合并为有序前缀。字段 8 之后的字段 9 和 10 共享第二八位组 | 1 |
| 1 条 ePCO 前瞻 | 改为有序列表和分方向对象集 | 1 |
| 其余 15 条 | 3 个八位组测量来源、4 个宽度、3 个选择器编码、3 个存在性模式、2 个支持限制 | 15 |

独立补充文件为零行，仍有 17 处选项。一处选项可包含整张表。编译器仍生成 21 项内部调度参数及已推导的固定范围。保留原谓词和两个支持限制。前缀中的字段号引用 QosRule 成员声明，不增加线缆标签。

| 字节 | O | P 展开表 | P 紧凑表 |
|---|---:|---:|---:|
| 仅消息源 | 523,127 | 529,670 | 524,490 |
| schema 目录全部 PB 源 | 1,572,260 | 1,579,985 | 1,574,889 |
| 独立补充文件 | 1,088 | 0 | 0 |
| DescriptorSet | 913,188 | 915,319 | 914,687 |

不计未变更的外部选项导入、生成器和测试判据。O 未将方向审计 CSV 作为 Profile 输入。P 纳入键区间及方向例外。紧凑表比展开表节省 5,096 字节 PB 源码。与计入补充文件的 O 相比增加 1,541 字节。编译描述符增加 1,499 字节。声明归属更清晰，同时存在可量化的成本。

### Remote UE 上下文

TS 24.501 §9.11.4.29 图 9.11.4.29.2 在第 7 八位组给出 ID 范围。ID 从第 8 八位组开始。用 R-LENGTH-REMOTE-UE-ID 作为唯一权威，到达测量终点后读取协议八位组。外层上下文有独立终点。O 和 P 的对照投影有 217 个完整规则一致，仅 RemoteUeContext 改变。两者均生成 218 个计划、932 步，入口绑定相同。

覆盖 UP 与 CP 的 NAI（含多字节 UTF-8）、IMEI、IMEISV 和带 HPLMN 的二进制 UP-PRUK。分别测试单条上下文、后继 IPv4 上下文和断开列表同级 IE。15 项均精确往返。两个后端均拒绝所选 30 项长度 ±1 变异。部分错误在后继字段才暴露。长度受损不一定能在长度字段本身检测。标识内容、其他选择器组合及端口指示与备用位冲突仍在证据范围外。

### ePCO

TS 24.501 §9.11.4.6 引用 TS 24.008 §10.5.6.3A，再引用 §10.5.6.3。图 10.5.136 和表 10.5.154 区分列表归属与长度宽度。逐方向核对全部 69 个表列键。下行的 0023、0024、0030、0031、0032、0041、0051、0056 使用双八位组长度（十六进制）。上行仅最后三个使用双八位组。上行 0004 明确不支持。另区分上行 23 个、下行 11 个保留键。

P 原生定界实验检查 131,072 个方向与键组合，包括后继单元、头部截断和定界层发送判断。另测逆序、长值、父区域溢出及不支持单元的跳过。上行 0001、0023、0024、0031、0032 应发送空指示。接收时忽略意外内容并保留后继。仅凭一个有界未知单元不能确定第二段已经开始。未列出的单元共用单八位组长度是本版 Profile 的假设，扩展前须重新取证。

44 个 ePCO 定向样本在 P 中均到达正确后继。Go 对照适配器只能表达历史八键标记，12 个精确往返，32 个拒绝，包括空的上行 0023。往返相同不足以证明列表选择正确。这些定界探针含合成载荷。不能据此认定全部 32 个拒绝均为协议错误，也不能认定委托内容编解码已完成。

### 复现与决策

[P 展开表](https://github.com/odango-chan/jiesheng-codec/actions/runs/52692823064) · [P 紧凑表](https://github.com/odango-chan/jiesheng-codec/actions/runs/52693124795)。工作流工件包含 typed-p Schema、规则、表及 checks.csv。Python 类的抽象语法树一致。Pyright 命中 461 个类、1,929 个字段及一个关键字适配目标。Buf 命中 427 个使用位置、618 个规则行和全部 17 处新增标注。数字选项值由编译器检查，未计入 IDE 引用跳转。

对照适配器保持[原有 352 条观测](#n-o-audit)，无法据此验证原生 ePCO 语义。保留 P 为设计候选。内容分派、错误优先级、资源及过程检查仍开放。参见 [NI-P11 和 NI-P12](../../verification/formal/formal-verification.zh-CN.md)。

[O/P 直接对照](https://github.com/odango-chan/jiesheng-codec/actions/runs/52693529294)包含新增的 89 个探针。14,017 次解码结果和 1,957 次同输入编码结果均一致，其中包含相同失败。两个 Go 路径都能重建 15 个缺失的 ID 长度，也都静默覆盖 15 个冲突长度。双方一致仍然违反拟议的输入合同。

独立预检在调用编码器前测量已选分支的原始字节串。对 15 个完整样本逐一测试长度缺失、正确、显式零和相差一字节的情形。只有前两类可输出字节。显式零依赖额外的输入存在性证据，隐式 PB 标量本身无法保存这一信息。该检查仅覆盖样本中首个已连接上下文，不修改参考编码器或公共 API。

<a id="p-q-audit"></a>

## P→Q · 首错与接收方恢复

**PROPOSED。** Q 是基于 P `93c2b896` 的有限接收实验。固定 Schema 73b5a7c、Go 3cadb105 及 P 类型化声明。[338 条裁决](p-q-adjudication.csv)保留精确线缆和诊断。L 与 P 是原始对照结果。306 条变化在两侧均失败。其余 32 条是 P 适配器拒绝的样本。先按探针身份和线缆关联，再汇总。适配器不能决定协议结论。

### 来源与裁决边界

采用 TS [24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf)、[24.007 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf)、[24.008 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf) 和 [24.193 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124100_124199/124193/19.05.00_60/ts_124193v190500p.pdf)。CI 固定四份摘要并检查关键段落。条文解释仍需评审。

对可独立定界的可选使用位置应用 24.501 §§7.1、7.7.1 和 24.007 §11.4.2。优先使用更具体的内层规则。核对 §§8.2.7.1、8.3.7.1 和 8.3.9.1 的实际消息表。裁决表分列首单元发送义务、局部动作、并发证据和最终通用视图。PRESENT 可以只剩后继单元。ABSENT 省略该使用位置。两者均不决定整条消息是否接受。为 §§6.3.2.4 和 6.4.2.4 保留证据。特别要遵守 UE 检查顺序以及适用的 b) 2)、b) 5) 和注 5A。仅凭结构计数错误不能选定原因值 84。

### 诊断裁决

使用从零开始的绝对[坐标](../../design/schema/semantic-contracts.zh-CN.md)。以下代码、锚点与读取顺序是项目选择。旧的局部偏移或 −1 没有隐含的绝对坐标含义。

| 条数 | 发送约束与证据 | 首错与接收 |
|---:|---|---|
| 300 | §9.11.4.13 操作 6 要求计数为零。双方向、两种 DQR、计数 1–15 和五种后缀（空、00、01、50、0000） | 计数位 84，发现位置 11。省略 7A。保留同时存在的 60 个保留优先级和 30 个下行 QFI 零值发送禁令。依赖尾部不能覆盖首错 |
| 4 | §9.11.4.31 和 24.008 §10.5.6.13。TMGI 长度 3 或 6，地址宽度 4 或 16。目的地址少一字节 | 首个缺失位是外层终点的八倍。省略 71。目的地址起点等于 10 加上述两个宽度。不得借用下一标签 |
| 2 | §9.11.3.86 注 2。两列表均空要求长度 4。观察到的长度 6 条目中，LCI 选中了实际存在的零长度字段 | 条目长度位 64，发现位置 16。省略 71 及其余下条目。把这些字节解释为被选字段属于配置解释 |

例如 `2e0101c97a0005010002c150` 同时有计数 1 和保留优先级 80。计数控制尾部。P 报局部偏移 5。Q 记录位 84、发现位置 11、恢复位置 12。读取控制字段前预算失败时尚无计数证据。此后跳过余段失败仍须终止发布。

### ePCO 裁决

24.501 §9.11.4.6 引用 24.008 §§10.5.6.3A、10.5.6.3.1、图 10.5.136 和表 10.5.154。各单元格依次覆盖空值及单字节 78。标识按十六进制表示。前五个上行键的长度字段宽一字节，其余宽两字节。假设接收方支持这些键。不支持时按对应单元跳过规则处理。本配置对没有更窄处置规则的已知语法错误省略外层可选 IE。

| 标识 | 上行请求 | 下行命令 | 内容依据 |
|---|---|---|---|
| 0023 | 保留指示 / 只丢弃内容 | 均过短，规则至少 4 字节 | 24.501 §9.11.4.13 |
| 0024 | 同上行指示规则 | 均过短，流至少 3 字节 | 24.501 §9.11.4.12 |
| 0030 | 缺控制字段 / ST 为保留值 8，LL 为备用值 11 | 缺控制字段 / ASI 置位但缺状态。备用位不决定结果 | 24.193 §§6.1.6.2–3。PDN Connectivity Request 的切换例外在此不适用 |
| 0031 | 同上行指示规则 | 缺类型 / 未分配类型且无参数 | 24.008 §10.5.6.3.1。按所选类型集拒绝 78。不推导通用保留值规则 |
| 0032 | 同上行指示规则 | 缺选择值 / 备用选择值 8 使 ECS 被忽略 | 24.501 §9.11.4.34。已定界且可读时，即使低于普通最小长度也优先显式忽略。属于解释 |
| 0041 | 空值 / 忽略未知 78 | 同上行 | 24.501 §§9.11.2.10、7.6.1。未知 IEI 无强制理解要求，后面缺长度。止于外层单元终点。此范围属于解释。不得虚构长度或发送未知参数 |
| 0051 | 均缺完整的四字节 EAP 头 | 同上行 | 24.501 §9.11.2.2 |
| 0056 | 忽略两条过短策略消息 | 同上行 | 24.501 D.5、D.6.1 和 D.8.2.1。仅有 PTI 无法包含完整消息类型 |

32 个首单元中，4 个合法，4 个丢弃禁止发送的内容并保留指示，4 个丢弃过短策略消息，2 个丢弃未知 AA 参数，1 个忽略 ECS，17 个触发省略。原始后继 0001 长度为零。上行允许空请求。下行需要 16 字节 IPv6 地址。即使首错已要求省略也记录第二个错误。因此 11 个上行视图保留 ePCO，共 21 个视图省略它。换成合法下行后继后，另有 4 个视图保留它（0032/78、0041/78 和两条 0056）。忽略值不授予发送权限。

### 实验方法和边界

在本审计分支运行 NAS defaults 工作流。查看 joint-results 中的 q-trace.csv 及 q-0.log、q-1.log。可选实验在参考读取器的首个可选使用位置接入。驱动只选择本次审计的形态。解码器只依据输入字节及外层方向，无法访问预期记录。它推进现有读取器一次，仍走普通后继解析及消息校验。仅在对照中单独解码必选前缀和后继。比较字段及重新生成的字节。原始线缆不变。对旧 PB 分支无法表达的保留单元，另用规范化 ePCO 区间表示。

每条均测试完整后继、截断后继、头部预算足够及不足时的外层截断、重试，以及两方向的六维恰好足额和单维少一。QoS 或 MBS 后接 7B，CAG 后接 7D，ePCO 后接 7A。在存在真实外层后继时强制每个内层后继越过 ePCO 终点。测试所有未完成的操作前缀。失败时可报告诊断用量，不能发布完整消息、公开游标或部分发送缓冲区。

轨迹依次记录输入消费或输出写入、步数、重复实例、累计分配、峰值活跃字节和深度。一次预扣算一步。使用位置及各单元各计 16 字节逻辑作用域存储。复用单元槽位。另计保留字节。编码计一次私有结果分配、每个非空片段及每个写入字节。根据样本独立重建这些向量。计量边界覆盖被审计使用位置和发送组装，排除样本选择、轨迹记录、外围 Go 工作、PB 分配及真实堆开销。[NI-P13–15](../../verification/formal/formal-verification.zh-CN.md#recovery-q) 仍待证。

### 实测范围

关闭实验时复现 P 的全部 14,017 次解码观测和 1,957 次同输入编码结果。启用恢复后，1,957 个值和 11,422 次拒绝保持一致。1,957 次同输入编码结果全部一致。恰有 638 次原始失败变为通用接收视图。除 338 条表内记录外，另有 300 条操作 6 样本存在同一计数矛盾，后缀为 503f、0101、0141、0181 和 ff3f。完整组合为 2 个方向 × 2 个 DQR 值 × 15 个计数 × 10 种后缀。新增 300 条原本不在诊断差异集合内。逐一检查线缆及出现次数。408 条外部样本仍为 339 条精确往返、47 条解码失败、19 条编码失败和 3 条输出变化。

338 条详细实验覆盖 338 组后继成功与后期终止、16 个修正下行对照、每方向 2,028 次单维不足，以及 1,538 个解码和 2,142 个发送步骤前缀。全量 Schema 包含 58 条消息、461 个结构和 1,930 个声明。Python 生成及跳转沿用 P 的检查。证据支持未变域等价和其余样本的限定变化。无条件等价和通用 ePCO 后端符合性仍未证明。

<a id="q-r-audit"></a>

## Q→R · 接收证据与过程决定

**PROPOSED。** 以 Q `92335238` 为起点。采用[已固定版本](#p-q-audit)，主要是 TS 24.501 V19.6.2 和 TS 24.007 V19.5.0。[99 条裁决](q-r-procedure.csv)覆盖 30 个修改检查项（含空置的 b4，分列 b7A/B）、20 个建立检查项和 49 条跨项或过程规则。逐行列出线缆证据、应用条件、决定及依据。无前缀的 a–d 对应 §6.3.2.4，E 对应 §6.4.1.3。该表明确这些场景的边界，未实现全部 NAS 过程。

### 分层归属

| 归属 | 输入和输出 | 排除项 |
|---|---|---|
| 公共 Codec | 加载时解析使用位置。解码检查边界，保留顺序、存在性、证据与用量，执行选定的有界投影。编码检查可表示性及显式局部发送约束 | 不查询会话，不操作定时器，不选择协议原因值 |
| NAS 配置 | 方向、M/C/O、局部 IEI 表、重复策略、基于消息内容的条件谓词和可恢复范围 | 仅有发送条件不能要求接收方拒绝 |
| 上层过程 | 接收角色、协议状态、PTI 历史、能力、资源准入、已有及暂存规则、最终流关联和响应 | 仅凭诊断不能提交状态 |

按 §§7.1–7.8 的优先级处理。区分消息过短、事务和会话标识、类型及状态、必选错误、非强制部分处理、条件错误和语义兜底。重传可能要求重复此前响应。会话未激活可能要求返回状态 43。仅凭标识无法获得这两项事实。保留网络侧的可选分支和 SHOULD 强度。§7.1 还按错误阈值限定网络处置。§7.8 的 UE 状态 95 兜底只在没有具体语义处置时适用。

依据 24.007 §11.2.5，静态充分条件可以确定必须存在或缺失。可选 IE 单纯出现或缺失不会违反存在性要求。§§7.7.2 和 7.7.3.2 将已诊断的条件错误升级到消息级，即便错误发生在容器内。UE 忽略消息并返回状态 100。网络可以尝试处理，也可以忽略，此时建议返回状态。§§7.5.1–3 区分普通必选错误以及特定消息的释放、完成或拒绝。依据 §7.5.2，Registration Request 的 EPS NAS message container 只检查存在性及长度。

### QoS 顺序与反例

按 §6.3.2.3 在各自列表内依序处理规则、流描述和映射 EPS 承载上下文。保留原始及暂存状态。删除过滤器时可能引用原始规则。a5 的优先级冲突引用命令前的规则。a7 使用发现时存在的规则。GBR 检查可能需要最终集合、5QI 查询或 QFI 回退。按 QRI、QFI 或原因值统一排序均不能保持这些差异。

假设已有非默认规则 1，UE 处于非 NB-N1 模式，其他检查均通过。下列两条命令的操作相同，顺序相反。Go 原始解码及逐字节重编码均通过。

| 线缆 | 过程见证 |
|---|---|
| `2e0100cb7a000801000140010001c0` | 先删后改。a8 以 83 拒绝。丢弃暂存删除 |
| `2e0100cb7a0008010001c001000140` | 先改后删。完成并提交删除 |

若已有规则为默认规则，第一条的删除触发 a4，按 83 释放。按 a11 再次删除已不存在的规则可以成功。计数畸形不能证明实际观测到了特定列表。保留 b5 编码错误候选。不得只凭计数推断 b2（注 5A）、猜读过滤器或无条件发送原因值 84。通用可选视图与保留诊断分离。经过 §7 后哪些诊断可以触发动作，由上层过程决定。

对 b3、b7 和 b8 规定的继续处理分支检查 c/d。b7 要求另一条有效规则。b8 还可由另一条有效流满足条件。见证在继续条件不成立时采用剩余拒绝分支。命令内过滤器重复与新旧过滤器冲突的处置不同。§6.3.2.4 注 4 要求拒绝时丢弃命令的全部效果。§6.3.2.3 注 3 禁止仅凭映射承载错误丢弃授权 QoS 列表。纠正动作推迟到规定的完成点。注 6 允许合并符合条件的纠正动作。原因值由 UE 选择。实现容量和 Codec 预算耗尽各有独立含义。

建立过程对初始、初始紧急和 MA 请求，以及规定的已有会话转移或切换场景有独立检查。依据 §§8.3.2.1 和 8.3.9.1，同一授权规则正文在建立时为必选 LV-E，在修改时为可选 TLV-E。建立时默认规则的重复过滤器可以要求按 45 释放。修改命令内重复则要求以 45 拒绝。§6.4.2.2 对新请求的规则及流使用未分配标识。SMF 按 §6.4.2.4.1 决定拒绝。不得套用 UE 响应。

### 容器与长度审计

只有 Registration Accept 绑定 Type6IeContainer。§§8.2.7.54.1 和 9.11.3.98 给 7D 分配独立的 TLV-E 命名空间。标识 01–04 选择 Extended LADN、位置有效性及两种 Partial NSSAI 使用位置。依据 §§9.11.3.96 和 9.11.3.103，01、03 和 04 可以合法取零长度。依据 §9.11.3.100，02 至少需要 14 字节的值。按 24.007 §11.2.5，7E/7F 要求强制理解。发送 7D 时网络须考虑早期接收方行为。容器内不得套用外层标签表。

264 个原读取器对照均有真实的后继 4B IE。252 个未知键中，250 个跳过自身有界单元，2 个升级。另 12 条覆盖合法条目、内部键与外层标签同号、重复或乱序、并发错误、内部语法和不完整尾段。按 §7.7.3.1，完整但非法的可选子项在局部视为缺失。末项不完整时消费父区域剩余字节。父区域截断时不得借用后继 IE。见证按 §§7.6.4.2–3 和 8.1 采用物理首次出现及表中顺序。轨迹同时保留非法首项和被忽略的重复项。本实验对投影空列表不发送可选容器，原始证据仍记录其存在。并发错误下的这些选择仍需评审。内层条件规则仅测试处置决定。四个实际使用位置均为可选。

保留 Q 的逆序后继作为游标压力测试。R 在 MBS 后接 5A，在 ePCO 后接 74，在 CAG 后接 7D，在 QoS 后接 7B。74 载荷只检查外层合同，不代表验证 TS 24.539。不得将 Type 6 IE container 的恢复规则推广至任意 TLV-E、ePCO 或不透明委托。

427 个消息 IE 使用位置中，四处上限超过载体。§8.1 明确第 6 列只提供参考。依据 24.007 §§11.2.1.1.1–4，Type 6 的值上限为 65,535。将该上限用于 LV-E 授权规则及两处 Service-level-AA（§§8.3.2.1、8.3.17.1、8.3.18.1）。分别检查 65,535 和 65,536。Relay Key Request 已记录冲突。§8.2.34.1 指定 LV，当前固定使用位置最多为 255。§9.11.3.89 指定 Type 6 且长度占两字节。生产宽度仍待决。不得通过重试推断 LV-E。审计未修改上游声明。

### 复现与限制

运行 NAS defaults 工作流，查看 joint-results 中的 r-sites.csv、r-widths.csv、r-routing.csv、r-decisions.csv、r-establishment.csv、r-container.csv、r-cost.csv 和 r-replay.log。两份处置矩阵假设输入的谓词已被诊断。2,880 个修改组合包含无关标志及空置项。128 个优先级子集检查选定 UE 路径，未枚举可达会话。

Q 和 R 回放覆盖 58 条消息、461 个结构及 1,930 个字段。相对同一 P 基线比较 14,017 次解码观测和 1,957 次同输入编码结果。保留全部 638 条有界变化。直接比较这些变化的 PB 值、证据、游标、规范输出和成本。其中 300 条交 UE 复核，300 条交 SMF 复核，38 条属于其他投影。使用正常顺序后继时，原有 338 条轨迹全部一致。新增 264 条容器对照独立计量。继续检查 Python 生成、Pyright 和 Buf 跳转。

声明图有 737 条引用边，根计入时最大深度为 12。每个方向将每条引用边实例化一次，包含各备选分支。922 个合成调度用于验证[成本组合](../../design/schema/semantic-contracts.zh-CN.md#ordered-reception)。先比较栈执行和组合效果，再用 6,454 次试验比较内联与剩余额度执行。枚举最多 6 个节点、带保留或省略选择的 3,238 棵有序树，注入 37,492 个失败位置，另测深度 4,096 的链。覆盖兄弟结果保留及回滚。合成单位不能测量堆用量、合法消息数量或全部委托编解码器。参见 [NI-P16–19](../../verification/formal/formal-verification.zh-CN.md#reception-r)。

[CI #115](https://github.com/odango-chan/jiesheng-codec/actions/runs/52698801162)

<a id="s-length-audit"></a>
## S · 长度限制与 Relay Key Request（提案）

输入为固定 NAS Schema 上的 R 实验。V 按内容八位组计。消息表总长包括实际标签和长度前缀。TS 24.501 V19.6.2 §8.1 将第 6 列列为资料性说明。TS 24.007 V19.5.0 §§11.2.1.1.1–4 规定格式和长度编码。下列裁决限定物理容量。更短的值仍须检查合法性。

| 必选使用位置 | TS 24.501 依据 | 裁决 |
| --- | --- | --- |
| Relay Key Request 参数 | §8.2.34.1 为 LV 22–65537，§9.11.3.89 为 Type 6 | 显式区分两种解释。LV 的 V 上限为 255。建议采用的 LV-E 上限为 65535。 |
| 建立接受的授权 QoS 规则 | §8.3.2.1 为 LV-E 6–65538，§9.11.4.13 为 Type 6 总长 7–65538 | V 为 4–65535。去掉 IEI 后总长为 6–65537。保留后继 Session-AMBR。 |
| 业务级鉴权命令的 AA 容器 | §8.3.17.1 为 LV-E 5–65538，§9.11.2.10 为 Type 6 总长 4–65538 | V 上限为 65535。按 §6.3.1a.2 发送收到的载荷。提供了类型时携带类型。 |
| 业务级鉴权完成的 AA 容器 | §8.3.18.1 为 LV-E 5–65538，§9.11.2.10 | 上限相同。按 §6.3.1a.3 发送上层提供的载荷，收到类型时回送该类型。 |

### Relay 宽度为何需要裁决

固定的 ETSI PDF 在第 794/980 页（V18.14.0）、835/1024 页（V19.6.2）、839/1028 页（V19.8.0）均可复现消息行与定义的冲突。LV 遵循格式列。LV-E 提案依据明确的 Type 6 定义和图 9.11.3.89.1 中的两个长度八位组。总长 65537 与后者吻合。若按 LV-E 解释总长下限 22，内容只剩 20 个八位组，恰好容纳业务码、随机数与 UIT 所在八位组（3 + 16 + 1），没有标识符。仅将 21 保留为对照下限。执行前必须显式绑定。禁止自动回退，规范冲突仍在。

* UIT 0。依据 §§9.11.3.89、9.11.3.4，从身份 IE 第 2 个八位组开始。保留内层两个长度八位组。扣除 20 + 2 个八位组后，身份内容的物理上限在 LV 下为 233，在 LV-E 下为 65513。另行验证选定的 SUCI。
* UIT 1。TS 33.503 V19.2.0 规定 NAI 表示。TS 23.003 V19.6.0 §28.7.11 将该 NAI 限为 254 个八位组。此绑定下 V 上限为 min(载体容量, 20 + 254)，即 255 或 274。这是安全上界。可达性与标识符语法仍需验证。Go 委托接受不透明数据。65535 压力样本只验证封装。
* 唯一两端均未声明的 IE 为 TimeDuration。TS 24.501 §9.11.2.19 引用 TS 24.301 §9.9.3.68。V19.6.0 规定 Type 4 总长 5，故 V 为 3。将其列为外部合同候选。仅凭当前字节类型和未固定版本的委托不能推出该结论。

### 可省略的限制

独立读取原始 833 条规则、P 声明和 R 执行投影。生成 S 声明与 Python 存根。比较字段标识、重建后的类型限制，并将所有有效格式与区间逐项对照 Go 投影。后者在 R 引擎上隔离修改描述符，仅用于验证。

| 范围 | 结果 |
| --- | --- |
| 58 个消息、177 个 IE、226 个辅助类型 | 461 个结构、1930 个字段、737 条引用边。154 个 CHOICE 分支、94 个重复字段。其中 34 个带 SIZE。 |
| 177 个 IE 类型 | 88 对端点相等，88 对不等，1 个委托未声明。仅 4 个积类型通过严格标量覆盖检查且与旧端点相符。 |
| 427 个使用位置、854 个可能端点 | 已继承 407 个下限和 390 个上限。修正 3 个上限后继承 800 个（93.68%）。48 个位置保留 20 个下限与 34 个上限覆盖。 |
| 218 个布局、932 个步骤 | 167 处按布局标识调用，15 个步骤带具名长度来源。另查 28 条计数规则与 5 个计数分支。 |
| 82 个测量关系 | 68 个后续区域、14 个具名目标。均不含自身长度。删除已有 QoS 规则时保留常量 1。 |
| 79 个宽度静态确定的长度字段 | 4、6、8、16、24 位分别出现 2、1、48、26、2 次。直接容量分别为 15、63、255、65535、16777215。 |
| 3 条宽度规则 | ePCO 协议选项默认值可折叠为 8 位。保留 16 个 ePCO 容器分支与 7 个 AA 分支。后者还允许无长度字段。 |

声明集含 98 个枚举、680 个枚举项和 185 对显式标量范围。按消息及 IE 分别作为根，70 个根下的 348 条语法路径覆盖全部 82 个测量关系。94 个列表中，8 个同时具有 SIZE 与默认计数目标绑定，26 个只有 SIZE，20 个只有该绑定，40 个均无。另查分支、区域终点和委托，不能将后者视作无限长。

单独看 ECS 的两个 24 位长度字段，统一套用两个八位组的上限并不安全。外层区域仍可施加更小的限制。被拒 S-NSSAI 的 4 位长度容量为 15，仍须保留独立上限 4 和 8。S 保留了 NSSAI 的 72 对 144 和 EAP 的 1500 对 1501。[T](#t-joint) 对此作了修订。样本一致不足以证明可以省略。

在封闭积假设下，四个候选为 EthernetHeaderCompressionConfiguration、FiveGsAdditionalRequestResult、FiveGsDrxParameters、NbN1ModeDrxParameters。删除端点后均能按位覆盖重建上下限。实验外使用前须独立证明封闭性。P 到 S 删除 8 个类型端点（352 → 344）和 3 个槽位端点（75 → 72，含 427 个使用位置之外的槽位）。合计 427 → 416，减少 2.58%。计入的源文件从 524490 缩至 524246 字节。描述符集从 914687 缩至 914659 字节。Relay 宽度仍显式裁决。这是声明计数，与此前 416 条行为差异无关。

### 独立对照

TS 24.501 §9.11.2.10 表注与图 9.11.2.10.5 要求载荷类型后紧跟关联载荷。§§9.11.2.13、9.11.2.15 定义组件。单个载荷先扣除标签与长度的 3 个八位组。前置类型再扣 3 个。因此载荷内容上限分别为 65532、65529。其他参数还会占用空间。仅有类型或中间插入参数均失败。单向对照中两条消息均允许独立载荷。旧双向配对多拒绝 10 个定向样本。结构 Profile 保留单向蕴含。是否提供或回送类型由过程决定。

AA IE 本身可容纳一个八位组的待处理指示。仅把位置下限 3 保留为对照。独立的下限 1 实验恢复 4 个短值的结构往返。仅有待处理指示不能满足载荷发送义务。单载荷至少占 4 个内容八位组，带类型时至少占 7 个。两种发送义务均不能单独作为接收拒绝依据。

### 回放与复现

运行 NAS open types and selector audit 工作流。nas-relations 工件包含生成源文件、描述符与存根。在 joint-results 中查看 s-types、s-fields、s-enums、s-lists、s-sites、s-steps、s-paths、s-measurements、s-cases 和 s-counts（CSV）。路径按语法引用展开各备选分支，不声称联合可达。比较 s-reference、s-lv、s-wide、s-aa、s-directed 探针与逐输入的 s-wide-errors.csv。每个宽度独立验证，不回退。

* 固定 LV 时，修正四处上限保留回放中的 14017 次解码及 1957 次同输入编码观察，包括 Q 的 638 次恢复。LV-E 候选在这批回放中保持成功值、接受域和同输入编码。[37 个拒绝结果](r-s-relay.csv)不满足诊断强等价（1 个样本、34 个前缀、2 个追加变体）。
* 旧 LV 路径读到长度零。按 LV-E 读取时，1 个长度字段不完整，在偏移 4 失败。33 个内容不足，在偏移 6 失败。3 个完整区域的 V 为 33。前 20 个八位组后剩 13 个，起始 01 02 声明 258，实际只剩 11。均在身份内部失败。引擎在子项诊断中报告 13。不能把该数值当作消息绝对游标。追加在外层区域之后的字节不能补足子项。
* 五组各 90 个探针。合成 SUCI 对照保留 13 个内容八位组并补入内层长度。外层 V 改为 35。在匹配的 LV 和 LV-E 下，内层长度 12 导致尾部剩余，13 精确往返，14 导致长度错误。原始样本未改写。
* 定向探针给出成功域不同的反例。一个 21 八位组的不透明值能按自身宽度往返，换宽度则失败。在 255 和 65535 验证最后可编码值，再增长对象进行编码。检查拒绝时无部分结果，输入字节不变。QoS 压力列表以重复标识符检验封装，不代表合法会话过程。
* 算术对照检查 1647020 组父区域、头部、后缀和长度组合。对所列不超过 16 位的宽度穷举，对 24 位检查边缘值。Pyright 命中 461 个类、1929 个字段及 1 个适配项。Buf 命中 427 个 IE 使用位置。存根语法树与 P 相同。有限检查不能证明所有输入、预算与外部委托等价。

参见[线缆规则](../../design/schema/encoding-rules.zh-CN.md#length-measurement)及 [NI-P20–23](../../verification/formal/formal-verification.zh-CN.md#length-s)。

[CI #124](https://github.com/odango-chan/jiesheng-codec/actions/runs/52703024915)

<a id="t-joint"></a>
## T · 长度、委托与列表的联合可达性

**提案。** 从 [S](#s-length-audit) 的 LV-E 与 AA 单向相邻规则出发。目标是选定 Profile 的正确性，不要求兼容。可表示容量、条文上限和可构造长度分别判断。除特别说明外，以下长度均不含外层标签和长度字段。基准为 [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf)。[§8.1](https://itecspec.com/3gpp/24.501/s/8.1) 将消息表长度列列为资料性说明。

### 54 个端点的裁决

[逐项清单](s-t-endpoints.csv)覆盖 48 处的 20 个下限和 34 个上限。即使 T 修订了 S，清单也保留 S 原值。原本继承类型限制的位置若因类型修正而改变，也计入行为变化。

| 裁决 | 端点 | 依据 |
|---|---:|---|
| 继承 | 21 | [§9.11.2.2](https://itecspec.com/3gpp/24.501/s/9.11.2.2) 的 7–1503 含三个头部八位组。EAP 内容在 LV-E 中也为 4–1500。T 替代 S 的并集。只有 Relay Authentication Request 失去 1501。 |
| 放宽结构输入 | 5 | 两处 AA 继承 1。两处 LP-WUSPS 和 Registration Accept 中的 LADN 继承 0。仅试验结构，实际发送可能要求更多内容。 |
| 保留到角色选定分支 | 16 | 五个固定身份贡献十个端点。建议接口标识符两个，切片鉴权三个，SOR 确认一个。 |
| 按方向拆分 | 3 | 对照仍为两处允许、一处请求的 NSSAI 保留 72。建议改成发送最多八项，另行规定接收处置。 |
| 显式保留复核 | 9 | 四处接入限制、三个身份下限、EAP Request 下限和端口管理下限。 |

* 按 §§8.2.6.12、8.2.7.2、8.2.19.3、8.2.16、8.2.26.2 先确定身份用途，再计入头部。GUTI 为 1+10，S-TMSI 为 1+6，IMEISV 为 1+8。另有 [non-IMEISV PEI](https://itecspec.com/3gpp/24.501/s/8.2.26.4) 的 MAC 和 EUI-64 发送场景，长度集合为 {7,9}。下限 4 无法选择身份。注册和注销也要各自确定集合。不能把发送限制套给每个接收选择值。
* [§9.11.4.10](https://itecspec.com/3gpp/24.501/s/9.11.4.10) 下建议 IPv6 接口标识符的 SI6LLA 清零，长度 1+8。[§9.11.2.8](https://itecspec.com/3gpp/24.501/s/9.11.2.8) 中仅含归属切片且无映射时为 {1,4}。区间 1–4 会引入空洞。[§8.2.8.2](https://itecspec.com/3gpp/24.501/s/8.2.8.2) 选择 SOR 确认，头部一个八位组，MAC 十六个。
* [§5.5.4.4](https://itecspec.com/3gpp/24.501/s/5.5.4.4) 和 [RFC 3748 §4.1](https://www.rfc-editor.org/rfc/rfc3748.html#section-4.1) 支持 EAP Request 含 Type 时下限 5。不能套给 Success 或 Failure。[TS 24.301 §9.9.3.3a](https://itecspec.com/3gpp/24.301/s/9.9.3.3a) 允许空内容，首两个内容八位组须成对出现。承载限制信息时保留 {2,3}。[§9.11.4.27](https://itecspec.com/3gpp/24.501/s/9.11.4.27) 将端口消息交给 TS 24.539 §8。下限 5 需核实 DS-TT 选用的消息，仅凭 NAS 封装无法推出。
* [§9.11.2.10](https://itecspec.com/3gpp/24.501/s/9.11.2.10) 允许单八位组 AA 参数。[§9.11.3.111](https://itecspec.com/3gpp/24.501/s/9.11.3.111) 将八位组 3 标为可选。参考实现对空 LP-WUSPS 仍调用子项，错误从 INVALID_LENGTH 变为 TRUNCATED。建议仅在剩一个八位组时选择子项。本试验不授权发送空请求或空协商值。[§9.11.3.30](https://itecspec.com/3gpp/24.501/s/9.11.3.30) 允许零个 LADN，同时描述了正数列表。结构空值和[注册发送义务](https://itecspec.com/3gpp/24.501/s/8.2.7.12)分开。

编译后的 T 实验删除 26 个声明。类型端点仍为 344。含 427 处以外的槽位端点从 72 降至 46。合计 416 → 390，减少 6.25%。计量源文件从 524246 降至 523818 字节，描述符从 914659 降至 914586 字节。21 处继承保留原有效上限。五处放宽与 Relay 的继承变化属于 Profile 替换。其余 28 个均未计入删除。

### 联合约束和见证

* [§9.11.3.38](https://itecspec.com/3gpp/24.501/s/9.11.3.38)。IE 内容上限为 8320。最多 32 条，每条 1+255，得到 8192。见证使用各不相同的类别码和优先级。正文含三个头部八位组、一个选择器、一个计数和 50 个五八位组的 S-NSSAI 长度值对。检查 0 至 8192 的全部前缀、第 33 条和虚假计数。单组件计数后最多剩 250 个八位组。可放 125 个短 S-NSSAI，或在应用值为空时放 14 个 OS 标识符。若应用值至少占一个八位组，14 降至 13。要求[非空 APN 标签](https://itecspec.com/3gpp/23.003/s/9.1)后，DNN 计数上界降至 83。其他组件和可选后缀共同占用余量。
* [§9.11.3.101](https://itecspec.com/3gpp/24.501/s/9.11.3.101)。条文的 16 个切片不能同时放入 255 个八位组。按图，最短每项 1+2+1+17 = 21。最多 12 项。11 个短项加一个带 SD 的项恰好 255。13 项至少 273。单个最短切片给时间窗留下 251 个八位组，至多 14 个时间窗。[§9.11.3.100](https://itecspec.com/3gpp/24.501/s/9.11.3.100) 的位置模型则能达到 16 × (2+9+2+300×8) = 38608。
* [§9.11.3.9](https://itecspec.com/3gpp/24.501/s/9.11.3.9)。承载 k 个身份的部分列表消耗 4+3k、7 或 1+6k。跨列表累加逻辑身份数。16 个时最大 112。长度 8 不可达。[Partial NSSAI](https://itecspec.com/3gpp/24.501/s/9.11.3.103) 每个列表至多 15 个身份，得到 105，再得 7 × (9+1+105) = 805。仅继承 112 会漏掉限制。LADN 结构长度集合为 {0} ∪ [10,1712]。要求至少一个非空 APN 标签后，首个正长度下界升为 11。外部命名语义另查。
* [§9.11.3.37](https://itecspec.com/3gpp/24.501/s/9.11.3.37)。带长度的 S-NSSAI 各占 2、3、5、6 或 9 个八位组。九个短项放得进 72。参考实现接受九个短项，拒绝九个长项。允许的 NSSAI 保留八个完整项后忽略独立区域余部。配置或待决 NSSAI 保留十六个。不能将这条接收规则外推到请求的 NSSAI。[Alternative NSSAI](https://itecspec.com/3gpp/24.501/s/9.11.3.97) 的正数分支为一至八对。按 [§5.4.4.2](https://itecspec.com/3gpp/24.501/s/5.4.4.2) 和 §5.5.1.3.4 保留显式零值用于清除。
* 对[非 3GPP 设备](delegated-structure-inventory.zh-CN.md#device-t)，设标识符非空，长 d 个八位组。a 为地址所占八位组，c 为活动端口列表数，p 为选中连接内所有端口范围数。要求 2+d+a+c+4p ≤ 255。d=1 时，不显式携带地址的 IPv4 分支容纳 62 个范围，含完整地址的 IPv6 容纳 58 个。双栈同时带两个地址和两个计数时合计 57 个。两个列表不能各自使用 57 个。1520 组参数在两种宽度下检查边界及下一总数的全部活动拆分。

### 复现和限制

查看 nas-relations 的 typed-t 源文件与 joint-results 的 s-t-* CSV。路径记录备选分支，不保证可满足。列表报告关联 SIZE、含分支目标的 COUNT、源条件、嵌套列表及委托。条件上界采用跨路径最宽的外层容量，对能推进的列表要求正八位组消耗。尚未确定的同级字段暂不扣除。纯证据列表没有发送上界。保留八个重数待决项、四个分支相关项和不完整子项。domains 文件仅在指定投影内给出精确集合。重复标识符不能证明过程合法。

用相同的 AA 单向规则比较 s-directed.log 和 s-t.log。另比 s-t-seven.log。Go 探针使用合成委托内容。空 LP-WUSPS 和 NSSAI 对照揭示参考实现限制，不能据此认证通用运行时。参见 [Load](../../design/schema/compilation-design.zh-CN.md#joint-load) 及 [NI-P24–27](../../verification/formal/formal-verification.zh-CN.md#joint-t)。

[CI #129](https://github.com/odango-chan/jiesheng-codec/actions/runs/52706639833) 检查 1660 条路径，消息 1197 条，IE 463 条。94 个列表中，55 个可达委托字段，37 个含嵌套列表。28 条 COUNT 规则对应 29 个目标。54 个端点中，37 个可达委托，其中 7 个也可达列表。各集合有交集。93 个列表有条件上界。列表下的 55 个字段引用涉及 48 条不同的委托规则。

S 单向对照和 T 在 14017 次解码、1957 次同输入编码比较中的观察多重集相同，含 638 次恢复。Pyright 命中 461 个类、1929 个字段和一个适配项。Buf 命中 427 处。每组 69 个定向样例中，分别有 32 和 36 个精确往返。参考实现也能往返含 33 条定义的 8200 八位组输入，违反条数限制。仅设 8192 的上限仍会放过 33 个小条目。暂停设备时参考实现进入了缺失的连接分支，故另用地址存在的样例测试位宽。扩展对照加入短条目反例、活动地址、独立七位描述符和 850 个前缀接收用例。未修改源快照或生产代码。

<a id="u1-domain"></a>
## U1 · 分支、计数和恢复后的可达域（提案）

以 [T](#t-joint) 为基线。目标是减少独立声明，同时保留能决定分支、边界和接收结果的事实。只修改审计生成物。用 [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) 核对消息和 IE。CI 在固定摘要的 PDF 正文定位条款编号，不能自动裁决条文。ePCO 另查 [TS 24.008 §10.5.6.3](https://itecspec.com/3gpp/24.008/s/10.5.6.3)。以下长度均为值八位组。计数均须注明所属区域。

### 位置端点

[逐端点表](t-u1-endpoints.csv) 对应 22 个字段。用[子类型和对象关系](../../design/schema/type-system.zh-CN.md#refine-u)划分。试验用显式角色模拟关系，尚未实现通用 ASN.1 编译器。

| 端点数 | 保留的语义 | 裁决 |
| ---: | --- | --- |
| 10 | GUTI 三处、5G-S-TMSI、IMEISV | §9.11.3.4 要求按身份选择。连首字节依次为 11、7、9。不能只检查长度。 |
| 6 | 建议 IPv6 接口标识符、SOR 确认、三处切片鉴权 | §§9.11.4.10、9.11.3.51、9.11.2.8。排除额外地址后为 9，确认为 17，排除映射组件后仅允许 1 或 4。 |
| 3 | 允许两处、请求一处 | §9.11.3.37。发送一至八项的长度为 2 至 72，排除 67、70、71。接收须按角色处理。 |
| 5 | 四处带限制信息、一处 EAP Request | [TS 24.301 §9.9.3.3A](https://itecspec.com/3gpp/24.301/s/9.9.3.3a) 的限制位要用第二个值八位组。[RFC 3748 §4.1](https://www.rfc-editor.org/rfc/rfc3748#section-4.1) 的请求至少含四字节头和 Type。只有确认相应子合同后才能替换下界。 |
| 1 | 非 IMEISV 的 PEI | 按 [§8.2.26.4](https://itecspec.com/3gpp/24.501/s/8.2.26.4) 选择 MAC 或 EUI-64，得 7 或 9。候选修正同时收紧继承上界。长度为 9 的 IMEISV 仍不满足此角色。 |
| 3 | 注册和 UE 发起去注册的身份、端口管理 | 暂留 4、4、5。[§5.5.1.2.2](https://itecspec.com/3gpp/24.501/s/5.5.1.2.2) 和 [§5.5.2.2.1](https://itecspec.com/3gpp/24.501/s/5.5.2.2.1) 的选择依赖可用身份。未证明所有 SUCI 语法的最短值。[TS 24.539 §§8.6.1、9.3](https://itecspec.com/3gpp/rel-19/24.539/s/8.6.1) 可给能力消息 1+2+2k，k≥1。[§6.4.1.2](https://itecspec.com/3gpp/24.501/s/6.4.1.2) 要求传递 DS-TT 所给容器，未在此限定唯一消息种类。 |

数字端点由 344+46 降至 344+21。19 个可推导端点、5 个条件端点和 1 项修正共减少 25 个数字。新增 19 次角色绑定和 11 种角色。只有独立已有的对象关系能推出绑定时才能连绑定一起省去。不要把 25 当作消失的协议事实。

### 列表与可选子结构

[94 项明细](t-u1-lists.csv) 按原序保留路径、条文、守卫和处置。S 的 43 行只声称局部结构计数投影。C 的 33 行另有外部语法、选定场景或最小消耗假设。B 的 4 行按分支求解。U 的 8 行仅分析正项，活动零项待决。R 的 5 行只给宽松界。E 的 1 行只存接收证据。charge 表示单项占用，budget 是该行分支可用或放宽后的区域，quota 是独立配额或计数容量。ceiling 取整除结果与配额的较小者。局部见证可重复最短结构，不保证标识符互异、所有委托有效或整个过程可执行。祖先和同级开销仍须相交。各行上界不能相加。

* 7、8、9、18、20、24、26、28、29、31、33 的 IE 只有一个列表，独立的正值长度与完整消费推出线缆非空。删去 11 个 SIZE.min。28 的未知项可能全部被忽略，不能再要求保留列表非空。12 和 27 另删两个过严下界。[TS 23.122 附录 C.4.1](https://www.etsi.org/deliver/etsi_TS/123100_123199/123122/18.07.01_60/ts_123122v180701p.pdf) 允许无规则的 SOR-CMCI。[§5.4.4.2](https://itecspec.com/3gpp/24.501/s/5.4.4.2) 要求清除时显式发送零长 Alternative NSSAI。缺失不触发清除。
* 8、18、19 按累计拒绝项保留前八。19 的四位码解为 min(码+1,8)。10、11、36、37 对相应五位码用 16。连续 TAC 段长 7 也能代表多项。9 的全 PLMN 分支另算。21 每切片保留前 16。24 至多 32 块，其中至多 4 块含 TAI。25 的原 80 字节仍可容纳 40 个短项。只有加入来自配置集合且不重复的条件，才有 16 项的推论。
* 31、32 每窗 17、18 或 26。单块最长可用 251 字节，最多 14 窗。每个切片最少 21，故 255 字节载不下 13 个。55 的 LCI=0 只省长度。LCI=1 时按当前 Schema 至少一个普通 ID，CAILI=1 又需两字节长度和至少七字节内容。不能让两表各占整段。75–78 同理，详见 [T](#t-joint)。
* 61 的 [§9.11.4.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.8) 既列出创建时的 E 语义和禁止使用零值的注，又写创建和删除时忽略该位。候选发送选创建 E=1、删除 E=0。接收不由此推出拒绝。67 的 §9.11.4.12 明确创建 E=0 和删除 E=1 为保留组合。两者的修改均须正项。4 位与 6 位是计数容量。63、64 按 §9.11.4.13 优先应用删除和不改过滤器时的零项特例。创建和替换允许零项，增加须正项，删除过滤器走标识符表。PFPI 路径没有这条四位计数。
* 13–16 的 SI、SI-LS、71 的 QFIPI、81 的 MSAI、82 的 MSCI 和 86 的 PLMN 子区分别保留门控。首项标星或有计数字段不能单独证明活动时允许零项。81 的一字节长度只容纳 31 个八字节 CGI。82 的每组占 24 或 42。34 的组件互斥、52 的数据集、68 和 80 的 TMGI 与地址、70 的多条 PFPI 分隔仍需完整成员合同。不得据宽松界删除约束。
* 72、73 的报告各有一个计数字节，单报告至多 254 个标识符，最多 127 个最短报告。[§9.11.4.38](https://itecspec.com/3gpp/24.501/s/9.11.4.38) 的零计数忽略整个 IE。91 在本版仅允许一项，备用格式忽略该项。92 的备用值仅忽略该值。对 45，将第 33 条视为可选 IE 语法错误并按 [§7.7.1](https://itecspec.com/3gpp/24.501/s/7.7.1) 处理是候选解释。只在完整外框内撤销该 IE。不能套用 44 的截取前缀策略。

### 验证范围

[CI #134](https://github.com/odango-chan/jiesheng-codec/actions/runs/52710161471) 的 461 个结构、1930 个字段和 427 个位置均纳入检查。列表 SIZE 从 34 降到 21。按数字端点、列表 SIZE 和新增角色绑定各计一处，424 变为 405。这个口径未计入角色定义。业务 PB 从 523818 降至 523705 字节。计入配套声明，源码从 1574217 增至 1574320，描述符从 914586 增至 914735。建议复用已有对象关系，暂不冻结新增角色枚举。

Python 存根仅排除 wire_p_pb2 导入后比较语法树。Pyright 命中 461 个类、1929 个字段和一个适配项。Buf 命中 427 个使用位置及 36 个 wirep 选项。试验生成 2092 行长度位图和 24 行操作投影。位图第 n 位为 1 表示该条件下长度 n 可达。55 的 count 列记录分支最大项数，位图合并该分支内所有普通 ID 项数。没有为 94 行都构造完整消息。351279 次局部整数检查与 12696 次分支检查均属有限验证。

与 T 七位对照比较，区间展开和分方向试验在 14017 次解码、1957 次同输入编码比较中观察多重集相同，保留 638 次恢复。区间适配器不能表示全部分支守卫。其余守卫另作谓词检查。在共同的 75 个定向用例中恰有 11 项变化。空 LP-WUSPS 一项、暂停连接四项改为精确往返。四项超额允许 NSSAI 仅保留前八。两项超额定义撤销整个 IE。另加八例检查后继 IE 和独立发送超额。见工作流 joint-results 的 u1-*、s-u1.csv 及[证明义务](../../verification/formal/formal-verification.zh-CN.md#refine-u)。

[CI #135](https://github.com/odango-chan/jiesheng-codec/actions/runs/52710783357) 再用同一分方向描述符单独放开 12、27，完整回放仍无观察差异。九例对照中，注册接受和配置更新的显式空 Alternative NSSAI 从缺少必选项变为精确往返。缺失和完整一对均可往返，半对仍截断。四个 SOR 用例在两侧均因未选中的 GAD 委托预检而返回 INCOMPLETE_RULE。另用已有的祖先预检隔离试验检查空 CMCI，实际选中缺失合同的分支仍须失败。隔离成功不能替代完整接收符合性。
