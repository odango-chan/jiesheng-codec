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

本轮验证了计数，并将 Rule ID 关联到字段引用。它没有独立证明 113 条规则声明的每个边界都正确。下一轮应先处理**78 个没有字段本地 Length/Count/Bit Width 元数据的字段引用**，逐层追踪外层布局，直到确定精确有界区域。然后再依据规范表格核验 45 个显式字段本地 Bit Width。每个引用都需要记录：

1. 在父区域内的准确起点和终点；
2. 边界来源是固定宽度、Length 字段、Count、Discriminator，还是有界父区域的末尾；
3. 原始字节能否无损保留，包括未知/保留值；
4. 内部解释由哪一层负责，其规范/版本是否固定；
5. Encode 与 Decode 的消费和保留行为是否对称。

不能把边界已知夸大成委托值的语义已经验证。也不能通过增加调用方 Context 参数解决值域委托问题。

## 7. 机器可读清单

[delegated-structure-registry-v8.csv](delegated-structure-registry-v8.csv) 包含 123 个字段级引用行，覆盖 8 个 Vendored NAS Protobuf 文件中的全部 115 个 Delegated Structure Rule ID。它是固定版本的审计摘录，不是第二份事实源。
