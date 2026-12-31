# 协议与 Runtime 验证

**状态：** 验证计划 · 各目标的证据成熟度分别记录。

本目录记录如何使用具体协议实例和 Runtime 行为检查通用设计。本目录不定义通用 Codec 语义，也不负责形式化证明框架。

| 目标 | 范围 | 当前位置/状态 |
|---|---|---|
| NAS | 固定 Schema 映射、外框事实、规则就绪状态和协议符合性证据 | [nas/](nas/README.zh-CN.md) |
| NEWNAS | 独立 Schema 合同、Lowering 和符合性检查 | [newnas/](newnas/README.zh-CN.md) · 固定快照与 v0.5 RC1 候选分开验证，已按单消息结构验收 |
| PFCP | 独立的第二协议清单及通用能力复用/差异分析 | [pfcp/](../engineering/profiles/pfcp/README.zh-CN.md) · [#8 限定范围已验收](../engineering/profiles/pfcp/pfcp-schema-mapping.zh-CN.md#exit-review) |
| NGAP | ASN.1 与 PER 架构挑战，未接入协议 | [#46 架构评估提案](../engineering/profiles/ngap/architecture-assessment.zh-CN.md) |
| Runtime | 获准实施后开展 Rust Runtime 测试、资源行为和性能验证 | [runtime/](../engineering/validation/runtime/README.zh-CN.md) · 当前没有生产 Runtime |

<a id="phase3-review"></a>

## 第三阶段 · 最终退出评审

[Issue #7](https://github.com/odango-chan/jiesheng-codec/issues/7) · [#39](https://github.com/odango-chan/jiesheng-codec/pull/39) · [dev a3561bf5](https://github.com/odango-chan/jiesheng-codec/commit/a3561bf5e01bfa77fcb71779a4722d547c0aeb0c) · **限定范围已验收，#7 已关闭。** 下列五项按 NAS、NEWNAS 支持清单通过。各清单保留合入时的评审建议。本次确认不包含完整协议符合性、#10 独立评审或整体定稿。

| #7 原标准 | 判断 | 依据和剩余动作 |
|---|---|---|
| 1 · 线缆项双向追踪 | 限定范围满足 | [NAS](nas/nas-schema-mapping.zh-CN.md#phase3-exit) 1,930 个字段、5,955 条路径、833 条规则。[NEWNAS](newnas/newnas-schema-mapping.zh-CN.md#phase3-exit) 28 个字段、70 条路径、8 条专属规则。合计 6,025 条声明路径。488 条导入记录仅保留身份。 |
| 2 · 未知选项 | 受限满足 | 两个独立版本均有[原始区间与 Python 拒绝证据](nas/nas-schema-mapping.zh-CN.md#atomic-snapshot)。未分类选项拒绝。禁止跨版本借用扩展定义。 |
| 3 · 真实正反例 | 代表性见证满足 | [ABBA、QoS](nas/nas-schema-mapping.zh-CN.md#phase3-witness) 和 [AP](newnas/newnas-schema-mapping.zh-CN.md#phase3-witness) 已见证共享、条件、重复、嵌套、长度、计数与委托边界。[P03](nas/nas-schema-mapping.zh-CN.md#phase3-exit) 补齐 Placement 锚点和失败位置。 |
| 4 · 未决项责任与证据 | 满足跟踪要求 | 两份实例评审区分协议、编译、委托及集成责任，列明限制、所需证据和状态。外部验收保留原状态。 |
| 5 · 矩阵、缺口与来源 | 满足交付要求 | 保留[固定输入摘要](../../../../experiments/poc/phase3/pins.json)、两份映射及缺口表。#39 按提交关联源区间、候选摘要和计划工件。原始缺陷与候选修正分列。 |

**复核路径。** 按[检查程序](../../../../experiments/poc/phase3/support_scope.py)读取同一次 Actions 构建的 `phase3-NAS-RC1` 或 `phase3-NEWNAS`，在 `scope-review.json` 查 `support`。先校验固定输入和候选摘要。两者服务于不同阶段。

1. 从独立条文进入 `obligations` 的收发处置及字段。NAS 另以 `origins` 关联 669 个原表坐标及仅接收的 #100，以 `rule_origins` 反查 2,148 对既有关系。NEWNAS 逐项保留 OI 的原始状态。
2. 以 `fields` 的宿主及字段名匹配固定文件、PB 号与扩展号，回到 `phase3-NAS` 或 `phase3-NEWNAS` 的 `source-spans.json`。对照候选展开事实与 `declaration-plan.json` 中的 IR、节点、组、分支和参数索引。规则按 `rule_index` 查同版计划。不得跨提交复用索引。
3. 从计划入口沿调用边反查全部字段路径。嵌套字段继承消息位置或独立入口。声明图无孤项，范围内无缺失回指。两套各拒绝错参数、丢失义务回指和错委托三项变异。路径数、条文数、运行次数分开计算。结构图不证明动态可达性，旧清单与新清单相等也不能排除二者共同遗漏的协议要求。

**评审边界。** 本次以 M–U1、#28 和 #39 已审条文及反例为独立依据，仅补关联差集。未把真实执行、委托语义或跨消息过程算作通过。后续只在版本、绑定、支持范围改变或出现反例时复核受影响项。

**设计定稿前。** #7 核对 A5 准入及 A6 两步保持的设计和代表性见证。守卫可用性、边界、错误次序、恢复、计费及失败原子性必须有确定合同。[NAS](nas/nas-schema-mapping.zh-CN.md#guarded-review) 与 [NEWNAS](newnas/newnas-schema-mapping.zh-CN.md#guarded-review) 的 18,075 条结构轨迹和 192,264 个拒付阈值仅支持相应投影。#7 验收后已启动 #8 PFCP。[#10](https://github.com/odango-chan/jiesheng-codec/issues/10) 分开裁决语言冻结和工程准备度。语言独立评审无需等待 #9 全部完成。#10 还须审阅 [#46](https://github.com/odango-chan/jiesheng-codec/issues/46) 的 NGAP 架构评估。语言冻结需独立 ACCEPT 和 Owner 明确接受，生产实施另需授权。

**后续验收。** 实现阶段验证选定解析器、实际编译和执行、任意重数和嵌套下的恢复、重读、委托预留与核账、诊断、首错及所有预算前缀。按 #31 跟踪 A7 Rust 与 A8 Python。互通阶段验证对端、外部值域和过程。若证据改变已声明的可接受字节或结果，回到受影响的 A4–A6，不能沿用原结论。

## 职责边界

- 协议输入快照放在 `examples/`。
- 协议专属验证计划、矩阵、报告和结果放在本目录。已迁入的 NAS 清单和语法记录分别位于 `docs/validation/nas/inventory/` 和 `docs/validation/nas/grammar/`。
- 通用构造器语义放在 `docs/design/generic-codec/`。
- 数学证明目标和项目自产证明证据统一放在 `docs/verification/formal/`，包括定理清单、追溯台账、评审和设计历史。NAS 专有清单与语法映射属于 `docs/validation/nas/` 下的验证输入。

Schema 结构检查、Runtime 测试和形式化证明是不同类型的证据，不能相互替代。
