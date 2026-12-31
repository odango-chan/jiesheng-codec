# NAS 消息字段的外框与转换

[通用语法、转换与证明方案](../../design/generic-codec/grammar-coverage.zh-CN.md)

PROPOSED · 英文同批源提交见本文末尾。以本仓库固定的 [NAS Schema 示例](../../../../../tests/fixtures/upstream/NAS/README.md)及历史 [669 行复算资料](../../../../engineering/profiles/nas/inventory/framing.md) 为依据。

## 1. 如何数格式

[TS 24.007 V19.3.0 §11.2.1.1 表 11.1 及 §11.2.1.1.4](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.03.00_60/ts_124007v190300p.pdf) 定义 7 个格式名、5 个类别。V 和 TV 各有两种类别，展开得 9 个合法组合。固定快照实际出现 6 个格式名、8 个组合。按边界来源再拆出一个封装尾段。它沿用 V 标签，不增加标准格式。

从 [选项合同](../../../../../tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto) 联读 format、category、iei、iei_width_bits、length_indicator、value_bits、位坐标、value_min/max_octets、wire_role 和出现条件。T 表示标识，L 表示值长，V 表示值。下表 t 为数值 IEI，x 为四位值，k 为固定字节数，n 为实际值字节数。方括号表示拼接，u8 和 u16be 为无符号长度。外框代号只用于索引。

外框 | 行 | 编码 | 解码与成功消费 | 外框示例（十六进制）
---|---:|---|---|---
T-2 | 0 | `[t]` | 只记录出现，1 字节 | `21 (fixture)`
V-1 | 102 | `slot(4, x)` | 按 bit_msb 取高或低 4 位，配对共 1 字节 | `A5 → A / 5`
V-3 | 175 | `[V(k)]` | 读 k，消费 k | `2E`
V-tail | 1 | `[V(n)]` | 取父区域余量 n，终点为父终点 | `[8..end]`
TV-1 | 35 | `16t + x` | 高 4 位匹配 t，低 4 位取 x，消费 1 | `C5 → C / 5`
TV-3 | 21 | `[t,V(k)]` | 匹配整字节再取 k，消费 1+k | `12 01`
LV-4 | 8 | `[u8(n),V(n)]` | 读 1 字节长度，消费 1+n | `02 00 00`
TLV-4 | 201 | `[t,u8(n),V(n)]` | 先匹配 t，再按 LV，消费 2+n | `10 01 00`
LV-E-6 | 18 | `[u16be(n),V(n)]` | 读 a、b，n=256a+b，消费 2+n | `00 04 01 00 01 40`
TLV-E-6 | 108 | `[t,u16be(n),V(n)]` | 先匹配 t，再按 LV-E，消费 3+n | `7A 00 04 01 00 01 40`

示例仅检查外框。T 仅用合成描述。LV-E 和 TLV-E 的例子共用同一条 QoS 规则，内层 00 01 只量末字节 40，外层 00 04 量整个规则。改变内层长度不得越过外层。外框不负责推断列表、操作码或尾段，见[表 44](../../../nas-workbook/44.md)。

## 2. 转换与组合

1. Load 先用角色与出现条件选择顺序字段或带标识分派。出现与值分开保存。可选项未命中不消费，由父分派处理未知标识。别名按显式规则解析，发送使用指定主标识。拒绝重复或重叠的有效选择键、格式与类别冲突、缺失边界。无标识和标识值零必须区分。

2. V-1 用共享位区域和位放置。51 对同坐标字段各覆盖高低两个半字节。注册请求 R05 在低位，R06 在高位。不能按声明顺序先写高位，也不能把 1 字节容量当作 8 位消费。TV-1 将标识和值合成一次读写。TV-3 和 V-3 要求 k 已确定。

3. 四种带长度格式都转为 Sequence 中的可选标识匹配、Length 和 BoundedRegion。标识是否存在由格式静态决定。令 p 是当前偏移，e 是父终点，h 是前缀总宽。先检查 0 ≤ p ≤ e 和 h ≤ e−p，再取 n 并检查 n ≤ e−p−h。值计划只能访问 [p+h,p+h+n)，按约定精确消费或显式保留余量。成功提交到 p+h+n。

4. Encode 独立测量值输出，检查长度宽度、已裁决的出现项与值域以及预算，再写前缀，核对实写量。Decode 在分配前检查预算和接收规则。失败不提交部分结果。长度为零与字段缺席分别处理。单字节长度拒绝 256，双字节拒绝 65536，TLV-E 总长可达 65538。10 01 缺值，10 00 低于 R09 下限，00 04 后在父域仅余 3 字节时不得借下一字段。

5. [安全封装](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto) 的 nas_envelope 已将 opaque_payload 绑定到第 6 个字段，边界为 TO_ENVELOPE_END。封装头共 7 字节，令 e 为封装结束字节偏移（起点为零）。先检查 e ≥ 7，再验证 2 ≤ e−7 ≤ 65535。用 C9 保留 [7,e)。发送时原样写入，不增加长度前缀。无需新增 Schema 字段。

<a id="conflicts"></a>

## 3. 四处前缀容量裁决

**#39 · RC1 受限 Profile。** 沿用 [#28 的外框结论](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#extent-audit) 和 [M–U1 中 S 的宽度比较](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#s-length-audit)，只核对当前生成声明与四个使用位置。TS 24.501 V19.6.2 [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1) 区分第五列格式和第六列资料性总长。[TS 24.007 V19.5.0](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.1.1.2) 定义长度指示 LI 的字节序和宽度。[§11.2.1.1.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.1.1.4) 给出类型 4 和 6 的容量。下表以八位组计。V 不含标签和长度。四处都是必选项，均无 IEI。

| 使用位置与原文 | 消息表格式与参考总长 | 固定 v8 的 V | 生成 RC1 的 V | 含 LI 的局部总长 |
|---|---|---|---|---|
| [Relay Key Request #6](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto#L8287) · [表 8.2.34.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) · [IE](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) | LV 22–65537 | 21–65536 | 21–255 | 22–256 |
| [Establishment Accept #7](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto#L1022) · [表 8.3.2.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) · [QoS](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | LV-E 6–65538 | 4–65536 | 4–65535 | 6–65537 |
| [Service-level Authentication Command #5](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto#L3559) · [表 8.3.17.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.17.1) · [AA](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) | LV-E 5–65538 | 3–65536 | 1–65535 | 3–65537 |
| [Service-level Authentication Complete #5](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm.proto#L3652) · [表 8.3.18.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.18.1) · [AA](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) | LV-E 5–65538 | 3–65536 | 1–65535 | 3–65537 |

### Relay 只按已选宽度取值

[原声明](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto#L12156) 的冲突编号为 C-9.11.3.89-RELAY-KEY-REQUEST-FORMAT。消息表指定 LV。IE 条款指定 Type 6，图 9.11.3.89.1 将 LI 放在第 2、3 字节。原表标题是 8.2.34.1，描述符引用 8.2.34.1.1。保留两者的出处。沿用 RC1 按消息表固定 LV 的选择。S 的 LV-E 属于独立解释，切换会改变线缆合同。规范矛盾本身仍在。

- 相对 LI 起点，`01 00` 后接 256 字节时，LV 的长度 1 低于下限，LV-E 的局部终点是 258。对足够长的 `15 00`，按两种解释分别止于 22 和 5378。仅有 22 字节时后者截断。禁止探测、换宽重试或依据剩余字节反选格式。
- 固定部分为业务码 3、Nonce 16、含 UIT 的字节 1。按 LV-E 从资料性下限 22 扣掉两个长度字节只剩 20，无法再容纳 UE ID。21 只是 RC1 的外框下限，不证明存在一字节合法身份。
- UIT 0 保留[内层身份](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4)的两字节 LI，内容长度须与剩余区域精确一致且类型为 SUCI。LV 最多容纳 233 字节身份内容，S 对照为 65513。UIT 1 的 [CP-PRUK ID](https://www.etsi.org/deliver/etsi_ts/133500_133599/133503/19.02.00_60/ts_133503v190200p.pdf#page=49) 按 [NAI 上限](https://itecspec.com/3gpp/rel-19/23.003/s/28.7.11) 254 与剩余区域求交，分别为 235 和 254。未验证身份语法或实际可达性。

### 三处 LV-E 的边界

[QoS 类型](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto#L988) 的总长 7–65538 包含 IEI，去掉 IEI 后为 6–65537。按本条 LI 停止，再从后继读取 Session-AMBR 自己的 LV。最大值测试使用合成内容，不推论内部规则合法。

[AA 类型](../../../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto#L2539) 的 V 为 1–65535。两个强制位置都继承下限 1。原下限 3 只作负控。[T](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.zh-CN.md#t-joint) 已有短值实验，本次只迁移其裁决。[下行命令](https://itecspec.com/3gpp/rel-19/24.501/s/6.3.1a.2) 传递所提供的载荷和适用的类型，[上行完成](https://itecspec.com/3gpp/rel-19/24.501/s/6.3.1a.3) 传递上层载荷并按收到的类型回送。单个[载荷](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.13)用 70 标签和两个长度字节，最少还需一个内容字节。仅含它时 V 至少 4，载荷内容最多 65532。若前置三个字节的[载荷类型](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.15)，上限为 65529。额外参数继续占用同一区域。

<a id="aa-direction"></a>

**接收。** §9.11.2.10 的 Type 6 最短总长 4 含 IEI 和两个长度字节。LV-E 省去 IEI。因而 `00 01 A1` 能表达一个[待处理指示](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.17)。长度 0 或声明 1 却缺末字节均不成立。接收方不能仅凭消息表参考总长 5 或过程缺载荷就报长度错。结构可读不保证过程接受。

**配对。** 生成的 R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING 对接收线序和发送序列显式采用 `FollowedBy(X,0x40,0x70)`。保留 adjacent，去掉 one_to_one 的逆要求。允许载荷独立出现。末尾只有类型或中间隔有其他参数均不满足相邻关系。先检原序，不能忽略中间项后重配。未知参数按 §9.11.2.10 忽略。未知、重复、可选项语法错误分别查 [§7.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.1)、[§7.6.3](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.3)、[§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1)。不能从配对检查直接推出整条消息的处置。

**发送。** 命令比对 DN 经 NEF 提供的载荷和关联类型。完成消息在上层给出载荷时比对该载荷，类型来自所收命令。仅 A1、换载荷、漏类型和错回显均不能满足已触发的义务。未触发不表示获准发送。[检查](../../../../../experiments/poc/phase3/a4_scope.py)覆盖两组各八个过程对照。证据留在过程层，不向 Codec 增加 Context。11 个直接和 15 个 ePCO 嵌套来源共享配对规则，只有两个强制位置修改外框。

### 证据与失败条件

[生成器](../../../../../experiments/poc/nas-rc1/build.py)仅对列出的四个引用核实冲突 ID、原值和宽度。原始上限、两项 AA 原始下限与 ID 存入 sources.json 的 prefix_source。保留三个 IE 的 spec_conflicts 及 DO_NOT_ENFORCE_PENDING_REVIEW。Relay 在使用处显式写 255，三处 LV-E 继承 65535。共享 Relay IE 原始 65536 已改为 65535，[使用位置](#length-decisions)保持 255。反展开加来源记录可还原原字段。每个入口独立核对四处，禁止将来出现的其他冲突自动套用本裁决。

[检查器](../../../../../experiments/poc/phase3/a4_delta.py)关联[原行号](../../../../engineering/profiles/nas/schema-fields-v8.csv)和生成描述符，检查上下限、进位、短前缀、短父区、后继和嵌套切点。[入口负控](../../../../../experiments/poc/nas-rc1/check.py)逐处恢复 65536、交换格式或写错 LI，另将两个 AA 下限回退到 3。共 14 个变异均拒绝。固定输入仍有四个冲突记录，生成的消息位置没有超容量上限。范围限外框投影。

## 4. 证明复用边界

使用[表 30](../../../nas-workbook/30.md) 的编号。[表 15](../../../nas-workbook/15.md) 编号含义不同。T0/T1 检查源映射和静态合法性，T2 证明位读写与长度字节序，T3 证明组合后游标和父域不变量，T4 单独检查出现条件。T5/T6 分别用独立字节与结构值验证接收和发送，T7 仅在兼容域推导往返，T8 原指 Go 实现对应及终止性，不能移作 Rust 证明。每个新增字段都需重新核对协议、选项与组合前提。

## 5. 第 8 项消息表核对

依据 TS 24.501 V19.6.2（`24501-j62.docx`）第 8.2、8.3 节下的 58 张消息内容表和固定 DescriptorSet。先按消息条款和标题定位，再将从 1 起算的数据行号与 `encoding_order` 对齐。排除注释行和辅助表。[字段矩阵](../../../../engineering/profiles/nas/schema-fields-v8.csv)同时保留印刷表号与源定位。九张表的标题编号与源记录不同，涉及 50 行。例如第 8.2.24 节 Notification Response 的表号印为 `8.2.2341.1`。保留该差异。

- 669 行的 M/C/O、格式和主 IEI 均一致，包括没有 IEI 及半字节宽度的情况。427 个消息类型字段均匹配 IE 类型条款。62 个字段没有本地条款号，分开保存表格定位和提取出的类型条款。
- 固定快照中，计入标签、长度前缀和共享字节后，621 行匹配表中数值长度或区间。另有 47 行开放区间按 §6 和 §7 分开核对原下限、接收例外和发送限制。剩下一处 V-tail 在表 8.2.28.1.1 中下限为 3，表注允许 Test Mode Control 消息取 2。例外与通常下限分开记录。仅凭两字节不透明内容无法证明内部类型。§3 单独保留四处原始冲突及生成版裁决。
- RC1 另保留 3C 的源表与委托规范冲突。按[委托裁决](delegated-structure-inventory.zh-CN.md#owner-review)取总长 3、6、9，不将此处计作长度前缀溢出。
- 在每条消息内，将半字节键展开到全部低四位。365 个主键和八个别名形成 898 个消息与首字节配对，未发现碰撞。该检查只验证分派键。

独立外框模型按出现位置和标识分别检查可表示的最小及最大端点，同值去重，包含别名。除共用字节的 V 半字节外，822 次精确切片均匹配。固定长度、已声明长度或低于下限的 821 次少一字节检查均失败。V-tail 的最大长度减一仍在外框范围内。51 对 V 半字节的 13,056 次字节模式重组均一致。测试使用合成值，未验证 IE 内部内容或生产实现。

英文源提交 [ae2d8f0e](https://github.com/odango-chan/jiesheng-codec/commit/ae2d8f0e73fa926cfa7ed9e9bc2e99e21c59281c)。

<a id="open-v19"></a>

## 6. 开放长度与正文要求

表中 n 没有给出可发送上限。[反查](../../../../../experiments/poc/phase3/a4_prose.py)沿用 [#28 的长度裁决](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.zh-CN.md#extent-nas)和 M–U1 的分支结果，将 §5 的 47 行按 21 个类型条款重新关联到生成声明。19 处用单字节 LI，28 处用双字节。下表的 V 不含标签与 LI。

| 正文依据 | 与生成版的差异或适用边界 |
|---|---|
| [ABBA](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.10) 三处、[N3QAI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) 两处 | 数值上限分别为 V=255 和 65535，与载体一致。 |
| [Non-3GPP Delay Budget](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) 一处 | 最大 V=65535。正文最小总长 8 给出 V≥5。图中仅时延与标志占 3，使用表为 6–n。保留 C-NON-3GPP-DELAY-BUDGET-MIN-LENGTH。发送取保守子域 V≥5。V=3、4 的结构切点不授权发送，不由此推导接收丢弃。零计数和 PFPI 切点仍按[原裁决](incomplete-rule-impact-audit.zh-CN.md#restricted-preservation)。 |
| [Ciphering Key Data](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) 一处 | 34–2675 给出 V=31–2672，比 65535 更紧。保留 C-9.11.3.18C-CIPHERING-KEY-DATA-MAX-LENGTH。发送检查总长和最多 16 组。收到超过 16 个完整组时只保留前 16 组，止于本 IE 末尾。不能按 16 乘固定宽度，也不从尾部残字节推定第 17 组。超上限接收与单掩码见 [§7](#length-decisions)。 |
| 其余 40 处 | 未从此次 IE 正文取得独立数值上限。保留内容、外层和委托约束。三个 5GS 移动身份使用位置比共享下限 1 更窄，沿用 U1 与位置条件。不能统一放宽。 |

两项独立参照已绑定至[生成声明](#length-decisions)。保留原冲突编号辨认来源。

**嵌套与委托。** [TNAN](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.94) 的 SSID 最多 32 字节。两项均在时 TNGF ID 长 220 恰可与 32 共存，221 超界。[灾难 PLMN 列表](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.83)按三字节步长，不舍入残尾。[AUN3](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.107) 的内部内容在外框下为 32–253，只验证长度。外引 [Network Name](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.3.5a) 仍受 L3 限制，[Supported Codec List](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.4.32) 上界为 m+3。位图超过两字节时网络忽略多余字节，仍处理下一项。两个外引按 TS 24.008 V19.5.0 核对，委托值域仍独立。

**组合恢复。** Registration Accept 位置 39 与 40 分别为十六进制 74 和 75。第一项重复时忽略后项。完整但过短的可选项局部省略。未知 46 的载荷即使是 74 也只按其 TLV 边界跳过。三种截断均不发布前项。依据 [TS 24.007 §11.2.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.4)、[§7.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.1)、[§7.6.3](https://itecspec.com/3gpp/rel-19/24.501/s/7.6.3) 和 [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1)。这里只检查外框。上行仅把历史 P09 的 02/0A 反例接回实际 SEND 和后继 72。[SI6LLA](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) 必须清零，错误置位不改变后继位置。未重跑历史枚举。

<a id="length-decisions"></a>

## 7. RC1 三处长度裁决

**范围。** 固定 TS 24.501 V19.6.2 与 TS 24.007 V19.5.0。[§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1) 将格式列与资料性长度列分开。[§11.2.1](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.1) 规定 LV 与 LV-E 的 LI 分别为一和两字节。表中 V 不计 IEI 与 LI。下列是本版 NAS Profile 选择，不能消除标准自身的矛盾。

| 使用位置 | 4d64efdf 的生成声明 | 本版发送 | 本版接收 |
|---|---|---|---|
| [Relay Key Request](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) | 共享上限 65536，M LV 21–255 | 共享上限修为 65535，唯一使用位置仍为 21–255 | 只读一字节 LI。内层身份按 [§3](#conflicts) 单独检查。必需项错误不局部省略。 |
| [Registration Accept 0x74](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.1) | O TLV-E 31–65535 | V=31–2672，1–16 个完整组 | 结构 30–65535。解释前缀至多 2672，保留前 16 组。 |
| [PDU Session Modification Request 0x73](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7.1) | O TLV-E 3–65535 | V=5–65535，整张列表测量 | 结构 3–65535。逐项消费，禁止用声明长度跳过未解决的 PFPI 分支。 |

**Relay。** 消息格式列直接约束该使用位置。[§9.11.3.89](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) 的 Type 6 和图示仍支持另一种解释。保留 S 的隔离反例。共享上限仅代表两字节容量。禁止利用它生成另一个入口、猜测格式或失败重试。当前绑定仅与采用相同约定的对端互通。

**Ciphering Key Data。** [§9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) 描述 IE 总长 34–2675。按 #28 保留每组 29+c+e+n+t 的测量。c 为 c0 长度，e 和 n 是两个掩码长度，t 为 TAI 内容长度。单组 c=t=0 且仅一字节掩码有适用位得到 30。RC1 容错读取该完整形状，单独发送不满足 31。两组各 30 可以满足总下限。禁止为凑下限补字节或提高 c0 下限。

每组取 c=16、e=n=5、t=112，[16 个单 TAI 分表](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9)各占 7 字节，构成 16×167=2672 的结构见证。相同的 LI=2673 有两种结果。16 个完整组后多一字节，保留 16 组并忽略尾部。若第 16 组本身需要第 2673 字节，受支持前缀内无法闭合，按本版策略局部省略整个可选项，不能发布 15 组或伪造完整组。只记录尾部跨度，不声称已解出第 17 组。没有验证外部时间、身份或全部业务值域。

**Delay Budget。** [§9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) 的最小总长 8 对应发送下限 5。时延与标志占 3。两个无附加字段的条目共 6，长度检查通过。单条 V=3 或含零计数的 V=4 可按图定界，作为接收容错。3 字节条目加一个残字节则省略。零计数没有获得过程许可。先查 QFI 计数和可用区，再到 PFPI 的未支持切点。是否为 PIN 请求特定 QoS 由 [§8.3.7.16](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7.16) 和 [§6.4.2.2](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.2) 另判。

**恢复与验证。** 先验证原始 LI 对应的区域完整。[§11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) 要求忽略超长扩展，对旧版合法短格式另有兼容规定。上述短形状是 RC1 明示的接收选择，未假设旧版证明。[§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7.1) 只在可选项内已确定语法错误且有可靠边界时局部省略。下一项 0x75 或 0x36 始于原 LI 终点。父区截断、预算耗尽、未支持均不作为成功恢复。

[生成器](../../../../../experiments/poc/nas-rc1/build.py)在 NAS 私有 Component 上写入发送上下限、接收前缀、列表成员及收发数量限制。接收下限取共享类型。保留 v8 冲突记录作为来源。只在比对时用 TYPE_CHANGES、prefix_source 和 figure_source 恢复旧值。58 个入口核对声明。除 §3 的 14 个变异外，另拒绝 14 个方向字段变异与 2 个共享类型回退。[检查器](../../../../../experiments/poc/phase3/a4_lengths.py)读取生成描述符，覆盖 c0=0/1/2/16、父区、局部长度、数量及后继。A4 证据限于结构投影。实际加载和执行保持归 A5–A6。
