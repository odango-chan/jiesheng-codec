# 结绳技术文档排版规范

[English](README.en.md)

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
