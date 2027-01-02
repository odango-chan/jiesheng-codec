# #68 · 接收限额和 49 处长度约束

[隔离 PB 试验](bounds-example.md) · [上轮接收对照](nas-receive-review.md)

## 逐位置复核

表中两列 V 只列正式稿实际写出的端点，空格表示未写。消息表给的是总长，详见各 PDF 页。依据 [TS 24.501 V19.6.2 §8.1](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=780)，消息表的长度不具有规范性。不能直接用作硬拒绝规则。

|序号|24.501 节 · PDF 页|原位置|表格式及总长|V 下限|V 上限|裁决组|
|---|---|---|---|---|---|---|
|01|[8.2.1 · 781](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=781)|AuthenticationRequest.eap_message|TLV-E 7-1503||1500|E1|
|02|[8.2.2 · 782](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=782)|AuthenticationResponse.eap_message|TLV-E 7-1503||1500|E1|
|03|[8.2.3 · 783](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=783)|AuthenticationResult.eap_message|LV-E 6-1502||1500|E1|
|04|[8.2.5 · 784](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=784)|AuthenticationReject.eap_message|TLV-E 7-1503||1500|E1|
|05|[8.2.6 · 787](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787)|RegistrationRequest.five_gs_mobile_identity|LV-E 6-n|4||I1|
|06|[8.2.6 · 787](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787)|RegistrationRequest.requested_nssai|TLV 4-74||72|N|
|07|[8.2.6 · 787](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=787)|RegistrationRequest.additional_guti|TLV-E 14|11|11|I2|
|08|[8.2.6 · 788](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=788)|RegistrationRequest.requested_lp_wusps_assistance_information|TLV 3|1||L|
|09|[8.2.7 · 795](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=795)|RegistrationAccept.five_g_guti|TLV-E 14|11|11|I2|
|10|[8.2.7 · 795](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=795)|RegistrationAccept.allowed_nssai|TLV 4-74||72|N|
|11|[8.2.7 · 795](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=795)|RegistrationAccept.ladn_information|TLV-E 13-1715|10||D|
|12|[8.2.7 · 795](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=795)|RegistrationAccept.eap_message|TLV-E 7-1503||1500|E1|
|13|[8.2.7 · 797](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=797)|RegistrationAccept.access_technology_utilization_control|TLV 4-5|2||U|
|14|[8.2.7 · 797](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=797)|RegistrationAccept.negotiated_lp_wusps_assistance_information|TLV 3|1||L|
|15|[8.2.8 · 804](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=804)|RegistrationComplete.sor_transparent_container|TLV-E 20||17|S|
|16|[8.2.9 · 805](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=805)|RegistrationReject.eap_message|TLV-E 7-1503||1500|E1|
|17|[8.2.9 · 805](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=805)|RegistrationReject.access_technology_utilization_control|TLV 4-5|2||U|
|18|[8.2.12 · 810](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=810)|DeregistrationRequestUeOriginating.five_gs_mobile_identity|LV-E 6-n|4||I1|
|19|[8.2.14 · 811](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=811)|DeregistrationRequestUeTerminated.access_technology_utilization_control|TLV 4-5|2||U|
|20|[8.2.16 · 814](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=814)|ServiceRequest.five_g_s_tmsi|LV-E 9|7|7|I2|
|21|[8.2.17 · 815](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=815)|ServiceAccept.eap_message|TLV-E 7-1503||1500|E1|
|22|[8.2.18 · 817](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=817)|ServiceReject.eap_message|TLV-E 7-1503||1500|E1|
|23|[8.2.18 · 817](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=817)|ServiceReject.access_technology_utilization_control|TLV 4-5|2||U|
|24|[8.2.19 · 820](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=820)|ConfigurationUpdateCommand.five_g_guti|TLV-E 14|11|11|I2|
|25|[8.2.19 · 820](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=820)|ConfigurationUpdateCommand.allowed_nssai|TLV 4-74||72|N|
|26|[8.2.25 · 828](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=828)|SecurityModeCommand.eap_message|TLV-E 7-1503||1500|E1|
|27|[8.2.26 · 829](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=829)|SecurityModeComplete.imeisv|TLV-E 12|9|9|I2|
|28|[8.2.26 · 829](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=829)|SecurityModeComplete.non_imeisv_pei|TLV-E 7-n|4||I3|
|29|[8.2.28 · 831](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=831)|SecurityProtected5gsNasMessage.message_authentication_code|V 4|4|4|F|
|30|[8.2.28 · 831](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=831)|SecurityProtected5gsNasMessage.plain_5gs_nas_message|V 3-n|2|65535|P|
|31|[8.2.31 · 834](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834)|NetworkSliceSpecificAuthenticationCommand.s_nssai|LV 2-5||4|M|
|32|[8.2.31 · 834](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834)|NetworkSliceSpecificAuthenticationCommand.eap_message|LV-E 6-1502||1500|E1|
|33|[8.2.32 · 834](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834)|NetworkSliceSpecificAuthenticationComplete.s_nssai|LV 2-5||4|M|
|34|[8.2.32 · 834](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=834)|NetworkSliceSpecificAuthenticationComplete.eap_message|LV-E 6-1502||1500|E1|
|35|[8.2.33 · 835](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=835)|NetworkSliceSpecificAuthenticationResult.s_nssai|LV 2-5||4|M|
|36|[8.2.33 · 835](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=835)|NetworkSliceSpecificAuthenticationResult.eap_message|LV-E 6-1502||1500|E1|
|37|[8.2.34 · 835](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=835)|RelayKeyRequest.relay_key_request_parameters|LV 22-65537||255|R|
|38|[8.2.35 · 836](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=836)|RelayKeyAccept.eap_message|TLV-E 7-1503||1500|E1|
|39|[8.2.36 · 836](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=836)|RelayKeyReject.eap_message|TLV-E 7-1503||1500|E1|
|40|[8.2.37 · 837](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=837)|RelayAuthenticationRequest.eap_message|LV-E 7-1503|5||E2|
|41|[8.2.38 · 837](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=837)|RelayAuthenticationResponse.eap_message|LV-E 6-1502||1500|E1|
|42|[8.3.1 · 839](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=839)|PduSessionEstablishmentRequest.port_management_information_container|TLV-E 8-65538|5||T|
|43|[8.3.1 · 839](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=839)|PduSessionEstablishmentRequest.suggested_interface_identifier|TLV 11|9|9|A|
|44|[8.3.2 · 842](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=842)|PduSessionEstablishmentAccept.eap_message|TLV-E 7-1503||1500|E1|
|45|[8.3.3 · 845](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=845)|PduSessionEstablishmentReject.eap_message|TLV-E 7-1503||1500|E1|
|46|[8.3.4 · 846](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=846)|PduSessionAuthenticationCommand.eap_message|LV-E 6-1502||1500|E1|
|47|[8.3.5 · 847](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=847)|PduSessionAuthenticationComplete.eap_message|LV-E 6-1502||1500|E1|
|48|[8.3.6 · 848](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=848)|PduSessionAuthenticationResult.eap_message|TLV-E 7-1503||1500|E1|
|49|[8.3.14 · 859](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=859)|PduSessionReleaseCommand.eap_message|TLV-E 7-1503||1500|E1|
