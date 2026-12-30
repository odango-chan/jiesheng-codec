# NAS INCOMPLETE 规则影响范围审计——Registry v8

**状态。** 已映射三条 `INCOMPLETE` 规则。[§7](#support-cases) 区分整个声明范围的 Load 拒绝和显式受限合同内的局部分支判定。尚未认证运行时支持。

## 1. 固定基线

- 来源：`odango-chan/ca-schemas` 提交 `73b5a7cba27c92217933cec87d414cf408812888`
- Vendored Schema：2.4.0
- Registry：v8，共 833 条规则
- 本地源文件：`examples/NAS/schema/nas_rules.proto`、`nas_5gsm.proto`、`nas_5gsm_ies.proto`、`nas_5gmm.proto`、`nas_5gmm_ies.proto`
- 以下三条是 Registry v8 中仅有的 `readiness=INCOMPLETE` 规则。

## 2. 影响范围汇总

| 规则 | 分类 | 准确影响路径 | 实际影响 |
|---|---|---|---|
| `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` | 已知线缆边界缺口 | `PduSessionModificationRequest.non_3gpp_delay_budget.delay_budgets[].packet_filters` | 仅 PFPI=1 的 Packet Filter 分支不完整。当前源规则要求该分支 fail-closed。IE 中其他字段（包括有计数的 QFI 列表）不会因此变成不完整。 |
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | 扩展处置 | `QosRule.packet_filters.packet_filters[].components[]` 及延迟预算过滤器路径 | 缺失组件宽度时无法单独提取。独立的有界残尾提案见 §3.2。 |
| `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` | 已找到确定性的静态长度映射；等待源 Registry 更新 | `RegistrationAccept.sor_transparent_container.update_data.additional_parameters.sor_snpn_si_ls` → 本地化 SNPN/GIN Info List → `SorSnpnInfo.location_assistance_information.geographical_area_descriptions.descriptions[].shape_description` | 仅影响嵌套 Geographical Area Description 分支。TS 24.501 的非特定引用按 Release 19 解析为 TS 23.032 V19.0.0；其类型表可根据首字节确定固定/公式长度。Vendored Registry 在映射和测试合入前仍标记该规则为 INCOMPLETE。 |

## 3. 逐条结论

### 3.1 `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT`

**规范来源：** 3GPP TS 24.501 V19.6.2 §9.11.4.37、表 9.11.4.37.1 和图 9.11.4.37.2。

**消息/IE 出现位置：**

- 消息：`PduSessionModificationRequest`（5GSM Message Type `0xC9`）。
- 字段：`non_3gpp_delay_budget`，IEI `0x73`，TS 24.501 §8.3.7.16。
- 嵌套值：`Non3gppDelayBudget.delay_budgets[]`。
- 不完整字段：`Non3gppDelayBudgetEntry.packet_filters`，由 Packet Filter Present Indicator（PFPI）选择。

每个 Entry 包含固定两字节的 Delay Value 和一个 Flag Octet。QFI 分支有明确的 QFI Count，因此可以独立确定边界。Packet Filter 分支复用 `PacketFilterList`，但该 Wrapper 和每个 Delay Budget Entry 都没有 Packet Filter Count 或 Entry Length。

当多个 Delay Budget Entry 连续编码时，无法区分一个 Entry 中 Packet Filter List 的结束位置和下一个 Entry 的起始位置。源数据将其记录为 `C-NON-3GPP-DELAY-BUDGET-PF-LIST-BOUNDARY`。

缺口位于 PFPI=1 分支。必需闭包包含该缺口时阻断整个 Load 请求。若已准入明确排除项，则在标志处停止。不得用外层 IE 终点充当过滤器列表终点。

源侧探测记录包含一个外层长度有效、PFPI=1 的向量。108-rule 0xC9 子集将其拒绝为 `INCOMPLETE_RULE`。这证明了声明的 fail-closed 行为，不代表生产 Codec 已完整实现。

### 3.2 `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT`

**规范来源：** 3GPP TS 24.501 V19.6.2 §9.11.4.13、表 9.11.4.13.1。

**Schema 路径：**

`RequestedQosRules.qos_rules[] → QosRule.packet_filters → PacketFilterList.packet_filters[] → PacketFilter.components[] → PacketFilterComponent.unknown`。

`RequestedQosRules` IE 出现在：

- `PduSessionModificationRequest.requested_qos_rules`（IEI `0x7A`，§8.3.7.7）；
- `PduSessionEstablishmentAccept.authorized_qos_rules`（必选 LV-E，§8.3.2.1.1）；
- `PduSessionModificationCommand.authorized_qos_rules`（IEI `0x7A`，§8.3.9.6）。

同一个 `PacketFilterList` 类型也被 `Non3gppDelayBudgetEntry.packet_filters` 引用。

Type Octet 决定组件格式。对于当前 Schema 未建模的组件类型，无法从现有类型化组件表推导其 Value 宽度。源 Registry 将其明确标记为前向兼容边界，而不是已知的 0xC9 协议要求。

**边界区别：**

- 在 QoS Rule 中，外层 `PacketFilter` 有 `length_of_packet_filter_contents`。它能确定整个 Packet Filter Contents 的边界。未来若要保留未知类型，可以将其 Type Octet 和该有界 Contents 的剩余字节作为一个 Opaque Tail 保存，然后停止解析该 PacketFilter 中后续组件。不能假装 Opaque Tail 就是某个具有独立边界的组件 Value。
- 在 Non-3GPP Delay Budget 分支中，外层 List/Entry 没有每项 Length 或 Count。因此，另一个 `R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT` 缺口会阻止安全确定 List 边界。

对于未来获授权的有界残尾，令 t 为已保存的类型起点，E 为已验证的过滤器内容终点。精确保留 `[t,E)` 及来源与范围，已读类型只计一次。只能从 E 恢复。禁止编辑残尾内部或声称知道其中的组件数。重发须有独立的无损发送绑定且外层约束不变。

先按当前版本规定处置。未来原样保留方案须同时具备显式授权和已证过滤器终点。单有运行时能力无法确立任一前提。其他类型化分支分别处理。

### 3.3 `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION`

**规范来源：** 3GPP TS 24.501 V19.6.2 §9.11.3.51、表 9.11.3.51.5 和图 9.11.3.51.11C；Shape 编码引用 3GPP TS 23.032 §7.3 和表 2a。

**顶层消息/IE 出现位置：**

- 消息：`RegistrationAccept`。
- 字段：`sor_transparent_container`，IEI `0x73`，§8.2.7.21。
- `RegistrationComplete` 中也存在同名字段，但该出现位置固定为 17 个 Value Octet，表示确认形式。它不能包含 Update Data/GAD 分支，因此不受本规则影响。

**准确嵌套路径：**

```text
RegistrationAccept.sor_transparent_container
  .update_data
  .additional_parameters
  .sor_snpn_si_ls
  .ch_controlled_prioritized_list_of_preferred_snpns_for_localized_services
     .snpn_infos[]
  或
  .ch_controlled_prioritized_list_of_preferred_gins_for_localized_services
     .gin_infos[]
  .location_assistance_information
  .geographical_area_descriptions
  .descriptions[]
  .shape_description
```

本地化 SNPN 和 GIN Info List 都复用 `SorSnpnInfo`，因此两条路径最终都会到达同一个不完整的 Shape Description 字段。只有当 SOR Update Data/Additional Parameters 的 Flag 包含 SOR-SNPN-SI-LS，Localized Info 包含 Location Assistance Information，且 GADI 选择 Geographical Area Descriptions 时，才会进入该路径。

TS 24.501 的 [4B] 引用没有在引用旁写明 TS 23.032 版本，但版本仍可确定。TS 24.501 第 2.2 节规定：对 3GPP 文档的非特定引用，指向同一 Release 中的最新版本。[4B] 正是对 TS 23.032 的非特定引用。ETSI [官方归档](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/)在 Release 19 下列出的版本为 **TS 23.032 V19.0.0（Release 19）**。因此，TS 24.501 V19.6.2 适用的 Shape Table 是 V19.0.0。这是规范引用解析规则的结果，不是猜测版本。可直接核对 [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) 第 2.2 节和 [TS 23.032 V19.0.0](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf) 表 2a、第 7.3 节。

TS 24.501 图 9.11.3.51.11C 将一个八位组的 Type of Shape 放在 Shape Description 之前。TS 23.032 V19.0.0 表 2a 和第 7.3.1–7.3.7 节给出以下确定性长度。下表长度是一个八位组的 `type_of_shape` 字段**之后**的 `shape_description` 长度：

| Type Code（高四位） | Shape | 包含 Type Octet 的总长度 | `shape_description` 长度 |
|---:|---|---:|---:|
| `0x0` | Ellipsoid Point | 7 | 6 |
| `0x1` | Ellipsoid Point with uncertainty Circle | 8 | 7 |
| `0x3` | Ellipsoid Point with uncertainty Ellipse | 11 | 10 |
| `0x5` | Polygon | `1 + 6n`，`n=3..15` | `6n`（18..90） |
| `0x8` | Ellipsoid Point with Altitude | 9 | 8 |
| `0x9` | Ellipsoid Point with Altitude and uncertainty Ellipsoid | 14 | 13 |
| `0xA` | Ellipsoid Arc | 13 | 12 |
| `0xB` | High Accuracy Ellipsoid Point with uncertainty Ellipse | 13 | 12 |
| `0xC` | High Accuracy Ellipsoid Point with Altitude and uncertainty Ellipsoid | 18 | 17 |
| `0xD` | High Accuracy Ellipsoid Point with scalable uncertainty Ellipse | 13 | 12 |
| `0xE` | High Accuracy Ellipsoid Point with Altitude and scalable uncertainty Ellipsoid | 18 | 17 |

Polygon 的首字节低四位携带点数（3–15），每个点占六个八位组。因此必须完整保留 `type_of_shape` 首字节；在计算长度前不能将它掩码成仅四位的 Type Code。非 Polygon 类型的低四位是相应 Shape Layout 规定的 Spare。表 2a 中 `0x2`、`0x4`、`0x6`、`0x7` 和 `0xF` 为保留值，不得猜测其宽度。

外层 `SorSnpnInfo` Length 可以限定整个 Info Record，但解析器仍需要每个 Shape 的长度，才能定位下一个 Description 及后续 Optional Field。现在该长度可由当前消息首字节静态推导；它不是调用方 Context，也不需要会话状态。

**处理结论：** 技术解决方案已经明确：使用 TS 23.032 V19.0.0 的版本化类型长度映射，替换未解析的 Delegate。上游跟踪：[ca-schemas Issue #58](https://github.com/odango-chan/ca-schemas/issues/58)。在该映射进入权威 Registry 并完成测试之前，Vendored 源规则仍保持 `INCOMPLETE`，选择 GAD 路径时仍须 fail-closed。其他 SOR 分支（包括确认形式）不受影响。

## 4. 消息覆盖结论

Registry 中的三条 INCOMPLETE 规则不意味着三条完整 NAS 消息都不支持。

- 已知的 0xC9 缺口，是 PDU SESSION MODIFICATION REQUEST 中一个有条件的嵌套分支。
- Unknown Packet Filter Component 是前向兼容情况，只影响未知组件类型；已知类型化组件不受影响。
- SOR 缺口，是 Registration Accept 的 SOR Update Data Payload 中一个深层嵌套的 Optional 分支。Registration Complete 的固定确认形式不受影响。

按源版本、入口、引用点、传输方向、操作、分支和规定结果统计覆盖。分别报告类型化、原样、委托、静态不可达、排除及未决项。跨版本保留原始分母。

## 5. 剩余决策

1. **Delay Budget：** 除非规范来源给出确定的 Per-entry Boundary，否则 PFPI 分支继续 fail-closed。调用方 Context 无法修复缺失的线上边界。
2. **Unknown Packet Filter Component：** 决定通用 Value Model 是否支持有界 Opaque Tail 保留，并在该位置停止组件解析。该合同被接受并测试之前，未知类型继续 unsupported。
3. **SOR Shape Description：** 适用来源已按 TS 24.501 第 2.2 节解析为 TS 23.032 V19.0.0。将上表作为静态类型化长度推导加入权威 Registry，并测试全部定义的 Type Code 和 Polygon 点数。不能要求调用方提供 Shape Width。
4. 完成上述决策后，再将剩余 ELEMENT_LAYOUT、DELEGATED_STRUCTURE、LENGTH_DERIVATION、COUNT 和 PLACEMENT 规则映射到通用合同。现有全局设计门禁未解除前，不启动生产 Rust 实现。

## 6. 证据边界

§3.3 已确定引用版本。源集成和测试仍待完成。三条规则保留 v8 就绪状态。下列检查仅用源投影和合成片段。

<a id="support-cases"></a>

## 7. NAS-R06 · 范围及分支见证 · 提案

### 7.1 从引用到判定

按就绪状态从 [833 条源规则](../../../examples/NAS/schema/nas_rules.proto)取出 §2 的三个精确规则 ID。按[路径清单](schema-paths-v8.csv)的规则列连接，排除路径文本中的附带提及。共有 7 个来源与规则组合，涉及 6 个消息字段。这是这些来源的结构可达上界，不能据此计算消息通过率。

| 规则与结构组合数 | 受限版本判定提案 | 范围扩大反例 |
|---|---|---|
| [§3.1 · 1](../../../examples/NAS/schema/nas_rules.proto#L818-L869) | 单独验证条目前缀。在 QFI 块前绑定[标志](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2990-L3060)。PFPI 置位即停止。 | 原就绪状态标记整条条目规则。新绑定须论证拆分，否则包含该入口的请求在 Load 拒绝。 |
| [§3.2 · 4](../../../examples/NAS/schema/nas_rules.proto#L2577-L2589) | 三个直接 QoS Rules 引用点在有界过滤器内先判类型再读值。明确排除的扩展返回 `Unsupported`。保留备用码规定的拒绝或恢复。 | 第四条路径位于 PFPI 之后，先命中的终止生效。直接过滤器的 `20 01 01` 走类型化全匹配。未来未知类型后跟 `01` 不能据此从 `01` 重新解析。 |
| [§3.3 · 2](../../../examples/NAS/schema/nas_rules.proto#L8563-L8575) | Registration Accept 进入有效 GAD 条目后获取[类型字节](../../../examples/NAS/schema/nas_5gmm_ies.proto#L8713-L8735)。即使类型为 `00`，也在排除的形状主体前停止。 | [17 字节确认](../../../examples/NAS/schema/nas_5gmm.proto#L2927-L2940)须证明确认绑定。共享类型或长度本身不能激活更新数据。源更新后以 `53` 和 `5F` 复测 18 和 90 字节主体。 |

**SU-01。** 请求完整类型化 C9 及无关的受支持入口。缺失 PFPI 覆盖使整个请求失败。在新源中显式移除 C9 后，其余检查通过即可准入另一入口。选择器放在缺失列表之后，即使范围受限也拒绝。逐项变异检查 [LD-U](../../design/schema/compilation-design.zh-CN.md#ld-u)。

### 7.2 C9 片段判据

假定外层消息合法、预算充分，取上行首次处理项。十六进制从 IEI 开始，起点为位 0。终点不含该位。终止位置指判定字节起始位，不表示已提交游标。见[图](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1111)和[表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1112)。假设已具备 §7.1 的受限前缀合同。

| ID | 输入 | 外层接收处置前的局部观察 |
|---|---|---|
| SU-02 | IE 缺失 | 不读标志，不命中排除项。 |
| SU-03 | `73 00 05 00 02 02 01 01` | 一个 QFI 1，终点 64。 |
| SU-04 | `73 00 06 00 02 01 20 01 01` | 位 40 返回 `Unsupported`。不进入过滤器。 |
| SU-05 | `73 00 08 00 02 03 01 01 20 01 01` | 两标志置位。计数前停止于位 40。 |
| SU-06 | `73 00 0B 00 02 02 01 01 00 04 01 20 01 01` | 索引 1 在位 80 终止。索引 0 也须丢弃。 |
| SU-07 | `73 00 05 00 02 02 02 01` | 要求两个 QFI，只容一个。首个越界位 64。沿用已有边界及接收规则。 |
| SU-08 | `73 00 06 00 02 01 20 01` | 输入在位 64 结束，未达到外框声明终点。截断先于标志。 |
| SU-09 | `73 00 0A 00 02 02 01 01 00 04 02 01 02` | 两条，QFI 分别为 1 和 2，终点 104。 |

**SU-10。** 独立绑定 Encode。SU-03 计量总长 8 字节。请求 SU-04 的一致过滤器分支时在主体计量前失败。标志与分支冲突报值错误。另立不含 Encode 的范围，验证 Decode 成功未授予 Encode 入口。

**SU-11。** 固定有效长度，改变 [EPS 容器](../../../examples/NAS/schema/nas_5gmm.proto#L1123-L1136)内容。根据 [§7.5.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) 保留两组字节，不做内部诊断。破坏外层长度须诊断外框。其他委托失败不能选取此策略。

**SU-12。** 保留[最小长度冲突](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2951-L2963)。[表 8.3.7.1.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=849) 总长从 6 字节开始。[§9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) 从 8 开始。仅就下限检查，将值长 3 和 4 标为争议。源对照保留 v8 下限 3。不得由此推断条目合法或静默加严。

### 7.3 静态证据及限制

对标志字节 f 和候选计数 n 分别遍历 0..255，将位提取与低两位四种情况 `[3, stop, 4+n, stop]` 比较。65,536 组中有 32,768 组终止。每个继续组合取可用大小 `w−1, w, w+1`，对比逐项消费及计算宽度 w。98,304 次局部容纳性比较均一致。SU-03–09 片段算术与表一致。计数缺失时 n 仅为占位。高位备用位、计数合法性、QFI 值及完整消息均在本次投影之外。见[证明方案](../../verification/formal/formal-verification.zh-CN.md#support-proof)。
