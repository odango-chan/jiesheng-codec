# A0–A8 演示与插图原稿 · 2026-12-30

[English](README.md) · [当前双语 SVG](../../) · [正式证明方案](../../../../../verification/formal/formal-verification.zh-CN.md) · [报告工程](../../../../../verification/formal/report/README.zh-CN.md)

这些是第 37 号任务的历史参考材料。复用版式和推导方法时，按报告选定的技术基线核对图注、符号、前提和证据状态。旧讲稿中的提交链接保留原貌。请在报告工程中制作新稿，保留本目录的历史原件。

## 单页演示

- [原 PPTX](slides/Jiesheng-Codec-A0-A8.pptx) · [讲稿](slides/speaker-notes.txt) · [原版 PDF](slides/Jiesheng-Codec-A0-A8.pdf) · [TeX](slides/Jiesheng-Codec-A0-A8.tex) · [原始源码包](slides/Jiesheng-Codec-A0-A8-LaTeX.zip)
- [Partition 版式](slides/Jiesheng-Codec-A0-A8-Partition.pdf) · [Partition 源码](slides/Jiesheng-Codec-A0-A8-Partition.tex) · [全部十版 TeX 及模板](slides/)

原 PPTX 使用 TLV 例子，文字可编辑，图形底层为单张 PNG。Partition 是后续的输入分组推导示例，单独以 TeX 和 PDF 保存。两个 PDF 均来自当日的工作目录。十版依次为原版、Flow、Coverage、Joint、Proof、Logic、Map、Linked、Matrix、Partition。

在 `slides/` 的工作副本内执行两遍 `xelatex -no-shell-escape -halt-on-error Jiesheng-Codec-A0-A8-Partition.tex`。使用含 ppt-slides、TikZ、xeCJK、textpos 的 TeX Live。保留相对路径下的模板和配色。其他版本替换文件名即可。

[Office 导出脚本](slides/make.mjs)仅对应原版。归档时将本机模块路径改成包名，移除了本机发布校验步骤。使用安装了 `@oai/artifact-tool` 的 Node.js，在工作副本内执行 `node make.mjs`，读取原版的 back.png、labels.txt 和 theme.json，写出 candidate.pptx 和 office.png。back.tex 为底图和文字坐标的原稿。更改布局后需重新生成对应底图和坐标。未验证移植后的脚本能否逐字节复现成品。

## Proof Atlas

[原始图集包](atlas/Jiesheng-Codec-Proof-Atlas-Source.zip)含离线 HTML、19 张中文 SVG、19 份 TikZ、Atlas.tex 和说明。解压后直接打开 HTML，或在解压目录执行 `xelatex Atlas.tex`。正式报告所用的中英文 SVG 位于[当前图源目录](../../)，历史包内的中文图与后续修订稿可能不同。

[原生成器](atlas/atlas.py)使用 Python、Pillow 和 Windows 微软雅黑字体。请在独立工作副本中运行，脚本会写入当前目录下的 Atlas 和上一级目录的 outputs。其他平台可直接用包内成品。源文件校验值见 [SHA256SUMS](SHA256SUMS)。
