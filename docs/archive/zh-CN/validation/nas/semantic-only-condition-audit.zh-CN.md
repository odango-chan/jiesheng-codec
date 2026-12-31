# NAS SEMANTIC_ONLY 条件审计——Registry v8

**结论：** 元数据边界审计 PASS；不声称已重新完成全部协议条款审计。  
**目的：** 确认 258 条 `SEMANTIC_ONLY` 条件究竟是无状态线缆 Codec 的依赖，还是更高层协议符合性校验所使用的元数据。

## 1. 固定来源

本次审计使用已经 vendored 到 `examples/NAS/` 的确切 NAS Schema 快照。

- 来源仓库：`odango-chan/ca-schemas`
- 来源提交：`73b5a7cba27c92217933cec87d414cf408812888`
- Schema：`2.4.0`
- Registry：`v8`
- Registry 总数：**833 条规则**
- Conditional 规则：**380 条**
- 权威源文件：`packages/ca/protocol/nas/v1/nas_rules.proto`
- 生成且经过字节一致性检查的投影：`packages/ca/protocol/nas/v1/conditional-rules.json`
- `nas_rules.proto` Blob SHA：`a5bd9f532c380109c4ee103d351c47d130a0027d`
- `nas_options.proto` Blob SHA：`4feb308f9fea661eb532fc5c085753b0aa0dd947`
- `conditional-rules.json` Blob SHA：`cfd5d563ea6fe067255de527a08e389dd0cb2f2a`

本仓库中的 `examples/NAS/schema/nas_rules.proto` 和 `examples/NAS/nascodec/v1/nas_options.proto` 具有相同 Blob SHA。因此，本次审计基于固定来源，不依赖浮动分支。

## 2. 重新统计结果

| Conditional 就绪状态 | 规则数 | 对基础结构 Codec 的含义 |
|---|---:|---|
| `EXECUTABLE` | 122 | 条件表达式可从线上报文/消息事实推导，不需要外部 Context Flag。 |
| `SEMANTIC_ONLY` | **258** | 保留类型化条件元数据；基础结构 Codec 不执行这些条件。 |
| 合计 | **380** | |

258 条 `SEMANTIC_ONLY` 规则均恰好包含一个 Binding。

### 2.1 Scope 分布

| 声明的 Scope | Binding 数 |
|---|---:|
| `encode` | 172 |
| `both` | 86 |
| 仅 `decode` | 0 |
| 合计 | 258 |

Scope 描述更高层语义适用性规则在哪个方向上有效。它**不代表**该规则是线缆布局前置条件，也不代表公共 Decode/Encode 需要 Context 参数。

### 2.2 Presence Relation 分布

| Relation | Binding 数 |
|---|---:|
| `SUFFICIENT_ONLY` | 197 |
| `NECESSARY_ONLY` | 58 |
| `BICONDITIONAL` | 2 |
| `ADVISORY` | 1 |
| 合计 | 258 |

`presence_relation` 属于协议语义元数据。NAS Options 合同明确规定：基础结构 Codec 保留该关系，但不执行该关系的校验。

### 2.3 表达式事实组成

258 条表达式中共有：

- 372 个 `context-flag` 操作数；
- 20 个 `field-value` 操作数；
- 18 个 `field-presence` 操作数；
- 256 个不同的 Context Key。

258 条规则全部至少包含一个 `context-flag`。部分表达式还会将外部适用性事实与当前消息的字段值/存在性事实组合起来。这些 Flag 涉及 UE/Network 意图、能力、过程结果和协议状态。不能将它们全部笼统称为跨消息/会话状态；其生命周期属于更高层协议模型。

## 3. 关键线缆布局交叉检查

NAS Layout Registry 中共有 **64 个** `CONDITIONAL_BLOCK` 引用。

将这些引用与全部 258 个 `SEMANTIC_ONLY` Rule ID 直接比对，结果如下：

- 被 `CONDITIONAL_BLOCK` 引用的 semantic-only Rule ID：**0**；
- 全部 64 个 Conditional Block 引用均指向 `EXECUTABLE` 规则。

122 条 `EXECUTABLE` 条件规则不包含任何 `context-flag` 操作数。它们使用的表达式操作数是从消息中推导的 `field-value`、`field-presence` 和 `message-direction` 事实。

这是本次审计最关键的边界：**固定 Registry v8 中，没有任何一条 SEMANTIC_ONLY 规则被用作线缆 Conditional Block 条件。** 它们不决定基础结构 Codec 的字节消费、字段边界、重复终止或线缆分支选择。

## 4. 对 Jiesheng Codec 的正确解释

此前使用“258 条 external-context 条件”这一说法，容易被误解为“公共 Codec 调用方必须提供 258 个事实”。这不是源合同的含义。

NAS Options 合同明确规定：

- `CONTEXT_FLAG` 无法从线上数据推导；
- 它保留给语义适用性校验使用；
- 基础结构 Codec 不要求这些 Flag，也不执行这些表达式；
- `NasConditionRule.context_description` 为更高层过程校验器记录这些 Key；
- 线缆 `CONDITIONAL_BLOCK` 必须使用 wire-executable 规则，不能使用 `SEMANTIC_ONLY` 规则。

因此，V1 公共 API 仍然保持无状态：

```python
decoded = codec.decode(message_bytes)
encoded = codec.encode(message_value)
```

基础 Codec 的行为应当是：

1. **Decode：** 根据线上实际标识符和封装规则识别可选 IE。解析并保留实际出现的字段。不能仅因为缺少外部适用性事实就拒绝报文。
2. **Encode：** 编码调用方结构化值中实际存在的字段。不推测调用方的协议意图，也不根据外部状态替调用方决定是否加入可选字段。
3. **Load：** 校验类型化元数据和规则引用。将 `SEMANTIC_ONLY` 条件作为不可执行的语义元数据保真保留。不得将其 Lowering 成线缆布局执行节点。
4. **高层校验：** 独立的协议符合性组件可以使用自己的过程/状态模型评估这些保留规则。该组件不属于通用 Codec API，不能变相塞进 `decode()` 或 `encode()`。

这个边界不声称基础 Codec 已完成 NAS 全部协议语义校验。它只说明：基础结构 Codec 无需调用方提供协议 Context，也能解析和输出 Schema 声明的线缆结构。

## 5. 必须修正的设计表述

- 删除任何暗示 258 条规则都是未解决线缆依赖、会阻断无状态 Decode/Encode 的表述。
- 在源元数据中保留 Rule ID、类型化表达式、Scope 和 Presence Relation，并保证无损。
- Load 必须区分 wire-executable 条件与 semantic-only 条件。
- 如果线缆布局构造尝试执行 `SEMANTIC_ONLY` 规则，必须拒绝。
- V1 公共 Codec API 不暴露 `context=`、`DecodeContext`、`EncodeContext` 或 `CallerInput`。
- 将完整协议符合性校验保留为范围独立的后续层。

## 6. 证据边界

本次审计对固定 Registry v8 的元数据进行机械分类，并核验其与线缆布局引用的关系。它**没有**重新阅读全部 258 条 3GPP 规范条款，没有证明每条源条件本身都正确，也没有证明 Runtime 实现正确。源仓库 Phase 2-F.3 报告记录了另外一轮针对 380 条条件规则的 Presence Relation 复核及其剩余审查事项。NAS 权利状态仍为 `review-required`。

## 7. 机器可读清单

[semantic-only-conditions-registry-v8.csv](../../../../engineering/profiles/nas/semantic-only-conditions-registry-v8.csv) 每条规则一行，共 258 行，包含稳定 Rule ID、Message/Field、规范引用、Scope、Presence Relation、Context Key 和表达式操作数类型。它是固定版本的审计摘录，不是第二份事实源；权威定义仍然是来源 DescriptorSet/Registry。
