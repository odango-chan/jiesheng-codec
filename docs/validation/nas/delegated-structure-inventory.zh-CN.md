# NAS Delegated Structure 清单——Registry v8

**结论：** 已复现源清单；全部 Delegated 规则的字节边界逐项复核仍未完成。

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

- Unknown Packet Filter Component：组件自身宽度未知。只有包含它的 PacketFilter Content Length 能确定无歧义的结束位置时，才能保留 Opaque Tail；否则 fail-closed。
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

[delegated-structure-registry-v8.csv](delegated-structure-registry-v8.csv) 包含 123 个字段级引用行，覆盖 8 个 Vendored NAS Protobuf 文件中的全部 115 个 Delegated Structure Rule ID。它是固定版本的审计摘录，不是第二份事实源。

## 8. 第 8 项边界复核

按规则 ID 和所属类型下的字段名，将 123 个引用键全部关联到[规则矩阵](schema-rules-v8.csv)。结合[字段矩阵](schema-fields-v8.csv)读取 `delegation_evidence`。以下按引用位置计数。

- 45 个本地位宽中，38 个直接匹配规则固定宽度。六个 PLMN 数字的掩码互不重叠，合计覆盖 24 位。NR 小区标识的 36 位与四个固定备用位合计覆盖五字节。如果每个 PLMN 数字分别消费规则宽度，就会越界。
- 78 个没有本地位宽的引用中，六个可取 Registry 的固定宽度。41 个单字段包装类型能直接看到外层消息字段，其中 33 个有长度前缀，八个存在下述 TV 冲突。另有 28 个需要沿嵌套路径核对，含 19 个长度界定和九个余量界定的引用。TimeDuration 需要独立入口边界。两个引用仍不完整。

**TV 冲突。** [选项合同](../../../examples/NAS/nascodec/v1/nas_options.proto)将 LENGTH_DELIMITED 定义为由 NAS 长度字段划界。八个标记的包装类型均无内部长度。对应十个使用位置在 Descriptor 和 TS 24.501 消息表中均为 TV。

| TV 情况 | 所属类型 | 候选交接方式 |
|---|---|---|
| TV-3，六处 | GprsTimer、AuthenticationParameterRand、EpsNasSecurityAlgorithms、TimeZone、TimeZoneAndTime | 在标签后分别交接 1、16、1、1、7 字节值。 |
| TV-1，四处 | ImeisvRequest、Non3gppNwProvidedPolicies、ReleaseAssistanceIndication | 只投影共享字节低四位，显式规定这四位在 bytes 字段中的表示。 |

RAND 使用 `21 FF` 后接另外 15 个值字节时，完整外框为 17 字节。若把 FF 当长度，就会要求 255 字节。TV-1 更改低四位时必须保留高位标签。不能把整个带标签字节交给只处理值的委托方。激活前必须解决冲突。优先使用显式的出现位置边界，适用时使用既有固定宽度。这些情况不要求新增编码格式。评审前保持固定副本不变。
