# #68 · 直接使用原 IE 的字段

[本轮结论和差分依据](direct-review.md) · [前轮同名成员试验](inline-review.md) · [正式作者稿](README.md)

**这是独立评审副本。** 下面的完整消息逐字核对，三个波浪线围栏内是 Actions 的试验输入。没有单独的成员清单或业务配置文件。生成结果可脱离试验脚本独立编译。

```protobuf
message NetworkSliceSpecificAuthenticationCommand {
  option (MESSAGE) = { name: "NETWORK SLICE-SPECIFIC AUTHENTICATION COMMAND" clause: "8.2.31" table: "8.2.31.1.1" message_type_code: 80 extended_protocol_discriminator: 126 direction: "network to UE" significance: "dual" };
  Code8.ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  UInt4 spare_half_octet = 2 [(M) = {format: V wire_role: SPARE}];
  Code4.SecurityHeaderType security_header_type = 3 [(M) = {format: V wire_role: PLAIN}];
  Code8.Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}} exception: RETAIN_PARENT}];
  EapMessage eap_message = 6 [(M) = {format: LV_E size: {range: {max: 1500}}}];
}
```

## 1 · 选项定义

保留前轮 nas_options.proto 的 ElementSet、ValueRange 和普通 size，去掉两处 subtype 与旧约束定义。在 nas_ies.proto 导入 google/protobuf/descriptor.proto 并加入以下声明，以便直接引用当前文件中的业务类型。Components 的四个 oneof 臂只选择类型，臂名可以任意改动，子字段均由原 IE 定义。RequestContent 仅描述受检的嵌入内容。

~~~protobuf
message Constraint {
  enum Exception { REJECT = 0; RETAIN_PARENT = 1; }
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
  Exception exception = 6;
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

下面按消息分组列出所有替换行。其他业务字段沿用前轮结构。每个成分块内部取交，多块取并。空消息匹配字段存在性，非空消息递归匹配显式值，absent 只能承载缺席测试。所有谓词都检查收发两个方向。异常标识对应的操作约定见[值域与接收处置](direct-review.md)。

~~~protobuf
message RegistrationRequest {
  Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV size: {range: {max: 72}}}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}} exception: RETAIN_PARENT}];
  FiveGsMobileIdentity additional_guti = 18 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 2 five_g_guti: {}}}} exception: RETAIN_PARENT}];
}

message RegistrationAccept {
  FiveGsMobileIdentity five_g_guti = 6 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 2 five_g_guti: {}}}} exception: RETAIN_PARENT}];
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV size: {range: {max: 72}}}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}} exception: RETAIN_PARENT}];
  CipheringKeyData ciphering_key_data = 39 [(O) = { iei: 0x74 format: TLV_E receive_prefix_octets: 2672 receive_keep_items: 16}, (CONSTRAINT) = {size: {range: {min: 31 max: 2672}} sequence_of: {size: {range: {max: 16}}} exception: RETAIN_PARENT}];
}

message RegistrationComplete {
  SorTransparentContainer sor_transparent_container = 5 [(O) = {iei: 0x73 format: TLV_E size: {range: {max: 17}}}, (CONSTRAINT) = {with_components: {present: {sor: {sor_data_type: 1 acknowledgement_data: {}}}} exception: RETAIN_PARENT}];
}

message ServiceRequest {
  FiveGsMobileIdentity five_g_s_tmsi = 7 [(M) = {format: LV_E size: {single_value: 7}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 4 five_g_s_tmsi: {}}}} exception: RETAIN_PARENT}];
}

message ConfigurationUpdateCommand {
  FiveGsMobileIdentity five_g_guti = 6 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 11}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 2 five_g_guti: {}}}} exception: RETAIN_PARENT}];
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV size: {range: {max: 72}}}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}} exception: RETAIN_PARENT}];
}

message SecurityModeComplete {
  FiveGsMobileIdentity imeisv = 5 [(O) = {iei: 0x77 format: TLV_E size: {single_value: 9}}, (CONSTRAINT) = {with_components: {present: {identity: {type_of_identity: 5 imei_or_imeisv: {}}}} exception: RETAIN_PARENT}];
  FiveGsMobileIdentity non_imeisv_pei = 7 [(O) = {iei: 0x78 format: TLV_E size: {range: {min: 4}}}, (CONSTRAINT) = {with_components: [{present: {identity: {type_of_identity: 6 mac_address: {}}}}, {present: {identity: {type_of_identity: 7 eui64: {}}}}] exception: RETAIN_PARENT}];
}

message NetworkSliceSpecificAuthenticationCommand {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}} exception: RETAIN_PARENT}];
}

message NetworkSliceSpecificAuthenticationComplete {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}} exception: RETAIN_PARENT}];
}

message NetworkSliceSpecificAuthenticationResult {
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}} exception: RETAIN_PARENT}];
}

message RelayAuthenticationRequest {
  EapMessage eap_message = 6 [(M) = {format: LV_E size: {range: {min: 5}}}, (CONSTRAINT) = {containing: {} exception: RETAIN_PARENT}];
}

message PduSessionModificationRequest {
  Non3gppDelayBudget non_3gpp_delay_budget = 19 [(O) = {iei: 0x73 format: TLV_E}, (CONSTRAINT) = {size: {range: {min: 5}} exception: RETAIN_PARENT}];
}

message PduSessionEstablishmentRequest {
  PduAddress suggested_interface_identifier = 18 [(O) = {iei: 0x29 format: TLV size: {single_value: 9}}, (CONSTRAINT) = {with_components: {present: {address: {pdu_session_type_value: 2 si6lla: {value: false} pdu_address_ipv6: {}}} absent: {address: {smf_ipv6_link_local_address: {}}}} exception: RETAIN_PARENT}];
}
~~~
