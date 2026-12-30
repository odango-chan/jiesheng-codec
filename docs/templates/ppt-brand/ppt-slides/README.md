# 结绳技术页的 ppt-slides 试排

本页直接加载 TeX Live 的 ppt-slides 0.8.4。未修改或复制上游宏包。使用完整、版本一致的 TeX Live，在解压后的目录执行以下命令。

    xelatex -no-shell-escape -halt-on-error Jiesheng-ppt-slides.tex

## 文件

- Jiesheng-ppt-slides.tex 提供 NAS 示例。文字和表格是 TeX 内容，字节图使用 TikZ。
- ppt-templates/ppt-jiesheng.tex 定义宽屏页面、字体、页边距和字号。
- ppt-schemes/ppt-jiesheng.tex 使用结绳 v0.2 的 20 个色值。
- Jiesheng-ppt-slides.pdf 是查验版面与字体的基准。

## 尺寸和限制

页面为 960 × 540 bp。1 bp 等于 1/72 英寸。标题 20 bp，分区标题 13 bp，正文 10.5 bp，表格 10 bp，图注和页脚 8 bp。首选微软雅黑。换用其他字体时需重新检查换行和溢出。

此页仅试验模板与配色加载。正文使用 textpos 定位、booktabs 排表、TikZ 画图，未使用上游的旋转标题和固定宽度扩展。修改文案后应检查绝对定位区域的内容是否相互覆盖。这里的区块安排不是通用母版。

若升级后出现 expl3 与 LaTeX 格式日期不一致或找不到 nameref.sty，请先确认 TeX Live 的升级与格式刷新已完成。试排环境中使用了与现有格式匹配的 TeX Live 备份组件，未改动系统安装。压缩包不含这些环境文件。

此源文件生成 PDF，不生成 Office 可编辑对象。原生 PPTX 需要单独排版。

[宏包说明](https://ctan.org/pkg/ppt-slides)  
[技术样例](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/protocol.tex)
