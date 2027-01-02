# #68 · 嵌套 LV 与计数的边界

[完整 F 版](../../experiments/poc/nas-authoring-34/preview-f/README.md) · [前轮分组](boundary-audit.md) · [之前的 SIZE 试验](extent-review.md)

## G · 保持列表层次

F 版推导 V 的可达长度，没有改动生成类中的前缀字段。以下写法把编码格式放在元素内部的单个目标上。外层列表仍使用原来的基数。旧字段号不再分配，snssai 仍用原来的 2。

```protobuf
message SnssaiValue {
  reserved 1;
  Snssai snssai = 2 [(M) = {format: LV}];
}
```

## H · 将多个字段作为一个值

仅作对照。下面两处原来由 SST 和可选 SD 组成，将 L 绑给 SST 会遗漏 SD。改用同一个已有 S-NSSAI 类型，并明确禁止映射成分。这改变了调用路径，旧的字段号全部保留不用。Actions 直接编译以下替换。

~~~protobuf
message OperatorDefinedSnssaiValue {
  reserved 1, 2, 3;
  Snssai value = 4 [
    (M) = {format: LV},
    (CONSTRAINT) = {with_components: {absent: {slice: {
      mapped_hplmn_sst: {} mapped_hplmn_sd: {}
    }}}}
  ];
}

message NsagSnssai {
  reserved 1, 2, 3;
  Snssai value = 4 [
    (M) = {format: LV},
    (CONSTRAINT) = {with_components: {absent: {slice: {
      mapped_hplmn_sst: {} mapped_hplmn_sd: {}
    }}}}
  ];
}
~~~
