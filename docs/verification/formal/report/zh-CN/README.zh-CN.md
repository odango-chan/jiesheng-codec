# 结绳 Codec 形式化验证报告 · 第一阶段中文样章

本目录保存 Issue #37 第一阶段的中文样章及其可重复构建源码。样章只用于确认中文叙述方式、数学讲解、图文衔接和 A4 排版效果；它不包含全文，也不代表任何证明已经完成。

## 阅读产物

[中文样章 PDF](out/jiesheng-codec-formal-verification-sample.zh-CN.pdf)

样章含三个完整单元：

1. 为什么能通过自测的 Codec 仍可能把报文读错；
2. 两个字段都读对，整条消息为什么还可能读错；
3. 怎样证明一份 Schema 符合协议。

编写依据、阅读障碍诊断、候选目录、图文复用判断和审阅要点另见 [第一阶段编辑说明](../STAGE-1.zh-CN.md)。

## 构建

在仓库根目录运行：

```sh
python docs/verification/formal/report/zh-CN/build.py
```

脚本只使用 Python 标准库、XeLaTeX 和本目录所引用的仓库内模板文件。需要：

- Python 3.10 或更新版本；
- 含中文支持的 TeX Live 2024 或更新版本（实际使用 TeX Live 2026 的 XeLaTeX 验证）；
- `ctex`、`fancyhdr`、`tcolorbox`、`tikz`、`unicode-math`、`hyperref` 等标准宏包；
- 模板目录中随仓库保存的 17 个字体文件，构建前会逐一校验 SHA-256。

脚本把模板的样式、字体和牌子资源复制到本目录的 `build/`，再编译三遍。日志出现溢出、缺字、未解析引用或重复标签时，构建失败。成功后只保留生成的 PDF，位置为 `out/jiesheng-codec-formal-verification-sample.zh-CN.pdf`。

## 源文件

| 路径 | 内容 |
|---|---|
| `main.tex` | 封面、摘要、阅读说明、目录和正文入口 |
| `sections/` | 三个样章及附录 |
| `figures/formal-figures.tex` | 六幅 A4 矢量图的 TikZ 源 |
| `styles/sample.tex` | 仅用于本样章的图、表和排版辅助命令，不修改模板样式 |
| `build.py` | 可重复构建与日志检查 |

## 模板来源与边界

排版沿用 [结绳技术文档 v1.5](../../../../templates/latex-brand/v1.5/README.md)，其源文件取自 `docs/latex-theme-20261230` 分支最新提交 `94f053d1a6b6909e30dd362fc9f92ac35fff4088`，本分支原样保存，不作修改。版心、字体、标题、页眉页脚、图题、表题和定理样式均来自该模板；本样章只新增自己的正文和图形源。

技术内容以 `dev` 的 `9b60882eb8e0475085da7514f666e724c1bd5b1a` 为基线。语义合同是规范定义的唯一所有者；本样章中的重述若与合同有出入，以合同为准。证明方法沿用 #33 合入的 A0–A8 方案和 #35 的提纲，不新增、不重排证明编号，不提升证明状态。
