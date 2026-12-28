# 目录归属与工件治理

**状态：** 提议中的仓库治理合同，待评审。  
**范围：** 目录归属、工件分类、Git 跟踪、来源追溯、生成产物和依赖边界。  
**语义权威：** 通用 Codec 语义仍由 docs/design/generic-codec/ 负责。本文不重新定义这些语义。

## 1. 基本规则

每种工件都必须明确规范路径、责任方、分类、Git 策略、来源和生产依赖权限。

- 每个技术主题和工件类别只有一个规范归属。索引只负责导航，不重复合同。
- 源输入、生成产物、测试证据、历史参考和构建产物必须区分。
- 生产代码只能依赖获准的生产源码和固定版本运行时输入。不得导入 POC、历史证据、性能输出或开发工具。
- 生成产物必须能够从源文件复现，并记录生成器、输入和工具版本。
- Vendor 到仓库内的 Schema 快照属于带固定来源的源输入，不是生成的 DescriptorSet。
- 仓库级设计/实施门禁明确开放前，不创建未来的生产目录。

## 2. 目录归属矩阵

| 规范路径 | 责任归属方 | 用途 | 分类 | Git 策略 | 生产依赖 |
|---|---|---|---|---|---|
| docs/ | 文档领域责任方 | 面向人的设计、验证、路线图和 POC 文档；下列专项子路径定义更具体的归属 | 文档源目录 | 跟踪规范文档和索引；不得重复合同 | 否 |
| docs/design/generic-codec/ | 通用 Codec 设计责任方 | 通用 Codec 工程设计和语义合同 | 规范设计源 | 跟踪经过评审的文档和证据索引 | 不作为运行时导入；实现必须遵循 |
| docs/design/repository/ | 仓库架构责任方 | 仓库、包、Workspace、构建和工具架构 | 规范仓库设计 | 跟踪中英文文档和索引 | 否 |
| docs/verification/formal/ | 形式化验证责任方 | 形式化模型、性质、证明义务和证明策略 | 形式化设计源 | 跟踪计划和报告；区分已执行证明产物 | 否 |
| docs/validation/ | 协议验证责任方 | 协议实例/运行时验证计划、矩阵和报告 | 验证源/证据 | 跟踪计划和可评审报告；注明原始数据位置 | 仅测试/验证 |
| docs/experiments/poc/ | POC 文档责任方 | 面向人的 POC 报告和复现指南 | POC 文档 | 跟踪报告/方法并记录精确基线 | 否 |
| docs/verification/README.md、docs/validation/README.md 及各范围 README.md | 验证领域责任方 | 对应领域的导航/状态索引 | 文档索引 | 跟踪；只链接规范归属，不重复合同 | 否 |
| docs/protocol-roadmap.md 和 .zh-CN.md | 架构与规划责任方 | 跨协议阶段和范围路线图 | 项目路线图 | 跟踪中英文配对文档；链接语义和验证归属 | 否 |
| docs/ 其他文档 | 文档领域责任方 | 没有更具体归属的面向人的项目记录和指南 | 文档源 | 跟踪并加入最近的规范索引 | 否 |
| 根 AGENTS.md 和 docs/**/AGENTS.md | 仓库维护者 / 领域维护者 | 操作指令和路由规则；仅英文 | Agent 指令 | 跟踪；修改前进行跨范围评审 | 否 |
| docs/design/repository/README.md 和 .zh-CN.md | 仓库架构责任方 | 仓库架构文档登记索引 | 文档索引 | 跟踪中英文配对索引；只负责导航 | 否 |
| references/（过渡目录）和 references/README.md | 仓库归档责任方 | 迁移期间的历史混合材料过渡归档；迁移完成后仅保留必须以文件形式保存的外部原始材料 | 过渡性混合归档 → 迁移后外部资料归档 | 不得新增项目自有分析或证据。保留来源、许可、版本和完整性元数据。迁移和链接审计通过后，才可移除该目录 | 否 |
| examples/ | 协议输入与示例责任方 | 固定版本的协议 Schema 快照及小型、可复现的协议/示例输入；具体归属由子路径定义 | 示例/源输入目录 | 跟踪固定版本源输入和来源；生成产物单独管理 | 不作为源码直接依赖 |
| examples/README.md | Schema 输入与来源责任方 | Vendor Schema 快照的规范来源、版本、隔离和刷新登记 | 来源索引 | 跟踪；刷新快照时必须同步更新 | 不作为运行时导入 |
| examples/NAS/、examples/NEWNAS/ 及其 README.md | 协议 Schema 责任方 | 固定版本的协议 Schema 快照，以及指向规范来源登记的本地导航；子目录 README 可以注明防止混淆所需的简短快照身份 | Vendor Schema 源输入 | 跟踪精确源文件、声明、来源和刷新记录；全局登记表负责完整来源/版本/Registry/文件清单，子目录 README 只保留本地导航和简短快照身份 | 可进入明确配置的 Descriptor 生成/Load 输入流程；不是源码依赖 |
| examples/ 其他子目录 | 示例与夹具责任方 | 小型自包含示例和固定版本输入夹具 | 示例源/输入 | 跟踪可复现示例并注明协议/版本 | 仅测试/演示，除非另行批准 |
| experiments/ | POC 维护者 | POC 维护者：隔离的可行性实验及其源码、夹具和复现材料 | 实验工作区 | 跟踪源码和小型夹具；生成/运行输出单独管理；不得依赖于生产 | 禁止 |
| experiments/poc/ | POC 维护者 | POC 维护者：隔离的 Go/Rust 可行性源码及 POC 夹具 | 实验源码/输入 | 跟踪源码和小型夹具；默认忽略生成产物 | 禁止 |
| python/（未来） | Python 包责任方（未来） | 对外发布的 jiesheng_codec Python 包 | 生产源码 | 通过架构和实施门禁后创建 | 是，公共包 |
| rust/crates/jiesheng-core/（未来） | Rust Core / 绑定责任方（未来） | 协议无关的 Rust 执行引擎 | 生产源码 | 通过门禁后创建 | 是 |
| rust/crates/jiesheng-python/（未来） | Rust Core / 绑定责任方（未来） | 私有 PyO3 绑定 | 生产源码 | 通过门禁后创建 | 编入 Python 包，不是公共 Rust API |
| tests/python/（未来） | Python 测试责任方（未来） | 公共 Python API、打包/绑定边界和 Python 专属行为测试；可包含 Python 专属测试框架夹具 | 测试源码/本地夹具 | 跟踪人工维护测试和最小化语言专属夹具；必须消费共享向量，不得复制 | 仅测试 |
| tests/python/fixtures/（未来） | Python 测试责任方（未来） | Python 专属测试框架初始化数据；不是独立协议 Oracle | 测试夹具 | 仅跟踪小型、稳定且无法推导的数据；生成数据放在 target/ | 仅测试 |
| tests/vectors/（未来） | 跨语言一致性责任方（未来） | Rust 和 Python 测试共同使用的规范跨语言 Wire Vector 及独立评审的预期结果 | 测试输入/证据 | 跟踪经过评审的用例、来源、精确字节和按方向区分的预期结果；不得从被测实现自动重新生成 | 仅测试；运行时不得加载 |
| Crate 内 tests/（未来） | Rust Crate 维护者（未来） | Rust Crate 单元/集成测试及 Rust 专属测试框架夹具 | 测试源码/本地夹具 | 跟踪人工维护测试和最小化 Rust 专属夹具；按引用消费共享向量，不得复制 | 仅测试 |
| Crate 内 tests/fixtures/（未来） | Rust Crate 维护者（未来） | Rust 专属测试框架初始化数据；不是独立协议 Oracle | 测试夹具 | 仅跟踪小型、稳定且无法推导的数据；生成数据放在 target/ | 仅测试 |
| benches/（未来） | 性能工程责任方（未来） | 生产引擎性能基准 | 基准源码 | 跟踪代码/方法，不跟踪临时输出 | 仅基准测试 |
| experiments/poc/rust/、experiments/poc/go/ | POC 维护者 | 独立可行性实现 | 实验源码 | 跟踪 POC 源码和依赖清单 | 禁止 |
| experiments/poc/fixtures/ | POC 夹具责任方 | POC 专用源夹具，例如 demo.proto | 实验输入 | 跟踪源文件；忽略生成的 DescriptorSet | 禁止 |
| tools/（未来） | 开发工具责任方（未来） | 维护者验证、审计和生成工具 | 开发工具源码 | 跟踪源码和固定依赖 | 不得成为运行时依赖 |
| scripts/（未来） | 开发工具责任方（未来） | 可复现的开发/CI 入口 | 开发工具源码 | 跟踪脚本并记录副作用 | 不得成为运行时依赖 |
| .github/ | 发布与 CI 维护者 | CI/发布维护者：仓库自动化、Issue/PR 模板、安全和贡献配置 | 仓库自动化/配置 | 跟踪经过评审的配置；子目录按具体职能细分 | 不得成为运行时依赖 |
| .github/workflows/ | 发布与 CI 维护者 | CI/发布维护者：CI、验证、打包和发布自动化 | 自动化源码 | 跟踪工作流；按对应可复现等级固定 Action 和工具链 | 仅 CI/发布 |
| .cargo/（未来） | 构建与工具链责任方（未来） | 共享 Cargo 配置 | 构建配置 | 跟踪经过评审的配置 | 仅构建时 |
| 根目录 Cargo.toml、rust-toolchain.toml、rustfmt.toml、deny.toml（未来） | 构建与工具链责任方（未来） | Rust Workspace 和工具链策略 | 构建/工具配置 | 跟踪固定或受策略管理的配置 | 仅构建时 |
| 根目录 pyproject.toml、uv.lock、noxfile.py（未来） | 构建与工具链责任方（未来） | Python 包/构建元数据和开发任务环境 | 构建/工具配置 | 跟踪元数据和锁文件 | 仅构建/测试时 |
| target/、.venv/、dist/、build/、缓存 | 构建系统责任方 | 编译器、环境和打包临时产物 | 构建产物/缓存 | 忽略并重新生成 | 否 |
| results/、性能输出、临时 Profile | 测试与基准运行责任方 | 单次运行的测量输出 | 临时证据 | 默认不提交；CI Artifact 记录运行/提交/环境 | 否 |
| 生成的 DescriptorSet | Schema 生成责任方 | 由固定版本 Schema 源文件生成的序列化 Descriptor 数据 | 生成的运行时输入 | 默认忽略；有明确需求并获批后才提交 | 作为运行时输入字节提供；不编译进包 |
| 生成的实现代码（如有） | 对应实现领域责任方 | 实现通用引擎所需的生成源码，不包括协议专用模型 | 生成源码 | 默认忽略；有明确需求并获批后才提交 | 仅在架构明确批准后编译 |
| Wheel 和 sdist | 发布工程责任方 | Python 分发包输出 | 发布/构建产物 | 不提交源码树；发布为带版本产物 | 由消费者安装 |
| 根目录 README.md | 仓库维护者 | 仓库入口和导航 | 文档索引 | 跟踪；链接到规范索引和归属文档 | 否 |
| .gitignore | 仓库维护者 | 生成/构建/临时工件的忽略规则 | 仓库配置 | 跟踪；与工件策略及实际生成路径一致 | 否 |

## 3. 源文件、生成产物、参考资料和证据

### 3.1 固定版本 Schema 源文件

- examples/NAS/ 和 examples/NEWNAS/ 保存仓库内源快照。
- 每份快照记录上游仓库、精确 Commit、源目录、Schema/协议版本、Registry 代次、包含的依赖和相关声明。
- 刷新必须使用精确源 Commit，并在同一变更中记录新旧哈希和兼容性影响。
- 不得从浮动分支刷新，也不得为了适配引擎而静默修改协议语义。
- Schema 源快照与由其生成的 DescriptorSet 二进制文件必须区分。

### 3.2 生成的 DescriptorSet 和代码

必须区分四种工件和阶段：

1. **Schema 源文件：** 放在 `examples/<protocol>/` 下的受跟踪 `.proto` 文件，并固定到精确的上游 Commit。
2. **生成阶段：** 独立的准备步骤。单独版本化并固定的 `protoc` 工具链（包括插件和 Include Roots）将源文件转换为序列化的 `FileDescriptorSet`。生产 Codec 库不调用 `protoc`，也不在 `Load` 期间生成 DescriptorSet。
3. **生成产物：** 本地和 CI 的生成输出均为临时文件，写入仓库根目录下被忽略的 `target/schema/<snapshot-id>/`。这里不是事实源。CI 可以将其作为本次运行的 Artifact 上传以便诊断；必须同时记录 Commit、源快照标识、生成器版本、命令、Include Roots 和 SHA-256。默认不得提交生成输出。
4. **运行时输入：** 调用方将序列化 DescriptorSet 字节提供给 Python 公共 API。Python 层把字节传给 Rust Core。Rust Core 在内存中解析和校验字节。Core 不解析路径、不读文件、不调用外部工具，也不获取 Schema。未来若批准提供读取文件的 Python 便捷函数，它也只是 I/O 适配层，必须把读取后的字节交给同一个 Load 合同。

因此，初始生产边界为：

`固定版本 .proto 源文件 → 固定版本外部生成 → 调用方持有的 DescriptorSet 字节 → Python Load Facade → Rust Core Load`。

库不会把 Schema 目录隐式视为事实源，也不会在 DescriptorSet 缺失时静默重新生成。调用方可以使用自己的构建流水线准备字节，并自行决定存储和分发方式。

- DescriptorSet 是运行时输入，不是编译进包内的协议专用代码工件。该流水线不得生成 NAS/PFCP 专用 Rust 或 Python 模型代码并放入包中。用于实现 Protobuf Descriptor 格式的内部生成代码属于独立实现依赖，不是由协议快照生成的代码。
- 在生成清单或 CI 报告中记录生成命令、Include Roots、生成器/插件版本、源 Commit 和输入哈希。
- 默认忽略生成的 DescriptorSet 和生成代码。提交前必须说明具体消费者/复现需求、获得责任方批准，并记录更新/漂移策略。
- 对每个修改了 `examples/**`、生成器锁定/配置或生成脚本的 Pull Request，`schema-check` 工作流都必须运行。它验证源文件固定版本及来源，向 `target/schema/<snapshot-id>/` 生成 DescriptorSet，验证生成成功，在干净的输出目录中重复生成两次并比较 SHA-256，以证明固定输入/工具链下的输出具有确定性；有诊断价值时发布本次运行专属 Artifact。除非存在经过批准的已提交基线，否则不得声称进行了与仓库内 DescriptorSet 的逐字节漂移比较。
- 如果未来引入经过批准的 DescriptorSet 基线，CI 必须在其源文件、生成器或生成配置发生变化时重新生成并比较字节或哈希。
- 不得手工编辑生成文件，应修改源文件或生成器。
- POC DescriptorSet 只属于对应 POC 夹具，不得作为生产 Schema 工件复用。

### 3.3 Golden Vector 和测试夹具

**一套规范 Oracle，多个测试消费者。** Rust 和 Python 必须消费同一套跨语言向量，不得分别维护协议 Wire 输入或协议预期结果的副本。

- 规范跨语言向量放在 `tests/vectors/<protocol>/<message>/<case-id>/`。该路径仅为未来规划；向量格式和独立评审责任获批前，不得创建。
- 每条向量必须标识协议/消息、稳定 Case ID、标准条款或经过独立评审的合同来源、适用的 Schema 快照标识/哈希，以及相关生成来源信息。原始 Wire 字节必须精确保留且不可随意修改。
- Decode 和 Encode 必须分别建立独立预期。Decode 用例提供 Wire 输入，以及独立编写的预期字段身份、存在性、类型化值和消费边界（或明确预期错误）。Encode 用例提供语义输入，以及独立编写的预期 Wire 字节（或明确预期错误）。Decode→Encode 往返测试只能作为补充，不能替代任一方向的 Oracle。
- 预期结果必须依据规范协议/合同证据推导，并经过独立评审。不得运行被测实现、历史 Go 基线或往返测试来生成或刷新预期结果。修改向量必须同时提供依据和评审记录。
- 物理 Manifest/序列化格式必须复用通用 Codec 已批准的跨语言值模型。不得在仓库架构文档中另造一套语义类型系统。创建 `tests/vectors/` 前，必须通过单独的小型设计决策定义并版本化向量文件格式。
- Python 专属夹具放在 `tests/python/fixtures/`；Rust 专属夹具放在所属 Crate 的 `tests/fixtures/`。这些数据只用于测试框架初始化，不得复制共享协议向量，也不得充当独立协议 Oracle。
- 两种语言的测试套件都只读消费 `tests/vectors/` 中的共享向量，不得复制或修改。测试运行器可以将临时派生文件写入被忽略的 `target/`。
- POC 专用输入继续放在 `experiments/poc/fixtures/`。将 POC 输入提升为生产一致性向量，必须经过单独评审的变更，补充规范来源和独立编写的预期结果；不得通过符号链接或静默复用 POC 工件。
- 生产包不得在运行时加载仓库测试向量或测试夹具。

### 3.4 项目证据与外部参考资料

- 项目自有分析、提取的清单、定理矩阵、Lean 清单、追踪表、审计报告、评审报告和设计历史记录，都属于项目文档/证据。它们应放在 docs/ 下，由相应的形式化验证、协议验证或设计领域负责。
- references/ 仅用于保存必须以文件形式留存的外部原始材料，例如有许可要求的来源文件或不可变的上游工件。普通外部标准和网页应使用稳定标识符/URL 引用；没有明确许可和保留理由时，不要复制进仓库。
- 项目自有报告不会因为它是历史材料、由其他来源生成或被用作证明输入，就变成外部参考资料。
- 历史项目证据在含义上必须保持原样：迁移时保留文件内容和来源。更正或新结论应形成新的修订/报告，原始版本通过 Git 历史或明确链接的归档保留。
- 迁移期间 references/ 是过渡目录。不得向其中新增项目自有材料。不得删除证据；应尽可能通过 Git 移动保留历史，并更新所有入站链接。

### 3.5 原 references 目录迁移记录

**状态：2026-12-28 已在 Issue #19 / PR #TBD 完成。** 原来位于 `references/formal-verification/` 下的 69 个项目自产 Markdown 文件已迁移到各自规范的 `docs/` 归属目录。迁移通过一个 Git Tree Commit 复用原始 Blob 对象。链接修复和归属索引在同一 PR 中更新。没有删除或重写证据。下表记录本次迁移使用的源路径和目标路径。

| 迁移前源路径 | 规范目标路径 | 原因 / 处理方式 |
|---|---|---|
| references/formal-verification/nas-inventory/ | docs/validation/nas/inventory/ | 协议专属提取清单和 Schema 字段分析；保留全部编号记录及来源追踪 |
| references/formal-verification/nas-grammar/ | docs/validation/nas/grammar/ | NAS 语法/规则映射输入；保留 options/refs/rules/steps 的现有拆分 |
| references/formal-verification/LEAN-THEOREM-INVENTORY.md | docs/verification/formal/inventories/ | 形式化定理证明助手清单 |
| references/formal-verification/THEOREM-ASSUMPTION-MATRIX.md | docs/verification/formal/inventories/ | 形式化假设和定理覆盖证据 |
| references/formal-verification/THEOREM-FAMILY-RECONCILIATION.md | docs/verification/formal/inventories/ | 定理族对账证据 |
| references/formal-verification/TRACEABILITY.md | docs/verification/formal/traceability/ | 形式化证明/证据追踪 |
| references/formal-verification/AUDIT-*.md 和 REVIEW-*.md | docs/verification/formal/reviews/ | 带日期的形式化设计审计/评审记录；保留日期和评审基线 |
| references/formal-verification/design-history/ | docs/verification/formal/history/ | 已被替代的形式化模型设计记录；明确标注历史/已替代状态 |

迁移 PR 验证源文件/目标文件数量、未修改文件的 Blob 身份、仅修改链接文件的 Git 重命名相似度、本地链接解析、归属索引和来源保留。外部消费者应改用新的规范路径，不保留兼容性占位文件。

### 3.6 POC 边界

- POC 源码、夹具和运行输出放在 experiments/poc/，或作为明确标识的 CI Artifact 保存。
- 生产 Crate 和 Python 包不得依赖 POC 模块、清单、生成产物或夹具。
- POC CI 仅由 POC 路径变化或手动触发。纯文档变更不得触发性能基准。
- POC 结果可以推动生产决策，但必须按生产需求重新评估，并记录在相应设计 Issue 中。

### 3.7 CI 可复现等级

每个 Workflow 都必须按其能够产生的证据强度分级。安装后记录版本不等于固定版本。

| 等级 | 用途 | 必需控制 | 允许得出的结论 |
|---|---|---|---|
| P0 — 探索性 | 快速可行性检查和早期对比 | 可以使用浮动 Hosted Runner 和工具通道。必须记录 Commit、Runner 镜像/OS、实际解析出的编译器/工具版本、依赖状态、执行命令和输入/输出哈希。明确标记为非 Hermetic。 | 只能得出方向性结论。不能作为可复现性能基线、发布门禁或一致性证据。 |
| P1 — 决策级 | 用于选择实现/架构的性能对比或证据 | Action 固定到完整 Commit SHA；固定 Go/Rust/protoc 和插件的精确版本；提交 Go 与 Cargo 依赖锁定状态；使用 locked/frozen 依赖解析；固定 Runner/容器镜像（优先使用镜像 Digest）；记录 CPU/OS/工具链/输入哈希；在受控且等价的硬件上重复运行并报告离散程度。 | 在声明的环境范围内形成可复现、可评审的对比。仍须报告硬件差异和测量不确定性。 |
| P2 — 生产/发布 | 必需检查和发布产物 | 包含全部 P1 控制，并增加支持平台矩阵、干净构建/安装验证、产物来源和校验和、发布批准。使用不可变 Action 引用和不可变工具链/容器标识。 | 为声明的平台矩阵提供生产 CI/发布证据。 |

**当前 POC Workflow 的等级：** `.github/workflows/poc.yml` 明确属于 **P0 — 探索性 / 非 Hermetic**。当前使用 `ubuntu-latest`、apt 仓库中的当前 `protobuf-compiler`、Go `1.26.x`、Rust `stable` 和 Action 主版本标签（`checkout@v4`、`setup-go@v5`、`upload-artifact@v4`；Rust 工具链 Action 也使用浮动的 `stable` 通道）。工作流会在安装后记录实际版本，但这不代表输入已固定。检查过的 POC 目录没有提交 `go.sum` 或 `Cargo.lock`；Go Module 固定了直接 Protobuf 依赖版本，Rust Manifest 固定了直接 `prost-reflect` 版本，但没有提交锁文件来锁定传递依赖。

这是一个有明确边界的探索性 POC 例外。不得将现有 POC 结果描述为 Hermetic，也不得将其作为决策级性能证据。在使用 POC 结果选择生产实现、发布跨语言性能结论或建立回归基线之前，必须单独创建 POC 工具链加固变更，将工作流提升到 P1。该变更必须增加并强制使用依赖锁文件、固定精确工具和 Action 版本、固定执行镜像，并在受控且等价的硬件上重复测量。不得将这项工作塞入本目录治理 PR，因为 Issue #12 明确排除了 POC 行为变更。在此之前，POC 运行只用于方向性的可行性判断。

## 4. Git 跟踪策略

默认跟踪：人工维护源码、测试、小型稳定夹具、文档、来源记录、锁文件、经过评审的构建配置、固定版本 Schema 快照/声明，以及独立评审的 Golden Vector。

默认忽略：编译器输出、target/、虚拟环境、缓存、临时 Profile、生成的 DescriptorSet、Wheel/sdist 构建输出、性能临时文件和单次运行的 results/。

**当前基线说明：** 本次评审的 .gitignore 实际仅包含 /target/、/experiments/poc/rust/target/、/experiments/poc/fixtures/*.descriptor.pb 和 /results/。上述更广泛的忽略类别属于对应构建/打包工作流启用后的策略要求，并不表示当前已经存在相应忽略规则或目录。应在首次获准的工具链/打包变更中补充规则，并检查没有误忽略必要源文件。

生成产物例外必须说明具体消费者和无法重新生成的原因，记录生成器/工具版本及源输入，指定责任方和更新策略，在可行时增加 CI 漂移检查，并经过评审批准。

## 5. 依赖边界

允许的数据/构建流（不是源码导入关系）：
- 固定版本 .proto Schema 源文件 → 单独固定版本的外部 Descriptor 生成工具链 → 调用方提供的序列化 DescriptorSet 字节 → Python Load Facade → Rust Core 内存 Load/Descriptor 处理 → ProfilePlan/生产 Codec。
- 本地/CI 生成产物是写入被忽略的 `target/schema/<snapshot-id>/` 的临时文件；默认不作为生产源码依赖或已提交运行时资源。

允许的源码依赖方向：
- Python 公共包 → 私有绑定 → Rust Core。
- 测试 → 公共包/Rust Crate API。
- 基准测试 → 生产 API。
- 开发工具 → 源码、测试和固定输入。
- POC → POC 专用夹具和依赖。

禁止：
- 生产代码从 experiments/、references/、docs/、tests/、benches/、tools/ 或 scripts/ 导入内容。
- 生产运行时依赖开发者本地路径、浮动外部分支、CI Artifact 或 POC 生成文件。
- 未经单独评审设计和迁移决策，就把 POC 源码转为生产依赖。

上述规则表达仓库归属边界，不是新的 Codec 语义合同。运行时加载语义仍由通用 Codec 设计负责。

## 6. 未来目录的创建门禁

以下是方案，不代表现在创建空目录：

- python/ 和 rust/：通过通用 Codec 设计和仓库/包架构验收后，还需 Owner 明确授权实施。
- tests/vectors/：向量格式和独立预期结果责任机制明确后可以创建；这不代表授权实现 Runtime。
- benches/：生产 API 边界存在且基准方法获批后创建。POC 基准继续放在 experiments/poc/。
- tools/ 和 scripts/：只有出现可复现的维护者/CI 任务且需要受跟踪入口时才创建。
- .cargo/ 和根目录构建配置：随首个获准的 Rust Workspace 变更创建，不提前搭空架子。

## 7. 当前仓库清单

本次评审基线为 dev HEAD 15b28be068dee3da6913c2a201cb842faa65d7ea。顶层结构围绕 .github/、docs/、examples/、experiments/ 和 references/ 组织，根目录另有治理文件 AGENTS.md、README.md 和 .gitignore。docs 树中还包含专项 Agent 指令文件。这些文件是仅英文的操作指令，不属于面向人的中英文设计文档。各目录 README 通常是导航索引；examples/README.md 则是 Vendor Schema 来源追溯的规范登记。生产用 python/、rust/、tests/、benches/、tools/ 和 scripts/ 尚不存在，在相应门禁开放前必须保持不存在。

现有 POC 夹具 experiments/poc/fixtures/demo.proto 是受跟踪源文件。生成的 demo.descriptor.pb 被忽略。results/ 下的 POC 运行输出按仓库策略忽略，也可以作为 CI Artifact 上传。

本清单是基线快照。仓库布局变化时应同步更新。不得因为未来目录尚不存在，就推断应该创建空目录。

## 8. 归属与变更流程

新增或移动工件前：
1. 根据矩阵确认工件分类和规范归属。
2. 检查是否已有规范归属文档。
3. 记录来源和依赖方向。
4. 检查目标目录的创建门禁是否开放。
5. 在同一变更中更新归属索引和受影响的依赖文档。

变更后：
1. 检查本地链接和引用。
2. 检查面向人的中英文技术内容是否一致。
3. 检查是否引入禁止的依赖。
4. 记录精确分支/HEAD、变更路径、执行命令、结果和未执行项。

本文负责仓库工件的存放与跟踪策略。不负责通用 Codec 语义、协议要求或形式化证明义务。
