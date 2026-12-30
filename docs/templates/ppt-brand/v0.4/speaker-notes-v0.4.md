# 结绳技术汇报设计规范 v0.4
每节对应同号幻灯片。分段时间供试讲参考。

## 01  结绳技术汇报设计规范

- 封面使用结绳标识的两条交织折带。先看版式和色谱，再用协议消息与验证结果检查呈现方式。

结绳《技术文档设计规范》v1.5  封面与品牌标识

[guide.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/guide.tex)
[brand-assets/lockup.pdf](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/brand-assets/lockup.pdf)

## 02  目录

- 选用规范时可以直接跳到相应页。讲设计时先看第 3 页和第 5 页，讲技术细节时从第 8 页进入。

结绳《技术文档设计规范》v1.5  第 1–25 节及附录 A

[guide.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/guide.tex)

## 03  从 40 字版心到宽屏页面

- 1 分钟　把标题、图题、正文第一字和来源线从上往下对齐。请听众指出其中哪一项在翻页时最容易漂移。
- 2 分钟　算一次版心。960 减去两侧各 26 得 908。扣掉 20 的栏距后，每栏 444。444 除以 10.5 得到约 42 个全角字。它和 A4 版的 40 字行长接近。
- 2 分钟　设想一张表有六列。若最宽的表头和数值连同内边距共占 600 磅，就让它跨栏。图和解释也可以按 540 与 348 分配，仍保留 20 磅间距。
- 1 分钟　让读者遮住右栏。若左栏已经给出证据，右栏可以说明边界。如果两侧要不断交叉查找，改用单张通栏表。

结绳《技术文档设计规范》v1.5  第 1–4 节。下列页边距、栏距与位置为演示版取值，单位为磅。

[layout.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/layout.tex)
[jiesheng40.sty](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/jiesheng40.sty)

## 04  字号层级与中英混排

- 1 分钟　观察标题与分区标题。24 磅和 13 磅建立层级后，正文不需要逐句加粗。
- 2 分钟　从左侧标题样张读到图注。对照三行相同的字段说明，比较字母、数字 0 与大写 O，以及标识符的下划线。8 磅用于需要近读的图内细节，正常叙述留在 10 至 10.5 磅。
- 2 分钟　将长路径换成稳定的短标识符，在图下给出完整路径。英文换行时保留字段名、数字与单位，别把图号拆开。
- 1 分钟　核对缩放。若 9 磅图缩到原宽的 80%，最终只有 7.2 磅，应增加图宽或拆图。

结绳《技术文档设计规范》v1.5  第 2–4 节。以下字号以宽屏成品为准，LaTeX 用 bp，PowerPoint 用 pt。

[layout.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/layout.tex)
[jiesheng40.sty](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/jiesheng40.sty)

## 05  二十色的分工与取值

- 1 分钟　先看第一排。标题用苍黛，正文用墨色，图注用烟灰。拿掉所有示例色块，页面仍然应该有清晰的阅读层级。
- 2 分钟　按图表系列一行，从苍黛和赭石开始，第三组再加竹青。苍黛同时承担标题和第一组数据，所以 20 个色值可以服务于更多角色。
- 2 分钟　比较赭石与沉赭、竹青与深竹。大面积标记改成小字后，颜色需要加深。请在下方找出给错误、警告和代码字面量使用的颜色。
- 1 分钟　把页面换成灰度。色块下的名称、色值和用途使选色仍可复核。深底三色只用于墨色背景。

结绳《技术文档设计规范》v1.5  第 5–8 节及品牌色谱。色值使用 sRGB，状态与文字的白底对比度见下一页。

[colour.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/colour.tex)
[brand-palette.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/brand-palette.tex)

## 06  小字对比度与六种状态

- 1 分钟　把白底上的 8 磅标签和图中的大面积色块分开看。两者承担的任务不同。浅线可作为辅助，但关键边界必须有足够对比。
- 2 分钟　比较两对颜色。竹青和赭石都能在白底上传达图形信息，但单独用来排小字低于 4.5。切到素纸底后还要重新算。
- 2 分钟　假设收到 7E 00 58 78。前三个字节通过头部检查，载荷尚未检查时标待验。若完整消息止于 78，长度字段缺失，结构检查才失败。若连完整输入也未提供，就标未知。
- 1 分钟　遮掉颜色，仅凭字段名、编号和文字判断两条消息。指出预期拒绝和检验本身失败的区别。

结绳《技术文档设计规范》v1.5  第 5–8 节。按未舍入的相对亮度比判断，表中保留两位小数。

[colour.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/colour.tex)
[brand-palette.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/brand-palette.tex)

## 07  什么时候值得保留一张表？

- 1 分钟　请听众从四个字节里判断有几种合法的长度组合。类型与长度各占一个字节，值可以为空。
- 2 分钟　指向第一行。值长为二时，除长度字节以外的三个位置各有三种取值，得到 27 种。第二行是两个空值项，只有类型字节自由，得到 9 种。
- 2 分钟　把问题换成查找所有长度上的接受率。若用同样的字节图列出所有字符串，听众很难回查。翻到第 13 页，对照长度 4 的 36、45、44.4%。
- 1 分钟　回看当前页，说明何时需要把逐行数据放到附录。若必须跨页，重复表头、编号和单位，完整保留每条记录。

结绳《技术文档设计规范》v1.5  第 4 节。示例为简化 TLV 列表。第 13 页保留按长度分组的完整数据。

[layout.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/layout.tex)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)
[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)

## 08  从字节带到位域，怎样标出共享边界？

- 1 分钟　指向消息头的三个字节。7E 是扩展协议鉴别符，第二字节由两个半字节组成，58 决定消息类型。先找出头部结束的位置。
- 2 分钟　让听众比较偏移 1 与偏移 2。画成两格整字节会把 58 错移一位。检查位号 5 和 4 之间的边界，解释这里的竖线为何必须保留。
- 2 分钟　追踪外层标签 78 与两处 00 04。NAS 的长度指向随后四字节，EAP 长度从 Code 开始计数，两个范围在本例恰好相同。
- 1 分钟　把父区间终点从 10 改成 9。检查值区少了哪一个字节，说明为什么不能借用外面的字节。

结绳《技术文档设计规范》v1.5  第 9–11 节。以明文 5GMM 消息为例，偏移从 0 开始，位号从 8 到 1。

[protocol.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/protocol.tex)
[guide-plates.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/guide-plates.tex)

## 09  代码清单与边界反例

- 1 分钟　先说明模型。从这里开始，头部只有一个类型字节和一个长度字节。若沿用上一页的双字节长度，后面的每个计算都会改变。
- 2 分钟　逐行追踪代码。第 2 行保证有两个头字节，第 4 行才访问长度。第 5 行只用剩余空间比较，第 7 行在通过检查后计算终点。
- 2 分钟　用 01 02 AA BB 逐项代入。右端点为 3 时，只剩一个值字节，函数返回 None。右端点为 4 时，值区刚好完整。
- 1 分钟　请比较两个版本的同一行。代码高亮只承担词法分类，错误条件放在代码外解释，避免用红色把普通 return 标成异常。

结绳《技术文档设计规范》v1.5  第 12–16 节及 check_model.py。变量 p 为当前游标，e 为父区间的右端点。

[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)
[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)
[tokens.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/tokens.tex)

## 10  公式、证明与适用范围

- 1 分钟　固定父区间和半开区间约定。读者需要区分缓冲区长度、父区间终点、当前游标。父区间可以短于整个缓冲区。
- 2 分钟　从式 1 顺推到式 3。先检查头部，再读长度。把长度上界代入终点公式，得到不越界和最小进展两项结论。
- 2 分钟　令入口为 1、游标为 4、终点为 10。将长度分别设为 0、4、5，按三个游标落点核对。最后一项即便底层缓冲区还有可用字节，也不能读取。
- 1 分钟　解释为何单步安全不足以证明失败原子性。若把完成项立即通知外部，之后清空列表不能撤回通知。

结绳《技术文档设计规范》v1.5  第 13–16 节。以下性质仅用于简化 TLV 模型，假设偏移量可表示且内存充足。

[bounded.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/bounded.tex)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)
[new-chapters.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/new-chapters.tex)

## 11  流程图与回滚路径

- 1 分钟　从入口开始。调用方交给列表解码器的是半开区间 [s, e)。把 x 初始化为 s，暂存列表为空。请听众先找两个双框。
- 2 分钟　用 01 00 02 走第一圈。长度为零，单项仍然向前推进两字节，回到判断点。若 e 为 2，列表可以提交。若 e 为 3，末尾只剩类型字节，读取长度会越界。
- 2 分钟　再看 01 02 AA。头部完整，声明长度超过可读的一个字节。两条失败路径都清空暂存项，返回入口。指出失败发生的位置和对外返回的位置可以不同。
- 1 分钟　遮住颜色，只看箭头、条件和双框复述流程。请听众判断为什么回到循环入口仍然用实心箭头。它表示下一次动作。

结绳《技术文档设计规范》v1.5  第 17–25 节。示例沿用简化 TLV 模型，类型和长度各占一个字节。

[review-diagrams.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/review-diagrams.tex)
[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)
[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)

## 12  时序图与泳道图

- 1 分钟　先读左图的两个端点。AMF 向 UE 发出一条鉴权拒绝消息。指出消息名称、方向和三个字节，区分协议拒绝与读取失败。
- 2 分钟　读右图，从调用方依次进入列表解码器和单项读取器。输入是 01 00 02，第一项读完但仍留在列表内部，下一项只有一个字节。
- 2 分钟　逆着两条开口箭头回到调用方。单项读取器报告当前位置无法继续，列表解码器丢弃第一项，然后向调用方返回入口 0。讨论如果第一项已经写入外部回调会怎样。
- 1 分钟　用下表做选图练习。组件归属、字节流、跨端消息、调用顺序、状态转移、错误责任和证明依赖各需要什么信息？

结绳《技术文档设计规范》v1.5  第 17–25 节。左图为 NAS 鉴权拒绝消息，右图为独立的简化 TLV 调用示例。

[review-diagrams.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/review-diagrams.tex)
[protocol.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/protocol.tex)
[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)

## 13  简化 TLV 的 6,560 次解码均与独立判定一致

- 1 分钟　先请听众区分输入串数和执行次数。字母表只有三个字节，长度上限为七。空串也在域内。每个输入串放在两种底层布局里，所以执行次数翻倍。
- 2 分钟　看左表。长度为二时只有长度字节为零的三种串可以接受。长度为四时，可以是一项带两个值字节，也可以是两项空值。分别有 27 和 9 个串，合计 36。
- 2 分钟　对照右侧布局。所有前后缀都在父区间外。对于 01 00 02，第一项成功后只剩一个字节。即使有 FF 后缀也不能补读长度，返回游标应为 1。用不同切分直接判定输入，成功时再回编码。
- 1 分钟　追问这批数据能排除哪些错误。偏移和尾部保护覆盖了两种具体布局。它们不能证明所有长度、全部偏移或生产实现正确，接受率也不代表真实网络的通过率。

结绳《技术文档设计规范》v1.5  第 13–16 节。依据 check_model.py 复算，各行以输入串为单位。百分比按行计算，保留一位小数。

[proof.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/proof.tex)
[bounded.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/bounded.tex)
[check_model.py](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/check_model.py)

## 14  交付前怎样复核一页技术汇报？

- 1 分钟　以第 13 页的标题为例，请另一人读完后复述结论。检查他是否把 6,560 次解码误解成 6,560 个输入，若有误解就把分母移到标题下第一行。
- 2 分钟　逐一核对页面上的六项。在最终显示尺寸下找最小图字，检查一对容易混淆的颜色，沿着错误箭头读到入口，再复算接受数和拒绝数。
- 2 分钟　按两种交付方式演练一次改稿。在可编辑稿第 13 页修改表格中的单元格和图内文字，确认对象可以单独选择。归档版检查字体、截断、页码和来源。把文字改动同步到共用稿。
- 1 分钟　最后试讲并计时。过长时把独立议题移到下一页，过短时补齐一组真实对照或合并重复的页。不要用减小字号来延长单页讲解。

结绳《技术文档设计规范》v1.5  第 1–25 节。双端交付方式及每页讲解时间为演示版建议，封面和目录除外。

[guide.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/guide.tex)
[layout.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/layout.tex)
[review-diagrams.tex](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/review-diagrams.tex)