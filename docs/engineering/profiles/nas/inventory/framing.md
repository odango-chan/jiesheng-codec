# 669 条 NAS 消息内容行的外框转换

[目录](../../../../archive/zh-CN/validation/nas/inventory/README.zh-CN.md) · [转换规则](../../../../archive/zh-CN/validation/nas/nas-framing.zh-CN.md) · [原表 08](../../../../archive/nas-workbook/08.md)

依据固定版本的两个消息源文件逐字段提取。源行指字段声明，序号取 encoding_order，主 IEI 用十六进制，高半字节用短横线标记。M/O/C 取 presence。值长和总长按声明换算，以字节计，半字节另标。外框列是本轮推导，未展开别名、内部 Layout 和条件。无格式的 9 项另列。原表 08 的安全封装为 5 个 Header、1 个 Spare。按源码 wire_role 为 4 个 Header、1 个 Spare 和 1 个 Mandatory IE，全量为 195 / 46 / 428。末尾载荷只计一次。

**注意**　下表的 65536 值长是原始声明。4 处超出长度前缀容量，不能直接编码。详见[冲突处理](../../../../archive/zh-CN/validation/nas/nas-framing.zh-CN.md#conflicts)。

## AuthenticationRequest

[5GMM · L31](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L31) · 8.2.1.1.1 · 10 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 48 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 62 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 80 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 98 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 112 | ng\_ksi | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 129 | spare\_half\_octet\_2 | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 7 | 147 | abba | MANDATORY\_IE | M | — | LV-4 | 2-255 | 3-256 |
| 8 | 160 | authentication\_parameter\_rand | OPTIONAL\_IE | O | 21 | TV-3 | 16 | 17 |
| 9 | 178 | authentication\_parameter\_autn | OPTIONAL\_IE | O | 20 | TLV-4 | 16 | 18 |
| 10 | 196 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |

## AuthenticationResponse

[5GMM · L221](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L221) · 8.2.2.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 238 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 252 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 270 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 288 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 302 | authentication\_response\_parameter | OPTIONAL\_IE | O | 2D | TLV-4 | 16 | 18 |
| 6 | 320 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |

## AuthenticationResult

[5GMM · L345](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L345) · 8.2.3.1.1 · 9 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 363 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 377 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 395 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 413 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 427 | ng\_ksi | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 444 | spare\_half\_octet\_2 | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 7 | 462 | eap\_message | MANDATORY\_IE | M | — | LV-E-6 | 4-1500 | 6-1502 |
| 8 | 475 | abba | OPTIONAL\_IE | O | 38 | TLV-4 | 2-255 | 4-257 |
| 9 | 493 | aun3\_device\_security\_key | OPTIONAL\_IE | O | 55 | TLV-4 | 34-255 | 36-257 |

## AuthenticationFailure

[5GMM · L518](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L518) · 8.2.4.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 535 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 549 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 567 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 585 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 599 | five\_gmm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 612 | authentication\_failure\_parameter | OPTIONAL\_IE | O | 30 | TLV-4 | 14 | 16 |

## AuthenticationReject

[5GMM · L637](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L637) · 8.2.5.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 654 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 668 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 686 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 704 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 718 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |

## RegistrationRequest

[5GMM · L743](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L743) · 8.2.6.1.1 · 50 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 760 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 774 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 792 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 810 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 824 | five\_gs\_registration\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 841 | ng\_ksi | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 7 | 858 | five\_gs\_mobile\_identity | MANDATORY\_IE | M | — | LV-E-6 | 4-65535 | 6-65537 |
| 8 | 871 | non\_current\_native\_nas\_key\_set\_identifier | OPTIONAL\_IE | O | C- | TV-1 | 4 bit | 1 |
| 9 | 890 | five\_gmm\_capability | OPTIONAL\_IE | O | 10 | TLV-4 | 1-13 | 3-15 |
| 10 | 908 | ue\_security\_capability | OPTIONAL\_IE | O | 2E | TLV-4 | 2-8 | 4-10 |
| 11 | 926 | requested\_nssai | OPTIONAL\_IE | O | 2F | TLV-4 | 2-72 | 4-74 |
| 12 | 944 | last\_visited\_registered\_tai | OPTIONAL\_IE | O | 52 | TV-3 | 6 | 7 |
| 13 | 962 | s1\_ue\_network\_capability | OPTIONAL\_IE | O | 17 | TLV-4 | 2-13 | 4-15 |
| 14 | 980 | uplink\_data\_status | OPTIONAL\_IE | O | 40 | TLV-4 | 2-32 | 4-34 |
| 15 | 998 | pdu\_session\_status | OPTIONAL\_IE | O | 50 | TLV-4 | 2-32 | 4-34 |
| 16 | 1016 | mico\_indication | OPTIONAL\_IE | O | B- | TV-1 | 4 bit | 1 |
| 17 | 1033 | ue\_status | OPTIONAL\_IE | O | 2B | TLV-4 | 1 | 3 |
| 18 | 1051 | additional\_guti | OPTIONAL\_IE | O | 77 | TLV-E-6 | 11 | 14 |
| 19 | 1069 | allowed\_pdu\_session\_status | OPTIONAL\_IE | O | 25 | TLV-4 | 2-32 | 4-34 |
| 20 | 1087 | ue\_usage\_setting | OPTIONAL\_IE | O | 18 | TLV-4 | 1 | 3 |
| 21 | 1105 | requested\_drx\_parameters | OPTIONAL\_IE | O | 51 | TLV-4 | 1 | 3 |
| 22 | 1123 | eps\_nas\_message\_container | OPTIONAL\_IE | O | 70 | TLV-E-6 | 1-65535 | 4-65538 |
| 23 | 1141 | ladn\_indication | OPTIONAL\_IE | O | 74 | TLV-E-6 | 0-808 | 3-811 |
| 24 | 1159 | payload\_container\_type | OPTIONAL\_IE | O | 8- | TV-1 | 4 bit | 1 |
| 25 | 1178 | payload\_container | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 26 | 1196 | network\_slicing\_indication | OPTIONAL\_IE | O | 9- | TV-1 | 4 bit | 1 |
| 27 | 1215 | five\_gs\_update\_type | OPTIONAL\_IE | O | 53 | TLV-4 | 1 | 3 |
| 28 | 1233 | mobile\_station\_classmark\_2 | OPTIONAL\_IE | O | 41 | TLV-4 | 3 | 5 |
| 29 | 1251 | supported\_codecs | OPTIONAL\_IE | O | 42 | TLV-4 | 3-255 | 5-257 |
| 30 | 1269 | nas\_message\_container | OPTIONAL\_IE | O | 71 | TLV-E-6 | 1-65535 | 4-65538 |
| 31 | 1287 | eps\_bearer\_context\_status | OPTIONAL\_IE | O | 60 | TLV-4 | 2 | 4 |
| 32 | 1305 | requested\_extended\_drx\_parameters | OPTIONAL\_IE | O | 6E | TLV-4 | 1-2 | 3-4 |
| 33 | 1323 | t3324\_value | OPTIONAL\_IE | O | 6A | TLV-4 | 1 | 3 |
| 34 | 1341 | ue\_radio\_capability\_id | OPTIONAL\_IE | O | 67 | TLV-4 | 1-255 | 3-257 |
| 35 | 1359 | requested\_mapped\_nssai | OPTIONAL\_IE | O | 35 | TLV-4 | 1-40 | 3-42 |
| 36 | 1377 | additional\_information\_requested | OPTIONAL\_IE | O | 48 | TLV-4 | 1 | 3 |
| 37 | 1395 | requested\_wus\_assistance\_information | OPTIONAL\_IE | O | 1A | TLV-4 | 1 | 3 |
| 38 | 1413 | n5gc\_indication | OPTIONAL\_IE | O | A- | TV-1 | 4 bit | 1 |
| 39 | 1432 | requested\_nb\_n1\_mode\_drx\_parameters | OPTIONAL\_IE | O | 30 | TLV-4 | 1 | 3 |
| 40 | 1450 | ue\_request\_type | OPTIONAL\_IE | O | 29 | TLV-4 | 1 | 3 |
| 41 | 1468 | paging\_restriction | OPTIONAL\_IE | O | 28 | TLV-4 | 1-33 | 3-35 |
| 42 | 1486 | service\_level\_aa\_container | OPTIONAL\_IE | O | 72 | TLV-E-6 | 1-65535 | 4-65538 |
| 43 | 1504 | nid | OPTIONAL\_IE | O | 32 | TLV-4 | 6 | 8 |
| 44 | 1522 | ue\_determined\_plmn\_with\_disaster\_condition | OPTIONAL\_IE | O | 16 | TLV-4 | 3 | 5 |
| 45 | 1540 | requested\_peips\_assistance\_information | OPTIONAL\_IE | O | 2A | TLV-4 | 1 | 3 |
| 46 | 1558 | requested\_t3512\_value | OPTIONAL\_IE | O | 3B | TLV-4 | 1 | 3 |
| 47 | 1576 | unavailability\_information | OPTIONAL\_IE | O | 3C | TLV-4 | 1-7 | 3-9 |
| 48 | 1594 | non\_3gpp\_path\_switching\_information | OPTIONAL\_IE | O | 3F | TLV-4 | 1 | 3 |
| 49 | 1612 | aun3\_indication | OPTIONAL\_IE | O | 56 | TLV-4 | 1 | 3 |
| 50 | 1630 | requested\_lp\_wusps\_assistance\_information | OPTIONAL\_IE | O | 64 | TLV-4 | 1 | 3 |

## RegistrationAccept

[5GMM · L1655](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L1655) · 8.2.7.1.1 · 68 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1672 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 1686 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 1704 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 1722 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 1736 | five\_gs\_registration\_result | MANDATORY\_IE | M | — | LV-4 | 1 | 2 |
| 6 | 1749 | five\_g\_guti | OPTIONAL\_IE | O | 77 | TLV-E-6 | 11 | 14 |
| 7 | 1765 | equivalent\_plmns | OPTIONAL\_IE | O | 4A | TLV-4 | 3-45 | 5-47 |
| 8 | 1781 | tai\_list | OPTIONAL\_IE | O | 54 | TLV-4 | 7-112 | 9-114 |
| 9 | 1797 | allowed\_nssai | OPTIONAL\_IE | O | 15 | TLV-4 | 2-72 | 4-74 |
| 10 | 1815 | rejected\_nssai | OPTIONAL\_IE | O | 11 | TLV-4 | 2-40 | 4-42 |
| 11 | 1831 | configured\_nssai | OPTIONAL\_IE | O | 31 | TLV-4 | 2-144 | 4-146 |
| 12 | 1849 | five\_gs\_network\_feature\_support | OPTIONAL\_IE | O | 21 | TLV-4 | 1-4 | 3-6 |
| 13 | 1865 | pdu\_session\_status | OPTIONAL\_IE | O | 50 | TLV-4 | 2-32 | 4-34 |
| 14 | 1883 | pdu\_session\_reactivation\_result | OPTIONAL\_IE | O | 26 | TLV-4 | 2-32 | 4-34 |
| 15 | 1901 | pdu\_session\_reactivation\_result\_error\_cause | OPTIONAL\_IE | O | 72 | TLV-E-6 | 2-512 | 5-515 |
| 16 | 1919 | ladn\_information | OPTIONAL\_IE | O | 79 | TLV-E-6 | 10-1712 | 13-1715 |
| 17 | 1937 | mico\_indication | OPTIONAL\_IE | O | B- | TV-1 | 4 bit | 1 |
| 18 | 1956 | network\_slicing\_indication | OPTIONAL\_IE | O | 9- | TV-1 | 4 bit | 1 |
| 19 | 1975 | service\_area\_list | OPTIONAL\_IE | O | 27 | TLV-4 | 4-112 | 6-114 |
| 20 | 1991 | t3512\_value | OPTIONAL\_IE | O | 5E | TLV-4 | 1 | 3 |
| 21 | 2009 | non\_3gpp\_de\_registration\_timer\_value | OPTIONAL\_IE | O | 5D | TLV-4 | 1 | 3 |
| 22 | 2027 | t3502\_value | OPTIONAL\_IE | O | 16 | TLV-4 | 1 | 3 |
| 23 | 2043 | emergency\_number\_list | OPTIONAL\_IE | O | 34 | TLV-4 | 3-48 | 5-50 |
| 24 | 2059 | extended\_emergency\_number\_list | OPTIONAL\_IE | O | 7A | TLV-E-6 | 4-65535 | 7-65538 |
| 25 | 2075 | sor\_transparent\_container | OPTIONAL\_IE | O | 73 | TLV-E-6 | 17-65535 | 20-65538 |
| 26 | 2091 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 27 | 2109 | nssai\_inclusion\_mode | OPTIONAL\_IE | O | A- | TV-1 | 4 bit | 1 |
| 28 | 2128 | operator\_defined\_access\_category\_definitions | OPTIONAL\_IE | O | 76 | TLV-E-6 | 0-8320 | 3-8323 |
| 29 | 2144 | negotiated\_drx\_parameters | OPTIONAL\_IE | O | 51 | TLV-4 | 1 | 3 |
| 30 | 2162 | non\_3gpp\_nw\_policies | OPTIONAL\_IE | O | D- | TV-1 | 4 bit | 1 |
| 31 | 2181 | eps\_bearer\_context\_status | OPTIONAL\_IE | O | 60 | TLV-4 | 2 | 4 |
| 32 | 2199 | negotiated\_extended\_drx\_parameters | OPTIONAL\_IE | O | 6E | TLV-4 | 1-2 | 3-4 |
| 33 | 2217 | t3447\_value | OPTIONAL\_IE | O | 6C | TLV-4 | 1 | 3 |
| 34 | 2235 | t3448\_value | OPTIONAL\_IE | O | 6B | TLV-4 | 1 | 3 |
| 35 | 2253 | t3324\_value | OPTIONAL\_IE | O | 6A | TLV-4 | 1 | 3 |
| 36 | 2271 | ue\_radio\_capability\_id | OPTIONAL\_IE | O | 67 | TLV-4 | 1-255 | 3-257 |
| 37 | 2289 | ue\_radio\_capability\_id\_deletion\_indication | OPTIONAL\_IE | O | E- | TV-1 | 4 bit | 1 |
| 38 | 2308 | pending\_nssai | OPTIONAL\_IE | O | 39 | TLV-4 | 2-144 | 4-146 |
| 39 | 2324 | ciphering\_key\_data | OPTIONAL\_IE | O | 74 | TLV-E-6 | 31-65535 | 34-65538 |
| 40 | 2342 | cag\_information\_list | OPTIONAL\_IE | O | 75 | TLV-E-6 | 0-65535 | 3-65538 |
| 41 | 2358 | truncated\_five\_g\_s\_tmsi\_configuration | OPTIONAL\_IE | O | 1B | TLV-4 | 1 | 3 |
| 42 | 2376 | negotiated\_wus\_assistance\_information | OPTIONAL\_IE | O | 1C | TLV-4 | 1 | 3 |
| 43 | 2394 | negotiated\_nb\_n1\_mode\_drx\_parameters | OPTIONAL\_IE | O | 29 | TLV-4 | 1 | 3 |
| 44 | 2412 | extended\_rejected\_nssai | OPTIONAL\_IE | O | 68 | TLV-4 | 3-88 | 5-90 |
| 45 | 2430 | service\_level\_aa\_container | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 46 | 2448 | negotiated\_peips\_assistance\_information | OPTIONAL\_IE | O | 33 | TLV-4 | 1 | 3 |
| 47 | 2466 | five\_gs\_additional\_request\_result | OPTIONAL\_IE | O | 35 | TLV-4 | 1 | 3 |
| 48 | 2482 | nssrg\_information | OPTIONAL\_IE | O | 70 | TLV-E-6 | 4-4096 | 7-4099 |
| 49 | 2498 | disaster\_roaming\_wait\_range | OPTIONAL\_IE | O | 14 | TLV-4 | 2 | 4 |
| 50 | 2514 | disaster\_return\_wait\_range | OPTIONAL\_IE | O | 2C | TLV-4 | 2 | 4 |
| 51 | 2530 | list\_of\_plmns\_to\_be\_used\_in\_disaster\_condition | OPTIONAL\_IE | O | 13 | TLV-4 | 0-255 | 2-257 |
| 52 | 2546 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_roaming | OPTIONAL\_IE | O | 1D | TLV-4 | 7-112 | 9-114 |
| 53 | 2564 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_regional\_provision\_of\_service | OPTIONAL\_IE | O | 1E | TLV-4 | 7-112 | 9-114 |
| 54 | 2582 | extended\_cag\_information\_list | OPTIONAL\_IE | O | 71 | TLV-E-6 | 0-65535 | 3-65538 |
| 55 | 2600 | nsag\_information | OPTIONAL\_IE | O | 7C | TLV-E-6 | 6-3140 | 9-3143 |
| 56 | 2618 | equivalent\_snpns | OPTIONAL\_IE | O | 3D | TLV-4 | 9-135 | 11-137 |
| 57 | 2634 | nid | OPTIONAL\_IE | O | 32 | TLV-4 | 6 | 8 |
| 58 | 2652 | registration\_accept\_type\_6\_ie\_container | OPTIONAL\_IE | O | 7D | TLV-E-6 | 3-65535 | 6-65538 |
| 59 | 2670 | ran\_timing\_synchronization | OPTIONAL\_IE | O | 4B | TLV-4 | 1 | 3 |
| 60 | 2688 | alternative\_nssai | OPTIONAL\_IE | O | 4C | TLV-4 | 0-144 | 2-146 |
| 61 | 2704 | discontinuous\_coverage\_maximum\_time\_offset | OPTIONAL\_IE | O | 4F | TLV-4 | 1 | 3 |
| 62 | 2720 | s\_nssai\_time\_validity\_information | OPTIONAL\_IE | O | 5B | TLV-4 | 21-255 | 23-257 |
| 63 | 2738 | unavailability\_configuration | OPTIONAL\_IE | O | 3C | TLV-4 | 1-4 | 3-6 |
| 64 | 2756 | feature\_authorization\_indication | OPTIONAL\_IE | O | 5C | TLV-4 | 1-255 | 3-257 |
| 65 | 2772 | on\_demand\_nssai | OPTIONAL\_IE | O | 61 | TLV-4 | 3-208 | 5-210 |
| 66 | 2788 | access\_technology\_utilization\_control | OPTIONAL\_IE | O | 63 | TLV-4 | 2-3 | 4-5 |
| 67 | 2804 | negotiated\_lp\_wusps\_assistance\_information | OPTIONAL\_IE | O | 64 | TLV-4 | 1 | 3 |
| 68 | 2822 | lp\_wus\_status | OPTIONAL\_IE | O | 8- | TV-1 | 4 bit | 1 |

## RegistrationComplete

[5GMM · L2846](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L2846) · 8.2.8.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2863 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 2877 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 2895 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 2913 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 2927 | sor\_transparent\_container | OPTIONAL\_IE | O | 73 | TLV-E-6 | 17 | 20 |

## RegistrationReject

[5GMM · L2950](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L2950) · 8.2.9.1.1 · 20 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2968 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 2982 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 3000 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 3018 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3032 | five\_gmm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 3045 | t3346\_value | OPTIONAL\_IE | O | 5F | TLV-4 | 1 | 3 |
| 7 | 3063 | t3502\_value | OPTIONAL\_IE | O | 16 | TLV-4 | 1 | 3 |
| 8 | 3079 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 9 | 3097 | rejected\_nssai | OPTIONAL\_IE | O | 69 | TLV-4 | 2-40 | 4-42 |
| 10 | 3113 | cag\_information\_list | OPTIONAL\_IE | O | 75 | TLV-E-6 | 0-65535 | 3-65538 |
| 11 | 3129 | extended\_rejected\_nssai | OPTIONAL\_IE | O | 68 | TLV-4 | 3-88 | 5-90 |
| 12 | 3147 | disaster\_return\_wait\_range | OPTIONAL\_IE | O | 2C | TLV-4 | 2 | 4 |
| 13 | 3163 | extended\_cag\_information\_list | OPTIONAL\_IE | O | 71 | TLV-E-6 | 0-65535 | 3-65538 |
| 14 | 3181 | lower\_bound\_timer\_value | OPTIONAL\_IE | O | 3A | TLV-4 | 1 | 3 |
| 15 | 3199 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_roaming | OPTIONAL\_IE | O | 1D | TLV-4 | 7-112 | 9-114 |
| 16 | 3223 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_regional\_provision\_of\_service | OPTIONAL\_IE | O | 1E | TLV-4 | 7-112 | 9-114 |
| 17 | 3247 | n3iwf\_identifier | OPTIONAL\_IE | O | 3E | TLV-4 | 5-255 | 7-257 |
| 18 | 3265 | tnan\_information | OPTIONAL\_IE | O | 4D | TLV-4 | 1-255 | 3-257 |
| 19 | 3283 | extended\_five\_gmm\_cause | OPTIONAL\_IE | O | 62 | TLV-4 | 1 | 3 |
| 20 | 3301 | access\_technology\_utilization\_control | OPTIONAL\_IE | O | 63 | TLV-4 | 2-3 | 4-5 |

## UlNasTransport

[5GMM · L3324](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L3324) · 8.2.10.1.1 · 18 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3341 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3355 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 3373 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 3391 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3405 | payload\_container\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 3422 | spare\_half\_octet\_2 | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 7 | 3440 | payload\_container | MANDATORY\_IE | M | — | LV-E-6 | 1-65535 | 3-65537 |
| 8 | 3453 | pdu\_session\_id | OPTIONAL\_IE | C | 12 | TV-3 | 1 | 2 |
| 9 | 3471 | old\_pdu\_session\_id | OPTIONAL\_IE | O | 59 | TV-3 | 1 | 2 |
| 10 | 3489 | request\_type | OPTIONAL\_IE | O | 8- | TV-1 | 4 bit | 1 |
| 11 | 3508 | s\_nssai | OPTIONAL\_IE | O | 22 | TLV-4 | 1-8 | 3-10 |
| 12 | 3526 | dnn | OPTIONAL\_IE | O | 25 | TLV-4 | 1-100 | 3-102 |
| 13 | 3544 | additional\_information | OPTIONAL\_IE | O | 24 | TLV-4 | 1-255 | 3-257 |
| 14 | 3562 | ma\_pdu\_session\_information | OPTIONAL\_IE | O | A- | TV-1 | 4 bit | 1 |
| 15 | 3581 | release\_assistance\_indication | OPTIONAL\_IE | O | F- | TV-1 | 4 bit | 1 |
| 16 | 3598 | non\_3gpp\_access\_path\_switching\_indication | OPTIONAL\_IE | O | 4E | TLV-4 | 1 | 3 |
| 17 | 3616 | alternative\_s\_nssai | OPTIONAL\_IE | O | 5A | TLV-4 | 1-8 | 3-10 |
| 18 | 3634 | payload\_container\_information | OPTIONAL\_IE | O | 9- | TV-1 | 4 bit | 1 |

## DlNasTransport

[5GMM · L3660](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L3660) · 8.2.11.1.1 · 12 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3677 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3691 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 3709 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 3727 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3741 | payload\_container\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 3758 | spare\_half\_octet\_2 | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 7 | 3776 | payload\_container | MANDATORY\_IE | M | — | LV-E-6 | 1-65535 | 3-65537 |
| 8 | 3789 | pdu\_session\_id | OPTIONAL\_IE | C | 12 | TV-3 | 1 | 2 |
| 9 | 3807 | additional\_information | OPTIONAL\_IE | O | 24 | TLV-4 | 1-255 | 3-257 |
| 10 | 3825 | five\_gmm\_cause | OPTIONAL\_IE | O | 58 | TV-3 | 1 | 2 |
| 11 | 3843 | back\_off\_timer\_value | OPTIONAL\_IE | O | 37 | TLV-4 | 1 | 3 |
| 12 | 3861 | lower\_bound\_timer\_value | OPTIONAL\_IE | O | 3A | TLV-4 | 1 | 3 |

## DeregistrationRequestUeOriginating

[5GMM · L3886](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L3886) · 8.2.12.1.1 · 9 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3903 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3917 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 3935 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 3953 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3967 | de\_registration\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 3984 | ng\_ksi | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 7 | 4001 | five\_gs\_mobile\_identity | MANDATORY\_IE | M | — | LV-E-6 | 4-65535 | 6-65537 |
| 8 | 4014 | unavailability\_information | OPTIONAL\_IE | O | 3C | TLV-4 | 1-7 | 3-9 |
| 9 | 4032 | nas\_message\_container | OPTIONAL\_IE | O | 71 | TLV-E-6 | 1-65535 | 4-65538 |

## DeregistrationAcceptUeOriginating

[5GMM · L4057](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L4057) · 8.2.13.1.1 · 4 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 4074 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 4088 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 4106 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 4124 | message\_type | HEADER | M | — | V-3 | 1 | 1 |

## DeregistrationRequestUeTerminated

[5GMM · L4145](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L4145) · 8.2.14.1.1 · 17 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 4163 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 4177 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 4195 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 4213 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 4227 | de\_registration\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 4244 | spare\_half\_octet\_2 | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 7 | 4262 | five\_gmm\_cause | OPTIONAL\_IE | O | 58 | TV-3 | 1 | 2 |
| 8 | 4278 | t3346\_value | OPTIONAL\_IE | O | 5F | TLV-4 | 1 | 3 |
| 9 | 4296 | rejected\_nssai | OPTIONAL\_IE | O | 6D | TLV-4 | 2-40 | 4-42 |
| 10 | 4312 | cag\_information\_list | OPTIONAL\_IE | O | 75 | TLV-E-6 | 0-65535 | 3-65538 |
| 11 | 4328 | extended\_rejected\_nssai | OPTIONAL\_IE | O | 68 | TLV-4 | 3-88 | 5-90 |
| 12 | 4346 | disaster\_return\_wait\_range | OPTIONAL\_IE | O | 2C | TLV-4 | 2 | 4 |
| 13 | 4362 | extended\_cag\_information\_list | OPTIONAL\_IE | O | 71 | TLV-E-6 | 0-65535 | 3-65538 |
| 14 | 4380 | lower\_bound\_timer\_value | OPTIONAL\_IE | O | 3A | TLV-4 | 1 | 3 |
| 15 | 4398 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_roaming | OPTIONAL\_IE | O | 1D | TLV-4 | 7-112 | 9-114 |
| 16 | 4422 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_regional\_provision\_of\_service | OPTIONAL\_IE | O | 1E | TLV-4 | 7-112 | 9-114 |
| 17 | 4446 | access\_technology\_utilization\_control | OPTIONAL\_IE | O | 63 | TLV-4 | 2-3 | 4-5 |

## DeregistrationAcceptUeTerminated

[5GMM · L4469](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L4469) · 8.2.15.1.1 · 4 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 4486 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 4500 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 4518 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 4536 | message\_type | HEADER | M | — | V-3 | 1 | 1 |

## ServiceRequest

[5GMM · L4557](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L4557) · 8.2.16.1.1 · 13 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 4574 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 4588 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 4606 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 4624 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 4638 | ng\_ksi | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 4655 | service\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 7 | 4672 | five\_g\_s\_tmsi | MANDATORY\_IE | M | — | LV-E-6 | 7 | 9 |
| 8 | 4685 | uplink\_data\_status | OPTIONAL\_IE | O | 40 | TLV-4 | 2-32 | 4-34 |
| 9 | 4703 | pdu\_session\_status | OPTIONAL\_IE | O | 50 | TLV-4 | 2-32 | 4-34 |
| 10 | 4721 | allowed\_pdu\_session\_status | OPTIONAL\_IE | O | 25 | TLV-4 | 2-32 | 4-34 |
| 11 | 4739 | nas\_message\_container | OPTIONAL\_IE | O | 71 | TLV-E-6 | 1-65535 | 4-65538 |
| 12 | 4757 | ue\_request\_type | OPTIONAL\_IE | O | 29 | TLV-4 | 1 | 3 |
| 13 | 4775 | paging\_restriction | OPTIONAL\_IE | O | 28 | TLV-4 | 1-33 | 3-35 |

## ServiceAccept

[5GMM · L4800](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L4800) · 8.2.17.1.1 · 12 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 4817 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 4831 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 4849 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 4867 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 4881 | pdu\_session\_status | OPTIONAL\_IE | O | 50 | TLV-4 | 2-32 | 4-34 |
| 6 | 4899 | pdu\_session\_reactivation\_result | OPTIONAL\_IE | O | 26 | TLV-4 | 2-32 | 4-34 |
| 7 | 4917 | pdu\_session\_reactivation\_result\_error\_cause | OPTIONAL\_IE | O | 72 | TLV-E-6 | 2-512 | 5-515 |
| 8 | 4935 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 9 | 4953 | t3448\_value | OPTIONAL\_IE | O | 6B | TLV-4 | 1 | 3 |
| 10 | 4971 | five\_gs\_additional\_request\_result | OPTIONAL\_IE | O | 34 | TLV-4 | 1 | 3 |
| 11 | 4987 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_roaming | OPTIONAL\_IE | O | 1D | TLV-4 | 7-112 | 9-114 |
| 12 | 5005 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_regional\_provision\_of\_service | OPTIONAL\_IE | O | 1E | TLV-4 | 7-112 | 9-114 |

## ServiceReject

[5GMM · L5030](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L5030) · 8.2.18.1.1 · 16 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 5048 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 5062 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 5080 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 5098 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 5112 | five\_gmm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 5125 | pdu\_session\_status | OPTIONAL\_IE | O | 50 | TLV-4 | 2-32 | 4-34 |
| 7 | 5143 | t3346\_value | OPTIONAL\_IE | O | 5F | TLV-4 | 1 | 3 |
| 8 | 5161 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 9 | 5179 | t3448\_value | OPTIONAL\_IE | O | 6B | TLV-4 | 1 | 3 |
| 10 | 5197 | cag\_information\_list | OPTIONAL\_IE | O | 75 | TLV-E-6 | 0-65535 | 3-65538 |
| 11 | 5213 | disaster\_return\_wait\_range | OPTIONAL\_IE | O | 2C | TLV-4 | 2 | 4 |
| 12 | 5229 | extended\_cag\_information\_list | OPTIONAL\_IE | O | 71 | TLV-E-6 | 0-65535 | 3-65538 |
| 13 | 5247 | lower\_bound\_timer\_value | OPTIONAL\_IE | O | 3A | TLV-4 | 1 | 3 |
| 14 | 5265 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_roaming | OPTIONAL\_IE | O | 1D | TLV-4 | 7-112 | 9-114 |
| 15 | 5289 | forbidden\_tais\_for\_the\_list\_of\_five\_gs\_forbidden\_tracking\_areas\_for\_regional\_provision\_of\_service | OPTIONAL\_IE | O | 1E | TLV-4 | 7-112 | 9-114 |
| 16 | 5313 | access\_technology\_utilization\_control | OPTIONAL\_IE | O | 63 | TLV-4 | 2-3 | 4-5 |

## ConfigurationUpdateCommand

[5GMM · L5336](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L5336) · 8.2.19.1.1 · 51 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 5353 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 5367 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 5385 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 5403 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 5417 | configuration\_update\_indication | OPTIONAL\_IE | O | D- | TV-1 | 4 bit | 1 |
| 6 | 5436 | five\_g\_guti | OPTIONAL\_IE | O | 77 | TLV-E-6 | 11 | 14 |
| 7 | 5452 | tai\_list | OPTIONAL\_IE | O | 54 | TLV-4 | 7-112 | 9-114 |
| 8 | 5468 | allowed\_nssai | OPTIONAL\_IE | O | 15 | TLV-4 | 2-72 | 4-74 |
| 9 | 5486 | service\_area\_list | OPTIONAL\_IE | O | 27 | TLV-4 | 4-112 | 6-114 |
| 10 | 5502 | full\_name\_for\_network | OPTIONAL\_IE | O | 43 | TLV-4 | 1-255 | 3-257 |
| 11 | 5518 | short\_name\_for\_network | OPTIONAL\_IE | O | 45 | TLV-4 | 1-255 | 3-257 |
| 12 | 5534 | local\_time\_zone | OPTIONAL\_IE | O | 46 | TV-3 | 1 | 2 |
| 13 | 5550 | universal\_time\_and\_local\_time\_zone | OPTIONAL\_IE | O | 47 | TV-3 | 7 | 8 |
| 14 | 5566 | network\_daylight\_saving\_time | OPTIONAL\_IE | O | 49 | TLV-4 | 1 | 3 |
| 15 | 5582 | ladn\_information | OPTIONAL\_IE | O | 79 | TLV-E-6 | 0-1712 | 3-1715 |
| 16 | 5598 | mico\_indication | OPTIONAL\_IE | O | B- | TV-1 | 4 bit | 1 |
| 17 | 5615 | network\_slicing\_indication | OPTIONAL\_IE | O | 9- | TV-1 | 4 bit | 1 |
| 18 | 5634 | configured\_nssai | OPTIONAL\_IE | O | 31 | TLV-4 | 2-144 | 4-146 |
| 19 | 5652 | rejected\_nssai | OPTIONAL\_IE | O | 11 | TLV-4 | 2-40 | 4-42 |
| 20 | 5668 | operator\_defined\_access\_category\_definitions | OPTIONAL\_IE | O | 76 | TLV-E-6 | 0-8320 | 3-8323 |
| 21 | 5684 | sms\_indication | OPTIONAL\_IE | O | F- | TV-1 | 4 bit | 1 |
| 22 | 5701 | t3447\_value | OPTIONAL\_IE | O | 6C | TLV-4 | 1 | 3 |
| 23 | 5717 | cag\_information\_list | OPTIONAL\_IE | O | 75 | TLV-E-6 | 0-65535 | 3-65538 |
| 24 | 5733 | ue\_radio\_capability\_id | OPTIONAL\_IE | O | 67 | TLV-4 | 1-255 | 3-257 |
| 25 | 5751 | ue\_radio\_capability\_id\_deletion\_indication | OPTIONAL\_IE | O | A- | TV-1 | 4 bit | 1 |
| 26 | 5770 | five\_gs\_registration\_result | OPTIONAL\_IE | O | 44 | TLV-4 | 1 | 3 |
| 27 | 5788 | truncated\_five\_g\_s\_tmsi\_configuration | OPTIONAL\_IE | O | 1B | TLV-4 | 1 | 3 |
| 28 | 5806 | additional\_configuration\_indication | OPTIONAL\_IE | O | C- | TV-1 | 4 bit | 1 |
| 29 | 5825 | extended\_rejected\_nssai | OPTIONAL\_IE | O | 68 | TLV-4 | 3-88 | 5-90 |
| 30 | 5843 | service\_level\_aa\_container | OPTIONAL\_IE | O | 72 | TLV-E-6 | 1-65535 | 4-65538 |
| 31 | 5861 | nssrg\_information | OPTIONAL\_IE | O | 70 | TLV-E-6 | 4-4096 | 7-4099 |
| 32 | 5877 | disaster\_roaming\_wait\_range | OPTIONAL\_IE | O | 14 | TLV-4 | 2 | 4 |
| 33 | 5893 | disaster\_return\_wait\_range | OPTIONAL\_IE | O | 2C | TLV-4 | 2 | 4 |
| 34 | 5909 | list\_of\_plmns\_to\_be\_used\_in\_disaster\_condition | OPTIONAL\_IE | O | 13 | TLV-4 | 0-255 | 2-257 |
| 35 | 5925 | extended\_cag\_information\_list | OPTIONAL\_IE | O | 71 | TLV-E-6 | 0-65535 | 3-65538 |
| 36 | 5943 | updated\_peips\_assistance\_information | OPTIONAL\_IE | O | 1F | TLV-4 | 1 | 3 |
| 37 | 5961 | nsag\_information | OPTIONAL\_IE | O | 73 | TLV-E-6 | 6-3140 | 9-3143 |
| 38 | 5979 | priority\_indicator | OPTIONAL\_IE | O | E- | TV-1 | 4 bit | 1 |
| 39 | 5998 | ran\_timing\_synchronization | OPTIONAL\_IE | O | 4B | TLV-4 | 1 | 3 |
| 40 | 6016 | extended\_ladn\_information | OPTIONAL\_IE | O | 78 | TLV-E-6 | 0-1784 | 3-1787 |
| 41 | 6032 | alternative\_nssai | OPTIONAL\_IE | O | 4C | TLV-4 | 0-144 | 2-146 |
| 42 | 6048 | s\_nssai\_location\_validity\_information | OPTIONAL\_IE | O | 7B | TLV-E-6 | 14-38608 | 17-38611 |
| 43 | 6064 | s\_nssai\_time\_validity\_information | OPTIONAL\_IE | O | 5B | TLV-4 | 21-255 | 23-257 |
| 44 | 6080 | discontinuous\_coverage\_maximum\_time\_offset | OPTIONAL\_IE | O | 4F | TLV-4 | 1 | 3 |
| 45 | 6096 | partially\_allowed\_nssai | OPTIONAL\_IE | O | 74 | TLV-E-6 | 0-805 | 3-808 |
| 46 | 6112 | partially\_rejected\_nssai | OPTIONAL\_IE | O | 7A | TLV-E-6 | 0-805 | 3-808 |
| 47 | 6128 | feature\_authorization\_indication | OPTIONAL\_IE | O | 5C | TLV-4 | 1-255 | 3-257 |
| 48 | 6144 | on\_demand\_nssai | OPTIONAL\_IE | O | 61 | TLV-4 | 3-208 | 5-210 |
| 49 | 6160 | access\_technology\_utilization\_control | OPTIONAL\_IE | O | 63 | TLV-4 | 0-3 | 2-5 |
| 50 | 6176 | updated\_lp\_wusps\_assistance\_information | OPTIONAL\_IE | O | 64 | TLV-4 | 0-1 | 2-3 |
| 51 | 6194 | lp\_wus\_status | OPTIONAL\_IE | O | 8- | TV-1 | 4 bit | 1 |

## ConfigurationUpdateComplete

[5GMM · L6218](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L6218) · 8.2.20.1.1 · 4 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 6235 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 6249 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 6267 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 6285 | message\_type | HEADER | M | — | V-3 | 1 | 1 |

## IdentityRequest

[5GMM · L6306](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L6306) · 8.2.21.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 6323 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 6337 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 6355 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 6373 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 6387 | identity\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 6404 | spare\_half\_octet\_2 | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |

## IdentityResponse

[5GMM · L6429](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L6429) · 8.2.22.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 6446 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 6460 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 6478 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 6496 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 6510 | mobile\_identity | MANDATORY\_IE | M | — | LV-E-6 | 1-65535 | 3-65537 |

## Notification

[5GMM · L6530](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L6530) · 8.2.23.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 6547 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 6561 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 6579 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 6597 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 6611 | access\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 6628 | spare\_half\_octet\_2 | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |

## NotificationResponse

[5GMM · L6653](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L6653) · 8.2.24.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 6670 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 6684 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 6702 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 6720 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 6734 | pdu\_session\_status | OPTIONAL\_IE | O | 50 | TLV-4 | 2-32 | 4-34 |

## SecurityModeCommand

[5GMM · L6759](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L6759) · 8.2.25.1.1 · 15 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 6777 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 6791 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 6809 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 6827 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 6841 | selected\_nas\_security\_algorithms | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 6854 | ng\_ksi | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 7 | 6871 | spare\_half\_octet\_2 | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 8 | 6889 | replayed\_ue\_security\_capabilities | MANDATORY\_IE | M | — | LV-4 | 2-8 | 3-9 |
| 9 | 6902 | imeisv\_request | OPTIONAL\_IE | O | E- | TV-1 | 4 bit | 1 |
| 10 | 6919 | selected\_eps\_nas\_security\_algorithms | OPTIONAL\_IE | O | 57 | TV-3 | 1 | 2 |
| 11 | 6937 | additional\_five\_g\_security\_information | OPTIONAL\_IE | O | 36 | TLV-4 | 1 | 3 |
| 12 | 6955 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 13 | 6973 | abba | OPTIONAL\_IE | O | 38 | TLV-4 | 2-255 | 4-257 |
| 14 | 6991 | replayed\_s1\_ue\_security\_capabilities | OPTIONAL\_IE | O | 19 | TLV-4 | 2-5 | 4-7 |
| 15 | 7009 | aun3\_device\_security\_key | OPTIONAL\_IE | O | 55 | TLV-4 | 34-255 | 36-257 |

## SecurityModeComplete

[5GMM · L7034](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7034) · 8.2.26.1.1 · 7 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 7051 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 7065 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 7083 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 7101 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 7115 | imeisv | OPTIONAL\_IE | O | 77 | TLV-E-6 | 9 | 12 |
| 6 | 7133 | nas\_message\_container | OPTIONAL\_IE | O | 71 | TLV-E-6 | 1-65535 | 4-65538 |
| 7 | 7151 | non\_imeisv\_pei | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-65535 | 7-65538 |

## SecurityModeReject

[5GMM · L7176](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7176) · 8.2.27.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 7193 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 7207 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 7225 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 7243 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 7257 | five\_gmm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |

## SecurityProtected5gsNasMessage

[5GMM · L7277](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7277) · 8.2.28.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 7313 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 7327 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 7345 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 7363 | message\_authentication\_code | HEADER | M | — | V-3 | 4 | 4 |
| 5 | 7377 | sequence\_number | HEADER | M | — | V-3 | 1 | 1 |
| 6 | 7391 | plain\_5gs\_nas\_message | MANDATORY\_IE | M | — | V-tail | 2-65535 | 2-65535 |

## FiveGmmStatus

[5GMM · L7412](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7412) · 8.2.29.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 7429 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 7443 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 7461 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 7479 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 7493 | five\_gmm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |

## ControlPlaneServiceRequest

[5GMM · L7513](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7513) · 8.2.30.1.1 · 18 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 7530 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 7544 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 7562 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 7580 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 7594 | control\_plane\_service\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 7611 | ng\_ksi | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 7 | 7628 | ciot\_small\_data\_container | OPTIONAL\_IE | O | 6F | TLV-4 | 2-255 | 4-257 |
| 8 | 7646 | payload\_container\_type | OPTIONAL\_IE | O | 8- | TV-1 | 4 bit | 1 |
| 9 | 7665 | payload\_container | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 10 | 7683 | pdu\_session\_id | OPTIONAL\_IE | C | 12 | TV-3 | 1 | 2 |
| 11 | 7701 | pdu\_session\_status | OPTIONAL\_IE | O | 50 | TLV-4 | 2-32 | 4-34 |
| 12 | 7719 | release\_assistance\_indication | OPTIONAL\_IE | O | F- | TV-1 | 4 bit | 1 |
| 13 | 7736 | uplink\_data\_status | OPTIONAL\_IE | O | 40 | TLV-4 | 2-32 | 4-34 |
| 14 | 7754 | nas\_message\_container | OPTIONAL\_IE | O | 71 | TLV-E-6 | 1-65535 | 4-65538 |
| 15 | 7772 | additional\_information | OPTIONAL\_IE | O | 24 | TLV-4 | 1-255 | 3-257 |
| 16 | 7790 | allowed\_pdu\_session\_status | OPTIONAL\_IE | O | 25 | TLV-4 | 2-32 | 4-34 |
| 17 | 7808 | ue\_request\_type | OPTIONAL\_IE | O | 29 | TLV-4 | 1 | 3 |
| 18 | 7826 | paging\_restriction | OPTIONAL\_IE | O | 28 | TLV-4 | 1-33 | 3-35 |

## NetworkSliceSpecificAuthenticationCommand

[5GMM · L7851](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7851) · 8.2.31.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 7868 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 7882 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 7900 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 7918 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 7932 | s\_nssai | MANDATORY\_IE | M | — | LV-4 | 1-4 | 2-5 |
| 6 | 7945 | eap\_message | MANDATORY\_IE | M | — | LV-E-6 | 4-1500 | 6-1502 |

## NetworkSliceSpecificAuthenticationComplete

[5GMM · L7965](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L7965) · 8.2.32.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 7982 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 7996 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 8014 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 8032 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 8046 | s\_nssai | MANDATORY\_IE | M | — | LV-4 | 1-4 | 2-5 |
| 6 | 8059 | eap\_message | MANDATORY\_IE | M | — | LV-E-6 | 4-1500 | 6-1502 |

## NetworkSliceSpecificAuthenticationResult

[5GMM · L8079](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L8079) · 8.2.33.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 8096 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 8110 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 8128 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 8146 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 8160 | s\_nssai | MANDATORY\_IE | M | — | LV-4 | 1-4 | 2-5 |
| 6 | 8173 | eap\_message | MANDATORY\_IE | M | — | LV-E-6 | 4-1500 | 6-1502 |

## RelayKeyRequest

[5GMM · L8193](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L8193) · 8.2.34.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 8210 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 8224 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 8242 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 8260 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 8274 | prti | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 8287 | relay\_key\_request\_parameters | MANDATORY\_IE | M | — | LV-4 | 21-65536 | 22-65537 |

## RelayKeyAccept

[5GMM · L8307](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L8307) · 8.2.35.1.1 · 7 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 8324 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 8338 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 8356 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 8374 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 8388 | prti | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 8401 | relay\_key\_response\_parameters | MANDATORY\_IE | M | — | LV-E-6 | 49-65535 | 51-65537 |
| 7 | 8414 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |

## RelayKeyReject

[5GMM · L8439](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L8439) · 8.2.36.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 8456 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 8470 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 8488 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 8506 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 8520 | prti | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 8533 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |

## RelayAuthenticationRequest

[5GMM · L8558](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L8558) · 8.2.37.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 8575 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 8589 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 8607 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 8625 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 8639 | prti | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 8652 | eap\_message | MANDATORY\_IE | M | — | LV-E-6 | 5-1501 | 7-1503 |

## RelayAuthenticationResponse

[5GMM · L8672](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gmm.proto#L8672) · 8.2.38.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 8689 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 8703 | security\_header\_type | HEADER | M | — | V-1 | 4 bit | 1/2 |
| 3 | 8721 | spare\_half\_octet | SPARE\_HALF\_OCTET | M | — | V-1 | 4 bit | 1/2 |
| 4 | 8739 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 8753 | prti | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 8766 | eap\_message | MANDATORY\_IE | M | — | LV-E-6 | 4-1500 | 6-1502 |

## PduSessionModificationRequest

[5GSM · L41](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L41) · 8.3.7.1.1 · 21 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 60 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 73 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 86 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 99 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 113 | five\_gsm\_capability | OPTIONAL\_IE | O | 28 | TLV-4 | 1-13 | 3-15 |
| 6 | 131 | five\_gsm\_cause | OPTIONAL\_IE | O | 59 | TV-3 | 1 | 2 |
| 7 | 146 | maximum\_number\_of\_supported\_packet\_filters | OPTIONAL\_IE | O | 55 | TV-3 | 2 | 3 |
| 8 | 163 | always\_on\_pdu\_session\_requested | OPTIONAL\_IE | O | B- | TV-1 | 4 bit | 1 |
| 9 | 182 | integrity\_protection\_maximum\_data\_rate | OPTIONAL\_IE | O | 13 | TV-3 | 2 | 3 |
| 10 | 199 | requested\_qos\_rules | OPTIONAL\_IE | O | 7A | TLV-E-6 | 4-65535 | 7-65538 |
| 11 | 217 | requested\_qos\_flow\_descriptions | OPTIONAL\_IE | O | 79 | TLV-E-6 | 3-65535 | 6-65538 |
| 12 | 235 | mapped\_eps\_bearer\_contexts | OPTIONAL\_IE | O | 75 | TLV-E-6 | 4-65535 | 7-65538 |
| 13 | 259 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 14 | 277 | port\_management\_information\_container | OPTIONAL\_IE | O | 74 | TLV-E-6 | 1-65535 | 4-65538 |
| 15 | 295 | ip\_header\_compression\_configuration | OPTIONAL\_IE | O | 66 | TLV-4 | 3-255 | 5-257 |
| 16 | 313 | ethernet\_header\_compression\_configuration | OPTIONAL\_IE | O | 1F | TLV-4 | 1 | 3 |
| 17 | 331 | requested\_mbs\_container | OPTIONAL\_IE | O | 70 | TLV-E-6 | 5-65535 | 8-65538 |
| 18 | 349 | service\_level\_aa\_container | OPTIONAL\_IE | O | 72 | TLV-E-6 | 1-65535 | 4-65538 |
| 19 | 367 | non\_3gpp\_delay\_budget | OPTIONAL\_IE | O | 73 | TLV-E-6 | 3-65535 | 6-65538 |
| 20 | 385 | ursp\_rule\_enforcement\_reports | OPTIONAL\_IE | O | 36 | TLV-4 | 2-255 | 4-257 |
| 21 | 403 | non\_3gpp\_device\_information | OPTIONAL\_IE | O | 7C | TLV-E-6 | 4-65535 | 7-65538 |

## PduSessionEstablishmentRequest

[5GSM · L495](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L495) · 8.3.1.1.1 · 23 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 512 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 526 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 540 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 554 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 568 | integrity\_protection\_maximum\_data\_rate | MANDATORY\_IE | M | — | V-3 | 2 | 2 |
| 6 | 581 | pdu\_session\_type | OPTIONAL\_IE | O | 9- | TV-1 | 4 bit | 1 |
| 7 | 600 | ssc\_mode | OPTIONAL\_IE | O | A- | TV-1 | 4 bit | 1 |
| 8 | 619 | five\_gsm\_capability | OPTIONAL\_IE | O | 28 | TLV-4 | 1-13 | 3-15 |
| 9 | 637 | maximum\_number\_of\_supported\_packet\_filters | OPTIONAL\_IE | O | 55 | TV-3 | 2 | 3 |
| 10 | 655 | always\_on\_pdu\_session\_requested | OPTIONAL\_IE | O | B- | TV-1 | 4 bit | 1 |
| 11 | 674 | sm\_pdu\_dn\_request\_container | OPTIONAL\_IE | O | 39 | TLV-4 | 1-253 | 3-255 |
| 12 | 692 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 13 | 710 | ip\_header\_compression\_configuration | OPTIONAL\_IE | O | 66 | TLV-4 | 3-255 | 5-257 |
| 14 | 728 | ds\_tt\_ethernet\_port\_mac\_address | OPTIONAL\_IE | O | 6E | TLV-4 | 6 | 8 |
| 15 | 746 | ue\_ds\_tt\_residence\_time | OPTIONAL\_IE | O | 6F | TLV-4 | 8 | 10 |
| 16 | 764 | port\_management\_information\_container | OPTIONAL\_IE | O | 74 | TLV-E-6 | 5-65535 | 8-65538 |
| 17 | 782 | ethernet\_header\_compression\_configuration | OPTIONAL\_IE | O | 1F | TLV-4 | 1 | 3 |
| 18 | 800 | suggested\_interface\_identifier | OPTIONAL\_IE | O | 29 | TLV-4 | 9 | 11 |
| 19 | 818 | service\_level\_aa\_container | OPTIONAL\_IE | O | 72 | TLV-E-6 | 1-65535 | 4-65538 |
| 20 | 836 | requested\_mbs\_container | OPTIONAL\_IE | O | 70 | TLV-E-6 | 5-65535 | 8-65538 |
| 21 | 854 | pdu\_session\_pair\_id | OPTIONAL\_IE | O | 34 | TLV-4 | 1 | 3 |
| 22 | 872 | rsn | OPTIONAL\_IE | O | 35 | TLV-4 | 1 | 3 |
| 23 | 890 | ursp\_rule\_enforcement\_reports | OPTIONAL\_IE | O | 36 | TLV-4 | 2-255 | 4-257 |

## PduSessionEstablishmentAccept

[5GSM · L915](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L915) · 8.3.2.1.1 · 29 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 932 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 946 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 960 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 974 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 988 | selected\_pdu\_session\_type | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 6 | 1005 | selected\_ssc\_mode | MANDATORY\_IE | M | — | V-1 | 4 bit | 1/2 |
| 7 | 1022 | authorized\_qos\_rules | MANDATORY\_IE | M | — | LV-E-6 | 4-65536 | 6-65538 |
| 8 | 1035 | session\_ambr | MANDATORY\_IE | M | — | LV-4 | 6 | 7 |
| 9 | 1048 | five\_gsm\_cause | OPTIONAL\_IE | O | 59 | TV-3 | 1 | 2 |
| 10 | 1066 | pdu\_address | OPTIONAL\_IE | O | 29 | TLV-4 | 5-29 | 7-31 |
| 11 | 1084 | rq\_timer\_value | OPTIONAL\_IE | O | 56 | TV-3 | 1 | 2 |
| 12 | 1102 | s\_nssai | OPTIONAL\_IE | O | 22 | TLV-4 | 1-8 | 3-10 |
| 13 | 1120 | always\_on\_pdu\_session\_indication | OPTIONAL\_IE | O | 8- | TV-1 | 4 bit | 1 |
| 14 | 1139 | mapped\_eps\_bearer\_contexts | OPTIONAL\_IE | O | 75 | TLV-E-6 | 4-65535 | 7-65538 |
| 15 | 1157 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 16 | 1175 | authorized\_qos\_flow\_descriptions | OPTIONAL\_IE | O | 79 | TLV-E-6 | 3-65535 | 6-65538 |
| 17 | 1193 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 18 | 1211 | dnn | OPTIONAL\_IE | O | 25 | TLV-4 | 1-100 | 3-102 |
| 19 | 1229 | five\_gsm\_network\_feature\_support | OPTIONAL\_IE | O | 17 | TLV-4 | 1-13 | 3-15 |
| 20 | 1247 | serving\_plmn\_rate\_control | OPTIONAL\_IE | O | 18 | TLV-4 | 2 | 4 |
| 21 | 1265 | atsss\_container | OPTIONAL\_IE | O | 77 | TLV-E-6 | 0-65535 | 3-65538 |
| 22 | 1283 | control\_plane\_only\_indication | OPTIONAL\_IE | O | C- | TV-1 | 4 bit | 1 |
| 23 | 1302 | ip\_header\_compression\_configuration | OPTIONAL\_IE | O | 66 | TLV-4 | 3-255 | 5-257 |
| 24 | 1320 | ethernet\_header\_compression\_configuration | OPTIONAL\_IE | O | 1F | TLV-4 | 1 | 3 |
| 25 | 1338 | service\_level\_aa\_container | OPTIONAL\_IE | O | 72 | TLV-E-6 | 1-65535 | 4-65538 |
| 26 | 1356 | received\_mbs\_container | OPTIONAL\_IE | O | 71 | TLV-E-6 | 6-65535 | 9-65538 |
| 27 | 1374 | n3qai | OPTIONAL\_IE | O | 70 | TLV-E-6 | 6-65535 | 9-65538 |
| 28 | 1392 | protocol\_description | OPTIONAL\_IE | O | 73 | TLV-E-6 | 3-65535 | 6-65538 |
| 29 | 1410 | ecn\_marking\_for\_l4s\_indication | OPTIONAL\_IE | O | 38 | TLV-4 | 0-255 | 2-257 |

## PduSessionEstablishmentReject

[5GSM · L1435](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L1435) · 8.3.3.1.1 · 13 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1452 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 1466 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 1480 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 1494 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 1508 | five\_gsm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 1521 | back\_off\_timer\_value | OPTIONAL\_IE | O | 37 | TLV-4 | 1 | 3 |
| 7 | 1539 | allowed\_ssc\_mode | OPTIONAL\_IE | O | F- | TV-1 | 4 bit | 1 |
| 8 | 1558 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 9 | 1576 | five\_gsm\_congestion\_re\_attempt\_indicator | OPTIONAL\_IE | O | 61 | TLV-4 | 1 | 3 |
| 10 | 1594 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 11 | 1612 | re\_attempt\_indicator | OPTIONAL\_IE | O | 1D | TLV-4 | 1 | 3 |
| 12 | 1630 | service\_level\_aa\_container | OPTIONAL\_IE | O | 72 | TLV-E-6 | 1-65535 | 4-65538 |
| 13 | 1648 | atsss\_container | OPTIONAL\_IE | O | 77 | TLV-E-6 | 0-65535 | 3-65538 |

## PduSessionAuthenticationCommand

[5GSM · L1673](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L1673) · 8.3.4.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1690 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 1704 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 1718 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 1732 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 1746 | eap\_message | MANDATORY\_IE | M | — | LV-E-6 | 4-1500 | 6-1502 |
| 6 | 1759 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |

## PduSessionAuthenticationComplete

[5GSM · L1784](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L1784) · 8.3.5.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1801 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 1815 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 1829 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 1843 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 1857 | eap\_message | MANDATORY\_IE | M | — | LV-E-6 | 4-1500 | 6-1502 |
| 6 | 1870 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |

## PduSessionAuthenticationResult

[5GSM · L1895](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L1895) · 8.3.6.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1912 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 1926 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 1940 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 1954 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 1968 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 6 | 1986 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |

## PduSessionModificationReject

[5GSM · L2011](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L2011) · 8.3.8.1.1 · 9 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2028 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 2042 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 2056 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 2070 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 2084 | five\_gsm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 2097 | back\_off\_timer\_value | OPTIONAL\_IE | O | 37 | TLV-4 | 1 | 3 |
| 7 | 2115 | five\_gsm\_congestion\_re\_attempt\_indicator | OPTIONAL\_IE | O | 61 | TLV-4 | 1 | 3 |
| 8 | 2133 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 9 | 2151 | re\_attempt\_indicator | OPTIONAL\_IE | O | 1D | TLV-4 | 1 | 3 |

## PduSessionModificationCommand

[5GSM · L2176](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L2176) · 8.3.9.1.1 · 23 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2194 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 2208 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 2222 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 2236 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 2250 | five\_gsm\_cause | OPTIONAL\_IE | O | 59 | TV-3 | 1 | 2 |
| 6 | 2268 | session\_ambr | OPTIONAL\_IE | O | 2A | TLV-4 | 6 | 8 |
| 7 | 2286 | rq\_timer\_value | OPTIONAL\_IE | O | 56 | TV-3 | 1 | 2 |
| 8 | 2304 | always\_on\_pdu\_session\_indication | OPTIONAL\_IE | O | 8- | TV-1 | 4 bit | 1 |
| 9 | 2323 | authorized\_qos\_rules | OPTIONAL\_IE | O | 7A | TLV-E-6 | 4-65535 | 7-65538 |
| 10 | 2341 | mapped\_eps\_bearer\_contexts | OPTIONAL\_IE | O | 75 | TLV-E-6 | 4-65535 | 7-65538 |
| 11 | 2365 | authorized\_qos\_flow\_descriptions | OPTIONAL\_IE | O | 79 | TLV-E-6 | 3-65535 | 6-65538 |
| 12 | 2383 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 13 | 2401 | atsss\_container | OPTIONAL\_IE | O | 77 | TLV-E-6 | 0-65535 | 3-65538 |
| 14 | 2419 | ip\_header\_compression\_configuration | OPTIONAL\_IE | O | 66 | TLV-4 | 3-255 | 5-257 |
| 15 | 2437 | port\_management\_information\_container | OPTIONAL\_IE | O | 74 | TLV-E-6 | 1-65535 | 4-65538 |
| 16 | 2455 | serving\_plmn\_rate\_control | OPTIONAL\_IE | O | 1E | TLV-4 | 2 | 4 |
| 17 | 2473 | ethernet\_header\_compression\_configuration | OPTIONAL\_IE | O | 1F | TLV-4 | 1 | 3 |
| 18 | 2491 | received\_mbs\_container | OPTIONAL\_IE | O | 71 | TLV-E-6 | 6-65535 | 9-65538 |
| 19 | 2509 | service\_level\_aa\_container | OPTIONAL\_IE | O | 72 | TLV-E-6 | 1-65535 | 4-65538 |
| 20 | 2527 | alternative\_s\_nssai | OPTIONAL\_IE | O | 5A | TLV-4 | 1-8 | 3-10 |
| 21 | 2545 | n3qai | OPTIONAL\_IE | O | 70 | TLV-E-6 | 6-65535 | 9-65538 |
| 22 | 2563 | protocol\_description | OPTIONAL\_IE | O | 73 | TLV-E-6 | 3-65535 | 6-65538 |
| 23 | 2581 | ecn\_marking\_for\_l4s\_indication | OPTIONAL\_IE | O | 38 | TLV-4 | 0-255 | 2-257 |

## PduSessionModificationComplete

[5GSM · L2606](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L2606) · 8.3.10.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2624 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 2638 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 2652 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 2666 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 2680 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 6 | 2698 | port\_management\_information\_container | OPTIONAL\_IE | O | 74 | TLV-E-6 | 1-65535 | 4-65538 |

## PduSessionModificationCommandReject

[5GSM · L2723](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L2723) · 8.3.11.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2740 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 2754 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 2768 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 2782 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 2796 | five\_gsm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 2809 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |

## PduSessionReleaseRequest

[5GSM · L2834](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L2834) · 8.3.12.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2851 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 2865 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 2879 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 2893 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 2907 | five\_gsm\_cause | OPTIONAL\_IE | O | 59 | TV-3 | 1 | 2 |
| 6 | 2923 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |

## PduSessionReleaseReject

[5GSM · L2948](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L2948) · 8.3.13.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2965 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 2979 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 2993 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 3007 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3021 | five\_gsm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 3034 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |

## PduSessionReleaseCommand

[5GSM · L3059](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3059) · 8.3.14.1.1 · 12 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3076 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3090 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 3104 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 3118 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3132 | five\_gsm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |
| 6 | 3145 | back\_off\_timer\_value | OPTIONAL\_IE | O | 37 | TLV-4 | 1 | 3 |
| 7 | 3161 | eap\_message | OPTIONAL\_IE | O | 78 | TLV-E-6 | 4-1500 | 7-1503 |
| 8 | 3179 | five\_gsm\_congestion\_re\_attempt\_indicator | OPTIONAL\_IE | O | 61 | TLV-4 | 1 | 3 |
| 9 | 3197 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |
| 10 | 3215 | access\_type | OPTIONAL\_IE | O | D- | TV-1 | 4 bit | 1 |
| 11 | 3234 | service\_level\_aa\_container | OPTIONAL\_IE | O | 72 | TLV-E-6 | 1-65535 | 4-65538 |
| 12 | 3252 | alternative\_s\_nssai | OPTIONAL\_IE | O | 5A | TLV-4 | 1-8 | 3-10 |

## PduSessionReleaseComplete

[5GSM · L3277](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3277) · 8.3.15.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3294 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3308 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 3322 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 3336 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3350 | five\_gsm\_cause | OPTIONAL\_IE | O | 59 | TV-3 | 1 | 2 |
| 6 | 3368 | extended\_protocol\_configuration\_options | OPTIONAL\_IE | O | 7B | TLV-E-6 | 1-65535 | 4-65538 |

## FiveGsmStatus

[5GSM · L3393](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3393) · 8.3.16.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3410 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3424 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 3438 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 3452 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3466 | five\_gsm\_cause | MANDATORY\_IE | M | — | V-3 | 1 | 1 |

## ServiceLevelAuthenticationCommand

[5GSM · L3486](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3486) · 8.3.17.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3503 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3517 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 3531 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 3545 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3559 | service\_level\_aa\_container | MANDATORY\_IE | M | — | LV-E-6 | 3-65536 | 5-65538 |

## ServiceLevelAuthenticationComplete

[5GSM · L3579](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3579) · 8.3.18.1.1 · 5 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3596 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3610 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 3624 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 3638 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3652 | service\_level\_aa\_container | MANDATORY\_IE | M | — | LV-E-6 | 3-65536 | 5-65538 |

## RemoteUeReport

[5GSM · L3672](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3672) · 8.3.19.1.1 · 6 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3689 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3703 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 3717 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 3731 | message\_type | HEADER | M | — | V-3 | 1 | 1 |
| 5 | 3745 | remote\_ue\_context\_connected | OPTIONAL\_IE | O | 76 | TLV-E-6 | 13-65535 | 16-65538 |
| 6 | 3763 | remote\_ue\_context\_disconnected | OPTIONAL\_IE | O | 70 | TLV-E-6 | 13-65535 | 16-65538 |

## RemoteUeReportResponse

[5GSM · L3788](https://github.com/odango-chan/ca-schemas/blob/73b5a7cba27c92217933cec87d414cf408812888/packages/ca/protocol/nas/v1/nas_5gsm.proto#L3788) · 8.3.20.1.1 · 4 行

| 序 | 源行 | 字段 | 角色 | 出现 | 主 IEI | 外框 | 值长 | 总长 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 3805 | extended\_protocol\_discriminator | HEADER | M | — | V-3 | 1 | 1 |
| 2 | 3819 | pdu\_session\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 3 | 3833 | procedure\_transaction\_identity | HEADER | M | — | V-3 | 1 | 1 |
| 4 | 3847 | message\_type | HEADER | M | — | V-3 | 1 | 1 |

## 无格式选项

| 消息或辅助类型 | 源行 | 字段 |
| --- | --- | --- |
| PduSessionModificationRequest | 427 | unknown\_information\_elements |
| UnknownInformationElement | 444 | iei |
| UnknownInformationElement | 448 | iei\_width\_bits |
| UnknownInformationElement | 453 | format |
| UnknownInformationElement | 458 | length |
| UnknownInformationElement | 462 | value |
| UnknownInformationElement | 469 | value\_bit\_offset |
| UnknownInformationElement | 474 | wire\_position |
| UnknownInformationElements | 482 | elements |
