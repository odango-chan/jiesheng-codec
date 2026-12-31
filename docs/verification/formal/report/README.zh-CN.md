# 形式化验证报告：从报文到证明

[English notes](README.md) · [中文 PDF](out/jiesheng-codec-formal-verification.zh-CN.pdf) · [英文 PDF](out/jiesheng-codec-formal-verification.en.pdf) · [第五轮质量检查记录](QA-2026-12-31-round5.zh-CN.md) · [第四轮质量检查记录](QA-2026-12-31-round4.zh-CN.md) · [一页总览](overview/README.zh-CN.md)

**状态：** 1.0 版，供审阅的技术报告。本报告解释已接受的 A0–A8 证明方法及其边界，不新增证明，也不改变证明状态。

## 本目录的内容

本目录是《从报文到证明：结绳 Codec 的形式化验证》中英文版本的可编辑源码。两版共用一套 LaTeX 模板、一套 30 幅 TikZ 图源和同一个构建脚本。英文版与中文版是两份独立撰写、技术内容等价的文稿，并非由程序自动翻译。

| 路径 | 用途 |
|---|---|
| `zh-CN/main.tex`、`zh-CN/sections/` | 中文正文 |
| `en/main.tex`、`en/sections/` | 英文正文 |
| `shared/styles/sample.tex` | 本报告使用的宏、表格列型和图形样式 |
| `shared/figures/formal-figures.tex` | 全部 30 幅 TikZ 图，图中文字由 `\JSL` 按语言选择 |
| `build.py` | 把固定版本的模板与源码复制到 `build/`，核对字体，用 XeLaTeX 编译三遍，检查日志，并写入 `out/` |
| `out/` | 编译生成的 PDF；中间 LaTeX 文件由 Git 忽略 |
| `overview/` | 一页 16:9 证明思路总览的 TikZ 源码、矢量 PDF、PPTX、十分钟讲稿、英文图文对应与后续完整 PPT 章节规划 |
| `QA-2026-12-31.md`、`QA-2026-12-31.zh-CN.md` | 构建、PDF、逐页检查、双语一致性及评审处理记录 |
| `QA-2026-12-31-round4.md`、`QA-2026-12-31-round4.zh-CN.md` | 第四轮整改的最终验证、逐页检查、独立评审与 CI 记录 |
| `QA-2026-12-31-round5.md`、`QA-2026-12-31-round5.zh-CN.md` | 第五轮整改：QC-04 数学纠正、单页重设计、三版对比、独立评审与最终 CI 记录 |
| `reviews/` | 独立评审报告与最终处理摘要 |

## 来源与权威依据

技术基线是 `dev` 分支的提交
`9b60882eb8e0475085da7514f666e724c1bd5b1a`（2026 年 12 月 30 日），即 #33 的合并提交。报告的讲解结构遵循已接受的证明方案，不重新定义其中的概念。规范依据仍是：

- [形式化模型与证明义务](../formal-verification.zh-CN.md)及[英文版](../formal-verification.md)；
- [语义合同](../../../design/schema/semantic-contracts.zh-CN.md)及[英文版](../../../design/schema/semantic-contracts.md)；
- [追溯台账](../traceability/TRACEABILITY.md)；
- [已接受的证明方案](../reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md)及[英文版](../reviews/PROOF-OUTLINE-2026-12-30.md)。

视觉体系原样取自 `docs/templates/latex-brand/v1.5/`，来源分支为 `docs/latex-theme-20261230`，提交为 `94f053d1a6b6909e30dd362fc9f92ac35fff4088`。模板的[说明文档](../../../templates/latex-brand/README.md)记录了 A4 纸、40 字版心、随源码保存的 17 个字体、标题与页码样式，以及图表规范。本报告的 `build.py` 只复制所需模板文件，不修改模板目录。

## 构建环境

本机实际验证所用的环境为：

- Python 3.14.4（报告构建脚本只使用标准库；总览生成 PPTX 使用 `python-pptx 1.0.2`）；
- WSL Ubuntu 26.04 中 TeX Live 2025/Debian 的 XeTeX 3.141592653-2.6-0.999997，经 `xdvipdfmx` 生成 PDF；
- 模板与本报告需要的 TeX Live 宏包：`ctex`、`xeCJK`、`fontspec`、`unicode-math`、`geometry`、`fancyhdr`、`xcolor`、`amsmath`、`amsthm`、`array`、`tabularx`、`xltabular`、`longtable`、`multicol`、`enumitem`、`needspace`、`tikz`、`tcolorbox`、`caption`、`hyperref`；总览另需 `ppt-slides`（属 `texlive-latex-extra`）；
- Poppler 26.01.0（`pdftoppm`、`pdfinfo`、`pdffonts`、`pdftotext`），用于版面与文字检查；
- LibreOffice Impress 26.2.7.3，用于把生成的 PPTX 临时渲染成 PDF/PNG 做视觉核对；交付物本身是原生可编辑 PPTX。

WSL 本机原先的验证环境为 TeX Live 2025；Windows 上的 TeX Live 2026 在第一章图题处触发 `xeCJK` 内部变量错误，本轮未用该版本生成交付物。正文的已验证命令在 WSL 中运行。

17 个模板字体随源码存放在 `docs/templates/latex-brand/v1.5/fonts/`。构建时按清单核对 SHA-256，不需要系统安装中文字体、不需要 shell-escape，也不需要联网下载字体。

## 在本机构建

在仓库根目录运行（已验证的 WSL 环境）：

```sh
python docs/verification/formal/report/build.py --lang zh-CN
python docs/verification/formal/report/build.py --lang en
python docs/verification/formal/report/build.py --lang all
```

加 `--keep-build` 可保留 `build/<lang>/`，便于查看中间 `.aux`、`.toc` 和日志。不加时，PDF 复制完成后会删除该版本的构建目录。

脚本先把模板、共享样式与图源以及选中的语言目录复制到 `build/<lang>/`，核对 17 个字体，再用 `-no-shell-escape` 运行三遍 XeLaTeX。最终日志若含溢出框、缺字、未解析引用、重复标签或需要再次编译的提示，构建就会失败。通过后脚本报告页数并写入：

- `out/jiesheng-codec-formal-verification.zh-CN.pdf`
- `out/jiesheng-codec-formal-verification.en.pdf`

日志检查与 PDF 渲染只核验出版构建，不是证明检查。

## 持续集成

[`.github/workflows/formal-report-pdf.yml`](../../../../.github/workflows/formal-report-pdf.yml) 在干净的 Ubuntu 运行器上为两类事件构建两版 PDF 与一页总览：涉及报告、v1.5 模板或工作流的拉取请求和推送。工作流安装带中文支持的 XeLaTeX、所需宏包与 `python-pptx`，运行 `build.py --lang all` 和 `overview/build.py`，检查两份 PDF 与总览 PDF、PPTX 确实生成，并分别作为 `formal-report-pdfs` 与 `formal-proof-overview` 工件上传。也可手动启动。

## 两版的同步维护

1. 图形变化时修改 `shared/figures/formal-figures.tex`。两版读取同一 30 幅图源，图中标签只改一处；总览另由 `overview/build.py` 的同一内容定义生成 PDF 与 PPTX，改版式时同步检查两者。
2. 同时修改 `zh-CN/sections/` 与 `en/sections/`。定义、量词、例子、义务编号、证据状态和限制条件必须一致；自然的句序可以不同。
3. 不重新定义语义合同或形式化方案中已有的技术术语。引用权威文档；当权威文本变化时，同步更新两版及受影响的追溯引用。
4. 重建后检查受影响页面并更新 QA 记录。只记录实际做过的检查。
5. 除非权威台账发生变化，否则不改证明状态。当前报告记录 A0 为人工证据，A1–A6 待证，A7–A8 后置。

报告有意不建立另一套技术规范。若正文与规范文档不一致，应先在规范的所有者文档中解决，再同步本报告。
