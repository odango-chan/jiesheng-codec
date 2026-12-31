# Language、Rust 实现设计与形式化保障的对应关系

[当前证明义务](../../../../../../engineering/verification/traceability/TRACEABILITY.md#assurance-map) · A3-COMMON-001 · A4-COMMON-005 · A4-COMMON-006 · A8-COMMON-004

**状态：** 工作设计合同，候选稿，尚未冻结。

## RC1 · 对证明工作的影响

[支持矩阵](../../../../design/generic-codec/grammar-coverage.zh-CN.md#support)逐项连接需求、声明、源事实、抽象规则、IR、计划与 A3 实例。按[唯一台账](../../../../../../engineering/verification/traceability/TRACEABILITY.md#assurance-map)核验，证据等级不变。

**A2。** 对有限声明图归纳。标量有唯一宿主、位宽与约束。在使用点环境中解析引用。积保留一个次序，和保留一个有效分区，列表保留一个物理停止依据和投影。歧义或缺少必需分支均拒绝。反向选新鲜合法 PB 名与字段号，用类型表写叶子，把积和列表包装成消息，在所属位置填写守卫、外框、对象集与断言。PB 禁止重复分支时用包装，须在原需求中保留身份和成本或证明透明。合法见证还要求固定导入、宿主容量、扩展存在性和全部约束联合相容。单个成功示例不能确立 A2-COMMON-002。

**A3–A4。** 从独立请求出发，含畸形输入、全部获准恢复、各支持预算和承诺服务。固定同一声明、导入闭包、方向、表示 M 和投影 π。[报文](../../../../design/generic-codec/grammar-coverage.zh-CN.md#packet)先按组是否可取、守卫、外框拆分，再按计数及各有效行拆分。保留证据缺失、非法值、截断、溢出、拒付及恢复失败补集。Gen 保留这些义务，含最终回显。Split 要求同一绑定下覆盖且能双向重建。逐转移应用[§8.5](../../../../design/schema/semantic-contracts.zh-CN.md#constructor-lift)。接合 W、X、K、R、掩码与已付前缀，再依 §§5.4–5.5 比较完整结果集。能发送列表的分支与能表示空的另一个分支无法联合表示要求的选中空列表。另查 Reach，承诺统一配置时查 Uniform。未闭合叶子继续保留。

**A5–A8。** 对 RC1 显式选项重查提取。两次转换均复核投影、调度、共享和已计费失败。Rust 对每个输入域绑定预先选定的策略。实际 PB 对象须保留显式默认值、选中分支、重复顺序及包装存在性。按预绑定映射逐请求逐结果核对，含排除及诊断。R 不能恢复删除的可写输入。[367 项、额外 14 项与 638 个标量](../../validation/nas/nas-schema-mapping.zh-CN.md#pb-value-review)仍有前提。不主张全量删除、回放或 ABI 成立。

**#10 复核。** R1 的成功关系与 R2 的候选调度分开核验。字段测量按方向拆分。未知选项的准入先于转换。见[证明切点](../../verification/formal/formal-verification.zh-CN.md#review-cuts)和[原台账](../../../../../../engineering/verification/traceability/TRACEABILITY.md#review-cuts)。

<a id="rc1-recheck"></a>

### R1–R3 的局部证明义务 · 待证

固定相同源工件、方向、使用点、成本版本和已获证据。对每个准入绑定、输入和受支持预算，在[语义合同](../../../../design/schema/semantic-contracts.zh-CN.md#closure)上提出下列义务。分别在源到 IR、IR 到计划以及优化前后证明。局部结论按 §8.5 接合，保留后继、事务和首次拒付。

- **R1 · A3-COMMON-005、A6-COMMON-001。** 对键缺席、显式零、其他键和载荷选择作分解。证明可发送单值当且仅当独立键命中可写 EMPTY 且组未设置。保留 CaseId，正文位增量为零，键只写一次。接收域另含仅接收行。用实际 PB 存在性区分缺键与零。
- **R2 · A3-COMMON-012、A6-COMMON-004、A6-COMMON-008。** 按原行序列前缀归纳。对完整键证明索引深度等于首个命中序位，未命中为普通行总数。逐截点比较已付事件、首个拒付行、路径、位置及未执行的作用。另查逆查询失败和无回查的路径。不能只比较最终选行。
- **R3 · A3-COMMON-008、A6-COMMON-005、A6-COMMON-007。** 对具有相容收发边界的项，以物理序号归纳证明无提前命中等价于首次停止在预定终点。分所有者核验返回游标、单次传送和覆盖，另证前瞻受界、短缺、超额、碰撞及拒付时回退。[有限反例](../../../../design/generic-codec/grammar-coverage.zh-CN.md#rc1-regressions)不提高证明等级。

## 1. 核心决策

Language 设计、Rust 实现设计和形式化定义不是三个前后串行的项目，而是同一份持续演进合同的三个并行视角。

- **Language 设计**规定作者能够表达什么，以及每种声明意味着什么。
- **数学语义**给出独立于实现的精确定义。
- **Rust 实现设计**决定如何安全、高效地表示、编译、执行、拒绝和约束这些语义。
- **形式化验证**识别需要证明的主张、前提条件，以及 Rust 实现是否精化了独立语义。
- **测试与协议验证**提供可执行见证和符合性证据，但不能替代独立规格或证明。

Rust 设计暴露出未声明的语义选择时，必须反馈到 Language 和语义合同。形式化定义发现歧义时，也必须反馈到 Language 和 Rust 设计。不能让实现便利或证明工具当前的模型悄悄变成规范。

## 2. 端到端对应关系

Schema Language → DescriptorSet / SourceContract → Load → CoreSyntax IR → 不可变 ProfilePlan → Rust Runtime。

并行建立：
- Schema Language → 独立指称语义 → EncSpec / DecSpec / Reject / Resource。
- IR 和 ProfilePlan → 独立 Plan 语义。
- 独立语义 + Plan 语义 → 证明义务。
- Rust Runtime → 可观察执行轨迹与结果。
- 证明义务 + Rust 可观察行为 → 精化证据。
- NAS 标准 → NAS Profile 和独立 NAS 语义映射 → 实例符合性向量。

箭头表示必须建立可追溯关系，不表示所有模块已经实现或证明。Schema 源、数学关系和 Rust 可观察行为必须保持为相互独立的工件。

## 3. Language 到 Rust 的映射

| Language 概念 | Descriptor / 源表示 | Load / Plan 职责 | Rust 设计职责 | 形式化义务 |
|---|---|---|---|---|
| 核心类型 | Protobuf field/message/enum + 类型化 Option | 解析类型、存在性和约束 | 类型化 Value Adapter 与执行器 | 定义域和值映射 |
| INTEGER / ENUMERATED | 位宽、表示方式、显式线上映射 | 检查范围、唯一性、可表示性 | 安全转换；禁止隐式 enum cast | 定义域保持及必要时的单射性 |
| BIT STRING | bytes + 逻辑 SIZE/长度合同 | 解析位数、位序、填充策略 | 位串对象适配与位操作 | 逻辑位对应及填充 |
| OCTET STRING | bytes + SIZE/LENGTH/BOUNDARY | 确定消费范围及父边界 | 有界字节 Region | 范围精确性、不越界 |
| SEQUENCE | Message 声明及字段顺序 | 编译有序节点和依赖 | Sequence 执行器 | 顺序及 Frame 组合 |
| SEQUENCE OF | repeated field + COUNT/SIZE/终止条件 | 解析终止方式和进展条件 | 有界重复执行器 | 计数、终止和进展 |
| CHOICE | oneof + Selector/CASE | 检查选择器可用性及分支唯一性 | 选择器读取和分支执行器 | 唯一选择及单次消费 |
| CONDITION | 类型化字段引用及适用性元数据 | 解析依赖图；拒绝未解析的线上依赖 | Per-call 状态中的事实求值 | 可用性、未知值语义 |
| LENGTH / BOUNDARY | 显式长度来源、单位、覆盖范围 | 编译父子 Region 和一致性检查 | Checked Cursor / Region | 精确覆盖、不越过父边界 |
| NAS framing / M-C-O / IE 分派 | NAS Profile Options 和 Registry 元数据 | 编译 Profile 专用 framing/dispatch | Profile Adapter；通用 Core 不写 NAS 分支 | NAS 源规范到 Schema 的对应 |

此表是映射基线，不代表每个候选 Option 或 Rust 模块已经实现。每一行都需要细化为稳定需求编号和具体证据。

## 4. 每项语义特性需要四类关联工件

每个 Language 特性或构造器都维护四种相互关联的描述：

1. **Language 合同：** 作者可见语法、合法组合、默认值、版本及诊断。
2. **数学合同：** 抽象定义域、源指称、独立 Encode/Decode 关系、拒绝条件、资源/进展规则及组合性质。
3. **Rust 设计合同：** Descriptor 提取、规范化 IR/Plan 节点、Rust 类型/模块/函数、所有权、状态转换、错误和限制。
4. **证据合同：** 定理/引理编号与假设、正反例、测试、协议条款和 CI 证据。

不要求四类工件严格串行完成。一个特性可以从 Language 提案和 Rust 设计草图并行开始；但只有语义决策明确、静态与动态职责分离、相关证据有记录后，才能标记为受支持。

## 5. 共享生命周期与职责边界

| 阶段 | 输入 → 输出 | 静态或动态 | 主要职责方 |
|---|---|---|---|
| 作者编写 | .proto + 类型化 Options | 静态源 | Language |
| Descriptor 接入 | DescriptorSet → 无损源模型 | 静态 | descriptor / source contract |
| Load | 源模型 → CoreSyntax IR → 不可变 ProfilePlan | 静态 | load / compiler |
| Decode | 有界线上输入 → 结构化值 + 消费范围 | 每次调用动态执行 | wire / layout / rules / value |
| Encode | 结构化值 → 线上字节 | 每次调用动态执行 | value / layout / rules / wire |
| 协议符合性 | 标准条款 + Profile + 向量 → 覆盖与证据 | 静态及可执行验证 | NAS/PFCP validation |
| 精化保障 | 语义 + Plan + Rust 行为 → 证明/证据 | 横向贯穿 | formal model / traceability |

通用 Runtime 不得依赖 NAS 消息名称。NAS Profile 将协议专用规则映射到通用 Language 构造。Load 解析静态引用并编译不可变 Plan。Decode/Encode 各自拥有 Cursor、Facts、Values、Budget 和临时输出。不能依赖调用方传入隐式协议 Context 来弥补源定义缺失。

## 6. Rust 实现设计如何产生形式化义务

Rust 设计不是形式化工作的下游文书。每种表示和操作都隐含可失败的主张，因此它本身就是形式化义务的来源。

| Rust 设计决策 | 必须成立的数学主张 | 需要排除的典型反例 |
|---|---|---|
| BitPos / Checked Cursor | Cursor 始终位于当前 Region 内 | 子边界之外多读一位 |
| 半开 Region | 子 Region 包含于父 Region | 子终点超过父终点 |
| Presence 枚举 | Absent 与 Present(default) 不同 | false 被折叠成缺失 |
| 不可变 ProfilePlan | 调用期间 Plan 不改变 | 某次调用修改共享 Plan |
| Per-call CallState | 并发调用彼此隔离 | Facts/Cursor 泄漏 |
| [使用点与物理序号](../generic-codec/rust-runtime.zh-CN.md#value-model) | 共享计划仍保留实例和生效顺序 | 忽略一项后把后继指向旧下标 |
| [物理表示](../generic-codec/rust-runtime.zh-CN.md#value-storage) | [存储精化](../../verification/formal/formal-verification.zh-CN.md#storage-proof)保留存在性、索引和已提交前缀 | 旧索引在回退后仍处于界内，却指向另一个实例 |
| [位图与有序块](../generic-codec/rust-runtime.zh-CN.md#rank-layout) | [前缀计数与借用](../../verification/formal/formal-verification.zh-CN.md#rank-proof)保持分支身份及视图范围 | 缺失项误读后继，或切片跨越两个所有者 |
| [私有构造](../generic-codec/rust-runtime.zh-CN.md#builder) | [压紧与回退](../../verification/formal/formal-verification.zh-CN.md#builder-proof)保持接受顺序与父状态 | 后缀搬移后，回退仍暴露旧子项 |
| [字节所有权](../generic-codec/rust-runtime.zh-CN.md#payload) | [切片精化](../../verification/formal/formal-verification.zh-CN.md#payload-proof)在释放过程中保持投影字节 | 共用标签进入 PB 或导出视图比后备存储长寿 |
| [可选事件表](../generic-codec/rust-runtime.zh-CN.md#detail-layout) | [树还原](../../verification/formal/formal-verification.zh-CN.md#detail-proof)保持实例与角色 | 被忽略项误绑到保留的兄弟项 |
| [生命期与准入](../generic-codec/rust-runtime.zh-CN.md#lifetime) | [所有者与前缀义务](../../verification/formal/formal-verification.zh-CN.md#lifetime-proof)区分容量和逻辑计费 | 借用延长原包留存或改变首个拒付 |
| [冻结前评审](../generic-codec/rust-runtime.zh-CN.md#freeze-review) | [A0–A8](../../verification/formal/formal-verification.zh-CN.md#freeze-proof)逐层绑定证据 | 物理检查误读过滤后值，或执行被排除路径 |
| [公共接口](../generic-codec/rust-runtime.zh-CN.md#public-api) | [请求与交付](../../verification/formal/formal-verification.zh-CN.md#public-api-proof)分别检查 X 与 H | 把显式零视为缺席，或把交付失败误报为报文错误 |
| [格式合同](../generic-codec/rust-runtime.zh-CN.md#format-contract) | [跨视图义务](../../verification/formal/formal-verification.zh-CN.md#format-proof)检查两种顺序、披露和版本选择 | 位不变却将局部标签错挂到另一父项，或从父项与大小阈值推断隐藏位 |
| [单份文档](../generic-codec/rust-runtime.zh-CN.md#single-view) | [投影等价](../../verification/formal/formal-verification.zh-CN.md#single-view-proof) | 过早丢弃改变晚检查，或根提交前输出前缀逸出 |
| [末次使用](../generic-codec/rust-runtime.zh-CN.md#last-reader) | [安全复用](../../verification/formal/formal-verification.zh-CN.md#last-reader-proof) | 晚读操作数、祖先撤销或披露裁决仍需已释放槽 |
| [转储记录释放](../generic-codec/rust-runtime.zh-CN.md#dump-release) | [封闭与对齐](../../verification/formal/formal-verification.zh-CN.md#dump-release-proof) | 晚到位、下标或列宽在回退后改变先前行 |
| [Python 绑定](../repository/repository-architecture.zh-CN.md#python-rust-binding) | [A8 核对](../../verification/formal/formal-verification.zh-CN.md#binding-proof)连接安装类、声明、请求和交付 | 存根与运行时修订不一，或默认取值器抹掉存在性 |
| [描述符选型](../repository/repository-architecture.zh-CN.md#descriptor-review) | [A5 读取至 A8 交付](../../verification/formal/formal-verification.zh-CN.md#descriptor-proof) | 类型化字段仍在，但扩展消失或原始编码改变 |
| [可选采集](../../verification/formal/formal-verification.zh-CN.md#output-proof) | 消去采集后核心行为一致 | 展示预扣覆盖核心首错 |
| Checked Arithmetic | 溢出不能改变接受的范围 | 长度乘法回绕 |
| Transactional Writer | Encode 失败不暴露成功的部分输出 | 后续报错但返回部分字节 |
| Repeat 执行器 | 每轮有进展或有限计数递减 | 零宽无界循环 |
| Selector 所有权 | Selector 位恰好消费一次 | Lookahead 与分支重复消费 |
| 错误分类 | 非法/不支持输入在规定阶段拒绝 | Load 歧义被拖到 Runtime |

每个主张都需要定义前置条件、后置条件、不变量、失败行为和组合规则。Rust 的内存安全论证（借用、别名、初始化、panic、分配）是额外的实现义务，不能替代线上语义正确性。

## 7. 形式化保障与设计并行分层推进

形式化工作与语义设计、Rust 设计同步启动，不需要等全部设计完成后才开始。随着设计推进，保障范围逐层扩展：

- **特性级模型：** 新类型/Option/构造器设计时定义数学域和关系，尽早暴露歧义与反例。
- **Load 与编译模型。** A5 区分源码与工件对应失败、实际读取错误和准入拒绝。A6 检查所有发布计划。见[联合核验](../../verification/formal/formal-verification.zh-CN.md#delivery-audit)。
- **执行模型。** 由转移规则推导[固定策略下的执行](../../../../design/schema/semantic-contracts.zh-CN.md#execution-adequacy)，核对逐输入完备性、拒绝、恢复与首个拒付点。编译阶段另证[完整关系等价](../../../../design/schema/semantic-contracts.zh-CN.md#compilation-equivalence)。
- **Rust 精化模型。** 按修订和配置将每条具体路径映射到同策略的抽象执行。逐切片记录适用范围和未验证路径。
- **协议实例符合性：** 证明 NAS 源条款及消息字段映射到受支持构造并满足其假设。使用既有构造的新消息需要实例符合性证据，不需要重新证明通用引擎。

采用 [A0–A8](../../verification/formal/formal-verification.zh-CN.md#assurance-layers)。A0 记录条文，A1 独立确定协议要求。A2 解释声明，A3 推导组合语义。A4 按[语义合同 §5.5](../../../../design/schema/semantic-contracts.zh-CN.md#domain-coverage)核对实际声明。A5 验证准入，A6 验证编译保持，A7 验证 Rust 精化，A8 验证 Python/FFI 和制品。仅组合前提匹配的结论。往返不能单独证明符合性。

## 8. 增量工作流程

1. 声明协议/语言需求并分配稳定 ID。
2. 定义作者可见的 Schema 声明及合法/非法示例。
3. 独立定义数学语义，分别定义 Encode 和 Decode。
4. 设计 Descriptor → IR → Plan 映射。
5. 设计 Rust 表示、模块边界、所有权和状态转换。
6. 从语义和 Rust 设计共同推导证明义务，并补充反例。
7. 添加正反例测试及能区分常见错误实现的协议向量。
8. 联合评审全部工件；在统一追溯台账登记准确路径、定理编号、Rust 符号、测试编号和提交。
9. 标记特性状态：提议、已设计、已实现、已验证；不能混为一谈。

这是迭代流程。第 2–6 步可能发现设计缺陷并返回修订，不能通过在代码中静默填补缺口继续推进。

## 9. 统一追溯身份与变更控制

使用稳定需求/特性 ID 关联协议条款及版本、Schema Option/字段路径、设计章节、数学定义及构造器、Descriptor → IR → Plan 转换规则、Rust 模块/类型/函数、定理/引理及假设、正反例测试与协议向量、CI 运行和源码提交。

统一使用现有 Formal Traceability Ledger，不另建相互竞争的台账。语义合同变更必须审查全部关联工件。Rust 纯重构必须证明可观察行为不变。新增构造器或改变构造器语义会产生新的证明义务；新增一个使用既有构造器的消息，则产生 Profile 符合性义务。

## 10. 范围与授权边界

本篇允许并行开展 Language、Rust 实现设计和形式化义务梳理，不代表授权生产代码实现、语义冻结、合入、发布或宣称证明完成。Rust 实现设计现在即可推进；生产实现仍受仓库现有整体工程门禁和 Owner 明确授权约束。Lean 是闭合特定证明义务的工具，不是讨论或设计这些义务的前置条件。

## 联合版本的证明义务

固定来源、方向、活动路径和策略后，证明[展开](../../../../design/schema/semantic-contracts.zh-CN.md#expansion-domain)是函数或明确拒绝。A2 按单位和出现位置来源还原所有显式与继承事实。A3 证明子项退出顺序、所有权和回退保持。A4 独立复查有变化的域，特别是 SEND 收窄、隐式头和形状宽度绑定。A5 拒绝所有者冲突和不可解析的引用。A6 在相同共享范围内比较索引前后的完整结果集合与每个收费前缀。A7 需要实际绑定，A8 需要相符的描述符池和打包后的调用行为。[作者稿构建](../../validation/nas/nas-schema-mapping.zh-CN.md#joint-nas)只提供有限证据。
