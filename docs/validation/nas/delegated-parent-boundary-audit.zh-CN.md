# NAS Delegated 父级边界核验——第一批

**状态：PARTIAL / SOURCE-CONTRACT REVIEW ONLY**  
**基线：** Registry v8；Schema 2.4.0；`ca-schemas` source commit `73b5a7cba27c92217933cec87d414cf408812888`  
**工作分支：** `audit/nas-delegated-boundary-first-pass-20261228`

## 1. 目的与审计口径

本轮从 78 个字段级引用中抽取前四个 5GMM 代表项，追踪字段定义、IE 类型定义和消息中的实际出现项。目标是确定字节边界来自哪里，而不是仅凭字段没有 `bit_width` 就认定它依赖父区域末尾。

每个引用分别检查：

1. 字段值的本地长度合同；
2. IE 出现项的 NAS 格式、长度指示器和 IEI；
3. 实际消费边界的来源；
4. Decode 的截断/长度不一致行为；
5. Encode 的长度生成与值长度约束；
6. Delegate 是否只保留字节，还是还承担内部语义解析。

本报告只核对了仓库内固定 Schema/Options 元数据及其引用关系。尚未逐条重新核对 ETSI/3GPP 规范正文，也没有执行 Codec Runtime；不得将本报告视为规范符合性或运行时正确性证明。

## 2. 第一批核验结果

| Rule / 字段 | 消息出现项 | 边界来源 | 初步结论 |
|---|---|---|---|
| `R-DELEGATED-ABBA` / `Abba.value` | `AuthenticationRequest.abba`，mandatory LV | 一字节长度前缀；IE 值范围 2..255 octets | LV 长度决定精确消费范围；不是父区域 remainder |
| `R-DELEGATED-AUTHENTICATION_FAILURE_PARAMETER` / `AuthenticationFailureParameter.value` | `AuthenticationFailure.authentication_failure_parameter`，optional TLV，IEI 48 | 一字节 TLV 长度；IE 定义要求值长恰为 14 octets | TLV 长度界定范围，并须检查长度等于 14 |
| `R-DELEGATED-AUTHENTICATION_PARAMETER_AUTN` / `AuthenticationParameterAutn.value` | `AuthenticationRequest.authentication_parameter_autn`，optional TLV，IEI 32 | 一字节 TLV 长度；IE 定义要求值长恰为 16 octets | TLV 长度界定范围，并须检查长度等于 16 |
| `R-DELEGATED-AUTHENTICATION_PARAMETER_RAND` / `AuthenticationParameterRand.value` | `AuthenticationRequest.authentication_parameter_rand`，optional TV，IEI 33 | 无长度字段；IE 定义要求值长恰为 16 octets | 固定值宽度决定消费范围；不得把消息剩余字节全部交给 Delegate |

### 2.1 ABBA

- 值结构：`AuthenticationParameterAutn` 等同类 IE 定义方式；ABBA 自身的 `nas_ie` 声明 `value_min_octets=2`、`value_max_octets=255`。
- 消息出现项：`AuthenticationRequest.abba` 使用 `NAS_IE_FORMAT_LV` 和一字节长度指示器。
- Decode：读取长度 L，验证 L 在 2..255 范围内，再严格消费接下来的 L octets。
- Encode：写入值长度作为 LV 前缀；值长度必须满足 2..255。
- Delegate：只拥有 ABBA 值字节的内部解释；不拥有 LV 前缀，也不能越过 L。

**边界结论：** 明确。边界来自出现项的 LV 长度字段。不是父消息末尾，也不是 ABBA 内部 Delegate 推导。

### 2.2 Authentication Failure Parameter

- IE 定义声明值长度最小/最大均为 14 octets。
- `AuthenticationFailure.authentication_failure_parameter` 使用 optional TLV、8-bit IEI 48、一字节长度指示器。
- Decode：识别 IEI 后读取 L；要求 L=14，并且输入至少包含完整的 14 octets。
- Encode：发出 IEI 48、长度 14 和 14 octets 值。
- Delegate 只接收这 14 octets。

**边界结论：** 明确。TLV 长度字段提供消费边界；固定长度合同进一步将允许长度收窄为 14。

### 2.3 Authentication Parameter AUTN

- IE 定义声明值长度最小/最大均为 16 octets。
- `AuthenticationRequest.authentication_parameter_autn` 使用 optional TLV、8-bit IEI 32、一字节长度指示器。
- Decode：要求 TLV 长度 L=16，完整读取 16 octets。
- Encode：发出 IEI 32、长度 16 和 16 octets 值。
- Delegate 不消费 IEI 或长度字段。

**边界结论：** 明确。TLV 长度提供边界，固定长度合同要求 L=16。

### 2.4 Authentication Parameter RAND

- IE 定义声明值长度最小/最大均为 16 octets。
- `AuthenticationRequest.authentication_parameter_rand` 使用 optional TV、8-bit IEI 33，长度指示器为 NONE。
- Decode：识别 IEI 33 后，依据该 IE 类型的固定 16-octet 值宽度消费值。
- Encode：发出 IEI 33，随后恰好 16 octets；不写长度前缀。
- Delegate 只接收固定的 16-octet 值。

**边界结论：** 明确。边界来自被引用 IE 类型的固定值宽度，而不是 TLV/LV 长度字段或消息 remainder。

## 3. 对“78 个父级边界依赖”的统计口径修正

原始 78 条的筛选条件是：字段级 NAS option 没有显式 `bit_width`。这只是一个可复现的元数据筛选条件，不足以证明 78 条都依赖父区域末尾或外层动态长度。

第一批已经发现至少三种不同边界来源：

1. **出现项长度前缀**：LV/TLV/TLV-E 的长度字段界定值区域。
2. **IE 类型固定宽度**：例如 TV 的 RAND，虽然字段级引用没有 `bit_width`，但 IE 定义给出固定 16 octets。
3. **长度前缀 + 固定值约束**：TLV 的长度字段提供边界，IE 类型的固定 min/max 再约束长度必须相等。

因此，78 应继续作为“缺少字段级 bit_width 的引用”集合，而不应预先命名为“依赖父级边界的 78 项”。完成逐项追踪后，应按实际边界来源重新分类，并单独统计真正依赖父级 Layout / Count / bounded-parent-end 的项目。

## 4. 当前结论与限制

- 第一批：4/78 已完成 Schema 源合同追踪。
- 4 项均能从出现项格式或 IE 类型固定宽度确定精确值边界。
- 没有发现这四项需要把父消息剩余字节交给 Delegate 的情况。
- 这不是对相应 3GPP 条款的独立复核，也不是 Codec 执行测试。
- 未修改 NAS Schema、Registry 或 Runtime；未启动 Rust 生产实现。

## 5. 下一批

继续按 CSV 顺序核验余下 74 项。优先识别并分组：

- LV/TLV/TLV-E 的显式长度边界；
- TV/V 的固定宽度边界；
- 外层 Length/Count/Discriminator 派生边界；
- 父级有界区域末尾边界；
- 目前无法唯一确定边界、必须 fail-closed 的项目。

每项都要记录 Schema 字段定义、消息出现路径、边界来源、长度约束、Delegate 所有权及 Encode/Decode 消费合同。只有完成规范条款复核后，才将状态提升为 NORMATIVE-VERIFIED。


## 2.5 第二批核验结果（第 5–14 项）

| Rule / 字段 | 消息出现项 | 边界来源 | 初步结论 |
|---|---|---|---|
| `R-DELEGATED-AUTHENTICATION_RESPONSE_PARAMETER` | `AuthenticationResponse.authentication_response_parameter`，TLV，IEI 45 | 一字节长度前缀；固定 16 octets | 长度前缀定界，且必须等于 16 |
| `R-5GMM-CIPHERING-DATA-SET-VALIDITY-START-TIME` | `CipheringDataSet.validity_start_time` | 父级 Ciphering Data Set Layout 的动态位置；该字段固定 5 octets | 位置依赖父级 Layout，但字段长度不依赖父级 remainder |
| `R-DELEGATED-DAYLIGHT_SAVING_TIME` | `ConfigurationUpdateCommand.network_daylight_saving_time`，TLV，IEI 73 | 一字节长度前缀；固定 1 octet | 长度前缀定界，且必须等于 1 |
| `R-DELEGATED-EMERGENCY_NUMBER_LIST` | `RegistrationAccept.emergency_number_list`，TLV，IEI 52 | 一字节长度前缀；值长 3..48 octets | TLV 长度提供精确边界 |
| `R-DELEGATED-EPS_BEARER_CONTEXT_STATUS` | Registration Request / Registration Accept，TLV，IEI 96 | 一字节长度前缀；固定 2 octets | 两个出现项均由 TLV 长度定界，且必须等于 2 |
| `R-DELEGATED-EPS-NAS-MESSAGE-CONTAINER` | `RegistrationRequest.eps_nas_message_container`，TLV-E，IEI 112 | 两字节长度前缀；值长 1..65535 octets | TLV-E 长度定界；容器内部 NAS 消息解析不得改变外层消费长度 |
| `R-DELEGATED-EPS_NAS_SECURITY_ALGORITHMS` | `SecurityModeCommand.selected_eps_nas_security_algorithms`，TV，IEI 87 | 固定 1-octet TV 值 | 固定宽度定界 |
| `R-DELEGATED-EXTENDED_EMERGENCY_NUMBER_LIST` | `RegistrationAccept.extended_emergency_number_list`，TLV-E，IEI 122 | 两字节长度前缀；值长 4..65535 octets | TLV-E 长度定界 |
| `R-DELEGATED-EXTENDED_DRX_PARAMETERS` | Registration Request / Registration Accept，TLV，IEI 110 | 一字节长度前缀；值长 1..2 octets | 两个出现项均由 TLV 长度定界 |
| `R-DELEGATED-IMEISV_REQUEST` | `SecurityModeCommand.imeisv_request`，Type 1 TV，IEI 宽度 4 bits | IEI 与值共享一个 octet；值宽度 4 bits | 不能把 bytes 字段的 1 octet 误判为独占 1-octet 值；必须按半字节布局编码/解码 |

### 2.5.1 Authentication Response Parameter

- IE 类型声明 `value_min_octets=16`、`value_max_octets=16`。
- 消息出现项为 `AuthenticationResponse.authentication_response_parameter`，IEI 45，TLV，一字节长度指示器。
- Decode：读取 L，要求 L=16，再消费恰好 16 octets。
- Encode：发出 IEI 45、长度 16 和 16-octet 值。

**边界结论：** 明确。TLV 长度给出边界；固定值合同要求长度恰为 16。

### 2.5.2 Ciphering Data Set Validity Start Time

- 字段位于 `CipheringDataSet.validity_start_time`，不是独立 NAS IE 出现项。
- 字段具有 `variable_position=true` 和 `placement_rule_id=R-5GMM-CIPHERING-DATA-SET-TRAILER`。
- Schema 注释明确对应 TS 24.008 10.5.3.9 Time zone and time IE 的 octets 2..6，因此该字段占 5 octets。
- 其**起始位置**由 Ciphering Data Set 的父级 Layout 决定；其**长度**由被引用时间字段结构固定为 5 octets。
- Decode 必须先按父级 Layout 找到该段，再读取恰好 5 octets。不得把父级剩余字节全部交给该字段。
- Encode 必须在父级 Layout 指定的位置写入恰好 5 octets。

**边界结论：** 这是“父级决定位置、字段合同决定长度”，不是“父级 remainder 决定长度”。它应归入 parent-layout-positioned / fixed-width，而非 parent-end-delimited。

### 2.5.3 Daylight Saving Time

- IE 类型固定为 1 octet。
- 消息出现项使用 TLV、IEI 73、一字节长度指示器。
- Decode 要求 L=1；Encode 发出 IEI、长度 1 和一个值 octet。

**边界结论：** TLV 长度与固定值宽度共同限定，实际值边界唯一。

### 2.5.4 Emergency Number List

- IE 类型值长范围为 3..48 octets。
- 消息出现项使用 TLV、IEI 52、一字节长度指示器。
- Decode 读取 L，验证 3≤L≤48，并消费恰好 L octets。
- Encode 根据值长度生成一字节长度前缀。

**边界结论：** 由 TLV 长度确定值边界；Delegate 只处理该有界值内部的号码列表结构。

### 2.5.5 EPS Bearer Context Status

- IE 类型固定为 2 octets。
- Registration Request 和 Registration Accept 两处均使用 TLV、IEI 96、一字节长度指示器。
- Decode 两处都必须要求 L=2；Encode 两处都生成长度 2。

**边界结论：** 两个消息出现项都由 TLV 长度定界，并受固定 2-octet 合同约束。不能只核对其中一个出现项。

### 2.5.6 EPS NAS Message Container

- IE 类型值长范围为 1..65535 octets。
- Registration Request 出现项使用 TLV-E、IEI 112、两字节长度指示器。
- Decode 读取两字节长度 L，验证 1≤L≤65535，严格消费 L octets。
- 容器内部 NAS 消息的解析必须限制在这 L octets 内。内部解析成功或失败都不能改变外层 IE 的消费长度。
- Encode 先生成容器 payload，再按其精确长度写入两字节长度字段。

**边界结论：** 外层 TLV-E 提供明确边界；内部协议解析是嵌套语义，不拥有外层后续字节。

### 2.5.7 EPS NAS Security Algorithms

- IE 类型固定为 1 octet。
- Security Mode Command 出现项使用 TV、IEI 87，无长度指示器。
- Decode 识别 IEI 后消费固定 1-octet 值；Encode 发出 IEI 后写入一个值 octet。

**边界结论：** 固定宽度 TV，不依赖父级 remainder。

### 2.5.8 Extended Emergency Number List

- IE 类型值长范围为 4..65535 octets。
- Configuration Update Command 出现项使用 TLV-E、IEI 122、两字节长度指示器。
- Decode 读取 L，验证 4≤L≤65535，并消费恰好 L octets。
- Encode 按 payload 精确长度生成两字节长度前缀。

**边界结论：** TLV-E 长度给出唯一边界；Delegate 仅处理该有界值内部结构。

### 2.5.9 Extended DRX Parameters

- IE 类型值长范围为 1..2 octets。
- Registration Request 与 Registration Accept 均使用 TLV、IEI 110、一字节长度指示器。
- Decode 两处都验证 1≤L≤2，并消费恰好 L octets。
- Encode 根据 1 或 2 octets 的值长度生成 TLV 长度。

**边界结论：** 两个出现项均有显式 TLV 边界；必须保留 1-octet 与 2-octet 两种合法值长。

### 2.5.10 IMEISV Request

- IE 类型的 Schema 值字段是 `bytes value`，IE 类型声明值长度为 1 octet。
- Security Mode Complete 出现项使用 Type 1 TV，IEI 宽度 4 bits，且出现项声明 `value_bits=4`。
- 因此线上结构是 IEI 与值共用一个 octet；值只占其中 4 bits。
- Decode 必须按 Type 1 半字节规则提取值；Encode 必须只写对应 4-bit 值并保留/校验另一半的规定编码。
- 不得将 Schema 中的 `bytes` 容器长度 1 解释为该字段独占一个完整 octet，也不得把它当作普通 8-bit TV。

**边界结论：** 字节边界来自共享 octet，语义边界来自 4-bit Type 1 布局。该项是本批需要单独核对位序、半字节位置和 spare/IEI 组合规则的高风险项；在运行时验证前不得标记为实现已验证。

## 2.6 第二批小结

- 第二批：10/78 完成 Schema 源合同追踪；累计 14/78。
- 其中 7 项由 TLV/TLV-E 长度字段定界；1 项由固定 8-bit TV 宽度定界；1 项（IMEISV Request）为共享 octet 的 4-bit Type 1 TV；1 项（Ciphering Data Set validity start time）由父级 Layout 定位但自身固定 5 octets。
- IMEISV Request 是共享 octet 的 4-bit Type 1 TV，不能按普通 bytes/8-bit 值处理。
- 本批未发现需要将父消息 remainder 无界交给 Delegate 的情况。
- 以上仍是 Schema 源合同审查，不代表 Codec Runtime 已正确实现这些消费合同。
