> **职责范围：** 本文仅定义证明目标、假设、依赖、证据要求和验收标准。CoreSyntax、构造器、状态转换、组合、拒绝、资源以及 EncSpec/DecSpec 的规范数学含义由 [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md) 唯一负责。本文中的摘要不构成第二套语义定义。

# 形式化模型与证明义务

**状态：** 设计基线，待评审  
**日期：** 2026-12-28  
**未来可选证明助手：** Lean 4（不是当前工程门禁）  
**实现目标：** Rust

## 1. 目标

一次性证明通用 Codec 语义，然后证明源 Descriptor 被忠实表示为规范化 Plan、受支持构造实现独立语义、组合保持性质、Rust 精化该模型，并且 NAS/PFCP Descriptor 满足通用及协议特定的一致性义务。

Go 仅作为参考和差分测试目标。它不是形式化规格，也不定义 Lean 语义。

## 2. 独立规格

设：
- P：固定的语言/Profile 版本、支持构造器集合、值域、调用合同和资源预算；
- S：源 DescriptorSet、类型化自定义选项和协议元数据；
- D：规范化 Plan；
- x：结构化值；
- b：线上字节；
- c：显式的每次调用上下文。

定义：

- **EncSpec(P,S,c,x,b)：** 协议描述允许将值 x 发送为字节 b。
- **DecSpec(P,S,c,b,x,k,r)：** 协议描述允许将字节 b 接收为值 x，精确消耗 k 个单位，并按要求保留 r。

这些关系由经过评审的 Schema 语言和协议语义定义。它们不调用 Rust/Go 函数、不复制实现控制流，也不把实现输出作为预期答案。Encode 与 Decode 相互独立，在所有输入上不必互为逆。

## 3. T0–T8 证明义务

| 义务 | 必须得到的结论 |
|---|---|
| T0 — Load 忠实性与完备性 | 每个良构且受支持的 SourceContract 都能转换为 I 并实例化为 D；两个阶段均保持源语义和必需元数据，否则必须明确拒绝。 |
| T1 — 良构性与拒绝 | 无效引用、边界歧义、布局矛盾和不支持的必需语义在规定阶段被拒绝。 |
| T2 — Primitive 读写 | Bit/Byte 操作具有正确的字节序/位序解释、边界检查、不相交写入保持和显式 Cursor 移动。 |
| T3 — 布局组合 | Sequence、Choice、共享 Bit、重复和嵌套布局保持 Region、顺序、Scope、边界和进展。 |
| T4 — 规则解释 | 条件、Presence、引用、长度、计数和一致性规则遵循独立合同；未知事实 fail closed。 |
| T5 — Decode 正确性与完备性 | 每次成功 Decode 满足 DecSpec；预算内必须接受的输入均接受；必须拒绝的输入被拒绝。 |
| T6 — Encode 正确性与完备性 | 每次成功 Encode 满足 EncSpec；预算内可表示的可接受值均被编码；禁止值被拒绝。 |
| T7 — 条件往返与规范化 | 只证明发送/接收域兼容时成立的往返性质；字节身份不保证时独立定义规范化。 |
| T8 — Rust 精化、安全与终止 | 每个 Rust 入口和可达分支对应模型；所有路径在资源合同内终止，并满足内存/边界安全。 |

这些义务构成从源合同到模型语义再到 Rust 执行的一张依赖图，不是互不相关的模块清单。

## 4. 正确性不只是往返

必须分开：Decode 健全性、Decode 完备性、Encode 健全性、Encode 完备性、条件往返、规范化、安全性和终止性。

对非唯一编码或接收时跳过而丢失信息的情况，不得声称 `Encode(Decode(b)) = b`。未定义值规范化和 Presence/default 语义前，也不得声称 `Decode(Encode(x)) = x`。

对每个输入和方向，独立定义 A(u)、允许的成功观察结果和 E(u)、允许的失败。必须成功的输入不能因当前实现失败而被拒绝；必须拒绝的输入不能被接受。观察结果包括合同可见的值/字节、消耗边界、保留信息、错误类别和允许的副作用。

资源预算是合同输入，不是事后描述。必须规定输入/输出大小、嵌套深度、重复计数和中间分配限制。

## 5. 按构造器证明的策略

证明每个通用构造器及其组合规则：
1. 固定 Bit/Octet 字段；
2. 有界变长字段；
3. 有序 Sequence；
4. 共享 Octet/不相交 Bit 区域；
5. Discriminator/oneof；
6. Condition/Presence；
7. 长度/计数派生；
8. 重复元素；
9. 嵌套布局/词法 Scope；
10. Placement/Anchor Segment；
11. 消息 Dispatch；
12. 有界委托 Payload。

每个证明必须说明前置条件、成功关系、Cursor/Region 效果、值环境效果、失败行为、进展/资源度量、Encode 定理、Decode 定理、组合定理和不支持情况。

抽象列表 append 定理，只有在具体 Plan 构造器和 Rust 执行路径与该抽象建立联系后，才能视为可复用证明。

## 6. 组合与归纳

对规范化 Plan 做结构归纳；递归/重复使用显式递减度量。若 Layout 与 Rule 求值互相依赖，可使用剩余 Plan 深度和剩余有限工作量等字典序度量。

证明前驱输出满足后继前置条件；后继从前驱精确边界开始；Region 不破坏其他所有者；父边界/Scope 得以恢复；每个分支都进展、终止或返回允许的错误。

前向引用必须规定预读、影子值或延迟检查语义。否则 T1 拒绝该 Plan。

## 7. Source-to-Plan 与 Rust 精化

证据链包含三个独立定义的层次：
1. 源语义 ⟦S⟧src；
2. 规范化 Plan 语义 ⟦D⟧plan；
3. Rust 观察结果 RunRust(D,u)。

T0 建立源到 Plan 的保持性。T2–T7 建立通用模型性质。T8 建立 Rust 模拟/精化和安全终止。

明确识别可信组件，包括 Protobuf DescriptorSet 解析，以及若位于证明核心之外的 Lean/Rust 交换。不能默认为生成的 Protobuf 代码会保留自定义选项。

## 8. 复用已有 Lean 工作

已有 Lean 模块和定理 PR 是证明资产，不代表顶层证明已经完成：
- Bit/Byte、固定宽度字段、共享缓冲区、长度前缀和 Sequence append 引理可能复用；
- PR #150 的顺序 Core append 结果是候选组合引理；
- PR #151/#152 的 CodecModel.lean 是合同/类型骨架，不是已经完成的语义模型；
- 抽象引理必须映射到规范化构造器和 Rust 执行位置后，才能计入 T0–T8。

维护定理台账，记录定理、精确源提交、假设、构造器、T0–T8 目标、使用它的定理、Rust 函数、测试、状态和反例。优化目标是闭合依赖图，不是增加定理数量。

## 9. 协议实例义务

对每个 NAS/PFCP Descriptor，独立映射标准条款到元数据，建立良构性/支持性，证明必需路径得到表示，并验证合法/非法示例。语料回放和字段断言属于一致性证据，不能替代证明。

使用已有构造器的新消息不需要重新证明引擎；只有新构造器或构造器语义变化才需要新的通用证明。

## 10. 当前状态与下一道形式化门禁

已有有价值的本地 Lean 证明，但通用顶层模型、完整构造器语义、source-to-plan 定理和 Rust 精化尚未闭合。PR #152 是整合 Draft，并明确将 CodecModel.lean 标记为骨架。

工程设计的收敛顺序由 GitHub Issue #5–#10 单独跟踪。本文只负责证明计划，不拥有也不重复工程设计任务清单。除非 Owner 单独授权开展有明确边界的保证性实验，否则应在 Owner 接受完整工程设计后再开展正式证明工作。Lean 仍是可选工具，不是工程设计验收门槛。

在声明的支持范围内，T8 未完成之前，不得称 Rust 实现已被形式化验证。

## 11. 专项审计与工作说明

证明计划和证明专项指令位于当前目录；历史定理清单和导入审计资料保留在 `references/formal-verification/`：
- [形式化证明 Agent 指令](AGENTS.md)：定义本目录的职责和证据规则。
- [通用设计 Agent 指令](../../design/generic-codec/AGENTS.md)：定义工程语义权威关系和项目级实施门禁。
- [审计资料](../../../references/formal-verification/AUDIT-2026-12-28.md)：当前设计与 NAS 证明基线专项评审。
- [追踪台账](../../../references/formal-verification/TRACEABILITY.md)：T0–T8 基线、临时 F01–F08 对照、已有抽象证明证据、尚未实现的 Rust 映射及审计问题关闭条件。

2026-12-28 审计裁决为 **NOT READY FOR FORMAL-DESIGN FREEZE — MAJOR CHANGES REQUIRED**。主要阻断是整合后的 `CodecModel.lean` 仍是类型/合同骨架：重要语义、支持谓词、成本和 Rust 精化关系仍为占位内容。

已有 Kernel 检查通过的 Lean 定理，对其声明的抽象模型仍是有效证据，但不能据此宣称整个 Codec 证明已完成。

审计还指出缺少源 DescriptorSet → 规范化 Plan 的保持性证明、值域类型不足、拒绝/资源合同缺失、构造器语义不完整，以及 T0–T8 与 F01–F08 对照缺失。这些是设计/证明缺口，不是现有 Lean CI 失败。

本次审计没有修改证明源码或 Runtime 实现。

## 12. 设计、Schema、证明、Rust 和测试同步

形式化正确性依赖所有工件描述同一合同。对每个稳定需求/构造器 ID，维护一行追踪记录，关联协议条款/版本、源 DescriptorSet 选项、设计文档章节、CoreSyntax 构造器、独立 Load/Enc/Dec/Reject/Resource 语义、Lean 定理及假设、Rust 模块/函数和测试 ID。

语义变更遵循设计优先顺序：

提案与兼容性决策 → 工程设计/Schema 合同 → Rust 实现 → 测试和精确 HEAD CI → 跨工件评审及台账更新。

未来若使用 Lean，应更新其独立模型和义务，但不能把无关 Lean 工作变成 Rust 切片的前置条件。仅在明确标记为 **PROTOTYPE — NOT CONTRACT** 且获得授权时，实验才可先于设计。实验行为不能成为已接受的语义 Oracle。

测试成功或 Rust/Go 匹配不能解决规格冲突。若文档、Schema、Lean、Rust 或测试不一致，必须停止并分类漂移；依据协议标准和已接受 Schema 合同解决，再更新全部受影响工件。纯代码重构必须证明可观察行为不变。

所需 PR 清单、权威顺序、兼容性规则和工件归属由 Agent 说明规定。追踪台账是定理台账的扩展，不是第二套跟踪系统。

初始跨工件台账记录 T0–T8 基线、临时 F01–F08 对照、现有抽象证明证据、明确标记 NOT_IMPLEMENTED 的 Rust 映射，以及审计发现的关闭条件。F 单元映射仍是临时的，不能表述为证明完成。

## 13. 历史 Core Model 方案（已被取代）

早期 [Core Model 方案](../../../references/formal-verification/design-history/core-model-design-2026-12-28.md)仅作为历史资料保留。当前类型域和独立语义的规范性设计是 [semantic-contracts.md](../../design/generic-codec/semantic-contracts.md)。本文必须与当前权威文档对齐，不得回到历史方案。

本文是评审提案，不是已冻结的 Lean 语义。旧证明对照由追踪台账维护；F01–F08 资产只能在其明确证明过的抽象定义域内复用。

## 14. 精确 Lean 清单与第二轮评审

- [Lean 定理清单](../../../references/formal-verification/LEAN-THEOREM-INVENTORY.md)记录 NAS 整合提交中 88 个模块的全部 375 条定理声明，对比 357 项显式公理审计清单，并识别出 18 项遗漏。
- [第二轮评审](../../../references/formal-verification/REVIEW-2026-12-28.md)记录对 Byte 域健全性、通用/协议依赖方向、Descriptor-to-Load 证据、CoreSyntax 闭合、通用无逐消息定理范围、Rust 精化方法和审计覆盖的复核发现。

该评审是作者侧评审，不是第三方独立评审。CoreSyntax 设计仍为 CHANGES REQUIRED。

## 15. 指向规范数学语义合同

规范性数学定义由 [semantic-contracts.md](../../design/generic-codec/semantic-contracts.zh-CN.md) 唯一负责。本文从这些定义导出证明义务，不重复定义值域、构造器规则或操作语义。任何语义变更都必须明确评估受影响的 T0–T8 义务及其假设。

## 16. 证明阶段边界

本文是证明计划，不是工程任务清单，也不构成实施授权。工程设计的完成与接受由[通用设计索引](../../design/generic-codec/README.zh-CN.md)、仓库 Agent 指令和 Owner 的明确决定管理。

原则上，只有完整工程设计被接受后，才开展正式证明工作。若要提前开展有界的保证性实验，必须另行获得 Owner 明确授权。现有 Lean 工件在其假设和定义域被证明与已接受语义合同一致之前，只能视为历史证据或限定范围的证据。

Lean 证明完成不是接受工程设计的必要条件。反过来，工程设计被接受也不代表任何 T0–T8 定理已经证明，更不代表 Rust 已经精化该模型。
