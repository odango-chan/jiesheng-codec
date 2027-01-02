# NAS · Protobuf Editions 2023 · F 版完整预览

这里是 [#68](https://github.com/odango-chan/jiesheng-codec/pull/68) 的独立评审稿。五份源文件可在同一目录直接编译，覆盖当前 NAS 样例的 **58 条消息、178 个 IE、252 个辅助类型**。下方按 TS 24.501 章节列出定义。点击类型名即可定位到原文。

| 阅读入口 | 内容 |
|---|---|
| [nas.proto](nas.proto) | 38 条 5GMM 消息和 20 条 5GSM 消息，含消息头、必选与可选 IE |
| [nas_ies.proto](nas_ies.proto) | IE 值部、嵌套列表、选择臂和约束定义 |
| [nas_types.proto](nas_types.proto) | 位宽、定长字节、长度、计数和判别字段 |
| [nas_numbers.proto](nas_numbers.proto) | 按位宽组织的协议枚举 |
| [nas_options.proto](nas_options.proto) | M、C、O、V、TV、LV、TLV、IE 和消息元数据 |

## 建议先读这几处

| 关注点 | 按顺序打开 |
|---|---|
| 一条短消息 | [AuthenticationRequest](nas.proto#L10-L33) → [Abba](nas_ies.proto#L555-L564) → [EapMessage](nas_ies.proto#L44-L53) |
| 同一列表在不同位置如何使用 | [RegistrationRequest](nas.proto#L121-L206) → [RegistrationAccept](nas.proto#L208-L330) → [ConfigurationUpdateCommand](nas.proto#L723-L816) |
| 为什么不用写 72 | [Nssai](nas_ies.proto#L1037-L1045) → [SnssaiValue](nas_ies.proto#L1047-L1050) → [Snssai](nas_ies.proto#L117-L135) |
| 嵌套选择与多载荷 | [PayloadContainer](nas_ies.proto#L1136-L1154) → [PayloadContainerMultiplePayloads](nas_ies.proto#L1167-L1170) → [PayloadContainerEntry](nas_ies.proto#L1172-L1178) |
| 逐项 L 与嵌入值部 | [OperatorDefinedSnssaiValue](nas_ies.proto#L1130-L1134) · [UeParametersUpdateDataSet](nas_ies.proto#L1761-L1772) |
| 复杂列表 | [RequestedQosRules](nas_ies.proto#L2910-L2919) → [QosRule](nas_ies.proto#L2921-L2943) · [RemoteUeContextList](nas_ies.proto#L3736-L3746) → [RemoteUeContext](nas_ies.proto#L3748-L3757) |
| 原生 PB 选项定义 | [Occurrence](nas_options.proto#L65-L81) · [ElementSet](nas_options.proto#L99-L102) · [SequenceOf](nas_options.proto#L63-L63) · [Constraint](nas_ies.proto#L4228-L4251) |

**阅读约定**　`repeated` 表达 SEQUENCE OF，`oneof` 表达 CHOICE。SIZE 按所约束的对象计量。NSSAI 在列表上声明 1..16 项，Requested 和 Allowed 收紧到 8 项。单项 L 占 1 字节，单项 V 最长 8 字节，整表 V 的 72 字节上限可推导。线上真实的 L 仍须读写。长度上限本身不决定接收端如何处理第九项。

**范围**　沿用 [F 版推导试验](https://github.com/odango-chan/jiesheng-codec/blob/ce689fde426775ef748035a229d11985c86d2e48/examples/NAS-Protobuf/extent-review.md) 的字段及选项，调整换行和缩进。没有将后续协议裁决预先写入文件。EAP 公共上限、Relay Key Request 的 LV 与 Type 6 差异见[长度评审](https://github.com/odango-chan/jiesheng-codec/blob/ce689fde426775ef748035a229d11985c86d2e48/examples/NAS-Protobuf/bounds-review.md)。跨列表计数、过程状态和所有异常接收路径仍未完整验证。只编译本目录的五个文件，避免与同包名的正式稿重复加载。

## 独立编译

使用 protoc 37.1，在本目录执行。标准 include 路径应含 `google/protobuf/descriptor.proto`。

```sh
mkdir -p generated
protoc -I. -I"$(dirname "$(command -v protoc)")/../include" \
  --include_imports --descriptor_set_out=generated/nas.pb \
  --python_out=generated --pyi_out=generated *.proto
```

Actions 将本目录与原始 F 试验分别编译，比较包含导入的完整 FileDescriptorSet。生成的 Python 类承载结构和选项，NAS 编解码还依赖解释这些选项的实现。

## 8.2 · 5GMM · 38 条消息

| 条款 | 消息 | 方向 | 字段数 |
|---|---|---|---:|
| 8.2.1 | [AuthenticationRequest](nas.proto#L10-L33) | 网络 → UE | 10 |
| 8.2.2 | [AuthenticationResponse](nas.proto#L35-L54) | UE → 网络 | 6 |
| 8.2.3 | [AuthenticationResult](nas.proto#L56-L78) | 网络 → UE | 9 |
| 8.2.4 | [AuthenticationFailure](nas.proto#L80-L99) | UE → 网络 | 6 |
| 8.2.5 | [AuthenticationReject](nas.proto#L101-L119) | 网络 → UE | 5 |
| 8.2.6 | [RegistrationRequest](nas.proto#L121-L206) | UE → 网络 | 50 |
| 8.2.7 | [RegistrationAccept](nas.proto#L208-L330) | 网络 → UE | 68 |
| 8.2.8 | [RegistrationComplete](nas.proto#L332-L355) | UE → 网络 | 5 |
| 8.2.9 | [RegistrationReject](nas.proto#L357-L414) | 网络 → UE | 20 |
| 8.2.10 | [UlNasTransport](nas.proto#L416-L453) | UE → 网络 | 18 |
| 8.2.11 | [DlNasTransport](nas.proto#L455-L480) | 网络 → UE | 12 |
| 8.2.12 | [DeregistrationRequestUeOriginating](nas.proto#L482-L504) | UE → 网络 | 9 |
| 8.2.13 | [DeregistrationAcceptUeOriginating](nas.proto#L506-L523) | 网络 → UE | 4 |
| 8.2.14 | [DeregistrationRequestUeTerminated](nas.proto#L525-L579) | 网络 → UE | 17 |
| 8.2.15 | [DeregistrationAcceptUeTerminated](nas.proto#L581-L598) | UE → 网络 | 4 |
| 8.2.16 | [ServiceRequest](nas.proto#L600-L631) | UE → 网络 | 13 |
| 8.2.17 | [ServiceAccept](nas.proto#L633-L666) | 网络 → UE | 12 |
| 8.2.18 | [ServiceReject](nas.proto#L668-L721) | 网络 → UE | 16 |
| 8.2.19 | [ConfigurationUpdateCommand](nas.proto#L723-L816) | 网络 → UE | 51 |
| 8.2.20 | [ConfigurationUpdateComplete](nas.proto#L818-L835) | UE → 网络 | 4 |
| 8.2.21 | [IdentityRequest](nas.proto#L837-L856) | 网络 → UE | 6 |
| 8.2.22 | [IdentityResponse](nas.proto#L858-L876) | UE → 网络 | 5 |
| 8.2.23 | [Notification](nas.proto#L878-L897) | 网络 → UE | 6 |
| 8.2.24 | [NotificationResponse](nas.proto#L899-L917) | UE → 网络 | 5 |
| 8.2.25 | [SecurityModeCommand](nas.proto#L919-L949) | 网络 → UE | 15 |
| 8.2.26 | [SecurityModeComplete](nas.proto#L951-L984) | UE → 网络 | 7 |
| 8.2.27 | [SecurityModeReject](nas.proto#L986-L1004) | UE → 网络 | 5 |
| 8.2.28 | [SecurityProtected5gsNasMessage](nas.proto#L1006-L1026) | 双向 | 6 |
| 8.2.29 | [FiveGmmStatus](nas.proto#L1028-L1046) | 双向 | 5 |
| 8.2.30 | [ControlPlaneServiceRequest](nas.proto#L1048-L1081) | UE → 网络 | 18 |
| 8.2.31 | [NetworkSliceSpecificAuthenticationCommand](nas.proto#L1083-L1107) | 网络 → UE | 6 |
| 8.2.32 | [NetworkSliceSpecificAuthenticationComplete](nas.proto#L1109-L1133) | UE → 网络 | 6 |
| 8.2.33 | [NetworkSliceSpecificAuthenticationResult](nas.proto#L1135-L1159) | 网络 → UE | 6 |
| 8.2.34 | [RelayKeyRequest](nas.proto#L1161-L1180) | UE → 网络 | 6 |
| 8.2.35 | [RelayKeyAccept](nas.proto#L1182-L1202) | 网络 → UE | 7 |
| 8.2.36 | [RelayKeyReject](nas.proto#L1204-L1223) | 网络 → UE | 6 |
| 8.2.37 | [RelayAuthenticationRequest](nas.proto#L1225-L1247) | 网络 → UE | 6 |
| 8.2.38 | [RelayAuthenticationResponse](nas.proto#L1249-L1268) | UE → 网络 | 6 |

## 8.3 · 5GSM · 20 条消息

| 条款 | 消息 | 方向 | 字段数 |
|---|---|---|---:|
| 8.3.1 | [PduSessionEstablishmentRequest](nas.proto#L1342-L1400) | UE → 网络 | 23 |
| 8.3.2 | [PduSessionEstablishmentAccept](nas.proto#L1402-L1454) | 网络 → UE | 29 |
| 8.3.3 | [PduSessionEstablishmentReject](nas.proto#L1456-L1486) | 网络 → UE | 13 |
| 8.3.4 | [PduSessionAuthenticationCommand](nas.proto#L1488-L1509) | 网络 → UE | 6 |
| 8.3.5 | [PduSessionAuthenticationComplete](nas.proto#L1511-L1532) | UE → 网络 | 6 |
| 8.3.6 | [PduSessionAuthenticationResult](nas.proto#L1534-L1555) | 网络 → UE | 6 |
| 8.3.7 | [PduSessionModificationRequest](nas.proto#L1270-L1340) | UE → 网络 | 22 |
| 8.3.8 | [PduSessionModificationReject](nas.proto#L1557-L1583) | 网络 → UE | 9 |
| 8.3.9 | [PduSessionModificationCommand](nas.proto#L1585-L1641) | 网络 → UE | 23 |
| 8.3.10 | [PduSessionModificationComplete](nas.proto#L1643-L1666) | UE → 网络 | 6 |
| 8.3.11 | [PduSessionModificationCommandReject](nas.proto#L1668-L1689) | UE → 网络 | 6 |
| 8.3.12 | [PduSessionReleaseRequest](nas.proto#L1691-L1712) | UE → 网络 | 6 |
| 8.3.13 | [PduSessionReleaseReject](nas.proto#L1714-L1735) | 网络 → UE | 6 |
| 8.3.14 | [PduSessionReleaseCommand](nas.proto#L1737-L1766) | 网络 → UE | 12 |
| 8.3.15 | [PduSessionReleaseComplete](nas.proto#L1768-L1789) | UE → 网络 | 6 |
| 8.3.16 | [FiveGsmStatus](nas.proto#L1791-L1809) | 双向 | 5 |
| 8.3.17 | [ServiceLevelAuthenticationCommand](nas.proto#L1811-L1829) | 网络 → UE | 5 |
| 8.3.18 | [ServiceLevelAuthenticationComplete](nas.proto#L1831-L1849) | UE → 网络 | 5 |
| 8.3.19 | [RemoteUeReport](nas.proto#L1851-L1870) | UE → 网络 | 6 |
| 8.3.20 | [RemoteUeReportResponse](nas.proto#L1872-L1889) | 网络 → UE | 4 |

## 9.11.2 · 公共 · 22 个 IE

| 条款 | IE | 直接使用它的消息数 |
|---|---|---:|
| 9.11.2.1 | [AdditionalInformation](nas_ies.proto#L10-L19) | 3 |
| 9.11.2.1A | [AccessType](nas_ies.proto#L21-L31) | 2 |
| 9.11.2.1B | [Dnn](nas_ies.proto#L33-L42) | 2 |
| 9.11.2.2 | [EapMessage](nas_ies.proto#L44-L53) | 22 |
| 9.11.2.3 | [GprsTimer](nas_ies.proto#L55-L64) | 2 |
| 9.11.2.4 | [GprsTimer2](nas_ies.proto#L66-L75) | 5 |
| 9.11.2.5 | [GprsTimer3](nas_ies.proto#L77-L86) | 10 |
| 9.11.2.6 | [IntraN1ModeNasTransparentContainer](nas_ies.proto#L88-L104) | 0 |
| 9.11.2.7 | [N1ModeToS1ModeNasTransparentContainer](nas_ies.proto#L106-L115) | 0 |
| 9.11.2.8 | [Snssai](nas_ies.proto#L117-L135) | 7 |
| 9.11.2.9 | [S1ModeToN1ModeNasTransparentContainer](nas_ies.proto#L137-L154) | 0 |
| 9.11.2.10 | [ServiceLevelAaContainer](nas_ies.proto#L3264-L3273) | 11 |
| 9.11.2.11 | [ServiceLevelDeviceId](nas_ies.proto#L3298-L3307) | 0 |
| 9.11.2.12 | [ServiceLevelAaServerAddress](nas_ies.proto#L3309-L3324) | 0 |
| 9.11.2.13 | [ServiceLevelAaPayload](nas_ies.proto#L3331-L3340) | 0 |
| 9.11.2.14 | [ServiceLevelAaResponse](nas_ies.proto#L3342-L3353) | 0 |
| 9.11.2.15 | [ServiceLevelAaPayloadTypeIndicator](nas_ies.proto#L3355-L3364) | 0 |
| 9.11.2.17 | [ServiceLevelAaPendingIndication](nas_ies.proto#L3366-L3376) | 0 |
| 9.11.2.18 | [ServiceLevelAaServiceStatusIndication](nas_ies.proto#L3378-L3388) | 0 |
| 9.11.2.19 | [TimeDuration](nas_ies.proto#L156-L165) | 0 |
| 9.11.2.20 | [UnavailabilityInformation](nas_ies.proto#L167-L176) | 2 |
| 9.11.2.21 | [UnavailabilityConfiguration](nas_ies.proto#L178-L187) | 1 |

## 9.11.3 · 5GMM · 116 个 IE

| 条款 | IE | 直接使用它的消息数 |
|---|---|---:|
| 9.11.3.1 | [FiveGmmCapability](nas_ies.proto#L189-L278) | 1 |
| 9.11.3.2 | [FiveGmmCause](nas_ies.proto#L280-L289) | 7 |
| 9.11.3.2A | [FiveGsDrxParameters](nas_ies.proto#L291-L301) | 2 |
| 9.11.3.3 | [FiveGsIdentityType](nas_ies.proto#L303-L313) | 1 |
| 9.11.3.4 | [FiveGsMobileIdentity](nas_ies.proto#L315-L343) | 7 |
| 9.11.3.5 | [FiveGsNetworkFeatureSupport](nas_ies.proto#L417-L453) | 1 |
| 9.11.3.6 | [FiveGsRegistrationResult](nas_ies.proto#L455-L469) | 2 |
| 9.11.3.7 | [FiveGsRegistrationType](nas_ies.proto#L471-L481) | 1 |
| 9.11.3.8 | [FiveGsTrackingAreaIdentity](nas_ies.proto#L483-L498) | 1 |
| 9.11.3.9 | [FiveGsTrackingAreaIdentityList](nas_ies.proto#L504-L513) | 6 |
| 9.11.3.9A | [FiveGsUpdateType](nas_ies.proto#L540-L553) | 1 |
| 9.11.3.10 | [Abba](nas_ies.proto#L555-L564) | 3 |
| 9.11.3.12 | [Additional5gSecurityInformation](nas_ies.proto#L566-L577) | 1 |
| 9.11.3.12A | [AdditionalInformationRequested](nas_ies.proto#L579-L589) | 1 |
| 9.11.3.13 | [AllowedPduSessionStatus](nas_ies.proto#L591-L616) | 3 |
| 9.11.3.14 | [AuthenticationFailureParameter](nas_ies.proto#L618-L627) | 1 |
| 9.11.3.15 | [AuthenticationParameterAutn](nas_ies.proto#L629-L638) | 1 |
| 9.11.3.16 | [AuthenticationParameterRand](nas_ies.proto#L640-L649) | 1 |
| 9.11.3.17 | [AuthenticationResponseParameter](nas_ies.proto#L651-L660) | 1 |
| 9.11.3.18 | [ConfigurationUpdateIndication](nas_ies.proto#L662-L673) | 1 |
| 9.11.3.18A | [CagInformationList](nas_ies.proto#L675-L684) | 5 |
| 9.11.3.18B | [CiotSmallDataContainer](nas_ies.proto#L704-L718) | 1 |
| 9.11.3.18C | [CipheringKeyData](nas_ies.proto#L739-L748) | 1 |
| 9.11.3.18D | [ControlPlaneServiceType](nas_ies.proto#L768-L778) | 1 |
| 9.11.3.19 | [DaylightSavingTime](nas_ies.proto#L780-L789) | 1 |
| 9.11.3.20 | [DeRegistrationType](nas_ies.proto#L791-L802) | 2 |
| 9.11.3.23 | [EmergencyNumberList](nas_ies.proto#L804-L813) | 1 |
| 9.11.3.23A | [EpsBearerContextStatus](nas_ies.proto#L815-L824) | 2 |
| 9.11.3.24 | [EpsNasMessageContainer](nas_ies.proto#L826-L835) | 1 |
| 9.11.3.25 | [EpsNasSecurityAlgorithms](nas_ies.proto#L837-L846) | 1 |
| 9.11.3.26 | [ExtendedEmergencyNumberList](nas_ies.proto#L848-L857) | 1 |
| 9.11.3.26A | [ExtendedDrxParameters](nas_ies.proto#L859-L868) | 2 |
| 9.11.3.28 | [ImeisvRequest](nas_ies.proto#L870-L879) | 1 |
| 9.11.3.29 | [LadnIndication](nas_ies.proto#L881-L890) | 1 |
| 9.11.3.30 | [LadnInformation](nas_ies.proto#L897-L906) | 2 |
| 9.11.3.31 | [MicoIndication](nas_ies.proto#L915-L926) | 3 |
| 9.11.3.31A | [MaPduSessionInformation](nas_ies.proto#L928-L937) | 1 |
| 9.11.3.31B | [MappedNssai](nas_ies.proto#L939-L948) | 1 |
| 9.11.3.31C | [MobileStationClassmark2](nas_ies.proto#L956-L965) | 1 |
| 9.11.3.32 | [NasKeySetIdentifier](nas_ies.proto#L967-L977) | 7 |
| 9.11.3.33 | [NasMessageContainer](nas_ies.proto#L979-L988) | 5 |
| 9.11.3.34 | [NasSecurityAlgorithms](nas_ies.proto#L990-L1000) | 1 |
| 9.11.3.35 | [NetworkName](nas_ies.proto#L1002-L1011) | 1 |
| 9.11.3.36 | [NetworkSlicingIndication](nas_ies.proto#L1013-L1024) | 3 |
| 9.11.3.36A | [Non3gppNwProvidedPolicies](nas_ies.proto#L1026-L1035) | 1 |
| 9.11.3.37 | [Nssai](nas_ies.proto#L1037-L1045) | 3 |
| 9.11.3.37A | [NssaiInclusionMode](nas_ies.proto#L1052-L1062) | 1 |
| 9.11.3.38 | [OperatorDefinedAccessCategoryDefinitions](nas_ies.proto#L1064-L1073) | 2 |
| 9.11.3.39 | [PayloadContainer](nas_ies.proto#L1136-L1154) | 4 |
| 9.11.3.40 | [PayloadContainerType](nas_ies.proto#L1186-L1195) | 4 |
| 9.11.3.41 | [PduSessionIdentity2](nas_ies.proto#L1197-L1206) | 3 |
| 9.11.3.42 | [PduSessionReactivationResult](nas_ies.proto#L1208-L1233) | 2 |
| 9.11.3.43 | [PduSessionReactivationResultErrorCause](nas_ies.proto#L1235-L1244) | 2 |
| 9.11.3.44 | [PduSessionStatus](nas_ies.proto#L1251-L1276) | 7 |
| 9.11.3.45 | [PlmnList](nas_ies.proto#L1278-L1287) | 1 |
| 9.11.3.46 | [RejectedNssai](nas_ies.proto#L1289-L1298) | 4 |
| 9.11.3.46A | [ReleaseAssistanceIndication](nas_ies.proto#L1307-L1316) | 2 |
| 9.11.3.47 | [RequestType](nas_ies.proto#L1318-L1328) | 1 |
| 9.11.3.48 | [S1UeNetworkCapability](nas_ies.proto#L1330-L1339) | 1 |
| 9.11.3.48A | [S1UeSecurityCapability](nas_ies.proto#L1341-L1350) | 1 |
| 9.11.3.49 | [ServiceAreaList](nas_ies.proto#L1352-L1361) | 2 |
| 9.11.3.50 | [ServiceType](nas_ies.proto#L1411-L1420) | 1 |
| 9.11.3.50A | [SmsIndication](nas_ies.proto#L1422-L1432) | 1 |
| 9.11.3.51 | [SorTransparentContainer](nas_ies.proto#L1434-L1477) | 2 |
| 9.11.3.51A | [SupportedCodecList](nas_ies.proto#L1689-L1698) | 1 |
| 9.11.3.52 | [TimeZone](nas_ies.proto#L1700-L1709) | 1 |
| 9.11.3.53 | [TimeZoneAndTime](nas_ies.proto#L1711-L1720) | 1 |
| 9.11.3.53A | [UeParametersUpdateTransparentContainer](nas_ies.proto#L1722-L1749) | 0 |
| 9.11.3.54 | [UeSecurityCapability](nas_ies.proto#L1795-L1836) | 2 |
| 9.11.3.55 | [UeUsageSetting](nas_ies.proto#L1838-L1848) | 1 |
| 9.11.3.56 | [UeStatus](nas_ies.proto#L1850-L1861) | 1 |
| 9.11.3.57 | [UplinkDataStatus](nas_ies.proto#L1863-L1888) | 3 |
| 9.11.3.68 | [UeRadioCapabilityId](nas_ies.proto#L1890-L1899) | 3 |
| 9.11.3.69 | [UeRadioCapabilityIdDeletionIndication](nas_ies.proto#L1901-L1911) | 2 |
| 9.11.3.70 | [Truncated5gSTmsiConfiguration](nas_ies.proto#L1913-L1923) | 2 |
| 9.11.3.71 | [WusAssistanceInformation](nas_ies.proto#L1925-L1934) | 2 |
| 9.11.3.72 | [N5gcIndication](nas_ies.proto#L1936-L1946) | 1 |
| 9.11.3.73 | [NbN1ModeDrxParameters](nas_ies.proto#L1948-L1958) | 2 |
| 9.11.3.74 | [AdditionalConfigurationIndication](nas_ies.proto#L1960-L1970) | 1 |
| 9.11.3.75 | [ExtendedRejectedNssai](nas_ies.proto#L1972-L1981) | 4 |
| 9.11.3.76 | [UeRequestType](nas_ies.proto#L2000-L2009) | 3 |
| 9.11.3.77 | [PagingRestriction](nas_ies.proto#L2011-L2022) | 3 |
| 9.11.3.79 | [Nid](nas_ies.proto#L2044-L2053) | 2 |
| 9.11.3.80 | [PeipsAssistanceInformation](nas_ies.proto#L2055-L2064) | 3 |
| 9.11.3.81 | [FiveGsAdditionalRequestResult](nas_ies.proto#L2074-L2084) | 2 |
| 9.11.3.82 | [NssrgInformation](nas_ies.proto#L2086-L2095) | 2 |
| 9.11.3.83 | [ListOfPlmnsToBeUsedInDisasterCondition](nas_ies.proto#L2108-L2117) | 2 |
| 9.11.3.84 | [RegistrationWaitRange](nas_ies.proto#L2119-L2129) | 5 |
| 9.11.3.85 | [PlmnIdentity](nas_ies.proto#L2131-L2145) | 1 |
| 9.11.3.86 | [ExtendedCagInformationList](nas_ies.proto#L2147-L2156) | 5 |
| 9.11.3.87 | [NsagInformation](nas_ies.proto#L2194-L2203) | 2 |
| 9.11.3.88 | [ProSeRelayTransactionIdentity](nas_ies.proto#L2229-L2238) | 5 |
| 9.11.3.89 | [RelayKeyRequestParameters](nas_ies.proto#L2240-L2256) | 1 |
| 9.11.3.90 | [RelayKeyResponseParameters](nas_ies.proto#L2263-L2274) | 1 |
| 9.11.3.91 | [PriorityIndicator](nas_ies.proto#L2276-L2287) | 1 |
| 9.11.3.92 | [SnpnList](nas_ies.proto#L2289-L2298) | 1 |
| 9.11.3.93 | [N3iwfIdentifier](nas_ies.proto#L2305-L2320) | 1 |
| 9.11.3.94 | [TnanInformation](nas_ies.proto#L2327-L2342) | 1 |
| 9.11.3.95 | [RanTimingSynchronization](nas_ies.proto#L2344-L2354) | 2 |
| 9.11.3.96 | [ExtendedLadnInformation](nas_ies.proto#L2356-L2365) | 1 |
| 9.11.3.97 | [AlternativeNssai](nas_ies.proto#L2376-L2385) | 2 |
| 9.11.3.98 | [Type6IeContainer](nas_ies.proto#L2397-L2406) | 1 |
| 9.11.3.99 | [Non3gppAccessPathSwitchingIndication](nas_ies.proto#L2424-L2434) | 1 |
| 9.11.3.100 | [SnssaiLocationValidityInformation](nas_ies.proto#L2436-L2445) | 1 |
| 9.11.3.101 | [SnssaiTimeValidityInformation](nas_ies.proto#L2471-L2480) | 2 |
| 9.11.3.102 | [Non3gppPathSwitchingInformation](nas_ies.proto#L2506-L2516) | 1 |
| 9.11.3.103 | [PartialNssai](nas_ies.proto#L2518-L2527) | 1 |
| 9.11.3.104 | [Aun3Indication](nas_ies.proto#L2539-L2549) | 1 |
| 9.11.3.105 | [FeatureAuthorizationIndication](nas_ies.proto#L2551-L2563) | 2 |
| 9.11.3.106 | [PayloadContainerInformation](nas_ies.proto#L2565-L2575) | 1 |
| 9.11.3.107 | [Aun3DeviceSecurityKey](nas_ies.proto#L2577-L2589) | 2 |
| 9.11.3.108 | [OnDemandNssai](nas_ies.proto#L2591-L2600) | 2 |
| 9.11.3.109 | [ExtendedFiveGmmCause](nas_ies.proto#L2612-L2622) | 1 |
| 9.11.3.110 | [AccessTechnologyUtilizationControl](nas_ies.proto#L2624-L2633) | 5 |
| 9.11.3.111 | [LpWuspsAssistanceInformation](nas_ies.proto#L2635-L2644) | 3 |
| 9.11.3.112 | [LpWusStatus](nas_ies.proto#L2654-L2664) | 2 |

## 9.11.4 · 5GSM · 40 个 IE

| 条款 | IE | 直接使用它的消息数 |
|---|---|---:|
| 9.11.4.1 | [FiveGsmCapability](nas_ies.proto#L2666-L2690) | 2 |
| 9.11.4.2 | [FiveGsmCause](nas_ies.proto#L2692-L2701) | 11 |
| 9.11.4.3 | [AlwaysOnPduSessionIndication](nas_ies.proto#L3533-L3543) | 2 |
| 9.11.4.4 | [AlwaysOnPduSessionRequested](nas_ies.proto#L2717-L2727) | 2 |
| 9.11.4.5 | [AllowedSscMode](nas_ies.proto#L3545-L3557) | 1 |
| 9.11.4.6 | [UplinkExtendedProtocolConfigurationOptions](nas_ies.proto#L2785-L2796) | 7 |
| 9.11.4.6 | [DownlinkExtendedProtocolConfigurationOptions](nas_ies.proto#L2798-L2809) | 8 |
| 9.11.4.7 | [IntegrityProtectionMaximumDataRate](nas_ies.proto#L2729-L2739) | 2 |
| 9.11.4.8 | [MappedEpsBearerContexts](nas_ies.proto#L2882-L2891) | 3 |
| 9.11.4.9 | [MaxNumberOfSupportedPacketFilters](nas_ies.proto#L2703-L2715) | 2 |
| 9.11.4.10 | [PduAddress](nas_ies.proto#L3559-L3576) | 2 |
| 9.11.4.11 | [PduSessionType](nas_ies.proto#L3591-L3601) | 2 |
| 9.11.4.12 | [RequestedQosFlowDescriptions](nas_ies.proto#L3167-L3176) | 3 |
| 9.11.4.13 | [RequestedQosRules](nas_ies.proto#L2910-L2919) | 3 |
| 9.11.4.14 | [SessionAmbr](nas_ies.proto#L3603-L3615) | 2 |
| 9.11.4.15 | [SmPduDnRequestContainer](nas_ies.proto#L3617-L3626) | 1 |
| 9.11.4.16 | [SscMode](nas_ies.proto#L3628-L3638) | 2 |
| 9.11.4.17 | [ReattemptIndicator](nas_ies.proto#L3640-L3651) | 2 |
| 9.11.4.18 | [FiveGsmNetworkFeatureSupport](nas_ies.proto#L3653-L3665) | 1 |
| 9.11.4.20 | [ServingPlmnRateControl](nas_ies.proto#L3667-L3676) | 2 |
| 9.11.4.21 | [FiveGsmCongestionReattemptIndicator](nas_ies.proto#L3678-L3689) | 3 |
| 9.11.4.22 | [AtsssContainer](nas_ies.proto#L3691-L3700) | 3 |
| 9.11.4.23 | [ControlPlaneOnlyIndication](nas_ies.proto#L3702-L3712) | 1 |
| 9.11.4.24 | [IpHeaderCompressionConfiguration](nas_ies.proto#L2741-L2760) | 4 |
| 9.11.4.25 | [DsTtEthernetPortMacAddress](nas_ies.proto#L3714-L3723) | 1 |
| 9.11.4.26 | [UeDsTtResidenceTime](nas_ies.proto#L3725-L3734) | 1 |
| 9.11.4.27 | [PortManagementInformationContainer](nas_ies.proto#L2774-L2783) | 4 |
| 9.11.4.28 | [EthernetHeaderCompressionConfiguration](nas_ies.proto#L2762-L2772) | 4 |
| 9.11.4.29 | [RemoteUeContextList](nas_ies.proto#L3736-L3746) | 1 |
| 9.11.4.30 | [RequestedMbsContainer](nas_ies.proto#L3226-L3235) | 2 |
| 9.11.4.31 | [ReceivedMbsContainer](nas_ies.proto#L3827-L3836) | 2 |
| 9.11.4.32 | [PduSessionPairId](nas_ies.proto#L3890-L3899) | 1 |
| 9.11.4.33 | [Rsn](nas_ies.proto#L3901-L3910) | 1 |
| 9.11.4.34 | [EcsAddress](nas_ies.proto#L3912-L3934) | 0 |
| 9.11.4.36 | [N3qai](nas_ies.proto#L4009-L4018) | 2 |
| 9.11.4.37 | [Non3gppDelayBudget](nas_ies.proto#L3395-L3404) | 1 |
| 9.11.4.38 | [UrspRuleEnforcementReports](nas_ies.proto#L3421-L3430) | 2 |
| 9.11.4.39 | [ProtocolDescription](nas_ies.proto#L4070-L4079) | 2 |
| 9.11.4.40 | [EcnMarkingForL4sIndication](nas_ies.proto#L4116-L4125) | 2 |
| 9.11.4.41 | [Non3gppDeviceInformation](nas_ies.proto#L3441-L3452) | 1 |

## 252 个辅助类型

按 PB 类型名首字母排列。

### A

[AlternativeNssaiEntry](nas_ies.proto#L2387-L2390) · [AveragingWindow](nas_ies.proto#L3213-L3215)

### C

[CagId](nas_ies.proto#L700-L702) · [CagInformationListEntry](nas_ies.proto#L686-L698) · [CiotControlPlaneUserData](nas_ies.proto#L720-L724) · [CiotLocationServicesMessage](nas_ies.proto#L731-L737) · [CiotSmsData](nas_ies.proto#L726-L729) · [CipheringDataSet](nas_ies.proto#L750-L766) · [CommonAdditionalParameter](nas_ies.proto#L2858-L2871) · [ConnectionCapabilityIdentifier](nas_ies.proto#L3437-L3439) · [ConsecutiveTacList](nas_ies.proto#L531-L534)

### D

[DifferentPlmnTaiList](nas_ies.proto#L536-L538) · [DownlinkAdditionalParameter](nas_ies.proto#L2837-L2856)

### E

[EcnMarkingForL4sIndicationEntry](nas_ies.proto#L4127-L4129) · [EcsAuthenticationMethods](nas_ies.proto#L3986-L3991) · [EcsCountryWideValidityContents](nas_ies.proto#L3963-L3966) · [EcsEcspInformation](nas_ies.proto#L4004-L4007) · [EcsFqdnAddress](nas_ies.proto#L3944-L3947) · [EcsGeographicalValidityContents](nas_ies.proto#L3953-L3956) · [EcsInformationIndicators](nas_ies.proto#L3980-L3984) · [EcsIpv4Address](nas_ies.proto#L3936-L3938) · [EcsIpv6Address](nas_ies.proto#L3940-L3942) · [EcsMcc](nas_ies.proto#L3973-L3978) · [EcsSupportedPlmnInformation](nas_ies.proto#L3998-L4002) · [EcsSupportedPlmnsInformationList](nas_ies.proto#L3993-L3996) · [EcsTai](nas_ies.proto#L3968-L3971) · [EcsTrackingAreaValidityContents](nas_ies.proto#L3958-L3961) · [EcsUnspecifiedAddressInformation](nas_ies.proto#L3949-L3951) · [EmbeddedSnssai](nas_ies.proto#L2392-L2395) · [EpcoHeader](nas_ies.proto#L2811-L2815) · [EpcoSupportIndicator](nas_ies.proto#L2873-L2875) · [EpsBearerIdentityParameter](nas_ies.proto#L3217-L3220) · [EpsParameter](nas_ies.proto#L2904-L2908) · [EthernetConnectionInformation](nas_ies.proto#L3526-L3531) · [EthertypeComponent](nas_ies.proto#L3133-L3135) · [Eui64Identity](nas_ies.proto#L409-L411) · [ExtendedCagId](nas_ies.proto#L2172-L2174) · [ExtendedCagIdWithAdditionalInfo](nas_ies.proto#L2176-L2183) · [ExtendedCagInformationListEntry](nas_ies.proto#L2158-L2170) · [ExtendedCagTimePeriod](nas_ies.proto#L2190-L2192) · [ExtendedCagTimeValidityInformation](nas_ies.proto#L2185-L2188) · [ExtendedLadnEntry](nas_ies.proto#L2367-L2374) · [ExtendedRejectedNssaiPartialList](nas_ies.proto#L1983-L1989) · [ExtendedRejectedNssaiRejectedSnssai](nas_ies.proto#L1991-L1998) · [ExtendedVlanPcpDeiComponent](nas_ies.proto#L3127-L3131)

### F

[FiveGsGutiIdentity](nas_ies.proto#L345-L356) · [FiveGsSTmsiIdentity](nas_ies.proto#L358-L362) · [FiveQi](nas_ies.proto#L3204-L3206) · [FlowLabelComponent](nas_ies.proto#L3102-L3105)

### I

[ImeiOrImeisvIdentity](nas_ies.proto#L364-L366) · [Ipv4AddressAndMask](nas_ies.proto#L3070-L3073) · [Ipv4ConnectionInformation](nas_ies.proto#L3484-L3491) · [Ipv4v6ConnectionInformation](nas_ies.proto#L3509-L3524) · [Ipv6AddressAndPrefix](nas_ies.proto#L3479-L3482) · [Ipv6AddressAndPrefixLength](nas_ies.proto#L3075-L3078) · [Ipv6ConnectionInformation](nas_ies.proto#L3493-L3507)

### L

[LVBytes](nas_ies.proto#L4146-L4149) · [LadnDnnValue](nas_ies.proto#L892-L895) · [LadnInformationEntry](nas_ies.proto#L908-L913) · [LpWuspsAssistanceInformationType](nas_ies.proto#L2646-L2652)

### M

[MacAddressComponent](nas_ies.proto#L3107-L3109) · [MacAddressIdentity](nas_ies.proto#L405-L407) · [MacAddressRangeComponent](nas_ies.proto#L3111-L3114) · [MappedEpsBearerContext](nas_ies.proto#L2893-L2902) · [MappedSnssaiContent](nas_ies.proto#L950-L954) · [MatchAllComponent](nas_ies.proto#L3066-L3068) · [MbsSecurityContainer](nas_ies.proto#L3875-L3878) · [MbsSecurityKeysSet](nas_ies.proto#L3880-L3888) · [MbsTaiList](nas_ies.proto#L3859-L3862) · [MidIdentificationTag](nas_ies.proto#L3157-L3160) · [MulticastMbsSessionInformation](nas_ies.proto#L3237-L3246)

### N

[N3iwfIpv4v6Address](nas_ies.proto#L2322-L2325) · [N3qaiArpParameter](nas_ies.proto#L4058-L4060) · [N3qaiDelegatedParameterContents](nas_ies.proto#L4054-L4056) · [N3qaiEntry](nas_ies.proto#L4020-L4025) · [N3qaiParameter](nas_ies.proto#L4031-L4052) · [N3qaiPeriodicityParameter](nas_ies.proto#L4062-L4064) · [N3qaiQosFlowIdentifier](nas_ies.proto#L4027-L4029) · [NoIdentity](nas_ies.proto#L413-L415) · [Non3gppDelayBudgetEntry](nas_ies.proto#L3406-L3414) · [Non3gppDevice](nas_ies.proto#L3454-L3472) · [NonConsecutiveTacList](nas_ies.proto#L526-L529) · [NrCgi](nas_ies.proto#L3869-L3873) · [NrCgiList](nas_ies.proto#L3864-L3867) · [NsagEntry](nas_ies.proto#L2205-L2211) · [NsagSnssai](nas_ies.proto#L2218-L2222) · [NsagSnssaiList](nas_ies.proto#L2213-L2216) · [NsagTaiList](nas_ies.proto#L2224-L2227) · [NssrgValue](nas_ies.proto#L2104-L2106) · [NssrgValuesForSnssai](nas_ies.proto#L2097-L2102)

### O

[OnDemandNssaiInformation](nas_ies.proto#L2602-L2606) · [OperatorDefinedAccessCategoryCriteria](nas_ies.proto#L1091-L1093) · [OperatorDefinedAccessCategoryCriteriaComponent](nas_ies.proto#L1095-L1102) · [OperatorDefinedAccessCategoryDefinition](nas_ies.proto#L1075-L1084) · [OperatorDefinedDnnCriteria](nas_ies.proto#L1104-L1107) · [OperatorDefinedDnnValue](nas_ies.proto#L1109-L1112) · [OperatorDefinedOsAppCriteria](nas_ies.proto#L1114-L1117) · [OperatorDefinedOsAppId](nas_ies.proto#L1119-L1123) · [OperatorDefinedSnssaiCriteria](nas_ies.proto#L1125-L1128) · [OperatorDefinedSnssaiValue](nas_ies.proto#L1130-L1134) · [OperatorDefinedStandardizedAccessCategoryOctet](nas_ies.proto#L1086-L1089)

### P

[PacketFilter](nas_ies.proto#L2999-L3005) · [PacketFilterComponent](nas_ies.proto#L3007-L3064) · [PacketFilterIdentifier](nas_ies.proto#L2990-L2993) · [PacketFilterList](nas_ies.proto#L2995-L2997) · [PagingRestrictionPduSessionMasks](nas_ies.proto#L2024-L2042) · [PartialNssaiEntry](nas_ies.proto#L2529-L2532) · [PartialNssaiTrackingAreaIdentityList](nas_ies.proto#L2534-L2537) · [PartialTrackingAreaIdentityList](nas_ies.proto#L515-L524) · [PayloadContainerEntry](nas_ies.proto#L1172-L1178) · [PayloadContainerEventNotification](nas_ies.proto#L1156-L1159) · [PayloadContainerEventNotificationIndicator](nas_ies.proto#L1161-L1165) · [PayloadContainerMultiplePayloads](nas_ies.proto#L1167-L1170) · [PayloadContainerOptionalIe](nas_ies.proto#L1180-L1184) · [PduAddressIpv4Information](nas_ies.proto#L3578-L3580) · [PduAddressIpv4v6Information](nas_ies.proto#L3586-L3589) · [PduAddressIpv6Information](nas_ies.proto#L3582-L3584) · [PduSessionReactivationResultErrorCauseEntry](nas_ies.proto#L1246-L1249) · [PeipsAssistanceInformationTypeParameter](nas_ies.proto#L2066-L2072) · [PortRange](nas_ies.proto#L3474-L3477) · [PortRangeComponent](nas_ies.proto#L3088-L3091) · [ProtocolConfigurationOption](nas_ies.proto#L2817-L2820) · [ProtocolDescriptionEntry](nas_ies.proto#L4081-L4087) · [ProtocolDescriptionFlags](nas_ies.proto#L4089-L4094) · [ProtocolIdentifierComponent](nas_ies.proto#L3080-L3082)

### Q

[QosAddFilters](nas_ies.proto#L2956-L2960) · [QosCreate](nas_ies.proto#L2945-L2950) · [QosDelete](nas_ies.proto#L2952-L2954) · [QosDeleteFilters](nas_ies.proto#L2968-L2972) · [QosFlowBinding](nas_ies.proto#L2984-L2988) · [QosFlowBitRate](nas_ies.proto#L3208-L3211) · [QosFlowDescription](nas_ies.proto#L3178-L3187) · [QosFlowIdentifierValue](nas_ies.proto#L3416-L3419) · [QosFlowParameter](nas_ies.proto#L3189-L3202) · [QosModificationTail](nas_ies.proto#L2979-L2982) · [QosModifyWithoutFilters](nas_ies.proto#L2974-L2977) · [QosReplaceFilters](nas_ies.proto#L2962-L2966) · [QosRule](nas_ies.proto#L2921-L2943)

### R

[ReceivedMbsInformation](nas_ies.proto#L3838-L3857) · [RejectedNssaiEntry](nas_ies.proto#L1300-L1305) · [RelayKeySuciUeId](nas_ies.proto#L2258-L2261) · [RemoteUeContext](nas_ies.proto#L3748-L3757) · [RemoteUeEthernetAddressInformation](nas_ies.proto#L3818-L3820) · [RemoteUeId](nas_ies.proto#L3759-L3765) · [RemoteUeId64BitString](nas_ies.proto#L3771-L3773) · [RemoteUeIdMobileIdentity](nas_ies.proto#L3775-L3777) · [RemoteUeIdNai](nas_ies.proto#L3767-L3769) · [RemoteUeIpv4AddressInformation](nas_ies.proto#L3794-L3796) · [RemoteUeIpv4TcpPortRangeInformation](nas_ies.proto#L3803-L3806) · [RemoteUeIpv4UdpPortRangeInformation](nas_ies.proto#L3798-L3801) · [RemoteUeIpv4UdpTcpPortRangeInformation](nas_ies.proto#L3808-L3812) · [RemoteUeIpv6AddressInformation](nas_ies.proto#L3814-L3816) · [RemoteUePortRange](nas_ies.proto#L3822-L3825) · [RemoteUeProtocolAndAddressInformation](nas_ies.proto#L3779-L3792) · [RtpHeaderExtensionInformation](nas_ies.proto#L4096-L4099) · [RtpMultiplexedMediaIdentificationInformation](nas_ies.proto#L3137-L3140) · [RtpMultiplexedMediaIdentificationInformationEntry](nas_ies.proto#L3142-L3155) · [RtpPayloadInformation](nas_ies.proto#L4106-L4110) · [RtpPayloadInformationList](nas_ies.proto#L4101-L4104) · [RtpPayloadType](nas_ies.proto#L4112-L4114)

### S

[SecurityParameterIndexComponent](nas_ies.proto#L3093-L3095) · [ServiceAreaListAllTais](nas_ies.proto#L1407-L1409) · [ServiceAreaListConsecutiveTacList](nas_ies.proto#L1393-L1396) · [ServiceAreaListDifferentPlmnTais](nas_ies.proto#L1403-L1405) · [ServiceAreaListPartialList](nas_ies.proto#L1363-L1373) · [ServiceAreaListPlmn](nas_ies.proto#L1375-L1382) · [ServiceAreaListPlmnTacs](nas_ies.proto#L1388-L1391) · [ServiceAreaListTac](nas_ies.proto#L1384-L1386) · [ServiceAreaListTai](nas_ies.proto#L1398-L1401) · [ServiceLevelAaParameter](nas_ies.proto#L3275-L3296) · [ServiceLevelAaServerAddressIpv4v6](nas_ies.proto#L3326-L3329) · [SinglePortComponent](nas_ies.proto#L3084-L3086) · [SliceDeregistrationInactivityTimer](nas_ies.proto#L2608-L2610) · [SnpnIdentity](nas_ies.proto#L2300-L2303) · [SnssaiLocationValidityEntry](nas_ies.proto#L2447-L2451) · [SnssaiLocationValidityNrCgi](nas_ies.proto#L2460-L2469) · [SnssaiLocationValidityNsAos](nas_ies.proto#L2453-L2458) · [SnssaiTimeValidityBlock](nas_ies.proto#L2488-L2491) · [SnssaiTimeValidityEntry](nas_ies.proto#L2482-L2486) · [SnssaiTimeValidityRecurrence](nas_ies.proto#L2500-L2504) · [SnssaiTimeValidityWindow](nas_ies.proto#L2493-L2498) · [SnssaiValue](nas_ies.proto#L1047-L1050) · [SorAcknowledgementData](nas_ies.proto#L1487-L1489) · [SorAdditionalParameters](nas_ies.proto#L1501-L1510) · [SorCmci](nas_ies.proto#L1512-L1515) · [SorCmciDnnCriterion](nas_ies.proto#L1528-L1531) · [SorCmciRule](nas_ies.proto#L1517-L1526) · [SorCmciSnssaiSstSd](nas_ies.proto#L1533-L1536) · [SorGeographicalAreaDescription](nas_ies.proto#L1619-L1647) · [SorGeographicalAreaDescriptions](nas_ies.proto#L1614-L1617) · [SorGinInfoList](nas_ies.proto#L1578-L1581) · [SorGinList](nas_ies.proto#L1552-L1555) · [SorLocationAssistanceInformation](nas_ies.proto#L1604-L1612) · [SorLocationValidityInformation](nas_ies.proto#L1683-L1687) · [SorPlmnAccessTechnologyEntry](nas_ies.proto#L1496-L1499) · [SorPlmnAccessTechnologyList](nas_ies.proto#L1491-L1494) · [SorPoint](nas_ies.proto#L1654-L1656) · [SorPolygon](nas_ies.proto#L1649-L1652) · [SorSnpnIdentity](nas_ies.proto#L1557-L1562) · [SorSnpnInfo](nas_ies.proto#L1583-L1593) · [SorSnpnInfoList](nas_ies.proto#L1573-L1576) · [SorSnpnList](nas_ies.proto#L1547-L1550) · [SorSnpnSi](nas_ies.proto#L1538-L1545) · [SorSnpnSiLs](nas_ies.proto#L1564-L1571) · [SorTacList](nas_ies.proto#L1678-L1681) · [SorTaiOfPlmn](nas_ies.proto#L1663-L1666) · [SorTaiOfPlmnList](nas_ies.proto#L1658-L1661) · [SorTaiOfSnpn](nas_ies.proto#L1673-L1676) · [SorTaiOfSnpnList](nas_ies.proto#L1668-L1671) · [SorTimePeriod](nas_ies.proto#L1600-L1602) · [SorTimeValidityInformation](nas_ies.proto#L1595-L1598) · [SorUpdateData](nas_ies.proto#L1479-L1485) · [SourceSpecificIpMulticastAddressIpv4](nas_ies.proto#L3254-L3257) · [SourceSpecificIpMulticastAddressIpv6](nas_ies.proto#L3259-L3262) · [SuciIdentity](nas_ies.proto#L368-L376) · [SuciImsiContent](nas_ies.proto#L378-L399) · [SuciNaiContent](nas_ies.proto#L401-L403)

### T

[TLVEServiceLevelAaPayload](nas_ies.proto#L4211-L4215) · [TLVServiceLevelAaPayloadTypeIndicator](nas_ies.proto#L4205-L4209) · [TLVServiceLevelAaResponse](nas_ies.proto#L4199-L4203) · [TLVServiceLevelAaServerAddress](nas_ies.proto#L4193-L4197) · [TLVServiceLevelAaServiceStatusIndication](nas_ies.proto#L4222-L4226) · [TLVServiceLevelDeviceId](nas_ies.proto#L4187-L4191) · [TV4ServiceLevelAaPendingIndication](nas_ies.proto#L4217-L4220) · [Tmgi](nas_ies.proto#L3248-L3252) · [TrackingAreaCode](nas_ies.proto#L500-L502) · [Type6IeContainerEntry](nas_ies.proto#L2408-L2418) · [TypeOfServiceAndMask](nas_ies.proto#L3097-L3100)

### U

[UeParametersUpdateAckData](nas_ies.proto#L1757-L1759) · [UeParametersUpdateDataSet](nas_ies.proto#L1761-L1772) · [UeParametersUpdateDisasterRoamingInformation](nas_ies.proto#L1774-L1779) · [UeParametersUpdateListData](nas_ies.proto#L1751-L1755) · [UeParametersUpdateProtectedHeader](nas_ies.proto#L1788-L1793) · [UeParametersUpdateRoutingIndicator](nas_ies.proto#L1781-L1786) · [UnknownAdditionalParameter](nas_ies.proto#L2877-L2880) · [UnknownInformationElement](nas_ies.proto#L4131-L4139) · [UnknownInformationElements](nas_ies.proto#L4141-L4143) · [UnknownN3qaiParameterContents](nas_ies.proto#L4066-L4068) · [UnknownPacketFilterComponent](nas_ies.proto#L3162-L3165) · [UnknownQosFlowParameter](nas_ies.proto#L3222-L3224) · [UnknownServiceLevelAaParameter](nas_ies.proto#L3390-L3393) · [UnknownType6Ie](nas_ies.proto#L2420-L2422) · [UplinkAdditionalParameter](nas_ies.proto#L2822-L2835) · [UrspRuleEnforcementReport](nas_ies.proto#L3432-L3435)

### V

[VlanIdentifierComponent](nas_ies.proto#L3116-L3119) · [VlanPcpDeiComponent](nas_ies.proto#L3121-L3125)

### W

[WideTLVEBytes](nas_ies.proto#L4175-L4179) · [WideTLVERequestedQosFlowDescriptions](nas_ies.proto#L4169-L4173) · [WideTLVERequestedQosRules](nas_ies.proto#L4163-L4167) · [WideTLVEServiceLevelAaContainer](nas_ies.proto#L4181-L4185) · [WideTLVEpcoSupportIndicator](nas_ies.proto#L4151-L4155) · [WideTLVOctets4](nas_ies.proto#L4157-L4161)
