> **规范性权威：** 本文是类型化语义域、CoreSyntax 含义、构造器执行、组合、拒绝、资源以及独立 Encode/Decode 关系的唯一规范性定义。其他文档可以摘要或应用这些合同，但不得重新定义。发生冲突时，以本文为准，并修订冲突文档。

> 迁移说明：本篇保留历史数学合同及其开放决策。当前八类型候选见[类型体系](type-system.zh-CN.md)，编码参数见[编码规则](encoding-rules.zh-CN.md)。历史 CoreSyntax 与 T0–T8 不等同于新语言的已冻结定义；需完成映射审查。当前优先 NAS 表达充分性，不启动 Rust 精化证明。


# 通用 Codec 语义合同——详细数学定义

[当前证明义务](../../verification/formal/traceability/TRACEABILITY.md#assurance-map) · A3-COMMON-001 · A3-COMMON-009 · A4-COMMON-005

**状态：** 详细设计修订稿；提议中，尚未冻结  
**日期：** 2026-12-28  
**范围：** 与协议无关的 Codec 语义；先 NAS，后 PFCP  
**设计输入：** [Schema 源描述合同](../generic-codec/schema-contract.zh-CN.md)、[端到端推导流程](../generic-codec/derivation-and-instantiation.zh-CN.md)。  
**证明计划：** [形式化模型与证明义务](../../verification/formal/formal-verification.zh-CN.md)。

本文用明确的定义域、构造器规则、不变量、状态转换和正确性论证替代概念性描述。当前用途是开展工程逻辑一致性评审，并为 Schema 细化和 Rust 实现提供可靠输入。本文不要求先使用 Lean，也不声称这些定义已经实现或经过机器证明。

## 当前候选设计与历史基线的关系

本文保留历史十一类 CoreSyntax 构造作为审计基线，不代表新语言必须保留十一类。源语言的定义以 [Schema 合同](../generic-codec/schema-contract.zh-CN.md) 为准。

新 Schema 不要求独立 Placement 语法。NAS Registry v8 的 10 条 Placement 规则、24 个分段优先尝试转换为有序 Sequence、条件、长度和局部边界。转换必须保持字段所有权、执行次数、分支、消费范围和双向语义。不得猜测尾部位置。

在全量审计及组合等价性复核完成之前，本文中 Placement 的构造、语义和证明义务均作为历史基线及待决项保留，而非新设计的最终要求。若组合无法表达合法布局，须提供具体反例，再决定是否保留独立构造。当前不冻结构造器数量，不授权实现。

## 0. 决策边界与记号

Runtime Profile（P）是 Codec Runtime 实际实现的有限、版本化能力合同，规定支持的构造器、选项语义、值代数、资源维度和协议编码规则适配器。P 是实现/Runtime 合同，不是每次调用或 Load 时由用户传入的协议选择器。SourceContract 必须标识协议和编码规则族，并声明所需语义版本。Load 根据该声明解析 Runtime 已支持的 Profile。如果无法唯一解析兼容 Profile，或源描述缺少必要信息，Load 必须明确失败；不得要求调用方补充协议事实。通用正确性结论针对所有被受支持 P 接受的有限 SourceContract 和规范化 Plan，而不是只针对已知消息名称清单。

必须区分三类陈述：

1. **定义（Definition）：** 固定对象或关系的含义。
2. **假设/前置条件（Assumption/Precondition）：** 限定定理量化范围，且必须有独立依据。
3. **定理义务（Theorem obligation）：** 需要证明的命题。把命题写在文档中不代表已经证明。

不得用恒真谓词、任意缩小的输入域、虚假零成本或一律拒绝代替规格。对主要关系给出适用的成功和拒绝见证。若某类结果按独立要求不可达，证明不可达并记录依据，不能人为引入相反行为。

记号：(S) 为源合同，(D) 为规范化 Plan，(C) 为每次调用的内部执行事实环境，(X) 为类型化值，(B) 为线上数据，(Q) 为资源预算，(O) 为可观察结果。C 由引擎根据 S、D、当前输入/值和执行进度创建并维护，不由公共调用方提供。

## 1. 基础数学定义域

### 1.1 Bit、Octet 与线上数据

定义：

`Bit := \{0,1\}`；`Octet := \{n:Nat \mid n<256\}`，等价于 `Fin 256`。线上数据是有限 Octet 序列：

`Wire := List Octet`

Nat 不允许隐式转换为 Octet。整数转换必须证明 (0\le n<256)。溢出必须报错；只有某个协议构造器明确规定模运算时，才允许截断或回绕。

`bitLength(B) := 8 × length(B)`。

规范的绝对 Bit 坐标从 0 开始，按 MSB-first 编号。绝对位置 (p)：

`octetIndex(p) := p / 8`  
`bitIndexMSB(p) := p mod 8`  
`bitAt(B,p) := B[octetIndex(p)] 中编号为 7-bitIndexMSB(p) 的位`

仅当 (p<bitLength(B)) 时，`bitAt` 才有定义。Octet 内的位编号与多 Octet 标量的字节序相互独立。

宽度为 (w)、起始位置为 (p) 的无符号大端 Bit 字段：

`readBE(B,p,w) := Σ(i=0..w-1) bitAt(B,p+i) × 2^(w-1-i)`

小端或协议特定的标量解释必须定义为独立命名函数，并单独证明其逆性质；不能通过悄悄改变 `bitAt` 来切换字节序。

### 1.2 坐标系

单独的 Nat 不是充分的坐标类型。定义：

`Coord := { frame: FrameId, offset: Nat }`

FrameId 只能是 AbsoluteWire、ParentRegion(regionId)、Segment(segmentId)、Placement(anchorId) 或 FieldLocal(fieldId) 之一。

每个 frame 都有明确的绝对 BitPos 原点：

`toAbs(frame, offset) := origin(frame) + offset`

仅当 frame 仍有效且 offset 位于其声明范围内时，转换才有定义。逆转换也仅对该 frame 内的位置有定义。

必须满足：
- 有效 frame 成员上的 toAbs/fromAbs 互为逆；
- 坐标转换保持 frame 包含关系；
- 坐标加法不得在没有显式转换的情况下跨越 frame；
- Bit/Octet 转换必须保持对齐条件；
- Descriptor offset 必须声明坐标系和单位。

Octet offset 绝不能被静默解释为 Bit offset。

### 1.3 Region 与 Cursor

Region 是绝对 Bit 区间，采用左闭右开形式：

`Region := { id: RegionId, start: BitPos, end: BitPos }`  
`RegionWF(R) := R.start ≤ R.end`

包含关系：(R1⊆R2) 当且仅当 (R2.start≤R1.start) 且 (R1.end≤R2.end)。不相交条件为 (R1.end≤R2.start) 或 (R2.end≤R1.start)。

只有构造器语义明确允许消耗零宽度时，才允许空 Region。

Cursor 定义为：

`Cursor := { pos: BitPos, limit: BitPos, region: RegionId }`

CursorWF 要求 pos≤limit，且活动 Region 拥有区间 [pos,limit)。每个成功的基础操作都必须返回精确 Cursor。失败操作默认不得暴露已推进的 Cursor；除非公共合同明确规定部分消耗可观察，否则失败必须原子化，不提交 Cursor 和输出。

### 1.4 类型化身份

身份必须使用互不兼容的类型，不能用可互换整数表示：

- SourceId：Descriptor 文件、DescriptorSet 摘要、Schema 版本；
- MessageId：SourceId 内的全限定消息身份；
- FieldId：MessageId 加字段编号/名称及来源；
- RuleId：稳定的自定义选项/规则身份；
- NodeId：规范化 Plan 节点身份；
- RegionId、SegmentId、AnchorId、BranchId、FactId、InterfaceId。

运行时出现位置另行表示：

`InstancePath := List (FieldId × Nat)`

其中 Nat 是重复项索引，不是 Schema 字段身份。Decode 后必须保留字段身份和出现位置，以支持字段级断言。

### 1.5 类型化值与 Presence

基于被接受的 Protobuf 子集，定义封闭值代数：

```
Value :=
  UInt(width, Nat)
| SInt(width, Int)
| Bool(Bool)
| Enum(EnumId, Int)
| Bytes(List Octet)
| Text(ValidatedText)
| Message(MessageId, FieldMap)
| Repeated(FieldId, List Value)
| OneOf(OneOfId, BranchId, Value)
```

FieldMap 是以 FieldId 为键的有限映射，重复键在构造上不可能出现。每个值必须满足字段声明的类型和值域。

字段存在性定义为 `Presence(A) := Absent | Present(A)`。Present(0)、Present(false)、Present(empty bytes) 均与 Absent 不同。不得根据标量默认值推断字段缺失。

条件求值使用独立知识域：

```
Knowledge(A) :=
  Known(A) | KnownAbsent | NotYetAvailable
| Contradictory(reason)
```

NotYetAvailable 不等于 false。它表示当前执行顺序尚未产生某个已声明依赖，但该依赖可以通过明确规定的预读或延迟检查获得。Contradictory 不等于 unknown。只能依靠带外调用方事实才能满足的依赖，不属于 V1 Runtime Knowledge 状态；除非交由独立协议/安全层处理，否则 Load 必须拒绝。Unsupported 和 ResourceExhausted 是执行结果，不是字段值。

### 1.6 执行事实与 Scope

执行事实环境是以 (namespace, FactId, InstancePath) 为键的类型化有限映射。V1 Namespace 仅包括 StaticLoad、ProtocolMessage、LexicalScope，不包含 CallerInput。StaticLoad 事实由经过校验的源描述/Plan 固定；ProtocolMessage 事实从当前消息的线上数据/结构化值派生；LexicalScope 事实由当前父子执行产生。键必须唯一。查询返回 Knowledge，不能在重复项中静默择一。

Scope 只沿声明的内部作用域链解析：当前实例，以及明确规定的最近父级/祖先。除非 SourceContract 显式声明内部导入/导出关系，否则兄弟 Scope 不可见。不得回退到调用方输入或隐藏的会话状态。

条件只能读取其静态声明的依赖集合。每项依赖都必须声明类型、内部 Namespace、Scope 规则、方向和可用时点。只有 wire-executable 依赖才能控制线上布局、字段边界、重复次数、消费边界或分支选择。所有此类依赖必须能从 SourceContract 和当前消息/值中推导；否则 Load 必须拒绝受影响的 Plan。明确标记为 SEMANTIC_ONLY 的源条件则不同：它作为类型化协议适用性元数据保留，基础结构 Codec 不执行它。即使其声明 Scope 包含 Decode，其中的外部事实也不会变成 Decode/Encode 依赖。独立协议符合性层可以使用自己的过程/状态模型评估这些元数据；V1 不将该状态传入通用 Codec。

## 2. SourceContract 与 Load 语义

### 2.1 SourceContract

`S = (sourceId, protocolId, encodingRuleId, semanticContractVersion, descriptorGraph, typedOptions, registry, clauseMap, unknownOptionsRaw)`

unknownOptionsRaw 必须保留每个无法识别的 option/extension 的字段编号、wire type、原始编码值、Descriptor 路径和来源工件信息。若解析器丢弃未知选项的原始字节，就不满足该 SourceContract。

SourceContract 至少包含：
- 明确的 protocolId 和 encodingRuleId，用于从源描述确定协议及线上编码规则；
- 所需 semanticContractVersion，以及适用的 Registry 身份/版本；
- 精确 DescriptorSet 身份和摘要；
- message/field/enum 类型、基数、显式 presence、oneof 归属；
- 有语义意义的声明顺序和线上布局顺序；
- 所有会影响线上语义的类型化自定义选项与扩展；
- 消息分派和协议注册表元数据；
- 来源信息和适用规范条款引用；
- 未知选项，以及它们是否可能影响线上语义的显式分类。

除非存在经评审的显式映射，否则 Descriptor 字段编号不是线上偏移，也不是协议 IE 标识。

### 2.2 独立源语义

`MeaningSource(P,S)` 仅按 P 的语言、类型化选项和编码规则解释 S。引用协议条文用于追溯。即使声明与条文矛盾，也保留声明实际给出的含义，供 [§5.5](#domain-coverage) 比较。区分两部分。

**线上格式语义（Wire Meaning）**，属于基础结构 Codec 的职责：
- 可在线上编码的结构化值及其允许的线缆表示；
- 可接受的接收数据；
- 解码后的类型化值及字段/出现位置身份；
- 消耗边界和保留/跳过的信息；
- 必须拒绝的线缆级情况及可观察错误类别；
- Profile 合同规定的结构和资源限制。

**协议适用性元数据（Protocol Applicability Metadata）**，由基础 Codec 保留但不执行：
- 类型化 SEMANTIC_ONLY 条件表达式；
- 稳定的规则/字段身份、Scope、Presence Relation 和规范引用；
- 表达式引用的外部过程/适用性事实。

更高层协议符合性组件可以使用自己的过程状态模型解释这些元数据。该组件及其状态不属于通用 Codec API，也不属于基础 Codec 的 Encode/Decode 正确性关系。不能混淆线上可解码性与完整协议语义合法性。

源语义独立于实际 Load、Rust、Go 和样例。协议侧的独立性另见 [§5.4](#independent-domains)。

### 2.3 Source 良构性与支持范围

语言良构只判断写法和抽象构造是否满足语言规则。`SourceWF(P,S)` 还要求 P 支持其必需语义。以下静态判据须独立于实际加载结果。

```
IdentityWF(S)
∧ DescriptorGraphWF(S)
∧ TypedOptionsWF(P,S)
∧ ReferenceWF(S)
∧ ScopeWF(S)
∧ LayoutWF(P,S)
∧ WireConditionWF(P,S)
∧ SemanticMetadataWF(S)
∧ LengthCountWF(P,S)
∧ DispatchWF(P,S)
∧ ProvenanceWF(S)
∧ UnknownOptionPolicy(P,S)
```

每个合取项都必须有构造性定义和反例。至少要求：
- 引用在声明的 Scope 规则下唯一解析；
- 每个影响线上语义的选项都被理解，否则拒绝；
- 每个必需源构造都属于支持 Profile；
- 长度、计数、单位、偏移和边界互不矛盾；
- 每个 wire-executable 条件依赖都有类型，并具有内部可用/推导策略；
- SEMANTIC_ONLY 元数据类型正确、引用唯一且得到保留，但不执行；线缆布局执行步骤不得引用此类规则；
- 分支选择确定，或声明确定的优先级策略；
- 源图有限，递归/重复执行具有良基边界。

不得用一个实现约束不明的黑盒谓词代替上述定义。

### 2.4 规范化 Plan

规范化 Plan 是不可变的有限树/图：

`D = (profileId, rootNodes, nodeTable, fieldTable, ruleTable, regionTable, dispatchTable, provenance)`

V1 Plan 是有限无环图（DAG）；任意环必须在 Load 阶段拒绝。多个父节点可以引用同一不可变子 Plan。递归协议 Schema 未来若要支持，必须增加显式递归引用构造器并规定有界执行合同，不能用未经检查的图环表示。

每个 Plan 节点必须具有：
- 稳定 NodeId 和源来源信息；
- 类型化构造器及参数；
- 显式子节点顺序；
- 显式 Region/frame 所有权；
- 静态检查过的依赖集合；
- 源选项引用；
- 声明的语义版本。

Plan 不得包含未解析源引用、无类型偏移、重复身份键、未知的必需选项或隐式运行时猜测。

`PlanWF(P,D)` 是对应的规范化不变量，必须保证每个执行判断都有明确定义。


### 2.4.1 三层对象：Grammar、IR 与 Plan

为避免把“语法定义”“语法树”和“可执行计划”混为一谈，统一采用以下三个对象。它们是不同阶段的产物，不是三个公共 API：

| 对象 | 定义 | 是否绑定具体协议实例 | 是否可执行 |
|---|---|---:|---:|
| CoreSyntax Grammar | 构造器集合、类型化参数、良构规则和组合规则 | 否 | 否，是语言定义 |
| CoreSyntax IR | Schema 经确定性、无损 Lowering 后得到的协议无关规范化结构；仍保留类型化参数、依赖和来源 | 仅保留来源身份，不绑定运行期消息入口 | 否，是编译中间表示 |
| Plan | CoreSyntax IR 经引用解析、Profile/消息绑定、静态检查和预计算后得到的不可变执行结构 | 是 | 是，由 Runtime 执行 |

本文及架构中的 Load 是唯一公共加载操作。其内部逻辑阶段为 Descriptor 前端、Source Contract 检查、Schema→CoreSyntax IR、IR→Plan。Load 对外只返回 Loaded(ProfilePlan) 或类型化 LoadError。CoreSyntax IR 是内部中间产物，可以在诊断、审计和测试中导出，但不构成第二个公共加载 API。

semantic-contracts.md §2.4 中的 D 统一表示 **ProfilePlan**，不表示 CoreSyntax Grammar 或 CoreSyntax IR。该 Plan 可以包含共享的消息入口和可复用子计划。

### 2.1.2 Plan 的粒度

V1 的 Load 输出是一个 ProfilePlan，而不是每个消息单独重复编译的独立 Plan。ProfilePlan 至少包含：

- Profile 身份、版本和来源；
- DispatchTable：消息/IE 入口到 MessageEntry 的唯一映射；
- MessageEntry：具体消息的根节点、边界合同和消息级元数据；
- NodeTable：共享、不可变的规范化节点；
- Field/Rule/Region/Placement 元数据表；
- 子计划引用和完整来源关系。

一个 MessageEntry 可以引用共享 NestedValuePlan。相同的结构定义在同一 ProfilePlan 内只规范化一次；不得因多个消息引用而复制出语义不同的副本。若未来支持跨 Profile 缓存，必须以 Profile/Schema/Registry/语义版本的完整身份作为缓存键，并另行定义缓存生命周期。

Decode/Encode 每次调用创建独立 CallState，包括 Cursor、当前 MessageEntry、InstancePath、事实环境、重复索引、临时输出/值和资源记账。CallState 不得写回共享 ProfilePlan。ProfilePlan 的 DAG 节点允许多父引用，但禁止任意环；V1 递归 Schema 在 Load 阶段拒绝，除非显式递归引用合同另行获批。

### 2.5 Load 关系与保持性

必须使用独立关系，而不能用实现行为定义源语义：

`LoadSpec(P,S,D,result)`

result 为 `Loaded(D)` 或 `LoadError(e)`。

LoadSpec 表示未被预算截断的逻辑处置。实际加载必须在充足预算下实现该处置。所有预算下的拒付、错误优先级和发布另按 [§16.3](#execution-adequacy) 核对。

<a id="load-totality"></a>
**完整性与排他性。** 固定有效 Profile P。InScope(P,S) 覆盖所有进入源模型检查的候选，含矛盾及不支持的候选。按 §2.3 独立判定 SourceWF。RejectSource 包括矛盾声明、不支持的必需构造、无法解释且影响线缆的选项以及其余规定拒绝。两者须互斥且穷尽（⊕）。拒绝规则不能由加载器返回值倒推。无法解析为候选的原始工件在 §2.6 单独核验。

令 Outcomes(P,S) 汇总同一次逻辑加载的所有可能结果，包含每个可能发布的计划及所有失败。它是 LoadSpec 对计划参数取存在量化的结果集。计划参数在失败时取空标记。e 表示完整的失败观察，包括阶段、类别、可用位置和对外发布轨迹。仅看错误返回值不能证明没有提前发布。RequiredLoadError 核对首错，NoPublication 要求无部分发布。以下各式均限上述范围。

```text
∀ P,S. ProfileOK(P) ∧ InScope(P,S) ⇒
    (SourceWF(P,S) ⊕ RejectSource(P,S)) ∧ Outcomes(P,S) ≠ ∅

∀ P,S,D. ProfileOK(P) ∧ InScope(P,S) ∧ Loaded(D) ∈ Outcomes(P,S) ⇒
    SourceWF(P,S) ∧ PlanWF(P,D) ∧ ObsEq(MeaningSource(P,S), MeaningPlan(P,D))

∀ P,S,e. ProfileOK(P) ∧ InScope(P,S) ∧ LoadError(e) ∈ Outcomes(P,S) ⇒
    RejectSource(P,S) ∧ RequiredLoadError(P,S,e) ∧ NoPublication(e)
```

因此合法源至少产生一个计划，且每个结果都是等价计划。必拒源只能产生规定失败。允许多个物理布局，不能只找出一个正确布局就跳过其余出口。另证实际加载在每个预算下安全终止。预算充足时必须实现上述处置，预算不足时检查首次拒付和无发布。

ObsEq 是可观察等价，不是 Descriptor 树相等。比较内容包括：
1. Encode 可接受域和允许的线上结果；
2. Decode 可接受域、值、消耗终点和保留信息；
3. 必须拒绝的类别/阶段；
4. 合同可观察的资源限制和结构边界。

Load 完备性以 SourceWF 和有限支持 Profile 为前提，不要求接受错误 Descriptor。

### 2.6 真实 DescriptorSet 的证据桥接

<a id="artifact-bridge"></a>
**独立解释和实际读取。** 固定源码、导入、选项定义、生成工具版本、参数和实际 DescriptorSet。以 A2 的语言解释为预期，核对工件确实保留所有相关区别。再核对实际解析及静态检查得到同一源合同。若仅提供 DescriptorSet，结论限于该工件。字节摘要只能标识工件。

- 工件本身可见的损坏、非法引用或歧义，须按规定阶段拒绝且不发布计划。
- 若生成器漏掉一个选项，输出仍与另一份合法源的工件完全相同，单靠该工件无法判别原意。应判定源码到工件的保真证据失败，不能要求加载器猜测。若无可信生成假设或独立核验，源码级结论保持开放。
- 对每个实际发布的计划，分别以独立解释的 S 构造预期语义，再核对 S → I、I → D 及实际计划对 D 的表示关系。不得用实际输出反向定义预期计划。

手工编写的 Lean 快照只能证明该快照的性质，不能作为 Load 证据。提取/解析必须保留自定义选项和来源信息，并能从固定源工件重复生成。

## 3. 最小 CoreSyntax 语法

### 3.1 语法

候选封闭语法：

```
PlanNode :=
  Primitive(PrimitiveSpec)
| Sequence(NonEmptyList PlanNode, SequenceTailPolicy)
| BoundedRegion(BoundarySpec, PlanNode, TailPolicy)
| Choice(SelectorSpec, NonEmptyList Branch)
| Presence(PresenceSpec, PlanNode)
| Repeat(RepeatSpec, PlanNode)
| Placement(PlacementSpec, List Segment)
| Nested(MessageId, PlanNode)
| OpaqueBytes(LengthSpec, RetentionPolicy)
| Delegate(InterfaceId, LengthSpec, InterfaceContract)
| Dispatch(DispatchSpec, Map Selector PlanNode)
```

这是候选语义语法。只有在 §4 中定义并评审完整合同后，构造器才能被接受。

### 3.2 构造器精简决策

**Placement：** 使用一个 Placement 构造器，通过类型化坐标系表达绝对、父级相对、Anchor 相对或 Segment 相对。不能仅因历史 Runtime 路径不同，就保留 bitfieldPlacement 和 absolutePlacement 两套构造器。相对 frame 放置的 Primitive = Primitive + Placement。若要增加独立构造器，必须提供无法由统一形式表达、且可观察语义确实不同的反例。

**OpaqueBytes 与 Delegate：** 必须保留为不同构造器。OpaqueBytes 将区域视为不解释的字节，并按策略保留/重新输出。Delegate 按声明的接口合同调用另一个 Codec，并返回类型化委托结果。二者的值域、语义、错误传播和信任边界不同。

**Length 与 Condition：** 它们是类型化表达式/参数，不是独立执行构造器。其求值有独立语义，并由 BoundedRegion、Repeat、Presence、Choice 或 Primitive 使用。

**Scope：** Scope 是值和事实的身份/解析规则，不是线上操作；由类型化引用和执行事实环境查询表示。

**Dispatch：** 若 Selector 读取、错误、边界和观察结果等价，可以规范化为 Choice。只有当 Dispatch 具有独立注册表/未知 Selector 合同，才保留源级 Dispatch 构造器；规范化必须保留来源信息。

### 3.3 Primitive 规格

PrimitiveSpec 包含 FieldId、声明值类型、宽度/长度表达式及单位、有无符号、标量字节序、Octet 内位序、范围/枚举约束、保留位策略和源来源。Primitive 本身不拥有线上地址：起始位置由父节点提供。Sequence 提供当前 Cursor；Placement 提供经过验证的定位 Region。这样可以防止 Primitive 内嵌绝对偏移绕过 Sequence 的 Cursor 顺序。

Primitive 字段没有隐式默认宽度、字节序、Presence 或 Padding 规则。Presence 必须由外层 Presence 节点或显式的方向包装器表达。

## 4. 独立构造器语义

### 4.1 执行状态与结果

Encode 状态：

`EState = (D, C, Region, ValueEnv, WriteMap, Q_remaining)`

WriteMap 是有限偏映射：`BitPos → (Bit × PrimaryWriterId)`。每个物理输出位必须恰好有一个写入者。多个逻辑字段只有通过显式 alias/selector 关系才能观察或派生同一位，不能各自重复写入。位于同一 Octet 的不相交字段拥有不同 Bit 位置，因此可分别拥有。对同一位的冲突写入必须在 Load 或 Encode 修改数据前拒绝。

Decode 状态：

`DState = (D, C, Region, Cursor, ValueEnv, RetainedMap, Q_remaining)`

操作关系：

```
D ; C ; R ; X ; Q ⊢ enc ⇓ Success(W,Q')
D ; C ; R ; B ; Q ⊢ dec ⇓ Success(X,K,Ret,Q')
```

或产生类型化失败：

`... ⊢ enc/dec ⇓ Failure(stage,error,observation,Q')`

这些关系描述形式化引擎。§5.1–§5.2 定义源端成功关系，§5.4–§5.5 定义独立协议要求与符合性。

活动 Region 须良构且位于父 Region 内，引用须有类型且在可见 Scope 中，读写限于活动区域。成功子节点须返回父节点要求的精确边界。执行受计费动作须先通过预扣。预扣失败本身是有效的终止转移，按 §16.3 核验，不能以预算不足为由排除这条执行。

### 4.2 Primitive 固定宽度字段

宽度为 (w) 的无符号 Primitive，其起点 (p) 由父节点提供：Sequence 使用当前 Cursor，Placement 使用 Segment 已验证 Region 的起点。值 (n) 可接受当且仅当 (0≤n<2^w)，且 [p,p+w) 位于活动 Region 内。

Encode 将独立定义的 `bits_BE(n,w)` 写入 [p,p+w)。Decode 读取这些位，返回值和消耗终点 p+w。需要其他字节/位序时，必须使用单独定义的读写函数对。底层 Wire 函数可接收显式绝对 BitPos，但这不意味着语义层 Primitive 可自行定位。

必须证明：
- 写后读在字段 Region 上返回原值；
- 对可接受字段，读后写保持原始位；
- 所有权 Region 之外的相邻位不变；
- 不得在父 Region 外成功；
- 非法值和截断字段在指定阶段拒绝；
- 返回 Cursor 精确等于 p+w。

有符号 Primitive 必须定义特定二进制补码或协议规定的解释，并仅在声明的可表示范围内证明逆性质。不得仅根据 Protobuf 存储类型推断有符号性。

### 4.3 有序 Sequence

对于 `Sequence([n1,...,nk], tail)`，子节点按声明的语义顺序执行。若第 i 个子节点从 Cursor (c_i) 开始并消耗 (d_i) 位：

```
c1 = parent.start
c(i+1) = ci + di
ck+1 ≤ parent.end
```

每个子节点必须接收前一个子节点精确返回的 Cursor。不存在的 Presence 子节点返回原 Cursor。子节点不能用隐藏的绝对偏移覆盖该 Cursor。Decode 组合必须传递精确 Cursor 和 ValueEnv；后续子节点只能看到合同规定已可用的值。

SequenceTailPolicy 只能是：
- ExactEnd：要求最终 Cursor = parent.end；
- ReturnRemainder：将 [finalCursor,parent.end) 返回父节点，父节点必须显式消费或保留；
- ExplicitRemainder(child)：执行声明的 remainder 子节点，要求其精确消费到 parent.end。

Root 上只有在公共 framing 合同明确暴露或处理 remainder 时，才允许 ReturnRemainder。

Encode 组合只有在每个物理位恰好有一个 PrimaryWriterId 时才能合并子 WriteMap。Root 中声明消息输出范围内的每一位必须归属于字段、声明的保留常量，或显式支持的保留策略；不得静默补零。消息范围之外的 remainder 由父级 framing 合同管理，不视为输出位所有者。

Sequence 是连续 Cursor 布局的组合构造器。若子节点占据非连续或 Anchor 相对位置，必须使用 Placement，不能伪装成顺序 Cursor 布局。所有子节点和尾部策略成功时 Sequence 才成功。失败不提交成功的部分值或部分 Wire；父节点只看到一次原子成功或一个类型化失败。

组合定理：若每个子节点满足局部合同、每个子节点从前一节点精确终点开始、子 Region 均位于父 Region 内且写入所有权兼容，则 Sequence 满足聚合合同，最终位置等于各子节点消耗宽度之和。

### 4.4 BoundedRegion 与长度语义

BoundarySpec 包含源表达式、单位（Bit 或 Octet）、原点（长度前缀之后、字段起点、父起点或其他显式 Anchor）、包含策略（前缀/头部/尾部）、算术宽度和溢出策略、精确性策略及最大允许长度。

`evalLen(C,Env)` 返回 Known(n)、Unknown(reason) 或 Invalid(error)。Unknown 不能转换成 0。

对前缀派生 Region，设 (h) 为前缀宽度、(n) 为解码的前缀值。子 Region 为 [childStart, childStart + unitScale×n)，必须先检查乘法/加法，再验证其位于父 Region 内。

Decode 读取前缀，并分别确定 prefixEnd、childStart、childEnd、containerEnd。执行子节点前先检查算术和父边界。子节点在 [childStart,childEnd) 中执行，并返回 childConsumedEnd。

- Exact：要求 childConsumedEnd = childEnd；
- AllowTrailingOpaque：将 [childConsumedEnd,childEnd) 作为保留的 Opaque 数据返回；
- ExplicitRemainder：声明的 remainder 子节点必须精确消费 [childConsumedEnd,childEnd)。

三种策略成功后，BoundedRegion 都返回父 Cursor containerEnd。任何策略都不得静默忽略尾部 Bit。不允许部分消费时必须拒绝。

Encode 必须根据精确的 child 和 remainder 表示独立派生或校验前缀。若由内容派生，调用者提供的值不一致时必须报 Encode 错误。前缀是否包含在外层 Region、子节点原点和前缀归属，都必须由 BoundarySpec 明确。

必须证明：无溢出、前缀/子 Region 边界一致、不越界读写、Exact 下精确结束，并拒绝截断或调用者长度不一致。

### 4.5 Choice 与 Discriminator

SelectorSpec 定义 Selector 类型、唯一 SelectorSource、分支映射、未知 Selector 行为、唯一/优先选择模式和分支 Region 合同。SelectorSource 只能是：
- AtCursor(width)：Choice 消费该 Selector 后再执行分支；
- AvailableFact(FactId)：已经解码/派生的事实，不额外消费 Bit；
- Positioned(PlacementRef)：从声明的定位 Region 读取，并明确其所有权和 Cursor 效果。

唯一选择模式下必须恰好一个分支谓词为真。零个匹配为 NoBranch；多个匹配为 AmbiguousBranch。优先级选择模式必须把优先级顺序写入源合同，选择第一个为真的分支。未知依赖产生 UnknownSelection，不得视为 false。

Encode 根据类型化 OneOf 值或声明 Selector 选择分支，并验证二者一致。Decode 在有界预读规则下读取 Selector，选择分支，返回选中的 BranchId 和值。除非显式共享所有权，否则分支不得重新解释或覆盖 Selector 位。

必须证明：选择确定、Selector/OneOf 一致、无分支歧义、未知 Selector 拒绝、分支边界保持。

### 4.6 Presence、Wire Condition 与 Semantic-only 适用性

基础 Codec 只执行 **WirePresenceSpec**。它分别包含从源合同和当前值/消息推导的发送与接收谓词：

```
SendWirePresent(C,X,scope) : Decision
RecvWirePresent(C,B,Env,scope) : Decision
```

Decision 为 Yes、No 或 Unknown(reason)。Wire Condition 求值器是对引擎派生 Knowledge 值的类型化偏解释，不得读取调用方提供的过程状态。

Encode：
- Yes 要求字段值为 Present，并编码子节点；
- No 要求字段值为 Absent，且不输出子节点 Bit；
- Unknown 以 InvalidConditionState/UnavailableDependency 失败；
- 字段值与 Wire Predicate 矛盾时失败。

Decode：
- 实际 IEI/Tag/Selector 和封装规则决定可选线上字段是否存在；
- Wire-executable 条件可以使用内部派生事实，进一步约束声明的布局/Conditional Block；
- 不存在的可选字段返回 Absent，不消耗子节点 Bit；
- 不能仅因还有剩余字节就认为字段存在。

Protobuf optional 字段不自动等于线上 optional。Wire Presence 由声明的线上格式、Dispatch 和 wire-executable 条件决定。

标记为 SEMANTIC_ONLY 的源条件**不是** WirePresenceSpec。必须将其作为类型化 ProtocolApplicabilityMetadata 保留，包括表达式、Scope、Presence Relation、字段身份和规则身份。基础 Codec 不执行它。其 Scope 可以声明 encode 或 both；这只是更高层协议校验器的元数据，不是要求公共 Decode/Encode 提供 Context。尤其是 NAS Presence Relation 真值表属于协议语义元数据，基础结构 Codec 不应用该关系。

每个 wire-executable 接收侧依赖都必须声明内部推导来源：之前已解码字段、有界预读字段、外层边界/计数/终止符，或提交前完成的延迟校验。不允许显式调用上下文作为来源。缺少内部推导来源的 Wire 依赖必须由 Load 拒绝，不能留给调用方补充。SEMANTIC_ONLY 条件可以包含外部过程事实，但只保留、不执行。Wire 执行中的前向引用，只有在声明安全预读、影子值获取或提交前延迟校验，并精确规定 Region/所有权/Cursor 效果时才允许。否则 Load 必须拒绝 Plan。

### 4.7 Repeat

RepeatSpec 必须且只能声明一种有限终止依据：
- FixedCount(n)；
- DerivedCount(expr, maximum)；
- RegionExhaustion(boundary, positiveProgress)；
- ExplicitTerminator(terminator, maximum, terminatorOwnership)。

同时声明 elementMinimumConsumption 和尾部策略。RegionExhaustion 只在精确到达声明边界时成功；若剩余非空数据不足以构成下一个最小元素，应报 TruncatedInput/InvalidRemainder，不能视为正常结束。FixedCount/DerivedCount 精确执行 n 个元素并将最终 Cursor 返回父节点，由父节点尾部策略决定 remainder。ExplicitTerminator 必须声明 Repeat 是消费终止符还是把终止符起点返回父节点，不能重复消费。

每轮迭代必须推进 Cursor、消耗一个有限计数，或严格减少其他显式良基度量。Marker 循环不能在无进展情况下成功。除非有限计数持续减少，否则拒绝空元素。

Decode 返回有序值列表和唯一 InstancePath 索引。Encode 要求值数量符合声明的计数/长度规则。分配或迭代前必须检查最大计数和资源预算。

必须证明：对剩余计数/Region 度量归纳可得终止和父边界保持；按声明口径计算完成次数，保留全部实例时才等于有效列表大小（见 §8.4）；实例身份无重复。

### 4.8 Placement（历史基线，待替代裁决）

PlacementSpec 包含一个稳定 AnchorId 及其推导方式、坐标系、有序 SegmentId 列表、每段的起点/宽度/边界/所有者集合/分支条件、恰好执行一次策略、覆盖/空洞策略及共享 Bit mask 策略。

Anchor 必须由唯一且静态可证明的源确定，或通过明确规定的预读获得。运行时扫描“看起来像尾部”的字节不是有效 Anchor 规则。

每个活动 Segment 都转换为绝对左闭右开 Region。Load 必须证明边界和所有权。对同时活动的任意两段，它们必须不相交，或由显式共享 Bit mask 合同证明位所有权不冲突。条件不活动的 Segment 不占用字节，除非合同明确规定。

Encode 对每个所有位恰好写一次；Decode 使用相同的活动分支和边界合同读取各 Segment。语义 Segment 顺序必须显式声明，不能从物理偏移顺序推断。子结果按 FieldId 和 InstancePath 合并，不能只依赖列表位置。

必须证明：Anchor 唯一、坐标转换正确、两两所有权兼容、恰好执行一次、Encode/Decode 边界对应、未拥有的相邻位保持不变。

### 4.9 Nested Message

`Nested(MessageId, child)` 在位于父 Region 内的子 Region 中执行，并扩展词法 Scope/InstancePath。子节点不能解析兄弟字段，也不能逃逸到无关父级。返回时恢复父 Scope 和边界。

嵌套值携带声明的 MessageId。V1 拒绝递归声明环。仅在将来明示批准递归构造后，且只有运行时输入有限且执行度量递减（例如剩余有界字节、显式深度预算或有限子计数）时，才接受递归嵌套。

必须证明：子节点健全性加 Region 包含关系和 Scope 扩展可推出父级嵌套健全性；子节点失败不提交部分嵌套值。

### 4.10 OpaqueBytes

`OpaqueBytes(length, retentionPolicy)` 精确读取或写入声明的有界字节区域，不解释其内容。值是带精确长度的类型化字节序列。RetentionPolicy 决定重新输出时是否保留、是否暴露给调用者，或是否在协议允许丢失时丢弃。

OpaqueBytes 不调用其他 Codec，也不声称内部消息有效。其语义是边界精确、必要时字节保持、资源有界。

### 4.11 Delegate

`Delegate(interfaceId, length, contract)` 将精确有界 Region 交给独立指定的 Codec 接口。InterfaceContract 必须定义输入/输出类型、接受的 Profile/版本、精确输入 Region 和消耗边界、原始字节保留策略、错误映射和优先级、资源预算分配/返回用量，以及支持方向。

除非单独验证，否则被委托实现不属于通用 Core 证明范围。只有在接口假设显式时，通用引擎才能证明边界隔离和合同组合。Delegate 不得读取分配 Region 之外的字节，也不能在 remainder 未核算时返回成功。

委托是明确的信任边界，不能误标为 Opaque 保留。

### 4.12 Dispatch

DispatchSpec 定义 Selector 提取、Selector 值域、唯一注册表映射，以及未知/歧义行为。Load 必须证明注册表键在 Profile 下唯一。Decode 只读取 Selector Region，选择一个 Plan，再在选定消息边界内解码 remainder。Encode 要求值的 MessageId 唯一映射到 Selector，并一致输出 Selector。

仅当 Selector 读取、错误、边界和观察结果等价时，Dispatch 才能规范化为 Choice。未知 Selector 必须 fail closed。

## 5. 源规格与独立协议要求

`EncSpec` 和 `DecSpec` 分别是 §16.1 的 `sendWire` 和 `receiveWire`，亦记作 `SourceWireEnc` 和 `SourceWireDec`。二者只回答声明允许哪些成功结果。协议是否要求这些行为由 §5.4 独立确定。

### 5.1 Encode 规格

`EncSpec(P,S,C,X,B)` 成立，当且仅当：
1. X 对 S 类型正确，并满足线上发送侧值约束；
2. 线上合同要求的必需/禁止字段及 oneof 条件成立；
3. 标量、枚举、长度、计数和 Discriminator 值均被允许；
4. B 满足源编码规则规定的字段顺序、Bit/Byte 解释、保留位和边界；
5. 派生长度/计数与编码内容一致；
6. B 符合 SourceContract 的规范线上格式语义；
7. 若 Profile 要求规范化输出，则满足 Canonicalization 规则。

`EncSpec` 可以允许多种编码。若源合同规定规范形式，`CanonEnc` 独立给出必须遵守的限制，源和计划均应用该限制。若合同授权实现任选，具体选择只约束 [§16.3 的执行](#execution-adequacy)，不能据此缩小源关系。

### 5.2 Decode 规格

`DecSpec(P,S,C,B,X,K,R)` 成立，当且仅当：
1. B 是有界线上数据，且声明了相关输入 Region；
2. 线上结构符合接收侧 Wire 规则，包括 Dispatch 和 wire-executable 布局条件；
3. X 保留字段类型、FieldId、oneof 选择、重复顺序和 InstancePath；
4. 区分缺失、存在但值为零、未知和保留数据；
5. K 是声明单位下精确的消耗终点；
6. R 精确包含合同要求保留或报告的信息；
7. 只有外层边界策略允许时才接受尾随字节。

Decode 可接受域不能定义为 Encode 的像。接收侧 Wire 规则可能接受发送方不会生成的表示，也可能拒绝结构上可编码的值。SEMANTIC_ONLY 协议适用性条件不属于基础 Decode 关系。

### 5.3 引擎执行与正确性

定义独立引擎关系：

```
ExecEnc(P,D,C,Q,X,B,Qused)
ExecDec(P,D,C,Q,B,X,K,R,Qused)
```

它们由 §4 的构造器规则推导，不调用实现代码。

健全性：

`ExecEnc(...) → EncSpec(...)`  
`ExecDec(...) → DecSpec(...)`

以下为 [§16.3](#execution-adequacy) 在源端成功域上的推论。固定从 S 正确加载的 D、对应内部事实和已获授权的策略 σ。入口和请求选择随输入传递。Enoughσ 表示到达规定终点所需的预算充足。

```text
WireValueAdmissible(P,S,C,X) ∧ Enoughσ(Encode,X,Q)
  ⇒ ∃ B,U. ExecEnc(P,D,C,Q,X,B,U) ∧ EncSpec(P,S,C,X,B)
WireAdmissible(P,S,C,B) ∧ Enoughσ(Decode,B,Q)
  ⇒ ∃ X,K,R,U. ExecDec(P,D,C,Q,B,X,K,R,U) ∧ DecSpec(P,S,C,B,X,K,R)
```

受支持 Runtime Profile、良构 Plan 和资源范围之外不主张完备性。

<a id="independent-domains"></a>
### 5.4 协议输入域和源输入域

**提案 · 2026-12-30。** 令 Γ 表示经评审的协议版本、适用引用与裁决、角色、入口、支持承诺、接口和委托边界。Γ 对应 [#35](../../verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md) 中的协议规格。本文的 P 始终指 Runtime Profile。方向 d 分别取 Encode、Decode。先固定 Γ，再评估候选 S。两侧共用 §1 的数学对象和单位，各自确定约束。

| 方向 | 协议侧候选输入 UΓ(d) | 源侧候选输入 Uₛ(d) |
|---|---|---|
| Decode | 入口允许提交的所有有限字节串及其区域。含空串、截断、未知、越界、重复和必须恢复的情形 | 同一串及同一区域。声明缺少入口或分支须暴露为缺口或实际拒绝，不得先用解析成功筛选 |
| Encode | 按协议和接口描述的候选结构值。包括必须表示的值、禁止组合及约定诊断的非法请求。保留缺席、显式零、分支、顺序和请求的选择 | 按 S 的类型、存在性和输入合同可提交的值。含能提交但违反约束的值。无法表示的协议值须另查映射 |
| Load（另列） | 单独按语言和接口合同划分有效、矛盾及不支持的源 | A5 核验实际入口及诊断。Load 成功不得作为筛选收发要求的条件 |

**协议侧（A0–A1）。** 从 UΓ(d) 逐项区分本层须处置、另层负责、规范未规定、有依据排除及待决。记录出处、覆盖范围和理由。接口补足的规则注明来源。外部委托仍须检查本层定界、交接、错误和保留。未裁决的范围内情形阻断相应结论。令 IΓ(d) 为本层承担处置义务的输入，包括要求拒绝的输入。报告结论时同时给出 UΓ 的划分，不能只报告 IΓ。

对每个 u ∈ IΓ(d)，用独立条件 Hᵢ(u) 确定生效规则。先按有出处的例外和优先级处理规则重叠，再对其余约束取交，得到允许观察集 AllowΓ(d,u)。要求至少有一条生效规则且交集非空。无规则命中是缺口。规定成功时排除拒绝，规定拒绝时限定允许的阶段及错误。局部恢复须约束异常值的作用、后继字段、终点及报告。允许任选时保留全部合法选择。调用方有权指定的选择纳入输入，逐项覆盖。

令 EΓ(d,u) 为处理优先级后生效的规则集合，Allowedᵢ(d,u) 为第 i 条规则允许的观察。令 JΓ(d) 为 IΓ(d) 中由 Γ 预先交给源模型处置的部分。其余输入须由指定入口给出处置证据。

```text
∀ d ∈ {Encode, Decode}, u ∈ IΓ(d):
    EΓ(d,u) ≠ ∅
    AllowΓ(d,u) = ⋂ { Allowedᵢ(d,u) | i ∈ EΓ(d,u) }
    AllowΓ(d,u) ≠ ∅
```

**源侧（A2–A3）。** 对 v ∈ Uₛ(d)，从 P、S 和 v 按语言及编码规则推导 Outₛ(d,v)。取全部成功、局部恢复、拒绝及明确的不支持结果。成功分量分别是 §5.1 和 §5.2 的关系，拒绝见 §6 和 §16.5。C 仅取从该输入按规则派生的内部事实。不得任选有利的 C，或用 Γ 过滤结果。缺少推导保留为空集。源声明、编译结果、执行轨迹、样例和源端算出的边界均不得决定 IΓ、Hᵢ 或 AllowΓ。共享计算须独立证明其符合条文。固定 Γ 改动 S 后，三者应保持不变。

<a id="domain-coverage"></a>
### 5.5 跨域覆盖与结果约束

**表示。** 固定输入关系 M(d,u,v) 和观察投影 π。记 M(d,u) 为全部对应的 v。Decode 保持字节、起点、上界和单位。Encode 只变换表示。不得代替 Schema 预先编好报文或合并要求互斥结果的输入。反查每个声称支持的源端请求，给出覆盖其语义的协议输入，或独立说明扩展、非法请求或排除依据。对外可达的额外行为不得靠不列入 M 逃过检查。

M 由接口和字段对应关系预先固定，须逐项证明其忠实且覆盖所有约定的别名。若同一 v 表示多个 u，其结果须同时满足这些 u 的所有要求。若接口承诺某个选项可请求，M 不能丢弃该选择。

令 Vₛ(d) 为接口在本范围可提交给 S 的全部请求，按接口合同独立盘点。令 Xₛ(d) 为经独立分类、在本次协议主张之外且另有处置依据的请求。先检查 M 的值域落在 Vₛ(d) 且不含 Xₛ(d)，再证明反向覆盖。

```text
∀ d ∈ {Encode, Decode}, v ∈ Vₛ(d) ∖ Xₛ(d):
    ∃ u ∈ JΓ(d). M(d,u,v)
```

**观察。** π 对每个结果有定义，保留 Γ 要求的字节或经证明的等价、值及存在性、分支、顺序、重数、精确终点 K 和单位、保留信息 R、恢复、首错阶段和偏移、失败原子性。只能抹去有依据的表示差异。禁止重解码、补字段或事后丢弃错误。接口在进入源模型前就必须拒绝的非法请求由对应入口证明拒绝及无提交，单列在接口义务中。不得用它豁免必须可表示的值。

**符合性（A4）。** 对交由源模型处置的每个方向和输入，记 π[T] 为逐个投影集合 T 的结果。对同一份 S 和预先绑定的 M、π，联合核验表示保真、上述反向覆盖及下列条件。A4 核实分工及接口前提，A8 另证入口实际履约。A4 无须假定实际加载或交付已成功。

```text
∀ d ∈ {Encode, Decode}, u ∈ JΓ(d):
    M(d,u) ≠ ∅
    ∀ v ∈ M(d,u):
        Outₛ(d,v) ≠ ∅
        π[Outₛ(d,v)] ⊆ AllowΓ(d,u)
```

处置归属由 Γ 预定。各层的局部结论分别记录，只有核验真实入口后才可主张交付符合性。若成功是唯一允许的处置，非空和包含共同保证成功。若必须拒绝，同理保证指定拒绝。若允许两种等价编码且未承诺可选，给出其中一种即可。执行与编译分别适用 §16.3 和 §16.4。

**预算。** 上式先检查逻辑收发语义。另对每个约定的单次调用预算 Q，按预先约定的计费、预扣及 §6.3 优先级比较带用量的观察。预算充足时应保持逻辑处置。必须证明所需资源界可达，或报告无法满足的支持承诺。预算不足时核对首个失败点、已计费用量、终止及无部分提交。不得从运行成功倒推充足，也不得用资源上限删除 IΓ 中的输入。

**可接受域推论。** 固定方向，只看交由源模型的输入。令 MustOKΓ 为只允许成功的输入集，MayOKΓ 为允许至少一种成功的输入集。令 SomeOKₛ 为至少一种对应表示有成功结果的协议输入集，AllOKₛ 为有对应表示且每种表示都至少有一个结果、所有结果均成功的协议输入集。将成功替换为指定类别的拒绝，可得同样的结论。

```text
MustOKΓ ⊆ AllOKₛ ⊆ SomeOKₛ ⊆ MayOKΓ
```

左端包含来自必需输入有表示、有结果且不允许失败。右端包含来自每个成功结果都获准。中间包含依赖非空。仅在协议对每个输入都规定成败时，两端才相等。即使集合相等，解错值或吞掉后继字段仍会违反 §5.5。

#### A4 的各个条件要检查哪些对象

先固定 Γ、接口和表示约定，再选 S。每个方向把 IΓ 按责任划分为 JΓ 和其余具名入口的 Bᵣ。对 Xₛ 中的每个排除项和 Bᵣ 中的每个请求登记处置及证据义务。接口清单独立列出完整别名关系 Alias（含调用者的选择）和必需观察坐标 F。in 和 out 分别从两侧独立读取相应坐标，只按上文准许的等价比较。覆盖 §6 全部出口，带预算时还要包括 §7 用量。

```text
MapOK(S,Γ,M,π) ≡ ∀ d.
    IΓ(d) = JΓ(d) ⊎ ⨆ᵣ Bᵣ(d)
  ∧ Xₛ(d) ⊆ Vₛ(d) ⊆ Uₛ(d)
  ∧ (∀ z ∈ Xₛ(d) ∪ ⋃ᵣ Bᵣ(d). z ∈ dom(disposition_d))
  ∧ AliasOK(d) ∧ M_d = Alias_d ⊆ JΓ(d) × (Vₛ(d) ∖ Xₛ(d))
  ∧ (∀ (u,v) ∈ M_d. inΓ(d,u) = inₛ(d,v))
  ∧ (∀ o ∈ Exitsₛ(d). ∃! y. π_d(o) = y
       ∧ ∀ f ∈ F(d). outΓ(f,y) = outₛ(f,o))
Reverse(S,Γ,M) ≡ ∀ d. Vₛ(d) ∖ Xₛ(d) ⊆ range(M_d)
Conforms(S,Γ,M,π,d,u) ≡ M(d,u) ≠ ∅ ∧
  ∀ v ∈ M(d,u). Outₛ(d,v) ≠ ∅ ∧ π_d[Outₛ(d,v)] ⊆ AllowΓ(d,u)
```

**别名和出口范围 · A4-COMMON-001。** 比较 M 之前，先根据独立复核的接口条款，由字段身份、单位、存在性、公开选择和全部允许写法确定 RepΓ(d,u,v)。Decode 要求字节、起点和上界相同。Encode 要求在线上编码前表示同一类型化请求。保留清单和排除项的依据。

```text
AliasOK(d) ≡ ∀ u ∈ JΓ(d), v ∈ Vₛ(d).
  ((u,v) ∈ Alias_d ⇔ RepΓ(d,u,v))
Exitsₛ(d) = ⋃ { Outₛ(d,v) | (u,v) ∈ M_d }
```

AliasOK 两个方向都要证明。M 等于一张清单不能证明清单完整。Exitsₛ 包括每种映射表示的所有逻辑出口，含错误。核对服务时，投影还须覆盖这些调用的 Obsₛ 中全部带预算观察，保留用量、拒付及回退。仅从 Xₛ 或 Bᵣ 的入口预拒绝产生的出口归相应入口核对。只要 M 可达，共用出口仍在范围内。用标签区分入口类型，不适用的坐标显式标为缺席。A8 核对实际接口。

<a id="budget-traces"></a>
#### 一次调用要多少预算？

假设两次读取分别要扣 2 和 3 个单位，手里只有 4 个。第一次读完，第二次在读之前就停了。调用方看到第二处预算不足，已用 2 个单位，没有收到半份结果。如果第一次读取已经判定必须终止，第二次扣费就不会发生。

**同一次调用，分别推导两遍。** 固定 S、Γ、M、π、成本版本 κ、只依赖已知信息的策略 σ 和给出固定响应的委托环境 e。对必需调用 c = (d,u,v)，从 §8.4 的 (d,v) 根入口开始。Runsₛ(q,c) 取这些绑定下按 §4 得到的全部最大源推导。q = ∞ 时只记录预扣，不按额度截断。q = Q 时按 §§6–7 在动作前实际检查额度。两遍的输入边界相同。轨迹依次记录事件、位置、前后状态和效果，直到首次终止出口。

```text
Rₛ = { (d,u,v) | u ∈ JΓ(d), (u,v) ∈ M_d }
Total(q,c) ≡ Runsₛ(q,c) ≠ ∅ ∧
  (∀ ρ ∈ Runsₛ(q,c). Finite(ρ) ∧ Terminal(ρ))
Tr(c) = { trace(ρ) | ρ ∈ Runsₛ(∞,c), Finite(ρ), Terminal(ρ) }
Obsₛ(σ,e,c,Q) = { obs(ρ) | ρ ∈ Runsₛ(Q,c), Finite(ρ), Terminal(ρ) }
```

Terminal 指规定的成功或终止失败，带预算时包括拒付。恢复后继续执行，停滞不算终止。Total 还检查没有进入这两个集合的路径。obs 取投影 π 之前的 §4.1 出口，包含 §6 诊断、§7 用量和发布效果。计算 Obsₛ 时不调用 Cut。

**逐步算需要多少。** t 的事件从 1 编到 f。即使入口立即拒绝也有终止标记。0 表示尚未发生用量的入口，初始分配也列成事件。事件 i 之前，U 是累计支出，L 是当前占用（含深度），H 是历史峰值。§7 的计费表 κ 给出本次累计预扣增量 a 和新增并发峰值 p。未释放的预留只计一次。无费用的标记增量为零。按顺序用实际扣费及释放更新状态。释放不能冲减已付工作量和历史峰值。

```text
final(t) = f = length(t)
Need(t,0) = 0
req(t,i) = (Uᵢ₋₁ + aᵢ, max(Hᵢ₋₁, Lᵢ₋₁ + pᵢ))
Need(t,i) = max(Need(t,i−1), req(t,i))             (1 ≤ i ≤ f)
J(t,Q) = { i ∈ 1..f | Need(t,i) ≰ Q }
full(t) = (exit(t,f), usage(t,f), publication(t,f))
denied(t,j,Q) = (ResourceExhausted(site(t,j),dim(t,j,Q)), usage(t,j−1), ∅)
Cut(t,Q) = full(t)                 if J(t,Q) = ∅
         = denied(t,min J(t,Q),Q)    otherwise
```

逐维按 §7 的单位比较并取最大值。denied 使用当前 Q。site 取 j 执行前的阶段、路径和偏移。dim 按固定诊断顺序取 req(t,j) 超过 Q 的首个维度。usage(t,i) 为 (Uᵢ,Hᵢ)。exit 包含 §5.5 所需观察和诊断。publication 是已发布结果，失败时为空。拒付不执行 j，按 §6.3 回退到调用入口帧。提前计入撤销工作，或证明它无须追加扣费。若成本、优先级或撤销规则尚未确定，对应义务保持开放。

```text
Enoughσ,e(c,Q) ≡ Total(∞,c) ∧ Tr(c) ≠ ∅
  ∧ (∀ t ∈ Tr(c). Need(t,final(t)) ≤ Q)
Budget(S,Γ,σ,e,c,Q) ≡ Total(∞,c) ∧ Total(Q,c) ∧ Tr(c) ≠ ∅
  ∧ Obsₛ(σ,e,c,Q) = { Cut(t,Q) | t ∈ Tr(c) }
  ∧ (∀ o ∈ Obsₛ(σ,e,c,Q). UsageOK(usage(o),Q) ∧ FrameOK(o)
       ∧ (∃! y. π_d(o) = y ∧ ∀ f ∈ F(d). outΓ(f,y) = outₛ(f,o)))
```

**要补的证明。** 先对齐初态，再对两遍都已付费的前缀归纳。同一历史在 σ、e 和 κ 下必须给出相同选择和预扣。付得起时按 §7.2 更新用量并维持对应，付不起时两边都必须停在同一首个拒付点。反向还要证明每条已付前缀都能按逻辑规则延伸到终止轨迹，包括恢复路径。前缀可延伸性和终止性要独立证明。若策略预知未来响应或看余额换分支，这个推导前提就不成立。与计划层的对应另见 [§16.3](#execution-adequacy)。

#### 哪些调用必须共用一套配置？

先登记服务承诺 T，再检查执行结果。Σ 列出可实现策略，E 列出允许的响应环境，B 列出支持的配置。Q 按调用种类提供对应预算向量。A 根据对外承诺独立列出保证足够的调用与配置对，覆盖所有相关别名。若承诺用阈值表示，列入达到阈值的所有支持项。只有未作此类保证时 A 才能为空。明示承诺的配置若缺失，下面的范围检查就会失败。

```text
T = (Σ, E, B, κ, mode, A)
Policies(T) = Σ       Envs(T) = E
mode ∈ { call, pair, policy, global }
single(T) ≡ mode ≠ call
promised(T,c,Q) ≡ (c,Q) ∈ A
Reach(σ,e,R,B) ≡ R ≠ ∅ ∧ B ≠ ∅ ∧ (∀ c ∈ R. ∃ Q ∈ B. Enoughσ,e(c,Q))
Uniform(σ,e,R,B) ≡ Reach(σ,e,R,B) ∧ (∃ Q ∈ B. ∀ c ∈ R. Enoughσ,e(c,Q))
Service(S,Γ,T) ≡ Σ ≠ ∅ ∧ E ≠ ∅ ∧ Rₛ ≠ ∅ ∧ B ≠ ∅ ∧ A ⊆ Rₛ × B
  ∧ (∀ σ ∈ Σ, e ∈ E.
       Reach(σ,e,Rₛ,B) ∧ (single(T) ⇒ Uniform(σ,e,Rₛ,B))
       ∧ (∀ c ∈ Rₛ, Q ∈ B. Budget(S,Γ,σ,e,c,Q)
           ∧ (promised(T,c,Q) ⇒ Enoughσ,e(c,Q))))
  ∧ (mode = policy ⇒ (∀ σ ∈ Σ. ∃ Q ∈ B. ∀ e ∈ E, c ∈ Rₛ. Enoughσ,e(c,Q)))
  ∧ (mode = global ⇒ (∃ Q ∈ B. ∀ σ ∈ Σ, e ∈ E, c ∈ Rₛ. Enoughσ,e(c,Q)))
```

call 允许按调用选预算。pair 要求每个固定的 (σ,e) 下所有调用共用配置。policy 要求同一策略在所有环境中共用配置。global 还要求不同策略共用配置。由对外合同选择承诺范围，尚未选择时不作相应保证。

A4-COMMON-010 查声明的源预算范围。A7-COMMON-011 在每个实际平台上改用 RequiredCalls（含 Load 和规定拒绝）和 PlatformBudgets，按相同的模式、成本版本及保证核对预算与配置共享范围。不同平台不能拼成一个。

## 6. 拒绝与错误语义

### 6.1 错误代数

至少包含以下类型错误：
- InvalidSource / ContradictoryOption；
- UnsupportedRequiredConstruct；
- UnresolvedReference / AmbiguousReference；
- UnresolvableDeclaredDependency；
- InvalidStructuredValue / MissingRequiredField；
- UnknownWireDiscriminator / AmbiguousWireDispatch；
- TruncatedInput / OutOfRegion / TrailingInput；
- InvalidLength / InvalidCount / ArithmeticOverflow；
- InvalidConditionState；
- ResourceExhausted(resourceKind)；
- InternalInvariantViolation。

每个错误记录阶段（Load、Encode、Decode、Delegate）、可用时的稳定源/节点身份，以及可选绝对 Bit offset。InternalInvariantViolation 在定理前置条件成立时不可达，不能作为错误输入的兜底类别。

### 6.2 必须接受域与必须拒绝域

以下 A、R、U 描述源和引擎合同。它们不能定义 §5.4 的协议输入域。对每个方向分别定义。
- A(d,u)：必须成功的输入；
- R(d,u)：必须拒绝的输入；
- U(d,u)：超出 Runtime 支持范围，或无法从 Schema/当前输入推导线上执行所需事实的输入。此类线上解释由 Load/Decode/Encode 明确拒绝，不通过调用方 Context 补齐。SEMANTIC_ONLY 适用性元数据不是缺失的线上事实，本身不会使输入变成 unsupported。

A 与 R 不相交。U 不得静默接受。合同必须声明 U 属于强制拒绝还是定理范围之外；公共 API 通常应拒绝不支持的必需语义。

对 §16.5 已分类的源端输入，A 由对应成功域给出，R 由必须拒绝关系给出。d 表示方向，u 表示该方向上的完整输入。这里 R 表示逻辑拒绝，与 Decode 结果中的保留信息按位置区分。按 [§16.3](#execution-adequacy) 核对充足预算。若到达首错前预扣失败，按 §6.3 报告耗尽。

```text
∀ d,u,Q. A(d,u) ∧ Enoughσ(d,u,Q) ⇒ Success
∀ d,u,Q. R(d,u) ⇒ ¬Success
∀ d,u,Q. R(d,u) ∧ Enoughσ(d,u,Q) ⇒ Failure(requiredClass,requiredStage)
```

永远拒绝的实现不满足完备性；接受所有输入的实现不满足健全性。

### 6.3 错误优先级与原子性

多个错误同时存在时，必须定义确定的优先级。候选阶段顺序：
1. Load 静态矛盾/不支持的必需元数据；
2. 静态不可解析依赖必须在 Load 阶段拒绝；执行时意外不可用的依赖属于 InvalidConditionState；
3. 子节点执行前的边界/长度算术错误；
4. 子数据格式错误/截断；
5. 语义值/条件不匹配；
6. 首个操作无法满足预扣预算时的资源耗尽；
7. 只有已证明不变量被破坏时才可能出现内部不变量错误。

最终优先级必须对照协议/API 要求确认，不能依赖偶然的分支顺序。资源检查是操作前置条件：读取、写入、分配或迭代前先检查并扣减预算。预扣失败时，在该操作暴露后续格式/值错误之前返回 ResourceExhausted。若错误可在进入该操作前静态确定（例如长度算术溢出），则在扣减子节点预算前报告。因此优先级应按判断规则和求值阶段定义，而不是给所有错误简单排一个全局顺序。

默认原子性：
- Encode 失败不暴露成功的部分 Wire；
- Decode 失败不暴露成功的部分结构化值；
- 子节点失败不提交父 ValueEnv 或 Cursor；
- 可以报告已消耗的诊断预算，但不能把失败变成成功。

## 7. 资源与终止语义

### 7.1 预算向量

必须区分配置 Limits、实际累计 Usage、峰值 HighWater，以及调用方提供的输入/输出范围。不能把输入长度（范围）与已读取 Octet 数（消耗）混为一谈，也不能把配置最大值与实际用量混淆。

最少包含：
- descriptor_bytes_scanned：Load 累计用量/限制；
- input_octets_consumed：Decode 累计用量，受输入范围约束；
- output_octets_written：Encode 累计用量，受输出限制约束；
- max_nesting_depth：峰值深度；
- repeat_instances：累计实例数；
- evaluation_steps：累计求值步数；
- cumulative_allocated_bytes：累计分配字节；
- peak_live_bytes：峰值存活字节。

LoadLimits、DecodeLimits、EncodeLimits 可以只暴露相关维度，但底层单位和聚合规则必须一致。实际 Usage/HighWater 与 Limits 比较；输入/输出范围是独立的调用方事实。

### 7.2 组合

对累计维度（扫描 Descriptor 字节、读取输入 Octet、写出输出 Octet、总步数、重复项、累计分配），顺序组合采用带溢出检查的加法。

对峰值维度（最大嵌套深度、峰值存活字节），组合使用并发存活需求的最大值；顺序兄弟节点的峰值不能相加，但父状态与活动子节点状态必须同时计入。

输入/输出范围是调用方提供的边界，不是用量计数器。被委托子节点获得显式子预算；父子记账必须精确对账，不能重复计算或漏算。

### 7.3 构造器成本

每个构造器都必须定义固定进入/分派成本、适用时的逐字段/Bit/Byte 成本、Repeat 每轮成本、子节点组合规则、超限前的前置检查，以及明确的 ResourceExhausted 结果。

数值系数是 Profile/Runtime 成本模型参数。单位和单调性由合同固定；具体值必须校准并版本化。形式化正确性只能证明实际用量符合声明的记账模型，不能证明墙钟时间估算精确。

### 7.4 进展与终止

定义执行配置上的良基度量，例如：

`μ(config) = (remainingPlanDepth, remainingFiniteCount, remainingRegionBits, remainingWorkFuel)`

每次递归转换都必须按相关字典序严格减少 μ，或消耗有限显式计数。Marker 驱动的重复必须每次成功消耗正数 Bit，或减少其他有限度量。禁止成功但零消耗的循环。

必须证明：递归调用使用结构更小的子节点或有界子 Region；每种重复都有有限上界和严格进展；条件/长度求值器结构递归或受 fuel 限制；资源超限发生在超过限制之前。终止性与资源有界性是两个不同性质。

## 8. 组合不变量与通用定理

### 8.1 执行不变量

Plan 节点在父 Region R 中执行时，维护：

```
Inv(D,C,R,state) :=
  RegionWF(R)
  ∧ active reads ⊆ R
  ∧ active writes ⊆ R
  ∧ all value references typed and in scope
  ∧ all fact lookups unique and namespace-correct
  ∧ all written bits have valid ownership
  ∧ all child regions ⊆ R
  ∧ usage ≤ supplied budget
  ∧ execution measure is well-founded
```

这不是一个不透明的全局谓词。每个合取项都必须有各构造器对应的保持引理。

### 8.2 Frame 性质

对子 Region Rchild（位于 Rparent 内）的操作：
- 只读取 Rchild；
- 只写入归属于 Rchild 的 Bit；
- 保持 Rparent 中所有未归属 Bit；
- 不修改声明词法 Scope 之外的值/事实；
- 按声明 Cursor 和 Scope 返回父节点。

这是 Sequence、BoundedRegion、Nested、Placement 和 Delegate 可复用的核心组合引理。

### 8.3 通用 Plan 正确性定理

固定 Profile P、任意有限良构计划 D、合法派生的 C 和可实现的获准策略。对每个已分类输入和每个受支持预算，证明 [§16.3](#execution-adequacy) 的执行义务。健全性、安全、终止、资源界和 Frame 不变量始终成立。仅对到达成功或规定拒绝的义务附加相应的预算充足前提。

通过对 D 做结构归纳证明，使用局部构造器定理和组合引理。Repeat 和 Delegate 需要额外的良基/接口前提。

这就是“不需要逐消息证明”的定理。它针对支持语言中的任意有限 Plan，而不是已知消息名称列表。

<a id="constructor-lift"></a>
### 8.4 源结构组合与参数化合同

**提案。** 分方向固定已解释的出现位置 n、词法环境及父后继 k。状态 a 取 §4.1 对应方向的分量，降级前使用源绑定替代 D。包括实例路径、物理位置、待提交效果、诊断和 §7 记账。轨迹按序记录决定、效果及预扣尝试，含拒付。逻辑关系不作预算截断。对每个 Q 按同一计费规则推到首次拒付。

Pre 表示声明的入口不变量。Runs 含声明环境下 §4 的全部最大推导，包括各委托响应。Post 检查对应出口条款、§8.2 帧、资源前缀，以及满足后继入口的状态或 §6 终止失败。停滞推导没有合法出口。合同是待证性质，不向 §5 添加结果。

```text
C(n,k) ≡ ∀ a. Pre(n,k,a) ⇒
  Runs(n,a) ≠ ∅ ∧ ∀ ρ ∈ Runs(n,a). Finite(ρ) ∧ Post(n,k,a,ρ)
```

每条父规则须守卫穷尽、每次调用满足子入口及帧条件、**每个**子出口都能转入相应后继或终止条款、内部步骤良基。每个声明允许的替代项在其守卫下须能构造推导，并能反查到同一规则。未激活路径无子效果。失败子项不提交。只有独立获准的外层动作可以恢复。调度步骤不得查询未来值选择结果。

#### 归纳一步要证明什么 · A3-COMMON-001

假设第一个字段读到了第 11 位，父结构却从第 8 位启动第二个字段。两个字段单独测试都可能通过。父结构要交给下一步的是**刚才的出口状态**，包括实际位置和已经扣掉的费用。

固定方向、绑定、委托假设及模式（逻辑执行或给定预算）。配置 c = (n,k,a) 带当前规则阶段、后续处理栈和状态。Entry(c) 是 Pre(n,k,a)，Runs(c) 显式带上 k，Post(c,ρ) 检查对应出口，C₀(c) 表示 C 在该状态下蕴含号右侧的结论。把 §4 的推导按一次控制转移展开。动作或以有限轨迹 t 结束，或留下有限前缀 p 转入 b。调用时压入返回点，返回、下一轮、内部步骤、失败上抛及恢复也各算一次转移。尚待核对的条件随 k 传递。

Act(c) 枚举守卫生效的规则实例，含各个响应与选择。First(c) 直接从操作语义展开第一步，保留动作标签。停滞时没有首步。Link(c,p,b) 逐项检查状态更新、§8.2 帧及 §7 计费前缀。失败时先核对撤销，再允许获准的恢复。· 拼接轨迹并换算偏移和峰值基线。

```text
Calls(c) = { (p,b) | next(p,b) ∈ Act(c) }
Local(c) ≡ Act(c) = First(c) ≠ ∅
  ∧ (∀ end(t) ∈ Act(c). Post(c,t))
  ∧ (∀ (p,b) ∈ Calls(c). Entry(b) ∧ Link(c,p,b)
       ∧ ∀ ρ. Post(b,ρ) ⇒ Post(c,p·ρ))
Rank(c) ≡ ∀ (p,b) ∈ Calls(c). μ(b) ≺ μ(c)
C₀(c) ≡ Runs(c) ≠ ∅ ∧ ∀ ρ ∈ Runs(c). Finite(ρ) ∧ Post(c,ρ)
```

首步相等也要求两向拼接。终止动作，或转移动作接上任意最大后缀，都得到一条推导。反过来，每条最大推导必须能这样拆开。逐条展开 §4 规则验证这两向，包含失败出口。漏掉一个分支、预读未来值或无规则跳转都会使 Local 不成立。

为整台机器选**同一个**良基序和度量 μ。例如给待做任务分配良基的等级，每步把一个等级换成有限个严格更小的等级，比较所得的有限多重集。顺序结构在调用首项前就要把后缀算进去。循环可按（静态嵌套层级，剩余次数或有界余量，阶段）作字典序比较。循环体和下一轮都必须小于被替换的任务。返回工作也要预列为待做任务。逐条核对转移，包含零宽步骤和恢复失败。若阶段回升，前面的分量必须下降。这个度量不适用时，另给良基序或保留 Rank 为待证项。

**有条件的组合引理。** 若每个满足入口条件的配置都满足 Local 和 Rank，则它们都满足 C₀。对 μ 作良基归纳。首步存在。直接结束时出口已合规。若发生转移，由下一步的入口条件和严格下降，归纳给出非空的后缀集合，且每条都有限、出口合规。接上前缀就为每个生效选择构造了推导。反过来，把任意最大推导按首步拆开。由同一归纳知后缀有限，借助 Link 和出口蕴含式得到父出口。再对 a 全称量化就得到 C(n,k)。每个构造器仍须各自证明 Local 和 Rank。

#### 怎样从根推导得到结果集 · A4-COMMON-011

对每个映射到的 (d,v)，包括畸形请求，构造初态 c₀ 并证明 Entry(c₀)。obs 提取协议投影前的完整出口。先取逻辑模式。

```text
{ obs(ρ) | ρ ∈ Runs(c₀) } = Outₛ(d,v)
```

正向逐步反演有限推导，按子推导应用 §5 或 §6 的对应条款。反向对独立的源语义推导归纳，找出生效动作，按顺序拼起各前提，覆盖恢复和拒绝。再对每个 Q 加入预扣事件，与 §5.5 的截断关系逐项比较。需要策略时两边固定同一策略。单靠 C 得不到反向包含。缺少任何一类推导，这项对应就仍待证明。

<a id="effective-occurrence"></a>
#### 出现与恢复

每个重复位置分别记录有序线上证据 W、完整结构解析与有效值 X。按声明的身份、作用域和计数口径归并别名并确定序位。有界忽略项可以推进物理位置而不产生值。规定的观察留在 R，只发布处置授权的事实。重复项不得静默替换先前值。未知、不支持、畸形和缺席分别适用各自规则。K 只记录声明单位下的精确终点。R 不补足缺失的业务输入。

外层恢复要求在实际可用的父区内独立确定边界，使用点、错误及优先级匹配，并获准继续。撤销暂存写入、事实和值。保留先前兄弟、规定证据、已付工作量和峰值。在原输入的已证终点以剩余预算继续。完整区域内子项过短与父区截断分开。禁止借用后继、把资源耗尽当作忽略项或从重解析成功推测边界。缺少前提时将失败传到下一获准处理层或根。恢复本身也可失败。

Human Readable 展示可分别标注有效值与保留观察，不能创造事实或据此声称可逐字节回放。重编码使用获准发送值和请求选择。字节恒等另需无损或规范域定理。此处不选定具体恢复策略、展示接口或新输入模式。

## 9. T0–T8 定理陈述与依赖顺序

### T0 — Source 到 Plan 的保持性

T0-Sound 和 T0-Complete 使用 §2.5 的加载结果及 §16.4 的逐步等价。旧称 T0-Reject 的拒绝命题归 T1，保留原名用于追溯。

依赖：源模型、类型化自定义选项、Descriptor 提取桥接、PlanWF、MeaningSource、MeaningPlan。

### T1 — 良构性与支持范围

证明输入分类互斥且穷尽，核对必需选项和支持范围。按 §§2.5–2.6 拒绝可检测的非法输入，禁止发布部分计划。成功计划良构和元数据保持由 T0 核验。

依赖：独立的语言准入规则、工件解释、作用域、引用和条件的良构判据。

### T2 — Primitive 操作

证明有界 Octet 操作、坐标转换、Bit/Byte 顺序、带检查的读写、精确 Cursor 移动、溢出安全和相邻位保持。

依赖：§1 定义域和 Primitive。

### T3 — 布局组合

证明 Sequence、Choice、BoundedRegion、Placement、Nested、Repeat 和委托边界保持局部语义、Frame、所有权和进展。

依赖：T2、T4、构造器局部定理、Region 代数、进展度量。

### T4 — 规则语义

证明类型化条件求值的确定性、可用性和 Scope、方向相关 Presence、长度/计数派生、引用解析，以及未知输入的 fail-closed 处理。

依赖：类型化值、抽象事实可用性和表达式语义。实例化时由 T1 核实静态前提，运行时可用性另证。

### T5 — Decode

证明 Decode 健全性、在 WireAdmissible 上的完备性、精确消耗、保留行为和必须拒绝行为。

依赖：T0–T4、独立 DecSpec 和 RejectSpec。

### T6 — Encode

证明 Encode 健全性、在 WireValueAdmissible 上的完备性、字段/Bit 所有权、派生长度/计数一致性和线缆级必须拒绝行为。

依赖：T0–T4、独立 EncSpec 和 RejectSpec。

### T7 — 条件往返/规范化

在兼容的规范化值域上推导值往返；只在规范线上表示域上推导线上往返。若协议允许多种线上编码，则证明语义等价。

依赖：T5、T6、显式规范化和 Canonicalization 关系。

### T8 — Rust 精化

固定 Rust 版本、配置和策略。对 Load 证明准入、拒绝和发布符合约定。对 Encode/Decode 证明每条具体路径精化 §16.3 的同策略执行，含错误、预算、安全和终止。

依赖按命题确定。加载路径用 T0、T1，接收路径增加 T5，发送路径增加 T6，均须绑定表示关系、验证方法与可信计算基。只对声称往返的路径增加 T7。

### 依赖关系

| 使用处 | 先证什么 |
|---|---|
| A3 · 抽象组合 | T2 和 T4 的抽象规则可并行。T3 使用两者。归纳对象是 A2 解释出的源结构，前提逐条列出 |
| A4 · 实例核对 | 对同一份源声明核验组合前提及独立协议要求。此处不以实际 Load、Plan 或 Rust 成功为前提 |
| A5–A6 · 加载和保持 | T1 用独立的静态规则判定准入。T0 在这些前提下保持 A3 的含义。检查器本身的实现另行精化 |
| A7 · 执行 | T5、T6 在对应方向连接源、计划与执行。T8 分路径核对实现。T7 仅由相容的双向结论推导 |

A3 的抽象定理只使用声明的前提。T1 证明某次实际读取满足前提，不能倒过来定义前提。仅证明抽象模型不授予 Rust 证明状态。

## 10. 无需逐消息证明的规则与一致性流程

对于只使用已证明构造器的新消息 M：
1. 固定规范条款、版本及 §5.4 的独立输入与处置要求。
2. 加入该消息的 DescriptorSet/自定义选项实例及来源；
3. 执行 SourceWF/ProfileOK 检查，另按 §5.5 双向核对输入表示和全部结果。
4. 运行 Load，并验证实际规范 Plan 与形式化 Plan 关系一致；
5. 运行独立的正向、负向、畸形和边界一致性向量；
6. 在唯一追踪台账中记录 Descriptor 实例和证据。

不需要为 M 手工新增 Lean 定理。通用定理已经量化所有良构且受支持的源/Plan。只有 M 暴露了真正的新语义构造器、改变了构造器含义，或提出了当前通用合同未覆盖的协议主张，才需要新定理。

这不意味着可以跳过协议解释。仍须评审规范条款到选项的映射。区别在于：评审新协议实例，不等于重新证明通用引擎。

## 11. Rust 精化设计边界

T8 不只是类型表示映射。实现前必须选择并固定：
- Rust edition 和编译器/工具链；
- 允许的语言子集和 Feature flags；
- unsafe 代码策略（验证核心优先禁止 unsafe）；
- 整数溢出行为和 checked arithmetic 策略；
- 索引/切片和 panic 策略；
- 分配和所有权模型；
- 若引入共享可变状态时的并发模型；
- 源码级验证器或转换方法；
- 证明工件与精确源码提交的绑定；
- 验证器/编译器/工具链的可信计算基。

表示关系必须覆盖：Octet↔u8、Wire↔slice/buffer、Region/Cursor↔checked cursor、类型化值↔Protobuf/dynamic values、预算↔计数器、形式化结果↔Rust Result/错误枚举。

Kani、属性测试或模糊测试可以提供有界或经验性证据，但不能自动视为通用源码精化证明。选定方法必须明确说明证明、假设和信任的内容。选定之前，T8 只是数学义务，不是可直接实施的证明方案。

## 12. 可信计算基与公理策略

证明报告必须枚举：
- Lean Kernel 和编译器版本；
- 每个定理使用的导入公理和经典逻辑原则；
- DescriptorSet 解析器和自定义选项提取代码；
- 生成的 Protobuf 代码和 Schema 编译器；
- Lean/Rust 序列化或证明证书桥接；
- Rust 编译器、验证器、链接器和目标平台假设；
- 外部 Delegate Codec 实现；
- 协议解释假设。

每项都要说明：属于形式化证明内部、由其他工件验证、作为显式假设信任、仅测试/评审，还是排除在主张范围外。TCB 不能被静默视为空。

公理审计必须针对精确源码提交枚举每一个定理声明。遗漏声明的人工 allowlist 不能构成完整证据。

## 13. 必需见证与反例

每个构造器和定理族都必须具备：
- 一个非空 Encode 成功见证；
- 一个非空 Decode 成功见证；
- 一个必须拒绝见证；
- 下界和上界见证；
- 一次越过父边界的尝试；
- 条件适用时的一次无法解析依赖见证；
- 一次预算充足和一次预算耗尽见证；
- 一个包含兄弟/邻接保持断言的组合见证；
- 每个被定理排除的前提都要有反例。

见证用于检查非空性和暴露错误，不能替代全称证明。

## 14. 不得隐藏的开放决策

设计门禁前必须有证据地决定：
1. 支持的 Protobuf 标量/消息/枚举/oneof 子集及 map 语义；
2. SourceContract 序列化和类型化自定义选项版本策略；
3. Dispatch 保留为原语还是规范化为 Choice；
4. Placement Segment 覆盖/空洞以及同时活动分支的所有权规则；
5. 若支持 Text，文本/UTF-8 规范化和畸形文本处理；
6. 规范/API 未决定时的精确错误优先级；
7. 数值成本系数和稳定资源记账版本；
8. Delegate 的信任与证明接口；
9. Rust 验证器/工具链和 TCB（未来保证性决策；不是当前工程设计接受的前置门禁）；
10. 每个协议 Profile 的精确规范化关系。

这些是设计决策，不能在 Lean 中猜测。若标准或已接受 Schema 已决定答案，必须引用权威并关闭决策；否则定义 Profile 策略及兼容性影响。

## 15. 独立评审验收清单

设计冻结前，评审者必须能对以下各项回答“是”：
- [ ] 每个定义域都有精确类型、单位、身份和良构条件。
- [ ] 每个坐标转换都有定义域/值域、逆/边界规律，且没有隐式 frame 混用。
- [ ] 源语义独立于 Load 和 Runtime 行为。
- [ ] 修改 S 时协议输入、触发条件和预期观察不变。§5.5 的正反向检查、拒绝及恢复均有证据。
- [ ] Load 健全性、完备性和拒绝是分离且非空泛的。
- [ ] 真实 DescriptorSet 提取和自定义选项保持性位于证明链中。
- [ ] CoreSyntax 最小、有限、类型化，且构造器语义完整。
- [ ] 每个构造器都有 Encode、Decode、Cursor/Region、失败、资源、进展和组合规则。
- [ ] Encode/Decode 规格在显式可接受域上独立定义。
- [ ] 必成与必拒域互斥。对各适用分类有见证，空类有独立不可达证明。
- [ ] 错误优先级和原子性明确。
- [ ] 资源用量区分累计、峰值和输入/输出维度。
- [ ] 每条递归/重复路径都有良基进展度量。
- [ ] 通用定理量化新消息，不需要逐消息 Lean 证明。
- [ ] 每个构造都有足以指导 Rust 实现的成功、失败、边界和组合示例。
- [ ] 当前实现切片的 Rust 类型、API、模块职责和可执行验收测试已明确。
- [ ] T0–T8 依赖及旧 F01–F08 复用边界已记录为可选的未来形式化工作，不作为工程前置条件。
- [ ] Rust 精化方法、源码绑定和 TCB 已明确。
- [ ] 精确 HEAD 的公理审计包含每一个定理声明。
- [ ] 在把受支持 Rust 切片视为就绪前，非作者评审者接受逻辑一致性和实现细节。

**裁决：** 供评审的详细数学提案。CoreSyntax 尚未冻结；没有生产 Rust 实现，也没有证明完成声明。

## 16. 关系闭合：源语义、Plan 语义与执行

区分 §5.4 的协议要求、源语义、Plan 语义和执行。协议符合性与编译保持性分别核验。

### 16.1 源指称语义

定义 `MeaningSource(P,S)` 为语义记录：

```
MeaningSource(P,S) = {
  sendWire : C × X × B → Prop,
  receiveWire : C × B × X × K × R → Prop,
  semanticMetadata : TypedSemanticOnlyMetadata(S),
  rejectLoad : S × LoadErrorClass → Prop,
  rejectWireSend : C × X × EncodeErrorClass → Prop,
  rejectWireReceive : C × B × DecodeErrorClass → Prop,
  resourceBound : C × InputShape × ResourceBound → Prop
}
```

ResourceBound 是 §7.1 各计费维度的上限元组。它必须记录单位，以及每个分量属于累计、峰值还是输入/输出范围。只有单位和记账模式明确时，边界才有意义。

这些字段是关系，不是可执行回调。它们由 P 下的 S 及其类型化选项推导。记号 C × X × B → Prop 表示关系签名，不表示由实现计算 Boolean 的全函数。

### 16.2 Plan 指称语义

通过 §3–§4 规范化构造器的结构指称，定义：
- PlanEnc(P,D,C,X,B)
- PlanDec(P,D,C,B,X,K,R)
- PlanReject(P,D,C,input,error)
- PlanResource(P,D,C,input,usage)

MeaningPlan(P,D) 包含 Wire Send/Receive、Load/Send/Receive Reject 和 Resource 关系，以及保真保留的类型化 semantic-only 元数据。执行关系递归定义于有限 Wire Plan 语法和 wire-executable 条件语义。Semantic-only 元数据通过独立的无损映射保留，不会转换为可执行 Plan 节点。MeaningPlan 不能通过调用 Rust Interpreter、Go 实现或操作性 Exec 关系来定义。

必须区分：
- AllowΓ：协议及接口允许什么。
- MeaningSource：源声明允许什么。
- MeaningPlan：规范化通用语言意味着什么；
- ExecEnc/ExecDec：抽象解释器如何执行 Plan；
- RustRun：具体 Rust 程序实际做什么。

<a id="execution-adequacy"></a>
### 16.3 逐输入完备性与确定性执行

**提案 · 2026-12-30。** 采用 [#28 的逐输入原则](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/semantic-contracts.zh-CN.md#execution-adequacy)，按 [#35](../../verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md) 区分 A6 与 A7。旧公式对每个 PlanEnc 或 PlanDec 结果要求存在执行。若同一输入允许 A 和 B，而执行器固定产生 A，旧式在预算充足时对 B 为假。V1 采用按调用检查的合同。

**固定什么。** 固定 P、良构计划 D、绑定及成本版本。方向 d 为 Encode 或 Decode。输入 u 包含约定入口、值或有界线缆、调用方有权指定的选择及相应存在性。只使用合法派生的 C。对每个合规委托环境分别证明，比较时保持相同的交互前提和响应。若外部响应可变，唯一性只对固定响应成立。不能预知未来响应或要求调用方提供 Context。

**谁有权选择。** 令 Perm(d,u) 为 PlanEnc 允许的 B 或 PlanDec 允许的 (X,K,R) 集合。恢复成功须满足规定的后继、终点和报告。逐层保留下表中的区别。

| 情形 | 约束 |
|---|---|
| 调用方能指定分支或编码 | 将选择纳入 u。分别覆盖缺席、显式值及非法组合。指定 B 时只允许满足该请求的结果 |
| 合同规定唯一规范形式 | §5.1 在源端即应用 CanonEnc。A6 原样保持其约束 |
| 合同授权实现任选 | 事先固定一个合法策略 σ，适用于所有输入。可以只产生一种获准编码。A6 仍须保留全部允许结果 |
| Decode 有多个冲突解释 | 依 §16.5 由线缆及声明的判别规则消歧。仍有歧义则按规定拒绝。σ 不能猜分支 |

**执行关系。** σ 是版本化的确定性决策规则，只能读取决策点已获得的事实。必须在承诺的域上有定义且可实现。策略可以由实现选择，若合同已指定则受其约束。先确定策略再量化输入，禁止为每个测试输出倒选策略。选择的语义归属在 A7。可在编译时预计算策略，但须证明 §16.4 仍成立。

由 §4 的构造器转移和 §§6–7 的计费与失败规则推导 Runσ(d,u,Q,o)。o 是一次调用的终止观察，含结果、错误、消费、保留、用量及提交效果。ExecEnc 和 ExecDec 是 Runσ 的成功投影。禁止直接从 Perm 挑选答案来定义执行。记 Success(o,y) 为成功且结果为 y，FrameOK 为边界、所有权和失败原子性成立，RequiredFailure 为符合规定的首错、阶段、路径、偏移及回退。A、R 是 §6.2 的逻辑必成和必拒分类。Enoughσ 见下文。

```text
∀ d,u,Q. ∃! o. Runσ(d,u,Q,o)
∀ d,u,Q,o. Runσ(d,u,Q,o) ⇒ UsageOK(usage(o),Q) ∧ FrameOK(o)
∀ d,u,Q,o,y. Runσ(d,u,Q,o) ∧ Success(o,y) ⇒ y ∈ Perm(d,u)
∀ d,u,Q. A(d,u) ∧ Enoughσ(d,u,Q)
           ⇒ ∃ o,y. Runσ(d,u,Q,o) ∧ Success(o,y) ∧ y ∈ Perm(d,u)
∀ d,u,Q,o. R(d,u) ∧ Runσ(d,u,Q,o) ⇒ ¬∃ y. Success(o,y)
∀ d,u,Q,o. R(d,u) ∧ Enoughσ(d,u,Q) ∧ Runσ(d,u,Q,o)
             ⇒ RequiredFailure(d,u,o)
```

上述条件还须结合逐步策略符合性。令 h 为已到达的抽象历史，Enabled(h) 为此处允许的动作。对每个需要策略的决策点，须证明 σ(h) 属于 Enabled(h)，且每条执行都采取该动作。每次决策仍须保留合规的后续路径。只检查最终结果属于 Perm，不能排除执行偏离策略。

量词覆盖已分类调用及所有受支持预算。对声明为不支持的调用按 §6.2 处理。唯一终止观察仍可能与发散路径并存，须另以 §7.4 证明每条最大执行路径终止。若承诺同一输入的结果跨调用稳定，还须证明隔离和策略一致。若未来另设可枚举全部结果的解释器，须另证逐结果可达性及各自的预算条件。

**预算与首错。** 先按独立的逻辑计费规则推到成功提交或规定的首个终止错误 f。获准恢复继续计费。Needσ(d,u,i) 是到事件 i 为止覆盖所有前缀所需的逐维最大额度，含预留、峰值与检查本身。固定输入范围。费用按 §7 的单位计算。预算仅在预扣处截断该调度，不得用执行结果或另一个更便宜的候选定义充足性。

```text
Enoughσ(d,u,Q) ⇔ Needσ(d,u,f) ≤ Q
j = min { i ≤ f | Needσ(d,u,i) ≰ Q }
```

若集合非空，恰在 j 返回 ResourceExhausted。按预定次序报告首个不足维度与位置，保留此前已扣费用量，拒付动作不执行，不提交部分结果。若集合为空则到达 f。已经确定的拒绝优先于之后的任何操作。Load 用相同原则核对准入、拒绝和发布，使用单独的加载调度。

<a id="schedule-bridge"></a>
#### 从源轨迹到计划执行 · 待证对应

这里 Runσ 的请求参数是与源表示 v 绑定的计划输入 w。协议请求 u 则出现在 c = (d,u,v) 中。固定 D、σ、e 和 κ，对计划自身不截断的逻辑调度 τ 应用 [§5.5 的前缀算法](#budget-traces)。终点 f 就是 final(τ)。若发现终止错误的检查要付费，保留此次检查的预扣。该错误之后没有事件。

```text
Needσ(d,w,i) := Need(τ,i)
PlanObs(d,w,Q) := { project(o) | Runσ(d,w,Q,o) }
PlanObs(d,w,Q) = Obsₛ(σ,e,c,Q) = { Cut(t,Q) | t ∈ Tr(c) }
Enoughσ(d,w,Q) ⇔ Enoughσ,e(c,Q)
```

只有前两行是定义。project 按 §16.4 固定的表示对应保留错误、用量和提交效果。后两行要求 A5 绑定同一份 S，A4 根对应与预算义务成立，A6 双向模拟成立，且满足 §16.3 的执行要求。逐条配对计划调度与源轨迹，并做反查。调度不唯一时 Needσ 逐调度计算，充足性要求对全部调度成立。

入口需求相同。每对可观察的预扣点都要按 §16.4 保持前缀需求和已付用量，包括嵌套峰值的基线换算。归纳得到对应前缀及终止标记上的 Need 相等。内部步骤还须证明任何支持预算都区分不出来。因此两边要么到达相同出口，要么在同一位置首次拒付，且用量和回退相同。按检查点配对，不要求机器指令序号相同。不能另选便宜路径或更换策略。Load 按 §2.5 使用自己的调度。

**防止预算前提空泛。** RequiredCalls 包括承诺的加载、收发和规定拒绝。d(u) 包含调用种类，PlatformBudgets 是平台实际支持的预算配置集合。沿用 §5.5 非空要求。首式逐调用成立，第二式对应 pair。若承诺 policy 或 global，还须应用 §5.5 相应的更强量词。各式均按固定策略及委托假设核验，所有充足预算都须履约。

```text
∀ u ∈ RequiredCalls. ∃ Q ∈ PlatformBudgets. Enoughσ(d(u),u,Q)
∃ Q ∈ PlatformBudgets. ∀ u ∈ RequiredCalls. Enoughσ(d(u),u,Q)
```

例如两种合法输出各需 2、4 个单位。策略固定第二种时，预算 3 触发耗尽。若接口承诺 3 即可完成，策略不合格，不能修改支持域来消除反例。若未来允许按剩余额度选择，须独立定义选择规则、消费和可完成性，再证明相应的预算性质。

**Rust 精化。** 在选定版本、配置、策略及表示映射下，每条具体路径都须安全终止，投影到同一输入和预算下的 Runσ 观察。允许内部步骤不同。不得在每次比较时重选 σ。若策略固定 A 而 Rust 返回另一个合法 B，仍违反此次精化。改用 B 须重新绑定策略并验证相关承诺。

<a id="compilation-equivalence"></a>
### 16.4 编译的可观察等价

**A6 的比较对象。** 对同一版本、受支持入口、方向、选择请求和输入范围，分别检查源模型到 IR、IR 到 Plan、每一步优化前后。用独立核验的表示映射对齐值、字段身份、坐标和可达内部事实。以下用相同字母表示对齐后的对象。对所有对应的 C 比较完整关系。任何一侧多一个分支或少一个结果都会破坏等价。

```text
∀ C,X,B.     SourceWireEnc(P,S,C,X,B)     ⇔ PlanEnc(P,D,C,X,B)
∀ C,B,X,K,R. SourceWireDec(P,S,C,B,X,K,R) ⇔ PlanDec(P,D,C,B,X,K,R)
```

两式是各步等价合成后的成功分量。逐步比较仍须包括下列内容。

- **选择与恢复。** 保持可请求的输入、默认值、规范形式及授权策略范围。源允许 {A,B} 时，计划只允许 {A} 即使现有执行从不产生 B 也不等价。实现可共享节点或预计算固定策略，须能独立说明计划仍指称原关系。恢复须保留忽略范围、后继行为、精确终点和报告。
- **拒绝与检查。** 双向保持拒绝域、强制检查的效果、首错类别、阶段、路径、位置和提交边界。抽象错误可经固定的类别映射比较。优化可以消除检查指令，前提是证明该检查的全部可观察效果不变。
- **元数据。** 保留每条 SEMANTIC_ONLY 规则及绑定的身份、表达式、作用域、存在性关系和规范引用。基础 Codec 不执行过程条件。
- **资源。** 对同一成本版本及每个受支持预算，固定同一获准策略和委托条件，比较 §16.3 的逻辑观察，包括完成或首次拒付、已计费前缀及回退。内部物理开销只在合同明确不观察且不改变上述行为时允许按界精化。逐维验证实际用量 ≤ PlanUsageBound ≤ DeclaredProfileLimit，固定单位和聚合方式。单有上界不推出全预算等价。

仅当源合同规定特定策略时才按该策略比较。若授权多种策略，则逐一固定策略，对照各步前后的行为，不能用两边恰好返回相同字节代替关系证明。具体 Rust 构建只需对其绑定的合法策略履行 §16.3。

### 16.5 源端可接受域与拒绝域

以下两个谓词只是源端成功关系的存在投影。即使缺失协议要求的分支，也可能完全满足源端定理。协议覆盖另按 [§5.5](#domain-coverage) 核验。

```
WireValueAdmissible(P,S,C,X) := ∃B. SourceWireEnc(P,S,C,X,B)
WireAdmissible(P,S,C,B) := ∃X,K,R. SourceWireDec(P,S,C,B,X,K,R)
```

源端独立定义 `MustRejectEnc(P,S,C,X,e)` 和 `MustRejectDec(P,S,C,B,e)`，标识源合同要求以 e 或其允许的精化类别拒绝的输入。无成功推导不自动产生拒绝证据。

必须满足：

```
WireValueAdmissible(P,S,C,X) → ¬∃e. MustRejectEnc(P,S,C,X,e)
WireAdmissible(P,S,C,B) → ¬∃e. MustRejectDec(P,S,C,B,e)
```

若规范有意允许重叠解释，SourceContract 必须定义可从线上数据推导的确定性判别字段，或明确的协议适配规则，使解释域互斥。V1 不通过调用方 Context 或 Selector 消解线上歧义。若输入在声明的编码规则下无法唯一确定解释，Decode 必须以歧义错误拒绝，不能由实现自行猜测。

对于既不在可接受域、也不在必须拒绝域的输入，Profile 必须明确标为 unsupported、unspecified 或超出定理范围。不得静默视为可接受。源端标记不得变更 Γ。若属于协议必须支持的情形，仍记为符合性缺口。

### 16.6 完整证明链

[验证方案](../../verification/formal/formal-verification.zh-CN.md#assurance-layers)分别追踪两条关系。

1. **A0–A4。** 从条文确定 Γ，从声明确定源语义，按 §5.5 证明协议符合性。
2. **A5–A8。** 对同一份声明核对实际加载与准入、源到 IR 再到 Plan 的 §16.4 等价、抽象执行与 Rust 精化、Python 接口及交付制品。编译保持性即使成立也可能忠实保留错误声明。

T2–T4 支撑构造语义与组合。T0、T1 核对加载保持与拒绝。T8 绑定 Rust。T5/T6 的源端结论分为两步。

1. **Plan 充分性。** 从 S 加载的 PlanEnc/PlanDec 与独立源关系一致。
2. **执行充分性。** 每个必需输入在充足预算下执行到规定处置，所有预算下均遵守 §16.3。

这样可以避免仅因执行器和 Oracle 共用从实现推导的定义，就声称定理已被“证明”。

### 16.7 必须分开的定理族

定理台账至少区分：

| 定理族 | 数学陈述 | 不得混淆为 |
|---|---|---|
| 源语义 | MeaningSource 按语言规则解释 S | 协议预期或实际解析器输出 |
| Load 保持 | 源语义等于规范 Plan 语义 | 结构字段名复制 |
| 构造器指称 | 每个 CoreSyntax 节点都有 PlanEnc/PlanDec 含义 | 仅声明归纳构造器 |
| 组合 | 父 Plan 指称是子指称的合法组合 | 没有 Plan 映射的列表拼接引理 |
| 解释器正确性 | 每次调用终止，观察获准且必需处置不遗漏 | 每个允许结果均须产生 |
| 协议充分性 | 固定声明按 §5.5 覆盖 Γ 的必需行为且无越权结果 | 仅通过 Profile 准入或重新证明整个引擎 |
| Rust 精化 | 每条具体路径模拟固定策略的执行 | 仅检查结果属于计划允许集 |

## 17. 本次修订的数学自审

本次修订补齐了此前隐含的若干区分，但尚未通过设计门禁。仍有以下重要问题：

1. **指称定义需要最终 Lean 编码。** 数学层已分离关系；独立评审必须检查 Lean 定义不是彼此别名，也不是从实现输出派生。
2. **源语义需要落实到条款。** 通用定义与协议无关。NAS Profile 必须展示真实规范条款和类型化选项如何实例化它们，且不增加逐消息引擎分支。
3. **Protobuf 子集仍未关闭。** 当前值代数只是候选；map、group、extension、unknown field、proto2/proto3 presence、开放枚举、浮点/十进制处理都需要明确接受/拒绝决策。
4. **Placement 仍依赖 Profile。** 构造器冻结前，必须用源合同提供具体合法/非法示例，说明覆盖、空洞、不活动 Segment 所有权和分支重叠。
5. **错误优先级仍是提案。** 建议顺序必须与 API/协议要求核对，再变成确定关系。
6. **资源单位已说明，但系数未定。** 只有单位和扣费策略版本化后，形式化成本模型才能证明记账一致性；它不能证明墙钟性能目标。
7. **Delegate 仅有条件地可组合。** 通用定理必须声明被委托 Codec 的假设，不能声称未经验证的 Delegate 正确。
8. **Rust 精化仍是独立开放决策。** 源码级验证方法、支持子集、编译器假设和 TCB 尚未选定。
9. **公理审计完整性在本文之外。** 375 条 NAS 声明清单及 18 条遗漏的显式审计项，仍属于 NAS 证明仓库的单独整改；本设计 PR 不修改那个仓库。
10. **全称量词受 Profile 限定。** “任意 Schema”是指可由接受 Profile 表达的任意有限良构 SourceContract，不是任意协议语法或未知的线上影响选项。

下一轮评审必须用反例挑战定义，而不只是检查标题是否齐全。至少包括：同一 Octet 的共享字段、依赖后续字段的可选字段、长度前缀溢出/截断、可能零进展的 Marker 重复、带空洞和条件重叠 Segment 的 Placement、未知 Discriminator、未知线上影响自定义选项，以及一个 Delegate Region。每个例子都必须给出推导接受的依据，或指定拒绝规则和阶段。

**裁决仍为 PROPOSED — NOT FROZEN。** 当前文档已足以开展实质性数学评审，但 §14 开放决策和反例评审是将完整语法翻译为 Lean 前的必需工作。

## 18. 反例评审：具体分类

以下案例是必需评审见证，用于检查规则能否在不依赖实现直觉的情况下决定困难输入。示例是示意性的；协议实例的接受仍需规范条款和源选项映射。

| 案例 | 具体形式 | 必需分类 | 决定规则 | 必需可观察结果 |
|---|---|---|---|---|
| 同一 Octet，不相交字段 | A 拥有 [0,3)，B 拥有 [3,8) | 使用同一声明绝对坐标系且 Bit 所有权不相交时接受 | Placement/Primitive 所有权 | 两个值均正确恢复；一方写入不破坏另一方 |
| 同一 Octet，字段重叠 | A 拥有 [0,4)，B 拥有 [3,8)，且同时活动 | 除非特定共享 Bit 合同证明所有权兼容，否则 Load 拒绝 | PlacementWF | ContradictoryLayout/OverlappingOwnership；不产生 Plan |
| 互斥重叠 | 物理重叠，但 Guard 静态证明互斥，且分支合同保证只选一个 | 只有互斥证明和分支所有权纳入 Plan 合同时才可接受 | Choice + Placement | 只执行一个分支；不能同时读写所有权 |
| 可选字段依赖后续字段 | X 的 Presence 依赖线上顺序靠后的 Y | 只有声明有界预读、影子值或提交前延迟检查时接受，否则 Load 拒绝 | Presence 依赖可用性 | 不得推测性消费可选字段；缺失/未知依赖不能当作 false |
| 长度乘法溢出 | 前缀 n 本身合法，但 n×unitScale 超出算术范围 | 子节点执行前拒绝 | BoundedRegion checked arithmetic | Decode/Encode 报 ArithmeticOverflow；不读写子节点 |
| 长度 Region 截断 | 前缀声明的子 Region 超过 parent.end | Decode 进入子节点前拒绝 | BoundedRegion 父边界包含 | TruncatedInput/OutOfRegion；不产生成功的部分子值 |
| 零进展 Marker 重复 | 子节点成功但 Cursor 不变，Marker 仍缺失 | 若无其他有限递减度量，Load 拒绝 Plan；运行时发现时失败，不能循环 | Repeat 进展前提 | NonProgress/InvalidCount；有界终止 |
| 固定计数的空元素 | FixedCount(n)，n 有限，子节点消耗 0 Bit | 不自动视为终止失败；只有协议允许空元素、n 有界且每轮减少剩余计数时允许 | Repeat 有限计数规则 | 恰好 n 个不同 InstancePath；预算计入 n 次迭代 |
| Placement 空洞 | Segment 之间有 Gap | 只有 Gap 策略明确规定保留常量、保留输入、Opaque 保留或允许未消费 remainder 时接受；否则拒绝 | Placement 覆盖/Gap 策略及父 TailPolicy | 不得隐式补零或静默丢弃 |
| 未知 Discriminator | Selector 字节没有对应分支 | Decode 拒绝；除非源合同明确规定，否则不能选择默认分支 | Choice/Dispatch 未知 Selector 规则 | 在 Selector 边界报 UnknownOrAmbiguousSelector |
| 未知线上影响选项 | Descriptor 有无法识别、且可能改变布局或 Presence 的自定义选项 | Load 拒绝 | UnknownOptionPolicy | 带源位置的 UnsupportedRequiredConstruct/UnknownWireOption |
| 有界委托 | Delegate 获得 [a,b)，只消费到 c<b，且没有 remainder 策略 | 拒绝委托结果 | InterfaceContract 精确消费规则 | DelegateBoundaryMismatch；父节点不提交 |
| Opaque 保留 | OpaqueBytes 获得 [a,b)，策略为 Preserve | 作为不解释数据接受，不声称内部有效 | OpaqueBytes | 精确保留字节和长度；不作委托语义主张 |

### 18.1 见证带来的结论

1. **共享 Octet 的正确性依赖 Bit 所有权，而不是 Byte 所有权。** 两个字段只要 Bit 集合不相交，就可以共享 Octet。要求 Byte 不相交过于严格；不加约束的重叠则不健全。
2. **前向条件是可用性问题，不只是 Boolean 表达式问题。** 语法必须说明事实何时已知，以及预读/延迟检查如何有界，并如何与普通字段顺序协调。
3. **长度有效性有两次独立检查。** 算术结果必须在声明整数域内；派生 Region 还必须位于父 Region 内。通过其中一项不代表另一项通过。
4. **终止与零宽度语义不同。** 固定有限计数即使每个元素为零宽度也能终止，但协议或资源策略仍可能禁止。Marker 重复必须有正进展或其他递减度量。
5. **Placement 空洞具有语义。** 必须分类为保留、保留输入、Opaque 或有意未消费。“Cursor 跳过去”不是规格。
6. **Opaque 与 Delegate 不同。** OpaqueBytes 保留不解释数据；Delegate 将有界 Region 交给另一份语义合同。

这些见证并未关闭 §14 的 Profile 决策。它们定义了评审者必须回答的问题及各答案的后果。

## 19. 反例检查后的评审裁决

本轮认为当前模型在结构上能够对所列案例分类，但若干分类仍依赖 Profile 决策：Placement Gap 策略、互斥分支证明、固定计数空元素是否合法、精确错误优先级，以及 Delegate 接口信任合同。

表中的案例不是定理，也不是 CI 结果。下一轮独立评审必须从构造器规则推导每个接受案例，或说明对应 SourceWF/PlanWF 谓词如何拒绝它。仅有文字断言不够。

**状态仍为 PROPOSED — NOT FROZEN。**

## 20. 当前阶段用途：实现前的工程逻辑评审

当前阶段的验收目标是**语义设计连贯且可实现**，不是完成 Lean 开发。

评审者应能在不查阅现有 Go 实现的情况下，对每个支持构造回答：
1. 它消耗哪些线上输入数据？所有条件依赖如何从 Schema、当前消息和执行状态中推导？
2. 它产生哪些精确值或线上 Bit？
3. Cursor、Region、Scope 和 Presence 如何变化？
4. 执行前必须满足哪些条件？
5. 哪些畸形或矛盾情况必须拒绝，在哪个阶段拒绝？
6. 成功时提交什么状态，失败时哪些状态保持不变？
7. 如何与父节点和兄弟节点组合？
8. 应由哪个 Rust 数据结构和函数实现？
9. 哪些示例和测试能暴露错误实现？

当正常路径、边界、失败路径和组合行为均明确且相互一致时，构造才达到逻辑就绪。当前阶段不要求 Lean 定理。数学记号用于消除歧义，不是强迫立即编码为定理证明器形式。

### 20.1 当前阶段需要的证据

每个构造器和横切规则都要维护：
- 人类可读的语义合同；
- 状态转换描述或伪代码；
- 至少一个包含前后状态的成功示例；
- 带预期错误/阶段的负向和边界示例；
- 父子组合示例；
- Rust 类型/函数映射；
- 可实现和可运行的测试用例；
- 明确标记未决决策、负责人和所需证据。

相关示例必须给出真实 Bit/Byte 布局。例如，“保持相邻位”必须用具体 Octet、mask 和预期输出演示。

### 20.2 当前不作为门禁的事项

Lean 翻译、T0–T8 定理完成、选择通用源码级 Rust 验证器和编译器正确性证明，不是工程设计验收的前置条件。它们属于未来可选保证手段。但这不豁免下述整体设计门禁。

### 20.3 实现授权

仓库处于设计/协调阶段时，不得启动任何 Rust 实现切片。单个构造器局部完成或 POC 已经运行，不构成例外。必须先完成完整构造器及组合合同、独立 Load/Encode/Decode/Reject/Resource 语义、Schema 到 CoreSyntax IR/Plan 映射、NAS 和 NEWNAS 实例验证、PFCP 复用/差异分析、Rust API/所有权/错误/资源合同、中英文一致性和独立整体评审。随后还必须由 Owner 明确接受完整设计并授权实施。

## 21. 与 Wire/Primitive 工程示例的关系

Wire/Primitive 文档保留为设计示例和证据工件。它不构成实现授权，也不能覆盖 §20.3 的整体项目门禁或仓库 Agent 指南。该文档中任何面向实现的表述都只能理解为拟议映射，不是编写或扩展 Rust 代码的许可。其合同必须先与完整通用设计统一，之后 Owner 才能授权实施。


## 22. 工程评审裁决——2026-12-28

当前语义提案是有用的架构和术语基线，但尚未成为闭合的实现合同。工程评审发现及必需决策记录在 [通用设计评审](../generic-codec/reviews/generic-design-review-2026-12-28.zh-CN.md)。

尤其不得因为公式带有全称量词，就把它们视为充分。评审必须解决 Primitive 与 Sequence 的 Cursor/地址一致性、BoundedRegion/Choice/Repeat 的精确父 Cursor 行为、Selector 和 Presence 事实获取、畸形 remainder 下的终止、Placement 分支/Gap/所有权语义、Root 输出覆盖、资源单位/记账，以及真实 DescriptorSet 到 Plan 的映射。

当前语义提案仍为 PROPOSED，尚未达到实现条件。Lean 翻译、T0–T8 证明完成，以及选择通用 Rust 验证器/TCB，不是工程设计评审的前置条件；但完整通用设计和 Owner 的明确授权，是任何 Rust 实现的必要条件。
