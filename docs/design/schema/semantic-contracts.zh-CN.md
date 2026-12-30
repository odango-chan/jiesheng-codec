> **规范性权威：** 本文是类型化语义域、CoreSyntax 含义、构造器执行、组合、拒绝、资源以及独立 Encode/Decode 关系的唯一规范性定义。其他文档可以摘要或应用这些合同，但不得重新定义。发生冲突时，以本文为准，并修订冲突文档。

> 迁移说明：本篇保留历史数学合同及其开放决策。当前八类型候选见[类型体系](type-system.zh-CN.md)，编码参数见[编码规则](encoding-rules.zh-CN.md)。历史 CoreSyntax 与 T0–T8 不等同于新语言的已冻结定义；需完成映射审查。当前优先 NAS 表达充分性，不启动 Rust 精化证明。


# 通用 Codec 语义合同——详细数学定义

**状态：** 详细设计修订稿；提议中，尚未冻结  
**日期：** 2026-12-29  
**范围：** 与协议无关的 Codec 语义；先 NAS，后 PFCP  
**设计输入：** [Schema 源描述合同](../generic-codec/schema-contract.zh-CN.md)、[端到端推导流程](../generic-codec/derivation-and-instantiation.zh-CN.md)。  
**证明计划：** [形式化模型与证明义务](../../verification/formal/formal-verification.zh-CN.md)。

本文用明确的定义域、构造器规则、不变量、状态转换和正确性论证替代概念性描述。当前用途是开展工程逻辑一致性评审，并为 Schema 细化和 Rust 实现提供可靠输入。本文不要求先使用 Lean，也不声称这些定义已经实现或经过机器证明。

## 当前候选设计与历史基线的关系

本文保留历史十一类 CoreSyntax 构造作为审计基线，不代表新语言必须保留十一类。源语言的定义以 [Schema 合同](../generic-codec/schema-contract.zh-CN.md) 为准。

**当前候选 · 提案。** 六类可执行构造沿用 C1–C4、C6 和 C10 编号。C5、C7、C8、C9 和 C11 停用。有序布局采用[五类结构构造与公共执行合同](semantic-contracts.zh-CN.md#six-layout)。历史证据不要求提供旧 Schema 读取、转换或回退路径。

裁决覆盖[有序审计域](../../validation/nas/nas-schema-mapping.zh-CN.md#placement-matrix)。必需布局超出支持域时 Load 拒绝。下文历史 Placement 仅标识证明问题和反例。独立复核及实现授权仍待完成。

## 0. 决策边界与记号

Runtime Profile（P）是 Codec Runtime 实际实现的有限、版本化能力合同，规定支持的构造器、选项语义、值代数、资源维度和协议编码规则适配器。P 是实现/Runtime 合同，不是每次调用或 Load 时由用户传入的协议选择器。SourceContract 必须标识协议和编码规则族，并声明所需语义版本。Load 根据该声明解析 Runtime 已支持的 Profile。如果无法唯一解析兼容 Profile，或源描述缺少必要信息，Load 必须明确失败；不得要求调用方补充协议事实。通用正确性结论针对所有被受支持 P 接受的有限 SourceContract 和规范化 Plan，而不是只针对已知消息名称清单。

必须区分三类陈述：

1. **定义（Definition）：** 固定对象或关系的含义。
2. **假设/前置条件（Assumption/Precondition）：** 限定定理量化范围，且必须有独立依据。
3. **定理义务（Theorem obligation）：** 需要证明的命题。把命题写在文档中不代表已经证明。

不得把语义定义弱化为恒真谓词、空的可接受域、全零成本，或永远拒绝的操作。每个主要关系都必须有成功见证和拒绝见证。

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

FrameId 只能是 AbsoluteWire、ParentRegion(regionId) 或 FieldLocal(fieldId) 之一。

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
- RegionId、BranchId、FactId、InterfaceId。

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

`MeaningSource(P,S)` 是对规范协议条款和经评审 SourceContract 的独立解释。它区分两类不同合同：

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

MeaningSource 不得调用 Load、Rust、Go 或测试样例来决定协议语义。测试样例只是独立关系的见证。

### 2.3 Source 良构性与支持范围

`SourceWF(P,S)` 是以下静态谓词的合取：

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
∧ RequiredConstructsSupported(P,S)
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

<a id="support-domain"></a>

#### 2.3.1 RV-07 · 必需路径与支持域 · 提案

令 B 为 S.typedOptions 中随源身份固定的[覆盖声明](language-design.zh-CN.md#support-authoring)。P 给出版本化能力。每项义务按根、引用路径、传输方向、Decode 或 Encode 及可达分支索引。分支规定可观察结果，按需包含规定拒绝、恢复、有界原样交付或签约委托。纯元数据只需保留。

1. `Full` 要求所有声明结果。可选字段需计入可行的出现与缺失分支。缺少样本无法证明不可达。只有经检查证实与引用点的域矛盾，才可从可达集合移除。无法判定时按可能可达处理。
2. `Restricted` 在降低前单独定义源语义。对每个保留入口，把可达判定划分为原结果和显式终止分支。若有声明优先级，取消歧后的互斥分区。每个终止分支必须仅凭已支持的前提，在首个缺失操作前判定。它结束本次调用，无需知道被排除主体的终点，也不能越过该主体继续。
3. 令 `N0` 包含准入入口的分发及承诺结果。在有限引用点上计算 `N(i+1) = N(i) ∪ deps_B(N(i))`，用循环体和不变量概括有界重复。沿所有可行的执行边和数据边展开。纳入检查、判据获取、边界、失败效果、外层后续步骤、Encode 计量与写出。终止分支只要求判据及终止动作。其他边依赖的共享目标仍为必需。
4. 到达最小不动点 N 后，若 N 中存在义务，其准入参数域未被 P 的能力完整覆盖，则 `RequiredUnsupported(P,S)` 成立。`RequiredConstructsSupported(P,S)` 是其否定。独立检查其余 SourceWF 子句。在显式限定的源上检查布局闭合，含每个判定前缀。保留排除引用及来源。未知线缆选项、断裂引用和矛盾仍须拒绝。不能从就绪标签推导终止分支。

在 Load 预算充分时，[LD-U](compilation-design.zh-CN.md#ld-u) 对整个请求统一准入，失败不发布任何计划。加载 B 只确立自身合同。对标准的保真及更大父域的覆盖均需独立证据。

### 2.4 规范化 Plan

规范化 Plan 是不可变的有限树/图：

`D = (profileId, rootNodes, nodeTable, fieldTable, ruleTable, regionTable, dispatchTable, supportManifest, provenance)`

`supportManifest` 是 B 和经检查闭包按 [LD-U](compilation-design.zh-CN.md#ld-u) 生成的不可变投影。PlanWF 要求每个公布的可达分支与判定边一致，每个排除项均无可执行后继。静态不可达项保留依据，无需执行边。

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
- Field/Rule/Region/FieldMask 元数据表；
- 子计划引用和完整来源关系。

共享结构只规范化为一个模板。各 MessageEntry 分别绑定静态参数。只有选择结果、定界、观察量和接收策略等绑定等价时才能共享 NestedValuePlan（§4.5）。保留各引用点的来源。未来跨 Profile 缓存还需完整的 Profile、Schema、Registry 和语义版本身份及独立生命周期。

Decode/Encode 每次调用创建独立 CallState，包括 Cursor、当前 MessageEntry、InstancePath、事实环境、重复索引、临时输出/值和资源记账。CallState 不得写回共享 ProfilePlan。ProfilePlan 的 DAG 节点允许多父引用，但禁止任意环；V1 递归 Schema 在 Load 阶段拒绝，除非显式递归引用合同另行获批。

### 2.5 Load 关系与保持性

必须使用独立关系，而不能用实现行为定义源语义：

`LoadSpec(P,S,D,result)`

result 为 `Loaded(D)` 或 `LoadError(error, sourceLocation)`。

以下判断假设 Load 预算足以检查源。否则在首个无法支付的操作按 §6–7 处理。成功还须满足 `LoadSpec(P,S,D,Loaded(D)) ⇒ ProfileOK(P) ∧ SourceWF(P,S)`。输入、限制与能力版本固定时，成功与拒绝互斥。不同内部表示的观察须相同。

**Load 健全性：**

```
∀P,S,D.
 ProfileOK(P) ∧ SourceWF(P,S)
 ∧ LoadSpec(P,S,D,Loaded(D))
 → PlanWF(P,D)
   ∧ ObsEq(MeaningSource(P,S), MeaningPlan(P,D))
```

**Load 完备性：**

```
∀P,S.
 ProfileOK(P) ∧ SourceWF(P,S)
 → ∃D. LoadSpec(P,S,D,Loaded(D))
      ∧ ObsEq(MeaningSource(P,S), MeaningPlan(P,D))
```

**Load 拒绝：**

```
∀P,S.
 RequiredUnsupported(P,S) ∨ ContradictorySource(S)
 ∨ UnknownWireAffectingOption(S)
 → LoadSpec(P,S,_,LoadError(requiredErrorClass,_))
```

ObsEq 是可观察等价，不是 Descriptor 树相等。比较内容包括：
1. Encode 可接受域和允许的线上结果；
2. Decode 可接受域、值、消耗终点和保留信息；
3. [§6.2](#fault-contract) 规定的拒绝阶段、类别、规则、路径、有定义的位置及失败效果，
4. 合同可观察的资源限制、结构边界、范围身份，以及每项排除的判定、位置和发布效果。

Load 完备性以 SourceWF 和有限支持 Profile 为前提，不要求接受错误 Descriptor。

### 2.6 真实 DescriptorSet 的证据桥接

真实协议实例的证据链：

```
源 DescriptorSet 字节/摘要
 → 解析后的源表示
 → 形式化 SourceContract S
 → 实际 Loader 输出 D_actual
 → 形式化规范 Plan D
 → 证明/检查 D_actual 表示 D
```

手工编写的 Lean 快照只能证明该快照的性质，不能作为 Load 证据。提取/解析必须保留自定义选项和来源信息，并能从固定源工件重复生成。

## 3. 最小 CoreSyntax 语法

### 3.1 语法

候选封闭语法：

```
PlanNode :=
  Primitive(PrimitiveSpec)
| Sequence(NonEmptyList PlanNode, SequenceTailPolicy, Optional TailEdge, List ExitCheck)
| BoundedRegion(BoundarySpec, PlanNode, TailPolicy, Optional TailEdge)
| Choice(SelectorSpec, NonEmptyList Branch, ChoiceResult)
| Repeat(RepeatSpec, PlanNode, ResultBinding)
| Delegate(InterfaceId, LengthSpec, InterfaceContract)
```

这是候选语义语法。只有在 §4 中定义并评审完整合同后，构造器才能被接受。

**提案。** 按 §§4.3.1–2、[4.6.1](#basis) 和 4.7.1 显式绑定 C2 检查、C4 结果和 C6 投影。三者类型互异，不沿用旧 Schema 默认值。

### 3.2 构造器精简决策

**有序布局。** 不设 Placement 节点或独立定位选择器。见 [§4.8](#six-layout)。

消息调用边、字节序列、外部调用及入口选择见[最小集合与前提](#minimal-core)。

**Length 与 Condition：** 它们是类型化表达式/参数，不是独立执行构造器。其求值有独立语义，并由 BoundedRegion、Repeat、Choice 或 Primitive 使用。

**Scope：** Scope 是值和事实的身份/解析规则，不是线上操作；由类型化引用和执行事实环境查询表示。

<a id="closure"></a>
#### 3.2.1 参数域与公共合同闭包 · 提案

**判据。** 每个准入操作的每项作用都有唯一所有者和调度位置。每个可能的调用在计划图中可见。每种参数有封闭类型和有限的求值规则。若只删除名称，却在选项里保留独立解释器，则不满足判据。以下限制针对新声明细化 §3.1，无需旧 Schema 前端。

```text
TailEdge = (site, PlanNode)
CheckOp = ScalarTest | AtMostOne | AdjacentPairs | FollowedBy | Threshold
RepeatSpec = (stop, minimum, occurrencePolicy, terminalPolicy)
stop = FixedCount | DerivedCount | RegionExhaustion | ExplicitTerminator
occurrencePolicy = Strict(limits) | Classified(frame, ranks, events)
terminalPolicy = StrictEnd | FinishTail(residualTest, rule)
outputOrder = Declared | CheckedInput | Canonical
```

这些是类型族，必须满足下文及 §4 的参数约束。策略、行、路径或标识符不能携带 PlanNode、表达式扩展或未列出的回调。分支、消息引用和尾部子项均为图中的边。Load 枚举全部边，检查类型和后继位置，拒绝环。只有 C6 可以重复执行正文。C10 的外部端点单独绑定。复用定义不合并执行位置。

**表达式边界。** 允许类型化常量、作用域内可用事实、已检跨度或测量观察、固定掩码投影、比较、有序布尔运算、有限表映射及带声明单位的受检整数运算。各算子须绑定确切的宽度、溢出、舍入、可用性、求值顺序及计费规则。部分求值可能得到不可用或非法结果。有限无环表达式仍可能求值过早。限制深度、展开后的访问量及中间值大小，计入共享子式的重复使用。拒绝未绑定算子。可失败或计费的探测、子项测量、列表折叠及查询都须有可见的所有者步骤。表达式仅使用所得证据。缓存不能改变首错或首次拒付。

| 参数 | 允许的信息 | 所有者和禁止行为 |
|---|---|---|
| SelectorSpec | 有序类型化证据、有限谓词、模式、行标识及一个声明的未命中行或拒绝。行指向已检分支或无值结果。 | C4 负责探测、选行和移交。拥有的前缀只消费一次，视图不推进。证据不完整不能走未命中。禁止重试、任意跳转、隐藏正文及按行顺序推断优先级。 |
| BoundarySpec | 已检长度源、单位、原点、包含规则、算术限制及对唯一终点策略的引用。 | C3 调度取证或证据复用、测量、包含检查、子项和尾部处理。前缀由唯一指定的读写者访问。禁止跳转、递归测量、隐式消费及冲突的尾部策略。 |
| ExitCheck | 有序带守卫引用及作用于所有者指定投影的 CheckOp。Threshold 采用 §4.3.2 的封顶 CountWhere 折叠及固定比较或有限布尔组合。 | C2 在声明阶段执行检查。按有限向下路径访问已完成的数据，不递归执行计划。保留访问、首个见证和错误顺序。禁止提前控制、任意迭代器、写入和捕获。 |
| RepeatSpec | 唯一停止依据、最小值、适用的标记所有权、按序号分类的出现规则及有限局部事件行。 | C6 按 §4.7.1 负责尝试、停止、Keep、Skip 及终止性 FinishTail。只有已映射且范围已证的可恢复事件可局部撤销子项。禁止重试、扫描重同步及按整类错误捕获。 |
| ResultBinding | 有序列表或字段标识、单值/列表/可选形状，以及声明顺序、已检输入排列或静态确定的规范顺序。 | C6 在 Keep 时暂存投影，发送前验证顺序并生成写出次序。禁止谓词、比较器回调、替换、重新分类、重新解析或静默丢失。 |

**限定子域。** ScalarTest 只对已取证字段使用上述类型化表达式。分类行是有限元组，含阶段、字段或未命中、有界序号区间、可选的特定规则事件及优先级，结果取自所有者的固定动作。外框引用只指向已检定界证据，不能指向另一解析器。每个准入事件须有唯一有效结果，未匹配故障一律传播。仅 RegionExhaustion 可使用 FinishTail，其余量测试使用已证事实，不得搜索新终点。CheckedInput 须验证可发送出现身份的排列，并保持重复字段内声明要求的顺序。Canonical 按固定字段顺序稳定排列各次出现，不能调用用户比较函数。

**消除重叠。** C4 行只标识长度形式及选定的区域绑定，不能另行执行一套边界求值。在 C6 内，C4 给出命中行或完整未命中。所属外框只建立一次跨度。仅 C6 分类该出现并提交其序号。正文前的 Skip 只消费获准跨度。在 C6 外，有界无值处置归声明它的 C4 使用点。别名须先解析为稳定字段再计序号。First(N) 计算物理出现，含忽略项。结果映射只接收已提交的 Keep 贡献，仍带物理序号。被排除项没有可投影的值。每个事件只绑定一个恢复所有者。投影不能消费或丢弃线上字节。

**尾部及调用闭包。** SequenceTailPolicy 与 TailPolicy 只保存标签。ExplicitRemainder 要求所属 C2 或 C3 恰有一条类型化 TailEdge，在该层退出前对剩余跨度执行一次。其余标签禁止该边。IgnoreSuffix 是无子项的有界接收处置（§4.4）。普通余量值使用真实子边。拒绝藏于策略内或指回祖先的边。ChoiceResult 是固定的行投影。PrimitiveSpec 不能安装内部解码器。InterfaceContract 不能提供任意回退或重启控制。

**公共合同。** 公共层可以检查边界、求值固定表达式、维护事实、路径、掩码、覆盖与预算、暂存作用、记录诊断，并按请求提交或撤销作用域。不得自主探测、选择目标、推进游标、启动正文、决定恢复、调用外部 Codec 或提前发布。每个可观察请求都携带所有者、操作、位置、实例路径、阶段及规则。按 §§6–7 的顺序检查前提和费用。计入失败探测、投影工作、出现尝试、有界遍历、预留及清理。同一动作不得重复扣费。各收费查询、比较、投影、合并或访问都要列出计费位置。§4.6.1 不会失败的布尔结果映射不增加查询。终止故障保留已耗工作、覆盖及峰值，释放存活状态并撤回暂存导出及输出。

### 3.3 Primitive 规格

PrimitiveSpec 包含 FieldId、声明值类型、宽度/长度表达式及单位、有无符号、标量字节序、Octet 内位序、范围/枚举约束、保留位策略和源来源。Primitive 本身不拥有线上地址：起始位置由父节点提供。Sequence 在已验证的区域内提供当前 Cursor。这样可以防止 Primitive 内嵌绝对偏移绕过 Sequence 的 Cursor 顺序。

字节序列使用[§4.10 长度与保留规则](#minimal-core)。标量宽度及符号性不适用。仅在声明允许时接受已检查的零计数。

Primitive 字段没有隐式默认宽度、字节序、Presence 或 Padding 规则。Presence 必须由 C4 结果绑定或 C6 出现投影表达。

## 4. 独立构造器语义

### 4.1 执行状态与结果

Encode 状态：

`EState = (D, C, Region, Cursor, ValueEnv, WriteMap, Q_remaining)`

WriteMap 是有限偏映射：`BitPos → (Bit × PrimaryWriterId)`。每个物理输出位必须恰好有一个写入者。多个逻辑字段只有通过显式 alias/selector 关系才能观察或派生同一位，不能各自重复写入。位于同一 Octet 的不相交字段拥有不同 Bit 位置，因此可分别拥有。对同一位的冲突写入必须在 Load 或 Encode 修改数据前拒绝。

Decode 状态：

`DState = (D, C, Region, Cursor, ValueEnv, RetainedMap, Q_remaining)`

对区域 R 中的节点，p 为绝对入口位位置。K 为尾部策略执行后返回父级的绝对位位置。W 为暂存写入映射，Ret 为保留数据。根从零开始。

```
D ; C ; R ; p ; X ; Q ⊢ enc ⇓ Success(W,K,Q')
D ; C ; R ; p ; B ; Q ⊢ dec ⇓ Success(X,K,Ret,Q')
```

或产生类型化失败：

`... ⊢ enc/dec ⇓ Failure(stage,error,observation,Q')`

这些关系描述形式化引擎，不是 Rust 实现。独立协议关系 EncSpec 和 DecSpec 在 §5 定义。

每个动作要求区域良构且被包含，引用有类型且在作用域内。执行效果前检查边界并计费。预扣被拒是合法终止转移，不产生对应效果。每个成功子节点返回父节点要求的边界。

### 4.2 Primitive 固定宽度字段

宽度为 (w) 的无符号 Primitive，其起点 (p) 由父节点提供：Sequence 使用当前 Cursor。值 (n) 可接受当且仅当 (0≤n<2^w)，且 [p,p+w) 位于活动 Region 内。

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
parent.start ≤ c1 = entry.pos ≤ parent.end
c(i+1) = ci + di
c(k+1) = entry.pos + Σ(i=1..k) di ≤ parent.end
```

每个子节点必须接收前一个子节点精确返回的 Cursor。C4 缺席判定返回原 Cursor。子节点不能用隐藏的绝对偏移覆盖该 Cursor。Decode 组合必须传递精确 Cursor 和 ValueEnv；后续子节点只能看到合同规定已可用的值。

NAS-R01 中跳过的区间由外层 Repeat 持有。即使结果为 Absent，Repeat 的游标增量仍包含该区间。零宽的 C4 缺席判定不能持有它。

SequenceTailPolicy 只能是：
- ExactEnd：要求最终 Cursor = parent.end；
- ReturnRemainder：将 [finalCursor,parent.end) 返回父节点，父节点必须显式消费或保留；
- ExplicitRemainder：执行声明的 remainder 子节点，要求其精确消费到 parent.end。

Root 上只有在公共 framing 合同明确暴露或处理 remainder 时，才允许 ReturnRemainder。

Encode 组合只有在每个物理位恰好有一个 PrimaryWriterId 时才能合并子 WriteMap。Root 中声明消息输出范围内的每一位必须归属于字段、声明的保留常量，或显式支持的保留策略；不得静默补零。消息范围之外的 remainder 由父级 framing 合同管理，不视为输出位所有者。

Sequence 是连续 Cursor 布局的组合构造器。若无法从当前游标和显式中间字段推导所需起点，则拒绝。所有子节点、尾部策略和适用的退出断言成功时 Sequence 才成功。失败不提交成功的部分值或部分 Wire；父节点只看到一次原子成功或一个类型化失败。

组合定理：若适用退出断言均成立，每个子节点满足局部合同、每个子节点从前一节点精确终点开始、子 Region 均位于父 Region 内且写入所有权兼容，则 Sequence 满足聚合合同，最终位置等于入口位置加上各子节点消耗宽度之和（包括显式尾部）。

### 4.3.1 RV-04 · 作用域退出

`ExitCheck = (RuleId, directions, CheckOp, ordered references)`。Load 将引用绑定到词法槽及实例路径规则。歧义、无界搜索、用退出结果控制先前消费均拒绝。分支汇合时，无条件可用事实取交集。读取分支私有值前须检查存在性。

尾部检查后、提交作用域前按声明顺序求值。Decode 的值和存在性检查读取有效字段。顺序检查须指定读取完整分帧的键或有效键（§4.7.1）。Encode 检查拟发送的投影。真值消费零位。假值返回 `InvalidConditionState`，附规则与首个违规路径。依赖不可用时报错。失败丢弃暂存写入、导出与保留字节，保留计费。

- `AtMostOne(F)` 要求不同字段槽集合 F 的存在指示量之和至多为一。全部缺席可以通过此项。必选 Choice 仍要独立选中一个分支。
- `AdjacentPairs(X,a,b)` 使用有序键序列 X 和互异常量 a、b。每个位置 i 上，a 要求下一项是 b，b 要求上一项是 a。需要的邻项必须存在。其他键不受限制。单次顺序扫描只保留一个待配对索引。单向要求须另行声明。

- `FollowedBy(X,a,b)` 仅要求 ∀i < size(X), X[i]=a ⇒ i+1 < size(X) ∧ X[i+1]=b。退出时检查待配对的 a。显式绑定 X 为线序、有效接收顺序或发送顺序。不得推导逆命题或静默放宽 AdjacentPairs。
- 每个断言及每个检查的槽或键分别计步。空断言列表没有额外开销。循环依赖或方向策略缺失在 Load 拒绝。

<a id="match-count"></a>

### 4.3.2 RV-03/04/05 · 作用域退出时的有界匹配 · 提案

**表达能力。** C2 提供检查时点。C4 提供类型化分支。C6 保留出现顺序及物理索引。现有 COUNT 用于终止列表。AtMostOne 检查不同存在槽，配对检查相邻键。这些定义没有规定如何跨嵌套重复按载荷值选取子集。类型化谓词占位本身没有给出这种计算。

保留构造子语法。将[声明的值约束](encoding-rules.zh-CN.md#match-authoring)编译为 C2 ExitCheck 的一种内部运算。设 s 为一个所属实例，π 为固定、有限、显式标明重复步骤的向下字段路径。X 是从 s 出发的有序投影，保留重数及原始路径。接收仅含有效项，发送仅含拟发送项。P 是对单个到达项的全定义类型化测试，k 是加载时推导出的可表示静态正上限。

```text
CountWhere(s, π, P, k) = min(k, Σ(i < size(X)) indicator(P(X[i])))
a₀ = 0
aᵢ₊₁ = if P(X[i]) and aᵢ < k then aᵢ + 1 else aᵢ
merge(a,b) = if b ≥ k − a then k else a + b
```

- 使用分支成员判断、有守卫的标量比较及有限布尔组合。其他活动分支使守卫为假，不读取未选值。活动分支缺少必需值时报错。可选集合缺失仅在明确声明空投影时贡献零。未知知识不能转换成零。
- 仅在饱和后仍可区分的阈值上比较。存在性使用 k=1。上界 m 要求 k>m。若可能超过 k，拒绝将结果用作精确总数。同一作用域的测试可以组合结果。父节点仅在 Keep 时合并已声明的子摘要一次。禁止读取已关闭的兄弟帧或按相等字段值合组。
- 这是退出观察，不改变线上位置、布局或列表终止。参考谓词在已完成投影上求值。流式实现须在结果、见证、错误顺序和计费上保持一致。饱和后仍正常执行分帧、验证和计费。
- 保留首次达到各阈值的路径。两个存在事实的禁止合取以遍历顺序中较晚的首次见证定位，保留两条路径。上界失败指向首个超限匹配项。按 §7 为每个访问步骤、比较、合并和必需见证计费。路径存储有界。

**在所属实例上的等价性。** 设 U、D 为同一请求列表内两个零值子类型各自出现的位置集，B 为单个 IE 内有序的 EBI 出现项序列。先独立定义这些数学对象，再进行编译。

```text
X ∈ RequestParameters  ⇔  U = ∅ ∨ D = ∅
                       ⇔  min(1, |U|) = 0 ∨ min(1, |D|) = 0
B ∈ EbiOccurrences     ⇔  0 ≤ |B| ≤ 15
                       ⇔  min(16, |B|) ≤ 15
```

第一组等价式先分别对完整列表作全称量化，再取并集。第二组以投影中每项均符合指定子类型为前提。饱和计数保持这些真值。诊断路径、成本与恢复仍须分别证明精化关系。

**失败。** 假值按 §4.3.1 携带 RuleId 和见证。仅在明确将该项违规映射到局部语法事件时，才能按[§4.7.1](#receive-policy)恢复。不得仅按错误类别捕获依赖缺失、资源错误或其他失败。回滚丢弃贡献，保留已耗预算。超出 s 的更大范围需要另立证据义务。

### 4.4 BoundedRegion 与长度语义

BoundarySpec 包含源表达式、单位（Bit 或 Octet）、原点（长度前缀之后、字段起点、父起点或其他显式 Anchor）、包含策略（前缀/头部/尾部）、算术宽度和溢出策略、对所有者精确性策略的引用及最大允许长度。

`evalLen(C,Env)` 返回 Known(n)、Unknown(reason) 或 Invalid(error)。Unknown 不能转换成 0。

对前缀派生 Region，设 (h) 为前缀宽度、(n) 为解码的前缀值。子 Region 为 [childStart, childStart + unitScale×n)，必须先检查乘法/加法，再验证其位于父 Region 内。

Decode 读取前缀，并分别确定 prefixEnd、childStart、childEnd、containerEnd。执行子节点前先检查算术和父边界。子节点在 [childStart,childEnd) 中执行，并返回 childConsumedEnd。

- Exact：要求 childConsumedEnd = childEnd；
- AllowTrailingOpaque：将 [childConsumedEnd,childEnd) 作为保留的 Opaque 数据返回；
- ExplicitRemainder：声明的 remainder 子节点必须精确消费 [childConsumedEnd,childEnd)。

三种策略成功后，BoundedRegion 都返回父 Cursor containerEnd。任何策略都不得静默忽略尾部 Bit。不允许部分消费时必须拒绝。

**NAS-R01。** Profile 可在接收方向使用 `IgnoreSuffix`。类型化布局须确定结束于 p 的完整有效前缀，并明确允许额外位。暂存前缀值，对非空 [p,childEnd) 计费并记录，消费至 childEnd。必需前缀不足或旧版布局未经核实时不得使用。子项失败和 Encode 均不得使用。

Encode 独立计量所选子项和声明的发送余部。按 BoundarySpec 确定原点、包含范围、单位及前缀归属。非派生输入前缀须与计量结果一致。派生字段适用下述合同。区域包含、精确性、检查算术及截断拒绝的证明独立于输入适配器。

<a id="value-bridge"></a>

#### 4.4.1 NAS-R07 · 观察值与 Encode 输入 · 提案

固定版本化适配器 a、操作、引用点和带索引路径 p。对象 o 成功投影记为 `read_a(o) = (X,H)`。X 是类型化可写内容，H 是有限的断言映射，仅存在于值适配器内部。每项为 `Absent` 或 `Present(n)`。普通 `Input` 字段属于 X。对象结构错误使投影失败。无需外部事实。

- 对共享回读槽，`OutputOnly` 在任何取值下均给出 `H[p] = Absent`。不访问其取值器。封闭的输入记录没有这个可写键。试图加入该键属于结构错误，即使值相等。
- `Checked` 将缺失映射为无断言，将每次显式赋值含零映射为类型化断言。必须有独立的存在性证据。无法观察存在性属于绑定缺陷。无法表示该区别的绑定在 [Load](compilation-design.zh-CN.md#ld-v) 拒绝。

只从发送分支计算 `M(X,p)`。结果为非活动、活动且可表示的值 m，或类型化失败。长度适用 §4.4，计数适用 §4.7.2。若二者绑定同一列表，先检查计数再检查外层长度。非活动时没有线缆槽。活动的零仍拥有规定的位。

| M | H[p] | 判定 |
|---|---|---|
| 非活动 | `Absent` | p 处不写。 |
| 非活动 | `Present(n)` | 即使 n=0 也报 `InvalidStructuredValue`。 |
| 活动 m | `Absent` 或 `Present(m)` | 只写一次 m。 |
| 活动 m | `Present(n)`，n ≠ m | 在 p 报 `InvalidLength` 或 `InvalidCount`。 |
| 失败 | 任意 | 保留调度中首个错误。断言不能修复溢出或非法分支。 |

令 `Agree(X,H)` 要求所有绑定路径均满足成功行。固定 P,S,C，定义 `AdapterEnc(a,o,B) ⇔ ∃ X,H. read_a(o) = (X,H) ∧ Agree(X,H) ∧ EncSpec(P,S,C,X,B)`。计量和写出使用同一选定表示。此关系规定可接受字节。首错、回退与预算优先级见 §6。

Decode 独立检查实际收到的字段及边界。保留 DecSpec 要求的接收观察值，包括活动零。显式转成可写内容时去除回读观察值，初始不带断言。直接提交的可校验对象保留其显式断言。编辑、规范化或接收恢复后，新发送的长度和计数可能与接收时的长度和物理计数不同。不得覆盖接收证据。

<a id="child-return"></a>
#### 4.4.2 嵌套字段返回与归属 · 提案

对选定路径，令 `p` 为初始位位置，`E` 为外层排他终点，`s` 为活动后缀所需最小位数。在当前实例求值字段守卫。未激活的调用不消费位，也不发布子值。必需证据未知时遵循既有故障合同。活动调用须在减法前证明 `p ≤ E` 和 `s ≤ E-p`。

- **递归返回。** 子项确定唯一 `q`，满足 `p ≤ q ≤ E-s`。从 `q` 继续。最小后缀界只能排除不可能的范围，单独不能确定 `q`。重复项需要独立进展度量。
- **精确返回。** 令 `b` 为所属前缀之后的载荷起点，`u` 为单位位数，`n` 为声明长度。用受检算术核对 `q=b+u*n` 及 `p ≤ b ≤ q ≤ E-s`。精确子项在 `q` 结束。父项已消费前缀时，子项入口处 `b=p`。获准的末尾余量仅按[终止策略](encoding-rules.zh-CN.md#child-extent)使用 `q=E`。
- **共享投影。** 分割块须证明归属范围两两互斥，并集恰好覆盖整块。共享位合同允许只读视图。物理覆盖只计一次，实际工作另行计费。保留外部值谓词。

编码依据独立证据选择并测量选定载荷，分别检查前缀及后缀。子项成功后为父项暂存值与下一位置。失败时应用外层事务及保留成本规则。禁止猜测终点、发布部分结果或换用其他绑定重试。

<a id="extent-invariant"></a>
#### 4.4.3 边界与重复组合不变量 · 提案

令 `b` 为首个测量位，`u>0` 为每单位位数，`L` 为测量长度，`E` 为外层上限。对已知非负长度，先检查 `b ≤ E` 和 `L ≤ floor((E-b)/u)`，再以受检算术计算 `e=b+u*L`。仅当 `e ≥ b` 且 `e-b` 可被 `u` 整除时才允许从区间反推编码长度。所得整数须满足活动位宽和全部约束。

类型化关系 `M(row,op,c,k,n)` 绑定分支、操作、线上码、逻辑数量及物理出现次数。每个准入输入必须得到唯一受支持结果。分别按位宽检查码值、按逻辑域检查数量、按条目合同检查物理目标。SIZE 作用于声明的值投影。接收过滤改变基数时另查该投影。仅恒等情形令三者相等。

令 `p` 为列表起点，`q_i` 为完成 `i` 个物理出现后的游标。令 `a` 为已认证的条目位数下界，`s` 为 `e` 内活动后缀的位数下界。对计数子项用受检算术保持下列事实。

```text
b ≤ p = q_0 ≤ q_i ≤ e ≤ E
0 ≤ i ≤ n
(n-i)*a + s ≤ e-q_i
i = kept_i + excluded_i
```

未绑定长度时使用继承上限保证安全。仅当列表在 Exact 策略下拥有全部剩余区域时，精确覆盖才要求 `q_n=e`。其他情况把 `q_n` 交给后续动作，按所属策略检查最终结果。最小下界无法定义终点。计数循环递减 `n-i`。耗尽循环每完成一项须严格递减 `e-q_i`。只有已声明的终端转换可在不生成条目时消费余量。失败尝试不计数。

**声明的接收上限。** 令 `H` 限制同一外层值内的逻辑投影，`r` 为其当前大小。当 `0≤r≤H` 时，最多再保留 `t=min(k,H-r)` 个逻辑值。由选定表示推导所需物理前缀。仅在接收合同允许截断时，才用该前缀作为不变量中的循环目标。原始目标保留为观察。终止跳过必须有独立检查过的终点，并对跳过跨度计费。不得据此放过不完整的必需前缀或计入未读条目。

<a id="placement-invariant"></a>
#### 4.4.4 有序段不变量 · 提案

以位为单位，s₀ 为锚点返回游标，e 为独立检查的所属终点。每个活动组 i 的宽度为 wᵢ，先要求 `0 ≤ wᵢ ≤ e−sᵢ`，再推进至 `sᵢ₊₁=sᵢ+wᵢ`。用互斥的字段掩码与显式备用位掩码划分区间。缺席组保持游标且不绑定值。对有限组归纳可得从 s₀ 至最后已知位的完整唯一归属。基础情形要求 s₀ 位于所属区域内。

设最终游标为 k。精确模式要求 k=e。授权忽略局部余量时，要求所有选中组成功完成、k 唯一且 [k,e) 计费检查通过。按[接收关系](#receive-policy)仅记录一次非空余量，不产生实例或值。从 e 继续。父层下一字段的边界保持不变。若 k 依赖猜测跳过量，则推导失败。Encode 在 k 结束，仅计量已发跨度。失败适用外层事务。

<a id="residual-split"></a>
#### 4.4.5 无前缀定步长列表与尾部余量 · 提案

全程使用同一单位。设 R 为受检剩余范围，w 为正步长，m 为非负计数，x 为非负末尾余量。将 `w·m+x=R` 与独立授权的计数、条目及余量约束求交。成功投影要求分界唯一。即使所属终点相同，计数不同也会改变导出的实例和计费区间。

计数与余量均无限制时，算术分界有 `floor(R/w)+1` 种。精确模式要求 x=0 且整除。独立计数可通过受检减法确定 x。显式规则 `0≤x<w` 能唯一选出商和余数。仅凭宽度无法推出此规则。无解则失败，多解阻断自动选择。依据充分时生成常量空间算术检查，不扫描备选解析。Encode 从已知计数出发，独立计量已发送字段。

### 4.5 Choice 与 Discriminator

<a id="choice-key"></a>

**RV-06 · NAS-R02/R03 · 提案。** 局部 CHOICE 选值分支或显式无值处置。入口 CHOICE 按 §4.12 选择类型化目标。选择器计算一个类型化键。一个物理字段可以只提供键的一部分。必须先由选中情况确定定界方式，再消费依赖它的长度或分支输入。标量是此合同中的单分量元组。

#### 4.5.1 键与决策

```text
SelectorSpec = (nonempty ordered components, cases, mode, onMissRow)
key = (eval(c1), …, eval(ck))
decision = (CaseId, optional BranchId, lengthForm, regionRule, ownership, disposition)
lengthForm = NoLength | Prefix(width, unit, origin) | Bound(reference)
```

每个分量声明值域、来源及可选投影。来源可以是类型化 StaticLoad 常量、`AvailableFact(FactId, InstancePath)`、`AtCursor(width)`、或有界共享区间视图。AtCursor 拥有独立前缀。事实、常量和视图均不推进游标。多个分量观察同一区间时复用一次取值。数值相同却含义不同的编码须把格式或命名空间纳入键。

在当前实例内按依赖顺序解析分量。Decode 只能使用已有事实，或地址与范围均不依赖本次决策的安全有界探测。Load 拒绝环和缺失的必需推导。执行时意外不可用的事实报 InvalidConditionState，不得选择回退。静态消息方向在两个操作中保持一致，不能由调用 Encode 或 Decode 来确定。

Unique 模式要求可达完整键上的谓词互斥。对同一字的两个掩码模式，若匹配值已按掩码归一化，则存在交集当且仅当 `((v1 XOR v2) AND m1 AND m2) = 0`。报告冲突前还要检查其他分量及值域限制。Priority 模式必须显式给出全序，取第一个为真的情况。扣除更早情况后检查有效域。不得从声明顺序推定优先级。

先唯一选行，再求值依赖该行的存在性、长度宽度或分支。所有消费者引用同一 CaseId。检查所选前缀或边界后再应用 regionRule。无 L、线上 L 为零、值为空是不同观察。无值动作没有 BranchId。只有**完整且未命中的键**才能使用 onMissRow。可绑定拒绝（UnknownWireDiscriminator）、显式有界保留或获准跳过（§4.7.1）。匹配歧义、已知行未支持、选中值畸形或资源失败都不得改选其他情况。

#### 4.5.2 共享区间

设 p 为区间所属节点的位位置，E 为当前排他终点，w 为宽度。先确认 p 位于区域内，再要求 `0 < w ≤ E − p`。位位置从首个线缆位起算。对按声明顺序组成的字 x，连续掩码 m 从最低位起偏移 s，投影为 `(x AND m) >> s`。提取或写入前检查宽度、偏移及范围。原始区间与归一化事实分开保留。

- **父级消费。** 父级推进一次至 p+w。分支通过保存的视图读取共享位，后续从 p+w 或另行声明的前缀之后开始。不得回退重读。
- **分支消费。** 父级探测不推进。选中分支从 p 开始，只认领一次该区间，从 p+w 继续。注册的跳过路径须自行持有区间。每条成功路径中归属于该区间的游标增量之和均为 w。
- **Encode。** 每个活动位只分配一个主写入者。键、值、常量和备用位的掩码两两互斥，并覆盖所属区间。用按位或合并经过检查的贡献，保留区间之外的位。观察者可以重叠但不能写入。由唯一所属节点提交组装区间。

#### 4.5.3 分方向一致性与失败

Encode 先固定元组中的静态分量。仅当逆映射唯一或声明规范发送键时，才可从选中的 oneof 推导可写分量。否则要求显式类型化键。检查所有给定字段和正向决策是否符合分支、编码宽度、实测范围与发送域。不得从分支反推方向。必选分支缺失、冲突或不可表示时拒绝，不发布输出。

Decode 返回选中分支及有界值、[单值行](#cu-contract)的固定结果，或显式绑定的无值处置。候选行只使用当前帧。每次读取、探测、比较和分配按 §7 检查。探测计工作量，新覆盖的线缆八位组只计一次。查找受有限情况表约束。失败时保留失败路径和位位置，恢复含掩码和事实的检查点，保留费用。只有获准的外层接收规则能在已确认终点恢复。

### 4.6 C4 可选结果与 Presence、Wire Condition 与 Semantic-only 适用性

对可选布局，C4 求值 **WirePresenceSpec**。它分别包含从源合同和当前值/消息推导的发送与接收谓词：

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
- 未命中时不消费子节点位。按 §4.7.1 排除的已识别区间仍消费线缆空间。两种情况下，可选单值字段若没有保留项都投影为 Absent。
- 不能仅因还有剩余字节就认为字段存在。

Protobuf optional 字段不自动等于线上 optional。Wire Presence 由声明的线上格式、Dispatch 和 wire-executable 条件决定。

标记为 SEMANTIC_ONLY 的源条件**不是** WirePresenceSpec。必须将其作为类型化 ProtocolApplicabilityMetadata 保留，包括表达式、Scope、Presence Relation、字段身份和规则身份。基础 Codec 不执行它。其 Scope 可以声明 encode 或 both；这只是更高层协议校验器的元数据，不是要求公共 Decode/Encode 提供 Context。尤其是 NAS Presence Relation 真值表属于协议语义元数据，基础结构 Codec 不应用该关系。

每个 wire-executable 接收侧依赖都必须声明内部推导来源：之前已解码字段、有界预读字段、外层边界/计数/终止符，或提交前完成的延迟校验。不允许显式调用上下文作为来源。缺少内部推导来源的 Wire 依赖必须由 Load 拒绝，不能留给调用方补充。SEMANTIC_ONLY 条件可以包含外部过程事实，但只保留、不执行。Wire 执行中的前向引用，只有在声明安全预读、影子值获取或提交前延迟校验，并精确规定 Region/所有权/Cursor 效果时才允许。否则 Load 必须拒绝 Plan。

<a id="basis"></a>
#### 4.6.1 结构精简与可观察动作 · 提案

**计数口径。** PlanNode 引入可独立组合的执行规则。类型化结果映射可用静态数据投影已选结果，公共帧可检查继承的上界。两者都不能自行选择其他计划、运行用户代码或重排动作。具有独立计费和失败点的观察即使不需要节点，仍须列入语义。按[§4.8](#six-layout)在相同方向声明、输入、预算与后继下比较 Load、Decode 和 Encode。新声明无需旧格式导入。

**C5 裁决。** 仅有必选分支的 C4 无法表达 Absent。空值分支会产生分支值，0/1 Repeat 会改变出现计费。在 §3.1 的公共 C4 签名中增加封闭的结果映射，复用已有无值行和公共条件求值器。本次调整了上轮固定签名的假设。保留公开值类型 Presence(A)，取消可执行 C5。

```text
ChoiceResult = Variant | Entry | Project(slot, valueRow, noValueRow)
guard(op, facts, object-or-wire) ⇓ Yes | No | fault
Yes → (valueRow, child, Present(childResult))
No  → (noValueRow, no BranchId, Absent)
```

Variant 和 Entry 沿用 §4.5 及 §4.12 的结果。Project 使用一个普通子项。Branch 列表仅存可执行目标。SelectorSpec 各行携带 CaseId，指向该子项或不带 BranchId。结果映射在 Load 解析，不自带求值器。互斥且完备的判定行共享同一个逻辑绑定。无值行没有子计划。No 必须来自声明守卫的确定结果，不能由未分类的未命中推断。允许将 §§4.5–4.6 许可的证据组成类型化布尔选择分量。保持短路顺序、有界预读、三值逻辑及延后断言原有阶段。布局所需的未决依赖不能延后到访问之后。Load 拒绝不可支持的守卫。运行时 Unknown 在选择前传播原依赖错误。

| 判定 | Decode | Encode |
|---|---|---|
| Yes | 在获准游标执行子项一次，暂存 Present，含零或空值。正文畸形即失败。 | 用发送谓词。执行子项前要求 Present。 |
| No | 暂存 Absent。无子项、子事实、写者、迭代及游标增量。 | 要求 Absent，不写子数据。显式零也拒绝。 |
| 故障 | 保留取证错误、规则、路径和位置。 | 不补默认值、不虚构键、不试执行子项。 |

两条路径都能读取的仅是该槽的存在状态。独立拥有的指示位仍由其所有者消费。即使判为 No，有界预读也保留费用。已识别但排除的出现仍由 C6 持有，消费后可投影为 Absent。不能从该槽反推出一个待发送的布尔位。带标签或普通备选项仍按 §4.5 保留真实键的所有权。纯语义条件不驱动选择。

直接守卫进入 C4 一次，实际谓词及引用各按发生次数计费。把已求得的布尔量映射到结果属于本次判定。没有额外查表、合成标签、空子项或 C5 进入费。真实键探测按 §7 计费。若预算仅够进入及一次简单谓词求值，额外探测会拒绝合法缺席。因此不能任意套用两行查表来替换 C5。

**C3 裁决。** 每次访问都使用公共包含检查。仅透传继承上界且没有独立动作的区域，在声明时无需节点。已有调度只有保留检查、成本及诊断身份才允许消除包装。主动 C3 推导和验证新终点，限制子项的全部动作，处理尾部并恢复外层后继。Encode 还负责测量、原点、前缀所有权和可表示性。把这段程序移到子边上仍然保留了等价的定界算子。

例如八位组前缀 L=1，后面共有正文和兄弟字段两个八位组，子项要求原子读取两个。仅检查父上界会允许读入兄弟字段。末尾才检查相等已经太迟，覆盖甚至外部调用可能已经发生。正确计划须在产生作用前按子边界拒绝。反过来，两字节 Exact 正文中子项仅读一个字节，即使父级能使用多出的字节，也必须在本区域尾部拒绝。仅有静态原点和长度无法处理这两种情况。

**C2 裁决。** 退出检查是显式、有序、可失败的验证阶段。只允许对指定投影执行封闭的类型化断言，包括 §§4.3.1–2 的有界折叠。仅准入有固定求值及计费规则的声明算子。引用及实际访问的元素按规定计费。禁止访问线缆、改变游标、独立调用计划、导出事实、自定义循环体、回调或控制先前分支。结果仅为通过或带见证的声明故障。只有外层接收策略可恢复特定映射的违规。空列表没有额外动作。

先完成子项及本层尾部，再按序检查，首错停止，全部通过才向父级暂时提交。若 C2 位于 C3 内，外层 C3 尾部在子项返回之后处理，两个所有者必须分开。把流式见证提前到后续畸形子项之前会改变首错，删除检查会接受非法组合，提交后才检查会泄漏导出。需要中途独立执行点的断言须用边界合法的显式局部序列表达，否则拒绝。不引入独立 Assert 或可编程钩子。

**组合检验。** 取结构 C3(C2(C4(可选 X), Y, 本层检查))。X 缺席时 Y 从原游标开始。Y 畸形先于所有本层检查失败。两个子项和 C2 尾部通过但检查拒绝时，不执行 C3 尾部。仅 C3 尾部失败时撤销两个暂存子项及其导出，保留已计费的检查。单子项 C2 只有在边界、事实、退出阶段和成本均保留时才可展平。单个使用点的简化不能推出一般构造可删。

**其余构造。** 在这些接口下，只有 C1 按主掩码访问本地标量或字节，写三位必须保留相邻五位。只有 C2 串联异构兄弟项并在有序退出时汇合事实。只有 C4 不试执行其他分支就选出唯一后继。只有 C6 支持由数据决定的物理尝试序列、序号空缺和递减终止。展开某个固定列表无法复现一般计数、序号及尝试计费。C10 保留[外部响应依赖](#minimal-core)。这些见证用于区分当前设计中的职责，不能据此推出任意语言的数量下界。

### 4.7 Repeat

RepeatSpec 必须且只能声明一种有限终止依据：
- FixedCount(n)；
- DerivedCount(expr, maximum)；
- RegionExhaustion(boundary, positiveProgress)；
- ExplicitTerminator(terminator, maximum, terminatorOwnership)。

声明 elementMinimumConsumption 与尾部策略。RegionExhaustion 只在精确终点成功。Strict 下非空短尾失败。只有 §4.7.1 的显式终止转换能消费经确认的残尾且不产生元素。FixedCount 和 DerivedCount 必须取得恰好 n 个完整物理元素。余量由父节点检查。ExplicitTerminator 把标记分配给 Repeat 或父节点，只能消费一次。

每轮迭代必须推进 Cursor、消耗一个有限计数，或严格减少其他显式良基度量。Marker 循环不能在无进展情况下成功。除非有限计数持续减少，否则拒绝空元素。

Decode 返回有序投影。即使投影后索引不连续，InstancePath 仍保留原物理索引。Encode 独立检查发送次数、长度和顺序。分配或迭代前检查物理上限和预算。

对剩余次数或区域归纳，证明终止与包含。完整物理项身份唯一，其数量等于保留项数加排除项数。另计尝试次数和终止残尾。

### 4.7.1 RV-05 · 出现序列与字段投影

**NAS-R01 · 提案 · RV-02/03/05/07。** C6 使用 `ResultBinding = OrderedList | Occurrences(slotMap, slotShape, outputOrder)`。两种形式均由 RepeatSpec 携带接收策略。普通列表和分派默认使用 Strict，拒绝超额单值、没有回退的未知键及非法残尾。要求恢复的 Profile 必须显式绑定策略。注册的不透明回退按声明保留数据。仅忽略一项不保证能够回放。

RepeatSpec 中的 C6 出现策略负责重数限制及已分类未知项的处置。C4 解析作用域键和别名。[参数闭包](#closure)将这些决定与槽投影分开。

<a id="receive-policy"></a>

在一个父实例内，令 W 为按线缆顺序完整分帧的出现序列。每项记录从零开始的物理索引 i、收到的键（如有）、已解析字段或未知标记、绝对区间 [s,e)、处置，以及适用时的保留值。无键列表使用元素槽。别名在计数前归并到同一字段。每个父实例重置计数，键空间相互独立。

- `rank(i,f) = 1 + count(j < i with field(j) = f)`。候选 First(N) 统计完整分帧的出现项，包括随后忽略的项。解值前判定名次。超额项执行 Skip，不覆盖旧值。首项被拒绝或忽略都不能让后项递补。Strict 按声明次数拒绝超额。
- `X[f] = [w.value for w in W if w.field = f and w.action = Keep]`，保持物理顺序。再按字段的单值、列表或存在性表示转换。只有 Keep 导出值和值事实。若条件读取可能被排除的值，必须先检查存在性。后续未命中不能清除已有 Keep。
- R 按顺序记录排除区间的源规则、路径、原因、可知的键和区间。必需保留信息单独计费，不隐含原始值。终止残尾没有元素索引，不抵扣元素数。K 包含所有已提交区间。

#### 局部转换 · NAS-R01

1. 在声明的元素起点 s，使用作用域内的定界规则和计费读取，独立于值能否接受来确定 e。检查算术及父区间、输入区间包含。即使值不符合语义长度约束，原始长度仍可能确定区间。禁止搜索看似合理的后续键。
2. 按绑定的优先序分类，先处理优先级更高的必选错误。Skip 不解析内容。其他项在 [s,e) 内暂存子结果。成功时 Keep 仅提交一次。若遇明确列举的局部语法事件，只回滚该子项的值、事实、嵌套计数、保留数据和游标，由所属节点记录 Skip。禁止捕获任意子错误。
3. 两种结果都只提交一次外层序号，并让父游标到达 e。跳过项要求 e > s。提交前预扣工作量、新覆盖的线缆区间及必需诊断。已读费用不退，同一物理八位组不重复计费。根成功前所有转换均为暂存。
4. 只有独立验证外层终点 E 的耗尽循环能绑定 FinishTail。当 s < E 且声明的残尾判据成立时，计费并记录 [s,E)，一次返回 E。不得越过 E 读取、虚构元素、补足计数或替代缺失的标记。这符合 Exact 的显式消费要求。
5. 无法定界且无已验证的终止规则、外框输入截断、溢出、未支持语义、依赖缺失、分派歧义、委托违约、预算耗尽及不变量破坏均向上传播。不返回部分消息。对局部分类后首个不可恢复的失败应用 §6.3。

**发送。** 每个可写字段只使用一个发送主键。校验给定顺序与发送字段一致，或使用声明的规范顺序。从实际发送值派生计数。超额或不一致的发送项必须拒绝。不发送仅解码项，也不从 R 回放跳过区间。字节恒等需要双向域兼容及显式无损合同。

<a id="count-domain"></a>

### 4.7.2 RV-05 · 分支相关 COUNT 与列表终点 · 提案

**范围。** 下列交集适用于直接计数。[映射计数](#extent-invariant)分别约束码值、逻辑数量、物理目标及投影 SIZE。迭代不变量作用于物理目标。

[选择键](#choice-key)的决策行绑定项计划或无列表、发送计数来源、闭区间及后继规则。计数属于当前实例。令 w 为无符号计数位宽，G 为全局区间，B 为分支区间（默认 G），S 为列表 SIZE 区间（缺省时不加限制）。

```text
D = [0, 2^w − 1] ∩ G ∩ B ∩ S
NoList ⇒ n = 0
Selected(items) ⇒ n = physicalCount(items)
```

常量来源还需与对应单点集求交。未给区间时继承父范围。显式 [0,0] 保持单点。选中的空列表可满足计数等式却不满足 D。缺失或错误分支不能当作选中的空列表。资源限制可阻止调用，但不改变 D。

**Decode。** 进入 C6 前检查收到的 n 是否属于 D。设 p₀ 为列表起点，R 为父区域排他终点，a 为有依据的最小项宽，t 为最小尾部宽度，均以位计。在第 i 轮入口对 0 ≤ i ≤ n 保持以下不变量。

```text
completed = i                 remaining = n − i
pᵢ = p₀ + Σ(j < i) widthⱼ
p₀ ≤ pᵢ ≤ R                  (n − i)·a + t ≤ R − pᵢ
```

当 i < n 时，下一子项最远到 `R − t − (n−i−1)·a`。使用受检运算。机器乘法前用减法和除法检查可容纳性。a=0 时仅靠尾部边界和递减的有限计数。该上界保护后继项，不能确定当前项的精确终点。每个变长项仍需自身的确定性分帧规则。每轮成功提交一个物理项。禁止延长循环补足被忽略项。

i=n 时返回 pₙ，不探测后继。后继规则必须唯一解释 [pₙ,R) 并按声明策略消费完毕。若另有精确列表终点，则必须等于 pₙ。只有父上界时不要求 pₙ=R。失败按 §4.7.1 恢复所属检查点。保留首个失败位置与已耗预算。

**Encode。** 独立确定活动分支。统计发送项数，检查 D 和可观察的计数断言，再计量各项及尾部。发布前检查每次窄化转换及完整父长度等式。无存在性信息的隐式标量不能证明调用者提供了断言。常量零不得静默丢弃给定项。

<a id="six-layout"></a>
### 4.8 不含 C7 的组合 · 提案

**适用域。** 逐可达操作、方向及守卫取值，要求活动区域 [b,e) 内存在唯一有限线缆顺序。各主区间始于前项返回游标。经过的每一位有显式所有者或已声明的接收处置。条件仅依赖可用事实、类型化输入、当前有界选择器或已取得视图。局部终点及停止条件有独立依据。必需路径无法证明时 Load 拒绝，包括循环依赖、任意跳转、余量歧义及写冲突。静态偏移可断言推导游标，不能移动游标。

| 构造 | 承接的职责 |
|---|---|
| C1 Primitive | 取得或发出接下来的类型化位。常量和备用位拥有声明区间。已保存的有界视图只读。 |
| C2 Sequence | 将排他终点和可见事实传给下一子项。合并互斥写入并按序执行退出检查。变长子项终点提供原锚点。 |
| C3 BoundedRegion | 建立受检局部上界，应用声明的退出策略。外层上界无法解决内部分界歧义。 |
| C4 Choice | 选择唯一分支。按 §4.5.2 使用唯一推进者及共享投影。仅互斥分支可复用同一物理范围。 |
| C4 可选结果 | 访问前判定存在性。缺席返回原游标。单独保留显式零值。 |
| C6 Repeat | 达到选定计数或已验停止条件后返回。保留物理索引和逐实例作用域。证明进展或上界递减。 |

**位域所有权。** 仅按所需求值顺序展开。在 w 位组内，含备用位的主掩码必须划分整个组。检查点与声明一致时可用独立 C1 顺序处理子字段。若要求整组原子取得，则使用一次类型化取得、已有共享视图和发送时的一次受检组装。禁止隐式多字段原语、额外跳转或隐藏的二次取值。无法表达指定投影或原子性时排除该组。例如输入仅四位时，若 4+4 拆分会对首个半字节计费或导出结果，就不能替代原子八位读取。

**观察量。** 对相同输入、路径、上界、上下文及预算，比较分方向独立规格与候选调度。匹配带存在性的值、区间所有者、保留与丢弃范围、终点、输出及未触及邻位。失败时匹配首个诊断、阶段、规则、路径、维度及可定义的位置。成功和失败均核对累计及峰值用量、覆盖和发布。内部节点身份不充当字段身份。

**调度。** 五个结构构造名称本身不能规定错误、计费和回滚。对优化前的新计划规范调度应用[第 6 节](#fault-contract)及[第 7 节](#charge-contract)。按实际节点进入、转移、求值和尝试计费，不收历史分段费用。融合实现须保留所有可观察检查和扣费边界，包括数据访问前拒付。仅总成本相等不充分。改变首读顺序或对同一共享八位组重复收取物理费用都可能改变首错。等价性主张不含旧分派预算。

**归纳。** 在各子项边界关联已消费前缀、游标、可用事实、物理覆盖、暂存输出、检查点、待决诊断和计费。C1 在掩码内扩展前缀。C2 串联关系。C3 缩小并恢复边界。C4 判定保持选定路径。C6 按递减度量重复归纳步。失败时冻结诊断，逐层撤销可逆子提交。保留已耗工作、先前覆盖及达到的峰值。按规定释放存活状态。失败调用不发布前缀。证明依赖其他子合同，含适用的消息边、C1 字节序列、C10 委托及 C4 入口选择。

<a id="minimal-core"></a>
### 4.9 消息调用边 · 原 C8 Nested

**裁决 · 提案。** 采用 C1–C4、C6 加 C10。最小性限于下列接口。固定含 [C4 结果绑定](#basis)的五类结构合同，允许有限类型数据、普通子调用、已有资源账本及事务。参数不能运行程序、发起外部操作或自带控制循环。即使藏在辅助函数中，新增可观察动作仍须计入。对每个准入的后继和初始预算比较两个方向。无需读取旧 Schema 或复现旧节点成本。

PlanNode 的子位置可以引用不可变定义。每条消息值边携带已检查的 MessageId、字段或入口身份、导入导出清单和结果类型。Load 拒绝未解析、循环或类型不符的边。调用时预留存活帧，按使用点和物理出现坐标扩展 InstancePath，打开检查点。新事实环境只引入声明的事实。在继承上界 E 或更窄的 C3 边界下，从 p 执行选定根。边不能脱离调用点独立执行。

成功时返回 §4.4.2 的唯一 q，暂存带 MessageId 的值和允许导出的事实，恢复父作用域和上界，释放帧，在 q 继续。由指定所有者检查精确消费。若自定界子项后还有一个字节，直接返回 E 会吞掉兄弟字段。失败时先冻结内部路径与错误再展开。根提交前仍可撤销成功子项。共享定义不共享每次调用的事实。内联须保留同样的动作和存活深度。

### 4.10 C1 字节序列 · 原 C9 OpaqueBytes

除 §4.2 固定宽度标量外，PrimitiveSpec 允许字节序列，参数为已校验的八位组长度 n、对齐规则和保留策略。先确认 p 位于区域内且 0 ≤ n ≤ floor((E−p)/8)，再计算 q=p+8n。按 §§6–7 处理长度和对齐。取余量必须有已确认的所有者终点并独占该段。Decode 按策略返回 [p,q) 内有序八位组。Encode 要求恰有 n 个输入八位组且各写一次。全程不做端序转换、标量强转、内部有效性检查或外部调用。

Preserve 要求逐字节重放，含前导零。对外可见性与重放权分开。保留视图必须有有效的不可变生命周期，否则复制并计费。授权丢弃只记录覆盖和处置，不虚构值或承诺重放。缺少必需的重放数据时 Encode 拒绝。允许 n=0 时，存在的空值与缺席仍不同，耗尽循环不能据此取得进展。把 00 02 转成整数 2 或将丢弃投影为空值都会丢失观察。

### 4.11 C10 Delegate · 保留外部动作

Load 绑定接口、Profile 与版本、操作、值类型、原始数据保留、精确范围、错误映射和资源合同。缺失必需绑定时在执行前拒绝。Load 不调用外部 Codec。选中后 Decode 只传已检查的切片，Encode 传类型化输入及有界私有输出。调用前预留子预算。检查结果类型、精确消费或产出及用量有效性。合同规定的测量须独立计费并复用证据。禁止隐式二次调用、重试或退回原样字节。

映射子错误时携带路径和已核验的位置。少消费却报成功、用量无效或类型错误均违反合同。可信用量只对账一次，释放预留和存活状态，失败仍保留已耗工作与峰值。用量不可核实时停止，按 §7.3 保留全部预留并标明为上界。排除无法限额或产生不可逆可见副作用的接口。只有纯调用或受事务暂存的作用才能满足祖先回滚。核心证明以接口保证为前提，不能据此认证外部实现。

**区分反例。** 固定同一声明、键、字节 02 和充足预算。允许两种解释的接口在一个环境中可返回类型化值 A 并耗费一个工作单位，在另一环境返回 B 并耗费两个单位。也可由其中一个绑定返回已映射的拒绝。对五类本地构造做结构归纳，同样的可见数据产生相同轨迹，无法观察外部实际响应。用回调注入响应仍引入了交接。值关系完全本地且封闭时按本地规则编译。无外部调用的 Profile 只需五类结构构造。

<a id="v1-active"></a>
### 必需、选中与执行的依赖（澄清提案）

构造计划前，按版本、操作和使用位置计算[支持闭包](#support-domain)。当前样本未选中的子项，仍可能被其他可行输入或调用方要求。Load 核验所有必需接口。检查绑定不调用委托。即使当前样本绕过接口，必需接口未解析也禁止发布。只有证明边不可达，或显式授权在该处终止，才可移除该位置的依赖。仍须全局检查源完整性。

执行时只进入选中的子项。缺失分支不触发子项读取、分配、预留或委托调用。判定本身仍按合同计费。显式终止在决策点报告 Unsupported，不能跨过未知正文。保留更早的错误，撤销暂存状态，保留已耗用量，不发布部分结果。Encode 在测量前也要区分这些情形。有界跳过需要独立终点和明确的恢复语义。终止本身不提供这两个条件。

计数码、完整物理项、保留值、逻辑贡献分别解释。经授权的丢弃会推进物理边界，保留项数可以为零。线缆非空只检查线缆域。保留项数下界需要独立合同。零宽缺失分支不能完成一次按区域耗尽的循环。零宽计数项要求显式允许空项且有限计数严格递减。

### 4.12 C4 入口选择 · 原 C11 Dispatch

有限注册表编译为 C4 的 SelectorSpec 和类型化分支边。ProfilePlan 中的 DispatchTable 保留为不可变索引数据。Load 按使用点和操作证明有效行唯一，含别名与前缀规则。入口查询使用 Unique 模式。拒绝重叠、目标未解析或后继不确定。依赖键可分阶段组合 C4。执行时仅获取所需证据且各取一次，含绑定所需的方向。短前缀在取证阶段失败。只有完整未命中键可进入声明的未命中规则。显式注册的有界回退算命中。已知但排除的目标与选中后正文畸形分别报错。

冻结行、来源、入口或局部 IE 身份、各选择位所有者和后继。把允许的剩余区域和事实交给该边，返回后仅续行一次。预读不推进，只有指定所有者消费或写出。Encode 在写键前求解下文的 SendKeys。仅保留局部分支标签会丢失入口身份，还可能选择错误尾部。无需独立分派器、顺序试解或新增公共 API。

<a id="row-semantics"></a>

#### 4.12.1 公共关系与独立执行 · RV-06/07 · 提案

固定版本及绑定 u，其中含入口、所属路径、阶段、静态事实与操作。R 为适用于 u 的有限源行集。行 r 具有稳定身份、类型化键谓词 P、目标及分帧、归属、处置元数据。动态键 k 仅在依赖全部成功后有定义。x 表示解码候选输出或编码输入值。

```text
M(u,k) = { r ∈ R | P(r,u,k) }
Allowed(u,k,x) ⇔ ∃ r ∈ M(u,k), accepts(r,x)
SendKeys(u,x) = { k | ∃ r ∈ M(u,k), choose(u,k) = Value(r.id)
                       and accepts(r,x) and writable(u,k,x) }
```

`accepts` 检查目标归属与行的值约束。`writable` 检查静态分量、可表示性及全部输入证据。`Allowed` 描述载荷及引用均存在时的关系。先应用[独立缺失规则](language-design.zh-CN.md#object-sets)。这些表达式只涉及值，不读取游标。

- **解码。** 键完整后，`choose` 采用唯一行或该位置声明的未命中策略。输入截断、证据不可用、已知目标不支持和已选消息体非法有不同失败路径，均非未命中。显式无值动作独立于 `Allowed`。任何依赖宽度或读取之前固定同一行。仅所属边推进。
- **编码。** `SendKeys` 为空则拒绝。多键时须补足类型化证据，或在语义等价别名中采用声明的规范选择。重新核对正向决策。规范化不得抹去有意义的差异。禁止依赖映射迭代顺序。
- **唯一性。** 本子集要求有效行互斥。导入已有 C4 优先级规则时，先按 §4.5.1 扣除更高优先级的域，再证明保留声明的优先行为。无序对象集不提供优先级。可达行有歧义即拒绝准入，即使试解消息体可以区分也不例外。

局部 C4 按结果绑定发布分支或投影槽状态。入口 C4 绑定新目标及其后续执行。共享索引要求键域和适用行相同。替换执行器还须按 §16 证明入口身份、结果、游标、位归属、诊断、成本和回退均相同。

## 5. 独立协议规格

### 5.1 Encode 规格

`EncSpec(P,S,C,X,B)` 成立，当且仅当：
1. X 对 S 类型正确，并满足线上发送侧值约束；
2. 线上合同要求的必需/禁止字段及 oneof 条件成立；
3. 标量、枚举、长度、计数和 Discriminator 值均被允许；
4. B 满足协议规定的字段顺序、Bit/Byte 解释、保留位和边界；
5. 派生长度和计数与发出内容一致。适配器断言按 [§4.4.1](#value-bridge) 检查。
6. B 符合 SourceContract 的规范线上格式语义；
7. 若 Profile 要求规范化输出，则满足 Canonicalization 规则。

EncSpec 是关系，不一定是函数：协议可能允许同一值有多种字节编码。若实现选择一种规范编码，则 `CanonEnc(P,S,C,X,B)` 是 EncSpec 的独立子关系。

### 5.2 Decode 规格

`DecSpec(P,S,C,B,X,K,R)` 成立，当且仅当：
1. B 是有界线上数据，且声明了相关输入 Region；
2. 线上结构符合接收侧 Wire 规则，包括 Dispatch 和 wire-executable 布局条件；
3. X 按 §4.7.1 保留有效字段的类型、FieldId、oneof 选择、重复顺序和物理 InstancePath。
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

在显式可接受域和预算充足条件下的完备性：

```
WireValueAdmissible(P,S,C,X) ∧ BudgetSufficientEnc(...)
 → ∃B,Qused. ExecEnc(...) ∧ EncSpec(...)

WireAdmissible(P,S,C,B) ∧ BudgetSufficientDec(...)
 → ∃X,K,R,Qused. ExecDec(...) ∧ DecSpec(...)
```

固定支持范围、良构计划及内部派生环境。按[§16.3](#execution-adequacy)逐输入要求完备性。即使下一次预扣失败，拒绝安全性、终止性、帧完整性及预算上界仍成立。

## 6. 拒绝与错误语义

### 6.1 错误代数

至少包含以下类型错误：
- InvalidSource / ContradictoryOption；
- Load 的 `UnsupportedRequiredConstruct` 与声明终止分支的 `Unsupported`，阶段可区分。
- UnresolvedReference / AmbiguousReference；
- UnresolvableDeclaredDependency；
- InvalidStructuredValue / MissingRequiredField；
- UnknownWireDiscriminator / AmbiguousWireDispatch / ExcessOccurrence / InvalidRemainder / MandatoryInformationError / ConditionalInformationError
- TruncatedInput / OutOfRegion / TrailingInput；
- InvalidLength / InvalidCount / ArithmeticOverflow；
- InvalidConditionState；
- ResourceExhausted(resourceKind)；
- InternalInvariantViolation。

记录阶段（Load、Encode、Decode 或 Delegate）、类别、稳定源或节点身份、带索引路径及有定义时的绝对位位置。耗尽时记录失败的资源维度。位置描述失败事件，不提交游标。定理前提下 InternalInvariantViolation 不可达。

<a id="fault-contract"></a>

### 6.2 必须接受域与必须拒绝域

每个方向定义：
- A(u) 表示执行预算充分时必须成功的输入。
- R(u) 表示任何预算下都不得成功的输入。
- U(u) 记录支持缺口。在已加载入口内，`U_cut` 是预算充分时首个终止判定命中声明排除项的调用集合。它属于 R，与畸形输入拒绝互斥。必须在该判定返回 `Unsupported`。不得据此推断后缀是否合法。

A 与 R 互斥。保留入口的常规执行域扣除 `U_cut`，仍包括协议错误和规定恢复。省略的入口与操作组合没有可调用计划。若已支持的分发器识别出该组合，必须在入口返回 `Unsupported`。未知判别值按自身规则处理。无法解析的必需线缆事实阻断 Load。不得由调用方 Context 补充。单独的 SEMANTIC_ONLY 元数据不构成排除。

**NAS-R08 · RV-02 · 拒绝合同提案。** 固定良构调用、输入 u、计划、方向、版本化计费顺序及选择策略。根据独立源合同分类 u。Load 以源为输入，使用源校验顺序。在输入范围及策略不变的前提下改变有限非负预算 Q。

采用不因资源截断的参考调度，直到成功或首个终止判定 f。令 `Need(u,j)` 为截至事件 j 的[准入需求](#charge-contract)逐维最大值，包含预留。计入确定 f 的检查，排除后续工作。接受输入计入最终提交。以 `Need(u,f) ≤ Q` 定义 `BudgetToFirstFault(u,Q)`，类似地将 `BudgetSufficient(u,Q)` 定义至成功。两者必须在观察任何实现结果之前推导。

```text
∀u,Q. A(u) ∧ BudgetSufficient(u,Q) → Success(allowed observation)
∀u,Q. R(u) → ¬Success
∀u,Q. R(u) ∧ BudgetToFirstFault(u,Q) → Failure(required observation at f)
j = min { i in schedule(u) ∣ Need(u,i) ≰ Q }
j exists → Failure(ResourceExhausted, firstDeficientDimension(j), site(j))
```

两域内对每个 u,Q，恰在集合非空时应用最后一条。较晚的协议违规不能取代已拒绝的预扣。较晚的预算不足也不能掩盖已经确定的终止错误。获授权的局部恢复是外层路径上的计费步骤。必须拒绝针对完成这类处置后的外层结果。能力缺口不能触发恢复。

### 6.3 错误优先级与原子性

**RV-02 · 候选可观察顺序。** 按准入调度执行至终止判定。Load 按校验阶段及阶段内源顺序推进。遵循依赖顺序，同序按稳定源身份裁决。Load 失败后不得执行。接收延迟诊断在规定裁决点按绑定优先级、物理位置和稳定规则身份比较待决协议错误。每个已准入步骤按下列顺序处理。

1. 检查依赖及算术。地址构造前拒绝溢出。检查已知长度、计数的取值域。
2. 检查包含关系。读取超出输入报 `TruncatedInput`。越过更紧的内部上界报 `OutOfRegion`，即便后面还有输入。同时越过时取较紧者，同界报截断。位置取首个被排除的位。
3. 接触数据前预扣下一操作的费用。拒绝时在操作起点报 `ResourceExhausted`。只有读取成功后才能检查所获值。若检查单独计费，该项预扣也须成功。依次执行选中子项、尾部检查和退出断言。不得为了选择错误检查未选分支。

值域或长度域错误指向字段起点。多余数据指向首个未消费位。没有线缆位置的静态错误只报告源身份。执行时缺少事实报 `InvalidConditionState`。引擎不变量破坏不能用于描述畸形输入。

对 §4.7.1，使用接收宽度和可用范围进行定界检查。构造子地址前用减法判断是否符合终止残尾条件。值特有的限制只对选中的内容生效。将每个可恢复事件绑定到源规则及所属帧。Strict 的次数超限报 ExcessOccurrence，首错指向超额项起点。区域已完整取得但内部残尾不合法时报 InvalidRemainder，指向残尾起点。若更高优先级的协议错误可能较晚才发现，需暂存诊断并安排有界检查。预扣失败或边界不安全时立即停止检查。不得根据未读字节推定错误。

**失败原子性。** 回退前固定选定诊断。恢复失败帧的游标、区域、事实、索引、值和保留标记、暂存字节及所有权掩码。子项提交仍可被祖先撤销。只有已分类的恢复才能从已验证的外层边界继续。终止失败回退至调用入口，不发布计划、结构结果、保留载荷、线缆字节或已提交终点。无论公共接口是否展示轨迹，都须保留诊断及记账证据。

在受保护效果前为有界错误存储及撤销成本预留资源。即使首次预扣即失败，也有固定且无需分配的失败路径。终止判定后回退不能要求新预扣或替换原因。可选诊断排版不参与判定。接收裁决尚未完成时必需的诊断分配属于正常计费事件。

## 7. 资源与终止语义

<a id="charge-contract"></a>

### 7.1 预算向量

必须区分配置 Limits、实际累计 Usage、峰值 HighWater，以及调用方提供的输入/输出范围。不能把输入长度（范围）与已读取 Octet 数（消耗）混为一谈，也不能把配置最大值与实际用量混淆。

以下八个维度按列出顺序裁决同次预扣的多项失败。阶段未用的维度保持零。
- descriptor_bytes_scanned：Load 累计用量/限制；
- input_octets_consumed：Decode 累计用量，受输入范围约束；
- output_octets_written：Encode 累计用量，受输出限制约束；
- max_nesting_depth：峰值深度；
- repeat_instances：累计实例数；
- evaluation_steps：累计求值步数；
- cumulative_allocated_bytes：累计分配字节；
- peak_live_bytes：峰值存活字节。

LoadLimits、DecodeLimits 和 EncodeLimits 可分别展示同一组六个累计维度及两个峰值维度的阶段视图。范围是独立事实。输入不足属于定界问题。已有字节的读取额度不足属于资源问题。

### 7.2 组合

六个累计维度按受检增量相加。输入和输出仅计本次调用中各自方向首次覆盖的物理字节。预读后再读同一字节分别计工作量，输入字节只计一次。回退保留覆盖记录。重试重新计工作量。

对峰值维度（最大嵌套深度、峰值存活字节），组合使用并发存活需求的最大值；顺序兄弟节点的峰值不能相加，但父状态与活动子节点状态必须同时计入。

输入/输出范围是调用方提供的边界，不是用量计数器。被委托子节点获得显式子预算；父子记账必须精确对账，不能重复计算或漏算。

### 7.3 构造器成本

每个构造器都必须定义固定进入/分派成本、适用时的逐字段/Bit/Byte 成本、Repeat 每轮成本、子节点组合规则、超限前的前置检查，以及明确的 ResourceExhausted 结果。

数值系数是 Profile/Runtime 成本模型参数。单位和单调性由合同固定；具体值必须校准并版本化。形式化正确性只能证明实际用量符合声明的记账模型，不能证明墙钟时间估算精确。

**RV-02 · 候选计费事件。** 节点进入、谓词或引用求值、键探测、退出比较各计一步。C1 标量按处理位数计步，C2 计子项转移，C3 计边界推导，C4 计实际选择探测或守卫求值，C6 每次尝试计一个实例，各消息调用计存活帧，C1 字节序列按复制字节计步，C10 计一次交接及对账后的子用量。多个节点观察同一动作时只对该动作计一次。

**NAS-R08 · 原子预扣。** 每个调度动作先形成完整需求，再扣费。累计维度 i 采用 `usedᵢ + heldᵢ + deltaᵢ`。峰值采用 `max(highᵢ, liveᵢ + heldᵢ + deltaᵢ)`。live 表示当前深度或存活字节。委托预留只计一次。用受检减法与上限比较。纳入所有预留，包括受保护的清理。线缆表达式的算术溢出仍按 §6.3 独立处理。

- 拒绝时按 §7.1 选择首个失败维度。本动作的全部增量、读写、分配和覆盖变化均不生效。保留此前成功的扣费。比较本身由外层步骤或固定入口检查覆盖。
- 准入后在产生效果前提交扣费。释放仅降低当前占用。出错保留累计费用和已达峰值。预留在释放或转成用量之前占用额度。转换不得重复计费。
- C10 以预留限制子调用。成功或失败均只结算一次已报告用量，子项峰值计入父级占用。释放未用额度。若无法核账，在交接处终止，保守计入全部预留并标明上界。不得将推算峰值报告为实测值。

### 7.4 进展与终止

定义执行配置上的良基度量，例如：

`μ(config) = (remainingPlanDepth, remainingFiniteCount, remainingRegionBits, remainingWorkFuel)`

每次递归转换都必须按相关字典序严格减少 μ，或消耗有限显式计数。Marker 驱动的重复必须每次成功消耗正数 Bit，或减少其他有限度量。零宽迭代要求独立递减的有限计数，并显式允许空元素。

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

这是 Sequence、BoundedRegion、消息边 和 Delegate 可复用的核心组合引理。

### 8.3 通用 Plan 正确性定理

对每个准入的有限计划、良构调用及预算 Q，证明终止、成功健全性、拒绝安全性、帧保持、失败原子性及逐维记账。按 [§6.2](#fault-contract) 推出有条件的成功完备性和精确诊断。即使预算不足以分类输入，预扣被拒也必须给出自身规定的失败。

通过对 D 做结构归纳证明，使用局部构造器定理和组合引理。Repeat 和 Delegate 需要额外的良基/接口前提。

这就是“不需要逐消息证明”的定理。它针对支持语言中的任意有限 Plan，而不是已知消息名称列表。

## 9. T0–T8 定理陈述与依赖顺序

### T0 — Source 到 Plan 的保持性

T0-Sound 和 T0-Complete 即 §2.5 的定理。T0-Reject 证明未知必需选项和不支持源构造采用 fail-closed 处理。

依赖：源模型、类型化自定义选项、Descriptor 提取桥接、PlanWF、MeaningSource、MeaningPlan。

### T1 — 良构性与支持范围

证明每个成功 Load 结果都是 PlanWF；每个接受的 Plan 节点均属于 ProfileOK；不支持或矛盾的必需节点会被拒绝；没有语义元数据被静默丢弃。

依赖：T0、静态构造器校验、Scope/引用/条件良构性。

### T2 — Primitive 操作

证明有界 Octet 操作、坐标转换、Bit/Byte 顺序、带检查的读写、精确 Cursor 移动、溢出安全和相邻位保持。

依赖：§1 定义域和 Primitive。

### T3 — 布局组合

证明 Sequence、BoundedRegion、消息边、Repeat 保持局部语义、Frame、边界、所有权和进展。

依赖：T2、构造器局部定理、Region 代数、进展度量。

### T4 — 规则语义

证明类型化条件求值的确定性、可用性和 Scope、方向相关 Presence、长度/计数派生、引用解析，以及未知输入的 fail-closed 处理。

依赖：类型化值和引擎派生的执行事实环境、T1、表达式求值器。

### T5 — Decode

证明 Decode 健全性、在 WireAdmissible 上的完备性、精确消耗、保留行为和必须拒绝行为。

依赖：T0–T4、独立 DecSpec 和 RejectSpec。

### T6 — Encode

证明 Encode 健全性、在 WireValueAdmissible 上的完备性、字段/Bit 所有权、派生长度/计数一致性和线缆级必须拒绝行为。

依赖：T0–T4、独立 EncSpec 和 RejectSpec。

### T7 — 条件往返/规范化

在兼容的规范化值域上推导值往返；只在规范线上表示域上推导线上往返。若协议允许多种线上编码，则证明语义等价。

分别比较规范化可写内容及必需观察值。省略断言与提交相符断言可以产生相同字节。Decode 无法还原调用方的断言历史。

依赖：T5、T6、显式规范化和 Canonicalization 关系。

### T8 — Rust 精化

对固定 Rust 版本模拟 Load 和每条准入的 Encode/Decode 路径。保持规定的结果、失败阶段、类别、资源维度、规则、路径及有定义的位置。逐出口关联恢复后的检查点、未发布状态、已耗用量、峰值及未结预留。对每个预算证明安全性与终止性。

依赖：T0–T7、Rust 表示关系、选定的验证方法和 TCB。

### 依赖图

```
标准 + DescriptorSet
       |
      T0
       |
      T1
       |
   +---+---+
   |       |
  T2      T4
   |       |
   +---+---+
       |
      T3
       |
   +---+---+
   |       |
  T5      T6
   |       |
   +---+---+
       |
      T7
       |
      T8
```

基础定义固定后，T2 和 T4 可以并行。T3 依赖二者。构造器语义稳定后，T5/T6 是独立的方向性结果，可以并行证明。T7 只有在二者成立后才能推导。T8 绑定精确 Rust 路径，不能从仅 Lean 的结果推断。

## 10. 无需逐消息证明的规则与一致性流程

对于只使用已证明构造器的新消息 M：
1. 固定其规范协议条款和版本；
2. 加入该消息的 DescriptorSet/自定义选项实例及来源；
3. 执行生成的 SourceWF/ProfileOK 检查；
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
3. 入口 C4 能否保持注册表与后继观察；
4. 有序区间 覆盖/空洞以及同时活动分支的所有权规则；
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
- [ ] Load 健全性、完备性和拒绝是分离且非空泛的。
- [ ] 真实 DescriptorSet 提取和自定义选项保持性位于证明链中。
- [ ] CoreSyntax 最小、有限、类型化，且构造器语义完整。
- [ ] 每个构造器都有 Encode、Decode、Cursor/Region、失败、资源、进展和组合规则。
- [ ] Encode/Decode 规格在显式可接受域上独立定义。
- [ ] 必须接受域和必须拒绝域不相交，且都有见证。
- [ ] 错误优先级和原子性明确。
- [ ] 核验六个累计量、两个峰值、预留结算及独立的输入输出范围。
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

前文定义了三个语义层。它们必须保持独立，否则 Load 保持性和解释器正确性可能退化为循环论证。

### 16.1 源指称语义

定义 `MeaningSource(P,S)` 为语义记录：

```
SourceMeaning(P,S) = {
  sendWire : C × X × B → Prop,
  receiveWire : C × B × X × K × R → Prop,
  semanticMetadata : TypedSemanticOnlyMetadata(S),
  rejectLoad : S × Fault → Prop,
  rejectWireSend : C × X × Fault → Prop,
  rejectWireReceive : C × B × Fault → Prop,
  resourceBound : C × InputShape × ResourceBound → Prop
}
```

`Fault` 描述[§6.2](#fault-contract)规定的终止诊断及其许可精化。预扣失败有独立的操作观察。`ResourceBound` 记录 [§7.1](#charge-contract) 的八个上界，包括六个累计量和两个峰值。输入输出范围另计。

这些字段是关系，不是可执行回调。它们由规范条款和已接受的类型化选项推导。记号 C × X × B → Prop 表示关系签名，不表示由实现计算 Boolean 的全函数。

### 16.2 Plan 指称语义

通过 §3–§4 规范化构造器的结构指称，定义：
- PlanEnc(P,D,C,X,B)
- PlanDec(P,D,C,B,X,K,R)
- PlanReject(P,D,C,input,error)
- PlanResource(P,D,C,input,usage)

MeaningPlan(P,D) 包含 Wire Send/Receive、Load/Send/Receive Reject 和 Resource 关系，以及保真保留的类型化 semantic-only 元数据。执行关系递归定义于有限 Wire Plan 语法和 wire-executable 条件语义。Semantic-only 元数据通过独立的无损映射保留，不会转换为可执行 Plan 节点。MeaningPlan 不能通过调用 Rust Interpreter、Go 实现或操作性 Exec 关系来定义。

必须区分：
- MeaningSource：协议/源合同允许什么；
- MeaningPlan：规范化通用语言意味着什么；
- ExecEnc/ExecDec：抽象解释器如何执行 Plan；
- RustRun：具体 Rust 程序实际做什么。

<a id="execution-adequacy"></a>

### 16.3 操作执行与输入完备性

固定 P,D,C 和声明的确定性选择及计费策略。令 `Allowed(d,u)` 为方向 d、输入 u 的指称结果集。PlanEnc 的元素为 B，PlanDec 的元素为三元组 (X,K,R)。有规范化要求时使用指定的规范子关系。`Run(d,u,Q,o)` 通过 §4 转移及 §§6–7 将调用关联到终止观察 o。其成功投影为 §5.3 的 ExecEnc 和 ExecDec。不得用从规格中挑选结果的方式定义 Run。

```text
∀d,u,Q. ∃!o. Run(d,u,Q,o)
∀d,u,Q,o. Run(d,u,Q,o) → UsageOK(usage(o),Q)
∀d,u,Q,o,y. Run(d,u,Q,o) ∧ success(o,y) → y ∈ Allowed(d,u)
∀d,u,Q. Allowed(d,u) ≠ ∅ ∧ BudgetSufficient(u,Q)
         → ∃o,y. Run(d,u,Q,o) ∧ success(o,y) ∧ y ∈ Allowed(d,u)
```

这些判断限于已准入并分类的域。第一行要求终止观察唯一，包括失败。另依 §7.4 排除发散轨迹。末行按输入量化，不要求逐一生成所有许可结果。若允许两种不同编码，策略总是发送第一种，源和计划关系仍保留两种。除非绑定明确要求另一种规范形式，否则一个成功结果即可。始终失败的执行违反完备性。

T0 依 §16.4 保持完整源关系与计划关系相等。T5/T6 要求上述判断及所有失败上的 [§6.2](#fault-contract)。若可选的非确定解释器声称每个许可结果均可达，须另证反向包含并逐结果给出成本。V1 不假设这种满射性，Rust 也不继承这一要求。T8 模拟选定的执行，含已计费前缀及回退。

### 16.4 精确可观察等价

`ObsEq(MeaningSource(P,S), MeaningPlan(P,D))` 表示在相同 Profile 和合同版本下，以下各项全部成立。Encode/Decode 等价只针对线上格式语义；基础 Codec 不执行协议适用性条件。

**Encode 等价：**

`∀C,X,B. SourceWireEnc(P,S,C,X,B) ↔ PlanEnc(P,D,C,X,B)`

**Decode 等价：**

`∀C,B,X,K,R. SourceWireDec(P,S,C,B,X,K,R) ↔ PlanDec(P,D,C,B,X,K,R)`

**Semantic-only 元数据保留：** S 中每条 SEMANTIC_ONLY 规则及 Binding 都必须在 D 中保留相同的稳定规则/字段身份、类型化表达式、Scope、Presence Relation 和规范引用。保留不代表执行该条件，也不代表已经完成协议符合性校验。

对每个拒绝输入保持规定诊断、索引路径、位置及失败效果。前缀预算充分时比较至终止判定。预算更低时按独立计费调度比较首次预扣被拒。协议只给抽象类别时固定其精化。SEMANTIC_ONLY 适用性不在比较范围内。

**资源等价：** Plan 可以使用保守实现预算，但不得削弱协议/Profile 的硬限制。若源层无法定义精确资源等价，T0 必须明确改为精化不等式：

`PlanUsageBound(P,D,input) ≤ DeclaredProfileLimit(P,S,input)`

必须固定不等式方向和单位。若不显式排除范围，就不能从 ObsEq 中省略资源主张。

<a id="quant-observation"></a>
#### 16.4.1 成本比较可以否定什么 · 提案

固定成本版本及初始预算。观察包括首次拒付动作及此前成功扣费。若存在一个预算允许一侧完成却拒绝其替换方案，就能否定全预算等价。即使总量相同，若两侧在不同故障边界扣费，仍不足以证明等价。对单一标量预算，若各增量非负且充足预算时的需求为 a 和 b，则每个满足 min(a,b) ≤ q < max(a,b) 的整数 q 都能区分完成和耗尽。此处完成也包括到达规定的拒绝。区间不统计两侧都拒付时的差异。

[两套构造词汇的计量](../generic-codec/grammar-coverage.zh-CN.md#measurement)比较示例调度，明确投影掉了部分作用。简化轨迹一致不能证明 §16.4。完整细化以选定的新方向源语义及成本合同为准，无需兼容旧 Schema 或旧预算。

<a id="budget-contract"></a>
#### 16.4.2 计划必须保持哪一种预算 · 提案

区分**语言选型**和**计划替换**。固定 Profile、操作与成本版本。在特化前按 §7 的分方向源规则产生有序逻辑请求。每次请求标识源位置、动态出现实例、阶段、所有者、完整增量及失败位置。规则只使用当时可得的事实。单价与顺序不能从优化后的 Plan 反推。只有绑定明确版本后才能主张精确预算等价。

六类候选保留 §7.3 的进入与转移计费。到达可选子项时，即使缺席，也计一次 C2 转移与一次 C4 进入。实际判定只计一次。缺席不消费正文。前置形态检查拒绝后，不到达后续槽位。消息调用边保留帧与事务义务，取消独立 C8 进入。这些是逻辑费用。实现额外查表不能改变合同，其物理工作仍须有界。

同版本要求每个可达前缀都满足 §16.4，包括留给兄弟项的预算。预扣失败时保持被拒请求、首个不足维度、此前扣费、回退与发布结果。禁止部分生效或退还已用费用。仅允许无可观察效果、无独立资源需求的有限内部步骤静默插入。保守上界只能支持安全性，不能证明替换等价。

跨版本分别报告资源充足时的分方向协议行为和预算兼容性。即使线缆语言不变，改变缺席费用也需要新的成本裁决。不得暗中提高调用方限额、越过错误再检查或在后续路径补偿。见[调度裁决](../generic-codec/grammar-coverage.zh-CN.md#budget-choice)与[证明方案](../../verification/formal/formal-verification.zh-CN.md#budget-proof)。

<a id="schedule-contract"></a>
#### 16.4.3 物理调度的精化 · 提案

[逻辑顺序](#budget-contract)由源规则与成本版本决定。物理块是若干逻辑位置的有界实现。分派指进入处理器。处理器边界与缓存命中都不产生新的逻辑事件。实现自身的工作与存储仍须单独限定。

固定操作。按下一源位置和出现实例、阶段、待定决策、游标和上界、可见事实、暂存效果、检查点及 §7 账本关联源状态和调度状态。压缩表示须明确到这些状态的投影。逐个可达前缀检查以下条件。

1. 静默转移保持投影，不访问输入或委托，并递减有限的内部上界。不得在声明的计费合同之外分配资源或暴露后续结果。
2. 下一可观察转移须匹配相同的前置或定界错误，或在相同位置请求相同向量。拒付时保留此前已准入的扣费。准入后按 §6.3 的顺序比较实际效果和常规错误。后继状态仍须关联。
3. 对每种准入的后续执行，匹配返回和回退。比较字段存在性、所属区间、值或字节、释放、已保留费用、首错与发布。不得因共享一个物理入口而同时提交两次观察。

例如，两个判定可以复用已验证的形态。前一正文失败时，不得暴露后一存在位。若第二个判定需要前一正文拥有的字节，提前联合查表违反第 1 项。此时保留独立取证阶段。见[准入](compilation-design.zh-CN.md#ld-schedule)与[模拟](../../verification/formal/formal-verification.zh-CN.md#schedule-proof)。

<a id="storage-contract"></a>
#### 16.4.4 定义共享与出现实例隔离 · 提案

逻辑节点定义可执行规则。物理头定位其实现。字段槽位在所属结构内绑定声明。使用边提供调用位置特有的绑定。动态出现实例还包括调用路径和物理序号。物理头数量可以改变，逻辑位置仍然保留。

令 U 按准入边及绑定，将不可变表展开为带类型的有序出现实例。U 只用于推理。Load 不据此枚举重复次数或分配整棵树。紧凑计划必须能通过 U 恢复所需源位置、类型、导入、出口和处置，并在各方向满足[调度关系](#schedule-contract)。

- 字面量块无权解析字段、选择目标或读取帧。发布前在类型化绑定中解析所有位置特有的标识。
- 外框不同时，若差异都由显式操作数表达，且模板对每个准入绑定都正确，可以共享正文模板。共享**已绑定**正文还须确认实际判定相同，包括支持域、委托、错误和计费行为。否则拆分。
- 内联叶子通过所有者与槽位保留逻辑身份。仍经原守卫和检查点到达。保持类型、位归属、预扣、错误位置和后续执行。独立可达的子入口或后续执行需要自己的表示。
- 可变游标、出现序号、结果、检查点和账本单元不得放入共享表。两个使用点共享存储，不能据此合并访问、扣费或校验。

子项若使用调用方的在先长度，就不能保留首次调用的终点。每次调用重新导入。调用方无法提供时，拒绝该必需绑定准入。见[加载](compilation-design.zh-CN.md#ld-storage)与[证明义务](../../verification/formal/formal-verification.zh-CN.md#storage-proof)。

<a id="residual-contract"></a>
#### 16.4.5 规则绑定后保留的工作 · 提案

绑定固定 Profile、操作、使用路径和静态导入。剩余工作依赖调用事实。去除源包装、确定操作数和证明检查冗余是三项独立裁决。

对每个准入绑定 b 与可达前缀 p，令 D(b,p) 包含该前缀的所有允许后续执行，包括资源失败和入口允许传入的畸形数据。只有在整个 D(b,p) 上结果相同，才能取常量。删除动作还要求跳过该动作后观察相同。对每个前缀应用[调度合同](#schedule-contract)，包括拒绝扣费的位置。已知位宽仍须动态检查边界。已知为真的谓词仍可能计费或在导入时失败。这些事件保留在原位。空域需要独立的不可达证明。

有限关系 A(k,s) 表示完整键 k 与目标状态 s 是否满足**一条规则**。令 q 为谓词，t 为目标存在性。必要条件要求 t 蕴含 q。充分条件要求 q 蕴含 t。双向条件同时要求两者。对各绑定取合取，保留声明的选择域。可以有多个允许状态。未知与已确认缺席不同。替换完整检查要求输入已就绪，并可恢复有序失败和计费行为。提前选择消费分支还须独立证明每个可达的部分输入都能唯一选择或有明确回退。Encode 还需有依据的逆映射或显式给定的键。

适用性数据移出执行路径后，仍保留身份、查询和支持状态。不得用它提供结构事实。见[加载](compilation-design.zh-CN.md#ld-residual)和[证明义务](../../verification/formal/formal-verification.zh-CN.md#residual-proof)。

<a id="availability-contract"></a>
#### 16.4.6 谓词何时可控制消费 · 提案

生产者在具体实例的逻辑检查点发布类型化事实。消费者由目标绑定、操作和决策点确定。分开处理谓词、声明的存在关系和选择线缆动作的权限。[§16.4.5](#residual-contract) 的完整关系用于对照。仅有该关系不会在基础 Codec 中启用断言。

事实可用要求在**到达本次取值的每条路径上**，生产者都已完成，且位于同一存活实例或经显式导入。生产者必须在适用守卫下支配取值点。结果须保留至使用时。若预读的边界和地址独立于本次决策，可经受检预读发布事实。先读取后续字段再用它证明自身应被读取会形成循环。已知缺席可回答存在性测试，不能提供标量零。未决依赖为 Unknown。必需决策传播原失败或 InvalidConditionState/UnavailableDependency。不得因此选择未命中行。

按声明顺序按需读取操作数。提议采用严格次序，ALL 遇 No 停止，ANY 遇 Yes 停止，NOT 保留 Unknown。已请求的操作数返回 Unknown 时立即停止。不得为消解它而提前读取后续值。因此子项存在性守卫可保护子值读取。完整赋值表不能擅自替代此顺序。

多个目标保留有序决策向量。只有证明所有可达前缀上各项相等且失败与成本效果一致，或公共守卫后仍有已验证的第二级选择，才可合并。复用规则 ID 不能提供该证明。分支选定后的附加约束不自动获得选择权限。见[加载过程](compilation-design.zh-CN.md#ld-availability)。

<a id="cycles-contract"></a>
#### 16.4.7 决策的独立证据 · 提案

依赖边从消费者指向所需事实。前向引用比较源位置。只有当前动作必须取得尚未发布的事实时，才会发生等待。外框观察、处置后的有效存在、选定值、测量长度与最终一致性分别建模。对后续字段的存在测试可以约束完整值，无须控制读取。

固定操作、调用实例、检查点与守卫。为环内首个候选动作提供证据。证据只能在当前边界内从已提交事实或独立输入取得。其生产过程不能经过待授权动作。对观察前缀与证据相同的任意两个准入补全，下一授权动作必须一致。范围、扣费点和失败出口也要一致。逐步重复此检查。长度可以授权切片，切片含义仍可能未定。两个源含义对应相同字节时，须声明投影或限制合法域。

在指定检查点保留原关系及其权限。将检查移过可观察失败点需要另行论证。关系变化时须更新 Schema 版本并独立证明符合性。[加载分析](compilation-design.zh-CN.md#ld-cycles)检查候选调度。

<a id="presence-contract"></a>
#### 16.4.8 分方向的存在性关系 · 提案

固定活动出现位置、操作和检查点。Q 表示已决谓词。P 在发送时表示输入存在，在接收时表示有效存在。A 表示父路径条件。仅在 A 成立时计算局部关系。跳过子项不能在声明范围外发布缺席事实。原始观测、已选空集合、被忽略项和未决导入分别表示。

充分关系排除 (Q,P)=(1,0)。必要关系排除 (0,1)。等价关系排除两者。仅共享谓词。每个排除格都需要该操作及其效果的依据。在 Q 下许可不能推出任何一个排除格。建议不构成硬约束。标志选择正文时，在活动路径上检查 P=标志。独立校验被禁止的标志值。正文谓词为假无法证明父项合法。

带标签项先确认帧并定界。经识别、顺序、重复和语法策略后发布有效值。无更具体规则时，可选项不产生存在性诊断。条件项分别声明要求存在的静态触发器 R 和禁止存在的触发器 F。缺失为 R 且非 P。意外出现为 F 且 P。触发器须互斥或有明确优先契约。不可用 R 的补集生成 F。未知不授权任何判定。在声明的检查点解决，或走声明的不可用路径。在最小获准边界应用处置策略。诊断与过程选择的动作分别可观测。

设 h 遍历与相同结构事实 x 兼容的适用过程状态。依赖状态的许可投影到结构层后，取各 h 下许可形状的并集。存在兼容见证的形状不能排除。只有各状态均有依据时才能施加全称义务。更强的状态检查留在公共调用之外。该抽象不授权补造字段或猜测选择器。

存在性决定本身不消耗输入。声明的逻辑检查仅计费一次，失败也计费。只有终点已证时才能提交有界跳过。否则遵守现有首错和回滚规则。该规则不增加前瞻读取或可见的部分输出。[加载](compilation-design.zh-CN.md#ld-presence) · [证明](../../verification/formal/formal-verification.zh-CN.md#presence-proof)

<a id="joint-contract"></a>
#### 16.4.9 父契约下的可达性 · 提案

使用位置固定入口、操作、方向、父路径和元素作用域。D 为该位置的允许状态域。A 表示获准进入父项。R 合取选择器、测量、计数、取值及分方向约束。P 表示目标存在性。R 只求值已激活操作数。定义 W(b) = {s ∈ D | A(s) ∧ R(s) ∧ P(s) = b}。进入重复项需要实际存在的元素。父项缺席不能提供零值正文。

两个 W 均有成员时保留决策。完整域中仅一个为空时，可按位置特化。两者均为空时先查 D ∩ A。祖先未激活与激活契约矛盾应分别记录。覆盖不完整时标记边界并保留通用路径。过近似集合为空可以证明排除。抽样见证需能扩展到具体域，才可证明协议可达。

分别维护结构成员资格、发送合法性和接收处置。发送禁止的值仍可能有有界接收动作。静态查询不移动游标，也不扣调用预算。[联合验证](../../verification/formal/formal-verification.zh-CN.md#joint-proof)

<a id="extent-contract"></a>
#### 16.4.10 长度可行性与授权归还 · 提案

固定操作与入口。D 为允许输入状态，H 为已经获授权的观测。S 按声明单位记录 D 下实际占用的长度集合。对 H 中的观测 h，K(h) 收集与之相容的下一个子项终点。S 非空只说明模型内存在赋值。直接归还需要唯一且有依据的切点，并要求所有相容状态的归还前效果一致。若授权再读，则先细化 h。没有任何动作获得依据时，该位置仍不支持准入。

独立连续子项的集合两两相加。备选分支对选中情况取并集。列表按已解出的计数重复元素关系。子项共享选择器时先按选择器联接，直接独立相加只能给出上近似。打包字段对整个存储单元只计一次。父级求和包含外层头。除非契约另有规定，前缀自身不计入其测量范围。

总长 5 的区域包含宽度 2 和 3 的子项，可能有两种顺序。两者长度集合相同。已授权的内部前缀可以区分顺序。仅凭长度测试不能越过区域前瞻。见[验证方案](../../verification/formal/formal-verification.zh-CN.md#extent-proof)。

<a id="rebuild-contract"></a>
#### 16.4.11 展开后的等价性 · 提案

令 D 为保留声明，V 为展开版本，K 为执行合同。K 固定方向、允许导入的证据、逻辑事件、费用、冲突顺序、恢复及提交。X(V,D) 部分展开成带稳定来源的有序类型化关系。要求绑定唯一，且每个可观察位置均有完整映射。比较加载成功域，也比较非法加载输入的拒绝、原因及来源。

固定 K，按当前所有者、边界、已选分支、逻辑续行、暂存值、游标、预算与诊断关联状态。双向匹配每个可观察转移。内部转移必须终止且无可观察效果。对每个输入与初始预算，比较首个失败请求、已扣费前缀、恢复范围、终值或错误和发布结果。子项成功返回时量化所有允许的续行。展开记录相等使确定性降低过程得到相同输入。不同降低过程之间的行为等价仍需上述模拟。见 [RB-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rebuild-proof)。

<a id="syntax-contract"></a>
#### 16.4.12 书写形式等价 · 提案

对完整类型化键 k，令 A(k) 为允许的成员集，缺席作为独立可能性。只有在相同父级与方向下对每个 k 允许相同成员时，组件关系与有限查表才能互换。确定性选择要求结果唯一，空行另有处置。保留排除、未知、忽略与待定结果。编码比较完整逆关系。若同一成员有多个编码，单凭选中的类型无法决定发送码。

令 G 表示已知守卫，P 表示目标存在。充分关系只排除 G 真而 P 缺席，必要关系只排除 P 存在而 G 假。不得将不可用操作数代入假值。已知组合相等后，仍需验证取证、效果顺序、恢复及诊断，才能应用[重建合同](#rebuild-contract)。见 [SY-P1–P6](../../verification/formal/formal-verification.zh-CN.md#syntax-proof)。

<a id="inherit-contract"></a>
#### 16.4.13 使用位置继承 · 提案

令 D 为可选类型默认值，S 为位置声明，T 为类型硬约束域，C 为载体可表示集合，P 为外层授权。各端点优先采用已给定的 S，否则在合格时采用 D。必需端点未解析则准入失败。记录选中来源。令所得声明区间为 I。受支持位置的有效长度属于 I ∩ T ∩ C ∩ P。交集只给出必要过滤，无法裁决格式冲突，也无法证明区间内每种长度均可达。

对每个受支持调用位置，将展开结果与其自身显式参照比较。要求字段身份、依赖来源的守卫、边界与续行相同。同一类型在不同位置的允许区间可以不相交。局部特化可收紧默认值而不影响其他调用者。即使类型名不变，修改默认值仍使依赖它的展开结果失效。依照[重建合同](#rebuild-contract)将关系扩展到首错、扣费前缀与回滚。

<a id="surface-contract"></a>
#### 16.4.14 声明写法等价性 · 提案

对带版本的语法 s，令 N_s 将受检声明映射到有类型的部分参数表，或返回诊断。表中区分缺省、显式零、假值与显式取消。令 H 保留宿主模块、类型、字段身份、存在性、分组、保留项及顺序。令 R 在相同 Profile 与策略版本下解析默认值和引用。按稳定字段身份比较 H 与 R(N_s)。另外检查来源。扩展原始字节、文件位置和生成的辅助类型可以不同。

对合法输入，要求绑定、剩余义务及冲突相同。对拒绝输入，要求发布前可映射到相同原因和归属。编译器可提前拒绝加载阶段才会暴露的错误。单独测试这种对应关系。如果描述符解码已丢弃重复项，仅凭描述符无法区分两份来源。此类保证需要源码证据。执行等价仍须[分方向模拟](../../verification/formal/formal-verification.zh-CN.md#surface-proof)。

<a id="bit-contract"></a>
#### 16.4.15 静态位布局关系 · 提案

在同一基点比较显式及推导记录。对每个字段及活动分支，要求载体身份、授权谓词、有序位下标、读写掩码、值映射、固定位策略和事件归属相同。仅位宽相同或掩码并集相同均不充分。交换相邻标志可同时保持这两项，却交换了值。源码存在性独立于有效相等关系保留。

给定载体 x、掩码 M 和对齐值 v，写入在载体宽度内得到 (x AND NOT M) OR (v AND M)。不相交掩码上的写入可交换。检查、错误及扣费顺序仍须单独保持。掩码重叠时，要求活动写入者互斥，或提供独立论证的别名合同。较短的活动父边界缩小授权，不改变槽位分配。见 [BT-P1–P6](../../verification/formal/formal-verification.zh-CN.md#bit-proof)。

<a id="scalar-contract"></a>
#### 16.4.16 消除标量简写 · 提案

固定版本、已解析注册表、使用路径与方向。逐字段比较规范化后的身份、宿主存在性、有效角色、带单位值谓词、有序线缆区间与掩码、选择器、守卫、边界、委托、恢复和有序扣费点。另存来源归属。只对[已准入输入](compilation-design.zh-CN.md#ld-scalar)定义简写消除。

对带谓词 g 的推导 C，在每个准入方向上局部满足条件为 `present ⇔ g`。O 不提供这种等式。保持独立的外框与接收规则。操作数不可用时保留原依赖或失败出口，不得代入假。紧排可选 Boolean 区分缺席与存在的零，保持槽位固定。

目标是对每个输入和初始预算保持可观察轨迹相等。比较有序尝试、消费、值或输出字节、剩余资源、首错路径及偏移、发布或回滚。声明等价后仍须证明组合与运行时精化。见 [SC-P1–P6](../../verification/formal/formal-verification.zh-CN.md#scalar-proof)。

<a id="rel-contract"></a>
#### 16.4.17 规则关联等价 · 提案

固定封闭注册表、源版本、方向与出现路径。令 J 为从有类型字段使用位置及规则类别到规则的部分关联，T 为从有效选择器和活动谓词到成员及其载荷类型的部分关系。准入要求支持域内结果唯一。比较 J 时包含未定义项及有序规则内容。比较 T 时区分兜底、未匹配和证据未就绪。

在[准入](compilation-design.zh-CN.md#ld-rel)前提下，要求 J、T 相等，边界、掩码、测量基点、重复、存在性和事件调度一致。Decode 须选择相同的授权范围与动作。Encode 须独立核对给定的分支、键和测量范围。按需保留未知原始键。成功和失败都适用[有序轨迹相等](#scalar-contract)。仅凭载荷类型相同无法识别成员。见 [RL-P1–P6](../../verification/formal/formal-verification.zh-CN.md#rel-proof)。

<a id="field-contract"></a>
#### 16.4.18 字段默认展开的保守性 · 提案

固定版本、方向、守卫、使用路径和父区。令 E 为[加载展开](compilation-design.zh-CN.md#field-load)。E 的结果包含宿主身份、值域规则及就绪性、值来源（含缺失）、重数、有效大小域和单位、位置、边界、别名、选择码及既有[关联](#rel-contract)。将文档出处保留在独立的诊断映射中。对类型允许域 A 与位置约束 B，活动域为 A ∩ B。位置覆盖只能替换约定的默认参数。不得放宽硬约束或把未知边界升级为可执行边界。

若每个可达位置 E 相等，且子计划、顺序、失败优先级与扣费点相等，则要求在任意相同预算下分别满足 DecSpec(V) = DecSpec(W) 与 EncSpec(V) = EncSpec(W)。解码观察值、存在性、消费终点及处置。编码观察给定输入的接受域和输出位串。两者均比较首错、路径、剩余资源和失败后的可见状态。通过源映射比较对应位置。源文本偏移可变。元数据一致只验证部分前提。

<a id="keys-contract"></a>
#### 16.4.19 规则键替换的可观察等价 · 提案

固定支持域、版本、方向和出现路径。令 R 为从原始 ID 到规则正文及就绪状态的映射。令 N 将有效符号映射到原始 ID。对每个引用 k，要求 R(N(k)) 与原引用选择同一行，包含完整目标和边界。未绑定不等于绑定未就绪。来源不随键自动改变。角色、守卫、列表约束、位置、别名、外层跨度及方向仍进入[字段投影](#field-contract)。

若各位置投影与组合顺序相等，且子计划保持状态关系，则分别要求每个输入前缀上的 Decode 及每个给定结构上的 Encode 同步。逐步比较授权范围、值或输出位串、终点、处置、首错与预算。失败时保留各自规定的可见状态。反例为两个目录共享编号但对应不同规则，即便位宽相同也不能共享其求值结果。

<a id="rg-contract"></a>
#### 16.4.20 引用闭包与激活域 · 提案

令 `J(r)` 为行的有序、带角色引用，`P(r)` 为类型发布集合。固定版本、导入、使用位置、支持域和预算。要求重建前后的原始标识、正文、状态、`J(r)` 和 `P(r)` 相同。字段与规则是多对多关系。仅对声明为单值的角色验证唯一性。相同端点不允许合并两次执行。

令 `A` 表示已到达并激活列表，`n` 表示该区域的项数。先判父级和指示位。未激活时不求值 SIZE，仍检查非法残留。激活后检查 `lo ≤ n ≤ hi`、计数映射、分界与进展。存在且为空须有父级或指示位见证。缺席和清除不能互相编码。

[迁移等价性](../../verification/formal/formal-verification.zh-CN.md#rg-proof)保留旧域。协议修订必须单列新增可接受输入及预期结果。在其余共同域比较值、字节、余量、失败前缀、错误顺序、预算和提交状态。

<a id="rp-contract"></a>
#### 16.4.21 激活、保留与局部失败 · 提案

固定方向、父区、选择证据、外部合同和预算。令 `n` 为实际项数，`k` 为保留项数。成功解码满足 `0 ≤ k ≤ n`。若清除由原始空序列触发，则要求父级已出现且 `n = 0`。仅有 `k = 0` 不足以触发清除。编码按发送域检查输入项数。接收忽略不放宽发送域。

仅当两份计划在当前路径的选择、边界及成本均相同，且替换的子项从未被读取或执行时，才可主张未选路径替换保持观察。提前拒绝改为进入局部路径会改变支持域和诊断。应独立记录这些差异，不得并入迁移等价结论。

<a id="cu-contract"></a>
#### 16.4.22 已选择且无载荷 · CU · 提案

本节细化 [§4.5](#choice-key) 的 Variant 结果。设 k 为当前实例的完整键，r 为唯一选中行，p 为选择头之后的游标。对已声明的单值行，固定投影为 `(r.CaseId, ())`。它产生一个逻辑值，无子计划、无 BranchId，载荷结束于 p。保留原始键。缺失可选项、未就绪、空字节串和接收丢弃都不产生该投影。未就绪沿用依赖错误。

| 情形 | Decode | Encode |
|---|---|---|
| 显式空成员 | 设置该成员存在位 | 要求该成员已选中。允许仅在逆映射唯一或指定发送规范键时推导键 |
| 键已独立保留 | 记录行，载荷槽未设置 | 要求键的独立证据和未设置的槽。拒绝冲突、额外载荷或无证据的默认零 |
| 接收解释或丢弃 | 按行解释原始键，或回退获准范围的暂存值并移至已核准终点 | 独立检查发送域。拒绝仅接收的键 |

先完成头部所有权、边界与选择检查。单值行仍计选择、值投影及已覆盖头部的逻辑费用。无载荷读写和外部调用。固定长度非零且没有授权尾部时拒绝。后缀与丢弃由区域所有者收费。失败沿用 §7 的诊断顺序和回滚。保真声明要求原始键可恢复。若接收丢弃信息，只能对声明的观察等价类作结论。禁止把全部被忽略的列表重发成清空请求。

<a id="jr-contract"></a>
#### 16.4.23 联合可达性 · JR · 提案

固定使用位置 s、消息方向 d、操作 o 和实例 i。令 A 表示祖先存在、分支激活且列表下标有效。B 表示共享位片一致、长度可表示、计数和区域边界成立。N 只在接收时按显式规则解释原始键 k。行 r 的条件为 G。

`Reach(r,s,d,o) ⇔ ∃ i,k,value. A ∧ B ∧ G(r,s,d,o,N(k),value)`

量词域限于当前支持域。未激活时不读取键。激活后要求唯一行或明确的未命中动作。候选表中的命中只满足部分合取项。缺少过程前提时保留未知。矛盾必须给出冲突约束。可达见证需包含一致的父链、线缆和实际消耗。

编码先检查发送域和反向键证据。解码保留原始键与解释。仅在无忽略、无归一化且证据完整的保真域要求字节往返。其他情形分别验证有效值与处置。忽略和失败均不得提交部分子值。

<a id="ot-contract"></a>
#### 16.4.24 开放类型与处置 · OT · 提案

固定[联合选择](#jr-contract)的活动实例。以 D 表示该对象集内可表示的键域，K 表示已定义键，R 表示保留键，X 表示明确禁止或需专门处理的其他键。先消解重叠。开放分支的候选域至多为 `D ∖ (K ∪ R ∪ X)`。已定义但当前不支持的键仍在 K 中。按显式合同返回能力诊断或执行指定接收动作。

设 p 为项起点，e 是由可信头部及父区域独立确定的项末端。仅在 `p < e ≤ parentEnd` 且有对应授权时允许跳过该项。成功跳过后游标为 e，有效值中无此项，保留原始诊断。没有 e 时上报给拥有独立边界的区域。禁止通过试解后继内容确定 e。

保留键不得降为单值行。发送拒绝且不提交输出。接收按角色选择处置。若处置范围为整个可选区域，撤销该区域内已暂存的所有成员。保留兄弟项和已计成本。相同输入下，声明迁移需保持完整观察。处置修订应单列受影响的输入集合。

<a id="oc-contract"></a>
#### 16.4.25 对象行的观察等价 · OC · 提案

设 `resolve(scope,key)` 返回唯一对象行或明确处置。先证边界，再应用动作。局部忽略保留已消耗字节、原始计数、重复记录与预算。撤回该项的有效值。无法定界时向拥有边界的祖先报告。不得从后继字节猜测同步点。

兼容迁移比较类型、值、存在性、消耗、输出与结构化错误。接收修订另证规范化幂等和兄弟隔离。只有有效值满足发送前置条件时才要求规范重编码。详见[证明义务](../../verification/formal/formal-verification.zh-CN.md#oc-proof)。

<a id="ub-contract"></a>
#### 16.4.26 限定关联与有效末尾 · UB · 提案

令 `E` 为当前实例已验证的上界。只有在当前路径没有后续耗字节的步骤时，才可将剩余区间全部交给列表。若有独立边界 `B ≤ E`，循环只消耗到 `B`。零次迭代也必须完成逻辑块。后继按自身守卫执行一次。校验条目数量与定界是两个独立义务。见[证明方案](../../verification/formal/formal-verification.zh-CN.md#ub-proof)。

<a id="pe-contract"></a>
#### 16.4.27 单次消费与接收投影 · PE · 提案

给定已证实的区间 `[p,E)`，未启用的步骤是恒等映射。启用的载体以 `p` 为局部原点。读完全部切片后只推进一次。变量步骤返回已验证的末端 `q`。下一操作从 `q` 开始。子区域不得消费其后继的字节。空操作沿有穷控制边前进。重复体每轮必须推进或严格递减有界度量。

令 `R` 为结构解码值，`P(R)` 为接收处置后的值。先验证跳过范围，再执行处置。计费覆盖实际扫描和跳过的字节。忽略项不占保留名额时需有条文依据。只对共同的规范发送域要求值往返。不可从有损投影恢复原始字节。见[验证义务](../../verification/formal/formal-verification.zh-CN.md#pe-proof)。

<a id="es-contract"></a>
#### 16.4.28 生成程序的观察等价 · ES · 提案

设 `D` 为已解析声明，`A` 为协议事实，`C(D,A)` 为生成的程序。参考语义直接解释类型。用[区域合同](#pe-contract)组合子解释。只在证据充分的路径上要求两种解释对相同输入、方向和预算具有相同观察。

读取观察包含结构值、分支、存在性、剩余后缀和资源消耗。写入观察包含测量值、输出字节和资源消耗。失败观察包含错误类别、首错源、偏移及无部分提交。可对生成符号做双射重命名。省略宽度仅在独立证据给出同一宽度时可归一。不得折叠不同作用域、接收处置或错误。

若一段输入存在两种合法局部分割，必须引入独立分界证据或将路径标记为不支持。最短、最长或首次成功均不能证明唯一性。见[验证方案](../../verification/formal/formal-verification.zh-CN.md#es-proof)。

### 16.5 可接受域与拒绝域

定义：

```
WireValueAdmissible(P,S,C,X) := ∃B. SourceWireEnc(P,S,C,X,B)
WireAdmissible(P,S,C,B) := ∃X,K,R. SourceWireDec(P,S,C,B,X,K,R)
```

独立于成功关系定义 `MustRejectEnc(P,S,C,X,e)` 和 `MustRejectDec(P,S,C,B,e)`。任何预算下都禁止成功。预算覆盖 §6.2 判定前缀时要求 e 或其声明的精化。

必须满足：

```
WireValueAdmissible(P,S,C,X) → ¬∃e. MustRejectEnc(P,S,C,X,e)
WireAdmissible(P,S,C,B) → ¬∃e. MustRejectDec(P,S,C,B,e)
```

若规范有意允许重叠解释，SourceContract 必须定义可从线上数据推导的确定性判别字段，或明确的协议适配规则，使解释域互斥。V1 不通过调用方 Context 或 Selector 消解线上歧义。若输入在声明的编码规则下无法唯一确定解释，Decode 必须以歧义错误拒绝，不能由实现自行猜测。

对于既不在可接受域、也不在必须拒绝域的输入，Profile 必须明确标为 unsupported、unspecified 或超出定理范围。不得静默视为可接受。

### 16.6 完整证明链

数学正确性由三个独立桥接组成：

```
SourceContract S
  | T0：Load + 源/Plan 保持
  v
规范化 Plan D
  | T2–T4：构造器指称与组合
  v
MeaningPlan(P,D)
  | Interpreter 健全性/完备性
  v
ExecEnc / ExecDec
  | T8：Rust 模拟/精化
  v
Rust 可观察结果
```

同时，协议充分性证明：

`MeaningPlan(P,D) ≈ MeaningSource(P,S)`

MeaningSource 再独立关联规范协议条款。

因此 T5/T6 必须明确拆成两个子主张：
1. **Plan 充分性：** 从 S 加载的 PlanEnc/PlanDec 与独立源/协议关系一致；
2. 解释器充分性要求 §16.3 的健全性与逐输入完备性，以及所有预算下 §§6–7 的失败和记账规律。

这样可以避免仅因执行器和 Oracle 共用从实现推导的定义，就声称定理已被“证明”。

### 16.7 必须分开的定理族

定理台账至少区分：

| 定理族 | 数学陈述 | 不得混淆为 |
|---|---|---|
| 源语义 | MeaningSource 遵循规范条款和已接受选项 | Descriptor 解析器输出 |
| Load 保持 | 源语义等于规范 Plan 语义 | 结构字段名复制 |
| 构造器指称 | 每个 CoreSyntax 节点都有 PlanEnc/PlanDec 含义 | 仅声明归纳构造器 |
| 组合 | 父 Plan 指称是子指称的合法组合 | 没有 Plan 映射的列表拼接引理 |
| Interpreter 正确性 | Exec 模拟 Plan 指称 | Rust 源码精化 |
| 协议充分性 | 具体 NAS/PFCP Descriptor 映射到支持 Profile | 每条消息都证明整个引擎 |
| Rust 精化 | 具体 Rust 观察模拟 Exec | 差分测试或 Kani 有界检查 |

## 17. 本次修订的数学自审

本次修订补齐了此前隐含的若干区分，但尚未通过设计门禁。仍有以下重要问题：

1. **指称定义需要最终 Lean 编码。** 数学层已分离关系；独立评审必须检查 Lean 定义不是彼此别名，也不是从实现输出派生。
2. **源语义需要落实到条款。** 通用定义与协议无关。NAS Profile 必须展示真实规范条款和类型化选项如何实例化它们，且不增加逐消息引擎分支。
3. **Protobuf 子集仍未关闭。** 当前值代数只是候选；map、group、extension、unknown field、proto2/proto3 presence、开放枚举、浮点/十进制处理都需要明确接受/拒绝决策。
4. **布局依赖 Profile。** 证明覆盖和重叠分支互斥。拒绝无归属空洞与同时写入。
5. **错误优先级仍为提案。** 冻结前须逐适用 Profile 和 API 核对 §6.3、同时超限的优先级及延迟接收裁决。
6. **资源单位已说明，但系数未定。** 只有单位和扣费策略版本化后，形式化成本模型才能证明记账一致性；它不能证明墙钟性能目标。
7. **Delegate 仅有条件地可组合。** 通用定理必须声明被委托 Codec 的假设，不能声称未经验证的 Delegate 正确。
8. **Rust 精化仍是独立开放决策。** 源码级验证方法、支持子集、编译器假设和 TCB 尚未选定。
9. **公理审计完整性在本文之外。** 375 条 NAS 声明清单及 18 条遗漏的显式审计项，仍属于 NAS 证明仓库的单独整改；本设计 PR 不修改那个仓库。
10. **全称量词受 Profile 限定。** “任意 Schema”是指可由接受 Profile 表达的任意有限良构 SourceContract，不是任意协议语法或未知的线上影响选项。

下一轮评审必须用反例挑战定义，而不只是检查标题是否齐全。至少包括：同一 Octet 的共享字段、依赖后续字段的可选字段、长度前缀溢出/截断、可能零进展的 Marker 重复、带空洞和条件重叠 Segment 的 有序布局、未知 Discriminator、未知线上影响自定义选项，以及一个 Delegate Region。每个例子都必须给出推导接受的依据，或指定拒绝规则和阶段。

**裁决仍为 PROPOSED — NOT FROZEN。** 当前文档已足以开展实质性数学评审，但 §14 开放决策和反例评审是将完整语法翻译为 Lean 前的必需工作。

## 18. 反例评审：具体分类

以下案例是必需评审见证，用于检查规则能否在不依赖实现直觉的情况下决定困难输入。示例是示意性的；协议实例的接受仍需规范条款和源选项映射。

| 案例 | 具体形式 | 必需分类 | 决定规则 | 必需可观察结果 |
|---|---|---|---|---|
| 同一 Octet，不相交字段 | A 拥有 [0,3)，B 拥有 [3,8) | 使用同一声明绝对坐标系且 Bit 所有权不相交时接受 | 有序布局/Primitive 所有权 | 两个值均正确恢复；一方写入不破坏另一方 |
| 同一 Octet，字段重叠 | A 拥有 [0,4)，B 拥有 [3,8)，且同时活动 | Load 拒绝同时活动的主写入者 | MaskPartition | ContradictoryLayout/OverlappingOwnership；不产生 Plan |
| 互斥重叠 | 物理重叠，但 Guard 静态证明互斥，且分支合同保证只选一个 | 只有互斥证明和分支所有权纳入 Plan 合同时才可接受 | Choice + 有序布局 | 只执行一个分支；不能同时读写所有权 |
| 可选字段依赖后续字段 | X 的 Presence 依赖线上顺序靠后的 Y | 只有声明有界预读、影子值或提交前延迟检查时接受，否则 Load 拒绝 | Presence 依赖可用性 | 不得推测性消费可选字段；缺失/未知依赖不能当作 false |
| 长度乘法溢出 | 前缀 n 本身合法，但 n×unitScale 超出算术范围 | 子节点执行前拒绝 | BoundedRegion checked arithmetic | Decode/Encode 报 ArithmeticOverflow；不读写子节点 |
| 长度 Region 截断 | 前缀声明的子 Region 超过 parent.end | Decode 进入子节点前拒绝 | BoundedRegion 父边界包含 | TruncatedInput/OutOfRegion；不产生成功的部分子值 |
| 零进展 Marker 重复 | 子节点成功但 Cursor 不变，Marker 仍缺失 | 若无其他有限递减度量，Load 拒绝 Plan；运行时发现时失败，不能循环 | Repeat 进展前提 | NonProgress/InvalidCount；有界终止 |
| 固定计数的空元素 | FixedCount(n)，n 有限，子节点消耗 0 Bit | 不自动视为终止失败；只有协议允许空元素、n 有界且每轮减少剩余计数时允许 | Repeat 有限计数规则 | 恰好 n 个不同 InstancePath；预算计入 n 次迭代 |
| 有序布局 空洞 | Segment 之间有 Gap | 只有 Gap 策略明确规定保留常量、保留输入、Opaque 保留或允许未消费 remainder 时接受；否则拒绝 | 有序布局 覆盖/Gap 策略及父 TailPolicy | 不得隐式补零或静默丢弃 |
| 未知 Discriminator | Selector 字节没有对应分支 | Decode 拒绝；除非源合同明确规定，否则不能选择默认分支 | Choice 未知 Selector 规则 | 在 Selector 边界报 UnknownOrAmbiguousSelector |
| 未知线上影响选项 | Descriptor 有无法识别、且可能改变布局或 Presence 的自定义选项 | Load 拒绝 | UnknownOptionPolicy | 带源位置的 UnsupportedRequiredConstruct/UnknownWireOption |
| 有界委托 | Delegate 获得 [a,b)，只消费到 c<b，且没有 remainder 策略 | 拒绝委托结果 | InterfaceContract 精确消费规则 | DelegateBoundaryMismatch；父节点不提交 |
| Opaque 保留 | C1 字节序列获得 [a,b)，策略为 Preserve | 作为不解释数据接受，不声称内部有效 | C1 字节序列 | 精确保留字节和长度；不作委托语义主张 |

### 18.1 见证带来的结论

1. **共享 Octet 的正确性依赖 Bit 所有权，而不是 Byte 所有权。** 两个字段只要 Bit 集合不相交，就可以共享 Octet。要求 Byte 不相交过于严格；不加约束的重叠则不健全。
2. **前向条件是可用性问题，不只是 Boolean 表达式问题。** 语法必须说明事实何时已知，以及预读/延迟检查如何有界，并如何与普通字段顺序协调。
3. **长度有效性有两次独立检查。** 算术结果必须在声明整数域内；派生 Region 还必须位于父 Region 内。通过其中一项不代表另一项通过。
4. **终止与零宽度语义不同。** 固定有限计数即使每个元素为零宽度也能终止，但协议或资源策略仍可能禁止。Marker 重复必须有正进展或其他递减度量。
5. **有序布局 空洞具有语义。** 必须分类为保留、保留输入、Opaque 或有意未消费。“Cursor 跳过去”不是规格。
6. **Opaque 与 Delegate 不同。** C1 保留不解释数据；Delegate 将有界 Region 交给另一份语义合同。

这些见证并未关闭 §14 的 Profile 决策。它们定义了评审者必须回答的问题及各答案的后果。

## 19. 反例检查后的评审裁决

本轮认为当前模型在结构上能够对所列案例分类，但若干分类仍依赖 Profile 决策：有序布局 Gap 策略、互斥分支证明、固定计数空元素是否合法、精确错误优先级，以及 Delegate 接口信任合同。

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

尤其不得因为公式带有全称量词，就把它们视为充分。评审必须解决 Primitive 与 Sequence 的 Cursor/地址一致性、BoundedRegion/Choice/Repeat 的精确父 Cursor 行为、Selector 和 Presence 事实获取、畸形 remainder 下的终止、有序布局 分支/Gap/所有权语义、Root 输出覆盖、资源单位/记账，以及真实 DescriptorSet 到 Plan 的映射。

当前语义提案仍为 PROPOSED，尚未达到实现条件。Lean 翻译、T0–T8 证明完成，以及选择通用 Rust 验证器/TCB，不是工程设计评审的前置条件；但完整通用设计和 Owner 的明确授权，是任何 Rust 实现的必要条件。
