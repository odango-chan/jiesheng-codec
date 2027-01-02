# #68 · 接收限额和 49 处长度约束

[隔离 PB 试验](bounds-example.md) · [上轮接收对照](nas-receive-review.md)

> [后续 72 与 4 的推导试验](extent-review.md) 已补上“删除显式区间并由结构恢复”的对照。下文 B 的差异仅针对直接删界。对 N 和 M 两组，后续结论取代文末暂留建议。

## 为什么之前有 receive_keep_items

旧试验把“构造时最多几项”和“接收时何时可以停止解释余部”分别存成数字。前一个数字有时能复用，后一个动作不能由它推出。**本轮建议删掉重复数字和接收专用字段，保留约束对象的区别。若不接受这个 NAS 约定，结论只能是不能无损全删。** 不建议把接收行为藏在类型名、字段号、方向、IEI 或编译器特例里。

- [X.680 §§51.2、51.4、51.5、51.8、52](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.680-202102-I!!PDF-E&lang=e&type=items) 的单值、值域、SIZE 和内部成分约束用于限定值。OCTET STRING 的 SIZE 数八位组，SEQUENCE OF 的 SIZE 数项。WITH COMPONENTS 可限定映射成分缺席。扩展标记也不指定“丢弃第九项起的余部”。Protobuf 中的 size 与 sequence_of 是这些构造的映射。ASN.1 没有下面的 NAS 处置算法。
- [24.501 §9.11.3.37](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) 的 Requested 和 Allowed 均为 1..8，前者没有后者的截取指令。UE 对 Allowed 存前 8 项并忽略其余八位组。Configured（含默认）和 Pending 对应 16。[§9.11.3.18C](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=932) 的首 16 组与 [总长 34..2675](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=928) 也是两种量。总长减 3 得 V 为 31..2672，两者之间没有乘法推导关系。
- [24.007 V19.5.0 §11.4.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=119) 与 [前轮 24.501 §7.7.1、§7.8 对照](nas-receive-review.md) 仍适用。先检查真实 L 和父界。已知 Type 4/6 多余内容按适用规则忽略，短值需有早期正确编码依据。完整值用途不符、内层语法错误、物理截断各自处理。消费始终以真实外框为准。

**不能只靠删字得到等价实现。** 两个独立声明若在接收端能观察到的信息完全相同，对相同的 V 必须作出相同决定。下文三处 NSSAI 的反例要求两个不同决定。把选择藏到 URI、IEI 或代码里仍然需要业务映射。A 用声明位置保存这个区别，它有成本。若不接受这项编码约定，就保留待裁决状态，不另造一个接收开关。

## 如何只写一次

以下保留 A 的普通 V 界，便于只考察项数。两个字段原本就位于不同的消息中。

```protobuf
Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV size: {range: {max: 72}}}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}}}];
Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV size: {range: {max: 72}} sequence_of: {size: {range: {min: 1 max: 8}}}}];
CipheringKeyData ciphering_key_data = 39 [(O) = {iei: 0x74 format: TLV_E size: {range: {min: 31 max: 2672}} sequence_of: {size: {range: {max: 16}}}}];
```

1. 完整值的 CONSTRAINT 在全部可定界项解析后检查。Requested 的 9 个完整项可观察到超数，不据此宣布网络接受。未读够第九项属于另一问题。
2. 位置 M/C/O 上已有 V 的 size。试验将既有 SequenceOf 类型移到公共选项文件，在同一位置允许一次 sequence_of.size，表示这段结构容纳的完整项。两端均受这个 SIZE 约束。编码时超限拒绝，绝不替发送方截断。接收时只有已获得独立外框、协议明确允许忽略余部、读满 K 个完整项，才跳到实际末端。K 之前的坏项不可吞掉。字节界不授权保留半项，不能在 V=72 处盲切。两处同时声明相同的列表限额会被本试验拒绝。
3. 这是**候选 NAS 编码约定**。需要一个位置差别来选择约束对象，未引入新的 ASN.1 运算符。选项定义增加一个已有类型的字段，删去两个 uint32，保留旧编号。若把两处 SIZE 合成完全相同的声明，或仅以 SEQUENCE OF 上限统一截取，信息仍会丢失。不要把该约定默认扩展到其他列表。若要求连声明位置都不能携带该区别，标准值约束不足以满足全部要求。
4. 最短的有坏后缀示例之一是 V 为 `01 01 01 02 01 03 01 04 01 05 01 06 01 07 01 08 ff`。三处都在 17 字节结束。Allowed 留下 8 项，Requested 中最后一个 L 越过父界，按本组可选 IE 语法错误处理。统一读完会错两处，统一截取会错一处。原始输入才能恢复被忽略的后缀。

## 规范性核对与建议

以 TS 24.501 V19.6.2 为主。复用前轮 17 处的结构和错误判别，补查消息表、IE 正文、过程及转引。Actions 取证记录包括 [49 行](https://github.com/odango-chan/jiesheng-codec/actions/runs/53227350253/job/164832019734)、[IE 图表](https://github.com/odango-chan/jiesheng-codec/actions/runs/53227350253/job/164832019786)、[过程](https://github.com/odango-chan/jiesheng-codec/actions/runs/53227350253/job/164832019684)、[交叉引用](https://github.com/odango-chan/jiesheng-codec/actions/runs/53227509649/job/164832541110)、[附加核对](https://github.com/odango-chan/jiesheng-codec/actions/runs/53227509649/job/164832541071) 和 [委托与结构](https://github.com/odango-chan/jiesheng-codec/actions/runs/53227644032/job/164832968042)。页码为 PDF 页。正式 CI 不下载协议。

|组|位置数|可推导部分及不可省略的事实|
|---|---:|---|
|F|1|#29 的 Octets4 自带 4..4，V 无额外头。可省两端。|
|R|1|#37 在当前 LV 下最大 255 来自一字节 L，可省这个端点。[§8.2.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=835) 写 LV 和 22..65537，二者不相容。[§9.11.3.89](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1024) 的 Type 6 使用两字节 L。建议另案按 LV-E 核对位置和最小值，不能用 255 固化成协议上限。A 保持旧格式。|
|E1|21|[§9.11.2.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=869) 和 [图 9.11.2.2.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=870) 的 Type 6 总长 7..1503，扣除 T 和两字节 L 得 4..1500。LV-E 省 T 后为 6..1502。纠正公共类型后，21 个上限同时可省。旧类型为 4..1501，单删会放宽这 21 处。|
|E2|1|#40 表列 LV-E 7..1503，扣 L 得 5..1501。[Relay 过程](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=524) 要求 EAP Request，[RFC 3748 §4.1](https://datatracker.ietf.org/doc/html/rfc3748#section-4.1) 的 Type 使真实 Request 至少 5 字节。保留下限和内容检查，只有完整的被包含类型能替代下限。采用 E1 后 V=1501 从可过普通长度检查变成越上界，还影响独立 IE。这个修正优先于[早期仅保域的建议](domain-audit.md)，不声称应把收到的 EAP 截短交付。|
|N|3|#06、10、25 合法构造最大 8 × (1+8) = 72。总 L 量整表，每项另有 L。删除 72 会暴露 V=73..144。第 9 个最短项在 V=18 已经可能存在。不能把字节和项数互换。|
|M|3|#31、33、35 由 [§5.4.7](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=342)、[响应](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=343)、[结果](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=345) 和 [§9.11.2.8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=873) 的两个 mapped 成分 ABSENT，合法构造长度只剩 {1,4}。共享结构含 {1,2,4,5,8}。V=2 即使过上限检查也违反用途，去掉 4 还会放开 5..8 的普通区间。|
|I1|2|#05、18 的 4 是表中 6 减 2。[§9.11.3.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=897) 到 [身份编码](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=904) 包括短至 1 的无身份形式。两处用途需单独核实允许的身份和过程前提，不能从共享类型或最短表值推出一律拒绝。暂留旧界。|
|I2|5|#07、09、24 的 GUTI 为 11，#20 的 S-TMSI 为 7，#27 的 IMEISV 为 9。[身份图](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=899) 的固定臂选定后长度可得。反向凭长度不能推码或臂。同长 MAC 与 S-TMSI 是反例。复用[前轮身份测试](nas-receive-review.md)，本次未移除这些普通界。|
|I3|1|#28 的非 IMEISV PEI 表给下限 4。[身份图 7、8](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=900) 中 MAC 和 EUI-64 使用 7、9。需用允许的身份分支约束，禁止用 ≥4 代替身份判别。|
|S|1|#15 的 [SOR 确认](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=973) 为 1+16。更新另需计数等成分，缺字段和完整更新不可等同。仅在确认分支可推出 17。|
|A|1|#43 依 [建立过程](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=684) 与 [§9.11.4.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1058)，建议 IPv6 接口标识的 1+8 可推。9 字节不能证明选的是 IPv6 且没有附加地址。|
|P|1|#30 的 [§8.2.28 注](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=831) 明示测试模式可为 2。V 自身不带 L，65535 没有从 V 自动推出的依据。两个旧端点暂留，上限需独立的父界或承载依据。|
|L|2|#08、14 的 [§9.11.3.111](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1044) 与 [各形态](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1045) 中有内容时占 1。[更新命令](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=296) 的 V=0 可用于[停止使用](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=305)，不能把 1 提为公共下限。|
|U|4|#13、17、19、23 的 [§9.11.3.110](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1044) 转引 [24.301 V19.8.0 §9.9.3.3A](https://www.etsi.org/deliver/etsi_ts/124300_124399/124301/19.08.00_60/ts_124301v190800p.pdf#page=501)。有 octet 3 就须有 4，V=1 忽略。完整形态可用离散集合 {0,2,3} 描述，提供内容时取 2..3。[清除旧值](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=304) 使用 0，不得全局禁止。忽略动作本身不由离散集合给出。|
|D|1|#11 按 [§8.2.7.12](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=798) 和 [LADN 图](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=942)，非空项最低为 DNN 的 1+1 加 TAI 列表的 1+7，合计 10（[DNN](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=869)、[TAI](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=913)）。[§9.11.3.30](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=943) 还要求 UE 超 8 项取前 8。空更新另论。这里发现同类接收义务，不在旧三个参数位置的回放内。|
|T|1|#42 的 [§8.3.1.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=840) 和 [§9.11.4.27](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1086) 只靠通用容器能到 V=1。[24.539 V19.3.0 §5.2.3.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124539/19.03.00_60/ts_124539v190300p.pdf#page=15) 在 DS-TT 建立场景传能力消息，[§8.6.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124539/19.03.00_60/ts_124539v190300p.pdf#page=28) 为 1+至少 4。支持该场景的 5。同页的 NOTIFY ACK 仅 1，故不能提升为公共下限。|

## 试验结果与边界

[三版 Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/53228952619/job/164837172805) · [A/B/C 编译工件及逐项观测](https://github.com/odango-chan/jiesheng-codec/actions/runs/53228952619/artifacts/18437885259) · [比较驱动](../../experiments/poc/nas-authoring-34/bounds_review.py) · [隔离探针](../../experiments/poc/nas-authoring-34/bounds_probe.py)

正式稿中两个 receive 字段各用一次，均在 Ciphering Key Data。上轮试验又为两个 Allowed 各写了一次项数。A 将上轮的 **3 次 receive_keep_items、1 次 receive_prefix_octets 降到 0**，不新建业务类型、同名副本、路径引用或动作枚举。数字只保留在原位的有类型约束里。试验依赖 PB 描述符，基准、Markdown 字段定位和测试数据只用于构造与对比，未作为解析分派规则。源文件和 FDS 大小为五份试验文件合计及含导入的描述符。

|试验|原 49 处中仍有显式区间的位置 / 端点|源码 / FDS 字节|结论|
|---|---:|---:|---|
|上轮|49 / 57|223,984 / 248,917|原始普通长度位置。分方向测量不计入这一列|
|A|47 / 54|223,761 / 248,841|原来 49 处只省 #29 与 #37。源码少 223 字节，FDS 少 76 字节。#37 限定现行 LV。Ciphering 的新位置 size 位于原 49 处之外，单独对照测量|
|B|20 / 27|223,028 / 248,631|在 A 之上再少 27 处。保留 #40 的下限。普通域不同，不建议整体采用|
|C|47 / 54|224,040 / 248,907|在 A 上补入 6 处协议要求。相对上轮净增 56 字节，FDS 仍少 10 字节。新增覆盖不作等价优化计数|
|变异|47 / 54|同 A|仅将 Registration Accept 的 Allowed 从 8 改成 7，旧语料 2 个输出改变。固定 8 项样本从可写、读 8 项变为拒写、读 7 项，物理消费仍为 16。同类型另外两处不变|

- A、B、C 分别将 49 处的名称与原有端点同表格核对。每版 49 × 65,537 = 3,211,313 次整数判定，覆盖 V=0..65536。比较类型、原位界和 L 容量的交集。此处只算连续区间，不代表所有整数都对应合法结构，也不将 V=65536 写进双字节 L。A 和 C 的端点交集均与基线相同。B 的新增 228 对来自 3×72 + 3×4，少的一对为 #40 的 1501。不能以净增 227 抵销。
- 继续在 58 入口编译独立 Python 类、存根和 FDS，对照 488 个业务及辅助类型、2,134 字段的结构与 12 个既有业务跳转。旧稿已移除的两个枚举不在 12 个之内。A 的 2,526 个局部外框有 290 个同字节输出、2,236 个同拒，V 和消费终点相同。B 有一个输出变化（样本序号从零起 1884），另用内部长度自洽的 1501 字节 Request 复现。两版均能定位 V 末端 1503，不能从编码判定反推接收动作。
- A 的原有 30 个超数样本同上轮。另做 3×8 组列表及坏尾测试，比较完整读取、按位置读取、统一截取。逐字节截断及哨兵验证外框。对照 45 组独立测量、15 组焦点观察和两种布局的 5 条整消息，3 条原字节往返，2 条有用途问题，67 个截断或尾随拒绝。Ciphering 只在独立字节数和项数层比较，没有校验每个数据集内部结构。测量的两个最小值不能拼出一份保证有效的列表。
- C 在 A 上增加 6 处独立声明，见[试验稿](bounds-example.md)。Configured 两处和 Pending 一处来自 §9.11.3.37。另有 [§9.11.3.29](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=941) 的 LADN Indication，网络取前 8 个 DNN，以及 §9.11.3.30 的两处 LADN Information，UE 取前 8 个 LADN。这三处均有可变长度，所有位置均由各自外框确定物理终点。C 对原 2,526 个局部外框未观察到差异。扩展检查共 48 组，覆盖单段及双段 LV、K 之前和之后的坏项、空列表和完整超数。LADN Indication 是网络接收，LADN Information 是 UE 接收，不能由方向推断截取。扩展项没有同范围的旧接收基准，不能计入 A 的等价数量。
- 正式 Schema、Language V1 和运行时均未更改。没有完成任意 PDU、所有共享 IE 入口、内部委托、过程状态、首错、资源和事务等价性证明。尤其不能把测试中局部保留项数等同于整条消息的最终有效值。建议采纳 A 的去重原则，EAP 单独裁决，切片普通上限暂留。C 作为补充覆盖，不能据此宣称其他列表全部满足协议。

## 逐位置复核

表中两列 V 只列正式稿实际写出的端点，空格表示未写。消息表给的是总长，详见各 PDF 页。依据 [TS 24.501 V19.6.2 §8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=780)，消息表的长度不具有规范性。不能直接用作硬拒绝规则。

|序号|24.501 节 · PDF 页|原位置|表格式及总长|V 下限|V 上限|裁决组|
|---|---|---|---|---|---|---|
|01|[8.2.1 · 781](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=781)|AuthenticationRequest.eap_message|TLV-E 7-1503||1500|E1|
|02|[8.2.2 · 782](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=782)|AuthenticationResponse.eap_message|TLV-E 7-1503||1500|E1|
|03|[8.2.3 · 783](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=783)|AuthenticationResult.eap_message|LV-E 6-1502||1500|E1|
|04|[8.2.5 · 784](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=784)|AuthenticationReject.eap_message|TLV-E 7-1503||1500|E1|
|05|[8.2.6 · 787](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787)|RegistrationRequest.five_gs_mobile_identity|LV-E 6-n|4||I1|
|06|[8.2.6 · 787](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787)|RegistrationRequest.requested_nssai|TLV 4-74||72|N|
|07|[8.2.6 · 787](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787)|RegistrationRequest.additional_guti|TLV-E 14|11|11|I2|
|08|[8.2.6 · 788](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=788)|RegistrationRequest.requested_lp_wusps_assistance_information|TLV 3|1||L|
|09|[8.2.7 · 795](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=795)|RegistrationAccept.five_g_guti|TLV-E 14|11|11|I2|
|10|[8.2.7 · 795](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=795)|RegistrationAccept.allowed_nssai|TLV 4-74||72|N|
|11|[8.2.7 · 795](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=795)|RegistrationAccept.ladn_information|TLV-E 13-1715|10||D|
|12|[8.2.7 · 795](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=795)|RegistrationAccept.eap_message|TLV-E 7-1503||1500|E1|
|13|[8.2.7 · 797](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=797)|RegistrationAccept.access_technology_utilization_control|TLV 4-5|2||U|
|14|[8.2.7 · 797](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=797)|RegistrationAccept.negotiated_lp_wusps_assistance_information|TLV 3|1||L|
|15|[8.2.8 · 804](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=804)|RegistrationComplete.sor_transparent_container|TLV-E 20||17|S|
|16|[8.2.9 · 805](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=805)|RegistrationReject.eap_message|TLV-E 7-1503||1500|E1|
|17|[8.2.9 · 805](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=805)|RegistrationReject.access_technology_utilization_control|TLV 4-5|2||U|
|18|[8.2.12 · 810](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=810)|DeregistrationRequestUeOriginating.five_gs_mobile_identity|LV-E 6-n|4||I1|
|19|[8.2.14 · 811](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=811)|DeregistrationRequestUeTerminated.access_technology_utilization_control|TLV 4-5|2||U|
|20|[8.2.16 · 814](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=814)|ServiceRequest.five_g_s_tmsi|LV-E 9|7|7|I2|
|21|[8.2.17 · 815](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=815)|ServiceAccept.eap_message|TLV-E 7-1503||1500|E1|
|22|[8.2.18 · 817](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=817)|ServiceReject.eap_message|TLV-E 7-1503||1500|E1|
|23|[8.2.18 · 817](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=817)|ServiceReject.access_technology_utilization_control|TLV 4-5|2||U|
|24|[8.2.19 · 820](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=820)|ConfigurationUpdateCommand.five_g_guti|TLV-E 14|11|11|I2|
|25|[8.2.19 · 820](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=820)|ConfigurationUpdateCommand.allowed_nssai|TLV 4-74||72|N|
|26|[8.2.25 · 828](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=828)|SecurityModeCommand.eap_message|TLV-E 7-1503||1500|E1|
|27|[8.2.26 · 829](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=829)|SecurityModeComplete.imeisv|TLV-E 12|9|9|I2|
|28|[8.2.26 · 829](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=829)|SecurityModeComplete.non_imeisv_pei|TLV-E 7-n|4||I3|
|29|[8.2.28 · 831](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=831)|SecurityProtected5gsNasMessage.message_authentication_code|V 4|4|4|F|
|30|[8.2.28 · 831](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=831)|SecurityProtected5gsNasMessage.plain_5gs_nas_message|V 3-n|2|65535|P|
|31|[8.2.31 · 834](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834)|NetworkSliceSpecificAuthenticationCommand.s_nssai|LV 2-5||4|M|
|32|[8.2.31 · 834](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834)|NetworkSliceSpecificAuthenticationCommand.eap_message|LV-E 6-1502||1500|E1|
|33|[8.2.32 · 834](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834)|NetworkSliceSpecificAuthenticationComplete.s_nssai|LV 2-5||4|M|
|34|[8.2.32 · 834](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834)|NetworkSliceSpecificAuthenticationComplete.eap_message|LV-E 6-1502||1500|E1|
|35|[8.2.33 · 835](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=835)|NetworkSliceSpecificAuthenticationResult.s_nssai|LV 2-5||4|M|
|36|[8.2.33 · 835](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=835)|NetworkSliceSpecificAuthenticationResult.eap_message|LV-E 6-1502||1500|E1|
|37|[8.2.34 · 835](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=835)|RelayKeyRequest.relay_key_request_parameters|LV 22-65537||255|R|
|38|[8.2.35 · 836](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=836)|RelayKeyAccept.eap_message|TLV-E 7-1503||1500|E1|
|39|[8.2.36 · 836](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=836)|RelayKeyReject.eap_message|TLV-E 7-1503||1500|E1|
|40|[8.2.37 · 837](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=837)|RelayAuthenticationRequest.eap_message|LV-E 7-1503|5||E2|
|41|[8.2.38 · 837](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=837)|RelayAuthenticationResponse.eap_message|LV-E 6-1502||1500|E1|
|42|[8.3.1 · 839](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=839)|PduSessionEstablishmentRequest.port_management_information_container|TLV-E 8-65538|5||T|
|43|[8.3.1 · 839](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=839)|PduSessionEstablishmentRequest.suggested_interface_identifier|TLV 11|9|9|A|
|44|[8.3.2 · 842](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=842)|PduSessionEstablishmentAccept.eap_message|TLV-E 7-1503||1500|E1|
|45|[8.3.3 · 845](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=845)|PduSessionEstablishmentReject.eap_message|TLV-E 7-1503||1500|E1|
|46|[8.3.4 · 846](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=846)|PduSessionAuthenticationCommand.eap_message|LV-E 6-1502||1500|E1|
|47|[8.3.5 · 847](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=847)|PduSessionAuthenticationComplete.eap_message|LV-E 6-1502||1500|E1|
|48|[8.3.6 · 848](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=848)|PduSessionAuthenticationResult.eap_message|TLV-E 7-1503||1500|E1|
|49|[8.3.14 · 859](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=859)|PduSessionReleaseCommand.eap_message|TLV-E 7-1503||1500|E1|
