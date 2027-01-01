# NAS 原生 ASN.1 全量作者稿

直接打开 [NAS.asn](NAS.asn)。全稿只有一个作者源文件，覆盖 58 个消息、178 个 IE 和 238 个辅助结构。它在 [Draft #68](https://github.com/odango-chan/jiesheng-codec/pull/68) 上试验 Language V1 修订。新版没有 COMPONENT 扩展、规则注册表或逐字段配置。正式 [RC1 示例](../NAS/README.md) 和 [上一版 PB 作者稿](../NAS-Authoring/README.md) 保留供比较。

**当前判断**　能取消这个标注，不能从结构相同推出收发行为相同。协议上无法唯一推出的事实仍需说明。尚未启用生产加载或更改运行时。

## 阅读顺序

| 想看什么 | 源稿 |
|---|---|
| 数值、位串、物理前缀及八种外框 | [公共类型](NAS.asn#L6) |
| 全部入口及声明次序 | [5GMM](NAS.asn#L65) · [5GSM 和安全外框](NAS.asn#L685) |
| IE 与内部结构 | [共享](NAS.asn#L971) · [5GMM](NAS.asn#L1062) · [5GSM](NAS.asn#L2790) |
| 外部判别与共享字节 | [移动身份](NAS.asn#L1167) · [SOR](NAS.asn#L2078) · [扩展 VLAN](NAS.asn#L3109) |
| 列表、长度和条件分支 | [Payload Container](NAS.asn#L1737) · [Extended LADN](NAS.asn#L2589) · [QoS](NAS.asn#L2944) · [N3QAI](NAS.asn#L3772) |
| 相同标识在不同方向的外框、嵌套 IE | [ePCO](NAS.asn#L2886) · [服务级 AA](NAS.asn#L3239) |
| 接收证据及整数命名值 | [接收证据](NAS.asn#L3871) · [命名值](NAS.asn#L3887) |

## 哪些来自 ASN.1，哪些属于 NAS

- `Boolean` 封装 BOOLEAN，`UIntN` 封装 INTEGER (0..2ⁿ−1)，`BitN` 封装 BIT STRING (SIZE (N))。例如数字计数用整数，IPv4 掩码用 Bit32。INTEGER 的命名数保留数值域，名称缺失的码点仍需按协议判定。
- SEQUENCE 给出组件次序，CHOICE 选一，整个选择可缺席时在外层用 OPTIONAL。SEQUENCE OF 表示有序列表。SIZE 约束项数、位数或字节数，取决于被约束的类型。列表的物理计数和丢弃未知项后的保留数量分开。
- 下列解释来自 [NAS 编码提案](../../docs/engineering/language/encoding-rules.md#native-transfer)。协议字节从高位到低位。没有额外的 BER 标签、PER 序号或通用存在位图。ASN.1 自动标签不产生 NAS 码。方括号标注在 IE 上给出 IEI，在单键选择臂上给出判别码。PRIVATE 只保证 ASN.1 标签区分，0 标记剩余候选，正数标记复合或多值条件，均不能直接发到线上。
- V 直接写值类型。TV4 由两个半字节组成。LV、TLV 的长度占一字节，带 E 的形式占两字节。Wide 形式的标识占两字节。参数化类型内的 value 仅包装载荷。生成的 PB 去掉该层。
- CountN 数同一结构中随后第一个列表的物理项，允许跨过标量。无列表的常量零不读列表。SizeN 量紧邻的一个结构位置。LengthN 量前缀所在字节结束后到本局部区域末尾的字节数。半字节 cause 不计入长度。长度和计数保留物理证据，发送时须按实际载荷计算或校验。外部传入值不具有第二份写入权。
- Selector3 和 Selector4 是 NULL 的别名，标记一个无独立取值的物理位置。QoS 先写三位操作码，再写 DQR 和所选操作的四位计数。SOR 的高四位给出形状。两者都只从后续唯一 CHOICE 的分支标签取码。NULL 本身没有这种 NAS 含义。复合、跨层和共享选择不能直接套用此约定。
- 固定备用位在源稿中有序声明，连续可变备用字节用受限列表。声明允许的最长值不保证中间每种长度都合法。比如 [5GSM capability](NAS.asn#L2793) 仍需保证可选位按完整后续字节出现。

## 从成稿反查

[Actions](../../.github/workflows/nas-authoring-34.yml) 中的 asn1 作业先独立解析本文件，编译 ASN.1，生成 Editions 2023 值模型并运行 protoc 37.1。随后才编译旧稿并读取历史台账。[生成与比对](../../experiments/poc/nas-authoring-34/native.py) 和 [有限样本](../../experiments/poc/nas-authoring-34/native_cases.py) 都在实验目录。它们不参与生产编解码。下载作业工件 `nas-asn1-review`，在 `out-asn1/bindings/` 看 nas_values.proto、Python 类、类型存根和描述符，在 `out-asn1/review/` 看 members.csv、roots.csv、graph.json 和 probes.json。报告不作为输入。

| 同一业务图的口径 | 成员位置 | 58 个消息与 6 个 IE 种子展开 |
|---|---:|---:|
| 原 PB 作者稿 | 1,973 | 9,238 |
| ASN.1 逻辑位置，展开选择臂、扣除固定区与外框模板 | 1,972 | 9,212 |
| 生成 PB 值模型，另扣两个 NULL 占位 | 1,970 | 9,197 |

服务级 AA 将原来的类型和长度合入七个具名分支的外框，未知分支保留一份原始类型。净减一个位置，展开少 26 次。QoS 与 SOR 去掉两处独立判别输入，另少 15 次。生成类不承诺旧字段号、旧 PB 字节兼容或自动检查 ASN.1 的所有约束。

| 证据 | 覆盖和限定 |
|---|---|
| 全图 | 474 个类型、39 组选择、183 个分支、100 个业务列表。按类型和成员对齐旧稿全部 553 个标注位置。46 个结构的成员序列或集合有变化。683 个原有格式、377 个 IEI、77 个显式选择码和 371 个位宽对照。5GSM 的 80 位尾部按最多 10 个备用字节单列 |
| 上轮 251 处关系 | 32 个计数绑定中 1 个跨过标量。原 73 处派生长度连同条件前缀一起复核，65 个局部后缀、13 个紧邻目标，服务级 AA 另按分支取外框。N3QAI 16 臂与旧表对照。复用 [选择](../../docs/archive/through-m/choices-v8.csv) 和 [长度](../../docs/archive/through-m/length-boundary-v8.csv) |
| 抽象值与 PB | 每类型和每选择臂各一份 UPER 往返样本。生成类逐字段检查缺席与显式默认值、空子消息、oneof 或列表插入。UPER 仅做值模型检查 |
| NAS 片段 | Authentication Reject 与 Request 共 17 个无可选 IE 的样本。QoS 1,536 组中 632 组回写、904 组拒绝，另拒绝 600 个局部截断。服务级 AA 16 个外框样本，ePCO 仅测 0023H 两方向 |
| 有限域 | SOR 256 个头中 173 个可定界，其余 83 个不在探针支持域。VLAN 256 个字节映射到 27 个规范值。N3QAI 720 个未知参数后跟 5QI 的样本，另拒绝 4,800 个界内截断。丢弃后重新编码会少一项 |

## 仍不能判为等价

1. [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf) §9.11.2.10 的 10H、20H、30H、40H、50H 用 TLV，70H 用 TLV-E，A- 用 TV4。外框样本不判断每个载荷是否合法，也不覆盖相邻配对。§9.11.4.36 按八位计数处理 N3QAI。未知项局部跳过与 URSP 的整 IE 忽略不可互换。
2. §9.11.3.97 的 [Alternative NSSAI](NAS.asn#L2599) 允许表示 4C 00。§9.11.3.51 的 [SOR-CMCI](NAS.asn#L1971) 可显式携带零长度。清空和无规则要结合消息及 [TS 23.122 附录 C.4.1](https://www.etsi.org/deliver/etsi_ts/123100_123199/123122/19.04.00_60/ts_123122v190400p.pdf#page=128) 判断。两项均改变旧稿的非空限制。
3. 扩展 VLAN 按 §9.11.4.13 图 7/8 的 bit 6/5 解释，正文冲突待裁决。QoS 只测双向 match-all 和标识列表。SOR 验证 [TS 23.032 表 2a](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21) 的尺寸。ePCO 按 [TS 24.008 表 10.5.154](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) 区分方向，未验证全部前瞻与接收动作。
4. 移动身份的复合判别、RemoteUeId 的祖先选择、条件字段激活、列表与编码长度的精确可达域、保留码及委托仍有未决定的解释。例如 QoS Flow 的操作码与 E 位不能只靠 SIZE 关联。PB 能构造空 oneof。只有前述两个 NULL 位置消除了重复选择输入。缺少证据时不能靠字段名、Rust 分支或历史规则补齐。
5. 逐项覆盖不证明任意消息的支持域、消费边界、首错、预算、回滚与发布。详见 [证明义务](../../docs/engineering/language/language-implementation-proof.md)。无全量端到端等价结论。
