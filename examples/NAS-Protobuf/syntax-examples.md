# #68 · 推荐作者稿示例与 ASN.1 对照

[收敛评审](syntax-review.md) · [现有作者稿](README.md) · [独立差分](../../experiments/poc/nas-authoring-34/without_send.py)

这里展示**评审用、无 SEND 的完整消息声明**。每个 Protobuf 代码块来自同一套临时编译的 Editions 2023 文件。完整五份源文件、全部 58 个消息、生成类和验证记录由 Actions 提供。实际作者稿未修改。

作者只维护 Protobuf 结构和已有 NAS 布局信息。下面的 ASN.1 模块只用于说明可表示的值域，不要求作者另写一份文件。收发差异由指定版本的 NAS 规则处理。若缺少相应规则，这份副本不足以独立替换当前作者稿。

[完整五份源文件与生成类](https://github.com/odango-chan/jiesheng-codec/actions/runs/53219949529/artifacts/18433852417) · [编译与差分日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53219949529/job/164807920186)

### 如何阅读完整五文件副本

下载并解压后，source/nas.proto 是消息，nas_ies.proto 是 IE 和辅助结构，nas_options.proto 只定义原有五项扩展，nas_types.proto 与 nas_numbers.proto 提供基础类型和协议枚举。以下摘录保留原字段号、类型和选项，来自两个业务文件。每个代码块都可在完整文件中逐字定位。若要直接检查生成类，在 bindings 目录、安装 protobuf 7.37.1 的环境中运行下例。这里只验证结构值和缺席语义，PB 序列化不生成 NAS 字节。

```python
import nas_pb2 as nas

msg = nas.NetworkSliceSpecificAuthenticationCommand()
msg.extended_protocol_discriminator = 0x7E
msg.security_header_type = 0
msg.message_type = 0x50
msg.s_nssai.sst.value = 1
assert not msg.s_nssai.HasField("sd")
msg.s_nssai.sd.value = 0
msg.eap_message.value = bytes.fromhex("01 07 00 05 01")
copy = type(msg).FromString(msg.SerializeToString())
assert copy.s_nssai.HasField("sd") and copy.s_nssai.sd.HasField("value")
assert copy.s_nssai.sd.value == 0
```

## 1. 同一个 S-NSSAI 的三个使用方式

### IE 与列表

```protobuf
message Snssai {
  option (IE) = { name: "S-NSSAI" clause: "9.11.2.8" table: "9.11.2.8.1" value_min_octets: 1 value_max_octets: 8 };
  UInt8 sst = 1;
  UInt24 sd = 2 [(O) = {}];
  UInt8 mapped_hplmn_sst = 3 [(O) = {}];
  UInt24 mapped_hplmn_sd = 4 [(O) = {}];
}

message SnssaiValue {
  Length8 length_of_snssai_value = 1;  // 1..8
  Snssai snssai = 2;
}

message Nssai {
  option (IE) = { name: "NSSAI" clause: "9.11.3.37" table: "9.11.3.37.1" value_min_octets: 2 value_max_octets: 144 };
  repeated SnssaiValue snssai_values = 1;
}

message EapMessage {
  option (IE) = { name: "EAP message" clause: "9.11.2.2" table: "9.11.2.2.1" value_min_octets: 4 value_max_octets: 1501 };
  bytes value = 1;  // SIZE (4..1501)
}
```

Snssai 的 SD 为可选的 24 位字段。未出现和显式 0 不同。允许的 V 长度为 1、2、4、5、8，需要成分关系才能确定。SnssaiValue 的 Length8 记录每一项的 V 字节数，编码器可测量得到，保留其位置。外层 Nssai 量所有项加每项长度前缀，不写第二份项数。对于允许的列表，`15 07 01 01 04 02 11 22 33` 是一个示例。15 是 IEI，07 是整个 V 的字节数，第一项长 1，第二项长 4，共两项。即使总长不超过 72 字节，也不自动满足 1..8 项。

### 消息中的 LV 与 LV-E

```protobuf
message NetworkSliceSpecificAuthenticationCommand {
  option (MESSAGE) = { name: "NETWORK SLICE-SPECIFIC AUTHENTICATION COMMAND" clause: "8.2.31" table: "8.2.31.1.1" message_type_code: 80 extended_protocol_discriminator: 126 direction: "network to UE" significance: "dual" };
  Code8.ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  UInt4 spare_half_octet = 2 [(M) = {format: V wire_role: SPARE}];
  Code4.SecurityHeaderType security_header_type = 3 [(M) = {format: V wire_role: PLAIN}];
  Code8.Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  Snssai s_nssai = 5 [(M) = {format: LV value_max_octets: 4}];
  EapMessage eap_message = 6 [(M) = {format: LV_E value_max_octets: 1500}];
}
```

| NAS 字节，十六进制 | 读法 |
|---|---|
| `7e 00 50` | 5GMM 普通头与消息码 |
| `04 01 00 00 00` | LV，SST 为 1，SD 显式为零 |
| `00 05 01 07 00 05 01` | LV-E，EAP 的 V 为 5 字节，内容作为不透明字节串保留 |

该消息发送时只允许 SST 或 SST 加 SD。把中段换成 `02 01 02`，结构可以解出 SST 和映射 SST，但发送值域不允许这个组合。若改成 `01 01`，SD 缺席，外层长度随之变化。不能把限制放到共享 Snssai 上，否则列表里的映射信息也会被禁止。

## 2. 同一字段类型，不同使用点

```protobuf
message ProSeRelayTransactionIdentity {
  option (IE) = { name: "ProSe relay transaction identity" clause: "9.11.3.88" table: "9.11.3.88.1" value_min_octets: 1 value_max_octets: 1 };
  UInt8 pro_se_relay_transaction_identity_value = 1;  // 0..254
}

message RelayAuthenticationRequest {
  option (MESSAGE) = { name: "RELAY AUTHENTICATION REQUEST" clause: "8.2.37" table: "8.2.37.1.1" message_type_code: 108 extended_protocol_discriminator: 126 direction: "network to UE" significance: "dual" };
  Code8.ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  UInt4 spare_half_octet = 2 [(M) = {format: V wire_role: SPARE}];
  Code4.SecurityHeaderType security_header_type = 3 [(M) = {format: V wire_role: PLAIN}];
  Code8.Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  ProSeRelayTransactionIdentity prti = 5 [(M) = {format: V}];
  EapMessage eap_message = 6 [(M) = {format: LV_E value_min_octets: 5}];
}
```

`7e 00 6c 01 00 05 01 07 00 05 01` 中，PRTI 占一个八位组，后面是 LV-E。把 EAP 的首字节从 01 换成 02，外框仍然完整。此处要求 EAP Request。该条件只在 RelayAuthenticationRequest 的这个字段检查，不能限制其他消息的 EapMessage。若拆开 EAP，只有确定了“第一个八位组就是 Code”才有资格对该值使用单值约束。

## 3. 同一 CHOICE 的两个不同限制

```protobuf
message FiveGsMobileIdentity {
  option (IE) = { name: "5GS mobile identity" clause: "9.11.3.4" table: "9.11.3.4.1" value_min_octets: 1 value_max_octets: 65535 };
  Code3.FiveGsMobileIdentityType type_of_identity = 1;
  Fixed30 guti_or_stmsi_fixed_bits = 2 [(C) = {}];
  UInt4 identity_digit_1 = 3 [(C) = {}];
  Boolean odd_even_indication = 4 [(C) = {}];
  Code3.SupiFormat supi_format = 5 [(C) = {}];
  Spare1 suci_spare_bit8 = 6 [(C) = {}];
  Spare1 suci_spare_bit4 = 7 [(C) = {}];
  Boolean mauri = 8 [(C) = {}];
  Spare4 mac_spare_bits = 9 [(C) = {}];
  Spare5 no_identity_spare_bits = 10 [(C) = {}];
  Spare5 eui64_spare_bits = 11 [(C) = {}];
  oneof identity {
    FiveGsGutiIdentity five_g_guti = 12;
    ImeiOrImeisvIdentity imei_or_imeisv = 13;
    SuciIdentity suci = 14;
    FiveGsSTmsiIdentity five_g_s_tmsi = 15;
    MacAddressIdentity mac_address = 16;
    Eui64Identity eui64 = 17;
    NoIdentity no_identity = 18;
  }
}

message SecurityModeComplete {
  option (MESSAGE) = { name: "SECURITY MODE COMPLETE" clause: "8.2.26" table: "8.2.26.1.1" message_type_code: 94 extended_protocol_discriminator: 126 direction: "UE to network" significance: "dual" };
  Code8.ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  UInt4 spare_half_octet = 2 [(M) = {format: V wire_role: SPARE}];
  Code4.SecurityHeaderType security_header_type = 3 [(M) = {format: V wire_role: PLAIN}];
  Code8.Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  FiveGsMobileIdentity imeisv = 5 [(O) = {iei: 0x77 format: TLV_E value_min_octets: 9 value_max_octets: 9}];
  NasMessageContainer nas_message_container = 6 [(O) = {iei: 0x71 format: TLV_E}];
  FiveGsMobileIdentity non_imeisv_pei = 7 [(O) = {iei: 0x78 format: TLV_E value_min_octets: 4}];
}
```

imeisv 必须同时匹配共享选择臂和判别值 5。non_imeisv_pei 只能是 MAC 与 6，或者 EUI-64 与 7。外层 O 表示该字段可缺席。出现时才检查所选臂与值的配对。实际判别值独立保存，不能通过改写输入使冲突消失。

## 4. 长度、计数、单值与范围

```protobuf
message PayloadContainer {
  option (IE) = { name: "Payload container" clause: "9.11.3.39" table: "9.11.3.39.1" value_min_octets: 1 value_max_octets: 65535 };
  enum ContentKey {
    CONTENT_UNSPECIFIED = 0;
    CONTENT_EVENT_NOTIFICATION = 10;
    CONTENT_MULTIPLE_PAYLOADS = 15;
  }
  oneof content {
    PayloadContainerEventNotification event_notification = 1;
    PayloadContainerMultiplePayloads multiple_payloads = 2;
    bytes payload_content = 3;
  }
}

message SnssaiLocationValidityNsAos {
  PositiveCount16 number_of_nr_cgis = 1;
  enum Size { SIZE_UNSET = 0; MIN = 1; MAX = 300; }
  repeated SnssaiLocationValidityNrCgi nr_cgis = 2;
}

message MaxNumberOfSupportedPacketFilters {
  option (IE) = { name: "Maximum number of supported packet filters" clause: "9.11.4.9" table: "9.11.4.9.1" value_min_octets: 2 value_max_octets: 2 };
  enum Range { RANGE_UNSET = 0; MIN = 17; MAX = 1024; }
  UInt11 maximum_number_of_supported_packet_filters = 1;
  Spare5 spare_region_1 = 2;
}
```

PayloadContainer 的 `value_min_octets` 和 `value_max_octets` 对应投影后 V 的 SIZE，不能直接给 CHOICE 加字节数约束。这里沿用原选项，避免同时迁移元数据读取器。NS-AoS 的表长为 1..300 项，线上有两字节计数，整个区域为 2 + 8n 字节。过滤器数值域是 17..1024，线上仍占 11 位。原有 Size 和 Range 枚举只保留在既有唯一目标处，不把它们推广到多个整数或多个列表。零下限、单值和离散集合分别见下方 UInt8、EapRequestFields.code 和 SliceLength。

## 5. 完整 ASN.1 值域对照模块

以下为 X.680 表达式。消息示例省略 NAS 的固定头和物理长度，只投影需要判断的值。Identity、Sor、Address 中的 NULL 仅表示选臂，不能替代原始载荷。CipheringSets 只检查至多 16 项，零没有被这一条单独排除，完整发送还要满足总长度和其他要求。

```asn1
NasReview DEFINITIONS AUTOMATIC TAGS ::= BEGIN

UInt8  ::= INTEGER (0..255)
UInt24 ::= INTEGER (0..16777215)
PayloadValue ::= OCTET STRING (SIZE (1..65535))
FilterLimit ::= INTEGER (17..1024)
SliceLength ::= INTEGER (1 | 2 | 4 | 5 | 8)

SliceFields ::= SEQUENCE {
    sst              UInt8,
    sd               UInt24 OPTIONAL,
    mapped-hplmn-sst UInt8 OPTIONAL,
    mapped-hplmn-sd  UInt24 OPTIONAL
}
Snssai ::= SliceFields
    (WITH COMPONENTS { ..., mapped-hplmn-sd ABSENT }
     | WITH COMPONENTS { ..., sd PRESENT, mapped-hplmn-sst PRESENT,
                         mapped-hplmn-sd PRESENT })
AuthenticationSnssai ::= Snssai
    (WITH COMPONENTS { ..., mapped-hplmn-sst ABSENT, mapped-hplmn-sd ABSENT })
Nssai ::= SEQUENCE OF Snssai
RequestedOrAllowedNssai ::= Nssai (SIZE (1..8))
AccessControlValue ::= OCTET STRING (SIZE (2..3))

AuthenticationCommand ::= SEQUENCE {
    s-nssai       AuthenticationSnssai,
    eap-message   OCTET STRING (SIZE (4..1500))
}
RelayAuthenticationRequest ::= SEQUENCE {
    prti          INTEGER (0..254),
    eap-message   OCTET STRING (SIZE (5..1501))
}
EapRequestFields ::= SEQUENCE {
    code          INTEGER (1),
    remainder     OCTET STRING (SIZE (4..1500))
}

Identity ::= CHOICE {
    guti          NULL,
    stmsi         NULL,
    imei-or-imeisv NULL,
    mac-address   NULL,
    eui64         NULL,
    suci          NULL,
    no-identity   NULL
}
MobileIdentity ::= SEQUENCE {
    type-of-identity INTEGER (0..7),
    identity         Identity
}
Guti ::= MobileIdentity
    (WITH COMPONENTS { ..., type-of-identity (2),
        identity (WITH COMPONENTS { ..., guti PRESENT }) })
Stmsi ::= MobileIdentity
    (WITH COMPONENTS { ..., type-of-identity (4),
        identity (WITH COMPONENTS { ..., stmsi PRESENT }) })
Imeisv ::= MobileIdentity
    (WITH COMPONENTS { ..., type-of-identity (5),
        identity (WITH COMPONENTS { ..., imei-or-imeisv PRESENT }) })
NonImeisvPei ::= MobileIdentity
    (WITH COMPONENTS { ..., type-of-identity (6),
        identity (WITH COMPONENTS { ..., mac-address PRESENT }) }
     | WITH COMPONENTS { ..., type-of-identity (7),
        identity (WITH COMPONENTS { ..., eui64 PRESENT }) })
Sor ::= SEQUENCE {
    data-type INTEGER (0..1),
    payload   CHOICE { update NULL, acknowledgement NULL }
}
SorAcknowledgement ::= Sor
    (WITH COMPONENTS { ..., data-type (1),
        payload (WITH COMPONENTS { ..., acknowledgement PRESENT }) })
Address ::= SEQUENCE {
    si6lla         BOOLEAN,
    session-type   INTEGER (0..7),
    address        CHOICE { ipv4 NULL, ipv6 NULL, ipv4v6 NULL },
    link-local     OCTET STRING (SIZE (16)) OPTIONAL
}
SuggestedInterface ::= Address
    (WITH COMPONENTS { ..., si6lla (FALSE), session-type (2),
        address (WITH COMPONENTS { ..., ipv6 PRESENT }), link-local ABSENT })

CipheringValue ::= OCTET STRING (SIZE (31..2672))
CipheringSets ::= SEQUENCE (SIZE (0..16)) OF OCTET STRING
DelayBudgetValue ::= OCTET STRING (SIZE (5..65535))

END
```

使用 AUTOMATIC TAGS 是为了让此 ASN.1 模块独立成立。不会拿 ASN.1 标签、BER 长度或者 PER 位宽替代 NAS 定界。下限、映射约束、子类型与原始类型的使用时机见[评审结论](syntax-review.md)。
