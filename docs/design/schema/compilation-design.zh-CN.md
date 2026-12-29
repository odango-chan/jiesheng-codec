# 编译与加载设计

本篇整理 Schema 声明从源文件进入可执行描述的流程，涵盖解析、静态检查、Descriptor 构造、Load 与错误归属。本文是设计迁移稿，未冻结实现合同。


## 8. Placement 替代设计与审计边界

Placement 是旧 Schema 中描述非连续逻辑字段布局的机制，不是独立的协议值类型。候选语言优先使用显式线缆顺序、局部边界和条件组合。对象字段顺序与线缆顺序可以不同，但映射必须明确且唯一。

| 旧机制承担的职责 | 候选表达 |
|---|---|
| 固定字段位置 | Sequence 与明确位宽 |
| 变长块之后的尾字段 | Sequence、Length、Boundary |
| 按操作选择块结构 | Choice、Selector |
| 条件尾字段 | Wire Condition 与 Presence Requirement |
| 共享八位组 | 连续位字段及唯一消费规则 |

既有阶段审计记录了 10 条 Placement 规则、24 个 Segment、27 个目标字段。该盘点不等于全部替代已证明。必须逐条建立旧布局到新布局的映射，并保留尚未裁决的 QoS 尾字段及 Extended LADN 问题。

![Placement 替代结构](../../assets/protocols/nas/placement-replacement.zh-CN.svg)

```mermaid
flowchart LR
 A[Legacy Placement] --> B[Explicit wire sequence]
 B --> C[Bounded variable block]
 C --> D[Conditional trailer]
 D --> E[Exact local end]
 classDef wire fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class B,C,D,E wire
```

### 8.1 替代验收合同

对每个已支持的旧布局，比较独立协议依据、旧布局与新布局的字段映射、位序、长度、条件及错误边界。分别核对 Encode 的目标字节与 Decode 的目标字段；往返一致不足以证明正确。历史合成检查不是生产 Codec 测试。未完成的映射不得标为通过。

### 8.2 评审入口

七个主题已具备候选设计说明，但 Option 声明、可编译实例、全量表达能力审计及整体一致性评审尚未完成。暂不冻结语法，不删除旧 Placement 执行路径，不启动生产实现。参见 [NAS 映射台账](../../validation/nas/nas-schema-mapping.zh-CN.md) 和 [Issue #25](https://github.com/odango-chan/jiesheng-codec/issues/25)。

**第二部分：Descriptor、Load 与验收合同**

## 9. 源输入

初始源格式包括：
- 用于结构化消息和值定义的 Protobuf FileDescriptorSet；
- 用于线缆元数据的版本化类型化自定义选项；
- 用于识别消息和规则的协议注册表/Descriptor 元数据；
- 由源标识的协议、编码规则与合同版本。Load 据此确定支持的 Profile，调用方不另传参数。

除非协议合同明确规定，否则 Protobuf 字段编号不是协议位偏移或 IE 标识。Protobuf 序列化也不是 NAS/PFCP 线缆编码。

前端必须保留字段身份/路径、标量/消息/枚举类型、数值约束、显式存在性、可选性、重复基数、oneof 成员关系、有意义的声明/布局顺序、自定义选项和来源信息（源文件、消息、字段、规则 ID、合同版本、协议条款）。

如果 Descriptor API 无法无损读取必要的自定义选项，Load 必须失败，或扩展前端能力。不得静默忽略。

### 9.1 RV-07 · 准入与证据

依据[源合同](../generic-codec/schema-contract.zh-CN.md) §10–19 和 [Load 语义](semantic-contracts.zh-CN.md) §2。在每个引用点记录以下判定。

| 输入 | IR | ProfilePlan 或拒绝 |
|---|---|---|
| 带版本的选项字节、扩展号、声明类型及字段路径 | 保留类型化负载、原始身份和来源。先分类再取舍。 | **LD-X** 未能分类的必需元数据须拒绝。反射丢失扩展时保留无损原始视图或拒绝该前端。 |
| 位宽、顺序、长度单位、字段和选择器 | 解析类型化表达式、区域原点、掩码和消费身份。 | **LD-B** 绑定经检查的槽。键歧义、范围依赖循环、所有权未决均拒绝。 |
| 分方向的规则与引用 | 分离元数据、布局条件及退出断言。词法绑定重复索引。 | **LD-F** 后置条件在布局决策时不可用则拒绝。纯断言仅在全部读取可用后调度。 |
| 入口引用与共享定义 | 从声明的根按两个方向计算可达图。 | **LD-D** 共享不可变逻辑，保留引用点绑定。递归引用或必需后代不支持时拒绝。 |

诊断时按路径分类，不能暗中缩小加载范围。必需路径不完整时拒绝所请求的 Profile。更小范围需要显式版本化声明，并证明排除的路径不会被当作支持分支选中。不得为加载成功而丢弃可选分支。

**LD-P。** 对已知扩展，在同一描述符身份下比较原始字节、类型化解释、IR 来源与绑定节点。分别交换相互独立的声明和具有顺序语义的字段。只要求前者观察等价。此处尚无解析器执行结论。
