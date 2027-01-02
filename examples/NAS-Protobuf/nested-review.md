# #68 · 嵌套 LV 与计数的边界

[完整 F 版](../../experiments/poc/nas-authoring-34/preview-f/README.md) · [前轮分组](boundary-audit.md) · [之前的 SIZE 试验](extent-review.md)

**建议去掉 SnssaiValue 的独立 Length8，保留每项的一个长度字节。** `Length8` 是空的 PB 角色标记。原来就由编码器测量，无需调用方再填一个数。F 验证的是 SIZE 和 V 的可达域，保留了原字段图。这里进一步试验改变生成类的写法。建议先看工件中的 review 组合，按 F 的 91 处长度计，56 处由格式表达，剩 35 处独立声明。所有候选均在 Actions 临时目录生成，不改 F、正式 Schema、冻结语言和运行时。

## G · 保持列表层次

F 版推导 V 的可达长度，没有改动生成类中的前缀字段。以下写法把编码格式放在元素内部的单个目标上。外层列表仍使用原来的基数。旧字段号不再分配，snssai 仍用原来的 2。

```protobuf
message SnssaiValue {
  reserved 1;
  Snssai snssai = 2 [(M) = {format: LV}];
}
```

[Nssai](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto) 仍用 `repeated SnssaiValue snssai_values` 和原来的 1..16 项约束，使用位置还能收紧项数。独立使用 [Snssai](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto) 时不附赠 L。把 LV 放在 repeated 上按[现有 FRAME](../../docs/engineering/language/encoding-rules.md)界定整表，不能顺便给每项加 L。不能把 8 位长度宽度或前缀是否存在从 SIZE 反推出来。

| 两项的同一组值 | 编码（十六进制） | 首个计量单位 |
|---|---|---|
| 每项 LV | `01 01  04 02 00 00 00` | 第一项 V 有 1 字节 |
| 另有外层 Count | `02  01 01  04 02 00 00 00` | 2 项 |
| 另有整表 LV | `07  01 01  04 02 00 00 00` | 7 字节，含两个内层 L |
| 错将两份 V 直接拼成一个 LV | `05 01 02 00 00 00` | 普通 Snssai 可读成一个 5 字节值，边界恰好耗尽也无法证明语义正确 |

## H · 将多个字段作为一个值

仅作对照。下面两处原来由 SST 和可选 SD 组成，将 L 绑给 SST 会遗漏 SD。改用同一个已有 S-NSSAI 类型，并明确禁止映射成分。这改变了调用路径，旧的字段号全部保留不用。Actions 直接编译以下替换。

~~~protobuf
message OperatorDefinedSnssaiValue {
  reserved 1, 2, 3;
  Snssai value = 4 [
    (M) = {format: LV},
    (CONSTRAINT) = {with_components: {absent: {slice: {
      mapped_hplmn_sst: {} mapped_hplmn_sd: {}
    }}}}
  ];
}

message NsagSnssai {
  reserved 1, 2, 3;
  Snssai value = 4 [
    (M) = {format: LV},
    (CONSTRAINT) = {with_components: {absent: {slice: {
      mapped_hplmn_sst: {} mapped_hplmn_sd: {}
    }}}}
  ];
}
~~~

## J · 相同值类型只定义一次

复用 G 的 SnssaiValue，覆盖原 EmbeddedSnssai 的六个使用点。H 中两份完全相同的受限值改用下列共同类型。只有作为单次试验的两个候选组做归并。选项、字段号、字段类型、名称和保留号均参与比对，没有按业务名称或字符串路径决定编码行为。

~~~protobuf
message UnmappedSnssaiValue {
  reserved 1, 2, 3;
  Snssai value = 4 [
    (M) = {format: LV},
    (CONSTRAINT) = {with_components: {absent: {slice: {
      mapped_hplmn_sst: {} mapped_hplmn_sd: {}
    }}}}
  ];
}
~~~

## K · 仅在已选择的 CHOICE 臂上放一次 T

在 J 的基础上，把 AA 七个已知臂各自的固定标签和格式放在臂上。选中后才读取该臂的内容，M 不要求全部选择臂同时存在。旧枚举和七个专用包装不再声明。这是隔离 PB 试验的约定。未知臂保持原样，不将完整字节 0A 当作 A-。下列字段号为新的 PB 编号，不参与 NAS 标签推导。

~~~protobuf
message ServiceLevelAaParameter {
  reserved 1 to 7;
  oneof value {
    ServiceLevelDeviceId service_level_device_id = 9 [
      (M) = {iei: 0x10 format: TLV}
    ];
    ServiceLevelAaServerAddress service_level_aa_server_address = 10 [
      (M) = {iei: 0x20 format: TLV}
    ];
    ServiceLevelAaResponse service_level_aa_response = 11 [
      (M) = {iei: 0x30 format: TLV}
    ];
    ServiceLevelAaPayloadTypeIndicator service_level_aa_payload_type = 12 [
      (M) = {iei: 0x40 format: TLV}
    ];
    ServiceLevelAaPayload service_level_aa_payload = 13 [
      (M) = {iei: 0x70 format: TLV_E}
    ];
    ServiceLevelAaPendingIndication service_level_aa_pending_indication = 14 [
      (M) = {iei: 0x0A format: TV value_bits: 4}
    ];
    ServiceLevelAaServiceStatusIndication service_level_aa_service_status_indication = 15 [
      (M) = {iei: 0x50 format: TLV}
    ];
    UnknownServiceLevelAaParameter unknown = 8;
  }
}
~~~


普通 Snssai 的 V 可以是 1、2、4、5、8 字节。上述 H、J 两处受限值只允许 1、4 字节。MappedSnssaiContent 具有相似宽度，但两个字段表示映射身份，避免将它们无条件换成访问网的 SST 和 SD。

## L · 从父引用消去复合值的前缀

在 K 的全图中，仅当 L 位于首位、覆盖其余内容、所有引用都是单值且能保留角色时才试移。对原 F 引用集做筛选，再用 K、L 的完整 IE 描述符核验差异。两个 SOR 引用仍是 C，条件不满足时没有 L。TMGI 的一个引用在 oneof，另一个是必选值。后者缺失必须报错，不能写一个零。以下四行分属原来的三个父结构。

```text
SorSnpnSi sor_snpn_si = 7 [(C) = {format: LV_E}];
SorSnpnSiLs sor_snpn_si_ls = 8 [(C) = {format: LV_E}];
Tmgi tmgi = 4 [(M) = {format: LV}];
Tmgi tmgi = 9 [(M) = {format: LV}];
```

**取舍** 两个 SOR 各写一次，值得移。TMGI 一个公共 L 要改成两处 LV，若以避免重复为先，建议仍在类型里声明一次。若单独解码裸子类型，移动后入口只识别 V，调用方需要原使用位置的外框。L 是本轮中迁移处数最多的试验，不能据此认定所有变化都适合采用。

## 全量结果与取舍

以 [e6aa459c](https://github.com/odango-chan/jiesheng-codec/commit/e6aa459cf98a57e55005df4db78efab84b2c3984) 的 F 为基线。去掉字段选项后比对 488 个业务和辅助结构的字段及 oneof，再复用 10,950 条已有展开路径。另核对 F 的实际选项。58 条消息 670 个位置，V 278、TV 56（含 35 个 TV4）、LV 8、LV-E 18、TLV 201、TLV-E 108，另一个仅接收。内部 1,464 个字段包括下列 138 个标记，其他 1,326 个位置包括列表、选择臂、位片等，不能一概补 V。

| F 中 91 处长度声明 | 数量 | 格式由谁持有 |
|---|---:|---|
| G 直接处理 | 21 + 4 | 单字段或元素内部的单字段 |
| G 整表 | 12 | repeated 本身 |
| G 带 T | 3 + 6 + 6 | 实际枚举键、AA 固定键、ePCO 宽键仍在，先只迁移 L |
| 复合范围 | 29 | H 再处理两处，L 再处理三处。其余 24 处不直接折叠 |
| 前缀与目标有条件 | 6 | 暂保留。均带 C 也不能证明同一条件、同一零值处置 |
| 其他宽度 | 4 | 两处共享半字节、两处 24 位 |

G 的 52 处为 36 个 LV 和 16 个 LV-E，覆盖 629 次长度展开中的 484 次。按旧账本只有 18 处局部匹配，21 处未确立，13 处在旧账本外。只证明与给定 F 的关系，未逐条重新认定协议。**H/J/K 累计迁移 54 处，L 试移到 57 处**。L 尚有 34 处独立长度。工件中的 **review** 单独编译验证 K 加两个单一引用的 SOR，保留共享 TMGI，累计迁移 56 处，保留 35 处。

- V 需要可确定的位宽或父边界，不能由没有标签推出变长值的末端。AA 的已知常量 T 可以在选中臂上写一次。ePCO 的 16 位实际 T 不能用加长 L 的 TLV-E 替代。枚举型 T 可能携带未知值或区分同一臂的多个码。QoS 操作码及地理形状判别仍参与其他字段解释。保留这些信息，不从 PB 字段号猜键。
- [100 个列表](boundary-audit.md)中 26 个逐项有 L，16 个整体有 L，7 个两层都有。5 个同时有计数和逐项 L。36 个还需按父界、分支等规则判断停止。列表口径有重叠，声明也会复用。PacketFilter 的整表 L 不能给未知组件划出下一项。
- 32 个 Count 都按选中列表的物理项数生成。19 个整字节直接相邻，7 个打包，5 个有条件，1 个中间隔了 4 位类型。保留宽度、顺序和条件，避免引入新选项。接收按线上的物理项数消费，不能用保留项数替代。连续 TAC 只保存起点等 11 个名称线索不按公共 Count 或 L 处理。
- 调整的是描述位置。没有把编码宽度、条件、最大值、项数或接收恢复规则混在一起。原文件中的范围注释依然只供阅读，不能当成可执行约束。实验不靠字符串字段路径或运行时 NAS 特判来恢复边界。对照用的名字、旧判别和历史 CSV 仅用于选取试验、变换源码及检查预期。

## 如何复核

[构建及描述符对比](../../experiments/poc/nas-authoring-34/nested_review.py) · [独立进程的候选检查](../../experiments/poc/nas-authoring-34/nested_probe.py) · [G 至 K 的实跑](https://github.com/odango-chan/jiesheng-codec/actions/runs/53248565496/job/164900263288)

在 #68 的 protobuf 作业下载 nas-nested-review，优先打开 review/source/nas_ies.proto，再按变体查看 source 下完整的五份 PB，bindings 下有 FDS、Python 和 pyi。summary.json 提供每版规模和原字段对应关系，各版 result.json 记录实测。F 的对照数据来自同次作业的 extent 试验。文中 G、H、J、K 代码块由试验读入或校验。

| 累计候选 | 五份源码字节 | 含导入的描述符字节 |
|---|---:|---:|
| F | 233326 | 248821 |
| G | 233413 | 246106 |
| H | 233612 | 246000 |
| J | 233290 | 245807 |
| K | 232277 | 244486 |

G 保留原编号并写 reserved，比 F 多 87 字节。K 合并两对包装并去掉七个已知臂的专用包装后少 1,049 字节。在 K 上只移动两个 SOR（review）共 232,232 字节，比 F 少 1,094 字节。连同 TMGI 全移（L）为 232,249 字节，反而比 review 多 17 字节。源码体积变化不等于线上报文变化。G 逐个验证了 F 中 52 个空标记的 HasField 可以改变，删除它们会改变生成类。H 改字段路径，J 改名义类型，K 改选择臂类型及编号。不能承诺旧 PB 二进制、API、反射和独立子入口兼容。

- G 逐个规范化 52 处差异后比较完整描述符。532 组不透明 V 的 L 与终点一致，1,220 次父界截短和 52 次溢出拒绝。12 处 394,752 个合成标签头核对位宽和消费，包含不可发送的键。K 七个臂对照 F 的枚举和原包装，256 个首字节中 16 个 TV、6 个完整标签、234 个其他头。另有 19 组已知臂长度试验。未知头继续沿用[原接收审计](README.md#receive-audit)，不承诺忽略后能原样回写。
- 每版分别回放 6 个使用点 3,186 组 NSSAI 数据，比较普通长度域、处置、保留项数、原 V 长度、前缀及重编码。另测 30 个单值嵌入。H 起每版再验证 314 个受限列表组合和 6 个不允许的映射形状。不同版本重跑同一组样本不重复累计。
- Count 以生成类空元素测试 142 个基数边界，96 个在局部范围内、46 个在外。复用[既有位级对照](boundary-audit.md)的 71,600 种码位。L 对四处父使用点另测选择、缺失、抽象 V 和父界截短。这里只测已给出父条件与臂选择后的局部外框。
- 不透明 V 只验证头、跨度和读写，不代表每个 V 都是合法业务值。以上没有证明任意完整 PDU、错误优先级、预算、事务回滚或生产 Load 等价。建议先评审 G 的作用域和 J 的类型复用，再单独决定 API 破坏及 K 的选择臂用法。

## 138 个原始位置

跳转指向 F 原始声明。动作列以 G 为准。H、J 对运营商和 NSAG 的两个复合范围另做试验，K 合并 AA 已知标签，L 另试 SOR 和 TMGI。字节长度只数目标 V。保留 T 的行，LV 部分从实际 T 之后开始。每个位置的展开次数、父级列表、旧证据状态以及另外 11 个仅名称类似的数字字段可在工件 fields.csv 中交叉核对。

### 长度 · 91

| F 定义 | 原标记 | 目标字段 | 处理 |
|---|---|---|---|
| [CagInformationListEntry.length_of_entry_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L687) | Length8 | — | 复合范围 |
| [CiotLocationServicesMessage.length_of_additional_information](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L734) | Size8 | additional_information | 字段 LV |
| [CipheringDataSet.length_of_tais_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L764) | Length8 | — | 独立条件 |
| [LadnDnnValue.length_of_dnn_value](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L893) | Size8 | dnn_value | 字段 LV |
| [LadnInformationEntry.length_of_dnn_value](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L909) | Size8 | dnn_value | 字段 LV |
| [LadnInformationEntry.length_of_tracking_area_identity_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L911) | Length8 | tracking_area_identity_list | 字段 LV |
| [MappedSnssaiContent.length_of_mapped_snssai_content](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L951) | Length8 | — | 复合范围 |
| [SnssaiValue.length_of_snssai_value](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1048) | Length8 | snssai | 字段 LV |
| [OperatorDefinedAccessCategoryDefinition.length_of_definition_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1076) | Length8 | — | 复合范围 |
| [OperatorDefinedAccessCategoryDefinition.length_of_criteria](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1081) | Size8 | criteria | 字段 LV |
| [OperatorDefinedDnnValue.dnn_value_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1110) | Length8 | dnn_value | 字段 LV |
| [OperatorDefinedOsAppId.os_app_id_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1121) | Length8 | os_app_id_value | 字段 LV |
| [OperatorDefinedSnssaiValue.snssai_value_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1131) | Length8 | — | 复合范围 |
| [PayloadContainerEventNotificationIndicator.length_of_event_notification_indicator](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1163) | Length8 | indicator_value | 字段 LV |
| [PayloadContainerEntry.length_of_entry](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1173) | Length16 | — | 复合范围 |
| [PayloadContainerOptionalIe.length_of_optional_ie](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1182) | Length8 | ie_value | 字段 LV |
| [RejectedNssaiEntry.length_of_rejected_snssai](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1301) | Length4 | — | 共享半字节 |
| [SorPlmnAccessTechnologyList.length_of_plmn_id_and_access_technology_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1492) | Length8 | — | 独立条件 |
| [SorCmci.length_of_sor_cmci_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1513) | Length16 | rules | 整表 LV-E |
| [SorCmciRule.length_of_sor_cmci_rule_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1518) | Length16 | — | 复合范围 |
| [SorCmciDnnCriterion.dnn_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1529) | Length8 | dnn_value | 字段 LV |
| [SorSnpnSi.length_of_sor_snpn_si_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1539) | Length16 | — | 复合范围 |
| [SorSnpnList.length_of_list_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1548) | Length16 | snpn_identities | 整表 LV-E |
| [SorGinList.length_of_list_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1553) | Length16 | gins | 整表 LV-E |
| [SorSnpnSiLs.length_of_sor_snpn_si_ls_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1565) | Length16 | — | 复合范围 |
| [SorSnpnInfoList.length_of_list_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1574) | Length16 | snpn_infos | 整表 LV-E |
| [SorGinInfoList.length_of_list_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1579) | Length16 | gin_infos | 整表 LV-E |
| [SorSnpnInfo.length_of_snpn_info](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1584) | Length16 | — | 复合范围 |
| [UeParametersUpdateDataSet.length_of_data_set](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1764) | Length16 | — | 复合范围 |
| [ExtendedRejectedNssaiRejectedSnssai.length_of_rejected_snssai](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1992) | Length4 | — | 共享半字节 |
| [NssrgValuesForSnssai.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2098) | Length8 | — | 复合范围 |
| [NssrgValuesForSnssai.snssai_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2099) | Size8 | snssai | 字段 LV |
| [ExtendedCagInformationListEntry.length_of_entry_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2159) | Length16 | — | 复合范围 |
| [ExtendedCagInformationListEntry.length_of_cag_id_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2166) | Size16 | — | 独立条件 |
| [ExtendedCagInformationListEntry.length_of_additional_info_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2168) | Size16 | — | 独立条件 |
| [ExtendedCagIdWithAdditionalInfo.length_of_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2177) | Length16 | — | 复合范围 |
| [NsagEntry.length_of_nsag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2206) | Length8 | — | 复合范围 |
| [NsagSnssaiList.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2214) | Length8 | snssais | 整表 LV |
| [NsagSnssai.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2219) | Length8 | — | 复合范围 |
| [NsagTaiList.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2225) | Length8 | tai_list | 字段 LV |
| [RelayKeySuciUeId.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2259) | Length16 | mobile_identity | 字段 LV-E |
| [TnanInformation.tngf_id_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2338) | Size8 | — | 独立条件 |
| [TnanInformation.ssid_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2340) | Size8 | — | 独立条件 |
| [ExtendedLadnEntry.length_of_dnn_value](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2368) | Size8 | dnn_value | 字段 LV |
| [ExtendedLadnEntry.snssai_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2370) | Size8 | snssai | 字段 LV |
| [ExtendedLadnEntry.tai_list_length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2372) | Size8 | tai_list | 字段 LV |
| [EmbeddedSnssai.length_of_snssai_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2393) | Length8 | snssai | 字段 LV |
| [Type6IeContainerEntry.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2410) | Length16 | — | 复合范围 |
| [SnssaiLocationValidityEntry.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2448) | Length16 | — | 复合范围 |
| [SnssaiTimeValidityEntry.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2483) | Length8 | — | 复合范围 |
| [SnssaiTimeValidityBlock.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2489) | Length8 | time_windows | 整表 LV |
| [SnssaiTimeValidityWindow.length_of_time_window](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2494) | Length8 | — | 复合范围 |
| [PartialNssaiTrackingAreaIdentityList.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2535) | Length8 | tracking_area_identity_list | 字段 LV |
| [Aun3DeviceSecurityKey.length_of_key_content](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2587) | Length8 | key_content | 字段 LV |
| [OnDemandNssaiInformation.length_of_information](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2603) | Length8 | — | 复合范围 |
| [MappedEpsBearerContext.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2896) | Length16 | — | 复合范围 |
| [EpsParameter.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2906) | Length8 | contents | 字段 LV |
| [QosRule.length_of_qos_rule](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2932) | Length16 | — | 复合范围 |
| [PacketFilter.length_of_packet_filter_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3003) | Length8 | components | 整表 LV |
| [RtpMultiplexedMediaIdentificationInformationEntry.length_of_value_part](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3143) | Length8 | — | 复合范围 |
| [MidIdentificationTag.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3158) | Length8 | tag | 字段 LV |
| [QosFlowParameter.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3191) | Length8 | — | 复合范围 |
| [Tmgi.length_of_tmgi_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3249) | Length8 | — | 复合范围 |
| [Non3gppDevice.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3462) | Length8 | — | 复合范围 |
| [RemoteUeContext.length_of_remote_ue_context](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3749) | Length8 | — | 复合范围 |
| [RemoteUeContext.length_of_remote_ue_id](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3753) | Size8 | remote_ue_id | 字段 LV |
| [MbsTaiList.length_of_mbs_tai_list_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3860) | Length8 | tai_list_contents | 字段 LV |
| [NrCgiList.length_of_nr_cgi_list_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3865) | Length8 | nr_cgis | 整表 LV |
| [EcsFqdnAddress.length_of_fqdn_value](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3945) | Length8 | fqdn_value | 字段 LV |
| [EcsGeographicalValidityContents.length_of_spatial_validity_condition_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3954) | Length16 | geographical_service_area | 字段 LV-E |
| [EcsTrackingAreaValidityContents.length_of_spatial_validity_condition_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3959) | Length16 | tracking_areas | 整表 LV-E |
| [EcsCountryWideValidityContents.length_of_spatial_validity_condition_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3964) | Length16 | mccs | 整表 LV-E |
| [EcsSupportedPlmnsInformationList.length_of_ecs_supported_plmns_information_list_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3994) | Length24 | — | 三字节 L |
| [EcsSupportedPlmnInformation.length_of_supported_plmn_information_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3999) | Length24 | — | 三字节 L |
| [EcsEcspInformation.length_of_ecsp_identifier_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4005) | Length16 | ecsp_identifier | 字段 LV-E |
| [N3qaiParameter.length_of_parameter_contents](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4033) | Length8 | — | 复合范围 |
| [ProtocolDescriptionEntry.length_of_protocol_description](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4082) | Length16 | — | 复合范围 |
| [RtpPayloadInformationList.length_of_rtp_payload_information_list](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4102) | Length16 | rtp_payload_information | 整表 LV-E |
| [LVBytes.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4147) | Length8 | value | 字段 LV |
| [WideTLVEpcoSupportIndicator.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4153) | Length8 | value | 字段 LV |
| [WideTLVOctets4.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4159) | Length8 | value | 字段 LV |
| [WideTLVERequestedQosRules.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4165) | Length16 | value | 字段 LV-E |
| [WideTLVERequestedQosFlowDescriptions.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4171) | Length16 | value | 字段 LV-E |
| [WideTLVEBytes.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4177) | Length16 | value | 字段 LV-E |
| [WideTLVEServiceLevelAaContainer.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4183) | Length16 | value | 字段 LV-E |
| [TLVServiceLevelDeviceId.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4189) | Length8 | value | 字段 LV |
| [TLVServiceLevelAaServerAddress.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4195) | Length8 | value | 字段 LV |
| [TLVServiceLevelAaResponse.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4201) | Length8 | value | 字段 LV |
| [TLVServiceLevelAaPayloadTypeIndicator.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4207) | Length8 | value | 字段 LV |
| [TLVEServiceLevelAaPayload.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4213) | Length16 | value | 字段 LV-E |
| [TLVServiceLevelAaServiceStatusIndication.length](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4224) | Length8 | value | 字段 LV |

### 计数 · 32

| F 定义 | 原标记 | 目标字段 | 位置关系 |
|---|---|---|---|
| [OperatorDefinedDnnCriteria.number_of_dnn_pairs](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1105) | PositiveCount8 | dnn_pairs | 相邻整字节 |
| [OperatorDefinedOsAppCriteria.number_of_app_ids](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1115) | PositiveCount8 | app_ids | 相邻整字节 |
| [OperatorDefinedSnssaiCriteria.number_of_snssai_pairs](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1126) | PositiveCount8 | snssai_pairs | 相邻整字节 |
| [PayloadContainerEventNotification.number_of_event_notification_indicators](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1157) | PositiveCount8 | indicators | 相邻整字节 |
| [PayloadContainerMultiplePayloads.number_of_entries](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1168) | PositiveCount8 | entries | 相邻整字节 |
| [PayloadContainerEntry.number_of_optional_ies](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1174) | Count4 | optional_ies | 隔字段 |
| [SorTimeValidityInformation.number_of_time_periods](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1596) | Count8 | time_periods | 相邻整字节 |
| [SorGeographicalAreaDescriptions.number_of_geographical_area_descriptions](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1615) | Count8 | descriptions | 相邻整字节 |
| [SorPolygon.point_count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1650) | Min3Count4 | points | 打包 |
| [SorTaiOfPlmnList.number_of_tai_of_plmns](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1659) | Count8 | tais | 相邻整字节 |
| [SorTaiOfSnpnList.number_of_tai_of_snpns](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1669) | Count8 | tais | 相邻整字节 |
| [SorTacList.number_of_tacs](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1679) | PositiveCount8 | tacs | 相邻整字节 |
| [ExtendedCagTimeValidityInformation.number_of_time_periods](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2186) | PositiveCount8 | time_periods | 相邻整字节 |
| [SnssaiLocationValidityNsAos.number_of_nr_cgis](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2454) | PositiveCount16 | nr_cgis | 相邻整字节 |
| [MappedEpsBearerContext.number_of_eps_parameters](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2900) | Count4 | eps_parameters | 打包 |
| [QosCreate.count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2946) | Count4 | filters | 打包 |
| [QosAddFilters.count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2957) | PositiveCount4 | filters | 打包 |
| [QosReplaceFilters.count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2963) | Count4 | filters | 打包 |
| [QosDeleteFilters.count](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2969) | PositiveCount4 | identifiers | 打包 |
| [RtpMultiplexedMediaIdentificationInformation.number_of_entries](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3138) | Count8 | entries | 相邻整字节 |
| [QosFlowDescription.number_of_parameters](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3185) | Count6 | parameters | 打包 |
| [Non3gppDelayBudgetEntry.number_of_qfis](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3411) | Count8 | qfis | 条件 |
| [UrspRuleEnforcementReport.number_of_connection_capability_identifiers](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3433) | PositiveCount8 | connection_capability_identifiers | 相邻整字节 |
| [Ipv4ConnectionInformation.number_of_ipv4_port_ranges](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3489) | Count8 | ipv4_port_ranges | 条件 |
| [Ipv6ConnectionInformation.number_of_ipv6_port_ranges](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3505) | Count8 | ipv6_port_ranges | 条件 |
| [Ipv4v6ConnectionInformation.number_of_ipv4_port_ranges](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3516) | Count8 | ipv4_port_ranges | 条件 |
| [Ipv4v6ConnectionInformation.number_of_ipv6_port_ranges](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3522) | Count8 | ipv6_port_ranges | 条件 |
| [RemoteUeContextList.number_of_remote_ue_contexts](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3744) | PositiveCount8 | remote_ue_contexts | 相邻整字节 |
| [MbsSecurityContainer.number_of_mbs_security_keys_sets](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L3876) | Count8 | mbs_security_keys_sets | 相邻整字节 |
| [N3qaiEntry.number_of_qfis](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4021) | Count8 | qfis | 相邻整字节 |
| [N3qaiEntry.number_of_n3qai_parameters](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4023) | Count8 | parameters | 相邻整字节 |
| [RtpPayloadInformation.number_of_rtp_payload_types](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4108) | Count8 | rtp_payload_types | 相邻整字节 |

### 选择码 · 15

| F 定义 | 原标记 | 保留原因 | 处理 |
|---|---|---|---|
| [SorGeographicalAreaDescription.type_of_shape](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L1633) | Selector4 | 局部判别 | 保留 T 或判别码 |
| [QosRule.rule_operation_code](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L2933) | Selector3 | 局部判别 | 保留 T 或判别码 |
| [WideTLVEpcoSupportIndicator.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4152) | Selector16 | 16 位 T | 保留 T 或判别码 |
| [WideTLVOctets4.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4158) | Selector16 | 16 位 T | 保留 T 或判别码 |
| [WideTLVERequestedQosRules.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4164) | Selector16 | 16 位 T | 保留 T 或判别码 |
| [WideTLVERequestedQosFlowDescriptions.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4170) | Selector16 | 16 位 T | 保留 T 或判别码 |
| [WideTLVEBytes.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4176) | Selector16 | 16 位 T | 保留 T 或判别码 |
| [WideTLVEServiceLevelAaContainer.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4182) | Selector16 | 16 位 T | 保留 T 或判别码 |
| [TLVServiceLevelDeviceId.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4188) | Selector8 | 8 位 T | 保留 T 或判别码 |
| [TLVServiceLevelAaServerAddress.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4194) | Selector8 | 8 位 T | 保留 T 或判别码 |
| [TLVServiceLevelAaResponse.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4200) | Selector8 | 8 位 T | 保留 T 或判别码 |
| [TLVServiceLevelAaPayloadTypeIndicator.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4206) | Selector8 | 8 位 T | 保留 T 或判别码 |
| [TLVEServiceLevelAaPayload.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4212) | Selector8 | 8 位 T | 保留 T 或判别码 |
| [TV4ServiceLevelAaPendingIndication.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4218) | Selector4 | 共享字节 | 保留 T 或判别码 |
| [TLVServiceLevelAaServiceStatusIndication.tag](../../experiments/poc/nas-authoring-34/preview-f/nas_ies.proto#L4223) | Selector8 | 8 位 T | 保留 T 或判别码 |

