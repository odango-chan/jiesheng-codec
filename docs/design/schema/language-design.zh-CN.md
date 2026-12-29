# Schema 语言设计

定义语言命名、ASN.1 映射、Protobuf 表达及作者扩展。类型执行合同见[类型体系](type-system.zh-CN.md)；Language 到 Rust 实现设计及形式化义务的映射见[对应关系设计](language-implementation-proof.zh-CN.md)。迁移阶段保留原章节编号。

## 1. Option 命名与作用域

候选规范：协议 Option 及编码格式采用大写（BITS、M、C、O、TLV、LV_E）；业务字段使用 snake_case。定义位于 nas package，消息位于 nas 或其子 package 时，在显式 import 后优先使用非限定名称，例如 `(BITS)`、`(M).TLV`。其他 package 使用限定名称。不引入自定义语法糖。

使用 protoc 3.21.12 验证了大写 BITS 和 M.TLV。在 nas 及 nas.fivegmm 中，限定名称与简写生成的 Descriptor 字节一致；无关 package 中的简写被拒绝。[CI 记录](https://github.com/odango-chan/jiesheng-codec/actions/runs/52433002744).

该结果仅覆盖最小 POC，不代表完整 Option 集合或编辑器语义高亮已验证。

<a id="support-authoring"></a>

### 1.1 NAS-R06 · 声明支持范围 · 提案

在版本化源绑定中统一声明。默认 `Full` 覆盖所有声明的入口、操作及其规定结果。另立 `Restricted` 修订版，写明父版本、保留入口和排除分支。每项指定根、引用点、传输方向、操作、选择谓词、判定位置、原因和源规则。复用已有类型化事实和 CaseId。无需第二份字段目录、新的 Protobuf 关键词、调用方开关或隐式回退。

例如，某入口在 Decode 保留缺失及标志清零分支，排除标志置位分支。Encode 需要独立绑定。缺失类型化实现不能授权原样交付。见[支持域语义](semantic-contracts.zh-CN.md#support-domain)和[加载](compilation-design.zh-CN.md#ld-u)。

## 2. 基础语义与 ASN.1 映射

抽象类型优先采用 ITU-T X.680 的术语。Protobuf 提供对象结构和语言绑定；类型 Option 补充原生结构不能表达的语义；编码参数由协议 Profile 解释。名称一致不代表采用 BER 或 PER。

| ASN.1 类型 | Protobuf 表达 | 候选类型 Option | 编码参数示例 |
|---|---|---|---|
| BOOLEAN | bool | BOOLEAN | BITS |
| INTEGER | uint32 / int32 / uint64 | INTEGER | BITS, range |
| ENUMERATED | enum | ENUMERATED | BITS, numeric mapping |
| BIT STRING | bytes | BIT_STRING | SIZE, bit order |
| OCTET STRING | bytes | OCTET_STRING | SIZE |
| NULL | empty message | NULL | profile-defined |
| SEQUENCE | message | SEQUENCE | DECLARATION_ORDER |
| SEQUENCE OF | repeated | SEQUENCE_OF | COUNT, BOUNDARY |
| CHOICE | oneof | CHOICE | SELECTOR, CASE |
| SET | message | SET | pending |
| SET OF | repeated | SET_OF | pending |

NULL、SET、SET_OF 暂列入术语目录，不承诺本阶段支持。NAS 带 IEI 的可选字段不直接等同于 ASN.1 SET。SIZE 表示抽象值的大小约束，不等同于线上 LENGTH 前缀。OPTIONAL、DEFAULT 和 M/C/O 分别描述抽象存在性、默认值和协议使用位置，不得互相推导。CONDITION、DELEGATE、BOUNDARY 及 T/L/V 属于编码或协议扩展，不是 ASN.1 基础类型。

现有 [编译验证工件](../generic-codec/fixtures/nas_options.proto) 保留为上一轮语法证据；本节新命名尚未完成编译验证。以下章节中的旧 Option 示例是过渡示例，待统一替换，不构成并行正式语法。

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
| Sequence | 字段顺序、结束条件 | 重叠、遗漏、尾部剩余 |
| Choice / Selector | 有序的类型化键分量、分支谓词、分帧规则、值分支或接收动作、位段所有者 | 分量缺失、键歧义、分帧冲突、越界 |
| SequenceOf / Count | 元素类型、来源、分支合法区间、终止方式及余量归属 | 禁止的零计数、数量不符、终点歧义、无进展 |
| Length / Boundary | 单位、宽度、包含范围、父边界 | 溢出、截断、剩余 |
| Presence / Condition | M/C/O、识别依据、谓词作用域及用途 | 缺失、未知、前向依赖 |
| Constraint | 操作数、方向、所属作用域、投影、有界路径、谓词及检查时点 | 实例错误、操作数不可用、违规或遍历无界 |
| Delegate | 区域、Profile、局部参数、消费合同 | 无界、不支持、消费不符 |

默认值仅在版本化合同明确规定时生效。Protobuf 默认值不自动成为 NAS 线缆默认值。条件、长度和选择值的依赖必须在使用前可用。具体组合规则见第 3～8 节，Load 检查见第 9～16 节。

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

### 2.5 约束与编码参数

| ASN.1 概念 | 候选表达 | 边界 |
|---|---|---|
| 单值、值范围 | VALUE、RANGE | 不决定线上位宽 |
| SIZE | SIZE | BIT STRING 按位，OCTET STRING 按八位组，集合按元素计数 |
| OPTIONAL、DEFAULT | 原生 presence 与显式默认值合同 | 不等同于 M/C/O；默认值不自动决定线上省略 |
| WITH COMPONENT、WITH COMPONENTS | 全部元素，或指定的字段和分支 | 与线上存在条件的区别见 §2.6.1 |
| FROM、PATTERN | 字符集与模式约束 | 延后，按协议需求启用 |
| 扩展标记、一般集合运算、表约束 | §2.6.1 模式以外的能力暂缓 | 不承诺完整支持 X.680/X.682 |

BITS、LENGTH、COUNT、SELECTOR、BOUNDARY 属于编码参数。SIZE 不生成长度前缀，COUNT 不自动等同于集合大小约束。约束违反与无法确定边界是不同错误。不得通过增加同义 Option 解决同一语义。具体 Option 类型和字段名须在编译验证前统一评审。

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

公共约束仅支持当前候选的固定值与闭区间。零值有效；范围端点必须显式存在，MIN 不大于 MAX。完整 ASN.1 集合运算暂不支持。LENGTH 的编码单位仍须明确。BIT STRING 的逻辑位数不能仅从 bytes 容器长度推断。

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
  bytes value = 1 [(OCTET_STRING).SIZE.FIXED = 16];
}
message VariableValue {
  bytes value = 1 [(OCTET_STRING).SIZE.RANGE = { MIN: 4 MAX: 16 }];
}
```

RAND 是实际 NAS 实例；VariableValue 为合成实例。固定大小不再提供第二种简写。旧 BITS/OCTETS fixture 暂保留，待统一迁移及 CI 验证。

<a id="declarative-constraints"></a>

### 2.6.1 统一声明式约束 · NAS-R05 · 提案

在类型或类型的特定使用位置声明允许的值。可在请求消息的使用位置收紧复用类型的约束。作者只在类型化 Protobuf 选项中声明一次。[ASN.1 示例](encoding-rules.zh-CN.md#match-authoring)供评审时核对含义。无需第二份输入文件或表达式解析器。

| ASN.1 参照 | 本提案中的含义 | 候选选项映射 |
| --- | --- | --- |
| `SIZE (0..15)` | 限定所绑定值的大小 | `SIZE.RANGE = { MIN: 0 MAX: 15 }` |
| `WITH COMPONENT` | 本列表每个元素都满足内部约束 | `WITH_COMPONENT` |
| `WITH COMPONENTS` 和 `PRESENT` | 约束指定字段，或要求选中指定分支并检查其值 | `WITH_COMPONENTS`、`PRESENT` |
| `ALL EXCEPT`、`UNION` | 排除子类型，或允许同一层次两个值集的并集 | `ALL_EXCEPT`、`UNION` |
| `CONSTRAINED BY` | 对有类型的出现项投影施加声明的约束 | `CONSTRAINED_BY` 携带投影并复用 `SIZE` 节点 |

[ITU-T X.680 (02/2021) §§50–51](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 定义值集记法。[X.682 (02/2021) §9](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 提供用户定义约束的记法。投影规则由项目按版本定义。用类型化数据绑定所属实例、重复路径、元素子类型及大小。注释、单独的类型名或任意回调均无法提供此绑定。

初期仅考虑准入编码规则 §7.1 中列出的两种待评审模式。选项名尚为候选。`CountWhere`、饱和上限和退出检查时点归计划层。作者无需指定循环、计数器或钩子。线上 `COUNT` 和 `LENGTH` 保持原有职责。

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
| CHOICE | 分支约束 | SELECTOR、CASE |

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

下列代码展示目标语法；Option 声明尚未统一编译。BITS 是独立编码参数，不重复放入 INTEGER 或 BOOLEAN 类型 Option。公共 Boolean 包装可复用，但不强制所有 bool 字段包装。

```protobuf
message Boolean {
  bool value = 1 [(BITS) = 1];
}
message NasKeySetIdentifier {
  Boolean tsc = 1;
  uint32 key_set_identifier = 2 [(BITS) = 3];
}
message AuthenticationParameterRand {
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
  bool value = 1 [(BITS) = 1];
}
message UInt3 {
  uint32 value = 1 [(BITS) = 3];
}
// nas/types.proto (excerpt)
message NasKeySetIdentifier {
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

此为名称解析摘录，省略 syntax、基础 Option 导入和布局声明；尚未执行该候选的 CI。

### 2.13 核心类型 Option 统一候选

父级 Package 简短名称解析（CI 52437773952）和直接 SEQUENCE Option（CI 52437894178）均已通过。独立 WRAPPER 和 LAYOUT 不再作为当前候选。公共类型使用显式 SEQUENCE，保留对象嵌套。

八种类型的候选声明见 [core/options.proto](../generic-codec/fixtures/layered/core/options.proto)。BOOLEAN、INTEGER、BIT_STRING、OCTET_STRING、SEQUENCE_OF 使用 FieldOptions；ENUMERATED 使用 EnumOptions，WIRE_VALUE 使用 EnumValueOptions；SEQUENCE 使用 MessageOptions；CHOICE 使用 OneofOptions，CASE 使用 FieldOptions。BITS 独立于类型约束。该声明仍需完整实例及 CI 验证。未知枚举策略、可变 BIT STRING 逻辑长度、符号编码、边界和 Choice 选择器的完整合同尚未闭合。

### 2.14–2.19 类型语义与审查

已迁入[类型体系](type-system.zh-CN.md)，以该文档为权威来源。
