# Formal Verification Traceability Ledger

**Status:** initial audit baseline; not an acceptance record  
**Evidence baseline:** 2026-12-28  
**Proof-plan alignment:** 2026-12-30 · Claims clarified in §§2–3, 7, 10, 12 and 16. Proof and implementation status unchanged.  
**Authority:** this is the single cross-artifact requirement/theorem ledger required by docs/verification/formal/AGENTS.md. Extend this file; do not create parallel T0–T8/F01–F08 trackers.

<a id="assurance-map"></a>
## A0–A8 · Input coverage / 输入覆盖

[Plan §2.1](../formal-verification.md#coverage-proof) · [方案 §2.1](../formal-verification.zh-CN.md#coverage-proof) · [Contract §5.5](../../../design/schema/semantic-contracts.md#domain-coverage) · [合同 §5.5](../../../design/schema/semantic-contracts.zh-CN.md#domain-coverage)

[Final outline](../reviews/PROOF-OUTLINE-2026-12-30.md) · [定稿](../reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md) · [#35 · 4baa4cb3](https://github.com/odango-chan/jiesheng-codec/commit/4baa4cb3113a393439c9baf6a839e8092ff7b0a4) · [dev · 11cf2aaa](https://github.com/odango-chan/jiesheng-codec/commit/11cf2aaaed8eb8f92fb4eea6c1fafafdf0534f4e)

**Proposed routing / 归属提案。** Track each claim by layer, scope and serial, retaining its original source key. No new serials allocated. / 按层次、范围和流水号追踪命题，保留原来源键。本次不分配新号。

| Current responsibility / 当前归属 | Evidence and limits / 证据及边界 |
|---|---|
| A0 → A1 | Clause review, independent input partition, feasible outcomes. Human extraction remains an assumption. / 条文评审、独立输入划分、处置可行性。人工提取仍为假设。 |
| A2 → A3 | Interpret declarations and derive outcomes, using T2–T4 for composition. / 解释声明并推导结果。组合使用 T2–T4。 |
| A4 · F07, T5/T6 dependencies / 关联 | Check both directions of representation, nonempty outcomes and inclusion. [ABBA](../formal-verification.md#abba-domain) is a framing comparison only. / 核对双向表示、结果非空和包含。[ABBA](../formal-verification.zh-CN.md#abba-domain) 仅比对外框。 |
| A5 → A6 | T1 admission and rejection. T0 preserves full relations both ways, metadata and observable budget prefixes at each step. / T1 准入与拒绝。T0 逐步双向保持完整关系、元数据及可观察预算前缀。 |
| A7 → A8 | T5/T6 per-input execution. T8 simulates the bound policy, then check each caller choice and artifact. / T5/T6 逐输入执行。T8 模拟已绑定策略，再核对调用方选择与制品。 |

[Choice audit](../formal-verification.md#choice-proof) · [选择审计](../formal-verification.zh-CN.md#choice-proof) · [Contract](../../../design/schema/semantic-contracts.md#execution-adequacy) · [合同](../../../design/schema/semantic-contracts.zh-CN.md#execution-adequacy)

**Proposed / 提案.** Replaces the per-result execution obligation in §16.3 at dd13aa14. Preserve §16.4 equivalence. Recheck any dependency on reachability of all alternatives. Finite checks in §§2.1 and 7.2 confer no proof credit. / 修订 dd13aa14 的 §16.3 逐结果执行义务，保留 §16.4 等价要求。复查依赖全部候选可达的命题。§2.1 和 §7.2 的有限核验不提升证明状态。

<a id="chain-audit"></a>
## A0–A8 · Consistency review / 整体一致性复核

[Joint checks](../formal-verification.md#delivery-audit) · [联合核验](../formal-verification.zh-CN.md#delivery-audit) · [Load](../../../design/schema/semantic-contracts.md#load-totality) · [加载](../../../design/schema/semantic-contracts.zh-CN.md#load-totality)

**Source check · 2026-12-30.** Checked all 302 keys below against the pinned English and Chinese texts. The historical columns contain 83, 45, 147, 19 and 8 entries respectively. There are 297 distinct ID strings. Count OC-P1–OC-P5 separately in §12.14 and §12.42. This verifies references only. Preserve the original key and evidence. For new claims use one primary layer per proposition and record dependencies separately. Do not infer current ownership by shifting column numbers.

**来源核对。** 下表 302 个键均可在固定中英文来源中定位。旧五列分别有 83、45、147、19、8 项，共 297 种编号文本。§12.14 与 §12.42 的 OC-P1–OC-P5 分开计数。此次全量检查仅验证引用。保留原键和证据。新命题按主层归属并另记依赖，不按列号平移。

| Source keys / 来源键 | Recheck before reuse / 复用前复核 |
|---|---|
| PR #28 §12.3 SP-01–06 · §12.3.1 REL-P1–P6 | Keep selector and relation distinct. Check A3 uniqueness and consumption, A4 direction, A5 extraction, A6 key preservation and A7 execution separately. / 分开保留选择器和关系。分别核对 A3 唯一性及消费、A4 方向、A5 读取、A6 键保持和 A7 执行。 |
| PR #28 §12.6 SU-P1, SU-P4, SU-P6 | T1 classifies support. T0 checks all published plans. A restricted profile needs its own A4 scope. / T1 判定支持范围，T0 核对全部发布计划。受限 Profile 独立确定 A4 范围。 |
| PR #28 §12.7 VB-P3–P6 · U1 NI-P6, NI-P15 | Check every public representation, absence and zero, then failure publication and rollback. Generated class identity alone cannot establish A8. / 逐项核验公开表示、缺席与零，再核对失败发布和回退。仅生成类身份不足以证明 A8。 |
| PR #28 §12.8 ER-P1–P6 · U1 NI-P19 | Preserve all options at A6. Check the fixed policy, first denied charge, delegation and recovery at A7. / A6 保留全部允许选项。A7 核对固定策略、首个拒付、委托与恢复。 |
| U1 NI-P17, NI-P23, NI-P27, NI-P31 | Separate procedure state and profile changes from semantics-preserving compilation. Recheck affected A0–A4 premises first. / 过程状态、Profile 变更与保义编译分开裁决，先复查受影响的 A0–A4 前提。 |

**Still open / 仍待核实。** Full claim-by-claim migration, actual generation and loading evidence, Rust binding, wheel provenance and platform runs remain open. The checks in §§2.1 and 7.2–7.3 are finite design counterexamples only. / 逐命题迁移、实际生成与加载证据、Rust 绑定、wheel 来源和平台运行仍待完成。§2.1 和 §7.2–7.3 只提供有限设计反例。

## Historical A0–A5 routing at 173f7e2b / 旧版归属

The labels through the end of this historical map (before §1) refer to [the original plan](https://github.com/odango-chan/jiesheng-codec/blob/173f7e2b357a5288773d39ab32366d75f8d64d38/docs/verification/formal/formal-verification.md). Reclassify by proposition when revisited. / 下文至第 1 节前按[原版方案](https://github.com/odango-chan/jiesheng-codec/blob/173f7e2b357a5288773d39ab32366d75f8d64d38/docs/verification/formal/formal-verification.zh-CN.md)理解。复查时按命题重新归类。

**Proposed routing only.** A0 is the existing source citation and any necessary decision on the same mapping. It has no separate obligation column. Assign one primary review question per entry. Retain every original claim, dependency, counterexample and status in its pinned source. The table adds no proof credit. Apply §4 to change status.

**归类提案。** A0 直接复用映射中的出处及必要裁决，不单设义务列。每项按首要评审问题归类。原命题、依赖、反例和状态以固定来源为准。本表不提升证明状态。变更状态遵循第 4 节。

- #32 · §§2–3, 6 below / 下文第 2、3、6 节 · [Ledger / 台账](https://github.com/odango-chan/jiesheng-codec/blob/7571f84ce755e4ef913ff89332dc7cd06dcecf6a/docs/verification/formal/traceability/TRACEABILITY.md)
- #28 · §§12.1–12.45 · 271 entries / 条 · [EN](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md) · [中文](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.zh-CN.md)
- U1 · NI-P1–NI-P31 · 31 entries / 条 · [EN](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md) · [中文](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.zh-CN.md)

Key each feature by (revision, section, ID). OC-P1 through OC-P5 in §12.14 (ordered composition) and §12.42 (object sets) are distinct. Use the NI heading or paragraph for U1. The 302 entries have 297 distinct ID strings. Do not deduplicate by spelling.

特性按（修订、章节、编号）定位。第 12.14 节的有序组合与第 12.42 节的对象集各有 OC-P1 至 OC-P5。U1 按 NI 标题或段落定位。302 条记录有 297 种编号文本，不得按同名合并。

| Source / 来源 | A1 · Language / 语言 | A2 · Profile | A3 · Compile / 编译 | A4 · Rust | A5 · Delivery / 交付 |
|---|---|---|---|---|---|
| #28 §12.1 | RV-03, RV-04, RV-05, RV-06 | — | RV-07 | RV-01, RV-02 | — |
| #28 §12.2 | RX-P2, RX-P3 | RX-P4, RX-P5 | RX-P1 | RX-P6 | — |
| #28 §12.3 | SP-02, SP-03, SP-04, SP-05 | — | SP-01 | SP-06 | — |
| #28 §12.3.1 | REL-P3, REL-P4, REL-P5 | — | REL-P1, REL-P2 | REL-P6 | — |
| #28 §12.4 | QC-P2, QC-P3 | QC-P4, QC-P5 | QC-P1 | QC-P6 | — |
| #28 §12.5 | FM-P2, FM-P3 | FM-P4, FM-P5, FM-P7 | FM-P1, FM-P8 | FM-P6 | — |
| #28 §12.6 | SU-P2, SU-P3 | SU-P4 | SU-P1, SU-P6 | SU-P5 | — |
| #28 §12.7 | VB-P2 | — | VB-P1 | VB-P6 | VB-P3, VB-P4, VB-P5 |
| #28 §12.8 | ER-P2, ER-P3, ER-P4, ER-P5 | — | ER-P1 | ER-P6 | — |
| #28 §12.9 | — | RA-P5 | RA-P1, RA-P2, RA-P3, RA-P4, RA-P6 | — | — |
| #28 §12.10 | LC-P2, LC-P3 | LC-P4 | LC-P1, LC-P5 | — | — |
| #28 §12.11 | CS-P2, CS-P3 | CS-P4 | CS-P1 | CS-P5 | — |
| #28 §12.12 | LB-P2, LB-P3, LB-P5 | LB-P4 | LB-P1 | — | — |
| #28 §12.13 | PT-P2 | PT-P3, PT-P4 | PT-P1 | PT-P5 | — |
| #28 §12.14 | OC-P2, OC-P5 | — | OC-P1, OC-P3, OC-P4 | — | — |
| #28 §12.15 | MC-P1, MC-P2, MC-P3, MC-P4, MC-P5 | — | — | — | — |
| #28 §12.16 | IR-P2, IR-P3, IR-P4, IR-P5, IR-P6 | — | IR-P1 | — | — |
| #28 §12.17 | CL-P2, CL-P3, CL-P4, CL-P5 | — | CL-P1, CL-P6 | — | — |
| #28 §12.18 | QM-P3 | — | QM-P1, QM-P2, QM-P4, QM-P5 | — | — |
| #28 §12.19 | — | — | BR-P1, BR-P2, BR-P3, BR-P4, BR-P5 | — | — |
| #28 §12.20 | — | — | PS-P1, PS-P2, PS-P3, PS-P4, PS-P5 | PS-P6 | — |
| #28 §12.21 | — | — | ST-P1, ST-P2, ST-P3, ST-P4 | ST-P5, ST-P6 | — |
| #28 §12.22 | — | — | RP-P1, RP-P2, RP-P3, RP-P4, RP-P5, RP-P6 | — | — |
| #28 §12.23 | AV-P2, AV-P3, AV-P4, AV-P5 | — | AV-P1, AV-P6 | — | — |
| #28 §12.24 | DC-P3, DC-P4, DC-P5 | DC-P6 | DC-P1, DC-P2 | — | — |
| #28 §12.25 | PRS-P3 | PRS-P1, PRS-P2, PRS-P4, PRS-P5 | PRS-P6 | — | — |
| #28 §12.26 | JS-P2, JS-P3 | JS-P4, JS-P5 | JS-P1, JS-P6 | — | — |
| #28 §12.27 | EX-P2, EX-P3, EX-P4 | EX-P5 | EX-P1, EX-P6 | — | — |
| #28 §12.28 | — | — | RB-P1, RB-P2, RB-P3, RB-P4, RB-P5 | RB-P6 | — |
| #28 §12.29 | — | — | SY-P2, SY-P3, SY-P4, SY-P5, SY-P6 | — | SY-P1 |
| #28 §12.30 | — | — | IH-P2, IH-P3, IH-P4, IH-P5, IH-P6 | — | IH-P1 |
| #28 §12.31 | — | — | PB-P1, PB-P3, PB-P4, PB-P5, PB-P6 | — | PB-P2 |
| #28 §12.32 | BT-P3 | — | BT-P1, BT-P2, BT-P4, BT-P5, BT-P6 | — | — |
| #28 §12.33 | — | — | SC-P2, SC-P3, SC-P4, SC-P5 | SC-P6 | SC-P1 |
| #28 §12.34 | — | — | RL-P1, RL-P2, RL-P3, RL-P4, RL-P5, RL-P6 | — | — |
| #28 §12.35 | — | — | FD-P1, FD-P2, FD-P3, FD-P4, FD-P5, FD-P6 | — | — |
| #28 §12.36 | — | — | BK-P1, BK-P2, BK-P3, BK-P4, BK-P5 | BK-P6 | — |
| #28 §12.37 | — | RG-P4, RG-P6 | RG-P1, RG-P2, RG-P3, RG-P5 | — | — |
| #28 §12.38 | LS-P3 | LS-P2, LS-P4, LS-P5 | LS-P1, LS-P6 | — | — |
| #28 §12.39 | CU-P3, CU-P4 | CU-P5 | CU-P1, CU-P2, CU-P6 | — | — |
| #28 §12.40 | JR-P3, JR-P4 | JR-P2, JR-P5 | JR-P1, JR-P6 | — | — |
| #28 §12.41 | OT-P3 | OT-P2, OT-P4, OT-P5 | OT-P1, OT-P6 | — | — |
| #28 §12.42 | OC-P5 | OC-P3, OC-P4 | OC-P1, OC-P2, OC-P6 | — | — |
| #28 §12.43 | UB-P4, UB-P5 | — | UB-P1, UB-P2, UB-P3, UB-P6 | — | — |
| #28 §12.44 | PE-P3, PE-P4 | PE-P6 | PE-P1, PE-P2, PE-P5 | — | — |
| #28 §12.45 | ES-P4 | ES-P6 | ES-P1, ES-P2, ES-P3, ES-P5 | — | — |
| U1 · NI | NI-P3, NI-P13, NI-P18, NI-P19, NI-P20, NI-P24, NI-P25, NI-P29 | NI-P4, NI-P8, NI-P10, NI-P12, NI-P16, NI-P17, NI-P26, NI-P30 | NI-P1, NI-P2, NI-P5, NI-P7, NI-P9, NI-P11, NI-P14, NI-P21, NI-P22, NI-P23, NI-P27, NI-P28, NI-P31 | NI-P15 | NI-P6 |
| §2 | T2, T3, T4, T5, T6, T7 | — | T0, T1 | T8 | — |
| §6 | F01, F02, F03, F04, F05, F08 | F07 | F06 | — | — |
| §3 | FV-AUD-001, FV-AUD-004, FV-AUD-005, FV-AUD-006, FV-AUD-007, FV-AUD-008 | — | FV-AUD-002 | FV-AUD-003, FV-AUD-009, FV-AUD-010 | — |

### Dependencies and open boundaries / 依赖与未闭合边界

- **A1** uses T2–T7 for abstract properties. T1 draws its well-formedness rules from A1. See A1.1–A1.6 for the separate coverage argument. A constructor list or a minimality result cannot establish it.
- **A2** uses A0 and A1. PRS-P1 needs clause provenance. NI-P17 concerns an upper-layer procedure outside the base Codec. A Profile change in NI-P23 or NI-P31 needs a new A2 decision before A3 comparison.
- **A3** preserves the A1 meaning of a fixed source. A2 independently justifies its use for the protocol. F06 also contains A1 dispatch results. F07 instance evidence relies on A1 round-trip premises.
- **A4** checks actual execution against A1 and A3. T8 remains open without code binding. **A5** requires the applicable A4 scope plus binding and build evidence. VB/PB/NI adapter and tooling evidence alone cannot establish wheel correctness.
- FV-AUD-008 spans the T/F crosswalk and FV-AUD-010 spans trusted boundaries. Recheck affected layers when premises, source, compiler, runtime, binding or artifacts change. No new end-to-end theorem series.

A1 的抽象性质还须配合覆盖论证。T1 的良构规则来自 A1。A2 依赖 A0 和 A1，PRS-P1 要核对条款出处。NI-P17 属于公共 Codec 之外的上层过程。NI-P23 或 NI-P31 若改变 Profile，先重审 A2，再做 A3 比较。A3 保持固定源的 A1 语义，协议符合性由 A2 另验。F06 含 A1 分派结果，F07 实例依赖 A1 往返前提。A4 对照 A1 和 A3，T8 尚需代码绑定。A5 依赖对应 A4 范围及绑定和构建证据。适配器与工具证据不能推出 wheel 正确。FV-AUD-008 跨 T/F 映射，FV-AUD-010 跨可信边界。前提、源、编译器、运行时、绑定或制品变化时复查相关层。端到端组合不另编定理系列。

## 1. Evidence baseline

- Jiesheng design PR: [#1](https://github.com/odango-chan/jiesheng-codec/pull/1), Draft/Open, unmerged.
- NAS proof consolidation: [nas-codec PR #152](https://github.com/odango-chan/nas-codec/pull/152), Draft/Open, unmerged.
- Consolidated proof branch: `integration/formal-codec-proof-consolidated-20261226`.
- Exact-head evidence recorded in PR #152 discussion: head `e87ce8adf53550152b2f3858e69aecd599a373fd`; Lean [run 51928956242](https://github.com/odango-chan/nas-codec/actions/runs/51928956242) SUCCESS; Go [run 51928956250](https://github.com/odango-chan/nas-codec/actions/runs/51928956250) SUCCESS.
- The CI result proves the listed Lean modules build and the registered theorem audit passes. It does not discharge the placeholder semantic predicates or establish Rust refinement.
- Jiesheng has no production Rust Codec implementation at this baseline. Every Rust mapping is therefore NOT_IMPLEMENTED unless a later exact source path is recorded.

## 2. Obligation ledger

| ID | Obligation / intended claim | Design source | Legacy mapping (provisional) | Existing Lean evidence | Rust target | Current status |
|---|---|---|---|---|---|---|
| T0 | Load fidelity and completeness. SourceContract(S) → CoreSyntax IR I preserves meaning and metadata and establishes well-formedness. I → immutable ProfilePlan D preserves both directions under valid bindings and a valid static plan. | docs/design/schema/compilation-design.md §9, docs/design/schema/semantic-contracts.md §5, docs/verification/formal/formal-verification.md §§2, 3, 7 | F06 candidate; confirm against theorem inventory | No source DescriptorSet model, Load relation, or source-to-plan preservation theorem identified in audited CodecModel | descriptor / contract / load — NOT_IMPLEMENTED | BLOCKED — semantic bridge absent |
| T1 | Exhaustive admission and rejection, including no publication. Separate artifact fidelity failures from detectable input errors. | docs/design/schema/semantic-contracts.md §§2.3–2.6, docs/design/generic-codec/schema-contract.md §§2–8; docs/verification/formal/formal-verification.md §§3–5 | F06 candidate; confirm exact mapping | CodecModel WF/support predicates are placeholders; existing registry/validation lemmas are abstract and not yet cross-mapped | load / error — NOT_IMPLEMENTED | BLOCKED — no non-vacuous unified contract |
| T2 | Primitive reads/writes, bit/byte order, bounds, cursor and neighboring-bit preservation | docs/verification/formal/formal-verification.md §5; docs/design/generic-codec/rust-runtime.md §§2–4 | F01 candidate | Abstract bit/byte, field, ByteArray, and Go-like byte-loop theorems exist in NAS Lean chain; exact theorem inventory and assumptions still need crosswalk | wire — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only; no Rust refinement |
| T3 | Layout composition, regions, sequence, choice, repeated/nested layout and Placement | docs/design/generic-codec/schema-contract.md §§2, 4–6; docs/verification/formal/formal-verification.md §§3, 5 | F03/F05/F06 candidates | Abstract append, field-list, Placement, scope, and selected CIoT lemmas exist; complete constructor composition not established | layout / placement — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only |
| T4 | Conditions, presence, references, lengths/counts and scope interpretation | docs/design/generic-codec/schema-contract.md §§3–4; docs/verification/formal/formal-verification.md §§3, 5 | F02/F04/F05 candidates | Abstract condition/presence, length/count, readiness and scope lemmas exist; unified semantics and all assumptions not reconciled | rules / value — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only |
| T5 | Decode soundness/completeness and required rejection behavior | docs/verification/formal/formal-verification.md §§2–4 | F02/F04/F06/F07/F08 candidates | CodecModel DecSpec is True; ModelDecode is an always-rejecting stub; no non-vacuous top-level Decode contract | decode — NOT_IMPLEMENTED | BLOCKED — no semantic model theorem |
| T6 | Encode soundness/completeness and prohibited-value rejection | docs/verification/formal/formal-verification.md §§2–4 | F02/F04/F06/F07/F08 candidates | CodecModel EncSpec is True; ModelEncode is an always-rejecting stub; no non-vacuous top-level Encode contract | encode — NOT_IMPLEMENTED | BLOCKED — no semantic model theorem |
| T7 | Conditional round-trip and canonicalization only on justified compatible domains | docs/verification/formal/formal-verification.md §§3–4 | F07 candidate | Selected abstract round-trip lemmas exist; no whole-plan theorem tied to independent EncSpec/DecSpec and normalization | encode / decode — NOT_IMPLEMENTED | BLOCKED — top-level domain and normalization absent |
| T8 | Rust refinement, safety, error mapping, resource bounds and termination | docs/design/generic-codec/rust-runtime.md §§1–6; docs/verification/formal/formal-verification.md §§4, 7–8, 12, 16 | F01/F02/F08 candidates | CodecModel refinement/error/resource predicates are placeholders; NAS proof assets model Go-oriented paths, not Rust | all runtime modules — NOT_IMPLEMENTED | NOT_STARTED / BLOCKED — Rust runtime and refinement absent |

**Important:** the F01–F08 mapping above is provisional. It is a navigation hypothesis, not a reconciled mapping or proof-completion status. Do not use it to claim any F-unit is closed.

## 3. Audit findings mapped to obligations

| Finding | Severity | Main affected obligations | Closure condition |
|---|---|---|---|
| FV-AUD-001 — placeholder semantics | BLOCKER | T0, T1, T5, T6, T8 | Non-vacuous independent specifications and successful/invalid vertical-slice theorems |
| FV-AUD-002 — missing source-to-plan preservation | BLOCKER | T0, T1 | DescriptorSet model, Load relation, preservation theorem, negative descriptors |
| FV-AUD-003 — empty Rust refinement | BLOCKER | T8 | Exact Rust representation relation and refinement theorems |
| FV-AUD-004 — weak value/wire domains | HIGH | T2–T5, T7 | Typed bounded bytes/values/presence/identity and well-formed contexts |
| FV-AUD-005 — rejection behavior unspecified | HIGH | T1, T5, T6, T8 | Must-accept/must-reject domains, stage/error contract and rejection proofs |
| FV-AUD-006 — resource/termination placeholders | HIGH | T3, T4, T8 | Constructor cost/progress semantics, composition and runtime refinement |
| FV-AUD-007 — constructor semantics incomplete | HIGH | T1–T7 | Closed grammar, evaluator relations, per-constructor Encode/Decode/failure/cost rules |
| FV-AUD-008 — missing T/F crosswalk | HIGH | T0–T8 | Exact theorem/module/assumption/commit inventory and reconciled F-unit mapping |
| FV-AUD-009 — Go/Rust migration boundary | MEDIUM | T0, T5, T6, T8 | Exact baseline and API/behavior compatibility matrix |
| FV-AUD-010 — trust boundary incomplete | MEDIUM | T0, T8 | Reviewed TCB and axiom/toolchain policy |

## 4. Mandatory row update rules

For every status change, include:
- exact repository, branch, commit SHA, and PR;
- exact design document section and Schema/standard version;
- exact Lean theorem/module and all assumptions, or an explicit NOT_MODELED;
- exact Rust module/type/function and commit, or NOT_IMPLEMENTED;
- exact positive, negative, boundary, malformed, and resource test IDs as applicable;
- exact CI run IDs and conclusions;
- reviewer and review date;
- counterexample or linked finding if blocked.

A CI run on a different SHA does not update the current row. A proof in an abstract model does not change the Rust status. A new message using existing constructors updates protocol-conformance evidence only; it does not create a new generic-engine proof obligation unless it introduces a new construct or changes semantics.

## 5. Immediate next actions

1. Reconcile the exact F01–F08 theorem inventory against the PR #152 consolidated head and its source PR ancestry.
2. Close the design of typed source/value/wire domains and the CoreSyntax constructor inventory.
3. Replace placeholder Load/WF/support semantics and define the DescriptorSet-to-plan relation.
4. Define independent non-vacuous EncSpec, DecSpec, RejectSpec, and ResourceSpec.
5. Implementation requires independent whole-design review, explicit Owner acceptance and separate authorization under the current formal plan §16.

No action in this ledger authorizes merging, releasing, modifying NAS Go/Schema, or starting a production Rust implementation.


## 6. Reconciled F01–F08 ↔ T0–T8 crosswalk (2026-12-28)

This section supersedes the provisional mapping in §2. It was reconciled against NAS Overnight Master Issue #50's F01–F08 table, Issues #40–#47, the 2026-12-25 coverage matrix, the consolidated proof manifest, and the 2026-12-26 PR #152 exact-head checkpoint. The crosswalk identifies reusable proof assets; it does **not** imply that any T obligation is fully discharged.

### 6.1 Legacy unit inventory

All eight legacy Issues remain OPEN in the retrieved GitHub state. Their recorded evidence/status is:

| Legacy unit | Existing proof assets in consolidated chain | Evidence status | Explicit remaining gap |
|---|---|---|---|
| F01 — bit reads/writes, widths, offsets, cross-octet | PlacementProof; SharedBufferProof; GoBitLoopProof; GoByteMaskProof; GoByteIndexProof; GoUInt8BridgeProof; GoByteUpdateProof; GoByteLoopProof (PRs #30–#37, #51) | PARTIAL — abstract kernel-checked models | No Go source refinement for slice/memory/integer/error behavior; no complete caller bounds/error contract |
| F02 — fixed/variable fields, lengths and consumption boundaries | LengthBoundary/Measure/Width proofs; count/remainder and exact-length characterizations; length read success/failure characterizations (PRs #52–#54, #69, #76, #93–#94, #117–#118) | PARTIAL — abstract arithmetic/selection models | No complete runtime derivation/count parser, dynamic field lookup, conditional overlap model or Go source refinement |
| F03 — shared octets, Placement and non-overlap | Shared-buffer proof; contiguous validator; sequential composition; shift algebra/structure/membership/bounds/disjointness characterizations (PRs #30, #32, #64, #70, #102–#105, #113, #115) | PARTIAL — abstract fixed-layout/composition models | No proof of the production R1 Element Layout interpreter; variable/conditional/repeated/nested segment combinations remain open; 24/24 is test inventory only |
| F04 — conditions, presence, branches and unknown branches | Three-valued condition AST, unknown short-circuit, first-true branch selection, readiness and rule-list aggregation/characterization (PRs #55, #68, #72, #80, #95–#96, #101, #112, #116) | PARTIAL — abstract condition/readiness models | No complete Descriptor rule-list walk, whole-message readiness or Decode/Encode evaluator equivalence |
| F05 — nesting, repetition, scope and references | Lexical lookup, nearest-scope/ambiguity/shadowing, instance stack/tree paths and resolution characterizations (PRs #56, #65, #74, #90, #97–#100, #106–#108, #110) | PARTIAL — abstract scope/instance models | No actual Protobuf graph construction, complete child ordering/sibling semantics, concrete reference evaluator or Decode/Encode equivalence |
| F06 — layout composition, dispatch and Descriptor execution coverage | Dispatch lookup, selector offsets/header extraction, registry well-formedness/checker/constructor, end-to-end registry/dispatch/wire consistency (PRs #57, #61–#62, #67, #73, #78, #82, #89, #111) | PARTIAL — abstract registry/dispatch models plus runtime tests | No full DescriptorSet-to-execution-path coverage or source Load preservation; formal pattern 71/71 and Placement 24/24 are test evidence |
| F07 — Decode/Encode round-trip and valid input domain | Message round trips, canonical reverse round trip, fixed/variable field-list round trips, optional presence, CIoT container model/descriptor instance and decoder acceptance characterizations (PRs #58–#59, #71, #77, #79, #83–#84, #88, #114, #123, #125–#126, #128–#132) | PARTIAL — abstract and selected model-level protocol-instance proofs | No full Descriptor-driven NAS message proof across variable/conditional/repeated/nested/Placement constructs; corpus replay remains empirical |
| F08 — invalid input, truncation, bounds, overflow and resources | Checked overflow/slices, micro-message rejection, first-error propagation, fuel-bounded traversal and exact success/failure/length characterizations (PRs #60, #63, #66, #75, #81, #85–#87, #91–#92, #119–#121) | PARTIAL — abstract error/resource models | No Go int/runtime error-code refinement or whole-Codec termination/resource-bound proof |

### 6.2 Canonical crosswalk

| Jiesheng obligation | Primary legacy unit(s) | Supporting legacy unit(s) | Reuse boundary |
|---|---|---|---|
| T0 — Source DescriptorSet → normalized plan fidelity/completeness | **No complete F-unit equivalent** | F06 registry/descriptor inventory | Reuse registry well-formedness/dispatch lemmas only after a source-descriptor mapping is defined. The source parser, option preservation, normalization and semantic-preservation bridge are new obligations. |
| T1 — CoreSyntax well-formedness, support and fail-closed Load rejection | F06 | F08, F04 | Reuse executable registry constructor/checker and rejection/error lemmas. They do not prove the complete Jiesheng Load contract or all unsupported descriptor rejection. |
| T2 — Primitive bit/byte operations and cursor bounds | F01 | F08 | Reuse abstract bit/byte/checked-slice theorems. Concrete runtime refinement remains a separate obligation; Go-targeted models do not prove Rust. |
| T3 — Layout composition, region ownership, sequence/nesting/repetition/Placement | F03 | F01, F02, F05, F06 | Reuse fixed-layout ownership, shift and composition mathematics. Add generic constructor composition for dynamic regions, variable lengths, repeated/nested layouts and compiler-produced plans. |
| T4 — Conditions, presence, lengths/counts and scope/reference interpretation | F04, F02, F05 | F06, F08 | Reuse abstract three-valued readiness, length selection and scope-resolution theorems. Add semantics for the complete CoreSyntax evaluator and source-to-plan mapping. |
| T5 — Decode soundness/completeness and rejection | F07 | F01, F02, F04, F05, F06, F08 | Reuse micro-message/field-list/selected CIoT decoder results only within their stated models. Whole-plan Decode semantics and completeness over an explicit accepted domain remain new. |
| T6 — Encode soundness/completeness and rejection | F07 | F01, F02, F03, F04, F05, F06, F08 | Reuse abstract field-list and selected message encoder results only within their stated models. Whole-plan Encode semantics and completeness over an explicit admissible-value domain remain new. |
| T7 — Conditional round-trip and canonicalization | F07 | F02, F03, F04, F05 | Reuse existing round-trip lemmas as local theorems. Define compatible domains, normalization, and byte-canonicality independently before composing them into whole-plan theorems. |
| T8 — Rust refinement, error mapping, resource/safety/termination | **No Rust-equivalent F-unit** | F01–F08 as mathematical/reference assets | All Go-oriented source correspondences must be treated as reference evidence only. A new Rust representation relation and per-entry-point refinement proof are required. |

### 6.3 Status interpretation and provenance

- F01–F08 Issues #40–#47 are all OPEN; the master tracking Issue #50 is OPEN. Their body status is a dated 2026-12-25 snapshot, not proof that every listed source PR is accepted or merged.
- Consolidation PR #152 is Draft/Open/unmerged. Its manifest records the stacked source proof PR chain through #150 and the unique `CodecModel.lean` contribution from independent PR #151.
- PR #152's 2026-12-26 comment records exact head `e87ce8adf53550152b2f3858e69aecd599a373fd`, Lean run 51928956242 SUCCESS and Go run 51928956250 SUCCESS. This is build/registered axiom-audit evidence, not semantic completion.
- `CodecModel.lean` at the consolidated branch is v0.43 and explicitly says it is a type/contract skeleton. `WF`, `CapabilitySet`, `Acquirable`, `SelectionWellDefined`, `TerminationAdmissible`, `ContextSchemaWellTyped`, `EncSpec`, `DecSpec`, `TraceSafe`, `M_proto`, `M_cap`, `W_proto`, `W_cap`, and all `Refine*`/error/resource predicates are placeholders returning `True`; `CostEnc`/`CostDec` are all-zero vectors; `ModelEncode`/`ModelDecode` always reject with `unsupportedProfile`.
- The README documents 76 proof-phase headings through Phase 8-M, but phase count/theorem count is not a correctness metric. The exact semantic boundary is determined by the theorem statements, assumptions, model definitions and implementation correspondence.

### 6.4 Updated audit disposition

FV-AUD-008 is **PARTIALLY RESOLVED as a documentation/traceability gap**: the canonical crosswalk is now explicit and linked to the existing theorem assets. It remains **OPEN as a proof-reconciliation task** until every theorem in the consolidated source is inventoried with fully qualified name, module, exact source commit, assumptions, axiom audit, and the exact legacy F-unit mapping. No T0–T8 obligation is marked complete by this update.


## 7. Exact Lean source inventory and review status (2026-12-28)

The source theorem inventory at NAS consolidated commit `e87ce8adf53550152b2f3858e69aecd599a373fd` is recorded in [LEAN-THEOREM-INVENTORY.md](../inventories/LEAN-THEOREM-INVENTORY.md). It enumerates 375 declarations in 88 modules; the explicit workflow axiom allowlist covers 357 and omits 18 declarations. Full theorem signatures/assumption normalization is still open.

The second-pass findings are recorded in [REVIEW-2026-12-28.md](../reviews/REVIEW-2026-12-28.md). In particular, existing generic-core and CIoT proofs use unbounded `List Nat` wire elements, generic-core imports the CIoT-specific module, and the CIoT descriptor snapshots are not connected to actual DescriptorSet loading. These results remain local mathematical/model evidence; they do not discharge generic Load, byte-domain Decode soundness, or Rust refinement.

The no-per-message-proof requirement is explicit: generic Load/Plan/Runtime theorems must quantify over all well-formed descriptors and plans within the supported CoreSyntax profile. Adding a message using existing constructors requires Schema plus automated profile/conformance validation, not a bespoke Lean theorem.


### 7.1 Signature-level inventory update

The exact full Lean declaration types for all 375 theorem declarations are now recorded in [LEAN-THEOREM-INVENTORY.md §7](../inventories/LEAN-THEOREM-INVENTORY.md), including module blob SHA, namespace, imports and explicit axiom-allowlist status. This closes signature extraction as a retrieval task; it does not yet close assumption normalization or per-theorem F/T mapping. The 18 declarations outside the explicit allowlist remain individually unaudited.


## 8. Theorem premise matrix and manual family reconciliation (2026-12-28)

The exact theorem signature extraction is complete for all 375 declarations. The follow-on [THEOREM-ASSUMPTION-MATRIX.md](../inventories/THEOREM-ASSUMPTION-MATRIX.md) records the syntactically extracted explicit `h*` premises, lexical premise tags, candidate legacy F-unit relevance, candidate T-obligation relevance, evidence-family classification, and axiom-allowlist status.

- 375 declarations classified across 88 theorem-bearing modules.
- 247 declarations contain at least one extracted explicit binder whose name begins with `h`.
- 128 declarations have no extracted explicit `h*` binder. This does not mean assumption-free: implicit instances, definition dependencies, imports and transitive axioms still require review.
- 357 declarations are in the current explicit axiom allowlist; 18 are not individually listed.
- Three `CodecModel.lean` declarations are contract-skeleton placeholders and are not legacy F-unit proof assets.

The machine-assisted F/T mapping is only a candidate worklist. It does not close any F-unit or T-obligation.

The manual source-level boundary analysis is recorded in [THEOREM-FAMILY-RECONCILIATION.md](../inventories/THEOREM-FAMILY-RECONCILIATION.md). It distinguishes bit/byte arithmetic, length/boundary arithmetic, conditions/readiness, abstract scopes, registry/dispatch, generic core/variant, selected CIoT instance, local message round trips, bounded error/fuel helpers and the placeholder CodecModel.

**Current semantic conclusion:** the legacy chain contains reusable local mathematical assets, but no current theorem establishes the complete SourceContract → actual Load → NormalizedPlan → independent Encode/Decode specification → Rust refinement chain. No T0–T8 or F01–F08 unit is closed by this inventory.


### 8.1 Exact CI axiom-output limitation

Inspection of the exact NAS workflow source, its run log, and the six affected Lean source modules confirms the 18 omissions are not individually printed by the current `#print axioms` path. The Lean action's built-in axiom audit is disabled; the custom Python allowlist checks 357 explicitly printed theorem names. All modules build and the logs contain no `sorryAx`, but the 18 omitted declarations' axiom dependencies remain UNKNOWN. See [THEOREM-ASSUMPTION-MATRIX.md §6](../inventories/THEOREM-ASSUMPTION-MATRIX.md).


## 9. Quantified theorem contracts and no-per-message proof rule

[CORE-MODEL-DESIGN.md §14](../history/core-model-design-2026-12-28.md) now states the universal theorem contracts for T0–T8: generic Load soundness/completeness/rejection; constructor-local T2–T4 semantics and composition; independent whole-plan Decode and Encode soundness/completeness; conditional round-trip/canonicalization; and exact-source Rust refinement/safety/resource obligations.

The no-per-message rule is explicit: the main generic theorem quantifies over every SourceContract and Plan satisfying the frozen profile and Load preconditions. Adding a message that uses existing constructors requires a Schema instance, generated/profile conformance evidence, and independent vectors—not a new hand-authored Lean theorem. A new proof is needed only for a genuinely new semantic constructor/rule or a protocol-specific claim not reducible to the generic contract.

These are theorem contracts for review, not accepted/frozen Lean declarations. No T0–T8 status is upgraded by writing them.


For current T5/T6 review, distinguish required terminal rejection from authorized local recovery. On a mandatory rejection with adequate prefix budget, verify prescribed error, stage and no partial publication. An earlier failed precharge follows Semantic Contracts §16.3.


## 7. Detailed semantic-contract design baseline — 2026-12-28

- Jiesheng design PR #1 remains Draft/Open and unmerged.
- Current detailed semantic proposal: [docs/design/schema/semantic-contracts.md](../../../design/schema/semantic-contracts.md).
- Exact branch: `design/rust-generic-codec-20261228`.
- Exact PR head at this ledger update: `8ae5f45892c4a1ae763004071f05a52d393a20e3`.
- The proposal defines bounded wire/value domains, typed identities and presence, coordinate frames, SourceContract/Load relations, candidate CoreSyntax, constructor-level Encode/Decode semantics, independent protocol denotations, operational execution relations, rejection, resource/progress, composition, no-per-message theorem, and counterexample classifications.
- This is design evidence only. No Lean semantic implementation, Rust implementation, or refinement proof is claimed.
- Remaining design gate: independently review the quantified relations and constructor rules; close the profile-specific open decisions; bind actual DescriptorSet extraction and Load output; select the Rust verification method/TCB. See §§14, 17–19 of the semantic-contract proposal.


## 8. First engineering implementation slice — 2026-12-28

- Added docs/design/generic-codec/wire-primitives-design.md as the concrete contract for NAS source bit-coordinate conversion, internal BitPos, bounded read/write, numeric width, shared-octet ownership, Sequence cursor semantics, Rust API, and WIRE-001..WIRE-020.
- Added explicit root output coverage policies, field-vs-plan responsibility, failure atomicity, error stage/state guarantees, and a DescriptorSet-to-plan mapping checkpoint.
- This is design-only. Rust implementation has not been started by this update; the slice requires review before implementation.


## 9. Rust primitive POC correction — 2026-12-28

- Updated src/lib.rs in commit 9d1aceb1db25adfb5f3258831d6369e67e92a357.
- Added BitRegion and bounded read_bits_in_region/write_bits_in_region helpers.
- Rejects width 0 and widths >64.
- Rejects unsigned values that do not fit the requested width before mutation.
- Uses checked byte-length-to-bit-capacity multiplication and checked offset addition.
- Added tests for shared-octet 0xB2 decode/encode, reverse disjoint write order, neighbor preservation (0xFF -> 0xBF), region bounds, zero/oversized width, value overflow with unchanged output, offset overflow, and capacity overflow.
- The exact-head Actions lookup for this commit returned no workflow run. The latest successful run visible in the repository was for an earlier commit and had only the original four tests; it must not be counted as validation of this update.
- Status: source change committed; exact-head CI pending; no claim of tested/pass until the new test suite runs.


## 10. Engineering-first review correction — 2026-12-28

The user's acceptance target is initial logical correctness and implementation guidance, not Lean readiness. Accordingly:
- Lean theorem inventory, T0–T8, and T8/TCB are future assurance work, not blockers for a bounded Rust slice.
- The mandatory current crosswalk is protocol clause/source Schema option → CoreSyntax/design contract → Rust module/API → executable acceptance tests.
- The detailed open engineering findings are in docs/design/generic-codec/reviews/generic-design-review-2026-12-28.md.
- The first Wire/Primitive/Sequence slice remains limited scope. It does not imply that Choice, Presence, Repeat, BoundedRegion, Placement, Delegate, Dispatch, or the complete NAS adapter are closed.


## 11. Generic engineering design review — 2026-12-28

- Added [GENERIC-DESIGN-REVIEW-2026-12-28.md](../../../design/generic-codec/reviews/generic-design-review-2026-12-28.md).
- Overall decision: architecture direction accepted as a working baseline; CoreSyntax and complete generic semantics remain CHANGES REQUIRED / NOT FROZEN.
- Findings GDR-001..GDR-012 cover Primitive/Sequence addressing, BoundedRegion parent cursor, Choice selector ownership, Presence fact availability, Repeat malformed remainder/terminator ownership, Placement activation/gaps, WriteMap ownership, resource accounting, plan cycles, unknown DescriptorSet option retention, output coverage/API mismatch, and Primitive/Rust-slice reconciliation.
- Updated SEMANTIC-CONTRACTS.md to remove Primitive's independent wire address, make the parent supply Sequence cursor or Placement region, define BoundedRegion's parent cursor result, specify selector source modes, identify Presence fact sources, tighten Repeat remainder rules, split Limits/Usage/HighWater, and require a finite acyclic Plan DAG in v1.
- Updated the Schema Contract, Rust Runtime, Formal Verification overview, and Agent gate so Lean is optional future assurance rather than a prerequisite for engineering review or a bounded Rust slice.
- The existing Rust POC source still contains the bounded bit primitive correction and 10 unit tests. No exact-head Actions run was found for the source correction; no CI pass is claimed.
- Current PR #1 remains Draft/Open/unmerged. Current design is not frozen and no production NAS/PFCP implementation is claimed.


## 12. Sequence contract detail — 2026-12-28

- Added docs/design/generic-codec/wire-primitives-design.md §18 with worked cursor transitions, absent child behavior, atomic failure, terminal policies, Rust interface sketch, and SEQ-001..SEQ-010.
- Updated SEMANTIC-CONTRACTS.md CoreSyntax grammar to Sequence(NonEmptyList PlanNode, SequenceTailPolicy) and defined ExactEnd / ReturnRemainder / ExplicitRemainder.
- This closes a documentation ambiguity for the first slice; it does not mean a Sequence runtime exists or has passed CI.


## 13. Overall design objective and existing NAS Schema baseline — 2026-12-28

- The overall objective and whole-design implementation gate are defined in docs/design/generic-codec/architecture.md §§12–14.
- NAS is an existing source model, not a new Schema authoring task. The design baseline is odango-chan/ca-schemas commit 73b5a7cba27c92217933cec87d414cf408812888, Schema 2.4.0, registry v8 / 833 rules, DescriptorSet SHA-256 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca.
- Existing NAS inventory: 58 messages, 177 structurally complete IE definitions, 669 message-content rows, 427 IE occurrences. Structural validation: PASS=10017, FAIL=0, SKIP=73, PARTIAL=0. This is Schema evidence only.
- Known source limitations remain explicit: 3 INCOMPLETE rules, 258 external-context conditions marked SEMANTIC_ONLY, no full NAS binary Decode/Encode runtime, and rights_status=review-required.
- Added docs/validation/nas/nas-schema-mapping.md and its complete Chinese counterpart. This is a mapping plan and source inventory, not a claim that all 833 rules have already been semantically mapped.
- Updated Architecture, Schema Contract, Protocol Roadmap, root Agent, and formal-design Agent to require Schema-first mapping and minimal changes. No source change was made to ca-schemas or nas-codec.
- Whole generic design acceptance is required before Rust implementation. A locally complete constructor or vertical slice is not an implementation gate. Lean remains optional future assurance.
- Chinese counterparts are complete for Architecture, Schema Contract, NAS Schema Mapping, and Protocol Roadmap. Other listed design translations remain pending, as recorded in the design index.

## 2026-12-28 — NAS framing inventory

[Workbook v1.11](../../../validation/nas/inventory/README.zh-CN.md) preserves 54 historical tabs. [Field evidence](../../../validation/nas/inventory/framing.md) covers 669 declarations at ca-schemas 73b5a7c. [Proposed conversion](../../../validation/nas/nas-framing.md) identifies one wrapper boundary and four disputed maxima. Cite sheet 30 for current proof numbering. Sheet 15 uses different IDs. This is source evidence only. No proof, implementation or conformance status is promoted.

## 2026-12-28 — Grammar audit

[Contract](../../../validation/nas/grammar/options.md) · [833 rules](../../../validation/nas/grammar/rules.md) · [905 steps](../../../validation/nas/grammar/steps.md) · [1,323 references](../../../validation/nas/grammar/refs.md) · [Design](../../../design/generic-codec/grammar-coverage.md)

Correction to the preceding snapshot. The wrapper already carries TO_ENVELOPE_END. The four disputed maxima remain separate. The rule-reference graph closes over 833 IDs. This does not close field dependencies or establish the proposed C2 and C6 extension contracts.
