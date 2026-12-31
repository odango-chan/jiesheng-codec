"""A4 delta for open TS lengths and selected direction/recovery obligations."""
from collections import Counter

# TS 24.501 V19.6.2 clause, IE, number of open rows, LI octets, minimum
# *total* length in the tagged IE clause, explicit numeric maximum if given.
# A dash leaves the bound to the occurrence, reference or content rules.
# NetworkName and SupportedCodecList use 24.008 §§10.5.3.5a / 10.5.4.32.
OPEN = """
3.10 Abba 3 1 4 257
3.107 Aun3DeviceSecurityKey 1 1 36 -
3.18A CagInformationList 5 2 3 -
3.86 ExtendedCagInformationList 5 2 3 -
3.35 NetworkName 2 1 3 -
3.83 ListOfPlmnsToBeUsedInDisasterCondition 2 1 2 -
3.68 UeRadioCapabilityId 3 1 - -
2.1 AdditionalInformation 3 1 3 -
3.33 NasMessageContainer 5 2 - -
3.4 FiveGsMobileIdentity 4 2 4 -
4.36 N3qai 2 2 9 65538
4.39 ProtocolDescription 2 2 6 -
4.38 UrspRuleEnforcementReports 2 1 4 -
4.37 Non3gppDelayBudget 1 2 8 65538
4.41 Non3gppDeviceInformation 1 2 7 -
3.18C CipheringKeyData 1 2 34 2675
3.51 SorTransparentContainer 1 2 20 -
3.93 N3iwfIdentifier 1 1 7 -
3.94 TnanInformation 1 1 3 -
3.24 EpsNasMessageContainer 1 2 - -
3.51A SupportedCodecList 1 1 5 -
"""


def open_lengths(a):
    rows = [r for r in a.prior("schema-fields-v8.csv") if r["table_check"] == "OPEN_MAX"]
    groups = Counter()
    for r in rows:
        v = a.fact(*r["field_path"].split("."))
        groups[a.rules[v.condition_rule_id].readiness if v.condition_rule_id else None] += 1
    assert groups == {None: 14, a.rc.NAS_RULE_READINESS_SEMANTIC_ONLY: 30,
                      a.rc.NAS_RULE_READINESS_EXECUTABLE: 3}
    expected = {}
    for line in OPEN.strip().splitlines():
        clause, name, count, width, lo, hi = line.split()
        expected[name] = ("9.11."+clause, int(count), int(width), lo, hi)
    assert len(expected) == 21 and len(rows) == 47
    assert Counter(r["type"] for r in rows) == {name: row[1] for name, row in expected.items()}
    wider, narrower, higher, limits = set(), set(), set(), {}
    widths = Counter()
    for r in rows:
        path = r["field_path"]
        m, f = path.split(".")
        x = a.fact(m, f)
        ie = a.ies[a.field(m, f).type_name]
        clause, _, width, lo, hi = expected[r["type"]]
        assert clause == ie.clause == r["ts_type_clause"] and x.length_indicator == width
        assert x.value_max_octets == (1 << (8*width))-1
        widths[width] += 1
        if lo != "-":
            minimum = int(lo)-1-width
            if minimum > x.value_min_octets:
                narrower.add(path)
            if minimum < x.value_min_octets:
                higher.add(path)
        if hi != "-":
            limits[path] = int(hi)-1-width
            if limits[path] < x.value_max_octets:
                wider.add(path)
    assert widths == {1: 19, 2: 28} and len(limits) == 7
    assert narrower == {"PduSessionModificationRequest.non_3gpp_delay_budget",
                        "RegistrationAccept.ciphering_key_data"}
    assert higher == {"DeregistrationRequestUeOriginating.five_gs_mobile_identity",
                      "RegistrationRequest.five_gs_mobile_identity", "SecurityModeComplete.non_imeisv_pei"}
    assert wider == {"RegistrationAccept.ciphering_key_data"}
    assert limits[next(iter(wider))] == 2672
    print("A4 open lengths: 47 uses / 21 IE clauses, 19 short and 28 extended,",
          "7 explicit numeric maxima, 1 tighter, 2 send minima and 3 narrower uses")


def selected(a):
    # Reconnect #28's P09 counterexample to the current SEND declaration.
    m = "PduSessionEstablishmentRequest"
    k = "suggested_interface_identifier"
    use = a.fact(m, k)
    successor = a.fact(m, "service_level_aa_container")
    assert (use.iei, use.value_min_octets, use.value_max_octets) == (41, 9, 9)
    assert (successor.iei, successor.encoding_order) == (114, use.encoding_order+1)
    row, = a.field(m, k).options.Extensions[a.rc.SEND]
    assert (row.selector, row.code, list(row.present), list(row.absent), row.clear) == (
        "pdu_session_type_value", 2, ["pdu_address_ipv6"], ["smf_ipv6_link_local_address"], "si6lla")
    flag = a.fact("PduAddress", row.clear)
    assert (flag.bit_octet, flag.bit_msb, flag.bit_width) == (1, 4, 1)
    for h in (2, 10):
        wire = bytes([use.iei, 9, h])+bytes(range(1, 9))+bytes.fromhex("720001a1")
        assert (wire[2] & 7) == row.code
        assert (wire[2] & (1 << (flag.bit_msb-1)) == 0) == (h == 2)
        assert wire[2+wire[1]] == successor.iei
    # No inversion of the SEND row into a receive recovery rule.
    assert not a.field("PduSessionEstablishmentAccept", "pdu_address").options.Extensions[a.rc.SEND]

    # §9.11.3.94. One flag octet, an optional TNGF size/value and an SSID
    # size/value. The explicit 32-octet maximum survives external delegation.
    length = a.fact("TnanInformation", "ssid_length")
    assert length.value_max == 32 and length.value_source == "derived"
    assert a.rules[a.fact("TnanInformation", "ssid").delegation_rule_id].delegated.boundary_known
    limit = a.fact("RegistrationReject", "tnan_information").value_max_octets
    assert limit == 255
    for tngf, ssid, fits in [(0, 33, False), (220, 32, True), (221, 32, False)]:
        assert (ssid <= length.value_max and 3+tngf+ssid <= limit) == fits
    # §9.11.3.83. Do not silently round a partial PLMN down.
    key = a.fact("ListOfPlmnsToBeUsedInDisasterCondition", "plmn_ids").element_layout_rule_id
    layout = a.rules[key].element_layout
    assert layout.element_message.endswith(".PlmnIdentity")
    bits = sum(a.fact("PlmnIdentity", s.field).bit_width for s in layout.steps if s.field)
    assert bits == 24
    for owner, name in a.uses("ListOfPlmnsToBeUsedInDisasterCondition"):
        maximum = a.fact(owner, name).value_max_octets
        assert [n for n in range(maximum+1) if (8*n) % bits == 0] == list(range(0, 256, 3))
    # §9.11.3.107. Reuse the key content's bounds without assuming that
    # every length is valid in the delegated domain.
    n = a.fact("Aun3DeviceSecurityKey", "length_of_key_content")
    assert (n.value_min, n.value_max, n.bit_width) == (32, 253, 8)
    assert (n.value_min+2, n.value_max+2) == (34, 255)
    print("A4 selected: P09 flag and AA successor, TNAN joint limit, PLMN stride, AUN3 nested width")


def conflicts(a):
    # Explicit conflict IDs remain on the generated types. A structural
    # projection must not erase these or silently enforce a SEND policy on RX.
    def checked(m, f, tag, conflict):
        use = a.fact(m, f)
        ie = a.ies[a.field(m, f).type_name]
        assert (use.iei, use.length_indicator, use.presence) == (tag, 2, 2)
        assert a.rules[use.condition_rule_id].readiness == a.rc.NAS_RULE_READINESS_SEMANTIC_ONLY
        assert conflict in {c.id for c in ie.spec_conflicts if c.validator_treatment == 2}
        return use

    dl = checked("RegistrationAccept", "ciphering_key_data", 116, "C-9.11.3.18C-CIPHERING-KEY-DATA-MAX-LENGTH")
    ul = checked("PduSessionModificationRequest", "non_3gpp_delay_budget", 115,
                 "C-NON-3GPP-DELAY-BUDGET-MIN-LENGTH")
    assert (dl.value_min_octets, ul.value_min_octets) == (30, 3)
    assert a.fact("CipheringDataSet", "c0_length").bit_octet == 19
    assert a.fact("CipheringDataSet", "length_of_tais_list").value_max == 112
    # Directional cuts and complete data-set boundaries are checked in a4_lengths.
    next_ie = a.fact("RegistrationAccept", "cag_information_list")
    assert (next_ie.iei, next_ie.value_min_octets, next_ie.encoding_order) == (117, 0, dl.encoding_order+1)
    assert not any(x.iei == 70 or any(y.iei == 70 for y in x.alternate_iei)
                   for d in a.messages["RegistrationAccept"].field if (x := a.fact("RegistrationAccept", d.name)))
    # §§7.6.1, 7.6.3, 7.7.1: bounded local omission, first occurrence
    # and an unknown non-comprehension-required IE. No value-domain claim.
    def observe(buf):
        pos, seen, events = 0, set(), []
        while pos < len(buf):
            tag = buf[pos]
            assert tag in (dl.iei, next_ie.iei, 70)
            width = 1 if tag == 70 else 2
            start = pos+1+width
            end = start+int.from_bytes(buf[pos+1:start], "big")
            if end > len(buf):
                return None
            if tag == 70:
                action = "IGNORE"
            elif tag in seen:
                action = "DUPLICATE"
            elif tag == dl.iei and end-start < 30:
                assert a.recover(dl, end, len(buf), "ENTRY_SHORT") == ("OMIT", end)
                action = "OMIT"
            else:
                action = "BOUND"
            seen.add(tag)
            events.append((action, end))
            pos = end
        return events

    tail = bytes.fromhex("460174750000")
    block = bytes.fromhex("74001f")+bytes(31)
    assert observe(block+block+tail) == [("BOUND", 34), ("DUPLICATE", 68), ("IGNORE", 71), ("BOUND", 74)]
    assert observe(bytes.fromhex("74000100")+tail) == [("OMIT", 4), ("IGNORE", 7), ("BOUND", 10)]
    assert observe(block+block+tail[:-1]) is None
    assert observe(block+bytes.fromhex("460574750000")) is None
    assert observe(bytes.fromhex("740020")+bytes(31)) is None
    print("A4 conflicts: DL 74/46/75, three parent truncations")


def routing(a):
    # #28 presence rows 109/114/122, only the three executable open-length uses.
    rc = a.rc
    cases = 0
    dl7 = {}
    for owner, required in (("UlNasTransport", {3, 12}), ("DlNasTransport", {3, 11, 12}),
                            ("ControlPlaneServiceRequest", set())):
        use = a.fact(owner, "additional_information")
        assert (use.presence, use.iei) == (2, 36)
        b, = a.rules[use.condition_rule_id].condition.bindings
        assert b.field.message == "ca.protocol.nas.v1."+owner
        assert b.scope == rc.NAS_CONDITION_SCOPE_ENCODE
        cp = owner == "ControlPlaneServiceRequest"
        if cp:
            assert a.fact(owner, "payload_container_type").presence == 2
            guard, test = b.expression.all_of.operands
            assert guard.operand.kind == rc.NAS_CONDITION_OPERAND_KIND_FIELD_PRESENCE
            assert guard.operand.operator == rc.NAS_CONDITION_OPERATOR_PRESENT
            assert guard.operand.field.message == b.field.message
            assert guard.operand.field.field == "payload_container_type"
            op = test.operand
            assert op.operator == rc.NAS_CONDITION_OPERATOR_EQUALS
            assert b.presence_relation == rc.NAS_CONDITION_PRESENCE_RELATION_NECESSARY_ONLY
        else:
            op = b.expression.operand
            assert op.operator == rc.NAS_CONDITION_OPERATOR_IN
            assert b.presence_relation == rc.NAS_CONDITION_PRESENCE_RELATION_SUFFICIENT_ONLY
        assert op.field.message == "ca.protocol.nas.v1.PayloadContainerType"
        assert op.field.field == "payload_container_type_value"
        assert a.fact("PayloadContainerType", op.field.field).bit_width == 4
        for key in list(range(16))+([None] if cp else []):
            # Project the independent send relation only. Other guards and
            # reserved codepoints may still exclude a case.
            hit = key is not None and key in op.integer_values
            for present in (False, True):
                actual = (not present or hit) if cp else (not hit or present)
                want = (not present or key == 7) if cp else (key not in required or present)
                assert actual == want
                if owner == "DlNasTransport" and key == 7:
                    dl7[present] = actual
                cases += 1
    # Two identical wire selectors with different procedure obligations.
    # §5.4.5.3.2 k, note 3. The common check must accept both shapes.
    assert cases == 98
    assert dl7 == {False: True, True: True}
    route = b"\x01\x23"
    for endpoint, value, expected in (
        ("AMF", None, True), ("AMF", route, False),
        ("LMF", None, False), ("LMF", route, True), ("LMF", b"\x01\x24", False),
    ):
        # The supplied route is procedure evidence, never a codec argument.
        procedure = value is None if endpoint == "AMF" else value == route
        assert (dl7[value is not None] and procedure) == expected
    print("A4 routing: 14 unbound, 30 semantic, 3 executable sites, 98 send projections, no O-field RX guard")


def transport(a):
    # Check only the pending reverse implications of #28 rows 108/113/121.
    # Other IE syntax, reserved codes and stateful decisions precede or
    # follow this projection and are not admitted by it.
    rc = a.rc
    kinds = a.enums["PayloadContainerTypeValue"]
    assert [kinds["PAYLOAD_CONTAINER_TYPE_"+key] for key in (
        "N1_SM_INFORMATION", "CIOT_USER_DATA_CONTAINER", "UPP_CMI_CONTAINER",
        "MULTIPLE_PAYLOADS")] == [1, 8, 11, 15]
    missing, unproved, cp_absent = [], [], []
    for owner, triggers in (("UlNasTransport", {1, 8}), ("DlNasTransport", {1, 8}),
                            ("ControlPlaneServiceRequest", {8})):
        f = a.fact(owner, "pdu_session_id")
        assert (f.presence, f.iei, f.format) == (3, 0x12, 3)
        b, = a.rules[f.condition_rule_id].condition.bindings
        assert b.field.message == "ca.protocol.nas.v1."+owner and b.field.field == "pdu_session_id"
        assert b.scope == rc.NAS_CONDITION_SCOPE_BOTH
        assert b.presence_relation == rc.NAS_CONDITION_PRESENCE_RELATION_SUFFICIENT_ONLY
        cp = owner == "ControlPlaneServiceRequest"
        assert a.fact(owner, "payload_container_type").presence == (2 if cp else 1)
        if cp:
            guard, test = b.expression.all_of.operands
            assert guard.operand.kind == rc.NAS_CONDITION_OPERAND_KIND_FIELD_PRESENCE
            assert guard.operand.operator == rc.NAS_CONDITION_OPERATOR_PRESENT
            assert guard.operand.field.message == b.field.message
            assert guard.operand.field.field == "payload_container_type"
            assert a.field(owner, "ciot_small_data_container").type_name.endswith(".CiotSmallDataContainer")
            op = test.operand
            assert op.operator == rc.NAS_CONDITION_OPERATOR_EQUALS
        else:
            op = b.expression.operand
            assert op.operator == rc.NAS_CONDITION_OPERATOR_IN
        assert op.kind == rc.NAS_CONDITION_OPERAND_KIND_FIELD_VALUE
        assert op.field.message == "ca.protocol.nas.v1.PayloadContainerType"
        assert op.field.field == "payload_container_type_value" and set(op.integer_values) == triggers
        for key in list(range(16))+([None] if cp else []):
            for present in (False, True):
                need = key is not None and key in op.integer_values
                send_reject = need and not present
                rx_error = "missing" if need and not present else None
                assert send_reject == (key in triggers and not present)
                assert rx_error == ("missing" if key in triggers and not present else None)
                if key is None:
                    cp_absent.append((send_reject, rx_error))
                elif rx_error:
                    missing.append((owner, key))
                elif present and not need:
                    unproved.append((owner, key))
    assert cp_absent == [(False, None)]*2
    assert len(missing) == 5 and len(unproved) == 43
    assert sum(k not in (0, 13, 14) for _, k in unproved) == 34

    # TS 24.501 §§8.2.11.3/.4 and 5.4.5.3.2/.3. The cause selects
    # a procedure outcome, not a reverse O-field presence check.
    dl = "DlNasTransport"
    cause = a.fact(dl, "five_gmm_cause")
    assert (cause.iei, cause.presence, cause.format) == (0x58, 2, 3)
    assert a.rules[cause.condition_rule_id].readiness == rc.NAS_RULE_READINESS_SEMANTIC_ONLY
    assert a.enums["FiveGmmCauseValue"]["FIVE_GMM_CAUSE_USER_PLANE_POSITIONING_NOT_AUTHORIZED"] == 94
    send, = a.rules[a.fact(dl, "additional_information").condition_rule_id].condition.bindings
    assert send.scope == rc.NAS_CONDITION_SCOPE_ENCODE and 11 in send.expression.operand.integer_values

    def indication(code, route):
        if code == 94:
            return "not-authorized"
        if code is None and route is not None:
            return "forward", route
        return "outside-witness"

    route = b"\x01"
    assert indication(None, route) == ("forward", route)
    assert indication(None, None) == "outside-witness"
    assert indication(94, route) == indication(94, None) == "not-authorized"
    assert indication(93, route) == "outside-witness"
    print("A4 transport: three C sites, five missing triggers, 43 unsupported converse inferences,",
          "two absent outer type cases, UPP-CMI m2/m3")


def tagged(a):
    # Project only seq, target and source rule from #28 presence-audit-v8.csv
    # (76a9f9b9). No repetition of the historical procedure survey.
    rc = a.rc
    expected = """
93 PduSessionEstablishmentAccept.pdu_address R-PDUSESSESTACC-PDU-ADDRESS
94 PduSessionEstablishmentReject.back_off_timer_value R-PDUSESSESTREJ-BACK-OFF-TIMER-VALUE
95 PduSessionEstablishmentReject.allowed_ssc_mode R-PDUSESSESTREJ-ALLOWED-SSC-MODE
96 PduSessionEstablishmentReject.five_gsm_congestion_re_attempt_indicator R-PDUSESSESTREJ-FIVE-GSM-CONGESTION-RE-ATTEMPT-INDICATOR
97 PduSessionEstablishmentReject.re_attempt_indicator R-PDUSESSESTREJ-RE-ATTEMPT-INDICATOR
98 PduSessionModificationReject.back_off_timer_value R-PDUSESSMODREJ-BACK-OFF-TIMER-VALUE
99 PduSessionModificationReject.five_gsm_congestion_re_attempt_indicator R-PDUSESSMODREJ-FIVE-GSM-CONGESTION-RE-ATTEMPT-INDICATOR
100 PduSessionModificationReject.re_attempt_indicator R-PDUSESSMODREJ-RE-ATTEMPT-INDICATOR
101 PduSessionReleaseCommand.five_gsm_congestion_re_attempt_indicator R-PDUSESSRELCMD-FIVE-GSM-CONGESTION-RE-ATTEMPT-INDICATOR
102 RegistrationRequest.five_gmm_capability R-REGREQ-FIVE-GMM-CAPABILITY
103 RegistrationRequest.ue_security_capability R-REGREQ-UE-SECURITY-CAPABILITY
104 RegistrationRequest.payload_container_type R-REGREQ-PAYLOAD-CONTAINER-TYPE
105 RegistrationRequest.requested_t3512_value R-REGREQ-REQUESTED-T3512-VALUE
106 RegistrationReject.lower_bound_timer_value R-REGREJ-LOWER-BOUND-TIMER-VALUE
107 RegistrationReject.extended_five_gmm_cause R-REGREJ-EXTENDED-FIVE-GMM-CAUSE
108 UlNasTransport.pdu_session_id R-ULNASTRANSPORT-PDU-SESSION-ID
109 UlNasTransport.additional_information R-ULNASTRANSPORT-ADDITIONAL-INFORMATION
110 UlNasTransport.ma_pdu_session_information R-ULNASTRANSPORT-MA-PDU-SESSION-INFORMATION
111 UlNasTransport.non_3gpp_access_path_switching_indication R-ULNASTRANSPORT-NON-3GPP-ACCESS-PATH-SWITCHING-INDICATION
112 UlNasTransport.payload_container_information R-ULNASTRANSPORT-PAYLOAD-CONTAINER-INFORMATION
113 DlNasTransport.pdu_session_id R-DLNASTRANSPORT-PDU-SESSION-ID
114 DlNasTransport.additional_information R-DLNASTRANSPORT-ADDITIONAL-INFORMATION
115 DlNasTransport.back_off_timer_value R-DLNASTRANSPORT-BACK-OFF-TIMER-VALUE
116 DlNasTransport.lower_bound_timer_value R-DLNASTRANSPORT-LOWER-BOUND-TIMER-VALUE
117 DeregistrationRequestUeTerminated.lower_bound_timer_value R-DEREGREQUETERM-LOWER-BOUND-TIMER-VALUE
118 ServiceReject.lower_bound_timer_value R-SERVICEREJ-LOWER-BOUND-TIMER-VALUE
119 SecurityModeCommand.replayed_s1_ue_security_capabilities R-SECMODECMD-REPLAYED-S1-UE-SECURITY-CAPABILITIES
120 ControlPlaneServiceRequest.payload_container_type R-CPSERVICEREQ-PAYLOAD-CONTAINER-TYPE
121 ControlPlaneServiceRequest.pdu_session_id R-CPSERVICEREQ-PDU-SESSION-ID
122 ControlPlaneServiceRequest.additional_information R-CPSERVICEREQ-ADDITIONAL-INFORMATION
"""
    sites = {}
    for line in expected.strip().splitlines():
        row, path, key = line.split()
        sites[path] = int(row), key
    seen = set()
    for m in a.messages.values():
        if not m.options.HasExtension(rc.MESSAGE):
            continue
        for d in m.field:
            f = a.fact(m.name, d.name)
            if not f.HasField("iei") or not f.condition_rule_id:
                continue
            r = a.rules[f.condition_rule_id]
            if r.readiness != rc.NAS_RULE_READINESS_EXECUTABLE:
                continue
            path = m.name+"."+d.name
            row, key = sites[path]
            assert key == r.id
            b, = r.condition.bindings
            assert b.field.message+"."+b.field.field == "ca.protocol.nas.v1."+path
            if row in (108, 113, 121):
                assert f.presence == 3 and b.scope == rc.NAS_CONDITION_SCOPE_BOTH
            else:
                assert f.presence == 2 and b.scope == rc.NAS_CONDITION_SCOPE_ENCODE
            seen.add(path)
    assert seen == sites.keys() and len(seen) == 30

    def binding(row):
        key, = [k for i,k in sites.values() if i == row]
        b, = a.rules[key].condition.bindings
        assert b.presence_relation == rc.NAS_CONDITION_PRESENCE_RELATION_NECESSARY_ONLY
        return b.expression

    codes = a.enums["FiveGsmCauseValue"]
    def match(op, code):
        assert op.field.message.endswith(".FiveGsmCause") and op.field.field == "cause"
        assert op.operator in (rc.NAS_CONDITION_OPERATOR_IN, rc.NAS_CONDITION_OPERATOR_NOT_IN)
        return (code in {codes[v] for v in op.enum_values}) == (op.operator == rc.NAS_CONDITION_OPERATOR_IN)

    def paired(expr, timer, code):
        has, test = (x.operand for x in expr.all_of.operands)
        assert has.field.field == "back_off_timer_value"
        assert has.operator in (rc.NAS_CONDITION_OPERATOR_PRESENT, rc.NAS_CONDITION_OPERATOR_ABSENT)
        return (timer == (has.operator == rc.NAS_CONDITION_OPERATOR_PRESENT)) and match(test, code)

    ordinary, special = binding(97).any_of.operands
    timerless = {50, 51, 57, 58, 61}
    congestion = {26, 67, 69}
    for code in range(256):
        for timer in (False, True):
            a1 = paired(ordinary, timer, code)
            a2 = paired(special, timer, code)
            assert a1 == (timer and code not in {26, 28, 39, 46, 54, 67, 68, 69} | timerless)
            assert a2 == (not timer and code in timerless)
            assert not (a1 and a2)
            if code in timerless:
                assert not match(binding(94).operand, code)
            assert paired(binding(100), timer, code) == (
                timer and code not in {26, 37, 44, 45, 46, 59, 67, 69, 83, 84, 87})
        assert match(binding(98).operand, code) == (code not in {37, 44, 45, 46, 59, 83, 84, 87})
    for code in congestion:
        for high, emergency, allowed in ((False, False, True), (True, False, False),
                                        (False, True, False), (True, True, False)):
            assert (match(binding(98).operand, code) and not high and not emergency) == allowed
    print("A4 tagged: 27 O send-only and 3 C positive triggers, timerless 5, congestion 3,",
          "paired timer guards, 12 procedure projections")

    return sites


def run(a):
    open_lengths(a)
    selected(a)
    routing(a)
    transport(a)
    sites = tagged(a)
    conflicts(a)
    return sites
