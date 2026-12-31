# Runtime 验证

**状态：** 受项目阶段门禁阻断 · 当前不宣称存在生产 Rust Runtime。

本目录预留给 Owner 接受完整通用设计并明确授权实施之后的 Runtime 验证证据。

计划记录：
- Load 保真和拒绝测试；
- 独立 Encode / Decode 符合性用例；
- 边界、畸形输入和失败原子性测试；
- 资源记账、终止性和并发测试；
- 基于独立样例的差分检查（Go 只能作为补充证据，不能作为规范依据）；
- 语义等价的 NAS/PFCP 工作负载性能测量。

不要在此目录定义设计合同。Rust API 和所有权设计由 [Rust Runtime 设计](../../../design/generic-codec/rust-runtime.zh-CN.md)负责。形式化证明义务由[形式化验证框架](../../../verification/formal/README.zh-CN.md)负责。
