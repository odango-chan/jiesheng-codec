# #68 · 公共编码构造、SIZE 和原生 Protobuf 的边界

> 本页为 `b3c74ad` 及更早的试验记录。固定库现已用于作者稿，当前协议修正及差分范围见 [README](README.md)。

[阅读指南](README.md) · [上轮 29 类、264 处及协议索引](derived-slots.md) · [复现实验](../../experiments/poc/nas-authoring-34/parameter_trials.py)

<a id="instances"></a>
## 固定实例库和 ASN.1 阅读稿

[已采用的公共库](nas_types.proto) · [独立验证程序](../../experiments/poc/nas-authoring-34/instance_trials.py) · [验证日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53162692938/job/164626614741) · [全量试稿与逐项证据](https://github.com/odango-chan/jiesheng-codec/actions/runs/53162692938/artifacts/18410602428)

**建议保留能跳转到定义的公共实例，业务层使用原生 PB，阅读层标注 ASN.1 语义。** 固定库试验只换 [8be368bf 作者稿](https://github.com/odango-chan/jiesheng-codec/tree/8be368bfe0f94f8981eb6af51e0a70c209f56f6e/examples/NAS-Protobuf) 中的一份 nas_types.proto。四份业务和选项文件逐字沿用。与下文 public 试稿的主要区别是业务层没有增加 114 个局部域枚举，也没有把注释解析为规则。未修改正式源文件、Language V1 或运行时。

### 业务作者如何使用

下例来自带只读注释的完整试稿。写法仍可以直接交给 protoc。注释由声明结构生成，去掉也能得到相同的编码信息。

```protobuf
// SEQUENCE · QosAddFilters
message QosAddFilters {
  PositiveCount4 count = 1;
  // SEQUENCE OF PacketFilter
  repeated PacketFilter filters = 2;  // SIZE (1..15)
  QosModificationTail tail = 3 [(C) = {}];
}
```

- 作者决定这里有一列过滤器，至少一个，计数占四位。选择 PositiveCount4 即可复用公共下限。Python 使用 `rule.add_filters.filters.add()`，不用再给 count 填值。原有 SIZE 注释没有成为执行输入。
- [QosRule](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2059) 使用 `oneof operation` 表示 CHOICE，保留有业务含义的组名和 OperationKey。应用用 `WhichOneof("operation")` 取得选择结果。Selector3 显示判别码在 DQR 前面，Length16 规定长度前缀用两字节。
- `Length8` 与 `Size8` 分别测量区域后缀和紧邻的一项。两者宽度相同，仅比较位数会错误合并。Size8 的公共构造名为 ItemLength。ASN.1 的 SIZE 约束值域，不能决定测量对象。
- 对发送固定为零的四位，`Zero4` 用于单值，例如没有过滤器的删除操作。`Spare4` 标示备用区，非零输入由接收规则另行处理。原始字段仍有 PB Presence。空对象被显式设置不等于满足协议条件。

### 能否直接使用 ASN.1 的三个词

[原生 PB 语法](https://protobuf.dev/reference/protobuf/edition-2023-spec/) 与 [ASN.1 X.680](https://www.itu.int/rec/T-REC-X.680/en) 在此分别承担具体写法和语义参照。试验直接调用 protoc 37.1，原始输入未经过替词或宏展开。

| 写法 | 结果 |
|---|---|
| 用 SEQUENCE、CHOICE、SEQUENCE OF 直接替换对应关键字 | 三份最小输入都被拒绝 |
| `message SEQUENCE`、`oneof CHOICE`、`repeated uint32 SEQUENCE_OF` | 能编译，大写词是标识符。重复使用 CHOICE 组名会导致同域重名 |
| `message CHOICE` 内声明两个普通成员 | 可同时设置两项。要实现互斥仍需 oneof |
| 注释标明 SEQUENCE、CHOICE、SEQUENCE OF | 保留真实类型名、组名、列表名和 Python 属性。SourceCodeInfo 可定位到各条声明 |

只把键解析器收到的组名换成 CHOICE，保持原枚举和字段名，全量 39 组、183 臂中，按现有约定可匹配的键由 164 个降为 0 个。这是解析约定的敏感性试验。没有把原来无单一键的 19 臂算成新差异。SorTransparentContainer 和 UeParametersUpdateTransparentContainer 还各有多组选择。保留 `operation`、`shape` 等业务名有利于 Python 访问和错误定位。

Actions 的 asn-reading 目录包含整套可编译的阅读稿。按源位置读回 480 个 SEQUENCE、8 个单 CHOICE 包装、39 组选一和 100 个 SEQUENCE OF。相对固定库试稿，加入阅读注释后未附带源码位置的描述符、全部 .py 及 .pyi 均逐字节相同。阅读稿不参与加载，不需维护第二份 Schema，也没有引入 ASN.1 编译器。

### 固定库是否值得复用

公共库是手写的普通 Protobuf 文件。46 个有值包装的定义沿用原稿。其余 29 个不含数据字段的类型用 37 个嵌套枚举、77 个只读符号写明六类构造及参数。嵌套枚举不占实例数据字段。BITS、MIN、MAX 等含义是本试验约定，PB 不会自动推导 NAS 线缆或校验范围。每个公共实例的身份由角色、宽度、下限、上限、固定值共同判断，29 个组合各不相同。

| 作者看到的协议事实 | 实例选择 | 使用前需确认 |
|---|---|---|
| [后缀长度](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_types.proto#L61) | Length4、8、16、24 | 量到哪一层末尾，若共享首字节从哪里起量 |
| [一个目标的字节长度](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_types.proto#L67) | Size8、Size16 | 目标之后是否还有兄弟字段 |
| [项数](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_types.proto#L71) | Count4、6、8，PositiveCount4、8、16，Min3Count4 | 列表下限和上限，是否有独立出现条件 |
| [判别码位置](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_types.proto#L92) | Selector3、4、8、16 | 键来自哪个 CHOICE，能否由已有枚举唯一确定 |
| [常量](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_types.proto#L98) | Zero4、One1、Ones4、Fixed30 | 固定值和位宽。Fixed30 是五位的数值 30 |
| [备用区](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_types.proto#L116) | Spare1 至 Spare8 | 占位方向、非零输入处置，不能自动并入相邻字段 |

**稳定性按引用图检验。** 264 处声明共展开 1,911 次。沿 5GMM 和 5GSM 消息分别可达 20 和 21 种，其中 15 种共享，合计 26 种。单一消息入口引用的范围和单一 IE 的范围不同。

| 检查方法 | 结果 |
|---|---|
| 逐个移除 58 个消息及 6 个无上级的种子，每次以其余 63 个入口的并集为已知集合 | 62 次完全覆盖。移除 EcsAddress 后缺 Length24、Ones4，移除 S1ModeToN1ModeNasTransparentContainer 后缺 Spare8 |
| 逐个移除 178 个 IE，每次对照其余 IE 可达的实例 | 174 次完全覆盖。除前两种情况，还会在 SOR 缺 Min3Count4，在 Extended CAG 缺 Size16。24 种可从两个以上 IE 到达 |
| 只统计声明次数 | Selector3 仅显式出现一次，沿图却有 9 个入口可达。Length24 声明两次，两个声明仅属于一个入口 |
| 变更公共类型名，使用 Marker0 到 Marker28 重新编译全部输入 | 29 个定义和 264 处使用全部改名后，仍能恢复相同布局。业务字段名没变。导入具体公共类的源代码不具有改名兼容性 |
| 将每个公共定义的 BITS 单独加一 | 29 个参数组合均能区分。只测声明灵敏度，没有假定变异是合法协议 |

建议在同一库内按构造组织全部 29 种，用 24 个跨 IE 实例作为常用集合，其余 5 个保留供按需查询。不能把可达性当成使用频率或未来版本的完备性。新增 12 位长度、1..300 的两字节计数、五位常量 1、九位备用区都没有精确匹配。不可就近替代。有共同编码宽度但更窄业务域时先保留业务限制，避免每个最大值都派生公共类型。新增组合需检查已有 264 处是否受影响，不为每个 IE 写运行时特判。

### 与原稿的差异及边界

| 全量输入 | 源码 B | 描述符 B | 存根 B |
|---|---:|---:|---:|
| 上轮作者稿 | 223,080 | 246,454 | 669,205 |
| 只换固定公共类型库 | 225,123 | 247,664 | 677,982 |
| 加 ASN.1 阅读注释 | 248,545 | 247,664 | 677,982 |

固定库只增加 2,043 B 源码。未调整 264 处字段，四个其余模块的 Python 类文件及存根逐字节不变。作者仍需选择合适的实例并声明位置，尤其是共享字节、局部长度和方向相关选择。公共类型的数值常量会增加 Python 公共类型模块中的符号，不会替作者选择协议要求的布局。

- **A2–A4 的局部检查**。在独立进程中读取试稿自己的描述符，按六种参数恢复原语义。归一化后完整描述符与原稿逐字节相同。复用 474 个业务结构、14 个外框和 64 个入口。固定库和中性名字对照均通过鉴权 17、QoS 回写 632 / 拒绝 904 / 截断 600、ePCO 双向、AA 16、SOR 与 VLAN 各 256、N3QAI 恢复 720 / 截断 4,800。没有从 Rust 行为反推协议。
- **Python 可用性**。每个版本单独对 2,133 个字段构造最小 PB 状态，包括显式默认值、空子消息、每个选择臂和每个列表的一项。单版往返成功，版本间序列化字节和选臂名一致。它们不是 2,133 条真实 NAS 报文。沿用 Pyright 正向检查，两个负例仍准确报错。实际 IDE 鼠标跳转未测试。
- **未闭合的语义**。固定库保留原稿的 13 处计数下限。与下文 public 版相比没有激活额外范围，包括 NR CGI 的 300 上限。试验回读为 1..65,535。此处需继续保留 [§9.11.3.100](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1035) 对协议域的独立要求。不能据此认定原稿符合全部协议条件。下文 UAS、选择键、接收动作、预算和回滚等限制仍然适用，未验证生产运行时。

工件的 out-pb/trials/instances 含固定库试稿和 review 目录。instances.csv、instance-roots.csv、instance-ies.csv 分别按实例、入口、IE 列出结果。neutral-names 是改名对照，asn-reading 是带注释的全量阅读稿。原稿 review/choice-spelling.csv 列出 39 组键查找对照。

---

## 上轮四种参数化写法

**建议把公共编码语义归纳成六类，同时保留原生 PB 可以直接引用的具体类型。** 一个构造可以有多种实参。六类语义不等于六个 PB 类型。若要把位宽、测量目标、范围等放进六个名字相同的类型，使用点就得另找地方表达差异。把这些参数塞进行为相关的字段名会使重命名改变编码。

本轮只在 Actions 临时目录构建试稿，基于 [d19c65bf 的五份文件](https://github.com/odango-chan/jiesheng-codec/tree/d19c65bf74dec3b739c3aef829272906f19b4dce/examples/NAS-Protobuf)。没有改作者稿、Language V1、Rust、正式验证基线，也没有增加 Option 或随 Schema 交付的配置表。各试稿都保留 Boolean、UIntN、BitN、message、repeated、oneof。实验产生的范围表只用于复核。

## 哪些参数可以共享

| 构造的语义 | 位置 | 最少还要知道什么 |
|---|---:|---|
| Length(w) | 78 | w 位，测量当前区域的后缀。共享字节按协议确定起算点 |
| ItemLength(w) | 13 | w 位，只量下一个目标。对应旧 Size8、Size16 |
| Count(w) | 32 | w 位，所绑定的 SEQUENCE OF。SIZE 下限、上限是独立的列表约束 |
| Selector(w) | 15 | w 位和键的位置。CHOICE 给出臂，码值及适用方向需独立确定 |
| Fixed(w, v) | 5 | 位宽与唯一发送值，含两处 Zero4 |
| Spare(w) | 121 | 占用位数。发送填零，接收非零另行裁决 |

表格中的括号表示数学参数。**ItemLength 是线上实际传的数，ASN.1 SIZE 是允许的数量或长度集合。** 试验中让二者都叫 Size，导致读取公共声明时无法区分计数的域和单项目标长度，故分开命名。名称只用于试验。Spare 保持独立，因为看到零值不足以推断接收行为。

[Edition 2023 文法](https://protobuf.dev/reference/protobuf/edition-2023-spec/) 支持引用已声明的类型和内建 map，未提供作者自定义的泛型应用。将 Count<4>、直接附加 SIZE、整数区间、CHOICE 关键字分别交给同一 protoc，四个最小用例都被拒绝。可复用 ASN.1 的值语义，不能直接拼接两种文法。

## 四种可编译写法

### bounds · 把列表范围与计数位宽分开

```protobuf
message QosAddFilters {
  enum Size_filters { FILTERS_UNSET = 0; FILTERS_MIN = 1; FILTERS_MAX = 15; }
  Count4 count = 1;
  repeated PacketFilter filters = 2;
  QosModificationTail tail = 3 [(C) = {}];
}
```

试验用同一作用域的 Size_字段名 绑定 bytes 或 repeated，以 Range_字段名 绑定整数或测量结果。缺少 MAX 表示上界未声明，仍需受宽度和区域限制。MIN 为正时枚举的零项仅满足开放枚举的语法要求。**这些是数字常量。PB 不会自动执行约束。** 在这份原稿的 13 个受约束计数位置可以由列表边界和 CountN 复原旧下限。把 7 个计数类型减到 4 个，但要维护字段与声明之间的名字关系。

### symbols · 零个空消息的代价

```protobuf
enum Length16 { LENGTH16_DERIVED = 0; }
```

用开放枚举替代 26 个无值载体。名称能用于静态跳转，但 Python 从子消息变成枚举标量。264 个位置都可以写入未声明的 137 并序列化回读。这会制造额外的输入状态，PB 编码的 wire type 也发生变化。参见 [开放枚举行为](https://protobuf.dev/programming-guides/enum/)。未用自定义选项或额外运行时验证掩盖这一差异。

### six · 只保留六个公共名字

```protobuf
Length b16_length_of_qos_rule = 2;
Selector b3_rule_operation_code = 3;
```

六个公共消息仍无值。实参改由字段前缀携带，固定值另带 vN。所有原业务字段和 CHOICE 臂保持原类型，264 个辅助字段全部改名。用中性拼写测试恢复函数，264 处都不能恢复所需参数。位宽信息受字段重命名影响，且字段名还会进入 Python、JSON 和错误路径。不推荐。

### public · 在公共类型中实例化一次

```protobuf
message PositiveCount4 {
  enum Count { UNSET = 0; BITS = 4; }
  enum Size { SIZE_UNSET = 0; MIN = 1; MAX = 15; }
}
```

调用处仍写 `PositiveCount4 count = 1;`。实参只在公共类型中出现。以嵌套枚举表达构造、位宽、定值或共享范围，不向 Python 实例增加数值输入。把每一个定义的外层类型名替换为中性名字，单独读取其声明仍得到相同参数。这个测试只说明读取参数不依赖外层拼写，实际 PB 重命名仍要更新引用和调用代码。构造名及 BITS 等常量名仍是约定。

该写法保住了 Python 调用形状。仍有 29 个无数据字段的具体类型。13 处受约束计数中，12 处完整复用共享范围，1 处需要进一步收紧。它能展示参数复用，作为作者语法仍显繁重。现有 UIntN、BitN 继续表示真正的值，绝不能用可写的 UInt16 代替派生长度。

## 同口径计量

[通过的验证](https://github.com/odango-chan/jiesheng-codec/actions/runs/53161228410/job/164622020071) · [完整源码、生成类、存根、描述符、逐项结果](https://github.com/odango-chan/jiesheng-codec/actions/runs/53161228410/artifacts/18410057590)

| 试稿 | 无值消息 / 标记枚举 | 新增局部域 | 源码 B | 描述符 B | Python 存根 B | 源码相对 bounds |
|---|---:|---:|---:|---:|---:|---:|
| 原稿 | 29 / 0 | 0 | 223,080 | 246,454 | 669,205 | 不同覆盖 |
| bounds | 26 / 0 | 126 | 234,176 | 258,803 | 735,105 | 基准 |
| symbols | 0 / 26 | 126 | 234,660 | 259,339 | 732,266 | +484 B |
| six | 6 / 0 | 126 | 235,061 | 260,444 | 738,328 | +885 B |
| public | 29 / 0 | 114 | 234,678 | 259,124 | 738,052 | +502 B |

原稿的 149 处范围写在注释中，四份候选都把范围转为可读的声明或从已有独立边界恢复。bounds 比原稿增加 11,096 B，包含约束补全、移除数值注释、归并类型和格式差异。不能把这部分全部归因于公共类型。后三版和 bounds 都覆盖相同的 149 处。public 还增加 37 个公共嵌套枚举及 77 个常量，局部域从 126 个、328 个常量降到 114 个、292 个常量。复用降低了局部重复，但整体声明增加。以上均为工件体积，不是运行时性能测量。

### 149 个范围怎样核对

| 约束对象 | 位置 | 此次独立恢复 | bounds 局部声明 |
|---|---:|---:|---:|
| bytes 内容字节数 | 48 | 23 | 25 |
| repeated 项数 | 38 | 0 | 38 |
| 实际整数值 | 15 | 0 | 15 |
| 传输长度值 | 48 | 0 | 48 |
| 合计 | 149 | 23 | 126 |

按上下界去重只有 65 对数值。同样的 1..15 可能量列表项数、标识符或字节，不能只按两个端点合并。独立恢复要求已有 IE 单载荷边界或 M 定界等与注释完全相同。这里按消除原 PositiveCountN、Min3Count4 后再比较，零处独立恢复不等于原稿没有其他部分约束。public 另外复用 12 处计数范围。仍有 62 个 repeated 没有本轮形式的显式 SIZE 注释，未据此认定它们不受限制。

试验的迁移步骤从原稿提取范围。编译后不读取注释，候选进程只读取自己的文件描述符和生成类。比较阶段才回到旧清单。每版有 687 个局部边界点对照原有文字范围。该对照验证数字和绑定的转写，既不能把注释升级成协议原文，也不能证明每个端点存在可达的完整消息。

### 对照协议，区分范围和传输布局

- [QoS，TS 24.501 §9.11.4.13](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1072) 的添加和删除指定过滤器需要 1..15，创建和替换允许 0。保持 [OperationKey 与 oneof](https://github.com/odango-chan/jiesheng-codec/blob/b3c74ad8747abc63fdc53cbb04a55cda2c8b2e7c/examples/NAS-Protobuf/nas_ies.proto#L2059) 同时存在。把操作码从 CHOICE 取出不决定它在 DQR 前还是后。上轮共享头的试验和 40 处高位补零没有叠加。
- [NR CGI，§9.11.3.100](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1035) 的两字节计数仍有 1..300 的限制。public 先读共享范围 1..65,535，再取用处的 1..300。301 在 PB 中能往返，候选域判定拒绝。该项需求没有扩散成一个 NR 专用类型。
- [最大支持过滤器数，§9.11.4.9](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1057) 以 11 位表达 17..1024。仅用 UInt11 会额外允许 0..16 和 1025..2047。区间不改变传输宽度，剩余备用位仍在低侧。
- [SOR，TS 23.032 表 2a](https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf#page=21) 的 shape 编号 0 表示点。实测 oneof 未选择与显式选择 point 可区分。多边形按原稿的 3..15 独立测试。零码、下限和备用位不能从 oneof 默认值推出。
- [ECS，§9.11.4.34](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=1103) 的三层长度前缀是 24、24、16 位。公共构造保留实参，即使上界较小也没有改用最短可容纳位数。ePCO 的 0023H 继续保留方向与外框，未借用 PB 字段号作键。

## Python 体验与语义证据

1. 使用 protoc 37.1 分别编译原稿和四份候选，每版单独运行生成类。每个版本都检查 264 个位置的缺席与显式存在，遍历普通字段、100 个列表、39 组 oneof 的 183 个选择臂。检查显式零值、false、子消息存在、选臂替换和序列化回读。symbols 的开放枚举、six 的字段改名有额外差异。
2. 使用 Pyright 1.1.414 和固定版本的 types-protobuf 对五套 .pyi 做类型检查。覆盖所有 repeated 的 add() 结果、IE 模块内消息型选择臂、QoS 访问和显式 Presence。每版只有两个预置错误被报告，分别为不存在的过滤器属性和将字符串赋给 UInt4.value。测试覆盖类型推断，没有模拟编辑器实际点击或重构。
3. 在四个可独立判断的域中，用真实生成类回写 18 个数量或数值。PB 接受其中全部 18 个，按范围检查有 10 个在域外。列表使用占位元素，只检查数量。不能把 Python 能构造对象当作 NAS 允许发送，也不能据此断言接收方应整包拒绝。
4. 各候选从自己的描述符恢复原公共类型及原字段身份，分离新增的数值声明，按相同顺序整理无值类型定义。规范化后的完整 FileDescriptorSet 与原稿按字节比较一致，含五个项目文件和导入依赖。恢复过程显式消去了 symbols 的枚举载体和 six 的名字差异。此结果只证明旧结构可恢复，原始描述符、生成类 API、可写状态集合不因此相等。
5. 对规范化结构复用原有线缆样本，Python 回写始终使用各自真实绑定。58 个消息、178 个 IE、238 个辅助结构、14 个外框全部纳入结构检查。沿用原稿 64 个入口的展开对照。每版鉴权 17，QoS 回写 632、拒绝 904、截断 600，ePCO 双向，AA 16，SOR 与 VLAN 各 256，N3QAI 局部恢复 720、截断 4,800。范围边界另外验证，没有把新增条件接入旧解码器。

**不能宣称全量双向编解码等价。** 同一组已接受的局部样本得到相同结果。新增约束可能缩小可发送值域，尚未对每条接收处置逐一核准。上轮 UAS 位序缺口、19 个无单一键的分支、371 处未逐属性验证的旧标注、VLAN 冲突、未知项、首错、预算与回滚不在本轮闭合范围。

## 建议保留的设计与否决项

保留六类公共语义、可复用的受约束实例、用处收紧范围、原生 oneof 与稳定的数值键。调用者只提供业务值。继续以可以跳转的明确类型承载独立位宽和作用域。暂不引入试验用的字段名语法、开放枚举输入或大量局部常量。若将来正式修改语言，先采用原稿确有缺口且有原文支持的最小约束，区分发送检查和接收处置。四种试稿均不直接替换作者稿。

在工件的 out-pb/trials 下查看 bounds、symbols、six、public 的 source、bindings 与 review。parameter-ranges.csv 位于原稿 review，候选的 parameter-edges.csv、domains.json、independent.json、pyright.json、parameters.json、projection.pb 分别提供边界点、绑定、独立依据、类型检查、计量和规范化结果。另见[上轮原文摘查](https://github.com/odango-chan/jiesheng-codec/actions/runs/53159387634/job/164616257958)。
