# 双语术语表 / Bilingual terminology

This table supports the two editions and the overview. It explains the terms used in this publication; the normative definitions remain in `docs/engineering/language/semantic-contracts.md` and the other owner documents. Identifiers and status labels are not translated.

| English | 中文 | Meaning / where used |
|---|---|---|
| Presence | 存在性 | `Absent` or `Present(A)`; distinct from the value being zero. Chapter 7 (D05). |
| Absent | 缺席 | No value; not the same as zero. |
| Present | 呈现 / 存在值 | Carries a value, including 0, false and empty content. |
| Wire presence | 线上存在性 | Actual byte presence decided by tag, format, direction and condition; not PB presence. |
| T / L / V | 标签 / 长度 / 值 | NAS wire components; T gives a tag, V content, L measures content. |
| TV / LV / TLV | 标签值 / 长度值 / 标签长度值 | Use-site combinations; `LV_E` and `TLV_E` use two length octets. |
| IEI | 信息元素标识 | The number identifying/selecting a NAS IE; a field number is not an IEI. |
| Selector | 选择器 | C4's typed key, rows, mode and miss handling; shared by local and entry selection. |
| Shared span | 共享跨度 | A bit interval accessed by several fields/arms on one path; one advancing owner and disjoint writers. |
| Placement | 定位 / Placement | Historical anchor/segment concept. V1 has no such PlanNode; the returned cursor gives position. |
| `LAYOUT` | 物理布局参数 | Explicit partition of a field-level shared physical unit; does not advance the cursor. |
| `GROUP_BITS` | 分组位宽 | Groups consecutive unguarded fixed-width scalars into one 1–64-bit atomic access. |
| `FRAME` | 边界帧 | Establishes a child bound by FIXED, PREFIX_BITS, LENGTH or REST. |
| `DERIVE` | 声明式推导 | Derives an unsigned carrier from a measured span, physical count or typed expression; not self-recursive. |
| Count | 计数 | Number of physical items; logical and physical counts may differ. |
| Boundary / Length | 边界 / 长度 | The exclusive endpoint of a child region; length measures content in octets or bits. |
| Sequence (C2) | 顺序 | Passes an exclusive bound, visible facts and exit checks in declaration order. |
| Choice (C4) | 选择 | Selects an arm, singleton, empty value or rejection by key before reading. |
| Repeat (C6) | 重复 | Repeats under a fixed count, derived count, exact region exhaustion or bounded terminator. |
| Delegate (C10) | 外部委托 | A real external action; Load binds interface, revision, extent, resources and error contract. |
| BoundedRegion (C3) | 有界区域 | Establishes a checked local ceiling, confines all child actions and restores outer continuation. |
| Primitive (C1) | 原始访问 | Acquires or emits the next typed bits/bytes; a mask is the unique primary access. |
| Occurrence | 出现 | A list item with an independent boundary and physical index; even an ignored item consumes rank. |
| Physical rank | 物理秩 | `1 + # {j < i : field(j) = f}`; `First(N)` counts later-ignored occurrences. |
| Projection | 投影 | Maps physical occurrences to kept values, occurrence records and excluded spans; never replays skipped values. |
| Load | 加载 | Checks a declaration and builds the normalized plan; executes no codec and invokes no delegate. |
| SourceContract | 源合同 | A set of source declarations with fixed entry, direction, imports, library and revision. |
| CoreSyntax | 核心语法 | This language's six structural PlanNode forms. |
| PlanNode | 计划节点 | A composable constructor rule; not a field identity. |
| ProfilePlan | 协议计划 | The immutable plan generated from declarations; CallState cannot mutate it. |
| `EncSpec` / `DecSpec` | 发送 / 接收规格 | Two independent relations; round-trip is derived from T5/T6 only on a compatible domain. |
| `CanonEnc` | 规范编码限制 | An additional canonical-output requirement over the send relation, not a language default. |
| A0–A8 | 证明分层 | Eight numbered assurance layers: requirements, declaration, composition, comparison, load, compilation, Rust refinement and Python delivery. |
| T5 / T6 / T7 | 接收 / 发送 / 条件往返 | The two direction propositions and the conditional round-trip proposition. |
| PARTIAL | 部分完成 | In the pinned #55 progress table: started but parent obligation not closed; not “proved.” |

## Status vocabulary not to translate

`PROPOSED`, `FROZEN`, `ACCEPTED`, `PARTIAL`, `OPEN`, `DEFERRED`, `DRAFT`, `UNMERGED`, `NOT_RUN`, `UNSUPPORTED`, `SEMANTIC_ONLY`, `EXECUTABLE`. Keep the original label and its scope.
