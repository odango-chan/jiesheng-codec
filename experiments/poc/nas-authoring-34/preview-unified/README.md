# NAS 完整预览 · 逐项和整表分开定界

[58 个消息](nas.proto) · [178 个 IE 和辅助类型](nas_ies.proto) · [基础类型](nas_types.proto) · [协议枚举](nas_numbers.proto) · [消息选项](nas_options.proto) · [试验用选项副本](core/options.proto#L27)

这份独立评审稿基于 [scoped](../preview-scoped/README.md)。只在 #68 的试验目录比较写法，不改变正式 Schema、冻结语言和运行时。推荐把**逐项编码写在元素的使用位置，把整表编码写在 SEQUENCE_OF 上**。能证明整表独占一个精确区域时可以省略 END。采用这个简写仍须在装载前还原终止策略。

## 先看同一元素的两种列表

```protobuf
message NsagEntry {
  reserved 1;
  UInt8 nsag_identifier = 2;
  repeated UnmappedSnssai snssai_list = 3 [
    (M).format = LV,
    (codec.SEQUENCE_OF).format = LV
  ];
  UInt8 nsag_priority = 4;
  FiveGsTrackingAreaIdentityList tai_list = 5 [(O) = {format: LV}];
}

message OperatorDefinedSnssaiCriteria {
  reserved 1;
  repeated UnmappedSnssai snssai_pairs = 2 [
    (M).format = LV,
    (codec.SEQUENCE_OF) = {COUNT: {PREFIX_BITS: 8} SIZE: {RANGE: {MIN: 1}}}
  ];
}
```

两项 V 分别为 `01`、`02 00 00 00`。先按逐项 LV 生成 `01 01 04 02 00 00 00`，再看列表外层。

| 外层 | 结果（十六进制） | 度量 |
|---|---|---|
| [NSAG](nas_ies.proto#L2218) | **07** 01 01 04 02 00 00 00 | 两项连同各自的 L 占 7 字节。前面的标识、后面的优先级和 TAI 不计入 |
| [运营商条件](nas_ies.proto#L1120) | **02** 01 01 04 02 00 00 00 | 2 个物理项。SIZE 下限对值施加约束 |
| [外层 TLV 的结构对照](../unified_controls.proto) | **15 07** 01 01 04 02 00 00 00 | 仅外层发一次 IEI |
| [外层 LV 加 Count 的结构对照](../unified_controls.proto) | **08 02** 01 01 04 02 00 00 00 | 外层的 L 包含计数字节。读够两项后还必须恰好耗尽 V |

后两行是合成的编码对照。真实消息中引用 [Nssai](nas_ies.proto#L1033) 的 6 处 TLV 继续在消息字段上声明 IEI 与 TLV，类型内只写逐项 LV。这样保留 IE 身份、可选字段 Presence 和各处的 SIZE 收窄。不要再给该列表补一层 LV。

## 哪些信息能省

| 位置 | 旧版 | 评审写法 | 停止证据 |
|---|---|---|---|
| [NSAG](nas_ies.proto#L2218)、[时间有效性](nas_ies.proto#L2468) | 逐项 LV + FRAME8 + END | 两层各写一次 LV | 逐项前缀保证前进，整表 L 限定局部终点 |
| [运营商类别](nas_ies.proto#L1069) | FRAME8 + END | 整表 LV | 每项先读 8 位类型，表外还有条件字段 |
| [过滤器组件](nas_ies.proto#L2982) | FRAME8 + END | 整表 LV | 每项都有组件码。即使选择空内容也会消耗编码。未知码不能据此猜下一项 |
| [ECS](nas_ies.proto#L3971) | FRAME24 + END | 仅保留 24 位前缀 | 每项另有 Length24，内部还有 LV_E。三者范围不同 |
| 26 处相邻 Count | COUNT 与可选 SIZE | 只写一个属性时可用 `(codec.SEQUENCE_OF).COUNT.PREFIX_BITS = 8` | 按物理项数停止，4/6/8/16 位分别 6/1/18/1 处 |
| 其余 69 处 | 其他证据 | 原语义保留 | 不能由 repeated 自动补 END。含父层边界、条件前缀、分离计数等 |

总计 100 个业务列表，25 个逐项 LV/LV_E（16/9），其中 2 个同时有外层 LV，5 个同时有 Count。100 不含约束元数据自身的 repeated。保留 14 处独立长度和 6 处独立计数。沿用[上轮逐项审计](../../../../examples/NAS-Protobuf/list-scope.md)和 combined 工件的 markers.csv。5 个条件计数仍要区分“不发”和“发零”，剩下的 [PayloadContainerEntry](nas_ies.proto#L1174) 把四位类型夹在 Count 和列表之间，移动后 256 个组合中有 240 个改变字节。列表元素自身再含列表时，内层 Count 放在那个 repeated 上。外层不重复声明。

## 推导规则及反例

1. 只把无额外修正、按字节计 V、自有 8/16 位长度前缀的精确区域映射成 LV/LV_E。有独立固定 IEI 才可加 T，T 和 L 均不计入该层 V。动态 CHOICE 判别、宽标签和前后缀共享不能靠改名折叠。24 位不能截成 16 位。
2. 有 Count 先服从物理项数。若另有外层长度，逐项不得越界，退出还要精确耗尽。不得同时推导第二种终止方式。无 Count、无其他停止策略且独占精确 V，才在本试验中补 END。每次成功必须前进，截断不能当正常结束，失败不能吞掉后继字段。特殊尾部处理另需明确证据。
3. 仅有逐项 LV 时，`01 01 01 02` 可以是两项，也可以是一项再跟一个可选 LV。SIZE 只能限制候选，不能自动指定分割点。接收丢弃某项后，保留项数也不能恢复线上计数。
4. [ITU-T X.680](https://www.itu.int/rec/T-REC-X.680-202102-I/en) §26、§49.2 和 §49.5 区分 SEQUENCE OF、元素约束和整表约束。例如 `SEQUENCE SIZE (1..16) OF OCTET STRING (SIZE (1 | 4))` 约束项数与单项大小。这里只说明作用域。LV、TLV 和计数位宽来自 NAS 编码，不能从 ASN.1 SIZE 推得。

## 方案成本与验证边界

只统计 100 条 repeated 声明，不含空白、注释、选项定义或生成物。括号内扩展每次使用计一次。单属性用标准 Protobuf 点号缩写，多属性仍用聚合写法。

| 方案 | 非空白字符 | 扩展使用次数 | FRAME / END | 代价 |
|---|---:|---:|---:|---|
| scoped | 6,482 | 64 | 5 / 5 | 复用原选项定义 |
| 仅省 END | 6,327 | 59 | 5 / 0 | 无需改选项定义，需在装载前展开 |
| 本页 | 6,219 | 59 | 1 / 0 | 省 263 字符（4.1%），包括点号缩写 |

本页没有新增 FieldOptions 扩展。只在隔离副本的 SequenceOfOptions 复用 NAS 已有的 format 和 iei 两个成员名及其类型，iei 只用于合成 TLV 对照。副本为此导入 NAS 枚举，不建议把该依赖带入通用核心。若要求连选项定义也不能扩充，优先选仅省 END。把所有信息合进 M.sequence_of 的[对照稿](https://github.com/odango-chan/jiesheng-codec/tree/c8f6d27a9e5652954790c53d072b27f6bfd2ebb8/experiments/poc/nas-authoring-34/preview-unified)会给 22 个原本无 M 的位置添加角色，放弃此方案。

[检查脚本](../unified_scope.py)分别编译全稿和仅省 END 的对照，按文件名比较完整描述符集合。还原四个 LV 和五个 END，移除试验选项定义差量后，要求其余内容完全相同，包含所有角色、约束和字段号。复用上一轮的 Python 生成类测试与局部线缆差分，另测 5 个位置的 1,284 个边界值、合成双层标签、截断、计数冲突及重新分割。6 组合成格式有 24 个往返、132 个截断。8,415 个变异中 8,391 个被拒绝，另外 24 个可分成不同的不透明值并逐字节重编码。不能把所有改动都当错误。非逐项 LV 的内部内容在边界探针中按不透明切片处理。

在 GitHub Actions 的 nas-unified-scope 工件中查看 lists.csv、cost.json、added-roles.json、inventory.json、replay.json、no-end/ 与 scoped/bindings/。后者是本页完整稿的 Python 类、类型提示与描述符。构建方式与[上一版](../preview-scoped/README.md)相同。这里只证明指定变换的描述符还原和已测片段的一致性。未证明任意完整 PDU、接收恢复、首错、预算及回滚等价，未将这套简写接入运行时。
