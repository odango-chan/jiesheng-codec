# 英文术语与图文对应

| 中文标签 | English term | 总览中的位置 / 用法 |
|---|---|---|
| 规范表 | Specification table | 左侧第一行；TS 24.501 V19.6.2 表 8.2.1.1.1 |
| Schema 声明 | Schema declaration | 左侧第二行；字段种类、选项、使用位置 |
| 结构值 | Structured value | 左侧第三行；ngKSI、ABBA、RAND、缺席 |
| 线上字节 | Wire bytes | 左侧第四行；7 字节基线和 24 字节带 RAND 报文 |
| 使用位置 | Use site | 同一类型的外框由出现位置决定 |
| 存在性 | Presence | 右侧 691 / 406 面板；PB 缺失与显式默认值的可分性 |
| 显式 / 隐式 | EXPLICIT / IMPLICIT | Edition 2023 缺省 EXPLICIT；406 个隐式例外 |
| 调用方义务 | Caller duty | 右侧结论；M/C/O、方向和输入合同 |
| 字段种类 | Field kind | Presence 决策路径的第一个对象 |
| 字段号 | Field number | Protobuf 成员身份，不是 NAS IEI（0x21、0x0C） |
| 长度与计数 | Length and count | ABBA L=2；RAND TV 无 L；QoS Rules 的计数与长度分开 |
| 选择器 | Selector | 身份 oneof、QoS 操作码等由字段/线别选择 |
| 派生值 | Derived value | 长度、计数和计算值；与调用方输入分开 |
| 外部委托 | Delegate / external delegation | Abba、RAND 等值体的外部域；只证明定界 |
| 合同推演 | Contract derivation | 7 字节 / 24 字节 NAS 候选的属性；不是 Runtime 实测 |
| 隔离验证 | Isolated verification | #54 的载体/生成类验证范围；不是生产验收 |
| 未验收 | Not accepted | 生产 Descriptor Reader、Runtime、跨平台 wheel、完整 IDE |
| 源码 / 结构 / 线缆 | Source / structure / wire | 全书三列判断；练习与调试入口 |
