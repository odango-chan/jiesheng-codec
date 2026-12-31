# 结绳技术系列 · Jiesheng technical editions

这里按读者的问题组织出版物。中英文各自成册，共用图源和事实依据。下表链接到写作任务或在审稿件。正式版本将列出对应的源码、PDF、适用范围和技术基线。

Each released edition will include complete Chinese and English LaTeX sources. Links below identify assignments and review drafts. Accepted editions will list their PDFs, sources, scope and technical revisions.

| 读者问题 · Reader question | 任务 · Assignment | 技术依据 · Evidence |
|---|---|---|
| 如何编写 Schema？ · Author a message | [#40 编写指南 · Author guide](https://github.com/odango-chan/jiesheng-codec/issues/40) | Language and accepted NAS example scope. Include complete wire, value and declaration traces. |
| 为什么选择这些语言构造？ · Explain the language | [#41 语言设计与推导 · Language rationale](https://github.com/odango-chan/jiesheng-codec/issues/41) · [Draft edition](language-design/README.md) | [Decision records](../engineering/decisions/README.md), NAS studies, PFCP and NGAP limits. Reconstruct alternatives and counterexamples. |
| 每个字段如何对应协议？ · Audit a field | [#42 NAS 逐字段对照 · NAS correspondence](https://github.com/odango-chan/jiesheng-codec/issues/42) | Extract requirements independently. Then compare to the accepted NAS scope and preserve discrepancies. |
| 正确性如何论证？ · Establish correctness | [#37 验证方法 · Verification method](https://github.com/odango-chan/jiesheng-codec/issues/37) · [#38 在审 · Draft](https://github.com/odango-chan/jiesheng-codec/pull/38) | Keep the draft build root on #38. Recheck the [fifth revision and its technical baseline](../archive/9db1eaff/README.md#issue-37-and-the-fifth-revision) after DSH commits. |
| 引擎为何采用这一实现？ · Explain runtime choices | 引擎设计 · Runtime design, planned | [Storage example](../engineering/decisions/profileplan.md) and the accepted successor of [#44](https://github.com/odango-chan/jiesheng-codec/pull/44) when available. |
| 如何从 Python 调用？ · Use the Python API | Python 使用指南 · Python guide, planned | Approved API, generated classes, packaged artifacts and verified platform matrix. |

[出版与审阅要求 · Editorial instructions](AGENTS.md) · [工程依据 · Engineering register](../engineering/README.md)

Each assignment retains its own start conditions. A catalogue entry does not start writing or approve a release.
