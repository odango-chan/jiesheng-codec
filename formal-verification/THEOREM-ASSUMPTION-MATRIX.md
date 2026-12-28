# Lean theorem assumption and traceability matrix — 2026-12-28

**Status:** machine-assisted first-pass classification; not an independent semantic review.  
**Source:** `odango-chan/nas-codec`, exact commit `e87ce8adf53550152b2f3858e69aecd599a373fd`.  
**Target:** Jiesheng Codec PR #1, branch `design/rust-generic-codec-20261228`.  
**Source declarations:** 375 theorem signatures across 88 theorem-bearing modules.  
**Purpose:** normalize explicit theorem premises and provide a reviewable candidate F01–F08/T0–T8 mapping. The exact source types remain authoritative in [LEAN-THEOREM-INVENTORY.md](LEAN-THEOREM-INVENTORY.md).

## 1. Reading rules

- `Premises` extracts binders whose names begin with `h` and records their exact proposition type. This is syntactic extraction, not proof that every semantic assumption has been found.
- Other binders are theorem parameters, not automatically hypotheses.
- `Assumption tags` are lexical cues only.
- F mapping is a candidate legacy-evidence mapping, not F-unit closure.
- T mapping is a candidate obligation relevance mapping, not proof completion. Entries labelled “snapshot only”, “abstract only”, or “placeholder” must not be treated as evidence for the full T obligation.
- “No explicit h* binder” does not mean assumption-free: implicit instances, definitions, imports and transitive dependencies still matter.
- The 18 declarations outside the explicit axiom allowlist remain individually unaudited.

## 2. Aggregate result

| Metric | Count |
|---|---:|
| Theorem declarations classified | 375 |
| Distinct theorem-bearing modules | 88 |
| Explicit axiom-audit allowlist | 357 |
| Not individually in explicit allowlist | 18 |
| Theorems with extracted h* premise binders | 247 |
| Theorems with no extracted h* premise binder | 128 |
| New CodecModel placeholder declarations | 3 |

## 3. Theorem-level matrix

| Theorem | Module | Evidence family | Candidate F | Candidate T | Explicit premises (source text) | Assumption tags | Axiom audit |
|---|---|---|---|---|---|---|---|
| `PlacementProof.select_branch_nil` | `BranchSelectionProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.select_branch_true` | `BranchSelectionProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | h: evalCondition branch.guard = some true | 条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_branch_false` | `BranchSelectionProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | h: evalCondition branch.guard = some false | 条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_branch_unknown` | `BranchSelectionProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | h: evalCondition branch.guard = none | 条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_branch_some_mem` | `BranchSelectionProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | h: selectBranch branches = some tag | 条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_branch_deterministic` | `BranchSelectionProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | hleft: selectBranch branches = some left; hright: selectBranch branches = some right | 条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_branch_none_of_all_false` | `BranchSelectionProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | h: ∀ branch, branch ∈ branches →       evalCondition branch.guard = some false | 成员/唯一性、条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.encodeFieldListBytes_length_zero_iff` | `ByteFieldListLengthIffProof.lean` | 抽象数学/算法内核 | F02 | T6（局部模型） | hdiv: 8 * (totalFieldWidth fields / 8) = totalFieldWidth fields | 范围/宽度/边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.encodeFieldListBytes_length` | `ByteFieldListLengthProof.lean` | 抽象数学/算法内核 | F02 | T6（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.fieldList_pow_eq_byte_pow` | `ByteFieldListProof.lean` | 抽象数学/算法内核 | F02,F07 | T4（长度/计数局部模型） | hdiv: 8 * (totalFieldWidth fields / 8) = totalFieldWidth fields | 范围/宽度/边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.decode_encode_field_list_bytes` | `ByteFieldListProof.lean` | 抽象数学/算法内核 | F02,F07 | T5,T6,T7（局部模型） | hfit: ∀ pair ∈ fields, pair.1 < 2 ^ pair.2; hdiv: 8 * (totalFieldWidth fields / 8) = totalFieldWidth fields | 范围/宽度/边界、成员/唯一性、等式/刻画 | ALLOWLIST |
| `PlacementProof.encode_decode_field_list_bytes` | `ByteFieldListProof.lean` | 抽象数学/算法内核 | F02,F07 | T5,T6,T7（局部模型） | hvalid: ∀ octet, octet ∈ octets → octet < 256; hdiv: 8 * (totalFieldWidth fields / 8) = totalFieldWidth fields; hlen: octets.length = totalFieldWidth fields / 8 | 范围/宽度/边界、成员/唯一性、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.checked_uint64_add_none_iff` | `CheckedUInt64NoneIffProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.checked_uint64_add_some_iff` | `CheckedUInt64SomeIffProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decodeCiot_some_iff` | `CiotContainerCharacterizationProof.lean` | 通用核心/选定CIoT实例模型 | F07 | T5（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decodeCiot_none_iff` | `CiotContainerCharacterizationProof.lean` | 通用核心/选定CIoT实例模型 | F07 | T5（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_cp_div` | `CiotContainerSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F07 | 需人工确认 | hpsi: pduSessionIdentity < 8 | 范围/宽度/边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.ciot_cp_mod` | `CiotContainerSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F07 | 需人工确认 | hpsi: pduSessionIdentity < 8 | 范围/宽度/边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.ciot_cp_lt` | `CiotContainerSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F07 | 需人工确认 | hddx: ddx < 3; hpsi: pduSessionIdentity < 8 | 范围/宽度/边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.ciot_location_div` | `CiotContainerSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F07 | 需人工确认 | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | NOT_IN_ALLOWLIST |
| `PlacementProof.ciot_location_lt` | `CiotContainerSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F07 | 需人工确认 | hddx: ddx < 3 | 范围/宽度/边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.decode_encode_ciot` | `CiotContainerSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F07 | T5,T6,T7（局部模型） | hlegal: LegalCiot m | 域合法性/良构 | ALLOWLIST |
| `PlacementProof.encode_decode_ciot` | `CiotContainerSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F07 | T5,T6,T7（局部模型） | h: decodeCiot w = some m | 执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeCiot_some_legal` | `CiotContainerValidityProof.lean` | 通用核心/选定CIoT实例模型 | F07,F08 | T5（局部模型） | h: decodeCiot w = some m | 执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.encodeCiot_octets_valid` | `CiotContainerValidityProof.lean` | 通用核心/选定CIoT实例模型 | F07,F08 | T6（局部模型） | h: LegalCiotBytes m | 域合法性/良构、布局/消费边界 | ALLOWLIST |
| `PlacementProof.ciot_descriptor_snapshot_coordinates` | `CiotDescriptorInstantiationProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | T0（仅手工快照，不构成 Load 证明） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_cp_header_projection` | `CiotDescriptorInstantiationProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | 需人工确认 | hddx: ddx < 3; hpsi: psi < 8 | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.ciot_sms_header_projection` | `CiotDescriptorInstantiationProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | 需人工确认 | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_location_header_projection` | `CiotDescriptorInstantiationProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | 需人工确认 | hddx: ddx < 3 | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.ciot_encoded_payload_projection` | `CiotDescriptorInstantiationProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | T6（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_layout_snapshots` | `CiotDescriptorRulesProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | T0（仅手工快照，不构成 Load 证明） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_condition_bindings_snapshot` | `CiotDescriptorRulesProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | T0（仅手工快照，不构成 Load 证明） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_length_derivation_snapshot` | `CiotDescriptorRulesProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | T0（仅手工快照，不构成 Load 证明） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_cp_first_octet_range` | `CiotFirstOctetProof.lean` | 通用核心/选定CIoT实例模型 | F01,F07 | 需人工确认 | h: first < 24 | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.ciot_invalid_data_type_range` | `CiotFirstOctetProof.lean` | 通用核心/选定CIoT实例模型 | F01,F07 | 需人工确认 | h: 96 ≤ first | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.ciot_first_octet_ranges` | `CiotFirstOctetProof.lean` | 通用核心/选定CIoT实例模型 | F01,F07 | 需人工确认 | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_model_correct` | `CiotInstanceSummaryProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_descriptor_snapshot_complete` | `CiotInstanceSummaryProof.lean` | 通用核心/选定CIoT实例模型 | F06,F07 | T0（仅手工快照，不构成 Load 证明） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.ciot_occurrence_snapshot` | `CiotOccurrenceSnapshotProof.lean` | 通用核心/选定CIoT实例模型 | F05,F07 | T0（仅手工快照，不构成 Load 证明） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `CodecModel.refined_implies_model` | `CodecModel.lean` | 新模型骨架（占位定义） | 无直接 F 单元（Jiesheng 新模型骨架） | T0–T8（占位模型定义；不是证明证据） | h: D0_refined profile | 范围/宽度/边界 | NOT_IN_ALLOWLIST |
| `CodecModel.budgetVec_refl` | `CodecModel.lean` | 新模型骨架（占位定义） | 无直接 F 单元（Jiesheng 新模型骨架） | T0–T8（占位模型定义；不是证明证据） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | NOT_IN_ALLOWLIST |
| `CodecModel.budgetVec_trans` | `CodecModel.lean` | 新模型骨架（占位定义） | 无直接 F 单元（Jiesheng 新模型骨架） | T0–T8（占位模型定义；不是证明证据） | hab: a ≤ b; hbc: b ≤ c | 范围/宽度/边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.eval_condition_unknown` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_deterministic` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | hleft: evalCondition expr = some left; hright: evalCondition expr = some right | 条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.eval_condition_neg_unknown` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_conj_false_unknown` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_conj_true_unknown` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_conj_unknown_true` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_conj_unknown_false` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_disj_true_unknown` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_disj_false_unknown` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_disj_unknown_true` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.eval_condition_disj_unknown_false` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.check_presence_unknown` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.check_presence_biconditional_iff` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.check_presence_necessary_only_absent` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.check_presence_necessary_only_present_iff` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.check_presence_sufficient_only_true_iff` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.check_presence_sufficient_only_false_optional` | `ConditionPresenceProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.dispatch_found_iff_unique_selector` | `DispatchFoundIffProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.group_selector_offset_empty` | `DispatchOffsetProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: entriesForEpd epd entries = [] | 等式/刻画 | ALLOWLIST |
| `PlacementProof.group_selector_offset_some` | `DispatchOffsetProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hgroup: entriesForEpd epd entries = entry :: rest; hall: rest.all (fun other => other.selectorOffset = entry.selectorOffset) = true | 等式/刻画、范围/宽度/边界、条件/存在性、布局/消费边界 | ALLOWLIST |
| `PlacementProof.group_selector_offset_all_agree` | `DispatchOffsetProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: groupSelectorOffset epd entries = some offset; hmem: entry ∈ entriesForEpd epd entries | 执行结果/拒绝、布局/消费边界、等式/刻画、成员/唯一性 | ALLOWLIST |
| `PlacementProof.group_selector_offset_conflict` | `DispatchOffsetProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hleft: left ∈ entriesForEpd epd entries; hright: right ∈ entriesForEpd epd entries; hne: left.selectorOffset ≠ right.selectorOffset | 成员/唯一性、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_found_entry` | `DispatchOffsetProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: dispatchMessage epd selector entries = DispatchResult.found message | 等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_found_selector_offset` | `DispatchOffsetProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hoff: groupSelectorOffset epd entries = some offset; h: dispatchMessage epd selector entries = DispatchResult.found message | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.checked_uint64_add_sound` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | h: checkedUInt64Add left right = some result | 执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.checked_uint64_add_rejects` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | hoverflow: 2 ^ 64 ≤ left.toNat + right.toNat | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.checked_uint64_add_zero_left` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.slice_within_some` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | hfit: offset + length ≤ data.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.slice_within_none` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | hout: data.length < offset + length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.slice_within_bounds` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | h: sliceWithin data offset length = some result | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.slice_within_length` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | h: sliceWithin data offset length = some result | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.slice_within_zero` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | hfit: offset ≤ data.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.slice_within_take` | `ErrorBoundaryProof.lean` | 辅助数学引理 | F08,F02 | T1,T5,T6,T8（抽象错误/有界遍历模型） | hfit: offset + length ≤ data.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.bind_ok` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.bind_error` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.bind_assoc` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.map_ok` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.map_error` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.combine_ok_ok` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.combine_error_left` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.combine_ok_right` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_nil` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_cons_error` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_error_origin` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_ok_length` | `ErrorPropagationProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.packFieldList_lt_pow` | `FieldListPackingProof.lean` | 抽象数学/算法内核 | F02,F03 | T6（局部字段模型） | hfit: ∀ pair ∈ fields, pair.1 < 2 ^ pair.2 | 范围/宽度/边界、成员/唯一性 | ALLOWLIST |
| `PlacementProof.unpack_pack_field_list` | `FieldListPackingProof.lean` | 抽象数学/算法内核 | F02,F03 | T6（局部字段模型） | hfit: ∀ pair ∈ fields, pair.1 < 2 ^ pair.2 | 范围/宽度/边界、成员/唯一性 | ALLOWLIST |
| `PlacementProof.totalFieldWidth_unpackFieldList` | `FieldListPackingProof.lean` | 抽象数学/算法内核 | F02,F03 | T6（局部字段模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.pack_unpack_field_list` | `FieldListPackingProof.lean` | 抽象数学/算法内核 | F02,F03 | T6（局部字段模型） | hwire: wire < 2 ^ totalFieldWidth fields | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.stepCorrespondence_length_eq` | `FuelTraversalCorrespondenceLengthProof.lean` | 抽象数学/算法内核 | F08 | T4（长度/计数局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_some_correspondence` | `FuelTraversalCorrespondenceProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_none_of_step_none` | `FuelTraversalFailureProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_none_iff` | `FuelTraversalNoneIffProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_nil` | `FuelTraversalProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_zero_cons` | `FuelTraversalProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_some_length_le_fuel` | `FuelTraversalProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_some_length_eq` | `FuelTraversalProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_enough` | `FuelTraversalProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_insufficient` | `FuelTraversalProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_some_iff` | `FuelTraversalSomeIffProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.traverse_bounded_step_some_of_mem` | `FuelTraversalSuccessProof.lean` | 辅助数学引理 | F08 | T1,T5,T6,T8（抽象错误/有界遍历模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decodeCore_some_iff` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decodeCoreStep_encodeCoreStep` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5,T6,T7（局部模型） | h: step.accepts value | 域合法性/良构 | ALLOWLIST |
| `PlacementProof.decodeCoreStep_some_eq` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h: decodeCoreStep step data = some (value, tail) | 执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeCore_encodeCore` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5,T6,T7（局部模型） | h: LegalCoreValues desc values | 域合法性/良构 | ALLOWLIST |
| `PlacementProof.encodeCore_decodeCore` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5,T6,T7（局部模型） | h: decodeCore desc wire = some values | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.encodeCoreStep_bytes1_eq_encodeBigEndianOctets` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T6（局部模型） | h: value.length < 256 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.encodeCoreStep_bytes2_eq_encodeBigEndianOctets` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T6（局部模型） | h: value.length < 65536 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.encodeCoreStep_bytes1Min_eq_encodeBigEndianOctets` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T6（局部模型） | h: minLen ≤ value.length ∧ value.length < 256 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.encodeCoreStep_bytes2Min_eq_encodeBigEndianOctets` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T6（局部模型） | h: minLen ≤ value.length ∧ value.length < 65536 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.readLengthAt_encodeBigEndianOctets_one` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h: value.length < 256 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.readLengthAt_encodeBigEndianOctets_two` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h: value.length < 65536 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decodeCoreStep_bytes1_readLengthAt` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h: decodeCoreStep .bytes1 data = some (value, tail) | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeCoreStep_bytes2_readLengthAt` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h: decodeCoreStep .bytes2 data = some (value, tail) | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeCoreStep_bytes1Min_readLengthAt` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h: decodeCoreStep (.bytes1Min minLen) data = some (value, tail) | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeCoreStep_bytes2Min_readLengthAt` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h: decodeCoreStep (.bytes2Min minLen) data = some (value, tail) | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeCoreSteps_append` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decodeCoreStep_append_tail` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h: decodeCoreStep step wire = some (value, rest) | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeCoreSteps_append_wire_of_some` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decodeCore_append` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T5（局部模型） | h1: decodeCore d1 w1 = some values1; h2: decodeCore d2 w2 = some values2 | 执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.encodeCore_append` | `GenericCoreSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F02,F07 | T6（局部模型） | h1: encodeCore d1 values1 = some w1; h2: encodeCore d2 values2 = some w2 | 执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeVariant_encodeVariant` | `GenericVariantSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F04,F07 | T5,T6,T7（局部模型） | hfind: findVariantBranch desc tag = some branch; hlegal: LegalCoreValues branch.body values | 范围/宽度/边界、条件/存在性、执行结果/拒绝、等式/刻画、域合法性/良构 | ALLOWLIST |
| `PlacementProof.encodeVariant_decodeVariant` | `GenericVariantSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F04,F07 | T5,T6,T7（局部模型） | h: decodeVariant desc wire = some value | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.findVariantBranch_some_of_mem_nodup` | `GenericVariantSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F04,F07 | 需人工确认 | hnd: (desc.map (fun b => b.tag)).Nodup; hmem: branch ∈ desc; htag: branch.tag = tag | 范围/宽度/边界、成员/唯一性、等式/刻画、条件/存在性 | ALLOWLIST |
| `PlacementProof.findVariantBranch_some_of_mem_wellFormed` | `GenericVariantSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F04,F07 | 需人工确认 | hwf: desc.WellFormed; hmem: branch ∈ desc; htag: branch.tag = tag | 域合法性/良构、成员/唯一性、条件/存在性、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeVariant_encodeVariant_of_wellFormed` | `GenericVariantSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F04,F07 | T5,T6,T7（局部模型） | hwf: desc.WellFormed; hmem: branch ∈ desc; htag: branch.tag = tag; hlegal: LegalCoreValues branch.body values | 域合法性/良构、成员/唯一性、条件/存在性、等式/刻画 | ALLOWLIST |
| `PlacementProof.decodeVariant_eq_some_iff` | `GenericVariantSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F04,F07 | T5（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decodeVariant_eq_none_iff` | `GenericVariantSemanticsProof.lean` | 通用核心/选定CIoT实例模型 | F04,F07 | T5（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.set_stream_bit_preserves_length` | `GoBitLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | NOT_IN_ALLOWLIST |
| `PlacementProof.get_stream_bit_after_set_same` | `GoBitLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: index < bits.length | 范围/宽度/边界、布局/消费边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.get_stream_bit_after_set_other` | `GoBitLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hne: written ≠ read | 等式/刻画 | NOT_IN_ALLOWLIST |
| `PlacementProof.write_bits_loop_preserves_before` | `GoBitLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hbefore: index < start | 范围/宽度/边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.write_bits_loop_preserves_after` | `GoBitLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hafter: start + width ≤ index | 范围/宽度/边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.read_after_write_bits_loop` | `GoBitLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: start + width ≤ bits.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.write_bits_loop_preserves_outside` | `GoBitLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | houtside: index < start ∨ start + width ≤ index | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.go_byte_coordinate_reconstruct` | `GoByteIndexProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.go_byte_coordinate_in_range` | `GoByteIndexProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.go_byte_coordinate_octet_in_range` | `GoByteIndexProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: i < octetCount * 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.get_stream_bit_append_left` | `GoByteIndexProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: index < xs.length | 范围/宽度/边界、布局/消费边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.get_stream_bit_append_singleton` | `GoByteIndexProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | NOT_IN_ALLOWLIST |
| `PlacementProof.get_stream_bit_map_range` | `GoByteIndexProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: index < count | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_byte_array_stream_bit` | `GoByteIndexProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: index < octets.length * 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_uint64_mask_extracts_source_bit` | `GoByteIndexProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.getStreamBit_eq_getD` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | NOT_IN_ALLOWLIST |
| `PlacementProof.getStreamBit_eq_getElem` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | h: i < bits.length | 范围/宽度/边界、布局/消费边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.go_byte_array_bits_update_octet` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hindex: index < bs.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_write_bits_octets_length` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.go_write_bits_octets_stream` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: start + width ≤ octets.length * 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_read_after_write_bits_octets_stream` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: start + width ≤ octets.length * 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_write_bits_octets_preserves_outside` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: start + width ≤ octets.length * 8; houtside: index < start ∨ start + width ≤ index | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_read_bit_at_octets_eq_stream` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: i < octets.length * 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_read_bits_octets_eq_readBitsLoop` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: start + width ≤ octets.length * 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_read_after_write_bits_octets` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: start + width ≤ octets.length * 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_read_bit_at_octets_outside_after_write` | `GoByteLoopProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hfit: start + width ≤ octets.length * 8; hindex: index < octets.length * 8; houtside: index < start ∨ start + width ≤ index | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_byte_mask_sets_selected_bit` | `GoByteMaskProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.go_byte_mask_preserves_other_bits` | `GoByteMaskProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hne: bitFromMSB ≠ otherFromMSB | 布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.go_update_octet_length` | `GoByteUpdateProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.go_update_octet_selected` | `GoByteUpdateProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | h: index < bs.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_update_octet_other` | `GoByteUpdateProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | hne: index ≠ read | 等式/刻画 | ALLOWLIST |
| `PlacementProof.go_update_octet_selected_bit` | `GoByteUpdateProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | h: index < bs.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.go_update_octet_other_bit` | `GoByteUpdateProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | h: index < bs.length; hne: pos ≠ other | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.go_uint8_view_roundtrip` | `GoUInt8BridgeProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.go_uint8_view_reverse` | `GoUInt8BridgeProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.go_uint8_slice_length` | `GoUInt8BridgeProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.go_uint8_slice_roundtrip` | `GoUInt8BridgeProof.lean` | Go风格算法模型 | F01 | T2（抽象算法模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.read_selector_at_some` | `HeaderSelectorProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hfit: offset < data.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.read_selector_at_none` | `HeaderSelectorProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | htruncated: data.length ≤ offset | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.read_selector_at_byte_bound` | `HeaderSelectorProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hbytes: ∀ octet, octet ∈ data → octet < 256; hread: readSelectorAt data offset = some selector | 范围/宽度/边界、成员/唯一性、布局/消费边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_found_selector_matches_wire` | `HeaderSelectorProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hoff: groupSelectorOffset epd entries = some offset; hfound: dispatchMessage epd selector entries = DispatchResult.found message | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_instance_some_of_member` | `InstanceResolutionExistenceProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hmem: frame ∈ stack; htype: frame.messageType = messageType | 成员/唯一性、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_instance_some_iff_exists_member` | `InstanceResolutionIffProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.resolve_instance_none_iff_no_matching_member` | `InstanceResolutionNoneIffProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.resolve_instance_member_and_type` | `InstanceResolutionSoundnessProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: resolveInstanceType messageType stack = some frame | 作用域/引用、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_instance_empty` | `InstanceScopeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.resolve_instance_nearest` | `InstanceScopeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: frame.messageType = messageType | 等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_instance_fallback` | `InstanceScopeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: frame.messageType ≠ messageType | 等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_instance_shadows_outer` | `InstanceScopeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: frame.messageType = messageType | 等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_instance_member` | `InstanceScopeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: resolveInstanceType messageType stack = some frame | 作用域/引用、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_instance_type_matches` | `InstanceScopeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: resolveInstanceType messageType stack = some frame | 作用域/引用、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_instance_not_sibling` | `InstanceScopeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: resolveInstanceType messageType activePath = some frame; hnot: frame ∉ activePath | 作用域/引用、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.tree_paths_resolution_tail_of_head_mismatch` | `InstanceTreeFallbackProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hpath: path ∈ treePaths tree; hhead: tree.frame.messageType ≠ name; hres: resolveInstanceType name path = some frame | 成员/唯一性、作用域/引用、等式/刻画、执行结果/拒绝 | ALLOWLIST |
| `PlacementProof.tree_paths_resolution_root_of_head_match` | `InstanceTreeHeadMatchProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hpath: path ∈ treePaths tree; hmatch: tree.frame.messageType = name | 成员/唯一性、作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.tree_paths_root_mem` | `InstanceTreeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.tree_paths_nil_not_mem` | `InstanceTreeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.tree_paths_nonempty` | `InstanceTreeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: path ∈ treePaths tree | 成员/唯一性、作用域/引用 | ALLOWLIST |
| `PlacementProof.tree_paths_head` | `InstanceTreeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: path ∈ treePaths tree | 成员/唯一性、作用域/引用 | ALLOWLIST |
| `PlacementProof.tree_paths_child` | `InstanceTreeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hchild: child ∈ tree.children; hpath: path ∈ treePaths child | 成员/唯一性、作用域/引用 | ALLOWLIST |
| `PlacementProof.tree_paths_resolution_cases` | `InstanceTreeResolutionCasesProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hpath: path ∈ treePaths tree | 成员/唯一性、作用域/引用 | ALLOWLIST |
| `PlacementProof.tree_paths_resolution_head_and_member` | `InstanceTreeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hpath: path ∈ treePaths tree; hres: resolveInstanceType name path = some frame | 成员/唯一性、作用域/引用、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.tree_paths_resolution_matches` | `InstanceTreeResolutionTypeProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hpath: path ∈ treePaths tree; hres: resolveInstanceType name path = some frame | 成员/唯一性、作用域/引用、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.decode_octets_lt` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hvalid: ∀ octet, octet ∈ octets → octet < 256 | 范围/宽度/边界、成员/唯一性、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decode_big_endian_octets_lt` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hvalid: ∀ octet, octet ∈ octets → octet < 256 | 范围/宽度/边界、成员/唯一性、布局/消费边界 | ALLOWLIST |
| `PlacementProof.read_length_at_value_lt` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hbytes: ∀ octet, octet ∈ data → octet < 256; hread: readLengthAt data cursor width = some (value, cursorAfter) | 范围/宽度/边界、成员/唯一性、布局/消费边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.read_length_at_truncated` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | htruncated: data.length < cursor + width | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.read_length_at_encoded` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hvalue: value < 256 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.following_octets_end_sound` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | h: followingOctetsEnd cursorAfter declared limit = some stop | 执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.following_octets_end_rejects` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hover: limit < cursorAfter + declared | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.inclusive_octets_end_sound` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | h: inclusiveOctetsEnd start width declared limit = some stop | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.inclusive_octets_end_rejects_short` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hshort: declared < width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.inclusive_octets_end_rejects_beyond` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hover: limit < start + declared | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.read_length_at_encoded_following_boundary` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hvalue: value < 256 ^ width; hlimit: pre.length + width + value ≤ limit | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.read_length_at_encoded_inclusive_boundary` | `LengthBoundaryProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hvalue: value < 256 ^ width; hwidth: width ≤ value; hlimit: pre.length + value ≤ limit | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.count_from_bits_zero_width` | `LengthCountProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | total header: Nat | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.count_from_bits_nonzero` | `LengthCountProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | total header elementBits: Nat; h: elementBits ≠ 0 | 布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.count_times_element_le` | `LengthCountProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | total header elementBits: Nat; h: elementBits ≠ 0 | 布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.count_derived_le_total` | `LengthCountProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | total header elementBits: Nat; hheader: header ≤ total; h: elementBits ≠ 0 | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.count_remainder_lt` | `LengthCountProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | total header elementBits: Nat; hheader: header ≤ total; h: elementBits ≠ 0 | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.count_zero_when_total_lt_header` | `LengthCountProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | total header elementBits: Nat; h: total < header | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.count_exact_iff` | `LengthExactProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | total header elementBits: Nat; hheader: header ≤ total; h: elementBits ≠ 0 | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.count_remainder_eq_zero_iff` | `LengthExactProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | total header elementBits: Nat; hheader: header ≤ total; h: elementBits ≠ 0 | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.read_length_at_go_success_width` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hread: readLengthAtGo data cursor width = some (value, cursorAfter) | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.read_length_at_go_value_lt` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hbytes: ∀ octet, octet ∈ data → octet < 256; hread: readLengthAtGo data cursor width = some (value, cursorAfter) | 范围/宽度/边界、成员/唯一性、布局/消费边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.read_length_at_go_encoded` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | hwidth: width = 1 ∨ width = 2; hvalue: value < 256 ^ width | 范围/宽度/边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.read_length_at_go_truncated` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | htruncated: data.length < cursor + width | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.constant_exclusive_end_sound` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | h: constantExclusiveEnd start width constant limit = some stop | 范围/宽度/边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.constant_exclusive_end_rejects` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hover: limit < start + width + constant | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.constant_inclusive_end_sound` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | h: constantInclusiveEnd start width constant limit = some stop | 范围/宽度/边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.constant_inclusive_end_rejects_short` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hshort: constant < width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.constant_inclusive_end_rejects_beyond` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hover: limit < start + constant | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.named_length_boundary_sound` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | h: namedLengthBoundary cursorAfter declared expected limit = some stop | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.named_length_boundary_rejects_mismatch` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hmismatch: declared ≠ expected | 等式/刻画 | ALLOWLIST |
| `PlacementProof.named_length_boundary_rejects_beyond` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hover: limit < cursorAfter + declared | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.named_length_value_exclusive` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.named_length_value_inclusive` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hfit: width ≤ declared | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.named_length_value_rejects_short` | `LengthMeasureProof.lean` | 抽象数学/算法内核 | F02,F08 | T4（长度/计数局部模型） | hshort: declared < width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.read_length_at_none_iff` | `LengthReadNoneIffProof.lean` | 抽象数学/算法内核 | F02,F08 | T5（局部边界模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.read_length_at_some_iff` | `LengthReadSomeIffProof.lean` | 抽象数学/算法内核 | F02 | T5（局部边界模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.select_length_width_none_iff` | `LengthWidthNoneIffProof.lean` | 抽象数学/算法内核 | F02,F04 | T4（长度/计数局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.select_length_width_direction_error` | `LengthWidthProof.lean` | 抽象数学/算法内核 | F02,F04 | T4（长度/计数局部模型） | h: lengthWidthHasDirectionError cases value none = true | 范围/宽度/边界、条件/存在性、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_length_width_no_candidates` | `LengthWidthProof.lean` | 抽象数学/算法内核 | F02,F04 | T4（长度/计数局部模型） | herr: lengthWidthHasDirectionError cases value direction = false; hempty: lengthWidthCandidates cases value direction = [] | 范围/宽度/边界、条件/存在性、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_length_width_unique` | `LengthWidthProof.lean` | 抽象数学/算法内核 | F02,F04 | T4（长度/计数局部模型） | herr: lengthWidthHasDirectionError cases value direction = false; hcands: lengthWidthCandidates cases value direction = w :: rest; hall: rest.all (fun x => x = w) = true | 范围/宽度/边界、条件/存在性、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_length_width_conflict` | `LengthWidthProof.lean` | 抽象数学/算法内核 | F02,F04 | T4（长度/计数局部模型） | herr: lengthWidthHasDirectionError cases value direction = false; hne: w₁ ≠ w₂ | 范围/宽度/边界、条件/存在性、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_length_width_ok_all_candidates` | `LengthWidthProof.lean` | 抽象数学/算法内核 | F02,F04 | T4（长度/计数局部模型） | h: selectLengthWidth defaultWidth cases value direction = some w | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.select_length_width_some_iff` | `LengthWidthSomeIffProof.lean` | 抽象数学/算法内核 | F02 | T4（长度/计数局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.dispatch_unknown_epd` | `MessageDispatchProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: entriesForEpd epd entries = [] | 等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_unknown_message_type` | `MessageDispatchProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hgroup: entriesForEpd epd entries ≠ []; hselector: entriesForSelector epd selector entries = [] | 等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_unique` | `MessageDispatchProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: entriesForSelector epd selector entries = [entry] | 等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_ambiguous` | `MessageDispatchProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: entriesForSelector epd selector entries = first :: second :: rest | 等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_found_implies_group_nonempty` | `MessageDispatchProof.lean` | 注册表/分发模型 | F06 | T5（局部拒绝模型） | h: dispatchMessage epd selector entries = DispatchResult.found message | 等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_found_selector_nonempty` | `MessageDispatchProof.lean` | 注册表/分发模型 | F06 | T5（局部拒绝模型） | h: dispatchMessage epd selector entries = DispatchResult.found message | 等式/刻画 | ALLOWLIST |
| `PlacementProof.dispatch_ambiguous_blocks_lookup` | `MessageDispatchProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: entriesForSelector epd selector entries = first :: second :: rest | 等式/刻画 | ALLOWLIST |
| `PlacementProof.decode_simple_nil` | `MessageRejectionProof.lean` | 局部消息/字段模型 | F07,F08 | T5（局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decode_simple_header_only` | `MessageRejectionProof.lean` | 局部消息/字段模型 | F07,F08 | T5（局部模型） | header: Nat | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decode_simple_truncated_payload` | `MessageRejectionProof.lean` | 局部消息/字段模型 | F07,F08 | T5（局部模型） | header length: Nat; hpositive: 0 < length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decode_simple_trailing_bytes` | `MessageRejectionProof.lean` | 局部消息/字段模型 | F07,F08 | T5（局部模型） | header length: Nat; hshort: length < payload.length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decode_simple_excess_length` | `MessageRejectionProof.lean` | 局部消息/字段模型 | F07,F08 | T5（局部模型） | header length: Nat; hover: payload.length < length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decode_simple_exact_payload` | `MessageRejectionProof.lean` | 局部消息/字段模型 | F07,F08 | T5（局部模型） | header length: Nat; hfit: payload.length = length | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.read_length_at_cursor` | `MessageReverseRoundTripProof.lean` | 局部消息/字段模型 | F07 | T5（局部模型） | h: readLengthAt data cursor width = some (value, next) | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.read_length_at_zero_one_value` | `MessageReverseRoundTripProof.lean` | 局部消息/字段模型 | F07 | T5（局部模型） | h: readLengthAt data 0 1 = some (value, next) | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.encode_decode_simple` | `MessageReverseRoundTripProof.lean` | 局部消息/字段模型 | F07 | T5,T6,T7（局部模型） | hbytes: ∀ octet, octet ∈ data → octet < 256; h: decodeSimple data = some m | 范围/宽度/边界、成员/唯一性、布局/消费边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.encode_big_endian_one` | `MessageRoundTripProof.lean` | 局部消息/字段模型 | F07 | T6（局部模型） | hvalue: value < 256 | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.decode_encode_simple` | `MessageRoundTripProof.lean` | 局部消息/字段模型 | F07 | T5,T6,T7（局部模型） | hpayload: match m.payload with       \\| none => True       \\| some payload => payload.length < 256 | 范围/宽度/边界、条件/存在性、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.encode_octet_list_eq_self` | `OctetFieldListProof.lean` | 抽象数学/算法内核 | F01,F07 | T6（局部模型） | hbytes: ∀ value, value ∈ values → value < 256 | 范围/宽度/边界、成员/唯一性 | ALLOWLIST |
| `PlacementProof.decode_encode_octet_fields` | `OctetFieldListProof.lean` | 抽象数学/算法内核 | F01,F07 | T5,T6,T7（局部模型） | hheader: message.header < 256; hfields: ∀ value, value ∈ message.fields → value < 256 | 范围/宽度/边界、成员/唯一性 | ALLOWLIST |
| `PlacementProof.encode_decode_octet_fields` | `OctetFieldListProof.lean` | 抽象数学/算法内核 | F01,F07 | T5,T6,T7（局部模型） | hbytes: ∀ octet, octet ∈ data → octet < 256; h: decodeOctetFields data = some message | 范围/宽度/边界、成员/唯一性、布局/消费边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.decode_encode_optional` | `OptionalFieldProof.lean` | 局部消息/字段模型 | F04,F07 | T5,T6,T7（局部模型） | hheader: message.header < 256; hvalue: match message.value with       \\| none => True       \\| some value => value < 256 | 范围/宽度/边界、条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.encode_decode_optional` | `OptionalFieldProof.lean` | 局部消息/字段模型 | F04,F07 | T5,T6,T7（局部模型） | hbytes: ∀ octet, octet ∈ data → octet < 256; h: decodeOptional data = some message | 范围/宽度/边界、成员/唯一性、布局/消费边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.shift_fields_pairwiseDisjoint` | `PlacementCompositionProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | hdisjoint: PairwiseDisjoint fields | 成员/唯一性 | ALLOWLIST |
| `PlacementProof.covers_append_shift` | `PlacementCompositionProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | hleft: Covers left leftLength; hright: Covers right rightLength | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.pairwise_disjoint_append_shift` | `PlacementCompositionProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | hdisjointLeft: PairwiseDisjoint left; hdisjointRight: PairwiseDisjoint right; hwithinLeft: FieldsWithin left leftLength | 成员/唯一性、范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.composed_layout_unique_owner` | `PlacementCompositionProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | hcoverLeft: Covers left leftLength; hcoverRight: Covers right rightLength; hdisjointLeft: PairwiseDisjoint left; hdisjointRight: PairwiseDisjoint right; hwithinLeft: FieldsWithin left leftLength | 范围/宽度/边界、布局/消费边界、成员/唯一性 | ALLOWLIST |
| `PlacementProof.segment_has_unique_owner` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hcover: Covers fields length; hdisjoint: PairwiseDisjoint fields | 范围/宽度/边界、布局/消费边界、成员/唯一性 | ALLOWLIST |
| `PlacementProof.decode_encode_field` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.segment_3_2_3_round_trip` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hb: b < 4; hc: c < 8 | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.segment_3_2_3_fits_octet` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | ha: a < 8; hb: b < 4; hc: c < 8 | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.checked_field_encode_accepts_valid` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.checked_field_encode_rejects_invalid` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: ¬ value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.checked_field_round_trip` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.encode_octets_byte_bounds` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.encode_octets_length` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decode_encode_octets` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 256 ^ count | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.encode_decode_octets` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalid: ∀ octet, octet ∈ octets → octet < 256 | 范围/宽度/边界、成员/唯一性、布局/消费边界 | ALLOWLIST |
| `PlacementProof.byte_array_multi_octet_round_trip` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 256 ^ count | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decode_encode_big_endian_octets` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 256 ^ count | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.encode_decode_big_endian_octets` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalid: ∀ octet, octet ∈ octets → octet < 256 | 范围/宽度/边界、成员/唯一性、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decode_encode_msb_field_octets` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.uint8_octet_list_round_trip` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalid: ∀ octet, octet ∈ octets → octet < 256 | 范围/宽度/边界、成员/唯一性、布局/消费边界 | NOT_IN_ALLOWLIST |
| `PlacementProof.byte_array_msb_field_round_trip` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.descriptor_bit_offset_inside_octet` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hoctet: 1 ≤ octet; hmsb: 1 ≤ msb; hmsb8: msb ≤ 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decode_encode_msb_field_at_offset` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hfit: start + width ≤ octetCount * 8; hvalue: value < 2 ^ width | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.byte_array_msb_field_at_offset_round_trip` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hfit: start + width ≤ octetCount * 8; hvalue: value < 2 ^ width | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.descriptor_coordinate_field_round_trip` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hoctet: 1 ≤ octet; hmsb: 1 ≤ msb; hmsb8: msb ≤ 8; hfit: descriptorBitOffset octet msb + width ≤ octetCount * 8; hvalue: value < 2 ^ width | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.byte_array_octet_round_trip` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.byte_array_rejects_empty` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decode_encode_at_offset` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.decode_at_offset_ignores_lower_field` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width; hlower: lowerValue < 2 ^ lowerWidth; hdisjoint: lowerOffset + lowerWidth <= offset | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.decode_at_offset_ignores_width_multiple` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.decode_at_offset_ignores_higher_field` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | offset width value higher: Nat; hvalue: value < 2 ^ width | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.decode_at_offset_ignores_higher_field_after_gap` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | offset width value higherOffset higherValue: Nat; hvalue: value < 2 ^ width; hdisjoint: offset + width <= higherOffset | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.packed_fields_fit_limit` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hpacked: PackedBelow fields limit | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decode_at_offset_ignores_bounded_lower_and_width_multiple` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hvalue: value < 2 ^ width; hlower: lowerWire < 2 ^ offset | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.decode_at_offset_ignores_bounded_lower_and_higher_field` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | offset width value lowerWire higherOffset higherValue: Nat; hvalue: value < 2 ^ width; hlower: lowerWire < 2 ^ offset; hdisjoint: offset + width <= higherOffset | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.fields_above_are_boundary_multiple` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | habove: FieldsAbove fields boundary | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.decode_field_from_packed_sides` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | higher lower: List PlacedField; hvalue: value < 2 ^ width; hlower: PackedBelow lower offset; hhigher: FieldsAbove higher (offset + width) | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.selected_field_value_unique_of_equal_wire` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | higherA higherB lowerA lowerB: List PlacedField; hvalueA: valueA < 2 ^ width; hvalueB: valueB < 2 ^ width; hlowerA: PackedBelow lowerA offset; hlowerB: PackedBelow lowerB offset; hhigherA: FieldsAbove higherA (offset + width); hhigherB: FieldsAbove higherB (offset + width); hwire: encodePlacedFields higherA +         encodeAtOffset offset valueA +         encodePlacedFields lowerA =       encodePlacedFields higherB +         encodeAtOffset offset valueB +         encodePlacedFields lowerB | 范围/宽度/边界、布局/消费边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.packed_layout_values_unique` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hlayout: SameFieldLayout left right; hleft: PackedBelow left limit; hright: PackedBelow right limit; hwire: encodePlacedFields left = encodePlacedFields right | 执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.segment_3_2_3_injective` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | heq: packSegment a₁ b₁ c₁ = packSegment a₂ b₂ c₂ | 等式/刻画 | ALLOWLIST |
| `PlacementProof.segment_3_2_3_decode_bounds` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hwire: wire < 256 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.segment_3_2_3_decode_encode` | `PlacementProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.shiftFields_shiftFields` | `PlacementShiftAlgebraProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.shiftFields_zero` | `PlacementShiftAlgebraProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.shift_fields_pairwiseDisjoint_iff` | `PlacementShiftDisjointIffProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.shiftFields_mem_iff` | `PlacementShiftMembershipProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.shiftFields_append` | `PlacementShiftStructureProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.shiftFields_length` | `PlacementShiftStructureProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.shiftFields_fieldsWithin_iff` | `PlacementShiftWithinIffProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.shiftFields_fieldsWithin` | `PlacementShiftWithinProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | h: FieldsWithin fields length | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.check_contiguous_ordered` | `PlacementValidationProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | h: checkContiguous cursor fields = some length | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.check_contiguous_length_ge` | `PlacementValidationProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | h: checkContiguous cursor fields = some length | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.fields_ordered_member_start_ge` | `PlacementValidationProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | h: FieldsOrdered cursor fields | 布局/消费边界 | ALLOWLIST |
| `PlacementProof.fields_ordered_disjoint` | `PlacementValidationProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | h: FieldsOrdered cursor fields | 布局/消费边界 | ALLOWLIST |
| `PlacementProof.check_contiguous_covers` | `PlacementValidationProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | h: checkContiguous cursor fields = some length | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.check_contiguous_accepts_sound` | `PlacementValidationProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | h: checkContiguous 0 fields = some length | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.check_contiguous_unique_owner` | `PlacementValidationProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | h: checkContiguous 0 fields = some length | 范围/宽度/边界、执行结果/拒绝、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.check_contiguous_rejects_gap` | `PlacementValidationProof.lean` | 抽象数学/算法内核 | F03 | T3（固定布局组合模型） | head: FieldRange; hne: head.start ≠ cursor | 范围/宽度/边界、布局/消费边界、等式/刻画 | ALLOWLIST |
| `PlacementProof.classify_rules_nil` | `ReadinessAggregationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_rules_not_ready_of_mem` | `ReadinessAggregationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | hmem: rule ∈ rules; hstatus: ruleReadiness rule = PresenceReadiness.notReady | 成员/唯一性、条件/存在性、等式/刻画 | ALLOWLIST |
| `PlacementProof.classify_rules_not_ready_origin` | `ReadinessAggregationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | h: classifyRules rules = PresenceReadiness.notReady | 条件/存在性、等式/刻画 | ALLOWLIST |
| `PlacementProof.classify_rules_unknown_of_no_not_ready` | `ReadinessAggregationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | hnonot: ∀ rule, rule ∈ rules → ruleReadiness rule ≠ PresenceReadiness.notReady; hunknown: ∃ rule, rule ∈ rules ∧ ruleReadiness rule = PresenceReadiness.unknown | 成员/唯一性、条件/存在性、等式/刻画 | ALLOWLIST |
| `PlacementProof.classify_presence_unknown_of_check_none` | `ReadinessClassificationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | h: checkPresence relation expr present = none | 条件/存在性、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.classify_presence_ready_iff` | `ReadinessClassificationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_not_ready_iff` | `ReadinessClassificationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_unknown_iff` | `ReadinessClassificationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_unknown_condition` | `ReadinessClassificationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_biconditional_ready_iff` | `ReadinessClassificationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_necessary_only_present_not_ready_iff` | `ReadinessNotReadyProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_sufficient_only_true_not_ready_iff` | `ReadinessNotReadyProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_biconditional_not_ready_iff` | `ReadinessNotReadyProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_rules_not_ready_iff` | `ReadinessOutcomeIffProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_rules_unknown_iff` | `ReadinessOutcomeIffProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_rules_ready_iff` | `ReadinessReadyIffProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_rules_ready_iff_no_not_ready_no_unknown` | `ReadinessReadyNoUnknownProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_necessary_only_absent` | `ReadinessRelationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_necessary_only_present_ready_iff` | `ReadinessRelationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_sufficient_only_true_ready_iff` | `ReadinessRelationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.classify_presence_sufficient_only_false_optional` | `ReadinessRelationProof.lean` | 规则/作用域模型 | F04 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.build_registry_dispatch_wire_consistent` | `RegistryBuildDispatchProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hbuilt: buildRegistry entries = some built; hfound: dispatchMessage epd selector built = DispatchResult.found message; hwire: ∀ offset, groupSelectorOffset epd built = some offset →       readSelectorAt data offset = some selector | 执行结果/拒绝、等式/刻画、布局/消费边界 | ALLOWLIST |
| `PlacementProof.has_group_offset_iff` | `RegistryCheckerProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.check_registry_sound` | `RegistryCheckerProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: checkRegistry entries = true | 条件/存在性、等式/刻画 | ALLOWLIST |
| `PlacementProof.check_registry_complete` | `RegistryCheckerProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hwell: RegistryWellFormed entries | 域合法性/良构 | ALLOWLIST |
| `PlacementProof.check_registry_iff_well_formed` | `RegistryCheckerProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.check_registry_empty` | `RegistryCheckerProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.build_registry_sound` | `RegistryConstructionProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | h: buildRegistry entries = some result | 执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.build_registry_complete` | `RegistryConstructionProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hwell: RegistryWellFormed entries | 域合法性/良构 | ALLOWLIST |
| `PlacementProof.build_registry_some_iff` | `RegistryConstructionProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.build_registry_none_iff` | `RegistryConstructionProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.registry_dispatch_wire_consistent` | `RegistryDispatchProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hwell: RegistryWellFormed entries; hfound: dispatchMessage epd selector entries = DispatchResult.found message; hwire: ∀ offset, groupSelectorOffset epd entries = some offset →       readSelectorAt data offset = some selector | 域合法性/良构、等式/刻画、执行结果/拒绝、布局/消费边界 | ALLOWLIST |
| `PlacementProof.registry_well_formed_empty` | `RegistryValidationProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.registry_well_formed_selector_at_most_one` | `RegistryValidationProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hwell: RegistryWellFormed entries | 域合法性/良构 | ALLOWLIST |
| `PlacementProof.registry_well_formed_not_ambiguous` | `RegistryValidationProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hwell: RegistryWellFormed entries | 域合法性/良构 | ALLOWLIST |
| `PlacementProof.registry_well_formed_group_offset_exists` | `RegistryValidationProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hwell: RegistryWellFormed entries; hgroup: entriesForEpd epd entries ≠ [] | 域合法性/良构、等式/刻画 | ALLOWLIST |
| `PlacementProof.registry_well_formed_selector_unique` | `RegistryValidationProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hwell: RegistryWellFormed entries; hleft: left ∈ entriesForSelector epd selector entries; hright: right ∈ entriesForSelector epd selector entries | 域合法性/良构、成员/唯一性 | ALLOWLIST |
| `PlacementProof.registry_well_formed_dispatch_offset` | `RegistryValidationProof.lean` | 注册表/分发模型 | F06 | T0,T1（静态注册表/分发模型；不证明真实 Load） | hwell: RegistryWellFormed entries; hfound: dispatchMessage epd selector entries = DispatchResult.found message | 域合法性/良构、等式/刻画 | ALLOWLIST |
| `PlacementProof.lookup_scope_missing` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: scopeMatches name scope = [] | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.lookup_scope_unique` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: scopeMatches name scope = [binding] | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.lookup_scope_ambiguous` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: scopeMatches name scope = first :: second :: rest | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_nearest_empty` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.resolve_nearest_first_found` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: lookupInScope name inner = Resolution.found value | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_nearest_first_ambiguous` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: lookupInScope name inner = Resolution.ambiguous | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_nearest_first_missing` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: lookupInScope name inner = Resolution.missing | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_nearest_shadows_outer` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: lookupInScope name inner = Resolution.found value | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_nearest_outer_fallback` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hmissing: lookupInScope name inner = Resolution.missing; houter: resolveNearest name outer = Resolution.found value | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_nearest_ambiguous_blocks_outer` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | hambiguous: lookupInScope name inner = Resolution.ambiguous | 作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.resolve_nearest_missing_of_all_missing` | `ScopeResolutionProof.lean` | 规则/作用域模型 | F05 | T4（条件/作用域局部模型） | h: ∀ scope, scope ∈ stack → lookupInScope name scope = Resolution.missing | 成员/唯一性、作用域/引用、等式/刻画 | ALLOWLIST |
| `PlacementProof.byte_array_composed_segment_round_trip` | `SharedBufferProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hfit: encodePlacedFields fields < 256 ^ octetCount | 范围/宽度/边界、执行结果/拒绝、布局/消费边界 | ALLOWLIST |
| `PlacementProof.encode_placed_fields_split` | `SharedBufferProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | higher lower: List PlacedField | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.byte_array_composed_field_round_trip` | `SharedBufferProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | higher lower: List PlacedField; hvalue: value < 2 ^ width; hlower: PackedBelow lower offset; hhigher: FieldsAbove higher (offset + width); hfieldFits: offset + width ≤ octetCount * 8; hwireFits: encodePlacedFields higher + encodeAtOffset offset value +         encodePlacedFields lower < 256 ^ octetCount | 范围/宽度/边界、布局/消费边界、执行结果/拒绝 | ALLOWLIST |
| `PlacementProof.descriptor_lsb_offset_fits` | `SharedBufferProof.lean` | 抽象数学/算法内核 | F01,F03 | T2,T3（固定布局/位操作模型） | hfit: descriptorBitOffset octet msb + width ≤ octetCount * 8 | 范围/宽度/边界、布局/消费边界 | ALLOWLIST |
| `PlacementProof.slice_within_some_iff` | `SliceWithinIffProof.lean` | 抽象数学/算法内核 | F01,F08 | T5（局部边界模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.slice_within_none_iff` | `SliceWithinIffProof.lean` | 抽象数学/算法内核 | F01,F08 | T5（局部边界模型） | 未发现显式 h* 命名假设（不等于无前提；需检查定义展开/隐式实例） | 无可识别显式前提标签 | ALLOWLIST |
| `PlacementProof.decode_encode_two_field` | `TwoFieldRoundTripProof.lean` | 局部消息/字段模型 | F07 | T5,T6,T7（局部模型） | hheader: message.header < 256; hfirst: message.first < 256; hsecond: message.second < 256 | 范围/宽度/边界 | ALLOWLIST |
| `PlacementProof.encode_decode_two_field` | `TwoFieldRoundTripProof.lean` | 局部消息/字段模型 | F07 | T5,T6,T7（局部模型） | hbytes: ∀ octet, octet ∈ data → octet < 256; h: decodeTwoField data = some message | 范围/宽度/边界、成员/唯一性、布局/消费边界、执行结果/拒绝、等式/刻画 | ALLOWLIST |
| `PlacementProof.encode_two_field_length` | `TwoFieldRoundTripProof.lean` | 局部消息/字段模型 | F07 | T6（局部模型） | hheader: message.header < 256; hfirst: message.first < 256; hsecond: message.second < 256 | 范围/宽度/边界 | ALLOWLIST |

## 4. Mandatory manual review

1. GenericCore/GenericVariant/CIoT: separate protocol-neutral content from selected CIoT-specific assumptions.
2. Placement/Go bit-loop: distinguish pure bit arithmetic from Go implementation correspondence; neither is Rust source refinement.
3. Length/count: separate arithmetic lemmas from actual cursor/consumption semantics and caller preconditions.
4. Registry/dispatch: distinguish static registry well-formedness from runtime dispatch behavior and from source DescriptorSet Load.
5. Instance/scope: distinguish abstract lexical resolution from actual Protobuf graph/descriptor traversal.
6. Message/optional/field-list: inspect input domain, trailing-byte behavior, canonicality and independent field assertions.
7. Error/fuel: distinguish bounded-list termination lemmas from whole-runtime termination/resource guarantees.
8. CodecModel: its declarations are placeholders and must be excluded from “proved evidence” counts.

For each theorem, independent review must record: exact proposition; direct premises; imported definitions and transitive dependencies; axiom dependencies; observable conclusion; F-unit boundary; T-obligation contribution; counterexample/domain limitation; reviewer/date.

## 5. Disposition

This matrix completes a machine-assisted premise extraction and candidate mapping pass, not semantic reconciliation. It is a review worklist. No F-unit/T-obligation is closed. Design remains CHANGES REQUIRED; do not freeze CoreSyntax or begin production Rust implementation based on this matrix.


## 6. CI axiom-print directive cross-check

The exact Formal Placement CI log for NAS commit `e87ce8adf53550152b2f3858e69aecd599a373fd` (run [51928956242](https://github.com/odango-chan/nas-codec/actions/runs/51928956242), job `lean-proof`) was inspected. The corresponding source modules were also checked for their `#print axioms` directives.

The 18 declarations absent from the explicit audit are not just absent from the Python `required` list: the source modules do not issue `#print axioms` for these declarations in the inspected CI path.

| Module | Declarations not printed by the current axiom-audit path |
|---|---|
| `CiotContainerSemanticsProof.lean` | `ciot_cp_div`, `ciot_cp_mod`, `ciot_cp_lt`, `ciot_location_div`, `ciot_location_lt` |
| `GoBitLoopProof.lean` | `set_stream_bit_preserves_length`, `get_stream_bit_after_set_same`, `get_stream_bit_after_set_other`, `write_bits_loop_preserves_before`, `write_bits_loop_preserves_after` |
| `GoByteIndexProof.lean` | `get_stream_bit_append_left`, `get_stream_bit_append_singleton` |
| `GoByteLoopProof.lean` | `getStreamBit_eq_getD`, `getStreamBit_eq_getElem` |
| `PlacementProof.lean` | `uint8_octet_list_round_trip` |
| `CodecModel.lean` | `CodecModel.refined_implies_model`, `CodecModel.budgetVec_refl`, `CodecModel.budgetVec_trans` |

The log also shows the Lean action's built-in `axiom-audit` option is set to false (its action-level audit step is skipped). The workflow then runs its own explicit `#print axioms`/Python allowlist check. That custom check passes for the listed theorem names and the log contains no `sorryAx` matches, but it does not provide per-declaration axiom output for the 18 entries above.

**Correct interpretation:** 357 explicitly listed declarations have recorded axiom output checked against the reviewed core-axiom set. The remaining 18 have been built as part of their modules, but their individual axiom dependencies are not established by this CI run. Do not infer that they are axiom-free or safe merely because the module builds.
