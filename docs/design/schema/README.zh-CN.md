# Schema 设计

**状态：** 进行中 · 提案中 · 尚未冻结。

本目录组织作者可见的 Schema Language，以及使用该语言的协议 Profile 实例。通用语义只有一个规范性权威；协议专属事实在独立 Profile 中实例化。

## 建议阅读顺序

1. [语言设计](language-design.zh-CN.md)：作者语法、Protobuf 表达和类型分层。
2. [类型体系](type-system.zh-CN.md)：八种核心抽象/值类型及候选合同。
3. [编码规则](encoding-rules.zh-CN.md)：Choice、Selector、集合、计数、长度、边界、条件和约束组合。
4. [语义合同](semantic-contracts.zh-CN.md)：类型化定义域、CoreSyntax、Plan 执行、Encode/Decode、拒绝和资源语义的规范性数学含义。
5. [编译与加载设计](compilation-design.zh-CN.md)：解析、静态检查、Descriptor 构造、Load 和错误归属。
6. [NAS Profile](nas-profile.zh-CN.md)：通用语言和语义在 NAS 协议中的专属实例化。
7. [Language—Rust—形式化对应关系](language-implementation-proof.md)：源描述到 Rust 的映射及其保证义务。

## 职责边界

- 语言、类型、编码和编译文档描述通用源合同及 Runtime 合同。可以引用少量协议示例，但不能把 NAS 专属规则写成通用引擎规则。
- 语义合同是通用数学语义的唯一规范性权威。其他文档只能引用、应用或实例化，不得另行定义。
- NAS Profile 负责 NAS 专属封装、Header、M/C/O、Selector、值类型、规范条款映射和 NAS 专属待决项。
- `docs/validation/nas/` 负责逐字段/逐规则机器可读审计和验证证据。
- `docs/verification/formal/` 负责证明方法及唯一的定理/追溯台账。

## 设计状态

所有文档仍为提案。迁移文档或 Descriptor fixture 通过，不代表设计冻结、Runtime 实现完成、证明完成，也不授权启动 Rust 生产实现。仍须完成整体设计接受并取得 Owner 明确授权。
