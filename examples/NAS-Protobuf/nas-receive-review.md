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
