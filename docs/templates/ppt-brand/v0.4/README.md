# 结绳技术汇报设计规范 v0.4

[源码](author.cjs) · [文档版 v1.5](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/pdf/guide.pdf)

## 封面与标题

封面和页眉采用同一个双色结绳图形。折带的中心线、线宽与斜切角度来自文档版 [lockup.pdf](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/brand-assets/lockup.pdf)。原图在交叉处用了透明蒙版，本稿用五段可编辑矢量轮廓留出穿插间隙。页眉缩小后略微加宽间隙。Jiesheng-Knot.svg 仅含绳结，不含文字。cover.tex 可单独编译封面。

封面题名 32 磅，目录和内容页标题 24 磅，分区标题 13 磅。第 7 页用两种切分解释 4 字节输入。第 13 页是全稿唯一一张明细表，供按输入长度定位、核算和比较多列数据。其余各页在图上标明条件、数值与单位。

## 怎么开始

只想看效果时，打开 Jiesheng-Guide-v0.4.pdf，先看第 5 页的色谱、第 11 页的流程和第 13 页的完整技术汇报。每页提纲、时间分配和对应的文档源文件在 speaker-notes-v0.4.md 中。项目源码与渲染函数见 author.cjs 和 paint.mjs。为便于复用，表格为原生表格，文字、路径和箭头分别保留。移动节点时需要同时调整连线。两版之间没有自动回写。

要写自己的第一张 LaTeX 幻灯片，可复制 example.tex 与 ppt-templates、ppt-schemes 两个目录，在同级目录执行以下命令。example.pdf 为编译结果。两个模板目录也用于编译完整手册。

```sh
xelatex -no-shell-escape -halt-on-error example.tex
```

## 单页的内容量

每页提出一个可回答的评审问题，用一组主证据说明判断，再改变一个条件并说明结论边界。按材料决定横向通栏或双栏。图、表、公式、代码可以组合，不要求每页都用全。标题和摘要给出问题与判断，读者应能从同页找到分母、输入或关键前提。

| 讲解时长 | 以第 13 页为例 |
| --- | --- |
| 5 分钟 | 1 分钟说明样本与执行次数，2 分钟复算长度 4 的一行，1 分钟演示失败回滚，1 分钟说清范围。 |
| 6 分钟 | 按备注讲解。多 1 分钟对比两种偏移下的区间和游标。 |
| 10 分钟 | 加 2 分钟手算独立切分，1 分钟推演错误地借用后缀，1 分钟讨论哪些判断还需要一般性证明。 |

若同一张需要讲两个互相独立的问题，按问题分两页。正文 10.5 磅，密集正文和表格 10 磅，复杂图中文字可到 8 磅。全页为纯白，20 色的定义和角色在 theme.json 中。Jiesheng.xml 是 Office 的配色方案文件，包含 12 个主题槽位，其余专用色见第 5 页。contrast.csv 给出 400 种前景与背景的对比度。

## 修改整册

使用一致版本的 TeX Live、XeLaTeX 和 ppt-slides。本稿使用 ppt-slides 0.8.4，模板采用 Microsoft YaHei 和 Consolas，缺少字体时将使用替代字体，请重新核对字宽。生成环境的 TeX Live 正在跨版本更新，编译时用临时搜索路径选择匹配的 expl3、l3backend 和 nameref，未改动系统安装。完整且版本匹配的环境不需要本机路径。

直接编译 Jiesheng-Guide-v0.4.tex 两次即可更新 PDF 和书签。若要由内容源重新生成，可使用 Node.js 和 Python 3.10 或以上版本，在解压目录依次执行下列命令。

```sh
node author.cjs
python build.py
python extract.py
python check_model.py
python verify.py
```

- author.cjs 是整册内容和坐标源。它生成 pages.json。纸面单位为 1/72 英寸，LaTeX 用 bp，PowerPoint 用 pt。
- build.py 读取 pages.json 和 theme.json，生成 TeX、PDF、备注、主题颜色和对比度表。仅生成源文件时可用 python build.py --tex-only。请在 author.cjs 里保留长期修改，重新生成会覆盖手改的中间文件。改色时同步修改 ppt-schemes/ppt-jiesheng.tex。
- paint.mjs 是可项目源码与渲染函数见 author.cjs 和 paint.mjs。参数为演示对象、页面数组、零基起始页号、主题（最后一个参数留空即可），依赖支持相应演示对象的编辑环境。单独运行此文件不会生成 PPTX。脚本会重绘指定页面，已有手工改动应先保留副本。
- check_model.py 取自文档版 v1.5。verify.py 复算各长度的计数，检查 14 页样稿和预定时间。有 pdfplumber 时还会检查 PDF 尺寸和字号。字符边界提示仅供目检，包括中文引号和拉丁字母字距。
- NAS 消息用于示范协议排版。简化 TLV 枚举仅检查示例模型，不代表生产代码、NAS 全协议或无限输入域。

## 文档版与演示版

| 文档版 | 演示版 |
| --- | --- |
| 第 1–4 节的版心、字体、间距、表格 | 第 3、4、7 页，保留约 40 字的可读行长，改为宽屏画布。 |
| 第 5–8 节的颜色、对比度、状态 | 第 5、6 页，复用色值、视觉角色和灰度辨识原则。 |
| 第 9–12 节的字段、协议和清单 | 第 8、9 页，用同一字节偏移对照整字节和半字节。 |
| 第 13–16 节的形式化与检查 | 第 10、13 页，区分证明义务、局部引理与有限枚举。 |
| 第 17–25 节的技术图 | 第 11、12 页，按评审问题选图。 |

extract.py 可由整册的 TeX 文件提取 cover.tex 和 example.tex，重新提取将覆盖这两个文件。

第 14 页汇总演示版交付检查。宽屏边距、演示字号和试讲时间是 v0.4 的建议值。
