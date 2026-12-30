# ProfilePlan 编译与执行 v0.7
每节对应同号幻灯片。分段时间供试讲参考。

## 01  ProfilePlan 如何让两条 NAS 消息共用一个 EAP 子计划？

- 1 分钟　先看中间的两个消息入口。它们引用同一类 EAP 值，但一个在值前放入标签和两字节长度，另一个只放两字节长度。请先区分能共享的定义和必须保留的位置差异。
- 2 分钟　回到左侧。Load 是唯一公开加载入口。描述符前端保留类型化选项、字段身份和来源。合同校验后降级为 CoreSyntax IR，解析引用、绑定消息与区域，再做静态检查。源信息不足、必要构造不受支持或前缀有歧义时，返回带来源的 LoadError。不能在收到报文后试读另一种宽度。
- 2 分钟　中间展示同一个不可变计划的一部分。DispatchTable 指向各 MessageEntry，字段位置分别保留格式、区域、规则与来源。NodeTable 中只需要一份 EAP 值子计划。T 的结构约束为 4 至 1500 字节，具体 EAP 分支仍需单独检查。这里展示逻辑引用关系，不规定 Rust 物理内存布局。
- 2 分钟　沿右侧时序和下方字节带走 A 路。调用方传入共享计划 D、10 字节有界输入和预算。读取 7E 00 58 后定位 AuthenticationReject。读取 78 00 04，把子调用限制在 [6, 10)。04 01 00 04 是 Code 为 4、标识符为 1、含头总长为 4 的 EAP-Failure。只有所有检查都通过才发布结果。图中的计划和状态是进程内对象，箭头表示逻辑访问。各读写和分配前都要检查预算。
- 1 分钟　再看 Encode。它用新的 CallState，独立检查发送约束，按使用位置写入前缀，全部成功后再发布字节。下方 B 是四字节值区的封装尺寸对照，不表示可以把 EAP-Failure 原样发送到 AuthenticationResult。最后讨论若将游标放进共享计划，两次并发调用会如何互相影响。

设计提案  ·  通用架构 §3.1、语义合同 §2.1.2、Rust Runtime  ·  NAS 审计 T  ·  TS 24.501 §§8.2.5、8.2.3、9.11.2.2

[architecture.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/generic-codec/architecture.zh-CN.md)
[rust-runtime.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/generic-codec/rust-runtime.zh-CN.md)
[compilation-design.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/schema/compilation-design.zh-CN.md)
[semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/schema/semantic-contracts.zh-CN.md)
[s-t-endpoints.csv](https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/validation/nas/s-t-endpoints.csv)
[nas-schema-mapping.zh-CN.md#t-joint](https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/validation/nas/nas-schema-mapping.zh-CN.md#t-joint)
[protocol.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/protocol.tex)

版式　左侧编译流程，中部共享架构，右侧解码时序。下方用同一消息的字节坐标和封装尺寸检验三幅图。