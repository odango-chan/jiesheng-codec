# RC1 · Schema 与 Descriptor 输入合同

**提案。** 版本化源边界由[编写语言](../schema/language-design.zh-CN.md)、[类型约束](../schema/type-system.zh-CN.md)及[编码参数](../schema/encoding-rules.zh-CN.md)组成。[编译设计](../schema/compilation-design.zh-CN.md)负责提取与准入。[语义合同](../schema/semantic-contracts.zh-CN.md)定义 S 和含义。唯一公开 Load 接收闭合的 FileDescriptorSet 字节。文件有效不代表存在受支持的根。

```sh
cd docs/design/generic-codec/fixtures/layered
protoc -I. -I/usr/include --include_imports --descriptor_set_out=/tmp/packet.pb packet.proto
```

这里由 /usr/include 提供 google/protobuf/descriptor.proto。交付清单也须标识该依赖。导入根冲突拒绝。多个库模块可同包，共用唯一 Profile 所有者、一套选项词汇和一个闭合对象集命名空间。逐层保留声明顺序和存在性，包括取零的选项分支。源码冲突须在 protoc 合并前拒绝。证据缺失按首次可观察阶段归类。不得用生成的 Python 类补齐线缆规则。

## 已有输入

[类型库样例](../../../../../tests/fixtures/language/layered/)展示分层复用。[固定快照](../../../../../tests/fixtures/upstream/README.md)各有历史合同。NAS 2.4.0 v8 与 NEWNAS 2.2.0 v6 必须分开闭包。不得隐式导入旧 M/C/O、规则编号、定位坐标或注册表默认值。见[前版合同及示例](https://github.com/odango-chan/jiesheng-codec/blob/a7241b06b2739ab7da7ec9769ac1e8b14a1e2d72/docs/design/generic-codec/schema-contract.zh-CN.md)。


## 22. 现有 NAS Schema 基线与最小修改

### 22.1 基线

第一个真实源实例已复制到本仓库 `examples/NAS/`。来源提交、Schema 身份和文件清单见 [examples/README.md](../../../../../tests/fixtures/upstream/README.md)。

| 项目 | 固定值 |
|---|---|
| 上游提交 | `73b5a7cba27c92217933cec87d414cf408812888` |
| 本地副本路径 | examples/NAS/schema/ |
| Schema 版本 | 2.4.0 |
| 本地自定义选项 | examples/NAS/nascodec/v1/nas_options.proto |
| 规则注册表 | v8 / 833 条规则 |
| 消息 | 58 个（37 个 5GMM + 1 个安全封装 + 20 个 5GSM） |
| IE 定义 | 177 个，结构完整 |
| 内容行 / IE 出现项 | 669 / 427 |
| DescriptorSet | 当前 vendored examples 不包含此派生二进制工件 |
| Descriptor SHA-256 | 不适用于当前仅复制 .proto 源文件的 examples 快照 |
| 结构验证 | PASS 10017 / FAIL 0 / SKIP 73 / PARTIAL 0 |

这是一份结构完整度较高的 Schema，不代表 Codec Runtime 已完成。该包记录 3 条 INCOMPLETE 规则和 258 条 SEMANTIC_ONLY 外部上下文存在条件。完整 NAS 二进制 Decode/Encode 尚未实现。rights_status 仍为 review-required。参见本地 [NAS Schema 副本](../../../../../tests/fixtures/upstream/NAS/README.md)和[来源登记表](../../../../../tests/fixtures/upstream/README.md)。原始结构审计数据保留在 references/formal-verification 中。

### 22.2 修改前先做映射

修改 Schema 前，必须先使用现有 Schema 检验通用设计。为 833 条规则注册表中的每个影响线缆格式的自定义选项、消息/字段元数据和规则负载建立源到 CoreSyntax 映射。包括条件、外部上下文依赖、Layout Step、长度/计数推导、Placement、委托、一致性、固定/保留/共享位区域、Discriminator 和方向规则。

按[推导 §15.3](derivation-and-instantiation.zh-CN.md)分别记录源正确性与处理方式。Defective 和 Generic gap 可以并存。

不能因为选项字段存在或 Load 成功就推断已支持。只有 Load、Decode、Encode、拒绝、资源和组合语义都定义后，某规则类型才算有设计支持。

### 22.3 最小修改原则

Schema First 要求先从协议确定线上语义，再检查现有描述。错误、歧义、相互冲突的定义和缺失的执行边界都应提出源修订。即使 Load 能绕过，仍要记录缺陷和迁移影响。不得为了适配首版 CoreSyntax 或偏好的 Rust 表示而重做 Schema。不得创建平行 NAS Schema、重复规则目录或消息专属 Codec 描述。

只有映射审计证明存在规范要求缺失、语义差异无法表达、无法通过无损规范化解决的歧义/矛盾，或已验证的 Schema 正确性/来源缺陷时，才提出修订。固定副本不得静默修改。

提出修改前，必须记录协议条款、准确的 Descriptor/规则、当前表示、规范化能否保留完整合同、必要修订、兼容性影响及所需证据更新。兼容性以修订后语义正确为前提。源修订和本地快照刷新必须单独评审。未经明确授权，不得修改固定示例。

### 22.4 Schema 是符合性实例，不是通用语言

NAS 是第一个真实世界符合性实例。它用于发现通用语义缺口，但不定义通用引擎的名称或内部结构。通用模型必须在不增加 NAS 专属分支的情况下保留有效 NAS 语义。PFCP 必须独立盘点，以检验相同构造器是否仍然协议无关。

## 23. Schema Language 合同边界

Schema Language 是有版本的源描述合同。它由受支持的 Protobuf Descriptor 子集、类型化 Custom Options、Registry Schema 与引用规则、Profile 声明、来源元数据和兼容性规则组成。它不等同于某一个协议 Schema 实例，也不等同于 CoreSyntax Grammar。

该合同必须明确：
- 允许的 Protobuf 字段类型、基数、显式 Presence 形式、oneof 和嵌套规则；
- 每个 Custom Option 的稳定身份、类型、允许挂载位置、必选/可选状态、默认语义和版本；
- Registry 键唯一性、负载类型、引用解析、顺序和版本兼容；
- Profile 选择，以及 DescriptorSet、Options、Registry 和协议基线之间的精确关联；
- 未知扩展的保留和 fail-closed 分类；
- 静态校验和可复现生成工件身份。

必须正确区分变化类型：使用现有描述能力新增消息/字段，属于 Schema Instance 变化；新增可复用 Option 或 Registry 语义，属于 Schema Language/Contract 变化，必须版本化并评审；新增 CoreSyntax 构造属于通用引擎语言变化，必须单独论证通用充分性。三者不能混为一谈。

NAS 与 NEWNAS 必须作为不同 SourceContract 隔离加载。固定 NEWNAS 快照为 NewNAS 6G UL/DL Cooperation Protocol v0.5 的 Schema 2.2.0 / Registry v6；固定 NAS 快照为 3GPP TS 24.501 V19.6.2 的 Schema 2.4.0 / Registry v8。不得混用两者的 Options、公共类型或 Registry。精确来源和 include root 见 examples/README.md。

## 选择联合 RC1 输入

选一个 [NAS 入口](../../validation/nas/nas-schema-mapping.zh-CN.md#joint-nas)及传递导入。公共词汇与固定库构成同一个版本族。生成器输出的全文件清单只用于审计，其中有 58 个 PROFILE 所有者，作为 Load 请求须拒绝。合法请求有一个根、一个注册表，且不导入旧选项。保留 NasIeFormat **值枚举**以维持未知 IE 观察的公开类型。历史和候选生成模块不能进入同一全局描述符池。源路径、扩展族或生成导入变化后，即使 PB 编号相同也需要独立制品身份。
