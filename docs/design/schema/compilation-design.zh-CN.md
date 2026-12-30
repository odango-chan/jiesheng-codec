# 编译与加载设计

[当前证明义务](../../verification/formal/traceability/TRACEABILITY.md#assurance-map) · A5-COMMON-001 · A5-COMMON-002 · A5-COMMON-003 · A5-COMMON-004 · A5-COMMON-005 · A6-COMMON-001 · A6-COMMON-002 · A6-COMMON-003 · A6-COMMON-004 · A6-COMMON-005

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
- 显式协议 Profile 和合同版本。

除非协议合同明确规定，否则 Protobuf 字段编号不是协议位偏移或 IE 标识。Protobuf 序列化也不是 NAS/PFCP 线缆编码。

前端必须保留字段身份/路径、标量/消息/枚举类型、数值约束、显式存在性、可选性、重复基数、oneof 成员关系、有意义的声明/布局顺序、自定义选项和来源信息（源文件、消息、字段、规则 ID、合同版本、协议条款）。

如果 Descriptor API 无法无损读取必要的自定义选项，Load 必须失败，或扩展前端能力。不得静默忽略。

按[源文件与工件的对应要求](semantic-contracts.zh-CN.md#artifact-bridge)区分生成前丢失与读取失败。两个源产生相同的合法工件时，加载器只能核验现有工件。对所有可检测的错误核验[拒绝及无发布](semantic-contracts.zh-CN.md#load-totality)。

<a id="choice-preservation"></a>
### 9.1 加载时保留选择

按[语义合同 §16.4](semantic-contracts.zh-CN.md#compilation-equivalence)逐步核验。A5 检查实际读取能否区分缺席、默认和显式选择。A6 追踪每个合法结果从源到 IR、从 IR 到计划及优化前后的对应，反向检查多出的结果。若计划预先算出首选编码，须分别给出原关系的表示依据和预计算等于指定策略的证据。只保存首选结果且无法恢复完整含义会丢失声明信息。

在相同绑定和预算下检查错误优先级、恢复和提交边界。若优化改变可观察的首次拒付动作，即使充足预算下字节相同也不得称为等价。实际执行的履约条件见[§16.3](semantic-contracts.zh-CN.md#execution-adequacy)。
