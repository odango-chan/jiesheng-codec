# #68 · 只从 Protobuf 读取约束的收敛评审

[完整推荐示例](declarative-example.md) · [上一轮外置规则对照](syntax-review.md) · [SEND 逐项账本](reverse-options.md) · [值域与接收证据](domain-audit.md)

**建议用操作的参数类型与结果类型区分方向，删除 SEND。** 本轮对原 20 条 SEND 和两处独立收发参数做了替代试验。新增的作者事实只来自 Protobuf。旧方案用 Python 函数逐个登记业务位置，仅留作历史对照。本轮不要求 Rust、Python 或生成器另存同样的业务规则。

**结论有明确范围。** 已覆盖上述差异，尚不能断言全部 NAS 过程都能仅用 ASN.1 子类型表达。类型能描述允许的值，不能决定越界后截取几项、怎样忽略、何时上报或回滚。副本沿用原稿的接收处置参数，仍由 PB 声明。若要求连既有 NAS 处置参数也删除且只用 X.680，无法保持当前接收行为。

## 1. 方向写在哪里

两次操作的类型签名都在 contract.proto。使用 Protobuf 原生 service 和 rpc 表示接口形状，不引入网络服务、生成器插件或新的方向标记。

```protobuf
service Transfer {
  rpc Encode(Originating) returns (Octets);
  rpc Decode(Octets) returns (Pdu);
}
```

- Pdu 是 58 个已有消息类型的选择。Decode 返回这个基础集合。解码器必须核对物理边界、共享值域和接收规则，不应用编码输入的额外限制。
- Originating 只有一个 Pdu 成员，成员上的 CONSTRAINT 限定它的子集。Encode 取这个子集。未选中的消息和未出现的可选 IE 不启动该位置的值检查。显式要求 PRESENT 或 ABSENT 的成员必须另行验证。
- 额外的一层只用于编译绑定，不是 NAS 线上字段。工件中的 PB 类会显示这层包装，保留原有业务消息类。能否在正式适配层完全消除包装仍需验收。入口映射按引用类型与字段描述符建立，不能把 Pdu 的 PB tag 当作 NAS 消息类型码。
- 方向差异明确来自两个方法签名。对照 [X.880 §8.2](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.880-199407-I!!PDF-E&lang=e&type=items#page=14) 的操作参数和结果类型。这是接口建模上的对应，ASN.1 没有规定 NAS 必须使用 rpc，也没有把收发行为解释为 X.680 自带语义。

## 2. 约束与定界

只新增一个 FieldOptions 扩展 CONSTRAINT。ElementSet、ComponentConstraint 是 Protobuf 承载类型。既有 IE 和 M/C/O 的 V 上下限改为 size。使用前要先确定目标类型和计量单位。

| PB 中的声明 | 标准对应 | 解释 |
|---|---|---|
| value.range、value.single_value | ValueRange、SingleValue | 限整数或枚举的数值。Boolean 的 0 对应显式 FALSE，空包装不成立。相等端点和零都可表示 |
| size.range、size.single_value | SizeConstraint 与元素集合 | 重复字段量项数，bytes 量八位组，IE 和位置量投影后的 V，排除本层 T 和 L。省略端点沿用父域，不能从 SIZE 猜前缀宽度 |
| with_components、present、absent | WITH COMPONENTS 的部分说明与 PresenceConstraint | 使用实际字段身份。嵌套 oneof 按选臂投影。字符串引用加载时核对，不能获得与直接 PB 类型相同的重命名保证 |
| union | Union | 同一项里条件同时成立，多个备选分别判定。例如 MAC 配 6，EUI-64 配 7，不允许交叉配对 |
| containing | ContentsConstraint | 对本试验中的字节对齐内容，按声明的内容类型和 NAS 顺序读定宽整数、末尾剩余字节。不能只靠 ASN.1 推导 NAS 编码方式 |

依据 [X.680 §§50–51](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.680-202102-I%21%21PDF-E&lang=e&type=items#page=105) 及 [X.682 内容约束](https://www.itu.int/rec/dologin_pub.asp?id=T-REC-X.682-202102-I!!PDF-E&lang=e&type=items#page=15)。这是受限子集。没有把普通 SEQUENCE 或 CHOICE 直接赋予字节 SIZE。当前脚本按既有包装约定解释，未实现通用 ASN.1 编译器。

## 3. 旧的发送条件去哪了

| 原有事实 | 新声明及验证方式 |
|---|---|
| 4 条重复的 AccessTechnologyUtilizationControl 下限 | 唯一 bytes 覆盖整个 V。保留使用点 size 下限 2，删除重复测试。第五处不加限制 |
| 3 条 NSSAI 项数 | 对明确列出的列表成员使用 SIZE (1..8)。外层 72 字节不替代项数，每项仍有自己的 LV |
| 3 条切片认证 | 共享 Snssai 从组合条件推出 1、2、4、5、8。认证的编码输入再排除两个映射字段。试验额外写 1、4 离散集合用于验证，生产可在唯一推导得到证明后省略重复集合 |
| 7 条身份、1 条 SOR、1 条建议接口标识 | 单值、存在性与备选并集。实际码必须与已选臂一致。IMEI 与 IMEISV 共臂，不能丢掉实际码 |
| 1 条 Relay 的 EAP Code | 在该字段的值上声明 CONTAINING，指向 RequestContent。第一个成员是 UInt8，单值限定为 1，尾部仍透明。脚本按内容类型声明顺序处理，既不查 EAP 名称，也不把下标零写成通用条件。没有扩张为完整 EAP 验证 |
| 另外 2 个使用位置 | CipheringKeyData 的 31..2672 八位组与至多 16 项分别写在输入子类型。接收前缀、列表名和保留数沿用原选项。Non3gppDelayBudget 仅编码下限为 5，接收仍按类型下限 3 |

20 条中，4 条由共用的 V 长度承担，16 条落到 15 个使用位置。另加两个收发参数位置，共有 17 个编码位置。计数不同来自非 IMEISV PEI 的两个完整备选。

