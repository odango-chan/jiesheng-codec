"""Compare selected Release 19 requirements to the actual RC1 author output.

This test projects lengths, guards, and field locations. It never runs a Codec.
A known discrepancy is an expected finding, never a conformance pass.
"""
import json
import sys
from pathlib import Path

if not __debug__:
    raise RuntimeError("checks require assertions")

home = Path(sys.argv[1]).resolve()
sys.path[:0] = [str(Path(__file__).resolve().parents[1] / "nas-rc1"),
                str(home / "original"), str(home / "bootstrap")]
import build
from nascodec.v1 import nas_options_pb2 as v8
import nas_rc1_pb2 as rc

files = build.read(home / "python.pb")
index = build.bindings(files, rc.MODULE)
ies = build.types(files, rc.IE)
trace = json.loads((home / "sources.json").read_text())
rules = {r.id: r for r in files["nas_rules.proto"].options.Extensions[rc.MODULE].rules}
messages = {m.name: m for f in files.values() for m in f.message_type}
enums = {e.name: {v.name: v.number for v in e.value}
         for f in files.values() for e in f.enum_type}


def field(owner, name):
    d, = [d for d in messages[owner].field if d.name == name]
    return d


def fact(owner, name):
    d, pos = next((d, j) for d, j in build.slots(messages[owner]) if d.name == name)
    key = "ca.protocol.nas.v1." + owner + "." + name
    return build.expand(d.options, pos, ies.get(d.type_name), rc, v8, trace[key], key, index)


def uses(type_name):
    return {(m.name, d.name) for m in messages.values() if m.options.HasExtension(rc.MESSAGE)
            for d in m.field if d.type_name == ".ca.protocol.nas.v1." + type_name}


def condition(owner, name):
    rule = rules[fact(owner, name).condition_rule_id]
    b, = [b for b in rule.condition.bindings if b.field.message == "ca.protocol.nas.v1." + owner
          and b.field.field == name]
    assert b.scope == v8.NAS_CONDITION_SCOPE_BOTH
    assert b.presence_relation == v8.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
    return b.expression


def check_pair(owner, low, high, octet):
    a, b = fact(owner, low), fact(owner, high)
    assert [(m.bit_octet, m.bit_msb, m.bit_width) for m in (a, b)] == [
        (octet, 4, 4), (octet, 8, 4)]


def abba():
    # Independent TS 24.501 tables 8.2.1, 8.2.3, 8.2.25 and 9.11.3.10.
    sites = {"AuthenticationRequest": b"", "AuthenticationResult": b"\x38",
             "SecurityModeCommand": b"\x38"}
    assert uses("Abba") == {(m, "abba") for m in sites}
    assert rules[fact("Abba", "value").delegation_rule_id].delegated.boundary_known
    check_pair("AuthenticationRequest", "ng_ksi", "spare_half_octet_2", 4)
    key = fact("NasKeySetIdentifier", "nas_key_set_identifier")
    tsc = fact("NasKeySetIdentifier", "tsc")
    assert (key.bit_msb, key.bit_width, tsc.bit_msb, tsc.bit_width) == (3, 3, 4, 1)
    for owner, tag in sites.items():
        a = fact(owner, "abba")
        assert a.presence == (v8.NAS_IE_PRESENCE_OPTIONAL if tag else v8.NAS_IE_PRESENCE_MANDATORY)
        assert a.format == (v8.NAS_IE_FORMAT_TLV if tag else v8.NAS_IE_FORMAT_LV)
        assert a.length_indicator == v8.NAS_LENGTH_INDICATOR_ONE_OCTET
        if tag:
            assert a.iei == tag[0] and a.iei_width_bits == 8
            assert rules[a.condition_rule_id].readiness == v8.NAS_RULE_READINESS_SEMANTIC_ONLY
        else:
            assert not a.HasField("iei")
        assert (a.value_min_octets, a.value_max_octets) == (2, 255)
        # Compare local reception including raw value and cursor, not just size.
        def received(window):
            p = int(a.HasField("iei"))
            if len(window) <= p or (p and window[0] != a.iei):
                return None
            n = window[p]
            end = p + 1 + n
            if not a.value_min_octets <= n <= a.value_max_octets or end > len(window):
                return None
            return window[p+1:end], end

        for n in range(256):
            value = bytes(range(n))
            frame = tag + bytes([n]) + value
            packet = frame + b"\x21"
            expected = (value, len(frame)) if 2 <= n <= 255 else None
            assert received(packet) == expected
            assert received(packet[:len(frame)-1]) is None
        assert received(tag + b"\x02\x00\x00") == (bytes(2), len(tag) + 3)
        assert received(tag + b"\x03\x00\x00\x00") == (bytes(3), len(tag) + 4)
        assert not field(owner, "abba").options.Extensions[rc.SEND]
        if not tag:
            # Shared octet to LV handoff, including raw spares. Bit projection only.
            for raw in range(256):
                packet = bytes([0x7e, 0, 0x56, raw, 2, 0, 1, 0x21])
                at = fact(owner, "ng_ksi").bit_octet - 1
                observed = packet[at]
                views = ((observed >> (tsc.bit_msb-1)) & 1, observed & ((1 << key.bit_width)-1))
                assert views == ((raw >> 3) & 1, raw % 8)
                assert received(packet[at+1:]) == (b"\x00\x01", 3) and packet[at+4] == 0x21
            # Only the procedure can impose the release-specific TX constant.
            def measure(value):
                if a.value_min_octets <= len(value) <= a.value_max_octets:
                    return bytes([len(value)]) + value
                return None
            assert measure(b"\x00") is None and measure(bytes(256)) is None
            assert measure(bytes(2)) == b"\x02\x00\x00"
            for value in (b"\x00\x01", b"\x00\x00\x00"):
                frame = measure(value)
                assert frame != b"\x02\x00\x00" and received(frame) == (value, len(frame))
            print("ABBA shared octet: 256 raw views, following LV and successor aligned.")
    print("ABBA 3 sites x 256 length octets, successor and short cuts matched."
          " Procedure-level send and EAP obligations excluded.")


def endpoint_delta():
    # U1's three explicit exceptions. The scope is projected value size only.
    for owner in ("RegistrationRequest", "DeregistrationRequestUeOriginating"):
        a = fact(owner, "five_gs_mobile_identity")
        assert (a.format, a.value_min_octets, a.value_max_octets) == (v8.NAS_IE_FORMAT_LV_E, 4, 65535)
        assert not field(owner, "five_gs_mobile_identity").options.Extensions[rc.SEND]
    # A length check alone would accept three UTF-8 characters without an NAI.
    assert fact("SuciNaiContent", "suci_nai").value_min == 1
    assert len(b"\x11abc") == 4 and b"@" not in b"abc"
    first = fact("FiveGsMobileIdentity", "supi_format")
    kind = fact("FiveGsMobileIdentity", "type_of_identity")
    assert (first.bit_octet, first.bit_msb, first.bit_width) == (1, 7, 3)
    assert (kind.bit_octet, kind.bit_msb, kind.bit_width) == (1, 3, 3)
    accepted = {}
    for arm in ("suci_imsi", "suci_nai"):
        f = fact("SuciIdentity", arm)
        assert f.discriminator_source_field == "supi_format"
        assert f.discriminator_source_message == "ca.protocol.nas.v1.FiveGsMobileIdentity"
        op = condition("SuciIdentity", arm).operand
        assert op.operator == v8.NAS_CONDITION_OPERATOR_IN and op.field.field == "supi_format"
        accepted[arm] = {enums["SupiFormat"][v] for v in op.enum_values}
    mismatch = []
    for octet in range(256):
        if octet & 7 != 1:  # non-SUCI arms must not require this choice
            continue
        code = (octet >> 4) & 7
        required = "suci_nai" if code in (1, 2, 3) else "suci_imsi"
        if [k for k, codes in accepted.items() if code in codes] != [required]:
            mismatch.append(octet)
    assert len(mismatch) == 16 and {(n >> 4) & 7 for n in mismatch} == {4, 5, 6, 7}
    assert [n for n in mismatch if not n & 0x88] == [0x41, 0x51, 0x61, 0x71]
    print("OPEN SUCI receive: 4 effective IMSI codes without a raw match."
          " 16 first-octet projections across spare bits, 4 with spares clear.")
    pm = "port_management_information_container"
    owners = {"PduSession" + m + suffix for m, suffix in [
        ("Establishment", "Request"), ("Modification", "Request"),
        ("Modification", "Command"), ("Modification", "Complete")]}
    assert uses("PortManagementInformationContainer") == {(o, pm) for o in owners}
    for owner in owners:
        a = fact(owner, pm)
        assert (a.format, a.iei, a.value_max_octets) == (v8.NAS_IE_FORMAT_TLV_E, 0x74, 65535)
        assert a.value_min_octets == (5 if owner == "PduSessionEstablishmentRequest" else 1)
    # TS 24.539 8.6.1 and 9.3, capability message only.
    sizes = {1 + 2 + 2*k for k in range(1, 1 + (65533-2)//2)}
    assert (min(sizes), max(sizes), len(sizes)) == (5, 65533, 32765)
    assert 6 not in sizes and 65535 not in sizes
    print("U1 4/4/5 retained. Capability shape: 32765 size candidates."
          " No global parity rule for delegated payloads.")


def ce18():
    # Reuse #28's position decision. Ask whether RC1 inherited the hole.
    owner = "ExtendedRejectedNssaiRejectedSnssai"
    roots = uses("ExtendedRejectedNssai")
    assert {m for m, _ in roots} == {"ConfigurationUpdateCommand", "DeregistrationRequestUeTerminated",
                                     "RegistrationAccept", "RegistrationReject"}
    spans = {}
    for name in ("sst", "sd", "mapped_hplmn_sst", "mapped_hplmn_sd"):
        m = fact(owner, name)
        assert m.bit_msb == 8 and m.bit_width % 8 == 0
        start = m.bit_octet - 1
        spans[name] = set(range(start, start + m.bit_width//8))
    assert list(spans.values()) == [{1}, {2, 3, 4}, {5}, {6, 7, 8}]
    masks = {}
    for name in list(spans)[1:]:
        op = condition(owner, name).operand
        assert op.field.field == "length_of_rejected_snssai" and op.operator == v8.NAS_CONDITION_OPERATOR_IN
        masks[name] = set(op.integer_values)

    def coverage(guards, n):
        actual = spans["sst"].copy()
        for k, allowed in guards.items():
            if n in allowed:
                actual.update(spans[k])
        return actual

    def exact(guards):
        return {n for n in range(16) if coverage(guards, n) == set(range(1, n+1))}

    assert exact(masks) == {1, 4, 8} and coverage(masks, 5) == {1, 5}
    candidate = dict(masks, sd=masks["sd"] | {5})
    assert exact(candidate) == {1, 4, 5, 8}
    for remaining in (4, 5):
        required = coverage(candidate, 5)
        assert required.issubset(set(range(1, remaining+1))) == (remaining == 5)
    print("OPEN CE-18: four root uses, missing 2..4 at L=5. Candidate only adds L=5.")


def qos():
    # #28 operation 6 has a zero filter count. No filter bytes to obscure the cut.
    roots = uses("RequestedQosRules")
    assert {m for m, _ in roots} == {"PduSessionEstablishmentAccept", "PduSessionModificationCommand",
                                     "PduSessionModificationRequest"}
    codes = enums["QosRuleOperationCode"]

    def fires(op):
        assert op.operator == v8.NAS_CONDITION_OPERATOR_IN and op.field.field == "rule_operation_code"
        return 6 in {codes[v] for v in op.enum_values}

    assert fires(condition("QosRule", "qos_rule_precedence").operand)
    for name in ("segregation", "qos_flow_identifier"):
        first, second = condition("QosRule", name).all_of.operands
        assert fires(first.operand)
        assert second.operand.field.field == "qos_rule_precedence"
        assert second.operand.operator == v8.NAS_CONDITION_OPERATOR_PRESENT
    # Rule ID 1, 16-bit length, operation 6, DQR=0, filter count=0.
    # A complete following deletion is present in the parent as a sentinel.
    sibling = bytes.fromhex("02 00 01 40")
    for tail in (b"", b"\x01", b"\x01\x01"):
        rule = bytes([1, 0, 1 + len(tail), 0xc0]) + tail
        packet = rule + sibling
        end = 3 + int.from_bytes(packet[1:3], "big")
        assert packet[end:] == sibling and packet[3] >> 5 == 6 and not packet[3] & 15
        # Both equivalences require a two-octet trailer within this rule.
        assert (end >= 4 + 2) == (len(tail) == 2)
        assert len(packet) >= 6  # checking only against the parent masks both short cases
    print("OPEN QoS: operation 6 at 3 sites. Rule-local tail 0/1 cannot satisfy"
          " the two RC1 guards. Tail 2 is the positive control.")


abba()
endpoint_delta()
ce18()
qos()
print("Finite A4 delta reproduced; known findings are not acceptances.")
