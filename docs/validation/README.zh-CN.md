# 协议与 Runtime 验证

**状态：** 验证计划 · 各目标的证据成熟度分别记录。

本目录记录如何使用具体协议实例和 Runtime 行为检查通用设计。本目录不定义通用 Codec 语义，也不负责形式化证明框架。

| 目标 | 范围 | 当前位置/状态 |
|---|---|---|
| NAS | 固定 Schema 映射、外框事实、规则就绪状态和协议符合性证据 | [nas/](nas/README.zh-CN.md) |
| NEWNAS | 独立 Schema 合同、Lowering 和符合性检查 | [newnas/](newnas/README.zh-CN.md) · 已核对源示例，未验证符合性 |
| PFCP | 独立的第二协议清单及通用能力复用/差异分析 | [pfcp/](pfcp/README.zh-CN.md) · 已做规范边界对照，尚未固定 Schema |
| Runtime | 获准实施后开展 Rust Runtime 测试、资源行为和性能验证 | [runtime/](runtime/README.zh-CN.md) · 当前没有生产 Runtime |

## 职责边界

- 协议输入快照放在 `examples/`。
- 协议专属验证计划、矩阵、报告和结果放在本目录。
- 通用构造器语义放在 [Schema 语义合同](../design/schema/semantic-contracts.zh-CN.md)。
- 数学证明目标和项目自产证明证据统一放在 `docs/verification/formal/`，包括定理清单、追溯台账、评审和设计历史。

Schema 结构检查、Runtime 测试和形式化证明是不同类型的证据，不能相互替代。
