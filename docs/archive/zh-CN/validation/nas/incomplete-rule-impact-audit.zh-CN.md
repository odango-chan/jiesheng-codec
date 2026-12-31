# NAS INCOMPLETE 规则影响范围审计——Registry v8

**结论：** 已完成固定版本中三条 `INCOMPLETE` 规则的影响路径映射。默认不将任何一条规则扩大为整条消息失败。只有实际遇到受影响的嵌套线缆路径时，才执行 fail-closed。

[生成版的修订与受限终止点](#a4-restricted)另见 §7。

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
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | 前向兼容缺口，不是已知 0xC9 协议要求 | 当组件类型未知时的 `QosRule.packet_filters.packet_filters[].components[]`；也可能出现在上面的 Non-3GPP Delay Budget 路径 | 已知组件类型仍有类型化定义。未知类型无法从类型表推导 Value 宽度。只有外层 PacketFilter 内容边界明确时，才能将剩余内容作为 Opaque Tail 保留；否则停止解析并 fail-closed。 |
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

**处理结论：** 当 PFPI 分支选择 Packet Filter 时，按照当前 Registry 规则 fail-closed。不能将整个 `PduSessionModificationRequest` 标记为 unsupported。不能猜测该列表一直延伸到外层 IE 末尾。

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

**处理结论：** 已知组件类型不受影响。未知组件类型仍不支持，除非 Runtime 接受并实现有界 Opaque Tail 保留合同。不能把它扩大成所有 QoS Rules 或所有 PacketFilter List 都失败。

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

因此，正确的覆盖口径应是 **消息 + 字段路径 + 选择条件**，而不是整条消息的二元 supported/unsupported 标签。

## 5. 原始 Registry 的剩余决策

1. **Delay Budget：** 除非规范来源给出确定的 Per-entry Boundary，否则 PFPI 分支继续 fail-closed。调用方 Context 无法修复缺失的线上边界。
2. **Unknown Packet Filter Component：** 决定通用 Value Model 是否支持有界 Opaque Tail 保留，并在该位置停止组件解析。该合同被接受并测试之前，未知类型继续 unsupported。
3. **SOR Shape Description：** 适用来源已按 TS 24.501 第 2.2 节解析为 TS 23.032 V19.0.0。将上表作为静态类型化长度推导加入权威 Registry，并测试全部定义的 Type Code 和 Polygon 点数。不能要求调用方提供 Shape Width。
4. 完成上述决策后，再将剩余 ELEMENT_LAYOUT、DELEGATED_STRUCTURE、LENGTH_DERIVATION、COUNT 和 PLACEMENT 规则映射到通用合同。现有全局设计门禁未解除前，不启动生产 Rust 实现。

## 6. 证据边界

本报告将 Registry 规则引用映射到具体 Descriptor 消息/字段路径，并记录准确的条件范围。它没有重新推导每一条规范条款，TS 23.032 的版本按 §3.3 确定，也不声称 Runtime 已支持任何这些路径。固定来源 Registry 中的三条规则仍保持 `INCOMPLETE`。

<a id="a4-restricted"></a>
## 7. #39 · 修订版 NAS Profile 的局部结论

§1–6 保留原始 v8 状态。生成版沿用 #28 和 M–U1 的分支裁决，只补[绑定](../../../../../experiments/poc/nas-rc1/profile_delta.py)和[切点检查](../../../../../experiments/poc/phase3/a4_delta.py)。[结构路径](../../../../engineering/profiles/nas/schema-paths-v8.csv)中的六个入口与委托配对并不等于六处实际失败。按触发顺序区分如下。

| 入口 | 选择条件与最早证据 | 生成版处置 |
|---|---|---|
| [RegistrationComplete](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.8.1) | 确认值 17 字节。更新至少需要首字节、16 字节 MAC 和两字节计数，共 19 字节。 | 该结构配对无法选中更新，不预检 GAD 载荷。 |
| [RegistrationAccept](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.1) | [SOR](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) 本地化 SNPN 与 GIN 列表都可引用同一 Info 类型。在已选中的位置辅助分支按 GADI 判定是否读取描述数。 | 仅定界从 INCOMPLETE 改为 DELEGATED。类型原码和内容分别保留，坐标等内容仍委托。 |
| 建立接受、修改请求、修改命令中的 [QoS Rules](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | 组件类型八位组。25 个已定义码逐一对应声明，231 个保留码无独立值宽度。 | 未知分支保持 INCOMPLETE。取得类型后、读取或测量未知值前以 Unsupported 停止。不按可选语法错误恢复，不保留整段余量。 |
| 修改请求的 [Non-3GPP Delay Budget](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) | 先检查 QFI 列表，再判断 PFPI。 | 选择 PFPI 时因布局缺少终点更早停止。此处不会触发未知组件。禁止复用 QoS Rule 的计数。 |

**SOR。** 复用 §3.3 的表。每个入口按规则 ID、版本、类型行、宽度和点数域关联现有 BOUNDARY。缺表、错 ID、宽度变化、重复行、缺来源和点数下界变化均拒绝。256 个首字节中，173 个可定界，83 个没有适用宽度。这个划分只用于测量，不授权发送非零备用位。对可定界项检查精确长度、短父区、发送少一字节和多一字节。计数 2、首项 53、次项 10（十六进制）时，标志和计数各一字节，后接 19 与 8 字节，游标停在 29。次项截断或保留码不发布首项。未选中时不读计数。

**过滤器。** 按表检查 256 个码与发送分支，显式 unknown 不得冒充已知码。类型缺失先报短输入，预扣失败保留预算错误。内容切片 FE 01 在 FE 后停止，不尝试将 01 解释为下一组件。延迟项 00 01 03 缺 QFI 数，先报截断。00 01 03 01 01 在偏移 5 停止。这里只检查局部顺序和选择，不证明完整消息、外部值域或实际执行预算等价。未引入 Opaque Tail 合同。

<a id="restricted-preservation"></a>

### 7.1 受限准入和执行前缀

[独立检查](../../../../../experiments/poc/phase3/a4_scope.py)在降级前列明使用位置、操作、规则、选择依据和相邻步骤。每个方向有五条结构关联，按先后顺序归为四个切点。修改请求同时需要两类限制。未选择过滤器的延迟项没有该子路径。选择过滤器时先在布局处终止。未知组件在这条路径上没有第二次终止。

- **准入。** 仅就这两条规则，Full 拒绝建立接受、修改命令和修改请求。Restricted 要求四个位置分别声明 Decode 和 Encode 的切点。仅有 INCOMPLETE 标签不能通过。八个绑定分别测试缺失、过晚、错误选择、过早、悬空和错位，48 个反例均拒绝。此检查没有批准其他入口的完整准入。
- **保持。** 将独立预期事件与描述符绑定的读取或测量投影比较。在每个事件前注入一次拒付，含终止本身。118 次观察逐一比对首错、位置、事件、局部游标、已付次数及暂存撤回。另改写未读后缀，保留结果。已知组件和 PFPI 未置位只证明能继续。解码缺计数或 QFI 先报短输入。编码按列表派生计数。256 项先报超宽，第二项缺值先报缺成员。空列表计数为零，不读元素。局部游标不是父区提交位置。
- **边界。** 这里只用单位事件计费。仍需在真实 IR 和 ProfilePlan 上核对可达路径、峰值、累计资源、首错及无部分发布。
