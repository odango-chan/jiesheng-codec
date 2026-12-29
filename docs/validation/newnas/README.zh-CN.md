# NEWNAS 验证

**RV-05/06/07 · 静态源见证。** 描述符及 Runtime 符合性待验证。

NEWNAS 是第二套 Schema 实例，用于检查不同的 NAS 家族描述合同能否进入同一套协议无关 CoreSyntax，而不要求通用核心增加 NEWNAS 专属分支。

## 固定输入

使用本地快照 [examples/NEWNAS](../../../examples/NEWNAS/README.md)。来源和文件清单记录在 [examples/README.md](../../../examples/README.md)。

NEWNAS Schema、Options、公共类型和 Registry 必须作为独立 SourceContract 加载，不得与 NAS Schema 2.4.0 / Registry v8 混用。

## 条目长度与分支身份

[独立 v6 注册表](../../../examples/NEWNAS/schema/nas_rules.proto)有 496 条规则声明，其中八条 ID 以 `R-NEWNAS-` 开头。[NewNasApContainer.entries](../../../examples/NEWNAS/schema/nas_newnas.proto) 使用 `R-NEWNAS-AP-CONTAINER-LAYOUT` 和 `R-NEWNAS-AP-CONTAINER-ENTRY-LAYOUT`。按 v0.5 §4.5、§5.1，将外层值映射为 C3 + C6，直到精确终点。每个 C8 条目将两字节类型作为 C4 的兄弟字段事实。两字节长度只限定正文。

**NN-P。** 类型 256 选择 `intent`，不再次读取。一个不透明载荷字节时，`R-NEWNAS-AP-CONTAINER-ENTRY-LENGTH` 给出 6 + 1 = 7。Encode 含前缀共 11 字节。Decode 返回一个带索引的条目，正文六个固定字节，余下一字节由 `R-NEWNAS-APPLICATION-PAYLOAD` 界定。**NN-X。** 长度 5 放不下固定正文。声明 7 而只有 6 时截断。oneof 冲突在 Encode 拒绝。混入 v8 选项或注册表在 Load 拒绝。空载荷、标志含义、字节序依据和上限待审。

## 计划检查项

1. 检查 Descriptor 和自定义选项解析，包括未知选项保留。
2. 校验 NEWNAS 自身的 SourceContract 和 Registry 引用。
3. 将固定 Schema 转换为 CoreSyntax IR，不引入协议专属核心分支。
4. 实例化 ProfilePlan，检查消息/IE 分发和共享子计划。
5. 分别记录源描述正确性与处理方式。
6. 记录所有不支持项、通用能力缺口、规范化行为和委托边界。

本验证用于检查 Schema Language 和 Lowering 的通用性。它不替代 NAS 验证、PFCP 验证或通用形式化证明。
