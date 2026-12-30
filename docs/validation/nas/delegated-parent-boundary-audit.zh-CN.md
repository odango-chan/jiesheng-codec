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
- Registration Accept 出现项使用 TLV-E、IEI 122、两字节长度指示器。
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
- Security Mode Command 出现项使用 Type 1 TV，IEI 宽度 4 bits，且出现项声明 `value_bits=4`。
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


## 2.7 第三批核验结果（第 15–25 项）

| Rule / 字段 | 出现位置 | 边界来源 | 初步结论 |
|---|---|---|---|
| `R-DELEGATED-MOBILE_STATION_CLASSMARK2` | `RegistrationRequest.mobile_station_classmark_2`，TLV，IEI 65 | 一字节长度前缀；固定 3 octets | TLV 长度定界且必须为 3 |
| `R-DELEGATED-NAS-MESSAGE-CONTAINER` | Registration Request、Deregistration Request、Service Request、Security Mode Complete、Control Plane Service Request | TLV-E，IEI 113，两字节长度 | 每个出现项都由外层 TLV-E 长度界定 |
| `R-DELEGATED-NETWORK_NAME` | `ConfigurationUpdateCommand.full_name_for_network` / `short_name_for_network`，TLV，IEI 67 / 69 | 一字节长度前缀；值长 1..255 | 两个出现项均显式定界 |
| `R-DELEGATED-NON3GPP_NW_PROVIDED_POLICIES` | `RegistrationAccept.non_3gpp_nw_policies`，Type 1 TV | IEI 4 bits 与值 4 bits 共用一个 octet | 4-bit 半字节边界，不是独占字节值 |
| `R-5GMM-ODACD-OS-APP-ID-VALUE` | `OperatorDefinedOsAppId.os_app_id_value` | 同一结构中的 `os_app_id_length`，一字节长度 | 局部长度字段定界；重复项数量由上层 count 字段控制 |
| `R-5GMM-PAYLOAD-CONTAINER-DELEGATED-CONTENT` | `PayloadContainer.payload_content`；Registration Request / UL NAS Transport / DL NAS Transport / Control Plane Service Request | 外层 Payload Container 的 TLV-E 或 LV-E 长度 | 整个容器值区域有界；容器类型决定内部语义 |
| `R-5GMM-PAYLOAD-CONTAINER-ENTRY-CONTENTS` | `PayloadContainerEntry.payload_container_entry_contents` | `length_of_entry` 两字节字段；扣除已消费的头部和 optional IE 后的 entry remainder | 真正的父级有界 remainder；不得越过当前 entry end |
| `R-5GMM-PAYLOAD-CONTAINER-OPTIONAL-IE-VALUE` | `PayloadContainerOptionalIe.ie_value` | 同一结构中的 `length_of_optional_ie`，一字节长度 | 局部长度字段定界 |
| `R-DELEGATED-PLMN_LIST` | `RegistrationAccept.equivalent_plmns`，TLV，IEI 74 | 一字节长度前缀；值长 3..45 | TLV 长度定界 |
| `R-DELEGATED-RELEASE_ASSISTANCE_INDICATION` | UL NAS Transport / Control Plane Service Request，Type 1 TV | IEI 4 bits 与值 4 bits 共用一个 octet | 4-bit 半字节边界 |
| `R-DELEGATED-S1_UE_NETWORK_CAPABILITY` | `RegistrationRequest.s1_ue_network_capability`，TLV，IEI 23 | 一字节长度前缀；值长 2..13 | TLV 长度定界 |

### 2.7.1 Mobile Station Classmark 2

- IE 类型固定为 3 octets。
- Registration Request 出现项使用 TLV、IEI 65、一字节长度指示器。
- Decode 要求 L=3 并消费恰好 3 octets；Encode 写入长度 3 和三个值 octets。

**边界结论：** TLV 长度明确界定值区域，固定宽度合同要求 L=3。

### 2.7.2 NAS Message Container

- IE 类型值长范围为 1..65535 octets，承载 5GS NAS 消息或相关非明文内容。
- 当前 Schema 出现于 Registration Request、Deregistration Request UE Originating、Service Request、Security Mode Complete 和 Control Plane Service Request；均使用 TLV-E、IEI 113、两字节长度指示器。
- Decode 必须按每个出现项的两字节长度严格切出容器 payload，再在该切片内执行内层 NAS 处理。
- Encode 必须以容器 payload 的实际长度生成两字节长度字段。
- 内层 NAS 解码器不能读取外层 IE 之后的数据，也不能自行改变外层已确定的消费边界。

**边界结论：** 五个消息出现项均有显式 TLV-E 边界。它们共享一个 IE 类型，但出现项路径必须分别覆盖。

### 2.7.3 Network Name

- IE 类型值长范围为 1..255 octets。
- Configuration Update Command 有两个出现项：Full name 使用 IEI 67，Short name 使用 IEI 69；两者均为 TLV 和一字节长度指示器。
- Decode 对两个出现项分别读取 L，验证 1≤L≤255，并消费恰好 L octets。
- Encode 按各自值长度生成长度前缀。

**边界结论：** 两个出现项的边界均由 TLV 长度提供。不能只验证其中一个名称字段。

### 2.7.4 Non-3GPP NW Provided Policies

- IE 类型值固定为 1 octet。
- Registration Accept 出现项使用 Type 1 TV，IEI 宽度为 4 bits，并声明 `value_bits=4`。
- IEI 与值共用一个 octet；值只占 4 bits。
- Decode/Encode 必须遵守 Type 1 半字节布局，不得把它当作普通 8-bit TV。

**边界结论：** 共享 octet 的 4-bit 值。与前批 IMEISV Request 一样，需要按半字节而非独占字节验证。

### 2.7.5 Operator-defined OS App ID Value

- `OperatorDefinedOsAppId` 是 `OperatorDefinedOsAppCriteria.app_ids` 的重复元素；其重复次数由 `number_of_app_ids` 提供。
- 每个元素先有 16-octet OS ID，再有一字节 `os_app_id_length`，最后是 `os_app_id_value`。
- `os_app_id_value` 的精确字节数由同一元素内的 `os_app_id_length` 决定。
- Decode 必须在当前元素范围内读取该长度，并消费恰好 L octets；Encode 必须根据 value 长度生成该字段。
- 外层 Operator-defined Access Category Definitions 还有 definition / criteria 长度边界；这些外层边界不得被内层 OS App ID 长度取代。

**边界结论：** 由同一元素中的显式长度字段定界，不依赖父级 remainder。其上层重复计数和外层长度是额外的嵌套约束。

### 2.7.6 Payload Container Delegated Content

- `PayloadContainer` 的值区域是 Payload Container contents；不同 container type 可能由本 Schema 解析，也可能由其他协议/规范定义。
- `payload_content` 仅用于由外部规范拥有内容的类型；其 Schema 注释明确指出，value-part length bounds this payload。
- Registration Request 和 Control Plane Service Request 使用 TLV-E、IEI 123、两字节长度；UL NAS Transport 和 DL NAS Transport 使用 LV-E、两字节长度。
- Decode 必须把完整的外层 IE 值切片作为该容器内容的上限。内层应用协议只可在此切片内解析。
- Encode 必须按 delegated payload 的精确长度生成外层 TLV-E/LV-E 长度。

**边界结论：** 外层 IE 长度提供有界 payload 区域。它是 parent-bounded payload，但不是无界读取父消息 remainder；真正的上限是外层 IE end。

### 2.7.7 Payload Container Entry Contents

- `PayloadContainerEntry` 以两字节 `length_of_entry` 开始。该长度统计长度字段之后的 entry octets。
- Entry 内先有 optional IE 数量和 payload container type 的共享 octet，再有指定数量的 optional IEs，最后是 `payload_container_entry_contents`。
- Schema 明确规定最后字段由“entry length minus octets already consumed”限定。
- Decode 必须先计算当前 entry 的 end offset；按 count 解码 optional IEs；剩余且仍位于 entry end 以内的 octets 才属于 delegated contents。
- Encode 必须先生成 entry 内各字段，再根据 entry 总长度回填 `length_of_entry`。
- 若 optional IE 解析已越过 entry end，或剩余长度为负，必须失败；不得继续读取下一个 entry 的字节。

**边界结论：** 这是目前已确认的真正 parent-bounded remainder 依赖之一。它依赖的是显式 `length_of_entry` 所建立的局部父级边界，而不是整个 NAS 消息末尾。

### 2.7.8 Payload Container Optional IE Value

- Optional IE 结构先有一字节 IEI，再有一字节 `length_of_optional_ie`，随后才是 `ie_value`。
- `ie_value` 精确长度由 `length_of_optional_ie` 决定。
- 对 Request Type、Release Assistance Indication、MA PDU Session Information 等 4-bit 值，Schema 注释要求值占一个 octet 的 bits 1..4，bits 5..8 为零。
- Decode 必须先按长度切出 value，再依据 IEI 选择该 IE 的值语义；对 4-bit 值还需验证 spare bits。
- Encode 必须写入正确的一字节长度和值表示。

**边界结论：** 字节边界由局部长度字段提供；具体值语义由 IEI discriminator 选择。不能把未知 IEI 的值交给已知 IE 专用解析器。

### 2.7.9 PLMN List

- IE 类型值长范围为 3..45 octets。
- Registration Accept 出现项使用 TLV、IEI 74、一字节长度指示器。
- Decode 要求 3≤L≤45 并消费恰好 L octets；Encode 按实际列表长度生成前缀。

**边界结论：** TLV 长度明确界定列表值；列表内部元素解析不能越过该边界。

### 2.7.10 Release Assistance Indication

- IE 类型固定为 1 octet。
- UL NAS Transport 与 Control Plane Service Request 均使用 Type 1 TV、IEI 宽度 4 bits、`value_bits=4`。
- IEI 和值共享一个 octet；值占 4 bits。
- Decode/Encode 必须分别验证两个消息出现项的半字节布局。

**边界结论：** 共享 octet 的 4-bit Type 1 值，不是独占 8-bit TV。

### 2.7.11 S1 UE Network Capability

- IE 类型值长范围为 2..13 octets。
- Registration Request 出现项使用 TLV、IEI 23、一字节长度指示器。
- Decode 要求 2≤L≤13 并消费恰好 L octets；Encode 根据值长度生成 TLV 前缀。

**边界结论：** TLV 长度明确界定值区域；Delegate 只拥有该有界值。

## 2.8 第三批小结

- 第三批：11/78 完成 Schema 源合同追踪；累计 25/78。
- 其中 6 项由外层或局部显式长度字段直接定界；2 项为 Type 1 共享 octet 的 4-bit 值；1 项为固定 3-octet TLV；1 项为父级 entry 长度限定的 remainder；1 项为外层 TLV-E/LV-E 长度限定的 delegated payload。
- 本批首次明确确认了 `PayloadContainerEntry.payload_container_entry_contents` 是真正的父级有界 remainder 消费点。
- `PayloadContainer.payload_content` 也由父 IE 长度限定，但其边界是完整外层 IE 值切片，不是无界消息 remainder。
- 仍未执行 Runtime 验证或逐条完成规范正文复核。


## 2.9 第四批核验结果（第 26–36 项）

| Rule / 字段 | 出现位置 | 边界来源 | 初步结论 |
|---|---|---|---|
| `R-DELEGATED-S1_UE_SECURITY_CAPABILITY` | `SecurityModeCommand.replayed_s1_ue_security_capabilities`，TLV，IEI 25 | 一字节长度；值长 2..5 | TLV 长度定界 |
| `R-5GMM-SOR-SECURED-PACKET` | `SorTransparentContainer.update_data.secured_packet`；Registration Accept / Registration Complete | SOR 容器外层 TLV-E 长度；secured packet 是选定 payload 分支的剩余值 | 外层 IE end 限定的父级 remainder |
| `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` | `SorGeographicalAreaDescription.shape_description` | `type_of_shape` 选择 TS 23.032 的 shape grammar；NAS 层没有独立 length/count | 类型驱动的外部语法；必须确认每种 shape 的精确消费合同 |
| `R-DELEGATED-SUPPORTED_CODEC_LIST` | `RegistrationRequest.supported_codecs`，TLV，IEI 66 | 一字节长度；值长 3..255 | TLV 长度定界 |
| `R-DELEGATED-TIME_ZONE` | `ConfigurationUpdateCommand.local_time_zone`，TV，IEI 70 | 固定 1 octet | 固定宽度 TV |
| `R-DELEGATED-TIME_ZONE_AND_TIME` | `ConfigurationUpdateCommand.universal_time_and_local_time_zone`，TV，IEI 71 | 固定 7 octets | 固定宽度 TV |
| `R-5GMM-UPU-SECURED-PACKET` | `UeParametersUpdateDataSet.secured_packet` | 同一 data set 的两字节 `length_of_data_set` | 局部长度字段定界 |
| `R-DELEGATED-UE-RADIO-CAPABILITY-ID` | Registration Request / Registration Accept / Configuration Update Command | TLV，IEI 103，一字节长度；值长 1..255 | 所有出现项均显式定界 |
| `R-DELEGATED-WUS_ASSISTANCE_INFORMATION` | Registration Request / Registration Accept，TLV，IEI 26 / 28 | 一字节长度；固定 1 octet | TLV 长度与固定值宽度一致 |
| `R-DELEGATED-UE_REQUEST_TYPE` | Registration Request / Service Request / Control Plane Service Request，TLV，IEI 41 | 一字节长度；固定 1 octet | 所有出现项均显式定界 |
| `R-DELEGATED-NID` | Registration Request / Registration Accept，TLV，IEI 50 | 一字节长度；固定 6 octets | TLV 长度定界且必须为 6 |

### 2.9.1 S1 UE Security Capability

- IE 类型值长范围为 2..5 octets。
- Security Mode Command 出现项使用 TLV、IEI 25、一字节长度指示器。
- Decode 要求 2≤L≤5 并消费恰好 L octets；Encode 按实际值长度生成前缀。

**边界结论：** TLV 长度明确界定值区域。

### 2.9.2 SOR Secured Packet

- `SorTransparentContainer` 出现在 Registration Accept 和 Registration Complete；两处均使用 TLV-E、IEI 115、两字节长度指示器。
- `SorTransparentContainer` 根据 SOR data type 选择 `SorUpdateData` 或 acknowledgement 分支。
- 在 `SorUpdateData` 中，SOR-MAC-IAUSF 和 CounterSOR 先占用固定字段；list type 0 时，`secured_packet` 是该容器余下的 octets。
- 因此其边界不是 NAS 消息末尾，而是外层 SOR TLV-E 的 value end。
- Decode 必须先建立外层 IE 的 end offset，解析固定头字段后，把当前容器内的剩余有界切片交给 secured-packet Delegate。
- Encode 必须先生成 secured packet，再由外层 TLV-E 计算完整容器长度。

**边界结论：** 外层 IE end 限定的父级 remainder。它是明确有界的，不允许 Delegate 越过 SOR TLV-E。

### 2.9.3 SOR Geographical Area Description Shape

- `SorGeographicalAreaDescriptions` 先给出一个 octet 的 description count，再按 count 读取 `SorGeographicalAreaDescription`。
- 每个 description 先有一个 octet 的 `type_of_shape`，随后是 `shape_description`。
- Schema 明确说明 shape 的编码与宽度由 TS 23.032 Table 2a 和 clause 7.3 决定；至少一种 shape 的宽度是可变的。NAS 层没有给每个 shape_description 单独增加 length 字段。
- 因此不能把 `shape_description` 当作固定宽度 bytes，也不能简单地把整个父级 remainder 分配给第一个 description。
- Decode 必须依据 type_of_shape 选择对应的 TS 23.032 语法，并由该语法精确确定当前 shape 的消费长度，随后才能解析下一个 counted description。
- 若某个 type 的语法无法在当前有界 SOR payload 内确定唯一消费长度，必须 fail closed；不得猜测长度或吞掉后续 description。
- 外层 SOR TLV-E 仍是最终硬上限。

**边界结论：** 类型驱动的外部语法边界，受外层 SOR IE end 限制。当前仓库 Schema 说明了 discriminator 和外层上限，但尚未在本轮独立证明 TS 23.032 每种 shape 的逐项长度规则。此项保持 OPEN，不标记为已证明。

### 2.9.4 Supported Codec List

- IE 类型值长范围为 3..255 octets。
- Registration Request 出现项使用 TLV、IEI 66、一字节长度指示器。
- Decode 要求 3≤L≤255 并消费恰好 L octets；Encode 按实际列表长度生成前缀。

**边界结论：** TLV 长度明确界定列表值。

### 2.9.5 Time Zone

- IE 类型固定为 1 octet。
- Configuration Update Command 出现项使用 TV、IEI 70，无长度字段。
- Decode 在识别 IEI 后消费固定 1-octet 值；Encode 发出 IEI 和一个值 octet。

**边界结论：** 固定宽度 TV。

### 2.9.6 Time Zone and Time

- IE 类型固定为 7 octets。
- Configuration Update Command 出现项使用 TV、IEI 71，无长度字段。
- Decode 在识别 IEI 后消费固定 7-octet 值；Encode 发出 IEI 和七个值 octets。

**边界结论：** 固定宽度 TV，不依赖父级 remainder。

### 2.9.7 UPU Secured Packet

- `UeParametersUpdateDataSet` 先包含 data-set type，再包含两字节 `length_of_data_set`。
- `secured_packet` 是 oneof 中由 data-set type 选择的分支；Schema 明确说明 data-set length bounds it。
- Decode 必须将 secured packet 限制在 `length_of_data_set` 所定义的 data-set value 范围内。
- Encode 必须根据所选分支的实际长度生成两字节 length。
- 外层 UPU transparent container 还有自己的 value/layout 边界；两层边界都必须遵守。

**边界结论：** 由局部两字节长度字段明确界定。data-set type 选择语义，不代替长度字段。

### 2.9.8 UE Radio Capability ID

- IE 类型值长范围为 1..255 octets；值结构由 TS 23.003 29.2 定义。
- 当前出现项包括 Registration Request、Registration Accept 和 Configuration Update Command；均使用 TLV、IEI 103、一字节长度指示器。
- Decode 对每个出现项要求 1≤L≤255，消费恰好 L octets，再在该切片内按 TS 23.003 语义解释。
- Encode 根据实际 ID 值生成一字节长度前缀。

**边界结论：** 三处消息出现项均由 TLV 长度定界。外部 ID 语义不得改变 NAS 消费边界。

### 2.9.9 WUS Assistance Information

- IE 类型固定为 1 octet。
- Registration Request 与 Registration Accept 分别使用 TLV、IEI 26 / 28、一字节长度指示器。
- Decode 两处均要求 L=1；Encode 两处均发出长度 1。

**边界结论：** TLV 长度和固定宽度一致；两处出现项均需覆盖。

### 2.9.10 UE Request Type

- IE 类型固定为 1 octet。
- Registration Request、Service Request 和 Control Plane Service Request 均使用 TLV、IEI 41、一字节长度指示器。
- Decode 三处均要求 L=1；Encode 三处均发出长度 1。

**边界结论：** 三处出现项均由 TLV 长度定界，并受固定 1-octet 合同约束。

### 2.9.11 NID

- IE 类型固定为 6 octets。
- Registration Request 和 Registration Accept 均使用 TLV、IEI 50、一字节长度指示器。
- Decode 两处均要求 L=6；Encode 两处均发出长度 6。

**边界结论：** 两处出现项均由 TLV 长度定界，并受固定 6-octet 合同约束。

## 2.10 第四批小结

- 第四批：11/78 完成 Schema 源合同追踪；累计 36/78。
- 其中 6 项由 TLV 长度定界；2 项由固定 TV 宽度定界；1 项由局部两字节长度定界；1 项由外层 SOR TLV-E 限定父级 remainder；1 项依赖 TS 23.032 的 type-directed shape grammar。
- SOR secured packet 是第二个明确的 parent-bounded remainder 示例，但其硬边界是外层 TLV-E end。
- SOR shape description 不能仅靠 NAS 层的 bit_width 或 length 字段确定。必须按 type_of_shape 执行 TS 23.032 语法；本轮未完成规范正文逐类型核验，状态保持 OPEN。
- 仍未执行 Codec Runtime 验证。


## 2.11 第五批核验结果（第 37–47 项）

| Rule / 字段 | 所属结构 | 边界来源 | 初步结论 |
|---|---|---|---|
| `R-5GMM-RELAYKEY-REQUEST-CP-PRUK-ID-DELEGATED` | `RelayKeyRequestParameters.cp_pruk_id` | Relay Key Request 外层 LV value end；UIT 选择 CP-PRUK 分支，分支消费该 value 的剩余部分 | 父级有界 remainder；CP-PRUK 内容语义由 TS 33.503 定义 |
| `R-5GMM-RELAYKEY-RESPONSE-CP-PRUK-ID-DELEGATED` | `RelayKeyResponseParameters.cp_pruk_id` | Relay Key Response 外层 LV-E value end；固定 Key 32 octets + Nonce 16 octets 后的剩余部分 | 父级有界 remainder；不允许越过 IE value end |
| `R-5GMM-N3IWF-FQDN-DELEGATED` | `N3iwfIdentifier.fqdn` | 外层 N3IWF Identifier IE value end；identifier type=FQDN 选择该分支 | 类型选择的末尾字段；TS 23.003 定义 FQDN 内容语义，外层 IE 长度给出硬边界 |
| `R-5GMM-TNAN-SSID-DELEGATED` | `TnanInformation.ssid` | 同一结构中的一字节 `ssid_length`，范围 0..32 | 局部长度字段定界；IEEE 802.11 定义 SSID 语义 |
| `R-DELEGATED-UNKNOWN-TYPE-6-IE` | `UnknownType6Ie.contents` | Type 6 entry 的两字节 `length` | 局部长度字段定界；未知 IE 值按协议忽略，但其边界仍须严格消费 |
| `R-DELEGATED-AUN3-DEVICE-SECURITY-KEY-CONTENT` | `Aun3DeviceSecurityKey.key_content` | 同一 IE 内一字节 `length_of_key_content` | 局部长度字段定界；TS 33.501 定义 key 内容语义 |
| `R-DELEGATED-SLICE-DEREGISTRATION-INACTIVITY-TIMER` | `OnDemandNssaiInformation.slice_deregistration_inactivity_timer` | 父级 entry length；剩余恰为 3 octets 时出现，字段宽度固定 3 octets | 父级局部边界 + 固定宽度；外部规范只拥有值域语义 |
| `R-DELEGATED-ACCESS_TECHNOLOGY_UTILIZATION_CONTROL` | `AccessTechnologyUtilizationControl.value` | 当前 IE value end；值长 0..3 octets | 外层 IE 有界的 delegated value；TS 24.301 定义内部语义 |
| `R-DELEGATED-IPHC-CONTAINER` | `IpHeaderCompressionConfiguration.additional_context_parameters_container` | IPHC Configuration IE value end；该字段为最后一个可选字段 | 父级 IE 有界 remainder；ROHC profile 定义内部结构 |
| `R-DELEGATED-PORT-MGMT-CONTAINER` | `PortManagementInformationContainer.port_management_information_container` | Type 6 IE 的外层长度字段 | 外层长度定界；内容是 TS 24.539 消息，不应由 NAS Codec 解释 |
| `R-DELEGATED-PCO-UNIT-CONTENTS` | `ProtocolConfigurationOption.contents` | 同一协议选项中的一字节 `length` | 局部长度字段定界；协议标识选择 PPP 等内部协议语义 |

### 2.11.1 Relay Key Request CP-PRUK ID

- `RelayKeyRequestParameters` 的 value part 包含 Relay Service Code、Nonce_1、UIT 和 UE ID。
- UIT 位于固定头部，选择 SUCI 或 CP-PRUK ID。
- CP-PRUK ID 从 UIT octet 之后开始，占用当前 Relay Key Request value 的剩余 octets。
- 外层 Relay Key Request occurrence 在当前 Schema 中声明为 LV，长度指示器为一字节，因此应按该声明读取 value end。但同一出现项同时声明 value_max_octets=65536，与一字节长度指示器的可表示范围明显冲突。该矛盾必须作为 Schema/规范核对项保留，不能由本审计擅自改成 LV-E 或推断其正确最大值。
- Decode 必须先按当前 Schema 声明建立 LV value end，再按 UIT 选择分支；在长度宽度与最大长度冲突解决前，不得将该项视为可冻结合同。CP-PRUK Delegate 只能接收当前 IE 内的剩余切片。
- Encode 必须先生成 CP-PRUK ID，再按最终确认的协议长度格式生成外层长度。

**边界结论：** 父级有界 remainder。TS 33.503 定义 CP-PRUK ID 的内容语义，但 NAS 层 LV-E 负责确定它可消费的最大字节范围。TS 24.501 当前引用未给出 TS 33.503 的具体子条款和版本；该规范引用完整性仍需单独确认。

### 2.11.2 Relay Key Response CP-PRUK ID

- Relay Key Response value part 的最小结构为 32-octet Key KNR_ProSe、16-octet Nonce_2 和 CP-PRUK ID。
- Schema 将 CP-PRUK ID 放在 value octets 49 至末尾。
- 外层 Relay Key Response 使用 LV-E，value 长度范围为 49..65535。
- Decode 必须在外层 value end 内先消费 32 + 16 octets，再将剩余有界切片交给 CP-PRUK Delegate。
- Encode 必须验证固定头部长度，并以 CP-PRUK ID 的实际长度生成外层 LV-E 长度。
- Schema 已记录 TS 24.501 table 9.11.3.90.1 与 figure 9.11.3.90.1 对 Key 起始 octet 的文本冲突；本审计不重新裁决该冲突，只记录其对固定头部边界的影响。

**边界结论：** 父级有界 remainder。不能把 CP-PRUK ID 当作 NAS message remainder；它只拥有当前 Relay Key Response IE value 的剩余部分。

### 2.11.3 N3IWF FQDN

- `N3iwfIdentifier` 先读取一字节 identifier type，再由 type 选择 IPv4、IPv6、IPv4v6 或 FQDN。
- FQDN 是该结构的末尾分支，Schema 标明其内容由 TS 23.003 clauses 28.3.2.2.2、.3、.8、.9 定义。
- 整个 N3IWF Identifier value 由外层 NAS IE 长度限定；FQDN 分支只能消费该 value 中 type octet 之后的剩余部分。
- Decode 必须在外层 IE value slice 内执行 TS 23.003 FQDN 语义处理，不得读取下一个 NAS IE。
- Encode 必须先生成 FQDN value，再计算 N3IWF Identifier 的完整长度。

**边界结论：** 类型选择的末尾字段，具有明确外层 IE end。外部规范定义内容语义，NAS IE 长度定义消费上限。

### 2.11.4 TNAN SSID

- TNAN Information 的 flags octet 决定是否出现 TNGF ID 和 SSID。
- 当 SSID indicator 为 1 时，先出现一字节 `ssid_length`，随后是 SSID octet string。
- Schema 将长度范围限制为 0..32。
- Decode 必须要求 SSID 字节数与 `ssid_length` 完全一致，并同时受外层 TNAN IE end 限制。
- Encode 必须按 SSID 的实际字节数生成长度字段。
- IEEE 802.11 定义 SSID 语义，但 NAS 层显式长度已经确定字节边界。

**边界结论：** 这是局部长度字段定界，不是 parent-remainder 字段。不能因为值语义委托给 IEEE 802.11，就把长度控制也委托出去。

### 2.11.5 Unknown Type 6 IE

- Type 6 IE Container 的每个 entry 先有 embedded IEI，再有两字节 `length`，随后是该 embedded IE 的 value。
- 未知 embedded IEI 选择 `UnknownType6Ie` 分支。
- TS 24.501 clause 7.6.4.1 要求接收方忽略未知 Type 6 IE；Schema 保留其有界 octets。
- Decode 必须严格消费 entry length 指定的 value。忽略其语义不等于忽略其长度，也不允许跳过到下一个 entry。
- Encode 若保留未知值，必须按其实际长度生成 entry length。

**边界结论：** 局部两字节长度定界。未知类型的处理策略与字节边界是两个独立问题。

### 2.11.6 AUN3 Device Security Key Content

- AUN3 Device Security Key value part 包含 flags、一个字节 `length_of_key_content` 和 key content。
- Schema 将 key content 长度限制为 32..253 octets，并明确长度字段统计后续 key content。
- Decode 必须消费恰好该长度，且同时遵守外层 IE 最大值长度。
- Encode 必须根据 key content 长度生成一字节长度字段。
- TS 33.501 定义 Master Session Key / KWAGF Key 的内容语义；NAS 层长度字段决定消费范围。

**边界结论：** 局部长度字段定界。外部密钥规范不拥有 NAS 后续字段或后续 IE 的字节。

### 2.11.7 Slice Deregistration Inactivity Timer

- On-demand NSSAI Information entry 以一字节 `length_of_information` 限定 entry 内容。
- Entry 内先有 embedded S-NSSAI，再可能有 3-octet timer。
- Schema 明确规定：只有当 entry 长度减去 embedded S-NSSAI 的实际长度后恰好剩余 3 octets，timer 才存在。
- Timer 自身宽度固定为 3 octets；TS 24.301 clause 9.9.3.68 定义其值域语义。
- Decode 必须先建立 entry end，解码 S-NSSAI 后计算剩余长度：0 表示无 timer，3 表示有 timer，其他值均失败。
- Encode 必须按该条件决定 timer 是否存在，并回填 entry length。

**边界结论：** 父级局部长度决定 presence 和最大范围，字段本身固定 3 octets。外部规范不决定 timer 是否存在。

### 2.11.8 Access Technology Utilization Control

- IE 类型声明 value 长度为 0..3 octets。
- Schema 明确说明 TS 24.501 只建模 NAS framing，内部结构委托 TS 24.301 clause 9.9.3.3A。
- Decode 必须先按外层 NAS IE length 切出 0..3 octets 的有界 value，再把该切片交给对应版本的 TS 24.301 语义解析器。
- 当前引用为 Release 19 非特定版本引用，精确 TS 24.301 版本尚未确定。
- 在版本和内容结构未核实前，不能声称该 Delegate 的内部语义已被完整验证；但其 NAS 字节消费边界已经明确。

**边界结论：** 外层 IE 有界 delegated value。协议版本缺口影响语义验证，不影响 NAS 外层长度边界。

### 2.11.9 IP Header Compression Additional Context Parameters Container

- IPHC Configuration value 中，additional context parameters type 后可跟 profile-specific container。
- Schema 明确该 container 是该 IE value 的最后一个字段，内部结构按 ROHC profile 定义。
- Decode 必须以 IPHC Configuration IE value end 为硬边界，把 type 对应的剩余切片交给对应 profile 解析器。
- Encode 必须由 profile 解析器生成 container，再计算整个 IE value 长度。
- 不能让 ROHC profile parser 读取后续 NAS IE，也不能把整个 PDU remainder 当作容器。

**边界结论：** 父级 IE 有界 remainder。profile-specific 语义与 NAS IE framing 分离。

### 2.11.10 Port Management Information Container

- IE value 是 TS 24.539 clause 8 定义的 Port Management Service message。
- Schema 明确该内容不属于 5GSM IE 结构，NAS Schema 只保存 typed octets。
- 外层 Port Management Information Container 使用 Type 6 IE 长度确定 value end。
- Decode 必须严格消费该长度范围；若需要解释内部消息，应交给独立 TS 24.539 Codec。
- Encode 必须使用独立协议编码器生成 payload，再由 NAS 外层写入长度。

**边界结论：** 外层长度定界的完整嵌套协议容器。NAS Codec 不应把 TS 24.539 结构内联成 NAS 字段规则。

### 2.11.11 PCO Protocol Unit Contents

- 每个 Protocol Configuration Option 先有两字节 protocol identifier，再有一字节 `length`，随后是 protocol-specific contents。
- `contents` 精确长度由同一 option 的 `length` 决定。
- Protocol identifier 选择 PPP LCP、PAP、CHAP、IPCP 等内部协议语义。
- Decode 必须先切出长度精确的 contents，再按 protocol identifier 分发；未知协议标识也必须保留其有界原始内容。
- Encode 必须先生成协议内容，再按实际长度写入一字节 length；长度不得超过字段可表示范围。
- PCO 外层列表还受整个 PCO IE value end 限制。

**边界结论：** 局部一字节长度定界，协议标识只决定内容语义，不决定字节消费范围。

## 2.12 第五批小结

- 第五批：11/78 完成 Schema 源合同追踪；累计 47/78。
- 其中 4 项是父级有界 remainder / 末尾字段：Relay Key Request CP-PRUK ID、Relay Key Response CP-PRUK ID、N3IWF FQDN、IPHC additional context container。
- 4 项由局部显式长度字段定界：TNAN SSID、Unknown Type 6 IE、AUN3 key content、PCO protocol contents。
- 1 项由父级 entry length 决定 presence，字段自身固定 3 octets：Slice Deregistration Inactivity Timer。
- 1 项由外层 IE length 定界，内部语义委托给 TS 24.539：Port Management Information Container。
- 1 项由外层 IE length 定界，内部语义委托给 TS 24.301：Access Technology Utilization Control。
- 本批再次说明：外部协议负责值语义，不自动拥有外层 NAS 字节边界。NAS 外层长度或局部长度字段仍是消费上限。
- 仍未执行 Codec Runtime 验证；TS 33.503、TS 23.003、IEEE 802.11、TS 24.301、TS 24.539、ROHC profile 等引用的版本/条款完整性尚需按风险分层核验。


## 2.13 第六批核验结果（第 48–58 项）

| Rule / 字段 | 所属结构 | 边界来源 | 初步结论 |
|---|---|---|---|
| `R-DELEGATED-UNKNOWN-EPCO-CONTAINER` | `UnknownAdditionalParameter.contents` | `AdditionalParameter.length`；长度宽度由 container identifier 和方向规则决定 | 父级局部长度定界；未知容器内容可在长度边界内保留 |
| `R-DELEGATED-EPS-PARAMETER-CONTENTS` | `EpsParameter.contents` | 同一 EPS parameter 的一字节 `length` | 局部长度定界；identifier 选择 TS 24.301 / TS 24.008 内容语义 |
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | `UnknownPacketFilterComponent.value` | 后续组件边界依赖 component type；未知 type 未必能确定长度 | **边界可能不可判定**；不能普遍承诺未知组件可无损继续解析或往返 |
| `R-DELEGATED-UNKNOWN-QOS-FLOW-PARAM` | `UnknownQosFlowParameter.value` | 同一 `QosFlowParameter.length` | 局部长度定界；未知参数仍可在其长度范围内保留 |
| `R-DELEGATED-FQDN` | `ServiceLevelAaServerAddress.fqdn` | `ServiceLevelAaParameter.length`，由 parameter type 选择宽度 | 局部参数长度定界；TS 23.003 定义 FQDN 语义 |
| `R-DELEGATED-SERVICE-LEVEL-AA-PAYLOAD` | `ServiceLevelAaPayload.payload` | parameter type 0x70 对应的两字节 length | 局部参数长度定界；上层 C2/UUAA payload 透明承载 |
| `R-DELEGATED-UNKNOWN-SERVICE-LEVEL-AA-PARAM` | `UnknownServiceLevelAaParameter.contents` | 外层 `ServiceLevelAaParameter` 的 type/length-width 规则 | 局部参数长度定界；未知类型的长度格式仍由嵌入参数 framing 控制 |
| `R-DELEGATED-URSP-CC-ID-VALUE` | `ConnectionCapabilityIdentifier.identifier` | 父级 report 的 count 字段；每个 identifier 固定 1 octet | Count 定界 + 固定宽度；TS 24.526 定义标识符值域 |
| `R-DELEGATED-NON-3GPP-DEVICE-ID` | `Non3gppDeviceInformation.non_3gpp_device_identifier` | 同一结构的 6-bit `length_of_non_3gpp_device_identifier`，并受 entry / IE end 限制 | 局部长度定界；TS 23.003 定义标识符语义 |
| `R-DELEGATED-SM-PDU-DN-REQUEST-CONTAINER` | `SmPduDnRequestContainer.value` | 外层 Type 4 TLV 的一字节长度 | 外层 IE 长度定界；RFC 7542 定义 NAI 语义 |
| `R-DELEGATED-SERVING_PLMN_RATE_CONTROL` | `ServingPlmnRateControl.value` | 外层 Type 4 TLV 长度；Schema 将 value 固定为 2 octets | 外层 IE 长度定界；内部语义委托 TS 24.301，但当前 Schema 的固定宽度与字段 notes 中“variable-length”表述不一致 |

### 2.13.1 Unknown ePCO Additional Parameter

- `AdditionalParameter` 包含 2-octet container identifier、长度字段和 container contents。
- 长度字段宽度不是固定值。Schema 通过 `R-EPCO-CONTAINER-LENGTH-WIDTH` 按 container identifier 和 MS-to-network 方向选择长度宽度。
- 未建模的 container identifier 选择 `UnknownAdditionalParameter`，其 contents 由父级 `AdditionalParameter.length` 限定。
- Decode 必须先按 identifier 确定长度字段宽度，再建立 contents 的精确切片。未知 container 的内部语义不需要由 NAS Codec 解释。
- Encode 若要保留未知 container，必须保留 identifier、长度宽度语义和原始 contents，并据此生成长度。
- 不能把“未知 container”理解成“没有长度”；未知只影响内部语义，不影响已定义的外层 framing。

**边界结论：** 父级局部长度定界。长度字段宽度依赖 identifier 与方向，是本项必须验证的 framing 规则。

### 2.13.2 EPS Parameter Contents

- Mapped EPS Bearer Contexts 中的 EPS parameter 由 identifier、一字节 length 和 contents 组成。
- identifier 选择 TS 24.301 或 TS 24.008 定义的参数内容结构。
- Schema 列出 01H、02H、03H、04H、05H 对应的规范条款；但 TS 24.301 Release 19 的精确版本尚未固定。
- Decode 必须按一字节 length 精确切出 contents，再根据 identifier 分发给对应参数解析器。
- 未知 identifier 也必须留在该 length 界限内。不得由某个参数解析器越过当前 parameter 读取下一个 parameter。
- Encode 必须由参数解析器生成内容，再写入实际长度；外层 Mapped EPS Bearer Contexts 仍提供更大的父级边界。

**边界结论：** 局部长度定界。EPS 参数语义可委托，但 parameter framing 仍由 NAS Schema 控制。

### 2.13.3 Unknown Packet Filter Component

- Packet Filter Component 以 component type octet 开始。
- 已知 component type 决定后续 value 的结构和宽度。组件之间没有一个统一的通用 length 字段。
- Schema 对未知 type 的说明已经指出：只有当该 type 的 value 长度可知时，才能安全地继续往返；否则 decoder 必须停止解释 packet filter contents。
- 因此不能把 `UnknownPacketFilterComponent.value` 视为天然具有边界的 remainder。
- Decode 遇到未知 type 时，必须先判断是否存在可信的长度定义。若无法确定下一个 component 的起点，应停止当前 packet-filter 内部解析，并将剩余部分作为不透明尾部处理（前提是上层 packet-filter / IE end 已建立）。
- 不得猜测未知 type 的 value 长度，也不得继续扫描字节来寻找下一个看似合法的 type。
- Encode 只有在原始边界被可靠保留、或该 type 的长度规则已知时，才能重建组件序列。仅有未知 type 与未定界 value 不足以证明字节级 round-trip。

**边界结论：** 这是本批最重要的边界风险。未知 component type 可能导致内部边界不可判定。通用 Codec 必须允许“在已知父级边界内停止子结构解释”，不能承诺对任意未知 component 都能继续解析。

### 2.13.4 Unknown QoS Flow Parameter

- QoS Flow Parameter 由 parameter identifier、一字节 length 和 value 组成。
- 未知 identifier 选择 `UnknownQosFlowParameter`。
- 与 Packet Filter Component 不同，此处每个 parameter 都有显式 length 字段。
- Decode 可在不理解 value 语义的情况下，精确保留 length 指定的字节。
- Encode 可使用保留的 value 重新生成 length。
- 整个 QoS Flow Description 和父级 Requested QoS Flow Descriptions IE 仍提供更外层的边界。

**边界结论：** 局部长度定界。未知参数可以安全保留，因为它的 framing 不依赖未知 identifier 推导。

### 2.13.5 Service-level-AA Server Address FQDN

- `ServiceLevelAaServerAddress` 由 address type 选择 IPv4、IPv6、IPv4v6 或 FQDN。
- FQDN 是该地址结构的一个分支，其内容语义委托 TS 23.003 V19.8.0 clause 19.4.2.1。
- 该地址结构作为 `ServiceLevelAaParameter` 的 value。参数长度字段是否存在、采用一字节还是两字节，由 parameter type 的 framing 规则决定。
- Server Address 对应 parameter type 0x20，当前 Schema 将其列入一字节长度形式。
- Decode 必须先按 parameter type 读取正确宽度的 length，再在该 value slice 内按 address type 选择分支。FQDN 解析器不得读取下一个 embedded parameter。
- Encode 必须生成所选地址分支，再按实际 value 长度生成参数长度。

**边界结论：** 局部参数长度定界。address type 选择内容结构，parameter length 决定可消费范围，两者不可混为一谈。

### 2.13.6 Service-level-AA Payload

- Service-level-AA Payload 是透明承载的上层认证/授权 payload。
- Schema 将其定义为 parameter type 0x70 对应的 `ServiceLevelAaPayload`。
- 当前 `ServiceLevelAaParameter` framing 规则规定 type 0x70 使用两字节 length。
- Decode 必须按两字节 length 切出 payload，并将其作为不透明数据交付上层；不得将后续 embedded parameter 并入 payload。
- Encode 必须先取得完整上层 payload，再生成两字节长度。
- 此处的“opaque by specification”意味着 NAS Codec 不负责解释 payload 语义，不意味着 payload 没有长度边界。

**边界结论：** 局部两字节长度定界。上层协议或应用拥有 payload 语义，NAS parameter framing 拥有字节范围。

### 2.13.7 Unknown Service-level-AA Parameter

- Service-level-AA Parameter 由 parameter type、条件长度字段和 oneof value 构成。
- 长度字段是否存在及其宽度由 parameter type 决定；当前 Schema 记录了 0x0A 无长度字段、10H/20H/30H/40H/50H 一字节、70H 两字节等情况。
- 未知 parameter type 选择 `UnknownServiceLevelAaParameter`，但未知类型本身并不会自动提供长度宽度。
- Decode 必须先依据协议定义的 type/length framing 规则确定长度字段是否存在及其宽度。只有 framing 可判定时，才能将未知 contents 作为有界值保留。
- 若出现规范未定义、长度格式也无法判定的 type，不能猜测长度并继续解析；应在外层 Service-level-AA container end 处停止内部解释。
- 对 0x0A 这种已知无长度字段的类型，应按其专用半字节/共享 octet 规则处理，不能套用未知长度参数的通用路径。

**边界结论：** 条件局部长度定界。未知内容可保留的前提是外层 type/length framing 可判定；未知语义不能替代 framing 证据。

### 2.13.8 URSP Connection Capability Identifier

- URSP Rule Enforcement Report 先给出 `number_of_connection_capability_identifiers`。
- 后续 identifier 列表中的每个标识符固定占 1 octet。
- identifier 的值域由 TS 24.526 table 5.2.1 定义；TS 24.501 的 count 字段决定列表元素个数。
- Decode 必须读取 count 个、每个 1 octet 的 identifier，并验证没有越过当前 report / IE end。
- Encode 必须根据列表元素个数生成 count。
- Schema notes 提到 count 至少为 1，值为 0 时接收方忽略；这属于协议语义/接收行为，不能错误地解释成“列表无边界”。

**边界结论：** Count 定界 + 固定宽度。外部规范拥有 identifier 值域，不拥有列表长度。

### 2.13.9 Non-3GPP Device Identifier

- Non-3GPP Device Information 首先包含 entry length，随后包含一个 6-bit `length_of_non_3gpp_device_identifier`。
- 标识符内容长度由该 6-bit 字段给出；字段的 spare bits 必须按 Schema 固定规则处理。
- 标识符格式由 TS 23.003 V19.8.0 clause 28.22 定义。
- Decode 必须同时检查内部 identifier length 与整个 entry / IE end，确保内部长度没有越界或留下不符合结构的字节。
- Encode 必须根据标识符实际长度生成 6-bit length，并同步生成外层 entry length。
- 外部规范定义标识符语义，不决定 NAS 后续 connection information 的起始位置；该位置由内部长度字段和父级布局共同决定。

**边界结论：** 局部长度定界，并受父级 entry / IE end 约束。

### 2.13.10 SM PDU DN Request Container

- SM PDU DN Request Container 是 Type 4 TLV IE。
- 外层 IE 使用一字节长度，Schema 的 value 范围为 1..253 octets。
- 内容是 DN-specific identity，采用 IETF RFC 7542 定义的 NAI 格式。
- Decode 必须先按 NAS TLV length 切出 value，再在该切片内执行 NAI / UTF-8 语义检查。
- Encode 必须先生成 NAI 内容，再计算一字节 NAS IE length。
- RFC 7542 的内容语义不得读取或消费下一个 NAS IE。

**边界结论：** 外层 IE 长度定界。NAS framing 和 NAI 内容语义应保持分层。

### 2.13.11 Serving PLMN Rate Control

- Serving PLMN Rate Control 的内容语义委托给 TS 24.301 clause 9.9.4.28。
- 当前 Schema 的 IE 定义明确给出 value_min_octets=2、value_max_octets=2；消息出现项也使用 Type 4 TLV 的一字节长度。
- 但字段 `value` 的 notes 写着“variable-length octet string value part”。这与 IE 元数据的固定 2-octet 约束不一致。
- Decode 当前应以已声明的 2-octet value contract 和外层 TLV end 为边界依据；但在完成 TS 24.301 对应版本及条文核对前，不应把该固定长度结论提升为已确认的协议裁决。
- Encode 必须遵循最终核实后的长度合同，不能仅根据“variable-length”备注任意生成长度。
- TS 24.301 的版本引用目前仍是非特定 Release 19 引用，精确版本尚未固定。

**边界结论：** 外层 IE 长度定界。当前 Schema 存在固定长度元数据与 variable-length notes 的内部矛盾，必须列为待核对项。

## 2.14 第六批小结

- 第六批：11/78 完成 Schema 源合同追踪；累计 58/78，剩余 20 项。
- 7 项可由局部长度字段定界：Unknown ePCO container、EPS parameter contents、Unknown QoS Flow Parameter、FQDN、Service-level-AA Payload、Unknown Service-level-AA Parameter（需先判定长度格式）、Non-3GPP Device Identifier。
- 1 项由 count + 固定宽度定界：URSP Connection Capability Identifier。
- 1 项由外层 Type 4 TLV 长度定界：SM PDU DN Request Container。
- 1 项由外层 Type 4 TLV 定界，但 Schema 固定长度与 notes 冲突：Serving PLMN Rate Control。
- 1 项存在真正的子结构边界不确定性：Unknown Packet Filter Component。未知 type 不一定能推导 value 长度；Codec 必须支持停止子结构解析，而不是猜测边界。
- 本批把“未知值可保留”拆成两个不同命题：**未知语义但 framing 已知**时，可以有界保留；**framing 本身未知**时，不能声称可以继续解析或字节级往返。
- 尚未执行 Codec Runtime 验证；TS 24.301、TS 24.526、RFC 7542 等外部语义引用的版本/条款完整性仍需核验。


## 2.15 第七批核验结果（第 59–69 项）

| Rule / 字段 | 所属结构 | 边界来源 | 初步结论 |
|---|---|---|---|
| `R-DELEGATED-ATSSS-CONTAINER` | `AtsssContainer.value` | 外层 Type 6 TLV-E 两字节长度 | 外层 IE 长度定界；TS 24.193 定义容器内部语义 |
| `R-DELEGATED-REMOTE-UE-HPLMN-ID` | `RemoteUeContext.hplmn_id` | Remote UE Context entry length；字段固定 3 octets | 父级 entry 定界 + 固定宽度；PLMN ID 内容从第二 octet 开始 |
| `R-DELEGATED-REMOTE-UE-ID-NAI` | `RemoteUeIdNai.nai` | 同一 context 的 `length_of_remote_ue_id` | 局部长度定界；TS 23.003 定义 NAI 语义 |
| `R-DELEGATED-REMOTE-UE-ID-MOBILE-IDENTITY` | `RemoteUeIdMobileIdentity.mobile_identity` | 同一 `length_of_remote_ue_id` | 局部长度定界；复用 TS 24.501 5GS Mobile Identity value-part 结构 |
| `R-DELEGATED-MBS-START-TIME` | `ReceivedMbsInformation.mbs_start_time` | presence flag 决定出现；固定 6 octets | 条件出现 + 固定宽度；TS 24.008 定义时间值语义 |
| `R-DELEGATED-MBS-BACK-OFF-TIMER` | `ReceivedMbsInformation.mbs_backoff_timer` | presence flag 决定出现；固定 1 octet | 条件出现 + 固定宽度；TS 24.008 定义 timer 值语义 |
| `R-DELEGATED-MBS-TAI-LIST` | `MbsTaiList.tai_list_contents` | 同一结构的一字节 `length_of_mbs_tai_list_contents` | 局部长度定界；内部 TAI list 语义由 TS 24.501 9.11.3.9 定义 |
| `R-DELEGATED-ECS-FQDN` | `EcsFqdnAddress.fqdn_value` | 同一结构的一字节 `length_of_fqdn_value` | 局部长度定界；TS 23.003 定义 FQDN 编码 |
| `R-DELEGATED-ECS-UPPER-LAYER-INFORMATION` | `EcsUnspecifiedAddressInformation.upper_layer_information` | 外层 ECS IE end；该分支消费剩余 value octets | 父级剩余区间定界；必须是终止分支，不得再从同一 value 解析后续 sibling |
| `R-DELEGATED-ECS-GEOGRAPHICAL-SERVICE-AREA` | `EcsGeographicalValidityContents.geographical_service_area` | 同一结构的两字节 `length_of_spatial_validity_condition_contents` | 局部长度定界；TS 23.032 定义地理描述语义 |
| `R-DELEGATED-N3QAI-TS24502-PARAMETER-CONTENTS` | `N3qaiDelegatedParameterContents.parameter_contents` | 同一 `N3qaiParameter` 的一字节 length | 局部长度定界；identifier 选择 TS 24.502 内容格式 |

### 2.15.1 ATSSS Container

- ATSSS Container 在 TS 24.501 中是 Type 6 IE。
- 消息出现项明确使用两字节长度字段，value 范围为 0..65535 octets。
- 容器内容由 TS 24.193 定义，但 TS 24.501 的引用没有给出 TS 24.193 的具体条款；Release 19 的精确版本也未固定。
- Decode 必须先按外层 TLV-E length 建立 value slice，再将该 slice 交给 ATSSS 上层解析器。
- 上层解析器不得读取下一个 NAS IE。若上层语法无法识别，也仍可在外层边界内保留原始 value。
- Encode 必须先生成完整 ATSSS value，再写入两字节 NAS length。

**边界结论：** 外层 IE 长度定界。TS 24.193 拥有内部语义，不拥有 NAS IE 的消费范围。

### 2.15.2 Remote UE HPLMN ID

- Remote UE Context 位于 Remote UE Context List 中。
- List 先给出 context count；每个 context 再以一字节 entry length 定界。
- HPLMN ID 仅在 Remote UE ID type 为 PRUK ID 且 format 为 64-bit string 时出现。
- Schema 规定该字段固定 3 octets，并按 PLMN ID information element 的 value part 编码，从第二 octet 开始。
- Decode 必须同时满足条件 presence、3-octet 固定宽度和当前 Remote UE Context entry end。
- Encode 必须在满足条件时写入恰好 3 octets。不能将它当成独立 NAS IE，也不能越过当前 context。

**边界结论：** 父级 entry 定界 + 固定宽度。TS 24.554 定义 PLMN ID 表示语义；外层 context length 决定其可消费范围。TS 24.554 版本仍待固定。

### 2.15.3 Remote UE ID NAI

- Remote UE Context 中的 Remote UE ID 前有 `length_of_remote_ue_id`。
- Remote UE ID type 选择 NAI、64-bit string 或 5GS Mobile Identity 分支。
- NAI 分支由 TS 23.003 定义格式；TS 24.501 的引用未固定 TS 23.003 版本。
- Decode 必须先按 `length_of_remote_ue_id` 精确切片，再执行 NAI / UTF-8 语义解析。
- Encode 必须先生成 NAI 内容，再计算 Remote UE ID length。
- NAI 解析器不得读取后续 protocol/address information 或可选 HPLMN ID。

**边界结论：** 局部长度定界。外部规范定义 NAI 语义，不定义 Remote UE Context 后续字段的偏移。

### 2.15.4 Remote UE ID Mobile Identity

- Mobile Identity 分支同样位于 `length_of_remote_ue_id` 的范围内。
- Schema 将其定义为 TS 24.501 clause 9.11.3.4 的 5GS Mobile Identity value part，按 IMEI / IMEISV 类型从第四 octet 开始。
- 这里委托的是已在 NAS Schema 中定义的另一种 NAS value-part 结构，不是任意 opaque 字节。
- Decode 应复用 5GS Mobile Identity 对应的解析语义，但输入必须限制在 Remote UE ID length slice 内。
- Encode 应复用对应 value-part 编码规则，并验证生成长度与 `length_of_remote_ue_id` 一致。
- IMEI / IMEISV 的内部结构验证与 Remote UE Context 的外层 entry length 是两个不同层级的合同。

**边界结论：** 局部长度定界 + 结构复用。此项应优先考虑 Schema 类型复用，而不是把已知 NAS 结构降级为 opaque bytes。

### 2.15.5 MBS Start Time

- Received MBS Information 通过 MTI 指示是否包含 MBS start time。
- 当该标志指示包含时，字段固定为 6 octets。
- Schema 将其委托给 TS 24.008 clause 10.5.3.9 的 octets 2..7。
- 该字段没有独立长度字段；其边界来自 presence 条件和固定宽度。
- Decode 必须先判断 MTI，再消费恰好 6 octets，并检查不超过父级 IE end。
- Encode 必须按 TS 24.008 的时间编码生成 6 octets。不得把后续 timer 或 security container 字节并入 start time。

**边界结论：** 条件出现 + 固定宽度。外部规范拥有时间值语义，NAS Schema 的条件和固定宽度决定 framing。

### 2.15.6 MBS Back-off Timer

- Received MBS Information 通过 MTI 指示是否包含 MBS back-off timer。
- 出现时固定为 1 octet，采用 TS 24.008 clause 10.5.7.4a 描述的 octet 3 编码。
- 它与 MBS Start Time 共用 timer presence 规则，但两者各自的宽度不同。
- Decode 必须按对应 presence flag 消费恰好 1 octet，并受父级 IE end 限制。
- Encode 必须按 TS 24.008 timer 编码生成 1 octet。
- 不应因为外部 timer 规范具有多个 timer 类型，就把此处字段建模成任意长度。

**边界结论：** 条件出现 + 固定宽度。此项无需独立 length 字段。

### 2.15.7 MBS TAI List

- MBS TAI List 按 TS 24.501 clause 9.11.3.9 的 5GS Tracking Area Identity List value-part 编码。
- 其内部先有一字节 contents length，随后是对应数量的 contents octets。
- contents 可包含一个或多个 partial tracking area identity lists。
- Decode 必须先读取一字节 length，再在该 slice 内解析 TAI list。解析器不得越过该 slice。
- Encode 必须先编码 TAI list contents，再生成一字节 length。
- 该结构嵌在 Received MBS Information 中；外层 IE end 仍是最终上限。

**边界结论：** 局部长度定界。内部语义复用 NAS 已定义的 TAI list 结构；不能只把它当作外部 opaque payload。

### 2.15.8 ECS FQDN

- ECS FQDN address 包含一字节 FQDN length，后接 FQDN value。
- FQDN 编码语义委托给 TS 23.003 clause 19.4.2。
- Decode 必须按 `length_of_fqdn_value` 精确切片，再解析 FQDN label encoding。
- Encode 必须按 TS 23.003 生成 FQDN value，再计算一字节 length。
- 外层 ECS IE end 仍需检查，防止内部 length 越界。

**边界结论：** 局部长度定界。TS 23.003 只拥有 FQDN value 语义。

### 2.15.9 ECS Unspecified Address Information

- 当 ECS address type 为 unspecified 时，TS 24.501 table 9.11.4.34.1 要求将该地址 IE 的剩余字段交给上层。
- Schema 将剩余 octets 放入 `upper_layer_information`，没有再定义内部 length。
- 因此其边界不是字段自身长度，而是当前 ECS address / 外层 IE 的结束位置。
- Decode 必须把当前分支之后的全部剩余 value octets 作为一个 opaque slice 交给上层。
- 该分支必须是当前 ECS address value 的终止分支。若同一父级布局还需要解析 sibling 字段，则不能直接使用 consume-rest 语义，必须先证明协议给出了额外边界。
- Encode 必须原样写回该 opaque slice，不能自行添加内部长度或尝试拆分。

**边界结论：** 父级剩余区间定界（consume-rest）。这是合法的委托模式，但必须在 Schema / Runtime 中明确标记为终止消费，防止 sibling 越界或吞并。

### 2.15.10 ECS Geographical Service Area

- Geographical validity contents 由两字节长度和后续 geographical service area 构成。
- 地理描述格式委托给 TS 23.032；当前引用没有固定该规范版本。
- Decode 必须按两字节 length 切片，再在切片内解析地理描述。
- Encode 必须先生成地理描述内容，再计算两字节 length。
- TS 23.032 的解析器不得越过该 slice；外层 ECS IE end 仍是最终上限。

**边界结论：** 局部长度定界。外部规范定义地理描述语义，NAS 内部 length 控制消费边界。

### 2.15.11 N3QAI Delegated Parameter Contents

- N3QAI Parameter 由 identifier、一字节 length 和 contents 构成。
- 对 07H..0DH 等已知参数，identifier 选择 TS 24.502 table 9.3.1.1-2 对应的内容格式。
- 未知 identifier 仍由同一个一字节 length 定界；Schema 另有 UnknownN3qaiParameterContents 分支。
- Decode 必须先按一字节 length 切片，再根据 identifier 选择 TS 24.502 解析器。未知参数可以在该切片内保留。
- Encode 必须根据实际 parameter contents 生成 length。
- 当前 TS 24.502 版本未固定。不同 identifier 的具体语义和取值约束仍需按条款核验，但不改变 NAS parameter framing 的边界所有权。

**边界结论：** 局部长度定界。TS 24.502 拥有特定参数内容语义，NAS parameter length 拥有字节范围。

## 2.16 第七批小结

- 第七批：11/78 完成 Schema 源合同追踪；累计 69/78，剩余 9 项。
- 6 项由显式局部长度定界：Remote UE ID NAI、Remote UE ID Mobile Identity、MBS TAI List、ECS FQDN、ECS Geographical Service Area、N3QAI parameter contents。
- 1 项由外层 Type 6 TLV-E 长度定界：ATSSS Container。
- 1 项由父级 Remote UE Context entry length + 固定 3 octets 定界：HPLMN ID。
- 2 项由条件 presence + 固定宽度定界：MBS Start Time（6 octets）和 MBS Back-off Timer（1 octet）。
- 1 项由父级 ECS IE 的剩余区间定界：ECS Unspecified Address Information。它必须是终止分支，属于 consume-rest，不得继续解释同一 value 中的后续 sibling。
- 本批新增一项重要通用语义：**ConsumeRest / ParentRemainder**。它与显式 Length、Count、FixedWidth 不同，必须显式表达“当前分支消费父级剩余区间”，并由静态布局检查保证该分支之后没有待解析 sibling。
- 结构复用方面，Remote UE ID Mobile Identity 和 MBS TAI List 都引用 NAS 已有结构，不应仅因登记为 delegated 就降级成 opaque bytes。
- GPRS Timer 1/2/3 的字段 notes 均写作 “variable-length”，但各自 IE 元数据均为固定 1 octet；这与 Serving PLMN Rate Control 的类似矛盾一起列入 Schema 文本一致性问题。Time Duration 的 value bounds 目前缺失，需检查所有使用位置的 framing 是否均由父级 IE 明确提供。
- 外部规范版本仍待核验：TS 24.193、TS 24.554、TS 23.003、TS 24.008、TS 23.032、TS 24.502，以及 TS 24.301 的非特定 Release 19 引用。
- 本批仍未执行 Codec Runtime 验证。



## 2.17 第八批核验结果（第 70–78 项，最后一批）

| Rule / 字段 | 所属结构 | NAS 边界来源 | 初步结论 |
|---|---|---|---|
| `R-DELEGATED-ADDITIONAL-INFORMATION` | `AdditionalInformation.value` | Type 4 IE 一字节长度 | 外层长度定界；内容依赖 LCS application，TS 24.501 未引用具体外部编码规范 |
| `R-DELEGATED-DNN` | `Dnn.value` | Type 4 IE 一字节长度 | 外层长度定界；内部 APN label 编码由 TS 23.003 §9.1 定义 |
| `R-DELEGATED-EAP-MESSAGE` | `EapMessage.value` | Type 6 IE 两字节长度 | 外层长度定界；EAP 自身还有两字节 Packet Length，需独立核对 |
| `R-DELEGATED-GPRS_TIMER` | `GprsTimer.value` | IE value 固定 1 octet；Type 3 无长度字段，Type 4 occurrence 有一字节 IE length | 固定宽度；TS 24.008 定义单字节 timer 编码 |
| `R-DELEGATED-GPRS_TIMER2` | `GprsTimer2.value` | IE value 固定 1 octet | 固定宽度；TS 24.008 定义单字节 timer 编码 |
| `R-DELEGATED-GPRS_TIMER3` | `GprsTimer3.value` | IE value 固定 1 octet | 固定宽度；TS 24.008 定义单字节 timer 编码 |
| `R-DELEGATED-TIME_DURATION` | `TimeDuration.value` | 当前 NAS 5GMM / 5GSM 消息文件未发现实际 occurrence；IE 自身没有声明 value bounds | 边界尚不能由当前 occurrence 证据闭合；不得仅凭 delegated 标记推断可安全消费任意长度 |
| `R-DELEGATED-UNAVAILABILITY_INFORMATION` | `UnavailabilityInformation.value` | Type 4 IE 一字节长度；value 1..7 octets | 外层长度定界；内部语义委托 TS 24.301 §9.9.3.69 |
| `R-DELEGATED-UNAVAILABILITY_CONFIGURATION` | `UnavailabilityConfiguration.value` | Type 4 IE 一字节长度；value 1..4 octets | 外层长度定界；内部语义委托 TS 24.301 §9.9.3.70 |

### 2.17.1 Additional Information

- TS 24.501 §9.11.2.1 定义 Additional Information 为 Type 4 IE。
- Schema 的 IE 元数据规定 value 长度为 1..255 octets。
- 其编码依赖 LCS application。TS 24.501 此处没有引用具体外部编码规范或子条款。
- Decode 必须先按 Type 4 length 建立 value slice，再将该 slice 交给 LCS application 消费者。
- 通用 Codec 负责 IE framing 和字节保真，不应臆造 application 内部结构。
- Encode 必须在 application value 已生成后计算一字节长度，并检查 1..255 范围。

**边界结论：** 外层 Type 4 长度定界。内部语义由 LCS application 拥有；当前规范引用不足以建立通用内部解析合同。

### 2.17.2 DNN

- TS 24.501 §9.11.2.1B 定义 DNN 为 Type 4 IE，value 长度为 1..100 octets。
- DNN 的 APN 结构由 TS 23.003 V19.8.0 §9.1 定义。
- NAS Type 4 length 决定整个 DNN value 的消费范围；APN label 内部长度字节属于 APN 编码本身，不替代 NAS IE length。
- Decode 必须先切出 NAS DNN value，再在该 slice 内解释 APN label 编码。
- Encode 必须先生成 APN value，再计算 NAS 一字节 IE length。
- APN 解析器不得越过 DNN slice。

**边界结论：** 外层 Type 4 长度定界 + 内部 APN 结构解析。DNN 不是任意 opaque bytes；但 NAS framing 与 APN label 语义必须分层。

### 2.17.3 EAP Message

- TS 24.501 §9.11.2.2 将 EAP Message 定义为 Type 6 IE，NAS 使用两字节长度。
- RFC 3748 §4 规定 EAP packet 自身包含 Code、Identifier、两字节 Length 和 Data。EAP Length 计入 EAP packet 自身的全部 octets。
- 因此存在两个不同层级的长度合同：
  1. NAS TLV-E length：界定 EAP value 在 NAS 消息中的范围。
  2. EAP packet Length：界定 EAP packet 自身的长度。
- Decode 必须先按 NAS length 切片。EAP 消费者只能读取该 slice，并单独检查 EAP 内部 Length 不大于实际可用 octets；不能使用 EAP Length 替代 NAS IE length。
- RFC 3748 允许 EAP Length 范围以外的链路层 padding 被忽略，但 NAS IE 的剩余 octets 不能未经协议依据就直接等同于链路层 padding。此处必须以 NAS value slice 和具体承载规则为准。
- Schema 当前保留 EAP occurrence 的长度差异：一般 TLV-E occurrence 为 4..1500；Relay Authentication Request 的 LV-E 表格行对应 5..1501。共享 `EapMessage` 元数据记录了 occurrence union 4..1501，并保留待裁决冲突。此次边界审计不重新裁决该冲突，也不把 1501 当作所有 EAP occurrence 的统一上限。

**边界结论：** NAS 外层长度定界 + EAP 内部长度一致性检查。两层长度不可合并或互相替代。

### 2.17.4 GPRS Timer / GPRS Timer 2 / GPRS Timer 3

- TS 24.501 §9.11.2.3、§9.11.2.4、§9.11.2.5 分别引用 TS 24.008 的 GPRS Timer、GPRS Timer 2、GPRS Timer 3 编码。
- 三种 timer 的 value 均为一个 octet。NAS Schema 的 IE 元数据均明确规定 `value_min_octets=1`、`value_max_octets=1`。
- 实际 occurrence 也与此一致：
  - Type 3 TV occurrence 不另带长度字段，IE value 固定一个 octet。
  - Type 4 TLV occurrence 的 IE length 为一个 octet，value 长度仍固定为一个 octet。
- 三个公共结构中字段 notes 写成 “variable-length octet string value part”，与其固定一字节合同矛盾。
- 这属于 Schema 文本一致性缺陷，不是 wire boundary 不确定。不得把字段 notes 的 “variable-length” 当作 Runtime 长度依据。
- 通用 Codec 应按 NAS occurrence framing 取得一个 octet；timer 的位域/计时单位语义由对应 TS 24.008 定义。

**边界结论：** 固定 1 octet。建议后续修正三处误导性 notes；本轮不直接改 Schema。

### 2.17.5 Time Duration

- TS 24.501 §9.11.2.19 引用 TS 24.301 §9.9.3.68。
- 当前 `TimeDuration` IE 定义没有 `value_min_octets` 或 `value_max_octets`。
- 对当前仓库的 `nas_5gmm.proto` 和 `nas_5gsm.proto` 逐项检索，没有发现 `TimeDuration` 的实际消息 occurrence。
- 因而现有材料只证明了该 IE 类型定义和外部语义引用，不能证明其具体 NAS 使用位置、IE format、长度来源或 value 长度范围。
- 不得仅凭外部规范引用或 delegated 标记，推断 Runtime 可以在任意父级范围内消费剩余字节。
- 在找到真实 occurrence 并核对其 IE format / length source 前，应将此项保持为 **使用位置未闭合（NOT ESTABLISHED）**，而不是宣称边界已通过。
- 后续如新增 occurrence，必须由该 occurrence 的 NAS framing 明确提供长度；若为固定长度，也必须在 NAS occurrence 或被引用规范中找到可追溯依据。

**边界结论：** 当前 Schema occurrence 证据不足。此项是 78 项中唯一不能仅凭已检索到的消息 occurrence 完成边界闭合的项目；需要补齐使用位置证据后才能升级结论。

### 2.17.6 Unavailability Information

- TS 24.501 §9.11.2.20 定义为 Type 4 IE。
- Schema 的 IE 元数据规定 value 长度为 1..7 octets。
- 内部值语义引用 TS 24.301 §9.9.3.69；TS 24.501 的引用使用非特定 Release 19 参考，具体 TS 24.301 版本尚未固定。
- Decode 必须按 NAS Type 4 length 建立有界 slice，再由对应语义消费者解析。
- 外部语义解析不得越过当前 IE value slice。
- Encode 必须先生成 value，再检查 1..7 octets 并写入 NAS IE length。

**边界结论：** 外层 Type 4 长度定界。NAS framing 已明确；TS 24.301 版本和内部语义仍需单独核验。

### 2.17.7 Unavailability Configuration

- TS 24.501 §9.11.2.21 定义为 Type 4 IE。
- Schema 的 IE 元数据规定 value 长度为 1..4 octets。
- 内部值语义引用 TS 24.301 §9.9.3.70；具体 TS 24.301 版本尚未固定。
- Decode 必须按 NAS Type 4 length 建立有界 slice，再由对应语义消费者解析。
- 外部语义解析不得越过当前 IE value slice。
- Encode 必须先生成 value，再检查 1..4 octets 并写入 NAS IE length。

**边界结论：** 外层 Type 4 长度定界。NAS framing 已明确；TS 24.301 版本和内部语义仍需单独核验。

## 2.18 全量 78 项边界审计总结

第八批完成最后 9 项的源合同追踪。累计 78/78 已逐项检查 Schema 字段定义、所属消息结构及可见的父级边界来源。但“78/78 完成”仅代表完成本次 Schema 源合同盘点，不等于 78 项外部协议语义全部验证通过，也不等于 Codec Runtime 已验证。

### 2.18.1 边界类别归纳

本次 78 项不应被理解为 78 种 Codec 功能。按边界所有权归纳，实际落在以下通用类别：

1. **FixedWidth**：字段宽度由协议或 Schema 明确固定。包括单字节 GPRS Timer、MBS 时间字段、固定宽度 HPLMN ID 等。
2. **LengthDelimited**：由当前字段或其父级长度字段限定。包括 NAS TLV/TLV-E、嵌套长度、EAP/DNN 等。
3. **CountDelimited**：由元素数量和元素布局共同限定。数量本身不能替代每个元素的长度合同。
4. **ParentRemainder / ConsumeRest**：消费当前父级剩余区间。必须证明该字段是终止分支，不能再解析后续 sibling。
5. **ConditionalFixedWidth**：先由条件决定字段是否存在，再由固定宽度决定消费长度。
6. **DiscriminatorSelected**：由 discriminator 选择不同子结构。每个分支仍必须有独立且可证明的长度/终止条件。
7. **UnknownButBounded**：语义未知但父级或局部长度已知。可在有界 slice 内保留；是否交给上层丢弃由协议语义层决定。
8. **UnknownBoundary / NotEstablished**：无法从当前 Schema 或规范证据确定消费范围。必须停止当前子结构解释，不得猜测长度或吞并后续字段。

这些类别可组合。例如，一个 discriminator-selected 分支可以同时是 length-delimited；一个 conditional 字段也可以是 fixed-width。它们不是互斥的 IE 格式枚举。

### 2.18.2 通用 Codec 必须保证的合同

- 每个解析器只可消费调用方授予的 bounded slice。
- 子结构解析成功时，必须明确报告实际消费长度；父级决定是否要求完整消费。
- 内部 length/count 必须在读取和分配前检查边界、整数溢出及最大值。
- Count 与 Element Layout 必须组合使用，不能只凭 count 推断变长元素的边界。
- Discriminator 只负责选择结构，不自动提供长度。
- ConsumeRest 必须作为终止布局操作，并由静态检查禁止其后出现待解析 sibling。
- 未知语义但边界已知时，允许在有界范围内保留原始字节。
- 未知边界时必须 fail-closed，不能猜测、扫描下一个看似合法的 IEI 或声称字节级 round-trip。
- Decode 和 Encode 必须分别检查各自合同。Decode 能读出数据不自动证明 Encode 正确；往返相等也不能代替协议字段语义核对。
- 外部协议解析器不得取得超出 NAS 已建立 slice 的访问权限。

### 2.18.3 NAS Schema 必须提供的合同

- IE occurrence 的格式、IEI、长度指示器和 value bounds。
- 局部 length/count 字段与被限定内容之间的显式关联。
- 固定宽度、条件 presence、discriminator 和布局顺序。
- 父级边界及子结构的消费范围。
- Unknown / reserved / spare / ignore / discard 等语义与 wire framing 的分离。
- 外部规范名称、版本、条款及尚未固定的引用状态。
- 对无法确定的边界明确标记 NOT ESTABLISHED，而不是用 `bytes` 掩盖缺失合同。

### 2.18.4 仍未闭合的事项

1. **Time Duration occurrence 缺失**：当前 5GMM / 5GSM 消息文件未找到使用位置，且 IE 定义无 value bounds。需确认是否属于未使用定义、遗漏 occurrence 或其他 Schema 文件中的使用。
2. **外部规范版本/条款核验**：TS 24.301 的非特定 Release 19 引用，以及 TS 24.193、TS 24.554、TS 23.003、TS 24.008、TS 23.032、TS 24.502 等引用，仍需按各自协议语义范围固定版本并核验。
3. **Schema 文本一致性**：GPRS Timer 1/2/3 的 variable-length notes 与固定一字节元数据矛盾；Serving PLMN Rate Control 也有相似问题。
4. **已知 NAS 结构复用**：Remote UE ID Mobile Identity、MBS TAI List 等已知结构应核对能否直接引用已有 NAS 类型，避免不必要的 opaque bytes。
5. **EAP 双层长度**：NAS IE length 与 RFC 3748 EAP packet length 必须由不同层处理；现有 EAP occurrence 4..1500 / 5..1501 差异仍待 owner 裁决。
6. **Unknown Packet Filter Component**：未知 component type 不一定有可推导长度。不得把“父级有界”误写成“子组件可继续解析”；当前 fail-closed 结论保留。
7. **Runtime 能力尚未验证**：本次没有执行 Rust Codec Decode/Encode、边界越界测试、ConsumeRest 静态布局检查或原始语料回归。

### 2.18.5 最终审计裁决

**Schema source-contract inventory：78/78 reviewed。**

**Generic Codec boundary design：可以进入独立的设计收敛阶段，但不代表当前实现已经满足全部合同。**

**Implementation gate：NOT PASSED。** 在完成 Time Duration 使用位置核查、外部规范引用核验、Schema 不一致项裁决，并建立各类边界的正反向 Runtime 测试之前，不得宣称通用 Codec 的 delegated handling 已完整实现。

本次仅完成审计文档。未修改 NAS Schema、Registry、Rust Runtime 或 Lean 模型；未执行 Codec Runtime 验证；未合并到 `main`。

