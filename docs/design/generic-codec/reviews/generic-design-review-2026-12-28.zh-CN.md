# 通用 Codec 工程设计评审——2026-12-28

**状态：** CHANGES REQUIRED — 尚未冻结  
**记录类型：** 历史评审快照。发现项保留评审当时的描述；当前规范语义由 [semantic-contracts.zh-CN.md](../semantic-contracts.zh-CN.md) 唯一负责，后续权威文档修订优先于历史描述。  
**评审对象：** 架构、Schema 合同、CoreSyntax/语义合同、Rust Runtime 方案，以及首个 Wire/Primitive/Sequence 切片  
**验收目标：** 判断完整的协议无关设计是否内部一致、能否以最小修改映射现有 NAS Schema，以及是否足够精确以指导后续 Rust 实现。本评审不授权实施。Lean 完成不是门禁。

## 1. 执行结论

总体方向足以继续：
- 协议无关引擎，先 NAS、后 PFCP；
- Protobuf DescriptorSet 加类型化 Wire 选项作为源表示；
- Load 编译不可变规范化 ProfilePlan；
- Encode 和 Decode 具有独立协议合同；
- Go 是参考/差分证据，不是权威；
- Rust 使用不可变 ProfilePlan 和每次调用独立状态；
- 使用已有构造器的新消息不应需要新增引擎逻辑或逐消息专门证明。

但是，通用设计**尚未闭合**。当前文档识别了正确概念，但部分构造器交互和 source-to-ProfilePlan 细节还不够精确，独立 Rust 工程师仍可能需要猜测。首个 Wire/Primitive 切片具体得多，但它与通用 Primitive/Sequence 定义尚未完全统一，扩展后的 POC 测试也尚未由精确 HEAD CI 验证。

这是工程设计评审，不是 Lean 就绪度评审。不要求定理证明器编码、通用 Rust 验证器或当前就确定 TCB。但完整通用设计必须先作为整体接受，之后才能开始任何 Rust 实现。

## 2. 已基本确立的内容

| 领域 | 当前判断 | 边界 |
|---|---|---|
| 总体生命周期 | 方向合理 | Load 输入/输出和公共 API 仍需闭合 |
| 协议无关性 | 设计原则正确 | 必须通过真实 Schema/Profile 映射和模块依赖落实 |
| Encode/Decode 独立性 | 概念上正确分离 | 具体构造器语义和源 Oracle 仍不完整 |
| 类型化身份/Presence/Scope | 必要概念已识别 | 解析、重复键和可用性规则需示例 |
| Wire Bit 坐标 | NAS Go 源码确认一基 Octet + LSB 编号 Bit，映射到零基 MSB-first 绝对 Bit 位置 | Rust Adapter 必须验证源 Descriptor 字段并保留来源 |
| 固定宽度 Bit 访问 | API 统一后，首个切片足以实现 | 1..64 位仅是本 POC Profile，不是通用引擎上限 |
| Go 参考边界 | 正确 | 差分一致不等于协议正确 |
| NAS 后 PFCP | 顺序正确 | NAS 支持清单和 PFCP 独立清单仍需完成 |

## 3. 需要修改的发现

### GDR-001 — Primitive 寻址与 Sequence Cursor 语义冲突

**严重性：** 冻结 CoreSyntax 的阻断项。

PrimitiveSpec 当前包含坐标系和起始 offset，而 Sequence 规定每个子节点从前一个子节点返回的 Cursor 开始。Wire 切片又暴露显式位置 read_bits/write_bits，同时称 Sequence 是 Cursor 驱动。这是两套不同寻址模型。

若 Sequence 子节点带绝对起始 offset，它就能忽略前驱 Cursor，制造 Gap/重叠；若它始终使用 Cursor，PrimitiveSpec 的 start offset 就冗余或误导。

**建议解决方案：**
- 直接位于 Sequence 中的 Primitive 必须相对 Cursor，精确消耗声明宽度/长度；
- 定位 Primitive 表示为 Placement，内部包含 Primitive 子节点和类型化坐标系/offset；
- 底层 Wire Helper 可以接收显式绝对 BitPos，但只有布局解释器决定该位置来自 Sequence Cursor 还是 Placement；
- 从普通顺序 PrimitiveSpec 移除独立 start offset，或引入互斥的 Sequential/Positioned AddressMode，并定义合法性。

**验收示例：** 两个顺序 3-bit 和 5-bit Primitive 从父 Cursor 0 开始，结束于 8；同样字段即使恰好位于 offset 0 和 8，也不能仅因偏移相邻就被视为 Sequence。

### GDR-002 — BoundedRegion 没有完整定义子节点之后的父 Cursor

**严重性：** 变长实现阻断项。

文档从前缀派生子 Region，并定义 Exact / AllowTrailingOpaque / ExplicitRemainder，但没有对每种策略明确规定唯一的父 Cursor 结果。也没有充分区分：
- 父节点消费的前缀 Bit；
- 子 Region 起点/终点；
- 子节点实际消耗终点；
- 保留或显式解码的 remainder；
- 整个 BoundedRegion 结束后的父 Cursor。

**建议解决方案：**
- 将 prefixEnd、childStart、childEnd、childConsumedEnd、containerEnd 定义为不同位置；
- Exact：仅当 childConsumedEnd = childEnd 时成功；父节点返回 containerEnd；
- AllowTrailingOpaque：子节点消费其定义部分；将 [childConsumedEnd,childEnd) 作为保留 Opaque 数据返回；父节点返回 containerEnd；
- ExplicitRemainder：声明的 remainder 子节点精确消费 remainder；父节点返回 containerEnd；
- 策略不允许部分消费时必须拒绝，不能静默推进父 Cursor；
- Encode 必须根据精确 child 和 remainder 表示派生/验证前缀，不能信任调用者提供的不一致长度。

**必需示例：** 前缀是否包含自身、零长度、最大长度、乘法溢出、父边界截断、子节点消费不足/过量、remainder 保留和重新编码。

### GDR-003 — Choice Selector 获取和所有权不完整

**严重性：** HIGH。

Choice 说 Selector 可以预读，但未完全说明 Selector Bit 是：
- Choice 前面由父 Sequence 消费；
- 归 Choice 所有并只消费一次；
- 位于其他物理位置，通过 Placement 获取；
- 与分支字段共享。

否则可能重复读取 Selector、重复计入 Cursor 消耗，或被选中分支覆盖。

**建议解决方案：** SelectorSpec 显式声明 SelectorSource：
1. AtCursor(width)：Choice 先消费 Selector，分支从 Selector 终点开始；
2. AvailableFact(FactId)：Selector 已解码/派生，Choice 不消费 Selector Bit；
3. Positioned(PlacementRef)：从声明的定位 Region 读取 Selector，并协调与分支的所有权。

三种模式必须恰好选择一种。明确 Selector 是否包含在所选分支 Region 内。未知 Selector、重复映射和分支边界不匹配必须有明确结果。

### GDR-004 — Presence 表明子节点是否存在，但未完整说明 Decode 如何知道

**严重性：** HIGH。

RecvPresent(C,B,Env,scope) 是决策关系，但合同必须指出决定 Presence 的事实来源。只有事实已经由前置字段、Header、有界计数或显式调用 Context 提供时，“No 返回 Absent 且消耗 0 Bit”才可实现。

**建议解决方案：** 每个接收侧条件依赖必须归类为：
- 更早解码的字段；
- 具有显式不重叠/所有权的有界预读字段；
- 外层边界/计数/终止符事实；
- 显式调用 Context；
- 提交前解析的延迟校验事实。

没有来源或尚不可用的依赖为 Unknown。除非声明有界策略，否则 Load 拒绝。Protobuf optional 本身永远不能提供线上 Presence。

### GDR-005 — Repeat 对畸形 remainder 和终止符的终止规则不精确

**严重性：** HIGH。

已命名终止依据，但结束行为不完整：
- RegionExhaustion 未说明剩余 Bit 非零但短于最小下一个元素时如何处理；
- ExplicitTerminator 未说明终止符由 Repeat 还是父节点消费；
- 固定/上下文计数未定义声明元素数之后的尾随字节；
- 最大计数和资源耗尽优先级需要逐轮规则。

**建议解决方案：** 每个 RepeatSpec 声明 elementMinimumConsumption、terminatorOwnership 和 tailPolicy。RegionExhaustion 只在精确到达终点时成功，除非显式允许 remainder。非空但不足以组成元素的 remainder 是截断/畸形输入，不是静默结束。FixedCount/ContextCount 精确执行 n 个元素后返回 Cursor，余量交由外层 BoundedRegion/Sequence tail policy。

### GDR-006 — Placement 条件所有权和 Gap 策略仍开放

**严重性：** Placement 支持的阻断项。

模型要求同时活动 Segment 两两不重叠，但条件依赖运行时事实时，如何判定同时活动尚未定义。也没有定义每个方向的 Gap 是保留、保留输入、Opaque 还是禁止。

**建议解决方案：**
- 每个 Segment 有一个基于已可用类型化事实的激活谓词；
- Load 在谓词可同时满足时证明两两不相交，或根据声明的条件逻辑证明互斥。无法判定时拒绝歧义 ProfilePlan，不得假设互斥；
- 分别定义 Encode 和 Decode Gap 策略；
- Encode Root 覆盖必须将编码范围内每一位分类为字段所有、固定保留常量、从调用方提供的 base wire 显式保留，或 Opaque 保留；
- 消息范围之外的允许 remainder 是 framing 规则，不是输出 Bit 的所有者；
- 只有公共 Encode 合同显式接收 base wire image 并规定身份/兼容性时，CopyFromBaseWire 才合法。当前示意 API 没有该参数，因此暂不可实现。

### GDR-007 — WriteMap 单一所有者类型与共享所有权例外冲突

**严重性：** HIGH。

模型定义 `WriteMap : BitPos → (Bit × OwnerId)`，同时又允许多个 Owner 证明共享行为兼容后拥有同一 Bit。单个 OwnerId 无法记录该情况，除非另设规范所有者或 Owner 集合。

**建议解决方案：**
- 存储 `BitPos → (Bit, NonEmptySet<OwnerId>)`，并定义集合何时可扩展；或
- 定义规范物理 Bit 所有者，并增加不计为写入者的显式 alias/observer 引用。

第二种通常更安全：每个输出 Bit 恰好一个写入者；其他字段只能在单独声明的共享 Discriminator 合同下观察/派生。

### GDR-008 — 资源维度混合限制、范围、累计用量和峰值用量

**严重性：** HIGH。

q_in 被描述为输入 Octet“可用/已消耗”，二者不同。q_out 同时表示“已产出”和限制。q_alloc 是分配字节，但未区分累计分配和峰值存活内存。q_desc 是检查过的 Descriptor 字节，属于 Load 预算，不是每次 Decode/Encode 预算。

**建议解决方案：** 分离：
- 配置 Limits；
- 实际累计 Usage；
- 峰值 HighWater；
- 调用方提供的输入/输出范围。

至少定义 descriptor_bytes_scanned、input_octets_consumed、output_octets_written、max_nesting_depth、repeat_instances、evaluation_steps、cumulative_allocated_bytes、peak_live_bytes。说明各维度在哪个阶段（Load/Decode/Encode/Delegate）扣费。累计值组合用加法；峰值深度/内存按最大并发需求及父子同时存活规则组合。

现在不冻结数值成本系数。先冻结单位、记账语义和扣费位置。

### GDR-009 — ProfilePlan 被称为有限树/图，但归纳和环规则假设它是树

**严重性：** HIGH。

规范 ProfilePlan 被称为有限树/图，但通用定理拟对 D 做结构归纳，Nested 又允许递归嵌套。仅有有限性不足以支持对任意有环图做结构归纳。

**建议方案二选一：**
- 规范 ProfilePlan 是有限 DAG，递归消息引用只在有界有限展开策略下展开；或
- ProfilePlan 包含显式递归引用节点，并为每个环提供良基执行度量及证明/校验规则。

不能让内存 ProfilePlan 表示任意环。

### GDR-010 — 若解析器不保留未知选项，SourceContract 就无法分类未知选项

**严重性：** Load 忠实性的阻断项。

合同要求未知线上影响选项 fail closed，但前提是 DescriptorSet 解析器保留未知 option 字段/原始扩展数据和来源信息。高级反射 API 可能暴露已注册扩展，却根据 Descriptor 解码方式丢弃或无法暴露未知自定义选项。

当前 POC 测试只证明能取出一个已注册扩展，没有证明未知选项保留。

**必需工作：** 固定 DescriptorSet 解析器/库行为；构造包含未知扩展的 Descriptor；验证原始选项字节和字段来源在解析后仍保留；定义未知选项是保守拒绝还是由版本化注册表分类。如果未知数据在 Load 看到之前就被丢弃，该输入的 T0/source fidelity 不可能成立。

### GDR-011 — Root 输出覆盖包含非所有者类别和当前不可提供的输入

**严重性：** HIGH。

PermittedRemainder 被列为分类每个输出 Bit 的方式，但消息范围之外的 remainder 不是输出 Bit。CopyFromBaseWire 也被列出，但示意 `encode(plan, value, context, limits)` API 没有 base-wire 参数。

**必需修正：** 将消息输出范围与外层流/帧范围分开定义。只有消息输出范围内的 Bit 需要所有权/填充/保留分类。尾随 remainder 属于父 framing 合同。除非 API 显式接收并验证兼容 base image，否则初始 Profile 不包含 base-wire 保留。

### GDR-012 — 通用 Primitive 与首个 Rust 切片的值/位置模式尚未一致

**严重性：** HIGH。

Wire 切片支持显式 BitPos 上的无符号 u64 字段，并声明 Sequence 连续。通用 Primitive 却包含有符号性、长度表达式、枚举/范围约束、坐标系和起始 offset。哪些字段是运行时参数、哪些是编译期规范化值，以及顺序 Primitive 如何获得位置，都不清楚。

**必需修正：** 定义规范化 PrimitivePlan，包含：
- 值 Codec/类型；
- 固定或表达式派生宽度；
- 显式 Bit/Byte 顺序；
- 由父节点提供的寻址模式（SequenceCursor 或 PlacementRegion）；
- 静态范围/枚举约束；
- 方向相关 Presence 包装器；
- 来源信息。

首个 POC 只支持无符号 1..=64 位。这是局部 Profile 子集，不是通用值模型上限。

## 4. 本次评审修正的跨文档矛盾

以下文档门禁与工程优先目标不一致：
- Schema Contract 要求冻结前必须有对应 Lean 表示；
- Rust Runtime 要求实现路径前先有独立 Lean 语义/定理义务；
- Formal Verification Agent 要求添加 Rust 前先完成定理清单；
- Formal Verification 总览将 Lean 描述为当前立即门禁。

这些表述已修正。当前必需路径为：

```
协议条款 / 源 Schema 选项
 → 工程设计合同 / 规范化 CoreSyntax
 → Rust 类型、模块和执行行为
 → 可执行正向/负向/边界/组合测试
 → 精确 HEAD CI 和追踪
```

Lean/T0–T8 是未来可选保证手段。现有 Lean 证据清单保留为背景，不会丢弃。

## 5. 各构造器实际状态

此前表格中“能否开始 Rust”的表述由仓库整体门禁取代。下表只表示设计成熟度，**任何一行都不构成实现授权**。

| 构造 | 设计状态 | 能否开始 Rust | 剩余门禁 |
|---|---|---|---|
| Wire Bit 坐标 | Go 源码已找到具体 NAS 映射 | 否，整体门禁未开 | 精确 HEAD CI 和源坐标测试 |
| Primitive 无符号固定宽度 | 大体明确 | 否，整体门禁未开 | 解决 Cursor/Position API和值模型 |
| Sequence | 部分明确 | 否，整体门禁未开 | TailPolicy、Cursor 提交和组合示例 |
| BoundedRegion/Length | 未闭合 | 不可以 | GDR-002 及前缀/子节点/remainder 示例 |
| Choice/Dispatch | 未闭合 | 不可以 | GDR-003 及 Selector 消耗/所有权 |
| Presence/Condition | 未闭合 | 不可以 | GDR-004 及依赖可用性 |
| Repeat/Count | 未闭合 | 不可以 | GDR-005 及畸形 remainder 语义 |
| Placement | 未闭合 | 不可以 | GDR-006/007 和真实 NAS 示例 |
| Nested/Scope | 部分 | 有界 Region/Scope 规则后 | 递归 ProfilePlan 和身份解析 |
| OpaqueBytes | 部分 | 未来可做小型有界字节切片 | 保留和字节对齐合同 |
| Delegate | 未闭合 | 不可以 | 信任、错误和预算接口 |
| Load/Descriptor 桥接 | 未闭合 | 仅可做 Parser Spike | GDR-010 和真实 DescriptorSet 映射 |

## 6. 后续工作顺序

1. 统一 Primitive/Sequence/Placement 寻址（GDR-001、GDR-012）。这是首个阻断语义冲突。
2. 完成最小 Sequence Executor 合同：初始 Cursor、子节点输入/输出、Absent 子节点、子节点失败、TailPolicy、父 Cursor、Encode 写入所有权。
3. 完整设计 BoundedRegion（GDR-002），再作为下一个 Rust 纵向切片。
4. 在实现 Choice/Presence 前，明确 Selector 和 Condition 事实获取（GDR-003/004）。
5. 明确 Repeat 精确终止和 remainder 行为（GDR-005）。
6. 使用真实 NAS DescriptorSet 工件定义 Placement 和 Load 映射（GDR-006/010）；不得发明选项名，也不得从 Go 分支推断。
7. 关闭资源记账单位和 ProfilePlan 递归表示（GDR-008/009）。
8. 在声明 CoreSyntax 稳定前，统一所有文档并增加可执行示例。

## 7. 验收标准

只有满足以下条件，通用设计才能称为声明范围内的工程就绪：
- 每个受支持构造器都有唯一且可实现的寻址/Cursor 模型；
- 所有 Region 边界和父 Cursor 结果确定；
- 条件/Selector 有明确事实来源和可用性规则；
- Repeat 终止，并分类所有畸形 remainder；
- Placement 双向所有权和 Gap 策略确定；
- 未知源选项不会在 Load 前丢失；
- 资源限制/用量具有明确单位和记账模式；
- ProfilePlan 不包含无界/未检查的环；
- 实际 Rust 类型/API/测试实现同一合同；
- NAS 一致性证据独立于 Go 输出。

固定宽度 POC 通过不能关闭通用设计。新 NAS 消息若只使用已闭合构造器，应需要 Schema 一致性和测试向量，不需要重新设计引擎或逐消息定理。

**当前裁决：CHANGES REQUIRED。架构方向保留为工作基线（不代表 Owner 已接受完整设计）；CoreSyntax 和完整通用语义 NOT FROZEN。**

## 8. 语义合同修订后的后续处置

以下建议已纳入 semantic-contracts.md。它们是**提案中已有规定，不代表已独立接受或经过 Runtime 验证**：

| 发现 | 后续修订 | 剩余证据 |
|---|---|---|
| GDR-001/012 | Primitive 不再拥有地址；父节点提供 Sequence Cursor 或 Placement Region | 混合 Sequence/Placement ProfilePlan 示例和 API 评审 |
| GDR-002 | BoundedRegion 区分 prefixEnd、childStart/End、childConsumedEnd、containerEnd；按策略返回 containerEnd | 每种 TailPolicy Fixture 和 Encode 前缀派生示例 |
| GDR-003 | SelectorSource 有 AtCursor、AvailableFact、Positioned 模式 | 具体 Selector/分支示例、Selector 所有权和 Cursor 测试 |
| GDR-004 | 接收侧依赖必须说明事实来源和精确预读/延迟效果 | 真实 NAS 条件示例映射到源字段/Context |
| GDR-005 | Repeat 声明最小元素消耗、终止符所有权和 TailPolicy | FixedCount、RegionExhaustion、短 remainder、终止符示例 |
| GDR-007 | WriteMap 使用单一物理 PrimaryWriterId；逻辑别名观察/派生，不重复写位 | 共享 Discriminator/alias 示例和 Encode 所有权测试 |
| GDR-008 | 分离 Limits、累计 Usage、峰值 HighWater、输入/输出范围 | 分阶段扣费表和具体预算示例 |
| GDR-009 | V1 ProfilePlan 为有限 DAG；任意环拒绝 | Load 校验规则和递归 Descriptor Schema 决策 |
| GDR-010 | SourceContract 要求保留未知选项原始字节和来源 | Parser/Library Spike 证明未知扩展保留 |
| GDR-011 | 输出范围与 framing remainder 分开；除非 API 接受兼容 base image，否则排除 base-wire 保留 | 最终公共 Encode API 和 Root 覆盖测试 |

文档层面的 Lean 门禁矛盾也已修正。但这并不自动关闭语义发现：每项仍需最后一列证据，GDR-006 Placement 仍是开放阻断项。

## 9. 当前工程决策

- **架构方向：** 保留为工作基线；这不代表 Owner 已接受完整设计。
- **Wire 坐标约定：** 已依据 NAS Go wire.go 注释和转换公式独立核对。
- **Wire/Primitive/Sequence 切片：** 逻辑上接近可实现，但仍需统一具体父级寻址 API、补充 Sequence 工作示例，并对 POC 获取精确 HEAD CI。
- **BoundedRegion：** 规格已修订，尚未对照真实 NAS 长度前缀布局走通。
- **Choice/Presence/Repeat：** 语义已收紧，但尚未用真实 NAS Descriptor 和条件验证。
- **Placement 和 Load：** 仍是主要通用设计阻断项，依赖真实 Schema 选项清单、分支激活、未知选项保留，以及完整所有权/边界策略。

这些门禁满足前，不得报告通用设计已完成或 Rust POC 已通过 CI。

### 9.1 精确 CI 证据澄清

当前可见的最新 POC Workflow 是 [52228903081](https://github.com/odango-chan/jiesheng-codec/actions/runs/52228903081)，其 Workflow HEAD 为 9eb54af1395c8f3f14950ab18a6c7656a62ce8a3。该运行 SUCCESS，但执行的是早期四项 Rust 测试。src/lib.rs 中有界 Region/值域修正位于提交 9d1aceb1db25adfb5f3258831d6369e67e92a357，没有 Check Runs；当前 PR HEAD 更新得更晚。因此可见的 SUCCESS 不能验证分支当前的十项测试源码。

### 9.2 Sequence 合同已具体化

Wire 文档新增第 18 节，包含：
- 精确的父级 Cursor 传递规则；
- 对 0xB2 的 3-bit + 5-bit Decode/Encode 状态转换；
- Absent Presence 子节点消耗 0 Bit；
- 子节点失败行为和父级提交边界；
- ExactEnd / ReturnRemainder / ExplicitRemainder 终止策略；
- Rust DecodeOutcome/SequencePlan 示意接口；
- SEQ-001..SEQ-010 验收案例。

通用 CoreSyntax 语法和语义规则已同步：Sequence 现在携带显式 SequenceTailPolicy。这仍是设计合同；尚未实现 Sequence Executor。

## 10. 现有 NAS Schema 基线与最小修改原则

评审基线必须明确包含 ca-schemas 中现有完整 NAS Schema：提交 73b5a7cba27c92217933cec87d414cf408812888（Schema 2.4.0、Registry v8、833 条规则、58 个消息、177 个结构完整的 IE 定义、DescriptorSet SHA-256 为 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca）。

设计任务不是重新设计或重建 NAS Schema，而是将现有 Descriptor 及每个影响线上语义的选项/规则映射到通用 CoreSyntax。先检查当前源是否能直接表示，或能否通过确定且无损的 Load 规范化表示。只有之后才能分类为真实通用构造缺口、委托/不支持规则，或已验证的 Schema 缺陷。

当前 Schema 的结构验证结果（PASS=10017、FAIL=0、SKIP=73、PARTIAL=0）不得报告为 NAS Codec Runtime 正确性。该 Package 仍记录 3 条 INCOMPLETE 规则、258 个外部上下文条件标为 SEMANTIC_ONLY、没有完整 NAS Decode/Encode Runtime，且 rights_status=review-required。这些限制必须在映射和一致性证据中明确保留。

默认不修改 Schema。任何拟议修改必须指出规范要求及精确受影响元数据，说明为什么现有构造和无损规范化不能表达该要求。优先采用最小的增量、向后兼容修改。任何合理修改都必须在 ca-schemas 单独评审并获得明确授权。

## 11. 更新后的整体设计门禁

此前评审中“局部合同闭合后即可推进有界 Rust 切片”的表述已被取代。当前项目门禁是整体设计接受。只有完整构造器清单、组合规则、Schema 映射、独立语义、Rust 侧合同、NAS/PFCP 分析、双语文档和独立整体评审全部完成并由 Owner 接受后，才能开始任何 Rust 实现。



## 12. 整体推导文档专项复核 — 2026-12-28

本轮针对 derivation-and-instantiation 的独立复核，发现并修订了七类问题。修订只关闭文档模型冲突，不代表对应协议覆盖、语义充分性或实现证据已经完成。

| 发现 | 本轮文档处置 | 剩余验证 |
|---|---|---|
| DRI-001：Grammar、IR、ProfilePlan 混称 | 区分 CoreSyntax Grammar、CoreSyntax IR、ProfilePlan；语义合同明确 D 为 ProfilePlan | 用真实 NAS/NEWNAS SourceContract 生成 IR/ProfilePlan 样例，核对结构与指称语义 |
| DRI-002：Load 输出阶段含混 | 明确 IR 是 Lowering 输出，ProfilePlan 是 Load 最终输出；Load 仍是唯一公共入口 | 真实 DescriptorSet 解析/Lowering/实例化证据，含失败路径 |
| DRI-003：需求提取缺少可复核方法 | 增加固定标准、原子需求、发送/接收分离、冲突裁决和独立复核步骤 | 形成带规范条款引用的 NAS Requirement Ledger，并抽样复核 |
| DRI-004：Schema Language 缺少自身合同 | Schema Contract 增加 Option、Registry、Profile、版本、未知扩展和静态校验边界 | 对 NAS 与 NEWNAS 两套真实合同逐项验证 |
| DRI-005：源缺陷与处理状态错误地互斥 | 改为 Source Correctness 与 Handling 两个正交维度 | 更新 NAS 逐项映射台账，检查旧分类是否已迁移 |
| DRI-006：ProfilePlan 粒度不明确 | V1 采用 ProfilePlan + MessageEntry + 共享子计划 + CallState | 真实多消息共享结构实例化及并发调用隔离样例 |
| DRI-007：缺少 NEWNAS 实例交叉验证 | 明确 NEWNAS 是独立 Schema 合同/Lowering 检查，PFCP 仍是跨协议验证 | 完成 NEWNAS 独立 Descriptor/Registry 加载和逐项映射 |

另增加正向与反向完整性检查：不仅检查 Requirement→Schema→IR→ProfilePlan，还检查孤立源项、孤立 IR 节点、未覆盖需求和无依据派生项。

**本轮裁决：** DRI-001 至 DRI-007 的文档层定义已补齐，状态为 SPECIFIED / 待技术验证；整体设计仍为 CHANGES REQUIRED，未接受、未冻结。C1–C11 充分性、NAS/NEWNAS 全量映射、PFCP 复用、未知 Option 保真和各构造组合仍未因此关闭。不得据此启动 Rust 实现。
