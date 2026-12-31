# NEWNAS · 输入闭包与有界映射

**第三阶段 · #7 · 同版依赖已修复，完整输入编译通过。** [独立快照](../../../examples/README.md)仍为 2.2.0 / v6。以下 NewNAS v0.5 条款标号来自 Schema。未取得独立协议原文，不能据此完成 A1 或 A4。

## 输入缺陷与修复

[首次失败](https://github.com/odango-chan/jiesheng-codec/actions/runs/52878337536/job/163700615783)时，上下行均缺少 ExtendedProtocolDiscriminator。固定提交 b29c833f 的[入口](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_newnas.proto)只导入了选项和 5GMM 公共类型。最初的临时枚举见证仅用于定位问题，描述符摘要为 `372d8d3d7e430bee6b98f7f223581501416885f8ff9b575b3cbd335a8c317b14`，覆盖 37 个选项。

[修复](https://github.com/odango-chan/jiesheng-codec/commit/b92f1251f472c7076ba2f3325d2ba596f1c61323)按原始字节引入同一提交的[完整 5GSM 公共文件](../../../examples/NEWNAS/schema/nas_5gsm_common.proto)，[入口](../../../examples/NEWNAS/schema/nas_newnas.proto#L10)仅增加直接导入。未变更协议字段、规则或 v8 快照。使用[固定摘要](../../../experiments/poc/phase3/pins.json)和[配套依赖](../../../experiments/poc/nas-rc1/requirements.txt)，在仓库根以全新 Python 3.14 进程运行 `python -B experiments/poc/phase3/check.py NEWNAS`。

[检查器](../../../experiments/poc/phase3/check.py)仅在负控中移去该依赖和导入，核对原入口 SHA-256 及第 56、185 行同时失败且无描述符输出。正向检查直接编译仓库文件，核对直接依赖、枚举来源、两处字段类型和生成对象的 EPD 126 往返。[真实编译记录](https://github.com/odango-chan/jiesheng-codec/actions/runs/52879705877/job/163705141685)保留原始日志。

## 修复后的描述符

libprotoc 35.1 / protobuf 7.37.1 下描述符 SHA-256 为 `29131f6a117f0821343d1287800e99e201964328c32f39e29bc46edb75d0985a`。注册表选项摘要保持 `20d19036a647194d869f389f457012153315a22d8e9027d86b331c34fa49c85c`。[选项检查](../nas/nas-schema-mapping.zh-CN.md#phase3-delta)保留 38 个宿主的 38 个选项。496 个规则编号中 8 个为 NEWNAS 专属，其余 488 个属于共享清单。入口源码的 8 个消息类型共 28 个字段。

| SourceContract | CoreSyntax 与候选 ProfilePlan | 范围或反例 |
|---|---|---|
| §§3.1–3.2，上下行 #1–4 | 直接映射。C2 顺序组合四个 C1 八位组。EPD 7E、完整 00、E1 或 E2、Message ID。 | 四位安全头会改变边界。排除保护封装。 |
| §3.3，上行 #5–7、下行 #5–6 | 四条条件规范化为五个双向 C4 守卫。按所属消息及字段匹配。 | ID 1 允许能力和上行 OS 类型，ID 2 允许 AP。允许出现不能推出必须出现。 |
| §§4.2–4.5，三个单字节 IE 和 AP | C3 定界值。AP 的十六进制标签 71 采用 TLV-E。C6 消费一项或多项直到父区结束。 | 每项推进 4 + L 个八位组。短尾不能作为后继。 |
| §5.1，Entry #1–6 和 Body #1–5 | C1 类型、C3 双字节长度、C4 用同级键 256/512/768/4096 选择 intent/dialog/service/error、C2 正文。仅值域委托，C1 保留原始字节。 | L 计算 1 + 2 + 1 + 2 + 载荷八位组。载荷在本项终点截止。不推导回调或重组。 |

长度检查使用相对 AP 值起点的半开八位组区间。两项长度为 7 和 8 时，载荷区间为 [10,11) 和 [21,23)。父区长度 22 时失败。L = 5 容不下固定正文。单项载荷在双字节外层长度下最多容纳 65,525 个八位组。此数仅表示容量。键 257 在本见证之外。

Profile 评审者仍须独立核对 OI-01 至 OI-07（存在性、OS 编码、标志、重组、空载荷、未知 ID 和上限）、未知选择值、恢复和收发行为。编译评审者在接受计划前须核对全部嵌套引用、逆向覆盖、错误顺序和预算。编译测试和长度投影均不能证明可执行符合性。
