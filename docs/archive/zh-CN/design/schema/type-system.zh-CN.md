# RC1 · 值与表示

[选项](language-design.zh-CN.md) · [外框](encoding-rules.zh-CN.md) · [合同 §§1、4](semantic-contracts.zh-CN.md) · 提案

合法值须同时适合 PB 宿主、逻辑域和线上容量。声明矛盾在 Load 拒绝。发送在发布前检查，接收在取得所属位后检查。位宽 w 以位计。SIZE 用值的单位。FIXED 选单点。RANGE 为闭区间，至少一个端点，省略端取域边界，大小域为 0 到 2⁶⁴−1。缺 SIZE 不加限制。界限本身不分配空间，也不说明每个端点都可达。

| 类型 | 宿主与解释 | 边界 |
|---|---|---|
| BOOLEAN | bool，BITS 1。false ↔ 0，true ↔ 1。可用 BOOLEAN.VALUE 双向限值。 | VALUE false 拒绝 1。 |
| INTEGER | uint32/64 用无符号二进制。int32/64 和 sint32/64 要求 SIGNED_VALUE 或 SIGNED_RANGE，选补码。BITS 为 1 至宿主位数。 | 四位 −3 编成 1101，−9 失败。无符号三位 MAX 8 在 Load 失败。 |
| ENUMERATED | 枚举声明 ENUMERATED.REJECT_UNKNOWN true。BITS 1…64。互异 PB 编号与显式且可容纳的 WIRE_VALUE 码一一对应。 | 对象 1 → 码 5。拒绝未映射码 1 和未知 PB 编号。 |
| BIT STRING | bytes 上 BIT_STRING 配 SIZE.FIXED n。变长用 codec.BitValue，含 bit_length n、bytes data，另需受界范围。 | n=3 时 A0 发 101，A1 填充非法。 |
| OCTET STRING | bytes 配 OCTET_STRING。SIZE 数八位组。固定或独立定界。不透明内容逐位保留。 | FIXED 0 可传空值。余量不足整八位组则失败。 |
| SEQUENCE | 消息按声明顺序取积，真实 oneof 整组占一个位置。带标记的空消息是单值，降为保留身份、作用域及检查的空 C2。 | 大字段号可在小号前。无隐式填充。 |
| SEQUENCE OF | repeated T 配 SEQUENCE_OF。元素约束逐项应用。SIZE 数激活后的投影值。 | COUNT 1 获准跳过后可保留零项。此时 SIZE.RANGE.MIN 1 失败。 |
| CHOICE | 真实 oneof 配 CHOICE。带标签和类型，选中的默认值也保留标签。显式 EMPTY 行独立保留键。 | 必需组未选、EMPTY 携带载荷均非法。 |

无符号域为 [0,2ʷ−1]，有符号域为 [−2^(w−1),2^(w−1)−1]。检查后才把 x 模 2ʷ 发出。有符号接收最高位为一时减 2ʷ。INTEGER 选择恰一种匹配的单点或区间。无 INTEGER 的无符号值使用整个位宽。需区分保留码时显式用 DENY、EMPTY、仅接收或原值行。REJECT_UNKNOWN false 本身不能说明如何保留。位串恰存 ceil(n/8) 字节，高位在前，未用低位清零。长度成员为对象元数据。

## 字段片段

```protobuf
bool f = 1 [(codec.BITS)=1, (codec.BOOLEAN).VALUE=false];
sint32 i = 2 [(codec.BITS)=4, (codec.INTEGER).SIGNED_RANGE={MIN:-8 MAX:7}];
bytes b = 3 [(codec.BIT_STRING).SIZE.FIXED=3];
codec.BitValue v = 4 [(codec.BIT_STRING).SIZE.RANGE={MAX:31},
                      (codec.FRAME)={PREFIX_BITS:8 UNIT:BITS}];
bytes o = 5 [(codec.OCTET_STRING).SIZE.FIXED=0];
repeated uint32 xs = 6 [(codec.BITS)=8, (codec.SEQUENCE_OF).COUNT.FIXED=2];
```

见[枚举与内联选择](../../../../../tests/fixtures/language/layered/nas/core_examples.proto)和[嵌套序列](../../../../../tests/fixtures/language/layered/packet.proto)。旧类型库样例是缺 Profile 根的声明片段。八种名称区分值域或组合方式。长度、存在性、外部调用和无载荷分支不增加载荷域。

## PB 边界的存在性

无守卫的隐式标量即使为零也提供值。必需消息或 optional 输入须存在。合成 optional 组只记录存在性。真实分支即使载荷为零、空串或空消息也存在。受守卫单值输入需要可观察的存在证据。repeated 无法区分缺席与激活空列表。需要区分时用可选包装或独立标志。未激活要求没有给定项。激活后即使为零也检查 SIZE。X 保留守卫证据或包装。

原生 DERIVE 字段未标 OUTPUT_ONLY 时按 Checked 处理，须能观察存在性，显式零也比较。OutputOnly 不读取调用方的值。不得静默删除可写字段。见[§4.4.1](semantic-contracts.zh-CN.md#value-bridge)及[638 项](../../validation/nas/nas-schema-mapping.zh-CN.md#pb-scalar-presence)。

[EMPTY 单值](semantic-contracts.zh-CN.md#unit-send)由独立键和未设置的组共同表示。例中键用必需的 optional uint32，缺席拒绝，显式零可选中单值。只要选中载荷成员，即使为零也与该行冲突。隐式标量仍遵循上面的默认值规则。

## 使用点类型约束

[Batch](../../../../../experiments/poc/nas-rc1/study.proto) 给出两个各 1–8 项的列表。每个 token 为 16 八位组，每个 word 为 16 位。八位计数拥有物理前缀。缺少串种类和唯一协议库绑定的裸 bytes 没有线上域。固定布尔值使用 BOOLEAN.VALUE。示例中的具名 Boolean 为单值，增加 PB 的 .value 访问，不增加线上外框。只有需要该限制与 PB 存在性时才复用这一包装。

NAS SEND 把 WITH COMPONENTS 专门用于消息出现位置。行内合取，行间析取，无行不加测试。仅解析直接成员。present/absent 需要可观察存在性的单值成员。selector/code 需要枚举及已分配编号。clear 需要布尔值为假。member 为 bytes 或 repeated，分别按八位组或项计量。min_size/max_size 含端点。first_octet 在 0–255 内，要求非空字节值。必须有测试、成对参数、兼容宿主、各谓词内路径唯一且交集可满足。发布前检查已启用的发送子项。保留输入和原接收关系。这是有范围的发送收窄。即使伪造选择码 5，九八位组的 EUI-64 也不能满足 IMEISV 使用点。

**NAS 适配**　EPD、MESSAGE_CODE、PLAIN、SPARE 和有唯一计数或长度绑定且 value_source 为 "derived" 的隐式 uint32 载体按 §4.4.1 的 ImplicitAssertion 处理。optional 派生字段用 Checked。接收值仍可观察。请求重新计算时清除过时的非零断言。其余普通输入保持原状。optional 的显式零断言零。若必须区分而使用隐式槽，绑定错误。

本版唯一文本适配是在单值 string 上显式声明 COMPONENT utf8 true。Unicode 标量序列以最短 UTF-8 映射到 OCTET STRING，不规范化、不插入 BOM。有界 C1 读取后严格逆变换，保留包括开头 BOM 在内的合法标量。缺失、假值、不兼容或重复适配在 Load 拒绝。非法、代理码、过长、不完整或越界序列按值错误拒绝。写入前按编码八位组计量。转换前预扣输入访问与有界输出存储，失败不发布。
