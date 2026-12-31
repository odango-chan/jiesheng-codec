> **职责范围：** 本文只负责 Rust API、值模型、展示投影、所有权、错误、资源和精化映射。线上格式和构造器语义由 [semantic-contracts.md](../schema/semantic-contracts.zh-CN.md) 唯一负责。本文将当前提出的工程合同映射到 Rust，不得自行创造或重新定义协议行为。

# Rust Runtime 设计

[当前证明义务](../../verification/formal/traceability/TRACEABILITY.md#assurance-map) · A7-COMMON-003 · A7-COMMON-004 · A7-COMMON-005 · A7-COMMON-006 · A7-COMMON-007 · A7-COMMON-008 · A7-COMMON-009 · A7-COMMON-010

**状态：** 设计基线，待评审  
**日期：** 2026-12-31

[一次调用](#runtime-flow) · [值模型](#value-model) · [物理表示](#value-storage) · [格式化输出与三种协议示例](#formatted-output)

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
| layout | Sequence、Choice、Repeat、Nested、有界 Region |
| rules | Wire-executable Condition、Presence/布局规则、Length/Count、带 Scope 的引用；保留但不执行 semantic-only 条件元数据 |
| placement | 编译后的 Anchor/Segment ProfilePlan 和静态唯一性检查 |
| value | 动态 Protobuf/Value 映射和 Presence 保持 |
| presentation | [只读视图](#formatted-output)、位置投影、可见性及展示额度 |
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

以下是设计和后续实现的依赖顺序，不代表当前已获准开始生产实现：

1. 带检查的 Wire Cursor 和 Bit/Byte Primitive；
2. DescriptorSet 解析和自定义选项保留；
3. 规范化 CoreSyntax 和 Load 检查；
4. 固定及顺序布局；
5. 有界变长字段；
6. 共享 Bit 和 Discriminator/oneof；
7. Condition/Presence 引擎；
8. Repeat/Nested Scope；
9. 有序掩码与 C4 入口选择；
10. NAS 适配器和真实 DescriptorSet 一致性；
11. NAS 通用边界稳定后再做 PFCP 适配器。

每一步都需要独立语义示例、正向/负向/边界测试、工程设计合同映射和精确 HEAD CI。不要一次性进行大规模移植。

## 8. 设计与证明同步

每个 Rust 模块和对外可观察行为都必须映射到已接受的工程设计需求及源 Schema 构造。实现某条语义路径前，先确定其源 Schema 选项、设计章节、状态/错误/边界合同、Rust 类型/函数和验收测试。在共享追踪台账中记录精确 Rust 模块/类型/函数及提交。若存在可选 Lean 模型，可以关联，但它不是完成整体工程设计的前置条件。

若代码揭示设计不完整，不得静默发明行为。应在边界停止，记录缺失决策，并在把行为视为受支持前获得明确合同更新。获准的原型必须隔离并标记 **PROTOTYPE — NOT CONTRACT**。实现后，将 Schema/Rust/测试 Diff 一并评审，并记录精确 HEAD CI 和兼容性影响。若变更语义已有 Lean 工件，应将其作为额外证据检查漂移。参见[通用 Codec 设计 Agent 指令](AGENTS.md) §12，以及[形式化验证 Agent 指令](../../verification/formal/AGENTS.md)。

## 9. 面向实现的语义映射

数学合同是设计工具。Rust 实现必须由显式状态和所有权合同驱动，而不是机械翻译记号或复制 Go 控制流。

### 9.1 Core Rust 表示

以下是建议表示。名称可在实现时调整，但不变量必须保持。

| 语义概念 | Rust 表示 | 必须保持的不变量 |
|---|---|---|
| Octet | `u8` Newtype 或已验证字节边界 | Rust 类型保证值在 0..=255 |
| Wire | Decode 借用 `&[u8]`；Encode 完成后拥有 `Vec<u8>` | 不进行无界读取；失败不暴露输出 |
| BitPos | `BitPos(usize)` | 单位为 Bit；只用 checked arithmetic |
| Region | `Region { start: BitPos, end: BitPos }` | 左闭右开；start ≤ end ≤ 父/线上边界 |
| Cursor | `Cursor { pos, region }` | 每次读取前检查 Region |
| FieldId | 稳定的源/消息/字段身份 | 不与运行时重复索引混淆 |
| InstancePath | 小型拥有型路径或栈局部路径 | 区分重复实例 |
| Presence | `Absent \| Present(T)` | Present(default) 与 Absent 不同 |
| Knowledge | CallState 内部显式 enum | NotYetAvailable/矛盾不能转成 false；不存在调用方缺失状态 |
| ProfilePlan | 不可变拥有型图，必要时由 `Arc<ProfilePlan>` 共享 | 不存每次调用的可变 Cursor/事实环境 |
| CallState | 每次调用派生的事实环境、Cursor、Budget 和临时值 | 并发调用隔离；不接收调用方协议 Context |
| Write ownership | Bit mask/区间所有权元数据 | 活动字段不能静默重叠 |
| Budget | 类型化限制和用量计数器 | 带检查、单调、维度明确 |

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

<a id="policy-refinement"></a>
**A7 的选择与执行。** 沿用[语义合同 §16.3](../schema/semantic-contracts.zh-CN.md#execution-adequacy)。将获准策略及成本版本绑定到受检计划或构建配置，调用状态独立。若已有接口通过 MessageValue 表达选择，须逐项保留分支、显式零和缺席。不得为修复映射缺口自行增加参数。Decode 使用线缆判别证据，不能依靠哈希遍历顺序猜测。

验证每个出口的返回值、错误和回退。预扣失败时核对拒付动作、位置及之前的费用，包含已恢复的子节点。绑定具体 Rust 路径时，先固定策略再比较输出。单测某次返回值属于允许集不能证明策略一致性。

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
    facts: FactEnv,
    values: &'a MessageValue,
    writer: BitWriter,
    budget: BudgetState,
}
```

构造器实现遵循同一顺序：
1. 使用前校验 Plan，并从当前输入/值推导必需事实；
2. 用 checked arithmetic 派生有界子 Region；
3. 在相应读取/写入/分配/迭代前扣减预算；
4. 在隔离子状态或 checkpoint 中执行子节点；
5. 校验精确消耗和所有权；
6. 只有成功后才提交子值/Cursor/输出。

内部可以使用 checkpoint/rollback，但公共 API 失败时不能暴露成功的部分结果。不能为了原子性在每个节点复制整个输出缓冲区；应选择栈作用域 Writer checkpoint 或分阶段 Region buffer，并进行基准测试。

### 9.4 构造器到模块的映射

| CoreSyntax | 主要 Rust 模块 | 关键实现职责 |
|---|---|---|
| Primitive | wire/value | 带检查的标量和 Bit 字段访问 |
| Sequence | layout | 有序子节点执行和 Cursor 传递 |
| BoundedRegion | layout/wire | 前缀、子 Region 和尾部策略检查 |
| Choice | layout/rules | 确定性 Selector 和分支执行 |
| C5 → C4 | rules/value | 方向相关条件和 Absent/Present |
| Repeat | layout/budget | 有限终止和每实例身份 |
| C2 + C1 | layout/wire | 后继游标、段归属、精确覆盖 |
| C8 → edge | layout/value | 子 Scope、消息身份和父状态恢复 |
| C9 → C1 | layout/value | 精确有界原始字节保留 |
| Delegate | adapter | 有界接口及错误/预算对账 |
| C11 → C4 | profile/load/layout | 注册表校验和消息 ProfilePlan 选择 |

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

## 10. Runtime 设计依赖顺序（仅设计）

以下是完成 Runtime 设计的依赖顺序，不是实现授权。生产 Rust 编码前必须完成并评审全部通用设计合同：

1. **Wire Primitive：** checked Octet/BitPos/Region/Cursor、固定宽度读写、MSB-first 位访问、显式标量字节序。
2. **具体语义示例：** 同 Octet 字段、非对齐字段、值域上下界、截断、越过父边界、相邻位保持。
3. **事务执行合同：** 小型不可变 ProfilePlan，由 Sequence 和 Primitive 组成；对同一 Fixture 做 Encode/Decode，并独立断言字段及消耗边界。
4. **Descriptor-to-ProfilePlan 映射：** 加载一个真实 DescriptorSet，精确说明字段/选项如何编译为 ProfilePlan。
5. **变长 Region：** 增加一个带长度前缀的有界子节点，并测试溢出和截断。
6. **Presence/Choice：** 只有真实 Schema 示例关闭了条件可用性和 Selector 语义后才加入。
7. **Repeat/Nested：** 增加有限边界和 Scope 测试。
8. **有序布局** 按[组合矩阵](grammar-coverage.zh-CN.md#composition)检查后继、重叠、空洞和条件归属。
9. **NAS 源映射：** 将现有完整 NAS DescriptorSet 和代表性真实消息映射到完整通用设计，记录独立字段/字节预期。
10. **PFCP 源清单：** 独立映射 PFCP framing 和 IE 语义；设计冻结前识别复用和真实通用缺口。只有整体门禁通过后才实施 PFCP Adapter。

每项设计都必须记录精确支持和不支持语义。固定宽度原型可用，只能证明该子集，不代表完整通用设计已闭合。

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

首个底层设计示例的详细合同见 [Wire Primitive、Primitive 字段与 Sequence](wire-primitives-design.md)。使用它检查通用定义是否一致。WIRE-001..WIRE-020 是设计验收示例，不代表在完整通用设计被接受前已获准实现该切片。

## 13. Primitive POC 状态

POC 目前具有 BitRegion 有界读写路径、对零宽度/超宽度/越界值的显式拒绝、带检查的 Bit 容量算术，以及写失败原子性的负向测试。这仍是微基准/语义 POC，不是生产通用 Codec。只有针对精确源码提交的 Actions 运行实际执行扩展测试后，才能将其视为已验证。

## 14. 现有 NAS Schema 是起点

Runtime 设计必须对照 `examples/` 下固定的本地 NAS 和 NEWNAS Schema 快照。不要设计替代协议 Schema。必须定义如何加载 vendored Descriptor 输入和类型化选项、如何规范化、如何表示为 CoreSyntax，以及何时接受或拒绝。

不得增加 Schema 特定 Runtime 分支。不能仅因 Rust API 不方便就要求 Schema 修改。真实源表达能力缺口必须单独记录，并在获准实施前通过最小修改流程解决。

<a id="runtime-flow"></a>
## 15. 一次调用结束后还留下什么？

**提案 · #9 / #43 · 2026-12-31。** 基于 dev `43dc15b1` 的[逻辑组件](architecture.zh-CN.md#output-boundary)，细化所有权与观察方式。结果仍由[语义合同](../schema/semantic-contracts.zh-CN.md#effective-occurrence)裁决。#9 收口前须核对 #7 和 #8。#10 独立评审和 Owner 验收尚未完成。

假设两个列表元素内容相同，共用一份编译后的正文。接收方保留第一项，按规则忽略第二项。两项各自占用了哪些字节？计划节点无法区分这两次出现，生成对象里可能只剩一项。为此区分以下生命周期。

| 所有者 | 构造与访问 | 释放或发布 |
|---|---|---|
| Load → ProfilePlan | 检查描述符身份、版本、入口、能力和静态来源绑定。共享不可变类型正文。即便内联，也保留每个使用点到源出现位置、角色、分支和线缆所有者的映射。 | 发布完整准入计划或返回加载错误。计划句柄维持元数据生命期。计划不含报文输入和调用状态。 |
| Decode → CallState | 借用稳定的有界输入。独占帧栈、受检游标、事实、核心预算、暂存值和必需证据。每个子项记录区域、返回点及事务检查点。 | 退出检查通过后才向父级提交。根成功才发布解码结果。根失败则丢弃暂存数据，返回指定错误。 |
| Encode → CallState | 测量和写出使用同一份稳定的可写值和断言。按计划规定的顺序检查，遵守写入归属。 | 覆盖检查通过才提交字节。失败释放写入器。展示数据不参与编码。 |
| 结果 → 适配器 | 持有不可变的已提交值和必需观察。在核心限额内复制需要带出调用的数据，或持有已计费的不可变所有者。可编辑 PB 对象与快照分离。 | 最后一个引用释放后回收对应资源。导出对象不得引用栈帧、可变 Python 缓冲区或已复用的索引。 |

子项恢复先回到检查点。只有获准的处理者可提交规定的留存证据，并在已确认的终点继续。保留已消耗工作和峰值。失败探测不留下可见子值。即便展示采集仍有余额，核心预算耗尽也按核心失败规则处理。各次调用独占事务与采集状态，因此可共享计划并发执行。

<a id="value-model"></a>
## 16. Value Model 与 PB 边界

沿用[值映射合同](../schema/semantic-contracts.zh-CN.md#value-bridge)。Decode 成功时 `DecodedMessage` 表示 `(X,K,R)`。X 是生效的类型化值。K 只表示约定单位下的精确消费终点。R 包含必需观察和诊断。物理出现序列在语义上记为 W，无需完整物化。第 17 节的可选展示记录不能取代 R。

| X 中的形状 | 身份与投影 | 区分用例 |
|---|---|---|
| 叶值 | 绑定声明类型和精确值。位串保留有效位数及顺序，八位组串保留字节，枚举保留数值身份。需要保留的接收原码另存 R。 | 长度为零的字节串已出现。规范化的枚举名称无法还原备用接收码。 |
| SEQUENCE | 按声明顺序，以稳定使用点身份定位字段。需区分存在性时使用 `Absent` 或 `Present(value)`。 | 显式零和空消息都不同于缺失。执行期暂不可知不能当作缺失。 |
| CHOICE | 分支身份与载荷成对保存。映射到相应 PB 分支。即便载荷相同也保留调用方可选的表示。 | 选中空分支不同于可选选择未设置。必选分支未选则失败。 |
| SEQUENCE OF | 保留生效顺序及重复值。可选容器的存在性在向量外表达。以父级内的逻辑下标定位每个保留项。 | 物理处置依次为保留、忽略、保留时，物理 0、2 对应逻辑 0、1。中间项没有值下标。 |
| 有界或委托内容 | 只有声明的执行实际返回类型化子值时才挂接。按自身类型保留有界的不透明字节。 | 可识别的前缀不授权调用另一解码器。 |

**绑定裁决。** 核对生成类与准入描述符和入口。按绑定表查字段号、oneof 分支及存在性能力。裸 repeated 会合并缺失和已出现的空列表。若合同区分两者，就需要带存在性的容器，否则在准入时拒绝该绑定。隐式标量也做同样的碰撞检查。读取默认值无法补回丢失的证据。PB 对象自身无需承载 K 或 R。结果适配器须同时保留合同承诺的 K 和 R 投影。参见[既有 NAS 审计](../../validation/nas/nas-schema-mapping.zh-CN.md#pb-scalar-presence)。

**编辑。** 发送对象读成可写 X 和内部断言 H。各使用点沿用 `Input`、`OutputOnly`、`Checked`、`ImplicitAssertion`。将接收结果显式转换成新的可编辑值时，从无断言开始。直接提交带检查的对象则保留显式断言，包括零。两字节改为三字节后，派生长度变成 3。显式断言 2 会冲突。原快照中的接收长度仍为 2。不得把新 PB 值套用到旧位置，也不得让忽略的 IE 自动复活。新建发送消息不依赖接收历史。

<a id="formatted-output"></a>
## 17. 一次 Decode 如何产生多种格式化输出

### 17.1 证据和生命期

格式化器只读同一次调用的结果投影。它没有游标、写入器、规则求值器或委托入口。值视图只需 X 和匹配的类型元数据。线缆视图额外要求每条展示结论都有可核对的证据。可选采集记为 `Detail`。即便关闭 `Detail`，R 仍须按约保留。`Detail` 仅属于本次结果。不得按类型名、缓存计划索引或字节相等拼接。

| 记录 | 解释规则 |
|---|---|
| 快照 | 绑定计划版本、入口、输入所有者、调用和可见性策略。保留切片时持有不可变所有者或有界副本。若锁定整块存储则按整块计费。最后一个结果或视图释放时回收。 |
| 出现实例 | 以父实例、源使用点和该处从零开始的物理序号为键。记录处置及可选的 X 逻辑路径。保留所选分支及已观察选择依据的引用。引用选择依据不再次消费对应位。 |
| 外框和片段 | 记录声明形式、适用的 T/L/V、计数、填充或数据片段及各自源所有者，保留片段顺序。区分原始、解释和派生事实。纯派生事实没有物理区间。容器汇总子项，不增加写入者。 |
| 恢复 | 只把已提交的证据关联到处置。分别保存诊断路径、有定义的首错位置、证据终点和恢复点。跳过的字节只能按授权展示为原始证据。 |

沿用[线缆坐标](wire-primitives-design.zh-CN.md)。每个片段按值顺序列出绝对位半开区间 `[start,end)`，每个展示字节从最高位开始。保留间隙。连续子区从位 b 开始时，局部 `[i,j)` 经受检加法和父区包含检查后映射为 `[b+i,b+j)`。分片内容与各映射段分别求交、换算。无法确认映射时，标注坐标系并显示局部位置，或注明绝对位置不可用。不得虚构连续区间。Dump 行按绝对字节、位位置和记录序号排序。短横线表示该位在当前片段之外。

### 17.2 采集与发布

1. **默认关闭。** 不构造 `Detail` 或展示树，不为展示单独保留输入。事后请求可使用 X、K、R 中已有的事实。缺少详情时报告 `unavailable`。不得重新解析或调用委托补齐。
2. **执行前选择采集。** 为采集工作量、记录数、深度和留存存储单独安排有界额度。随当前作用域暂存和回滚，仅保留恢复规则批准的事实。根成功后才发布 `Detail`。根失败只返回规定的核心错误，不发布局部值或 Dump。
3. **隔离。** 每项可选动作先预扣。拒付或可处理的分配失败时停止采集，丢弃 `Detail`，释放可选存储，核心成功后另报 `limited`。核心检查、计费、峰值、恢复和首错不变。另行限制含分配器开销的合计物理存储。若无法保证隔离，则执行核心前关闭采集。不得挪用核心预留。
4. **提交后渲染。** 核对快照身份。序列化标签、派生摘要、原始字节或诊断前先应用可见性规则。可见性未知则默认隐藏。父子重叠视图及十六进制列须同步遮蔽。限制遍历、深度和 UTF-8 输出字节。超限返回 `limited`，不交付残缺文档。快照不匹配或渲染失败仅产生视图错误。已提交结果仍可用。

**视图选择。** 值 JSON 与值树按 X 遍历，无需采集。详细 JSON 与详细树将生效项通过逻辑路径连接到物理实例，单列获准显示的忽略项。逐位 Dump 还需要实际位片段。按请求区分 `complete`、`unavailable`、`limited` 和视图错误。遮蔽是单个可见性决定，完整性相对于批准的视图判断。只有值时请求 Dump 应报告详情不可用，不能静默退回值树。

### 17.3 同一字段的三种投影

下例是按 [NAS 2.4.0 / v8 快照](../../../examples/README.md)中 [AuthenticationRequest](../../../examples/NAS/schema/nas_5gmm.proto) 构造的可展示片段。`7E 00 56 07 02 00 00` 仅用于检查布局，不主张鉴权过程合法。JSON 和结构树摘取 ABBA，Dump 多显示前一字节。

**JSON 提案。** 使用有序子项数组、显式存在性、所选分支和带类型叶值。精确整数用十进制字符串，八位组串用大写十六进制，位串另存位长。纯值 JSON 省略线缆部分。详细 JSON 按出现实例附加证据。隐藏、缺失、不可用分别标记。本提案只规定展示投影，不承诺接收 JSON 输入。

```json
{
  "kind": "SEQUENCE",
  "name": "AuthenticationRequest",
  "children": [{
    "name": "abba", "presence": "present",
    "wire": {
      "ordinal": 0, "form": "LV",
      "pieces": [
        {"role": "L", "bits": [[32, 40]], "observedOctets": "2"},
        {"role": "V", "bits": [[40, 56]], "hex": "0000"}
      ]
    }
  }]
}
```

**结构树与逐位报文展示**

```text
AuthenticationRequest  SEQUENCE
  abba[0]  LV
    L  2 octets     [32,40)
    V  00 00        [40,56)

3>  07  0000----    spare
        ----0111    ng_ksi
4>  02  00000010  L abba[0]  2 octets
5>  00  00000000  V abba[0]
6>  00  00000000  V
```

字节 3 的两个掩码分别覆盖 `[24,28)` 和 `[28,32)`，各位恰好一次。接收时观察到的 L 独立于下次发送。删去最后一个字节后，值区只有八位可用。展示层不能补足另八位，也不能宣称 LV 完整。

### 17.4 评审反例

以下 PFCP 和 NGAP 用例只从 2026-12-29 的示例提取展示需求。除注明位外，偏移均为从零开始的字节。无需收录抓包载荷，不据此认定互操作性或新增协议支持。

| 用例 | 预期投影 | 应拒绝的简化 |
|---|---|---|
| NAS · [#39 有界示例](https://github.com/odango-chan/jiesheng-codec/blob/c63547ff65592695b09b5761456d9f9b7e9e8a84/docs/validation/nas/nas-schema-mapping.zh-CN.md#a4-repair) | 在获准恢复的 QoS 用例中，首错在位 84，证据止于字节 11，恢复至字节 12。独立检查父区前提。 | 把位 96 标为首错，发布已回滚的子值，或父区截断仍假设可恢复。 |
| PFCP · Session Establishment Request | 偏移 0 的 `0x21` 分位展示标志。两个 Create PDR 组的 T/L 头起于 52、212。长度为 156、157，对应 V 区 `[56,212)`、`[216,373)`。嵌套 PDR ID 的值区为 `[60,62)`、`[220,222)`。保留两条父路径和各自的嵌套 TLV。 | 按 IE 类型建唯一键会合并两组。把四字节头算入 V 会错移第二组边界。 |
| NGAP · initialUEMessage | 保留 `initiatingMessage` 的 CHOICE、首字节掩码 `000-----` 和 `---00000`、偏移 1 的 procedureCode、偏移 2 的 criticality，以及开放值和按序排列的 protocolIEs。各项展示 id、criticality、value。本例 NAS-PDU 长度位于 17，载荷为 `[18,63)`。若已获授权的嵌套结果存在，局部位 0 映射到根位 144。否则保持不透明字节。 | 将首字节全部归给 CHOICE，把对齐位解释为字段，或假设每个 NAS-PDU 都有解码子树。 |

[验证方案](../../verification/formal/formal-verification.zh-CN.md#output-proof) · 公共结果类型、披露策略、分配上限和序列化版本留给 #9、#43 和 #13 评审。尚未实现或冻结格式。

<a id="value-storage"></a>
## 18. X 的物理表示 · 设计评审

**提案 · #9 / #43。** Decode 成功后应保留什么物理结构，才能支持后续独立的 Encode？三种方案都须保留相同的[逻辑区分](#value-model)，包括调用方选择。[NAS 审计](../../validation/nas/nas-schema-mapping.zh-CN.md#value-cost)提供结构输入，[验证方案](../../verification/formal/formal-verification.zh-CN.md#storage-proof)规定反例和拒绝条件。Rust 布局、依赖和 API 均未冻结。

### 18.1 哪些成本随表示改变？

计划持有不可变元数据，包含内联字段的源使用点。生效实例归各次调用所有。为已出现的字段或选中的分支保留局部槽。缺失不占槽。空容器若需区分存在性，仍占一个槽。下列计量对象是已提交且不含撤销项的不可变快照。事务在提交或回退前另需暂存空间。

单根内，M 统计消息实例，含空消息。N 统计至少有一个已占字段的消息。F 统计已占字段，含列表容器。L 为非空列表数，E 为元素总数。U = F + E。消息型元素计一个元素和一个消息，其字段计入该消息。选中的分支占一个字段。oneof 不另加包装。首轮按八字节对齐、64 位指针、精确容量计算。根头计入字节且内嵌在结果中。分配次数只计结构堆块。

| 候选 | 明确的计价假设 | 存活字节 | 堆块 |
|---|---|---:|---:|
| A · 动态 PB | 每个消息的描述符句柄和字段向量共 32。稀疏有序项的键与标记 8，值 24。每个子消息独立装箱。列表元素 24。 | 32M + 32F + 24E | M − 1 + N + L |
| B · 类型化 Value Tree | 每节点 24，其中身份和标签 8，载荷或拥有型切片 16。子节点放在父切片内。非空记录和列表各有一块子存储。 | 24(1 + U) | N + L |
| C · 索引式紧凑存储 | 根、所有者句柄及表状态预留 64。每槽 16，含 32 位计划内键、32 位后继索引、64 位立即数或两个受检的 32 位操作数。容器记录首子项和数量。 | 64 + 16U | U > 0 时为 1，否则为 0 |

这里比较三个明确的设计假设。没有给具体库断言尺寸。动态 PB 若使用池化，或树采用更小标签，须重新计价。动态实现若另需存在性表，也要计价。三者均须另计变长载荷后备存储、额外元数据、保留输入、R、可选 Detail、暂存、转换缓冲及分配器成本。共享分配按完整保留容量只算一次。精确容量假设数量已知。若需预扫描，须独立说明成本及正确性。

### 18.2 访问、构造与失败

| 操作 | A | B | C |
|---|---|---|---|
| 在 w 个字段中定位 | 绑定 PB 键二分及描述符解析 | 局部槽二分 | 无索引时至多检查 w 项 |
| 从零开始取第 i 项 | 直接 | 直接 | 从头至多访问 i + 1 槽 |
| 顺序遍历 | PB 键关联使用点 | 遍历类型切片 | 单次沿受检索引遍历 |

A、B 按计划的查找顺序存放，声明顺序另由计划绑定。不能用 PB 字段号推测线缆顺序。C 应沿列表单次前进。32 个元素若逐项从头查找，访问次数从 32 增至 528。深度 h 的查找成本按层累加。计划可缓存字段绑定，不能缓存另一次调用的元素下标。按 C 的计价，稠密目录每个索引位置至少另需四字节。空洞与父级偏移另计。

**C 的不变量。** 槽绑定到唯一结果所有者和计划版本。预留空链接值，缩窄前检查索引、长度、偏移及乘积。变长字节用单个自有字节区内的有界范围表示，或另计分段表。核对数量、可达性、无环性及分支归属。暂存子项提交前不可见。对改动过的父级保留原尾项、链接、计数及存储水位。回退先恢复它们，再释放后缀。句柄不能跨回退复用。已分配容量可能仍存活，已付工作及峰值保留。乱序插入、排序和最终压紧都要单列工作量和暂存上界。

若承诺的用例超出窄索引能力，须提供经验证的宽表示，或在准入时排除该配置并重审覆盖。不能把索引耗尽当作忽略 IE。从容量 c 翻倍到 2c 时，搬迁期间可能同时持有 3c 个槽。上界须计入这段时间及失败尝试。不能为适配存储而静默缩小承诺输入域。

### 18.3 保真与转换

**存在性。** A 先确认反射路径能区分约定状态，再读取默认值。B、C 用槽是否存在表示成员存在性，用稳定分支身份记录选择。若合同要求，三者都须区分已出现空列表和缺失。入口若经隐式 PB 标量或裸 repeated 丢失信息，任何内部布局都无法还原。须采用相容的显式载体，或依第 16 节拒绝该绑定。断言 H 与接收证据 R 分离。

**Python PB。** 直接适配时每个已占字段及列表元素各访问一次。转换前绑定描述符和类身份。A 可复用动态字段元数据。B、C 使用计划绑定的 PB 句柄。三者都不能与 Python 生成对象直接共用对象身份。保留已选空子项、带类型的零和列表顺序。导入检查提交的键、分支、存在性、边界和断言，再用稳定值测量和写出。导出先私下构建对象，成功才发布。实际对象分配、缓冲复制和绑定跨界次数另计。经 PB 序列化中转会增加一次中间载荷写出和一次解析，还可能增加计量遍历和第二份存活对象。采用前核验可表示性。此路径不会自动携带 K、R 或 Detail。

**格式化输出。** 共用只读访问接口。A 解析动态字段，B 遍历切片，C 沿链接前进。值 JSON 和结构树按序生成，无需再构造值树。线缆视图将已提交的出现证据与逻辑路径一次关联。忽略项没有 X 槽。若声明顺序与采集顺序不同，须计入关联索引或有界排序。输出 UTF-8 字节和遮蔽操作独立计费。不能通过序列化 PB 重建物理坐标。

**提交评审的建议。** 顺序解码、渲染及 PB 导出优先深化 C。小记录与随机访问以 B 为对照。A 保留作动态集成方案，若同样通过存在性和成本检查，也可参与主存储选型。三者共用一份逻辑合同。暂不引入布局自动切换，也不要求每次调用都构造 PB。最终选型取决于实测峰值、访问模式、适配成本及待证义务。
