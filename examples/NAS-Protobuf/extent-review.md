# 从项数和单项布局得到长度

[上轮 49 处端点](bounds-review.md) · [试验基线 C](bounds-example.md)

## 隔离编译输入

各段为相对上一级的替换。局部消息列出需替换的行，未列出的字段保留声明顺序。每版单独生成五份完整 PB、描述符、Python 类和存根。字段标签只用于装配审计样本，新推导不读取字段路径、消息名、IEI 或协议数字来选择规则。

### D　只去掉三处 72

~~~protobuf
message RegistrationRequest {
  Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV}, (CONSTRAINT) = {sequence_of: {size: {range: {min: 1 max: 8}}}}];
}

message RegistrationAccept {
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {min: 1 max: 8}}}}];
}

message ConfigurationUpdateCommand {
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {min: 1 max: 8}}}}];
}
~~~

### E　再去掉三个 4 和单项公共区间

~~~protobuf
message NetworkSliceSpecificAuthenticationCommand {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}

message NetworkSliceSpecificAuthenticationComplete {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}

message NetworkSliceSpecificAuthenticationResult {
  Snssai s_nssai = 5 [(M) = {format: LV}, (CONSTRAINT) = {with_components: {absent: {slice: {mapped_hplmn_sst: {} mapped_hplmn_sd: {}}}}}];
}
~~~

~~~protobuf
message Snssai {
  option (IE) = {
    name: "S-NSSAI" clause: "9.11.2.8" table: "9.11.2.8.1"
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

### F　将公共列表的基数放在 repeated 字段

~~~protobuf
message Nssai {
  option (IE) = { name: "NSSAI" clause: "9.11.3.37" table: "9.11.3.37.1" };
  repeated SnssaiValue snssai_values = 1 [(CONSTRAINT) = {size: {range: {min: 1 max: 16}}}];
}
~~~

~~~protobuf
message RegistrationRequest {
  Nssai requested_nssai = 11 [(O) = {iei: 0x2F format: TLV}, (CONSTRAINT) = {sequence_of: {size: {range: {max: 8}}}}];
}

message RegistrationAccept {
  Nssai configured_nssai = 11 [(O) = {iei: 0x31 format: TLV}];
  Nssai pending_nssai = 38 [(O) = {iei: 0x39 format: TLV}];
  Nssai allowed_nssai = 9 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {max: 8}}}}];
}

message ConfigurationUpdateCommand {
  Nssai configured_nssai = 18 [(O) = {iei: 0x31 format: TLV}];
  Nssai allowed_nssai = 8 [(O) = {iei: 0x15 format: TLV sequence_of: {size: {range: {max: 8}}}}];
}
~~~
