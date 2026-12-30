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

## 3. 组合类型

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
5. CHOICE 区分字段引用、独立前缀与有界前瞻；明确消费归属，避免重复声明 CASE。
6. BITS、WIRE_VALUE、CASE 的显式零与缺失通过 Descriptor 存在性区分；宽度零非法。END=false 与 SEQUENCE=false 不作为有效启用声明。

当前审查发现的是表达缺口，不是已证实的 Codec 缺陷。先完成候选 Option 修订与正反例 CI，再进入 NAS Profile；不修改生产代码或冻结定义。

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

<a id="length-domain"></a>
### 单位与可达长度（S，提案）

约束筛选抽象值。编码规则把选定的值映射为占用的位。使用位置绑定外层格式和所在区域。三种输入分别保留。

| ASN.1 构造 | 编码前已知信息 | 确定线缆长度所需的附加证据 |
| --- | --- | --- |
| BOOLEAN、INTEGER 范围、ENUMERATED | 取值和备选项 | 表示、映射和字段宽度 |
| BIT STRING、OCTET STRING | SIZE 按位或八位组计 | 对齐、填充和共享 |
| SEQUENCE OF | SIZE 按元素计 | 计数映射、推进和元素长度 |
| SEQUENCE | 组件与存在性 | 顺序、保护条件、共享位与扩展边界 |
| CHOICE | 选定一个分支 | 选择器归属与分支封装 |

范围、SIZE 和内部约束依据 X.680（02/2021）§§51.4、51.5.4、51.8。保留 X.682 关系及其支配对象。整数范围 0..255 允许用两个八位组表示。SIZE 为 2 个元素时，若元素分别长 1 和 2 个八位组，总长就是 3。

分方向对可达选择取并集。仅在同一可行选择内对互不重叠的区间求和。例如长度为 1 和 3 的分支不可达 2。区间只能给出安全包络。共享选择器只计一次。缺失和存在但内容为空必须区分。委托或可扩展尾部需要长度合同才能推导精确上限。参见[线缆测量](encoding-rules.zh-CN.md#length-measurement)。

<a id="joint-domain"></a>
### 联合可达性（T，提案）

固定 Profile、方向、使用位置、活动条件与父区域。物理容量只计算可表示的单位数。允许集合还要满足适用条文。可达长度需要包含同级字段和委托值的完整赋值。声称最大值须同时给出上界和取到该上界的成员。见证要注明覆盖封装、外部语法还是完整过程。

记 A(k) 为承载 k 个逻辑项时的可达八位组数集合。独立元素从 A(0) = {0} 开始，每步加上一个允许的元素长度。一个元素表示多项时，按解码后的实际项数推进。每一步保留选择器、剩余预算和共享状态。检查父区域之后才可消去这些状态。例如两个列表共享五个八位组，每项占两个。单独各能放两项，同时各放两项则越界。须保留联合不等式。

仅有长度下界的不透明委托只能给出条件上界，不能提供存在性见证。活动空列表、字段缺失和忽略尾部的观察不同。参见[测量](encoding-rules.zh-CN.md#joint-region)。

<a id="refine-u"></a>
### 使用位置约束与计数投影（U1，提案）

使用位置选取子类型。用 [X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 的 CHOICE 和 WITH COMPONENTS 要求选定分支出现，排除互斥的同级分支。可选子树缺失时，内部计数不活动。存在且 SIZE (0) 的 SEQUENCE OF 是一个值。计数字段和序列长度的单位可能不同。将标识符、所选类型及其约束放在同一 [X.681](https://www.itu.int/rec/T-REC-X.681-202102-I/en) 信息对象中。解析键后应用 [X.682](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 表约束或组件关系。同一作用域的同一个键不能选择两条互斥记录。未知键须有明确策略。

例如两臂分别长 7 和 9，选择第一臂就排除 9。允许两臂时仍排除 8。另一条同样长 9 的分支即使通过长度检查也不可选。这些抽象约束不指定 ASN.1 传输语法。只有其余对象关系能唯一确定使用角色时，才能连角色绑定一起删除。

若区域完全由完整项组成，独立成立的正值长度排除线缆零项。若另有头部、填充、不透明余部，或长度下界本身来自待删 SIZE，推论就不成立。恢复后保留的列表仍可能为空。见[测量](encoding-rules.zh-CN.md#wire-count-u)。
