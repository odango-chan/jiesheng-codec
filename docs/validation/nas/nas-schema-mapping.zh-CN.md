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
| ELEMENT_LAYOUT | Sequence / 消息边 / Repeat / Length / Choice / Delegate | 有序步骤、嵌套块、重复元素和显式终止能否组合式规范化？ |
| PLACEMENT | Placement / positioned regions | 能否表达锚点、分段顺序、共享八位组和精确边界？ |
| LENGTH_WIDTH | Primitive / Length | 长度宽度选择和依赖判别字段的分支能否表达为类型化参数？ |
| ALTERNATE_IEI | Choice / Dispatch | 主、备用线缆选择值能否表达，而不在核心引擎中增加 IEI 专用分支？ |
| COUNT | Count / Repeat | 计数来源、分支选择和列表关联能否通用表达？ |
| LENGTH_DERIVATION | Length / BoundedRegion | 被测量区域、起点、包含规则和条件推导能否表达？ |
| CONSISTENCY | Value constraints / cross-field relations | 这是通用关系合同、Load 约束，还是 Decode/Encode 校验规则？ |
| DELEGATED_STRUCTURE | Delegate / C1 字节序列 / BoundedRegion | 交接边界是否精确？能否保留字节而不声称理解内部语义？ |

该表是映射工作清单。“通用设计领域”一列同时列出 CoreSyntax 构造器和语义子特征。Length、Count、Condition、Scope 均不单列为 CoreSyntax 构造器；其表达方式以 [semantic-contracts.zh-CN.md](../../design/generic-codec/semantic-contracts.zh-CN.md) 为准。该表不表示 Jiesheng 已经支持这些构造器。

### 3.3 Layout 步骤清单

NAS Layout 语言目前定义了以下步骤：

| Layout 步骤 | 通用设计领域 | 必须明确的语义问题 |
|---|---|---|
| FIXED_OCTETS | Primitive / Reserved region | 固定值、所有权，以及该区域是实际输出还是仅用于检查 |
| FIELD | Primitive / Value bridge | 字段身份、位置、宽度、值约束和 Cursor 来源 |
| LENGTH_FIELD | Length / BoundedRegion | 前缀宽度、测量区域、是否包含前缀、溢出和父 Cursor |
| DISCRIMINATOR_OCTET | Choice / Dispatch | 选择字段所有权、消费规则和共享位规则 |
| ONE_OF_VARIANT | Choice | 分支选择、分支边界和所选值的存在性 |
| REPEATED_ELEMENT | Repeat / 消息边 | 元素计划、计数或终止符、进度和尾部行为 |
| CONDITIONAL_BLOCK | Presence / Condition / Sequence | 事实可用性、Absent 消费量和嵌套 Cursor 行为 |
| END | Sequence / BoundedRegion | 精确结束边界和父 Cursor 返回值 |
| DELEGATED_PAYLOAD | Delegation / C1 字节序列 | 交接边界、所有权、保留和重新输出 |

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
| DELEGATED_STRUCTURE | 115 | 有界 Delegate / C1 字节序列 | 113 条标记为 DELEGATED 且 boundary_known=true；2 条为 INCOMPLETE 且 boundary_known=false。边界已知不等于内部内容已验证 |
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
| Delegated Payload | C1 字节序列 或有界 Delegate | 精确交接区域、保留策略、委托方是否必须消费全部字节 | 113 条源声明边界已知规则，2 条不完整规则；不能声称内部语义已验证 |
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
| §9.11.4.13 表 9.11.4.13.1，QoS Rule | 恰好完成选定数量的过滤器。由本规则余量区分无尾部、仅优先级或两个字节。 | 零项不能确定尾部。[NAS-R04](#qos-cases) 区分源差异与流程限制。 |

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
- `R-EPCO-CONTAINER-LAYOUT` 的八个 NEXT_MARKER 值仅为历史子集。按[§4.1.11](#selector-cases)检查列表归属、结束、短 ID 和零消费交接。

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
| `ExtendedLadnEntry` §9.11.3.96 | 在 TAI 长度前插入长度及 S-NSSAI。图 9.11.3.96.2 将 TAI 段放在 n+1。表中小标题重复使用 m+1，会与 S-NSSAI 重叠。收发均采用 [n+1 裁决](#placement-scope)。 |
| `NssrgValuesForSnssai` §9.11.3.82 | 每项八位，止于当前块边界。UE 最多保留 16 项。遇到 17 项时，跳过末项仍要推进到块尾。 |
| `OnDemandNssaiInformation` §9.11.3.108 | 扣除包含长度的完整内嵌 S-NSSAI。余 0 字节时没有定时器，余 3 字节时能容纳定宽委托的定时器。其他余量无法精确匹配已知布局。Load 需确定该选择规则，Decode 检查实际余量。 |
| `ProtocolDescriptionEntry` §9.11.4.39 | 长度为 1 时只有规则标识。其他情况下由 PILPI 决定是否带载荷列表。若携带，从含两字节长度前缀的条目起点算，HEIPI 清零时列表长度在偏移 4，置位时在偏移 6。缺失的扩展不占字节。 |
| `ExtendedCagInformationListEntry` §9.11.3.86 | LCI 和 CAILI 均置位时，第一段列表有独立长度。固定副本要求其至少 4 字节。第一段为 4 字节时，从含两字节长度前缀的条目起点算，第二段长度位于偏移 12。按条文忽略条目末尾的多余字节，不能把它们当作下一条目。 |
| `CipheringDataSet` §9.11.3.18C | 两组共享字段的掩码均为 `0xF0` 和 `0x0F`。委托的起始时间宽 5 字节。TAI 长度为零时省略列表。还需独立核对 C0 前的密钥边界。 |
| `NsagEntry` §9.11.3.87 | 优先级占一字节。仅有 0–255 的值域不能声明宽度。需绑定该宽度，再用 NSAG 终点限制带长度前缀的可选 TAI 段。 |
| `QosRule` §9.11.4.13 | 掩码 `0x40` 和 `0x3F` 留出备用位 `0x80`。下行时第 7 位也为备用位。需为 Precedence 绑定一字节宽度，并核对下述修改操作。 |

**偏移检查。** 将每条 LADN 放在缓冲区偏移 3。d、s、t 分别为 DNN、S-NSSAI 和 TAI 的值长。按 Registry 长度步骤推进，将各尾部起点和终点与分段顺序对照。两类条目长度分别为 `2+d+t` 和 `3+d+s+t`。d 遍历 1–100，t 遍历 7–112，s 取 {1, 2, 4, 5, 8}。两类分别有 10,600 和 53,000 种形态，偏移全部相符。边界缩短一字节时均失败，放宽一字节时均剩余一字节。最后一项只检查分配给单条记录的区域，父容器仍可有后续条目。未检查子字段内容合法性，也未运行生产实现。

**QoS 检查。** 计数与尾部交叉核对见[§4.1.12](#qos-cases)。表内结论不裁决额外流程限制。

#### 第 7 项对省略 Placement 的判断

**位置结论。** 十条规则均在某个块后按序排列相邻段。新声明可直接描述这些位置。旧快照仅作证据。见[执行审计](#six-audit)。

以所选块结束时的游标作为首段起点。跳过的块返回进入时的游标。每个生效段按核定宽度推进一次。共享一个字节的字段分配各自的位，合起来只推进一次。缺失段不绑定字段，已出现的零长段仍可绑定字段。按段归纳，每一步的起点都与相邻分段的顺序定义相同。前提是条件、宽度、掩码、边界和尾部策略一致。存在未说明的空洞、跨区域定位或重复写入时，该推导不成立。

| 分组 | [矩阵](placement-vectors.json)中的实例 | 位置判断和剩余工作 |
|---|---|---|
| `layout` | P03 LADN、P04 NSSRG、P07 Extended LADN、P10 协议描述 | 已有长度步骤、局部块终点或标志可确定游标。P07 采用图示坐标。P10 的头扩展缺失时取标志字段终点。 |
| `bound` | P05 Extended CAG、P08 按需 NSSAI | P05 在 LCI 置位时用独立列表长度限制第一段重复。否则 CAILI 必须清零，使用条目边界。P08 在完整子项后需要显式声明余量为 0 或 3 的选择。两处均不能从可选字段猜条件。 |
| `width` | P01 QoS、P02 加密数据集、P06 NSAG、P09 PDU 地址 | 分别为Precedence、密钥、优先级和 SMF 地址补充或独立推导可核验的字节宽度，依次为 1、16、1、16。P02 只有证明前两个字节和密钥无空洞地占满前缀，才能用第 19 字节的固定起点推导宽度。其他条件见下文。 |

- **P01。** 仅在本使用点完成源声明与[计数列表合同](#qos-cases)的协调后，才能替换按容器耗尽的终止方式。所选列表将终点交给两个尾部段。所属规则终点仅为上界。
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
- [NAS-R06](incomplete-rule-impact-audit.zh-CN.md#support-cases) 统计 6 个消息字段上的 7 个结构组合。确认分支无法选择更新数据。PFPI 排除后续组件判定。声明可执行范围前先应用 [LD-U](../../design/schema/compilation-design.zh-CN.md#ld-u)。

**处理方式与正确性分开判断。** 保持源就绪状态不变。258 条 Direct 候选只保留过程元数据。456 条 Normalize 候选依赖类型化绑定和边界。114 条 Delegate 候选包含 113 条结构和一条布局。三条 Unsupported 对应不完整路径。两条 Generic gap 需要裁决 C2 退出时的断言方案，以表达配对和互斥。两者均未要求增加协议专用指令。

`Defective` 仅表示对特定源关系的候选缺陷判断，标记八条 [TV 边界冲突](delegated-structure-inventory.zh-CN.md)、P09 上行谓词及 CE-18 的 SD 守卫。其余 823 条在完整正确性上保留 `Unresolved`。复核标签为空不代表通过。尤其需要为条件控制线缆布局的用法提供证据。后续先追踪 28 个嵌套委托引用和独立入口边界，再逐条核对 Encode、Decode 和失败样例。本轮统计不触发源迁移或设计冻结。

<a id="nas-review"></a>

### 4.1.8 RV-01–07 · 双向追踪同一条消息

**设计见证，尚未执行 Runtime。** 对照 [TS 24.501 V19.6.2 第 779–780 页](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=781)、图 9.11.3.32.1、[AuthenticationRequest](../../../examples/NAS/schema/nas_5gmm.proto) 和 [NasKeySetIdentifier / Abba](../../../examples/NAS/schema/nas_5gmm_ies.proto)。表 8.2.1.1.1 给出出现布局。成对半字节中的第一项占低半字节。下文位位置从最高位起按零编号。此结构用例不带可选 IE。实际过程适用性仍须遵循 §8.2.1.2–5。

| 源 | 候选 IR → 计划 | AR-D · 解码 `7E 00 56 0D 02 00 00` |
|---|---|---|
| #1–4 · `nas_message`、`nas` | C4 有界预读 → 唯一 MessageEntry。C2/C1 消费头部一次。 | [0,24) → EPD 126、备用位 0、安全头类型 0、消息类型 86。 |
| #5 `ng_ksi`、#6 `spare_half_octet_2` | 源位置绑定互斥掩码。物理顺序变化时保留源身份。 | [24,28) 备用位 0、[28,29) `tsc=true`、[29,32) `nas_key_set_identifier=5`。 |
| #7 `abba`、`R-DELEGATED-ABBA` | C3 单字节 L 只计算 V。消息边进入 Abba。C1 保留原始内容。 | L [32,40) = 2，V [40,56) = 00 00。终点 56。外部安全语义未验证。 |
| #8–10 · 21 TV、20 TLV、78 TLV-E（十六进制） | C6/C4。保留三项适用性绑定，不执行。 | RAND、AUTN、EAP 缺席。可选部分消费零字节。 |

- **AR-E。** 独立输入消息标识 86、EPD 126、明文头、全零备用位、TSC 假、标识 3、两个零字节的 ABBA、可选项缺席。第 4 字节为 `(0 << 3) + 3`。由 V 长度得 L=2。预期 `7E 00 56 03 02 00 00`。标识 8 必须报错，不能截成三位。
- **AR-X。** 对照[相邻预算下的同一畸形值](#fault-cases)。同时记录检出位置和计费前缀。失败不提交部分消息。
- **AR-T。** 追加 `20 10` 和十六个不透明字节。预期 T [56,64)、L [64,72)、V [72,200)。若追加 `21` 和十六字节，则 TV 不带 L，终点为 192。后一项仅比较边界。RAND 委托冲突仍开放。

### 4.1.9 源清单核对及不同解释

在 `9b825fa3c61c2a7cc7b39a11663bb8852c2178a5` 静态比对。从[注册表](../../../examples/NAS/schema/nas_rules.proto)提取规则 ID，与[规则表](schema-rules-v8.csv)比较集合。按入口类型、入口、规则 ID 连接[路径表](schema-paths-v8.csv)。833 个不同规则均出现在 2,148 个不同配对中。2,105 行消息字段入口都能关联[字段表](schema-fields-v8.csv)。另 43 行来自独立 IE。该检查只验证键关联，路径可达性另审。

按文件、消息、字段、字段号、类型、编码顺序比对 `nas_message` 内直接带 `nas` 的声明。标量名换成描述符拼写。669 个线缆行均对应。第 670 个声明为 [PduSessionModificationRequest.unknown_information_elements](../../../examples/NAS/schema/nas_5gsm.proto) #100。它标有 `decoder_only`。**PM-X** 要求此集合永不发出线缆项。仅凭这个字段不能跳过边界不明的未知 IE。

**RV-04 · 两条 Generic gap 仍待裁决。** 将 `R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY` 绑定到 PayloadContainer 的三个存在性槽。零项仅通过互斥检查。两项即使字节相同也失败。完整性由独立选择规则决定。对 `R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING`，按源中的相邻一一配对策略，[0040,0070] 通过，[0040,0020,0070] 失败。[0070] 可以区分要求逆命题与只要求正向。接受较强关系前须核对规范方向。两项假设均不改变 Registry v8。

<a id="rx-cases"></a>

### 4.1.10 NAS-R01 · 接收判据 · 提案

以下案例用 [NAS Profile §4.2](https://github.com/odango-chan/jiesheng-codec/pull/27) 与[通用合同](../../design/schema/semantic-contracts.zh-CN.md#receive-policy)复核 [#29](https://github.com/odango-chan/jiesheng-codec/pull/29)。独立于引擎核对 [TS 24.501 §7.1–7.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=773)、[表 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076) 和 [TS 24.007 §11.2.4–5、11.4.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=115)。位偏移相对各片段从零起算。未特别说明时预算充足，由 UE 接收。不据此判断外层处理和上层流程合法性。

| ID | 输入及作用域 | 预期观察与对照 |
|---|---|---|
| RX-01 | Configuration Update Command `7E 00 54 D1 D2` | 从 [24,32) 保留 #5，ACK=1、RED=0。跳过超额 [32,40)。结束于 40，尝试两次。交换 D1/D2 后 ACK=0、RED=1。独立规范发送仅有首值时得到 `7E 00 54 D1`。 |
| RX-02 | AR-D + `20 10` + 16 × `00` + `20 10` + 16 × `11` | 保留 [56,200) 的首个 AUTN，跳过 [200,344)。拒绝发送两项单值。删掉末字节时在 336 报截断。 |
| RX-03 | Registration Accept `7D 00 04 01 00 00 FF 4B 01 01` | 保留零长 Extended LADN [24,48)。FinishTail 处理 [48,56)。从 56 读 #102，`rec_req=true`，结束于 80。外层 L 改 8 时在 80 报截断。 |
| RX-04 | (S)RTP `02 02 02 80 02 02 60` | 物理数 2。载荷类型 128 导致跳过 [8,32)。保留索引 1 的类型 96，结束于 56。80 改 7F 时两项都保留。截断末项不能满足计数 2。 |
| RX-05 | Registration Accept `4B 00 4B 01 01` | 若确认 #102 空值为语法错误且无兼容旧布局，首项按畸形忽略，次项按超额忽略。到 40 为 Absent。此组合解释待复核。首项改为 `4B 01 00` 时到 48 得到已出现的 false。 |
| RX-06 | Registration Accept `7D 00 07 4B 00 01 01 01 00 00 4B 01 01` | 内层未知 TLV-E [24,56) 不能选中外层 #102。保留内层 01 [56,80)，外层 4B 读至 104。将内层未知键改为 7E 则按 CR 拒绝。 |
| RX-07 | Authentication Request 可选尾段 `70 00 01 D1 10 01 00 F0` | 未知非 CR 区间分别结束于 32、56、64。无事实。10 改为 0F 触发必选信息错误。已知乱序非 CR 项按自身宽度跳过，不产生值。 |
| RX-08 | Registration Accept `4B 02 01 FF` | 已知前缀给出 `rec_req=true`。忽略尾段 [24,32)，结束于 32。移除 FF 时外框在 24 截断。 |
| RX-09 | 合成作用域槽 A，别名 a，First(2) | A1 a2 A3 保留索引 0、1。嵌套实例从 0 重新开始。可选项语法事件仅排除一个有界槽。仅改类别为 C 或 M，分别得到 ConditionalInformationError 或 MandatoryInformationError。 |
| RX-10 | RX-01 重复预算为 1 | 第二次尝试在 32 报 ResourceExhausted。无部分输出，不退费。另注入诊断分配失败，核对相同原子性。预算充足时 Strict 拒绝超额，First(1) 成功。 |

**来源。** 对照 [5GMM 声明](../../../examples/NAS/schema/nas_5gmm.proto)、[Type 6 容器](../../../examples/NAS/schema/nas_5gmm_ies.proto#L12948) 和 [(S)RTP 项](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1820)。RX-01 至 RX-08 依赖对应使用位置的接收规则。RX-09 为合成组合。RX-10 单独改变预算或策略。固定副本未提供完整的处置表，不能将此处的候选绑定当成已加载的 v8 行为。

**补充对照。** RX-07 的乱序片段改用 Registration Accept `4B 01 01 7D 00 03 01 00 00`。按表中 #102 在 #101 之后的顺序检查。先保留 #102，再跳过乱序的非 CR 项 #101，终点 72。RX-03 另测 `7D 00 06 01 00 00 02 00 01 4B 01 01`。第二个内层头声明还需一个字节，容器内已无余量。在 72 结束内层并读取外层 4B，终点 96。禁止借用 4B。

**有限算术检查 · 2026-12-29。** 对照按物理名次过滤与先取前缀再过滤。字母表含两个有效值、一个畸形可选值及一个无关忽略键。枚举长度 0–6，N=1,2,3。共 16,383 组一致。对全部 256 个字节比较外层掩码与内层 TLV-E 分类。外层单字节 128、TLV 112、TLV-E 16，CR 分别为外层 18、内层 2。对剩余量 r=0–255 与 L16=0–65535 的组合，比较受保护减法和数学总宽度。16,777,216 组均一致。r 小于 3 时长度仅为枚举占位，禁止实际读取。本轮仅检查算术与投影，上述向量的运行时状态仍为 NOT_RUN。

<a id="selector-cases"></a>

### 4.1.11 NAS-R02/R03 · 共享及方向选择 · 提案

采用 [Profile #27](https://github.com/odango-chan/jiesheng-codec/pull/27)、[键语义](../../design/schema/semantic-contracts.zh-CN.md#choice-key)及 [SP-01–06](../../verification/formal/formal-verification.zh-CN.md#selector-proof)。下列片段从位 0 开始，终点不含在区间内。独立检查所属列表、分支、事实、游标和错误。边界探针不判定完整流程或嵌入值是否合法。

**源声明 → IR → 绑定行。** [注册表](../../../examples/NAS/schema/nas_rules.proto#L808) 在第 808 和 3809 行声明共享。[5GSM 源](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2581-L2602) 读取八位，字段 #8 使用逻辑值 0A。通过带格式的键同时解析存在性和宽度规则。在 [5GMM](../../../examples/NAS/schema/nas_5gmm_ies.proto#L3676-L3717) 上检查同一所有权模型。

```text
AA     = take8(b) → classify(b) → Nibble(A) → (AA-Pending, NoLength, #8, view(b,01))
CIoT   = take8(b) → (b & E0) >> 5 → 1 → (SMS, Bound(parent), view(b,1F), rest)
ePCO   = (phase, StaticLoad(direction), Fact(item.id)) → (CaseId, L, branch, action)
Req#13 = (Additional, UL, 0023) → (UL23, L8,  SupportRules #3, ignoreExtraContents)
Acc#19 = (Additional, DL, 0023) → (DL23, L16, RulesValue,      exactChild)
```

末两行分别实例化[修改请求](../../../examples/NAS/schema/nas_5gsm.proto#L259-L275)和[建立接受](../../../examples/NAS/schema/nas_5gsm.proto#L1193-L1209)。DL 行是待满足的设计目标。[v8 值联合](../../../examples/NAS/schema/nas_5gsm_ies.proto#L724-L807) 对 0023/0024 提供 UL #3/#4，缺少对应的两个类型化 DL 分支。未知成员及固定 8 位注解都无法修复该冲突。版本化修订前拒绝全范围加载。

| ID | 输入或变异 | 预期观察 |
| --- | --- | --- |
| SC-01 | `A1 50 01 01` | 待处理，无 L。后项 IEI 在 8，L 在 16，服务状态在 [24,32)。 |
| SC-02 | `AF`、`A0`、`0A` | AF 规范发送为 A1。A0 值保留。0A 未命中半字节键。后两者都不产生有效待处理事实。 |
| SC-03 | `F2` | 以 2 选择 5G-GUTI #12，保留高位给子节点。仅此前缀不能作为完整身份成功。 |
| SC-04 | `20 01`、`20` | CIoT SMS 主体 [8,16) 与主体缺失。另一布局的 3/2/3 位段争议单独保留。 |
| SC-05 | `40, Ignore, 70` / `70` | 有效序列的 FollowedBy 均通过。线序邻接拒绝前者。双向 AdjacentPairs 拒绝后者。 |
| SC-06 | `7B 00 04 80 00 23 00` | UL23，L8=0，终点 56。按 DL 解读时在 56 缺少第二个 L 字节。禁止重试。 |
| SC-07 | `7B 00 09 80 00 23 00 04 01 00 01 40` | DL23，L16=4，RulesValue [64,96)。没有第二层 IE 头。 |
| SC-08 | `7B 00 05 80 00 23 01 FF` | UL 忽略内容 [56,64)。禁止把 FF 交付为 DL 值。 |
| SC-09 | 将 SC-06/07 中的 23 换成 24 | UL 支持 #4 与 DL 流描述。先检查分帧，再判值是否合法。 |
| SC-10 | `7B 00 04 80 00 0D 00` | UL DNS IPv4 请求归入 Additional。在 32 交接，ID 只消费一次，终点 56。 |
| SC-11 | `7B 00 01 80` / `7B 00 02 80 00` | 到 32 直接结束与在 32 遇短 ID。禁止借用下一 IE。仅允许范围已确定的外层恢复。 |
| SC-12 | 用 UL 支持分支编码 DL23，或对 01 位写两次 | 输出前拒绝分支冲突。Load 拒绝重复所有权。 |
| SC-13 | 交错执行 UL23 和 DL23。在前瞻或掩码合并后失败。 | 分别持有 CaseId。恢复失败帧，保留诊断位置和已耗工作量。 |

**9b825fa 静态核对。** 以下为有限比较。SC-01–13 尚未执行 Codec 测试。

- 对照 [TS 24.501 表 9.11.2.10.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=876)，256 个首字节分为 16 个 A-、5 个短 L、1 个长 L 及 234 个其他代码。16 个中八个 SLAPI=1，只有 A1 同时清零备用位。两个 3 位投影（07 或 E0）的各代码均对应 32 个首字节。
- 对 F0/0E/01 组合 8 种偏移 × 256 个源字节 × 256 种邻位模式。524,288 次插入均保持外部位。以掩码 00,01,07,0E,0F,1F,E0,F0,F8,FF 的全部归一化模式对照枚举和交集公式（143,641 次比较）。对忽略、40、70、其他组成的 5,461 条长度 0–6 的序列，比较待配对扫描与投影后的单向谓词。未发现差异。
- 核对 nas_5gsm.proto 中 15 个直接 7B 使用点（7 UL、8 DL）。按 [TS 24.008 V19.5.0 §10.5.6.3](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 比较注册表 16 行及默认值，覆盖 131,072 个方向/ID 组合。双向的 0041,0051,0056 使用 L16，DL 另有 0023,0024,0030,0031,0032。宽度全部一致。该比较不判定合法性或值分支覆盖。
- 每方向容器表覆盖 0001–002B、0030–0032、0035–0041、0047–004A、0050–0052、0056–0058 和 FF00–FFFF（325 个代码，含保留及运营商代码）。与核对的四个协议 ID C021、C023、C223、8021 无交集。此比较未分类其余 65,207 个代码。不得据此推导拒绝或命名空间已完整覆盖。

<a id="relation-cases"></a>

#### RV-06/07 · 各 NAS 选择位置共用关系 · 提案

**证据边界。** 结合[关系声明](../../design/schema/language-design.zh-CN.md#object-sets)、[准入检查](../../design/schema/compilation-design.zh-CN.md#ld-table)、[REL-P1–P6](../../verification/formal/formal-verification.zh-CN.md#relation-proof)及 [Profile #27 §§3.3.1、7.3](https://github.com/odango-chan/jiesheng-codec/pull/27)评审。对照采用 9b825fa 中固定的 73b5a7c 快照和上述 TS 24.008 位宽注释。这里 TS 24.501 V19.6.2 的消息与身份绑定来自源声明观察。本次审查尚需独立复核对应条文。

**静态提取与算术检查**

1. 读取 [5GMM](../../../examples/NAS/schema/nas_5gmm.proto) 与 [5GSM](../../../examples/NAS/schema/nas_5gsm.proto) 的每个 `nas_message` 块。十进制与十六进制均按数值解析。[外壳](../../../examples/NAS/schema/nas_5gmm.proto#L7277-L7309)单列。普通消息码集合分别等于 [5GMM](../../../examples/NAS/schema/nas_5gmm_common.proto#L42-L83) 和 [5GSM](../../../examples/NAS/schema/nas_5gsm_common.proto#L49-L69) 非零消息类型枚举集合。此处只检查集合，未校验每个名称的含义。
2. 普通头分类后遍历 65,536 个八位组对，比较逐行扫描和 `256 × EPD + messageType` 索引。唯一命中 37 + 20 个，未命中 65,479 个，无差异。未命中只针对本快照。当前两族码值恰好互斥，不能据此省略消息族及其头部布局。
3. 对 Language 五行示例取 2 个 EPD、5 个消息码和 5 种消息体的笛卡尔积。全部 50 组通过独立列检查，仅 5 组属于原表。关联[身份枚举](../../../examples/NAS/schema/nas_5gmm_ies.proto#L1126-L1135)、[成员](../../../examples/NAS/schema/nas_5gmm_ies.proto#L1347-L1443)与[类型化条件](../../../examples/NAS/schema/nas_rules.proto#L3351-L3449)，键 0–7 映射至字段 18、14、12、13、15、13、16、17。全部 256 个首八位组的低位选择一致。56 个码值与成员组合中 8 个匹配。未检验高位和载体合法性。
4. 在 131,072 对上复核[位宽规则](../../../examples/NAS/schema/nas_rules.proto#L38-L142)。恰有 11 对使用 L16。对 0023/0024 的四行提案，交叉 2 个方向、2 个 ID、2 种位宽和 4 个不同目标成员。32 组中恰有 4 组满足目标设计。v8 仍缺少两个 DL 成员。

**待执行见证 · 未运行**

| ID | 输入或变异 | 期望观察 |
| --- | --- | --- |
| REL-01 | `7E 00 56` 与 `7E 00 58` | 位 24 处进入不同入口。首个前缀仍需消息体。 |
| REL-02 | `7E 01 56` 与 `7E 00` | 前者进入保护路径，不按 56 分派。后者键截断。均不可用普通未知回退。 |
| REL-03 | 编码时在 7E/56 下提供 Authentication Reject | 发布前拒绝跨行组合。 |
| REL-04 | Registration Request #7，身份首八位组 F2 | 选中 #12。在同一八位组内核对高位。仅一个消费边。 |
| REL-05 | 共享成员 #13 分别给出键 3、5 或无区分证据 | 保留各自码值。拒绝无法确定的反向选择。选中 #18 区别于未选成员。 |
| REL-06 | 将 SC-06 和 SC-07 绑定到相应载体 | UL 支持指示和 DL 规则的位宽及目标均不同。任一 DL 目标缺失即拒绝完整类型化支持声明。 |
| REL-07 | 置换各行，再为键 7E/56 增加竞争消息体 | 置换不影响结果。即使一个消息体将解析失败，重键仍阻断准入。 |
| REL-08 | 可选载荷先缺失，再提供载荷但缺必需引用。入口移交后注入失败。 | 缺失时仅该关系通过。存在时拒绝缺少必需引用。失败丢弃暂存事实并保留计费。 |

<a id="qos-cases"></a>

### 4.1.12 NAS-R04 · COUNT、列表及尾部 · 提案

对照 [TS 24.501 V19.6.2 表 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1071)、[过滤器约束](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072)及[注 1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076)，检查 [Profile #27 §8](https://github.com/odango-chan/jiesheng-codec/pull/27)、[LD-C](../../design/schema/compilation-design.zh-CN.md#ld-c) 和 [QC-P1–P6](../../verification/formal/formal-verification.zh-CN.md#count-proof)。仅比较 IE 结构。局部失败本身不决定消息处置。

#### 源声明 → IR → 拟议特化

使用 73b5a7c 的 Schema 2.4.0 和 9b825fa 中的 Registry v8。按所属类型和字段关联[操作枚举](../../../examples/NAS/schema/nas_5gsm_common.proto#L136-L142)、[QosRule 字段](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1031-L1176)、[列表选择及尾部](../../../examples/NAS/schema/nas_rules.proto#L1601-L1743)、[计数](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957)、[长度](../../../examples/NAS/schema/nas_rules.proto#L2158-L2179)和 [P01](../../../examples/NAS/schema/nas_rules.proto#L1864-L1890)。QRI 为规则标识。P 为优先级，Q 为含 QFI 的字节。以下偏移从值起点按字节计，区间不含终点。

```text
C6 until IE end → C2(QRI #1, L16BE #2, C3(L octets, Exact))
C3 body → C2(control #3/#4/#5, C4(op), C4(P #8), C4(Q #9/#10), exit)
1,3,4 → #7 C6(n, Full(header, c8, C3(c, C6(components), Exact)))
5     → #6 C6(n, Identifier8)
2,6   → NoList, n=0
1     → Full[0,15],  T={2}       2 → NoList,     T={0}
3     → Full[1,15],  T={0,1,2}   4 → Full[0,15], T={0,1,2}
5     → Ids[1,15],   T={0,1,2}   6 → NoList,     T={0,1,2}
```

示意中编号为字段号。C4 在循环前绑定合法区间。T 是列表结束后的余量。[完整项](../../../examples/NAS/schema/nas_rules.proto#L645-L663)和[标识项](../../../examples/NAS/schema/nas_rules.proto#L24787-L24801)包装都声明 CONTAINER_END。拟议使用点绑定仅将两者外层停止条件换成 n。[组件循环](../../../examples/NAS/schema/nas_rules.proto#L625-L637)仍受自身 c 字节限制。不得给 Non-3GPP Delay Budget 包装推断相同计数。

[修改请求 #10](../../../examples/NAS/schema/nas_5gsm.proto#L199) 绑定 UE 发送，[建立接受 #7](../../../examples/NAS/schema/nas_5gsm.proto#L1022) 和[修改命令 #10](../../../examples/NAS/schema/nas_5gsm.proto#L2323) 绑定网络发送。另查载体限制。包装类型和操作都不能决定发送方。

#### 独立观察

| ID | 输入或变异 | 预算充分时的预期观察 |
| --- | --- | --- |
| QC-01 | `01 00 03 60 01 01` / `01 00 03 A0 01 01` | 偏移 3 控制字节中 COUNT=0，分别违反两个下限。不得访问项及尾部。 |
| QC-02 | `01 00 03 20 01 01` / `01 00 01 80` | 两者均选中空 Full。列表终点为 4，规则终点分别为 6 和 4。 |
| QC-03 | `01 00 01 40` / `01 00 03 C0 01 01` | 都无列表。前者在 4 结束，后者取 PQ 后在 6 结束。删除规则改 L 为 2 并附 P 时失败。 |
| QC-04 | `01 00 03 A1 03 09` | 标识 3 占 [4,5)，P=9 占 [5,6)。无 Q。标识循环在 09 前停止。 |
| QC-05 | `01 00 04 61 20 01 01 02 00 01 40` | 规则占 [0,7) 和 [7,11)。首项内容占 [6,7)。将偏移 5 的 c 改为 02。在读取下一 QRI 前拒绝首个子项。 |
| QC-06 | `01 00 06 21 20 01 01 01 01` | 过滤器在 7 结束。保留 [7,9) 的 PQ。c 改为 02 将占用 P。c 为零也失败。 |
| QC-07 | `01 00 04 C0 01 01 01` / `01 00 01 40 FF` | 规则内多出三个余量字节与下一规则不完整。在不同作用域拒绝。 |
| QC-08 | `20 01 01` → `10 01 01` / `20 02 01 01` | 完整过滤器片段。拒绝仅下行的全匹配和重复全匹配。不同过滤器中的同类型不违反局部唯一性。 |
| QC-09 | 网络发送 QRI 1 → 0 或存在的 QFI 1 → 0 | 两种变异均在输出前分别拒绝。UE 发送单独检查。收到十六进制 Q=41 时上行保留分离指示，下行将位 7 视为备用。 |
| QC-10 | 发送标识数 15 → 16、有 Q 无 P 或非活动空包装 | 分别拒绝溢出、非法形状及错误分支。不得截断 n 或发布部分字节。 |
| QC-11 | 子项计费前或尾部提交前失败 | 保留首个失败路径、位置及已耗预算。恢复游标及试探事实。后一规则不继承前项计数。 |

#### 可复核的有限比较

- 枚举 6 种操作 × 16 个计数。v8 计数来源加全局范围允许 66 对，条文允许 64 对。仅 (3,0) 和 (5,0) 不同。用三个掩码重组全部 256 个控制字节。含两种 DQR 的 128 个字节满足操作和计数检查。
- 逐操作枚举四种 (P,Q) 存在组合。v8 双向约束允许 24 组中的 6 组。IE 表及注 1 允许 14 组。八项差异是操作 3–6 的两者均无或仅 P。按操作关联两个表内谓词，384 个三元组中 158 个通过。不能由此推出流程许可。
- 对 64 对逐一从集合 {0} 开始。每个完整项加 3–257 中一个宽度，每个标识加 1。再加控制宽度 1 及每种允许的 T。逐个 16 位 L 比较集合成员关系和最小最大和构成的区间。4,194,304 次比较全部一致。91,598 次满足算术边界。此处未检查组件语义或外层上界。
- 独立长度与游标计算符合 [P01 向量](placement-vectors.json) 的 6 个正例、3 个负例。六个单规则正例的 44 个真前缀均未达到精确完成，包括每例的空前缀。此处仅检查分帧。未运行生产 Codec 测试或机械化证明，未据此移除 Placement。

<a id="flow-cases"></a>

### 4.1.13 NAS-R05 · QoS Flow Descriptions · 提案

**问题。** 当前源声明和通用模型能否同时表达重复描述内部的值关系和跨描述合计？对照 [TS 24.501 V19.6.2 表 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063)、[注 1–2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[Profile #27 §8.5](https://github.com/odango-chan/jiesheng-codec/pull/27)及 [FM-P1–P8](../../verification/formal/formal-verification.zh-CN.md#match-proof)。

#### 扩展语言前的源证据

使用 73b5a7c 的 Schema 2.4.0 及 9b825fa 中的 Registry v8。关联[描述](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1999-L2109)、[值联合](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2111-L2227)、[七个参数 ID](../../../examples/NAS/schema/nas_5gsm_common.proto#L213-L221)及[布局](../../../examples/NAS/schema/nas_rules.proto#L692-L763)。按出现位置绑定角色及方向。三个直接 79 使用点是[修改请求 #11](../../../examples/NAS/schema/nas_5gsm.proto#L217-L232)、[建立接受 #18](../../../examples/NAS/schema/nas_5gsm.proto#L1175-L1190)和[修改命令 #12](../../../examples/NAS/schema/nas_5gsm.proto#L2365-L2380)。均采用可选 TLV-E。其 SEMANTIC_ONLY 适用性条件不执行参数检查。

| 源 → 当前 IR | 证据与缺口 |
| --- | --- |
| [COUNT](../../../examples/NAS/schema/nas_rules.proto#L1960-L1986) → C6 | 按发送项数或删除时的零计数。全局 0–63 未限定新建和修改的下限及 E。按（操作，E）特化 [LD-C](../../design/schema/compilation-design.zh-CN.md#ld-c)。 |
| 参数 ID → C4 和[类型化值](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2265-L2323) | ID 04/05 选择 #6/#7，数值字段为 #2。ID 07 选择 #9。逐项类型不能关联两项。不透明未知分支不提供 MFBR 或 EBI 事实。 |
| [MO 条件](../../../examples/NAS/schema/nas_rules.proto#L1837-L1860) → C4 | BOTH 和 BICONDITIONAL 绑定 EBI 分支。发送要求为 `hasEBI ⇒ direction ≠ MO`。无条件等价会误要求网络必带 EBI。若仅在已选分支内求值，缺失情形在那里不可达。判断运行时缺陷前须先确定守卫位置。 |
| [现有一致性种类](../../../examples/NAS/nascodec/v1/nas_options.proto#L694-L728) → C2 | 仅靠配对和互斥无法区分键序列相同而速率数值不同的输入，也无法统计选中的孙级项。[COUNT 来源](../../../examples/NAS/nascodec/v1/nas_options.proto#L619-L624)仅为常量或编码项数。二者均未给出筛选后的聚合。 |

**拟议计划。** [约束只声明一次](../../design/schema/encoding-rules.zh-CN.md#match-authoring)。`up`、`down` 和 `identity` 分别对应 #6、#7 和 #9。`magnitude` 对应活动速率分支内的 #2。[LD-M](../../design/schema/compilation-design.zh-CN.md#ld-m) 推导出下列内部 [CountWhere](../../design/schema/semantic-contracts.zh-CN.md#match-count) 表达式。字段号指向原有线布局树。本源声明提案未替换 v8 规则。

```text
C3(IE value) → C2(C6(#1 descriptions until end), check B)
description[i] → C2(QFI #1, op #2, E #3, n #4, C6(#5 parameters, n), check U,D)
parameter[j] → C2(ID #1, L8 #2, C3(L8, C4(ID), Exact))
U = CountWhere(description[i], #5[*], case #6 AND #6.#2 = 0, 1)
D = CountWhere(description[i], #5[*], case #7 AND #7.#2 = 0, 1)
B = CountWhere(IE, #1[*].#5[*], case #9, 16)
request → NOT(U = 1 AND D = 1)
local bound → B ≤ 15
```

两个局部标志使用同一投影。B 在已接受的所属实例上独立计算。已知值畸形不得回退到不支持 ID 的丢弃规则。完整 UE 谓词需要外部状态。不得用不同 QFI 数量、描述数或连续消息计数之和替代。

#### 独立评审观察项

十六进制片段采用从零起算的字节偏移及排他终点。速率比较固定请求适用性。每例隔离所测谓词，不推导完整流程通过。

| ID | 输入或变异 | 应观察到的结果 |
| --- | --- | --- |
| FM-01 | `79 00 0D 01 60 02 04 03 01 00 00 05 03 01 00 00 7B 00 01 80` | 单条描述 [3,16)。零数值始于 9 和 14。发送拒绝。可选 IE 接收时在位 112 报语法错误，撤销该 IE，于位 128 的 7B 前恢复。 |
| FM-02 | FM-01，偏移 15 → 01 | 键、计数、单位和宽度相同。下行速率变为非零。无双零违规。 |
| FM-03 | `79 00 10 01 60 01 04 03 01 00 00 02 60 01 05 03 01 00 00` | 描述 [3,11) 与 [11,19) 分别通过此检查。无跨实例配对。 |
| FM-04 | `79 00 10 01 60 03 04 03 01 00 00 FE 01 FF 05 03 01 00 00` | FE 未支持时丢弃 [8,11)。物理计数 3。见证索引 0 和 2。在偏移 17 诊断，于 19 恢复。 |
| FM-05 | 交换 FM-01 中的 04 与 05，另测将 04 改为 02 | 换序仍违规。保证速率不匹配。接收单位 00 且数值 0001 时仍为正速率。 |
| FM-06 | `01 20 40`、`01 40 00`、`01 60 00` | 仅删除满足头部谓词。非空扩展的 E=0。错误 L8 不产生零值事实。 |
| FM-07 | `07 01 50` | EBI 5。UE 发起的 5GSM 发送失败。网络未携带时通过此方向检查。接收动作需独立依据。 |
| FM-08 | 16 个不同描述路径，除末项外各有一个类型化 EBI。末项再加一个。 | 15 → 16。首次超限路径为描述索引 15。仅检查出现次数，不假定标识分配或唯一性。 |
| FM-09 | 原有 14 项新增一项，对照原有 15 项新增相同一项 | 局部贡献均为 1。外部总数分别为 15 和 16。已有一项替换为一项时总数不变。 |
| FM-10 | 暂存使计数超限的子项，再撤销。另测预算失败。 | 匹配与见证均不泄漏。授权丢弃保留计费。资源失败中止且不发布结果。 |
| FM-11 | 列表仅含 `UpZero` 和 `DownZero` | 每项单独看都避开了一个子类型。整张列表两个都没避开。只有列表层并集会拒绝这对值。 |
| FM-12 | 16 条描述共含 0、15 或 16 个 EBI 出现项 | 局部大小检查依次通过、通过、失败。绑定到描述列表会将三者全部拒绝。 |
| FM-13 | 移除投影绑定，仅保留类型名和注释 | 加载时无法将其准入为可执行约束。 |

#### 有限证据及边界

- FM-11 使用下述七种事件和 0–6 的长度。两项整表排除约束的并集在全部 137,257 个序列上与两个饱和标志一致。把并集移入单项测试会漏掉 44,814 个违规序列。
- FM-12 取 0–18 条描述，遍历所有前缀长度。前缀每条贡献一个 EBI，后续均不贡献。全部 190 对结果与在 16 饱和的判定一致。限制描述总数会误拒 48 对。此处仅抽象检查局部谓词，未运行 ASN.1 或 Protobuf 编译器。FM-13 为待执行反例。
- 对操作 1–3 比较两种 E 和全部 64 个计数。头部谓词允许 384 组中的 63 + 1 + 126 = 190 组。单看 v8 计数来源及范围允许 258 组。68 项差异涉及 E 和下限。该结果不代表实际解码器行为。
- 在七种事件上枚举长度 0–6（上下行 MFBR 各为零或正值、EBI、其他、丢弃）。用 137,257 条序列比较首次见证标志和独立存在性判断。对包括空侧在内的 937,924 种切分，在切分处重置两个标志。合并两条描述搜索会误报 72,030 次。此为含重复事件的抽象投影，不声称都是合法报文。
- 比较 16 条描述上的 65,536 种二值贡献模式。三个子项大小均取 0–16，比较两种合并顺序和直接连接的前 16 条路径，再省去中间子项。全部 4,913 个三元组一致。上述比较及 FM-01–04 偏移计算未执行 Codec，也未完成形式化义务。

<a id="value-cases"></a>

### 4.1.14 NAS-R07 · 结构值保真 · 提案

#### 源清单

在 9b825fa 下扫描固定 NAS Schema 目录的全部 8 份 proto 文件。对标有 `value_source: "derived"` 的字段保留所属类型、编号、名称、基数及直接规则 ID。按 ID、所属类型及字段连接到相应长度或计数规则的目标。每个声明只计一次。排除列表消费点与布局引用。109 个标记字段均为 `uint32`，分属 95 个消息类型，匹配的规则互不重复。

| 来源 | 隐式长度 | 可选长度 | 隐式计数 | 可选计数 | 合计 |
|---|---:|---:|---:|---:|---:|
| [5GMM](../../../examples/NAS/schema/nas_5gmm_ies.proto) | 50 | 5 | 13 | 0 | 68 |
| [5GSM](../../../examples/NAS/schema/nas_5gsm_ies.proto) | 25 | 1 | 10 | 5 | 41 |
| v8 | 75 | 6 | 23 | 5 | 109 |

对共享对象，98 个隐式槽是 `OutputOnly` 候选。11 个显式槽可表示 `Checked`，还须评审各自的条件激活。[LD-V](../../design/schema/compilation-design.zh-CN.md#ld-v) 还需检查 Decode 观察值能否无损导出。声明候选数不能换算为适配器通过率。

**反向连接。** 82 条长度和 28 条计数规则多出一个目标。[Non3gppDevice 字段 2](../../../examples/NAS/schema/nas_5gsm_ies.proto#L3226-L3246) 声明线缆来源，[R-LENGTH-NON-3GPP-DEVICE-ID](../../../examples/NAS/schema/nas_rules.proto#L2310-L2325) 计量字段 3。按[选项定义](../../../examples/NAS/nascodec/v1/nas_options.proto#L929-L933)保留两项事实。提议 Decode 读取低 6 位，Encode 派生字节数，共享槽只读。打包前对照 63 和 64。高 2 位为备用位，不能扩展容量。该绑定准入前须评审归属。未修改源快照。

#### 独立判据

固定 [QoS Rule](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1029-L1124) 删除分支及充足预算。每次改变一个输入，其余字段保持合法。[长度](../../../examples/NAS/schema/nas_rules.proto#L2158-L2179)与[计数](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957)各自从所选操作推出。分别测试生成式访问及反射访问。可校验方案使用独立显式字段或类型化映射。不可从隐式消息反推。

| ID | 探针 | 要求观察 |
|---|---|---|
| VB-01 | Protobuf 字段 2 省略与片段 `10 00` | 隐式取值均为 0。拒绝可校验准入。显式存在性保留两种状态。这些字节只表示 Protobuf 标签和值。 |
| VB-02 | 解码 NAS `01 00 01 40` | QRI 为 1、L=1、操作为 2、DQR 为假、N=0 已出现、列表未选、无尾部、终点位 32。 |
| VB-03 | 共享 v8 字段 2 和 5，各自省略或设为 0、1、2 | 均得到 VB-02 字节。两个槽均不参与主体选择或定界。调用方存储保持不变。 |
| VB-04 | 可校验长度省略、0、1、2 | 成功、`InvalidLength`、成功、`InvalidLength`。在字段 2 比较，期望 1 字节。 |
| VB-05 | 可校验计数省略、0、1、2 | 成功、成功、`InvalidCount`、`InvalidCount`。在字段 5 比较，期望 0 项。 |
| VB-06 | 封闭输入记录提交字段 2 或 5 | 计量前拒绝该键，即使值相符。无输出。 |
| VB-07 | NAS `01 00 00 40` 或 `01 00 01 41` | 分别因 L=0 或 N=1 在规则处判错。不得用对象反推修复接收值。外层接收策略另行应用。 |
| VB-08 | 删除时选中空列表或提交优先级 0 | 拒绝该活动分支或禁带字段。默认值不能掩盖其出现。 |
| VB-09 | 选中 [SOR 列表](../../../examples/NAS/schema/nas_5gmm_ies.proto#L7805-L7828)，[AP=1](../../../examples/NAS/schema/nas_rules.proto#L7254-L7294)，无条目 | 省略断言或断言零都发 `00`。AP=0 且省略时无前缀。AP=0 且显式零时失败。 |
| VB-10 | VB-09 从一条改成两条 | 新长度 10。残留断言 5 失败。清除断言后允许重算。原观察值仍为 5。 |
| VB-11 | 两条规则，仅第二条断言有误 | 报告索引 1 及字段，保留费用，两条均不提交。屏蔽第一个槽不能屏蔽第二个槽。 |
| VB-12 | 显式零经过隐式消息再校验 | Load 拒绝声称无损的适配链。展示 JSON 及重新序列化都无法恢复丢失证据。 |
| VB-13 | SC-06 / SC-08，[AdditionalParameter 字段 2](../../../examples/NAS/schema/nas_5gsm_ies.proto#L728-L744) | 所选布局已证实存在，隐式回读槽可表示必带的上行长度 0。SC-08 保留收到的长度 1 时，新发上行支持指示仍写 0。不得将观察值提升为断言。 |

#### 静态比较及边界

对 VB-03–06 将每个槽的四种历史做笛卡尔积。48 个抽象输入中，共享、可校验及封闭三种投影分别接受 16、4 和 1 个。逐个成功项独立组合 QRI、L16BE 和 `2 << 5`，DQR 与计数均为零。均与 VB-02 相符。

对 16 位长度或 4 位计数的每个活动结果，取同样四种历史，比较类型化键成员判定与“缺失或相等”谓词。262,208 次比较全部一致。只检查相等关系。零长度参与算术比较，不据此判定 NAS 合法性。尚未执行生成绑定、反射运行时、完整消息回放或机器证明。见 [VB-P1–P6](../../verification/formal/formal-verification.zh-CN.md#value-proof)。

<a id="fault-cases"></a>

### 4.1.15 NAS-R08 · AR-X 首错与回退 · 提案

使用 §4.1.8 的 AR-D。固定 Decode [AuthenticationRequest.abba](../../../examples/NAS/schema/nas_5gmm.proto#L147-L158)，其 LV 的 [V 最短为 2 字节](../../../examples/NAS/schema/nas_5gmm_ies.proto#L2755-L2763)。假定工作量、深度、分配及诊断容量充足。检查 L 前无探测越过位 32。输入额度 q 统计首次覆盖的字节，物理终点 E 以位计。q 与 E 分开设置。

| ID | `7E 00 56 0D` 之后的字节 | E / q | 预期观察 | 已计字节 |
|---|---|---|---|---:|
| ER-01 | `01 00` | 48 / 4 | 位 32 报 `ResourceExhausted(input_octets_consumed)`，L 未读 | 4 |
| ER-02 | `01 00` | 48 / 5 | 位 32 报 `InvalidLength`，V 未读 | 5 |
| ER-03 | ∅ | 32 / 4 | L 预扣前在位 32 报 `TruncatedInput` | 4 |
| ER-04 | `03 00 00` | 56 / 5 | 位 56 报 `TruncatedInput`，要求终点 64 | 5 |
| ER-05 | `02 00 00` | 56 / 5 | 首次访问 V 时在位 40 报 `ResourceExhausted` | 5 |
| ER-06 | `02 00 00` | 56 / 7 | AR-D 成功，终点 56 | 7 |

ER-01–05 保留 Decode 阶段及字段 7。回退至调用入口，不提交终点或值。回退前记录位置。无法读取 L 时不得披露其值。对 ER-04，若合成的内部上界更紧为 48，则在位 48 报 `OutOfRegion`。上界等于 E 时在 E 报截断。合成上界仅检验通用包含规则。

#### 跨操作反例

- **ER-07 · Encode。** 在原所有权掩码为 `F0` 的 `A0` 低半字节暂写 3。子项提交后令兄弟失败。恢复 `A0` 和 `F0`，丢弃追加数据。保留既有工作及首个输出字节扣费。不发布字节。
- **ER-08 · Load。** 合法前缀后接矛盾声明。在矛盾可见前先拒绝扫描预扣，再允许。分别要求耗尽及指向源路径的静态诊断。两次均不发布计划或缓存条目。
- **ER-09 · 恢复。** 按 NAS-R01 暂存局部可忽略事件。拒绝必需的跳过预扣。即使已撤销子状态，调用仍以耗尽终止。延迟协议诊断不能取代它。
- **ER-10 · 分配。** 保持 4 字节存活。分配并释放 3，再申请 5。峰值限额 8 时分配失败，累计与峰值均保持 7。限额 9 时累计 12，峰值 9。累计额度保持充足。

#### 可复算的有限比较

在 L 边界将 L 和其后可用字节数 r 分别遍历 0–255。设置 q 为 4 或 5。比较顺序谓词 `q < 5`、`L < 2`、`L > r`、其余可进入与独立的索引步进，均止于 V 预扣前。比较类别、位位置和已计字节。131,072 组全部一致。其中拒绝读取 65,536 组、长度无效 512 组、截断 32,639 组、可进入 V 32,385 组。可进入不说明余下消息合法。

对抽象八维单位增量遍历 256 种超限掩码，核对最低失败索引。拒绝后所有计数器不变。用 `53` 提供替换位，对 65,536 组字节和掩码组合还原选中位。仅为算术检查。ER-07–09 仍须依[证明方案](../../verification/formal/formal-verification.zh-CN.md#failure-proof)执行真实状态及故障注入验证。

<a id="registry-asn1"></a>

### 4.1.16 Registry v8 · ASN.1 表达能力全量审计 · 提案

**问题。** 哪些规则效果可以表达为标准值关系？哪些事实能从现有字段声明恢复？哪些仍须显式合同？三者须分开。给定存在性规则后可以用约束表达，但仅凭字段类型无法决定采用哪条谓词。

**结果。** 833 条定义中，82 条可在本次审查的子集中直接表示完整值关系。另有 28 条可恢复字段顺序。本轮未批准删除任何整条规则。分类采用保守的充分条件，未纳入的形式仍可能在后续分析中找到更完整的标准表达。

**输入与计数。** 在 9b825fa 上解析 [Registry](../../../examples/NAS/schema/nas_rules.proto)、[选项合同](../../../examples/NAS/nascodec/v1/nas_options.proto)及另七份来自 73b5a7c 的固定 Schema 文件。以 `rule_id` 将[逐项审计 CSV](registry-asn1-v8.csv)与[原清单](schema-rules-v8.csv)一一对照。833 条的 ID、种类及就绪状态全部一致，291 条去重依赖边均解析成功。多绑定规则只计一次。注释、自然语言摘要和冲突引用不参与规则求值。

| 规则族 | VALUE | ORDER | SPLIT | WIRE | META | HANDOFF | OPEN | 总计 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| R1 CONDITIONAL | 81 | 0 | 41 | 0 | 258 | 0 | 0 | 380 |
| R2 ELEMENT_LAYOUT | 0 | 28 | 175 | 0 | 0 | 1 | 1 | 205 |
| R3 PLACEMENT | 0 | 0 | 0 | 10 | 0 | 0 | 0 | 10 |
| R4 LENGTH_WIDTH | 0 | 0 | 0 | 3 | 0 | 0 | 0 | 3 |
| R5 ALTERNATE_IEI | 0 | 0 | 0 | 8 | 0 | 0 | 0 | 8 |
| R6 COUNT | 0 | 0 | 28 | 0 | 0 | 0 | 0 | 28 |
| R7 LENGTH_DERIVATION | 0 | 0 | 0 | 82 | 0 | 0 | 0 | 82 |
| R8 CONSISTENCY | 1 | 0 | 0 | 1 | 0 | 0 | 0 | 2 |
| R9 DELEGATED_STRUCTURE | 0 | 0 | 0 | 0 | 0 | 113 | 2 | 115 |
| **总计** | **82** | **28** | **244** | **104** | **258** | **114** | **3** | **833** |

#### 裁决顺序与证据列

先将 SEMANTIC_ONLY 归 META、DELEGATED 归 HANDOFF、INCOMPLETE 归 OPEN。对 458 条 EXECUTABLE 定义执行下列分流。新裁决独立于原有 `handling` 和 `source_status` 列。关联后保留九项既有缺陷判断，八项属于 HANDOFF，一项属于 SPLIT。EXECUTABLE 描述源声明状态，不能单独批准新计划加载。

CSV 记录源行号、裁决、原因、候选 ASN.1 视图、保留职责及结构化证据摘要。同一行的加号分隔原因可以并存。末尾各列依次记录输入赋值数、状态数、通过数、差异数、无选中成员的赋值数、未绑定成员数及主要[证明任务](../../verification/formal/formal-verification.zh-CN.md#registry-proof)。空白计数表示未测或不适用。每行还须满足 RA-P1 和 RA-P6。

#### VALUE · 82 条值关系

依据 [Language 规则](../../design/schema/language-design.zh-CN.md#registry-derivation)和[对象集子集](../../design/schema/language-design.zh-CN.md#object-sets)。R1 须逐绑定全部满足条件。要求 BOTH、显式 optional 或 oneof 目标、目标及操作数均非派生、无方向依赖。值比较仅读取无条件标量槽。存在测试可读取显式存在状态。允许本层引用和唯一无歧义的必选直接子成员引用。保留完整表达式树及每个蕴含方向。

- 81 条 R1 含 158 个绑定。按目标分，39 条用本层成员约束，18 条用必选子成员的嵌套约束，24 条关联键与 oneof 分支。按蕴含方向分，61 条双向等价、14 条仅必要、6 条仅充分。两种拆分描述同一批规则。
- 24 条中有 10 条在每个被测原始键上选中成员。另 13 条有部分键不选成员。此类赋值共 837 组，含保留码和合法无列表情形，不能解释成 837 个缺陷。[N3QAI 规则](../../../examples/NAS/schema/nas_rules.proto#L11963-L12212)约束 16 个成员中的 15 个。[未知成员 #18](../../../examples/NAS/schema/nas_5gsm_ies.proto#L6699-L6707)须另定处置。用成员约束保留该局部关系，不能推断完整分派表。
- 余下 1 条 VALUE 为 [R8 互斥](../../../examples/NAS/schema/nas_rules.proto#L6081-L6103)。单看此规则，三个字段可以全部缺失。强制 CHOICE 会误拒该情形。另行保留选择义务。

**按候选写法复算。** 按 CSV 的 `asn1_view` 列分组。59 条 `WITH_COMPONENTS` 包含 39 条本层约束、18 条嵌套约束、1 条 N3QAI 局部关系及 1 条 R8 互斥。23 条 `COMPONENT_RELATION` 包含 10 条键覆盖完整和 13 条部分命中的候选。对部分命中，仅在选中域使用对象集的同行关系。在域外另以值约束保留允许的缺失状态。直接将整个键域限制为表内键会改变接受集。另有 10 条 `TABLE_INDEX_ONLY`，包括 2 条位宽规则和 8 条别名规则，均归 WIRE。

**有限检查。** 将枚举字面量解析为数值。对比较标量枚举位宽内全部位型，对存在操作数枚举两态。同一引用复用一个坐标。与全部目标存在掩码交叉，或依次取联合未设置及各个成员。比较类型化表达式求值和允许的存在状态集。R1 共 6,057 组输入赋值、21,802 个状态，其中 7,584 个通过，差异为零。R8 对 8 个掩码比较三对互斥与置位数至多为一，4 个通过。合计 21,810 个状态、7,588 个通过。仅检查谓词，未覆盖未知事实、物理可达性和执行。

#### ORDER、SPLIT 与 WIRE · 其余可执行效果

- **ORDER · 28。** 要求普通线上字段按声明顺序排列，编码顺序连续，仅有简单 FIELD 步骤，各字段恰好覆盖一次，最后为 END。共对照 83 个字段位置。SEQUENCE 可恢复顺序，位宽、位位置、边界、步骤身份及诊断仍需依据。
- **SPLIT · R1。** 41 条按优先顺序归类，16 条涉及未闭合或可选路径（PATH），再有 19 条涉及派生数据（DERIVED）、3 条限单一操作（OP）、2 条使用方向（DIR）、1 条目标存在性隐式（IMPLICIT）。LIST 和 GUARD 另标出列表存在或带守卫取值的证据需求。[TMGI 长度](../../../examples/NAS/schema/nas_rules.proto#L491-L516)不能从由它决定存在性的字段循环推导自身。
- **SPLIT · R2/R6。** 递归进入所有嵌套步骤。余下 175 条可执行布局依次归为 34 条条件、22 条分支、69 条重复、27 条带长度及 23 条其他字段布局。28 条计数规则仅对实际计数的投影恢复 SIZE。保留 25 条普通计数来源与 3 条依操作决定的计数。零计数不必生成空列表。
- **WIRE · 104。** 保留 10 条锚点放置、3 条位宽选择、8 条 IEI 别名、82 条长度派生和 1 条相邻配对。表可索引别名或位宽，不能给出发送主码、测量区域、位归属或恢复策略。[配对规则](../../../examples/NAS/schema/nas_rules.proto#L1892-L1916)须区分 v8 的相邻配对与接收过滤后拟议的单向义务。

#### 其他范围与迁移限制

- **META · 258。** 全部含上下文标志。234 条只用标志，24 条还检查报文字段。将完整谓词保留为[流程元数据](semantic-only-condition-audit.zh-CN.md)。抽出局部合取项并单独强制执行可能改变准入结果。
- **HANDOFF · 114。** 保留一个不透明布局及 [113 条委托结构](delegated-structure-inventory.zh-CN.md)。其中 43 条定长、60 条长度定界、10 条使用父区域余量。大小本身无法校验委托值。
- **OPEN · 3。** 对时延预算条目、未知包过滤器组件和 SOR 形状描述沿用[已有影响审计](incomplete-rule-impact-audit.zh-CN.md)。不能从局部结构推断支持或回退。

**评审顺序。** 先在独立对照模型中比较 VALUE 关系与 ORDER 见证。保留原规则 ID，分别核对发送和接收后才能切换权威来源。尤其是 [QoS 优先级](../../../examples/NAS/schema/nas_rules.proto#L1644-L1673)可以被忠实表达，即便其协议解释仍需按 NAS-R04 修正。本审计不证明源变更、运行时执行或协议全量符合性。

<a id="layout-count-audit"></a>
### 4.1.17 ELEMENT_LAYOUT 与 COUNT 的可推导性 · 提案

**问题。** 隐去待测 R2 调度和 R6 规则体，仅凭既有字段声明及独立保留的合同可以重建什么？沿用[833 条全量审计](#registry-asn1)的快照。按规则 ID 将 [205 条布局](element-layout-v8.csv)及 [28 条计数](count-v8.csv)与原清单关联。保留旧裁决。新增列衡量不同性质。

#### 方法与计数

1. 按声明顺序投影每个消息。将 oneof 成员折叠到同一具名位置。每个位置的编码序号须唯一，各位置间严格递增，允许跳号。递归展开全部条件块后对照叶子名称序列。205 条均通过序号检查，202 条名称序列一致。QosRule 和 RemoteUeProtocolAndAddressInformation 分列分支。PacketFilterComponent 将判别码与主体拆开。
2. 每个步骤仅在定义处计一次。636 个叶子包括 447 个 FIELD、79 个 LENGTH_FIELD、80 个 REPEATED_ELEMENT、29 个 ONE_OF_VARIANT 和 1 个 DISCRIMINATOR_OCTET。加上 64 个 CONDITIONAL_BLOCK 与 205 个末尾 END，共 905 个节点。128 个显式子引用均与字段类型一致，其中 80 个通过重复进入，48 个通过字段进入。
3. 按[投影规则](../../design/schema/encoding-rules.zh-CN.md#layout-recovery)重建普通字段、类型唯一的子项、字段绑定的 R7 长度和独立推导的计数。按序比较规范化元组。要求恰有一个末尾 END。另保留源步骤 ID。不得从说明文字或 ID 的拼写推导执行行为。

#### 按优先顺序裁决布局

| 裁决 | 条数 | 仍需提供的证据 |
| --- | ---: | --- |
| DELEGATED / INCOMPLETE | 1 + 1 | UnknownAdditionalParameter 保留不透明委托。Non3gppDelayBudgetEntry 缺少独立条目终点。 |
| REVIEW | 34 | 替换前复核步骤独有信息、消费归属或有歧义的转换。 |
| CONTROL | 38 | 显式保留守卫作用域或选择关系。在这两种效果中，18 条仅含选择，17 条仅含条件块，3 条兼有。 |
| BIND | 62 | 保留 47 条区域终止、7 条需要额外计数输入的布局、7 条尾部长度绑定和 1 条位宽表。 |
| COMPOSE | 33 | 由现有长度、子项及计数绑定恢复本层动作。保留相应合同。 |
| PLAIN | 36 | 恢复本层 FIELD 序列及 END。另查物理范围和委托。 |

**复算 REVIEW。** 通过就绪状态门禁后，按下表首个匹配组计数。CSV 标记可累积。这些分组定位欠缺的证据，不能据此推出需要 34 种语言扩展。

| 标记 | 条数 | 所需裁决 |
| --- | ---: | --- |
| MARKER / NONFINAL | 2 | 认证前瞻归属或非末尾列表的终点。 |
| EXPANSION / SHARE | 5 | 确定判别码、分支动作或共享位归属。 |
| NO_GUARD / RAW_LINK | 4 | 确定存在性见证或原始长度依赖。 |
| WIDTH / ACTION / OCTETS | 5 | 补充长度位宽，或保留不同动作或步骤范围。 |
| NOTE_REVIEW | 1 | 将步骤注释裁决为显式义务。 |
| CHILD_SCOPE | 17 | 子类型有布局定义但 FIELD 步骤没有显式子调用。须按使用位置裁决。 |

随后将剩余选择、条件块或可选目标归入 CONTROL。其余未推导的终止、计数输入、放置、位宽表或尾部绑定归入 BIND。在剩余项中，生成子调用、计数或长度动作的归入 COMPOSE。普通字段归入 PLAIN。

**本层复算。** 69 条候选的 168 个叶子元组全部匹配。33 条组合用到 12 个长度动作、13 个计数循环及 32 个子引用，子引用含循环体。这些计数有重叠。从无显式子项的候选开始，反复纳入全部显式子项均已入集的候选。最小不动点含 60 条定义。其余 9 条依赖集合外的布局。例如[多载荷](../../../examples/NAS/schema/nas_rules.proto#L6212-L6238)引用的[条目](../../../examples/NAS/schema/nas_rules.proto#L6259-L6301)仍依赖带显式尾部长度绑定的可选 IE。闭包只覆盖 R2 边。[SOR](../../../examples/NAS/schema/nas_rules.proto#L8491-L8561)仍依赖不完整的形状委托。

**固定位区。** 36 条普通布局中有 30 条可用零基起点 `8*(octet-1)+8-msb` 和声明位宽复算。66 个字段及 9 个固定位区合计覆盖 1,256 位。每条从局部原点至最高已占用位均无空洞和重叠。30 条中 8 条仍有委托检查，22 条无字段委托。另外 6 条普通布局缺少完整固定位图。此检查不能推出父区域大小、值合法性或可达性。

**与前次核对。** 原 28 条 ORDER 中 26 条进入 PLAIN。ConsecutiveTacList 需要裁决子项展开方式。FeatureAuthorizationIndication 的备用尾部义务写在步骤说明中。其余 43 条本层候选原属 SPLIT，包含委托字段或保留绑定。69 与 28 不得相加。

#### 剩余义务与反例

- **终止。** 80 个循环中，26 个采用 ELEMENT_COUNT、53 个采用 CONTAINER_END、1 个采用 NEXT_MARKER。仅凭最后字段无法证明可耗尽区域。[Extended CAG](../../../examples/NAS/schema/nas_rules.proto#L9088-L9166) 的首个列表后可能还有字段。条件长度缺失的路径需要独立终点见证。[ePCO](../../../examples/NAS/schema/nas_rules.proto#L209-L250) 保留两八位组前瞻及八个标记。命中时将标记留给下一列表。
- **长度。** 79 个长度步骤均匹配 R7 标识。Non3gppDevice 与 RemoteUeContext 中另有两个普通 FIELD 也绑定 R7。仅凭引用无法决定动作。24 个显式长度到值的绑定中，11 个直接指定测量字段，10 个测量后续尾部，3 个读取 [CipheringDataSet](../../../examples/NAS/schema/nas_rules.proto#L3954-L4009) 中的普通线上长度。后者有接收边界并不授权发送时自动派生。
- **守卫。** 64 个条件块覆盖 82 个叶子。80 个直接匹配字段条件 ID，两个选择项通过全部成员匹配。[IPv6](../../../examples/NAS/schema/nas_rules.proto#L24859-L24910) 的连续两块共用规则 ID，目标却不同。不得按 ID 合并。NsagEntry、OnDemandNssaiInformation 和 LpWuspsAssistanceInformation 各有一个既无条件块又无条件 ID 的可选字段。保留显式存在性证据。

#### COUNT 裁决及独立值域扫描

| 裁决 | 条数 | 最小声明 |
| --- | ---: | --- |
| CASE | 3 | [QoS Rules、QoS Flow 和 Mapped EPS](../../../examples/NAS/schema/nas_rules.proto#L1917-L2016) 需要操作表。保留 4 个常量零覆盖项及 1 个切换到标识符列表的分支。 |
| LINK | 5 | 为 [N3QAI 的两个列表](../../../examples/NAS/schema/nas_rules.proto#L11819-L11858)、RTP 载荷类型、Remote UE 上下文和 MBS 安全密钥集补明计数来源。N3QAI 参数计数字段还缺位宽。 |
| RANGE | 1 | [URSP](../../../examples/NAS/schema/nas_rules.proto#L2137-L2156) 需要在被计数投影上声明 SIZE (1..255)。另行裁决接收零值的处置。 |
| INFER | 19 | 依靠唯一本层反向绑定、在先的派生标量与一致值域恢复默认等式。保留绑定。 |

19 条中 13 条对应简单无守卫循环，5 条有成对守卫。其中一个受守卫的计数位于[不完整条目](../../../examples/NAS/schema/nas_rules.proto#L817-L876)。余下的 [RTP MMII 计数](../../../examples/NAS/schema/nas_rules.proto#L2017-L2036) 在字段上绑定，没有父 R2。未进入 26 个计数循环的另一条属于 QosRule。其选中的[过滤器包装](../../../examples/NAS/schema/nas_rules.proto#L644-L664)或[标识符包装](../../../examples/NAS/schema/nas_rules.proto#L24786-L24806)使用区域耗尽。须证明列表在后缀之前结束。

独立枚举 27 个有位宽字段的全部无符号位型。将可表示范围与显式标量上下界相交，再与 R6 全局区间比较成员关系。71,280 组规则和值中，只有 URSP 零值不同。缺位宽项未测。扫描不涵盖操作覆盖项、存在性、预算及协议合法性。

**台账读法。** R2 的 `observed` 为动作摘要。`local_projection` 依次列出字段、动作、R7、规范化长度位宽、长度来源、子类型和计数来源。`span_gap_overlap` 记录位范围、空洞和重叠。绑定列表汇总直接引用。完整分支以源定义为准。R6 的 `reverse` 指列表上声明的计数标量。测试列留空表示未测。标记可以重叠。见 [LC-P1–P5](../../verification/formal/formal-verification.zh-CN.md#layout-count-proof)。

<a id="child-scope-audit"></a>
### 4.1.18 CHILD_SCOPE · 嵌套字段的展开范围 · 提案

**范围。** 沿用 §4.1.16 的 v8 固定快照。按父规则 ID 将 [205 条布局](element-layout-v8.csv)与 §4.1.17 对照。20 条带 CHILD_SCOPE 标记的布局中，CipheringDataSet 已优先归入 RAW_LINK，ExtendedCagInformationListEntry 与 ExtendedLadnEntry 已优先归入 WIDTH。余下 17 个父布局中有 28 个普通 FIELD 引用 24 个子类型，步骤均未指定子布局 ID。按父布局和字段号计一次。共享载体路径不重复计数。

**复算方法。** 分别解析字段类型、成员选项和步骤路径。逐一核对守卫的目标和绑定。28 个调用中，7 个必选，20 个条件块与字段守卫一致，1 个仅由字段守卫控制（MID）。快照中 21 个有守卫的位置均为双向存在关系。只求值匹配的目标。即使规则 ID 相同也须定位到正确实例。

22 处由[嵌套类型](../../../examples/NAS/nascodec/v1/nas_options.proto#L1046-L1057)声明 `layout_rule_id`。3 处 TAI 经 `value_layout_rule_id` 引入 [IE 值部分](../../../examples/NAS/nascodec/v1/nas_options.proto#L1094-L1098)。3 处 PLMN 均无这两种声明。[FIELD](../../../examples/NAS/nascodec/v1/nas_options.proto#L500-L518) 没有获得 ONE_OF_VARIANT 指定的回退权限。允许隐式递归前先检查[来源与范围](../../design/schema/compilation-design.zh-CN.md#ld-child-scope)。

#### 按字段的首要裁决

| 裁决 | 位置数 | 实例与必要限制 |
| --- | ---: | --- |
| INLINE | 11 | 固定宽度 CS-04/07，计数子项 CS-08/09/19/23/24/25，标志控制序列 CS-11/20/21。返回实际游标。保留内部边界和全部支持域限制。 |
| REGION | 13 | 子项前缀 CS-01/12–18，父项前缀 CS-05/26/28，认证的 IE 余量 CS-06，条件前缀或余量 CS-10。 |
| GROUP | 3 | CS-02/03/27 在固定块上保留一份外部 PLMN 值合同。 |
| BLOCK | 1 | CS-22 缺少受支持的终点规则，不能进入形状主体。保留现有排除域。 |

[字段台账](child-scope-v8.csv)列出 `examples/NAS/schema/` 下的源行、`nas_rules.proto` 中的父子规则行段、守卫、范围来源、声明中的下一位置及潜在委托 ID。子布局为空表示没有获授权的子 ID。下一声明可能未激活。这些标签仅用于评审，不能据此准入父项或删除 17 条布局。

**委托单独统计。** 从每个子类型出发，沿消息字段遍历全部分支和列表元素。每个位置对委托 ID 去重。排除起始字段的兄弟项。结果含 9 个不同委托 ID。28 处中 20 处可能到达委托，包括 5 个 INLINE、11 个 REGION、全部 3 个 GROUP 和 1 个 BLOCK。6 处可到达同一条不完整 GAD 规则。结构可达性是保守上界，不能据此认定已经激活。

#### NAS 证据与反例

**PLMN 与 TAI。** [灾难 PLMN 列表](../../../examples/NAS/schema/nas_5gmm_ies.proto#L11426-L11431)绑定了自身的元素规则。不得按类型名套用到两种 TAC 分支或 SnpnIdentity。[PLMN 委托](../../../examples/NAS/schema/nas_rules.proto#L24705-L24721)覆盖六个互斥的四位数字，合计只消费一次 24 位。保留数字位置、填充值和外部值检查。ConsecutiveTacList 仅首个 TAC 再占 24 位。SnpnIdentity 随后的 48 位 NID 是有独立合同的兄弟字段。

**TAI 边界见证。** [五位码](../../../examples/NAS/schema/nas_5gmm_ies.proto#L2545-L2556)未绑定 R6。UE 接收时令 `k=min(code+1,16)`。含一个八位组头部时，`00`、`01`、`10` 的候选长度分别为 `4+3k`、`7`、`1+6k` 个八位组。对照显式成员宽度检查全部 96 个类型与码值组合，结果一致。若后接七个八位组的另一部分列表，内部重复项贪心读取在 `00` 和 `10` 的 64 种组合中均越过当前边界。这是独立于总量合法性的游标反例。`11` 留待显式处置。发送仅对合法计数使用逆关系 `code=k-1`。连续 TAC 须保留给定逻辑计数。

[LADN](../../../examples/NAS/schema/nas_rules.proto#L4188-L4224) 和 [NSAG](../../../examples/NAS/schema/nas_rules.proto#L9746-L9772) 的步骤将 `length_from_field` 用于结构值。[选项注释](../../../examples/NAS/nascodec/v1/nas_options.proto#L564-L568)描述的是字节字段。须明确绑定结构区域。[Partial NSSAI](../../../examples/NAS/schema/nas_rules.proto#L11297-L11322) 还须单独证明 R7 尾部恰好等于唯一子项。保留其独立的 15 个身份上限，待条文复核。三处都需要内部部分列表终点和经评审的计数映射。仅凭 7..112 的长度不足以确定这些义务。

**RTP MID。** [字段守卫](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1932)选择一个八位组的前缀及其主体。枚举 32 个标志掩码及 256 个候选标签长度。缺失时忽略长度坐标。将声明宽度求和，与一个标志八位组、可选的四八位组 SSRC、三个可选单八位组及可选 MID 前缀和主体对照。8,192 组求和一致，其中 88 组超出外层八位长度可表示范围。进入任何 SDES 或 RTCP 后缀前须检查两层边界。

**SOR。** 在列表类型、列表指示及 AP 的全部 8 个更新组合上检查[安全包](../../../examples/NAS/schema/nas_rules.proto#L7119-L7147)、[列表与附加参数](../../../examples/NAS/schema/nas_rules.proto#L7148-L7220)。类型 0 且 AP 为 1 时，两种列表指示均会同时选中[余量委托](../../../examples/NAS/schema/nas_rules.proto#L8873-L8887)及后续字段。阻断这种重叠。类型 1 列表已选中时，AP 为 0 仅可使用已认证的末尾余量。AP 为 1 时绑定八位前缀，保留后续字段。0..16 项的 34 个局部范围均与 `5*n+AP` 个八位组一致。空列表须区分有无前缀。

CS-11/14/17/18/20/22 可到达[形状排除域](incomplete-rule-impact-audit.zh-CN.md)。两条本地化列表路径保持独立。首次未支持的操作前适用 LD-U。零次迭代本身不能授权既有排除路径。未来长度表仍需源定义采纳并测试。

**证据限制。** 快照目标为 TS 24.501 V19.6.2。[ETSI V18.11.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/18.11.01_60/ts_124501v181101p.pdf) §9.11.3.9 及 §9.11.3.51 注 3 为 TAI 映射和 AP 对列表类型的限制提供旧版旁证。目标版本条文仍待直接复核。有限检查只为 [CS-P1–P5](../../verification/formal/formal-verification.zh-CN.md#child-scope-proof) 提供静态证据。

<a id="extent-audit"></a>
### 4.1.19 LENGTH、COUNT 与 BOUNDARY 联合审计 · 提案

**问题。** 能否在使用位置只声明一次分帧关系就生成双向调度？沿用 [§4.1.16](#registry-asn1) 的 v8 快照，将 [R7](length-boundary-v8.csv) 与类型化字段、R2 动作、条件和位宽选择器关联。将每个 [CONTAINER_END 步骤](container-end-v8.csv)与所属结构、子项及[直接载体](boundary-sites-v8.csv)关联。[计数映射](partial-count-map-v8.csv)单列为候选关系。这些文件均不作为运行时输入。

#### 长度来源

82 条规则均唯一绑定到字段。[源词汇](../../../examples/NAS/nascodec/v1/nas_options.proto#L656-L687)以八位组为测量单位。68 条默认测量尾部，其中一条有常量覆盖。另有 14 条测量具名值。前缀自身不计入。下表每条只计一次。

| 类别 | 条数 | 必须保留的绑定 |
| --- | ---: | --- |
| TAIL | 60 | 固定位宽前缀及后续元素尾部。保留实际起点、放置与子项检查。 |
| CASE | 1 | QoS Rule 删除要求长度 1。在已限定区域内读取操作后检查覆盖项。 |
| WIDTH_RULE | 3 | 解析 R4。选定前缀缺失与线上零值有别。 |
| SHARED | 2 | 从长度与原因共用的完整八位组之后开始。 |
| TAIL_GUARD / FIELD_ONLY | 1 + 1 | SOR AP 控制前缀。ECS FQDN 没有本层 R2 调度。 |
| NAMED / NAMED_GUARD | 8 + 4 | 仅测量具名值。消费前缀前先确定活动守卫。 |
| NAMED_FIELD | 2 | 设备标识长度为 6 位，Remote UE ID 长度为 8 位，均保留普通 FIELD 动作。仅后者标为派生。 |

对照 R2，共 79 个 LENGTH_FIELD、2 个 FIELD 和 1 个仅字段绑定。82 个来源中有 81 个派生，1 个来自线上。无 R4 的 79 个位置中，4/6/8/16/24 位分别有 2/1/48/26/2 个。位宽可来自步骤。不得从区间反推。分类只描述源效果，删除仍需独立依据。

#### 循环终点与条目终点

按父规则与步骤 ID 计数。53 个步骤属于 52 个结构。Extended CAG 贡献两个步骤。先按所属结构及有序目标关联，再分别按条目类型和直接父字段关联。引用 R7 只记录可能的范围。确定归属前必须核对选定路径与实际包含关系。

| 首要终止候选 | 循环数 | 范围与条件 |
| --- | ---: | --- |
| LOCAL | 16 | 耗尽前置字段后的已认证本层余量。CE-31 从外层块扣除内部 S-NSSAI 长度及值。 |
| IE | 25 | 直接 TLV、TLV-E 或 LV-E 出现提供值终点。嵌套调用独立绑定。 |
| IMPORT | 2 | CE-20 使用可选类别前的准则长度。CE-24 仅继承所选 UPU 列表分支在固定字段之后的余量。 |
| GUARDED | 3 | CE-25 选择 SOR 前缀或认证尾部。CE-32/33 按 LCI 和 CAILI 划分 Extended CAG。 |
| MAPPED_COUNT | 5 | CE-06/07/18/22/23 需要在外层列表内部使用映射计数。只看外层 IE 终点会越过当前部分列表。 |
| OP_COUNT | 2 | CE-03/52 在后缀前使用选定的 QoS 过滤器计数。时延预算对 CE-03 的调用仍排除。 |

独立分析条目得到 16 个固定步长、27 个含本层 R7 的条目、3 个部分列表头、2 个分支选择、2 个计数记录和 3 个组合记录。本层 R7 可能仅覆盖子字段。例如 CE-12 同时需要 DNN 及其后的 TAI 列表。严格耗尽下固定步长要求精确整除。正进展、必选基数与排除域另行保留。

**关联计数。** 82 条长度规则中，20 条出现在所属结构列、29 条出现在条目列、17 条出现在直接载体列。去重并集为 53 条。其余 29 条没有这些直接关联，仍可能通过更深层子项生效。53 条去重规则与 53 个循环步骤属于不同集合。

126 个循环与字段配对覆盖 125 个不同的直接载体字段。配对中有 37 个 TLV、48 个 TLV-E、2 个 LV-E 和 39 个嵌套调用。CE-04/05/14/37/40 同时有直接及嵌套用法。这里只统计静态边，未展开完整消息路径。各行 `source` 相对 `examples/NAS/schema/` 读取。`local_r7`、`item_r7` 和 `carrier_r7` 对应长度文件中的反向循环列。

#### 部分列表映射与迁移阻断项

[类型化计数表](partial-count-map-v8.csv)枚举三个规则族的全部类型码与计数码。UE 接收包含 112 行普通码、112 行别名、32 行忽略计数和 128 行保留类型。只有普通行提供规范发送键。别名行记录规范化逆映射。忽略计数需要独立发送策略。保留类型沿用显式处置。该分类只覆盖这两列。

- **TAI 与 Service Area。** 类型 00/01/10 应用[已有 TAI 见证](#child-scope-audit)。Service Area 类型 11 忽略计数仍消费三个八位组的主体。保留 allowed-type 检查。普通 TAI 的类型 11 为保留值。
- **Extended rejected NSSAI。** 类型 0/1 的[部分列表头](../../../examples/NAS/schema/nas_rules.proto#L4835-L4875)含四位计数码 `c`。接收时在可选定时器后读取 `min(c+1,8)` 项。发送要求 1..8，再减一。对包含各自共享头的变长条目求和。计数不能推出固定步长。
- **CE-18 反例。** 每个布局枚举全部 16 个长度半字节，求值[三条扩展谓词](../../../examples/NAS/schema/nas_rules.proto#L4976-L5055)，要求头部之后的位置 1 至 L 恰好覆盖。普通 rejected NSSAI 覆盖 1/4，扩展结构覆盖 1/4/8。长度为 5 时仅占用位置 1 和 5。当前 SD 守卫排除了 5。不得紧排字段、虚构填充或静默消费空档。见[布局裁决与迁移条件](#placement-audit)。
- **Extended CAG。** [CE-32/33](../../../examples/NAS/schema/nas_rules.proto#L9088-L9243) 使用 [PR #27](https://github.com/odango-chan/jiesheng-codec/pull/27) 中的分支表。仅凭附加列表守卫不能拒绝非法标志组合。推导两个列表边界前先检查标志组合。

**版本核对。** 见 [LB-P1–P5](../../verification/formal/formal-verification.zh-CN.md#extent-proof)。已核对 TS 24.501 V19.6.2 的 [TAI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=917)、[Service Area](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=969)、[Extended rejected NSSAI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1009) 和 [Extended CAG](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1021)。表中目标尚未应用 UE 逐 IE 累计的 16 个 TAI 或 8 个拒绝项上限。Service Area 类型 11 发送 allowed type 0，接收时将 1 归一为 0。检查有效类型一致。Extended rejected NSSAI 类型 001 检查原因 3，原因 2 排除映射字段。长度 5 要求显式 SD。Extended CAG 区分精确发送长度与条目、附加子项两级可忽略尾部。完整版本对照仍待完成。

<a id="placement-audit"></a>
### 4.1.20 CE-18、Placement 与接收尾部 · 提案

**CE-18 裁决。** 依据 TS 24.501 V19.6.2 §9.11.3.75 图 .4 和表 .1，x 后连续主体依次占 1、3、1、3 个八位组。累计终点只能为 1、4、5、8。长度 5 时 SD 占 x+2 至 x+4，mapped SST 占 x+5。注 2 要求 SD 一旦开始就须完整。mapped SST 的位置与精确覆盖共同要求该起点存在。无 SD 替代值要求两个映射字段同时出现且服务侧无关联 SD，不能为长度 5 补缺失输入。见 [Profile 裁决](https://github.com/odango-chan/jiesheng-codec/pull/27)。

将 [v8 SD 谓词](../../../examples/NAS/schema/nas_rules.proto#L4976-L5002)在该情形下归为 Defective。保留原规则。[四条消息路径](schema-paths-v8.csv)来自 Configuration Update Command、UE 终止的 Deregistration Request、Registration Accept 和 Registration Reject。要求提供经评审的 SD 绑定 {4,5,8} 或显式排除受影响路径。L=5 时主体仅剩四个八位组即失败，即使边界外还有一个字节。内部空洞不得套用尾部例外。

**Placement。** 将[全部十条规则](registry-asn1-v8.csv)与[字段号及掩码](placement-vectors.json)、反向引用和[布局步骤](element-layout-v8.csv)重新关联。九条在锚点或其各分支之后有同序尾段（23 段、26 个字段）。P09 的一段、一个字段需补显式顺序。下表列出给定相应事实后可以生成的位置。尚未批准删除任何规则。

| ID | 可推导位置 | 所需证据或限制 |
|---|---|---|
| P01 | 计数过滤器终点后接 0/1/2 个八位组 | [操作行](#qos-cases)、流程与方向。禁止单独 QFI。 |
| P02 | c0 后按各段长度依次推进 | 检查 c0 前的 16 字节密钥、成对半字节、委托宽度和零 TAI 情形。 |
| P03 | DNN 终点后接 TAI LV | 逐个局部检查 LV，绑定嵌套 TAI 范围。 |
| P04 | S-NSSAI 终点至块尾 | UE 保留上限与物理终点分开。 |
| P05 | LCI 选首个边界，CAILI 选第二个 LV | 排除 01。无 LCI 时跳过前须独立证明最后一个 ID 的终点。 |
| P06 | S-NSSAI 列表后接一个优先级八位组 | 余量为 0 或 1+L，L 在 7..112。核对列表前缀。 |
| P07 | DNN、S-NSSAI、TAI 依次排列 | 采用 n+1，在[审计](#placement-scope)中保留冲突标题。 |
| P08 | 完整 S-NSSAI 终点 | 仅声明的 0/3 余量选择缺席或定时器。 |
| P09 | 所选变体终点 | 补顺序、16 字节宽度及独立上行 SI6LLA 检查。 |
| P10 | 标志终点加 0 或 2 个扩展八位组 | 长度 1 时在标识符后结束。否则 HEIPI 移动游标，PILPI 独立选择列表。 |

**局部余量。** 目标版本第 9 章中定位到以下五处明确要求忽略多余八位组的条款。每行仅授权到所指内容的终点。[接收动作](../../design/schema/encoding-rules.zh-CN.md#tail-action)与终点计算分开。

| nas_rules.proto 长度规则 | TS 图或表 | 跳过前必须完成 |
|---|---|---|
| [CMCI 规则](../../../examples/NAS/schema/nas_rules.proto#L7538-L7551) | 9.11.3.51.8 | 定时器、类型和选定条件值。备用类型另行丢弃整条规则。 |
| [SNPN-SI](../../../examples/NAS/schema/nas_rules.proto#L7716-L7729) | 9.11.3.51.9 | CLSI/CLGI 及每个选中 LV。 |
| [SNPN-SI-LS](../../../examples/NAS/schema/nas_rules.proto#L7960-L7973) | 9.11.3.51.9A | CLSLSI/CLGLSI 及选中 LV。长度和图号指向 LS，句末写 SI，保留复核。 |
| [Extended CAG 条目](../../../examples/NAS/schema/nas_rules.proto#L9167-L9180) | 9.11.3.86.1 | 两个列表按选择完成。不得向列表内部传递忽略权限。 |
| [附加子项](../../../examples/NAS/schema/nas_rules.proto#L9418-L9431) | 9.11.3.86.4 | ID、标志及选定有效期。SVII=1 另行丢弃子项。 |

例如普通列表长 4、附加列表长 8，唯一子项内容长 6，两个有效期标志均清零。子项已知部分占 5 个八位组，余 1 个。条目内容长 21 时，列表后又余 1 个。若在子项层一次跳过两者就会越界。见 [PT-P1–P5](../../verification/formal/formal-verification.zh-CN.md#placement-proof)。

<a id="placement-scope"></a>
### 4.1.21 按操作裁决 Placement 准入 · 提案

[NAS Profile](https://github.com/odango-chan/jiesheng-codec/pull/27) 给出版本裁决。对局部位置和完整所属结构分别应用 [LD-PT](../../design/schema/compilation-design.zh-CN.md#ld-placement)。下表仅记录自动生成资格，尚未确认生产支持或授权删除 v8。

| 源路径 | Encode | Decode | 限制 |
|---|---|---|---|
| [P07](../../../examples/NAS/schema/nas_rules.proto#L10433-L10578) | 生成连续三个 LV | 生成受检顺序读取 | Profile 须绑定 n+1。保留子项及聚合检查。 |
| [P09](../../../examples/NAS/schema/nas_rules.proto#L11701-L11757) | 修正绑定后方可生成 | 同样要求修正，并限定于 TLV 内 | 不认定未修正的 v8 等价。要求已知载体、类型化 16 字节宽度及独立标志约束。 |
| [P05](../../../examples/NAS/schema/nas_rules.proto#L9088-L9369) 标志 00 | 消去尾段，计量发出的 ID | 消去尾段。所属结构准入仍要求 ID 终点唯一。 | 仅凭 E 无法一般性地划分可忽略余量。 |
| P05 标志 10/11 | 从发送大小推导首列表终点 | 使用已验普通列表长度，仅 11 继续读附加 LV | 条目内列表精确匹配。条目和子项余量分别处理。 |
| P05 标志 01 | 拒绝 | 超出支持形态 | 不推断缺失前缀。接收恢复须单独授权。 |

**P07。** 图 9.11.3.96.2 和表 .1 要求 S-NSSAI 和 TAI 分别具有长度和值。复用 m+1 会让两个前缀共址，第二次读取向后回退 1+S 个八位组。即使前缀字节相等也会产生双重归属。D=3、S=1、T=7 时，零基前缀位置为 0、4、6。下一条目从 14 开始。若上界为 13，则最后一个值未读完即失败，不得回退到位置 4。最大外层跨度为 223 个八位组。八个该长度条目加三字节 TLV-E 头共 1,787，与 §9.11.3.96 一致。此算术不证明子项内容合规。

**P09。** 按[两个载体](schema-fields-v8.csv)关联方向与字段号。外层充分条件和内层双向存在关系分开。Request 值首字节为 0x0A 时，类型 2、s=1，后接八个字节且无尾段，旧条件允许缺席。即使 TLV 后还有字节也须拒绝该上行标志。改为 Accept 仍会因值过短失败，该分支的已知大小为 25。缺少上行事实不能推出下行。

**P05。** 标志顺序为 LCI、CAILI。00 时内容中仅前四字节归属固定。表 9.11.3.86.1 注 2 规定无允许 ID 时的发送长度，注 4 允许无前缀普通 ID。二者均未给出接收计数。E=12、剩余字节为 `00 00 00 01 00 00 00 02` 时，即使要求至少一个 ID，[分界关系](../../design/schema/semantic-contracts.zh-CN.md#residual-split)仍允许 (2,0) 和 (1,4)。两者从相同的下一条目继续，导出的值却不同。反例只针对编译器可获得的信息，不认定两种余量解释均为合法发送。见[范围检查](../../verification/formal/formal-verification.zh-CN.md#placement-scope-proof)。

<a id="placement-matrix"></a>
### 4.1.22 全部十项 Placement 逐分支准入 · 提案

[49 行矩阵](placement-admission-v8.csv)将 [v8 十条规则](registry-asn1-v8.csv)与 [24 段、27 个字段](placement-vectors.json)关联。键为（ID，分支），仍须按载体细化。斜线分隔连续段，短横表示缺席，含排除行的不活动目标。零宽不推进。偏移相对所属结构起点，P09 不计 TLV 头。表达式仅记录算术，不是可执行选项。未列键无普通调度，保留显式保留码及接收动作。

- ORDER 使用所选顺序和已验子项终点。BIND 还需要指定的类型化宽度、修正谓词、计数、基数或余量关系。二者均仅为局部调度候选。
- LIMIT 需要限制域或保留动作。REVIEW 缺少处置裁决。EXCLUDE 无普通分支。均不授权无条件迁移。Encode 数量为 ORDER 9、BIND 33、LIMIT 0、REVIEW 0、EXCLUDE 7。Decode 依次为 8、33、2、2、4。

| ID | 行数 | 推导及使用条件 |
|---|---:|---|
| P01 | 14 | [操作和计数](#qos-cases)确定过滤器物理长度 F。在 4+F 处选择 T=0/1/2。仅操作 3–6 各有三种形态。P8 表示八位优先级。八种形态与 v8 不同。 |
| P02 | 8 | 长度 c 的 c0 后，按 E-UTRA、NR、TAI 长度 e、n、t 是否非零分支。双掩码缺席不满足适用性。仅存在不能证明已分配位有效。 |
| P03 | 1 | D 个 DNN 八位组后精确止于 2+D+t。仍要求嵌套 TAI 合同。 |
| P04 | 3 | 块内容长 L、S-NSSAI 值长 S，k=L−1−S。排除零项，保留 1..16，UE 接收超额时跳至本块终点。 |
| P05 | 4 | [LCI/CAILI](#placement-scope)选普通列表长度 A 和可选附加内容 B。即使无限制 ID 分界受阻，00 行仍消去两个目标。 |
| P06 | 3 | 列表内容长 J、NSAG 内容长 L，优先级后 R=L−3−J。缺席、消费一个精确 LV 或拒绝。 |
| P07 | 1 | [图示裁决](#placement-scope)依次给出 DNN、S-NSSAI、TAI 三个值长 D、S、t。 |
| P08 | 3 | 内嵌 LV 后 R=L−1−S 选择缺席、三个定时器八位组或拒绝。 |
| P09 | 7 | [一种上行、六种下行](#placement-scope)。无源布局。替代锚点前绑定载体和独立标志约束。 |
| P10 | 5 | 删除，或 HEIPI/PILPI 的四对组合 H、P。列表出现时长度 B 必须在任何过滤前恰好覆盖一条物理记录。 |

**见证。** P01 的 UE 修改请求、网络命令和建立接受各有前置条件。[§6.3.2.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=652)缩小命令域。特别是 QC-02 的空替换仅为定界见证。保留 [PR #27 的 Profile 裁决](https://github.com/odango-chan/jiesheng-codec/pull/27)。

P02 首个正向向量 e=n=0，保留八段跨度期望，排除其作为发送证据。密钥宽度由 128 位声明及相邻位置差 18−2 双重确认。UTC 委托占五字节。局部终点为 29+c+e+n+t。33 字节短 IE 仍未达到外层最小值。

P06 取 J=2、L=5 时无 TAI。L=13 要求 t=7，声明 8 不得借用下一条目。P08 取 L=5 时可为 S=4 无定时器，也可为 S=1 后接定时器。总长 6、9 若不读取 S 同样有歧义。P10 的 v8 [载荷循环](../../../examples/NAS/schema/nas_rules.proto#L12363-L12422)可以耗尽多条记录。须独立执行 §9.11.4.39 注 2。两条完整记录即使填满区域也不合规。

<a id="six-audit"></a>
### 4.1.23 有序组合执行审计 · 提案

[组合合同](../../design/schema/semantic-contracts.zh-CN.md#six-layout)直接适用于新声明。历史清单中的 C7 标签不出现在新执行计划中。

| 用法 | 组合与观察 | 排除条件或反例 |
|---|---|---|
| P01 | C3 规则、C2 顺序、C6 计数、C4 操作、C4 存在性、C1 位域。保留最后过滤器后的兄弟项。 | 读至规则尾会吞掉 P。禁止重试。 |
| P02、P09 | C1 掩码和宽度、C2 顺序、C4 地址分支与 C4 守卫。唯一推进者。 | 同一物理八位组重复计费，或地址缺席时接受禁止的上行标志。 |
| P03、P07 | C2 串联已验 C3 子项终点。条目只向父事务日志提交。 | 最后 LV 少一字节不得借用下一条目。 |
| P04、P05 | C6 保留物理顺位，C3 限定处置区域。另验逻辑投影。 | P05 标志 00、E=12，终点相同仍可得到不同列表。拒绝无限制准入。 |
| P06、P08 | 完整子项后应用 C3 局部余量与 C4 精确守卫。 | 已选定时器截断不能变为缺席。 |
| P10 | C4 选删除或标志，C4 管可选块，C6 查精确记录数。 | 不得靠丢弃备用格式把两条物理记录变为一条。 |

表中已准入的位置域不要求任意跳转。未裁决分支继续限域或排除。本表论证表达能力，[有限模型](../../verification/formal/formal-verification.zh-CN.md#six-proof)未执行全部 49 组。

<a id="minimal-nas"></a>
### 4.1.24 六类构造的 NAS 对照 · 提案

采用[精简语法](../../design/schema/semantic-contracts.zh-CN.md#minimal-core)及 [MC-P1–P5](../../verification/formal/formal-verification.zh-CN.md#minimal-proof)。以下按方向核对新声明，历史清单不作为编译输入。

| 见证 | 必须保留的观察 | 否决条件 |
|---|---|---|
| Authentication Request #1–4、#7 | C4 选入口，C2 管顺序，C1 消费头部。§4.1.8 中 C3 限制 Abba 在 [40,56)，消息边返回 56，C1 保留 00 00。 | 头部重复计费、丢失 MessageId、强转为数值零或隐式调用外部接口。 |
| 重复局部 IE | C6 下按物理尝试独立建帧。父级后续失败可撤销成功导出。 | 从上次出现补事实、子项吞尾或失败后退还已耗工作。 |
| 封装与别名 | 完整保留有界载荷。C4 选封装，按使用点独立求解允许发送的别名。 | 短前缀变成未知、重放丢零或已知排除入口落入回退。 |
| R9 · 115 条 | 60 条定界、10 条余量、43 条定长，合计 113 条边界已知。按方向分别判定本地标量、原样字节及必需的外部结果。 | 仅据外框推断 113 次 C10 调用。两条未决边界仍不准入。 |

这些总数不能推出准入的外部绑定总数。必需的解释缺失时不能改为原样透传。已选委托子项发生错误后，即使回滚仍保留其归属。

<a id="basis-nas"></a>
### 4.1.25 可选分支、局部终点及检查 · 提案

结合[结构裁决](../../design/schema/semantic-contracts.zh-CN.md#basis)、[分支清单](#placement-matrix)与[证明方案](../../verification/formal/formal-verification.zh-CN.md#basis-proof)。C4 无值行表示已证明的缺席。非法余量在投影前按定界规则失败。

| 案例 | 方向见证 | 可观察区别 |
|---|---|---|
| P01 | 先确定操作与物理计数，再选择优先级和 QFI。仅采用已确认的方向域。 | 已选必需字节缺失即故障。不得改试更短分支或让列表吞掉兄弟项。 |
| P06 | C3 内结束优先级八位组后求 R=L−3−J。R=0 时无 TAI，否则需要恰一个 LV，满足 R=1+t 且 7≤t≤112。 | J=2、L=13 时 t=7 恰好。声明 8 会吞掉兄弟字段。 |
| P08 | 先完成内嵌 S-NSSAI。S 属于 {1,2,4,5,8} 时 R=L−1−S 只能为 0 或 3。发送时测量已选值并核对总长。 | L=5 时 S=4 缺席，S=1 必须带定时器。仅有剩余输入无法判定。 |
| P10 及局部计数 | 选中后 C6 要求一条物理记录。若另有 C2 交叉检查，也须按含丢弃项的物理计数判断。 | 两条完整记录可能恰好填满 C3 但仍违反计数。先发生的定界故障优先。 |

有限算术核验将余量判定与独立写出的总长方程比较。P06 枚举 L=0–122、J=0–8 和边界附近八个 t 取值，共 8,856 组。P08 枚举 L=0–16、S=1–9，共 153 组。形态测试包含非法输入，以前序定界完成为前提，不证明成员资格、列表完整有效性或外部解释。

<a id="closure-nas"></a>
### 4.1.26 谁拥有判定权 · 提案

按绑定应用 [LD-PARAM](../../design/schema/compilation-design.zh-CN.md#ld-param)。以下既有见证区分分类与结果投影，沿用各自原有的覆盖限制。

| 见证 | 必须保留的轨迹 | 禁止的简化 |
|---|---|---|
| REL-02 | 先解析封装再选入口。短明文前缀的证据不完整。 | 将任一输入视为完整明文未命中。 |
| RX-01 和 RX-10 | 两次物理尝试。First(1) 保留 D1，计费并排除 D2。预算仅够一次尝试时在第二个正文前失败。 | 先解两个正文再只留首值，或退还排除项的尝试费。 |
| RX-05 | 按提议的局部语法映射，畸形 #102 占用首次序号。合法第二帧超额。位 40 时缺席。 | 仅按 Keep 计数会提升第二项。混合解释仍待裁决。 |
| FM-01 和 FM-02 | C2 在位 112 记录双零见证。只有声明的可选接收映射可撤销该 IE，在已证终点 128 恢复。修改最后一个量值后违规消失。 | 允许折叠跳过字节，或对 Encode 恢复。 |
| P06 和 P08 | C3 固定局部终点，C4 只判定一次获准的余量分支。 | 改试缺席或借用父级尾部作为正文。 |

有限检查可据样例重算头部长度、八位组位置及物理序号，不能据此确认规范版本解释或扩大恢复权限。

<a id="quant-nas"></a>
### 4.1.27 六个 NAS 片段的双向计量 · 提案

采用[计数规则与固定基线](../../design/generic-codec/grammar-coverage.zh-CN.md#measurement)。操作列 D 表示 Decode，E 表示 Encode。N 为输入数，A 为累计动作数。单个数表示两边相同。箭头表示十一类模型到六类模型的变化。结果只适用于所列局部决定。

| 片段 | 操作 | N | R | E | A | F | K | P | B |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| REL | D | 4 | 2 | 4 | 15 | 2 | 4 | 4 | 4 |
| REL | E | 3 | 2 | 4 | 13 | 1 | 4 | 3 | 4 |
| ABBA | D | 5 | 0 | 7 | 27→25 | 3 | 8→7 | 4 | 8→7 |
| ABBA | E | 4 | 0 | 6 | 24→22 | 1 | 8→7 | 2 | 8→7 |
| P01 | D | 72 | 10 | 13 | 384→466 | 2 | 11→13 | 24 | 61→83 |
| P01 | E | 72 | 10 | 13 | 384→466 | 2 | 11→13 | 24 | 61→83 |
| P06 | D | 8 | 2 | 11 | 62→68 | 3 | 11→12 | 5 | 11→12 |
| P06 | E | 5 | 2 | 7 | 39→45 | 1 | 9→10 | 3 | 9→10 |
| P08 | D | 25 | 2 | 5 | 85→100 | 1 | 7→8 | 3 | 7→8 |
| P08 | E | 25 | 2 | 5 | 125→155 | 1 | 7→8 | 3 | 7→8 |
| RX | D | 4 | 3 | 9 | 41 | 0 | 8 | 3 | 13 |
| RX | E | 3 | 1 | 5 | 10 | 1 | 6 | 3 | 6 |
| **合计** | D+E | 230 | 36 | 89 | 1,209→1,426 | 18 | 94→100 | 81 | 199→245 |

**计量对象。** 有目的地选取入口选择、有界字节及子帧、三种尾部形态和物理出现处置。排除外部 Codec、整报文解析、过程授权及未列出的非法情况。样本语义独立于旧 Registry 绑定。

| 片段 | 输入划分与边界 | 结构调度 |
|---|---|---|
| REL | REL-01 明文 7E 00 加 56/58、短键 7E 00 及双入口集合外的键。发送两个入口身份和一个集合外身份。到入口移交为止。 | C11 改为 C4。一次取证和查询。不据此断定 FF 在全局未知。 |
| ABBA | 仅 Authentication Request #7。接收（L，可用量）为（缺失，0）、(1,1)、(2,1)、(2,2)、(255,255)。发送长度 1、2、255、256。原样保留。 | 保留 C3、帧和字节访问。去掉 C8 进入，C9 改为 C1。不解释安全语义。 |
| P01 | 操作 1–6 × 计数 0、1、15 × 接收余量 0–3 或发送缺席/P/PQ/Q。引入已测过滤器终点，采用 §4.1.12 的结构区间。 | 一个含两条守卫段的 C7 改为 C2 下两个带投影的 C4 槽。计操作行和计数检查，不计过滤器内部。 |
| P06 | J=2。接收 (L,t) 为 (5,–)、(6,–)、(13,7)、(13,8)、(13,6)、(12,6)、(118,112)、(119,113)。发送缺席、6、7、112、113。 | 一个必需优先级八位组后接一个带守卫的 LV。访问 t 前验证形态。不含 TAI 内容。 |
| P08 | S=1、2、4、5、8 × 接收余量 0–4 或发送缺席、0、2、3、4 字节。在内嵌子项后进入。 | 一条带守卫的三字节原样段。定时器内部解释在实验范围外。 |
| RX | 仅 RX-01 在 First(1) 下的尾部。空、D1、D1 D2、D2 D1。发送零、一或两次出现，以 D1 为示例。 | C6 保留物理序号。C11 改为 C4。跳过第二个完整外框。本片段不含正文畸形恢复。 |

**复算规则。** 布局参照计一次 C7 进入、谓词及各活动段的转移。新调度计一次 C2 进入、每个声明槽一次转移及每个可选槽一次 C4 进入，含缺席。谓词、正文和校验工作相同。同一测试不重复计 C5 和 C7 守卫。测量位置以外相同的内部工作在两边同时省略。

**差异归因。** P01 增加 164 次动作，P06 增加 12 次，P08 增加 45 次，ABBA 减少 4 次，REL 和 RX 不变。最长单条轨迹两侧均为 15（RX）。收费动作访问量从 1,192 增到 1,409。230 个输入中，101 个成本增加，4 个减少，125 个相同。输入分布由测试设计决定，不能代表业务频率。R、E、F、P 相同来自两边共享语义判定，不能独立证明降级正确。

**敏感性。** 两侧仅移除模型中的结构进入和转移后，均为 952 次动作、935 次收费访问、64 个计费位置及 142 个拒付前缀。恢复结构调度后，每个输入从零到两侧较大需求逐一测试，包含上限。1,643 组比较中有 225 组仅一侧发生预算拒付。P08 在 S=1 且余量为零时，参照需要四个单位，新方案需要六个。ABBA 在 L=2 且有两个可用八位组时，七个单位仅够新方案使用。这些是该成本模型下固定预算等价性的反例。

<a id="budget-audit"></a>
### 4.1.28 为什么恰有 225 组单侧预算拒绝 · 有限模型重建审计

**证据范围。** [基线快照](https://github.com/odango-chan/jiesheng-codec/commit/94f6b77ebc89d53864cec34ee25e7d33c4ac442a)给出 §4.1.27 的输入划分、总数和两个具体阈值。未附逐输入的原始有序请求。下列汇总等式可以直接推导。[230 行重建台账](budget-delta-nas.csv)给出一套明确的调度假设及其结果。无需假定绝对费用即可复算差异。不能据此还原原始首次拒付指令。

**独立核对。** a 和 b 分别表示十一类与六类调度到达常规终点的标量需求。整数 q 从零遍历至 max(a,b)，包含上限。所有输入的 max(a,b) 之和为 1,643 − 230 = 1,413。因此仅六类拒付 1,413 − 1,192 = **221** 组。仅十一类拒付 1,413 − 1,409 = **4** 组。双方拒付 1,192 + 1,409 − 1,413 = **1,188** 组。双方到达常规终点 **230** 组，含常规错误。净增量为 217，对称差为 225。§4.1.27 多出的 46 个不同拒付前缀属于另一种计数。

**机制。** 固定至首个常规错误的公共判定与访问。s 表示到达的可选槽位数，t 表示其中参照侧的活动转移数，h 表示取消的 C8 进入次数。一次 C7 进入与一次 C2 进入抵消。必选转移抵消。每个到达的可选槽位有一次 C2 转移和一次 C4 进入。守卫判定相同。因此 **b − a = 2s − t − h = s + (s − t) − h**。第一项 s 是新增进入次数。第二项是缺席转移次数。正文存在但畸形时，转移可以发生在校验失败之前。

| 片段 | 操作 | 输入 | s | t | h | 费用改变的输入 | 仅六类拒付 | 仅十一类拒付 |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| REL + RX | D+E | 14 | 0 | 0 | 0 | 0 | 0 | 0 |
| ABBA | D | 5 | 0 | 0 | 2 | 2 | 0 | 2 |
| ABBA | E | 4 | 0 | 0 | 2 | 2 | 0 | 2 |
| P01 | D | 72 | 56 | 30 | 0 | 28 | 82 | 0 |
| P01 | E | 72 | 56 | 30 | 0 | 28 | 82 | 0 |
| P06 | D | 8 | 5 | 4 | 0 | 5 | 6 | 0 |
| P06 | E | 5 | 5 | 4 | 0 | 5 | 6 | 0 |
| P08 | D | 25 | 10 | 5 | 0 | 10 | 15 | 0 |
| P08 | E | 25 | 25 | 20 | 0 | 25 | 30 | 0 |
| 合计 | D+E | 230 | 157 | 93 | 4 | 105 | 221 | 4 |

**逐行复算。** 使用 §4.1.27 的输入顺序。CSV 键为 (slice, op, input)。斜线分隔输入分量。短横表示不可用。局部终点只粗分预算充足时的结果，不判断外层消息。

1. REL 与 RX 的调度费用不变。ABBA 仅在 LV 检查允许进入正文后减少一次子项进入。接收时为长度 2 与 255 且字节充足，发送时为这两种合法长度。
2. P01 使用操作、计数和尾部。先按 §4.1.12 检查计数区间，再验尾部。每个方向有 24 项计数失败，20 项形态失败，均未调度槽位。其余 28 项都到达两个槽位。缺席、P、PQ 分别有 9、8、11 项。差值依次为 4、3、2。因此 9×4 + 8×3 + 11×2 = 82。接收余量 3 和发送仅有 Q 均不进入。计数依赖此顺序。
3. P06 接收使用 L/t，发送使用给定长度或缺席。J=2 时只有 L=5 或 13–118 到达槽位。每个方向一次缺席和四次存在，多计 2 + 4 = 6。接收 13/8 和 13/6 在选择后失败。发送 6 和 113 也在选择后失败。
4. P08 使用 S/余量或 S/给定大小。接收仅余量 0 或 3 到达调度。发送先按存在性选择，再查宽度。每个 S 接收多计 2 + 1，发送多计 2 + 4。已给定大小 0、2、4 均失败。显式零与缺席不同。

**相对预算扫描。** 每行扣除公共需求。从零遍历至 max(t+h,2s)，分别检验两侧阈值。对每个单侧拒付记 u = q − min(a,b)，写入 `relative_q`，用竖线分隔。绝对 q 等于较低的完整需求加 u。平局没有 u。按（差值，输入数）统计为 (−1,4)、(0,125)、(1,33)、(2,34)、(3,16)、(4,18)。Decode 差异 105 组，Encode 差异 120 组。其中 206 组区分耗尽与局部成功，19 组区分耗尽与常规拒绝（P06 占 4 组，P08 发送占 15 组）。终点分类依赖上述执行顺序。

**反事实对照。** 仅去掉额外的可选进入费用，剩余差异 64 + 4 = 68 组。仅去掉缺席转移费用，剩余 157 + 4 = 161 组。两项都去掉仍余四组。再恢复 C8 进入可按构造使标量总量相等。这些对照均不授权跳过工作。P08 取 S=1 且余量为零时，q=4、5 可以区分两侧。ABBA 取 2/2 时，q=7 的差异方向相反。统一增减固定额度无法保持全部阈值。

**顺序对照。** 在两套模型中，仅把 P08 发送侧已存在但宽度非法的拒绝提前到槽位调度之前。前提是大小已经可得。15 个输入的差值各减少一。差异降为 210 组，其中四组涉及常规拒绝。预算充足时两种顺序仍拒绝这些大小。该结果可以区分这两种顺序，但不能证明重建唯一。不得据此在已准入计划中移动检查。

**限制。** 在同时拒付的 1,188 组中，仅知道预算耗尽无法确定首个拒付位置。后续应按固定版本逐输入保存有序请求、绝对需求、常规错误与返回状态。主张替换前须比较[逻辑前缀](../../design/schema/semantic-contracts.zh-CN.md#budget-contract)。本次不推断 Rust 或整报文性能。

<a id="schedule-nas"></a>
### 4.1.29 ProfilePlan 调度比较 · 有限设计实验

**问题。** [A、B、C](../../design/schema/compilation-design.zh-CN.md#ld-schedule) 能否在保持[逻辑前缀](../../design/schema/semantic-contracts.zh-CN.md#schedule-contract)的前提下减少进入处理器的次数？只复用 [67138b7](https://github.com/odango-chan/jiesheng-codec/commit/67138b7353591d27e8076cd2bbab7cfc6b03e8c3) 中 [§4.1.28](#budget-audit) 的输入键和局部分类。本实验重新明确局部事件集合，工作总量不能与 1,409 直接比较。覆盖三个尾部片段，另三个对照片段保留 A。排除过滤器正文、实际委托解码、整报文错误和生产性能。

#### 物理调度比较

局部头部即使拒绝也计一次进入。A 对每个到达的可选处理器和每个选中正文各加一次，含失败正文。B 将 P01 的两个处理器合并为可恢复的成对判定，按已验尾部形态索引。按 P/Q 顺序，缺席、P、PQ 的掩码为 00、10、11。保留两次判定和独立子调用。C 每个方向的片段采用一个固定的局部处理器，内联局部检查和区间操作。内部出口与分支仍然存在。这里将正文区间视为局部原子操作。真实外部调用会分开物理块。每个输入在预算充足时统计一次进入次数，不含测试追加的后续执行。

| 片段 | 输入 | A | B | C | 每种方案工作量 | 预算组合 |
|---|---:|---:|---:|---:|---:|---:|
| P01 | 144 | 316 | 260 | 144 | 780 | 5,184 |
| P06 | 13 | 31 | 31 | 13 | 72 | 7,470 |
| P08 | 50 | 110 | 110 | 50 | 185 | 1,285 |
| REL + ABBA + RX | 23 | 23 | 23 | 23 | 45 | 7,892 |
| 合计 | 230 | 480 | 424 | 230 | 1,082 | 21,831 |

B 节省 56 次进入，全部来自 P01。六个局部绑定均可用时，C 节省 250 次。单次进入源于所选模板的边界。157 次实际到达的可选判定及扣费仍然存在。以 Decode P01 4/0/2 为例，进入次数为 5、4、1。三者均保留 11 个工作单位和两个八位组。字节额度充足而工作限额为 4 时，pT 准入，pE 拒付。若合并预扣两项，则提前在 pT 拒付。

**静态清单。** 排除未改变的对照。按片段、操作和名称区分位置。P01、P06、P08 分别保留 22、16、11 个逻辑位置。每个方向 A 有 5+3+3 个头，B 有 4+3+3 个，C 有 1+1+1 个。双向合计为 22、20、6。B 共享前新增六个掩码行。按[空间模型](../../design/generic-codec/grammar-coverage.zh-CN.md#schedule-size)，B 仅在 2H > 6M + K 时节省空间，C 仅在 16H > K 时节省空间。两者分别使用各自的 K。若 H=8、M=4、K=0，B 增大 8 字节。C 的附加开销须低于 128 字节才有净节省。这些单价只是假设，尚无实际字节布局或内存峰值结论。

#### 复算与失败检查

读取[逐输入台账](profileplan-schedule-nas.csv)。键为 (slice, op, input)。sites 列按序给出预算充足时的参照路径。加号后为八位组费用，等号后为符号结果，感叹号后为局部错误。槽位名后的 T、E、G 分别表示转移、进入与守卫。除访问前失败 key!entry、L!missing 和 end!short 外，每个位置计一个工作单位。每个 rank 位置还计一次实例。D 使用输入八位组维度，E 使用输出八位组维度。其他维度固定不活动。符号区间只保持长度与归属。

- P01 先查操作、计数和尾部，再进入成对判定。C 对零计数使用操作集合 {1,2,4,6}，对正计数使用 {1,3,4,5}。按操作索引尾部位集 4、1、7、7、7、7。尾部索引 0–3 沿用 §4.1.27。A 直接检查区间。B 共享头部，在原位置投影掩码。
- P06 取 J=2，先处理优先级。D 在槽位前检查余量。选中后读 L、检查范围和区间，再访问 V。C 对照总长 5 或 13–118，再对照 t+6。E 在 L 和 V 之前检查选中的 t。P08 接收在选择前验形态。E 先记录存在性，只在选中正文内查宽度。
- REL 使用已导入的键，ABBA 使用有界长度和区间，RX 每次出现使用物理序号和一个八位组。这些不变对照只用于检验比较方法。空接收列表没有事件。

独立生成特化尾部的有序路径，逐项与 A 比较位置、请求、符号结果和局部错误。B 与 A 共享正文规则。随后共用一个预扣模型。W、X、R 分别为每条路径在预算充足时的工作、八位组和实例需求。按整数遍历 [0,W] × [0,X] × [0,R]。按八位组、实例、工作顺序原子检查。拒付位置无效果。准入后出现常规错误仍保留费用。比较终点类别与位置、前缀长度、保留用量、已提交局部终点与发布标志。失败恢复入口游标且不发布。

单独检查返回（6,670 组）。对 96 条局部成功路径另接消耗一个八位组和一步的兄弟项（8,060 组），再分别追加消耗一步的父级故障（7,101 组）。每轮重新计算上界。每种候选与 A 比较 21,831 组，未发现差异。其中三个优化对象占 13,939 组。共用的计费规则无法独立验证自身。事件序列相同只支持已建模的观察。

**反向对照。** 在原返回预算网格上，缺席时跳过 T（238 组结果不同），在 pT 一并预扣 pT 与 pE（116 组），或在槽位前拒绝 P08 发送侧的畸形宽度（75 组）。miss 各列独立统计这些差异。双方都失败但拒付位置改变也计差异。不可将各列之和当作不同输入数。

**扩展路径检查。** 在 30,735 个局部输入上比较充足预算轨迹，不注入预算。P01 每方向覆盖六种操作、计数 0–15 和四种尾部（768）。P06 的 D 取 L=5–119，仅对 L=13–118 遍历 t=0–255，其余各取一个不可用标记（27,145）。E 取缺席或 t=0–255（257）。P08 取五种 S，D 与 E 均遍历 0–255，E 另含缺席（2,565）。三种调度结果一致，局部成功 550 项。输入包括特意设置的畸形形态。本轮不能推出条款级验收、一般等价性或运行时提速。

<a id="storage-nas"></a>
### 4.1.30 NAS 全量快照的物理规模 · 提案

**研究问题。** 生产绑定确定前，共享可能节省多少存储？采用[评审基线](https://github.com/odango-chan/jiesheng-codec/commit/2e5f28aea481f1a0bf483cf2eede4cec301ea934)、[73b5a7c 的 Schema 2.4.0](../../../examples/README.md)、Registry v8 和[物理记录提案](../../design/generic-codec/rust-runtime.zh-CN.md#storage-runtime)。本节给出源静态盘点及有条件的规模模型。最终可执行计划尚未确定。

[类型](profileplan-types.csv) · [字段槽位](profileplan-fields.csv) · [规则](profileplan-rules.csv) · [分表字节数](profileplan-size.csv)

#### 覆盖范围与独立核对

读取全部八份协议文件与配套选项合同。应用消息与选项定义分开统计。解析每个声明类型。对 669 个线缆位置核对字段路径、文件、编号、规范化类型和顺序。仅解码字段 #100 及其两个辅助类型中的八个字段保留存储，不产生线缆节点。1,930 处声明中有 1,921 处进入结构清单，包括 735 条类型化子项边和 1,186 个叶子。子项边直达正文，不另设包装节点。

- 58 条消息可达 461 个定义中的 435 个，含辅助类型。177 个 IE 定义中，164 个直接出现，另有七个仅在其他类型内出现。其余六个 IE 根补入 26 个定义。见 extra 列。这些根只补齐盘点范围，不增加消息码。
- 每条语法边遍历一次，覆盖所有分支。重复声明计一次。最长路径有 11 条边。分别选 58 个根、64 个覆盖根、全部 235 个消息与 IE 根时，类型访问量依次为 1,810、1,839、2,468。下文采用 64 个根。自根遍历与自底向上汇总子树得到相同的 1,839 次类型访问、5,955 个槽位及 6,860 个局部物理头。只取 58 个根会遗漏 96 个共享局部头。
- 核对 833 个 Registry ID、291 条去重依赖边与 2,148 个来源和规则配对。类型和字段的规则引用共 1,023 处，含 14 个复数 rule_ids 项。直接命中 820 条不同规则。不能丢弃间接到达的规则。保留源分类中的 458 条可执行、114 条委托、258 条仅语义和三条不完整规则。这些是源状态。

#### 哪些内容可以共享

427 个消息 IE 位置对应 164 个声明目标类型。其中 96 个有多个调用位置，18 个有多种外框，86 个有多个抽样绑定键。380 个键由目标类型、通信方向、外框、角色、存在性、主 IEI、IEI 位宽、别名、最小值和最大值、条件及别名规则组成。键未包含完整作用域和后续执行。相等不足以证明已绑定计划可共享。

ABBA 在 Authentication Request 中使用 LV，在 Authentication Result 和 Security Mode Command 中使用 TLV。共享经检查的值模板，保留三处绑定。PlmnIdentity 出现 55 次，六个数字仍需分组合同。共享它的七个局部头可避免 378 份重复。单条 Registration Accept 完全展开就访问 326 个类型和 1,060 个字段。不应在各调用点复制整棵子树。

**节点口径。** 每个非空线缆正文预留一个顺序头。三个空类型只留标记。每个标量或枚举使用点预留一个叶子头，含派生与委托占位。每个声明的 oneof 加一个选择头，每个重复声明加一个重复头。消息字段每个 LV、LV-E、TLV、TLV-E 加一个有界外框。每条有标识符的消息加一个 IE 选择头。另加一个 Profile 分派头。共享合计为 456 + 1,186 + 35 + 93 + 335 + 39 + 1 = **2,145**。该数估计物理骨架。守卫、嵌套边界、投影与规则步骤按数据计价。降级后若需要独立调度节点必须另加。该数不代表已验收的 CoreSyntax。

**内联筛选。** 要求为普通单值线缆 bool、uint32 或 uint64，不属于 oneof，且无直接规则、标签或条件存在性。明确正的位坐标八位组、1–8 的起始位和标量可容纳的正位宽。170 个类型中的 415 个字段可进入评估。保留槽位与错误位置。要求全部字段通过，再将字段和固定位区间排序，从零位检查连续覆盖，得到 51 个连续正文，合计 1,912 位。起点 = 8(octet−1)+8−msb。这里只确认坐标覆盖。掩码重叠、独立子出口、未决守卫或失败前缀变化均阻止相应优化。

#### 规模计算

| 模型 | 类型行 | 槽位 | 物理头 | 参数记录 | 字节 | KiB |
|---|---:|---:|---:|---:|---:|---:|
| 逐路径复制 | 1,839 | 5,955 | 6,861 | 34,678 | 852,036 | 832.1 |
| 共享模板 | 461 | 1,930 | 2,145 | 34,678 | 518,108 | 506.0 |
| 类型化参数池与内联候选 | 461 | 1,930 | 1,730 | 30,534 | 478,316 | 467.1 |
| 按直接 IE 绑定拆分 | 677 | 2,577 | 2,272 | 30,534 | 528,404 | 516.0 |

各方案共用原始选项清单与规则表。按[计量方法](../../design/generic-codec/grammar-coverage.zh-CN.md#storage-count)，令 T、F、N、A 分别为类型、字段、物理头和参数数量。可变部分字节数为 **24T + 56F + 16N + 8A**。每个字段占 32 字节，另有两个 12 字节阶段引用。固定部分按以下方式预留。

- 目录 320 字节，非字段选项根 8 × 480 字节。按 4 字节对齐。唯一的宽常量另占一个 8 字节槽位。
- 含包装的 58 个消息身份、365 个主 IEI 和八个别名，每键预留两个 12 字节查表项。每规则 24 字节，每依赖边 4 字节，每个来源与规则配对预留两个 12 字节支持索引。这些是显式容量假设。一个支持索引无法存放全部分支，也不能证明已经支持。

**参数盘点。** 在 2,410 个选项聚合块内，每个嵌套块起点和标量各计一次，排除最外层定界符。43,539 项中按键单列 8,861 个说明项（specification, field_number_policy, iei_mapping_policy, name, clause, table, mandatory_header_presence_policy, spec_clause, spec_table, spec_ref, notes, rules_registry_description, descriptor_identity_policy, summary, context_description）。这里只划分存储。必需诊断与来源仍须可达。其余 34,678 项包括 17,410 个 Registry 项（含 905 个步骤起点）、14,679 个字段项及其他 2,589 项。按此估计操作数容量。这些记录不定义指令格式。

分区后按顺序比较字段标签和值，保留备用 IEI 分组。1,245 组字面量占 9,783 项。但其中 37 组跨越不同声明类型，含两种消息类型枚举。键再加入声明类型、普通单值或可选或重复标签、是否为 oneof 成员。1,379 个类型化块占 10,535 项。反查后原始序列逐一相同。具体组身份、路径和已解析操作数仍归使用点所有。类型筛选比只按字面量复用多占 6,016 字节，相比未合并字段节省 33,152 字节。去掉 415 个独立头另省 6,640 字节。只用参数池时估计为 484,956 字节。

**敏感性。** 最后一行按每个额外抽样键只复制 IE 本层正文。增加 216 个类型行、647 个槽位和 542 个紧凑头，后代仍共享。额外的 50,088 字节超过参数池和内联合计节省的 39,792 字节。两个场景均不构成上下界。另设保留文本的情形。7,717 个不同的带引号选项词项连同引号占 634,198 个 UTF-8 字节。另加两个填充字节、每字符串索引 8 字节、每说明项 8 字节。此附表占 766,824 字节，将紧凑场景提高到 1,245,140 字节。该计量情形不等于完整描述符，也不允许丢弃元数据。

**核对与裁决。** 按 (type, tag, declared_type) 重建 64 个根的引用图，得到 5,955 个不同的根与字段号路径，未共享时有 5,192 个紧凑局部头。两个 #4 消息类型枚举的字段块 4 字面量相同，类型化块 ID 不同。51 个连续类型中仍有五个带规则引用。这些反向对照用于阻止不安全合并。优先采用共享模板与类型化参数池。相对展开方案节省的 373,720 字节中，两者贡献 367,080 字节。内联仍以逻辑位置证明为前提。参数记录仍占 244,272 字节。下一项应实测完整降级后的类型化操作数载荷。

**限制。** 两个操作共用一份骨架。报告常驻内存前须加上分操作拆分、未表示的决策行、保留的描述符、枚举映射、外部绑定、实际来源和分配器开销。Load 峰值与每次调用状态另测。这里不推断 Rust 大小、性能结果或完整支持。启用合并前应用[存储证明义务](../../verification/formal/formal-verification.zh-CN.md#storage-proof)。

<a id="residual-nas"></a>
### 4.1.31 Registry v8 编译后还要存什么 · 提案

**问题与基线。** 以 [472a4db](https://github.com/odango-chan/jiesheng-codec/commit/472a4dbea6be4f1a636f8455585fe9f321e7992a) 的[共享模型](#storage-nas)为基线。读取 73b5a7c 对应的 Schema 2.4.0、[规则](../../../examples/NAS/schema/nas_rules.proto)及[选项](../../../examples/NAS/nascodec/v1/nas_options.proto)。按源区间解析嵌套块和重复键，排除注释。以 ID 对照[原子数](profileplan-rules.csv)和[值关系](registry-asn1-v8.csv)。833 个 ID、种类、状态、逐条参数和说明项计数一致。按父规则和被引用 ID 去重得到 291 条边。

[逐规则字节](registry-payload-v8.csv) · [逐步去向](registry-steps-v8.csv) · [完整位图及坐标](registry-decisions-v8.csv) · [计量口径](../../design/generic-codec/grammar-coverage.zh-CN.md#residual-count) · [证明要求](../../verification/formal/formal-verification.zh-CN.md#residual-proof)

#### 能在 Load 确定什么

按[编译规则](../../design/schema/compilation-design.zh-CN.md#ld-residual)区分源定义、绑定和实际检查。本轮批准删除的完整运行时义务为 **0**。没有断言 458 条可执行源规则都需要解释器。以下每个定义只计一次。

| 源状态或规则族 | 数量 | 编译后去向与保留行为 |
|---|---:|---|
| SEMANTIC_ONLY | 258 | 无依赖边指向它们。基础执行区不放表达式。保留可查询的源版本、绑定及支持状态，不增加 Context。 |
| DELEGATED / INCOMPLETE | 114 / 3 | 分别保留委托和未决状态。含一个委托布局和一个未决布局。必需边界无依据时阻止准入。 |
| 执行条件 | 122 | 81 条有限关系候选。41 条保留原有依赖与求值顺序。 |
| 执行布局 | 203 | 60 条闭包内恢复，9 条仅本层恢复，134 条保留显式调度。 |
| 位宽 / 别名 | 3 / 8 | 一条固定为一个八位组。两条保留 16 + 7 行与默认值。八条别名按消息绑定，发送另查主键。 |
| 长度 | 82 | 81 条无分支，绑定前缀和测量来源，含三处位宽引用。QosRule 另留删除操作的常量分支。 |
| 计数 | 28 | 25 条无分支，含 19 条 INFER、5 条 LINK、1 条 RANGE。另三条保留分支。 |
| 放置 / 一致性 | 10 / 2 | 保留片段、提交次序、相邻配对或互斥检查。 |

因此有 1 + 81 + 25 = **107** 条可用定宽或字段参数描述。只有首项直接给出无条件的宽度结果。其余仍须测量、检查范围及核对出口。参数可表达性不裁决 [COUNT](count-v8.csv) 或 [LENGTH](length-boundary-v8.csv) 的绑定缺口。URSP 计数槽可表示零，出现时的规则下界仍为 1。ePCO 的 0023 在上行用一个八位组，在下行用两个。通信方向不能用 Encode 或 Decode 替代。

#### 905 步的口径

按[布局清单](element-layout-v8.csv)前序展开定义内的条件块。对 69 个 PLAIN 或 COMPOSE 候选，用[字段槽](profileplan-fields.csv)核对顺序和子类型。逐项比较目标、种类、长度规则、有效位宽、长度来源、子类型、计数来源和末尾 END。168 个叶子及 69 个终止项匹配。以无子引用的候选为起点，反复加入全部显式子布局都已入集的候选。闭包只覆盖布局边。

| 恢复条件 | FIELD | LENGTH_FIELD | REPEATED_ELEMENT | END | 其他 | 合计 |
|---|---:|---:|---:|---:|---:|---:|
| 闭包内 60 条 | 130 | 10 | 7 | 60 | 0 | 207 |
| 仅本层 9 条 | 13 | 2 | 6 | 9 | 0 | 30 |
| 其余 136 条 | 304 | 67 | 67 | 136 | 94 | 668 |

**推荐先按 698 个显式步骤估算。** 包含 9 条本层候选的 30 步。子接口逐项通过后可按 668 步估算。其余 94 步是 64 个条件块、29 个选择和一个判别八位组。未决与委托布局的 9 + 2 步也计入清单。全部 905 个逻辑位置可追溯。恢复 END 仍执行终点检查。两个 explicit 列按行求和即可复算。两种估算都没有证明最小步数。

#### 条件表的逐格实验

复算 81 条 VALUE 条件的 158 个绑定。按声明枚举解析十进制与十六进制字面量。按首次引用顺序把键从低位向高位拼接。V 是位宽内原始值，P 是存在位。同一事实只取一次。若引用目标自身的存在性，从目标状态读取。MASK 按绑定顺序从低位枚举。UNION 以 0 表示未设置，随后按声明顺序取各成员。按[蕴含方向](../../design/schema/semantic-contracts.zh-CN.md#residual-contract)合取，独立核对旧台账的每条接受数，再打包并回读每一位。

| 使用特征 | 规则 | 状态 | 接受 | 表达式换位图节省的字节 |
|---|---:|---:|---:|---:|
| 条件块直接引用 | 29 | 2,312 | 354 | 3,060 |
| oneof 关系 | 24 | 9,942 | 1,671 | 7,076 |
| 其余存在掩码 | 28 | 9,548 | 5,559 | 2,452 |
| 合计 | 81 | 21,802 | 7,584 | 12,588 |

6,057 个键赋值，位图回读差异为 0。CSV 的 words_hex 按字序记录十六进制值。T3512 取 0xD5。两个前提同时成立时，目标缺席和存在均可接受。IPHC 取 0x09，只允许同缺或同现。该结果无法提前判断可选块是否应读取。64 个条件块引用 56 条不同规则，其中 29 处落在上表首行，另 35 处引用 27 条 SPLIT 规则。24 条选择关系含 10 条全键命中、13 条部分命中和一条另有未绑定成员的关系。N3QAI 必须保留 #18。即使没有条件块引用，也须排查字段级守卫。

**存储比较。** [候选表示](../../design/generic-codec/rust-runtime.zh-CN.md#residual-runtime)共用 81 个 16 字节头、97 个键坐标和 159 个目标成员描述，后两类每项 8 字节，共 3,344 字节。以下均含该开销，表达式单独计价。18 个 readiness_note 引用共 144 字节，在每种模型另计一次。

- 原表达式 18,800 字节。每键一个 32 位掩码需 27,572 字节。按首次引用顺序合并相邻相同掩码，1,386 个区间需 14,432 字节。以最高频掩码为默认值，同频取较小值，755 个例外需 9,384 字节。
- 枚举 216 个规则内键坐标排列，保持实际读取顺序。逐条选稠密、区间或例外表，同价按此顺序。分别选中 42、7、32 条，共 5,184 字节。四条改变物理键序。两个重试指示规则的区间数从 496 和 490 降到 14 和 18。physical_order 从零编号，首项占低位。
- 统一位图逐规则向上取整到 32 位，共 717 个字，加描述后 6,212 字节。逐条小于原表达式。三种掩码格式择优仅再省 1,028 字节。建议先保留一种位图。完整状态关系无法恢复首错或计费前缀时，继续使用原表达式。

#### 按相同口径替换载荷

原计划 478,316 字节中，参数池 244,272 字节，含 Registry 的 17,410 × 8 = 139,280 字节。固定其余 339,036 字节，含 833 个规则头、291 条依赖、支持索引和非 Registry 参数。下表每行独立对应逐规则 CSV 的同名列。

| 列 | 替换内容 | 规则载荷 B | 主体 B | KiB |
|---|---|---:|---:|---:|
| src | 上轮原子模型 | 139,280 | 478,316 | 467.1 |
| hot | 移出 5,469 项仅语义数据 | 95,528 | 434,564 | 424.4 |
| raw | 其余 575 条各去五个重复项 | 72,528 | 411,564 | 401.9 |
| pack | 绑定简单参数、位宽表、别名，恢复闭包，保留表达式 | 63,800 | 402,836 | 393.4 |
| loc | pack 再恢复九个本层布局 | 62,944 | 401,980 | 392.6 |
| bitmap | pack 替换全部 81 个关系 | 51,212 | 390,248 | 381.1 |
| mixed | pack 采用三种掩码格式择优 | 50,184 | 389,220 | 380.1 |
| local_bitmap | loc 替换全部 81 个关系 | 50,356 | 389,392 | 380.3 |

五项为规则块起点、ID、种类、就绪状态及载荷块起点。用既有头与区间恢复。pack 相对 raw 节省 8,728 字节，依次来自位宽表 736、别名 192、长度 1,656、计数 1,200 和闭包布局 4,944。其余载荷沿用原子价格。只恢复九个本层布局再省 856 字节。

**裁决。** 以 pack 作保留表达式的设计比较点。bitmap 是全部相关使用点通过 RP-P1–P6 时的情景，较 src 减少 18.41%。若所有表达式同时常驻并加建位图，则为 409,048 字节。若另按原子形式常驻仅语义数据，再加 43,752 字节。避免与保留的描述符重复计价。额外调度、解析后路径、诊断、字典、对齐及分配器仍需实测。没有删除 Schema 规则，没有测量 Rust 常驻内存或证明执行等价。

<a id="availability-nas"></a>
### 4.1.32 条件何时可用 · 提案

**问题。** 读取目标之前可以取得哪些事实？沿用 [ce0af51](https://github.com/odango-chan/jiesheng-codec/commit/ce0af510a2cd0e515742feb6c03f92ed1e95f477) 的 [Registry v8](../../../examples/NAS/schema/nas_rules.proto)。按[选项合同](../../../examples/NAS/nascodec/v1/nas_options.proto#L422-L446)区分绑定表达式和存在关系。基础结构层保留关系。只有另有线缆依据的谓词才控制消费。下表记录调度候选，不能据此批准具体操作。

[规则](condition-rules-v8.csv) · [目标绑定](condition-bindings-v8.csv) · [操作数](condition-operands-v8.csv) · [块掩码](condition-blocks-v8.csv) · [调用方与方向](condition-imports-v8.csv) · [证明](../../verification/formal/formal-verification.zh-CN.md#availability-proof)

#### 从规则定位到实际使用点

重读七份结构文件的 1,930 个字段选项。对 122 条 EXECUTABLE 条件按目标类型、字段、编号和规则 ID 反查，231 个绑定均匹配。按块叶子、其他 oneof 成员、带标签消息项、其余显式步骤和其余字段分组。各组分别有 56、27、30、6、3 条规则和 84、93、30、11、13 个绑定。228 个绑定为 BOTH，3 个仅 Encode。关系包括 204 个双向、18 个仅必要、9 个仅充分。

| 首要取值依据 | 规则 | 绑定 | 判定限制 |
|---|---:|---:|---|
| LOCAL | 67 | 166 | 先行本层字段。核对编码序及显式步骤序。 |
| PREFIX | 10 | 11 | Decode 已读长度。另有一条规则横跨本层和子项。 |
| PRESENCE | 1 | 2 | QoS 尾部须先确认实际 precedence 存在状态。 |
| ANCESTOR | 6 | 10 | 使用选中祖先的当前实例。 |
| PREFIX + ANCESTOR | 1 | 已分入对应行 | 时间窗口与 recurrence 各有一个目标，分别计入 PREFIX 和 ANCESTOR。 |
| GUARDED | 2 | 2 | flags 已提交且存在才读子值。 |
| DIRECTION | 2 | 2 | 从入口取得方向，仍受分支和字段条件约束。 |
| CALLER | 1 | 3 | 外层同级 PayloadContainerType，随载体变化。 |
| TAIL | 2 | 5 | 块内依赖需要独立边界依据。 |
| TAG_CHECK / ENCODE_ONLY | 27 + 3 | 27 + 3 | IEI 和外框决定识别。仅发送项不进入接收调度。 |

前七行共 **89 条、193 个绑定**，有候选的先行或导入来源。此数不能当作可提前读取的规则数。26 个目标与其判别输入声明相同八位组，分布于六种类型。检查独立可读掩码和唯一推进者后才可取值。路径数按声明图向上追至根，不代表实际可达次数。

**对上轮的限定。** 81 条有限关系中，22 条属于带标签项。完整位图可作审计判据。不得凭它新增结构拒绝或决定待读的 IE。381.1 KiB 仍为假设全部可替换的对照场景。保留表达式的 393.4 KiB 继续作为设计比较点。

#### 路径和操作

270 个操作数包括 247 次值读取、21 次存在测试和 2 次方向读取。按路径分为本层 222、直接子项 30、父项 12、祖父项 1、载体同级 3 和入口方向 2。以有序路径和字段号绑定，不在调用时按名称扫描。子项中的 21 个经固定子项取得，另 9 个经可选子项取得。其中 5 个有显式前置存在测试，2 个属于 ECS 块内依赖，另 2 个见下文。

- SUCI 的 supi_format 与 suci 分支由相同身份类型保护。SOR 列表长度需要经 update_data 转交祖父 ap。只传当前分支事实。另一个活动帧中存在同类型值不构成依据。
- 三个 PayloadContainer 目标各有四个调用位置。UL 与 DL NAS Transport 的 #5 在 #7 前。Registration Request 的 #34 对 #35、Control Plane Service Request 的 #9 对 #10 都是可选项。声明顺序无法证明有效类型已经发布。只有实际保留并已解析的键可选正文。类型缺失、被忽略或尚未到达时不得默认选用原始载荷。另有 Control Plane Service Request 的 pdu_session_id 与 additional_information 无显式类型存在保护。标记为 NO_EXPLICIT_GUARD，不能用缺席代替零。
- 两次方向读取沿类型图得到五个消息路径。按[表 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)核对 [QFD 规则](../../../examples/NAS/schema/nas_rules.proto#L1836-L1862)。07H 由参数标识选择。UE 上行发送受限。若将双向关系无条件作用于每个参数，下行 01H 也会被要求带 07H。保留原关系并分开审核接收处置。另两条 PduAddress 路径沿用 P09。
- 12 个绑定读取派生长度。Encode 先取得可独立测量的结构，再核对条件。另 11 个绑定的目标自身为派生字段，先判定作用域再派生。共享表达式不共享调度。全部声明键都能定位，不等于动态可用性已闭合。

#### 64 个块如何进入

82 个叶子中两个选择各展开为两个绑定，共 84 个目标。41 个块读取本层先行字段，11 个读取长度前缀，5 个导入祖先，2 个经受保护的子项读取，3 个依赖载体，2 个需要尾部证据。前四组共 59 个。Non3gppDelayBudgetEntry 的两个本层判断虽有输入，布局仍为 INCOMPLETE。

对前 62 个块按首次引用顺序复用相同坐标，枚举 67,842 组原始输入。按绑定顺序从低位组合掩码。masks 中 5x1 表示十进制掩码 5 出现一次。57 个块只有全开或全关。另 5 个块共有 53 组部分选中输入。原始枚举含保留码，未做物理可达性筛选。

| 块 | 掩码集合 | 部分选中数 |
|---|---|---:|
| MBS 地址 | 0、5、10 | 2 |
| MBS 定时器 | 0、1、2 | 2 |
| ECS 空间有效性 | 0、1、2、4 | 45 |
| IPv6 地址或前缀 | 1、2 | 2 |
| IPv4v6 内的 IPv6 地址或前缀 | 0、1、2 | 2 |

两个尾部都不能从绑定本身推导首个读取动作。以下为候选入口合同。

- [IPHC 图与表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082)及[容器说明](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085)。四处 TLV 在三字节固定值后检查本 IE 的剩余字节。零表示没有尾部。至少两个字节时可取一字节类型并把余量交给容器，最大 251 字节。只余一个字节时，条文的容器蕴含类型、源双向关系与显式空容器表示须单独裁决。禁止借用下一 IE。
- [ECS 图](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1102)和[表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105)。先处理备用地址类型的整项忽略和未指定类型的上交。已知地址及空间范围结束后，才可在已证实的尾区读取指示字节。依据 EAMI 与 ESPILI 分别决定后续字段。两位皆零且指示字节存在时，记录源关系与接收策略的差异。该独立 IE 尚无消息调用点。

#### 表达式与顺序验证

41 条 SPLIT 含 73 个绑定和 88 个操作数，分别为 79 个字段值、7 个存在事实和 2 个方向。全部可写成类型化测试和有序边。此判断只覆盖表达式形状。对全部绑定，按所有者、操作范围、相对路径、取值种类、比较、常量和有序树分组，得到 199 组，其中 22 组有多个目标，共 54 个绑定。按规则内部分组则为 215 组。按[复用合同](../../design/generic-codec/rust-runtime.zh-CN.md#availability-runtime)检查后才允许共享计算。

1. 按单绑定输入位宽枚举，存在性和方向各一位，方向 0 为上行、1 为下行。对照源树与类型化后缀表达式。82,506 组中 67,457 组谓词为真，差异 0。SPLIT 占 69,144 组。此处没有乘目标状态，与上一节的完整关系实验分开。
2. 将每个原子替换为 Yes、No、Unknown 三种返回。源树逐项短路，与按后缀树反向构造的控制边对照。edges 从第一个操作数开始按序记录真/假后继，数字为从 1 开始的操作数，Y/N 为出口。Unknown 原位停止。987 组中 381 组返回 Unknown，294 组跳过至少一个读取。逐次在下一读取前拒付并另测完整前缀，共 2,130 次比较，结果、读取次序和停止点差异 0。
3. 这些是有限模型实验。未执行生产 Codec。完整预算、诊断、提交回滚、物理输入和缺失来源策略仍按 [AV-P1–P6](../../verification/formal/formal-verification.zh-CN.md#availability-proof)验证。

<a id="cycles-nas"></a>
### 4.1.33 前向依赖与强连通分量 · 提案

条件能否授权自身的首次读取？沿用[固定输入](https://github.com/odango-chan/jiesheng-codec/tree/a338fabeb38e0b115931f9d6f6705a8b22eb42e5/examples/NAS)与[可用性清单](#availability-nas)。用独立证据核对下一动作。接受域变化单列为 Schema 评审项。本轮未改源文件。

[操作数出现](dependency-reads-v8.csv) · [带根路径](dependency-paths-v8.csv) · [图计量](dependency-graphs-v8.csv) · [有环分量成员](dependency-cycles-v8.csv) · [候选向量](dependency-vectors-v8.csv) · [DC-P1–P6](../../verification/formal/formal-verification.zh-CN.md#cycles-proof)

#### 总体与前向引用

全部 380 条条件按所有者、字段名和规则 ID 匹配 489 个不同目标字段。122 条可执行条件覆盖 231 个绑定。258 条语义条件覆盖 258 个。680 个有序操作数中，267 次读值，39 次测存在，372 次引用 256 个不同的过程键，2 次读取消息方向。过程键不进入公共 Codec。

在同一所有者内比较 encoding_order。直接子项取其所属槽位。240 次本层和 50 次子项引用中，274 次读前项，16 次读后项。其余 390 次包括父项 12、祖父项 1、同级导入 3 和非字段操作数 374。位置靠前仍须证明已发布。

| 后项引用 | 次数 | 处理 |
|---|---:|---|
| IPHC 类型 → 容器 | 1 | 独立确定尾部范围。 |
| ECS 指示 → 方法与列表 | 2 | 先确定指示字节的位置。 |
| 注册与控制面请求的类型 → 载荷 | 2 | 保留发送蕴含关系。按标签定界。 |
| 控制面 CIoT 小数据 → 其他可选项 | 11 | 同属一条 SEMANTIC_ONLY 规则。缺席测试留在过程层。 |

#### 图的复算方法

边为消费者 → 前提。计算 SCC 时按不同有向点对去重。语义保留平行读取。RULE 包括孤立规则。被引用字段有条件时，连向该条件的所有者规则。DECL 使用 target 和 ref，过程键和方向按名共享叶子。其余图只计边端点。各图按分量成员列表的字典序从 1 编号。Tarjan 和 Kosaraju 在全部 15 个图上得到相同划分。

从 58 个消息与 6 个独立入口沿声明子槽位展开。重复路径用一个符号出现代表。共访问 1,839 次类型和 5,955 个字段位置。路径表通过 edge 关联 1,190 次出现，覆盖全部 680 个操作数。PATH 使用 consumer → producer。ALL 为 52 次子项和 12 次同级读取增加 consumer → gate。同级读取另加 body → gate。4 个载体各自的 3 个分支共用最后一条边。不批量加入父项到所有后代的边。

D 保留可执行的 BOTH 绑定。E 另纳入 3 个仅 Encode 绑定。在 E 中，若 reverse 标出读取的派生长度规则，补入 producer → consumer 作为保守测量依赖。12 个绑定涉及 9 条 FOLLOWING_OCTETS_IN_ELEMENT 规则，展开得到 32 条边。该投影覆盖条件读取与这些直接长度依赖。全部布局、委托和错误路径的全局分析另计。

| 图 | 顶点 | 边 | SCC | 有环 SCC | 环内顶点 |
|---|---:|---:|---:|---:|---:|
| RULE | 380 | 38 | 380 | 2 | 2 |
| DECL | 842 | 678 | 841 | 1 | 2 |
| PATH | 1,510 | 1,188 | 1,506 | 4 | 8 |
| ALL | 1,522 | 1,247 | 1,514 | 7 | 15 |
| D | 1,005 | 815 | 997 | 7 | 15 |
| E | 1,010 | 853 | 970 | 29 | 69 |
| D_FIX | 1,019 | 829 | 1,019 | 0 | 0 |
| E_FIX | 1,056 | 867 | 1,056 | 0 | 0 |

RULE 中 IPHC 和 ECS 各有一个自环。DECL 只能发现 IPHC。ECS 读取子项内部两个比特。补入子项槽位才形成回路。逐载体导入有效类型又暴露两个环。这些候选等待环来自把所有关系都当成前置条件的假设。

FIX 将每条可执行前向边 t → p 替换为 t → t 的独立证据。保留 check(t) → t 与 check(t) → p 作为观察，权限沿用原合同。Decode 取核验后的余量或保留的标签。Encode 取输入形状。SIZE 只将反向边 p → t 替换为 p → t 的输入形状。新增叶子是假设，须完成[发布与秩证明](../../design/schema/compilation-design.zh-CN.md#ld-cycles)。仅凭元数据不能执行线缆动作。

逐类撤掉证据，两操作分别恢复 4 个 IPHC、1 个 ECS 和 2 个 TAG 分量。撤掉 SIZE 后 Encode 另恢复 22 个。例如先按给定 TMGI 结构测得 3 或 6 个八位组，再核对 MCC/MNC 存在性与长度。扩展拒绝 S-NSSAI 每次出现有 3 次读取共用前缀。时间窗口还要测量嵌套的重复结束时间。启用调度前须验证独立测量。仅凭这些长度环无需改写字段。

#### 对照 TS 24.501 V19.6.2 裁决四项问题

**IPHC。** [图 9.11.4.24.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082)与[容器注释](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085)给出固定 3 字节和容器 ⇒ 类型。无法据此推出逆命题或所有容器都必须非空。[类型 0](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1084) 对应 profile 0x0000。其 [IR 头](https://www.rfc-editor.org/rfc/rfc5795.html#section-5.4.1)在 CRC 处结束。可选 IP 包属于载荷。这提示不能统一要求正长度。NAS 发送许可仍需独立依据。

将[布局与条件](../../../examples/NAS/schema/nas_rules.proto#L1101-L1209)中的相互前置改为有界可选尾部。完整 TLV 的值长度 L 小于 3 时过短，等于 3 时仅有固定部分，等于 4 时有类型且后续为零字节，5 至 255 时为类型加 L−4 字节，最多 251 字节。示例片段 `66 04 00 00 01 00` 到类型结束。Decode 建议统一投影为仅带类型。不构造空字段，不读下一 IE。Encode 保留声明的类型。未约定规范化前，拒绝另一种显式空字节串写法。在取得具体 profile 依据前，严格发送域暂不开放此形状。启用前须评审该投影与 v8 的差异。

**ECS。** 按[表 9.11.4.34.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105)采用低半字节地址、高半字节空间类型。[图](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1102)相反，保留冲突记录。备用地址类型忽略整项。地址 15 将余量上交。对 0、1、2 先确定 IPv4、IPv6 或带长度的 FQDN 范围。空间类型 0 不消费。1 至 3 校验 2 字节长度及范围。未知空间条件局部忽略，继续前必须独立证实其范围。不得扫描猜测指示字节。

调整[指示关系](../../../examples/NAS/schema/nas_rules.proto#L14147-L14256)和[布局](../../../examples/NAS/schema/nas_rules.proto#L13904-L13978)。已确认的尾区内，无余量则无指示，否则读取一个字节。位 1 选择方法字节，位 2 选择带 3 字节长度的列表。分别检查范围。已选内容截断时在本边界保留截断事实。保留指示 00 且无子项的情况。表中没有要求至少一位置位。v8 反向蕴含会排除此形状。Encode 核对两个标志与显式子项，并保留指示存在性。此 IE 为独立入口。

**PayloadContainer。** [注册请求](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787)与[控制面服务请求](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=832)均为可选 TV 8- 在可选 TLV-E 7B 前。[§8.2.6.17A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=790) 与 §8.2.30.3 要求发送载荷时带类型。保留[注册](../../../examples/NAS/schema/nas_rules.proto#L18959-L18986)与[控制面](../../../examples/NAS/schema/nas_rules.proto#L24152-L24179)的蕴含关系用于发送检查。按 [TS 24.007 V19.5.0 §11.2.4–5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116)，仅凭可选项缺席不能诊断缺少条件 IE。发布前应用 [§7.6.2–3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) 与 [§7.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=778)。非 CR 乱序项和未许可的后续重复项，UE 必须忽略，网络侧建议同样处理。此处显式绑定该网络策略。迟到且被忽略的类型不能补救先前载荷。重复项不能覆盖保留的键。

所有[正文分支](../../../examples/NAS/schema/nas_rules.proto#L6013-L6080)都要导入已保留的类型值。UL 与 DL NAS Transport 的必选 #5 在 #7 前。两个可选位置分别为 #34 在 #35 前、#9 在 #10 前。完整 7B 可独立定界。类型未决时停止，或按另行批准的合同有界延迟。最终无有效键时，仅保留有界诊断，标记类型化解释不受支持。禁止按过程猜值或对缺席执行 NOT_IN。按[表 9.11.3.40.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=960)，取补集前先分出保留值 0、13、14，交给载体策略处置。准入键中 10 选事件，15 选多载荷，其余已定义码选原始字节形状。另查适用性。

为 [PDU 会话标识](../../../examples/NAS/schema/nas_rules.proto#L24208-L24237)与[附加信息](../../../examples/NAS/schema/nas_rules.proto#L24331-L24360)补有效类型存在守卫。§8.2.30.5 对 C 字段给出类型为 8 时的正向义务。逆向排除须另找依据。[§8.2.30.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=833) 允许类型为 7 时携带 O 字段。不得将缺失值当零测试。适用的条件错误交给过程层。

**QoS 流参数。** [标识表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063)决定 CHOICE。标识不受支持时丢弃对应参数。[07H](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) 占一个字节，高半字节为身份，发送时备用位清零。建议将 [BOTH 双向关系](../../../examples/NAS/schema/nas_rules.proto#L1836-L1862)改为 ENCODE NECESSARY_ONLY，另立发送约束，禁止在移动台发起的 5GSM 中携带 07H。[选项合同](../../../examples/NAS/nascodec/v1/nas_options.proto#L422-L446) 不授予元数据独立执行权。接收处置另行判断。强制逐参数执行旧关系会误拒下行 01H 至 06H 全部 6 种标识，包括 5QI。此缺陷没有依赖环。

#### Schema 变更范围

下表按规则起始行定位。按条件 ID 计数，涉及 8 条。保留现有字段编号。布局引用另外跟随条件调整。仅改变调度的路径须单独证明等价。

| 条件起始行 | 提案 | 验收反例 |
|---|---|---|
| 1170、14147、1836 | 修订 3 条关系。分别表达容器蕴含类型、指示独立存在、发送方向限制。 | 仅带类型、空指示、下行 5QI。 |
| 6013、24208、24331 | 为 3 条规则补有效键守卫与缺席出口。另审会话标识逆向约束。 | 未保留的类型进入补集。 |
| 18959、24152 | 保留 2 条充分关系。标明发送义务与接收处置。 | 缺少 O 项触发条件错误。 |

#### 有限检查边界

1,622 行向量覆盖 256 个 IPHC 长度码、1,280 个 ECS 组合（16 × 16 × 5）、72 个载体状态和 14 个标识与方向组合。ECS 假设已知前缀有效，读取标志前已证明范围。载荷按每个载体 16 个码枚举，全部位置测缺失，仅可选位置另测忽略与未决。这些是独立的形状判断。不能据此批准所有组合发送，未运行生产解码器。仍需验证逐前缀截断、忽略与重复标签、错误竞争、逐扣费点拒付、回滚及同前缀不同补全。

<a id="presence-nas"></a>
### 4.1.34 哪些存在性条件足以决定动作？· 提案

[231 个绑定](presence-audit-v8.csv) · [2,519 个有限对照](presence-vectors-v8.csv) · [通用语义](../../design/schema/semantic-contracts.zh-CN.md#presence-contract) · [证明方案](../../verification/formal/formal-verification.zh-CN.md#presence-proof)

**研究问题与范围。** 同一可执行谓词能否同时决定结构、发送义务与接收动作？以规则 ID 和绑定序号为单位。多次复用只计一次。§4.1.33 的 8 条规则只涉及环路审计。本节也覆盖环外条件。

**依据。** 使用 [NAS 2.4.0](../../../examples/README.md)、ca-schemas `73b5a7c`、Registry v8。按台账中的版本链接逐条查阅 [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf)。M/C/O 采用 [TS 24.007 V19.5.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116)。TMGI 采用 [TS 24.008 V19.5.0 §10.5.6.13](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=707)。省略文号时指 TS 24.501。按 [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1) 联读消息表与条件。内部绑定核对图、值表、注释和父布局。结构内部的条件字段选项不赋予消息级 C 身份。表 8.2.7.54.1.1 的四个已分配 Type 6 标签在该嵌套位置均为 O。规则 72 负责选择它们的分支。

**复算。** 将[规则](condition-rules-v8.csv)、[目标](condition-bindings-v8.csv)和有序[操作数](condition-operands-v8.csv)关联到[原始注册表](../../../examples/NAS/schema/nas_rules.proto)。从快照解析枚举。核对所有者、字段、编号、作用域和关系。对照 12 张消息表核验全部 30 个带标签目标的 IEI 和类别。台账序号 1–122 按注册表排序，仅供审计定位，与字段号分开。中英文共用英文机器台账。每行记录谓词、源码、表或图、发送依据、接收范围与主要动作。补充条款限定局部结论。操作数台账的方向 0 表示 UL。

| 位置 | 绑定 | 原始赋值 | 满足发送关系的组合 | 假设接收强制执行时失败的组合 |
|---|---:|---:|---:|---:|
| 内部等价关系 | 201 | 77,192 | 77,192 | 77,192 |
| O、BOTH、充分 | 6 | 286 | 561 | 11 |
| O、BOTH、必要 | 18 | 4,948 | 5,967 | 3,929 |
| O、ENCODE、充分 | 3 | 32 | 48 | 0 |
| C、BOTH、等价 | 3 | 48 | 48 | 48 |
| 合计 | 231 | 82,506 | 83,816 | 81,180 |

宽度为 w 的操作数取 0 至 2^w−1。每个绑定内部取笛卡尔积，跨绑定求和。逐组计算后缀表达式。231 个输入域大小与真值数均与原台账一致。谓词为真的赋值共 67,457 个。再与缺席和存在配对，得到 165,012 个组合。给定 N 个赋值、T 个真值，等价、必要、充分关系分别通过 N、N+T、2N−T 个组合。ENCODE 不作接收检查。这是假设强制执行的对照实验。[选项契约](../../../examples/NAS/nascodec/v1/nas_options.proto)保留关系元数据。没有据此测得实际 Codec 拒绝数。原始积包含保留码、不可达的祖先路径和父项缺席时仍配对的取值。

**接收投影。** 27 个 O 中有 24 个 BOTH。硬性执行将多出 3,940 个缺乏依据的存在性诊断。3 个 C 都是 IEI 为 12H 的 PDU session ID。UL 和 DL NAS TRANSPORT 在 1/8 触发。CONTROL PLANE SERVICE REQUEST 在 8 触发。正向缺失共 5 格。其余 43 格为反向禁止，所引条款未给出独立依据。剔除保留码 0/13/14 后剩 34 格。再把控制面示例限为 2/7/8，三个位置共剩 24 格。两次筛选都不能证明整条消息可达。缺失、被忽略、未决的类型不在数值积内。各自保留独立路径。不能推断一律禁止或一律许可。

**主要处置。** 每个绑定只选一个主要评审动作。末列分解 204 个双向关系。其他要求仍适用。

| 动作 | 全部 | 双向 |
|---|---:|---:|
| KEEP · 限定域内保留 | 130 | 127 |
| COMPOSE · 增加或核实联合约束 | 14 | 14 |
| GUARD · 限定输入或父路径 | 12 | 12 |
| RX_POLICY · 分离局部接收处置 | 33 | 33 |
| OPEN · 原文冲突或不完整 | 5 | 5 |
| REVISE · 修改谓词、取值域或义务 | 13 | 10 |
| TX_SCOPE · 保留发送蕴含 | 9 | 0 |
| TX_REVIEW · 核查许可是否排他 | 12 | 0 |
| SPLIT_C · 单独证明各方向 | 3 | 3 |

24 个 O/BOTH 均需裁决作用域。其中 TX_SCOPE 9 个、TX_REVIEW 12 个、REVISE 3 个。18 个必要条件中，96/99/100/101 有明确排他措辞。12 个 TX_REVIEW 描述许可或用途，单独不足以证明排他性。97/98 需要补充分支。T3512 暂留候选守卫，不能转成必发义务。102/103/109 已限制为发送检查。

#### 独立合法域对照

下表各行独立计算。CSV 列出每个输入和新旧两个成员位。SOR 的位表示是否读取长度。PAYLOAD 表示是否指派已知正文。这些数字不能合计成消息数。

| 实验与序号 | 输入 | 原关系 → 候选 | 原因 |
|---|---:|---:|---|
| EST 94+97 | 1,024 | 743 → 748 | 原因码 × 计时器 × 普通重试指示。补入五个无计时器场景。 |
| MOD 98+99 | 1,024 | 501 → 506 | 原因码 × 计时器 × 拥塞重试指示。恢复有条件的拥塞分支。 |
| LCS 114 | 4 | 2 → 2 | 总量相同，放宽与收紧各一格。 |
| SUPI 18 | 16 | 4 → 8 | IMSI 和 NAI 恰选其一。接收码 4–7 按 IMSI 解释。 |
| TAIL 11+12 | 24 | 6 → 14 | 四种修改操作各恢复零、一尾字节两种形状。 |
| EBI 14 | 14 | 7 → 13 | 按参数检查时，六个普通下行标识不再要求 EBI。 |
| LINK 76 | 8 | 4 → 3 | 排除 UL 置 SI6LLA 却不带地址。 |
| SD 28–30 | 16 | 3 → 4 | 原因码 0 时恢复长度 5 的连续布局。 |
| PAYLOAD 35 | 16 | 16 → 13 | 取补集前排除保留类型。 |
| IPHC 2 | 256 | 252 → 253 | 长度 4 只有类型，列为接收候选。 |
| ECS 92 | 5 | 4 → 5 | 已知地址、边界已证时允许显式零指示。 |
| SOR 46+48 | 8 | 1 → 1 | 父项已要求列表类型和指示。 |
| CAG 65 | 8 | 4 → 3 | 即使两个子字段均缺席，发送时也禁止无 LCI 却置 CAILI。 |
| POS 108/113/121 | 96 | 48 → 91 | 原始类型码上只保留正向的敏感性实验。反向待决。 |

**EST。** [§8.3.3.6](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.3.6) 给出一种许可。[§6.4.1.4.1](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.4.1) 还允许在 50/51/57/58/61 时不带计时器发送普通重试指示。在规则 94 下向原守卫补入该析取项。原因码 50、计时器缺席、指示存在即可暴露遗漏。[§6.4.1.4.3](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.1.4.3) 既有无计时器时忽略的一般措辞，也针对这组原因码指定忽略 RATC。保留原 IE。其余位交给过程层前需裁定一般措辞的适用范围。两种读法均不支持仅凭存在性拒绝。

**MOD。** [§8.3.8.2](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2) 列出非拥塞许可。将它视为排他条件时，[§8.3.8.2A](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2a) 在 67/69 所需的计时器不可达。[§6.4.2.4.1](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.1) 另有一般许可和限制。[§6.4.2.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.2) 明确处理 26/67/69 的计时器。对符合条件的普通过程，26 补一格，67/69 各补两格。26 不新增拥塞指示。接收带计时器的消息时，26 忽略两种指示，67 忽略普通指示，69 忽略普通指示中的 RATC 和 EPLMNC。高优先级及紧急业务限制留在过程层。本项只修复已定位的分支，完整许可域尚未封闭。

**LCS。** [§8.2.11.3](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.11.3) 列出类型 7。[§5.4.5.3.2 情形 k 与注 3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.2) 区分 AMF 终止与 LMF 路由。[§5.4.5.3.3 j](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.5.3.3) 仅在存在时使用路由。保留 3/11/12 的静态正向检查。类型 7 的结构层容纳两种形状。过程层按 AMF 省略、LMF 携带处理。四格对比计入端点的发送义务。仅凭类型 7 无法恢复端点。

**内部裁决。** 18 在 CHOICE 前应用 [SUPI 解释规则](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4)。76 即使正文缺席也需[发送零位约束](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10)。11/12 采用 [§9.11.4.13 注 1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 下的连续尾部。结构候选不足以证明完整发送许可。28 的 SD 取 4/5/8。另查 [§9.11.3.75 注 5–7](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75)。原因码 2 排除映射，带计时器的列表类型 1 要求原因码 3。单个标志测试无法核验这些限制。48 的[父布局](../../../examples/NAS/schema/nas_rules.proto#L7074)已提供两个守卫。65 按 [§9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) 仍有反例。子项缺席无法使被禁止的父头部合法。

**限制与迁移。** 优先修改的 13 个绑定涉及 11 条规则（2、11、12、14、18、28、76、92、97、98、114）。OPEN 包括 9 的 DEI 位号冲突和 81/83 的 CP-PRUK 64 位格式问题。ECS 半字节顺序另有争议。保留原始观测值。旧台账继续描述快照。评审后联动更新类型化规则、布局、Descriptor 和生成证据。保留字段号。迁移后复算路径、SCC、调度、预算和首错。其他 258 条过程规则、委托及不完整结构、权利审查、二进制执行和机器证明不在本次结论内。

<a id="joint-nas"></a>
### 4.1.35 联合可满足性与可达性 · 提案

同一个父契约下，绑定是否既能出现也能缺席？修订是否会关闭其他分支？从固定快照和 §4.1.34 的 11 条候选出发。先检查父项可进入，再检查子项。保留原消息方向。使用位置按静态入口与字段路径区分。重复项选取一个具体元素，所属列表计数必须为正。每行单独求存在性见证。

[710 个位置](joint-paths-v8.csv) · [82 个局部模型](joint-stats-v8.csv) · [523 个见证](joint-witnesses-v8.csv) · [64 个条件块](joint-blocks-v8.csv) · [2,048 组修订开关](joint-switches-v8.csv) · [222 个尾部案例](joint-tails-v8.csv) · [2,268 个容量案例](joint-capacity-v8.csv)

#### 方法与假设

将[上轮台账](presence-audit-v8.csv)的 122 条规则、231 个绑定与[操作数](condition-operands-v8.csv)、[展开路径](dependency-paths-v8.csv)及[字段编号](profileplan-fields.csv)关联。按目标路径去除重复操作数。从 58 个消息和 6 个独立入口展开。上行 322 处，下行 368 处，独立入口 20 处。183 处有可执行条件祖先。另一个维度记录了 68 处独立选择的 CHOICE 祖先。359 处位于重复字段之下，所标各层都要求至少一个有效元素。以上集合有重叠。

按路径上的所有者关联[长度](length-boundary-v8.csv)和[计数](count-v8.csv)。82 条长度声明中的 50 条关联到 321 处。28 条计数声明中的 13 条关联到 127 处。同一所有者可能命中兄弟字段。关联只界定复核范围。路径列给出源码起始行、外层值长度界和父规则。仅语义的载体条件仍为假设。N3QAI 参数计数等未知宽度继续保留。不能用逻辑范围推断线缆位宽。

对每个模型枚举 `dimensions`。确定的等价关系直接构造目标。自由存在位和有争议的目标单独枚举。使用有序后缀谓词及 §4.1.34 的关系方向。无权读取时标记 NA，停止依赖它的选择。请求缺席时不能默认满足排除条件。检查 CHOICE 互斥性。选择器允许空分支时可无值，包括 8、10、52 和 82。14 按标识显式选择 EBI。12 共用一个尾字节。35 与外层消息共用有效类型。48 在列表激活时与父级 AP 值对齐。进入 10.2 下的元素时要求过滤器计数为正。22 下要求非空 TAI 见证。73.2 在同一赋值中检查重复模式是否存在。

路径表中 `0` 表示只能缺席，`1` 表示只能存在，`01` 表示两者皆可，`-` 表示父项未激活。见证为空表示所求状态在该范围没有代表。版本 0 为快照关系，1 为候选投影。同一路径用 `+` 联接见证编号。目标位表示存在性，选择器读取的是所在作用域的值。因此 40 的 AP 存在性与 47 的 AP 值有别。单个见证省略了无关兄弟、未展开的字节和过程状态。

#### 可达性

| 域 | 01 | 0 | 1 | – |
|---|---:|---:|---:|---:|
| B₀ | 229 | 2 | 0 | 0 |
| B₁ | 230 | 1 | 0 | 0 |
| P₀ | 492 | 131 | 35 | 52 |
| P₁ | 495 | 130 | 33 | 52 |

B 在各激活位置上按绑定取并集。P 逐路径计数。52 处父项未激活，其中 24 处为 6 个身份载体内的 SUCI 后代，28 处为 SOR 确认消息内的更新后代。130 处只能缺席、33 处只能存在都受所选场景限制。没有激活位置丢失最后一个见证。仅第 564、626 行新增缺席，第 609 行新增存在。其他变化发生在边际域不变的联合赋值内。

原来只能缺席的两个绑定原因不同。72.5 处理四个已知发送标签之外的未分配标签，保留接收兜底。强制 99 存在时，[§8.3.8.2A](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2a) 要求计时器存在且原因码为 67 或 69。98 对两者都禁止计时器。去掉其中任一蕴含即可打破这一矛盾。修订 98 后，W466 取 67 并携带计时器。依据 [§8.3.8.4](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.4)，100 在此仍排除普通重试指示。没有联合赋值同时激活两种指示。原因码 26 只补入计时器。保留 [§6.4.2.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.4.2) 的过程限定。

#### 修订实验

应用列入评审的 13 个绑定修改。下表 11 个开关按低位到高位排列。局部 `subset_counts` 按同一顺序只保留相关开关。每格统计一个模型内的赋值。共用模型的位置不重复乘入。

| 规则 | 模型 | V0 | V1 | Δ |
|---|---|---:|---:|---:|
| 2 | IPHC | 252 | 253 | +1 |
| 11 + 12 | QoS | 64 | 158 | +94 |
| 14 | UL / DL | 1134 / 189 | 1134 / 1323 | 0 / +1134 |
| 18 | SUPI | 4 | 8 | +4 |
| 28 | SD | 14 | 18 | +4 |
| 76 | UL / DL | 2 / 6 | 1 / 6 | −1 / 0 |
| 92 | ECS | 49 | 61 | +12 |
| 97 | EST | 229 | 239 | +10 |
| 98 | MOD | 116 | 121 | +5 |
| 114 | DL | 2184 | 2288 | +104 |

63,113 个局部网格点的校验和从 15,085 增至 16,452，新增 1,368，移除 1。各投影单位不同，不能换算成报文数或流量比例。将 2,048 组开关分别投影到 82 个局部模型，查表核验剩余赋值数。没有模型变空。这项检查覆盖局部兼容性。仅两个端点另做完整路径见证对照。仍未证明所有模型、载体及过程同时具有公共赋值。

**边界交互。** 2 使用独立值长度。长度 4 时固定部分之后只有类型。92 取三种已解析地址、四种空间码、五种尾形状的乘积，另加一种未指定地址的不透明形状。零指示新增 12 种形状。地址半字节顺序仍待定。18 在接收选择分支前规范化码 4–7，保留原码。28 的列表类型 0 在长度 5 允许原因码 0/1/3，类型 1 允许原因码 3。按存在位计算长度为 1 + 3·SD + mapped-SST + 3·mapped-SD。`R-5GMM-EXTENDED-REJECTED-NSSAI-ENTRY-LENGTH` 的摘要在长度 5 漏掉 SD，应与谓词同步更正。保留类型化的后续字节测量和 [§9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) 的注释约束。

**计数后归还游标。** 依 [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13)，操作 1/4 允许计数 0–15，2/6 要求 0，3/5 要求 1–15。先应用明确的零计数特例，再用一般措辞。64 组中有 47 组修改操作。新建要求两个尾字节，删除禁止两者。修改检查剩余长度 0/1/2。脱离前序的末字节违反注 1。只改 11 得 111 组，漏掉单字节形状。只改 12 也得 111 组，漏掉空尾。1,024 组开关只改了其中一条。若获批准，两项应一起迁移。

令 n 为计数，F 为实测过滤器区字节数，L 为规则长度前缀之后的长度，t 为尾宽。要求 L = 1 + F + t。尾部台账对标识取 F = n，对完整过滤器用 3n 作代表。改变 F 会等量移动游标。`R-PACKET-FILTER-LIST-LAYOUT` 与 `R-PACKET-FILTER-IDENTIFIERS-LAYOUT` 使用 CONTAINER_END。若消费整条规则余区，选中的包装层会与正长度尾部冲突，原模型为 64 组中的 62 组，修订后为 158 组中的 108 组。例如操作 4、n = 0、L = 2，读完操作字节即归还游标，余下一字节为优先级。给选中的包装层传入计数，全程保留外界检查。3 的过滤器边界仍独立待决。

**方向与过程。** 14 依据 [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) 取 3 组激活的操作与 E 位组合，计数为 1–63。删除时 E 清零且计数为零，不进入参数。在 7 个标识中观察一个参数，其余槽位保留为符号。下行恢复的 6 个标识因此新增 6 × 189 组。方向无法选择 CHOICE 分支。75/76 的上行载体固定 9 字节且子类型为 IPv6。类型宽度为 4/8/12，另有头和可能的 16 字节尾部。排除上行 SI6LLA = 1 却无尾部的形状。下行依 [§9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) 独立处理。97 新增五个原因码，各与 SSC 字段的两种状态配对。114 在类型 7 新增的 104 个结构组合来自两种计时器状态乘以 52 组原因与下限组合。发送前仍应用 §4.1.34 的端点检查。不能据此推断每个组合都允许发送。

**容量。** [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) 的双栈场景取标识宽度 d 为 1–63 字节。按选择器顺序，地址宽度 A 和 B 分别为 0/4/0 和 0/16/17。排除保留码 3。标志 f、g 置位时对应计数 i、j 取 1–255，否则用零占位表示缺席。后续字节限制为 2 + d + A + B + f + g + 4(i+j) ≤ 255。37,158,912 个计数与头部组合中，797,461 个容量足够。这里只检查容量。两标志均置位且剩余空间能容纳 k 项时，正计数有序对数为 k(k−1)/2。对各 i 累加可用 j 得到相同结果。d = 8、A = 4、B = 17 时基础长度为 33。计数 28 + 27 需要 253 字节，可以容纳。28 + 28 需要 257 字节。预留内存前检查总和。

#### 推导与限制

* 29 个 CHOICE 组的 97 个绑定中，11 个具有显式数值判别码。7.1–2、8.4–5、72.1–4、74.1–2 的声明来源与选值测试在 1,052 个位宽域赋值上相符。完成合法域与恢复分派后，可只生成一次测试。14 独立保留。按所有者、作用域、关系、后缀式和操作数路由归并快照表达式，得到 199 个代表。22 个重复组有 32 个额外使用点。`expr_rep` 只建议共享逻辑。保留各自的源码位置、扣费和诊断。
* 64 个块中有 48 个单目标块。其余 16 个中，9 个可共用存在位。2、7、8、84、87、91、92 仍需分别决定叶子。单个物理步骤也可能在两个分支间选择。掩码按绑定顺序排列。整块同开同关会丢掉 IPHC 长度 4 的 `10` 和 ECS 零指示的 `100`。保留现有字段号。
* 22 用宽度 4 + 3n、7 或 1 + 6n 组合含 n 个身份的部分列表，身份总量最多 16。计入空列表后有 101 种不同长度。31 检查 3 + 条件字节数 + PSAC ≤ 255。70/71 计入头和各激活字段的长度字节。78–80 删除时长度为 1。否则取 2 + 2H + P(4+n)，H 为扩展标志，P 为列表标志。列表取一条代表项。原始范围的零计数保留为边界探针。81–83 要求先选中身份正文。格式 1 的 CP-PRUK 仍无分支，补入 HPLMN 也无法生成正文。
* 模型维度明确列出场景范围。16/17 依 [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4)、[§5.4.2.3](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.2.3) 和 [§5.5.2.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.2.2.1) 区分载体角色及长度。25/74 按 [§5.5.1.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.3.4) 取请求概率和分配子组。空值撤销绕过选择器。35 测试注册时载荷类型 5、控制面类型 2/7/8、上行除 10 外的已分配类型及下行全部已分配类型。这些选择限定实验范围。其他可能的过程分支保持开放。9 按图解释，13 按列明的模式取样。未测变体不得裁剪。局部忽略、保留码、委托正文和未决诊断各自保留。

**复核。** 按各后缀结构直接写出布尔判断，单独重写修订判据，对保留赋值重新求值。109,953 次目标判断一致。从赋值集合重算两个方向的差集。对 2,303 个带见证的路径状态核对版本、局部模型和所求目标位。复核沿用了相同的域，不能发现双方共同遗漏的输入。

[证明方案](../../verification/formal/formal-verification.zh-CN.md#joint-proof)要求独立核验见证能否扩展及排除是否成立。迁移后复核实际布局、有效类型、错误顺序及预算。本节未执行生产实现或完成证明。

<a id="extent-nas"></a>
### 4.1.36 哪些长度能容纳，子项在哪里结束？· 提案

本节检查两个独立问题。一个值能否装入父区？解码器凭已获授权的观测，能否确定子项终点？同一长度可能有多种结构分解。后续选择器可能区分这些分解。保留原快照、字段号和 §4.1.35 候选。分别处理发送校验、类型化形状与接收恢复。

**覆盖。** 按规则 ID 和源码行将 Registry v8 与 905 个布局步骤关联。下列 432 条记录在结构上有重叠。路径列统计动态筛选前的结构使用次数。从 58 个消息和 6 个独立入口展开，全部 1,839 个类型使用位置与原类型清单一致。

| 台账 | 记录 | 路径使用次数 |
|---|---:|---:|
| [E · ELEMENT_LAYOUT](extent-spectra-v8.csv) | 205 | 888 |
| [L · LENGTH_DERIVATION](extent-binds-v8.csv) | 82 | 254 |
| [C · COUNT](extent-counts-v8.csv) | 28 | 83 |
| [CE · CONTAINER_END](extent-loops-v8.csv) | 53 | 226 |
| [B · CONDITIONAL_BLOCK](extent-blocks-v8.csv) | 64 | 155 |

[路径表](extent-paths-v8.csv)区分直接 LV 或 TLV 位置 118 个，嵌套及其他位置 768 个，独立布局入口 2 个。462 条路径经过 CHOICE，705 条经过重复字段。此处仅用直接值界与完整本层布局求交。祖先列记录仍需联接的约束。单有结构路径无法证明激活。[126 个载体配对](extent-sites-v8.csv)记录直接边。按根入口展开会得到不同的次数。

#### 复算方法与限制

两份表达式台账采用以字节为单位的有限投影，上界含 256。数字编号仅在本次审计中使用。E 计量完整本层布局。L 计量所选值或后缀，排除自身前缀。共享字节按完整存储单元只计一次。后缀表达式仅用于审计。

* 数字是单元素集。`a..b` 包含两端。E 和 L 引用代入对应集合。`+` 将两个集合的长度两两相加。`|` 求并集。`*a:b` 取栈顶集合重复 a 至 b 次的结果。零次给出零长度。`~CAP` 按包含端点的上限过滤，`>MIN` 按包含端点的下限过滤。最后与 `scope` 求交。`sizes` 以不相交区间列出结果。未声明的上限截到实验边界。
* S = {1,2,4,5,8}，依据 [§9.11.2.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.8)。T 使用[计数映射](partial-count-map-v8.csv)中的正常 TAI 情形。从零开始，每个含 k 个身份的部分列表增加 4 + 3k、7 或 1 + 6k。保留总身份数为正且至多 16 的组合。得到 100 种不同字节长度。各父项的别名和忽略动作仍然适用。X 取整个实验范围，表示未限制的正文。两个操作数共享选择器时，用单独案例保留相关性。
* SHAPE 在列明的形状假设下计算结构长度。SLICE 含放宽、截取、委托或取决于场景的选择。HOLD 表示投影触及明确受阻的边界或其依赖。标记为保守评审裁决。`depends` 列出受限输入。转交或共享子字段的精确宽度在准入前属于假设。严格计算不含被忽略的后缀，接收策略仍可能消费该后缀。

| 投影 | SHAPE | SLICE | HOLD |
|---|---:|---:|---:|
| E | 98 | 95 | 12 |
| L | 31 | 47 | 4 |

用有序有限集合和位移求并两种方法复算。全部 287 个表达式的 73,759 次成员判断一致。上界降到 128 后，各集合的相应前段仍相同。两种计算共用公式，可能共同遗漏约束。标为 SHAPE 的 31 条 L 中，24 条有空洞。范围内的 3,601 个长度中，1,383 个在相应严格投影下没有形状。抽样域的空格不足以支持协议拒绝。

#### 载体矛盾

对照[335 个带长度的位置](extent-frames-v8.csv)和 [TS 24.007 V19.5.0 §11.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=103)。普通 LI 占一字节，扩展 LI 占两字节。LV 不带标签。字段台账统计值长度，消息表统计整个 IE。四处上限超过当前前缀容量。

| TS 24.501 V19.6.2 | 格式 | 消息表 | 值上限 | 容量 |
|---|---|---:|---:|---:|
| [§8.3.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) · Authorized QoS rules | LV-E | 6–65538 | 65536 | 65535 |
| [§8.3.17.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.17.1) · Service-level-AA Command | LV-E | 5–65538 | 65536 | 65535 |
| [§8.3.18.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.18.1) · Service-level-AA Complete | LV-E | 5–65538 | 65536 | 65535 |
| [§8.2.34.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) · Relay Key Request | LV | 22–65537 | 65536 | 255 |

三处 LV-E 保留消息表原界以便追溯。执行值域与 65535 求交。完整 LV-E 最多 65537 字节。参照 [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 与 [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10)。[Relay Key Request](../../../examples/NAS/schema/nas_5gmm.proto#L8287) 的 [§9.11.3.89](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) 指定 Type 6，LI 位于字节 2 和 3。LV-E 符合图示。身份之前的固定值前缀为 3 + 16 + 1。若用 LV-E，表中下限 22 没有给身份留下任何字节。不能据此允许空身份，也不能只改最大值。该封装准入前需明确版本裁决。以 `01 00` 开头的输入在两种解释下得到不同范围。禁止猜测重试。

另有三组需要联查。

* [Requested mapped NSSAI](../../../examples/NAS/schema/nas_5gmm.proto#L1359) 在 [§8.2.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.6.1) 的 TLV 总长度为 3–42。[§9.11.3.31B](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.31b) 规定总长 4–42，至少一项。最小条目含一个长度字节和一个 SST。建议值下限取 2。仅含 `01` 的一字节值不得到下一个 IE 借用 SST。
* [§9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) 限定 Ciphering key data 总长至多 2675，故值长至多 2672，最多 16 组。只看消息的开放上界会放到 65535。单独绑定更紧的 IE 上界，保留每组内部的原始长度检查。
* [§9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) 允许最多 32 个定义。每个定义有一字节 LI，后续最多 255 字节。精确连接时值长最多 8192，两个载体均允许到 8320。保留原界并推导更紧的结构上界。差额不能自动授权接收忽略尾部。

#### 外层长度能否唯一确定切点？

逐个 CE 位置暂时隐去元素选择器和前缀。枚举余量 r 从 0 至 256。对元素投影集合中的正长度 a、b，若 a + b = r，记录首项归还位置 a。同一循环和 r 有两个不同终点时计一次。[探针表](extent-tests-v8.csv)中 `accept` 按各行判据统计命中数。

* 16 个固定步长循环中，1,603 个余量满足整除，共测 4,112 个余量。基数和尾部策略另查。余量为零即使整除，也不能证明已有必需元素。
* 其余 37 个循环都在本地长度投影中出现多个首项终点，合计 6,126 组循环与余量。另有 28 个循环出现一个元素与两个元素总长度相同。这些碰撞有意抹去部分证据，不能证明同一串字节有歧义。CE-39 存在 35 = 17 + 18 = 18 + 17。首个窗口的 LI 可以区分。CE-03 和 CE-52 在尾部之前需要操作码选定的计数。CE-29 和 CE-30 须保留未解决的形状委托。
* 已知本地长度可能只覆盖一个字段。CE-12 读完 DNN 还需读取 TAI LV。CE-20 要在可选类别之前停止。CE-32 在 LCI 清零时需要独立证据才能将尾部视为填充。仅有上界无法在忽略策略下识别最后一个 ID。

按[绑定顺序](extent-blocks-v8.csv)有 48 个单目标、9 个共享和 7 个拆分块。B4、B55 分别改变 IPHC 与 ECS 掩码。保留叶子测试。[CHOICE](extent-choice-v8.csv) 涵盖 35 组、154 个分支。86 个仅有谓词，52 个仅有数值键，11 个两者兼备，5 个需要剩余分支处置。组内没有重复显式键。沿用此前等价检查，可推导 10 个重复比较。EBI 方向限制独立保留。余量为正时仍需选中合法正文。

#### COUNT 与位宽

28 个计数域共有 6,291 组规则和值。以 n 乘保守元素最小宽度，与可用预算比较。所选父级场景在 9 个域中排除 1,324 组。其余 19 个域在此检查中未进一步收窄。操作、存在性和指定列表仍需独立检查。[边界探针](extent-edges-v8.csv)记录逐项案例。

| COUNT | 推导上界 | 假设 |
|---|---:|---|
| C4 | 84 | [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13)。在 255 字节组成分区中扣除组件标签与计数。所选媒体条目至少 3 字节，包括 LI、标志和必需值。 |
| C6 / C7 / C8 / C9 | 62 / 58 / 62 / 62 | 本场景取设备标识最短 1 字节。计入所选连接头、必需地址和端口计数。每个端口范围占 4 字节。后两个最大值不能同时取到。 |
| C10 | 254 | [§9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38)。计数与标识合计须放入 255 字节。保留零计数的接收忽略动作。 |
| C11 / C12 / C13 | 250 / 14 / 125 | 从 255 扣除定义头 3 字节、组件头 2 字节。最小项宽分别取 1/17/2。前两类允许零正文仅用于放宽容量分析。PSAC 置位再扣一字节。 |

**新增联合守卫。** E20 依据 [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41)，令 L 为设备长度，d 为标识长度。减法前先检查 L ≥ 1 + d。余量为零表示请求暂停，整个连接 CHOICE 不进入。余量为正才按会话类型分派，并核验分区。若强制四选一，会误拒暂停形状。d = 1、L = 2 时在标识后结束。该投影可达到外层最小四字节。标识内容不在实验范围。

**位宽和偏移。** [C25](../../../examples/NAS/schema/nas_5gsm_ies.proto#L6437) 缺少类型化位宽。[§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) 明确为 8 位。QFI 计数和 q 个元素之后，按从零开始的偏移 1 + q 读取一个字节的参数计数 p。计入类型化参数正文前，最小范围为 2 + q + 2p。另保留整体最小 6 字节限制。C24 和 C25 都保留反向关联。见[已知参数的类型化长度案例](extent-width-v8.csv)。精确正文行限定内容长度，其他行给出封装容量。

**方向。** [TS 24.008 V19.5.0 §10.5.6.3](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 按标识和方向确定 LI 宽度。遍历 131,072 组。上行有 3 个宽前缀标识，下行有 8 个。在 7 个上行和 8 个下行使用位置中，85 组位置与标识不同于无条件读取一字节的结果。选择器优先于默认宽度。L7 为常量。L13 按 [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10)，先用高半字节识别 A−，再查询逻辑码 0A。256 个初始字节中，按字面分派有 17 处分歧，覆盖 A0–AF 与 0A。保留原始低半字节。未知标签单独应用接收策略。

#### 嵌套容量与解释

见[容量组合表](extent-packing-v8.csv)。每行固定元素个数，通过集合反复相加并限制容量，计算可达长度。

* [§9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) 中令 s 为 S-NSSAI 的 LV 长度，取 {2,3,5,6,9}。位置条目占 4 + s + 8n，n 取 1–300。五个模 8 余数不同。全部 1,500 组长度互异，从 14 至 2413。16 个最大条目恰好占满 38608。该等式用于复核算术，线上两个字段仍需校验。
* [§9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) 中时间条目占 2 + s，另加长度为 17、18 或 26 的窗口。值区 255 字节，最多放 12 个最小为 21 字节的条目，即使条文上限为 16。单条目且 s 最小时窗口预算为 251，最多放 14 个最短窗口。五种 LV 长度下枚举 4,080 组至多 15 个窗口的三元组，5 组为空，2,261 组可容纳，1,814 组超界。条目有 230 种可容纳的长度。
* [§9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) 中 L68 等于 s 加 0 或 3。总长仅可能为 2/3/5/6/8/9/12。在 5/6/9 时先读内层 LI，再判断计时器。总长 5 时，2 + 3 和 5 + 0 都能放下。不能只按总长度推断计时器存在性。
* [§9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) 中 E129 含 LI 可达 197 字节。3140 字节的值区能容纳 15 个这样的条目。再加一个需要 3152。32 项的限制仍独立生效。L51 投影最多取 16 个不带映射的 LV，每个宽 2 或 5，在 2–80 范围内有 74 种长度。
* [§9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) 下，假设 LCI 置位时按快照要求普通列表非空。65533 字节的条目值先扣 4 字节固定部分和 2 字节 LI。余下 65527 向下取 4 的倍数，得 65524。CAILI 置位再预留 2 + 7，得 65516。普通列表最短时，附加列表至多占 65521。仅有增强 ID 的情形仍待裁决。不能单凭容量不等式放宽类型下限。

#### 迁移裁决

此前 69 个本地可重建布局中，60 个显式后代闭合。再与 SHAPE 求交，得到 48 个优先评审候选，其中 31 个 PLAIN、17 个 COMPOSE。其余 12 个含 10 个场景项和 2 个地理描述路径项。引用闭合不能证明边界安全。保留原裁决。共享执行逻辑或删除重复标注之前，核验所有入边契约。

**优先推导评审。** 将原有本地裁决与长度证据求交。长度要求 TAIL 或 NAMED，长度与所有者均为 SHAPE。计数要求 INFER，所有者和元素均为 SHAPE。循环要求固定步长、使用本层或载体余区，且所有者为 SHAPE。条件块要求共用掩码且所有者为 SHAPE。得到 20 个长度计算、11 个列表计数、6 个整除检查及 5 个共享存在性求值候选。保留决定范围、操作与恢复的绑定。不同候选可能重叠，均不授权删除源规则。尤其是 C6–C9 仍需父级联合容量检查。

保留委托正文 E4、边界不完整的时延预算 E18 和地理范围 E114 三项明确义务。即使某个位置绕过相关分支，HOLD 仍保守传播。[联合证明方案](../../verification/formal/formal-verification.zh-CN.md#extent-proof)要求核验具体见证扩展、独立收发测试、畸形前缀和恢复处置差异。有限长度集合无法验证全部报文，也不构成实施授权。

<a id="rebuild-nas"></a>
### 4.1.37 精简声明能否重建计划 · 提案

#### 输入与计量单位

采用快照 `687276c`。保留[类型台账](profileplan-types.csv)列出的五份类型文件、全部 461 个结构、1,930 个字段、枚举、选项和使用位置。以 [Registry v8](../../../examples/NAS/schema/nas_rules.proto) 为 A。保留规则顺序。规则头单独计量。比较正文时去除描述键 `notes`、`summary` 和 `spec_ref`。保留其余值，包括重复项顺序、分支、引用与就绪说明。按先序提取布局步骤 ID，用于诊断定位。结果是计划输入的类型化投影。物理调度、节点共享和本节的源声明方案分别比较。

* A 保留所有正文。B 只对[边界审计](#extent-nas)选出的 48 个布局、20 个测量和 11 个计数尝试整条默认推导。C 尝试这三类全部 315 条正文，允许显式例外。仅在准备迁移及验收输出时与 A 对照。
* 一个 ID 只要提供了内容，就算一条显式正文。每个显式布局操作算一步，包含嵌套操作。每个正文标量值算一个原子，含替换位置。键名、容器、文件语法和联表键不计。各项单位不同，不能相加。

| 提供内容 | A | B | C |
|---|---:|---:|---:|
| 完整正文 | 833 | 757 | 554 |
| 部分正文 | 0 | 0 | 99 |
| 显式正文 | 833 | 757 | 653 |
| 其中可执行 | 458 | 382 | 278 |
| 布局 / 长度 / 计数 | 205 / 82 / 28 | 158 / 64 / 17 | 108 / 18 / 9 |
| 步骤 | 905 | 757 | 314 |
| 三类原子 | 2,716 | 2,251 | 1,091 |
| 注册表全部原子 | 8,877 | 8,412 | 7,252 |

每种方案都保留 833 个标识及其种类、就绪状态，另有 205 个所有者绑定与 905 个诊断标签。公共目录共增加 3,609 个标量值。其中 110 个所有者绑定在类型上也有匹配的 `layout_rule_id`。实验显式保留所有者映射。保留全部 82 个长度引用、28 个计数引用、22 个列表反向引用、489 个字段条件引用。若仅给 B 和 C 的每个 ID 显式增加一个模式值，可比总数变为 12,486 / 12,854 / 11,694。B 在此口径下反而增加负担。若默认 KEEP，只给变化行加一个模式值，则为 12,486 / 12,097 / 11,140。这里计量逻辑值，不能据此估算行数、编码字节或计划内存。

#### 不读取原注册表的重建

读取[清单](rebuild-manifest-v8.csv)。只投影 `id, kind, status, owner`、当前方案的模式和独立的 `loc` 向量。其他列只作结果。[公共正文](rebuild-shared-v8.csv)只与一份增量合并，选择 [B](rebuild-conservative-v8.csv) 或 [C](rebuild-compact-v8.csv)。正文为 JSON。标量记为字符串，同一键出现多次时按顺序组成数组。分别序列化、解析并展开两份输入。展开器接收类型投影、目录和选定正文。选择操作时无法查阅 A、另一份增量、审计分类、步骤标签或测试结果。

1. KEEP 复制提供的正文。AUTO 无正文。只对 EXECUTABLE 生成默认值。定位唯一关联长度字段，测量所在元素内的后续八位组。NAMED 给出同一所有者上的测量目标。COUNT 要求唯一计数字段和唯一反向指向它的同级重复字段。计量已编码元素。优先使用声明上下限，缺失时用零和无符号位宽上限。MIN 覆盖下限。
2. 布局按 `encoding_order` 稳定排序，缺失时用字段号。各组首个成员生成一次 ONE_OF_VARIANT。长度引用生成 LENGTH_FIELD，位宽为 8 或 16 时给出固定指示宽度。其余生成 FIELD 或 REPEATED_ELEMENT。优先采用字段布局引用，其次查唯一子类型所有者。沿反向计数引用生成 ELEMENT_COUNT。带条件引用的普通槽位各自包装为 CONDITIONAL_BLOCK。末尾生成 END。缺少终止方式的重复槽位属于未完成候选。
3. PATCH 要求顶层步骤数相同。按从零起算的位置替换完整子树。打包时只在原子数下降时选择该形式。禁止执行未完成候选。展开后恢复标签。比较时排序对象键，保留全部数组顺序。先与 A 比较全部嵌套值，再核对[独立步骤清单](registry-steps-v8.csv)。

#### 默认推导在哪里丢失信息

B 恢复 47 + 18 + 11 = 76 条正文。E45 丢失 `dnn_value` 的读取边界。L17 和 L18 丢失命名目标。以 L18 为例，DNN 占 2 个八位组，后接一个单字节指示和 7 个八位组的 TAI 数据。指定字段测得 2，整个尾区测得 10。两者都在标量范围 1–100 内。在末尾位置测量碰巧相等，不能据此改变复用类型的关系。

C 整条恢复 97 + 64 + 19 = 180 条。余下 135 条中，127 条不同，8 条缺少生成基础。直接匹配的布局含 65 个 SHAPE、30 个 SLICE、2 个 HOLD（E113 和 E114）。保留原准入裁决。C 完整保留 24 个布局，含 E4 和 E18。在 84 个布局内替换 120 棵子树。完整保留 L2 及宽度引用 L7/L8/L13，显式提供 14 个命名目标。完整保留 C1–C3 和 C24–C28。C10 仍需下限 1，字段能表示零。[消融台账](rebuild-omissions-v8.csv)分别移除 135 个独立例外。每次都改变类型化树，只有 8 次改变诊断槽位数。这说明本表示对例外敏感。全体等价改写中的最小性仍未证明。

全部 9 类注册规则仍需保留。另 518 条正文含 380 条条件、115 条委托、10 条定位、8 条备用标识、3 条宽度、2 条一致性规则。实际出现的 7 种布局操作仍均有显式实例。按 A/B/C 顺序，FIELD 为 447/355/144，REPEATED_ELEMENT 为 80/74/64，LENGTH_FIELD 为 79/76/30，ONE_OF_VARIANT 为 29/29/6，CONDITIONAL_BLOCK 为 64/64/45，END 为 205/158/24，DISCRIMINATOR_OCTET 为 1/1/1。展开 CHOICE 槽位后保留独立声明的选择器。单凭重复类型不能确定终止方式。

#### 验证与取舍

两次重建均匹配全部 833 条记录和 905 个步骤。[逐规则检查](rebuild-checks-v8.csv)对照有序子树与标量检查。长度和计数分别展开默认项、显式宽度或数值分支。无符号表示与声明范围取交集。长度字段无位宽时使用关联布局宽度。C25 在无符号宿主上使用声明上限。逐个测试从零至上限加一的整数。宽度缺席单独记录。常量与候选测量值核对。每个方案覆盖 106 个长度分支和 33 个计数分支，分别比较 36,122,026 和 6,462 次，差异均为零。仅 L80 和 L81 就占长度检查的 33,554,434 次。这些检查针对标量函数，未断言外层消息可达。

只取[调度实验](#schedule-nas)的 230 个输入键，重新生成[局部轨迹](rebuild-traces-v8.csv)。固定其分方向模板与策略。从类型读取 ABBA 范围。P01 关联有序定位分段与计数上限，P06 关联嵌套长度范围，P08 通过重建布局关联委托计时器宽度。P01 继续使用候选操作和尾部矩阵。REL 与 RX 是对照。策略、事件次序和计费均为公共输入，注册表记录无法单独确定这些行为。

遍历预算前先对照生成位置与已有路径。每个方案含 6,670 组直接返回、8,060 组后继兄弟、7,101 组父级失败，共 21,831 次比较。比较已准入前缀、首错及位置、保留用量、游标和发布。得到 192 次成功、21,409 次预算失败、230 次普通失败。未发现差异。先检查工作量会改变 2,747 个结果。普通失败时退还费用会改变 228 个结果。两次普通失败没有已付费前缀。两种变异都保留原声明，因此声明本身不足以保证行为等价。

**裁决。** 先用 B 开展迁移评审。目标采用 C 的整条默认推导及具名例外。用 84 个原布局替换位置补丁后也能精确重建 A。此时保留 638 条完整正文、15 条部分正文、527 步和 7,613 个原子。多保留 213 步，代价为 361 个原子，可避免编辑依赖数字位置。位置替换只作为实验数据。保留独立来源映射与[版本化展开合同](../../design/schema/compilation-design.zh-CN.md#ld-rebuild)。见[尚待证明的义务](../../verification/formal/formal-verification.zh-CN.md#rebuild-proof)。本实验未生成 Rust 可执行计划，也未验证整条消息符合性。

<a id="syntax-nas"></a>
### 4.1.38 哪些内容仍需 NAS 语法 · 提案

#### 范围和计量

固定 `d05cf51` 和 v8 原有语义。按规则标识关联[重建清单](rebuild-manifest-v8.csv)和 [ASN.1 审计](registry-asn1-v8.csv)。取 C 中除 AUTO 外的记录。采用保留完整布局、免除序号替换的版本。[653 行台账](syntax-rules-v8.csv)给每个标识指定一项主要职责。全部保留标识、就绪状态、来源及适用的收发策略。计量基于当前抽象层次，尚未证明语法最小性。

| 去向 | 条数 | 含义 |
|---|---:|---|
| PROCESS | 258 | 过程适用性，留在公共执行层之外。 |
| DELEGATION | 114 | 113 个外部值域和一个不透明布局，保留交接合同。 |
| OPEN | 3 | 两个未决委托边界和 E18。保持限制。 |
| VALUE | 82 | 59 个组件约束和 23 个对象关系。作者仍需提供关系。 |
| DEFAULT | 11 | 从已声明的作用域和测量选择恢复。 |
| PROFILE | 185 | 仍含 NAS 线缆或策略事实的可执行规则。 |

后三类划分 278 条可执行正文。按这些假设，642 个标识仍需提供内容，其中可执行的有 267 个。后者有 185 个保留 Profile 特定效果。另计 114 个委托交接则为 299 个。该数字不能当成关键字数。此前建议修订的 11 条中，6 条属于 VALUE，5 条属于 PROFILE。见 revision 列。可表达性会保留旧关系，也会保留其中的缺陷。

#### 组件约束与对象集

[组件表](syntax-predicates-v8.csv)按（守卫真值，目标存在性）记录。守卫已知时，用部分 WITH COMPONENTS 将相应分支与父类型求交。守卫蕴含存在时允许 00、01、11。反向蕴含允许 00、10、11。双向关系允许 00 和 11。58 条条件含 86 个绑定。逐绑定检查四种组合，再检查独立的三字段互斥关系全部 8 个掩码，共 352 次布尔层检查，差异为零。守卫如何取得仍需独立验证。N3QAI 的额外成员保持在受约束子集之外。

下例只表达 Registration Request 的发送义务。此处采用抽象组件名。两个 PB 可选字段及各自接收处置均保留。

```asn1
RegistrationTx ::= RegistrationRequest
  (WITH COMPONENTS { ..., payload-container ABSENT } |
   WITH COMPONENTS { ..., payload-container-type PRESENT })
```

[对象表](syntax-sets-v8.csv)对各键位域作笛卡尔积。将枚举符号解析成数值。逐元组计算原谓词，将含缺席在内的全部成员候选与完整元组查表结果比较。保留所有者、组、成员号与目标类型。23 个集合共 1,174 个键、5,590 次键与成员组合检查，结果一致。337 个键选中分支，837 个未选中。空结果不能决定合法性。QoS 操作 2 和 6 可以没有列表。原始键 0 和 7 也没有选中列表，仍需独立处置。显式未知分支另计。Type6IeContainerEntry 键 255 选中成员 7。

下列 X.681 类与对象集表达 ECS 的四个已映射分支。X.682 组件关系只投影键与值这一对，前提是选择器有效。接收动作、指示尾区及半字节顺序仍由外层决定。

```asn1
ADDRESS ::= CLASS { &code INTEGER UNIQUE, &Value }
Addresses ADDRESS ::= {
  { &code 0,  &Value EcsIpv4Address } |
  { &code 1,  &Value EcsIpv6Address } |
  { &code 2,  &Value EcsFqdnAddress } |
  { &code 15, &Value EcsUnspecifiedAddressInformation }
}
SelectedAddress ::= SEQUENCE {
  code ADDRESS.&code({Addresses}),
  value ADDRESS.&Value({Addresses}{@code})
}
```

#### 剩余布局及编码事实

在 108 个保留布局中单列 E4 和 E18。对[106 个可执行布局](syntax-layouts-v8.csv)分别尝试[原默认展开](#rebuild-nas)和以下替代方式。绑定原步骤标识前比较完整有序树。DIRECT 只使用显式绑定的子布局。某类型在别处只有一个已登记用途，也不能强制此处使用该用途。由此恢复 9 条，含 E31。INFER_NAMED 保留唯一子项解析，并为同一所有者上唯一具名测量目标恢复读取边界。由此恢复 E41 与 E45。L17 仍是 E45 的必要输入。共 11 条正文涉及 63 步。自 527 步扣除后，还未进一步提取公共部分时余 464 步。各受影响所有者须显式选定展开方式。

其余布局中有 92 个可展开守卫块，其有序字段名或组名与基础布局一致且唯一。[具名差异](syntax-slots-v8.csv)包含 122 条字段子句、13 份分组说明。按名称设置或去除操作数，再按名称恢复连续分组。空分组说明取消默认分组。保留单项和重复子项的形状及末尾 END。92 个布局均通过精确子树对照。该表示用于诊断。有序名称不一致的 E9、E13、E181 保留完整布局。E13 中判别步骤与分支步骤使用同一名称，职责各异。

185 条 PROFILE 记录包括 95 个布局、41 个作用域守卫、18 个测量、9 个计数绑定、10 个定位、8 个 IEI 别名、3 个宽度规则、1 个配对规则。别名及宽度可表格化，仍需方向、默认值、未命中策略及线缆效果。保留[定位分支矩阵](placement-admission-v8.csv)。仅用 SIZE 无法保证相邻。例如重新排列，把其他元素插入必须相邻的一对之间，基数保持不变。

#### 全量字段对照

读取[类型清单](profileplan-types.csv)中的五份类型文件。识别引号与嵌套选项作用域。Abba 中的字符串含 `];`，提前截断会漏掉委托。`alternate_iei` 内的条件标识指向别名，不能覆盖外层条件标识。普通条件按完整所有者和字段精确关联。在对应消息族及方向内，按消息码、主 IEI 和位宽独立解析 8 个别名。保留原文件元数据、冲突处置和引文作为来源。保留全部导入及[原始选项定义](../../../examples/NAS/nascodec/v1/nas_options.proto)。

为每个字段生成候选声明，再读回，展开[约定默认值](../../design/schema/language-design.zh-CN.md#syntax-author)并与来源比较。名称、编号、声明类型、标签与 oneof 组单独比较，不计入标量。统一数值拼写。排除注释及纯引文字段。见[全部声明](syntax-declarations-v8.csv)及 [19 个示例所有者](syntax-types-v8.csv)。line 列指向原文件行号，first_loss 列记录首次试验丢失的属性，diff 列记录最终结果。

前 23 个参数可恢复示例中的 143 个字段，但全量快照有 87 个字段无法恢复，分布在 43 个所有者。增加 6 个参数，并让显式来源优先于派生默认值。`origin` 覆盖 9 个祖先、5 个内嵌 IEI 和 26 个线缆判别器。仅祖先还需所有者列。重复性覆盖 34 个必需列表、4 个原来没有的标注及一个承载重复数据的可选包装。保留 2 个仅解码标志、5 个缺席的长度指示及一个独立值宽度。仅解码包装与重复性案例有重叠。Non3gppDevice 的一个长度即使有派生引用也保留 WIRE。

| 指标 | 示例 | 全量快照 |
|---|---:|---:|
| 所有者 / 字段 | 19 / 143 | 461 / 1,930 |
| 原生 oneof 组 | 3 | 35 |
| 顺序不同于字段号 | 56 | 366 |
| 恢复条件引用 | 77 | 489 |
| 原字段元数据标量 | 1,284 | 14,149 |
| 候选值，含扩展标记 | 690 | 9,574 |
| 最终字段差异 | 0 | 0 |

提案使用四个字段扩展和一个带 29 个具名参数的 Slot。候选声明有 309 个 M、179 个 C、478 个 O 及 962 个 F 标记。两个字段无标记。计入 7,646 个参数赋值及 1,928 个标记。按此口径节省 4,575 个标量出现位置。共享 Profile、选项定义、消息元数据、来源映射和编译器默认值另计。[逐参数消融](syntax-ablate-v8.csv)中，分别删除 7,646 个赋值均改变了观察结果。另在模型中保留参数并抹去标记，1,928 次中有 966 次丢失存在性信息。F 只充当载体。该结果衡量当前默认值下的敏感性，尚未证明最小性。

<a id="syntax-pb"></a>
#### 完整候选 PB 声明

首个代码块定义提议导入的 `nas_compact.proto`。扩展编号仅作示例，尚未分配。后续各块在所标原文件的 `ca.protocol.nas.v1` 包内替换同名定义。各文件增加 `import "nas_compact.proto"`，保留原有导入、未列出的定义及同一 Profile。不能与原定义同时声明。对 19 个所有者核对 14 个保留范围及 17 个消息选项块，排除注释、纯引文 spec_ref 与文件策略说明。恢复的 77 个条件引用中有 49 个过程引用。公共编解码器不查询过程状态。

这些是沿用原导入环境的评审声明。对照采用专用字段解析器。尚未运行 protoc 编译、生成接口检查、字节回放或实现证明。见[验证工作](../../verification/formal/formal-verification.zh-CN.md#syntax-proof)。

```protobuf
syntax = "proto3";
package NAS;
import "google/protobuf/descriptor.proto";
import "nascodec/v1/nas_options.proto";

message Slot {
  enum Form { FORM_UNSPECIFIED = 0; V = 1; TV = 2; TV4 = 3; LV = 4; LV_E = 5; TLV = 6; TLV_E = 7; }
  enum Role { ROLE_UNSPECIFIED = 0; HEADER = 1; SPARE = 2; }
  enum Source { SOURCE_UNSPECIFIED = 0; WIRE = 1; DELEGATED = 2; }
  enum Multiplicity { UNSET = 0; REQUIRED_LIST = 1; OPTIONAL_LIST = 2; }
  optional Form form = 1;
  optional uint32 iei = 2;
  optional uint32 min_octets = 3;
  optional uint32 max_octets = 4;
  optional uint32 at = 5;
  optional uint32 msb = 6;
  optional uint32 bits = 7;
  optional uint64 lo = 8;
  optional uint64 hi = 9;
  optional Role role = 10;
  optional Source source = 11;
  optional uint32 order = 12;
  optional string layout = 13;
  optional string count = 14;
  optional string counted_by = 15;
  optional string length = 16;
  optional string width = 17;
  optional string tail = 18;
  optional string delegate = 19;
  optional string check = 20;
  optional string selector = 21;
  optional uint32 code = 22;
  optional nascodec.v1.NasDiscriminatorKind code_kind = 23;
  optional nascodec.v1.NasDiscriminatorSourceKind origin = 24;
  optional string ancestor = 25;
  optional Multiplicity multiplicity = 26;
  optional bool decode_only = 27;
  optional uint32 value_bits = 28;
  optional bool omit_li = 29;
}
extend google.protobuf.FieldOptions {
  optional Slot M = 58001;
  optional Slot C = 58002;
  optional Slot O = 58003;
  optional Slot F = 58004;
}
```

##### [nas_5gmm.proto](../../../examples/NAS/schema/nas_5gmm.proto)

```protobuf
message AuthenticationRequest {
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV min_octets: 2 max_octets: 255 }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 min_octets: 16 max_octets: 16 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 min_octets: 16 max_octets: 16 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 min_octets: 4 max_octets: 1500 }];
  reserved 900 to 999;
}

message RegistrationRequest {
  option (nascodec.v1.nas_message) = {
    name: "REGISTRATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.6"
    table: "8.2.6.1.1"
    message_type_code: 65
    extended_protocol_discriminator: 126
    direction: "UE to network"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 43
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  FiveGsRegistrationType five_gs_registration_type = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 4 bits: 4 }];
  NasKeySetIdentifier ng_ksi = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 }];
  FiveGsMobileIdentity five_gs_mobile_identity = 7 [(NAS.M) = { form: LV_E min_octets: 4 max_octets: 65535 }];
  optional NasKeySetIdentifier non_current_native_nas_key_set_identifier = 13 [(NAS.O) = { form: TV4 iei: 0x0C min_octets: 1 max_octets: 1 }];
  optional FiveGmmCapability five_gmm_capability = 14 [(NAS.O) = { form: TLV iei: 0x10 min_octets: 1 max_octets: 13 }];
  optional UeSecurityCapability ue_security_capability = 15 [(NAS.O) = { form: TLV iei: 0x2E min_octets: 2 max_octets: 8 }];
  optional Nssai requested_nssai = 17 [(NAS.O) = { form: TLV iei: 0x2F min_octets: 2 max_octets: 72 }];
  optional FiveGsTrackingAreaIdentity last_visited_registered_tai = 18 [(NAS.O) = { form: TV iei: 0x52 min_octets: 6 max_octets: 6 }];
  optional S1UeNetworkCapability s1_ue_network_capability = 19 [(NAS.O) = { form: TLV iei: 0x17 min_octets: 2 max_octets: 13 }];
  optional UplinkDataStatus uplink_data_status = 20 [(NAS.O) = { form: TLV iei: 0x40 min_octets: 2 max_octets: 32 }];
  optional PduSessionStatus pdu_session_status = 21 [(NAS.O) = { form: TLV iei: 0x50 min_octets: 2 max_octets: 32 }];
  optional MicoIndication mico_indication = 25 [(NAS.O) = { form: TV4 iei: 0x0B min_octets: 1 max_octets: 1 }];
  optional UeStatus ue_status = 27 [(NAS.O) = { form: TLV iei: 0x2B min_octets: 1 max_octets: 1 }];
  optional FiveGsMobileIdentity additional_guti = 28 [(NAS.O) = { form: TLV_E iei: 0x77 min_octets: 11 max_octets: 11 }];
  optional AllowedPduSessionStatus allowed_pdu_session_status = 29 [(NAS.O) = { form: TLV iei: 0x25 min_octets: 2 max_octets: 32 }];
  optional UeUsageSetting ue_usage_setting = 30 [(NAS.O) = { form: TLV iei: 0x18 min_octets: 1 max_octets: 1 }];
  optional FiveGsDrxParameters requested_drx_parameters = 31 [(NAS.O) = { form: TLV iei: 0x51 min_octets: 1 max_octets: 1 }];
  optional EpsNasMessageContainer eps_nas_message_container = 32 [(NAS.O) = { form: TLV_E iei: 0x70 min_octets: 1 max_octets: 65535 }];
  optional LadnIndication ladn_indication = 33 [(NAS.O) = { form: TLV_E iei: 0x74 min_octets: 0 max_octets: 808 }];
  optional PayloadContainerType payload_container_type = 34 [(NAS.O) = { form: TV4 iei: 0x08 min_octets: 1 max_octets: 1 }];
  optional PayloadContainer payload_container = 35 [(NAS.O) = { form: TLV_E iei: 0x7B min_octets: 1 max_octets: 65535 }];
  optional NetworkSlicingIndication network_slicing_indication = 36 [(NAS.O) = { form: TV4 iei: 0x09 min_octets: 1 max_octets: 1 }];
  optional FiveGsUpdateType five_gs_update_type = 38 [(NAS.O) = { form: TLV iei: 0x53 min_octets: 1 max_octets: 1 }];
  optional MobileStationClassmark2 mobile_station_classmark_2 = 39 [(NAS.O) = { form: TLV iei: 0x41 min_octets: 3 max_octets: 3 }];
  optional SupportedCodecList supported_codecs = 44 [(NAS.O) = { form: TLV iei: 0x42 min_octets: 3 max_octets: 255 }];
  optional NasMessageContainer nas_message_container = 45 [(NAS.O) = { form: TLV_E iei: 0x71 min_octets: 1 max_octets: 65535 }];
  optional EpsBearerContextStatus eps_bearer_context_status = 49 [(NAS.O) = { form: TLV iei: 0x60 min_octets: 2 max_octets: 2 }];
  optional ExtendedDrxParameters requested_extended_drx_parameters = 51 [(NAS.O) = { form: TLV iei: 0x6E min_octets: 1 max_octets: 2 }];
  optional GprsTimer3 t3324_value = 52 [(NAS.O) = { form: TLV iei: 0x6A min_octets: 1 max_octets: 1 }];
  optional UeRadioCapabilityId ue_radio_capability_id = 54 [(NAS.O) = { form: TLV iei: 0x67 min_octets: 1 max_octets: 255 }];
  optional MappedNssai requested_mapped_nssai = 55 [(NAS.O) = { form: TLV iei: 0x35 min_octets: 1 max_octets: 40 }];
  optional AdditionalInformationRequested additional_information_requested = 56 [(NAS.O) = { form: TLV iei: 0x48 min_octets: 1 max_octets: 1 }];
  optional WusAssistanceInformation requested_wus_assistance_information = 57 [(NAS.O) = { form: TLV iei: 0x1A min_octets: 1 max_octets: 1 }];
  optional N5gcIndication n5gc_indication = 58 [(NAS.O) = { form: TV4 iei: 0x0A min_octets: 1 max_octets: 1 }];
  optional NbN1ModeDrxParameters requested_nb_n1_mode_drx_parameters = 61 [(NAS.O) = { form: TLV iei: 0x30 min_octets: 1 max_octets: 1 }];
  optional UeRequestType ue_request_type = 62 [(NAS.O) = { form: TLV iei: 0x29 min_octets: 1 max_octets: 1 }];
  optional PagingRestriction paging_restriction = 67 [(NAS.O) = { form: TLV iei: 0x28 min_octets: 1 max_octets: 33 }];
  optional ServiceLevelAaContainer service_level_aa_container = 68 [(NAS.O) = { form: TLV_E iei: 0x72 min_octets: 1 max_octets: 65535 }];
  optional Nid nid = 69 [(NAS.O) = { form: TLV iei: 0x32 min_octets: 6 max_octets: 6 }];
  optional PlmnIdentity ue_determined_plmn_with_disaster_condition = 70 [(NAS.O) = { form: TLV iei: 0x16 min_octets: 3 max_octets: 3 }];
  optional PeipsAssistanceInformation requested_peips_assistance_information = 71 [(NAS.O) = { form: TLV iei: 0x2A min_octets: 1 max_octets: 1 }];
  optional GprsTimer3 requested_t3512_value = 73 [(NAS.O) = { form: TLV iei: 0x3B min_octets: 1 max_octets: 1 }];
  optional UnavailabilityInformation unavailability_information = 74 [(NAS.O) = { form: TLV iei: 0x3C min_octets: 1 max_octets: 7 }];
  optional Non3gppPathSwitchingInformation non_3gpp_path_switching_information = 75 [(NAS.O) = { form: TLV iei: 0x3F min_octets: 1 max_octets: 1 }];
  optional Aun3Indication aun3_indication = 76 [(NAS.O) = { form: TLV iei: 0x56 min_octets: 1 max_octets: 1 }];
  optional LpWuspsAssistanceInformation requested_lp_wusps_assistance_information = 77 [(NAS.O) = { form: TLV iei: 0x64 min_octets: 1 max_octets: 1 }];
  reserved 900 to 999;
}

message RegistrationReject {
  option (nascodec.v1.nas_message) = {
    name: "REGISTRATION REJECT"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.9"
    table: "8.2.9.1.1"
    message_type_code: 68
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 5
    optional_ie_count: 15
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  SecurityHeaderType security_header_type = 2 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 4 bits: 4 role: HEADER source: WIRE }];
  uint32 spare_half_octet = 3 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 2 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Nas5gmmMessageType message_type = 4 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 role: HEADER source: WIRE }];
  FiveGmmCause five_gmm_cause = 5 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 }];
  optional GprsTimer2 t3346_value = 6 [(NAS.O) = { form: TLV iei: 0x5F min_octets: 1 max_octets: 1 }];
  optional GprsTimer2 t3502_value = 7 [(NAS.O) = { form: TLV iei: 0x16 min_octets: 1 max_octets: 1 }];
  optional EapMessage eap_message = 8 [(NAS.O) = { form: TLV_E iei: 0x78 min_octets: 4 max_octets: 1500 }];
  optional RejectedNssai rejected_nssai = 9 [(NAS.O) = { form: TLV iei: 0x69 min_octets: 2 max_octets: 40 }];
  optional CagInformationList cag_information_list = 10 [(NAS.O) = { form: TLV_E iei: 0x75 min_octets: 0 max_octets: 65535 }];
  optional ExtendedRejectedNssai extended_rejected_nssai = 11 [(NAS.O) = { form: TLV iei: 0x68 min_octets: 3 max_octets: 88 }];
  optional RegistrationWaitRange disaster_return_wait_range = 12 [(NAS.O) = { form: TLV iei: 0x2C min_octets: 2 max_octets: 2 }];
  optional ExtendedCagInformationList extended_cag_information_list = 13 [(NAS.O) = { form: TLV_E iei: 0x71 min_octets: 0 max_octets: 65535 }];
  optional GprsTimer3 lower_bound_timer_value = 14 [(NAS.O) = { form: TLV iei: 0x3A min_octets: 1 max_octets: 1 }];
  optional FiveGsTrackingAreaIdentityList forbidden_tais_for_the_list_of_five_gs_forbidden_tracking_areas_for_roaming = 15 [(NAS.O) = { form: TLV iei: 0x1D min_octets: 7 max_octets: 112 }];
  optional FiveGsTrackingAreaIdentityList forbidden_tais_for_the_list_of_five_gs_forbidden_tracking_areas_for_regional_provision_of_service = 16 [(NAS.O) = { form: TLV iei: 0x1E min_octets: 7 max_octets: 112 }];
  optional N3iwfIdentifier n3iwf_identifier = 17 [(NAS.O) = { form: TLV iei: 0x3E min_octets: 5 max_octets: 255 }];
  optional TnanInformation tnan_information = 18 [(NAS.O) = { form: TLV iei: 0x4D min_octets: 1 max_octets: 255 }];
  optional ExtendedFiveGmmCause extended_five_gmm_cause = 19 [(NAS.O) = { form: TLV iei: 0x62 min_octets: 1 max_octets: 1 }];
  optional AccessTechnologyUtilizationControl access_technology_utilization_control = 20 [(NAS.O) = { form: TLV iei: 0x63 min_octets: 2 max_octets: 3 }];
  reserved 900 to 999;
}
```

##### [nas_5gmm_ies.proto](../../../examples/NAS/schema/nas_5gmm_ies.proto)

```protobuf
message Abba {
  option (nascodec.v1.nas_ie) = {
    name: "ABBA"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.10"
    table: "9.11.3.10.1"
    value_min_octets: 2
    value_max_octets: 255
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    definition_source: "3GPP TS 33.501 Release 19 (non-specific reference [24]; exact version not established; clause not cited by TS 24.501 V19.6.2)"
  };
  bytes value = 1 [(NAS.F) = { delegate: "R-DELEGATED-ABBA" source: DELEGATED }];
  reserved 2 to 20;
}

message NsagEntry {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-NSAG-ENTRY-ELEMENT"
  };
  uint32 length_of_nsag = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 5 hi: 196 length: "R-5GMM-NSAG-ENTRY-LENGTH" }];
  uint32 nsag_identifier = 2 [(NAS.F) = { at: 2 msb: 8 bits: 8 lo: 0 hi: 255 source: WIRE }];
  NsagSnssaiList snssai_list = 3 [(NAS.F) = { source: WIRE }];
  uint32 nsag_priority = 4 [(NAS.F) = { lo: 0 hi: 255 tail: "R-5GMM-NSAG-ENTRY-TRAILERS" source: WIRE }];
  optional NsagTaiList tai_list = 5 [(NAS.O) = { tail: "R-5GMM-NSAG-ENTRY-TRAILERS" source: WIRE }];
  reserved 6 to 25;
}

message NsagTaiList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-NSAG-TAI-LIST-ELEMENT"
  };
  uint32 length = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 7 hi: 112 length: "R-5GMM-NSAG-TAI-LIST-LENGTH" }];
  FiveGsTrackingAreaIdentityList tai_list = 2 [(NAS.F) = { source: WIRE }];
  reserved 3 to 22;
}

message PayloadContainer {
  option (nascodec.v1.nas_ie) = {
    name: "Payload container"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.39"
    table: "9.11.3.39.1"
    value_min_octets: 1
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    value_layout_rule_id: "R-5GMM-PAYLOAD-CONTAINER-LAYOUT"
  };
  optional PayloadContainerEventNotification event_notification = 1 [(NAS.C) = { check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: WIRE }];
  optional PayloadContainerMultiplePayloads multiple_payloads = 2 [(NAS.C) = { check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: WIRE }];
  optional bytes payload_content = 3 [(NAS.C) = { delegate: "R-5GMM-PAYLOAD-CONTAINER-DELEGATED-CONTENT" check: "R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY" source: DELEGATED }];
  reserved 4 to 23;
}

message PayloadContainerType {
  option (nascodec.v1.nas_ie) = {
    name: "Payload container type"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.40"
    table: "9.11.3.40.1"
    value_min_octets: 1
    value_max_octets: 1
    repetition: NAS_IE_REPETITION_NOT_REPEATED
  };
  PayloadContainerTypeValue payload_container_type_value = 1 [(NAS.F) = { at: 1 msb: 4 bits: 4 source: WIRE }];
  reserved 2 to 21;
}

message LadnInformationEntry {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-LADN-INFORMATION-ENTRY-LAYOUT"
  };
  uint32 length_of_dnn_value = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 1 hi: 100 length: "R-5GMM-LADN-INFORMATION-DNN-LENGTH" }];
  bytes dnn_value = 2 [(NAS.F) = { lo: 1 hi: 100 source: WIRE }];
  uint32 length_of_tracking_area_identity_list = 3 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 7 hi: 112 length: "R-5GMM-LADN-INFORMATION-TAI-LENGTH" tail: "R-5GMM-LADN-INFORMATION-TAI-TRAILER" }];
  FiveGsTrackingAreaIdentityList tracking_area_identity_list = 4 [(NAS.F) = { tail: "R-5GMM-LADN-INFORMATION-TAI-TRAILER" source: WIRE }];
  reserved 5 to 24;
}

message ConsecutiveTacList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-5GMM-TAI-LIST-CONSECUTIVE-LAYOUT"
  };
  PlmnIdentity plmn = 1 [(NAS.F) = { source: WIRE }];
  TrackingAreaCode first_tac = 2 [(NAS.F) = { source: WIRE }];
  reserved 3 to 22;
}
```

##### [nas_5gsm_ies.proto](../../../examples/NAS/schema/nas_5gsm_ies.proto)

```protobuf
message QosRule {
  uint32 qos_rule_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 0 hi: 255 source: WIRE }];
  uint32 length_of_qos_rule = 2 [(NAS.F) = { at: 2 msb: 8 bits: 16 length: "R-LENGTH-QOSRULE" }];
  QosRuleOperationCode rule_operation_code = 3 [(NAS.F) = { at: 4 msb: 8 bits: 3 source: WIRE }];
  bool dqr = 4 [(NAS.F) = { at: 4 msb: 5 bits: 1 source: WIRE }];
  uint32 number_of_packet_filters = 5 [(NAS.F) = { at: 4 msb: 4 bits: 4 lo: 0 hi: 15 count: "R-COUNT-QOSRULE-PACKET-FILTERS" }];
  oneof packet_filter_list {
    PacketFilterIdentifiers packet_filter_identifiers = 6 [(NAS.C) = { selector: "rule_operation_code" }];
    PacketFilterList packet_filters = 7 [(NAS.C) = { selector: "rule_operation_code" }];
  }
  optional uint32 qos_rule_precedence = 8 [(NAS.C) = { lo: 0 hi: 255 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 8 }];
  optional bool segregation = 9 [(NAS.C) = { at: 1 msb: 7 bits: 1 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 9 }];
  optional uint32 qos_flow_identifier = 10 [(NAS.C) = { at: 1 msb: 6 bits: 6 lo: 1 hi: 63 tail: "R-QOSRULE-TRAILER-OCTETS" source: WIRE order: 10 }];
  reserved 11 to 31;
}

message PacketFilterList {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-PACKET-FILTER-LIST-LAYOUT"
  };
  repeated PacketFilter packet_filters = 1 [(NAS.F) = { layout: "R-PACKET-FILTER-ELEMENT" }];
}

message ExtendedProtocolConfigurationOptions {
  option (nascodec.v1.nas_ie) = {
    name: "Extended protocol configuration options"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.4.6"
    table: "9.11.4.6"
    value_min_octets: 1
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    definition_source: "3GPP TS 24.008 V19.5.0 clause 10.5.6.3A"
    value_layout_rule_id: "R-EPCO-CONTAINER-LAYOUT"
  };
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 1
      value: 1
    }
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 7
      bit_width: 4
      value: 0
    }
  };
  uint32 configuration_protocol = 1 [(NAS.F) = { at: 1 msb: 3 bits: 3 source: WIRE }];
  repeated ProtocolConfigurationOption protocol_options = 2 [(NAS.F) = { layout: "R-EPCO-PROTOCOL-OPTION-LAYOUT" }];
  repeated AdditionalParameter additional_parameters = 3 [(NAS.F) = { layout: "R-EPCO-ADDITIONAL-PARAMETER-LAYOUT" }];
  reserved 4 to 15;
}

message ProtocolConfigurationOption {
  uint32 protocol_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 16 source: WIRE }];
  uint32 length = 2 [(NAS.F) = { at: 3 msb: 8 bits: 8 length: "R-LENGTH-PCO-OPTION-CONTENTS" width: "R-EPCO-PROTOCOL-OPTION-LENGTH-WIDTH" }];
  bytes contents = 3 [(NAS.F) = { delegate: "R-DELEGATED-PCO-UNIT-CONTENTS" source: WIRE }];
}

message AdditionalParameter {
  uint32 container_identifier = 1 [(NAS.F) = { at: 1 msb: 8 bits: 16 source: WIRE }];
  uint32 length = 2 [(NAS.M) = { at: 3 bits: 8 length: "R-LENGTH-EPCO-ADDITIONAL-CONTENTS" width: "R-EPCO-CONTAINER-LENGTH-WIDTH" }];
  oneof value {
    EpcoSupportIndicator qos_rules_two_octet_length_support = 3 [(NAS.F) = { selector: "container_identifier" code: 0x0023 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    EpcoSupportIndicator qos_flow_descriptions_two_octet_length_support = 4 [(NAS.F) = { selector: "container_identifier" code: 0x0024 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    ServiceLevelAaContainer service_level_aa_container = 5 [(NAS.F) = { selector: "container_identifier" code: 0x0041 code_kind: NAS_DISCRIMINATOR_KIND_ADDITIONAL_PARAMETER_CONTAINER_ID }];
    UnknownAdditionalParameter unknown = 15 [(NAS.F) = { selector: "container_identifier" }];
  }
}

message EcsAddress {
  option (nascodec.v1.nas_ie) = {
    name: "ECS address"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.4.34"
    table: "9.11.4.34.1"
    value_min_octets: 5
    value_max_octets: 65535
    repetition: NAS_IE_REPETITION_NOT_REPEATED
    value_layout_rule_id: "R-ECS-ADDRESS-LAYOUT"
    spec_conflicts {
      id: "C-ECS-ADDRESS-TYPE-NIBBLE-ORDER"
      clause: "3GPP TS 24.501 V19.6.2 clause 9.11.4.34, table 9.11.4.34.1"
      clause_assertion: "Table 9.11.4.34.1 places the type of ECS address in bits 1 to 4 of octet 4 and the type of spatial validity condition in bits 5 to 8 of octet 4."
      table: "3GPP TS 24.501 V19.6.2 figure 9.11.4.34.1"
      table_assertion: "Figure 9.11.4.34.1 draws the type of ECS address in the left (more significant) nibble of octet 4 and the type of spatial validity condition in the right (less significant) nibble."
      schema_resolution: "The schema follows the explicit bit positions of table 9.11.4.34.1: type of ECS address in bits 4 to 1 (bit_msb 4, width 4) and type of spatial validity condition in bits 8 to 5 (bit_msb 8, width 4) of value octet 1."
      validator_treatment: NAS_SPEC_CONFLICT_TREATMENT_DO_NOT_ENFORCE_PENDING_REVIEW
      rule_ids: "R-ECS-ADDRESS-LAYOUT"
    }
  };
  EcsAddressType type_of_ecs_address = 1 [(NAS.F) = { at: 1 msb: 4 bits: 4 source: WIRE }];
  EcsSpatialValidityConditionType type_of_spatial_validity_condition = 2 [(NAS.F) = { at: 1 msb: 8 bits: 4 source: WIRE }];
  oneof ecs_address {
    EcsIpv4Address ipv4_address = 3 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsIpv6Address ipv6_address = 4 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsFqdnAddress fqdn_address = 5 [(NAS.C) = { selector: "type_of_ecs_address" }];
    EcsUnspecifiedAddressInformation unspecified_address_information = 6 [(NAS.C) = { selector: "type_of_ecs_address" }];
  }
  optional EcsGeographicalValidityContents geographical_validity_contents = 7 [(NAS.C) = {}];
  optional EcsTrackingAreaValidityContents tracking_area_validity_contents = 8 [(NAS.C) = {}];
  optional EcsCountryWideValidityContents country_wide_validity_contents = 9 [(NAS.C) = {}];
  optional EcsInformationIndicators information_indicators = 10 [(NAS.C) = {}];
  optional EcsAuthenticationMethods ecs_authentication_methods = 11 [(NAS.C) = {}];
  optional EcsSupportedPlmnsInformationList ecs_supported_plmns_information_list = 12 [(NAS.C) = {}];
  reserved 13 to 32;
}

message EcsInformationIndicators {
  option (nascodec.v1.nas_wire) = {
    value_octets: 1
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 6
      value: 0
    }
  };
  bool ecs_authentication_methods_indicator = 1 [(NAS.F) = { at: 1 msb: 1 bits: 1 source: WIRE }];
  bool ecs_supported_plmns_information_list_indicator = 2 [(NAS.F) = { at: 1 msb: 2 bits: 1 source: WIRE }];
  reserved 3 to 22;
}

message Tmgi {
  option (nascodec.v1.nas_wire) = {
    layout_rule_id: "R-MBS-TMGI-SESSION-ID-LAYOUT"
  };
  uint32 length_of_tmgi_contents = 1 [(NAS.F) = { at: 1 msb: 8 bits: 8 lo: 3 hi: 6 length: "R-LENGTH-TMGI-CONTENTS" }];
  bytes mbms_service_id = 2 [(NAS.F) = { at: 2 msb: 8 bits: 24 delegate: "R-DELEGATED-TMGI" source: WIRE }];
  optional bytes mcc_mnc = 3 [(NAS.C) = { at: 5 msb: 8 bits: 24 delegate: "R-DELEGATED-TMGI-MCC-MNC" source: DELEGATED }];
}

message Ipv4ConnectionInformation {
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 6
      value: 0
    }
    layout_rule_id: "R-IPV4-CONNECTION-INFORMATION-LAYOUT"
  };
  bool ipv4_address_present = 1 [(NAS.F) = { at: 1 msb: 1 bits: 1 source: WIRE }];
  bool ipv4_port_range_present = 2 [(NAS.F) = { at: 1 msb: 2 bits: 1 source: WIRE }];
  optional bytes ipv4_address = 3 [(NAS.C) = { bits: 32 source: WIRE }];
  optional uint32 number_of_ipv4_port_ranges = 4 [(NAS.C) = { bits: 8 count: "R-COUNT-NON-3GPP-IPV4-PORT-RANGES" }];
  repeated PortRange ipv4_port_ranges = 5 [(NAS.F) = { layout: "R-NON-3GPP-DEVICE-PORT-RANGE-ELEMENT" counted_by: "number_of_ipv4_port_ranges" }];
}
```

<a id="inherit-nas"></a>
### 4.1.39 继承边界与扁平头部 · 提案

#### 范围与方法

固定 `6b9cfd4` 的[上一轮字段对照](#syntax-nas)。独立 CI 分支使用的九份源文件与该快照一致。按完整所有者与字段号关联。保留名称、类型、原生存在性、oneof 归属、保留范围及声明顺序。仅在消息直接引用 IE 时将类型区间作为值八位组默认值。前缀为已有字段提供选项。两种操作均不插入 PB 字段。联合读取[类型清单](inherit-inventory-v8.csv)、[候选声明](inherit-fields-v8.csv)和[使用位置](inherit-domains-v8.csv)。

461 个所有者包括 58 个消息、177 个 IE 定义、224 个嵌套结构和 2 个辅助类型。全部 1,930 个字段均参与，含 9 个仅存储字段。177 个 IE 类型中，164 个被直接使用，13 个没有直接使用位置。TimeDuration 没有类型区间，不补造默认值。清单中的 `unconditional` 仅表示观察到的直接使用范围均相等，不授予执行权限。

#### 累计书写成本

沿用原口径统计显式字段元数据标量与扩展标记。自 H2 起每条消息计入一次前缀选择。逐字段列不含该公共标记，类型汇总含该标记。注册表及原有类型声明固定。

| 方案 | 数值数 | 本步节省 |
|---|---:|---:|
| 原始来源 | 14,149 | — |
| H0 · 上轮 Slot | 9,574 | 4,575 |
| H1 · 分端点继承 | 8,777 | 797 |
| H2 · 共享前缀 | 7,213 | 1,564 |
| H3 · 内层比特来源 | 6,516 | 697 |

按字段元数据口径，H3 比 H0 节省 31.94%，比原始来源节省 53.95%。包括 6,458 个字段值和 58 个前缀选择。逐字段按标量计，1,351 个变短，577 个相同，2 个变长。[13 行模板](inherit-prefixes-v8.csv)若各存一份，另计 90 个参数及模式值。若每行再计三个签名值及全表三个模板标识，则为 6,648。该敏感性估算排除编译器逻辑、导入及其他公共元数据，不能据此推算运行时内存或编码时间。

H1 覆盖 427 个使用位置。378 处两个端点均一致，46 处为严格子集，三处上端点超过类型上限。49 个差异位置中，12 处仅给下限，29 处仅给上限，8 处同时给两端。854 个端点只需显式保留 57 个。直接使用的类型中，152 个始终一致，12 个存在覆盖。另可设想对 78 个已复用且当前只有一种外框的类型设置默认外框。将 255 个赋值改为 78 个默认值，理论上节省 177 个。建议继续显式写外框。有 18 个类型使用多种外框，20 个类型具有多个不同的非空 IEI。现有位置一致也不能保证新增位置相同。

H2 使用 [37 个 MM、20 个 SM 和一个保护头部](inherit-headers-v8.csv)。这些前缀共 233 个字段，提取前成本为 1,630 个标记及参数。PduSessionModificationRequest 的四个 SM 字段保留 `multiplicity: UNSET`。四个 F 标记和四个参数合计 8。前缀外另外 8 个备用半字节仍由所在消息声明。对各签名第三字段替换字段号，静态检查检出全部 58 个变异。

H3 对无外框且无长度或计数规则的比特字段默认使用 WIRE。保留 DELEGATED 及派生引用上显式给出的来源。去除 699 个重复 WIRE 值。对 ProtocolDescriptionEntry.flags 和其中的 RTP 头扩展信息增加 ABSENT，保持来源元数据缺席。此处 ABSENT 只针对元数据，不决定线缆上是否携带字段。

#### 反例与边界

ABBA 在三个位置均继承 2–255。Authentication Request 使用 LV。Authentication Result 和 Security Mode Command 使用 IEI 为 0x38 的 TLV。EAP 类型范围为 4–1501。22 个位置中，21 个使用 4–1500，RelayAuthenticationRequest 使用 5–1501。RegistrationRequest.additional_guti 将类型范围 1–65535 收紧到 11–11。若直接套用类型，仅此处就多接受 65,534 个标量长度。见 [Authentication Request](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.1) 与 [EAP 定义](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.2)。

逐位置从零枚举到类型上限、使用上限、物理容量三者最大值再加一。固定外框使用自身固定长度。8,376,965 个位置与长度组合在展开后无差异，其中 5,563,501 个通过区间和容量检查。若全部使用类型范围，原始判定有 393,502 处变化。扣除容量限制后，48 个位置多接受 393,499 组，无少接受项。未计结构可达性。存在四处容量冲突。保留[已有的外框限制](#extent-audit)。三个 LV-E 位置各超出 65535 一个单位。另一个 LV 位置 Relay Key Request 与类型同为 21–65536，却超出 255 共 65,281 个单位。[消息表](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34)与[类型 6 的表述](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89)仍需协调。分别记录原区间、载体容量和版本裁决。

<a id="inherit-pb"></a>
#### 已编译示例及证据

在原选项之外导入 [nas_compact.proto](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/nas_compact.proto)。候选在[上一版字段提案](#syntax-pb)上增加一个消息扩展和一个来源枚举成员。示例为展示省去消息策略说明字符串。[CI 输入](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/fields.csv)沿用原外层选项。AuthenticationRequest 从 65 降至 27，RegistrationRequest 从 263 降至 147。公共扁平成员仍可直接访问。

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
  };
  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
  reserved 900 to 999;
}
```

[GitHub Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52549175460) 在 `d6a1651` 上采用 Ubuntu 24.04、protoc 3.21.12、Python 3.12.3 和 protobuf 4.21.12 运行[对照脚本](https://github.com/odango-chan/jiesheng-codec/blob/d6a1651002e0208a88976754b5c379c5eaf9e287/experiments/poc/nas-defaults/compare.py)。检出该提交并配置相同依赖后运行 `/usr/bin/python3 experiments/poc/nas-defaults/compare.py`。失败表示输入、编译、接口或观察结果不一致。脚本在临时目录分别构建两棵树。在独立解释器中比较 461 个模块与类身份、去除选项后的消息形状及 1,930 个字段探针。检查赋值、存在性查询、活动分支、确定性 PB 字节、重新解析与清除。从编译选项重建后，1,930 条规范化字段、427 个位置、489 个普通条件引用及 8 个独立作用域的别名均一致。原始自定义选项描述符有差异。Protobuf 还会合并隐式枚举零和显式 NONE。文本对照单独保留 5 处省略。

反向用例将字段 3 从 uint32 换为含字段 1 的包装结构。取值 1 时 PB 字节从 `18 01` 变为 `1A 02 08 01`。要保留 Python 接口，应保留原标量，仅提取逻辑位宽。

#### 分方向检查

对每个已编译位置测试零、两端点及其相邻值、载体最大值及后一值。解码只使用可表示的长度指示及固定长度。可行时测试完整值区及少一个八位组。编码先检查可表示性再检查范围。解码先观察外框再检查范围及剩余区间。共享半字节在局部单独按一个载体计量。各事件请求一个工作单位及对应八位组。从零至路径开销遍历工作额度。八位组额度取零、各累计费用及其前一值。局部成功后另接成功兄弟及后期父级故障。

3,735 个解码输入和 2,567 个编码输入共 235,380 次比较，事件顺序、首错、保留用量、提交游标及发布结果一致。颠倒预算优先级改变 34,429 个结果。另将[此前 230 个输入](inherit-traces-v8.csv)分别用于展开字段配原规则（B_diff）及重建规则（C_diff）。两组各 21,831 次预算比较均一致。这些有限模型共用计费规则。完整 NAS 执行、具体委托行为及其他平台仍未覆盖。后续存根检查见[写法对照](#surface-nas)。见 [IH-P1–P6](../../verification/formal/formal-verification.zh-CN.md#inherit-proof)。

<a id="surface-nas"></a>
### 4.1.40 三种完整 PB 写法对照 · 提案与有限测试

#### 范围及复现

R 表示固定的 Schema 2.4.0，来源为 ca-schemas `73b5a7c`，使用 Registry v8。保留全部 833 条规则及 [H3 默认值](#inherit-nas)。A、B、C 只改变书写方式。[转换器](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/surfaces.py)生成互相独立的导入树。它以 [H3 声明](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/fields.csv)替换每个字段的选项，保留外围定义。按源文件、所有者和字段号关联，同时核对名称。1,930 行覆盖 458 个非空所有者。加上从描述符枚举的三个空消息，共 461 个类型。436 个带外框声明中有 427 个直接 IE 使用位置。

[CI 运行](https://github.com/odango-chan/jiesheng-codec/actions/runs/52554993514) · [工作流](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/.github/workflows/nas-defaults.yml) · [跳转探针](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/navigate.py) · [字段台账](surface-fields-v8.csv) · [编译诊断](surface-errors-v8.csv)

在验证提交的根目录，使用工作流记录的 Ubuntu 依赖执行以下命令。CI 工件 [`nas-surfaces`](https://github.com/odango-chan/jiesheng-codec/actions/runs/52554993514/artifacts/18159765363) 包含源文件树和存根。过期后可重新生成。各版独立编译。它们为不同的描述符复用了相同选项编号。[语言提案](../../design/schema/language-design.zh-CN.md#surface-author)选择一种写法进入评审。

```sh
P=experiments/poc/nas-defaults
/usr/bin/python3 "$P/surfaces.py" trial
/usr/bin/python3 "$P/navigate.py" trial py
/usr/bin/python3 "$P/navigate.py" trial buf
```

#### 长度和审阅成本

按单行 ASCII 声明计至分号，不含缩进和换行。分位数采用向上取整的秩。带引号的字符串和单词各计一个词元，其余非空白符逐个计数。行宽、重复名称和词元仅为可读性代理指标。未测量人工阅读时间或偏好。源文件字节统计 schema 目录顶层文件，包括变化的选项定义和固定规则，排除目录外不变的导入选项。描述符字节含导入。

| 指标 | A · 聚合 | B · 点路径 | C · 拆分 |
|---|---:|---:|---:|
| 字段字符 | 165,044 | 163,558 | 181,382 |
| 带外框子集 | 42,128 | 39,485 | 42,088 |
| 中位数 / P95 / 最大 | 79 / 153 / 288 | 78 / 153 / 288 | 88 / 173 / 313 |
| 超过 80 / 100 / 120 | 936 / 564 / 298 | 904 / 539 / 293 | 1,155 / 690 / 406 |
| 词元 | 41,594 | 41,502 | 52,474 |
| 字段扩展出现 | 1,699 | 1,699 | 5,056 |
| 多扩展字段 | 0 | 0 | 1,537 |
| 选项定义字节 | 1,691 | 2,830 | 1,771 |
| 源文件字节 | 1,795,879 | 1,795,532 | 1,812,297 |
| 描述符字节 | 1,019,669 | 1,021,759 | 1,023,472 |

相对 A，B 缩短 561 个字段，拉长 297 个。带外框字段节省 2,643 个字符，其余增加 1,157 个。净省 1,486 个字符（0.90%），含选项文件只省 347 字节。C 缩短 495 个，拉长 1,204 个。净增 16,338 个字符（9.90%）。854 个显式位宽中，仅六处只写位宽参数，且全部另带条件角色。保留已有坐标。单凭位宽不能确定共享载体的位置。

<a id="surface-pb"></a>
#### 原消息模块中的完整声明

每段分别替换 `nas_5gmm.proto` 中的同一类型，补充本版的 `import "nas_compact.proto";`。以下原始策略字符串描述旧扩展。为保留迁移证据，实验没有改写。在采用新选项包前，须同步修订策略中的选项引用并迁移反射消费者。单独保留出处。字段相等性排除条款、表号、委托说明、备注和引用字符串。

#### A

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };

  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = { form: V at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
}
```

#### B

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };

  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M).V = { at: 4 msb: 4 bits: 4 }];
  uint32 spare_half_octet_2 = 6 [(NAS.M).V = { min_octets: 1 max_octets: 1 at: 4 msb: 8 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M).LV = {}];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O).TV = { iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O).TLV = { iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O).TLV_E = { iei: 0x78 max_octets: 1500 }];
}
```

#### C

```protobuf
message AuthenticationRequest {
  option (NAS.PREFIX) = MM;
  option (nascodec.v1.nas_message) = {
    name: "AUTHENTICATION REQUEST"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "8.2.1"
    table: "8.2.1.1.1"
    message_type_code: 86
    extended_protocol_discriminator: 126
    direction: "network to UE"
    significance: "dual"
    mandatory_ie_count: 7
    optional_ie_count: 3
    schema_version: "2.4.0"
    field_number_policy: "stable ABI namespace; field numbers are not IEIs"
    mandatory_header_presence_policy: "The mandatory header fields are plain proto3 scalars or enums with implicit presence (no has_presence). A 5GS NAS header field is always present on the wire, so there is no absent-versus-default distinction at message level. A codec consumer must encode all header fields from their (nascodec.v1.nas) metadata and must never use ProtoBuf presence or the proto3 default value to decide whether to emit them."
  };

  ExtendedProtocolDiscriminator extended_protocol_discriminator = 1;
  SecurityHeaderType security_header_type = 2;
  uint32 spare_half_octet = 3;
  Nas5gmmMessageType message_type = 4;
  NasKeySetIdentifier ng_ksi = 5 [(NAS.M) = V, (NAS.AT) = 4, (NAS.MSB) = 4, (NAS.BITS) = 4];
  uint32 spare_half_octet_2 = 6 [(NAS.M) = V, (NAS.MIN_OCTETS) = 1, (NAS.MAX_OCTETS) = 1, (NAS.AT) = 4, (NAS.MSB) = 8, (NAS.BITS) = 4, (NAS.ROLE) = SPARE, (NAS.SOURCE) = WIRE];
  Abba abba = 7 [(NAS.M) = LV];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = TV, (NAS.IEI) = 0x21];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = TLV, (NAS.IEI) = 0x20];
  optional EapMessage eap_message = 10 [(NAS.O) = TLV_E, (NAS.IEI) = 0x78, (NAS.MAX_OCTETS) = 1500];
}
```

#### 诊断与决定取舍的反例

每个文件只施加一项变异，另设合法对照。记录变异行的首条诊断。三版各拒绝 8 项，样例共 13 项。共同拒绝七项，包括未知宿主类型、零字段号、未知扩展、错误格式、未知属性、非数字标识及重复标识。共同放行四项，包括缺标识、标识 256、双角色及零位宽，均须另查。A 和 C 拒绝格式重复。B 的 Body 无标识属性，因而拒绝在 LV 上写标识。[39 行记录](surface-errors-v8.csv)保留状态和列号。

```protobuf
uint32 test = 1 [(NAS.O).TLV = { iei: 33 }, (NAS.O).TV = { iei: 33 }];
```

protoc 3.21.12 接受此声明。Python `WhichOneof("kind")` 只返回 TV。归一化对象无法证明来源只选了一种格式。合并前要检查原始赋值。问题发生在选项载体，值层仍可使用 ASN.1 CHOICE。对未知属性、非数字标识和重复标识，A 均指向第 28 列，B 均指向第 32 列，C 分别指向第 33、45、49 列。列号仅对应精确的单行样例。C 可以更细地定位选项，代价是重复限定名。

#### 生成类访问和 IDE 跳转

在 Ubuntu 24.04 使用 protoc 3.21.12 的 `--python_out` 与 `--pyi_out`，配合 Python 3.12.3 和 protobuf 4.21.12。各导入闭包在独立解释器运行。核对 461 个类身份及去除选项的消息描述符。逐字段检查编号、存在性行为、分组、赋值、确定性序列化、解析和清除。每版 1,930 个探针均与 R 一致。五份生成存根模块中，全部 501 个类定义的语法树跨版相同，其中包括消息集合之外的生成类。导入和扩展辅助类可以不同。

通过标准输入输出调用 `textDocument/definition`。在 R、A、B、C 中，Pyright 1.1.405 各将 461 个类和 1,929 个直接字段定位到预期存根文件、行号和符号。例外在转换前就存在。FiveGsRegistrationType 的字段 2 名为 `for`。Python 拒绝 `x.for`，存根中也没有该注解成员。测试使用 `setattr`，并经下列类型化函数读取假值和真值。每棵树另有一次请求命中该函数。保留公共字段名称。

```python
from nas_5gmm_ies_pb2 import FiveGsRegistrationType

def get_for(x: FiveGsRegistrationType) -> bool:
    return getattr(x, "for")
```

Buf 1.76.0 命中下表所测 PB 引用。要求目标文件正确，且目标起点匹配预期符号。类型引用另核对定义行。扩展包括 58 个前缀。参数探针统计小写名称，A 包含 form。C 的属性名属于扩展。格式探针覆盖实际外框值，排除 INNER。各项为独立服务器请求。未测试 Python 引用直接跳到 proto 文件、编辑器界面、补全质量或其他操作系统。

| 命中数 / 请求数 | A | B | C |
|---|---:|---:|---:|
| IE 类型 | 427/427 | 427/427 | 427/427 |
| 其他消息类型 | 310/310 | 310/310 | 310/310 |
| 扩展 | 1,757/1,757 | 1,757/1,757 | 5,114/5,114 |
| 参数 | 4,759/4,759 | 4,323/4,323 | — |
| 外框 | 436/436 | 436/436 | 436/436 |

#### 跨语言边界及取舍

[生成类消费程序](https://github.com/odango-chan/jiesheng-codec/blob/e587e811d637addc7da4f1ddac667de03936a502/experiments/poc/nas-defaults/consumers.py)使用 javac 17 和 g++ 13 编译，后者采用 C++17 模式。R、A、B、C 中两种语言均解析全部 461 个生成类型。每种语言读取 Python 基线的 1,930 个单字段向量，按编号及名称找到目标字段，核对存在性或列表大小，并重新序列化为相同 PB 字节。唯一的 Python 空字节探针给 `PayloadContainerEventNotificationIndicator.type_of_event_notification_indicator` 赋零。该枚举保留 1 到 255。仅在跨语言向量中代入 1，观察未知枚举值传递。此值不得作为合法 NAS 见证。测试覆盖 PB 消息互操作。扩展反射、JSON、应用二进制、NAS 线缆字节、Rust 和 Go 均需单独证据。

各版均恢复相同的规范化字段元数据、427 个位置投影、489 个普通条件引用及八个别名。每版在[同一局部模型](#inherit-pb)中比较 3,735 个 Decode 输入、2,567 个 Encode 输入和 235,380 个预算切点，无差异。颠倒优先级使 34,429 个结果变化。不新增执行权限。保留四处长度冲突、委托边界、不完整规则和外部语义条件。字段投影共用重建函数。完整 NAS 引擎验证和[证明](../../verification/formal/formal-verification.zh-CN.md#surface-proof)仍待完成。

推荐 A。沿用 H3 写法，每个带注解字段只写一个聚合选项，聚合内部格式重复可直接定位，候选描述符也最小。跨聚合的歧义赋值仍需源码检查。B 需具备合并前检查并证实编辑收益后再考虑。C 便于独立属性诊断，多参数位置扩张明显，暂不建议全量采用。此取舍不授权迁移。

<a id="bit-nas"></a>
### 4.1.41 NAS 静态位分配 · 提案与有限测试

R 是固定的 Schema 2.4.0，来源为 ca-schemas `73b5a7c`，使用 Registry v8。A 为采用 H3 默认值的[聚合候选](#surface-nas)。P 增加[类型默认值和显式启用的排位](../../design/schema/language-design.zh-CN.md#bit-author)。三版保留 833 条规则及原存储声明。位清单以 A 为起点，排除前缀已提供的头部坐标。固定区域单独计量。

#### 清单及成本

[854 条字段](bit-fields-v8.csv)涉及 [295 个所有者](bit-types-v8.csv)。其中 813 处给出全部三项参数，28 处给出八位组和位宽，13 处在三项中仅给位宽。841 个锚定字段中，832 个使用局部基点，九个使用相对尾区。保留尾区基点。不得擅自把未定位字段放到第一八位组。

| 参数 | A | 推导 | P 显式保留 |
|---|---:|---:|---:|
| bits | 854 | 362 | 492 |
| at | 841 | 326 | 515 |
| msb | 813 | 617 | 196 |
| 合计 | 2,508 | 1,305 | 1,203 |

MSB 的 326 个预测中有 45 个在第 8 位。另有 291 个锚点默认取第 8 位。等价地，先去掉 336 个显式的 8，再去掉 281 个非 8 预测值。原先省略的 41 个 MSB 不计作节省。P 保留的显式位置还包含可推导但精简成本更高的情况。此表只描述该候选，未证明最小性。

| 1,930 个字段的累计步骤 | 字符 | 本步节省 |
|---|---:|---:|
| A | 165,044 | — |
| Boolean 默认值 | 162,148 | 2,896 |
| 再应用 MSB 默认值 | 159,796 | 2,352 |
| P 仅字段 | 153,101 | 6,695 |
| P 加 55 条方向声明 | 154,425 | −1,324 |

沿用上一轮单行口径。净省 10,619 个字符（6.43%）。701 个字段缩短，1,229 个不变，无字段变长。超过 100 字符的字段行由 564 减到 548。P95 从 153 降到 150。含选项定义和固定规则，顶层源文件字节由 1,795,879 降至 1,785,546。含导入的 DescriptorSet 从 1,019,669 降至 1,016,398 字节。这些数字不估算运行时内存或吞吐。

三项参数本身减少 52.03%。计入方向选择后剩 1,258 项。较宽的 [H3 口径](#inherit-nas)还计入扩展标记。移除 1,305 项赋值和 166 个空 F 标记，增加 55 个方向选择，保留 58 个前缀。合计由 6,516 降至 5,100（−21.73%）。该口径排除共享选项库。

<a id="bit-enums"></a>
#### 位宽取舍

本快照中 362 个 Boolean 字段均占一位。保留原生可选性及全部存在性角色。显式保留 293 个 uint32、五个 uint64、66 个 bytes、24 个嵌套值和 104 个枚举字段的位宽。163 个具有显式上界的整数字段中，129 个与最小正位宽相同，34 个使用更宽的载体。受限的值仍可占据较大槽位。

[枚举台账](bit-enums-v8.csv)记录 93 个枚举类型的命名码与保留区间。用至少一位的二进制长度比较。仅用最大命名码时，54 处相同，50 处被缩窄。加入 PB 保留区间端点后，82 处相同，仍有 22 处被缩窄。QosFlowParameterIdentifier 最大命名码为 7，载体为 8 位。改成 3 位读取会破坏相邻字段定位。PB 命名码可能含占位值。保留号保护 Schema 编号空间。两者都不能定义 NAS 合法发送域或未知码处置。保留原有映射及接收策略。

<a id="bit-carriers"></a>
#### 顺序、共享载体及固定位

检查全部非空所有者。在有位声明的 295 个所有者中，依次排除 13 个含外框、28 个有真实选择组、119 个有规则或位置依赖的所有者。剩余 135 个包含 454 个字段。直接累加位宽且不重置时，HIGH 错置 361 个字段，LOW 错置 80 个，包含放不下的槽位。有 13 个所有者在两个方向下均无法完整恢复。对每个合格所有者比较显式、LOW 和 HIGH 三种成本，计入方向声明及保留锚点。同成本优先显式，其次 LOW。按[受检排位算法](../../design/schema/encoding-rules.zh-CN.md#bit-encoding)重建。

51 个所有者选择 LOW（推导 315 项，共 328 项），四个选择 HIGH（推导 11 项，共 15 项）。其余 80 个合格所有者保留显式坐标。剩余 515 个八位组位置中，387 个位于排除的所有者，111 个位于未选择排位的合格所有者，17 个用于重置已选所有者中的坐标。不推导可选性。下列完整声明保留原 IE 和固定区域。第 8 位仍显式固定为零。

```protobuf
message FiveGsRegistrationResult {
  option (NAS.PACK) = LOW;
  option (nascodec.v1.nas_ie) = {
    name: "5GS registration result"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.6"
    table: "9.11.3.6.1"
    value_min_octets: 1
    value_max_octets: 1
    repetition: NAS_IE_REPETITION_NOT_REPEATED
  };
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 1
      bit_msb: 8
      bit_width: 1
      value: 0
      spec_ref: "TS 24.501 9.11.3.6"
      notes: "spare/fixed bits: Spare"
    }
  };
  FiveGsRegistrationResultValue five_gs_registration_result_value = 1 [(NAS.F) = { bits: 3 }];
  bool sms_allowed = 2;
  bool nssaa_performed = 3;
  bool emergency_registered = 4;
  bool disaster_roaming_registration_result_value = 5;
}
```

[配对台账](bit-pairs-v8.csv)在相同局部基点比较掩码。共享八位组的 1,289 对中，1,034 对字段不重叠，214 对字段与固定区不重叠，两对固定区不重叠。其余 39 对存在位重叠，涉及六个所有者的 24 个字段。FiveGsMobileIdentity 占 32 对，SorTransparentContainer 占三对，UeParametersUpdateTransparentContainer、PeipsAssistanceInformationTypeParameter、N3iwfIdentifier 和 LpWuspsAssistanceInformationType 各一对。各对使用相同选择器，在原双向守卫下对应不相交的数值集合。536 次配对与码值检查中没有同时匹配。这里只检查局部互斥，未分配码仍需独立处置。保留选择器及显式定位。

[250 个固定区域](bit-fixed-v8.csv)全部显式保留。其中 248 个规定零。ExtendedProtocolConfigurationOptions 指定 1，EcsMcc 指定 15。名称含 spare 或 reserved 的 19 个字段另作检索线索。名称不能决定填充值或接收处置。841 个锚定位置中有 143 个跨八位组，其中 136 个为整八位组宽度，七个宽度不是八的倍数。SnssaiLocationValidityNrCgi 中的 36 位 nr_cell_id 是 P 唯一自动定位起点的跨界字段。空洞后的锚点仍保留。20 位流标签和 12 位 VLAN 标识保留 MSB 4。不得把相对尾区当成绝对位置重叠。

<a id="bit-tests"></a>
#### 工具链、执行切片与边界

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52557244243) · [源文件树及存根](https://github.com/odango-chan/jiesheng-codec/actions/runs/52557244243/artifacts/18158708491) · [候选行](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/packed.csv) · [描述符解析](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/packed.py) · [独立重建](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/rebuild_bits.py) · [掩码测试](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/bit_vectors.py) · [跳转](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/experiments/poc/nas-defaults/navigate.py)

[工作流](https://github.com/odango-chan/jiesheng-codec/blob/989bdcee45d43efd75b395bddad9e54ed62a2110/.github/workflows/nas-defaults.yml)在 Ubuntu 24.04 上执行，使用 protoc 3.21.12、Python 3.12.3、protobuf 4.21.12、Pyright 1.1.405 和 Buf 1.76.0。独立实现按八位组及剩余位数从 A 重新生成全部 1,930 条 P 声明。排位解析器只使用编译后的描述符，无需查阅原坐标。对照沿用基线对出处字符串的排除范围。

* 第一次位置对照发现五处差异。RegistrationRequest、DeregistrationRequestUeOriginating、ServiceRequest、ControlPlaneServiceRequest 和 PduSessionEstablishmentAccept 把缺席 MSB 读成零。在投影前恢复 Profile 默认值后，P 重建元数据有 28 处来源存在性差异，均为原本有八位组但未声明 MSB。台账保留原写法。有效字段及 427 个位置均一致，含 489 个条件引用及八个别名。原始自定义选项有差异。
* R、A、P 的 461 个类身份、消息形状、1,930 个字段探针和 501 个存根类语法树一致。对 A 和 P，Pyright 各命中 461 个类、1,929 个直接字段和原有 `for` 访问函数。Buf 在 P 命中 427 个 IE 类型、310 个其他消息引用、1,646 个扩展引用、3,454 个参数名、436 个格式及全部 55 个排位选择。这里使用语言服务器请求。前轮 Java 和 C++ 测试覆盖 A，本轮未对 P 重跑。

* 在 55 个选中所有者内，针对 111 个可选或条件位置，分别使用全部存在、可选项全缺席和单项缺席模式。在 170 个去重的所有者与模式组合中检查 1,609 个边界。此处检验静态占位，含协议域外模式。缺席不能移动后继槽位。
* 对 841 个锚点和 250 个固定区域，比较逐位掩码及按八位组分片。给 13 个未定位位宽提供模拟起点 1、2、17。比较 474,880 个提取样例、14,968 个写入样例、64,000 个固定字节比较和 320,000 个配对字节合并。每次提取遍历一个字节的全部取值，其他字节置零。写入采用边缘值及四种背景字节。动态入口授权不在此项测试内。

* 沿用[局部计费模型](#inherit-pb)，每项检查或动作耗一个工作单位，每个新取得的载体耗一个字节。测试每次取得载体前截断、成功、父级后期失败和 Encode 溢出。另加两个互不相交掩码的续行。4,115 条 Decode 路径和 5,245 条 Encode 路径加配对续行，共 372,805 个预算切点，局部首错、用量、游标及发布一致。颠倒优先级改变 18,392 个结果。对共享载体重复扣费改变 2,500 个定向结果。强制取第 8 位改变 509 个受测掩码。另对 427 个外框比较 235,380 个切点，结果一致。两侧共用事件观察器。这些有限检查未覆盖完整 NAS 引擎、全部错误组合或机器证明。跟踪 [BT-P1–P6](../../verification/formal/formal-verification.zh-CN.md#bit-proof)。

<a id="scalar-nas"></a>
### 4.1.42 公共选项与存在性推导 · 提案 / 有限测试

R 为 ca-schemas `73b5a7c`、Schema 2.4.0、Registry v8。P 为[紧排基线](#bit-nas)。[U](../../design/schema/language-design.zh-CN.md#scalar-author) 将字段信息移入公共选项并恢复空角色。S 再试用局部八位组参数。[规则语言研究](#syntax-nas)单独计量。全部 833 条规则原样保留。本次比较不引入争议协议关系的修正。

#### 总体与精简量

[461 个所有者](scalar-types-v8.csv)包括 58 个消息、177 个 IE 与 226 个辅助类型。保留 3 个空定义。[1,930 对字段](scalar-fields-v8.csv)含 737 个消息引用，其中 94 个为 repeated，另有 258 个枚举字段、386 个 uint32、5 个 uint64、362 个 bool、181 个 bytes 及 1 个 string。保留 35 个真实 oneof 组。比较全部 427 个直接 IE 使用位置。

| 步骤 | 字段字符 | 含 PACK | 顶层 proto 字节 | 含导入的描述符字节 |
|---|---:|---:|---:|---:|
| P | 153,101 | 154,425 | 1,785,546 | 1,016,398 |
| 仅省略空角色 | 151,331 | 152,655 | — | — |
| 再将公共信息统一改用 WIRE | 150,987 | 152,311 | — | — |
| U 加入 BITS | 150,607 | 151,931 | 1,783,477 | 1,016,038 |
| S 再换算八位组 | 150,576 | 151,900 | 1,783,474 | 1,016,065 |

每字段取一行，不含缩进、注释和换行。55 条 PACK 合计 1,324 个字符，按固定项另加。未变的前缀和类型选项只计入源文件字节口径。中间两行只量文本。U 缩短 462 个字段，涉及 177 个所有者。其余 1,468 个不变。节省 1,770 + 344 + 380 = 2,494 字符，含 PACK 减少 1.62%。超过 80、100、120 字符的字段从 891、548、268 个变为 880、544、268 个。P95 仍为 150。长规则标识仍在。

800 个 F 聚合中有 344 个转为公共语法。WIRE 覆盖 306 个字段，其中 73 个 bool、113 个 uint32、2 个 uint64、82 个枚举、32 个 bytes、4 个嵌套窗口。BITS 覆盖 38 个位宽，其中 23 个 uint32、1 个 uint64、14 个枚举。嵌套窗口承载 RemoteUePortRange，保留子布局。185 对界限中有 170 对约束无符号字段，15 对属于 bytes。保留单位。只有 57 对移入 WIRE。

剩余 456 个 F 字段按声明中首个非公共属性互斥归类。布局 93、委托 105、长度 75、计数 23、尾部 12、选择器或编码或来源域 76、值来源 66、重数 4、仅解码 1、外层宽度 1。分组避免重复计数。此数是当前方案的上界，尚未证明语法最小性。

U 留下 515 个裸字段、344 个公共选项与 1,071 个 NAS 字段选项，其中 76 个 M、370 个 O、169 个 C、456 个 F。NAS 出现次数从 1,533 降至 1,071。所有带选项字段从 1,533 降至 1,415。字段扩展名从 4 个增至 6 个。另保留 2 个消息选项和 5 个原有外层选项名。全部 [29 个属性名](scalar-params-v8.csv)仍在使用，其中 5 个共享。按字段扩展、聚合属性、PREFIX、PACK 各计一次，P = 1,533 + 3,454 + 58 + 55 = 5,100，U = 1,415 + 2,625 + 791 + 58 + 55 = 4,944。若另计 38 个 BITS 直接取值则为 4,982。位宽事实仍完整保留。

#### 精简停止点

66 个带显式位宽的 bytes 字段中，[32 个替换项](scalar-sizes-v8.csv)均需锚点。其余 32 个带委托或选择，2 个只带 C 和位宽。S 将 N3iwfIpv4v6Address.ipv4_address 的 `at: 1 bits: 32` 改写成 `at: 1 size: 4`。相对 U 仅省 31 个字段字符和 3 个源文件字节，描述符增加 27 字节。FiveGsmCapability.spare_octets 从第 4 个八位组起占 80 位，父区允许 1 至 13 个八位组。把容量当作必有的 10 个八位组会排除短形。建议采用 U。

[118 个空角色](scalar-roles-v8.csv)各占 15 字符。579 个原生 optional 中，478 个 O、99 个 C、2 个 M。全部猜作 O 会错分 101 个。489 个目标绑定中，179 个 C、285 个 O、25 个 F。全部猜作 C 会错分 310 个。RemoteUeContext 的字段 5 和 6 也有普通消息存在性，但没有 optional 标签。

* 按 [U 准入规则](../../design/schema/compilation-design.zh-CN.md#ld-scalar)，在 FiveGmmCapability 恢复 72 个 O，在 FiveGsNetworkFeatureSupport 恢复 20 个，在 UeSecurityCapability 恢复 16 个。例如 `optional bool eea7 = 17;` 仍能区分显式假与缺席。
* 在 Non3gppDelayBudgetEntry 恢复 1 个 C，在 ReceivedMbsInformation 恢复 3 个，在 EcsAddress 恢复 6 个。ECS 包含有争议的指示关系。修改该关系时恢复显式角色并重新准入。复现 v8 不能裁决协议争议。

以下完整类型沿用编译模块的导入、同级类型和注册表。AMF 集合标识跨八位组。末尾包过滤器字段由 `R-NON-3GPP-DELAY-BUDGET-PACKET-FILTERS` 提供守卫。前面的计数和元素声明仍保留关联。

```protobuf
message FiveGsGutiIdentity {
  option (NAS.PACK) = LOW;
  uint32 mcc_digit_1 = 1 [(BITS) = 4];
  uint32 mcc_digit_2 = 2 [(BITS) = 4];
  uint32 mcc_digit_3 = 3 [(BITS) = 4];
  uint32 mnc_digit_3 = 4 [(BITS) = 4];
  uint32 mnc_digit_1 = 5 [(BITS) = 4];
  uint32 mnc_digit_2 = 6 [(BITS) = 4];
  uint32 amf_region_id = 7 [(BITS) = 8];
  uint32 amf_set_id = 8 [(WIRE) = { at: 5 bits: 10 }];
  uint32 amf_pointer = 9 [(WIRE) = { at: 6 msb: 6 bits: 6 }];
  uint32 five_g_tmsi = 10 [(WIRE) = { at: 7 bits: 32 }];
  reserved 11 to 30;
}

message Non3gppDelayBudgetEntry {
  option (nascodec.v1.nas_wire) = {
    fixed_bit_regions {
      bit_octet: 3
      bit_msb: 8
      bit_width: 6
      value: 0
      spec_ref: "TS 24.501 figure 9.11.4.37.2"
      notes: "bits 8..3 of the flag octet are spare and coded as zero"
    }
  };
  uint32 non_3gpp_delay_budget_value = 1 [(WIRE) = { at: 1 bits: 16 }];
  bool packet_filter_present = 2 [(WIRE) = { at: 3 msb: 1 }];
  bool qfi_present = 3 [(WIRE) = { at: 3 msb: 2 }];
  optional uint32 number_of_qfis = 4 [(NAS.C) = { bits: 8 count: "R-COUNT-DELAY-BUDGET-QFIS" }];
  repeated QosFlowIdentifierValue qfis = 5 [(NAS.F) = { layout: "R-NON-3GPP-DELAY-BUDGET-QFI-ELEMENT" counted_by: "number_of_qfis" }];
  optional PacketFilterList packet_filters = 6;
}
```

<a id="scalar-tests"></a>
#### 复现与边界

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52560270367) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52560270367/artifacts/18159299673) · [工作流](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/.github/workflows/nas-defaults.yml) · [WIRE / BITS](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/nas_scalar.proto) · [R / P / U / S](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/scalars.py) · [SIZE / O / C](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/size_probe.py) · [掩码](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/scalar_vectors.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/9313e4120ecc4f8e15dca83d61d310061477fcb5/experiments/poc/nas-defaults/navigate.py)

工作流以 protoc 3.21.12 隔离编译四棵源码树。比较 Python 生成的 461 个类身份、1,930 个字段探针及 501 个存根顶层类 AST。规范化元数据与 IE 使用位置均和 R 一致。重建后 28 处原始 MSB 差异继承自 P。锚点省略最高位时默认为 8。等价范围排除原始选项、注释与描述符序列化结果。编译后的规则文件描述符逐字节一致。

Pyright 1.1.405 在 P、U、S 各命中 461 个类与 1,929 个直接字段。`FiveGsRegistrationType.for` 与 Python 关键字冲突，需辅助入口。Buf 1.76.0 在 U、S 各命中 344 个公共选项、791 个公共属性、1,184 个 NAS 扩展、2,625 个 NAS 属性、427 个 IE 引用、310 个其他消息引用、436 个外框与 55 个 PACK 值。实测使用语言服务器定义请求。未测试图形界面或 Python 直达 proto。

* 独立 SIZE 样例接纳显式单位的 4 个八位组、4 个成员、9 位（占 2 字节）和 0 个八位组。语义检查拒绝整数 SIZE、列表按八位组限制和缺失单位。PB 接受短 token，须另行检查约束。另拒绝 8 个角色和 6 个宽度或单位变异。
* 在 U 中通过 PB 往返 324 个 Boolean 存在状态及 20 个消息状态。检查 80 个抽象守卫组合，拒绝 40 个证据丢失变异。分别从编译后的注册表读取目标谓词。枚举 PRESENT 和数值操作数的整个位宽域，含保留码。10 个守卫共 908 组赋值，其中 126 组为真。两个方向与两种存在状态产生 3,632 个局部判定，结果一致。删除关系会多放行 1,816 个组合。组合中可能有不可达项，不能当作合法报文数。

U 和 S 分别复现 P 的位台账。重跑[掩码实验](#bit-tests)，各比较 474,880 个提取和 14,968 个写入。372,805 个局部预算截点与 235,380 个外框截点的观察结果一致。反转优先级改变 18,392 个局部结果。重复扣费改变 2,500 个定向结果。检查共用观察器，覆盖模型内局部消费、首错与发布。完整引擎等价、畸形报文组合、运行时精化及 [SC-P1–P6](../../verification/formal/formal-verification.zh-CN.md#scalar-proof) 仍待验证。

<a id="rel-nas"></a>
### 4.1.43 规则目标、对象集及剩余 F · 提案 / 有限测试

固定 ca-schemas `73b5a7c`、Schema 2.4.0 与 Registry v8，保留 833 条规则。以 [U](#scalar-nas) 为基线，转换范围限定为 [456 个 F 位置](rel-fields-v8.csv)。[V](../../design/schema/language-design.zh-CN.md#rel-author) 的其余 1,474 个声明保持不变。编译全部 461 个所有者、1,930 个字段及 427 个 IE 使用位置。迁移 CSV 提供候选文本。解析器从已编译描述符及注册表恢复事实。

#### 关联审计

[383 次出现](rel-links-v8.csv)分别统计 layout、delegate、length、width、count、counted_by、tail 和 check。其中 338 次在 F，45 次在 M/C/O。本实验保持后者显式。F 投影恢复 209 个规则标识和 22 个同级字段名。保留 107 个显式关联。条件引用仍按原反向索引处理。

| F 属性 | U | 推导 | V 显式 | 依据 |
|---|---:|---:|---:|---|
| layout | 93 | 92 | 1 | 重复消息的唯一元素布局 |
| length | 75 | 75 | 0 | 长度目标 |
| width | 1 | 1 | 0 | 派生规则内的关联 |
| count | 23 | 23 | 0 | 计数目标 |
| tail | 17 | 17 | 0 | 放置段成员 |
| check | 1 | 1 | 0 | 一致性规则成员 |
| counted_by | 22 | 22 | 0 | 同一所有者的主列表 |
| delegate | 106 | 0 | 106 | 委托内容不含反向字段键 |

205 个布局定义的元素类型键各不相同。单值引用无法充分证明应绑定布局。ReceivedMbsInformation.tmgi 指定布局，MulticastMbsSessionInformation.tmgi 在 CHOICE 下使用同一类型却无该关联。保留单值例外。F 中无固定位宽的委托 bytes 共 68 个，其中 57 个默认 DELEGATED，11 个保留 WIRE。这是版本化的来源约定。只有规则标识无法证明来源。Non3gppDevice.length_of_non_3gpp_device_identifier 虽有派生关系，仍须保留显式线缆来源。

[110 条边界记录](rel-extents-v8.csv)包括 82 个长度。其中 68 个默认测量后续八位组，14 个测量具名值。保留依操作而定的常量及全部 3 处宽度关联。28 条计数规则中，22 个主列表有同级别名，另有 5 个同所有者主列表无别名。这些位置写 `local_counter: false`。剩余的 QoS Rule 跨层进入 PacketFilterList，也可能改数 PacketFilterIdentifiers 或取零。按位置就近绑定会丢失这些分支。

#### CHOICE 与剩余语法

[35 个真实组](rel-choices-v8.csv)共 154 个分支。其中 25 个条件组的 77 个分支保留显式存在性声明。其余 10 组的 77 个分支采用 SELECT。57 个显式码中，52 个使用 CASE，5 个随其他属性留在 F 内。N3qaiParameter 从单值 IN 守卫取得 15 个键。各组合计保留 5 个兜底成员号。不能将所有无显式码成员都当作兜底。[逐组码域](rel-domains-v8.csv)区分无映射与兜底。接收策略独立处理。

| 指标 | U | V |
|---|---:|---:|
| NAS.F | 456 | 230 |
| WIRE | 306 | 408 |
| NAS.CASE | 0 | 52 |
| 裸字段 | 515 | 587 |
| 带选项字段 | 1,415 | 1,343 |
| 字段字符 | 150,607 | 131,781 |
| PACK 与 SELECT 字符 | 1,324 | 2,674 |
| 可比总计 | 151,931 | 134,455 |
| 顶层 proto 字节 | 1,783,477 | 1,766,505 |
| 含导入描述符字节 | 1,016,038 | 1,007,377 |
| 字段长度 P95 | 150 | 123 |
| 超过 120 字符的字段 | 268 | 115 |

声明按单行统计，不含缩进、注释及换行。计入 55 条 PACK 及新增的全部 10 条 SELECT。未变的前缀和选项库仅进入源文件字节口径。共涉及 192 个所有者，335 个字段缩短，F 中另有 121 个位置原样保留。没有字段变长。净减少 18,826 − 1,350 = 17,476 字符。占总体的 11.50%，占原有 52,101 个 F 字符的 33.54%。其中 CHOICE 净省 6,154 字符。若用 F 的 code 聚合取代 CASE，按文本替换会增加 364 字符。

剩余 230 个 F 按以下顺序取首个匹配用途。委托 106、单值布局 1、重数 37、关闭别名 5、顺序 2、组合编码 4、仅解码 1、外层宽度 1、其余来源 73。F 减少量包含 102 个转至 WIRE 和 52 个转至 CASE。真正消失的字段注解为 72 个。语法增加了组选项、字段选项和同级计数覆盖。没有可靠清单的模块保留 U。

<a id="rel-tests"></a>
#### 复现和证据边界

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52565647718) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52565647718/artifacts/18163346924) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/.github/workflows/nas-defaults.yml) · [SELECT / CASE](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/select.inc) · [R / P / U / V](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relations.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relation_lsp.py) · [QoS / CHOICE / COUNT](https://github.com/odango-chan/jiesheng-codec/blob/4c6725708f6811d9a40039e431332accd123bb33/experiments/poc/nas-defaults/relation_vectors.py)

* 以 protoc 3.21.12、Python 3.12.3、protobuf 4.21.12 隔离编译四棵树。对照 R，461 个类身份、1,930 个字段探针、501 个存根类 AST、规范化元数据和 IE 使用位置一致。结构比较剥离字段与消息选项，另仅去除 10 个 SELECT 注解，确认无其他组选项字节残留。规范化前保留既有 28 个默认 MSB 差异。序列化规则文件描述符保持一致。
* Pyright 1.1.405 在 U 和 V 各命中 461 个类、1,929 个直接字段和 1 个关键字 `for` 的辅助入口。Buf 1.76.0 在 V 命中 1,020 个 NAS 扩展、1,771 个 NAS 字段属性、27 个精确指向 Selection 定义的组属性、446 个公共选项、1,168 个公共属性、427 个 IE 类型、310 个其他消息引用、436 个外框和 55 个 PACK 值。未证实字符串内容或隐式规则关联支持原生定义跳转。这些关联可查台账。未测图形界面。

* 逐行查找与索引查找对照，枚举含保留值在内的 66,834 个码值。匹配 72 个已知行、66,503 个兜底投影和 259 个无映射项。Encode 比较 278,072 对键与成员的兼容性。误用 PB 字段号改变 111 个判定。拒绝 10 个重复键对照。以上统计结构组合，含不可达状态。
* 在 128 条默认或操作路径及 36 个宽度组合上对照显式与索引目标。每方向检查 1,719 个局部场景及合计 34,380 个预算截点。共用事件观察器，每动作计一个工作单位，非空长度暂存另设一个模拟单位。父容量按被测单位计算。此处为有界诊断模型。220 个缺失或重复目标对照检验清单比较与索引唯一性。

* 独立构造覆盖全部 256 个标识的 QoS Flow Parameter 字节及 Encode 输入。比较 1,039 次解码与 1,039 次编码，包含未知项的不透明内容。检查 66,151 个截断前缀、292 个短子窗口、1,039 个给定长度冲突和 747 个溢出尝试。后置哨兵须留在已消费值之外。本切片不裁定操作合法性、方向策略或接收处置。
* 重跑[掩码与外框检查](#bit-tests)，每套候选覆盖 474,880 次提取、14,968 次写入、372,805 个局部截点和 235,380 个外框截点。受测观察结果均一致。完整执行、畸形输入组合和独立资源精化仍按 [RL-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rel-proof) 跟踪。

<a id="field-nas"></a>
### 4.1.44 W · 取消 NAS.F 的代价和证据 · 提案 / 有限测试

固定 [NAS 2.4.0](../../../examples/README.md)（ca-schemas `73b5a7c`，Registry v8）。R 为原始快照。[V](#rel-nas) 是上轮候选。[W](../../design/schema/language-design.zh-CN.md#field-author) 删除扩展定义和所有引用。只改写 177 个所有者的 [230 个字段](field-options-v8.csv)。其余 1,700 个字段声明原样保留。所有版本保留 833 条规则。矩阵按主用途互斥分类。一个位置可有多个属性。

| 类别 | 字段 | 改为裸字段 | 字段净省字符 |
|---|---:|---:|---:|
| 委托 | 106 | 0 | 1,141 |
| 普通来源 | 73 | 58 | 1,871 |
| 活动列表 | 33 | 0 | 726 |
| 消息前缀 | 4 | 4 | 144 |
| 关闭别名 | 5 | 0 | 35 |
| 组合分支 | 4 | 0 | -16 |
| 顺序 | 2 | 0 | 14 |
| 单值布局 | 1 | 0 | 7 |
| 仅解码 | 1 | 0 | 7 |
| 外层位宽 | 1 | 0 | -7 |
| 合计 | 230 | 62 | 3,922 |

#### 声明成本

* 230 个字段中，213 个缩短，17 个变长。62 个不再带字段选项。168 个仍有 222 次选项使用，含 98 次 BIND、56 次 WIRE、33 次 MIN_ITEMS、20 次 SOURCE 和 15 次其他选项。全量裸字段由 587 增至 649，带选项字段由 1,343 降至 1,281。移除 1 个扩展定义，新增 8 个字段扩展和 3 个消息扩展。扩展种类净增 10。
* 按 V 的单行口径，字段字符由 131,781 降至 127,859。PACK 与 SELECT 合计 2,674。新增 4 条所属类型声明，共 198 字符。可比总量从 134,455 降至 130,731，净省 3,724（2.77%）。相对 U 的 151,931 节省 13.95%。P95 仍为 123，超过 120 字符的字段由 115 降至 112。
* 计入选项库的顶层 proto 字节由 1,766,505 降至 1,763,357。含导入的描述符由 1,007,377 降至 1,007,131 字节。若只追求文件大小，收益有限。W 的评审重点是能否清楚表达独立属性。暂不冻结扩展编号或直接替换快照。

#### 委托与值来源

[全量委托](delegated-structure-inventory.md)有 123 次引用，涉及 115 条规则。另 17 次位于 M/C/O，沿用 V。F 内 106 次引用对应 100 条规则。59 次按长度定界，41 次固定，4 次使用唯一余区，2 次边界不完整。后两项是 SOR 形状描述与未知包过滤器组件。保持 INCOMPLETE，禁止自动吞掉后继。静态 BIND 不能替代开放类型分派。ABBA 的值域相同，三个位置仍分别使用一次 LV 和两次 TLV。

* 两条 DEFAULT_BIND 覆盖 8 个位置。相对逐处追加 BIND，356 字符降至 122，净省 234。RegistrationWaitRange 的两个计时值各占 1 字节。PlmnIdentity 的六个半字节合占 3 字节。NrCgi 的小区标识为 36 位，5 字节载体的末半字节留给备用位。41 个固定位置中 3 个没有局部位宽，38 个有位宽，其中 7 个不能按规则字节数直接替代字段宽度。
* 93 个 bytes 的来源为 77 个 DELEGATED 和 16 个 WIRE。13 个整数为 12 个 WIRE 和 1 个 DELEGATED。按载体默认时须覆盖 17 项。全设 DELEGATED 会错 28 项。另 3 项 SOURCE 保留两个 IPv6 前缀分支及 Non3gppDevice 的 6 位标识长度。长度派生关联仍在。
* 73 个普通来源位置中，58 个只需默认值，14 个仍有界限，1 个保留显式来源和位布局。14 个界限涉及 13 个 bytes 和 1 个整数。保留原数值与单位义务，不能统一解释为字节数。RemoteUeContext 的两个普通子项保留来源缺失。其定宽成员不受影响。
* [首轮失败](https://github.com/odango-chan/jiesheng-codec/actions/runs/52636903655)暴露 5 个定宽 bytes 先前隐含 WIRE。涉及 Tmgi.mbms_service_id、RemoteUeId64BitString.pruk_id_64bit 及 MbsSecurityKeysSet 的 key_domain_id、msk_id、msk。修复后逐一删除 20 个显式 SOURCE，每次均检出差异。

#### 重数与位置例外

94 个 repeated 字段中 34 个带必需列表标志。33 个在本轮，另一个是受条件约束的 ExtendedCagInformationListEntry.additional_info_items。28 条 COUNT 中 10 条下限为 1。仅 8 条命中本轮必需列表。UrspRuleEnforcementReport.connection_capability_identifiers 和 RemoteUeContextList.remote_ue_contexts 的重数仍可选。反向看，33 项中 25 项没有该正下限证据。按计数下限恢复必需标志会在这两组上产生 27 个差异。每个活动列表仍要独立检查适用的计数区间。

94 个位置涉及 88 种元素类型。本轮 33 个必需列表涉及 30 种元素类型。即使将重数移到元素类型，每种只声明一次也仅少 3 处，而且会把列表约束传播给后续新用途。建议保留在使用位置或具名列表类型上。

保留 5 处同级计数别名关闭、2 处顺序覆盖、1 处单值布局、1 处仅解码存储及 1 处外层位宽。PduSessionModificationRequest 的四个头字段统一保留 UNSET。选择组沿用 V。五个组合分支包括另计入委托的 FQDN。CASE 与位宽或来源并存。

<a id="field-tests"></a>
#### 复现与证据边界

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52637980546) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52637980546/artifacts/18194970035) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/.github/workflows/nas-defaults.yml) · [Options](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/orthogonal.inc) · [W](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/orthogonal.py) · [Vectors](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/field_vectors.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/relation_lsp.py) · [Projection](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/project.py) · [Replay](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/replay.go)

1. protoc 3.21.12、Python 3.12.3、protobuf 4.21.12 隔离编译。461 个消息类、1,930 个字段探针、501 个存根类 AST、427 个 IE 位置和规范化字段元数据相同。W 与 V 原始执行投影也相同。与 R 比较时剥离文档出处并沿用 28 个默认 MSB 规范化差异。未声称描述符文件字节相等。
2. Pyright 1.1.405 命中 461 个类、1,929 个直接成员及 1 个 `for` 辅助函数。Buf 1.76.0 命中 960 个 NAS 扩展、1,388 个属性、27 个选择属性、502 个公共选项、1,286 个公共属性、427 个 IE 类型、310 个其他类型、436 个外框及 55 个 PACK 值。验证语言服务器的定义请求。未验证图形界面或字符串内的规则跳转。
3. 委托位域核对 152 次提取、608 次写入及 1,488 个短前缀。单测向量为 PLMN `130062`、计时范围 `0103`、小区标识 `1234567890`。列表按活动时非空的假设，每方向检查 1,155 个容量场景。另复跑 66,834 个选择码、278,072 次反向兼容性检查、82 条长度和 28 条计数关联，及每方向 1,039 个 QoS 参数线缆样例。局部预算模型沿用 [V 的限制](#rel-tests)。
4. 用 [Go 参考引擎](https://github.com/odango-chan/nas-codec/tree/3cadb1057beb3359c482086eae0d3fa986ab2e21) 对照 R 和从 W 自身规范化结果写回 v8 字段选项的描述符。用 [408 个 plain_hex](https://github.com/odango-chan/skill-studio-next/blob/1b57bae367fff9d3caeb6e319bd444233f681e9e/testdata/nas-codec/samples.csv) 和空选项。比较解码消息类型及确定性 PB 值。将同一份结构值分别装入两套描述符，再比较编码字节。错误比较代码、偏移、规则 ID 与类别、字段、上下文键和消息类型。所有比较均无差异。
5. 两边均为 361 次解码成功、47 次解码拒绝。相同输入编码成功 342 次、拒绝 19 次。339 次逐字节还原。其余 3 次两边产生相同输出，均与原输入不同。按数据行从 1 起计，第 303 行 NotificationResponse 为 4→3 字节，第 405 行 ServiceRequest 为 29→29，第 407 行 UlNasTransport 为 40→40。与[历史分组](https://github.com/odango-chan/skill-studio-next/blob/1b57bae367fff9d3caeb6e319bd444233f681e9e/testdata/nas-codec/replay/858133E342/new/summary.json)一致。
6. 299 个唯一输入的 8,442 个真前缀和 598 个追加样例均无差异。另测 58 个空对象和 670 个单字段默认构造，两边全部拒绝。这些构造可能归并为相同的 PB 值。
7. 成功解码涉及 55 种消息。递归遍历 PB 已填充字段，观察到 589 个不同声明，其中改写位置 44 个（31 个委托、9 个来源、4 个头字段）。其余 186 个未观察到，包括全部 33 个必需列表。隐式零值可能不出现在遍历中。CSV 的 unobserved 不表示不可达。外部值域、完整列表语义、畸形组合、资源轨迹和生产 Rust 仍待 [FD-P1–P6](../../verification/formal/formal-verification.zh-CN.md#field-proof) 验证。

<a id="keys-nas"></a>
### 4.1.45 W 的扩展合并审计 · 提案 / 有限测试

固定 [ca-schemas 73b5a7c](../../../examples/README.md)、Schema 2.4.0、Registry v8。R 为原始快照。[W](#field-nas) 相对 V 删除 1 个 F，增加 8 个字段扩展和 3 个消息扩展，净增 10 个。本轮审计全部 11 个新增定义。编译每套完整的 461 个消息类型和 1,930 个字段。所有候选保留 833 条规则及原有业务字段编号。

#### 方案与计量

* X 合并类型默认值，保留字符串 ID。BIND 也可引用单值布局。采用公共 SIZE、WIRE 属性和相邻计数顺序。
* Y 在 X 上生成 101 个有类型的规则键。保留独立 SOURCE。
* Z 把 Y 的键和来源合进一个 Binding。17 处可以共写。另有 3 处只声明来源。其余只带键的用法增加了属性路径。
* [K](../../design/schema/language-design.zh-CN.md#keys-author) 在 Y 上继续迁移 M/C/O 内的 17 项委托和 1 项条件列表布局。保留已有存在性和尾部规则。统一使用 117 个符号，其中委托 115 个，布局 2 个。

| 候选 | 扩展定义 | 字段选项次数 | 裸字段 | 可比字符 | 顶层 proto 字节 | 含导入描述符字节 |
|---|---:|---:|---:|---:|---:|---:|
| W | 20 | 1,335 | 649 | 130,731 | 1,763,357 | 1,007,131 |
| X | 13 | 1,332 | 651 | 130,537 | 1,763,171 | 1,007,146 |
| Y | 13 | 1,332 | 651 | 129,585 | 1,765,805 | 1,007,060 |
| Z | 12 | 1,315 | 651 | 129,945 | 1,766,209 | 1,007,266 |
| K | 13 | 1,333 | 651 | 129,357 | 1,766,120 | 1,007,004 |

扩展数只计实验的公共库和 NAS 选项库。字段选项次数按扩展使用计，一个字段可有多项。可比字符沿用 W 的字段、PACK、SELECT 和 4 条默认值口径。完整源文件字节包含生成枚举。K 为 126,497 + 2,674 + 186 = 129,357。相对 W 节省 1,374 字符（1.05%）。扩展定义少 7 个（35%）。字段选项只少 2 次。包含生成代码的顶层 proto 增加 2,763 字节，描述符减少 127 字节。字段长度 P95 从 123 降到 121，超过 120 字符的字段从 112 降到 106。

建议优先评审 K。它的业务声明最短，所有显式委托引用均可导航到枚举成员。若优先追求完整源文件最小，X 更合适。Z 的扩展最少，较 Y 多 360 个声明字符。保留独立来源更容易表达无键来源。没有方案能凭扩展数量证明整体语义更简单。

[逐项对照](binding-options-v8.csv)含 W 的 230 个原位置、18 个存在性内部位置、RemoteUeContext 的 2 个继承位置及 4 条消息默认值。K 改写 137 个所有者下的 159 个字段，其中 153 个缩短，6 个变长，另 1,771 个字段原样保留。台账的规则行号指向[固定注册表](../../../examples/NAS/schema/nas_rules.proto)。位置可通过原 ID 复核。

#### 哪些信息可以省略

1. W 中 4 条消息声明使用 3 种扩展。K 用 DEFAULTS 的独立属性承载，保留显式 UNSET 和 ABSENT。默认值文本从 198 减为 186 字符。
2. K 在 99 个独立绑定位置、18 个存在性内部位置和 2 个类型默认位置使用 119 次符号。展开后得到 123 个委托和 2 个显式布局。48 个 FIELD 子布局步骤中，ReceivedMbsInformation.tmgi 需要显式单值布局。若照搬所有父步骤，会多写 47 个单值字段关联。不能由子项类型推断字段一定需要显式关联。
3. 123 个委托位置引用 115 个 ID。仅 4 个 ID 被多次使用，重复位置的来源在当前快照内相同。这不能证明来源由规则决定。20 个独立 SOURCE 中 17 个覆盖载体默认值。2 个 IPv6 前缀和 Non3gppDevice 的标识长度没有委托键。逐个移除 20 项，均改变有效来源。
4. 94 个 repeated 字段中，33 个 MIN_ITEMS 和 1 个条件列表的 REQUIRED_LIST 统一写作 `(SIZE).min = 1`。保留[计数与重数的反例](#field-nas)。未把 13 个单位尚需确认的 bytes 界限改为 SIZE。大小约束与 COUNT 各自生效。
5. 28 对计数关系中 27 对同级，26 对在声明上相邻。只有 2 处前置条件计数器显式给出顺序。IPv6 与双栈的端口列表分别由 5 + 1 和 10 + 1 还原。5 个关闭别名的位置也紧邻计数器，但没有该顺序证据。删除任一关闭标记都会多出同级别名。另保留 1 个仅解码列表及 1 个外层 4 位、成员 1 位的布尔字段。

#### 编号稳定性

[初次对子集排序的实验](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641632516)在各自模块内通过。同一符号跨集合比较时，101 个共享键有 98 个换号。D_ABBA 从 26 变成 32。改按全部 115 个委托和 205 个布局的[完整目录](../../design/schema/compilation-design.zh-CN.md#keys-load)分配试验编号。现有 101 个共享键全部一致。D_ABBA 均为 32。新版本仍需单独迁移。不得把这个编号写成协议码。

<a id="keys-tests"></a>
#### 复现及证据边界

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641929959) · [proto / pyi / CSV / keymap](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641929959/artifacts/18196106920) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/.github/workflows/nas-defaults.yml) · [X/Y/Z/K](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/bindings.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/relation_lsp.py) · [Projection](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/project.py) · [Replay](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/replay.go)

* 使用 protoc 3.21.12、Python 3.12.3、protobuf 4.21.12。X/Y/Z/K 各自隔离编译。与 W 比较业务类、字段 API、结构、原始执行投影及 427 个 IE 位置，与 R 比较规范化元数据和 501 个业务存根类 AST，全部一致。沿用 W 的出处剥离与默认 MSB 规则。选项库 ABI 已改变。
* Pyright 1.1.405 在各方案分别命中 461 个类、1,929 个字段和 1 个 `for` 辅助入口。Buf 1.76.0 在 Y、Z 各命中 101 个规则键使用位置，K 命中 119 个，均核对定义文件、行号和符号。K 另命中 918 个 NAS 扩展、1,387 个属性、542 个公共选项、1,327 个公共属性、4 个默认属性、27 个选择属性、427 个 IE 类型、310 个其他类型、436 个外框及 55 个 PACK 值。目标是生成枚举成员。到注册表正文还需查台账。未测试图形界面。
* 对 Y、Z、K 的 101、101、117 个键分别注入错号，均被拒绝。K 对照包含 6 个计数链接和 3 个布局链接破坏、重名、非法键、种类与 SIZE 反例。34 个列表共 1,190 个局部容量判断。在 400 对有限区间上，290 对交集非空，110 对为空。K 另重跑 66,834 次选择码检查、278,072 次反向兼容检查、每方向 1,719 个范围场景、34,380 个预算截点以及每方向 1,039 个 QoS 参数线缆样例。
* 按 [W 的 Go 参考方法](#field-tests)，分别由四个候选自身投影生成 v8 输入。每套与 R 独立比较 408 个样本及同值编码，消息、输出及被比较的错误属性无差异。每套均有 47 个解码拒绝、19 个编码拒绝、339 个字节还原和 3 个重编码差异。追加的 8,442 个真前缀、598 个追加输入、58 个空构造和 670 个单字段构造也无差异。
* 成功解码中出现 589 个不同的已填充字段，包含 K 改写字段的 29/159。其余 130 个未观察到。全部 34 个 SIZE 列表均未在成功样本中观察到。隐式零可能不可见。不得由此推断不可达或完整语义等价。2 条边界不完整的委托保持受限。见 [BK-P1–P6](../../verification/formal/formal-verification.zh-CN.md#keys-proof)。

<a id="rg-nas"></a>
### 4.1.46 G · Registry 单一来源与列表审计 · 提案 / 有限验证

固定 [K](#keys-nas) 的 Schema 2.4.0、Registry v8、58 条消息、177 个 IE 类型和 226 个辅助类型。问题分两层。能否从现有正文恢复关联？补足不可推导的目标后，能否取消业务字段里的重复规则键？

#### 声明来源

[逐行账本](registry-targets-v8.csv)关联[源行](../../../examples/NAS/schema/nas_rules.proto)、类别、状态、生成键、编号、附加目标、布局类型、发布角色、字段引用和有序出边。`@` 标识角色，竖线分隔多项。备用 IEI 的嵌套引用在旧合同中也名为 condition。按目标类别统计。E 可执行，S 仅语义，D 委托，I 未完成。

| 类别 | 行数 | 字段引用 | 规则出边次数 | 状态 |
|---|---:|---:|---:|---|
| CONDITIONAL | 380 | 489 | 0 | 122 E + 258 S |
| ELEMENT_LAYOUT | 205 | 94 | 297 | 203 E + 1 D + 1 I |
| DELEGATED_STRUCTURE | 115 | 123 | 0 | 113 D + 2 I |
| LENGTH_DERIVATION | 82 | 82 | 3 | 82 E |
| COUNT | 28 | 28 | 0 | 28 E |
| PLACEMENT | 10 | 27 | 0 | 10 E |
| ALTERNATE_IEI | 8 | 8 | 0 | 8 E |
| LENGTH_WIDTH | 3 | 3 | 0 | 3 E |
| CONSISTENCY | 2 | 4 | 0 | 2 E |
| 合计 | 833 | 858 | 300 | 458 E + 258 S + 114 D + 3 I |

* [关联表](../../design/schema/type-system.zh-CN.md#rg-types)生成全部 833 个非零符号及版本内编号。保持 K 的 117 个已用编号。外键出现 300 次，涉及 291 个不同有向对。含 128 个布局、79 个长度、26 个计数、64 个条件和 3 个宽度引用。保留正文中的步骤顺序和选择。没有证据允许删除全部内部外键。
* 205 个布局有唯一类型。109 行只发布 WIRE，40 行只发布 IE，1 行同时发布，55 行不发布。恢复 151 处旧 ID 需要 150 个发布标记。SorTransparentContainer 有双发布。PlmnIdentity 仅凭类型匹配会误加发布。
* 716 行可从字段引用，另有 103 行从类型发布补入。819 个根沿一步到达其余 14 行。逐行移除时全部存在缺失见证。该结果涵盖结构可达性。运行支持仍受就绪状态约束。
* 在 24 个 M/C/O 字段上反查 27 个字符串引用，含 10 个尾部、7 个长度、5 个计数、3 个一致性、2 个宽度。另恢复 1 个条件重复布局。取消 119 个显式键时，其中 118 个需要迁入行内。115 个单字段委托目标与 2 个所有者默认目标展开为 123 次委托。另保留 `ReceivedMbsInformation.tmgi` 单值布局目标。48 个单值父步骤不能全部写回字段。
* 将 `Abba#1` 错换为 `D_TMGI` 仍能通过载体和类别检查。独立旧投影发现错绑。名称、摘要和字节类型都不足以恢复外部委托。保留 20 个来源覆盖、5 个计数别名例外和 34 个 SIZE 标记。

#### 精简与代价

| 同口径指标 | K | G |
|---|---:|---:|
| 审计字段数 | 1,930 | 1,930 |
| 字段选项使用次数 | 1,333 | 1,234 |
| 裸字段 | 651 | 709 |
| 字段长度 P95 / 超过 120 字符 | 121 / 106 | 118 / 86 |
| 字段、PACK、SELECT、所有者声明字符 | 129,357 | 123,653 |
| 旧类型引用行 / 新增目标与发布行字符 | 8,552 | 6,926 |
| 上两项合计 | 137,909 | 130,579 |
| 顶层生成 proto 字节 | 1,766,120 | 1,857,734 |
| 含导入描述符字节 | 1,007,004 | 1,049,234 |

139 个字段改写。字段侧减少 5,704 字符。按 LF 换行计入 4,303 个目标字符和 2,623 个发布字符，扣除旧类型行，选定声明净减 7,330 字符（5.32%）。不变的 Registry 正文未计入分母。完整生成文件增加 91,614 字节，描述符增加 42,230 字节。实验另有 1 个生成的文件选项 ROW。保留 K 的选项定义供适配器使用。建议采用 [G 的单一来源](../../design/schema/language-design.zh-CN.md#rg-author)，将完整导航表作为工具产物。裁剪后的运行包尚未计量。

<a id="rg-size"></a>
#### 34 个列表的条款审计

以 [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) 为准。下表链接指向对应版本条款。按[字段和布局](list-size-v8.csv)逐行核对。门控列均以已到达父结构为前提。IE 表示该 IE 已出现。区间是局部条数，受父边界、元素宽度及业务约束进一步限制。`*` 表示未在此列给出上限。`?` 表示下界未决。text 直接措辞 15 项，count 计数映射 3 项，figure 首项或长度证据 10 项，合计 28 项支持激活后非空。zero 有 2 项反例。open 有 4 项。接收保留上限不能直接用作整包拒绝条件。

| 序号 | 字段 | 条款 | 门控 | 条数 | 依据与处置 |
|---:|---|---|---|---|---|
| 1 | `OperatorDefinedAccessCategoryCriteria.components` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `criteria` | `1..*` | text · 外层定义可为 0 项。已选 criteria 必有组件。 |
| 2 | `OperatorDefinedDnnCriteria.dnn_pairs` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `DNN` | `1..255` | text · 一字节计数等于 DNN 长值对数。 |
| 3 | `OperatorDefinedOsAppCriteria.app_ids` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `OS_APP` | `1..255` | text · 一字节计数对应应用项。组件内字节数另计。 |
| 4 | `OperatorDefinedSnssaiCriteria.snssai_pairs` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `S_NSSAI` | `1..255` | text · 计数对应 S-NSSAI 长值对。 |
| 5 | `PayloadContainerEventNotification.indicators` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `event` | `1..255` | text · 事件通知至少一项。未知扩展另行处理。 |
| 6 | `PayloadContainerMultiplePayloads.entries` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `multiple` | `1..255` | figure · 图 .2 从第 1 项开始。总数须相符。单项发送策略另审。 |
| 7 | `PduSessionReactivationResultErrorCause.entries` | [9.11.3.43](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.43) | `IE` | `1..256` | figure · 最小 5 字节含 3 字节头。每项 2 字节。上限按 515 字节推算。 |
| 8 | `RejectedNssai.rejected_snssais` | [9.11.3.46](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.46) | `IE` | `1..*` | text · 拒绝项至少 1。UE 保留前 8 项，忽略余部。 |
| 9 | `ServiceAreaList.partial_lists` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `IE` | `1..*` | text · 至少一个分表。16 是 TAI 总量限制，UE 超量截取前 16。 |
| 10 | `ServiceAreaListPlmnTacs.tacs` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `type=00` | `1..16` | count · 非连续 TAC。线值 0 表示 1，接收 16..31 按 16。 |
| 11 | `ServiceAreaListDifferentPlmnTais.tais` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `type=10` | `1..16` | count · 跨 PLMN 的 TAI 同样映射。11 分支忽略计数。 |
| 12 | `SorCmci.rules` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `AP+SI` | `0..*` | zero · 图 .7 允许区分缺席和长度 0。按 C.4.1 保留零规则。 |
| 13 | `SorSnpnList.snpn_identities` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSI+CLSI` | `?..*` | open · 图 .10 首项带星。每项 9 字节。未证实存在必非空。 |
| 14 | `SorGinList.gins` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSI+CLGI` | `?..*` | open · 图 .12 的 GIN 按 9 字节步进。指示位不能证明下界。 |
| 15 | `SorSnpnInfoList.snpn_infos` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSLI+CLSLSI` | `?..*` | open · 图 .10A 的首项带星。.10B 有独立长度。 |
| 16 | `SorGinInfoList.gin_infos` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSLI+CLGLSI` | `?..*` | open · 图 .12A 首项带星。.12B 有独立长度。 |
| 17 | `SorTacList.tacs` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TA+TAC` | `1..255` | text · 图 .11F 和表 .5 要求已选跟踪区的 TAC。缺指示时按注 2 处理。 |
| 18 | `ExtendedRejectedNssai.partial_lists` | [9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) | `IE` | `1..*` | text · 至少一个分表。UE 保留前 8 个被拒切片。 |
| 19 | `ExtendedRejectedNssaiPartialList.rejected_snssais` | [9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) | `partial` | `1..8` | count · 计数码 0..7 加 1。接收 8..15 按 8。 |
| 20 | `NssrgInformation.nssrg_values_for_snssai` | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | `IE` | `1..*` | figure · 图 .1 和最小 7 字节支持首项。另核对配置集合完整性。 |
| 21 | `NssrgValuesForSnssai.nssrg_values` | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | `per_slice` | `1..16` | text · 每切片至少一个值。UE 只留前 16 个。 |
| 22 | `ExtendedCagInformationListEntry.additional_info_items` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `LCI+CAILI` | `1..*` | figure · 图 .3 有首项。外层允许清空。SVII 置位时接收忽略对应项。 |
| 23 | `ExtendedCagTimeValidityInformation.time_periods` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `TVII` | `1..255` | figure · 图 .5 首段必有，计数另占 1 字节。与图 .4 端点有差异。 |
| 24 | `NsagInformation.nsag_entries` | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | `IE` | `1..32` | figure · 首个 NSAG 和最小 9 字节，最多 32 项。 |
| 25 | `NsagSnssaiList.snssais` | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | `NSAG` | `1..*` | text · 每组至少一个已配置切片。TAI 可选。 |
| 26 | `SnpnList.snpn_identities` | [9.11.3.92](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.92) | `IE` | `1..15` | figure · 总长 11..137 减 2，按 9 字节分项。 |
| 27 | `AlternativeNssai.entries` | [9.11.3.97](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.97) | `RA_or_CUC` | `0..8` | zero · 清除用长度 0。更新有 1..8 对。缺席另计。 |
| 28 | `Type6IeContainer.entries` | [9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) | `IE` | `1..*` | figure · 图 .2 首个 TLV-E 至少占 3 字节，容器至少 6。 |
| 29 | `SnssaiLocationValidityInformation.entries` | [9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) | `IE` | `1..16` | figure · 首项和最小 17 字节，最多 16 个切片。 |
| 30 | `SnssaiLocationValidityNsAos.nr_cgis` | [9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) | `NS_AoS` | `1..300` | text · 计数占 2 字节。本版最多 300 个 NR CGI。 |
| 31 | `SnssaiTimeValidityInformation.entries` | [9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) | `IE` | `1..16` | text · 时间有效性对应 1..16 个切片。 |
| 32 | `SnssaiTimeValidityBlock.time_windows` | [9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) | `time_block` | `1..*` | figure · 图 .3 首窗必有。图 .4 复现参数可选。 |
| 33 | `OnDemandNssai.information` | [9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | `IE` | `1..16` | text · 信息项必有，单项定时器可选。 |
| 34 | `PacketFilter.components` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `full_filter` | `1..*` | text · 仅完整过滤器要求组件。删除用的标识列表不激活此约束。 |

**12** · [TS 23.122 V19.6.0 C.4.1](https://itecspec.com/3gpp/rel-19/23.122/s/c.4.1) 明确规定 N1 传来零规则时停止相关计时器。明文且要求保存时还须删除已存规则。建议 `SorCmci.rules` 允许 0 项。保留 SI 和两字节长度。不要把缺席改成清除。计时器和存储属于过程层。

**27** · [5.5.1.2.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.2.4) / [5.5.1.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.3.4) / [5.4.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.4.2) 在所有被替换切片均恢复时要求发送长度 0 的 Alternative NSSAI。按 [4.6.2.2](https://itecspec.com/3gpp/rel-19/24.501/s/4.6.2.2) 处理无映射的接收结果。建议修订 `C-9.11.3.97-ALTERNATIVE-NSSAI-MIN-LENGTH` 和布局说明。保留可选父消息。清空编码为 `4C 00`，正常更新为 1..8 对。不得接受残缺的一对。

**13..16** · 指示位决定列表出现。四个首项均带星。现有长度下界 9 及必需列表不能互相充当协议证据。保留旧映射，进一步核对发送、删除及零长度处置。23 的图示端点也需复核。上述建议不改动冻结样本。

<a id="rg-tests"></a>
#### 差分与反例

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52645471913) · [工件](https://github.com/odango-chan/jiesheng-codec/actions/runs/52645471913/artifacts/18196867397) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/.github/workflows/nas-defaults.yml) · [Registry](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/registry.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/relation_lsp.py) · [v8](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/project.py) · [Go](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/replay.go)

1. 先从 K 一次性抽取目标。由去键模块和扩充行生成 G。独立编译，按 [K 的方法](#keys-tests)验证 461 个应用类型、1,930 个字段、501 个存根类 AST、427 个 IE 位置和规范化元数据。比较所有者选项时只移除已迁走的 2 个默认委托。原始 Registry 描述符相同。34 个重复字段分别测试 0、1、2 项，共 102 个 Python 往返。重复字段本身均不支持 `HasField`。
2. Pyright 跳转命中 461 个类、1,929 个字段和 1 个保留字辅助入口。Buf 命中 427 个 IE 类型、310 个其他类型和 833 个生成行到枚举的定义。字段失去原来 119 个显式键入口。没有验证字段直达原始行或 GUI。账本提供源行。
3. G 重跑 66,834 个选择检查、278,072 个逆向检查、每方向 1,719 个范围场景、34,380 个预算切点及每方向 1,039 个线缆场景。按 [Go 参考方法](#field-tests)将 G 投影至 v8。与 R 比较 408 条样本（299 条唯一，55 种成功消息类型）、8,442 个前缀、598 个追加输入、58 个空值和 670 个单字段输入，未见差异。双方均有 47 次解码拒绝、19 次编码拒绝、339 次原字节复现、3 次重编码与输入不同。成功样本填充 589 个不同字段，覆盖 139 个改写字段中的 30 个，未填充 34 个目标列表。
4. 在 `7e00420101` 和 `7e0054` 后分别追加空后缀、`4c00`、`4c0401010102`、`4c0100` 和 `4c04010101`。R 与 G 均拒绝空映射的解码及显式空父消息的编码，报 `MISSING_MANDATORY`。缺席与单对映射均原样返回。
5. 独立实验只将 12 和 27 改为可空重复。两处清空的解码、重编码和主动编码均成功。错误长度和截断仍拒绝。原 408 条汇总未变。此运行用同一修订描述符作两端，按输出对照前次实验。它不证明新旧域等价，也未实现上限 8 的独立校验。
6. 10 个 SOR 探针在两次实验中均先因 `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` 返回 `INCOMPLETE_RULE`，尚未到达条数判断。不能报告整包通过。见 [RG-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rg-proof)。

<a id="rp-nas"></a>
### 4.1.47 全部列表与未完成路径 · 提案 / 有限验证

沿用 [G 基线](#rg-nas)。一个列表按所属类型和字段号计一次。逐项连接原始声明、G 描述符、计数、条件、终止规则和适用条款。编号 1..34 沿用[上轮条文核对](#rg-size)，35..94 覆盖其余可选重复声明。见 [94 行清单](repeated-v8.csv)。

| 激活后的局部判定 | 原必需 34 | 原可选 60 | 合计 |
|---|---:|---:|---:|
| N · 支持非空下界 | 28 | 35 | 63 |
| Z · 有空值依据或结构可空 | 2 | 15 | 17 |
| B · 取决于分支 | 0 | 4 | 4 |
| D · 发送要求和接收处置不同 | 0 | 1 | 1 |
| U · 下界未决 | 4 | 4 | 8 |
| E · 仅解码证据 | 0 | 1 | 1 |

N 中 29 项有文字依据，6 项有计数映射，28 项依赖图示或长度推断。35 个可选 N 中 16 个所属 IE 已有正的值长度下界。须结合元素宽度、其他字段和门控验证，不能据此直接增加 35 个 SIZE。Z 中的结构候选不自动具有删除语义。D 类第 73 项要求发送至少一个标识。接收零计数须忽略整个 URSP 报告 IE，不能只丢弃一条报告。第 91 项要求列表激活后恰好一项。

80 个显式循环分为 53 个容器末尾、26 个计数和 1 个下一标记。另有 12 个直接区域、1 个直接计数和 1 个解码证据集合。28 条 COUNT 涉及 29 个列表目标。QoS 操作在完整过滤器与标识列表间切换。计数关联和循环终止不可相加。`DIRECT_END` 表示未找到所属类型的显式循环且由父区承载，仍需验证每个元素的进展。

#### 其余 60 项的条文判定

默认使用 TS 24.501 V19.6.2。58..59 使用 TS 24.008 V19.5.0。IE 表示该 IE 已出现。`*` 不声明额外上界，`?` 表示证据不足。上限还须与父区、位宽、消息位置和版本相交。表内 figure 是结构推断。63..64 采用操作分支。条文对其他操作要求正数，却对删除规则和不修改过滤器要求空列表。保留冲突并沿用既有分支审查。

| 编号 | 字段 | 条款 | 门控 | 类别与条数 | 依据与限制 |
|---:|---|---|---|---|---|
| 35 | `FiveGsTrackingAreaIdentityList.partial_tracking_area_identity_lists` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `IE` | N · `1..16` | text · 至少一分表。总量受 16 个 TAI 限制。 |
| 36 | `NonConsecutiveTacList.tacs` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `type00` | N · `1..16` | count · 非连续 TAC 用父码加 1，备用码按 16 接收。 |
| 37 | `DifferentPlmnTaiList.tai_entries` | [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | `type10` | N · `1..16` | count · 不同 PLMN 的 TAI 同样映射。父分表负责定界。 |
| 38 | `CagInformationList.entries` | [9.11.3.18A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18a) | `IE` | Z · `0..*` | text · 无订阅时内容长为 0。 |
| 39 | `CagInformationListEntry.cag_ids` | [9.11.3.18A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18a) | `entry` | Z · `0..*` | text · 无许可 ID 时条目长度 4。其余按 4 字节分项。 |
| 40 | `CipheringKeyData.ciphering_data_sets` | [9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | `IE` | N · `1..16` | text · 至少一个数据集。 |
| 41 | `LadnIndication.ladn_dnn_values` | [9.11.3.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.29) | `IE` | Z · `0..8` | text · 允许空指示。超量按接收规则处理。 |
| 42 | `LadnInformation.entries` | [9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | `IE` | Z · `0..8` | text · 删除允许空内容。非空时每项含 DNN 和区域。 |
| 43 | `MappedNssai.mapped_snssai_contents` | [9.11.3.31B](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.31b) | `IE` | N · `1..*` | text · 至少一个映射内容。 |
| 44 | `Nssai.snssai_values` | [9.11.3.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.37) | `IE` | N · `1..*` | text · 请求或许可最多 8。配置或待决接收保留前 16。 |
| 45 | `OperatorDefinedAccessCategoryDefinitions.definitions` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `IE` | Z · `0..32` | text · 外层允许零项。内层 criteria 另判。 |
| 46 | `PayloadContainerEntry.optional_ies` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `entry` | Z · `0..15` | count · 4 位可选 IE 计数。 |
| 47 | `SorPlmnAccessTechnologyList.entries` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `LI+list` | Z · `0..16` | text · 指示缺席和列表空分开。 |
| 48 | `SorTimeValidityInformation.time_periods` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TimeInd` | N · `1..255` | figure · 图 .11A 首段无星，计数不含自身。 |
| 49 | `SorGeographicalAreaDescriptions.descriptions` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `GADI` | N · `1..255` | figure · 图 .11C 有首项。实际边界取决于形状。 |
| 50 | `SorTaiOfPlmnList.tais` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TAIPI` | N · `1..255` | text · 已选 PLMN 跟踪区至少一项。 |
| 51 | `SorTaiOfSnpnList.tais` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TAISI` | N · `1..255` | text · 已选 SNPN 跟踪区至少一项。 |
| 52 | `UeParametersUpdateListData.update_data_sets` | [9.11.3.53A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.53a) | `UPU-list` | Z · `0..*` | figure · 图 .2 首组带星。仅为结构候选。 |
| 53 | `ListOfPlmnsToBeUsedInDisasterCondition.plmn_ids` | [9.11.3.83](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.83) | `IE` | Z · `0..85` | figure · 最小 2 字节只含头，按 3 字节分项。 |
| 54 | `ExtendedCagInformationList.entries` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `IE` | Z · `0..*` | text · 注 1 明确无订阅时长度为 0。 |
| 55 | `ExtendedCagInformationListEntry.cag_ids` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `LCI` | B · `branch` | text · 无许可 ID 可不携带。显式长度的正值域另审。 |
| 56 | `ExtendedLadnInformation.ladns` | [9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | `IE` | Z · `0..8` | text · 允许零项删除扩展 LADN。 |
| 57 | `PartialNssai.entries` | [9.11.3.103](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.103) | `IE` | Z · `0..7` | text · 注 3 的清除要求优先于一般目的说明。 |
| 58 | `ExtendedProtocolConfigurationOptions.protocol_options` | [10.5.6.3](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) | `ePCO` | Z · `0..*` | figure · 协议段遇容器标记停止，标记留给后段。 |
| 59 | `ExtendedProtocolConfigurationOptions.additional_parameters` | [10.5.6.3](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) | `ePCO` | Z · `0..*` | figure · 协议段可以耗尽父区。零字节内容仍可构成一项。 |
| 60 | `MappedEpsBearerContexts.contexts` | [9.11.4.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.8) | `IE` | N · `1..*` | figure · 最小 7 字节包含首个上下文。 |
| 61 | `MappedEpsBearerContext.eps_parameters` | [9.11.4.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.8) | `op+E` | B · `branch` | text · 修改时非空。新建的 E 位说明与忽略条款冲突。 |
| 62 | `RequestedQosRules.qos_rules` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `IE` | N · `1..*` | figure · 最小 7 字节包含首条规则。 |
| 63 | `PacketFilterIdentifiers.identifiers` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `delete_filters` | N · `1..15` | count · 仅删除过滤器时按父计数读标识。 |
| 64 | `PacketFilterList.packet_filters` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `op_or_PFPI` | B · `branch` | text · 新建和替换允许 0..15，添加为 1..15。延迟预算缺计数。 |
| 65 | `RtpMultiplexedMediaIdentificationInformation.entries` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `type91` | N · `1..255` | figure · 图 .5 首项无星。 |
| 66 | `RequestedQosFlowDescriptions.qos_flow_descriptions` | [9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) | `IE` | N · `1..*` | figure · 最小 6 字节含首个描述。 |
| 67 | `QosFlowDescription.parameters` | [9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) | `op+E` | B · `branch` | text · 不含参数为 0。包含、扩展、替换要求非零。 |
| 68 | `RequestedMbsContainer.multicast_mbs_session_information` | [9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) | `IE` | N · `1..*` | text · 请求加入或离开至少一个会话。 |
| 69 | `ServiceLevelAaContainer.parameters` | [9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) | `IE` | N · `1..*` | figure · 首参数必有。接收忽略未知类型不改变原始项数。 |
| 70 | `Non3gppDelayBudget.delay_budgets` | [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) | `IE` | N · `1..*` | figure · 最小 8 字节。须先证明每项边界。 |
| 71 | `Non3gppDelayBudgetEntry.qfis` | [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) | `QFIPI` | U · `?..255` | open · 指示控制两字段。未找到明确零计数裁决。 |
| 72 | `UrspRuleEnforcementReports.reports` | [9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) | `IE` | N · `1..*` | text · 至少一份报告。 |
| 73 | `UrspRuleEnforcementReport.connection_capability_identifiers` | [9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) | `report` | D · `1..255` | text · 发送非零。接收零计数忽略整个报告 IE。 |
| 74 | `Non3gppDeviceInformation.devices` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `IE` | N · `1..*` | text · 至少一个设备标识。 |
| 75 | `Ipv4ConnectionInformation.ipv4_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I4PRPI` | N · `1..255` | text · IPv4 指示置位要求至少一个端口范围。 |
| 76 | `Ipv6ConnectionInformation.ipv6_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I6PRPI` | N · `1..255` | text · IPv6 指示置位要求至少一个端口范围。 |
| 77 | `Ipv4v6ConnectionInformation.ipv4_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I4PRPI` | N · `1..255` | text · 双栈分别激活 IPv4。 |
| 78 | `Ipv4v6ConnectionInformation.ipv6_port_ranges` | [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | `I6PRPI` | N · `1..255` | text · 双栈分别激活 IPv6。 |
| 79 | `RemoteUeContextList.remote_ue_contexts` | [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | `IE` | N · `1..255` | figure · 首个远端上下文和显式计数。 |
| 80 | `ReceivedMbsContainer.received_mbs_information` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `IE` | N · `1..*` | figure · 最小 9 字节含首个信息项。 |
| 81 | `NrCgiList.nr_cgis` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `MSAI` | U · `?..*` | open · NR CGI 首项带星。长度和指示不能单独决定零项。 |
| 82 | `MbsSecurityContainer.mbs_security_keys_sets` | [9.11.4.31](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.31) | `MSCI` | U · `?..255` | open · 密钥组首项带星。保留计数零的复核。 |
| 83 | `EcsTrackingAreaValidityContents.tracking_areas` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `area` | N · `1..*` | figure · 图 .2 首项为 TAI。无空间约束另走空分支。 |
| 84 | `EcsCountryWideValidityContents.mccs` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `country` | N · `1..*` | figure · 图 .2 首项为 MCC。 |
| 85 | `EcsSupportedPlmnsInformationList.supported_plmn_information` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `ESPILI` | N · `1..*` | figure · 图 .4 有首个支持的 PLMN。 |
| 86 | `EcsSupportedPlmnInformation.ecsp_information` | [9.11.4.34](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.34) | `PLMN` | U · `?..*` | open · 图 .5 的 ECSP 首项带星。无独立零项规则。 |
| 87 | `N3qai.n3qai_entries` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `IE` | N · `1..*` | figure · 最小 9 字节含首块。 |
| 88 | `N3qaiEntry.qfis` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `N3QAI` | N · `1..255` | figure · 图 .2 的列表从必有的第 5 字节开始。 |
| 89 | `N3qaiEntry.parameters` | [9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) | `N3QAI` | N · `1..255` | figure · 图 .3 首参数无星。接收可丢弃不支持的参数。 |
| 90 | `ProtocolDescription.entries` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `IE` | N · `1..*` | figure · 删除仍为一项，其描述长度为 1。 |
| 91 | `RtpPayloadInformationList.rtp_payload_information` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `PILPI` | N · `1..1` | text · 注 2 限定本版恰好一项。备用格式忽略该项。 |
| 92 | `RtpPayloadInformation.rtp_payload_types` | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | `RTP` | N · `1..255` | figure · 首类型无星。值域 0..127，备用值忽略。 |
| 93 | `EcnMarkingForL4sIndication.entries` | [9.11.4.40](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.40) | `IE` | Z · `0..255` | figure · 最小 2 字节允许空结构。未据此推断清除。 |
| 94 | `UnknownInformationElements.elements` | evidence | `decode` | E · `NA` | metadata · 仅解码证据。永不发送。 |

#### 3 条未完成规则

* `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`。[9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) 的 PFPI 为 0 时，可按固定头及 QFIPI 控制的计数段定位下一项。仍检查父长和计数。PFPI 为 1 时，[9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 的 QoS 操作计数不在本结构内。结构反例 `00 0a 01 11 02 30 06 12 01 01 13 02 30 11` 可以读成 14 字节一项带 3 个过滤器，也可以读成 7 + 7 字节两项，各带 1 个过滤器。中间的 `12 01 01` 可以是匹配全部的过滤器或下一项的头。仅证明分帧歧义。无独立证据时禁止猜测。
* `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`。逐码核对表 9.11.4.13.1，全部 25 个已分配码都有分支，其余 231 个保留。组件没有通用长度。父过滤器长度只能给出父区终点。保留码不能吞掉后续组件。若无明确的上层忽略授权，严格路径保持不支持。
* `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`。[9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) 引用 [TS 23.032 V19.0.0 §7.2–7.3](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21)。按外部图示，首字节高 4 位选类型。类型 5 的低 4 位给出点数 n，范围 3..15，总长为 `1 + 6n`。其余十种已知类型的总字节数为 `0→7, 1→8, 3→11, 8→9, 9→14, A→13, B→13, C→18, D→13, E→18`。NAS 已读首字节时扣除 1。现有整字节 type_of_shape 要保留原值并拆位。256 个首字节中 173 个可推定跨度、80 个保留、3 个点数非法。2,699 个严格前缀均不足。跨度测试不证明备用位、坐标和地理语义合法。外部版本和嵌入方式仍需评审。

<a id="rp-tests"></a>
#### SOR 因果实验和回归

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52653533018) · [Artifact](https://github.com/odango-chan/jiesheng-codec/actions/runs/52653533018/artifacts/18200845623) · [Python](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/list_domains.py) · [Overlay](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/list_paths.py) · [Go](https://github.com/odango-chan/jiesheng-codec/blob/fe82f07f22a0755d761ec7a9e8f8c4163c640eab/experiments/poc/nas-defaults/replay.go)

[参考实现](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/message.go#L763)遍历可达规则。真实 oneof 下的委托可以延迟。进入已选子类型后，新的遍历从普通路径重新开始。条件可选子树仍会进入[执行预检](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/message.go#L1022)。所以尚未读取 GADI 就可能拒绝整项。

在隔离构建中只推迟 SorUpdateData、SorAdditionalParameters、SorSnpnSiLs、SorSnpnInfoList、SorGinInfoList 对 GAD 的提前检查。未改规则状态或参考仓库。对照 19 个整包探针。外部固定字段仅用占位值测试结构。

| 配置 | 原样回编 | 拒绝 |
|---|---:|---:|
| 原预检，原下界 | 0 | 19 |
| 原预检，放宽 12 和 27 | 0 | 19 |
| 限定预检，原下界 | 2 | 17 |
| 限定预检，放宽 12 和 27 | 4 | 15 |

* 后缀 `01 00 00` 和 `03 00 00` 在限定预检后先因缺少必需项被拒绝。放宽下界后均可原样回编。符合 [TS 23.122 C.4.1](https://itecspec.com/3gpp/rel-19/23.122/s/c.4.1) 的零规则结构。13..16 的零长度均仍报 `VALUE_RANGE`。含 GAD 的对照仍在位置辅助信息处报 `INCOMPLETE_RULE`，尚未到形状解析。该实验没有证明全部未选路径都可隔离。
* 最后一组的 15 次拒绝还包括 1 次外层长度错误、6 次合法零载荷和 1 次备用码的 `ONEOF_SELECTION`、2 次 SST 的 `UNSUPPORTED_RULE`。按表 9.11.3.51.3，`04..08, FF` 要保留规则头且不读载荷。`09` 应忽略已定界规则。现有[选择逻辑](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_oneof.go#L644)将二者都视为无匹配。[标量读取](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_oneof.go#L872)要求位坐标，SST 缺坐标。建议以规则内第 5 字节、8 位验证 SST，先检查子区上限。有效样例与缺字节样例均须重测。
* 独立局部模型给 256 个选择码仅提供规则头。6 个无载荷，247 个跳过本规则，3 个缺载荷。测试规则局部截断、多余尾字节及跳过后继续。不得把全部忽略误当空列表清除。
* 检查 93 个线缆列表、2 个方向和 0..301 项，得到 56,172 个局部判断。33,068 允许、15,855 拒绝、7,248 暂缓、1 个忽略 IE。该模型检查审计表内部一致性。未把推断升级为协议结论。
* 94 个字段各做 0、1、2 项的 Python 往返，共 282 次。重跑 G 的 461 类、1,930 字段、501 个存根类、427 个 IE 位置及 833 个生成键的原有验证。原始 R 与 G 的 408 条样本无差分。成功样本仅填充 8 个列表。隔离构建与放宽描述符仅分别观察并比较汇总，未作跨构建逐包等价断言。见 [LS-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rp-proof)。

<a id="cu-nas"></a>
### 4.1.48 CHOICE 全量选择域与单值 · 提案 / 有限测试

沿用 [G](#rg-nas) 的 Schema 2.4.0、Registry v8 和 461 个定义。问题是公共来源能否只写一次，以及没有成员命中时应做什么。按 TS 24.501 V19.6.2 核对，下表省略相同的 TS 编号。EPCO 引用 TS 24.008 V19.5.0。

#### 选择表和成本

[154 个成员](choices-v8.csv)按实际声明分成 35 组，排除 optional 合成组。本快照所有真实组至少有 2 个成员。CSV 的 empty 仅指三种已核对的空类型。predicate 中竖线表示集合、! 表示排除、& 表示合取。hits 是成员命中数。group_misses 是整组未命中数，每组只计一次。

| 项目 | 结果 |
|---|---|
| 来源类别、字段、消息 | 154 + 128 + 123 = 405 处，组级 35 + 34 + 33 = 102 处，少 303 处（74.8%）。逐成员还原后确定性序列化相等 |
| 声明证据 | 86 个仅条件，52 个仅判别码，11 个兼有，5 个其余。兼有者中 10 个集合相等。QoS flow 的 07H 另有发送方向限制（§9.11.4.12），不得从下行方向反推必带 |
| 选择域 | 33 组单分量、2 组复合。直接谓词和笛卡尔积表对 68,032 个键及 350,584 个键与成员组合（含未设）一致。无重叠，每个成员均有结构命中 |
| 结果 | 显式命中 420（含 252 个 Type 6 补集），其余候选 66,503，19 组有 1,109 个未命中键。其余 16 组没有缺口 |

计量以 v8 三项属性为基准。G 已有 10 组 SELECT，其余 25 组也能共享来源。此实验在规范化元数据上运行，不累计既往节省，不估算全库字节。两种求值共享提取的谓词。统计覆盖原始逻辑字段位宽。未联合过滤父级可达性、跨组共享键、线缆掩码和方向。发送组合只比较结构匹配，未设槽没有自动匹配权。

#### 按条文拆分 1,109 个未命中键

| 处置 | 数量 | 依据和调整 |
|---|---:|---|
| 键已定义，载荷为空 | 17 | [SOR](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) 04–08、FF 共 6。QoS Rule 操作 2、6 共 2，计数必须为 0（§9.11.4.13）。IPv4v6 的 I6APPI=0 共 1（§9.11.4.41）。Remote UE 协议 0、4 各配 4 组指示位（§9.11.4.29）。最后 8 个只判定无地址，位 4–5 的备用位冲突仍开放 |
| 接收时解释 | 4 | [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) 的 SUPI 格式 4–7 按 IMSI 解释。现有 SUCI 分支条件只覆盖 0–3。补接收行，保留原码，并检查祖先字段条件。禁止直接放宽发送域 |
| 接收时忽略 | 516 | SOR 备用规则 247，CIoT 备用数据类型 5（§9.11.3.18B），ECS 地址整 IE 12（§9.11.4.34），服务级 AA 服务器地址备用类型 252（§9.11.2.12）。按条文决定范围。ECS 15 要上交剩余内容 |
| 保留 | 571 | §9.11.3 下 SUCI 方案 .4 为 9、TAI .9 为 1、接入类别 .38 为 253、UPU .53A 为 11、PEIPS .80 为 6、N3IWF .93 为 252、LP-WUSPS .111 为 6。§9.11.4 下 PDU .10 为 5、QoS .13 为 2、Remote UE .29 为 8 + 12、MBS .30 为 1、非 3GPP .41 为 4 + 1。保留状态本身不决定接收动作 |
| 未规定组合 | 1 | [§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) 未定义 CP-PRUK ID 搭配 64 位格式的值编码。保留为不支持 |

已有 4 个显式单值成员。NoIdentity 保留 1 个内容八位组（§9.11.3.4）。MatchAllComponent 保留组件类型（§9.11.4.13）。两个 EpcoSupportIndicator 保留 0023H 或 0024H 及零长度。仅上行指示采用此形式。接收时忽略多余内容。下行同码可带值，须先按方向选行（[§10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1)、§10.5.6.3A）。单个 PB 成员还可对应多个键，如 IMEI 和 IMEISV。必须保留逆向证据。

#### 未知成员和部分支持

* 5 个其余成员分别覆盖 EPCO 65,533、包过滤组件 231、QoS flow 249、服务级 AA 249 和 N3QAI 241 个键。这只是结构候选。先解析 EPCO 方向及长度宽度。包过滤组件缺独立边界，保持 [INCOMPLETE](#rp-nas)。`A-` 按高半字节判定，不能将 AA 的 0AH 逻辑键直接与整个八位组比较。§9.11.2.10 要求忽略未知参数，仍须证明分帧。
* §9.11.4.12 和 §9.11.4.36 要求丢弃不支持的参数。Type 6 的 NOT_IN 行独立统计。按 §7.6.4.1、8.2.7.54.1、9.11.3.98 使用容器命名空间、理解要求和 TLV-E 边界，不得照搬外层 IEI 编码。已知但未完成的委托不能落入未知行。

<a id="cu-tests"></a>
#### 接收实验和回归

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52655922525) · [CSV + PB](https://github.com/odango-chan/jiesheng-codec/actions/runs/52655922525/artifacts/18200049540) · [choice.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/choice.py) · [sor_regions.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/sor_regions.py) · [unit.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/unit.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/replay.go)

在[上一轮](#rp-tests)延后 GAD 预检和两项最小值调整之上，用完整 Registration Accept 作隔离实验。固定外部内容仅为结构占位。每次只给出定时器和类型，遍历 256 个码。另给 SST 一个完整字节。

| 启用单值 | 补 SST 坐标 (5,8,8) | 仅头部精确回放 | 完整 SST 0、1 |
|---|---|---:|---|
| 否 | 否 | 0 | UNSUPPORTED_RULE |
| 否 | 是 | 0 | 均精确 |
| 是 | 否 | 6 | UNSUPPORTED_RULE |
| 是 | 是 | 6 | 均精确 |

两项都启用时，247 个备用码仍报 ONEOF_SELECTION，3 个载荷短缺报 TRUNCATED。类型 04 强填 SST 报 CONDITION_VIOLATION。仅接收的另一构建在规则长度内跳过多余尾部，保留原始规则头，单独过滤语义视图。247 个备用码全部忽略，6 个单值保留，3 个短值仍拒绝。原始 `[4,9,5]` 保留为 `[4,5]`。`00030104aa00020105` 得到 `[4,5]`。`0002010200020104` 在第一条报截短。过滤后的空列表不能推断清空。

Python 独立分帧模型对 1,024 个发送组合接受 9 个，拒绝 1,015 个。检查 768 组相邻项、3,096 个截断和 8 个短值接完整项。G 全部 154 个成员通过设置、序列化、选择与清除。501 个存根类对照一致。Pyright 命中 461 类、1,929 字段及 1 个关键字访问辅助函数。Buf 命中 427 个位置和 833 个规则键。

未修改的 R/G 投影在同一 Go 参考上比较 408 条样本、8,442 个前缀、598 个追加输入及编码诊断。样本 361 条解码成功，47 条拒绝。342 条编码成功，其中 339 条字节一致，19 条编码拒绝。两投影未见差异。干预构建改变支持域，单独计量。尚未验证全部父路径、完整协议过程、预算等价和有损回放。参见[证明义务](../../verification/formal/formal-verification.zh-CN.md#cu-proof)。

<a id="jr-nas"></a>
### 4.1.49 CHOICE 联合可达性与方向 · 提案及有限验证

沿用[成员基线](#cu-nas)。固定 Schema 2.4.0、Registry v8 与参考 Go 3cadb105。下文条号默认指 TS 24.501 V19.6.2。U 表示 UE 发出，D 表示网络发出，I 表示独立 IE 入口。发送角色与编解码操作正交。

#### 从类型图到使用位置

* [35 组](choice-joint-v8.csv)按真实 oneof 分组。[171 条路径](choice-paths-v8.csv)列出外层角色、外层值长区间、重复层数及路径字段上的条件引用。上界已按长度字段容量截断。列表实例不展开。每个实例都需重算父项和边界。
* 从 58 个消息可达 435 个定义、31 组、167 条路径（76 U，91 D）。补入 6 个独立 IE 入口后覆盖 461 个定义。新增 4 组来自 UPU 和 ECS。委托的载荷不会自动产生 PB 类型边。
* 6 个身份位置各排除 2 条 SUCI 子路径。SOR 确认排除 1 条 CMCI 路径。另有 1 条非 3GPP 延迟预算路径的包过滤器分区未定。剩余 157 条是候选。可选父项缺失、零项、零长度清除均不读取内部键。
* 用路径乘显式逻辑键，含 Type 6 的 252 个补集值，不含回退。相同头在不同组分别计数。应用本节选定的发送角色和必要条件，1,137 → 980，减少 157（13.8%）。按路径内不同成员去重后为 674。这里没有加入修订后的新行。保留候选仍可能违反过程、外部载荷或联合长度约束。

#### 可生成关系与保留声明

按[编译规则](../../design/schema/compilation-design.zh-CN.md#jr-load)反查 Registry 的 489 个目标绑定，还原 97 个成员条件引用。主选择器来自成员条件读取字段的唯一交集。27 组涉及 92 个成员，包括 Remote UE 的两组。交集只确定主来源。复合条件、补集、直接码值与方向限制全部保留。

另 8 组保留来源。Type6IeContainerEntry 保留内部命名空间和缺省字段。PacketFilterComponent 取线缆八位组。QosFlowParameter 的条件只约束方向。AdditionalParameter、MulticastMbsSessionInformation、ServiceLevelAaParameter、ServiceLevelAaServerAddress 和 Non3gppDevice 缺少唯一的条件来源。

按来源种类、字段和所属消息计，405 → 102 → 21。相对分组后再省 81（79.4%），相对 v8 共省 384（94.8%）。分母为标准化元数据属性。不得与 G 的行数、字节或条件键节省相加。清除并重建 154 个成员的来源和条件键后，确定性序列化与 G 的 Go 输入逐字节相同。

#### EPCO 的同码异义

按 §9.11.4.6 与 TS 24.008 V19.5.0 [§10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) 和 §10.5.6.3A，先按协议或容器命名空间解释标识。下表为容器，码为十六进制。w 是项长度字段的八位组数。

| 码 | U | D | w U/D |
|---|---|---|---|
| 0023 | 支持指示 | QoS 规则 | 1/2 |
| 0024 | 支持指示 | QoS 流描述 | 1/2 |
| 0030 | ATSSS 请求 | ATSSS 响应 | 1/2 |
| 0031 | DNS 安全指示 | DNS 安全信息 | 1/2 |
| 0032 | ECS 支持指示 | ECS 地址 | 1/2 |
| 0041 / 0051 / 0056 | AA / SDNAEPC EAP / UE 策略 | 同左 | 2/2 |

* 其余长度宽度默认 1。按方向遍历 131,072 个键，Registry 宽度全部一致。宽度不能推导载荷语义。7 U 与 8 D 中只去掉 16 个下行指示绑定，45 → 29。保留下行码，新增有界值行。协商支持属于过程前提。
* 0023/0024 上行发送长度为零，接收忽略多余内容。下行按值处理。长度 0–7 加后继 0041 的模型得到 2 个指示、14 个忽略、9 个达到下限和 7 个过短。224 个截断均未越界。项末端不能由下一标识猜测。
* Go 对两个方向的空内容都原样往返。上行多余内容和下行形状样本 `010006313101010101`、`012041010109` 均报 `INVALID_LENGTH`。0032 下行样本报 `ONEOF_SELECTION`。§9.11.4.34 的图与表对 ECS 两个半字节的顺序有冲突。交换后 256 个头中 108 个改变成员或命中状态。保留显式布局裁决，暂不猜测。

#### 身份链与 SUCI

按 [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4)、§5.5.1.2.2、§5.5.1.3.2、§5.5.2.2.1 和 §9.11.3.89，注册主身份、UE 发起注销、身份响应和中继请求的 SUCI 分支保留候选。额外 GUTI、两个下发 GUTI、业务请求的临时身份和安全模式完成的两个 PEI 位置排除 SUCI。投影按样例长度和角色筛选，注册与注销主身份排除 5G-S-TMSI。三层分别为 80 → 28、40 → 16、70 → 28。

1. 低 3 位为 1 才解释 SUCI。位 8、4 发送置零。位 5–7 为 SUPI 格式。格式 1–3 进入 NAI，不读取方案。接收对 4–7 按 0 解释。保留原码，禁止扩大普通发送域。
2. IMSI 的方案 0、1、2、12–15 有结构分支。3–11 保留。身份响应中 4 × 16 个原样样本都报剩余字节。只在副本改写解释位后，28 个结构往返，36 个选择失败。该试验不验证方案内容，也不证明原码已保真。4 个位置可额外产生 144 个归一化后的保留路径，未计入 927。
3. 中继请求先选 UE ID，再进入含内部长度的身份。§8.2.34 的 LV 与 §9.11.3.89 的类型 6 及双字节图示需要裁决。v8 外层长度占 1 字节时 `20 + 2 + n ≤ 255`，故 n 至多 233。禁止直接采用表中 65537 的上界。

#### Remote UE 复合键

[§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) 图、表 .2 同时适用于上行连接与断开列表。每项重新绑定两组键。

* ID 的低 3 位与位 4 联合选择。类型 1 和 2 的格式 0 取 NAI。仅类型 1 的格式 1 定义 64 位串并带 HPLMN。类型 2 的格式 1 缺少值编码，不能从 HPLMN 条件推导。类型 3 和 4 各自映射 IMEI、IMEISV。匹配两种格式位不代表两者均可发送。
* 协议低 3 位、UDP 位 5、TCP 位 4 构成另一键。IPv4 占 `4 + 4U + 4T` 字节，端口按 UDP 后接 TCP。IPv6 前缀占 8，Ethernet 占 6，协议 0、4 不带地址。表又把位 4–8 称为备用位。建议按图与四个 IPv4 明细分支解释。其他协议带端口标志保留待决。
* 16 × 32 个头按优先顺序分为 352 个含保留值、20 个未定义、84 个非 IPv4 标志待决、21 个 IPv4 带端口、35 个无标志候选。Go 原样往返 224 个，其中 84 个协议保留。此处 84 = 7 × 12，不等于前述待决集合。
* v8 项体长为 `3 + n + address + h`，h 为 0 或 3。按非空 NAI 字节串及固定身份长度枚举，9,878 个落入 11–255，296 个过长，126 个过短。列表值下限 13 不能推出每项下限 11。两项体长 6/11 与 11/6 都报范围错误，11/11 通过。该反例只涉及算术。两种列表各测计数 0、1、2 及长度 ±1，仅正确边界通过。

#### 其他组的联合限制

| 组与条文 | 父项、方向或局部形状 |
|---|---|
| SOR §9.11.3.51，UPU §9.11.3.53A，传输 §9.11.3.39–40 | SOR 的 4 组和 UPU 的 2 组复用各自的位 1。下行更新为 0，上行确认为 1。确认体 17，更新固定前缀 19。只有更新才检查 CMCI 或数据集。传输类型 4、6 省略原 IE 前 3 字节。8 个方向探针外层均通过，含 4 个方向冲突 |
| PEIPS / LP-WUSPS §5.3.25、§5.3.27、§9.11.3.80、§9.11.3.111 | 发送投影取请求概率 1，协商与更新的子组标识 0。两组各 6 → 3。LP-WUSPS 更新长度 0 不读键。值域另检 |
| TAI / 服务区 §9.11.3.9、§9.11.3.49 | 计数码 c 接收取 min(16,c+1)。类型 0、1、2 的部分列表长度为 4+3n、7、1+6n。类型 3 在 TAI 保留，在服务区忽略计数并把允许位解释为 0。累计存储上限 16 |
| PDU §6.4.1.2、§9.11.4.10 | 建立请求建议的接口标识限 IPv6，SI6LLA 为 0，长 9。下行形状为 5、9、13 加可选 16。仅枚举形状，需再核对会话 |
| 非 3GPP 设备 §9.11.4.41 | 父会话选择设备连接类型。IPv6 再选地址或前缀。双栈的 64 个控制头中 28 个含保留指示。其余按端口计数 1 和 255 扩展，固定一个标识字节时 36 个可容纳，45 个溢出 |
| ODACD §9.11.3.38，N3QAI §9.11.4.36 | 单个 DNN 组件，计数和统一长度取 1–255。1,171 个组合可容纳，21 个仅外层溢出，63,833 个条件长度溢出。单 QFI 的参数数量和统一宽度取 0–255，65,278 个落在总长区间，257 个过短，1 个溢出。尚未检查独立值约束 |
| CIoT §9.11.3.18B，N3IWF §9.11.3.93，MBS §9.11.4.30 | 上行 CIoT 的备用类型忽略。下行 N3IWF 的 IP 载荷为 4、16、20 字节，FQDN 单独定界。上行 MBS 的低 2 位标识类型与操作共用一字节，源和目的地址成对出现 |
| AA §9.11.2.10、§9.11.2.12，Type 6 §9.11.3.98 | AA 用高半字节匹配 A- 的 16 个头，地址仅在地址参数内选择。Type 6 先取内部 IEI 与 TLV-E 末端，不能以外层 IEI 替代 |

#### QoS 方向反例与规则修改建议

[§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 的规则操作、计数、两个尾字段存在位共 512 种组合。顺序排除 128 个保留操作、120 个操作 2/6 非零计数、51 个创建或删除尾部冲突、8 个操作 3/5 零计数。205 个通过这层结构筛选。创建和全部替换允许零个过滤器。删除过滤器取标识列表。建立接受按 §6.4.1.3 仅保留创建作为正常发送候选。Go 在补齐 PDU 地址后仍原样往返删除与操作 0、7。创建探针受 `R-QOSRULE-TRAILER-OCTETS` 阻断。

[§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) 的流操作、E 位和计数给出 189 个激活组合、1 个无列表删除、834 个排除。参数 07H 禁止 UE 发出。将 `R-QFD-EPS-BEARER-IDENTITY-MO` 的双向等价改为 `present(07H) ⇒ D`，以标识选择参数类型。建议发送采用 `NECESSARY_ONLY / ENCODE`。接收错误按过程另判。

隔离修改关系后，BOTH 与 ENCODE 都消除了 4 个下行的错误必填诊断。修改命令中的 5QI 是独立反例。另 3 条建立接受探针同时带有错误的规则操作。BOTH 仍在解码拒绝上行 07H。ENCODE 改为解码成功、再编码拒绝。该差异不计入迁移等价性。

#### 保留键的逐项处置

[571 条记录](choice-reserved-v8.csv)沿用[条文分类](#cu-nas)的 14 组。每行含条号、有序键、候选位置分布、完整探针、从零开始的字节下标、十六进制原始八位组和 Go 观察。按另一套固定偏移与掩码回读全部键。每键只测一个代表报文。routes 汇总所有保留路径，review 指向复核入口。outcome 的 D- 表示解码失败，独立于消息方向。

| 条文 | 控制字段 | 保留键（十进制） | 数量 |
|---|---|---|---:|
| [9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) | SUCI 方案 | 3–11 | 9 |
| [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | TAI | 3 | 1 |
| [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | ODACD | 3–255 | 253 |
| [9.11.3.53A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.53a) | UPU | 0, 6–15 | 11 |
| [9.11.3.80](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.80) | PEIPS | 2–7 | 6 |
| [9.11.3.93](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.93) | N3IWF | 0, 5–255 | 252 |
| [9.11.3.111](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.111) | LP-WUSPS | 2–7 | 6 |
| [9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | PDU | 0, 4–7 | 5 |
| [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | QoS | 0, 7 | 2 |
| [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | Remote ID | {0,5,6,7} × {0,1} | 8 |
| [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | Remote 协议 | {3,6,7} × {0,1} × {0,1} | 12 |
| [9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) | MBS | 0 | 1 |
| [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | PDU 类型 | 0, 4, 6, 7 | 4 |
| [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | I6APPI | 3 | 1 |

[TS 24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) 将保留值纳入 IE 语法错误。先核对特定条文、版本兼容和超长后缀例外，再按 TS 24.501 [§7.5](https://itecspec.com/3gpp/rel-19/24.501/s/7.5)、[§7.7](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) 确定责任区域。公共 Codec 返回有界证据和处置，不发送过程消息。

| 位置 | 关联数 | 接收复核 |
|---|---:|---|
| O | 871 | §7.7.1 按可选 IE 缺失处理。不得擅自只删内部成员。条件谓词不会自动把 O 变成 C |
| M | 36 | SUCI 的 9 个方案乘 4 个位置。§7.5.1 网络可尝试处理或忽略，忽略时建议回复原因 #96 |
| T6 | 3 | §7.7.3.1 在独立边界处按内部可选 IE 缺失处理。保留同容器其他项 |
| Q-O / Q-M | 4 / 2 | 用 §6.4.1.3、§6.3.2.4、§8.3.7 复核上下行、默认规则和语法错误。区分 QoS #84、过滤器 #45 与语义 #83。若进入 §7.5.3 的建立接受错误路径，UE 请求释放并带 #96 |
| I-IE | 11 | UPU 需交给下行更新合同。不能从外层成功推导内部接受 |

总计 927 个关联。560 个有类型探针中，532 个选择失败，13 个剩余字节（PDU 5、Remote ID 8），15 个原样往返。最后一组含 QoS 操作 0、7，Remote 协议 3、6、7 各 4 种标志，以及 I6APPI=3。必须在无载荷处理前判别保留值。另 11 个 UPU 仅外层往返。11 个相邻对照均原样往返。另测 231 个落入回退成员的保留包过滤器标识，全部报 `UNSUPPORTED_RULE`。它们不属于 571 个未命中键，也没有可独立跳过的组件长度。

<a id="jr-tests"></a>

#### 差分验证与范围

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276) · [CSV / PB](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276/artifacts/18203106896) · [Go logs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276/artifacts/18202309326) · [joint.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/joint.py) · [cones.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/cones.py) · [joint_vectors.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/joint_vectors.py) · [verdict.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/verdict.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/replay.go)

* 33 组按每组 256 个八位组核对位片提取和重组，共 8,448 次。另测线缆直接取值和双字节 EPCO。逻辑键总数仍为 68,032。
* G 的 461 个 Python 类、1,930 个字段通过。沿路径置值、序列化、读回 830 个成员实例，清除父边 2,571 次。Pyright 定位 461 个类、1,929 个字段及 1 个关键字适配入口。Buf 定位 427 个位置和 833 条规则。测试使用语言服务器。新反向索引的编辑器入口仍待实现。
* 对比 R 和重建的 G，1,653 个定向探针中 325 个解码成功且原样重编码，1,328 个拒绝。消息类型、确定性 PB 值、编码结果和结构化诊断无差异。408 条语料含 299 种输入，361 条解码成功，342 条编码成功，339 条逐字节还原。另比对 8,442 个前缀和 598 个追加样本。迁移未见差异。
* [JR-P1–P6](../../verification/formal/formal-verification.zh-CN.md#jr-proof) 仍开放。优先拆分 EPCO 行、SUCI 接收解释和 QoS 发送限制。保留 Remote 标志、ECS 位序、中继长度与外部载荷待决项。等价性仅针对声明重建，协议修订另设验收域。

<a id="ot-nas"></a>
### 4.1.50 H · 消除显式 SELECT 与开放类型定界 · 提案及有限验证

沿用[联合审计](#jr-nas)的固定输入。R 是原始快照，G 是上轮 Registry 投影，H 是[无选择器声明的候选写法](../../design/schema/language-design.zh-CN.md#ot-author)。先保持 v8 行为，再单独检验协议修订。条号默认使用 TS 24.501 V19.6.2。TS 24.007 和 TS 24.008 使用 V19.5.0。

#### 全量声明与可恢复信息

G 有 10 条 SELECT，涉及 77 个成员。与上轮 8 组例外只重合 7 组。两个 IPv6 选择和 N3QAI 已有条件证据。Type 6 的 5 个成员仍各自声明内嵌来源。H 从 25 组的成员删除 92 个来源属性，另删除全部 10 条 SELECT 及扩展定义。保留 57 个 CASE。

[35 组证据](choice-sources-v8.csv)逐组列出来源、旧类型分类、回退号与成员数。28 组从条件交集取得字段，其中 Type 6 仍需内嵌命名空间标记。2 组来自长度宽度关联，1 组来自判别八位组步骤，4 组需显式绑定枚举类型。

| 原 8 组 | 来源证据及限制 |
|---|---|
| AdditionalParameter | 长度派生指向宽度规则。16 个方向行读取 container_identifier。先区分协议与容器 |
| ServiceLevelAaParameter | 宽度规则读取 parameter_type。A- 的值与键共享头 |
| PacketFilterComponent | 布局先读 1 个判别八位组，再进入同组。无同级字段 |
| Type6IeContainerEntry | 条件交集得到 iei。明确内嵌作用域，并保留旧所属消息属性的缺省态 |
| QosFlowParameter | 绑定 QosFlowParameterIdentifier。07H 的方向条件独立 |
| MulticastMbsSessionInformation | 绑定 MulticastMbsSessionIdType。§9.11.4.30 低 2 位为标识类型，位 3–4 为操作。不能按宽度选字段 |
| ServiceLevelAaServerAddress | 绑定 ServerAddressType。§9.11.2.12 的备用值有接收动作 |
| Non3gppDevice | 绑定直接父实例的 Non3gppPduSessionType。不可跨设备列表查找 |

H 将 11 行 domain 注入同一 Registry 输入。保留 4 个类型关联、1 个命名空间标记、9 个旧分类和 5 个回退目标。各行可含多列。这些信息计入成本。原 833 条规则不变。生成的链接文件使用文件选项承载关联。实验只支持固定的单包与已检查表达式片段。不能由原始 833 条规则无条件推导所有语义。

| 计量，字节 | G | H | H − G |
|---|---:|---:|---:|
| 消息与 IE 输入 | 528,540 | 524,283 | −4,257 |
| Registry 输入 | 1,180,429 | 1,181,436 | +1,007 |
| 上述输入合计 | 1,708,969 | 1,705,719 | −3,250 |
| 生成的 schema 目录 PB 源文件 | 1,857,734 | 1,854,618 | −3,116 |
| 含导入的描述符集 | 1,049,234 | 1,047,791 | −1,443 |

消息输入的差额为 SELECT 的 1,400 与成员属性的 2,857。合计净省 0.19%，含原注释。各层口径独立。不计编译器代码。收益主要是取消重复来源。保留 [V 示例](../../design/schema/language-design.zh-CN.md#rel-author)供迁移对照。

#### 五个回退成员与独立边界

[成员表](choices-v8.csv)给出逻辑域。5 个回退共 66,503 个逻辑命中。下表区分候选载体与协议接收动作。Type 6 另有显式补集。

| 组 | 回退命中 | 边界与修订 |
|---|---:|---|
| AdditionalParameter | 65,533 | 按方向和标识取长度宽度。仅已确认的容器域内才可按项忽略不支持的内容。下行 0023H、0024H 必须脱离指示分支 |
| PacketFilterComponent | 231 | [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 定义 25 个码，其余保留。禁止独立跳过未知组件 |
| QosFlowParameter | 249 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) 定义 01–07。长度 1 字节。不支持的参数按项丢弃，仍消耗原始计数 |
| ServiceLevelAaParameter | 249 | [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) 的 A- 覆盖 16 个头。完整八位组只有 234 个未列出值。先按 IEI 形状定界 |
| N3qaiParameter | 241 | [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) 定义 01–0F。按 1 字节内容长度丢弃不支持的参数，保持同一 QFI 列表内后继参数 |

**EPCO。** 按 [TS 24.008 §10.5.6.3A](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3a) 与[表 10.5.154](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1)，每方向有 69 个单列的容器码。上行 23 个保留，另有 0004H 不支持。下行 11 个保留。FF00H–FFFFH 共 256 个运营商码。另列 C021H、C023H、C223H、8021H 四个协议标识。模型中剩余 65,207 个未列出值，不能据此判定它们都是容器或保留值。协议项固定用 1 字节长度。容器宽度见[方向表](#jr-nas)。阶段未知时不得试读两种长度后择优。

**包过滤器。** 过滤器长度覆盖全部组件。已知码中 24 种值长度固定，91H 由项数和内部长度决定。01H 匹配全部时必须独占长度 1 的过滤器。构造保留标识后接 40H 和两个字节的样本。231 个样本均报不支持。40H 可能只是未知数据。不得假设它开启端口字段。错误上交给过滤器及其所属规则。按 §6.4.1.3 和 §6.3.2.4 区分过滤器语法与规则语法。

**AA。** 按 [TS 24.007 §11.2.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.4) 的 5GS 形状建模，未列出值有 112 个单八位组、107 个短长度和 15 个扩展长度。此处只证明几何边界。仍需核对 §7.6.1 和 §9.11.2.10 的处置范围。A- 的低 4 位不属于标识。[§9.11.2.17](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.17) 要求位 2–4 发送置零，位 1 的零值保留。16 个头中 8 个最低位为零。A0 是额外的保留位反例。正常发送对照用 A1。

**Type 6。** [§9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) 允许内部 IEI 使用 00–FF，统一为 TLV-E。按[表 8.2.7.54.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1)，01、02、03、04 的总长分别为 15–1787、17–38611、3–808、3–808。即使 IEI 高位为 1 也要读双字节长度。

[§7.6.4](https://itecspec.com/3gpp/rel-19/24.501/s/7.6) 与 [TS 24.007 §11.2.5](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.5) 将 252 个补集值拆成 250 个有界忽略和 2 个必须理解的 IEI（7E、7F）。后者上交 §7.5。7C、7D 另有旧版本兼容条件。重复未授权时仅处理首次。非必须理解的乱序项忽略。已知项语法错误按 §7.7.3.1 仅撤销该可选项。修订 R-TYPE-6-IE-CONTAINER-VARIANT 的统一忽略说明。保留原始内容不代表允许重发。

#### 15 个保留键的处置试验

[逐键清单](choice-policy-v8.csv)给出条文、外层字段、从零开始的偏移、原始八位组、输入、发送判定、接收投影及带相邻 IE 的对照。键为十进制。十六进制报文均为构造样本。

| 控制域 | 位置 | 条文与判断 |
|---|---|---|
| 操作 0、7 | 上行修改请求 7A | §9.11.4.13 位 6–8 明确保留。操作 2、6 才有零过滤器的特定规则。不得把保留操作解释为省略列表 |
| 协议 3、6、7 × 4 个标志对 | 上行 Remote UE Report 76 | [§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) 低 3 位已决定保留。键按协议、UDP、TCP 排列。位 4、5 的争议不改变这 12 个结论。协议 0、4 才明确省略地址 |
| I6APPI = 3 | 上行修改请求 7C | [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) 双栈控制位 4–5 的 11 保留。00 无值，01 地址，10 前缀 |

* [TS 24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) 将保留值归入语法错误。[§8.3.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7) 和 [§8.3.19](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.19) 将这些位置列为 O。按 [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) 的一般规则在有效视图撤销整个可选 IE。保留诊断供过程层处理。§6.4.2.4 的拒绝原因不由静态键直接生成。下行授权规则及必需 IE 必须另判。
* 参考实现原样往返全部 15 个。隔离适配器遍历已解码的枚举字段，发送前拒绝且无输出。接收时复制消息并清除错误 IE。分别使用原报文和带相邻 IE 的报文。30 次验证均与缺失该 IE 的对照值及字节一致，原对象未改。该实验仅处理已成功解码的样本，未实现通用解码器内的失败恢复。
* 11 个相邻键对照中 9 个原样通过。操作 6 无尾时参考实现报缺少优先级，带两个尾字节时报长度错误。两者均未到达适配器。另发现 A0 在独立 AA 与两个方向的 EPCO 均原样通过。A2–AF 重编码成 A0 或 A1。该位域问题不计入前述 15 个，也未在适配器中修复。

<a id="ot-tests"></a>

#### 实验复核

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232) · [PB / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232/artifacts/18203447771) · [Go / IDE](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232/artifacts/18203023805) · [domains.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/domains.py) · [open_rows.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/open_rows.py) · [h_nav.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/h_nav.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/replay.go)

1. 直接比较 R 与 H 的类、字段、oneof 形状及字段存在性。G 与 H 的结构比较恰有 10 个消息的 oneof 选项变化。1,930 个标准化字段、501 个存根类语法树一致。拒绝 8 种错误合同。把 MBS 的枚举换成同宽 MbsOperation 仍可解析，但改变 3 个来源。需要条文对照检查语义角色。
2. Pyright 定位 461 个类、1,929 个字段及 1 个关键字适配入口。生成索引另测 34 个来源字段、149 个普通成员及 5 个回退成员。线缆八位组没有 PB 字段。Buf 定位 427 个 IE 位置和 833 个规则键。未验证从 Registry 字符串直接跳转。
3. 定界模型检查 132,048 对相邻项和 527,270 次截断。EPCO 部分假定已进入容器阶段。Type 6 模型另测 252 个补集键及重复、乱序、过短和截断。Go 对附带 03 的全部补集项原样往返，包括 7E、7F。另一个过短 01 后接 04 的样本发生重编码变化。
4. [开放项结果](choice-open-v8.csv)覆盖 1,388 个探针，280 个解码成功，265 个字节往返，1,108 个拒绝。全部 249 个未知流参数报选择失败，241 个 N3QAI 探针报不支持。EPCO 两方向各 76 个中间项形状探针均拒绝。固定内容不等于合法载荷。另有 4 个单项对照。拒绝类别不能单独证明错误根因。
5. 同一参考引擎下，R 与 H 的新增探针、前轮 1,653 个探针、408 条原始语料、8,442 个前缀与 598 个追加样本未见迁移差异。原始语料仍有 47 个解码失败、19 个编码失败，339 个原样往返。对比包括消息类型、确定性 PB 值、编码结果和结构化错误。政策实验独立计量。[OT-P1–P6](../../verification/formal/formal-verification.zh-CN.md#ot-proof) 仍开放。

<a id="oc-nas"></a>
### 4.1.51 I · 删除 CASE 与对象行处置 · 提案和有限实验

沿用 [H](#ot-nas) 的固定输入和版本。R 是原始快照。I 是[对象集候选](../../design/schema/language-design.zh-CN.md#oc-author)。兼容迁移和协议修订单独验证。以下章节号默认指 TS 24.501 V19.6.2。

#### 57 个字段选项与 11 个域逐组核对

[成员台账](choice-cases-v8.csv) 列出 PB 号、类型、来源、十进制键、条件与旧分类。[H 来源](choice-sources-v8.csv) 覆盖全部 35 组。下表代码用十六进制。按限定组名关联。

| H 域 | CASE | I 的独立依据与保留项 |
|---|---:|---|
| Ipv6ConnectionInformation | 2 | [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) I6ATI 0 地址、1 前缀。由等值守卫恢复，删除域 |
| Ipv4v6ConnectionInformation | 2 | 同条 I6APPI 1 地址、2 前缀，0 缺席、3 保留。删除域 |
| AdditionalParameter | 3 | [24.008 表 10.5.154](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) 0023、0024、0041。保留余集 15。前两项上行仅支持指示，下行有内容 |
| PacketFilterComponent | 25 | [表 9.11.4.13.1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 逐码核对。字段 19–22 对应 8A、86、8B、87。保留余集 99，禁止猜长 |
| QosFlowParameter | 7 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) 01–07。保留枚举与余集 15。07 禁止 UE 在移动发起的 5GSM 消息中发送 |
| ServiceLevelAaParameter | 7 | §9.11.2.10 10、20、30、40、70、A-、50。保留余集 15。A- 只占高半字节 |
| ServiceLevelAaServerAddress | 4 | [§9.11.2.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.12) 01–04。保留枚举，多项同为 bytes |
| MulticastMbsSessionInformation | 3 | [§9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) 1–3。保留枚举，隔离操作位 |
| Non3gppDevice | 4 | §9.11.4.41 1、2、3、5。保留直接父级类型关联，跳过保留值 4 |
| N3qaiParameter | 0 | [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) 保留余集 18。按长度丢弃不支持的参数 |
| Type6IeContainerEntry | 0 | [§9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) 保留嵌入命名空间。沿用 H 的 250 与 2 分流 |

删除 57 个 CASE 和扩展定义。4 项由现有条件恢复，53 对显式关联进入 7 个域。保留 9 个域，含 4 个类型、5 个余集目标与 1 个嵌入标志。9 处 code_kind 共 8 个不同值，移到独立 v8 导出器。原有 833 条规则不变。两处 LP-WUSPS 与四处 Type 6 的内联 code 不在这 57 项中。

| 字节，保留原注释 | H | I | I − H |
|---|---:|---:|---:|
| 消息与 IE 输入 | 524,283 | 523,187 | −1,096 |
| Registry | 1,181,436 | 1,181,281 | −155 |
| 上述合计 | 1,705,719 | 1,704,468 | −1,251 |
| 生成 PB 源码 | 1,854,618 | 1,854,438 | −180 |
| 含导入描述符 | 1,047,791 | 1,047,330 | −461 |

作者输入相较 H 减少 0.073%，相较 G 减少 4,501 字节。额外的[处置表](choice-actions-v8.csv) 共 25 行数据、1,683 字节。若一起交付则为 1,706,151 字节，比 H 多 432。另计兼容模块 1,134 字节。编译和测试代码不在声明计量内。推荐依据是独立的选择和接收语义。

#### 统一处置行的适用范围

组和限定域选中行。行给出分类、所需边界、发送约束、接收动作和条款。先识别形状，再区分已知或未知。保留值可出现在已知类型内部。匹配全部过滤器是有成员的零字节值。操作 6 根本不选择列表。丢弃一项仍计入原始出现次数。不得把忽略项自动发回。

表中域名是限定条件的简写。CI 校验行归属、唯一性和处置约束。AA 与操作 6 运行专用解释器。其余沿用 [H](#ot-nas) 的分域证据。尚无通用条件求解器。余集载体不授权任意跳过。特别地，过滤器组件无法独立定界，必须上报。

#### AA 的 16 种低半字节

1. [表 9.11.2.10.1](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) 将 §7.6.1、7.6.3、7.7.1 应用于容器内参数。A- 是单字节类型。已知键与位 1 的合法性分开处理。
2. [§9.11.2.17](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.17) 将 SLAPI 零保留。[24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) 归为语法错误。A0、A2、A4、A6、A8、AA、AC、AE 禁发。按 [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) 在有效视图去掉本参数。保留原始记录和相邻有效参数。
3. [24.007 §11.1](https://itecspec.com/3gpp/rel-19/24.007/s/11.1) 允许接收备用位的两种取值。位 2–4 发送置零。A1、A3、A5、A7、A9、AB、AD、AF 均可表示待执行。规范发送只生成 A1。
4. [§7.6.3](https://itecspec.com/3gpp/rel-19/24.501/s/7.6) 限制未授权重复。按首次出现记录，A0 A1 不恢复第二项。A1 A0 留下首项。未知 B0 不吞并 A1。截断 70 不提交局部结果。全部参数被忽略时不合成空容器。

对 [§8.3.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7) 和 [§8.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.9) 分别测试独立 72 与 EPCO 0041。64 项中旧引擎接受全部，修订模型移除 32，规范化 28，保持 4。另测 14 个相邻或截断样本。方向只用于构造测试，未判定过程是否允许发送该容器。

<a id="oc-qos"></a>
#### QoS 操作 6 与尾部段

[表 9.11.4.13.1 和图 9.11.4.13.2](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 指定高三位 110，位 5 为 DQR，低四位计数为 0。过滤器列表为空。保留 R-COUNT-QOSRULE-PACKET-FILTERS 的常量和 R-QOSRULE-PACKET-FILTER-LIST-VARIANT 的分支。无成员时仍要结束逻辑块。

| 操作 | 优先级、QFI 段存在位 | 规则 |
|---|---|---|
| 1 | 11 | 新建两段必带 |
| 2 | 00 | 删除禁止两段 |
| 3–6 | 00, 10, 11 | 修改按结构允许连续前缀。注 1 禁止 01 |

6 × 4 共 24 个抽象组合。按此结构解释允许 14，旧双向条件允许 6。差异为 8。操作 6 的 3 种长度分别为 1、2、3，从操作字节起算。单尾只能解释为优先级。它不证明实际过程允许空修改。[§6.3.2.4](https://itecspec.com/3gpp/rel-19/24.501/s/6.3.2.4) 另查原规则是否存在、DQR 是否相符和结果优先级等。接收方不得仅根据键选择过程原因。

修订 R-QOSRULE-PRECEDENCE 与 R-QOSRULE-QFI-OCTET 时分离允许与必需。保持新建、删除约束。将第二段作为整字节处理。第一段显式宽 8，排除十进制 80。第二段位 8 备用，位 7 上行表示隔离请求、下行备用。低 6 位是 QFI。网络禁发零。上行零仅表示未分配。显式零与字段缺席不同。

**隔离因果对照。** 在 [decode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/decode.go) 与 [encode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/encode.go) 中，布局跳过已交给 Placement 的字段。[placement_segment.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/placement_segment.go) 要求字段锚点匹配已选成员。操作 6 跳过两个成员。尾部没有触发者。

在上行 2e0101c9、IE 7A、QRI 01、操作 C0 下测试下表。每次重新计算两层长度。对照中的必要条件仅用于定位。全局放宽会削弱新建约束。

| 累积干预 | 无尾 | 尾 01 | 尾 0101 |
|---|---|---|---|
| I 兼容 | MISSING_MANDATORY | INVALID_LENGTH | INVALID_LENGTH |
| 3 个绑定改必要 | exact | INVALID_LENGTH | INVALID_LENGTH |
| 增加空块结束与剩余长度判断 | exact | UNSUPPORTED_RULE | UNSUPPORTED_RULE |
| 优先级段坐标 1/8/8 | exact | exact | INVALID_DESCRIPTOR |
| 明确第二段位 8 备用 | exact | exact | exact |

16 组干预交叉比较 4 种执行路径与 4 种描述符。旧路径在第 4 字节结束，双尾声明到第 6 字节。恢复触发后先报第一段缺位宽，再报第二段相对位 0 未覆盖。只为该段声明高位备用后，双尾后接第二条删除规则也可往返。尾 0181 规范化为 0101。此定位实验仍误收 50、503F 中的保留优先级，并以 QFI 下界 1 拒绝上行 0000。以下独立模型另行处理。禁止将定位用描述符作为发布修订。

<a id="oc-tests"></a>
#### 复核与验证边界

[隔离脚本](https://github.com/odango-chan/jiesheng-codec/tree/d291f817adff3c0cf0b8cf1956a764a6e75d4a71/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52664308788) · [线缆台账](choice-tails-v8.csv)

1. 58 消息、461 结构、1,930 字段、35 组 154 成员、833 规则。H 与 I 的归一化选项、位置、结果清单相同。与 R 比较 501 个生成类存根语法树。7 个坏表被拒。交换两个有效键结构合法，差分发现 2 个变化。
2. Pyright 定位 461 类、1,929 直接字段与 1 个适配入口。生成索引再定位 34 个来源、149 个普通成员、5 个回退成员。Buf 定位 833 个规则键与 427 个 IE 位置。数字映射和原始 Registry 文本没有原生定义跳转。
3. R 与 I 经相同 Go 引擎比较消息、确定性 PB、编码输出和结构化错误。408 样本、8,442 前缀、598 追加、既有 1,653 与 1,388 探针、新增 794 探针均无迁移差异。原样本仍有 47 解码失败、19 编码失败、3 重编码不同、339 逐字节一致。
4. 新探针中旧引擎接受 74，拒绝 720。台账记录 792 个协议对照，排除 2 个删除控制。704 项操作 6 网格覆盖双方向、两种 DQR、16 个计数、11 种尾部。旧路径全部拒绝。独立结构模型拒绝 674，保留 24，规范化 6。10 个相邻规则测试中 6 个保持下一条边界，4 个失败。另查 8 种方向与尾段存在组合，优先级和末字节各 512 种，截断前缀 12 个。
5. 协议模型只覆盖列明的片段。有效列是参数体或当前规则。原始输入保留完整消息。方向由消息路径确定。未证明一般等价性、全量过程合规或 Rust 实现正确性。[OC-P1–P6](../../verification/formal/formal-verification.zh-CN.md#oc-proof) 均开放。

<a id="ub-nas"></a>
### 4.1.52 J · 类型复用、统一处置与有效末尾 · 提案和有限实验

沿用 [I](#oc-nas) 的快照、版本和差分口径。J 试验[统一对象行](../../design/schema/language-design.zh-CN.md#ub-author)。以 TS 24.501 V19.6.2 为准。研究两个独立问题。类型是否唯一决定线缆键？前一块缺席时如何确定后继起点？

#### 按用途恢复关联

[59 项台账](choice-bindings-v8.csv) 中 set 表示 53 项显式关联，guard 表示 6 项枚举恢复。type_keys 是同一载荷类型在这 53 项中的键。all_type_uses 在全部 1,930 个字段中计量。scalar12 表示 PB bytes，scalar13 表示 uint32。

| 载荷类型 | 类型数 | 成员数 | 结论 |
|---|---:|---:|---|
| 当前单键、单次使用 | 22 | 22 | 无复用收益。分离声明只会移动相同信息 |
| 当前单键、另有使用 | 4 | 4 | ServiceLevelAaContainer、Tmgi、FiveQi、AveragingWindow 各出现 12、2、2、2 次。其他位置不继承当前角色 |
| 双键 | 10 | 20 | 包括 EPCO 两种支持指示、远端与本地端口 |
| 三键 | 1 | 3 | AA 服务器地址中的 bytes |
| 四键 | 1 | 4 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) QosFlowBitRate 对应 02–05，区分 GFBR、MFBR 与方向 |

38 个载荷类型中有 12 个冲突，影响 27 个成员。即使按组限定类型也无法消除组内歧义。保留 53 个语义关联。按 PB 号和键同时递增的显式区间压缩。6 个区间覆盖 26 项，另有 27 个单项，共 33 个书写项。连续是显式契约。不得推断未来扩展。

* [§9.11.3.111](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.111) 的 LP-WUSPS 高 3 位给出 0 和 1。低 5 位独立解释。分组号 31 仍为保留值。
* [表 8.2.7.54.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1) 的 Type 6 嵌入键 01–04 均由单元素 IN 恢复。03、04 载荷同型。保留独立的余集与必须理解判断。

#### 成本和兼容范围

将 [25 条处置](choice-actions-v8.csv) 合并到 Registry。域行由 9 增至 13，含 7 张成员表、4 个枚举关联、5 个余集目标、1 个嵌入标志和 25 个动作。加载后可重建全部 25 行，按组与谓词比较，忽略文件顺序。原 833 条规则不变。

| 字节 | I 含独立处置表 | J | J − I |
|---|---:|---:|---:|
| 消息与 IE 输入 | 523,187 | 523,127 | −60 |
| Registry | 1,181,281 | 1,182,586 | +1,305 |
| 独立处置输入 | 1,683 | 0 | −1,683 |
| 作者输入合计 | 1,706,151 | 1,705,713 | −438 |
| 生成 PB 源码 | 1,854,438 | 1,858,158 | +3,720 |
| 含导入描述符 | 1,047,330 | 1,049,031 | +1,701 |

合并节省 291 字节，连续区间节省 87，删除内联 code 节省 60。较不含处置表的 I 多 1,245 字节。J 的描述符携带动作。原生跳转不能解析数字映射。优先保留限定关系和可读性。区间语法可选。

<a id="ub-layout"></a>
#### 全量布局与 Placement

[205 条布局](choice-layouts-v8.csv) 对应 205 个元素类型。按 Registry 标记，203 条可执行，UnknownAdditionalParameter 为外部委托，Non3gppDelayBudgetEntry 不完整。905 个步骤含字段 447、结束 205、重复元素 80、长度 79、条件块 64、变体 29 和判别字节 1。递归遍历校验 297 次步骤引用。35 条布局有条件块，最大嵌套深度为 1。

53 个 CONTAINER_END 分布在 52 条布局中。只有 cag_ids 后面还有可能耗字节的步骤。未交给 Placement 的普通 FIELD 中，筛出 1 个缺宽标量。坐标重叠筛查仅对同一布局有坐标的非选择、非 Placement 字段进行，未发现冲突。该筛查不比较嵌套坐标系。

[10 条 Placement](choice-placements-v8.csv) 含 24 段、27 字段。9 个所有者有对应元素布局。PduAddress 使用独立的值路径。段级证据包括 5 个完整固定位段、3 个布局长度、7 个子结构、2 个列表、3 个字节串、1 个委托、2 个无坐标标量和 1 个位空洞。空白的布局列表示没有该所有者的直接布局。

| 所有者与原文 | 段数 | 依据和裁决 |
|---|---:|---|
| [QosRule §9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | 2 | [操作 6](#oc-qos) 的空块仍须完成。优先级宽 8。第二段最高位备用 |
| [CipheringDataSet §9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | 8 | c0 长度上限 16。两组长度半字节共享各自的备用半字节。有效时间委托 5 字节。TAI 长度零有含义 |
| [LadnInformationEntry §9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | 2 | DNN 和 TAI 列表各有长度。两个条目可分别定界 |
| [NssrgValuesForSnssai §9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | 1 | 注 3 限制 16。收到 17 项应保留前 16。旧引擎原样回写全部 |
| [ExtendedCagInformationListEntry §9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | 2 | LCI 控制长度。CAILI 蕴含 LCI。注 4 允许长度缺席时仍有普通 ID |
| [NsagEntry §9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | 2 | 在 S-NSSAI 列表实际末尾读优先级 1 字节，随后按当前条目剩余长度决定 TAI |
| [ExtendedLadnEntry §9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | 4 | DNN、S-NSSAI 与 TAI 分别定界。单双条目均可往返 |
| [OnDemandNssaiInformation §9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | 1 | 可选定时器为 3 字节。缺席、完整通过。残留 1 或 2 字节截断 |
| [PduAddress §9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | 1 | SI6LLA 指示 16 字节。上行必须清零。仅用下行结构探针 |
| [ProtocolDescriptionEntry §9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | 1 | HEIPI 与 PILPI 独立。长度 1 表示删除。注 2 将存在的列表限定为 1 项 |

#### 两种独立的空块反例

**扩展 CAG。** 以 LCI、CAILI 为序。00 时普通 ID 列表可用本条目的终点。10 时长度限定普通列表。11 时必须先截取普通列表，再按第二长度截取附加列表。01 违反 CAILI 蕴含 LCI。即使外层还有下一个 PLMN，也不得跨越当前条目的长度。

原 [decode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/decode.go) 和 [encode.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/encode.go) 在未找到独立列表长度且列表非静态末项时拒绝。对 00 提供后继不活动的证据后，24 个样本中逐字节一致由 4 增为 14。新增的 10 个包括首项 00 的 6 个和后继条目 00 的 4 个。保留 6 个非法标志控制。另有 4 个带显式零长度的样本被下界 4 拒绝。注 2 规定没有允许的 ID 时条目内容长度为 4。只有附加 ID 时普通列表能否显式为零仍须单独裁定。

**RTP。** 29 项中，17 个普通、相邻或删除控制逐字节一致。8 个缺失扩展或截短列表被拒。4 个双条目反例也能往返，违反本版本发送重数。独立解析器先按两个长度定界，按每项的数量消费类型，再要求存在的列表恰含 1 项。不得据此推断接收方必须拒绝整条消息。

<a id="ub-tests"></a>
#### 验证与证据范围
[脚本](https://github.com/odango-chan/jiesheng-codec/tree/e72669c86322fb0242355eead167f64c9b1e24b4/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52666976690) · [103 项探针](choice-anchors-v8.csv)

**兼容迁移。** 58 个消息、461 个结构、35 组选择和 154 个成员。比较 I 与 J 的 1,930 个归一化字段、位置信息和结果清单。R 与 J 的 501 个生成类存根语法树相同。Pyright 定位 461 类、1,929 个直接字段和 1 个适配入口。生成索引定位 34 个来源、149 个普通成员与 5 个余集成员。Buf 定位 833 个规则键和 427 个 IE 使用位置。

相同 Go 引擎对 R 和 J 比较确定性 PB、消息类型、编码输出和结构化错误。408 条样本、8,442 条前缀、598 条追加、既有 1,653、1,388、794 项以及新增 103 项均无迁移差异。新增样本中 37 项原样往返，65 项解码失败，1 项编码失败。原始 408 条中仍有 47 条解码失败、19 条编码失败、3 条重编码不同、339 条逐字节一致。

**分层干预。** 台账中 legacy 为未干预结果。cag_nsag_absolute 只改变 CAG 有效末尾判断与 NSAG 的优先级坐标。relative_widths 再按实际游标定位优先级，补顺序计数宽度及两个定长字节串的长度范围。fixed_named 最后补充固定位坐标，并在普通 LADN 的边界分析中认可两个命名长度。每列使用同一组输入。

* NSAG 取优先级 0、1、255，分别组合有无 TAI、有无相邻条目。初始 12 个样本都因缺宽失败。仅指定第一字节的绝对坐标时，12 项均在 TAI 长度检查失败。改用当前游标后 12 项逐字节往返。
* [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) 的 N3QAI 参数计数紧随可变 QFI 列表，宽 8 位。只给出宽度，省略固定起点。12 项中 7 项恢复往返，另 5 项先被外层长度拒绝。
* 区分合法语法和过程适用性。PDU 地址使用合成删除规则隔离后续 IE。c0 组只使用不透明的合成字节。expect 列记录构造目的。structure 和 probe 不能作为协议合法性标签。exact 只表示收发字节一致。
* 普通 LADN 两条目可以解码。编码侧 [layout_nested.go](https://github.com/odango-chan/nas-codec/blob/3cadb1057beb3359c482086eae0d3fa986ab2e21/layout_nested.go) 保守地将无固定位宽的字节串判为可能用尽父区间。只在确认 DNN、TAI 各自引用对应长度后认可其边界，该样本恢复往返。
* PDU 地址的独立值路径不能执行顺序 Placement 段。仅指定 16 字节长度仍失败。补充段内坐标 1/8/128 后，3 个携带尾部的下行结构样本恢复往返。此处未验证会话状态和地址分配条件。
* CipheringDataSet 尚未闭合。c0 长度 0 和 1 的合成样本未满足 IE 最小总长 34。长度 2 和 16 的样本在补足字段定长后仍报告截断。需要逐条目跟踪段起点、父上界及结束游标。不能据此更改 c0 本身的取值下界。

四列逐字节往返数分别为 37、47、66、70。最后一列比原始路径新增 33 项。其余 33 项包含负例和未解决路径。本组保留原 QoS 操作 6 控制，专用干预见 [I](#oc-qos)。同样保留 RTP 双条目和 NSSRG 超量反例。往返数不能当作符合率。

**适用边界。** 导入器从 I 迁移输入，J 从自身 Registry 编译动作。25 行比较验证声明可重建。尚未证明所有动作谓词互斥且完备。编译实验仅覆盖单包、限定组和已识别的单值条件。按名称限定的干预仅作诊断。不得作为生产分派。原始 Go、冻结 Schema 与 Rust 运行时均未改动。[UB-P1–P6](../../verification/formal/formal-verification.zh-CN.md#ub-proof) 均开放。

<a id="pe-nas"></a>
### 4.1.53 L · 取消 Placement 的条件 · 提案

沿用 [J](#ub-nas) 的输入快照。按[单一顺序](../../design/schema/language-design.zh-CN.md#pe-author)编译。目标是独立的新 Schema。无需兼容旧规则编号、重建段或保存锚点。历史引擎用于定位差异。以下条款均来自 TS 24.501 V19.6.2，另有注明者除外。

#### 顺序审计

先从 823 条规则生成步骤流。再用历史表核对成员和直接前驱。折叠真实 CHOICE，忽略合成 optional 分组。按连续坐标识别共享载体候选。这个静态检查不证明条件相容。下表的段号只供对照[逐段记录](choice-recovery-v8.csv)。位置从 1 开始。前后列仅表示词法顺序。

| 所有者 | 段 | 条款 | 独立证据和有效后继 |
|---|---|---|---|
| QosRule | 1–2 | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | 过滤器分支汇合后按操作与规则余量判定。优先级占 1 字节。后一个载体为备用位、隔离位及 6 位 QFI。新建带两项，删除无尾。修改域见 [I](#oc-qos)。 |
| CipheringDataSet | 1–8 | [9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) | 两个局部长度载体及各自掩码，固定委托、时长、TAI 长度和值。无逐组外层长度。 |
| LadnInformationEntry | 1–2 | [9.11.3.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.30) | DNN 和 TAI 各自定长于其长度前缀。子项返回后可继续下一条。 |
| NssrgValuesForSnssai | 1 | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | S-NSSAI 后仅能取当前记录余量。 |
| ExtendedCagInformationListEntry | 1–2 | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | 后继存在时普通列表有独立长度。无后继时也要遵守显式长度。 |
| NsagEntry | 1–2 | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | S-NSSAI 列表边界后读取 1 字节优先级。TAI 限于本条。 |
| ExtendedLadnEntry | 1–4 | [9.11.3.96](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.96) | DNN、S-NSSAI、TAI 各自定界。 |
| OnDemandNssaiInformation | 1 | [9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | 已知格式下定时器占 0 或 3 字节。不得借用下一条。最多 16 条。 |
| PduAddress | 1 | [9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | 唯一使用声明顺序的实例。CHOICE 后按 SI6LLA 判定。 |
| ProtocolDescriptionEntry | 1 | [9.11.4.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) | 头扩展可缺失。独立检查 PILPI。 |

#### 独立边界和接收语义

沿用 [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 的 SIZE 分层。字节串的长度、列表的元素数和接收保留数分别记账。下述发送限制与接收投影属于设计结论。只有[策略向量](choice-quota-v8.csv)所列的局部路径做过执行检查。

**RTP** · 图 9.11.4.39.2–4、表及注 1–2。条目长度为 1 时只含 QRI，执行删除。大于 1 时添加或替换。HEIPI 控制 2 字节头扩展。PILPI 控制带 2 字节长度的列表。出现时，列表长度按字节计。本版要求恰好 1 个信息项。项内的类型数另计。按图首项必需和单字节计数，发送取 1–255。单项列表内容长度为 2 加类型数。

传输协议和格式各自仅定义 1、2。备用传输协议忽略整个描述条目。备用格式只忽略该信息项。类型值大于 127 时仅忽略该值。扩展类型为 1 时 ID 为 1–255。不要把备用格式处置套用到扩展类型。显式列表内的第二个完整项违反本版基数。无保留首项的专门授权。

**NSSRG** · 图 9.11.3.82.2、表及注 1–3。总长度 7–4099。按记录的 1 字节长度划区。值数为记录内容长度减去 S-NSSAI 的长度字节及其值长度。每值 1 字节。发送时每键 1–16 个。UE 接收时依次保留前 16 个，消费并忽略同键余量，不得提前结束记录。存在映射时按映射的 HPLMN SST 及可选 SD 归属。配置集合完整性归上层。模型用原始键模拟同键续接，未验证映射归一化。

**Extended CAG** · 图 9.11.3.86.1–5、表及注 1–5。无订阅时整体内容长度为 0。每个 PLMN 最多一项。无允许 ID 时条目内容长度为 4，只有 PLMN 和标志。不得把这个状态编码成带空长度前缀的 6 字节条目。无增强能力时 LCI 和 CAILI 均清零。

* LCI 为 0 时 CAILI 必为 0。普通 ID 仍可出现。按 4 字节步长读取，剩下不足一步的尾部可忽略。下一完整组仍是 ID。LCI 为 1 时读 2 字节长度，要求是 4 的倍数。仅有附加 ID 时，普通列表长 0 与图中可选字段相容。作为显式设计解释保留，未发现专门的零长示例。
* CAILI 为 1 时另读 2 字节列表长度。按图至少 1 项。每项自带 2 字节长度，内容至少 5 字节。SVII 的 6 位非零时按项末端跳过这一项。否则 TVII 为 1 时读 1 字节时段数和每段 16 字节，按图及 Schema 取 1–255。以图 9.11.3.86.5 的 COUNT 结构解释时长，不能把图 9.11.3.86.4 的单段外观当作固定总长。分别忽略已证实的项尾和条目尾。

按 [8.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.9) 的 73 和 [8.2.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7) 的 70、71，以上 IE 在这些消息中均为可选 TLV-E。先用专门处置规则。按 [24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) 区分内部语法错误与可忽略的多余尾部、有效旧版本短格式。若已确定可选 IE 语法错误且外界可靠，按 [7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) 视为缺失。外界未知禁止猜测恢复位置。

<a id="pe-tests"></a>
#### 验证、反例与范围

* PDU Address 的值为 1 个首字节、4/8/12 字节地址分支和可选 16 字节。选择键仅 1、2、3 有定义。上行发送 SI6LLA 必须为 0。先评估条件再取字节，禁止用余量推断字段存在。局部模型枚举 8 个键、2 个标志和 30 种首字节后长度。480 项中 6 项符合精确结构，474 项保留、过短或多余。此处的精确长度检查用于已知结构，未执行外层扩展处置、地址分配程序或方向验证。
* CipheringDataSet 的字节数为 `29 + c + e + n + t`。常量分解为 `2 + 16 + 1 + 1 + 1 + 5 + 2 + 1`。c0 长度取低 5 位且至多 16。两种 posSIB 长度分别取低 4 位。每对高低半字节共用原点。时刻固定委托 5 字节。TAI 长度为 0 时适用于整个服务 PLMN。不要从 IE 总长度 34–2675 推导单个 c0 下限。UE 在 16 组后忽略本 IE 的其余字节。
* 使用 17 × 16 × 16 × 2 个组合。TAI 内容长取 0 或 7。独立模型在 8704 组上验证重新组装和下一组起点，拒绝 483072 个独立截短前缀。还拒绝 c0 长度 17。仅检查结构。两种掩码都空不满足至少适用一种 posSIB 的注释。掩码保留位、时间值域、TAI 内部语义与超额组处置均未在该模型证明。
* J 的固定宽度诊断中，c0 长 2 和 16 时，首组游标分别停在 27/31、41/45。两个长度载体和时长仍用绝对位置，少推进 4 个字节。下一轮因此只剩 4 个字节，在偏移 2 报截断。错误字段是症状。按局部位置解析时，先读高半字节再读低半字节，二者合计消费一字节。

#### Schema 处置建议

| 位置 | 当前证据 | 新约束或处置 |
|---|---|---|
| RTP | 可重复信息项。类型计数 0–255。 | 出现时信息项 SIZE(1)。发送类型数 1–255。COUNT 取原始类型数。列表字节长度在规范发送域为 3–257。 |
| NSSRG | 记录长 3–255，值列表必需。 | 保留结构下界。按键施加发送上限及接收保留量。不得在接收解析前套用 SIZE(1..16)。 |
| CAG | 普通列表显式长度 4–65532。附加列表最小 7，项内容最小 5。 | 普通列表增加步长检查。仅附加 ID 的零长例外单独评审。保留附加列表和项下界。按父区域进一步收紧上限。先校验项边界再执行 SVII。 |

33 个局部向量包括 RTP 12、NSSRG 7、CAG 14。CAG 结果依次为普通 ID 个数、保留的附加 ID、被忽略的项尾字节数和条目尾字节数。NSSRG 结果按键分隔。RTP 与 CAG 验证紧邻哨兵字节不变。NSSRG 在同一输入内验证下一键。边界失败只说明本级无法完成读取。没有在参考引擎中安装这些接收策略。

#### 全量计量

沿用 58 个消息、461 个结构、1930 个字段、35 组 CHOICE、205 条布局和 905 个步骤。保留 300 次规则依赖引用和 291 条不同边。仅取消 10 条 Placement、24 个段及其 27 个成员引用。字段输入中的尾部引用在 J 已取消。归一化后 27 个字段仅失去原位置关联和可变位置标志。

| 计量 | J | L | 减少 |
|---|---:|---:|---:|
| Registry 规则 | 833 | 823 | 10 |
| 字段输入 B | 523127 | 523127 | 0 |
| Registry B | 1182586 | 1172562 | 10024 |
| 作者输入 B | 1705713 | 1695689 | 10024 |
| 生成 PB 源码 B | 1858158 | 1846910 | 11248 |
| all.pb 含导入 B | 1049031 | 1042905 | 6126 |

L 含移除陈旧说明文字。再计入测试使用的 5 个宽度事实 172 B，输入为 1695861 B，净减 9852 B，约 0.58%。PDU 后缀和固定不透明字段各 16 字节。QoS 优先级、NSAG 优先级和 N3QAI 参数数各 1 字节。最后一项为旁路对照。文件大小不含实验代码、待设计的接收策略语法或运行时内存。

Python 生成结果与 R 的 501 个类存根 AST 相等。与 J 比较，类、API、结构和 427 个使用位置一致。Pyright 命中 461 个类、1929 个直接字段及 1 个辅助入口。生成索引命中 34 个选择来源、149 个成员和 5 个剩余入口。Buf 命中 427 个位置及 823 个规则行。索引测试不代表编辑器原生支持所有领域语义。

#### 差分方法

[验证分支](https://github.com/odango-chan/jiesheng-codec/tree/b9d67579c32a7223096b568318d1564510a0d17a/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52670184563) · [逐例结果](choice-direct-v8.csv)。对照使用 J 与未修改的 [Go 快照](https://github.com/odango-chan/nas-codec/tree/3cadb1057beb3359c482086eae0d3fa986ab2e21)。直接导入 L 时，旧加载器将两个局部半字节误判为同一绝对位置。LADN 两个长度也有此冲突。此失败作为负对照。

* `loader_only` 仅隔离 CipheringDataSet、LadnInformationEntry、QosRule 和 NsagEntry 的旧坐标检查。实验先按顺序流的局部载体独立检查这 4 个类型的已知掩码。没有恢复 Placement。该检查不能替代全量动态边界证明。
* `local_origins` 加入宽度、共享载体原点、CAG 有效后继、PDU 缺失分支和 LADN 及数据组的已知长度。保留 N3QAI 干预。使用隔离的构建覆盖。两列之差还包含其他修订，不能全归因于删除 Placement。禁止将按类型名识别的实验逻辑移入生产实现。
* 独立进程固定同一线缆输入，比较解码类型、确定性 PB、错误码、偏移、规则与字段等诊断位置。将 J 成功解码的同一 PB 送入两侧编码器，比较字节、空输出和诊断。新增接受项单独做候选往返。未比较自由文本、内部成本轨迹或所有应用层效果。

下表比较 J 和局部原点实验。各行分开统计，不跨套件去重。编码列以 J 可解码项为分母。所有行均无原先可解码而现在拒绝的项，也未发现双方均成功却值不同的项。

| 输入 | 总数 | 同值 | 同拒绝同诊断 | 同拒绝异诊断 | 新接受 | 同输入编码一致 |
|---|---:|---:|---:|---:|---:|---:|
| 外部样本 | 408 | 361 | 31 | 16 | 0 | 361/361 |
| 截短前缀 | 8442 | 492 | 7517 | 433 | 0 | 492/492 |
| 追加字节 | 598 | 243 | 327 | 28 | 0 | 243/243 |
| G | 1653 | 325 | 1048 | 279 | 1 | 325/325 |
| H | 1388 | 280 | 636 | 472 | 0 | 280/280 |
| I | 794 | 74 | 8 | 690 | 22 | 74/74 |
| J | 103 | 38 | 28 | 2 | 35 | 37/38 |
| L | 16 | 0 | 0 | 0 | 16 | — |

外部样本的 16 个变化都在 QoS 的 `packet_filters`。错误码仍为 `UNSUPPORTED_RULE`。旧尾部规则位置 −1 变为字段位置 4。实际逐字节回放为 339 条，另有 3 条编码字节变化、19 条编码失败和 47 条解码失败。仅隔离加载检查的实验在 G 丢失 7 个成功项，在 J 丢失 3 个并新增 3 个。仅删声明不充分。

J 的 103 项逐字节一致数从 37 增至 73。唯一共同输入编码差异是双 LADN 从拒绝变为成功。PDU 的 6 项和 L 的 16 项数据组全部往返。后者交叉组合 c0 和两种掩码的 4 组长度、2 种 TAI 及单组或双组。连续组使用不同标识。写入前也要检查 PDU 条件，否则会将缺失字段作为空串校验。数据组的四个命名长度及固定时间委托都必须参与剩余量分析。

**新语法取消 Placement。**保留独立的长度、宽度和存在性证据。参考执行仍接受 4 个 RTP 双项并原样保留 NSSRG 第 17 个值。CAG 的附加列表单独出现仍受旧下界阻挡。QoS 操作 6 的短尾仍有 2 项截断。新增接受域尚未逐例确认为规范合法域。以上差异阻止全域等价结论。生产实现和 [PE-P1–P6](../../verification/formal/formal-verification.zh-CN.md#pe-proof) 仍开放。

<a id="es-nas"></a>
### 4.1.54 M · 由声明编译全部布局 · 提案

以 [L](#pe-nas) 为基线。研究[有序结构编译](../../design/schema/language-design.zh-CN.md#es-author)能否替代显式布局。新 Schema 保留 58 条消息、461 个结构、1930 个字段和 35 组 CHOICE。删除全部布局规则和步骤。入口、作用域及值域证据仍须可解析。无需旧规则键、旧步骤编号或兼容导出。

[类型台账](sequence-owners-v8.csv)按 56 个主条款索引，覆盖 TS 24.501 V19.6.2 和 TS 24.008 V19.5.0。每行标明核查主题与条款链接。[步骤台账](sequence-steps-v8.csv)保留原顺序、守卫和边界证据。plan_equal 仅表示程序结构对照通过。对照主条款不能代替全部外部委托和过程语义验证。

#### 计量与可推导性

| 步骤 | 数量 | 生成依据 |
|---|---:|---|
| FIELD | 447 | 声明顺序、位域、值来源和嵌套角色。含 48 个显式子布局关联的原位置。 |
| LENGTH_FIELD | 79 | 按字段关联长度规则，分别处理长度值、前缀和动态宽度。 |
| REPEATED_ELEMENT | 80 | 53 个区域末端、26 个计数、1 个前瞻。 |
| ONE_OF_VARIANT | 29 | CHOICE 及选择来源。另有 2 组按成员展开，4 组不在这批程序中。 |
| DISCRIMINATOR_OCTET | 1 | PacketFilterComponent 独立类型字节。 |
| CONDITIONAL_BLOCK | 64 | 绑定表达式、作用域、存在关系及联合求值。 |
| END | 205 | 结构作用域结束。 |

仅按规则 ID 合并守卫产生 898 步，少了 7 个分支边界。PayloadContainer 的事件通知、多载荷和普通载荷共用规则。IPv4 和 IPv6 地址、前缀和端口列表也会共用规则。按表达式拆分后，还须为 IP 头压缩、ReceivedMbsInformation、EcsAddress 保留 9 个联合求值关联。联合求值仍须分别验证成员条件。

[剩余事实](sequence-facts-v8.csv)共 228 条。45 个原布局所有者没有本地补充事实。事实无序，以类型或使用位置为键。此数为可复现实验上界，尚未证明最小性。

| 事实 | 数量 | 含义 |
|---|---:|---|
| role / entry / bind | 129 / 14 / 1 | 类型入口角色修正、独立入口及特定使用绑定。87 个非纯解码列表元素类型是起始集合。 |
| atomic / expand | 31 / 2 | 整体值与成员展开。类型引用不必然表示递归执行。 |
| from / width / scalar / size | 16 / 5 / 2 / 1 | 长度来源修正、宽度、标量长度和固定宽度。 |
| guard / joint | 11 / 9 | 字段独立条件和联合求值。 |
| shared / tag8 / lookahead / counter | 2 / 1 / 1 / 1 | 半字节共享、独立类型字节、标记集合、父级计数作用域。 |
| status | 2 | 保留委托和不完整状态。 |

减号表示取消该位置的默认推导。禁止用字符串匹配字段名猜测长度。这里的入口、分组与覆盖是迁移时提取的证据。没有从纯 PB 类型自动推导所有语义。

<a id="es-tests"></a>
#### 验证和独立反例

先一次性迁移 L。重新编译 M 时从精简后的输入读取所有结构事实，独立生成程序。测试后端 T 将生成结果交给同一 Go 实验引擎，使用新生成的符号。T 不进入作者输入或产品。对照阶段才读取 L 的程序。结构比较保留条件树、顺序、守卫、位共享、长度来源、计数、终止规则、引用关系和准入状态。忽略步骤名与说明。仅对已知整字节且无动态宽度的情况补齐省略宽度。
| 输入 | L | M | 减少 |
|---|---:|---:|---:|
| Registry 规则 | 823 | 618 | 205 |
| 显式步骤 | 905 | 0 | 905 |
| 字段输入 B | 523127 | 523127 | 0 |
| Registry B | 1172562 | 924643 | 247919 |
| 宽度及补充事实 B | 172 | 9215 | −9043 |
| 作者输入合计 B | 1695861 | 1456985 | 238876 |
| 生成 PB 源码 B | 1846910 | 1572260 | 274650 |
| 含导入的 all.pb B | 1042905 | 913188 | 129717 |

作者输入减少 14.09%。被移出的说明、条款和注释占 66631 B。将这些字节全数加回仍减少 172245 B。只计声明文件。PB 两行不含旁路事实或编译产物。审计台账、后端和执行内存另计。运行时仍有 905 个逻辑步骤。

生成类存根 AST 在 L、M 和 T 之间 501/501 一致。归一化后 1930 个字段及入口关联一致。Pyright 直接解析 461 个类、1929 个字段，另有 1 个辅助入口。生成索引解析 34 个选择来源、149 个普通成员、5 个剩余入口。Buf 命中 427 个使用位置和 618 个规则行。旁路事实尚无原生跳转验证。

| 套件 | 输入 | 同值及同输入编码一致 | 同拒绝且同诊断 |
|---|---:|---:|---:|
| 外部样本 | 408 | 361 | 47 |
| 截短 | 8442 | 492 | 7950 |
| 追加 | 598 | 243 | 355 |
| G | 1653 | 326 | 1327 |
| H | 1388 | 280 | 1108 |
| I | 794 | 96 | 698 |
| J | 103 | 73 | 30 |
| L | 16 | 16 | 0 |

共 13402 次解码对照，1887 次同输入编码对照。套件之间未去重。比较确定性 PB、值类型、输出字节、空输出和结构化诊断。外部样本中逐字节还原 339 条，3 条改变、19 条编码失败。实验继承 L 的局部原点和诊断干预。没有比较预算轨迹，也没有验证生产 Rust。

#### 协议修订与保留边界

以下修订单独运行，不计入等价表。条文、设计解释和实际测试范围分别标明。

**QoS** · [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) 表及注 1。第二个尾字节必须跟在优先级之后。新建需要两字节，删除均无，修改允许长度 0、1、2。6 种操作与 4 种载体存在组合中有 14 种结构成立。操作 6 要求过滤器数为 0，空分支仍继续执行尾部。十进制 80 即 `0x50` 是保留优先级。网络不得发送零 QRI 或零 QFI。下行隔离位为备用。上行零值的结构许可仍受[过程条件](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.2)约束。

**Non-3GPP Delay Budget** · [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) 图与表。按图将 QFI 计数放在标志之后。表中对八位组 4 的引用与图中时延值重叠。QFIPI 控制计数和列表。先消费原始数目，值 0 保留，1–63 有效，备用值按条文忽略。对 256 种值验证下一项起点。

反例 `000101310230113201013303400050`。按 PFPI 为 1、QFIPI 为 0 的子集解析。首个 3 字节头后可读 3 个过滤器，分别长 4、3、5。也可在第 7 字节后分开。中间的 `320101` 既是双向 match-all 过滤器，又可作为下一项的时延和标志。两种切分都可耗尽 15 字节。引用的过滤器格式未给出本列表的计数。没有外部定界时保留 INCOMPLETE。证据只涉及结构切分。

**EPCO** · [24.008 §10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) 和 [§10.5.6.3A](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3a)。宽度例外集合下行 8 个、上行 3 个。枚举 65536 个键，两个方向有 5 个宽度差异。`0001` 是合法容器键，长度字段仅 1 字节，未被历史的 8 个前瞻值覆盖。禁止从宽度例外推导完整边界。新设计要求按方向关联容器和协议标识符集合。未支持的已定界单元局部忽略。分类或长度不明时不得猜测。结构对照仍保留原前瞻集合，完整集合的替换尚未验证。

[接收台账](sequence-receive-v8.csv)覆盖 58 个实例。使用 [L 的边界解释](#pe-tests)。invalid 表示局部检查失败，外层处置按 [24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) 和 [24.501 §7.7](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) 单独判断。

* [RTP](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) 的 29 个输入含 4 个双项。出现时要求 SIZE(1)。按说明项、信息项和单个类型值区分忽略范围。
* [NSSRG](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) 的 5 个输入包含 17 值反例。只保留前 16 个。另按 [S-NSSAI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.8) 检查全部 256 个长度码。1、4 使用本地键，2、5、8 使用映射键。两个本地切片映射到同一 HPLMN 键时共享限额。分别验证带 SD 与不带 SD 的情况。
* [Extended CAG](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) 的 24 个输入中，按图和注 2、4 解释普通列表长度。LCI 和 CAILI 都置位且附加列表非空时允许普通列表长 0。没有任何允许 ID 时条目内容长必须为 4。此解释允许 2 个仅附加列表用例往返。零长度例外仍是设计解释。
* [URSP](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) 的连接能力数为 0 时忽略整个报告 IE。另测 5 个局部向量，包含后继保护和截断。
**实验结论** · [固定实验提交](https://github.com/odango-chan/jiesheng-codec/tree/6d3b9135c38b474f945dee5f426bbe9f8afc270f/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52672773656)。分离运行的 Go 处置实验让 J 套件从 73/103 增至 77/103 逐字节往返。增加的是 2 个仅附加 CAG 和 2 个短尾 QoS 用例。操作 6 的 3 种尾长均通过。I 套件 794 项中 112 项可解码，110 项可编码，48 项字节相同。上行 `0000` 可在结构实验往返，下行相同尾部拒绝发送。下行 `0141` 规范化成 `0101`。两方向的 `50` 与 `503f` 都在优先级位置拒绝。错误码为实验引擎诊断，不规定最终错误分类。

**裁决** · 从作者语法取消显式布局。保留 203 个可执行、1 个委托和 1 个不完整程序的状态区分。UnknownAdditionalParameter 的边界与内容解释分开。不能因布局生成成功就放行未知内容。协议处置实验仍分散在局部模型与 Go 覆盖中。完整 EPCO 分类、不可定界的过滤器列表、过程条件和 [ES-P1–P6](../../verification/formal/formal-verification.zh-CN.md#es-proof) 仍开放。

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
