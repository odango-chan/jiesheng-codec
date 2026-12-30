# 结绳 NAS Codec 技术评审样页 v0.6

[源码](author.cjs) · [审计快照 efc20ba](https://github.com/odango-chan/jiesheng-codec/tree/efc20baedeb824571269781e7a7a58244f35540c) · [基础版式 v0.5](../v0.5/README.md)

本册选取六个实际评审问题，不设封面或目录。各页的讲者备注、版式、文件出处和前提见 speaker-notes-v0.6.md。时间分配按每页约 8 分钟设计，未经现场计时。

## 1　同一条 QoS 规则，先删后改会拒绝，先改后删会提交

D 状态与时间 + H 并行验证。先比较原始字节，再比较同一初始状态下的暂存结果。

[nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md) · [q-r-procedure.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/q-r-procedure.csv) · [semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/semantic-contracts.zh-CN.md) · [formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

## 2　计数矛盾先于尾部错误，恢复位置也不是首错位置

A 多层对齐 + E 故障复盘。按原始字节、位域、读取次序和资源失败四层展开。

[p-q-adjudication.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/p-q-adjudication.csv) · [nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md) · [semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/semantic-contracts.zh-CN.md) · [formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

## 3　ePCO 首单元可以局部忽略，后继仍能改变结果

A 多层对齐 + G 组合拆解。上下行共用颜色语义，局部处置与最终投影分开阅读。

[p-q-adjudication.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/p-q-adjudication.csv) · [nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md) · [semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/semantic-contracts.zh-CN.md)

## 4　Relay Key Request 的两种长度解释在 37 例上报错不同

B 同源分支 + E 故障复盘。上面切换解释，下面放大内层边界，右侧核算诊断分组。

[nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md) · [r-s-relay.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/r-s-relay.csv) · [encoding-rules.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/encoding-rules.zh-CN.md) · [compilation-design.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/compilation-design.zh-CN.md) · [formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

## 5　两个子项各需 4 字节，父级峰值为什么是 7？

C 连续快照 + D 时间轴。以每个仍存活的字节为一个方格，在第二次调用前核对哪些归属尚未释放。

[semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/semantic-contracts.zh-CN.md) · [nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md) · [formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

## 6　427 个 IE 使用位置中，哪些长度限制可以继承？

I 数据复核 + B 同源分支。先把端点、使用位置和 IE 类型三个统计单位拆开，下面用三个字段做交叉核对。

[nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md) · [s-t-endpoints.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/s-t-endpoints.csv) · [type-system.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/type-system.zh-CN.md) · [encoding-rules.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/encoding-rules.zh-CN.md) · [compilation-design.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/compilation-design.zh-CN.md) · [formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

## 证据范围

依据 audit/nas-pb-defaults-20261229 的固定快照。协议条款编号与过程处置取自仓库的 Q、R、S 审计结论。第 4 页的 LV-E 仍是候选。第 5 页以逻辑预算示例说明存活峰值。第 6 页直接统计 T 实验的候选端点表。未新运行 CI 或重放 Go 实现，未实施 Rust 设计，也未把待证义务视为形式化证明。

evidence.json 保存了两条顺序对照报文、部分过程裁决、300 行非法计数及 32 行 ePCO 摘要、37 行 Relay 记录和 54 行端点记录。records 的字段依次为 id、wire、action、code、bit、evidence_end、resume、secondary、tx_first、view。relay 和 endpoints 按原 CSV 的列序保存。

## 编辑和生成

每页可独立使用。将所选的 01 至 06 单页 tex 文件与 ppt-templates、ppt-schemes 同置于一个目录，用 XeLaTeX 编译即可。PDF 使用 ppt-slides。演示版可由上方链接导出 PPTX。第 6 页在演示稿中是可编辑柱状图。图形和连线相互独立，移动节点时需同步调整箭头。

svg 目录的六张矢量页直接从共用的 pages.json 导出，保留 SVG 文本和路径。字体建议微软雅黑，替代字体可能改变字宽。Office 对 SVG 文字的拆分行为未经实测，直接改文案建议使用可编辑演示稿。

完整构建需要 Node.js、Python 3 与版本匹配的 TeX Live。制作环境为兼容本机不同版本的包，临时指定了匹配的 expl3、l3backend、nameref 搜索路径，没有修改系统安装。

```sh
node author.cjs
python build.py
python extract.py
python export_svg.py
python verify.py
```

author.cjs 生成共用场景，build.py 生成整册 PDF 和备注，extract.py 提取单页源文件。重新生成将覆盖手工修改的中间文件。paint.mjs 依赖可用的演示对象，单独执行不会输出 PPTX。verify.py 复核原始片段、端点分类及统计分组。安装 pdfplumber 后还会检查成品页面尺寸及字号。
