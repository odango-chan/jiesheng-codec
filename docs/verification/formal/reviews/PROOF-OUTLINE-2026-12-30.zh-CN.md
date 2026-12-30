# 结绳 Codec 的正确性如何证明？

**简版 · 方法待评审**　[English](PROOF-OUTLINE-2026-12-30.md) · [项目架构](../../../design/repository/repository-architecture.zh-CN.md) · [详细方案 #33](https://github.com/odango-chan/jiesheng-codec/blob/b6dae024b615f23ed3bcf33e2706a140f5c7f634/docs/verification/formal/formal-verification.zh-CN.md#assurance-layers)

**目标。** 对每个承诺支持的协议版本、编码规则和平台，用户安装 Python 包后，调用 `load` 能加载合法且受支持的 Schema 或按约定拒绝错误输入。预算充足时，`decode` 和 `encode` 应分别满足接收与发送要求。异常和预算耗尽也须按合同处理。

## 同一套引擎，如何覆盖不同协议？

从各协议的标准出发，在已有映射上核对来源、遗漏及排除项。用实际 Schema 表达要求，按 [Semantic Contracts](../../../design/schema/semantic-contracts.zh-CN.md) 解释其含义。先证明基本构造的性质，再按 [CoreSyntax](../../../design/generic-codec/grammar-coverage.zh-CN.md) 结构归纳，证明满足前提的组合仍保持这些性质。

| 协议 | 用什么问题检验通用规则 |
|---|---|
| NAS · 首先验证 | LV-E 的长度只计值时，能否恰好停在下一个字段前？ |
| PFCP · 后续验证 | 分组 IE 内的重复子项能否在父边界内结束，并把游标交还给同级项？ |
| NGAP · 后续验证 | 对选定的 PER 编码规则，能否根据标识选择开放类型，并正确处理对齐与边界？ |

逐处核对组合前提，检查所有要求能否在同一份 Schema 中同时成立。若成立，就既验证了这份 Schema 符合协议，也给出了语言能表达这些要求的见证（A0–A2）。**通用定理可以在前提相同时复用。每个协议的覆盖范围和符合性都要独立核对。** 新编码规则引入的行为须补证。表中是验证问题，尚无跨协议通过结论。

## 如何把结论带到用户手中？

| 架构边界 | 需要建立的联系 |
|---|---|
| 加载与编译合同（A3） | 从自描述 SchemaSource 到 CoreSyntax IR、ProfilePlan，逐步保持语义及必要元数据。 |
| Rust Core 实现（A4） | 指定版本的加载和执行代码遵守合同，核对值、字节、消费边界、错误和资源行为。 |
| Python 公共 API ↔ 私有 PyO3 绑定 ↔ Rust Core（A5） | 双向转换保留值、存在性、分支及错误含义。在各目标平台核对 wheel 的构建来源，安装后从公共 API 验证。 |

例如，若调用方省略长度时应自动推导，显式传零时应校验，而绑定把两者都转成零，Rust 即使完全正确也无法恢复这个区别。交付结论只能覆盖各环节证据一致的范围。

**评审问题**　 从协议要求到已安装的 Python 包，哪一步还缺少推导依据？
