# #68 · 仅由 Protobuf 声明的试验副本

[收敛结论与验证范围](declarative-review.md) · [现有作者稿](README.md)

[六份完整 proto、Python 生成类与逐项工件](https://github.com/odango-chan/jiesheng-codec/actions/runs/53222648091/artifacts/18433684874) · [执行日志](https://github.com/odango-chan/jiesheng-codec/actions/runs/53222648091/job/164816759623)

Actions 直接编译第 1 至 3 节的 Protobuf 声明，并核对下方消息摘录。正式作者稿不变。用原有的五份文件作为结构基线，另加一份原生 Protobuf 接口声明。接口只描述参数与结果类型，不部署服务。

## 先看一条完整消息

下面摘自临时 nas.proto。M 上保留两种前缀与通用长度区间。第 3 节 Originating 中的同名使用位置给编码输入附加离散集合与成分约束。解码结果只引用 Pdu，故不会沿用那条输入约束。

```protobuf
message NetworkSliceSpecificAuthenticationCommand {
  option (MESSAGE) = { name: "NETWORK SLICE-SPECIFIC AUTHENTICATION COMMAND" clause: "8.2.31" table: "8.2.31.1.1" message_type_code: 80 extended_protocol_discriminator: 126 direction: "network to UE" significance: "dual" };
  Code8.ExtendedProtocolDiscriminator extended_protocol_discriminator = 1 [(M) = {format: V wire_role: EPD}];
  UInt4 spare_half_octet = 2 [(M) = {format: V wire_role: SPARE}];
  Code4.SecurityHeaderType security_header_type = 3 [(M) = {format: V wire_role: PLAIN}];
  Code8.Nas5gmmMessageType message_type = 4 [(M) = {format: V wire_role: MESSAGE_CODE}];
  Snssai s_nssai = 5 [(M) = {format: LV size: {range: {max: 4}}}];
  EapMessage eap_message = 6 [(M) = {format: LV_E size: {range: {max: 1500}}}];
}
```

对照样本 `7e 00 50 02 01 02 00 05 01 07 00 05 01` 中，S-NSSAI 长度为 2，包含 SST 和映射 SST。共享 Snssai 能承载这个值。尝试从指定认证入口编码时，离散长度集合只有 1、4，映射字段也必须缺席，所以检查失败。这里只演示结构读取，不裁决上层过程是否接受。

## 1. 约束的 Protobuf 表示

这一段加入选项定义文件的临时副本。原有 IE 和使用点的 V 上下限改用同一个 ElementSet size，删除 SEND 及其类型、发送参数，保留原本独立的接收处置参数。新增扩展只有一个。

~~~protobuf
message ValueRange {
  uint64 min = 1;
  uint64 max = 2;
}
message ElementSet {
  repeated uint64 single_value = 1;
  repeated ValueRange range = 2;
}
message ComponentConstraint {
  string name = 1;
  repeated string present = 2;
  repeated string absent = 3;
  ElementSet size = 4;
  ElementSet value = 5;
  repeated ComponentConstraint with_components = 6;
  repeated ComponentConstraint union = 7;
  string containing = 8;
}
extend google.protobuf.FieldOptions {
  ComponentConstraint CONSTRAINT = 53301;
}
~~~

## 2. 两个局部约束与共享类型的成分组合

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
    subtype: {union: [
      {absent: "mapped_hplmn_sd"},
      {present: ["sd", "mapped_hplmn_sst", "mapped_hplmn_sd"]}
    ]}
  };
  UInt8 sst = 1;
  UInt24 sd = 2 [(O) = {}];
  UInt8 mapped_hplmn_sst = 3 [(O) = {}];
  UInt24 mapped_hplmn_sd = 4 [(O) = {}];
}
~~~

## 3. 完整接口与子类型

这一整段是 contract.proto 的原文。Pdu 的 oneof 是入口集合，字段号不参与 NAS 消息码或 IEI 的计算。Originating 是编译用的约束投影，业务消息不增加字段。对未选中的臂和缺席的可选 IE 不启用该位置的值限制。

~~~protobuf
edition = "2023";
package nas.study;
import "nas.proto";
import "nas_types.proto";
import "nas_options.proto";

service Transfer {
  rpc Encode(Originating) returns (Octets);
  rpc Decode(Octets) returns (Pdu);
}

message Octets { bytes value = 1; }

message Pdu {
  oneof message_value {
    AuthenticationRequest authentication_request = 1;
    AuthenticationResponse authentication_response = 2;
    AuthenticationResult authentication_result = 3;
    AuthenticationFailure authentication_failure = 4;
    AuthenticationReject authentication_reject = 5;
    RegistrationRequest registration_request = 6;
    RegistrationAccept registration_accept = 7;
    RegistrationComplete registration_complete = 8;
    RegistrationReject registration_reject = 9;
    UlNasTransport ul_nas_transport = 10;
    DlNasTransport dl_nas_transport = 11;
    DeregistrationRequestUeOriginating deregistration_request_ue_originating = 12;
    DeregistrationAcceptUeOriginating deregistration_accept_ue_originating = 13;
    DeregistrationRequestUeTerminated deregistration_request_ue_terminated = 14;
    DeregistrationAcceptUeTerminated deregistration_accept_ue_terminated = 15;
    ServiceRequest service_request = 16;
    ServiceAccept service_accept = 17;
    ServiceReject service_reject = 18;
    ConfigurationUpdateCommand configuration_update_command = 19;
    ConfigurationUpdateComplete configuration_update_complete = 20;
    IdentityRequest identity_request = 21;
    IdentityResponse identity_response = 22;
    Notification notification = 23;
    NotificationResponse notification_response = 24;
    SecurityModeCommand security_mode_command = 25;
    SecurityModeComplete security_mode_complete = 26;
    SecurityModeReject security_mode_reject = 27;
    SecurityProtected5gsNasMessage security_protected5gs_nas_message = 28;
    FiveGmmStatus five_gmm_status = 29;
    ControlPlaneServiceRequest control_plane_service_request = 30;
    NetworkSliceSpecificAuthenticationCommand network_slice_specific_authentication_command = 31;
    NetworkSliceSpecificAuthenticationComplete network_slice_specific_authentication_complete = 32;
    NetworkSliceSpecificAuthenticationResult network_slice_specific_authentication_result = 33;
    RelayKeyRequest relay_key_request = 34;
    RelayKeyAccept relay_key_accept = 35;
    RelayKeyReject relay_key_reject = 36;
    RelayAuthenticationRequest relay_authentication_request = 37;
    RelayAuthenticationResponse relay_authentication_response = 38;
    PduSessionModificationRequest pdu_session_modification_request = 39;
    PduSessionEstablishmentRequest pdu_session_establishment_request = 40;
    PduSessionEstablishmentAccept pdu_session_establishment_accept = 41;
    PduSessionEstablishmentReject pdu_session_establishment_reject = 42;
    PduSessionAuthenticationCommand pdu_session_authentication_command = 43;
    PduSessionAuthenticationComplete pdu_session_authentication_complete = 44;
    PduSessionAuthenticationResult pdu_session_authentication_result = 45;
    PduSessionModificationReject pdu_session_modification_reject = 46;
    PduSessionModificationCommand pdu_session_modification_command = 47;
    PduSessionModificationComplete pdu_session_modification_complete = 48;
    PduSessionModificationCommandReject pdu_session_modification_command_reject = 49;
    PduSessionReleaseRequest pdu_session_release_request = 50;
    PduSessionReleaseReject pdu_session_release_reject = 51;
    PduSessionReleaseCommand pdu_session_release_command = 52;
    PduSessionReleaseComplete pdu_session_release_complete = 53;
    FiveGsmStatus five_gsm_status = 54;
    ServiceLevelAuthenticationCommand service_level_authentication_command = 55;
    ServiceLevelAuthenticationComplete service_level_authentication_complete = 56;
    RemoteUeReport remote_ue_report = 57;
    RemoteUeReportResponse remote_ue_report_response = 58;
  }
}

message RequestContent {
  UInt8 code = 1 [(CONSTRAINT) = {value: {single_value: 1}}];
  bytes remainder = 2;
}

message Originating {
  Pdu value = 1 [(CONSTRAINT) = {
    with_components: [
      { name: "registration_request" with_components: [
        { name: "requested_nssai" with_components: {
          name: "snssai_values" size: {range: {min: 1 max: 8}} } },
        { name: "additional_guti" present: "five_g_guti"
          with_components: {name: "type_of_identity" value: {single_value: 2}} }
      ] },
      { name: "registration_accept" with_components: [
        { name: "allowed_nssai" with_components: {
          name: "snssai_values" size: {range: {min: 1 max: 8}} } },
        { name: "five_g_guti" present: "five_g_guti"
          with_components: {name: "type_of_identity" value: {single_value: 2}} },
        { name: "ciphering_key_data" size: {range: {min: 31 max: 2672}}
          with_components: {name: "ciphering_data_sets" size: {range: {max: 16}}} }
      ] },
      { name: "configuration_update_command" with_components: [
        { name: "allowed_nssai" with_components: {
          name: "snssai_values" size: {range: {min: 1 max: 8}} } },
        { name: "five_g_guti" present: "five_g_guti"
          with_components: {name: "type_of_identity" value: {single_value: 2}} }
      ] },
      { name: "service_request" with_components: {
        name: "five_g_s_tmsi" present: "five_g_s_tmsi"
        with_components: {name: "type_of_identity" value: {single_value: 4}} } },
      { name: "registration_complete" with_components: {
        name: "sor_transparent_container" present: "acknowledgement_data"
        with_components: {name: "sor_data_type" value: {single_value: 1}} } },
      { name: "security_mode_complete" with_components: [
        { name: "imeisv" present: "imei_or_imeisv"
          with_components: {name: "type_of_identity" value: {single_value: 5}} },
        { name: "non_imeisv_pei" union: [
          { present: "mac_address"
            with_components: {name: "type_of_identity" value: {single_value: 6}} },
          { present: "eui64"
            with_components: {name: "type_of_identity" value: {single_value: 7}} }
        ] }
      ] },
      { name: "network_slice_specific_authentication_command" with_components: {
        name: "s_nssai" size: {single_value: [1, 4]} absent: ["mapped_hplmn_sst", "mapped_hplmn_sd"] } },
      { name: "network_slice_specific_authentication_complete" with_components: {
        name: "s_nssai" size: {single_value: [1, 4]} absent: ["mapped_hplmn_sst", "mapped_hplmn_sd"] } },
      { name: "network_slice_specific_authentication_result" with_components: {
        name: "s_nssai" size: {single_value: [1, 4]} absent: ["mapped_hplmn_sst", "mapped_hplmn_sd"] } },
      { name: "relay_authentication_request" with_components: {
        name: "eap_message" with_components: {
          name: "value" containing: "nas.study.RequestContent" } } },
      { name: "pdu_session_establishment_request" with_components: {
        name: "suggested_interface_identifier" present: "pdu_address_ipv6"
        absent: "smf_ipv6_link_local_address"
        with_components: [
          {name: "si6lla" value: {single_value: 0}},
          {name: "pdu_session_type_value" value: {single_value: 2}}
        ] } },
      { name: "pdu_session_modification_request" with_components: {
        name: "non_3gpp_delay_budget" size: {range: {min: 5}} } }
    ]
  }];
}
~~~

## 4. 下载和复核

打开 nas-declarative-review 工件。source 目录中的六个文件共同构成可编译副本。bindings 中是已经生成的类与描述符。review/bindings.json 只列出检查器从声明中读取的绑定，不能作为反向输入。review/plain.json 列出五条输入、原始输出和单值替换后的输出，review/definitions.json 保留跳转明细。

使用 protoc 37.1，在 source 中运行以下命令即可重新生成。这一步不需要业务生成器或上一轮脚本。

```sh
mkdir -p ../check
protoc -I. -I"$PROTOBUF_INCLUDE" --include_imports \
  --descriptor_set_out=../check/nas.pb \
  --python_out=../check --pyi_out=../check *.proto
```

PROTOBUF_INCLUDE 指向含 google/protobuf/descriptor.proto 的发行包 include 目录。Protobuf 编译只保留类型和选项，不会自动执行 NAS 值校验。实际读取入口见[检查器](../../experiments/poc/nas-authoring-34/subtype_probe.py)。
