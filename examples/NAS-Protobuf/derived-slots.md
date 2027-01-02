# #68 · 派生长度、计数、选择码能否从 Protobuf 中省略

> 本页保留迁移前的计数和结论。源码行号指向旧稿，现行作者稿见 [README](README.md)。

[五份源文件](README.md) · [上轮审计](slot-costs.md) · [29 类汇总](#逐类统计) · [264 处源码和协议索引](#逐项索引) · [试验程序](../../experiments/poc/nas-authoring-34/derived_slots.py) · [Actions 日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53159500311/job/164616619214) · [四份试稿与逐项证据](https://github.com/odango-chan/jiesheng-codec/actions/runs/53159500311/artifacts/18409636594)

## 结论

**不建议把 138 处派生信息全部删掉。** 可以让调用者不填第二份长度、计数或键值。解码端依然要先知道在哪里读几位、读到哪里停、零是否有效、遇到未知项后怎么办。Protobuf 的字段号和默认值没有提供这些事实。当前空消息的类型身份与声明位置实际承担了一部分语言语义。

本轮保持 [0d9187e3 的作者稿](https://github.com/odango-chan/jiesheng-codec/tree/0d9187e3d3b3932d707c2a4ef6cc92b81b9c9361/examples/NAS-Protobuf) 不动。候选全部使用 Editions 2023 的原生语法。没有新增 Option、独立配置或运行时规则表。下列规则全是供评审的试验假设。当前 Language V1 和 Rust 均未采用。

| 临时稿 | 空类型 | 空字段引用 | 其中长度 / 计数 / 选择码 | 固定值 | 源码字节 | Python 存根字节 |
|---|---:|---:|---:|---:|---:|---:|
| 原稿 | 29 | 264 | 91 / 32 / 15 | 126 | 223,080 | 669,205 |
| shape · 结构及候选公共约定 | 24 | 246 | 84 / 25 / 13 | 124 | 222,381 | 665,030 |
| frames-only · 只认已有外框名称 | 27 | 238 | 78 / 32 / 2 | 126 | 222,519 | 664,854 |
| frames · 两者叠加 | 21 | 220 | 71 / 25 / 0 | 124 | 221,799 | 660,588 |
| no-prefix · 全删派生位置的反例 | 12 | 126 | 0 / 0 / 0 | 126 | 编译及 PB 对照 | 描述符丢失信息 |

- shape 少写 18 处，含 **16 处派生信息和 2 处固定零**，影响 113 次展开。为此试验用了九种判断，部分只命中一个局部结构。不能据此把这九种判断加入通用语言。
- frames-only 少写 26 处，影响 622 次展开。代价是把 14 个已有类型名变成有编码含义的名字。给判定器传入中性拼写，26 个事实全部失去来源。保留命名的分支只适合演示成本。
- 合并最多省 44 处，含 42 处派生和 2 处固定零。剩余 96 处派生为 **71 处长度与 25 处计数**。这个数量只适用于本次试验。
- 不叠加上轮 40 个高位补零、9 个未引用类型或 19 处 bytes 试验。上轮发现的 UAS 高位缺口仍在。原稿的 126 处常量包括 121 个 SpareN、2 个 Zero4 和 3 个非零常量。与上轮按字段名筛选的 121 个 spare_region 集合不同。

## 从 ASN.1 值语义推到 NAS 字节

| 值层能给什么 | 编码时还需要什么 | 原生 PB 能保留什么 |
|---|---|---|
| OCTET STRING 的 SIZE 或 SEQUENCE 实际长度 | 计量对象、单位、起止边界、前缀宽度及是否出现 | bytes、子消息、已有 IE 定界和顺序 |
| SEQUENCE OF 的项数及 SIZE | 项数、内容字节数或直到容器末尾，是否含偏移，物理项与保留项的区别 | repeated 保留顺序和元素，空列表无独立 Presence |
| CHOICE 选择了哪一臂 | 键的数值、位置、位宽、方向、共同前缀和未知项 | oneof 保留臂身份。已有枚举能提供部分数值映射 |
| 受约束 INTEGER、单值或定长 BIT STRING | NAS 是否实际传这些位以及传输宽度 | Boolean、UIntN、BitN 这类有值包装仍有用途 |

不能将 PER 的最少位宽直接套到 NAS，也不能用 PB 自身 length-delimited 的 varint 代替 NAS 长度。已有 M/O/C 标明的消息层 TLV、LV、TLV-E 等外框继续由公共格式处理。这里讨论的是这些外框内部的局部结构。

### 长度 · 能量出总长，未必知道从哪里量

沿用上轮 65 个局部后缀、13 个单项目标与 13 个嵌套外框的分类。后缀仍要服从共享字节的起算位置。单项的下一个字段可以还有其他兄弟项。Extended LADN 的三个 Size8 不能都改成量到末尾。

- [§9.11.3.46](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=963) 和 [§9.11.3.75](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1007) 的两处 Length4 占高半字节，低半字节是 cause，长度从下一字节开始量。shape 试验只对列表元素中首个低四位枚举后接定宽整字节且无列表的形状补入。若量入 cause，多出四位。若低位枚举后接列表，可能反而要读计数。
- [§9.11.3.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=955)、[§9.11.4.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1054)、[§9.11.4.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1060)、[§9.11.4.36](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1107) 给出 5 个一字节标识和一字节长度的局部记录。试验匹配重复项中 Code8 加 bytes，或 Code8 加 CHOICE 且所有父列表前都有其他字段。后一条件不能证明长度宽度，给另一种列表前插字段就可能误判，建议保留明确的外框。
- [§9.11.4.34 图 4–6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1103) 的 ECS 外层列表和内部 PLMN 都使用三字节长度，内部 ECSP 标识用两字节。即便整个 IE 不超过 65,535 字节也不能缩成两字节。按 1、2、254、255、256 字节做嵌套边界对照，三层均精确停在哨兵前，缩短外层均错位。
- [§9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=975) 的 SOR 列表有条件长度。不存在与空序列可能对应不同的前缀。5 个带 C 的长度位置全部保留，未用空串或空列表猜测。

### 计数 · 100 个列表只有 32 个绑定显式计数

其余 68 个只表示没有绑定这七类空计数类型。其中仍可能有字节长度、其他显式值、跨层关系或容器终点。不能统一在每个 repeated 前放 Count8。

| shape 的计数假设 | 位置 | 如何反查 |
|---|---:|---|
| 前置高半字节 | 1 | [Payload container entry](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=955) 的低四位给出类型，高四位量随后 optional IE 个数。中间隔着类型 |
| 标志后的低位 | 2 | [Mapped EPS](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1056) 的 E 位后剩 4 位，[QoS flow](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1063) 剩 6 位。试验要求前段无条件定宽，最后一项是列表 |
| 共享操作头 | 2 | [QoS](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072) 的创建和替换可空。使用同组非空臂保留的四位宽度，另外两个没有列表的臂填固定零 |
| 连续两个列表 | 2 | [N3QAI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1107) 的两组列表各有一个八位计数。这是协议给定的事实，单凭“相邻”无法推广 |

N3QAI 未知项仍需按线上项数走完，跳过后再编码按保留项计数。720 个恢复样本中线上 2 项变成 1 项。把编码时的 len(repeated) 当作解码时的已读项数，会消耗下一区域。

**新发现的约束缺口**。[§9.11.3.100](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1035) 的 NR CGI 数量占两字节，当前版本限 1..300。[原稿](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1740) 的 PositiveCount16 只把测量域缩到 1..65,535。上限 300 在注释里。试验用真实生成类回写 0、1、299、300、301 个占位元素。0 和 301 均能过 PB，301 也能过正数及位宽检查。这项只验证数量，未构造合法 NR CGI 内容，也未证明生产编码器会接受 301 项。应把 300 作为独立域约束跟踪，避免再增加专用空类型。

另有 13 处需要保留下限证据，含 12 个 PositiveCountN 和一个 Min3Count4。5 个条件计数也不能靠 repeated 区分缺席与空列表，例如 [QFIPI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1112)。其余保留的 7 处是普通计数。三组共 25 处，均与 7 处试验删除的计数互斥。

### 选择码 · 可以共用头部，不能猜测取值

[QoS 规则头](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2059) 仍保留 Length16、Boolean、oneof 和 OperationKey。以仍显式的 PositiveCount4 确定共同低四位，用一个 DQR 位和一个八位头部推出高三位。公共约定还要明确键放在标志之前。按 [图和操作表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1071)，操作 1、4 允许 0..15，3、5 要求 1..15，2、6 固定零。删除规则的局部样本为 `01 00 01 40`，DQR 前移会变为 `01 00 01 20`。删除或变更所有独立宽度依据都不能继续沿用这次推导。

SOR 的 ShapeKey 给出数值，Polygon 的 Min3Count4 和首字节约定共同确定高四位。沿用 [TS 23.032 表 2a](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21) 的长度对照，256 个头中 173 个可定界。对固定形状，低半字节的接收处置仍未完全验证。

13 个外框选择码只有在依赖现有 LV、TV4、TLV、TLVE、WideTLV、WideTLVE 这组名称时才全部消失。外框试验另外去掉 13 个长度。实际采用会让大小写、名字边界和重命名变成编码合同。例如 WideTLVEpcoSupportIndicator 是 WideTLV 加 Epco 开头的类型。[TS 24.008 表 10.5.154](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 的 0023H 在两个方向有不同长度宽度，依靠数值键本身不能决定。

## 反向验证与否决条件

1. 直接从五份原稿构造删除试验，分别运行 protoc 37.1 和独立 Python 进程。回推只读候选描述符。推导时没有读取原字段号空洞、注释、旧坐标或逐字段白名单。保留枚举匹配、声明顺序和既有选项。外框试验单独允许使用类型拼写。
2. 对三份正向候选，比较 474 个业务结构及 14 个外框的有序投影，连同普通字段、类型、Presence、选项、oneof 和枚举数值。全部 488 份一致。按 58 个消息和 6 个种子复算 10,924 次展开，回推后的空位置为长度 629、计数 166、选择码 311、常量 805。删除的空字段的名称、PB 身份与其可写的显式空对象不在这个等价关系内。生成类 API 已变化。
3. no-prefix 单独删除 17 类、138 处。protoc、导入、PB 往返都能通过。将原稿的这 138 个字段逐一替换为不同宽度或不同下限的同类类型，再擦除派生字段，138 次所属消息描述符都与无变异的擦除结果相同。该试验证明投影有信息损失，未把所有变异当作合法协议。
4. 按局部结构分组后，20 个无消息选项的单 bytes 结构既有裸载荷，也有短长前缀和带标识外框。70 个单 repeated 结构里 40 个无该类前缀，30 个分属七类测量。6 个 Code8 加 oneof 的结构中 3 个无长度、2 个一字节长度、1 个两字节长度。分组忽略业务类型身份，仅用于否决统一默认值。
5. 每版额外检查 512 个低位计数头、512 个高位长度头、256 个高位计数头、1,280 个参数长度、3,835 个截断位置、25 个相邻列表边界以及 ECS、NR CGI 的数量或前缀。它们是局部定界检查，未宣称任意头与载荷均合法。
6. 复用上轮鉴权 17、QoS 回写 632 / 拒绝 904 / 截断 600、ePCO 双向、AA 16、SOR 与 VLAN 各 256、N3QAI 恢复 720 / 截断 4,800 的样本与判据。三份候选结果相同。旧审计中的 19 个非单键臂、371 处未逐属性比较的标注、VLAN 图文冲突、接收未知项、首错、预算和回滚未因此闭合。**结论限于全量结构对照和局部编解码，不构成全域双向等价证明。**

## 评审建议

保留当前公共类型的值语义。优先评审共享首字节中有独立位宽证据的推导。不要为了删除一处声明引入一种判断。相邻列表、父级位置、名称前缀只保留为成本对照。遇到多个合法解释，继续显式标明最少的独立信息。避免把解释委托给按类型名分派的 Rust、注释解析器或新 Option。

## 逐类统计

结构和外框两列互斥，保留列按两种试验叠加后的数量计算。条件列是引用中的子集，不能累加。点击类型可查看全部使用位置。

| 类型 | 引用 | 结构试验 | 外框名 | 保留 | 条件 C |
|---|---:|---:|---:|---:|---:|
| [Length4](#length4) | 2 | 2 | 0 | 0 | 0 |
| [Length8](#length8) | 45 | 5 | 8 | 32 | 1 |
| [Length16](#length16) | 29 | 0 | 5 | 24 | 0 |
| [Length24](#length24) | 2 | 0 | 0 | 2 | 0 |
| [Size8](#size8) | 11 | 0 | 0 | 11 | 2 |
| [Size16](#size16) | 2 | 0 | 0 | 2 | 2 |
| [Count4](#count4) | 4 | 4 | 0 | 0 | 0 |
| [Count6](#count6) | 1 | 1 | 0 | 0 | 0 |
| [Count8](#count8) | 14 | 2 | 0 | 12 | 5 |
| [PositiveCount4](#positivecount4) | 2 | 0 | 0 | 2 | 0 |
| [PositiveCount8](#positivecount8) | 9 | 0 | 0 | 9 | 0 |
| [PositiveCount16](#positivecount16) | 1 | 0 | 0 | 1 | 0 |
| [Min3Count4](#min3count4) | 1 | 0 | 0 | 1 | 0 |
| [Selector3](#selector3) | 1 | 1 | 0 | 0 | 0 |
| [Selector4](#selector4) | 2 | 1 | 1 | 0 | 0 |
| [Selector8](#selector8) | 6 | 0 | 6 | 0 | 0 |
| [Selector16](#selector16) | 6 | 0 | 6 | 0 | 0 |
| [Zero4](#zero4) | 2 | 2 | 0 | 0 | 0 |
| [Fixed30](#fixed30) | 1 | 0 | 0 | 1 | 1 |
| [One1](#one1) | 1 | 0 | 0 | 1 | 0 |
| [Ones4](#ones4) | 1 | 0 | 0 | 1 | 0 |
| [Spare1](#spare1) | 20 | 0 | 0 | 20 | 2 |
| [Spare2](#spare2) | 16 | 0 | 0 | 16 | 0 |
| [Spare3](#spare3) | 17 | 0 | 0 | 17 | 0 |
| [Spare4](#spare4) | 25 | 0 | 0 | 25 | 1 |
| [Spare5](#spare5) | 13 | 0 | 0 | 13 | 2 |
| [Spare6](#spare6) | 17 | 0 | 0 | 17 | 0 |
| [Spare7](#spare7) | 11 | 0 | 0 | 11 | 0 |
| [Spare8](#spare8) | 2 | 0 | 0 | 2 | 0 |
| 合计 | 264 | 18 | 26 | 220 | 16 |

## 逐项索引

[原文定位](https://github.com/odango-chan/jiesheng-codec/actions/runs/53158837234/job/164614523857) 使用 TS 24.501 V19.6.2，92 个关联 IE 条款均找到标题。[原图和计数复核](https://github.com/odango-chan/jiesheng-codec/actions/runs/53159387634/job/164616257958) 核对共享字节、NR CGI 和 ECS。点击条款打开 PDF 起始页。来源按沿引用关系最近的 IE 归类，共用结构会有多个来源。标题命中仅用于定位，不代表全部收发行为已经核实。

工件 review 目录包含 derived-slots.csv、derived-types.csv、derived-lists.csv、derived-roots.csv、derived-collisions.csv 和 derived.json。trials 下的 shape、frames-only、frames、no-prefix 包含各自源文件、描述符、生成类与检查记录。所有实验文件均不参与生产加载。

### Length4

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [RejectedNssaiEntry.length_of_rejected_snssai](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L875) | 结构试验 | [9.11.3.46](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=963) |
| [ExtendedRejectedNssaiRejectedSnssai.length_of_rejected_snssai](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1422) | 结构试验 | [9.11.3.75](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1006) |

### Length8

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [CagInformationListEntry.length_of_entry_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L470) | 保留 | [9.11.3.18A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=922) |
| [CipheringDataSet.length_of_tais_list](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L535) | 保留 | [9.11.3.18C](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=928) |
| [LadnInformationEntry.length_of_tracking_area_identity_list](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L610) | 保留 | [9.11.3.30](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=942) |
| [MappedSnssaiContent.length_of_mapped_snssai_content](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L632) | 保留 | [9.11.3.31B](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=944) |
| [SnssaiValue.length_of_snssai_value](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L682) | 保留 | [9.11.3.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=948) |
| [OperatorDefinedAccessCategoryDefinition.length_of_definition_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L698) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [OperatorDefinedDnnValue.dnn_value_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L732) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [OperatorDefinedOsAppId.os_app_id_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L743) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [OperatorDefinedSnssaiValue.snssai_value_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L753) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [PayloadContainerEventNotificationIndicator.length_of_event_notification_indicator](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L779) | 结构试验 | [9.11.3.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=953) |
| [PayloadContainerOptionalIe.length_of_optional_ie](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L798) | 结构试验 | [9.11.3.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=953) |
| [SorPlmnAccessTechnologyList.length_of_plmn_id_and_access_technology_list](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1018) | 保留 · C | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorCmciDnnCriterion.dnn_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1055) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [NssrgValuesForSnssai.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1492) | 保留 | [9.11.3.82](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1014) |
| [NsagEntry.length_of_nsag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1570) | 保留 | [9.11.3.87](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1022) |
| [NsagSnssaiList.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1578) | 保留 | [9.11.3.87](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1022) |
| [NsagSnssai.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1583) | 保留 | [9.11.3.87](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1022) |
| [NsagTaiList.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1589) | 保留 | [9.11.3.87](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1022) |
| [EmbeddedSnssai.length_of_snssai_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1697) | 保留 | [9.11.3.97](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1031)、[9.11.3.100](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1034)、[9.11.3.103](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1039)、[9.11.3.101](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1036)、[9.11.3.108](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1042) |
| [SnssaiTimeValidityEntry.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1761) | 保留 | [9.11.3.101](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1036) |
| [SnssaiTimeValidityBlock.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1767) | 保留 | [9.11.3.101](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1036) |
| [SnssaiTimeValidityWindow.length_of_time_window](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1772) | 保留 | [9.11.3.101](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1036) |
| [PartialNssaiTrackingAreaIdentityList.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1801) | 保留 | [9.11.3.103](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1039) |
| [Aun3DeviceSecurityKey.length_of_key_content](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1829) | 保留 | [9.11.3.107](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1042) |
| [OnDemandNssaiInformation.length_of_information](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1839) | 保留 | [9.11.3.108](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1042) |
| [EpsParameter.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2050) | 结构试验 | [9.11.4.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1053) |
| [PacketFilter.length_of_packet_filter_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2141) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [RtpMultiplexedMediaIdentificationInformationEntry.length_of_value_part](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2281) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [MidIdentificationTag.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2296) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [QosFlowParameter.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2323) | 结构试验 | [9.11.4.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1059) |
| [Tmgi.length_of_tmgi_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2375) | 保留 | [9.11.4.30](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1091)、[9.11.4.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1093) |
| [Non3gppDevice.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2521) | 保留 | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [RemoteUeContext.length_of_remote_ue_context](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2712) | 保留 | [9.11.4.29](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1087) |
| [MbsTaiList.length_of_mbs_tai_list_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2817) | 保留 | [9.11.4.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1093) |
| [NrCgiList.length_of_nr_cgi_list_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2822) | 保留 | [9.11.4.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1093) |
| [EcsFqdnAddress.length_of_fqdn_value](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2884) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |
| [N3qaiParameter.length_of_parameter_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2966) | 结构试验 | [9.11.4.36](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1106) |
| [LVBytes.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3067) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052)、[9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [WideTLVEpcoSupportIndicator.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3068) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVOctets4.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3069) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [TLVServiceLevelDeviceId.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3074) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVServiceLevelAaServerAddress.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3075) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVServiceLevelAaResponse.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3076) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVServiceLevelAaPayloadTypeIndicator.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3077) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVServiceLevelAaServiceStatusIndication.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3080) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |

### Length16

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [PayloadContainerEntry.length_of_entry](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L789) | 保留 | [9.11.3.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=953) |
| [SorCmci.length_of_sor_cmci_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1039) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorCmciRule.length_of_sor_cmci_rule_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1044) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorSnpnSi.length_of_sor_snpn_si_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1065) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorSnpnList.length_of_list_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1074) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorGinList.length_of_list_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1079) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorSnpnSiLs.length_of_sor_snpn_si_ls_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1091) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorSnpnInfoList.length_of_list_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1100) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorGinInfoList.length_of_list_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1105) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorSnpnInfo.length_of_snpn_info](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1110) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [UeParametersUpdateDataSet.length_of_data_set](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1266) | 保留 | [9.11.3.53A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=992) |
| [ExtendedCagInformationListEntry.length_of_entry_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1529) | 保留 | [9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1017) |
| [ExtendedCagIdWithAdditionalInfo.length_of_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1547) | 保留 | [9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1017) |
| [RelayKeySuciUeId.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1611) | 保留 | [9.11.3.89](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1024) |
| [Type6IeContainerEntry.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1708) | 保留 | [9.11.3.98](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1032) |
| [SnssaiLocationValidityEntry.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1734) | 保留 | [9.11.3.100](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1034) |
| [MappedEpsBearerContext.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2040) | 保留 | [9.11.4.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1053) |
| [QosRule.length_of_qos_rule](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2070) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |
| [EcsGeographicalValidityContents.length_of_spatial_validity_condition_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2893) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |
| [EcsTrackingAreaValidityContents.length_of_spatial_validity_condition_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2898) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |
| [EcsCountryWideValidityContents.length_of_spatial_validity_condition_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2903) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |
| [EcsEcspInformation.length_of_ecsp_identifier_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2944) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |
| [ProtocolDescriptionEntry.length_of_protocol_description](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3009) | 保留 | [9.11.4.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1113) |
| [RtpPayloadInformationList.length_of_rtp_payload_information_list](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3029) | 保留 | [9.11.4.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1113) |
| [WideTLVERequestedQosRules.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3070) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVERequestedQosFlowDescriptions.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3071) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVEBytes.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3072) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVEServiceLevelAaContainer.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3073) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [TLVEServiceLevelAaPayload.length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3078) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |

### Length24

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [EcsSupportedPlmnsInformationList.length_of_ecs_supported_plmns_information_list_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2933) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |
| [EcsSupportedPlmnInformation.length_of_supported_plmn_information_contents](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2938) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |

### Size8

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [CiotLocationServicesMessage.length_of_additional_information](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L511) | 保留 | [9.11.3.18B](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=924) |
| [LadnDnnValue.length_of_dnn_value](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L598) | 保留 | [9.11.3.29](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=941) |
| [LadnInformationEntry.length_of_dnn_value](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L608) | 保留 | [9.11.3.30](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=942) |
| [OperatorDefinedAccessCategoryDefinition.length_of_criteria](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L703) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [NssrgValuesForSnssai.snssai_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1493) | 保留 | [9.11.3.82](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1014) |
| [TnanInformation.tngf_id_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1660) | 保留 · C | [9.11.3.94](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1028) |
| [TnanInformation.ssid_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1662) | 保留 · C | [9.11.3.94](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1028) |
| [ExtendedLadnEntry.length_of_dnn_value](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1678) | 保留 | [9.11.3.96](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1030) |
| [ExtendedLadnEntry.snssai_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1680) | 保留 | [9.11.3.96](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1030) |
| [ExtendedLadnEntry.tai_list_length](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1682) | 保留 | [9.11.3.96](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1030) |
| [RemoteUeContext.length_of_remote_ue_id](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2716) | 保留 | [9.11.4.29](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1087) |

### Size16

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [ExtendedCagInformationListEntry.length_of_cag_id_list](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1536) | 保留 · C | [9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1017) |
| [ExtendedCagInformationListEntry.length_of_additional_info_list](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1538) | 保留 · C | [9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1017) |

### Count4

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [PayloadContainerEntry.number_of_optional_ies](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L790) | 结构试验 | [9.11.3.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=953) |
| [MappedEpsBearerContext.number_of_eps_parameters](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2044) | 结构试验 | [9.11.4.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1053) |
| [QosCreate.count](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2084) | 结构试验 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |
| [QosReplaceFilters.count](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2101) | 结构试验 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |

### Count6

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [QosFlowDescription.number_of_parameters](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2317) | 结构试验 | [9.11.4.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1059) |

### Count8

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [SorTimeValidityInformation.number_of_time_periods](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1122) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorGeographicalAreaDescriptions.number_of_geographical_area_descriptions](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1141) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorTaiOfPlmnList.number_of_tai_of_plmns](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1185) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorTaiOfSnpnList.number_of_tai_of_snpns](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1195) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [RtpMultiplexedMediaIdentificationInformation.number_of_entries](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2276) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [Non3gppDelayBudgetEntry.number_of_qfis](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2482) | 保留 · C | [9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [Ipv4ConnectionInformation.number_of_ipv4_port_ranges](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2548) | 保留 · C | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [Ipv6ConnectionInformation.number_of_ipv6_port_ranges](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2564) | 保留 · C | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [Ipv4v6ConnectionInformation.number_of_ipv4_port_ranges](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2575) | 保留 · C | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [Ipv4v6ConnectionInformation.number_of_ipv6_port_ranges](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2581) | 保留 · C | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [MbsSecurityContainer.number_of_mbs_security_keys_sets](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2833) | 保留 | [9.11.4.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1093) |
| [N3qaiEntry.number_of_qfis](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2954) | 结构试验 | [9.11.4.36](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1106) |
| [N3qaiEntry.number_of_n3qai_parameters](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2956) | 结构试验 | [9.11.4.36](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1106) |
| [RtpPayloadInformation.number_of_rtp_payload_types](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3035) | 保留 | [9.11.4.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1113) |

### PositiveCount4

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [QosAddFilters.count](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2095) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |
| [QosDeleteFilters.count](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2107) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |

### PositiveCount8

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [OperatorDefinedDnnCriteria.number_of_dnn_pairs](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L727) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [OperatorDefinedOsAppCriteria.number_of_app_ids](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L737) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [OperatorDefinedSnssaiCriteria.number_of_snssai_pairs](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L748) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [PayloadContainerEventNotification.number_of_event_notification_indicators](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L773) | 保留 | [9.11.3.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=953) |
| [PayloadContainerMultiplePayloads.number_of_entries](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L784) | 保留 | [9.11.3.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=953) |
| [SorTacList.number_of_tacs](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1205) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [ExtendedCagTimeValidityInformation.number_of_time_periods](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1556) | 保留 | [9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1017) |
| [UrspRuleEnforcementReport.number_of_connection_capability_identifiers](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2498) | 保留 | [9.11.4.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1112) |
| [RemoteUeContextList.number_of_remote_ue_contexts](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2707) | 保留 | [9.11.4.29](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1087) |

### PositiveCount16

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [SnssaiLocationValidityNsAos.number_of_nr_cgis](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1740) | 保留 | [9.11.3.100](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1034) |

### Min3Count4

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [SorPolygon.point_count](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1176) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |

### Selector3

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [QosRule.rule_operation_code](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2071) | 结构试验 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |

### Selector4

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [SorGeographicalAreaDescription.type_of_shape](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1159) | 结构试验 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [TV4ServiceLevelAaPendingIndication.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3079) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |

### Selector8

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [TLVServiceLevelDeviceId.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3074) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVServiceLevelAaServerAddress.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3075) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVServiceLevelAaResponse.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3076) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVServiceLevelAaPayloadTypeIndicator.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3077) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVEServiceLevelAaPayload.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3078) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |
| [TLVServiceLevelAaServiceStatusIndication.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3080) | 外框名 | [9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=874) |

### Selector16

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [WideTLVEpcoSupportIndicator.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3068) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVOctets4.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3069) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVERequestedQosRules.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3070) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVERequestedQosFlowDescriptions.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3071) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVEBytes.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3072) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [WideTLVEServiceLevelAaContainer.tag](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3073) | 外框名 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |

### Zero4

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [QosDelete.count](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2091) | 结构试验 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |
| [QosModifyWithoutFilters.count](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2113) | 结构试验 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |

### Fixed30

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [FiveGsMobileIdentity.guti_or_stmsi_fixed_bits](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L203) | 保留 · C | [9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) |

### One1

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [EpcoHeader.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1962) | 保留 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |

### Ones4

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [EcsMcc.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2915) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |

### Spare1

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [S1ModeToN1ModeNasTransparentContainer.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L75) | 保留 | [9.11.2.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=873) |
| [FiveGsIdentityType.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L196) | 保留 | [9.11.3.3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=896) |
| [FiveGsMobileIdentity.suci_spare_bit8](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L207) | 保留 · C | [9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) |
| [FiveGsMobileIdentity.suci_spare_bit4](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L208) | 保留 · C | [9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) |
| [FiveGsRegistrationResult.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L330) | 保留 | [9.11.3.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=910) |
| [PartialTrackingAreaIdentityList.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L365) | 保留 | [9.11.3.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=913) |
| [ControlPlaneServiceType.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L541) | 保留 | [9.11.3.18D](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=939) |
| [RequestType.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L888) | 保留 | [9.11.3.47](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=964) |
| [UeRadioCapabilityIdDeletionIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1375) | 保留 | [9.11.3.69](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1002) |
| [ExtendedRejectedNssaiPartialList.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1414) | 保留 | [9.11.3.75](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1006) |
| [PagingRestrictionPduSessionMasks.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1450) | 保留 | [9.11.3.77](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1010) |
| [ExtendedCagInformationListEntry.spare_region_2](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1534) | 保留 | [9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1017) |
| [ExtendedCagIdWithAdditionalInfo.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1549) | 保留 | [9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1017) |
| [IpHeaderCompressionConfiguration.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1923) | 保留 | [9.11.4.24](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082) |
| [MappedEpsBearerContext.spare_region_2](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2042) | 保留 | [9.11.4.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1053) |
| [QosFlowBinding.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2123) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |
| [QosFlowDescription.spare_region_3](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2315) | 保留 | [9.11.4.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1059) |
| [AllowedSscMode.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2600) | 保留 | [9.11.4.5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1051) |
| [PduSessionType.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2634) | 保留 | [9.11.4.11](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1059) |
| [SscMode.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2653) | 保留 | [9.11.4.16](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1079) |

### Spare2

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [AccessType.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L16) | 保留 | [9.11.2.1A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=869) |
| [FiveGsNetworkFeatureSupport.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L319) | 保留 | [9.11.3.5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=904) |
| [FiveGsUpdateType.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L391) | 保留 | [9.11.3.9A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=918) |
| [ConfigurationUpdateIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L459) | 保留 | [9.11.3.18](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=922) |
| [MicoIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L616) | 保留 | [9.11.3.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=943) |
| [NetworkSlicingIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L666) | 保留 | [9.11.3.36](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=947) |
| [NssaiInclusionMode.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L688) | 保留 | [9.11.3.37A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [OperatorDefinedAccessCategoryDefinition.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L701) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [PriorityIndicator.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1624) | 保留 | [9.11.3.91](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1026) |
| [PacketFilter.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2138) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [ExtendedVlanPcpDeiComponent.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2266) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [QosFlowDescription.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2311) | 保留 | [9.11.4.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1059) |
| [QosFlowIdentifierValue.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2488) | 保留 | [9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [Non3gppDevice.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2522) | 保留 | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [Ipv4v6ConnectionInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2569) | 保留 | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [ProtocolDescriptionFlags.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L3017) | 保留 | [9.11.4.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1113) |

### Spare3

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [IntraN1ModeNasTransparentContainer.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L50) | 保留 | [9.11.2.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=870) |
| [CiotLocationServicesMessage.spare_bits](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L510) | 保留 | [9.11.3.18B](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=924) |
| [CipheringDataSet.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L524) | 保留 | [9.11.3.18C](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=928) |
| [OperatorDefinedStandardizedAccessCategoryOctet.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L709) | 保留 | [9.11.3.38](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) |
| [SmsIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L962) | 保留 | [9.11.3.50A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=970) |
| [SorTransparentContainer.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L984) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [N5gcIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1392) | 保留 | [9.11.3.72](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1004) |
| [AdditionalConfigurationIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1404) | 保留 | [9.11.3.74](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1005) |
| [PayloadContainerInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1821) | 保留 | [9.11.3.106](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1041) |
| [LpWusStatus.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1874) | 保留 | [9.11.3.112](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1045) |
| [AlwaysOnPduSessionRequested.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1911) | 保留 | [9.11.4.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1051) |
| [RtpMultiplexedMediaIdentificationInformationEntry.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2282) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [ServiceLevelAaPendingIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2458) | 保留 | [9.11.2.17](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=880) |
| [AlwaysOnPduSessionIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2594) | 保留 | [9.11.4.3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1050) |
| [ControlPlaneOnlyIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2691) | 保留 | [9.11.4.23](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082) |
| [RemoteUeProtocolAndAddressInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2743) | 保留 | [9.11.4.29](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1087) |
| [ReceivedMbsInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2799) | 保留 | [9.11.4.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1093) |

### Spare4

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [FiveGsDrxParameters.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L190) | 保留 | [9.11.3.2A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=896) |
| [FiveGsMobileIdentity.mac_spare_bits](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L210) | 保留 · C | [9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) |
| [SuciImsiContent.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L271) | 保留 | [9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) |
| [CipheringDataSet.eutra_pos_sib_length_spare_bits](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L527) | 保留 | [9.11.3.18C](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=928) |
| [CipheringDataSet.nr_pos_sib_length_spare_bits](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L530) | 保留 | [9.11.3.18C](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=928) |
| [SorAdditionalParameters.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1028) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorSnpnIdentity.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1085) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [UeParametersUpdateDataSet.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1264) | 保留 | [9.11.3.53A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=992) |
| [NbN1ModeDrxParameters.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1398) | 保留 | [9.11.3.73](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1005) |
| [PagingRestriction.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1437) | 保留 | [9.11.3.77](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1010) |
| [ExtendedCagInformationListEntry.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1531) | 保留 | [9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1017) |
| [SnssaiLocationValidityNrCgi.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1746) | 保留 | [9.11.3.100](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1034) |
| [SnssaiTimeValidityRecurrence.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1779) | 保留 | [9.11.3.101](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1036) |
| [EpcoHeader.spare_region_2](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1963) | 保留 | [9.11.4.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1052) |
| [MappedEpsBearerContext.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2039) | 保留 | [9.11.4.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1053) |
| [PacketFilterIdentifier.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2129) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066) |
| [FlowLabelComponent.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2241) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [VlanIdentifierComponent.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2255) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [VlanPcpDeiComponent.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2260) | 保留 | [9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1066)、[9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [EpsBearerIdentityParameter.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2351) | 保留 | [9.11.4.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1059) |
| [MulticastMbsSessionInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2364) | 保留 | [9.11.4.30](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1091) |
| [ServiceLevelAaResponse.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2446) | 保留 | [9.11.2.14](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=878) |
| [PduAddress.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2608) | 保留 | [9.11.4.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1057) |
| [RemoteUeContext.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2713) | 保留 | [9.11.4.29](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1087) |
| [NrCgi.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2828) | 保留 | [9.11.4.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1093) |

### Spare5

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [FiveGsMobileIdentity.no_identity_spare_bits](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L211) | 保留 · C | [9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) |
| [FiveGsMobileIdentity.eui64_spare_bits](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L212) | 保留 · C | [9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) |
| [CiotSmsData.spare_bits](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L504) | 保留 | [9.11.3.18B](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=924) |
| [SorSnpnInfo.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1111) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorLocationAssistanceInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1131) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [UeParametersUpdateTransparentContainer.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1240) | 保留 | [9.11.3.53A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=992) |
| [UeParametersUpdateDisasterRoamingInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1277) | 保留 | [9.11.3.53A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=992) |
| [UeParametersUpdateProtectedHeader.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1291) | 保留 | [9.11.3.53A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=992) |
| [FeatureAuthorizationIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1813) | 保留 | [9.11.3.105](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1040) |
| [MaxNumberOfSupportedPacketFilters.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1906) | 保留 | [9.11.4.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1057) |
| [QosFlowDescription.spare_region_2](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2314) | 保留 | [9.11.4.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1059) |
| [Non3gppDeviceInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2508) | 保留 | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [EcsAuthenticationMethods.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2926) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |

### Spare6

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [Additional5gSecurityInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L405) | 保留 | [9.11.3.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=920) |
| [CagInformationListEntry.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L477) | 保留 | [9.11.3.18A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=922) |
| [SorSnpnSi.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1066) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [SorSnpnSiLs.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1092) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [UeStatus.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1342) | 保留 | [9.11.3.56](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1000) |
| [FiveGsAdditionalRequestResult.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1482) | 保留 | [9.11.3.81](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1013) |
| [TnanInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1657) | 保留 | [9.11.3.94](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1028) |
| [Aun3DeviceSecurityKey.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1827) | 保留 | [9.11.3.107](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1042) |
| [FiveGsmCapability.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1892) | 保留 | [9.11.4.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1046) |
| [EthernetHeaderCompressionConfiguration.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1938) | 保留 | [9.11.4.28](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1086) |
| [Non3gppDelayBudgetEntry.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2479) | 保留 | [9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110) |
| [Ipv4ConnectionInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2544) | 保留 | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [Ipv6ConnectionInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2557) | 保留 | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [ReattemptIndicator.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2659) | 保留 | [9.11.4.17](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1079) |
| [FiveGsmNetworkFeatureSupport.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2666) | 保留 | [9.11.4.18](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1080) |
| [FiveGsmCongestionReattemptIndicator.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2679) | 保留 | [9.11.4.21](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1081) |
| [EcsInformationIndicators.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2920) | 保留 | [9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1101) |

### Spare7

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [AdditionalInformationRequested.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L412) | 保留 | [9.11.3.12A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=920) |
| [SorLocationValidityInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1210) | 保留 | [9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) |
| [UeUsageSetting.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1336) | 保留 | [9.11.3.55](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1000) |
| [RelayKeyRequestParameters.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1602) | 保留 | [9.11.3.89](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1024) |
| [RanTimingSynchronization.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1668) | 保留 | [9.11.3.95](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1029) |
| [Non3gppAccessPathSwitchingIndication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1724) | 保留 | [9.11.3.99](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1033) |
| [Non3gppPathSwitchingInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1786) | 保留 | [9.11.3.102](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1038) |
| [Aun3Indication.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1807) | 保留 | [9.11.3.104](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1040) |
| [ExtendedFiveGmmCause.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1850) | 保留 | [9.11.3.109](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1043) |
| [EthernetConnectionInformation.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2586) | 保留 | [9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1117) |
| [MbsSecurityKeysSet.spare_region_1](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2838) | 保留 | [9.11.4.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1093) |

### Spare8

| 出现位置 | 试验处理 | 来源 IE 条款 |
|---|---|---|
| [S1ModeToN1ModeNasTransparentContainer.spare_region_2](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L79) | 保留 | [9.11.2.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=873) |
| [S1ModeToN1ModeNasTransparentContainer.spare_region_3](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L80) | 保留 | [9.11.2.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=873) |
