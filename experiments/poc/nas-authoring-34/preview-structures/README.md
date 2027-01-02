# NAS 业务结构重组评审

**三个独立标记都能去掉。** 前一轮的反例证明了在原结构上直接挪动字段会改变位序。把中间的业务字段纳入被选中的结构，仍可按原顺序读写。建议先评审[仅改三处的完整六文件版](https://github.com/odango-chan/jiesheng-codec/tree/3543b694f2cb5d30d9ea10aedbbd0555a9e0121e/experiments/poc/nas-authoring-34/preview-structures)，其中没有设备标识的位宽修正。

本目录给出继续展开后的完整候选，用来检查普通整数中是否还有独立的长度或计数。它包含一项有意的协议差异，不能整体标成旧版等价替换。

[58 条消息](nas.proto) · [178 个 IE 和嵌套结构](nas_ies.proto) · [基础类型](nas_types.proto) · [码表](nas_numbers.proto) · [NAS 选项](nas_options.proto) · [公共选项](core/options.proto) · [上轮基线](../preview-widths/README.md)

## 一、三处如何保持原来的顺序

### 1. QoS Rule

[操作选择](nas_ies.proto#L4037) · [TS 24.501 §9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1067)

三位操作码选择六种业务结构。每种结构先读一位 DQR，再读四位计数或固定零。DQR 在源码出现六次，一次只编码一个分支。三位码来自 OperationKey，不能从 PB 字段号推出。比如 0x31 代表操作 1、DQR 为 1、数量为 1。只把旧选择器挪到 DQR 后面会读成另一种操作。

```protobuf
message QosCreate {
  Boolean dqr = 5;
  reserved 1;
  repeated PacketFilter filters = 2 [(codec.SEQUENCE_OF).COUNT.PREFIX_BITS = 4];
  UInt8 precedence = 3;
  QosFlowBinding flow = 4;
}
```

外层 oneof 使用已有的 `option (codec.CHOICE).BIT_WIDTH = 3;`。编码时按所选臂取操作码，按列表长度取数量。删除规则和不改过滤器两臂保留 Zero4。0、7 没有被分配给有效操作。DQR 的发送限制和实际过滤器的合法性仍单独判断。

### 2. 多载荷条目

[条目](nas_ies.proto#L1534) · [两项分支](nas_ies.proto#L1587) · [§9.11.3.39 图](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=955)和[表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=959)

首字节高四位选一个固定数量的后缀，低四位由该后缀的第一个字段读取。每个后缀以原有 SIZE 单值约束限定列表，后面还有不透明的内容。0x21 的第一个 2 只在线上出现一次。两项读完即停，即便后继字节也像一个 IE。

```protobuf
message PayloadWith2OptionalIes {
  Code4.PayloadContainerTypeValue payload_container_type = 3;
  repeated PayloadContainerOptionalIe optional_ies = 4 [
    (CONSTRAINT) = {size: {single_value: 2}}
  ];
  bytes payload_container_entry_contents = 5;
}
```

全部 16 个臂一一核对枚举值和 SIZE，含显式 SIZE(0)。没有再叠加 COUNT。此方案让作者承担了 16 份结构。确定了条数就可以唯一选择分支，但原生 Python PB 不会自动选臂。使用者必须选择匹配的臂，改动条数可能需要换臂。试验拒绝 16 种臂与项数冲突，禁止自动截断或补齐。

### 3. SOR 透明容器

[五位头部](nas_ies.proto#L2356) · [裸列表](nas_ies.proto#L2442) · [带长度的列表](nas_ies.proto#L2452) · [确认消息约束](nas.proto#L333) · [§9.11.3.51 图 1–6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=972)和[表 1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=975)

保留头部高三位备用区，低五位整体选择后缀。更新时各位依次是 AP、ACK、列表类型、列表指示、数据类型。确认时第 5 位为备用，另外三个状态位的含义也不同。确认臂的 status 数字是第 4 到第 2 位按原顺序组成的三位值。Registration Complete 用既有 WITH COMPONENTS 枚举确认臂，仍限 17 字节。第 5 位非零的确认臂可保留收到的位模式，规范发送应清零。高三位备用的原始信息仍需输入证据。

| 数据类型 | 列表类型 | AP | 列表指示 | 公共 MAC 和计数器之后 |
|---|---|---|---|---|
| 更新 | 0 | 0 | 不控制布局 | Secured packet |
| 更新 | 1 | 0 | 0 | 无列表 |
| 更新 | 1 | 0 | 1 | 裸列表，父界定长 |
| 更新 | 1 | 1 | 0 | 直接进入附加参数 |
| 更新 | 1 | 1 | 1 | LV 列表，随后附加参数 |
| 确认 | 不适用 | 不适用 | 不适用 | 只有确认 MAC，无更新计数器 |

```protobuf
message SorListWithParameters {
  SorUpdateData update = 1;
  SorPlmnAccessTechnologyList plmn_id_and_access_technology_list = 2 [(M).format = LV];
  SorAdditionalParameters additional_parameters = 3;
}
```

AP=1、列表类型为 1 时，列表指示为零直接读附加参数。指示为一且条数为零则先读 00。列表每项 5 字节，试验覆盖 0..16 项。条数上限是协议约束，不能从一字节 L 推出。这里没有额外收紧旧列表类型的接收域。表 1 注 3 的能力条件另需过程判断。更新中 AP=1 且列表类型为 0 的四个低位码未分配，共 32 个头字节，试验只报告没有匹配臂，不替上层决定丢弃范围。

## 二、扩大到普通整数后的取舍

[基线](../preview-widths/nas_ies.proto)中有些数值字段承载实际布局信息。审计依据是字段与后续数据的关系，字段名称只用于定位。

| 位置 | 处理与代价 |
|---|---|
| [CipheringDataSet](nas_ies.proto#L1109) | [§9.11.3.18C](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=932) 的三个长度都以字节为单位。前有备用位，低 5、4、4 位分别量 c0、E-UTRA、NR。采用 LV 加已有 PREFIX_BITS。c0 独立保留最大 16 字节。零长度仍发长度所在字节 |
| [TAI](nas_ies.proto#L516) 与[服务区](nas_ies.proto#L1854) | [§9.11.3.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=917)、[§9.11.3.49](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=969)。五位码 0..15 表示 1..16 项。UE 收到 16..31 按 16 项处理。非连续列表用 SIZE(k)，连续范围只发首个 TAC，范围大小必须留在所选臂。服务区全选时忽略五位码，按原码保留 32 个臂 |
| [扩展拒绝列表](nas_ies.proto#L2955) | [§9.11.3.75](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1009)。四位码 0..7 表示 1..8 项，UE 收到 8..15 按 8 项处理。外层先按类型选择有无定时器，内层再按项数码选定长列表。定时器仍出现在列表之前 |
| [Non3gppDevice](nas_ies.proto#L4586) | [§9.11.4.41 图 2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1118) 的 7 位长度，详见下一节 |

这些 raw、ignored 名称是普通业务臂，不是可执行的方向标记。保留原码可区分接收别名，不能据此授权发送保留值。若只保留有效列表，三个数域的 80 个码中有 40 个附加码不能唯一复原。旧码表仍保留在独立文件，不会重复发送这些位。

保留列表的 COUNT、业务计数器、CID 长度、IPv6 前缀长度、未知 IE 接收记录中的原始 length 和有独立语义的业务枚举。它们与为相邻数据专设的独立标记用途不同。4 位 L 也有两种布局。若前半字节已经是备用，V 从下一字节直接开始。拒绝列表的 L 在高半字节，低半字节是原因码，L 从下一字节才开始计量。这里延用已核对的 NAS 布局，不能仅由数字 4 推断任意协议的计量起点。

## 三、一项不等价的协议修正

Non-3GPP device identifier 的旧声明为 Spare2 加 UInt6。核对同一 PDF 第 1118 页的[文字位置](https://github.com/odango-chan/jiesheng-codec/actions/runs/53297466833/job/165055534579)与[原图分栏](https://github.com/odango-chan/jiesheng-codec/actions/runs/53297592957/job/165055931589)，octet 6 的横向边界为 217、293、827，换算宽度为 1 位和 7 位。候选采用 Spare1 加七位 LV。只要第 7 位为一，两版的长度解释就相差 64。最小分歧头为 0x40，旧读法取 0，图示读法取 64。在 256 个头字节中有 128 个分歧。仅比较长度与后继位置，未认定任意 64..127 字节的标识都符合 TS 23.003。旧投影和新投影均不以符号名决定长度。

**建议单独裁决该修正。** 仅三处重组版保留旧位宽，不能把本目录的修正计入等价化收益。所有预览都改变了 PB 访问路径，不能把两版 PB 序列化互换。

## 四、成本、依据与复现

| 统计 | [上轮](../preview-widths/) | [仅三处](https://github.com/odango-chan/jiesheng-codec/tree/3543b694f2cb5d30d9ea10aedbbd0555a9e0121e/experiments/poc/nas-authoring-34/preview-structures) | 本目录 |
|---|---:|---:|---:|
| 独立 LengthN / CountN / SelectorN | 1 / 1 / 1 | 0 / 0 / 0 | 0 / 0 / 0 |
| 其他直接长度 / number_of_elements | 4 / 3 | 4 / 3 | 0 / 0 |
| 业务结构 | 469 | 489 | 574 |
| 字段 | 1,979 | 2,066 | 2,426 |
| oneof / 臂 | 39 / 183 | 37 / 219 | 47 / 477 |
| repeated 声明 | 97 | 112 | 187 |
| 业务非空白字符 | 138,602 | 145,080 | 170,279 |
| 相对上轮 | — | +4.67% | +22.85% |

字符口径沿用上一轮，扣除注释、空白和约束定义区。仅三处时，Payload 新增 16 个类型，SOR 新增 4 个，QoS 复用原有六个臂。继续展开时另加 85 个类型。建议把两项判断分开。若只要求消除三个独立标记，第一版已满足。若还要求业务整数完全不承担计数，第二版提供一套可编译的写法，但增加了分支选择和变更列表长度的成本。按分支保留码值仍需要真实的线上位，不能省掉这些信息。

例如原来的 `q.contents.dqr.value` 在创建操作里改成 `q.contents.create.dqr.value`。两项条目的列表改成 `entry.ies_2.optional_ies`。计数 0 和显式 false 都能保留。没有要求把 protobuf 标签当作 NAS 码，也没有新增扩展、字符串路径、服务入口或业务转换器。

[ITU-T X.680 (02/2021)](https://www.itu.int/rec/T-REC-X.680-202102-I/en) §§25、26、29、51.5、51.8 分别用于 SEQUENCE、SEQUENCE OF、CHOICE、SIZE 和内部子类型。下列例子说明基数约束，NAS 码位、标签和字节长度由 3GPP 决定。PB 的 oneof、Key 枚举和既有映射选项承载这些事实，BIT_WIDTH、LV 和 TLV_E 都不是 ASN.1 关键字。

```asn1
TwoOptions ::= SEQUENCE (SIZE (2)) OF OptionalIE
EmptyOptions ::= SEQUENCE (SIZE (0)) OF OptionalIE
```

沿用上一轮 109 个 TLV_E 和 49 个 LV_E。三个选项和枚举文件按描述符核对，与上轮一致。只在业务声明及实验基础类型中删改，正式 Schema、Language V1 和运行时不变。

### 对照结果

[原三处取证](https://github.com/odango-chan/jiesheng-codec/actions/runs/53296649949/job/165052886902) · [普通整数及 SOR 注 3](https://github.com/odango-chan/jiesheng-codec/actions/runs/53297323247/job/165055032164) · [接收别名表](https://github.com/odango-chan/jiesheng-codec/actions/runs/53297389002/job/165055264681) · [原三处差分](https://github.com/odango-chan/jiesheng-codec/actions/runs/53297198311/job/165054619737) · [扩展差分](https://github.com/odango-chan/jiesheng-codec/actions/runs/53297898743/job/165056861923)

来源统一为 TS 24.501 V19.6.2，取证提交分别为 [头部](https://github.com/odango-chan/jiesheng-codec/commit/1f6e8209a016e7633e52859182787aa03e037907)、[整数](https://github.com/odango-chan/jiesheng-codec/commit/a2a35db39e5556e744447880249bda173250828c)、[接收域](https://github.com/odango-chan/jiesheng-codec/commit/044fe176ad5302dbaf56002031e22f17efd3365f)、[版面文字](https://github.com/odango-chan/jiesheng-codec/commit/54a26c19357d1212c9ab828ea725ef7ce323d05a)、[栅格](https://github.com/odango-chan/jiesheng-codec/commit/3c0d1c96b54741ba9433970d646e20a8cdd44934)。未在后续验证中重复下载规范。

[positions.py](../positions.py) 由 [positions 作业](../../../../.github/workflows/nas-authoring-34.yml)运行。protoc 37.1 分开编译上轮与本目录，生成描述符、Python 类与 pyi。全量比较文件和结构的描述符，449 个旧业务结构定义本身一致，另 20 个按变更清单检查，新增 105 个。结构定义一致不保证嵌套子定义也一致。两版逐字段检查 PB 往返、显式默认值和分支存在性。对三处重组，由旧类和独立协议布局生成预期字节，候选用描述符读取并重编，投影回旧结构比较。协议样本仅用于试验，未引入运行时代码。

| 范围 | 结果 |
|---|---|
| Payload | 512 组双项样本，覆盖 256 种首字节，17,920 个截断。含零项、像 IE 的尾部、跨项越界与 16 种写入冲突 |
| QoS | 316 组，7,370 个截断。128 个有结构样本的头，另 128 个检查未分配操作或数量冲突 |
| SOR | 1,024 组，56,704 个截断。224 个可选臂头字节，32 个无匹配臂，64 对确认备用码，64 个非整项反例 |
| 三个低位长度 | 17 × 16 × 16 = 4,352 组，1,139 个截断，15 个 c0 越界值。只比较旧长度与字节数相符的输入 |
| 三个逻辑计数域 | TAI 和服务区 352 组，扩展拒绝 32 组，含接收别名、连续范围、定时器和缩短一字节的反例 |
| 设备标识 | 256 个头按原图取边界，128 个与旧解释不同 |

下载 nas-positions 工件查看两版 .proto、bindings、docs.json、vectors.json 和 results.json。原三处只统计带外框的逐字节截断，合计 81,994 个。附加域使用独立字节向量，未按所有旧 PB 的非法组合做兼容承诺。

**验证范围。** 原 173 个地理形状码样本不计入本轮 SOR 头部统计。测试限定了部分子内容，例如 match-all 过滤器、单 SST 拒绝项、空 CMCI 和指定的可选尾部。片段探针按这些样本的剩余边界读取条件字段，不能作为通用条件求解器使用。未证明所有 PDU、保留类型的过程处置、能力条件、错误顺序、资源预算或事务回滚等价。两份试验稿均不直接交给冻结加载器。
