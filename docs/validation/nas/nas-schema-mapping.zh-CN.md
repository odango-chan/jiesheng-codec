# 现有 NAS Schema 映射方案

[通用语法、转换与证明方案](../../design/generic-codec/grammar-coverage.zh-CN.md)

**状态：** 已核对合同、规则引用和布局清单，逐条协议语义仍待复核  
**本地基线：** `examples/NAS/`，复制自来源提交 73b5a7cba27c92217933cec87d414cf408812888  
**目的：** 在尽量减少源 Schema 修改的前提下，使用现有 NAS Schema 验证通用 Codec 设计。

[外框与转换规则](nas-framing.zh-CN.md) · [形式化验证中间盘点表](../../../references/formal-verification/nas-inventory/README.md)

## 1. 背景与范围

Jiesheng Codec 不需要重新设计一套 NAS Schema。本仓库 `examples/NAS/` 已包含完整的 5GS NAS Protobuf Schema 副本。

本文规定如何在通用设计过程中使用这份 Schema。本文不重新定义 NAS 协议语义，也不表示当前 Codec Runtime 已经支持这份 Schema。

当前固定基线如下：
- Schema 版本：2.4.0；
- 自定义选项合同：contracts/nascodec/v1/nas_options.proto；
- 规则注册表：v8，共 833 条规则；
- 消息：58 个（37 个 5GMM、1 个安全保护封装、20 个 5GSM）；
- IE 定义：177 个，结构完整；
- 消息内容行：669 行；IE 出现项：427 项；
- DescriptorSet SHA-256：858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca。

该包报告的结构验证结果为 PASS=10017、FAIL=0、SKIP=73、PARTIAL=0。这些数字只代表 Schema 验证结果，不代表 Codec Runtime 正确性。

该包还记录了 3 条 INCOMPLETE 规则、258 条标记为 SEMANTIC_ONLY 的外部上下文条件。完整 NAS 二进制 Decode/Encode Runtime 尚未实现。rights_status 仍为 review-required。

## 2. 映射目标

为每个影响线缆格式的源定义建立可追溯映射：

协议条款和 Profile
→ NAS 自定义选项、字段元数据或规则负载
→ 规范化通用 CoreSyntax
→ 独立的 Load / Encode / Decode / Reject / Resource 合同
→ 后续 Rust 设计职责
→ 验收示例和证据。

每个源项目必须分别记录两个正交维度：源描述正确性（Verified / Defective / Unresolved）和处理方式（Direct / Normalize / Delegate / Generic gap / Unsupported）。同一项可以既是 Defective，也需要 Generic gap。不得将两个维度合并成互斥分类。

处理方式定义如下：

1. Direct：由现有通用构造器直接表达。
2. Normalize：通过确定性、无损的 Load 规范化转换。
3. Generic gap：需要新增协议无关构造器，或精确定义现有构造器的扩展。
4. Delegate：负载内容由外部规范定义，但边界和字节所有权明确。
5. Unsupported：在文档规定的阶段明确拒绝。

不能因为选项消息存在，或者 DescriptorSet 能成功 Load，就将规则认定为已支持。

## 3. 源清单

### 3.1 Descriptor 和元数据层

需要联合检查以下源工件：
- packages/ca/protocol/nas/v1/ 下的 8 个 NAS .proto 源文件；
- contracts/nascodec/v1/nas_options.proto 中的公开类型化选项；
- (nas_file).rules 中嵌入的规则注册表；
- DescriptorSet 身份侧文件和 DescriptorSet 原始字节；
- 生成的 Python 类型和生成漂移检查；
- 完整 Schema 验证、规则就绪状态、一致性及覆盖率证据。

不得将生成代码当作第二份 Schema。真正的源工件是 .proto 文件和固定版本的 DescriptorSet。生成代码只是派生视图。

### 3.2 规则注册表

源合同定义了 9 种规则：

| NAS 规则类型 | 需要评估的通用设计领域 | 初始映射问题 |
|---|---|---|
| CONDITIONAL | Condition / Presence | 能否表达条件类型、依赖、方向和依赖不可用时的行为，而不引入 NAS 专用逻辑？ |
| ELEMENT_LAYOUT | Sequence / Nested / Repeat / Length / Choice / Delegation | 有序步骤、嵌套块、重复元素和显式终止能否组合式规范化？ |
| PLACEMENT | Placement / positioned regions | 能否表达锚点、分段顺序、共享八位组和精确边界？ |
| LENGTH_WIDTH | Primitive / Length | 长度宽度选择和依赖判别字段的分支能否表达为类型化参数？ |
| ALTERNATE_IEI | Choice / Dispatch | 主、备用线缆选择值能否表达，而不在核心引擎中增加 IEI 专用分支？ |
| COUNT | Count / Repeat | 计数来源、分支选择和列表关联能否通用表达？ |
| LENGTH_DERIVATION | Length / BoundedRegion | 被测量区域、起点、包含规则和条件推导能否表达？ |
| CONSISTENCY | Value constraints / cross-field relations | 这是通用关系合同、Load 约束，还是 Decode/Encode 校验规则？ |
| DELEGATED_STRUCTURE | Delegation / OpaqueBytes / BoundedRegion | 交接边界是否精确？能否保留字节而不声称理解内部语义？ |

该表是映射工作清单。“通用设计领域”一列同时列出 CoreSyntax 构造器和语义子特征。Length、Count、Condition、Scope 不构成 C1–C11 之外的顶层构造器；其表达方式以 [semantic-contracts.zh-CN.md](../../design/generic-codec/semantic-contracts.zh-CN.md) 为准。该表不表示 Jiesheng 已经支持这些构造器。

### 3.3 Layout 步骤清单

NAS Layout 语言目前定义了以下步骤：

| Layout 步骤 | 通用设计领域 | 必须明确的语义问题 |
|---|---|---|
| FIXED_OCTETS | Primitive / Reserved region | 固定值、所有权，以及该区域是实际输出还是仅用于检查 |
| FIELD | Primitive / Value bridge | 字段身份、位置、宽度、值约束和 Cursor 来源 |
| LENGTH_FIELD | Length / BoundedRegion | 前缀宽度、测量区域、是否包含前缀、溢出和父 Cursor |
| DISCRIMINATOR_OCTET | Choice / Dispatch | 选择字段所有权、消费规则和共享位规则 |
| ONE_OF_VARIANT | Choice | 分支选择、分支边界和所选值的存在性 |
| REPEATED_ELEMENT | Repeat / Nested | 元素计划、计数或终止符、进度和尾部行为 |
| CONDITIONAL_BLOCK | Presence / Condition / Sequence | 事实可用性、Absent 消费量和嵌套 Cursor 行为 |
| END | Sequence / BoundedRegion | 精确结束边界和父 Cursor 返回值 |
| DELEGATED_PAYLOAD | Delegation / OpaqueBytes | 交接边界、所有权、保留和重新输出 |

### 3.4 其他线缆元数据

映射还必须覆盖：
- 字段身份、Protobuf 类型、枚举域、数值范围、字节长度范围；
- Wire Role：Header、Spare Half-Octet、Mandatory IE、Optional IE、Decoder-only；
- IEI、IEI 宽度、IE 格式和类别、长度指示及长度宽度规则；
- 编码顺序、消息方向、可选性和条件规则引用；
- 位坐标、位宽、固定/保留位区域及跨八位组延续；
- Discriminator 类型、取值和来源（线缆类型、兄弟字段、祖先字段、嵌入式 IEI）；
- Count 和 Length Derivation 引用；
- Placement 规则引用和变长位置元数据；
- Consistency 和 Delegated Structure 引用；
- 安全封装角色、选择项和不透明负载边界；
- 规范冲突及其明确的 Validator 处理方式；
- 未知 IE 集合及其线缆位置、顺序保留规则。

## 4. 必须保留规则就绪状态

源注册表区分：
- EXECUTABLE；
- EXECUTABLE_WITH_CONTEXT（历史分类，需要检查实际语义）；
- DELEGATED；
- INCOMPLETE；
- SEMANTIC_ONLY。

映射必须保留这些区别。

特别是：
- INCOMPLETE 不能被转换为猜测出来的布局。
- SEMANTIC_ONLY 外部过程状态条件不能由基础结构 Codec 静默执行。
- DELEGATED 表示线缆边界已知，而内部负载语义属于其他规范。
- 边界已知不代表委托负载的内部语义已经得到验证。
- Load 成功不代表 Decode/Encode 已具备执行能力。

当前完整 Schema 在全量注册表中记录了 3 条 INCOMPLETE 规则，并有 258 条 SEMANTIC_ONLY 外部上下文条件。映射报告必须列出具体规则 ID 和受影响的消息、字段。不能只根据总数推断哪些消息已支持。

## 5. NAS 到 CoreSyntax 的映射交付物

需要形成机器可读映射矩阵和人工可读设计报告。

每一行必须包括：
- 稳定源项目 ID（字段路径、选项、规则 ID 或 Layout Step ID）；
- 源文件和 Descriptor 路径；
- 协议条款及合同来源；
- 源类型和相关参数；
- 拟采用的 CoreSyntax 构造器及类型化参数；
- 必要时的规范化步骤；
- Load 校验和拒绝行为；
- Encode 语义；
- Decode 语义和消费边界；
- 错误及资源行为；
- 组合依赖；
- 源描述正确性（Verified / Defective / Unresolved）；处理方式（Direct / Normalize / Delegate / Generic gap / Unsupported）；
- 正向、反向、畸形和边界示例；
- 关联设计章节和验收 ID。

第一轮盘点全部选项和规则类型。第二轮映射每条具体规则和字段出现项。不要将 833 条规则全部手工复制到正文。机器可读清单应关联到固定版本的 DescriptorSet。

## 6. 最小修改决策流程

Schema First 要求先从协议确定线上语义，再检查现有描述。错误、歧义、相互冲突的定义和缺失的执行边界都应提出源修订。即使 Load 能绕过，仍要记录缺陷和迁移影响。

提出 Schema 修改前，必须回答：
1. 哪条具体规范要求尚未表达？
2. 检查过哪些现有字段选项、规则负载或 Layout Step？
3. Load 能否对当前源定义进行确定性、无语义损失的规范化？
4. 现有通用构造器能否通过组合表达该行为？
5. 问题究竟是通用构造器缺失，还是 Jiesheng 设计尚不完整？
6. 哪种类型化修改可以消除缺陷，需要如何迁移？
7. 哪些 Descriptor、Registry、Generator、Consumer 和证据版本需要变化？

只有经过验证的源 Schema 缺陷或确定的表达能力缺口，才能成为修改理由。不能因为偏好的 Rust 类型、Runtime 实现便利或 CoreSyntax 设计不完整而修改 Schema。

任何合理的 Schema 修正都必须单独提出和评审。在明确批准并记录来源之前，保持仓库内固定副本不变。

## 7. 完成标准

满足以下条件时，映射工作才算完成：
- 每个影响线缆格式的 NAS 选项、字段元数据、规则和 Layout Step 都有明确处理状态；
- 833 条规则均被纳入清单，但不假设它们全部可执行；
- 所有外部上下文、委托和不完整情况均按稳定 ID 标识；
- 所有必要的通用构造器和组合场景都有具体 Schema 示例支撑；
- 每个通用扩展都有协议无关的理由；
- 每个 Schema 修改提议都有明确必要性和最小差异说明；
- 映射结果与 architecture.md、schema-contract.md、semantic-contracts.md 和 protocol-roadmap.md 保持一致。

这是设计交付物，不授权启动 Rust 实现。

英文源提交 [ae2d8f0e](https://github.com/odango-chan/jiesheng-codec/commit/ae2d8f0e73fa926cfa7ed9e9bc2e99e21c59281c)。
