# 结绳技术文档排版规范

[English](README.en.md)

## 当前版本 · 1.5

[规范与双语模板](v1.5/README.md) · [图解规范](v1.5/pdf/guide.pdf) · [中文报告](v1.5/pdf/report.pdf) · [English report](v1.5/pdf/report.en.pdf) · [双语对照](v1.5/pdf/compare.pdf)

一级标题编号、二级标题和正文共用版心左界。完整规范含 43 幅图。中英文长文各 28 页，16 节、两篇附录和 28 幅编号插图逐页对应。四处修订的依据和新旧对照见[校阅说明](v1.5/pdf/review-note.pdf)。

新文稿请从 `v1.5/report.tex` 或 `v1.5/report.en.tex` 开始。在本目录运行 `bash build.sh v1.5` 构建全部样稿并校验。以下各节保留旧版参数和命令。

[绘图组件](v1.5/ILLUSTRATIONS.md) · [中文图册](v1.5/pdf/atlas.pdf) · [英文图册](v1.5/pdf/atlas.en.pdf) · [灰度校样](v1.5/pdf/atlas.gray.pdf)

## 历史版本 · 1.4

[v1.4 文档和构建命令](v1.4/README.md)

## 历史版本 · 双语技术报告 1.0

使用 `\usepackage[zh]{jiesheng-spec}` 或 `\usepackage[en]{jiesheng-spec}`。正文从 `\JSmainmatter` 开始。A4 单栏宽 440 TeX pt（154.64 mm），左右各约 27.68 mm，上 23 mm、下 19 mm。页眉线和页脚按正文宽度对齐。

| 参数 | 中文 | 英文 |
|---|---|---|
| 正文 | Noto Sans CJK SC，11/17 pt | Inter，10.5/14.5 pt |
| 段落 | 首行缩进两个汉字，段间 2 pt | 顶格，段间 3 pt，允许行末略有参差 |
| 列表 | 10.5/14.5 pt | 10/14 pt |
| 证明义务表 | 9.25/12 pt | 9/11.8 pt |

- 标题依次为 15/19、12.5/16.5、11.5/15 pt。中文每行容纳 40 个全角字，首行约 38 字。混排与标点压缩会改变实际字数。
- 在正文之前选用 `\JSinlinecontents` 将短目录排入摘要页，或用 `\JScontents` 单独容纳多级长目录。章节用 `\JSspecsection{标识}{标题}` 连续排版，仅为标题和开头几行留空间。段落与列表、表格之间留一个空行，避免后续新段失去缩进。
- 只为需要空间的图、表和代码使用顶层 `JSwide` 环境，两侧各扩约 7.68 mm。插入图片时按环境内的 `\linewidth` 限宽。可跨页代码在其中使用 `JSCode`。跨页长表单独在分组内先用 `\JSwideLT`，列宽和列间距之和取 `\JSwidewidth`。参见 [双语位图、代码与测试向量](wide-body.tex)。
- 旧的 `regular` 选项保留 170 mm 版心与 10.5/15.5 pt 正文供对照。以下 0.8 及更早的入口仍沿用各自的样式。

《形式化模型与证明义务》试排使用 [固定修订的原稿](https://github.com/odango-chan/jiesheng-codec/tree/9b825fa3c61c2a7cc7b39a11663bb8852c2178a5/docs/verification/formal)。中英文各自排印。原稿以该修订为准。前置摘要和导航为编辑所加。第 2、3、12、16 节有版本差异，发布前须对照语义合同核对。试排不更新证明或工程状态。

在本目录运行 `PATH=/usr/bin:$PATH bash build.sh spec source`。下载包中的 `source` 含两份原始 Markdown。使用仓库时，以该提交中 `docs/verification/formal` 的绝对路径代替 `source`。模板分支仅保存适配脚本和编辑摘要。脚本检查原稿版本，生成 `build/specimen/formal.zh-CN.pdf` 、`formal.en.pdf` 和 `wide.pdf`，并为两种语言生成相同内容的 `regular.*.pdf` 对照样张。这是专用于这组原稿的离线转换脚本。换稿需复核源版本、摘要、标题和表格结构。

校验覆盖 16 节、9 项证明义务、页码、页眉横线和页脚边界。正式发布时还应人工检查代码断行、公式、引文目标、原稿日期与状态。不同字体版本可能改变行数与分页。

## 论文与技术报告 0.8

[长报告](report.zh-CN.tex) 与 [短论文](article.zh-CN.tex) 使用同一个样式包。长报告沿用 0.7 的正文。短论文以容器解码的终止性为例。两种版式各有一份独立的英文源文件。

按下方说明安装依赖。运行 `PATH=/usr/bin:$PATH bash build.sh report`，输出在 `build/specimen/`。文件名前缀 `report` 表示长报告，`article` 表示短论文。后缀 `zh-CN` 与 `en` 标识语言。该命令还检查多页目录和正文起始页码。使用 XeLaTeX 编译自己的文档时，建议运行三次以解析目录、书目和交叉引用。

- 用 `\usepackage[zh]{jiesheng-report}` 或 `[en]`。先用 `\JSsetup{短标题}{版本}`，再用 `\JSmetadata{题名}{副题}{署名}{日期}{关键词}`。署名是示例项目名，发布前按实际贡献填写。
- 长报告按顺序调用 `\JSreportcover`、`JSabstract` 环境、可选的 `\JSfrontblock{符号表}`、`\JScontents` 和 `\JSmainmatter`。独立封面不显示页码，前置页用罗马数字，正文从 1 起算。用 `\renewcommand{\JScoverart}{}` 可取消三色线稿。
- 短论文调用 `\JSarticle` 和 `JScompactabstract` 环境，然后直接写正文。关键词自动取自元数据。无需重置页码。
- 目录自动列出两级标题，附录使用 `\appendix`。在 `JSreferences` 中写 `\bibitem`，用 `\cite` 引用。示例书目只列出先前的规范和示例源码。若外部读者没有仓库访问权，可随文分发源码包。
- 修改规范的共享正文时，同步更新 `chapters.zh-CN.tex` 与 `chapters.en.tex`。单独写作时，可复制样例并替换正文。在生成目录以外保留自有源文件。样张是项目排版提案，投稿须另核对目标期刊的格式要求。

## 长文发布版 0.7

用 [中文版](publication.zh-CN.tex) 或 [英文版](publication.en.tex) 排长篇技术文档。两份样张的前三节给出规范，后三节展示一个简化的 TLV 模型。第 4 节定义输入与流程，第 5 节给出手工证明，第 6 节列出反例和有限检验。示例不构成项目的 NAS 规则或机器验证结果。

按下方说明安装依赖。在本目录运行 `PATH=/usr/bin:$PATH bash build.sh paper`。打开 `build/specimen/publication.zh-CN.pdf` 或 `publication.en.pdf`。起稿时复制 [paper-starter.tex](paper-starter.tex) 到 `build/specimen/`，在该目录内用 XeLaTeX 编译两次。自有源文件请另存在构建目录以外，避免重建覆盖。字体由系统提供，数学使用 Latin Modern Math。

- 用 `\usepackage[zh]{jiesheng-paper}` 或 `[en]` 加载发布版。使用 A4 单栏、10.5/15.5 pt 正文和 4 pt 段距。默认连续分页。使用短标题和短版本名。长文可在封面后调用 `\tableofcontents`。
- 依次选用 `JSdefinition`、`JSlemma`、`JSinvariant`、`JStheorem`、`JSproof`、`JScorollary`、`JSobligation`、`JScounterexample`。命题共用节内序号。证明可以跨页。以独立公式结束时在最后一行放 `\qedhere`。
- 公式使用 `equation`、`aligned` 和 `cases`。交叉引用使用 `\eqref`、`\JSfig`、`\JStab` 和 `\JSref{定理}{标签}`。流程图使用 [paper-figures.tex](paper-figures.tex) 中的 TikZ 例子。短命题之前可用 `\Needspace{6\baselineskip}` 预留空间。只把能在一页容纳的图和图注放入同一个 minipage。
- `check_model.py` 检查示例的 3,280 个输入及两种布局。`verify_paper.py` 核对公式、代码、页码、字体和跨页证明。`measure.py` 比较两种样式下相同的中文正文，重复五段文本 40 次。在此次构建中，16,480 个非空白字符分别使用 13 页和 10 页。字体和 TeX 版本可改变换行结果。

## 标准版 0.6

这一版以规范自身为样张。中英文正文分别在 [theme.zh-CN.tex](theme.zh-CN.tex) 和 [theme.en.tex](theme.en.tex)。两份文档使用同一套 [样式](jiesheng.sty) 和 [20 色定义](brand-palette.tex)。首屏目录、跨页色谱、图表、代码及页眉页脚都由 XeLaTeX 排版。

## 构建

在本目录运行以下命令。Ubuntu 24.04 或对应的 WSL 环境可使用以下依赖。

```bash
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  texlive-xetex texlive-lang-chinese texlive-latex-extra texlive-plain-generic \
  texlive-fonts-recommended lmodern fonts-noto-cjk fonts-inter \
  fonts-jetbrains-mono python3-fonttools poppler-utils
PATH=/usr/bin:$PATH bash build.sh
```

输出位于 `build/specimen/theme.zh-CN.pdf` 和 `build/specimen/theme.en.pdf`。首轮构建会从本机字体集合中选取简体中文常规和粗体字面，保存在构建目录。字体由用户环境提供，不随源码分发。脚本不需要 shell escape。

## 复用

以 [starter.tex](starter.tex) 为最小示例。复制到构建目录，进入该目录后运行两次 XeLaTeX 以解析页码。

```bash
cp starter.tex build/specimen/
cd build/specimen
xelatex -no-shell-escape -halt-on-error starter.tex
xelatex -no-shell-escape -halt-on-error starter.tex
```

- 在正文前用 `\JSsetup{短文档名}{版本}` 指定页眉页脚。首页用 `\JScover`。四级标题依次对应 `section`、`subsection`、`subsubsection`、`paragraph`。
- 页边距和字号由样式包控制。标题间距按 6 pt 段距补偿。换页时不额外补段前距。模板不强制每节另起一页，规范样张按主题分面。
- 表格用 `JSdata` 和 `tabularx`。色谱展示 `longtable` 续表。图框用 `JSframe`，节点间距用 `\JSgap`。局部紧凑排版放在 `\begingroup\JScompact ... \endgroup` 内。紧凑模式不会缩小文字。
- 浅底代码用 `JSCode`，深底用 `JSNight`。可传 listings 选项。类型和函数名按语言提供 `emph` 词表。数字着色为字符级规则，不执行语义分析。
- 在正文或图表附近使用 `\JSnote`。外链用 `\JSlink` 和简短可读的文字。字标沿用原品牌包 v0.5.0 候选稿。

## 验证与历史

构建脚本检查 A4、字体嵌入、分页、页脚、溢出、缺字、色值、对比度以及两段代码与校验函数的一致性。另生成 120 行测试代码，检查跨页后逐行有序且无遗漏。视觉审核仍需查看渲染页。

仓库中的 [旧版试排说明](ARCHIVE.md) 记录原有 Pandoc 示例。`bash build.sh archive` 在完整仓库中重建旧版，依赖 Pandoc。旧版的固定浮动体、圆角与输出目录不适用于新规范。独立下载包只包含当前版。
