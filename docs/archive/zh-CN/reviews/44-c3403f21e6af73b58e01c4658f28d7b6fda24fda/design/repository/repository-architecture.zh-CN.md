# 仓库架构设计——Python 分发包与 Rust 引擎

**状态：** 提议中的仓库架构。本文件不构成生产实现授权。  
**范围：** 源码归属、Python 分发包、Rust Workspace、绑定边界、测试、工具和 CI。  
**Codec 规范语义：** 以 [Semantic Contracts](../../../../design/schema/semantic-contracts.zh-CN.md) 为准。本文不得重新定义这些语义。

## 1. 产品交付与运行时边界

结绳 Codec 最终以跨平台 Python 库的形式交付给应用开发者。Rust 是通用执行引擎的实现语言，不是公共包接口。

建议 Python 分发包名为 `jiesheng-codec`，导入名为 `jiesheng_codec`。公共 API 以 Python 为主，并独立于内部 Rust 模块版本演进。编译扩展是私有实现，例如 `jiesheng_codec._native`。用户不应直接调用 PyO3 或 Rust API。

各层职责：

| 层 | 负责 | 不负责 |
|---|---|---|
| Python 包 | 稳定公共 API、Python 类型、易用的输入输出适配、Python 异常、包元数据 | 再实现一套 Wire/Layout 语义 |
| Rust 绑定 Crate | Python 对象/字节与 Rust Core 之间的窄转换、异常映射 | 协议专用分支或另一套 Codec 模型 |
| Rust Core | Descriptor 加载、源描述校验、CoreSyntax Lowering/实例化、Load/Decode/Encode 执行、Wire 访问、资源记账 | Python Runtime 或 Python 包策略 |
| Schema 示例 | 固定版本的协议源工件及来源信息 | Runtime 实现 |
| 测试/向量 | 独立预期字段、边界、字节、错误和资源结果 | 从被测实现反推预期答案 |

Python Facade 必须成为稳定兼容边界。即使 Rust 内部模块调整，也不应迫使用户修改调用方式。绑定层不得将 Rust 内部结构直接暴露为公共 Python 合同。

## 2. 建议的仓库目录

```text
.
├── .github/
│   └── workflows/                 # CI、Wheel 构建、发布和自动化
├── .cargo/                        # Rust Crate 共享 Cargo 配置
├── docs/
│   ├── design/
│   │   ├── generic-codec/          # 通用 Codec 规范工程设计
│   │   └── repository/             # 本仓库、包、Workspace 和工具设计
│   ├── experiments/poc/            # POC 报告和性能记录
│   ├── validation/                 # NAS、NEWNAS、PFCP 和 Runtime 验证
│   └── verification/formal/        # 形式化证明计划和专项指令
├── examples/
│   ├── NAS/                        # 固定版本 NAS Schema 快照
│   └── NEWNAS/                     # 固定版本 NEWNAS Schema 快照
├── experiments/
│   └── poc/
│       ├── rust/                   # 隔离的可行性 Rust POC
│       ├── go/                     # 隔离的 Go 对照基线
│       └── fixtures/               # 仅供 POC 使用的 Descriptor 源和工件
├── python/
│   └── jiesheng_codec/             # 公共 Python 包
├── rust/
│   └── crates/
│       ├── jiesheng-core/          # 协议无关 Codec 引擎；tests/fixtures/ 仅放 Rust 专属数据
│       └── jiesheng-python/        # 私有 PyO3 扩展
├── tests/
│   ├── python/                     # Python API/绑定测试
│   │   └── fixtures/               # Python 专属测试框架数据；不作为协议 Oracle
│   └── vectors/                    # 所有语言共同使用的一套规范跨语言向量
├── benches/                        # 生产引擎性能基准
├── tools/                          # 仓库维护和验证工具
├── scripts/                        # 可复现的开发/CI 入口
├── references/                     # 过渡目录；迁移后仅保留外部原始材料
├── Cargo.toml                      # Rust Workspace 根清单
├── pyproject.toml                  # Python 构建元数据和 Python 工具配置
├── rust-toolchain.toml             # Rust 工具链/组件
├── rustfmt.toml                    # Rust 格式规范
├── deny.toml                       # 依赖/许可证/安全策略
├── noxfile.py                      # 跨平台统一任务入口
├── uv.lock                         # 固定 Python 开发工具环境
└── README.md
```

这是目标结构，不要求现在就创建空的生产目录。生产源码目录应在设计门禁授权实施后创建。不得再把 POC 代码放回根目录的 `src/`。

## 3. Python 包与二进制分发

### 3.1 公共 Python 包

建议导入结构：

```text
python/jiesheng_codec/
├── __init__.py
├── _api.py             # 公共 Load / Decode / Encode Facade
├── _models.py          # Python 侧类型化值和结果模型
├── _errors.py          # 稳定的 Python 异常层次
├── _native.pyi         # 如有需要，描述私有扩展的类型接口
└── py.typed
```

公共 API 应暴露 Codec 生命周期和稳定的类型化输入/结果。V1 Load 接收自描述的 `SchemaSource`（DescriptorSet 及其版本化自定义 Option/Registry 合同）和可选资源限制，不要求调用方单独提供协议 Profile。源描述标识 `protocolId`、`encodingRuleId` 和所需语义合同版本。`codec.decode(binary)` 与 `codec.encode(value)` 不接收调用方提供的协议 Context。引擎从已加载 Plan 和当前操作中派生协议事实。调用方提供有界消息字节，而不是已经解析的协议事实。不得泄漏 Rust 所有权类型、生命周期、内部节点 ID 或 PyO3 实现细节。具体 Python 值模型必须在实现前与已接受的通用语义合同核对。

[公共操作](../generic-codec/rust-runtime.zh-CN.md#public-api)规定调用与结果。[绑定合同](#python-rust-binding)规定载体类型、采集、转换与释放。

### 3.2 构建后端与 Wheel 策略

当前建议采用 **Maturin + PyO3** 构建 Python/Rust 混合包。仓库根目录的 `pyproject.toml` 配置 `python-source = "python"`，扩展模块名为 `jiesheng_codec._native`。通过 Maturin 的 manifest path 指向绑定 Crate。

CI 按支持的操作系统和架构构建 Wheel。初始候选为 Linux x86_64/aarch64、Windows x86_64、macOS arm64/x86_64。具体矩阵和 manylinux 基线需要根据实际部署环境确认。

评估 PyO3 稳定 ABI（`abi3`），以减少 Python 版本专用 Wheel 数量。只有在最低 Python 版本和所需 C/Python API 确定后，才能启用。可暂按 Python 3.10 及以上进行评估，但不能视为已冻结决策。

发布门禁必须在干净环境中安装构建出的 Wheel，并运行公共 API 冒烟测试。仅在源码树中测试，不能证明 Wheel 正确包含扩展和包元数据。

## 4. Rust Workspace 与绑定边界

仓库根目录使用 Cargo Workspace，生产 Crate 放在 `rust/crates/` 下。

### 4.1 初始 Crate 划分

初始只设两个 Crate：

- `jiesheng-core`：协议无关实现。内部可按语义职责拆成 Descriptor/Source Contract、Syntax/Plan、Wire、Execution、Error、Resource 等模块，但不需要每个模块独立成 Crate。
- `jiesheng-python`：依赖 `jiesheng-core` 的 PyO3 模块，向 Python 暴露窄范围的私有扩展。

不要预先为每个构造器、协议、Wire Primitive 或 Descriptor 组件创建独立 Crate。只有依赖方向、独立复用、编译成本或所有权边界确实提出需求时，才拆分 Crate。

### 4.2 依赖方向

```text
Python 公共 Facade
        │
        ▼
私有 PyO3 扩展（jiesheng-python）
        │
        ▼
协议无关 Rust Core（jiesheng-core）
        │
        ▼
Descriptor / Schema / CoreSyntax / Wire / Runtime 内部模块
```

Rust Core 不得依赖 Python。Python 绑定不得包含 NAS/PFCP 专用逻辑。协议支持应通过固定版本 Schema/Descriptor 输入和通用合同驱动。

### 4.3 Protobuf 处理

仓库使用 Protobuf 表示 Schema/数据模型，不将 Protobuf 当作 NAS/PFCP 线上格式。Descriptor 解析、未知 Option 保留、Option 解释以及转换为 CoreSyntax，均属于通用引擎职责。

[技术评审](#descriptor-review)比较类型化描述符、临时反射与独立原始证据。POC 仅说明其样例行为。

面向运行时的 Descriptor 合同如下：

- Python `Load` Facade 接收调用方 SchemaSource 中原始的序列化 DescriptorSet 字节，并将其传给 Rust Core。
- Rust Core 在内存中解析和校验这些字节。Core 合同不接收文件系统路径，也不执行文件 I/O 或调用生成器。
- 文件获取、Schema 生成、生成产物位置、来源追溯和保留策略，统一由[目录归属与工件治理](../../../../design/repository/directory-ownership.zh-CN.md)第 3.2 节规定。
- DescriptorSet 是通用引擎消费的结构化 Schema 数据，不是 NAS/PFCP 专用生成应用代码。任何生成实现代码的例外均由目录归属政策管理，并需要单独批准。

<a id="python-rust-binding"></a>

### 4.4 Python 与 Rust 绑定评审 · #13

**V1 边界提案，未授权实施。** [公共操作](../generic-codec/rust-runtime.zh-CN.md#public-api)和[值映射](../../../../design/schema/semantic-contracts.zh-CN.md#value-bridge)规定结果。本节负责经私有扩展交接请求与结果。采用[现行验证分层](../../verification/formal/formal-verification.zh-CN.md#assurance-layers)。#13 早期以 A5 指 Python 属于历史编号。A5 负责准入，A6 负责计划对应，A7 负责原生执行，A8 负责实际安装后的 Python 边界。保留全部既有义务。

首批建议限定为启用 GIL 的 CPython 主解释器及相容的 PyO3 构建。无 GIL 构建、子解释器、解释器终止期间、跨进程移交及原生执行中回调 Python 均须另行验收。选择相容构建标签，在准入调用前拒绝不支持的组合。这是限定交付范围的提案。Python 版本、Protobuf 后端、ABI 和 Wheel 矩阵由 #14、#15 分别记录裁决。

#### 4.4.1 公共类型与生成消息

| 边界 | 所有者及类型化结果 | 转换要求 |
|---|---|---|
| Load | 调用方持有 SchemaSource 与确切的 DescriptorSet 序列化字节。返回的 Codec 持有原生计划句柄和解释器内绑定表。 | 将描述符原字节交给保真检查。禁止在 Load 前由 Python 解析再序列化。校验版本化选项、导入与注册表闭包。替换失败不发布。 |
| Decode | 调用方提供一个字节载体。不可变 DecodedMessage 持有 X、K、必需 R 与已提交的可选采集。 | 不预建 PB、字典或视图。只读子项保留所需快照所有者。不得由预期导出类反推入口。 |
| 导出 | 对生成的 Message 子类型 T，`decoded.to_pb(T)` 接受 `type[T]` 并返回 T。每次成功交付新的调用方自有对象。 | 先核对已选结果再创建 T。仅导出独立内容，初始无断言。K、R 与线缆证据留在快照。拒绝有损导出。 |
| Encode | 调用方提供相容的类型化值或生成消息，持有返回的不可变字节。 | 一次导入为稳定的原生 (X,H)，或固定相容原生值。测量和写出保持同一表示。不得把 R、格式化文档或序列化 PB 当发送请求。 |
| 格式化 | 快照及获准策略进入私有原生渲染。Python 持有独立 ViewResult。 | 保持种类、版本和状态。仅完整时交付正文。交付失败不能使原结果失效。 |

**类绑定。** 承诺 PB 支持的部署在源包中显式提供类表。Python 侧强引用获准类对象，原生侧仅接收已核验身份和字段元数据。按使用点匹配 Schema 修订、描述符及导入、语义选项、入口、字段号、类型、基数、存在性、真实 oneof 归属及角色。把类与获准生成工件及其描述符核对，不能只看全名或对象身份。等价的描述符内容不要求序列化逐字节相同。禁止按不可信输入中的名字导入类，不隐式查找默认池，不凭形状相似接纳外部同名类、动态代理或子类。PyO3 不按协议分支。

Load 检查全部承诺绑定。缺失或歧义的必需绑定导致拒绝。显式只支持类型化值的源可以不带协议生成类。后续调用不能扩大准入类型集合。相匹配的子 IE 本身不构成公共入口。另一个 Codec 只有独立准入确切绑定后才能接收旧对象。计划之间不复用旧槽号。

**先判存在，再取值。** 依据绑定区分可使用 HasField 的字段、由 WhichOneof 选择的真实 oneof、重复序列及获准的隐式标量。先检查存在性再读默认值。访问子对象本身不证明已出现。导出选中的空消息时显式置存在状态，例如在支持时使用 SetInParent。保留列表顺序与重复项。缺席和显式空不同时，可选列表使用带存在性的包装。保留 Checked 显式零，不访问共享 OutputOnly 取值器。仅在声明位置应用获准的 ImplicitAssertion 约定。PB 未分类字段或扩展只有在处置已定义且可观察时才能纳入映射。后端不能核对必需区别时拒绝该绑定。

**单文档提案。** [仅视图请求](../generic-codec/rust-runtime.zh-CN.md#single-view)在 Decode 前固定视图。候选 DecodedView 与 DecodedMessage 类型分开。前者不能取回值、导出或再次格式化。两条路径都持有输入所有者至末次读取。脱离期间准备输出不与 Python 交互。重新附着后原子交付一次结果或错误。原生文本和 Python 字符串同时存活时均计费。若采用，存根须显式给出较窄的结果类型。

#### 4.4.2 类型提示与跳转

公共门面随包交付公共类型注解和 `py.typed`。仅有私有 `_native.pyi` 不够。应用侧持有按固定输入一起生成且相互匹配的 `_pb2.py` 和 `_pb2.pyi`。类导入与存根须在同一模块路径下可解析。Load 不生成代码，通用 Wheel 不内置协议模块。生成产物遵循[工件治理](../../../../design/repository/directory-ownership.zh-CN.md)。

多入口源的 Decode 静态返回 DecodedMessage。不能靠字节在静态期选出生成类。导出时传入具体类为类型推导提供 T，运行时核对已选入口。若实参被拓宽为通用消息类，静态类型也随之变宽。Encode 可静态检查载体类别，确切准入入口及值域仍由运行时检查。

验收时，在仓库之外以干净安装包打开消费方工程。要求返回具体类型、嵌套字段可补全、拼错字段被拒绝、定义请求定位到正确的生成声明。记录解释器、检查器、语言服务、模块路径与符号。分别检查存根缺失、字段号过期及模块被遮蔽。缺失存根不能通过类型验收，但不构成线缆错误。直达原始 `.proto` 还需独立来源映射及编辑器支持，不能仅凭存根承诺。见 [NAS 对照](../../validation/nas/nas-schema-mapping.zh-CN.md#binding-cases)。

**SKILL Studio 消费方。** 编辑验收采用 [Skill Python 场景](https://github.com/odango-chan/skill-studio-next/issues/8)。在真实 VS Code 宿主中，为当前工作区和解释器关联选定 Schema 的生成模块。复用已有 Python 语言服务。在 SKILL Python 文件里检查导入、构造、直接 Encode 与类型化导出。对消息类和嵌套字段执行“转到定义”。预期定位到该修订下正确的 Python 生成声明或存根，记录 URI、范围与符号。不运行 Load 也应能补全、诊断拼写错误。再用含两个不同修订的多根工作区复测，随后移除关联。不得静默跳到另一根、残留过时符号或修改全局配置。命令行类型检查和包浏览器探针不能证明宿主行为。

Codec 提供类型化边界，Schema 发布方提供配套工件，Studio 负责发现和可撤销的工作区关联。可选的原始 Schema 跳转要求从模块、限定符号与字段号唯一定位到一致的源修订、URI 和区间。字段使用点和引用类型的定义要分开。来源过期或有歧义时停用原文跳转，保留有效的 Python 导航。Studio 集成单独验收。Load 不依赖 Studio。本轮未验证集成。[Studio 基线](https://github.com/odango-chan/skill-studio-next/blob/f997ee1598f7d28b4fa984681c4e9a0e3b3c82a0/extensions/skill-python/package.json)。

#### 4.4.3 调用边界与并发

```mermaid
sequenceDiagram
    participant P as Python
    participant B as PyO3
    participant R as Rust Core
    P->>B: Load 源、限额与类表
    B->>R: 脱离解释器后准入固定源
    R-->>B: 私有计划或故障
    alt 计划与类匹配
        B-->>P: 重新附着后发布 Codec
    else 拒绝
        B-->>P: 重新附着后报告，保留旧版本
    end
    P->>B: 用准入句柄 Decode
    B->>R: 脱离后读取稳定字节
    R-->>B: 已提交快照或故障
    B-->>P: 重新附着后交付结果或异常
    P->>B: Encode 独立提供的值
    B->>R: 脱离后对同一快照测量并写出
    R-->>B: 完整缓冲区或故障
    B-->>P: 重新附着后交付字节或异常
```

图中各操作独立。持有 GIL 时核对载体、固定所有者并导入 Python 数据。原生规划、执行和渲染时脱离解释器。其间仅使用 Rust 数据及生命期已验证的不可变切片。禁止访问 Python 对象、回调或释放其引用。所有出口均重新附着后才发布、构造 PB、交付异常及清理 Python 对象。脱离、重新附着、调用 Python 或执行析构时均不得持有引擎锁。交付失败不重试核心。

同一或不同 Codec 的并发调用仅共享不可变计划与准入元数据。每次调用独占 CallState、额度、检查点与待交付输出。采集期间调用方须排除写入或失效操作，包括 PB 子项和缓冲区导出方的别名。同步调用应保持输入稳定至返回。发现不稳定即拒绝。仅靠 GIL 不能建立此前提。合同外的并发修改不保证快照一致性。不承诺提速。

首版不设跨 Load 缓存。每次 Load 建立新版本，调用入口固定版本。附着侧包装对象在该解释器内持有所需类与输入所有者。结果或留存子项在 Codec 释放后仍持有后续读取与投影所需的所有者。末个依赖解除后释放对应所有者。独立导出物不依赖计划。不承诺即时垃圾回收。未来缓存键还须涵盖源闭包、选项、绑定、策略和限额。类引用限定在解释器内，淘汰不得影响存活版本。

#### 4.4.4 复制预算与生命期

载荷复制与对象分配分开计。按[所有者并集和分阶段峰值](../generic-codec/rust-runtime.zh-CN.md#lifetime)计入 Python 所有者、预留容量与临时重叠。下表是单次成功调用的绑定预算提案。适配器不得暗建整条消息的中间副本。

| 边界 | 绑定层工作量 | 释放与计量 |
|---|---|---|
| Load 或 Decode，确切内置 `bytes`，共 N 字节 | 暂存复制 0 次。附着侧强引用所有者直至末次原生读取。 | 按选定后端验证切片生命期。不得返回借用地址。留存 X 按[载荷规则](../generic-codec/rust-runtime.zh-CN.md#payload)处理。预算覆盖时才留所有者与受检偏移。否则发布前将合格内容复制进池。 |
| Decode，确切 `bytearray` 或以内置 bytes、bytearray 为后备的有效 1 维 C 连续 `memoryview`，格式 B，元素宽 1 | 非空窗口稳定复制 N 字节到原生侧 1 次，含只读视图。复制前拒绝其他导出方、已释放视图或跨步视图。 | 快照完成即解除缓冲导出。授权线缆采集可复用稳定分配。禁止第二份完整暂存。 |
| PB 导入或导出 | 各方向遍历一次。每个字节串出现项向目的端最多做一次适配传递。复用相容的冻结原生值。 | 单计取值器临时量、赋值器、重复对象、字符串和后端复制。禁止经 PB 序列化、字典或 JSON 中转。任何失败释放私有暂存。 |
| Encode 或 Format | 从完整原生缓冲向不可变字节传递一次，或将最终 UTF-8 转换为文本一次。 | 交付前为两份表示留空间。Python 文本存储与文档字节数分计。 |

8 MiB 后备上的 4096 字节窗口，调用方仍持有 8 MiB，暂存新增 4096 载荷字节。无须线缆证据且仅独立留存 16 字节叶时，重叠期可再增 16，随后释放 4096。整块不可变的 4096 字节输入在入口新增 0，但若为该叶固定整块，延长留存的是 4096 字节而非 16。这里只算载荷，未计对象头、空余和分配器影响。在入口、提交、交付及最后释放点跟踪实际分配次数、复制字节、存活容量峰值和剩余所有者。分配前检查长度并预留。暂存不可行则不进入核心。禁止改走摊平、分块重解码或挪用核心预留。

#### 4.4.5 异常与兼容性

采用[公共接口](../generic-codec/rust-runtime.zh-CN.md#public-api)中 `CodecError` 下的异常体系。按最早责任阶段裁决。保留操作、阶段、稳定代码、获准路径、可选位偏移和不足维度。无坐标不同于位 0。公共诊断排除原始字节、原生标识与未受控的异常链。

| 首个结果 | Python 交付 |
|---|---|
| 不支持的参数形状或非法限额 | `ArgumentError`。使用时类不匹配、来源不稳或暂存拒绝报 `BindingError`。 |
| Load 拒绝必需绑定或描述符 | `LoadError`。保留旧版本。 |
| 原生终止故障 | `DecodeError` 或 `EncodeError` 保留选定原因，含 Unsupported 和 ResourceExhausted。Checked 冲突不得越过更早拒付。规定恢复留在 R。 |
| 版本无效、证据不一致或投影被拒 | `ViewError`。正常 limited 或 unavailable 返回无正文状态。 |
| 提交后转换或交付失败 | 可报告时报 `BindingError`。不发布半成品，保留先前快照。 |

解释器中断和不可恢复的分配故障在 Codec 故障裁决之外。清理后保留仍可交付的解释器故障。Rust 重构须在各受支持构建上保持公共导入、类型关系、绑定行为、所有权、状态与结构化故障观察。[格式](../generic-codec/rust-runtime.zh-CN.md#format-decision)单独分版。验收前固定编译器、生成器、运行时后端、解释器、ABI、平台与限额，并提供[安装验证证据](../../verification/formal/formal-verification.zh-CN.md#binding-proof)。

外部约束，不指定版本 · [Python PB](https://protobuf.dev/reference/python/python-generated/) · [Presence](https://protobuf.dev/programming-guides/field_presence/) · [Typing](https://typing.python.org/en/latest/spec/distributing.html) · [memoryview](https://docs.python.org/3/library/stdtypes.html#memoryview.toreadonly) · [PyO3](https://docs.rs/pyo3/latest/pyo3/marker/struct.Python.html) · [CPython](https://docs.python.org/3/c-api/threads.html)

<a id="descriptor-review"></a>

### 4.5 Descriptor 选型与 Schema 交付 · #13 / #14

**以 42532fd1 为基线的设计评审。** 分开三项工作。在 Load 外准备工件。每个版本从原字节提取一次准入源。只在请求时转换单个 Python 值。DECIDED 指沿用的既有要求，PROPOSED 指待评审建议，DEFERRED 指已明确责任人和期限的未决事项。尚未批准生产技术栈。

**DECIDED · 证据。** 沿用[源解释](../../../../design/schema/semantic-contracts.zh-CN.md#artifact-bridge)、[编译](../../../../design/schema/compilation-design.zh-CN.md)和[工件归属](../../../../design/repository/directory-ownership.zh-CN.md)。区分确切输入、各未识别出现项的原始编码和支持选项的解释。类型化读取成功只能说明所查事实的解释。[重新序列化](https://protobuf.dev/programming-guides/serialization-not-canonical/)不能通用地判定身份。

#### 4.5.1 候选方案矩阵

以下版本用于定位核对的源码。尚未联测依赖锁。[0.16.5 清单](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/Cargo.toml)允许一系列 0.14 版本。选用前复核实际解析版本。

| 路径 | 描述符与 Option 行为 | 存储、动态能力与裁决 |
|---|---|---|
| A · prost / prost-types 0.14.3 | 读取标准 FileDescriptorSet 与已建模的来源信息。[派生解码](https://github.com/tokio-rs/prost/blob/v0.14.3/prost-derive/src/lib.rs)跳过未匹配的标签。[FieldOptions](https://docs.rs/prost-types/0.14.3/prost_types/struct.FieldOptions.html) 的 `uninterpreted_option` 无法找回已经编码的自定义扩展。 | 持有类型化图和重复容器。这条路径没有通用动态选项解析器。PROPOSED 排除单独读取，以及先经此路径再建池。 |
| B · prost-reflect 0.16.5 | [DescriptorPool::decode](https://docs.rs/prost-reflect/0.16.5/prost_reflect/struct.DescriptorPool.html)从原字节读取已定义扩展。类型化集合构造器的合同不同。[选项解析](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/build/options.rs)动态解码后重新编码。[未知变长整数](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/dynamic/unknown.rs)可变成数值。 | [文件条目](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/mod.rs)持有内部和 prost 两种表示及索引。另计[选项缓冲](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/types.rs)和[动态值](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/dynamic/fields.rs)。PROPOSED 配独立原始证据，仅用于私有 Load。 |
| C · rust-protobuf / protobuf 3.7.2 | [描述符选项](https://docs.rs/protobuf/3.7.2/protobuf/descriptor/struct.FieldOptions.html)带特殊字段。[未知字段容器](https://github.com/stepancheg/rust-protobuf/blob/v3.7.2/protobuf/src/unknown.rs)按字段号分组，保存解码数值或自有字节向量。仅凭容器不能还原跨字段顺序与变长整数原写法。 | 计入描述符图、未知项容器与所建反射池。该闭包下的动态查找、扩展定型和来源对应尚未验证。DEFERRED 由 #14 在选型前评估备用路径。 |
| D · 按固定类型目录选择性提取原始字段 | 读取已知声明时保留区间。需自行覆盖各版描述符、合并规则、嵌套限额、位置与扩展解析。 | 可省去通用池。代价是另一个解析器及等价性义务。DEFERRED 由 #14 在评审中发现 B 无法满足保真或目标上限时再比较。 |

[历史实验](../../../../../poc/benchmark-results-2026-12-28.md)从 `wire_hint` 51001 读出 `unsigned`。描述符加载 191,762 ns、动态 PB 解码加编码 706.93 ns 是演示样本上的 Rust 中位数。不能推出 Rust 分配次数、NAS 闭包开销、Python 转换开销或库排名。[NAS 对照与计量](../../validation/nas/nas-schema-mapping.zh-CN.md#descriptor-cases)。

#### 4.5.2 PROPOSED · 原始证据与临时反射池

1. 固定单份不可变输入。归一化前核算描述符长度、深度、文件、引用、选项出现数及暂存。建池可能跳过同名文件，须先校验文件身份、闭包和重复声明。固定的描述符定义必须在闭包内。[读取选项](https://github.com/andrewhickman/prost-reflect/blob/prost-reflect-v0.16.5/prost-reflect/src/descriptor/api.rs)在缺定义时可能查全局池。不得由环境状态补足缺依赖。
2. 独立索引原始选项外框，键含工件、文件、描述符路径、嵌套字段路径、出现序号、字段号、线型和受检字节区间。除值外保留键与长度前缀。仅按核验后的消息类型下钻。不透明字节不展开。切片前先检查畸形长度。单值合并前保留缺席与显式默认值、重复顺序。索引无需二次解码全部已知载荷。
3. 用同一份字节建立独立新池。每个宿主的选项提取一次。按版本、扩展宿主、全名、编号、类型和基数匹配获准目录。按声明的合并规则对照原始出现项。逻辑重复、冲突、任一深度未知 Codec 字段、未解语义或缺失必需来源均拒绝。仅独立分类为无关的元数据可连同原始证据透传。明确记录源码位置缺失。工件偏移不能冒充源码行号。
4. 按声明顺序与稳定使用点身份构建源合同。正向追至 IR 与不可变计划，反向追至源。将必需原始区间和来源移入自有存储，或按全额计留后备。计划、Python 类表及错误不得借用池句柄。尽量在发布前释放池、暂存与多余图。替换失败不发布。两次处理须保持规定的首错与计费。内部申请无法设界或故障无法对齐时不得选用。

#### 4.5.3 PROPOSED · 交付与跳转

| 责任方 | 交付物 | 关联条件 |
|---|---|---|
| Schema 发布方 | 固定源、有序包含根、导入、选项定义、注册表、生成器与参数。入口专用 DescriptorSet 与统计清单分开。 | 记录各工件确切摘要、依赖版本、Profile、选定根与支持范围。承诺源码位置时保留映射。显式核对[选项留存](https://protobuf.dev/programming-guides/proto2/#option-retention)。仅源码可见的必需执行事实须有评审过的运行时表示，否则生成失败。 |
| Python 类型发布方 | 从同一源修订生成完整可导入模块闭包，采用 [Python 类和存根输出](https://protobuf.dev/reference/python/python-generated/)。每个公共路径配套 `_pb2.py` 与 `_pb2.pyi`。安装的类型包按需携带[类型元数据](https://typing.python.org/en/latest/spec/distributing.html)。 | 记录模块、限定符号、声明类型、字段号、类身份和[运行时兼容性](https://protobuf.dev/support/cross-version-runtime-guarantee/)。核对从根可达的共享定义。入口执行元数据无须出现在生成消息类上。 |
| Codec 包 | 类型化门面、私有原生扩展及兼容记录。接收调用方 SchemaSource 和显式获准类绑定。 | 按固定交付记录核对可达字段图。同名、只有存根或成功导入均不能证明根资格。承诺的类不匹配时 Load 拒绝。Core 不生成、不查找、不访问文件系统。 |
| SKILL Python | 使用工作区解释器和实际解析的生成模块根开展[编辑验收](#python-rust-binding)。 | 分别记录运行时导入与语言服务落点。两者须对应同一修订。静态编辑不要求已加载 Codec。缺存根导致编辑验收失败，线缆处理单独裁决。 |

`--include_imports` 作用于描述符。须显式列出全部 Python 生成输入或指定相容的已安装依赖。门面的 `py.typed` 无法补齐 Schema 存根。分别映射编辑器中的 Python 名与 Protobuf 全限定名。模块或描述符身份冲突且版本不相容时，隔离环境和解释器进程。另建 Rust 池、修改 Python 导入别名或刷新搜索路径都不足以隔离已注册的类。不得静默替换存活 Codec 的绑定。

#### 4.5.4 PROPOSED · 值转换

| 路径 | 数据移动与中间所有者 | 裁决 |
|---|---|---|
| 生成 PB ↔ 原生值直转 | Load 按声明类型、字段号与使用点绑定访问。导入时先取存在性和选支，再在附着期间把活动独立值及断言分别读入 X、H。导出从 X 填充新的生成对象。 | 推荐。每次调用省去整份 PB 序列化和 Rust 动态镜像。仍有逐字段解释器工作。字节串取值器可能产生临时对象。须计后端复制与重复项创建。 |
| PB 字节 ↔ Rust 动态消息 ↔ X | 序列化、留存中间缓冲、解析及遍历。反向先建动态对象并序列化，再由 Python 解析。需要可用描述符图。 | 仅对照。解释器交互较少可能有利于某些结构。仍有缓冲写入、解析及额外对象图。取值器、隐式字段或合并已抹掉的存在性不能恢复。 |
| Rust 协议生成结构 | 重复声明模型，需要协议专用构建工件，还须映射到 X。 | 排除在通用分发之外。无法改善 Python 类型解析。 |
| 原生类型化值 | 复用相容的冻结 X。核验发送入口及所提供的断言。 | 无须经 PB 编辑时优先。格式化直接使用已提交快照。 |

直转保留重复值的下标和重复项。真实 oneof 仅访问已选成员。合成存在性不当作用户选支。脱离解释器前固定导入结果。重新附着后再构造 Python 对象。Checked 断言留到已调度的比较点。后端不能核对必需区别或未知字段策略时排除受影响绑定。禁止静默退回序列化。Rust 读取器与 Python 补全相互独立。比较耗时前先核对 X、H、故障、所有权及预算一致。

#### 4.5.5 分发决策与期限

- **PROPOSED · #14。** 沿用第 3.2 节及第 1 节包名。首轮以启用 GIL 的 CPython 分版本 Wheel 和私有 PyO3 扩展为基线。支持的消费方优先使用 Wheel。缺目标包不得以源码构建代替。五个候选平台组合与 m 个解释器次版本需要 5m 次构建。若同一 [abi3](https://pyo3.rs/main/building-and-distribution.html) 基线通过验证，每组合一份时需 5 次构建。两者都要做 5m 次安装验证。私有模块不承诺 ABI。
- **DEFERRED · #14 打包负责人在 #10 工程评审前。** 固定 Python 下限、后端与生成器范围、PyO3、Maturin、特性和依赖锁。按所需缓冲、生命期、异常和脱离操作验证 abi3。裁决 [manylinux](https://www.maturin.rs/distribution.html) 下限及链接库、Windows 构建和运行依赖、两种 macOS 架构的部署目标、是否需要可复现源码发行包。未列组合视为不支持。实验解释器不代表支持承诺。
- **PROPOSED · #15 发布前证据。** 每份 Wheel 的摘要和公共版本绑定已审源码、锁定依赖、构建参数、ABI、平台与相容合同版本。Schema 工件单独分版。版本不匹配不得发布。要求在源码树外干净安装并提供[分层证据](../../verification/formal/formal-verification.zh-CN.md#descriptor-proof)。不相容的公共变更须显式分版并评审迁移。

## 5. 测试与性能基准布局

- Rust 单元测试和集成测试跟随所属 Rust Crate。
- `tests/python/` 下的 Python 测试验证已安装或 editable 的公共包、打包和绑定边界。不得直接导入 Rust 内部模块。
- 跨语言规范向量库、语言专属测试框架夹具、来源追溯、独立 Decode/Encode Oracle、POC 夹具提升流程和测试数据 Git 策略，统一由[目录归属与工件治理](../../../../design/repository/directory-ownership.zh-CN.md)第 3.3 节规定。向量文件格式仍是独立的前置设计决策；本文不定义该格式。
- 生产性能基准在公共 API 边界和基准方法获批后放在 `benches/`。Load 与热路径 Decode/Encode 应分别测量。
- POC 测量仅属于可行性证据，不是生产性能基准或一致性证据。

生成的 DescriptorSet、Wheel、构建输出、性能临时结果和测试夹具是否跟踪或忽略，以目录归属文档为唯一依据。本文不重复这些 Git 策略。

## 6. 静态工具与配置

工具配置集中放在仓库根目录，避免多套互相竞争的配置。

| 领域 | 建议工具/配置 | 门禁 |
|---|---|---|
| Rust 格式 | `rustfmt`、根目录 `rustfmt.toml` | `cargo fmt --check` |
| Rust Lint | Clippy、`Cargo.toml` Workspace Lint 策略 | `cargo clippy --workspace --all-targets -- -D warnings` |
| Rust 依赖/安全 | `cargo-deny`、`deny.toml`、Advisory Audit | CI |
| Python 格式/Lint | `pyproject.toml` 中的 Ruff | `ruff format --check`、`ruff check` |
| Python 类型 | `pyproject.toml` 中的 Pyright | 公共包严格检查 |
| Python 测试 | pytest 和 Coverage | 单元测试 + 包 API 测试 |
| 包构建 | Maturin | Wheel 构建及安装冒烟测试 |
| Markdown | markdownlint-cli2 | 文档 Lint |
| 拼写 | typos，配少量项目词典 | CI |
| Workflow 语法 | actionlint | CI |
| Protobuf | 固定版本 `protoc` 和生成脚本 | 生成漂移/来源检查 |
| 统一入口 | `noxfile.py`（通过 Nox 执行） | `nox -s fmt lint test package ci` |

CI 可复现等级和控制措施统一遵循[目录归属与工件治理](../../../../design/repository/directory-ownership.zh-CN.md)第 3.7 节。使用 `noxfile.py` 作为跨平台任务入口，避免要求所有开发平台都安装 GNU Make。使用 `uv.lock` 固定 Python 开发工具环境。不要一次性引入所有检查器；每个工具都必须有明确的失败类型和本地执行命令。

## 7. CI 设计

按职责拆分 Workflow：

1. **docs-check.yml**：Markdown、拼写、本地链接、中英文文档一致性。
2. **rust-check.yml**：格式、Clippy、Rust 单元/集成测试、依赖策略。
3. **python-check.yml**：Ruff、Pyright、pytest、包元数据检查。
4. **wheel-build.yml**：多平台 Wheel 矩阵、安装 Wheel、运行 Python API 冒烟测试。
5. **schema-check.yml**：在 `examples/**`、生成器锁定/配置或生成脚本变化时运行；按照[目录归属与工件治理](../../../../design/repository/directory-ownership.zh-CN.md)第 3.2 节规定的工件生命周期和确定性生成要求，验证 Schema 来源与生成过程。
6. **poc.yml**：只运行可行性实验；仅对 `experiments/poc/**` 路径变化触发，也支持手动启动。
7. **release.yml**：Owner 批准后的 Tag/Release 流程。

当前 POC Workflow 的可复现等级和证据限制统一记录在[目录归属与工件治理](../../../../design/repository/directory-ownership.zh-CN.md)第 3.7 节。本文不提升其证据等级，也不授权修改 POC Workflow。

默认 PR 门禁应运行相关的确定性检查。仅修改文档时不应运行 POC 性能测试。发布前必须完成支持平台上的 Wheel 构建。

## 8. 分支与变更流程

- `main`：经过评审的稳定基线和未来发布来源。
- `dev`：长期集成分支，承载仓库设计、获准的实现工作和跨组件集成。
- 短期功能分支从 `dev` 创建，PR 目标为 `dev`。
- 只有经过评审的发布/验收 PR 才将 `dev` 合入 `main`。
- 保留现有 `design/rust-generic-codec-20261228` 分支作为 Draft PR #1 的来源。当前 GitHub 连接写入能力不提供安全的原地分支重命名；从精确评审提交创建 `dev` 可以保留 PR Head 和历史。在 PR #1 仍引用旧分支时不得删除它。
- POC PR #2 和 #4 继续隔离，待单独评审和处置。

## 9. 仍需评审的决策

1. 最低 Python 版本和支持的 OS/架构矩阵。
2. Maturin/PyO3 打包细节，以及是否适合使用 `abi3`。
3. Rust Protobuf/Descriptor 实现及未知 Option 保留保证。
4. [Python 边界](#python-rust-binding)独立评审、支持后端矩阵及目标限额实测。
5. 首个生产纵向切片后，一个 Rust Core Crate 是否仍足够。
6. 静态工具版本和 CI Job 划分。
7. Wheel 兼容性与发布策略。

不能仅因为目录方案存在就开始生产实现。通用 Codec 语义设计和仓库/包架构必须分别通过评审门禁。
