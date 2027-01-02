# NAS 全量作者稿 · #34 / #68

> [新版直接编写的 Protobuf 全稿](../NAS-Protobuf/README.md) · [消息入口](../NAS-Protobuf/nas.proto) · [IE 与内部结构](../NAS-Protobuf/nas_ies.proto)。本目录保留 553 处旧标注，作为反查样本。新版可以单独使用 protoc 编译。

**评审用，四类局部线缆样本可对照，全量等价性未建立。** 这里展示取消独立规则注册表后的写法。正式的 RC1 示例和 Rust 验证基线仍在 [../NAS](../NAS/)。[Draft PR #68](https://github.com/odango-chan/jiesheng-codec/pull/68) 记录了差分、条文依据和未解决事项。[NAS 映射文档](../../docs/engineering/profiles/nas/nas-schema-mapping.md) 维护正式结论。

## 从哪里读起

以 [RegistrationRequest](entry/RegistrationRequest.proto) 为例，入口的 `PROFILE.ROOT` 选中 [nas_5gmm.proto](nas_5gmm.proto) 里的同名消息。找到 `NasKeySetIdentifier` 后，转到 [nas_5gmm_ies.proto](nas_5gmm_ies.proto) 看组成，再看 [common/types.proto](common/types.proto) 中的 `Boolean` 和 `UInt3`。查 QoS 时从 [PduSessionModificationRequest](entry/PduSessionModificationRequest.proto) 进入 5GSM，查看 `QosRule` 和 `QosRuleOperationCode`。

## 66 个 .proto 如何分工

| 文件 | 内容 | 什么时候看 |
|---|---|---|
| [entry/](entry/) | 58 个单入口文件，各指定一个独立 ROOT，公开导入两组消息 | 选择这次编译和加载要从哪个消息开始。导入可见性大于该根实际可达的类型集合 |
| [nas_5gmm.proto](nas_5gmm.proto) | 38 个消息入口，含安全保护外层 | 注册、移动性管理、鉴权等消息中 IE 的出现位置和发送顺序 |
| [nas_5gsm.proto](nas_5gsm.proto) | 20 个消息入口，另有两个未知 IE 接收辅助结构 | 会话管理、服务级鉴权等消息的字段和封装 |
| [nas_common_ies.proto](nas_common_ies.proto) | 14 个公共 IE，如 DNN、S-NSSAI、定时器、透明容器 | 查一个具备协议身份和内部结构的公共 IE |
| [nas_5gmm_ies.proto](nas_5gmm_ies.proto) | 116 个 IE，120 个辅助结构及局部枚举 | 查 5GMM IE 内部，例如 KSI、SOR 地理区域 |
| [nas_5gsm_ies.proto](nas_5gsm_ies.proto) | 48 个 IE，116 个辅助结构及局部枚举 | 查 ePCO、QoS、包过滤器、扩展 VLAN 等结构 |
| [nas_5gmm_common.proto](nas_5gmm_common.proto) | 24 个枚举，如安全头类型和 5GMM 原因值 | 查可复用的 5GMM 数值含义 |
| [nas_5gsm_common.proto](nas_5gsm_common.proto) | 25 个枚举，如 QoS 操作码及跨消息族使用的协议鉴别符 | 查数值到名称的映射。文件名前缀标识归属，引用可以跨族 |
| [common/types.proto](common/types.proto) | `Boolean`、`UInt3`、`UInt4`、`UInt8` 四个包装类型 | 查固定线缆位宽和 PB 的 `value` 成员。这里不定义 IEI、方向或场景限制 |

这四层分别回答“从哪开始、消息有哪些 IE、IE 内有什么、值如何表示”。`*_common.proto` 主要给数值命名，`nas_common_ies.proto` 定义完整 IE，`common/types.proto` 只管基础表示。三个 common 的作用不同。

## UIntN 和 BitN 是什么

[Language V1 修订草案](../../docs/engineering/language/type-system.md#sized-values) 允许把常用约束封装一次。N 代表具体位数。名称仅供阅读，实际表示由类型定义给出。现有公共文件只有上表的四个类型，BitN 和更多宽度目前仅在隔离实验中验证。

| 简写 | ASN.1 值语义 | 作者填写的值 |
|---|---|---|
| `Boolean` | BOOLEAN | 真或假 |
| `UIntN` | INTEGER (0..2ᴺ−1) | 非负整数，NAS 以 N 位无符号二进制传输。更窄的协议值域另行保留 |
| `BitN` | BIT STRING (SIZE (N)) | 固定 N 个有效位，按高位在前存入 bytes，末尾未用低位补零 |

例如 `UInt4` 的整数 10 和 `Bit4` 的位串 1010 都传输四位 1010。前者填写整数 10，后者在 PB 中存一个字节 `A0`，不能写成 `0A`。固定长度的地址或原始内容仍先按 OCTET STRING 看待，SIZE 按字节计。类型相同也不能决定一个值是列表项数还是字节长度。

对由显式标量转换的包装，外层缺席、内层显式零和外层存在但内层缺失必须区分。最后一种状态在旧标量里没有对应值，草案要求拒绝。已有独立固定区域且唯一成员占满时，优先保留原字段，不为消掉一个标注新增包装。

## 哪些信息写在哪里

- **结构跟着类型走。** 按协议位序读声明。把 `message`、`oneof`、`repeated` 分别理解为 ASN.1 的 SEQUENCE、CHOICE 和 SEQUENCE OF 的结构对应。PB 允许 oneof 未选择，也不替 NAS 校验外部判别码。字段号只标识 PB 字段，不能拿来当 IEI、位偏移或发送顺序。
- **封装跟着用点走。** 同一 IE 可以在不同消息里采用不同封装。看 M/C/O、V/TV/LV/TLV 及扩展长度格式、IEI 和 SEND。消息中的 M/C/O 描述 NAS 要求。PB Presence 描述调用方能否区分缺失和显式零值。两份消息文件采用文件级 IMPLICIT 并保留显式例外，包装类型还要区分外层存在与内层值。
- **只推导有唯一答案的事实。** 类型和声明顺序能给出连续固定位段。列表顺序本身推不出结束位置，单个整数类型也决定不了按方向变化的长度宽度。先确定独立区域、选择依据和边界，再谈计数、测量与跳过。注释和审计工件均不参与编码。
- **发送与接收分开判断。** 例如发送端写零、接收端忽略备用位和调用方省略字段是三件事。缺少独立边界时不能跳过未知分支。不能以编译成功认定协议等价。

## 四处结构变化

这些是 #68 的作者稿实验，下面的编码解释尚未成为 Language V1 的默认行为。旧 PB 对象与新版不能混用。长度、计数和选择码由内容推导。IMPLICIT 标量不能区分显式零和缺席，验证样本只拒绝与内容矛盾的非零派生值。

| 阅读位置 | 作者填写什么 | 哪些内容仍需编码解释 |
|---|---|---|
| [5GSM 消息](nas_5gsm.proto) 和 [ePCO](nas_5gsm_ies.proto) | 用点选择 Uplink 或 Downlink，先放协议选项，再放附加容器。上行 0023H 只选支持指示，下行选择 QoS 规则 | 按方向展开公共分支，具体标签优先于开放分支。16 位容器标识与其后的 1 或 2 字节长度是两个独立尺寸。仅四个具名协议 ID 做了列表归属试验 |
| [ExtendedVlanPcpDeiComponent](nas_5gsm_ies.proto) | 填写 PCP 或 DEI，未启用时省略。显式零和 false 保留 | 按图以 bit 6、5 分别表示字段出现，bit 4..2、1 保持固定位置。正文有歧义，当前解释仍待裁决，不能把所有 C 字段都理解为存在位图 |
| [SorGeographicalAreaDescription](nas_5gmm_ies.proto) | 选一个形状。固定形状填写不含形状头的内容，多边形填写 3 至 15 个点，每点 6 字节 | 由选择臂给出高半字节，低半字节用于点数或备用位。测试仅核对边界，未判定坐标或多边形是否合法 |
| [QosRule](nas_5gsm_ies.proto) | 选六种操作之一，填写该操作允许的列表和尾部。修改时仅能在优先级之后填写流绑定 | 先定规则终点，按计数读完列表，按本地余量识别尾部。方向、保留值、错误恢复不可由 oneof 推出 |

公共的 TLV、长度、定宽和计数约束仍使用已有属性。没有加入注册表或可执行配置。PB 可以保存未选择的 oneof、空包装和越界值。作者稿只描述候选结构，仍需区分协议有效输入与 PB 可构造输入。

## 编译和复核

从仓库根目录使用 protoc 37.1，保留以下搜索顺序。当前目录提供业务定义，另从正式示例复用 [core/options.proto](../NAS/core/options.proto)、[nas_rc1.proto](../NAS/nas_rc1.proto) 和 [nas_format.proto](../NAS/nas_format.proto)。它们声明公共扩展、NAS 选项及格式。选项类型中仍有 Rule 的定义，本稿没有注册规则实例。两套业务定义包名相同，请隔离生成目录和描述符池。

```sh
protoc -Iexamples/NAS-Authoring -Iexamples/NAS --include_imports \
  --descriptor_set_out=/tmp/nas-34-registration.pb entry/RegistrationRequest.proto
```

[Actions](../../.github/workflows/nas-authoring-34.yml) 先独立编译新版和 RC1，再取历史提交作对照。工件 `nas-authoring-34` 的 `candidate/` 是新版生成类、描述符和验证结果。[片段测试](../../experiments/poc/nas-authoring-34/fragments.py) 把各入口的差异写入 `candidate/review/roots.csv`，局部结果写入 `candidate/review/results.json`。工件的 `comparison/` 只记录 [797af25c](https://github.com/odango-chan/jiesheng-codec/tree/797af25cd082f53c56cac5268ccffe5013a6034a/examples/NAS-Authoring) 及更早版本的对照结果，不能当作本版结果或编码输入。

**清理判断（基线 797af25c）。** 58 个入口各有独立用途。其余 8 个文件均有消息路径引用。只看消息会漏掉 6 个独立 IE 入口及其专属结构。唯一没有字段直接使用的业务枚举是 `PacketFilterComponentType`，其 25 个非零值与 `PacketFilterComponent` 的 25 个显式分支键一致。它仍能提供生成代码中的符号名，删除前需检查外部调用。未知分支的边界也不能从这组枚举值推出。

[剩余字段实验](../../experiments/poc/nas-authoring-34/residual.py) 只在 Actions 临时目录编译候选。`candidate/review/residual-521.csv` 记录各字段的原始属性、候选类型和坐标，`residual-reach.csv` 按 64 个入口统计，`residual-summary.json` 汇总两种方案。它们不作为编解码输入。
