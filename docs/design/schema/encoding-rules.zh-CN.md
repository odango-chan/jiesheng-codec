# 编码规则

本篇定义选择器、计数、长度、边界与条件的编码合同。抽象类型定义见[类型体系](type-system.zh-CN.md)。NAS 示例暂保留作为设计依据，不代表通用规则依赖 NAS。原章节编号暂保留。

## 5. CHOICE 与 Selector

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
| Encode | 检查给定键，或在固定绑定下由分支导出唯一键或规范键 |
| 共享八位组 | 本布局中父节点前瞻，分支消费一次。父节点所有权见 §5.1。 |
| 未知类型 | 由协议 Profile 明确处理；不得猜测结构 |
| 边界 | 分支不得越过父区域；按声明检查剩余字节 |

上述 oneof 只展示标准 Protobuf 对象结构。Selector 的类型化 Option 拼写尚未冻结，不能把字段编号 1/2/3 当作线上选择值。缺失首字节、选择值与对象分支冲突、分支越界均为候选负例。尚未执行编译或测试。

<a id="selector-authoring"></a>

### 5.1 RV-06 · 声明选择键及依赖该键的分帧规则

使用位置绑定常量。类型声明其余键来源。每个值行同时确定分帧和局部分支。下列两段展示规范化计划，宽度单位为位。作者声明见 [§5.2](#relation-binding)。

```text
Head = parent.take(8)
CHOICE Unique KEY (Head & F0) >> 4
  CASE A => NoLength, Small(value = Head & 0F)
  MISS   => Reject

Entry(direction) = SEQUENCE { id UInt16BE, body CHOICE }
CHOICE Unique KEY (StaticLoad(direction), Fact(self.id))
  CASE (Up,   0023) => Prefix(8, octets, value), Support
  CASE (Down, 0023) => Prefix(16 BE, octets, value), Rules
  MISS              => Reject
```

Head 中 A3 推进八位并返回 Small(3)。发送时一次合成 A0 和 03。Entry 的收发均使用所属字段绑定的方向。ID 只读一次。先定行，再读 L。仅将后续 L 个八位组作为 body 解码。Encode 计量所选 body，按同一行的宽度写 L。禁止读取尚未分帧的 body 来选择自身前缀。见[键语义](semantic-contracts.zh-CN.md#choice-key)和[加载检查](compilation-design.zh-CN.md#ld-s)。

<a id="relation-binding"></a>

### 5.2 入口与分支选择的统一声明 · 提案

[对象集](language-design.zh-CN.md#object-sets)定义各行。使用位置的绑定提供有序键并指明目标类别。入口指定消息布局。成员指定已绑定 `oneof` 的分支，由成员描述符提供类型。二者使用同一种关系。简单的内联 `CASE` 对应单键行。同一使用位置禁止同时提供两份分支来源。

本子集由选项描述符固定行结构。每个集合有带版本限定的名称及声明的键签名。`selector` 按签名次序提供各列。每行必须严格符合签名。`entry` 与 `member` 为互斥引用，在绑定的命名空间中解析。多个键可以选择同一分支。示例短名假定可唯一解析。引用名不能给出线上码值。

**候选 Protobuf 摘录。** 示例假定用可重复文件选项声明对象集，在 Profile 层绑定分派。仅展示部分行。名称均须解析到明确引用。摘录省略选项描述符、其余行、区域规则及策略声明。

```protobuf
option (OBJECT_SET) = {
  name: "Plain5gmm"
  column { unsigned_bits: 8 }
  row { key: 0x56 entry: "AuthenticationRequest" }
  row { key: 0x58 entry: "AuthenticationReject" }
};
option (DISPATCH) = {
  object_set: "Plain5gmm"
  selector { field: "message_type" }
};

option (OBJECT_SET) = {
  name: "IdentityVariants"
  column { unsigned_bits: 3 }
  row { key: 2 member: "five_g_guti" }
  row { key: 3 member: "imei_or_imeisv" }
  row { key: 5 member: "imei_or_imeisv" }
};
message IdentityExcerpt {
  optional FiveGsMobileIdentityType type_of_identity = 1;
  oneof identity {
    option (CHOICE) = {
      object_set: "IdentityVariants"
      selector { field: "type_of_identity" }
    };
    FiveGsGutiIdentity five_g_guti = 12;
    ImeiOrImeisvIdentity imei_or_imeisv = 13;
  }
}
```

第一处假定已识别普通 5GMM 头。选择器引用头部所属实例。入口从头部之后继续，已读取字段仅绑定一次。第二处引用当前身份实例。由于同一成员允许 3 和 5，须保留原始码值。码值 0 若绑定空成员，仍表示选中该成员。

上述两处声明的签名依次为单个无符号 8 位码、单个无符号 3 位码。下方 ePCO 签名为方向及无符号 16 位 ID。缺少列不能充当通配符。类型化零值是有效键。示例省略的键不因省略而获得授权。

**组合键。** 下例绑定 ePCO 的 Additional 列表。第一分量为所属消息给出的类型化常量。第二分量为当前项字段。行在读取子项前确定长度格式。下列两个 DL 成员是设计要求，固定联合中尚无对应定义。

```protobuf
option (OBJECT_SET) = {
  name: "AdditionalBodies"
  column { binding: MESSAGE_DIRECTION }
  column { unsigned_bits: 16 }
  row { direction: UL key: 0x0023 member: "qos_rules_two_octet_length_support" length_bits: 8 }
  row { direction: DL key: 0x0023 member: "qos_rules_value" length_bits: 16 }
  row { direction: UL key: 0x0024 member: "qos_flow_descriptions_two_octet_length_support" length_bits: 8 }
  row { direction: DL key: 0x0024 member: "qos_flow_descriptions_value" length_bits: 16 }
};
```

```protobuf
// Inside the value oneof of AdditionalParameter
option (CHOICE) = {
  object_set: "AdditionalBodies"
  selector { binding: MESSAGE_DIRECTION }
  selector { field: "container_identifier" }
};
```

此处 `direction` 和 `key` 是行键的两列。Profile 固定列表阶段、大端序、八位组单位和仅覆盖值的范围。Encode 与 Decode 均可处理 UL 或 DL。两种操作都不接收调用方方向。静态方向未确定时，除非所有可能方向给出完全相同的决策，否则拒绝准入。新增行不能覆盖冲突的旧位宽。见[加载](compilation-design.zh-CN.md#ld-table)和[案例](../../validation/nas/nas-schema-mapping.zh-CN.md#relation-cases)。

## 6. SEQUENCE OF、COUNT、LENGTH 与 BOUNDARY

`SEQUENCE OF` 保留顺序与重数。`SIZE` 限制值的个数。存在 `COUNT` 时由它提供重复次数。`LENGTH` 度量声明的编码范围。`BOUNDARY` 限定访问区域。Protobuf `repeated` 字段仅提供对象集合。见 [Language 术语](language-design.zh-CN.md#asn1-audit)。

以 NAS QoS Rules 为例，外层 IE 长度限定规则列表，每条 QoS Rule 有独立长度，规则操作码和 Packet Filter Count 共享一个八位组。操作码决定 Packet Filter 的具体结构及尾部字段适用性。

![QoS Rules 嵌套结构](../../assets/protocols/nas/qos-rules-layout.zh-CN.svg)

```mermaid
flowchart TD
 A["限定 IE 值边界"] --> B{"已到 IE 终点？"}
 B -->|是| K["检查外层大小并结束"]
 B -->|否| C["读取规则标识 · 1 字节"]
 C --> D["读取规则长度 · 2 字节"]
 D --> E["检查并绑定规则终点"]
 E --> F["一次读取操作、DQR 与计数"]
 F --> G["检查操作与计数区间"]
 G --> J["消费所选列表的 n 项"]
 J --> H["按规则内余量确定尾部"]
 H --> I["检查规则精确结束"]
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
  oneof filter_list {
    PacketFilterList full = 3;
    PacketFilterIdentifiers identifiers = 6;
  }
  optional uint32 precedence = 4;
  optional uint32 qfi = 5;
  optional bool segregation = 7;
}
```

片段展示对象形状。字段号仅为示例。选中的消息包装可以持有空 repeated 字段。oneof 未设置表示没有列表。操作与方向约束这些选择。优先级和 QFI 字节分别判定存在性。分离指示和 QFI 共用一字节。发送时派生 COUNT 和规则长度。选项语法与隐式标量的适配仍待定。

| 合同 | 要求 |
|---|---|
| 外层重复 | 每条规则严格前进；在 IE 终点停止 |
| Rule length | 两字节长度限定规则体，不包含规则 ID 和长度字段 |
| Filter Count | 四位计数；按操作码解释元素形状及合法数量 |
| 尾部 | 按操作和局部边界确定，不扫描猜测 |
| Encode | 派生实际计数和长度。按 [§6.3](#derived-input) 检查可表示性及每项已提交的断言。 |
| Decode | 子区域不得越界；精确消费或按明确协议规则处理剩余 |

检查计数低于下限、子项不完整、长度越过规则、后继字段被当作过滤器及发送溢出。修改操作尾部的源差异见 [NAS-R04](../../validation/nas/nas-schema-mapping.zh-CN.md#qos-cases)。

### 6.1 NAS-R01 · 分方向的出现策略（提案）

在集合使用位置分别声明发送次数与顺序、接收策略。对于定界和要求一致的一组使用点，版本化 Profile 可以统一给出策略。按稳定身份绑定。单独一个 Protobuf `repeated` 字段不能决定这两类策略。

| 参数 | 必须区分 |
|---|---|
| `send` | 允许次数、主键、输出顺序 |
| `receive` | 按解析后槽位指定 Strict 或 First(N)、键空间、别名表与顺序谓词 |
| `events` | 有序列举未知键、乱序、超额、局部语法或显式丢弃值的类型化情况，记录定界来源及默认失败。 |
| `tail` | Strict 或附带残尾判据和外层终点引用的 FinishTail |
| `observations` | 必需的处置原因、保留要求，以及检查使用的物理或有效顺序 |

以下仅用设计记法表示有界带标签序列中的单值槽 B。

```text
B.send    = { min = 0, max = 1, key = primary }
B.receive = { limit = First(1), excess = Skip, syntax = SkipIfBounded }
scope.tail = Strict
```

两个完整区间可以只产生一个值。第二项不能定界时仍然失败。First(N) 不放宽资源预算和发送上限。见 [§4.7.1](semantic-contracts.zh-CN.md#receive-policy) 和 [LD-R](compilation-design.zh-CN.md#ld-r)。未分配新选项号，也未修改源快照。

<a id="count-authoring"></a>

### 6.2 RV-05 · 依据已有事实选择计数规则 · 提案

作者声明计数字段、选择键及有限分支。每个分支提供发送计数来源、双向适用的区间、项布局和后继规则。以下为[§4.7.2](semantic-contracts.zh-CN.md#count-domain) 的示意记法。未增加 Protobuf 选项。

```text
COUNT n WIDTH 4 RANGE 0..15 BY Fact(self.op)
  CASE Add     => SIZE(full),        RANGE 1..15, ITEM Full
  CASE Replace => SIZE(full),        RANGE 0..15, ITEM Full
  CASE Remove  => SIZE(identifiers), RANGE 1..15, ITEM Identifier
  CASE Keep    => CONST 0,           RANGE 0..0,  NO LIST
THEN Suffix(op, remaining_in_parent)
```

Decode 在列表开始前检查 n。Encode 仅统计所选的输出项。尾部归父节点。在此例中，Replace 选择空的完整列表与 Keep 编码出的计数相同，分支义务不同。

<a id="derived-input"></a>

### 6.3 NAS-R07 · 派生与断言 · 提案

§6 的结构示例省略了可写长度和计数槽。将这些 C1 输出绑定到 C3 和 C6。依据独立证据选择发送分支。根据所选常量或发出的序列派生计数。计量所选表示，包含声明的尾部。按 [§4.4](semantic-contracts.zh-CN.md#value-bridge) 检查原点、单位、包含范围及位宽。写出时复用同一组判定。

断言缺失不能移除活动线缆字段。断言相等也不能激活缺失字段。若 Decode 根据收到的长度选形，Encode 必须能从发送结构独立反推。若用待验证长度决定计量对象而成环，须拒绝。非派生的显式长度输入仍按其原有合同检查一致性。

<a id="layout-recovery"></a>
### 6.4 本层调度重建 · 提案

输入为有序类型及独立成立的编码合同。旧步骤表只作对照。重建成功时得到[加载](compilation-design.zh-CN.md#ld-layout-recovery)候选。下列充分条件采用保守口径。

1. 遍历声明位置。保留字段及实例身份。普通必选位置生成 FIELD。按 [LD-CS](compilation-design.zh-CN.md#ld-child-scope) 解析当前使用位置声明的子项绑定。不透明委托保留为有自身前提的调用。在声明边界仅结束一次。
2. 长度动作要求独立的位宽和测量方式。步骤未写位宽时只能从绑定标量补出。具名目标可提供局部绑定。尾部测量用于界定单字段前须证明范围精确相同。保留原始长度读取与派生输出的区别。
3. 对重复位置，要求同一实例内有唯一在先计数标量、列表上的反向引用、已知无符号位宽、相同激活守卫和一致值域。解码读取线上计数，编码按实际发送项派生。操作覆盖项沿用 §6.2、[派生合同](#derived-input)及 LD-C。
4. 保留当前区域、后缀归属及失败位置。耗尽循环要求唯一终点和进展。标记终止保留位宽、有限标记集、命中归属及短输入策略。仅在条目边界前瞻。有残余输入的短前缀不能视作成功命中。

解析引用后对照元组。完整合同仍保留符号性、单位、填充、未选路径效果、实际边界、稳定动作 ID 及诊断。[静态审计](../../validation/nas/nas-schema-mapping.zh-CN.md#layout-count-audit)仅检查投影。其余效果仍须验证。

<a id="child-extent"></a>
### 6.5 选择子项消费范围 · 提案

同时绑定[子项声明](language-design.zh-CN.md#child-declaration)和后续动作。后续动作指当前父项中尚待执行的活动部分。按方向及分支选择以下策略。

| 依据 | 动作 | 拒绝见证 |
| --- | --- | --- |
| 固定范围、条目终点已确定的计数列表，或具有唯一返回位置的条件子项 | 在当前边界内递归。返回实际下一位置。保留全部内部检查。 | 条目宽度未知且无法找到下一项的计数列表。 |
| 独立长度 | 声明的所有者仅读写一次前缀。在前缀之后建立精确载荷区域。保留兄弟后缀。 | 重读引入值的长度，或用父上限代替子终点。 |
| 末尾余量 | 仅在该区域内所有活动后续动作均不再消费位时使用外层终点。保留必要校验。 | 某一选择行激活条件后缀。 |
| 成组外部值 | 为整组分配一个范围。成员投影可按声明顺序访问其中的位，父游标不再重复前移。 | 同一块的每个视图都重复计量物理覆盖或前移。 |

计数码可以通过有限关系关联线上码值、逻辑基数和编码出现次数。逐一声明各维度及发送逆向域。压缩连续段无法仅凭物理列表恢复逻辑计数时，保留该计数。不得把非恒等映射降为默认 COUNT 等式。缺少受支持的映射时，该分支不参与自动推导。见[返回语义](semantic-contracts.zh-CN.md#child-return)。

<a id="extent-rules"></a>
### 6.6 一次声明与独立检查 · 提案

在选定出现位置解析[绑定](language-design.zh-CN.md#extent-binding)。确定前缀归属、测量区间、列表投影、元素合同、终止方式、余量策略及后续动作。从同一声明生成双向调度。

| 依据 | 解码 | 编码 |
| --- | --- | --- |
| 仅长度 | 建立受检区域。耗尽循环要求每项分帧唯一且有进展。 | 按精确单位测量所选区间。检查可表示性及输入断言。 |
| 仅计数 | 解析物理次数。在活动边界内完成指定数量的完整项后返回。 | 从发送项确定物理次数。核对逻辑数量并选择发送码。 |
| 二者兼有 | 以计数为有限迭代度量，以长度为硬上限。若共同约束同一精确列表区间，退出时两者须一致。 | 分别派生两种量。关系行、区间或数量不一致时拒绝。 |
| 二者皆无 | 要求固定范围、已认证的继承终点或显式终止合同。 | 要求相同的分帧归属及无歧义的后续动作。 |

**起点与范围。** 首个测量位可在整个共享头部之后。单凭长度位的终点无法确定该起点。具名字段长度排除未明确纳入的兄弟项。外层长度与内层计数并存时，从内层实际返回处继续。处理完声明的后缀再检查外层精确消费。显式缺失的前缀不读写。存在的零值仍消费前缀。

**依赖顺序。** 解码在选择位宽和取得边界前读取可用判别字段。主体内的判别字段可在安全区域建立后细化检查。编码先从值证据选择形状再测量。派生标量不能成为自身形状的唯一依据。未知位宽、循环依赖和相互竞争的终点交由[加载](compilation-design.zh-CN.md#ld-extent)处理。进展与后缀保持见[组合不变量](semantic-contracts.zh-CN.md#extent-invariant)。

**接收例外。** 上表描述正常完成。显式终止规则可在达到逻辑上限时停止并跳到已认证的所属终点。独立尾部规则可在已知主体完整后忽略已确认的多余内容。两者均须声明触发条件、作用域、可观察结果及开销。均不允许任意错误后重试。

<a id="tail-action"></a>
### 6.7 条件尾部与余量 · 提案

Encode 按值和上下文选择允许的存在组合，计量各选中段并在写入前核对所属长度。不发送仅接收允许的多余字节。Decode 先独立确定子项终点，再使用可用选择器和已认证的局部余量。缺席锚点宽度为零。选中的零宽字段仍绑定值。不得扫描貌似合理的字节猜测可选边界。

| 声明的接收动作 | 结果 |
|---|---|
| 精确完成 | 要求恰好抵达本层终点。 |
| 忽略局部余量 | 保留完整已知部分，仅记录末尾余量，从本层终点继续。 |
| 丢弃已定界实例 | 该实例不导出值，按[接收合同](semantic-contracts.zh-CN.md#receive-policy)从已认证的实例终点继续。 |
| 达到逻辑上限后停止 | 保留授权投影，仅推进到指定外层终点。 |

局部余量策略不授权丢弃畸形必需子项、内部空洞或兄弟项。缺少裁决时 Load 阻断该用法。受检读取失败走声明的错误路径。

## 7. CONDITION 与值约束

Condition 决定已声明的条件关系。Constraint 限定允许的值、长度、数量或字段关系。只有线缆布局条件可以决定是否执行字段布局。M/C/O 是协议分类，不等同于谓词。

| 规则 | 合同 |
|---|---|
| Wire Condition | 读取目标之前确定条件；依赖必须可用 |
| Presence Requirement | 明确必要、禁止或等价关系 |
| Constraint | 检查值域及关系，不隐式移动游标 |
| Semantic-only | 保留过程适用性元数据，不引入外部 Context |

<a id="presence-subtype"></a>

**PDU Address · RV-03 · 提案。** 在这个简化值中，SI6LLA 决定是否存在 16 个八位组的 IPv6 链路本地地址。前提是标志已知且该使用位置适用此关系。X.680 视图规定允许的组合。

```asn1
AddressView ::= SEQUENCE {
    si6lla BOOLEAN,
    linkLocal OCTET STRING (SIZE (16)) OPTIONAL
}
ConsistentAddress ::= AddressView (
    WITH COMPONENTS { ..., si6lla (TRUE),  linkLocal PRESENT }
    UNION
    WITH COMPONENTS { ..., si6lla (FALSE), linkLocal ABSENT }
)
```

下图展示相应的线上决策。先检查标志，再读取地址。缺失或未知的标志不能选中缺失分支。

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
  optional bool si6lla = 1 [(BITS) = 1];
  optional bytes ipv6_link_local_address = 2 [(OCTET_STRING).SIZE.FIXED = 16];
}
```

两个 `optional` 字段保留对象存在证据。标志即使为假也必须提供。抽象值中只有地址可以缺失。编码时拒绝标志缺失、存在性矛盾或大小错误。解码时若标志为真，区域只剩 15 个八位组，则有界读取失败。标志为假时不消费地址。禁止由剩余字节反推标志。

关系只绑定一次。若双向等价成立且标志先可用，加载时可从同一绑定推导布局守卫和值检查。单向蕴含不足以支持这种推导。方向限制仍可拒绝局部一致的组合。片段省略完整 NAS 布局及拟议成员约束选项的描述符。

<a id="match-authoring"></a>

### 7.1 重复值上的声明式约束 · NAS-R05 · 提案

采用[统一约束模型](language-design.zh-CN.md#declarative-constraints)。以下 ASN.1 片段只展示已校验参数中与约束有关的部分。标签仅用于区分示例分支。NAS 参数标识、长度和值编码保持不变。

#### 7.1.1 单条请求描述内的 MFBR · X.680 §§50、51.3、51.8

```asn1
Rate ::= SEQUENCE { unit INTEGER, magnitude INTEGER }
Parameter ::= CHOICE {
    up       [0] Rate,
    down     [1] Rate,
    identity [2] INTEGER,
    other    [3] OCTET STRING
}
Parameters ::= SEQUENCE OF Parameter

UpZero ::= Parameter (WITH COMPONENTS {
    ..., up (WITH COMPONENTS { ..., magnitude (0) }) PRESENT
})
DownZero ::= Parameter (WITH COMPONENTS {
    ..., down (WITH COMPONENTS { ..., magnitude (0) }) PRESENT
})

NoUpZero   ::= Parameters (WITH COMPONENT (ALL EXCEPT UpZero))
NoDownZero ::= Parameters (WITH COMPONENT (ALL EXCEPT DownZero))
RequestParameters ::= Parameters (NoUpZero UNION NoDownZero)
```

将 `RequestParameters` 绑定到每条适用请求描述的参数列表。整张列表中没有零值上行 MFBR，或整张列表中没有零值下行 MFBR，即满足约束。某方向缺失不贡献零值。同一列表内两个方向各有一个零值时，两种顺序均违反约束。若把 `UNION` 移到 `WITH COMPONENT` 内部，每项都能各选一个条件，双零就会漏检。

#### 7.1.2 单个 IE 内跨描述的 EBI · X.680 §51.5 和 X.682 §9

```asn1
FlowDescription ::= SEQUENCE { parameters Parameters }
FlowDescriptions ::= SEQUENCE OF FlowDescription
EbiParameter ::= Parameter (WITH COMPONENTS { ..., identity PRESENT })
EbiOccurrences ::= SEQUENCE (SIZE (0..15)) OF EbiParameter

LimitedFlows ::= FlowDescriptions (CONSTRAINED BY {
    -- Project each identity parameter in this IE once, in order. --
    EbiOccurrences
})
```

`EbiOccurrences` 是类型实参。项目为其绑定一个逻辑序列。从当前 IE 按顺序遍历 `descriptions[*].parameters[*]`。每次出现的 `EbiParameter` 均连同路径保留，相同值也分别计入。对该序列检查声明的类型。直接在 `FlowDescriptions` 上使用 `SIZE` 会统计描述条数。投影无需新增传输字段，也无需实际分配列表。

以下候选 Protobuf 字段展示第二项约束的绑定，沿用现有字段名。投影含义由选项版本确定。此处未修改选项描述符或样例。

```proto
repeated QosFlowDescription qos_flow_descriptions = 1 [
  (SEQUENCE_OF).CONSTRAINED_BY = {
    projection {
      path: "parameters"
      item { WITH_COMPONENTS { field: "eps_bearer_identity" PRESENT: true } }
    }
    SIZE { RANGE { MIN: 0 MAX: 15 } }
  }
];
```

带选项的字段提供外层重复步骤。每个 `path` 项只写相对于当前元素类型的一个字段名。`item` 子类型只选择投影中计入的出现项。原列表仍允许其他分支。加载时将这些名字解析为 `#1[*].#5[*]` 和分支 `#9`。名字或类型错误时拒绝准入。字符串不含可执行语法。

两项约束均检查拟发送项或接收后生效的项。方向与违规处置分别绑定。局部通过仍无法确定整个 UE 是否满足上限。见[语义](semantic-contracts.zh-CN.md#match-count)、[加载](compilation-design.zh-CN.md#ld-m)和 [NAS 案例](../../validation/nas/nas-schema-mapping.zh-CN.md#flow-cases)。

<a id="presence-encoding"></a>
### 7.2 条件控制的对象 · 提案

在活动出现位置应用[分方向契约](semantic-contracts.zh-CN.md#presence-contract)。选择器可以选中空列表。计数为零不撤销该选择。带标签项先有物理观测，后有有效处置。只有后者授权后才能测试值。发送蕴含与接收静态诊断分别声明。即使两个值字段共同依赖同一字节，也只作一次消费决定。

<a id="joint-encoding"></a>
### 7.3 计数、范围与后继字段 · 提案

令 b 为进入列表的游标，e 为外层上界，n 为元素计数。每个元素归还已核验且不超过 e 的终点。完成 n 次后游标 c 满足 b ≤ c ≤ e。若 n 为零，则 c = b。读取余区前检查 e − c 是否符合允许的后续形状。要求 c = e 需先证明没有后缀。末字节即使承载多个值，也只占一个字节。见[位置契约](semantic-contracts.zh-CN.md#joint-contract)。

<a id="extent-encoding"></a>
### 7.4 容量与整除 · 提案

令 r 为余量，s 为后续必需空间的已证下界，m 为相同单位的正元素最小宽度。先检查 r ≥ s，再做减法。计数 n 能放入的必要条件为 n ≤ floor((r − s) / m)。多个列表只预留一次共同后缀，检查已选最小占用之和。各列表不能分别使用整个父区作为分配依据。

严格耗尽时固定步长须整除精确元素区域。零值单独核对基数。计数列表允许零宽元素时用计数证明终止。余区循环要求正进展。接收规则即使允许忽略后缀，也需要后缀起点的证据。见[编译设计](compilation-design.zh-CN.md#ld-extent)。

<a id="rebuild-encoding"></a>
### 7.5 推导需要测量范围 · 提案

有界记录含指示字段、大小为 p 的载荷和大小为 t 的尾区。具名测量得到 p，余区测量得到 p + t。在同一单位下，两者相等当且仅当 t 为零。替换为余区前逐个使用位置证明这一点。即使相等，也要保持读取上限与错误位置。若 p = 2 且 t = 8，2 和 10 都能放进一个八位组。单凭宽度检查无法区分两种测量。

解码在读取载荷前确定授权终点。编码先独立测量指定值，再核对指示字段。列表分别保留可表示计数、允许基数及线缆变换。去除绑定前进行[展开检查](compilation-design.zh-CN.md#ld-rebuild)。

<a id="syntax-encoding"></a>
### 7.6 值形状与外框分离 · 提案

[字段提案](language-design.zh-CN.md#syntax-author)中 min_octets 与 max_octets 仅限定值区。lo 与 hi 保留原单位下的字段限制。at、msb、bits 分别表示起始八位组、高位及宽度。独立给出的 value_bits 须保留。下表属于 [NAS 实例](../../validation/nas/nas-schema-mapping.zh-CN.md#syntax-pb)。

| 格式 | 类别 | 标识位数 | 长度八位组数 |
|---|---:|---:|---:|
| V，四位 | 1 | — | 0 |
| V，其他 | 3 | — | 0 |
| TV4 | 1 | 4 | 0 |
| TV | 3 | 8 | 0 |
| LV / TLV | 4 | — / 8 | 1 |
| LV_E / TLV_E | 6 | — / 8 | 2 |

TV4 展开为 TV。类别 1 同时给出四位值宽。HEADER 与 SPARE 不带长度标注。其他情形生成对应宽度，零宽时写 NONE，除非 omit_li 要求保留标注缺席。这里仅允许省略零宽标注。本投影中带外框的必选字段默认采用必选 IE 角色，其余带外框字段默认采用可选 IE 角色。显式保留头部与备用角色。查表本身不授权消费下一八位组。

<a id="inherit-encoding"></a>
### 7.7 继承值区边界 · 提案

先应用值八位组默认值，再加所选外框。标签会改变总长度。共享半字节使用已授权的载体，不能因为另一个组件也出现就重复扣除一个完整八位组。保留原位置、掩码及扣费归属。头部模板不产生独立线缆事件。

只在父边界内解码长度。进入子项前按原顺序核对选定边界与可用余区。编码独立测量实际子项。缩窄长度前检查可表示性，不得截断输入以适配。若来源对单字节长度允许 256，则保留冲突。不得由此追加读取一个长度字节。见 [NAS 案例](../../validation/nas/nas-schema-mapping.zh-CN.md#inherit-nas)。

<a id="bit-encoding"></a>
### 7.8 锚点及分配方向 · 提案

令 o 为活动区域内从一开始的八位组号，m 为从低位起数且从一开始的最高有效位号，w 为正位宽。定义 s = 8(o−1) + 8−m。字段占用 [s,s+w)。从 m 读至 1，后续八位组从 8 读至 1。最后一个八位组为 ceil((s+w)/8)。算术须检查溢出。保留活动区域和实际父边界。相对尾区使用独立基点。未启用分配的记录中，省略八位组不提供基点。

从八位组 1 开始，初始有八个空位。显式锚点覆盖预测，并用实际结束位置更新后继坐标。检查位置前先保留固定位掩码。不得隐式跳过空洞。遇到预测碰撞、位置越界或缺少必需锚点时拒绝。

* HIGH 使用下一个流偏移，初始为零。字段结束后偏移为 s+w。
* LOW 使用下一个八位组及其中已分配的低位数 u。初始 u = 0。仅在 m ≤ 8 时采用预测 m = u+w。单八位组字段结束后令 u = m。当 m = 8 时进入下一八位组并清零 u。显式跨界后停止预测，直到遇见下一个锚点。
* 仅按声明分配一次。可选值缺席不能移动后继槽位。运行时另行检查载体可用性。一个载体中的两个不相交掩码只合并各自获准的位。共享物理获取只扣费一次。保持每个逻辑事件及原有优先级。

[准入](compilation-design.zh-CN.md#ld-bit) · [实际载体](../../validation/nas/nas-schema-mapping.zh-CN.md#bit-carriers)

<a id="scalar-encoding"></a>
### 7.9 单位与参数名 · 提案

分别解析[值约束](type-system.zh-CN.md#scalar-types)和线缆区间。设计记法 `BITS(n)` 展开为公共定义中的 `bits: n`。固定锚点取 `start = 8 × (at − 1) + (8 − msb)`。半开区间的终点为 `start + bits`。按[§7.8](#bit-encoding)检查算术、掩码、活动父区及分配方向。跨度不授权扩张父区。

IE 使用位置的 `min_octets max_octets` 限制扣除 T 与 L 后的值区。`value_bits` 作用于外层值。`length` 绑定长度派生，`width` 指向长度字段位宽规则，`bits` 描述物理跨度。长度规则可以改变实际适用的位宽。`omit_li` 只抑制注解。`count` 绑定计数关系，`counted_by` 标识同级计数器。SIZE 无法推导计数变换、停止条件或被忽略尝试的成本。

仅固定、对齐、直接占满且无变换的八位组切片可将值大小 n 等同于位宽 8n。换算前检查乘积。[S 实验](../../validation/nas/nas-schema-mapping.zh-CN.md#scalar-nas)只验证坐标换算。短尾、填充、委托与 CHOICE 窗口保持显式。

<a id="rel-encoding"></a>
### 7.10 结构化关联保持被测区域 · 提案

[V](language-design.zh-CN.md#rel-author) 省略关联时保留被引规则的完整含义。选择分支前解析所属实例、方向与有效判别值。长度可测量后续八位组、具名字段或常量。保留宽度选择、基点、包含策略及活动父区。校验可表示性和加法溢出。存在派生规则时仍保留值来源覆盖。

计数选择已编码列表或常量。备选列表可能属于另一所有者。计数前须解析其受守卫约束的使用路径。分别保留计数界限、变换、最小进展及停止依据。Decode 在当前终点内逐次授权读取。Encode 测量活动输入并校验调用者给出的计数。保持失败顺序和扣费调度。计数器的解析不授予额外字节。

<a id="field-wire"></a>
### 7.11 外部值域的消费边界 · 提案

[绑定](language-design.zh-CN.md#field-author)决定值域归属。当前位置和经授权的终点限定可用区间。先确定固定宽度、明确长度或唯一剩余区域，再允许委托。共享域中的成员各自按掩码消费。覆盖整个记录的宽度只核算一次。值位宽小于载体宽度时保留独立的备用位规则。

Decode 对每项先检查父区与剩余预算，再消费并验证进展。未知边界不能吞掉后继字段。Encode 在活动路径内先独立测量成员数和输出跨度，核对显式计数、变换、别名和短尾。没有可执行边界时按支持域拒绝。仅解码存储不产生编码字节。

<a id="keys-wire"></a>
### 7.12 计数器后的顺序与别名 · 提案

在[版本化模块](language-design.zh-CN.md#keys-author)中，仅当列表紧随同一所有者的条件计数器、计数器显式给出正顺序 n、唯一 COUNT 目标和重复步骤指向同一个配对时，才允许省略原有顺序覆盖。校验作用域和守卫，检查 n + 1 可表示且没有冲突。迁移时须与原顺序一致。没有锚点时沿用原有顺序规则。证据冲突则拒绝。字段编号和选择分支数均不能代替锚点。

关闭别名只取消同级计数字段名的投影。计数约束、活动区间与终止条件保留。解码先验证父区、计数及每步进展。编码独立测量实际活动列表并核对给定计数。仅解码存储不参与写入。外层值位数与成员掩码分别计量，不能重复扣费。

<a id="rg-wire"></a>
### 7.13 空列表、计数与接收处置 · 提案

[激活](semantic-contracts.zh-CN.md#rg-contract)后先取得合法边界。区分线缆计数、逻辑条数、实际读取量和接收保留量。先按分支解释计数码。按规范忽略余部也须受已验证的父边界限制。跳过的字节仍计入资源消耗。禁止用截取后的个数重写原始线值。

保留可选父消息的 presence。编码在提交前分别测量缺席、显式空值和非空序列。空值仍有相应头或指示位。接收端不能因列表为空就自动忽略整个 IE。业务存储和定时器操作留在协议过程层。见 [34 项判定](../../validation/nas/nas-schema-mapping.zh-CN.md#rg-size)。

<a id="rp-wire"></a>
### 7.14 元素进展与外部边界 · 提案

先验证所属区间并解释计数或终止标记。区分计数值与元素个数。计数只界定迭代次数。每个变长元素仍需独立边界。以容器结束为终点的循环要求每次成功迭代都推进线缆游标。无载荷分支可以依靠元素头实现进展。

对于有独立边界的未知项，按合同跳过指定区域并计费。若只知道父区末尾，不可把剩余全部字节解释成一个未知子项。先验证可用字节，再做受检乘加与范围检查。失败时保持既有的错误优先级与提交原子性。

<a id="cu-wire"></a>
### 7.15 选择头、单值和尾部 · 提案

先读取或复用选择头。将掩码提取的键与原始八位组分开保存。独立长度 L 确定本项终点 e。设载荷起点为 p，可用量为 `e − p`。单值消耗 0，定宽值消耗 w 时先要求 `w ≤ e − p`。短值不能借用下一项。已成功的值至 e 之间只有显式 IgnoreSuffix 才可忽略。备用整项需要单独的处置授权。无独立终点时不得跳过。发送时只测量选中值与获准的发送内容。见[合同](semantic-contracts.zh-CN.md#cu-contract)。

<a id="jr-wire"></a>
### 7.16 方向、共享八位组与局部边界 · 提案

先确定父区域、命名空间和消息方向。父项未激活或列表已结束时，禁止用后继字段补出选择器。共享八位组只读取一次。每个分量按声明的掩码和位序提取。联合键的分量顺序固定。保留未参与选择的位供邻接字段与诊断使用。

若键决定长度宽度，先解析键和方向，再读取长度。设剩余可用空间为 R。先验证头宽 h 不超过 R，再验证 `L ≤ R − h`。在独立项末端内解释载荷。检查项计数、每项进展和父末端。忽略时只能越过已证实的区域。没有独立项边界时向上返回诊断。禁止扫描猜测下一项。

发送时先求各位片约束的共同解，再写一次共享头。相同位上的冲突、键与成员不符、长度溢出均在输出提交前失败。见[实例](../../validation/nas/nas-schema-mapping.zh-CN.md#jr-nas)。

<a id="ot-wire"></a>
### 7.17 开放项的独立定界 · 提案

区分三种证据。完整共享头可固定整项宽度。长度字段可在校验后给出项末端。仅有父末端时只能界定整个父区域。对第三种情况，不得将剩余字节当作未知子项的值。

先按命名空间解释首字节，再选择宽度、校验长度及[处置](semantic-contracts.zh-CN.md#ot-contract)。保留与未知的诊断可以先记录。不得因已有处置而跳过边界检查。计数列表按原始项数推进。丢弃一项不增加待解项数。截断时不消费后继区域。

<a id="oc-wire"></a>
### 7.18 空分支之后的尾部 · 提案

逻辑块结束事件可来自已消费的成员，也可来自证实无成员的选择。两条路径恰好触发一次尾部处理。前提是父级有效、选择已决、计数一致，且边界独立成立。长度先限定当前元素。禁止借用下一个元素补齐尾部。

按连续前缀读取可选段。后段存在蕴含前段存在。发送按显式存在性测量。保留显式零值。必要条件只限制允许出现的域。若剩余长度不能唯一确定前缀，必须提供额外证据。见[操作 6](../../validation/nas/nas-schema-mapping.zh-CN.md#oc-qos)。

<a id="ub-wire"></a>
### 7.19 相对坐标与后继位置 · 提案

沿用[逻辑块结束](#oc-wire)。连续前缀规则只适用于有该约束的段。独立存在位允许跳过前段而保留后段。段内坐标从实际段起点计算。明确给出顺序标量的线缆宽度。值域上限不能证明宽度。共享八位组的每一位均须有字段、常量或备用位依据。委托与嵌套结构分别证明实际消耗。

<a id="pe-wire"></a>
### 7.20 顺序与区域 · 提案

长度字段通常量度八位组。COUNT 量度元素。SIZE 约束所属类型的单位。先验证长度包含范围、偏置、对齐与父区域上限。通过固定步长从字节数推导个数时，必须整除。变长元素逐项验证。每层保存自己的结束位置。

前一字段缺失时直接到达下一守卫。独立定界的子区域若允许尾部扩展，仅在该区域内跳过。越过父边界的长度不能用忽略来修复。见[接收投影](semantic-contracts.zh-CN.md#pe-contract)。

<a id="es-wire"></a>
### 7.21 隐式遍历的线缆证据 · 提案

[生成顺序](language-design.zh-CN.md#es-author)只解决先后关系。长度值、长度字段的物理宽度和长度覆盖的区域分别求解。位切片中的长度值可以约束后继，不一定占用独立字节。仅在没有动态宽度选择且整字节宽度已知时复用声明宽度。

外部判别键、共享载体和独立类型字节是不同来源。前瞻先检查读取宽度，再比较当前方向允许的键。结束一个列表时将候选头完整留给后继。未知键的跳过需要独立长度。
