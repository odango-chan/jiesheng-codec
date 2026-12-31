# 一页技术总览 · 讲者备注

Slide: **《结绳 Schema 语言与编写指南》一页技术总览**

建议时长：约 6–7 分钟。本页只做“同一条消息的四层对齐”，不是完整课程，也不替代正文。

## 0:00–0:40 · 开场与基线

这页给第一次写结绳 Schema 的 NAS 工程师。我们只跟踪一条消息：TS 24.501 V19.6.2 第 8.2.1 节的 Authentication Request，方向 network to UE，消息类型码 86，EPD 126。

先声明证据基线。Language V1 冻结在 `32435381`；#7/#39 的限定验收在 `a3561bf5`；#54 最终候选是 `d81f0d28`，合入当前 Schema 的 `7a735ab`，采用 Edition 2023 作为示例载体。#54 是隔离验证：Linux x64、CPython 3.14.11、protobuf 7.37.1，并检查描述符与生成类。生产 Descriptor Reader、完整 IDE 和 Runtime 尚未验收；#44 虽已作为 PROPOSED 设计合入 dev，但实际执行尚未完成。这个边界决定了本页哪些内容可以说“实测”，哪些只能说“合同推演”。

## 0:40–2:20 · 左侧四层：从规范表到 Schema

先看第一行，规范表。表 8.2.1.1.1 告诉我们：前四个八位组是消息头；ngKSI 和备用位共享第 4 个八位组；ABBA 是必选的 LV；RAND、AUTN、EAP 是可选 IE，分别是 TV、TLV、TLV-E。ABBA 的长度值界是 2–255；RAND 值固定 16 字节。

第二行是当前 Schema。入口文件 `entry/AuthenticationRequest.proto` 固定 RC1、根和范围。消息里，`abba = 7 [(M) = {format: LV}]`；`authentication_parameter_rand = 8 [(O) = {iei: 0x21 format: TV}]`。这里请强调：PB 字段号 7、8 是成员身份，不是线上 IEI。ABBA 在线上没有 IEI；RAND 的 IEI 是 0x21，不是字段号 8。字段号 7 与 RAND 的 IEI 21 放在一起，就是为了打断“PB 号等于 IEI”的直觉。

如果听众问“为什么类型里不写 LV 或 TLV”，指向第 3 章：同一个 `Abba` 在 Authentication Request 是 LV，在 Authentication Result 和 Security Mode Command 是 TLV。类型拥有值体，使用位置拥有外框。否则类型共享就会把某处外框写错。

## 2:20–4:10 · 左侧四层：结构值与线上字节

第三行是结构值。ngKSI 的标识设 3、TSC 为 false；ABBA 的值是 `00 00`；RAND 取 `00 11 22 ... FF` 16 个字节；AUTN 和 EAP 不出现。

第四行是 NAS 线上字节。前四个字节是 `7E 00 56 03`：7E 是 EPD，第二字节是安全头低半字节和备用位高半字节，56 是消息类型，03 是 `(tsc << 3) | id`。ABBA 是 M LV，所以写 `02 00 00`：L 是 2，然后是值，没有 IEI。RAND 如果出现，写 `21`，直接跟 16 个值字节，没有长度；这样总长是 4 + 3 + 17 = 24 字节。如果 RAND 不出现，报文在 ABBA 后结束，共 7 字节。

这里反复说一个陷阱：RAND 的 TV 不能写成 TLV。如果多写一个 `10` 当长度，下一个按 TV 解码的接收方会把它当成第一个 RAND 值字节，后续所有位置都偏了。另一方面，ABBA 的 L 只数值体，不数 L 自己。主例的两个正例是 7 字节和 24 字节；ABBA 长度 1、RAND 长度 15、ngKSI 标识 8 都由教学助手在写字节前拒绝。它们不是生产 Codec 的错误对象，只是合同推演的输入检查。

还要提醒：这些 NAS 字节不是 Python `SerializeToString()` 的结果。第 7 章里同一个结构值的 PB 序列化是 36 字节，和 NAS 的 24 字节完全不同。生成类只能证明 PB 对象存在哪些成员，不能证明 NAS 长度或过程合法。

## 4:10–5:40 · 右侧的 Presence 与 Python

现在看右侧。当前 carrier 缺省 EXPLICIT。最终 #54 分类是 691 个显式状态配对和 406 个隐式例外。691 = 638 + 53，其中 53 是 5 个定值、1 个度量长度、17 个选择器、30 个指示位。406 = 198 个头部/备用位 + 98 个派生值 + 7 个接收保留/存储值 + 103 个辅助元数据。另 11 个 Checked 派生值仍显式，不在 406 里。

关键句请说清：**691 是能区分“缺失”和“显式 false/0/空字节”的状态配对，不是 691 个字段都要求调用方每次赋值。** 旧版本 638/459 已经过时。协议 M/C/O、Protobuf presence、调用方义务是三张不同的表。

用 `pcp_present` 做最小演示：未赋值时 getter 是 false，`HasField` 也是 false，PB 为空；显式赋 false 后 getter 仍是 false，但 `HasField` 是 true，PB 是 `08 00`；序列化回读保留，`ClearField` 清除。`pcp=0` 时 `HasField("pcp")` 为 true，PB 是 `10 00`；再同时写 `pcp_present=false`，两个成员都“存在”，但 NAS 规则要求 pcp 有意义当且仅当指示位为 1，因此合同拒绝这个组合。PB 能表达，不等于 NAS 合法。

Registration Request 第 13 号字段是一个 message 字段，所以裸声明和 `HasField` 都能报告存在性；它的 IEI 0x0C 和 PB 字段号 13 又不同。还有几个边界：repeated 容器没有 `HasField`；空列表和缺失可能同形；oneof 选中的空臂仍是一个选择；空 RAND 子消息在 PB 中存在，但在 NAS 上不满足 16 字节值宽。

## 5:40–6:30 · 收束

最后给三句话。第一，**Schema 标注 ≠ 调用方赋值**：Edition 2023 缺省 EXPLICIT，普通标量不重复写注解，并不表示调用方可以省略协议 M/C 值。第二，**PB presence ≠ NAS 合规**：生成类观察需要和线缆、过程规则分开。第三，**结构成功 ≠ Runtime 或完整协议符合性**：本页的 NAS 字节是合同推演，另有生成类、助手的可重复检查；生产 Runtime、跨平台 wheel、完整 IDE 和外部真正对端没有在本版验收。

如果要继续：第 4 章 QoS Rules（选支、计数、长度、尾部和父边界），第 6 章把错误分到 protoc、Load、Encode、Decode、Unsupported、委托和过程层；第 8 章给完整的作者工作流和 PFCP/NGAP 扩展边界。

## 英文术语与图面对应

见 `terminology-map.md`。本页直接使用的中英对应包括：规范表 / Specification table；Schema 声明 / Schema declaration；结构值 / Structured value；线上字节 / Wire bytes；使用位置 / Use site；存在性 / Presence；调用方义务 / Caller duty；合同推演 / Contract derivation；隔离验证 / Isolated verification。
