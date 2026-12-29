# 文档导航

设计采用形式化方法；证明独立于设计；实际验证提供协议和测试证据。语义只定义一次。

| 模块 | 职责 | 当前入口 |
|---|---|---|
| 设计 | 语法、数学语义、合同、正反例 | [通用 Codec](design/generic-codec/README.zh-CN.md) |
| 形式化验证 | 证明义务、定理及证明证据 | [形式化验证](verification/formal/README.zh-CN.md) |
| 实际验证 | 协议映射、覆盖矩阵、测试 | [NAS](validation/nas/README.zh-CN.md) |
| 实验 | POC 与性能探索 | [POC](experiments/poc/README.md) |
| 图片 | 按模块集中管理 | [assets](assets/) |

当前优先证明 Schema 语义对 NAS 的表达充分性。暂不开展生产实现证明。设计正文迁移尚未完成；现有入口仍为权威来源。

