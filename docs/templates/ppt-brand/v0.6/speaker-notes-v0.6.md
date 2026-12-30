# 结绳 NAS Codec 技术评审样页 v0.6
每节对应同号幻灯片。分段时间供试讲参考。

## 01  同一条 QoS 规则，先删后改会拒绝，先改后删会提交

- 1 分钟　给出前提后先遮住结论。两条报文的头部和长度完全相同。请先判断能否按 QRI 合并两项。
- 2 分钟　在 7A 后找到 00 08，两条四字节规则都指向标识 1。每条规则的 00 01 表示一个操作字节，40 是删除，C0 为修改且不改变过滤器。这是原始解码证据。
- 2 分钟　走第一条路径。删除先在暂存状态生效，接着修改时已找不到目标。a8 的模式条件成立，拒绝并撤销前一步。第二条先修改已有目标，再删除，最后提交。
- 2 分钟　改一个条件。若目标原为默认规则，删除触发 a4，原因同为 83 但动作是释放。若删除的目标原本不存在，a11 可以在其他检查通过时幂等成功。
- 1 分钟　解释证明义务。Codec 只保留证据和顺序。a5、a7 和最终集合检查需要的状态不同，不能在解码阶段把同一 QRI 的操作压成一项。

R 提案  ·  TS 24.501 V19.6.2 §§6.3.2.3–4  ·  q-r-procedure.csv  ·  NI-P16、NI-P17 待证

[docs/validation/nas/nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md)
[docs/validation/nas/q-r-procedure.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/q-r-procedure.csv)
[docs/design/schema/semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/semantic-contracts.zh-CN.md)
[docs/verification/formal/formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

版式　D 状态与时间 + H 并行验证。先比较原始字节，再比较同一初始状态下的暂存结果。

## 02  计数矛盾先于尾部错误，恢复位置也不是首错位置

- 1 分钟　找出 7A 声明的五个值字节，再用内部规则的 00 02 划出 C1 与 50。两处长度都合法，错误来自控制值。
- 2 分钟　将 C1 拆成 110、0、0001。最高位从零计，偏移 10 的第五位是 84。控制字节读完后才能确认矛盾，此时已检查前缀结束在 11。
- 2 分钟　在本可选使用位置，按已证实的 7A 终点 12 恢复。50 作为并发证据保留。旧 P 引擎给出局部偏移 5，不能直接和绝对坐标相减。
- 2 分钟　比较两次资源失败。控制字段预扣失败时没有计数证据。若后续恢复消耗失败，诊断可以保留，但不得发布部分结构或对外游标。
- 1 分钟　把样本扩展到两方向、两个 DQR、十五个计数和五种后缀。保留优先级和下行零 QFI 是附加证据，不能与 300 相加，也不能据此虚构实际过滤器。

Q 提案  ·  p-q-adjudication.csv  /  tail~U-0-1-50  ·  TS 24.501 §9.11.4.13  ·  偏移按字节，位锚点从最高位起算

[docs/validation/nas/p-q-adjudication.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/p-q-adjudication.csv)
[docs/validation/nas/nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md)
[docs/design/schema/semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/semantic-contracts.zh-CN.md)
[docs/verification/formal/formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

版式　A 多层对齐 + E 故障复盘。按原始字节、位域、读取次序和资源失败四层展开。

## 03  ePCO 首单元可以局部忽略，后继仍能改变结果

- 1 分钟　指出两条消息的 7B 和外层长度。只看 0032 和 78 会丢失方向以及内部长度字段宽度。假定接收方支持图中八种标识。
- 2 分钟　上行 0032 作为指示，本不应携带内容。省去 78 后仍保留指示。下行把 78 的选择值 8 解释为备用，优先使用明确的忽略处置。此顺序是项目解释。
- 2 分钟　再看同一个 0001 00。上行空请求可用，下行需要 16 字节 IPv6 地址。在原输入下两条消息的通用视图不同，不能把首单元动作当成全部结果。
- 2 分钟　复算矩阵。32 个首单元有 17 个直接省略，其余 15 个中有 4 个还被下行后继改变。修正下行后继，恢复的是 0032/78、0041/78 和两个 0056。
- 1 分钟　视图中保留 ePCO 不代表过程接受，也不授权发送原本被忽略的字节。区分发送义务、接收端投影和外部过程。

Q 提案  ·  TS 24.008 §10.5.6.3A、表 10.5.154  ·  TS 24.501 §9.11.4.34  ·  下行 ECS 的检查顺序为待评审解释

[docs/validation/nas/p-q-adjudication.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/p-q-adjudication.csv)
[docs/validation/nas/nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md)
[docs/design/schema/semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/semantic-contracts.zh-CN.md)

版式　A 多层对齐 + G 组合拆解。上下行共用颜色语义，局部处置与最终投影分开阅读。

## 04  Relay Key Request 的两种长度解释在 37 例上报错不同

- 1 分钟　区分物理容量和语义允许值。24.501 消息表的第六列是资料性长度。宽度需要独立裁决。在 V18.14.0、V19.6.2 和 V19.8.0 均能看到同类冲突。
- 2 分钟　按 LV 和 LV-E 分别从偏移 4 读取。LV 读出零，LV-E 读出 33。展示为什么同一载荷在两种解释下触发不同检查。
- 2 分钟　沿 UIT 为零的路径展开。先扣掉 20 个固定八位组，再从剩下的 13 个中读取内层长度 01 02。258 远大于可用 11。样本末尾再追加一个字节也不改变子区间。
- 2 分钟　对照 37 行记录。前缀截断分别发生在长度和正文，三条完整父区间在身份内部失败。诊断中的 13 是局部报告值。原 LV 的负一也不代表绝对位置。
- 1 分钟　只声明有限回放结果。另有 21 个八位组的不透明值定向探针证明两种格式存在单边成功。相同的拒绝结论不能证明错误等价，S 的建议也没有取消规范冲突。

S 提案  ·  TS 24.501 V19.6.2 §§8.2.34.1、9.11.3.89  ·  r-s-relay.csv  ·  NI-P22、NI-P23 待证

[docs/validation/nas/nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md)
[docs/validation/nas/r-s-relay.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/r-s-relay.csv)
[docs/design/schema/encoding-rules.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/encoding-rules.zh-CN.md)
[docs/design/schema/compilation-design.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/compilation-design.zh-CN.md)
[docs/verification/formal/formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

版式　B 同源分支 + E 故障复盘。上面切换解释，下面放大内层边界，右侧核算诊断分组。

## 05  两个子项各需 4 字节，父级峰值为什么是 7？

- 1 分钟　给出父级持有量、子峰值和子返回保留量。只计算同时活跃的字节。子调用内部曾用过的每个字节不一定都要保留。
- 2 分钟　沿五个快照追踪归属。A 峰值时父级加 A 共 6。A 返回后有 1 个字节还要留给父级，因此 B 开始前的基线是 3。B 峰值时合计 7。
- 2 分钟　若只取两个子峰值中的最大值再加父级，会丢掉 A 的保留结果。简单求和又会把两个不同时存活的峰值叠加。比较限额为 6 和 7 的效果，假设其他预算充分。
- 2 分钟　若 A 获准省略，数据保留量归零，但仍需另计诊断证据。若后续失败，释放暂存结果，不能抹掉已经消耗的工作量和达到的高水位。
- 1 分钟　说明实验限度。合成调度与穷举树检查具体组合，并不构成任意高度的证明。向任意深度推广还需良基进展和逐次预扣一致性。

R 提案  ·  semantic-contracts §嵌套作用域的成本  ·  NI-P19 待证  ·  单位为逻辑活跃字节，非实测堆占用

[docs/design/schema/semantic-contracts.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/semantic-contracts.zh-CN.md)
[docs/validation/nas/nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md)
[docs/verification/formal/formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

版式　C 连续快照 + D 时间轴。以每个仍存活的字节为一个方格，在第二次调用前核对哪些归属尚未释放。

## 06  427 个 IE 使用位置中，哪些长度限制可以继承？

- 1 分钟　先区分 177 个 IE 类型和 427 个消息中的 IE 使用位置。每个位置都有下限和上限两个候选项，合计 854 个端点。
- 2 分钟　S 基线可继承下限 407 个、上限 390 个。三处上限修正后可继承 800 个。剩余的 54 个端点落在 48 个使用位置，说明有 6 个位置同时保留上下限。
- 2 分钟　逐项复算 T 分类。可继承 21 个均为 EAP 上限。角色类有 6 个下限及 10 个上限。方向类三个都是 NSSAI 上限。暂留和放宽类各有九个和五个下限。
- 2 分钟　以 EAP、5G-S-TMSI、NSSAI 为例。区分修正类型总长换算、确定特定身份角色和发送时的条目数量限制。不能把八条发送约束直接当作接收字节上限。
- 1 分钟　目前只陈述表中候选。放宽需要合法反例和双向行为验证，暂留项仍需过程或外部合同。不能把端点的归类数量直接换算成可删除的字段数量。

S 统计与 T 实验快照  ·  s-t-endpoints.csv  ·  efc20ba  ·  T 分类为审计候选，非已批准的 Schema 变更

[docs/validation/nas/nas-schema-mapping.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/nas-schema-mapping.zh-CN.md)
[docs/validation/nas/s-t-endpoints.csv](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/validation/nas/s-t-endpoints.csv)
[docs/design/schema/type-system.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/type-system.zh-CN.md)
[docs/design/schema/encoding-rules.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/encoding-rules.zh-CN.md)
[docs/design/schema/compilation-design.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/design/schema/compilation-design.zh-CN.md)
[docs/verification/formal/formal-verification.zh-CN.md](https://github.com/odango-chan/jiesheng-codec/blob/efc20baedeb824571269781e7a7a58244f35540c/docs/verification/formal/formal-verification.zh-CN.md)

版式　I 数据复核 + B 同源分支。先把端点、使用位置和 IE 类型三个统计单位拆开，下面用三个字段做交叉核对。