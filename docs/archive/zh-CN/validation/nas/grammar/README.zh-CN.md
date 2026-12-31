# NAS 语法源记录

本目录保留从 NAS Schema 提取的语法和 Registry 记录。这些文件是源分析输入，不是通用 Codec 语言的规范定义，也不代表 Runtime 已支持相应行为。

- [Options 与字段/枚举元数据](../../../../../engineering/profiles/nas/grammar/options.md)
- [Rule 记录](../../../../../engineering/profiles/nas/grammar/rules.md)
- [Layout Step 记录](../../../../../engineering/profiles/nas/grammar/steps.md)
- [引用记录](../../../../../engineering/profiles/nas/grammar/refs.md)

通用语法及其语义合同由[通用 Codec 总体设计](../../../design/generic-codec/grammar-coverage.zh-CN.md)负责。NAS 专属解释和映射由[NAS Schema 映射](../nas-schema-mapping.zh-CN.md)负责。

提取记录保留源快照和原始分析。不得通过直接修改这些文件来悄悄改变协议语义。任何修正都必须引用源 Schema 快照，并与 NAS 验证文档一起评审。
