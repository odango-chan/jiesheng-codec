# NAS 完整评审稿 · LV、TLV 和 Count 的位宽

[58 个消息](nas.proto) · [178 个 IE 和内部结构](nas_ies.proto) · [基本类型](nas_types.proto) · [协议枚举](nas_numbers.proto) · [字段选项](nas_options.proto) · [列表和 CHOICE 选项](core/options.proto)

**16 位长度优先使用 TLV_E，有独立标签字段或不带标签时用 LV_E。** LV 和 TLV 默认 8 位，4 位、24 位长度才显式写 PREFIX_BITS。Count 单独定宽，默认 8 位。比较基线为 [0bfb5f96](https://github.com/odango-chan/jiesheng-codec/tree/0bfb5f960067e7a5ab44951dfe03350dde71e1c2/experiments/poc/nas-authoring-34/preview-converged)。本目录独立编译，不与历史选项库混用，未修改正式 Schema、Language V1 或运行时。

## 阅读顺序

### 一、字段与列表

| 当前层的 L | 本层带 IEI | 本层不再发标签 |
|---|---|---|
| 8 位 | TLV | LV |
| 16 位 | TLV_E | LV_E |
| 4 位或 24 位 | 本稿无此用例 | LV 加 PREFIX_BITS |

_E 已经确定 L 为 16 位，不能再写第二份宽度。检查时先看格式，再区分显式设置与未设置，不能用标量的默认 8 覆盖 _E。Count 不借用长度格式。

```protobuf
Abba abba = 7 [(M).format = LV];
AuthenticationParameterAutn authentication_parameter_autn = 9 [(O) = {iei: 0x20 format: TLV}];
EapMessage eap_message = 10 [
  (O) = {iei: 0x78 format: TLV_E size: {range: {max: 1500}}}
];
```

[AuthenticationRequest](nas.proto#L10) 的第三行保留外层 IEI。L 量 V 的字节数，位宽只影响 L。16 位能表示的最大值大于 1500，使用位置上仍需保留这一约束。

```protobuf
message EcsSupportedPlmnsInformationList {
  reserved 1;
  repeated EcsSupportedPlmnInformation supported_plmn_information = 2 [
    (M) = {format: LV PREFIX_BITS: 24},
    (codec.SEQUENCE_OF) = {format: LV PREFIX_BITS: 24}
  ];
}

message EcsSupportedPlmnInformation {
  reserved 1;
  Octets3 plmn_identity = 2;
  repeated bytes ecsp_information = 3 [(M).format = LV_E];
}
```

[ECS](nas_ies.proto#L3984) 两个 24 分别对应单项、整表，内部 ECSP 用 16。结构向量 `00 00 06 00 00 03 01 02 03` 中，外层 6 包含项级 L 的三个字节，内层 3 只量 PLMN。两处都没有标签。表的精确边界已知，不需要 FRAME 和 END。不能把外层宽度继承给内层。

```protobuf
repeated SorTimePeriod time_periods = 2 [(codec.SEQUENCE_OF).COUNT = {}];
repeated QosFlowParameter parameters = 8 [(codec.SEQUENCE_OF).COUNT.PREFIX_BITS = 6];
```

以上来自两个不同的声明位置。COUNT 缺席就不添加计数，COUNT 出现且不填宽度时占 8 位。显式位宽零无效，计数值零能否发送另由约束和过程决定。COUNT 数线上物理项，规则允许忽略某项时不能由接收后保留的列表反推原始计数。现有 NAS 用到了 4、6、8、16 位 Count，6 位必须保留。24 位 Count 仅做补充边界对照。

### 二、CHOICE 公共长度

```protobuf
message Type6IeContainerEntry {
  Code8.Type6IeContainerIei iei = 1;
  reserved 2;
  oneof value {
    option (codec.CHOICE).format = LV_E;
    ExtendedLadnInformation extended_ladn_information = 3;
    SnssaiLocationValidityInformation snssai_location_validity_information = 4;
    PartialNssai partially_allowed_nssai = 5;
    PartialNssai partially_rejected_nssai = 6;
    UnknownType6Ie unknown = 7;
  }
}
```

此处动态 IEI 已在前一个字段读取。整项是 TLV_E，oneof 只负责剩下的 LV_E。再写 TLV_E 会重复读取或发出标签。发送时只测量已选臂，接收时先检查 L 是否越过父界，再把同一段 V 交给已知臂或已授权的未知臂。长度本身不能决定如何处置未知码。

| 共同声明位置 | 臂数 | L |
|---|---:|---:|
| [UE 参数更新](nas_ies.proto#L1767) | 5 | 16 |
| [Type 6 容器](nas_ies.proto#L2401) | 5 | 16 |
| [QoS Flow 参数](nas_ies.proto#L3182) | 8 | 8 |
| [N3QAI 参数](nas_ies.proto#L4020) | 16 | 8 |

四个作用域各写一次，无需在 34 个臂上重复。相同 oneof 上不应再给每个臂添加相同的 L。真实协议若在 V 内另有 L，保留其独立范围。

### 三、共享字节

```protobuf
repeated RejectedNssaiEntry rejected_snssais = 1 [(M) = {format: LV PREFIX_BITS: 4}];
```

[普通](nas_ies.proto#L1295)和[扩展](nas_ies.proto#L1990) Rejected NSSAI 的第一个字节，高四位是 L，低四位是 cause。子结构从低四位开始读取，L 从下一字节起量 S-NSSAI。例如 `41 01 02 03 04` 中 L=4，cause=1，随后四字节归本项。禁止填充掉 cause，也不能把它加进 L。

**这是 NAS 共享字节的解释规则。** 4 位只给出了宽度，不能单独推出量哪一段。本试验只对已验证的两处使用这一约定，要求 L 从字节起点开始，第一成员固定占满余下半字节。若 L 前已消耗半字节，或者首成员和测量起点无法证明，不能照搬本规则。Count 紧跟位流，不按长度规则跳过剩余位。例如 [Mapped EPS bearer](nas_ies.proto#L2876) 的参数个数位于低半字节。

[地理区域形状](nas_ies.proto#L1624) 的判别码紧邻 oneof，在 CHOICE 上使用既有 BIT_WIDTH 指明本选择读取的四位码，显式 ShapeKey 仍决定号码，保留未知码域。BIT_WIDTH 不代表 L，也不从枚举最大值推出位宽。

## 结果与取舍

| 项目 | 前稿 | 本稿 |
|---|---:|---:|
| 独立 FRAME 绑定 | 1 | 0 |
| 独立 LengthN / SizeN | 13 | 1 |
| 独立 CountN | 6 | 1 |
| 独立 SelectorN | 2 | 1 |
| 业务格式 LV_E / TLV_E | 43 / 109 | 49 / 109 |
| 业务 PREFIX_BITS 明写次数 | 9 | 12 |
| 业务结构 | 462 | 469 |
| 业务字段 | 1,990 | 1,979 |
| oneof / 臂 | 39 / 183 | 39 / 183 |
| repeated 声明 | 100 | 97 |
| 业务非空白字符 | 138,184 | 138,602 |

独立控制字段减少 18 个（85.7%）。原有 152 个 _E 声明全部沿用。另有 6 个 16 位长度改用 LV_E。12 个显式位宽中，4 个属于长度、8 个属于计数。格式声明中 LV 的 4/8/16/24 位分别为 2/66/49/2 处，TLV 的 8/16 位为 206/109 处。计量只看消息和 IE 的业务声明，去除空白、注释和约束定义区。相对基线增加 418 个字符（0.30%），比[全部明写 16 位的对照](https://github.com/odango-chan/jiesheng-codec/tree/17b37a69c8b2e57efdab867995cceb6d3c279779/experiments/poc/nas-authoring-34/preview-widths)少 1,972 个。原始接收证据中使用的 [Code8 枚举](nas_numbers.proto) 保持不变，以免重解释已有记录。

### 七个新增结构如何影响 Python

| 新结构 | 何时需要 | 访问变化 |
|---|---|---|
| MappedEpsBearerContextContents、QosRuleContents | L 覆盖多个成员，包含共享字节或 CHOICE | 标识留在外面，后续内容经 contents 访问 |
| CipheringTais | L 必发、V 可缺席。没有 V 也要发 00 | contents.tais_list |
| CagIdentifiers、CagAdditionalInformation | 两个整表 L 独立受控，第二张表另有逐项 LV | cag_ids.entries、additional_info_items.entries |
| CountedQfis、CountedPortRanges | QFI 一处、端口范围四处，必须区分条件缺席和显式空表 | qfis.entries、ipv4_port_ranges.entries、ipv6_port_ranges.entries |

四个端口使用位置共用一个列表定义，因而 repeated 声明少 3 个，线上列表位置没少。来源字段号已保留为 reserved，不能假定新旧 PB 序列化可互换。表为空的对照只证明结构区分能力。选中分支、最低项数和接收处置仍受协议限制。

### 三处保留的标记

| 位置 | 若强行迁移会发生什么 |
|---|---|
| [SOR 的 Length8](nas_ies.proto#L1497) | AP 控制 L 是否存在，列表在无 L 时仍可出现。普通 C + LV 会把 V 的存在也绑上 |
| [PayloadContainerEntry 的 Count4](nas_ies.proto#L1178) | 线上先 Count4、后类型码、再列表。把 Count 放到列表紧前会交换半字节，256 个字节中 240 个发生变化 |
| [QoS Rule 的 Selector3](nas_ies.proto#L2908) | 操作码、DQR、四位计数依次出现。把操作码移到 oneof 入口会跨过 DQR，256 种位模式中 224 种发生变化 |

这些反例覆盖全部位模式，包含保留码。它们证明位置不能无条件交换，不代表每个码都允许发送。未通过新增偏移、字段名引用或过程硬编码掩盖这三种差异。

## 语义边界与原文

[ITU-T X.680 §§25–27、49、51](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 对应结构、选择、默认值与 SIZE。[X.691 §20](https://www.itu.int/rec/T-REC-X.691-202102-I/en) 另行规定 PER 的列表编码。NAS 的 L、位宽、标签和对齐不由 ASN.1 自动指定。本试验采用 Protobuf [显式默认值](https://protobuf.dev/programming-guides/editions/#default)，保持 SIZE、数值范围和物理前缀相互独立。

使用的 [codec.CHOICE](../../../../examples/NAS/core/options.proto#L33)、BIT_WIDTH、PREFIX_BITS、format 都有现成定义。与上一预览相比，去掉 FRAME，引回原有的 OneofOptions 扩展号 51011，扩展了已有属性的适用位置。Occurrence、SequenceOfOptions 新增 PREFIX_BITS 绑定，ChoiceOptions 允许 format。没有另造 LV4、LV24、END、标记引用或前处理语言。**选项描述符和解释约定有变化**，不能用冻结的加载器直接读取。该目录的选项定义仅用于本次独立试验。

[核对 TS 24.501 V19.6.2 原文日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53294749705/job/165046908218)使用与上轮相同的 PDF 摘要。[取证步骤](https://github.com/odango-chan/jiesheng-codec/blob/54bb3b5c004fa8a205cc6775a76968366de52bfb/.github/workflows/nas-authoring-34.yml)保留在对应提交。复用[上轮原文证据](../preview-converged/README.md)与[逐项定界审计](../../../../examples/NAS-Protobuf/list-scope.md)。

| 主题 | 规范位置 |
|---|---|
| L 与原因码、Count 与类型 | [§9.11.3.46](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=963)、[§9.11.3.75 图 4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1007)、[§9.11.3.39](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=955) |
| 条件长度 | [§9.11.3.18C](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=929)、[§9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=975)、[§9.11.3.86](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1021) |
| CHOICE 外框 | [UE 参数更新](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=992)、[§9.11.3.98](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1032)、[§9.11.4.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1061)、[§9.11.4.36](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1107) |
| 复合内容、形状 | [§9.11.4.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1054)、[§9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1067)、[TS 23.032 表 2a](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21) |
| ECS、条件计数 | [§9.11.4.34 图 4–6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1103)、[§9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110)、[§9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1121) |

## 验证

[对照脚本](../widths.py)和[显式 16 位对照的差分](https://github.com/odango-chan/jiesheng-codec/actions/runs/53295456445/job/165049130292)使用两个独立编译进程。比较全部业务结构、字段、类型、约束和选项的投影，逐项检查移动的前缀及承载范围。基线与候选在独立进程读取，比较时才把 _E 规范化为 16 位。对 158 个 _E 位置另测 0、1、255、256、65535 字节的标签、长短边界、截断及后继位置。保留号、已迁移成员的 API 路径及控制字段单独检查。使用位置不再经过字符串查表。

| 覆盖 | 结果 |
|---|---:|
| Python 单字段 PB 往返 | 旧 1,990，新 1,979 |
| 跨版本 PB 投影 | 21 |
| LV / TLV 及共享 CHOICE 外框，截断 | 2,627 / 18,992 |
| _E 独立编码、解码和截断对照 | 790 |
| 两类半字节 L 的全部头字节，截断 | 512 / 4,352 |
| 组合片段，截断 | 556 / 14,480 |
| Count 的 31 个列表使用位置及全部码字 | 71,584 |
| 分离 Count4 与类型码组合 | 256 |
| 双项 ECS、SOR 有无 L 配对 | 8 / 4 |

两版原生绑定和样本可在 nas-prefix-widths 工件的 converged/ 与 widths/ 中查看。positions.csv 列出格式与边界，comparison.json 记录统计。与上轮相同的回归仍独立运行。长度探针把部分 V 当作不透明切片，使用给定的选择臂和条件，不推断过程状态。24 位的最大值只查前缀及溢出，不能用它突破外层 16 位限制。没有证明任意完整 PDU、所有错误优先级、恢复、预算或回滚的等价性。

在本目录下使用 protoc 37.1 独立生成描述符及 Python 文件。PROTO_INCLUDE 指向含 google/protobuf/descriptor.proto 的目录。

```sh
mkdir -p bindings
protoc -I. -I"$PROTO_INCLUDE" --include_imports \
  --descriptor_set_out=bindings/nas.pb --python_out=bindings --pyi_out=bindings \
  core/options.proto nas.proto nas_ies.proto nas_numbers.proto nas_options.proto nas_types.proto
```
