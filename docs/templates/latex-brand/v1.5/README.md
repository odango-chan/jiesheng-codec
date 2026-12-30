# 结绳技术文档 · Jiesheng v1.5

[图解规范](pdf/guide.pdf) · [中文全文](pdf/report.pdf) · [English report](pdf/report.en.pdf) · [双语对照 / Side by side](pdf/compare.pdf)

[技术插图用法](ILLUSTRATIONS.md) · [中文图册](pdf/atlas.pdf) · [English illustrations](pdf/atlas.en.pdf) · [灰度校样](pdf/atlas.gray.pdf)

规范共 36 页，含 25 节、附录 A 和 43 幅图。中英文一级标题以编号对齐二级标题的左边缘，未编号的标题从首字起排。字号、段前段后、40 字版心和页眉位置保持不变。第 2 节展示实排层级。

两份长文各 28 页。封面、摘要、目录与插图索引之后是 16 节和两篇附录。两版章节、图号和图所在页一致。下表使用 PDF 阅读器页码。正文页码从第 5 页开始。四处修订的依据见[独立校阅说明](pdf/review-note.pdf)。

| PDF 页 | 重点内容 | 图号 |
|---|---|---|
| 9–11 | 前向引用、执行计划、Rust 核心与适配层 | 5–9 |
| 13 | NAS 鉴权拒绝的消息时序与长度布局 | 11–12 |
| 18–19 | 共享字节、Protobuf 与 Rust | 17 |
| 20–22 | TLV 边界、状态机和两条调用路径 | 18–21 |
| 24–26 | 定理依赖、游标推进、回滚与泳道 | 22–25 |
| 27–28 | 反例和有限检验 | 26–28 |

第 17–25 节纳入技术插图，图 33–42 共用一套中英文绘图组件。加载 book 时自动提供图例，也可单独加载 jsdiagrams。构建默认生成中英文独立插图的 PDF 和 SVG，需要 TeX preview 包。

## 构建

在本目录中执行以下命令。需要 Bash、Python 3、Poppler 命令行工具和含中文支持的 TeX Live，使用 XeLaTeX 编译。建议使用完整 TeX Live 2024 或更新版本。脚本关闭 shell escape，并将每份文档编译三次。

~~~sh
bash build.sh
~~~

产物位于 build/。安装 PyMuPDF 后，compare.py 生成带双语书签与链接的对照版。未安装时自动用 compare.tex 生成相同页序的静态对照稿，按跨页编号提供书签。仓库版首次使用时下载四个固定版本的思源字体子集。离线包已含全部 17 个字体。两种方式均先按 [字体清单](fonts/MANIFEST.md) 校验 SHA-256。许可证见 fonts/licenses/。仅需单独的 PDF 时可直接打开上方链接。

要按规范及报告的图号另行导出所有单幅矢量图，先完成构建，安装 PyMuPDF 和 TeX preview 包，再运行以下命令。按各册图号输出到 build/figures/，同名文件会覆盖。

~~~sh
python3 export_figures.py
~~~

## 写作入口

从 report.tex 或 report.en.tex 复制一份主文件。保留封面、摘要、目录与正文切换，替换正文和附录的 input 文件。按文稿内容修改 index.tex 中的条目，或移除该索引的 input。正文结束处的 JSlast 标签提供页脚总页数。独立文稿可以在本目录中用 XeLaTeX 编译三次。verify.py 的页码断言仅用于本套固定样稿。

| 文件 | 用途 |
|---|---|
| jiesheng40.sty、jiesheng-fonts.tex | 版心、页眉页脚、目录、表格、代码、定理、证明和字体 |
| brand-palette.tex、brand-assets/、weave.tex | 品牌色、矢量标志与封面纹样 |
| book.sty、guide-plates.tex、report-plates.tex | 插图组件与 TikZ 图形，用 \JSL{中文}{English} 切换标签 |
| guide.tex | 规范入口，含 43 幅插图、色谱、NAS 结构、跨页示例及高亮代码 |
| sections、example、bounded 的两套 .tex 文件 | 16 节正文、共享八位组、父容器内的 TLV 解码 |
| casework.tex、caseproof.tex、fieldwork.tex | 中英文图解、配套推理和边界示例 |
| index.tex、compare.py、compare.tex | 插图索引与 28 个同页配对的跨页 |
| review-note.tex | 独立校阅说明，列出原稿的四处差异、裁决和设计依据 |
| check_example.py、check_model.py、check_colours.py | 取位穷举、有限 TLV 判定器对照、色彩对比度复算 |

两版共用 40 个汉字宽的 A4 版心、几何边界、图表和代码样式。中文保留 CTeX 正文基线和两字缩进。英文正文采用 Source Serif 4，10.5 bp 字号、14.25 bp 基线距，段首顶格、段间 3 pt。公式用 STIX Two Math，等宽字用 Latin Modern Mono。页眉使用通栏青瓷细线。图形和表格以正文宽度为基准。

## 文稿基线

original/ 保存[中英文原稿的固定修订](https://github.com/odango-chan/jiesheng-codec/tree/7571f84ce755e4ef913ff89332dc7cd06dcecf6a/docs/verification/formal)，见 [PR #32](https://github.com/odango-chan/jiesheng-codec/pull/32)。两版同时更新第 2、3、12、16 节。第 7 节按两步加载重绘图 7。第 10 节指向统一的阶段边界。第 12 节新增非零起点的读取反例。

模板版本仍为 v1.5。原稿修订日为 2026-12-30。历史审计的证据基线仍为 2026-12-28。教学算例不计入 T0–T8 的证明进度。其他审计分支上的专项工作保留在各自分支。

## English

Run the build command above in this directory with Bash, Python 3, Poppler and XeLaTeX with Chinese support. The first repository build retrieves four Source Han subsets from pinned Adobe commits. The offline distribution already includes them. All 17 fonts are verified against the manifest. The optional export command uses PyMuPDF and the TeX preview package.

Copy report.en.tex for a new English manuscript. Keep the front matter, main matter and final JSlast label. Replace the chapter and appendix inputs. Compile your file three times with XeLaTeX. The fixed page checks and spread mapping apply only to the supplied specimens.

Both reports follow the same 16-section proof plan at 7571f84. Sections 2, 3, 12 and 16 now agree on internal facts, the two Load steps, concurrent design and authorization. Sections 7 and 10 apply those decisions. The worked appendices are editorial additions. Historical audit findings keep their original dates and evidence status. Both reports have 28 pages and 28 numbered illustrations. The section numbers, subsection headings and text block share the same left edge. The two appendices start on PDF pages 18 and 20. The review note is a separate sheet.

Install PyMuPDF to reproduce the linked edition with bilingual bookmarks. Without that optional package, the build uses compare.tex for a static side-by-side edition with one bookmark per spread. Update the entries in index.tex or remove that input when adapting a specimen.
