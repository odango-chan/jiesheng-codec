# #68 · 空消息、备用位与嵌套外框的成本

> 本页保留迁移前的计数和结论。源码行号指向旧稿，现行作者稿见 [README](README.md)。

基线为 [678b382d 的五份 Editions 源文件](https://github.com/odango-chan/jiesheng-codec/tree/678b382d1c41eb932a8007ab71abaab5637c79a4/examples/NAS-Protobuf)。本轮只在 Actions 临时目录生成候选，原作者稿保持不变。继续采用 Protobuf 原生语法、ASN.1 的值语义和一组有限的 NAS 编码约定。

**已有部分复杂度从字段标注移入名义类型。** 75 个公共类型里有 29 个空消息。它们在 PB 中都允许空内容和外层 Presence。区分长度、计数、固定值和判别位置依赖额外的公共 NAS 约定。类型名称及类型身份仍是作者必须理解的信息。删掉 COMPONENT 的数量不能当作消除的事实数。

建议优先评审 `trim` 的固定短 IE 补零规则，另外单独修正 §9.11.2.18。对已有定长约束的单一载荷，可考虑 `scalar`。不推荐按 `share` 普遍增加一层 oneof。不能直接擦除所有空消息。

## 1. 从真实描述符计量

| 公共类型 | 声明 | 直接引用 | 从 64 个入口展开 |
|---|---:|---:|---:|
| 含 value 的类型 | 46 | 742 | 4,548 |
| 长度与紧邻长度 | 6 | 91 | 629 |
| 计数 | 7 | 32 | 166 |
| 选择位置 | 4 | 15 | 311 |
| 固定值，含 Zero4 | 12 | 126 | 805 |
| 合计 | 75 | 1,006 | 6,459 |

空消息合计 **264 处、1,911 次展开**。逐一用生成类设置空子消息并序列化，264 处均能区分缺席与显式空对象。16 处还带条件角色。故“没有数值输入”和“没有调用者可见状态”必须分开。不可自动把空对象当作零、字段必选或条件已满足。协议中有真实空值的选择臂（如 MatchAllComponent）不在这 29 个类型内。

9 个公共类型在本 NAS 闭包没有引用（UInt7、Bit1 至 Bit8），18 个只引用一次，48 个多次使用。裁剪仅适用于这份示例的导入闭包，其他协议仍可能复用。保留 Boolean、UIntN、BitN 的公共设计。Bit32 和 Bit64 各仅一次，仍承载位串与数值的区别。Octets10 和 Octets13 是 SOR 分支的定长证据。单次使用不能直接推断冗余。

### 三个重点位置

| 类型 | 直接 / 展开 | 独立事实与反例 |
|---|---:|---|
| [Length16](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2059) | 29 / 172 | 24 个业务前缀、5 个外框声明。§9.11.4.13 的删除操作局部样本为 `01 00 01 40`，改用一字节长度会变成 `01 01 40`。即使实际长度只有 1，仍须知道传输宽度。SIZE 只限定值域 |
| [Selector3](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2059) | 1 / 11 | oneof 决定操作，枚举决定码。选择码位于 DQR 之前。若移到其后，删除操作、DQR 为零的首字节会从 `40` 变为 `20`。六种操作、两个 DQR 值、16 个计数的 192 个原始头全部不同。这里包含不可发送的计数组合 |
| [PositiveCount4](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2094) | 2 / 22 | 四位计数给出 0..15。添加和删除指定过滤器下限为 1，创建和全部替换允许 0。若两处均改成 Count4，在旧结构判据下两个操作 × 三种尾长 × 两种 DQR × 两个方向多出 24 个零项组合。repeated 本身可为空 |

这三类事实需要保留。空消息只是一种承载方式。若值域已有独立可执行的 SIZE (1..15)，可以只保留 Count4 的计数与位宽语义。当前稿中的 SIZE 注释不会进入描述符。若计划让选择码随 oneof 隐式写出，仍须能说明其在 DQR 之前的准确位置。依赖最大枚举值只能给出容纳码值的最少位数。

[TS 24.501 §9.11.4.13 图表及计数正文](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1067) 和 [操作约束](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072) 是上述对照依据。沿用上轮 32 个计数绑定、65 个局部后缀长度与 13 个单项目标的核对结果。Length 与 Size 只在最后一个目标恰好消费全部剩余区域时重合。[Extended LADN](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1677) 的前两个目标不满足该条件。

## 2. 121 个命名备用区

统计以原稿 spare_region 字段为边界。它们和固定类型的 126 个使用位置有交集，不能相加。另有名字不同的固定字段、消息头半字节等。

| 位置 | 数量 | 处理 |
|---|---:|---|
| 具有独立边界的固定短 IE 首部 | 40 | 临时移除，涉及 112 次展开。22 个半字节、18 个整字节 |
| 其他首部 | 39 | 包含条件、组合、动态或无独立边界的情况，未通过短 IE 判据 |
| 中间位置 | 30 | 不能向两端移动，移动可能改变后继坐标 |
| 末尾固定位置 | 3 | 高位补零不适用 |
| 变长尾部 | 7 | 需要实际消费长度、可选性和接收保真证据 |
| 非零常量 | 2 | ePCO 的固定 1 和 EcsMcc 的 1111 不是零填充 |

只考虑有独立使用点、IE 元数据约束为 1 字节、所有成员无条件定宽、无列表及选择的产品。先从使用位置辨认 4 或 8 位区域。TV4 明示四位，固定 LV/TLV 来自其独立内容边界。V 配对需由另一处明确 TV4 绑定或相邻固定半字节支持。只在所有使用点一致、协议给出低位有效而高位填零的公共规则下，才按区域宽度减去有效位数补前缀。不得读字段号空洞、字段名、历史坐标或注释来恢复宽度。该规则是本批候选成立的假设。迁移至新协议或未来 IE 时仍须证明适用。

显式位置对照低位回读，共检查 4,960 个原始输入，其中 376 个高位为零，另有 4,584 个高位非零。5,632 次组合检查保住邻接半字节。非零输入只比较位提取和规范输出，不预设接收方忽略、拒绝或原样保留。反例取 [§9.11.4.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1057) 的最大支持过滤器数。11 位数值后面才是 5 位备用，17..1024 的 1,008 个样本全部会因错误右对齐而变化。

### 额外发现，不能算成第 41 个删减

独立回推额外命中 [ServiceLevelAaServiceStatusIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2462)。基线写了长度 1 字节和一个 Boolean，缺少该布尔值落在低位的结构证据。旧 COMPONENT 标注保留了 bit 1。[§9.11.2.18 表](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=881) 确认 bit 1 为 UAS，bit 2..8 发送为零。[原文复核](https://github.com/odango-chan/jiesheng-codec/actions/runs/53157191088/job/164609369670) 后，三份试稿均用推导位置验证 `50 01 00` 与 `50 01 01`。该类型展开 26 次。这是补全遗漏的独立协议事实，不能用来证明原稿无差异，也未断言生产实现存在相同缺陷。

## 3. 14 个外框能否复用

14 个具体外框有 40 个字段，在业务层被引用 22 次。LVBytes 有 3 处，另 13 类用于 19 个选择臂。WideTLVEpcoSupportIndicator 用了 3 次，WideTLVEBytes 用了 5 次，另外 11 类各用一次。这里的冗余来自不同载荷重复声明相同前缀。原生 PB 没有带类型参数的 message。改用 bytes 统一所有载荷会丢失嵌套类型和跳转目标。

[TS 24.008 §10.5.6.3 表 10.5.154](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 的 ePCO 例子说明为什么不能只看标识。0023H 上行支持指示为 `00 23 00`，下行带 QoS 内容的样本为 `00 23 00 04 01 00 01 40`。读完同样的标识，方向决定下一段是一字节还是两字节长度。[TS 24.501 §9.11.2.10](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=875) 的服务级 AA 同时存在 TV4、TLV 和 TLV-E。既不能用最大载荷选最短长度，也不能按 PB 字段号分派。

可以把相邻、同标识宽度、同长度宽度且保持原键映射的 `CHOICE { F(A), F(B) }` 提取为 `F(CHOICE { A, B })`。试稿 share 保留声明顺序，合并下行 ePCO 的 5 臂、公共 ePCO 的 3 臂和 AA 连续的 10H、20H、30H、40H。上行三个支持项已经共用同型外框。[直接合并到 8 类的失败记录](https://github.com/odango-chan/jiesheng-codec/actions/runs/53157191088/job/164609369329) 显示，AA 的 50H 会被跨过 70H 和 A- 提前。即便成功输入得到相同字节，也不能认定有序结构和首错一致。

保序方案得到 9 类，较 trim 只省 398 字节源码和 15 个声明位置。Python 多出 3 种“外层已选、内层未选”的状态，访问路径也更长。**建议保留 14 类**。已逐一检查 22 处生成类的选择与 Presence。对 18 个已知带长度的臂枚举 592,128 个头，另测 72 个边界、295 个局部截断位置与 TV4 的 16 个半字节。覆盖长度前缀的可表示域，未据此假定任意长度的内容合法。

## 4. 可以直接用 bytes 的位置

限定为一个必需载荷、IE 已有相同且为正的最小和最大长度、所有使用处都明确为整字节 TV、LV、TLV 或扩展长度格式。由 IE 独立重建 OCTET STRING (SIZE (N))，排除 TV4、嵌套使用及未定界项。scalar 将 19 处 OctetsN 改为原生 bytes，影响 49 条展开路径。其他地方还在使用大多数 OctetsN，只有 [鉴权失败参数](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L437) 使用的 Octets14 可随之删除。

两种生成类各自回写 19 个合法长度样本，也都接受了 49 个越界样本。NAS 需要按已有上下界验证。直接 bytes 保留缺席与显式空串的区分，消除了外层存在而内层 value 缺席的状态。改动会影响 PB 序列化及调用方式。其主要收益是减少一层访问。

## 5. 全量反查与证据边界

[试验代码](../../experiments/poc/nas-authoring-34/slot_costs.py) · [通过的 Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/53157741241/job/164611089306) · [源码、生成类和审计表](https://github.com/odango-chan/jiesheng-codec/actions/runs/53157741241/artifacts/18409062755)

| 稿件 | 公共类型 | 备用 | 外框 / 内部字段 | 业务及外框字段 | 展开 | 源码 B | 描述符 B | 存根 B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 原稿 | 75 | 121 | 14 / 40 | 2,133 | 10,924 | 223,080 | 246,454 | 669,205 |
| trim | 66 | 81 | 14 / 40 | 2,093 | 10,812 | 221,612 | 243,896 | 659,847 |
| trim + share | 66 | 81 | 9 / 34 | 2,078 | 10,392 | 221,214 | 243,064 | 657,447 |
| trim + scalar | 65 | 81 | 14 / 40 | 2,093 | 10,812 | 221,532 | 243,470 | 658,438 |

trim 只移除 9 个未引用类型和 40 个高位补零声明。后两行分别基于 trim。三版都保留 29 个空公共类型，直接使用从 264 降至 224、214、224。展开从 58 个消息和 6 个 IE 种子计算，包括备用和外框内部，公共类型作为叶子。沿用上轮口径折叠外框得 9,950，进一步排除备用得 9,212。不要用展开数量估算执行时间或 Plan 内存。

1. 每版用 protoc 单独生成描述符、Python 和存根。只从各自描述符回推补位、内联外框与定长约束，再和原稿比较。474 个业务结构中 473 个规范化结果一致，仅 UAS 多出 7 位前缀。三版彼此一致。该检查针对试验约定下的结构，不保证原始 PB 对象相同。
2. 反例稿 erase 移除全部 29 个空公共类型和 264 个引用，仍能编译、导入。QosDelete 成了空消息。独立修改长度宽度、操作码顺序、计数下限和备用位置后再擦除，四次均与擦除前未做变异的对照稿得到相同字段描述。线缆事实已经无法从剩下的描述符唯一恢复。此稿只作负对照。
3. 复用原审计的 670 个消息角色与 20 个 SEND 对照。各版重复运行局部样本，结果相同。17 个鉴权消息，QoS 回写 632 组、拒绝 904 组、截断 600 组，ePCO 0023H 双向，AA 16 个外框，SOR 256 个头中 173 个可定界、83 个未支持，VLAN 256 个输入得到 27 个规范值，N3QAI 720 个局部恢复和 4,800 个截断。
4. **仍不能认定全量编解码等价。** [上轮边界](README.md#哪些仍不能认定等价) 中 19 个无单一键的分支、371 处未逐属性比较的旧标注、仅写在注释里的范围、VLAN 图文冲突仍在。接收非零备用、未知项、首错、预算与回滚未获全域证明。试验未接入生产编解码器。

工件中 review 下的 public.csv、spares.csv、frames.csv、fixed-octets.csv、cost-roots.csv 分列类型、位置、外框、定长候选和各入口展开。costs.json 和 view.json 保留计量及规范化视图。trials 下 trim、share、scalar 各含 source、bindings、review。erase 单独存放。试验脚本与审计表均不参与作者稿加载。

## 附表 · 40 个短 IE 的原文和声明

[原文定位记录](https://github.com/odango-chan/jiesheng-codec/actions/runs/53156611941/job/164607538728) 覆盖 69 个相关条款标题。下表按 TS 24.501 V19.6.2 的 PDF 条款起始页和区域宽度合并。宽度指值所在的区域，不含外部标识和长度。补位数来自原始声明，与删减后独立回推结果逐个比对。条款定位本身不证明每个接收动作。

| PDF 起始页 | 区域 | 类型、高位补零数与条款 |
|---|---|---|
| [869](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=869) | 4 bit | [AccessType](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L14)（补 2 位） §9.11.2.1A |
| [878](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=878) | 8 bit | [ServiceLevelAaResponse](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2444)（补 4 位） §9.11.2.14 |
| [880](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=880) | 4 bit | [ServiceLevelAaPendingIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2456)（补 3 位） §9.11.2.17 |
| [896](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=896) | 8 bit | [FiveGsDrxParameters](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L188)（补 4 位） §9.11.3.2A |
| [896](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=896) | 4 bit | [FiveGsIdentityType](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L194)（补 1 位） §9.11.3.3 |
| [910](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=910) | 8 bit | [FiveGsRegistrationResult](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L328)（补 1 位） §9.11.3.6 |
| [918](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=918) | 8 bit | [FiveGsUpdateType](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L389)（补 2 位） §9.11.3.9A |
| [920](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=920) | 8 bit | [Additional5gSecurityInformation](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L403)（补 6 位） §9.11.3.12、[AdditionalInformationRequested](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L410)（补 7 位） §9.11.3.12A |
| [922](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=922) | 4 bit | [ConfigurationUpdateIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L457)（补 2 位） §9.11.3.18 |
| [939](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=939) | 4 bit | [ControlPlaneServiceType](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L539)（补 1 位） §9.11.3.18D |
| [943](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=943) | 4 bit | [MicoIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L614)（补 2 位） §9.11.3.31 |
| [947](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=947) | 4 bit | [NetworkSlicingIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L664)（补 2 位） §9.11.3.36 |
| [949](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=949) | 4 bit | [NssaiInclusionMode](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L686)（补 2 位） §9.11.3.37A |
| [964](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=964) | 4 bit | [RequestType](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L886)（补 1 位） §9.11.3.47 |
| [971](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=971) | 4 bit | [SmsIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L960)（补 3 位） §9.11.3.50A |
| [1000](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1000) | 8 bit | [UeUsageSetting](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1334)（补 7 位） §9.11.3.55、[UeStatus](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1340)（补 6 位） §9.11.3.56 |
| [1002](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1002) | 4 bit | [UeRadioCapabilityIdDeletionIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1373)（补 1 位） §9.11.3.69 |
| [1004](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1004) | 4 bit | [N5gcIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1390)（补 3 位） §9.11.3.72 |
| [1005](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1005) | 8 bit | [NbN1ModeDrxParameters](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1396)（补 4 位） §9.11.3.73 |
| [1005](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1005) | 4 bit | [AdditionalConfigurationIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1402)（补 3 位） §9.11.3.74 |
| [1013](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1013) | 8 bit | [FiveGsAdditionalRequestResult](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1480)（补 6 位） §9.11.3.81 |
| [1026](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1026) | 4 bit | [PriorityIndicator](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1622)（补 2 位） §9.11.3.91 |
| [1029](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1029) | 8 bit | [RanTimingSynchronization](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1666)（补 7 位） §9.11.3.95 |
| [1033](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1033) | 8 bit | [Non3gppAccessPathSwitchingIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1722)（补 7 位） §9.11.3.99 |
| [1038](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1038) | 8 bit | [Non3gppPathSwitchingInformation](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1784)（补 7 位） §9.11.3.102 |
| [1040](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1040) | 8 bit | [Aun3Indication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1805)（补 7 位） §9.11.3.104 |
| [1041](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1041) | 4 bit | [PayloadContainerInformation](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1819)（补 3 位） §9.11.3.106 |
| [1043](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1043) | 8 bit | [ExtendedFiveGmmCause](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1848)（补 7 位） §9.11.3.109 |
| [1045](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1045) | 4 bit | [LpWusStatus](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1872)（补 3 位） §9.11.3.112 |
| [1051](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1051) | 4 bit | [AlwaysOnPduSessionRequested](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1909)（补 3 位） §9.11.4.4、[AlwaysOnPduSessionIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2592)（补 3 位） §9.11.4.3、[AllowedSscMode](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2598)（补 1 位） §9.11.4.5 |
| [1059](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1059) | 4 bit | [PduSessionType](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2632)（补 1 位） §9.11.4.11 |
| [1079](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1079) | 4 bit | [SscMode](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2651)（补 1 位） §9.11.4.16 |
| [1079](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1079) | 8 bit | [ReattemptIndicator](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2657)（补 6 位） §9.11.4.17 |
| [1081](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1081) | 8 bit | [FiveGsmCongestionReattemptIndicator](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2677)（补 6 位） §9.11.4.21 |
| [1082](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1082) | 4 bit | [ControlPlaneOnlyIndication](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2689)（补 3 位） §9.11.4.23 |
| [1087](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1087) | 8 bit | [EthernetHeaderCompressionConfiguration](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L1936)（补 6 位） §9.11.4.28 |
