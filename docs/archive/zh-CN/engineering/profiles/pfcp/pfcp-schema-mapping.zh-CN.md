# PFCP Schema 映射与通用合同复用

<a id="inputs"></a>

## 目标与输入

[最终退出评审](#exit-review) · [第二轮裁决与声明](#delta) · [跨协议证据](#reuse)。以下首轮记录按原提交保留。

[第四阶段 #8](https://github.com/odango-chan/jiesheng-codec/issues/8) · **首轮记录**。首轮检查两种结构能否由现有语言直接声明，以及哪些接收策略必须按协议重新绑定。

[TS 29.244 V19.5.0](https://www.etsi.org/deliver/etsi_ts/129200_129299/129244/19.05.00_60/ts_129244v190500p.pdf) · Release 19 · ETSI TS 129 244 V19.5.0 (2026-03) · N4 · [RC1 a3561bf5](https://github.com/odango-chan/jiesheng-codec/commit/a3561bf5e01bfa77fcb71779a4722d547c0aeb0c)

按下表条文建立 A0 来源与 A1 要求。用独立编写的两个受限 RC1 示例检查 A2 声明和 A3 组合。它们没有上游 PFCP Schema 身份。会话示例仅取建立请求的 Create PDR 子序列。未覆盖完整会话请求、全部 IE、会话状态或厂商载荷。

[heartbeat.proto](https://github.com/odango-chan/jiesheng-codec/blob/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4/heartbeat.proto) · [pdr.proto](https://github.com/odango-chan/jiesheng-codec/blob/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4/pdr.proto) · [core/options.proto](../../../../../../tests/fixtures/language/layered/core/options.proto) · [16a090fd](https://github.com/odango-chan/jiesheng-codec/tree/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4)

复用依据为[语言](../../../design/schema/language-design.zh-CN.md)、[编码规则](../../../design/schema/encoding-rules.zh-CN.md)、[语义合同 §§4.2–4.7](../../../design/schema/semantic-contracts.zh-CN.md#closure)及[编译设计](../../../design/schema/compilation-design.zh-CN.md)。表中“直接”指已有声明及合同，“参数”指需固定使用位置策略，“待核”指仅有候选或缺少证据。“计划”列给出必须保持的操作，尚未生成生产计划。

<a id="matrix"></a>

## 独立要求到计划的映射

所有长度以八位组计。L 是对应外框中的 16 位长度，e 是其排他终点。H、G 分别指两个文件的根 Request、Projection。按右侧字段、表名或规则名可反查左侧条款。

| 来源与独立要求 | 声明位置与裁决 | CoreSyntax → 计划必须保持 |
|---|---|---|
| §§7.2.2、7.3、7.4.2.1 · 节点心跳请求类型 1。首四字节之外均计入 L | 直接 · H.version 至 kind，body.FRAME，Remainder.sequence_number 与 last。发送检查 send_spare、send_last，接收不据备用位拒绝 | C1 位组和 24 位序号，C2 顺序，C3 在第四字节后建立 e。发送只测量一次正文，根精确退出。备用位不参与接收判断，其值的公开投影另核 |
| §§7.4.2.1、8.1.2、8.2.65 · 必带类型 96，已知前段 4，旧接收者容忍扩展 | 参数 · heartbeat.timestamp，16 位键及 16 位前缀，LIMIT 1、FIRST、IGNORE_SUFFIX，require_timestamp。可选 Source IP Address 未纳入 | C4 选择，C3 先定界，C6 按完整出现排名，C1 取 32 位，C2 退出查存在。前段不完整不得跳尾。扩展仅接收时计费并记录 |
| §§7.2.3.3–4、7.5.2.1–2、8.1.2 · 至少一个 Create PDR，可多个。分组来自类型定义，接收允许换序 | 直接 · G.items → requests.create(1) → pdr.id(56)、precedence(29)、pdi(2) → pdi.source(20)。每层 END 和 require_*。叶项仅核宽度 | C6 重复纯 C4，C3 按完整子外框求和。每个父实例重置排名，C2 查必选项。不能把分组当裸值拼接，不能用固定字段顺序拒收。会话状态由外层检查，同一会话 PDR ID 唯一性未验证 |
| §§7.6.9–10、8.1.2 · 未注明可重复时仅处理首项。已知但本消息意外的 IE 需丢弃、记录并继续 | 参数 · 各单值行 FIRST。requests.create 无此限制。当前四张表的 outside 都是受限 UNSUPPORTED，尚未区分意外项、其他合法项和未知键 | C6 跳过超额项前先验证跨度。C4 补集终止不能冒充可继续的 Skip。须补逐作用域分类和错误优先级，不能让后项替代已处理首项 |
| §§7.2.1A、7.2.2.3–4 · 会话 S=1。建链时对端 SEID 未知仍占 8 字节，填零。MP 控制优先级，FO 指示后续消息 | 待核 · 未进入 G。候选为独立 S、MP、FO 位和受守卫字段。报文串由外层逐条定界 | C1/C4 读取已拥有的位，C3 在 L 内计入 12 字节头部余段。L=11 不能容纳该段。不可用 SEID 非零判断存在，不能把下一报文当尾部吞掉 |
| §§5.6.3、8.1.2 · Update PDR 中 URR ID(81) 或 QER ID(109) 可用零长度表达移除 | 待核 · 限修改位置。候选保留类型及长度，局部 CHOICE 选 EMPTY 或有值分支。先核实发送逆映射和重复项组合 | C6 保留有头的出现，C4 区分空与值。空项仍前进 4。缺席、空项、四字节数值零不能合并。删除已配置规则由会话过程执行 |
| §8.1.1 · 类型高位为 1 时 L 含两字节 Enterprise ID，禁用 10415 | 待核 · 先框住值再取 ID。L=1 不够，L=2 仅满足外框。不同企业的同类型不得共用解释 | C3 → C1 → C4 按企业及类型选路。原样字节可有界保留。解释厂商值才考虑带版次的 C10，当前不支持 |
| §§7.2.3.2、7.6.3、7.6.6–10 · 发送条件、接收方可知条件和过程状态不同。条件可选项缺失不触发相同错误 | 参数及待核 · 线缆先决条件用 WHEN，已知消息事实用分方向 CHECK。状态、日志和回包由上层负责。Heartbeat Request 有缺项与错长回包例外 | C4 只能读及时可用事实，C2 退出不能改写先前消费。组合恢复须核对分帧失败、首错、已付预算和撤销。不可捕获截断或资源拒付来继续 |

<a id="witnesses"></a>

## 正反例与复用边界

[check.py](https://github.com/odango-chan/jiesheng-codec/blob/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4/check.py) · [Actions 52914180007](https://github.com/odango-chan/jiesheng-codec/actions/runs/52914180007) · [pfcp-descriptors](https://github.com/odango-chan/jiesheng-codec/actions/runs/52914180007/artifacts/18308023783)

两个描述符闭包独立编译。脚本检查四张表、六条有类型的行及受限出口，静态核对选项，再以有限算术和序位示例核对下列预期。工件包含各自摘要。有限检查不执行 Load、Decode 或 Encode。

- H 的最小结构示例为 `20 01 00 0c 00 00 01 00 00 60 00 04 01 02 03 04`。总长 16，L=12。维持子项跨度，父区可用长度为 11 时越界，13 时余 1。若时间戳值长也增至 5 且有扩展字节，13 可恰好耗尽。没有时间戳时退出检查失败。
- G 的 PDI 值为 5，完整 PDI 为 9。Create PDR 内容为 6 + 8 + 9 = 23，含头 27。三个子项的六种排列均恰好耗尽。将 PDI 值边界改为 4 或 6，子项不变，则越界或残留。第二个组重新接受首个 ID。同组额外 ID 不能补缺失的 PDI。
- 沿用[编码规则](../../../design/schema/encoding-rules.zh-CN.md)的 13 字节反例，6+7 成功，6+8 越界，6+6 残留。它只检验跨度，不能当作 Create PDR 合法样本。

### 与第三阶段的差集

| 已审依据 | 本轮复用及差异 |
|---|---|
| [M–U1 与 #28](../../../validation/nas/nas-schema-mapping.zh-CN.md#phase3-delta) | 沿用所有权、使用位置定界和正进展。PFCP 独立指定两个 16 位前缀及长度起点。NAS 的 LV/LV-E 裁决和列表上限不迁移。 |
| [NAS 接收](../../../validation/nas/nas-schema-mapping.zh-CN.md#nas-acceptance)与[出现合同](../../../design/schema/semantic-contracts.zh-CN.md#receive-policy) | 沿用先定界后排名和局部回滚。PFCP 需分别绑定可重复、超额、意外项和响应例外。 |
| [NEWNAS AP](../../../validation/newnas/newnas-schema-mapping.zh-CN.md#candidate-v05)与[支持范围](../../../validation/newnas/newnas-schema-mapping.zh-CN.md#phase3-exit) | 沿用键所有权和父区检查。PFCP 的分组由所在表决定，企业键在框内。AP 掩码和跨消息约定均不沿用。 |

**首轮判断。** 两个投影能直接使用 C1、C2、C3、C4、C6。未发现必须新增语法或改写通用合同的反例。按[现行分层](../../../verification/formal/formal-verification.zh-CN.md#assurance-layers)，A4 尚待按同一范围比对独立要求及实际声明，A5 准入和 A6 两步编译保持仍待验证。未计物理计划规模，未开展 A7、A8 或互通验收。

<a id="delta"></a>

## 第二轮 · 空值、恢复和特殊编码

**裁决。** 受限投影可以复用 RC1。需要在使用位置指定处置。没有证据要求修改通用语言。以下结论替代首轮同项的待核状态，未列范围保持原判。

[ETSI PDF](https://www.etsi.org/deliver/etsi_ts/129200_129299/129244/19.05.00_60/ts_129244v190500p.pdf) · [SHA-256](https://github.com/odango-chan/jiesheng-codec/actions/runs/52915490101/job/163822870935) `43ff0908192aa7d0dc244a4ba5c8e5f3bafad2623c7e4562d5434c940df614ae`

[heartbeat.proto](../../../../../../experiments/poc/phase4/heartbeat.proto) · [pdr.proto](../../../../../../experiments/poc/phase4/pdr.proto) · [update.proto](../../../../../../experiments/poc/phase4/update.proto) · [session.proto](../../../../../../experiments/poc/phase4/session.proto) · [check.py](../../../../../../experiments/poc/phase4/check.py)

[b20b5f66](https://github.com/odango-chan/jiesheng-codec/tree/b20b5f66c5e848ebe4c86287e7cd010910ef282a/experiments/poc/phase4/) · [Actions 52915654161](https://github.com/odango-chan/jiesheng-codec/actions/runs/52915654161)

选择依据来自同一版 N4 条文。删除挑战显式存在，接收挑战有界恢复，两个隧道相关 IE 挑战同名标志的不同布局，厂商项挑战值域及委托边界。复用上文 M–U1、#28、#39 的前提和反例，不导入 NAS 的取值或默认动作。工件 INPUTS 固定四份源声明和原 RC1 选项。SHA256SUMS 固定四个独立描述符集和 sites.json。该索引按实际 oneof、表、行和成员反查下表的计划义务，含跳过和停止出口。它不生成 IR 或执行计划。

### Update PDR 的三种输入

§§5.6.3、7.5.4.2 表 7.5.4.2-1、8.1.2、8.2.36、8.2.54、8.2.75。只取修改请求中类型 9 的一个组，含必需的 PDR ID(56)。URR ID(81) 与 QER ID(109) 共享 Association，分别表示所关联的整组标识。示例为子项的完整十六进制字节。

| 输入 | 实际声明及外层含义 | 计划义务 |
|---|---|---|
| 没有该类型 | items 中没有对应成员。原关联不变 | C6 不产生该项。不能生成空项 |
| `00 51 00 00` | urr.length 显式为 0，payload 未设置。移除该 PDR 的全部 URR 关联 | C4 updates.urr 读类型。C1 独占 L。局部 C4 association.remove_all 选 EMPTY，仍推进 4 |
| `00 51 00 04 00 00 00 00` | identifier 已设置且为 0。保留数值，不判断该 ID 是否已配置 | association.identifier 用 L 定界，C3 包 C1 的 32 位，无第二个前缀。推进 8 |
| `00 6d 00 00` | qer 的空项只改变 QER 关联 | 同一子结构保留不同父成员身份。不能按共享类型合并 |

**Parameterized** · [单值逆映射](../../../design/schema/semantic-contracts.zh-CN.md#unit-send)。键缺失、L=0 带值、L=4 缺值及 L=1–3 短体均失败。接收 L=5 且仅有四字节可用时先报越界。五字节齐全时，旧接收者可保留四字节值并记录被忽略尾部。原 L=5 与四字节发送测量冲突，不能原样重发。明确构造新的 L=4 值可发送，不能暗改保留键。单个空项足以请求移除全部同类关联。空项和值项并存时保留顺序和类型，不推断最后一项获胜，不执行状态更新。混合命令的过程裁决在支持范围外。

### 接收恢复

| 条文和判别样例 | RC1 绑定 | CoreSyntax → 计划及责任 |
|---|---|---|
| §§7.6.1、7.6.9、7.4.2.1 · 新增可选或条件可选项与已知意外项 | heartbeat.future_optional_probe 用 32766 模拟前者，仅为测试键。unexpected_pdr_id 用已知 56。均为 RECEIVE_ONLY、SKIP | Parameterized · C4 保留行身份，C3 先验证完整外框，C6 跳到 e 并继续读 96。前者静默，后者由适配层记录错误。截断均停止 |
| §§7.4.2.1、8.2.138 · 合法的可选 Source IP Address(192) 未建模 | heartbeat.outside 为 UNSUPPORTED | Unsupported · 在完整键后停止。不是协议拒绝。不得把整个补集都当新增可选项，也不得声称支持任意未知 IE |
| §§7.2.3.3–4、7.6.10 · 单值重复、合法列表与换序 | timestamp、local_fteid 等绑定 LIMIT 1 和 FIRST。Create PDR 及关联列表不设此上限 | Parameterized · 先定界再按父实例排名。完整超额项跳过，越界不能跳。首项局部忽略后仍占位，这是 RC1 对组合情况的解释，单条重复规则没有单独证明全部错误优先级 |
| §§7.5.2.2 表 7.5.2.2-2、7.6.8、8.2.3 · PDI 内可选 Local F-TEID(21) | pdi.local_fteid 仅捕获 family、choose_dependency 两个直接退出检查。Traffic Endpoint ID 不在本投影 | Parameterized · 完整定界且语义错误才回滚该项。下一 Source Interface 仍可保留。发送错误、短体、未绑定检查、依赖缺失和预算拒付均上抛。必选 CP F-SEID 的同名 family 不能被捕获 |
| §§7.6.3、7.6.6–8 · 头部不足、长度不符、必选缺失、语义非法 | 根 Exact、C3、require_* 和 C2 检查分开。备用位不触发接收拒绝 | Adapter · 不足最短头与报文长度矛盾分别处理。请求和响应分流。保留心跳请求在缺项及 IE 长度错误中的回包例外。§7.6.8 的 Echo Request 用词不自行替换。日志、Cause、回包和重传在外层 |

### 特殊编码

| 原文及声明 | 正例与反例 | 计划义务与范围 |
|---|---|---|
| §§7.2.1A、7.2.2、7.3、7.5.2.1 · session.Header 与 Body，类型 50，限定无可用对端 SEID | S=1 仍有八字节零 SEID。L=11 越界，12 仅容纳剩余头，缺必选 CP 项。MP=1 高半字节可为 0–15，MP=0 发送高半字节为零，低半字节总发零 | Direct · C1/C2/C3。保留原位，接收仅在 MP=1 时解释优先级。FO=0 单报文。FO=1 串接和会话决策由外层处理 |
| §§8.2.3、8.2.37 · LocalFteid 与 FSeid | 标志 01 在前者取 IPv4，值长 9，在后者取 IPv6，值长 25。双栈分别为 25 和 29。两者都禁止无地址族 | Parameterized · C1 拆位，C4 先判 WHEN，C2 退出检查。前者 CH=1 不带 TEID 或地址，05 长 1，0d 另带 CHOOSE ID，长 2。CHID 要求 CH。后者固定携带 64 位 SEID。不能共享同一掩码 |
| §8.1.1 · session.vendor_probe，固定测试类型 0x8001 | L=1 不足，2 仅够企业号。10415 禁用。最短 CP 项占 17，扣除 12、17、4、2 后单报文最多剩 65500 字节，65501 越界 | Direct · C3 先框住企业号和正文，C1 保留企业号及原样 REST。其他类型如 0x8002 停止。只检查外框，未认定任何厂商数据有效 |

**Adapter / Delegate** · 同一类型须保留企业号。没有厂商值合同，未调用 C10。解释值时还需固定企业、类型、版次、值域、测量、错误、预算与事务保证。缺必需绑定在 Load 拒绝，短返回不得重试或回退。参见[§4.11](../../../design/schema/semantic-contracts.zh-CN.md#v1-active)。[#9](https://github.com/odango-chan/jiesheng-codec/issues/9) 应保持原始跨度、行身份、首错、已付费用及祖先回滚。没有新增公共 Context 或协议分支。

<a id="reuse"></a>

### 跨协议证据和退出边界

[检查结果](https://github.com/odango-chan/jiesheng-codec/actions/runs/52915654161/job/163823406446)覆盖 7 张表的 22 个行位置，包括停止行。70 组长度与值组合另加缺键，1,024 组两种标志字节与方向，512 组 MP 与末字节。PB 序列化仅核对显式存在和顺序。脚本读取选项、求值有限布尔表达式，并在给定跨度与事件上核对投影。未从二进制流产生故障，未执行生产 Load、完整编译或预算回滚。

| 能力 | NAS / NEWNAS 已验收证据 | PFCP 本轮有限见证及未覆盖项 | NGAP |
|---|---|---|---|
| SEQUENCE、嵌套、长度与边界 | NAS 使用位置、NEWNAS AP | 分组、双层 16 位定界。无任意深度结论 | 仅参考 |
| CHOICE、Selector、条件 | NAS 方向选择、AP 保留键 | 空项、位序、CH 与 CHID。过程状态在外层 | 仅参考 |
| SEQUENCE OF、重复与计数 | NAS 列表、AP 数量 | END、物理排名与 MATCH 封顶计数。未见证独立线上 COUNT 前缀 | 仅参考 |
| 未知项与恢复 | NAS 局部恢复、AP 受限停止 | 选定 SKIP、FIRST 与两项检查。未覆盖所有重叠错误 | 未验证 |
| 委托与编码规则 | NAS 有界接口，外部值域受限 | 企业外框和原样值。C10 仅有隔离合同对照，无实际 PFCP 委托 | 未验证 |

两种已审协议族各自使用原生线缆规则。NGAP 只有结构参考。BER 与 PER 均未在此验证或实现。新增协议先复用现有合同，再核使用位置参数。协议状态和外部解释归适配层或委托。无法可靠表达时显式停止。只有可重现的跨协议通用反例、影响及兼容性分析经独立评审后，才考虑 V1 扩展或 V2。

<a id="exit-review"></a>

## #8 退出评审

**技术评审通过，建议按现有范围退出。** 四份受限声明未改动。未发现需要修改 Language V1 或 Semantic Contracts 的通用反例。交给 [#10](https://github.com/odango-chan/jiesheng-codec/issues/10) 的输入是[独立条文与映射](#matrix)、[补充裁决](#delta)、[能力矩阵和扩展规则](#reuse)及下列有限证据。完整 PFCP、NGAP、BER/PER 和真实互通不在结论内。

[67838f2c](https://github.com/odango-chan/jiesheng-codec/commit/67838f2c7c14db596d9900946bf0dfd1a067f7e1) · [Actions 52917430047](https://github.com/odango-chan/jiesheng-codec/actions/runs/52917430047/job/163829232735) · [pfcp-descriptors](https://github.com/odango-chan/jiesheng-codec/actions/runs/52917430047/artifacts/18309667527) · [exit_review.py](../../../../../../experiments/poc/phase4/exit_review.py)

### 编译链与反查

按[编译设计 §§1–5](../../../design/schema/compilation-design.zh-CN.md#ld-v)和[可观察等价 §16.4](../../../design/schema/semantic-contracts.zh-CN.md#compilation-equivalence)核对。沿用 [NAS](../../../validation/nas/nas-schema-mapping.zh-CN.md#guarded-review) 和 [NEWNAS](../../../validation/newnas/newnas-schema-mapping.zh-CN.md#guarded-review) 的类型化选项与预算前缀工具。M–U1、#28 和 [#7 支持范围](../../../validation/README.zh-CN.md#phase3-review)保持原结论，不重做协议审计。

| 反查入口 | 公开工件中的对应关系 | 失败条件与裁决 |
|---|---|---|
| 声明 → CoreSyntax | 四个 `*-trace.json` 中 source 按描述符宿主保存字段、显式存在、真实组、合成组和有序选项。core 从根沿调用位置展开 C1、C2、C3、C4、C6、守卫与退出检查。行带表内下标及条款。 | 19 个类型、59 个字段、61 条字段路径、6 个守卫、19 个检查。独立按类型图展开路径，核对可达声明，禁止丢失共享调用。 |
| CoreSyntax → IR → Plan | ir.ops 以子项在前的索引记录有序边。plan.code 的 ir 回指原节点，arg 指向参数池，next 是有序相对偏移。phases 分别记录接收、测量、写出责任。 | 160 条检查器指令。禁止用物理地址排列逻辑顺序。检查越界、孤项、多余节点、错误指向和重复使用。此数不估算生产计划规模。 |
| Plan → 声明 | 从 entry 沿 next 取表行、选中成员与调用，反解 IR 和 core。以 site 区分实例，以 source 回到宿主。独立从计划拼回字段外框、选项、检查和行，与固定描述符核对。 | 508 个结构和参数变异均被拒绝。另将 URR、QER 的长度引用分别换为第二个前缀，两个错误都能独立检出。 |
| 键域和反向选择 | 7 张表、22 个原行位置。association 在两个位置实例化，合计 8 个选择位置。逐位置遍历全部 16 位键，比较线性查询与索引的原行、动作、探测深度和可写成员或 EMPTY。 | 524,288 个位置与键组合。无匹配普通行时保留全部探测。补集本身不额外收费。仅接收与受限停止没有发送逆像。这里只核键和成员关系，载荷合法性另查。 |

**保留两个失败记录。** [9fb4e5aa](https://github.com/odango-chan/jiesheng-codec/actions/runs/52917228373) 的反查器按定义合并了尚未补齐外框的两处 Association。现按来源行和使用路径分别完成还原。[1fe435d3](https://github.com/odango-chan/jiesheng-codec/actions/runs/52917309392) 的恢复检查按物理地址读出 PDI 行 20、21。C4 必须按声明先查 21 再查 20。命中 21 时错误顺序会多付一次探测。修正后保留调换两条有序边的负控。两项均为验证工具问题。既有通用合同已规定正确行为。

### 组合恢复与委托

- **接收。** 10 组 PDI 场景。假设外层已给定子区、长度和局部事件。完整的错误首项撤销本项并占用排名，超额项仍须先定界。随后可保留 Source Interface。新父实例重置排名。如果第二个父实例缺必选项，前一个的暂存值也不发布。短体、越界、未知检查和残尾分别停止。
- **发送。** 6 组 Update PDR 标识列表投影。缺键先失败，逆查询验证显式空项或有值成员。计量全部成功后才写私有缓冲。第二项返回长度不符时不交付第一项。原长度 5 与四字节值冲突仍拒绝。
- **预算。** 16 条投影共 242 个事件。[前缀检查](../../../../../../experiments/poc/phase3/prefix_review.py)在 417 个需求上升处以所需额度减一回放，比较首次拒付的动作、路径、维度和此前已付前缀。采用示例成本。未覆盖任意嵌套、完整解析器访问或实际内存分配。
- **委托。** 四份声明实际 C10 调用点为零。session.vendor_probe 保留有界原样值。在 Vendor.opaque 私有选项副本上以测试接口隔离检查[§4.11](../../../design/schema/semantic-contracts.zh-CN.md#v1-active)。缺绑定、版本不符、非私有输出、操作不全及无预留上限均拒绝。40 个有限对照覆盖收、测、写，含不足额、短返、超返、错误类型、子错误、不可核账和祖先撤销。可信报告只结算一次，不可核账保留预留上界。测试只给定接口报告与单维工作额度，没有调用厂商实现，也未把委托加入 Profile。

### 交付判断

[总分层](../../../verification/formal/formal-verification.zh-CN.md#assurance-layers)保持不变。A0–A4 以既有条文、四份声明和受限实例为界。A5–A6 增加了上述准入反例与双向结构、事件投影。工件从 protoc 描述符开始，不等同完整源码检查、生产 Load、全错误域等价或形式化证明。A7–A8 未执行。

- **#8** 的限定挑战、支持分类、双向证据及扩展规则满足技术退出条件。未解决的 Generic Gap 为零。委托提供方、会话状态、所有厂商类型及独立线上 COUNT 前缀仍按[矩阵](#reuse)列为未验证或排除。
- **[#9](https://github.com/odango-chan/jiesheng-codec/issues/9)** 应保留有序边、位置级绑定、首错与回滚，验证真实资源记账和已选委托。**#10** 可独立评审语言，无需等待 #9 全部完成。#10 还须结合 [#46](https://github.com/odango-chan/jiesheng-codec/issues/46) 的独立 NGAP ASN.1/PER 架构评估。[#47](https://github.com/odango-chan/jiesheng-codec/issues/47) 的完整 PFCP 接入与 [#48](https://github.com/odango-chan/jiesheng-codec/issues/48) 的完整 NGAP 接入均已延期，不是语言冻结前提。只有独立语言裁决 ACCEPT 且 Owner 明确接受后才能冻结。工程实施另行授权。

复核使用[工作流](../../../../../../.github/workflows/pfcp-schema-witness.yml)中固定的四次 protoc 命令和同一临时目录。生成后运行 `PYTHONPATH="$out" python -B experiments/poc/phase4/exit_review.py "$out"`。输入与描述符不一致、反解差异、负控漏检或预算前缀不符均使检查失败。核对 INPUTS、SHA256SUMS、sites.json 和 exit.json。标准版次沿用[已核摘要](#delta)。
