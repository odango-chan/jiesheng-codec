# 编译与加载设计

协议专属实例见[NAS Profile](nas-profile.zh-CN.md)；通用数学语义仍以[语义合同](semantic-contracts.zh-CN.md)为唯一权威。

本篇整理 Schema 声明从源文件进入可执行描述的流程，涵盖解析、静态检查、Descriptor 构造、Load 与错误归属。本文是设计迁移稿，未冻结实现合同。


## 8. Placement 替代设计与审计边界

通用编译流程解析版本化源声明，保留 Descriptor 身份和类型化 Option，检查引用及静态一致性，并将受支持的源构造转换为不可变 Plan。Plan 的数学含义由[语义合同](semantic-contracts.zh-CN.md)唯一负责。协议专属源映射由各自 Profile 负责，见[NAS Profile](nas-profile.zh-CN.md)。

| 通用源输入职责 | Load 要求 |
|---|---|
| 保留对象和字段身份 | 保留完整 Descriptor 路径及稳定源 ID |
| 保留类型化 Option 存在性 | 区分 Option 缺失与显式零值 |
| 解析引用 | 拒绝缺失、歧义和未声明支持的循环引用 |
| 规范化源声明 | 生成确定性且无损的中间表示 |
| 实例化受支持 Profile | 唯一解析兼容的版本化 Profile 合同 |
| 生成可执行计划 | 返回不可变 Plan 或带来源信息的类型化错误 |

协议专属布局迁移必须保留字段所有权、分支激活条件、执行次数、位掩码、局部边界、Cursor 效果、尾部策略以及独立 Encode/Decode 行为。NAS 专属 Placement 清单和待决项见[NAS Profile](nas-profile.zh-CN.md)，不属于通用编译规则。

```mermaid
flowchart LR
 A[Versioned source] --> B[Parse and Descriptor]
 B --> C[Static validation]
 C --> D[Typed source model]
 D --> E[Profile resolution]
 E --> F[Immutable plan]
```

### 8.1 Load 保持性合同

对每个受支持源项目，证明 Source→IR 和 IR→Plan 的转换都保留影响线缆格式的信息。分别将 Encode 和 Decode 解释与源合同对照；往返一致不足以证明正确。不支持的必要语义、未解析引用、分派歧义和矛盾边界必须返回类型化错误。Load 成功不代表 Runtime 正确或形式化证明完成。

### 8.2 Profile 专属证据

NAS 实例化及其未决 Placement 案例见[NAS Profile](nas-profile.zh-CN.md)和详细的[NAS 映射台账](../../validation/nas/nas-schema-mapping.zh-CN.md)。不得据此推断协议映射或全量表达能力审查已经完成。

**第二部分：Descriptor、Load 与验收合同**

## 9. 源输入

初始源格式包括：
- 用于结构化消息和值定义的 Protobuf FileDescriptorSet；
- 用于线缆元数据的版本化类型化自定义选项；
- 用于识别消息和规则的协议注册表/Descriptor 元数据；
- 显式协议 Profile 和合同版本。

除非协议合同明确规定，否则 Protobuf 字段编号不是协议位偏移或 IE 标识。Protobuf 序列化也不是 NAS/PFCP 线缆编码。

前端必须保留字段身份/路径、标量/消息/枚举类型、数值约束、显式存在性、可选性、重复基数、oneof 成员关系、有意义的声明/布局顺序、自定义选项和来源信息（源文件、消息、字段、规则 ID、合同版本、协议条款）。

如果 Descriptor API 无法无损读取必要的自定义选项，Load 必须失败，或扩展前端能力。不得静默忽略。
