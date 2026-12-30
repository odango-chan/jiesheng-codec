# 结绳技术文档排版规范

[English](README.en.md)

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
