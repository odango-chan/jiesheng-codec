# 编码规则

本篇定义选择器、计数、长度、边界与条件的编码合同。抽象类型定义见[类型体系](type-system.zh-CN.md)。NAS 示例暂保留作为设计依据，不代表通用规则依赖 NAS。原章节编号暂保留。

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

## 8. 两段有序列表的分方向定界（PROPOSED）

假设父区域终点可信且键类别互斥。单元由键、长度和值组成。在使用位置确定方向。先判定成员归属，再选择长度宽度。仅凭明确成员证据转入第二段。转入后若遇已知第一段键则拒绝。对未分类键，所有剩余解释必须给出相同且有界的外框。若 Profile 允许跳过，保留原始区间，维持当前阶段。否则停止，不提交部分单元。

两段都可能使用单八位组长度。即使值长为零也要消费头部。例如，第二段空值单元后出现第一段键，即使二者长度宽度相同也违反顺序。头部和值各计费一次。范围和处置均确定后才提交局部阶段与游标。参见[语义合同](semantic-contracts.zh-CN.md)。

## 9. 分派后的恢复范围（PROPOSED）

按 §8 定位单元后，查询所选类型和方向的规则。区分四个动作。保留合法值。保留指示并忽略内容。丢弃有界内嵌消息。适用语法错误规则时省略外层可选使用位置。每个动作都要有独立依据。具有跳过规则的不支持键与携带畸形数据的已支持键有不同的处置条件。

忽略内嵌消息后，在同一列表中继续解析下一单元。独立检查该单元。后继畸形可能使暂存的外层值失效。超过父终点的长度不能借用下一使用位置的字节。参见[错误选择](semantic-contracts.zh-CN.md)和[双重错误示例](../../validation/nas/nas-schema-mapping.zh-CN.md#p-q-audit)。

## 10. 嵌套恢复边界（PROPOSED）

假设当前使用位置的外层终点已经独立验证。投影前记录物理存在性和序号。可选子项非法但已定界时，适用规则可允许跳至自身终点。尾段不足以组成子项时，只有显式余段规则允许消费至可信的外层终点。不得向前搜索看似合理的标签。外层终点缺失、预算耗尽或实现缺失均不能利用此许可。

退出时恢复外层命名空间。配置要求首次出现优先时，按物理顺序应用次数限制。此时非法首项仍占用名额。后续重复项不能静默修复它。区分物理存在但投影列表为空的容器和缺失容器。发送域独立复验。参见[接收语义](semantic-contracts.zh-CN.md#ordered-reception)。

<a id="length-measurement"></a>
### 有界值测量（S，提案）

长度字段按指定单位测量指定区域。先由所选格式或互斥选择规则确定宽度，再读取长度。若 b 位无符号整数直接表示八位组数，容量为 2^b − 1。NAS 映射中 LV 和 TLV 使用 8 位，LV-E 和 TLV-E 使用 16 位。零表示零个八位组。V 和 TV 没有这种长度字段。这些限制不确定标签和整个 IE 的长度。

令 R 为读取子头前已核实的剩余八位组数，H 为实际子头开销，S 为仍须保留且互不重叠的后缀最小长度。先检查 H ≤ R 和 S ≤ R − H。内容上界取适用的[值域上限](type-system.zh-CN.md#length-domain)、位置上限、直接容量与 R − H − S 的最小值。余量为负时连空子项也不可行。后缀下界约束完整编码的可行性。接收报错仍遵循规定的读取顺序。

具名测量取指定区间。后续测量取长度之后的选定区域。计入长度自身须有明确规则。先处理常量分支，再推导计量值。转换前检查偏移、整除性和可表示性。先按位合并共享区间，再按八位组对齐。检查子项恰好消耗所属区间或执行获准的恢复。禁止借用兄弟区域。编码在窄化前拒绝超限。解码保留实际声明范围用于诊断。资源耗尽单独报错。

<a id="joint-region"></a>
### 多列表共享区域（T，提案）

设选中分支容量为 R 个八位组。固定字段和所有活动定界字段分别只预留一次。对列表 i，记 kᵢ 为元素个数，mᵢ 为每项保证消耗的八位组下界。最低总消耗 Σ kᵢmᵢ 必须能放入余量。未激活的列表无需支付可选计数和元素长度。下界为零时禁止相除。另证推进性或要求有限计数。保留码映射到项数时，按映射后的项数消费。

发送时在发布前检查选定计数、元素语法和实际总长。接收时使用已声明的终点。保留前 k 项并跳过余部的规则仅在完整读取 k 项后生效，且仅限该独立定界区域。第 k 项畸形时仍需单独处置。即使发送上限相同，也不能把该策略推给其他角色。按选定证据合同保留跳过内容并计入资源。

<a id="wire-count-u"></a>
### 恢复前后的计数（U1，提案）

在终点已核验且记录已选定的条件下，区分原始计数码、逻辑项数、完整线缆项数和保留值数。按所选映射解释计数码。未用码映射到最大值时，编码使用规范码。段数与各段贡献的逻辑项数之和可能不同。共享父预算只能扣减一次。

可选项完成前使用局部游标。若在允许的边界缺失子结构，不读取选择器或计数。读到半个子结构不能退回缺失分支。前缀规则只作用于指定区域。若要求忽略整个 IE，撤销暂存子值，在已核验终点继续。保留合同要求的证据和所有已耗工作量。终点缺失时不可这样恢复。发送方在发布任何字节前检查完整输入。八个短项再加一项仍可能放进八个长项的长度包络，故字节限制无法执行条数配额。
