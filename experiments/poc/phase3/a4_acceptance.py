"""NAS A4 acceptance witnesses. No production codec or live peer is invoked."""
import json
from copy import deepcopy


def bounds(ie):
    return ie.value_min_octets, ie.value_max_octets


def owners(a):
    ledger = json.loads((a.home / "delegates.json").read_text())
    rows = a.prior("delegated-structure-registry-v8.csv")
    refs = [(r["message"]+"."+r["field"], r["rule_id"]) for r in rows]
    actual = [(p, r["id"]) for r in ledger["delegates"] for p in r["fields"]]
    assert sorted(actual) == sorted(refs) and len(set(actual)) == 123
    assert len(ledger["delegates"]) == 115 and len(ledger["editions"]) == 22
    assert {k: v["version"] for k, v in ledger["external_editions"].items()} == {
        "IEEE802.11": "IEEE Std 802.11-2024", "E.212": "ITU-T Rec. E.212 (06/2024)"}
    for path, key in actual:
        assert a.fact(*path.split(".")).delegation_rule_id == key
    editions = a.delta.editions
    def reject(refs, **changes):
        dst = a.rules.copy()
        dst[a.delta.DURATION] = r = deepcopy(dst[a.delta.DURATION])
        for key, value in changes.items():
            setattr(r.delegated, key, value)
        try:
            editions.inventory(a.rules, dst, refs)
        except ValueError:
            return
        raise AssertionError(changes)
    editions.inventory(a.rules, a.rules, refs)
    reject(refs[:-1])
    reject(refs, specification="unversioned")
    reject(refs, value_domain_delegated=False)

    # Owner V extents, independent of T and L. These are envelope checks.
    groups = {
        (1, 1): "DaylightSavingTime EpsNasSecurityAlgorithms ImeisvRequest Non3gppNwProvidedPolicies "
                "ReleaseAssistanceIndication TimeZone WusAssistanceInformation UeRequestType "
                "GprsTimer GprsTimer2 GprsTimer3",
        (2, 2): "EpsBearerContextStatus ServingPlmnRateControl",
        (3, 3): "MobileStationClassmark2 TimeDuration",
        (6, 6): "Nid", (7, 7): "TimeZoneAndTime",
        (14, 14): "AuthenticationFailureParameter",
        (16, 16): "AuthenticationParameterAutn AuthenticationParameterRand AuthenticationResponseParameter",
        (3, 48): "EmergencyNumberList", (4, 65535): "ExtendedEmergencyNumberList",
        (1, 2): "ExtendedDrxParameters", (1, 255): "NetworkName", (3, 45): "PlmnList",
        (2, 13): "S1UeNetworkCapability", (2, 5): "S1UeSecurityCapability",
        (3, 255): "SupportedCodecList", (0, 3): "AccessTechnologyUtilizationControl",
        (1, 7): "UnavailabilityInformation UnavailabilityConfiguration",
    }
    for expected, names in groups.items():
        for name in names.split():
            assert bounds(a.ies[".ca.protocol.nas.v1."+name]) == expected, name
    psi = a.fact("PduSessionIdentity2", "pdu_session_identity_2_value")
    assert (psi.bit_width, psi.value_min, psi.value_max) == (8, 0, 15)
    # TS 24.008 10.5.6.13, TS 23.003. Only MNC digit 3 admits the F filler.
    digits = "mcc_digit_1 mcc_digit_2 mcc_digit_3 mnc_digit_3 mnc_digit_1 mnc_digit_2".split()
    slots = [a.fact("PlmnIdentity", n) for n in digits]
    for i, f in enumerate(slots):
        assert (f.bit_octet, f.bit_msb, f.bit_width) == (1+i//2, 4+4*(i%2), 4)
    def bcd(raw):
        ds = [(raw[f.bit_octet-1] >> (f.bit_msb-f.bit_width)) & 15 for f in slots]
        return all(n < 10 or (i == 3 and n == 15) for i, n in enumerate(ds))
    assert bcd(bytes.fromhex("00f110")) and bcd(bytes.fromhex("001110"))
    assert not bcd(bytes.fromhex("00a110")) and not bcd(bytes.fromhex("00f1f0"))
    cid = a.fact("IpHeaderCompressionConfiguration", "max_cid")
    assert (cid.bit_width, cid.value_min, cid.value_max) == (16, 1, 16383)
    names = ("sst", "sd", "mapped_hplmn_sst", "mapped_hplmn_sd")
    sn = [a.fact("Snssai", n) for n in names]
    assert [(f.bit_octet, f.bit_width) for f in sn] == [(1, 8), (2, 24), (5, 8), (6, 24)]
    for raw, expected in [("01ffffff02000000", (1, 0xffffff, 2, 0)),
                          ("0100000002fffffe", (1, 0, 2, 0xfffffe))]:
        v = bytes.fromhex(raw)
        assert tuple(int.from_bytes(v[f.bit_octet-1:f.bit_octet-1+f.bit_width//8], "big")
                     for f in sn) == expected
    print("A4 owners: 115/123, three handoff mutations rejected,",
          sum(len(names.split()) for names in groups.values()), "IE envelopes, PSI, PLMN, MAX_CID and mapped SD")


def unavailability(a):
    cfg = a.fact("RegistrationAccept", "unavailability_configuration")
    nxt = a.fact("RegistrationAccept", "feature_authorization_indication")
    assert (cfg.iei, cfg.length_indicator, bounds(cfg), nxt.iei) == (60, 1, (1, 7), 92)
    assert nxt.encoding_order == cfg.encoding_order+1
    unit = a.rules[a.delta.DURATION].delegated.fixed_octets
    # 24.301 9.9.3.69 and .70. Extra octets cannot move the next IE backwards.
    for name, masks in (("UnavailabilityInformation", (8, 16)), ("UnavailabilityConfiguration", (2, 4))):
        lo, hi = bounds(a.ies[".ca.protocol.nas.v1."+name])
        lengths = [lo+unit*sum(bool(x & mask) for mask in masks) for x in range(256)]
        assert set(lengths) == {1, 4, hi} == {1, 4, 7}
        if name == "UnavailabilityConfiguration":
            def receive(frame):
                end = 2+frame[1]
                if end > len(frame) or not frame[1]:
                    return a.recover(cfg, end, len(frame), "ENTRY_SHORT")
                if frame[1] < lengths[frame[2]]:
                    return a.recover(cfg, end, len(frame), "ENTRY_SHORT")
                return frame[2:2+lengths[frame[2]]], frame[end:]
            tail = bytes([nxt.iei, 1, 0])
            for x, n in enumerate(lengths):
                v = bytes([x])+bytes.fromhex("000001ffffff")[:n-1]
                frame = bytes([cfg.iei, n])+v
                assert receive(frame+tail) == (v, tail)
                assert receive(frame[:-1]) == ("STOP", None)
                assert receive(bytes([cfg.iei, n-1])+v[:-1]+tail) == ("OMIT", n+1)
                assert receive(bytes([cfg.iei, n+1])+v+b"\x5c"+tail) == (v, tail)
    print("A4 duration: 512 flag shapes, 3C exact / cut / omit / surplus before 5C")


def container(a):
    outer = a.fact("RegistrationAccept", "registration_accept_type_6_ie_container")
    nxt = a.fact("RegistrationAccept", "ran_timing_synchronization")
    assert (outer.iei, outer.length_indicator, outer.value_min_octets, nxt.iei) == (125, 2, 3, 75)
    assert nxt.encoding_order == outer.encoding_order+1
    entry = "Type6IeContainerEntry"
    assert [a.fact(entry, n).bit_width for n in ("iei", "length")] == [8, 16]
    policy = a.rules[a.delta.UNKNOWN6].delegated
    assert policy.unknown_receive_only and list(policy.comprehension_required_iei) == [126, 127]
    names = ("extended_ladn_information", "snssai_location_validity_information",
             "partially_allowed_nssai", "partially_rejected_nssai")
    arms = {a.fact(entry, n).discriminator: bounds(a.ies[a.field(entry, n).type_name]) for n in names}
    assert list(arms) == [1, 2, 3, 4] and arms[2][0] == 14 and arms[3] == arms[4] == (0, 805)
    # The two use sites carry the same value type, with distinct TLV-E limits.
    arm = a.fact(entry, names[0])
    update = a.fact("ConfigurationUpdateCommand", names[0])
    assert a.field(entry, names[0]).type_name == a.field("ConfigurationUpdateCommand", names[0]).type_name
    assert arms[1] == bounds(update) == (0, 1784) and update.iei == 0x78
    assert a.uses("Type6IeContainer") == {("RegistrationAccept", "registration_accept_type_6_ie_container")}
    arms[1] = bounds(arm)
    assert arms[1] == (12, 1784)
    for size in range(1786):
        for limits, minimum in ((arms[1], 15), (bounds(update), 3)):
            assert (limits[0] <= size <= limits[1]) == (minimum <= size+3 <= 1787)
    def tlv(tag, v=b""):
        return bytes([tag])+len(v).to_bytes(2, "big")+v
    def rx(raw, limit=10):
        end = 3+int.from_bytes(raw[1:3], "big")
        if end > len(raw):
            return a.recover(outer, end, len(raw), "ENTRY_SHORT")
        pos, seen, result = 3, set(), []
        while pos+3 <= end:
            tag = raw[pos]
            n = int.from_bytes(raw[pos+1:pos+3], "big")
            pos += 3+n
            if pos > end:
                break
            if not limit:
                return a.recover(outer, end, len(raw), "BUDGET")
            limit -= 1
            if tag in policy.comprehension_required_iei:
                return "ESCALATE", None
            if tag not in arms or tag in seen or (seen and tag < max(seen)):
                continue
            seen.add(tag)
            lo, hi = arms[tag]
            if lo <= n <= hi:
                result.append(tag)
        return result, raw[end:]
    tail = bytes([nxt.iei, 1, 0])
    def wrap(v):
        return tlv(outer.iei, v)+tail
    ok = tlv(3)+tlv(70, tlv(126)+tail)+tlv(3)+tlv(4)
    for residue in (b"", b"\x02", b"\x02\x00", b"\x02\x00\x03\x01"):
        assert rx(wrap(ok+residue)) == ([3, 4], tail)
    assert rx(wrap(tlv(2)+tlv(2, bytes(14))+ok)) == ([3, 4], tail)
    # Admission by extent only. Child semantics are checked separately.
    assert rx(wrap(tlv(1))) == ([], tail)
    for size in (0, 11, 12, 13, 1784, 1785):
        expected = [1, 3] if 12 <= size <= 1784 else [3]
        assert rx(wrap(tlv(1, bytes(size))+tlv(3))) == (expected, tail)
    assert rx(wrap(tlv(1)+tlv(1, bytes(13))+tlv(3))) == ([3], tail)
    print("P07 7D/01 vs 78: 3572 framing comparisons, local ignore and successor preservation")
    assert rx(wrap(tlv(4)+tlv(3))) == ([4], tail)
    for tag in (126, 127):
        assert rx(wrap(ok+tlv(tag))) == ("ESCALATE", None)
    assert rx(wrap(ok), 2) == ("BUDGET", None)
    assert rx(tlv(outer.iei, ok)[:-1]) == ("STOP", None)
    print("A4 composite: 7D/4B malformed first, duplicate, order, embedded tag, residue, 7E/7F, cut, budget")
    return rx


def transport(a):
    dl = "DlNasTransport"
    assert a.messages[dl].options.Extensions[a.rc.MESSAGE].message_type_code == 104
    route, cause = [a.fact(dl, n) for n in ("additional_information", "five_gmm_cause")]
    assert (route.iei, route.length_indicator, bounds(route), cause.iei, bounds(cause)) == (36, 1, (1, 255), 88, (1, 1))
    assert a.enums["FiveGmmCauseValue"]["FIVE_GMM_CAUSE_USER_PLANE_POSITIONING_NOT_AUTHORIZED"] == 94
    guard, = a.rules[route.condition_rule_id].condition.bindings
    assert guard.scope == a.rc.NAS_CONDITION_SCOPE_ENCODE
    # Conservative supported send subset. A supplied route is a procedure
    # precondition, its bytes are never inferred from the return cause.
    def m3_options(route_value):
        if 11 in guard.expression.operand.integer_values and not route_value:
            return None
        if not route.value_min_octets <= len(route_value) <= route.value_max_octets:
            return None
        return bytes([route.iei, len(route_value)])+route_value+bytes([cause.iei, 94])
    assert set(guard.expression.operand.integer_values) == {3, 11, 12}
    assert all(m3_options(x) is None for x in (None, b"", bytes(256)))
    assert m3_options(b"\x01") == bytes.fromhex("240101585e")
    enums = a.enums["PayloadContainerOptionalIeType"]
    assert [enums["PAYLOAD_CONTAINER_OPTIONAL_IE_TYPE_"+n] for n in
            ("ADDITIONAL_INFORMATION", "5GMM_CAUSE")] == [route.iei, cause.iei]
    assert [a.fact("PayloadContainerOptionalIe", n).bit_width for n in
            ("type_of_optional_ie", "length_of_optional_ie")] == [8, 8]
    assert [a.fact("PayloadContainerEntry", n).bit_width for n in
            ("length_of_entry", "number_of_optional_ies", "payload_container_type")] == [16, 4, 4]

    def classify(raw, count=None):
        # One UPP-CMI value, never inherit options from a sibling or parent.
        seen, fields, pos = set(), {}, 0
        while (count > 0 if count is not None else pos < len(raw)):
            if pos >= len(raw):
                return "cut"
            tag = raw[pos]
            pos += 1
            if count is not None or tag != cause.iei:
                if pos >= len(raw):
                    return "cut"
                n = raw[pos]
                pos += 1
            else:
                n = 1
            if count is not None:
                count -= 1
            if pos+n > len(raw):
                return "cut"
            if tag not in seen and tag in (route.iei, cause.iei):
                seen.add(tag)
                if (tag == route.iei and n) or (tag == cause.iei and n == 1):
                    fields[tag] = raw[pos:pos+n]
            pos += n
        if count is not None and pos >= len(raw):
            return "cut"  # this witness requires a nonempty payload
        if fields.get(cause.iei) == b"\x5e":
            return "notify-94"
        if cause.iei in fields:
            return "other"
        return "m2-candidate" if route.iei in fields else "no-route"

    def entries(raw):
        results = []
        while raw:
            n = int.from_bytes(raw[:2], "big")
            if not n or n+2 > len(raw) or raw[2] & 15 != 11:
                return "cut"
            result = classify(raw[3:2+n], raw[2] >> 4)
            if result == "cut":
                return "cut"
            results.append(result)
            raw = raw[2+n:]
        return results

    r, bad, c = bytes.fromhex("240101"), bytes.fromhex("2400"), bytes.fromhex("585e")
    for prefix in (b"", r, bad, bad+r, r+r):
        assert classify(prefix+c) == "notify-94"
    assert classify(m3_options(bytes(255))) == "notify-94"
    assert classify(r) == "m2-candidate" and classify(bad+r) == "no-route"
    assert classify(c+b"\x58\x5a") == "notify-94" and classify(b"\x58\x5a"+c) == "other"
    assert classify(b"\x24\x03"+c) == "cut"
    def entry(*opts):
        v = bytes([len(opts)*16+11])+b"".join(opts)+b"\xaa"
        return len(v).to_bytes(2, "big")+v
    stream = entry(r)+entry()+entry(b"\x7e\x01\x00", bad, r, b"\x58\x01\x5e")
    assert entries(stream) == ["m2-candidate", "no-route", "notify-94"]
    assert entries(stream[:-1]) == entries(entry(b"\x24\x04")+entry(r)) == "cut"
    print("A4 m3: send-only guard, 94 with/without route, malformed/duplicate and three isolated entries")


def relay(a):
    name = "RelayKeyRequest"
    msg = a.messages[name].options.Extensions[a.rc.MESSAGE]
    f = a.fact(name, "relay_key_request_parameters")
    assert (msg.extended_protocol_discriminator, msg.message_type_code) == (126, 105)
    assert (f.format, f.length_indicator, bounds(f)) == (a.v8.NAS_IE_FORMAT_LV, 1, (21, 255))
    assert bounds(a.ies[a.field(name, "relay_key_request_parameters").type_name]) == (21, 65535)
    assert [a.fact("RelayKeyRequestParameters", n).bit_width for n in
            ("relay_service_code", "nonce_1", "ue_id_type")] == [24, 128, 1]
    assert a.fact("RelayKeySuciUeId", "length").bit_width == 16
    # Isolated complete message. Peer width is a test parameter, never inferred from data.
    header = bytes.fromhex("7e006901")
    def project(raw, width):
        if not raw.startswith(header):
            return None
        n = int.from_bytes(raw[4:4+width], "big")
        v = raw[4+width:]
        if n != len(v) or not f.value_min_octets <= n <= f.value_max_octets:
            return None
        if v[19] & 1:
            return "NAI", v[20:]
        if len(v) < 23 or int.from_bytes(v[20:22], "big") != n-22 or v[22] & 7 != 1:
            return None
        return "SUCI", v[22:]
    suci = bytes.fromhex("0100f110ffff00002143")
    nai = b"rid1.pid0123456789abcdef@prose-cp.5gc.mnc001.mcc001.3gppnetwork.org"
    for kind, raw, expected in [(0, len(suci).to_bytes(2, "big")+suci, ("SUCI", suci)), (1, nai, ("NAI", nai))]:
        v = bytes(19)+bytes([kind])+raw
        frame = header+bytes([len(v)])+v
        assert project(frame, f.length_indicator) == expected
        assert project(frame, 2) is None
        assert project(header+b"\0"+frame[4:], f.length_indicator) is None
        assert project(frame[:-1], f.length_indicator) is None
    assert project(header+b"\x1e"+bytes(20)+b"\0\x07"+suci[:8], 1) is None
    print("A4 Relay: synthetic LV SUCI/CP-PRUK framing, incompatible peer widths, no live interoperability claim")


def run(a):
    owners(a)
    unavailability(a)
    rx = container(a)
    transport(a)
    relay(a)
    return rx
