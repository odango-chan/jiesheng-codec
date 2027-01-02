# #68 · 用 ASN.1 约束核对原生 Protobuf 选项

[作者稿](README.md) · [上一轮值域和协议证据](domain-audit.md) · [定界和计数](boundary-audit.md) · [试验脚本](../../experiments/poc/nas-authoring-34/option_trials.py)

**新增的每种约束都要能还原成 ASN.1 表达式。** UInt32 等基础字段类型按项目的物理表示处理。Protobuf 的 `option`、扩展号和消息字段只是承载方式。下文只比较 Actions 临时目录里的五份源文件副本，不给作者稿增加可用语法。冻结版 Language V1、Rust 及准入条件不变。

## 哪些能写进约束

按 [ITU-T X.680 (02/2021) §§49–51](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.680-202102-I%21%21PDF-E&lang=e&type=items#page=105) 核对。范围和离散集合都使用元素集合。以下只取 NAS 所需的非负整数、闭区间、并集和部分成分约束，不声称实现整个 ASN.1。

| 标准构造 | 示例 | 试验副本如何承载 |
|---|---|---|
| Constraint、SubtypeConstraint、ElementSetSpec | `INTEGER (0..7)` | 在被约束字段上绑定一次，字段身份由描述符决定 |
| SingleValue、ValueRange | `(0)`、`(17..1024)` | `single_value` 或 `value_range`，两个端点分别检查 Presence |
| Union | `(0 \| 2..4 \| 7)` | 多个单值或区间取并集，保留空洞 |
| SizeConstraint | `OCTET STRING (SIZE (1..65535))`、`SEQUENCE (SIZE (1..300)) OF NrCgi` | `size` 的内容仍是元素集合。两例分别量字节和项 |
| InnerTypeConstraints、PresenceConstraint | `WITH COMPONENTS { ..., sd PRESENT }` | `with_components` 中同组条件同时满足，多个完整分支取并集。只用部分说明，未列出的成员维持原约束 |

在 PayloadContainer 上，先取 V 的八位组串，再对它写 `SIZE (1..65535)`。普通 SEQUENCE 和 CHOICE 自身没有这样的 SIZE。V 的投影由 NAS 确定。测量不含本层 T、L，已选分支内部开销计入。无法从 SIZE 推出 LV-E、TLV-E、逐项还是整表定界，也无法推出 Length 或 Count 的线上位置与位宽。

**方向不写进新增约束。** [旧 RC1](https://github.com/odango-chan/jiesheng-codec/blob/2cc21151ca1c4a61e782c46a3de3f6b679d165e1/examples/NAS/nas_rc1.proto#L777-L790) 和 [本稿](nas_options.proto#L84-L106) 都已有 `(SEND)`。这是项目的 NAS 自定义选项，X.680 没有同名的收发约束。原稿 19 个字段上的 20 条原样保留作对照。撤回中间试验的方向标记和自定义依赖谓词。现有 `(M)/(C)/(O)` 等也没有在本轮获得 ASN.1 语法身份。

例如，RTP 的有效值域是 `INTEGER (0..127)`。接收时忽略保留值、继续读后续项，是独立的协议动作。Allowed NSSAI 只保留前八项也不能由 SIZE 推出。原审计中 Configured、Pending、Requested Mapped 的四处发送限制仍需独立依据。本轮不以双向拒绝代替它们。

## 从字段到组合

- **零与单值**。显式 0、未填下限和未声明约束在描述符中可区分。省略一端时取父域边界，空区间声明拒绝。NSSRG 这里只比较不超过 16 的条件，未推断协议允许空列表。重叠区间和重复值按集合归一。
- **多个目标**。Truncated5gSTmsiConfiguration 的两个 UInt4 分别附加 `(1..10)` 与 `(1..6)`。不看字段名、不猜哪个整数应受约束。对两处旧 Size、Range 嵌套枚举仅按原有唯一目标规则读取。
- **CHOICE 内部**。把 `INTEGER (0..7)` 和 `INTEGER (0..30)` 分别放到 PEIPS 和 LP-WUSPS 的 UInt5 选择臂。只有选中该臂才检查。切到兄弟枚举臂并显式写 0，旧臂应消失。约束不会选臂，也不会重编码五位值。
- **多个成员的依赖**。以已有 Snssai 顺序结构为父类型，sst 必需，其他三项可选。下例用 ASN.1 标识符拼写展示协议表中的组合。

```asn1
SnssaiValue ::= Snssai
  (WITH COMPONENTS { ..., mapped-hplmn-sd ABSENT }
   | WITH COMPONENTS { ..., sd PRESENT, mapped-hplmn-sst PRESENT,
                          mapped-hplmn-sd PRESENT })
```

组合成立后按 1、3、1、3 字节累加，得到 **1、2、4、5、8**。五个长度各自唯一对应一种形状，才可以据长度还原。候选中比较了显式再写一次集合与只保留组合两种做法。此处直接推导即可。一般情况下即使总长度相同，字段身份仍可能不同。

## 全量比较

[基线 f71d4fc7](https://github.com/odango-chan/jiesheng-codec/tree/f71d4fc7e903cb7b64ed784d7cc21879be939c3d/examples/NAS-Protobuf) 有 6 个自定义扩展。下表为 protoc 37.1 实编结果，单位为字节。新增数只计扩展声明，计量源码时包含所有新增辅助类型和属性。五份源中只在试验副本改动 nas_options.proto 与 nas_ies.proto。

| 副本 | 新增扩展 | 五份源码 | 净减少 | 含导入的描述符 | Python 存根 | 定义跳转 |
|---|---:|---:|---:|---:|---:|---:|
| 原稿 control | 0 | 225,229 | 0 | 247,809 | 679,022 | 14/14 |
| 保留旧枚举 keep | 1 | 223,429 | 1,800 | 248,709 | 680,942 | 14/14 |
| 两处旧枚举也移到字段 one | 1 | 223,431 | 1,798 | 248,649 | 680,095 | 12/14 |
| 拆成三个扩展，同时移走旧枚举 split | 3 | 223,383 | 1,846 | 248,598 | 679,375 | 12/14 |
| 保留旧枚举，推导 S-NSSAI 长度 derived | 1 | 223,391 | 1,838 | 248,700 | 680,942 | 14/14 |

**优先保留原稿，若将来需补齐字段约束，首选 derived 作为评审样例。** 新增一个 FieldOptions 扩展，IE 继续使用已有 MessageOptions 扩展。普通字段需要直接指定目标，不能为此改变 M/C/O 身份。零新增的原稿无法把 14 处范围全部就地绑定。把辅助结构都标成 IE 会改变其身份。本轮没有证明所有可能的 PB 写法中一个是理论下限。成分约束只在有 IE 元数据的 S-NSSAI 上实测，向任意辅助结构推广仍需验证。

单扩展试验将 `SubtypeConstraint` 绑定到 `(CONSTRAINT)`，`size` 和数值集合分开，避免混淆项数与元素值。三扩展版分别绑定 `(SIZE)`、`(ELEMENT_SET)`、`(WITH_COMPONENTS)`。这些大写名字是试验中的 Protobuf 标识符，标准对应物见首表。以下是 derived 副本中的两个片段，供核对写作成本。

```protobuf
// PayloadContainer 中的 V 字节数
option (IE) = { name: "Payload container" clause: "9.11.3.39" table: "9.11.3.39.1" size: {value_range: {min: 1 max: 65535}} };

// PeipsAssistanceInformationTypeParameter 的 oneof 内
UInt5 paging_subgroup_id = 2 [(CONSTRAINT) = {value_range: {min: 0 max: 7}}];
```

- 比较 keep 和 derived，去掉重复集合减少 38 字节。比较 keep 和 one，移走两个枚举反而增加 2 字节，且丢失两个公开定义。比较 one 和 split，拆分省 48 字节。不能把枚举丢失归因于扩展个数。
- derived 的选项定义从 2,952 增到 3,432 字节，其余文件合计省 2,318 字节。净省 **0.82%**，描述符增加 891 字节，存根增加 1,920 字节。上一轮的假想缩写只量长度片段，不能与这次全量结果叠加。节省主要依赖省略 60 组已经证明的固定长度，不能据此认为每处改写更短。
- 对选项定义有依赖的工具需要调整。新副本将旧 IE 长度属性编号 5、6 标为 reserved，新属性另取编号。业务存根相等不保证旧选项读取器兼容。

## 验证范围

[Actions 日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53217582554/job/164800452909) · [全量工件](https://github.com/odango-chan/jiesheng-codec/actions/runs/53217582554/artifacts/18432871393) · [Python 跳转](../../experiments/poc/nas-authoring-34/option_navigation.py) · [局部编解码](../../experiments/poc/nas-authoring-34/option_wire.py)

沿用既有 58 个消息、178 个 IE、100 张列表的边界表、历史区间、协议表及差分样本。新增验证集中在临时副本生成和从描述符读取约束。没有重新裁决历史条文。

1. **逐份隔离编译**。读取 2,134 个字段、742 个显式内部值和 183 个选择臂。剔除试验涉及的选项定义、长度、约束及两处局部枚举后，业务描述符和原有交换样本与基线一致。四个候选还逐项比较归一化后的 178 个 IE、17 个字段目标、三处原有项数限制及 S-NSSAI 组合。177 个 IE 对照既有端点，S-NSSAI 对照协议精确集合。每份候选检查 11 个应拒绝的约束输入，另测零、单值、重叠、空洞和无符号 64 位上端点。
2. **Python 和 IDE**。五份各运行 259 行 Pyright 探针，只得到预设的两个错误。用 Pyright 语言服务器实际请求 14 次定义跳转并核对目标文件和标识符。12 个业务目标全部可达，另外两个是旧嵌套枚举。derived 只有 nas_options_pb2.pyi 改变。试验不覆盖所有编辑器，也没有验证 .proto 字符串中的成员名自动重命名。
3. **值域和条件**。14 处数值约束共遍历 67,712 个码，50,503 个在历史范围外。14 处区间中仅 4 处已有独立条文依据，其他 10 处只验证表达能力。双 UInt4 遍历 256 个组合，60 通过。两处 CHOICE 分别核对切臂。对旧的非 IMEISV PEI 条件比较 72 个状态，仅原有两种编码和成员配对成立。
4. **局部线缆比较**。每个候选各对照独立 S-NSSAI 协议表，1,296 个编码输入中 405 个成功，3,072 个解码输入中 15 个成功。成功值、字节及局部拒绝结论均一致。NS-AoS 遍历 65,536 个计数，300 个有效规模及 600 个截断或多余字节反例。复用包过滤器 65,536 个字和 UAS 256 个字节对照。三处原有列表约束另测 15 个边界输入和两个保留前缀反例。
5. **证据位置**。查看工件 review/option-results.csv 和 trials/native-options 下各版本的 source、bindings、review。normalized.json 为约束对照，definitions.json 为跳转位置，option-wire.json 为差分数量。

**结论限于受测对象。** 给原稿补充此前只有注释或历史依据的限制会改变实际校验范围。四个候选在上述检查上一致，不能推导出和未补限制的原稿全域等价。也未证明完整 PDU、接收过程、首错、预算、回滚及生产 Load 等价。保持作者 Schema、Language V1 与运行时不变。
