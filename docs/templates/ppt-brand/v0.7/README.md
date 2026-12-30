# 结绳 · ProfilePlan 编译与执行 v0.7

这张 16∶9 评审页使用 960 × 540 bp 画布，标题 24 pt，最小文字 8 pt。先从中间的两个入口读起，再循左侧编译流程、右侧解码时序和底部字节对照讲解。speaker-notes-v0.7.md 附约 8 分钟讲稿和来源。

## 设计范围

图示取自 jiesheng-codec 的 d84b39c 设计和 NAS 审计 T，展示逻辑层次与一次成功解码。它不代表生产 Rust 实现已经完成。时序中的读写表示进程内操作，预算检查、错误处理和回滚细节见设计文档。A 路按 0 起始、左闭右开区间标注。B 路只对比同长度值区的封装开销，不代表两条消息可以互换 EAP 内容。

## 文件与修改

- 直接编辑 Jiesheng-ProfilePlan-v0.7.tex 后，在当前目录执行 xelatex -no-shell-escape Jiesheng-ProfilePlan-v0.7.tex。保留 ppt-schemes 和 ppt-templates 目录。
- 本页用 XeLaTeX、ppt-slides、TikZ 和 xeCJK 排版。首选微软雅黑，未安装时回退到 Fandol 黑体和 TeX Gyre Heros。请使用宏包、内核与格式文件版本一致的 TeX Live。出样环境临时指定了与已有格式匹配的宏包路径，源码不依赖该机器的路径。
- 若要同时更新多种格式，请编辑 author.cjs 与 theme.json，依次运行 node author.cjs、python build.py、python export_svg.py。build.py 会覆盖生成的 tex 与讲稿。仅输出 TeX 时可加 --tex-only。
- pages.json 保存绘图坐标和文字，paint.mjs 是配套的演示文稿编辑器绘制函数。Jiesheng.xml 为 Office 配色。SVG 保留文字和路径，在目标电脑上的显示取决于字体。
