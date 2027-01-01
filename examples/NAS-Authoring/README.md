# NAS 全量作者稿 · #34 / #68

**评审用，已复现编解码差异。** 这里展示取消独立规则注册表后的写法。正式的 RC1 示例和 Rust 验证基线仍在 [../NAS](../NAS/)。[Draft PR #68](https://github.com/odango-chan/jiesheng-codec/pull/68) 记录了差分、条文依据和未解决事项。[NAS 映射文档](../../docs/engineering/profiles/nas/nas-schema-mapping.md) 维护正式结论。

## 从哪里读起

以 [RegistrationRequest](entry/RegistrationRequest.proto) 为例，入口的 `PROFILE.ROOT` 选中 [nas_5gmm.proto](nas_5gmm.proto) 里的同名消息。找到 `NasKeySetIdentifier` 后，转到 [nas_5gmm_ies.proto](nas_5gmm_ies.proto) 看组成，再看 [common/types.proto](common/types.proto) 中的 `Boolean` 和 `UInt3`。查 QoS 时从 [PduSessionModificationRequest](entry/PduSessionModificationRequest.proto) 进入 5GSM，查看 `QosRule` 和 `QosRuleOperationCode`。

## 66 个 .proto 如何分工

| 文件 | 内容 | 什么时候看 |
|---|---|---|
| [entry/](entry/) | 58 个单入口文件，各指定一个独立 ROOT，公开导入两组消息 | 选择这次编译和加载要从哪个消息开始。导入可见性大于该根实际可达的类型集合 |
| [nas_5gmm.proto](nas_5gmm.proto) | 38 个消息入口，含安全保护外层 | 注册、移动性管理、鉴权等消息中 IE 的出现位置和发送顺序 |
| [nas_5gsm.proto](nas_5gsm.proto) | 20 个消息入口，另有两个未知 IE 接收辅助结构 | 会话管理、服务级鉴权等消息的字段和封装 |
| [nas_common_ies.proto](nas_common_ies.proto) | 14 个公共 IE，如 DNN、S-NSSAI、定时器、透明容器 | 查一个具备协议身份和内部结构的公共 IE |
| [nas_5gmm_ies.proto](nas_5gmm_ies.proto) | 116 个 IE，118 个辅助结构及局部枚举 | 查 5GMM IE 内部，例如 KSI、SOR 地理区域 |
| [nas_5gsm_ies.proto](nas_5gsm_ies.proto) | 47 个 IE，106 个辅助结构及局部枚举 | 查 ePCO、QoS、包过滤器、扩展 VLAN 等结构 |
| [nas_5gmm_common.proto](nas_5gmm_common.proto) | 24 个枚举，如安全头类型和 5GMM 原因值 | 查可复用的 5GMM 数值含义 |
| [nas_5gsm_common.proto](nas_5gsm_common.proto) | 25 个枚举，如 QoS 操作码及跨消息族使用的协议鉴别符 | 查数值到名称的映射。文件名前缀标识归属，引用可以跨族 |
| [common/types.proto](common/types.proto) | `Boolean`、`UInt3`、`UInt4`、`UInt8` 四个包装类型 | 查固定线缆位宽和 PB 的 `value` 成员。这里不定义 IEI、方向或场景限制 |

这四层分别回答“从哪开始、消息有哪些 IE、IE 内有什么、值如何表示”。`*_common.proto` 主要给数值命名，`nas_common_ies.proto` 定义完整 IE，`common/types.proto` 只管基础表示。三个 common 的作用不同。

## 哪些信息写在哪里

- **结构跟着类型走。** 按协议位序读声明。把 `message`、`oneof`、`repeated` 分别理解为 ASN.1 的 SEQUENCE、CHOICE 和 SEQUENCE OF 的结构对应。PB 允许 oneof 未选择，也不替 NAS 校验外部判别码。字段号只标识 PB 字段，不能拿来当 IEI、位偏移或发送顺序。
- **封装跟着用点走。** 同一 IE 可以在不同消息里采用不同封装。看 M/C/O、V/TV/LV/TLV 及扩展长度格式、IEI 和 SEND。消息中的 M/C/O 描述 NAS 要求。PB Presence 描述调用方能否区分缺失和显式零值。两份消息文件采用文件级 IMPLICIT 并保留显式例外，包装类型还要区分外层存在与内层值。
- **只推导有唯一答案的事实。** 类型和声明顺序能给出连续固定位段。列表顺序本身推不出结束位置，单个整数类型也决定不了按方向变化的长度宽度。先确定独立区域、选择依据和边界，再谈计数、测量与跳过。注释和审计工件均不参与编码。
- **发送与接收分开判断。** 例如发送端写零、接收端忽略备用位和调用方省略字段是三件事。当前稿在 ePCO 方向、VLAN 联动、SOR 形状边界、QoS 操作与尾部等处仍缺证据。不能以编译成功认定协议等价。

## 编译和复核

从仓库根目录使用 protoc 37.1，保留以下搜索顺序。当前目录提供业务定义，另从正式示例复用 [core/options.proto](../NAS/core/options.proto)、[nas_rc1.proto](../NAS/nas_rc1.proto) 和 [nas_format.proto](../NAS/nas_format.proto)。它们声明公共扩展、NAS 选项及格式。选项类型中仍有 Rule 的定义，本稿没有注册规则实例。两套业务定义包名相同，请隔离生成目录和描述符池。

```sh
protoc -Iexamples/NAS-Authoring -Iexamples/NAS --include_imports \
  --descriptor_set_out=/tmp/nas-34-registration.pb entry/RegistrationRequest.proto
```

[Actions](../../.github/workflows/nas-authoring-34.yml) 先隔离编译所有入口，再取历史稿作对照。[复核脚本](../../experiments/poc/nas-authoring-34/review.py) 在工件 `nas-authoring-34` 的 `comparison/` 下输出引用、路径和反例。查文件使用情况看 `dependencies.csv`，查独立入口看 `entry-paths.csv`，查旧规则影响范围看 `prior-exposure.csv`。这些文件仅供复核。

**清理判断。** 58 个入口各有独立用途。其余 8 个文件均有消息路径引用。只看消息会漏掉 6 个独立 IE 入口及其专属结构。唯一没有字段直接使用的业务枚举是 `PacketFilterComponentType`，其 25 个非零值与 `PacketFilterComponent` 的 25 个显式分支键一致。它仍能提供生成代码中的符号名，删除前需检查外部调用。未知分支的边界也不能从这组枚举值推出。
