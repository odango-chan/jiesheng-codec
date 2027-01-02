# #68 · 取消异常声明后，接收端能从哪里得到结论

[完整临时 PB 与反例](nas-receive-example.md) · [前轮异常对照](direct-review.md) · [早期接收边界](README.md#receive-audit)

**取消全部 RETAIN_PARENT。** 上轮把能保留父结构的试验结果直接作为接收策略，混合了字节证据、值是否合法和接收后如何使用。X.680 §53 规定异常标识的表达，未规定保留父值。此轮不引入替代标记。既有 SIZE、单值、内容约束和 WITH COMPONENTS 只描述值集合。消息字段仍直接复用原 IE。正式作者稿、冻结规范与运行时保持原样。

## 1 · 先判错误性质

沿用 TS 24.501 V19.6.2 和 TS 24.007 V19.5.0。以下页码均为 PDF 页。原文核对记录包括 [通用处理](https://github.com/odango-chan/jiesheng-codec/actions/runs/53226131688/job/164828074067)、[消息](https://github.com/odango-chan/jiesheng-codec/actions/runs/53225980731/job/164827582245)、[使用点及上限](https://github.com/odango-chan/jiesheng-codec/actions/runs/53226131688/job/164828074195)、[身份](https://github.com/odango-chan/jiesheng-codec/actions/runs/53225980731/job/164827582124)、[内部结构](https://github.com/odango-chan/jiesheng-codec/actions/runs/53225980731/job/164827582199)、[过程](https://github.com/odango-chan/jiesheng-codec/actions/runs/53225980731/job/164827582135) 和 [过程补查](https://github.com/odango-chan/jiesheng-codec/actions/runs/53226241265/job/164828440593)。临时 Actions 核对发行文件的 SHA-256 后按页查证，不依赖本地副本。正式检查不依赖远端 PDF 下载。

1. [24.501 §8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=780) 将消息表的长度栏列为非规范性提示。它能帮助构造样本，不能独立推出接收上限、CHOICE 选择臂或错误类别。本次仍比对旧 49 处区间，不能据此背书接收时的全部硬界。
2. [24.007 §11.4.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=119) 将保留码及违反值部语法的内容归入语法错误。Type 4/6 已知值部之外的多余位按规则忽略，不能越过实际物理末端。短于当前版本只有按早期版本正确编码时才有兼容依据。未读完声明的物理范围和已收齐但内部分支缺字段是两个不同问题。保留原字节供观察也不表示有效值含有这些字节。
3. [24.501 §7.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=773) 明定 §§7.1–7.8 的先后顺序。先判消息边界及前置错误。[§7.5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=776) 对必选 IE 错误区分接收角色及特定过程，不能直接用 #96 替代全部处理。[§7.6](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=777) 另有未知、乱序、重复规则。[§7.7.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=778) 对已判定语法错误的可选 IE 按缺席处理。条件 IE 另按 §7.7.2，容器按 §7.7.3。使用点的 M/C/O 只帮助选择已知错误的处理分支。
4. [§7.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=779) 的语义错误优先按 §§5、6 的具体过程处理。没有专门反应时才适用后备规则，UE 和网络的 STATUS 义务不同。某个值不符合发送约束，不能单凭这一点判成语法错误、确定语义错误、丢弃整条消息或认定接收成功。

## 2 · 重新打开原来没有差异的五处

| 使用位置 | 3GPP 依据 | 核对结果 |
|---|---|---|
| RegistrationRequest.additional_guti | [§8.2.6.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=789)、[过程](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=348)、[§9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) | UE 在规定场合提供已有 5G-GUTI。接收过程还要区分身份是否有效以及分配方。不能把“选中 GUTI”与“该 GUTI 有效”合并 |
| RegistrationAccept.five_g_guti | [§8.2.7.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=797)、[身份编码](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=902) | 供网络分配 5G-GUTI。不能把不同身份交给 UE 作为已分配 GUTI。未找到允许把任意父身份直接当有效 GUTI 的条款 |
| ConfigurationUpdateCommand.five_g_guti | [§8.2.19.3](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=821)、[配置更新](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=307) | 分配新 GUTI，旧身份和新身份处理由过程决定。三处都保留身份臂及码 2 配对检查 |
| RegistrationComplete.sor_transparent_container | [§8.2.8.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=804)、[§9.11.3.51](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=972)、[图 4 和表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=973)、[注 4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=976) | 确认分支码 1，头加 16 字节 MAC。更新分支码 0 还需 CounterSOR。17 字节的更新缺内部字段，不可保留为确认。完整的较长更新须另判用途。MSSI 是支持指示，早期版本的差异也不能靠长度处理 |
| PduSessionEstablishmentRequest.suggested_interface_identifier | [§8.3.1.15](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=841)、[§6.4.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=684)、[§9.11.4.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1058) | W-AGF 建议 IPv6 接口标识符，UE 到网络不携带 SMF 链路本地地址。保留码、缺 IPv4v6 所需字节或指示附加地址却没有该地址属于结构检查。IPv4 加多余字节不能因为长度相同就当 IPv6 |

### 为什么旧差分没发现

三个身份位置原来只跑定长头，跳过了变长 SUCI。[§9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=903) 的 IMSI 格式可用空保护方案、零 PKI 和 BCD 输出构造等长样本。示例中的 11 字节 V 分别为首字节 0xf2 的 GUTI 和首字节 0x01 的 SUCI。后者是身份结构反例，不断言它是可用于这些位置的合法用户。两者不应因为长度相同而合并。完整合法的另一种身份是否构成消息级语义冲突仍需过程判断。不能统一宣布三例都要保留或都要忽略。

对 SOR 和建议接口标识，前轮只枚举了自洽的臂和长度，未覆盖不完整分支、保留码及额外字节。可选 IE 确定发生值部语法错误时，§7.7.1 已给出通用动作。对于自身结构完整但用途不同的值，只记录条件不满足，不能凭空补写网络行为。

## 3 · 其余十二处逐条核对

[身份共用表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=902) 描述各实际码与分支。[NSSAI 表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) 的收件人和列表种类必须同时核对。下表中“过程”表示值部语法已成功但仍有使用条件要核对，不能将其默认为合法输入。对于已确认的语法错误，沿用上文通用接收顺序。

| 使用位置 | 原文 | 删除异常后仍需保存的事实 |
|---|---|---|
| RegistrationRequest.requested_nssai | [§8.2.6.5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=788)、§9.11.3.37 注 1 | 列表至少 1 项，发送至多 8 项。一般接收文本为存完整列表，UE 接收 Allowed 的截取条款不可移植到网络。超过 8 项标为违反约束，读取所有完整项不等于承诺过程接受 |
| RegistrationAccept.allowed_nssai | [§8.2.7.5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=797)、§9.11.3.37 注 2 及正文 | 发送至多 8 项，UE 收到更多时保留前 8 项，余部忽略。物理消费仍到 IE 末端 |
| ConfigurationUpdateCommand.allowed_nssai | [§8.2.19.5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=821)、§9.11.3.37 | 同上，不按消息名或 IEI 猜限额 |
| RegistrationAccept.ciphering_key_data | [§8.2.7.35](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=800)、[§9.11.3.18C](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=928)、[表 1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=932) | 总长 34..2675，扣除 T 和 L 为 31..2672。至多 16 个数据集，超数保留前 16 个。超长字节处理另见 24.007 §11.4.2。31 与旧基线下限 30 的差异不能靠表 8 强行放宽。试验的 45 个独立测量点不保证可实现 |
| ServiceRequest.five_g_s_tmsi | [§8.2.16](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=814)、[§5.6.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=533)、[身份图 5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=899) | 必须提供有效 S-TMSI。保留码 4 和身份臂。MAC 也可占 7 字节。必选值部语法错误按 §7.5，再按具体过程处理有效性 |
| SecurityModeComplete.imeisv | [§8.2.26.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=829)、§9.11.3.4 | 请求条件与码 5 分开。IMEI 共用臂，EUI-64 也可占 9 字节。不能只检查长度或共享臂 |
| SecurityModeComplete.non_imeisv_pei | [§8.2.26.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=830)、[身份图 7、8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=899) | 码 6 配 MAC 或码 7 配 EUI-64。资质与可用性属于发送过程，不能从任意其他外形合规的身份推断 |
| NetworkSliceSpecificAuthenticationCommand.s_nssai | [§5.4.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=342)、[§8.2.31](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834) | 命令要求相关 HPLMN 或 SNPN 的 S-NSSAI。结合 [§9.11.2.8 注 5](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=873) 排除映射成分 |
| NetworkSliceSpecificAuthenticationComplete.s_nssai | [§5.4.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=343)、[§8.2.32](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834) | 对关联 EAP 响应作相同约束。LV 的 V 长度 2 在共享表中有定义，不能把它等同于保留码 |
| NetworkSliceSpecificAuthenticationResult.s_nssai | [§5.4.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=345)、[§8.2.33](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=835) | 对结果关联的 S-NSSAI 同理。V 长度 3 在共享表中明确保留，与有定义的长度 2 且位置不合规分开 |
| RelayAuthenticationRequest.eap_message | [§8.2.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=837)、[过程正文](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=524) | 发送方填 EAP Request。沿用 [RFC 3748 §4](https://datatracker.ietf.org/doc/html/rfc3748#section-4) 的 Code 1，非 Request 不能仅凭首字节推为 NAS 外框损坏。UE 的转交职责另判。试验没有验证完整 EAP |
| PduSessionModificationRequest.non_3gpp_delay_budget | [§8.3.7.16](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=851)、[§9.11.4.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1110)、[字段条件](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1112) | 表 8 给出 6..n，IE 定义的总长下限为 8，对应 V ≥ 5。不能把表中下限换成接收放行 V=3 或 4 的授权。短值须另证历史兼容或判定语法错误。列表还需核对 QFIPI 和 PFPI |

## 4 · 哪些量不能合并

- **字段定义**由原 IE 提供。沿用四个类型引用，不重复 17 个业务成分，不用字段路径字符串。CONSTRAINT 不是发送开关。普通结构读取成功后，可取得同一条件的判定结果，构造时重新检查。没有为 17 个位置建立程序内处理表。
- **限制值和保留数**可能相同，但用途独立。用三处相同的 1..8 与相同的 V 上界 72 即可构造反例。只删除两个 Allowed 的保留事实，描述符中剩下的三个列表约束将无法解释为什么同一后缀在不同使用点处理不同。把判断藏在消息名称、收发方向字符串、标签或默认截断逻辑里都会引入隐含业务规则。继续用已有 receive_keep_items 表达独立的接收事实。Ciphering 的既有 receive_prefix_octets 与 receive_keep_items 亦未改名或重定义。
- **完整定界和有效值**分开。只有收齐外层范围时才允许跳过已经被规定忽略的后缀。因上限而不读取后缀，不等于允许实际输入比 L 短。45 组旧参数的差分比较仍使用原测量合同，它不是独立的协议解释器。
- **可删性结论**是 17 个统一保留父值的异常声明都可移出试验稿。精简不能抹去第 9 章明文规定的接收动作。仅依赖 ASN.1 值集合与 NAS 第 7 章不能覆盖全部过程，故没有把所有差异统一解释成 §7.7.1，也不补一个“默认保留”分支。

## 5 · 差分结果和复核入口

[五份源码、Python 生成类、FDS 与 reception.json](https://github.com/odango-chan/jiesheng-codec/actions/runs/53226618288/artifacts/18437100226) · [日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53226618288/job/164829637524) · [基线比较](../../experiments/poc/nas-authoring-34/nas_receive_review.py) · [候选探针](../../experiments/poc/nas-authoring-34/nas_receive_probe.py)

| 比较项 | 结论 |
|---|---|
| 作者成本 | 相对上轮 224,429 → 223,984 字节，少 445 字节。含导入的描述符 249,046 → 248,917，少 129 字节。相对正式稿源码少 1,245 字节，描述符仍多 1,108 字节 |
| 结构 | 58 个入口，488 个顶层业务及辅助类型、2,134 个字段的顺序、编号、类型和 oneof 归属不变。178 个 IE 普通区间复验。排除字段选项后比较结构，选项另测。Pyright 的 12 个业务跳转保留，先前移出的两个枚举仍不可跳转 |
| 原语料 | 1,936 个结构状态、1,352 个头部形状。17 个被审位置的构造判定按旧条件核对。2,526 个局部外框中，290 个输出字节相同、2,236 个同拒，外框 V 和消费末端一致。早前已并入普通 V 下限的 4 处有 8 个中间谓词差异，最终外框行为一致 |
| 接收观察 | 上轮被当成可恢复的 735 个局部输入，逐字段计数仍一致。本轮只断言它们在原普通长度界内且违反位置约束。没有把它们全部发布为有效值。45 个独立测量对照一致 |
| 两种完整消息布局 | 5 条输入均先读取再重写底层结构。3 条合法原字节往返。另 2 条分别报告认证的映射成分和 Relay 的内容条件不合，不能按原值发送。62 个截断与 5 个尾随样本均拒绝。没有擅自把两条违反约束的值定为接收成功 |
| 五个重点位置 | 15 个位置和样本组合。6 个符合本次位置谓词，4 个存在用途差异，4 个已知值部语法异常按 O 缺席，1 个完整更新需再判用途。外框后放置哨兵并检查每个截断。样本含两种 MSSI 值，不能据本次确认分支检查推断早期版本或能力条件 |
| 列表差分 | 30 个超过 8 项且仍在 V 界内的样本。两处 Allowed 合计 20 个截到 8 项，Requested 的 10 个读完并标记超数。仅删除 Allowed 的两个接收限额后，30 个都读完，构造、物理终点与其他测量不变 |

**最小分离样本**是八个单字节 SST 项（各带一字节 L）再接 0xff，外层 V 为 17 字节。两处 Allowed 在八项后忽略余部，保留 8 项。Requested 按普通逐项读取，最后一项的 L 超出已收齐的父界，本组按可选 IE 语法错误处理。三处物理终点均为 17。去掉保留数后，三处都不能按正常 LV 读出第九项。因而同一 SIZE 不能同时表述允许发送的项数和接收方是否应检查余部。

**证据限制**。NAS 业务条件在 PB。旧规则、真实字段和预期数据只用于对照。新探针不按 GUTI、SOR、NSSAI 等业务名称、码值或标签分派。五处反例用独立 PB 投影和按条文给出的已知长度、保留码分类，检查低位枚举、组合判定、收齐的外框和后续动作。它们没有独立完成每个 IE 的所有内部字段解码。反例是测试输入，不充当运行时规则。完整 PDU 只覆盖上述两种布局。还没有证明所有过程、错误优先级、预算或事务回滚等价。

**建议撤销前轮的统一异常方案。** 保留值域声明和可复用的通用接收规则，把不能从值域推导的接收事实明确保留在 PB。不要将观察结果直接当成有效 PB 输出。对旧作者稿的 49 个普通位置区间应依据各自的规范性正文另核接收方向，本轮未据第 8 章的非规范性提示更改它们。
