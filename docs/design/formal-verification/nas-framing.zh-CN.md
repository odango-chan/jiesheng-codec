# NAS 消息字段的外框与转换

[通用语法、转换与证明方案](grammar-coverage.zh-CN.md)

PROPOSED · 英文同批源提交见本文末尾。以 [v1.11 盘点表](../../../formal-verification/nas-inventory/README.md)、[Google Docs 原表](../../../formal-verification/nas-inventory/docs.md) 和 [669 行复算](../../../formal-verification/nas-inventory/framing.md) 为依据。

## 1. 如何数格式

[TS 24.007 V19.3.0 §11.2.1.1 表 11.1 及 §11.2.1.1.4](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.03.00_60/ts_124007v190300p.pdf) 定义 7 个格式名、5 个类别。V 和 TV 各有两种类别，展开得 9 个合法组合。固定快照实际出现 6 个格式名、8 个组合。按边界来源再拆出一个封装尾段。它沿用 V 标签，不增加标准格式。

从 [选项合同](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/contracts/nascodec/v1/nas_options.proto#L40) 联读 format、category、iei、iei_width_bits、length_indicator、value_bits、位坐标、value_min/max_octets、wire_role 和出现条件。T 表示标识，L 表示值长，V 表示值。下表 t 为数值 IEI，x 为四位值，k 为固定字节数，n 为实际值字节数。方括号表示拼接，u8 和 u16be 为无符号长度。外框代号只用于索引。

外框 | 行 | 编码 | 解码与成功消费 | 外框示例（十六进制）
---|---:|---|---|---
T-2 | 0 | `[t]` | 只记录出现，1 字节 | `21 (fixture)`
V-1 | 102 | `slot(4, x)` | 按 bit_msb 取高或低 4 位，配对共 1 字节 | `A5 → A / 5`
V-3 | 175 | `[V(k)]` | 读 k，消费 k | `2E`
V-tail | 1 | `[V(n)]` | 取父区域余量 n，终点为父终点 | `[8..end]`
TV-1 | 35 | `16t + x` | 高 4 位匹配 t，低 4 位取 x，消费 1 | `C5 → C / 5`
TV-3 | 21 | `[t,V(k)]` | 匹配整字节再取 k，消费 1+k | `12 01`
LV-4 | 8 | `[u8(n),V(n)]` | 读 1 字节长度，消费 1+n | `02 00 00`
TLV-4 | 201 | `[t,u8(n),V(n)]` | 先匹配 t，再按 LV，消费 2+n | `10 01 00`
LV-E-6 | 18 | `[u16be(n),V(n)]` | 读 a、b，n=256a+b，消费 2+n | `00 04 01 00 01 40`
TLV-E-6 | 108 | `[t,u16be(n),V(n)]` | 先匹配 t，再按 LV-E，消费 3+n | `7A 00 04 01 00 01 40`

示例仅检查外框。T 仅用合成描述。LV-E 和 TLV-E 的例子共用同一条 QoS 规则，内层 00 01 只量末字节 40，外层 00 04 量整个规则。改变内层长度不得越过外层。外框不负责推断列表、操作码或尾段，见[表 44](../../../formal-verification/nas-inventory/44.md)。

## 2. 转换与组合

1. Load 先用角色与出现条件选择顺序字段或带标识分派。出现与值分开保存。可选项未命中不消费，由父分派处理未知标识。别名按显式规则解析，发送使用指定主标识。拒绝重复或重叠的有效选择键、格式与类别冲突、缺失边界。无标识和标识值零必须区分。

2. V-1 用共享位区域和位放置。51 对同坐标字段各覆盖高低两个半字节。注册请求 R05 在低位，R06 在高位。不能按声明顺序先写高位，也不能把 1 字节容量当作 8 位消费。TV-1 将标识和值合成一次读写。TV-3 和 V-3 要求 k 已确定。

3. 四种带长度格式都转为 Sequence 中的可选标识匹配、Length 和 BoundedRegion。标识是否存在由格式静态决定。令 p 是当前偏移，e 是父终点，h 是前缀总宽。先检查 0 ≤ p ≤ e 和 h ≤ e−p，再取 n 并检查 n ≤ e−p−h。值计划只能访问 [p+h,p+h+n)，按约定精确消费或显式保留余量。成功提交到 p+h+n。

4. Encode 独立测量值输出，检查长度宽度、已裁决的出现项与值域以及预算，再写前缀，核对实写量。Decode 在分配前检查预算和接收规则。失败不提交部分结果。长度为零与字段缺席分别处理。单字节长度拒绝 256，双字节拒绝 65536，TLV-E 总长可达 65538。10 01 缺值，10 00 低于 R09 下限，00 04 后在父域仅余 3 字节时不得借下一字段。

5. [安全封装](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7293) 的 nas_envelope 已将 opaque_payload 绑定到第 6 个字段，边界为 TO_ENVELOPE_END。封装头共 7 字节，令 e 为封装结束字节偏移（起点为零）。先检查 e ≥ 7，再验证 2 ≤ e−7 ≤ 65535。用 C9 保留 [7,e)。发送时原样写入，不增加长度前缀。无需新增 Schema 字段。

<a id="conflicts"></a>

## 3. 四个不可直接执行的上限

从 669 行筛出声明最大值超过前缀容量的四项。三种 IE 定义均有 spec_conflicts，处置为 DO_NOT_ENFORCE_PENDING_REVIEW。保留原始表值及冲突 ID。物理容量独立成立，不能推出规范允许所有较短输入。

出现项 | IE 定义 | 声明值长 | 前缀容量 | 待处理
---|---|---|---|---
[RelayKeyRequest.relay_key_request_parameters](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L8287) | [9.11.3.89](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm_ies.proto#L12156) | 21–65536 | LV 255 | 消息表 LV 与 IE 条款 Type 6 冲突，先裁决宽度及下限
[PduSessionEstablishmentAccept.authorized_qos_rules](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L1022) | [9.11.4.13](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm_ies.proto#L988) | 4–65536 | LV-E 65535 | 分开记录表值和可编码域，IE 最大值 65535
[ServiceLevelAuthenticationCommand.service_level_aa_container](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3559) | [9.11.2.10](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm_ies.proto#L2539) | 3–65536 | LV-E 65535 | 分开记录表值和可编码域，IE 最大值 65535
[ServiceLevelAuthenticationComplete.service_level_aa_container](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3652) | [9.11.2.10](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm_ies.proto#L2539) | 3–65536 | LV-E 65535 | 分开记录表值和可编码域，IE 最大值 65535

建议将表格转录值保留在来源元数据，执行计划单独绑定已裁决的宽度、取值范围和边界来源。若现有字段无法区分两者，修订 Schema。禁止静默截断、自动换宽或把待裁决上限直接下发。宽度未决时阻断相关路径。宽度确定时，即使存在规范冲突也必须拒绝超宽输出。

## 4. 证明复用边界

使用[表 30](../../../formal-verification/nas-inventory/30.md) 的编号。[表 15](../../../formal-verification/nas-inventory/15.md) 编号含义不同。T0/T1 检查源映射和静态合法性，T2 证明位读写与长度字节序，T3 证明组合后游标和父域不变量，T4 单独检查出现条件。T5/T6 分别用独立字节与结构值验证接收和发送，T7 仅在兼容域推导往返，T8 原指 Go 实现对应及终止性，不能移作 Rust 证明。每个新增字段都需重新核对协议、选项与组合前提。

英文源提交 [ae2d8f0e](https://github.com/odango-chan/jiesheng-codec/commit/ae2d8f0e73fa926cfa7ed9e9bc2e99e21c59281c)。
