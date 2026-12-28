> **职责范围：** 本文只负责源 Descriptor、自定义选项、来源信息及 Load 输入边界。构造器执行和 Runtime 语义由 [semantic-contracts.md](semantic-contracts.md) 唯一负责。本文不重复定义这些语义。

# Schema Language、Descriptor 与 Load 输入合同

[English](schema-contract.md) · [简体中文](schema-contract.zh-CN.md)

**状态：** 设计基线，待评审  
**日期：** 2026-12-28

## 1. 源输入

初始源格式包括：
- 用于结构化消息和值定义的 Protobuf FileDescriptorSet；
- 用于线缆元数据的版本化类型化自定义选项；
- 用于识别消息和规则的协议注册表/Descriptor 元数据；
- 显式协议 Profile 和合同版本。

除非协议合同明确规定，否则 Protobuf 字段编号不是协议位偏移或 IE 标识。Protobuf 序列化也不是 NAS/PFCP 线缆编码。

前端必须保留字段身份/路径、标量/消息/枚举类型、数值约束、显式存在性、可选性、重复基数、oneof 成员关系、有意义的声明/布局顺序、自定义选项和来源信息（源文件、消息、字段、规则 ID、合同版本、协议条款）。

如果 Descriptor API 无法无损读取必要的自定义选项，Load 必须失败，或扩展前端能力。不得静默忽略。

## 2. 转换为 CoreSyntax 的 Schema 语义概念

源描述会被 Lowering 为 CoreSyntax IR。下表列出 Schema 必须表达的线缆语义概念，并非另一份构造器清单。候选 CoreSyntax 构造器及其规范语义由 [semantic-contracts.md](semantic-contracts.zh-CN.md) 唯一负责。 与 ASN.1 对齐的 TypeExpr/Component/Constraint/Presence/WirePlan 术语提案见该权威文档第 2.7 节。目前它只是目标分类；完整迁移评审前，现有构造器语法仍是执行基线。

| 构造器族 | 必须表达的概念 |
|---|---|
| Primitive | 固定位宽、八位组、有界整数、字节序列 |
| Sequence | 有序步骤和显式结束规则 |
| Length | 固定长度、前缀长度、推导长度、有界子区域 |
| Count | 固定计数、字段推导计数、标记/结束边界重复 |
| Choice | oneof/分支选择和 Discriminator |
| Presence | 必选、可选、条件存在、方向差异 |
| Condition | 基于明确可用值/上下文的类型化谓词 |
| Scope | 当前实例、父级/祖先、重复实例身份 |
| Placement | 锚点、有序分段、坐标/边界合同 |
| Nested | 带父级边界的子消息/值布局 |
| Delegate | 带明确合同的有界负载交接 |
| Dispatch | 确定性的消息/IE 选择 |

不能仅因为某协议有特殊情况就新增构造器。只有当某个可复用的线缆语义无法由现有构造器组合表达时，才新增构造器。

## 3. 条件与存在性

必须区分字段不存在、字段存在但值为零/默认值、因上下文缺失而未知，以及畸形/矛盾。

每个条件都必须声明类型化表达式、依赖项、方向（发送/接收/双向）、依赖不可用时的行为，以及依赖可用的时点。Unknown 不能等同于 False。前向依赖必须定义安全预读、影子值或延迟检查；否则 Load 拒绝计划。

Encode 和 Decode 的存在性规则独立定义。协议要求不同时，两者可以不同。

## 4. 长度、计数和边界

每条长度/计数规则都必须定义单位、宽度/范围、起点、是否包含前缀/头部/尾部、父级边界、溢出行为、零值/最大值行为，以及是否允许省略终止项。线缆 Count 是 framing/termination 事实。如果源合同证明它等于 repeated 元素数量，则其范围可以间接推出相应的基数边界。这一推导必须显式且方向正确。没有线缆 Count 时，Count Rule 不能替代独立的基数元数据。

Repeated 字段的源合同必须能够独立声明 Encode 和 Decode 两个方向的元素基数边界，每个方向均包含最小值和可选最大值。边界绑定到 repeated 字段/列表身份。不得为了表达基数而虚构线缆 Count 字段，也不得复用原本用于读取显式线缆 Count 的 Count Rule。若没有声明方向相关边界，语义默认是不增加额外协议基数限制；有限的执行/资源限制仍然适用。

源合同还必须分别表达 Primitive 的 Encode 和 Decode 值约束。每项约束标明方向、可选的消息内类型化 Guard、承载类型的允许值子集，以及规范来源。必须区分承载类型可表示范围、发送方允许值域和接收方允许值域。不能仅根据数值边界推断 Spare/Reserved 的处理；源合同必须明确这些值是拒绝、保留，还是交由上层语义处理。

嵌套区域必须获得显式有界 Region，不能越过父级读写。计数和标记驱动的重复必须有严格进度论证。如果重复步骤可能在既不消费输入、也不减少有限计数的情况下成功，则必须拒绝，或由其他已论证规则加以约束。语义基数边界与执行 iteration/resource 限制相互独立，必须分别检查。


### 4.1 候选源表示——Repeated 基数

源表示必须将基数元数据绑定到一个明确的 repeated 字段身份。协议无关的逻辑结构如下：

```
RepeatedCardinality {
  encode: CardinalityBounds
  decode: CardinalityBounds
}

CardinalityBounds {
  min_elements: Nat
  max_elements: Option<Nat>
}
```

这是逻辑合同草案，不是已经冻结的 Protobuf message 或字段编号。源 Schema 可以使用类型化字段 Option 或类型化 Registry 记录，只要 Load 能无歧义地解析到唯一 repeated 字段，并保留来源信息。

规则如下：
- Encode 和 Decode 的边界分别可选、分别校验。
- 未声明边界表示该方向没有额外协议基数限制。
- 有限 iteration/resource 限制仍然必须存在，不能从 max_elements 推断。
- 基数统计逻辑 repeated value 数量，不统计 Octet、嵌套子字段或 Count 字段自身的字节。
- [1,1] 表示恰好一个元素。即使列表只由 Length 定界、没有线缆 Count，也可以表达。
- 只有 CountRule 的语义证明 Count 等于 repeated 元素数量时，它才可能间接推出基数边界。Load 必须显式记录这一推导。

### 4.2 候选源表示——Primitive 值域

Primitive 值域约束必须携带：

- direction：ENCODE 或 DECODE；
- 可选的、基于声明的消息内事实的类型化 Guard；
- 允许值集合，使用类型化数值范围/集合或枚举值集合表示；
- 规范来源引用和稳定源身份。

同一方向下适用的约束按合取处理。Load 必须拒绝空交集、畸形 Guard、无法解析的引用，以及没有有效可用性策略的 Guard。允许值集合必须是字段承载值域的子集。

预期区别示例：

| 字段情况 | Encode 值域 | Decode 值域 |
|---|---:|---:|
| RTP Payload Type | 0..127 | 0..255 |
| Type 非 Spare 时的 Header Extension ID | 1..255 | 1..255 |
| Type 为 Spare 时的 Header Extension ID | 上层语义策略不发送该 Entry | 保留原始 Octet，由上层忽略 Entry |

最后一行不是无条件标量范围，而是条件协议行为。基础 Codec 保留结构上可读取的值；协议层决定是否忽略整个 Entry。

### 4.3 未区分方向的旧范围与迁移

现有 `value_min/value_max` 等源字段没有标明 Encode 或 Decode 方向。不得静默将其解释为仅 Encode 或仅 Decode。

未来 Schema 合同版本应按以下步骤迁移：
1. 引入带方向的类型化值域约束和 repeated 基数元数据。
2. 根据规范条款和接收行为逐项审查旧范围。
3. 只有标准分析支持时，才迁移为 ENCODE、DECODE 或明确的 BOTH 约束。
4. 未决旧范围保留为不可执行的审计元数据，或拒绝需要其语义的 Load Profile。不得猜测。
5. 只有所有受支持实例都完成评审迁移后，才废弃无方向范围。

NAS 和 NEWNAS 仍然是不同的 SourceContract。即使它们最终 Lowering 到相同的通用 Primitive 和 Repeat 语义，两者的 Options 与 Registry 也必须独立迁移。不得假定 NEWNAS 可以直接复制 NAS 的字段编号、Option 名称或 Registry 负载。


## 5. Placement

Placement 将逻辑锚点关联到有序线缆分段。它不允许通过扫描剩余字节猜测尾部字段。

Load 必须建立唯一锚点/边界、完整分支映射、恰好一次的执行规则、分段顺序、字段所有权/不重叠、有界分段长度、Encode/Decode 边界对应关系，并在无法确定时明确拒绝。

如果现有 Layout 步骤能唯一确定边界，应在 Load 时静态编译。在没有证明合法布局无法无歧义表达之前，不增加显式 Anchor 语法。缺失或含糊的边界属于 Load 错误，不允许 Runtime 猜测。

## 6. Oneof 和共享 Discriminator

必须区分结构化值选择的分支和线缆上的 Discriminator。需要明确 Discriminator 位、共享八位组所有权、合法的缺失/零值分支、未知分支行为、分支边界、Encode 选择，以及 Decode 选择和消费规则。

共享八位组所有权使用显式位范围和位序。更新一个位范围时，必须保留其他不重叠范围。

## 7. 委托负载

只有交接边界已知时才允许委托。必须指定精确区域、所需 Profile/上下文、消费字节所有权、错误传播、资源计量，以及原始字节保留/重新输出要求。不支持或无边界的委托必须拒绝。

## 8. Load 结果

Load 返回不可变 ProfilePlan（包含支持构造器清单和源来源信息），或返回类型化错误（指出源位置和失败合同）。

静态矛盾及不支持的必要构造器必须在 Load 阶段拒绝。动态事实在 Decode/Encode 阶段检查，并确保检查发生在使用之前。

## 9. 必需设计工件

冻结源合同之前，需要完成：
1. 每个构造器的语法和类型化参数；
2. NAS 所需构造器及源表达形式清单；
3. PFCP 独立初步清单；
4. 源到执行计划的保留关系；
5. 每个构造器的正向/反向示例；
6. 不支持形式及其拒绝阶段；
7. Rust 表示合同和完整验收测试规范。测试应在获准实现后执行。Lean 表示可以后续增加，不是设计冻结或 Rust 启动门槛。

协议 Descriptor 是通用语言的一个实例。如果 NAS 和 PFCP 对某构造器需要不同语义，应拆分构造器或显式参数化。不得隐藏在 Profile 专属 Runtime 分支中。

## 10. Schema、设计和 Runtime 同步

版本化 DescriptorSet 和类型化自定义选项是已接受 Schema 合同的源表示。生成工件属于派生内容，必须可复现。每个影响线缆格式的选项都必须维护稳定的需求/构造器 ID，并映射到：
- 协议条款和合同版本；
- 源 Descriptor 字段/扩展/注册表条目；
- 规范化 CoreSyntax 构造器及静态良构规则；
- 独立 Encode/Decode/Reject/Resource 语义；
- 逻辑不变量和评审证据（Lean 定理映射为可选后续内容）；
- Rust Loader/Compiler 和执行函数；
- 正向、反向、畸形和边界测试 ID。

改变线缆语义的 Schema 修改必须在 Runtime 实现前经过设计和语义模型评审。Rust 分支若解释了本文未定义的选项，属于合同缺陷，不是隐式扩展。未知的线缆相关选项必须在明确设计前 fail closed。Descriptor 格式、选项名称/类型、默认值或规范化规则变化时，必须更新映射。

## 11. 详细 Load 与规范化合同

构造器语法及其完整的方向相关数学语义由 [semantic-contracts.md](semantic-contracts.md) §§1–4 负责。该文档定义类型化身份和值、显式 Presence/Knowledge 状态、坐标系、有界 Region、Load 保持性，以及各构造器的 Encode/Decode/拒绝/资源行为。

本文仍是源元数据必须表达什么的权威合同；语义合同说明已接受源构造如何被通用模型解释。两份文档都不允许实现分支引入未记录的线上语义。两者均为提案，等待独立整体评审。

## 12. 首个详细设计示例：Wire 与连续布局

首个具体底层设计合同见 [Wire Primitives、Primitive Fields 和 Sequence](wire-primitives-design.md)。它定义 NAS 源位坐标转换、规范内部 BitPos、有界读写、初始 1..=64 位数值字段范围、共享八位组所有权、Cursor 转换、Sequence 尾部行为、Rust API 形态，以及 WIRE-001..WIRE-020 验收案例。

NAS 源坐标和内部坐标必须使用不同类型。Schema 坐标是从 1 开始的八位组编号，加上 1..8 的 LSB 位编号。规范化 ProfilePlan 使用从 0 开始的绝对 MSB-first BitPos。只在 Load 时转换一次，并保留来源信息。Rust Runtime 不得在每次访问时重新解释源坐标。

## 13. 整体设计验收与可选形式化

局部构造器完成不构成实现门禁。只有完整通用设计逻辑一致、跨文档一致、通过独立评审并获得 Owner 接受后，才能启动 Rust 实现。

Lean 定义和 T0–T8 定理证明属于可选的后续增强，不是完成或评审工程设计的前提。即使不使用 Lean，源到计划映射仍然是强制要求：每个影响线缆格式的选项都必须有类型化语义，否则明确拒绝。

新增 NAS/PFCP 消息若只使用已有构造器，只需要 Schema 符合性证据，不需要重新手写证明整个引擎。

## 14. 现有 NAS Schema 基线与最小修改

### 14.1 基线

第一个真实源实例已复制到本仓库 `examples/NAS/`。来源提交、Schema 身份和文件清单见 [examples/README.md](../../../examples/README.md)。

| 项目 | 固定值 |
|---|---|
| 本地副本路径 | examples/NAS/schema/ |
| Schema 版本 | 2.4.0 |
| 本地自定义选项 | examples/NAS/nascodec/v1/nas_options.proto |
| 规则注册表 | v8 / 833 条规则 |
| 消息 | 58 个（37 个 5GMM + 1 个安全封装 + 20 个 5GSM） |
| IE 定义 | 177 个，结构完整 |
| 内容行 / IE 出现项 | 669 / 427 |
| DescriptorSet | 当前 vendored examples 不包含此派生二进制工件 |
| Descriptor SHA-256 | 不适用于当前仅复制 .proto 源文件的 examples 快照 |
| 结构验证 | PASS 10017 / FAIL 0 / SKIP 73 / PARTIAL 0 |

这是一份结构完整度较高的 Schema，不代表 Codec Runtime 已完成。该包记录 3 条 INCOMPLETE 规则和 258 条 SEMANTIC_ONLY 外部上下文存在条件。完整 NAS 二进制 Decode/Encode 尚未实现。rights_status 仍为 review-required。参见本地 [NAS Schema 副本](../../../examples/NAS/README.md)和[来源登记表](../../../examples/README.md)。原始结构审计数据保留在 references/formal-verification 中。

### 14.2 修改前先做映射

修改 Schema 前，必须先使用现有 Schema 检验通用设计。为 833 条规则注册表中的每个影响线缆格式的自定义选项、消息/字段元数据和规则负载建立源到 CoreSyntax 映射。包括条件、外部上下文依赖、Layout Step、长度/计数推导、Placement、委托、一致性、固定/保留/共享位区域、Discriminator 和方向规则。

每个项目归入以下一种状态：
1. 直接表达；
2. 通过确定性、无损的 Load 规范化表达；
3. 需要新增通用构造器或精确扩展；
4. 在已知边界内明确委托；
5. 明确不支持/不完整，并 fail closed；
6. 已验证的 Schema 缺陷。

不能因为选项字段存在或 Load 成功就推断已支持。只有 Load、Decode、Encode、拒绝、资源和组合语义都定义后，某规则类型才算有设计支持。

### 14.3 最小修改原则

Schema First 要求先从协议确定线上语义，再检查现有描述。错误、歧义、相互冲突的定义和缺失的执行边界都应提出源修订。即使 Load 能绕过，仍要记录缺陷和迁移影响。不得为了适配首版 CoreSyntax 或偏好的 Rust 表示而重做 Schema。不得创建平行 NAS Schema、重复规则目录或消息专属 Codec 描述。

只有映射审计证明存在规范要求缺失、语义差异无法表达、无法通过无损规范化解决的歧义/矛盾，或已验证的 Schema 正确性/来源缺陷时，才提出修订。固定副本不得静默修改。

提出修改前，必须记录协议条款、准确的 Descriptor/规则、当前表示、规范化能否保留完整合同、必要修订、兼容性影响及所需证据更新。兼容性以修订后语义正确为前提。源修订和本地快照刷新必须单独评审。未经明确授权，不得修改固定示例。

### 14.4 Schema 是符合性实例，不是通用语言

NAS 是第一个真实世界符合性实例。它用于发现通用语义缺口，但不定义通用引擎的名称或内部结构。通用模型必须在不增加 NAS 专属分支的情况下保留有效 NAS 语义。PFCP 必须独立盘点，以检验相同构造器是否仍然协议无关。

英文源提交 [1a98e879](https://github.com/odango-chan/jiesheng-codec/commit/1a98e87939c15b7a207353a6d0d1c5cf35f6541b)。



## 15. Schema Language 合同边界

Schema Language 是有版本的源描述合同。它由受支持的 Protobuf Descriptor 子集、类型化 Custom Options、Registry Schema 与引用规则、Profile 声明、来源元数据和兼容性规则组成。它不等同于某一个协议 Schema 实例，也不等同于 CoreSyntax Grammar。

该合同必须明确：
- 允许的 Protobuf 字段类型、基数、显式 Presence 形式、oneof 和嵌套规则；
- 每个 Custom Option 的稳定身份、类型、允许挂载位置、必选/可选状态、默认语义和版本；
- Registry 键唯一性、负载类型、引用解析、顺序和版本兼容；
- Profile 选择，以及 DescriptorSet、Options、Registry 和协议基线之间的精确关联；
- 未知扩展的保留和 fail-closed 分类；
- 静态校验和可复现生成工件身份。

必须正确区分变化类型：使用现有描述能力新增消息/字段，属于 Schema Instance 变化；新增可复用 Option 或 Registry 语义，属于 Schema Language/Contract 变化，必须版本化并评审；新增 CoreSyntax 构造属于通用引擎语言变化，必须单独论证通用充分性。三者不能混为一谈。

NAS 与 NEWNAS 必须作为不同 SourceContract 隔离加载。固定 NEWNAS 快照为 NewNAS 6G UL/DL Cooperation Protocol v0.5 的 Schema 2.2.0 / Registry v6；固定 NAS 快照为 3GPP TS 24.501 V19.6.2 的 Schema 2.4.0 / Registry v8。不得混用两者的 Options、公共类型或 Registry。精确来源和 include root 见 examples/README.md。
