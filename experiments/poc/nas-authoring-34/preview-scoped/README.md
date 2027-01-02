# NAS 完整预览 · scoped

[58 个消息](nas.proto) · [178 个 IE 和全部辅助类型](nas_ies.proto) · [基本类型](nas_types.proto) · [协议枚举](nas_numbers.proto) · [NAS 选项](nas_options.proto) · [已有公共选项](core/options.proto)

这是 [Draft PR #68](https://github.com/odango-chan/jiesheng-codec/pull/68) 内独立可编译的 Editions 2023 评审稿。打开这六个文件就能查看完整候选。保留字段号空位，旧包装消失后，Python 访问路径和 PB 消息可能不兼容。正式 Schema、Language V1 和运行时未切换。

## 建议从这几处读起

| 位置 | 看什么 |
|---|---|
| [AuthenticationRequest](nas.proto#L10) | 消息头、必选字段、带 IEI 的可选字段 |
| [Nssai](nas_ies.proto#L1033)、[Snssai](nas_ies.proto#L118) | 普通列表直接使用 Snssai |
| [NsagEntry](nas_ies.proto#L2219)、[UnmappedSnssai](nas_ies.proto#L1129) | 同一个 repeated 字段分别声明逐项 LV 与整表字节长度 |
| [OperatorDefinedSnssaiCriteria](nas_ies.proto#L1121) | 元素 LV 相同，外层改数物理项 |
| [PacketFilter](nas_ies.proto#L2985) | 前面的方向和编号不计入组件列表长度 |
| [PayloadContainerEntry](nas_ies.proto#L1175) | 四位计数与列表之间有四位类型码，不能把计数移到列表头 |
| [QosRule](nas_ies.proto#L2903)、[ServiceLevelAaParameter](nas_ies.proto#L3262) | 复合后缀与带标签的选择臂 |

```protobuf
message NsagEntry {
  reserved 1;
  UInt8 nsag_identifier = 2;
  repeated UnmappedSnssai snssai_list = 3 [
    (M) = {format: LV},
    (codec.FRAME) = {PREFIX_BITS: 8},
    (codec.SEQUENCE_OF) = {END: true}
  ];
  UInt8 nsag_priority = 4;
  FiveGsTrackingAreaIdentityList tai_list = 5 [(O) = {format: LV}];
}

message OperatorDefinedSnssaiCriteria {
  reserved 1;
  repeated UnmappedSnssai snssai_pairs = 2 [
    (M) = {format: LV},
    (codec.SEQUENCE_OF) = {COUNT: {PREFIX_BITS: 8} SIZE: {RANGE: {MIN: 1}}}
  ];
}
```

逐项格式沿用[前轮候选](../../../../examples/NAS-Protobuf/list-scope.md)。FRAME 放在整个列表外，SEQUENCE_OF 选择按区域末尾或项数停止。两个选项直接复用[原有定义](../../../../examples/NAS/core/options.proto)。前者的 PREFIX_BITS 表示长度字段宽度，默认按字节量 V，后者 COUNT 的 PREFIX_BITS 表示项数所占位宽。SIZE 约束值域，并不额外发出前缀。

以两项 `01` 和 `02 00 00 00` 为例。项级编码是 `01 01 04 02 00 00 00`。NSAG 在前面加 `07`，计入两个项级 L。运营商条件在前面加 `02`，表示两项。

## 独立编译

使用仓库固定的 protoc 37.1，在本目录运行。环境变量 PROTO_INCLUDE 指向含 google/protobuf/descriptor.proto 的目录。

```sh
mkdir -p generated
protoc -I. -I"$PROTO_INCLUDE" --include_imports \
  --descriptor_set_out=generated/nas.pb \
  --python_out=generated --pyi_out=generated \
  core/options.proto nas.proto nas_ies.proto nas_numbers.proto nas_options.proto nas_types.proto
```

Actions 对照独立编译得到的完整描述符。供阅读的源码作了换行整理。前缀旁的历史范围注释不可替代可执行约束。这里仍保留 14 个独立长度位置和 6 个独立计数位置。更激进的 compact 仅作为工件对照，它把条件容器展开为列表，重复字段本身不能区分缺席和显式空表。

本页只展示当前 PB 评审稿。历史 [NAS.asn](https://github.com/odango-chan/jiesheng-codec/blob/9c88e12fc0399483fcb2d1b450c3046c1adcf251/examples/NAS-ASN1/NAS.asn) 和[值投影工具](https://github.com/odango-chan/jiesheng-codec/blob/9c88e12fc0399483fcb2d1b450c3046c1adcf251/experiments/poc/nas-authoring-34/native.py) 仍保留在原提交。本轮没有重做 ASN.1 前端。试验覆盖局部边界和生成值，未证明全部 NAS 报文、首错、预算和回滚等价。
