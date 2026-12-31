# NAS Delegated Structure 清单——Registry v8

**范围。** 固定 v8 的历史状态见 §1–8。RC1 的[最终委托合同](#phase3-contract)按位置区分交接、受限和拒绝。

## 1. 固定来源

- 仓库：`odango-chan/ca-schemas`
- 提交：`73b5a7cba27c92217933cec87d414cf408812888`
- Schema：2.4.0；Registry：v8
- Vendored 规则文件：`examples/NAS/schema/nas_rules.proto`
- Blob SHA：`a5bd9f532c380109c4ee103d351c47d130a0027d`
- 本清单将 Registry 规则与 8 个 Vendored NAS `.proto` 文件中的 `delegation_rule_id` 引用关联。

## 2. 复现计数

| 项目 | 数量 |
|---|---:|
| `DELEGATED_STRUCTURE` 规则 | 115 |
| Readiness 为 `DELEGATED` | **113** |
| Readiness 为 `INCOMPLETE` | **2** |
| `boundary_known=true` | 113 |
| `boundary_known=false` | 2 |
| `value_domain_delegated=true` | 115 |
| 字段级 `delegation_rule_id` 引用 | 123 |
| 被引用的唯一 Rule ID | 115 |
| 扫描的 Vendored NAS Protobuf 文件 | 8 |
| 字段类型 | 106 bytes、16 uint32、1 uint64 |
| 字段 value_source | 89 delegated、34 wire |
| 字段本地固定宽度元数据 | 45 个引用显式声明 bit_width |
| 父级边界 | 78 个引用没有字段本地 Length/Count/Bit Width，依赖外层布局/边界合同 |

因此，当前源数据实际是 **113 条 DELEGATED + 2 条 INCOMPLETE**，不是 114 + 1。两条不完整的 Delegated 规则是：

- `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`
- `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`

另一个 `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` 属于 `ELEMENT_LAYOUT`，不属于 `DELEGATED_STRUCTURE`。

SOR Shape 规则现在已经找到确定性的 TS 23.032 V19.0.0 长度映射（见 [incomplete-rule-impact-audit.zh-CN.md](incomplete-rule-impact-audit.zh-CN.md)）。上游跟踪为 [ca-schemas Issue #58](https://github.com/odango-chan/ca-schemas/issues/58)。固定 Registry 仍标记该规则为 INCOMPLETE，直到权威源文件和测试完成更新。

## 3. 这些计数代表什么

所有 Delegated 规则都声明 `value_domain_delegated=true`。值域委托并不自动意味着通用 Codec 需要外部解析器或调用方 Context。

对于 113 条 `DELEGATED` 规则，源文件声明其字节边界已知。基础结构 Codec 因此可以确定该字段的线上表示范围并保留原始表示，但必须先核验声明边界与实际布局一致。不能自行推测内部语义。确有需要时，由更高层协议组件解释保留值。

对于两条 `INCOMPLETE` 规则，源文件声明边界未知，需要特殊处理：

- Unknown Packet Filter Component：组件自身宽度未知。父区终点不能证明组件终点。受限裁决见 §9。
- SOR GAD Shape Description：适用的 TS 23.032 Release 19 类型表可以根据当前 Shape Header 推导确定长度。这属于源 Registry 修正和测试任务，不是调用方 Context 需求。

## 4. 字段引用关联

123 个字段级引用覆盖 115 个唯一 Delegated Rule ID。其中四条规则被多个字段复用：

| 规则 | 字段引用数 |
|---|---:|
| `R-DELEGATED-PLMN-IDENTITY` | 6 |
| `R-DELEGATED-REGISTRATION-WAIT-RANGE` | 2 |
| `R-DELEGATED-SNSSAI-SST` | 2 |
| `R-DELEGATED-SNSSAI-SD` | 2 |

机器可读 CSV 每个字段级引用一行（共 123 行）。它包含规则 Readiness/Boundary 声明、Message 和 Field 身份、Protobuf 字段类型、value_source、字段本地 bit_width/Length/Count 元数据、源文件/行号、委托规范/条款及 Boundary 引用。78 个依赖父级边界的引用是下一轮边界复核的优先对象。

## 5. Delegated Owner 清单

113 条源状态为 DELEGATED 的规则，其值域 Owner 分布如下：

| Owner 类型 | 规则数 |
|---|---:|
| 3GPP | 97 |
| IETF | 5 |
| ITU-T | 1 |
| IEEE | 3 |
| Application / Upper Layer | 4 |
| 未识别的前向兼容 Owner | 3 |
| 合计 | 113 |

文本扫描发现 50 条规则的 Specification 字符串写明版本/版次未声明或未确定。这是一个**待复核清单**，不是 50 个已确认的缺失依赖。若 TS 24.501 使用非特定 3GPP 引用，第 2.2 节会将其解析为同一 Release 中的最新版本。其他标准及应用层负载仍需各自确定来源和所有权。

## 6. 审计边界与下一步

本轮验证了计数，并将 Rule ID 关联到字段引用。它没有独立证明 113 条规则声明的每个边界都正确。第 8 节区分固定宽度、外框和待核对的路径。每个引用都需要记录以下信息。

1. 在父区域内的准确起点和终点；
2. 边界来源是固定宽度、Length 字段、Count、Discriminator，还是有界父区域的末尾；
3. 原始字节能否无损保留，包括未知/保留值；
4. 内部解释由哪一层负责，其规范/版本是否固定；
5. Encode 与 Decode 的消费和保留行为是否对称。

不能把边界已知夸大成委托值的语义已经验证。也不能通过增加调用方 Context 参数解决值域委托问题。

## 7. 机器可读清单

[delegated-structure-registry-v8.csv](../../../../engineering/profiles/nas/delegated-structure-registry-v8.csv) 包含 123 个字段级引用行，覆盖 8 个 Vendored NAS Protobuf 文件中的全部 115 个 Delegated Structure Rule ID。它是固定版本的审计摘录，不是第二份事实源。

## 8. 第 8 项边界复核

按规则 ID 和所属类型下的字段名，将 123 个引用键全部关联到[规则矩阵](../../../../engineering/profiles/nas/schema-rules-v8.csv)。结合[字段矩阵](../../../../engineering/profiles/nas/schema-fields-v8.csv)读取 `delegation_evidence`。以下按引用位置计数。

- 45 个本地位宽中，38 个直接匹配规则固定宽度。六个 PLMN 数字的掩码互不重叠，合计覆盖 24 位。NR 小区标识的 36 位与四个固定备用位合计覆盖五字节。如果每个 PLMN 数字分别消费规则宽度，就会越界。
- 78 个没有本地位宽的引用中，六个可取 Registry 的固定宽度。41 个单字段包装类型能直接看到外层消息字段，其中 33 个有长度前缀，八个存在下述 TV 冲突。另有 28 个需要沿嵌套路径核对，含 19 个长度界定和九个余量界定的引用。TimeDuration 需要独立入口边界。两个引用仍不完整。

**TV 冲突。** [选项合同](../../../../../tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto)将 LENGTH_DELIMITED 定义为由 NAS 长度字段划界。八个标记的包装类型均无内部长度。对应十个使用位置在 Descriptor 和 TS 24.501 消息表中均为 TV。

| TV 情况 | 所属类型 | 候选交接方式 |
|---|---|---|
| TV-3，六处 | GprsTimer、AuthenticationParameterRand、EpsNasSecurityAlgorithms、TimeZone、TimeZoneAndTime | 在标签后分别交接 1、16、1、1、7 字节值。 |
| TV-1，四处 | ImeisvRequest、Non3gppNwProvidedPolicies、ReleaseAssistanceIndication | 只投影共享字节低四位，显式规定这四位在 bytes 字段中的表示。 |

RAND 使用 `21 FF` 后接另外 15 个值字节时，完整外框为 17 字节。若把 FF 当长度，就会要求 255 字节。TV-1 更改低四位时必须保留高位标签。不能把整个带标签字节交给只处理值的委托方。激活前必须解决冲突。优先使用显式的出现位置边界，适用时使用既有固定宽度。这些情况不要求新增编码格式。评审前保持固定副本不变。

<a id="a4-handoff"></a>
## 9. #39 · 逐路径核对 RC1 的委托边界

[增量检查](../../../../../experiments/poc/phase3/a4_delta.py)按宿主和字段反展开 123 个引用。115 个 ID 与 §7 一致。原始委托规则为 113 条 DELEGATED 和 2 条 INCOMPLETE。修订后仅 SOR 形状改变就绪状态和边界已知标志，并固定委托版本。生成版为 114 条 DELEGATED 和 1 条 INCOMPLETE。按 DELEGATED_STRUCTURE 种类统计，排除同状态的布局规则。保留 §8 的分组。以下路径数按[入口和规则](../../../../engineering/profiles/nas/schema-paths-v8.csv)计，每对只走一条原见证。检查每段类型、重复标记和末端绑定。出现一次不能证明所有运行分支都能到达。

| §8 的未决项 | RC1 结果 | 仍须满足 |
|---|---|---|
| 19 个长度界定引用 | 135 条路径。检查链上长度字段反向引用本宿主。例：两种 RemoteUeId 都绑定 RemoteUeContext.length_of_remote_ue_id。 | 分支内扣除已消费前缀。ServiceLevelAaParameter 的长度宽度受所选行控制。不可用整条参数的大小代替剩余 FQDN。 |
| 9 个余量界定引用 | 19 条路径。其中 5 条取条目或数据集终点，13 条有外层消息前缀，1 条需独立 EcsAddress 终点。 | 先验证父区，再扣除前序字段。PayloadContainerEntry 还须扣除控制字节和可选项。 |
| 独立入口 | 上述 154 对中，消息 150 对，独立 IE 4 对。TimeDuration 另计，无直接消息位置且未声明上下限。 | [§10](#owner-review) 已确认原候选。须有三个可用字节。 |
| 源中两个不完整引用 | SOR 形状涉及 2 对，未知过滤器组件涉及 4 对。 | 见[分支裁决](incomplete-rule-impact-audit.zh-CN.md#a4-restricted)。使用已有的形状表。不得把未知组件吞至父区末尾。 |

[表 8.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.1.1)、[8.2.19](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.19.1)、[8.2.25](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.25.1)、[8.3.2](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) 和 [8.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.9.1) 支持六处 TV-3 的固定取值。[8.2.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.1)、[8.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.10.1)、[8.2.25](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.25.1) 和 [8.2.30](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.30.1) 支持四处 TV-1。生成版按位置交接。TV-3 每处变化首值字节 256 次，其余字节固定。TV-1 在 bytes 中交接一个高四位为零的八位组，发送拒绝 16–255，按原标签复合。逐处检查错误标签、短父区和后继。八条原始规则均写 LENGTH_DELIMITED。[生成版](../../../../../experiments/poc/nas-rc1/profile_delta.py)对五条 TV-3 使用 FIXED_OCTETS，对三条 TV-1 使用 NAS 私有的 TV_NIBBLE。每处分别恢复旧长度标志、篡改宽度、添加前缀或更改标签位宽，40 个变异均拒绝。后续值域核对见[§10](#owner-review)。

<a id="owner-review"></a>

## 10. RC1 · 委托版次与有效值域

[版本表](../../../../../experiments/poc/nas-rc1/editions.py)按规则 ID 关联 §7 清单。Actions 工件中的 `delegates.json` 逐条列出原引用、条款、选定版次或分派类别、边界、宽度及字段路径。依据[第 2 章](https://itecspec.com/3gpp/rel-19/24.501/s/2)固定 22 个对照版次，供复核时重现。换版需重查受影响条款，不保证自动跟随新版。

115 条规则、123 个位置中，62 条补齐版次（60 条 3GPP 主规范和下列两条外部引用）。其中 59 条仅变更版本信息，两条同时修订 TV 边界，一条修订 TimeDuration。115 条的值域仍归各自的委托方。114 条声明边界已知，未知过滤组件仍无独立宽度。[检查程序](../../../../../experiments/poc/phase3/a4_acceptance.py)将每个位置关联到实际生成字段，拒绝丢失引用、版次漂移和绕过委托，另核对 32 个 IE 的值长范围。范围一致只证明可交接的字节区间。

| 协议依据 | RC1 与验收裁决 |
| --- | --- |
| [时长](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.19)、[切片定时器](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108)与 [TS 24.301 V19.8.0](https://www.etsi.org/deliver/etsi_ts/124300_124399/124301/19.08.00_60/ts_124301v190800p.pdf) §9.9.3.68 | TLV 共五字节，秒数占三字节。独立 TimeDuration 固定 V = 3，切片定时器保持同宽。不得直接取调用方全部余量。 |
| [信息](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.20)、[配置](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.21)、TS 24.301 §§9.9.3.69–70 和 [Registration Accept](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.1) | 3C 消息表总长 3–6，委托规范允许 3–9。一个控制字节，每个存在标志再加三字节。类型与使用位置统一按委托规范取 V 1–7，来源中保留原 1–4。精确形状只有 1、4、7。两种 IE 分别使用位 4/5 和 2/3，逐一核对各 256 种首字节。3C 已定界、缺少标志指定的字段且无合法旧版解释时局部忽略，父区截断则停止，多余字节不使 5C 起点前移（[§11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2)）。形状与过程仍需委托方核验。 |
| [PSI 2](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.41)、[TS 24.007 §11.2.3.1b](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.3.1b)、[IP 头压缩](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.24) | PSI 保留八位原码，有效域补为 0–15。零表示未分配，超过 15 的码保留。MAX_CID 已把 16 位限制为 1–16383。不得将保留码掩成有效码。 |
| [TS 24.008 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf) §10.5.6.13、[TS 23.003 V19.8.0](https://www.etsi.org/deliver/etsi_ts/123000_123099/123003/19.08.00_60/ts_123003v190800p.pdf) §28.4.2 与 [S-NSSAI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.8) | 核对 PLMN 六个半字节，仅 MNC 第三位可用 F 填充。同时携带映射 SST 和 SD 时，无关联 SD 保留三字节 FFFFFF。零值和缺席均不能替代此八字节布局中的标记。 |
| [鉴权响应](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.17)和 [TS 33.501 V19.7.0](https://www.etsi.org/deliver/etsi_ts/133500_133599/133501/19.07.00_60/ts_133501v190700p.pdf) §A.4 | 保留 16 字节 RES* 特化，不能把 EPS 响应的全部长度引入此处。检查不涉及鉴权计算。 |

外部验收需要逐使用位置给出实际委托方、版本及正反向量。[TNAN SSID](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.94) 选用 [IEEE 802.11-2024](https://standards.ieee.org/standard/802_11-2024.html)。TMGI 的号码分配参考 [ITU-T E.212 (06/2024)](https://www.itu.int/rec/T-REC-E.212-202406-I/en) 附录 A，数字打包仍依 TS 24.008。版次记录不能证明 SSID 有效或网络号已分配。应用自定义和按选择器分派的条目需提供实际应用或分支合同。保留明确的 RFC 编号和带年份的 IEEE 引用。已知终点不证明未知值的语义合法。继续执行[受限准入](incomplete-rule-impact-audit.zh-CN.md#a4-restricted)。

<a id="phase3-contract"></a>

## 11. #7 最终委托合同

**交付范围。** 对每次出现，调用方先绑定 Profile 版本、方向、宿主、字段及已选分支。以[原清单](../../../../engineering/profiles/nas/delegated-structure-registry-v8.csv)的规则和字段为键，查同一次构建的 `nas-rc1/delegates.json` 取得来源、版次、条款、责任方、定界方式及宽度。再用 `phase3-NAS-RC1/scope-review.json` 的 `support.handoffs` 和 `support.fields` 找到计划参数与实际引用路径。123 个声明展开为 865 条结构路径，含受限和未必选中的分支。规则、字段与调用路径分开计数。

| 交接类别 | 规则 / 字段 | RC1 收发权限 |
|---|---|---|
| standard | 103 / 111 | [§10](#owner-review) 固定 22 个 3GPP 版次和两项外部版本，另保留各 RFC 编号及带年份的 IEEE 身份。按各条实际依赖取子集。只交付已定位的值。码点分配、应用合法性和过程许可留给对应规范责任方。 |
| application | 4 / 4 | OS 应用 ID、AA 载荷、ECS 上层信息及附加信息只保留有界内容和存在性。应用未指定时不解释含义，不代填发送值。 |
| selected | 3 / 3 | Payload Container、其多载荷条目及 PCO 单元需保留各自有效选择证据。仅在声明允许时交接不透明值。选择依赖未知或未保留时不得猜测类型或落入普通补集。 |
| unknown | 4 / 4 | Type 6、ePCO、QoS Flow 和 AA 未知项分别遵守各自接收规则。先核对父区及长度。只在获准位置忽略或保留，不从接收行为推出发送许可。7D 中的 7E/7F 仍须上抛。 |
| stop | 1 / 1 | 未知包过滤组件无独立值宽度。取得类型后、接触未知内容前返回 Unsupported。不得吞掉父区余量。 |

**准入与失败。** 仅准入与上述受限范围相容的调用。缺少影响定界、分派或错误处置的必需合同，或 Profile、规则、版次和绑定不匹配时，Load 不发布该计划。若仅在运行时选中已标记的不支持分支，执行[受限切点](incomplete-rule-impact-audit.zh-CN.md#a4-restricted)。有界原样交接不要求调用外部解析器。需要语义解释时，必须另有匹配该分支和版本的委托实现。

**游标与预算。** 调用方拥有外框和后继。按[§9](#a4-handoff)给出当前值的精确位段或剩余区间，禁止重复消费标签、共享位或前缀。接收核对终点和返回值，发送核对实长、计量和写出一致。执行委托前预留共享预算，返回时核账。越界、超预算或结果不符不得提交部分结果。局部忽略仅适用已定界且明确授权的协议错误。上述是设计合同，实际委托方、值域向量及资源核账另验。
