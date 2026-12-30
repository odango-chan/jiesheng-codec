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

<a id="nas-registry-audit"></a>

### 2.1 Registry v8 · 复用边界 · 提案

[#28 联合审计与逐条证据](https://github.com/odango-chan/jiesheng-codec/pull/28)识别出 82 条值关系及另外 28 条字段顺序候选。它们进入评审队列。固定快照仍以原 833 条定义及既有就绪标记为准。

| NAS 见证 | 可复用部分 | Profile 义务 |
| --- | --- | --- |
| [Registration Request T3512](../../../examples/NAS/schema/nas_rules.proto#L19716-L19757) | 三个可选成员上的必要条件 | 前提都满足时也允许定时器缺失。保留 IE 识别规则。 |
| [Mobile Identity](../../../examples/NAS/schema/nas_rules.proto#L3350-L3451) | 码值与成员的值关系 | 保留 §7.3 的 3/5 区分及共享八位组归属。 |
| [QoS 包过滤器](../../../examples/NAS/schema/nas_rules.proto#L1600-L1643) | 操作与可选分支 | 未选列表也可能合法。按 §8 解析计数、尾部和操作合法性。 |
| [N3QAI](../../../examples/NAS/schema/nas_5gsm_ies.proto#L6699-L6707) | 15 个具名目标上的约束 | 成员 #18 仍需显式未知处理。缺少谓词不能授权跳过。 |

258 条流程谓词留在结构执行之外。区分 114 条委托项和 3 条不完整项。投影本身不得扩大本 Profile 的支持域。

<a id="nas-layout-count"></a>
### 2.2 R2 与 R6 · NAS 迁移见证 · 提案

[#28 联合审计](https://github.com/odango-chan/jiesheng-codec/pull/28)在 205 条布局中找到 69 条本层候选，在 28 条计数中找到 19 条默认等式。适用的 LC-P1–P5 义务完成前保留 v8 权威来源。

| 见证 | 可重建部分 | 保留或质疑的部分 |
| --- | --- | --- |
| [端口范围](../../../examples/NAS/schema/nas_rules.proto#L933-L956) | 两个连续的 16 位字段。 | 物理位序及上下限的独立合法性。 |
| [NR CGI](../../../examples/NAS/schema/nas_rules.proto#L10913-L11008) | 16 位计数，1..300 项，每项 64 位。 | 独立精确区域要求 16 + 64n 位。另查备用位与数字取值。 |
| [URSP](../../../examples/NAS/schema/nas_rules.proto#L2137-L2156) | 单一计数绑定单一列表。 | 保留下界 1。接收零值的说明须在迁移前形成方向性处置。 |
| [N3QAI](../../../examples/NAS/schema/nas_rules.proto#L11819-L11858) | 两个有序列表。 | 每个计数标量分别绑定自己的列表。参数计数字段缺显式位宽。不得由 0..255 推断 8 位。 |
| [QoS Rule](../../../examples/NAS/schema/nas_rules.proto#L1917-L1958) | 操作选择过滤器、标识符或无列表。 | 存在后缀时须区分列表终点和外层规则终点。 |

[Non-3GPP Delay Budget](../../../examples/NAS/schema/nas_rules.proto#L817-L876) 的本层 QFI 计数成立仍无法界定可选包过滤器包装。保留其支持域排除。

<a id="nas-child-scope"></a>
### 2.3 17 条布局的子调用 · 提案

采用 [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) 的字段裁决。INLINE 返回实际游标。REGION 要求精确边界。GROUP 保留单一外部块。BLOCK 保持形状路径未支持。下表按父项内的调用顺序排列，各调用可能具有互斥守卫。

| 父布局 | 位置、子类型与首要裁决 |
| --- | --- |
| [RtpMultiplexedMediaIdentificationInformationEntry](../../../examples/NAS/schema/nas_rules.proto#L957-L1027) | CS-01 MidIdentificationTag · REGION |
| [NonConsecutiveTacList](../../../examples/NAS/schema/nas_rules.proto#L3637-L3655) | CS-02 PlmnIdentity · GROUP |
| [ConsecutiveTacList](../../../examples/NAS/schema/nas_rules.proto#L3656-L3668) | CS-03 PlmnIdentity · GROUP<br>CS-04 TrackingAreaCode · INLINE |
| [LadnInformationEntry](../../../examples/NAS/schema/nas_rules.proto#L4188-L4224) | CS-05 FiveGsTrackingAreaIdentityList · REGION |
| [PagingRestriction](../../../examples/NAS/schema/nas_rules.proto#L4661-L4689) | CS-06 PagingRestrictionPduSessionMasks · REGION |
| [OperatorDefinedAccessCategoryDefinition](../../../examples/NAS/schema/nas_rules.proto#L5080-L5137) | CS-07 OperatorDefinedStandardizedAccessCategoryOctet · INLINE |
| [PayloadContainer](../../../examples/NAS/schema/nas_rules.proto#L5969-L6012) | CS-08 PayloadContainerEventNotification · INLINE<br>CS-09 PayloadContainerMultiplePayloads · INLINE |
| [SorUpdateData](../../../examples/NAS/schema/nas_rules.proto#L7046-L7099) | CS-10 SorPlmnAccessTechnologyList · REGION<br>CS-11 SorAdditionalParameters · INLINE |
| [SorAdditionalParameters](../../../examples/NAS/schema/nas_rules.proto#L7320-L7383) | CS-12 SorCmci · REGION<br>CS-13 SorSnpnSi · REGION<br>CS-14 SorSnpnSiLs · REGION |
| [SorSnpnSi](../../../examples/NAS/schema/nas_rules.proto#L7666-L7715) | CS-15 SorSnpnList · REGION<br>CS-16 SorGinList · REGION |
| [SorSnpnSiLs](../../../examples/NAS/schema/nas_rules.proto#L7910-L7959) | CS-17 SorSnpnInfoList · REGION<br>CS-18 SorGinInfoList · REGION |
| [SorSnpnInfo](../../../examples/NAS/schema/nas_rules.proto#L8108-L8178) | CS-19 SorTimeValidityInformation · INLINE<br>CS-20 SorLocationAssistanceInformation · INLINE<br>CS-21 SorLocationValidityInformation · INLINE |
| [SorLocationAssistanceInformation](../../../examples/NAS/schema/nas_rules.proto#L8354-L8412) | CS-22 SorGeographicalAreaDescriptions · BLOCK<br>CS-23 SorTaiOfPlmnList · INLINE<br>CS-24 SorTaiOfSnpnList · INLINE |
| [SorLocationValidityInformation](../../../examples/NAS/schema/nas_rules.proto#L8770-L8798) | CS-25 SorTacList · INLINE |
| [NsagTaiList](../../../examples/NAS/schema/nas_rules.proto#L9746-L9772) | CS-26 FiveGsTrackingAreaIdentityList · REGION |
| [SnpnIdentity](../../../examples/NAS/schema/nas_rules.proto#L10045-L10068) | CS-27 PlmnIdentity · GROUP |
| [PartialNssaiTrackingAreaIdentityList](../../../examples/NAS/schema/nas_rules.proto#L11297-L11322) | CS-28 FiveGsTrackingAreaIdentityList · REGION |

**Registration Accept。** TAI 列表须区分线上计数码、逻辑身份数和编码 TAC 数。两个身份的非连续主体占 9 个八位组，连续主体占 6 个，均不含部分列表头。共享 PLMN 只消费一次 3 个八位组。LADN 中进入值部分前须在 DNN 之后核对定位的 TAI 长度。为下一条目保留终点。

**SOR。** 在更新分支中，附加参数跟随 PLMN 列表或单独出现均要求列表类型为 1。当前字段谓词下 AP 为 1 且类型为 0 会与安全包余量冲突。修正前阻断自动组合。不得将冲突转换为隐式忽略规则。保留[条件前缀](../../../examples/NAS/schema/nas_rules.proto#L7254-L7294)。两种本地化列表均可到达 CS-22。独立处理 [Registration Complete 的 17 八位组位置](../../../examples/NAS/schema/nas_5gmm.proto#L2927-L2940)，核对确认分支选择依据。

**Registration Request 与传输消息。** 选中的 Paging Restriction 掩码需要两个位图八位组及至多 30 个备用八位组，均限于当前 IE。[Payload Container](../../../examples/NAS/schema/nas_rules.proto#L5969-L6012) 使用当前出现位置的兄弟类型。类型 10 选择事件列表，15 选择多载荷列表。保留每个条目的边界、可选 IE 委托及剩余内容委托。两个列表均不得消费下一个外层 IE。

**5GSM 包过滤器。** CS-01 的 MID 标志同时控制前缀与内容。存在的空标签带零前缀。缺失标签没有前缀。SDES 与 RTCP 字段留在子区域之外。

<a id="nas-extent"></a>
### 2.4 按载体绑定长度、计数与后续动作 · 提案

[PR #28 联合审计](https://github.com/odango-chan/jiesheng-codec/pull/28)识别了 53 个 CONTAINER_END 位置。以下 CE 编号用于交叉评审。各行为候选解释。不得据此改写 v8 来源或扩大支持域。

**Registration Accept · 部分列表。** UE 接收时令 `c` 为五位码，`k=min(c+1,16)`。普通发送要求 1..16 并使用 `c=k-1`。载体聚合约束另查。以下长度含部分列表头，单位为八位组。

| 类型 | 逻辑数量 | 物理项 | 长度与后续动作 |
| --- | --- | --- | --- |
| 00 | `k` | 一个 PLMN 后接 `k` 个 TAC | `4+3k`。CE-06/22 在最后一个 TAC 后停止。 |
| 01 | `k` | 一个 PLMN 与首个 TAC | 7。独立于单个 TAC 保留 `k`。 |
| 10 | `k` | `k` 个完整 TAI | `1+6k`。CE-07/23 在下一部分列表头之前停止。 |
| 11 | 不推导计数 | 普通 TAI 保留。Service Area 含三个八位组的 PLMN 主体。 | Service Area 长度为 4。忽略计数。单独保留 allowed-type 策略。 |

**相邻部分列表。** 普通类型 00 的码为 1，随后类型 01 的码为 2。[TAI 列表](../../../examples/NAS/schema/nas_rules.proto#L3556-L3716)值共 17 个八位组。第一段在 10 结束，第二段在 17 结束。逻辑总数为 5。按最外层终点读取 TAC 会吞掉下一头部。[Service Area](../../../examples/NAS/schema/nas_rules.proto#L5654-L5960) 复用普通宽度，单独保留类型和聚合规则。

**UE 聚合。** 按 [§9.11.3.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=917) 和 [§9.11.3.49](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=969) 逐 IE 累计。保留前 16 个 TAI，忽略超出部分直至已检查的 IE 终点。已保留 15 个时，长度为 3 的连续段再贡献一个逻辑 TAI。仍须读取其唯一物理 TAC。检查连续展开无回绕。Service Area 各部分的有效 allowed type 须一致。类型 11 发送 allowed type 0，收到 1 解释为 0。忽略计数语义。允许忽略 PLMN 内容，保留其跨度。不得把通配范围展开为数值计数。

**Extended CAG · CE-32/33。** 令 `E` 表示两八位组前缀后的条目内容长度。固定 PLMN 和标志共 4 个八位组。令 `A` 表示普通 CAG-ID 字节数，须为 4 的倍数。`B` 表示附加条目字节数，包含各条目自己的前缀。对照[源步骤](../../../examples/NAS/schema/nas_rules.proto#L9088-L9166)和[存在规则](../../../examples/NAS/schema/nas_rules.proto#L9181-L9344)。

| LCI | CAILI | 精确关系 | 裁决 |
| --- | --- | --- | --- |
| 0 | 0 | `E=4+A` | 无内部前缀。CE-32 可为空。 |
| 0 | 1 | — | 违反标志依赖。须明确接收处置。 |
| 1 | 0 | `E=4+2+A` | 读取普通列表长度。要求 `A≥4`。 |
| 1 | 1 | `E=4+2+A+2+B` | 要求 `A≥4` 及 `B≥7`。CE-32 在第二个前缀前停止。 |

**接收边界。** 上述等式表示 v8 精确布局候选，含存在前缀时 `A` 的源定义下界。[§9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1021) 还分别要求忽略条目末尾及附加子项末尾的多余部分。已知部分完整后，仅跳至对应已验证终点。例如 LCI=1、CAILI=0、A=4、E=11 时有一个多余八位组。普通列表无前缀时须先证明最后一个完整 ID 的位置，才能判断尾部多余。备用有效性指示位置位时，忽略整个已限定的附加子项。已知部分截断不得按多余内容处理。

**其他载体。** [Extended rejected NSSAI](../../../examples/NAS/schema/nas_rules.proto#L4835-L5055) 的 CE-18 在受支持的列表类型下将四位码映射至 1..8。可选退避定时器位于计数条目之前。每项主体从共用原因八位组之后测量。长度为 5 时源规则只选中位置 1 和 5。排除该未修正绑定。见[布局裁决](#ce18)。[CE-03/52](../../../examples/NAS/schema/nas_rules.proto#L1917-L1958) 按选定计数结束 QoS 过滤器列表。父项拥有后缀。时延预算的不完整排除域保持不变。

[§9.11.3.75](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1009) 限制每个 IE 最多发送 8 个拒绝项。UE 跨部分列表保留前 8 个，忽略超出部分直至 IE 终点。类型 001 要求成员原因为 3。原因 2 排除映射字段。图 9.11.3.75.4 将 mapped SST 放在偏移 5。长度为 5 时要求在偏移 2–4 显式提供 SD。针对 mapped SST **和** mapped SD 同时存在的无 SD 特殊规定，单独不足以支持此处自动补值。

<a id="ce18"></a>
#### 2.4.1 CE-18 · 扩展拒绝 S-NSSAI 布局裁决 · 提案

按 §9.11.3.75 图 .4 及表 .1 注 1–7，L 不含长度与原因共用的八位组 x。各行以 x+1 的 SST 开始。依次在 L 属于 {4,5,8} 时包含 SD（3 个八位组），属于 {5,8} 时包含 mapped SST（1），属于 {8} 时包含 mapped SD（3）。仅 {1,4,5,8} 选择已知行。使用前检查原因及列表类型限制。原因 2 所含字段采用 HPLMN 身份。

Encode 从完整字段组合推导 L。无有效服务侧 SD 且需要两个映射字段时，在 L=8 的 SD 槽编码规定的无 SD 值。L=5 不自动补该值。缺少显式 SD 时拒绝该发送形态。Decode 要求 L 个八位组完整，保留收到的 SD 码供独立值检查。结构示例 `50 01 11 22 33 02 | 10 03` 中，第二个头从 x+6 开始。保留 v8 原始证据，迁移前要求经评审的替代关系或显式排除。普通 Rejected NSSAI 不变。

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

<a id="nas-entry-rows"></a>

#### 3.3.1 以同一关系模型分阶段选择 · RV-06/07 · 提案

X.681/X.682 子集和证明方案见[联合评审 #28](https://github.com/odango-chan/jiesheng-codec/pull/28)。固定源的 58 个消息声明包括 37 个普通 5GMM 消息、20 个普通 5GSM 消息和一个安全保护外壳。普通行从消息选项推导。版本化规则注册表提供被引用的谓词，无需复制入口清单。

**先解析头部。** 以下十六进制八位组仅为前缀。7E 时检查第二个八位组低半字节。零允许按第三个八位组进行普通 5GMM 分派。1–4 选择[安全保护外壳](../../../examples/NAS/schema/nas_5gmm.proto#L7277-L7309)。保留有界不透明载荷。禁止按其第三个八位组分派。5–15 不回退到普通消息。2E 时保留会话与事务字段，从第四个八位组取得消息类型。前缀过短表示输入不完整。

| 前缀 | C4 选择的入口 | 后续绑定 |
| --- | --- | --- |
| `7E 00 56` | [Authentication Request](../../../examples/NAS/schema/nas_5gmm.proto#L31-L46) | DL，仍须检查必需消息体 |
| `7E 00 58` | [Authentication Reject](../../../examples/NAS/schema/nas_5gmm.proto#L637-L652) | DL，使用本消息的可选尾部 |
| `7E 00 41` | [Registration Request](../../../examples/NAS/schema/nas_5gmm.proto#L743-L756) | UL，[字段 #7](../../../examples/NAS/schema/nas_5gmm.proto#L858-L867) 绑定 LV-E 身份区域 |
| `2E 01 01 C9` | [PDU Session Modification Request](../../../examples/NAS/schema/nas_5gsm.proto#L41-L50) | UL，ePCO #13 |
| `2E 01 01 C2` | [PDU Session Establishment Accept](../../../examples/NAS/schema/nas_5gsm.proto#L915-L924) | DL，ePCO #19 |

这里的方向由具有唯一方向的入口确定，不能反过来作为找到该入口的前提。FiveGmmStatus 和 FiveGsmStatus 均允许双向。方向不确定时不能据此准入方向敏感子项。须绑定独立已知事实或证明两种解释相同。不新增公开方向参数。

## 4. IE 识别与使用位置分类

NAS 的 M/C/O 是协议使用位置分类，不是 Protobuf 基数、对象 Presence、布尔谓词或独立的线缆封装指令。

| 关注点 | NAS Profile 职责 | 通用权威 |
|---|---|---|
| M / C / O 分类 | 保留分类、源版本、条款、消息方向和字段出现位置 | Source 合同摄取 |
| 线缆识别 | 明确 V/TV/LV/TLV 等格式、固定位置、IEI 或 Selector | 编码规则与语义合同 |
| 对象存在性 | 保留合同要求的缺失与默认值区别。明确可向 Encode 提交哪些字段。 | 类型体系和 [§8.6](#nas-values) |
| 必带关系 | 分别保留 mandatory、conditional、prohibited 或 equivalence 依据 | Condition / Presence 语义合同 |
| 过程适用性 | 保留过程谓词、作用域和规则身份 | Profile 元数据；SEMANTIC_ONLY 不由基础线缆 Codec 执行 |

不得从 Protobuf `required` 推出 M，从 `optional` 推出 O，也不能从条件引用推出 C。条件成立时必须携带字段，不代表条件不成立时一定禁止携带。未知事实不能当作假。

### 4.1 Wire Condition 与 Semantic-only 适用性

只有当条件输入来自当前消息/值，或来自明确规定的安全预读，并且具有明确线缆用途时，规则才可以控制线缆布局。这类规则可以选择分支或确定有界字段是否出现。

SEMANTIC_ONLY 条件应作为类型化协议适用性元数据完整保留，包括表达式、作用域、逻辑关系、字段身份和规则身份。基础 Codec 不执行这些条件，不读取外部过程状态、不移动 Cursor，也不选择线缆分支。审计识别出 258 条此类规则；这是职责边界，不是要求调用方补充 Decode Context 的缺口。

<a id="nas-support"></a>

#### 4.1.1 NAS-R06 · 加载范围与执行范围 · 提案

[影响审计](../../validation/nas/incomplete-rule-impact-audit.zh-CN.md)定位了三条 `INCOMPLETE` 规则。就绪状态描述源的现状。准入还取决于源版本、入口、引用点、UL/DL、Decode/Encode、可达分支及承诺结果。通用提案见 [#28](https://github.com/odango-chan/jiesheng-codec/pull/28) 的 RV-07 / LD-U。

| 声明的源范围 | 整个请求的 Load 结果 | 执行 |
|---|---|---|
| 默认 `Full`，包含尚未支持的必需分支 | `UnsupportedRequiredConstruct`。即使只有一个可选字段有缺口，也不发布计划。 | 无调用入口，即使消息省略该字段。 |
| 独立版本的 `Restricted`，判定前缀受支持，其余依赖完备 | 全部检查通过后同时发布声明的计划和排除清单。 | 常规分支保持原结果。命中排除项时返回带路径与规则的 `Unsupported`，无部分结果。 |
| 任何保留判定需要缺失布局或未知线缆事实 | 拒绝整个请求。另一个更小的版本可以移除无法分离的根或操作并重新 Load。 | 省略的入口没有可执行主体。不得自动降级。 |

**C9 受限分支提案。** 假设其他义务均满足。对上行 `PduSessionModificationRequest` 字段 19 验证 [TLV-E 外框](../../../examples/NAS/schema/nas_5gsm.proto#L367-L381)。在每个选中条目的标志字节处判定。适用性条件仅作语义元数据，不能提供缺失边界。

| 该引用点的输入 | 该处结果 |
|---|---|
| IE `0x73` 缺失 | 不访问条目。继续处理消息。 |
| PFPI=0 | QFIPI=1 时含计数和 n 个 QFI 共消费 `4+n` 字节。否则前缀占 3 字节。逐项验证并精确耗尽 IE。 |
| PFPI=1 | 在标志处终止，即使 QFIPI=1 或看似末项。QFI 计数和外层长度均无法界定过滤器列表。整次调用回退。 |

[表 8.3.7.1.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=849) 给出总长 6–n 字节。[§9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) 给出下限 8 字节。保留 [v8 冲突](../../../examples/NAS/schema/nas_5gsm_ies.proto#L2951-L2971)。仅凭 3 字节前缀无法裁定 IE 合法性。Encode 在所选主体计量前检查存在性与判别值一致性。两项操作的支持范围分别判定。

**其他边界。** QoS Rule 中的过滤器长度界定剩余内容。未建模组件没有已知的独立宽度。保留备用码已有的规定处置。只有合同显式授权才可保留整个残尾。Registration Accept 的 SOR 更新须先评审形状映射才能支持类型化 GAD。进入缺失载荷前停止。Registration Complete 的 17 字节确认不选择这条路径。不得单凭 IEI 分发。

[§7.5.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) 将 Registration Request 中 EPS NAS message container 的诊断限定为存在性和长度。有界原样合同可完整满足该外层义务，不计入内部 EPS 解码覆盖。类型化分支失败不能自动获得这种处置。见[接收语义](#nas-r01)。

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

<a id="nas-vocabulary"></a>

### 6.1 Language 原则在 NAS 中的应用 · 提案

术语和选项版本见 [Language 设计](language-design.zh-CN.md)和[联合评审 #28](https://github.com/odango-chan/jiesheng-codec/pull/28)。下表将这些概念绑定到 NAS，不改变固定 Schema。

| NAS 实例 | 值声明 | 独立的 Profile 义务 |
| --- | --- | --- |
| RAND | `OCTET STRING (SIZE (16))` | 绑定 IEI 和 TV 格式，不能自动生成长度八位组。 |
| KSI | 由 `BOOLEAN` 与 `INTEGER` 构成的 `SEQUENCE` | 保留 1 + 3 位的宽度和相邻半字节归属。按使用位置命名并检查保留值。 |
| 移动标识 | `CHOICE` | 解析低三位，保留共享八位组并执行未知分支策略。 |
| QoS Rules（§8.1） | 原始操作用 `INTEGER (0..7)`，正常操作用 `INTEGER (1..6)` | 0 和 7 走保留值处理。分别绑定 COUNT、选中的列表和尾部。 |
| QoS Flow Descriptions（§8.5） | 列表子类型和投影 `SIZE` | 保留物理实例、方向、重数及独立的 UE 级义务。 |
| PDU Address（§9） | 地址声明为 `OPTIONAL`，按标志要求 `PRESENT` 或 `ABSENT` | 独立检查方向。仅在前缀足以决定结果时调度地址读取。 |
| 带标签的 IE（§4.2） | 按值合同采用可选值或有序集合。 | 先记录每次接收的出现项，再执行重复、忽略与恢复决策。`SET` 无法规定这些动作。 |

## 7. NAS Selector 与 CHOICE 实例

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

<a id="nas-local-rows"></a>

### 7.3 从入口到局部分支 · 提案

**Registration Request。** 沿 §3.3.1 到达身份值。首个值八位组为 F2 时，键 2 选中 `five_g_guti`（#12）。在同一位段核对高五位为 30。在 LV-E 声明终点返回。共享身份类型中，码值 3 和 5 都选中 `imei_or_imeisv`（#13）。仅按成员反推会丢失差异。保留 `type_of_identity`（#1），发送时重新核对分支。码值 0 选中 `no_identity`（#18），不再消费后续身份八位组。具体用法仍须限定允许的码值。见[成员](../../../examples/NAS/schema/nas_5gmm_ies.proto#L1347-L1443)与[分支绑定](../../../examples/NAS/schema/nas_rules.proto#L3351-L3449)。

**两个 ePCO 载体。** 将[上行位置](../../../examples/NAS/schema/nas_5gsm.proto#L259-L275)或[下行位置](../../../examples/NAS/schema/nas_5gsm.proto#L1193-L1209)与 Additional 阶段、当前 ID、[长度规则](../../../examples/NAS/schema/nas_rules.proto#L38-L142)及值成员关联。对 0023，上行选中支持指示和 L8。下行要求规则值和 L16。同一行决定两者。长度规则有效不能弥补成员缺失。按 §7.2，类型化下行支持声明仍受阻。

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

[v8 计数规则](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957)缺少操作 3 和 5 的下限。两个列表包装均以容器终点停止。[尾部绑定](../../../examples/NAS/schema/nas_rules.proto#L1645-L1743)要求所有修改操作都携带 PQ。此使用点应显式绑定项数及行级范围。版本化修订通过评审前保留原行为。仅按表内约束可多容纳八种修改布局。应用[流程限制](#remaining-placement)。无限制迁移仍待复核。见[布局图](../../assets/protocols/nas/qos-rules-layout.zh-CN.svg)和 [#28 中的绑定计划、案例与证明任务](https://github.com/odango-chan/jiesheng-codec/pull/28)。

<a id="qfd-scope"></a>

### 8.5 QoS Flow Descriptions · NAS-R05 · 绑定提案

每条流描述包含一个按项数定界的参数列表。区分三个范围。单条描述负责速率比较。单个 IE 包含当前可见的一组描述。同一 UE 的全部描述可能分布于多条消息和多个会话。公共 Codec 只看到传入的消息。

依据 [TS 24.501 V19.6.2 表 9.11.4.12.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1062)、[参数分帧](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063)、[速率编码](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1065)及[速率与标识规则、注 1–2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)。标识码与示例字节均为十六进制。

#### 8.5.1 确定描述边界

将 IEI 79 及两字节长度绑定到 5GSM 中直接出现的可选 IE。在 IE 内依次读取 QFI（掩码 3F）、操作（E0 右移 5 位），再从第三字节读取 E（40）和参数计数 n（3F）。网络不得发送零 QFI。至少包含一条描述，每条都有完整的三字节头。

| 操作 | E | n | 含义 |
| --- | --- | --- | --- |
| 1 | 1 | 1–63 | 新建 |
| 2 | 0 | 0 | 删除 |
| 3 | 0 | 1–63 | 扩展原参数 |
| 3 | 1 | 1–63 | 替换原参数 |

其他组合不进入普通执行。修改时 E=0 仍带参数。每项由 ID、L8 和恰好 L8 个值字节组成。每次读取都受 IE 终点约束。完成 n 个物理项才能确定下一描述起点。描述没有独立长度。接收时丢弃已完整分帧且不支持的参数一次。它计入 n，不贡献类型化事实。长度损坏后禁止扫描猜测下一 QFI。

#### 8.5.2 单条描述内的 MFBR

在适用的请求中，最大流比特率（MFBR）的参数 04 和 05 分别表示上行和下行。两者均要求 L8=3。读取一个单位字节和两字节无符号数值。解释后的倍率均为正，直接检查数值是否为零。单位 00 发送时不用，接收时按 1 Kbps 解释。缺失项、保证速率（02 或 03）及不支持的参数都不构成零值见证。

在描述退出时，禁止发送上下行速率同时为零的请求。接收时将这对参数判为语法错误。保留两个贡献参数的路径。以使违规成立的第二个数值起点定位诊断。按实际所属节点应用[§4.2](#nas-r01)。对于边界确定的可选 Requested QoS flow descriptions IE，[§7.7.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=778) 要求将整次出现视为缺失。撤销其中所有描述，在已确认的 IE 终点继续。不能通过丢弃单个参数修复双零请求。

在消息使用点绑定请求角色。修改请求提供直接见证。不能从授权 IE 复用同一类型推导出相同请求角色。逐载体核查，包括 §7.2 的 ePCO 嵌套值。局部检查只使用一条物理描述实例，即使另一条 QFI 相同也要隔离。同 ID 重复值需要经评审的投影策略。不得自行取最后值或从会话导入旧参数。

**评审假设。** 本提案将同时请求的限制应用于一条描述中共同提供的两个值。拆到两条描述后仅消除了局部见证。重复 QFI 或部分更新是否还需状态检查是另一项问题。此解释须独立复核。

#### 8.5.3 跨描述的 EPS 承载标识

参数 07 的值为一个字节。高半字节为 EPS 承载标识（EBI），低半字节备用。禁止 UE 在发起的 5GSM 消息中发送此参数。该规则不要求网络发送时必带此项。收到违规参数时，须与明确指定为语法错误的 MFBR 双零情形分开处理。

| 范围 | 证据和裁决 |
| --- | --- |
| 当前 IE | 跨描述统计所含类型化 07 出现次数。不得改数描述、全部参数或去重后的数值。第 16 项形成局部超限见证。禁止发送超限集合。接收发现需单独绑定处置。 |
| UE，注 1 | 同一 UE 全部描述合计上限为 15。局部计数 ≤15 时全局检查仍未决。流程层需要完整适用集合及已有状态。 |

拟议状态检查按流程规则暂存新建、删除、扩展及替换。扩展覆盖已提供的参数并保留其他参数。替换删除未提供的旧参数。在更新后的适用描述集合上重算总数。重放或替换不能自动视为新增。相同输入向互不重叠的已有描述新增一个 EBI，原总数为 14 和 15 时分别得到 15 和 16。仅凭消息的确定性检查无法区分两种情况。此义务保留在公共 Codec 外。精确状态生命周期及重复策略仍待流程评审。

#### 8.5.4 声明式绑定 · NAS-R05 · 提案

| 使用位置 | 值约束 | NAS 绑定 |
| --- | --- | --- |
| 每条适用请求描述的参数 | `RequestParameters ::= Parameters (NoUpZero UNION NoDownZero)` | 整张列表没有幅值为零的 04，或整张列表没有幅值为零的 05。缺失方向不贡献零值。 |
| 一个 IE | `EbiOccurrences ::= SEQUENCE (SIZE (0..15)) OF EbiParameter` | 通过 `CONSTRAINED BY` 绑定本 IE 所有描述中按顺序出现的 07。不同路径上的相同值分别保留。 |

第一行使用 [X.680 §§50–51](https://www.itu.int/rec/T-REC-X.680-202102-I/en)。第二行由 [X.682 §9](https://www.itu.int/rec/T-REC-X.682-202102-I/en) 提供记法，项目定义类型化投影。两行均不改变线上 COUNT，不新增 IE，保留 §§8.5.2–8.5.3 中的方向、接收及 UE 级义务。内部检查由计划推导。消息声明无需写 `CountWhere`。

[源对照、拟议谓词和证明案例见 #28](https://github.com/odango-chan/jiesheng-codec/pull/28)。未改动快照。

<a id="nas-values"></a>

### 8.6 NAS-R07 · 结构值中的派生字段 · 提案

考察 §8.1 的规则片段 `01 00 01 40`。Decode 得到 QRI 为 1、长度为 1、操作为 2、DQR 为假、过滤器计数为 0。没有列表分支，也没有尾部。共消费 4 字节。Encode 只需 QRI、操作、DQR 及列表和尾部缺失的信息即可重建片段。[长度规则](../../../examples/NAS/schema/nas_rules.proto#L2158-L2179)计入控制字节。[计数规则](../../../examples/NAS/schema/nas_rules.proto#L1918-L1957)选择常量零。

**绑定决策。** 共享 [v8 对象](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1029-L1093)的字段 2 和 5 都是隐式存在的 `uint32`。二者绑定为 `OutputOnly`。Decode 发布实际观察值。Encode 不读取这两个槽，包括残留的非零值。适配器清单须公开这一点。封闭的可写记录省略这两个键，提交时拒绝。另行绑定的 `Checked` 投影若全程保留显式存在性，可接受断言。

| 每次仅改变一个槽的输入历史 | 省略 | 显式 0 | 显式 1 | 显式 2 |
|---|---|---|---|---|
| 共享 v8 对象，任一槽 | 派生 | 派生 | 派生 | 派生 |
| 封闭记录，任一只读键 | 派生 | 拒绝键 | 拒绝键 | 拒绝键 |
| `Checked` 长度 | 派生 | `InvalidLength` | 相符 | `InvalidLength` |
| `Checked` 计数 | 派生 | 相符 | `InvalidCount` | `InvalidCount` |

成功时均写出相同的四字节。拒绝时不提交字节。共享对象将前两种历史折叠为同一标量。若要求通过该对象校验断言，Load 须拒绝。不得把 0 当作省略标记。Decode 遇到真实线缆长度 0 仍判无效。

**普通输入。** 该投影将 DQR 作为全定义布尔量。假是一个值。省略操作得到隐式枚举默认值 0，属于保留码。[列表和尾部](../../../examples/NAS/schema/nas_5gsm_ies.proto#L1100-L1171)保留分支及存在性。删除操作禁止选中空列表、显式优先级 0 或显式隔离位假。即使派生计数相符也要检查。

**条件长度。** 在已选中的 [SOR PLMN 列表](../../../examples/NAS/schema/nas_5gmm_ies.proto#L7805-L7828)中，提议将可选长度绑定为 `Checked`。[AP](../../../examples/NAS/schema/nas_rules.proto#L7254-L7294) 决定前缀是否出现。AP=1 且零条目时，无论省略断言还是显式提交零，均发出 `00`。AP=0 时省略前缀并禁止断言，包括零。这是局部布局见证。适配器合同、清单与证据边界见 [#28](https://github.com/odango-chan/jiesheng-codec/pull/28)。

## 9. PDU Address、SI6LLA 与方向约束

PDU Address 实例将标志控制的线缆范围与方向相关协议适用性分开。SI6LLA 指示是否存在 16-octet IPv6 link-local address；Profile 还必须独立检查方向限制和尾部边界。一个字段上的 Presence 等价关系不能推广成所有 NAS 条件 IE 的通用规则。

v8 源绑定存在一个已记录反例：上行请求中置位 S 却不带尾部时，朴素的双向条件检查可能漏过。因此，方向合法性和地址存在性必须分别约束。候选表达、2,048 组独立表达式枚举，以及位宽/边界待决项见 [NAS 映射台账 §4.1.5](../../validation/nas/nas-schema-mapping.zh-CN.md)。该检查验证的是表达式，不是生产解码器。

**局部检查。** 标志已知时，仅假且地址缺失、真且地址存在并长 16 个八位组这两种情况满足简化关系。存在但为空的地址不通过。缺失标志不能作为假的证据。局部检查通过不能覆盖方向限制，也不能使截断尾部自动成为可恢复错误。

## 10. 旧 Placement 清单与替代边界

新 NAS Profile 直接声明有序字段。旧 Placement 的十条规则、24 段和 27 个字段仅为离线证据。编译器不读取或转换旧 Schema。

十个案例仍由 [placement-vectors.json](../../validation/nas/placement-vectors.json) 跟踪，源解释见 [NAS 映射台账](../../validation/nas/nas-schema-mapping.zh-CN.md)。现有示意图为 [placement-replacement.zh-CN.svg](../../assets/protocols/nas/placement-replacement.zh-CN.svg)。

用 C1–C4、C6 表达布局，公共执行规则负责诊断、计费和回滚。见[联合设计](https://github.com/odango-chan/jiesheng-codec/pull/28)。不设 C7 节点或隐藏偏移表。双向对照版本条款，保留显式排除域和独立子项合同。

[准入裁决](#placement-scope)区分已确定的坐标和剩余源定义及接收限制。QoS 修改流程、其他宽度及嵌套委托仍待复核。任何源规则均未因本篇文档而删除或标记为替代完成。

<a id="nas-placement"></a>
### 10.1 条件尾部与接收作用域 · 提案

沿用上文 P01–P10。按 TS 24.501 V19.6.2 §9.11.4.13，P01 在计数过滤器结束后计算余量。创建要求两个八位组，删除要求零。修改操作的结构候选为空、仅优先级、优先级后接 QFI 八位组。注 1 排除单独 QFI。另查流程及方向。P09（§9.11.4.10）上行独立要求 SI6LLA 清零，不依赖地址是否出现。所选地址占 4、8 或 12 个八位组，之后才可能接 16 个八位组的尾段。P07 按 §10.2 采用图示坐标。

| 接收区域 | 跳过多余字节前如何确定已知部分终点 |
|---|---|
| §9.11.3.51 图 .8、.9、.9A | CMCI 取所选条件值宽度，包括零或完整 DNN LV。SNPN-SI 和 SI-LS 按序读完指示存在的两个子列表。各自长度仅管本层余量。.9A 条文末尾简写为 SI，长度字段与图号指向 SI-LS。保留该措辞差异供复核。 |
| §9.11.3.86 条目和附加子项 | 分别应用[两级边界](#nas-extent)。有前缀的列表仍须精确匹配。无 LCI 时，完整四字节组可能是另一个 ID。丢弃任何字节前须证明分界。 |

CMCI 条件类型取备用值或 SVII=1 时，分别丢弃整个有界规则或子项。执行前检查边界与选择器，不保留已知前缀。另按 §9.11.3.82 注 3 在块内对每个 S-NSSAI 保留前 16 个 NSSRG 值，按 §§9.11.3.30、9.11.3.96 在每个 IE 内保留前 8 个 LADN。不得仅按类型把 IE 上限传给内嵌字段。见[联合审计](https://github.com/odango-chan/jiesheng-codec/pull/28)。

<a id="placement-scope"></a>
### 10.2 哪些位置可以自动生成 · 提案

以下裁决基于 TS 24.501 V19.6.2，单位为八位组，终点不包含在区间内。准入范围仅限局部位置。保留所有载体、资源及子项检查。

**P07 · Extended LADN。** 收发均采用 n+1 作为 TAI 长度位置。图 9.11.3.96.2 与表中要求的三对长度和值一致。表 .1 的 TAI 小标题重复使用 m+1，该处已被 S-NSSAI 长度占用。记录为标题冲突，未认定官方勘误。禁止尝试两种偏移。对[单个条目](../../../examples/NAS/schema/nas_5gmm_ies.proto#L12773)，设 D、S、T 为三个值长度。偏移零处读 D，在 1+D 处读 S，在 2+D+S 处读 T，返回 3+D+S+T。Encode 从子项推导前缀。Decode 每次推进前检查前缀及值。外层范围检查取 D=1..100、S 属于 {1,2,4,5,8}（§9.11.2.8）、T=7..112。另验内嵌 TAI。注 1 的成员资格及 UE 八条上限独立于位置规则。

**P09 · PDU 地址。** Decode 同样从所属消息确定方向。绑定到具体的 [Request #21](../../../examples/NAS/schema/nas_5gsm.proto#L800-L816) 或 [Accept #11](../../../examples/NAS/schema/nas_5gsm.proto#L1066-L1082)。Load 拒绝未绑定使用点，字段访问前拒绝与绑定冲突的调用上下文。以 t 表示位 3–1，s 表示位 4，W 为变体宽度。发送时位 8–5 清零。

| 使用点 | 选中 IE 后的结构行 | 独立出现条件 |
|---|---|---|
| UE 到网络，Request | (t,s)=(2,0)，值长 9 | §8.3.1.15 允许代表 FN-RG 的 W-AGF 提供该项。保留此语义上下文。 |
| 网络到 UE，Accept | t=1/2/3 对应 W=4/8/12。s=0 时值长 5/9/13，s=1 时为 21/25/29。 | §8.3.2.3 依据[已选会话类型 #5](../../../examples/NAS/schema/nas_5gsm.proto#L988)要求 IP 类型携带该 IE。v8 的蕴含关系不能推出逆命题，也不能推出它与 t 相等。 |

独立要求上行 ⇒ s=0。尾段存在当且仅当 s=1，起点 1+W，宽度恰为 16 个八位组（§9.11.4.10）。Encode 写入前核对所选分支及输入字节。Decode 访问尾段前检查标志，所选值必须容纳于 TLV 内。保留类型、额外字节和流程失败另定处置。须显式绑定类型化宽度和修正谓词，不得从字段注释自动生成。

**P05 · 无 LCI 的 Extended CAG。** LCI=0 时，支持形态要求 CAILI=0。消去两个 Placement 目标，包括附加长度。Encode 对 m 个普通 ID 取条目内容长 E=4+4m，不含两字节长度头。零项时 E=4。Decode 在经认证的精确域内可于 E−4 整除四时确定 m。该域限制不能从接收长度本身推出。§9.11.3.86 允许条目末尾存在多余字节。E=12 时剩余八字节在结构上既可容纳两个 ID，也可容纳一个 ID 和四个多余字节。此处未找到独立计数或余量小于四的规定。不得以整除法准入无限制解码。有前缀情形继续适用 [§2.4](#nas-extent)。

<a id="remaining-placement"></a>
### 10.3 其余七项绑定 · 提案

在所属使用点应用 [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf)。以下位置以单个条目起点为零，长度单位为八位组。读取前逐次检查减法及前缀可用性。[PR #28 分支矩阵](https://github.com/odango-chan/jiesheng-codec/pull/28)区分位置和所属结构准入。

#### P01 · 修改操作何时有尾段

先应用 [§8.1](#qos-count)。操作 3–6 用已知规则终点减计数列表终点，在结构上选择空尾、P 或 PQ。Encode 按实际存在性选择，包括显式零值。拒绝单独 Q。仅剩一个八位组时即使位模式像 QFI 也只能解释为 P。历史规则和流程事实均不补写缺席字节。

- **UE Modification Request。** 按 §6.4.2.2，在指定 QoS 请求场景中，修改或删除的过滤器须由 UE 创建。已有规则使用原标识符。请求专用绑定时创建新规则并请求隔离。该情形按 §6.2.5.1.1.2 及注 5 排除优先级 70–99。不得将请求流描述中的 QFI 规则复制到本规则尾段。
- **网络 Modification Command。** 按 §6.3.2.4，IPv4、IPv6、IPv4v6 及 Ethernet 会话中操作 1、3、4、5 的空过滤器列表构成语法错误。特别是操作 4 的结构零计数行不足以准入流程。按适用条件检查规则存在性、DQR、引用的过滤器、结果优先级及流关联。保留计数越界导致缺失优先级子字段的诊断，不能据此推出一律要求 PQ。操作 6 结构空尾不代表已获准改变状态。
- **Establishment Accept。** 独立应用 §6.4.1.3，不继承修改权限。缺少流程裁决时不得宣称流程准入。保留 v8 强制 PQ 的旧限制用于对比，不用作回退解析。

#### P02 · Ciphering Data Set

[图 9.11.3.18C.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=929)将两字节集合 ID 放在 128 位密钥之前。第 19 个八位组承载五位 c0 长度 c（0..16）。密钥占 [2,18)。证明相邻后也可由下一个固定位置反推其终点。显式绑定宽度 16。c0 后八段宽度为 `1, e, 1, n, 5, 2, 1, t`。第一和第三个段各自将备用高半字节和长度低半字节合并。按 §9.11.3.18C，委托 UTC 跨度为五字节，与外部值解释独立。完整集合终点为 `29+c+e+n+t`。

e 或 n 为零时对应掩码不占线缆字节。至少需要一个适用的已分配类型，仅长度非零不充分。两者均为零时排除发送，接收处置待审。t 为零仍保留长度八位组，表示整个 PLMN 适用。否则要求完整 TAI 子项。另查 IE 大小 34..2675 和 16 组上限。最小单掩码例 c=t=0、e+n=1，含头仅 33 字节。不得填充或推断 c≥1。保留源长度差异。

#### P03、P04、P06、P08 与 P10

| 案例 | 局部裁决 | 独立约束 |
|---|---|---|
| P03 §9.11.3.30 | D 个 DNN 八位组及前缀之后，消费一个值长 t 的 TAI LV。返回 2+D+t。 | D=1..100、t=7..112 仅限定子项范围。UE 接收保留前八项 LADN。 |
| P04 §9.11.3.82 | 块内容长 L，S-NSSAI 值长 S，要求 k=L−1−S ≥1。剩余每字节为一个 NSSRG 值。 | 每个 S-NSSAI 最多发送 16 个。UE 保留前 16 个，推进到块尾。另查配置集合覆盖和映射身份。 |
| P06 §9.11.3.87 | NSAG 内容长 L，S-NSSAI 列表内容长 J。读完列表，在 3+J 读取一个优先级八位组，再取 R=L−3−J。R=0 时无 TAI。否则要求 R=1+t 且 t=7..112。 | 按 j+1 绑定优先级宽度。要求完整无映射 S-NSSAI，值长为 1 或 4。检查配置成员资格、至多 32 条、至多四条带 TAI。 |
| P08 §9.11.3.108 | 信息内容长 L，S-NSSAI 值长 S，取 R=L−1−S。R=0 无定时器，R=3 选中恰好三个委托八位组。 | S 属于 {1,2,4,5,8}。要求 1..16 条。图 .2 确定跨度，TS 24.301 §9.9.3.68 管理委托值。 |
| P10 §9.11.4.39 | L=1 按 QRI 删除，不读标志。L>1 读取标志。HEIPI 增加两字节。PILPI 增加两字节长度 B 和 B 个字节。无扩展时列表紧随标志。 | 注 2 要求选中列表仅有一条物理记录。k 个载荷类型八位组对应 B=2+k。备用传输协议丢弃有界描述，备用格式丢弃记录，备用载荷类型只丢弃该值。 |

P06 和 P08 在精确布局中拒绝其他余量。零余量不探读，不将已选子项截断恢复为缺席。发送时从完整选中值推导长度，发布前检查相同边界。

<a id="nas-minimal"></a>
### 10.4 六类构造的绑定 · 提案

对新 NAS 声明应用[联合设计](https://github.com/odango-chan/jiesheng-codec/pull/28)。保留 C1–C4、C6 和 C10。C5、C7、C8、C9 和 C11 为停用的构造编号。前缀表中的线上八位组 0xC9 仍为消息类型。

- C4 用完整证据选入口，向局部 IE 查询传递方向与后继。短键、已知排除和正文错误都不能触发重新选择。只写出获准的反向键。
- 嵌套消息解析为类型化边，在已证明的终点返回。重复字段按物理出现编号。外层后续失败时撤销整个值，不发布子项，也不退还已耗工作。
- Authentication Request 的 ABBA 可在 C3 和 C1 下保留 00 00 与消息身份。封装载荷可取已确认的余量。两例都只证明原样保留。
- 仅在操作要求独立签约的结果时使用 C10。检查版本、方向、精确范围、错误映射、限额及回滚安全性。缺少必需证据时排除该分支。旧委托标签不能提供这些证据。

<a id="nas-basis"></a>
### 10.5 存在性、边界与退出顺序 · 提案

在每个使用点应用[结构审计](https://github.com/odango-chan/jiesheng-codec/pull/28)。结构值保留 Presence。带结果投影的 C4 无需空分支即可返回 Absent。Encode 区分显式零与缺席，纯语义适用性不参与线上选择。

- P01 接收时使用操作、计数过滤器终点及已确认的规则终点。发送时使用 §10.3 允许的 P/Q 组合。不引入独立存在位。
- P06 与 P08 保留 C3。在完成必需字段后判定精确余量。零选择缺席，合法非零分支要求完整子项。非法尺寸或已选正文截断均为错误。发送时独立检查推导的总长。
- P10 在丢弃前计算物理记录。两条完整记录不能靠丢弃一条满足单记录要求。另有跨字段断言时须指定投影及所有者。本层尾部完成后才执行 C2 检查。后续外层拒绝仍撤销暂存值，同时保留失败路径及用量。

无需旧 Presence 节点、Schema 转换器或新增过程输入。

<a id="nas-closure"></a>
### 10.6 NAS 参数所有权 · 提案

采用[通用闭包审计](https://github.com/odango-chan/jiesheng-codec/pull/28)。在正确键空间绑定封装及 IE 证据。选中行标识定界规则。跳过或执行正文前只建立一个已检终点。声明的余量子项使用显式调用边。获准忽略的后缀没有子项，仅适用于接收。

First(1) 先解析别名，再按完整物理帧计数。映射的局部故障保留外层序号，撤销内层贡献，对授权跨度计费并在其终点恢复。不能仅因首项被排除就让后项填槽。Strict 与 First(1) 分开绑定。仅投影 Keep 值。即使载荷相等，发送排列也须将每个可发送的出现身份恰好覆盖一次。

对 QoS Flow 双零案例，退出检查提供规则及见证。只有所属接收策略可以处理该特定事件。依赖缺失、预算不足、委托违约或外框范围非法均向上传播。本 Profile 不接收任意谓词、重同步回调或旧格式转换器。

<a id="quant-profile"></a>
### 10.7 NAS 作者须提供哪些事实 · 提案

[联合计量](https://github.com/odango-chan/jiesheng-codec/pull/28)仅适用于指定片段。显式引用带版本的 NAS Profile 规则也算提供事实。兼容的使用点复用同一绑定，无需在各字段重复填写相同线上事实。

| 范围 | 绑定后推导 | 仍须提供的协议证据 |
|---|---|---|
| REL | 在选定行上生成正向入口索引和唯一逆映射。 | 封装优先关系、键空间及静态方向、别名、未命中和规范发送策略。 |
| ABBA | 八位组序列受 SIZE(2..255) 约束时有 254 个合法长度。测量实际值并核对给定断言。 | LV、单字节 L 只计算 V、对齐、保留和所需的外部解释。SIZE 不能独自选定 LV。 |
| P01 | 求操作特定计数区间交集。六个操作的尾部许可集含 1+1+3+3+3+3=14 组。计数 0–15 内共有 158 个（操作，计数，尾部）结构三元组。 | 载体、通信方向、操作关系、列表终点、P 和 Q 组各一字节、掩码及过程限制。仅提供 Q 非法。 |
| P06 | J=2 时缺席加 106 个 TAI 长度，共 107 种局部形态。优先级后的已检余量判定缺席或唯一 LV。 | 外层终点、固定开销、优先级宽度、LV 包含规则、7–112 范围、成员及列表上限。 |
| P08 | 五个合法 S 与两种定时器状态得到十对 (S,L)。总长 5、6、9 均可因 S 不同而对应两种状态。须先绑定实际子项终点。 | S 域、定时器三字节合同、精确终点及解释。禁止只看总长猜测。 |
| RX | 键解析后计算物理序号、槽形状及发送计数。 | 线上标签与掩码、别名范围、First(1) 或 Strict、局部排除、规范顺序和重放。单值语法无法选择接收策略。 |

穷举形态检查与抽样动作总数分开统计。接收判定只能在证据就绪后执行。发送时按显式存在性测量可选值，再验证长度，显式零仍为存在。应用条件及未决版本裁决不得参与结构推导。

<a id="budget-profile"></a>
### 10.8 预算受限时的可选尾部 · 提案

按[联合审计与重建记录](https://github.com/odango-chan/jiesheng-codec/blob/67138b7353591d27e8076cd2bbab7cfc6b03e8c3/docs/validation/nas/nas-schema-mapping.zh-CN.md#budget-audit)区分协议事实与计费。保留各选择的判据来源。P01 在裁决许可尾部前检查操作与计数。P06 在读取长度前验证接收范围。P08 发送时先按存在性选择可选值，再查宽度。不得将显式零长度视为缺席。

P08 取 S=1、L=2 时余量为零。局部接收分支省略定时器。在示例标量对照中，四个单位只够十一类一侧到达该结果。六类一侧需要六个单位。两侧均不读取定时器字节。ABBA 取 L=2 且有两个可用八位组时，七个单位只够六类一侧到达局部结果。这些阈值仅用于实验。它们不定义 NAS 限制、额外 Schema 选项或自动回退。六类提案仍待前缀复审。

<a id="schedule-profile"></a>
### 10.9 物理特化范围 · 提案

仅在 Profile 准入后应用[分方向调度审计](https://github.com/odango-chan/jiesheng-codec/blob/2e5f28aea481f1a0bf483cf2eede4cec301ea934/docs/validation/nas/nas-schema-mapping.zh-CN.md#schedule-nas)。P01 必须已具备经检查的操作、计数和完整尾部形态。缺席、P、PQ 均映射回相同的独立槽位身份。仅有 Q 时在原位置拒绝。P 正文失败后不得产生可观察的 Q 判定。

P06 和 P08 各有一个可选尾部，没有可合并的相邻条件对。只特化已确认的局部形态与区间操作。需要外部解释 TAI 或定时器时，保留独立移交边界。不得以抽样长度范围取代完整载体合同。对照不扩大已排除路径的支持范围。

<a id="storage-profile"></a>
### 10.10 NAS 使用点之间的共享 · 提案

合并使用点前先核对[全量清单](https://github.com/odango-chan/jiesheng-codec/blob/472a4dbea6be4f1a636f8455585fe9f321e7992a/docs/validation/nas/nas-schema-mapping.zh-CN.md#storage-nas)。补充六个 IE 根只补齐源清单，不启用独立操作。保护包装与消息码分开处理。仅解码集合不进入线缆调度。

| 见证 | 可复用内容 | 必须分开 |
|---|---|---|
| ABBA | 已检查的有界值正文 | Authentication Request 的 LV 与两个 TLV 使用点、方向、实际标签及长度来源 |
| PLMN | 已验证的数字布局与分组合同 | 实际三个八位组区域、消费实例与委托结算 |
| 消息类型 #4 | 通过类型检查后才可复用的相同字面量数据 | Nas5gmmMessageType 与 NasMessageType、合法键和分派来源 |
| Service-level AA | 已检查的公共子定义 | 调用方向、掩码、配对和缺席规则 |

坐标连续的类型仍需检查条件及必需的委托解释。证据不足则保留独立绑定或排除未证实的操作。本轮不改变版本与 Schema 快照。

<a id="residual-profile"></a>
### 10.11 NAS 使用点的编译规则绑定 · 提案

依据 [Registry v8 证据](https://github.com/odango-chan/jiesheng-codec/blob/ce0af510a2cd0e515742feb6c03f92ed1e95f477/docs/validation/nas/nas-schema-mapping.zh-CN.md#residual-nas)区分完整检查和消费前决策。逐操作记录实际使用点能取得的事实。

| 见证 | 绑定后检查 | 错误优化 |
|---|---|---|
| Registration Request 的 requested T3512 | 四种前提组合与两种目标状态共五个接受状态。两个前提均存在时，定时器仍可缺席。 | 依据两个前提推断定时器必现，或绕过 IE 识别 |
| IP 头压缩 | 两个附加参数同缺或同现均满足关系。接收时另需进入条件块的依据。 | 仅因成对关系一致就读取首个可选字段 |
| N3QAI | 保留未知分支 #18，独立检查其策略。 | 拒绝所有没有具名命中的键 |
| ePCO | 协议选项长度宽度绑定为一个八位组。容器 0023 依据通信方向选择宽度。每次出现均检查剩余字节。 | 跨方向复用同一容器宽度，或接受截断的长度 |
| 多载荷 | 可选 IE 范围及子出口有依据之前，保留显式条目调用。 | 仅因父字段顺序匹配就丢弃子调用 |

结构求值之外仍可查询元数据。保留未决边界、逐使用点计费、首错和来源路径。候选表不扩大支持范围，不修改固定 Schema。

<a id="availability-profile"></a>
### 10.12 NAS 使用点的条件可用性 · 提案

采用[绑定与条件块清单](https://github.com/odango-chan/jiesheng-codec/blob/a338fabeb38e0b115931f9d6f6705a8b22eb42e5/docs/validation/nas/nas-schema-mapping.zh-CN.md#availability-nas)。启用谓词前先记录生产者、控制依据和有效实例。分开源关系与结构控制权限。以下示例细化 §10.11 的评审用例。

| 使用点 | 证据与动作 | 反向对照 |
|---|---|---|
| ReceivedMbsInformation | 地址存在位置位时，类型 0 选中源和目的 IPv4，掩码为 5。类型 1 选中 IPv6，掩码为 10。最低位对应第一个绑定目标。 | 进入块后读取全部四个字段 |
| ProtocolDescriptionEntry | 长度为 1 时 flags 缺席。存在测试在读取两个子位之前停止。flags 存在时，整个八位组读取成功后才发布其中各位。 | 把必需的 flags 八位组截断当成缺席 |
| SUCI 与 SOR | 从已选移动身份导入 supi_format。经选中的 SOR 更新分支向列表转交 ap。 | 在上一元素中查找任一匹配类型 |
| PayloadContainer | 已提交类型 10 选择事件通知，15 选择多载荷。其余分支只接受已知且准入的键。 | 将已忽略、缺失或未到达的类型作为默认判别值 |
| QoS 流 | 参数标识决定成员。对 07H 应用 [UE 发送限制](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)。下行 01H 仍选择 5QI。 | 要求每个下行参数都携带 EPS 承载标识 |

**尾部开放项。** [IPHC](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085) 分别测试值长度 3、4、5、255 个八位组。长度为 4 时，仅带类型与显式空容器可能具有相同线缆表示。合法域与投影确定前保留待决状态。[ECS](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105) 测试无余量、两位均清零、各自单独置位、同时置位和被选内容截断。不得从尚未读取的子项存在性决定是否读取可选指示字节。先裁决外层地址策略，再判断尾部。这些是评审用例，尚未运行。

<a id="cycles-profile"></a>
### 10.13 NAS 前向依赖的处理 · 提案

逐使用点应用[全量条件审计](https://github.com/odango-chan/jiesheng-codec/blob/bd7fd891005d618f89eeb27c12ee4b42a82569ed/docs/validation/nas/nas-schema-mapping.zh-CN.md#cycles-nas)。Decode 投影得到 7 个候选有环分量。Encode 通过测量另增 22 个。剩余环为零以独立证据成立为前提。准入各操作前须评审[证明义务](https://github.com/odango-chan/jiesheng-codec/blob/bd7fd891005d618f89eeb27c12ee4b42a82569ed/docs/verification/formal/formal-verification.zh-CN.md#cycles-proof)。保留原 Registry 供对照。

| 位置 | 证据与处理提案 | 反例 |
|---|---|---|
| IPHC，4 处 TLV | 固定 3 字节后按[值边界](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082)判断。长度 4 保留类型，后续无字节。[容器注释](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1085)支持容器 ⇒ 类型。严格发送仅带类型的形状需要 profile 依据。 | 不消耗下一 IE，不虚构显式空字段。 |
| ECS，独立入口 | 地址类型按[表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1105)取低位，保留[图表冲突](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1102)。先处理备用与未指定情形。证明地址和空间数据终点后才读可选指示。保留 00，按位 1 和位 2 分别保护方法与列表。 | 空间范围未知不能授权扫描。缺少已选子项属于截断。 |
| 载荷，4 个载体 | 导入有效键。两个传输消息的必选 #5 在 #7 前。[注册](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=790) #34/#35 与[控制面](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=832) #9/#10 均要求发送容器时带类型。对这些可选项，网络侧采用 [§7.6.2–3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) 的建议。保留首个允许的出现。 | 迟到且已忽略的 8- 不能选择先前已定界的 7B。无有效键时不选类型化分支。 |
| QoS 流参数 | [标识](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063)选择值。[07H](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) 禁令用于移动台发起的 5GSM 发送。关系仅表必要条件。接收时丢弃标识不受支持的参数。 | 下行 01H 无须 EPS 承载标识。仅凭发送禁令无法决定接收动作。 |

对于可选载荷组合，[TS 24.007 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116) 不允许仅因 O 字段缺席诊断缺少条件 IE。载荷有界但无保留键时，记录类型化解释不受支持。将[保留码](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=960) 0、13、14 从原始字节补集中分出。控制面服务请求分别保护 C 类会话标识与 O 类附加信息。类型 8 要求前者。类型 7 允许后者。逆向排除其他值前另查依据。不得从过程状态恢复键。

Encode 先独立测量给定的子项形状，再核对前缀。测量失败不能启用自身分支。逐项对照原有分方向合法域。提案保留仓内固定 Schema 不变。

<a id="presence-profile"></a>
### 10.14 消息与内部位置的存在性 · 提案

采用 TS 24.501 V19.6.2 [§8.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.1)、[§7.6](https://itecspec.com/3gpp/rel-19/24.501/s/7.6)、[§7.7](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) 和 [TS 24.007 V19.5.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116)。[全量审计](https://github.com/odango-chan/jiesheng-codec/blob/8e094f54d0ee31ab43975d535342fa2776100d25/docs/validation/nas/nas-schema-mapping.zh-CN.md#presence-nas)覆盖 201 个内部绑定和 30 个消息项。后者为 27 个 O、3 个 C。这个子集没有 M 类目标。操作数仍可来自必选选择器。

1. 保留原始范围，依次适用 §§7.1–7.8。缺少 M 属于必选错误。双方均忽略未知的非 CR 标签。对于非 CR 乱序或超额重复项，UE 必须忽略，建议网络侧照办。后续不得重新使用被忽略项的值。语法错误的 O 视为缺席。无法安全定界时适用优先级更高的成帧规则。
2. O 的存在与缺席本身均不产生存在性诊断。将 24 个 BOTH 绑定与接收策略分开。C 的正反静态证据彼此独立。两种 NAS Transport 的有效类型 1/8 和控制面服务请求的有效类型 8 触发 PDU session ID 正向检查。反向待决。确诊条件错误或 C 语法错误时适用 §7.7.2。UE 忽略消息并返回原因码 100 的 STATUS。网络可尝试处理，也可忽略，后一情形建议返回 STATUS。诊断交过程层。Codec 不发消息。
3. 采用获准的最小恢复范围。丢弃不支持的 N3QAI 参数（§9.11.4.36）。准则类型备用时忽略该 CMCI 规则（§9.11.3.51）。SVII 置位时忽略该附加信息 CAG-ID 项（§9.11.3.86）。保留原始 SUPI 码 4–7，接收时按 IMSI 选择（§9.11.3.4）。不能统一把未分配码判错或赋予默认值。
4. 普通重试守卫补入无计时器原因码 50/51/57/58/61（§6.4.1.4.1）。恢复 26/67/69 在适用修改拥塞过程中的计时器（§6.4.2.4.1–2）。下行 3/11/12 要求路由。类型 7 的 AMF 省略和 LMF 携带由过程层判断（§5.4.5.3.2 k）。这些区别不需要公共 Context。

[证明方案](https://github.com/odango-chan/jiesheng-codec/blob/8e094f54d0ee31ab43975d535342fa2776100d25/docs/verification/formal/formal-verification.zh-CN.md#presence-proof)分别检查成员关系和恢复。保留固定注册表。源纠错另行评审。

<a id="joint-profile"></a>
### 10.15 联合存在性与载体特化 · 提案

使用固定提交的[联合审计](https://github.com/odango-chan/jiesheng-codec/blob/5ae4a1360ef751beea00702c5af9c9cc236adec9/docs/validation/nas/nas-schema-mapping.zh-CN.md#joint-nas)和[证明方案](https://github.com/odango-chan/jiesheng-codec/blob/5ae4a1360ef751beea00702c5af9c9cc236adec9/docs/verification/formal/formal-verification.zh-CN.md#joint-proof)。审计将 231 个绑定展开到 710 个位置。11 条修订涉及 13 个绑定。当前按未修改的快照评审候选。保留前节条文裁决，区分过程场景与完整协议域。

**Profile 裁决**

* 在载体处确定身份角色和方向。固定 GUTI 不进入 SUCI。确认消息不进入 SOR 更新正文。进入重复子项前检查外层计数为正。区分已选中的零计数包装层和未选中的分支。
* 联动 11 和 12，依据 [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13)。将规则计数绑定到选中的列表，用规则边界限制每个元素。最后一项完成即归还游标。按操作检查余下的 0/1/2 字节。操作 4、计数 0、长度 2 时，下一个字节为优先级。消费到规则末尾的子项无法满足该契约。另一个时延预算场景的边界继续待决。
* 14 按标识选择参数。依据 [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) 单独应用 UE 限制。76 的上行建议标识固定为 9 字节 IPv6 形状。尾部缺席时仍检查 SI6LLA 位，依据 [§9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10)。保留下行可复用类型。
* 2 和 92 按各自证据授权叶子。长度 4 的仅类型形状与显式零指示保留为有界接收候选。18 先解释回退值，再选择分支。28 同步调整 SD 谓词和有冲突的长度摘要。长度 5 时 SST、SD 与映射 SST 共占 1 + 3 + 1 字节。
* 将 97 与计时器排除条件联查。将 98 与 99、100 联查。依 [§8.3.8.2A](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.2a) 和 [§8.3.8.4](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.8.4)，原因码 67/69 恢复拥塞分支后仍排除普通重试。原因码 26 两个指示都不新增。114 的类型 7 在结构上容纳两种形状。过程层仍需按端点裁决。

**准入。** 64 个块中，9 个多目标块可共用求值，7 个多目标块保持拆分。72.5 的未分配标签仍保留接收处置。两个端点模型间没有路径丢失最后一个见证。该结果不能授权删除分支。迁移前重新生成绑定、布局和调度证据，用有界字节向量复查分方向差异。保留字段号。整体设计仍待评审。

<a id="extent-profile"></a>
### 10.16 值域上限、子项切点与可选分支 · 提案

见[432 条记录的联合审计](https://github.com/odango-chan/jiesheng-codec/blob/687276cbe6821b9da656c9ea38d770bb0d997612/docs/validation/nas/nas-schema-mapping.zh-CN.md#extent-nas)和[验证方案](https://github.com/odango-chan/jiesheng-codec/blob/687276cbe6821b9da656c9ea38d770bb0d997612/docs/verification/formal/formal-verification.zh-CN.md#extent-proof)。分别保留来源界、线缆容量、严格类型化形状和接收恢复事实。对已确定的封装应用 [TS 24.007 V19.5.0 §11.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=103)。以下裁决依据 TS 24.501 V19.6.2。保留固定输入及字段号。

#### 封装裁决

* 在 [§8.3.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1)、[§8.3.17.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.17.1) 和 [§8.3.18.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.18.1) 中，LV-E 值上限取 65535，总长上限取 65537。只扣除实际存在的头再比较各上限。保留消息表分歧。
* 对 [§8.2.34.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) 和 [§9.11.3.89](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89)，Relay Key Request 封装仍待裁决。消息表标 LV。Type 6 定义有两个长度字节。按 LV-E 计算，总长 22 只够固定前缀。需裁决格式和身份正文下限。未决时该位置准入失败。禁止根据报文字节猜测。
* 将 [§8.2.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.6.1) 与 [§9.11.3.31B](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.31b) 对 Requested mapped NSSAI 的约束求交。要求含 SST 及可选 SD 的完整 LV。值长 1 不足。建议范围 2–40，仍需核验列表形状。
* Ciphering key data 应用 [§9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) 的值长上限 2672 和组数上限 16。[§9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) 下精确连接的上限为 32 × 256 = 8192。消费可选类别前核验所有选中的条件项。

#### 值内部裁决

1. 按 [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) 先用设备余区核验六位标识长度。连接区域为空表示请求暂停。仅正余量进入会话类型 CHOICE。两个端口范围列表共用同一容量预算。
2. 按 [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) 补充 N3QAI 参数计数位宽 8 位。位置随前面 QFI 数量移动。按 [§9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38)，发送报告时计数为正，受载体限制最多 254。接收零计数按条文忽略该 IE。
3. 读取 LI 前按方向和标识确定 EPCO 位宽。[§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) 中 A− 参数占共享字节。保留低半字节。逻辑码 0A 不能与尚未分类的线上字节直接比较。
4. [§9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) 的总长 5、6 和 9 各有两种分解。先读嵌入长度，再确定可选计时器。[§9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) 同时应用条文上限 16 与最短条目容量上限 12，后者按 255 字节值区计算。[§9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) 的 16 个最大条目恰好容纳。
5. 保留 [§9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) 的局部后缀规则。独立确认第一个列表终点。仅有增强项的情形保持开放。地理描述边界不支持时在负责的契约处停止。禁止用后续兄弟的疑似标签猜测终点。

仅在父级入口、选中分支、归还证明和失败顺序都已确定时推导守卫。有限台账用于安排评审顺序。符合性状态保持不变，生产实现尚未开始。

<a id="rebuild-profile"></a>
### 10.17 NAS 声明保留与重建 · 提案

[来源实验](https://github.com/odango-chan/jiesheng-codec/blob/d05cf514873db3e1fc5ca9baaa143103d46cc33f/docs/validation/nas/nas-schema-mapping.zh-CN.md#rebuild-nas)固定消息类型、选项、枚举域、出现位置绑定与字段号。只改变布局、长度和计数关系所提供的正文。A 显式保留 833 条。B 经保守对照后保留 757 条。C 保留 653 条，含部分声明。保留全部规则标识和各逻辑步骤的来源。公共 NAS 形状和固定注册表保持不变。

* 先评审 B 精确恢复的 76 条。保留 E45 读取引用与 L17/L18 的 DNN 命名目标。LADN Information 的后续 TAI 区域不属于 DNN 测量范围。标量有效不能证明切分有效。
* 扩大评审时保持 C10 下限为 1。保留 QoS 与 EPS 计数的操作分支。保留分方向宽度、独立容器终点及可选尾部定位。E113 和 E114 即使成功重建也保持 HOLD。
* 优先保留完整布局，避免数字位置替换。恢复 84 个此类布局后仍为 653 条显式正文和 527 步。插入字段须重新核对使用位置。默认展开不再唯一时要求具名声明。

对照固定 P01 候选策略，所有形式使用相同计费规则。一般等价结论须履行 [RB-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/d05cf514873db3e1fc5ca9baaa143103d46cc33f/docs/verification/formal/formal-verification.zh-CN.md#rebuild-proof)。每项协议修订前后分别重做对照。预期域差与重建差异分开记录。本轮评审不增加任何接收或发送许可。

<a id="syntax-profile"></a>
### 10.18 作者声明与 Profile 职责 · 提案

结合[653 条规则分类](https://github.com/odango-chan/jiesheng-codec/blob/6b9cfd41475fcf1092c37a0172d828e300ae36ee/docs/validation/nas/nas-schema-mapping.zh-CN.md#syntax-nas)和[完整 PB 示例](https://github.com/odango-chan/jiesheng-codec/blob/6b9cfd41475fcf1092c37a0172d828e300ae36ee/docs/validation/nas/nas-schema-mapping.zh-CN.md#syntax-pb)阅读。示例保留原字段类型、编号及真实 oneof 组。候选选项包用于评审，依赖共享 Profile、类型化引用及匹配的展开版本。固定来源仍为基准。

| 使用位置 | 必须保留的绑定 |
|---|---|
| Authentication Request 与 ABBA | 保留两个半字节和必选 LV 上限。保留外部值域。过程条件不提供字节。 |
| Registration Request | 载荷与类型均保持可选。发送蕴含与顺序、有效类型及接收恢复分开检查。 |
| Registration Reject | 主标识 0x1D、0x1E 与旧标识 0x3B、0x3C 分开。别名匹配不能替换主字段条件。 |
| QoS Rule | 两个候选列表保持独立。操作 2 与 6 均不带列表。另行保留计数及尾部策略。 |
| EPCO | 保留标记、分方向长度指示及显式未知成员。保持扩展位与备用区域。 |
| NSAG 与 LADN | 保留列表有界返回。DNN 测量排除后续 TAI 区。 |
| ECS | 保留按表确定的半字节位置及冲突记录。地址选择不授权进入指示尾区。 |

278 个可执行标识中，82 个具有值层表示，11 个显式选用默认展开，185 个仍需线缆或策略事实。另保留 114 个交接、258 个过程记录和 3 个未决项。迁移时继续标记此前 11 个修订候选。按 [SY-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/6b9cfd41475fcf1092c37a0172d828e300ae36ee/docs/verification/formal/formal-verification.zh-CN.md#syntax-proof) 分别对照两个版本。本节不授权修改来源或扩大支持域。

<a id="inherit-profile"></a>
### 10.19 继承、扁平头部及显式例外 · 提案

见[全量位置审计](https://github.com/odango-chan/jiesheng-codec/blob/81e7583f8ad7ce3009f89f9eb8aacb35f50c8f63/docs/validation/nas/nas-schema-mapping.zh-CN.md#inherit-nas)及[编译示例](https://github.com/odango-chan/jiesheng-codec/blob/81e7583f8ad7ce3009f89f9eb8aacb35f50c8f63/docs/validation/nas/nas-schema-mapping.zh-CN.md#inherit-pb)。前缀在消息上选择。MM 提供普通移动性消息的前四个字段参数。SM 提供会话消息的前四个字段参数。PROTECTED 截止序列号。MAC 与序列号保持普通宿主字段。保护载荷另有外框规则。前缀外额外的备用半字节留在本地。PduSessionModificationRequest 保留四处显式取消重复性标注。

仅直接引用 IE 时继承值区端点。显式保留载体与标识。427 个位置中，378 处与类型一致，46 处收紧区间，3 处报告更大上限。ABBA 在 LV 与 TLV 下均继承两端点。EAP 在 RelayAuthenticationRequest 保留下限 5，在其余 21 个位置保留上限 1500。下列声明分别来自编译试验中的不同消息。

```protobuf
Abba abba = 7 [(NAS.M) = { form: LV }];
optional Abba abba = 8 [(NAS.O) = { form: TLV iei: 0x38 }];
```

独立的载体检查发现四处冲突。PduSessionEstablishmentAccept 和两个 ServiceLevelAuthentication 消息声明 65536，LV-E 容量为 65535。RelayKeyRequest 与其类型一致，但 LV 容量为 255。保留原格式争议与限制。不得自行增加第二个长度八位组或扩大允许发送域。精简来源保持原有决定，仍需单独处理此前未决的条件修订。通用编译器及运行时的 [IH-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/81e7583f8ad7ce3009f89f9eb8aacb35f50c8f63/docs/verification/formal/formal-verification.zh-CN.md#inherit-proof) 仍待证明。

<a id="surface-profile"></a>
### 10.20 PB 书写建议 · 提案

评审候选采用[聚合写法 A](https://github.com/odango-chan/jiesheng-codec/blob/47bb7c02aa9fc13162dac664f07eaac09d906c33/docs/design/schema/language-design.zh-CN.md#surface-author)。[全量对照](https://github.com/odango-chan/jiesheng-codec/blob/47bb7c02aa9fc13162dac664f07eaac09d906c33/docs/validation/nas/nas-schema-mapping.zh-CN.md#surface-nas)固定 Registry v8、前缀选择、类型边界和位置覆盖。[AuthenticationRequest](https://github.com/odango-chan/jiesheng-codec/blob/47bb7c02aa9fc13162dac664f07eaac09d906c33/docs/validation/nas/nas-schema-mapping.zh-CN.md#surface-pb) 中保留以下两个绑定。

```protobuf
Abba abba = 7 [(NAS.M) = { form: LV }];
optional EapMessage eap_message = 10 [(NAS.O) = { form: TLV_E iei: 0x78 max_octets: 1500 }];
```

字段号与 IEI 分开保留。明确 EAP 上限。前缀不改变公共字段。实测编译器能发现单个聚合内的格式重复。跨路径冲突赋值也须禁止。带标识的格式必须指定标识，LV 禁止携带标识。发送义务与接收处置均独立于 PB 的 optional。

FiveGsRegistrationType 的字段 2 保持名称 `for`。Python 使用类型化访问函数。存储、编号和协议位均不变。跨语言传输试验中的保留枚举值 1 不计入 NAS 正例。迁移前评审策略字符串、扩展使用方和来源记录。四处既有容量冲突仍未关闭。工具链通过后继续独立跟踪 [PB-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/47bb7c02aa9fc13162dac664f07eaac09d906c33/docs/verification/formal/formal-verification.zh-CN.md#surface-proof)。

<a id="bit-profile"></a>
### 10.21 静态位坐标 · 提案

只对经过核验的局部所有者应用[排位合同](https://github.com/odango-chan/jiesheng-codec/blob/d092f3d2b4197b920a160f73a7d8827de316592b/docs/design/schema/encoding-rules.zh-CN.md#bit-encoding)。[全量清单](https://github.com/odango-chan/jiesheng-codec/blob/d092f3d2b4197b920a160f73a7d8827de316592b/docs/validation/nas/nas-schema-mapping.zh-CN.md#bit-nas)建议使用聚合语法，为 55 个记录选择 PACK。默认关闭。保留固定区域、选择器绑定、字段号及显式枚举载体。下例展示密钥集标识的值声明。模块中保留其原 IE 元数据。

```protobuf
message NasKeySetIdentifier {
  option (NAS.PACK) = LOW;
  uint32 nas_key_set_identifier = 1 [(NAS.F) = { bits: 3 }];
  bool tsc = 2;
}
```

标识占第 1 至 3 位，TSC 占第 4 位。外层 V 使用位置继续决定值位于载体的哪个半字节。分方向适用性和备用半字节均不从排位推出。可选槽位缺席不能移动下一标志。显式锚点的有效 MSB 必须在绑定使用位置前解析。13 处无锚点位宽继续遵循原布局规则。

[重叠分支](https://github.com/odango-chan/jiesheng-codec/blob/d092f3d2b4197b920a160f73a7d8827de316592b/docs/validation/nas/nas-schema-mapping.zh-CN.md#bit-carriers)继续受有效守卫约束。字段序列变化时重新检查别名、保留值和父边界。[BT-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/d092f3d2b4197b920a160f73a7d8827de316592b/docs/verification/formal/formal-verification.zh-CN.md#bit-proof) 在受测快照之外仍待证明。本提案不授权修改快照或生产实现。

<a id="scalar-profile"></a>
### 10.22 公共线缆参数与角色依据 · 提案

在经过评审的 NAS 模块版本上采用 [U](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/design/schema/language-design.zh-CN.md#scalar-author)。§10.21 紧排密钥集中的字段可写成 `uint32 nas_key_set_identifier = 1 [(BITS) = 3];`。保持 `bool tsc = 2;` 与外层必选 V 不变。另需局部锚点或界限时使用 WIRE。外框、IEI 和覆盖写在同一个 M、O 或 C 聚合中。F 保留其他关联与 Profile 覆盖。数值范围不能确定位宽。

[已审计快照](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/validation/nas/nas-schema-mapping.zh-CN.md#scalar-nas)支持本次量出的 108 个紧排 Boolean O 省略与 10 个条件消息 C 省略。结论限于该快照。按[准入合同](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/design/schema/compilation-design.zh-CN.md#ld-scalar)核对原生可选标签、PACK 状态及完整目标反向索引。保留非空角色。调整 ECS 指示关系期间恢复显式 C。保持保留值、缺席、显式假、空子项、条件方向及局部恢复。备用尾部可短于其容量，不得从最大跨度强加 SIZE。

[有限试验](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/validation/nas/nas-schema-mapping.zh-CN.md#scalar-tests)保持受测字段 API、有效元数据和局部边界观察结果。[SC-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/e2ee6312a8a5b445a359f4809da324e6ea576a3c/docs/verification/formal/formal-verification.zh-CN.md#scalar-proof) 仍待证明。更改版本前须复查所有受影响路径。此次 Profile 更新保留固定 Schema 原样。

<a id="rel-profile"></a>
### 10.23 选择器作用域与规则关联 · 提案

模块携带确定版本的 Registry 和目标清单时，在已评审的 U 基线上采用 [V](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/design/schema/language-design.zh-CN.md#rel-author)。[审计](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/validation/nas/nas-schema-mapping.zh-CN.md#rel-nas)显示有 335 个字段缩短，基线共 456 个 F 字段。保持 M/C/O 策略不变。不得仅凭包名开启推导。

QosFlowParameter 读取一次同级标识。码 `0x02` 和 `0x03` 虽共用 QosFlowBitRate，仍须区分。`0x07` 保留单独方向检查。PacketFilterComponent 以线缆类型八位组为键来源。Non3gppDevice 绑定活动祖先。N3qaiParameter 保留 15 个条件绑定及未匹配分支。保留码仍可能在发布前触发忽略动作。

按[准入规则](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/design/schema/compilation-design.zh-CN.md#ld-rel)保留单值 Tmgi 布局、委托目标和 5 个同级别名的缺席状态。保留 QoS Rule 列表路径以及依赖操作的零值情形。来源变化时须检查展开差异。[有限验证](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/validation/nas/nas-schema-mapping.zh-CN.md#rel-tests)仅支持结构迁移。[RL-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/e247e0f1481c3f9bf562dd282d9b15b7730492da/docs/verification/formal/formal-verification.zh-CN.md#rel-proof) 仍待证明。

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

<a id="nas-failure"></a>

### 12.1 NAS-R08 · Authentication Request 失败合同 · 提案

[表 8.2.1.1.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=781) 将 ABBA 定为必带 LV。[字段 7](../../../examples/NAS/schema/nas_5gmm.proto#L147-L158) 用一字节长度，值占 [2–255 字节](../../../examples/NAS/schema/nas_5gmm_ies.proto#L2755-L2774)。无需解释内部安全语义。假定已处理前四字节，未预读 L。位从零计。仅改变读取输入字节的额度，其余预算充分。

| 输入（十六进制） | 额度 | Decode 观察 | 已计输入字节 |
|---|---:|---|---:|
| `7E 00 56 0D 01 00` | 4 | 位 32 读 L 前报 `ResourceExhausted` | 4 |
| `7E 00 56 0D 01 00` | 5 | 位 32 读 L 后报 `InvalidLength` | 5 |
| `7E 00 56 0D` | 4 | 位 32 在 L 预扣前报 `TruncatedInput` | 4 |
| `7E 00 56 0D 03 00 00` | 5 | 位 56 报 `TruncatedInput`，未读 V | 5 |
| `7E 00 56 0D 02 00 00` | 7 | 成功，终点位 56 | 7 |

畸形请求在任何预算下均不得成功。精确诊断取决于可支付的前缀。所有失败均丢弃暂存头部值且不返回已提交终点。保留带索引字段路径、失败位置和已扣费用。错误类别是 Codec 观察，高层 NAS 响应另行处理。AR-X 和通用证明方案见 [#28](https://github.com/odango-chan/jiesheng-codec/pull/28)。

## 13. 开放项与退出条件

本 Profile 尚不具备冻结条件。至少需要完成：
1. 833 条规则和 669 个消息字段出现位置的逐项处置及独立评审；
2. 全部 28 条嵌套委托路径及独立入口边界，包括 113 条委托结构的准确字节边界、所有者和保留合同；
3. [NAS-R06](#nas-support) 各版本和操作的准入、排除见证及未受影响路径的证据，
4. 258 条 SEMANTIC_ONLY 条件的元数据边界，以及与之分开的线缆可执行条件；
5. 八条 TV 边界冲突、CE-18 SD 守卫与 P09 上行谓词；
6. SI6LLA 方向、位宽和尾部边界依据；
7. NAS-R04 分支下限、按计数定界的列表、P01 等价性及特定流程尾部限制，
8. Extended LADN 的 n+1 裁决复核、P05 无前缀接收分界及其他 Placement 问题；
9. 独立 Encode/Decode 正例、畸形和边界向量；
10. NAS-R02/R03 的共享掩码、配对方向、列表分类及每个方向相关键两侧的值分支，结合 [#28 中的 SC-01–13](https://github.com/odango-chan/jiesheng-codec/pull/28)，
11. NAS-R05 请求角色、重复处置、局部及 UE 全局标识计数和接收动作，
12. [NAS-R07](#nas-values) 长度与计数目标的角色及存在性证据，包括需联合绑定线缆来源与派生规则的[设备标识符](../../../examples/NAS/schema/nas_5gsm_ies.proto#L3226-L3246)，
13. [NAS-R08](#nas-failure) 各声明操作的独立首错、记账及失败原子性见证，
14. 独立的跨文档和协议条款评审。

完成本篇文档不授权修改 Schema 快照、冻结通用语义、启动 Rust 生产实现、宣称形式化证明完成、合入 main、发布或打 Tag。任何源 Schema 修正都必须单独提出和评审。

## 附录 A. 证据入口

- [NAS 外框事实](../../validation/nas/nas-framing.zh-CN.md)
- [NAS 映射台账](../../validation/nas/nas-schema-mapping.zh-CN.md)
- [SEMANTIC_ONLY 审计](../../validation/nas/semantic-only-condition-audit.zh-CN.md)
- [INCOMPLETE 影响审计](../../validation/nas/incomplete-rule-impact-audit.zh-CN.md)
- [委托结构清单](../../validation/nas/delegated-structure-inventory.zh-CN.md)
- [Placement 向量](../../validation/nas/placement-vectors.json)
- [形式化追溯台账](../../verification/formal/traceability/TRACEABILITY.md)
