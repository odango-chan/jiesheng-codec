# 通用 Codec 整体推导：从协议需求到 Schema、CoreSyntax 与 ProfilePlan 实例化

[English](derivation-and-instantiation.md) · [简体中文](derivation-and-instantiation.zh-CN.md)

**状态：PROPOSED · 设计推导路线，尚未整体评审、接受或冻结**  
**适用范围：** Jiesheng 通用二进制 Codec；NAS 为首个完整分析对象，PFCP 为独立交叉验证对象。  
**本文职责：** 说明协议要求如何成为 Schema 描述、如何转换为通用语法、如何实例化为具体消息 ProfilePlan，以及每一步需要什么证据。本文不重新定义 Schema、CoreSyntax 或 NAS 规则。

---

## 1. 为什么需要这份文档

现有设计分别记录了总体架构、Schema 输入合同、NAS 源清单、语法分类、NAS 映射、CoreSyntax 语义和形式化证明目标。但它们之间缺少一条统一的推导主线。

此前工作较早提出 C1–C11，并开始讨论构造器语义、组合和 T0–T8 证明目标。这样容易让读者误以为 11 个构造器已经是既定前提，再把 NAS 规则逐项塞入其中。

正确方向应当相反：

1. 从协议标准提取必须满足的线上行为；
2. 归纳这些行为所需的描述能力；
3. 确认 Schema 能否无损表达这些要求；
4. 从 Schema 描述规则推导通用构造及其组合；
5. 将具体消息定义实例化为 ProfilePlan；
6. 独立定义并验证 ProfilePlan 的 Encode/Decode 行为。

因此，C1–C11 在完成充分性论证前只能称为**候选构造集合**。统计映射完成不等于语法充分，构造器各自有定义也不等于整体组合正确。

## 2. 设计对象与术语

必须区分以下对象：

| 对象 | 含义 | 主要问题 |
|---|---|---|
| 协议规范（Protocol Standard） | 规定消息、字段、线上编码、条件、边界和语义的规范来源 | 协议究竟要求什么？ |
| 协议需求模型（Protocol Requirement Model） | 从标准提取并结构化的需求、约束、方向、适用范围和来源 | 如何完整、无歧义地记录要求？ |
| Schema 描述语言（Schema Language） | Protobuf Descriptor、类型化 Custom Options、Registry 等构成的机器可读描述机制 | 如何表达需求？ |
| 协议 Schema 实例（Protocol Schema Instance） | NAS 等协议使用 Schema Language 编写的具体消息、字段和规则 | 当前 NAS Schema 实际描述了什么？ |
| CoreSyntax Grammar | 构造器、类型化参数、良构与组合规则的语言定义 | 允许哪些通用表达？ |
| CoreSyntax IR | Schema 无损 Lowering 后的协议无关中间表示 | 源描述如何规范化表达？ |
| ProfilePlan | 将一个或多个具体消息/值定义编译、解析引用和实例化后的不可变执行计划 | 对这个具体消息，执行结构和参数是什么？ |
| 执行语义（Execution Semantics） | Load、Encode、Decode、Reject、Resource 的独立合同 | ProfilePlan 如何被正确执行？ |
| 实现（Runtime） | 按合同执行的 Rust 引擎 | 实现是否精化独立合同？ |

**特别注意：**

- Protobuf 是 Schema 描述和结构化值的基础，不是 NAS/PFCP 线上编码格式。
- NAS Schema 是 Schema Language 的一个实例，不是 CoreSyntax。
- CoreSyntax 是通用中间语法，不是某个 NAS 消息的执行计划。
- ProfilePlan 是带有具体消息身份、参数、引用、边界和来源的编译结果，不是新的手写协议定义。
- Encode 和 Decode 分别有独立合同，不能用往返成功代替两者的正确性定义。

## 3. 总体推导链

```
协议标准 / 版本 / Profile
          │
          ▼
A. 协议需求提取与分类
          │ 需求 ID、条款来源、方向、边界、约束
          ▼
B. Schema 描述能力
          │ Protobuf 类型 + Custom Options + Registry
          ▼
C. 具体协议 Schema 实例
          │ NAS 消息、IE、字段、规则、Layout
          ▼
D. Load 编译与无损规范化
          │ 类型检查、引用解析、来源保留、拒绝不支持项
          ▼
E. CoreSyntax
          │ 通用构造及其组合
          ▼
F. 消息/值实例化
          │ 具体参数、作用域、分派、边界和来源
          ▼
G. 不可变 ProfilePlan
          │
          ├───────────────┐
          ▼               ▼
       Decode            Encode
          │               │
          ▼               ▼
   Wire → Value       Value → Wire
          │               │
          └────独立合同与证据────┘
```

这条链中有三个不同的转换边界：

1. **协议标准 → 需求模型：** 人工分析和标准核对。输出的是可追踪的协议要求，不是自动从 Protobuf 猜协议。
2. **Schema → CoreSyntax：** Load 编译/Lowering。输出协议无关的规范化语法，必须保留所有线上相关语义，无法保留时拒绝。
3. **CoreSyntax + 具体定义 → ProfilePlan：** 消息实例化。将可复用的语法模板绑定到具体消息、字段身份、引用、参数和作用域，生成可执行的不可变 ProfilePlan。

具体实现可以在一次 Load 中完成后两步，但设计合同和验收证据必须将两步区分。

## 4. 阶段 A：从协议标准提取需求

### 4.1 不从现有 Schema 字段反推协议

需求分析以适用的协议标准、版本和 Profile 为依据。现有 Schema、Go Codec 和测试样本是待核对对象或辅助证据，不能取代标准。

每条需求至少记录：

- 稳定 Requirement ID；
- 标准文档、版本、条款和适用条件；
- 消息/字段/IE 身份；
- 发送方向、接收方向或双向要求；
- 线上表示：位宽、字节序、字段顺序、标识、长度、计数、边界；
- 出现条件、分支条件和依赖事实；
- 重复、嵌套、Placement、共享位或保留要求；
- 非法输入、未知值、缺失信息和错误处理要求；
- 是否影响字节边界、值解释、信息保留或仅影响上层语义；
- 当前证据、未决解释和责任状态。

### 4.2 需求分类不能与构造器分类混为一谈

先按协议行为分类，不预设构造器数量。建议至少检查以下维度：

| 需求维度 | 典型问题 |
|---|---|
| 原子表示 | 位、字节、整数、枚举、保留常量如何表示？ |
| 顺序与区域 | 字段顺序如何确定？谁限定子区域？ |
| 分支与识别 | 如何识别消息、IE、oneof 或替代编码？ |
| 出现性与条件 | 字段何时必须、可选或禁止出现？条件依据何时可用？ |
| 重复与集合 | 数量如何确定？是否有序、可重复、可乱序？ |
| 定位与共享 | 字段是否按顺序排列？是否共享字节或位？ |
| 嵌套与作用域 | 引用指向哪个消息实例、祖先或重复项？ |
| 保留与委托 | 未知或不解释内容是否必须原样保留？委托边界在哪里？ |
| 跨字段约束 | 多个字段之间有哪些一致性、互斥或配对要求？ |
| 资源与进展 | 是否有明确的终止、最大深度、长度和计数界限？ |

同一协议要求可能涉及多个维度；同一维度也可能需要多个通用构造的组合。分类的目的在于完整理解需求，不是直接宣布一个构造器。

### 4.3 阶段 A 的输出

输出协议需求台账和需求分类说明。每项需求必须有标准来源或明确标为待核实。不能因 Schema 已存在相应字段就自动判定需求已被正确转录。

## 5. 阶段 B/C：Schema 描述语言与协议实例

### 5.1 两个层次

Schema 描述语言是描述机制，包括：

- Protobuf 消息、字段、枚举、类型和结构关系；
- 类型化 Custom Options；
- 版本化 Registry 和规则负载；
- 规则引用、来源和生成/校验约定。

协议 Schema 实例则使用该机制描述某个协议的具体内容。例如 NAS 的消息、IE、字段、格式、规则和 Layout。

两者必须分开评审：

- Schema Language 是否有能力表达某类协议需求？
- 现有 NAS Schema 是否正确使用了这些能力？
- Schema 实例是否缺少协议要求、出现冲突或含糊？
- 需要新增通用描述能力，还是只需要修正具体协议实例？

### 5.2 Schema 的最小完整性要求

每项线上相关信息必须被保留为类型化、可追踪的描述，或者在 Load 阶段明确拒绝。至少覆盖：

- 字段身份、承载类型/可表示性、方向相关的 Encode/Decode 值域、条件 Guard 和显式 Presence；
- 声明顺序和结构关系；
- 线上宽度、位序、字节序、标识和格式；
- 长度、计数、前缀/后缀及测量区域；
- 条件表达式、方向、依赖和事实可用时机；
- Choice/oneof/selector；
- Repeat 终止条件、方向相关元素基数、执行 iteration 限制和进展；
- Placement、锚点、位掩码和所有权；
- Nested、Scope 和引用；
- 未知/不透明内容保留和 Delegate 合同；
- 标准来源、Schema 版本、规则版本和原始来源信息。

不能从 Protobuf optional 推导线上字段可选，也不能从字段类型或剩余字节猜测协议边界。

### 5.3 对现有 Schema 的处理原则

先映射和核对，不先重写 Schema。只有证明某项规范要求不能被现有描述和无损规范化表达，才提出最小修订。修订必须单独说明标准条款、受影响元数据、兼容性和迁移影响，并独立评审。

## 6. 阶段 D：Schema 到 CoreSyntax 的编译

这是从协议描述进入通用引擎的边界。

### 6.1 编译器职责

Load 编译器至少完成：

1. 读取 DescriptorSet、类型化选项、Registry 和版本信息；
2. 保留未知选项的原始信息及来源，或在信息已丢失/无法分类时拒绝；
3. 为消息、字段、IE、规则和重复实例建立稳定身份；
4. 校验类型、值域、规则负载和引用目标；
5. 解析规则依赖、方向、Scope 和事实可用时机；
6. 将源描述转换为规范化 CoreSyntax；
7. 对边界、所有权、分支互斥、重复进展和资源静态约束执行检查；
8. 保留源位置、标准条款、Schema 版本和规则 ID；
9. 生成 CoreSyntax IR，再完成 Profile/消息实例化并生成 ProfilePlan；任一阶段失败均返回可定位的类型化 Load 错误。

Load 不得通过猜测、丢弃未知字段、静默采用默认值或放宽条件来“尽量成功”。

### 6.2 源描述处理方式

对每项影响线上语义的源定义，必须给出一个处理方式。源描述正确性单独记录，见 §15.3：

| 处置 | 含义 |
|---|---|
| Direct | 直接映射为现有 CoreSyntax 构造或参数 |
| Normalize | 通过确定性、无损的规范化转换表达 |
| Generic gap | 现有构造及组合无法表达，需要论证扩展通用语法 |
| Delegate | 内容交给外部合同处理，但长度、边界、所有权和错误接口明确 |
| Unsupported | 在指定阶段明确拒绝，不宣称支持 |

不能把“option 类型存在”“规则 ID 可解析”“Load 成功”当作运行时支持的充分证据。

### 6.3 转换正确性

每个转换规则需要记录：

- 源输入和适用前提；
- 目标 CoreSyntax 结构；
- 保留的事实、顺序、边界、位所有权和值域；
- 新增或派生的事实及其来源；
- Encode 和 Decode 两个方向的解释；
- 失败条件和拒绝阶段；
- 正例、反例和边界例；
- Requirement ID、Schema 源位置和目标节点 ID。

转换不得将源中不同的合法语义合并成同一个目标行为，除非有明确的等价证明。

## 7. 阶段 E：推导并审查通用 CoreSyntax

### 7.1 候选 C1–C11

当前候选集合如下。该表是审查起点，不是已接受的充分性结论。

| 候选 | 构造 | 当前要覆盖的需求 |
|---|---|---|
| C1 | Primitive | 基础位/字节/数值表示 |
| C2 | Sequence | 顺序组合和状态传递 |
| C3 | BoundedRegion | 长度、区域和边界 |
| C4 | Choice | 分支选择 |
| C5 | Presence | 条件出现 |
| C6 | Repeat | 列表、计数和重复 |
| C7 | Placement | 定位、共享位和区域所有权 |
| C8 | Nested | 嵌套结构和实例作用域 |
| C9 | OpaqueBytes | 不解释字节的保留 |
| C10 | Delegate | 外部结构委托 |
| C11 | Dispatch | 消息/IE 识别和分派 |

这些构造是否应拆分、合并、参数化或增加，必须由需求和组合反例决定。

例如，跨字段一致性可能是 Sequence 作用域出口处的零消费断言，不一定是独立的线上布局构造。可选 IE 集合也不能仅凭 Repeat + Dispatch 就认定已解决；还必须明确乱序、重复、未知项、原始顺序保留和结构字段投影。



#### C1–C11 与双平面模型的关系

C1–C11 仍然是当前执行候选项的名称，不能理解为 ASN.1 抽象类型。目标映射由 [semantic-contracts.zh-CN.md](semantic-contracts.zh-CN.md) 第 2.7.11 节唯一负责。

| 候选 | 当前执行职责 | 目标模型解释 |
|---|---|---|
| C1 Primitive | 在有界区域中读写一个类型化载体值 | TypeExpr 叶子类型 + PrimitiveEncoding WirePlan |
| C2 Sequence | 按顺序传递 Cursor/状态并组合 | Sequence(Component*)；连续线缆布局时使用 SequenceLayout |
| C3 BoundedRegion | 建立并执行子区域边界 | Region WirePlan；子 TypeExpr 不变 |
| C4 Choice | 选择并执行一个候选分支 | Choice TypeExpr + ChoiceLayout Selector/分支映射 |
| C5 Presence | 条件执行或省略子节点 | Component.PresenceSpec + 父布局包含规则 |
| C6 Repeat | 按终止/基数/限制迭代元素 | SequenceOf TypeExpr + SequenceOfLayout |
| C7 Placement | 定位分段并执行位所有权检查 | 作用于现有 Component 的 Placement WirePlan |
| C8 Nested | 进入有界子结构并隔离实例 Scope | TypeRef 或内联组合 TypeExpr + 有界子计划和 InstancePath |
| C9 OpaqueBytes | 保留不解释的有界字节 | OctetString TypeExpr + Opaque 保留/解释策略 |
| C10 Delegate | 对精确有界切片调用外部 Codec | 接口声明的 TypeExpr + Delegate WirePlan |
| C11 Dispatch | 按协议键选择 ProfilePlan 入口 | ProfilePlan.DispatchTable，不是值级 TypeExpr |

该重新归类尚未裁定所有旧节点能否从规范化执行语法中移除。Presence 移除、Choice/Dispatch 规范化以及 TypeRef/Nested 等价性，都需要可观察行为保持性论证。迁移义务在 semantic-contracts.zh-CN.md 第 2.7.13 节明确标记为 OPEN。

概念实例化顺序也应相应调整：先分类抽象类型和 Component；再附加方向相关约束和 Presence；然后推导 Wire Binding 和边界；最后构建执行 WirePlan 并绑定 ProfilePlan DispatchTable。不要从给每个源项目分配一个 C1–C11 节点开始。

### 7.2 充分性必须回答的问题

对每条协议需求：

1. 能否由一个构造直接表达？
2. 若不能，能否由多个构造无歧义地组合表达？
3. 组合是否保留原始顺序、存在性、边界、位所有权和未知信息？
4. 所需事实在执行到该节点时是否可用？
5. Encode 和 Decode 是否都能表达各自独立的合法行为？
6. 是否有任何输入会导致歧义、无法终止、越界或静默丢失信息？
7. 是否存在同一需求被多个构造重复拥有或互相矛盾？

无法给出明确答案的需求，不得标记为已覆盖。

### 7.3 不要把不同层次的数量相加

当前 NAS 盘点中的 7 种外框、9 类规则、9 种 Layout 步骤和 11 个候选 CoreSyntax 构造，属于不同抽象层次。它们不是 30 种并列语法，也不能通过数量对比证明充分性。

## 8. 阶段 F：从 CoreSyntax IR 实例化为 ProfilePlan

### 8.1 CoreSyntax 与 ProfilePlan 的区别

CoreSyntax 定义通用构造的种类、参数类型和组合规则。它可以包含可复用的子计划或模板。

ProfilePlan 的规范结构、生命周期和不变量由 [semantic-contracts.md](semantic-contracts.zh-CN.md) §2.4 唯一负责。以下清单只总结实例化流程必须完成的绑定，不构成第二份 ProfilePlan 合同。

针对一个具体协议 Profile，实例化至少绑定：

- 具体消息/IE/字段身份；
- 具体字段类型和值域；
- 具体顺序和分支映射；
- 具体长度、计数和边界来源；
- 具体条件表达式及事实引用；
- 具体 Scope 和重复实例身份；
- 具体 Placement 坐标、段和所有权；
- 未知/不透明数据策略；
- 来源追踪和 Profile/Schema/Registry 版本。

ProfilePlan 的不可变性和每次调用状态隔离由 [semantic-contracts.md](semantic-contracts.zh-CN.md) §2.4 规范性定义。

### 8.2 实例化流程

对于一个消息定义，按以下概念流程推导。先分类抽象值，再决定线缆执行节点：

1. 选择适用的协议消息定义及其标准依据需求。顶层消息选择键属于 ProfilePlan 路由，不要立即将其 Lowering 为值级 Choice。
2. 解析源字段、可复用定义、稳定 FieldId 和已声明的类型身份。
3. 将每个抽象值分类为 Boolean、Integer、Enumerated、BitString、OctetString、Null、Sequence、Choice、SequenceOf 或已声明的 TypeRef。必须依据协议语义说明类型选择理由。
4. 建立 Component，并附加方向相关 PresenceSpec、值/结构约束、来源追踪和跨字段关系。
5. 解析 Conditional Presence 和受条件约束字段的事实依赖及可用时机。必要时声明预读或延迟检查；无法解决的线缆定界依赖必须拒绝。
6. 独立推导 Wire Binding：Primitive 宽度/位序、Identifier/Selector 提取、Length/Count Determinant、Region 起点、计入规则和精确边界。
7. 构建 WirePlan 组合：连续 Cursor 顺序使用 SequenceLayout；消息内部候选项使用 ChoiceLayout；重复值使用 SequenceOfLayout；有界内容使用 Region；定位/共享位分段使用 Placement。
8. 为嵌套值绑定 TypeRef/共享子计划和词法 InstancePath 规则。外层 Length/Tag/Identifier 封装必须与被引用类型分开。
9. 仅当内部值有意不解释时使用 OpaqueBytes。只有真正调用另一个 Codec 且具有显式接口合同，才使用 Delegate。
10. 构建并校验 ProfilePlan.DispatchTable，包括键唯一性、别名、未知选择器策略，以及 Encode 中 MessageId 到 Selector 的映射。
11. 执行 Load 静态检查：类型/引用良构性、Component 身份、条件事实可用性、Region 边界、位所有权、Cardinality、进展和资源限制。
12. 输出不可变 ProfilePlan，完整保留来源，并分别表示 TypeExpr、Component/Constraint、WirePlan 和 Dispatch。

这是概念推导顺序，不是强制的内存树形或执行顺序。Selector 预读、事实依赖和定位分段可能需要依赖图。语义合同必须定义这些依赖，不能混淆 TypeExpr 和 WirePlan。

### 8.3 ProfilePlan 实例的验收

每个代表性消息至少提供：

- 原始协议要求及条款；
- 源 Schema 片段；
- 转换后的 CoreSyntax；
- 最终 ProfilePlan 的结构化表示；
- 关键字段的身份、边界、Cursor、事实依赖和所有权；
- Decode 跟踪及结果；
- Encode 跟踪及结果；
- 非法、未知、缺失、重复、截断和边界反例；
- 源到 ProfilePlan 的双向可追踪关系。

至少选取固定顺序消息、含长度/条件/重复元素的消息，以及含共享位/Placement/嵌套结构的消息。具体消息选择应从固定 NAS 基线中按覆盖价值决定，不能为了展示而虚构 Schema 特性。

## 9. 阶段 G：ProfilePlan 的独立执行合同

ProfilePlan 实例化完成后，才讨论其执行行为。

- **LoadSpec：** 哪些源描述受支持，如何生成 ProfilePlan，何时拒绝。
- **DecSpec：** 给定有界 Wire 输入和上下文，允许产生什么结构化值、消费终点及保留信息。
- **EncSpec：** 给定结构化值和上下文，哪些值可发送、允许产生什么 Wire 输出。
- **RejectSpec：** 非法、歧义、不支持、截断和矛盾输入在哪个阶段拒绝。
- **ResourceSpec：** 每阶段的限制、累计用量、峰值、进展和终止行为。

Decode 不能从“还剩字节”推断可选字段存在。Encode 不能仅凭字段默认值推断线上省略。未知、缺席、出现但为零、事实尚不可用和畸形必须保持区别。

## 10. NAS 首轮分析的当前基线

当前本地 NAS Schema 基线记录于 `examples/NAS/`。来源提交为 `73b5a7cba27c92217933cec87d414cf408812888`，Schema 2.4.0、Registry v8（833 条规则），58 个消息、177 个结构完整的 IE 定义。DescriptorSet SHA-256 为：

`858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca`

现有语法盘点还记录：

| 层次 | 盘点结果 | 解释 |
|---|---:|---|
| 合同入口 | 6 类 | Schema 自定义选项的入口类型，不是 6 个 CoreSyntax 构造 |
| 消息 | 58 个 | NAS 协议实例 |
| IE 定义 | 177 个 | 可复用 IE 定义 |
| 外框 | 7 种格式 | 另归为 5 类、9 种合法组合；属于外层 Wire 结构 |
| 规则 | 9 类、833 条 | 规则种类与规则实例数 |
| Layout | 9 个声明步骤种类 | 205 个 Layout 中共 905 个递归步骤；当前观察到 7 种步骤 |
| CoreSyntax | 11 个候选构造 | 通用语法假设，尚未证明充分 |

这些数字跨越不同层次，不能相加。统计说明盘点范围，不代表协议条款已经逐条复核，也不代表 833 条规则均可执行。

当前已记录的限制必须保留：

- 规则就绪状态：EXECUTABLE 458、DELEGATED 114、SEMANTIC_ONLY 258、INCOMPLETE 3；
- 三条 INCOMPLETE 规则仍需处理其协议边界/结构问题；
- 258 条 SEMANTIC_ONLY 外部上下文条件不能被当作已解决的线上字节条件；
- Schema 结构验证 PASS=10017、FAIL=0、SKIP=73、PARTIAL=0 仅是 Schema 结构证据；
- 完整 NAS 二进制 Decode/Encode Runtime 尚未实现；
- rights_status 仍为 review-required。

详细数量、引用关系和规则/步骤映射由 [Grammar Coverage](grammar-coverage.md) 及其源清单负责；NAS 每条源定义的处置和就绪状态由 [NAS Schema Mapping](../../validation/nas/nas-schema-mapping.md) 负责。本文不复制其逐条明细。

## 11. 现有 NAS 映射表应如何阅读

当前已有的映射是**候选 Lowering 关系**，不是充分性结论：

| NAS 来源结构 | 当前候选通用表达 | 必须继续验证 |
|---|---|---|
| V/固定宽度字段 | Primitive，按顺序时由 Sequence 提供 Cursor | 位序、值域、Presence、精确消耗 |
| TV/TLV/LV 等外层格式 | Primitive + Sequence + BoundedRegion，按具体格式组合 | 标识/长度所有权、长度单位、前缀是否计入、尾部策略 |
| ONE_OF_VARIANT | Choice | Selector 来源、分支互斥、未知分支策略 |
| CONDITIONAL / CONDITIONAL_BLOCK | Presence + Condition，必要时加作用域出口断言 | 事实来源、方向、未知依赖、跨字段一致性 |
| REPEATED_ELEMENT | Repeat，可能组合 Nested/Dispatch | 顺序、乱序、重复、计数/终止、未知项保留 |
| PLACEMENT | Placement | 激活条件、位所有权、共享字节、Gap 和方向差异 |
| 嵌套消息/IE | Nested + Scope | 父边界、引用实例身份、递归终止 |
| DELEGATED_STRUCTURE | OpaqueBytes 或 Delegate，外加明确边界 | 是否真正理解内部值、错误/资源合同、原样保留 |
| 消息/IE 识别及别名 | Dispatch | 键唯一性、别名归一、接收和发送映射是否独立 |

例如，TLV 不能被永久定义为一个新的通用构造器，也不能不加区分地宣称所有 TLV 都是完全相同的组合。必须对具体 NAS 格式核对标识宽度、长度宽度、长度测量范围、IE 内容、边界和方向行为，再选择构造及参数。

## 12. PFCP 的独立交叉验证

PFCP 是第二个协议样本，不是 NAS 映射的附录。

PFCP 必须从适用标准和自己的 Schema/元数据独立提取需求。对每项 PFCP 需求，重复相同的追踪流程：

`Protocol Requirement → PFCP Schema → CoreSyntax → ProfilePlan → EncSpec/DecSpec`

每项 PFCP 能力归类为：

- 已由 NAS 推导且假设完全一致，可直接复用；
- 通过现有构造组合表达，但需新增参数或实例化规则；
- 暴露了通用语法缺口，需要论证扩展；
- 属于协议适配或有界 Delegate；
- 在当前支持范围内明确不支持。

不能因为名字相同就复用语义，也不能因为 PFCP 有一个 NAS 没有的字段就新增通用构造。只有独立需求和反例能证明抽象缺口。

## 13. 从需求追踪到正确性证据

建立一份统一追踪关系：

`Requirement ID → Standard Clause → Schema Source → Lowering Rule → CoreSyntax IR Node → ProfilePlan/MessageEntry → EncSpec/DecSpec → Rust Contract → Tests / Proof`

每一条边都需要独立证据：

| 关系 | 需要证明/检查的内容 |
|---|---|
| 标准 → 需求模型 | 标准条款解释正确，范围和方向完整 |
| 需求 → Schema | Schema 表达了所有线上相关要求，没有误记、漏记或不当默认 |
| Schema → CoreSyntax | 转换无损、确定、类型正确；不支持项明确拒绝 |
| CoreSyntax → ProfilePlan | 消息身份、参数、引用、Scope、边界和来源绑定正确 |
| CoreSyntax 组合 | 组合保持边界、所有权、事实可用性、进展和资源不变量 |
| ProfilePlan → DecSpec/EncSpec | 两个方向分别满足独立协议合同 |
| 规格 → Rust | Rust 状态转换精化抽象合同 |
| 规格 → 测试/证明 | 正向、负向、边界、组合和必要的形式化义务覆盖声明范围 |

后续 T0–T8 应从这条证据链导出。T0–T8 不能反过来替代协议需求分析、Schema 充分性或 CoreSyntax 推导。

形式化证明的对象也必须分层：源描述的有效性、转换保真、构造器局部性质、组合闭合、独立 Encode/Decode 性质和 Rust 精化，不应统称为一个“Codec 完备性证明”。

## 14. 设计阶段的退出条件

只有以下事项全部完成或被明确排除并说明理由，才能提交整体设计接受评审：

1. NAS 声明范围和适用标准版本明确；
2. 协议需求台账有来源、有方向、有边界，未决项明确；
3. Schema 描述语言能力与具体 NAS Schema 正确性分别审查；
4. 所有线上相关源选项、字段元数据、规则和 Layout 均有唯一处置；
5. 每类源结构有明确的 Schema → CoreSyntax 转换合同；
6. C1–C11 已经由需求和组合反例重新论证，必要时调整；
7. 可选 IE 集合、跨字段一致性、未知信息保留、乱序和重复等组合问题有明确合同；
8. 代表性消息完成 Schema → CoreSyntax → ProfilePlan 的逐层实例化；
9. Load、Encode、Decode、Reject、Resource 合同彼此一致；
10. PFCP 独立需求盘点和复用/差异分析完成；
11. 中英文文档、术语、公式、数量和证据互相一致；
12. 独立整体评审通过，Owner 明确接受。

本清单完成前，不能声称 C1–C11 已充分、NAS 已完整支持、通用 Codec 已证明正确，或可以开始 Rust 正式实现。

## 15. 文档职责与依赖

本文是“从协议需求到 Schema/CoreSyntax/ProfilePlan 的端到端推导流程”的唯一所有者。其他文档按以下边界协作：

| 文档 | 唯一职责 | 本文如何使用 |
|---|---|---|
| [Architecture](architecture.md) | 目标、生命周期、组件和阶段门禁 | 提供系统边界 |
| [Schema Contract](schema-contract.md) | Descriptor、选项、来源、Load 输入和规范化约束 | 定义 Schema 输入合同 |
| [Grammar Coverage](grammar-coverage.md) | 源分类数量、规则/步骤清单和 Lowering 统计 | 提供完整分类明细 |
| [NAS Schema Mapping](../../validation/nas/nas-schema-mapping.md) | 固定 NAS 源实例的逐项映射、处置和就绪状态 | 提供协议实例证据 |
| [Semantic Contracts](semantic-contracts.md) | CoreSyntax 类型、构造器语义、组合及独立关系 | 定义目标语法的精确含义 |
| [NAS Framing](../../validation/nas/nas-framing.md) | NAS 外框、边界和具体示例 | 提供外框事实 |
| [Formal Verification](../../verification/formal/formal-verification.md) | 从规范语义定义导出证明义务 | 定义后续证明计划 |
| [Rust Runtime](rust-runtime.md) | 接受后的合同如何映射到 Rust API/状态 | 定义实现精化 |
| [PFCP Roadmap](../../protocol-roadmap.md) | NAS 后的 PFCP 顺序和范围 | 规定交叉验证次序 |

本文不复制上述文档的完整定义和明细。如果本文的推导摘要与某一所有者文档冲突，应先修订相应所有者，再同步本文。


## 15.1 设计对象与 Load 阶段的统一裁定

### 三层对象

这些对象的规范定义和不变量由 [semantic-contracts.md](semantic-contracts.zh-CN.md) §§2.4、3 唯一负责。本节只用它们说明推导流程中的边界：

| 对象 | 在本流程中的作用 | 规范定义位置 |
|---|---|---|
| CoreSyntax Grammar | Lowering 所接受的语言 | [语义合同 §3](semantic-contracts.zh-CN.md) |
| CoreSyntax IR | Schema-to-CoreSyntax Lowering 的输出 | [语义合同 §2.4](semantic-contracts.zh-CN.md) |
| ProfilePlan | 实例化和静态检查后的 Load 最终结果 | [语义合同 §2.4](semantic-contracts.zh-CN.md) |

### ProfilePlan 粒度

Load 是唯一公共加载操作。内部阶段依次为 Descriptor 前端、Source Contract 校验、Schema→CoreSyntax IR、IR→ProfilePlan。对外只返回 Loaded(ProfilePlan) 或类型化 LoadError。IR 可供诊断、审计和测试导出，但不是第二个公共 API。

V1 为选定 Profile 加载一个 ProfilePlan。其具体内容、共享子计划规则、CallState 隔离、DAG 限制和递归 Schema 策略均由 [semantic-contracts.md](semantic-contracts.zh-CN.md) §2.4 唯一负责。推导流程必须在 Load 成功前完成所有选定消息入口和共享引用的绑定。

### Load 内部阶段合同

| 阶段 | 输入 | 输出 | 失败示例 |
|---|---|---|---|
| Descriptor 前端 | DescriptorSet 原始工件 | 保留未知选项与来源的 Descriptor Graph | 未知扩展字节丢失 |
| Source Contract 校验 | Descriptor Graph、Options、Registry、Profile | 已验证 SourceContract | 类型、版本、来源或引用不一致 |
| Lowering | SourceContract | CoreSyntax IR | 无法无损表达、未知必要选项 |
| 实例化与静态检查 | IR、Profile、Dispatch/共享结构 | ProfilePlan | 消息键冲突、引用未解析、边界/所有权冲突 |
| Load 返回 | 上述结果 | Loaded(ProfilePlan) 或 LoadError | 任一阶段失败均不返回部分可执行计划 |

## 15.2 需求提取的独立方法

需求台账必须从固定版本的规范条款出发，不得从 Schema、Go 行为或测试样本反推。每条原子需求至少记录：规范文档/版本/条款、规范性用词及原文摘录位置、适用 Profile/消息/方向、前置条件、线上字段/边界、发送端义务、接收端允许域、必须拒绝域、与其他条款的依赖/冲突、解释依据、审核状态和证据来源。

提取过程为：固定标准版本/勘误/Profile；将复合条款拆为原子要求并保留条款关系；分别解释发送义务和接收允许域（“必须发送”不自动等于“接收必须拒绝缺失”）；将条件表达为有类型谓词并列出事实来源/作用域/可用时点；明确线上表示、消费边界、未知值、重复/乱序和错误行为；对冲突、版本差异和歧义标为 Unresolved；由独立复核者对照原条款确认台账后再进行 Schema 映射。状态至少区分 Extracted、Reviewed、Disputed、Unresolved。样例只能作为见证或反例，不能成为规范依据。

## 15.3 源描述分类采用两个正交维度

原先将 Schema defect 与 Direct/Normalize 等放在同一互斥分类中的方式废止。每项源描述分别记录：

- **源正确性：** Verified / Defective / Unresolved，判断其相对于已复核协议需求是否准确、完整、无歧义。
- **处理方式：** Direct / Normalize / Delegate / Generic gap / Unsupported，判断当前通用描述和引擎如何处理。

一项可以同时是 Defective 和 Generic gap，也可以是 Verified 和 Unsupported。Generic gap 不自动授权扩展构造器；Unsupported 只表示当前 Profile 的能力边界。两个维度均允许 Unresolved。

## 15.4 Schema Language 的范围与版本

Schema Language 是有版本的描述合同，不只是 Protobuf 文件集合。它至少由 Protobuf Descriptor 子集、类型化 Custom Options、Registry 结构/引用规则、Profile 声明、来源元数据和兼容性规则组成。其自身必须定义允许的类型/基数/oneof 用法、Option 类型和默认值、Registry 唯一性与引用解析、版本兼容、未知扩展保留策略、静态校验规则及生成工件身份。

新增协议消息或字段且不改变描述能力，属于 Schema Instance 变化；新增可复用 Option/Registry 语义，属于 Schema Language/Contract 变化，必须版本化并评审；新增 CoreSyntax 构造属于通用引擎语言变化，门槛更高。不得把三类变化混为“加一个 Schema 字段”。详细源输入合同由 [Schema Contract](schema-contract.zh-CN.md) 负责。

## 15.5 NEWNAS 的独立作用

NEWNAS 是第二个 Schema 实例验证对象，不替代 NAS，也不等同于 PFCP。它检验不同 NAS 家族描述合同能否进入同一协议无关 CoreSyntax，而不要求核心增加 NEWNAS 专属分支。

固定输入为本地快照 examples/NEWNAS：来源提交 b29c833f08218cb7d8f8616739a103a0f014f582、Schema 2.2.0、NewNAS 6G UL/DL Cooperation Protocol v0.5、Registry v6（共享注册表 496 条，包含 8 条 NEWNAS 专属规则）。必须与 NAS Schema 2.4.0 / Registry v8 隔离加载，不得混用 Options、公共类型或 Registry。验证重点是 Source Contract 适配与 Lowering 通用性；不能因同属 NAS 家族就假设语义相同。来源和隔离规则以 examples/README.md 为准。

## 15.6 双向完整性检查

追踪不只检查“每条已提取需求是否找到 Schema/ProfilePlan”，还必须反向检查：标准适用范围内的规范性要求是否全部提取；Schema 是否遗漏、误译或无依据增加线上语义；是否存在没有规范依据的源描述、冲突或多余默认；每个 CoreSyntax IR 节点能否追溯到源描述或明确派生规则；IR 到 ProfilePlan 的消息入口、参数、作用域、共享子结构和边界是否正确绑定；Decode/Encode 是否分别满足协议允许域、输出域和拒绝域。

完整追踪键为：Requirement ID → Standard Clause → Schema Source → Lowering Rule → CoreSyntax IR Node → ProfilePlan/MessageEntry → EncSpec/DecSpec → Rust Contract → Tests/Proof。反向检查必须报告孤立源项、孤立 IR 节点、未覆盖需求和无依据派生项。


---

**当前裁决：** 本文建立的是新的整体推导路线，状态仍为 PROPOSED。它不改变既有构造器、Schema 或证明合同的接受状态，不启动 Rust 实现或 Lean 证明。
