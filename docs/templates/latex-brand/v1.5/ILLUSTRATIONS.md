# 技术插图 · Technical illustrations

[中文图例](pdf/atlas.pdf) · [English](pdf/atlas.en.pdf) · [图表灰度校样](pdf/atlas.gray.pdf)

设计规范第 17–25 节和两种语言的独立图册共用 illustrations.tex、new-chapters.tex 和 review-diagrams.tex。插图源文件为 diagrams.tex、process-diagrams.tex，所有颜色来自 brand-palette.tex。灰度样张替换图表及文字色，保留原标志。灰度预览无法模拟具体纸张与打印机。

## 在新文稿中使用

首次编译先执行 python3 prepare_fonts.py。以下示例在 v1.5 目录内编译。英文版将 zh 改为 en。已加载 book 的文稿可直接调用绘图命令。图宽按 40 字版心设计。手动缩放前优先缩短标签。

~~~tex
\documentclass[fontset=none]{ctexart}
\usepackage[zh]{jsdiagrams}
\JSsetup{\JSL{解码设计}{Decoder design}}{Jiesheng Codec}{v1.5}
\begin{document}
\begin{figure}[htbp]
  \centering
  \JSstates
  \caption{\JSL{列表解码器的状态转移}{List decoder transitions}}
\end{figure}
\end{document}
~~~

| 图号 | 命令 | 用途 / View |
|---|---|---|
| 33 | \JScomponents | 组件关系 / Components |
| 34 | \JSarch | 数据流 / Data flow |
| 35 | \JSnas | 消息时序 / Wire sequence |
| 36 | \JSalt | 调用时序 / Alternative replies |
| 37 | \JSwindows | 父区间 / Parent boundaries |
| 38 | \JSstates | 状态机 / State machine |
| 39 | \JSlanes | 泳道流程 / Swimlanes |
| 40 | \JSpremises | 证明依赖 / Proof dependencies |
| 41 | \JSsamples | 配色和灰度 / Colour and gray |
| 42 | \JSkey | 线型 / Line styles |

## 长文中的用法 / Report usage

规范和图册中的 \JSnas 保留字节带。中英文长文第 9 节用 \JSnasTimeline 画图 11，紧接着由图 12 解释同一消息的字节布局。两种视图共用生命线、箭头和消息标签。

附录 B 将剩余字节数写成 $r=e-x$。图 19 的互斥条件和图 22 的长度界沿用此记号。终止性使用递减的字节数，合法输入的完整性按剩余项数归纳。图 20、21 和 25 用同一个输入 01 00 02 对照边界与失败回滚。

The complete NAS diagram adds a byte strip to the timeline. In the reports, figures 11 and 12 separate the two views. Figures 19–25 connect state transitions, alternatives, proof dependencies and rollback. Section and figure references use the numbering of their own publication.

## 设计与校阅

- 所有图使用毫米坐标，原点位于左上角。样式 jsbox 定义直角边框。jsedge 表示正向动作，jsreply 表示返回，jsdecline 表示失败转移，jsfail 表示错误返回。避免只用颜色区分语义。
- 状态机明确写出两种失败条件。用双框标终态，以免把暂存误读为提交。泳道图只画一次具体执行，以返回箭头标识跨栏交接。证明箭头从前提指向结论。图 40 省略公共前提和基例，不能作为已完成证明的声明。
- 修改标签后同时检查中文、英文与灰度。修改品牌色后，应同步更新 JSsamples 的色值与比值，并运行 checks.py。该脚本复核 12 组对比度、样例字节和 6,560 次有限状态转换路径与参考解码器的返回结果。
- 组件图为职责示意。协议时序沿用第 9–10 节的 NAS 样本。调用时序、状态机、泳道和证明依赖采用第 13 节的简化 TLV 模型。两种长度字段具有不同的宽度与含义。

## Export

Run bash build.sh from this directory with XeLaTeX, the preview package, Poppler, Bash and Python 3. The build creates two sets of ten individual diagrams as PDF and SVG under build/figures/zh and build/figures/en. SVG text is outlined for portability. Edit the TikZ source to change labels. Use bash export-diagrams.sh to re-export from the staged build directory. The separate optional export_figures.py command produces one PDF per numbered figure of the guide and each full report.

The offline archive includes the documents under pdf/ and individual graphics under figures/. Figure indices in the standalone atlases run from 1 to 10. Guide indices run from 33 to 42.
