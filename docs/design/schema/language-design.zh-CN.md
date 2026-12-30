# Schema 语言设计

定义语言命名、ASN.1 映射、Protobuf 表达及作者扩展。类型执行合同见[类型体系](type-system.zh-CN.md)；Language 到 Rust 实现设计及形式化义务的映射见[对应关系设计](language-implementation-proof.zh-CN.md)。迁移阶段保留原章节编号。

<a id="language-v1-convergence"></a>
## 0. Language V1 收敛与范围

Language 必须能无歧义地表达声明的协议需求域。必须具备可组合语义和确定性编译。正确的显式声明已经足够。等价写法更短属于书写优化，不是 Language 验收条件。

将发现分为表达能力缺口、通用语义或编译缺陷、协议 Profile 缺陷，以及纯书写优化。关闭范围内的正确性阻塞项，或明确有依据的支持域排除。纯书写优化后置。分别统计语法种类、声明数量、语义覆盖和物理 Plan 规模。

申请 V1 冻结前，整体复审 Language、类型体系、编码规则、语义合同、编译设计与 Runtime 合同。NAS 证据支持 NAS 范围内的充分性。其他协议的主张需要各自证据。冻结须经独立整体评审及 Owner 明确接受。冻结后仅因有证据的表达缺口或语义反例重新打开语法或语义设计。见[证明分层](../../verification/formal/formal-verification.zh-CN.md#assurance-layers)。

[推荐 Schema 语法总览 · U 提案](#scalar-author) · [规则关联与 CHOICE · V 提案](#rel-author) · [取消 NAS.F · W 提案](#field-author) · [规则键与 SIZE · K 提案](#keys-author) · [Registry 单一来源 · G 提案](#rg-author) · [列表激活](#rp-author) · [单值行](#cu-author)

<a id="asn1-principle"></a>

## Language 设计原则 · ASN.1 术语与声明式约束

**设计决定。** 对每个类型、成员、约束及可复用定义，先明确抽象值集合。含义一致时，优先复用 ASN.1 的定义和名称。明确列出支持的子集。只有具体协议案例揭示了表达缺口，才引入最小的协议中立扩展。协议专属事实由 Profile 声明。此原则适用于整个 Language。下文选项形态与新增绑定仍为**提案**。

1. **只声明一次。** 作者使用 Protobuf。优先使用原生结构，仅用类型化选项补充缺失信息。文中的 ASN.1 记法用于评审含义。保留唯一声明来源和一条到 CoreSyntax IR 的转换路径。
2. **保持语义层次。** 约束限制所属实例的值。布局决定消费哪些位。接收方 Profile 决定如何恢复。默认值、标签或列表大小均不能隐式代替其他决策。
3. **命名前核对等价性。** 比较存在性、单位、顺序、重数、未知值和方向。每处差异记录一个反例、缺少的信息、所属层和拒绝时点。已有表达式能保持这些观察结果时直接复用。
4. **执行细节留在内部。** 作者声明允许的值和必要的线上事实。加载时推导检查、计数器及其执行时点。新增拼写本身不引入构造子、运行时回调或协议分支。

结合[术语审查](#asn1-audit)、[类型示例](type-system.zh-CN.md#asn1-values)、[存在性实例](encoding-rules.zh-CN.md#presence-subtype)及[加载检查](compilation-design.zh-CN.md#constraint-admission)评审。首先用 NAS 检验表达能力。

## 1. Option 命名与作用域

正文使用 ASN.1 标准拼写，如 `BIT STRING` 和 `SEQUENCE OF`。Protobuf 选项标识符用下划线代替空格，写成 `BIT_STRING` 和 `SEQUENCE_OF`。原生语法保留 `oneof`、`repeated` 和 `optional`。业务字段用 snake_case。`Bit3` 和 `UInt3` 等名称属于可复用类型库。类型名不隐含布局。

类型化选项和编码格式名采用大写。显式导入后，在能唯一解析时优先使用 `(BITS)` 和 `(NAS.M) = { form: TLV }` 等短名。有歧义或来自无关包时加限定名。分层包候选见 §2.12。下列 CI 证据使用早期 nas 包。

使用 protoc 3.21.12 验证了大写 BITS 和 M.TLV。在 nas 及 nas.fivegmm 中，限定名称与简写生成的 Descriptor 字节一致；无关 package 中的简写被拒绝。[CI 记录](https://github.com/odango-chan/jiesheng-codec/actions/runs/52433002744).

该结果仅覆盖最小 POC，不代表完整 Option 集合或编辑器语义高亮已验证。

<a id="support-authoring"></a>

### 1.1 NAS-R06 · 声明支持范围 · 提案

在版本化源绑定中统一声明。默认 `Full` 覆盖所有声明的入口、操作及其规定结果。另立 `Restricted` 修订版，写明父版本、保留入口和排除分支。每项指定根、引用点、传输方向、操作、选择谓词、判定位置、原因和源规则。复用已有类型化事实和 CaseId。无需第二份字段目录、新的 Protobuf 关键词、调用方开关或隐式回退。

例如，某入口在 Decode 保留缺失及标志清零分支，排除标志置位分支。Encode 需要独立绑定。缺失类型化实现不能授权原样交付。见[支持域语义](semantic-contracts.zh-CN.md#support-domain)和[加载](compilation-design.zh-CN.md#ld-u)。

## 2. 基础语义与 ASN.1 映射

抽象类型优先采用 ITU-T X.680 的术语。Protobuf 提供对象结构和语言绑定；类型 Option 补充原生结构不能表达的语义；编码参数由协议 Profile 解释。名称一致不代表采用 BER 或 PER。

| 抽象类型 | Protobuf | 类型选项 | 值约束或关系 | 线上事实 |
| --- | --- | --- | --- | --- |
| BOOLEAN | bool | BOOLEAN | 单值 | BITS、码值映射 |
| INTEGER | uint32 / int32 / uint64 / int64 | INTEGER | 单值、区间 | BITS、数值表示 |
| ENUMERATED | enum | ENUMERATED | 声明的成员 | BITS、WIRE_VALUE |
| BIT STRING | bytes，变长时另带逻辑位数 | BIT_STRING | SIZE 按位 | 位序、范围 |
| OCTET STRING | bytes | OCTET_STRING | SIZE 按八位组 | 固定范围或 LENGTH / BOUNDARY |
| SEQUENCE | message | SEQUENCE | 有序成员、存在性 | 布局、依赖 |
| SEQUENCE OF | repeated | SEQUENCE_OF | SIZE 按元素、WITH COMPONENT | COUNT 或有界终点 |
| CHOICE | oneof | CHOICE | 选中一个分支 | 选择器、CASE、消费归属 |

NULL、SET、SET_OF 暂列入术语目录，不承诺本阶段支持。NAS 带 IEI 的可选字段不直接等同于 ASN.1 SET。SIZE 表示抽象值的大小约束，不等同于线上 LENGTH 前缀。OPTIONAL、DEFAULT 和 M/C/O 分别描述抽象存在性、默认值和协议使用位置，不得互相推导。CONDITION、DELEGATE、BOUNDARY 及 T/L/V 属于编码或协议扩展，不是 ASN.1 基础类型。

[早期样例](../generic-codec/fixtures/nas_options.proto)与[分层样例](../generic-codec/fixtures/layered/core/options.proto)验证不同版本的选项。[审查表](#asn1-audit)列出差异。任一样例编译通过均不能证明已覆盖本设计。

![ASN.1 抽象类型](../../assets/schema/asn1-schema-layers.zh-CN.svg)

### 2.1 编写规则

使用标准 Protobuf message、enum、oneof、repeated 和显式 presence。使用类型化 nas 自定义选项描述线缆格式。字段编号不表示位偏移。T/V/TV/LV/TLV/LV-E/TLV-E 是编码组合，不是值类型。M/C/O 是使用位置的协议分类，不是对象基数。

### 2.2 示例：普通 5GMM Header

**普通 5GMM Header 位布局**

```mermaid
block-beta
columns 8
EPD["EPD · 8 bits"]:8
Spare["Spare · 4 bits"]:4 SHT["Security header type · 4 bits"]:4
MT["Message type · 8 bits"]:8
classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
class EPD,SHT,MT wire
```

Header 的字段定义如下。

```proto
message Plain5gmmHeader {
  option (SEQUENCE) = true;
  uint32 extended_protocol_discriminator = 1 [(BITS) = 8];
  uint32 spare = 2 [(BITS) = 4];
  uint32 security_header_type = 3 [(BITS) = 4];
  uint32 message_type = 4 [(BITS) = 8];
}
```

线缆共三个八位组。第二个八位组高四位为 spare，低四位为 security header type。普通头的 EPD、spare 和 security header type 固定值约束仍须由 Profile 明确声明；本示例未提供完整约束。其他类型的完整可编译示例仍待补齐。


### 2.3 语义参数与检查要求

下表规定每类语义必须明确的信息。参数可以由类型定义、字段选项或 Profile 提供，但来源必须唯一。表中列出的是设计要求，不是已实现的 Option 声明。未声明的线缆行为不得由 Load 猜测。

| 语义 | 必须明确的信息 | 必须覆盖的异常与边界 |
|---|---|---|
| Boolean / Integer / Enumerated | 位宽、符号、数值映射 | 未知枚举值、越界、零值存在性 |
| Bits / Octets | 位数或长度来源、位序 | 截断、填充、父边界 |
| SEQUENCE | 字段顺序、结束条件 | 重叠、遗漏、尾部剩余 |
| CHOICE / Selector | 有序的类型化键分量、分支谓词、分帧规则、值分支或接收动作、位段所有者 | 分量缺失、键歧义、分帧冲突、越界 |
| SEQUENCE OF / COUNT | 元素类型、来源、分支合法区间、终止方式及余量归属 | 禁止的零计数、数量不符、终点歧义、无进展 |
| Length / Boundary | 单位、宽度、包含范围、父边界 | 溢出、截断、剩余 |
| Presence / Condition | M/C/O、识别依据、谓词作用域及用途 | 缺失、未知、前向依赖 |
| Constraint | 操作数、方向、所属作用域、投影、有界路径、谓词及检查时点 | 实例错误、操作数不可用、违规或遍历无界 |
| Delegate | 区域、Profile、局部参数、消费合同 | 无界、不支持、消费不符 |

默认值须由版本化合同显式给出。条件、长度和选择器依赖须在使用前解析。见[组合规则](encoding-rules.zh-CN.md)与[准入检查](compilation-design.zh-CN.md)。

### 2.4 ASN.1 类型覆盖与支持范围

类型目录以 X.680 为参考，不宣称实现完整 ASN.1。下表按 NAS 优先级划分；是否需要某类型仍以全量协议审计为准。

| 类型族 | 类型 | 本阶段处理 |
|---|---|---|
| 基础值 | BOOLEAN、INTEGER、ENUMERATED、BIT STRING、OCTET STRING | 优先定义 |
| 组合 | SEQUENCE、SEQUENCE OF、CHOICE | 优先定义 |
| 其他组合 | SET、SET OF | 保留；不将无序 IE 直接等同于 SET |
| 其他基础值 | NULL、REAL、OBJECT IDENTIFIER、RELATIVE-OID | 暂不承诺支持 |
| 字符串 | UTF8String、NumericString、PrintableString、IA5String、VisibleString、BMPString、UniversalString 等 | 暂不新增构造器；按实际字符集与编码合同分析 |
| 时间 | UTCTime、GeneralizedTime、TIME 及日期时间类型 | 暂不新增构造器；NAS 时间字段不自动采用 ASN.1 时间编码 |
| 特殊类型 | EXTERNAL、EMBEDDED PDV、CHARACTER STRING、OID-IRI、RELATIVE-OID-IRI | 延后 |
| 开放类型 | 由类型标识或上下文选择的值类型 | 仅分析显式 Selector 或有界 Delegate；不引入外部过程状态 |

<a id="asn1-audit"></a>

#### 2.4.1 全语言术语审查 · 提案

审查范围包括 §2 的八个核心类型、约束、组合、名称解析和两套选项样例。依据 [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en)、[X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en)、[X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 和 [X.683](https://www.itu.int/rec/T-REC-X.683-202102-I/en) 的 02/2021 版。术语一致不代表已实现相应选项，也不承诺接受标准允许的全部形式。

**抽象层直接复用**

| 依据 | 复用的含义 | 对声明的影响 |
| --- | --- | --- |
| X.680 §§18–20、22–23、25–26、29 | §2 的八个类型名及其值类别 | 有序重复用 `SEQUENCE OF`，单个活动分支用 `CHOICE`。列表保留重复项。 |
| X.680 §§49–51.5 | 单值、包含子类型、值域与 `SIZE` | 为复用的子集命名，在使用位置收紧基础类型。`VALUE`、`FIXED` 和 `RANGE` 是对应的 Protobuf 表示。 |
| X.680 §25、§51.8 | `OPTIONAL` 允许省略。`PRESENT` 和 `ABSENT` 可收紧允许的存在状态。 | 指定成员用 `WITH COMPONENTS`，约束每个列表元素用 `WITH COMPONENT`。见 [SI6LLA 实例](encoding-rules.zh-CN.md#presence-subtype)。 |
| X.680 §50 | `UNION`、`INTERSECTION`、`EXCEPT` 和 `ALL EXCEPT` 在同一父值域上运算。 | 保留嵌套层次。字段限制与类型域取交集。排除运算以左操作数为范围，`ALL EXCEPT` 以父域为范围。 |

**只映射含义一致的部分**

| 依据 | 可复用概念 | 限制或扩展 |
| --- | --- | --- |
| X.680 §§13–16、§25.5、X.683 | 定义、引用和参数化 | 采用 Protobuf 导入与限定类型名。嵌套头保留路径。`COMPONENTS OF` 会展开成员。暂缓成员展开和通用类型参数。 |
| X.680 §§19、22 | 命名数值和命名位 | 可用于文档及显示。名称本身不能限定值域、分配线上码值或允许裁去有意义的零位。见[实例](type-system.zh-CN.md#asn1-values)。 |
| X.680 §25.12 | `DEFAULT` 使省略在抽象层等价于给定值。 | 仅在等价成立时使用该术语。需要时另存观测到的缺失状态。禁止从 Protobuf 标量读取结果推断默认值。 |
| X.681 §§9–14 和 X.682 §10 | 信息对象、表约束与成员关系 | [§2.6.2](#object-sets) 提议采用有限子集。完整信息对象记法暂缓。 |
| X.682 §11 | `CONTAINING` 和 `ENCODED BY` 描述编码内容。 | 仅为满足相应内容约束的场景保留名称。后者要求对象标识符。不透明载荷、Profile 引用或委托名本身无法提供相应保证。 |
| X.682 §9 | `CONSTRAINED BY` 引入用户定义约束。 | [EBI 投影](encoding-rules.zh-CN.md#match-authoring)需要项目给出类型化定义。标准关键词无法定义遍历路径。 |

**保留项目现有术语**

| 层次 | 术语 | 理由 |
| --- | --- | --- |
| 线上编码 | `BITS`、`WIRE_VALUE`、`COUNT`、`LENGTH`、`BOUNDARY`、`END` | 位宽、码值、计数来源、长度覆盖、区域和停止位置独立于值集。此处 `END` 指局部区域终点。 |
| 选择 | Selector、`CASE`、`CONDITION`、分派 | X.680 §30 的选择类型引用指定分支的类型，无法读取判别值或调度条件字段。 |
| Profile | M/C/O、T/L/V、IEI、重复和恢复策略 | X.680 §31.2 的标签及 ASN.1 扩展标记无法规定 NAS 分帧、重复和恢复。仅凭带标签不能选用 `SET` 或 `SET OF`。 |
| 执行 | `DELEGATE`、不透明字节、游标、预算、`CountWhere` | 源声明绑定到现有计划与失败合同。作者声明载荷及其边界。 |

#### 2.4.2 样例对照 · 提案

将 §2 的两套样例与下列目标对照。保留固定输入。转换须显式标记版本。有歧义或有损的转换阻断准入。

| 现有拼写 | 目标与评审决定 |
| --- | --- |
| `OCTETS = 16` | 固定八位组值使用 `OCTET_STRING.SIZE.FIXED = 16`。若原声明还划定输入边界，另保留长度合同。 |
| `SEQUENCE = DECLARATION_ORDER` | 分层样例以 `SEQUENCE = true` 表示有序结构。显式保留源顺序。 |
| oneof 上的 `SELECTOR` | 值类型用 `CHOICE`，保留选择器元数据。分层样例的偏移与位宽仅覆盖简单探测。复合选择绑定仍待完成。 |
| `SEQUENCE_OF.BOUNDARY = END` | `SEQUENCE_OF.END = true` 可表示在已知局部终点停止。独立保留外层区域。数量和长度并存时两者都要检查。 |
| `SIGNED_RANGE`、`UNSIGNED_RANGE`、`MIN`、`MAX` | 保留有无符号区别与显式端点。这些字段携带具体数值。ASN.1 §51.4.4 的 `MIN` 和 `MAX` 表示未指定的端点。选项缺失不能表示这些边界。 |

### 2.5 约束与编码参数

| ASN.1 概念 | 候选表达 | 边界 |
|---|---|---|
| 单值、值范围 | VALUE、RANGE | 不决定线上位宽 |
| SIZE | SIZE | BIT STRING 按位，OCTET STRING 按八位组，集合按元素计数 |
| OPTIONAL、DEFAULT | 原生 presence 与显式默认值合同 | 不等同于 M/C/O；默认值不自动决定线上省略 |
| WITH COMPONENT、WITH COMPONENTS | 全部元素，或指定的字段和分支 | 与线上存在条件的区别见 §2.6.1 |
| FROM、PATTERN | 字符集与模式约束 | 延后，按协议需求启用 |
| 扩展标记、一般集合运算、表约束 | 暂缓 §§2.6.1–2.6.2 以外的形式 | 不承诺完整支持 X.680/X.682 |

BITS、LENGTH、COUNT、选择器元数据和 BOUNDARY 描述线上编码。SIZE 约束不产生前缀。区分值违规与边界无法确定。编译验证前评审选项类型和挂载位置。相同含义避免引入别名。

![SIZE 与 LENGTH 对比](../../assets/schema/size-length-comparison.zh-CN.svg)

示例：RAND 的值大小固定为 16 octets；TV 格式不生成 L。另一种假设的 TLV 字段可采用 8-bit 长度前缀，同时要求值大小为 4～16 octets。长度 3 或 17 即使可由前缀表示，也违反 SIZE 约束。该 TLV 是合成示例，不代表具体 NAS IE。COUNT 与集合 SIZE 同理：前者定义线上计数，后者限制元素数量。

### 2.6 ASN.1 标准分工与公共 SIZE 约束

| 标准 | 设计参考 |
|---|---|
| X.680 | 抽象类型、子类型约束 |
| X.681 | 信息对象与开放类型 |
| X.682 | 通用约束与组件关系 |
| X.683 | 参数化与复用 |
| X.690 | BER/CER/DER 编码 |
| X.691 | PER 编码 |

依据 [X.680 (2021) §51.5.2–51.5.4](https://www.itu.int/rec/T-REC-X.680-202102-I/en)，SIZE 单位由父类型确定。

| 类型 | SIZE 单位 |
|---|---|
| BIT STRING | bit |
| OCTET STRING | octet |
| SEQUENCE OF / SET OF | 元素 |
| Character String | 字符，而非 octet |

公共 SIZE 选项当前提议使用固定大小与闭区间。零值有效。两个数值端点须显式存在且 MIN 不大于 MAX。LENGTH 仍需明确编码单位。仅凭 bytes 容器无法确定 BIT STRING 的逻辑位数。

候选定义（尚未编译）：

```protobuf
message SizeRange {
  optional uint64 MIN = 1;
  optional uint64 MAX = 2;
}
message SizeConstraint {
  oneof constraint {
    uint64 FIXED = 1;
    SizeRange RANGE = 2;
  }
}
message OctetStringOptions {
  SizeConstraint SIZE = 1;
}
// FieldOptions extension, provisional number.
extend google.protobuf.FieldOptions {
  OctetStringOptions OCTET_STRING = 50011;
}
```

```protobuf
message AuthenticationParameterRand {
  option (SEQUENCE) = true;
  bytes value = 1 [(OCTET_STRING).SIZE.FIXED = 16];
}
message VariableValue {
  option (SEQUENCE) = true;
  bytes value = 1 [(OCTET_STRING).SIZE.RANGE = { MIN: 4 MAX: 16 }];
}
```

RAND 是实际 NAS 实例；VariableValue 为合成实例。固定大小不再提供第二种简写。旧 BITS/OCTETS fixture 暂保留，待统一迁移及 CI 验证。

<a id="declarative-constraints"></a>

### 2.6.1 统一声明式约束 · 提案

在类型或类型的特定使用位置声明允许的值。可在请求消息的使用位置收紧复用类型的约束。作者只在类型化 Protobuf 选项中声明一次。[ASN.1 示例](encoding-rules.zh-CN.md#match-authoring)供评审时核对含义。无需第二份输入文件或表达式解析器。

| ASN.1 参照 | 本提案中的含义 | 候选选项映射 |
| --- | --- | --- |
| `SIZE (0..15)` | 限定所绑定值的大小 | `SIZE.RANGE = { MIN: 0 MAX: 15 }` |
| `WITH COMPONENT` | 本列表每个元素都满足内部约束 | `WITH_COMPONENT` |
| `WITH COMPONENTS`、`PRESENT`、`ABSENT` | 约束指定成员或分支 | `WITH_COMPONENTS`、`PRESENT`、`ABSENT` |
| `UNION`、`INTERSECTION`、`EXCEPT`、`ALL EXCEPT` | 在同一父域内组合允许的值集 | `UNION`、`INTERSECTION`、`EXCEPT`、`ALL_EXCEPT` |
| `CONSTRAINED BY` | 对有类型的出现项投影施加声明的约束 | `CONSTRAINED_BY` 携带投影并复用 `SIZE` 节点 |

[ITU-T X.680 (02/2021) §§50–51](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 定义值集记法。[X.682 (02/2021) §9](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 提供用户定义约束的记法。投影规则由项目按版本定义。用类型化数据绑定所属实例、重复路径、元素子类型及大小。注释、单独的类型名或任意回调均无法提供此绑定。

对嵌套重复，首轮提案仅含编码规则 §7.1 的两种模式。普通成员见[存在性约束](encoding-rules.zh-CN.md#presence-subtype)。整数见[有限值域](type-system.zh-CN.md#asn1-values)。通用集合表达式暂缓。`CountWhere`、饱和上限和退出检查时点归计划层。线上 `COUNT` 和 `LENGTH` 保持原有职责。

其余成员应保持不受限时，用显式部分规约（`...`）。完整规约中，允许约束为缺失且未列出的成员隐式缺失。SEQUENCE 中按声明顺序列出成员，每个最多一次。CHOICE 中最多要求一个分支存在。见 X.680 §§51.8.6–51.8.10。

<a id="object-sets"></a>

### 2.6.2 Dispatch 与 CHOICE 共用一份关系声明 · RV-06/07 · 提案

**设计决定。** 每个绑定只声明一次类型化键与允许目标的对应关系。查表和值检查从同一批行推导。另行保留如何取得键、如何消费载荷以及发布何种对象的依据。本提案仅覆盖固定版本下有限、封闭的集合。

| 角色 | 作者声明 | 推导出的职责 |
| --- | --- | --- |
| Registry | 有名对象集、类、版本、各行及其来源 | 解析当前用法适用的子集。其他规则独立保留。 |
| Selector | 类型化分量到键列的有序绑定 | 在当前作用域取得证据。关系本身不读取任何位。 |
| Dispatch | 以入口或作用域内 IE 为目标的关系 | 编译为 C4，带目标索引和移交边界。 |
| CHOICE | 以局部分支为目标的关系 | 编译为 C4 并核对选中的 `oneof` 成员。接收动作可能不产生值。 |

**标准含义。** [X.681 (02/2021) §§9–14](https://www.itu.int/rec/T-REC-X.681-202102-I/en) 描述信息对象类、对象、对象集、关联表及字段类型。类型字段给出开放类型。只有校验类型到成员的映射后，才能用封闭的 Protobuf 联合表示有限的允许类型集合。成员号、载荷类型和键分别标识不同事物。

[X.682 (02/2021) §§10.1–10.21](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 区分单列的简单表约束与筛选相容行的成员关系约束。以下抽象片段假定所在模块已定义各消息体类型。省略线上分帧和安全保护外壳。十进制码值对应 [NAS 案例](../../validation/nas/nas-schema-mapping.zh-CN.md#relation-cases)。

```asn1
NAS-ENTRY ::= CLASS {
    &epd INTEGER,
    &mt INTEGER,
    &Body
}

NasEntries NAS-ENTRY ::= {
    { &epd 126, &mt 65,  &Body RegistrationRequestBody } |
    { &epd 126, &mt 86,  &Body AuthenticationRequestBody } |
    { &epd 126, &mt 88,  &Body AuthenticationRejectBody } |
    { &epd 46,  &mt 194, &Body EstablishmentAcceptBody } |
    { &epd 46,  &mt 201, &Body ModificationRequestBody }
}

PlainMessage ::= SEQUENCE {
    epd  NAS-ENTRY.&epd  ({NasEntries}),
    mt   NAS-ENTRY.&mt   ({NasEntries}{@epd}),
    body NAS-ENTRY.&Body ({NasEntries}{@epd,@mt})
}
```

EPD 选择消息族。允许的消息类型随 EPD 确定。消息体须同时符合两列。分别检查三列会误收 (126, 86, AuthenticationRejectBody)。成员关系拒绝它。此处未把任何单列声明为 `UNIQUE`。X.681 的该关键词指定单个标识字段。项目在所属作用域内核对组合键。

**复用边界**

- 本子集的被引用成员使用同一类、同一集合的值字段。`@epd` 从文本最外层结构解析，`@.id` 从最内层包围它的 SEQUENCE 或 SET 解析。禁止跨活动帧按名称搜索。引用不可进入同一 CHOICE 的另一分支。
- 按 §§10.17–10.18，发起引用的成员缺失时，仅该关系满足。它存在时，所引用的成员必须存在。独立存在性约束仍然适用。尚未读取的键属于证据不可用，不能据此判定缺失。
- 对受约束的类型字段，§10.21 在引用标识字段时要求唯一选中行。其他情况下标准允许多行。可执行子集要求在任何依赖读取之前确定唯一有效决策。物理顺序、掩码、位宽、方向、错误处理及反向编码需要[项目绑定](encoding-rules.zh-CN.md#relation-binding)。
- 现有 Registry 还承载长度、存在性等规则。只提取有类型化字段依据的关系，保留对其他规则的引用。不得把整个 Registry 转成 CHOICE 声明，也无需增加 ASN.1 解析器。

<a id="registry-derivation"></a>

### 2.6.3 从 Registry 规则推导约束 · 提案

每次源迁移分别回答三个问题。已声明的关系能否改写为标准值约束？不提供原谓词时，能否仅从类型推断该关系？停用冗余来源能否保持执行结果？三者分别记录证据。[NAS 审计](../../validation/nas/nas-schema-mapping.zh-CN.md#registry-asn1)回答第一问，并为第二问提供有限的顺序证据。

设 P 表示目标存在，C 表示声明的条件成立。仅对已知事实求值。在共同所属实例上依据 X.680 §§50–51.8 组合类型化子集。

| 关系 | 允许的值 | 区分关系的见证 |
| --- | --- | --- |
| 仅必要 | `¬P ∨ C` | 条件成立时目标仍可缺失。 |
| 仅充分 | `¬C ∨ P` | 条件为假时目标仍可存在。 |
| 双向等价 | `(P ∧ C) ∨ (¬P ∧ ¬C)` | 两种不一致均失败。 |

**Registration Request。** 在 [T3512 绑定](../../../examples/NAS/schema/nas_rules.proto#L19716-L19757)中，提供定时器要求另外两个字段均存在。下列 ASN.1 简化视图使用示意载荷类型。标签仅区分示例中的三个可选成员。

```asn1
TimerView ::= SEQUENCE {
    mico  [0] INTEGER OPTIONAL,
    t3324 [1] INTEGER OPTIONAL,
    t3512 [2] INTEGER OPTIONAL
}
AllowedTimerView ::= TimerView (
    WITH COMPONENTS { ..., t3512 ABSENT }
    UNION
    WITH COMPONENTS { ..., mico PRESENT, t3324 PRESENT }
)
```

八种掩码中五种通过。若改成双向等价，会误拒两个前提均满足但定时器缺失的情况。此关系约束值，无法决定何时读取带标签 IE。[等价与执行检查](../../verification/formal/formal-verification.zh-CN.md#registry-proof)完成前保留原谓词作为来源证据。

对分支选择，先建立类型化键、同行归属及未命中策略，再考虑[对象集](#object-sets)。部分成员约束须保留未涉及的分支。`CONSTRAINED BY` 可指明剩余的项目义务，仅使用该记法不计入直接推导。

<a id="layout-surface"></a>
### 2.6.4 布局与计数的最小声明 · 提案

用 SEQUENCE 声明有序成员。用 SEQUENCE OF 与 SIZE 声明列表基数（X.680 §51.5）。以下 NR CGI 列表视图简化了条目内部位布局，用于说明边界。

```asn1
NrCgiView ::= OCTET STRING (SIZE (8))
NrCgiList ::= SEQUENCE (SIZE (1..300)) OF NrCgiView
```

仅声明 SIZE 无法确定计数前缀。[NAS 绑定](../../validation/nas/nas-schema-mapping.zh-CN.md#layout-count-audit)使用 16 位无符号前缀计量发送条目。将其与列表绑定一次。派生计数只按现有断言合同暴露。无计数的尾部列表需要已认证的终点或显式终止规则。

| 作者意图 | 声明方式 |
| --- | --- |
| 必选序列或类型化子项 | 采用类型顺序及唯一子绑定。[恢复检查](encoding-rules.zh-CN.md#layout-recovery)通过后生成本层调度。 |
| 单一计数列表 | 只声明一次范围。绑定计数来源、位宽及列表。生成默认计数等式。 |
| 操作决定内容 | 使用既有选择行，关联列表或常量、守卫及后续动作。 |
| 物理结构 | 按需保留显式放置、共享归属、长度测量、区域或标记策略。 |

本轮不新增关键字。作者省略重复步骤表时仍在编译证据中保留稳定 ID。示例不变更对外 Protobuf 语法。

<a id="child-declaration"></a>
### 2.6.5 调用子类型 · 提案

普通类型化成员可在所选类型具有唯一明确的嵌套绑定时省略重复的子布局 ID。复用限于当前出现位置。引入 IE 值的字段须明确值合同和外层长度的归属。不得重复引入外部标签或长度。仅管辖特定列表元素或某一分支的绑定仍限原处使用。

分别检查三个问题。哪份声明授权调用子项？这次出现在哪里结束？哪些值域仍由外部合同负责？仅凭类型名称和唯一的 Registry 搜索结果无法保证这些性质。见[编码](encoding-rules.zh-CN.md#child-extent)、[准入](compilation-design.zh-CN.md#ld-child-scope)及 [NAS 实例](../../validation/nas/nas-schema-mapping.zh-CN.md#child-scope-audit)。审计标签不新增作者关键字。

<a id="extent-binding"></a>
### 2.6.6 LENGTH、COUNT 与 BOUNDARY 的统一绑定 · 提案

按使用位置和选定分支声明一份关系。测量目标只需指定一次，可为值或区域。将线上字段、单位、归属及后续动作关联到该目标。由类型和已准入编码 Profile 唯一确定的事实可以省略。各量仍须有独立依据。

| 作者声明 | 编译器推导 |
| --- | --- |
| SEQUENCE OF 与 SIZE | 该值投影允许的基数。 |
| LENGTH 及单位、起点、包含范围 | 当同一区域获认证时，生成编码测量及解码边界。 |
| COUNT 及来源和可选关系表 | 选定行的线上码、逻辑数量和物理重复目标。 |
| BOUNDARY 及作用域和后续动作 | 经检查的终点或计数返回位置。仅在归属唯一时推导精确终点。 |

**示例。** 以下 X.681 片段选取连续段压缩相关行。键由种类和码值组成。末行为接收别名。前两行说明同一码值可对应不同物理次数。

```asn1
COUNT-ROW ::= CLASS {
    &kind INTEGER,
    &code INTEGER,
    &logical INTEGER,
    &physical INTEGER,
    &send BOOLEAN
}

CountExamples COUNT-ROW ::= {
    { &kind 0, &code 2,  &logical 3,  &physical 3, &send TRUE } |
    { &kind 1, &code 2,  &logical 3,  &physical 1, &send TRUE } |
    { &kind 1, &code 15, &logical 16, &physical 1, &send TRUE } |
    { &kind 1, &code 31, &logical 16, &physical 1, &send FALSE }
}
```

在抽象投影上使用[同行约束](#object-sets)。两列计数及发送标志属于关系数据，不增加线上字段。规范发送行和允许的接收别名只声明一次。编码选择唯一获准的逆行。压缩连续段保留逻辑数量输入，或从独立验证过的展开值推导。逆向不唯一时拒绝。

**完整绑定示例。** 设一个有长度前缀的值包含一系列部分列表。下表用评审记法表示已有声明。计数映射为拟加入编码 Profile 的内容。

| 目标 | 声明 | 推导的交接点 |
| --- | --- | --- |
| IE 值 | LENGTH 从前缀后按八位组计，内部为部分列表的 SEQUENCE OF | BOUNDARY 为已检查的值终点。 |
| 部分列表 | 按种类选择 CHOICE，COUNT 取自同一头部并通过对象集映射 | 从所选主体的实际返回处开始下一部分。无第二个长度。 |
| 种类 0 或 1 | 一个 PLMN 后接选定物理数量的 3 八位组 TAC | 码值 2 对应含头部 13 或 7 个八位组。两者均表示 3 个逻辑条目。 |

SIZE 约束值。X.681 提供对象集，X.682 关联各列。Profile 确定位放置、测量起点、复合键唯一性、接收上限和后续动作。编码合同无法确定的事实须显式保留。

[编码合同](encoding-rules.zh-CN.md#extent-rules)给出线上效果。[完整 NAS 对照](../../validation/nas/nas-schema-mapping.zh-CN.md#extent-audit)包含忽略和保留码。这些均为设计示例。本轮未引入新作者关键字、对外 Protobuf 选项或通用表达式求值器。

<a id="placement-binding"></a>
### 2.6.7 推导尾段 · 提案

编码规则把 SEQUENCE 声明顺序绑定为线缆顺序后即可沿用。变长子项返回下一位置，共享组只推进一次。字段号和对象遍历顺序均不能确立线缆顺序。用 X.681 对象集表示有限关系，以 X.682 约束关联各列。例如两个单位宽字段可由选择器和已检查的局部余量选出（缺席，缺席）、（存在，缺席）、（存在，存在）之一。Encode 按输入字段组合选择。本例拒绝第四种组合。

关系给出允许的组合。Profile 提供线缆宽度、方向、终点归属和[接收策略](encoding-rules.zh-CN.md#tail-action)。不得从 OPTIONAL、SIZE 或可扩展性推断丢弃权限。不提议新增关键字。

<a id="placement-exit"></a>
**编写裁决。** 对[已审计的有序尾段](../../validation/nas/nas-schema-mapping.zh-CN.md#placement-matrix)省去独立 Placement 语法。保留 Profile 对宽度、掩码和作用域的声明。未裁决的计数或接收动作须显式保留，增加位置关键字无法确定这些事实。无需兼容前端。[候选模型不含 C7](semantic-contracts.zh-CN.md#six-layout)。

<a id="optional-projection"></a>
### 2.6.8 可选值与验证作用域 · 提案

保留 OPTIONAL 及 Absent 和 Present 的区别。字段只声明一次，给出收发证据、定界所有者及外层值约束。编译器据此推导 [C4 结果映射](semantic-contracts.zh-CN.md#basis)。作者无需写入额外布尔标签、空备选项、回调或断言节点。值缺席不能推出键未识别。

例如标志后跟可选数值。标志清零允许缺席，标志置位则必须提供数值，即使数值为零。线上标志仍由声明的所有者读写。完整值约束可以拒绝冲突组合，但无法在决定是否读取数值时提供尚不可用的标志。见[准入规则](compilation-design.zh-CN.md#ld-basis)。

<a id="parameter-source"></a>
### 2.6.9 作者须声明的内容 · 提案

协议需要时声明选择证据、长度单位和原点、值约束关系、重复停止依据、恢复许可和输出顺序。分支地址、迭代计数器、计费位置、覆盖图和回滚机制由 Load 与运行时负责。值约束不能安装读取器或恢复动作。例如，投影列表至多保留一个值，并未说明第二个完整出现能否消费。接收策略须另行授权。

[参数闭包检查](compilation-design.zh-CN.md#ld-param)不增加作者可执行扩展。无法表达的关系须显式评审，不能回退到嵌入脚本或旧 Schema 规则。

<a id="quant-derive"></a>
### 2.6.10 按证据推导 · 提案

作者直接声明协议事实或引用带版本的绑定，同一事实只提供一次。现有源语言使用已支持的[约束词汇](#declarative-constraints)，无需额外 ASN.1 输入、手写生成规则编号或执行脚本。对每个参数区分静态结果、具备明确前提的运行时计算及作者决定。即使计划缩小，第三列的事实也不能省略。

| 参数域 | 可静态推导或在所列证据就绪后生成 | 作者或 Profile 须提供 |
|---|---|---|
| SelectorSpec | 封闭对象集和分量关系可生成可达行、查冲突，在反向唯一时建立逆映射。声明的标志关系可生成布尔投影。 | 键来源、位所有权、键空间、优先关系、方向、未知处理及规范别名。值层 CHOICE 本身不给出线上标签。 |
| BoundarySpec | SIZE 与单位给出可接受范围。固定八位组数给出精确跨度。线上顺序和子项唯一返回位置已知时推导下一游标。发送时测量已出现的值。 | 单位映射、决定长度的线上表示、端序、原点、包含规则、精确性及余量丢弃权限。范围本身不能决定前缀。 |
| ExitCheck | 将已支持的 WITH COMPONENT(S)、存在性、范围或集合约束降为带守卫检查。指定投影的上限为 m 时，可推导已检饱和点 m+1。 | 所有者、方向、物理或有效投影、错误映射及外部约束的含义。不能从后置条件推断读取顺序。 |
| RepeatSpec | SEQUENCE OF 给出元素类型。求声明计数范围和条件约束的交集。证据足够时求最小宽度或进展下界。 | 计数编码或停止证据、标记所有权、出现序号、恢复及不完整尾部处置。保留值的 SIZE 不能决定物理尝试。 |
| ResultBinding | 解析字段身份、基数、显式存在性支持和类型化槽形状。由声明的顺序生成可发送出现的已检排列。 | 别名解析、输出顺序、重复策略、重放保证及适配器必须保留的区别。标量默认值不能证明缺席。 |

静态计算在所有准入解释下须有唯一结果。动态计算须在实际执行阶段唯一确定。若相同的可用证据仍允许两种合法替代，须补充判别依据或排除该分支。例如可选字段固定为三个八位组时，宽度已知，存在性仍可能无法确定。见[计量案例](../../validation/nas/nas-schema-mapping.zh-CN.md#quant-nas)。

<a id="budget-author"></a>
### 2.6.11 可选字段与费用 · 提案

声明存在性、依赖和形态可判定的时点。缺席结果即使不消费位也可能需要工作。同一规范化声明的等价写法在相同成本版本下必须到达相同的[逻辑请求](semantic-contracts.zh-CN.md#budget-contract)。字段选项不选择更便宜的调度。决策表特化由 [Load 裁决](compilation-design.zh-CN.md#ld-budget)。

<a id="schedule-language"></a>
### 2.6.12 调度独立性 · 提案

作者声明依赖、存在性、边界及各项事实可得的阶段。不通过 Schema 选项暴露 [A/B/C](compilation-design.zh-CN.md#ld-schedule)。两个可选字段可以共享已有事实。仅凭声明相邻不能提前读取。若后续守卫使用前一正文的结果，即使两者定宽也要保留依赖。

<a id="presence-author"></a>
### 2.6.13 编写分方向存在性关系 · 提案

为每个[存在性关系](semantic-contracts.zh-CN.md#presence-contract)注明目标、活动父项、事实来源、方向和效果。分别记录必带和禁带依据。例如，选择器匹配时，发送方可能必须携带某个外层可选标签。接收诊断仍按可选项处理。值内的某一位还可以决定必选子项的精确宽度。三种声明不能用同一段条件文本代替。保留现有 Protobuf 字段号和选项含义。本节不批准新语法。

<a id="joint-author"></a>
### 2.6.14 可推导的存在性 · 提案

选择器及其分支只声明一次。存在谓词若重复同一比较，保留来源标识，从已授权的选择推导其结果。发送限制独立表达蕴含。长度只在指定单位和作用域中校验范围。计数为零仍可选中空的 SEQUENCE OF。保留它与未选中分支的区别。样本中没出现其他分支不能授权收窄声明。见[联合检查](compilation-design.zh-CN.md#ld-joint)。

<a id="extent-author"></a>
### 2.6.15 声明测量区域 · 提案

明确测量单位、前缀、覆盖值和改变位宽的选择器。计数关联到对应列表和逻辑到物理的映射。前一子项终点已证时可按声明顺序定位后继。由外层范围推导容量检查。保留协议上限、局部忽略策略及可选分支的激活条件。零长度分支即使没有编码正文，也可能有协议含义。[编译设计](compilation-design.zh-CN.md#ld-extent)

<a id="rebuild-author"></a>
### 2.6.16 省略重复正文 · 提案

声明可以命名关系并请求特定版本的默认展开。保留所有者、角色、单位、标识及使用位置绑定。必须显式选用。缺少导入或引用未解析仍属错误。普通 SEQUENCE 可提供顺序，CHOICE 提供候选，SEQUENCE OF 提供元素类型。各自仍需相应的编码决定。若默认展开会损失信息，保留选择器、例外下限、具名测量字段与终止条件。

作者可将测量直接绑定到具名同级字段。插入另一个同级字段时，按位置替换可能静默错位。该表示仅用于[来源比较](../../validation/nas/nas-schema-mapping.zh-CN.md#rebuild-nas)。[加载器](compilation-design.zh-CN.md#ld-rebuild)先展开再验证。本节未批准新增公共关键字或改变消息字段号。

<a id="syntax-author"></a>
### 2.6.17 精简字段声明 · 提案

抽象关系采用 [ASN.1 词汇](#object-sets)。存储候选保留原生 [Protobuf oneof](https://protobuf.dev/programming-guides/proto3/#oneof)。为组绑定一个类型化键关系。成员缺席、显式未知分支和被忽略的出现项含义不同。重复组件需要自己的出现和终止规则。不能因为约束拒绝多值就把独立可选字段合并为 oneof，否则可能丢失诊断证据。

[NAS 提案](../../validation/nas/nas-schema-mapping.zh-CN.md#syntax-pb)使用具有公共参数类型的[自定义选项](https://protobuf.dev/programming-guides/proto2/#customoptions)。每字段至多选择一个字段扩展。M、C、O 分别声明必选、条件、可选。F 附加参数而不声明存在性类别。原生 optional 单独控制宿主存在性。大写名称由导入包限定。字段名右侧编号仍为 PB 字段号。

**本版展开默认值。** 声明槽位从一开始。一个组占一个槽位。显式 order 仅替换当前字段的槽号，不移动后续槽位。保留原保留号。由唯一类型化目标恢复普通条件引用。别名单独关联。无匹配则无引用，多匹配须消歧。字段合同要求守卫时必须成功解析。

* 格式与角色采用[编码映射](encoding-rules.zh-CN.md#syntax-encoding)。显式区分来源和角色是否给出。长度或计数引用默认来源为派生，显式来源优先。重复字段默认为可选列表，带外框字段默认为不重复。最后应用给定的重复性，UNSET 恢复缺席。
* `layout`、`count`、`length`、`width`、`tail`、`delegate`、`check` 引用类型化规则。尾部引用还标记可变位置。`counted_by` 指向同级字段。选择器默认使用当前所有者的同级作用域。显式来源范围优先。仅祖先选择导入具名祖先。成员码与字段号独立。
* 即使给出假值或零也保留声明存在性。[加载](compilation-design.zh-CN.md#ld-syntax)时拒绝载体冲突、不支持的组合及非法作用域。候选选项字段和公共消息字段分开。采用前须评审新选项包及其编号。

<a id="inherit-author"></a>
### 2.6.18 类型默认值、公共头部与位置覆盖 · 提案

类型提供值的可复用事实。使用位置将值绑定到载体。前缀是作用于已有字段的具名参数集，在消息上显式选择。保留字段名、编号、标签、类型、分组和保留范围。[编译过的 NAS 示例](../../validation/nas/nas-schema-mapping.zh-CN.md#inherit-pb)保持公共头部扁平。不能凭字段命名自动引入前缀。

* 仅从同一单位、同一区域的选定类型继承缺失端点。显式零值有效。类型硬约束继续生效。单独报告来源区间冲突。位置覆盖不得扩大物理容量。
* 格式、标识、标识宽度决策、位置条件、定位和错误策略继续绑定使用位置。当前仅观察到一种格式可作评审证据，不为将来用途建立默认值。
* 区分类型参数默认值与 ASN.1 值层 DEFAULT。书写时省略元数据既不提供值也不表示字段缺席。来源映射分别保留未声明、继承及显式取消。

[字段选项](#syntax-author)继续承载本地参数。NAS 试验用 `option (NAS.PREFIX) = MM` 选择公共前缀。继承端点的必选长度前缀字段采用 `(NAS.M) = { form: LV }`。另一写法 `(NAS.M).LV` 需要不同的选项定义。本节保留实际编译过的形式。表达位宽无需引入包装类。见[加载](compilation-design.zh-CN.md#ld-inherit)。

<a id="surface-author"></a>
### 2.6.19 选择 PB 声明写法 · 提案

写法是同一组有类型参数的不同表示。固定[默认值](#inherit-author)、协议策略、公共字段声明和规则注册表。[NAS 对照](../../validation/nas/nas-schema-mapping.zh-CN.md#surface-nas)使用三份互斥导入环境。此处字母仅用于本次对照。

| 写法 | 同一绑定的语法 | 合同 |
|---|---|---|
| A | `(NAS.O) = { form: TLV iei: 0x20 }` | 单一聚合。有外框的位置写明格式，已选前缀提供格式时可省略。 |
| B | `(NAS.O).TLV = { iei: 0x20 }` | 路径选择有类型的分支。INNER 表示无外框的存在性角色。F 直接使用参数体。单参数 F 采用点路径叶子。 |
| C | `(NAS.O) = TLV, (NAS.IEI) = 0x20` | 扩展独立。INNER 记录无外框的存在性。无存在性扩展表示未声明角色。 |

建议评审后新声明采用 **A**。保留原生标量、枚举、repeated 和 oneof。每字段选零或一个字段扩展。角色本身有意义时保留空标记。依次书写外框、标识、局部边界、位坐标和规则引用。属性间留一个空格。长聚合按属性换行。覆盖默认值的零、假值和 UNSET 必须显式给出。前缀不占字段号。

B 缩短了许多有外框声明。在单一聚合中书写格式，实测编译器可发现重复属性。拆成点路径赋值后，回读可能丢失先前选择。C 对每个属性重复命名空间。B 和 C 均保留为实验。扩展编号重叠的包不得混用。避免仅为表达位宽而引入新的值包装类型。名称由 Profile 定义。[编译设计](compilation-design.zh-CN.md#ld-surface)规定拒绝与版本管理。

<a id="bit-author"></a>
### 2.6.20 静态位分配 · 提案

保留[聚合写法 A](#surface-author)。Profile 可为具有固定基点的完整记录显式选择一种分配方向。该选项在**编译时确定位置**。它不改变值的高低位含义，也不授予读取权限。未选择时，不从声明顺序获取坐标。原本未定位的字段继续遵循布局合同。

* LOW 从八位组的低位端开始分配。HIGH 从高位端开始分配，可跨八位组延续。[编码规则](encoding-rules.zh-CN.md#bit-encoding)规定锚点和停止条件。
* 采用[有类型的位宽合同](type-system.zh-CN.md#bit-types)。当记录和标量类型能确定全部参数时，可移除空的纯参数选项。P 保留空的存在性标记。另见 [U 的两种例外](#scalar-author)。
* 显式锚点包含八位组编号。本 Profile 在锚点缺省 MSB 时取第 8 位。由顺序推导的槽位同时省略两项坐标。拒绝单独给出的 MSB。声明顺序、字段号及运行时存在模式彼此独立。

[NAS 试验](../../validation/nas/nas-schema-mapping.zh-CN.md#bit-nas)增加一个消息扩展。拼写和编号均属试验。方向、顺序或位宽变动会使相应所有者及其使用位置的旧结果失效。迁移前评审核算后的布局差异。

<a id="scalar-author"></a>
### 2.6.21 推荐 Schema 语法总览 · U · 提案

采用[聚合写法 A](#surface-author) 和[静态分配 P](#bit-author)。U 提取公共参数，并允许在两种限定条件下省略标记。先写原生 proto3 声明。保留名称、编号、保留区间、存在性、顺序和真实 oneof 组。下面是采用试验导入路径的完整 IE。另见[编译实例与迁移成本](../../validation/nas/nas-schema-mapping.zh-CN.md#scalar-nas)。

```protobuf
syntax = "proto3";
package ca.protocol.nas.v1;

import "nascodec/v1/nas_options.proto";
import "nas_compact.proto";
import "nas_scalar.proto";

message NasKeySetIdentifier {
  option (nascodec.v1.nas_ie) = {
    name: "NAS key set identifier"
    specification: "3GPP TS 24.501 V19.6.2"
    clause: "9.11.3.32"
    table: "9.11.3.32.1"
    value_min_octets: 1
    value_max_octets: 1
    repetition: NAS_IE_REPETITION_NOT_REPEATED
  };
  option (NAS.PACK) = LOW;

  uint32 nas_key_set_identifier = 1 [(BITS) = 3];
  bool tsc = 2;
  reserved 3 to 22;
}
```

**先选值类型。** BOOLEAN 对应 `bool`。非负 INTEGER 子集用 `uint32` 或 `uint64`。ENUMERATED 用 `enum` 并单独定义码点策略。OCTET STRING 用 `bytes`。用字节承载 BIT STRING 时还须给出有效位数及填充策略。仅在文本编码明确时使用 `string`。Boolean 与 BitN 用于设计记法。换成包装消息会改变赋值与存在性。见[类型与约束](type-system.zh-CN.md#scalar-types)。

| 结构 | 声明 | 还需要的证据 |
|---|---|---|
| SEQUENCE | `message` | 布局中的声明顺序。字段号标识 PB 成员。 |
| SEQUENCE OF | `repeated` | 元素布局、进展、重数与独立停止条件。 |
| CHOICE | `oneof` | 有效选择器、码域、作用域、分支窗口及未知项处置。optional 合成组不提供选择器。 |
| 开放分派 | [对象集](#object-sets) | 唯一键与结果类型。组件关系绑定支配实例。区分不透明保留与忽略。 |
| 约束 | [有类型谓词](#declarative-constraints) | 在 Registry 解析目标字段和方向。分开保留必要性、充分性、诊断和适用性。 |

**每字段至多选一个扩展。** 导入 `ca.protocol` 包中的公共定义。在后代包能唯一解析时用短名，否则加限定名。NAS 包拥有外框和角色。按下表顺序选择。

| 选择 | 写法 | 准入条件 |
|---|---|---|
| 信息完整 | 裸字段 | 原生字段、[继承的公共头](#inherit-author)、已证实的紧排槽位或下述两种省略。 |
| 协议存在性 | `(NAS.M)`、`(NAS.C)`、`(NAS.O)` | 本使用位置为必选、条件或可选。所有局部覆盖写入同一聚合。 |
| 只有位宽 | `(BITS) = 3` | 已验证紧排记录中的无符号整数或枚举，位宽为正。 |
| 公共定位或范围 | `(WIRE) = { at: 5 bits: 10 }` | `at msb bits lo hi` 的非空子集。按类型校验。 |
| 其他字段事实 | `(NAS.F)` | 没有 M/C/O 角色。关联、来源、覆盖及公共参数写在一起。 |

**空角色。** 仅明确选用 U 版本的 Profile 可以这样恢复裸 `proto3_optional` 字段。紧排 Boolean 没有条件绑定时恢复 O。未紧排的消息字段有且仅有一个 EXECUTABLE、BOTH、BICONDITIONAL 目标绑定时恢复 C。要求所有者、字段及评审过的默认值一致。无法判定的裸可选字段拒绝加载。未评审模块、关系调整中或有非空覆盖时显式保留角色。见[加载准入](compilation-design.zh-CN.md#ld-scalar)。

**参数字典。** 选项和常量大写，有类型的属性小写。采用[外框与单位规则](encoding-rules.zh-CN.md#scalar-encoding)。保留显式覆盖的零、假和 UNSET。只继承有定义的默认值。

| 键 | 含义 |
|---|---|
| `form iei min_octets max_octets` | V、TV、TV4、LV、LV_E、TLV、TLV_E。标识及 V 的局部边界。 |
| `at msb bits lo hi` | 局部八位组、最高位、物理跨度、含端点的下界与上界约束。 |
| `role source order` | HEADER 或 SPARE，WIRE、DELEGATED 或 ABSENT 来源覆盖，显式槽位顺序。 |
| `layout count counted_by length width tail delegate check` | 元素布局、计数规则、同级计数字段、长度派生、长度位宽规则、放置、委托与一致性。仅同级计数项指向字段。 |
| `selector code code_kind origin ancestor` | 支配字段、分支值、判别码域、查找范围与具名祖先。 |
| `multiplicity decode_only value_bits omit_li` | UNSET、REQUIRED_LIST 或 OPTIONAL_LIST 覆盖，存储策略，外层值跨度和长度指示注解抑制。 |

头部完全匹配才选择 `NAS.PREFIX` 的 MM、SM 或 PROTECTED。`NAS.PACK` 默认 OFF，须证明本类型适用 LOW 或 HIGH。保留现有 `nascodec.v1` 的 `nas_file nas_message nas_ie nas_wire nas_envelope`，分别承载注册表、消息、IE、固定位区和信封。剩余语法见[规则声明](#syntax-author)。U 不新增可执行构造子。SIZE 保留为[有类型约束实验](../../validation/nas/nas-schema-mapping.zh-CN.md#scalar-tests)。当前提案仍用位数描述物理宽度。

#### 完整消息与 CHOICE 的读法

以下声明分属各自模块。原有元数据文字保留以便追溯。头部策略中历史字段元数据引用现在通过前缀解析。鉴权请求展示必选 V、LV 和可选 TV、TLV、TLV_E。EAP 字段仍有注册表关联。QoS 参数展示按码选择分支。此次对照保留独立方向规则 `R-QFD-EPS-BEARER-IDENTITY-MO`。列表、固定备用区与条件分支见[时延预算实例](../../validation/nas/nas-schema-mapping.zh-CN.md#scalar-nas)。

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
  uint32 spare_half_octet_2 = 6 [(NAS.M) = { form: V min_octets: 1 max_octets: 1 at: 4 bits: 4 role: SPARE source: WIRE }];
  Abba abba = 7 [(NAS.M) = { form: LV }];
  optional AuthenticationParameterRand authentication_parameter_rand = 8 [(NAS.O) = { form: TV iei: 0x21 }];
  optional AuthenticationParameterAutn authentication_parameter_autn = 9 [(NAS.O) = { form: TLV iei: 0x20 }];
  optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
  reserved 900 to 999;
}

message QosFlowParameter {
  QosFlowParameterIdentifier identifier = 1 [(WIRE) = { at: 1 bits: 8 }];
  uint32 length = 2 [(NAS.F) = { at: 2 bits: 8 length: "R-LENGTH-QOS-FLOW-PARAMETER-CONTENTS" }];
  oneof value {
    FiveQi five_qi = 3 [(NAS.F) = { selector: "identifier" code: 0x01 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    QosFlowBitRate gfbr_uplink = 4 [(NAS.F) = { selector: "identifier" code: 0x02 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    QosFlowBitRate gfbr_downlink = 5 [(NAS.F) = { selector: "identifier" code: 0x03 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    QosFlowBitRate mfbr_uplink = 6 [(NAS.F) = { selector: "identifier" code: 0x04 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    QosFlowBitRate mfbr_downlink = 7 [(NAS.F) = { selector: "identifier" code: 0x05 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    AveragingWindow averaging_window = 8 [(NAS.F) = { selector: "identifier" code: 0x06 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    EpsBearerIdentityParameter eps_bearer_identity = 9 [(NAS.F) = { selector: "identifier" code: 0x07 code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID }];
    UnknownQosFlowParameter unknown = 15 [(NAS.F) = { selector: "identifier" }];
  }
}
```

<a id="rel-author"></a>
### 2.6.22 V · CHOICE 公共选择器与结构化规则关联 · 提案

V 在 [U](#scalar-author) 基础上适用于注册表封闭且版本明确的模块。每项事实只选一个声明来源。保留协议存在性声明。在真实 PB oneof 上声明公共选择器，在成员上声明线缆码。长度和计数由注册表的类型化引用指明目标字段。覆盖项保留在使用位置。见[全量审计](../../validation/nas/nas-schema-mapping.zh-CN.md#rel-nas)。

#### 信息对象视图

采用 [X.681 关联表和 X.682 组件关系](#object-sets)作为语义模型。每行由已解析的键、分支身份、载荷类型及适用条件组成。将引用值绑定到支配它的实例。此 PB 子集对每个组使用有限表。加载时要求活动结果唯一或守卫分区已证明互斥。表本身不定义取码字节或接收动作。

```protobuf
message QosFlowParameter {
  QosFlowParameterIdentifier identifier = 1 [(WIRE) = { at: 1 bits: 8 }];
  uint32 length = 2 [(WIRE) = { at: 2 bits: 8 }];

  oneof value {
    option (NAS.SELECT) = { selector: "identifier" code_kind: NAS_DISCRIMINATOR_KIND_QOS_FLOW_PARAMETER_ID otherwise: 15 };
    FiveQi five_qi = 3 [(NAS.CASE) = 0x01];
    QosFlowBitRate gfbr_uplink = 4 [(NAS.CASE) = 0x02];
    QosFlowBitRate gfbr_downlink = 5 [(NAS.CASE) = 0x03];
    QosFlowBitRate mfbr_uplink = 6 [(NAS.CASE) = 0x04];
    QosFlowBitRate mfbr_downlink = 7 [(NAS.CASE) = 0x05];
    AveragingWindow averaging_window = 8 [(NAS.CASE) = 0x06];
    EpsBearerIdentityParameter eps_bearer_identity = 9 [(NAS.CASE) = 0x07];
    UnknownQosFlowParameter unknown = 15;
  }
}
```

这是 NAS 模块中的完整声明，沿用原导入、辅助类型和注册表。选择器为同级字段。码 `0x01` 对应字段号 3。多个码共用 QosFlowBitRate，值仍须区分所选成员。`otherwise: 15` 表示策略允许时未匹配码所用的 PB 成员号。另存实际码值。`0x07` 仍有独立的方向条件。长度规则通过注册表的精确引用定位名为 `length` 的字段。

| 写法 | 解析规则 |
|---|---|
| `NAS.SELECT` | OneofOptions。同级用 `selector`。具名外层作用域用 `origin` 和 `ancestor`。线缆类型八位组使用独立来源，不虚构同级字段。 |
| `code_kind` | 显式编码分支的码域。无编码的兜底成员不继承该属性。零码值仍有效。 |
| `NAS.CASE` | 只有 `code` 时使用的 FieldOptions 简写。还需位宽、委托或来源时用带 `code` 的 `NAS.F`。 |
| `guarded: true` | 在此子集中，从支配字段上唯一可执行的相等或单值成员关系推导各已知键。证明声明的已知集合覆盖完整。保留原谓词。 |
| `otherwise` | 可选的组内兜底成员号。要求成员真实存在、无编码且无冲突绑定。未声明兜底时保留部分映射。 |

#### 长度、计数和布局

下列相邻字段属于 QosFlowDescription。原头部、备用区及操作字段保留在所属类型中。

```protobuf
uint32 number_of_parameters = 4 [(WIRE) = { at: 3 msb: 6 bits: 6 lo: 0 hi: 63 }];
repeated QosFlowParameter parameters = 5;
```

计数规则同时指向两端。列表布局按元素类型精确恢复，同级反向引用按同一所有者关系恢复。`local_counter: false` 保留反向引用的缺席状态，计数规则仍然生效。单值布局关联保持显式。不得按字段邻近性推测作用域。[加载器](compilation-design.zh-CN.md#ld-rel)校验[测量合同](encoding-rules.zh-CN.md#rel-encoding)。注册表证据不完整的版本须保留显式关联。

<a id="field-author"></a>
### 2.6.23 W · 按用途声明字段 · 提案

[上一版 V](#rel-author) 用 `NAS.F` 汇集多个属性。W 在固定版本的封闭模块内删除该扩展及全部用法。保留原生字段、真实 oneof、编号、M/C/O 和注册表。字段可组合不同用途的选项。每项事实只能有一个同级来源。以下摘自[全量实验](../../validation/nas/nas-schema-mapping.zh-CN.md#field-nas)，省略导入和既有消息选项。最后两行分别位于原消息和选择组内。

```protobuf
message Abba {
  bytes value = 1 [(NAS.BIND) = "R-DELEGATED-ABBA"];
}

message OperatorDefinedDnnCriteria {
  uint32 number_of_dnn_pairs = 1 [(WIRE) = { at: 1 bits: 8 lo: 1 hi: 255 }];
  repeated OperatorDefinedDnnValue dnn_pairs = 2 [(NAS.MIN_ITEMS) = 1];
}

// Tmgi
bytes mbms_service_id = 2 [(WIRE) = { at: 2 bits: 24 }, (NAS.BIND) = "R-DELEGATED-TMGI", (NAS.SOURCE) = WIRE];

// ServiceLevelAaServerAddress.address
bytes fqdn = 5 [(NAS.BIND) = "R-DELEGATED-FQDN", (NAS.CASE) = 4, (NAS.SOURCE) = WIRE];
```

| 作者要表达的事实 | W 的写法和限制 |
|---|---|
| 值域归属 | `NAS.BIND` 指向一个固定的外部值域规则。若整个记录的直接字段共享规则，可声明 `NAS.DEFAULT_BIND`。使用位置可覆盖可替换的默认关联。规则 ID 本身不授权读写。 |
| 值来源 | `NAS.SOURCE` 覆盖来源默认值。定宽 bytes 也可能直接来自线缆。`NAS.DEFAULT_SOURCE` 仅作用于普通成员。`ABSENT` 表示来源元数据缺失，字段本身仍可存在。 |
| 列表 | 原生 repeated 保留顺序。仅对已确认活动时非空的列表提议 `NAS.MIN_ITEMS = 1`。实验只映射旧 REQUIRED_LIST 标志。`NAS.LOCAL_COUNTER = false` 关闭同级别名，计数规则继续生效。 |
| 组合与例外 | `NAS.CASE` 可与 WIRE、BIND、SOURCE 合用，零码必须保留。`NAS.ORDER`、`NAS.LAYOUT`、`NAS.DECODE_ONLY`、`NAS.VALUE_BITS` 分别描述顺序、单值布局、仅解码存储、外层值位数。`NAS.PREFIX_REPETITION = UNSET` 保留前缀未指定的重数。 |

这是对[开放类型和约束](type-system.zh-CN.md#field-types)的有限映射。默认值属于声明展开，不能补造缺失的协议值。一次只选一个语法版本。禁止混入旧 F 或让独立选项和 M/C/O 重复主张同一事实。扩展编号为试验用途。保留 V 作为对照。

<a id="keys-author"></a>
### 2.6.24 K · 按规则种类解析的键与公共 SIZE · 提案

[W](#field-author) 将每种例外拆成独立扩展。K 保留原生字段和 M/C/O，沿用 CHOICE 的 SELECT 与 CASE。只在闭合、版本固定的模块内试用。以下摘自[全量编译](../../validation/nas/nas-schema-mapping.zh-CN.md#keys-nas)。省略导入和消息元数据。后三行分别位于原消息内。

```protobuf
message Abba {
  bytes value = 1 [(NAS.BIND) = D_ABBA];
}

message OperatorDefinedDnnCriteria {
  uint32 number_of_dnn_pairs = 1 [(WIRE) = { at: 1 bits: 8 lo: 1 hi: 255 }];
  repeated OperatorDefinedDnnValue dnn_pairs = 2 [(SIZE).min = 1];
}

// Tmgi
bytes mbms_service_id = 2 [(WIRE) = { at: 2 bits: 24 }, (NAS.BIND) = D_TMGI, (NAS.SOURCE) = WIRE];

// ReceivedMbsInformation
Tmgi tmgi = 8 [(NAS.BIND) = L_MBS_TMGI_SESSION_ID_LAYOUT];

// RemoteUeContextList
repeated RemoteUeContext remote_ue_contexts = 2 [(WIRE).counter_alias = false];
```

| W 的声明 | K 的规则 |
|---|---|
| DEFAULT_BIND、DEFAULT_SOURCE、PREFIX_REPETITION | 在所属消息的 `NAS.DEFAULTS` 下分别写 `.bind`、`.source`、`.prefix_repetition`。三个维度独立。只作用于当前类型的适用成员。 |
| BIND、LAYOUT | `NAS.BIND` 引用已生成的规则键。存在性选项内部使用同一枚举的 `bind` 属性。D_ 代表委托，L_ 代表布局。须检查实际规则内容及目标类型。若同一位置同时需要两类显式引用，当前单键语法不能表达，保留旧版本。 |
| SOURCE | 独立覆盖值来源。无绑定也可使用。保留 M/C/O 的 source 属性。禁止同时从两个位置指定同一属性。 |
| MIN_ITEMS | 在 repeated 字段写 `(SIZE).min = 1`。仅此形式进入当前 v8 试验。与条件存在性并用时，先求活动性再应用大小约束。 |
| ORDER | 满足[相邻计数条件](encoding-rules.zh-CN.md#keys-wire)时省略列表顺序。前置计数器的显式顺序保留。 |
| LOCAL_COUNTER、DECODE_ONLY、VALUE_BITS | 使用 `WIRE.counter_alias`、`WIRE.decode_only` 和 `WIRE.value_bits`。保留 false、仅解码属性及外层跨度。不得把 WIRE 作为任意规则引用入口。 |

例如 `option (NAS.DEFAULTS).bind = D_PLMN_IDENTITY;` 使六个数字引用同一规则。键名由生成器维护。切换版本需重编译选项与使用模块。禁止混用旧扩展号。

<a id="rg-author"></a>
### 2.6.25 G · Registry 单一声明来源 · 提案

[K](#keys-author) 让使用位置显式选择键。G 把规则身份、正文、显式目标和布局发布角色放在同一行。字段仍定义业务类型、编号、存在性和线缆属性。编译器生成符号、正反向索引及旧版投影。生成物只读。

以下是输入片段。`target` 和 `publish` 属于实验输入 `registry.in`。完整行还含结构化正文和就绪状态。普通 Protobuf 工具读取生成后的模块。

```text
    id: "R-DELEGATED-ABBA"
    target: "Abba#1"
    kind: NAS_RULE_KIND_DELEGATED_STRUCTURE

    id: "R-ALTERNATIVE-NSSAI-LAYOUT"
    kind: NAS_RULE_KIND_ELEMENT_LAYOUT
    publish: IE
```

```protobuf
message Abba {
  bytes value = 1;
}

// ExtendedCagInformationListEntry
repeated ExtendedCagIdWithAdditionalInfo additional_info_items = 9 [(NAS.C) = {}, (SIZE).min = 1];
```

第一例由目标选择外部域。第二例由元素类型和分段关系恢复布局与尾部。保留条件角色和激活后的条数。没有唯一目标时拒绝猜测。`Owner#*` 只在冻结的直接成员集内展开。新增成员须复核。保留值来源、别名例外与选择器。

建议采用[生成索引](compilation-design.zh-CN.md#rg-load)。若要求从字段直接跳到规则，先保留 K 的编辑视图。G 的 [IDE 实测](../../validation/nas/nas-schema-mapping.zh-CN.md#rg-tests)覆盖生成行到枚举。字段到源行需要额外的定义提供器。

<a id="rp-author"></a>
### 2.6.26 列表激活与无载荷分支 · 提案

`repeated` 声明值容器。`SIZE` 约束已激活的元素数。父消息存在、指示位或操作码决定是否激活。若空列表表示清除，应保留可选父消息或独立指示位。生成类中不能用列表真假代替父级存在位。

在[选择表](type-system.zh-CN.md#rp-types)中区分有载荷、已定义且无载荷、保留值和已知但不支持的分支。无载荷时保留选择码，允许对应的载荷 oneof 未设置。编码拒绝多余载荷。保留值的接收动作单独声明。禁止用任意未命中来推断无载荷。

例如，父级缺席、已出现但有 0 项、已出现且有 1 项但该项只有头，三种取值均可区分。见[全量审计](../../validation/nas/nas-schema-mapping.zh-CN.md#rp-nas)。

<a id="cu-author"></a>
### 2.6.27 CHOICE 表与单值行 · 提案

一张表可以同时给出选择条件、值类型和分帧方式。借用 [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) 信息对象类定义列，用对象集列出合法关联，按 [X.682 §10](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 组件关系约束的思路，使键和值取自同一行。下表是概念模型。动作、边界和发送限制属于 Profile。

| 键 | 类型 | PB 映射 | 接收 |
|---|---|---|---|
| 1 | INTEGER (0..255) | 选中数值成员，含 0 | 读 1 八位组 |
| 2, 3 | NULL | 保留独立键，载荷未设 | 读 0 八位组 |
| 其他 | 无 | 不导出成员 | 仅在授权且能独立定界时忽略该项 |

把公共来源放在组级。复合键保留其余条件和作用域。若 Registry 已唯一确定行，生成关联。缺少规范授权时不能从补集合成 NULL 或忽略动作。保留已有空消息成员，无需新 PB 关键字。见[逐成员核对](../../validation/nas/nas-schema-mapping.zh-CN.md#cu-nas)。

<a id="jr-author"></a>
### 2.6.28 使用位置与联合选择 · 提案

[选择表](#cu-author)的行描述键和值之间的关系。同一类型可出现在不同方向和不同父分支。Profile 先确定使用位置及其方向，再应用该位置可见的对象集。方向是消息的发送方向。编码和解码都可能处理同一方向。

借用 X.681 的信息对象类来定义列。每行给出命名空间、使用角色、方向、键谓词、值类型或无值动作、定界和条文来源。借用 X.682 组件关系约束，把实例中的控制字段和值绑定到同一行。多个字段可共同决定一行。接收归一化、错误处置和共享位布局仍由 Profile 明示。此映射不改变传输语法。

Registry 已唯一确定的关联只写一次。编译器生成反向引用和选择索引。保留显式声明以消除歧义。省略选择器不能改变公开的 `oneof`、字段号、类名或类型跳转。见[生成条件](compilation-design.zh-CN.md#jr-load)。

<a id="ot-author"></a>
### 2.6.29 H · 由对象集绑定开放类型 · 提案

[早期 V](#rel-author) 在 oneof 上写选择器。[H 实验](../../validation/nas/nas-schema-mapping.zh-CN.md#ot-nas)将确定性关联归入 Registry。对于同一模块，作者删除 `NAS.SELECT` 和成员上的来源属性。保留 `oneof`、独立的成员编号和 `NAS.CASE`。无需新增 PB 关键字。

采用 [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) 的信息对象类组织键域、键值、载荷类型、定界合同和方向。按 [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 组件关系在同一实例上关联控制字段与开放类型。先按命名空间、角色和方向选择对象集，再用键选行。方向来自协议消息或明确的入口绑定。不得由调用 Encode 或 Decode 推断。

沿用 V 的 QosFlowParameter 示例。删去公共选择器行，保留全部成员。实验的 Registry 输入增加以下一行。

```text
domain QosFlowParameter.value type=QosFlowParameterIdentifier code_kind=QOS_FLOW_PARAMETER_ID otherwise=15
```

这里 type 绑定唯一的控制枚举类型。code_kind 供旧描述符投影。otherwise 指定候选载体。该行属于实验输入格式。未声明的回退不因成员名、顺序或空选项自动产生。多解时要求显式限定关联。参见[加载规则](compilation-design.zh-CN.md#ot-load)。

<a id="oc-author"></a>
### 2.6.30 I · 以信息对象集关联成员 · 提案

[H](#ot-author) 删除选择来源的重复声明。I 进一步删除 `NAS.CASE` 扩展和作者侧 `code_kind`。保留原生 `oneof`。采用 [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) 的信息对象集和 [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 的表约束与组件关系思想。以下是 Registry 输入示例。

```text
domain Non3gppDevice.connection_information type=Non3gppPduSessionType map=4:1,5:2,6:3,7:5
```

左项是组内 PB 字段号，右项是十进制协议键。以字段号解析成员及开放类型。最后一项选择以太网。变更声明顺序不应改变映射。单值条件已唯一确定键时省略映射。旧分类只在兼容导出时补回。见[逐项计量](../../validation/nas/nas-schema-mapping.zh-CN.md#oc-nas)。

<a id="ub-author"></a>
### 2.6.31 J · 同一对象集中的关联与处置 · 提案

[I](#oc-author) 保留独立处置表。J 在同一个限定组内声明成员、余集和处置。删除最后 6 个内联 `code`。原生 `oneof` 和成员号保留。以下是 Registry 中的一行。

~~~text
domain QosFlowParameter.value type=QosFlowParameterIdentifier otherwise=15 map=3-9:1 on=unsupported:unknown:L8:deny:skip:9.11.4.12
~~~

`3-9:1` 明确指定闭区间和首键。字段号 3 至 9 分别映射到 1 至 7。不得按声明顺序补齐缺号。`on` 依次记录谓词、分类、边界、发送、接收和条款。谓词在限定域解释。必须先确认长度才能跳过。见[计量与限制](../../validation/nas/nas-schema-mapping.zh-CN.md#ub-nas)。

<a id="pe-author"></a>
### 2.6.32 L · 单一的线缆顺序 · 提案

同一序列只声明一次顺序。有完整布局时，以布局为准。否则按声明顺序将真实 CHOICE 折叠为一个位置。忽略合成的 optional 分组。Protobuf 标签只标识成员。禁止按标签排序。导入渠道必须保留声明顺序。

取消 `Placement`、尾部锚点、段号和回调。无需重建旧规则。保留条件、长度来源、计数来源、位掩码及委托边界。固定宽度优先使用已有类型或使用位置约束。缺少宽度时必须补充证据。参见 [NAS 实例](../../validation/nas/nas-schema-mapping.zh-CN.md#pe-nas)。

<a id="es-author"></a>
### 2.6.33 M · 从类型生成顺序程序 · 提案

在 [L](#pe-author) 的单一顺序上取消显式 `ELEMENT_LAYOUT`。作者只写类型和影响线缆解释的事实。结构遵循 [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 的 SEQUENCE、SEQUENCE OF 和 CHOICE。约束借鉴 [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en)。各协议定义自己的传输语法。

按声明顺序遍历成员。真实 CHOICE 占一个位置。列表引用元素类型。作用域末端隐含返回。保留入口角色、独立定界、位共享和分组求值等不可由类型唯一确定的事实。它们以类型或使用位置为键，不形成另一份顺序清单。禁止引用生成步骤编号。

以 [NAS](../../validation/nas/nas-schema-mapping.zh-CN.md#es-nas) 为例，`ProtocolDescriptionEntry` 的头扩展与载荷列表各有独立守卫。无需作者写出步骤或结束标记。编译器仍需生成两次条件判断。

### 2.7 公共数值约束与 Option 分层

INTEGER 的抽象值域与线上位宽独立。候选整数约束复用固定值与闭区间结构；有符号和无符号值域分别表达，避免 uint64 上界被 sint64 截断。BOOLEAN 仅需布尔固定值；ENUMERATED 使用枚举成员约束，不自动把枚举编号当作线上编码。

```protobuf
message SignedRange {
  optional sint64 MIN = 1;
  optional sint64 MAX = 2;
}
message UnsignedRange {
  optional uint64 MIN = 1;
  optional uint64 MAX = 2;
}
message IntegerConstraint {
  oneof constraint {
    sint64 SIGNED_VALUE = 1;
    uint64 UNSIGNED_VALUE = 2;
    SignedRange SIGNED_RANGE = 3;
    UnsignedRange UNSIGNED_RANGE = 4;
  }
}
```

![Option 分层](../../assets/schema/type-option-architecture.zh-CN.svg)

| 类型 Option | 抽象约束 | 独立编码参数 |
|---|---|---|
| BOOLEAN | VALUE | BITS、布尔编码映射 |
| INTEGER | VALUE / RANGE | BITS、符号表示、位序 |
| ENUMERATED | 成员集合 | BITS、显式编码映射 |
| BIT_STRING | SIZE | 位序、逻辑位数 |
| OCTET_STRING | SIZE | LENGTH、BOUNDARY |
| SEQUENCE | 组件约束 | 顺序、局部边界 |
| SEQUENCE_OF | SIZE、重复值约束（§2.6.1） | COUNT、LENGTH、BOUNDARY |
| CHOICE | 分支约束 | Selector、CASE |

示例：QFI 的线上宽度为 6 bits；宽度本身只允许表示 0–63，不能据此断言协议允许全部值。抽象合法域须独立引用协议定义。合成反例：无符号 8-bit 字段的 RANGE 为 4–16，值 3 可编码但违反约束；值 256 无法编码。范围端点缺失或反序应在 Load 阶段拒绝。上述候选仅覆盖 64-bit 整数，不宣称完整 ASN.1 INTEGER 值域。尚未编译。

### 2.8 原生 Protobuf 与类型 Option 的职责

不为原生语法已有的结构重复定义 Option。类型 Option 只补充协议抽象语义；编码参数独立声明。以下为候选裁决，不代表已实现。

| 类型 | 原生表示 | 必须补充的语义 |
|---|---|---|
| BOOLEAN | bool | 仅在需要时声明固定值与编码映射 |
| INTEGER | int32/int64/uint32/uint64/sint32/sint64 | 协议值域、线上位宽与符号表示 |
| ENUMERATED | enum | 显式线上编码映射及未知值策略 |
| BIT_STRING | bytes 或公共包装类型 | 逻辑位数及尾部填充规则 |
| OCTET_STRING | bytes | SIZE 约束；无约束时不重复声明类型 |
| SEQUENCE | message | 明确线上顺序与字段布局 |
| SEQUENCE_OF | repeated | SIZE 与线上终止条件 |
| CHOICE | oneof | Selector、分支编码映射 |

原生字段编号不表示线上顺序、IEI 或 Selector 值。原生 repeated 不产生 NAS Count。原生 bytes 不产生 NAS Length。Protobuf 默认值不等同于协议默认值。普通 message 不自动等同于 SEQUENCE；包装类型与消息容器须区分。

<a id="value-authoring"></a>

#### 2.8.1 NAS-R07 · 谁提供字段值 · 提案

在每个引用点区分接收的线缆字段、结构化 Decode 结果及可写 Encode 输入。真实线缆长度可以是只读观察值。可写字段可以为零。字段号、`optional` 和派生规则分别解决不同问题。见 [Protobuf 存在性](https://protobuf.dev/programming-guides/field_presence/)。

| Encode 角色 | 版本化绑定中的声明 | 示例 |
|---|---|---|
| `Input` | 提供类型化值。说明默认值是否足够，或是否必须观察到赋值。 | 操作码或有条件的尾字段 |
| `OutputOnly` | 指明派生关系与单位。从可写输入中排除其结果。 | 共享消息中隐式存在的 `uint32` 长度 |
| `Checked` | 派生结果，允许提交可独立观察存在性的可选相等断言。 | 有显式断言合同的 `optional uint32` 计数 |

这些是[绑定角色](type-system.zh-CN.md#value-presence)。复用已有源元数据和明确的映射规则。无需新增关键词、线缆字节或公共操作。Checked 绑定可以使用独立且能表示存在性的输入形式。先经过隐式标量会丢失这一区别。

### 2.9 基础类型候选实例

以下结构摘录采用分层选项拼写。`BITS` 独立于 `INTEGER` 和 `BOOLEAN`。可按需使用共享 Boolean 包装。需要区分显式零值和缺失时遵循 §2.8.1。完整合同尚无编译证据。

```protobuf
message Boolean {
  option (SEQUENCE) = true;
  bool value = 1 [(BITS) = 1];
}
message NasKeySetIdentifier {
  option (SEQUENCE) = true;
  Boolean tsc = 1;
  uint32 key_set_identifier = 2 [(BITS) = 3];
}
message AuthenticationParameterRand {
  option (SEQUENCE) = true;
  bytes value = 1 [(OCTET_STRING).SIZE.FIXED = 16];
}
```

NAS KSI 示例中 TSC 为 1 bit，标识为 3 bits。Boolean 包装不增加 NAS 长度或标签；此处采用 0/1 编码，完整 Profile 合同仍待确认。RAND 的 15、17 octets 均违反 SIZE。KSI 的值 8 超出 3-bit 表示能力；不能仅凭位宽判断 0–7 的协议适用性。上述为结构摘录，不是完整 NAS 消息。

### 2.10 分层类型定义与作者扩展原则

基础语义保持最小。Schema 作者可自由定义、组合和复用类型，不强制使用预制包装类型。新增类型若可归约至已支持的基础语义，不需要修改 Codec。

![类型分层](../../assets/schema/schema-type-layers.zh-CN.svg)

| 层级 | 职责 | 所有者 |
|---|---|---|
| L0 | 标准 Protobuf 原生语法 | Protobuf |
| L1 | 基础 Option、约束及编码合同 | Codec |
| L2 | 可复用类型，如 Boolean、UInt3 | Schema 作者或公共库 |
| L3 | 协议类型与消息 | 协议 Schema 作者 |

基础 Option 与复用类型必须分文件维护。公共类型库可选；协议作者可以提供自己的类型库。以下目录为候选组织方式，不要求所有作者使用相同目录。

```text
schema/
  core/
    options.proto
    constraints.proto
  common/
    types.proto
  nas/
    options.proto
    types.proto
    messages.proto
```

```protobuf
// common/types.proto (excerpt)
message Boolean {
  option (SEQUENCE) = true;
  bool value = 1 [(BITS) = 1];
}
message UInt3 {
  option (SEQUENCE) = true;
  uint32 value = 1 [(BITS) = 3];
}
// nas/types.proto (excerpt)
message NasKeySetIdentifier {
  option (SEQUENCE) = true;
  Boolean tsc = 1;
  UInt3 key_set_identifier = 2;
}
```

包装消息不是真正的 typedef。Python 对象访问仍为 ksi.key_set_identifier.value。包装类型须通过明确的布局合同归约，不得根据名称或单字段结构猜测。包装不隐式增加 NAS 标签、长度或填充；显式声明的编码仍须执行。Load 检查引用、有限展开、边界和约束组合；拒绝不受支持或无法确定布局的定义。不得因复用层引入外部过程 Context。示例省略 package/import，实际跨包引用遵循标准 Protobuf 名称解析；尚未编译。

### 2.11 分层类型 POC 与最小布局语义

[CI 52437163817](https://github.com/odango-chan/jiesheng-codec/actions/runs/52437163817) 在提交 5019bea 上通过。独立 fixture 验证跨文件引用、Option 解析、嵌套包装引用、SIZE.FIXED 和 Python 对象访问。此结果不证明 NAS 编解码正确性。

WRAPPER 与单字段 SEQUENCE 在线上可以具有相同布局。若对象结构保留嵌套，且没有额外的展开或转换语义，则不需要独立 WRAPPER 构造器。候选精简方向是统一使用显式 SEQUENCE，包装仅为作者定义的普通单字段消息。不得根据字段数量推断布局。是否删除 WRAPPER 仍须通过对照 fixture 与语义合同评审；当前 POC 保留原定义。

### 2.12 文件职责与命名空间分离原则

文件按职责分层，Package 按类型可见性组织，两者不强制绑定。公共复用类型与协议定义可以分文件而共享 Package。优先采用标准 Protobuf 名称解析，使协议字段使用简洁类型名。跨文件仍须显式 import；import 不等同于命名空间导入。不得为省略限定名复制公共类型或引入语法糖。

候选共享方案：基础 Option 和跨协议公共类型位于 codec Package（不同文件）；NAS、PFCP、GTP 位于 codec 的子 Package。协议作者可在自己的 Package 定义额外类型。遇到名称冲突时使用完整限定名。最终 Package 组织以 CI 验证为准。

```protobuf
// common/types.proto
package codec;
// Boolean and UInt3 definitions

// nas/types.proto
package codec.nas;
import "common/types.proto";
message NasKeySetIdentifier {
  Boolean tsc = 1;
  UInt3 key_set_identifier = 2;
}
```

此摘录省略语法声明、核心导入和布局。§2.13 的父包解析检查只覆盖样例。

### 2.13 核心类型 Option 统一候选

父级 Package 简短名称解析（CI 52437773952）和直接 SEQUENCE Option（CI 52437894178）均已通过。独立 WRAPPER 和 LAYOUT 不再作为当前候选。公共类型使用显式 SEQUENCE，保留对象嵌套。

八种类型的候选声明见 [core/options.proto](../generic-codec/fixtures/layered/core/options.proto)。BOOLEAN、INTEGER、BIT_STRING、OCTET_STRING、SEQUENCE_OF 使用 FieldOptions；ENUMERATED 使用 EnumOptions，WIRE_VALUE 使用 EnumValueOptions；SEQUENCE 使用 MessageOptions；CHOICE 使用 OneofOptions，CASE 使用 FieldOptions。BITS 独立于类型约束。该声明仍需完整实例及 CI 验证。未知枚举策略、可变 BIT STRING 逻辑长度、符号编码、边界和 Choice 选择器的完整合同尚未闭合。

### 2.14–2.19 类型语义与审查

已迁入[类型体系](type-system.zh-CN.md)，以该文档为权威来源。
