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

生成和运行时边界在仓库架构层面明确如下：

- DescriptorSet 生成是外部准备/构建步骤。它使用固定版本的 Schema 快照和单独固定版本的生成器工具链。Codec 库不打包也不调用 `protoc`。
- 调用方将序列化 DescriptorSet 字节提供给 Python `Load` Facade。Python Facade 将字节传给 Rust Core；Core 在内存中解析和校验。Rust Core 的核心合同不接收文件系统路径，也不执行文件 I/O 或生成操作。
- 本地/CI 生成产物写入被忽略的 `target/schema/<snapshot-id>/`，并作为临时产物。CI 可以在带来源元数据的情况下保留本次运行专属 Artifact。默认不将其提交到源码树。
- 不从 NAS/PFCP Schema 快照生成协议专用 Rust/Python 模型代码并编译进包。DescriptorSet 是通用引擎消费的数据，不是生成的应用代码。
- 未来若提供 Python 文件读取便捷 API，它也只是外层 I/O 适配器。必须读取字节后委托给同一个基于字节的 Load 合同。该便捷 API 不属于首期必需合同。

## 5. 测试、向量与性能基准归属

- Rust 单元测试和集成测试跟随所属 Rust Crate。Crate 内的 `tests/fixtures/` 只能放 Rust 测试框架初始化数据。
- 公共 Python API、打包和绑定边界测试放在 `tests/python/`。Python 专属测试框架初始化数据可放在 `tests/python/fixtures/`。测试已安装或 editable 的公共包边界，不得从 Python 测试直接导入 Rust 内部模块。
- `tests/vectors/<protocol>/<message>/<case-id>/` 是唯一规范的、跨语言一致性向量库。Rust 和 Python 测试套件只读消费。不得把相同 Wire 字节或协议预期结果复制到语言专属夹具目录。
- Decode 和 Encode 必须分别使用独立 Oracle：Decode 向量根据精确 Wire 字节检查独立预期的字段身份/存在性/类型化值和消费边界；Encode 向量根据独立指定的语义输入检查精确预期 Wire 字节。往返测试只能作为补充，不能替代任一方向的 Oracle。
- 每条向量必须携带规范/合同来源、稳定标识、适用的 Schema 快照标识/哈希、精确字节和独立评审记录。不得从被测实现或历史 Go 基线生成预期结果。任何修改都必须经过基于证据的评审。
- 向量的磁盘 Manifest 必须复用通用 Codec 已批准的跨语言值模型。具体序列化方式和带版本的文件格式属于独立设计决策，必须在未来创建 `tests/vectors/` 目录前完成。
- POC 专用夹具继续放在 `experiments/poc/fixtures/`。只有通过独立评审的提升流程，补齐规范来源和独立编写的预期结果后，POC 夹具才能进入规范向量库。POC 结果本身不构成一致性证据。
- 生产包绝不能在运行时加载仓库测试向量或测试夹具。
- 固定版本协议 Schema 快照留在 `examples/`，不属于生成输出。
- DescriptorSet 生成输出写入被忽略的 `target/schema/<snapshot-id>/`，并作为临时产物。生产库接收调用方提供的序列化 DescriptorSet 字节；Rust Core 不调用生成器，也不读取文件路径。
- 生产性能基准放在 `benches/`，分别测量 Load 和热路径 Decode/Encode。
- 历史可行性 POC 只能放在 `experiments/poc/`。生产 Crate 不得依赖 POC；POC 结果不构成一致性证据。

生成的 DescriptorSet、Wheel、构建输出、性能临时结果和测试缓存默认不提交。只有明确的可复现性要求才能例外。固定版本 Schema 源和来源记录应提交。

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

每种工具只保留一个版本来源。CI 按目录归属政策中的可复现等级执行：生产级和决策级 Workflow 将 Action 固定到完整 Commit SHA，并固定精确工具链/容器版本；探索性 P0 Workflow 只有在明确标记非 Hermetic 状态和证据限制时才允许浮动。使用 `noxfile.py` 作为跨平台任务入口，避免要求所有开发平台都安装 GNU Make。使用 `uv.lock` 固定 Python 开发工具环境。不要一次性引入所有检查器；每个工具都必须有明确的失败类型和本地执行命令。

## 7. CI 设计

按职责拆分 Workflow：

1. **docs-check.yml**：Markdown、拼写、本地链接、中英文文档一致性。
2. **rust-check.yml**：格式、Clippy、Rust 单元/集成测试、依赖策略。
3. **python-check.yml**：Ruff、Pyright、pytest、包元数据检查。
4. **wheel-build.yml**：多平台 Wheel 矩阵、安装 Wheel、运行 Python API 冒烟测试。
5. **schema-check.yml**：在 `examples/**`、生成器锁定/配置或生成脚本变化时运行；验证固定版本来源，向 `target/schema/<snapshot-id>/` 生成 DescriptorSet，检查生成成功，在干净输出目录中重复生成两次并比较 SHA-256，并可上传本次运行专属 Artifact。只有存在经过批准的已提交基线时，才要求逐字节漂移比较。
6. **poc.yml**：只运行可行性实验；仅对 `experiments/poc/**` 路径变化触发，也支持手动启动。
7. **release.yml**：Owner 批准后的 Tag/Release 流程。

当前 `poc.yml` 属于 P0 探索性例外，不是 Hermetic Workflow。其记录的工具版本仅用于描述实际运行环境，不代表版本已固定。不得将其结果作为决策级性能证据。在把 POC 结果用于实现选型或公开性能结论前，必须通过独立变更按目录归属政策将其加固到 P1。本治理 PR 不修改 POC Workflow。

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
4. Python 侧值模型和错误映射。
5. 首个生产纵向切片后，一个 Rust Core Crate 是否仍足够。
6. 静态工具版本和 CI Job 划分。
7. Wheel 兼容性与发布策略。

不能仅因为目录方案存在就开始生产实现。通用 Codec 语义设计和仓库/包架构必须分别通过评审门禁。
