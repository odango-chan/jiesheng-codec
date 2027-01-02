# 直接在 repeated 上表达逐项 LV

[前轮 review](nested-review.md) · [完整 F](../../experiments/poc/nas-authoring-34/preview-f/README.md) · [生成与清点](../../experiments/poc/nas-authoring-34/list_scope.py) · [独立进程回放](../../experiments/poc/nas-authoring-34/list_probe.py)

**建议优先评审 direct。** 普通 NSSAI 删除 SnssaiValue，生成类直接访问 `msg.snssai_values[0].sst.value`。保留 `repeated` 和原有约束。Snssai 本身不带前缀，仍可在其他位置使用不同外框。

```protobuf
message Nssai {
  option (IE) = {
    name: "NSSAI"
    clause: "9.11.3.37"
    table: "9.11.3.37.1"
  };

  repeated Snssai snssai_values = 1 [
    (M) = {format: LV},
    (CONSTRAINT) = {size: {range: {min: 1 max: 16}}}
  ];
}
```

**一个需要评审的语义变化。** 相同 PB 选项在前轮 review 中量整表。当前[冻结规则](../../docs/engineering/language/encoding-rules.md)的 repeated FRAME 仍围住整个列表。这里试验把内层重复字段上的 NAS format 应用于单项，概念上先对单项定界，再重复。整表的 FRAME 继续位于外层。没有增加扩展、枚举值、标志、字符串路径或通过类型名判断线上格式。现有加载器不会自动获得这项解释。两个方言必须隔离，严禁根据输入字节、字段名或是否写了 SIZE 猜版本。若连映射语义也不允许改变，保留 review 的包装。

## 对照 ASN.1

```asn1
Nssai ::= SEQUENCE (SIZE (1..16)) OF Snssai
Names ::= SEQUENCE (SIZE (1..16)) OF OCTET STRING (SIZE (1..8))
```

[X.680 §26、§49.2、§49.5、§51.5](https://www.itu.int/rec/T-REC-X.680-202102-I/en) 允许元素直接使用已有类型。第二行中 1..16 数项，1..8 量每项的八位组。内层类型也能单独受约束。既不能从项数算出变长列表实际占用，也不能从 SIZE 推断需要发送几个长度字节。[X.690 §8.10](https://www.itu.int/rec/T-REC-X.690-202102-I/en) 的 BER 序列包含各个元素的完整编码，提供分层参照。NAS 的 LV、LV-E、TV、TLV 和计数位宽归属于 NAS 传输规则，这里没有引入 BER 的 T 或 L。

## 逐项、整表与计数

```protobuf
message UnmappedSnssai {
  UInt8 sst = 1;
  UInt24 sd = 2 [(O) = {}];
}

message OperatorDefinedSnssaiCriteria {
  PositiveCount8 number_of_snssai_pairs = 1;
  repeated UnmappedSnssai snssai_pairs = 2 [(M) = {format: LV}];
}

message NsagSnssaiList {
  reserved 1;
  repeated UnmappedSnssai snssais = 2 [(M) = {format: LV}];
}

message NsagEntry {
  reserved 1;
  UInt8 nsag_identifier = 2;
  NsagSnssaiList snssai_list = 3 [(M) = {format: LV}];
  UInt8 nsag_priority = 4;
  NsagTaiList tai_list = 5 [(O) = {}];
}
```

这两种用途共用只含 SST 和可选 SD 的类型，用结构排除两个映射字段。普通 Snssai 仍有 1、2、4、5、8 五种形状。两个受限场景只有 1、4，不能直接扩大成普通 Snssai。NsagSnssaiList 承担整张列表的长度归属，去掉它就会失去一个作用域。普通 Nssai 自己已经是列表容器。NsagEntry 的外层长度也移到 NsagInformation 的 repeated 字段。

| 输入为 SST=1 和 SST=2、SD 显式为零 | 局部编码 | 注意点 |
|---|---|---|
| 每项 LV | `01 01 04 02 00 00 00` | 两次独立测量 |
| Count + 每项 LV | `02 01 01 04 02 00 00 00` | Count 只数物理项 |
| 整表 LV + 每项 LV | `07 01 01 04 02 00 00 00` | 外层 V 包含两项的 L |
| 错误地去掉项级 L | `05 01 02 00 00 00` | 可被普通 S-NSSAI 完整读为一项 |

[TS 24.501 V19.6.2 §9.11.3.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) 指定各项的长度和值。[§9.11.3.87](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1023) 另有 NSAG 列表范围。原 6 个 NSSAI 使用点的覆盖上限、接收前缀和超限处置继续独立核对。

## 从 35 个独立长度到 16 个

| review 中的声明 | 数量 | direct |
|---|---:|---|
| 元素首位 L，覆盖完整内容，引用均为 repeated | 18 | 19 个使用点写逐项 LV 或 LV_E。SorSnpnInfo 复用两次 |
| TNAN 的条件长度 | 2 | TNGF ID、SSID 分别写 C + LV |
| 只覆盖复合后缀 | 6 | 保留。包括 QoS Rule、Type 6、两个参数选择、映射 EPS 及 UE 更新 |
| 其他条件相关 | 4 | 保留 Ciphering、SOR、Extended CAG 两处 |
| 4 位或 24 位 | 4 | 保留两处 Rejected NSSAI、两处 ECS |
| TMGI | 1 | 同一类型有两个单值使用点，保留一次 |
| 原 35 处之外 | +1 | PacketFilter 内恢复独立 Length8 |

- 原有 **12 处** 整表格式逐一迁移。11 处的整张列表独占一个父字段，格式上移到这个字段。PacketFilter 在组件之前还有一整个共享头，给父级直接加 LV 会改变计量起点。为避免额外引入组件列表包装，恢复局部前缀。因此净少 19 处，不能报成少 20 处。
- 合计 25 个直接逐项格式，含上述 19 个位置、普通 S-NSSAI、两个受限 S-NSSAI 和三个重复 bytes。另有 6 个普通单值引用直接采用 Snssai + LV。删除 SnssaiValue、LadnDnnValue、OperatorDefinedDnnValue、EcsEcspInformation 四个纯外框类型。原有约束包装收敛为一个两字段值类型。
- [TNAN §9.11.3.94](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1029) 的两个指示位分别控制各自 L 和 V。试验向两条分支提供已选状态，显式空串写 00，缺席不写。相邻两个 C 并不自动等价。SSID 的上限 32 仍需另行校验，LV 本身只提供 8 位字节数。
- [SOR 图 9.11.3.51.2 和 2A](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=972) 的 AP=0 和 AP=1 外框不同。不能把条件 L 并成父级始终携带前缀的 LV。[Extended CAG](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1021) 的 LCI 直接控制第一个长度字段，CAILI 涉及另一个列表。第二个列表还含逐项 LV-E，不能复用同一个格式槽。Ciphering 的 L 必选而目标有条件，直接写 C + LV 会混淆 L=0 与无 L。

## Count 能省掉什么

32 处的发送数值都来自实际列表，接收按物理项数消费，包含后来忽略的项。只保留计数位置、宽度和适用条件。原声明有 19 个相邻整字节、7 个打包、5 个条件和 1 个隔着 4 位类型。仅看 repeated 无法区分有无计数，看到相同的元素类型也无法选择下界。例如 QosCreate、QosReplaceFilters 可用 Count4，QosAddFilters 用 PositiveCount4，而 PacketFilterList 根本没有本地 Count。PayloadContainerEntry 的计数与列表之间还有类型字段。未经声明不能推断协议一定携带 Count。

shared 变体把四个条件端口范围列表改为 C 引用下列共同类型，计数声明由 32 处降为 29 处，物理位置还是 32 处。

```protobuf
message PortRangeList {
  Count8 count = 1;
  repeated PortRange ranges = 2;
}
```

相对 direct 仅省 34 个源码字节，调用要增加一次 `.ranges`，父字段号、Presence 和类型发生变化。建议优先用 direct。若希望区分列表缺席和显式空表，可以单独评审 shared 的 Presence 收益。即使再把两个 QoS 打包前缀提成公共子结构，也会跨入共享半字节并增加一层调用，本轮没有采用。

[§9.11.4.41](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1121) 的 IPv4 和 IPv6 端口范围存在指示表达一项或更多。旧稿 Count8 自身可表示 0。零计数只作结构反例，不能据此认定业务允许发送。本次未偷换为 PositiveCount8，也未把标志位和字段对应硬编码进通用实现。

## 复验范围

[原文核对一](https://github.com/odango-chan/jiesheng-codec/actions/runs/53262146838/job/164943387319) · [原文核对二](https://github.com/odango-chan/jiesheng-codec/actions/runs/53262335295/job/164943985249) · [SOR 分支上下文](https://github.com/odango-chan/jiesheng-codec/actions/runs/53262440420/job/164944310507)

在 #68 对应的 protobuf 作业中取 nas-list-scope 工件。先读 direct/source/nas_ies.proto。两个版本都从同轮 [review](nested-review.md) 隔离生成，包含完整五份 PB、描述符、Python 类和 pyi。各自的 result.json、根目录的 plan.json 和 positions.csv 记录对照值。报告中的 PB 片段忽略注释和空白后与实际候选核对。没有向正式目录写入任何 .proto。

[本轮独立运行日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53262594735/job/164944776354) · [两版完整工件](https://github.com/odango-chan/jiesheng-codec/actions/runs/53262594735/artifacts/18451970022)

| 方案 | 独立长度 | 独立 Count | 五份源码字节 | 含导入的 FDS 字节 |
|---|---:|---:|---:|---:|
| 前轮 review | 35 | 32 | 232232 | 244321 |
| direct | 16 | 32 | 231564 | 242903 |
| shared | 16 | 29 | 231530 | 242755 |

两版分别与原对照核验，下列样本不跨版本累加。

- 比对全部非 IE 文件的描述符，检查 IE 中未参与变换的字段，direct 1,319 个、shared 1,311 个完全一致。保留字段检查原编号、顺序、oneof 和原有约束，提取公共端口列表的字段另计。未主张 PB 二进制兼容。相同字段号承载的消息类型可能已改变，旧序列化结果不能直接当新对象使用。
- 6 个 NSSAI 使用点 3,186 组与原 F 数据对照，包含接收处置、消费范围、保留项数和回写。6 个单值位置共 30 次。受限列表 314 次往返，3,454 个截短输入和 1,530 个改动的长度或计数被拒绝。
- 25 个项级格式共 175 个抽象载荷序列、879 个截断和 25 个溢出。11 个外框 55 组、139 个截断。五处内外叠加专测内层越过外层尾端。PacketFilter 覆盖 256 个合成前置字节。TNAN 两条已选条件共 25 种组合和 400 次截短。
- 32 处计数定位及位宽逐一检查，142 组实际生成类基数中 96 个域内、46 个域外。复用[位级计数穷举](boundary-audit.md)。四个端口位置另测缺席、零项、1、2、255、256 以及 4,144 个截短。合成边界样本不保证满足父 PDU 长度或过程合法性。
- 只在给定选择、局部长度与外部条件下检验。不透明 V 仅检查外框，未给每个嵌套类型实现业务编解码。PB 生成类和类型存根可编译，旧字段路径、空包装与缺席的区别、历史未知字段和忽略项的字节回写不保证兼容。未证明完整 PDU、所有错误优先级、预算、事务回滚或生产加载等价。

## 67 处逐项索引

链接指向 F 中的原声明。输入集合按上一轮 review 筛选，已折叠的 56 处不重复列入。PacketFilter 恢复的一处另计。完整父字段对应见工件中的 positions.csv 和 plan.json。

| review 中的位置 | 类型 | direct 的动作或保留理由 |
|---|---|---|
| [CagInformationListEntry.length_of_entry_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L687) | Length8 | 移到元素使用点，LV |
| [MappedSnssaiContent.length_of_mapped_snssai_content](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L951) | Length8 | 移到元素使用点，LV |
| [OperatorDefinedAccessCategoryDefinition.length_of_definition_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1076) | Length8 | 移到元素使用点，LV |
| [PayloadContainerEntry.length_of_entry](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1173) | Length16 | 移到元素使用点，LV_E |
| [SorCmciRule.length_of_sor_cmci_rule_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1518) | Length16 | 移到元素使用点，LV_E |
| [SorSnpnInfo.length_of_snpn_info](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1584) | Length16 | 移到元素使用点，LV_E |
| [NssrgValuesForSnssai.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2098) | Length8 | 移到元素使用点，LV |
| [ExtendedCagInformationListEntry.length_of_entry_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2159) | Length16 | 移到元素使用点，LV_E |
| [ExtendedCagIdWithAdditionalInfo.length_of_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2177) | Length16 | 移到元素使用点，LV_E |
| [NsagEntry.length_of_nsag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2206) | Length8 | 移到元素使用点，LV |
| [SnssaiLocationValidityEntry.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2448) | Length16 | 移到元素使用点，LV_E |
| [SnssaiTimeValidityEntry.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2483) | Length8 | 移到元素使用点，LV |
| [SnssaiTimeValidityWindow.length_of_time_window](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2494) | Length8 | 移到元素使用点，LV |
| [OnDemandNssaiInformation.length_of_information](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2603) | Length8 | 移到元素使用点，LV |
| [RtpMultiplexedMediaIdentificationInformationEntry.length_of_value_part](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3143) | Length8 | 移到元素使用点，LV |
| [Non3gppDevice.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3462) | Length8 | 移到元素使用点，LV |
| [RemoteUeContext.length_of_remote_ue_context](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3749) | Length8 | 移到元素使用点，LV |
| [ProtocolDescriptionEntry.length_of_protocol_description](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4082) | Length16 | 移到元素使用点，LV_E |
| [CipheringDataSet.length_of_tais_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L764) | Length8 | 前缀与值的存在性要分开判断 |
| [SorPlmnAccessTechnologyList.length_of_plmn_id_and_access_technology_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1492) | Length8 | 前缀与值的存在性要分开判断 |
| [ExtendedCagInformationListEntry.length_of_cag_id_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2166) | Size16 | 前缀与值的存在性要分开判断 |
| [ExtendedCagInformationListEntry.length_of_additional_info_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2168) | Size16 | 前缀与值的存在性要分开判断 |
| [TnanInformation.tngf_id_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2338) | Size8 | 与相邻值同条件，C + LV |
| [TnanInformation.ssid_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2340) | Size8 | 与相邻值同条件，C + LV |
| [RejectedNssaiEntry.length_of_rejected_snssai](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1301) | Length4 | 普通 LV、LV_E 无法表达此宽度 |
| [ExtendedRejectedNssaiRejectedSnssai.length_of_rejected_snssai](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1992) | Length4 | 普通 LV、LV_E 无法表达此宽度 |
| [EcsSupportedPlmnsInformationList.length_of_ecs_supported_plmns_information_list_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3994) | Length24 | 普通 LV、LV_E 无法表达此宽度 |
| [EcsSupportedPlmnInformation.length_of_supported_plmn_information_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3999) | Length24 | 普通 LV、LV_E 无法表达此宽度 |
| [UeParametersUpdateDataSet.length_of_data_set](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1764) | Length16 | 只量后缀 |
| [Type6IeContainerEntry.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2410) | Length16 | 只量后缀 |
| [MappedEpsBearerContext.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2896) | Length16 | 只量后缀 |
| [QosRule.length_of_qos_rule](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2932) | Length16 | 只量后缀 |
| [QosFlowParameter.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3191) | Length8 | 只量后缀 |
| [N3qaiParameter.length_of_parameter_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4033) | Length8 | 只量后缀 |
| [Tmgi.length_of_tmgi_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3249) | Length8 | 共享类型在两处使用 |
| [OperatorDefinedDnnCriteria.number_of_dnn_pairs](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1105) | PositiveCount8 | 相邻整字节，计 dnn_pairs |
| [OperatorDefinedOsAppCriteria.number_of_app_ids](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1115) | PositiveCount8 | 相邻整字节，计 app_ids |
| [OperatorDefinedSnssaiCriteria.number_of_snssai_pairs](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1126) | PositiveCount8 | 相邻整字节，计 snssai_pairs |
| [PayloadContainerEventNotification.number_of_event_notification_indicators](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1157) | PositiveCount8 | 相邻整字节，计 indicators |
| [PayloadContainerMultiplePayloads.number_of_entries](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1168) | PositiveCount8 | 相邻整字节，计 entries |
| [PayloadContainerEntry.number_of_optional_ies](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1174) | Count4 | 隔字段，计 optional_ies |
| [SorTimeValidityInformation.number_of_time_periods](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1596) | Count8 | 相邻整字节，计 time_periods |
| [SorGeographicalAreaDescriptions.number_of_geographical_area_descriptions](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1615) | Count8 | 相邻整字节，计 descriptions |
| [SorPolygon.point_count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1650) | Min3Count4 | 打包，计 points |
| [SorTaiOfPlmnList.number_of_tai_of_plmns](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1659) | Count8 | 相邻整字节，计 tais |
| [SorTaiOfSnpnList.number_of_tai_of_snpns](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1669) | Count8 | 相邻整字节，计 tais |
| [SorTacList.number_of_tacs](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1679) | PositiveCount8 | 相邻整字节，计 tacs |
| [ExtendedCagTimeValidityInformation.number_of_time_periods](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2186) | PositiveCount8 | 相邻整字节，计 time_periods |
| [SnssaiLocationValidityNsAos.number_of_nr_cgis](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2454) | PositiveCount16 | 相邻整字节，计 nr_cgis |
| [MappedEpsBearerContext.number_of_eps_parameters](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2900) | Count4 | 打包，计 eps_parameters |
| [QosCreate.count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2946) | Count4 | 打包，计 filters |
| [QosAddFilters.count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2957) | PositiveCount4 | 打包，计 filters |
| [QosReplaceFilters.count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2963) | Count4 | 打包，计 filters |
| [QosDeleteFilters.count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2969) | PositiveCount4 | 打包，计 identifiers |
| [RtpMultiplexedMediaIdentificationInformation.number_of_entries](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3138) | Count8 | 相邻整字节，计 entries |
| [QosFlowDescription.number_of_parameters](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3185) | Count6 | 打包，计 parameters |
| [Non3gppDelayBudgetEntry.number_of_qfis](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3411) | Count8 | 条件，计 qfis |
| [UrspRuleEnforcementReport.number_of_connection_capability_identifiers](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3433) | PositiveCount8 | 相邻整字节，计 connection_capability_identifiers |
| [Ipv4ConnectionInformation.number_of_ipv4_port_ranges](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3489) | Count8 | 条件，计 ipv4_port_ranges |
| [Ipv6ConnectionInformation.number_of_ipv6_port_ranges](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3505) | Count8 | 条件，计 ipv6_port_ranges |
| [Ipv4v6ConnectionInformation.number_of_ipv4_port_ranges](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3516) | Count8 | 条件，计 ipv4_port_ranges |
| [Ipv4v6ConnectionInformation.number_of_ipv6_port_ranges](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3522) | Count8 | 条件，计 ipv6_port_ranges |
| [RemoteUeContextList.number_of_remote_ue_contexts](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3744) | PositiveCount8 | 相邻整字节，计 remote_ue_contexts |
| [MbsSecurityContainer.number_of_mbs_security_keys_sets](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3876) | Count8 | 相邻整字节，计 mbs_security_keys_sets |
| [N3qaiEntry.number_of_qfis](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4021) | Count8 | 相邻整字节，计 qfis |
| [N3qaiEntry.number_of_n3qai_parameters](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4023) | Count8 | 相邻整字节，计 parameters |
| [RtpPayloadInformation.number_of_rtp_payload_types](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4108) | Count8 | 相邻整字节，计 rtp_payload_types |
