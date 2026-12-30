# 结绳技术演示规范

[English](README.en.md) · [上篇 v0.9](v0.9/Jiesheng-Guide-Part1-v0.9.pdf) · [LaTeX 主文件](v0.9/Jiesheng-Guide-Part1-v0.9.tex) · [Office 主题色](v0.9/Jiesheng.xml) · [讲稿](v0.9/speaker-notes-v0.9.md)

**试用基线为 v0.9 上篇。** 第 1 页给出配色、字号、线条和选版方法。第 2 页让架构对象向下延伸出生命线，第 3 页把两条消息入口放在共享子计划两侧。两张内容页各按约 8 分钟设计，可独立使用。

![架构与生命线](v0.9/svg/slide-2.svg)

## 复用方式

- **直接排版**　复制 v0.9 下的主文件、[模板目录](v0.9/ppt-templates/)和[配色目录](v0.9/ppt-schemes/)，在同一目录用 XeLaTeX 编译。需要含 ppt-slides、TikZ 和 xeCJK 的 TeX Live。模板优先使用微软雅黑，缺失时使用 Fandol 黑体及 TeX Gyre Heros。
- **同时更新多种格式**　复制 v0.9 目录，修改 [author.cjs](v0.9/author.cjs)。下方命令在副本中执行，会重新生成页面数据、TeX、讲稿、主题色、PDF 和 SVG，覆盖同名文件。只需生成源码时用 `python3 build.py --tex-only`。
- **Office**　可直接插入 [SVG](v0.9/svg/)。Jiesheng.xml 只定义主题颜色。paint.mjs 依赖演示编辑器的对象接口。仓库未包含在线工作区、PPTX 或 POTX，亦未验证桌面版 PowerPoint 对 SVG 的拆分效果。

```sh
node author.cjs
python3 build.py
python3 export_svg.py
```

宽屏画布为 960 × 540 bp，页标题 24 pt，正文 10–10.5 pt，复杂图注最小 8 pt。页面采用白底，配色与[文档版 v1.5](../latex-brand/v1.5/brand-palette.tex)的 20 色一致。标志取自[结绳原稿](../latex-brand/v1.5/brand-assets/lockup.pdf)，[独立矢量标志](v0.4/Jiesheng-Knot.svg)使用分段轮廓保留交叠关系。

## 历史样稿

以下目录保留各次试排的原有尺寸、规则和案例。协议数据对应各版讲稿注明的审计快照，不能据此判断当前实现状态。

| 版本 | 复用内容 |
| --- | --- |
| [v0.8](v0.8/) | [ProfilePlan 三种组合版式](v0.8/Jiesheng-ProfilePlan-v0.8.pdf)，用于同题选版 |
| [v0.7](v0.7/) | [单页五图](v0.7/Jiesheng-ProfilePlan-v0.7.svg)，编译、共享、解码与封装 |
| [v0.6](v0.6/) | [六个 NAS 评审案例](v0.6/Jiesheng-NAS-Review-v0.6.pdf)，含单页 TeX、SVG 和审计数据 |
| [v0.5](v0.5/) | [版式样册](v0.5/Jiesheng-Layouts-v0.5.pdf)，封面、索引与 A–I 九种独立版式 |
| [v0.4](v0.4/) | [封面、标志及基础规范](v0.4/Jiesheng-Guide-v0.4.pdf)，可复制 [example.tex](v0.4/example.tex) |
| [v0.3](v0.3/) | 首版规范、流程图、泳道图、时序图及边界反例 |
| [ppt-slides 试排](ppt-slides/) | 最小宏包用例与结绳模板 |
| [v0.2](v0.2/) | Beamer 配色、Office 主题色与对比度 |
| [v0.1](v0.1/) | NAS 单页原型及分图导出 |

## 核对归档

在本目录运行 `python3 verify.py`，需要 Node.js 和 Python 3。脚本在临时目录中重建 v0.3–v0.9 共 52 页的排版源码和讲稿，核对已有 SVG、主题色与 NAS 样例。可选安装 pdfplumber 检查部分历史版 PDF。自动检查另用 pdfinfo 检查这七份 PDF 的页数与画布，不重编译 PDF。生成的 pages.json、临时文件和私人编辑链接不随仓库分发。
