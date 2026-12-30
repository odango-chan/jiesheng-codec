# 七个设计切片能否表达完整 5GS NAS？ · 2026-12-29

**已评审 · 要求修改。** 建议保留七个切片。现有合同与两项强制接收行为冲突，部分合法嵌套布局也缺少确定解释。完整 NAS 支持的主张不能成立。目前还没有证据要求增加第八个顶层设计切片。

## 1. 范围与独立性

未参与起草的独立 AI 评审者分别审读两份提案。原作者核对条文，补充静态扫描与见证，并整理本记录。§3.1–3.4 记录独立发现。D1/D2 变体、000D 案例与 §3.5 由原作者补充。本轮为 [#10](https://github.com/odango-chan/jiesheng-codec/issues/10) 的设计评审。人工验收与项目整体门禁仍然开放。

| 输入 | 固定版本与用途 |
|---|---|
| [dev](https://github.com/odango-chan/jiesheng-codec/tree/9b825fa3c61c2a7cc7b39a11663bb8852c2178a5) | `9b825fa` · [NAS 2.4.0 / Registry v8](../../../../examples/README.md)，源版本 `73b5a7c` |
| [#27](https://github.com/odango-chan/jiesheng-codec/pull/27) | `c74cae8` · [NAS Profile](https://github.com/odango-chan/jiesheng-codec/blob/c74cae80f0f268a62d87588228f1518075f08370/docs/design/schema/nas-profile.zh-CN.md) |
| [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) | `70281cd` · [RV-01…07](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/schema/language-implementation-proof.zh-CN.md)、[语义](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/schema/semantic-contracts.zh-CN.md)、[组合](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/generic-codec/grammar-coverage.zh-CN.md)、[加载](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/schema/compilation-design.zh-CN.md)、[Rust](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/design/generic-codec/rust-runtime.zh-CN.md) |

两个提案按固定版本并列审读，未假定已合并。范围是 [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) 的 5GMM、5GSM 及适用引用编码。检查发送与接收，纳入会改变返回值、诊断或游标的强制接收行为。流程状态转换、安全处理、其他代际 NAS 和明确委托的外部协议内部解码不在范围内。受保护外壳只计外壳覆盖。

每项义务应从条款和方向追到类型化源声明、IR、绑定后的计划、结果或错误、消费区间及独立判据。一个强制结果冲突就足以否定充分性。未展示降级映射的能力仍待判定。若单设接收层能恢复所有要求的结果，严格解析器可以保留较窄的合同。

## 2. 本轮重新执行的静态检查

- 对比 [5GMM](../../../../examples/NAS/schema/nas_5gmm.proto)、[5GSM](../../../../examples/NAS/schema/nas_5gsm.proto) 与[消息类型表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=866)。十六进制集合一致。5GMM 有 37 个类型码（`41–48, 4C–52, 54–5F, 64–6D`）。5GSM 有 20 个（`C1–C3, C5–C7, C9–CD, D1–D4, D6, D8–DB`）。另计安全外壳，共 58 个入口。
- 按消息分组[字段表](../../../validation/nas/schema-fields-v8.csv)。纳入 35 个四位键、330 个八位键及 8 个别名。在 39 个带标签的作用域内，对每个首字节 b 检查 `b >> (8 − width) = key`。共 9,984 组，898 组单命中，9,086 组无命中，冲突为零。此结果不涵盖别名合法性、未知项定界、内层键空间或重复规则。
- 用 `rule_id` 连接 [833 条规则](../../../validation/nas/schema-rules-v8.csv)与[路径表](../../../validation/nas/schema-paths-v8.csv)。保留 `origin_kind=message_field`。分别统计关联记录、去重字段路径及去重消息根。

| 筛选条件 | 规则 | 关联 | 字段 | 消息根 |
|---|---:|---:|---:|---:|
| `readiness=INCOMPLETE` | 3 | 7 | 6 | 5 |
| `source_status=Defective` | 9 | 12 | 12 | 9 |
| `handling=Generic gap` | 2 | 30 | 30 | 23 |
| 并集 | 14 | 49 | 48 | 26 |

这里沿用台账标记来定位复核对象。不能据此判定 26 个消息失败，也不能认定其余 32 个通过。只统计台账自身的行数发现不了 §3.5 这类遗漏。

## 3. 阻断案例

位置按各片段起点从零计算，单位为位。下文给出外层处理完成后的线缆行为判据，均为手工推导。未执行运行时测试，也未断言完整交互流程有效。行号对应固定的 [5GMM IE](../../../../examples/NAS/schema/nas_5gmm_ies.proto)、[5GSM IE](../../../../examples/NAS/schema/nas_5gsm_ies.proto) 和[规则](../../../../examples/NAS/schema/nas_rules.proto)。

### 3.1 NAS-R01 · RV-02/03/05/07 · 接收投影与恢复

**直接冲突。** #28 语义 §4.7–4.7.1 与 RV-05 组合表对单例第二次出现、按区域耗尽循环出现过短非空残尾均规定失败。对照 [§7.6–7.7.3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) 及[表 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1076)。

| 见证 | 要求观察到的结果 |
|---|---|
| Configuration Update Command · `7E 00 54 D1 D2` | UE 处理首项（ACK=1、RED=0），忽略第二项，结束于 40。交换两项后结果相反。§7.6.3 对 UE 强制取首项或前 N 项，对网络为建议。 |
| Authentication Request · `7E 00 56 0D 02 00 00` + `20 10` + 16 × `00` + `20 10` + 16 × `11` | TLV 同理。保留首个 AUTN，结束于 344。规范发送不可照抄两项。 |
| Registration Accept · `7D 00 04 01 00 00 FF 4B 01 01` | Type 6 IE 容器的 V 占 [24,56)。零长 Extended LADN 项结束于 48。依 §7.7.3.1 例 2 忽略 FF。从 56 继续读，到 80 得到 `rec_req=true`。见 5GMM 字段 101–102。 |
| (S)RTP · `02 02 02 80 02 02 60` | 两个物理项，一个有效项。UE 忽略载荷类型为 128 的整项，保留 96，结束于 56。该规则作用于计数列表，与 IEI 重复无关。 |

复审要求按方向、作用域、IE 类别和错误绑定动作。区分消费区间、有效值和诊断。忽略项的工作照常计费，禁止发布其字段事实。保留必选项错误处理，隔离内外键空间。补测非必懂未知项及乱序项、可选与条件 IE 语法错误、外层长度超过输入。禁止搜索猜测边界、对所有 TLV-E 一律容错或把资源错误当缺席。

| R01 复审视角 | D1/D2 案例所需证据 |
|---|---|
| Language | 同一字段分别声明发送次数与接收处置。 |
| 数学语义 | 两项均合法时，对 `W=[D1,D2]` 给出 `effective(W)=[D1]` 和 `end(W)=40`。推广前需裁定首项畸形且有重复时的处置次序。 |
| Rust | 展示 ProfilePlan 在何处绑定策略，CallState 如何记录两个区间但只发布一个值。处理 D2 时预算耗尽不得返回部分消息。 |
| 形式化 | 在预算充足且区间独立可知时，追加可忽略重复项保持有效事实不变。终点增加该项宽度，累计费用不下降。 |

### 3.2 NAS-R02 · RV-01/03/04/06 · Service-level-AA

`A1 50 01 01` 以键 A、SLAPI=1 开头。没有 L，下一项从位 8 开始。源字段宽 8 位，分支匹配 `0A`。必须在**决定 L 有无及宽度之前**明确键投影（5GSM IE 2581–2602、2651–2658，规则 144–192、786–809）。展示键 `F0`、备用位 `0E` 与值 `01` 的写权，游标只推进一次。穷举 A0–AF 的识别，另测备用位处置。

[表 9.11.2.10.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=876) 要求类型项后跟载荷项。仅凭该注不能推出逆命题。应分别论证 `AdjacentPairs` 的两个方向，或收窄规则。对 `40`、忽略项、`70` 要明确检查哪条序列。拒绝孤立 `70` 需要独立依据。

### 3.3 NAS-R03 · RV-02/03/05/06/07 · ePCO

[TS 24.008 V19.5.0 §10.5.6.3/3A](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 按方向解释 `0023`。对比 PDU Session Modification Request 和 Establishment Accept（5GSM 259–275、1193–1209）。Registry 宽度表区分方向。共享 `AdditionalParameter` 标有八位宽，且仅凭 ID 选择空支持指示（5GSM IE 724–807）。注释不能为下行值选择分支。

- `7B 00 04 80 00 23 00` 上行 L 占一字节，内容为空。`7B 00 09 80 00 23 00 04 01 00 01 40` 是下行边界探针。L 占两字节，圈定四字节内容。在使用点同时绑定宽度、值分支及回退。绑定等价时才共享计划。
- `7B 00 01 80` 无标记即到区域末端。另测只剩一个字节。规则 210–255 需要遇标记**或**到末端即停止。再测上行 `7B 00 04 80 00 0D 00`。[000D 是 DNS IPv4 地址请求](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=662)，却未列入八个标记值。即使字节往返一致，若归入协议选项列表，所属列表依然错误。

### 3.4 NAS-R04 · RV-03/05/07 · QoS Rule

[表 9.11.4.13.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072) 已解答 #28 的计数待决问题。操作 1/4 允许 0–15，2/6 要求 0，3/5 要求 1–15。`01 00 03 60 01 01` 和 `01 00 03 A0 01 01` 均违反最后一组下限。规则 1918–1957 提供全局 0–15 和列表来源。从空列表派生计数无法保证下限。枚举 96 个操作与计数组合，仅按计数条件有 16 + 1 + 15 + 16 + 15 + 1 = 64 个通过。

列表终点与优先级、QFI 尾字段应分开处理。24 种尾字段组合与网络侧 QRI=0 限制需独立检查。不能根据计数结论撤销 Placement。

### 3.5 NAS-R05 · RV-03/04/05 · QoS flow descriptions

[表 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) 禁止同时请求上、下行 MFBR 为零。接收方按语法错误处理。在同一流中取 `04 03 01 00 00 05 03 01 00 00`。末字节改 `01` 或拆到两个流中即可消除这一项冲突。应展示在同一实例内对类型化参数做有界检查，并绑定外层错误策略。语法错误本身不能决定是否拒绝整条消息。

注 1 还限制所有描述中的 EPS 承载标识总数不超过 15。应跨多个描述测试 15 与 16。单项位宽、`AtMostOne` 或 `AdjacentPairs` 均不能单独推出这两项检查。先尝试给出源声明到计划的推导，再决定是否增加操作符。

## 4. 跨层评审

**NAS-R06 · P0 · 完整覆盖阻断 · 加载与部分支持。** #27 §4.1 和[影响审计](../../../validation/nas/incomplete-rule-impact-audit.zh-CN.md) 隔离三条未完成路径。#28 LD-D 要求在加载时拒绝必需但不支持的后代。需明确何时算必需。对消息 C9 分别检查时延预算 IE 缺席、仅含 QFI 和 PFPI=1。前两者不应继承第三者的缺口。要支持第三者仍需依据确定过滤器列表终点，QFI 计数无法划定该列表。另将无固有宽度的未知过滤器组件与待更新的 GAD 形状映射分开处理。

建议复审时要求在进入未支持分支之前能唯一选择。加载时公开受限范围，选中该分支时返回有类型的 Unsupported，且无部分输出。若选择本身依赖缺失布局，则加载时拒绝受影响计划。不得静默缩小声明完整的 Profile。明确的不透明合同有其适用场景。例如 [§7.5.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) 限制 Registration Request 中 EPS NAS 消息容器的诊断只涉及存在性及长度。保留原字节不能证明内部覆盖。

**NAS-R07 · P1 · 值桥接。** `01 00 01 40` 的派生长度为 1。proto3 隐式 `uint32 length_of_qos_rule` 无法区分省略与调用者显式填 0（5GSM IE 1044–1055）。需统一 #28 §4.4 与 Rust §10.1。派生槽可约定为仅输出，若要检查调用者给出的冲突值，输入必须可观察存在性。每个适配器都应测试省略、显式 0 和显式 1。

**NAS-R08 · P1 · 证明与错误合同。** 由 [AR-X](https://github.com/odango-chan/jiesheng-codec/blob/70281cde16886351de8ba71e5d1e68a5d2916308/docs/validation/nas/nas-schema-mapping.zh-CN.md) 构造 `7E 00 56 0D 01 00`。预算充足时，位 32 的长度非法。若不足以读取 L，首个错误是位 32 的资源耗尽。应区分无条件不得成功与预算足够观察时必须给出指定错误。统一 §6.2–6.3、§7.1 的八个维度及 §16 附近的七维表述。T8 要核对错误位置、回滚和保留费用。§16.3 应明确所有允许输出是否只要求在抽象关系中可达，并与 T5/T6 表中确定性运行时任选一个允许结果的要求协调。

## 5. 逐切片裁决与复审条件

| 切片 | 可保留的设计 | 待补证或整改 |
|---|---|---|
| RV-01 · 基础类型 | 位宽与互斥写权 | R02 掩码键、R07 隐式存在性 |
| RV-02 · 区域 | 边界检查与原子提交 | R01 局部恢复、R08 首错 |
| RV-03 · 存在性 | 线缆事实与适用条件分离 | R01 忽略项事实、R03 方向、R05 实例隔离 |
| RV-04 · SEQUENCE | 字段顺序与退出检查 | R02 配对方向、R05 嵌套约束 |
| RV-05 · SEQUENCE OF | 计数、进展与出现顺序 | R01 投影、R03 双终止条件、R04 分支上下限 |
| RV-06 · CHOICE | 选择器仅消费一次 | R02 先选键后定长度、R03 按方向选分支 |
| RV-07 · NAS Profile | 消息键、绑定与委托 | R01 接收动作、R03 归类、R06 支持范围 |

1. 先处理 R01。分别给出发送和接收判据。每个见证记录物理区间、有效值、诊断、父游标及费用。检查正例和只改一处的反例。
2. 对照源声明及规范处理 R02–R06。展示每例的 IR 和绑定计划。继续单列 [258 条适用性条件](../../../validation/nas/semantic-only-condition-audit.zh-CN.md)。本轮没有发现必须引入公共调用方 Context 的证据。移除 C7 前应逐项核对 10 条 Placement 规则、24 个分段和 27 个目标。
3. 关闭 R07–R08，沿已有 RV 编号回填每项证据。从规范建立覆盖所有消息方向、嵌套 IE 表、引用规则及第 7 章处置的台账。保留未支持、委托和未决行。在统一版本上再次独立评审。NEWNAS 与 PFCP 仍需另行验收。

§2 执行的是文档与 Schema 数据静态检查。未执行编译器、编解码回放、Rust 测试、Lean 证明或逐条规范全量审计。本记录不修改语义，不授权实施，不表示验收通过。
