# NAS Profile 设计

**状态：** 工作设计 · 提案中 · 尚未冻结。

**目的：** 将固定 NAS 源快照映射到通用 Schema Language 和语义合同。本篇负责协议专属实例化，不新增通用构造器，也不代表 NAS 二进制 Decode/Encode 已经实现。

## 1. 职责边界与阅读路径

整体分层如下：

1. [Schema 语言设计](language-design.zh-CN.md)定义作者可见的源表达和可复用类型词汇。
2. [类型体系](type-system.zh-CN.md)和[编码规则](encoding-rules.zh-CN.md)定义协议无关的候选合同；其数学含义只由[语义合同](semantic-contracts.zh-CN.md)负责。
3. 本篇 NAS Profile 记录固定 NAS 源快照和 3GPP 条款如何实例化这些合同。
4. [编译与加载设计](compilation-design.zh-CN.md)负责通用源输入与 Load；本篇只记录 NAS 专属元数据和映射要求。
5. [Language—Rust—形式化对应关系](language-implementation-proof.md)连接源描述、Plan、Rust 设计和证明义务。
6. [NAS 验证台账](../../validation/nas/nas-schema-mapping.zh-CN.md)及其机器可读摘录负责逐字段、逐规则审计证据；[形式化框架](../../verification/formal/README.zh-CN.md)负责证明方法和既有追溯台账。

通用 Runtime 不得包含 NAS 消息名称分支。NAS Profile 是解析为通用构造器的版本化源/元数据实例，不是第二套 Codec 引擎，也不是调用方提供的过程上下文。

## 2. 固定源基线与证据状态

使用仓库内固定副本 [examples/NAS](../../../examples/NAS/README.md)，来源见 [examples/README.md](../../../examples/README.md)。不得静默刷新，也不得与 NEWNAS 混用。

| 项目 | 固定基线 |
|---|---|
| 协议 | 3GPP TS 24.501 V19.6.2 |
| Schema | 2.4.0 |
| Registry | v8 · 833 条规则 |
| 消息 | 58 个：37 个 5GMM、1 个安全保护封装、20 个 5GSM |
| IE 定义 | 177 个 |
| 消息内容出现位置 | 669 个 |
| IE 出现位置 | 427 个 |
| 源合同记录的结构验证 | PASS 10017 / FAIL 0 / SKIP 73 / PARTIAL 0 |

这些数字描述源快照和结构审计，不代表每条规则都已证明正确或都能执行。该快照记录 3 条 INCOMPLETE 规则和 258 条依赖外部上下文的 SEMANTIC_ONLY 适用性条件。完整 NAS 二进制 Decode/Encode 尚未实现；权利状态仍为 review-required。Profile 设计必须保留这些限制。

不得把 833 条规则和 669 个出现位置复制进正文。权威明细仍是[规则清单](../../validation/nas/schema-rules-v8.csv)、[字段出现位置清单](../../validation/nas/schema-fields-v8.csv)和[入口/规则路径清单](../../validation/nas/schema-paths-v8.csv)。

## 3. 消息族、Header 与分派

### 3.1 消息族边界

固定快照包含 5GMM、5GSM 消息以及一个安全保护封装。Profile 必须明确：
- 协议 Discriminator 和消息族；
- 消息类型与方向；
- 普通消息与安全保护封装；
- 交给消息体的准确 Payload 区域；
- 分派键的唯一性和未知消息策略。

安全保护封装属于 Profile 层的外层封装。安全处理不能被悄悄并入通用消息体 Codec。任何 Payload 交接都必须使用明确的有界区域。

### 3.2 普通 5GMM Header 示例

普通 5GMM Header 共三个八位组：EPD（8 bits），接着是 spare（4 bits）和 security header type（4 bits），最后是 message type（8 bits）。[语言设计文档](language-design.zh-CN.md)中曾保留的位图和字段摘录属于历史解释性证据；规范的 Profile 映射仍须将固定值、位宽、位所有权和方向关联到相应 TS 24.501 条款及源字段身份。

当前摘录没有完整写明 EPD、spare 和 security header type 的固定值约束。不得根据字段名称或通用类型推断。它们仍是待结合固定源和规范条款闭合的 Profile 要求。

### 3.3 消息分派

Protobuf 字段编号不是消息类型码、IEI 或位偏移。分派必须使用明确的 Profile 元数据和协议实际 Discriminator。Load 应拒绝重复或有歧义的分派键及不受支持的消息布局，不得回退到消息名称或声明顺序。

## 4. IE 识别与使用位置分类

NAS 的 M/C/O 是协议使用位置分类，不是 Protobuf 基数、对象 Presence、布尔谓词或独立的线缆封装指令。

| 关注点 | NAS Profile 职责 | 通用权威 |
|---|---|---|
| M / C / O 分类 | 保留分类、源版本、条款、消息方向和字段出现位置 | Source 合同摄取 |
| 线缆识别 | 明确 V/TV/LV/TLV 等格式、固定位置、IEI 或 Selector | 编码规则与语义合同 |
| 对象存在性 | 在值表示中区分缺失与已出现的零值/默认值 | 类型体系与语义合同 |
| 必带关系 | 分别保留 mandatory、conditional、prohibited 或 equivalence 依据 | Condition / Presence 语义合同 |
| 过程适用性 | 保留过程谓词、作用域和规则身份 | Profile 元数据；SEMANTIC_ONLY 不由基础线缆 Codec 执行 |

不得从 Protobuf `required` 推出 M，从 `optional` 推出 O，也不能从条件引用推出 C。条件成立时必须携带字段，不代表条件不成立时一定禁止携带。未知事实不能当作假。

### 4.1 Wire Condition 与 Semantic-only 适用性

只有当条件输入来自当前消息/值，或来自明确规定的安全预读，并且具有明确线缆用途时，规则才可以控制线缆布局。这类规则可以选择分支或确定有界字段是否出现。

SEMANTIC_ONLY 条件应作为类型化协议适用性元数据完整保留，包括表达式、作用域、逻辑关系、字段身份和规则身份。基础 Codec 不执行这些条件，不读取外部过程状态、不移动 Cursor，也不选择线缆分支。审计识别出 258 条此类规则；这是职责边界，不是要求调用方补充 Decode Context 的缺口。

三条 INCOMPLETE 规则必须在受影响分支上明确标记为不支持，不能把不支持范围扩大到整条消息。具体影响路径和条件覆盖由 [INCOMPLETE 影响审计](../../validation/nas/incomplete-rule-impact-audit.zh-CN.md)负责。

<a id="nas-r01"></a>

### 4.2 NAS-R01 · 带标识 IE 的接收与局部恢复 · 提案

依据 [TS 24.501 V19.6.2 §7.1–7.8、8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=773) 及 [TS 24.007 V19.5.0 §11.2.4–5、11.4.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=115)。范围是经过外层处理的完整有界 5GMM/5GSM 消息。在消息入口绑定方向和接收角色。双向入口需要按角色绑定，或证明两者结果相同。STATUS 生成、阈值处理、状态变更与安全处理留在 Codec 之外。

**识别。** 单独处理强制部分的 V/LV/LV-E。对 T/TV/TLV/TLV-E，先解析本地主键或别名。位置错误的已知 IE 仍按自身格式定界，包括固定 TV 宽度。未知外层 IEI 使用下表十六进制规则。CR 表示必须理解。

| 作用域 | 键 | 区间长度（八位组） | CR |
|---|---|---|---|
| 5GMM / 5GSM | `80–FF` | 1 | 否 |
| 5GMM / 5GSM | `00–6F` | 2 + L8 | `00–0F` |
| 5GMM / 5GSM | `70–7F` | 3 + L16 | `7E–7F` |
| §9.11.3.98 | `00–FF` | 3 + L16 | `7E–7F` |

L8、L16 表示无符号值长度，单位为八位组，L16 高字节在前。按实际 IE 类型判定 CR。Type 6 IE 容器有独立的 IEI 空间和名次计数器，不继承外层单字节捷径。该容器规则不推广至所有 TLV-E。

**按条款优先序处置。** 在整条消息内保持 §7.1 优先序。单独诊断 §7.2–7.4。协议错误竞争时暂存判定，直到确定最高适用优先级。较早的条件错误不能掩盖后续可安全识别的必选错误。只在已确认的区间内继续检查，保留足够预算，不为比较错误猜测边界。网络侧候选绑定采纳规范建议，在允许选择时选用丢弃路径。须区分建议与本地选择。

| 依据 | 条件 | 接收动作 |
|---|---|---|
| §7.5 | 强制部分错误、必选 IE 缺失或语法错误、未知或乱序的 CR 项 | MandatoryInformationError。保留 §7.5.2–3 的特殊处理。Registration Request 中 EPS NAS 消息容器仅诊断存在性与长度。 |
| §7.6.1–2、7.6.4.1–2 | 未知或乱序的非 CR 项 | 跳过已定界项。双方都必须忽略未知项。忽略乱序项对 UE 为强制，对网络为建议。 |
| §7.6.3、7.6.4.3 | 已识别键重复 | 未指定可重复时采用 First(1)。允许重复时按规定次数及上限 N 处理。跳过超额项，不覆盖。UE 强制，网络建议。 |
| §7.7.1、7.7.3.1 | 选中的可选 IE 出现局部语法错误 | 双方将该项视作缺席，从已确认的终点继续。 |
| §7.7.2、7.7.3.2 | 已诊断条件 IE 缺失、非预期出现或语法错误 | ConditionalInformationError。保留原因，交给上层处理。 |
| §9.11.4.13 | UE 在有界 (S)RTP 项收到备用载荷类型 | 丢弃整个项，物理剩余计数减一，保留其他有效项。 |

**顺序与组合情形。** 使用所属消息或容器的顺序规则，含显式例外。简单有序表将槽位与此前按序识别的最大槽位比较。相同槽位进入重复控制。不得排序输入。候选解释先按物理名次限次，再过滤可选项语法错误。单值首项畸形、后项有效时结果为 Absent。该组合是对 §7.1、7.6.3 和 7.7.1 的推导，待独立复审。

**长度与恢复。** 先按 TS 24.007 §11.4.2 分类语法。声明区间完整可用时，忽略 Type 4/6 已定义值之后的额外位，保留有意义的前缀并记录跳过的尾段。较早版本的合法短编码需要明确兼容布局。仅凭长度不能证明该布局。不得把外框延伸到父区间外，也不得越过输入读取。

仅在已验证的 §9.11.3.98 值区内，令 r 为下一项边界处的剩余八位组数。零时正常结束。若 `0 < r < 3`，或完整头给出 `L16 > r − 3`，按 §7.7.3.1 例 2 处理不足一项的残余，回到容器终点。不覆盖已诊断的更高优先级错误，不修复外层截断，不把资源失败转成缺席。例 1 则只跳过一项已完整定界的畸形可选项，从容器内部继续。

[NAS 验证台账](../../validation/nas/nas-schema-mapping.zh-CN.md) 维护判据。配套 [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) 提出通用接收合同。v8 快照保持不变，规则绑定、适用版本与全量使用点仍需复核。

## 5. NAS 编码格式词汇

NAS 的 T/L/V 是 NAS 专属线缆格式，不是 BER/ASN.1 的 TLV 编码。[外框事实台账](../../validation/nas/nas-framing.zh-CN.md)负责详细的来源数据与示例；[NAS 外框示意图](../../assets/protocols/nas/nas-tlv-layout.zh-CN.svg)仅作视觉辅助。

| 格式 | NAS Profile 解释 |
|---|---|
| V | 仅值；范围来自固定类型宽度或显式有界局部布局 |
| TV-1 | IEI 与值按声明的半字节布局共享一个八位组 |
| TV | IEI/标签后接定宽值；没有长度八位组 |
| LV | 长度前缀后接值 |
| TLV | IEI/标签、长度和值 |
| LV-E | 扩展长度前缀后接值 |
| TLV-E | IEI/标签、扩展长度和值 |

每种格式声明都必须明确标签值及位宽、长度宽度和字节序、长度是否包含头部、值单位、最大允许大小和所属父区域。前缀容量不等于协议允许的长度。所有读取受父区域限制，解码器不能借用下一个 IE 的字节。

IEI 别名和替代标签属于显式源元数据。IEI 不是 Protobuf 字段编号。TV 与 TV-1 不能混为一谈。定宽 TV 值必须精确消费声明的值宽度，不存在隐式 L 字段。

## 6. 可复用值类型与 NAS 专属约束

八种通用核心类型仍由[类型体系](type-system.zh-CN.md)定义，其抽象含义由[语义合同](semantic-contracts.zh-CN.md)唯一负责。NAS Profile 提供具体数值、方向、位宽、枚举映射、保留值策略和源条款。

需要 Profile 实例化的例子包括：
- KSI 和共享八位组子字段（例如 TSC 与 key-set identifier）；
- 显式线上编码值的消息类型和 Cause 枚举；
- 定长 RAND、AUTN；
- spare 位及方向相关的收发策略；
- 逻辑大小与填充由 Profile 决定的位串；
- 具有有界分支结构的 NAS 地址和身份值。

3-bit 位宽只能说明 0–7 可表示，不能说明每个消息和方向都允许所有值。接收端对保留值的处理也可能不同于发送约束。准确的字段来源和条款映射仍保存在字段、规则台账中；本篇不另建第二份逐字段目录。

## 7. NAS Selector 与 Choice 实例

5GS Mobile Identity 是通用 Choice/Selector 的一个 Profile 实例。值部分首个八位组的低三位标识 Identity Type；示例包括 SUCI（1）、5G-GUTI（2）和 IMEI（3）。这只是部分示例，并非完整类型注册表。未知或保留值必须有明确的 Profile 策略；通用 oneof 的字段编号永远不是线上 Selector。

Profile 映射必须说明：
- Selector 位范围，以及读取是否消费输入；
- 准确的有界值区域和选中分支的长度；
- 分支对应的值映射及定长/变长宽度；
- 未知/保留 Selector 的处理；
- Encode 时对象分支与 Discriminator 的一致性；
- 位消费恰好一次。

此处不重新定义 Selector 的抽象执行和所有权；见[编码规则 §5](encoding-rules.zh-CN.md)和[语义合同 §4.5](semantic-contracts.zh-CN.md)。

<a id="nas-selectors"></a>

### 7.1 NAS-R02 · 共享物理八位组 · 提案

联合使用 [TS 24.501 V19.6.2 表 9.11.2.10.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=876)、[§9.11.2.17](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=880) 和 [TS 24.007 V19.5.0 §11.1.4](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf)。IEI 格式决定键占用哪些位。下文代码和掩码均为十六进制。

| 使用点 | 首字节 b 的投影 | 父节点读取一次后绑定的动作 |
| --- | --- | --- |
| Service-level-AA · A- | `(b & F0) = A0` → Nibble(A) → 枚举 0A | AA-Pending，无 L。借用 0E 作为备用位、01 作为 SLAPI。下一项从本项起点后的第 8 位开始。 |
| Service-level-AA · 完整 IEI | Octet(10, 20, 30, 40, 50) 或 Octet(70) | 选择相应嵌入值。前组 L 占一个八位组，70 占两个。L 只计值的字节数。 |
| 5GS Mobile Identity · §9.11.3.4 | `b & 07` | F2 以代码 2 选择 5G-GUTI。F8 借给所选布局。随后处理剩余身份字节。 |
| CIoT · §9.11.3.18B | `(b & E0) >> 5` | 代码 1 选择 SMS。该分支低位 1F 为备用位。载荷从下一字节开始。其他分支分别定义 1F 布局。 |

**绑定顺序。** 一次取得 b。先识别格式，再确定枚举、L 存在性、L 宽度和值。四处共用同一行。原始 Octet(0A) 不命中待处理指示。未知嵌入 IEI 在容器内按 §4.2 处置。仅在范围确定时忽略。禁止从注册表默认值猜测长度。

**收发。** A1 和 AF 均表示待处理。接收时忽略备用位。SLAPI=0 为保留值。适用当前作用域的语法处置，禁止发布为假值。发送时要求待处理分支且 SLAPI=1。将 A0、零备用位和 01 一次合成 A1。`A1 50 01 01` 中第二项占位 [8,32)。

**待评审的配对决策。** 对发送序列及接收时授权忽略后的有效序列应用单向约束 40 → 下一项 70。因此 [40, 忽略项, 70] 满足此谓词。[40, 保留的 20, 70] 和 [40] 不满足。[70] 单独出现不触发该单向义务。忽略后的邻接解释待复核。[v8 注册表](../../../examples/NAS/schema/nas_rules.proto#L1893-L1913) 还要求逆向约束。保留这一差异，等待复核其依据或版本化修订。

### 7.2 NAS-R03 · 区分方向的 ePCO CHOICE · 提案

采用 [TS 24.008 V19.5.0 §§10.5.6.3 和 10.5.6.3A](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 和[内容规则](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=672)。Load 从所属消息绑定声明方向。对两种操作，UL 均为 UE 到网络，DL 均为网络到 UE。先前是否已指示支持属于公共 Codec 外的流程元数据。

**列表选择。** 在项边界到达声明终点即停止。否则须有两个字节才可前瞻大端 ID。在协议选项阶段遇首个容器 ID 时原位交接给附加参数，禁止切回。结果保留所属列表。该项消费已保存的 ID 一次，并发布为局部事实。按版本化 ID 表分类，包含保留范围和运营商范围。类别本身不授权具体值。v8 的八个标记遗漏上行 000D，即 DNS IPv4 地址请求。

| 绑定键（列表、方向、ID） | 内层 L | 主体及处置 |
| --- | --- | --- |
| Additional, UL, 0023 / 0024 | 8 位 | 分别为 QoS 规则或流描述支持指示。发送长度零。接收时忽略有界非空内容。 |
| Additional, DL, 0023 / 0024 | 大端 16 位 | 分别仅含 QoS 规则或流描述的值部分。类型化子节点严格限定在 L 字节区域。 |
| Additional, UL 或 DL, 0041 / 0051 / 0056 | 大端 16 位 | 要求对应方向的值规则或接收规则。 |
| Additional, DL, 0030 / 0031 / 0032 | 大端 16 位 | 同码 UL 使用 8 位。逐项另查值域。 |

其他容器 ID 的 L 为 8 位。外层 7B IE 仍有独立的 16 位 L。对未支持的逻辑单元，仅在接收规则和范围确定时跳过。类别未决时，所有可能解释必须可证具有相同动作和范围。否则报告未支持。禁止尝试另一方向或扫描猜测下一 ID。

**迁移边界。** [AdditionalParameter](../../../examples/NAS/schema/nas_5gsm_ies.proto#L724-L807) 带有固定位宽注解及仅按 ID 选择的分支。提议通过版本化绑定明确由宽度规则决定 L，同时让方向限定值分支。已知必需的 DL 分支不能由未知回退代替。在类型化 DL 分支和列表规则具备前，缩小支持范围或拒绝加载该范围。见 [#28 的通用合同、证明任务和向量](https://github.com/odango-chan/jiesheng-codec/pull/28)。

<a id="qos-count"></a>

## 8. QoS Rules · NAS-R04 · 绑定提案

QoS Rules 值是有序且非空的规则集合。每条规则都有独立边界。操作决定过滤器列表形式、合法项数及允许的尾部。这些判定有各自的依据。见 [TS 24.501 V19.6.2 图 9.11.4.13.1–4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1067)、[表 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1071)、[计数与组件要求](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072)及[注 1–2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076)。

### 8.1 操作与计数

控制字节只读一次。操作、默认规则标志（DQR）和 COUNT 计数 n 的掩码依次为 E0、10、0F。代码 0 和 7 保留，不进入普通列表分支。P 表示优先级字节。Q 表示含 QoS 流标识（QFI）的完整字节。T 表示尾部字节数。

| 代码 | 操作 | 所选列表及 n 的来源 | 合法 n | IE 层尾部 |
| --- | --- | --- | --- | --- |
| 1 | 新建规则 | 完整过滤器，取项数 | 0–15 | PQ |
| 2 | 删除规则 | 无分支，常量 0 | 0 | ∅ |
| 3 | 添加过滤器 | 完整过滤器，取项数 | 1–15 | ∅、P、PQ |
| 4 | 替换全部过滤器 | 完整过滤器，取项数 | 0–15 | ∅、P、PQ |
| 5 | 删除过滤器 | 标识列表，取项数 | 1–15 | ∅、P、PQ |
| 6 | 修改规则，过滤器不变 | 无分支，常量 0 | 0 | ∅、P、PQ |

操作 1 或 4 选中空列表时仍保留分支身份。操作 2 和 6 没有活动列表。发送时即使错误分支为空也拒绝。接收时先检查该行，再分配或探测列表项。DQR 不改变计数或布局。

### 8.2 三层嵌套边界

以下偏移以八位组计，终点均不含在区间内。设 E 为 IE 值终点，s 为规则起点。在 E 内读取一字节 QoS 规则标识（QRI）及两字节大端长度 L。先要求 `1 ≤ L ≤ E − (s+3)`，再计算 `R = s+3+L`。控制字节位于 s+3。列表始于 `p₀ = s+4`。

1. 完整过滤器含一字节头和一字节长度 c。要求 c ≥ 1。解析至少一个组件，恰好用完其后 c 个字节。该过滤器占 2+c 字节。组件不能借用下一过滤器。未知组件宽度无依据时禁止猜测终点。
2. 标识项占一字节，高半字节备用，低半字节为标识。按物理项计数。读取当前项前，为最短尾部及剩余项预留最小空间。以 R 为界做受检减法。恰好读完 n 项后向规则返回 `pₙ`。n=0 时即 p₀。
3. 令 `T = R − pₙ`。在 §8.1 限制下，0、1、2 分别表示 ∅、P、PQ。此布局拒绝其他余量。仅余一字节时只能是 P。禁止倒推寻找 Q。到达 R 才能开始下一规则。最后一个 R 必须等于 E。

Encode 先计量所选各项的宽度 wᵢ，再求 `L = 1 + Σwᵢ + T`。删除规则要求 L=1。外层值长度为 `Σ(3+L)`。写入前检查实际载体限制。即使 [LV-E 源声明差异](../../../examples/NAS/schema/nas_5gsm_ies.proto#L998-L1015)仍待解决，16 位长度也不能表示 65536。发布前拒绝溢出。结构失败使当前候选无效。恢复取决于另行授权的[接收动作](#nas-r01)。

### 8.3 方向和组件检查

按 §7.2 在消息出现位置绑定方向。网络发送时要求 QRI 在 1–255，且 Q 存在时 QFI 在 1–63。零表示未分配。网络侧禁令本身不能决定 UE 发送资格或接收动作。UE 请求携带完整过滤器时，其过滤器标识须为 0。此要求不套用于仅有标识的列表。优先级十进制 80 保留。

Q 使用掩码 80（备用）、40（上行为分离指示，下行为备用）及 3F（QFI）。备用位发送置零，接收忽略。下行备用位不发布分离指示事实。上行显式零需保留。发送时拒绝有 Q 无 P。接收时根据长度确定物理存在性，再做流程检查。

每个完整过滤器内拒绝保留方向 00 及重复组件类型。全匹配（01）须单独出现且 c=1，不能搭配仅下行方向 01。分别检查本地和远端地址族、单端口与范围、源或目的 MAC 与其范围的互斥。非 IP EtherType 排除 IP 组件。(S)RTP 组件要求同一过滤器内有 IP 组件。每个过滤器重新建立组件集合。这些都是局部检查。完整值注册表与流程适用性仍需独立证据。

### 8.4 源声明对照

[v8 计数规则](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957)缺少操作 3 和 5 的下限。两个列表包装均以容器终点停止。[尾部绑定](../../../examples/NAS/schema/nas_rules.proto#L1645-L1743)要求所有修改操作都携带 PQ。此使用点应显式绑定项数及行级范围。版本化修订通过评审前保留原行为。仅按表内约束可多容纳八种修改布局。流程限制另行核查。保留 P01 和 Placement 待决状态。见[布局图](../../assets/protocols/nas/qos-rules-layout.zh-CN.svg)和 [#28 中的绑定计划、案例与证明任务](https://github.com/odango-chan/jiesheng-codec/pull/28)。

## 9. PDU Address、SI6LLA 与方向约束

PDU Address 实例将标志控制的线缆范围与方向相关协议适用性分开。SI6LLA 指示是否存在 16-octet IPv6 link-local address；Profile 还必须独立检查方向限制和尾部边界。一个字段上的 Presence 等价关系不能推广成所有 NAS 条件 IE 的通用规则。

v8 源绑定存在一个已记录反例：上行请求中置位 S 却不带尾部时，朴素的双向条件检查可能漏过。因此，方向合法性和地址存在性必须分别约束。候选表达、2,048 组独立表达式枚举，以及位宽/边界待决项见 [NAS 映射台账 §4.1.5](../../validation/nas/nas-schema-mapping.zh-CN.md)。该检查验证的是表达式，不是生产解码器。

## 10. 旧 Placement 清单与替代边界

Placement 是旧源映射机制，不代表新语言一定需要独立构造器。Registry v8 包含 10 条 Placement 规则、24 个 Segment 和 27 个目标字段。当前通用设计倾向于在保持原可观察行为的前提下，将其组合表达为有序 Sequence、Choice、Length、Boundary 和 Wire Condition。

十个案例仍由 [placement-vectors.json](../../validation/nas/placement-vectors.json) 跟踪，源解释见 [NAS 映射台账](../../validation/nas/nas-schema-mapping.zh-CN.md)。现有示意图为 [placement-replacement.zh-CN.svg](../../assets/protocols/nas/placement-replacement.zh-CN.svg)。

仅有清单或合成 Cursor 计算，不足以接受替代。每个案例都必须对照独立标准依据、旧字段所有权、分支条件、空洞、位掩码、宽度、嵌套区域、Cursor 效果、恰好一次执行、尾部剩余和失败行为。分别比较 Encode 目标字节和 Decode 目标值；往返一致本身不足以证明正确。

已知待决项包括 SI6LLA 上行谓词与宽度依据、特定流程的 QoS 修改尾部限制、Extended LADN 图表差异、若干类型宽度推导、Gap/remainder 策略和嵌套委托边界。任何源规则均未因本篇文档而删除或标记为替代完成。

## 11. Source → 通用 Plan → Rust 设计 → 形式化保证

每项 NAS 专属映射都应引用稳定源标识，不另建相互竞争的目录：

| 层次 | NAS 专属证据 | 通用设计权威 | 形式化义务 / Rust 映射 |
|---|---|---|---|
| Source | 固定 .proto、类型化 Option、Registry rule ID、message.field_path、TS 条款 | Language Design / 源合同 | 源身份及来源信息保持 |
| Descriptor | FileDescriptorSet Option 负载、字段/oneof 身份 | Compilation Design | T0：无损 Descriptor 摄取和 Load |
| 规范化 IR | Profile 专属 framing/selector/presence 输入转换为通用节点 | Grammar + Semantic Contracts | T0/T1；Rust 源模型与 IR 规范化 |
| ProfilePlan | 已解析 Profile 身份、有序/有界 Plan、支持清单 | Semantic Contracts | T0/T1/T3/T4；不可变 Plan 构造 |
| Encode | NAS 发送值域、精确输出范围、保留位策略 | EncSpec 与通用构造器合同 | T6；Rust Encoder 事务与位所有权 |
| Decode | NAS 接收值映射、精确消费范围与保留策略 | DecSpec 与通用构造器合同 | T5；Rust 有界 Reader 与类型化值映射 |
| 拒绝/资源 | 不支持或不完整规则、映射歧义、超长、截断、预算 | Reject / Resource 合同 | T1/T8；Rust 错误、溢出检查、限制和终止 |
| Profile 符合性 | TS 条款 + 源出现位置 + 独立向量 | NAS 验证 | 协议实例证据，不是重新证明整个引擎 |

使用已有[形式化追溯台账](../../verification/formal/traceability/TRACEABILITY.md)作为唯一跨工件索引。新增 NAS 消息若只使用已支持构造器，需要 Profile 符合性证据，不需要重新证明整个通用引擎。新增或修改通用构造器才会产生通用证明义务。本篇不声称 T0–T8 已经完成证明。

## 12. Encode/Decode 见证与验收工作

每个影响线缆格式的 Profile 映射，证据集都必须包含：
- 准确源字段/规则/Option ID 和规范条款/版本；
- 独立根据规范推导的正向线缆向量；
- 截断、超长、未知 Selector、非法保留值和矛盾对象表示等负向向量；
- 父/子长度、IEI 别名、位掩码及嵌套/重复范围的边界见证；
- 分别定义 Encode 目标字节，以及 Decode 目标值/消费范围/保留信息；
- Profile 专属的不支持/不完整处置；
- 指向通用语义定义、存在时的 Rust 设计符号、测试 ID 和 CI Run 的稳定链接。

当前映射和合成 Cursor 检查属于审计证据，不是生产 Codec Runtime 测试。必须将 `Verified`、`Defective`、`Unresolved` 与 `Direct`、`Normalize`、`Delegate`、`Generic gap`、`Unsupported` 作为不同维度保留；空白评审字段不代表通过。

## 13. 开放项与退出条件

本 Profile 尚不具备冻结条件。至少需要完成：
1. 833 条规则和 669 个消息字段出现位置的逐项处置及独立评审；
2. 全部 28 条嵌套委托路径及独立入口边界，包括 113 条委托结构的准确字节边界、所有者和保留合同；
3. 三条 INCOMPLETE 规则的受影响路径映射，且不得扩大到整条消息；
4. 258 条 SEMANTIC_ONLY 条件的元数据边界，以及与之分开的线缆可执行条件；
5. 八条 TV 边界冲突和 P09 上行谓词问题；
6. SI6LLA 方向、位宽和尾部边界依据；
7. NAS-R04 分支下限、按计数定界的列表、P01 等价性及特定流程尾部限制，
8. Extended LADN 图表差异及所有 Placement Gap/width/remainder 问题；
9. 独立 Encode/Decode 正例、畸形和边界向量；
10. NAS-R02/R03 的共享掩码、配对方向、列表分类及每个方向相关键两侧的值分支，结合 [#28 中的 SC-01–13](https://github.com/odango-chan/jiesheng-codec/pull/28)，
11. 独立的跨文档和协议条款评审。

完成本篇文档不授权修改 Schema 快照、冻结通用语义、启动 Rust 生产实现、宣称形式化证明完成、合入 main、发布或打 Tag。任何源 Schema 修正都必须单独提出和评审。

## 附录 A. 证据入口

- [NAS 外框事实](../../validation/nas/nas-framing.zh-CN.md)
- [NAS 映射台账](../../validation/nas/nas-schema-mapping.zh-CN.md)
- [SEMANTIC_ONLY 审计](../../validation/nas/semantic-only-condition-audit.zh-CN.md)
- [INCOMPLETE 影响审计](../../validation/nas/incomplete-rule-impact-audit.zh-CN.md)
- [委托结构清单](../../validation/nas/delegated-structure-inventory.zh-CN.md)
- [Placement 向量](../../validation/nas/placement-vectors.json)
- [形式化追溯台账](../../verification/formal/traceability/TRACEABILITY.md)
