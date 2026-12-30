# 结绳技术汇报版式样册 v0.5

[源码](author.cjs) · [基础规范 v0.4](../v0.4/README.md) · [PPT Master](https://github.com/hugohe3/ppt-master) · [参考案例库](https://github.com/hugohe3/ppt-master-examples)

本册是 v0.4 的配套样页集。第 2 页用结构简图选版，第 3–11 页给出完整示例。每页用一个问题组织证据，讲者备注按 1、2、2、1 分钟安排。缩短到 5 分钟时保留主例和结论，延长到 10 分钟时可以对照反例或请听众复算。讲解时长为设计目标。

## 如何复用

复制可编辑稿里的一页，替换标题、引导句、主图、解释和底部结论。可在编辑器中导出 PPTX。节点文字、线条和箭头保持分离，移动节点后应调整线条。第 11 页在可编辑稿中使用原生柱状图。归档版按同一组输入生成。二者没有自动回写。

直接写 LaTeX 时可从 A.tex 到 I.tex 任选一页，与 ppt-templates 和 ppt-schemes 两个目录放在一起。以下命令编译状态机与时间轴样例。

```sh
xelatex -no-shell-escape -halt-on-error D.tex
```

## 九种版式

### A　多层对齐　两个长度字段为何都指向这四个字节？

几层结构需要共用同一偏移时，让字节格成为横向标尺，再把不同层级的含义沿标尺对齐。

横轴先定总宽，再除以实际字节数。所有区间端点共用同一横坐标。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/07_log_replication.svg)

### B　同源分支　同一串字节，三个终点，三种退出路径

多条路径共享同一前提时，输入只写一次。横向读条件与后果，纵向比较三个分支。

输入和分叉占左侧约三成。三条路径共用同一字节格宽，把差异留在右端点和输出。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_cloudflare_outage_postmortem/svg_output/04_dual_proxy_asymmetry.svg)

### C　连续快照　第一项已经读完，为什么仍然返回空结果？

当先后顺序影响判断时，每帧固定字节位置，只移动游标或终点。最后并排展示两种结局。

上半页三帧等距，下半页并排两个结局。帧间只改变游标和已经读取的范围。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/08_safety_fig8_trap.svg)

### D　状态与时间　列表只能在剩余字节为零时提交

上方讲通用状态机，下方沿时间复算一条轨迹。把抽象变量写在转移条件上，把实值写在时间轴上。

上半页给条件，下半页给实值。状态机只画一次，多个实例可以替换下方的时间轴。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/05_fsm_and_terms.svg)

### E　故障复盘　把缓冲区末尾当成父区间终点，会多读一个字节

故障页上方保留完整因果链，下方左侧展示相关代码，右侧放入能触发问题的输入和修正后的输出。

上方五步原因链，左下代码占约 54%，右下给一组只改变一个条件的输入。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_cloudflare_outage_postmortem/svg_output/06_technical_root_cause.svg)

### F　中心关系　列表解码器负责回滚，单项读取器只报告失败

用中心关系图交代所有权。将读写对象放在上下两侧，调用方和结果放在左右两端，右侧保留一个完整反例。

关系图占左侧约三分之二，右栏解释一次跨组件交接，图的中心由负责提交的对象占据。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_kubernetes_blueprint_2026/svg_output/03_control_plane.svg)

### G　组合拆解　四字节输入有 81 种，只有 36 种能完整切分

计数证明可用二维格子展示互斥类别。轴标明固定变量，格内写清数量，右侧用同色字节带解释构成。

九格固定两个字节，其余位置自由。更换模型时先检查格子是否互斥、是否覆盖全集。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_swiss_grid_systems/svg_output/09_math_derivation.svg)

### H　并行验证　同一输入用两种方法判定，最后核对结构和游标

并行路径从同一输入出发，分别展示两种算法的中间证据，汇合后明确需要相等的对象。

左侧输入只出现一次，中部按不同方法分两路，右侧按字段逐一核对结果。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_attention_is_all_you_need/svg_output/06_multi_head_attention.svg)

### I　数据复核　3,280 个输入串对应 6,560 次解码

把需要比较的分布放在左侧主图。右侧解释分母与执行口径，底部明确外推边界。

左侧约 63% 描述分布，右侧复算分母。不同长度有不同的输入数量，总体比例按输入数加权。

[原始布局参考](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/12_eval_user_study.svg)

## 生成与验证

使用 Node.js、Python 3.10 或更新版本，以及版本匹配的 TeX Live、XeLaTeX、ppt-slides。本稿按 960 × 540 bp 排版，正文 10–10.5 磅，复杂图注最低 8 磅，页标题 24 磅。默认微软雅黑和 Consolas，缺少时注意字宽替换。制作环境中 TeX Live 的格式与部分包版本不同，使用临时搜索路径匹配 expl3、l3backend 和 nameref，未改系统安装。

```sh
node author.cjs
python build.py
python extract.py
python check_model.py
python verify.py
```

author.cjs 生成 pages.json。build.py 生成整册 TeX、PDF、独立标识、Office 色板、对比度表和备注。extract.py 拆出封面、索引和九张单页。运行这些步骤将覆盖生成文件，请将长期修改保留在 author.cjs。只改一张独立 TeX 样页时无需重新生成整册。paint.mjs 是接受演示文稿对象的绘制函数，单独运行不会生成 PPTX。verify.py 检查页面、统计与字号，PDF 字形检查使用可选依赖 pdfplumber。

[文档版 v1.5](https://github.com/odango-chan/jiesheng-codec/tree/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5) 提供配色、原标、协议示例与 check_model.py。样页参考上述案例中图表的空间组织，按结绳的技术材料重新绘制。简化 TLV 的有限枚举不代表实际 NAS 代码验证。
