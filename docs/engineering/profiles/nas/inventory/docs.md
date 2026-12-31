# NAS 格式与字段核对底稿

[盘点表目录](../../../../archive/zh-CN/validation/nas/inventory/README.zh-CN.md) · [逐字段转换](framing.md)

## 七种格式原表

[结绳｜NAS 协议 Schema 编写与使用指南](https://docs.google.com/document/d/1uV82pjKScGkQQRslrnnb6gqgp6qv6YohzoJIC7BsPWU/edit)。原样保留“当前 Engine”列，时间指原文成稿时。后续[表 06](../../../../archive/nas-workbook/06.md)、[表 19](../../../../archive/nas-workbook/19.md)另有 Go 入口记录。这里不判定 Rust 支持状态。

| 格式 | 线上排列 | IEI / LI 规则 | 3GPP 类别 | 当前 Engine |
| --- | --- | --- | --- | --- |
| T | IEI only | 1-octet IEI；无 LI、无 value | Type 2 | 不支持 |
| V | Value only | 无 IEI / LI；半 octet 或固定长度 ≥1 octet | Type 1 / Type 3 | 支持 |
| TV | IEI + Value | IEI 为 4 bit 或 8 bit；无 LI；value 为半 octet 或固定长度 ≥1 octet | Type 1 / Type 3 | 支持（4 / 8 bit IEI） |
| LV | LI + Value | 无 IEI；1-octet LI；value 0–255 octets | Type 4 | 不支持 |
| TLV | IEI + LI + Value | 1-octet IEI + 1-octet LI；value 0–255 octets | Type 4 | 支持 |
| LV-E | LI + Value | 无 IEI；2-octet LI；value 0–65535 octets | Type 6 | 不支持 |
| TLV-E | IEI + LI + Value | 1-octet IEI + 2-octet LI；value 0–65535 octets | Type 6 | 支持 |

## 覆盖口径与代表性核对

[结绳｜通用协议编解码器形式化验证方案](https://docs.google.com/document/d/1wKoB5xk0JM5dT6iPrbeSX4DMSQhgbL6YTXd30zG2s5A/edit) 的 E-5、F-1。保留历史结论，后续复核见[表 13](../../../../archive/nas-workbook/13.md)。

| 统计对象 | 数量/分布 | 口径 | 后续动作 |
| --- | --- | --- | --- |
| 消息定义 | 58 = 37 个 5GMM + 20 个 5GSM + 1 个安全保护外壳 | 2 个 Unknown IE 容器类型不计入规范消息清单 | 逐消息核对字段定义、方向、消息类型码及规范出处 |
| 消息内容行 | 669 = 196 Header + 46 Spare half-octet + 427 IE occurrence | 消息表内容行；不是 669 个独立 IE | 按消息顺序逐字段检查线上布局 |
| 独立 IE 定义 | 177 个结构完整；57 个含外部委托；120 个本地结构 | 结构完整不代表外部语义已在 Codec 内实现 | 展开 IE 结构并明确外部委托边界 |
| 规则与条件 | 833 条规则；380 条条件规则 = 122 executable + 258 semantic-only | semantic-only 依赖外部 context flags，不属于无状态核心求值 | Rule → Runtime 映射并保持两层责任分离 |
| 外层格式实例 | V 278；LV 8；TV 56；TLV 201；TLV-E 108；LV-E 18；T 0 | 合计 669 行；T 有合同/代码入口但没有当前消息实例 | 为 T 建独立 Descriptor fixture 和双向边界测试 |
| Excel 明细 | 08\_NAS消息清单：58 行，含条款、表号、方向、字段数、IE 计数和格式分布 | 来自 coverage-full.json 的静态盘点，不是逐字段规范正确性结论 | 字段级核对继续写入 Excel 的 05 模板；结论再回写 Docs |

| 核对对象 | 3GPP 规范基准 | Schema 映射 | 本轮结果 | 备注/边界 |
| --- | --- | --- | --- | --- |
| REGISTRATION REQUEST | 8.2.6.1.1；消息类型 0x41；UE→Network；Dual | 50 个 Proto 字段，对应规范表 50 行；4 个头字段、3 个 mandatory IE、43 个 optional IE | MATCH：名称、顺序、IEI、Presence、Format、Length | 表级核对完成；所有 IE 的条件语义与内部结构尚未全部核对 |
| PDU SESSION ESTABLISHMENT REQUEST | 8.3.1.1.1；消息类型 0xC1；UE→Network；Dual | 23 个 Proto 字段，对应规范表 23 行；4 个头字段、1 个 mandatory IE、18 个 optional IE | MATCH：名称、顺序、IEI、Presence、Format、Length | 表级核对完成；所有 IE 的条件语义与内部结构尚未全部核对 |
| 5GS registration type | 9.11.3.7；1 octet；bits 1–3 为 registration type，bit 4 为 FOR | type value: octet1/bit3/width3；for: octet1/bit4/width1 | MATCH | for 字段名建议改为 follow\_on\_request，仅可读性改进 |
| 5GMM capability | 9.11.3.1；Type 4；总长 3–15 octets | Schema value 1–13 octets；IEI+1-octet LI 不计入 value bounds | 长度口径 MATCH；抽核 bit 映射匹配 | 80 个 capability 位的全量逐位签核仍需保留逐项证据 |
| UE security capability | 9.11.3.54；Type 4；总长 4–10 octets；octets 5–6 optional，7–10 spare | Schema value 2–8 octets；5G-EA/IA 与 EEA/EIA 字段按 octet/bit 映射 | 长度与已核 bit 顺序 MATCH | octets 5–6 的联动条件及扩展 octets 行为需在规则层继续核对 |
| 5GSM capability | 9.11.4.1；Type 4；总长 3–15 octets | Schema value 1–13 octets；ATSSS-ST bit7/width4；SDNAEPC bit2 | 位位置 MATCH；字段语义注释存在问题 | TS 6.4.1.2 规定支持 SDNAEPC 时应设置该位；不应称为无语义 |
| Integrity protection maximum data rate | 9.11.4.7；Type 3；总长 3 octets，value 两 octets：uplink/downlink | Schema value 固定 2 octets；两个子字段 wire presence 均为 MANDATORY | MATCH | Proto optional 是为显式 presence；不能据此误判线上可缺失 |
| Maximum number of supported packet filters | 9.11.4.9；Type 3；11-bit 值，值域 17–1024；第二 value octet bits5–1 spare | bit\_octet1 / bit\_msb8 / width11；固定 spare 区域为零 | MATCH | 字段跨两个 value octets 的位序与规范一致 |
| PDU session type / SSC mode | 9.11.4.11 / 9.11.4.16；Type 1；value bits 1–3 | 两个结构均按 bit\_msb3 / width3 映射 | MATCH（位域） | 枚举值及保留值的全量语义仍需逐项签核 |

## 消息逐项索引

[结绳｜04 NAS Schema 一致性与编解码验收](https://docs.google.com/document/d/1Y21ki8y414p3tCAXV5Th9l51i8_xWq7Qqbsv28Y3Exg/edit) §3.4.2、D.3、附录 C。消息索引保留原文，格式分布及附录 C 最后一列另按 73b5a7c 复算。两份源文件为 [5GMM](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto) 和 [5GSM](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto)。

| 家族 | TS 24.501 条款 | Schema message | 消息类型 | IE occurrence | ProtoBuf 字段数 |
|---|---|---|---|---:|---:|
| 5GMM | 8.2.1 | AuthenticationRequest | 0x56 | 5 | 10 |
| 5GMM | 8.2.10 | UlNasTransport | 0x67 | 13 | 18 |
| 5GMM | 8.2.11 | DlNasTransport | 0x68 | 7 | 12 |
| 5GMM | 8.2.12 | DeregistrationRequestUeOriginating | 0x45 | 5 | 9 |
| 5GMM | 8.2.13 | DeregistrationAcceptUeOriginating | 0x46 | 0 | 4 |
| 5GMM | 8.2.14 | DeregistrationRequestUeTerminated | 0x47 | 12 | 17 |
| 5GMM | 8.2.15 | DeregistrationAcceptUeTerminated | 0x48 | 0 | 4 |
| 5GMM | 8.2.16 | ServiceRequest | 0x4C | 9 | 13 |
| 5GMM | 8.2.17 | ServiceAccept | 0x4E | 8 | 12 |
| 5GMM | 8.2.18 | ServiceReject | 0x4D | 12 | 16 |
| 5GMM | 8.2.19 | ConfigurationUpdateCommand | 0x54 | 47 | 51 |
| 5GMM | 8.2.2 | AuthenticationResponse | 0x57 | 2 | 6 |
| 5GMM | 8.2.20 | ConfigurationUpdateComplete | 0x55 | 0 | 4 |
| 5GMM | 8.2.21 | IdentityRequest | 0x5B | 1 | 6 |
| 5GMM | 8.2.22 | IdentityResponse | 0x5C | 1 | 5 |
| 5GMM | 8.2.23 | Notification | 0x65 | 1 | 6 |
| 5GMM | 8.2.24 | NotificationResponse | 0x66 | 1 | 5 |
| 5GMM | 8.2.25 | SecurityModeCommand | 0x5D | 10 | 15 |
| 5GMM | 8.2.26 | SecurityModeComplete | 0x5E | 3 | 7 |
| 5GMM | 8.2.27 | SecurityModeReject | 0x5F | 1 | 5 |
| 5GMM | 8.2.28 | SecurityProtected5gsNasMessage | wrapper | 0 | 6 |
| 5GMM | 8.2.29 | FiveGmmStatus | 0x64 | 1 | 5 |
| 5GMM | 8.2.3 | AuthenticationResult | 0x5A | 4 | 9 |
| 5GMM | 8.2.30 | ControlPlaneServiceRequest | 0x4F | 14 | 18 |
| 5GMM | 8.2.31 | NetworkSliceSpecificAuthenticationCommand | 0x50 | 2 | 6 |
| 5GMM | 8.2.32 | NetworkSliceSpecificAuthenticationComplete | 0x51 | 2 | 6 |
| 5GMM | 8.2.33 | NetworkSliceSpecificAuthenticationResult | 0x52 | 2 | 6 |
| 5GMM | 8.2.34 | RelayKeyRequest | 0x69 | 2 | 6 |
| 5GMM | 8.2.35 | RelayKeyAccept | 0x6A | 3 | 7 |
| 5GMM | 8.2.36 | RelayKeyReject | 0x6B | 2 | 6 |
| 5GMM | 8.2.37 | RelayAuthenticationRequest | 0x6C | 2 | 6 |
| 5GMM | 8.2.38 | RelayAuthenticationResponse | 0x6D | 2 | 6 |
| 5GMM | 8.2.4 | AuthenticationFailure | 0x59 | 2 | 6 |
| 5GMM | 8.2.5 | AuthenticationReject | 0x58 | 1 | 5 |
| 5GMM | 8.2.6 | RegistrationRequest | 0x41 | 46 | 50 |
| 5GMM | 8.2.7 | RegistrationAccept | 0x42 | 64 | 68 |
| 5GMM | 8.2.8 | RegistrationComplete | 0x43 | 1 | 5 |
| 5GMM | 8.2.9 | RegistrationReject | 0x44 | 16 | 20 |
| 5GSM | 8.3.1 | PduSessionEstablishmentRequest | 0xC1 | 19 | 23 |
| 5GSM | 8.3.10 | PduSessionModificationComplete | 0xCC | 2 | 6 |
| 5GSM | 8.3.11 | PduSessionModificationCommandReject | 0xCD | 2 | 6 |
| 5GSM | 8.3.12 | PduSessionReleaseRequest | 0xD1 | 2 | 6 |
| 5GSM | 8.3.13 | PduSessionReleaseReject | 0xD2 | 2 | 6 |
| 5GSM | 8.3.14 | PduSessionReleaseCommand | 0xD3 | 8 | 12 |
| 5GSM | 8.3.15 | PduSessionReleaseComplete | 0xD4 | 2 | 6 |
| 5GSM | 8.3.16 | FiveGsmStatus | 0xD6 | 1 | 5 |
| 5GSM | 8.3.17 | ServiceLevelAuthenticationCommand | 0xD8 | 1 | 5 |
| 5GSM | 8.3.18 | ServiceLevelAuthenticationComplete | 0xD9 | 1 | 5 |
| 5GSM | 8.3.19 | RemoteUeReport | 0xDA | 2 | 6 |
| 5GSM | 8.3.2 | PduSessionEstablishmentAccept | 0xC2 | 25 | 29 |
| 5GSM | 8.3.20 | RemoteUeReportResponse | 0xDB | 0 | 4 |
| 5GSM | 8.3.3 | PduSessionEstablishmentReject | 0xC3 | 9 | 13 |
| 5GSM | 8.3.4 | PduSessionAuthenticationCommand | 0xC5 | 2 | 6 |
| 5GSM | 8.3.5 | PduSessionAuthenticationComplete | 0xC6 | 2 | 6 |
| 5GSM | 8.3.6 | PduSessionAuthenticationResult | 0xC7 | 2 | 6 |
| 5GSM | 8.3.7 | PduSessionModificationRequest | 0xC9 | 17 | 21 |
| 5GSM | 8.3.8 | PduSessionModificationReject | 0xCA | 5 | 9 |
| 5GSM | 8.3.9 | PduSessionModificationCommand | 0xCB | 19 | 23 |

## D.3 格式分布

原表 58 条消息及两个辅助类型。核对列仅比较声明行号、七种格式计数和无格式选项数。5GMM 共 466 行，5GSM 共 203 行。

| 消息 | 源行 | T | V | TV | LV | TLV | LV-E | TLV-E | 无格式 | 核对 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| AuthenticationRequest | L31 | 0 | 6 | 1 | 1 | 1 | 0 | 1 | 0 | 一致 |
| AuthenticationResponse | L221 | 0 | 4 | 0 | 0 | 1 | 0 | 1 | 0 | 一致 |
| AuthenticationResult | L345 | 0 | 6 | 0 | 0 | 2 | 1 | 0 | 0 | 一致 |
| AuthenticationFailure | L518 | 0 | 5 | 0 | 0 | 1 | 0 | 0 | 0 | 一致 |
| AuthenticationReject | L637 | 0 | 4 | 0 | 0 | 0 | 0 | 1 | 0 | 一致 |
| RegistrationRequest | L743 | 0 | 6 | 6 | 0 | 31 | 1 | 6 | 0 | 一致 |
| RegistrationAccept | L1655 | 0 | 4 | 6 | 1 | 43 | 0 | 14 | 0 | 一致 |
| RegistrationComplete | L2846 | 0 | 4 | 0 | 0 | 0 | 0 | 1 | 0 | 一致 |
| RegistrationReject | L2950 | 0 | 5 | 0 | 0 | 12 | 0 | 3 | 0 | 一致 |
| UlNasTransport | L3324 | 0 | 6 | 6 | 0 | 5 | 1 | 0 | 0 | 一致 |
| DlNasTransport | L3660 | 0 | 6 | 2 | 0 | 3 | 1 | 0 | 0 | 一致 |
| DeregistrationRequestUeOriginating | L3886 | 0 | 6 | 0 | 0 | 1 | 1 | 1 | 0 | 一致 |
| DeregistrationAcceptUeOriginating | L4057 | 0 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| DeregistrationRequestUeTerminated | L4145 | 0 | 6 | 1 | 0 | 8 | 0 | 2 | 0 | 一致 |
| DeregistrationAcceptUeTerminated | L4469 | 0 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| ServiceRequest | L4557 | 0 | 6 | 0 | 0 | 5 | 1 | 1 | 0 | 一致 |
| ServiceAccept | L4800 | 0 | 4 | 0 | 0 | 6 | 0 | 2 | 0 | 一致 |
| ServiceReject | L5030 | 0 | 5 | 0 | 0 | 8 | 0 | 3 | 0 | 一致 |
| ConfigurationUpdateCommand | L5336 | 0 | 4 | 10 | 0 | 25 | 0 | 12 | 0 | 一致 |
| ConfigurationUpdateComplete | L6218 | 0 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| IdentityRequest | L6306 | 0 | 6 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| IdentityResponse | L6429 | 0 | 4 | 0 | 0 | 0 | 1 | 0 | 0 | 一致 |
| Notification | L6530 | 0 | 6 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| NotificationResponse | L6653 | 0 | 4 | 0 | 0 | 1 | 0 | 0 | 0 | 一致 |
| SecurityModeCommand | L6759 | 0 | 7 | 2 | 1 | 4 | 0 | 1 | 0 | 一致 |
| SecurityModeComplete | L7034 | 0 | 4 | 0 | 0 | 0 | 0 | 3 | 0 | 一致 |
| SecurityModeReject | L7176 | 0 | 5 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| SecurityProtected5gsNasMessage | L7277 | 0 | 6 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| FiveGmmStatus | L7412 | 0 | 5 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| ControlPlaneServiceRequest | L7513 | 0 | 6 | 3 | 0 | 7 | 0 | 2 | 0 | 一致 |
| NetworkSliceSpecificAuthenticationCommand | L7851 | 0 | 4 | 0 | 1 | 0 | 1 | 0 | 0 | 一致 |
| NetworkSliceSpecificAuthenticationComplete | L7965 | 0 | 4 | 0 | 1 | 0 | 1 | 0 | 0 | 一致 |
| NetworkSliceSpecificAuthenticationResult | L8079 | 0 | 4 | 0 | 1 | 0 | 1 | 0 | 0 | 一致 |
| RelayKeyRequest | L8193 | 0 | 5 | 0 | 1 | 0 | 0 | 0 | 0 | 一致 |
| RelayKeyAccept | L8307 | 0 | 5 | 0 | 0 | 0 | 1 | 1 | 0 | 一致 |
| RelayKeyReject | L8439 | 0 | 5 | 0 | 0 | 0 | 0 | 1 | 0 | 一致 |
| RelayAuthenticationRequest | L8558 | 0 | 5 | 0 | 0 | 0 | 1 | 0 | 0 | 一致 |
| RelayAuthenticationResponse | L8672 | 0 | 5 | 0 | 0 | 0 | 1 | 0 | 0 | 一致 |
| PduSessionModificationRequest | L41 | 0 | 4 | 4 | 0 | 4 | 0 | 9 | 1 | 一致 |
| UnknownInformationElement | L443 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 7 | 一致 |
| UnknownInformationElements | L481 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 | 一致 |
| PduSessionEstablishmentRequest | L495 | 0 | 5 | 4 | 0 | 10 | 0 | 4 | 0 | 一致 |
| PduSessionEstablishmentAccept | L915 | 0 | 6 | 4 | 1 | 8 | 1 | 9 | 0 | 一致 |
| PduSessionEstablishmentReject | L1435 | 0 | 5 | 1 | 0 | 3 | 0 | 4 | 0 | 一致 |
| PduSessionAuthenticationCommand | L1673 | 0 | 4 | 0 | 0 | 0 | 1 | 1 | 0 | 一致 |
| PduSessionAuthenticationComplete | L1784 | 0 | 4 | 0 | 0 | 0 | 1 | 1 | 0 | 一致 |
| PduSessionAuthenticationResult | L1895 | 0 | 4 | 0 | 0 | 0 | 0 | 2 | 0 | 一致 |
| PduSessionModificationReject | L2011 | 0 | 5 | 0 | 0 | 3 | 0 | 1 | 0 | 一致 |
| PduSessionModificationCommand | L2176 | 0 | 4 | 3 | 0 | 6 | 0 | 10 | 0 | 一致 |
| PduSessionModificationComplete | L2606 | 0 | 4 | 0 | 0 | 0 | 0 | 2 | 0 | 一致 |
| PduSessionModificationCommandReject | L2723 | 0 | 5 | 0 | 0 | 0 | 0 | 1 | 0 | 一致 |
| PduSessionReleaseRequest | L2834 | 0 | 4 | 1 | 0 | 0 | 0 | 1 | 0 | 一致 |
| PduSessionReleaseReject | L2948 | 0 | 5 | 0 | 0 | 0 | 0 | 1 | 0 | 一致 |
| PduSessionReleaseCommand | L3059 | 0 | 5 | 1 | 0 | 3 | 0 | 3 | 0 | 一致 |
| PduSessionReleaseComplete | L3277 | 0 | 4 | 1 | 0 | 0 | 0 | 1 | 0 | 一致 |
| FiveGsmStatus | L3393 | 0 | 5 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |
| ServiceLevelAuthenticationCommand | L3486 | 0 | 4 | 0 | 0 | 0 | 1 | 0 | 0 | 一致 |
| ServiceLevelAuthenticationComplete | L3579 | 0 | 4 | 0 | 0 | 0 | 1 | 0 | 0 | 一致 |
| RemoteUeReport | L3672 | 0 | 4 | 0 | 0 | 0 | 0 | 2 | 0 | 一致 |
| RemoteUeReportResponse | L3788 | 0 | 4 | 0 | 0 | 0 | 0 | 0 | 0 | 一致 |

<a id="registration"></a>

## 附录 C 注册请求

候选行号来自原文 be93b0e。源表引用 TS 24.501 V19.6.2 §8.2.6.1 的转录，正式 PDF 仍待逐项核验。R07、R22、R29、R30、R34 只核对下限。另见[表 11](../../../../archive/nas-workbook/11.md) 第 23 行，URSP 的 4-n 在当前 Schema 中换算为 4–257。六项的上限均不能从 n 直接推出。

| 行 | IEI | M/O | 格式 | 原表总长 | 候选换算 | 字段 | 候选行 | 73b5a7c 换算 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| R01 | 无 | M | V | 1 | 1 | extended\_protocol\_discriminator | 760 | 1 |
| R02 | 无 | M | V | 1/2 | 1/2 | security\_header\_type | 774 | 1/2 |
| R03 | 无 | M | V | 1/2 | 1/2 | spare\_half\_octet | 792 | 1/2 |
| R04 | 无 | M | V | 1 | 1 | message\_type | 810 | 1 |
| R05 | 无 | M | V | 1/2 | 1/2 | five\_gs\_registration\_type | 824 | 1/2 |
| R06 | 无 | M | V | 1/2 | 1/2 | ng\_ksi | 841 | 1/2 |
| R07 | 无 | M | LV-E | 6-n | 6-65537 | five\_gs\_mobile\_identity | 858 | 6-65537 |
| R08 | C- | O | TV | 1 | 1 | non\_current\_native\_nas\_key\_set\_identifier | 871 | 1 |
| R09 | 10 | O | TLV | 3-15 | 3-15 | five\_gmm\_capability | 890 | 3-15 |
| R10 | 2E | O | TLV | 4-10 | 4-10 | ue\_security\_capability | 908 | 4-10 |
| R11 | 2F | O | TLV | 4-74 | 4-74 | requested\_nssai | 926 | 4-74 |
| R12 | 52 | O | TV | 7 | 7 | last\_visited\_registered\_tai | 944 | 7 |
| R13 | 17 | O | TLV | 4-15 | 4-15 | s1\_ue\_network\_capability | 962 | 4-15 |
| R14 | 40 | O | TLV | 4-34 | 4-34 | uplink\_data\_status | 980 | 4-34 |
| R15 | 50 | O | TLV | 4-34 | 4-34 | pdu\_session\_status | 998 | 4-34 |
| R16 | B- | O | TV | 1 | 1 | mico\_indication | 1016 | 1 |
| R17 | 2B | O | TLV | 3 | 3 | ue\_status | 1033 | 3 |
| R18 | 77 | O | TLV-E | 14 | 14 | additional\_guti | 1051 | 14 |
| R19 | 25 | O | TLV | 4-34 | 4-34 | allowed\_pdu\_session\_status | 1069 | 4-34 |
| R20 | 18 | O | TLV | 3 | 3 | ue\_usage\_setting | 1087 | 3 |
| R21 | 51 | O | TLV | 3 | 3 | requested\_drx\_parameters | 1105 | 3 |
| R22 | 70 | O | TLV-E | 4-n | 4-65538 | eps\_nas\_message\_container | 1123 | 4-65538 |
| R23 | 74 | O | TLV-E | 3-811 | 3-811 | ladn\_indication | 1141 | 3-811 |
| R24 | 8- | O | TV | 1 | 1 | payload\_container\_type | 1159 | 1 |
| R25 | 7B | O | TLV-E | 4-65538 | 4-65538 | payload\_container | 1178 | 4-65538 |
| R26 | 9- | O | TV | 1 | 1 | network\_slicing\_indication | 1196 | 1 |
| R27 | 53 | O | TLV | 3 | 3 | five\_gs\_update\_type | 1215 | 3 |
| R28 | 41 | O | TLV | 5 | 5 | mobile\_station\_classmark\_2 | 1233 | 5 |
| R29 | 42 | O | TLV | 5-n | 5-257 | supported\_codecs | 1251 | 5-257 |
| R30 | 71 | O | TLV-E | 4-n | 4-65538 | nas\_message\_container | 1269 | 4-65538 |
| R31 | 60 | O | TLV | 4 | 4 | eps\_bearer\_context\_status | 1287 | 4 |
| R32 | 6E | O | TLV | 3-4 | 3-4 | requested\_extended\_drx\_parameters | 1305 | 3-4 |
| R33 | 6A | O | TLV | 3 | 3 | t3324\_value | 1323 | 3 |
| R34 | 67 | O | TLV | 3-n | 3-257 | ue\_radio\_capability\_id | 1341 | 3-257 |
| R35 | 35 | O | TLV | 3-42 | 3-42 | requested\_mapped\_nssai | 1359 | 3-42 |
| R36 | 48 | O | TLV | 3 | 3 | additional\_information\_requested | 1377 | 3 |
| R37 | 1A | O | TLV | 3 | 3 | requested\_wus\_assistance\_information | 1395 | 3 |
| R38 | A- | O | TV | 1 | 1 | n5gc\_indication | 1413 | 1 |
| R39 | 30 | O | TLV | 3 | 3 | requested\_nb\_n1\_mode\_drx\_parameters | 1432 | 3 |
| R40 | 29 | O | TLV | 3 | 3 | ue\_request\_type | 1450 | 3 |
| R41 | 28 | O | TLV | 3-35 | 3-35 | paging\_restriction | 1468 | 3-35 |
| R42 | 72 | O | TLV-E | 4-65538 | 4-65538 | service\_level\_aa\_container | 1486 | 4-65538 |
| R43 | 32 | O | TLV | 8 | 8 | nid | 1504 | 8 |
| R44 | 16 | O | TLV | 5 | 5 | ue\_determined\_plmn\_with\_disaster\_condition | 1522 | 5 |
| R45 | 2A | O | TLV | 3 | 3 | requested\_peips\_assistance\_information | 1540 | 3 |
| R46 | 3B | O | TLV | 3 | 3 | requested\_t3512\_value | 1558 | 3 |
| R47 | 3C | O | TLV | 3-9 | 3-9 | unavailability\_information | 1576 | 3-9 |
| R48 | 3F | O | TLV | 3 | 3 | non\_3gpp\_path\_switching\_information | 1594 | 3 |
| R49 | 56 | O | TLV | 3 | 3 | aun3\_indication | 1612 | 3 |
| R50 | 64 | O | TLV | 3 | 3 | requested\_lp\_wusps\_assistance\_information | 1630 | 3 |

## §3.5 各格式核对任务

[结绳｜02 Schema 表达能力与静态检查](https://docs.google.com/document/d/1js_8Dh8fLQkWgJw6JlxSqoU8YjipvfGSjTK7LZPiVcI/edit)。行号和实现仅指原文候选，详见[证明矩阵](../../../../archive/nas-workbook/15.md)。

| 格式 | 原文核对要点 |
| --- | --- |
| T | 0 次。只有标识。合同 L40 有定义，解码 L546 消费一个字节，编码 L398 检查 8 位标识且值为空。要证明“出现且无值”与“根本没出现”仍可区分。用合成描述检查单独标识、后接另一项、错误地附带值三种情况。没有当前消息实例，保留通用证明任务。 |
| V | 278 次。没有标识或长度，位置只能从描述和先前消费量得到。解码 L394、编码 L257。证明固定位置和位宽正确，尤其要证明半字节共用时只推进一次。见 P1。 |
| TV | 56 次。短形式是 4 位标识和 4 位值，共 1 字节；整字节标识形式为 1+n。必须先区分标识宽度，再检查固定值长。反例是把 C5 全部当作标识，丢失低位 5。见 P3。 |
| LV | 8 次。一个字节表示 n，总长 1+n。证明前缀与实际值长相等。255 能表示，256 不能截成 0。长度字段可表示零不等于某个具体 IE 允许空值。 |
| TLV | 201 次。整字节标识加一个长度字节，总长 2+n。复用 LV 的长度证明前，必须先证明已消费正确标识且剩余边界已更新。见 R09。 |
| LV-E | 18 次。两字节表示 n，总长 2+n。由 11.2.1.1.2 得到高字节在前，n = 256a+b。编码取商与余数，解码按权重相加。除 65535 和 65536 的边界外，还须检查仅剩一个前缀字节的失败路径。见 P2。 |
| TLV-E | 108 次。总长 3+n。先应用标识结论，再把新的游标交给 LV-E。验证 n = 65535 时总占用 65538，不能用 16 位临时量保存总长。子容器更小时仍按较小边界判定。 |
