# 仓库架构设计——Python 分发包与 Rust 引擎

**状态：** 提议中的仓库架构。本文件不构成生产实现授权。  
**范围：** 源码归属、Python 分发包、Rust Workspace、绑定边界、测试、工具和 CI。  
**Codec 规范语义：** 以 `../generic-codec/semantic-contracts.zh-CN.md` 为准。本文不得重新定义这些语义。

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

公共 API 应暴露 Codec 生命周期和稳定的类型化输入/结果。不得泄漏 Rust 所有权类型、生命周期、内部节点 ID 或 PyO3 实现细节。具体 Python 值模型必须在实现前与已接受的通用语义合同核对。

### 3.2 构建后端与 Wheel 策略

当前建议采用 **Maturin + PyO3** 构建 Python/Rust 混合包。仓库根目录的 `pyproject.toml` 配置 `python-source = "python"`，扩展模块名为 `jiesheng_codec._native`。通过 Maturin 的 manifest path 指向绑定 Crate。

CI 按支持的操作系统和架构构建 Wheel。初始候选为 Linux x86_64/aarch64、Windows x86_64、macOS arm64/x86_64。具体矩阵和 manylinux 基线需要根据实际部署环境确认。

评估 PyO3 稳定 ABI（`abi3`），以减少 Python 版本专用 Wheel 数量。只有在最低 Python 版本和所需 C/Python API 确定后，才能启用。可暂按 Python 3.10 及以上进行评估，但不能视为已冻结决策。

发布门禁必须在干净环境中安装构建出的 Wheel，并运行公共 API 冒烟测试。仅在源码树中测试，不能证明 Wheel 正确包含扩展和包元数据。

### 3.3 公共 API 合同

公共 API 以 Python 为主。以下是 V1 概念合同，不是已经冻结的实现签名。`ProfileSelector` 标识一个 Profile 及其合同版本；`MessageSelector` 是稳定的 `MessageKey`，仅在无法从线上数据/上下文确定入口时使用。`ReadableBuffer` 的范围由第 3.6 节限定。

```python
def load(descriptor_set: ReadableBuffer, *, profile: ProfileSelector,
         limits: LoadLimits | None = None) -> Codec: ...

class Codec:
    def close(self) -> None: ...
    def decode(self, data: ReadableBuffer, *,
               context: DecodeContext | None = None,
               message: MessageSelector | None = None,
               limits: DecodeLimits | None = None) -> DecodedMessage: ...
    def encode(self, value: MessageValue, *,
               context: EncodeContext | None = None,
               limits: EncodeLimits | None = None) -> bytes: ...
```

合同：

1. `load` 是唯一公共加载操作。它接收调用方提供的序列化 DescriptorSet 字节和类型化 Profile 选择器。返回的 `Codec` 拥有一个完整、不可变的 ProfilePlan。不返回 CoreSyntax IR 或部分加载对象。
2. 当线上数据和调用上下文能唯一确定消息时，Decode 使用 ProfilePlan 的 DispatchTable。仅当所选 Profile 要求带外消息身份时，才使用显式 `message` 选择器。如果选择器缺失或存在歧义，Decode 必须产生类型化错误，不得猜测。
3. Encode 接收携带稳定消息身份的 `MessageValue`。只有执行成功后才返回完整、不可变的字节串。部分输出绝不能作为成功结果。
4. `DecodedMessage` 包含 `MessageValue`、精确的已消费 `BitCount` 和合同要求保留的信息。Octet 对齐的 Profile 可无损推导已消费 Octet 数量，不做取整。不得静默丢弃尾随输入；消费边界必须可观察。
5. `MessageValue` 是不可变、协议无关的值树。消息/字段身份使用稳定 Key，而不是展示名称。它必须保留 Absent 与 Present(default)、Choice/OneOf 分支、重复项顺序，以及 Profile 要求保留的不透明/未知数据。
6. `DecodeContext` 和 `EncodeContext` 是类型化事实容器，不是任意字符串到对象的 Map。仅当计划和当前消息已提供全部必需事实时，才允许省略 Context。调用方事实缺失时，必须在使用前产生类型化错误。
7. Limits 对象必须类型化并明确计量维度。单位和检查阶段遵循规范 ResourceSpec。精确默认值及最终 Python 类布局，须等待通用类型/值/资源合同被接受后确定。

抽象类型/值词汇由[PR #18 中提出的通用类型模型与编码规则设计](https://github.com/odango-chan/jiesheng-codec/pull/18)负责（该提案被接受后生效）。存在性、身份、ProfilePlan 和执行观察由[语义合同](../generic-codec/semantic-contracts.zh-CN.md)负责。本文只定义 Python 边界，不得另建一套值代数。

### 3.4 Python 值与转换

普通嵌套 `dict[str, object]` 不能作为规范值模型：字段名可能在不同作用域重复，普通字典也无法表达全部身份、存在性、分支和保留数据差异。

| 边界对象 | Python 形式 | Rust Core 形式 | 转换要求 |
|---|---|---|---|
| 消息身份 | 不可变 `MessageKey` | 类型化 `MessageId` / Entry Key | 保留 Source/Profile 身份，不能仅按展示名称解析 |
| 字段身份 | 不可变 `FieldKey` | 类型化 `FieldId` | 保留声明消息、字段编号和来源 |
| 标量 | 经过校验的标量或不可变包装类 | 封闭的 `Value` 变体 | 校验有符号性、位宽、枚举域和约束；禁止窄化 |
| 存在性 | 显式 `Absent` / `Present(value)` | `Presence<Value>` | 不能从 0、false、空字节或默认值推断缺失 |
| Choice | 显式分支和值 | 类型化分支身份和值 | 即使分支值类型相同，也保留分支身份 |
| 重复项 | 有序不可变序列 | 有序 `Vec<Value>` | 保留顺序和实例身份 |
| Bytes/不透明数据 | 不可变 `bytes` | 自有字节缓冲区 | 保留准确字节和保留策略 |
| Context 事实 | 类型化 Key/Value/Knowledge | 类型化事实 Key 与 `Knowledge<Value>` | 保留 Known、KnownAbsent、NotYetAvailable、ExternalInputMissing、Contradictory |
| Decode 观察 | `DecodedMessage` | 结果、消费边界和保留 Map | 保留准确 Bit 边界和保留数据 |
| Limits | 类型化限制对象 | 类型化 ResourceSpec 限制 | 执行前校验单位和范围 |

最终 Python 类名，以及标量叶子使用内置类型还是不可变包装类，暂不冻结。由被接受的抽象类型/值设计统一决定。转换必须在受支持的公共值域内保持双射：不能丢失身份、存在性、分支、顺序、整数范围或保留字节。

Python 对象在持有 GIL 时完成转换。释放 GIL 后，Rust Worker 不得访问 Python 对象。Core 在执行期间接收自有值/缓冲区。ProfilePlan 和 CallState 不得保存 Python 对象的借用引用。

### 3.5 Codec 所有权与生命周期

- Python `Codec` 包装对象拥有指向不可变 `Arc<ProfilePlan>` 的 Rust Handle。
- ProfilePlan 拥有规范化节点、Dispatch/消息表、字段/规则元数据、Provenance，以及 SourceContract 要求保留的未知 Option 原始数据。
- ProfilePlan 不保留调用方 DescriptorSet 缓冲区的借用指针。可以保留源摘要和审计/诊断所需的最小自有源片段。
- 每次 Decode/Encode 固定或克隆 Plan Handle，并创建全新的 Rust `CallState`。Cursor、事实、重复索引、输出、临时值和预算用量只属于本次调用。
- Codec 和 ProfilePlan 不保存可变调用状态。一次调用不能改变其他调用的行为。
- Python 最后一个 Codec 引用释放时，释放其 Handle。若 Native 调用仍持有自己的 Handle，Plan 必须继续存活，直到最后一次调用完成。
- V1 不设置进程级全局 ProfilePlan Cache。同一个 Codec 的多次调用复用其 Plan。重复加载同一 DescriptorSet 可以生成独立 Plan。暂不做跨实例去重。

未来共享 Cache 必须使用完整 Key：DescriptorSet 摘要、SourceContract 版本、Profile 身份/版本、Registry/Options 和语义/Runtime 兼容版本。Entry 不可变；淘汰不能使存活的 Codec 失效；并发初始化/失败发布必须确定。不能只使用文件名、协议名或部分摘要。

### 3.6 Buffer、复制与资源限制

V1 接受：
- `bytes`：Native 调用期间可借用不可变存储，但必须用强 Python 引用固定生命周期。
- `bytearray`：接受，但释放 GIL 前复制到 Rust 自有内存。
- `memoryview`：仅接受一维、字节大小且 C 连续的视图；释放 GIL 前复制。拒绝非连续、多维或非字节视图。
- 其他 Buffer Exporter：暂不支持，等待单独的生命周期/互操作评审。

| 操作 | V1 行为 |
|---|---|
| 从 `bytes` 执行 Load | 解析期间可借用；Plan 自有所有保留数据 |
| 从可变输入执行 Load | Native 执行前复制 |
| 从 `bytes` 执行 Decode | 本次调用期间借用；不得在返回后保留借用 |
| 从 `bytearray` / `memoryview` 执行 Decode | 释放 GIL 前复制，避免并发修改 |
| Python Value → Rust Value | 转为 Rust 自有类型化值；复制 Bytes 叶子 |
| Rust Decode 结果 → Python | 构建 Python 自有不可变值；复制保留字节叶子 |
| Rust Encode 输出 → Python `bytes` | 最后一次复制/所有权转换；不泄漏部分输出 |

这不是零拷贝承诺。任何后续零拷贝路径都必须先明确 Buffer 固定、可变性、别名、生命周期、对齐和线程安全。

Load/Decode/Encode 限制至少覆盖 Descriptor/输入/输出字节或 Bit 长度、Descriptor Graph/消息/字段数量、规范化 Plan 节点数、嵌套深度、保留的未知 Option/负载字节数、重复项数量，以及 ResourceSpec 定义的工作/分配预算。必须明确单位并使用检查算术。默认值、最大值和错误优先级由 ResourceSpec 决定，本文不编造。必须在无界分配/遍历前拒绝超限操作。

### 3.7 稳定 Python 异常

Rust 模块路径、Debug 字符串和内部 Node ID 不是公共 API。

| Python 异常 | Rust 错误类别（概念名称） | 含义 |
|---|---|---|
| `CodecError` | `CodecFailure` | 合同可见错误的基类 |
| `ClosedCodecError` | `CodecClosed` | Codec 关闭后仍调用方法 |
| `LoadError` | `LoadFailure` | Load 无法生成有效 ProfilePlan |
| `InvalidDescriptorError` | `DescriptorMalformed` / `SourceContractInvalid` | Descriptor/SourceContract 格式错误或矛盾 |
| `UnsupportedFeatureError` | `RequiredConstructUnsupported` | 必需构造/元数据超出支持 Profile |
| `IncompatibleProfileError` | `ProfileVersionMismatch` / `RegistryMismatch` | Profile/版本/Registry 不兼容 |
| `DecodeError` | `DecodeFailure` | 接收方向执行失败 |
| `TruncatedInputError` | `InputTruncated` | 活动边界内缺少必需数据 |
| `InvalidWireValueError` | `WireValueInvalid` | 输入违反所选 Profile 线上规则 |
| `InvalidLengthError` | `LengthOrCountInvalid` / `BoundaryExceeded` | 长度/计数无效或越界 |
| `InvalidDiscriminatorError` | `DispatchUnresolved` / `BranchAmbiguous` | 无法唯一选择允许的分支/消息 |
| `EncodeError` | `EncodeFailure` | 发送方向执行失败 |
| `InvalidValueError` | `ValueNotEncodable` | 值不属于发送允许域 |
| `MissingContextError` | `RequiredFactUnavailable` | 必需的类型化调用方事实不可用 |
| `ResourceLimitError` | `BudgetExceeded` / `ResourceCeilingReached` | 达到声明的资源上限 |
| `InternalCodecError` | `InternalFaultContained` | FFI 边界安全捕获的意外内部故障 |

最终继承树可以共享子类，但必须保留可查询的阶段和语义类别。适用时，稳定属性包括阶段、类别、消息 Key、字段/实例路径、源位置、Bit Offset、限制名称、实际用量和允许用量。未知属性应省略，不能编造。

Python 参数形状/类型错误使用 `TypeError`；进入 Codec 执行前发现的非法标量/限制参数可使用 `ValueError`。类型正确的请求一旦进入 Codec 语义执行，失败必须使用 Codec 异常层次。Rust Panic 绝不能跨越 FFI。默认不得暴露 Rust Backtrace、指针、内部地址或不稳定模块路径。

### 3.8 并发与 GIL

- 同一个 Codec 实例允许并发 Decode、并发 Encode，以及混合调用。每次调用必须使用独立输入、Context 和 Value。ProfilePlan 不可变且可共享；CallState 绝不共享。
- 不同 Codec 实例不共享可变消息状态、Cursor、Context、输出缓冲区或调用预算。
- 持有 GIL 时校验/转换 Python 对象。仅在纯 Rust Load/Decode/Encode 执行期间释放 GIL。创建 Python 结果/异常前重新获取 GIL。
- 释放 GIL 时不得调用 Python Callback、日志 Hook、自定义 Converter 或用户方法。
- 可变输入必须在释放 GIL 前复制。不可变 `bytes` 只有在整个 Native 调用期间固定所属 Python 引用时才可借用。
- 跨线程共享的 Rust 对象必须满足 `Send + Sync`。内部可变状态必须局限于调用，或单独同步并证明不改变语义观察。
- V1 不承诺取消执行。资源预算和有界操作定义终止性；中断不得留下部分修改的共享状态。
- 该策略允许独立 Native 工作不被 GIL 串行阻塞，但不承诺 Python 字节码并行执行。

### 3.9 Load / Decode / Encode 数据流

绑定层是适配器，不是第二套引擎。三个操作共享不可变 Plan；每次执行创建隔离的调用状态：

```mermaid
sequenceDiagram
    participant App as Python 应用
    participant API as Python Facade
    participant FFI as 私有 PyO3 绑定
    participant Core as Rust 通用 Core
    App->>API: load(DescriptorSet bytes, profile, limits)
    API->>FFI: 校验 Python 参数
    FFI->>FFI: 固定不可变 bytes 或复制可变 Buffer
    FFI->>Core: load(source bytes, typed contract, limits)
    Core->>Core: 解析；校验；Lowering；实例化 ProfilePlan
    Core-->>FFI: Arc<ProfilePlan> 或 LoadError
    FFI-->>API: Codec Handle 或映射异常
    Note over API,Core: Codec 拥有不可变 ProfilePlan
    App->>API: codec.decode(input, context, selector)
    API->>FFI: 转换 Context；校验/复制 Buffer
    FFI->>Core: decode(plan, input, context, limits)
    Core->>Core: 新建 CallState；执行 DecSpec
    Core-->>FFI: MessageValue + consumed BitCount + retained data
    FFI-->>API: DecodedMessage 或映射异常
    App->>API: codec.encode(MessageValue, context)
    API->>FFI: 转换类型化 Value/Context
    FFI->>Core: encode(plan, value, context, limits)
    Core->>Core: 新建 CallState；执行 EncSpec
    Core-->>FFI: 完整输出或 EncodeError
    FFI-->>API: 不可变 Python bytes 或映射异常
```

应用程序不直接看到 ProfilePlan、CallState、Rust 生命周期、PyO3 Handle 或内部 Node ID。Decode/Encode 语义仍由通用设计负责，不由本转换图定义。

### 3.10 公共兼容性策略

- 支持的导入名为 `jiesheng_codec`；编译模块名 `jiesheng_codec._native` 是私有接口。用户不得导入或依赖私有扩展符号。
- Python Facade、公共 Value/Context/Limits 类型、文档声明的异常类和结果字段构成兼容性接口。Rust Crate 名称、Struct、Enum、生命周期、Node ID 和模块布局不属于公共接口。
- Python 分发包遵循语义化版本。新增可选参数和新增文档化结果元数据可以作为 Minor 变更。删除/重命名公共符号、改变值语义、改变异常类别或不兼容改变默认行为，需要 Major 版本和迁移说明。
- Bug Fix 不得在没有说明的情况下扩大 Decode 接受域，或改变所选 Profile 合同中具有可观察意义的 Encode 输出。Profile 专属接受/版本与 Python 包版本分开管理。
- Load 校验 Descriptor/SourceContract/Profile 版本。Python 包升级不得静默改写或升级调用方提供的 DescriptorSet 字节。
- 最低 Python 版本、`abi3` 决策和 Wheel 平台矩阵仍是第 9 节的未决打包事项，不改变上述边界规则。

### 3.11 合同测试要求

测试必须针对已安装 Wheel 运行，也可以额外运行 Editable Install。Python 测试不得直接导入 Rust Core 内部模块。

| 测试类别 | 必须观察的结果 |
|---|---|
| 公共 API | 导入、签名、类型信息、文档化结果字段和异常类符合公共合同 |
| 值转换 | 身份、存在性/默认值、Choice 分支、重复项顺序、整数边界和保留字节在 Python↔Rust 转换后保持不变 |
| Buffer 行为 | bytes 借用生命周期；bytearray/memoryview 复制；拒绝不支持/非连续视图；修改输入不能与 Native Decode 形成竞争 |
| 生命周期 | close 幂等；Context Manager 退出关闭；关闭后调用失败；在途调用保留 Plan；最后引用释放后销毁 Plan |
| 并发 | 同实例/不同实例并行调用；Decode/Encode 混合；无 CallState 泄漏；close 与新调用竞争时符合规定的线性化规则 |
| GIL | 长时间 Native 调用不会全程持有 GIL；释放 GIL 的代码不调用 Python Callback |
| 错误 | Rust 错误类别映射到稳定 Python 异常及属性；Encode 不泄漏部分输出；Panic 不跨越 FFI |
| 资源 | 每项配置限制均在规定阶段和单位下执行；超限输入在无界分配前失败 |
| 打包 | 干净环境安装 Wheel、导入、加载 Native 模块、平台 Tag 和公共 API 冒烟测试 |

只有记录了可复现基准环境和实测结果的测试才能断言性能。本设计不作吞吐、时延或零拷贝承诺。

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

Rust Protobuf 技术栈仍需决策。例如 `prost` + `prost-reflect`，或其他能够保留 Descriptor 信息的实现。选择时必须验证自定义 Option、未知字段/Option、源位置、确定性加载和 Python 值互操作要求。POC 使用的依赖不自动成为生产选型。

面向运行时的 Descriptor 合同如下：

- Python `Load` Facade 接收调用方提供的序列化 DescriptorSet 字节，并将其传给 Rust Core。
- Rust Core 在内存中解析和校验这些字节。Core 合同不接收文件系统路径，也不执行文件 I/O 或调用生成器。
- 文件获取、Schema 生成、生成产物位置、来源追溯和保留策略，统一由[目录归属与工件治理](directory-ownership.zh-CN.md)第 3.2 节规定。
- DescriptorSet 是通用引擎消费的结构化 Schema 数据，不是 NAS/PFCP 专用生成应用代码。任何生成实现代码的例外均由目录归属政策管理，并需要单独批准。

## 5. 测试与性能基准布局

- Rust 单元测试和集成测试跟随所属 Rust Crate。
- `tests/python/` 下的 Python 测试验证已安装或 editable 的公共包、打包和绑定边界。不得直接导入 Rust 内部模块。
- 跨语言规范向量库、语言专属测试框架夹具、来源追溯、独立 Decode/Encode Oracle、POC 夹具提升流程和测试数据 Git 策略，统一由[目录归属与工件治理](directory-ownership.zh-CN.md)第 3.3 节规定。向量文件格式仍是独立的前置设计决策；本文不定义该格式。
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

CI 可复现等级和控制措施统一遵循[目录归属与工件治理](directory-ownership.zh-CN.md)第 3.7 节。使用 `noxfile.py` 作为跨平台任务入口，避免要求所有开发平台都安装 GNU Make。使用 `uv.lock` 固定 Python 开发工具环境。不要一次性引入所有检查器；每个工具都必须有明确的失败类型和本地执行命令。

## 7. CI 设计

按职责拆分 Workflow：

1. **docs-check.yml**：Markdown、拼写、本地链接、中英文文档一致性。
2. **rust-check.yml**：格式、Clippy、Rust 单元/集成测试、依赖策略。
3. **python-check.yml**：Ruff、Pyright、pytest、包元数据检查。
4. **wheel-build.yml**：多平台 Wheel 矩阵、安装 Wheel、运行 Python API 冒烟测试。
5. **schema-check.yml**：在 `examples/**`、生成器锁定/配置或生成脚本变化时运行；按照[目录归属与工件治理](directory-ownership.zh-CN.md)第 3.2 节规定的工件生命周期和确定性生成要求，验证 Schema 来源与生成过程。
6. **poc.yml**：只运行可行性实验；仅对 `experiments/poc/**` 路径变化触发，也支持手动启动。
7. **release.yml**：Owner 批准后的 Tag/Release 流程。

当前 POC Workflow 的可复现等级和证据限制统一记录在[目录归属与工件治理](directory-ownership.zh-CN.md)第 3.7 节。本文不提升其证据等级，也不授权修改 POC Workflow。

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
4. Python 精确类名和标量包装方式，等待 PR #18 的抽象类型/值模型被接受。
5. 首个生产纵向切片后，一个 Rust Core Crate 是否仍足够。
6. 静态工具版本和 CI Job 划分。
7. Wheel 兼容性与发布策略。
8. V1 是否将 `memoryview` 限定为一维、字节大小且 C 连续的视图。
9. 公共 Profile/Message 选择器的表示，以及 `MessageValue` / Context 的精确 Python 类布局。
10. 数值资源默认预算和最终共享异常继承树，由通用 ResourceSpec 负责。

不能仅因为目录方案存在就开始生产实现。通用 Codec 语义设计和仓库/包架构必须分别通过评审门禁。
