# 协议与 Runtime 验证

**状态：** 验证计划 · 各目标的证据成熟度分别记录。

本目录记录如何使用具体协议实例和 Runtime 行为检查通用设计。本目录不定义通用 Codec 语义，也不负责形式化证明框架。

| 目标 | 范围 | 当前位置/状态 |
|---|---|---|
| NAS | 固定 Schema 映射、外框事实、规则就绪状态和协议符合性证据 | [nas/](nas/README.zh-CN.md) |
| NEWNAS | 独立 Schema 合同、Lowering 和符合性检查 | [newnas/](newnas/README.zh-CN.md) · 固定快照与 v0.5 RC1 候选分开验证，实例验收待定 |
| PFCP | 独立的第二协议清单及通用能力复用/差异分析 | [pfcp/](pfcp/README.zh-CN.md) · 尚未开始 |
| Runtime | 获准实施后开展 Rust Runtime 测试、资源行为和性能验证 | [runtime/](runtime/README.zh-CN.md) · 当前没有生产 Runtime |

<a id="phase3-review"></a>

## 第三阶段 · 退出条件评审

[Issue #7](https://github.com/odango-chan/jiesheng-codec/issues/7) · [Draft #39](https://github.com/odango-chan/jiesheng-codec/pull/39) · **暂不退出。** 按原五项标准自评，四项在所列范围内满足，第 1 项部分满足。受限范围仍待批准。本表归纳证据，不代替协议方裁决或 #10 独立评审。

| #7 原标准 | 判断 | 依据和剩余动作 |
|---|---|---|
| 1 · 线缆项双向追踪 | 部分满足 | [NAS](nas/nas-schema-mapping.zh-CN.md#phase3-exit) 与 [NEWNAS](newnas/newnas-schema-mapping.zh-CN.md#phase3-exit) 共 6,025 条声明路径已反查。[P07 与两条退出检查](nas/nas-schema-mapping.zh-CN.md#p07-exit)已核对。协议方仍须确认范围。映射评审方从独立要求补齐表外和方向差异，逐项连到准入或拒绝点，反查无未分类孤项。 |
| 2 · 未知选项 | 受限满足 | 两个独立版本均有[原始区间与 Python 拒绝证据](nas/nas-schema-mapping.zh-CN.md#atomic-snapshot)。未分类选项拒绝。禁止跨版本借用扩展定义。 |
| 3 · 真实正反例 | 代表性见证满足 | [ABBA、QoS](nas/nas-schema-mapping.zh-CN.md#phase3-witness) 和 [AP](newnas/newnas-schema-mapping.zh-CN.md#phase3-witness) 已见证共享、条件、重复、嵌套、长度、计数与委托边界。[P03](nas/nas-schema-mapping.zh-CN.md#phase3-exit) 补齐 Placement 锚点和失败位置。 |
| 4 · 未决项责任与证据 | 满足跟踪要求 | 两份实例评审区分协议、编译、委托及集成责任，列明限制、所需证据和状态。记录责任不解除第 1 项阻塞。 |
| 5 · 矩阵、缺口与来源 | 满足交付要求 | 保留[固定输入摘要](../../experiments/poc/phase3/pins.json)、两份映射及缺口表。#39 按提交关联源区间、候选摘要和计划工件。原始缺陷与候选修正分列。 |

**#7 复审。** 先定范围，再补第 1 项差集。沿用 M–U1 和 #28 的原编号、条款、样本和反例。对每个变化或未闭合项，按版本、方向和使用位置串联要求、源、SourceContract、CoreSyntax IR 与 ProfilePlan，反查节点、边和绑定。派生项列依据，委托列交接合同，排除项列条款、影响、拒绝阶段和反例。区分源正确性与处理方式。未确定线缆行为、无依据的收窄或未分类遗漏均阻塞。仅在输入、规则或解释变化时重开受影响的已审项。

**设计定稿前。** #7 核对 A5 准入及 A6 两步保持的设计和代表性见证。守卫可用性、边界、错误次序、恢复、计费及失败原子性必须有确定合同。[NAS](nas/nas-schema-mapping.zh-CN.md#guarded-review) 与 [NEWNAS](newnas/newnas-schema-mapping.zh-CN.md#guarded-review) 的 18,075 条结构轨迹和 192,264 个拒付阈值仅支持相应投影。#7 验收后才启动 #8 PFCP。整体定稿还需 #9 工程合同、#10 独立评审和 Owner 明确确认。#9 提前授权仅覆盖架构、Value Model 和 #43 输出数据模型设计。实施另需 Owner 授权。

**后续验收。** 实现阶段验证选定解析器、实际编译和执行、任意重数和嵌套下的恢复、重读、委托预留与核账、诊断、首错及所有预算前缀。按 #31 跟踪 A7 Rust 与 A8 Python。互通阶段验证对端、外部值域和过程。若证据改变已声明的可接受字节或结果，回到受影响的 A4–A6，不能沿用原结论。

## 职责边界

- 协议输入快照放在 `examples/`。
- 协议专属验证计划、矩阵、报告和结果放在本目录。
- 通用构造器语义放在 `docs/design/generic-codec/`。
- 数学证明目标和项目自产证明证据统一放在 `docs/verification/formal/`，包括定理清单、追溯台账、评审和设计历史。

Schema 结构检查、Runtime 测试和形式化证明是不同类型的证据，不能相互替代。
