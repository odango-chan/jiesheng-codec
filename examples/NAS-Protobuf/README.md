# NAS Schema · Protobuf Editions 2023

[全部消息](nas.proto) · [全部 IE 和辅助类型](nas_ies.proto) · [常用类型](nas_types.proto) · [协议枚举](nas_numbers.proto) · [现有 NAS 选项子集](nas_options.proto)

**固定公共库已应用到完整作者稿。** 由五个文件直接生成 Python 类和类型存根。业务文件只写原生 Protobuf，按 `message`、`oneof`、`repeated` 理解 SEQUENCE、CHOICE、SEQUENCE OF。Actions 额外提供有 ASN.1 注释的阅读副本，描述符、生成类和存根均与本目录一致。

[固定库试验](parameter-trials.md#instances) · [派生位置逐项审计](derived-slots.md) · [备用位与外框审计](slot-costs.md) 保留 [迁移前版本](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/README.md) 的统计和反例。下文列出当前差异。

[Draft #68](https://github.com/odango-chan/jiesheng-codec/pull/68) 的直接作者稿。**维护这五个 .proto 文件即可**。从本目录运行 protoc，无需生成输入、ASN.1 编译器、配置表或旧规则库。ASN.1 只提供值与约束的设计思路。[旧版 Protobuf](../NAS-Authoring/README.md) 供反查。[原生 ASN.1 实验](https://github.com/odango-chan/jiesheng-codec/commit/9c88e12fc0399483fcb2d1b450c3046c1adcf251) 留在历史提交。正式 RC1 示例和运行时保持原样。

```sh
mkdir -p out
protoc -I. --include_imports --descriptor_set_out=out/nas.pb \
  --python_out=out --pyi_out=out *.proto
```

Actions 使用 protoc 37.1，并显式提供发行包中 descriptor.proto 的 include 目录。Python 从 nas_pb2 导入消息，从 nas_ies_pb2 导入 IE。运行生产 Load 的准入条件没有改变。

**[19 个非单键 CHOICE 和 VLAN 裁决](#choice-review)** · [验证程序](../../experiments/poc/nas-authoring-34/choice_witnesses.py)

## 固定库迁移的两处局部约束和一个物理位置

依据 [TS 24.501 V19.6.2 原文复核](https://github.com/odango-chan/jiesheng-codec/actions/runs/53163384037/job/164628821334)。范围属于所在结构，公共库不增加业务专用变体。

| 位置 | 作者稿含义 | 验证边界 |
|---|---|---|
| [NS-AoS](nas_ies.proto#L1739) · [§9.11.3.100](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1035) | PositiveCount16 给出二字节计数。局部 Size 限定唯一列表为 1..300 项。每项 36 位 NR Cell ID、4 位备用和 3 字节 PLMN | 遍历 65,536 个计数码。用两种 PLMN 示例逐一往返 1..300 项。300 项的 NS-AoS 为 2,402 字节。检查 0、301、截短和多余字节 |
| [UAS](nas_ies.proto#L2464) · [§9.11.2.18](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=881) | Spare7 在 Boolean 之前，原 uas_services_enabled 保留字段号 1。发送值为 00 或 01，显式 false 与缺席可区分 | 遍历全部 256 个字节，检查低位提取和规范发送 50 01 00 或 50 01 01。未将非零备用位的接收处置设为全局规则 |
| [最大支持包过滤器数](nas_ies.proto#L1904) · [§9.11.4.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1057) | 高 11 位的 UInt11 受局部 Range 17..1024 约束，低 5 位备用 | 遍历 65,536 个双字节值，核对提取、范围判定及合法值的规范发送 |

Size 和 Range 是 [提案约定](../../docs/engineering/language/type-system.md#direct-pb-domain)。嵌套 enum 只存常量，作用域内必须有唯一目标。生成类不执行 NAS 校验。此处 Size 限制项数，公共 Size8 / Size16 则表示单个目标的字节长度。

## 先读几个完整结构

| 入口 | 设计选择 |
|---|---|
| [鉴权请求](nas.proto#L10) 和 [KSI](nas_ies.proto#L642) | 头字段按协议高位到低位排列。Boolean 和 UInt3 合成半字节。M/C/O 给出使用位置和外框 |
| [QoS Rule](nas_ies.proto#L2061) | oneof 给出互斥操作。操作码从 OperationKey 取，DQR 留在同字节。创建有两个必需尾成员，删除无尾，修改的可选尾先出现优先级。PositiveCount4 排除空的添加和删除列表 |
| [SOR](nas_ies.proto#L1145) 和 [扩展 VLAN](nas_ies.proto#L2267) | 形状码 0 有意义。多边形点数下限 3。扩展 VLAN 的两个条件槽区分缺席、显式零和 false，指示位仍需独立的协议解释 |
| [ePCO](nas_ies.proto#L1974) 和 [服务级 AA](nas_ies.proto#L2397) | 具体的外框消息仅由标识、长度和载荷组成。上下行 0023H 的长度宽度不同。AA 的 70H 用两字节长度，A- 共享半字节，其他五种已知项用一字节长度 |
| [Extended LADN](nas_ies.proto#L1677) 和 [N3QAI](nas_ies.proto#L2967) | Size8 只量紧邻目标，Length8 量本地后缀。N3QAI 按物理项计数，丢弃项不能从已读计数中减去 |
| [QoS Flow](nas_ies.proto#L2323) 和 [Remote UE ID](nas_ies.proto#L2725) | 两个 GFBR 臂载荷类型相同，枚举码独立。Remote UE ID 的父级联合判别还不能从子结构恢复 |

## 写法和限制

1. message、oneof、repeated 分别承载 SEQUENCE、CHOICE、SEQUENCE OF。PB 序列化顺序不决定 NAS 位序。按描述符声明顺序读结构，PB 字段号不充当 IEI、判别值或位置。
2. Boolean、UIntN、BitN 分别表示 BOOLEAN、受限非负 INTEGER 和定长 BIT STRING。CodeN 是协议枚举的作用域。OctetsN 表示固定长度。包装值外层存在而内层缺失不能默认为零。生成类不自动检查位宽。
3. 固定库含 46 个值包装和 29 个无数据字段的位置类型。后者通过 37 个嵌套 enum 表达长度、单项目长度、数量、判别码、常量或备用位，合计 265 处引用。不向调用者开放第二份长度、计数或选择码。位置本身不执行派生。长度从前缀字节之后开始。CountN 取随后第一张列表，允许跨过标量。发送前仍须验证唯一来源、适用条件、范围和完整消费。
4. 选择臂用明确的枚举符号对齐。局部 OperationKey 的 OPERATION_CREATE 对应 operation.create。已有同级枚举可复用时，枚举类型前缀后面使用同样的组名和臂名。只有完整符号和数值都唯一时才成立。重命名要联动复核。此约定、单位与边界属于 [Language V1 修订提案](../../docs/engineering/language/encoding-rules.md#direct-pb-transfer)。PB 不提供 NAS 调度。未对应的臂不自动视为兜底。
5. nas_options.proto 只保留 MESSAGE、IE、M、C、O、SEND 的已有子集。未增加布局或判别参数。内部 C/O 仅保留原有成员的角色。旧 COMPONENT 位置没有改挂别的选项。全稿不用 STRUCTURE、COMPONENT 或 nas_rules.proto。没有将业务注释编译进规则。

## 差分证据

[工作流](../../.github/workflows/nas-authoring-34.yml) 的 protobuf 作业先独立编译当前五份源，再检出锁定的旧稿。[本次差分](../../experiments/poc/nas-authoring-34/adoption.py) 逐项验证新版局部域和 UAS 后，才剥离这三处差异比对完整描述符。旧版与 [历史稿](../NAS-Authoring/README.md) 的逐字段对照由 [原验证程序](../../experiments/poc/nas-authoring-34/protobuf_author.py) 单独复跑。

下载 nas-protobuf-review 工件。out-pb/bindings 为当前类、存根和描述符，out-pb/trials/asn-reading/source 为阅读副本。out-pb/review 下的 adoption.json、path-delta.csv、domains.json、instances.csv 和 pyright.json 分别给出结果、逐入口差异、有效约束、实例和类型检查。历史 members.csv 和 notes.csv 位于 out-pb/baseline/review。

| 对照 | 结果与口径 |
|---|---|
| 业务结构 | 58 个消息、178 个 IE、238 个辅助结构。39 组 oneof、183 个臂、100 个 repeated。旧稿 1,973 个成员和其中 553 个 COMPONENT 位置逐一对齐 |
| 真实成本 | 新稿业务结构含 2,094 个字段，其中备用区占 122 个。14 个具体外框另含 40 个字段。75 个公共类型、99 个命名数域，另有 18 个局部选择枚举和两个局部约束枚举。删除标注并未减少所有声明 |
| 展开路径 | 同一 58 个入口和 6 个 IE 种子，折叠外框并扣除备用区得到 9,212 条，旧稿 9,238 条。服务级 AA 归并外框净少 26 条。计入备用区则有 9,976 条，仍把外框作为一个结构位置 |
| 与固定库迁移前比较 | 全展开 10,924 → 10,950，新增 26 条均为 UAS 备用位。两个约束各涉及 2 条既有路径。2,133 个原有单字段 PB 状态逐一相同，新增 1 个备用位置状态 |
| 原始事实 | 670 个消息成员的 M/C/O 与 20 条 SEND 载荷逐项对照。683 个格式、377 个 IEI、77 个显式判别码、32 个计数绑定。372 处旧位宽中 370 处直接吻合，AA 标识改为逐臂宽度，5GSM 备用区从固定 80 位改为可变尾部 |
| 复用旧审计 | [长度记录](../../docs/archive/through-m/length-boundary-v8.csv) 核对 65 个后缀和 13 个单项测量。与 [历史选择](../../docs/archive/through-m/choices-v8.csv) 交叉比对。只换 PB 号不影响 GFBR 键。分别改动添加操作计数下限、QoS 长度宽度、下行 ePCO 外框、GFBR 键可区分 |
| 局部线缆样本 | 17 个无可选 IE 的鉴权消息。QoS 632 组经真实 Python 类原样回写、904 组拒绝，另拒绝 600 个截断。AA 16 个外框，原有 ePCO 样本只测 0023H 两方向。SOR 256 个头中 173 个可定界。VLAN 256 字节形成 27 个规范值。N3QAI 720 个未知项后跟 5QI 的样本，4,800 个截断拒绝 |

<a id="choice-review"></a>
## 非单键 CHOICE 和 VLAN · 以 6ed42db 为基线

五份作者源不变。按 [§4.1.48](../../docs/archive/through-m/audit-48.md)、[§4.1.49](../../docs/archive/through-m/audit-49.md)、[§4.1.50](../../docs/archive/through-m/audit-50.md)、[§4.1.51](../../docs/archive/through-m/audit-51.md) 已建立的值域、方向、定界和处置分工，只复核旧的 [选择清单](../../docs/archive/through-m/choices-v8.csv) 与当前描述符之间的差异。原文复核记录分为 [TS 24.501 与 TS 24.008](https://github.com/odango-chan/jiesheng-codec/actions/runs/53164813509/job/164633324797)、[身份、容器与端口](https://github.com/odango-chan/jiesheng-codec/actions/runs/53165000261/job/164633913549)、[两张 VLAN 图与 TS 24.007](https://github.com/odango-chan/jiesheng-codec/actions/runs/53165207365/job/164634559452)。下文条款默认 TS 24.501 V19.6.2。

**先检查信息是否足够。** SEQUENCE 提供作用域，CHOICE 表示互斥，受约束值集限定有效键。复合键按同一实例中的有序值组处理。开放内容先确认方向、命名空间和边界，再决定处置。用于选择的实际码仍是值的一部分。编码时要求码和所选臂一致，缺码或冲突不得用 PB 字段号、枚举顺序或第一项补齐。以下结论是协议解释及验证依据，未增加 Load 输入或自动派生能力。

### 19 个分支的裁决

| 位置 | 臂数 / 展开位置 | 编解码边界 |
|---|---:|---|
| [移动身份](nas_ies.proto#L200) · §9.11.3.4 | 1 / 10 | 3 和 5 共用 imei_or_imeisv。保留原码，分别检查奇偶、末位填充和长度。由同一个臂反推码会丢信息 |
| [SUCI](nas_ies.proto#L247) · §9.11.3.4 | 2 / 20 | 先确认父级 SUCI。格式 1、2、3 走 NAI，停止读取 IMSI 专属字段。0 走 IMSI，4～7 在接收时解释为 IMSI，保留原码，发送不扩大值域。方案 0 取 MSIN，1、2、12～15 取另一臂，3～11 保留。仅检查选择与不透明载荷 |
| [Remote UE ID](nas_ies.proto#L2725) · §9.11.4.29 | 3 / 6 | 类型 1 或 2 且格式 0 取 NAI。仅类型 1 且格式 1 对应 64 位值及 HPLMN。类型 2 且格式 1 无编码定义。类型 3、4 使用对应的移动身份，格式 1 暂不作为正向发送样本 |
| [IPv4 地址](nas_ies.proto#L2745) · §9.11.4.29 | 4 / 8 | 协议 1 时按 bit 5 UDP、bit 4 TCP 选择无端口、仅 TCP、仅 UDP 或二者。IPv4 后先 UDP 再 TCP，长度为 4 + 4U + 4T。两种单端口臂等长，不能按长度选择 |
| [PayloadContainer](nas_ies.proto#L758) · §§9.11.3.39～40 | 1 / 4 | 外部类型 10、15 走各自结构。仅 1～9、11、12 可进入原始内容臂，0、13、14 保留。Registration Request 限定为 5，Control Plane Service Request 取 2、7、8。上下行 NAS Transport 只核对结构候选，过程准入另查。缺少父键不能试解正文 |
| [ePCO 上下行和公共组](nas_ies.proto#L1974) · TS 24.008 表 10.5.154 | 3 / 30 | 两个 common 只转交同一个已读 ID，公共 unknown 仍需定界。0041、0051、0056 双向为两字节长度，0023、0024、0030～0032 仅下行为两字节。已知位于附加容器区时，其余按一字节长度处理，不支持的单元按界忽略。不得把未列值一律当容器或再次读取 ID |
| [QoS Flow](nas_ies.proto#L2323) 和 [N3QAI](nas_ies.proto#L2967) · §§9.11.4.12、9.11.4.36 | 2 / 13 | 分别核对 249、241 个未支持标识。按一字节长度消费一项，原始项数计入该项，结构投影可丢弃。保留下一项。截断不能从下一边界借字节 |
| [Type 6](nas_ies.proto#L1706) · §§7.6.4、9.11.3.98 | 1 / 1 | 即使最高位为 1 也读 TLV-E。252 个补集值中 250 个完整未知项可忽略，7E、7F 必须理解，按 §7.5 上交错误。参见 [TS 24.007 V19.5.0 §11.2.5](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=116) |
| [AA](nas_ies.proto#L2397) · §§9.11.2.10、9.11.2.17 | 1 / 26 | 先认高半字节 A，覆盖 16 个头。低位 1 表示 pending，规范发送 A1，低位 0 保留。另有 6 个完整字节键。234 个未知头中 112 个单字节、107 个短长度、15 个长长度。按各自外框忽略，现有 unknown 的 LVBytes 只直接匹配 107 个短长度。不能声称其他 127 个可由同一个 PB 臂无损回写 |
| [包过滤器组件](nas_ies.proto#L2147) · §9.11.4.13 | 1 / 34 | 25 个已定义，231 个保留。只有整个过滤器定界。保留码后面的 40 00 50 既可能被误当成端口，也可能只是未知数据。停止组件级分析，交给过滤器及所属规则，不猜下一项起点 |
| 合计 | 19 / 152 | 路径是静态引用次数，含互斥分支及嵌套转交，不等于合法报文数 |

Remote UE 在每个列表项重新取键。[图和表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1088) 分配两个端口位，表中另有把 bit 4～8 合称备用的句子。IPv4 按图及四项具体说明处理。16 × 32 个头组合按优先顺序分为 352 个含保留值、20 个无定义、84 个非 IPv4 却有端口指示、16 个移动身份格式 1 及 40 个结构样本。后两类把旧审计的 56 个候选进一步区分。40 个样本按协议顺序从字节解出、经生成类再写回。84 和 16 项不据此断言接收必须拒绝。

### 扩展 VLAN 的局部解释

[图 9.11.4.13.7、.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1069) 与 [表中正文](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1075) 有冲突。正文引入 DEI 时指定 bit 5，说明缺席时也用 bit 5，但说明存在时重复了 bit 6，并出现 EDI 拼写。本稿采用两张图和缺席规则一致的解释。此为项目裁决，未发现可据此宣称标准已勘误的依据。

- 85、86、8A、8B 均为十六进制组件码。普通 C/S-TAG 的 PCP 和 DEI 必有，扩展 C/S-TAG 的 bit 6、5 分别控制 PCP 和 DEI。bit 4～2 和 bit 1 的值槽位置固定。缺席时对应槽为备用，规范发送写零。
- 00 表示均缺席，10 表示只有显式 false，11 表示只有 true，20 表示只有显式 PCP 零。解码检查外层和内层存在性。不能把指示位推广为所有相邻 C 字段的默认布局。
- 四个码 × 256 个输入均经过生成类。普通每码 16 个规范状态，扩展每码 27 个。若误用 bit 6 同时控制两个值，两个扩展码合计 256 个输入的存在性改变，其中 128 个连 DEI 值槽的规范字节也改变。即使字节相同也须检查显式 false。

### 核验材料与限制

[分支验证程序](../../experiments/poc/nas-authoring-34/choice_witnesses.py) 在独立编译后比对 183 个臂，遍历 64 个入口的 10,950 条路径。另查的四种 VLAN 组件合计 136 个位置。下载 nas-protobuf-review，在 out-pb/review 查看 choice-sites.csv、choice-reach.csv、choice-domains.csv、remote-domains.csv 和 choice-summary.json。按结构记录 Python 状态，按独立协议样本检查线缆。对照旧审计的逻辑键集合，不用旧规则产生当前描述符。

生成类可以同时持有不匹配的枚举码和 oneof。既有 164 个数值键也不能保证来源、方向和适用条件。报告中的分支判定仅用于验证，不供加载。ePCO 穷举两个方向的标识与长度宽度，仅验证 17 个外框样本，不覆盖每种业务载荷。未知项丢弃后的规范重编码可以缩短。保留原始证据与恢复过程属于独立义务。

## 哪些仍不能认定等价

- 19 个分支均有协议层分析。不能只凭 oneof 自动推出跨层绑定、列表成员之间的条件、方向及未知项处置。未验证整个生产引擎的双向等价。
- members.csv 的 unproven 记录未逐属性比较的内容。371 个仍在原位置的旧标注至少有一项未直接比较。数字代表检查覆盖，不能据此认定 371 处语义差异。notes.csv 列出仅供人读的标注位置。部分 SIZE 有 IE 或计数类型提供独立证据，其他区间、列表非空、条件组合与连续可选字节仍有缺口。修改注释不会改变描述符。
- [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) §§9.11.2.10、9.11.4.13、9.11.4.36 分别核对 AA、QoS 和 N3QAI。沿用 [条款定位](https://github.com/odango-chan/jiesheng-codec/actions/runs/53150768916/job/164589203612) 与 [过程和字段原文](https://github.com/odango-chan/jiesheng-codec/actions/runs/53150867124/job/164589514686)。Alternative NSSAI 和 SOR-CMCI 可携带空内容，要结合使用位置判断。未知参数跳过后重编码可缩短。VLAN 的项目解释及反例见上文。
- [TS 24.008 表 10.5.154](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 和 [TS 23.032 表 2a](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21) 支持所测外框和形状尺寸。未证明完整接收域、数值约束、首错、恢复、预算和发布等价。未替换生产 Schema，未改 Rust。
