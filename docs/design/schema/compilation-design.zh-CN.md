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
- 显式协议 Profile 和合同版本。

除非协议合同明确规定，否则 Protobuf 字段编号不是协议位偏移或 IE 标识。Protobuf 序列化也不是 NAS/PFCP 线缆编码。

前端必须保留字段身份/路径、标量/消息/枚举类型、数值约束、显式存在性、可选性、重复基数、oneof 成员关系、有意义的声明/布局顺序、自定义选项和来源信息（源文件、消息、字段、规则 ID、合同版本、协议条款）。

如果 Descriptor API 无法无损读取必要的自定义选项，Load 必须失败，或扩展前端能力。不得静默忽略。

## 入口闭包与区域敏感 Lowering（N 候选）

先建立类型化使用位置图，再生成 CoreSyntax IR。根入口是具有合法入口合同的可达使用位置；列表元素、选择的子结构、顶层 IE 不可互换。计算有限闭包。保留独立子区域与返回游标。载体歧义、未解析引用、可无限消费同级后续字段或无进度重复，在 Load 阶段拒绝。生成子计划可以共享，但使用位置参数及失败溯源必须区分。

规范化有效调用边，而不是检查子 Plan ID 是否存在。仅当长度目标、单位、区域和后继唯一时推导长度绑定。固定宽度字节属于有界消费。对列表包装计算局部计数与区域；外层 IE 的额度不是每个元素的额度。合法空列表不得产生虚构元素。

N 实验从类型和使用位置事实生成 218 个计划、932 个步骤，对应全部旧 205 个计划、905 个步骤，新增 13 个包装或入口。选择性折叠包装只用于参考引擎对照，不是语言要求。接收上限、分方向政策、精确诊断与资源行为尚未通过准入。参见[NAS 证据](../../validation/nas/nas-schema-mapping.zh-CN.md#m-n-audit)。

## 单一权威推导（O 候选）

生成计划前解析类型化字段绑定。若字节使用位置具有唯一且独立建立的定长八位组委托边界，则生成的精确消费量等于该委托范围。准入需要边界信息时，缺失、冲突或单位不一致均应拒绝。不得读取历史布局作为边界依据。例如定长一八位组委托标识符与 SIZE(1) 不是两条独立事实。委托边界变更时，推导消费量随之变更。保留原始来源和规则溯源。

O 实验从候选补充输入移除重复 SIZE，通过类型化委托绑定重建生成的边界。先比较 N 和 O 的计划形状、发布入口及标签，再使用相同参考后端。它不代表剩余 23 条具有最小性，也不代表将物理位宽归入类型即可隐含其语义。参见[执行证据](../../validation/nas/nas-schema-mapping.zh-CN.md#n-o-audit)。
