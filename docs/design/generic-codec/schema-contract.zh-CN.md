> **职责范围：** 本文只负责源 Descriptor、自定义选项、来源信息及 Load 输入边界。构造器执行和 Runtime 语义由 [semantic-contracts.md](semantic-contracts.zh-CN.md) 唯一负责。本文不重复定义这些语义。

# Schema Language、Descriptor 与 Load 输入合同

[English](schema-contract.md) · [简体中文](schema-contract.zh-CN.md)

**状态：** 设计基线，待评审  
**日期：** 2026-12-29

## 设计范围

本设计以 NAS 为首要目标。类型及语义命名参考 ASN.1，但 NAS 编码不采用 BER。PFCP、GTP 和 PER 不在本阶段验收范围内。

- [通用执行语义](semantic-contracts.zh-CN.md)
- [语法覆盖与转换](grammar-coverage.zh-CN.md)
- [NAS 实例、Placement 替代与全量审计](../../validation/nas/nas-schema-mapping.zh-CN.md)

当前审计基线为 Schema 2.4.0 / Registry v8（833 条规则、669 个消息字段出现位置）。嵌套委托边界、条件操作数可用时点和全量映射裁决尚未完成。不得将候选映射视为已验证结论。Placement 仅保留为旧输入的待审计映射概念，不代表新语法必须提供该构造器。暂不启动生产实现或冻结设计。

**第一部分：Schema 编写语言**

本部分定义 Schema 的编写规则。示例为设计草案，除明确列出的 CI 验证项外，尚未进行编译和协议测试。

## 1. Option 命名与作用域

候选规范：协议 Option 及编码格式采用大写（BITS、M、C、O、TLV、LV_E）；业务字段使用 snake_case。定义位于 nas package，消息位于 nas 或其子 package 时，在显式 import 后优先使用非限定名称，例如 `(BITS)`、`(M).TLV`。其他 package 使用限定名称。不引入自定义语法糖。

使用 protoc 3.21.12 验证了大写 BITS 和 M.TLV。在 nas 及 nas.fivegmm 中，限定名称与简写生成的 Descriptor 字节一致；无关 package 中的简写被拒绝。[CI 记录](https://github.com/odango-chan/jiesheng-codec/actions/runs/52433002744).

该结果仅覆盖最小 POC，不代表完整 Option 集合或编辑器语义高亮已验证。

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

现有 [编译验证工件](fixtures/nas_options.proto) 保留为上一轮语法证据；本节新命名尚未完成编译验证。以下章节中的旧 Option 示例是过渡示例，待统一替换，不构成并行正式语法。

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
| Choice / Selector | 选择值来源、分支映射、消费所有权 | 未知选择值、冲突、越界 |
| SequenceOf / Count | 元素类型、计数来源、终止方式 | 零计数、无进度、数量不符 |
| Length / Boundary | 单位、宽度、包含范围、父边界 | 溢出、截断、剩余 |
| Presence / Condition | M/C/O、识别依据、谓词作用域及用途 | 缺失、未知、前向依赖 |
| Constraint | 操作数、关系、方向、检查时点 | 违反约束、操作数不可用 |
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
| WITH COMPONENTS | 结构化字段约束 | 与条件存在性分开；明确检查时点 |
| FROM、PATTERN | 字符集与模式约束 | 延后，按协议需求启用 |
| 扩展标记、集合运算、表约束 | 保留语义映射 | 不承诺完整 X.680/X.682 支持 |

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
| SEQUENCE_OF | SIZE | COUNT、LENGTH、BOUNDARY |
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

八种类型的候选声明见 [core/options.proto](fixtures/layered/core/options.proto)。BOOLEAN、INTEGER、BIT_STRING、OCTET_STRING、SEQUENCE_OF 使用 FieldOptions；ENUMERATED 使用 EnumOptions，WIRE_VALUE 使用 EnumValueOptions；SEQUENCE 使用 MessageOptions；CHOICE 使用 OneofOptions，CASE 使用 FieldOptions。BITS 独立于类型约束。该声明仍需完整实例及 CI 验证。未知枚举策略、可变 BIT STRING 逻辑长度、符号编码、边界和 Choice 选择器的完整合同尚未闭合。

### 2.14 可选公共类型库与固定 BIT STRING

公共库属于作者复用层，不增加基础构造器。Bit1–Bit8 候选定义见 [bits.proto](fixtures/layered/common/bits.proto)。作者可定义任意受支持宽度，不要求使用预制类型。

| 类型 | 抽象语义 | 示例 |
|---|---|---|
| Boolean | 布尔值 | true |
| Bit3 | 三位位串 | 101 |
| UInt3 | 无符号整数 | 5 |
| Octets16 | 固定八位组串 | 16 octets |
| Spare4 | 协议备用位 | NAS Profile 定义 |

固定 BIT STRING 候选对象表示：N 个逻辑位使用 ceil(N/8) 个 bytes，按 MSB-first 左对齐，末字节未使用低位必须为零。Bit3 的 101 表示为 A0，而非 05。线上仅写入三个逻辑位，不写对象填充。拒绝错误对象长度或非零填充。可变长度位串需要独立逻辑长度，不能由 bytes 长度推断。此为待评审的对象合同；CI 仅检查声明，不执行编解码。

### 2.15 核心类型统一验证与语义缺口

[CI 52438361936](https://github.com/odango-chan/jiesheng-codec/actions/runs/52438361936) 验证 Bit1–Bit8；[CI 52438483582](https://github.com/odango-chan/jiesheng-codec/actions/runs/52438483582) 验证八种核心类型的统一 [实例](fixtures/layered/nas/core_examples.proto)。两次均通过编译与 Descriptor 检查，不代表运行时正确性。

| 类型 | 已验证声明 | 待闭合合同 |
|---|---|---|
| BOOLEAN | 显式 false 存在性 | 线上映射与缺失对象处理 |
| INTEGER | 无符号范围 | 符号编码、范围与位宽相容性 |
| ENUMERATED | 显式映射 | 未知值、重复映射、缺失映射 |
| BIT_STRING | 固定 SIZE | 可变逻辑长度、位序 |
| OCTET_STRING | 固定 SIZE | 可变长度与边界 |
| SEQUENCE | 显式声明 | 顺序、条件、边界组合 |
| SEQUENCE_OF | Count 前缀 | 终止条件、进度、计数一致性 |
| CHOICE | Selector 与 CASE | 选择器可用性、未知分支、消费归属 |

枚举示例：对象编号 0 对应线上 000；对象编号 1 对应 WIRE_VALUE 5，即 101（3 bits）。对象编号不参与线上编码推导。Load 必须区分未声明映射与显式零映射。未知值处理须由协议合同明确，不能默认拒绝所有备用值。

固定 Bit3 正反例：A0、E0、00 合法；A1（非零填充）、05（非左对齐）、A000（错误长度）非法。此为候选对象合同的预期判定，尚未运行 Codec。

下一轮优先闭合上述合同，不增加核心类型数量。先处理枚举未知值及整数符号表示，再处理长度与边界、选择器和 NAS Profile。

### 2.16 枚举映射与整数表示合同

Protobuf 的开放枚举允许未声明的 int32 对象值，但这不等于 NAS 未知线上值可以直接写入枚举对象。参考 [Protobuf Enum Behavior](https://protobuf.dev/programming-guides/enum/)。

| 情况 | 候选处理 |
|---|---|
| 已知线上编码 | 按显式映射恢复对象枚举 |
| 缺少 WIRE_VALUE | Load 拒绝可编码成员；对象专用占位成员须明确排除 |
| 重复线上编码或对象编号 | 当前最小子集 Load 拒绝，避免逆映射歧义 |
| 未知线上编码 | 按协议明确的接收规则处理；不隐式映射为零 |
| 需要无损保留未知值 | 使用显式 raw 数值分支或整数对象表示；不得直接强转为 enum |
| 超出位宽的映射 | Load 拒绝 |

例如对象编号 1 映射线上 5 时，未知线上 1 不能直接存为对象编号 1，否则再次编码会得到 5。REJECT_UNKNOWN=false 不足以定义保留语义；当前 fixture 只验证拒绝策略的声明。后续需要明确未知值策略及其对象表示，不以 Protobuf open enum 替代。

整数编码与 Protobuf 序列化独立。候选固定宽度子集支持无符号二进制和二进制补码；有符号表示必须显式声明，不能从 sint32 的 ZigZag 推导。宽度 w 的无符号域为 [0, 2^w−1]，补码域为 [−2^(w−1), 2^(w−1)−1]。Load 检查宽度 1–64、原生对象容量、范围端点存在性及顺序、约束域包含于编码域。当前不支持任意精度整数。

| 例子 | 预期 |
|---|---|
| 无符号 3 bits，值 7 | 111 |
| 无符号 3 bits，值 8 | Encode 拒绝 |
| 补码 4 bits，值 −3 | 1101 |
| 补码 4 bits，值 −9 | Encode 拒绝 |
| 无符号 3 bits，RANGE 0–8 | Load 拒绝 |

上述是候选合同及预期向量，不是运行时测试结果。保留 NAS 接收端对备用值的协议特定处理；发送与接收规则可以不同。

### 2.17 BOOLEAN、BIT STRING 与 OCTET STRING

对象存在性、抽象值和线上存在性分别判断。普通 proto3 标量不能区分未赋值与默认值；需要区分时使用 optional、oneof 或具有存在性的消息字段。必选字段的默认值是否可编码由合同规定，不得将 false 或零解释为缺失。

| 类型 | 对象表示 | 抽象约束 | 线上编码 |
|---|---|---|---|
| BOOLEAN | bool | VALUE | 显式 0/1 映射及位宽 |
| 固定 BIT STRING | bytes | SIZE（bits） | 仅逻辑位，无隐式填充 |
| 可变 BIT STRING | bytes 与逻辑位数 | SIZE（bits） | 显式长度来源或可确定边界 |
| OCTET STRING | bytes | SIZE（octets） | 固定宽度、显式长度或有界剩余 |

候选可变位串对象由 bytes data 和 uint64 bit_length 组成。bit_length 是对象元数据，不自动编码为线上字段。检查 data 长度等于 ceil(bit_length/8)，未使用低位为零。零长度允许当且仅当约束允许；空对象与缺失字段不等价。Decode 必须由协议长度或边界确定逻辑位数，不能从末尾零位猜测。

| 预期向量 | 判定 |
|---|---|
| BOOLEAN false，1 bit | 0 |
| BOOLEAN true，1 bit | 1 |
| BIT STRING data=A0，bit_length=3 | 101 |
| BIT STRING data=A0，bit_length=5 | 10100 |
| BIT STRING data=A1，bit_length=3 | 拒绝非零填充 |
| BIT STRING data=空，bit_length=0 | SIZE 允许时合法 |
| OCTET STRING SIZE=16，实际15 octets | 拒绝 |
| OCTET STRING SIZE=16，实际16 octets | 合法，不自动添加长度 |

Load 拒绝无法确定消费范围的变长字段。Decode 不得跨越父边界；Encode 检查逻辑长度、对象长度及约束一致性。LENGTH 的单位、包含范围及来源必须明确，SIZE 不自动生成 LENGTH。以上是候选语义及预期向量，尚未执行运行时验证。

### 2.18 组合类型的执行合同

| 类型 | 执行规则 | Load 检查 |
|---|---|---|
| SEQUENCE | 按声明顺序执行有序成员；条件为真才消费对应字段 | 依赖在使用前可用，边界可确定 |
| SEQUENCE_OF | 按显式 Count 或局部结束边界重复执行元素 | 终止条件唯一明确；无计数循环必须保证消费进度 |
| CHOICE | 在局部边界内读取选择器，执行唯一匹配分支 | CASE 唯一、可表示，选择器可用，消费归属明确 |

SEQUENCE 的声明顺序不由 Protobuf 字段编号决定。NAS 可选带标签 IE 的分派顺序由 NAS Profile 定义，不强制使用声明顺序。条件未解析不得视为 false。子结构不得越过父边界。

SEQUENCE_OF 的 SIZE 约束元素数量，不自动产生 Count。Count 前缀、外部字段引用、固定数量和有界结束是候选终止来源。计数为零时不执行元素。存在 Count 和长度边界时必须同时满足二者；不得在边界耗尽时静默接受不足的 Count。只有计数有限且资源受控时才允许零宽元素。剩余边界循环必须保证每轮正向消费。

CHOICE 的选择器可来自已解析字段或有界前瞻。前瞻不消费位；分支负责实际消费共享选择器所在字段。独立前缀选择器由外层消费，分支不得重复消费。Encode 必须验证所选对象分支与选择器一致。未知分支仅按显式协议规则处理；无法确定宽度时不得猜测或跳过。

| 候选测试向量 | 预期 |
|---|---|
| SEQUENCE：字段编号 10、2，值 A、B，各4 bits | AB，按声明顺序 |
| Count=0，空列表 | 合法（SIZE 允许时） |
| Count=2，只有一个完整元素 | Decode 拒绝 |
| Count=1，对象列表两个元素 | Encode 拒绝显式计数不一致 |
| 有界列表元素不消费任何位 | Load 拒绝无进度循环 |
| CHOICE 前瞻低3位=1，分支 CASE=1 | 选择分支，实际消费一次 |
| 对象 CASE=2，显式选择器=1 | Encode 拒绝 |
| 未知 CASE 且无可确定边界 | 不允许猜测分支宽度 |

以上为候选执行合同，不是运行时验证结果。至此八种核心类型均有首轮语义细化；下一步核对 Option 声明与合同是否一致，并统一 NAS Profile。不得据此宣称全量 NAS 表达能力已经证明。

### 2.19 Option 声明与语义合同一致性审查

以当前 [options.proto](fixtures/layered/core/options.proto) 为依据，逐项对照 §2.16–2.18。CI 通过仅证明已有声明可编译，不证明待补合同可表达。

![核心 Option 覆盖](../../assets/schema/core-option-coverage.zh-CN.svg)

| 类型 | 已有声明 | 待补合同 |
|---|---|---|
| BOOLEAN | VALUE + BITS | 存在性及映射规则 |
| INTEGER | VALUE / RANGE + BITS | 显式符号表示 |
| ENUMERATED | WIRE_VALUE / REJECT_UNKNOWN | 未知值策略 |
| BIT_STRING | SIZE | 可变逻辑长度绑定 |
| OCTET_STRING | SIZE | LENGTH / BOUNDARY |
| SEQUENCE | SEQUENCE | 条件及局部边界 |
| SEQUENCE_OF | SIZE / COUNT / END | 独立长度边界 |
| CHOICE | BIT_OFFSET / BIT_WIDTH / CASE | 来源与消费归属 |

整改原则：

1. 保留八种核心类型，不新增平行构造器。
2. INTEGER 增加独立符号表示参数；不能从 Protobuf 标量推断线上补码。
3. REJECT_UNKNOWN 布尔值不足以表达未知值策略；明确拒绝、协议映射或显式原始值表示，后两者须有对象合同。
4. LENGTH 与 BOUNDARY 独立于 SEQUENCE_OF 的终止 oneof，允许 COUNT 与长度约束共存。
5. CHOICE 区分字段引用、独立前缀与有界前瞻；明确消费归属，避免重复声明 CASE。
6. BITS、WIRE_VALUE、CASE 的显式零与缺失通过 Descriptor 存在性区分；宽度零非法。END=false 与 SEQUENCE=false 不作为有效启用声明。

当前审查发现的是表达缺口，不是已证实的 Codec 缺陷。先完成候选 Option 修订与正反例 CI，再进入 NAS Profile；不修改生产代码或冻结定义。

## 3. 公共类型与复用

**Registration Request 共享八位组（见本节末尾示例）**

```mermaid
block-beta
columns 8
TSC["TSC"] KSI["Key set ID · 3 bits"]:3 FOR["FOR"] RT["Registration type · 3 bits"]:3
NG["ngKSI"]:4 REG["5GS registration type"]:4
classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
class TSC,KSI,NG wire
```

标准 Protobuf 不支持标量类型别名。公共类型可通过 message 封装或 enum 表达。线缆宽度由类型内部字段或使用位置的类型化 Option 声明。封装 message 不自动增加 NAS 长度前缀。

| 类型 | 源表示 | 线缆合同 |
|---|---|---|
| Boolean | bool 或公共 message | 明确位宽及真假映射 |
| Spare | 公共固定宽度 message | 发送固定值；接收策略独立声明 |
| Integer | uint32/uint64 或公共 message | 位宽、范围、符号 |
| Enumerated | enum | 数值映射、未知值策略 |
| Bits | bytes 或整数 | 位数、位序、尾部填充 |
| Octets | bytes | 固定或有界长度 |

类型定义示例：

```proto
message Boolean {
  bool value = 1 [(BITS) = 1];
}
message Spare4 {
  uint32 value = 1 [(BITS) = 4];
}
message NasKeySetIdentifier {
  Boolean tsc = 1;
  uint32 key_set_identifier = 2 [(BITS) = 3];
}
message RegistrationTypeAndKsi {
  NasKeySetIdentifier ng_ksi = 1;
  Boolean follow_on_request = 2;
  uint32 registration_type = 3 [(BITS) = 3];
}
```

最后一个结构展示 Registration Request 的共享八位组：高四位 ngKSI，低四位 registration type（含 FOR）。封装类型按内部字段顺序展开。Spare4 的发送零值约束、接收策略以及 bool 的显式存在性规则尚需补齐。

## 4. NAS 编码组合与使用位置分类

**T/L/V 组合示意（V 宽度由具体 IE 决定）**

![NAS T/L/V](../../assets/protocols/nas/nas-tlv-layout.zh-CN.svg)

T 是类型标识，L 是长度，V 是值。编码格式属于字段使用位置，不属于公共值类型。相同值类型可在不同消息中采用不同格式。

| 格式 | T | L | V 边界 |
|---|---|---|---|
| V | 无 | 无 | 固定宽度或显式局部布局 |
| TV-1 | 高四位 | 无 | 低四位 |
| TV | 1 octet | 无 | 已知固定宽度 |
| LV | 无 | 1 octet | L 个 octet |
| TLV | 1 octet | 1 octet | L 个 octet |
| LV-E | 无 | 2 octets | L 个 octet |
| TLV-E | 1 octet | 2 octets | L 个 octet |

L 不包含 T 和 L 自身。扩展长度采用网络字节序。具体合法长度范围由 IE 合同限定，不能仅由长度字段容量推出。TV-1 与普通 TV 必须在规范化后明确区分。

M、C、O 表示协议使用位置分类。M 不等同于 Protobuf required；C 不自动表示条件为假时禁止出现；O 可以带条件引用。线缆识别和逻辑关系分别定义。

候选简写示例（Registration Request 的 Mobile Identity 和 Authentication Request 的 RAND，分别展示，不是完整消息）：

```proto
message RegistrationRequestExcerpt {
  MobileIdentity mobile_identity = 1 [(M).LV_E = true];
}
message AuthenticationRequestExcerpt {
  AuthenticationParameterRand rand = 1 [(O) = { TV: 0x21 }];
}
```

RAND 的 V 固定为 16 octets，TV 不添加长度字段。候选正例为 21 后接 16 个值字节；少一个值字节必须拒绝。Mobile Identity 的 LV-E 使用两字节长度限定子区域。上述类型及扩展声明需与最终 Profile 一起定义，尚未执行编译或协议测试。C 的具体条件语法在条件章节统一，不在此处发明额外选项。

## 5. Choice 与 Selector

Choice 表示互斥的值结构。Selector 表示线上选择分支的依据。二者独立定义。标准 Protobuf oneof 表达对象互斥关系，但不会自动生成线上 Selector。

以 5GS Mobile Identity 为例，首个值八位组的低三位为 identity type。SUCI（1）、5G-GUTI（2）、IMEI（3）对应不同结构。以下只展示三个分支，不是完整身份类型集合。

```proto
message MobileIdentityExcerpt {
  oneof identity {
    Suci suci = 1;
    FiveGGuti guti = 2;
    Imei imei = 3;
  }
}
```

```mermaid
flowchart TD
  A["Bounded Mobile Identity V"] --> B["Inspect low 3 bits of first octet"]
  B --> C{"Identity type"}
  C -->|1| D["SUCI"]
  C -->|2| E["5G-GUTI"]
  C -->|3| F["IMEI"]
  C -->|Other| G["Profile-defined handling"]
  D --> H["Check branch boundary"]
  E --> H
  F --> H
  classDef val fill:#d1fae5,stroke:#0d9488,color:#064e3b
  class D,E,F val
```

| 合同 | 要求 |
|---|---|
| Selector | 局部起始八位组低三位；不越过父边界 |
| Decode | 安全预读选择值；仅执行选定分支 |
| Encode | 从 oneof 分支确定选择值；与分支内部字段一致 |
| 共享八位组 | 预读不消费；由分支布局唯一消费 |
| 未知类型 | 由协议 Profile 明确处理；不得猜测结构 |
| 边界 | 分支不得越过父区域；按声明检查剩余字节 |

上述 oneof 只展示标准 Protobuf 对象结构。Selector 的类型化 Option 拼写尚未冻结，不能把字段编号 1/2/3 当作线上选择值。缺失首字节、选择值与对象分支冲突、分支越界均为候选负例。尚未执行编译或测试。

## 6. SequenceOf、Count、Length 与 Boundary

SequenceOf 表达同类型元素的有序集合。Count 限制元素数量，Length 限制编码长度，Boundary 限制可访问区域。数量和字节数不能互相替代。Protobuf repeated 仅表达对象集合，不自动生成线上计数或长度。

以 NAS QoS Rules 为例，外层 IE 长度限定规则列表，每条 QoS Rule 有独立长度，规则操作码和 Packet Filter Count 共享一个八位组。操作码决定 Packet Filter 的具体结构及尾部字段适用性。

![QoS Rules 嵌套结构](../../assets/protocols/nas/qos-rules-layout.zh-CN.svg)

```mermaid
flowchart TD
 A["QoS Rules IE value boundary"] --> B["Repeat rules until outer end"]
 B --> C["Rule identifier · 1 octet"]
 C --> D["Rule length · 2 octets"]
 D --> E["Bounded rule body"]
 E --> F["Operation · DQR · Filter count"]
 F --> G["Operation-selected packet filter layout"]
 G --> H["Conditional precedence / QFI trailer"]
 H --> I["Check exact rule end"]
 I --> B
 classDef bound fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class A,E,I bound
```

```proto
message QosRulesExcerpt {
  repeated QosRule rules = 1;
}
message QosRule {
  uint32 identifier = 1 [(BITS) = 8];
  QosRuleBody body = 2;
}
message QosRuleBody {
  uint32 operation = 1 [(BITS) = 3];
  bool dqr = 2 [(BITS) = 1];
  repeated PacketFilter filters = 3;
  optional uint32 precedence = 4;
  optional uint32 qfi = 5;
}
```

示例只表达候选对象结构。Rule length 和四位 Filter Count 作为派生线缆字段的 Option 尚未冻结；尾部 QFI 八位组还包含其他位，示例未完整定义。不得将此片段直接用于编解码。

| 合同 | 要求 |
|---|---|
| 外层重复 | 每条规则严格前进；在 IE 终点停止 |
| Rule length | 两字节长度限定规则体，不包含规则 ID 和长度字段 |
| Filter Count | 四位计数；按操作码解释元素形状及合法数量 |
| 尾部 | 按操作和局部边界确定，不扫描猜测 |
| Encode | 派生计数和长度必须可表示，并与对象一致 |
| Decode | 子区域不得越界；精确消费或按明确协议规则处理剩余 |

负例：规则长度超过父区域、计数要求的元素不足、重复不前进、派生长度溢出。QoS 修改操作的尾字段争议仍保留为待裁决项，不在本章预设结论。未执行测试。

## 7. Condition 与 Constraint

Condition 决定已声明的条件关系。Constraint 限定允许的值、长度、数量或字段关系。只有线缆布局条件可以决定是否执行字段布局。M/C/O 是协议分类，不等同于谓词。

| 规则 | 合同 |
|---|---|
| Wire Condition | 读取目标之前确定条件；依赖必须可用 |
| Presence Requirement | 明确必要、禁止或等价关系 |
| Constraint | 检查值域及关系，不隐式移动游标 |
| Semantic-only | 保留过程适用性元数据，不引入外部 Context |

以 PDU Address 为例，SI6LLA 指示 IPv6 link-local address 是否存在。该地址为 16 octets。方向适用性与线缆存在性分开定义。

```mermaid
flowchart TD
 A[Read SI6LLA] --> B{Indicator}
 B -->|1| C[Read 16 octets within boundary]
 B -->|0| D[No address field]
 C --> E[Check structural constraints]
 D --> E
```

```proto
message PduAddressExcerpt {
  bool si6lla = 1 [(BITS) = 1];
  optional bytes ipv6_link_local_address = 2;
}
```

候选合同：指示为 1 与地址存在等价；其他 C 字段不得自动采用等价关系。必要条件不意味着反向禁止。未知条件不能当作假。条件依赖须具有明确作用域，重复实例独立。示例仅展示对象结构，未定义完整布局或最终 Option，未编译测试。

## 8. Placement 替代设计与审计边界

Placement 是旧 Schema 中描述非连续逻辑字段布局的机制，不是独立的协议值类型。候选语言优先使用显式线缆顺序、局部边界和条件组合。对象字段顺序与线缆顺序可以不同，但映射必须明确且唯一。

| 旧机制承担的职责 | 候选表达 |
|---|---|
| 固定字段位置 | Sequence 与明确位宽 |
| 变长块之后的尾字段 | Sequence、Length、Boundary |
| 按操作选择块结构 | Choice、Selector |
| 条件尾字段 | Wire Condition 与 Presence Requirement |
| 共享八位组 | 连续位字段及唯一消费规则 |

既有阶段审计记录了 10 条 Placement 规则、24 个 Segment、27 个目标字段。该盘点不等于全部替代已证明。必须逐条建立旧布局到新布局的映射，并保留尚未裁决的 QoS 尾字段及 Extended LADN 问题。

![Placement 替代结构](../../assets/protocols/nas/placement-replacement.zh-CN.svg)

```mermaid
flowchart LR
 A[Legacy Placement] --> B[Explicit wire sequence]
 B --> C[Bounded variable block]
 C --> D[Conditional trailer]
 D --> E[Exact local end]
 classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class B,C,D,E wire
```

### 8.1 替代验收合同

对每个已支持的旧布局，比较独立协议依据、旧布局与新布局的字段映射、位序、长度、条件及错误边界。分别核对 Encode 的目标字节与 Decode 的目标字段；往返一致不足以证明正确。历史合成检查不是生产 Codec 测试。未完成的映射不得标为通过。

### 8.2 评审入口

七个主题已具备候选设计说明，但 Option 声明、可编译实例、全量表达能力审计及整体一致性评审尚未完成。暂不冻结语法，不删除旧 Placement 执行路径，不启动生产实现。参见 [NAS 映射台账](../../validation/nas/nas-schema-mapping.zh-CN.md) 和 [Issue #25](https://github.com/odango-chan/jiesheng-codec/issues/25)。

**第二部分：Descriptor、Load 与验收合同**

## 9. 源输入

初始源格式包括：
- 用于结构化消息和值定义的 Protobuf FileDescriptorSet；
- 用于线缆元数据的版本化类型化自定义选项；
- 用于识别消息和规则的协议注册表/Descriptor 元数据；
- 显式协议 Profile 和合同版本。

除非协议合同明确规定，否则 Protobuf 字段编号不是协议位偏移或 IE 标识。Protobuf 序列化也不是 NAS/PFCP 线缆编码。

前端必须保留字段身份/路径、标量/消息/枚举类型、数值约束、显式存在性、可选性、重复基数、oneof 成员关系、有意义的声明/布局顺序、自定义选项和来源信息（源文件、消息、字段、规则 ID、合同版本、协议条款）。

如果 Descriptor API 无法无损读取必要的自定义选项，Load 必须失败，或扩展前端能力。不得静默忽略。

## 10. CoreSyntax 转换

第 2～8 节定义源语言。下表规定 Load 必须保留的内部语义信息，不另行定义源语言或执行构造器。执行语义见 [semantic-contracts.zh-CN.md](semantic-contracts.zh-CN.md)。

| 构造器族 | 必须表达的概念 |
|---|---|
| Primitive | 固定位宽、八位组、有界整数、字节序列 |
| Sequence | 有序步骤和显式结束规则 |
| Length | 固定长度、前缀长度、推导长度、有界子区域 |
| Count | 固定计数、字段推导计数、标记/结束边界重复 |
| Choice | oneof/分支选择和 Discriminator |
| Presence | 使用位置的协议分类、对象存在性和线缆判定依据 |
| Condition | 类型化谓词、依赖来源与执行用途 |
| Scope | 当前实例、父级/祖先、重复实例身份 |
| Nested | 带父级边界的子消息/值布局 |
| Delegate | 带明确合同的有界负载交接 |
| Dispatch | 确定性的消息/IE 选择 |

仅当现有构造器无法组合表达可复用的线缆语义时，才新增构造器。

## 11. 条件与存在性的 Load 合同

### 11.1 一处声明，分别判断

协议表规定某个信息元素在这条消息中的存在要求。Protobuf 记录对象能否区分缺失和值为零。线缆布局决定如何识别实际出现的字段。三者可以同时描述同一个字段。

| 问题 | Load 保留的依据 | 禁止推断 |
|---|---|---|
| 协议如何分类？ | 保留使用位置的 Presence、版本和条款。仅在源合同明确规定时展开简写。 | 不能从 `optional`、标签或条件引用推出分类。 |
| 何时要求或禁止携带？ | 分别记录发送和接收依据、谓词、逻辑关系与适用范围。 | 条件成立时必带，不能反推条件不成立时禁带。 |
| 线上怎样识别？ | 记录固定位置、标签、选择值或有界结构的判定依据。 | 逻辑关系不提供字段长度，也不授权读取下一字节。 |
| 谁执行？ | 标明规则的用途、就绪状态和依赖来源。 | 仅有 `EXECUTABLE` 或 `BOTH` 不足以生成布局分支。 |

### 11.2 转换与拒绝

保留类型化表达式、目标路径、规则标识和依赖可用时点。消息传输方向与 Encode/Decode 适用范围分别记录。基础 Codec 只执行有明确线缆用途、可由当前消息或值确定的规则。`SEMANTIC_ONLY` 完整保留。它不读取外部状态，不移动游标，也不参与分支选择。

区分缺失、已出现的零值、尚未知、畸形和矛盾。未知不能当作假。如果对象无法表达必要的区别，Load 拒绝该映射。前向依赖需要明确的安全预读或影子值。只有不影响解析的检查可以推迟到提交前。如果布局仍有歧义或依赖过程状态，Load 拒绝该计划。

[转换规则 §6.1](grammar-coverage.zh-CN.md) 负责条件关系的映射。[执行语义 §4.6](semantic-contracts.zh-CN.md) 负责存在性判定。[NAS 映射 §4.1.3](../../validation/nas/nas-schema-mapping.zh-CN.md) 给出协议实例。

### 11.3 带分类字段的简写候选

有版本的源 Profile 可用类型化字段选项同时表达存在性分类、编码格式和规则引用。按声明的扩展标识和类型解析，再拆回 §11.1 的各项独立判断。简写不增加运行时操作。

对使用这套语法的字段，Load 要求恰好一个分类和一种显式格式。拒绝冲突声明、空格式和无法解析的引用。区分显式零值与缺失。由 Profile 规定哪些分类必须带引用，不能根据引用反推分类。按 §23 将候选与现有源合同隔离。

## 12. 长度、计数和边界的 Load 合同

每条规则都必须定义单位、宽度/范围、起点、是否包含前缀/头部/尾部、父级边界、溢出行为、零值/最大值行为，以及是否允许省略终止项。

嵌套区域必须获得显式有界区域，不能越过父级读写。计数和标记驱动的重复必须有严格进度论证。如果重复步骤可能在既不消费输入、也不减少有限计数的情况下成功，则必须拒绝，或由其他已论证规则加以约束。

## 13. 布局转换的验收条件

第 8 节定义 Placement 替代设计。本节仅规定 Load 对布局转换的验收条件。

Load 必须确定唯一边界、完整分支、恰好一次的字段执行、顺序、非重叠所有权和 Encode/Decode 边界对应关系。无法确定时拒绝。不得扫描剩余字节猜测尾部字段。

逐项映射及审计状态见 [NAS 映射](../../validation/nas/nas-schema-mapping.zh-CN.md)。

## 14. Oneof 和共享 Discriminator

必须区分结构化值选择的分支和线缆上的 Discriminator。需要明确 Discriminator 位、共享八位组所有权、合法的缺失/零值分支、未知分支行为、分支边界、Encode 选择，以及 Decode 选择和消费规则。

共享八位组所有权使用显式位范围和位序。更新一个位范围时，必须保留其他不重叠范围。

## 15. 委托负载

只有交接边界已知时才允许委托。必须指定精确区域、所需 Profile 和由当前值或区域提供的参数（不读取外部过程状态）、消费字节所有权、错误传播、资源计量，以及原始字节保留/重新输出要求。不支持或无边界的委托必须拒绝。

## 16. Load 结果

Load 返回不可变 ProfilePlan（包含支持构造器清单和源来源信息），或返回类型化错误（指出源位置和失败合同）。

静态矛盾及不支持的必要构造器必须在 Load 阶段拒绝。动态事实在 Decode/Encode 阶段检查，并确保检查发生在使用之前。

## 17. 必需设计工件

冻结源合同之前，需要完成：
1. 每个构造器的语法和类型化参数；
2. NAS 所需构造器及源表达形式清单；
3. PFCP 独立初步清单；
4. 源到执行计划的保留关系；
5. 每个构造器的正例与负例；
6. 不支持形式及其拒绝阶段；
7. Rust 表示合同和完整验收测试规范。测试应在获准实现后执行。Lean 表示可以后续增加，不是设计冻结或 Rust 启动门槛。

协议 Descriptor 是通用语言的一个实例。如果 NAS 和 PFCP 对某构造器需要不同语义，应拆分构造器或显式参数化。不得隐藏在 Profile 专属 Runtime 分支中。

## 18. Schema、设计和 Runtime 同步

版本化 DescriptorSet 和类型化自定义选项是已接受 Schema 合同的源表示。生成工件属于派生内容，必须可复现。每个影响线缆格式的选项都必须维护稳定的需求/构造器 ID，并映射到：
- 协议条款和合同版本；
- 源 Descriptor 字段/扩展/注册表条目；
- 规范化 CoreSyntax 构造器及静态良构规则；
- 独立 Encode/Decode/Reject/Resource 语义；
- 逻辑不变量和评审证据（Lean 定理映射为可选后续内容）；
- Rust Loader/Compiler 和执行函数；
- 正例、负例、畸形输入和边界测试 ID。

改变线缆语义的 Schema 修改必须在 Runtime 实现前经过设计和语义模型评审。Rust 分支若解释了本文未定义的选项，属于合同缺陷，不是隐式扩展。未知的线缆相关选项必须在明确设计前 fail closed。Descriptor 格式、选项名称/类型、默认值或规范化规则变化时，必须更新映射。

## 19. 详细 Load 与规范化合同

构造器语法及其完整的方向相关数学语义由 [semantic-contracts.zh-CN.md](semantic-contracts.zh-CN.md) §§1–4 负责。该文档定义类型化身份和值、显式 Presence/Knowledge 状态、坐标系、有界 Region、Load 保持性，以及各构造器的 Encode/Decode/拒绝/资源行为。

本文仍是源元数据必须表达什么的权威合同；语义合同说明已接受源构造如何被通用模型解释。两份文档都不允许实现分支引入未记录的线上语义。两者均为提案，等待独立整体评审。

## 20. 首个详细设计示例：Wire 与连续布局

首个具体底层设计合同见 [Wire Primitives、Primitive Fields 和 Sequence](wire-primitives-design.md)。它定义 NAS 源位坐标转换、规范内部 BitPos、有界读写、初始 1..=64 位数值字段范围、共享八位组所有权、Cursor 转换、Sequence 尾部行为、Rust API 形态，以及 WIRE-001..WIRE-020 验收案例。

NAS 源坐标和内部坐标必须使用不同类型。Schema 坐标是从 1 开始的八位组编号，加上 1..8 的 LSB 位编号。规范化 ProfilePlan 使用从 0 开始的绝对 MSB-first BitPos。只在 Load 时转换一次，并保留来源信息。Rust Runtime 不得在每次访问时重新解释源坐标。

## 21. 整体设计验收与可选形式化

局部构造器完成不构成实现门禁。只有完整通用设计逻辑一致、跨文档一致、通过独立评审并获得 Owner 接受后，才能启动 Rust 实现。

Lean 定义和 T0–T8 定理证明属于可选的后续增强，不是完成或评审工程设计的前提。即使不使用 Lean，源到计划映射仍然是强制要求：每个影响线缆格式的选项都必须有类型化语义，否则明确拒绝。

新增 NAS/PFCP 消息若只使用已有构造器，只需要 Schema 符合性证据，不需要重新手写证明整个引擎。

## 22. 现有 NAS Schema 基线与最小修改

### 22.1 基线

第一个真实源实例已复制到本仓库 `examples/NAS/`。来源提交、Schema 身份和文件清单见 [examples/README.md](../../../examples/README.md)。

| 项目 | 固定值 |
|---|---|
| 上游提交 | `73b5a7cba27c92217933cec87d414cf408812888` |
| 本地副本路径 | examples/NAS/schema/ |
| Schema 版本 | 2.4.0 |
| 本地自定义选项 | examples/NAS/nascodec/v1/nas_options.proto |
| 规则注册表 | v8 / 833 条规则 |
| 消息 | 58 个（37 个 5GMM + 1 个安全封装 + 20 个 5GSM） |
| IE 定义 | 177 个，结构完整 |
| 内容行 / IE 出现项 | 669 / 427 |
| DescriptorSet | 当前 vendored examples 不包含此派生二进制工件 |
| Descriptor SHA-256 | 不适用于当前仅复制 .proto 源文件的 examples 快照 |
| 结构验证 | PASS 10017 / FAIL 0 / SKIP 73 / PARTIAL 0 |

这是一份结构完整度较高的 Schema，不代表 Codec Runtime 已完成。该包记录 3 条 INCOMPLETE 规则和 258 条 SEMANTIC_ONLY 外部上下文存在条件。完整 NAS 二进制 Decode/Encode 尚未实现。rights_status 仍为 review-required。参见本地 [NAS Schema 副本](../../../examples/NAS/README.md)和[来源登记表](../../../examples/README.md)。原始结构审计数据保留在 references/formal-verification 中。

### 22.2 修改前先做映射

修改 Schema 前，必须先使用现有 Schema 检验通用设计。为 833 条规则注册表中的每个影响线缆格式的自定义选项、消息/字段元数据和规则负载建立源到 CoreSyntax 映射。包括条件、外部上下文依赖、Layout Step、长度/计数推导、Placement、委托、一致性、固定/保留/共享位区域、Discriminator 和方向规则。

每个项目归入以下一种状态：
1. 直接表达；
2. 通过确定性、无损的 Load 规范化表达；
3. 需要新增通用构造器或精确扩展；
4. 在已知边界内明确委托；
5. 明确不支持/不完整，并 fail closed；
6. 已验证的 Schema 缺陷。

不能因为选项字段存在或 Load 成功就推断已支持。只有 Load、Decode、Encode、拒绝、资源和组合语义都定义后，某规则类型才算有设计支持。

### 22.3 最小修改原则

Schema First 要求先从协议确定线上语义，再检查现有描述。错误、歧义、相互冲突的定义和缺失的执行边界都应提出源修订。即使 Load 能绕过，仍要记录缺陷和迁移影响。不得为了适配首版 CoreSyntax 或偏好的 Rust 表示而重做 Schema。不得创建平行 NAS Schema、重复规则目录或消息专属 Codec 描述。

只有映射审计证明存在规范要求缺失、语义差异无法表达、无法通过无损规范化解决的歧义/矛盾，或已验证的 Schema 正确性/来源缺陷时，才提出修订。固定副本不得静默修改。

提出修改前，必须记录协议条款、准确的 Descriptor/规则、当前表示、规范化能否保留完整合同、必要修订、兼容性影响及所需证据更新。兼容性以修订后语义正确为前提。源修订和本地快照刷新必须单独评审。未经明确授权，不得修改固定示例。

### 22.4 Schema 是符合性实例，不是通用语言

NAS 是第一个真实世界符合性实例。它用于发现通用语义缺口，但不定义通用引擎的名称或内部结构。通用模型必须在不增加 NAS 专属分支的情况下保留有效 NAS 语义。PFCP 必须独立盘点，以检验相同构造器是否仍然协议无关。

## 23. Schema Language 合同边界

Schema Language 是有版本的源描述合同。它由受支持的 Protobuf Descriptor 子集、类型化 Custom Options、Registry Schema 与引用规则、Profile 声明、来源元数据和兼容性规则组成。它不等同于某一个协议 Schema 实例，也不等同于 CoreSyntax Grammar。

该合同必须明确：
- 允许的 Protobuf 字段类型、基数、显式 Presence 形式、oneof 和嵌套规则；
- 每个 Custom Option 的稳定身份、类型、允许挂载位置、必选/可选状态、默认语义和版本；
- Registry 键唯一性、负载类型、引用解析、顺序和版本兼容；
- Profile 选择，以及 DescriptorSet、Options、Registry 和协议基线之间的精确关联；
- 未知扩展的保留和 fail-closed 分类；
- 静态校验和可复现生成工件身份。

必须正确区分变化类型：使用现有描述能力新增消息/字段，属于 Schema Instance 变化；新增可复用 Option 或 Registry 语义，属于 Schema Language/Contract 变化，必须版本化并评审；新增 CoreSyntax 构造属于通用引擎语言变化，必须单独论证通用充分性。三者不能混为一谈。

NAS 与 NEWNAS 必须作为不同 SourceContract 隔离加载。固定 NEWNAS 快照为 NewNAS 6G UL/DL Cooperation Protocol v0.5 的 Schema 2.2.0 / Registry v6；固定 NAS 快照为 3GPP TS 24.501 V19.6.2 的 Schema 2.4.0 / Registry v8。不得混用两者的 Options、公共类型或 Registry。精确来源和 include root 见 examples/README.md。

