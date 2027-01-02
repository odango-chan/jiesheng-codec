# #68 · 不声明异常的独立试验稿

[17 处协议对照](nas-receive-review.md) · [前轮](direct-review.md)

前轮用自定义异常值保留父结构。本版去掉该枚举、选项字段和全部 17 次使用，沿用原字段与 4 个类型引用。只使用既有的接收参数。下面第一条完整消息与产物逐字核对，三个波浪线代码块由 Actions 编译。

```protobuf
message NetworkSliceSpecificAuthenticationCommand {
  option (MESSAGE) = { name: "NETWORK SLICE-SPECIFIC AUTHENTICATION COMMAND" clause: "8.2.31" table: "8.2.31.1.1" message_type_code: 80 extended_protocol_discriminator: 126 direction: "network to UE" significance: "dual" };
  Code8.ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  UInt4 spare_half_octet = 2 [(M) = {format: V wire_role: SPARE}];
  Code4.SecurityHeaderType security_header_type = 3 [(M) = {format: V wire_role: PLAIN}];
  Code8.Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
  EapMessage eap_message = 6 [(M) = {format: LV_E size: {range: {max: 1500}}}];
}
```

## 1 · 选项定义

保留前轮 nas_options.proto 的 ElementSet、ValueRange 和普通 size，去掉两处 subtype 与旧约束定义。在 nas_ies.proto 导入 google/protobuf/descriptor.proto 并加入以下声明，以便直接引用当前文件中的业务类型。Components 的四个 oneof 臂只选择类型，臂名可以任意改动，子字段均由原 IE 定义。RequestContent 仅描述受检的嵌入内容。

~~~protobuf
message Constraint {

  message Components {
    oneof type {
      Snssai slice = 1;
      FiveGsMobileIdentity identity = 2;
      SorTransparentContainer sor = 3;
      PduAddress address = 4;
    }
  }
  message WithComponents {
    Components present = 1;
    Components absent = 2;
  }
  message SequenceOf { ElementSet size = 1; }
  message RequestContent {
    UInt8 code = 1 [(CONSTRAINT) = {value: {single_value: 1}}];
    bytes remainder = 2;
  }
  ElementSet size = 1;
  ElementSet value = 2;
  repeated WithComponents with_components = 3;
  RequestContent containing = 4;
  SequenceOf sequence_of = 5;
  reserved 6;
}
extend google.protobuf.FieldOptions { Constraint CONSTRAINT = 53301; }
extend google.protobuf.MessageOptions { Constraint TYPE_CONSTRAINT = 53302; }
~~~

## 2 · 共享组合与局部区间

~~~protobuf
message MaxNumberOfSupportedPacketFilters {
  option (IE) = { name: "Maximum number of supported packet filters" clause: "9.11.4.9" table: "9.11.4.9.1" size: {single_value: 2} };
  UInt11 maximum_number_of_supported_packet_filters = 1 [(CONSTRAINT) = {value: {range: {min: 17 max: 1024}}}];
  Spare5 spare_region_1 = 2;
}

message SnssaiLocationValidityNsAos {
  PositiveCount16 number_of_nr_cgis = 1;
  repeated SnssaiLocationValidityNrCgi nr_cgis = 2 [(CONSTRAINT) = {size: {range: {min: 1 max: 300}}}];
}

message Snssai {
  option (IE) = {
    name: "S-NSSAI" clause: "9.11.2.8" table: "9.11.2.8.1"
    size: {range: {min: 1 max: 8}}
  };
  option (TYPE_CONSTRAINT) = {with_components: [
    {absent: {slice: {mapped_hplmn_sd: {}}}},
    {present: {slice: {sd: {} mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}
  ]};
  UInt8 sst = 1;
  UInt24 sd = 2 [(O) = {}];
  UInt8 mapped_hplmn_sst = 3 [(O) = {}];
  UInt24 mapped_hplmn_sd = 4 [(O) = {}];
}
~~~

## 3 · 全部使用点

下面按消息分组列出所有替换行。其他业务字段沿用前轮结构。每个成分块内部取交，多块取并。空消息匹配字段存在性，非空消息递归匹配显式值，absent 只能承载缺席测试。约束违反本身只给出不满足的事实。如何处理见[分层对照](nas-receive-review.md)。两处 Allowed 单独保留协议明定的接收项数。

~~~protobuf
message RegistrationRequest {
  Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV size: {range: {max: 72}}}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}}}];
  FiveGsMobileIdentity additional_guti = 18 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 2 five_g_guti: {}}}}}];
}

message RegistrationAccept {
  FiveGsMobileIdentity five_g_guti = 6 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 2 five_g_guti: {}}}}}];
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV receive_keep_items: 8 size: {range: {max: 72}}}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}}}];
  CipheringKeyData ciphering_key_data = 39 [(O) = { iei: 0x74 format: TLV_E receive_prefix_octets: 2672 receive_keep_items: 16}, (CONSTRAINT) = {size: {range: {min: 31 max: 2672}} sequence_of: {size: {range: {max: 16}}}}];
}

message RegistrationComplete {
  SorTransparentContainer sor_transparent_container = 5 [(O) = {iei: 0x73 format: TLV_E size: {range: {max: 17}}}, (CONSTRAINT) = {with_components: {present: {sor: {sor_data_type: 1 acknowledgement_data: {}}}}}];
}

message ServiceRequest {
  FiveGsMobileIdentity five_g_s_tmsi = 7 [(M) = {format: LV_E size: {single_value: 7}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 4 five_g_s_tmsi: {}}}}}];
}

message ConfigurationUpdateCommand {
  FiveGsMobileIdentity five_g_guti = 6 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 2 five_g_guti: {}}}}}];
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV receive_keep_items: 8 size: {range: {max: 72}}}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}}}];
}

message SecurityModeComplete {
  FiveGsMobileIdentity imeisv = 5 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 9}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 5 imei_or_imeisv: {}}}}}];
  FiveGsMobileIdentity non_imeisv_pei = 7 [(O) = {iei: 0x78 format: TLV_E size: {range: {min: 4}}}, (CONSTRAINT) = {with_components: [{present: {identity: {type_of_identity: 6 mac_address: {}}}}, {present: {identity: {type_of_identity: 7 eui64: {}}}}]}];
}

message NetworkSliceSpecificAuthenticationCommand {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}

message NetworkSliceSpecificAuthenticationComplete {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}

message NetworkSliceSpecificAuthenticationResult {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}

message RelayAuthenticationRequest {
  EapMessage eap_message = 6 [(M) = {format: LV_E size: {range: {min: 5}}}, (CONSTRAINT) = {containing: {}}];
}

message PduSessionModificationRequest {
  Non3gppDelayBudget non_3gpp_delay_budget = 19 [(O) = {iei: 0x73 format: TLV_E}, (CONSTRAINT) = {size: {range: {min: 5}}}];
}

message PduSessionEstablishmentRequest {
  PduAddress suggested_interface_identifier = 18 [(O) = {iei: 0x29 format: TLV size: {single_value: 9}}, (CONSTRAINT) = {with_components: {present: {address: {pdu_session_type_value: 2 si6lla: {value: false} pdu_address_ipv6: {}}} absent: {address: {smf_ipv6_link_local_address: {}}}}}];
}
~~~

## 与选项分离的反例

以下是验证数据。每行是完整 V 的十六进制、按条文给定的有效前缀长度、期望能否按原值构造（1 或 0）及用于验证条件的 PB 局部值。它们不进入五份 Schema 或生成器。首个枚举从 V 的低位核对。位置由原字段描述符匹配到所有同类型的受检位置，再按普通长度界筛选。PB 投影只列测试相关成分，未列出的内容没有在本组解码。末尾多余字节不应改变物理边界。

~~~text
f200f11001004112345678 11 1 identity {type_of_identity:2 five_g_guti:{}}
0100f110f0ff0000214365 11 0 identity {type_of_identity:1 suci:{suci_imsi:{msin_digits:"\041\103\145"}}}
03000102030405060708090a0b0c0d0e0f 17 1 sor {sor_data_type:1 acknowledgement_data:{}}
01000102030405060708090a0b0c0d0e0f 17 1 sor {sor_data_type:1 acknowledgement_data:{}}
020001020304050607 9 1 address {pdu_session_type_value:2 si6lla:{value:false} pdu_address_ipv6:{}}
01c000020100000000 5 0 address {pdu_session_type_value:1 si6lla:{value:false} pdu_address_ipv4:{}}
~~~

下面分别是已判定的值语法异常和一条完整的较长更新。每行给出 V、已知的最少需求与投影类型。0 表示保留码。这里只检验从既知错误类别到接收动作的通用规则。没有让脚本猜测哪个分支需要 CounterSOR 或 IPv6 地址。

~~~text
00000102030405060708090a0b0c0d0e0f 19 sor
00000102030405060708090a0b0c0d0e0f0001 19 sor
030001020304050607 13 address
0a0001020304050607 25 address
040001020304050607 0 address
~~~
