# RC1 · 通用 Codec 语义合同

**提案 · #6。** 本文定义含义与执行。[编写指南](language-design.zh-CN.md)界定合法子集，[矩阵](../generic-codec/grammar-coverage.zh-CN.md)列出义务。`1–8 和 16 合读。`3–4 的抽象参数描述一族构造。仅准入 RC1 [编码规则](encoding-rules.zh-CN.md)可生成的实例。不隐式支持其他参数或历史前端。

`3–4、6–7 承接[六类构造及失败顺序](https://github.com/odango-chan/jiesheng-codec/blob/31179fa9a6173d9551f876736fa46030ffc6df58/docs/design/schema/semantic-contracts.zh-CN.md#closure)。`5.4–5.5、8.4、16 保留 [#33](../../verification/formal/formal-verification.zh-CN.md#assurance-layers)。T 编号按[既有台账](../../verification/formal/traceability/TRACEABILITY.md#assurance-map)反查。[旧评审和开放问题](https://github.com/odango-chan/jiesheng-codec/blob/a7241b06b2739ab7da7ec9769ac1e8b14a1e2d72/docs/design/schema/semantic-contracts.zh-CN.md)保留作证据。未冻结、未证明、未授权实现。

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

FrameId 只能是 AbsoluteWire、ParentRegion(regionId)、FieldLocal(fieldId) 之一。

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
| Bits(logicalLength, List Octet)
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

### 2.4.2 Plan 的粒度

V1 的 Load 输出是一个 ProfilePlan，而不是每个消息单独重复编译的独立 Plan。ProfilePlan 至少包含：

- Profile 身份、版本和来源；
- DispatchTable：消息/IE 入口到 MessageEntry 的唯一映射；
- MessageEntry：具体消息的根节点、边界合同和消息级元数据；
- NodeTable：共享、不可变的规范化节点；
- Field/Rule/Region/Mask 元数据表；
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
| Sequence(List PlanNode, SequenceTailPolicy, Optional TailEdge, List ExitCheck)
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

BitSlice 带逻辑大小和精确范围来源（§4.2.1）。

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

这些关系描述抽象引擎。§5 的 EncSpec 和 DecSpec 描述声明允许的成功结果。独立协议要求见 §5.4，在 §5.5 比较。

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

#### 4.2.1 C1 BitSlice

从定长声明或精确的位分配取 n。检查 p ≤ E 且 n ≤ E−p。X 用 Bits(n,data)，存 n div 8 个八位组，n mod 8 非零时再加一个。接收按线序只复制 [p,p+n)，仅将存储末尾未用低位清零。发送检查大小、逻辑长度与填充，只输出 n 位。返回 p+n。零保留存在性且不推进。不得强转整个值为机器整数。进入并检查边界后，把复制作为一次动作预扣 n 位工作量、实际新增物理覆盖及所需存储。在 p 拒付不产生部分字段。65 位值后接七位，线上总计九个八位组。

### 4.3 有序 Sequence

RC1 的 ROOT 或 DISPATCH 整次调用为 Exact 且按八位对齐。接收要求 K = bitLength(B)。发送禁止补齐或返回残缺八位组。内部调用返回实际位终点。空积保留 MessageId、调用帧、节点进入、尾策略、退出检查和费用。子项折叠返回入口游标。这次成功不能证明元素有进展。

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

父上界为 E，前缀之后的 childStart 记为 p，i = INCLUDED_BITS，u 为每单位位数。先核验 i 在已确认的前段内，再求 b = p − i。长度 L 要求 b ≤ p ≤ E 且 L ≤ floor((E−b)/u)。置 childEnd = containerEnd = b + u·L，要求 p ≤ childEnd。仅移交 [p,childEnd)。父项已拥有的前缀不得再消费。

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
- **精确返回。** 自有前缀后的载荷起点为 a（前缀已消费则 a=p）。计入 i 位时按 §4.4 用 b=a−i，q=b+u·L。要求 p ≤ a ≤ q ≤ E−s，返回 q。发送 L=(q−b)/u 须整除且可表示。REST 按[分帧规则](encoding-rules.zh-CN.md#child-extent)精确预留后缀。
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

Decode 返回选中分支及有界值、[单值行](language-design.zh-CN.md#object-sets)的固定结果，或显式绑定的无值处置。候选行只使用当前帧。每次读取、探测、比较和分配按 §7 检查。探测计工作量，新覆盖的线缆八位组只计一次。查找受有限情况表约束。失败时保留失败路径和位位置，恢复含掩码和事实的检查点，保留费用。只有获准的外层接收规则能在已确认终点恢复。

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

**范围。** 此处直接计数以 n 为物理目标。仅在直接计数且已证投影保持基数时才在下式交入 S。否则从 D 去掉 S，循环前仅查物理界，投影后返回前对最终激活的 X 检查 SIZE。过滤项不得以 SIZE 提前拒绝。[映射计数](#extent-invariant)分别约束码值、逻辑数量、物理目标及投影 SIZE。迭代不变量作用于物理目标。

[选择键](#choice-key)的决策行绑定项计划或无列表、发送计数来源、闭区间及后继规则。计数属于当前实例。令 w 为无符号计数位宽，G 为全局区间，B 为分支区间（默认 G），S 为列表 SIZE 区间（缺省时不加限制）。

```text
D = [0, 2^w − 1] ∩ G ∩ B ∩ (S if cardinalityPreserved else Nat)
NoList ⇒ n = 0
Selected(items) ⇒ n = physicalCount(items)
```

无线缆载体的固定计数用 uint64 域与对应单点集求交。未给区间时继承父范围。显式 [0,0] 保持单点。选中的空列表可满足计数等式却不满足 D。缺失或错误分支不能当作选中的空列表。资源限制可阻止调用，但不改变 D。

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

除 §4.2 固定宽度标量和 §4.2.1 的 BitSlice 外，PrimitiveSpec 允许字节序列，参数为已校验的八位组长度 n、对齐规则和保留策略。先确认 p 位于区域内且 0 ≤ n ≤ floor((E−p)/8)，再计算 q=p+8n。按 §§6–7 处理长度和对齐。取余量必须有已确认的所有者终点并独占该段。Decode 按策略返回 [p,q) 内有序八位组。Encode 要求恰有 n 个输入八位组且各写一次。全程不做端序转换、标量强转、内部有效性检查或外部调用。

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
  ∧ M_d = Alias_d ⊆ JΓ(d) × (Vₛ(d) ∖ Xₛ(d))
  ∧ (∀ (u,v) ∈ M_d. inΓ(d,u) = inₛ(d,v))
  ∧ (∀ o ∈ Exitsₛ(d). ∃! y. π_d(o) = y
       ∧ ∀ f ∈ F(d). outΓ(f,y) = outₛ(f,o))
Reverse(S,Γ,M) ≡ ∀ d. Vₛ(d) ∖ Xₛ(d) ⊆ range(M_d)
Conforms(S,Γ,M,π,d,u) ≡ M(d,u) ≠ ∅ ∧
  ∀ v ∈ M(d,u). Outₛ(d,v) ≠ ∅ ∧ π_d[Outₛ(d,v)] ⊆ AllowΓ(d,u)
```

不同入口用标签区分。Exitsₛ 取声明规定的可观察出口空间，含错误。不适用的坐标显式标为缺席。对应关系的依据必须独立于调用成败。A8 再核对实际调用。

**预算由谁提供？** Rₛ 逐项列出所有 u 属于 JΓ(d)、v 属于 M(d,u) 的 (d,u,v)，含必拒调用。承诺 T 固定非空的可实现策略集、允许的委托环境集、成本版本、支持预算集 B 以及是否承诺统一预算。逐一固定承诺的策略 σ 和环境 e。不能每次调用重选策略。对 Rₛ 中的 c，在此条件下独立推导 (d,v) 的逻辑轨迹 t。要求轨迹存在，并核对每条获准轨迹。

```text
Reach(σ,e,R,B) ≡ R ≠ ∅ ∧ B ≠ ∅ ∧ ∀ c ∈ R. ∃ Q ∈ B. Enoughσ,e(c,Q)
Uniform(σ,e,R,B) ≡ Reach(σ,e,R,B) ∧ ∃ Q ∈ B. ∀ c ∈ R. Enoughσ,e(c,Q)
Enoughσ,e(c,Q) ≡ Tr(c) ≠ ∅ ∧ ∀ t ∈ Tr(c). Need(t,final) ≤ Q
Cut(t,Q) = full(t)                       if Need(t,final) ≤ Q
         = denied(t,j)                   otherwise
j = min { i | Need(t,i) ≰ Q }
Budget(S,Γ,σ,e,c,Q) ≡ Tr(c) ≠ ∅
  ∧ Obsₛ(σ,e,c,Q) = { Cut(t,Q) | t ∈ Tr(c) }
  ∧ ∀ o ∈ Obsₛ(σ,e,c,Q). UsageOK(usage(o),Q) ∧ FrameOK(o)
```

Tr 固定上述 σ 和 e。Need 按 §16.3 包含前缀峰值和累计用量。full 包括逻辑处置和用量。denied 在首个拒付事件报告 ResourceExhausted，保留已扣费用和诊断位置，不执行该动作，不发布半成品。更早的终止拒绝已使轨迹结束。Obsₛ 从带预算的 §4 规则独立推导。凡承诺某个 Q 足够，还须在该 Q 单独证明 Enough。

```text
Service(S,Γ,T) ≡ Policies(T) ≠ ∅ ∧ Envs(T) ≠ ∅
  ∧ ∀ σ ∈ Policies(T), e ∈ Envs(T).
      Reach(σ,e,Rₛ,B) ∧ (single(T) ⇒ Uniform(σ,e,Rₛ,B))
    ∧ ∀ c ∈ Rₛ, Q ∈ B. Budget(S,Γ,σ,e,c,Q)
        ∧ (promised(T,c,Q) ⇒ Enoughσ,e(c,Q))
```

A4-COMMON-010 使用声明的源预算范围。A7-COMMON-011 在**每个**固定平台上换成 RequiredCalls（含 Load 和规定拒绝）和真实 PlatformBudgets，按同样的量词核对实际调用绑定和加载调度。若统一配置还须跨环境通用，把该见证移到环境量词外面。跨调用种类的配置按种类给出对应额度。不同平台不能拼成一个。范围为空时不作服务承诺。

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

### 8.5 在 RC1 中应用组合规则

固定使用点、后继、方向和预算。两种成功签名见 §4.1，所有终止故障和计费见 `6–7。调用者提供合法区间、游标、类型化可用事实、值或输入片段、隔离检查点及账本。调用前收窄区间，只安装声明导入，保存后继。成功后一次移交实际位置、互斥所有权和获准事实。恢复父界及作用域。仅 §4.7.1 或显式终端处置允许局部丢弃。其他失败保留首个诊断并展开。

证明 Local 时，C1 按可容纳性和完整访问分解，C2 按下一槽或退出检查，C3 按包含与精确返回，C4 按取证失败或唯一有效行，C6 按停止、正文、排除或上抛，C10 按各许可响应或违约。每个计费动作加入拒付分支，含恢复失败。C6 从 s 跳过时，须先恢复检查点，提交一次独立定界的 [s,e)，保留已付费用并计转换成本，才能建立下一入口。即使 X 不增长，物理索引也增加。C2 此时恰读声明的投影。只归纳 Keep 推不出这个后置条件。

Rank 用 §8.4 的多重集。把有限调度预展开为任务，依次比较 DAG 高度、剩余迭代界和剩余微步骤。下降前预列返回与撤销。重复拆分时正文任务高度更低，后续轮次的物理上界更小（或证实进展后余位更少）。预留返回任务检查进展。拒付仅余有限清理。C10 要求接口终止。这是规则实例，各使用点不等式及 §8.4 两向包含仍待证明。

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

证明 Sequence、Choice、BoundedRegion、有序段、Nested、Repeat 和委托边界保持局部语义、Frame、所有权和进展。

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

**防止预算前提空泛。** RequiredCalls 包括承诺的加载、收发和规定拒绝。d(u) 包含调用种类，PlatformBudgets 是平台实际支持的预算配置集合。要求首式逐调用成立，承诺统一预算时还须满足第二式。各式均按固定策略及委托假设核验，所有充足预算都须履约。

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
