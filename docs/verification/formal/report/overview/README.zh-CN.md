# 一页证明思路总览

[English build notes](README.md) · [总览 PDF](out/jiesheng-proof-overview.zh-CN.pdf) · [总览 PPTX](out/jiesheng-proof-overview.zh-CN.pptx) · [TikZ 源码](overview.tex) · [中文讲稿](speaker-notes.zh-CN.md) · [英文讲稿](speaker-notes.en.md) · [对应清单与 PPT 规划](MAPPING.zh-CN.md)

本目录交付 Issue #37 第四轮的一页 16:9 中文证明思路总览：PDF、可编辑 TikZ、PPTX、约十分钟讲稿、英文图文对应与后续完整 PPT 章节规划都不改变证明状态。页面以 QC-04 六字节为主例，沿用正文的独立规格—声明组合—A4 第一次合成—A5–A8 保持与第二次合成的结构。

## 文件

| 文件 | 用途 |
|---|---|
| `overview.tex` | 由 `build.py` 生成的可编辑 TikZ 源码，单页 960×540 bp |
| `build.py` | 唯一内容定义；同时生成 TikZ、编译矢量 PDF、生成原生可编辑 PPTX |
| `out/jiesheng-proof-overview.zh-CN.pdf` | 16:9 矢量 PDF |
| `out/jiesheng-proof-overview.zh-CN.pptx` | 16:9 单页 PPTX，原生文本/形状，不是 PDF 截图 |
| `speaker-notes.zh-CN.md` | 约十分钟中文演讲备注，可直接对应四个区域与两条合成带 |
| `speaker-notes.en.md` | 英文演讲备注与术语对应 |
| `MAPPING.zh-CN.md`、`MAPPING.en.md` | 论证主题、正文图号、Atlas、总览位置、演讲顺序、后续 PPT 章节与权威依据 |
| `ppt-schemes/`、`ppt-templates/` | 从归档复制的 `ppt-jiesheng` 演示主题副本；历史原件未改 |

## 构建

在 WSL Ubuntu 26.04（或具备 XeTeX、`ppt-slides`、Python `python-pptx` 的环境）中运行：

```sh
python3 docs/verification/formal/report/overview/build.py
```

脚本写入 `overview.tex`，用 XeLaTeX 执行三遍并检查溢出、缺字与未解析引用，再以 `python-pptx` 写出单页 PPTX，并按同一内容写入讲稿。不要在 Windows TeX Live 2026 上复现本报告时使用该版本构建正文；正文的已验证环境是 WSL 中 TeX Live 2025/Debian，原因见报告总 QA 记录。

## 阅读与验证

- PDF 用 Poppler `pdftoppm` 渲染后逐项检查：标题、四个区域、轨道、状态条、C1/C2 与页脚均无裁切或重叠。
- PPTX 用 `python-pptx` 读回，核对页面尺寸、文本对象、形状数量与备注；本机无 PowerPoint，使用 LibreOffice Impress 渲染核对；实际交付仍以 PPTX 内的原生可编辑对象为准。
- 英文只提供图文对应与讲稿，不另声称英文单页视觉母版。
