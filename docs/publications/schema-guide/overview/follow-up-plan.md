# 后续完整 PPT 规划

本版只交付一张 16:9 中文技术总览，不扩展成完整演示文稿。后续完整 PPT 必须从本篇同一出版基线出发，并单独评审；不能把这份规划当作已制作内容。

## 计划范围

- 受众：熟悉 3GPP NAS 消息表、第一次写结绳 Schema 的协议工程师。
- 主轴：Authentication Request 从规范表到 24 字节报文；ABBA 的 LV/TLV；QoS Rules 的组合；Presence 专题。
- 主张边界：Language V1 冻结合同、#7/#39 限定验收、#54 隔离验证、生产 Runtime 未验收四个层次始终分开。
- 本版状态：**只交付第 1 页总览**；下列 2–14 页是后续计划，尚未制作。

## 后续页面结构

| 页 | 建议标题 | 核心内容 | 证据 / 限制 |
|---|---|---|---|
| 2 | 先把表读成字段 | Authentication Request 的 M/C/O、格式、IEI、方向；字段号 ≠ IEI | TS 24.501 V19.6.2；当前 Schema；合同事实 |
| 3 | 一个入口，如何装下闭包 | PROFILE、ROOT、RESTRICTED、12 个本地文件闭包、一次描述符生成 | 当前 examples/NAS；不混 NEWNAS |
| 4 | 值、约束、表示、出现位置 | 标量、枚举、BitN、字节串；字段号/声明顺序/线上位置分开 | Language V1 type-system / language-design |
| 5 | SEQUENCE、CHOICE、SEQUENCE OF | 顺序位置、真实 oneof + 选择器、列表的停车与边界 | 身份 oneof、NSSAI 列表、QoS 列表 |
| 6 | 同一个 ABBA，三个外框 | LV vs TLV；RAND TV vs AUTN TLV vs EAP TLV-E；L 只数值体 | 第 3 章；ABBA 三个使用位置 |
| 7 | QoS Rules：谁拥有最后一个字节？ | 六种操作、计数、规则长度、包过滤长度、尾部、父边界 | 第 4 章；受限未知组件；65536 冲突保留 |
| 8 | 没写，和写了 0 一样吗？ | 三个问题；M/C/O、Presence、调用义务三张表 | 第 5 章；不把 691 当必填数 |
| 9 | 691 与 406：最终审计分类 | 638+53；198+98+7+103；11 Checked 派生；旧 638/459 过时 | #54 最终候选与 \#39；仅隔离验证 |
| 10 | 生成 Python 类能证明什么？ | 赋值、HasField、WhichOneof、ClearField、PB 往返；PB ≠ NAS | 第 7 章；不声称产品 IDE / Runtime |
| 11 | 错误归谁？ | protoc / Load / Encode / Decode / Unsupported / Delegate / Procedure | 第 6 章；首错、回滚、预算、无 Context |
| 12 | 从一次消息到一次交付 | 十二步作者清单、主例完成表、来源与证据对照 | 第 8 章 + 附录 B / C |
| 13 | 扩展边界：NAS 之后是什么？ | PFCP #8 有限复用，#47 完整接入；NGAP #46 可行性，#48 完整接入 | 只说明边界，不给 PFCP/NGAP Schema |
| 14 | 收束：已经证明与尚未证明 | 已接受的限定范围、生成类实测、合同推演、生产 Runtime 留白 | 与本书 README、Draft PR 状态一致 |

## 制作与验收约束

1. 先锁定同一基线：Language V1 `32435381`、#7/#39 `a3561bf5`、当前 Schema `7a735ab`、#54 `d81f0d28`。
2. 每页只讲一个判断，图表数据与本书共享；不得为了“好看”删掉未验收、受限范围或合同推演的标签。
3. 代码、长度、字节和统计从本书与固定 Schema 核对；不沿用已过时的 638/459。
4. 白底、高信息密度、黑白可辨；形状、文字和简单线条保持可编辑，另导出矢量 PDF。
5. 每页配讲者备注，时长控制在 5–8 分钟；英文术语按 `terminology-map.md` 对应。
6. 完整 PPT 另开评审；本版不制造未制作的页，也不把一页总览宣称为完整演示文稿。
