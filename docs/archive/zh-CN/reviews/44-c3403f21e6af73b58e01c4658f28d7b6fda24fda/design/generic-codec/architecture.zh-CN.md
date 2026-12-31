# Jiesheng Codec — 总体架构

[English](../../../../../../engineering/architecture/architecture.md) · [简体中文](architecture.zh-CN.md)

**状态：** 设计基线，待评审  
**日期：** 2026-12-31<br>
**范围：** 协议无关的 Rust Codec；优先 NAS，其次 PFCP

## 1. 目标

Jiesheng 是由协议描述驱动的通用二进制编解码引擎。它加载受支持的协议描述，将线缆字节解码为结构化值，并将结构化值编码为协议字节。

核心引擎不得识别 NAS/PFCP 消息名称，也不得依赖协议专属字段身份。核心只理解通用构造器及其参数。协议适配层负责将标准和协议元数据映射到这些构造器。

成功标准是：新增一个只使用现有通用构造器的消息时，只需要正确的 Schema/Descriptor 和符合性证据。不需要新增引擎实现，也不需要重新证明整个引擎。

## 2. 设计原则

1. 核心协议无关，不包含消息专属分支。
2. 正确性由标准和独立评审的 Schema 合同定义。Go 或 Rust 的输出都不是正确性定义。
3. Encode 和 Decode 分别定义。两者可以不对称。
4. Load 检查静态属性并编译不可变 ProfilePlan。每次调用的状态属于 Decode/Encode。
5. 边界含糊、必要构造器不受支持、引用无法解析时，必须明确拒绝。
6. 每个字段、嵌套容器、重复项、委托负载和消息都必须有明确区域及消费规则。
7. 通用构造器及其组合只需建立一次正确性论证。协议 Descriptor 按这些合同进行符合性验证。
8. 微基准只用于可行性判断。端到端性能比较必须使用语义等价的真实协议负载。

## 3. 公共生命周期

### Load

输入：Protobuf DescriptorSet 及其版本化类型化自定义选项/注册表元数据。

输出：由源描述唯一标识且 Runtime 支持的协议/编码规则 Profile 对应的不可变 ProfilePlan，或类型化 Load 错误。调用方不单独传入 Profile 选择器。若源描述无法无歧义地标识兼容 Profile，Load 必须失败。

Load 必须保留字段身份、类型、存在性、顺序和影响线缆格式的元数据。它解析静态引用和作用域，编译布局及 wire-executable 条件、长度/计数规则、分发和有序游标调度；将 SEMANTIC_ONLY 条件作为类型化、不可执行的元数据保留；拒绝矛盾、歧义、不完整和不受支持的必要线缆构造。若线缆布局构造引用 SEMANTIC_ONLY 规则，则源描述无效。不得静默丢弃可能影响线缆语义的未知元数据。

[NAS-R06](../../../../design/schema/semantic-contracts.zh-CN.md#support-domain) 对声明范围实行整体准入。受限版本必须在 Load 时公开排除项。调用命中时终止且无输出。父范围须另行论证。



### 3.1 Load 内部编译阶段与输出粒度

Load 是唯一公共加载操作。内部依次完成：Descriptor 前端保真解析 → SourceContract 校验 → Schema 到 CoreSyntax IR 的无损 Lowering → IR 到 ProfilePlan 的实例化和静态检查。对外只返回 Loaded(ProfilePlan) 或类型化 LoadError。CoreSyntax IR 是内部中间表示，不是独立公共 API。

V1 的 ProfilePlan 对应一个[准入范围](../../../../design/schema/semantic-contracts.zh-CN.md#support-domain)，入口为 ROOT 或 DISPATCH。按使用点保存操作和可达排除项。共享不可变正文并显式保留来源。每次调用独占 CallState。见[冻结前评审](rust-runtime.zh-CN.md#freeze-review)。

根入口也遵循[六类构造合同](../../../../design/schema/semantic-contracts.zh-CN.md#minimal-core)。多入口 Profile 的根 C4 以 DispatchTable 为索引。各分支指定 MessageEntry 和类型化调用边。根选择与局部选择遵循同一规则。所需方向取自已验证的计划数据或可用证据。只有 C10 可调用外部 Codec。

### Decode

输入：不可变计划、有界线缆输入和资源预算。V1 不接受调用方提供的协议 Context。

输出：结构化值及合同规定的消费/保留信息，或类型化错误。

Decode 只能在当前父级边界内读取。它必须区分 Absent、零值、Unknown 和 Malformed，只执行 wire-executable 接收方向条件；对 SEMANTIC_ONLY 协议适用性元数据予以保留但不执行。它还必须保留重复项顺序，拒绝歧义封装和必需内容截断。仅在独立定界且具有声明守卫时，才可用剩余长度判断可选字段存在性。

### Encode

输入：不可变计划、结构化值和资源预算。V1 不接受调用方提供的协议 Context。

输出：协议线缆字节，或类型化错误。

Encode 只写获准活动字段和必要派生项，检查提交的断言和 wire-executable 条件。它不推测过程意图，也不执行 SEMANTIC_ONLY 适用性元数据。此类元数据保留给范围独立的协议符合性层。

Encode 独立检查发送方向的线缆可编码性，但不声称完成更高层协议适用性校验。它只写入授权区域，正确计算长度和计数，保留要求的顺序、保留位和规范化规则。失败时不得将部分输出作为成功消息返回。

不设置独立的公共 Parse 或 Validate 操作。静态检查属于 Load。依赖输入和值的检查属于 Decode 或 Encode。

## 4. 逻辑组件模型

| 组件 | 职责 |
|---|---|
| Descriptor 前端 | 无语义损失地读取 Protobuf Descriptor 和自定义选项 |
| 合同规范化器 | 将源元数据转换为协议无关的 CoreSyntax |
| Load 检查器 | 检查良构性、支持范围、引用、歧义和静态边界 |
| Plan 编译器 | 将 CoreSyntax IR 实例化为 ProfilePlan，生成 MessageEntry 及预计算的 分发和掩码 信息 |
| Wire Primitives | 提供有检查的位/字节访问、偏移、长度和有界 Cursor |
| Layout 解释器 | 执行 Sequence、固定/变长字段、Choice、重复和嵌套区域 |
| Rule 引擎 | 处理条件、存在性、计数、长度推导和作用域引用 |
| Protocol Profile | 提供基于标准的协议元数据和显式外部合同 |
| Value Bridge | 类型化 X 和受检 PB 投影，单独保留 K 与必需 R |
| Error/Resource 层 | 管理类型化错误、进度、预算和安全终止 |

这些是职责边界，不意味着每个组件都必须成为独立 Rust Crate。初期优先采用单 Crate。只有依赖方向或构建隔离确有需要时，才拆分 Workspace。

<a id="output-boundary"></a>
### 4.1 一次执行，多种视图 · 提案

生成对象可以回答“哪些值生效了”。逐位报文还要回答“这一项出现在哪里”。两次出现可以共用同一份编译类型，值也可以相同。需在 [Runtime 边界](rust-runtime.zh-CN.md#runtime-flow)保留各自身份。

```mermaid
flowchart TD
  S["Descriptor + SourceContract"] --> L["Load"]
  L --> P["ProfilePlan"]
  P --> E["Encode"]
  P --> D["Decode"]
  B["有界输入"] --> D
  D --> R["已提交的 X、K、R"]
  D -.-> T["可选采集"]
  R --> A["值适配器"]
  A --> G["Python PB"]
  G --> M["可编辑输入及断言"]
  M --> E
  E --> W["线缆字节"]
  R --> V["只读投影"]
  T -.-> V
  V --> J["JSON / 结构树 / Dump"]
```

箭头表示成功路径上的数据依赖。虚线为可选路径。[值模型](rust-runtime.zh-CN.md#value-model)区分有效内容 X、终点 K 和必需观察 R。按合同在 PB 投影之外保留 K 和 R。调用方也可直接构造全新的发送值。[格式化器](rust-runtime.zh-CN.md#formatted-output)位于 Decode 下游。它无权选分支、重试失败解析、修改结果或提供 Encode 输入。不增加公共生命周期操作或协议 Context。

[公共接口提案](rust-runtime.zh-CN.md#public-api)返回一份不可变快照。可导出新的生成对象供编辑，也可格式化查看原结果。新建生成消息可以直接进入 Encode。类型化结果、可选证据及导出对象分别管理生命期。

[格式评审](rust-runtime.zh-CN.md#format-contract)分开值顺序与物理出现顺序。五种视图共用披露裁决。[NAS、PFCP 与 NGAP 示例](rust-runtime.zh-CN.md#format-examples)仅核对输出合同，不扩大协议准入范围。

[分层转储](rust-runtime.zh-CN.md#dump-layout)按已提交证据确定物理顺序，按可见祖先链显示局部标签。解码时不从缩进推导父项。详情 JSON 保留完整路径。

[转储角色](rust-runtime.zh-CN.md#format-decision)与披露相互独立。[Python 绑定](../repository/repository-architecture.zh-CN.md#python-rust-binding)保持状态与生命期。SKILL Python 通过工作区解析 Schema 发布方的生成类型。

**排期 · 2026-12-31。** 根据 #9 和 #43，可在 #7 期间提前设计 Runtime 架构、值模型及展示方式。#8 保留自身前置条件。Phase 1–4 验收并核对两轮协议评审后才能收口 #9。第 12 节的整体设计门禁保持不变。

## 5. 源描述与执行计划

令 S 表示源 DescriptorSet 和自定义合同元数据。令 I 表示 CoreSyntax IR，D 表示最终 ProfilePlan。Load 内部先产生 I，再将其实例化为 D。编译器必须提供可追溯关系：

- 每个影响线缆格式的源字段都映射到稳定字段身份；
- 每个影响线缆格式的选项都进入 D，否则 Load 必须失败；
- 保留源顺序、存在性、oneof 成员关系和嵌套所有权；
- 每个 IR/ProfilePlan 节点都携带源位置和来源信息；
- 不得静默弱化不受支持的规则。

默认不引入第二套自由文本 DSL。首先判断 Protobuf Descriptor 和类型化自定义选项能否无歧义地表达所需构造器。只有记录了真实语义缺口和替代方案后，才能增加语法。

## 6. 状态与执行边界

引擎不跨调用保存隐式状态。一次调用可以持有 Cursor、父级结束位置、当前消息/字段实例、重复索引、条件可用的已解码值、词法作用域、有界写集合/输出和资源计数器。

不得隐式依赖上一次调用的协议历史。如果协议决策依赖会话历史，调用方必须显式提供所需事实，或在 Codec 外部处理。

子布局不得越过父级边界。子布局返回时，必须恢复父级作用域并遵守 Cursor 合同。重复执行必须有严格进度度量，例如剩余计数或剩余有界字节。

## 7. 协议适配层

**第一阶段：NAS。** NAS 涉及位级头部、共享八位组、IE 封装、条件存在、oneof/Discriminator、长度/计数推导、嵌套/重复结构、有序尾段、安全封装和方向规则。NAS 适配层将适用的 3GPP 语义和版本化 NAS 选项映射到通用构造器。它不得在核心中增加 NAS 专用解析器。

**第二阶段：PFCP。** PFCP 独立映射消息封装、IE 类型/长度、分组/重复 IE、条件规则和协议专属语义。只有构造器语义和假设一致时，才复用通用定理。NAS 字段约束和 Descriptor 事实不得直接迁移到 PFCP。

## 8. Go 参考边界

odango-chan/nas-codec 中的 Go 实现用于检查现有行为、发现边界情况、复用回归向量、执行差分测试，以及比较等价工作负载的性能。

不得用 Go 定义 EncSpec/DecSpec，不得用 Go 对抗标准来决定协议语义，不得据此引入 Go 专属抽象，也不得把输出一致当作证明。

出现差异时，应对照标准、独立评审的 Schema 元数据和明确的 Golden 预期进行分析。最终可能需要修改 Rust、Go 或 Schema。

## 9. 支持证据

每个构造器分别报告：协议条款、源表达能力、Load 行为、Decode、Encode、独立语义、Lean 定理、Rust Refinement，以及正向/反向/边界/差分测试。仅有代码分支或 Enum Variant 不代表已支持。不支持的形式必须列出并明确拒绝。

## 10. 当前状态

仓库包含首轮测量 POC。生产 Rust 架构、完整源合同、形式化语义和协议适配层仍处于设计阶段，尚未实现。初始基准不能代表端到端 NAS 性能。

## 11. 设计与实现同步

架构和 Rust 实现属于同一条可追溯合同，不能成为两套独立描述。语义变化必须先更新对应设计和验证要求，再进行实现；也可以在同一 PR 中同步更新。每项需求/构造器必须关联源 Schema 选项、CoreSyntax 语义、Rust 模块/函数和测试。Lean 映射属于可选后续证据。

如果实现与设计不一致，不得默认实现正确。应依据协议标准和已接受的源合同解决冲突，独立更新语义模型，再对齐 Rust 和测试。只有证明不改变行为的重构才允许仅修改代码。每个 PR 必须说明需求 ID、文档章节、Rust 路径、测试/证明证据和兼容性决策。参见 [通用 Codec 设计 Agent 指南](../../../../../../engineering/architecture/AGENTS.md) §12。

### 11.1 并行设计与整体验收

按[特性](../schema/language-implementation-proof.zh-CN.md)联合审查作者意图、数学关系、Rust 状态与证明义务。任一视角出现冲突，就重开受影响的记录及其调用方。在权威合同里修订，旧证据仍绑定原版本。

本提案将 #6 组合、#7 源保真、#8 独立复用和 #9 Runtime 精化视为可互相反馈的设计工作。原来的串行排期作为历史记录。#10 仍要求完整证据和独立评审。可讨论的提案可以保留能用反例区分的选项。验收前须处理全部阻断项。

[Python 对象](../repository/repository-architecture.zh-CN.md)持有已加载的计划句柄。单条有界消息使用 `codec.decode(binary)` 或 `codec.encode(value)`。[Rust 设计](rust-runtime.zh-CN.md)显式传递句柄和限制。[编译设计](../../../../design/schema/compilation-design.zh-CN.md)从版本化源确定 Profile。两种操作都不接收外部过程状态。

## 12. 整体设计门禁

必须先完成并接受完整通用设计，才能开始 Rust 实现。该门禁针对整体设计，不针对单个构造器或 Vertical Slice。

设计必须覆盖完整构造器清单、全部构造器组合、源 Schema 映射、独立的 Load/Encode/Decode/Reject/Resource 语义、Rust 接口合同、NAS 符合性范围和 PFCP 复用分析。还必须完成跨文档一致性检查和独立整体评审。Lean 定理开发是可选的后续增强，不是设计验收前提。

Primitive、Sequence 或其他局部构造器完成，不代表获得实现授权。必须由 Owner 接受完整设计，并明确授权进入实现阶段。

## 13. 总体设计目标与成功标准

Jiesheng Codec 是一套协议无关、Schema 驱动的 Rust 二进制编解码引擎。它消费 Protobuf DescriptorSet 和类型化协议自定义选项。Load 验证源描述并编译不可变执行计划。Decode 将有界协议输入转换为结构化值。Encode 将可发送的结构化值转换为协议线缆输出。

引擎使用有限、通用且可组合的线缆语义构造器。协议专属语义放在基于标准的元数据和适配层中。核心不得包含 NAS 或 PFCP 的消息名称分支或字段身份分支。

核心复用标准是：新增一个只使用已有通用构造器的消息时，只需增加或更新 Schema/Descriptor 元数据和符合性证据。不需要新增消息专属引擎实现，也不需要重新证明整个引擎。只有标准规定的线缆行为无法通过现有构造器清晰、安全地组合表达时，才允许新增通用构造器。

正确性分层建立：

1. 源 Schema 忠实记录协议要求。
2. Load 将所有影响线缆语义的源信息保留到规范化 ProfilePlan 中；无法支持或存在歧义时明确拒绝。
3. 独立的构造器和组合合同定义 Encode/Decode 行为。
4. Rust 执行符合这些合同。
5. NAS 和 PFCP 适配层符合各自协议标准。

Encode 和 Decode 独立定义。只有在假设成立的范围内，才能推导往返性质。与 Go 差分一致只是辅助证据，不是正确性定义。

只有完成全部通用构造器、类型化合同、必要组合、Schema 到 CoreSyntax 映射、Rust API/资源/错误/所有权合同、NAS 映射、PFCP 复用分析、示例/反例、中英文文档和独立整体评审后，设计才具备实施条件。Owner 必须接受完整设计并明确授权。

## 14. 现有 NAS Schema 基线与最小修改原则

NAS 并不是一个尚待建立的 Schema 目标。完整 5GS NAS Protobuf Schema 已复制到本仓库 `examples/NAS/`。它采用 Schema 2.4.0、自定义选项合同和 Registry v8（833 条规则）。来源提交、文件清单和快照身份见 [examples/README.md](../../../../../../../tests/fixtures/upstream/README.md)。设计和验证应使用仓库内固定副本，不依赖外部仓库。

该包描述 58 个消息（37 个 5GMM、1 个安全保护封装、20 个 5GSM）、177 个结构完整的 IE 定义、669 行消息内容和 427 个 IE 出现项。针对固定版本 TS 24.501 V19.6.2 的完整 Schema 结构验证结果为 PASS=10017、FAIL=0、SKIP=73、PARTIAL=0。这些结果只代表 Schema 验证，不代表 Codec Runtime 正确。

该包目前属于技术验证阶段，尚未发布或注册为 Codec Runtime。Schema 结构完整度较高，但不等于完整可执行的 NAS Codec。固定 Registry v8 中有 3 条 INCOMPLETE 规则，以及 258 条标记为 SEMANTIC_ONLY 的 CONDITIONAL 规则。直接审计确认，这 258 条全部属于更高层协议适用性元数据：172 条 Scope 为 encode，86 条 Scope 为 both，没有仅 decode 的规则。258 条均包含外部 Context Flag，但没有一条被 64 个线缆 CONDITIONAL_BLOCK 布局步骤引用。全部 64 个布局引用都指向 EXECUTABLE 规则；122 条 EXECUTABLE 条件均不包含 Context Flag。因此，这 258 条不是无状态线缆 Decode/Encode 的前置依赖。基础 Codec 必须将它们作为类型化元数据保留，但不执行。独立协议符合性层可以使用自己的状态模型评估这些条件。本审计不证明每条条件的规范正确性，也不证明 Runtime 实现正确。该仓库尚未实现完整 NAS 二进制 Decode/Encode Runtime。rights_status 仍为 review-required。三条不完整规则默认只影响条件性嵌套路径，不意味着整条消息都不支持；详见[准确影响审计](../../../../validation/nas/incomplete-rule-impact-audit.zh-CN.md)。设计和符合性矩阵必须保留这些限制。

将现有 NAS Schema 作为第一个真实协议实例。不得从头重做 NAS。不得创建平行 NAS Schema、重复元数据目录或消息专属 Codec 模型。首先将现有 .proto 源文件、自定义选项合同、嵌入式规则注册表、DescriptorSet 身份和就绪状态证据映射到通用 CoreSyntax。每个选项/规则都要分类为直接表达、无损规范化、需要通用构造器、已知边界委托、不支持/不完整，或 Schema 缺陷。

Schema First 要求先从协议确定线上语义，再检查现有描述。错误、歧义、相互冲突的定义和缺失的执行边界都应提出源修订。即使 Load 能绕过，仍要记录缺陷和迁移影响。不得为了适配偏好的 Rust 类型或不完整的 CoreSyntax 方案而修改 Schema。每项修改必须说明协议条款、受影响元数据、规范化能否保留完整合同、必要修订、兼容性影响和证据更新。固定副本保持不变。任何源修正和本地快照刷新都必须单独评审，并明确记录来源及兼容性影响。

NAS Schema 是符合性测试输入，不是通用语言本身。PFCP 必须独立盘点。只有语义假设一致时才复用通用构造器。

参考：[本地 NAS Schema 副本](../../../../../../../tests/fixtures/upstream/NAS/README.md)及[来源登记表](../../../../../../../tests/fixtures/upstream/README.md)。

英文源提交 [1a98e879](https://github.com/odango-chan/jiesheng-codec/commit/1a98e87939c15b7a207353a6d0d1c5cf35f6541b)。
