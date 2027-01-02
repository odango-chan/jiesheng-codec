# #68 · 原字段、值域和接收处置

[完整声明与全部使用位置](direct-example.md) · [前轮同名映射](inline-review.md) · [SEND 旧账本](reverse-options.md) · [接收证据](README.md#receive-audit)

**前轮的使用位置 subtype 只影响编码准入，与 SEND 在方向上等价。** 把条件搬入字段消除了跨入口路径，但没有解决收发差异。原有 17 个同名成员来自额外的 Components 定义。绑定时按名字寻找 IE 字段，业务字段单独改名不会触发 protoc 报错。两者都是试验选择，可以分开移除。

## 1 · 让原声明成为唯一成员定义

[Protobuf Editions 的自定义选项](https://protobuf.dev/programming-guides/editions/#customoptions)是扩展。[FieldOptions 的值具有声明时指定的类型](https://protobuf.dev/programming-guides/proto2/#customoptions)。protoc 不会把任意字段声明的左侧类型自动代入右侧选项。因此本轮给约束值一个只选择**类型**的 oneof，直接填写原 IE 的局部值。比如 slice 对应 Snssai，slice 内的两个字段就是原有的 UInt8 和 UInt24 字段。既不用编号另指业务字段，也不按别名或成分名称寻找另一套描述符。

```protobuf
Snssai s_nssai = 5 [
  (M) = {format: LV size: {range: {max: 4}}},
  (CONSTRAINT) = {
    with_components: {
      absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}
    }
    exception: RETAIN_PARENT
  }
];
```

- 原 17 个成员中的 15 个直接由 Snssai、FiveGsMobileIdentity、SorTransparentContainer 和 PduAddress 提供。这 4 个类型引用是显式 PB 成本，每个类型写一次。没有按 IE 成分、消息入口或使用位置复制字段声明。新增第 5 个需做组合匹配的 IE 仍要增加一个类型臂。不能宣称所有引用都消失。
- 另外 2 个是列表字段。Nssai 和 CipheringKeyData 都只含一个 repeated 字段，按 SEQUENCE OF 的 SIZE 限制项数。仅在这个形状下允许省去列表名，多字段或多个列表均拒绝猜测。V 的字节数、每项 Length 和整表 Count 仍按原规则独立处理。
- 空消息在 present 中要求存在，在 absent 中要求缺席。非空值递归检查相应字段，枚举检查实际码值，Boolean 包装区分 false、空包装与缺席。同一个 oneof 原生保证一次只能写一个臂。并集使用多个完整分支，不能混搭 6 与 EUI-64 或 7 与 MAC。条件里不允许用一个空的 repeated 列表暗示存在性。
- 这是一种受限映射。原 PB 消息不能同时填多个互斥臂，不能用它的一个未设置的标量指代“要求缺席”。当前 absent 只接受空消息标记，当前 NAS 被检查的缺席目标恰好均满足。未覆盖任意嵌套否定或标量缺席。原字段改名可由编译器发现，选项中选用类型与被约束字段是否一致仍需在 Load 核对。

## 2 · 取消方向谓词，保留不可省的处置事实

同一条 NAS 输入，如果可以读出却不能按原值构造，那么仅靠一条返回真或假的对称准入规则就无法同时给出两个结果。将其写成 SIZE、WITH COMPONENTS 或 subtype 都不改变这个事实。方向相关的信息必须有明确来源。

```asn1
Audit DEFINITIONS AUTOMATIC TAGS ::= BEGIN
retainParent INTEGER ::= 1
Snssai ::= SEQUENCE {
    sst INTEGER (0..255),
    sd INTEGER (0..16777215) OPTIONAL,
    mappedHplmnSst INTEGER (0..255) OPTIONAL,
    mappedHplmnSd INTEGER (0..16777215) OPTIONAL
} (WITH COMPONENTS { ..., mappedHplmnSd ABSENT } |
   WITH COMPONENTS { ..., sd PRESENT, mappedHplmnSst PRESENT, mappedHplmnSd PRESENT })

Example ::= SEQUENCE {
    sNssai Snssai (WITH COMPONENTS {
        ..., mappedHplmnSst ABSENT, mappedHplmnSd ABSENT
    } ! retainParent)
}
END
```

[X.680 §§49–51、53](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.680-202102-I%21%21PDF-E&lang=e&type=items#page=110) 给出了子类型、集合、内部成分和异常标识的写法。上例只示意抽象约束，未用 ASN.1 标签替代 NAS 布局。**标准定义了 ! 和标识值的位置，没有定义 RETAIN_PARENT 这个动作。** 它是本次评审定义的异常值，对应上面的 retainParent，表示在本层限制未满足时保留已成功读出的父域值。REJECT 是试验缺省值。两者的执行语义属于通用编解码约定，不能宣称是标准命令或 3GPP 新增错误。这里同样不把扩展标记当作接收放宽开关。

| 已核对的条件 | 构造 | 接收 |
|---|---|---|
| 物理边界、父域或共享结构失败 | 不允许构造 | 不进入本层恢复，遵守原有错误处置 |
| 在父域且满足当前约束 | 正常构造 | 正常读取 |
| 在父域但不满足，未声明可恢复 | 拒绝 | 拒绝 |
| 在父域但不满足，声明保留父值 | 拒绝 | 保留可读值，仍执行原有局部保留策略 |

检查器在两方向均求同一个谓词。先取值域，再判断该层失败可否恢复。恢复不能用于吞掉截断、多余字节、错误判别或预算失败。现有接收前缀及项数上限继续由原 PB 参数提供。这里的 parent、valid、rejected 只是审计标签，不增加输出字段或诊断，不修改公共 API。

就当前 17 处的正常外部可见行为看，这与旧条件等价，方向差异并未凭空消失。区别在于同一约束可以独立验证、严格执行或单独改变接收处置。若连具名异常的通用语义也不允许约定，就应保留“纯标准约束不足以描述处置”的结论。不能默认为全部字段放宽，也不能在程序里隐式维护 17 个例外。

## 3 · 成本与差分

[原字段试验的编译副本和首轮对照](https://github.com/odango-chan/jiesheng-codec/actions/runs/53225164502/artifacts/18435901568) · [基准日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53225164502/job/164824933842) · [完整复验入口](../../experiments/poc/nas-authoring-34/direct_review.py) · [候选检查器](../../experiments/poc/nas-authoring-34/direct_probe.py)

| 口径 | 正式稿 | 前轮同名映射 | 本轮直接使用原字段 |
|---|---:|---:|---:|
| 五份源文件字节数 | 225,229 | 224,003 | 224,429 |
| 含导入的描述符字节数 | 247,809 | 249,361 | 249,046 |
| 另行声明的同名成分 | 0 | 17 | 0 |
| 本轮范围的字段及类型字符串引用 | 35 | 0 | 0 |
| 入口包装 / service / rpc | 0 | 0 | 0 |

与前轮相比，源码多 426 字节，描述符少 315 字节。与正式稿相比，源码少 800 字节，描述符多 1,237 字节。主要收益是删除两套字段定义之间的同步关系。仍有 4 个类型引用、一个字段选项、一个共享类型选项及 17 个具名异常使用点。17 次使用对应 17 个不同的消息字段，不能把它们说成完全没有方向成本。把全部异常设成默认恢复会改变未标注约束的行为。

沿用 #68 已有的样本与独立旧规则。测试父进程从原 PB 读取对照，不向候选进程传递预期答案。候选只加载试验 PB，使用通用的描述符遍历、类型身份、值匹配和定界规则。组装脚本仅从文档提取字面 PB 并定位试验替换行。工件中的 source 可独立编译。统计和期望值只用于测试。

| 检查 | 结果及边界 |
|---|---|
| 静态结构 | 58 个消息的 670 个字段，业务文件的 488 个顶层业务及辅助类型和 2,134 个字段。按编号、声明顺序、类型及 oneof 归属比对，排除字段选项和新定义的 Constraint 元数据类型。178 个 IE、49 个使用点的普通区间分别复核 |
| 组合与局部值域 | 共享组合得出 1、2、4、5、8。认证位置用 ABSENT，无需重复 1 和 4。列表项数与 V 长度分开，两个局部 SIZE / Range 仍是原来的 1..300 与 17..1024 |
| 结构和外框 | 1,936 个结构状态与 1,352 个头部形状。2,526 个给定 V 的局部外框中，290 例编码字节相同，2,236 例同拒，提取的 V 和终点一致。4 个已合并下限按公共域另验。45 组策略测量核对准入、可见字节、保留项数和物理终点 |
| 完整输入 | 两种普通消息布局共 5 条。3 条原字节往返，另 2 条可读、重新构造被拒。62 个截断和 5 个尾随样本均被拒绝。结果覆盖这组输入，未证明全量 PDU、诊断、首错、预算或回滚等价 |
| 生成与导航 | protoc 生成 Python 类、存根及 FDS。Pyright 的 12 处业务定义可跳转，前轮已移出的 2 个旧 Size / Range 枚举仍不可跳转。没有以此推断编辑器支持跨文件自动重命名 |

### 哪些信息真正影响结果

1. 固定约束，只删除全部异常标识。编码准入与字节不变，10 个使用点的 735 个局部样本由保留变为拒绝。另有 21 组测量的接收结果变化，5 个完整输入中 2 个由保留变为拒绝。三组口径不可相加。完整反例分别是存在映射 SST 的切片认证和嵌入 Code 为 2 的 Relay 请求。
2. 单独收紧 RegistrationRequest.requested_nssai，只有该处的 10 个局部样本变化。复验脚本逐一去掉每个位置的异常，输出 comparison.json 中的 per_site，按外框、测量、完整输入排列。没有观察到差异的位置只能标为缺少反例。例如身份头样本排除了非固定长度 SUCI，不能仅凭固定长度推断合法身份。未把样本覆盖当成可删除性证明。
3. 固定检查器与异常标识，只改嵌入内容的 PB 单值，8 个局部判定改变，1 个完整输入从可重发变成仅可保留。更改 IE 字段名但漏改约束时，protoc 报错。同步改名或单独改类型臂别名后复验结果不变。将约束换成另一真实 IE 时，编译通过，绑定拒绝。复验另在唯一列表旁增加第二个列表以检验歧义拒绝。
4. 外框探针依赖给定的结构值及 V，不独立解码每种 IE 的内部。735 只计公共长度界内落在约束外的局部输入，不能推断它们都是协议合法消息。完整输入才从实际字节按描述符重建业务 PB。保留父值只表达本次基线中的观察行为，不能扩展到任意 NAS 错误。

**建议接受直接引用业务成员作为下一轮设计依据。** 异常标识方案仅作能保持方向差异的对照。先裁定项目是否接受这种显式处置约定，再决定正式写法。正式 Schema、冻结语言及运行时未变。
