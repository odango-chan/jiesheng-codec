# #68 · 使用点上的两种 SIZE 试验

[审计和裁决](bounds-review.md) · [上轮输入](nas-receive-example.md)

五份完整文件由 Actions 在隔离目录编译。以下是相对上轮的全部业务字段改动，按原所属消息和字段原位替换。每个版本仅有一份正式字段形状。试验不向正式作者稿增加选项。

## A · 保持原有普通长度域

把既有 SequenceOf 定义从 Constraint 移到选项文件顶层，在 Occurrence 复用。保留旧编号 44、47 不再分配。原有 CONSTRAINT.sequence_of 约束完整值。M/C/O 内的 sequence_of 约束该编码位置承载的有界序列。位置选择本身有信息量，见审计中的反例。Requested 原样使用完整值约束。

~~~protobuf
message RegistrationAccept {
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV size: {range: {max: 72}} sequence_of: {size: {range: {min: 1 max: 8}}}}];
  CipheringKeyData ciphering_key_data = 39 [(O) = {iei: 0x74 format: TLV_E size: {range: {min: 31 max: 2672}} sequence_of: {size: {range: {max: 16}}}}];
}

message ConfigurationUpdateCommand {
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV size: {range: {max: 72}} sequence_of: {size: {range: {min: 1 max: 8}}}}];
}

message SecurityProtected5gsNasMessage {
  Octets4 message_authentication_code = 4 [(M) = {format: V wire_role: HEADER}];
}

message RelayKeyRequest {
  RelayKeyRequestParameters relay_key_request_parameters = 6 [(M) = {format: LV}];
}
~~~

## B · 进一步合并上限的反例试验

在 A 上另做以下替换。将公共 EAP 的 V 上限改为 1500，去掉冗余的 21 个位置上限。另去掉 3 个 NSSAI 和 3 个 S-NSSAI 的普通上限用于反证。后六个变动只能由合法构造推出，不能推定一般接收等价。

~~~protobuf
message EapMessage {
  option (IE) = { name: "EAP message" clause: "9.11.2.2" table: "9.11.2.2.1" size: {range: {min: 4 max: 1500}} };
  bytes value = 1;
}
~~~

~~~protobuf
message AuthenticationRequest {
  EapMessage eap_message = 10 [(O) = {iei: 0x78 format: TLV_E}];
}

message AuthenticationResponse {
  EapMessage eap_message = 6 [(O) = {iei: 0x78 format: TLV_E}];
}

message AuthenticationResult {
  EapMessage eap_message = 7 [(M) = {format: LV_E}];
}

message AuthenticationReject {
  EapMessage eap_message = 5 [(O) = {iei: 0x78 format: TLV_E}];
}

message RegistrationRequest {
  Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}}}];
}

message RegistrationAccept {
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {min: 1 max: 8}}}}];
  EapMessage eap_message = 26 [(O) = {iei: 0x78 format: TLV_E}];
}

message RegistrationReject {
  EapMessage eap_message = 8 [(O) = {iei: 0x78 format: TLV_E}];
}

message ServiceAccept {
  EapMessage eap_message = 8 [(O) = {iei: 0x78 format: TLV_E}];
}

message ServiceReject {
  EapMessage eap_message = 8 [(O) = {iei: 0x78 format: TLV_E}];
}

message ConfigurationUpdateCommand {
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {min: 1 max: 8}}}}];
}

message SecurityModeCommand {
  EapMessage eap_message = 12 [(O) = {iei: 0x78 format: TLV_E}];
}

message NetworkSliceSpecificAuthenticationCommand {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
  EapMessage eap_message = 6 [(M) = {format: LV_E}];
}

message NetworkSliceSpecificAuthenticationComplete {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
  EapMessage eap_message = 6 [(M) = {format: LV_E}];
}

message NetworkSliceSpecificAuthenticationResult {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
  EapMessage eap_message = 6 [(M) = {format: LV_E}];
}

message RelayKeyAccept {
  EapMessage eap_message = 7 [(O) = {iei: 0x78 format: TLV_E}];
}

message RelayKeyReject {
  EapMessage eap_message = 6 [(O) = {iei: 0x78 format: TLV_E}];
}

message RelayAuthenticationResponse {
  EapMessage eap_message = 6 [(M) = {format: LV_E}];
}

message PduSessionEstablishmentAccept {
  EapMessage eap_message = 15 [(O) = {iei: 0x78 format: TLV_E}];
}

message PduSessionEstablishmentReject {
  EapMessage eap_message = 8 [(O) = {iei: 0x78 format: TLV_E}];
}

message PduSessionAuthenticationCommand {
  EapMessage eap_message = 5 [(M) = {format: LV_E}];
}

message PduSessionAuthenticationComplete {
  EapMessage eap_message = 5 [(M) = {format: LV_E}];
}

message PduSessionAuthenticationResult {
  EapMessage eap_message = 5 [(O) = {iei: 0x78 format: TLV_E}];
}

message PduSessionReleaseCommand {
  EapMessage eap_message = 7 [(O) = {iei: 0x78 format: TLV_E}];
}
~~~

## 长度分离样本

下列 EAP Request 头含 Code、Identifier、Length 和 Type。按内部 Length 补零，构成 1501 字节的 V。仅检查外框以及现有内容谓词，不检验该方法的完整过程。

~~~text
01 07 05 dd 01
~~~

## C · 其他有相同正文的列表

在 A 上再对三个 Configured/Pending 位置、三个 LADN 位置做扩展试验。以下上限来自正文，不能靠扫描到重复类型自动加上。与 A 的等价性结论分开。

~~~protobuf
message RegistrationRequest {
  LadnIndication ladn_indication = 23 [(O) = {iei: 0x74 format: TLV_E sequence_of: {size: {range: {min: 0 max: 8}}}}];
}

message RegistrationAccept {
  Nssai configured_nssai = 11 [(O) = {iei: 0x31 format: TLV sequence_of: {size: {range: {min: 1 max: 16}}}}];
  LadnInformation ladn_information = 16 [(O) = {iei: 0x79 format: TLV_E size: {range: {min: 10}} sequence_of: {size: {range: {min: 1 max: 8}}}}];
  Nssai pending_nssai = 38 [(O) = {iei: 0x39 format: TLV sequence_of: {size: {range: {min: 1 max: 16}}}}];
}

message ConfigurationUpdateCommand {
  LadnInformation ladn_information = 15 [(O) = {iei: 0x79 format: TLV_E sequence_of: {size: {range: {min: 0 max: 8}}}}];
  Nssai configured_nssai = 18 [(O) = {iei: 0x31 format: TLV sequence_of: {size: {range: {min: 1 max: 16}}}}];
}
~~~

额外样本为一段和两段 LV。字母按项目序号替换，作为不同的 DNN。按结构匹配段数。内层仅测长度和父界，未验证 DNN、TAI 和去重过程。

~~~hex
02 01 61
02 01 61 07 00 00 f1 10 00 00 01
~~~
