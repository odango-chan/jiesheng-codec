# RC1 · 从值到位，再从位取值

**提案。** [参数类型](../../../../../tests/fixtures/language/layered/core/options.proto) · [抽象执行 §§3–8](semantic-contracts.zh-CN.md#closure)。偏移从零起，区间左闭右开。大小和位置均为受检的无符号 64 位数。

## 顺序与所有权

每个槽从前项返回位开始。LAYOUT.AT_BIT 断言相对消息入口的位置。无符号前缀和标量默认最高位在前。仅标量可用 LITTLE_ENDIAN 反转整八位组顺序，宽度须为八的倍数。随后 LSB_FIRST 反转各线上八位组或最后短组内的位。接收按逆序还原。字节串即使不对齐也保持顺序。无自动取整。ROOT 和 DISPATCH 按 Exact 耗尽整个输入。完整编码含入口前缀须为整八位组。静态无法对齐的根在 Load 拒绝，动态不对齐值在 Encode 发布前拒绝，尾随输入在 Decode 拒绝。三位根要补五个显式备用位。内部字段可在任意位结束。

首标量的 GROUP_BITS 将相邻无守卫、单值、定宽标量组成恰好指定宽度的组（1–64）。禁止组内嵌组、前缀、依赖和单独外框。按声明顺序划分整个字，含显式备用位。预检整组访问，一次取得或组装，按顺序校验成员。视图读取标量转换前的线上位。PEEK 以偏移 d、宽度 w（1–64）在已证所有者内读 [p+d,p+d+w)，不推进。不得通过后继探测缺席或空正文。

<a id="child-extent"></a>
## 为子项定界

FRAME 选择 FIXED、PREFIX_BITS（1–64）、LENGTH（可用的无符号表达式）或 REST true。UNIT 默认 OCTETS，也可为 BITS。p 为所属前缀之后的起点。长度为 L，单位为 u 位，b = p − INCLUDED_BITS（默认计入零位）。计入段须是同一外框已核验的连续前段。子终点 e = b + L·u，须满足 p ≤ e ≤ 父终点减受保护后缀。REST 改用精确父终点减 RESERVE_BITS（默认 0，仅用于 REST），恰好预留独立确定的后缀。REST 不计前段。先检查再乘减。

发送测量选中子项，加计入位，要求整除且可表示。写一次前缀或校验给出的长度。REST 使用实测正文并检查独立固定的总量。接收先查包含，再进入 [p,e)，要求精确返回，从 e 继续。IGNORE_SUFFIX true 允许在接收完整自定界前段后计费、记录并丢弃余量至 e。禁用于发送或子项失败。无 FRAME 时要求定长、自定界或唯一拥有有界余量。变长串消费其精确分配。repeated 的 FRAME 包整个列表，含自有计数。

DERIVE 用于无符号载体。MEASURE_BITS 或 MEASURE_OCTETS 引用本层单个字段的[分方向跨度](semantic-contracts.zh-CN.md#measure-span)，含字段自有前缀。COUNT 指本层列表物理数。COMPUTE 给类型化表达式。四选一。接收暂存载体，按实际消费校验，过滤列表使用 W。发送先定激活、计数和子大小，再算外长。写出沿用相同选择和跨度，不符即拒绝。派生前缀不得递归决定自身测量。

DELEGATE 在独立定界的单值载荷上引用固定版本接口。Profile 须按[§4.11](semantic-contracts.zh-CN.md#v1-active)绑定值类型、操作、测量、错误、保留、限额和事务保证。只替换本地正文。竞争的本地正文编码或必需合同缺失均拒绝。

## 停止与投影

终止方式恰选一个。COUNT 选 FIXED、无符号 PREFIX_BITS（1–64）或指向可用无符号标量的 FIELD_REF。恰读规定的物理项数后返回下一位。可选 MAP 行同时给 CODE、PHYSICAL、LOGICAL。每码唯一映射，每个可发数对唯一逆码。列表的 LOGICAL 指独立无符号字段，逻辑数另有含义时必填。无 MAP 时码即物理数。FIELD_REF 发送时断言码值。缺行拒绝。物理、逻辑界与投影后 SIZE 分查。

END true 耗尽精确区域。仅 END 可用 FINISH_BELOW_BITS t 处置已授权、非空且短于 t 的残尾，0 < t ≤ 已证最小项宽。记录并计费，不产生项。MARKER 要求 WIDTH 1–64、可容纳的 VALUE 和独立 MAX_PHYSICAL。只在项边界前瞻，标记须完整，发送按[完整窗口](semantic-contracts.zh-CN.md#marker-window)排除每个项起点的提前命中，跨项和跨入标记均检查，单独的短前缀相等不构成冲突。仅消费或写出一次，PARENT true 时交给必需且匹配的后继。达到上限仍查标记。短缺、缺失或额外项均拒绝。

MAX_PHYSICAL 与推导物理界取交。须由计数，或精确区域和正进展取得有限界。MAX_PHYSICAL 为含端点的次数上限，含跳过项。仅有限 COUNT 配 ALLOW_EMPTY true 可迭代零宽项。顺序沿用 PB 列表。用只含一个 CHOICE 的重复包装表示乱序带键项。其有序列表即 X。保留项按字段号稳定分组得到槽视图。单值视图要求 LIMIT 1。两种视图共用身份，不能另有可写副本。规范顺序可用退出检查核对拟发顺序，或按顺序声明各固定槽。

LIMIT 限制每个父列表中成员的物理序位，缺省仅受列表界约束。FIRST true 要求上限且只在接收时跳过超额项，否则超额失败。SKIP_ON_RANGE 给从成员名起的精确标量路径，如 beta.value。只捕获完整定界项中该值的接收越界。SKIP_ON_CHECK 列出直接选中消息上适用接收的互异 CHECK ID。仅该退出点的假值可跳过此项。按使用点、成员、外框、阶段及 ID 解析。依赖错误、越界与拒付上抛。未映射即上抛。别名策略须一致。未知 SKIP、超额跳过和两种局部恢复都要求正且独立的跨度。先定界再排名，先分类再进入值，随后保留或仅撤销该项。不得重试。见[出现语义](semantic-contracts.zh-CN.md#receive-policy)。

<a id="match-authoring"></a>
## 条件与退出检查

WHEN 同时要求 SEND 和 RECEIVE 布尔表达式。首次依赖访问前判定。真要求存在，假禁止出现且不消费。真实分支仅由选择控制。未知不能当假。后置比较只有不改变先前消费时才能推迟到 CHECK。

Expr 为有限树。叶子为 U、S、B、REF、PRESENT、PEEK（WIDTH 必填，OFFSET 默认零）、精确区域上的 REMAINING_BITS true 或仅退出时可用的 MATCH。REF 读已完成标量（枚举取映射后的无符号码），PRESENT 读已证激活状态。整数提升到同符号 64 位，不隐式变号。仅 OP 带有序 ARG。NOT 取一个布尔值。IF 取布尔条件和两个同型分支。AND、OR 短路。EQ 比同型标量，LT 比同型整数。ADD、SUB、MUL、DIV_EXACT 对同型整数运算。MASK 为无符号按位与。其余运算均为二元。自左向右，只算选中 IF 分支。溢出、非整除及除零拒绝。发送用线上视图须有独立测量证据，不得通过产生证据的选择本身前瞻。

CHECK 要求本地唯一 ID。PHASE 默认 BOTH。KIND 默认 TEST，带布尔 TEST_EXPR。AT_MOST_ONE 取至少两个互异存在槽 SLOT 路径。ADJACENT_PAIRS 与 FOLLOWED_BY 取一个列表 SLOT、互异无符号 A、B，每项有一个无符号键。PHYSICAL 选择完整分帧接收键，缺省读保留键。发送读拟发键。MATCH 给向下 PATH（每次重复标 []）、相对每个到达消息的全定义布尔 TEST 和正 CAP。仅 ABSENT_EMPTY 允许缺席可选集合贡献零。封顶计数只用于饱和后仍能判定的测试。禁止嵌套 MATCH。按声明顺序应用[§4.3](semantic-contracts.zh-CN.md#match-count)。

<a id="library"></a>
## 带版本的协议库绑定

协议库为同一套构造提供类型化参数。将描述符、规则数据和版本固定在闭包中。扩展身份包括包、宿主、编号、基数和载荷描述符。公共声明与库不能同时提供同一事实。必要绑定无法表达、检查或调度时拒绝该 Profile。既有参数的新组合只需声明和证据。新关系要说明展开并论证保持性。只有允许组合都无法表达的可区分行为才能重开核心。

[NAS 版本](../../validation/nas/nas-schema-mapping.zh-CN.md#joint-nas)绑定以下规则，53210–53220 为实验编号。MODULE 携带文件身份及跨导入唯一的 v8 注册表。MESSAGE 标识入口。IE 命名复用内容。STRUCTURE 描述局部布局。ENVELOPE 绑定保护封装。BOUNDARY 只细化所指外部宽度。字段最多选择 M、C、O、COMPONENT 之一，另可写零至多个 SEND 约束。按精确绑定解析条件。保留分类，独立采用 [NAS 外框](../../validation/nas/nas-framing.zh-CN.md)。表行必须有一个分类和一种格式。内部分类可以没有外框。内部裸字段等价于空 COMPONENT。条件引用和 PB 存在性均不改变分类。

- V 给内容，T 只有标签，TV 两者都有。LV 与 TLV 用一八位组长度，LV_E 与 TLV_E 用网络序双八位组长度。标签在长度之前。展开为 C1 所有权、C2 顺序、精确 C3 和适用的 C4 标签选择。共享半字节归同一八位组所有者。类型 1 的 TV 把四位 IEI 和四位值合并。普通 TV 的 IEI 为八位。前缀计内容八位组。物理容量更小时仍保留原声明边界。
- 内部值按 PB 积或真实分支解释。原样 bytes 缺省为八位组域。枚举在双射且能容纳时按编号原值。标量须有确定宽度。布局步骤在声明作用域内绑定守卫、有计数或边界的重复、固定区域、放置、检查及退出。重复字段仍须唯一终止和投影。真实 oneof 仍须互斥且有所有者的判别依据。缺必要事实则拒绝。原样委托且跨度已知只需 C1。实际外部操作需要 C10。
- 布局、计数、长度、替代标签、放置、一致性、条件和委托 ID 分别解析到匹配种类。替代 IEI 的引用选替代标签规则。只有输入及时可得的可执行谓词能决定消费。过程适用条件保留为元数据。不能只凭分类推导接收恢复。绝不执行说明文字。

PFCP 分组 IE 可以使用自身术语，在边界内组合或重复完整子项。内容 13 八位组时，6 和 7 恰好填满，6 和 8 越界，6 和 6 留尾。精确退出后恢复父作用域。ASN.1 SEQUENCE OF 数量不能代替这个跨度。这是从[已验收大纲](../../verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md)提取的扩展性检查，不声称覆盖 PFCP。

**v8 受限终止点**　测量与接收保持相同依赖顺序。在 R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT 依次完成 delay-budget-value、packet-filter-present、qfi-present 和 qfi-block，包括计数、所选子项和必要检查。到 packet-filter-block 才检查守卫。真时在此预扣 Unsupported 退出，止于 packet-filter-list 前。假时继续。两个标志均置位的 00 01 03 若缺 QFI 计数，该故障先发生。在 R-PACKET-FILTER-COMPONENT-ELEMENT 预扣并取得类型八位组（发送时解析所请求分支及码）。选择未知项时先预扣 Unsupported，止于调用 R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT 或测量未知载荷前。缺类型在选择前失败。保持更早错误、预扣失败与回退。不能仅凭就绪标签推导终止点。

**NAS 实例特化。** 在 QosRule，外层按所选计数遍历，完整项内部仍以自身内容长度为界。接收先验证本条规则终点，再在列表结束处一次性记录剩余字节数 T。发送从显式尾字段的存在性测量 T，先检查共享字节两视图一致，再校验派生长度。禁止用待断言的长度推导输入存在性。两方向都在同一快照上检查尾字段，禁止用后继补足。此读数及分支计数下限属于 NAS 规则载荷，仅在[所列位置](../../validation/nas/nas-schema-mapping.zh-CN.md#a4-repair)生效。

**NAS TV 委托。** 标签归使用位置。八位标签之后交接固定宽度的值。TV_NIBBLE 将共享字节的低四位零扩展为一个存储八位组。发送要求相同表示。两种情形均不消费长度前缀。见[使用位置核对](../../validation/nas/delegated-structure-inventory.zh-CN.md#a4-handoff)。

<a id="future-profiles"></a>
## 后续编码规则族的边界

**提案 · #46。** RC1 只解释已声明的规则族。保留[源合同](semantic-contracts.zh-CN.md#closure)的版本与规则身份、类型化选择证据和有界执行接口。Load 必须拒绝未支持的规则族。不得从同形的值、协议名称或输入内容猜测规则，也不得在运行时回退到另一规则族。共享计划仍须区分影响行为的版本、规则参数、位置及委托合同。

当前位坐标和 C3 终点适用于连续输入。未对齐字段不隐含补位。若将来的规则需要动态对齐或分片，必须显式说明对齐原点、补位所有权、长度单位、逻辑坐标与物理区间的映射及逐步计费。不得把夹有控制字段的多个片段当作一个连续子区间。新规则须在版本化合同下分别验证双向测量、失败位置、恢复和预算保持。这项预留不增加 RC1 语法、构造或支持域。见[架构反例](../../engineering/profiles/ngap/architecture-assessment.zh-CN.md#cases)。
