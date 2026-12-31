# Formal Verification Traceability Ledger

**PROPOSED · Owner review / 待评审** · #33 · [Plan](../formal-verification.md#assurance-layers) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#assurance-layers) · [Contracts](../../language/semantic-contracts.md#constructor-lift) · [合同](../../../archive/zh-CN/design/schema/semantic-contracts.zh-CN.md#constructor-lift)

<a id="builder-cases"></a>
## Private construction · 私有构造 · #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Design](../../runtime/rust-runtime.md#builder) · [设计](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#builder) · [Proof](../formal-verification.md#builder-proof) · [义务](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#builder-proof)

- A4-COMMON-007 / A6-COMMON-003 / A6-COMMON-009 / A7-COMMON-003 — [Placement](../../profiles/nas/value-placement-v8.csv). Toggle the TAI list guard, ignore CPOI or SLAPI and keep an explicit zero elsewhere. Compare stable order and retained evidence. / 切换 TAI 列表条件，忽略 CPOI 或 SLAPI，在另一位置保留显式零。比较稳定顺序与保留证据。
- A7-COMMON-004 / A7-COMMON-005 / A7-COMMON-010 / A7-COMMON-011 — [Demand](../../profiles/nas/value-builder-v8.csv). Cross 16 words with live scratch. Refuse growth, move the suffix, then fail an ancestor in separate trials. Check shifted siblings, pins, paid work and peak. / 暂存活跃时越过 16 字。分别试验扩容拒绝、后缀搬移及搬移后祖先失败。核对移位的邻项、所有者固定、已付工作量与峰值。
- A8-COMMON-001 / A8-COMMON-002 / A8-COMMON-005 — Attempt to resolve a discarded position via JSON, dump or PB after release. Only committed values and authorized observations may survive. / 释放后尝试通过 JSON、转储或 PB 解析丢弃位置。仅已提交值和获准观察可保留。

<a id="payload-cases"></a>
## Payload ownership · 载荷所有权 · #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Design](../../runtime/rust-runtime.md#payload) · [设计](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#payload) · [Proof](../formal-verification.md#payload-proof) · [义务](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#payload-proof)

- A4-COMMON-007 / A6-COMMON-009 / A7-COMMON-003 — [Inventory](../../profiles/nas/value-payload-v8.csv). Separate TV-1 projection from raw evidence. Reject a missing endpoint before taking a slice. / 区分 TV-1 投影与原始证据。缺少终点时不得取片。
- A7-COMMON-004 / A7-COMMON-005 / A7-COMMON-010 / A7-COMMON-011 — [Probes](../../profiles/nas/value-payload-probes-v8.csv). Cross the owner split by one byte. Fail during detachment and parent rollback. Check pin counts, capacity overlap and released owners. / 跨越所有者分界一字节。在分离和父级回退时注入失败。核对固定计数、容量重叠与已释放所有者。
- A8-COMMON-001 / A8-COMMON-002 / A8-COMMON-005 — Compare independent PB after release and hidden fragments across overlapping views. / 比较释放后独立 PB 与重叠视图中的隐藏片段。

<a id="rank-cases"></a>
## Ordered blocks · 有序块 · #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Design](../../runtime/rust-runtime.md#rank-layout) · [设计](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#rank-layout) · [Study](../../profiles/nas/nas-schema-mapping.md#rank-cost) · [计量](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#rank-cost) · [Proof](../formal-verification.md#rank-proof) · [义务](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#rank-proof)

- A4-COMMON-007 · A6-COMMON-003 / A6-COMMON-009 · A7-COMMON-003 — Verify ordinal binding, mask membership, compact order and each direct-placement precondition. Mutate bit 64 or confuse a PB number with an ordinal. / 核验序号绑定、位图成员、紧凑顺序及各直接放置前提。变异位 64 或把 PB 编号误作序号。
- A7-COMMON-004 / A7-COMMON-005 / A7-COMMON-010 / A7-COMMON-011 — Restore a displaced sibling on rollback. Bound growth overlap, owner retention and scratch on each target. / 回退时恢复被搬移的兄弟项。逐平台约束扩容重叠、所有者留存与暂存。
- A8-COMMON-001 / A8-COMMON-002 / A8-COMMON-005 — Check immutable ownership and visibility through release, reassignment, export and failure. The [table](../../profiles/nas/value-rank-v8.csv) supplies arithmetic evidence only. / 核对释放、重新赋值、导出及失败期间的不可变所有权和可见性。表中仅有算术证据。

<a id="storage-cases"></a>
## Physical values · 结构值物理表示 · #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Runtime](../../runtime/rust-runtime.md#value-storage) · [运行时](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#value-storage) · [NAS](../../profiles/nas/nas-schema-mapping.md#value-cost) · [核算](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#value-cost) · [Proof](../formal-verification.md#storage-proof) · [待证性质](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#storage-proof)

- A4-COMMON-007 · A4-NAS-008 / A4-NAS-009 / A4-NAS-010 · A5-COMMON-004 · A8-COMMON-001 — Preserve declared choices and errors across admission, storage and both PB directions. Recheck explicit zero, empty selection and colliding implicit getters. / 准入、存储及 PB 双向映射均须保留声明中的选择和错误。复核显式零、选中空分支与隐式读取碰撞。
- A6-COMMON-009 · A7-COMMON-003 / A7-COMMON-005 / A7-COMMON-009 — Shared type, distinct occurrences. Relate commit, unwind, relocation and traversal. Mutate an in-bounds reused index. / 类型共享，实例独立。关联提交、回退、搬迁及遍历，构造界内索引复用反例。
- A7-COMMON-004 / A7-COMMON-010 / A7-COMMON-011 · A8-COMMON-002 / A8-COMMON-005 — Prove each target's combined peak, narrow-index feasibility, lifetime and projection. Challenge simultaneous copies and observer exhaustion. / 逐目标证明合计峰值、窄索引可兑现性、生命期和投影。检查副本并存及展示额度耗尽。

The [2,448 rows](../../profiles/nas/value-storage-v8.csv) check structural accounting only. No Rust, allocator or wheel evidence. / 2,448 行仅核对结构计量。尚无 Rust、分配器或 wheel 证据。

<a id="detail-cases"></a>
## Event table · 事件表 · #43 / #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Design](../../runtime/rust-runtime.md#detail-layout) · [设计](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#detail-layout) · [Proof](../formal-verification.md#detail-proof) · [义务](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#detail-proof) · [Counts / 计量](../../profiles/nas/detail-storage-v8.csv)

- A6-COMMON-003 / A6-COMMON-006 / A6-COMMON-009 — Swap PFCP parents, compact an ignored 7D ordinal or reuse a selector across instances. / 交换 PFCP 父项、压掉被忽略的 7D 物理序号或跨实例复用选择依据。
- A7-COMMON-003 / A7-COMMON-004 / A7-COMMON-005 / A7-COMMON-009 / A7-COMMON-010 / A7-COMMON-011 — Reject crossing intervals and stale references. Cut capture at the close patch and at simultaneous core failure. / 拒绝交叉区间和失效引用。在回填关闭及核心同时失败处切断采集。
- A8-COMMON-002 / A8-COMMON-005 / A8-COMMON-004 — Expose a hidden nibble through hex or bridge the NGAP fragment gap. Compare installed projections against independent observations. / 通过十六进制列泄露隐藏半字节或拼入 NGAP 分片间隙。按独立观察核对安装包投影。

<a id="lifetime-cases"></a>
## Runtime lifetime · 运行时生命期 · #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Design](../../runtime/rust-runtime.md#lifetime) · [设计](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#lifetime) · [Proof](../formal-verification.md#lifetime-proof) · [义务](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#lifetime-proof) · [Schedules / 调度](../../profiles/nas/runtime-lifetime-v8.csv)

- A6-COMMON-004 / A6-COMMON-006 / A7-COMMON-005 — Move the first charge without changing totals. Deny a child reservation, fail settlement or recover after reread. Check first failure, peaks and cleanup. / 保持总量但移动首次扣费。拒付子预留、结算失败或重读后恢复。检查首错、峰值与清理。
- A7-COMMON-004 / A7-COMMON-009 / A7-COMMON-010 / A7-COMMON-011 — Overlap two plan generations and live exports. Compare exact physical fit with one byte short. Charge aliases once and moving blocks twice during overlap. / 两版计划与未释放导出共存。比较刚好满足与少一字节。别名计一次，搬移重叠时新旧块各计一次。
- A8-COMMON-002 / A8-COMMON-005 — In the deferred one-shot study retain a view after rendering, fail PB export and mutate a later send object. Verify promised release, visibility and input stability on each target. / 一次性渲染后仍持有视图，令 PB 导出失败并修改后续发送对象。逐平台核验释放承诺、可见性与输入稳定性。

<a id="dump-release-cases"></a>
## Dump retirement · 逐位转储记录释放 · #43 / #44

**TO PROVE / 待证** · [Design](../../runtime/rust-runtime.md#dump-release) · [设计](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#dump-release) · [Plan](../formal-verification.md#dump-release-proof) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#dump-release-proof) · [Scopes](../../profiles/nas/nas-schema-mapping.md#dump-release-cost) · [计量](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#dump-release-cost)

| Existing obligations / 既有义务 | Required evidence / 所需证据 |
|---|---|
| A5-COMMON-004 · A6-COMMON-002 · A6-COMMON-003 · A6-COMMON-004 | Per-binding ownership, order and release fences including fixed bits and selected alternatives. / 逐绑定核验归属、顺序和释放边界，含固定位与选支。 |
| A7-COMMON-001 · A7-COMMON-003 · A7-COMMON-005 · A7-COMMON-006 | Restore the row partition, ancestor edits, continued identity and width state with charges intact. / 恢复行划分、祖先修改、续接身份及列宽状态，保留计费。 |
| A7-COMMON-004 · A7-COMMON-010 · A7-COMMON-011 | Bound both pools, undo versions, private growth, reverse moves and ownership overlap. / 界定两池、撤销版本、私有扩容、逆向移动和所有者重叠。 |
| A8-COMMON-002 · A8-COMMON-005 | Compare aligned bytes, protected observations, exact limit status and atomic publication. / 比较对齐正文、受保护观察、精确限额状态及原子发布。 |

Static scenario evidence only. No route is admitted by these counts. / 仅有静态情景证据，不据此批准任何路径。

<a id="last-reader-cases"></a>
## Reader lifetimes · 读者生命期 · #43 / #44

**TO PROVE / 待证** · [Design](../../runtime/rust-runtime.md#last-reader) · [设计](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#last-reader) · [Plan](../formal-verification.md#last-reader-proof) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#last-reader-proof) · [Intervals](../../profiles/nas/nas-schema-mapping.md#last-reader-cost) · [区间](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#last-reader-cost)

| Existing obligations / 既有义务 | Evidence required / 所需证据 |
|---|---|
| A5-COMMON-004 · A6-COMMON-002 · A6-COMMON-003 · A6-COMMON-004 | Cover all readers and restoration edges per use site, choose before consumption. / 逐使用点覆盖所有读者及恢复边，消费前选择路径。 |
| A7-COMMON-001 · A7-COMMON-003 · A7-COMMON-005 · A7-COMMON-006 | Distinguishing suffixes for pending guards, order and ancestor edits, preserve paid work. / 对待决守卫、顺序和祖先修改构造区分后缀，保留已付工作。 |
| A7-COMMON-004 · A7-COMMON-010 · A7-COMMON-011 | Check live-set coverage separately from packing, charge actual overlapping storage. / 分别检查存活集覆盖及装槽，按实际重叠存储计费。 |
| A8-COMMON-002 · A8-COMMON-005 | Compare disclosed output, statuses, ownership and atomic delivery at release boundaries. / 在释放边界比较获准输出、状态、所有权和原子交付。 |

Two schedules × 2,448 probes × three interval sets check arithmetic only. / 两种调度 × 2,448 个探针 × 三组区间仅核对算术。

<a id="single-view-cases"></a>
## Single document · 单份文档 · #43 / #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Request](../../runtime/rust-runtime.md#single-view) · [请求](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#single-view) · [Plan](../formal-verification.md#single-view-proof) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#single-view-proof) · [NAS](../../profiles/nas/nas-schema-mapping.md#single-view-cost) · [计量](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#single-view-cost)

| Existing obligations / 既有义务 | Required evidence / 所需证据 |
|---|---|
| A5-COMMON-004 · A6-COMMON-002 · A6-COMMON-003 · A6-COMMON-004 | Last reader, authorized order, eligibility and fallback before consumption. / 末个读者、获准顺序、优化资格和消费前的基准路径选择。 |
| A7-COMMON-001 · A7-COMMON-003 · A7-COMMON-005 · A7-COMMON-006 | Simulate logical X, preserve charges and undo pending output at every recovery. / 模拟逻辑 X，保持计费，每处恢复撤销待交付内容。 |
| A7-COMMON-004 · A7-COMMON-010 · A7-COMMON-011 | Bound deferred facts, output growth, cleanup and simultaneous owners per target. / 逐目标界定待决事实、输出增长、清理与共存所有者。 |
| A8-COMMON-002 · A8-COMMON-004 · A8-COMMON-005 | Compare projected results, status and disclosure including late failure and no published prefix. / 对照投影结果、状态和披露，覆盖末尾失败且无前缀发布。 |

Capacity comparisons only. No execution, timing or root eligibility claim. / 仅容量对照，未验证执行、耗时或根准入。

<a id="format-cases"></a>
## Formatted Output · 格式化输出定稿评审 · #43 / #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Documents](../../runtime/rust-runtime.md#format-examples) · [完整文档](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#format-examples) · [Plan](../formal-verification.md#format-proof) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#format-proof)

| Obligations / 义务 | Mutation and acceptance criterion / 变异与验收判据 |
|---|---|
| A6-COMMON-009 · A7-COMMON-003 · A8-COMMON-005 | [Dump 2.0](../../runtime/rust-runtime.md#dump-layout) must retain group [1] and the two NGAP length owners even with equal bit coverage. / [转储 2.0](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#dump-layout) 即使位覆盖相同也须保持第 [1] 组身份及 NGAP 两层长度归属。 |
| A7-COMMON-005 · A7-COMMON-010 · A8-COMMON-002 | Compare output limits one byte below and at 592, 1194 and 925 bytes. Include continuation context, redaction before the first row and indentation costs. / 对 592、1194、925 字节分别核对少一字节及恰好足够，覆盖续行上下文、首行前遮蔽和缩进开销。 |
| A6-COMMON-006 · A6-COMMON-009 · A7-COMMON-003 | Swap PFCP parents, count an enclosing V twice or shift the NGAP origin twice. Reject each inconsistent map. / 交换 PFCP 父项、重复计外层 V 或两次平移 NGAP 原点。逐项拒绝错误映射。 |
| A7-COMMON-005 · A7-COMMON-006 | Substitute resume bit 96 for fault 84, publish a rolled-back value or change core refusal on capture exhaustion. Detect all three. / 以恢复位 96 替代首错 84、发布回退值或在采集耗尽时改变核心拒付。三项均须检出。 |
| A7-COMMON-004 · A7-COMMON-010 · A8-COMMON-002 | Vary protected bits, length and marker count. Compare public bytes, statuses and failure thresholds. Deny unsafe view classes uniformly. / 改变保护位、长度与标记数。比较公开字节、状态和失败阈值。不安全的视图类别统一拒绝。 |
| A8-COMMON-003 · A8-COMMON-004 · A8-COMMON-005 | Check 15 documents across installed versions, unsupported-version refusal, duplicate JSON keys and stale cache permissions. / 在安装版本间核对 15 份文档、不支持版本的拒绝、JSON 重复键与失效缓存权限。 |

[Ignored item](../../runtime/rust-runtime.md#ignored-occurrence) · A6-COMMON-009 / A7-COMMON-006 / A8-COMMON-005. Keep ordinal 1 out of the effective list. Check its committed framing once per authorized detail projection and remove it on enclosing rollback. Keep the [NAS raw-bit fixture](../../runtime/rust-runtime.md#format-nas) outside protocol acceptance.

Static fixture checks only. Runtime, installed-package and two-run proofs remain open. / 只有样例静态核对。运行时、安装包与双运行证明仍待完成。

<a id="descriptor-cases"></a>
## Protobuf · 工件与转换 · #13 / #14 / #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Reader](../../repository/repository-architecture.md#descriptor-review) · [读取](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/repository/repository-architecture.zh-CN.md#descriptor-review) · [Plan](../formal-verification.md#descriptor-proof) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#descriptor-proof) · [NAS](../../profiles/nas/nas-schema-mapping.md#descriptor-cases) · [计量](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#descriptor-cases)

| Existing obligations / 既有义务 | Evidence and rejection / 证据与拒绝 |
|---|---|
| A5-COMMON-002 · A5-COMMON-003 · A5-COMMON-004 | Source → generated closure → independent raw and typed checks. Detect dropped options, ambient imports and order loss. / 源到生成闭包再至独立原始与类型核对。检出选项丢失、环境补导入与顺序丢失。 |
| A5-COMMON-001 · A6-COMMON-001 · A6-COMMON-002 · A6-COMMON-003 · A7-COMMON-008 | Reject before publication or trace plans back after dropping the pool. / 发布前拒绝，或在释放反射池后从计划反查。 |
| A6-COMMON-004 · A7-COMMON-005 · A7-COMMON-009 · A7-COMMON-010 · A7-COMMON-011 | Compare first refusal, reload overlap, transfer temporaries and capture isolation. / 对照首拒、换版重叠、转换暂存和采集隔离。 |
| A8-COMMON-001 · A8-COMMON-002 · A8-COMMON-003 · A8-COMMON-005 · A8-COMMON-004 | Independent class, stub, wheel and SKILL Python evidence for the same revision. / 同一修订的类、存根、Wheel 与 SKILL Python 各自举证。 |

**#53 / #54 · bounded carrier evidence.** [Candidate and counts](../../profiles/nas/nas-schema-mapping.md#editions-presence) · [comparison](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944169367) · [historical A4 scope](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944169343). A4-COMMON-007 and A4-NAS-008 through A4-NAS-010 retain their original identities. Check 638 and the further 53 separately. A5-COMMON-002/003/004 require effective-feature, ordered-option and rejection evidence. A6-COMMON-004, A7-COMMON-005/008 and A8-COMMON-001/005 remain open for the priced plan, real reader and adapter. Reader, host and wheel gates remain open.

<a id="binding-cases"></a>
## Python and Rust · Python 与 Rust · #13 / #43 / #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Binding](../../repository/repository-architecture.md#python-rust-binding) · [绑定](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/repository/repository-architecture.zh-CN.md#python-rust-binding) · [Plan](../formal-verification.md#binding-proof) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#binding-proof) · [NAS](../../profiles/nas/nas-schema-mapping.md#binding-cases) · [案例](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#binding-cases)

| Existing obligations / 既有义务 | Required evidence / 所需证据 |
|---|---|
| A4-COMMON-007 · A5-COMMON-001 · A5-COMMON-004 · A8-COMMON-001 | Manifest, class and entry agree. Vary presence, selection and H. Reject incompatible bindings. / 清单、类与入口相符。变化存在、选支与 H。拒绝不相容绑定。 |
| A7-COMMON-004 · A7-COMMON-009 · A8-COMMON-002 | Interleave generations and calls across detach. Keep old children valid without mutable sharing. / 跨脱离区间交错版本与调用。旧子项仍有效，无可变共享。 |
| A7-COMMON-005 · A7-COMMON-010 · A7-COMMON-011 · A8-COMMON-002 | Compare failure prefixes, reservations, backing overlap, copy and release traces by target. / 按目标对照失败前缀、预留、后备重叠、复制与释放轨迹。 |
| A8-COMMON-003 · A8-COMMON-005 · A8-COMMON-004 | Installed type identity and requests, SKILL Python declaration target, separate optional Schema location. Record each verdict independently. / 安装后的类型身份与请求、SKILL Python 声明落点及可选 Schema 原文位置分别裁决。 |
| A7-COMMON-005 · A8-COMMON-002 · A8-COMMON-005 | Hold wire roles fixed while checking display markers, protection and status independently. / 固定线缆角色，独立检查展示标记、保护与状态。 |

<a id="public-api-cases"></a>
## Public API · 公共接口 · #9 / #43 / #44

**PROPOSED · TO PROVE / 提案 · 待证** · [API](../../runtime/rust-runtime.md#public-api) · [接口](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#public-api) · [Plan](../formal-verification.md#public-api-proof) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#public-api-proof)

| Existing obligations / 既有义务 | Acceptance probe / 验收用例 |
|---|---|
| A4-COMMON-007 · A8-COMMON-001 · A8-COMMON-005 | Compare the editable projection and direct Checked input using the [16 cells](../../profiles/nas/nas-schema-mapping.md#public-api-cases). Reject a missing entry discriminator. / 按[16 格](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#public-api-cases)分别检查编辑投影和直接带断言输入。拒绝缺少必需入口判据的请求。 |
| A4-COMMON-007 · A8-COMMON-001 · A8-COMMON-005 | [Staging cases](../../profiles/nas/nas-schema-mapping.md#import-order-cases). Detect loss of an inactive submitted zero independently in X and H. Compare fresh typed and PB inputs with empty H. |
| A5-COMMON-004 · A8-COMMON-002 · A8-COMMON-005 | [Typed-only](../../runtime/rust-runtime.md#typed-send). Distinguish an impossible binding at Load, a closed input shape error, a wrong entry at use and a scheduled core rejection. |
| A3-COMMON-011 · A6-COMMON-004 · A7-COMMON-005 · A8-COMMON-002 | Deny the earlier core action before a stale length comparison. Inject failure after commit but before delivery. Do not substitute either error. / 过期长度比较前先拒付核心动作。另在提交后交付前注入故障。两种错误均不得被替换。 |
| A7-COMMON-004 · A7-COMMON-009 · A7-COMMON-010 · A8-COMMON-002 | Hold an old child across reload. Mutate a detached PB and release callers in reverse order. Check immutable backing, isolation and last-owner release. / 换版时保留旧子项。改动独立 PB，逆序释放调用方引用。核对不可变后备、隔离与末个所有者释放。 |
| A7-COMMON-005 · A8-COMMON-004 · A8-COMMON-005 | Compare 3 capture requests × 5 views at document limits. Check core invariance, approved disclosure and retry without parsing. / 对比 3 种采集请求 × 5 种视图在文档限额处的结果。核对核心不变、获准披露及无重解析的重试。 |
| A8-COMMON-003 · A8-COMMON-004 | Verify the installed module, generated class, stubs and descriptor revision. A same-name class with an incompatible binding must fail. / 核对已安装模块、生成类、存根及描述符修订。同名但绑定不相容的类须失败。 |

<a id="constructor-cases"></a>
## Runtime responsibilities · #9 and #43

**PROPOSED · NOT_IMPLEMENTED · TO PROVE.** [Operation and witness for each C1–C11 use](../../runtime/rust-runtime.md#constructor-review) · [Proof method](../formal-verification.md#constructor-proof) · [A3 dependencies by source ID](../../architecture/grammar-coverage.md#support). These tests refine the claims below. Their status and legacy scope are unchanged.

- **A5-COMMON-001 through 006 and A7-COMMON-008.** Keep the source path and rejected stage for a failed Load. Run A-F3 in both declaration orders and test an unresolved required dependency in an unselected but reachable arm. Reject before replacing the current generation.
- **A6-COMMON-001 through 009.** Join each source ID, incoming edge and operation to its IR use, emitted action or justified elimination. Drop the use identity at a shared call, double-charge C5 or charge a removed C7. Compare source provenance and first refusal even when final bytes agree.
- **A7-COMMON-001 through 011.** Compare the two independent packet directions, R1–R3, C8 scope restoration and the C9/C10 extent controls. Retain per-call marks on concurrent generations. For #31 attach exact crate, symbol, build, target, assumptions, method and observed trace to the applicable claim once available. Proposed operation names carry no source-refinement evidence.
- **A8-COMMON-001 through 005.** Use the [public cases](#public-api-cases) and [format cases](#format-cases) on each supported installation. Test the [initial view scope](../../runtime/rust-runtime.md#view-scope) separately from the deferred single-document alternative. Detect a stale permission, an unrequested version substitution and any forced change of snapshot type.

**#57 review delta · PROPOSED / TO PROVE.** These [execution controls](../formal-verification.md#refinement-controls) and [projection controls](../formal-verification.md#projection-controls) refine existing obligations. No evidence grade changes.

| Existing claims | Distinguishing control |
|---|---|
| A5-COMMON-004 · A6-COMMON-008 · A7-COMMON-008 | Separate unresolvable entry ambiguity at Load from missing required input before inverse lookup. |
| A3-COMMON-003 · A6-COMMON-004 · A6-COMMON-009 · A7-COMMON-003 | Change the frame origin on the same edge. Split an atomic group without changing successful bytes. Compare acquisition and refusal. |
| A3-COMMON-010 · A7-COMMON-005 · A7-COMMON-010 · A7-COMMON-011 | Distinguish denial, verified and unverifiable delegate failures, and later ancestor rollback. Price logical work and live owners separately. |
| A7-COMMON-009 · A8-COMMON-002 · A8-COMMON-005 | Check all five views in each capture state. Export failure must preserve the second dump. Revoke before handing off a private error or a no-text result. |

<a id="batch-b-cases"></a>
**#10 B review · PROPOSED / TO PROVE.** Apply the [targeted controls](../formal-verification.md#batch-b-controls) under the exact approved revisions. Finding labels index review work only. Keep original dependencies and evidence grades.

| Finding | Existing primary obligations | Failure to detect |
|---|---|---|
| B-F1 | A6-COMMON-004 · A7-COMMON-005 · A7-COMMON-008 | A batched scan changes the paid prefix or emission repeats an inverse |
| B-F2 | A4-COMMON-010 · A7-COMMON-010 · A7-COMMON-011 · A8-COMMON-002 | An uncovered required call, retained owner omitted or private status released |
| B-F3 | A5-COMMON-002 · A5-COMMON-004 · A8-COMMON-001 · A8-COMMON-003 · A8-COMMON-004 | Trial reader or different wheel substituted for claimed installation |
| B-F4 and B-F5 | A6-COMMON-004 · A7-COMMON-005 · A8-COMMON-002 · A8-COMMON-005 | Ambiguous class, phase, code or offset, or a second core call |
| B-F6 | A7-COMMON-003 · A7-COMMON-009 · A8-COMMON-002 | Observable delegate effect escapes before successful delivery |

<a id="rust-binding"></a>
## Rust binding examples · #31 / #59 batch 00

Read with the [T8 source method](../formal-verification.md#rust-source), [constructor review](../../runtime/rust-runtime.md#constructor-review) and [independent vectors](../../repository/directory-ownership.md#vector-v1). These are prospective bindings to existing claims. All Rust items below are design names in jiesheng-core. Actual source commit, symbol, harness, proof and run are **absent**. The [design revision](https://github.com/odango-chan/jiesheng-codec/commit/eb844ace93828a60fc0056adf5e7bd30dcb2baea) cannot fill any of those slots. No primary status changes.

| Requirement and existing premise | Claim to bind and intended item | First independent check and method |
|---|---|---|
| T2 checked scalar and shared ownership, T3 composition. [WIRE cases](../../architecture/wire-primitives-design.md) and RV-01 | A6-COMMON-006/007 → A7-COMMON-001/002/004/005. `wire::scalar`, `wire::claim`, `error::freeze` | Apply the [entry controls](../formal-verification.md#lean-transfer) and [model exclusions](../formal-verification.md#model-admission). Prove checked read, masked update and rejection preservation on the extracted bodies. Enumerate every octet for the 3+5 split. Independently send (5,18) to B2. WIRE-013 rejects 8 with ValueOutOfRange and no write. At the RV-01 root expect InvalidStructuredValue at bit 0. |
| [§6.3](../../language/semantic-contracts.md#fault-contract) and [§7](../../language/semantic-contracts.md#charge-contract), F08 / FV-AUD-006, T0 prefix preservation → T8 under [cost revision 1](../../runtime/rust-runtime.md#cost-one), B-F1 and B-F4 | A3-COMMON-011/012 and A6-COMMON-004 → A7-COMMON-004/005/010. `budget::precharge`, `layout::restore` | T4 supplies only the rule being charged when applicable. Prove [ordered atomic denial](../formal-verification.md#event-simulation) and paid-prefix preservation. Bound-check simultaneous deficits and ancestor undo. Test exact, one less and zero at each new prefix maximum. Prove target storage bounds separately. |
| T1 admission and T0 preservation, [A-F3 and source order](../../language/compilation-design.md#source-rejection) | A5-COMMON-001–006 and A6-COMMON-001–004/008/009 → A7-COMMON-008/009. `descriptor::extract`, `contract::resolve`, `load::admit`, `plan::build` | Compare raw spans and typed order against an independent inventory. Swap equal-count M/O, reorder SEND, test truncation separately and deny the Nth byte at index N−1 with scan limit N−1 for N positive. With limit N and other funds ample, allow the original A-F3 source check. Test first failure and old-generation survival. Prove reader steps and both lowering relations before claiming Load. |
| T3–T6, [Packet](../../architecture/grammar-coverage.md#packet), R2 and C10 | A6-COMMON-004–009 → A7-COMMON-001–006/009. For C10 also apply A3-COMMON-010 and A7-COMMON-010/011 for storage and target feasibility. `rules::select`, `layout::repeat`, `profile::delegate`, `budget::settle` | Prove induction over active frames and conditional delegate settlement. Bound-check refusal before beta at bit 24 and the [7/8-step handoff](../../repository/directory-ownership.md#delegate-scenario) with independently bound replies. Compare physical peaks separately. Test Packet receive and send separately, including four physical entries and two retained. External delegate internals remain assumed. |
| T5 and T6 under one policy, then T7 only where its premises hold | A4 scoped witness → A7-COMMON-003/007/010/011 → A8-COMMON-001–005. Load and execution entry points, then private binding and installed wheel | Start with AuthenticationReject and AuthenticationRequest. Test preservation of absent versus explicit zero, ignored suffix versus retransmission and failed delivery. Prove per-direction adequacy and resource feasibility separately. ABI, wheel and cross-generation stress initially have test and review evidence only. |

For each item attach the full premise IDs, historical source revision, use, mode, excluded states, binding manifest, theorem type and assumptions, actual symbol and source SHA, vector digest, command, run and result or minimized counterexample. Expand ranges per affected use. Trace from a changed callee back to every dependent claim and package. Keep F01–F08 on their original evidence, including the Go boundary. FV-AUD-003, FV-AUD-008 and FV-AUD-010 still need concrete evidence.

Use #31 evidence labels alongside the original status. Record PROOF_PLANNED, TESTED, FUZZED, SANITIZED, MODEL_CHECKED, BOUNDED_CHECKED, MECHANIZED_MODEL_PROOF, IMPLEMENTATION_REFINEMENT_PROVED and CI_VERIFIED separately with scope. Record NOT_PROVEN, BLOCKED or REVISED with cause. Never infer a stronger label from a successful run or count these examples as new claims.

<a id="freeze-cases"></a>
## Architecture review · 总体架构评审 · #44

**PROPOSED · TO PROVE / 提案 · 待证** · [Plan](../formal-verification.md#freeze-proof) · [方案](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#freeze-proof) · [Cases](../../profiles/nas/nas-schema-mapping.md#freeze-witness) · [反例](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#freeze-witness)

| Existing obligations / 既有义务 | Mutation and expected observation / 变异与预期观察 |
|---|---|
| A0-COMMON-001 · A1-COMMON-001 · A2-COMMON-003 · A4-COMMON-005 | Remove the same clause from both maps. Independent root review must expose it. / 两表同删一条，独立根评审仍须检出。 |
| A3-COMMON-009 · A6-COMMON-009 · A7-COMMON-006 | Swap 7D/01 and 78 bounds or undo the first seen marker after local ignore. Detect zero-length drift and duplicate resurrection. / 对调 7D/01 和 78 的界或局部忽略后撤销首项标记，检出零长语义变化及重复项复活。 |
| A3-COMMON-017 · A6-COMMON-006 · A7-COMMON-006 | Filter AOB or AB first. Detect both inversions with capture off. / 先过滤 AOB 或 AB，关闭采集仍检出两向反转。 |
| A3-COMMON-011 · A3-COMMON-012 · A6-COMMON-004 · A7-COMMON-005 | P03 and joint deficits. Compare fault, bit, dimension and paid prefix before rollback. / P03 和同时不足，回退前核对错误、位、维度和已付前缀。 |
| A5-COMMON-001 · A5-COMMON-004 · A7-COMMON-008 · A7-COMMON-009 | Change an import or reduce warm limits. Recheck admission. Reject without replacing the live plan. / 更换导入或收紧热加载限额，重验准入，拒绝不替换现有计划。 |
| A6-COMMON-001 · A6-COMMON-002 · A6-COMMON-007 · A6-COMMON-009 | Swap shared LV and TLV uses or change branch after measurement. Detect broken source links and withhold bytes. / 调换共享 LV 与 TLV 使用点或测量后换支，检出来源断裂且不交付字节。 |
| A4-COMMON-007 · A8-COMMON-001 · A8-COMMON-005 | Collapse EMPTY, selected empty message or unset choice. Reject the lossy binding. / 合并 EMPTY、选中空消息或未选择，拒绝有损绑定。 |
| A7-COMMON-004 · A7-COMMON-010 · A8-COMMON-002 · A8-COMMON-004 | Fail a view or PB export after core commit. Keep the original snapshot valid, expose no partial object and release only unreferenced owners. / 核心提交后令视图或 PB 导出失败，保持原快照有效，不暴露残缺对象，只释放无引用所有者。 |

<a id="output-cases"></a>
## Runtime views · 运行时视图 · #9 / #43

**PROPOSED · TO PROVE / 提案 · 待证** · [Contract](../../runtime/rust-runtime.md#runtime-flow) · [合同](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/rust-runtime.zh-CN.md#runtime-flow) · [Method](../formal-verification.md#output-proof) · [方法](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#output-proof)

Apply these scoped cases to the existing rows. Preserve prior evidence and dependencies. No Rust symbols, build or installed artifact bound yet. / 以下用例附加到现有条目，保留原证据与依赖。尚未绑定 Rust 符号、构建或安装工件。

| Claims / 命题 | Scope and falsifier / 范围与反例 |
|---|---|
| A4-COMMON-007 → A8-COMMON-001 | Check the same promised distinctions in the proposed mapping and actual PB adapter. Collapse absent and present-empty, or change a selected empty branch. / 对约定映射和实际 PB 适配器检查相同区分。合并缺失与已选空列表，或改动空分支。 |
| A6-COMMON-003 · A6-COMMON-006 · A6-COMMON-009 | Check use, owner, recovery and range provenance after sharing and inlining. Swap repeated parents without changing their type. / 共享与内联后核对使用点、所有者、恢复和区间来源。同类型重复项互换父级。 |
| A7-COMMON-003 · A7-COMMON-004 · A7-COMMON-005 · A7-COMMON-009 · A7-COMMON-010 · A7-COMMON-011 | Prove capture erasure and termination for all supported allowances. Bound retained storage. Challenge rollback, starvation and cross-call reuse. / 对所有支持额度证明采集消去与终止，限制留存存储。挑战回滚、资源挤占和跨调用复用。 |
| A8-COMMON-002 · A8-COMMON-005 → A8-COMMON-004 | Compare approved projections on each delivered build under the existing platform prerequisites. Challenge stale snapshots, masking and false completeness. / 沿用平台前提，逐交付构建核对约定投影。检查过期快照、遮蔽泄露和虚报完整。 |

## Joint author edition · 联合作者稿

[Rebuild](../../profiles/nas/nas-schema-mapping.md#joint-nas) · [重建](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md#joint-nas) · [Expansion](../../language/semantic-contracts.md#expansion-domain) · [展开](../../../archive/zh-CN/design/schema/semantic-contracts.zh-CN.md#expansion-domain)

- A2-COMMON-004 / A5-COMMON-001 · Fix v8 bindings and absence. Reconstruct the meaning under each owner. Reject an M+O collision even when protoc accepts it. Finite descriptor evidence only. / 固定 v8 绑定和缺席，按宿主还原意义。即使 protoc 接受也拒绝 M+O 冲突。仅有有限描述符证据。
- A3-COMMON-001 / A4-NAS-001 / A4-COMMON-008 · Recheck SEND as a local exit, each changed domain independently and every restricted alternative. Equal length does not authorize a different identity. Actual instance conformance remains open. / 复查局部退出 SEND，各变化域和受限分支独立核对。等长不授权另一身份。实际实例符合性待查。
- A6-COMMON-003 / A7-COMMON-011 / A8-COMMON-004 · Compare traces before optimizing away defaults or indexing tests. Keep first unpaid event, scope and all caller observations. Generated classes alone leave these obligations open. / 消除缺省或索引测试前比较轨迹。保持首个拒付、作用域和所有调用方观察。仅有生成类不能关闭这些义务。

- A4-COMMON-008 / A5-COMMON-001 / A6-COMMON-003 / A8-COMMON-004 · Review delta from 5b69e58. Verify each root closure separately. Preserve the zero equivalence class only for ImplicitAssertion. Check strict UTF-8 octets, selected failure sites and ComponentsTest ordinals at each cut. These checks leave proof and production behavior open. / 自 5b69e58 的复核修订。逐根验证闭包。仅对 ImplicitAssertion 保持零等价类。每次截断均核验严格 UTF-8 八位组、选定失败位置及 ComponentsTest 序号。证明和生产行为仍待核对。

## #6 · RC1 applicability / RC1 适用性

[Matrix](../../architecture/grammar-coverage.md#support) · [矩阵](../../../archive/zh-CN/design/generic-codec/grammar-coverage.zh-CN.md#support) · [A2–A8](../../language/language-implementation-proof.md) · [影响](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/schema/language-implementation-proof.zh-CN.md)

- A2-COMMON-001…004 and A5-COMMON-001…006 apply to the pinned RC1 vocabulary. Earlier option fixtures establish only unchanged observations. Recheck defaults, group order, table resolution, aliases and absence. / 固定 RC1 词汇后，旧选项实验仅支持未变观察。重查默认、组顺序、表解析、别名与缺席。
- A3-COMMON-001…018 retain their guards. Instantiate 003–010, 014–017 with ordered ownership, exit checks and physical rank. Revisit 011–012 and A6-COMMON-001…009 for changed rejection or charge prefixes. The four-bit short read, malformed first alias and extra lookup still distinguish schedules. / 保留原前提。按有序归属、退出检查和物理序位实例化，拒绝或计费前缀变化须复核。四位短读、首别名畸形和额外查表仍可区分调度。
- A4-COMMON-006 requires joint coverage. A4-NAS, A7 and A8 stay open at the original scope. No new primary claim, reassignment, transfer of proof or change to T/F, Lean assumptions, counterexamples or failures. / 联合覆盖仍待核验。实例、实现和交付维持原范围。无新主号、改派、证明迁移或历史证据变更。

<a id="review-cuts"></a>

**#10 · OPEN / 待证** · [Cuts](../formal-verification.md#review-cuts) · [切点](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/verification/formal/formal-verification.zh-CN.md#review-cuts) · [Witnesses](../../architecture/grammar-coverage.md#review-cuts) · [见证](../../../archive/zh-CN/design/generic-codec/grammar-coverage.zh-CN.md#review-cuts)

- A-F1 · A3-COMMON-005, A3-COMMON-012, A3-COMMON-016, A3-COMMON-017, A6-COMMON-004, A6-COMMON-008. Separate inverse evidence from child checks. / 区分逆查证据与子项检查。
- A-F2 · A3-COMMON-006, A3-COMMON-009, A3-COMMON-015, A6-COMMON-001, A6-COMMON-002, A6-COMMON-004. Preserve directional extent and assertion order. / 保持双向跨度与断言顺序。
- A-F3 · A5-COMMON-001, A5-COMMON-003, A5-COMMON-004. Preserve option evidence and first rejection stage before pruning. / 裁剪前保留选项证据及首个拒绝阶段。

**R1–R3 · OPEN / 待证** · [Obligations](../../language/language-implementation-proof.md#rc1-recheck) · [义务](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/schema/language-implementation-proof.zh-CN.md#rc1-recheck) · [Controls](../../architecture/grammar-coverage.md#rc1-regressions) · [反例](../../../archive/zh-CN/design/generic-codec/grammar-coverage.zh-CN.md#rc1-regressions)

- R1 · A2-COMMON-001, A3-COMMON-005, A6-COMMON-001. Recheck A5-COMMON-003 for retained key presence, singleton inverse and receive-only exclusion. / 复查保留键存在性、单值逆映射与仅接收排除。
- R2 · A3-COMMON-012, A3-COMMON-016, A6-COMMON-004, A6-COMMON-008. Compare original row prefixes with specialized lookup at every budget cut in both directions. / 双向逐预算截点核对原行前缀与特化查询。
- R3 · A3-COMMON-006, A3-COMMON-008, A5-COMMON-006, A6-COMMON-005, A6-COMMON-007. Check cross-item windows, bounded handoff and failure at both owners. / 核验跨项窗口、受界移交及两类所有者的失败路径。

<a id="assurance-map"></a>
## A0–A8 · Current propositions / 当前命题

Under [#35](../reviews/PROOF-OUTLINE-2026-12-30.md), each row is one quantified claim. Apply it to **every** attached case with its original guards, direction, parameters, observations, negatives and witnesses. A merge takes their conjunction. A split assigns each projection to its own row, retaining joint compatibility at the original use. Search either column of the source index for the inverse. Keep retired IDs reserved. Section labels A0–A8 refer to the plan, numeric semantic clauses to Contracts. #33 evidence is pinned to [8cccdf15](https://github.com/odango-chan/jiesheng-codec/tree/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs). NAS §§6.1–6.2 refer to the [mapping](../../profiles/nas/nas-schema-mapping.md).

按[定稿](../../../archive/zh-CN/verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md)逐命题编号。每行全称量化到下表关联的**每个**来源用例，沿用原前提、方向、参数、观察、反例和见证。合并取合取，拆分按列示性质分担，并在原使用点核验联合相容性。按主号反查全部来源，停用号不复用。A0–A8 指方案，数学节号指合同。NAS §§6.1–6.2 见[映射](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md)。

**Status by row / 逐行状态** · A0 HUMAN evidence only. A1–A6 OPEN, A7–A8 DEFERRED. NAS 008–010 at A4 and candidate rewrites remain UNDECIDED. Restricted basis separation is conditional, outside the freeze criterion. Every historical result keeps its original status **only in its original scope**. For reuse prove the premise and observation bridge, including version, options, trust, resource model and failure domain. No automatic transfer. Dependencies are direct lemma inputs, with applicable use-site premises inherited from the source. The aggregate NAS row also needs every adopted candidate and any additional in-scope use.

A0 仅人工记录。A1–A6 待证，A7–A8 后置。A4 的 NAS 008–010 和候选改写仍待裁决。限定接口下的区分性不作冻结门槛。历史状态只在原范围有效。复用须证明前提与观察对应，含版本、选项、信任、资源模型及失败域。下表列直接引理依赖，另继承原使用点前提。NAS 汇总还须包含所有采用的候选及其他范围内位置。

| Primary / 主号 | Required property / 待证性质 | Uses / 依赖 | Origin / 依据 |
|---|---|---|---|
| A0-COMMON-001 | Provenance, independent decisions and trust register / 人工出处、独立裁决与信任记录 | — | FV-AUD-010 |
| A0-NAS-001 | Root editions, closure and exclusions reviewed / 根版本、闭包与排除复核 | — | #35/A0 |
| A1-COMMON-001 | Responsibility coverage and trigger witnesses or exclusions / 责任覆盖与触发见证或排除 | A0-COMMON-001 | #35/A1 |
| A1-COMMON-002 | Joint satisfiability of active rules / 生效规则联合可满足 | A1-COMMON-001 | #35/A1 |
| A1-COMMON-003 | Uniform realizability under information constraints / 信息约束下统一可实现 | A1-COMMON-002 | #35/A1 |
| A1-NAS-001 | NAS direction and exception model passes A1 / NAS收发及例外规格通过A1 | A0-NAS-001 · A1-COMMON-003 | §A1 |
| A2-COMMON-001 | Unique typed interpretation including defaults and overrides / 类型、默认及覆盖唯一解释 | — | §A2 |
| A2-COMMON-002 | All legal author combinations admit faithful spellings / 全部合法作者组合有保真写法 | A2-COMMON-001 | #35/A2 |
| A2-COMMON-003 | Lexical names, typed paths and dependency resolution / 词法名、类型路径及依赖解析 | — | §A2 |
| A2-COMMON-004 | Abbreviation expansion preserves full declarations / 简写展开保持完整声明 | A2-COMMON-001 · A2-COMMON-003 | #34 |
| A3-COMMON-001 | Constructor lifting and root composition / 构造提升与根组合 | A3-COMMON-002 · A3-COMMON-003 · A3-COMMON-004 · A3-COMMON-005 · A3-COMMON-006 · A3-COMMON-007 · A3-COMMON-008 · A3-COMMON-009 · A3-COMMON-010 · A3-COMMON-011 · A3-COMMON-012 · A3-COMMON-017 · A3-COMMON-014 | T3 |
| A3-COMMON-002 | Primitive value, cursor and checked arithmetic / 原语值、游标与受检算术 | A2-COMMON-001 | T2 |
| A3-COMMON-003 | Shared mask ownership and frame isolation / 共享掩码归属及帧隔离 | A3-COMMON-002 | F03 |
| A3-COMMON-004 | Sequence, nesting and continuation handoff / 顺序、嵌套与后继交接 | A3-COMMON-003 | T3 |
| A3-COMMON-005 | Typed dispatch, inverse and unique consumer / 类型分派、逆选择及唯一消费 | A2-COMMON-003 | T4 |
| A3-COMMON-006 | Length, guarded subregions and measured extent / 长度、受保护子区与计量 | A3-COMMON-002 | F02 |
| A3-COMMON-007 | Presence, scope and fact availability / 存在、作用域与事实可用 | A2-COMMON-003 | F04 |
| A3-COMMON-008 | Repeat count, progress and physical termination / 重复计数、进展与物理终止 | A3-COMMON-006 | F05 |
| A3-COMMON-009 | Effective projection and bounded recovery / 有效投影及有界恢复 | A3-COMMON-008 | T5 |
| A3-COMMON-010 | Delegated and opaque frame contract / 委托与不透明区合同 | A3-COMMON-006 | §A3 |
| A3-COMMON-011 | First failure and transaction rollback / 首错与事务回退 | A3-COMMON-003 | F08 |
| A3-COMMON-012 | Prefix accounting and well-founded work / 前缀计费与工作量良基性 | A3-COMMON-002 | FV-AUD-006 |
| A3-COMMON-013 | Conditional round trips on compatible projections / 相容投影条件往返 | A3-COMMON-001 | T7 |
| A3-COMMON-014 | Causal dependency scheduling and unique decisions / 因果依赖调度及唯一决策 | A3-COMMON-007 · A3-COMMON-005 | T4 |
| A3-COMMON-015 | Joint size bounds and attainable extrema / 联合大小界及极值可达 | A3-COMMON-008 · A3-COMMON-006 | §A3 |
| A3-COMMON-016 | Object membership and executable lookup correspondence / 对象成员与可执行查询对应 | A3-COMMON-005 | REL |
| A3-COMMON-017 | Ordered checks and bounded match aggregation / 有序检查与有界匹配汇总 | A3-COMMON-007 | RV |
| A3-COMMON-018 | Restricted basis separation conditional on interfaces / 限定接口下的构造区分 | A3-COMMON-001 | IR-P6 |
| A4-COMMON-001 | Faithful total representation and observation projection / 表示及观察投影保真 | A1-COMMON-001 · A2-COMMON-001 | §5.5 |
| A4-COMMON-002 | Reverse coverage of all exposed requests / 公开请求反向覆盖 | A4-COMMON-001 | §5.5 |
| A4-COMMON-003 | Exhaustive obligation generation and residuals / 义务生成覆盖及剩余项 | A1-COMMON-001 · A3-COMMON-001 · A3-COMMON-014 | §A4 |
| A4-COMMON-004 | Sound local decomposition under shared hypotheses / 共享假设下局部分解可靠 | A3-COMMON-001 | §A4 |
| A4-COMMON-005 | Certified root reconstruction for all inputs / 全输入根命题重建 | A4-COMMON-003 · A4-COMMON-004 · A4-COMMON-002 · A1-COMMON-003 · A4-COMMON-010 · A4-COMMON-011 | §A4 |
| A4-COMMON-006 | Relative expressiveness by one concrete witness / 固定范围下的单一表达见证 | A4-COMMON-005 · A2-COMMON-002 | #35/A4 |
| A4-COMMON-007 | Public value isomorphism modulo agreed observations / 公开值按约定观察同构 | A4-COMMON-001 | §A8 |
| A4-COMMON-008 | Explicit difference domains for profile revisions / Profile修订的差异域 | A1-COMMON-001 · A4-COMMON-001 | #34 |
| A4-COMMON-009 | Historical evidence transfer requires premise simulation / 旧证据迁移须模拟前提 | A0-COMMON-001 | FV-AUD-008 |
| A4-COMMON-010 | Sufficient source budgets exist under fixed commitments / 固定承诺下存在充足源预算 | A3-COMMON-012 · A4-COMMON-001 · A1-COMMON-003 | §A4 |
| A4-COMMON-011 | Root entry and exact derivation bridge / 根入口与完整推导对应 | A3-COMMON-001 · A4-COMMON-001 | §A4 |
| A4-NAS-001 | Joint pinned NAS witness across entries / 固定NAS跨入口联合见证 | A1-NAS-001 · A4-COMMON-005 · A4-NAS-002 · A4-NAS-003 · A4-NAS-004 · A4-NAS-005 · A4-NAS-006 · A4-NAS-007 · A4-NAS-011 · A4-NAS-012 · A4-NAS-013 · A4-NAS-014 · A4-NAS-015 · A4-NAS-016 | #7 |
| A4-NAS-002 | Duplicate, unknown and recovery dispositions / 重复、未知及恢复处置 | A1-NAS-001 · A3-COMMON-009 | #28/R01 |
| A4-NAS-003 | QoS count and tail correspondence / QoS计数和尾部对应 | A1-NAS-001 · A3-COMMON-008 | #28/R04 |
| A4-NAS-004 | QoS transmit measurement and restrictions / QoS发送计量及限制 | A1-NAS-001 · A3-COMMON-006 | #28/R04 |
| A4-NAS-005 | QoS receive partition and sibling isolation / QoS接收划分及同级隔离 | A1-NAS-001 · A3-COMMON-004 | #28/R04 |
| A4-NAS-006 | Procedure evidence and excluded state boundary / 过程证据与排除状态边界 | A1-NAS-001 · A3-COMMON-007 | U1 |
| A4-NAS-007 | ABBA directional framing / ABBA方向外框 | A1-NAS-001 · A3-COMMON-006 | #33 |
| A4-NAS-008 | Joint recovery of 367 candidates / 367项联合恢复 | A4-COMMON-007 · A3-COMMON-014 | NAS§6.1 |
| A4-NAS-009 | Additional 14 derivations under shared constraints / 额外14项共同约束下的推导 | A4-NAS-008 | NAS§6.2 |
| A4-NAS-010 | Distinguish 638 scalar presence pairs by context / 按上下文区分638对存在态 | A4-COMMON-007 · A1-NAS-001 | NAS§6.2 |
| A4-NAS-011 | Capacity and list domains per use / 按使用点核验容量和列表域 | A1-NAS-001 · A3-COMMON-015 | U1 |
| A4-NAS-012 | Selector, direction and reserved value binding / 选择、方向及保留值绑定 | A1-NAS-001 · A3-COMMON-005 | #28 |
| A4-NAS-013 | Path-sensitive presence and procedure projection / 路径存在及过程投影 | A1-NAS-001 · A3-COMMON-007 | #28 |
| A4-NAS-014 | Registry coverage, readiness and metadata / 注册表覆盖、就绪与元数据 | A1-NAS-001 · A2-COMMON-001 | #28 |
| A4-NAS-015 | Extent units and wrapping at each use / 各位置长度单位与外框 | A1-NAS-001 · A3-COMMON-006 | U1 |
| A4-NAS-016 | Directional admissibility and normalization / 收发准入与规范化 | A1-NAS-001 · A3-COMMON-007 | U1 |
| A5-COMMON-001 | Exhaustive exclusive admission with atomic rejection / 准入穷尽排他与拒绝原子性 | A5-COMMON-003 · A5-COMMON-004 · A5-COMMON-006 | T1 |
| A5-COMMON-002 | Descriptor generation preserves source and imports / 工件生成保持源及导入 | A2-COMMON-001 | §2.6 |
| A5-COMMON-003 | Actual extraction preserves observable options / 实际提取保持可见选项 | A2-COMMON-001 | §2.6 |
| A5-COMMON-004 | Support closure, references and static rejection / 能力闭包、引用及静态拒绝 | A2-COMMON-003 | T1 |
| A5-COMMON-005 | Count binding and unit checks / 计数绑定及单位检查 | A2-COMMON-003 | #28/R04 |
| A5-COMMON-006 | Admission establishes every static composition premise / 准入推出全部静态组合前提 | A5-COMMON-004 · A3-COMMON-001 | §A5 |
| A6-COMMON-001 | Source to IR full equivalence / 源到IR完整等价 | A2-COMMON-001 · A3-COMMON-001 | T0 |
| A6-COMMON-002 | IR to every published plan full equivalence / IR到每份发布计划完整等价 | A6-COMMON-001 · A5-COMMON-001 · A6-COMMON-004 | T0 |
| A6-COMMON-003 | Optimization preserves all paths and provenance / 优化保持全部路径及出处 | A6-COMMON-002 | T0 |
| A6-COMMON-004 | Observable charge prefixes preserved / 可观察计费前缀保持 | A3-COMMON-012 | T0 |
| A6-COMMON-005 | Count loop and tail specialization faithful / 计数循环及尾部特化保真 | A5-COMMON-005 · A3-COMMON-008 | T0 |
| A6-COMMON-006 | Decode trace simulation including recovery / 接收轨迹模拟含恢复 | A6-COMMON-002 | T0 |
| A6-COMMON-007 | Encode measurement and emission simulation / 发送计量与写出模拟 | A6-COMMON-002 | T0 |
| A6-COMMON-008 | Lookup specialization preserves bindings / 索引特化保持绑定 | A6-COMMON-002 · A3-COMMON-016 | T0 |
| A6-COMMON-009 | Sharing preserves occurrence identity and exits / 共享保留出现身份与出口 | A6-COMMON-002 | T0 |
| A7-COMMON-001 | Per-input policy decoding with required rejection / 固定策略逐输入解码及拒绝 | A6-COMMON-002 | T5 |
| A7-COMMON-002 | Per-input policy encoding with required rejection / 固定策略逐输入编码及拒绝 | A6-COMMON-002 | T6 |
| A7-COMMON-003 | Concrete Rust simulates bound strategy / Rust模拟绑定策略 | A7-COMMON-001 · A7-COMMON-002 · A7-COMMON-004 · A7-COMMON-005 · A7-COMMON-006 · A7-COMMON-009 | #31 |
| A7-COMMON-004 | Termination, isolation and memory safety / 终止、隔离与内存安全 | A3-COMMON-012 | #31 |
| A7-COMMON-005 | Error priority, budgets and failure atomicity / 错误优先级、预算与失败原子性 | A3-COMMON-011 · A6-COMMON-004 | #31 |
| A7-COMMON-006 | Runtime loop frames simulate physical iterations / 运行期循环帧模拟物理迭代 | A6-COMMON-005 | #31 |
| A7-COMMON-007 | Execution round trip under compatible policies / 相容策略执行往返 | A7-COMMON-001 · A7-COMMON-002 · A3-COMMON-013 | T7 |
| A7-COMMON-008 | Concrete load refines all admission exits / 具体加载精化准入出口 | A5-COMMON-001 · A6-COMMON-002 | T8 |
| A7-COMMON-009 | Immutable plan, cache and invocation isolation / 不可变计划、缓存与调用隔离 | A7-COMMON-004 | T8 |
| A7-COMMON-010 | Target storage and allocation bounds / 目标存储与分配上界 | A7-COMMON-004 | T8 |
| A7-COMMON-011 | Platform realizes required budget configurations / 平台兑现必需预算配置 | A3-COMMON-012 · A7-COMMON-010 | §16.3 |
| A8-COMMON-001 | Generated PB and adapter preserve choices and presence / 生成类和适配保留选择与存在性 | A4-COMMON-007 | #33 |
| A8-COMMON-002 | Call, early rejection, exception and lifetime fidelity / 调用、预拒绝、异常与生命周期 | A7-COMMON-003 · A7-COMMON-005 | §A8 |
| A8-COMMON-003 | Platform installation binds reviewed artifacts / 平台安装绑定评审工件 | A5-COMMON-002 | §A8 |
| A8-COMMON-004 | Delivered calls meet the matching scoped root / 交付调用满足对应范围根命题 | A4-COMMON-005 · A8-COMMON-001 · A8-COMMON-002 · A8-COMMON-003 · A7-COMMON-004 · A7-COMMON-008 · A8-COMMON-005 · A7-COMMON-011 | §A8 |
| A8-COMMON-005 | Actual entry, request and result implement M and π / 实际入口、请求及结果实现 M 和 π | A8-COMMON-001 · A8-COMMON-002 · A4-COMMON-001 | §A8 |

<a id="chain-audit"></a>
## Source index / 来源索引

**86** propositions. COMMON / NAS by layer A0–A8 / 按层分布为 1/1, 3/1, 4/0, 18/0, 11/16, 6/0, 9/0, 11/0, 5/0. PFCP and NGAP have no assigned instance in this baseline / 本基线无已分配的 PFCP、NGAP 实例。

#32 §§2, 3, 6 below retain T, FV-AUD and F evidence. Old layers at 173f7e2b denote routing only. Old A1.1–6 route respectively to A0–1, A2, A3, A3, A4, A4. The dd13aa14 per-result execution requirement is superseded by per-input adequacy. Keep full compilation equivalence. #33 numeric plan references here and in the historical record use the pre-rewrite baseline.

#32 下文 §§2、3、6 保留 T、FV-AUD、F 证据。173f7e2b 旧层仅为分类，旧 A1.1–6 依次转至 A0–1、A2、A3、A3、A4、A4。dd13aa14 的逐结果执行要求由逐输入履约替代，编译仍须完整等价。此处及历史记录的 #33 旧节号按改写前版本读取。

| Legacy / 旧键 | Current / 现主号 |
|---|---|
| T0 | A6-COMMON-001 · A6-COMMON-002 · A6-COMMON-003 · A6-COMMON-004 · A6-COMMON-005 · A6-COMMON-006 · A6-COMMON-007 · A6-COMMON-008 · A6-COMMON-009 |
| T1 | A5-COMMON-001 · A5-COMMON-002 · A5-COMMON-003 · A5-COMMON-004 · A5-COMMON-005 · A5-COMMON-006 |
| T2 | A3-COMMON-002 · A3-COMMON-003 |
| T3 | A3-COMMON-001 · A3-COMMON-004 · A3-COMMON-006 · A3-COMMON-008 · A3-COMMON-010 |
| T4 | A2-COMMON-001 · A2-COMMON-003 · A3-COMMON-005 · A3-COMMON-007 · A3-COMMON-014 |
| T5 | A3-COMMON-009 · A7-COMMON-001 |
| T6 | A7-COMMON-002 |
| T7 | A3-COMMON-013 · A7-COMMON-007 |
| T8 | A7-COMMON-003 · A7-COMMON-004 · A7-COMMON-005 · A7-COMMON-006 · A7-COMMON-008 · A7-COMMON-009 · A7-COMMON-010 · A7-COMMON-011 |
| F01 | A3-COMMON-002 |
| F02 | A3-COMMON-006 |
| F03 | A3-COMMON-003 |
| F04 | A3-COMMON-005 · A3-COMMON-007 |
| F05 | A2-COMMON-003 · A3-COMMON-004 · A3-COMMON-008 |
| F06 | A6-COMMON-001 · A6-COMMON-002 · A6-COMMON-008 |
| F07 | A3-COMMON-013 · A4-COMMON-001 |
| F08 | A3-COMMON-002 · A3-COMMON-011 · A3-COMMON-012 |
| FV-AUD-001 | A1-COMMON-001 · A3-COMMON-001 · A4-COMMON-005 |
| FV-AUD-002 | A5-COMMON-001 · A6-COMMON-001 · A6-COMMON-002 |
| FV-AUD-003 | A7-COMMON-003 |
| FV-AUD-004 | A2-COMMON-001 · A4-COMMON-001 |
| FV-AUD-005 | A1-COMMON-001 · A3-COMMON-011 · A5-COMMON-001 · A7-COMMON-001 · A7-COMMON-002 |
| FV-AUD-006 | A3-COMMON-012 · A7-COMMON-004 · A7-COMMON-005 |
| FV-AUD-007 | A3-COMMON-001 |
| FV-AUD-008 | A4-COMMON-009 |
| FV-AUD-009 | A4-COMMON-009 · A7-COMMON-003 |
| FV-AUD-010 | A0-COMMON-001 · A4-COMMON-009 |
| A0 | A0-COMMON-001 · A0-NAS-001 |
| A1 | A1-COMMON-001 · A1-COMMON-002 · A1-COMMON-003 · A2-COMMON-001 · A2-COMMON-002 · A3-COMMON-001 · A4-COMMON-006 |
| A2 | A4-COMMON-001 · A4-COMMON-002 · A4-COMMON-005 · A4-NAS-001 |
| A3 | A5-COMMON-001 · A6-COMMON-001 · A6-COMMON-002 |
| A4 | A7-COMMON-003 · A7-COMMON-008 |
| A5 | A8-COMMON-001 · A8-COMMON-002 · A8-COMMON-003 |
| dd13aa14/§16.3 | A7-COMMON-001 · A7-COMMON-002 |
| #33/§2.1 | A4-COMMON-001 · A4-COMMON-002 · A4-COMMON-005 |
| #33/§7.2 | A6-COMMON-004 · A7-COMMON-001 · A7-COMMON-002 · A7-COMMON-003 |
| #33/§7.3 | A4-COMMON-006 · A5-COMMON-001 · A8-COMMON-004 |
| #33/§9.1 | A4-NAS-007 |
| T0-Reject | A5-COMMON-001 · A5-COMMON-004 |
| #33/NAS§6.1 | A4-COMMON-007 · A4-NAS-008 |
| #33/NAS§6.2 | A4-NAS-009 · A4-NAS-010 |
| #33/A1 | A1-COMMON-001 · A1-COMMON-002 · A1-COMMON-003 · A1-NAS-001 |
| #33/A4 | A4-COMMON-003 · A4-COMMON-004 · A4-COMMON-005 · A4-COMMON-006 · A4-COMMON-010 · A4-COMMON-011 |
| #33/A5 | A5-COMMON-006 |
| #33/A7 | A7-COMMON-011 |
| #33/A8 | A8-COMMON-004 · A8-COMMON-005 |

T0-Reject follows T1. For EX-P5 the general length, progress, recovery, round-trip and machine arithmetic cases remain COMMON. Only checking the concrete NAS wrapping uses A4-NAS-015. In each mixed row use COMMON for the quantified lemma and NAS only for binding its parameters to clauses. The origin column gives the motivating source. The index includes all its T/F links and additional affected claims.

T0-Reject 归入 T1。EX-P5 的通用长度、进展、恢复、往返和机器算术仍属 COMMON，只有实例外框核对归 A4-NAS-015。混合行按通用引理与条文参数绑定分工。依据列记录命题来源，索引列出对应 T/F 关系和其他受影响命题。

For the chained review, cite the old key with its revision and the exact line pair below. Keep its full local predicates. A common lemma is instantiated only on applicable paths. For instance, T7 applies only to explicit round-trip claims. Both directional checks still apply without it. Check legacy lemmas individually against definitions and premise strength before reuse. For M–U1 the NI paragraphs and the linked NAS evidence retain the original failed runs, exclusions and assumptions. A proposed spelling remains conditional even when its preservation property is listed.

复核时按原键、修订及下表双语行号引用，保留该处完整局部谓词。通用引理仅在适用路径实例化。例如 T7 仅用于明示的往返主张，其他场合仍须分别证明收发。原引理须逐项比对定义和前提强度才能复用。M–U1 由 NI 原段及关联 NAS 证据保留失败记录、排除与假设。列出保义义务不表示采纳候选写法。

### Lean · Evidence only / 仅历史证据

[Signatures](../inventories/LEAN-THEOREM-INVENTORY.md) · [Matrix](../inventories/THEOREM-ASSUMPTION-MATRIX.md) · [Family review](../inventories/THEOREM-FAMILY-RECONCILIATION.md). Join by module + declaration at nas-codec e87ce8ad. Each number is a **row position** in matrix §3 (1-based, header excluded). Follow all candidate F rows above and the matrix's T column separately. Keep the ten family restrictions, exact binders, 357 allowlisted and 18 other declarations. The three placeholders go only to FV-AUD-001. Go behavior and local CIoT examples cannot establish Rust or full NAS claims.

按模块及声明关联。数字是矩阵 §3 数据行序位，从 1 起，分别经候选 F 和原 T 列查上表。保留十族限制、原前提、357 条名单内与 18 条名单外的区别。三个占位声明只归 FV-AUD-001。Go 行为和 CIoT 局部例子不能证明 Rust 或完整 NAS。

| Candidate / 候选 | n | Matrix rows / 矩阵行 |
|---|---:|---|
| F04 | 45 | 1, 2, 3, 4, 5, 6, 7, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 318, 319, 320, 321, 322, 323, 324, 325, 326, 327, 328, 329, 330, 331, 332, 333, 334, 335, 336, 337, 338 |
| F02 | 12 | 8, 9, 205, 206, 207, 208, 209, 210, 211, 212, 229, 236 |
| F02,F07 | 23 | 10, 11, 12, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123 |
| F02,F08 | 30 | 13, 14, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226, 227, 228 |
| F07 | 17 | 15, 16, 17, 18, 19, 20, 21, 22, 23, 250, 251, 252, 253, 254, 373, 374, 375 |
| F07,F08 | 8 | 24, 25, 244, 245, 246, 247, 248, 249 |
| F06,F07 | 10 | 26, 27, 28, 29, 30, 31, 32, 33, 37, 38 |
| F01,F07 | 6 | 34, 35, 36, 255, 256, 257 |
| F05,F07 | 1 | 39 |
| placeholder | 3 | 40, 41, 42 |
| F06 | 35 | 60, 61, 62, 63, 64, 65, 66, 168, 169, 170, 171, 237, 238, 239, 240, 241, 242, 243, 339, 340, 341, 342, 343, 344, 345, 346, 347, 348, 349, 350, 351, 352, 353, 354, 355 |
| F08,F02 | 9 | 67, 68, 69, 70, 71, 72, 73, 74, 75 |
| F08 | 24 | 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103 |
| F02,F03 | 4 | 88, 89, 90, 91 |
| F04,F07 | 9 | 124, 125, 126, 127, 128, 129, 130, 258, 259 |
| F01 | 37 | 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167 |
| F05 | 32 | 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 356, 357, 358, 359, 360, 361, 362, 363, 364, 365, 366 |
| F02,F04 | 6 | 230, 231, 232, 233, 234, 235 |
| F03 | 20 | 260, 261, 262, 263, 302, 303, 304, 305, 306, 307, 308, 309, 310, 311, 312, 313, 314, 315, 316, 317 |
| F01,F03 | 42 | 264, 265, 266, 267, 268, 269, 270, 271, 272, 273, 274, 275, 276, 277, 278, 279, 280, 281, 282, 283, 284, 285, 286, 287, 288, 289, 290, 291, 292, 293, 294, 295, 296, 297, 298, 299, 300, 301, 367, 368, 369, 370 |
| F01,F08 | 2 | 371, 372 |

### #28 and M–U1 / 专题命题

302/302 keys, 297 spellings. K = 1 single-source retention, M = 217 assignments to shared claims, S = 84 splits. Count a split first. Of the remaining rows, K has a target used by no other source key. All others are M. No feature key is unassigned or retired. The execution replacement above is separate.

302 个来源键全部定位，297 种文本。K 单独保留 1，M 多源合并 217，S 拆分 84。先计拆分。剩下的单主号记录里，只有该键使用这个主号的归 K，其他归 M。无未归属或停用的专题键。旧执行要求的替代另计。

**Reading a row.** Look up the pinned line in the indicated revision and language. For a heading follow the named item through its paragraph, with the enclosing assumptions. “Whole” assigns the entire original predicate to the sole target. For splits, item j in the last column assigns that clause to target j, left to right. The phrases index the original clauses, including their negative cases. Apply the original guard, scope, status and test witnesses to every projection. Conjoin them on one shared instance. Any unlisted side condition remains a joint obligation of the row. To reuse evidence, show that the target instances imply the original predicate under its original assumptions. If this fails or is unknown, keep the old obligation open. Counts measure routing only.

**怎样查一行。** 按版本和语种打开固定行号。若指向标题，读到该编号对应的完整段落，并带上共同假设。“全文”把原谓词全部交给唯一主号。拆分时，末列第 j 项对应左起第 j 个主号。短语用来定位原分句，反例也随原文保留。每个分句沿用原守卫、范围、状态和测试见证，必须在同一实例上合取。未单列的附加条件仍由整行共同承担。复用证据前，要在旧前提下证明各主号的对应实例合起来能推出原谓词。推不出或尚未核实时，旧义务继续开放。统计只说明去向。

For example, SP-05 inherits measurement via T3 → A3-COMMON-006 even if the selected key round-trips. For QC-P6 instantiate T8 at **each** injected fault. The four clauses share the same path, budget and failed event. A correct loop counter cannot discharge rollback. PT and Placement remain conditional. The two OC families are keyed by section.

例如，SP-05 即使能用逆键往返，仍须经 T3 → A3-COMMON-006 独立计量长度。QC-P6 要在**每个**注入故障点实例化 T8，四个分句共用路径、预算和失败事件。循环计数正确仍须另查回退。PT、Placement 保持原条件，两组 OC 按章节区分。

Source lines / 来源行号 · §12 = [#28 EN](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md) / [中文](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.zh-CN.md) · NI = [U1 EN](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md) / [中文](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.zh-CN.md)

| Revision section + ID / 来源键 | EN / 中文 | K/M/S | Primary IDs / 主号 | Clause → owner (in order) / 分句按主号顺序对应 |
|---|---|---|---|---|
| §12.1 RV-01 | 147 / 146 | S | A7-COMMON-003 · A3-COMMON-002 | 1. implementation vs bit formula/实现对照位公式 · 2. independent bit law and mask/独立位公式与掩码 |
| §12.1 RV-02 | 148 / 147 | M | A7-COMMON-005 | whole/全文 |
| §12.1 RV-03 | 149 / 148 | M | A3-COMMON-007 | whole/全文 |
| §12.1 RV-04 | 150 / 149 | M | A3-COMMON-017 | whole/全文 |
| §12.1 RV-05 | 151 / 150 | M | A3-COMMON-008 | whole/全文 |
| §12.1 RV-06 | 152 / 151 | M | A3-COMMON-005 | whole/全文 |
| §12.1 RV-07 | 153 / 152 | S | A6-COMMON-001 · A6-COMMON-002 | 1. source to IR per use/逐使用点源到IR · 2. bound node including unsupported exits/绑定节点含不支持出口 |
| §12.2 RX-P1 | 177 / 176 | M | A6-COMMON-008 | whole/全文 |
| §12.2 RX-P2 | 178 / 177 | M | A3-COMMON-008 | whole/全文 |
| §12.2 RX-P3 | 179 / 178 | M | A3-COMMON-009 | whole/全文 |
| §12.2 RX-P4 | 180 / 179 | S | A4-NAS-002 · A3-COMMON-009 | 1. excess disposition/超额处置 · 2. unchanged prefix and paid skip/前缀不变与付费跳过 |
| §12.2 RX-P5 | 181 / 180 | S | A4-NAS-016 · A3-COMMON-013 | 1. transmit policy and excess rejection/发送策略与超额拒绝 · 2. canonical projection only/只比较规范投影 |
| §12.2 RX-P6 | 182 / 181 | M | A7-COMMON-003 | whole/全文 |
| §12.3 SP-01 | 194 / 193 | S | A5-COMMON-004 · A6-COMMON-008 | 1. conflict rejection/冲突拒绝 · 2. keyed dispatch equality through IR/按键核对源、IR与特化 |
| §12.3 SP-02 | 195 / 194 | M | A3-COMMON-003 | shared ownership and single advance/共享归属与单次推进 |
| §12.3 SP-03 | 196 / 195 | S | A3-COMMON-014 · A3-COMMON-006 · A3-COMMON-004 | 1. decide before L/先决策再读L · 2. prove bounds before arithmetic/先判界再计算 · 3. stationary list handoff with fewer phases/换列表时位置不动且阶段递减 |
| §12.3 SP-04 | 197 / 196 | M | A3-COMMON-009 | DecSpec including skipped facts and offsets/含跳过事实与偏移的接收规格 |
| §12.3 SP-05 | 198 / 197 | S | A3-COMMON-005 · A3-COMMON-013 · A3-COMMON-006 | 1. inverse or canonical key selects target/逆键或规范键选中目标 · 2. re-encode canonical projection only/重编码只比规范投影 · 3. independently measure L against EncSpec/按发送规格独立计量L |
| §12.3 SP-06 | 199 / 198 | S | A7-COMMON-003 · A7-COMMON-005 · A7-COMMON-009 | 1. checkpoint simulation/检查点模拟 · 2. inject before charge, consumption and commit, roll back without refund/计费、消费和提交前注入失败并回退不退费 · 3. opposite bindings isolated/相反绑定隔离 |
| §12.3.1 REL-P1 | 221 / 220 | M | A3-COMMON-016 | whole/全文 |
| §12.3.1 REL-P2 | 222 / 221 | M | A6-COMMON-008 | whole/全文 |
| §12.3.1 REL-P3 | 223 / 222 | M | A3-COMMON-014 | whole/全文 |
| §12.3.1 REL-P4 | 224 / 223 | M | A3-COMMON-005 | whole/全文 |
| §12.3.1 REL-P5 | 225 / 224 | M | A3-COMMON-005 | whole/全文 |
| §12.3.1 REL-P6 | 226 / 225 | M | A7-COMMON-003 | whole/全文 |
| §12.4 QC-P1 | 238 / 237 | S | A4-NAS-003 · A5-COMMON-005 · A6-COMMON-005 · A6-COMMON-001 | 1. count and tail vs clauses/计数和尾部对条文 · 2. admission by direction/分方向准入 · 3. loop and tail specialization/循环与尾部特化 · 4. source to IR by key/按键核对源与IR |
| §12.4 QC-P2 | 239 / 238 | S | A3-COMMON-003 · A3-COMMON-008 · A4-NAS-013 | 1. disjoint masks/掩码互斥 · 2. count equation and domain/计数等式与取值域 · 3. absent vs selected empty/缺席与选中空列表 |
| §12.4 QC-P3 | 240 / 239 | M | A3-COMMON-008 | zero exit, reserve suffix, both progress measures/零项出口、预留后缀及两种进展度量 |
| §12.4 QC-P4 | 241 / 240 | S | A4-NAS-005 · A3-COMMON-004 · A3-COMMON-008 | 1. unique parse both ways/解析唯一且合法分解不误拒 · 2. exact suffix and sibling isolation/后缀交接与同级隔离 · 3. iteration reserves/各轮预留 |
| §12.4 QC-P5 | 242 / 241 | S | A4-NAS-004 · A3-COMMON-006 · A3-COMMON-013 | 1. direction and presence before narrowing/窄化前核方向与存在 · 2. measure equals write/计量等于实写 · 3. common domain and spare bits/共同域和规范备用位 |
| §12.4 QC-P6 | 243 / 242 | S | A7-COMMON-006 · A7-COMMON-003 · A7-COMMON-004 · A7-COMMON-005 | 1. path, parent bound, borrowing, physical count, charges and staged output/路径、父界、借用、物理计数、计费及暂存 · 2. T8 inject before reserve, item read, tail and commit/预留、读项、尾部和提交前注入失败 · 3. T8 sibling isolation/同级隔离 · 4. T8 no partial publication, preserve offset and paid charges/无部分发布、保留偏移和已扣费用 |
| §12.5 FM-P1 | 255 / 254 | M | A6-COMMON-001 | whole/全文 |
| §12.5 FM-P2 | 256 / 255 | M | A3-COMMON-007 | whole/全文 |
| §12.5 FM-P3 | 257 / 256 | M | A3-COMMON-017 | whole/全文 |
| §12.5 FM-P4 | 258 / 257 | S | A4-NAS-013 · A3-COMMON-009 · A3-COMMON-017 | 1. per-instance presence/逐实例存在 · 2. keep, skip, fail with original index/保留、跳过、失败及原序号 · 3. aggregate checks/聚合检查 |
| §12.5 FM-P5 | 259 / 258 | S | A4-NAS-016 · A3-COMMON-017 · A3-COMMON-013 | 1. transmit restrictions/发送限制 · 2. rate checks and single contribution/速率检查和单次计入 · 3. common domain/共同域 |
| §12.5 FM-P6 | 260 / 259 | M | A7-COMMON-003 | whole/全文 |
| §12.5 FM-P7 | 271 / 270 | M | A4-NAS-006 | whole/全文 |
| §12.5 FM-P8 | 273 / 272 | M | A6-COMMON-001 | whole/全文 |
| §12.6 SU-P1 | 287 / 286 | M | A5-COMMON-001 | whole/全文 |
| §12.6 SU-P2 | 288 / 287 | M | A3-COMMON-005 | whole/全文 |
| §12.6 SU-P3 | 289 / 288 | M | A3-COMMON-008 | whole/全文 |
| §12.6 SU-P4 | 290 / 289 | M | A4-COMMON-008 | whole/全文 |
| §12.6 SU-P5 | 291 / 290 | M | A7-COMMON-003 | whole/全文 |
| §12.6 SU-P6 | 292 / 291 | S | A4-COMMON-008 · A6-COMMON-003 · A5-COMMON-001 · A6-COMMON-004 | 1. common scope/共同范围 · 2. pair unchanged steps/未变步骤配对 · 3. admission across versions/跨版准入 · 4. compare costs separately/成本另查 |
| §12.7 VB-P1 | 306 / 305 | M | A6-COMMON-001 | whole/全文 |
| §12.7 VB-P2 | 307 / 306 | M | A3-COMMON-006 | whole/全文 |
| §12.7 VB-P3 | 308 / 307 | M | A8-COMMON-001 | whole/全文 |
| §12.7 VB-P4 | 309 / 308 | M | A8-COMMON-001 | whole/全文 |
| §12.7 VB-P5 | 310 / 309 | S | A4-COMMON-007 · A3-COMMON-013 | 1. writable normalized values and retained evidence/规范可写值与保留证据 · 2. no history inverse/不反推历史 |
| §12.7 VB-P6 | 311 / 310 | M | A7-COMMON-003 | whole/全文 |
| §12.8 ER-P1 | 323 / 322 | S | A5-COMMON-004 · A6-COMMON-001 · A6-COMMON-004 · A5-COMMON-001 | 1. disjoint classification/互斥分类 · 2. identity and permitted outcomes/身份和许可结果 · 3. charge prefixes/计费前缀 · 4. atomic Load publication/原子加载发布 |
| §12.8 ER-P2 | 324 / 323 | M | A3-COMMON-012 | whole/全文 |
| §12.8 ER-P3 | 325 / 324 | M | A3-COMMON-011 | whole/全文 |
| §12.8 ER-P4 | 326 / 325 | M | A3-COMMON-011 | whole/全文 |
| §12.8 ER-P5 | 327 / 326 | M | A3-COMMON-012 | whole/全文 |
| §12.8 ER-P6 | 328 / 327 | M | A7-COMMON-005 | whole/全文 |
| §12.9 RA-P1 | 341 / 340 | M | A4-NAS-014 | whole/全文 |
| §12.9 RA-P2 | 342 / 341 | M | A2-COMMON-004 | whole/全文 |
| §12.9 RA-P3 | 343 / 342 | M | A6-COMMON-008 | whole/全文 |
| §12.9 RA-P4 | 344 / 343 | S | A6-COMMON-005 · A6-COMMON-001 | 1. count, length and tail actions/计数长度与尾动作 · 2. order and region through IR/顺序与区域传至IR |
| §12.9 RA-P5 | 345 / 344 | M | A4-NAS-014 | whole/全文 |
| §12.9 RA-P6 | 346 / 345 | S | A6-COMMON-006 · A6-COMMON-007 · A7-COMMON-005 | 1. DecSpec by budget/逐预算接收 · 2. EncSpec by budget/逐预算发送 · 3. first failure, rollback and publication/首错、回退与发布 |
| §12.10 LC-P1 | 359 / 358 | M | A6-COMMON-001 | whole/全文 |
| §12.10 LC-P2 | 360 / 359 | M | A3-COMMON-003 | whole/全文 |
| §12.10 LC-P3 | 361 / 360 | M | A3-COMMON-006 | whole/全文 |
| §12.10 LC-P4 | 362 / 361 | S | A4-NAS-011 · A3-COMMON-008 | 1. per-operation bounds/逐操作界 · 2. physical count vs send count/物理计数与发送计数 |
| §12.10 LC-P5 | 363 / 362 | M | A6-COMMON-004 | whole/全文 |
| §12.11 CS-P1 | 376 / 375 | M | A5-COMMON-004 | whole/全文 |
| §12.11 CS-P2 | 377 / 376 | M | A3-COMMON-004 | whole/全文 |
| §12.11 CS-P3 | 378 / 377 | M | A3-COMMON-008 | whole/全文 |
| §12.11 CS-P4 | 379 / 378 | M | A4-NAS-012 | whole/全文 |
| §12.11 CS-P5 | 380 / 379 | M | A7-COMMON-003 | whole/全文 |
| §12.12 LB-P1 | 391 / 390 | S | A5-COMMON-004 · A5-COMMON-005 · A6-COMMON-005 | 1. ownership by branch/分支归属 · 2. units and operand availability/单位及操作数可用 · 3. carrier-specific lowering/按载体降级 |
| §12.12 LB-P2 | 392 / 391 | M | A3-COMMON-006 | whole/全文 |
| §12.12 LB-P3 | 393 / 392 | M | A3-COMMON-008 | whole/全文 |
| §12.12 LB-P4 | 394 / 393 | S | A4-NAS-012 · A3-COMMON-005 · A3-COMMON-013 | 1. directional aliases/方向及别名 · 2. unique send row/发送行唯一 · 3. compatible projection/相容投影 |
| §12.12 LB-P5 | 395 / 394 | S | A6-COMMON-006 · A6-COMMON-007 · A7-COMMON-005 | 1. decode at thresholds/阈值接收 · 2. encode at thresholds/阈值发送 · 3. first failure and rollback/首错与回退 |
| §12.13 PT-P1 | 414 / 413 | M | A5-COMMON-004 | whole/全文 |
| §12.13 PT-P2 | 415 / 414 | M | A3-COMMON-003 | whole/全文 |
| §12.13 PT-P3 | 416 / 415 | M | A4-NAS-016 | whole/全文 |
| §12.13 PT-P4 | 417 / 416 | S | A4-NAS-002 · A3-COMMON-009 | 1. depth-specific disposition/按深度处置 · 2. bounded truncation and isolation/截断受界与隔离 |
| §12.13 PT-P5 | 418 / 417 | M | A7-COMMON-003 | whole/全文 |
| §12.14 OC-P1 | 459 / 458 | M | A5-COMMON-004 | whole/全文 |
| §12.14 OC-P2 | 460 / 459 | M | A3-COMMON-003 | whole/全文 |
| §12.14 OC-P3 | 461 / 460 | S | A6-COMMON-006 · A6-COMMON-007 | 1. read diagnostics and first fault/接收诊断与首错 · 2. write diagnostics and first fault/发送诊断与首错 |
| §12.14 OC-P4 | 462 / 461 | M | A6-COMMON-004 | whole/全文 |
| §12.14 OC-P5 | 463 / 462 | M | A3-COMMON-011 | whole/全文 |
| §12.15 MC-P1 | 480 / 479 | M | A3-COMMON-001 | whole/全文 |
| §12.15 MC-P2 | 481 / 480 | S | A3-COMMON-002 · A3-COMMON-010 | 1. safe subtraction and byte equality/安全减法与字节相等 · 2. retention and replay limits/保留与回放限制 |
| §12.15 MC-P3 | 482 / 481 | M | A3-COMMON-016 | whole/全文 |
| §12.15 MC-P4 | 483 / 482 | M | A3-COMMON-010 | whole/全文 |
| §12.15 MC-P5 | 484 / 483 | M | A3-COMMON-001 | whole/全文 |
| §12.16 IR-P1 | 499 / 498 | M | A5-COMMON-004 | whole/全文 |
| §12.16 IR-P2 | 500 / 499 | M | A3-COMMON-007 | whole/全文 |
| §12.16 IR-P3 | 501 / 500 | M | A3-COMMON-006 | whole/全文 |
| §12.16 IR-P4 | 502 / 501 | M | A3-COMMON-017 | whole/全文 |
| §12.16 IR-P5 | 503 / 502 | M | A3-COMMON-001 | whole/全文 |
| §12.16 IR-P6 | 504 / 503 | K | A3-COMMON-018 | restricted interface separation or simulation/受限接口区分或模拟 |
| §12.17 CL-P1 | 519 / 518 | M | A5-COMMON-004 | whole/全文 |
| §12.17 CL-P2 | 520 / 519 | M | A3-COMMON-006 | whole/全文 |
| §12.17 CL-P3 | 521 / 520 | M | A3-COMMON-017 | whole/全文 |
| §12.17 CL-P4 | 522 / 521 | M | A3-COMMON-008 | whole/全文 |
| §12.17 CL-P5 | 523 / 522 | M | A3-COMMON-001 | whole/全文 |
| §12.17 CL-P6 | 524 / 523 | M | A6-COMMON-003 | whole/全文 |
| §12.18 QM-P1 | 539 / 538 | M | A5-COMMON-004 | whole/全文 |
| §12.18 QM-P2 | 540 / 539 | M | A2-COMMON-004 | whole/全文 |
| §12.18 QM-P3 | 541 / 540 | M | A3-COMMON-005 | whole/全文 |
| §12.18 QM-P4 | 542 / 541 | M | A6-COMMON-004 | whole/全文 |
| §12.18 QM-P5 | 543 / 542 | M | A6-COMMON-009 | whole/全文 |
| §12.19 BR-P1 | 556 / 555 | M | A6-COMMON-001 | whole/全文 |
| §12.19 BR-P2 | 557 / 556 | M | A6-COMMON-003 | whole/全文 |
| §12.19 BR-P3 | 558 / 557 | M | A6-COMMON-004 | whole/全文 |
| §12.19 BR-P4 | 559 / 558 | M | A6-COMMON-009 | whole/全文 |
| §12.19 BR-P5 | 560 / 559 | S | A4-COMMON-008 · A6-COMMON-004 | 1. observed cross-version domain/跨版观察范围 · 2. prefixes including exhaustion/含耗尽的计费前缀 |
| §12.20 PS-P1 | 573 / 572 | M | A6-COMMON-009 | whole/全文 |
| §12.20 PS-P2 | 574 / 573 | M | A6-COMMON-003 | whole/全文 |
| §12.20 PS-P3 | 575 / 574 | M | A6-COMMON-003 | whole/全文 |
| §12.20 PS-P4 | 576 / 575 | M | A6-COMMON-004 | whole/全文 |
| §12.20 PS-P5 | 577 / 576 | M | A6-COMMON-003 | whole/全文 |
| §12.20 PS-P6 | 578 / 577 | M | A7-COMMON-010 | whole/全文 |
| §12.21 ST-P1 | 591 / 590 | M | A6-COMMON-002 | whole/全文 |
| §12.21 ST-P2 | 592 / 591 | M | A6-COMMON-008 | whole/全文 |
| §12.21 ST-P3 | 593 / 592 | M | A6-COMMON-009 | whole/全文 |
| §12.21 ST-P4 | 594 / 593 | M | A6-COMMON-003 | whole/全文 |
| §12.21 ST-P5 | 595 / 594 | M | A7-COMMON-009 | whole/全文 |
| §12.21 ST-P6 | 596 / 595 | M | A7-COMMON-010 | whole/全文 |
| §12.22 RP-P1 | 607 / 606 | S | A5-COMMON-004 · A6-COMMON-001 | 1. dependency closure and rejection/依赖闭包及拒绝 · 2. metadata cannot supply operands/元数据不得提供操作数 |
| §12.22 RP-P2 | 608 / 607 | M | A6-COMMON-003 | whole/全文 |
| §12.22 RP-P3 | 609 / 608 | M | A3-COMMON-005 | whole/全文 |
| §12.22 RP-P4 | 610 / 609 | M | A3-COMMON-014 | whole/全文 |
| §12.22 RP-P5 | 611 / 610 | M | A6-COMMON-006 | whole/全文 |
| §12.22 RP-P6 | 612 / 611 | M | A6-COMMON-004 | whole/全文 |
| §12.23 AV-P1 | 623 / 622 | S | A2-COMMON-003 · A5-COMMON-004 | 1. unique typed producers/唯一类型化来源 · 2. frame binding per use/按使用点绑定帧 |
| §12.23 AV-P2 | 624 / 623 | M | A3-COMMON-007 | whole/全文 |
| §12.23 AV-P3 | 625 / 624 | M | A3-COMMON-007 | whole/全文 |
| §12.23 AV-P4 | 626 / 625 | M | A3-COMMON-014 | whole/全文 |
| §12.23 AV-P5 | 627 / 626 | M | A3-COMMON-014 | whole/全文 |
| §12.23 AV-P6 | 628 / 627 | S | A6-COMMON-009 · A6-COMMON-004 | 1. instance and invalidation/实例与失效 · 2. retained charges on all exits/各出口保留费用 |
| §12.24 DC-P1 | 639 / 638 | M | A5-COMMON-004 | whole/全文 |
| §12.24 DC-P2 | 640 / 639 | M | A5-COMMON-004 | whole/全文 |
| §12.24 DC-P3 | 641 / 640 | M | A3-COMMON-014 | whole/全文 |
| §12.24 DC-P4 | 642 / 641 | M | A3-COMMON-014 | whole/全文 |
| §12.24 DC-P5 | 643 / 642 | M | A3-COMMON-012 | whole/全文 |
| §12.24 DC-P6 | 644 / 643 | M | A4-COMMON-008 | whole/全文 |
| §12.25 PRS-P1 | 655 / 654 | S | A0-NAS-001 · A4-NAS-013 | 1. clause and occurrence/条文与位置 · 2. ancestor activation/祖先守卫 |
| §12.25 PRS-P2 | 656 / 655 | S | A4-NAS-013 · A3-COMMON-007 | 1. directional exclusions/按方向排除 · 2. guard feasibility with siblings/同级守卫联合可行 |
| §12.25 PRS-P3 | 657 / 656 | M | A3-COMMON-009 | whole/全文 |
| §12.25 PRS-P4 | 658 / 657 | M | A4-NAS-006 | whole/全文 |
| §12.25 PRS-P5 | 659 / 658 | S | A4-COMMON-008 · A4-NAS-002 · A3-COMMON-013 | 1. directional differences/方向差异 · 2. recovery outcomes and consumption/恢复结果与消耗 · 3. compatible inverse only/仅相容域往返 |
| §12.25 PRS-P6 | 660 / 659 | M | A6-COMMON-003 | whole/全文 |
| §12.26 JS-P1 | 671 / 670 | M | A6-COMMON-001 | whole/全文 |
| §12.26 JS-P2 | 672 / 671 | M | A3-COMMON-005 | whole/全文 |
| §12.26 JS-P3 | 673 / 672 | M | A3-COMMON-015 | whole/全文 |
| §12.26 JS-P4 | 674 / 673 | S | A4-NAS-013 · A3-COMMON-015 | 1. active vs forbidden/激活与禁止 · 2. attainability and minimal conflict/可达性及极小冲突 |
| §12.26 JS-P5 | 675 / 674 | M | A4-COMMON-008 | whole/全文 |
| §12.26 JS-P6 | 676 / 675 | S | A6-COMMON-006 · A6-COMMON-007 | 1. receive fallback and suffix mutation/接收回退和吞后缀变异 · 2. transmit at each budget cut/逐预算截点发送 |
| §12.27 EX-P1 | 689 / 688 | M | A6-COMMON-001 | wrapper width vs value length before narrowing/窄化前核对外框宽度与值长 |
| §12.27 EX-P2 | 690 / 689 | M | A3-COMMON-015 | sound upper bounds and witnessed exact set/可靠上界与精确集见证 |
| §12.27 EX-P3 | 691 / 690 | M | A3-COMMON-008 | count conversion and joint suffix bound/计数转换和共同后缀界 |
| §12.27 EX-P4 | 692 / 691 | M | A3-COMMON-014 | same decision, charge, exit and return for compatible suffixes/相容后缀的决策、扣费、出口和返回一致 |
| §12.27 EX-P5 | 693 / 692 | S | A4-NAS-015 · A3-COMMON-006 · A3-COMMON-008 · A3-COMMON-013 · A7-COMMON-003 · A3-COMMON-009 | 1. units at NAS site only/仅NAS使用点的单位 · 2. generic bounded read and measure equals write/通用受界读取与计量等于实写 · 3. count or space decreases/计数或余量递减 · 4. common domain only/仅共同域 · 5. machine arithmetic transfer pending/机器算术迁移待证 · 6. ignore then parse sibling/忽略后解析同级 |
| §12.27 EX-P6 | 694 / 693 | S | A5-COMMON-004 · A6-COMMON-003 · A6-COMMON-004 | 1. authorization before allocation/先授权再分配 · 2. generated vs explicit guards/生成与显式守卫 · 3. every cut and commit/各截点与提交 |
| §12.28 RB-P1 | 707 / 706 | M | A2-COMMON-004 | whole/全文 |
| §12.28 RB-P2 | 708 / 707 | M | A6-COMMON-001 | whole/全文 |
| §12.28 RB-P3 | 709 / 708 | M | A6-COMMON-006 | whole/全文 |
| §12.28 RB-P4 | 710 / 709 | M | A6-COMMON-007 | whole/全文 |
| §12.28 RB-P5 | 711 / 710 | M | A6-COMMON-004 | whole/全文 |
| §12.28 RB-P6 | 712 / 711 | M | A7-COMMON-003 | whole/全文 |
| §12.29 SY-P1 | 725 / 724 | M | A8-COMMON-001 | whole/全文 |
| §12.29 SY-P2 | 726 / 725 | M | A2-COMMON-004 | whole/全文 |
| §12.29 SY-P3 | 727 / 726 | M | A6-COMMON-008 | whole/全文 |
| §12.29 SY-P4 | 728 / 727 | M | A6-COMMON-006 | whole/全文 |
| §12.29 SY-P5 | 729 / 728 | M | A6-COMMON-007 | whole/全文 |
| §12.29 SY-P6 | 730 / 729 | M | A6-COMMON-004 | whole/全文 |
| §12.30 IH-P1 | 741 / 740 | M | A8-COMMON-001 | whole/全文 |
| §12.30 IH-P2 | 742 / 741 | M | A2-COMMON-004 | whole/全文 |
| §12.30 IH-P3 | 743 / 742 | M | A3-COMMON-006 | whole/全文 |
| §12.30 IH-P4 | 744 / 743 | M | A6-COMMON-006 | whole/全文 |
| §12.30 IH-P5 | 745 / 744 | M | A6-COMMON-007 | whole/全文 |
| §12.30 IH-P6 | 746 / 745 | M | A6-COMMON-004 | whole/全文 |
| §12.31 PB-P1 | 757 / 756 | S | A5-COMMON-003 · A2-COMMON-004 | 1. extract parameters/提取参数 · 2. preserve omitted vs explicit/保持省略与显式区别 |
| §12.31 PB-P2 | 758 / 757 | M | A8-COMMON-001 | whole/全文 |
| §12.31 PB-P3 | 759 / 758 | M | A5-COMMON-001 | whole/全文 |
| §12.31 PB-P4 | 760 / 759 | M | A6-COMMON-006 | whole/全文 |
| §12.31 PB-P5 | 761 / 760 | M | A6-COMMON-007 | whole/全文 |
| §12.31 PB-P6 | 762 / 761 | M | A6-COMMON-004 | whole/全文 |
| §12.32 BT-P1 | 773 / 772 | S | A8-COMMON-001 · A2-COMMON-004 | 1. host shape/宿主形状 · 2. full code map and Boolean width/完整码表与布尔位宽 |
| §12.32 BT-P2 | 774 / 773 | M | A2-COMMON-004 | whole/全文 |
| §12.32 BT-P3 | 775 / 774 | M | A3-COMMON-003 | whole/全文 |
| §12.32 BT-P4 | 776 / 775 | M | A6-COMMON-006 | whole/全文 |
| §12.32 BT-P5 | 777 / 776 | M | A6-COMMON-007 | whole/全文 |
| §12.32 BT-P6 | 778 / 777 | M | A6-COMMON-004 | whole/全文 |
| §12.33 SC-P1 | 789 / 788 | M | A8-COMMON-001 | whole/全文 |
| §12.33 SC-P2 | 790 / 789 | M | A2-COMMON-004 | whole/全文 |
| §12.33 SC-P3 | 791 / 790 | M | A2-COMMON-004 | whole/全文 |
| §12.33 SC-P4 | 792 / 791 | M | A6-COMMON-001 | whole/全文 |
| §12.33 SC-P5 | 793 / 792 | M | A6-COMMON-004 | whole/全文 |
| §12.33 SC-P6 | 794 / 793 | M | A7-COMMON-003 | whole/全文 |
| §12.34 RL-P1 | 805 / 804 | S | A2-COMMON-003 · A8-COMMON-001 · A5-COMMON-004 | 1. typed owner and linkage/类型化归属与关联 · 2. host identity/宿主身份 · 3. reject broken links before publication/发布前拒绝错误关联 |
| §12.34 RL-P2 | 806 / 805 | M | A6-COMMON-008 | whole/全文 |
| §12.34 RL-P3 | 807 / 806 | M | A6-COMMON-005 | whole/全文 |
| §12.34 RL-P4 | 808 / 807 | M | A6-COMMON-006 | whole/全文 |
| §12.34 RL-P5 | 809 / 808 | M | A6-COMMON-007 | whole/全文 |
| §12.34 RL-P6 | 810 / 809 | M | A6-COMMON-004 | whole/全文 |
| §12.35 FD-P1 | 821 / 820 | S | A2-COMMON-001 · A2-COMMON-004 | 1. deterministic expansion/确定展开 · 2. conflicts and non-equivalent rewrites/冲突与不等价改写 |
| §12.35 FD-P2 | 822 / 821 | M | A3-COMMON-006 | whole/全文 |
| §12.35 FD-P3 | 823 / 822 | M | A3-COMMON-008 | whole/全文 |
| §12.35 FD-P4 | 824 / 823 | M | A6-COMMON-006 | whole/全文 |
| §12.35 FD-P5 | 825 / 824 | M | A6-COMMON-007 | whole/全文 |
| §12.35 FD-P6 | 826 / 825 | M | A6-COMMON-004 | whole/全文 |
| §12.36 BK-P1 | 837 / 836 | M | A2-COMMON-001 | whole/全文 |
| §12.36 BK-P2 | 838 / 837 | M | A5-COMMON-004 | whole/全文 |
| §12.36 BK-P3 | 839 / 838 | M | A3-COMMON-015 | whole/全文 |
| §12.36 BK-P4 | 840 / 839 | M | A6-COMMON-005 | whole/全文 |
| §12.36 BK-P5 | 841 / 840 | S | A6-COMMON-006 · A6-COMMON-007 | 1. all receive prefixes/全部接收前缀 · 2. all send objects and atomicity/全部发送对象与原子性 |
| §12.36 BK-P6 | 842 / 841 | M | A7-COMMON-009 | whole/全文 |
| §12.37 RG-P1 | 853 / 852 | M | A2-COMMON-001 | whole/全文 |
| §12.37 RG-P2 | 854 / 853 | M | A6-COMMON-008 | whole/全文 |
| §12.37 RG-P3 | 855 / 854 | M | A6-COMMON-001 | whole/全文 |
| §12.37 RG-P4 | 856 / 855 | S | A4-NAS-011 · A3-COMMON-008 | 1. presence and limit cases/存在和容量边界 · 2. parent bound and progress/父界与进展 |
| §12.37 RG-P5 | 857 / 856 | M | A6-COMMON-004 | whole/全文 |
| §12.37 RG-P6 | 858 / 857 | M | A4-COMMON-008 | whole/全文 |
| §12.38 LS-P1 | 869 / 868 | M | A5-COMMON-004 | whole/全文 |
| §12.38 LS-P2 | 870 / 869 | S | A4-NAS-013 · A3-COMMON-007 · A3-COMMON-009 | 1. missing vs explicit empty/缺席与显式空 · 2. active without payload/激活无载荷 · 3. raw vs retained counts/原始与保留计数 |
| §12.38 LS-P3 | 871 / 870 | M | A3-COMMON-008 | whole/全文 |
| §12.38 LS-P4 | 872 / 871 | S | A4-NAS-012 · A3-COMMON-005 | 1. reserved codes/备用码处置 · 2. exhaustive dispatch and zero payload/完整分派和无载荷 |
| §12.38 LS-P5 | 873 / 872 | S | A4-NAS-002 · A3-COMMON-009 | 1. independent directional actions/分方向处置 · 2. bounded ignore without refund/有界忽略不退费 |
| §12.38 LS-P6 | 874 / 873 | S | A4-COMMON-008 · A6-COMMON-003 | 1. changed domain and exits/变化域与出口 · 2. same-domain observations and inactive paths/同域观察与非激活路径 |
| §12.39 CU-P1 | 885 / 884 | M | A2-COMMON-004 | whole/全文 |
| §12.39 CU-P2 | 886 / 885 | M | A6-COMMON-008 | whole/全文 |
| §12.39 CU-P3 | 887 / 886 | M | A3-COMMON-005 | whole/全文 |
| §12.39 CU-P4 | 888 / 887 | M | A3-COMMON-005 | whole/全文 |
| §12.39 CU-P5 | 889 / 888 | S | A4-NAS-002 · A3-COMMON-009 | 1. scope of ignore/忽略范围 · 2. progress, rollback and exact sibling start/进展、回退和同级起点 |
| §12.39 CU-P6 | 890 / 889 | S | A5-COMMON-004 · A3-COMMON-010 | 1. capability admission/能力准入 · 2. no fallback, error trace and replay/禁止回退、错误轨迹及回放 |
| §12.40 JR-P1 | 901 / 900 | S | A2-COMMON-003 · A2-COMMON-004 | 1. unique ancestor and operand/唯一祖先与操作数 · 2. ordered expansion and defaults/有序展开与默认值 |
| §12.40 JR-P2 | 902 / 901 | M | A3-COMMON-015 | whole/全文 |
| §12.40 JR-P3 | 903 / 902 | M | A3-COMMON-003 | whole/全文 |
| §12.40 JR-P4 | 904 / 903 | M | A3-COMMON-008 | whole/全文 |
| §12.40 JR-P5 | 905 / 904 | S | A4-NAS-012 · A3-COMMON-005 · A3-COMMON-013 | 1. direction and raw code/方向与原码 · 2. typed key and payload/类型键与载荷 · 3. reversible subset/可逆子域 |
| §12.40 JR-P6 | 906 / 905 | S | A6-COMMON-006 · A6-COMMON-007 · A4-COMMON-008 | 1. receive index simulation/接收索引模拟 · 2. send index simulation/发送索引模拟 · 3. revision witness separately/另给修订见证 |
| §12.41 OT-P1 | 917 / 916 | S | A2-COMMON-004 · A4-NAS-012 | 1. same occurrence, slice and time/实例、位片与时点相同 · 2. independent role evidence/独立角色证据 |
| §12.41 OT-P2 | 918 / 917 | S | A4-NAS-012 · A3-COMMON-005 | 1. namespace and direction/命名空间与方向 · 2. exclusive cover and aliases/互斥覆盖及别名 |
| §12.41 OT-P3 | 919 / 918 | M | A3-COMMON-009 | whole/全文 |
| §12.41 OT-P4 | 920 / 919 | S | A4-NAS-002 · A3-COMMON-009 · A4-NAS-016 | 1. receive omission/接收省略 · 2. raw count, diagnostics and sibling isolation/原始计数、诊断及同级隔离 · 3. send reserved value yields no output/发送保留值无输出 |
| §12.41 OT-P5 | 921 / 920 | S | A4-NAS-012 · A3-COMMON-005 | 1. independent reserved actions/独立备用处置 · 2. complement excludes known errors/补集排除已知错误 |
| §12.41 OT-P6 | 922 / 921 | S | A6-COMMON-003 · A4-COMMON-008 | 1. generated declaration simulation/生成声明模拟 · 2. changed cases and preservation elsewhere/变更区域及域外保持 |
| §12.42 OC-P1 | 933 / 932 | S | A3-COMMON-016 · A4-NAS-012 | 1. membership and unique inverse/成员及唯一反查 · 2. protocol key correspondence/协议键对应 |
| §12.42 OC-P2 | 934 / 933 | M | A2-COMMON-004 | whole/全文 |
| §12.42 OC-P3 | 935 / 934 | S | A4-NAS-002 · A3-COMMON-009 | 1. duplicate policy/重复策略 · 2. raw history survives skip/跳过仍留原始历史 |
| §12.42 OC-P4 | 936 / 935 | S | A4-NAS-012 · A3-COMMON-003 | 1. reserved normalization and send rejection/保留值规范化及拒发 · 2. disjoint bits and sibling frame/位互斥及同级帧 |
| §12.42 OC-P5 | 937 / 936 | M | A3-COMMON-004 | whole/全文 |
| §12.42 OC-P6 | 938 / 937 | S | A6-COMMON-003 · A4-COMMON-008 · A4-NAS-006 | 1. bidirectional simulation/双向模拟 · 2. revision outside changed region/修订域外精化 · 3. state belongs to procedure/状态归过程层 |
| §12.43 UB-P1 | 949 / 948 | M | A3-COMMON-016 | whole/全文 |
| §12.43 UB-P2 | 950 / 949 | M | A2-COMMON-004 | whole/全文 |
| §12.43 UB-P3 | 951 / 950 | M | A2-COMMON-004 | whole/全文 |
| §12.43 UB-P4 | 952 / 951 | M | A3-COMMON-004 | whole/全文 |
| §12.43 UB-P5 | 953 / 952 | M | A3-COMMON-003 | whole/全文 |
| §12.43 UB-P6 | 954 / 953 | S | A6-COMMON-003 · A4-COMMON-008 | 1. migration including error atomicity/迁移含错误原子性 · 2. revised multiplicity/修订后的重数 |
| §12.44 PE-P1 | 965 / 964 | M | A2-COMMON-004 | whole/全文 |
| §12.44 PE-P2 | 966 / 965 | M | A5-COMMON-004 | whole/全文 |
| §12.44 PE-P3 | 967 / 966 | M | A3-COMMON-003 | whole/全文 |
| §12.44 PE-P4 | 968 / 967 | M | A3-COMMON-008 | whole/全文 |
| §12.44 PE-P5 | 969 / 968 | M | A6-COMMON-007 | whole/全文 |
| §12.44 PE-P6 | 970 / 969 | S | A4-NAS-002 · A3-COMMON-009 · A3-COMMON-012 | 1. per-key order and limits/逐键顺序和上限 · 2. bounded skip, outer errors and idempotence/有界忽略、外层错误和幂等 · 3. raw charges/原始计费 |
| §12.45 ES-P1 | 981 / 980 | M | A6-COMMON-001 | whole/全文 |
| §12.45 ES-P2 | 982 / 981 | M | A2-COMMON-004 | whole/全文 |
| §12.45 ES-P3 | 983 / 982 | M | A3-COMMON-006 | whole/全文 |
| §12.45 ES-P4 | 984 / 983 | M | A3-COMMON-008 | whole/全文 |
| §12.45 ES-P5 | 985 / 984 | M | A6-COMMON-003 | whole/全文 |
| §12.45 ES-P6 | 986 / 985 | S | A4-COMMON-008 · A4-NAS-002 · A3-COMMON-009 | 1. revised cases and common domain/修订域及共同域 · 2. directional limits/方向上限 · 3. unaffected regions/无关区域 |
| U1 NI NI-P1 | 179 / 183 | M | A5-COMMON-004 | finite closure and ambiguity rejection/有限闭包与歧义拒绝 |
| U1 NI NI-P2 | 180 / 184 | M | A2-COMMON-004 | effective call equivalence including provenance/含溯源的有效调用等价 |
| U1 NI NI-P3 | 181 / 185 | S | A3-COMMON-006 · A3-COMMON-008 | 1. exact region both ways/双向精确区域 · 2. no invented items/不虚构项 |
| U1 NI NI-P4 | 182 / 186 | S | A4-NAS-016 · A3-COMMON-009 · A3-COMMON-013 | 1. send domain and receive policy/发送域及接收策略 · 2. bounded skip and errors/有界跳过与错误 · 3. exact vs normalized/精确与规范往返 |
| U1 NI NI-P5 | 183 / 187 | S | A6-COMMON-009 · A6-COMMON-004 | 1. shared vs inline identity and progress/共享与内联身份和进展 · 2. budget and failure atomicity/预算与失败原子性 |
| U1 NI NI-P6 | 184 / 188 | M | A8-COMMON-001 | actual class, presence and choice identity/实际类、存在性和选择身份 |
| U1 NI NI-P7 | 192 / 196 | M | A2-COMMON-004 | derive fixed boundary without old layout/独立于旧布局推导定界 |
| U1 NI NI-P8 | 193 / 197 | S | A4-NAS-016 · A3-COMMON-009 | 1. independent directions and reserved values/独立方向及保留值 · 2. malformation and retained evidence/畸形及保留证据 |
| U1 NI NI-P9 | 194 / 198 | S | A4-COMMON-008 · A3-COMMON-013 | 1. changed exits, errors and budgets/出口、错误及预算差异 · 2. normalized vs raw/规范与原始关系 |
| U1 NI NI-P10 | 198 / 202 | S | A3-COMMON-009 · A4-NAS-002 | 1. same offset and residual budget, charge once/原偏移和余量、只计费一次 · 2. optional recovery eligibility and exclusions/可选恢复授权及排除 |
| U1 NI NI-P11 | 204 / 208 | S | A3-COMMON-006 · A6-COMMON-007 · A6-COMMON-006 | 1. unique measurement/唯一计量 · 2. representable emission or conflict/可表示写出或冲突 · 3. exact decode or atomic failure/精确读取或原子失败 |
| U1 NI NI-P12 | 208 / 212 | S | A4-NAS-012 · A7-COMMON-003 · A3-COMMON-008 | 1. direction and unsupported keys/方向及不支持键 · 2. error and budget transfer/错误与预算迁移 · 3. phase monotonicity and progress/阶段单调及进展 |
| U1 NI NI-P13 | 212 / 216 | M | A3-COMMON-009 | proven recovery endpoint and same remaining state/已证恢复终点及同一剩余状态 |
| U1 NI NI-P14 | 217 / 221 | S | A6-COMMON-004 · A7-COMMON-005 | 1. prefix costs, peaks and fusion/前缀费用、峰值与融合 · 2. first fault location and priority/首错位置和优先级 |
| U1 NI NI-P15 | 218 / 222 | S | A7-COMMON-005 · A8-COMMON-002 · A7-COMMON-009 · A3-COMMON-013 | 1. inject after staging, recovery and successor, retain work and peaks/暂存、恢复及后继后注入失败并保留工作量和峰值 · 2. publish view and cursor together or whole buffer/视图与游标同时发布或整缓冲发布 · 3. fresh retry isolated/新预算重试隔离 · 4. projection vs replay/投影与回放 |
| U1 NI NI-P16 | 224 / 228 | M | A4-NAS-006 | unchanged codec observations under session changes/会话变化不改编解码观察 |
| U1 NI NI-P17 | 229 / 233 | M | A4-NAS-006 | procedure only, prefix snapshots, staged effects, ordered checks, rollback, delayed correction and cross-list dependencies/仅过程层，前缀快照、暂存效果、有序检查、回退、延迟纠正及跨列表依赖 |
| U1 NI NI-P18 | 230 / 234 | M | A3-COMMON-009 | nested recovery authorization, progress and diagnostics/嵌套恢复授权、进展及诊断 |
| U1 NI NI-P19 | 231 / 235 | S | A3-COMMON-012 · A7-COMMON-005 | 1. translate peaks and retain ownership/峰值换算与保留归属 · 2. first denied prefix, unwind and no publication/首个拒付前缀、撤销及无发布 |
| U1 NI NI-P20 | 240 / 244 | M | A3-COMMON-015 | attainable lengths and disjoint reconstruction/可达长度及互斥重建 |
| U1 NI NI-P21 | 241 / 245 | S | A6-COMMON-007 · A6-COMMON-004 | 1. selected lengths and shared bits once/选中长度及共享位只计一次 · 2. charges and commit/计费和提交 |
| U1 NI NI-P22 | 242 / 246 | S | A6-COMMON-006 · A6-COMMON-004 | 1. bounded decode, suffix and recovery/受界解码、后缀及恢复 · 2. first denied prefix/首个拒付前缀 |
| U1 NI NI-P23 | 243 / 247 | S | A6-COMMON-003 · A4-COMMON-008 | 1. fixed-policy omission preserves observations/固定策略下省略保义 · 2. four revision regions, diagnostics and adjacency witness/修订四域、诊断及相邻见证 |
| U1 NI NI-P24 | 248 / 252 | M | A3-COMMON-015 | remove tested premise and witness maximum/撤除待证前提并见证最大值 |
| U1 NI NI-P25 | 253 / 257 | M | A3-COMMON-008 | joint guards, ownership and count progress/联合守卫、归属及计数进展 |
| U1 NI NI-P26 | 254 / 258 | S | A4-NAS-002 · A4-NAS-016 · A3-COMMON-009 · A3-COMMON-008 | 1. skip policy and evidence order/跳过策略与证据顺序 · 2. reject excess send before publication/发布前拒绝超量发送 · 3. first fault and sibling cursor/首错及同级游标 · 4. retained prefix vs physical items/保留前缀与物理项 |
| U1 NI NI-P27 | 255 / 259 | S | A6-COMMON-003 · A4-COMMON-008 · A8-COMMON-001 · A6-COMMON-004 | 1. fixed corrected Profile expansion/固定修正后Profile的展开 · 2. changed directional domains and exclusions/方向差异域与排除 · 3. Python identity/Python身份 · 4. failure, budget and diagnostics/失败、预算及诊断 |
| U1 NI NI-P28 | 260 / 264 | S | A3-COMMON-016 · A6-COMMON-008 | 1. unique record or explicit unknown/唯一记录或明确未知 · 2. specialized predicates equivalent/特化谓词等价 |
| U1 NI NI-P29 | 265 / 269 | M | A3-COMMON-015 | both inclusions with legal predecessors, soundness only for bounds/合法前驱双向包含，上界仅证可靠 |
| U1 NI NI-P30 | 266 / 270 | S | A4-NAS-002 · A3-COMMON-009 · A3-COMMON-008 | 1. evidence and scope/证据与范围 · 2. cursor isolation and atomicity/游标隔离及原子性 · 3. counts, truncation and monotone cost/计数、截断与成本单调 |
| U1 NI NI-P31 | 267 / 271 | S | A6-COMMON-003 · A4-COMMON-008 · A6-COMMON-006 · A6-COMMON-007 | 1. same Profile transformation/同Profile转换 · 2. changed policy counterexamples and actions/修订反例与处置 · 3. receive including failure priority/接收含首错 · 4. send including failure priority, Rust pending/发送含首错，Rust待证 |

---

## Archive at 8cccdf15 / 以下为旧版记录

[Original verification plan](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.md) · [原版方案](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.zh-CN.md) · [Current assurance map](#assurance-map)

All routing, open migration notes, plan section numbers and actions below describe their dated baselines only. / 以下旧归属、待迁移说明、方案节号和行动项仅描述当时基线。

### Formal Verification Traceability Ledger

**Status:** initial audit baseline; not an acceptance record  
**Evidence baseline:** 2026-12-28  
**Proof-plan alignment:** 2026-12-30 · Claims clarified in §§2–3, 7, 10, 12 and 16. Proof and implementation status unchanged.  
**Authority:** this is the single cross-artifact requirement/theorem ledger required by docs/verification/formal/AGENTS.md. Extend this file; do not create parallel T0–T8/F01–F08 trackers.


## A0–A8 · Input coverage / 输入覆盖

[Plan §2.1](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.md#coverage-proof) · [方案 §2.1](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.zh-CN.md#coverage-proof) · [Contract §5.5](../../language/semantic-contracts.md#domain-coverage) · [合同 §5.5](../../../archive/zh-CN/design/schema/semantic-contracts.zh-CN.md#domain-coverage)

[Final outline](../reviews/PROOF-OUTLINE-2026-12-30.md) · [定稿](../../../archive/zh-CN/verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md) · [#35 · 4baa4cb3](https://github.com/odango-chan/jiesheng-codec/commit/4baa4cb3113a393439c9baf6a839e8092ff7b0a4) · [dev · 11cf2aaa](https://github.com/odango-chan/jiesheng-codec/commit/11cf2aaaed8eb8f92fb4eea6c1fafafdf0534f4e)

**Historical / 历史。** This baseline predates serial allocation. / 此基线早于主号分配。

| Current responsibility / 当前归属 | Evidence and limits / 证据及边界 |
|---|---|
| A0 → A1 | Clause review, independent input partition, feasible outcomes. Human extraction remains an assumption. / 条文评审、独立输入划分、处置可行性。人工提取仍为假设。 |
| A2 → A3 | Interpret declarations and derive outcomes, using T2–T4 for composition. / 解释声明并推导结果。组合使用 T2–T4。 |
| A4 · F07, T5/T6 dependencies / 关联 | Check both directions of representation, nonempty outcomes and inclusion. [ABBA](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.md#abba-domain) is a framing comparison only. / 核对双向表示、结果非空和包含。[ABBA](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.zh-CN.md#abba-domain) 仅比对外框。 |
| A5 → A6 | T1 admission and rejection. T0 preserves full relations both ways, metadata and observable budget prefixes at each step. / T1 准入与拒绝。T0 逐步双向保持完整关系、元数据及可观察预算前缀。 |
| A7 → A8 | T5/T6 per-input execution. T8 simulates the bound policy, then check each caller choice and artifact. / T5/T6 逐输入执行。T8 模拟已绑定策略，再核对调用方选择与制品。 |

[Choice audit](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.md#choice-proof) · [选择审计](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.zh-CN.md#choice-proof) · [Contract](../../language/semantic-contracts.md#execution-adequacy) · [合同](../../../archive/zh-CN/design/schema/semantic-contracts.zh-CN.md#execution-adequacy)

**Proposed / 提案.** Replaces the per-result execution obligation in §16.3 at dd13aa14. Preserve §16.4 equivalence. Recheck any dependency on reachability of all alternatives. Finite checks in §§2.1 and 7.2 confer no proof credit. / 修订 dd13aa14 的 §16.3 逐结果执行义务，保留 §16.4 等价要求。复查依赖全部候选可达的命题。§2.1 和 §7.2 的有限核验不提升证明状态。


## A0–A8 · Consistency review / 整体一致性复核

[Joint checks](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.md#delivery-audit) · [联合核验](https://github.com/odango-chan/jiesheng-codec/blob/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs/verification/formal/formal-verification.zh-CN.md#delivery-audit) · [Load](../../language/semantic-contracts.md#load-totality) · [加载](../../../archive/zh-CN/design/schema/semantic-contracts.zh-CN.md#load-totality)

**Source check · 2026-12-30.** Checked all 302 keys below against the pinned English and Chinese texts. The historical columns contain 83, 45, 147, 19 and 8 entries respectively. There are 297 distinct ID strings. Count OC-P1–OC-P5 separately in §12.14 and §12.42. This verifies references only. Preserve the original key and evidence. For new claims use one primary layer per proposition and record dependencies separately. Do not infer current ownership by shifting column numbers.

**来源核对。** 下表 302 个键均可在固定中英文来源中定位。旧五列分别有 83、45、147、19、8 项，共 297 种编号文本。§12.14 与 §12.42 的 OC-P1–OC-P5 分开计数。此次全量检查仅验证引用。保留原键和证据。新命题按主层归属并另记依赖，不按列号平移。

| Source keys / 来源键 | Recheck before reuse / 复用前复核 |
|---|---|
| PR #28 §12.3 SP-01–06 · §12.3.1 REL-P1–P6 | Keep selector and relation distinct. Check A3 uniqueness and consumption, A4 direction, A5 extraction, A6 key preservation and A7 execution separately. / 分开保留选择器和关系。分别核对 A3 唯一性及消费、A4 方向、A5 读取、A6 键保持和 A7 执行。 |
| PR #28 §12.6 SU-P1, SU-P4, SU-P6 | T1 classifies support. T0 checks all published plans. A restricted profile needs its own A4 scope. / T1 判定支持范围，T0 核对全部发布计划。受限 Profile 独立确定 A4 范围。 |
| PR #28 §12.7 VB-P3–P6 · U1 NI-P6, NI-P15 | Check every public representation, absence and zero, then failure publication and rollback. Generated class identity alone cannot establish A8. / 逐项核验公开表示、缺席与零，再核对失败发布和回退。仅生成类身份不足以证明 A8。 |
| PR #28 §12.8 ER-P1–P6 · U1 NI-P19 | Preserve all options at A6. Check the fixed policy, first denied charge, delegation and recovery at A7. / A6 保留全部允许选项。A7 核对固定策略、首个拒付、委托与恢复。 |
| U1 NI-P17, NI-P23, NI-P27, NI-P31 | Separate procedure state and profile changes from semantics-preserving compilation. Recheck affected A0–A4 premises first. / 过程状态、Profile 变更与保义编译分开裁决，先复查受影响的 A0–A4 前提。 |

**Open at that revision / 当时待核实。** Full claim-by-claim migration, actual generation and loading evidence, Rust binding, wheel provenance and platform runs remain open. The checks in §§2.1 and 7.2–7.3 are finite design counterexamples only. / 逐命题迁移、实际生成与加载证据、Rust 绑定、wheel 来源和平台运行仍待完成。§2.1 和 §7.2–7.3 只提供有限设计反例。

## Historical A0–A5 routing at 173f7e2b / 旧版归属

The labels through the end of this historical map (before §1) refer to [the original plan](https://github.com/odango-chan/jiesheng-codec/blob/173f7e2b357a5288773d39ab32366d75f8d64d38/docs/verification/formal/formal-verification.md). Reclassify by proposition when revisited. / 下文至第 1 节前按[原版方案](https://github.com/odango-chan/jiesheng-codec/blob/173f7e2b357a5288773d39ab32366d75f8d64d38/docs/verification/formal/formal-verification.zh-CN.md)理解。复查时按命题重新归类。

**Proposed routing only.** A0 is the existing source citation and any necessary decision on the same mapping. It has no separate obligation column. Assign one primary review question per entry. Retain every original claim, dependency, counterexample and status in its pinned source. The table adds no proof credit. Apply §4 to change status.

**归类提案。** A0 直接复用映射中的出处及必要裁决，不单设义务列。每项按首要评审问题归类。原命题、依赖、反例和状态以固定来源为准。本表不提升证明状态。变更状态遵循第 4 节。

- #32 · §§2–3, 6 below / 下文第 2、3、6 节 · [Ledger / 台账](https://github.com/odango-chan/jiesheng-codec/blob/7571f84ce755e4ef913ff89332dc7cd06dcecf6a/docs/verification/formal/traceability/TRACEABILITY.md)
- #28 · §§12.1–12.45 · 271 entries / 条 · [EN](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md) · [中文](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.zh-CN.md)
- U1 · NI-P1–NI-P31 · 31 entries / 条 · [EN](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md) · [中文](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.zh-CN.md)

Key each feature by (revision, section, ID). OC-P1 through OC-P5 in §12.14 (ordered composition) and §12.42 (object sets) are distinct. Use the NI heading or paragraph for U1. The 302 entries have 297 distinct ID strings. Do not deduplicate by spelling.

特性按（修订、章节、编号）定位。第 12.14 节的有序组合与第 12.42 节的对象集各有 OC-P1 至 OC-P5。U1 按 NI 标题或段落定位。302 条记录有 297 种编号文本，不得按同名合并。

| Source / 来源 | A1 · Language / 语言 | A2 · Profile | A3 · Compile / 编译 | A4 · Rust | A5 · Delivery / 交付 |
|---|---|---|---|---|---|
| #28 §12.1 | RV-03, RV-04, RV-05, RV-06 | — | RV-07 | RV-01, RV-02 | — |
| #28 §12.2 | RX-P2, RX-P3 | RX-P4, RX-P5 | RX-P1 | RX-P6 | — |
| #28 §12.3 | SP-02, SP-03, SP-04, SP-05 | — | SP-01 | SP-06 | — |
| #28 §12.3.1 | REL-P3, REL-P4, REL-P5 | — | REL-P1, REL-P2 | REL-P6 | — |
| #28 §12.4 | QC-P2, QC-P3 | QC-P4, QC-P5 | QC-P1 | QC-P6 | — |
| #28 §12.5 | FM-P2, FM-P3 | FM-P4, FM-P5, FM-P7 | FM-P1, FM-P8 | FM-P6 | — |
| #28 §12.6 | SU-P2, SU-P3 | SU-P4 | SU-P1, SU-P6 | SU-P5 | — |
| #28 §12.7 | VB-P2 | — | VB-P1 | VB-P6 | VB-P3, VB-P4, VB-P5 |
| #28 §12.8 | ER-P2, ER-P3, ER-P4, ER-P5 | — | ER-P1 | ER-P6 | — |
| #28 §12.9 | — | RA-P5 | RA-P1, RA-P2, RA-P3, RA-P4, RA-P6 | — | — |
| #28 §12.10 | LC-P2, LC-P3 | LC-P4 | LC-P1, LC-P5 | — | — |
| #28 §12.11 | CS-P2, CS-P3 | CS-P4 | CS-P1 | CS-P5 | — |
| #28 §12.12 | LB-P2, LB-P3, LB-P5 | LB-P4 | LB-P1 | — | — |
| #28 §12.13 | PT-P2 | PT-P3, PT-P4 | PT-P1 | PT-P5 | — |
| #28 §12.14 | OC-P2, OC-P5 | — | OC-P1, OC-P3, OC-P4 | — | — |
| #28 §12.15 | MC-P1, MC-P2, MC-P3, MC-P4, MC-P5 | — | — | — | — |
| #28 §12.16 | IR-P2, IR-P3, IR-P4, IR-P5, IR-P6 | — | IR-P1 | — | — |
| #28 §12.17 | CL-P2, CL-P3, CL-P4, CL-P5 | — | CL-P1, CL-P6 | — | — |
| #28 §12.18 | QM-P3 | — | QM-P1, QM-P2, QM-P4, QM-P5 | — | — |
| #28 §12.19 | — | — | BR-P1, BR-P2, BR-P3, BR-P4, BR-P5 | — | — |
| #28 §12.20 | — | — | PS-P1, PS-P2, PS-P3, PS-P4, PS-P5 | PS-P6 | — |
| #28 §12.21 | — | — | ST-P1, ST-P2, ST-P3, ST-P4 | ST-P5, ST-P6 | — |
| #28 §12.22 | — | — | RP-P1, RP-P2, RP-P3, RP-P4, RP-P5, RP-P6 | — | — |
| #28 §12.23 | AV-P2, AV-P3, AV-P4, AV-P5 | — | AV-P1, AV-P6 | — | — |
| #28 §12.24 | DC-P3, DC-P4, DC-P5 | DC-P6 | DC-P1, DC-P2 | — | — |
| #28 §12.25 | PRS-P3 | PRS-P1, PRS-P2, PRS-P4, PRS-P5 | PRS-P6 | — | — |
| #28 §12.26 | JS-P2, JS-P3 | JS-P4, JS-P5 | JS-P1, JS-P6 | — | — |
| #28 §12.27 | EX-P2, EX-P3, EX-P4 | EX-P5 | EX-P1, EX-P6 | — | — |
| #28 §12.28 | — | — | RB-P1, RB-P2, RB-P3, RB-P4, RB-P5 | RB-P6 | — |
| #28 §12.29 | — | — | SY-P2, SY-P3, SY-P4, SY-P5, SY-P6 | — | SY-P1 |
| #28 §12.30 | — | — | IH-P2, IH-P3, IH-P4, IH-P5, IH-P6 | — | IH-P1 |
| #28 §12.31 | — | — | PB-P1, PB-P3, PB-P4, PB-P5, PB-P6 | — | PB-P2 |
| #28 §12.32 | BT-P3 | — | BT-P1, BT-P2, BT-P4, BT-P5, BT-P6 | — | — |
| #28 §12.33 | — | — | SC-P2, SC-P3, SC-P4, SC-P5 | SC-P6 | SC-P1 |
| #28 §12.34 | — | — | RL-P1, RL-P2, RL-P3, RL-P4, RL-P5, RL-P6 | — | — |
| #28 §12.35 | — | — | FD-P1, FD-P2, FD-P3, FD-P4, FD-P5, FD-P6 | — | — |
| #28 §12.36 | — | — | BK-P1, BK-P2, BK-P3, BK-P4, BK-P5 | BK-P6 | — |
| #28 §12.37 | — | RG-P4, RG-P6 | RG-P1, RG-P2, RG-P3, RG-P5 | — | — |
| #28 §12.38 | LS-P3 | LS-P2, LS-P4, LS-P5 | LS-P1, LS-P6 | — | — |
| #28 §12.39 | CU-P3, CU-P4 | CU-P5 | CU-P1, CU-P2, CU-P6 | — | — |
| #28 §12.40 | JR-P3, JR-P4 | JR-P2, JR-P5 | JR-P1, JR-P6 | — | — |
| #28 §12.41 | OT-P3 | OT-P2, OT-P4, OT-P5 | OT-P1, OT-P6 | — | — |
| #28 §12.42 | OC-P5 | OC-P3, OC-P4 | OC-P1, OC-P2, OC-P6 | — | — |
| #28 §12.43 | UB-P4, UB-P5 | — | UB-P1, UB-P2, UB-P3, UB-P6 | — | — |
| #28 §12.44 | PE-P3, PE-P4 | PE-P6 | PE-P1, PE-P2, PE-P5 | — | — |
| #28 §12.45 | ES-P4 | ES-P6 | ES-P1, ES-P2, ES-P3, ES-P5 | — | — |
| U1 · NI | NI-P3, NI-P13, NI-P18, NI-P19, NI-P20, NI-P24, NI-P25, NI-P29 | NI-P4, NI-P8, NI-P10, NI-P12, NI-P16, NI-P17, NI-P26, NI-P30 | NI-P1, NI-P2, NI-P5, NI-P7, NI-P9, NI-P11, NI-P14, NI-P21, NI-P22, NI-P23, NI-P27, NI-P28, NI-P31 | NI-P15 | NI-P6 |
| §2 | T2, T3, T4, T5, T6, T7 | — | T0, T1 | T8 | — |
| §6 | F01, F02, F03, F04, F05, F08 | F07 | F06 | — | — |
| §3 | FV-AUD-001, FV-AUD-004, FV-AUD-005, FV-AUD-006, FV-AUD-007, FV-AUD-008 | — | FV-AUD-002 | FV-AUD-003, FV-AUD-009, FV-AUD-010 | — |

### Dependencies and open boundaries / 依赖与未闭合边界

- **A1** uses T2–T7 for abstract properties. T1 draws its well-formedness rules from A1. See A1.1–A1.6 for the separate coverage argument. A constructor list or a minimality result cannot establish it.
- **A2** uses A0 and A1. PRS-P1 needs clause provenance. NI-P17 concerns an upper-layer procedure outside the base Codec. A Profile change in NI-P23 or NI-P31 needs a new A2 decision before A3 comparison.
- **A3** preserves the A1 meaning of a fixed source. A2 independently justifies its use for the protocol. F06 also contains A1 dispatch results. F07 instance evidence relies on A1 round-trip premises.
- **A4** checks actual execution against A1 and A3. T8 remains open without code binding. **A5** requires the applicable A4 scope plus binding and build evidence. VB/PB/NI adapter and tooling evidence alone cannot establish wheel correctness.
- FV-AUD-008 spans the T/F crosswalk and FV-AUD-010 spans trusted boundaries. Recheck affected layers when premises, source, compiler, runtime, binding or artifacts change. No new end-to-end theorem series.

A1 的抽象性质还须配合覆盖论证。T1 的良构规则来自 A1。A2 依赖 A0 和 A1，PRS-P1 要核对条款出处。NI-P17 属于公共 Codec 之外的上层过程。NI-P23 或 NI-P31 若改变 Profile，先重审 A2，再做 A3 比较。A3 保持固定源的 A1 语义，协议符合性由 A2 另验。F06 含 A1 分派结果，F07 实例依赖 A1 往返前提。A4 对照 A1 和 A3，T8 尚需代码绑定。A5 依赖对应 A4 范围及绑定和构建证据。适配器与工具证据不能推出 wheel 正确。FV-AUD-008 跨 T/F 映射，FV-AUD-010 跨可信边界。前提、源、编译器、运行时、绑定或制品变化时复查相关层。端到端组合不另编定理系列。

## 1. Evidence baseline

- Jiesheng design PR: [#1](https://github.com/odango-chan/jiesheng-codec/pull/1), Draft/Open, unmerged.
- NAS proof consolidation: [nas-codec PR #152](https://github.com/odango-chan/nas-codec/pull/152), Draft/Open, unmerged.
- Consolidated proof branch: `integration/formal-codec-proof-consolidated-20261226`.
- Exact-head evidence recorded in PR #152 discussion: head `e87ce8adf53550152b2f3858e69aecd599a373fd`; Lean [run 51928956242](https://github.com/odango-chan/nas-codec/actions/runs/51928956242) SUCCESS; Go [run 51928956250](https://github.com/odango-chan/nas-codec/actions/runs/51928956250) SUCCESS.
- The CI result proves the listed Lean modules build and the registered theorem audit passes. It does not discharge the placeholder semantic predicates or establish Rust refinement.
- Jiesheng has no production Rust Codec implementation at this baseline. Every Rust mapping is therefore NOT_IMPLEMENTED unless a later exact source path is recorded.

## 2. Obligation ledger

| ID | Obligation / intended claim | Design source | Legacy mapping (provisional) | Existing Lean evidence | Rust target | Current status |
|---|---|---|---|---|---|---|
| T0 | Load fidelity and completeness. SourceContract(S) → CoreSyntax IR I preserves meaning and metadata and establishes well-formedness. I → immutable ProfilePlan D preserves both directions under valid bindings and a valid static plan. | docs/design/schema/compilation-design.md §9, docs/design/schema/semantic-contracts.md §5, docs/verification/formal/formal-verification.md §§2, 3, 7 | F06 candidate; confirm against theorem inventory | No source DescriptorSet model, Load relation, or source-to-plan preservation theorem identified in audited CodecModel | descriptor / contract / load — NOT_IMPLEMENTED | BLOCKED — semantic bridge absent |
| T1 | Exhaustive admission and rejection, including no publication. Separate artifact fidelity failures from detectable input errors. | docs/design/schema/semantic-contracts.md §§2.3–2.6, docs/design/generic-codec/schema-contract.md §§2–8; docs/verification/formal/formal-verification.md §§3–5 | F06 candidate; confirm exact mapping | CodecModel WF/support predicates are placeholders; existing registry/validation lemmas are abstract and not yet cross-mapped | load / error — NOT_IMPLEMENTED | BLOCKED — no non-vacuous unified contract |
| T2 | Primitive reads/writes, bit/byte order, bounds, cursor and neighboring-bit preservation | docs/verification/formal/formal-verification.md §5; docs/design/generic-codec/rust-runtime.md §§2–4 | F01 candidate | Abstract bit/byte, field, ByteArray, and Go-like byte-loop theorems exist in NAS Lean chain; exact theorem inventory and assumptions still need crosswalk | wire — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only; no Rust refinement |
| T3 | Layout composition, regions, sequence, choice, repeated/nested layout and Placement | docs/design/generic-codec/schema-contract.md §§2, 4–6; docs/verification/formal/formal-verification.md §§3, 5 | F03/F05/F06 candidates | Abstract append, field-list, Placement, scope, and selected CIoT lemmas exist; complete constructor composition not established | layout / placement — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only |
| T4 | Conditions, presence, references, lengths/counts and scope interpretation | docs/design/generic-codec/schema-contract.md §§3–4; docs/verification/formal/formal-verification.md §§3, 5 | F02/F04/F05 candidates | Abstract condition/presence, length/count, readiness and scope lemmas exist; unified semantics and all assumptions not reconciled | rules / value — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only |
| T5 | Decode soundness/completeness and required rejection behavior | docs/verification/formal/formal-verification.md §§2–4 | F02/F04/F06/F07/F08 candidates | CodecModel DecSpec is True; ModelDecode is an always-rejecting stub; no non-vacuous top-level Decode contract | decode — NOT_IMPLEMENTED | BLOCKED — no semantic model theorem |
| T6 | Encode soundness/completeness and prohibited-value rejection | docs/verification/formal/formal-verification.md §§2–4 | F02/F04/F06/F07/F08 candidates | CodecModel EncSpec is True; ModelEncode is an always-rejecting stub; no non-vacuous top-level Encode contract | encode — NOT_IMPLEMENTED | BLOCKED — no semantic model theorem |
| T7 | Conditional round-trip and canonicalization only on justified compatible domains | docs/verification/formal/formal-verification.md §§3–4 | F07 candidate | Selected abstract round-trip lemmas exist; no whole-plan theorem tied to independent EncSpec/DecSpec and normalization | encode / decode — NOT_IMPLEMENTED | BLOCKED — top-level domain and normalization absent |
| T8 | Rust refinement, safety, error mapping, resource bounds and termination | docs/design/generic-codec/rust-runtime.md §§1–6; docs/verification/formal/formal-verification.md §§4, 7–8, 12, 16 | F01/F02/F08 candidates | CodecModel refinement/error/resource predicates are placeholders; NAS proof assets model Go-oriented paths, not Rust | all runtime modules — NOT_IMPLEMENTED | NOT_STARTED / BLOCKED — Rust runtime and refinement absent |

**Important:** the F01–F08 mapping above is provisional. It is a navigation hypothesis, not a reconciled mapping or proof-completion status. Do not use it to claim any F-unit is closed.

## 3. Audit findings mapped to obligations

| Finding | Severity | Main affected obligations | Closure condition |
|---|---|---|---|
| FV-AUD-001 — placeholder semantics | BLOCKER | T0, T1, T5, T6, T8 | Non-vacuous independent specifications and successful/invalid vertical-slice theorems |
| FV-AUD-002 — missing source-to-plan preservation | BLOCKER | T0, T1 | DescriptorSet model, Load relation, preservation theorem, negative descriptors |
| FV-AUD-003 — empty Rust refinement | BLOCKER | T8 | Exact Rust representation relation and refinement theorems |
| FV-AUD-004 — weak value/wire domains | HIGH | T2–T5, T7 | Typed bounded bytes/values/presence/identity and well-formed contexts |
| FV-AUD-005 — rejection behavior unspecified | HIGH | T1, T5, T6, T8 | Must-accept/must-reject domains, stage/error contract and rejection proofs |
| FV-AUD-006 — resource/termination placeholders | HIGH | T3, T4, T8 | Constructor cost/progress semantics, composition and runtime refinement |
| FV-AUD-007 — constructor semantics incomplete | HIGH | T1–T7 | Closed grammar, evaluator relations, per-constructor Encode/Decode/failure/cost rules |
| FV-AUD-008 — missing T/F crosswalk | HIGH | T0–T8 | Exact theorem/module/assumption/commit inventory and reconciled F-unit mapping |
| FV-AUD-009 — Go/Rust migration boundary | MEDIUM | T0, T5, T6, T8 | Exact baseline and API/behavior compatibility matrix |
| FV-AUD-010 — trust boundary incomplete | MEDIUM | T0, T8 | Reviewed TCB and axiom/toolchain policy |

## 4. Mandatory row update rules

For every status change, include:
- exact repository, branch, commit SHA, and PR;
- exact design document section and Schema/standard version;
- exact Lean theorem/module and all assumptions, or an explicit NOT_MODELED;
- exact Rust module/type/function and commit, or NOT_IMPLEMENTED;
- exact positive, negative, boundary, malformed, and resource test IDs as applicable;
- exact CI run IDs and conclusions;
- reviewer and review date;
- counterexample or linked finding if blocked.

A CI run on a different SHA does not update the current row. A proof in an abstract model does not change the Rust status. A new message using existing constructors updates protocol-conformance evidence only; it does not create a new generic-engine proof obligation unless it introduces a new construct or changes semantics.

## 5. Immediate next actions

1. Reconcile the exact F01–F08 theorem inventory against the PR #152 consolidated head and its source PR ancestry.
2. Close the design of typed source/value/wire domains and the CoreSyntax constructor inventory.
3. Replace placeholder Load/WF/support semantics and define the DescriptorSet-to-plan relation.
4. Define independent non-vacuous EncSpec, DecSpec, RejectSpec, and ResourceSpec.
5. Implementation requires independent whole-design review, explicit Owner acceptance and separate authorization under the current formal plan §16.

No action in this ledger authorizes merging, releasing, modifying NAS Go/Schema, or starting a production Rust implementation.


## 6. Reconciled F01–F08 ↔ T0–T8 crosswalk (2026-12-28)

This section supersedes the provisional mapping in §2. It was reconciled against NAS Overnight Master Issue #50's F01–F08 table, Issues #40–#47, the 2026-12-25 coverage matrix, the consolidated proof manifest, and the 2026-12-26 PR #152 exact-head checkpoint. The crosswalk identifies reusable proof assets; it does **not** imply that any T obligation is fully discharged.

### 6.1 Legacy unit inventory

All eight legacy Issues remain OPEN in the retrieved GitHub state. Their recorded evidence/status is:

| Legacy unit | Existing proof assets in consolidated chain | Evidence status | Explicit remaining gap |
|---|---|---|---|
| F01 — bit reads/writes, widths, offsets, cross-octet | PlacementProof; SharedBufferProof; GoBitLoopProof; GoByteMaskProof; GoByteIndexProof; GoUInt8BridgeProof; GoByteUpdateProof; GoByteLoopProof (PRs #30–#37, #51) | PARTIAL — abstract kernel-checked models | No Go source refinement for slice/memory/integer/error behavior; no complete caller bounds/error contract |
| F02 — fixed/variable fields, lengths and consumption boundaries | LengthBoundary/Measure/Width proofs; count/remainder and exact-length characterizations; length read success/failure characterizations (PRs #52–#54, #69, #76, #93–#94, #117–#118) | PARTIAL — abstract arithmetic/selection models | No complete runtime derivation/count parser, dynamic field lookup, conditional overlap model or Go source refinement |
| F03 — shared octets, Placement and non-overlap | Shared-buffer proof; contiguous validator; sequential composition; shift algebra/structure/membership/bounds/disjointness characterizations (PRs #30, #32, #64, #70, #102–#105, #113, #115) | PARTIAL — abstract fixed-layout/composition models | No proof of the production R1 Element Layout interpreter; variable/conditional/repeated/nested segment combinations remain open; 24/24 is test inventory only |
| F04 — conditions, presence, branches and unknown branches | Three-valued condition AST, unknown short-circuit, first-true branch selection, readiness and rule-list aggregation/characterization (PRs #55, #68, #72, #80, #95–#96, #101, #112, #116) | PARTIAL — abstract condition/readiness models | No complete Descriptor rule-list walk, whole-message readiness or Decode/Encode evaluator equivalence |
| F05 — nesting, repetition, scope and references | Lexical lookup, nearest-scope/ambiguity/shadowing, instance stack/tree paths and resolution characterizations (PRs #56, #65, #74, #90, #97–#100, #106–#108, #110) | PARTIAL — abstract scope/instance models | No actual Protobuf graph construction, complete child ordering/sibling semantics, concrete reference evaluator or Decode/Encode equivalence |
| F06 — layout composition, dispatch and Descriptor execution coverage | Dispatch lookup, selector offsets/header extraction, registry well-formedness/checker/constructor, end-to-end registry/dispatch/wire consistency (PRs #57, #61–#62, #67, #73, #78, #82, #89, #111) | PARTIAL — abstract registry/dispatch models plus runtime tests | No full DescriptorSet-to-execution-path coverage or source Load preservation; formal pattern 71/71 and Placement 24/24 are test evidence |
| F07 — Decode/Encode round-trip and valid input domain | Message round trips, canonical reverse round trip, fixed/variable field-list round trips, optional presence, CIoT container model/descriptor instance and decoder acceptance characterizations (PRs #58–#59, #71, #77, #79, #83–#84, #88, #114, #123, #125–#126, #128–#132) | PARTIAL — abstract and selected model-level protocol-instance proofs | No full Descriptor-driven NAS message proof across variable/conditional/repeated/nested/Placement constructs; corpus replay remains empirical |
| F08 — invalid input, truncation, bounds, overflow and resources | Checked overflow/slices, micro-message rejection, first-error propagation, fuel-bounded traversal and exact success/failure/length characterizations (PRs #60, #63, #66, #75, #81, #85–#87, #91–#92, #119–#121) | PARTIAL — abstract error/resource models | No Go int/runtime error-code refinement or whole-Codec termination/resource-bound proof |

### 6.2 Canonical crosswalk

| Jiesheng obligation | Primary legacy unit(s) | Supporting legacy unit(s) | Reuse boundary |
|---|---|---|---|
| T0 — Source DescriptorSet → normalized plan fidelity/completeness | **No complete F-unit equivalent** | F06 registry/descriptor inventory | Reuse registry well-formedness/dispatch lemmas only after a source-descriptor mapping is defined. The source parser, option preservation, normalization and semantic-preservation bridge are new obligations. |
| T1 — CoreSyntax well-formedness, support and fail-closed Load rejection | F06 | F08, F04 | Reuse executable registry constructor/checker and rejection/error lemmas. They do not prove the complete Jiesheng Load contract or all unsupported descriptor rejection. |
| T2 — Primitive bit/byte operations and cursor bounds | F01 | F08 | Reuse abstract bit/byte/checked-slice theorems. Concrete runtime refinement remains a separate obligation; Go-targeted models do not prove Rust. |
| T3 — Layout composition, region ownership, sequence/nesting/repetition/Placement | F03 | F01, F02, F05, F06 | Reuse fixed-layout ownership, shift and composition mathematics. Add generic constructor composition for dynamic regions, variable lengths, repeated/nested layouts and compiler-produced plans. |
| T4 — Conditions, presence, lengths/counts and scope/reference interpretation | F04, F02, F05 | F06, F08 | Reuse abstract three-valued readiness, length selection and scope-resolution theorems. Add semantics for the complete CoreSyntax evaluator and source-to-plan mapping. |
| T5 — Decode soundness/completeness and rejection | F07 | F01, F02, F04, F05, F06, F08 | Reuse micro-message/field-list/selected CIoT decoder results only within their stated models. Whole-plan Decode semantics and completeness over an explicit accepted domain remain new. |
| T6 — Encode soundness/completeness and rejection | F07 | F01, F02, F03, F04, F05, F06, F08 | Reuse abstract field-list and selected message encoder results only within their stated models. Whole-plan Encode semantics and completeness over an explicit admissible-value domain remain new. |
| T7 — Conditional round-trip and canonicalization | F07 | F02, F03, F04, F05 | Reuse existing round-trip lemmas as local theorems. Define compatible domains, normalization, and byte-canonicality independently before composing them into whole-plan theorems. |
| T8 — Rust refinement, error mapping, resource/safety/termination | **No Rust-equivalent F-unit** | F01–F08 as mathematical/reference assets | All Go-oriented source correspondences must be treated as reference evidence only. A new Rust representation relation and per-entry-point refinement proof are required. |

### 6.3 Status interpretation and provenance

- F01–F08 Issues #40–#47 are all OPEN; the master tracking Issue #50 is OPEN. Their body status is a dated 2026-12-25 snapshot, not proof that every listed source PR is accepted or merged.
- Consolidation PR #152 is Draft/Open/unmerged. Its manifest records the stacked source proof PR chain through #150 and the unique `CodecModel.lean` contribution from independent PR #151.
- PR #152's 2026-12-26 comment records exact head `e87ce8adf53550152b2f3858e69aecd599a373fd`, Lean run 51928956242 SUCCESS and Go run 51928956250 SUCCESS. This is build/registered axiom-audit evidence, not semantic completion.
- `CodecModel.lean` at the consolidated branch is v0.43 and explicitly says it is a type/contract skeleton. `WF`, `CapabilitySet`, `Acquirable`, `SelectionWellDefined`, `TerminationAdmissible`, `ContextSchemaWellTyped`, `EncSpec`, `DecSpec`, `TraceSafe`, `M_proto`, `M_cap`, `W_proto`, `W_cap`, and all `Refine*`/error/resource predicates are placeholders returning `True`; `CostEnc`/`CostDec` are all-zero vectors; `ModelEncode`/`ModelDecode` always reject with `unsupportedProfile`.
- The README documents 76 proof-phase headings through Phase 8-M, but phase count/theorem count is not a correctness metric. The exact semantic boundary is determined by the theorem statements, assumptions, model definitions and implementation correspondence.

### 6.4 Updated audit disposition

FV-AUD-008 is **PARTIALLY RESOLVED as a documentation/traceability gap**: the canonical crosswalk is now explicit and linked to the existing theorem assets. It remains **OPEN as a proof-reconciliation task** until every theorem in the consolidated source is inventoried with fully qualified name, module, exact source commit, assumptions, axiom audit, and the exact legacy F-unit mapping. No T0–T8 obligation is marked complete by this update.


## 7. Exact Lean source inventory and review status (2026-12-28)

The source theorem inventory at NAS consolidated commit `e87ce8adf53550152b2f3858e69aecd599a373fd` is recorded in [LEAN-THEOREM-INVENTORY.md](../inventories/LEAN-THEOREM-INVENTORY.md). It enumerates 375 declarations in 88 modules; the explicit workflow axiom allowlist covers 357 and omits 18 declarations. Full theorem signatures/assumption normalization is still open.

The second-pass findings are recorded in [REVIEW-2026-12-28.md](../reviews/REVIEW-2026-12-28.md). In particular, existing generic-core and CIoT proofs use unbounded `List Nat` wire elements, generic-core imports the CIoT-specific module, and the CIoT descriptor snapshots are not connected to actual DescriptorSet loading. These results remain local mathematical/model evidence; they do not discharge generic Load, byte-domain Decode soundness, or Rust refinement.

The no-per-message-proof requirement is explicit: generic Load/Plan/Runtime theorems must quantify over all well-formed descriptors and plans within the supported CoreSyntax profile. Adding a message using existing constructors requires Schema plus automated profile/conformance validation, not a bespoke Lean theorem.


### 7.1 Signature-level inventory update

The exact full Lean declaration types for all 375 theorem declarations are now recorded in [LEAN-THEOREM-INVENTORY.md §7](../inventories/LEAN-THEOREM-INVENTORY.md), including module blob SHA, namespace, imports and explicit axiom-allowlist status. This closes signature extraction as a retrieval task; it does not yet close assumption normalization or per-theorem F/T mapping. The 18 declarations outside the explicit allowlist remain individually unaudited.


## 8. Theorem premise matrix and manual family reconciliation (2026-12-28)

The exact theorem signature extraction is complete for all 375 declarations. The follow-on [THEOREM-ASSUMPTION-MATRIX.md](../inventories/THEOREM-ASSUMPTION-MATRIX.md) records the syntactically extracted explicit `h*` premises, lexical premise tags, candidate legacy F-unit relevance, candidate T-obligation relevance, evidence-family classification, and axiom-allowlist status.

- 375 declarations classified across 88 theorem-bearing modules.
- 247 declarations contain at least one extracted explicit binder whose name begins with `h`.
- 128 declarations have no extracted explicit `h*` binder. This does not mean assumption-free: implicit instances, definition dependencies, imports and transitive axioms still require review.
- 357 declarations are in the current explicit axiom allowlist; 18 are not individually listed.
- Three `CodecModel.lean` declarations are contract-skeleton placeholders and are not legacy F-unit proof assets.

The machine-assisted F/T mapping is only a candidate worklist. It does not close any F-unit or T-obligation.

The manual source-level boundary analysis is recorded in [THEOREM-FAMILY-RECONCILIATION.md](../inventories/THEOREM-FAMILY-RECONCILIATION.md). It distinguishes bit/byte arithmetic, length/boundary arithmetic, conditions/readiness, abstract scopes, registry/dispatch, generic core/variant, selected CIoT instance, local message round trips, bounded error/fuel helpers and the placeholder CodecModel.

**Current semantic conclusion:** the legacy chain contains reusable local mathematical assets, but no current theorem establishes the complete SourceContract → actual Load → NormalizedPlan → independent Encode/Decode specification → Rust refinement chain. No T0–T8 or F01–F08 unit is closed by this inventory.


### 8.1 Exact CI axiom-output limitation

Inspection of the exact NAS workflow source, its run log, and the six affected Lean source modules confirms the 18 omissions are not individually printed by the current `#print axioms` path. The Lean action's built-in axiom audit is disabled; the custom Python allowlist checks 357 explicitly printed theorem names. All modules build and the logs contain no `sorryAx`, but the 18 omitted declarations' axiom dependencies remain UNKNOWN. See [THEOREM-ASSUMPTION-MATRIX.md §6](../inventories/THEOREM-ASSUMPTION-MATRIX.md).


## 9. Quantified theorem contracts and no-per-message proof rule

[CORE-MODEL-DESIGN.md §14](../../../archive/proof-history/core-model-design-2026-12-28.md) now states the universal theorem contracts for T0–T8: generic Load soundness/completeness/rejection; constructor-local T2–T4 semantics and composition; independent whole-plan Decode and Encode soundness/completeness; conditional round-trip/canonicalization; and exact-source Rust refinement/safety/resource obligations.

The no-per-message rule is explicit: the main generic theorem quantifies over every SourceContract and Plan satisfying the frozen profile and Load preconditions. Adding a message that uses existing constructors requires a Schema instance, generated/profile conformance evidence, and independent vectors—not a new hand-authored Lean theorem. A new proof is needed only for a genuinely new semantic constructor/rule or a protocol-specific claim not reducible to the generic contract.

These are theorem contracts for review, not accepted/frozen Lean declarations. No T0–T8 status is upgraded by writing them.


For current T5/T6 review, distinguish required terminal rejection from authorized local recovery. On a mandatory rejection with adequate prefix budget, verify prescribed error, stage and no partial publication. An earlier failed precharge follows Semantic Contracts §16.3.


## 7. Detailed semantic-contract design baseline — 2026-12-28

- Jiesheng design PR #1 remains Draft/Open and unmerged.
- Current detailed semantic proposal: [docs/design/schema/semantic-contracts.md](../../language/semantic-contracts.md).
- Exact branch: `design/rust-generic-codec-20261228`.
- Exact PR head at this ledger update: `8ae5f45892c4a1ae763004071f05a52d393a20e3`.
- The proposal defines bounded wire/value domains, typed identities and presence, coordinate frames, SourceContract/Load relations, candidate CoreSyntax, constructor-level Encode/Decode semantics, independent protocol denotations, operational execution relations, rejection, resource/progress, composition, no-per-message theorem, and counterexample classifications.
- This is design evidence only. No Lean semantic implementation, Rust implementation, or refinement proof is claimed.
- Remaining design gate: independently review the quantified relations and constructor rules; close the profile-specific open decisions; bind actual DescriptorSet extraction and Load output; select the Rust verification method/TCB. See §§14, 17–19 of the semantic-contract proposal.


## 8. First engineering implementation slice — 2026-12-28

- Added docs/design/generic-codec/wire-primitives-design.md as the concrete contract for NAS source bit-coordinate conversion, internal BitPos, bounded read/write, numeric width, shared-octet ownership, Sequence cursor semantics, Rust API, and WIRE-001..WIRE-020.
- Added explicit root output coverage policies, field-vs-plan responsibility, failure atomicity, error stage/state guarantees, and a DescriptorSet-to-plan mapping checkpoint.
- This is design-only. Rust implementation has not been started by this update; the slice requires review before implementation.


## 9. Rust primitive POC correction — 2026-12-28

- Updated src/lib.rs in commit 9d1aceb1db25adfb5f3258831d6369e67e92a357.
- Added BitRegion and bounded read_bits_in_region/write_bits_in_region helpers.
- Rejects width 0 and widths >64.
- Rejects unsigned values that do not fit the requested width before mutation.
- Uses checked byte-length-to-bit-capacity multiplication and checked offset addition.
- Added tests for shared-octet 0xB2 decode/encode, reverse disjoint write order, neighbor preservation (0xFF -> 0xBF), region bounds, zero/oversized width, value overflow with unchanged output, offset overflow, and capacity overflow.
- The exact-head Actions lookup for this commit returned no workflow run. The latest successful run visible in the repository was for an earlier commit and had only the original four tests; it must not be counted as validation of this update.
- Status: source change committed; exact-head CI pending; no claim of tested/pass until the new test suite runs.


## 10. Engineering-first review correction — 2026-12-28

The user's acceptance target is initial logical correctness and implementation guidance, not Lean readiness. Accordingly:
- Lean theorem inventory, T0–T8, and T8/TCB are future assurance work, not blockers for a bounded Rust slice.
- The mandatory current crosswalk is protocol clause/source Schema option → CoreSyntax/design contract → Rust module/API → executable acceptance tests.
- The detailed open engineering findings are in docs/design/generic-codec/reviews/generic-design-review-2026-12-28.md.
- The first Wire/Primitive/Sequence slice remains limited scope. It does not imply that Choice, Presence, Repeat, BoundedRegion, Placement, Delegate, Dispatch, or the complete NAS adapter are closed.


## 11. Generic engineering design review — 2026-12-28

- Added [GENERIC-DESIGN-REVIEW-2026-12-28.md](../../../archive/design-reviews/generic-design-review-2026-12-28.md).
- Overall decision: architecture direction accepted as a working baseline; CoreSyntax and complete generic semantics remain CHANGES REQUIRED / NOT FROZEN.
- Findings GDR-001..GDR-012 cover Primitive/Sequence addressing, BoundedRegion parent cursor, Choice selector ownership, Presence fact availability, Repeat malformed remainder/terminator ownership, Placement activation/gaps, WriteMap ownership, resource accounting, plan cycles, unknown DescriptorSet option retention, output coverage/API mismatch, and Primitive/Rust-slice reconciliation.
- Updated SEMANTIC-CONTRACTS.md to remove Primitive's independent wire address, make the parent supply Sequence cursor or Placement region, define BoundedRegion's parent cursor result, specify selector source modes, identify Presence fact sources, tighten Repeat remainder rules, split Limits/Usage/HighWater, and require a finite acyclic Plan DAG in v1.
- Updated the Schema Contract, Rust Runtime, Formal Verification overview, and Agent gate so Lean is optional future assurance rather than a prerequisite for engineering review or a bounded Rust slice.
- The existing Rust POC source still contains the bounded bit primitive correction and 10 unit tests. No exact-head Actions run was found for the source correction; no CI pass is claimed.
- Current PR #1 remains Draft/Open/unmerged. Current design is not frozen and no production NAS/PFCP implementation is claimed.


## 12. Sequence contract detail — 2026-12-28

- Added docs/design/generic-codec/wire-primitives-design.md §18 with worked cursor transitions, absent child behavior, atomic failure, terminal policies, Rust interface sketch, and SEQ-001..SEQ-010.
- Updated SEMANTIC-CONTRACTS.md CoreSyntax grammar to Sequence(NonEmptyList PlanNode, SequenceTailPolicy) and defined ExactEnd / ReturnRemainder / ExplicitRemainder.
- This closes a documentation ambiguity for the first slice; it does not mean a Sequence runtime exists or has passed CI.


## 13. Overall design objective and existing NAS Schema baseline — 2026-12-28

- The overall objective and whole-design implementation gate are defined in docs/design/generic-codec/architecture.md §§12–14.
- NAS is an existing source model, not a new Schema authoring task. The design baseline is odango-chan/ca-schemas commit 73b5a7cba27c92217933cec87d414cf408812888, Schema 2.4.0, registry v8 / 833 rules, DescriptorSet SHA-256 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca.
- Existing NAS inventory: 58 messages, 177 structurally complete IE definitions, 669 message-content rows, 427 IE occurrences. Structural validation: PASS=10017, FAIL=0, SKIP=73, PARTIAL=0. This is Schema evidence only.
- Known source limitations remain explicit: 3 INCOMPLETE rules, 258 external-context conditions marked SEMANTIC_ONLY, no full NAS binary Decode/Encode runtime, and rights_status=review-required.
- Added docs/validation/nas/nas-schema-mapping.md and its complete Chinese counterpart. This is a mapping plan and source inventory, not a claim that all 833 rules have already been semantically mapped.
- Updated Architecture, Schema Contract, Protocol Roadmap, root Agent, and formal-design Agent to require Schema-first mapping and minimal changes. No source change was made to ca-schemas or nas-codec.
- Whole generic design acceptance is required before Rust implementation. A locally complete constructor or vertical slice is not an implementation gate. Lean remains optional future assurance.
- Chinese counterparts are complete for Architecture, Schema Contract, NAS Schema Mapping, and Protocol Roadmap. Other listed design translations remain pending, as recorded in the design index.

## 2026-12-28 — NAS framing inventory

[Workbook v1.11](../../../archive/zh-CN/validation/nas/inventory/README.zh-CN.md) preserves 54 historical tabs. [Field evidence](../../profiles/nas/inventory/framing.md) covers 669 declarations at ca-schemas 73b5a7c. [Proposed conversion](../../profiles/nas/nas-framing.md) identifies one wrapper boundary and four disputed maxima. Cite sheet 30 for current proof numbering. Sheet 15 uses different IDs. This is source evidence only. No proof, implementation or conformance status is promoted.

## 2026-12-28 — Grammar audit

[Contract](../../profiles/nas/grammar/options.md) · [833 rules](../../profiles/nas/grammar/rules.md) · [905 steps](../../profiles/nas/grammar/steps.md) · [1,323 references](../../profiles/nas/grammar/refs.md) · [Design](../../architecture/grammar-coverage.md)

Correction to the preceding snapshot. The wrapper already carries TO_ENVELOPE_END. The four disputed maxima remain separate. The rule-reference graph closes over 833 IDs. This does not close field dependencies or establish the proposed C2 and C6 extension contracts.
