# NAS Schema · Protobuf Editions 2023

[全部消息](nas.proto) · [全部 IE 和辅助类型](nas_ies.proto) · [常用类型](nas_types.proto) · [协议枚举](nas_numbers.proto) · [现有 NAS 选项子集](nas_options.proto)

**[固定库和 ASN.1 阅读稿](parameter-trials.md#instances)** · [公共类型库试稿](../../experiments/poc/nas-authoring-34/instances/nas_types.proto) · [带 SEQUENCE、CHOICE、SEQUENCE OF 注释的完整 .proto 工件](https://github.com/odango-chan/jiesheng-codec/actions/runs/53162692938/artifacts/18410602428)。在 out-pb/trials/asn-reading/source 下阅读。三个术语只作说明，保留原生关键字及 Python 业务名。

**[公共构造、SIZE、范围和 CHOICE 的四版试验](parameter-trials.md)** 对照六类语义、149 处约束、五套 Python 绑定与编解码证据。试验均未替换本目录的源文件。

**[派生长度、计数和选择码能否省略](derived-slots.md)** 包含 29 类、264 处逐项索引，分开验证结构推导和依赖外框名称的写法。另列 NR CGI 数量上限缺口。原稿不依赖任何试验脚本。

**[公共类型、备用位和外框审计](slot-costs.md)** 对照 75 个公共类型、121 处备用、14 类外框及三版临时稿，列明 QoS 反例与服务级 AA 的 UAS 位序缺口。这五份源文件仍为原稿，试验未写回。

[Draft #68](https://github.com/odango-chan/jiesheng-codec/pull/68) 的直接作者稿。**维护这五个 .proto 文件即可**。从本目录运行 protoc，无需生成输入、ASN.1 编译器、配置表或旧规则库。ASN.1 只提供值与约束的设计思路。[旧版 Protobuf](../NAS-Authoring/README.md) 供反查。[原生 ASN.1 实验](https://github.com/odango-chan/jiesheng-codec/commit/9c88e12fc0399483fcb2d1b450c3046c1adcf251) 留在历史提交。正式 RC1 示例和运行时保持原样。

```sh
mkdir -p out
protoc -I. --include_imports --descriptor_set_out=out/nas.pb \
  --python_out=out --pyi_out=out *.proto
```

Actions 使用 protoc 37.1，并显式提供发行包中 descriptor.proto 的 include 目录。Python 从 nas_pb2 导入消息，从 nas_ies_pb2 导入 IE。运行生产 Load 的准入条件没有改变。

## 先读几个完整结构

| 入口 | 设计选择 |
|---|---|
| [鉴权请求](nas.proto#L10) 和 [KSI](nas_ies.proto#L642) | 头字段按协议高位到低位排列。Boolean 和 UInt3 合成半字节。M/C/O 给出使用位置和外框 |
| [QoS Rule](nas_ies.proto#L2059) | oneof 给出互斥操作。操作码从 OperationKey 取，DQR 留在同字节。创建有两个必需尾成员，删除无尾，修改的可选尾先出现优先级。PositiveCount4 排除空的添加和删除列表 |
| [SOR](nas_ies.proto#L1145) 和 [扩展 VLAN](nas_ies.proto#L2265) | 形状码 0 有意义。多边形点数下限 3。扩展 VLAN 的两个条件槽区分缺席、显式零和 false，指示位仍需独立的协议解释 |
| [ePCO](nas_ies.proto#L1972) 和 [服务级 AA](nas_ies.proto#L2395) | 具体的外框消息仅由标识、长度和载荷组成。上下行 0023H 的长度宽度不同。AA 的 70H 用两字节长度，A- 共享半字节，其他五种已知项用一字节长度 |
| [Extended LADN](nas_ies.proto#L1677) 和 [N3QAI](nas_ies.proto#L2964) | Size8 只量紧邻目标，Length8 量本地后缀。N3QAI 按物理项计数，丢弃项不能从已读计数中减去 |
| [QoS Flow](nas_ies.proto#L2321) 和 [Remote UE ID](nas_ies.proto#L2722) | 两个 GFBR 臂载荷类型相同，枚举码独立。Remote UE ID 的父级联合判别还不能从子结构恢复 |

## 写法和限制

1. message、oneof、repeated 分别承载 SEQUENCE、CHOICE、SEQUENCE OF。PB 序列化顺序不决定 NAS 位序。按描述符声明顺序读结构，PB 字段号不充当 IEI、判别值或位置。
2. Boolean、UIntN、BitN 分别表示 BOOLEAN、受限非负 INTEGER 和定长 BIT STRING。CodeN 是协议枚举的作用域。OctetsN 表示固定长度。包装值外层存在而内层缺失不能默认为零。生成类不自动检查位宽。
3. LengthN、SizeN、CountN 等空消息是**只有一个可能值的物理位置**。不向调用者开放第二份长度、计数或选择码。空消息本身不执行派生。长度从前缀字节之后开始。CountN 取随后第一张列表，允许跨过标量。发送前仍须验证唯一来源、适用条件、范围和完整消费。
4. 选择臂用明确的枚举符号对齐。局部 OperationKey 的 OPERATION_CREATE 对应 operation.create。已有同级枚举可复用时，枚举类型前缀后面使用同样的组名和臂名。只有完整符号和数值都唯一时才成立。重命名要联动复核。此约定、单位与边界属于 [Language V1 修订提案](../../docs/engineering/language/encoding-rules.md#direct-pb-transfer)。PB 不提供 NAS 调度。未对应的臂不自动视为兜底。
5. nas_options.proto 只保留 MESSAGE、IE、M、C、O、SEND 的已有子集。未增加布局或判别参数。内部 C/O 仅保留原有成员的角色。旧 COMPONENT 位置没有改挂别的选项。全稿不用 STRUCTURE、COMPONENT 或 nas_rules.proto。没有将业务注释编译进规则。

## 差分证据

[工作流](../../.github/workflows/nas-authoring-34.yml) 的 protobuf 作业先独立编译这五份源，验证生成类和有限线缆样本，再用隔离描述符池对比旧稿。[全图检查](../../experiments/poc/nas-authoring-34/protobuf_author.py) 和 [有限样本](../../experiments/poc/nas-authoring-34/pb_witnesses.py) 只用于审计。下载 nas-protobuf-review 工件，在 out-pb/bindings 查看 Python、存根与描述符，在 out-pb/review 查看 members.csv、roots.csv、choices.csv、notes.csv 和汇总 JSON。报告不参与编译。

| 对照 | 结果与口径 |
|---|---|
| 业务结构 | 58 个消息、178 个 IE、238 个辅助结构。39 组 oneof、183 个臂、100 个 repeated。旧稿 1,973 个成员和其中 553 个 COMPONENT 位置逐一对齐 |
| 真实成本 | 新稿业务结构含 2,093 个字段，其中备用区占 121 个。14 个具体外框另含 40 个字段。75 个公共类型、99 个命名数域，另有 18 个局部选择枚举。删除标注并未减少所有声明 |
| 展开路径 | 同一 58 个入口和 6 个 IE 种子，折叠外框并扣除备用区得到 9,212 条，旧稿 9,238 条。服务级 AA 归并外框净少 26 条。计入备用区则有 9,950 条，仍把外框作为一个结构位置 |
| 原始事实 | 670 个消息成员的 M/C/O 与 20 条 SEND 载荷逐项对照。683 个格式、377 个 IEI、77 个显式判别码、32 个计数绑定。372 处旧位宽中 370 处直接吻合，AA 标识改为逐臂宽度，5GSM 备用区从固定 80 位改为可变尾部 |
| 复用旧审计 | [长度记录](../../docs/archive/through-m/length-boundary-v8.csv) 核对 65 个后缀和 13 个单项测量。与 [历史选择](../../docs/archive/through-m/choices-v8.csv) 交叉比对。只换 PB 号不影响 GFBR 键。分别改动添加操作计数下限、QoS 长度宽度、下行 ePCO 外框、GFBR 键可区分 |
| 局部线缆样本 | 17 个无可选 IE 的鉴权消息。QoS 632 组经真实 Python 类原样回写、904 组拒绝，另拒绝 600 个截断。AA 16 个外框，ePCO 只测 0023H 两方向。SOR 256 个头中 173 个可定界。VLAN 256 字节形成 27 个规范值。N3QAI 720 个未知项后跟 5QI 的样本，4,800 个截断拒绝 |

## 哪些仍不能认定等价

- 164 个选择臂可找到一个数值键，**仍须验证键的来源和适用条件**。余下 19 个包括 Remote UE 的 7 个复合条件、移动身份及 SUCI 的 3 个多值条件、9 个公共转交或剩余分支。不能凭声明顺序猜出方向和未知项动作。
- members.csv 的 unproven 记录未逐属性比较的内容。371 个仍在原位置的旧标注至少有一项未直接比较。数字代表检查覆盖，不能据此认定 371 处语义差异。notes.csv 列出仅供人读的标注位置。部分 SIZE 有 IE 或计数类型提供独立证据，其他区间、列表非空、条件组合与连续可选字节仍有缺口。修改注释不会改变描述符。
- [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) §§9.11.2.10、9.11.4.13、9.11.4.36 分别核对 AA、QoS 和 N3QAI。沿用 [条款定位](https://github.com/odango-chan/jiesheng-codec/actions/runs/53150768916/job/164589203612) 与 [过程和字段原文](https://github.com/odango-chan/jiesheng-codec/actions/runs/53150867124/job/164589514686)。Alternative NSSAI 和 SOR-CMCI 可携带空内容，要结合使用位置判断。未知参数跳过后重编码可缩短。VLAN 依图取 bit 6/5，正文冲突未裁决。
- [TS 24.008 表 10.5.154](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 和 [TS 23.032 表 2a](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21) 支持所测外框和形状尺寸。未证明完整接收域、数值约束、首错、恢复、预算和发布等价。未替换生产 Schema，未改 Rust。
