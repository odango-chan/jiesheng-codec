# #68 · 反向审计现有 NAS 自定义选项

[作者稿](README.md) · [六项扩展定义](nas_options.proto) · [上一轮 ASN.1 对照](option-audit.md) · [值域与接收依据](domain-audit.md) · [定界和历史省略项](boundary-audit.md)

**建议停止扩展 SEND。** 20 条中有 19 条能在对应的发送值域上用 ASN.1 标准构造表达，其中 4 条与现有长度下限重复。剩下 1 条检查不透明 EAP 内容的首字节。发送时机、接收截取、线上布局以及协议出处各自需要独立依据。保留这些依据，才能讨论移出作者稿。此次没有提出任何新 Protobuf 写法。

以 [df0ec78d](https://github.com/odango-chan/jiesheng-codec/tree/df0ec78d45180d4f61e3904affb46637ebe3f5c5/examples/NAS-Protobuf) 为基线。复用 371 + 125 个历史位置、10,950 条展开路径、固定宽度与端点表、身份首字节表及原有 20 条条件清单。按声明计一次，不按使用路径重复收费。整个试验只在 Actions 临时目录删除既有标记、重新编译和还原，不写入作者稿、Language V1 或运行时。

## 一、六项扩展共 1,139 次使用

| 原有选项 | 次数 | 可用的标准构造或推导 | 仍需独立保留的内容 |
|---|---:|---|---|
| MESSAGE | 58 | 58 个表号符合条款号加 .1.1。入口组成可由 SEQUENCE 描述 | 入口身份、EPD、57 个消息码参与调度。名称、条款、表号宜交出处索引。方向和 significance 留给协议过程或展示。安全保护外层没有独立消息码 |
| IE | 178 | V 投影为 OCTET STRING 后可用 SIZE。沿用 60 对固定位宽端点、175 个表号的复原结论 | 保留独立长度和 IE 身份。名称、条款及三个例外表号需保留来源，不能从 PB 类型名猜 |
| M | 304 | 在本稿消息层，V、LV、LV-E 和 M 完全对应。SEQUENCE 必需成员无需 OPTIONAL | 外框仍由 M 承载，直接删掉会丢失格式和角色。没有把相关性计为净收益 |
| C | 101 | 消息层 3，内部 98。已知的组合可用 WITH COMPONENTS | 条件何时成立需要独立依据，3 处消息层均为 pdu_session_id。内部还含一处 repeated，不能用 PB 的 HasField 代替列表存在性 |
| O | 478 | 消息层 363，内部 115。可缺席的成员可对应 OPTIONAL | 区分可选和条件必需，保留 IEI、格式及接收语义，另有一处仅解码的未知 IE 集合 |
| SEND | 20 | 19 个使用点，见下表 | 限定发送值域及调用时机，不能反向约束接收。保留多行的分组和顺序 |

六个选项都来自原稿。`option` 是 Protobuf 语法，M/C/O 等标识符并非 ASN.1 关键字。表号拼接与特定 NAS 头类型的角色映射仅在这份基线校验过。即使源码不写，也必须保留约定、显式例外与校验。两个未填的 specification 属性没有可回收的使用字节。

## 二、逐条反查 SEND

依据 [X.680 §§50、51.2、51.4、51.5、51.8、51.9](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.680-202102-I%21%21PDF-E&lang=e&type=items#page=105) 与[当前发送条件定义](../../docs/engineering/language/type-system.md)。同一行的所有条件同时成立，多行取完整备选的并集。只对已出现的发送值检查。没有证据支持把发送约束改成共享 IE 的双向约束。

| 位置 | 条数 | 对应关系和处置 |
|---|---:|---|
| Requested NSSAI、两处 Allowed NSSAI | 3 | SEQUENCE (SIZE (1..8)) OF。项数独立于总字节。9 个两字节项仍在 72 字节内 |
| AccessTechnologyUtilizationControl | 4 | 唯一 bytes 成员覆盖完整 V，发送下限与使用点最小 2 字节相同，可共用一次测量。ConfigurationUpdateCommand 第五处没有该下限 |
| 3 个 GUTI、1 个 S-TMSI、1 个 IMEISV、2 个非 IMEISV PEI 备选 | 7 | WITH COMPONENTS 限定 CHOICE 臂和判别值。共享 IMEI / IMEISV 臂不能唯一决定 3 或 5，IMEISV 需保留 5 |
| RegistrationComplete 的 SOR | 1 | 限定 acknowledgement-data 和码 1。即使能复原码值，也必须保留对输入码和选臂是否一致的检查 |
| 网络切片专项认证的 Command、Complete、Result | 3 | 两个映射字段均 ABSENT。1 字节 SST 加 1 字节 mapped SST 满足上限 4，仍违反组合限制 |
| 建议的接口标识符 | 1 | IPv6 臂、码 2、si6lla 的 BOOLEAN (FALSE) 与链路本地地址 ABSENT 同时成立。缺失或空包装不可当成显式 false |
| RelayAuthenticationRequest 的 EAP | 1 | 保持为协议内容检查。当前是 OCTET STRING，SIZE 只能核对长度，字符 PATTERN 不能索引首八位组。若将来已有结构化 EAP Code，才可直接限制为单值 1 |

### 两个容易误删的条件

下例只展示标准 ASN.1 子类型。假设父类型是 SEQUENCE，判别值按 INTEGER 投影，identity 是嵌套 CHOICE，映射字段是 OPTIONAL。示例不改变当前 PB 的枚举身份。

```asn1
NonImeisvPei ::= MobileIdentity
  (WITH COMPONENTS { ..., type-of-identity (6),
      identity (WITH COMPONENTS { ..., mac-address PRESENT }) }
   | WITH COMPONENTS { ..., type-of-identity (7),
      identity (WITH COMPONENTS { ..., eui64 PRESENT }) })

AuthenticationSnssai ::= Snssai
  (WITH COMPONENTS { ..., mapped-hplmn-sst ABSENT,
                          mapped-hplmn-sd ABSENT })
```

第一例不能改成任意允许码与任意允许臂的笛卡尔积。9 条含 selector/code 的条件中，8 条可从现有选择臂对应的完整枚举符号还原码常量。仍需绑定 selector、保留实际收到或填写的码值，并检查二者一致。试验中省略 code 后的中间文件只能供 protoc 计量。现行合同要求完整配对，进入语义检查前必须恢复。

## 三、格式和方向需要单独保留

- **外框与标签**。消息层 669 处带格式，365 处带主 IEI，8 处还带备用 IEI。备用标签、宽度及条文依据应保留在标签映射中。不能从字段号推导。3 处 C 和 362 处 O 都可带标签，无法据此区分 C 与 O。
- **TV 的 35 个半字节**。31 处从无动态分支的内容位宽得到 4。另 4 处内部只有 Octets1，结构得 8。RegistrationAccept 的 non_3gpp_nw_policies、SecurityModeCommand 的 imeisv_request，以及 UlNasTransport 和 ControlPlaneServiceRequest 的 release_assistance_indication 必须保留 4 位交接。这里没有证明 Octets1 高半字节的原样回写。
- **241 个 wire_role**。保留 NAS 专用类型语义时，58 个 EPD 和 57 个消息码角色可由类型恢复，实际数值仍取消息元数据。其余 126 个先保留。SecurityHeaderType 在普通消息和安全保护外层对应不同角色。不能把所有 UInt4 当备用位。4 处显式 repetition 零值也未计入省略，缺失和显式零在描述符中有区别。
- **使用点限制**。57 个普通端点中沿用 3 个可恢复项，余下 54 个保持独立。只有发送侧的三个字节端点与一个项数上限可分别作为 V 的 SIZE 与列表 SIZE 理解。CipheringKeyData 的单列表绑定在当前结构中唯一，但成员名属于原始证据。本次只随协议规则迁出，不计自动省略。
- **过程和接收**。CipheringKeyData 发送要求 31..2672 字节和至多 16 项。接收前缀 2672 字节与保留 16 项分别处理。17 个 31 字节片段只有 527 字节，字节上限不能代替项数。Non3gppDelayBudget 的发送下限 5 不能覆盖类型下限 3。未知 IE 的 decoder_only、encoding_order 及重复策略应交由过程与编码规则维护。在有承接者前保留这些声明。
- **迁移条件**。文档出处可移入可追溯的索引。收发方向由具体使用位置的协议规则确定。超界截取、忽略和错误归属保留在接收处理中。仅从有效值不能恢复被丢弃的输入。若删除作者属性却没有独立来源，当前的单一作者稿就不再自足。

## 四、精简效果

[试验与还原](../../experiments/poc/nas-authoring-34/reverse_options.py)按现有源码实际删除片段计 UTF-8 字节。五份源文件总量含选项定义。三个临时副本均用 protoc 37.1 单独编译，全部 Python 存根逐字节一致。表中描述符含导入，数值为还原前的大小。

| 累积步骤 | 源码字节 | 本步减少 | 累计减少 | 描述符字节 |
|---|---:|---:|---:|---:|
| 原稿 | 225,229 | 0 | 0 | 247,809 |
| 沿用上轮 175 个 IE 表号、120 个固定端点、3 个使用点端点 | 219,079 | 6,150 | 6,150 | 245,264 |
| 加入本轮可复原项 | 215,057 | 4,022 | 10,172 | 244,023 |
| 另将余下方向信息外置 | 213,870 | 1,187 | 11,359 | 243,409 |

**本轮新增 4,022 字节的构成**为 58 个消息表号 1,142、115 个头角色 2,238、31 个 TV 位宽 434、4 条重复条件 152、8 个选择码 56。前三类的复原分别依赖表号惯例、NAS 类型角色约定与独立结构宽度。加上前轮可恢复项合计 4.52%。不叠加上一轮更换选项定义的 1,838 字节，那是另一套试验。

20 条 SEND 原文共 1,229 字节。其中只有 208 字节计入上述可恢复项。外置其余 1,021 字节及 166 字节方向参数，作者稿累计减少 5.04%。**外置的 1,187 字节只改变信息保存位置。** 数字没有扣除协议规则、来源索引、显式性记录或约束重写的成本。它不代表整个项目可以净删这么多内容。三种方案均未移除扩展定义。

## 五、验证和反例

[复验日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53218772886/job/164804219769) · [工件](https://github.com/odango-chan/jiesheng-codec/actions/runs/53218772886/artifacts/18433103405) · [局部对照程序](../../experiments/poc/nas-authoring-34/reverse_cases.py)

1. **描述符**。三组副本依次回填 298、514、537 个位置或整行，逐一与原 FileDescriptorSet 比对，含 Presence、枚举、实际参数、声明与条件顺序。前轮的省略位置来自固定账本，新增的选择码依赖原选择臂映射，外置试验还使用按消息与字段绑定的独立测试数据。没有假设裸副本可自行恢复全部历史声明。
2. **发送谓词**。19 个位置逐一对比原规则解释与单独编写的值集合判断。1,936 个 PB 状态中 85 个满足发送谓词，其余 1,851 个不满足。包含缺失、显式 false、空包装、未选臂、伪造配对及 EAP 首字节。只检查 IMEISV 臂会多放行 8 种状态。只查长度会多放行 3 个 S-NSSAI 和 30 个列表样本。这些数量限于所列输入。
3. **局部收发**。另计 2,526 个外框样本，其中 1,352 个使用身份、地址和 SOR 头部形状。原谓词和独立判断分别结合本地长度后，290 个编码结果逐字节相同，2,236 个均拒绝。全部检查接收侧 V、消费终点、后继哨兵和父边界少一字节的截断。735 个样本虽落在长度范围内却不满足发送谓词。这些样本说明方向检查有差异，并未判定它们全部是合法的接收 PDU。
4. **其他变化**。另核对 115 个头八位组、496 个半字节组合、40 个独立的长度和个数边界组合、3 个项数与字节前缀对照、5 个延迟预算下限样本。长度与项数独立枚举时不假设每一对都有真实报文。
5. **可复核清单**。工件 review 目录中，reverse-sites.csv 和 reverse-arguments.csv 记录全部扩展及参数，reverse-send.csv 和 reverse-predicates.csv 记录每条条件及各使用位置。reverse-costs.csv、reverse-results.csv、reverse-checks.json 提供源码、还原和验证统计。

这是对现有选项合同的有限差分。试验复用原始协议依据和既有结构判定，没有调用 ASN.1 编译器，也没有用 ASN.1 编码规则重新定义 NAS。外框测试使用已给定的 V，部分载荷是为隔离判别和长度而构造的占位内容。描述符还原一致不证明未还原副本可以加载，也不证明完整 PDU、错误优先级、预算、事务回滚或所有接收过程等价。

**建议**先把四条重复下限列为删除候选，保留第五处对照。用标准子类型记录其余可表达的限制。协议规则能独立承接使用位置、方向及诊断之前，保留原选项和实际判别码。无需再给作者增加方向关键字。
