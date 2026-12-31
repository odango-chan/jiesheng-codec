# NEWNAS 验证

**状态：** [独立实例映射](newnas-schema-mapping.zh-CN.md)负责输入修复、描述符见证和未决项。固定输入和 [v0.5 修订候选](newnas-schema-mapping.zh-CN.md#candidate-v05)分别编译。

[A4 逐项裁决](newnas-schema-mapping.zh-CN.md#a4-acceptance) · [跨消息覆盖](newnas-schema-mapping.zh-CN.md#fragment-coverage) · 受限结构检查通过。重组协议验收 BLOCKED，真实端到端 NOT_RUN。

NEWNAS 是第二套 Schema 实例，用于检查不同的 NAS 家族描述合同能否进入同一套协议无关 CoreSyntax，而不要求通用核心增加 NEWNAS 专属分支。

## 固定输入

使用本地快照 [examples/NEWNAS](../../../../../tests/fixtures/upstream/NEWNAS/README.md)。来源和文件清单记录在 [examples/README.md](../../../../../tests/fixtures/upstream/README.md)。

NEWNAS Schema、Options、公共类型和 Registry 必须作为独立 SourceContract 加载，不得与 NAS Schema 2.4.0 / Registry v8 混用。

## 计划检查项

1. 检查 Descriptor 和自定义选项解析，包括未知选项保留。
2. 校验 NEWNAS 自身的 SourceContract 和 Registry 引用。
3. 将固定 Schema 转换为 CoreSyntax IR，不引入协议专属核心分支。
4. 实例化 ProfilePlan，检查消息/IE 分发和共享子计划。
5. 分别记录源描述正确性与处理方式。
6. 记录所有不支持项、通用能力缺口、规范化行为和委托边界。

本验证用于检查 Schema Language 和 Lowering 的通用性。它不替代 NAS 验证、PFCP 验证或通用形式化证明。
