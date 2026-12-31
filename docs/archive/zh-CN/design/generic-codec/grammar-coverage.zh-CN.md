# Language V1 RC1 · 构造支持与组合

**提案 · #6。** 用[声明](../schema/language-design.zh-CN.md)写值，用[§§3–4](../schema/semantic-contracts.zh-CN.md#closure)解释，用 [Load](../schema/compilation-design.zh-CN.md)准入。十一项名称描述历史需要。在有序、受界且依赖及时的合同内，五类结构构造和一个外部动作可承接下列要求。仅用原名称会遗漏断言、缺席和出现投影。不推论全局最小性或全协议覆盖。

<a id="support"></a>
## 支持矩阵

A3 数字为[台账](../../../../engineering/verification/traceability/TRACEABILITY.md#assurance-map)中 A3-COMMON 的尾号。各行共用 001、011、012。末列均为待证项。

| 需要 | 声明 → 源事实 | 裁决与理由 | IR → 物理职责 | A3 |
|---|---|---|---|---|
| C1 Primitive | BITS、标量、串 → 域和宽度 | 保留，唯一类型化访问 | Primitive → 检查跨度、掩码、转换 | 002–003 |
| C2 Sequence | SEQUENCE、CHECK → 顺序、退出谓词 | 保留并带检查，守卫无法验证后置回显 | Sequence → 槽、域内折叠 | 004,017 |
| C3 BoundedRegion | FRAME、DERIVE → 测量范围 | 保留，父上界不能唯一确定子终点 | BoundedRegion → 测量切片与返回 | 006,015 |
| C4 Choice | CHOICE、CASE、SET → 决定 | 保留，一次决定分支及外框 | Choice → 查表、逆映射和边 | 005,014,016 |
| C5 Presence | WHEN → 受守卫槽 | C4 Project，只有零载荷会丢失缺席 | Choice → 守卫和存在位 | 007 |
| C6 Repeat | SEQUENCE_OF、ROW → 停止、序位、投影 | 保留并带 W 和 X，有效长度丢失忽略序位 | Repeat → 循环、暂存出现记录、稳定槽 | 008–009,015 |
| C7 Placement | 顺序、LAYOUT → 归属 | 替代，返回游标标识锚点 | C2 + C1/C3/C4/C6 → 偏移与掩码 | 003–004,006 |
| C8 Nested | 消息引用 → 导入 | 类型化边，保留帧身份，无需另设指令 | 调用边 → 压栈、检查点、恢复 | 004,007 |
| C9 OpaqueBytes | OCTET_STRING → 原始跨度 | C1，无内部解释 | Primitive → 保留字节 | 010 |
| C10 Delegate | DELEGATE → 约定接口身份 | 仅为真实外部效果保留，以合同为前提 | Delegate → 预留、调用、对账 | 010,018 |
| C11 Dispatch | DISPATCH → 类型化入口 | C4 Entry，保留入口身份、未命中和逆向 | Choice → DispatchTable、MessageEntry | 005,016 |

<a id="composition"></a>
## 组合矩阵

每组取参与构造 A3 列的并集，套用 [Local、Link 与 Rank](../schema/semantic-contracts.zh-CN.md#constructor-lift)。静态歧义在 Load 拒绝。错误对象在 Encode 拒绝，畸形线上输入在 Decode 拒绝，除非行明确允许具体恢复。以下沿用 [RV 用例](https://github.com/odango-chan/jiesheng-codec/blob/31179fa9a6173d9551f876736fa46030ffc6df58/docs/design/generic-codec/grammar-coverage.zh-CN.md#v1-checks)及 [#28 反例](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.zh-CN.md)。

| ID | 组合 | 可接受见证 | 反例与裁决 |
|---|---|---|---|
| RV-01 | C1 + C2 | 高 3 位 101、低 5 位 00011 得 A3。读出 5、3。 | 首槽填 8，Encode 在修改前拒绝。位 2 有两个主写者，Load 拒绝。 |
| RV-02 | C3 + 消息边 | 在 [8,48) 的 16 进入。8 位前缀为 2，子域 [24,40)。在 40 恢复。 | 前缀为 4 时终点 56。即使外层输入更长，Decode 也在 48 拒绝。 |
| NAS-R07 | C1 + C3 + C6 | 从所选主体派生长度 1 和计数 0。 | 可校验的零与该长度冲突，与计数相符。无需新增线缆构造器。 |
| RV-03 | C4 + 消息边 | 已绑定标志允许出现零值。跳过块不导出子事实。 | 后置标志通过该块决定自身位置，Load 拒绝。仅验证相等的后置检查可以在退出时执行。 |
| RV-04 | C2 + C6 | 键 a,b 相邻满足配对。两槽仅一项出现满足互斥。 | a,c,b 在首个断对处失败。两槽同时出现即使值相等也失败。两方向均不提交前缀。 |
| RV-05 · NAS-R01 | C6 + C4 | A 可重复、B 单值时，A1 B1 A2 得到 A=[1,2]、B=1。B 使用 First(1) 时消费 A1 B1 B2，保留 B1。 | Strict 拒绝 B2。两者都拒绝发送两项 B。耗尽式零宽循环在 Load 拒绝。 |
| RV-05 | C3 + C6 | 元素占两字节时，在归属后继的 FF 标记前停止。 | 无标记时 Strict 拒绝单字节残尾。不得跨区搜索。 |
| NAS-R04 | C3 → C4 → C6 → C2/C4 | 选择计数区间，恰好消费 n 项，将终点交给尾部。父节点检查精确消费。 | 全局范围单独使用会放过 (3,0) 和 (5,0)。把整条规则当列表耗尽会占用尾部。 |
| NAS-R05 | C6 → C4 → C2 | 在所属作用域退出时检查类型化匹配。只为明确声明的外层观察合并子计数。 | 全局搜索会配对无关实例。数父项会丢失重数。仅凭消息输入不能确定 UE 全局状态。 |
| RV-02/05 · NAS-R01 | C3 + C6 + 消息边 | FinishTail 消费已确认的残尾至子区域精确终点，在该位置恢复后继。 | 同一残尾不得补足计数、替代标记或修复外框截断。 |
| RV-03/05 · NAS-R01 | C6 + C4 + C2 | 两个计数项，首项排除。只有索引 1 导出值。 | 条件不得复用索引 0。Skip 时资源耗尽导致本次调用失败。 |
| RV-06 | C4 + C1 | 合成示例 A3 分成键 A 和值 3。两种布局都只推进一次八位。 | 双重所有者或写掩码重叠导致 Load 失败。键 A 配分支 B 导致 Encode 失败。 |
| NAS-R02 | C4 + C3 | 先投影带格式的键再决定 L。A1 在第 8 位结束。 | 整字节 0A 不能命中半字节 A。无 L 与零 L 不同。 |
| NAS-R03 | 入口 C4 + C6 + 局部 C4 + C3 | 使用点绑定方向。先分类列表，再由带方向的 ID 决定宽度和值。 | 仅按 ID 共用一行会丢失下行分支。八个标记遗漏 000D。 |
| RV-07 | C2 + C3 | 空块在锚点结束。下一字节只有一个所有者。 | 尾部重叠或空洞在 Load 拒绝。不得隐式裁剪。 |
| RV-07 | C4 + dispatch | [LD-U](../schema/compilation-design.zh-CN.md#ld-u) 验证判定先于排除主体。 | 拒绝过晚判定。命中排除项时终止且无输出。 |
| RV-07 | C3 + C1 字节序列/C10 | 原样保留 00 02 两字节，或由已签约的委托方消费两字节。 | 委托方仅消费一字节即失败。失败时不得自动改为原样保留。 |

**附加区分用例。** RV-01 依据[类型合同](../schema/type-system.zh-CN.md)。三位逻辑值 101 在高位优先对象中存为 A0。要求未使用位为零时拒绝 A1。线上只发三位。显式枚举映射 A→2、B→5 时，即使 B 的 Protobuf 序号为 1 也须发 5。接收未映射的 3 须有显式保留策略。

**RV-02 预算边界。** 其他额度足够时，每项一字节、固定两次迭代可在实例上限 2 内完成。上限 1 时，在位 8 进入第 2 项前拒绝。回滚后不返回列表，已计一次实例。父级存活 4 字节，两个顺序子项分别临时申请 3、5 字节，峰值为 9，累计分配为 12。峰值上限 8 时禁止第二次分配。

| 联合前提 | 成功与观察 | 拒绝或边界 |
|---|---|---|
| C2 + C3 + C6，固定后缀 | 8 位计数、两项各八位和八位尾部恰占 32 位。 | 24 位放不下，即使计数与长度分别可表示。 |
| C2 + C8 + C6，词法导入 | 两父项标志为 0、1，仅第二项导出子值。 | 缓存首父标志会隐藏第二项，禁止实例共享。 |
| C4 + C5 + C6，独立守卫 | 包装存在，选中零项列表，保留分支。 | 仅用无守卫 repeated 无法区分缺席。 |
| C4 + C1 + C2，分支共享字节 | packet.proto 的 Shared 读 A3 FF，见 A 后返回 A3，再取 FF。 | 零长框内无首字节，不得触及后继 FF。 |
| C3 + C2，测量与写出 | 下例选中两项得到长度 08。 | 投影后照用收到的 0E 会违反长度断言。 |

<a id="packet"></a>
## 一份联合见证

[packet.proto](../../../../../tests/fixtures/language/layered/packet.proto) · [选项](../../../../../tests/fixtures/language/layered/core/options.proto) · [有限检查](../../../../../tests/fixtures/language/layered/check_rc1.py)

```text
 A3 00 0E | 04  01 01 41  02 01 00  03 01 06  EE 01 F0  FF | 05
 5/3 0  L |  n    alpha     beta      alias    unknown   end | echo
 A3 00 08 | 02  01 01 41  02 01 00                      FF | 05
```

接收首行。标志 3 要求 extra 存在，此处值为零。正文占八位组 [3,17)。提交四项物理观察、两个有效值（41 和 0），并在 R 记录两段排除区间 [10,13)、[13,16) 及原因。K = 144 位。按保留顺序发送投影得到末行。给两个 beta 会失败。首个 beta 值改为 08 则两个 beta 都不保留。末字节改为 04 则退出检查回退全部结果。L=0D 排除了 FF，L=十六进制 10 超出输入。两者都不许搜索下一标签。

### 同一规则的边界检验

- 02 AA FF 的八位前缀计入自身时，b=0，载荷起于 8，止于 16。FF 属于后继。零前缀不能覆盖计入段。
- 首行报文有四个定界项，投影后 SIZE.FIXED 2 通过，SIZE.FIXED 4 失败。禁止交换两种计数。
- 同一列表中的 04 02 01 02 01 01 41 先遇到配对检查失败再到 alpha。跳过已定界项，保留 alpha。无局部检查绑定则调用失败。发送不等对一律失败。
- EdgeCases 中的空子项仍会检查父值。flag 为零时零宽出口失败，不发布任何位。

<a id="rc1-regressions"></a>

### 验收反例 · R1–R3

[声明](../../../../../tests/fixtures/language/layered/packet.proto)与[有限检查](../../../../../tests/fixtures/language/layered/check_rc1.py)分别提供对象和反例。以下每个片段单独使用，均为提案。

| 组合 | 成功见证 | 区分反例 |
|---|---|---|
| R1 · C2 + C4 [单值](../schema/semantic-contracts.zh-CN.md#unit-send) | UnitCase 显式键 0、组未设置，仅发 00。键 1 选择零载荷整数发 01 00。 | 缺键、键 0 配已选零、键 1 无分支均拒绝。02 接收为单值，禁止发出。只反查 VALUE 会漏掉 00。 |
| R2 · C4 + C6 [查询](../schema/semantic-contracts.zh-CN.md#probe-order) | A0 05 01 02 01 00 FF 05 在位 24 进入选择。键就绪后两步依次比较 alpha、beta，足以选行。 | 只余一步时已付 alpha，在 beta 拒付，未进入行外框。单次索引直接成功会改变结果。EE 经四次比较才到 other。 |
| R3 · C6 + C2 [标记](../schema/semantic-contracts.zh-CN.md#marker-window) | 八位项配 FFFF。FF 00 FF FF 仅在位 16 停止。自有时返回 32，父有时返回 16，后继返回 32。 | FF FF FF 和 00 FF FF FF 分别在位 0、8 提前命中，拟发一项 FF 或两项 00 FF 均应拒绝。达到上限仍须检查完整标记。 |

## Placement 裁决

逐活动路径取唯一前驱返回值作锚点，空块沿用原游标。每个活动段归给下一槽或显式备用位，按[§4.4.4](../schema/semantic-contracts.zh-CN.md#placement-invariant)归纳。要求精确子返回或声明余量。汇合时仅互斥守卫可复用位。禁止第二写者、静默空洞及重置游标。接收可借用受界视图，发送用实际写集合核验同一划分。只有四位输入时，整字节原子访问不能拆成两次收费读取。GROUP_BITS 保留一次取得。

[十条布局](../../../../engineering/profiles/nas/placement-vectors.json)含 24 段和 27 个字段。[L 与 M](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#pe-nas)支持有序构造。未发现必需的独立跳转。两字节内无计数列表和未定的一字节可选后缀有两种切法，锚点不能选定，须有独立证据。全部路径等价、QoS、SI6LLA 和 CE-18 留给 #7。新旧调度可能在首次预算拒付处分歧。

## 联合候选检查

[库展开](../schema/compilation-design.zh-CN.md#protocol-expand)改变作者声明义务。上面的矩阵仍适用于每次展开。带标签出现项组合 C4 选择、C3 内容和 C2 后继。过程适用条件绑定不能选择 C4 路径。共享半字节的固定位视图不增加读取。SEND 行提供有守卫的 C2 退出检查，不能选择接收分支。在分组边界内，子项消费长度正确但退出检查失败，父项仍不能部分发布。改写后继续应用原有放置、单值、首个拒付和完整窗口检查。协议术语本身不增加核心形式。

<a id="review-cuts"></a>

### #10 · 定向复核

**RC1 冻结前澄清提案。** 保留版本字符串、描述符编号和六类构造。以修订提交区分语义与成本基线，重新建立受影响计划，不能跨修订复用旧判定。原合法键映射不变。非法载荷的首错与费用、尾部恢复后的接收域、未知选项拒绝阶段可能改变。无新增发送格式。见[声明](../../../../../tests/fixtures/language/layered/packet.proto)和[有限检查](../../../../../tests/fixtures/language/layered/check_rc1.py)。

| 组合 | 见证与反例 | 检查边界 |
|---|---|---|
| [A-F1](../schema/semantic-contracts.zh-CN.md#candidate-keys) | pair 相等才可发送，不等也要回查四行。beta.value 为 8 时先回查两行。UnitCase 的值 256 在子项失败。 | 源行、逻辑 IR 和索引的选择与检查事件投影，逐截点比较。其他费用假定充足。 |
| [A-F2](../schema/semantic-contracts.zh-CN.md#measure-span) | SpanCase 收 03 02 07 FF，拒 02 02 07 FF。尾部拒付时不到断言。去除旧断言后发 02 01 07。 | 比较消费区间和、游标差和缓存长度。另查短前缀、禁止尾部及位单位。 |
| [A-F3](../schema/compilation-design.zh-CN.md#source-rejection) | 在独立片段的 FRAME 内加入未知字段 99，同时在前或在后放置零位宽。 | 检查原始选项保留、删除差异和源序，覆盖受限与普通模式。 |

见证没有执行生产 Load 或计划。

**实例影响。** 沿用 [NAS](../../validation/nas/nas-schema-mapping.zh-CN.md#guarded-review) 的分入口 ROOT 和协议库绑定。键的先决事实仍须就绪，SUCI 祖先读、QoS 尾检查和 TV 委托不能因逆查而提前执行。[NEWNAS](../../validation/newnas/newnas-schema-mapping.zh-CN.md#guarded-review) 的 plain 表以完整入口键区分同一目标的不同码，ap 表按所保留的 entry_type 和所选成员反查，拒绝缺失键列，不靠试测正文恢复原码。[PFCP](../../engineering/profiles/pfcp/pfcp-schema-mapping.zh-CN.md#exit-review) 的 association 行把独立长度 0 绑定到 EMPTY，非零键与 identifier 相容仍须另验长度。长度 5 的接收处置不使该断言可重发。四份 PFCP 声明均未组合 DERIVE.MEASURE 与 IGNORE_SUFFIX。NAS 与 NEWNAS 的已核入口生成规则也没有新增该组合。A-F3 覆盖这些闭包的未知选项负例，不改变已分类的合法输入。保留原有协议支持清单。
