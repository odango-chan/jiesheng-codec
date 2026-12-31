# NEWNAS · 输入闭包与有界映射

**第三阶段 · #7 · 原始输入受阻，已测试导入见证。** 本文检查[独立的 2.2.0 / v6 快照](../../../examples/README.md)。下列 NewNAS v0.5 条款标号来自 Schema，尚不能独立支持 A1 或 A4。

## 复现输入缺陷

使用[固定摘要](../../../experiments/poc/phase3/pins.json)和[配套依赖](../../../experiments/poc/nas-rc1/requirements.txt)，在仓库根以全新 Python 3.14 进程运行 `python -B experiments/poc/phase3/check.py NEWNAS`。[首次失败记录](https://github.com/odango-chan/jiesheng-codec/actions/runs/52878337536/job/163700615783)。[上行](../../../examples/NEWNAS/schema/nas_newnas.proto#L56)和[下行](../../../examples/NEWNAS/schema/nas_newnas.proto#L185)的 EPD 均引用 ExtendedProtocolDiscriminator。[已导入文件](../../../examples/NEWNAS/schema/nas_5gmm_common.proto)没有定义该类型。两份源码的 Git 对象分别与 b29c833f 的[上游入口](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_newnas.proto)和[依赖](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_5gmm_common.proto)一致。[5GSM 文件](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_5gsm_common.proto)定义了该枚举，但快照未包含，入口也未导入。

**Schema Defect → 在 Load 前拒绝。** 原始全集没有可用的描述符摘要、IR 或计划。[检查器](../../../experiments/poc/phase3/check.py)要求两处诊断同时出现且没有描述符输出。仅在临时副本中，用最小测试文件导入同版本的三个枚举值。全程不使用 v8 输入。快照维护者须评审同版完整依赖及直接导入，保留来源，并在获准修正后重新验证原始路径。只增加搜索路径无法导入符号。

## 仅适用于导入见证

libprotoc 35.1 / protobuf 7.37.1 生成的描述符 SHA-256 为 `372d8d3d7e430bee6b98f7f223581501416885f8ff9b575b3cbd335a8c317b14`，注册表选项序列化后的 SHA-256 为 `20d19036a647194d869f389f457012153315a22d8e9027d86b331c34fa49c85c`。相同的[选项检查](../nas/nas-schema-mapping.zh-CN.md#phase3-delta)保留 37 个宿主的 37 项载荷。496 个规则编号中有 8 个 NEWNAS 专属编号。其余 488 个属于共享清单，不在本见证范围内。入口源码的 8 个消息类型共定义 28 个字段。

| SourceContract | CoreSyntax 与候选 ProfilePlan | 范围或反例 |
|---|---|---|
| §§3.1–3.2，上下行 #1–4 | 直接映射。C2 顺序组合四个 C1 八位组。EPD 7E、完整 00、E1 或 E2、Message ID。 | 四位安全头会改变边界。排除保护封装。 |
| §3.3，上行 #5–7、下行 #5–6 | 四条条件规范化为五个双向 C4 守卫。按所属消息及字段匹配。 | ID 1 允许能力和上行 OS 类型，ID 2 允许 AP。允许出现不能推出必须出现。 |
| §§4.2–4.5，三个单字节 IE 和 AP | C3 定界值。AP 的十六进制标签 71 采用 TLV-E。C6 消费一项或多项直到父区结束。 | 每项推进 4 + L 个八位组。短尾不能作为后继。 |
| §5.1，Entry #1–6 和 Body #1–5 | C1 类型、C3 双字节长度、C4 用同级键 256/512/768/4096 选择 intent/dialog/service/error、C2 正文。仅值域委托，C1 保留原始字节。 | L 计算 1 + 2 + 1 + 2 + 载荷八位组。载荷在本项终点截止。不推导回调或重组。 |

长度检查使用相对 AP 值起点的半开八位组区间。两项长度为 7 和 8 时，载荷区间为 [10,11) 和 [21,23)。父区长度 22 时失败。L = 5 容不下固定正文。单项载荷在双字节外层长度下最多容纳 65,525 个八位组。此数仅表示容量。键 257 在本见证之外。

Profile 评审者仍须独立核对 OI-01 至 OI-07（存在性、OS 编码、标志、重组、空载荷、未知 ID 和上限）、未知选择值、恢复和收发行为。编译评审者在接受计划前须核对全部嵌套引用、逆向覆盖、错误顺序和预算。测试文件和长度投影均不能证明可执行符合性。
