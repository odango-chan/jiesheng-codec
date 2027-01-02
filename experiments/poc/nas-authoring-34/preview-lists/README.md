# NAS · 列表与业务选择的完整 Protobuf 预览

[消息](nas.proto) · [IE 和嵌套结构](nas_ies.proto) · [类型](nas_types.proto) · [协议枚举](nas_numbers.proto) · [NAS 选项](nas_options.proto) · [公共选项](core/options.proto) · [可执行 Python 示例](../list_usage.py)

建议用这版评审 Python 值接口。上轮为消除独立 Count，把取值不同的头字节也展开成了 CHOICE。列表中增加一项就可能要换一个 PB 类型。现在同一列表只声明一次，调用者可直接增删元素。只有业务布局不同或需要区分业务身份时才保留分支。

**这是一份完整可编译的值 Schema。** 仅凭六份文件无法还原所有 NAS 物理布局。本次沿用[展开稿 B](../preview-structures/README.md)的定界证据，在测试中把它压缩成 10 处计数处理和 6 种 SOR 头部模式。没有新增选项，没有读取注释作为指令，没有改动正式 Schema、Language V1 或运行时。证据是审计输出，未把它规定为新的作者输入文件。

## 1. 作者和 Python 调用者看到什么

[多载荷条目](nas_ies.proto#L1190)的 16 个分支可以写成一个列表。对应的 ASN.1 类型约束是 `SEQUENCE (SIZE (0..15)) OF OptionalIE`。

```protobuf
message PayloadContainerEntry {
  reserved 1 to 5, 20 to 35;
  Code4.PayloadContainerTypeValue payload_container_type = 6;
  repeated PayloadContainerOptionalIe optional_ies = 7 [
    (CONSTRAINT) = {size: {range: {min: 0 max: 15}}}
  ];
  bytes payload_container_entry_contents = 8;
}
```

```python
from nas_ies_pb2 import PayloadContainerEntry
from nas_numbers_pb2 import Code4, Code8

entry = PayloadContainerEntry(
    payload_container_type=Code4.PAYLOAD_CONTAINER_TYPE_N1_SM_INFORMATION,
    payload_container_entry_contents=b"payload",
)
extra = entry.optional_ies.add()
extra.type_of_optional_ie = Code8.PAYLOAD_CONTAINER_OPTIONAL_IE_TYPE_PDU_SESSION_ID
extra.ie_value = b"\x07"
del entry.optional_ies[:]
```

生成类不要求手填数量，也不自动执行自定义选项里的 SIZE。试验对 0..15 项逐次编解码，拒绝 16 项。Python PB 的 SerializeToString 只用于 PB 往返，与 NAS 编码分别检查。两版 PB 存储格式和属性路径不可直接互换。

## 2. 477 个旧分支逐个归类

| B 中的用途 | 原分支 | 本稿 |
|---|---:|---|
| 数量决定实际列表长度 | 176 | 7 个 repeated，每处一个 SIZE |
| 连续 TAC 的逻辑范围 | 64 | 两个范围，各保存首 TAC 和实际覆盖数 |
| 服务区全选时被忽略的数量码 | 32 | 仅保留 PLMN。原码归接收证据 |
| SOR 头部组合 | 28 | 6 个后缀类型，变化的标志位成为普通 Boolean |
| 保留业务选择 | 177 | 原有身份与 PB 字段号保持，指向精简后的子结构 |

合计 47 个 oneof、477 个臂变为 37 个 oneof、183 个臂。统计业务消息和 IE，不计约束库内部的 oneof。7 个列表的原分支分别是 16 个 Payload、4 × 32 个 TAI 和服务区、2 × 16 个扩展拒绝项。没有按类型名称自动合并业务分支。

### 数量、范围和忽略项

| 位置 | 可从值获得的信息 | 仍需 NAS 指定的事实 |
|---|---|---|
| [Payload](nas_ies.proto#L1190) | 列表长 n，0..15 | 高四位写 n，低四位是类型，随后才是可选 IE 和内容 |
| [非连续 TAC 和不同 PLMN](nas_ies.proto#L536)、[服务区](nas_ies.proto#L1380) | 列表长 n，1..16 | 五位写 n−1，计数可在 PLMN 前。UE 收到 15..31 均取 16 |
| [带定时器与不带定时器](nas_ies.proto#L2020) | 列表长 n，1..8 | 四位写 n−1，位于可能出现的定时器之前。UE 收到 7..15 均取 8 |
| [连续 TAC](nas_ies.proto#L542) | 一个 first_tac 无法推出覆盖几个 TAI，保留 number_of_tais 的实际值 1..16 | 同样按五位数量码收发，不能用物理字段数替代 |
| [服务区全选](nas_ies.proto#L1436) | 没有有效项数 | 仍消费五位，重放时使用收到的码。无证据时测试选择零作为代表值，不由此推导发送合法性 |

[ITU-T X.680 (02/2021)](https://www.itu.int/rec/T-REC-X.680-202102-I/en) §§26、29、51.5.4 对应 SEQUENCE OF、CHOICE、SIZE 的单位。列表的 SIZE 量元素个数。编码规则另行指定，例如 [X.691 §20](https://www.itu.int/rec/T-REC-X.691-202102-I/en) 规定 PER 的长度编码。NAS 不能直接套用 PER。

有两个可复现的反例。一个 TAI 的编码值为 0，而 [QoS 删除过滤器](nas_ies.proto#L3012) 的一个标识符编码值为 1，二者下限都为 1。另一个反例是把 Payload 的数量挪到列表紧前，256 种首字节中有 240 种交换了高低半字节。因此不靠 min 猜偏移，不把普通 COUNT 的含义改成跨字段读取。原来的普通 COUNT 以及 TLV_E、LV_E 继续使用。七个折叠后的列表只在 PB 声明值域，不能把缺少 COUNT 误读为在线上删除计数。

### SOR 与真实业务选择

[五位组合](../preview-structures/nas_ies.proto#L2356)变为[六个业务臂](nas_ies.proto#L1464)。按展开稿的目标类型分组，核对每组的固定位和变量位，穷举确认每种位模式都能选到唯一的旧臂。安全包 4 种，无变化、裸列表、仅附加参数、带长度列表各 2 种，确认 16 种。确认消息的 [WITH COMPONENTS](nas.proto#L336) 只需指定确认分支一次。确认的第 5 位为备用，三个状态位各自保留。附加参数出现时，缺席列表与存在但为空的列表仍能通过不同臂区分。32 个无匹配头字节继续拒绝进入已知臂。

177 个保留臂中，125 个在本组内具有唯一载荷类型。另外 52 个分布在 10 个 oneof 的 20 个同类型集合中。逐对构造相同的默认子载荷，得到 56 对去掉臂身份就会重合的例子。比如[本地与远端端口](nas_ies.proto#L3055)、[部分允许与部分拒绝](nas_ies.proto#L2448)、[上行与下行比特率](nas_ies.proto#L4074)。有的场景还存在外部码，可以借它区分，但调用者就需要自行检查码与值是否匹配。本轮保留原来的强类型访问路径。这些反例仅检查 PB 身份，不把默认载荷当作合法发送样本，也不声称 183 是理论下界。

## 3. 对比与验证

| 项目 | 展开稿 B | 本稿 |
|---|---:|---:|
| 消息 / IE | 58 / 178 | 58 / 178 |
| 业务结构 | 574 | 476 |
| 业务字段 | 2,426 | 1,987 |
| repeated 声明 | 187 | 98 |
| 业务分支 | 477 | 183 |
| 业务非空白字符 | 170,279 | 139,767 |
| nas 与 nas_ies 两份 pyi 合计字节 | 624,947 | 489,893 |

源码口径沿用[上轮](../preview-structures/README.md)，扣除注释、空白和约束定义区。减少的是源声明数，协议仍允许相同的项数。本稿沿用 B 的七位设备标识长度，未与更早的六位版本混算。

[positions 作业](https://github.com/odango-chan/jiesheng-codec/actions/runs/53305845461/job/165081771216)使用 protoc 37.1 分进程编译三版。复用[既有协议向量](../positions.py)和[原文核对](../preview-structures/README.md)，对[新值模型](../list_projection.py)逐个核对原臂、公共字段、约束、码值和收发差异。没有改动既有选项文件或协议枚举。实际生成类与 [Python 调用示例](../list_usage.py)均运行，Pyright 1.1.414 检查示例无错误或警告。

| 证据 | 结果 |
|---|---|
| 逐字段 PB 往返 | 1,987 个字段，含 183 个臂 |
| 对照 NAS 片段 | 双项 Payload 512、QoS 316、SOR 1,024、区域和扩展拒绝 384，合计 2,236 |
| 各字节截断 | 81,994 + 12,440 = 94,434 |
| 编辑后重算 | 320 组列表或连续范围更改，另有 16 档 Payload 数量、128 组确认状态变化。重放拒绝不匹配的旧数量或状态 |
| 带接收证据重放 | 2,236 个片段均与输入字节一致 |
| 不带证据的规范化 | 区域类 222 组、SOR 904 组与原输入不同。SOR 中有 64 组与 B 默认写回也不同，其余差异来自原来就被清零的高备用位 |

例如 0x0F 和 0x1F 都可表示 UE 接收的 16 项 TAI。相同的有效列表无法决定收到哪一个码。重放试验单独保留原码和备用位，证据来自解码过程，不要求用户填写。它只在这些片段和匹配的结构上验证，不能直接当作任意编辑后的整包重放方案。

下载 nas-positions 工件查看 lists/ 下的完整源、bindings、pyi 和描述符。arms.csv 一行对应一个旧臂，same-type.csv 给出 56 对冲突，projection.json 记录对照所需的数量关系与头部位模式，list-results.json 记录实际计数。投影证据依赖 B 的布局和本轮核对过的 NAS 解释，未证明只凭本稿就能自动恢复这些关系。

这是 #34 作者体验的实验。解码片段沿用既有测试范围，包含给定的条件尾部、match-all 过滤器、空 CMCI 和单 SST 拒绝项。未证明所有完整 PDU、错误优先级、过程恢复、预算和事务回滚等价，也没有改变冻结加载器的准入范围。
