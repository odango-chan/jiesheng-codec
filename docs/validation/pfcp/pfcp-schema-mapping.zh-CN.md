# PFCP Schema 映射与通用合同复用

<a id="inputs"></a>

## 目标与输入

[第四阶段 #8](https://github.com/odango-chan/jiesheng-codec/issues/8) · **进行中**。首轮检查两种结构能否由现有语言直接声明，以及哪些接收策略必须按协议重新绑定。

[TS 29.244 V19.5.0](https://www.etsi.org/deliver/etsi_ts/129200_129299/129244/19.05.00_60/ts_129244v190500p.pdf) · Release 19 · ETSI TS 129 244 V19.5.0 (2026-03) · N4 · [RC1 a3561bf5](https://github.com/odango-chan/jiesheng-codec/commit/a3561bf5e01bfa77fcb71779a4722d547c0aeb0c)

按下表条文建立 A0 来源与 A1 要求。用独立编写的两个受限 RC1 示例检查 A2 声明和 A3 组合。它们没有上游 PFCP Schema 身份。会话示例仅取建立请求的 Create PDR 子序列。未覆盖完整会话请求、全部 IE、会话状态或厂商载荷。

[heartbeat.proto](../../../experiments/poc/phase4/heartbeat.proto) · [pdr.proto](../../../experiments/poc/phase4/pdr.proto) · [core/options.proto](../../design/generic-codec/fixtures/layered/core/options.proto) · [16a090fd](https://github.com/odango-chan/jiesheng-codec/tree/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4)

复用依据为[语言](../../design/schema/language-design.zh-CN.md)、[编码规则](../../design/schema/encoding-rules.zh-CN.md)、[语义合同 §§4.2–4.7](../../design/schema/semantic-contracts.zh-CN.md#closure)及[编译设计](../../design/schema/compilation-design.zh-CN.md)。表中“直接”指已有声明及合同，“参数”指需固定使用位置策略，“待核”指仅有候选或缺少证据。“计划”列给出必须保持的操作，尚未生成生产计划。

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

[check.py](../../../experiments/poc/phase4/check.py) · [Actions 52914180007](https://github.com/odango-chan/jiesheng-codec/actions/runs/52914180007) · [pfcp-descriptors](https://github.com/odango-chan/jiesheng-codec/actions/runs/52914180007/artifacts/18308023783)

两个描述符闭包独立编译。脚本检查四张表、六条有类型的行及受限出口，静态核对选项，再以有限算术和序位示例核对下列预期。工件包含各自摘要。有限检查不执行 Load、Decode 或 Encode。

- H 的最小结构示例为 `20 01 00 0c 00 00 01 00 00 60 00 04 01 02 03 04`。总长 16，L=12。维持子项跨度，父区可用长度为 11 时越界，13 时余 1。若时间戳值长也增至 5 且有扩展字节，13 可恰好耗尽。没有时间戳时退出检查失败。
- G 的 PDI 值为 5，完整 PDI 为 9。Create PDR 内容为 6 + 8 + 9 = 23，含头 27。三个子项的六种排列均恰好耗尽。将 PDI 值边界改为 4 或 6，子项不变，则越界或残留。第二个组重新接受首个 ID。同组额外 ID 不能补缺失的 PDI。
- 沿用[编码规则](../../design/schema/encoding-rules.zh-CN.md)的 13 字节反例，6+7 成功，6+8 越界，6+6 残留。它只检验跨度，不能当作 Create PDR 合法样本。

### 与第三阶段的差集

| 已审依据 | 本轮复用及差异 |
|---|---|
| [M–U1 与 #28](../nas/nas-schema-mapping.zh-CN.md#phase3-delta) | 沿用所有权、使用位置定界和正进展。PFCP 独立指定两个 16 位前缀及长度起点。NAS 的 LV/LV-E 裁决和列表上限不迁移。 |
| [NAS 接收](../nas/nas-schema-mapping.zh-CN.md#nas-acceptance)与[出现合同](../../design/schema/semantic-contracts.zh-CN.md#receive-policy) | 沿用先定界后排名和局部回滚。PFCP 需分别绑定可重复、超额、意外项和响应例外。 |
| [NEWNAS AP](../newnas/newnas-schema-mapping.zh-CN.md#candidate-v05)与[支持范围](../newnas/newnas-schema-mapping.zh-CN.md#phase3-exit) | 沿用键所有权和父区检查。PFCP 的分组由所在表决定，企业键在框内。AP 掩码和跨消息约定均不沿用。 |

**首轮判断。** 两个投影能直接使用 C1、C2、C3、C4、C6。未发现必须新增语法或改写通用合同的反例。下一步先用零长度和意外项补充双向见证，再核会话头及委托边界。按[现行分层](../../verification/formal/formal-verification.zh-CN.md#assurance-layers)，A4 尚待按同一范围比对独立要求及实际声明，A5 准入和 A6 两步编译保持仍待验证。未计物理计划规模，未开展 A7、A8 或互通验收。
