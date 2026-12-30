# NAS 优先的通用 Codec 边界模型与 Runtime 合同

**状态：DESIGN DRAFT / REVIEW REQUIRED**  
**关联：** Issue #23；NAS delegated boundary audit PR #22  
**设计范围：** 通用边界模型、Schema 映射、Decode/Encode 合同、静态检查与验证义务  
**非目标：** 本阶段不修改 Schema、Registry、Rust Runtime 或 Lean 模型；不开展 PFCP/GTP 映射。

## 1. 问题与设计目标

前一轮对 Registry v8 中 78 个 delegated 字段引用完成了 Schema 源合同盘点。盘点说明，字段没有固定 `bit_width` 并不意味着它应当消费父级剩余字节。实际边界可能来自固定宽度、IE 长度、内部长度、元素数量与布局、条件存在性或父级终止规则。

本设计要解决的不是为 78 个字段分别增加 78 个 Runtime 分支，而是定义一套少量、可组合、可验证的通用边界原语。NAS 的 IE framing 仍由 NAS 协议描述。通用引擎只执行已明确声明的边界合同。

设计目标：

1. 任意子解析器都不能读取调用方授权范围之外的字节。
2. 每个成功解析结果都能说明实际消费长度。
3. 父级可以明确要求完整消费，也可以在有明确定义的序列布局中接受前缀消费。
4. 未知语义但边界已知时，可以在有界范围内保留原始字节。
5. 边界未知时必须停止，不能扫描、猜测或吞并后续字段。
6. Encode 独立验证结构和长度，不以 Decode 成功或往返相等代替正确性。
7. Protobuf 是结构化 Schema/数据承载方式，不是 NAS 线上格式。ASN.1 的类型与约束概念可以作为设计参考，但不能把 NAS 误建模成 BER。

## 2. 术语与边界所有权

### 2.1 三层职责必须分开

| 层 | 负责的问题 | 示例 |
|---|---|---|
| Wire Framing | 在线上字节流中找到当前 IE / 字段的起止位置 | NAS LV、TV、TLV、TLV-E |
| Structural Layout | 在已界定的父级范围内安排子字段 | 顺序字段、条件字段、count + element layout、choice |
| Semantic Decoder | 解释已切出的值字节代表什么 | EAP、DNN/APN、Timer、LCS application value |

一个层不能替另一个层补猜测。语义解析器不负责寻找 NAS 下一个 IEI；discriminator 不自动提供长度；count 不自动提供变长元素的边界。

### 2.2 每个解析器只拥有一个输入范围

设父级授予子解析器的输入为半开区间：

`S = [start, end)`

子解析器只能访问 S。NAS 还存在共享 octet 的半 octet 字段，因此模型必须允许 bit-addressable 范围，而不能假设每个字段都从 octet 边界开始。统一成功结果应报告绝对消费位置或消费 bit 数：

`DecodeResult<T> = (value: T, consumed_bits: usize)`

并满足：

`0 <= consumed_bits <= |S|_bits`

设计裁决：bit cursor 应作为通用核心的基础位置表示，但提供高效的 octet-aligned fast path。只有显式声明 PackedFields / FixedBits 的布局才进入 bit-level 操作；普通 byte-oriented 协议不需要逐字段执行 bit 操作。这样既覆盖 NAS Type 1 TV，也为未来 PER 等 bit-oriented wire backend 留出基础能力。对 octet-aligned parser，可提供便捷的 consumed octets 视图；对半 octet IE，必须保留 bit offset。子解析器不得返回超出 S 的消费位置。父级不得把整个消息缓冲区的可访问权交给本应只处理一个 IE value 的子解析器。

### 2.3 边界不是单一枚举

前一轮总结的八类边界，是不同维度的合同标签，不是互斥的 wire-format enum：

- FixedWidth
- LengthDelimited
- CountDelimited
- ParentRemainder / ConsumeRest
- ConditionalFixedWidth
- DiscriminatorSelected
- UnknownButBounded
- UnknownBoundary / NotEstablished

它们可以组合。例如：

- Conditional + FixedWidth：条件为真时出现固定 2 字节字段。
- DiscriminatorSelected + FixedWidth：choice 分支由 discriminator 选择，各分支宽度固定。
- CountDelimited + ElementLayout：count 决定元素数量，element layout 决定每个元素消费多少字节。
- LengthDelimited + DiscriminatorSelected：先由父级长度切片，再由子级 discriminator 选择内部结构。
- UnknownButBounded + LengthDelimited：语义不认识，但外层长度给出了可安全保留的 slice。

因此 Runtime 的核心对象应是可组合的边界表达式/布局节点，而不是一个包含八个互斥 variant 的 `BoundaryKind`。

## 3. 统一边界模型

### 3.1 边界表达式

建议将边界来源表达为下列概念模型。此处是设计语义，不是要求现在直接照抄为 Rust enum 或 Protobuf message。

| 概念 | 含义 | 必要合同 |
|---|---|---|
| Fixed(n) | 固定消费 n octets | n > 0 或协议明确允许 0；检查剩余长度 |
| LengthOf(field, unit, bias) | 由已解析长度字段决定子范围 | 长度字段先解析；单位、偏移和包含范围显式声明 |
| CountOf(field) + Element(layout) | 解析指定数量的元素 | count 有上限；每个元素都必须能独立确定边界 |
| ParentEnd | 消费当前父级剩余范围 | 只能用于静态可证明的终止节点 |
| Choice(discriminator, branches) | 根据 discriminator 选择分支 | 每个分支都必须给出自己的完整边界合同 |
| Conditional(condition, node) | 条件决定节点是否存在 | condition 来源和求值时机明确 |
| OpaqueWithin(parent-bound) | 不解释内部语义，保留当前有界 slice | 不能越过父级 slice；不声称内部结构已验证 |

LengthOf 必须进一步描述长度字段是否包含自身、是否包含 IEI、是否只包含 value、单位是 octet 还是 bit，以及是否存在固定偏移。不能只存一个模糊的 `length_field` 名称。对 bit length 与 octet length 的转换必须显式定义对齐和余数处理，不能静默向上取整。

CountOf 只回答“有几个”，不回答“每个元素多长”。若 Element(layout) 是变长结构，必须由元素自身的长度、固定布局、可证明终止规则或父级明确分段规则决定元素边界。否则该布局不完整。

### 3.2 父级范围与子级范围

父级先通过 framing 建立有界 slice，再将 slice 交给子级：

1. 读取 framing 所需的最小头部。
2. 验证长度字段完整存在。
3. 检查长度上下限、整数溢出和父级剩余容量。
4. 计算子级范围。
5. 仅将该范围交给子级解析器。
6. 根据子级消费策略检查实际消费长度。

嵌套长度必须逐层收窄范围。子级不能通过重新读取原始消息 buffer 来绕过父级边界。

### 3.3 ConsumeRest 的严格条件

`ParentEnd` / `ConsumeRest` 不是“没有 bit_width 就用剩余字节”的默认策略。只有同时满足以下条件才允许：

- 当前父级的 end 已由可信 framing 确定；
- 当前节点在该父级布局中是终止节点；
- 其后没有任何需要独立解析的 sibling；
- 该终止语义来自协议或明确的 Schema layout，而不是从样本推断；
- Encode 能以同样的父级边界合同生成该节点。

静态检查必须拒绝 ConsumeRest 后仍存在可解析 sibling 的布局。若父级边界本身未建立，ConsumeRest 也不能建立它。

## 4. Decode 合同

### 4.1 接口语义

建议 Runtime 对外区分两种消费模式：

- `decode_prefix(input, start_bit, context) -> (value, consumed_bits)`：解析一个前缀，返回实际消费位置。仅供父级已定义后续布局的场景使用。
- `decode_exact(input, start_bit, bit_length, context) -> value`：要求子解析器消费整个授予 bit slice。若有尾随 bits，返回明确错误。

对 octet-aligned 消费可提供 `consumed_octets` 便利接口，但它不能替代底层 bit cursor。

二者底层可共用解析逻辑，但不能让调用方依赖隐式的“剩余字节自动吞掉”。

### 4.2 成功不变量

对输入 slice 长度 N bits，成功结果必须满足：

`0 <= consumed_bits <= N`

并且：

- 每次读取都在 slice 内；
- 所有长度运算经过 checked arithmetic；
- 长度字段未完整读取时失败；
- 声明长度超过父级剩余范围时失败；
- 内部 count 超限时，在分配或循环前失败；
- 子解析器报告的 consumed_bits 必须与实际 bit cursor 差一致；
- exact 模式必须满足 consumed_bits = N；
- 需要 octet alignment 的 framing 必须检查 bit offset 为 0；
- 半 octet 字段必须正确处理共享 octet 的前后半字节及协议规定的 bit order。

### 4.3 前缀消费的唯一合法来源

Prefix 模式只能由父级布局明确选择。例如，父级按固定顺序解析两个相邻字段，第一字段由固定宽度确定，第二字段由父级剩余范围确定。不能因为子解析器“刚好成功”就默认允许尾随字节。

### 4.4 未知内容处理

分为三种情况：

1. **UnknownButBounded**：当前 value 的范围已由 NAS IE length 或其他可信边界确定。可以保留原始 bytes，并把语义状态标记为 unknown/uninterpreted。
2. **UnknownBranchButBounded**：外层范围已知，但 discriminator 不支持。可以按协议策略保留整个有界分支，或返回 unsupported discriminator；不得继续猜测内部字段。
3. **UnknownBoundary**：无法确定未知内容的长度，且没有可证明的终止条件。必须 fail-closed。不得扫描下一个看似合法的 IEI 来恢复解析。

“字节被保留”不等于“语义被验证”，也不等于“该消息可以安全转发”。上层转发策略必须单独决定。

## 5. Encode 合同

Encode 必须是 Decode 之外的独立正确性义务。

建议采用以下流程：

1. 验证结构必需字段、条件 presence 和 discriminator/branch 一致性。
2. 对每个子节点计算或验证 value 长度。
3. 对 LengthOf 节点重新计算线上长度字段，不信任调用方传入的派生长度。
4. 检查协议允许的最小值、最大值、长度字段位宽和整数溢出。
5. 检查 Count 与实际元素数量一致。
6. 检查 ConsumeRest 节点在布局中终止。
7. 在所有前置检查成功后输出字节，避免失败时留下被误认为完整结果的部分输出。

对于嵌套结构，内层长度先由内层编码结果确定，外层 framing 再计算包含范围。长度的包含规则必须来自具体协议 wire plan。

Encode 不得为了让输出能够 Decode，而静默补齐、截断或重排字段；除非协议和 Schema 明确要求该规范化行为。

## 6. NAS Wire Plan 与 Protobuf Schema 的映射

### 6.1 关键原则

Protobuf field number、message nesting 和 optional presence 是 Schema 数据模型，不是 NAS IEI、NAS 线上字段顺序或 NAS 长度字段。

NAS wire plan 必须显式保存线上合同，例如：

- NAS IE format：TV、LV、TLV、TLV-E、固定头部字段等；
- IEI 及 IEI 位宽；
- length indicator 的位置、位宽、单位和包含范围；
- value 最小/最大长度；
- 字段出现条件；
- wire ordering / repetition；
- 内部 layout、count、discriminator 与父级边界；
- 外部语义引用及版本状态。

Protobuf 用来承载消息结构和选项元数据。Runtime 通过显式 NAS metadata 将 Protobuf value 映射到 NAS wire plan。不得根据 Protobuf 字段编号推导线上顺序或 IEI。

### 6.2 建议的映射表

| NAS 源合同 | 通用模型 | Protobuf / NAS metadata 职责 |
|---|---|---|
| Type 1 TV | FixedBits(4) + packed NAS TV framing | 半 octet IEI 与半 octet value 的 bit offset/order |
| Type 3 TV 固定 value | NAS TV framing + Fixed(n octets) | 完整 octet IEI 与后续固定宽度 value |
| Type 4 TLV | LengthOf(IE length) | IEI、length indicator、value bounds |
| Type 6 TLV-E | LengthOf(16-bit IE length) | 两字节长度及其包含规则 |
| Mandatory LV | LengthOf(prefix) | value length 与范围约束 |
| Count + repeated element | CountOf + Element(layout) | count 来源、最大值、element layout |
| Choice / discriminator | Choice | discriminator 值到分支的完整映射 |
| Conditional IE | Conditional + framing node | 条件规则及其依赖字段 |
| 终止字段 | ParentEnd | 显式终止标记和静态验证 |
| 未知但有界 value | OpaqueWithin | 原始 bytes 与 unknown 语义状态 |
| 未知且无边界 | NotEstablished | Schema 错误/阻断，不生成可执行消费路径 |

现有 `DELEGATED_STRUCTURE` 不能直接解释成 `ConsumeRest`。它只表示该字段的内部结构由委托结构规则处理；委托结构仍必须有自己的 bounded input contract。


### 6.3 与 ASN.1 的关系

可参考 ASN.1 的抽象类型、CHOICE、约束、序列与重复结构概念，统一描述数据语义和约束。但不能因此把 NAS 视为 ASN.1 BER，也不能把 BER TLV 作为通用 wire framing。

当前优先级是 NAS。将来支持 PER 或其他线上编码时，应新增对应 wire plan / codec backend，复用抽象结构、约束和边界验证合同，而不是把 NAS wire 细节塞入通用类型系统。

### 6.4 Descriptor 是输入，Compiled Wire Plan 才是 Runtime 执行对象

当前 NAS Protobuf contract 已经采用 custom options 承载 wire metadata。它不是把 NAS 线上格式编码进 Protobuf 本身，而是把 NAS 结构与线上规则显式关联。

现有 nascodec.v1 contract 已提供以下入口：

| Descriptor 位置 | 现有 option | 作用 |
|---|---|---|
| FileOptions | (nas_file) | Schema 身份、版本、规范引用、完整规则注册表 |
| MessageOptions | (nas_message) | 顶层 NAS 消息定义、方向、消息类型、字段号策略 |
| MessageOptions | (nas_ie) | 一个 IE value-part message 的规范身份与长度合同 |
| MessageOptions | (nas_wire) | 固定 bit 区域、消息 value 宽度、布局规则引用 |
| MessageOptions | (nas_envelope) | 安全/透明 envelope 角色、选择条件和 payload 边界 |
| FieldOptions | (nas) | IEI、格式、category、顺序、presence、bit 坐标、长度/条件/Choice/Count/Placement/Delegation 引用 |

规则不散落在自由文本里。它们通过 (nas_file).rules 以稳定 ID 注册，并在同一个 FileDescriptorSet 中序列化。Runtime 不需要再读取一份旁路 JSON 规则文件。Notes、summary 和字段名都不是可执行规则来源。

**设计约束：Descriptor 不应被 Runtime 逐字段临时解释。** Loader 应先完成一次确定性的编译：

1. 从 FileDescriptorSet 解析并注册所有 custom option extension。
2. 读取 (nas_file)，校验 schema version、rules registry version 和规则 ID 唯一性。
3. 遍历 message / field descriptor，建立稳定的全限定 message/field 索引。
4. 解析所有 rule reference，检查目标存在、kind 匹配、readiness 可执行、引用作用域正确。
5. 将 Protobuf message tree、field options、structured rules 合成为内部 Compiled Wire Plan。
6. 对 Compiled Wire Plan 执行静态边界验证；全部通过后才允许 Encode/Decode。

Compiled Wire Plan 是 Runtime 的只读执行对象。它是从 Descriptor 确定性编译得到的内存态执行计划，不是第二份权威 Schema、持久化 IR 或需要人工维护的旁路文件。它可以在加载时建立索引和预计算偏移，但不得改变 Descriptor 声明的线上语义。相同 Descriptor bytes、相同 Engine contract version 和相同 LoadOptions 必须得到等价的 Compiled Wire Plan。

### 6.5 Protobuf metadata 到通用边界模型的映射

| 现有 NAS option / rule | 编译后的通用模型 | 约束 |
|---|---|---|
| format, category, iei, iei_width_bits, length_indicator | NAS-specific Wire Framing node | 只能由 NAS backend 解释；不得推广为通用 BER/TLV 假设 |
| value_min_octets, value_max_octets | Value Bounds | 与 IEI/length indicator 分开检查；bounds 指 value part，不包含外层 IEI/LI |
| bit_octet, bit_msb, bit_width, value_bits | BitRange / FixedBits | bit_octet 为 1-based；bit_msb 为 1-based 且 1 表示最低位、8 表示最高位，缺省为 8；字段从首 octet 的 bit_msb 向 bit 1 消费，再从后续 octet 的 bit 8 向 bit 1 消费。bit_octet 默认相对 value part，variable_position=true 时相对字段自身起点；不得自行反转 bit order |
| NasFixedBitRegion in (nas_wire) | FixedBits(value) | 对未建模 spare/reserved bits 做显式 Encode/Decode 检查 |
| encoding_order | Ordered Layout | 只作为明确声明的线上顺序；不使用 Proto field number 或 descriptor declaration order 代替 |
| presence, condition_rule_id, NasConditionRule | Conditional(PresenceRelation, Predicate) | 必须保留必要/充分/双向关系；SEMANTIC_ONLY 仅保留给上层流程验证，基础结构 Codec 不擅自求值 |
| repetition, count_rule_id, NasCountRule | Repeat + CountOf | Count 与 element layout 联合验证；count 不自动提供变长 element 的边界 |
| element_layout_rule_id, NasElementLayoutRule, NasLayoutStep | Ordered Composite Layout | FIELD、LENGTH_FIELD、ONE_OF_VARIANT、REPEATED_ELEMENT、CONDITIONAL_BLOCK、DELEGATED_PAYLOAD、END 各有确定语义 |
| length_derivation_rule_id, NasLengthDerivationRule | LengthOf(measure, scope, inclusion) | 必须确定长度单位、被测范围、是否包含 length field 自身 |
| length_width_rule_id, NasLengthWidthRule | Length Prefix Width Selection | discriminator/direction case 必须唯一命中；不可用默认值掩盖缺失 case |
| discriminator*, NasDiscriminatorSourceKind | Choice(selector, variants) | selector 来源及其消息作用域必须可解析；每个分支有独立边界 |
| placement_rule_id, NasPlacementRule, NasPlacementSegment | ParentLayoutPosition / Placement | variable position 不得被误当成 ParentEnd；共享 octet 要结合 bit 坐标处理 |
| delegation_rule_id, NasDelegatedRule | Delegated(Boundary, SemanticOwner) | boundary_known=false 或 readiness=INCOMPLETE 时不得生成可执行消费路径 |
| decoder_only | NonWireField | 仅为解码侧证据，不得进入 Encode wire layout |
| NasEnvelopeMetadata | Envelope + Bounded Payload | envelope 选择条件和 payload boundary 都必须显式；不得从消息名推断 |
| NasRuleDefinition.readiness | Rule Execution Gate | EXECUTABLE / EXECUTABLE_WITH_CONTEXT / DELEGATED / INCOMPLETE / SEMANTIC_ONLY 必须分别处理；INCOMPLETE fail closed，SEMANTIC_ONLY 不由基础结构 Codec 求值 |

当前 NAS contract 的 length measure 以 octets 为单位；通用模型虽支持 bit slice，但不能据此宣称现有 NAS Descriptor 已表达 bit-length prefix。bit cursor 主要解决 bit field、共享 octet 和精确消费位置。若未来协议确实需要 bit-length prefix，再单独扩展对应 wire backend 与 descriptor 合同。

这里的“映射”不是给每个 Protobuf 字段新增一套平行的 Boundary enum。现有 custom options 是 NAS 源合同；Loader 将其编译成通用、协议中立的内部模型。通用模型不反向写回 Protobuf，也不要求 NAS Schema 采用通用 Codec 的内部类型命名。

### 6.6 三个具体映射例子

**例 A：Type 1 TV 半 octet 字段**

- 对 OPTIONAL_IE occurrence，format/category 声明 NAS Type 1 TV；iei + iei_width_bits=4 声明 IEI 的半 octet 宽度；value_bits=4 声明同一 octet 中 value 的宽度。当前 Schema 的 5GSM PDU Session Establishment Request 中 PduSessionType、5GMM UL NAS Transport 中 RequestType 都是这种实际映射。
- 但 TYPE_1 category 不意味着每个字段都有 IEI。消息头中的半 octet 字段可能是 HEADER，并与 SPARE_HALF_OCTET 字段共享 octet；这种情况没有 IEI，必须按 wire_role 和 bit coordinates 编译，不能伪造 IEI。
- bit_octet/bit_msb/bit_width 描述 value-part 内部字段坐标；若字段就是整个 half-octet value，坐标必须与该 value part 的定义一致。
- 编译结果是一个共享 octet 的 packed framing node，而不是“完整 IEI octet + value octet”。

**例 B：Type 4 TLV 的 DNN**

- occurrence 的 format/category/iei/length_indicator 描述 NAS TLV framing。
- value_min_octets/value_max_octets 约束完整 DNN value part。
- DNN 内部 APN label length 由 DNN semantic parser 在外层授予的 bounded slice 内解释。
- 外层 NAS IE length 与内层 APN label length 不得合并；任何内层读取不得越过 DNN slice。

**例 C：Count + 变长元素**

- NasCountRule 把 count field 绑定到 repeated list，并定义 count 的来源。
- NasElementLayoutRule 定义每个 element 的布局和终止条件。
- 若 element layout 没有 per-element length、固定宽度、可证明的终止标记或其他可计算边界，编译器必须拒绝该执行路径。不能因为 count 已知就把父级剩余内容平均分配给元素。

### 6.7 Descriptor 静态检查与未闭合项

Loader / Descriptor validator 至少必须检查：

1. 每个顶层 NAS message field 都有明确 wire role，且与 presence、IEI、format、order 一致；decoder-only field 不进入 wire output。
2. 每个 IEI width、IE category、IE format、length indicator、wire_role 组合合法；Type 1 OPTIONAL_IE 的 IEI/value 共享 octet，HEADER/SPARE_HALF_OCTET 则按 bit coordinates 组合，二者都不能被编译成两个独立 octet。
3. 所有 field bit ranges 位于其父级 value range 内，不重叠（除非显式共享/组合规则允许），并遵守 bit coordinate contract。
4. 所有 rule ID 唯一、引用存在、rule kind 匹配、引用作用域正确。
5. LengthOf 的 length field、measured region、单位、包含规则和 width rule 完整；长度计算使用 checked arithmetic。
6. CountOf 的 count field 与 repeated list 一一绑定；element layout 能独立确定每个 element 的边界。
7. Choice 的 discriminator source 唯一可解析，case 不重叠；每个分支都有明确 boundary。
8. ConsumeRest / ParentEnd 只能绑定已知的局部 parent slice，且在该布局中为终止操作。
9. Delegated payload 必须声明 boundary；语义委托不能扩大父级授予的 slice。
10. INCOMPLETE rule、unknown boundary、缺失长度 case 或歧义 selector 均阻止相关 message 的执行。
11. SEMANTIC_ONLY 条件必须保留其完整表达式和规范引用，但不得要求基础结构 Codec 提供过程状态，也不得把它误当成可执行的结构 presence 条件。
12. variable_position=true 时，bit_octet 的坐标原点必须按 option contract 解释为字段自身起点；不能按整个 IE value 起点解释。
13. 当前 NasFixedBitRegion 单条记录只覆盖单个 octet 内的 bit range；跨 octet 的 reserved run 必须逐 octet 声明并验证。

当前已知的 Non-3GPP Delay Budget、Unknown Packet Filter Component、SOR GAD、Time Duration 证据缺口必须继续保留为各自的 NOT ESTABLISHED / INCOMPLETE 状态。Descriptor 有字段、规则 ID 或 delegated 标记，不代表其边界已经闭合。

### 6.8 当前 Descriptor / Runtime 证据边界

当前 ca-schemas NAS package 已有 nascodec.v1 custom-option contract、FileDescriptorSet、833 条规则（Registry v8）及生成检查。Schema 结构覆盖与规则引用检查已有自动化证据。但这不等于通用 Codec Runtime 已完整实现。

现有历史 Codec probe 只验证过 0xC9 PDU Session Modification Request 家族的 Descriptor Load 与有限向量；没有执行全量 5GMM/5GSM Decode/Encode，也没有证明完整 Rule Interpreter。Full-schema README 明确把完整 Descriptor Runtime 标为未实现。因此本设计只定义 Loader/Compiled Wire Plan 应满足的合同，不把现有 Schema CI 或历史 Loader POC 写成 Runtime PASS。

另外，当前规则注册表中存在 SEMANTIC_ONLY 条件。完整表达式保留在 Descriptor 中，但基础结构 Codec 不评估需要 procedure/external context 的条件。结构解析、过程适用性验证和外层业务决策必须保持分层。

**本轮不提出新增 Protobuf option 字段。** 先用现有 nascodec.v1 contract 做映射覆盖验证。如果逐条 Descriptor 检查证明某项边界合同确实无法表达，再提出最小、向后兼容的 option 增量；不得为了让抽象模型看起来完整而预先扩展 Descriptor。

## 7. NAS 代表性例子

### 7.1 LV

LV framing 先读取一字节长度 L，建立长度为 L 的 value slice。value parser 只能看到该 slice。Decode 必须检查 L 的最小/最大约束及父级剩余长度。它不是 ParentEnd。

### 7.2 TV：Type 1 与 Type 3 必须区分

TV 没有独立长度字段，但不同 IE category 的线上布局并不相同。

#### 7.2.1 Type 1 TV（半 octet）

Type 1 TV 的 IEI 占一个 octet 的半 octet，value 占同一 octet 的另半 octet。两者共享一个 octet。Schema 必须给出 IEI 半字节位置、value 半字节位置和 bit order。Runtime 必须使用 bit cursor；不能把它建模为“一个完整 IEI octet + 一个 value octet”。IMEISV Request、Non-3GPP NW Provided Policies、Release Assistance Indication 等审计项已经出现这种布局。

#### 7.2.2 Type 3 TV（完整 octet IEI）

Type 3 TV 的 IEI 占一个完整 octet，后续 value 至少占一个 octet，具体宽度由 IE type 合同决定。若 value 固定一字节，则 framing 是完整 octet IEI + Fixed(1)。解析器不得把消息余量作为 value。Type 3 TV 与 Type 1 TV 不能共用一个未经区分的“TV = IEI + value”布局。

### 7.3 TLV 与 TLV-E

TLV 与 TLV-E 都先由各自 NAS framing 读取长度，再建立有界 value slice。TLV 与 TLV-E 的长度字段宽度不同；二者都不能与 BER TLV 混为一谈。value parser 不得再次消费外层 IEI 或 length。

### 7.4 Fixed-width timer

当前 NAS Schema source audit 将 GPRS Timer / Timer 2 / Timer 3 的 value metadata 均声明为固定 1 octet，且对应 occurrence 的边界与此一致：Type 3 TV 不带 value length；Type 4 TLV 带外层 IE length，但 value 仍要求恰为 1 octet。审计同时发现三个公共结构的 field notes 错写为 variable-length octet string。该文本冲突已被标记为 Schema 文案缺陷，尚待 Schema 修订；外部 timer 位域和计时单位语义仍应按已固定版本的 TS 24.008 单独核验。

### 7.5 Count + Element Layout

若 count = 3，Runtime 必须解析三个元素。每个元素的 layout 必须独立决定消费范围。若元素变长却没有内部长度、固定宽度或终止条件，则仅有 count 仍然不足以解析。

### 7.6 Discriminator-selected branch

先解析 discriminator，再选择唯一分支。每个分支都必须有边界合同。未知 discriminator 不允许尝试所有分支直到某个分支碰巧成功。

### 7.7 EAP 双层长度

NAS Type 6 framing 先切出 EAP value slice。EAP parser 再检查 EAP 自身 Packet Length。EAP parser 只能访问 NAS slice；EAP 内部 Length 不能替代 NAS IE Length。对 EAP Length 之外字节的处理必须依据具体承载规则，不得把它们自动当作 padding。

### 7.8 Unknown bounded 与 unknown boundary

未知 IE value 若由 TLV length 完整界定，可以作为 opaque bytes 保留。未知 Packet Filter Component 若其 component type 无法决定后续 component 的宽度，则即使整个 Packet Filter 父级有界，也不能推断当前 component 的内部边界；必须在该层停止解析。

### 7.9 已知不完整路径

- Non-3GPP Delay Budget：PFPI-selected entry 缺少 per-entry count/length，不能推导每条 entry 的结束位置。
- Unknown Packet Filter Component：未知 component type 没有可用宽度合同，不能定位下一个 component。
- SOR GAD：shape type 到宽度的映射及其规范版本尚未固定，当前不能把该路径标记为完整。
- Time Duration：当前 NAS 5GMM / 5GSM 消息文件未找到实际 occurrence，IE 定义也没有 value bounds。使用位置合同仍未建立。

这些问题应保持为明确的 NOT ESTABLISHED / BLOCKED，不得为了让全量统计变绿而默认使用 ParentEnd。

### 7.10 对 78 项审计结果的代表性覆盖回查

以下不是新增 78 个 Runtime 特例，而是将实际审计出现项映射到同一组可组合模型合同。每一类仍须保留具体 occurrence 的 IEI、length/count 来源和父级范围。

| 审计中的真实结构 | 代表项 | 模型覆盖点 |
|---|---|---|
| Type 1 TV 半 octet | IMEISV Request、Non-3GPP NW Provided Policies、Release Assistance Indication | FixedBits + PackedFields；共享 octet |
| Type 3 TV 完整 octet IEI | EPS NAS Security Algorithms、Time Zone、Time Zone and Time、GPRS Timer occurrences | NAS TV framing + FixedWidth |
| Type 4 TLV / Type 6 TLV-E | ABBA、AUTN、NAS Message Container、SOR Secured Packet、ATSSS Container | LengthOf + bounded child slice |
| 固定字段由父级布局定位 | Ciphering Data Set Validity Start Time | ParentLayoutPosition + FixedWidth；不是 ParentEnd |
| 嵌套局部长度 | PCO、ePCO、AUN3 key content、Non-3GPP Device Identifier、ECS FQDN | Nested LengthOf；各层 slice 逐级收窄 |
| Count + 固定元素 | URSP Connection Capability Identifier | CountOf + Fixed(1) element |
| Count + 变长元素 | Non-3GPP Delay Budget | CountOf 不足；缺少 per-entry boundary，保持 NOT ESTABLISHED |
| 父级局部 remainder | Payload Container Entry Contents、CP-PRUK ID、IPHC trailing container、ECS Unspecified Address Information | ParentEnd；只消费已界定的局部 parent slice |
| Discriminator-selected | N3IWF Identifier、Service-level-AA Server Address、SOR shape | Choice + 每分支独立边界合同 |
| Unknown but bounded | Unknown Type 6 IE、Unknown QoS Flow Parameter、Unknown ePCO Additional Parameter | OpaqueWithin；保留外层长度限定的 bytes |
| Unknown inner boundary | Unknown Packet Filter Component | UnknownBoundary；停止当前子结构解析 |
| 双层长度 | EAP Message、DNN/APN labels | 外层 NAS LengthOf + 内层协议 length parser，互不替代 |
| 条件存在 + 固定宽度 | MBS Start Time、MBS Back-off Timer、Slice Deregistration Inactivity Timer | Conditional + FixedWidth；由 entry/message 条件决定 presence |

代表性覆盖回查确认：模型必须同时具备 bit-level packing、octet framing、nested length、count/layout、choice、conditional、parent-local termination、opaque bounded 和 unresolved boundary。当前草案补入 bit-level packing 后，才覆盖了审计中 Type 1 TV 和 4-bit value 的实际布局。此表按模型类别选取代表项，不是逐条 78 行 occurrence traceability matrix；78 项的具体源证据仍以 delegated-boundary audit 为准。此表不代表这些 occurrence 已通过 Runtime 测试。

## 8. 静态 Schema / Descriptor 检查

在任何 Runtime 执行前，静态检查至少应拒绝：

1. LengthOf 引用不存在、不可先行读取或类型不兼容的长度字段。
2. 未声明单位、长度包含范围或 bias 的长度规则。
3. 长度位宽无法表达其声明最大值的规则。
4. Count 节点缺少 Element Layout 的 repeated 结构。
5. 变长元素没有内部边界或可证明终止条件。
6. Choice 缺少分支，或多个分支 discriminator 值冲突。
7. Conditional 依赖字段不存在或求值时序不成立。
8. ConsumeRest 后仍存在需要解析的 sibling。
9. 子结构的最大消费范围大于父级授权范围。
10. 未知边界却声明为可执行 delegated decoder。
11. Encode 长度来源与 Decode 长度来源不一致。
12. 声明的 fixed width 与 value min/max bounds 冲突。

静态检查结果应按错误分类输出 rule ID、message/field path、失败合同和源规范引用。不能只输出一个笼统的 “unsupported”。

## 9. Runtime 错误分类

建议统一区分以下错误语义；最终 Rust 类型命名留待实现设计：

| 错误类别 | 触发条件 |
|---|---|
| TruncatedInput | 读取头部或 value 时输入不足 |
| LengthOutOfBounds | 声明长度超出父级剩余范围 |
| LengthConstraintViolation | 长度低于/高于协议允许值 |
| ArithmeticOverflow | 长度、偏移或 count 运算溢出 |
| CountLimitExceeded | 元素数量超过静态/运行时上限 |
| InvalidDiscriminator | discriminator 未知或不允许 |
| MissingConditionalField | 条件要求存在但字段缺失 |
| UnexpectedTrailingBytes | exact 模式未消费完整 slice |
| BoundaryNotEstablished | Schema 无法确定消费范围 |
| UnsupportedSemanticValue | framing 已知但内部语义暂不支持 |
| EncodeConstraintViolation | 结构、长度或分支不满足 Encode 合同 |

错误必须保留可定位上下文，但不得为了恢复解析而越界扫描。

## 10. 验证义务与测试矩阵

边界模型要分别验证 Decode、Encode 和静态检查。不能仅用 Decode→Encode 字节相等作为唯一证明。

| 能力 | Decode 正例 | Decode 反例 | Encode 检查 | 静态检查 |
|---|---|---|---|---|
| FixedWidth | 恰好 N octets | 少于 N | 输出恰为 N octets | width/bounds 一致 |
| FixedBits / PackedFields | 正确半 octet/bit offset | 截断、错位、非法 spare bits | 保持 bit layout 与共享 octet | bit position/order/alignment 明确 |
| LengthDelimited | 合法长度 slice | 截断、越界、溢出 | 重算长度并检查上限 | length source 合法 |
| Count + Layout | N 个合法元素 | count 超限、元素截断 | count 与元素数一致 | 每个元素边界闭合 |
| Conditional | 条件真/假两路径 | 缺字段/多字段冲突 | presence 与条件一致 | 依赖与顺序有效 |
| Choice | 每个合法分支 | 未知 discriminator | 只编码选中分支 | 分支映射无歧义 |
| ConsumeRest | 父级剩余区间完整消费 | 后续 sibling / 父级未知 | 只能作为终止节点输出 | 终止性可证明 |
| Opaque bounded | 原样保留 slice | 外层长度越界 | 不修改原始 bytes（若策略要求） | bounded source 存在 |
| Unknown boundary | 明确失败 | 禁止猜测恢复 | 不生成伪造编码 | executable path 被拒绝 |

跨层性质至少包括：

- 子解析器不能消费超过其输入 slice；
- 任意嵌套层的消费 bit range 不超过父级授权范围；
- 半 octet IE 的 IEI/value 不发生位重叠或错误 octet 对齐；
- 长度运算在整数边界处无 wraparound；
- 错误输入不会产生 panic、越界访问或无界分配；
- Encode 的派生长度与实际输出字节数一致；
- Decode exact 成功时 consumed 等于输入 slice 长度；
- 对 opaque value 的保真测试只证明字节保留，不证明内部语义正确；
- differential / corpus tests 只能作为补充证据，不能代替协议合同检查。

## 11. 实施顺序与 Gate

本设计评审通过后，按以下顺序拆分后续实现工作：

1. **G1 — Boundary Model Freeze**：冻结边界表达式、父子 slice、消费模式和错误语义。
2. **G2 — Descriptor Mapping**：定义 Protobuf / NAS metadata 到抽象边界模型的映射，并建立静态拒绝规则。
3. **G3 — Minimal Runtime Primitives**：先实现 bounded reader、checked length/count、consumed result、exact/prefix 两种消费合同。
4. **G4 — NAS Framing Integration**：接入 NAS LV、TV、TLV、TLV-E 和固定头部 framing。
5. **G5 — Delegated Structure Integration**：逐类接入已闭合的 delegated layout；未闭合路径继续阻断。
6. **G6 — Proof-oriented Tests**：建立边界正反例、越界、截断、溢出、未知分支和语料回归。
7. **G7 — NAS Review Gate**：独立评审协议映射、Schema 合同和 Runtime 证据，再决定是否进入其他协议。

每个 Gate 都应有独立 Issue、验收条件和证据。不得把设计文档通过等同于 Runtime 通过。

## 12. 当前裁决

- 78/78 表示 Schema source-contract inventory 已检查，不代表 78 项协议语义和 Runtime 均已验证。
- 八类边界是可组合合同标签，不是八个互斥 Runtime 枚举。
- 通用 Runtime 的安全基础是 bounded slice + consumed length + exact/prefix policy。
- NAS framing、通用结构布局和 delegated semantic decoding 必须分层。
- UnknownButBounded 可以有界保留；UnknownBoundary 必须 fail-closed。
- NAS 仍是第一优先级。PFCP/GTP 暂不进入本阶段。
- 本文件是设计草案。尚未冻结模型，尚未修改实现，尚未声称任何 Runtime 验证通过。

## 13. 参考材料

- NAS delegated parent-boundary audit：PR #22（中英文报告）
- NAS generic mapping / incomplete-rule audit：Issue #20
- 3GPP TS 24.501：NAS message and IE framing / semantics
- 3GPP TS 24.007 V19.3.0 Release 19 §11.2.1：Type 1 / 3 / 4 / 6 IE categories and V/TV/LV/TLV/LV-E/TLV-E framing
- RFC 3748 §4：EAP packet format and packet length
- 3GPP TS 23.003 §9.1：APN / DNN label structure
- 3GPP TS 24.008：GPRS Timer encodings

外部规范版本仍以各专项审计中实际固定的版本为准；本设计不以未固定引用替代规范证据。
