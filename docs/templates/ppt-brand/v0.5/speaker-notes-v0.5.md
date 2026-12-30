# 结绳技术汇报版式样册 v0.5
每节对应同号幻灯片。分段时间供试讲参考。

## 01  结绳技术汇报版式样册

- 封面使用结绳标识的两条交织折带。按评审问题选择一页，复制后替换证据。

结绳《技术文档设计规范》v1.5  封面与品牌标识

[guide.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/guide.tex)
[brand-assets/lockup.pdf](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/brand-assets/lockup.pdf)

## 02  按评审问题选择版式

- 先选需要回答的问题，再看版式的主图和阅读顺序。每张内容页按约六分钟设计。

结绳技术汇报设计规范 v0.4  ·  布局参考见各页备注。

[guide.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/guide.tex)

## 03  两个长度字段为何都指向这四个字节？

- 1 分钟　先让听众在整条消息里找到 58 和 78。前者是消息类型，后者引出可选信息元素。
- 2 分钟　沿偏移 4 读出 00 04，说明类型和长度本身都不计入 NAS 的值区。从 6 起计四个字节，右端是 10。
- 2 分钟　切换到 EAP 行。内层长度在偏移 8 和 9，计算范围仍从 6 开始。再把外层父区间缩到 9，指出最后一个字节已经不可读。
- 1 分钟　放大偏移 1，检查两个半字节只占一个字节。若误占两格，其后的所有偏移都会改变。

结绳《技术文档设计规范》v1.5  ·  明文 Authentication Reject 示例。偏移从 0 开始，区间右端不包含在内。

[protocol.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/protocol.tex)
[guide-plates.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/guide-plates.tex)

几层结构需要共用同一偏移时，让字节格成为横向标尺，再把不同层级的含义沿标尺对齐。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/07_log_replication.svg)

## 04  同一串字节，三个终点，三种退出路径

- 1 分钟　先说明缓冲区有五个字节，而调用方给出的可读范围可以更短。第一项是一个空值。
- 2 分钟　让游标走到 2。分别以 2、3、4 为终点，余量依次为 0、1、2。第二个分支没有读长度的权限，第三个分支可以读长度。
- 2 分钟　检查第二项声明的值长。终点为 4 时，值区实际可用为零。两个失败分支都丢弃已暂存的第一项，但诊断原因不同。
- 1 分钟　把终点改到 5，重读输入。这次可以提交两项，第二个值为 AA。

结绳《技术文档设计规范》v1.5  ·  简化 TLV 模型，类型与长度各占 1 字节。

[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)

多条路径共享同一前提时，输入只写一次。横向读条件与后果，纵向比较三个分支。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_cloudflare_outage_postmortem/svg_output/04_dual_proxy_asymmetry.svg)

## 05  第一项已经读完，为什么仍然返回空结果？

- 1 分钟　确认 82 和 FF 都是区间外的保护字节。可读区间为 [1, 4)，恢复位置为 1。
- 2 分钟　从左到右追踪第一项。01 00 的长度为零，读取后游标到 3。此时第一项存在于暂存区，尚未向调用方发布。
- 2 分钟　末尾只剩类型 02。若借用 FF 作为长度，就越过了父区间。判断失败后恢复到 1。再将终点收回到 3，第一项刚好覆盖整个区间。
- 1 分钟　强调入口不是固定的 0。将偏移改成 1 可以发现硬编码返回 0 的错误。

结绳《技术文档设计规范》v1.5  ·  简化 TLV 模型，类型与长度各占 1 字节。

[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)

当先后顺序影响判断时，每帧固定字节位置，只移动游标或终点。最后并排展示两种结局。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/08_safety_fig8_trap.svg)

## 06  列表只能在剩余字节为零时提交

- 1 分钟　先找两个双框。正常路径返回列表和右端点，失败路径恢复入口。回到判断点代表下一轮动作。
- 2 分钟　依次解释三个剩余量条件。头部齐全后才能读长度，值区上限是 r 减去 2。指出错误分支合流处。
- 2 分钟　用 01 01 7F 02 00 走一遍。第一项长度一，第二项长度零，游标从 0 到 3 再到 5。暂存数从零变到二，直到最后一步才对外可见。
- 1 分钟　把终点改成 4，第二次到达检查点时只剩一个字节。比较实际错误位置和返回位置。

结绳《技术文档设计规范》v1.5  ·  简化 TLV 模型，类型与长度各占 1 字节。

[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)

上方讲通用状态机，下方沿时间复算一条轨迹。把抽象变量写在转移条件上，把实值写在时间轴上。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/05_fsm_and_terms.svg)

## 07  把缓冲区末尾当成父区间终点，会多读一个字节

- 1 分钟　先约定这是一个人为构造的错误实现。输入有四个字节，可读区间只有前三个。
- 2 分钟　沿因果链说明为什么按缓冲区总长计算会错。错误上限为 2，声明长度 2 刚好通过，导致越界读取 BB。
- 2 分钟　对照右端点为 3 和 4 的两次运行。前者必须失败，后者允许成功。只检查完整缓冲区无法区分正确实现和错误实现。
- 1 分钟　给出最小回归测试。固定缓冲区和入口，分别验证返回值与游标。若外层是列表，还要核对失败后没有部分结果。

结绳《技术文档设计规范》v1.5  ·  简化 TLV 模型，类型与长度各占 1 字节。

[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)

故障页上方保留完整因果链，下方左侧展示相关代码，右侧放入能触发问题的输入和修正后的输出。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_cloudflare_outage_postmortem/svg_output/06_technical_root_cause.svg)

## 08  列表解码器负责回滚，单项读取器只报告失败

- 1 分钟　从左侧调用方读起。它提交缓冲区和父区间，列表解码器在入口保存 s。
- 2 分钟　沿上半部分读单项调用。单项读取器只得到当前位置和终点，可以返回一个项及新游标，或只报告 None。它不知道列表最初的入口。
- 2 分钟　沿下半部分读暂存列表。失败时释放未提交的项，调用方取得入口。用非零偏移例子检查这一点。
- 1 分钟　如果允许逐项向外发布，回滚合同也会改变。需要另行定义部分结果的可见性。

结绳《技术文档设计规范》v1.5  ·  简化 TLV 模型，类型与长度各占 1 字节。

[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)

用中心关系图交代所有权。将读写对象放在上下两侧，调用方和结果放在左右两端，右侧保留一个完整反例。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_kubernetes_blueprint_2026/svg_output/03_control_plane.svg)

## 09  四字节输入有 81 种，只有 36 种能完整切分

- 1 分钟　写出四个字节 b0 到 b3。固定 b1 和 b3 之后，b0、b2 都有三种独立取值，每格恰好九个输入。
- 2 分钟　看 b1 等于 02 的一行。一个值长为二的项占满四个字节，此时 b3 是值，不再受第二个长度字段的约束。
- 2 分钟　再看 b1 为 00 的一行。第二项的长度必须等于零，所以只有左上角可接受。若 b1 为 01，第一项后只剩一个字节，必然失败。
- 1 分钟　四个合法格合计 36，五个失败格合计 45。独立检查两者相加是否等于 81。

结绳《技术文档设计规范》v1.5  ·  简化 TLV 模型，类型与长度各占 1 字节。

[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)

计数证明可用二维格子展示互斥类别。轴标明固定变量，格内写清数量，右侧用同色字节带解释构成。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_swiss_grid_systems/svg_output/09_math_derivation.svg)

## 10  同一输入用两种方法判定，最后核对结构和游标

- 1 分钟　给出字节串与父区间 [0, 5)。两条路径都要解释整个输入，不能因为第一个元素合法就提前结束。
- 2 分钟　上路按游标执行。第一项声明一个值字节，得到 02 并前进到 3。第二项长度零，正好到达 5。
- 2 分钟　下路枚举首段终点 2、3、4、5。只有 3 满足首段长度等于 2 加声明值长。剩余两个字节仅有一个合法切分。
- 1 分钟　比较类型、值字节、顺序和最终游标。把 5 改成 4 时，两种方法都应拒绝输入，列表解码器还要恢复入口。

结绳《技术文档设计规范》v1.5  ·  简化 TLV 模型，类型与长度各占 1 字节。

[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)

并行路径从同一输入出发，分别展示两种算法的中间证据，汇合后明确需要相等的对象。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_attention_is_all_you_need/svg_output/06_multi_head_attention.svg)

## 11  3,280 个输入串对应 6,560 次解码

- 1 分钟　先说明每个长度的分母都是该长度下的输入串数，长度为零时只有空串。比较接受比例时不能直接把八个百分数相加求平均。
- 2 分钟　复算长度 4，27 种单项和 9 种双项合计 36，分母为 81。长度 7 的样本有 2,187 个，单独占全部样本约三分之二。
- 2 分钟　沿右侧复算输入与执行。1,102 个合法串在两种布局中执行 2,204 次，2,178 个非法串执行 4,356 次。核对相加是否为 6,560。
- 1 分钟　回到结论。脚本核对了成功结构、失败返回、游标和重编码。有限枚举不能证明任意长度的模型正确性，也不代表网络流量通过率。

结绳《技术文档设计规范》v1.5  ·  check_model.py 复算。字母表为 {00, 01, 02}，长度从 0 至 7，含空串。

[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)

把需要比较的分布放在左侧主图。右侧解释分母与执行口径，底部明确外推边界。

[参考布局原页](https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/12_eval_user_study.svg)