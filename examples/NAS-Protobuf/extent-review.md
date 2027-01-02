# 从项数和单项布局得到长度

[上轮 49 处端点](bounds-review.md) · [试验基线 C](bounds-example.md)

## 结论

**删除 Requested 一处和 Allowed 两处写死的 72。** 这三处保留各自的项数约束，单项字段和逐项 L 已经能给出 V 上限。取消的是作者重复填写的常量，线上整表 L 和每项 L 均保留。前轮 B 正确测出了直接删界带来的区间变化，却没有试验从剩余信息重新建立相同区间。那一轮的“切片普通上限暂留”由本轮限定范围内的推导替代。EAP、Relay 和其他位置裁决不变。

|对象|依据|可计算结果|
|---|---|---|
|S-NSSAI 值部|[TS 24.501 V19.6.2 图 9.11.2.8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=872) 和 [表 9.11.2.8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=873)|SST 必选，SD 和映射成分受存在性条件限制，V 的长度为 {1,2,4,5,8}。其余 L 码保留。没有关联 SD 但需要两种映射成分时仍占 SD 的位置，不能省去 3 字节|
|列表元素|[§9.11.3.37 表 1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) 复用 S-NSSAI 的 L 和 V|每项一字节 L，无逐项 T，单项总长 {2,3,5,6,9}。映射成分属于同一项|
|Requested / Allowed|同表注 1、2，1..8 项|V 最短 2，最长 8 × (1 + 8) = 72，TLV 最长 74。外层 L 的容量 255 仍是独立物理限制|
|Configured / Pending|同表注 3，1..16 项|V 最长 144，加 T 和 L 为 146，交叉核对 [§9.11.3.37 的 Type 4 定义](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=948)|
|Default Configured|[图 9.11.3.53A.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=992)、[§9.11.3.53A 正文](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=995) 和注 3|同样最多 16 项。只嵌入 V，父级数据集的 L 独立计量，不能加上 NSSAI 的 TL|
|认证的三个 S-NSSAI|[命令](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=342)、[完成](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=343)、[结果](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=345) 及表 9.11.2.8.1 注 5|沿用前轮两个 mapped 成分 ABSENT 的位置约束。SST 加可选 SD 只剩 {1,4}，V 上限 4 和 LV 上限 5 都可推导|

[本轮原文核查](https://github.com/odango-chan/jiesheng-codec/actions/runs/53229930879/job/164840367731) 复核固定哈希的 TS 24.501 V19.6.2。另见[通用接收条文记录](https://github.com/odango-chan/jiesheng-codec/actions/runs/53226131688/job/164828074067)和[前轮 17 处裁决](nas-receive-review.md)。[ITU-T X.680 §§51.5.4、51.8](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.680-202102-I!!PDF-E&lang=e&type=items) 中 SEQUENCE OF 的 SIZE 数值项，OCTET STRING 的 SIZE 数八位组，WITH COMPONENTS 约束内部成分。NAS 规定如何排布、测量和处理超限。物理 L 取本次实际长度，绝不固定写入 72。

## 长度与接收的分界

令 D₀ = {0}，Dₙ₊₁ = {d+w | d ∈ Dₙ, w ∈ {2,3,5,6,9}}。按允许项数取并，得到结构上可能的 V 长度。这里仅计长度组合，不证明每个订阅条件都允许这些取值。

|项数|长度包络|其中拼不出的长度|可达长度数|
|---|---|---|---:|
|1|2..9|4、7、8|5|
|1..8|2..72|67、70、71|68|
|1..16|2..144|139、142、143|140|

上限可由每项取最长形状达到。接近上限的空档可以独立复核。每项从 9 缩短的差额属于 {0,3,4,6,7}，每少一整项又减少 9，无法合成差额 1、2、5。即使总长可达，也必须逐项检查实际 L、成分和项数。

- **发送**。由完整的有序值派生每项 L，再求和写外层 L。项数不合法、形状不合法或越过父界均不能靠截断修复。18 字节既可来自两项各 9 字节，也可来自九项各 2 字节。后者违反 8 项限制。
- **接收**。先确定真实外框完整。按 [TS 24.007 V19.5.0 §11.4.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=119) 区分保留值、语法错误和超出的位。按 §9.11.3.37，Allowed 读完八个完整项后可忽略余部，Configured、Pending 和 Default Configured 对应十六项。停止条件是完整项数。若第八项本身截断，不得保留半项。Requested 不能直接套用 Allowed 规则。试验保留完整读取的结构观察，单列超数、额外字节及用途问题，未裁定超限的每一条 Requested PDU 应由网络如何处置。
- **反例**。V=73 可以是八项各 9 再接 FF，也可以是七项各 9 加两项各 5。两者的 Allowed 保留长度分别为 72 和 68，均消费完整 73 字节。直接取前 72 字节会切断第二种的第九项。旧 ordinary 区间对两者均为假，它不决定接收成功或失败。前八项本身不合法也不会因为物理长度超过上限而自动变好。
- **适用范围**。不能推广成任意列表都取“项数 × 类型最大值”。共享字节、对齐、变宽 L、条件分支或跨项关系需要先证明组合成立。试验只对无共享字节的固定宽度可选成分和单一重复 LV 产品推导，按存在性枚举，要求同一长度没有两种布局。无法证明的场合必须保留原约束或停止推导。

## 不能从单字段推出的要求

[初始注册](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=350) 和 [注册接受](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=369) 在相应条件下携带映射信息。[注册更新过程，注 9 前](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=419) 另要求 Requested NSSAI 与 Requested mapped NSSAI 的项数之和不超过 8。在该场景内，后一列表有 m 项，前一列表若存在则 V 至多为 9 × (8−m)。例如 m=1 时最多 63。即使两边各自都符合本地约束，8+1 仍违规。[§9.11.3.31B](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=945) 的单独 Mapped NSSAI 与前者某项自带的映射成分是不同对象。

[部分允许列表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=102) 另有存储数量的联合限制，部分列表至多 7 项，同已允许列表合计至多 8。存储状态不等于当前 PDU 中出现的两个字段。不得在 Rust、Python 或生成器中以名称配对。有限两字段计数在 ASN.1 可用多个 WITH COMPONENTS 分支的并集表达，但当前 PB 试验没有给过程条件或历史状态创建绑定，不能据此声称这些条件已执行。也不应把 63 固化为该位置的一般上限。

## 对照结果

[试验装配及断言](../../experiments/poc/nas-authoring-34/extent_review.py) · [独立子进程内的推导和读写](../../experiments/poc/nas-authoring-34/extent_probe.py) · [Actions 证据](https://github.com/odango-chan/jiesheng-codec/actions/runs/53230629217/job/164842636787) · [完整 PB、FDS、Python 绑定与反例](https://github.com/odango-chan/jiesheng-codec/actions/runs/53230629217/artifacts/18437874332)

|版本|原 49 处仍显式写区间的位置 / 端点|五份 PB 字节|含导入 FDS 字节|相对上一级的变化|
|---|---:|---:|---:|---|
|C|47 / 54|224,040|248,907|前轮保留 72、4 和 EAP 原界，补充其他同类列表|
|D|44 / 51|223,965|248,886|只去掉 3 个 72，少 75 字节源码和 21 字节 FDS|
|E|41 / 48|223,858|248,856|再去掉 3 个 4 和 S-NSSAI 类型上 1..8 的字节区间。类型端点不在原 49 处内|
|F|41 / 48|223,714|248,821|共用 1..16 项，推导 2..144。保留三处局部 8，去掉重复的最小项数和 3 个 16|

原 49 处的口径保持不变，没有把类型级端点算进去。相对 C，F 共少 326 字节源码和 86 字节 FDS。参考稿中仍保留两个独立事实，分别是列表允许的项数、单项的合法布局。二者变化时长度重新计算。

1. 在 C 和各候选上分别遍历 6 处列表、8 处直接 S-NSSAI。所有候选均重新编译，复核 488 个业务及辅助类型的 2,134 个字段形状与既有 Python 跳转。探针只读本版本的 PB，先枚举存在性形状再恢复区间。为复用前轮检查，探针在子进程内将结果填入临时选项视图。磁盘上的源码与 FDS 保持精简状态。试验全程持有描述符对象和选项视图，避免重新取回未经派生的选项。该机制只服务于隔离回放。没有按业务名查表，基准数字只出现在测试断言。业务字段名仅用作普通 PB 定义、反射读写或报告中的标识。
2. 每版 49 × 65,537 = 3,211,313 次普通长度判定与 C 一致。前轮直接删界多出的 216 个列表位置与长度组合和 12 个认证组合均消失。复用的 2,526 个局部外框（290 个发送字节相同、2,236 个同拒）及其 V、消费终点一致。原 45 组测量、15 个重点观察、两种布局的 5 条消息与 67 个截断或尾随检查维持基线。未借此纠正 EAP，未改变先前的其他裁决。
3. 每版另对 6 处列表做 3,186 组局部输入。分别走遍 256 种外层 L、256 种首项 L，然后检查第 K 项前后的坏尾、完整超数和跨界项。对比真实 V、普通长度判定、读取状态、保留项数、重写字节及哨兵。外框逐前缀截断检查。每个可达长度至少给一组构造，未穷举字节串。动态规划按项数保留所有可达总长，1..8 项有 236 个“项数、总长”组合，1..16 项有 920 个。
4. 只将一处 Allowed 的 8 改为 7，未写新的字节上限。普通上限自动变为 63。同一个 8 项短输入拒绝发送，接收取 7 项并消费全部 16 字节。其他 5 个列表位置未变。保持项数不变但把 72 误当截取点的算法不能通过第 73 字节分隔样本。
5. F 另验 12 个嵌套值部样本。分别取 15、16、17 项，最短或最长项，附加或不附加坏尾。核对父级两字节 L 的末端及 oneof 身份。第 16 项之前的坏尾不得交付半个列表。该嵌套路径在 C 中没有等范围的接收对照，只作新增覆盖，未验证整个容器或业务选择码。

**建议采用 D 和 E 的去重方式。** F 的公共基数也能消除重复，但有额外前提。这里试用 repeated 的 SIZE 作为默认结构容量，无覆盖的 Configured、Pending 和嵌套 Default 继承它。Allowed 在位置声明更低容量，Requested 用完整值约束限制项数。基数取交，完整读取或前缀读取的差别仍由前轮 NAS 约定表达。只有能核实全部相关位置时才适合继承，不能把任意 repeated 的 SIZE 当成截取授权。未新增 PB 选项、异常、收发标记或字符串引用。正式 PB、冻结语言和运行时未改。

等价范围限于上述输入和长度模型。未证明所有 PDU、订阅和映射条件、错误优先级、资源预算、回滚或被忽略字节的原样恢复。只重写有效前缀会生成更短的 L，逐字节回放仍需原始输入。

## 隔离编译输入

各段为相对上一级的替换。局部消息列出需替换的行，未列出的字段保留声明顺序。每版单独生成五份完整 PB、描述符、Python 类和存根。字段标签只用于装配审计样本，新推导不读取字段路径、消息名、IEI 或协议数字来选择规则。

### D　只去掉三处 72

~~~protobuf
message RegistrationRequest {
  Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}}}];
}

message RegistrationAccept {
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {min: 1 max: 8}}}}];
}

message ConfigurationUpdateCommand {
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {min: 1 max: 8}}}}];
}
~~~

### E　再去掉三个 4 和单项公共区间

~~~protobuf
message NetworkSliceSpecificAuthenticationCommand {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}

message NetworkSliceSpecificAuthenticationComplete {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}

message NetworkSliceSpecificAuthenticationResult {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}
~~~

~~~protobuf
message Snssai {
  option (IE) = {
    name: "S-NSSAI" clause: "9.11.2.8" table: "9.11.2.8.1"
  };
  option (TYPE_CONSTRAINT) = {with_components: [
    {absent: {slice: {mapped_hplmn_sd: {}}}},
    {present: {slice: {sd: {} mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}
  ]};
  UInt8 sst = 1;
  UInt24 sd = 2 [(O) = {}];
  UInt8 mapped_hplmn_sst = 3 [(O) = {}];
  UInt24 mapped_hplmn_sd = 4 [(O) = {}];
}
~~~

### F　将公共列表的基数放在 repeated 字段

~~~protobuf
message Nssai {
  option (IE) = { name: "NSSAI" clause: "9.11.3.37" table: "9.11.3.37.1" };
  repeated SnssaiValue snssai_values = 1 [(CONSTRAINT) = {size: {range: {min: 1 max: 16}}}];
}
~~~

~~~protobuf
message RegistrationRequest {
  Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV}, (CONSTRAINT) = {sequence_of: {size: {range: {max: 8}}}}];
}

message RegistrationAccept {
  Nssai configured_nssai = 11 [(O) = {iei: 0x31 format: TLV}];
  Nssai pending_nssai = 38 [(O) = {iei: 0x39 format: TLV}];
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {max: 8}}}}];
}

message ConfigurationUpdateCommand {
  Nssai configured_nssai = 18 [(O) = {iei: 0x31 format: TLV}];
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {max: 8}}}}];
}
~~~
