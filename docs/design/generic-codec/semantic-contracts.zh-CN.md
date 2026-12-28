> **规范性权威：** 本文是类型化语义域、CoreSyntax 含义、构造器执行、组合、拒绝、资源以及独立 Encode/Decode 关系的唯一规范性定义。其他文档可以摘要或应用这些合同，但不得重新定义。发生冲突时，以本文为准，并修订冲突文档。

# 通用 Codec 语义合同——详细数学定义

**状态：** 详细设计修订稿；提议中，尚未冻结  
**日期：** 2026-12-28  
**范围：** 与协议无关的 Codec 语义；先 NAS，后 PFCP  
**设计输入：** [Schema 源描述合同](schema-contract.zh-CN.md)、[端到端推导流程](derivation-and-instantiation.zh-CN.md)。  
**证明计划：** [形式化模型与证明义务](../../verification/formal/formal-verification.zh-CN.md)。

本文用明确的定义域、构造器规则、不变量、状态转换和正确性论证替代概念性描述。当前用途是开展工程逻辑一致性评审，并为 Schema 细化和 Rust 实现提供可靠输入。本文不要求先使用 Lean，也不声称这些定义已经实现或经过机器证明。

## 0. 决策边界与记号

Profile (P) 是一个有版本的声明，规定支持的构造器、选项解释、值类型、上下文事实、资源限制和协议适配接口。Profile 必须是有限的。通用正确性结论针对所有满足该 Profile 的有限 SourceContract 和规范化 Plan，而不是只针对已知消息名称清单。

必须区分三类陈述：

1. **定义（Definition）：** 固定对象或关系的含义。
2. **假设/前置条件（Assumption/Precondition）：** 限定定理量化范围，且必须有独立依据。
3. **定理义务（Theorem obligation）：** 需要证明的命题。把命题写在文档中不代表已经证明。

不得把语义定义弱化为恒真谓词、空的可接受域、全零成本，或永远拒绝的操作。每个主要关系都必须有成功见证和拒绝见证。

记号：(S) 为源合同，(D) 为规范化 Plan，(C) 为调用上下文，(X) 为类型化值，(B) 为线上数据，(Q) 为资源预算，(O) 为可观察结果。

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

FieldMap 是以 FieldId 为键的有限映射，重复键在构造上不可能出现。每个值必须满足字段声明的承载类型和可表示性约束。协议值是否可接受取决于方向，由 §3.3 的 PrimitiveSpec 定义；它不是 Value 代数的无条件属性。

字段存在性定义为 `Presence(A) := Absent | Present(A)`。Present(0)、Present(false)、Present(empty bytes) 均与 Absent 不同。不得根据标量默认值推断字段缺失。

条件求值使用独立知识域：

```
Knowledge(A) :=
  Known(A) | KnownAbsent | NotYetAvailable
| ExternalInputMissing | Contradictory(reason)
```

NotYetAvailable 不等于 false；ExternalInputMissing 不等于协议字段缺失；Contradictory 不等于 unknown。Unsupported 和 ResourceExhausted 是执行结果，不是字段值。

### 1.6 Context 与 Scope

Context 是以 (namespace, FactId, InstancePath) 为键的类型化有限映射。Namespace 为 StaticLoad、ProtocolMessage、LexicalScope、CallerInput 之一。键必须唯一。查询返回 Knowledge，不能在重复项中静默择一。

Scope 按声明的词法链解析：当前实例、按规则指定的最近父级/祖先，再到明确允许的外部命名空间。除非 SourceContract 显式声明导入/导出关系，否则兄弟 Scope 不可见。

条件只能读取其声明依赖集合中的事实。每项依赖都必须声明类型、命名空间、Scope 规则、方向和可用时点。

## 2. SourceContract 与 Load 语义

### 2.1 SourceContract

`S = (sourceId, profileVersion, descriptorGraph, typedOptions, registry, clauseMap, unknownOptionsRaw)`

unknownOptionsRaw 必须保留每个无法识别的 option/extension 的字段编号、wire type、原始编码值、Descriptor 路径和来源工件信息。若解析器丢弃未知选项的原始字节，就不满足该 SourceContract。

SourceContract 至少包含：
- 精确 DescriptorSet 身份和摘要；
- message/field/enum 类型、基数、显式 presence、oneof 归属；
- 有语义意义的声明顺序和线上布局顺序；
- 所有会影响线上语义的类型化自定义选项与扩展；
- 消息分派和协议注册表元数据；
- 来源信息和适用规范条款引用；
- 未知选项，以及它们是否可能影响线上语义的显式分类。

除非存在经评审的显式映射，否则 Descriptor 字段编号不是线上偏移，也不是协议 IE 标识。

### 2.2 独立源语义

`MeaningSource(P,S)` 是对规范协议条款和经评审 SourceContract 的独立解释。它定义：
- Encode 可接受的结构化值；
- 这些值允许的线上表示；
- Decode 可接受的接收数据；
- 解码后的类型化值及字段/出现位置身份；
- 消耗边界和保留/跳过的信息；
- 必须拒绝的情况及可观察错误类别；
- Profile 合同规定的结构和资源限制。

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
∧ ConditionWF(P,S)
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
- 条件依赖有类型，并定义其可用策略；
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

result 为 `Loaded(D)` 或 `LoadError(error, sourceLocation)`。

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
3. 必须拒绝的类别/阶段；
4. 合同可观察的资源限制和结构边界。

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

### 2.7 Core vocabulary 与 ASN.1 对齐的类型模型

**状态：重新设计提案，尚未接受或冻结。** 本节定义目标术语和语义分层，不授权实现或 Schema 迁移。现有第 4 节构造器合同仍是详细执行语义基线，直到新分层完成全面对齐。

#### 2.7.1 标准依据与范围

以 ASN.1 作为抽象类型名称、Component 组合和约束体系的主要参考。以 3GPP 标准作为协议 IE、M/O/C、标识符和线缆布局需求的来源。BER、DER、PER 是编码规则家族，不是 NAS、GTP、PFCP 必须采用的线上格式。

参考标准：ITU-T X.680（基本记法/类型）、X.681（信息对象类/对象集）、X.682（约束）、X.683（参数化）、X.690（BER/CER/DER）、X.691（PER）、3GPP TS 24.501（5GS NAS）和 TS 29.244（PFCP）。这是与 ASN.1 对齐的子集，不表示 V1 实现完整 ASN.1 语言或完整 BER/PER。

#### 2.7.2 必须区分的五个概念

| 概念 | 回答的问题 | 语义归属 |
|---|---|---|
| Abstract Type | 可以表示什么值？ | TypeExpr |
| Component | 类型化值在包含结构中的哪个位置出现？ | Component 元数据 |
| Constraint | 哪些值/结构允许？ | ConstraintSet |
| Presence | 在指定方向/上下文中是否出现？ | PresenceSpec |
| Wire Encoding | 使用哪些比特/八位组表示？ | WirePlan / 编码规则 Profile |

3GPP Information Element（IE）是协议层 Component/描述项，不是新的抽象数据类型。IE 可以承载 INTEGER、BIT STRING、OCTET STRING、SEQUENCE、CHOICE 或重复结构。IE 的协议身份和出现元数据不会重新定义值类型。

#### 2.7.3 与 ASN.1 对齐的 TypeExpr 词汇

| ASN.1 术语 | Jiesheng TypeExpr | 抽象含义 | 独立的线缆/约束事实 |
|---|---|---|---|
| BOOLEAN | Boolean | 二值逻辑值 | 线上宽度和位位置 |
| INTEGER | Integer | 数学整数 | 有符号性、宽度、字节/位序、值域 |
| ENUMERATED | Enumerated | 有名称的整数候选项 | 数值映射和扩展策略 |
| BIT STRING | BitString | 比特向量 | 位长度和位序 |
| OCTET STRING | OctetString | 八位组序列 | 八位组长度 |
| NULL | Null | 空值 | 外层协议封装仍可能存在 |
| SEQUENCE | Sequence | 有序命名 Component 组合 | 物理布局/Placement |
| CHOICE | Choice | 恰好选择一个候选项 | Selector 来源和分支定界 |
| SEQUENCE OF | SequenceOf | 有序值集合 | 终止、基数、执行限制 |
| 类型引用 | TypeRef(TypeId) | 重用已声明类型 | 共享节点身份和 Scope |

数值或命名码点使用 Integer/Enumerated。抽象值本身是需要保留位身份和位长度的向量时使用 BitString。NAS 的 4-bit 数值字段不会仅仅因为线上占 4 bit 就自动成为 BitString。

V1 建议使用 SequenceOf，因为 NAS 重复值的顺序可观察。SET 和 SET OF 暂缓，直到 NAS/PFCP 需求得到证明，并明确无序值相等性、线缆顺序/规范化和重复项处理。不得将重复 Protobuf 字段静默解释为 SET OF。

REAL、OBJECT IDENTIFIER、字符字符串家族及其他 ASN.1 类型不属于初始二进制子集，除非协议证据证明需要。类型模型必须保持可扩展。

#### 2.7.4 Component、Presence 与 Condition

Component 是包含类型中的一个命名类型化出现项：

```
Component {
  field_id
  type: TypeExpr
  presence: PresenceSpec
  constraints: ConstraintSet
  wire_binding: WireBinding
  provenance
}
```

Presence 是 Component 属性，不是数据类型，也不是独立值构造器：

```
PresenceSpec :=
    Required
  | Optional
  | Conditional(Condition)
  | Defaulted(DefaultValue)
```

Required 表示适用方向必须出现。Optional 表示无需协议条件也允许缺省。Conditional 表示出现与否由类型化谓词和明确的事实可用策略决定。Defaulted 表示缺省代表指定的抽象默认值，并遵循编码规则的省略行为；它不等同于 Optional。

3GPP M/O/C 映射为 Required/Optional/Conditional。这种映射不假设发送侧和接收侧行为完全相同。Encode 和 Decode 的出现谓词仍然独立。Protobuf optionality 不决定线上出现性。

Condition 是基于声明事实的类型化 Boolean 表达式，可包含相等、成员判断、存在性、取反、合取和析取。每个引用必须明确字段/实例 Scope、方向和可用策略。Unknown 不等于 False。外部过程/会话适用性元数据不得静默提升为线上 Condition。

#### 2.7.5 Constraint 词汇

| 约束 | 适用对象 | 含义 |
|---|---|---|
| ValueRange / ValueSet | Integer、Enumerated | 允许的抽象值 |
| SIZE | BitString、OctetString、SequenceOf | 按类型单位表示的抽象长度 |
| Cardinality | SequenceOf | 方向相关的元素数量边界 |
| ComponentConstraint | Sequence / Choice | 对命名 Component/候选项的约束 |
| RelationConstraint | 多个 Component | 类型化跨字段关系 |
| ExtensionPolicy | 可扩展类型/候选项 | 未知扩展处理 |

SIZE 不是线缆 Length Determinant。SIZE 约束抽象值；Length Determinant 对线缆区域定界。SequenceOf Cardinality 也不会自动成为线缆 Count。只有源合同证明 Count 精确统计这些元素，且推导适用于相应方向时，才允许推出基数边界。

CarrierDomain、EncodeDomain、DecodeDomain 仍然相互独立。接收侧可以保留可表示的 Spare/Reserved 码点，即使 Encode 不允许发送。

#### 2.7.6 Wire 词汇：BER 与 3GPP

| Wire 术语 | 通用角色 | 重要区别 |
|---|---|---|
| Tag | 包含 Class、Number、Primitive/Constructed 位的 BER 标识 | 不能与 NAS IEI 互换 |
| Identifier / IEI | 线上协议选择器或 IE 身份 | NAS/GTP/PFCP 的编码不同 |
| Length Determinant | 对值/区域定界 | BER Length、PER Length Determinant、协议 Length 字段表示不同 |
| Count Determinant | 携带重复元素数量 | 不等同于抽象 SIZE/Cardinality |
| Selector | 选择 CHOICE 分支或 Dispatch 入口 | 可以预读、从当前 Cursor 读取或定位读取 |
| Region | 显式有界区间 | 通用执行边界 |
| Placement | 在坐标系中定位字段/分段 | 布局，不是抽象类型 |
| ByteOrder / BitOrder | 数值和位坐标解释 | Wire 属性 |
| Terminator | 结束标记终止的区域/列表 | 协议线缆行为 |

BER Tag 和 3GPP IEI 都可能标识内容，但结构和语义不同。只有保留各自线缆合同，才可 Lowering 到共同的 Selector/Identifier 角色。不得强迫所有协议采用统一 TLV 节点。

NAS Type 1/2/3/4/6 IE 格式以及 GTP/PFCP TV/TLV 变体属于源级 Wire 模式。应组合 Lowering 为基础值、Selector、Length/Count Determinant、Region 和 Placement，而不是独立抽象类型或协议专用 Runtime 构造器。

#### 2.7.7 Extension、Unknown、Opaque 与 Delegate

以下情况必须区分：
- ASN.1 extensibility：类型/候选项集合根据扩展合同允许未来成员；
- Spare/Reserved：协议定义的码点/比特，具有明确的发送/接收处理；
- Unknown IE/Identifier：当前 Profile 未映射的标识；
- OpaqueBytes：内部结构不解释的有界字节，具有明确保留策略；
- Delegate：根据显式接口/错误合同，将有界区域交给另一个 Codec；
- Open type：通过信息对象/表关系选择具体抽象类型。

Open type 不等同于 OpaqueBytes 或 Delegate。在 NAS/PFCP 映射证明需要之前，不假设它是 V1 构造器。不得从 Spare 处理方式推断未知扩展保留行为。

#### 2.7.8 当前 11 个构造器的重新归类

| 当前构造器 | 建议层次/名称 | 建议处理 |
|---|---|---|
| Primitive | Primitive Type + Primitive WirePlan | 保留基础值执行节点；抽象类型使用 Boolean/Integer/Enumerated/BitString/OctetString/Null，不把所有叶子都改叫 Scalar |
| Sequence | Sequence Type / 顺序布局 | 保留；抽象 Component 顺序与物理布局分离 |
| BoundedRegion | Region / Length 定界 | 保留为 WirePlan 边界；Length 是 Determinant/表达式，不是类型 |
| Choice | Choice Type + Selector WirePlan | 保留；Selector 来源和分支映射属于 Wire 元数据 |
| Presence | Component.PresenceSpec | 所有依赖合同迁移后，移除独立构造器 |
| Repeat | SequenceOf Type + Repeat WirePlan | 抽象集合改称 SequenceOf；终止/基数/执行限制仍是独立线缆语义 |
| Placement | Placement WirePlan | 保留为物理布局，不是抽象值类型 |
| Nested | TypeRef / 共享子计划引用 | 用类型化引用替代特殊嵌套构造器；保留实例 Scope 和边界 |
| OpaqueBytes | OctetString + Opaque 保留策略 | 保留有界 Opaque 操作；Opaque 不是 ASN.1 基础类型 |
| Delegate | Delegate WirePlan | 保留明确的 Codec 交接边界 |
| Dispatch | ProfilePlan.DispatchTable | 将消息/IE 入口路由移出 TypeExpr 和普通 PlanNode；消息内候选项使用 Choice |

该表是目标分类，不是已批准的删除/改名清单。所有依赖章节和映射完成对齐前，现有合同仍然有效。本提案不修改 Schema 字段、Option 编号、Registry 条目或 Rust 符号。

#### 2.7.9 目标双平面模型

```
TypeExpr
  = Boolean | Integer | Enumerated | BitString | OctetString | Null
  | Sequence(Component*)
  | Choice(Alternative*)
  | SequenceOf(TypeExpr)
  | TypeRef(TypeId)

Component
  = FieldId × TypeExpr × PresenceSpec × ConstraintSet
    × WireBinding × Provenance

WirePlan
  = PrimitiveEncoding(TypeExpr, PrimitiveWireSpec)
  | SequenceLayout(OrderedBindings)
  | ChoiceLayout(SelectorSpec, BranchPlans)
  | SequenceOfLayout(Termination, Cardinality, ElementPlan)
  | Region(BoundarySpec, ChildPlan, TailPolicy)
  | Placement(SegmentPlan*)
  | OpaqueBytes(LengthSpec, RetentionPolicy)
  | Delegate(InterfaceId, BoundarySpec, InterfaceContract)

ProfilePlan
  = DispatchTable × MessageEntry* × SharedNodeTable × Provenance
```

这是概念目标，不是已冻结语法。TypeExpr 本身不决定位位置、字节序、Tag/IEI 表示或 Length 定界。这些事实由 WirePlan 提供，且不得改变抽象类型。

#### 2.7.10 采用顺序与非目标

替换当前执行语法之前，必须：
1. 按标准优先原则，将固定版本 NAS Schema 映射为 TypeExpr、Component、约束和 WirePlan。
2. 独立检查 NEWNAS，不得从 NAS 推断其 Options/Registry。
3. 完成路线图要求的 PFCP 复用/缺口盘点。
4. 用双平面模型重新核对全部现有构造器合同和组合示例。
5. 同步更新语法覆盖、Schema 要求、Rust 映射和形式化术语。
6. 完成独立评审并获得 Owner 明确接受。

本提案不将 Jiesheng 变成通用 ASN.1 编译器；不要求 NAS/GTP/PFCP 使用 BER/PER；不将 Tag 等同于 IEI、SIZE 等同于 Length/Count、OPTIONAL 等同于 3GPP Conditional；也不授权 Schema 迁移、Rust 实现或形式化证明。

### 2.7.11 逐构造器 Lowering 合同

本表将双平面分层落实为具体设计映射。“Type 平面”描述抽象值；“Wire 平面”描述值在线上的位置和表示。一个现有 PlanNode 可能 Lowering 为多个目标对象。Lowering 必须保持可观察行为，不能只是机械改名。

| 当前节点 | Type 平面 | Component / Constraint 平面 | WirePlan 平面 | 必须保持的语义 |
|---|---|---|---|---|
| C1 Primitive(PrimitiveSpec) | 根据抽象值语义选择 Boolean、Integer、Enumerated、BitString、OctetString 或 Null | FieldId；方向相关 Carrier/Encode/Decode 值域；枚举映射；Reserved 策略；来源 | PrimitiveEncoding(type, width, unit, signedness, byte/bit order, bit mapping)；位置由父级提供 | 保留可表示值域、独立 Encode/Decode 值域、位所有权、宽度/单位、符号解释和精确消费范围。不能只凭存储类型决定抽象类型。 |
| C2 Sequence(children, tail) | 表示抽象有序结构时为 Sequence(Component*) | Component 顺序、FieldId 身份、每个 Component 的 Presence/Constraint | SequenceLayout(ordered bindings, cursor/tail policy)；可包含子 Region 或定位分段 | 保留语义顺序、Cursor 传递、失败原子性、精确尾部/余数行为和单写者所有权。抽象 SEQUENCE 不意味着线上连续布局。 |
| C3 BoundedRegion(boundary, child, tail) | 不产生新抽象类型；子节点保留自身 TypeExpr | Length/Count 来源引用及其值约束；来源追踪 | Region(boundary expression, unit, origin, inclusion, child plan, tail policy) | 保留安全算术、前缀/头部是否计入、父边界包含关系、子节点精确终点和显式尾部处理。不能用子类型 SIZE 替代线缆边界。 |
| C4 Choice(selector, branches) | Choice(Alternative*) | Alternative 身份、分支约束、Selector 到候选项映射 | ChoiceLayout(selector source, extraction/ownership, branch plans, unknown/ambiguity policy) | 保留恰好一个或明确优先级语义、Selector 消费/定位、Selector 与值一致性、未知值处理、分支边界和 Selector 位所有权。 |
| C5 Presence(spec, child) | 不产生新 TypeExpr；子类型不变 | Component.PresenceSpec = Required / Optional / Conditional / Defaulted；Encode/Decode 谓词和依赖独立 | 规范化后不保留独立 Wire 操作；由父布局决定是否包含/跳过子 WirePlan | 区分缺席、出现但为零、Unknown；Unknown 不等于 False；缺席不消费/写入；出现时执行子计划；保留方向差异及事实可用、预读、延迟检查规则。 |
| C6 Repeat(spec, element) | SequenceOf(element TypeExpr) | Repeated Component 身份；方向相关 Cardinality；元素约束；顺序/重复策略 | SequenceOfLayout(termination, optional count binding, element plan, progress, tail policy, iteration/resource limit) | 保留列表顺序和实例索引；区分终止、语义基数和执行限制；校验 FieldCount 与列表长度；不得截断；证明正向消费或有限计数。 |
| C7 Placement(spec, segments) | 通常不产生新类型；分段绑定已有 Component/TypeExpr | Segment 到 FieldId 的绑定、分支谓词、共享位别名/所有权声明 | Placement(anchor, coordinate frame, ordered segments, regions, masks, coverage/gap policy) | 保留锚点唯一性、坐标转换、活动路径边界、两两位所有权、恰好执行一次、语义顺序独立于物理偏移，以及相邻位保留。 |
| C8 Nested(messageId, child) | 可复用声明类型使用 TypeRef(TypeId)；否则使用内联 Sequence/Choice/SequenceOf | 声明类型身份、子 FieldId、词法 Scope 和 InstancePath 规则 | 共享子计划/引用，加有界子 Region；若支持递归则需递归/深度度量 | 保留父边界、子身份、词法隔离、Scope 恢复、有限执行和嵌套失败原子性。TypeRef 本身不隐含线上封装。 |
| C9 OpaqueBytes(length, retention) | OctetString；opaque 是解释/保留策略，不是 ASN.1 类型 | 精确字节值身份、保留/暴露策略、来源 | OpaqueBytes(length boundary, retention policy)，或等价的有界八位组复制操作 | 必要时精确保留字节和长度，包括前导零；不解释内部结构；不声称执行委托验证。 |
| C10 Delegate(interface, length, contract) | 使用 InterfaceContract 声明的输入/输出 TypeExpr；不能成为无类型逃生口 | 接口/Profile/版本身份、方向支持、值合同、来源 | Delegate(interface, exact bounded region, error/resource/retention contract) | 保留精确输入切片和消费终点；禁止越界访问兄弟字段；明确余数、错误和预算；声明外部信任/证明假设。 |
| C11 Dispatch(spec, registry) | 本身不产生消息值 TypeExpr；被选中的入口有自己的 TypeExpr | Profile/消息/IE 身份、Selector 值域、别名、Registry 来源 | MessageEntry 执行前的 ProfilePlan.DispatchTable；仅在可观察等价时允许局部 Choice | 保留唯一键解析、Selector 提取、别名归一、未知/歧义拒绝、选中边界，以及 Encode 中 MessageId 到键的一致性。 |

#### 规范化规则

1. TypeExpr 不等于 PlanNode 的别名。ASN.1 抽象类型 Sequence 与 Wire 执行计划 SequenceLayout 有联系，但两者不相同。
2. Presence 是元数据，不是线缆值。它可以使父布局跳过子节点，但自身不消费 Selector 或字节。
3. SequenceOf 是抽象有序集合。RepeatSpec 仍需定义线缆迭代如何终止，以及集合如何受边界约束。
4. Region 是边界，不是类型。有界 OCTET STRING 可以同时拥有 OctetString TypeExpr 和 Region/Length WirePlan。
5. Placement 与抽象结构正交。Sequence 可以对应连续布局；Placement 可以将多个逻辑 Component 映射到不连续位置或共享八位组。
6. Dispatch 属于 ProfilePlan 路由。不得将顶层消息 Dispatch 与值级 Choice 放入同一命名空间，除非证明 Selector、错误、边界和观察等价。
7. TypeRef 重用类型定义，不是 Nested 的线上封装。Length、Tag、Identifier 和外层边界必须独立表示。
8. OpaqueBytes 与 Delegate 必须区分。前者复制不解释的字节；后者调用另一个 Codec 并返回类型化委托结果。
9. Length、Count、Condition、Scope 和 Selector 是类型化参数/关系，不是新的 TypeExpr 构造器。

### 2.7.12 抽象 Lowering 模式示例

以下均为示意模式，不声称映射了某个具体 NAS IE。具体映射必须提供固定版本 Schema 片段和规范条款。

**A. 固定宽度数值字段**

~~~text
Component(field_id, Integer, Required, ValueRange, wire_binding)
  -> PrimitiveEncoding(Integer, width, signedness, byte_order, bit_order)
~~~

4-bit 数值码点仍然是 Integer 或 Enumerated，取决于其抽象含义。宽度属于 PrimitiveWireSpec。如果抽象值是四位标志向量，则应使用 BitString。

**B. 有序结构中的条件子字段**

~~~text
Sequence(
  Component(A, Integer, Required, ...),
  Component(B, OctetString, Conditional(cond), ...)
)
  -> SequenceLayout(
       A: PrimitiveEncoding(...),
       B: conditionally included child WirePlan
     )
~~~

提交分支前必须解析条件依赖和方向。B 缺席时不贡献线缆位，也不得虚构默认值。Encode 和 Decode 可以使用不同谓词。

**C. 长度定界的重复值**

~~~text
Component(items, SequenceOf(ItemType), presence, cardinality, ...)
  -> Region(length_determinant,
       SequenceOfLayout(RegionExhaustion, ItemWirePlan, progress, limits))
~~~

外层 Region 决定精确字节/位边界。SequenceOf 决定抽象有序列表。SequenceOfLayout 决定终止和进展。Cardinality 与资源限制仍然独立。如果协议仅使用长度边界，则不应虚构 Count 字段。

**D. 消息内部 CHOICE**

~~~text
Component(payload, Choice(Alternative*), presence, constraints, ...)
  -> ChoiceLayout(selector_source, branch_map, branch_wire_plans)
~~~

Selector 可以从当前 Cursor 消费、从已可用事实读取，或从定位区域读取。不能将它与顶层 ProfilePlan Dispatch 键混淆。

### 2.7.13 迁移门禁与未解决设计义务

以上矩阵是目标映射提案，尚不能证明每个现有构造器都能由新语法表示。替换当前 C1–C11 之前，必须关闭以下义务：

| 义务 | 必需证据 | 状态 |
|---|---|---|
| Type 身份和递归引用 | TypeId 分配、别名/环规则、共享节点身份、递归策略 | OPEN |
| Component 身份和重复实例 | 稳定 FieldId、InstancePath/索引语义、重复/未知处理 | OPEN |
| Presence 规范化 | 证明移除包装后仍保持 Encode/Decode 谓词、Unknown、Cursor 和原子性 | OPEN |
| Sequence 与 Placement | 反例及 Cursor 顺序和定位布局的互斥判定规则 | OPEN |
| Choice 与 Dispatch | 等价条件证明，以及非等价 Registry 行为 | OPEN |
| Region/Length/Count 组合 | 单位、起点、前缀计入规则、精确性、Count 到 Cardinality 的推导 | OPEN |
| OpaqueBytes 与 OctetString | 精确保留和公共值合同；Opaque 操作能否作为 WirePlan 策略 | OPEN |
| Delegate 信任边界 | 版本化接口、错误、预算、消费范围和外部证明假设 | OPEN |
| Schema 源表示 | 当前 Protobuf Options/Registry 的无损映射；不得过早改字段号 | OPEN |
| NAS 优先完整性 | 固定 NAS 源清单的标准依据映射，未决项显式保留 | OPEN |
| PFCP 复用 | 独立 PFCP 需求和基于反例的缺口分析 | OPEN |
| Rust 表示 | TypeExpr/WirePlan 的 Rust 类型和所有权，不得合并语义层 | OPEN |

映射矩阵存在某一行，不代表对应义务已经完成。下一份工件必须是有来源依据的 NAS 映射台账：每个相关 NAS 源项目都关联标准需求、TypeExpr/Component/Constraint、WirePlan、Lowering 规则和未决决策。只有该台账和 PFCP 缺口评审通过后，才能重写语法、Rust 映射和证明清单。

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

**Scope：** Scope 是值和事实的身份/解析规则，不是线上操作；由类型化引用和 Context 查询表示。

**Dispatch：** 若 Selector 读取、错误、边界和观察结果等价，可以规范化为 Choice。只有当 Dispatch 具有独立注册表/未知 Selector 合同，才保留源级 Dispatch 构造器；规范化必须保留来源信息。

### 3.3 Primitive 规格

PrimitiveSpec 包含 FieldId、声明承载类型、宽度/长度表达式及单位、有无符号、标量字节序、Octet 内位序、方向相关值域约束、保留位策略和源来源。Primitive 本身不拥有线上地址：起始位置由父节点提供。Sequence 提供当前 Cursor；Placement 提供经过验证的定位 Region。这样可以防止 Primitive 内嵌绝对偏移绕过 Sequence 的 Cursor 顺序。

必须区分可表示性和协议可接受性：

- `CarrierDomain(T,w)` 是声明类型和线上位宽可以表示的值集合。无符号 w 位字段为 `{n | 0 ≤ n < 2^w}`。
- `EncodeDomain` 是协议允许发送方写入线缆的值集合。
- `DecodeDomain` 是接收侧字段合同允许 Codec 返回为解码字段值的承载值集合。

两个域独立定义。不能从一个推导另一个；DecodeDomain 也不是 EncodeDomain 的像。因此字段的 DecodeDomain 可以宽于 EncodeDomain。例如，接收方可能需要保留可表示的 Spare 编码值，而发送方不得发出该值。

值域约束采用类型化结构 `(direction, guard, allowedSet, provenance)`。Direction 为 Encode 或 Decode。Guard 要么无条件，要么是基于声明的消息内事实的类型化谓词；它不是隐式调用方 Context。AllowedSet 必须是 CarrierDomain 的子集。多个适用约束按合取处理。相互矛盾的约束在 Load 阶段拒绝。如果 Guard 依赖尚不可用的事实，计划必须声明有界预读，或声明在提交前完成的延迟检查；否则 Load 拒绝。Unknown 绝不能视为 false。

Encode 在写入该字段任何位之前，先检查结构化值是否属于 EncodeDomain。Decode 先在有界 Region 内读取承载值，再检查 DecodeDomain，然后才能提交解码字段。Decode 值域检查失败时，按合同返回 InvalidStructuredValue/InvalidConditionState，不提交部分字段或父级结果。

协议码点若被定义为 Spare 且要求忽略，不会自动落在 DecodeDomain 之外。如果基础 Codec 能够结构解码并保留该值，则由上层协议语义层执行忽略动作。例如，8-bit RTP Payload Type 的发送值域可以是 0..127，而接收线缆承载域为 0..255；Decode 保留 128..255 供上层处理，Encode 则拒绝这些值。保留位策略仍然独立：它约束固定 Bit Region，不能与标量值范围混为一谈。合同必须说明 Reserved 值是拒绝、保留，还是交由上层解释。

Primitive 字段没有隐式默认宽度、字节序、Presence、Padding 或值域。若未声明 Encode/Decode 边界，则除 CarrierDomain 外没有额外协议范围限制；但这不取消有限的执行/资源限制。Presence 必须由外层 Presence 节点或显式的方向包装器表达。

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

这些关系描述形式化引擎，不是 Rust 实现。独立协议关系 EncSpec 和 DecSpec 在 §5 定义。

只有活动 Region 良构且位于父 Region 内、所有引用均有类型且处于可见 Scope、所有读写均在活动 Region 内、下一次资源扣减前预算足够、每个成功子节点都返回父节点要求的精确边界时，执行才有效。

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

### 4.6 Presence 与条件字段

PresenceSpec 分别包含发送和接收谓词：

```
SendPresent(C,X,scope) : Decision
RecvPresent(C,B,Env,scope) : Decision
```

Decision 为 Yes、No 或 Unknown(reason)。条件求值器是对 Knowledge 值的类型化偏解释。

Encode：
- Yes 要求 Present 值并编码子节点；
- No 要求 Absent，且不输出子节点 Bit；
- Unknown 以 MissingContext/UnavailableDependency 失败；
- 值与谓词矛盾时失败。

Decode：
- Yes 要求子节点存在，并在其边界内可解码；
- No 返回 Absent，不消耗子节点 Bit；
- Unknown 失败，除非声明的预读/延迟检查语义可以解决；
- 不能仅因还有剩余字节就认为字段存在。

Protobuf optional 字段不自动等于线上 optional。字段是否存在由方向相关的协议规则决定。

每个接收侧依赖都必须声明事实来源：之前已解码字段、有界预读字段、外层边界/计数/终止符、显式调用上下文，或提交前完成的延迟校验。没有声明来源的依赖就是 Unknown。只有在声明了安全预读、影子值获取或提交前延迟校验，并精确规定 Region/所有权/Cursor 效果时，才允许前向引用。否则 Load 必须拒绝 Plan。

### 4.7 Repeat

RepeatSpec 将三个独立问题分开：终止条件、语义基数和执行安全限制。它声明：

1. 且只能声明一种有限终止依据：
   - FixedCount(n)；
   - FieldCount(countFieldRef)，引用的 Count 必须是声明的消息内字段，并按计划的依赖/Scope 规则可用；
   - RegionExhaustion(boundary, positiveProgress)；
   - ExplicitTerminator(terminator, terminatorOwnership)。
2. 方向相关的基数边界：
   - `EncodeCardinality = [encodeMin, encodeMax]`；
   - `DecodeCardinality = [decodeMin, decodeMax]`。
   每个最小值均为 Nat。最大值可以是 Nat，也可以不设上界。边界约束的是 repeated value 的元素数量，不是列表字节宽度，也不是独立的线缆 Count 字段。
3. 有限的 `iterationLimit` 和资源预算。它们是执行安全限制，不是协议基数声明。
4. `elementMinimumConsumption` 和尾部策略。

终止依据决定何时停止迭代。FieldCount 从当前消息/实例图中读取声明的 Count 值；它不读取调用方提供的会话或过程 Context。Decode 从声明字段读取 Count；Encode 则按独立的 CountRule/字段合同从 repeated list 推导 Count，或校验两者一致。基数决定该方向下最终元素数量是否符合协议。只有源合同证明 Count 等于 repeated 元素数量，且 Count 的范围约束适用于该方向时，线缆 Count 才能间接推出基数边界；一般情况下它不能替代独立的基数元数据。iterationLimit/资源预算防止执行工作量过大。三者不能相互替代。

Encode 在修改输出或按列表大小分配内存前，检查 repeated value list 是否满足 EncodeCardinality 和 iterationLimit。列表不满足 EncodeCardinality 时返回 InvalidCount。超过 operational iterationLimit 或资源预算时返回 ResourceExhausted。

Decode 每成功解码一个元素，就增加已观察到的元素数量。如果已知 Count 超过 DecodeCardinality.max，必须在分配或遍历 repeated body 前以 InvalidCount 拒绝。如果事先不知道数量（RegionExhaustion 或 ExplicitTerminator），则在进入下一轮迭代前检查最大值。终止时，在向父节点提交列表前检查 DecodeCardinality.min 和 max。超过 iterationLimit/资源预算属于 ResourceExhausted，不是 InvalidCount。Decode 不得通过截断列表来满足基数边界。

对于 FixedCount(n) 和 FieldCount(countFieldRef)，解析出的 Count 决定终止位置，并且必须与实际列表长度一致。FieldCount 只能引用显式声明的线上/消息字段，并且必须有有效的可用性策略。它不是调用方 Context 输入，也不是基数策略。Count 在结构上可读取，但其值仍可能超出 DecodeCardinality。如果 CountRule 明确证明 Count 等于列表元素数量，则 Count 的范围也可以间接推出相应的元素基数边界；这一推导必须显式保留在规范化计划中，不能从字段名或注释推断。对于 RegionExhaustion，仍必须精确到达声明边界；若剩余非空数据不足以构成下一个最小元素，应报 TruncatedInput/InvalidRemainder，不能视为正常结束。ExplicitTerminator 必须声明 Repeat 是消费终止符，还是把终止符起点返回父节点；不能重复消费。

每轮迭代必须推进 Cursor、消耗一个有限计数，或严格减少其他显式良基度量。Marker 循环不能在无进展情况下成功。除非有限计数持续减少且协议基数/终止合同允许，否则拒绝空元素。

Decode 返回有序值列表和唯一 InstancePath 索引。Encode 保留输入列表顺序。最大基数与执行 iterationLimit/资源预算必须分别检查。

示例——由 Length 定界、恰好包含一个元素且没有线缆 Count 的列表：

- 终止条件：`RegionExhaustion(listEnd, positiveProgress)`，其中 `listEnd` 来自外层 2-Octet Length 边界。
- 基数：Encode 为 `[1,1]`；Decode 为 `[1,1]`。
- 不存在 Count 字段，也不引用 CountRule。
- Encode 在写入列表前，以 InvalidCount 拒绝空列表或包含两个元素的结构化列表。
- Decode 在终止时拒绝空列表；如果发现第二个元素，则在进入下一轮迭代前拒绝。不得将列表截断为一个元素。

这就是通用表示方式：列表边界由 Length 提供，而规范独立约束元素数量。

必须证明：
- Encode 只对满足 EncodeCardinality 的列表成功；
- Decode 只对满足 DecodeCardinality 和声明终止/边界合同的列表成功；
- 每次成功执行的实例数量等于生成/解码列表长度；
- 即使协议最大值不设上界，iterationLimit 和资源预算仍能限制执行；
- 对剩余计数/Region 度量归纳可得终止和父边界保持，且实例身份无重复。

### 4.8 Placement

PlacementSpec 包含一个稳定 AnchorId 及其推导方式、坐标系、有序 SegmentId 列表、每段的起点/宽度/边界/所有者集合/分支条件、恰好执行一次策略、覆盖/空洞策略及共享 Bit mask 策略。

Anchor 必须由唯一且静态可证明的源确定，或通过明确规定的预读获得。运行时扫描“看起来像尾部”的字节不是有效 Anchor 规则。

每个活动 Segment 都转换为绝对左闭右开 Region。Load 必须证明边界和所有权。对同时活动的任意两段，它们必须不相交，或由显式共享 Bit mask 合同证明位所有权不冲突。条件不活动的 Segment 不占用字节，除非合同明确规定。

Encode 对每个所有位恰好写一次；Decode 使用相同的活动分支和边界合同读取各 Segment。语义 Segment 顺序必须显式声明，不能从物理偏移顺序推断。子结果按 FieldId 和 InstancePath 合并，不能只依赖列表位置。

必须证明：Anchor 唯一、坐标转换正确、两两所有权兼容、恰好执行一次、Encode/Decode 边界对应、未拥有的相邻位保持不变。

### 4.9 Nested Message

`Nested(MessageId, child)` 在位于父 Region 内的子 Region 中执行，并扩展词法 Scope/InstancePath。子节点不能解析兄弟字段，也不能逃逸到无关父级。返回时恢复父 Scope 和边界。

嵌套值携带声明的 MessageId。只有运行时输入有限且执行度量递减（例如剩余有界字节、显式深度预算或有限子计数）时，才接受递归嵌套。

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

## 5. 独立协议规格

### 5.1 Encode 规格

`EncSpec(P,S,C,X,B)` 成立，当且仅当：
1. X 对 S 类型正确，并满足协议发送侧值约束；
2. 必需/禁止字段及 oneof 条件成立；
3. 标量、枚举、长度、计数和 Discriminator 值均被允许；
4. B 满足协议规定的字段顺序、Bit/Byte 解释、保留位和边界；
5. 派生长度/计数与编码内容一致；
6. 编码符合规范源语义；
7. 若 Profile 要求规范化输出，则满足 Canonicalization 规则。

EncSpec 是关系，不一定是函数：协议可能允许同一值有多种字节编码。若实现选择一种规范编码，则 `CanonEnc(P,S,C,X,B)` 是 EncSpec 的独立子关系。

### 5.2 Decode 规格

`DecSpec(P,S,C,B,X,K,R)` 成立，当且仅当：
1. B 是有界线上数据，且声明了相关输入 Region；
2. 线上结构符合接收侧协议规则；
3. X 保留字段类型、FieldId、oneof 选择、重复顺序和 InstancePath；
4. 区分缺失、存在但值为零、未知和保留数据；
5. K 是声明单位下精确的消耗终点；
6. R 精确包含合同要求保留或报告的信息；
7. 只有外层边界策略允许时才接受尾随字节。

Decode 可接受域不能定义为 Encode 的像。接收规则可能接受发送方不会生成的表示，也可能拒绝结构上可编码的值。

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
ValueAdmissible(P,S,C,X) ∧ BudgetSufficientEnc(...)
 → ∃B,Qused. ExecEnc(...) ∧ EncSpec(...)

WireAdmissible(P,S,C,B) ∧ BudgetSufficientDec(...)
 → ∃X,K,R,Qused. ExecDec(...) ∧ DecSpec(...)
```

每个 repeated 字段的可接受域都必须包含 RepeatSpec 声明的方向相关基数合同。每个 Primitive 字段的可接受域都必须包含 PrimitiveSpec 声明的方向相关值域。这些是独立约束：满足线缆 Count/终止规则不代表满足基数要求；符合承载位宽也不代表符合协议值域。

Profile、Context 和资源范围之外不主张完备性。

## 6. 拒绝与错误语义

### 6.1 错误代数

至少包含以下类型错误：
- InvalidSource / ContradictoryOption；
- UnsupportedRequiredConstruct；
- UnresolvedReference / AmbiguousReference；
- MissingInvocationContext；
- InvalidStructuredValue / MissingRequiredField；
- UnknownOrAmbiguousSelector；
- TruncatedInput / OutOfRegion / TrailingInput；
- InvalidLength / InvalidCount / ArithmeticOverflow；
- InvalidConditionState；
- ResourceExhausted(resourceKind)；
- InternalInvariantViolation。

每个错误记录阶段（Load、Encode、Decode、Delegate）、可用时的稳定源/节点身份，以及可选绝对 Bit offset。InternalInvariantViolation 在定理前置条件成立时不可达，不能作为错误输入的兜底类别。

### 6.2 必须接受域与必须拒绝域

每个方向定义：
- A(u)：必须成功的输入；
- R(u)：必须拒绝的输入；
- U(u)：超出支持 Profile 或缺少必要外部假设的输入。

A 与 R 不相交。U 不得静默接受。合同必须声明 U 属于强制拒绝还是定理范围之外；公共 API 通常应拒绝不支持的必需语义。

```
∀u. A(u) ∧ BudgetSufficient(u) → Success
∀u. R(u) → Failure(requiredClass, requiredStage)
```

永远拒绝的实现不满足完备性；接受所有输入的实现不满足健全性。

### 6.3 错误优先级与原子性

多个错误同时存在时，必须定义确定的优先级。候选阶段顺序：
1. Load 静态矛盾/不支持的必需元数据；
2. 执行前必须具备的调用上下文缺失；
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

对 Profile P 中满足 PlanWF 的任意有限 Plan D：

```
∀P,D,C,Q,X,B.
 ProfileOK(P) ∧ PlanWF(P,D) ∧ ContextWF(P,D,C)
 ∧ BudgetSufficient(Q,D,C,X,B)
 → ExecEnc/ExecDec 满足独立规格、
   RejectSpec、ResourceSpec 和 Frame 不变量
```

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

证明 Sequence、BoundedRegion、Placement、Nested、Repeat 保持局部语义、Frame、边界、所有权和进展。

依赖：T2、构造器局部定理、Region 代数、进展度量。

### T4 — 规则语义

证明类型化条件求值的确定性、可用性和 Scope、方向相关 Presence、长度/计数派生、引用解析，以及未知输入的 fail-closed 处理。

依赖：类型化值/Context、T1、表达式求值器。

### T5 — Decode

证明 Decode 健全性、在 WireAdmissible 上的完备性、精确消耗、保留行为和必须拒绝行为。

依赖：T0–T4、独立 DecSpec 和 RejectSpec。

### T6 — Encode

证明 Encode 健全性、在 ValueAdmissible 上的完备性、字段/Bit 所有权、派生长度/计数一致性和必须拒绝行为。

依赖：T0–T4、独立 EncSpec 和 RejectSpec。

### T7 — 条件往返/规范化

在兼容的规范化值域上推导值往返；只在规范线上表示域上推导线上往返。若协议允许多种线上编码，则证明语义等价。

依赖：T5、T6、显式规范化和 Canonicalization 关系。

### T8 — Rust 精化

对固定 Rust 源码版本，证明其模拟抽象 Encode/Decode 关系、错误映射、安全性、预算记账和所有声明公共路径的终止性。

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
- 条件适用时的一次未知/上下文缺失见证；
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
- [ ] Load 健全性、完备性和拒绝是分离且非空泛的。
- [ ] 真实 DescriptorSet 提取和自定义选项保持性位于证明链中。
- [ ] CoreSyntax 最小、有限、类型化，且构造器语义完整。
- [ ] 每个构造器都有 Encode、Decode、Cursor/Region、失败、资源、进展和组合规则。
- [ ] Encode/Decode 规格在显式可接受域上独立定义。
- [ ] 必须接受域和必须拒绝域不相交，且都有见证。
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

前文定义了三个语义层。它们必须保持独立，否则 Load 保持性和解释器正确性可能退化为循环论证。

### 16.1 源指称语义

定义 `MeaningSource(P,S)` 为语义记录：

```
SourceMeaning(P,S) = {
  send : C × X × B → Prop,
  receive : C × B × X × K × R → Prop,
  rejectLoad : S × LoadErrorClass → Prop,
  rejectSend : C × X × EncodeErrorClass → Prop,
  rejectReceive : C × B × DecodeErrorClass → Prop,
  resourceBound : C × InputShape × ResourceBound → Prop
}
```

ResourceBound 是 §7.1 七个资源维度的上限元组。它必须记录单位，以及每个分量属于累计、峰值还是输入/输出范围。只有单位和记账模式明确时，边界才有意义。

这些字段是关系，不是可执行回调。它们由规范条款和已接受的类型化选项推导。记号 C × X × B → Prop 表示关系签名，不表示由实现计算 Boolean 的全函数。

### 16.2 Plan 指称语义

通过 §3–§4 规范化构造器的结构指称，定义：
- PlanEnc(P,D,C,X,B)
- PlanDec(P,D,C,B,X,K,R)
- PlanReject(P,D,C,input,error)
- PlanResource(P,D,C,input,usage)

MeaningPlan(P,D) 是恰好包含上述四个关系的记录。其定义递归于有限 Plan 语法和显式表达式/条件语义。它不能通过调用 Rust Interpreter、Go 实现或操作性 Exec 关系来定义。

必须区分：
- MeaningSource：协议/源合同允许什么；
- MeaningPlan：规范化通用语言意味着什么；
- ExecEnc/ExecDec：抽象解释器如何执行 Plan；
- RustRun：具体 Rust 程序实际做什么。

### 16.3 操作性执行关系

定义 `ExecEnc(P,D,C,Q,X,B,U)` 和 `ExecDec(P,D,C,Q,B,X,K,R,U)`，其中 U 是实际抽象资源用量。这些关系是 §4.1 执行状态上的小步或大步操作语义。

成功规则由构造器判断推导；失败规则产生类型化阶段/错误/观察结果。不能把操作关系简单缩写为 PlanEnc/PlanDec；二者等价必须作为定理证明。

解释器健全性：

```
ExecEnc(P,D,C,Q,X,B,U)
 → PlanEnc(P,D,C,X,B) ∧ UsageOK(U,Q)

ExecDec(P,D,C,Q,B,X,K,R,U)
 → PlanDec(P,D,C,B,X,K,R) ∧ UsageOK(U,Q)
```

解释器完备性：

```
PlanEnc(P,D,C,X,B) ∧ BudgetSufficientEnc(P,D,C,Q,X,B)
 → ∃U. ExecEnc(P,D,C,Q,X,B,U)

PlanDec(P,D,C,B,X,K,R) ∧ BudgetSufficientDec(P,D,C,Q,B)
 → ∃U. ExecDec(P,D,C,Q,B,X,K,R,U)
```

完备性以声明支持 Profile、良构 Plan、Context 和充足预算为前提；预算不足时不要求执行成功。

### 16.4 精确可观察等价

`ObsEq(MeaningSource(P,S), MeaningPlan(P,D))` 表示在相同 Profile 和合同版本下，以下各项全部成立。

**Encode 等价：**

`∀C,X,B. SourceEnc(P,S,C,X,B) ↔ PlanEnc(P,D,C,X,B)`

**Decode 等价：**

`∀C,B,X,K,R. SourceDec(P,S,C,B,X,K,R) ↔ PlanDec(P,D,C,B,X,K,R)`

**拒绝等价：** 对每种源级和操作级非法类别，源关系与 Plan 关系必须在强制拒绝类别、阶段以及合同可观察的位置/消耗行为上保持一致。若协议未规定精确错误标签，Profile 可以定义抽象错误类别，但映射必须稳定并有文档记录。

**资源等价：** Plan 可以使用保守实现预算，但不得削弱协议/Profile 的硬限制。若源层无法定义精确资源等价，T0 必须明确改为精化不等式：

`PlanUsageBound(P,D,input) ≤ DeclaredProfileLimit(P,S,input)`

必须固定不等式方向和单位。若不显式排除范围，就不能从 ObsEq 中省略资源主张。

### 16.5 可接受域与拒绝域

定义：

```
ValueAdmissible(P,S,C,X) := ∃B. SourceEnc(P,S,C,X,B)
WireAdmissible(P,S,C,B) := ∃X,K,R. SourceDec(P,S,C,B,X,K,R)
```

另行独立定义 `MustRejectEnc(P,S,C,X,e)` 和 `MustRejectDec(P,S,C,B,e))，标识规范要求 Codec 以错误类别 e 或其允许的精化类别拒绝的值/线上数据。

必须满足：

```
ValueAdmissible(P,S,C,X) → ¬∃e. MustRejectEnc(P,S,C,X,e)
WireAdmissible(P,S,C,B) → ¬∃e. MustRejectDec(P,S,C,B,e)
```

若规范有意允许重叠解释或依赖上下文分类，必须将 Context 和 Selector 纳入关系，使条件化后的域互斥。不能通过实现自行选择分支来掩盖歧义。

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
2. **Interpreter 充分性：** 在预算充足时，ExecEnc/ExecDec 实现 PlanEnc/PlanDec。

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
1. 它消耗哪些输入数据和 Context？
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

当前语义提案是有用的架构和术语基线，但尚未成为闭合的实现合同。工程评审发现及必需决策记录在 [通用设计评审](reviews/generic-design-review-2026-12-28.zh-CN.md)。

尤其不得因为公式带有全称量词，就把它们视为充分。评审必须解决 Primitive 与 Sequence 的 Cursor/地址一致性、BoundedRegion/Choice/Repeat 的精确父 Cursor 行为、Selector 和 Presence 事实获取、畸形 remainder 下的终止、Placement 分支/Gap/所有权语义、Root 输出覆盖、资源单位/记账，以及真实 DescriptorSet 到 Plan 的映射。

当前语义提案仍为 PROPOSED，尚未达到实现条件。Lean 翻译、T0–T8 证明完成，以及选择通用 Rust 验证器/TCB，不是工程设计评审的前置条件；但完整通用设计和 Owner 的明确授权，是任何 Rust 实现的必要条件。
