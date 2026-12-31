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

## 第三阶段 · 统一评审

[Issue #7](https://github.com/odango-chan/jiesheng-codec/issues/7) · [Draft #39](https://github.com/odango-chan/jiesheng-codec/pull/39)。**仅提议冻结范围。** 保留固定输入、受限 A4 对照和有限 Python 证据。完整实例验收及阶段退出仍开放。沿用 M–U1 和 #28 原身份，发生变化时只复核受影响路径。

| 既有验收标准 | 状态及责任方 |
|---|---|
| 线缆项双向覆盖 | 部分完成。[NAS](nas/nas-schema-mapping.zh-CN.md#nas-acceptance) 和 [NEWNAS](newnas/newnas-schema-mapping.zh-CN.md#a4-acceptance) 评审方负责剩余独立要求与受限范围确认。 |
| 选项保留或拒绝 | 两套固定输入的选项核对及 [Python 原子拒绝](nas/nas-schema-mapping.zh-CN.md#atomic-snapshot)通过。生产解析器另验。 |
| 来源、IR 和计划见证 | [NAS](nas/nas-schema-mapping.zh-CN.md#guarded-review) 和 [NEWNAS](newnas/newnas-schema-mapping.zh-CN.md#guarded-review) 已核对声明 IR、守卫、结构计费和选定组合。完整可执行计划及全路径资源保持待证。 |
| 未决事项与证据责任方 | 协议方裁决冲突。委托和集成方补值域向量、对端抓包及重组证据。详见两份 A4 评审。 |
| 矩阵、缺口与来源 | 保留所链映射、[输入摘要](../../experiments/poc/phase3/pins.json)和每次运行的来源及计划工件。剩余遗漏按覆盖项跟进。 |

**本次退出评审。** [IPHC 与 ECS](nas/nas-schema-mapping.zh-CN.md#tail-acceptance) 已按收发方向分开裁决。#7 保持开放。完整准入与执行证据、受限协议范围确认及互通证据仍缺。

## 职责边界

- 协议输入快照放在 `examples/`。
- 协议专属验证计划、矩阵、报告和结果放在本目录。
- 通用构造器语义放在 `docs/design/generic-codec/`。
- 数学证明目标和项目自产证明证据统一放在 `docs/verification/formal/`，包括定理清单、追溯台账、评审和设计历史。

Schema 结构检查、Runtime 测试和形式化证明是不同类型的证据，不能相互替代。
