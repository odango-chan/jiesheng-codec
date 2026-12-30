# 类型体系

定义八种核心类型的候选对象语义、线上语义与组合合同。正反例为预期判定，尚未执行 Codec 验证。定义尚未冻结。

## 1. 基础类型：存在性与位串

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

<a id="value-presence"></a>

### 1.1 RV-01 · 适配器边界的存在性证据 · 提案

Load 时固定[角色](language-design.zh-CN.md#value-authoring)和具体输入表示。应用字段条件前区分以下观察。

| 表示 | 可用证据 | 准入条件 |
|---|---|---|
| 隐式标量 | 只有值，包括默认值 | 允许全定义值或 `OutputOnly`。若要求赋值记录或可省略的断言则拒绝。 |
| 显式标量或消息 | 存在位和值 | 先读取存在位。`Present(0)`、`Present(false)`、空字节串及空消息均与缺失有别。 |
| 真实 oneof | 未设置或活动分支及载荷 | 默认载荷仍保留分支。proto3 optional 的合成 oneof 只提供存在性。 |
| repeated | 有序序列，可以为空 | 若缺失与选中空列表不同，须用外层分支或包装消息区分。 |
| 类型化字段映射 | 键成员关系及类型化值 | 先检查键是否存在再取值。构造映射前拒绝重复逻辑键。空值不能隐式转换成缺失或零。 |

必需的全定义标量始终提供其值，仍须检查值域。要求显式存在的字段缺失时 Encode 失败。禁带字段即使提交零也会失败。若非活动存储仍可见，绑定必须规定如何屏蔽或拒绝，同时保留所有必需区别。

## 2. 基础类型：枚举与整数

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

<a id="asn1-values"></a>

### 2.1 命名值、子类型与逻辑位 · 提案

按 [Language 原则](language-design.zh-CN.md#asn1-principle)检查下列 X.680 示例。整数示例描述操作码。位名称为示意。

```asn1
OperationCode ::= INTEGER { create(1), delete(2) } (0..7)
NormalOperation ::= OperationCode (1..6)
ChangeOperation ::= NormalOperation (3..6)
NormalByExclusion ::= OperationCode (ALL EXCEPT (0 UNION 7))
ChangeByIntersection ::= OperationCode ((1..6) INTERSECTION (3..7))
ChangeByExclusion ::= NormalOperation (ALL EXCEPT (1 UNION 2))
Flags ::= BIT STRING { first(0), third(2) } (SIZE (3))
```

- X.680 §19。名称描述 1 和 2。值 3 仍属于 `OperationCode`。只列两个成员的封闭 `ENUMERATED` 会丢失该值。枚举成员的线上码值仍须显式映射。
- X.680 §§50–51。在 0–7 上，两种正常操作定义一致。优先采用简单区间。正常域与 3–7 取交集得到 3–6。从正常域排除 1 和 2 得到相同结果。保留值 0 和 7 仍可表示，以便接收分类。正常子类型不能决定其处置。
- X.680 §22。位位置从零开始。未命名的中间位可以置位。对 `010` 保留三个逻辑位并另行处理填充。ASN.1 编码下命名位约定可允许尾零变化。NAS 适配器须保留声明长度。不能仅因有命名位就丢弃备用位。

### 2.2 省略、默认值与显式零 · 提案

| 声明 | 省略 | 显式零 |
| --- | --- | --- |
| `x INTEGER OPTIONAL` | 成员无值 | 存在且值为 0 |
| `x INTEGER DEFAULT 0` | 抽象值为 0 | 同一抽象值 0 |
| 根部必选成员 `x INTEGER (0)` | 无效 | 满足单值约束 |

观测存在性和派生值遵循[适配合同](#value-presence)。Protobuf 读取结果为 0 不能决定采用上述哪个合同。显式给出 0 的待核验长度仍是断言。未提供断言时无需检查相等。

<a id="bit-types"></a>
### 2.3 位宽依据 · 提案

只有 Profile 将假和真映射到两个单比特码时，Boolean 才可默认占一位。要求已有线缆绑定或经过检查的静态分配上下文。单凭宿主布尔类型无法建立此规则。其他编码保留显式映射，包括多比特指示量。当存在性可观察时，可选布尔字段的缺席与存在且为假仍须区分。

若非负码采用恒等映射，最大已分配码为 h，则 max(1, bit_length(h)) 是下界。保留编号、未映射码、域内空洞、未来扩展和载体填充均需单独处理。宿主枚举保留号和受限发送域都不能确定接收位宽。须显式给出位宽或另行论证固定载体。见[枚举审计](../../validation/nas/nas-schema-mapping.zh-CN.md#bit-enums)。

<a id="scalar-types"></a>
### 2.4 公共标量与受约束值 · 提案

分开定义值集合、宿主表示与线缆跨度。按 ITU-T X.680 (02/2021) §51.5.2–4，SIZE 对 BIT STRING 数位，对 OCTET STRING 数八位组，对字符类型数字符，对 SEQUENCE OF 或 SET OF 数成员。INTEGER 使用值约束。`INTEGER (0..7)` 可放进 3 位，也能占整个八位组。Boolean 有两个值。其单比特默认值要求[线缆证据](#bit-types)。

先解析类型和计量对象，再展开 `lo hi`。无符号整数限制数值。已确认为八位组串时限制八位组数。Profile 确认单位前保留原界限。仅凭 bytes 载体无法区分位串、紧排数字或原始八位组。拒绝单位未知、负大小、区间倒置、交集为空或端点不可表示。区分缺席、存在但为空以及数值零。大小为零可以合法，零位读取仍可无效。

保留原生 PB 访问方式和现有枚举类。包装会引入嵌套存在性并改变生成 API。未知码和保留码须保留到 Profile 作出处置。见[推荐声明](language-design.zh-CN.md#scalar-author)及[单位对照](../../validation/nas/nas-schema-mapping.zh-CN.md#scalar-tests)。

<a id="field-types"></a>
### 2.5 开放类型与列表下界 · 提案

[X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) 第 14.2 节中的类型字段可由信息对象集提供实际类型。[X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 第 3.4.1 节的组件关系可将当前实例的键关联到该行。静态外部值域引用只给出一个绑定。仅在选择键可用、行唯一、载荷类型确定且边界独立成立时，才按开放类型解释。缺少内层类型时，只能按已授权策略保存有界原始值，不能推断外部合法性。

按 [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 第 26 和 51.5 节，`SEQUENCE SIZE (1..MAX) OF T` 限制活动列表的成员数。类型约束与使用位置约束取交集。元素类型 T 自身的 SIZE 只约束单个元素。缺席、空列表、零长度元素分别判定。若宿主表示合并了前两者，须另有存在性证据或拒绝依赖该区别的映射。类型级来源默认值与 ASN.1 组件 DEFAULT 分开。

<a id="keys-types"></a>
### 2.6 键的类型与约束单位 · 提案

按 [X.681 §14.2](https://www.itu.int/rec/T-REC-X.681-202102-I/en) 和 [X.682 §10.7](https://www.itu.int/rec/T-REC-X.682-202102-I/en)，用信息对象集的关联表解释规则键。行包含原始 ID、种类、载荷合同或布局目标及就绪性。静态键选择一行。动态开放类型还需当前实例的选择器、唯一适用类型及授权区域。枚举号不进入 NAS 线缆。来源属于使用位置。绑定缺失、来源缺失和未知载荷是三种不同状态。

依据 [X.680 §51.5.4](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 和[列表约束](#field-types)，先确定父类型及大小单位。活动列表用元素数。设类型区间为 [a,b]，位置区间为 [p,q]。结果为 [max(a,p),min(b,q)]。下限大于上限时拒绝。未给上限时保留父上限。显式零与未写分开。试验只验证必需列表的旧标志映射。不得将该标志用于推断字节长度、计数编码、迭代终止或非活动列表的存在性。

<a id="rg-types"></a>
### 2.7 规则行与关联表 · 提案

按 [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) 建模。信息对象类规定 `&id UNIQUE`、类别、正文类型、状态与目标。对象集给出版本内的行。`&id UNIQUE` 是概念缩写。按 [X.682 §10](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 的组件关系约束思路，判别值和依赖值必须由同一适用行支持。

静态规则引用在加载时解析。动态开放类型另需实例选择值、已定界的内容和未知值策略。类型关联不能从字节载体或名称相似度推出。关系索引和发布角色属于项目设计。按 [X.680 §51.5.4](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 对 `SEQUENCE OF` 数元素，对八位组串数字节。无项、有一项但内容为空、父项缺席是不同情况。

<a id="rp-types"></a>
### 2.8 容器与选择域 · 提案

按 [X.680 §51.5.4](https://www.itu.int/rec/T-REC-X.680-202102-I/en)，`SEQUENCE OF` 的大小单位为元素。分开记录原始项数、解码保留项数、线缆字节数和过程动作。丢弃全部条目不能自动产生清除动作。

已定义的无载荷值可在语义层表示为单位值。它不引入新的公共类型或额外字节。选择表必须将其与无匹配、缺席和未完成合同分开。外部结构的宽度函数须说明是否包括选择头。

<a id="cu-types"></a>
### 2.9 单值和键 · 提案

[X.680 `3.8.51、24](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 的 NULL 只有一个值。用它描述[单值行](semantic-contracts.zh-CN.md#cu-contract)的载荷值域。两个同域分支仍由行和原始键区分。线上占用由编码规则决定。公共类型集保持不变。空消息需另证无隐藏固定区、委托和尾载荷。空串仍是有载荷类型的一个值。

<a id="jr-types"></a>
### 2.10 选择的证据类型 · 提案

保留原始键、接收解释键和公开成员三种信息。原始键包含有序位片和所属实例。解释键仅在声明的接收域内有效。公开成员可能对应多个原始键。成员类型相同也不能合并键。

父项未激活、已选无载荷、接收忽略、保留、缺少支持分别建模。只有前两种可以按声明省略子值。忽略的对象不进入有效值。保留是码点分类，处置还依赖所在区域。缺少支持保留能力诊断。见[联合合同](semantic-contracts.zh-CN.md#jr-contract)。

<a id="ot-types"></a>
### 2.11 开放类型的载体 · 提案

[对象集](language-design.zh-CN.md#ot-author)中的类型字段在键确定后给出值类型。已知分支继续使用静态成员。未识别的有界内容仅在声明允许时进入原始载体。该载体保存命名空间、原始键和有界字节。公开成员的存在本身不授予编码权限。不能以未设置的 oneof 区分保留、忽略和合法无载荷。

<a id="oc-types"></a>
### 2.12 成员类型与处置正交 · 提案

[对象集](language-design.zh-CN.md#oc-author) 将协议键关联到成员。载荷可以是类型值、已选中的零字节值或明确无成员。前两者有成员身份。无成员仍须有合法键和父级证据。忽略属于接收动作。未知、保留、备用、必须理解属于分类。诊断用原始片段单独保存。回退字段存在不能赋予发送权。

<a id="ub-types"></a>
### 2.13 载荷类型与协议角色 · 提案

[对象行](language-design.zh-CN.md#ub-author) 以用途区分相同类型的实例。相同类型可用于本地与远端、上行与下行，或不同速率角色。反向编码至少需要成员身份及其有效作用域。只有对类型的全部合法使用证明角色、方向和键都相同，才允许类型级默认值。当前只有一个使用位置不能证明这一点。

<a id="pe-types"></a>
### 2.14 存在性、基数与保留量 · 提案

[单一顺序](language-design.zh-CN.md#pe-author)保留字段角色。可选的 `SEQUENCE OF` 可在存在时要求 `SIZE(1)`。缺失和显式空列表是不同状态。接收保留上限不约束原始扫描长度。用所属键和本次实例界定保留范围。不要由整数值域推断线缆宽度。

<a id="es-types"></a>
### 2.15 结构类型和入口角色 · 提案

同一类型可以作为 IE 的值、嵌套结构或重复元素。结构相同不保证区域或委托相同。区分独立入口、内联解释、整体值和外部委托。沿类型引用复用结构。使用位置只补充不可推导的角色或边界。列表的 SIZE 只限制元素数。参见[编译](compilation-design.zh-CN.md#es-load)。

## 3. 组合类型

| 类型 | 执行规则 | Load 检查 |
|---|---|---|
| SEQUENCE | 按声明顺序执行有序成员；条件为真才消费对应字段 | 依赖在使用前可用，边界可确定 |
| SEQUENCE_OF | 按显式 Count 或局部结束边界重复执行元素 | 终止条件唯一明确；无计数循环必须保证消费进度 |
| CHOICE | 在局部边界内读取选择器，执行唯一匹配分支 | CASE 唯一、可表示，选择器可用，消费归属明确 |

SEQUENCE 的声明顺序不由 Protobuf 字段编号决定。NAS 可选带标签 IE 的分派顺序由 NAS Profile 定义，不强制使用声明顺序。条件未解析不得视为 false。子结构不得越过父边界。

SEQUENCE_OF 的 SIZE 约束基数，不生成 Count 字段。前缀、已有事实、常量或有界终点可确定重复终止。区分选中的空集合和缺失的分支。允许零时不执行子项。下限为正时即使计数字段能表示零，也排除零。Count 在当前边界内控制完成的项数。区域所有者负责检查最终余量。零宽项要求有界计数递减。耗尽循环要求正进展。见[§4.7.2](semantic-contracts.zh-CN.md#count-domain)。

[有界匹配计数](semantic-contracts.zh-CN.md#match-count) 是检查内部的自然数，取值范围 [0,k]。它没有线上字段或对象槽位。输入是有序的类型化出现序列。不同物理路径上的相同值仍是不同出现。选择分支只允许访问该分支的载荷。

CHOICE 值恰有一个活动分支。Selector 产生一个类型化键，可由多个分量组成。每个分量有自己的域和来源。数值相同时仍保留位宽和格式。共享视图向唯一的物理所有者借用位。父节点可消费后出借视图，也可仅前瞻并由分支消费。独立前缀有自己的消费者。Encode 检查完整键与对象是否一致。授权跳过不产生 oneof 成员。见[§4.5](semantic-contracts.zh-CN.md#choice-key)。

[对象集绑定](language-design.zh-CN.md#object-sets)保留三项区别。同一类型可出现在两个成员中。同一成员可对应两个选择码。选中的空成员是一个值，未设置的联合没有选中成员。按所属实例内的描述符身份解析成员。不同码值含义不同时，为编码保留类型化码值证据。

| 候选测试向量 | 预期 |
|---|---|
| SEQUENCE：字段编号 10、2，值 A、B，各4 bits | AB，按声明顺序 |
| Count=0，空列表 | 合法（SIZE 允许时） |
| Count=2，只有一个完整元素 | Decode 拒绝 |
| `Checked` 计数断言为 1，实际发送两项 | Encode 拒绝不一致。只读计数不提供断言。 |
| 有界列表元素不消费任何位 | Load 拒绝无进度循环 |
| CHOICE 前瞻低3位=1，分支 CASE=1 | 选择分支，实际消费一次 |
| 对象 CASE=2，显式选择器=1 | Encode 拒绝 |
| 未知 CASE 且无可确定边界 | 不允许猜测分支宽度 |

以上为候选执行合同，不是运行时验证结果。至此八种核心类型均有首轮语义细化；下一步核对 Option 声明与合同是否一致，并统一 NAS Profile。不得据此宣称全量 NAS 表达能力已经证明。

## 4. 公共类型库

公共库属于作者复用层，不增加基础构造器。Bit1–Bit8 候选定义见 [bits.proto](../generic-codec/fixtures/layered/common/bits.proto)。作者可定义任意受支持宽度，不要求使用预制类型。

| 类型 | 抽象语义 | 示例 |
|---|---|---|
| Boolean | 布尔值 | true |
| Bit3 | 三位位串 | 101 |
| UInt3 | 无符号整数 | 5 |
| Octets16 | 固定八位组串 | 16 octets |
| Spare4 | 协议备用位 | NAS Profile 定义 |

固定 BIT STRING 候选对象表示：N 个逻辑位使用 ceil(N/8) 个 bytes，按 MSB-first 左对齐，末字节未使用低位必须为零。Bit3 的 101 表示为 A0，而非 05。线上仅写入三个逻辑位，不写对象填充。拒绝错误对象长度或非零填充。可变长度位串需要独立逻辑长度，不能由 bytes 长度推断。此为待评审的对象合同；CI 仅检查声明，不执行编解码。

## 5. 声明验证与覆盖

[CI 52438361936](https://github.com/odango-chan/jiesheng-codec/actions/runs/52438361936) 验证 Bit1–Bit8；[CI 52438483582](https://github.com/odango-chan/jiesheng-codec/actions/runs/52438483582) 验证八种核心类型的统一 [实例](../generic-codec/fixtures/layered/nas/core_examples.proto)。两次均通过编译与 Descriptor 检查，不代表运行时正确性。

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

## 6. Option 一致性审查

以当前 [options.proto](../generic-codec/fixtures/layered/core/options.proto) 为依据，逐项对照 第 1–3 节。CI 通过仅证明已有声明可编译，不证明待补合同可表达。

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
5. 对 CHOICE 检查分量可用性、CASE 域、每段唯一消费者及每个活动位的唯一写入者。
6. BITS、WIRE_VALUE、CASE 的显式零与缺失通过 Descriptor 存在性区分；宽度零非法。END=false 与 SEQUENCE=false 不作为有效启用声明。

这些缺口与 NAS 实例并行跟踪。按[样例审查](language-design.zh-CN.md#asn1-audit)核对声明版本。新增正反例编译检查仍待完成。

## 7. 证明义务索引

| 类型 | 义务 |
|---|---|
| BOOLEAN | T-Bool：存在性与值映射 |
| INTEGER | T-Int：编码域、值域、映射 |
| ENUMERATED | T-Enum：显式映射与未知值 |
| BIT_STRING | T-Bits：逻辑位数及填充 |
| OCTET_STRING | T-Octets：长度与边界 |
| SEQUENCE | T-Seq：顺序、条件及边界组合 |
| SEQUENCE_OF | T-List：计数、终止与进度 |
| CHOICE | T-Choice：唯一选择与消费归属 |

证明义务尚未完成。NAS 表达充分性还需要独立协议映射及收发语义等价性证据。
