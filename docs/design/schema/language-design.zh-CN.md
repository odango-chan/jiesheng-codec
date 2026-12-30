# Language V1 RC1 · 编写 Schema

<a id="language-v1-convergence"></a>
**提案 · #6。** 用 proto3 写值结构，用类型化选项说明线上的位。字段号标识成员。声明顺序和分帧规则决定线上位置。一份闭合的描述符集描述一个 Profile。公开操作仍为 Load、Decode 和 Encode。

## 从一个字节开始

```protobuf
syntax = "proto3";
package sample;
import "core/options.proto";
option (codec.PROFILE) = { VERSION: "RC1" ROOT: ".sample.Header" };
message Header {
  option (codec.SEQUENCE) = true;
  uint32 kind = 9 [(codec.BITS) = 3, (codec.LAYOUT).GROUP_BITS = 8];
  uint32 flags = 2 [(codec.BITS) = 5];
}
```

5 写成 101，3 写成 00011，合起来是 A3。接收时整组取得一次，再分别取值。kind 放不下 8。把 flags 改成四位会留下空洞，Load 拒绝。备用位也要有字段，例如 VALUE 为 false、BITS 为 1 的 BOOLEAN。

接着看[类型表](type-system.zh-CN.md)、[编码规则](encoding-rules.zh-CN.md)和[准入步骤](compilation-design.zh-CN.md)。[选项目录](../generic-codec/fixtures/layered/core/options.proto)给出准确的参数类型、编号、重复性及互斥组。扩展号仅供设计验证。连同全部导入固定此版本。[完整报文](../generic-codec/fixtures/layered/packet.proto)用同一个导入根编译。

<a id="support-authoring"></a>
## 选项写在哪里

选项属于 codec 包。短名须由 protoc 解析到同一扩展。下文大写名称指描述符成员。即使 proto3 允许省略，语言要求的参数也必须给出。

| 宿主 | 扩展 → 类型 | 规则 |
|---|---|---|
| FileOptions | PROFILE → Profile | 闭包内恰有一处。VERSION 为 "RC1"，ROOT（绝对消息名）与 DISPATCH（入口 ChoiceOptions）二选一。SET 声明复用表。RESTRICTED 默认 false。 |
| MessageOptions | SEQUENCE → bool，CHECK → repeated Check | 顺序消息标 true。纯选择包装（仅一个真实组且无其他槽）可省 SEQUENCE，此时直接降为 C4。有标记则另有 C2 帧。CHECK 属于顺序消息，按声明次序执行。 |
| FieldOptions | BITS → uint32，BOOLEAN → BooleanOptions，INTEGER → IntegerOptions，BIT_STRING → BitStringOptions，OCTET_STRING → OctetStringOptions | 位宽及至多一种匹配的标量约束。bytes 必须选一种串。 |
| FieldOptions | SEQUENCE_OF → SequenceOfOptions，CASE → uint64 | 前者与 repeated 一一对应，后者只用于内联选择成员。 |
| FieldOptions | FRAME → Frame，WHEN → Guard，DERIVE → Derivation，LAYOUT → Layout，DELEGATE → string | 依次为局部边界、存在条件、值来源、物理布局、带版本的外部接口。 |
| OneofOptions | CHOICE → ChoiceOptions | 仅真实组必填。 |
| EnumOptions / EnumValueOptions | ENUMERATED → EnumeratedOptions / WIRE_VALUE → uint64 | 每个枚举一个策略，每个值一个码字。 |

包不提供默认规则。导入的消息与枚举保留本身约束。使用点可增加外框、守卫或列表界。约束取交集，不覆盖内部位宽。不按最后一次赋值裁决。结构标记为假、必需分支为空、重复赋值（含聚合与子项重复）、未知 Codec 选项、参数用错位置及同一事实多来源均拒绝。标识符与引用不得为空。END、REST、REMAINING_BITS 选择分支时只能给 true。未要求显式提供的开关默认关闭。显式零与 false 保留存在证据。无指定默认值的可选参数缺省时不增加规则。

PB 名称按固定导入和描述符身份解析。字符串中的类型用文件可见、带前导点的绝对名，表名在 Profile 内唯一，字段用区分大小写的 proto 名。路径从所在消息起，每个前导 ../ 上升一级词法消息，再用点沿唯一单值成员向下。按实际使用点仅导入显式路径。根无父项，禁止隐式搜索、列表下标、读取上一次迭代或全局查找。可选字段和分支读取须有守卫。子项只导出已完成的值和规定观察。

<a id="object-sets"></a>
## 对象集和选择

内联 CHOICE 给 BIT_WIDTH（1–64）、BIT_OFFSET（从下一线上位起，默认 0）和可容纳且互异的 CASE。只在每个选中分支都拥有且独立定界的首载体内前瞻。分支必须消费这些位。发送对照实际载体。分支缺失、未知码或借用后继均失败。

用表时给 TABLE 和唯一一套键来源。PREFIX_BITS 自己拥有一个无符号前缀，要求恰好一列且宽度相同（1–64）。也可按列给 KEY 表达式，读取已有事实、静态常量或受界 PEEK 视图，每列恰给一个无符号表达式。数量、类型或常量范围错误在 Load 拒绝。动态列值超界在匹配（含 OTHERWISE）前拒绝。禁止截断。表达式模式下位归调用者或所选分支。不得与内联 CASE 混用。入口 DISPATCH 使用 ENTRY 目标表，只取静态或线上证据，要求唯一选择。发送受根类型约束。协议方向是使用点固定事实（常量列或分表），独立于操作。

ObjectSet 要求 NAME、非空 WIDTH（各无符号列 1–64 位）和 ROW。行有唯一 ID 和可容纳的 KEY 元组，或全表唯一的 OTHERWISE。MASK 与键同维，缺省全一，按 x & mask = key 匹配，key 在掩码外必须为零。局部表谓词互斥，或所有普通行指定互异 PRIORITY，小号优先。扣除先前域后再查可达性。OTHERWISE 仅匹配完整键的补集。未命中拒绝。

VALUE（默认）按组内字段号指定 MEMBER，或按绝对名指定 ENTRY，恰选一个。可选行 FRAME 只包一次正文。EMPTY 无目标无正文，要求独立保留键且 oneof 未设置。DENY 拒绝。UNSUPPORTED 在明确受限的路径上先于缺失依赖终止。SKIP 需要外层出现策略及已检查的框。无值动作无目标。保留未知项用带保留键且受界的 bytes 成员。RECEIVE_ONLY 禁发该行。LIMIT、FIRST 和局部失败映射仅用于重复纯选择包装内的 VALUE 成员。SKIP 也要求此包装。DENY、UNSUPPORTED 和 EMPTY 不带 FRAME 或出现策略。EMPTY 必须使用保留的 KEY 来源，不能只用已消费前缀。每表至少一个可执行目标，每个可写请求有唯一可达发送键。别名先归到同一槽再计次。每个发送请求连同给出的键必须确定唯一可写键，并回查正向选择。不得取第一行猜测。

EMPTY 只用于局部表。键必须可从独立保留字段完整恢复。键为零也须遵循字段存在规则。发送时先核对保留键，命中可写 EMPTY 仅发送原字段，不另写标签。oneof 必须未设置。接收可保留仅接收的 EMPTY。见[单值逆映射](semantic-contracts.zh-CN.md#unit-send)。

## 范围

八种类型借用 ASN.1 的值、SIZE、范围、组件和对象集概念。EMPTY 表示已选择的单值。开放载荷使用有限表。不自动提供 BER/PER、隐式文本转换、map、递归值类型、浮点、任意回调、跳转或过程状态查询。仅具协议适用意义的要求以元数据保存在映射上，不能决定消费。旧 M/C/O、Placement 和布局程序只作映射证据，不增加 RC1 扩展。见[历史依据](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.zh-CN.md)。
