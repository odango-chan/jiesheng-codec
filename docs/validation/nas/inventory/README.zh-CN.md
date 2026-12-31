# NAS Codec 形式化验证中间盘点表

来源为 `NAS_Codec_形式化验证中间盘点表_v1.11.xlsx`，2026-12-28。54 个工作表按原编号 00–53 排列，保留 6,508 个非空单元格和原证据链接。省略纯空行、格式及合并样式。表 14、15 按原有小节分表。表 32 的旧页签名和标题保留原值。

**阅读顺序**　先看[七种格式与转换](../nas-framing.zh-CN.md)，再按[消息清单](../../../engineering/archive/nas-workbook/08.md)定位[669 条字段外框](framing.md)。[Google Docs 原表与复算](docs.md)补充格式、消息分布和注册请求底稿。这三份是配套资料，未计入下列工作表。

| 关注点 | 原表及使用边界 |
|---|---|
| 字段与格式 | [06](../../../engineering/archive/nas-workbook/06.md)、[10](../../../engineering/archive/nas-workbook/10.md)、[11](../../../engineering/archive/nas-workbook/11.md)、[12](../../../engineering/archive/nas-workbook/12.md)、[13](../../../engineering/archive/nas-workbook/13.md)、[14](../../../engineering/archive/nas-workbook/14.md)。先核对外框，再核对位域与出现条件。 |
| 证明编号 | [15](../../../engineering/archive/nas-workbook/15.md) 的 T1 是 Encode Soundness，[30](../../../engineering/archive/nas-workbook/30.md) 的 T1 是 WF soundness。引用时带表号和命题名。下游按 [30](../../../engineering/archive/nas-workbook/30.md) 与 [31](../../../engineering/archive/nas-workbook/31.md) 阅读，旧编号保留作历史定位。 |
| 描述与实现 | [33](../../../engineering/archive/nas-workbook/33.md) 至 [37](../../../engineering/archive/nas-workbook/37.md) 是 Go 对照。各表使用的提交不同。见 [53](../../../engineering/archive/nas-workbook/53.md) 对测试所用 Descriptor 的核查。 |
| Placement | 先看 [44](../../../engineering/archive/nas-workbook/44.md) 的六种操作，再看 [50](../../../engineering/archive/nas-workbook/50.md) 的映射与 [52](../../../engineering/archive/nas-workbook/52.md) 的修订建议。旧提议与后续裁决分别保留。 |

各表中的“当前”、测试状态及待办均指原表记录时点。未重跑历史 CI 或 Lean。空模板、候选反例和源码可达路径不能计为证明。

## 工作表索引

| 原表 | 主题 | 非空行（含表头） | 非空单元格 |
| --- | --- | --- | --- |
| [00](../../../engineering/archive/nas-workbook/00.md) | 总览 | 14 | 54 |
| [01](../../../engineering/archive/nas-workbook/01.md) | 定理模块统计 | 9 | 27 |
| [02](../../../engineering/archive/nas-workbook/02.md) | 定理接入状态 | 4 | 12 |
| [03](../../../engineering/archive/nas-workbook/03.md) | 条件规则统计 | 4 | 20 |
| [04](../../../engineering/archive/nas-workbook/04.md) | 证明缺口与任务 | 11 | 55 |
| [05](../../../engineering/archive/nas-workbook/05.md) | 消息字段核对模板 | 1 | 20 |
| [06](../../../engineering/archive/nas-workbook/06.md) | 外层格式与委托边界 | 5 | 30 |
| [07](../../../engineering/archive/nas-workbook/07.md) | 来源与口径 | 8 | 32 |
| [08](../../../engineering/archive/nas-workbook/08.md) | NAS消息清单 | 59 | 767 |
| [09](../../../engineering/archive/nas-workbook/09.md) | 盘点口径 | 14 | 28 |
| [10](../../../engineering/archive/nas-workbook/10.md) | RegistrationRequest核对 | 55 | 405 |
| [11](../../../engineering/archive/nas-workbook/11.md) | PDU建立请求核对 | 28 | 191 |
| [12](../../../engineering/archive/nas-workbook/12.md) | 嵌套IE编码核对 | 10 | 50 |
| [13](../../../engineering/archive/nas-workbook/13.md) | 问题与待办 | 5 | 30 |
| [14](../../../engineering/archive/nas-workbook/14.md) | 条件规则审查 | 31 | 155 |
| [15](../../../engineering/archive/nas-workbook/15.md) | 证明方案矩阵 | 28 | 148 |
| [16](../../../engineering/archive/nas-workbook/16.md) | 合同枚举字典 | 28 | 134 |
| [17](../../../engineering/archive/nas-workbook/17.md) | 合同消息结构字典 | 33 | 165 |
| [18](../../../engineering/archive/nas-workbook/18.md) | P1语义约束清单 | 21 | 84 |
| [19](../../../engineering/archive/nas-workbook/19.md) | Go执行能力交叉表 | 17 | 85 |
| [20](../../../engineering/archive/nas-workbook/20.md) | P1逐字段合同字典 | 116 | 1044 |
| [21](../../../engineering/archive/nas-workbook/21.md) | P1组合与验证缺口 | 43 | 129 |
| [22](../../../engineering/archive/nas-workbook/22.md) | P1.3消息与IE元数据 | 80 | 720 |
| [23](../../../engineering/archive/nas-workbook/23.md) | P1.3规则与辅助结构 | 16 | 48 |
| [24](../../../engineering/archive/nas-workbook/24.md) | P1.4消费者审计 | 20 | 140 |
| [25](../../../engineering/archive/nas-workbook/25.md) | P1.4枚举执行矩阵 | 9 | 54 |
| [26](../../../engineering/archive/nas-workbook/26.md) | P1.4组合约束 | 9 | 54 |
| [27](../../../engineering/archive/nas-workbook/27.md) | P1.5完整枚举清单 | 26 | 156 |
| [28](../../../engineering/archive/nas-workbook/28.md) | P1.5Proto3存在性 | 11 | 65 |
| [29](../../../engineering/archive/nas-workbook/29.md) | 证明范围重构 | 13 | 52 |
| [30](../../../engineering/archive/nas-workbook/30.md) | 通用定理与实例化 | 13 | 78 |
| [31](../../../engineering/archive/nas-workbook/31.md) | Lean定理映射T0-T8 | 17 | 119 |
| [32](../../../engineering/archive/nas-workbook/32.md) | 更新说明_v1.2 | 34 | 68 |
| [33](../../../engineering/archive/nas-workbook/33.md) | 构造子三方映射 | 11 | 77 |
| [34](../../../engineering/archive/nas-workbook/34.md) | NAS代表切片 | 7 | 56 |
| [35](../../../engineering/archive/nas-workbook/35.md) | Runtime代码证据 | 17 | 102 |
| [36](../../../engineering/archive/nas-workbook/36.md) | 基线与未决 | 9 | 45 |
| [37](../../../engineering/archive/nas-workbook/37.md) | 下一轮证明任务 | 9 | 54 |
| [38](../../../engineering/archive/nas-workbook/38.md) | RegistrationRequest-T3512证据链 | 15 | 75 |
| [39](../../../engineering/archive/nas-workbook/39.md) | QoSRule边界轨迹 | 7 | 42 |
| [40](../../../engineering/archive/nas-workbook/40.md) | 无列表Placement反例 | 8 | 40 |
| [41](../../../engineering/archive/nas-workbook/41.md) | AnchorComplete合同 | 11 | 44 |
| [42](../../../engineering/archive/nas-workbook/42.md) | 本轮裁决 | 7 | 28 |
| [43](../../../engineering/archive/nas-workbook/43.md) | QoSRule最小反例向量 | 14 | 70 |
| [44](../../../engineering/archive/nas-workbook/44.md) | 六种操作合同 | 7 | 91 |
| [45](../../../engineering/archive/nas-workbook/45.md) | CountCase下界缺口 | 10 | 60 |
| [46](../../../engineering/archive/nas-workbook/46.md) | Anchor边界方案比较 | 9 | 63 |
| [47](../../../engineering/archive/nas-workbook/47.md) | Anchor证明义务 | 11 | 66 |
| [48](../../../engineering/archive/nas-workbook/48.md) | Anchor最小测试矩阵 | 16 | 80 |
| [49](../../../engineering/archive/nas-workbook/49.md) | 方案选择与映射 | 8 | 48 |
| [50](../../../engineering/archive/nas-workbook/50.md) | Placement全量映射 | 11 | 99 |
| [51](../../../engineering/archive/nas-workbook/51.md) | Placement结论与待测 | 19 | 57 |
| [52](../../../engineering/archive/nas-workbook/52.md) | QoS最小修复方案 | 11 | 44 |
| [53](../../../engineering/archive/nas-workbook/53.md) | CI与Descriptor基线核对 | 12 | 48 |


源工作簿 SHA-256 为 `4830bf4c2c082f7424fcc50f1b8046f43fd2958b6672d5b7631e3e66f368a6c2`。
