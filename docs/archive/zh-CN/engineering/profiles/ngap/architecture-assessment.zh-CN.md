# NGAP · 冻结前架构评估

**提案** · [#46](https://github.com/odango-chan/jiesheng-codec/issues/46) → [#10](https://github.com/odango-chan/jiesheng-codec/issues/10) · [RC1 / dev 80f10a41](https://github.com/odango-chan/jiesheng-codec/commit/80f10a41e955a16e1d85321f3c848adb4c304bb1)

问题是冻结现有语义会不会堵住未来接入。只核对 Initial UE Message 的两层开放类型及少量区分规则的字段。沿用 [#7 验收](../../../validation/README.zh-CN.md#phase3-review)与 [#8 复用矩阵](../pfcp/pfcp-schema-mapping.zh-CN.md#reuse)。不重做 NAS、NEWNAS、M–U1 或 PFCP 审计。以下编号只用于本文交叉引用。

**建议给 #10。** 保留[规则族边界](../../../design/schema/encoding-rules.zh-CN.md#future-profiles)，明确排除 PER。未发现必须改写 RC1 已支持语义的反例。分片和未知扩展不能无损地塞进当前连续区间及固定值投影。后续须独立版本化，不能通过增加几行对象表就宣称支持。

## 来源与证据等级

- [3GPP TS 38.413 V18.9.0 / ETSI TS 138 413 (2026-04)](https://www.etsi.org/deliver/etsi_ts/138400_138499/138413/18.09.00_60/ts_138413v180900p.pdf) · SHA-256 `13d58022663ae9bdd380ec7b649cd77a052d77502a611f77118d2f0dcf59b491`
- [ITU-T X.691 (07/2002)](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.691-200207-S%21%21PDF-E&lang=e&type=items) · SHA-256 `5ebdb533c83cbeb8162fb39d401882123cc52da1de711f2bcbc5559ce68d4a49`

TS §2 [4] 固定 X.691 版次，§9.5 选 BASIC-PER 对齐变体（下称 APER）。非对齐变体 UPER 只作反例。§9.4 内嵌模块为依据。既有 Structured Protocol Dump 只用于比较前缀。未从示例推导规范，也未回放整包。

[取证流程](../../../../../../.github/workflows/ngap-architecture.yml)与[检查器](../../../../../../experiments/poc/ngap-architecture/sources.py)验证两份 PDF 及 21 个文本锚点。[取证运行](https://github.com/odango-chan/jiesheng-codec/actions/runs/52918934329) 用 pdftotext 26.01.0 的布局模式读取 PDF 第 378–635 页。每对 ASN1START 与 ASN1STOP 之间的文本按空白分词，以单个空格拼接后对 UTF-8 求摘要，保留页眉等抽取痕迹。这些是来源指纹，不能代替 ASN.1 语义解析。抽取器变化时先复核原件和差异。

| TS 条款 | 模块 | 起页 | 抽取块 SHA-256 |
|---|---|---:|---|
| 9.4.3 | NGAP-PDU-Descriptions | 380 | `30e68b78c698f3e6599c9fcc561a90c5e4fa8f874904de31f591419804321674` |
| 9.4.4 | NGAP-PDU-Contents | 397 | `9d3d923a58800f1627f59d231e623e52987c9e9dcea6d17096d0fab74d305611` |
| 9.4.5 | NGAP-IEs | 467 | `e3e40066c7fb32d565670658ede9e7c25c295bb535aaab94b876b8d6b4859847` |
| 9.4.6 | NGAP-CommonDataTypes | 617 | `e97b475498ff061db165bdaf1efc3bf11430671e5933391a8da066cbeae35417` |
| 9.4.7 | NGAP-Constants | 618 | `375fe5ab7857f2074aa5291ad2dfc34fb7de6ed60a8b44dd4c4f9aefa4aa1783` |
| 9.4.8 | NGAP-Containers | 631 | `f97888be4e001d84547eb880dc161b0bddaef5238323e4251d5a6c1c4aa091a0` |

## 双向能力矩阵

左列是独立协议要求。中列是候选值声明，未生成 Schema。右列是由 [Language](../../../design/schema/language-design.zh-CN.md)、[语义](../../../design/schema/semantic-contracts.zh-CN.md#closure)和[编译合同](../../../design/schema/compilation-design.zh-CN.md)核对的 CoreSyntax 责任及候选计划效果。C1、C2、C3、C4、C6、C10 沿用原编号。V 表示仅相应局部语义可复用，M 表示需要 ASN.1 映射，G 表示需新增协议中立能力，P 表示交给 PER 规则族，A 表示交给协议适配或委托，X 表示 RC1 不支持该完整行为。多项可并存。仅来源经自动核对，其余为静态设计评估。

| 项与 TS 来源 | 候选 Schema 事实 | CoreSyntax → 规则与计划责任 | 判定 |
|---|---|---|---|
| 1 · §9.4.3 NGAP-PDU | 可扩展 CHOICE，根分支按规范次序分配索引，扩展另编号 | C4 选分支，C2 展开 InitiatingMessage。P 生成扩展位、根索引或扩展索引及开放包络 | V M P X |
| 2 · §§9.4.3、9.4.6、9.4.7 的过程表 | 解析 CLASS、WITH SYNTAX、UNIQUE 和类型引用。按对象集和 procedureCode 取行，以消息种类选类型列 | C4 绑定已完成的码，C2 校验关联的 criticality，C3 仅框住连续且已知终点的值。缺少结果列不得借用发起列 | V M P A |
| 3 · §§9.4.4、9.4.7、9.4.8 的 InitialUEMessage | 可扩展 SEQUENCE 内的 protocolIEs 为 SEQUENCE OF，SIZE 为 0..65535 项 | C2 → C6 按项计数并保留顺序。P 在根扩展位后对齐，再取 16 位项数。计数零可编码，但缺强制 IE，须另查出现要求 | V M P A |
| 4 · §§9.4.4、9.4.6–8 的 ProtocolIE-Field | 实例化 InitialUEMessage-IEs，以局部 id 关联 criticality、Value 和 PRESENCE。85 与 38 均强制且为 reject | 每项重绑 C4，C3 限界，C2 检查。criticality 是关联属性，不作第二键。禁止跨消息全局按 id 复用整行 | V M P A |
| 5 · §§9.4.5–7 的整数与枚举 | 保留范围、根枚举次序和扩展域。PB 存储宽度独立 | C1 只承载选定宽度的值。P 根据约束决定偏移、长度指示和补位。不能把 32 位存储宽度直接写成线上 BITS | V M P X |
| 6 · §9.4.5 NR-CGI | 引用 PLMNIdentity、NRCellIdentity 和可选 iE-Extensions。分开记录存在性与有效值 | C2 受守卫字段、C1 位串。P 给根前导位、对齐与默认值规则。OPTIONAL 缺席不得被显式空值替代 | V M P |
| 7 · §§9.4.4–5 的扩展 | 区分 rATType 枚举扩展、SEQUENCE 添加项与对象集中的新 IE | C4 可选已知行。P 解释索引或位图。G 保留未知项身份、次序和原始片段，A 决定可否转发 | M G P A X |
| 8 · §§9.4.4–5、9.4.8 的 NAS-PDU | 无约束 OCTET STRING，外层开放类型。原样保留为缺省候选 | P 分层测量，G 提供分片视图。C3 只处理连续段。只有显式约定版本及精确负载时才以 C10 交接内层 | V G P A X |

**反查。** 从候选计划的读写点回溯，C1 的取值和位所有权指向 5、6、8，C2 的顺序、关联与出现检查指向 1–4、6，C3 的连续开放区间指向 2、4、8，C4 的选择指向 1、2、4、7，C6 的循环指向 3，C10 只可能来自 8。对齐、长度指示与扩展索引另指向对应的 X.691 规则。没有这些规则来源的计划步骤无法准入。反向删除对象集作用域，可把 InitialUEMessage 的 85 错绑为 UEContextReleaseComplete 的 ignore（§9.4.4）。删除外层测量则在下例中少算前缀。两者都不能通过仅比较 PB 值发现。

<a id="cases"></a>
## 最小反例及处置

以下条款号指 X.691。偏移按位从零计，区间左闭右开。例子是局部推导，不断言整条消息合法。

1. **前缀与两级选择（1–4，§§10.2、10.5、13、18、19、22）。** 根扩展位为 0，三个根分支中第一个索引为 00，占满 [0,3)。补 5 位，过程码 15 在 [8,16)，ignore 索引 01 在 [16,18)，补 6 位。开放长度从位 24 起。得到示例前缀 `00 0F 40`。UPER 从位 3 读过程码。类字段的 DEFAULT ignore 不消除消息中传输的 criticality。内层完整编码另有原点。InitialUEMessage 无添加项时先占一位，再补 7 位，项数在局部 [8,24)。每项的 id 为 16 位，随后是 criticality 与开放值。缺码或证据截断必须先失败，不能走未知行。
2. **值宽度（5，§§10.5.7、10.8、12.2.6）。** RAN-UE-NGAP-ID 的范围大小为 2³²。APER 先编码 1..4 的八位组数，用两位表示长度减一，再对齐并写最短无符号偏移。255 与 256 的完整内容分别为 `00 FF` 与 `40 01 00`，外层长度分别为 2 和 3。UPER 固定 32 位。另设无约束 INTEGER 作对照，127 和 128 的最短有符号内容是 `7F` 与 `00 80`，另有长度。此对照不声称 ID 无约束。
3. **存在性（6，§§15.10、16.7、18.1–5）。** NR-CGI 的扩展位与根可选位分开。三八位组 PLMNIdentity 要对齐。NRCellIdentity 固定 36 位，对齐起点后精确消费 36 位，不得提前取整到 40。假设 SEQUENCE 另有 BOOLEAN DEFAULT FALSE，BASIC-PER 对该简单默认值省略字段编码。缺席时恢复默认值，保留编码存在性，不能套用对象类缺省规则。
4. **扩展（1、7，§§10.6、13.3、18.6–9、22）。** PDUSessionUsageReport.rATType 的 nr-unlicensed 是第一个扩展值。编码为扩展位 1 和通常较小的非负索引 0，没有开放长度。CHOICE 扩展则有索引和开放值。设将来的 InitialUEMessage 增加两项，仅第二项出现。扩展位为 1，根内容后编码通常较小的长度 2、位图 01 和一个开放值。此为前向假设。截短位图不可跳过。未知项若要求保真，需保留版本、所属路径、索引、位图宽度、顺序和原始包络。不能保留时拒绝保真请求。跳过不能满足原样重发。
5. **长度与分片（8，§§10.2、10.9.3、16）。** NAS 负载 127 八位组时，内层长度占 1，开放内容长 128，外层长度占 2。开放内容本身若为 16,384 八位组，先给 C1（此处为十六进制长度字节），再给数据和末尾零长度。16,385 则在首片后插入 01 和最后一个数据字节。单一连续 C3 终点会混入控制字节或丢数据。须将逻辑片段映回物理区间，或用计费的有界重组并保留来源。内外层可独立分片，不能把外层片界当作内层终点。

## 准入、执行与退出建议

- **冻结前保留。** 将模块闭包、版本、对象集实例和使用位置追溯到现有源身份及规则身份。规则参数和结果列须可区分。保留精确的位区间、类型化委托和错误顺序。规则族未知、引用无解、键冲突或界限不能证明时拒绝准入。RC1 没有该 PER 规则族。不得以通用回调绕过准入。
- **后续规则族。** 发送从已选值由内向外测量，计入补位、片头和末尾零长度，再按相同决策写出。接收逐片检查父界、算术及进度，完整后才提交。最后一个长度缺失时不能拿后继补足。若外界无法确定，不得局部恢复。按[预算合同](../../../design/schema/semantic-contracts.zh-CN.md#charge-contract)先预扣工作、首次物理覆盖、片段存储与嵌套峰值。重读仍计工作。委托前预留，返回时检查精确消费并结算。预算拒付、截断或委托失败均保持首错和已付用量，不发布部分值或输出。
- **适配层。** 对已定界但不理解的普通 IE，按 TS §10.3.4.2 区分 reject、ignore、notify。Initial UE Message 没有结果消息。拒绝时终止并触发 Error Indication，通知时忽略该 IE、继续并报告，忽略时继续。过程动作归上层。过程码错误另按 §10.3.4.1。未知扩展、未知 IE、已知值解析失败不可共用兜底。NAS 原始负载不自动选择 NAS 版本或执行第二次解码。
- **证据界限。** A0 固定来源，A1 仅核对所列要求。A2–A3 是候选映射。未提供可加载 NGAP Schema、A4 符合性、A5–A6 编译或执行保持、A7–A8 实现及交付证据。未统计物理计划规模。上述处置下，本轮未发现未裁决的 V1 范围内阻塞项。[#10](https://github.com/odango-chan/jiesheng-codec/issues/10) 仍须独立复核并由 Owner 确认。如要纳入 PER 或跨片保真，须先重开相应合同。
- **延期。** [#48](https://github.com/odango-chan/jiesheng-codec/issues/48) 先确定目标版本与完整模块导入、约束解析和扩展策略，再设计版本化 PER、分片、预算与委托合同。之后另行验收全量过程和 IE 双向追踪、参考向量、畸形恢复及 AMF 与 gNB 互通。生产实现仍受工程设计门槛约束。
