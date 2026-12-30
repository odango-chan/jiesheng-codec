# 结绳技术文档 · Jiesheng v1.5

[图解规范](pdf/guide.pdf) · [中文全文](pdf/report.pdf) · [English report](pdf/report.en.pdf) · [双语对照 / Side by side](pdf/compare.pdf)

[技术插图用法](ILLUSTRATIONS.md) · [中文图册](pdf/atlas.pdf) · [English illustrations](pdf/atlas.en.pdf) · [灰度校样](pdf/atlas.gray.pdf)

第 17–25 节纳入技术插图，图 33–42 共用一套中英文绘图组件。加载 book 时自动提供图例，也可单独加载 jsdiagrams。构建默认生成中英文独立插图的 PDF 和 SVG，需要 TeX preview 包。

## 构建

在本目录中执行以下命令。需要 Bash、Python 3、Poppler 命令行工具和含中文支持的 TeX Live，使用 XeLaTeX 编译。建议使用完整 TeX Live 2024 或更新版本。脚本关闭 shell escape，并将每份文档编译三次。

~~~sh
bash build.sh
~~~

产物位于 build/。仓库版首次使用时下载四个固定版本的思源字体子集。离线包已含全部 17 个字体。两种方式均先按 [字体清单](fonts/MANIFEST.md) 校验 SHA-256。许可证见 fonts/licenses/。仅需单独的 PDF 时可直接打开上方链接。

要按规范及报告的图号另行导出所有单幅矢量图，先完成构建，安装 PyMuPDF 和 TeX preview 包，再运行以下命令。按各册图号输出到 build/figures/，同名文件会覆盖。

~~~sh
python3 export_figures.py
~~~

## 写作入口

从 report.tex 或 report.en.tex 复制一份主文件。保留封面、摘要、目录与正文切换，替换正文和附录的 input 文件。正文结束处的 JSlast 标签提供页脚总页数。独立文稿可以在本目录中用 XeLaTeX 编译三次。verify.py 的页码断言仅用于本套固定样稿。

| 文件 | 用途 |
|---|---|
| jiesheng40.sty、jiesheng-fonts.tex | 版心、页眉页脚、目录、表格、代码、定理、证明和字体 |
| brand-palette.tex、brand-assets/、weave.tex | 品牌色、矢量标志与封面纹样 |
| book.sty、guide-plates.tex、report-plates.tex | 插图组件与 TikZ 图形，用 \JSL{中文}{English} 切换标签 |
| guide.tex | 规范入口，含 43 幅插图、色谱、NAS 结构、跨页示例及高亮代码 |
| sections、example、bounded 的两套 .tex 文件 | 16 节正文、共享八位组、父容器内的 TLV 解码 |
| compare.tex、review-note.tex | 21 个双页跨页，按固定样稿页码配对，第 12 个跨页左侧为校阅说明 |
| check_example.py、check_model.py、check_colours.py | 取位穷举、有限 TLV 判定器对照、色彩对比度复算 |

两版共用 40 个汉字宽的 A4 版心、几何边界、图表和代码样式。中文保留 CTeX 正文基线和两字缩进。英文正文采用 Source Serif 4，10.5 bp 字号、14.25 bp 基线距，段首顶格、段间 3 pt。公式用 STIX Two Math，等宽字用 Latin Modern Mono。页眉使用通栏青瓷细线。图形和表格以正文宽度为基准。

## 文稿基线

original/ 保留 [固定提交中的两份原稿](https://github.com/odango-chan/jiesheng-codec/tree/9b825fa3c61c2a7cc7b39a11663bb8852c2178a5/docs/verification/formal)。正文按各自原稿排印并调整了数学记号、标点和断行，附加图例和两篇教学算例。原稿的日期、历史接口记号和审计裁决均按当时版本解读。有限枚举不计入项目证明进度。

两份原稿在第 2、3、12、16 节有差异，涉及中间表示、加载、Rust 设计与形式化的协作，以及阶段授权。对外作为等价文本发布前应先核对原稿。对照稿保留原始差异。单行本提供可点击的目录和交叉引用。

## English

Run the build command above in this directory with Bash, Python 3, Poppler and XeLaTeX with Chinese support. The first repository build retrieves four Source Han subsets from pinned Adobe commits. The offline distribution already includes them. All 17 fonts are verified against the manifest. The optional export command uses PyMuPDF and the TeX preview package.

Copy report.en.tex for a new English manuscript. Keep the front matter, main matter and final JSlast label. Replace the chapter and appendix inputs. Compile your file three times with XeLaTeX. The fixed page checks and spread mapping apply only to the supplied specimens.

The report covers all 16 sections of the English baseline. The illustrations and two worked appendices are editorial additions. Sections 2, 3, 12 and 16 differ between the source manuscripts. The English version elaborates on lowering, loading, concurrent Rust design and formalization, and the authorization boundary. The separate editions retain their source positions. The comparison PDF adds one editorial note opposite page 9 of the English body.
