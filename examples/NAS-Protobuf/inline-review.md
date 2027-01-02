# #68 · 在消息字段上声明子类型

[完整消息、共享类型和全部 17 处声明](inline-example.md) · [上一版入口方案](declarative-review.md) · [原 SEND 账本](reverse-options.md) · [接收审计](README.md#receive-audit)

**建议去掉 Transfer、Encode/Decode 两条 RPC、Originating、Pdu 和 Octets。** 上一版用方法签名区分输入域与输出域，为此重复列出 58 个入口。已有 MESSAGE 和字段描述符足够定位约束的作用域。公共 API 原本就知道自己在构造还是读取，方向不必再通过一层 PB 消息传递。

## 推荐作者写法

以三条切片认证消息中的同一字段为例。下面把试验稿中重复的离散长度集合省去。保留公共的 V 长度上限 4，编码时进一步禁止携带映射成分。

```protobuf
Snssai s_nssai = 5 [(M) = {
  format: LV
  size: {range: {max: 4}}
  subtype: {
    with_components: {
      mapped_hplmn_sst: ABSENT
      mapped_hplmn_sd: ABSENT
    }
  }
}];
```

验证时，检查器在三个位置分别复制约束并移除子类型中的 size，遍历全部成分存在性组合，按共享类型、位宽及剩余条件独立算出长度集合，三处均为 {1, 4}。该推导仅对这里的定宽组合成立。完整工件保留显式集合以检验等价性。其他字段若有无法推出的离散限制，仍应直接声明。

## 收发差异还在哪里

- 共享 IE 的约束和使用位置的普通 size 同时参与收发。V 是当前层可定界的八位组串。先按 V、LV、TLV 等确定区间，再量长度。列表的 SIZE 数元素，独立于整表字节数、逐项 L 和显式 Count。
- 本试验用既有 M、O 的 subtype 声明**本位置可构造的子集**。编码检查公共域与子集的交，缺席的可选 IE 不触发值检查。解码从公共域取值，再应用本位置的接收规则，不能因为不在构造子集就拒收。把解码值交回编码器时必须重新检查。共享 IE 上的 subtype 对两方向均有效。
- 这是一条需要评审的通用解释约定。ASN.1 只定义集合，既不指定方向，也不定义 NAS 接收恢复。如果不允许这种约定，且不给操作声明不同的类型，则单一对称集合不可能同时表示“能读、不能发”。换名也无法消除该信息。这里不声称冻结的 Language V1 已接受这一解释。
- 例如 Non3gppDelayBudget 在该位置接收下限仍是 3，发送下限是 5。对 CipheringKeyData，31..2672 字节和至多 16 项限定发送，原有 receive_prefix_octets 与 receive_keep_items 仍声明接收保留策略。按完整外框消费，不能截短物理终点。当前仅一个 repeated，故可删除 list_member。多个候选须拒绝推断。禁止根据业务名称补缺省值。

## 与标准构造的对应

以下 ASN.1 对照只展示抽象值域，便于检查 PB 映射。S-NSSAI 中两个映射成分的缺席与认证位置相关。普通位置仍可用这些成分。

```asn1
InlineReview DEFINITIONS AUTOMATIC TAGS ::= BEGIN

Snssai ::= SEQUENCE {
    sst INTEGER (0..255),
    sd INTEGER (0..16777215) OPTIONAL,
    mappedHplmnSst INTEGER (0..255) OPTIONAL,
    mappedHplmnSd INTEGER (0..16777215) OPTIONAL
} (WITH COMPONENTS { ..., mappedHplmnSd ABSENT } |
   WITH COMPONENTS { ..., sd PRESENT, mappedHplmnSst PRESENT, mappedHplmnSd PRESENT })

AuthenticationFields ::= SEQUENCE {
    sNssai Snssai (WITH COMPONENTS {
        ..., mappedHplmnSst ABSENT, mappedHplmnSd ABSENT })
}
END
```

- [X.680 §§50–51](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.680-202102-I%21%21PDF-E&lang=e&type=items#page=105) 的部分说明保留未提及成员的原约束。PRESENT 和 ABSENT 检查实际存在性，单值要求取到该值，显式 false 不等于缺失。PB 对 oneof 的成分直接用臂名，对照 ASN.1 时是内层 CHOICE 的 WITH COMPONENTS。备选取并时必须保留完整配对，例如 6 与 MAC、7 与 EUI-64，不能把两个码与两个臂分别求并再取笛卡尔积。
- 整数用 ValueRange，字节串或 SEQUENCE OF 用 SIZE，离散长度对应 OCTET STRING (SIZE (1 | 4))。后者作用于 NAS 编码后的 V 投影。不能把 SEQUENCE 本身当作字节串。S-NSSAI 的合法结构按位宽可得 1、2、4、5、8，认证位置排除映射成分后只剩 1、4。试验中显式保留集合便于与上轮对照。
- [X.682 内容约束](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.682-202102-I!!PDF-E&lang=e&type=items#page=15) 对应 OCTET STRING (CONTAINING RequestContent)。试验只支持单一 bytes 的 IE 和声明顺序下的定宽整数、末尾余串。containing 的 PB 字段类型直接引用内容类型。空花括号通过 Editions presence 表示启用。这个受限表示只有一种内容类型，未实现任意开放类型或完整 EAP 校验。

## 无字符串引用的代价

旧稿的消息及字段名路径、PRESENT/ABSENT 清单、内容类型字符串和 list_member 均从本轮约束中删除。名字、条款、表号等资料仍可包含字符串。Components 显式声明 17 个稀疏成分字段，复用于共享约束及各使用点。它们是 PB 选项字段，编号独立于业务字段编号。当前做法通过描述符在当前 IE 内按同名、类型、基数和 presence 校验，编译后可以持有字段身份。

这仍有两份成员拼写。protoc 能拒绝未知选项字段，却不会把该字段自动绑定到另一消息中的业务字段。改名需同步，并在加载时拒绝无法解析的成分。不承诺 IDE 自动联动重命名。将来如果同名成分需要不同类型，必须先隔离相应约束类型，不能自行猜测。也不建议改用裸字段号来隐藏这一成本。

## 验证方法

[试验入口](../../experiments/poc/nas-authoring-34/inline_review.py)复用上一轮的五份公共声明、测量组合和固定样本。它从文档取出 PB 原文，在临时目录替换同一位置，丢弃上轮的 contract.proto，重新执行 protoc。产物中的五份源可独立编译。旧 SEND 与原测试仅作为对照，不输入候选解释器。[候选进程](../../experiments/poc/nas-authoring-34/inline_probe.py)按描述符读取事实，不按 NAS 消息名、IE 名、业务字段名或码值分派。I/O 仍需通用的编码规则与原语解释。报告只覆盖本轮替换和有限传输域，不将局部外框一致视为完整协议、首错、预算或回滚等价。

## 本轮对照

[五份完整源码与工件](https://github.com/odango-chan/jiesheng-codec/actions/runs/53224069622/artifacts/18435022698) · [执行日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53224069622/job/164821366501)

| 口径 | 正式作者稿 | 上轮接口副本 | 本轮字段副本 |
|---|---:|---:|---:|
| proto 文件数 | 5 | 6 | 5 |
| 额外入口联合 / 输入包装 / 字节包装 | 0 | 3 | 0 |
| service / rpc | 0 / 0 | 1 / 2 | 0 / 0 |
| 本次约束中的字符串引用出现次数 | 35 | 66 | 0 |
| 源码字节 | 225,229 | 229,275 | 224,003 |
| 含导入描述符字节 | 247,809 | 255,829 | 249,361 |

原稿计 SEND 和 list_member。上轮计 Originating 内 61 处（含 1 个内容类型名）、共享组合的 4 处和 list_member 的 1 处。仅统计本次约束，不含文档元数据或 import。较上轮减少 5,272 源码字节（2.30%），描述符减少 6,468 字节（2.53%）。较正式稿源码减少 1,226 字节（0.54%），描述符仍增加 1,552 字节。源码包含注释和排版，不能推断运行时内存收益。

1. 58 个消息和 670 个消息字段中，仅 12 个消息的 17 个位置需要单独的构造域。旧 20 条 SEND 中，4 条下限并入普通 V 界，16 条落在 15 个位置（PEI 两个备选），另外 2 个位置来自原收发参数。共享类型、49 个使用点区间和 178 个 IE 区间分别核对。业务文件中 488 个顶层消息及辅助类型的 2,134 个字段保持编号、类型、顺序与 oneof 归属。比对时剔除字段选项，再对本轮更改另测。
2. 1,936 个结构状态与 1,352 个头部形状。可形成外框的 2,526 例中，290 例通过且编码字节一致，2,236 例同拒。核对解出的 V 与消费终点。45 组边界另核对准入、可见字节、保留项数和物理终点。给定的 V、模拟头或独立测量不必然对应合法完整 PDU。
3. 对两种普通消息布局的 5 个完整输入，3 个逐字节往返，2 个可读但不能按原值发出。拒绝 62 个截断和 5 个尾随样本。[逐字节示例](syntax-examples.md)中的 LV 段 `02 01 02` 含映射 SST，满足接收上限 4，违反认证发送时的 ABSENT。另一例将 Relay 的嵌入 Code 从 1 改为 2，LV-E 仍可定界。若对称套用子类型，两例都会丢失。在局部外框样本中，对称检查会额外拦下 735 个满足公共长度界的样本，涉及 10 个位置。其中 EAP 510、身份 192、NSSAI 列表 30、切片认证 3。这个数仅反映长度界与构造谓词的差集，不能当成 735 条合法 PDU。
4. 编译负例与绑定负例分开验证。选项字段拼写错误由 protoc 拒绝。单独改业务字段名，protoc 仍可通过，候选绑定失败。17 处逐一放入别的 IE 的成分也全部被拒。Pyright 在生成类上 12 处业务定义跳转保留，前轮移出的 2 个旧枚举仍无跳转。这不检验编辑器在 proto 文件之间自动重命名。
5. 固定检查器，仅在隔离副本改动 10 个单值，重新编译后 252 个局部判定和 1 个完整输出随之变化。把受约束成员移到第二个字节，另有 4 个判定改变。两次变体的接收 V 和消费终点保持不变。这是排查业务常量及固定偏移的反例测试，不能证明任意程序均无硬编码。

工件中 source 为建议的可编译试验副本，bindings 为 Python 类、类型存根与描述符。review 下的 bindings.json、plain.json、symmetric.json、definitions.json 和 results.json 是输出证据，不参与规则输入。上一轮的 service 只在历史对照实验中保留。
