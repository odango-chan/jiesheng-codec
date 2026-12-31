# 一页证明思路总览

[English build notes](README.md) · [总览 PDF](out/jiesheng-proof-overview.zh-CN.pdf) · [总览 PPTX](out/jiesheng-proof-overview.zh-CN.pptx) · [TikZ 源码](overview.tex) · [中文讲稿](speaker-notes.zh-CN.md) · [英文讲稿](speaker-notes.en.md) · [对应清单与 PPT 规划](MAPPING.zh-CN.md) · [第五轮 QA](../QA-2026-12-31-round5.zh-CN.md)

本目录交付 Issue #37 第五轮重新设计的一页 16:9 中文证明思路总览：PDF、可编辑 TikZ、可原生编辑的 PPTX、约十分钟讲稿、英文图文对应与后续完整 PPT 章节规划，均不改变证明状态。页面用 QC-04 六字节作主例，左侧从 A0 的协议原文提取到 A1 的独立规格，顶部画同一份 Schema S 的 A2 声明解释与 A3 结构组合，中央最大区域用 (1)/(2)/(3) 画 A4 的第一次合成，右侧画 A5–A8 的工具链保持与共同前提，底部 C2 画与 A4 路径并行的第二次合成。A4 不流向 A5–A8。

## 文件

| 文件 | 用途 |
|---|---|
| `overview.tex` | 由 `build.py` 生成的可编辑 TikZ 源码，单页 960×540 bp |
| `build.py` | 唯一场景定义；同时生成 TikZ、编译矢量 PDF、生成原生可编辑 PPTX |
| `out/jiesheng-proof-overview.zh-CN.pdf` | 16:9 矢量 PDF |
| `out/jiesheng-proof-overview.zh-CN.pptx` | 16:9 单页 PPTX，原生文本、形状与连线，不是 PDF 截图 |
| `speaker-notes.zh-CN.md` | 约十分钟中文演讲备注，按左侧 A0/A1、顶部 A2/A3、中央 A4 (1)/(2)/(3)、右侧 A5–A8/共同前提、底部 C2 组织 |
| `speaker-notes.en.md` | 英文演讲备注与术语对应 |
| `MAPPING.zh-CN.md`、`MAPPING.en.md` | 论证主题、正文图号、Atlas、第五轮总览位置、演讲顺序、后续 13 页 PPT 章节与权威依据 |
| `ppt-schemes/`、`ppt-templates/` | 从归档复制的 `ppt-jiesheng` 演示主题副本；历史原件未改 |

## 构建

在 WSL Ubuntu 26.04（或具备 XeTeX、`ppt-slides`、Python `python-pptx` 的环境）中运行：

```sh
python3 docs/verification/formal/report/overview/build.py
```

脚本写入 `overview.tex`，用 XeLaTeX 执行三遍并检查溢出、缺字与未解析引用，再以 `python-pptx` 写出单页 PPTX，并把 `speaker-notes.zh-CN.md` 写入 PPTX 备注页。PDF 与 PPTX 共用同一场景坐标和内容；两者不是逐像素同版式。正文的已验证环境是 WSL 中 TeX Live 2025/Debian，原因见报告总 QA 记录。

数学反例可另行复跑：

```sh
python3 docs/verification/formal/report/checks/check_qc04.py
```

## 阅读与验证

- PDF 用 Poppler `pdftoppm` 渲染检查；PPTX 用 LibreOffice Impress 临时转 PDF 后检查，并用 `python-pptx` 读回页面尺寸、文本、形状、连线和备注。交付物仍是原生可编辑 PPTX。
- 检查覆盖 150 dpi 与 1280×720 显示条件：核对标题、A4 的三个过程、右侧依赖线、底部 C2 和页脚，并记录残余局限；详细结果见第五轮 QA。
- 第五轮保留第四轮报告主体和共用图源结构，只修正 §7.1、§7.2.5、§7.5 的相关推导与说明，以及图 15、19 的文字和标签；全部历史归档原件不修改。
- 英文只提供图文对应与讲稿，不另声称英文单页视觉母版。
