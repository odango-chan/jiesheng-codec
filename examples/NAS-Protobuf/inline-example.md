# #68 · 把子类型写在使用字段上

[语义与验证范围](inline-review.md) · [前轮对照](declarative-example.md)

以下是试验稿。Actions 在独立目录组装并编译五份完整文件，产物 nas-inline-review 包含 source、bindings、review。此页三个波浪线代码块就是本轮输入。先看其中一条完整消息，编译时逐字核对。

```protobuf
message NetworkSliceSpecificAuthenticationCommand {
  option (MESSAGE) = { name: "NETWORK SLICE-SPECIFIC AUTHENTICATION COMMAND" clause: "8.2.31" table: "8.2.31.1.1" message_type_code: 80 extended_protocol_discriminator: 126 direction: "network to UE" significance: "dual" };
  Code8.ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  UInt4 spare_half_octet = 2 [(M) = {format: V wire_role: SPARE}];
  Code4.SecurityHeaderType security_header_type = 3 [(M) = {format: V wire_role: PLAIN}];
  Code8.Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}} subtype: {size: {single_value: [1, 4]} with_components: {mapped_hplmn_sst: ABSENT mapped_hplmn_sd: ABSENT}}}];
  EapMessage eap_message = 6 [(M) = {format: LV_E size: {range: {max: 1500}}}];
}
```

## 1 · 约束的 Protobuf 表示

在前轮临时 nas_options.proto 中导入 nas_types.proto。Occurrence 保留通用 size，增加 `ComponentConstraint subtype = 49;`，删除 list_member 并保留编号 45。NasIeMetadata 保留前轮的 subtype。以下替换前轮 ValueRange 开始的声明。Components 只声明实际被测试的成分。编号属于约束消息，成员通过当前目标描述符的同名字段绑定。RequestContent 描述嵌入内容，未增加入口类型。

~~~protobuf
message ValueRange {
  uint64 min = 1;
  uint64 max = 2;
}
message ElementSet {
  repeated uint64 single_value = 1;
  repeated ValueRange range = 2;
}
enum Presence { OPTIONAL = 0; PRESENT = 1; ABSENT = 2; }
message Components {
  Presence mapped_hplmn_sst = 1;
  Presence mapped_hplmn_sd = 2;
  Presence sd = 3;
  Presence five_g_guti = 4;
  Presence five_g_s_tmsi = 5;
  Presence imei_or_imeisv = 6;
  Presence mac_address = 7;
  Presence eui64 = 8;
  Presence acknowledgement_data = 9;
  Presence pdu_address_ipv6 = 10;
  Presence smf_ipv6_link_local_address = 11;
  uint32 type_of_identity = 12;
  uint32 sor_data_type = 13;
  uint32 pdu_session_type_value = 14;
  bool si6lla = 15;
  ComponentConstraint snssai_values = 16;
  ComponentConstraint ciphering_data_sets = 17;
}
message ComponentConstraint {
  ElementSet size = 1;
  ElementSet value = 2;
  repeated Components with_components = 3;
  RequestContent containing = 4;
}
extend google.protobuf.FieldOptions {
  ComponentConstraint CONSTRAINT = 53301;
}
message RequestContent {
  UInt8 code = 1 [(CONSTRAINT) = {value: {single_value: 1}}];
  bytes remainder = 2;
}
~~~

## 2 · 共享类型与内部字段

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
    subtype: {with_components: [
      {mapped_hplmn_sd: ABSENT},
      {sd: PRESENT mapped_hplmn_sst: PRESENT mapped_hplmn_sd: PRESENT}
    ]}
    ]}
  };
  UInt8 sst = 1;
  UInt24 sd = 2 [(O) = {}];
  UInt8 mapped_hplmn_sst = 3 [(O) = {}];
  UInt24 mapped_hplmn_sd = 4 [(O) = {}];
}
~~~

## 3 · 全部使用位置

各段只列出需细化的字段，保留所在消息、原字段名和编号。组装时替换对应字段，未列出的字段沿用上轮。每个 with_components 块内取交，多块取并。普通 size 限定收发共用的 V 长度。使用位置的 subtype 限定构造值，接收时按公共域读取。这个区别来自本次评审约定，ASN.1 本身没有指定方向。

~~~protobuf
message RegistrationRequest {
  Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV size: {range: {max: 72}} subtype: {with_components: {snssai_values: {size: {range: {min: 1 max: 8}}}}}}];
  FiveGsMobileIdentity additional_guti = 18 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11} subtype: {with_components: {type_of_identity: 2 five_g_guti: PRESENT}}}];
}

message RegistrationAccept {
  FiveGsMobileIdentity five_g_guti = 6 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11} subtype: {with_components: {type_of_identity: 2 five_g_guti: PRESENT}}}];
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV size: {range: {max: 72}} subtype: {with_components: {snssai_values: {size: {range: {min: 1 max: 8}}}}}}];
  CipheringKeyData ciphering_key_data = 39 [(O) = { iei: 0x74 format: TLV_E receive_prefix_octets: 2672 receive_keep_items: 16 subtype: {size: {range: {min: 31 max: 2672}} with_components: {ciphering_data_sets: {size: {range: {max: 16}}}}}}];
}

message RegistrationComplete {
  SorTransparentContainer sor_transparent_container = 5 [(O) = {iei: 0x73 format: TLV_E size: {range: {max: 17}} subtype: {with_components: {sor_data_type: 1 acknowledgement_data: PRESENT}}}];
}

message ServiceRequest {
  FiveGsMobileIdentity five_g_s_tmsi = 7 [(M) = {format: LV_E size: {single_value: 7} subtype: {with_components: {type_of_identity: 4 five_g_s_tmsi: PRESENT}}}];
}

message ConfigurationUpdateCommand {
  FiveGsMobileIdentity five_g_guti = 6 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11} subtype: {with_components: {type_of_identity: 2 five_g_guti: PRESENT}}}];
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV size: {range: {max: 72}} subtype: {with_components: {snssai_values: {size: {range: {min: 1 max: 8}}}}}}];
}

message SecurityModeComplete {
  FiveGsMobileIdentity imeisv = 5 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 9} subtype: {with_components: {type_of_identity: 5 imei_or_imeisv: PRESENT}}}];
  FiveGsMobileIdentity non_imeisv_pei = 7 [(O) = {iei: 0x78 format: TLV_E size: {range: {min: 4}} subtype: {with_components: [{type_of_identity: 6 mac_address: PRESENT}, {type_of_identity: 7 eui64: PRESENT}]}}];
}

message NetworkSliceSpecificAuthenticationCommand {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}} subtype: {size: {single_value: [1, 4]} with_components: {mapped_hplmn_sst: ABSENT mapped_hplmn_sd: ABSENT}}}];
}

message NetworkSliceSpecificAuthenticationComplete {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}} subtype: {size: {single_value: [1, 4]} with_components: {mapped_hplmn_sst: ABSENT mapped_hplmn_sd: ABSENT}}}];
}

message NetworkSliceSpecificAuthenticationResult {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}} subtype: {size: {single_value: [1, 4]} with_components: {mapped_hplmn_sst: ABSENT mapped_hplmn_sd: ABSENT}}}];
}

message RelayAuthenticationRequest {
  EapMessage eap_message = 6 [(M) = {format: LV_E size: {range: {min: 5}} subtype: {containing: {}}}];
}

message PduSessionModificationRequest {
  Non3gppDelayBudget non_3gpp_delay_budget = 19 [(O) = {iei: 0x73 format: TLV_E subtype: {size: {range: {min: 5}}}}];
}

message PduSessionEstablishmentRequest {
  PduAddress suggested_interface_identifier = 18 [(O) = {iei: 0x29 format: TLV size: {single_value: 9} subtype: {with_components: {pdu_session_type_value: 2 si6lla: false pdu_address_ipv6: PRESENT smf_ipv6_link_local_address: ABSENT}}}];
}
~~~
