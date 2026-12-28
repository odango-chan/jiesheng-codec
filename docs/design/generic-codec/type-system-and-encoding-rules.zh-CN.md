# ASN.1 对齐的类型模型与编码规则架构

**状态：** PROPOSED · 需要架构评审 · 未接受 · 未冻结  
**文档 Owner：** 抽象类型/值模型与编码规则分层  
**当前目标：** 优先设计 BER Profile；尚未授权生产实现  
**未来目标：** 增加 PER 时，不必重新设计抽象类型/值模型或公共 Runtime 生命周期

[English](type-system-and-encoding-rules.md) · [简体中文](type-system-and-encoding-rules.zh-CN.md)

## 1. 目的与归属

结绳需要一套稳定的语义模型来描述结构化值，并支持多种独立的线上编码方式。

ASN.1 提供成熟的抽象类型体系。BER 和 PER 是作用于 ASN.1 值的编码规则。它们不是相互竞争的类型体系。结绳以这种分层方式作为架构参照。

当前建议方向：

1. 采用与 ASN.1 对齐的抽象类型和值术语。
2. 首先定义 BER 编码规则 Profile。
3. 保留未来 PER 所需的类型、约束、存在性、扩展和开放类型信息。
4. NAS、PFCP 保留为协议自己的线上格式方言。它们不是 BER，不能改称 BER。
5. 每种源描述和线上格式都通过明确、无损的映射进入规范语义模型。
6. 共享 Runtime 生命周期和基础设施。不同 Profile 的线上语义和执行计划在必要时保持独立。

本文档负责抽象类型/值模型、编码规则分层、BER 语义清单和未来 PER 信息要求。本文档不重新定义 CoreSyntax 构造器的执行语义。该内容仍由 [Generic Semantic Contracts](semantic-contracts.md) 负责。Descriptor 和元数据要求仍由 [Schema Contract](schema-contract.md) 负责。NAS/PFCP 的具体事实仍由协议验证文档负责。

本文件是提案。存在候选映射，不代表源构造已经受支持或映射已经正确。

## 2. 必须区分的对象

| 对象 | 含义 | 示例 |
|---|---|---|
| 抽象类型 | 定义值的结构和取值域 | INTEGER、SEQUENCE、CHOICE |
| 抽象值 | 属于某类型的值，包含可观察的存在性/扩展信息 | 整数 12；选中的 CHOICE 分支 |
| 组件属性 | 修饰构造类型中的组件 | OPTIONAL、DEFAULT |
| 类型约束 | 限制值或大小 | INTEGER (0..255)、SIZE (1..16) |
| Tagging | 将 ASN.1 Tag 关联到类型/组件 | context-specific tag |
| 编码规则 | 将抽象值映射为线上 bit 或 octet | BER、PER |
| 协议线上格式方言 | 定义协议专属封装/布局 | NAS T/LV/TLV-E |
| CoreSyntax | 描述可执行线上行为的协议无关语言 | SequenceLayout、BoundedRegion |
| ProfilePlan | 针对某个 Profile 编译出的不可变计划 | BER 或 NAS 消息计划 |
| CallState | 一次 Encode/Decode 调用的可变状态 | bit cursor、region stack |

ASN.1 不等于 BER。BER 不是 TLV 的通用同义词。Protobuf Descriptor 既不是 ASN.1，也不是编码规则。

一个由 Protobuf 描述的 NAS 字段，不会因为内部模型使用 ASN.1 对齐的名称，就变成 BER 值。必须保留其 NAS 线上表示。

## 3. 规范命名原则

抽象语义相同时，使用 ASN.1 名称。内部对象属于相关但不同的执行或编码概念时，使用带限定词的名称。

### 3.1 抽象类型词汇

| ASN.1 术语 | 规范类型名称 | 决策 |
|---|---|---|
| INTEGER | Integer | 保留 |
| BOOLEAN | Boolean | 保留 |
| NULL | Null | 保留 |
| REAL | Real | 保留 |
| ENUMERATED | Enumerated | 保留 |
| BIT STRING | BitString | 保留 |
| OCTET STRING | OctetString | 保留 |
| OBJECT IDENTIFIER | ObjectIdentifier | 保留 |
| 字符串类型 | 带具体字符串种类参数的 CharacterString | 保留字符集差异 |
| SEQUENCE | Sequence | 保留 |
| SET | Set | 保留 |
| CHOICE | Choice | 保留 |
| SEQUENCE OF | SequenceOf | 保留 |
| SET OF | SetOf | 保留 |
| 引用类型 | TypeReference | 保留引用身份 |
| 开放类型 | OpenType | 保留选择器/对象集关系 |
| Tagged Type | TaggedType | 保留 Tag Class、编号和 Tagging 模式 |

不要用 Primitive 作为所有标量类型的公共抽象类型名称。在某些语境中，Primitive 是编码或实现分类，不是 ASN.1 类型身份的替代品。

### 3.2 组件属性与语义节点

| ASN.1 概念 | 规范语义名称 | 原因 |
|---|---|---|
| 必选组件 | RequiredComponent | 组件属性 |
| OPTIONAL | OptionalComponent | 组件属性 |
| DEFAULT | DefaultComponent(value) | 带默认值的组件属性 |
| 约束 | TypeConstraint / ComponentConstraint | 附着于类型/组件的限制 |
| 扩展标记 | Extensibility | 类型演进属性 |
| 扩展新增项 | ExtensionAddition | 组件/分支元数据 |
| BER 标识符 | BERIdentifier | BER 线上对象 |
| BER 长度 | BERLength | BER 线上对象 |
| BER 内容 | BERContents | BER 线上对象 |
| BER 结束内容标记 | BEREndOfContents | BER 线上终止符 |
| Sequence 线上执行 | SequenceLayout | 执行计划，不是抽象 Sequence |
| Choice 线上选择 | ChoiceSelection | Profile 专属选择行为 |
| 位布局 | BitFieldPlacement | 布局行为，不是 ASN.1 类型 |
| 有界子区域 | BoundedRegion | 线上边界行为 |
| 不透明保留负载 | OpaquePayload | 保留行为，不自动等同于 OctetString |
| 外部委托 | DelegatedValue / DelegateCall | Runtime 边界 |
| 消息选择 | MessageDispatch | Profile 入口选择 |

名称应体现最接近的 ASN.1 概念，但不能错误地宣称语义等价。第 8 节记录这种关系。

## 4. 抽象类型和值模型

### 4.1 必须盘点的类型范围

以下是最低 ASN.1 盘点范围，不代表首个版本要支持全部 ASN.1。

| 类型族 | 构造 | 初步处置 |
|---|---|---|
| 基础标量 | BOOLEAN、INTEGER、NULL、REAL、ENUMERATED | 定义模型；明确数值域 |
| 字符串类 | BIT STRING、OCTET STRING | 定义 bit/byte 长度和内容 |
| 标识符 | OBJECT IDENTIFIER、RELATIVE-OID | 定义或明确延期 |
| 字符/时间 | ASN.1 字符串族和时间类型 | 保留种类/字符集；支持子集或拒绝 |
| 构造类型 | SEQUENCE、SET、CHOICE | 核心抽象构造 |
| 集合 | SEQUENCE OF、SET OF | 保留有序/无序区别 |
| 组件 | 命名组件、OPTIONAL、DEFAULT、COMPONENTS OF | 分开建模组件身份和属性 |
| Tagging | universal/application/context/private；explicit/implicit；tagging defaults | 保留完整源语义 |
| 约束 | 值、SIZE、字符集、范围、并/交、可扩展约束 | 类型化约束模型；按 Profile 降低 |
| 引用 | 类型引用、递归引用、参数化类型 | 明确递归/参数化支持范围 |
| 可扩展性 | 扩展标记、root/extension 组件 | 保留已知和未知扩展状态 |
| 开放类型 | 信息对象/对象集关系 | 保留选择器和负载关系 |

每一行最终必须标记为 SUPPORTED、SUPPORTED_WITH_RESTRICTIONS、DEFERRED 或 UNSUPPORTED。不支持的输入必须带 Provenance 由 Load 失败；或者在安全时按明确合同保留为不透明元数据。影响线上语义的信息绝不能静默丢弃。

### 4.5 ASN.1 内建类型完整清单（X.680:2021）

此前按类型族列出的范围并不完整。以下清单依据 ITU-T X.680 (02/2021) 第 17.2 条的 BuiltinType 分支。它是源语言盘点，不是支持承诺。每一项都必须先具备抽象值合同、BER 映射、源元数据路径和测试，才能确定支持状态。

| X.680 内建记法 | 规范语义族 | 必须保留的区别 | 结绳初步处置 |
|---|---|---|---|
| BIT STRING | BitString | bit 长度、末尾未使用 bit、声明的命名 bit | 需要定义模型；需要 BER 映射 |
| BOOLEAN | Boolean | 抽象真值；BER Contents 有效性 | 需要定义模型；需要 BER 映射 |
| CHARACTER STRING | CharacterString(kind, repertoire) | 受限/非受限字符集、字符编码、SIZE 约束 | 子类型尚未评估 |
| CHOICE | Choice | 分支身份、根/扩展分支、选中值 | 需要定义模型 |
| DATE | Date(kind) | 日历表示和子类型身份 | 暂缓，等待值模型 |
| DATE-TIME | DateTime(kind) | 日期/时间组成、时区/精度语义 | 暂缓，等待值模型 |
| DURATION | Duration(kind) | 组成部分/范围语义和词法形式 | 暂缓，等待值模型 |
| EMBEDDED PDV | EmbeddedPdv | 标识信息、数据值描述符、Octet 负载 | 暂缓；需要 X.680/X.690 映射 |
| ENUMERATED | Enumerated | 符号身份和分配整数；可扩展性 | 需要定义模型 |
| EXTERNAL | External | direct-reference、indirect-reference、数据值描述符、编码选择 | 暂缓；需要结构化模型 |
| INSTANCE OF | InstanceOf(object class/set) | 信息对象类和控制对象集 | 暂缓；需要分析 X.681 附录 C |
| INTEGER | Integer | 任意精度有符号整数和子类型约束 | 需要定义模型 |
| OID-IRI / RELATIVE-OID-IRI（IRType / RelativeIRType） | InternationalizedResourceIdentifier / RelativeIRI | Unicode/IRI arc 语义；不能与 OID arc 混同 | 暂缓，等待值模型 |
| NULL | Null | 唯一抽象值 | 需要定义模型 |
| OBJECT CLASS FIELD TYPE | ObjectClassFieldType | 字段控制类型和对象集解析 | 暂缓；需要分析 X.681 第 14.1 条 |
| OBJECT IDENTIFIER | ObjectIdentifier | arc 序列、根 arc 约束 | 需要定义模型 |
| OCTET STRING | OctetString | byte 长度和内容 | 需要定义模型 |
| REAL | Real | ASN.1 实数域、特殊值、十进制/二进制形式 | 暂缓，等待数值模型 |
| RELATIVE-OID | RelativeObjectIdentifier | 相对 arc 序列 | 暂缓，等待值模型 |
| SEQUENCE | Sequence | 组件身份/顺序、扩展区域、组件属性 | 需要定义模型 |
| SEQUENCE OF | SequenceOf | 有序集合及元素类型 | 需要定义模型 |
| SET | Set | 组件身份、抽象组件无序性、BER 组件排序规则 | 需要定义模型 |
| SET OF | SetOf | 无序集合语义；BER 编码顺序与 DER 规范顺序不同 | 需要定义模型 |
| PREFIXED TYPE（带 Tag 的类型记法） | TaggedType | Tag Class/编号、Explicit/Implicit 模式、Tagging 环境/默认值 | 需要定义模型；需要精确转换 |
| TIME | Time(kind) | 允许的词法形式、时区和精度 | 暂缓，等待值模型 |
| TIME-OF-DAY | TimeOfDay | 时间组成、时区/精度语义 | 暂缓，等待值模型 |

在逐条款评审时，必须对照固定版本的 X.680 核对精确拼写和语法产生式。特别注意：X.680 语法使用 PrefixedType 表示带 Tag 的前缀类型；TaggedType 是结绳的规范包装名称，不代表 ASN.1 BuiltinType 产生式本身叫作 TaggedType。

还必须盘点虽非内建类型、但语义重要的语法特性：引用类型和值、受约束类型、COMPONENTS OF、扩展新增项分组、信息对象类/对象集、参数化和递归定义。不能将这些全部压平为普通标量类型。

当前没有任何一行被声明为 SUPPORTED。“需要定义模型”表示必须设计其语义域，不代表 BER 编解码器已经实现或验收。


### 4.2 抽象值必须保留编码相关区别

值模型不能抹掉编码规则可能需要的区别。至少需要表达：

- 组件不存在；
- 组件存在，且值等于 DEFAULT；
- 组件存在，且值不是默认值；
- 因缺少必要外部事实而未知的值；
- 已知扩展新增项；
- 未知扩展新增项，以及支持保留时对应的原始编码负载；
- 选中的 CHOICE 根分支；
- 选中的 CHOICE 扩展分支；
- 有序的 SequenceOf 值；
- 具有集合语义而不是偶然声明顺序的 SetOf 值；
- 开放类型的选择器及其关联负载。

“显式提供默认值”是否必须区别于“省略默认值”，取决于源/值 API 和编码规则合同。必须明确可观察合同，不能假定它们等价。

缺失、默认、未知、畸形和不支持是不同状态。在会丢失必要信息时，单个布尔存在性标记是不够的。

### 4.3 约束是语义输入，不只是 Decode 后校验

约束定义抽象值的允许域。编码规则 Profile 也可以利用约束选择线上表示。

例如，INTEGER (0..255) 在所有编码规则下都限制抽象值范围。PER 可以利用有限范围决定受限整数表示。BER 使用 BER Integer Contents 编码，不使用相同的受限位宽规则。

SIZE (1..16) 限制字符串/集合的值域。PER 可以利用边界选择长度表示。BER 使用 BER Length 编码内容长度。

因此：
- 约束属于规范类型/组件模型；
- 约束求值在可能时属于共享语义基础设施；
- 约束如何影响线上 bit/octet，属于选定 Profile。

约束模型必须覆盖选定范围内的值范围、SIZE、允许字符集、并集、交集、排除和可扩展约束。任意自然语言谓词不是类型化约束。

### 4.4 可扩展性和开放类型

规范模型必须保留扩展标记，并区分根组件和扩展组件/分支。不能因为当前 Schema 不认识新增项的类型，就把它抹掉。

OpenType 至少需要：
- 控制选择器/值；
- 选择器与类型/对象集之间的关系；
- 负载边界；
- 解码/不透明保留/拒绝策略；
- 来源和类型解析规则。

没有选择器和边界的原始字节切片，不是完整的 OpenType 表示。

## 5. 编码规则 Profile 架构

编码规则 Profile 是有版本的语义合同，定义如何对规范抽象值进行编码和解码。

Profile 负责支持的类型/约束、线上表示、Tag/选择器规则、长度/计数表示、位/字节顺序、对齐、扩展处理、Encode 可接受域、Decode 接受域、错误、边界、资源、降低规则和可执行计划要求。

同一个抽象类型在不同 Profile 下可以降低成不同执行计划。可以共享计划基础设施，但不能要求只有一种通用线上计划。

### 5.1 BER 是第一套 Profile

BER 是一等 Profile，不是通用内部线上模型。

支持的 BER 子集至少需要明确：

### 5.1.1 Universal Tag 分配清单

以下 Universal Tag 分配取自 X.680:2021 表 1。它们属于 ASN.1 类型/Tag 基线。BER Identifier 的编码由 X.690 §8.1.2 规定。Tag Number 本身不是完整 Identifier，还必须考虑 Class 和 Primitive/Constructed 形式。

| Universal Tag | ASN.1 类型或分配 | 规范语义族 | 评审说明 |
|---:|---|---|---|
| 0 | 编码规则保留 | BEREndOfContents | EOC 是编码规则终止符，不是普通 ASN.1 值类型 |
| 1 | BOOLEAN | Boolean | BER Primitive Contents |
| 2 | INTEGER | Integer | 任意精度抽象整数 |
| 3 | BIT STRING | BitString | Contents 包含未使用 bit 数 |
| 4 | OCTET STRING | OctetString | BER Primitive/Constructed 形式需要分别评审 |
| 5 | NULL | Null | 空 Contents |
| 6 | OBJECT IDENTIFIER | ObjectIdentifier | Arc 编码和有效性 |
| 7 | ObjectDescriptor | ObjectDescriptor / CharacterString 子类型 | 即使属于旧类型，也不能从 Tag 清单中遗漏 |
| 8 | EXTERNAL 和 INSTANCE OF | External / InstanceOf | 共用 Universal Tag；抽象类型身份由 ASN.1 源定义决定 |
| 9 | REAL | Real | 特殊值、二进制/十进制形式 |
| 10 | ENUMERATED | Enumerated | Contents 类似整数，但抽象类型不同 |
| 11 | EMBEDDED PDV | EmbeddedPdv | 结构化标识信息和数据值 |
| 12 | UTF8String | CharacterString(UTF8String) | 字符集/编码由具体类型决定 |
| 13 | RELATIVE-OID | RelativeObjectIdentifier | 相对 Arc 序列 |
| 14 | TIME | Time | 规范定义的 TIME 子类型共用该 Tag |
| 15 | 为未来版本保留 | Reserved | 本实现不得分配 |
| 16 | SEQUENCE 和 SEQUENCE OF | Sequence / SequenceOf | Constructed 编码 |
| 17 | SET 和 SET OF | Set / SetOf | Constructed 编码；抽象集合语义仍不同 |
| 18 | NumericString | CharacterString(NumericString) | 字符集专属校验 |
| 19 | PrintableString | CharacterString(PrintableString) | 字符集专属校验 |
| 20 | TeletexString (T61String) | CharacterString(TeletexString) | 旧字符集；必须明确支持决策 |
| 21 | VideotexString | CharacterString(VideotexString) | 必须明确支持决策 |
| 22 | IA5String | CharacterString(IA5String) | 字符集专属校验 |
| 23 | UTCTime | Time(UTCTime) | 旧时间类型；适用 X.690 §11.8 |
| 24 | GeneralizedTime | Time(GeneralizedTime) | 适用 X.690 §11.7 |
| 25 | GraphicString | CharacterString(GraphicString) | 字符集专属校验 |
| 26 | VisibleString (ISO646String) | CharacterString(VisibleString) | 字符集专属校验 |
| 27 | GeneralString | CharacterString(GeneralString) | 必须明确支持决策 |
| 28 | UniversalString | CharacterString(UniversalString) | 字符集和码点校验 |
| 29 | CHARACTER STRING | CharacterString | Constructed/Contents 语义需要专项评审 |
| 30 | BMPString | CharacterString(BMPString) | BMP 字符集和码点校验 |
| 31 | DATE | Date | X.690 §8.26 |
| 32 | TIME-OF-DAY | TimeOfDay | X.690 §8.26 |
| 33 | DATE-TIME | DateTime | X.690 §8.26 |
| 34 | DURATION | Duration | X.690 §8.26 |
| 35 | OID-IRI | InternationalizedResourceIdentifier | 不等同于 ObjectIdentifier |
| 36 | RELATIVE-OID-IRI | RelativeIRI | 不等同于 RelativeObjectIdentifier |

该表是完整性盘点，不代表所有行都已支持。它还防止一个常见错误：Universal Tag 8 由 EXTERNAL 和 INSTANCE OF 共用；Tag 16/17 分别由 SEQUENCE/SEQUENCE OF、SET/SET OF 共用。必须读取源类型定义才能恢复抽象类型身份。

### 5.1.2 BER 不使用 ASN.1 约束来选择编码形式

X.690:2021 明确规定：确定 BER 编码时忽略约束记法。它还规定：BER 编码忽略 CHOICE、SEQUENCE 和 SET 的可扩展性标记，并将扩展新增项视为处于扩展根中。

这带来直接的架构要求：

- 约束仍然属于规范抽象类型和值有效性模型。
- BER 不得使用 PER 风格的受限整数位宽、受限长度决定符或扩展位图。
- BER 线上编码使用类型对应的 BER 规则和 Tag/Length/Contents 结构。
- 约束校验是独立语义义务。设计必须决定它属于通用值构造边界、Load 常量检查、Encode 前置条件、Decode 后置条件，还是明确独立的校验操作。不能暗示 X.690 本身执行子类型约束校验。
- 即使 BER 编码不使用 PER 扩展位图，类型模型仍必须保留扩展根和扩展新增项的抽象区别。

BER Profile 合同必须明确区分三个谓词：(a) 值是否属于 ASN.1 约束后的抽象值域；(b) Octets 是否构成有效 BER 表示；(c) Decode 得到的值是否符合结绳源合同。三者不能混为一谈。


| BER 元素 | 必需语义 |
|---|---|
| Identifier octets | Tag Class、Primitive/Constructed 位、Tag Number、低编号/高编号形式 |
| Length octets | 短格式、长格式、不定长格式、长度字节数限制和畸形形式 |
| Contents | 精确内容 octets 和类型相关解释 |
| Primitive 编码 | 类型相关 Primitive Contents 和有效性约束 |
| Constructed 编码 | 嵌套编码，以及 BER 允许的 Constructed String 形式 |
| 不定长 | 仅用于 Constructed 的规则、匹配的结束内容处理、有界终止 |
| End-of-Contents | 精确的 00 00 终止语义；不是普通负载 |
| Tagging | Universal/Application/Context-specific/Private 类别；Explicit/Implicit |
| 嵌套值 | 父/子边界、精确消费、畸形/截断处理 |
| SET / SET OF | BER 顺序与 DER 规范排序保持区别 |
| 未知 Tag | 按 Profile 定义保留/拒绝，并明确边界和类型信息 |

BER 必须以 ITU-T X.690 / ISO/IEC 8825-1 为依据。不能因为 DER、CER 属于同一标准族，就默认纳入 BER。它们需要独立 Profile 和自己的规范化/校验规则。

不要定义一个通用 Tag 或 Length 节点，再让每种 Profile 自行解释。应使用 BERIdentifier、BERLength 等 Profile 限定名称。只有语义合同确实相同的地方才使用中性抽象。

### 5.1.3 BER 线上结构与类型级合同

本节给出第一版对照 X.690:2021 的工程条款映射，明确发送端选择和接收端义务。它尚未冻结最终支持子集。

#### A. Identifier、Length、Contents 和 EOC

普通 BER 编码依次包含 Identifier、Length 和 Contents Octets。只有不定长编码要求时才出现 End-of-Contents（EOC）。Length 只统计 Contents Octets，不包括 Identifier、Length 自身和 EOC。

| 元素 | X.690:2021 | Encode 合同 | Decode 合同 |
|---|---|---|---|
| Identifier | 8.1.2 | 编码 Class、Primitive/Constructed 位和 Tag Number。Tag 0–30 使用低 Tag 形式；更大编号使用 base-128 高 Tag 形式。 | 保留完整 Tag 身份；拒绝截断/畸形高 Tag 形式和非法保留编码。 |
| 确定短 Length | 8.1.3.3–8.1.3.4 | 一个 Octet 表示 0–127 的内容长度。 | 在父边界内准确消费对应数量的 Contents Octets。 |
| 确定长 Length | 8.1.3.3、8.1.3.5 | 首 Octet 表示后续长度 Octet 数；后续 Octets 按无符号大端整数表示长度。禁止全 1 的长度长度标记。 | 拒绝截断、禁止的长度长度、算术溢出，以及超出父区域/输入边界的内容范围。 |
| 不定长 Length | 8.1.3.6 | 编码为 0x80；仅允许用于 Constructed 编码。 | 解析完整嵌套编码，直到当前 Constructed 层级对应的 EOC。 |
| EOC | 8.1.5 | 00 00 终止不定长 Constructed 值。 | 仅作为当前打开的不定长值的终止符合法。它不是通用子值，不能终止确定长度的父值。 |
| Contents | 8.1.4 及类型条款 | 按 ASN.1 类型和有效 Tagging 编码。 | 校验类型专属 Contents，并准确消费声明的范围。 |

BER 允许多种合法编码形式。X.690 §7.3 要求符合 BER 的接收端支持 BER 允许的所有替代形式。BER Decoder 不能仅因为发送端选择了另一种合法表示就拒绝输入。资源限制可以拒绝超过配置预算的输入，但必须报告资源限制，而不是 BER 格式错误。

首个 Profile 必须明确最大 Tag Number、Length-of-Length、内容长度、嵌套深度、总分配量和工作量。这些是实现预算，不是对 X.690 的修改。语法有效但超过配置预算的值属于资源受限，不属于格式错误。

#### B. 类型专属 Primitive/Constructed 规则

P/C 位属于 Identifier。类型条款决定哪些形式合法。

| ASN.1 类型 | X.690 条款 | BER 规则 |
|---|---:|---|
| BOOLEAN | 8.2 | Primitive；Contents 恰好一个 Octet。FALSE 为零；TRUE 可以是任意非零 Octet。 |
| INTEGER | 8.3 | Primitive；一个或多个 Octets；有符号二进制补码；禁止冗余符号扩展 Octet。 |
| ENUMERATED | 8.4 | 按关联 INTEGER 值编码；抽象类型仍然独立。 |
| REAL | 8.5 | Primitive；正零和负零有规定处理；非零值使用规定的二进制或十进制形式。 |
| BIT STRING | 8.6 | Primitive 或 Constructed。Primitive Contents 首 Octet 表示未使用 bit 数（0–7），后续为数据 bit。Constructed 形式递归包含有序 BIT STRING 分段。 |
| OCTET STRING | 8.7 | Primitive 或 Constructed。Primitive Contents 是值的 Octets。Constructed 形式递归包含有序 OCTET STRING 分段。 |
| NULL | 8.8 | Primitive；Contents 长度为零。 |
| SEQUENCE | 8.9 | Constructed；组件按声明顺序出现。OPTIONAL/DEFAULT 组件可以缺省。 |
| SEQUENCE OF | 8.10 | Constructed；元素编码按集合顺序出现。 |
| SET | 8.11 | Constructed；BER 下组件顺序由发送端选择。OPTIONAL/DEFAULT 组件可以缺省。 |
| SET OF | 8.12 | Constructed；Encode/Decode 不保证保留元素顺序。 |
| CHOICE | 8.13 | 按选中分支编码；Identifier Tag 是所选类型的 Tag。 |
| Tagged / prefixed type | 8.14 | 有效 Tag 以及 Explicit/Implicit 行为遵循 ASN.1 Tagged Type 定义。不能盲目给每个值再套一层 TLV。 |
| OpenType | 8.15 | 编码所选控制 ASN.1 类型的完整编码；解释负载前必须解析选择器/对象集关系。 |
| InstanceOf | 8.16 | 使用规定的 UNIVERSAL 8 IMPLICIT SEQUENCE 结构，包含 type-id 和 EXPLICIT 标记的 value。 |
| EmbeddedPdv | 8.17 | 按 X.680 EMBEDDED PDV 结构编码；data-value Octets 使用指定传输语法。 |
| External | 8.18 | 使用规定的 UNIVERSAL 8 IMPLICIT SEQUENCE，包含可选引用/描述符及 encoding CHOICE。 |
| ObjectIdentifier | 8.19 | Primitive；有序 base-128 子标识符编码，前两个 Arc 合并，子标识符使用最短 Octet 表示。 |
| RelativeObjectIdentifier | 8.20 | Primitive；有序 base-128 相对子标识符编码。 |
| InternationalizedResourceIdentifier / RelativeIRI | 8.21 / 8.22 | 专属 OID-IRI 和 Relative OID-IRI Contents 规则；不能视为 OBJECT IDENTIFIER 别名。 |
| Restricted CharacterString 类型 | 8.23 | 专属字符集和 Contents 规则；不能作为任意字节不校验处理。 |
| Unrestricted CharacterString | 8.24 | 与受限字符字符串不同的独立 Contents 规则。 |
| Useful Types（GeneralizedTime、UTCTime、ObjectDescriptor） | 8.25 | 按对应 X.680 定义编码；不能把第 11 条 DER 专属限制引入 BER。 |
| TIME 和 Useful Time Types | 8.26 | TIME、DATE、TIME-OF-DAY、DATE-TIME 和 DURATION 有各自 Contents 规则。 |
| DER 时间限制 | 11.7 / 11.8 | 这两条是 DER 对 GeneralizedTime/UTCTime 的限制，不是 BER 类型编码条款。 |

这只是条款映射，不代表每一行已有完整结绳合同。完整标准矩阵还必须覆盖 ObjectDescriptor、EXTERNAL、EMBEDDED PDV、CHARACTER STRING、全部字符集、OID-IRI 形式以及源定义的 Tagged/Open Type。每一行都需要精确子条款、合法/非法示例、发送端替代形式、Decode 接受规则和资源行为。

#### C. Constructed String 语义

Constructed BIT STRING 和 OCTET STRING 是同一个抽象字符串的分段表示，不是通用嵌套值容器。

- 分段顺序有意义；分段边界没有抽象语义。
- 每段使用相同的 Universal String Type 编码。
- 对 BIT STRING，除最后一段外，每段 bit 长度必须是 8 的倍数。
- Decode 将各段负载拼接为一个抽象值。
- Decode 校验分段类型/顺序、未使用 bit 数、Padding 和聚合边界。
- 类型条款允许 Primitive/Constructed 两种形式时，BER Decode 必须都接受。

抽象值不能把 BER 分段边界暴露成应用层集合元素。分段属于 BER 线上表示和 Decode Trace。

#### D. Constructed 类型与 Tagging

- SEQUENCE 保留声明顺序。Decode 根据源类型和 Tag 解析规则，将子编码映射到组件身份，并处理缺失的 OPTIONAL/DEFAULT 组件。
- SET 的抽象组件无序。BER 允许发送端选择组件顺序。Decode 根据 Tag 识别组件，并按 ASN.1 类型合同处理歧义或重复赋值。
- SEQUENCE OF 保留元素顺序。SET OF 不保证顺序保留。
- CHOICE 本身不增加包装；直接编码所选分支。
- IMPLICIT Tagging 替换有效 Tag，同时按规定保留底层类型的 Contents 和 Primitive/Constructed 行为。EXPLICIT Tagging 增加 Constructed 包装层，内部包含完整编码。
- Tag 推导、嵌套 Tagging 和 AUTOMATIC TAGS 必须依据 X.680/X.690 精确规定，不能仅凭 Tag Number 猜测。

BER Profile 必须独立建模组件身份与线上观察顺序。ASN.1 SET 不能继承 NAS SequenceLayout 的语义。

#### E. BER、DER 和 CER 是独立 Profile

不能把 DER 专属规则误用于 BER。例如，X.690 §11.6 为 DER 规定 SET OF 组件编码排序；§§11.7–11.8 为 GeneralizedTime 和 UTCTime 规定规范化时间字符串限制。这些不是 BER 的接受限制。BER Useful Types 编码见 §8.25；较新的 TIME 类型族编码见 §8.26。必须在各 Profile 独立的 Encode/Decode 合同中体现这一差异。

BER 允许发送端选择多种合法形式，包括 Constructed 值的确定/不定长形式，以及类型允许的字符串 Primitive/Constructed 形式。DER 和 CER 增加规范化限制。它们是独立 Profile，不是更严格的 Decoder 开关。

本设计中，BER 是第一套且当前唯一设计的 Profile。DER/CER 不在范围内。BER Encode 可以选择一种有文档说明的合法表示。BER Decode 必须在支持的类型子集和资源限制内接受所有合法替代形式。未来 DER/CER 必须有独立合同和一致性测试。

### 5.1.4 第一批 BER 工作向量与拒绝用例

这些向量将条款映射转化为可执行案例，并展示 BER 接受域与 Encoder 单一首选表示之间的区别。它们是设计测试夹具，尚未成为已提交的测试套件。

| 案例 | 字节（Hex） | 预期抽象结果/判定 | 依据 |
|---|---|---|---|
| BOOLEAN FALSE | 01 01 00 | Decode 为 FALSE | X.690 8.2 |
| BOOLEAN TRUE，Encoder 首选示例 | 01 01 FF | Decode 为 TRUE | X.690 8.2 |
| BOOLEAN TRUE，另一种合法 Contents | 01 01 01 | Decode 为 TRUE；BER Decoder 不能要求必须为 FF | X.690 7.3、8.2.2 |
| INTEGER 0 | 02 01 00 | Decode 为整数 0 | X.690 8.3 |
| INTEGER 127 | 02 01 7F | Decode 为 127 | X.690 8.3 |
| INTEGER 128 | 02 02 00 80 | Decode 为 128；必须有前导 00 以保持正数 | X.690 8.3 |
| INTEGER -128 | 02 01 80 | Decode 为 -128 | X.690 8.3 |
| NULL | 05 00 | Decode 为 NULL | X.690 8.8 |
| SEQUENCE { INTEGER 1, INTEGER 2 } | 30 06 02 01 01 02 01 02 | Decode 为有序组件 1、2 | X.690 8.9 |
| 同一 SEQUENCE，不定长 | 30 80 02 01 01 02 01 02 00 00 | Decode 为相同值；EOC 关闭当前 Constructed 值 | X.690 8.1.3.6、8.1.5、8.9 |
| Constructed OCTET STRING，分段为 AB 和空段 | 24 06 04 02 41 42 04 00 | Decode 为一个 OCTET STRING 值 AB；分段边界不属于抽象数据 | X.690 8.7 |
| 五个数据 bit 为 10100 的 BIT STRING | 03 02 03 A0 | Decode 为五 bit 值；未使用 bit 数为 3 | X.690 8.6 |
| 包含 BOOLEAN TRUE 和 INTEGER 2 的 SET，发送端选择顺序 | 31 06 02 01 02 01 01 01 | Decode 为 SET 值，不依赖组件传输顺序 | X.690 8.11 |
| CHOICE 选择 INTEGER 5 | 02 01 05 | Decode 为选中的 INTEGER 分支；没有 CHOICE 包装层 | X.690 8.13 |
| INTEGER 5 外层带 EXPLICIT context tag [0] | A0 03 02 01 05 | Decode context-specific Constructed 包装层，再 Decode 内层 INTEGER | X.690 8.14；X.680 Tagging 合同 |
| 用 IMPLICIT context tag [0] 替换 INTEGER Tag | 80 01 05 | 根据源类型，将 context-specific primitive Tag 解码为 INTEGER | X.690 8.14；X.680 Tagging 合同 |

以下是 BER Decoder 必须拒绝的夹具，具体仍需结合输入上下文判断：

| 畸形输入 | 预期判定 | 原因 |
|---|---|---|
| 01 00 | 拒绝 | BOOLEAN Contents 必须恰好一个 Octet |
| 01 02 00 00 | 拒绝 | BOOLEAN Contents 长度不是 1 |
| 02 02 00 7F | 拒绝 | INTEGER 存在冗余正数符号 Octet |
| 02 02 FF 80 | 拒绝 | INTEGER 存在冗余负数符号 Octet |
| 04 80 41 00 00 | 拒绝 | Primitive OCTET STRING 不能使用不定长 |
| 04 82 01 | 拒绝 | 长格式 Length 被截断 |
| 顶层数据值为 00 00 | 拒绝 | EOC 不是普通值编码 |
| 确定长度父值中的子值越过父值声明末尾 | 拒绝 | 子值范围超出父边界 |
| 不定长父值直到输入结束仍无匹配 EOC | 拒绝 | Constructed 值未终止 |

SET 向量刻意展示 BER 不强制 DER 的 Tag 排序。BOOLEAN TRUE 替代向量展示接收端必须接受允许的非零 TRUE Octet，而不能只接受 Encoder 首选的 FF。不定长 SEQUENCE 展示 EOC 必须限定在当前活动的不定长 Constructed 值中。

每个向量最终都必须记录：源 ASN.1 定义、预期类型化值、准确消费字节数、最终 Cursor、拒绝时的错误类别，以及使用的 Profile/资源预算。Decode 成功后再 Encode 字节相等，不能作为唯一判据；还必须独立检查解码出的字段身份和抽象值。


### 5.2 PER 是未来独立 Profile

PER 由 ITU-T X.691 / ISO/IEC 8825-2 规定。它不是 BER 变体，也不使用 BER Identifier/Length/Contents 封装。

架构必须保留未来 PER 所需的信息，包括：

- Aligned PER 和 Unaligned PER 作为不同变体；
- 面向 bit 的输入/输出及明确位序约定；
- 受限、半受限和非受限整数处理；
- 受限和非受限长度；
- Length Determinant 和分段；
- OPTIONAL/DEFAULT 存在性位图；
- CHOICE 根分支和扩展分支；
- SEQUENCE 扩展标记、扩展存在性位图和扩展新增项；
- SIZE 和允许字符集约束；
- 对齐规则和 normally-small 形式；
- 开放类型和未知扩展负载保留。

这些属于 PER Profile 语义。不能将它们放进 BER 原语，也不能为了宣称支持未来 PER，就无条件增加为通用构造器。

本阶段不实现 PER。必须证明规范模型和源元数据能保留未来 PER 所需的全部信息。

## 6. 共享 Runtime 的边界

共享生命周期和基础设施，不共享不兼容的线上语义。

| 共享基础设施 | Profile 专属语义 |
|---|---|
| Load 编排和 Provenance | BER/PER/NAS/PFCP 源降低 |
| 不可变计划所有权/缓存 | Profile 专属可执行计划节点 |
| 单次调用生命周期 | BER octet 操作与 PER bit 操作 |
| 资源预算框架 | Profile 专属成本单位/记账 |
| 错误封装和诊断 | Profile 专属畸形线上数据错误 |
| 抽象值桥接 | Profile 专属值表示规则 |
| Dispatch 框架 | BER Tag、PER 分支、NAS 消息/IE 选择 |

Cursor 设计必须支持规范 bit 位置，并提供经过检查的 octet 对齐操作。仅支持字节的 Cursor 不足以支持 PER。单有通用 Bit Cursor 也不够：位序、对齐、分段、扩展处理和受限整数语义仍必须是明确的 Profile 规则。

规范类型图、抽象值、源合同/Provenance、Profile 专属计划和单次调用状态必须分开。

## 7. 源表示与 Protobuf 边界

Protobuf DescriptorSet 是结构化值的源表示。它不是完整 ASN.1 类型系统，也不定义 BER/PER 线上行为。

| Protobuf 表示 | 规范语义候选 | 限制 |
|---|---|---|
| bool | Boolean | 通常有直接值域对应 |
| 有符号/无符号整数标量 | Integer | ASN.1 精确范围和编码约束需要元数据 |
| enum | Enumerated | 数值分配、可扩展性、未知值策略 |
| bytes | OctetString | 不表示 BIT STRING |
| message | 类似 Sequence 的结构化值 | 不代表 ASN.1 SET、Tagging 或 BER Constructed 编码 |
| oneof | 类似 Choice 的选择 | 保留选择器和存在性语义 |
| repeated field | SequenceOf 候选 | 没有显式集合语义时不表示 SetOf |
| optional/presence | 组件存在性候选 | 区分 proto2/proto3 presence/default |
| custom options | 类型化元数据 | 需要版本、校验、Provenance |

Protobuf 不能直接表达全部 ASN.1 信息：SET/SEQUENCE 意图区别、Tagging 默认值、Explicit/Implicit Tagging、子类型约束、扩展标记/新增项、对象集/OpenType 关系、许多字符串/时间类型差异，以及 ASN.1 参数化。

需要这些语义时，SourceContract 必须携带带 Provenance 的类型化、有版本元数据。每个元数据项都要定义来源、规范含义、规范模型目标、Profile 用途、校验规则，以及缺失/未知/冲突处理。

不能从表面相似的 Protobuf 构造推断 ASN.1 语义。只有语义一致时才能标记 DIRECT。否则使用 PARAMETERIZED、EXPANSION、EXTENSION_REQUIRED、DEFERRED 或 UNSUPPORTED。

## 8. ASN.1、BER、CoreSyntax 和历史 C1–C11 对照

此表是协调提案，不是构造器批准清单。

| ASN.1 概念 | BER 概念 | 规范抽象/编码名称 | 历史 C 节点 | 关系 |
|---|---|---|---|---|
| INTEGER / BOOLEAN / ENUMERATED | Primitive TLV | Integer / Boolean / Enumerated；BERPrimitiveContents | C1 Primitive | 相关；C1 是通用线上操作，不是类型 |
| SEQUENCE | Constructed 编码 | Sequence；SequenceLayout | C2 Sequence | 抽象类型和执行顺序相关但不同 |
| 有界子内容 | Length-delimited contents | BoundedRegion；BERLength | C3 BoundedRegion | 没有 ASN.1 类型对应物 |
| CHOICE | 所选分支 | Choice；ChoiceSelection | C4 Choice | 抽象分支结构共享；线上选择由 Profile 决定 |
| OPTIONAL / DEFAULT | 存在性/省略编码 | OptionalComponent；DefaultComponent | C5 Presence | 相关；Presence 本身不表达 DEFAULT |
| SEQUENCE OF / SET OF | 重复元素编码 | SequenceOf / SetOf；Repetition | C6 Repeat | 相关；通用重复更宽泛 |
| 组件布局 | BER Tag/Contents 位置 | TaggedType；BERIdentifier | C7 Placement | 不等价；布局操作 |
| 嵌套构造类型 | 嵌套 TLV | 嵌套 Sequence / Set / 类型引用 | C8 Nested | 类型组合，不是独立抽象类型 |
| OCTET STRING | BER octet contents | OctetString；刻意不解释时使用 OpaquePayload | C9 OpaqueBytes | 相关但不等价 |
| Open Type / 外部类型 | Profile 相关的封装/不透明 Contents | OpenType；DelegatedValue | C10 Delegate | 仅在有类型化选择器/边界合同下相关 |
| 消息/Profile 入口 | 适用时基于 Tag 选择 | MessageDispatch | C11 Dispatch | Runtime 路由，不是 ASN.1 类型 |

历史 C1–C11 编号可以保留在审计记录中，但不再作为规范类型词汇，也不是 11 个并列 ASN.1 构造器。

### 8.1 历史 CoreSyntax 候选协调

| 历史候选 | 规范处理 |
|---|---|
| Sequence | 抽象 Sequence；线上执行使用 SequenceLayout |
| BoundedContainer | BoundedRegion 编码语义 |
| VariantChoice | 抽象 Choice 加 ChoiceSelection |
| Optional / Presence | OptionalComponent / DefaultComponent；存在性编码由 Profile 决定 |
| Repetition | 有集合语义时使用 SequenceOf / SetOf；否则使用 Repetition |
| BitfieldPlacement | BitFieldPlacement 编码语义 |
| SharedBitmaskRegion | 共享位所有权/布局约束；不是 ASN.1 类型 |
| AbsolutePlacement | 坐标/布局语义；不是 ASN.1 类型 |
| OpaquePreserve | OpaquePayload 保留策略 |
| DelegatedValueDomain | 存在选择器/类型关系时使用 OpenType；否则使用 DelegatedValue |

不预设一对一映射。一个旧节点可能拆成多个概念。多个节点也可能组合。某些概念没有 ASN.1 对应物。

## 9. 协议方言独立于 BER

NAS 和 PFCP 必须将各自规范的线上语义映射到规范值模型和 Profile 执行抽象。它们不是 BER 实例。

### 9.1 NAS 映射议程

以下是映射目标，不代表与 BER 等价。

| NAS 格式 | 规范映射候选 | 必需证据 |
|---|---|---|
| T | IE 存在性/选择器及协议专属 Tag 语义 | IEI 位宽、存在性、消费行为 |
| V | 定宽值区域 | 位宽、位序、字段所有权 |
| TV | 协议 IEI 加定宽值区域 | 选择器匹配和共享 Octet 行为 |
| LV | 协议长度前缀加有界值区域 | 位宽、单位、起点、包含规则、子边界 |
| TLV | 协议 IEI 加长度前缀和有界区域 | IEI 匹配及独立长度语义 |
| LV-E | 扩展协议长度前缀加有界区域 | 前缀位宽、字节序、最大值 |
| TLV-E | 扩展协议 IEI 加长度前缀和有界区域 | IEI 位宽、长度位宽、精确边界 |
| 共享/保留 Octet | BitFieldPlacement 和显式位所有权 | 不相交/条件所有权及相邻位保留 |
| 条件字段 | OptionalComponent 加类型化条件/事实可用性 | 方向、依赖时序、absent/unknown 区别 |
| Count/重复 | 值语义匹配时使用 SequenceOf，并使用 Profile Repetition | Count 来源、顺序、终止、进展 |
| 委托/不透明负载 | OpenType 或 OpaquePayload/DelegatedValue | 边界、选择器、保留、信任合同 |

精确 NAS 映射仍由 [NAS framing and conversion](../../validation/nas/nas-framing.md) 和 [Existing NAS Schema Mapping](../../validation/nas/nas-schema-mapping.md) 负责。协议条款和实际源元数据决定映射。名称相似不能证明等价。

### 9.2 PFCP 映射议程

PFCP 是独立的复用检验。其映射至少需要检查：
- IE 类型标识符和长度字段；
- 长度是否包含头字段；
- Grouped IE 封装和嵌套边界；
- 重复/分组子项顺序；
- 条件字段和可选字段；
- 企业/厂商专属标识符；
- 未知 IE 保留和顺序；
- 消息头部和正文边界。

不能假设 NAS 和 PFCP 的长度/Count 规则具有相同起点、包含规则、单位或边界。精确 PFCP 映射在完成规范分析前保持开放。

## 10. 映射矩阵合同

每条源到规范模型的映射必须包含：

1. 源标准/Descriptor 项及版本；
2. 源表示和 Provenance；
3. ASN.1 抽象类型或协议方言构造（如适用）；
4. 规范类型/值/组件语义；
5. BER 降低，或明确标记 NOT_APPLICABLE；
6. 未来 PER 信息依赖，不是 PER 实现；
7. CoreSyntax/IR 和 ProfilePlan 映射；
8. Runtime 职责；
9. 独立 Encode 义务；
10. 独立 Decode 义务和消费边界；
11. 信息保留结果；
12. 状态：DIRECT、PARAMETERIZED、EXPANSION、EXTENSION_REQUIRED、DEFERRED 或 UNSUPPORTED；
13. 缺失/未知/冲突处理；
14. 源条款和证据引用。

每个受支持源构造都必须保留规范模型和选定 Profile 所需的全部信息。否则 Load 必须拒绝，或者按明确合同保留为不透明元数据。

仅靠往返测试不能证明映射正确。预期值、字段身份、存在性、约束、扩展行为和线上边界都需要独立证据。

## 11. 未来 PER 就绪门槛

只有当独立评审者能够将包含以下内容的代表性 ASN.1 定义，从源表示完整追踪到规范模型时，架构才能宣称 PER-READY：

- 受限 INTEGER 和非受限整数；
- SIZE 约束字符串和集合；
- OPTIONAL 和 DEFAULT 组件；
- 可扩展 SEQUENCE 和 CHOICE；
- 扩展新增项和未知新增项；
- 带控制选择器的开放类型；
- 有序和无序集合语义。

评审者必须证明所有必要的类型、值、约束、存在性、扩展和选择器信息都能经过 Load 保留。还必须证明未来 PER Profile 可以独立负责位级对齐、长度决定、分段、存在性位图和扩展编码，而无需重新设计规范类型/值模型或公共 Runtime 生命周期。

以下事项不能单独证明 PER 就绪：
- 存在 BitCursor 类型；
- 增加 PER 枚举变体；
- 保留任意无类型字节；
- BER 往返测试通过；
- API 出现 ASN.1 名称但没有保留对应语义。

PER 实现和证明不属于当前设计任务。

## 12. 未决决策和后续工作

以下事项仍未决定，不能猜测：

1. 结绳首个版本精确支持的 ASN.1 子集。
2. 规范抽象值表示，以及默认值/存在性的可观察区别。
3. 约束表达式语法和支持形式。
4. 可扩展性和未知扩展保留合同。
5. OpenType/对象集子集及选择器解析。
6. BER 支持子集，包括 Constructed String、不定长、未知 Tag 和畸形编码。
7. V1 是否支持递归/参数化 ASN.1 类型，或明确拒绝。
8. 保留非 Protobuf ASN.1 语义所需的精确 Protobuf 元数据合同。
9. 当前 C1–C11 和历史 CoreSyntax 候选的完整映射。
10. 完整 NAS 映射和独立 PFCP 映射。
11. Profile 专属计划结构和共享 Runtime 边界。

### 后续工作顺序

1. 评审类型/值/Profile 边界，并确认规范术语。
2. 完成 ASN.1 类型、约束、存在性和扩展清单。
3. 对照 X.690 完成 BER 语义合同。
4. 按规范词汇审计 C1–C11 和历史 CoreSyntax。
5. 根据各自规范完成 NAS 和 PFCP 方言映射。
6. 更新 Schema Contract、Semantic Contracts、Architecture 和 Rust Runtime，消除冲突假设。
7. 开展独立跨文档评审。
8. Owner 接受后才能进入实现。

**当前决策：PROPOSED。类型模型、编码规则 Profile、构造器清单和实现均未冻结。**

## 13. 固定的规范基线与参考标准

本提案采用 2021 版 ASN.1 标准族作为设计基线。第一轮逐条款审计使用以下版本：

| 标准 | 固定版本 | 在本设计中的作用 |
|---|---|---|
| ITU-T X.680 / ISO/IEC 8824-1 | 02/2021 | 基本记法、内建类型、值、Tagging 记法、可扩展语法 |
| ITU-T X.681 / ISO/IEC 8824-2 | 02/2021 | 信息对象类、对象、对象集和开放类型控制关系 |
| ITU-T X.682 / ISO/IEC 8824-3 | 02/2021 | 约束记法和语义 |
| ITU-T X.683 / ISO/IEC 8824-4 | 02/2021 | ASN.1 参数化 |
| ITU-T X.690 / ISO/IEC 8825-1 | 02/2021，加 Erratum 1 (09/2021) | 第一套 BER Profile；CER/DER 是独立 Profile，不能默认纳入 |
| ITU-T X.691 / ISO/IEC 8825-2 | 02/2021 | 仅用于未来 PER 就绪性分析；本阶段不实现 |

§4.5 以 2021 版 X.680 第 17.2 条 BuiltinType 清单为依据。X.690 Profile 必须对照 2021 版及其已发布的 Erratum 1 编写。不能混用已废止版本的条款，除非记录明确的兼容原因。

以下属于相邻编码规则族，不在本阶段范围内：X.692 Encoding Control Notation、X.693 XML Encoding Rules 和 X.696 Octet Encoding Rules。它们进一步说明：编码规则是抽象值上的 Profile 选择，不是抽象类型体系本身。

官方参考：
- ITU-T X.680 (02/2021)：https://www.itu.int/rec/T-REC-X.680-202102-I/en
- ITU-T X.681 (02/2021)：https://www.itu.int/rec/T-REC-X.681-202102-I/en
- ITU-T X.690 (02/2021)：https://www.itu.int/rec/T-REC-X.690-202102-I/en
- ITU-T X.690 (2021) Erratum 1 (09/2021)：https://www.itu.int/itu-t/recommendations/rec.aspx?lang=en&rec=14779

固定标准版本只是设计基线，不代表已经逐条证明符合标准。接受设计前，仍必须建立标准追踪矩阵，包含精确条款、适用限制、Encode 行为、Decode 接受域、拒绝行为和测试向量。
