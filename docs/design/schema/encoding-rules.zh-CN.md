# 编码规则

本篇定义协议无关的 Selector、计数、长度、边界与条件合同。抽象类型见[类型体系](type-system.zh-CN.md)，数学含义由[语义合同](semantic-contracts.zh-CN.md)负责。协议专属示例和来源映射统一放在[NAS Profile](nas-profile.zh-CN.md)。原章节编号暂保留。

## 5. Choice 与 Selector

Choice 表示互斥的值结构。Selector 表示线上选择分支的依据。二者独立定义。标准 Protobuf oneof 表达对象互斥关系，但不会自动生成线上 Selector。

协议 Profile 可以根据有界值中的 Discriminator 选择 Choice 分支。Discriminator 来源、位范围、分支映射、未知值策略和消费所有权均由 Profile 定义；一个实例见[NAS Profile](nas-profile.zh-CN.md)。

```proto
message ChoiceValue {
  oneof value {
    BranchA branch_a = 1;
    BranchB branch_b = 2;
  }
}
```

```mermaid
flowchart TD
  A["Bounded Mobile Identity V"] --> B["Inspect low 3 bits of first octet"]
  B --> C{"Identity type"}
  C -->|1| D["SUCI"]
  C -->|2| E["5G-GUTI"]
  C -->|3| F["IMEI"]
  C -->|Other| G["Profile-defined handling"]
  D --> H["Check branch boundary"]
  E --> H
  F --> H
  classDef val fill:#d1fae5,stroke:#0d9488,color:#064e3b
  class D,E,F val
```

| 合同 | 要求 |
|---|---|
| Selector | 局部起始八位组低三位；不越过父边界 |
| Decode | 安全预读选择值；仅执行选定分支 |
| Encode | 从 oneof 分支确定选择值；与分支内部字段一致 |
| 共享八位组 | 预读不消费；由分支布局唯一消费 |
| 未知类型 | 由协议 Profile 明确处理；不得猜测结构 |
| 边界 | 分支不得越过父区域；按声明检查剩余字节 |

上述 oneof 只展示标准 Protobuf 对象结构。Selector 的类型化 Option 拼写尚未冻结，不能把字段编号 1/2/3 当作线上选择值。缺失首字节、选择值与对象分支冲突、分支越界均为候选负例。尚未执行编译或测试。

## 6. SequenceOf、Count、Length 与 Boundary

SequenceOf 表达同类型元素的有序集合。Count 限制元素数量，Length 限制编码长度，Boundary 限制可访问区域。数量和字节数不能互相替代。Protobuf repeated 仅表达对象集合，不自动生成线上计数或长度。

在嵌套重复结构中，外层边界限定列表，每个元素还可以有局部长度。选择值或操作字段可能影响元素布局和尾字段适用性。具体 Profile 必须分别定义嵌套关系和每个边界。

```mermaid
flowchart TD
 A["Parent boundary"] --> B["Repeat elements until parent end"]
 B --> C["Element identifier"]
 C --> D["Element length"]
 D --> E["Bounded rule body"]
 E --> F["Element header and count"]
 F --> G["Selected child layout"]
 G --> H["Conditional trailer"]
 H --> I["Check exact rule end"]
 I --> B
 classDef bound fill:#d1fae5,stroke:#0d9488,color:#064e3b
 class A,E,I bound
```

```proto
message BoundedCollection {
  repeated Element elements = 1;
}
message Element {
  uint32 identifier = 1;
  ElementBody body = 2;
}
message ElementBody {
  uint32 discriminator = 1;
  repeated Child children = 2;
  optional uint32 trailer = 3;
}
```

示例只表达候选对象结构。Profile 必须提供元素长度来源、计数位宽和单位、Discriminator 布局、尾字段策略和准确区域，不能自行推断这些协议专属参数。不得将此片段直接用于编解码。

| 合同 | 要求 |
|---|---|
| 外层重复 | 每条规则严格前进；在 IE 终点停止 |
| Rule length | 两字节长度限定规则体，不包含规则 ID 和长度字段 |
| Filter Count | 四位计数；按操作码解释元素形状及合法数量 |
| 尾部 | 按操作和局部边界确定，不扫描猜测 |
| Encode | 派生计数和长度必须可表示，并与对象一致 |
| Decode | 子区域不得越界；精确消费或按明确协议规则处理剩余 |

负例：规则长度超过父区域、计数要求的元素不足、重复不前进、派生长度溢出。协议专属尾字段案例由 Profile 决定，且必须有规范来源依据。未执行测试。

## 7. Condition 与 Constraint

Condition 决定已声明的条件关系。Constraint 限定允许的值、长度、数量或字段关系。只有线缆布局条件可以决定是否执行字段布局。M/C/O 是协议分类，不等同于谓词。

| 规则 | 合同 |
|---|---|
| Wire Condition | 读取目标之前确定条件；依赖必须可用 |
| Presence Requirement | 明确必要、禁止或等价关系 |
| Constraint | 检查值域及关系，不隐式移动游标 |
| Semantic-only | 保留过程适用性元数据，不引入外部 Context |

在协议专属地址结构中，标志位可以控制一个有界地址字段是否存在。Profile 必须独立规定地址宽度和方向限制；SI6LLA 审计实例见[NAS Profile](nas-profile.zh-CN.md)。

```mermaid
flowchart TD
 A[Read declared condition input] --> B{Predicate}
 B -->|true| C[Read bounded optional field]
 B -->|false| D[No field in this branch]
 C --> E[Check Profile constraints]
 D --> E
```

通用条件合同区分线缆存在性、协议必带要求和高层适用性。具体 Profile 必须定义谓词依据、作用域、可用事实和分支布局。条件为真时要求携带，不代表条件为假时禁止携带。未知不能当作假。重复实例具有独立作用域。尚未执行编译或测试。
