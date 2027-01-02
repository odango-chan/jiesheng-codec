# #68 · 在消息字段上声明子类型

[完整消息、共享类型和全部 17 处声明](inline-example.md) · [上一版入口方案](declarative-review.md) · [原 SEND 账本](reverse-options.md) · [接收审计](README.md#receive-audit)

**建议去掉 Transfer、Encode/Decode 两条 RPC、Originating、Pdu 和 Octets。** 上一版用方法签名区分输入域与输出域，为此重复列出 58 个入口。已有 MESSAGE 和字段描述符足够定位约束的作用域。公共 API 原本就知道自己在构造还是读取，方向不必再通过一层 PB 消息传递。

## 收发差异还在哪里

- 共享 IE 的约束和使用位置的普通 size 同时参与收发。V 是当前层可定界的八位组串。先按 V、LV、TLV 等确定区间，再量长度。列表的 SIZE 数元素，独立于整表字节数、逐项 L 和显式 Count。
- 本试验用既有 M、O 的 subtype 声明**本位置可构造的子集**。编码检查公共域与子集的交，缺席的可选 IE 不触发值检查。解码从公共域取值，再应用本位置的接收规则，不能因为不在构造子集就拒收。把解码值交回编码器时必须重新检查。共享 IE 上的 subtype 对两方向均有效。
- 这是一条需要评审的通用解释约定。ASN.1 只定义集合，既不指定方向，也不定义 NAS 接收恢复。如果不允许这种约定，且不给操作声明不同的类型，则单一对称集合不可能同时表示“能读、不能发”。换名也无法消除该信息。这里不声称冻结的 Language V1 已接受这一解释。
- 例如 Non3gppDelayBudget 在该位置接收下限仍是 3，发送下限是 5。对 CipheringKeyData，31..2672 字节和至多 16 项限定发送，原有 receive_prefix_octets 与 receive_keep_items 仍声明接收保留策略。按完整外框消费，不能截短物理终点。当前仅一个 repeated，故可删除 list_member。多个候选须拒绝推断。禁止根据业务名称补缺省值。

## 与标准构造的对应

以下 ASN.1 对照只展示抽象值域，便于检查 PB 映射。S-NSSAI 中两个映射成分的缺席与认证位置相关。普通位置仍可用这些成分。

```asn1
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
```

- [X.680 §§50–51](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.680-202102-I%21%21PDF-E&lang=e&type=items#page=105) 的部分说明保留未提及成员的原约束。PRESENT 和 ABSENT 检查实际存在性，单值要求取到该值，显式 false 不等于缺失。PB 对 oneof 的成分直接用臂名，对照 ASN.1 时是内层 CHOICE 的 WITH COMPONENTS。备选取并时必须保留完整配对，例如 6 与 MAC、7 与 EUI-64，不能把两个码与两个臂分别求并再取笛卡尔积。
- 整数用 ValueRange，字节串或 SEQUENCE OF 用 SIZE，离散长度对应 OCTET STRING (SIZE (1 | 4))。后者作用于 NAS 编码后的 V 投影。不能把 SEQUENCE 本身当作字节串。S-NSSAI 的合法结构按位宽可得 1、2、4、5、8，认证位置排除映射成分后只剩 1、4。试验中显式保留集合便于与上轮对照。
- [X.682 内容约束](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.682-202102-I!!PDF-E&lang=e&type=items#page=15) 对应 OCTET STRING (CONTAINING RequestContent)。试验只支持单一 bytes 的 IE 和声明顺序下的定宽整数、末尾余串。containing 的 PB 字段类型直接引用内容类型。空花括号通过 Editions presence 表示启用。这个受限表示只有一种内容类型，未实现任意开放类型或完整 EAP 校验。

## 无字符串引用的代价

旧稿的消息及字段名路径、PRESENT/ABSENT 清单、内容类型字符串和 list_member 均从本轮约束中删除。名字、条款、表号等资料仍可包含字符串。Components 显式声明 17 个稀疏成分字段，复用于共享约束及各使用点。它们是 PB 选项字段，编号独立于业务字段编号。当前做法通过描述符在当前 IE 内按同名、类型、基数和 presence 校验，编译后可以持有字段身份。

这仍有两份成员拼写。protoc 能拒绝未知选项字段，却不会把该字段自动绑定到另一消息中的业务字段。改名需同步，并在加载时拒绝无法解析的成分。不承诺 IDE 自动联动重命名。将来如果同名成分需要不同类型，必须先隔离相应约束类型，不能自行猜测。也不建议改用裸字段号来隐藏这一成本。

## 验证方法

[试验入口](../../experiments/poc/nas-authoring-34/inline_review.py)复用上一轮的五份公共声明、测量组合和固定样本。它从文档取出 PB 原文，在临时目录替换同一位置，丢弃上轮的 contract.proto，重新执行 protoc。产物中的五份源可独立编译。旧 SEND 与原测试仅作为对照，不输入候选解释器。[候选进程](../../experiments/poc/nas-authoring-34/inline_probe.py)按描述符读取事实，不按 NAS 消息名、IE 名、业务字段名或码值分派。I/O 仍需通用的编码规则与原语解释。报告只覆盖本轮替换和有限传输域，不将局部外框一致视为完整协议、首错、预算或回滚等价。
