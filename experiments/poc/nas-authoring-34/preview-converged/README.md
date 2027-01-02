# NAS 完整预览 · 十二项收敛审计

[消息](nas.proto) · [IE 与内部结构](nas_ies.proto) · [基础字段](nas_types.proto) · [枚举](nas_numbers.proto) · [NAS 选项](nas_options.proto) · [列表选项](core/options.proto) · [验证脚本](../converged_scope.py)

本目录是独立可编译的 Editions 2023 评审副本。基线是 [41cff321 的完整预览](https://github.com/odango-chan/jiesheng-codec/tree/41cff321d15a2c986cdcbd45d7f8062871e43ec4/experiments/poc/nas-authoring-34/preview-unified)。本轮没有增设扩展、枚举格式或字符串路径。六份文件应单独编译，不能与旧选项库同时导入。正式 Schema、Language V1 与运行时未切换。

## 先看写法

[AuthenticationRequest](nas.proto#L10) 的字段仍按声明顺序编码。单个格式用 Protobuf 原生选项路径，多参数用聚合值。V、TV、LV、LV_E、TLV、TLV_E 保持同一含义。V 不自动加长度，TLV 的 IEI 和长度不计入本层 V。

```protobuf
Abba abba = 7 [(M).format = LV];
AuthenticationParameterAutn authentication_parameter_autn = 9 [(O) = {iei: 0x20 format: TLV}];
EapMessage eap_message = 10 [(O) = {iei: 0x78 format: TLV_E size: {range: {max: 1500}}}];
```

[普通 NSSAI](nas_ies.proto#L1033)、[NSAG](nas_ies.proto#L2208) 和[运营商条件](nas_ies.proto#L1120) 各自的 repeated 声明如下，来自三个不同结构。

```protobuf
repeated Snssai snssai_values = 1 [
  (M).format = LV,
  (CONSTRAINT) = {size: {range: {min: 1 max: 16}}}
];

repeated UnmappedSnssai snssai_list = 3 [
  (M).format = LV,
  (codec.SEQUENCE_OF).format = LV
];

repeated UnmappedSnssai snssai_pairs = 2 [
  (M).format = LV,
  (codec.SEQUENCE_OF) = {COUNT: {} size: {range: {min: 1}}}
];
```

两项内容为 `01` 和 `02 00 00 00` 时，逐项编码是 `01 01 04 02 00 00 00`。NSAG 在前面写 `07`，数完整的 7 个字节。运营商条件在前面写 `02`，数两项。普通 NSSAI 的整体 TLV 仍在引用它的消息字段上，不再发一层长度。

**COUNT 的存在和宽度分开判断。** 不写 COUNT 就没有这个计数前缀。写 `COUNT: {}` 时，从[选项声明](core/options.proto)读取原生 `[default = 8]`。这项默认值是评审选择，不能从 repeated 或范围证明。显式零位宽非法，8 位计数值零则编码为 `00`，是否合法再看约束。26 处列表均可复原原宽度。

## 全量结果

58 个消息、178 个 IE、226 个辅助结构、100 个列表和 39 个业务 oneof 不变。业务声明由 1,997 减为 1,990。两个业务文件去掉注释、空白及约束定义区，消息层 65,425 → 60,486，IE 层 78,101 → 77,698，合计 143,526 → 138,184，减少 5,342 个字符（3.72%）。不把裁剪选项库算成业务精简。扩展种类仍为 9，使用次数 1,229 → 1,231，多出的两次是 TMGI 使用点的 M。并非所有指标都下降。

| 待评审项 | 基线 → 候选 | 决定与可核对位置 |
|---|---:|---|
| FRAME | 1 → 1 | [ECS](nas_ies.proto#L3953) 仍是未解决的作者语法例外。三字节无标签长度，不能用 LV_E 或 TLV_E 冒充 |
| LengthN / SizeN | 14 → 13 | [TMGI](nas_ies.proto#L3219) 移除独立 Length8，两处引用各用 LV。属于挪动编码声明，不是让长度信息消失 |
| CountN | 6 → 6 | 5 处独立条件，1 处与列表隔着 4 位类型。发送时计数值可求，出现条件和位置仍有信息量 |
| SelectorN | 8 → 2 | [ePCO](nas_ies.proto#L2791) 已知分支复用同一 16 位判别。保留形状 4 位和 QoS 操作 3 位 |
| PREFIX_BITS | 27 → 9 | 18 处使用 8 位共享默认值，余下 4 位 × 6、6 位 × 1、16 位 × 1，另有 ECS 24 位 × 1 |
| wire_role | 241 → 8 | 三种消息头可复原 233 个角色。正文里的 8 个 UInt4 不能仅由位宽判定备用 |
| value_bits | 36 → 4 | 32 处从成员位宽求和。剩余 4 处使用 Octets1，单靠值类型不能区分半字节和整字节 |
| repetition | 5 → 1 | 去掉 4 个显式 UNSPECIFIED。保留[接收容器](nas.proto#L1250)外部的重复出现语义，内部 repeated 不决定外部重数 |
| encoding_order | 1 → 0 | 仅接收、末位、无发送格式。发送不访问该序号，接收保留实际顺序。无法还原历史字面量 100 |
| decoder_only | 1 → 1 | 同样的容器类型不能说明是否允许发送，保留方向信息 |
| SIZE / Range | 228 + 12 → 240 | 全部写 size、range、min、max、single_value。范围表达共 146 次，含 1 次数值范围，单值 95 次。保留原来的作用域 |
| 空 M/C/O | 193 → 193 | 1 / 77 / 115。空聚合仍选择扩展。没有合格的逆推规则能从 PB Presence 唯一区分这些角色 |

**三类结论不能混用。** 头部角色、已知 TV4 宽度及共享判别来自独立证据。Count 宽度 8 是选项定义中显式选择的默认值。移除无效排序、显式 UNSPECIFIED 及空的派生载体会改变描述符，不能承诺 PB 元数据逐字节相同。

## 协议依据和反例

[固定版本原文核对日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53293731811/job/165043751093)记录了 ETSI 三份 PDF 的 SHA-256、页码及相关图表。[核对步骤](https://github.com/odango-chan/jiesheng-codec/blob/caa6b471a33406142a0c59621fcb20ecea973894/.github/workflows/nas-authoring-34.yml)可复验。复用了[早先的 67 个位置索引](../../../../examples/NAS-Protobuf/list-scope.md)、[原约束边界](../../../../examples/NAS-Protobuf/domain-audit.md)和[接收差分](../../../../examples/NAS-Protobuf/README.md#receive-audit)。不把历史正文或注释当作新声明。

### ASN.1 与 NAS 分工

[ITU-T X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en) §§25–27、49.2、49.5、51.5 区分 SEQUENCE、DEFAULT、SEQUENCE OF、CHOICE、单值、范围及 SIZE。`SEQUENCE SIZE (1..16) OF OCTET STRING (SIZE (1 | 4))` 的两层约束分别数项和字节。它不决定传几个 L、有没有 Count、是否先读一个共享判别码。此例仅说明作用域。

[Protobuf Editions](https://protobuf.dev/programming-guides/editions/#default) 提供显式默认值和 Presence。只对选项消息中的标量宽度使用默认值，不给协议数据字段补值。IE 上的 size 仍沿用 NAS 的 V 区八位组约定。放在任意 SEQUENCE 上计算线缆长度并非 X.680 自动提供的能力。列表元数据下的 size 检查物理项，CONSTRAINT 下的 size 约束对应的值。收包时若丢弃一项，物理数可能为 2、保留数为 1。不能只因拼写一致而合并二者。

### 消息头与半字节

- [TS 24.501 V19.6.2 §§9.1–9.5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=864) 给出头部结构。按必选 V 前缀、枚举、消息元数据以及位宽组合，只接受 37 个明文 5GMM、20 个 5GSM、1 个受保护消息的已核对形态。角色数量分别为 37×4、20×4、1×5。受保护消息没有自己的 message_type_code。正文中的备用值不参与头部推导。
- [TS 24.007 V19.5.0 §11.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=101) 区分半字节和整字节的 IEI。只对固定、无条件、各成员位宽之和为 4 的 TV 省写宽度。对 [IMEISV request](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=941)、[Non-3GPP NW provided policies](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=948) 和 [Release assistance indication](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=964) 共 4 个不透明使用点保留 value_bits。数字 0x0E 本身不能说明发送 0E 还是 E 加低半字节。
- 空选项并非空值。相同的 UInt24 在 [Snssai](nas_ies.proto#L118) 用 O、在其他条件结构用 C。空 M 的整表 LV 和无 M 的整表 LV 也都存在。未提供条件证据时不能把有 Presence 的字段一律改成 O。只接收的未知容器仍能区分“有序保留”与“发送资格”。不从字段名猜方向。

### 长度和计数

- [TS 24.501 §§9.11.4.30–31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1093) 引用 [TS 24.008 V19.5.0 §10.5.6.13](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=707)。两个 TMGI 使用点都直接携带 L 和 V。选择臂上的 LV 仅在选中后出现，原字段号 1 保留。只有这两处入口的投影成立，不能把裸 Tmgi 当旧的独立编码入口。
- 13 个独立长度中，2 个四位长度与原因码共字节。4 个来自 Ciphering、SOR、[Extended CAG](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1021) 的条件或独立作用域。4 个紧邻 CHOICE（UE 参数更新、Type 6、QoS Flow、N3QAI）。把这 4 个前缀拆到所有臂需写 5 + 5 + 8 + 16 = 34 次，且未知分支仍需先取边界。另 2 个覆盖 Mapped EPS bearer、[QoS Rule](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1067) 的复合后缀。最后 1 个是 ECS 单项。
- [ECS 图 9.11.4.34.4–6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1103) 的整表和单项分别使用 p 至 p+2、q+1 至 q+3 的三字节 L，ECSP 内层再用两字节 L。结构样例 `00 00 06 00 00 03 01 02 03` 下，LV_E 会把整表长度读成 0。TLV_E 会把长度高位误当 IEI。未虚构新格式，FRAME 仅保留为现有机制的对照，尚不满足彻底移除的目标。
- [Payload container](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=955) 将 Count4 放在类型码前。将其移到列表旁会交换两个半字节，256 组中 240 组不同。另 5 个条件 Count8 覆盖 QFI 和四处 IPv4/IPv6 端口列表。单靠 repeated 无法区分“无计数前缀”和“有零计数前缀”，且不能从结构反例推出协议允许发送零项。参考[端口范围条件](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1121)。

### 共享判别

[TS 24.008 表 10.5.154](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 的附加容器共用一个 16 位 ID。已知臂沿本层和公共层的显式 Key 解析，未命中时继续同一次读取，最终未知分支保留实际 UInt16。既不从枚举最大值猜宽度，也不再在 6 个已知包装里放空标记。只有两条入口、唯一公共延续、无冲突映射和已有未知分支宽度都成立时才采用。0041、0051、0056 两方向用双字节长度，0023、0024、0030–0032 仅下行如此。方向仍由各自物理类型和选择臂给定。未知码枚举仅测试 ID 的读取与路由，不能据此认定所有未知内容都可定界。

[形状类型](nas_ies.proto#L1620) 的局部枚举描述号码，不单独确定传输位宽。[QoS 操作码](nas_ies.proto#L2890) 和 CHOICE 之间还有 DQR。不能把判别位置统一搬到 oneof 前。复用[TS 23.032 表 2a](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21)及前轮操作码反例。

## 如何复验

[首轮完整运行](https://github.com/odango-chan/jiesheng-codec/actions/runs/53293731811/job/165043751275)验证了下表。最终任务继续在同一份预览上检查独立的已知容器长度表、条件计数碰撞及接收方向。原文复核的下载步骤仅在取证提交运行，普通回归不需下载三份协议。

| 检查 | 规模 | 覆盖边界 |
|---|---:|---|
| 新 Python PB 类 | 1,990 | 逐字段构造、清除、Presence、oneof 选择与 PB 序列化往返 |
| 消息头 | 14,848 次 | 每个入口 256 次打包和读回，部分明文向量重复，不将其算成独立 PDU |
| TV4 | 576 次 | 36 个位置各 16 个低半字节，含保留宽度的四处 |
| ePCO | 131,072 + 75 | 双向全码域判别与已知臂的不透明内容外框，含截断 |
| TMGI | 12 | 2 个使用点 × 2 种长度 × 3 种内容，保留后继，检查每个截断位置 |
| 计数 | 71,600 | 各宽度全部码字及范围比较，另测 96 个域内和 46 个域外列表数量 |
| 既有 NSSAI | 3,186 | 6 个引用位置的结构与接收投影 |
| 双层列表 | 314 | 另含 3,454 次截断和 1,530 次前缀变异 |
| 整表边界 | 1,284 | 24 个局部界内结果，1,260 个拒绝。内部不透明切片不作业务合法性结论 |

脚本在独立 Python 进程里读取新生成类。先从候选求值，再对照同一次 CI 编译的 unified 描述符。逐一核对七个空派生位置及保留号，展开角色、宽度和默认值，按声明的等价关系比较全部业务描述符。选项支持库的定义本身不要求相等。比较时排除基线中四个显式零枚举和一个无发送效力的序号。未放宽 C/O、有效约束、字段号或分支身份。既有码值对照只作为测试依据，不进入作者稿、生成器或运行时。

**兼容范围。** 这是编码规则的候选映射，未接入冻结版 Loader。独立设值的旧空标记、对应的 Python 属性和旧选项反射接口不保证兼容。旧稿的 6 个 tag 属性和 1 个长度属性从生成类消失，原字段号保留。验证覆盖共同的有效结构值和上述测试片段，未证明完整 PDU、任意恢复策略、错误优先级、资源预算、事务回滚或忽略信息的字节保真。

Actions 工件 `nas-converged` 中，`scoped/` 为本页六份源码及 `bindings/` 下的 Python 类、类型提示与描述符。查看 `sites.csv` 可逐项复核保留和推导理由，`inventory.json` 及 `replay.json` 保存统计。固定 protoc 37.1 的独立编译命令如下。

```sh
mkdir -p bindings
protoc -I. -I"$PROTO_INCLUDE" --include_imports \
  --descriptor_set_out=bindings/nas.pb --python_out=bindings --pyi_out=bindings \
  core/options.proto nas.proto nas_ies.proto nas_numbers.proto nas_options.proto nas_types.proto
```
