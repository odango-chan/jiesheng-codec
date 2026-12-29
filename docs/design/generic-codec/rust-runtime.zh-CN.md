> **职责范围：** 本文只负责 Rust API、所有权、错误、资源和精化映射。线上格式和构造器语义由 [semantic-contracts.md](../schema/semantic-contracts.zh-CN.md) 唯一负责。本文将当前提出的工程合同映射到 Rust，不得自行创造或重新定义协议行为。

# Rust Runtime 设计

**状态：** 设计基线，待评审  
**日期：** 2026-12-29

## 1. 角色与生命周期

Rust 是目标实现语言。Go 是参考基线，不是蓝图。Runtime 依据 Schema 源合同和规范性通用语义合同设计。

语义生命周期：

- `load(DescriptorSet, contract metadata, limits) -> immutable ProfilePlan or LoadError`
- `decode(ProfilePlan, bounded input, budget) -> Decoded or DecodeError`
- `encode(ProfilePlan, value, budget) -> Encoded or EncodeError`

SourceContract 标识协议和编码规则族。Load 根据源声明和 Runtime 内置能力集合解析兼容的 Runtime Profile。V1 不设置由调用方单独传入的 `profile` 参数。公共 Decode/Encode 不接收调用方提供的协议 Context。Wire-executable 事实和依赖都从已加载 Plan、当前输入/值及单次执行进度中派生。类型化的 `SEMANTIC_ONLY` 条件元数据予以保留，但基础结构 Codec 不执行；过程状态求值属于范围独立的协议符合性层。Wire 执行所必需但无法内部推导的依赖由 Load 拒绝，不传入通用引擎。

Load 负责规范化、解析静态引用、编译 ProfilePlan，并采用 fail-closed。Decode/Encode 执行方向相关的动态求值。不设置独立的公共 Validate 或 Parse 阶段。

## 2. 建议的模块职责

| 模块 | 职责 |
|---|---|
| descriptor | 解析 DescriptorSet，并保留自定义选项/扩展 |
| contract | 类型化源合同和版本兼容性 |
| core | 与协议无关的 CoreSyntax 和稳定字段身份 |
| load | WF/支持性检查及 source-to-plan 编译 |
| plan | 不可变编译后 ProfilePlan |
| wire | 带检查的 Bit/Byte 访问、字节序操作、有界 Cursor |
| layout | Sequence、Choice、Repeat、消息边、有界 Region |
| rules | Wire-executable Condition、Presence/布局规则、Length/Count、带 Scope 的引用；保留但不执行 semantic-only 条件元数据 |
| value | 动态 Protobuf/Value 映射和 Presence 保持 |
| error | 类型化错误类别和源/运行时位置 |
| budget | 显式限制和单调记账 |
| profile | NAS/PFCP 元数据适配器；Core 中不得加入协议特定分支 |

初期可全部作为一个 Crate 的模块。只有在依赖方向或构建隔离确有需要时才拆分 Workspace Crate。

## 3. 所有权与执行状态

已加载 ProfilePlan 不可变且可共享（例如通过 Arc）。每次 Decode/Encode 调用独立拥有自己的 Cursor、Scope、Budget 和输出状态；并发调用之间不共享隐式可变状态。

Cursor 操作必须检查并受当前父 Region 限制。嵌套执行接收子 Region 和显式 Scope；返回时恢复父状态。重复实例具有显式身份/索引。条件只能读取已声明且可用的依赖。Encode 失败不能返回成功的部分线上消息。

除非证明有明确的性能需求并经过单独安全评审，否则 Core 中避免 unsafe Rust。优先使用 Slice、checked arithmetic、显式边界和类型化错误。

## 4. 错误与支持行为

至少区分：
- Descriptor 畸形/矛盾；
- 必需构造不支持；
- 无法解析已声明依赖；
- 输入截断；
- 长度/计数无效；
- Discriminator 无效/未知必需分支；
- 越界/溢出；
- 值不可编码；
- 资源预算超限；
- 委托操作失败。

错误优先级和对外可见偏移必须独立规定。未知或不支持的必需元数据必须 fail-closed。定义一个 enum variant 不代表该语义已受支持。

## 5. Protobuf 集成

Protobuf 是结构化值模型和 Descriptor 来源，不是协议线上格式。必须保留标量解释、显式 Presence/default 区分、重复顺序、oneof 选择、嵌套身份和必需自定义扩展。

Load 边界可以使用动态反射。热 Decode/Encode 路径可以使用编译后的字段句柄/索引，避免重复按名称查找；但这是需要测量的性能假设，不是提前强制的要求。

## 6. 并发与性能

不可变 ProfilePlan 可以并发共享；每次调用的状态隔离。不保留隐藏 Session 状态。共享缓存必须提供语义保持论证和并发测试。

正确性边界明确后再优化：
- 基准测试带检查的 Wire Primitive；
- 分别测量 Descriptor Load 和 ProfilePlan 编译；
- 分别测量热 Decode 和 Encode；
- 测量分配和峰值内存；
- 使用代表性 NAS 场景分析；
- 在受控 Runner 上比较语义等价的 Go 工作负载。

## 7. 实施顺序

仅在整体设计获独立评审、Owner 接受并授权后，才考虑以下实施顺序。设计按特性并行推进。

1. 带检查的 Wire Cursor 和 Bit/Byte Primitive；
2. DescriptorSet 解析和自定义选项保留；
3. 规范化 CoreSyntax 和 Load 检查；
4. 固定及顺序布局；
5. 有界变长字段；
6. 共享 Bit 和 Discriminator/oneof；
7. Condition/Presence 引擎；
8. Repeat/消息边 Scope；
9. 有序区域及掩码检查，随后绑定消息分发，
10. NAS 适配器和真实 DescriptorSet 一致性；
11. NAS 通用边界稳定后再做 PFCP 适配器。

每一步都需要独立语义示例、正向/负向/边界测试、工程设计合同映射和精确 HEAD CI。不要一次性进行大规模移植。

## 8. 设计与证明同步

Rust 设计与 Language、数学语义及证明义务同步推进。每个模块和可观察行为须关联稳定需求 ID、源 Schema 构造、独立语义与证明义务。实施前登记源选项、设计章节、状态、错误、边界、Rust 类型和函数、定理或未证义务及验收用例。精确符号和提交记入统一追溯台账。Rust 表示选择可产生证明义务，形式化反例可触发设计修改。见[特性对应关系](../schema/language-implementation-proof.zh-CN.md)。

若代码揭示设计不完整，不得静默发明行为。应在边界停止，记录缺失决策，并在把行为视为受支持前获得明确合同更新。获准的原型必须隔离并标记 **PROTOTYPE — NOT CONTRACT**。实现后，将 Schema/Rust/测试 Diff 一并评审，并记录精确 HEAD CI 和兼容性影响。若变更语义已有 Lean 工件，应将其作为额外证据检查漂移。参见[通用 Codec 设计 Agent 指令](AGENTS.md) §12，以及[形式化验证 Agent 指令](../../verification/formal/AGENTS.md)。

## 9. 面向实现的语义映射

数学合同是设计工具。Rust 实现必须由显式状态和所有权合同驱动，而不是机械翻译记号或复制 Go 控制流。

### 9.1 Core Rust 表示

以下是建议表示。名称可在实现时调整，但不变量必须保持。

| 语义概念 | Rust 表示 | 必须保持的不变量 |
|---|---|---|
| Octet | `u8` Newtype 或已验证字节边界 | Rust 类型保证值在 0..=255 |
| Wire | Decode 借用 `&[u8]`；Encode 完成后拥有 `Vec<u8>` | 不进行无界读取；失败不暴露输出 |
| BitPos | `BitPos(u64)` | 单位为 Bit；只用 checked arithmetic |
| Region | `Region { start: BitPos, end: BitPos }` | 左闭右开；start ≤ end ≤ 父/线上边界 |
| Cursor | `Cursor { pos, region }` | 每次读取前检查 Region |
| FieldId | 稳定的源/消息/字段身份 | 不与运行时重复索引混淆 |
| InstancePath | 小型拥有型路径或栈局部路径 | 区分重复实例 |
| Presence | `Absent` 或 `Present(T)` | 仅在绑定保留该区别时使用。 |
| Knowledge | CallState 内部显式 enum | NotYetAvailable/矛盾不能转成 false；不存在调用方缺失状态 |
| ProfilePlan | 不可变拥有型图，必要时由 `Arc<ProfilePlan>` 共享 | 不存每次调用的可变 Cursor/事实环境 |
| CallState | 每次调用派生的事实环境、Cursor、Budget 和临时值 | 并发调用隔离；不接收调用方协议 Context |
| Write ownership | Bit mask/区间所有权元数据 | 活动字段不能静默重叠 |
| Budget | `BudgetState` 记录用量、占用、峰值、预留及覆盖 | 回退保留累计费用和峰值。 |

仅在内存/Slice 边界使用 `usize`。语义单位必须显式；索引/分配前使用 `checked_add`、`checked_mul` 和 checked conversion。线上长度和偏移不得使用 `wrapping_*` 或无检查转换。

### 9.2 建议 API 形状

以下签名仅供设计讨论，尚未冻结：

```rust
pub fn load(
    descriptors: &[u8],
    contract: &SchemaContract,
    limits: LoadLimits,
) -> Result<Arc<ProfilePlan>, LoadError>;

pub fn decode(
    plan: &ProfilePlan,
    input: &[u8],
    limits: DecodeLimits,
) -> Result<DecodedMessage, DecodeError>;

pub fn encode(
    plan: &ProfilePlan,
    value: &MessageValue,
    limits: EncodeLimits,
) -> Result<Vec<u8>, EncodeError>;
```

公共接口应尽量保持小。V1 不设置调用方提供的 DecodeContext/EncodeContext；执行事实环境由 CallState 拥有，并从 Plan 和当前操作派生。Limits 必须区分配置上限和实际用量。Decode 必须返回封装合同要求的消费长度/Bit 位置和保留信息。支持部分消息或拼接流的精确公共结果类型，必须在实现这些用例前确定。

### 9.3 内部执行模式

建议使用显式的每次调用状态，例如：

```rust
struct DecodeState<'a> {
    input: &'a [u8],
    cursor: Cursor,
    facts: FactEnv,
    values: ValueEnv,
    retained: RetainedData,
    budget: BudgetState,
}

struct EncodeState<'a> {
    cursor: Cursor,
    facts: FactEnv,
    values: &'a MessageValue,
    writer: BitWriter,
    budget: BudgetState,
}
```

构造器实现遵循同一顺序：
1. 使用已由 Load 检查的不可变计划，从当前输入或值推导事实；
2. 用 checked arithmetic 派生有界子 Region；
3. 在相应读取/写入/分配/迭代前扣减预算；
4. 在隔离子状态或 checkpoint 中执行子节点；
5. 校验精确消耗和所有权；
6. 只有成功后才提交子值/Cursor/输出。

内部可以使用 checkpoint/rollback，但公共 API 失败时不能暴露成功的部分结果。不能为了原子性在每个节点复制整个输出缓冲区；应选择栈作用域 Writer checkpoint 或分阶段 Region buffer，并进行基准测试。

### 9.4 执行节点和公共职责到模块的映射

| 节点或职责 | 主要 Rust 模块 | 关键实现职责 |
|---|---|---|
| Primitive | wire/value | 带检查的标量和 Bit 字段访问 |
| Sequence | layout | 有序子节点执行和 Cursor 传递 |
| BoundedRegion | layout/wire | 前缀、子 Region 和尾部策略检查 |
| Choice | layout/rules | 确定性 Selector 和分支执行 |
| C4 可选结果 | rules/value | 方向相关条件和 Absent/Present |
| Repeat | layout/budget | 有限终止和每实例身份 |
| 有序字段 | layout/wire | 已认证游标、所有权和精确覆盖 |
| 消息边 | layout/value | 子 Scope、消息身份和父状态恢复 |
| C1 字节序列 | layout/value | 精确有界原始字节保留 |
| Delegate | adapter | 有界接口及错误/预算对账 |
| C4 入口索引 | profile/load/layout | 作用域内查键并选择 MessageEntry |

### 9.5 Rust 特有安全与性能规则

- 通用 Core 优先使用安全 Rust；任何 unsafe 都必须先有测量证据并单独评审。
- 未验证对应 Region 前不得索引 Slice。
- 任意 u64 长度转换为 usize 时使用 `try_from`。
- 校验最大值和预算前，不得按不可信计数分配内存。
- 不可变 ProfilePlan 与每次调用的可变状态分离。
- Load 编译稳定字段句柄后，热路径不得继续按字符串查字段。
- BitOrder 和标量 ByteOrder 使用不同命名并独立测试。
- Encode 输出必须事务化：所有节点和最终覆盖检查成功后才返回完整 Vec。
- 只有语义和语料固定后才做基准；分别报告热 Decode/Encode、分配和吞吐。

## 10. Rust 可观察行为评审

**提案 · 未实现。** [台账](../../verification/formal/traceability/TRACEABILITY.md#codec-review)中的符号表示设计职责。[语义合同](../schema/semantic-contracts.zh-CN.md)决定判定结果。§7、§9 说明工程依赖。整体验收前七项特性均可反向修改本设计。

### 10.1 Load 与表示

Python 句柄持有不可变 `Arc<ProfilePlan>`。私有绑定每次借用计划。`descriptor::read` 在分类完成前同时保留扩展原始字节、来源路径和类型化值。`load::lower` 将稳定引用解析为类型化 IR。`plan::bind` 仅在参数、绑定位置及观察策略等价时复用子计划。即使执行逻辑共享，也保留各引用点来源。发布句柄前拒绝循环和未解析的线缆元数据。

字段句柄绑定描述符身份、所属类型、字段号、引用点、值类型、实际存在性及 Encode 角色。查找前检查身份。隐式全定义输入标量按值读取，包括默认值。若赋值本身有意义，必须能表示存在性。保留重复顺序及真实 oneof 身份。计划不持有借用的 Python 缓冲区或可变反射对象。

<a id="value-adapter"></a>

#### 10.1.1 NAS-R07 · 对象到 `MessageValue` · 提案

[LD-V](../schema/compilation-design.zh-CN.md#ld-v) 按引用点绑定不可变角色。`MessageValue` 携带普通内容及按字段和出现位置标识的可校验断言，共用一个值参数。`DecodedMessage` 独立保留接收观察值。无需公共验证方法、调用方 Context 或可变计划槽。

| 适配器 | 输入规则 | 失败见证 |
|---|---|---|
| 共享 Protobuf 对象，生成或反射访问 | `OutputOnly` 槽即使非零也不进入读取集。向调用方公开其角色。读取 `Checked` 值前先查询存在性。 | 残留回读值 2 改变派生值 1。 |
| 可表示存在性的 Protobuf 输入 | 直接使用显式存在性，包括零。拒绝不匹配的描述符。独立的可校验投影需要自己的绑定。 | 未查询存在性就取值，导致缺失断言变成零。 |
| Rust 类型化输入或 Python 类型化映射 | 使用 `Presence<T>` 或键成员关系。拒绝未声明键、写入只读键、空值及错误类型。不得将布尔值强转为整数。 | 真值判断丢失零、假或空字节串。 |

1. 在预算内快照所需输入，或两遍共用不可变视图。检查角色、活动分支及必需字段。断言与选择事实隔离。缺失必需输入报 `MissingRequiredField`，禁带键报 `InvalidStructuredValue`。
2. 按带索引路径检查并计算计量值。发布前应用 [§4.4.1](../schema/semantic-contracts.zh-CN.md#value-bridge)。不一致时保留派生规则、路径、期望数值、实传数值及单位。对象错误不虚构输入位偏移。按 §10.2 回退。
3. 基于同一快照写出。核对暂存终点和计量结果后一次提交。不得回写调用方存储。对快照、比较、暂存及回退数据计费。不得在计量和写出之间重读可变对象改变结果。

Decode 保留活动零的观察值，即使投影后的 Protobuf 对象序列化时没有零值标签。将解码结果转换为新的可写内容时，保留活动分支和重复顺序，从输入投影移除派生观察值。直接提交的显式可校验字段仍是断言。§10.3 展示用 JSON 没有隐含的 Encode 合同。

### 10.2 检查点与错误

每帧保存入口位置、区域、作用域深度、值和保留数据标记、事实日志标记及写入标记。帧内第一次修改既有字节前，写入器记录**原字节和所有权掩码**。仅截短向量无法撤销低半字节写入。子帧提交仍须保留祖先需要的撤销记录。失败时逆序恢复修改，丢弃追加字节和暂存值，恢复游标与作用域，保留实际计费。日志须在修改前取得预算。

| 事件 | 检查的 Rust 结果 | 区分性用例 |
|---|---|---|
| RV-01/02 | `wire::take` 检查范围、计费后才推进。`wire::put` 暂存掩码写入。 | 在 A0 低位写 3 后兄弟失败。即使子帧已提交也恢复 A0 和掩码 F0。 |
| RV-03/04 | `rules::resolve` 使用已绑定作用域与索引。`layout::finish` 在导出前检查尾部和断言。 | 第 2 项缺少事实，不能借用第 1 项的零。展开栈前保存失败路径。 |
| RV-05/06 | `layout::repeat` 进入元素前计费。`layout::select` 区分借用事实和消费式读取。 | 标记不得取两次。复用选择事实不改变游标。 |
| RV-07 | `plan::dispatch` 返回作用域内的入口。`adapter::handoff` 传有界视图与子预算。 | 短消费或无法核账时拒绝。返回类型化错误前恢复父状态。 |

回滚前捕获阶段、类别、来源身份、实例路径及可选绝对位位置。委托错误保留内部原因，局部位置只转换一次。节点融合后仍须满足[§6–7](../schema/semantic-contracts.zh-CN.md)。共享所有权本身无法保证隔离。交错调用同一计划，耗尽其中一次预算，另一次必须与单独执行相同，包括事实顺序和错误。

<a id="rx-frame"></a>

#### 10.2.1 NAS-R01 · 接收检查点 · 提案

`plan::bind` 将策略、槽位表和恢复归属冻结在使用点计划中。`layout::repeat` 的调用帧持有作用域身份、下一物理索引、各槽名次、顺序状态、可选剩余次数及诊断日志标记。可变存储只归 `CallState`。见 [§4.7.1](../schema/semantic-contracts.zh-CN.md#receive-policy)。

| 阶段 | Rust 义务 |
|---|---|
| 探测 | 尝试元素前先检查终点。每次尝试只预扣一次，包括随后跳过或以残尾结束的尝试。通过有界视图预读，切片前用检查过的减法。 |
| 暂存 | 暂定的外层槽位与名次留在子检查点之外。仅分派选中内容。有类型的局部事件携带归属、规则和已确认终点。其他错误向上传播。 |
| 恢复 | 撤销子项编辑，包括嵌套诊断与存活分配。已知超额项无需分配载荷。丢弃扩展尾段时保留有效前缀。推进前预留诊断存储并对未覆盖字节计费。 |
| 提交 | 只推进一次，仅完整项更新物理序号。保留值沿用原索引。残尾关闭帧但不增加项数。后续致命错误撤销全部暂存输出，保留失败位置与累计费用。 |

`DecodedMessage` 通过值与保留数据提供有效字段和必需的有序处置记录。JSON 不补造跳过字段，编码不从诊断恢复这些项。同一计划交错执行两次调用。一次调用预留第二条记录失败，不得影响另一次的计数或结果。

<a id="selector-frame"></a>

#### 10.2.2 RV-06 · Selector 状态与所有权 · 提案

不可变 `SelectorPlan` 保存有序的分量读取规则、谓词、未命中动作和按 CaseId 索引的行。行内包含分帧规则、分支引用或处置和位段所有权表。实际结束位置按调用计算。复用计划前比较有效静态绑定、作用域、方向、规则、限制和回退动作。仅类型名或哈希相同不足以复用。两个方向可共用代码并使用不同决策行。

<a id="row-index"></a>

**RV-06/07 · 索引提案。** [LD-TABLE](../schema/compilation-design.zh-CN.md#ld-table) 在发布前解析描述符引用。不可变决策只保存一份。正向项与反向候选列表引用其稳定行身份。目标区分局部成员、入口和无值动作。仅凭分支键不能识别所属联合。

当前绑定、取得的位段和已选行保存在调用帧内。分派时仅移交一次位段归属和头部事实。局部选择结束后返回外层继续执行。查表、候选核验和帧操作均计费，包括未命中。移交失败恢复检查点并保留计费。禁止共享可变的最近行缓存或换方向重试。

| 调用内状态 | 转换与检查 |
| --- | --- |
| `SelectorFrame` | 保存父检查点和实例路径。取得有界 `SpanView(start, width, raw)`。父节点读取时标记已消费。前瞻仅留下待消费标记。 |
| `Decision` | 元组仅求值一次。存在性、L 和分支共用固定的 CaseId。借出子区域前检查 L 运算和结束位置。试探事实不发布到帧外。 |
| `SpanClaim` | 仅指定消费者能将待消费标记转为已消费。检查起点和位宽。借用投影不持有可变游标。提交时所有标记都已消费，包括跳过路径。 |
| `BitWriter` | 暂存检查过的写入值和已写掩码。即使位值相同也拒绝重复写入。按位段掩码一次合并。非对齐时保留两端字节的相邻位。 |

出错时保留诊断偏移。撤销试探事实、消费标记、游标和暂存输出，包括边缘掩码。保留已耗预算。帧退出时释放视图。兄弟实例与并发调用分别持帧。仅[接收恢复](#rx-frame)能把符合条件的失败转为有界跳过。禁止换绑定重试。

<a id="count-frame"></a>

#### 10.2.3 RV-05 · 有界计数执行 · 提案

`CountPlan` 属于不可变决策行。它保存计数域、带作用域的计数槽、可选项计划、最小宽度及后继。每次调用的 `RepeatFrame` 保存实例路径、父上界、n、已完成数、游标及检查点。物理索引与结果向量长度分开保存。

- **进入。** 只确定一次决策行。申请存储前检查 n、可用空间和预算。分开表示无列表和选中的空列表。零项时两者都不调度元素。
- **迭代。** 工作前计费。按[§4.7.2](../schema/semantic-contracts.zh-CN.md#count-domain)借用有界子游标。子项可再缩小范围。借用结束后才提交终点并递增物理索引。失败项不得转入尾部解析。
- **退出。** 向顺序节点返回列表精确终点。验证尾部后关闭父区域。各组件事实限定在本项内。通过父检查后才发布。失败时撤销试探项、事实和暂存写入。按[接收恢复](#rx-frame)保留诊断和计费。
- **发送。** 写共享控制字节前验证分支身份、受检项数与计量长度。使用受检整数转换。计量与发送共用所选行。非活动向量不计入长度，也不为其元素计费。

<a id="match-frame"></a>

#### 10.2.4 RV-03/04/05 · 作用域摘要 · 提案

[LD-M](../schema/compilation-design.zh-CN.md#ld-m) 从声明的子类型或投影大小构造 `MatchPlan`。NAS-R05 每条描述使用两个独立存在标志，每个 IE 使用一个在 16 饱和的计数器。声明上限为 15，16 标识首次超限。这些内部观察量不向公开结构值增加字段，也不占用线上 COUNT 槽。

`MatchPlan` 保存解析后的所属作用域、重复边、类型化分支守卫、比较、上限及诊断规则。计划不可变。`MatchFrame` 归属一次调用的一条实例路径，保存有界计数及见证路径。路径采用原始物理索引。借用载荷不跨出子帧。

1. 进入时各计数清零。通过长度、分支、值及出现策略检查后才暂存贡献。跳过项按授权消费范围，不增加匹配。发送时即使计量和写入各访问一次，所选分支也仅贡献一次。
2. 子项退出时按声明顺序执行局部检查。不向兄弟实例发布局部标志。Keep 时仅合并父级所需的贡献。为定位首次超限，每份暂存摘要至多按序保留前 k 条匹配路径。父计数 a<k 时，导致越界的子项提供第 (k−a) 条匹配。仅有最终计数无法定位该项。
3. 所属作用域提交前检查[§4.3.2](../schema/semantic-contracts.zh-CN.md#match-count)。失败恢复检查点，包括已试合并的路径。保留诊断和计费。外层跳过时撤销所有内部贡献。计数饱和不能提前成功、丢弃后续故障或跳过计费。

对固定计划，逐访问边、谓词、合并及见证复制计费。活动路径存储上界为各活动摘要的上限乘最大路径大小之和。拒绝超出配置限制的计划。计数不得存入共享 ProfilePlan，也不得跨调用保留。

<a id="support-plan"></a>

#### 10.2.5 RV-07 · 排除分支 · 提案

`ProfilePlan` 持有 [LD-U 清单](../schema/compilation-design.zh-CN.md#ld-u)。绑定后的分发边选择普通节点或 `Unsupported(CaseId)`。后者是终止结果，无需悬空子节点指针。复用现有 Selector 和存在性检查。共享节点时保留各引用点来源。消息路径、元素索引与费用按调用隔离。

- Decode 验证外框并只获取一次判别值。先执行更早规定的出现次数处置。已忽略的重复项不会进入子节点。命中排除项时报告范围、操作、规则、带索引路径和判定字段起始位。读取排除内容前停止。不得再委托、扫描、跳过或执行兄弟节点。
- Encode 在主体计量前验证所选分支和判别值一致性。缺失或冲突的选择事实按值错误合同处理。即使在计量时，命中排除项也须失败。报告值路径，不虚构位偏移。单独的 Decode 排除不决定 Encode。
- 两个方向命中排除项均回退到调用检查点。丢弃暂存事实、计数器、值、区间及输出，包括较早成功项。不得提交游标或字节。保留已耗预算与诊断。更早的致命错误或扣费失败优先。Load 用 `UnsupportedRequiredConstruct`，已识别的排除项用 `Unsupported`。两者均不得触发 NAS-R01 恢复。

<a id="failure-state"></a>

#### 10.2.6 NAS-R08 · 终止失败与记账 · 提案

将[逻辑检查点](../schema/semantic-contracts.zh-CN.md#fault-contract)与[记账状态](../schema/semantic-contracts.zh-CN.md#charge-contract)分开，二者均归本次调用所有。诊断保留稳定标识与索引，不借用被丢弃的存储。记录失败动作、阶段、类别、适用的维度和有定义的绝对位位置。在改变游标前捕获。保留委托内部原因，原点只转换一次。

| 转移 | 要求 |
|---|---|
| 检查 | 使用已准入的事实。在下次读取前检查算术和包含关系。不得查看下一字节。 |
| 预扣 | 计算全部增量及所需预留，不修改计数器。拒绝时各维均不变。融合操作须保留首个失败子步骤和此前全部扣费。 |
| 暂存 | 改变字节或掩码前先确保撤销记录可用。已计费覆盖和可回退所有权分别更新。子项成功后保留撤销记录直到祖先提交。 |
| 恢复 | 仅绑定的接收处置可撤销子项并前进至已验证终点。保留已耗工作，对跳过和报告计费。额度耗尽时回退整次调用。 |
| 失败 | 释放活动帧、暂存空间及未用预留。保留累计用量、峰值和选定诊断。不得为了报告终止失败再分配或重入委托。 |

Load 不发布部分计划或缓存条目。Decode 不发布部分值、保留数据或终点。Encode 恢复原字节与掩码并丢弃追加数据。使用私有写入器返回向量时，仅在根成功后发布。T8 同时比较公共结果与内部记账轨迹。无需额外公共 API。

### 10.3 解码结果与可选视图

V1 提议每次处理一条完整有界消息。`DecodedMessage` 拥有类型化值、消费位数及必需保留数据。分段流另行裁决。展示视图由结果派生，不改变线缆判定，也不引入新的协议操作。

工具输出使用字段名、显式分支名、有序数组、大写十六进制字节和十进制字符串形式的 64 位整数。省略缺席字段，保留 false、零和空值。保留逻辑位数。诊断视图在采集后可附加 `SEQUENCE`、`CHOICE`、`SEQUENCE OF`、T/L/V 分段和偏移。禁止从规范化重编码反推原位置。未采集则标明不可用。展示原始字节须显式开启并单独限长。

选择 `short` 分支且值为零时，候选 JSON 为 `{"mode":{"short":0}}`。可选 `mode` 缺席时得到 `{}`。合成 TLV `21 01 00` 的诊断记录可写为 `SEQUENCE / mode / CHOICE short / T[0,8) L[8,16) V[16,24)`。展示结果本身不保证无损回放。

<a id="ordered-runtime"></a>
#### 有序布局执行 · 提案

应用 [C1–C4、C6 合同](../schema/semantic-contracts.zh-CN.md#six-layout)。候选设计不含 Placement 处理器、锚点查找表、跳转指令或旧 Schema 转换器。在 ProfilePlan 绑定不可变掩码、来源位置、子项顺序、终点表达式和检查。活动游标、父界、暂存归属、实例路径及检查点仅放在 CallState。

复用[失败协议](#failure-state)。子项成功合入父事务日志。在父层退出检查和计费成功前保留父检查点。中止时恢复暂存字节并保持邻位。累计用量与峰值证据独立于日志。融合读取必须保留规范动作的首个被排除位及有序预扣费。不能证明时禁用融合。

<a id="minimal-runtime"></a>
### 10.4 六类执行构造 · 提案

在 Load、Decode、Encode 内落实[§§4.9–4.12](../schema/semantic-contracts.zh-CN.md#minimal-core)。MessageEntry 和 DispatchTable 保留为不可变绑定数据。以下动作不额外收取节点进入费。

- C4 通过 plan::dispatch 查询作用域索引。在本次调用内冻结证据与目标。按规范顺序计实际探测。即使局部选择允许优先级，注册入口仍要求唯一匹配。
- 消息边在进入前检查深度、帧存储及回滚容量。共享定义不能缓存调用者路径或返回位置。所有出口均释放帧。留下的值仍计入父级存活量。
- C1 先检查字节范围再借用、分配或写入。新增物理覆盖只计一次，工作步、分配及并发存活量分计。视图替换复制时须保持可观察计费和生命周期。
- 只有 C10 调用 adapter::handoff。交接前预留，推进前检查响应，子项失败也按 §7.3 对账。后续尾部错误撤销暂存数据，保留调用记录和已耗用量。计划不接受已停用标签、兼容解析器或间接执行表。

<a id="basis-runtime"></a>
### 10.5 在区域内执行槽投影 · 提案

采用 [LD-B](../schema/compilation-design.zh-CN.md#ld-basis) 和 [IR-P1–P6](../../verification/formal/formal-verification.zh-CN.md#basis-proof)。投影保存在不可变 C4 数据中。仅在当前帧按需求取证。直接布尔量确定结果无需再次查表。No 暂存缺席状态并跳过子项。Yes 仅在选定子项成功后暂存。错误保留字段位置。No 不创建虚构值、帧或物理出现。

C3 在进入正文前设置已检上界。上界仍然有效时，C2 处理本层尾部和有序检查。成功后返回 C3 处理外层尾部，恢复父上界再继续。失败保留原见证，回滚子状态并保留费用。即使游标与前一动作相同，也按实际失败动作判定资源耗尽。流式检查不能提前发布或改变失败顺序。

<a id="closure-runtime"></a>
### 10.6 跨参数边界的所有权 · 提案

按 [LD-PARAM](../schema/compilation-design.zh-CN.md#ld-param) 枚举不可变图。深度、存活及环检查均须计入可选尾部边。辅助操作仅在所有者的调度位置执行。禁止在表内另建解释器、使用 Profile 提供的动态执行对象或恢复回调。

对带键的 C6 出现，先预扣尝试，取一次 C4 证据，进入正文前验证所选外框。绑定当前物理序号，再应用局部事件规则。预判 Skip 不进入正文。遇到列明的局部违规时撤销正文检查点，保留费用并只结算一次排除跨度。Keep 暂存带序号的槽及允许的事实。变更前检查投影容量。外层检查点覆盖两种结果。后续故障不返回前缀。行规则不能恢复拒付。

发送时验证成员、方向和顺序，按所绑定的依赖顺序测量，由指定所有者写出。测量时再次调用委托、排序改变稳定出现顺序、融合退出动作改变拒付位置时，除非独立调度明确允许，否则拒绝。按[证明方案](../../verification/formal/formal-verification.zh-CN.md#closure-proof)在各受检动作处比较完整前缀。

<a id="quant-runtime"></a>
### 10.7 计量实际工作 · 提案

[有限比较](../../validation/nas/nas-schema-mapping.zh-CN.md#quant-nas)属于设计实验。未来执行记录须区分位置和访问次数。记录操作、阶段、帧、所有者、规则、需求向量、获准扣费、首错和发布决定。计入缺席路径、失败尝试、帧生命周期及存活峰值。物理覆盖与重复观察同一跨度的工作量分开计量。

评估合并相邻可选判定时，先用刚好足够及不足的预算回放新设计规定的调度。固定索引可以共享选择证据，但不得读取不活动子项、跳过计费转移或提前报告诊断。先核对输出、保留值及故障，再测量耗时。记录仅用于内部，不改变公共 API。

<a id="budget-runtime"></a>
### 10.8 融合时保持逻辑计费 · 提案 / 未实现

遵循 [LD-BUDGET](../schema/compilation-design.zh-CN.md#ld-budget)。一次物理查表可以提供多次判定。在 CallState 中单独推进逻辑计费位置。不得提前预扣总和。每次请求按[语义合同](../schema/semantic-contracts.zh-CN.md#charge-contract)第 7 节处理后才可产生效果。首次拒付即停止。保留原出现实例与源位置供回退使用。

两个单位请求融合后若只剩一个单位，应先扣除第一个单位，再到达第二次请求。若第一项自身拒绝，绝不发起第二次请求。按前缀对照普通计划与特化计划，含双方均拒付的情况。实测时间与峰值存储独立于逻辑费用报告。公共 API 与生产代码不变。

<a id="schedule-runtime"></a>
### 10.9 执行已选模板 · 提案 / 未实现

采用[编译绑定](../schema/compilation-design.zh-CN.md#ld-schedule)。只共享不可变操作数与位置标识。出现实例、当前逻辑位置、临时选择和检查点均留在 CallState。B 的成对结果必须跨子项返回保留，不能泄漏给其他实例。C 的局部分支可使用固定目标。按 A 的相同顺序执行前置检查、扣费及动作。禁止进入未激活的正文或在前项失败时发布后项。

计算峰值时父项仍然存活。计入 B 的待用投影与恢复位置、C 的模板临时量及额外栈或分配器容量。新增可观察分配或深度的目标必须满足[同一账本合同](../schema/semantic-contracts.zh-CN.md#schedule-contract)，否则不启用。后续分别评估冷启动 Load 和重复执行。在同一工作负载上记录常驻计划与共享代码字节数、临时空间峰值、分支次数和延迟。正确性比较保留全部拒付与回退。

<a id="storage-runtime"></a>
### 10.10 ProfilePlan 物理表示 · 提案 / 未实现

由一个计划所有者持有不可变连续表，使用类型化索引。即使宽度相同，也区分 TypeId、NodeId、FieldId、绑定和来源索引。表引用相对于所属计划。内联操作通过使用映射保留稳定逻辑 ID。本设计无需每条边独立引用计数或每个字段单独堆分配。

[规模实验](../../validation/nas/nas-schema-mapping.zh-CN.md#storage-nas)假设每字 32 位。下表是打包假设。尚未固定 Rust 原生布局或持久化格式。

| 记录 | 字数 | 候选内容 |
|---|---:|---|
| 类型 | 6 | 身份、字段起点与数量、正文或空标记、参数引用、来源 |
| 节点 | 4 | 种类与标志、类型化操作数引用、子项或区间引用、逻辑位置 |
| 字段 | 8 | 字段号、所有者、声明类型、参数块、子项或内联操作、顺序与标志、方向绑定基址、来源 |
| 方向绑定 | 3 | 读写策略、作用域与外框参数、后续执行或处置 |
| 分派行 | 3 | 规范化键引用、目标、策略或逆向链接 |
| 规则 | 6 | 身份、种类与状态、操作数起点与数量、邻接引用、来源 |
| 参数 | 2 | 类型化标签与标志、立即值或已解析引用 |
| 支持索引 | 3 | 来源入口、规则、裁决引用 |

变长操作数使用指向相应表的受检区间。大常量另存。索引不能代替被引用的实际载荷。缩窄前拒绝溢出。边界检查后才转为宿主索引。不依赖指针布局、枚举填充或未对齐的原生读取。类型化规则与必需来源在计划存活期内保持可达。临时去重表计入 Load 峰值，不计入稳态。

验证时分别记录实际记录大小、对齐、长度、容量、保留的描述符与字典字节、分配器开销、构建峰值及每次调用峰值。比较单句柄与多句柄同时存活的情况。共享分配只计一次。缓存命中节省物理工作时仍保持逻辑扣费。

## 11. 整体工程设计验收（不是 Lean 验收）

本地 Rust 切片不是整体实现门禁。只有满足以下条件，完整通用设计才可进入实现：
- 输入/输出类型和单位无歧义；
- 状态转换和所有权规则明确；
- 成功、失败、边界和组合示例完整；
- 不与相邻构造器规则矛盾；
- 错误和原子性行为明确；
- 对应 Rust API/模块边界清楚；
- 测试能够区分正确实现与看似合理的错误实现。

Lean 编码和通用定理是未来可选增强，不是整体工程设计验收的前置条件。仍需 Owner 接受并明确授权。

## 12. 首个 Wire 设计参考

首个底层设计示例的详细合同见 [Wire Primitive、Primitive 字段与 Sequence](wire-primitives-design.zh-CN.md)。使用它检查通用定义是否一致。WIRE-001..WIRE-020 是设计验收示例，不代表在完整通用设计被接受前已获准实现该切片。

## 13. Primitive POC 状态

POC 目前具有 BitRegion 有界读写路径、对零宽度/超宽度/越界值的显式拒绝、带检查的 Bit 容量算术，以及写失败原子性的负向测试。这仍是微基准/语义 POC，不是生产通用 Codec。只有针对精确源码提交的 Actions 运行实际执行扩展测试后，才能将其视为已验证。

## 14. 现有 NAS Schema 是起点

`examples/` 的 NAS 和 NEWNAS 固定快照仅用于提取需求及反例。新 Load 只处理新源合同。逐条记录新声明或不支持原因，不要求读取旧描述符。

不得增加 Schema 特定 Runtime 分支。不能仅因 Rust API 不方便就要求 Schema 修改。真实源表达能力缺口必须单独记录，并在获准实施前通过最小修改流程解决。
