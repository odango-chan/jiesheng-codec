"""Release 19 review editions for NAS delegates. No floating lookups at load."""
# These are concrete comparison editions, not claims about the latest release.
# Keep multi-owner, application and unidentified cases explicit. Ownership
# does not authorize execution of a foreign codec or interpretation of bytes.
SOURCES = {
    "23.003": ("19.8.0",
        "https://www.etsi.org/deliver/etsi_ts/123000_123099/123003/19.08.00_60/ts_123003v190800p.pdf"),
    "23.032": ("19.0.0",
        "https://www.etsi.org/deliver/etsi_ts/123000_123099/123032/19.00.00_60/ts_123032v190000p.pdf"),
    "23.122": ("19.7.0",
        "https://www.etsi.org/deliver/etsi_ts/123100_123199/123122/19.07.00_60/ts_123122v190700p.pdf"),
    "23.501": ("19.9.0",
        "https://www.etsi.org/deliver/etsi_ts/123500_123599/123501/19.09.00_60/ts_123501v190900p.pdf"),
    "24.007": ("19.5.0",
        "https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf"),
    "24.008": ("19.5.0",
        "https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf"),
    "24.011": ("19.0.0",
        "https://www.etsi.org/deliver/etsi_ts/124000_124099/124011/19.00.00_60/ts_124011v190000p.pdf"),
    "24.193": ("19.6.0",
        "https://www.etsi.org/deliver/etsi_ts/124100_124199/124193/19.06.00_60/ts_124193v190600p.pdf"),
    "24.301": ("19.8.0",
        "https://www.etsi.org/deliver/etsi_ts/124300_124399/124301/19.08.00_60/ts_124301v190800p.pdf"),
    "24.501": ("19.6.2",
        "https://itecspec.com/3gpp/rel-19/24.501/s/2"),
    "24.502": ("19.4.0",
        "https://www.etsi.org/deliver/etsi_ts/124500_124599/124502/19.04.00_60/ts_124502v190400p.pdf"),
    "24.526": ("19.4.0",
        "https://www.etsi.org/deliver/etsi_ts/124500_124599/124526/19.04.00_60/ts_124526v190400p.pdf"),
    "24.539": ("19.3.0",
        "https://itecspec.com/3gpp/rel-19/24.539/s/8"),
    "24.554": ("19.5.0",
        "https://itecspec.com/3gpp/rel-19/24.554/s/11.3.33"),
    "24.572": ("19.6.0",
        "https://www.etsi.org/deliver/etsi_ts/124500_124599/124572/19.06.00_60/ts_124572v190600p.pdf"),
    "31.102": ("19.6.0",
        "https://www.etsi.org/deliver/etsi_ts/131100_131199/131102/19.06.00_60/ts_131102v190600p.pdf"),
    "31.115": ("19.0.0",
        "https://www.etsi.org/deliver/etsi_ts/131100_131199/131115/19.00.00_60/ts_131115v190000p.pdf"),
    "33.246": ("19.0.0",
        "https://www.etsi.org/deliver/etsi_ts/133200_133299/133246/19.00.00_60/ts_133246v190000p.pdf"),
    "33.501": ("19.7.0",
        "https://www.etsi.org/deliver/etsi_ts/133500_133599/133501/19.07.00_60/ts_133501v190700p.pdf"),
    "33.503": ("19.2.0",
        "https://www.etsi.org/deliver/etsi_ts/133500_133599/133503/19.02.00_60/ts_133503v190200p.pdf"),
    "36.323": ("19.0.0",
        "https://www.etsi.org/deliver/etsi_ts/136300_136399/136323/19.00.00_60/ts_136323v190000p.pdf"),
    "38.413": ("19.4.0",
        "https://www.etsi.org/deliver/etsi_ts/138400_138499/138413/19.04.00_60/ts_138413v190400p.pdf"),
}

# Group original rule identities, never infer ownership by parsing prose.
GROUPS = {
    "33.501": (
        "R-DELEGATED-ABBA",
        "R-5GMM-SOR-MAC-IAUSF",
        "R-5GMM-SOR-COUNTER",
        "R-5GMM-SOR-MAC-IUE",
        "R-5GMM-UPU-MAC-IAUSF",
        "R-5GMM-UPU-COUNTER",
        "R-5GMM-UPU-MAC-IUE",
        "R-DELEGATED-AUN3-DEVICE-SECURITY-KEY-CONTENT",
    ),
    "24.008": (
        "R-DELEGATED-AUTHENTICATION_FAILURE_PARAMETER",
        "R-DELEGATED-AUTHENTICATION_PARAMETER_AUTN",
        "R-DELEGATED-AUTHENTICATION_PARAMETER_RAND",
        "R-5GMM-CIPHERING-DATA-SET-VALIDITY-START-TIME",
        "R-DELEGATED-DAYLIGHT_SAVING_TIME",
        "R-DELEGATED-EMERGENCY_NUMBER_LIST",
        "R-DELEGATED-EXTENDED_DRX_PARAMETERS",
        "R-DELEGATED-IMEISV_REQUEST",
        "R-DELEGATED-MOBILE_STATION_CLASSMARK2",
        "R-DELEGATED-NETWORK_NAME",
        "R-DELEGATED-NON3GPP_NW_PROVIDED_POLICIES",
        "R-DELEGATED-PLMN_LIST",
        "R-5GMM-SOR-CMCI-TIMER-VALUE",
        "R-DELEGATED-SUPPORTED_CODEC_LIST",
        "R-DELEGATED-TIME_ZONE",
        "R-DELEGATED-TIME_ZONE_AND_TIME",
        "R-DELEGATED-REGISTRATION-WAIT-RANGE",
        "R-DELEGATED-PLMN-IDENTITY",
        "R-DELEGATED-MBS-START-TIME",
        "R-DELEGATED-MBS-BACK-OFF-TIMER",
        "R-DELEGATED-GPRS_TIMER",
        "R-DELEGATED-GPRS_TIMER2",
        "R-DELEGATED-GPRS_TIMER3",
    ),
    "24.301": (
        "R-DELEGATED-AUTHENTICATION_RESPONSE_PARAMETER",
        "R-DELEGATED-EPS_BEARER_CONTEXT_STATUS",
        "R-DELEGATED-EPS-NAS-MESSAGE-CONTAINER",
        "R-DELEGATED-EPS_NAS_SECURITY_ALGORITHMS",
        "R-DELEGATED-EXTENDED_EMERGENCY_NUMBER_LIST",
        "R-DELEGATED-RELEASE_ASSISTANCE_INDICATION",
        "R-DELEGATED-S1_UE_NETWORK_CAPABILITY",
        "R-DELEGATED-S1_UE_SECURITY_CAPABILITY",
        "R-DELEGATED-WUS_ASSISTANCE_INFORMATION",
        "R-DELEGATED-UE_REQUEST_TYPE",
        "R-DELEGATED-SLICE-DEREGISTRATION-INACTIVITY-TIMER",
        "R-DELEGATED-ACCESS_TECHNOLOGY_UTILIZATION_CONTROL",
        "R-DELEGATED-SERVING_PLMN_RATE_CONTROL",
        "R-DELEGATED-TIME_DURATION",
        "R-DELEGATED-UNAVAILABILITY_INFORMATION",
        "R-DELEGATED-UNAVAILABILITY_CONFIGURATION",
    ),
    "24.501": (
        "R-DELEGATED-NAS-MESSAGE-CONTAINER",
        "R-5GMM-PAYLOAD-CONTAINER-OPTIONAL-IE-VALUE",
        "R-DELEGATED-REMOTE-UE-ID-MOBILE-IDENTITY",
        "R-DELEGATED-MBS-TAI-LIST",
    ),
    "RFC9562": (
        "R-5GMM-ODACD-OS-ID-VALUE",
    ),
    "APPLICATION": (
        "R-5GMM-ODACD-OS-APP-ID-VALUE",
        "R-DELEGATED-SERVICE-LEVEL-AA-PAYLOAD",
        "R-DELEGATED-ECS-UPPER-LAYER-INFORMATION",
        "R-DELEGATED-ADDITIONAL-INFORMATION",
    ),
    "SELECTOR 24.501 24.011 24.301 24.572": (
        "R-5GMM-PAYLOAD-CONTAINER-DELEGATED-CONTENT",
    ),
    "SELECTOR": (
        "R-5GMM-PAYLOAD-CONTAINER-ENTRY-CONTENTS",
    ),
    "24.007": (
        "R-DELEGATED-PDU-SESSION-IDENTITY-2",
    ),
    "31.115 23.122": (
        "R-5GMM-SOR-SECURED-PACKET",
    ),
    "31.102": (
        "R-5GMM-SOR-PLMN-ID",
        "R-5GMM-SOR-ACCESS-TECH-ID",
    ),
    "23.003": (
        "R-5GMM-SOR-NID-VALUE",
        "R-DELEGATED-UE-RADIO-CAPABILITY-ID",
        "R-5GMM-EXT-CAG-CAG-ID-DELEGATED",
        "R-5GMM-N3IWF-FQDN-DELEGATED",
        "R-DELEGATED-TMGI",
        "R-DELEGATED-FQDN",
        "R-DELEGATED-NON-3GPP-DEVICE-ID",
        "R-DELEGATED-REMOTE-UE-ID-NAI",
        "R-DELEGATED-ECS-FQDN",
        "R-DELEGATED-DNN",
        "R-DELEGATED-SNSSAI-SST",
        "R-DELEGATED-SNSSAI-SD",
    ),
    "24.526": (
        "R-5GMM-SOR-TIME-PERIOD",
        "R-5GMM-EXT-CAG-TIME-PERIOD-DELEGATED",
        "R-DELEGATED-URSP-CC-ID-VALUE",
    ),
    "23.032": (
        "R-5GMM-SOR-GAD-SHAPE-DESCRIPTION",
        "R-DELEGATED-ECS-GEOGRAPHICAL-SERVICE-AREA",
    ),
    "31.115": (
        "R-5GMM-UPU-SECURED-PACKET",
    ),
    "24.502": (
        "R-DELEGATED-NID",
        "R-5GMM-SNPN-LIST-NID-DELEGATED",
        "R-DELEGATED-N3QAI-TS24502-PARAMETER-CONTENTS",
    ),
    "24.554": (
        "R-5GMM-RELAYKEY-REQUEST-RELAY-SERVICE-CODE-DELEGATED",
        "R-5GMM-RELAYKEY-REQUEST-NONCE-1-DELEGATED",
        "R-5GMM-RELAYKEY-RESPONSE-NONCE-2-DELEGATED",
        "R-DELEGATED-REMOTE-UE-HPLMN-ID",
    ),
    "33.503 23.003 RFC7542": (
        "R-5GMM-RELAYKEY-REQUEST-CP-PRUK-ID-DELEGATED",
        "R-5GMM-RELAYKEY-RESPONSE-CP-PRUK-ID-DELEGATED",
    ),
    "33.503": (
        "R-5GMM-RELAYKEY-RESPONSE-KEY-DELEGATED",
        "R-DELEGATED-REMOTE-UE-ID-PRUK",
    ),
    "IEEE802.11": (
        "R-5GMM-TNAN-SSID-DELEGATED",
    ),
    "TYPE6_UNKNOWN": (
        "R-DELEGATED-UNKNOWN-TYPE-6-IE",
    ),
    "36.323": (
        "R-DELEGATED-IPHC-MAX-CID",
    ),
    "23.501 RFC5795": (
        "R-DELEGATED-IPHC-CONTAINER",
    ),
    "24.539": (
        "R-DELEGATED-PORT-MGMT-CONTAINER",
    ),
    "SELECTOR RFC1661 RFC1334 RFC1994 RFC1332": (
        "R-DELEGATED-PCO-UNIT-CONTENTS",
    ),
    "UNKNOWN": (
        "R-DELEGATED-UNKNOWN-EPCO-CONTAINER",
        "R-DELEGATED-UNKNOWN-QOS-FLOW-PARAM",
        "R-DELEGATED-UNKNOWN-SERVICE-LEVEL-AA-PARAM",
    ),
    "24.301 24.008": (
        "R-DELEGATED-EPS-PARAMETER-CONTENTS",
    ),
    "INCOMPLETE": (
        "R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT",
    ),
    "23.003 24.008 E.212": (
        "R-DELEGATED-TMGI-MCC-MNC",
    ),
    "IEEE802.1Q-2022": (
        "R-DELEGATED-VLAN-TAG-ID",
    ),
    "RFC7542": (
        "R-DELEGATED-SM-PDU-DN-REQUEST-CONTAINER",
    ),
    "24.193": (
        "R-DELEGATED-ATSSS-CONTAINER",
    ),
    "IEEE1588-2019": (
        "R-DELEGATED-UE-DS-TT-RESIDENCE-TIME",
    ),
    "38.413": (
        "R-DELEGATED-NR-CELL-ID",
    ),
    "24.008 23.003": (
        "R-DELEGATED-NR-CGI-MCC-MNC",
    ),
    "33.246": (
        "R-DELEGATED-MBS-KEY-DOMAIN-ID",
        "R-DELEGATED-MBS-MSK-ID",
        "R-DELEGATED-MBS-MSK",
        "R-DELEGATED-MBS-MTK-ID",
        "R-DELEGATED-MBS-ENCRYPTED-MTK",
    ),
    "RFC3748": (
        "R-DELEGATED-EAP-MESSAGE",
    ),
}
OWNERS = {r: group.split() for group, keys in GROUPS.items() for r in keys}
assert sum(map(len, GROUPS.values())) == len(OWNERS) == 115

# For these groups, the v8 primary reference lacks a concrete edition.
# Keep secondary references in the audit export and original source text.
PIN = {r: "3GPP TS "+owners[0]+" V"+SOURCES[owners[0]][0]
       for r, owners in OWNERS.items() if owners[0] in SOURCES
       and owners[0] not in {"24.501", "24.007", "24.008", "23.003", "23.032"}}
PIN.update({r: "3GPP TS "+key+" V"+SOURCES[key][0] for key, ids in {
    "24.008": (
        "R-5GMM-SOR-CMCI-TIMER-VALUE",
    ),
    "23.003": (
        "R-5GMM-SOR-NID-VALUE",
        "R-5GMM-EXT-CAG-CAG-ID-DELEGATED",
        "R-5GMM-N3IWF-FQDN-DELEGATED",
        "R-DELEGATED-REMOTE-UE-ID-NAI",
        "R-DELEGATED-ECS-FQDN",
    ),
    "23.032": (
        "R-DELEGATED-ECS-GEOGRAPHICAL-SERVICE-AREA",
    ),
}.items() for r in ids})
assert len(PIN) == 60

# Application selectors and mixed standards retain separate owners in the
# ledger. Keep concrete secondary sources in the compiled hand-off as well.
for _id, _owners in OWNERS.items():
    if _id in PIN and len(_owners) > 1:
        PIN[_id] += " / "+" / ".join(
            ("3GPP TS "+key+" V"+SOURCES[key][0]) if key in SOURCES else key
            for key in _owners[1:])


# Pin the undated IEEE reference and the secondary ITU assignment reference.
# These are edition choices, not proof of SSID semantics or a PLMN assignment.
EXTERNAL = {
    "IEEE802.11": ("IEEE Std 802.11-2024", "https://standards.ieee.org/standard/802_11-2024.html"),
    "E.212": ("ITU-T Rec. E.212 (06/2024)", "https://www.itu.int/rec/T-REC-E.212-202406-I/en"),
}
PIN["R-5GMM-TNAN-SSID-DELEGATED"] = EXTERNAL["IEEE802.11"][0]
PIN["R-DELEGATED-TMGI-MCC-MNC"] = (
    "3GPP TS 23.003 V19.8.0 / 3GPP TS 24.008 V19.5.0 / " + EXTERNAL["E.212"][0] + " Annex A")
assert len(PIN) == 62


def inventory(before, after, references):
    """Link all pins to actual descriptor fields. Never assert foreign validation."""
    records = []
    refs = {}
    for path, rule in references:
        refs.setdefault(rule, []).append(path)
    if refs.keys() != OWNERS.keys() or sum(map(len, refs.values())) != 123:
        raise ValueError("delegate references do not match editions")
    for key, owners in sorted(OWNERS.items()):
        src, dst = before[key].delegated, after[key].delegated
        if not dst.value_domain_delegated or not src.value_domain_delegated:
            raise ValueError("owner bypass: "+key)
        if key in PIN and dst.specification != PIN[key]:
            raise ValueError("wrong delegate edition: "+key)
        if (key == "R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT") == dst.boundary_known:
            raise ValueError("unexpected boundary status: "+key)
        records.append(dict(id=key, fields=sorted(refs[key]), source=src.specification,
                            profile=dst.specification, clause=dst.clause, reference=before[key].spec_ref,
                            owners=owners, boundary=dst.DESCRIPTOR.fields_by_name["boundary"].enum_type
                            .values_by_number[dst.boundary].name, width=dst.fixed_octets or None,
                            framing_known=dst.boundary_known, full_value_validation=False))
    return dict(editions={k:dict(version=v, reference=url) for k,(v,url) in SOURCES.items()},
                external_editions={k:dict(version=v, reference=url) for k,(v,url) in EXTERNAL.items()},
                delegates=records)
