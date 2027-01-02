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

<a id="lean-phase-one"></a>
## Language V1 · A2 and A3 evidence

**ACTIVE · 18 PARTIAL, 4 REVIEWED.** A3-COMMON-002, A3-COMMON-003, the restricted-interface A3-COMMON-018 and the explicit conditional T7 interface A3-COMMON-013 have passed independent review. The [current entry points](#lean-entry-points) supersede earlier progress descriptions below. The first six snapshots record the original Phase 1 scope. [#55](https://github.com/odango-chan/jiesheng-codec/issues/55) authorizes formal work at [32435381](https://github.com/odango-chan/jiesheng-codec/commit/324353811ead75630206fa61f230cd9049f1f6ea). See the [start rule](../formal-verification.md#proof-start), [language](../../language/language-design.md), [composition](../../architecture/grammar-coverage.md#composition) and [Semantic Contracts](../../language/semantic-contracts.md) §§1 and 4.2–4.4. [First successful replay](https://github.com/odango-chan/jiesheng-codec/actions/runs/52944827913) at [90eeb3b5](https://github.com/odango-chan/jiesheng-codec/commit/90eeb3b5dee5bd17ccd9fd991ed102d3f79c9e30) checked 16 reused and 30 new named results. The controls include finite examples. Check [#56](https://github.com/odango-chan/jiesheng-codec/pull/56) for subsequent head evidence. Each entry records a subresult of an existing row. None changes the claim count or transfers historical proof status.

- **A2-COMMON-001** · [Declarations](../../../../formal/lean/Declarations.lean) · `interpretation_exact`, `interpretation_unique`, `duplicate_rejected`, `explicit_defaults`, `constraint_intersection`. For one option identity at a fixed type, distinguish no rule from a default, reject two assignments and characterize intersection membership. The option grouping, legal types, full combination rules and import closure remain open.
- **A2-COMMON-003** · [Declarations](../../../../formal/lean/Declarations.lean) · `explicit_ancestor`, `above_root`, `local_missing`, `local_duplicate`, `unique_step`, `path_sound`, `path_complete`, `path_unique`. Given interned names, exact lexical stack, singular edges and readiness, paths resolve uniquely exactly when the step relation derives a result. Still derive the environment, guards, source locations and dependency acyclicity.
- **A3-COMMON-002** · [Wire](../../../../formal/lean/Wire.lean) · `advance_exact`, `advance_fails`, `emit_exact`, `take_exact`, `write_length`, `read_written`. Check the parent cap and physical bit length separately. Unsigned MSB writes also require a fitting value. Reads return the specified bit list. Still connect the list to all typed observations, prove the reverse identity, and cover other representations and error precedence.
- **A3-COMMON-003** · [Wire](../../../../formal/lean/Wire.lean) · `outside_frame`, `octet_owner`, `shared_octet_controls`. A successful write preserves bits outside its span. An MSB mask affects only its selected bit. Unique range ownership assumes coverage and disjointness by range value. Two equal ranges compare equal even if declared twice. Establish distinct declaration identities and their admission separately. General frame effects remain open.
- **A3-COMMON-006** · [Frames](../../../../formal/lean/Frames.lean) · `boundary_exact`, `measure_exact`, `length_bridge`. For positive scale and verified preceding envelope, The original result characterizes successful endpoints over naturals. See the guarded calculation below for order. Encode independently requires integral units. Agreement requires the same included extent and a fitting parent. Still cover directional measurements, other origins, remainder policies, assertions and A-F2.
- **A3-COMMON-004** · [Frames](../../../../formal/lean/Frames.lean) · `walk_exact`, `walk_append`, `exact_handoff`, `bounded_sequence`, `frame_controls`. Induct over child consumptions in one direction. Exact underfill rejects before the sibling. The empty fold preserves the cursor. The caller supplies successful child widths. Still thread values, checks, budgets, rollback and structured errors.

**A3-COMMON-003 · ordered groups (PARTIAL).** [Layout](../../../../formal/lean/Layout.lean) replays all eight proofs from NAS #152 `PlacementValidationProof.lean` (blob `909de54a44b8b3c70cd1616cb6e68e03d2e5759d`). For either direction, take the active ranges in evaluation order, including explicit spares, in relative bit coordinates. The finite natural-number fold rejects the first wrong start and supplies order, monotonicity, coverage and disjointness to `check_contiguous_unique_owner`. This transfers geometry only. It permits zero widths, has no parent cap and does not distinguish equal declarations. No diagnostic, charge or physical access is inferred. See [ordered groups](../../language/semantic-contracts.md#placement-invariant), [F03 and attached cases](#assurance-map) and A3-COMMON-002. Independent correspondence review pending.

**A2-COMMON-003 · value reads (PARTIAL).** [SourceDecl](../../../../formal/lean/SourceDecl.lean) derives a lookup environment from use-site member lists. `source_step` and `resolve_source` bridge the single-frame NAS results to a direct path judgment with guard inclusion, singular message descent and strict event ranks (§§1–2). `no_cycle` concerns only successful reads under one rank certificate. Still derive the expansion, stack, activation and schedule, check terminal types, imports and non-value reads. The controls include hidden ancestors and an unavailable producer.

**A2-COMMON-003 · same-name frames (PARTIAL).** [NameResolution](../../../../formal/lean/NameResolution.lean) records the independent verification of the earlier dictionary/`Nodup` concern. The concern is refuted: `Dictionary` interns each spelling to one symbol, while `membersOf` and `Lexical.lookup` resolve that symbol separately in each frame to a `FieldId`. `covers_two_same_named_messages`, `members_two_frames`, `node_names` and `same_token_two_field_ids` use a single `"cause"` spelling and symbol 42 for messages A and B, yet resolve frame 0 to field 0 and frame 1 to field 1. `case1_dictionary`, `case1_lookup` and the remaining `case2`–`case8` results cover shadowing, explicit ancestor reads, no implicit outward fallback, duplicate rejection, repeated-type occurrence paths and activation events, sibling/repeated-traversal rejection, and REF versus PRESENT availability. `token_exact`, `node_name`, `step_same_symbol_two_frames` and `shared_spelling_two_slots` state the general bridges. No global field-name `Nodup` restriction and no dictionary representation change are needed. Runtime activation guards, a direction-specific schedule, imports and non-value reads remain open, so the parent stays PARTIAL.

**A3-COMMON-002 · numeric slices (PARTIAL).** [Primitive](../../../../formal/lean/Primitive.lean) connects the NAS loop to a positional sum via `be_digits` and `digits_be`. `read_spec`, `write_spec` and both inverses include unaligned MSB fields inside a caller-supplied frame. Width-fit prevents truncation. Two's complement is conditional on that representation and positive width. See §§1, 4.2 and T2. Remaining work includes typed conversions, other orders, storage, denial and error priority.

**A3-COMMON-006 · reserved suffix (PARTIAL).** [Regions](../../../../formal/lean/Regions.lean) checks a minimum reserve, exact REST suffix, directional measurement and an optional active assertion including zero. `selected_handoff` uses the same chosen widths only. In §§4.4.2–5, `short_split` and `exact_split` bridge six NAS #152 results from LengthCountProof and LengthExactProof (blobs in source) with a fitting header and positive stride. Allowing one full element as excess gives two cuts. Still establish the independent tail policy, receive observation A-F2, expression evaluation, costs and failure order. All three modules await independent review.

**A3-COMMON-002/003 · byte coordinates (PARTIAL).** [Octets](../../../../formal/lean/Octets.lean) imports 23 NAS #152 results from GoByteIndexProof, GoByteUpdateProof and GoByteLoopProof (source blobs in module). With zero-based MSB indexing, `view_injective`, `put_agrees` and `get_agrees` relate bounded octet operations to the bit semantics and transfer both identities. Out-of-bounds raw defaults are never valid observations. The unaligned control crosses two octets. No Go source refinement or machine overflow claim. Review pending. [Initial numeric failure](https://github.com/odango-chan/jiesheng-codec/actions/runs/52969886820) left a residue modulo one at width zero. The base case now supplies the identity explicitly.

**A2-COMMON-001 · typed option leaves (PARTIAL).** [OptionGroups](../../../../formal/lean/OptionGroups.lean) checks the 18 RC1 extension hosts for pretyped occurrences with fixed visibility. `binding_exact`, `binding_exists`, `meaning_exact` and `collision` cover ordered grouping by owner, extension and path, including aliases and duplicate leaves. Raw typing, visibility construction, cross-option legality and import checks remain open.

**A2-COMMON-001 · independent legal author (PARTIAL).** [AuthorLegal](../../../../formal/lean/AuthorLegal.lean) defines `Author` as a raw `ClosureProgram.Input` plus `ChoiceUse.Evidence`; `Legal` checks `OptionTrees.certify`, deterministic `assemble`, `SchemaOwners.closed`, `ClosedDAG`, dispatch, `OrderedGroups.verified` and `groupBounds` without mentioning `load`, `Interprets`, `interpret` or `Admitted` in the predicate. `exists_admitted_of_legal` and `legal_of_admitted` prove `Legal a ↔ ∃ s, LinkedSchema.Admitted a.input a.evidence s`; hence legal authors have an interpretation (`exists_interpretation_of_legal`), interpretation is single-valued (`interpretation_unique`), and non-legality is exactly interpretation failure (`interpret_none_iff_not_legal`), with no admitted schema. Existing option, name and import results are reused via `legal_import_bindings`, `binding_unique`, `optionRead_exact`, `optionRead_collision` and `option_constraint_intersection`. `witness_legal`/`witness_exists` give a nonempty instance; `duplicate_rejected` and `conflict_rejected` reject concrete duplicate/conflicting assignments. The remaining A2-001 gap is the source-surface elaboration from raw author syntax/`AuthorFields` intents into an `Author` (input, requests, evidence) satisfying `Legal`, plus the broader cross-option/descriptor boundary; no existence result is assumed in `Legal` itself.

**A2-COMMON-001/002 · author spelling contract (PARTIAL).** [A2Contract](../../../../formal/lean/A2Contract.lean) composes `AuthorLegal` with `ProgramSpelling`: `legal_faithful_spelling` shows every legal abstract author has an interpretation schema and a printed request list that `interpret` maps back to exactly that schema under the same source/evidence; `author_contract` packages legal/existence equivalence, interpretation uniqueness, non-legal rejection and faithful spelling. `ProgramSpelling.reconstruct_admitted` supplies the printed requests. `legal_option_read_exact` ties a legal author's raw requests to `OptionGroups.readOne`/`Declarations.Meaning`: an option read equals the unique Valid/Binds items and the declared default/override meaning. `operand_origin_contract` also packages the common A2-003 REF/PRESENT source results: a successful binding preserves its mode, strict producer event rank, spelling, occurrence field and source message/field existence from `SchemaReads`; the underlying `ref_origin` separately establishes a legal promoted local value and domain. The remaining gap is the same independent source-surface elaboration from raw author syntax/`AuthorFields` intents into `Author`, plus full cross-option/descriptor boundaries and a direction-specific guard/activation schedule; no admission is assumed in `AuthorLegal.Legal`.

**A2-COMMON-001 · upstream authoring construction (PARTIAL).** [AuthorSource](../../../../formal/lean/AuthorSource.lean) defines `Authoring` from `AuthorFields.Environment`/intents and independently supplied source evidence; `requests`/`toInput` are functions of that data, not premises. `toAuthor_legal` proves `Legal s → AuthorLegal.Legal (toAuthor s)`; `contract`, `interpretation_exists`, `interpretation_unique` and `rejected` provide existence/uniqueness/rejection; `option_read_exact`, `absent_default`/`explicit_override`/`option_collision`/`constraint_intersection` cover default/override/constraint reads; `witness_*` and `duplicate_rejected`/`conflict_rejected` give nonempty and rejecting controls. The generated intent requests are now certified: `atomRequest_formed` and `atomRequests_certified` derive binding and `Formed` for every printed atom of a legal intent from `AuthorFields.Legal` and the visible spelling equation; `intentRequests_certified` and `intentsRequests_certified` lift this to each intent and to the whole field-request block; `requests_binds_of_header` attaches that block to the supplied header prefix, and `requests_valid_of_header` derives whole-list `OptionTrees.Valid` once the header declaration requests bind to formed items, a whole-list target `Binds` certificate is supplied (or obtained from `requests_binds_of_header`), and the source-level verification, root, route and singleton-separation conditions are supplied. `annotate_of_each`/`fields_annotate_of_field` derive the field annotation table from per-field `ClosureProgram.field` success, and `assembly_of_parts` constructs `Assembly` from the profile choice, enum/message annotation existence and per-field success rather than assuming the annotation table opaquely. The local payload-only native-field admission is now mechanized: under `IntentsMatch` (unique intent per declared field, exact coverage), `FieldsUnowned` (header requests own no declared field), `SiteAt` (supplied `SiteInfo` agrees with the intent's carrier/site/here/minimum and optional explicit presence), `DeclaredFromSource` and `externalUse = none`, `binds_filter_owner`/`requests_filter_owner` isolate each intent's bound items, `syntaxItems_atomItems` recovers the printed syntax, `components_intent` constructs `NativeFields.components` with empty FRAME/WHEN/DERIVE/LAYOUT, `field_local` derives `ClosureProgram.field = some (.localBody b)`, and `fields_admitted_of_source`/`assembly_of_source` produce the per-field admission and `Assembly`. The delegate branch now has an explicit `DelegateDecl`/`delegateRequests` model: `delegateRequests_bind` produces the `.delegate`/`.frame` items, `delegate_items_site`/`delegate_items_link` prove `DelegateRules.site`/`link`, and `field_delegate_of_link` derives `ClosureProgram.field = some (.delegated c)` from fit, `externalUse = some use`, the owner slice and a resolved contract. `requestsWithDelegates` appends delegate requests to `requests`; `byOwner_delegate_items` derives the exact two-item owner slice from the whole-list `Valid` binding when delegate owners are unique and disjoint from local intents and header owners, `delegate_items_formed` exposes `Formed` for both delegate items, and `field_delegate_of_valid` therefore removes the free owner-slice premise. `requestsWithDelegates_valid_of_parts` constructs the extended whole-list `Valid` from a local `Valid`, delegate `Binds`/routes/`Formed`, and combined singleton distinctness; `delegateAtomItem_formed`/`frameAtomItem_formed`/`delegate_items_formed_of_data` independently construct delegate/frame `Formed` from a nonempty delegate name and a typed frame tree (successor depth). `delegate_items_formed_of_resolved` composes `resolve_name_nonempty` and `frameTree_typed_of_load` so contract resolution plus a successful frame load directly produce both delegate `Formed` results; `delegates_binds` and `delegates_items_formed` build the delegate request block's whole-list `Binds`/`Formed` from per-delegate spelling and name/frame-typing conditions, and `requestsWithDelegates_valid_of_data` composes these with a local `Valid` at successor depth (leaving only delegate routes and combined singleton distinctness); `resolve_name_nonempty` derives the nonempty name from a resolved contract and `frameTree_typed_of_load` derives frame typing from a successful `FrameRules.load`. `toInputDelegates`/`toAuthorDelegates` build an author input with `requestsWithDelegates`, and `AssemblyDelegated`/`assemblyDelegated_of_assembly` transport deterministic assembly checks to that input; `toAuthorDelegates_legal` proves `AuthorLegal.Legal (toAuthorDelegates s delegates)` from extended `Valid`, closedness, delegated assembly, DAG/dispatch/ordered-group and group-check certificates. `byOwner_local_items_exact` recovers a local intent's owner slice from the extended `requestsWithDelegates` `Valid` when delegate owners are disjoint, and `field_local_with_delegates` derives the same `ClosureProgram.field = some (.localBody b)` local admission for local fields in the extended stream. `fields_admitted_mixed` branches on `externalUse` and combines `field_local_with_delegates` with `field_delegate_of_valid` to admit every declared field as either local or delegated; `field_toInputDelegates`/`assemblyDelegated_of_parts` then construct `AssemblyDelegated` from profile/enum/message and mixed per-field successes, and `assemblyDelegated_of_mixed` composes the mixed admission theorem directly with that assembly construction to obtain a delegated assembly with the chosen profile entry, eliminating a separately supplied per-field success premise; `assemblyDelegated_unique` shows any two delegated assemblies for the same source/items/delegates are equal because profile, enum, message and slot annotation are deterministic. `field_local_with_delegates`/`fields_admitted_mixed` now retain the local-body shape (`position`, `boundary`, `whenGuard`, `deriveValue` all `none` from `components_intent`); `scan_true_of_group_none`/`verified_delegates_of_shapes` and `verified_delegates_of_mixed` therefore derive `OrderedGroups.verified` for a delegated assembly from those mixed source premises, eliminating `horder` from `toAuthorDelegates_legal` whenever its assembly is obtained this way. `messageOrder_of_no_refs` witnesses `MessageOrder` for the no-message-reference fragment; `dispatch_of_root`/`dispatch_of_dispatch` derive `LinkedSchema.dispatch` for root-selected profiles and for dispatch tables with the exact entry-key domain. For ClosedDAG, `local_slot_element_of_mixed` attributes each local slot body to its intent element; `graph_verified_of_order` shows that a `MessageOrder` ranking function makes every message-graph edge point to a present message with strictly smaller rank, `closedDAG_of_imports_verified` converts verified imports to ClosedDAG, and `closedDAG_of_order`/`closedDAG_of_mixed` derive ClosedDAG for a delegated assembly, eliminating `hdag` under the explicit `MessageOrder` source condition (message references must be well-founded). For closedness, `expected_atomItem`/`expected_delegateAtomItem`/`expected_frameAtomItem` identify the exact expected field claim for local and delegate items; with `FieldFileAgrees`/`DelegateFileAgrees`, `expected_atomItem_mem_claims` and the delegate/frame membership lemmas place those expected claims in `claims s.source`. `ClaimsDistinct`/`ClaimsInClosure` and `closed_of_attribution` reduce `SchemaOwners.closed` to distinct claims, closure-file membership, and per-item claim attribution; header item attribution and deriving the source file/claim conditions remain open. ChoiceUse checks remain explicit; dispatch remains conditional on the selected mode and exact entry-key domain. Still open: replacing `Authoring.requests`/`Legal` themselves with the delegate-aware stream and constructing a standalone per-field selector/classification function from raw source (the admission decision itself is now covered by `fields_admitted_mixed`), deriving the delegate declarations/spelling/owner uniqueness/disjointness, `SiteAt`/contract resolution and `explicitPresence`/nonempty FRAME/WHEN/DERIVE/LAYOUT declarations from raw source syntax (not present in `AuthorFields.Intent`), header declarations/routes, and deriving `IntentsMatch`/`SiteAt`/`DeclaredFromSource` from raw source syntax; header declarations, routes, whole-list distinctness and the existing whole-list `OptionTrees.Valid` conjunct of `Authoring.Legal` are still explicit source evidence rather than generated from raw syntax. `Authoring.Legal` does not assume interpretation/load/admission, and the concrete witness proves only the single-field fragment; arbitrary source authoring therefore remains PARTIAL.

**A2-COMMON-001 · layered defaults and constraints (PARTIAL).** [Declarations](../../../../formal/lean/Declarations.lean) models one fixed typed option identity across multiple scopes with `Attach` (accepts predicate, explicit values, fallback), `agree` and `compose`. `compose_single` agrees with the single-layer `slot`; `compose_success_exact` gives a full iff for selecting `some (some x)`: every layer accepts `x`, and the source is either the sole explicit assignment with at most one fallback or the sole fallback when no explicit value exists. `compose_absent_exact` characterizes `some none` as no explicit value and no fallback. `compose_selected` isolates the forward implication, the converse is proved in `compose_success_exact`, and `compose_accepts` isolates the acceptance component; `compose_duplicate_explicit` rejects two explicit assignments even when equal; and `compose` rejects two or more fallback declarations even when identical (a stricter no-last-wins/simultaneous-source rule), with `agree_false_of_distinct`, `two_le_length_of_distinct_mem` and `compose_conflicting_fallbacks` covering distinct fallback values. This is a generic layer algebra, not a derivation from raw declarations or cross-option legality.

**A3-COMMON-004 · sequence traces (PARTIAL).** [Sequences](../../../../formal/lean/Sequences.lean) generalizes NAS #152 ErrorPropagationProof (blob in source) to staged state, accounting and ordered events. `run_ok_iff`, `first_failure`, `first_failure_prefix_unique` and `first_failure_unique` handle finite child lists for a fixed direction and fixed external responses: a failed run has a unique first failing step, its successful prefix, state and event prefix, and failure events, though not cross-constructor fault priority. `sequence_bounded`, `scope_ok` and `rollback` cover bounds and return behavior. Tail failure precedes exit checks. The caller still owes correct child bounds, accounting, diagnostics, nesting and recovery. See §§4.3–4.4, 6–7. Review pending for both modules. [Region proof failure](https://github.com/odango-chan/jiesheng-codec/actions/runs/52970001209) concerned reduction of the successful measure bind.

**A3-COMMON-002 · coordinates (PARTIAL).** [Coordinates](../../../../formal/lean/Coordinates.lean) uses frame-indexed offsets. `inverse`, `shift_preserves`, `convert_octets` and `aligned_iff` require caller-supplied live identities and limits (§§1.2–4). Source of the identities remains open.

**A3-COMMON-003 · occurrence and masks (PARTIAL).** [Masks](../../../../formal/lean/Masks.lean) uses list positions for declaration identity. `ownership` and `duplicate_rejected` bridge ordered ranges to active occurrences. `assemble_exact` and `pack_exact` check each bit column for exactly one active writer, including a false contribution. Reject a gap and two coincident assignments even when their bits agree. Still connect assigned masks to primary writers, saved views, checked assembly, accounting and frame rollback. Both modules await review. [Failed bind rewrite](https://github.com/odango-chan/jiesheng-codec/actions/runs/52970129034) is replaced by an explicit option bind.

**A3-COMMON-002/011 · receiver site (PARTIAL).** [Receive](../../../../formal/lean/Receive.lean) checks a scheduled MSB access with available dependencies, supplied grants or denial dimensions, and a validator. `precedence` and `checked_read` cover representability, tighter bound (physical truncation on a tie), read denial, validation denial and the code at the field start. Full accounting, path enrichment and cross-site priority remain open (§6.3, F08).

**A3-COMMON-004 · message edges (PARTIAL).** [Edges](../../../../formal/lean/Edges.lean) treats the lexical import and export maps as fixed. `call_ok`, `call_bound`, `call_fail` and `successor` connect a bounded child to its parent with staged state and ordered evidence. `release_peak` concerns one depth component. Edge admission, global charging and root lifting remain open (§§4.4.2, 4.9, 7.2). Both modules await review. [Mask proof failure](https://github.com/odango-chan/jiesheng-codec/actions/runs/52970298237) exposed an over-simplified empty tail and reversed conjunction order.

**A3-COMMON-003 · single acquisition (PARTIAL).** [Atomic](../../../../formal/lean/Atomic.lean) relates each bounded saved subview to its absolute wire slice. `admitted` and `sent` connect the checked columns to one MSB write and its external frame. The inputs are already scheduled. A four-bit buffer cannot supply an atomic eight-bit group. Remaining obligations include construction of the columns, path-dependent masks and budgeting.

**A2-COMMON-001 · BK-P1 and RG-P1 (PARTIAL).** [Catalogue](../../../../formal/lean/Catalogue.lean) checks nonzero identity for a fixed version with unique normalized keys. `inverse`, `block_stable` and `restriction_stable` apply to the full order before filtering. They do not establish name normalization, version selection or source provenance. These historical cases do not constrain unrelated declarations.

**A3-COMMON-006 · receive tails (PARTIAL).** [Residuals](../../../../formal/lean/Residuals.lean) covers retain and discard under a separately justified rule, complete physical window and child prefix. `close_exact`, `no_repair` and `handoff` preserve the child failure or close at the bounded end. Still derive authorization, charging, and independent send observations. Review pending. [Prior run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52970450313) exposed a redundant rewrite in the edge proof and premature commutation in the column proof.

**A2-COMMON-001/003 · imports (PARTIAL).** [Imports](../../../../formal/lean/Imports.lean) separates all-import closure from visibility through direct imports and public re-exports. On resolved edges with checked ranks, `route_exact`, `import_acyclic` and `bindings_stable` handle diamonds without multiplying declarations. `symbols_eq_singleton_iff_unique_visible` characterizes a singleton symbol table by existence and uniqueness of a visible declaration, given a verified graph, membership of the queried file in `g.files`, and nodup declarations; `singleton_of_nodup_forall` isolates the list step. File resolution, rank construction and versioning are separate obligations.

**A3-COMMON-006 · A-F2 (PARTIAL).** [Assertions](../../../../formal/lean/Assertions.lean) proves a first-ready filter and its concatenation law. Execution checks a supplied list of active spans. Independent review found these separate results do not establish that actual slot returns trigger the checks before the successor. `span_exact` and `all_ready` use actual endpoints and one evaluation-step budget. `directional_example` distinguishes a received three-unit span from a two-unit emission. Still derive span and readiness evidence from every constructor.

**A3-COMMON-012 · charge (PARTIAL).** [Budget](../../../../formal/lean/Budget.lean) checks the ordered eight dimensions of §§7.1–3 by subtraction. `grant`, `atomic_denial` and `within` compare against mathematical demand including holds and peaks. NAS unit-fuel traversal alone does not model simultaneous denials. Coverage deltas, holds, cleanup, whole prefixes, delegation and termination remain open. All three modules await review. [Prior run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52970655387) found an invalid recursive rewrite and a missing induction index.

**A3-COMMON-006 · independent review follow-up.** On [0d8f8e10](https://github.com/odango-chan/jiesheng-codec/commit/0d8f8e10b6fc0ba7d7e9f54288fe872481e6fea8) the original boundary formula formed a natural difference before envelope validation. The success equivalence did not prove ordering. The calculation now branches before subtraction and before multiplication. `bad_envelope` and `guarded_product` cover the rejected envelope and safe product respectively. On [ab02a721](https://github.com/odango-chan/jiesheng-codec/commit/ab02a721449a5885e39c127fcaab1ac3ef993f12) the internal tail action required a physical window. An empty input with cap one and an empty successful child shows why. `Residuals.checked` now validates the window before entry. See `truncated`, `empty_window_control` and `checked_handoff`. The outer site supplies diagnostics. Independent review of [7d32b87d](https://github.com/odango-chan/jiesheng-codec/commit/7d32b87d013635d7f5b12c19ee9d1f6b10d8b51b) confirmed the envelope change. The [empty-window control](https://github.com/odango-chan/jiesheng-codec/actions/runs/52971027247) required a closed arithmetic goal before decision. Re-review confirmed the regression and both audits at 36bb59c9. [Assertions build](https://github.com/odango-chan/jiesheng-codec/actions/runs/52970870176) required removing an unused simplification argument.

**Verified checkpoint · [36bb59c9](https://github.com/odango-chan/jiesheng-codec/commit/36bb59c91620f2231cf020f9d472bf748f4fa754).** [Lean](https://github.com/odango-chan/jiesheng-codec/actions/runs/52971175936) passed the empty-window regression, 232 named results and the environment audit of 851 theorem names (including generated declarations) in 21 modules. Keep the initial 30 V1 results in the new category. Of the 232, 53 are direct NAS extractions, 23 bridge or generalize NAS evidence (SourceDecl 2, Primitive 9, Regions 2, Octets 6, Sequences 2, Masks 2), and 156 are new. [Documentation](https://github.com/odango-chan/jiesheng-codec/actions/runs/52971175824) · [Schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/52971175836). Independent review through 7d32b87d checked the 53 historical signatures and found no change to frozen semantics. The six priority rows remain partial. Review the physical-window regression and A-F2 scheduling again.

**A2-COMMON-001/002 · field forms (PARTIAL).** [Types](../../../../formal/lean/Types.lean) recovers local elements by carrier under the [type contract](../../language/type-system.md). `interpretation_exact` and `rejection_exact` check agreement of the complete local option record. `faithful_slot` and `faithful_list` construct spellings for locally legal fields with supplied parameters. Remaining work includes global combinations, references, repeated parameters and all attached authoring cases. No claim about the PB implementation.

**A3-COMMON-008 · physical count and marker (PARTIAL).** [Counted](../../../../formal/lean/Counted.lean) checks a direct count against the declared domain, selected list, lower bounds and active suffix. `walk_exact` and `prefix_reserve` use independently framed widths. [Marker](../../../../formal/lean/Marker.lean) checks the whole admitted probe window at each boundary. `seek_iff`, `final_probe` and `short_probe` include the final probe and short input. Mapped counts, item scheduling, effective projections, charging and owner admission remain open (§§4.7–4.7.2, F05, R3).

**A3-COMMON-012 · schedule prefixes (PARTIAL).** [Prefixes](../../../../formal/lean/Prefixes.lean) evaluates a finite logical schedule independent of limits. Releases must be legal and separately authorized. `success_iff`, `prefix_bound` and `denied_iff` relate componentwise maxima to the exact completed prefix and first refusal. The peak control distinguishes siblings from nesting. Still derive the schedule, coverage, releases and recursive descent from actual constructors. These additions await independent review.

**A3-COMMON-006 · A-F2 scheduling follow-up.** [Returns](../../../../formal/lean/Returns.lean) records each slot return, filters bindings in declaration order and checks the recorded spans before the successor. `actual_return`, `checked_handoff`, `no_successor` and `before_commit` separate a failed child, failed comparison and successful exit. The later-carrier control distinguishes mismatch, exhaustion and success. The active slots and valid binding indices are supplied. Remaining work includes history invariants and full accounting. Re-review pending.

**A3-COMMON-006 · history (PARTIAL).** [Scheduled](../../../../formal/lean/Scheduled.lean) inducts over the scheduled slot list. `commit_requires_assertions` requires in-range binding indices and positive units. It recovers the actual target equation for every active binding before publication. `failed_return` propagates the error and discards staged effects. Independent review of a6281ad0 confirmed the local scheduling link, subject to the stated external assumptions.

**A2-COMMON-004 · typed omission (PARTIAL).** [Expansion](../../../../formal/lean/Expansion.lean) supplies one omitted element fact from an exact version, owner, field and role. `expand_none_iff` characterizes rejection as lacking exactly one supplied fact or failing the carrier, legality or use check; `sequence_none_iff` and `program_none_iff` witness a failing expansion or parse at some input call. `sequence_first_none` and `program_first_failure` strengthen this to an explicit first failing call: every earlier call has a successful expansion/parse and therefore a `Denotes` result, and the failing call records either a failed expansion or a successful expansion followed by failed parsing; no cross-stage causal priority beyond that call-local distinction is asserted. `program_exact` checks the ordered declarations after explicit expansion and reinterpretation. `all_observations` is limited to observations of those declarations. No general rewrite beyond this fact, protocol library selection or implicit inference is justified. See A2-COMMON-001/003, RB-P1 and SY-P2.

**A3-COMMON-002 · bit storage (PARTIAL).** [BitSlice](../../../../formal/lean/BitSlice.lean) handles arbitrary logical lengths, physical octets, zero low padding and the external frame under §4.2.1. `canonical`, `decoded` and `encoded` separate the directions before composing `replay` and `recovered`. Entry, resource charging and typed constraints remain open. All three modules await review. [Earlier failure](https://github.com/odango-chan/jiesheng-codec/actions/runs/52971456063) included syntax, zero-width count arithmetic, a marker conjunction and an unused return simplification.

**A3-COMMON-002/012 · coverage (PARTIAL).** [SliceStep](../../../../formal/lean/SliceStep.lean) charges a single scheduled copy after entry and address checks. `fresh_exact`, `no_rebill`, `retry_work` and `denied` connect newly covered octets to a bit interval and preserve work on retry. The caller supplies allocation and live costs. Global reconciliation remains open.

**A2-COMMON-003 · operands (PARTIAL).** [Lexical](../../../../formal/lean/Lexical.lean) derives a stack from singular calls, then distinguishes the scalar REF event from PRESENT activation in `lookup_exact` and `type_and_event`. Still derive activation guards, occurrence paths for repeats and a direction-specific schedule.

**A3-COMMON-008/009 · projection (PARTIAL).** [Occurrences](../../../../formal/lean/Occurrences.lean) fixes a slot namespace and legal dispositions for physical items. `stable`, `skip_no_promotion` and `distinct_indices` establish value order and separately identify unfiltered physical positions, counting a skipped item for First(N). The recovery rule, certified bounds and charges are separate obligations.

**A3-COMMON-005/016 · complete keys (PARTIAL).** [Decision](../../../../formal/lean/Decision.lean) generalizes two NAS #152 BranchSelectionProof results from tag membership and all-false to `hit` and `miss` on scoped rows (blob in source). After all required components are available, use the admitted explicit order or disjoint reachable predicates. `unordered` checks membership for the latter. `paid`, `denied` and `decided` characterize every evaluation-step cut including an empty table. An unavailable key never enters this operation. Still connect column acquisition, complement, inverse, payload and unique edge. See §§4.5 and 4.12, R2. These additions await review. [Prior run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52971690665) exposed zero-stride and byte-view proof failures.

**A3-COMMON-005/016 · A-F1 and R1 (PARTIAL).** [Inverse](../../../../formal/lean/Inverse.lean) relates priority and complement to the chosen edge. `index_exact` uses typed identity, retained keys and independent evidence. `send_key` adds payload validity separately. The controls include an EMPTY at key zero and a candidate surviving a later payload rejection. Load, alias selection and charged inverse execution remain open.

**A3-COMMON-002/010 · saved bytes (PARTIAL).** [ByteSpan](../../../../formal/lean/ByteSpan.lean) derives complete octet copy identities at arbitrary starting offsets from the saved slice and packed view. `preserved` and `transmitted` apply only to a fixed or independently framed preserved payload. No disclosure rights, discard policy or C10 response is inferred.

**A3-COMMON-009 · local recovery (PARTIAL).** [Recovery](../../../../formal/lean/Recovery.lean) assumes a resolved scoped item, a classified fault, independent bound and supplied accounting. `propagates`, `no_permission`, `denial` and `skipped_frame` cover terminal propagation and authorized paid omission. Classification, authorization priority and end derivation still need composition. Independent review pending. [Prior run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52971892377) found a reserved identifier and a guard quantifier left by simplification.

**A3-COMMON-005/016 · R2 (PARTIAL).** [Forward](../../../../formal/lean/Forward.lean) takes checked evidence before an inverse event and a prebound singleton representative. `singleton` uses the structural index to show the forward probe hands off to its edge. `refused` and `forward_paid` locate denial at any remaining step budget. The inverse event is separate even with no candidate. `delivered` covers receive and send with a total complement policy. Still connect measurement, emission, key ownership and alias normalization.

**A3-COMMON-008/009 · END (PARTIAL).** [Exhaustion](../../../../formal/lean/Exhaustion.lean) uses the admitted positive minimum, residual threshold, verified cap and finite physical limit. `no_retry`, `exact_end` and `decrease` check terminal tails and successful physical progress with a bounded item action. An authorized discard records the span without reading the payload. Remaining work includes admission, full scheduling and cancellation effects.

**A2-COMMON-001/002 · explicit declarations (PARTIAL).** [Spellings](../../../../formal/lean/Spellings.lean) connects seven typed field extensions through visibility, host checks and ordered grouping to a recovered element and use. `resolves_of_unique_visible` derives the spelling table from verified imports, visible-declaration existence/uniqueness, nodup declarations and membership of the queried file in `g.files`; `visible_binding` carries that visibility premise to explicit binding/extraction, and `visible_field` constructs a raw spelling for any locally legal element/use under the same verified closure. `explicit_witness` provides a nonempty import fixture for arbitrary local parameters. `duplicate_width` rejects two width assignments. The other extensions and global constraints remain open. Independent review pending for these additions.

**Verified checkpoint · [1d0e70ba](https://github.com/odango-chan/jiesheng-codec/commit/1d0e70ba5b99ba67b757be343f251201fa444e0b).** [Lean](https://github.com/odango-chan/jiesheng-codec/actions/runs/52972299093) checked 384 named results in 39 modules and audited 1,810 theorem names including generated proofs. [Docs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52972298785) and [Schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/52972298746) passed. Direct NAS 53, bridges and generalizations 30 including Decision 2 and ByteSpan 5, new 301. Review through a6281ad0 does not cover the three modules added in this checkpoint.

**A3-COMMON-009 · review follow-up.** [Projection](../../../../formal/lean/Projection.lean) numbers the physical ledger before filtering. Skip then keep and keep then skip may project to the same value list. `gaps` distinguishes physical positions one and zero. `values` and `original_index` link each retained pair back to its source occurrence. Re-review pending.

**A2-COMMON-001/002 · profile and message hosts (PARTIAL).** [Headers](../../../../formal/lean/Headers.lean) checks uniqueness across a resolved import closure, RC1, ROOT versus DISPATCH, and a bare choice versus an explicit product. `legal_spelling` and `message_exact` leave names, table entries and check contents to separate validators.

**A3-COMMON-008/009 · COUNT MAP (PARTIAL).** [Mapped](../../../../formal/lean/Mapped.lean) separates the code, logical count, physical count and effective SIZE under fixed directional maps. `resolve_iff`, `sender` and `receiver` assume independently admitted keys and completed occurrences. Remaining work includes derivation of feasible rows and complete termination cases.

**A3-COMMON-010/012 · sub-budget (PARTIAL).** [Reserve](../../../../formal/lean/Reserve.lean) reserves the allowance and one handoff, reconciles certified incremental usage once, and releases child occupancy. `attained`, `reconciled`, `precise` and `conservative` distinguish measured peaks from a marked full upper bound for unverifiable reports (§§4.11, 7.3). Caller-supplied enforcement, coverage, retained buffers, responses and rollback remain separate. These additions await review.

**A3-COMMON-007/014 · guarded reads (PARTIAL).** [NasPresence](../../../../formal/lean/NasPresence.lean) rechecks the unknown and biconditional results of NAS #152 ConditionPresenceProof, blob `8e1527e7ed24d0302e3aee7b30afbf26329b081f`. [Guards](../../../../formal/lean/Guards.lean) uses only that truth table for a known or missing wire condition (`send_presence`, `unknown_stops`). The historical evaluator can mask a missing left operand and is excluded. `declared_only`, `replay` and `noninterference` use scoped Boolean facts, short-circuit evaluation and a read-step budget. Complete scheduling, operators and dynamic instance construction remain open (§4.6).

**A3-COMMON-015 · joint extent (PARTIAL).** [Extents](../../../../formal/lean/Extents.lean) computes finite length sets relative to complete shared assignments and supplied realizable wire families. `exact_iff`, `witnessed_maximum` and `reconstruct` connect products, alternatives, guards and bounds to actual fragments. `repeated_emits` represents an n-fold repeated shape as a finite product and proves any n emitting child fragments concatenate to an emission of that repeated shape; `repeated_reconstruct` gives the converse decomposition of every actual emission into exactly n emitting child fragments. This covers the repeat algebra both directions only, not universal constructor lowering. The controls preserve holes and exclude incompatible choices. Still derive complete valuations and leaf families for every admitted form including repetition (§4.4.3, EX-P2, JS-P3), use-site independence and the BK-related profile/coverage premises.

**A3-COMMON-010 · selected calls (PARTIAL).** [Delegate](../../../../formal/lean/Delegate.lean) assumes a fixed enforceable staged interface. `finish_cases` and `call_cases` exhaust the delegate outcomes: budget exhaustion before invocation (zero calls, unchanged book), unverifiable usage (`badUsage`, conservative status), wrong type, out-of-range error offset, checked child error, wrong extent and staged success, each with its exact book/status/call count. `isolated`, `selected`, `success_iff` and `unverified` cover a private input slice, handoff after reservation, typed exact responses, offset checks and uncertified usage. The external implementation, selection and binding completeness, Handoff output commit, measurement reuse and full rollback composition remain separate. Review pending. [Prior failure](https://github.com/odango-chan/jiesheng-codec/actions/runs/52972608855) was an extra tactic after peak simplification.

**A3-COMMON-001 · conditional lifting (PARTIAL).** [Lifting](../../../../formal/lean/Lifting.lean) proves [§8.4](../../language/semantic-contracts.md#constructor-lift) for a common well-founded order. `lift_all` requires exact first-step correspondence, nonempty enabled actions, valid terminal exits, entry, frame links and postcondition transfer for every successor. It constructs a finite run, rules out stuck and infinite runs and establishes the postcondition on every completed run. `every_transfer` realizes each enabled successor. Events use absolute positions and ledger baselines. This leaves the local and rank obligations of the constructors, concrete root, direction and mode instantiations open.

**A3-COMMON-015 · independence (PARTIAL).** [Feasibility](../../../../formal/lean/Feasibility.lean) removes the tested premise from a fixed constraint table. `maximum_without` and `deletion_test` require that the candidate domain and leaf families are independent of this premise. Still justify that independence for use sites.

**A3-COMMON-014 · schedules (PARTIAL).** [Causal](../../../../formal/lean/Causal.lean) checks finite ordered Boolean producers in one guarded context. `schedule_progress` uses prior availability and sufficient read steps. `causal_replay` uses the actual reads at arbitrary budgets. `unique_target` relates the chosen row to the effective domain. Dynamic calls, forward reads, measurement and repeated instances remain open.

**A3-COMMON-014 · causal contract (PARTIAL).** [CausalContract](../../../../formal/lean/CausalContract.lean) packages the existing finite causal schedule and decision results. `schedule_contract` proves that certified, ready, sufficiently-funded execution completes every guard with the same list length, satisfies `Publication.Ordered`, has no `EdgePath` cycle, and gives every read an earlier rank than its output; `decision_contract` proves equal `decideRows` results and unique effective rows for two stores agreeing on the actually read facts; `stable_decision_contract` applies the same uniqueness under evidence extension with settled guards. [ContinuationContract](../../../../formal/lean/ContinuationContract.lean) adds the EX-P4 abstract continuation compatibility: programs with equal `Funding.reference` produce equal reference and actual execution through any continuation stack for every limit/book, and have equivalent prefix-admission conditions. Dynamic calls, typed expression evaluation, forward reads, measurement and repeated-instance/root derivation remain open; no parent promotion is implied.

**A3-COMMON-002 · scalar orders (PARTIAL).** [ScalarOrder](../../../../formal/lean/ScalarOrder.lean) uses field-relative chunks, little-endian reversal only on whole octets, and a short last chunk for bit order. `put_spec` and `get_spec` precede the two conditional identities. The type constraints and charging are separate layers of the proof. Independent review pending for these additions. [Prior run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52972797739) required an explicit list index type and reduction of the selected reply case before splitting.

**A3-COMMON-001/011 · finite scheduled root (PARTIAL).** [Root](../../../../formal/lean/Root.lean) instantiates the lifting lemma for concrete successive transfers of the staged [sequence](../../../../formal/lean/Sequences.lean). `enabled` compares a rule relation with one executable step. `local_rule` transfers exact success paths and first failure prefixes, including rollback to the original staged state with surviving charges. `root_safe` uses pending list length even at a zero-width step. Each action must be total and locally bounded. Construction of the list and the internal transitions of dynamically selected actions remain obligations.

**A3-COMMON-015 · composition (PARTIAL).** [Partitions](../../../../formal/lean/Partitions.lean) uses `partition` to bridge NAS ordered layout to actual positive and empty fragments. `measured` and `attainable` connect count-indexed products to lengths under supplied constraints and a suffix. The physical occurrences are still inputs.

**A3-COMMON-014 · bounded carrier (PARTIAL).** [Lookahead](../../../../formal/lean/Lookahead.lean) checks a non-advancing probe of an independently certified first carrier. `owner_handoff`, `emitted_view` and `suffix_independent` use the same bounded window. Still derive the certificate, charge and measure sequence. Review pending. [Earlier run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52973007621) left a quantified complement and a truth goal.

**A3-COMMON-002 · typed conversion (PARTIAL).** [Scalars](../../../../formal/lean/Scalars.lean) ties interpreted local declarations to wire code rows, signed values, Boolean restrictions and unsigned bounds. `coverage`, `send_spec`, `read_spec` and `admitted` precede or qualify the conditional inverses. Still connect validators to full scheduled error paths.

**A3-COMMON-007 · optional results (PARTIAL).** [Project](../../../../formal/lean/Project.lean) connects a resolved direct guard to a present child or an absent slot. `no_child`, `reject_mismatch`, `child_return` and `child_unwind` preserve the actual guard evidence and remaining read steps. Excluded physical occurrences follow the distinct C6 rules.

**A3-COMMON-017 · ordered predicates (PARTIAL).** [Pairs](../../../../formal/lean/Pairs.lean) characterizes directional implication and adjacent pairs including the terminal cut (`pairing`, `first_bad`). [Matches](../../../../formal/lean/Matches.lean) checks path order, saturation and summary merging with a total predicate on reached values (`scan_exact`, `merge_paths`, `merge_count`). Full expression failures, path resolution, budget cuts and scope exit composition remain open (§§4.3.1–2).

**A3-COMMON-013 · T7 (REVIEWED at the explicit conditional interface).** [RoundTrip](../../../../formal/lean/RoundTrip.lean) derives both cycles from independent directional existence, domain closure and conservation of the same observation. `normalized_value_cycle` proves the value round trip only for a supplied normalized domain: `Normal` is an assumption, decoding is assumed to land in it and `separates` assumes its values are determined by the observation; no normalizer is constructed. `CanonicalWire`/`canonical_wire_cycle` assume a supplied canonicalizer and show that a readable fixed point returns the canonical wire image, that all encodings of its decoded value have that image, and that any fixed-point encoding equals it; noncanonical encodings remain permitted. `encodings_equivalent` separately proves that all encodings of one sendable value share the declared wire observation. `conditional_roundtrip` is the single parent-facing theorem conjoining the normalized-value, canonical fixed-point and common-observation results for a supplied `Compatible` pair, `Normal`, decode/separation assumptions and supplied canonicalizer; it neither constructs a normalization/canonicalization relation nor proves T7 for concrete constructors or the successful root. `product_normalized_value_cycle` and `product_canonical_wire` are reviewed corollaries for independent products; `wire_counterexample` has two spellings with one retained meaning. NAS MessageRoundTripProof and TwoFieldRoundTripProof use fixed octet shapes, so their inverses cannot supply general compatibility. T5/T6, concrete constructor instantiation, normalizer/canonicalizer existence, successful root compatibility and A7 execution round-trip remain explicit external dependencies; the REVIEWED status applies only to the conditional A3 interface above, not unconditional T7 or a full codec. [Prior failure](https://github.com/odango-chan/jiesheng-codec/actions/runs/52973207111) involved an inaccessible trace binder and opposing list rewrites.

**A3-COMMON-007/014 · prior facts (PARTIAL).** [Publication](../../../../formal/lean/Publication.lean) derives event ranks and acyclicity from checked producers. [Evidence](../../../../formal/lean/Evidence.lean) proves decision stability under completion of pending facts and branch join. See `guard_read_before`, `acyclic`, `incompatible_actions` and `prior_instance`. The schedule and path identities must still be derived.

**A3-COMMON-017 · charged visits (PARTIAL).** [Visits](../../../../formal/lean/Visits.lean) models one atomic predicate fee per reached item. [Witnesses](../../../../formal/lean/Witnesses.lean) preserves the first path of each forbidden component and orders diagnostics by traversal. See `before_test`, `first_excess` and `witness_order`. Multi-event predicates and extraction remain open.

**A3-COMMON-018 · restricted interface (PARTIAL).** [Separation](../../../../formal/lean/Separation.lean) fixes all local operations while varying the response environment. `independent` and `c10` use structural induction and two actual staged observations of byte 02. The other constructor distinctions and correspondence with all admitted continuations remain open. IR-P6 is conditional and outside the freeze gate. Independent review pending for these additions. [Earlier failure](https://github.com/odango-chan/jiesheng-codec/actions/runs/52973429621) involved type inference, list rewriting and Boolean counting.

**A2-COMMON-004 and A3-COMMON-001/007/017 (PARTIAL).** [Derivation](../../../../formal/lean/Derivation.lean) proves the NI-P7 fixed-window step under explicit agreement on a unique rule, unit and width. NI-P2, SC-P2 domain equivalence and QM-P2 ambiguity remain open for that versioned extent, including checked positive strides and send measurement. [Conditional](../../../../formal/lean/Conditional.lean) composes a guarded scalar with the root bound in both directions. [Downward](../../../../formal/lean/Downward.lean) isolates path selection for FM-P2–5, without proving single contribution on recovery or measure/emit, on a resolved completed owner tree with physical coordinates, explicit absent-as-empty and unavailable facts. [Exits](../../../../formal/lean/Exits.lean) places checks over materialized projections in exit order with visit budgets and rollback. Dynamic extent derivation, general nested calls and charging the complete path evaluation remain open. Run 52973783996 exposed a residual empty-list append in Publication.check_append. The induction now simplifies that term explicitly.

**A3-COMMON-001/006/008/011/012 and A2-COMMON-004 (PARTIAL).** [Transaction](../../../../formal/lean/Transaction.lean) adds a publication gate to Root for supplied input or independently measured output. It rules out the reviewer's empty-plan counterexample at cap 8, rules out a partial octet and proves that local cumulative and peak preservation composes on either outcome. [Dynamic](../../../../formal/lean/Dynamic.lean) narrows C3 and counted C6 calls with a budgeted boundary or attempt. For a sound child, `invoke_abort`, `frame_abort` and `counted_abort` show that every failure publishes the original fault, unwinds to the original staged state with exactly the failure book, and preserves the initial book's non-peak current and high-water charges (`Transaction.Keeps`); `frame_child_failure` exposes a failed inner child after the outer boundary charge, and `nested_frame_failure` preserves that fault and trace through two paid frames while the outer unwind restores the pre-frame staged state and retains the actual child-returned failure book. It does not claim a charge-preservation invariant for that nested case. `frame_failure_cases` exhausts every ordinary frame failure with exact fault, book and event prefix: boundary denial, invalid boundary, child failure, child endpoint invariant failure or trailing child data; the successful endpoint is not part of that failure disjunction. `wrap_sound` and `wrap_abort` extend soundness, exact unwind and `Transaction.Keeps` to any finite stack of enclosing frames. `FramePath` records the successive endpoint and paid-scan premises; `wrap_failure` proves that an inner failure keeps its fault and trace after one boundary event per frame in outer-to-inner order, and `wrap_control` supplies a concrete two-frame nonempty witness. Proving the charge invariant for each child and implementing the whole schedule remain separate obligations. [Ranges](../../../../formal/lean/Ranges.lean) checks resolved contiguous member blocks and expansion budgets. [Anchors](../../../../formal/lean/Anchors.lean) checks removal of a redundant anchor in the historical BT-P2 static packing experiment, with no new V1 inference permission.

**Independent checkpoint at [57ab23df](https://github.com/odango-chan/jiesheng-codec/commit/57ab23df879181305fd5287434d117f4d5177f7d).** [Lean 52974113246](https://github.com/odango-chan/jiesheng-codec/actions/runs/52974113246), [docs 52974113139](https://github.com/odango-chan/jiesheng-codec/actions/runs/52974113139) and [schema 52974113144](https://github.com/odango-chan/jiesheng-codec/actions/runs/52974113144) passed with 588 named and 2,764 compiled theorems. Independent review confirmed the physical-index fix and the two presence signatures. It flagged unproved external usage, absent branches versus inadmissible worlds, and the need for nonconstant T7 instances. These and the expanded root require follow-up.

**A3-COMMON-010/012 and A2-COMMON-004 (PARTIAL).** [Metered](../../../../formal/lean/Metered.lean) replaces an unverified numeric report with replay from an isolated child ledger. Under the explicit external trace fidelity and legal release contract, accepted evidence satisfies every prefix bound. Unavailable or over-budget traces settle conservatively. [Associations](../../../../formal/lean/Associations.lean) proves common-marker factoring, unique discriminator read intersection and ordered singleton tests for resolved arms. Descriptor provenance and action semantics remain separate. Run 52974444066 exposed three Transaction proof elaboration errors. The repaired proof uses explicit gate reduction, prefix accounting and the peak inequality. The clean driver schedules independent imports concurrently and still checks every module.

**A3-COMMON-010/012 and A2-COMMON-004 (PARTIAL), A3-COMMON-013 (REVIEWED).** [Handoff](../../../../formal/lean/Handoff.lean) stages typed private output and checked slices behind a reservation, with path, failed cut, release and no refund. `finished_cases` and `step_cases` now exhaust every Handoff step outcome: bound fault, budget exhaustion, conservative `usage` failure, `invalid`, mapped child error, or successful staged typed output with the exact log entry and post-state, under the step's fit/scan conditions. `step_matches_call` aligns Handoff.step with `Delegate.call` under the same `Fit` and binding response: both either exhaust at the same dimension or reduce to the same `Delegate.finish` result before Handoff applies its binding stage and maps the result. The selected binding and parent coverage costs are separate premises. Dynamic.invoke_sound and counted_sound carry that ledger invariant into nested exact frames for actions with compatible event types. [ScalarCycle](../../../../formal/lean/ScalarCycle.lean) instantiates T7 on the actual ordered bits of a legal scalar and separates re-encoding in another context from whole-buffer equality. [Relations](../../../../formal/lean/Relations.lean) restores split conditions on complete metadata assignments. Its cell_exact bridges four further verbatim NAS #152 ConditionPresenceProof results (blob 8e1527e7ed24d0302e3aee7b30afbf26329b081f, check_presence_necessary_only_absent, check_presence_necessary_only_present_iff, check_presence_sufficient_only_true_iff and check_presence_sufficient_only_false_optional). They have no runtime state, effect, error or termination premise and never choose a wire action. Run 52974671247 exposed unreduced option and list cases in Metered and Associations, now reduced before case analysis.

**A3-COMMON-002/003/011/012/013/015 (PARTIAL).** [Funding](../../../../formal/lean/Funding.lean) derives refusal at the first unaffordable action from independent continuation evaluation for all limits. A finite source derivation supplies local choices, terminal faults and charges. The two-output control excludes both fabricated output and unconditional failure. Connecting every constructor to this schedule is still open. [Adjacent](../../../../formal/lean/Adjacent.lean) composes the scalar, BitSlice and byte content laws in a single buffer at actual returns. This does not split an atomic access. Extents.joined_exact considers finite shared valuations, with distinct witnesses for disabled worlds and zero-width absence. Run 52974912272 required rewriting a negative settlement test inside the exact-status hypothesis.

**A3-COMMON-018, A3-COMMON-003 and A2-COMMON-004 (PARTIAL).** [Basis](../../../../formal/lean/Basis.lean) separates C1/C2/C3/C4/C6 under an explicit projection of successful traces to structural primary sites, effective bounds and paid attempts. It admits arbitrary branch choices and iteration counts. Moving an equivalent action behind an interface violates these restrictions. Correspondence with admitted execution contexts still needs review. [GroupMask](../../../../formal/lean/GroupMask.lean) derives per-bit primary masks including spare and zero bits, assembly and shared read-only views from ordered member payloads. [Templates](../../../../formal/lean/Templates.lean) covers typed historical surface and common-header order, not extension resolution. Dynamic.paid_frame_iff factors a narrowed counted path into actual returns and fees. Run 52975077044 required explicit width and length rewrites for two Adjacent goals.

**A3-COMMON-011/012 and A2-COMMON-004 (PARTIAL).** [Diagnosis](../../../../formal/lean/Diagnosis.lean) resolves pending candidates by loaded rank, physical position and stable rule at the designated decision point. A finite schedule stops on unsafe bounds or a denied charge before calling the corresponding detector. Fault collection, extent and authorization remain constructor obligations. [Programs](../../../../formal/lean/Programs.lean) relates guarded expansion to unique visits on a fixed fact snapshot, including paid failures. GroupMask.member_inverse links a saved group view to scalar recovery. Run 52975325475 exposed list indexing, implicit types and proof parsing errors in GroupMask, Basis and Templates.

**Independent checkpoint and remediation.** At [29d8c625](https://github.com/odango-chan/jiesheng-codec/commit/29d8c62531bc94fa4e96c20f452db637e0258dca) [Lean 52975508902](https://github.com/odango-chan/jiesheng-codec/actions/runs/52975508902), [docs 52975508878](https://github.com/odango-chan/jiesheng-codec/actions/runs/52975508878) and [schema 52975508891](https://github.com/odango-chan/jiesheng-codec/actions/runs/52975508891) passed (735 named, 3,541 environment theorems). Review nevertheless found that encode 2 could stage C0 over a one-bit site in 00 while reporting one bit. Handoff.Binding now indexes the site width. The send_frame and width_controls regressions distinguish a one-bit 80 from C0 and reject short output. Basis.Trace now admits C6 suffix narrowing (first cap 8, second 16). The C3 witness requires no attempted iterations. The bounded C6 witness uses one charged attempt. The unbounded Nat family alone makes no claim about finite V1 domains. Awaiting independent recheck.

**A3-COMMON-016 and A2-COMMON-004 (PARTIAL).** [ObjectRows](../../../../formal/lean/ObjectRows.lean) fixes a resolved binding and proves the priority-aware masked tuple lookup against same-row membership, including checked complement and independent component absence. `lookup_malformed_iff` and `lookup_miss_iff` complete the malformed/miss lookup outcomes; `send_exact` connects send candidates to the chosen row and payload; and `object_correspondence` packages malformed/miss/chosen lookup, send anchoring and the paid forward handoff equation under one parent-facing statement. `MaskFits`, `RowsFits`, `IdsDistinct`, `DomainSound`, `EvidenceSound`, `ArmBound`, `WritableRows`, `Admitted` and `SendAdmitted` make static binding and send-writability conditions explicit; `chosen_send_permits` derives `permits` for a chosen payload, `admitted_send_exact` removes the free `within` premise and `admitted_object_correspondence` packages the same parent-facing statement under `Admitted`. `lookup_chosen_unique`, `chosen_edge_exact` and `admitted_object_closure` give the unique lookup answer and exact chosen-edge correspondence for keys in the admitted domain; this is answer uniqueness, not global single-consumer uniqueness. [BoundRows](../../../../formal/lean/BoundRows.lean) adds `Supplied`, `evaluated_exact`, `executed_send_exact` and `admitted_execution_contract`: under `SendAdmitted`, supplied key/evidence and the independent child contract, evaluation of a physical `Instance` at `s.whereAt` is exactly absence or a chosen row plus payload, with index membership; `two_paths` shows that one lookup answer can be consumed at two distinct physical paths. `BoundRows.visits` and `funded` preserve the full ordered visit list under prefix specialization. [ObjectAdmission](../../../../formal/lean/ObjectAdmission.lean) adds the A2→A3 row-lowering interface: a `RowSpec` fixes the checked `TableKeys.ordinary` tests, owner/frame, edge and payload acceptance for one source row; `mask_fits_ordinary` derives the mask invariant from `TableKeys.Columns`; `compile` builds numbered `ObjectRows.Rule`s; `compileFrom_lookup` and `compile_lookup` prove that compiled position `j` has numeric ID `j` and retains the tests/owner/frame/edge/acceptance of source row `specs[j]`, so reindexing is tied to the original row identity; `compiled_send_admitted`/`compiled_send_admitted_fb` prove `SendAdmitted` (including a fresh fallback ID and fallback edge checks). For an actual admitted `ObjectSets.Table`, `ordered_test_some` derives the required `ordinary` test existence from `table_admission`; `table_plan`/`ordered_plan_contract` expose the source priority sorting or reachable-key separation of `t.ordered`; `compiled_first_exact` and `compiled_first_source` prove that the compiled first matching rule agrees with the source `t.ordered.find?` first hit (using `TableKeys.ordinary` and `CallPaths.hitsKey`), with owner/frame/edge/acceptance transferred from the corresponding row's `Lowering`; `compiled_first_none` proves no source ordered hit yields no compiled first match, and `compiled_lookup_source_ordered`/`compiled_lookup_source_none`/`compiled_lookup_source_fallback` extend this to the full within-gated `ObjectRows.lookup` (chosen ordinary row, miss, or chosen fallback with exact `L` fields). `entry_selected` extracts the selected source row from a successful `CallPaths.entry`, `compiled_lookup_of_entry` connects that successful source target resolution to the compiled lookup's chosen entry and source `(row.id,k)` dispatch (one-way; it does not assert the compiled positional entry ID equals the source row ID, nor converse target-resolution success), and `root_lookup` places such a successful dispatch `CallPaths.entry` in `CallPaths.roots` with the same compiled lookup/`L` fields (root membership only, not execution or charging); `Lowering` supplies the remaining owner/frame/edge/acceptance semantics and fallback source, `specsOf` constructs `RowSpec` in the table's ordered row order (preserving each `Row.id` inside `RowSpec.row`; `specsOf_source` proves every source row remains in `t.source`, `specsOf_ids_nodup` preserves source `Row.id` uniqueness, and `specsOf_fallback_mem` places `L.fallbackSource` in `t.otherwiseRows`), and `specsOf_send_admitted`/`specsOf_evaluation_contract` instantiate the BoundRows evaluation contract with `L.fallback`/`t.ordered` preserved. `SourceView` and `LoweringExact` state the required source-agreement interface: arm, owner, frame, edge, payload acceptance and fallback selection of the lowering agree row-by-row with an independent source view, and a present fallback entry agrees with the source fallback; `lowering_exact_owner/frame/edge/accepts` expose the component equalities, and `compiled_identity_resolves_source` proves that a compiled position's source ID is read from the same indexed source row. `specsOf_fields` and `compile_lookup_source_exact` use `LoweringExact` to transfer arm/owner/frame/edge/acceptance row-by-row to compiled entries, and `fallback_source_exact` resolves a present fallback entry to `otherwiseRows` with exact ID and source fields. `compiled_tests_exact` ties each compiled rule's tests back to the indexed source row's `TableKeys.ordinary` result. `selector` builds a `OneChoice.SiteTable` with the compiled rows and fallback; `selector_certified` and `selector_paid` instantiate the charged `OneChoice` selection contract, exposing resolved key, effective row, inverse/visit fees, prefix requirement and final book. `compiled_chosen_value` proves any chosen compiled lookup entry carries a `.value L.arm` action; `selector_evaluate` connects a successful paid selector run (with matching supplied column widths) to `BoundRows.evaluate` on one physical instance, proving the same chosen entry is consumed and the consumer result is exactly `child e x`; multi-instance enumeration, failure-class composition and root scheduling remain open. `mixed_table_shape` constructs an object table admitted by `ObjectSets.table` (not an `ObjectRows.Admitted` claim) whose ordered rows are `["z","y","x"]` with actions `[.empty,.value,.value]`; `mixed_table_obstruction` proves no `Lowering` with one fixed arm can satisfy `LoweringExact` against a source view assigning `.empty 0` to row `z`, because `Lowering.edgeOK` forces every ordered row to `.value L.arm`. `GeneralLowering`/`GeneralLoweringExact` replace the fixed arm with per-row `ActionMatches` on `edge`; `mixed_table_full`/`mixed_ordered_action` expose the table's row-action correspondence and `mixed_table_general_lowering` constructs a concrete `SourceView Unit`/`GeneralLowering t.widths Unit t` with exact agreement (row `z` `.empty 0`, others `.value`) and empty fallback. `fallback_table_full`/`fallback_ordered_value`/`fallback_other_value` and `fallback_table_general_lowering` provide a nonempty-fallback witness (otherwise row `f`, `.value` fallback edge, `fallbackSource = some f`, `fallbackBuild` and `fallbackOK` discharged), exercising the fallback constraints rather than only vacuous ones. `mixed_fallback_table_full`/`mixed_fallback_table_general_lowering` combine mixed ordered actions (`.empty` for `z`, `.value` for `y`/`x`) with a nonempty `.value` fallback in one `GeneralLoweringExact` witness, covering ordered and fallback constraints simultaneously. The generalized source lookup bridge is now stated for `GeneralLowering`: `gspecsOf_rows`/`gspecsOf_fields` construct ordered specs and transfer owner/frame/edge/acceptance, `gcompiled_first_exact` gives the full iff for an arbitrary compiled first entry (prefix/no-match/first-match and `L` fields), `gcompiled_first_source`/`gcompiled_first_none` characterize source first hits/no-hits, and `gcompiled_lookup_source_ordered`/`gcompiled_lookup_source_none`/`gcompiled_lookup_source_fallback` lift this to full within-gated `ObjectRows.lookup`. `gselector` builds a `OneChoice.SiteTable` from `GeneralLowering` compiled rows/fallback, and `gselector_certified`/`gselector_paid` instantiate the generic charged selection contracts for it. `permits_data_value` shows a `.data arm` permit forces a `.value arm` edge action, and `gselector_evaluate_value` composes a successful paid `gselector` run for `.value arm` with `BoundRows.evaluate` on one physical instance, proving consumption of the same chosen entry and child result; `gselector_evaluate_value_admitted` additionally identifies a source ordered/fallback row `r` with `arm = L.arm r`, `ActionMatches r e.edge` and writability. `gcompiled_chosen_admitted` proves every chosen compiled lookup entry (ordered row or fallback) satisfies the corresponding `GeneralLowering` `ActionMatches`, writability, and value-arm consistency (`v = L.arm r` when edge action is `.value v`). `GCompiledAdmitted`/`gcompiled_admitted` package the whole-table generalized contract: `RowsFits`, `IdsDistinct`, `DomainSound`, `EvidenceSound`, action-match/writability/value-arm consistency for every compiled row, and the same obligations for a present fallback entry. `permits_unit_empty` shows a `.unit` permit forces an `.empty caseId` edge, and `gselector_evaluate_empty` composes a successful paid `.empty` selector run with `BoundRows.evaluate`, proving a supplied physical instance evaluates to `false` for a nonempty body (the empty edge is not a value payload); `gselector_evaluate_empty_admitted` additionally identifies a source ordered/fallback row with `ActionMatches` and writability and exposes the chosen `.empty caseId` action. On the failure side, `gselector_unready_rejected`/`gselector_malformed_rejected`/`gselector_unresolved_rejected` show that unready columns, malformed shapes and shapes with no inverse resolution cannot produce a successful `gselector` trace; `gselector_malformed_trace`/`gselector_malformed_run` give the exact malformed outcome `.error .outOfDomain` with unchanged book; `gselector_prepare_error` propagates any exact `Supply.prepare` error code through the generalized selector trace. `located_run_not_ok_of_trace_not_ok` lifts trace no-success to run no-success for any limit/book, and `gselector_unready_run_not_ok`/`gselector_malformed_run_not_ok`/`gselector_unresolved_run_not_ok` rule out `.done (.ok ...)` for the three rejection classes. `gather_trace_error_of_unready`/`prepare_trace_error_of_unready` prove that any non-ready column set forces `Supply.gather`/`Supply.prepare` to end in some exact `.error d`, upgrading the unready case from mere absence of success to actual error termination; `prepareFirstError` and `gather_trace_error_first`/`prepare_trace_error_first_value`/`prepare_trace_error_first_empty` identify that `d` exactly as the first non-ready column's `.unavailable`/`.outOfDomain` code for value/empty shapes. `gather_run_classified` classifies the actual charged run of an unready gather: for every limit and starting book it either refuses at an action or ends `.done (.error d)` with `prepareFirstError cs = some d` (the final book is existentially quantified, not claimed unchanged); `prepare_run_classified_value`/`prepare_run_classified_empty` transfer this to preparation of value/empty shapes; `bind_run_done_error` propagates an exact preparation `.done (.error d)` through a selector continuation, and `gselector_unready_run_classified_value`/`gselector_unready_run_classified_empty` therefore classify an unready generalized-selector run, for every limit/book, as either refusal at some action or `.done (.error d)` with the exact `prepareFirstError` code (final book and refusal site remain existentially quantified). For an unresolved inverse request, `choose_unresolved_run_classified` gives the exact charged outcome: refusal at the inverse action with the released book, or `.done (.error .inverse)` with the `next` book; `run_classified_of_trace_ok`, `prepare_trace_ok_value_of_ready`, `bind_run_done_ok` and `request_unresolved_run_classified_value`/`gselector_unresolved_run_classified_value` lift this through preparation for ready-column `.value` requests, classifying the request run as refusal (at preparation or inverse) or `.done (.error .inverse)`. The generic `run_classified_of_trace` classifies a run by any trace result as refusal or `.done r`; `gather_trace_of_ready` shows ready preparation columns preserve the final program's trace result, and `prepare_trace_empty_of_ready` resolves retained keys to either `.error .unavailable` or the exact `.unit slot k`; `request_unresolved_run_classified_of_trace_ok` and `gselector_unresolved_run_classified_empty` therefore classify a ready-column unresolved `.empty` request as refusal, exact `.error .unavailable` (when retained keys are absent), or exact `.error .inverse` (when every retained unit key is unresolved). When the limit covers the full preparation trace prefix, `gather_run_error_of_budget`/`prepare_run_error_of_budget_value`/`prepare_run_error_of_budget_empty` and `gselector_unready_run_error_of_budget_value`/`gselector_unready_run_error_of_budget_empty` force the error branch with exact final book `finish b (trace costs)` and exact `prepareFirstError` code. `run_error_of_trace_of_budget` gives the analogous exact finish-book result for any error trace; `request_unresolved_trace_value` identifies the unresolved `.value` request trace as `.error .inverse`, and `gselector_unresolved_budget_value` therefore yields the exact finish book and inverse error under sufficient budget. `request_empty_trace_unavailable`/`request_empty_trace_inverse` identify the `.empty` request trace as `.error .unavailable` when no key is retained or `.error .inverse` for a retained unresolved unit key; `gselector_unresolved_budget_empty` therefore yields the corresponding exact finish-book result under a sufficient full-request trace budget. `gather_run_error_iff_budget` and `prepare_run_error_iff_budget_value`/`prepare_run_error_iff_budget_empty` give the combined iff: the exact finish-book error branch exists iff the prefix budget covers the traced costs; `trace_bind_of_error_first`/`trace_bind_of_error_second` record that a bind with an error trace preserves the trace tick list and error result. The selector-level iff theorems `gselector_unready_budget_iff_value`/`gselector_unready_budget_iff_empty` transfer this exact equivalence to generalized-selector value/empty requests. `run_error_of_trace_iff_budget` gives the generic error-trace run/budget equivalence; `gselector_unresolved_budget_iff_value` and `gselector_unresolved_budget_iff_empty` lift it to unresolved value/empty runs, so the exact finish-book unavailable/inverse results are now iff the full request trace budget is sufficient. `gcompiled_admitted_full` discharges the generalized whole-table admission domain/evidence fields with `KeySpace.domain` and `within`; `gselector_value_outcomes`/`gselector_empty_outcomes` package exhaustive charged-request outcomes as refusal, unready code-carrying error, unresolved/unavailable error, or a successful pick whose action is respectively `.value arm`/`.empty slot`. `gselector_value_contract`/`gselector_empty_contract` additionally attach the one-instance `BoundRows.evaluate` consequence to the successful-pick branch (conditional on matching instance key/body): the `.value` branch evaluates exactly to `child e xv`, while the `.empty` branch evaluates to `false`. `gselector_chosen_admitted_value`/`gselector_chosen_admitted_empty` extract an ordered/fallback source row with `ActionMatches` and writability from any successful paid pick; `gselector_value_contract_admitted`/`gselector_empty_contract_admitted` add that source-row witness to the success branch alongside the consumer evaluation consequence; `boundrows_evaluate_absent` covers the absent-body evaluation case (`evaluate = true` when no body is present). `gcompiled_lookup_of_entry` and `groot_lookup` generalize the successful `CallPaths.entry`/`CallPaths.roots` bridge to `GeneralLowering`, retaining the source `(row.id,k)` dispatch and chosen compiled lookup/`L` fields (one-way, root membership only). This establishes representability for the mixed table, but not a faithful construction of owner/frame/edge/payload semantics from A2/A5 data or literal fixed-arm `ObjectRows.SendAdmitted` equivalence, domain/evidence derivation and downstream consequences, `.nonvalue`/failure/whole-consumer evaluation theorems for `GeneralLowering` (generalized source lookup, charged selection, per-chosen-entry and whole-table generalized admission, `.value` one-instance consumer evaluation and `.empty` nonempty-body evaluation are now covered). The interface now carries per-row `arm`, `armOK` value-arm consistency, ordered-row `writable`, `fallbackOK` requiring fallback `ActionMatches`/writability/value-arm consistency, and `GeneralLoweringExact` requires ordered-row and present-fallback `L.arm r = S.arm`; a singleton `.value` fallback and a mixed ordered+fallback fixture are witnessed, while non-value fallback branches and multiple-fallback/head selection are not yet covered, and it remains shape-level: `ActionMatches` does not distinguish `skip`/`deny`/`unsupported` beyond `.nonvalue`, and literal fixed-arm `ObjectRows.SendAdmitted` equivalence, domain/evidence derivation and `.nonvalue`/failure/whole-consumer evaluation results for `GeneralLowering` are not yet stated; generalized source lookup, charged selection, per-chosen-entry and whole-table generalized admission, `.value` one-instance consumer evaluation and `.empty` nonempty-body evaluation are now covered. This makes the static table bridge and charged single-request selector composition mechanized, but constructing a faithful per-row `Lowering` from actual A2/A5 authoring/descriptor data (owner/frame/edge/payload semantics and fallback representation), multi-instance enumeration and whole-consumer/root scheduling remain open. Source interpretation and abstract admission are A2; actual descriptor extraction is A5; lookup specialization preservation is A6; Rust execution is A7. The local A3 gap is the bridge from A2/A5 interpreted object sets to these `ObjectRows` rows and the charged selector/whole-consumer execution. No such bridge or whole-consumer composition is proved here, so the parent stays PARTIAL. [Codebooks](../../../../formal/lean/Codebooks.lean) proves the historical BT-P1 polarity and enumeration checks at an already bound port.

**A2-COMMON-004 and A3-COMMON-005/016 (PARTIAL).** [Objects](../../../../formal/lean/Objects.lean) relates bound historical exports to known-key partitions. ObjectRows.transfer, candidates and paid_choice connect the typed row to the charged forward and structural inverse. payload_after_choice reattaches the exact row before validation. crossed rejects a mismatched tuple, malformed key before complement and another row's payload even with identical arms. Review of d838d981 confirmed the source fixes for the private span and C6 reserve witnesses. The send guarantee applies to the width-indexed encode binding, not an arbitrary staging function. Run 52975887136 rejected an unused Codebooks simplifier argument.

**A3-COMMON-001/011/012 and A2-COMMON-004 (PARTIAL).** [Continuation](../../../../formal/lean/Continuation.lean) proves substitution through finite paid continuation stacks, with the actual returned state and budget. Refusal bypasses even a recovery continuation. [Coverage](../../../../formal/lean/Coverage.lean) counts first physical octets per direction across admitted accesses and preserves work on a retry. The historical NAS scalar fuel model cannot account for this vector. [SizeUnits](../../../../formal/lean/SizeUnits.lean) checks measured sets on size projections including storage padding and typed element widths. Reachability of full syntax and installation of legal release and recovery rules are separate. Review clarified that the OC-P2 association reference in Ranges concerns §12.42 with Associations, not the mask proof at §12.14.

**A3-COMMON-001/018 and A2-COMMON-001 (PARTIAL).** [Structure](../../../../formal/lean/Structure.lean) relates successful restricted executions to Basis through structural and counted induction. C3 and C6 run Dynamic at actual narrowed bounds. Pair carries the returned cursor and book. Leaf charging, local log fidelity and prior guard evaluation are explicit interface conditions. [Vocabulary](../../../../formal/lean/Vocabulary.lean) checks typed option trees including unknown fields and oneof conflicts at a finite depth. [OptionTrees](../../../../formal/lean/OptionTrees.lean) checks them against resolved extension provenance and top-level multiplicity. Dotted assembly and later semantic validation are distinct. Run 52976289062 required fixing a substituted Boolean equality in Coverage and decomposing interval endpoints in SizeUnits.

**Independent recheck at [06714a1c](https://github.com/odango-chan/jiesheng-codec/commit/06714a1c7f004708560dd7a18eefa75d22c9bbfb).** [Lean 52976070446](https://github.com/odango-chan/jiesheng-codec/actions/runs/52976070446), [docs 52976070356](https://github.com/odango-chan/jiesheng-codec/actions/runs/52976070356) and [schema 52976070424](https://github.com/odango-chan/jiesheng-codec/actions/runs/52976070424) passed. Independent review confirmed both Handoff and Basis corrections, all 767 named entries within 3,722 distinct environment theorem names, and the 137 #28 and 20 U1 source keys. No claim was promoted by this index check.

**A3-COMMON-002/008/009/010/012 and A2-COMMON-003 (PARTIAL).** [Access](../../../../formal/lean/Access.lean) checks physical accesses with per-direction coverage, precharge, retry and rollback. [WireLedger](../../../../formal/lean/WireLedger.lean) transports terminal actions to Structure. It omits the retry mask on a terminal error, so a resumable handler needs the full ledger. [Retention](../../../../formal/lean/Retention.lean) separates optional exposure from owned or live leased replay and from discard. [Receivers](../../../../formal/lean/Receivers.lean) classifies a framed attempt with authorized recovery and a paid record. [Names](../../../../formal/lean/Names.lean) proves exact lexical spelling after string unescaping. The binding, storage lifetime, static rule validation and legal handler restrictions are additional obligations. Run 52976637946 identified reductions of recursive equations, product witnesses and an explicit C6 restored ceiling needed in Structure, Vocabulary and SizeUnits.

**A3-COMMON-018/008/009 and A2-COMMON-003 (PARTIAL).** [BasisCases](../../../../formal/lean/BasisCases.lean) runs actual metered reads, a three-bit write preserving five neighbors, a bounded call, a fact choice and a charged iteration. The separation proof universally quantifies over restricted alternative nodes. It compares only successful local site, limit and attempt projections under the stated interface. [TextLookup](../../../../formal/lean/TextLookup.lean) bridges exact spelling and typed resolution under a pinned dictionary. Receivers.counted and abort_count link physical records to Dynamic calls. Run 52976890081 required explicit coordinate normalization, list proofs and Boolean reductions in Access and Names.

**A3-COMMON-001/010/012 and A2-COMMON-003 (PARTIAL).** [Denotation](../../../../formal/lean/Denotation.lean) specifies successful composition independently of the step executor on the restricted Node grammar. For each direction its leaf obligations are explicit. The proof derives the sequence handoff, actual C3 end, C6 call series and Exact aligned root. Full scheduling, classified recovery and all leaf contracts remain open. [CoveredHandoff](../../../../formal/lean/CoveredHandoff.lean) reserves parent physical costs alongside new child work and proves no overlap for a private child without a second parent I/O allowance. [Operands](../../../../formal/lean/Operands.lean) distinguishes REF and PRESENT producer events after resolution. Run 52977117451 exposed a residual conjunction, an indexed elimination and option reduction in Access, Receivers and TextLookup.

**A3-COMMON-001/008/009 and A2-COMMON-001/003 (PARTIAL).** [Messages](../../../../formal/lean/Messages.lean) discharges the primitive contract with independent read-bit and write-cut specifications under the charged access rule. `write_root_of_transfer` and `read_root_of_transfer` lift an admitted single-field write/read transfer to a successful charged root run, with exact endpoint, alignment and retained output/value (read output length is derived). `slice_write`/`write_root_slice` show the selected interval of the written output equals the supplied bit string, and `read_root_value` recovers the supplied read result as `readBitsLoop` on the supplied byte buffer `w`. `WriteReadPair` and `write_read_compatible` place two independent charged single-field root runs behind `RoundTrip.Compatible` under explicit admission, width, alignment and boundary premises; this is a single-field two-root result, not a full-language round trip or a combined transaction. It derives Exact root success for trees over these transfers, ordered pairs, positive-unit windows, an acquired Boolean choice and direct counts. This fragment has no delegate edge. Failure publishes no tentative buffer. [EndLoop](../../../../formal/lean/EndLoop.lean) lifts physical progress through a paid exhaustion controller and a possible terminal tail. [OperatorTypes](../../../../formal/lean/OperatorTypes.lean) checks arity and input domains for static expression operators. Run 52977334718 required simplifying dependent charge-test conditions together.

**A2-COMMON-001/003 and A3-COMMON-008/009/012 (PARTIAL).** [Expressions](../../../../formal/lean/Expressions.lean) checks ordinary expression trees for typed operands and prior producer events. [WireCycles](../../../../formal/lean/WireCycles.lean) connects byte content, attempt counts and physical coverage across Dynamic calls. Receivers.failed_count bounds paid attempts and locates the potential final denial. The initial version did not identify every paid site. Run 52977526806 identified an unqualified occurrence type, missing width witness and variable shadowing an operator domain constructor. The named terms and all assertions remain checked.

**A2-COMMON-001/002 and A3-COMMON-001/007/011 (PARTIAL).** [PrimitiveOptions](../../../../formal/lean/PrimitiveOptions.lean) and [Printable](../../../../formal/lean/Printable.lean) bridge ordinary field trees and their typed spelling. Review found the Messages guard default accepted an empty fact list by selecting an eight-bit No arm. Structure and Denotation now distinguish missing evidence from false. Messages.missing_control checks the one-byte counterexample through actual root publication. Run 52977787585 also exposed an expression reduction and a wrong control expectation. A read ending at 17 over maxPos 16 must fail arithmetic before truncation. WireCycles now checks both that limit and a representable address over a short buffer. Further review identified a C3 explicit tail that can reproduce the old two-access C2 projection. BasisCases.restricted is limited to its smaller grammar pending a stronger observation.

**A3-COMMON-018/008/009 and A2-COMMON-001/003 (PARTIAL).** [Interfaces](../../../../formal/lean/Interfaces.lean) addresses the C3 main-plus-tail counterexample with a larger action projection. It allows a bound to run two children but keeps its charged boundary derivation. The C4 witness first acquires the discriminating bit. [ProbeLoop](../../../../formal/lean/ProbeLoop.lean) uses real peeks, physical progress and shared marker coverage. [FrameRules](../../../../formal/lean/FrameRules.lean) checks directional frame parameters and REST without a unit override. Receivers now validates a stamped local failure against its owner, physical position and mapped code. Position 99 outside [0,8) cannot authorize a skip. Printable.witness is a typed slot result only. Full repeated payload validation remains separate.

**Run note.** At c5dc413d Lean 52978091928 passed with 945 named theorems, 4,809 distinct environment names and 110 modules. Documentation 52978091824 passed. Layered schema 52978091866 required an explicit local anchor on this page, now supplied.

**A2-COMMON-001/002 and A3-COMMON-005/008/016/018 (PARTIAL).** [ListOptions](../../../../formal/lean/ListOptions.lean) checks the resolved list tree, directional count evidence and the zero-progress restriction. Printable.slot_witness preserves the old result. Its checked variant requires well-typed extension payloads and rejects a Boolean in a list option. [Aliases](../../../../formal/lean/Aliases.lean) filters representatives by available evidence, requires one authorized class for a tie and runs the same paid forward probe. The binder must show class membership implies semantic equivalence. Following review, Interfaces.project uses an explicit role map and excludes marker peeks, marker transfer and pure selector acquisitions from the primary data projection. Immediate recognition at zero attempts still charges one physical byte. Receivers.locate_paid tracks absolute indices within the charged prefix. Run 52978371319 exposed an identifier conflict and two elaboration errors in the frame and marker modules.

**A3-COMMON-018 · IR-P6 interface review.** Independent review at 1f34d7a4 found the separation argument faithful under fixed occurrence roles, faithful charging and no hidden evaluators. Interfaces.separate permits an explicit C3 tail and overapproximates every charged repeat attempt. Separation.c10 fixes local observations and operations across external environments. The witness for C4 runs a prior acquisition. The marker test and transfer are distinct charged control sites. This is conditional on the listed projection interface, with no universal minimality or executable completeness claim. Pending the full audit. Run 52978683137 found three unrelated proof failures in Receivers, Printable and Aliases, which now distinguish the impossible event list, split the Boolean test and reduce the canonical choice directly.

**A3-COMMON-018 · REVIEWED at [84050778](https://github.com/odango-chan/jiesheng-codec/commit/84050778a8f20ec79055b9b1ac552a9ad409d9b2).** [Lean](https://github.com/odango-chan/jiesheng-codec/actions/runs/52978948937/job/164033076562), [docs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52978948954) and [schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/52978948999) passed. Independent recheck of source and all 996 named results within 5,134 environment proofs confirmed IR-P6 under §§4.6.1, 4.9 and 4.11. The needed part of A3-COMMON-001 is the successful local projection, with fixed site roles, honest boundary and attempt charges, Emits, no hidden interpreter and local operations independent of external responses. Interfaces.separate distinguishes five omissions, including explicit tails and immediate markers. Separation.c10 distinguishes the sixth on fixed input with two external environments. The marker probe and transfer still cost work. Neither contributes a primary data site. The conclusion does not imply general minimality, or faithful logs for arbitrary implementations.

**A2-COMMON-001/002/003 and A3-COMMON-005/008/009/016 (PARTIAL).** [TreeWidths](../../../../formal/lean/TreeWidths.lean) and [TreeFields](../../../../formal/lean/TreeFields.lean) build typed scalar and repeated payloads. [ImportRanks](../../../../formal/lean/ImportRanks.lean) constructs finite import ranks, [GuardRules](../../../../formal/lean/GuardRules.lean) checks directional conditions. [MaskMatch](../../../../formal/lean/MaskMatch.lean) separates bit compatibility from reachable joint tuples. [Dispatch](../../../../formal/lean/Dispatch.lean) gives charged lookup and a frozen measurement result for a supplied inverse domain. Projection.rebuild validates send queues and rejects Skip replay. ProbeLoop.first_collision tests physical boundaries across items. Whole declarations, domain construction, release ownership and emission still require composition.

**A2-COMMON-003 and A3-COMMON-007/009 (PARTIAL).** [InstanceReads](../../../../formal/lean/InstanceReads.lean) checks singular reads against an actual indexed invocation stack. Repeated calls take their ordinal from traversal. Receivers.resumes_iff and no_catch distinguish paid, authorized recovery from terminal failure. Its ranked_history and first_projection cover physical histories including fallback, conditional on the scoped selection and frame. Run 52979487905 left the exponent-zero reflexivity goal and reported two unused simplifier entries in Dispatch.

**A3-COMMON-002/006/011 and A2-COMMON-001 (PARTIAL).** [Emission](../../../../formal/lean/Emission.lean) derives measured widths for the selected physical tree independently of the content writes. Writes uses ordered cuts of the real backing octets. The two directions include existence with adequate physical storage and the exact external frame. [FieldRun](../../../../formal/lean/FieldRun.lean) checks typed scalar validation and funding on each side of transfer. [Dotted](../../../../formal/lean/Dotted.lean) combines singular option paths without overriding explicit defaults. Run 52979730240 exposed a missing introduction of a negative hypothesis and a product binder mismatch in InstanceReads.

**A3-COMMON-003/006 and A2-COMMON-001/003 (PARTIAL).** [Envelope](../../../../formal/lean/Envelope.lean) derives an actual prefix independently of the assertion from a frozen outgoing plan. It also reads an incoming field and checks its physical window. [SharedWord](../../../../formal/lean/SharedWord.lean) proves extraction, key stability and single transfer. [DeriveRules](../../../../formal/lean/DeriveRules.lean) checks unsigned carriers against local measurement and count events. Run 52979917142 required a sum proof for lists of naturals and explicit reduction of outer matches in Dotted and FieldRun.

**A3-COMMON-004/006/009 and A2-COMMON-001 (PARTIAL).** [Decomposition](../../../../formal/lean/Decomposition.lean) contrasts ceiling-free placement with checked parsing at a computed residual bound for fixed, inactive, paired and exact prefixed children. [TypedBody](../../../../formal/lean/TypedBody.lean) derives selected mapped errors from bit predicates, trailing positions or exit counts. [LayoutRules](../../../../formal/lean/LayoutRules.lean) relates ordered group parameters and positions to physical ownership. Run 52980185764 exposed one redundant sum rewrite, an unreduced scan and two SharedWord syntax errors. The corrected single-commit statement also identifies the assembled bit.

**A2-COMMON-001/003 and A3-COMMON-002/003/004/006/009 (PARTIAL).** [NativeFields](../../../../formal/lean/NativeFields.lean) connects resolved native payloads to slot rules. [Members](../../../../formal/lean/Members.lean) validates saved group members in order. [Trailers](../../../../formal/lean/Trailers.lean) checks the unique positive-width prefix of a trailer at the returned cursor, including empty and truncated inputs. Decomposition.sibling covers both successful and failed parses within an exact physical ceiling. Receivers.sibling resumes at the actual stop after recovery. TypedBody checks independence for count and end loops. Run 52980415138 required direct extraction of the Option bind and the outgoing endpoint, and a Boolean case split.

**Independent review checkpoint.** [5a269bf4](https://github.com/odango-chan/jiesheng-codec/commit/5a269bf4fe84c4d05b388d51fcb6fe6b233cbd2f) passed [Lean](https://github.com/odango-chan/jiesheng-codec/actions/runs/52981204970), [docs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52981204980) and [schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/52981204982). The kernel checked 1,155 named results within 5,864 environment proofs in 134 modules. That replay precedes the two observation corrections below.

**A3-COMMON-006 · independent review findings at b950bfb6.** The previous Envelope.read specification characterized success but let the prefix operation look at a reserved byte before rejection. A single 00 octet, width 8 and reserve 8 exposes the error. Envelope.front_exact and protected_suffix now require the prefix itself to fit before acquisition. The A-F2 example also conflated a refused comparison at the slot return (bit 32) with the invalid length at the carrier (bit 24). Assertions.refusal_first, mismatch_first and Returns.later_carrier now separate those sites. Recheck pending. Run 52980993163 showed an unreduced empty projection on a nonmatching alias.

**A2-COMMON-001/003 and A3-COMMON-002/003/004/012 (PARTIAL).** [TableKeys](../../../../formal/lean/TableKeys.lean) checks masked columns against reachable domains. [ChoiceSources](../../../../formal/lean/ChoiceSources.lean) and [RowOptions](../../../../formal/lean/RowOptions.lean) distinguish sources, defaults, complements and action guards. [ObjectSets](../../../../formal/lean/ObjectSets.lean) checks binding, priority ordering and disjointness on the supplied domain. [CheckedWire](../../../../formal/lean/CheckedWire.lean) checks integer conversion and address arithmetic before accessing arbitrary octets. [GroupRun](../../../../formal/lean/GroupRun.lean) composes saved words, field validation, writes and aborts. [Nesting](../../../../formal/lean/Nesting.lean) charges a live frame with existing reservations, calls the child with explicit imports, then releases depth on success or failure. Value storage has its own lifetime. Run 52980733541 found two local let binders in the excess proof, a member equality needing substitution and a trailer base case with a nonempty list. All three have regression coverage.

### A3-COMMON-008/009 · Repeat and local recovery (PARTIAL)

Read the following against the existing source index below and the frozen [Repeat contract](../../language/semantic-contracts.md#receive-policy). The 32 entries from #28 and ten from U1 retain their original M/S split. Only the generic clauses routed to 008 or 009 are in scope. No protocol rule, lowering or production implementation is inferred from these results. These are new proofs using the existing generic frame, transaction and budget bridges. Prior NAS code does not supply a general scoped failure source or a V1 physical ledger.

For one admitted direction, enclosing instance and available region, [Receivers](../../../../formal/lean/Receivers.lean) handles externally classified and funded child programs. A matching tag does not establish that a real check failed. [TypedBody](../../../../formal/lean/TypedBody.lean) derives the first failed check from the registered sequence of positive-width fields, exact-end tests and exit cardinalities. `actual_source` starts from a selected Skip in an actual result. `first_iff` and `origin` identify its table row, start and failed condition. Other bodies need their own source derivation. Framing, legal releases, new coverage, pending higher-priority evidence and physical diagnostic storage are use-site obligations. [MappedRun](../../../../formal/lean/MappedRun.lean) also composes the count row in both directions through decode_iff and send. Independent review remains pending for this composition.

| Existing source | Mechanized evidence | Remaining boundary |
|---|---|---|
| RV-05 | `Counted.domain_exact`, `Dynamic.paid_path`, `EndLoop.complete`, `ProbeLoop.positions` | Bind the chosen stop policy, direction and owner to the full source. |
| RX-P2 | `MappedRun.spans`, `MappedRun.end_partition`, `EndLoop.history`, `EndLoop.complete`, `TypedBody.end_equal` | Positive minimum, checked available cap and certified terminal threshold. |
| RX-P3 | `Receivers.selected_rank`, `Receivers.first_projection`, `Projection.original_index` | Aliases must resolve in this instance. Start each child with fresh history. |
| RX-P4 | `Receivers.append_excess`, `Occurrences.skip_no_promotion` | The new frame must fit and no later higher-priority or exit rule may reject. |
| SP-04 | `Receivers.effect_iff`, `TypedBody.actual_source`, `Pairs.pairing` | Full directional DecSpec and forward pairing over all active continuations remain open. |
| QC-P2 | `Counted.domain_exact`, `Counted.selected_count`, `Counted.counted_controls` | Identity mapping only for early projected SIZE. Masks route separately. |
| QC-P3 | `Counted.prefix_reserve`, `Dynamic.paid_path`, `Exhaustion.decrease` | Minimum and finite physical count must be admitted. |
| QC-P4 | `Counted.walk_exact`, `Dynamic.paid_frame_iff`, `TypedBody.count_equal` | Requires actual framed returns and a separately resolved suffix. |
| FM-P4 | `Projection.original_index`, `Receivers.failed_count`, `Receivers.locate_paid` | Aggregate diagnosis belongs to 017. |
| SU-P3 | `MappedRun.spans`, `Receivers.no_catch`, `TypedBody.first_iff` | Full flag precedence and delayed co-errors still need source-specific derivations. |
| LC-P4 | `EndLoop.complete`, `Mapped.sender`, `Projection.prepare_iff` | Bind directional domains and measured emitted widths. |
| CS-P3 | `MappedRun.correspondence`, `Mapped.sender` | Code, logical units and physical cardinality are separate. Group masks and retained-value checks are separate evidence. |
| LB-P3 | `Dynamic.framed_count`, `EndLoop.advanced`, `TypedBody.end_equal` | Requires deterministic item windows and known successor ownership. |
| PT-P4 | `Receivers.syntax_only`, `TypedBody.request_equal` | Path and subframe stamps separate scopes. Nested retention caps and aggregate truncation need composition. |
| CL-P4 | `Receivers.ranked_history`, `EndLoop.complete`, `Projection.prepare_iff` | Outgoing order consumes each slot queue in sequence. The typed surface must validate its identities. |
| PRS-P3 | `Occurrences.stable`, `Receivers.append_excess`, `Exits.ordered` | Link all static diagnostics exclusively to effective facts and fixed profile. |
| EX-P3 | `MappedRun.siblings`, `MappedRun.impossible`, `MappedRun.correspondence` | A shared 15-bit cap cannot fit two independently feasible eight-bit minima. |
| EX-P5 | `Dynamic.call_endpoint`, `Exhaustion.decrease`, `Receivers.sibling` | Width agreement, machine overflow and round trips route separately. |
| FD-P3 | `Counted.counted_controls`, `Mapped.mapped_controls`, `ProbeLoop.positions`, `Projection.prepare_iff` | Required status and active nonemptiness need the profile. |
| RG-P4 | `Counted.ceiling_exact`, `EndLoop.advanced`, `ProbeLoop.limiting_miss` | Bind limits and presence checks per site. |
| LS-P2 | `Occurrences.physical_count`, `Projection.gaps`, `Receivers.recovered_control` | A zero retained count alone does not identify absence or an empty active list. |
| LS-P3 | `Dynamic.paid_path`, `ProbeLoop.positions`, `Regions.stride_ambiguity` | Do not infer a unique end from self-delimitation. |
| LS-P5 | `Receivers.resumes_iff`, `Receivers.abort_count`, `Projection.prepare_iff` | Recovery does not extend send permission. |
| CU-P5 | `Receivers.sibling`, `EndLoop.abort`, `TypedBody.count_equal` | The continuation uses the same absolute offset, source and post-charge environment. |
| JR-P4 | `Counted.ceiling_exact`, `Receivers.strict_unknown`, `TypedBody.end_equal` | Resolve the length width and distinguish physical truncation before admission. |
| OT-P3 | `TypedBody.item_equal`, `TypedBody.count_equal`, `TypedBody.end_equal`, `Receivers.unknown_no_rank` | Independence is for fixed descriptor, facts, coverage costs and all budgets. |
| OT-P4 | `Receivers.unknown_skip`, `Receivers.sibling`, `Projection.send_projection` | Higher-level interpretations of absence and reserved keys require their own policy. |
| OC-P3 (§12.42) | `Receivers.no_promotion`, `Receivers.first_projection` | The initial alias consumes its raw rank even when no value survives. |
| PE-P4 | `Regions.receive_exact`, `Regions.short_split`, `Counted.walk_exact` | A corrupt internal length need not preserve a previous partition. |
| PE-P6 | `Receivers.repeatable`, `Receivers.failed_count`, `EndLoop.abort` | Idempotence applies to the per-slot First projection. |
| ES-P4 | `Dynamic.paid_path`, `ProbeLoop.peeks`, `ProbeLoop.single_coverage`, `Marker.seek_iff` | Immediate successor identity and immutable input are hypotheses. |
| ES-P6 | `Receivers.resumes_iff`, `Projection.no_replay`, `TypedBody.count_equal` | Directional policy and corrections remain external. |
| NI-P3 | `Dynamic.paid_frame_iff`, `EndLoop.complete` | A residual never contributes an occurrence. |
| NI-P4 | `Receivers.no_catch`, `Projection.prepare_iff` | Re-encoding skipped content is not implied. |
| NI-P8 | `Receivers.physical`, `TypedBody.origin`, `Projection.send_controls` | Malformed field, rejection and send-only exclusion use distinct contracts. |
| NI-P10 | `Receivers.sibling`, `Receivers.denied`, `TypedBody.actual_source` | Require a certified optional frame and actual budget for the matched handler. |
| NI-P12 | `EndLoop.advanced`, `Exhaustion.decrease` | Phase changes without consumption still need a decreasing phase measure. |
| NI-P13 | `Receivers.resumes_iff`, `Receivers.sibling`, `TypedBody.count_equal` | The following sibling sees the paid skip and original endpoint, never a compacted buffer. |
| NI-P18 | `Receivers.scoped_controls`, `Receivers.outside_control`, `TypedBody.actual_source` | A stamped but unrealized failure cannot justify a selected skip in this fragment. Arbitrary nested bodies and deferred fault priority remain open. |
| NI-P25 | `MappedRun.spans`, `MappedRun.siblings`, `Counted.prefix_reserve` | Shared selectors, compressed counts and ownership must use one valuation. |
| NI-P26 | `Receivers.append_excess`, `Receivers.locate_paid`, `Projection.send_controls` | Physical attempts survive a denied record. Check send excess before output publication. |
| NI-P30 | `MappedRun.correspondence`, `MappedRun.final_fault`, `EndLoop.complete`, `Receivers.abort_count` | Additional truncation and retention policies need their own charged evidence. |

R3 also uses `ProbeLoop.send_ready`, `first_collision`, `send_marker_fit` and `cross_item`. Validation operates on the actually staged fragments plus the constant terminator. It stops at the earliest early match or refused window. Owner transfer and successor admission remain distinct from this validation pass.

**A3-COMMON-004/006 and A2-COMMON-001/003 (PARTIAL).** [Phases](../../../../formal/lean/Phases.lean) requires the paid row before framing. A recursive no-length return, active zero, and a missing bound before a successor have different results. A parent-owned marker is passed unchanged to the mandatory consuming action, even on an immediate hit. Independent recheck of b5b882c2 confirmed the protected prefix and comparison positions in source. Review also identified that Nesting.Safe alone permits an arbitrary child to cancel a parent hold. Nesting.Owned now tracks every parent reservation and live occupancy through sequences and child calls. The edge stack uses reverse order relative to the logical path. [MatchPaths](../../../../formal/lean/MatchPaths.lean) and [ExitInputs](../../../../formal/lean/ExitInputs.lean) check the special downward path and ordinary exit inputs. Run 52981545535 required resolving the two scan matches and applying the all-members equivalence to an inline key.

**CI and review evidence.** [06c13bcf](https://github.com/odango-chan/jiesheng-codec/commit/06c13bcfe0f5a0ae178c9eb25ac612a0a554e8a7) passed [Lean](https://github.com/odango-chan/jiesheng-codec/actions/runs/52982232737), [docs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52982233150) and [schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/52982232744). The 145 modules contributed 1,235 named results (59 direct, 52 adaptations, 1,124 new) within 6,258 distinct environment proofs. This includes the two reviewed A-F2 and suffix fixes and the subsequent Nesting.Owned and Phases changes, which still require review.

**A2-COMMON-001/003 and A3-COMMON-004/006/008/009/012 (PARTIAL).** [Blocks](../../../../formal/lean/Blocks.lean) parses the selected list of block instances, closes each trailer once, and rejects a missing independent limit before another block. [ValueBridge](../../../../formal/lean/ValueBridge.lean) checks a physical or fixed-case count before measuring the enclosing length. It emits the chosen child and the two carriers from the same immutable input. Explicit zero, absence, conflicting inputs and loss of assertion history have distinct controls. [ItemSources](../../../../formal/lean/ItemSources.lean) traces the retained ordinal and actual span or authorized Skip to its history. [ItemWrites](../../../../formal/lean/ItemWrites.lean) connects physical emission and the marker check on actual segments. [Spend](../../../../formal/lean/Spend.lean) checks release rights at each cut of a locally funded schedule. [Escrow](../../../../formal/lean/Escrow.lean) protects a fixed cleanup debit in the terminal adapter. [MatchInputs](../../../../formal/lean/MatchInputs.lean), [ProfileOptions](../../../../formal/lean/ProfileOptions.lean) and [MessageSlots](../../../../formal/lean/MessageSlots.lean) cover saturation, visible entry points and ordered real groups. Run 52981872412 required resolving the marker operation and proving the REST map explicitly.

### A3-COMMON-002/003 · Primitive and ownership evidence

For an admitted typed site, T2 and F01 start at the independent stream/word and value specifications. F08 adds checked coordinates, upper bounds, and failure before effect. F03 uses the physical mask partition at the caller's absolute cursor. A successful local access assumes its outer node and its required dependencies have been admitted. An empty geometric segment does not make a zero-width scalar declaration legal. See the module links and NAS blob notes above for the original placement and byte operations. The new charged bridges preserve their bit order and replace the old implicit access assumptions.

| Existing source | Mechanized evidence | Boundary |
|---|---|---|
| RV-01 | `Octets.go_byte_array_stream_bit`, `Primitive.be_digits`, `Primitive.digits_be`, `ScalarOrder.put_spec`, `ScalarOrder.get_spec`, `Scalars.send_spec`, `Scalars.read_spec`, `Scalars.roundtrip`, `Adjacent.field_correct`, `CheckedWire.conversion`, `FieldGate.transmitted`, `FieldGate.received`, `FieldGate.priority`, `FieldGate.measured_frame` | Use the checked carrier and directional order. |
| MC-P2 | `ByteSpan.preserved`, `ByteSpan.transmitted`, `CheckedWire.indexed`, `CheckedWire.retain`, `CheckedWire.replay_exact`, `Retention.loss`, `Retention.stale`, `SizedCopy.measured`, `SizedCopy.success`, `StringGate.exact_size`, `StringGate.accepted` | Storage rights and availability are independent facts. |
| SP-02 | `SharedWord.recover_mask`, `SharedWord.disjoint`, `SharedWord.acquired`, `SharedWord.sole_commit` | Consumer identity comes from the checked binding. |
| QC-P2 | `Masks.ownership`, `Masks.duplicate_rejected`, `GroupMask.owners` | Count mapping is separate. |
| LC-P2 | `Members.typed`, `Members.complete`, `GroupRun.series`, `Closure.external_frame`, `Closure.simulation`, `Closure.interpretation`, `Closure.nested_control`, `Closure.rollback` | Induct through selected exact children. External value interpretation remains conditional. |
| PT-P2 | `GroupMask.member_spec`, `Members.first_fault`, `GroupRun.receive`, `GroupRun.send`, `GroupRun.series`, `GroupRun.path` | Relative cursor inside a saved word, one physical site. |
| OC-P2 (§12.14) | `Adjacent.join_correct`, `GroupMask.owners`, `SharedWord.acquired`, `SharedWord.sole_commit`, `SharedWord.extract_exact`, `CheckedWire.safe_address` | Effects outside the cut and partial writes remain staged. |
| BT-P3 | `SharedWord.stable_key`, `MaskMatch.intersection`, `MaskMatch.disjoint`, `KeySpace.separation`, `Components.both`, `Inventory.removed` | Key intersection must use the reachable domain. |
| JR-P3 | `SharedWord.subword`, `Components.member`, `Components.stable`, `Components.lost_column`, `Components.controls`, `Observers.off_mask` | Actual directional alias resolution is a separate selector obligation. |
| OC-P4 (§12.42) | `Members.inverse`, `Observers.typed_in`, `Observers.typed_out`, `Observers.mutations`, `ScalarCycle.idempotent`, `GroupRun.aborted`, `GroupRun.join` | A reserved protocol value still needs independent membership evidence. |
| UB-P5 | `GroupRun.path`, `GroupRun.series`, `GroupRun.aborted` | Selected empty events differ from missing groups. |
| PE-P3 | `GroupMask.assembled`, `SharedWord.sole_commit`, `Members.first_fault`, `GroupRun.before_member`, `Inventory.ownership`, `Inventory.fixed_span`, `Observers.constrained` | The active ordered declarations include all fixed and explicit spare masks. |

F08 uses `FieldGate.located`, `FieldGate.transfer`, `SizedCopy.preflight`, `StringGate.priority`, `Coordinates.shift_spec`, `CheckedWire.within_exact`, `CheckedWire.checked_step`, `Access.precedence`, `FieldRun.rejection`, `FieldRun.send_rejection` and `WireCycles.overflow_before_truncation`. The arithmetic is over naturals with a checked bound. This does not assert machine refinement.

**A2-COMMON-001/003 and A3-COMMON-004/006/010/012/017 (PARTIAL).** [Comparisons](../../../../formal/lean/Comparisons.lean) records the actual entry and child return, funds comparisons in eight dimensions before the successor, and preserves earlier history. [UseSites](../../../../formal/lean/UseSites.lean) isolates suppression and versioned extent evidence. [ExitTests](../../../../formal/lean/ExitTests.lean) checks compound threshold tests. [DelegateRules](../../../../formal/lean/DelegateRules.lean) resolves the singular framed interface. [ChildLease](../../../../formal/lean/ChildLease.lean) rejects unowned release evidence before trusting a private report. Run 52982693321 required reducing the count assertion, the saved send plan, projection at an intermediate cursor, and equality after block induction and protected release.

**A3-COMMON-003, 008–009 and A2-COMMON-001–003 (PARTIAL).** Review of 06c13bcf exposed an ordering gap in the outgoing shared group. At p=0, E=4, a byte available and two four-bit members, the former model could charge a member before failing at bit 4. GroupRun now gates assembly by the declared extent and address bound, including the competing overflow at bound 7. This corrects the model only. [ItemHeaders](../../../../formal/lean/ItemHeaders.lean) derives the two acquisitions for unsigned key and bit length from storage under the supplied reserved ceiling. Counted traversal links rank, paid header calls and actual body disposition, including mixed failures. Other framing families need their own header adapters. [CheckPlans](../../../../formal/lean/CheckPlans.lean) binds the supported CHECK expressions and ordered rules at their applicable exits given resolved column widths. [EnumSources](../../../../formal/lean/EnumSources.lean) relates explicit wire assignments to declaration order and PB numbers, separating omission and zero. These results do not establish whole-descriptor validity.

**A3-COMMON-003 and A2-COMMON-001/003 (PARTIAL).** [Inventory](../../../../formal/lean/Inventory.lean) derives every contribution from the ordered declarations on both successful paths. The unique primary writer or input owner is now indexed by the declared spans at arbitrary origin. Deleting any member, even a spare, changes the checked range list. A fixed piece must occur verbatim in the saved word. [MessageRules](../../../../formal/lean/MessageRules.lean) recovers SEQUENCE, real-group selection and ordered exit checks at one resolved owner. Both rely on the loaded use-site bindings. Complete selector components and child closure remain distinct obligations.

**A3-COMMON-002/003 (PARTIAL).** Review of 06c13bcf accepted the primitive bit formulas but identified entry assumptions. [SizedCopy](../../../../formal/lean/SizedCopy.lean) gates packed storage by address and both resolved SIZE domains, including A0/3 at MAX 2 and p=1 with length 2^64−1. [FieldGate](../../../../formal/lean/FieldGate.lean) checks representable coordinates and separates declaration measurement from the preflighted writing action. FieldRun.emit and SliceStep.run are inner actions only. [Components](../../../../formal/lean/Components.lean) uses ordered context and saved views on real group results. It relates slices to shift and mask, compares the whole key at a fixed binding, rejects a lost column, and distinguishes a new reachable collision from an irrelevant bit change.

**A2-COMMON-001/003, A3-COMMON-005/008/009/016 (PARTIAL).** [KeySpace](../../../../formal/lean/KeySpace.lean) supplies all in-width tuples once, including 3 for two bits, for separation, priority and inverse indexing. Restricting this mathematical set requires independent reachability evidence. [SchemaOwners](../../../../formal/lean/SchemaOwners.lean) ties options to unique PB owners, files and host kinds in the loaded closure. [NestedItems](../../../../formal/lean/NestedItems.lean) iterates a bounded hierarchy of counted frames with fresh instances, retained histories and terminal nested failures. This framing family does not cover every recovery policy.

**A3-COMMON-002–004, 008–010 and A2-COMMON-001/003 (PARTIAL).** [StringGate](../../../../formal/lean/StringGate.lean) connects admitted SIZE rules to the bounds of packed bits and physical octets. [Closure](../../../../formal/lean/Closure.lean) inducts over the selected finite access tree, including absent, sequence, exact edge and covered private delegate. Its observations are wire geometry, reads, per-piece widths, rollback and external frame preservation. The external interpretation, choice of active sites and scheduling of entry charges belong to separate contracts. [NestedProof](../../../../formal/lean/NestedProof.lean) relates nested counted execution to independently stated history and recovery conditions for the two-header family. [ClosureProgram](../../../../formal/lean/ClosureProgram.lean) checks the whole declared owner list including undecorated fields under fixed use evidence and environment. Row selection and context derivation need their own coverage.

**A3-COMMON-002/003, 008/009 and A2-COMMON-001/003 (PARTIAL).** The 7732b422 source review accepted the primitive gates within their hypotheses pending compilation. It identified a weaker nested postcondition. Geometry can preserve width one even if a fixed one becomes zero. Closure.interpretation now preserves the declaration relation at each depth, with independent delegate interpretations, and rejects that mutation. [Observers](../../../../formal/lean/Observers.lean) derives key stability from individual in-mask bits, checks the declared BOOLEAN spare at every origin and connects successful members to typed values. [NestedReplay](../../../../formal/lean/NestedReplay.lean) constructs sufficient depth and resources for a physically available parent with functional recovery labels. [ChoiceUse](../../../../formal/lean/ChoiceUse.lean) and [LinkedSchema](../../../../formal/lean/LinkedSchema.lean) link real oneofs, arm membership, named and inline tables and the acyclic type graph under fixed use evidence.

**A3-COMMON-002 and A3-COMMON-003 · REVIEWED at [00108462](https://github.com/odango-chan/jiesheng-codec/commit/0010846250a61b66e11f1592bbf05c257c34a803).** [Lean](https://github.com/odango-chan/jiesheng-codec/actions/runs/52985039911), [documentation](https://github.com/odango-chan/jiesheng-codec/actions/runs/52985040141) and [schema](https://github.com/odango-chan/jiesheng-codec/actions/runs/52985040000) passed. Independent source review confirmed the fixes to address and SIZE gates, whole-word preflight, missing primary and key parts, and the nested fixed-bit counterexample. The primitive entry points use FieldGate, SizedCopy and StringGate at an interpreted legal type and order, a live admitted frame, independently resolved extent, authorized storage and scheduled costs. Ownership assumes the selected finite tree, ordered declarations, fixed binding and checked bounds. Observer invariance concerns positions outside the declared observation intervals. External interpretations enter only on successful private handoffs under independent contracts. This closes the two common mathematical claims. A2 source acceptance, concrete routing, protocol policies, actual external code and machine refinement are separate.

**A2-COMMON-001–003 (PARTIAL).** [SchemaReads](../../../../formal/lean/SchemaReads.lean) and [SchemaEvents](../../../../formal/lean/SchemaEvents.lean) recover typed member references from the loaded closure and trace the event that precedes an expression use. [ClosureExamples](../../../../formal/lean/ClosureExamples.lean) exercises concrete nonempty admission, bad owners and recursive rejection. [ProgramSpelling](../../../../formal/lean/ProgramSpelling.lean) constructs raw requests from bound options with visible names and retained provenance. `resolvable_of_unique_visible` derives a resolving token for an item from a unique visible declaration, a closed import DAG, nodup declarations and membership of the item's file in `g.files`; `writable_of_declared` uses the declaration-level `Declared` predicate to discharge the per-item name-existence premise while keeping singleton-key and formation obligations explicit. `model_of_admitted` turns any `LinkedSchema.Admitted` schema into `ProgramSpelling.model` using `spellable`; `reconstruct_admitted` then yields a printed request list that `interpret` maps back to exactly that schema under the same source and evidence. This removes a separate spelling-model premise for admitted schemas, but does not construct admission from arbitrary erased authoring. `typed_present_source` and `present_origin` give the PRESENT counterpart to `ref_origin`: a successful present-mode binding fixes its activation event, has strictly smaller rank than the consumer event, retains the source spelling and identifies an actual loaded source field. Callers still supply unique visible declaration witnesses where they are not derived. Arbitrary erased intentions need independent reconstruction.

**A3-COMMON-004/006 and 008/009 (PARTIAL).** [CallStack](../../../../formal/lean/CallStack.lean) distinguishes pre-entry failure from child failure and keeps the logical occurrence and original diagnostic through ancestor unwinding. [Outgoing](../../../../formal/lean/Outgoing.lean) binds the fresh projection, mapped physical count and actual item contents to the emitted outer length. [PaidTail](../../../../formal/lean/PaidTail.lean) connects a successfully parsed prefix and charged discard to the actual measurement journal. [Endpoint](../../../../formal/lean/Endpoint.lean) checks local overrides and suppressed inherited bounds against exact physical reads and measured writes. NestedItems.handoff and instances track paid continuation and attempted work. Further evaluation and review of the full directional schedule remain open.

### A3-COMMON-004/006 · Sequence, boundaries and physical measurement

The selected path supplies the active instances, independent stop evidence, unit and order. T3 and F02 use the mathematical decoded cuts separately from private writes. An explicit child closes with `Sequences.explicit_tail`, a returned span stays with its owner, and an authorized discard has no retained payload. The finite control cases below are regression evidence only.

| Existing source | Mechanized evidence | Boundary |
|---|---|---|
| SP-03 | `Dispatch.handoff`, `Phases.before_length`, `SelectedLength.before_key`, `SelectedLength.combined`, `SelectedLength.controls`, `Phases.stationary`, `Phases.recursive`, `Frames.guarded_product` | NoLength has no acquisition. An actual zero still has a carrier. |
| QC-P4 | `Decomposition.complete`, `Decomposition.sound`, `Decomposition.unique`, `Decomposition.external`, `Blocks.physical` | Variable children carry independent prefix evidence. |
| CS-P2 | `Counted.prefix_reserve`, `Decomposition.sibling`, `Edges.successor`, `Nesting.owned_sequence`, `ProbeLoop.transfer_end` | Each continuation starts at the returned cursor. |
| OC-P5 (§12.42) | `Trailers.prefix_iff`, `Trailers.truncated`, `Blocks.conservation`, `Blocks.once` | Includes an empty active block. |
| UB-P4 | `Blocks.owner`, `Phases.independent`, `Phases.parent_consumes`, `ValueBridge.absence` | Inheritance of the remaining bound requires a last active path or independent evidence. |
| SP-05 | `Inverse.send_key`, `Forward.one_forward`, `Envelope.write_exact`, `Outgoing.actual` | Fix the directional binding. Only the fresh outgoing projection is measured. |
| QC-P5 | `Emission.measured`, `Emission.exists_write`, `Outgoing.sequence`, `Outgoing.actual`, `ValueBridge.count_first` | Physical count, projected SIZE, prefix representability and measured length are separate gates. |
| VB-P2 | `Comparisons.history`, `Comparisons.wrong`, `ValueBridge.independent`, `ValueBridge.span`, `ValueBridge.absence` | Derive the endpoints and cardinality before testing assertions. |
| LC-P3 | `ProbeLoop.earliest_iff`, `ProbeLoop.limiting_miss`, `ProbeLoop.probe_failure`, `EndLoop.advanced`, `Phases.final_peek` | Use a certified stop or a charged marker. |
| LB-P2 | `Regions.receive_exact`, `Regions.send_exact`, `Frames.length_bridge`, `Envelope.one_measure`, `Envelope.protected_suffix` | Certified preceding coverage is a use-site prerequisite. |
| IR-P3 | `Dynamic.paid_frame_iff`, `Dynamic.failed_child`, `Decomposition.exact_iff`, `Envelope.read_exact`, `Envelope.feasible` | The narrower ceiling applies before body effects. |
| CL-P2 | `Dispatch.before_rows`, `Dispatch.frozen_ticket`, `Phases.before_length`, `SharedWord.acquired`, `Inverse.index_exact` | A missing key cannot act as a miss. |
| EX-P5 | `EndLoop.complete`, `Counted.strict_progress`, `Residuals.no_repair`, `PaidTail.measured`, `Emission.faithful` | No unconditional cross-direction identity. |
| IH-P3 | `UseSites.local_only`, `UseSites.revalidate`, `UseSites.suppression` | Changing a revision, instance or source invalidates old evidence. |
| FD-P2 | `Derivation.exact_window`, `Regions.rest_exact`, `UseSites.exact_scope`, `Inventory.ownership` | An unproved remainder cannot become a bound. |
| ES-P3 | `UseSites.shared_unit`, `Derivation.erase_extent`, `Derivation.mismatch`, `SizeUnits.unique_padding` | Width erasure is conditional on the independent use owner. |
| NI-P3 | `Decomposition.exact_iff`, `MappedRun.decode_iff`, `MappedRun.send`, `Outgoing.actual`, `Blocks.controls` | A counted zero never synthesizes a child. |
| NI-P11 | `UseSites.suppression`, `Endpoint.decode`, `Endpoint.encode`, `Endpoint.controls`, `Envelope.read_exact`, `Envelope.write_exact`, `Envelope.feasible` | Check each chosen alternative and the actual unit. |

**A3-COMMON-004/010–012 and A2-COMMON-001/003 (PARTIAL).** [CallWire](../../../../formal/lean/CallWire.lean) connects the nested call tree to physical C1 storage and prepaid field transfers. Its staged coverage view is insufficient for retry. [Prebind](../../../../formal/lean/Prebind.lean) and [Rebound](../../../../formal/lean/Rebound.lean) construct the lexical type context before evaluating dependencies and check it against final declarations. [PrivateCall](../../../../formal/lean/PrivateCall.lean) uses the bound error map, validated private leases and the measurement result as the producer token. Invalid measurements have no retry path. Review found that the numeric site projection alone could conflate two denied tests at one cursor. [Located](../../../../formal/lean/Located.lean) retains the indexed site and checks refused usage against the prefix before that event. It projects to the earlier Funding semantics for comparison and dispatch. Cleanup and coverage across ancestor failure still require the public transactional adapter.

**A3-COMMON-004/011/012 and A2-COMMON-001/003 (PARTIAL).** [CallFunds](../../../../formal/lean/CallFunds.lean) supplies a charged tree entry and pays rollback work before descent. Unwind restores live occupancy and holds while preserving cumulative use and peaks, including an earlier successful retained result followed by a failed sibling. A bare Owned leaf does not establish payment. Escrow with nonzero settlement after refusal is excluded from this entry. [Allowance](../../../../formal/lean/Allowance.lean) translates the actual residual limit, including prior held units, to local runs and joins retained occupancy across siblings. [Worklist](../../../../formal/lean/Worklist.lean) orders finite expansions of a pending task, including zero-width iterations, smaller dependencies and returning cleanup. Concrete schedules still have to exhibit their corresponding transitions. [RegistryKeys](../../../../formal/lean/RegistryKeys.lean) checks normalized registry blocks against versioned identifiers. [AncestorFrames](../../../../formal/lean/AncestorFrames.lean) follows indexed parent instances before traversing singular members.

**A3-COMMON-004/008/009/011/012 (PARTIAL).** [CallSeen](../../../../formal/lean/CallSeen.lean) propagates paid physical marks across nested calls. [Prepaid](../../../../formal/lean/Prepaid.lean) charges rollback before descent and proves prefix usage on refusal. Positive deferred costs in the older Escrow calculation are reservation arithmetic only. [Checkpoint](../../../../formal/lean/Checkpoint.lean) restores parent live, depth and holds on denial and preserves the reported location and prefix usage. [Pending](../../../../formal/lean/Pending.lean) combines scoped typed errors, recovery records and pending diagnostic selection under bounded inspection. Actual inspection order and the origin of the continuation remain to be justified.

PE-P6 input accounting for the keyed repeat family uses [InputBudget](../../../../formal/lean/InputBudget.lean) and [RepeatCoverage](../../../../formal/lean/RepeatCoverage.lean). Use `RepeatCoverage.program` with `InputBudget.execute` on the same physical input ledger. The symbolic producer records bit widths at absolute starts, never a caller estimate of new octets. The interpreter computes each atomic demand using the current paid marks. `result`, `refusal` and `all_paths` relate the executed prefix to the eight-dimensional schedule, marks and exact deduplicated input usage even on refusal. `header_reads` and `field_charge` bind the spans to the two real header words and typed checks. `actual_items`, `recovered`, `before_access` and `after_access` cover recursive counted execution, local rollback, adjacent C1 calls and retry. Input and output namespaces remain separate. Raw descriptor callbacks alone and unpriced symbolic widths are not evidence of coverage. The adapter assumes one physical input identity. Record overhead alone reads no data. The executable skip also accounts for its physical interval. Other plans, output coverage and legality of resource releases still require their own composition.

**A3-COMMON-004/011/012/017 (PARTIAL).** [Invocation](../../../../formal/lean/Invocation.lean) constructs charged frame and sequential jobs. The retained book determines the next sibling's limits. Both a protocol error and a resource refusal after a successful child restore the entry value. [InspectionOrder](../../../../formal/lean/InspectionOrder.lean) restricts pending visits by actual bounds, path, index, selected subtree and exact resumption position. This is conditional on the prescribed inspection schedule and its verified outer headers. [Verdict](../../../../formal/lean/Verdict.lean) orders paid actions with precise refusal sites. Full constructor coverage and the composition of bounded aggregates remain open. The RepeatCoverage sibling control checks a failed then a successful body sharing an octet.

**A3-COMMON-004/006/015/017 (PARTIAL).** [Following](../../../../formal/lean/Following.lean) takes the minimum from the active successor shape and ties unprefixed admission to the same sequential parse. Directional rule lookup supplies the child, selected branch, provenance, region and units for Endpoint. An independent decoded measure or an optional send assertion is still required by the respective use. [MeasuredRows](../../../../formal/lean/MeasuredRows.lean) and [JointSizes](../../../../formal/lean/JointSizes.lean) generate finite field assignments, measured writes and witnesses with a common parent. Exclusion by an upper bound is distinct from attaining a maximum. [PairRules](../../../../formal/lean/PairRules.lean) and [Aggregate](../../../../formal/lean/Aggregate.lean) cover adjacent pair checks, second witnesses and guarded saturated counts on a supplied projection. General activation, complete root scheduling and review remain open.

**A2-COMMON-001/003 and A3-COMMON-004/005/006 (PARTIAL).** After review, LinkedSchema uses [OrderedGroups](../../../../formal/lean/OrderedGroups.lean) on the actual declaration stream. ClosureExamples rejects the 7 and 9 bit claims on an eight bit group. [SetHeaders](../../../../formal/lean/SetHeaders.lean) validates even unused SET definitions before local binding. ChoiceSources uses [KeyConstants](../../../../formal/lean/KeyConstants.lean) on expression trees. The typed sum of two ones cannot be a one bit static key. [PhaseOrder](../../../../formal/lean/PhaseOrder.lean) uses the unvisited suffix of the admitted list chain, excluding a return to an earlier list. [Acquisition](../../../../formal/lean/Acquisition.lean) takes shared projections and paid cursor prefixes in order. Its successful evidence fixes the endpoint, observations and one debit per acquisition. Dispatch to the selected framing action requires that same endpoint. [C2Gate](../../../../formal/lean/C2Gate.lean) charges the transition and keeps the cursor and ownership unchanged across exit tests. [CheckedTail](../../../../formal/lean/CheckedTail.lean) derives physical availability from a paid octet length and required octet in the A-F2 fixture and checks refusals, truncation and independent send assertions. [C2Node](../../../../formal/lean/C2Node.lean) embeds the zero-width gates in the charged call tree with physical marks. Arbitrary layouts and independent verification of the combined entry remain open.

**A2-COMMON-003 and A3-COMMON-004/005/006/017 (PARTIAL).** [IndexedSites](../../../../formal/lean/IndexedSites.lean) distinguishes a repeated call frame from a direct descent through a collection. [Disposition](../../../../formal/lean/Disposition.lean) carries the paid tuple, post-key cursor and marks to the row action. [SelectedLength](../../../../formal/lean/SelectedLength.lean) pays for a dependent prefix only on VALUE and protects the actual successor minimum. The older Phases.receive is conditional on an already eligible branch and post-key cursor. [C2Scope](../../../../formal/lean/C2Scope.lean) links transitions, tails, stationary checks and nested failure. [MarkerCommit](../../../../formal/lean/MarkerCommit.lean) stages parent and child marker writes under a common limit. [MatchReach](../../../../formal/lean/MatchReach.lean) connects paid downward reachability to the physical ledger. These results still require the corresponding admitted inputs, use binding and independent review.

**Historical evidence for A3-COMMON-011/012/015/017 (PARTIAL).** The two OC-P5 labels refer to different archive sections. The following rows separate conditional admission, execution, recovery and observations. They are not independent status declarations.

| Archive obligation | Checked declarations | Applicability and remaining limits |
| --- | --- | --- |
| ER-P2 | `Located.full`, `Located.denied`, `Located.prior_usage`, `Funding.simulation` | Fixed schedule. Site includes direction, source, path and comparison. |
| ER-P3 | `Pending.eligible`, `Pending.paid_decision`, `InspectionOrder.recovery`, `InspectionOrder.authority`, `Invocation.rollback` | On bounded selected visits. A constructor must establish the prescribed visit tree. |
| ER-P4 | `Funding.rejection`, `Funding.faithful`, `Funding.complete`, `Funding.choices` | Conditional on admission of a source choice, with separate soundness and completeness. |
| OC-P5 (§12.14) | `Invocation.rollback`, `Invocation.refused`, `Checkpoint.denial`, `CallFunds.released` | Commit to the caller remains reversible. Diagnostic and accounting evidence remain private. |
| ER-P5 | `Spend.permission`, `Allowance.equivalent`, `Allowance.permitted`, `Prepaid.no_post_debit`, `Worklist.terminating` | Schedule legality is independent of budget. External settlement requires its own contract. |
| DC-P5 | `Worklist.wait`, `Worklist.iteration`, `Worklist.recover`, `Worklist.scheduled`, `Causal.causal_replay` | The concrete residual machine must establish the rank map and checkpoint refinement. |
| NI-P19 | `Allowance.first_cut`, `Invocation.child`, `Invocation.handoff`, `Invocation.refused`, `CallFunds.sibling_control` | Both directions at the authorized job boundary. Base must be attained and bounded. |
| PE-P6 | `InputBudget.all_paths`, `RepeatCoverage.actual_items`, `RepeatCoverage.sibling_control`, `RepeatCoverage.skipped_span`, `RepeatCoverage.bypass_control`, `RepeatCoverage.recovery_control`, `CallSeen.retry` | One physical input identity, including recovery. Output and unrelated buffers remain distinct. |
| JS-P3 | `MeasuredRows.estimate_iff`, `JointSizes.join_iff`, `JointSizes.combined`, `IndexedSizes.witness` | Finite shapes under the same selector, parent assignment and admitted predicate set. |
| JS-P4 | `JointSizes.project_iff`, `JointSizes.removed`, `JointSizes.maximum`, `Feasibility.deletion_test` | Delete the tested premise before inferring the reachable projection. |
| RV-04 | `ExitInputs.ordered_checks`, `Verdict.first`, `PairRules.inspected`, `PairRules.second` | Fixed direction and occurrence projection. |
| FM-P3 | `Matches.merge_paths`, `Matches.merge_count`, `Matches.merge_kept`, `Aggregate.exact_count` | Already evaluated and defined predicates. Keep the first physical witnesses. |
| FM-P4 | `Projection.original_index`, `Aggregate.threshold`, `Receivers.failed_count` | The owner of a recovered aggregate still needs the actual scope exit. |
| FM-P5 | `Projection.send_projection`, `PairRules.projection`, `Aggregate.active` | Proposed output only. No unconditional inverse is inferred. |
| IR-P4 | `Verdict.sequence`, `Verdict.decline`, `Aggregate.late`, `Witnesses.witness_order` | Late errors survive saturation. Prove the owner supplies the completed projection. |
| CL-P3 | `Verdict.trace`, `Aggregate.dependency`, `Aggregate.threshold`, `PairRules.at_most` | Comparison visits and second witness. A scope must establish tail precedence and recovery identity. |

**A2-COMMON-003 and A3-COMMON-005/016/017 (PARTIAL).** [CallPaths](../../../../formal/lean/CallPaths.lean) and Rebound require both directions on every call in the verified closure. [UseControls](../../../../formal/lean/UseControls.lean) separates repeated callers and denies borrowing a missing ancestor through an alternative route. Activation evidence and event ranks still require their own validation. [Supply](../../../../formal/lean/Supply.lean) checks ordered supplied key evidence. [OneChoice](../../../../formal/lean/OneChoice.lean) filters the finite structural inverse, pays once, and checks the representative forward at the selector entry. The semantic validity of declared alias classes is a Load obligation. [MatchEval](../../../../formal/lean/MatchEval.lean) and [MatchMerge](../../../../formal/lean/MatchMerge.lean) link guarded predicate execution, paid witnesses and committed groups. Full use-specific composition remains under review.

**A2-COMMON-002 and A3-COMMON-005/006/017 (PARTIAL).** [FreshHosts](../../../../formal/lean/FreshHosts.lean) constructs fresh names, owners and legal tags in a given host. [PaidEmission](../../../../formal/lean/PaidEmission.lean) charges physical bit writes on a measured plan and checks actual bytes and surrounding frame. [ExitSchedule](../../../../formal/lean/ExitSchedule.lean) compiles ordered admitted tests for the active direction into stationary checks after the tail. [ExitOwners](../../../../formal/lean/ExitOwners.lean) connects original paths, per-owner witnesses and scoped local recovery. The proof assumes admitted rule bindings and does not establish protocol-specific assertions.

**A2-COMMON-002 and A3-COMMON-008/009/011/012 (PARTIAL).** [ListAuthor](../../../../formal/lean/ListAuthor.lean) prints list policy combinations and [ArmLists](../../../../formal/lean/ArmLists.lean) recovers an active empty list from a fresh message arm. Typed naming, admissible PB ranges and available tags are explicit. [ActualProbe](../../../../formal/lean/ActualProbe.lean) obtains the field and previous values from the classified, paid prefix of an inspection and derives its input demand. Pending.crossing reports the first excluded bit, giving input truncation priority on a tie. RepeatCoverage.program uses the covered family: each skipped span atomically charges all previously unseen physical octets with the disposition record. The earlier nonreading recovery calculation concerns only the record overhead. Composition across all pending inspections and independent review remain open.

**A2-COMMON-004 and A3-COMMON-005/016 (PARTIAL).** [ConditionsV8](../../../../formal/lean/ConditionsV8.lean) distinguishes omitted direction, conflict and identity drift on versioned conditions. [SealedChoice](../../../../formal/lean/SealedChoice.lean) sends a selected key and its measured branch to charged emission without a table argument. It proves single ownership of prefix components, no re-selection on a child failure and retained key identity for EMPTY. Assumes a loaded partition of physical and saved components and the separate measurement contract of each selected child.

**A2-COMMON-004 and A3-COMMON-015 (PARTIAL).** [RolesV8](../../../../formal/lean/RolesV8.lean) checks competing raw field roles before deriving prefix and size information. [WireShapes](../../../../formal/lean/WireShapes.lean) generates actual fields, count carriers, shared observations and nested regions in a closed family. Exhaustion requires physical progress. The checked list wrapper reader is named readWrapper to distinguish it from a prohibited proof command. No audit rule changed.

**A2-COMMON-004 and A3-COMMON-011/012/014/015 (PARTIAL).** [V8Rows](../../../../formal/lean/V8Rows.lean) checks the joint row, position and direction. [V8Calls](../../../../formal/lean/V8Calls.lean) ties extent erasure to the intrinsic source. [ActualSizes](../../../../formal/lean/ActualSizes.lean) places complete partitions on one buffer, reads the actual keys and carriers and removes the tested interval throughout the syntax. [ResidualWork](../../../../formal/lean/ResidualWork.lean) executes deferred prerequisites, routing and bounded repetition with a strictly decreasing list of ranks and relates actual checkpoints to charged plans, including refusal. [Completions](../../../../formal/lean/Completions.lean) characterizes early decisions by invariance on each reachable observation class, with an executable finite check for row visits and targets. A use must still prove reachability and binding of its supplied observations.

**A2-COMMON-002/003/004 (PARTIAL).** Review of 0cdd9f74 exposed a self-sized field, two equal-typed children sharing one leaf declaration, and a shared type reached by different keys or parents. Operands keeps the source spelling. [IndexedRefs](../../../../formal/lean/IndexedRefs.lean) reconstructs each physical owner. [ReadOrder](../../../../formal/lean/ReadOrder.lean) compares the named member with the current slot in its own frame, including an ascent to a caller. CallPaths indexes dispatch uses by row and key. Rebound.plans and physical_ref concern the individual route results, not just the seed graph. [RouteExamples](../../../../formal/lean/RouteExamples.lean) inspects distinct parent references in those plans. [GuardOrigins](../../../../formal/lean/GuardOrigins.lean) checks direct guard evidence. Arbitrary implication and short-circuit path conditions remain open. [AuthorFields](../../../../formal/lean/AuthorFields.lean) proves `product_exact`: for legal intents, successful authoring returns exactly the supplied intent list and implies a ready host with distinct group identities; `product_gate` and `sequence_write_unique` isolate the two halves. `sequence_exact` and `product_read_exact` characterize arbitrary supplied member lists: successful product is equivalent to pointwise read success, ready host and distinct group identities; `sequence_readable`, `product_readable` and `product_reject_iff` give existence and exact rejection without claiming decoded members are canonical write outputs. [TreeBounds](../../../../formal/lean/TreeBounds.lean) recovers ordered field intents and primitive admissibility. [GuardExpansion](../../../../formal/lean/GuardExpansion.lean) transports ordered predicate observations under the same activation. [V8Controls](../../../../formal/lean/V8Controls.lean) exercises role conflicts, mutation and placement. Other decorations and the complete authoring and expansion relations still require composition.

**A3-COMMON-004/006 (PARTIAL).** At 0cdd9f74 the last-field projection hid earlier child fields and an exit violation could lose its witness. [C2Evidence](../../../../formal/lean/C2Evidence.lean) retains the complete ordered value and the located exit. [C2Meaning](../../../../formal/lean/C2Meaning.lean) independently compares every field with the source stream or selected output values. [C2Origin](../../../../formal/lean/C2Origin.lean) identifies the failing gate. [C2Members](../../../../formal/lean/C2Members.lean) passes the staged value to a parent test. [C2Controls](../../../../formal/lean/C2Controls.lean) distinguishes equal last fields and same-position refusals. SelectedLength.start deducts a common successor before acquiring a key, then uses the remaining local suffix once. The 8-bit and 24-bit controls detect late and duplicate reservation. SelectedLength.derive_exact assumes a positive scale and an enclosing cap inside the coordinate limit. Dynamic.precharge and paid_invalid align invalid boundary attempts with CheckedTail. [PrefixRun](../../../../formal/lean/PrefixRun.lean) reads a selected finite shape under a physical mask. [FrameTail](../../../../formal/lean/FrameTail.lean) joins that prefix to a bounded discard and a carrier on either side. [Retransmit](../../../../formal/lean/Retransmit.lean) measures the outgoing representation without the discarded tail, then writes a fresh carrier and prefix. These adapters assume an admitted layout and separate entry work as documented. They do not yet compose every constructor at root.

**A3-COMMON-010/015 (PARTIAL).** [PrivateSpan](../../../../formal/lean/PrivateSpan.lean) threads the private measurement token and ledger into the output handoff, conditional on an isolated delegate interface. External implementation conformance and full error translation are separate. [IndexedSizes](../../../../formal/lean/IndexedSizes.lean) splits a finite counted parent at a real ordinal and requires both predecessor and successor witnesses for pruning. These are new proofs. The following evidence applies to the stated closed family, without assuming that every admitted source is already lowered to it.

| Historical obligation | Checked evidence | Scope |
| --- | --- | --- |
| JR-P2 | `IndexedSizes.trials_iff`, `IndexedSizes.witness`, `IndexedSizes.prune`, `IndexedSizes.controls` | A key is local to its own physical instance. No row witnesses a missing ordinal. |
| EX-P2 | `WireShapes.runs_iff`, `WireShapes.projection`, `ActualSizes.key_control`, `ActualSizes.size_control` | Finite selected layouts with an explicit predecessor for each exact extent. |
| NI-P20 | `WireShapes.runs_iff`, `WireShapes.fills_iff`, `ActualSizes.place`, `ActualSizes.count_word` | Consecutive bit partitions for a closed product and counted repetitions. |
| NI-P24 | `ActualSizes.independent`, `ActualSizes.deletion`, `ActualSizes.length_word`, `ActualSizes.maximum` | Remove the tested premise first. A nonempty upper projection has an attaining placement under the other premises. |
| NI-P29 | `WireShapes.drain_iff`, `WireShapes.fills_iff`, `WireShapes.projection`, `IndexedSizes.trials_iff` | Exhaustion uses positive progress and a decreasing remaining region. |

**A2-COMMON-003 and A3-COMMON-005/016 (PARTIAL).** [BranchFacts](../../../../formal/lean/BranchFacts.lean) propagates positive evidence from an evaluated branch. [ReadingRank](../../../../formal/lean/ReadingRank.lean) orders completed sibling positions with a common path prefix. General static implication and measurement schedules need additional evidence. [BoundRows](../../../../formal/lean/BoundRows.lean) specializes masked columns while keeping every billable visit in source order. It distinguishes missing components, unavailable keys and missing rows, and uses the same physical occurrence for the reference and payload. The executable payload check requires the independent child contract for the selected row. Structure now uses Dynamic.frame_split so an unfunded boundary cannot enter the child.

**A2-COMMON-003 and A3-COMMON-011/012/017 (PARTIAL).** [BoundaryOrder](../../../../formal/lean/BoundaryOrder.lean) relates a returned local length dependency to the declaring slot. [ProducerPaths](../../../../formal/lean/ProducerPaths.lean) distinguishes dependency events by entry, invocation, field and phase. [PaidProbe](../../../../formal/lean/PaidProbe.lean) decomposes the first local failure of a typed body at its paid prefix. An authorized recovery must still price the residual interval and pass the updated ledger to the next inspection.

Review at e738a998 exposed loss of the witness in Boolean projection, copied outgoing indices and a freely supplied order projection. [Reached](../../../../formal/lean/Reached.lean) and [Found](../../../../formal/lean/Found.lean) preserve original positions and paired evidence under explicit predicate contracts. [OrderKeys](../../../../formal/lean/OrderKeys.lean) numbers the physical history before filtering, builds proposed starts from measured writes and checks the AOB and AB controls. [OneExit](../../../../formal/lean/OneExit.lean) charges one bounded word check before writing the measured output. `OneExit.classified` now exhausts all local outcomes: assertion refusal and error, followed after assertion success by write refusal, write error or completion, each retaining its book and fault identity. The earlier ExitOwners.single_contribution compares already indexed lists only. It cannot justify copying receive coordinates to a retransmission. The remaining scope includes the connection to all compiled exit tests, recovery and publication.

**A2-COMMON-002 and A3-COMMON-001/011/012/017 (PARTIAL).** [DescriptorReady](../../../../formal/lean/DescriptorReady.lean) derives primitive option-tree typing and [ListShape](../../../../formal/lean/ListShape.lean) checks generated singleton tags and stopping alternatives. [ProofBind](../../../../formal/lean/ProofBind.lean) compiles witness-preserving TEST expressions. `ProofBind.once` composes `rule`-constructed checks, including compiled TEST-expression rules, with a measured physical write: success requires the rule's full fee and the write's tick fees, and returns the actual written output and final book. `ProofBind.composite` names the combined two-stage run, and `ProofBind.classified` exhausts assertion refusal/error plus write refusal/error/success after assertion success, retaining the actual books and fault sum. It does not cover arbitrary rules returned by the `other` branch, and it does not establish formula truth, recovery or publication. [BoundChecks](../../../../formal/lean/BoundChecks.lean) binds the remaining branches to immutable directional ledgers and resolved activation records. [ReplayGate](../../../../formal/lean/ReplayGate.lean) checks recovery authorization against the actual exit and retained usage. An absent or ambiguous record cannot supply a key. [ActualInspect](../../../../formal/lean/ActualInspect.lean) threads the physical recovery fee and history across inspected frames. [InspectBridge](../../../../formal/lean/InspectBridge.lean) compares these attempts to the paid flat family. Nested diagnostic continuations remain subject to separate evidence. [Reject](../../../../formal/lean/Reject.lean) characterizes the failure prefix at a sequence and a charged call, including denied attempts, child faults and failed return gates. Its leaf relations are explicit parameters. These rules still need lifting to the root.

**A2-COMMON-002/003 and A3-COMMON-001/004/011/012/017 (PARTIAL).** [ListBounds](../../../../formal/lean/ListBounds.lean) uses numeric bounds on author inputs for the generated list descriptor. `ListBounds.product_exact` now gives the reverse direction for every list of admissible intents: acceptance returns exactly that list and implies host readiness and distinct group identities. [BranchProof](../../../../formal/lean/BranchProof.lean) derives the read permissions of a checked expression. [BoundaryPaths](../../../../formal/lean/BoundaryPaths.lean) traces field length reads across caller slots. [CheckLink](../../../../formal/lean/CheckLink.lean) checks alignment of the annotated declaration plan with the operational list. [BoundExit](../../../../formal/lean/BoundExit.lean) links a loaded exit to its recovery owner and [ExitProbe](../../../../formal/lean/ExitProbe.lean) checks physical index 1 at bit 9 and wrong-source denial. [InspectedList](../../../../formal/lean/InspectedList.lean) compares a flat counted inspection with the ordinary receive loop through the first refused dimension.

`ExitProbe.coordinate` records the index distinction that the fixture previously obscured: `items[]` resolves to declaration index 1, whose field id is 8, and the retained second occurrence is at path `[1,2]` and bit 9. The fixture now stages and reads the same declaration index. `TreeFaults.lift` instantiates the induction hypothesis for the actual `Node.many` body; `RootFaults.primitive` normalizes the entered state and preserves overflow, truncation, region and first-denial order; `OneExit.once` cases the actual assertion and write runs. These are baseline repairs and do not change any parent status.

[TreeFaults](../../../../formal/lean/TreeFaults.lean) adds a first-failure relation to Denotation's success relation. Induction covers sequence, bounded regions, acquired guards and physical counts under the stated leaf contracts. [RootFaults](../../../../formal/lean/RootFaults.lean) discharges the error interfaces for Messages' raw transfer fragment and tests refusal before boundary derivation, invalid extent, refusal in the selected child and an exact-end mismatch. This terminal fragment lacks a recoverable coverage history after failure. Use the full ledger interfaces for recovery. The complete language root including call scopes, typed branches, exits and delegates remains open.

<a id="lean-entry-points"></a>
### Lean entry points

One navigation anchor per parent. Each anchor is a subresult. The [original rows](#assurance-map) still control dependencies, attached cases and scope. The #28 and M–U1 table contributes 157 keys and 180 A2/A3 assignments. These counts exclude the other source indexes and measure routing only. A partial result keeps its parent open until full review.

- `A2-COMMON-001` · PARTIAL · `AuthorLegal.legal_iff_admitted`
- `A2-COMMON-002` · PARTIAL · `Spellings.explicit_witness`
- `A2-COMMON-003` · PARTIAL · `NameResolution.same_token_two_field_ids`
- `A2-COMMON-004` · PARTIAL · `Expansion.program_exact`
- `A3-COMMON-001` · PARTIAL · `Messages.root`
- `A3-COMMON-002` · REVIEWED · `Scalars.coverage`
- `A3-COMMON-003` · REVIEWED · `Closure.interpretation`
- `A3-COMMON-004` · PARTIAL · `Sequences.scope_ok`
- `A3-COMMON-005` · PARTIAL · `ObjectRows.payload_after_choice`
- `A3-COMMON-006` · PARTIAL · `Dynamic.paid_frame_iff`
- `A3-COMMON-007` · PARTIAL · `Project.no_child`
- `A3-COMMON-008` · PARTIAL · `Receivers.counted`
- `A3-COMMON-009` · PARTIAL · `Receivers.transition_iff`
- `A3-COMMON-010` · PARTIAL · `Handoff.send_frame`
- `A3-COMMON-011` · PARTIAL · `Transaction.abort`
- `A3-COMMON-012` · PARTIAL · `Funding.first_refusal`
- `A3-COMMON-013` · REVIEWED · `RoundTrip.conditional_roundtrip`
- `A3-COMMON-014` · PARTIAL · `CausalContract.schedule_contract`
- `A3-COMMON-015` · PARTIAL · `Extents.joined_exact`
- `A3-COMMON-016` · PARTIAL · `BoundRows.admitted_execution_contract`
- `A3-COMMON-017` · PARTIAL · `Matches.scan_exact`
- `A3-COMMON-018` · REVIEWED · `Interfaces.separate`

**Evidence updates.** Use the head and run links on [#55](https://github.com/odango-chan/jiesheng-codec/issues/55) and [#56](https://github.com/odango-chan/jiesheng-codec/pull/56) for additions after the initial replay. At the next paired LaTeX revision cite the same revision, hypotheses, counterexamples, residuals and review status in both editions. Preserve the #38 baseline.

**Reuse boundary.** [NasReuse](../../../../formal/lean/NasReuse.lean) carries source blob IDs from [NAS #152](https://github.com/odango-chan/nas-codec/tree/e87ce8adf53550152b2f3858e69aecd599a373fd/formal/lean). Compare the [inventory](../inventories/LEAN-THEOREM-INVENTORY.md) and [assumptions](../inventories/THEOREM-ASSUMPTION-MATRIX.md). ScopeResolution contributes only single-frame lookup. Reject automatic outward search. Placement contributes checked widths and range ownership. GoBitLoop and GoByteMask use zero-based MSB offsets. `emit_exact` supplies physical bounds for the reused loop. These are mathematical operations on lists, naturals and octets. No Go behavior defines a V1 rule. The old one/two-octet restriction does not justify arbitrary units. No Rust, NAS profile, Editions or delivery claim follows. A missing result here collapses errors to absence and proves no diagnostic order.

<a id="assurance-map"></a>
## A0–A8 · Current propositions / 当前命题

Under [#35](../reviews/PROOF-OUTLINE-2026-12-30.md), each row is one quantified claim. Apply it to **every** attached case with its original guards, direction, parameters, observations, negatives and witnesses. A merge takes their conjunction. A split assigns each projection to its own row, retaining joint compatibility at the original use. Search either column of the source index for the inverse. Keep retired IDs reserved. Section labels A0–A8 refer to the plan, numeric semantic clauses to Contracts. #33 evidence is pinned to [8cccdf15](https://github.com/odango-chan/jiesheng-codec/tree/8cccdf15a1159e325c7fb92e7a7857140006b9cb/docs). NAS §§6.1–6.2 refer to the [mapping](../../profiles/nas/nas-schema-mapping.md).

按[定稿](../../../archive/zh-CN/verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md)逐命题编号。每行全称量化到下表关联的**每个**来源用例，沿用原前提、方向、参数、观察、反例和见证。合并取合取，拆分按列示性质分担，并在原使用点核验联合相容性。按主号反查全部来源，停用号不复用。A0–A8 指方案，数学节号指合同。NAS §§6.1–6.2 见[映射](../../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/validation/nas/nas-schema-mapping.zh-CN.md)。

**Status by row / 逐行状态** · A0 HUMAN evidence only. A1–A6 whole-layer acceptance OPEN; the individual A2/A3 rows are tracked separately (currently 4 REVIEWED, 18 PARTIAL). A7–A8 DEFERRED. NAS 008–010 at A4 and candidate rewrites remain UNDECIDED. Restricted basis separation is conditional, outside the freeze criterion. Every historical result keeps its original status **only in its original scope**. For reuse prove the premise and observation bridge, including version, options, trust, resource model and failure domain. No automatic transfer. Dependencies are direct lemma inputs, with applicable use-site premises inherited from the source. The aggregate NAS row also needs every adopted candidate and any additional in-scope use.

A0 仅人工记录。A1–A6 的层级验收仍待证；A2/A3 各行状态分别列为当前 3 项 REVIEWED、19 项 PARTIAL；A7–A8 后置。A4 的 NAS 008–010 和候选改写仍待裁决。限定接口下的区分性不作冻结门槛。历史状态只在原范围有效。复用须证明前提与观察对应，含版本、选项、信任、资源模型及失败域。下表列直接引理依赖，另继承原使用点前提。NAS 汇总还须包含所有采用的候选及其他范围内位置。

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
