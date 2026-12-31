"""Compare selected Release 19 requirements to the actual RC1 author output.

This test projects lengths, guards, and field locations. It never runs a Codec.
Compare the amended bindings with independent requirements and historical controls.
"""
import csv
import json
from functools import cache
import sys
from pathlib import Path

if not __debug__:
    raise RuntimeError("checks require assertions")

home = Path(sys.argv[1]).resolve()
sys.path[:0] = [str(Path(__file__).resolve().parents[1] / "nas-rc1"),
                str(home / "original"), str(home / "bootstrap")]
import build
import a4_scope
import a4_prose
import a4_acceptance
import a4_lengths
import profile_delta as delta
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


@cache
def fact(owner, name):
    d, pos = next((d, j) for d, j in build.slots(messages[owner]) if d.name == name)
    key = "ca.protocol.nas.v1." + owner + "." + name
    return build.expand(d.options, pos, ies.get(d.type_name), rc, v8, trace[key], key, index)


def uses(type_name):
    return {(m.name, d.name) for m in messages.values() if m.options.HasExtension(rc.MESSAGE)
            for d in m.field if d.type_name == ".ca.protocol.nas.v1." + type_name}


def condition(owner, name, scope=3):
    rule = rules[fact(owner, name).condition_rule_id]
    b, = [b for b in rule.condition.bindings if b.field.message == "ca.protocol.nas.v1." + owner
          and b.field.field == name and b.scope in (scope, 3)]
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
    for scope in (1, 2):
        accepted = {}
        for arm in ("suci_imsi", "suci_nai"):
            f = fact("SuciIdentity", arm)
            assert f.discriminator_source_field == "supi_format"
            assert f.discriminator_source_message == "ca.protocol.nas.v1.FiveGsMobileIdentity"
            op = condition("SuciIdentity", arm, scope).operand
            assert op.operator == v8.NAS_CONDITION_OPERATOR_IN and op.field.field == "supi_format"
            assert op.field.message == f.discriminator_source_message
            accepted[arm] = set(op.integer_values) | {enums["SupiFormat"][v] for v in op.enum_values}
        for octet in range(256):
            if octet & 7 != 1:
                continue
            raw = (octet >> 4) & 7
            required = (["suci_nai"] if raw in (1, 2, 3) else
                        ["suci_imsi"] if raw == 0 or scope == 2 else [])
            assert [k for k, codes in accepted.items() if raw in codes] == required
    print("SUCI ancestor: 32 projections per direction, RX-only aliases 4..7.")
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


def prior(name):
    path = Path(__file__).resolve().parents[3] / "docs/engineering/profiles/nas" / name
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def recover(a, end, parent, code):
    # This projection is limited to syntactic faults with a trusted IE start.
    if code in ("BUDGET", "UNSUPPORTED"):
        return code, None
    if end is None or end > parent:
        return "STOP", None
    if a.presence == v8.NAS_IE_PRESENCE_MANDATORY:
        return "MANDATORY_ERROR", None
    if a.presence == v8.NAS_IE_PRESENCE_OPTIONAL and code in ("COUNT_CONTRADICTION", "ENTRY_SHORT"):
        return "OMIT", end
    return "ESCALATE", None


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

    assert exact(masks) == {1, 4, 5, 8}
    assert coverage(masks, 5) == set(range(1, 6))
    assert exact(dict(masks, sd=masks["sd"] - {5})) == {1, 4, 8}
    for n in range(16):
        for left in range(10):
            got = n in exact(masks) and max(coverage(masks, n)) <= left
            assert got == (n in (1, 4, 5, 8) and n <= left)
    # One type-0 group, encoded count zero. The following octet is outside it.
    for m, f in roots:
        a = fact(m, f)
        for length in (6, 7):
            view = bytes([a.iei, length]) + bytes.fromhex("00500102030405")[:length] + b"\x7b"
            end = 2 + view[1]
            n = view[3] >> 4
            required = coverage(masks, n)
            if 4+max(required) > end:
                assert length == 6 and recover(a, end, len(view), "ENTRY_SHORT") == ("OMIT", 8)
                assert recover(a, end, end-1, "ENTRY_SHORT") == ("STOP", None)
                assert recover(a, end, len(view), "UNSUPPORTED") == ("UNSUPPORTED", None)
                assert recover(a, end, len(view), "PROCEDURE") == ("ESCALATE", None)
            else:
                assert length == 7 and view[4:end] == bytes(range(1, 6))
            assert view[end] == 0x7B
    print("CE-18: 16 lengths x 10 cuts, 4 roots. Historical hole reproduced only on rollback.")


def qos():
    roots = uses("RequestedQosRules")
    assert {m for m, _ in roots} == {"PduSessionEstablishmentAccept", "PduSessionModificationCommand",
                                     "PduSessionModificationRequest"}
    codes = enums["QosRuleOperationCode"]
    count = rules[fact("QosRule", "number_of_packet_filters").count_rule_id].count
    guards = [condition("QosRule", k) for k in ("qos_rule_precedence", "segregation", "qos_flow_identifier")]
    def evaluate(expr, op, width, p):
        node = expr.WhichOneof("node")
        if node in ("all_of", "any_of"):
            return (all if node == "all_of" else any)(
                evaluate(e, op, width, p) for e in getattr(expr, node).operands)
        assert node == "operand"
        x = expr.operand
        if x.kind == rc.NAS_CONDITION_OPERAND_KIND_FIELD_PRESENCE:
            assert x.operator == rc.NAS_CONDITION_OPERATOR_PRESENT and x.field.field == "qos_rule_precedence"
            return p
        assert x.operator == rc.NAS_CONDITION_OPERATOR_IN
        if x.kind == rc.NAS_CONDITION_OPERAND_KIND_TRAILER_OCTETS:
            return width in x.integer_values
        assert x.kind == rc.NAS_CONDITION_OPERAND_KIND_FIELD_VALUE and x.field.field == "rule_operation_code"
        return op in {codes[v] for v in x.enum_values}

    def matches(op, width, p, s, q):
        return (op in range(1, 7) and width == int(p) + int(q)
                and [evaluate(e, op, width, p) for e in guards] == [p, s, q])

    def count_ok(op, n):
        if op not in range(1, 7) or not count.min_count <= n <= count.max_count:
            return False
        cases = [c for c in count.cases if op in {codes[k] for k in c.when_enum_value}]
        if not cases:
            return True
        c, = cases
        if c.source == rc.NAS_COUNT_SOURCE_CONSTANT:
            return n == c.constant
        return n >= c.min_count

    selectors = [condition("QosRule", name) for name in ("packet_filters", "packet_filter_identifiers")]
    for op in range(1, 7):
        assert [evaluate(expr, op, 0, False) for expr in selectors] == [op in (1, 3, 4), op == 5]
    legal = {1: {2}, 2: {0}, **{k: {0, 1, 2} for k in range(3, 7)}}
    totals = 0
    for op in range(8):
        for n in range(16):
            expected = (op in (1, 4) or (op in (3, 5) and n > 0) or (op in (2, 6) and n == 0))
            assert count_ok(op, n) == expected
        for bits in range(8):
            p, s, q = (bool(bits & m) for m in (4, 2, 1))
            size = int(p) + int(q)
            expected = s == q and (not q or p) and size in legal.get(op, set())
            assert matches(op, size, p, s, q) == expected
            totals += expected
        for size in range(4):
            assert matches(op, size, size >= 1, size == 2, size == 2) == (size in legal.get(op, set()))
    assert totals == 14
    # The referring step supplies n. The shared inner component loop still
    # ends at c, independently of both the outer list and the rule trailer.
    steps = {s.field: s for s in rules["R-QOSRULE-LAYOUT"].element_layout.steps}
    for wrapper, leaf in (("packet_filters", count.list_field),
                          ("packet_filter_identifiers", next(c.list_field for c in count.cases
                                                            if c.HasField("list_field")))):
        step = steps[wrapper]
        assert step.count_rule_id == fact("QosRule", "number_of_packet_filters").count_rule_id
        sub = rules[step.element_layout_rule_id].element_layout
        assert sub.element_message == leaf.message and sub.steps[0].field == leaf.field
        assert field("QosRule", wrapper).type_name == "." + leaf.message

    def project(data, start, end, budget):
        # Project structural cuts only. No packet-filter component interpreter.
        staged = []
        i = start
        def fail(code, bit, observed):
            return code, bit, observed, ()
        if not 0 <= start < end <= len(data):
            return fail("STOP", 8*start, min(start, len(data)))
        while i < end:
            if end-i < 3:
                return fail("HEADER", 8*i, end)
            stop = i + 3 + int.from_bytes(data[i+1:i+3], "big")
            if not i+3 < stop <= end:
                return fail("REGION", 8*(i+1), i+3)
            op, n = data[i+3] >> 5, data[i+3] & 15
            j = i + 4
            if not count_ok(op, n):
                return fail("COUNT_CONTRADICTION", 8*j-4, j)
            for _ in range(n):
                if not budget:
                    return fail("BUDGET", 8*j, j)
                budget -= 1
                if op == 5:
                    if j == stop:
                        return fail("ID", 8*j, j)
                    j += 1
                else:
                    if j+2 > stop:
                        return fail("FILTER", 8*j, stop)
                    c = data[j+1]
                    if c == 0 or j+2+c > stop:
                        return fail("CONTENTS", 8*(j+1), j+2)
                    j += 2+c
            t = stop-j
            if not matches(op, t, t >= 1, t == 2, t == 2):
                return fail("TAIL", 8*j, j)
            if not budget:
                return fail("BUDGET", 8*j, j)
            budget -= 1
            staged.append((data[i], op, j, stop))
            i = stop
        return "OK", None, end, tuple(staged)

    import charge_cuts
    charge_cuts.qos_cuts(project)

    def cut(h, budget=64):
        data = bytes.fromhex(h)
        return project(data, 0, len(data), budget)

    following = "02000140"
    for width in range(3):
        h = "01000%dC0" % (1+width) + "01"*width
        assert cut(h+following)[3] == ((1, 6, 4, 4+width), (2, 2, 8+width, 8+width))
    assert cut("010003A10309")[3] == ((1, 5, 5, 6),)
    assert cut("01000461200101"+following)[3] == ((1, 3, 7, 7), (2, 2, 11, 11))
    assert cut("010006212001010101")[3] == ((1, 1, 7, 9),)
    for h, why in (("010003600101", "COUNT_CONTRADICTION"), ("010003A00101", "COUNT_CONTRADICTION"),
                   ("01000461200201"+following, "CONTENTS"), ("010006212000010101", "CONTENTS"),
                   ("010006212002010101", "TAIL"), ("010004C0010101", "TAIL"),
                   ("01000140FF", "HEADER"), ("0100024001", "TAIL")):
        assert cut(h)[0] == why and not cut(h)[3]
    for first, second in (("40", "C0"), ("C0", "40")):
        # R: order is evidence for a procedure, not a structural decision.
        rows = cut("010001"+first+"010001"+second)[3]
        assert [(r[0], r[1]) for r in rows] == [(1, int(k, 16)>>5) for k in (first, second)]
    for budget in range(3):
        observed = cut("0100014001000461200101", budget)
        assert observed[0] == "BUDGET" and not observed[3]

    # b45817f3 docs/validation/nas/p-q-adjudication.csv, tail~U-0-1-50.
    # Keep only this control. CI must not require the retired audit tree.
    q = dict(wire="2e0101c97a0005010002c150", code="COUNT_CONTRADICTION",
             bit=84, evidence_end=11, resume=12, action="OMIT")
    data = bytes.fromhex(q["wire"]) + bytes.fromhex("7B000180")
    for m, f in roots:
        a = fact(m, f)
        prefix = bytes([a.iei]) if a.HasField("iei") else b""
        view = data[:4] + prefix + data[5:]
        pos = 4+len(prefix)
        start = pos + a.length_indicator
        end = start + int.from_bytes(view[pos:start], "big")
        assert project(view[:end-1], start, end, 64)[0] == "STOP"
        code, bit, last, rows = project(view, start, end, 64)
        assert not rows and code == q["code"] and view[end] == 0x7B
        if prefix:
            assert (bit, last, end) == tuple(int(q[k]) for k in ("bit", "evidence_end", "resume"))
            assert recover(a, end, len(view), code) == (q["action"], end)
        else:
            assert recover(a, end, len(view), code) == ("MANDATORY_ERROR", None)
        assert recover(a, end, end-1, code) == ("STOP", None)
        assert recover(a, end, len(view), "BUDGET") == ("BUDGET", None)
    print("QoS cuts: count before tail, local bounds, order, rollback and 3 site policies."
          " Q UL evidence bit 84 / end 11 / resume 12.")
    print("QoS: all 128 count and 64 presence projections, 14 legal. 32 receive widths checked.")


# See delegated-structure-inventory section 9. Length owner or hard ceiling,
# not a claim that all of that region is the delegated value.
BOUNDARIES = {
    "OperatorDefinedOsAppId.os_app_id_value": ("L", "OperatorDefinedOsAppId.os_app_id_length", 2),
    "PayloadContainer.payload_content": ("E", "outer", 4),
    "PayloadContainerEntry.payload_container_entry_contents": ("E", "PayloadContainerEntry.length_of_entry", 4),
    "PayloadContainerOptionalIe.ie_value": ("L", "PayloadContainerOptionalIe.length_of_optional_ie", 4),
    "SorUpdateData.secured_packet": ("E", "outer", 2),
    "UeParametersUpdateDataSet.secured_packet": ("E", "UeParametersUpdateDataSet.length_of_data_set", 1),
    "RelayKeyRequestParameters.cp_pruk_id": ("E", "outer", 1),
    "RelayKeyResponseParameters.cp_pruk_id": ("E", "outer", 1),
    "N3iwfIdentifier.fqdn": ("E", "outer", 1),
    "TnanInformation.ssid": ("L", "TnanInformation.ssid_length", 1),
    "UnknownType6Ie.contents": ("L", "Type6IeContainerEntry.length", 1),
    "Aun3DeviceSecurityKey.key_content": ("L", "Aun3DeviceSecurityKey.length_of_key_content", 2),
    "IpHeaderCompressionConfiguration.additional_context_parameters_container": ("E", "outer", 4),
    "ProtocolConfigurationOption.contents": ("L", "ProtocolConfigurationOption.length", 15),
    "UnknownAdditionalParameter.contents": ("L", "AdditionalParameter.length", 15),
    "EpsParameter.contents": ("L", "EpsParameter.length", 3),
    "UnknownQosFlowParameter.value": ("L", "QosFlowParameter.length", 3),
    "ServiceLevelAaServerAddress.fqdn": ("L", "ServiceLevelAaParameter.length", 26),
    "ServiceLevelAaPayload.payload": ("L", "ServiceLevelAaParameter.length", 26),
    "UnknownServiceLevelAaParameter.contents": ("L", "ServiceLevelAaParameter.length", 26),
    "Non3gppDevice.non_3gpp_device_identifier": ("L", "Non3gppDevice.length_of_non_3gpp_device_identifier", 1),
    "RemoteUeIdNai.nai": ("L", "RemoteUeContext.length_of_remote_ue_id", 2),
    "RemoteUeIdMobileIdentity.mobile_identity": ("L", "RemoteUeContext.length_of_remote_ue_id", 2),
    "MbsTaiList.tai_list_contents": ("L", "MbsTaiList.length_of_mbs_tai_list_contents", 2),
    "EcsFqdnAddress.fqdn_value": ("L", "EcsFqdnAddress.length_of_fqdn_value", 1),
    "EcsUnspecifiedAddressInformation.upper_layer_information": ("E", "standalone", 1),
    "EcsGeographicalValidityContents.geographical_service_area": ("L", "EcsGeographicalValidityContents.length_of_spatial_validity_condition_contents", 1),
    "N3qaiDelegatedParameterContents.parameter_contents": ("L", "N3qaiParameter.length_of_parameter_contents", 2),
}


def boundary_paths():
    from collections import Counter
    source = prior("schema-paths-v8.csv")
    origins = Counter()
    shapes = Counter()
    for target, (mode, endpoint, total) in BOUNDARIES.items():
        rid = fact(*target.split(".")).delegation_rule_id
        boundary = rules[rid].delegated.boundary
        assert boundary == (rc.NAS_DELEGATION_BOUNDARY_LENGTH_DELIMITED if mode == "L"
                            else rc.NAS_DELEGATION_BOUNDARY_ENCLOSING_REMAINING)
        rows = [r for r in source if r["rule_id"] == rid]
        assert len(rows) == total
        for row in rows:
            path = row["one_structural_path"].split(".")
            assert row["one_structural_path"].startswith(row["origin"]+".")
            origins[row["origin_kind"]] += 1
            shapes[mode] += 1
            m, *parts = path
            chain = {}
            for part in parts:
                key = part.removesuffix("[]")
                d = field(m, key)
                assert (d.label == d.LABEL_REPEATED) == part.endswith("[]"), part
                chain[m] = key
                leaf = m+"."+key
                m = d.type_name.split(".")[-1]
            assert leaf == target, (leaf, target)
            if endpoint == "standalone":
                assert row["origin_kind"] == "standalone_ie" and path[0] == "EcsAddress"
            elif endpoint == "outer":
                assert row["origin_kind"] == "message_field"
                assert fact(path[0], parts[0]).length_indicator in (1, 2)
            else:
                owner, name = endpoint.split(".")
                assert owner in chain and field(owner, name).number != field(owner, chain[owner]).number
                link = fact(owner, name).length_derivation_rule_id
                assert link, endpoint
                ref = rules[link].length_derivation.length_field
                assert (ref.message, ref.field) == ("ca.protocol.nas.v1."+owner, name), endpoint
    assert shapes == {"L": 135, "E": 19} and origins == {"message_field": 150, "standalone_ie": 4}
    # TS 24.301 9.9.3.68 supplies the standalone extent.
    standalone = ies[".ca.protocol.nas.v1.TimeDuration"]
    assert (standalone.value_min_octets, standalone.value_max_octets) == (3, 3)
    assert not uses("TimeDuration")
    for m, f, sites in (("SorGeographicalAreaDescription", "shape_description", 2),
                        ("UnknownPacketFilterComponent", "value", 4)):
        key = fact(m, f).delegation_rule_id
        assert rules[key].delegated.boundary_known == (key == delta.SHAPE)
        assert sum(r["rule_id"] == key for r in source) == sites
    print("Nested: 28 references / 154 path witnesses (135 length, 19 residual)."
          " 150 message pairs, 4 standalone. TimeDuration separate. Source: 2 incomplete delegates / 6 pairs.")


# Independent Release 19 table rows. Table suffix .1.1 is implicit.
# Owner, field, table, direction, type, IEI, format, min/max value octets.
# TV-1 uses one storage octet, with only the low four bits for the value.
SITES = """
AuthenticationRequest abba 8.2.1 D Abba - LV 2 255
AuthenticationResult abba 8.2.3 D Abba 38 TLV 2 255
SecurityModeCommand abba 8.2.25 D Abba 38 TLV 2 255
AuthenticationRequest authentication_parameter_rand 8.2.1 D AuthenticationParameterRand 21 TV 16 16
ConfigurationUpdateCommand local_time_zone 8.2.19 D TimeZone 46 TV 1 1
ConfigurationUpdateCommand universal_time_and_local_time_zone 8.2.19 D TimeZoneAndTime 47 TV 7 7
ControlPlaneServiceRequest release_assistance_indication 8.2.30 U ReleaseAssistanceIndication F TV 1 1
UlNasTransport release_assistance_indication 8.2.10 U ReleaseAssistanceIndication F TV 1 1
PduSessionEstablishmentAccept rq_timer_value 8.3.2 D GprsTimer 56 TV 1 1
PduSessionModificationCommand rq_timer_value 8.3.9 D GprsTimer 56 TV 1 1
RegistrationAccept non_3gpp_nw_policies 8.2.7 D Non3gppNwProvidedPolicies D TV 1 1
SecurityModeCommand imeisv_request 8.2.25 D ImeisvRequest E TV 1 1
SecurityModeCommand selected_eps_nas_security_algorithms 8.2.25 D EpsNasSecurityAlgorithms 57 TV 1 1
ConfigurationUpdateCommand extended_rejected_nssai 8.2.19 D ExtendedRejectedNssai 68 TLV 3 88
DeregistrationRequestUeTerminated extended_rejected_nssai 8.2.14 D ExtendedRejectedNssai 68 TLV 3 88
RegistrationAccept extended_rejected_nssai 8.2.7 D ExtendedRejectedNssai 68 TLV 3 88
RegistrationReject extended_rejected_nssai 8.2.9 D ExtendedRejectedNssai 68 TLV 3 88
PduSessionEstablishmentAccept authorized_qos_rules 8.3.2 D RequestedQosRules - LV_E 4 65536
PduSessionModificationCommand authorized_qos_rules 8.3.9 D RequestedQosRules 7A TLV_E 4 65535
PduSessionModificationRequest requested_qos_rules 8.3.7 U RequestedQosRules 7A TLV_E 4 65535
ConfigurationUpdateCommand five_g_guti 8.2.19 D FiveGsMobileIdentity 77 TLV_E 11 11
RegistrationAccept five_g_guti 8.2.7 D FiveGsMobileIdentity 77 TLV_E 11 11
RegistrationRequest additional_guti 8.2.6 U FiveGsMobileIdentity 77 TLV_E 11 11
RegistrationRequest five_gs_mobile_identity 8.2.6 U FiveGsMobileIdentity - LV_E 4 65535
DeregistrationRequestUeOriginating five_gs_mobile_identity 8.2.12 U FiveGsMobileIdentity - LV_E 4 65535
IdentityResponse mobile_identity 8.2.22 U FiveGsMobileIdentity - LV_E 1 65535
ServiceRequest five_g_s_tmsi 8.2.16 U FiveGsMobileIdentity - LV_E 7 7
SecurityModeComplete imeisv 8.2.26 U FiveGsMobileIdentity 77 TLV_E 9 9
SecurityModeComplete non_imeisv_pei 8.2.26 U FiveGsMobileIdentity 78 TLV_E 4 65535
RelayKeyRequest relay_key_request_parameters 8.2.34 U RelayKeyRequestParameters - LV 21 65536
"""


def delegated():
    rows = prior("delegated-structure-registry-v8.csv")
    expected = {(r["message"], r["field"]): r["rule_id"] for r in rows}
    assert len(expected) == len(rows) == 123 and len(set(expected.values())) == 115
    actual = {}
    for path in trace:
        owner, name = path.split(".")[-2:]
        rid = fact(owner, name).delegation_rule_id
        if rid:
            actual[owner, name] = rid
    assert actual == expected, actual.items() ^ expected.items()
    delegates = [r for r in rules.values() if r.kind == rc.NAS_RULE_KIND_DELEGATED_STRUCTURE]
    assert {r.id for r in delegates} == set(expected.values())
    assert sum(r.readiness == rc.NAS_RULE_READINESS_DELEGATED for r in delegates) == 114
    for row in rows:
        r = rules[row["rule_id"]]
        if r.id == delta.SHAPE:
            assert row["readiness"] == "INCOMPLETE" and row["boundary_known"] == "false"
            assert build.shape_binding(files, rc).rule == r.id
            continue
        assert r.readiness == getattr(rc, "NAS_RULE_READINESS_" + row["readiness"])
        assert r.delegated.boundary_known == (row["boundary_known"] == "true")
        if r.id == delta.UNKNOWN6:
            assert r.delegated.clause == row["delegated_clause"]
            assert tuple(r.delegated.comprehension_required_iei) == (126, 127)
            continue
        assert (r.delegated.specification, r.delegated.clause) == (
            delta.editions.PIN.get(r.id, row["delegated_specification"]), row["delegated_clause"]), r.id
    assert sum(row["readiness"] == "INCOMPLETE" for row in rows) == 2
    print("Delegation: 123 references, 115 IDs retained, 114 framed, 1 incomplete. Value-domain coverage is checked separately.")


def tv(a, kind):
    rule = rules[fact(kind, "value").delegation_rule_id]
    width = build.tv_bits(a, rule, rc)
    nibble = width == 4
    size = (a.iei_width_bits + width)//8
    assert size == (1 if nibble else 1+a.value_min_octets)
    for mutation in ("old_length", "width", "prefix", "tag"):
        copy = type(rule).FromString(rule.SerializeToString())
        use = type(a).FromString(a.SerializeToString())
        if mutation == "old_length":
            copy.delegated.boundary = rc.NAS_DELEGATION_BOUNDARY_LENGTH_DELIMITED
        elif mutation == "width":
            copy.delegated.fixed_octets += 1
        elif mutation == "prefix":
            use.length_indicator = 1
        else:
            use.iei_width_bits = 8 if nibble else 4
        try:
            build.tv_bits(use, copy, rc)
        except ValueError:
            continue
        raise AssertionError((kind, mutation))

    def take(buf, limit):
        if size > limit or limit > len(buf) or buf[0] >> (4 if nibble else 0) != a.iei:
            return None
        return (bytes([buf[0] & 15]) if nibble else buf[1:size]), size

    def put(value):
        if len(value) != a.value_min_octets or (nibble and value[0] > 15):
            return None
        if nibble:
            return bytes([(a.iei << 4) | value[0]])
        return bytes([a.iei]) + value

    for first in range(256):
        value = bytes([first]) + bytes(range(1, a.value_min_octets))
        raw = put(value)
        if nibble and first > 15:
            assert raw is None
            continue
        assert raw == (bytes([a.iei*16+first]) if nibble else bytes([a.iei])+value)
        assert take(raw + b"\xff", size+1) == (value, size)
        assert take(raw + b"\xff", size-1) is None
        assert take(bytes([raw[0] ^ 128])+raw[1:], size) is None


def reverse():
    from collections import defaultdict
    by_type, required = defaultdict(set), defaultdict(set)
    targets = {"FiveGsMobileIdentity": [delta.SUCI], "RelayKeyRequestParameters": [delta.SUCI],
               "ExtendedRejectedNssai": [delta.SD], "RequestedQosRules": [delta.COUNT, delta.PRE, delta.QFI]}
    conflicts, tv_types = set(), set()
    rows = SITES.strip().splitlines()
    for line in rows:
        m, f, table, direction, kind, tag, form, lo, hi = line.split()
        by_type[kind].add((m, f))
        a = fact(m, f)
        meta = messages[m].options.Extensions[rc.MESSAGE]
        assert meta.table == table+".1.1" and meta.direction == {"D":"network to UE", "U":"UE to network"}[direction], m
        assert a.presence == (1 if tag == "-" else 2) and a.repetition == 1, line
        assert a.format == getattr(v8, "NAS_IE_FORMAT_"+form)
        assert (a.iei if a.HasField("iei") else None) == (None if tag == "-" else int(tag, 16))
        assert a.iei_width_bits == (0 if tag == "-" else 4*len(tag))
        assert a.length_indicator == (0 if form == "TV" else 2 if form.endswith("_E") else 1)
        upper = int(hi)
        if a.length_indicator and upper >= 256**a.length_indicator:
            conflicts.add(m+"."+f)
            assert trace["ca.protocol.nas.v1."+m+"."+f]["prefix_source"]["value_max_octets"] == upper
            upper = 256**a.length_indicator-1
        assert (a.value_min_octets, a.value_max_octets) == (int(lo), upper), line
        if form == "TV":
            tv(a, kind)
            tv_types.add(kind)
        ids = targets.get(kind) or [fact(kind, "value").delegation_rule_id]
        for rid in ids:
            assert rid in rules
            required[rid].add(m+"."+f)
    assert conflicts == {"RelayKeyRequest.relay_key_request_parameters",
                         "PduSessionEstablishmentAccept.authorized_qos_rules"}
    assert len(tv_types) == 8 and sum(map(len, by_type.values())) == len(rows) == 30
    assert all(uses(t) == sites for t, sites in by_type.items())

    # Recompute structural reach from compiled field types. Do not infer that
    # every path survives a use-site selector or a particular direction.
    children, refs = defaultdict(set), defaultdict(set)
    for path in trace:
        m, f = path.split(".")[-2:]
        d, a = field(m, f), fact(m, f)
        if d.type == d.TYPE_MESSAGE:
            children[m].add(d.type_name.split(".")[-1])
        refs[m].update((a.condition_rule_id, a.count_rule_id, a.delegation_rule_id))

    def reachable(t):
        todo, visited, result = [t], set(), set()
        while todo:
            t = todo.pop()
            if t not in visited:
                visited.add(t)
                todo.extend(children[t])
                result.update(refs[t])
        return result & required.keys()

    found = defaultdict(set)
    for m in messages.values():
        if m.options.HasExtension(rc.MESSAGE):
            for d in m.field:
                for rid in reachable(d.type_name.split(".")[-1]):
                    found[rid].add(m.name+"."+d.name)
    prior_pairs = {(x["rule_id"], x["origin"]) for x in prior("schema-paths-v8.csv")
                   if x["origin_kind"] == "message_field" and x["rule_id"] in required}
    pairs = {(r, p) for r in required for p in required[r]}
    observed = {(r, p) for r in found for p in found[r]}
    def differences(actual):
        return pairs - actual, actual - pairs

    assert differences(observed) == differences(prior_pairs) == (set(), set()), (
        differences(observed), differences(prior_pairs))
    required_site = (delta.SD, "RegistrationAccept.extended_rejected_nssai")
    unrelated = (delta.SD, "AuthenticationRequest.abba")
    assert differences((observed - {required_site}) | {unrelated}) == ({required_site}, {unrelated})
    assert len(pairs) == 36
    print("A4 reverse: 30 table sites / 36 structural pairs. Two source overflows separated from generated bounds.")
    print("TV: 8 corrected IDs at 10 sites. 6 x 256 byte and 4 x 16 nibble cuts.")


def boolean_guard(m, name, flag):
    op = condition(m, name).operand
    assert op.operator == rc.NAS_CONDITION_OPERATOR_EQUALS and op.field.field == flag
    assert list(op.integer_values) == [1]
    a = fact(m, flag)
    assert a.bit_width == 1
    return 1 << (a.bit_msb-1)


def sor_shapes():
    # #28's structural pair for RegistrationComplete cannot reach update data.
    sites = uses("SorTransparentContainer")
    assert sites == {(m, "sor_transparent_container") for m in ("RegistrationAccept", "RegistrationComplete")}
    for m, name in sites:
        a = fact(m, name)
        assert (a.presence, a.iei, a.format, a.value_min_octets) == (2, 0x73, v8.NAS_IE_FORMAT_TLV_E, 17)
        assert a.value_max_octets == (17 if m == "RegistrationComplete" else 65535)
    for branch, code in (("update_data", 0), ("acknowledgement_data", 1)):
        op = condition("SorTransparentContainer", branch).operand
        assert op.field.field == "sor_data_type" and op.operator == rc.NAS_CONDITION_OPERATOR_EQUALS
        assert [enums["SorDataType"][k] for k in op.enum_values] == [code]
    assert 8 + fact("SorAcknowledgementData", "sor_mac_iue").bit_width == 17*8
    assert 8 + sum(fact("SorUpdateData", f).bit_width for f in ("sor_mac_iausf", "counter_sor")) == 19*8
    for arm, flag, items in (("snpns", "clslsi", "snpn_infos"), ("gins", "clglsi", "gin_infos")):
        name = "ch_controlled_prioritized_list_of_preferred_"+arm+"_for_localized_services"
        boolean_guard("SorSnpnSiLs", name, flag)
        owner = field("SorSnpnSiLs", name).type_name.split(".")[-1]
        assert field(owner, items).type_name.endswith(".SorSnpnInfo")
    boolean_guard("SorSnpnInfo", "location_assistance_information", "laii")
    gadi = boolean_guard("SorLocationAssistanceInformation", "geographical_area_descriptions", "gadi")
    assert gadi == 1
    typ = "SorGeographicalAreaDescription"
    raw = fact(typ, "type_of_shape")
    assert (raw.bit_octet, raw.bit_msb, raw.bit_width) == (1, 8, 8)
    table = build.shape_binding(files, rc)
    assert fact(typ, "shape_description").delegation_rule_id == table.rule
    layout = rules[delta.GAD].element_layout
    items = layout.steps[1]
    assert items.count_rule_id == fact(typ+"s", layout.steps[0].field).count_rule_id
    assert items.element_layout_rule_id == delta.ENTRY
    assert [s.field for s in rules[delta.ENTRY].element_layout.steps[:2]] == ["type_of_shape", "shape_description"]

    def receive(packet, end):
        # A location-assistance slice, starting at flags. Later TAIs are separate.
        if not 1 <= end <= len(packet):
            return "SHORT", ()
        if not packet[0] & gadi:
            return 1, ()
        if end < 2:
            return "SHORT", ()
        j, values = 2, []
        for _ in range(packet[1]):
            if j == end:
                return "SHORT", ()
            code = packet[j]
            width = build.shape_length(table, code)
            if width is None:
                return "UNSUPPORTED", ()
            stop = j+1+width
            if stop > end:
                return "SHORT", ()
            values.append((code, packet[j+1:stop]))
            j = stop
        return j, tuple(values)

    def measure(entries):
        if len(entries) > 255:
            return None
        n = 2
        for code, value in entries:
            if not 0 <= code <= 255 or build.shape_length(table, code) != len(value):
                return None
            n += 1+len(value)
        return n

    # Independent total lengths including type octet, TS 23.032 section 7.3.
    totals = (7, 8, None, 11, None, None, None, None, 9, 14, 13, 13, 18, 13, 18, None)
    valid = 0
    for code in range(256):
        n = totals[code >> 4]
        if 0x53 <= code <= 0x5F:
            n = 1+6*(code & 15)
        if n is None:
            assert receive(bytes([1, 1, code, 0]), 3) == ("UNSUPPORTED", ())
            assert measure([(code, b"")]) is None
            continue
        valid += 1
        payload = bytes(range(n-1))
        packet = bytes([1, 1, code]) + payload + b"\x7b"
        assert receive(packet, 2+n) == (2+n, ((code, payload),))
        assert receive(packet, 1+n) == ("SHORT", ())
        assert measure([(code, payload)]) == 2+n
        for wrong in (payload[:-1], payload+b"\x00"):
            assert measure([(code, wrong)]) is None
    assert valid == 173 and measure([(0, bytes(6))]*256) is None
    two = bytes([3, 2, 0x53])+bytes(18)+bytes([0x10])+bytes(7)
    assert receive(two+b"\xff", len(two)+1) == (29, ((0x53, bytes(18)), (0x10, bytes(7))))
    assert receive(two, 28) == ("SHORT", ())
    assert receive(two[:21]+b"\xf0", 22) == ("UNSUPPORTED", ())
    assert receive(b"\x00\xff", 2) == (1, ())
    print("GAD: 173 deterministic width projections, 83 rejected. Two localized routes,"
          " following field and rollback checked. Ack excludes update. No coordinate validation.")


def restricted_components():
    # Independent TS 24.501 table 9.11.4.13.1. Compare selectors and targets,
    # not the external combinations or values within known component arms.
    known = {
        0x01: "match_all", 0x10: "ipv4_remote_address", 0x11: "ipv4_local_address",
        0x21: "ipv6_remote_address_prefix", 0x23: "ipv6_local_address_prefix",
        0x30: "protocol_identifier_next_header", 0x40: "single_local_port", 0x41: "local_port_range",
        0x50: "single_remote_port", 0x51: "remote_port_range", 0x60: "security_parameter_index",
        0x70: "type_of_service_traffic_class", 0x80: "flow_label", 0x81: "destination_mac_address",
        0x82: "source_mac_address", 0x83: "c_tag_vid", 0x84: "s_tag_vid", 0x85: "c_tag_pcp_dei",
        0x86: "s_tag_pcp_dei", 0x87: "ethertype", 0x88: "destination_mac_address_range",
        0x89: "source_mac_address_range", 0x8A: "extended_c_tag_pcp_dei",
        0x8B: "extended_s_tag_pcp_dei", 0x91: "rtp_multiplexed_media_identification_information"}
    owner = "PacketFilterComponent"
    arms = {}
    for d in messages[owner].field:
        a = fact(owner, d.name)
        if d.name == "unknown":
            assert not a.HasField("discriminator") and d.type_name.endswith(".UnknownPacketFilterComponent")
            continue
        assert a.HasField("discriminator") and a.discriminator not in arms
        arms[a.discriminator] = d.name
    assert arms == known
    unknown = rules[fact("UnknownPacketFilterComponent", "value").delegation_rule_id]
    assert unknown.readiness == rc.NAS_RULE_READINESS_INCOMPLETE and not unknown.delegated.boundary_known
    assert fact("UnknownPacketFilterComponent", "type_identifier").bit_width == 8
    steps = rules["R-PACKET-FILTER-COMPONENT-ELEMENT"].element_layout.steps
    assert steps[0].kind == rc.NAS_LAYOUT_STEP_KIND_DISCRIMINATOR_OCTET and steps[0].octets == 1
    assert steps[1].kind == rc.NAS_LAYOUT_STEP_KIND_ONE_OF_VARIANT

    def select(buf, limit, budget):
        # Logical charge points only. Position reports evidence, not a commit.
        if not budget:
            return "BUDGET", 0
        if limit < 1 or not buf:
            return "SHORT", 0
        tag = buf[0]
        if tag in arms:
            return arms[tag], 1
        if budget < 2:
            return "BUDGET", 1
        return "UNSUPPORTED", 1

    for code in range(256):
        raw = bytes([code, 1, 0x30, 0xff])
        assert select(raw, 4, 2) == (known.get(code, "UNSUPPORTED"), 1)
        assert select(raw, 0, 2) == ("SHORT", 0)
        assert select(raw, 4, 0) == ("BUDGET", 0)
        if code not in known:
            assert select(raw, 1, 1) == ("BUDGET", 1)
            assert select(raw, 1, 2) == select(raw, 4, 2)
    # A known component with no data and a reserved type can share the same
    # enclosing extent. No unknown arm can masquerade as a known transmit type.
    def resolve(name, explicit=None):
        if name == "unknown":
            if explicit is None or not 0 <= explicit < 256 or explicit in arms:
                return "INVALID"
            return "UNSUPPORTED"
        return next(k for k, v in arms.items() if v == name)

    for code in range(256):
        if code in known:
            assert resolve(known[code]) == code and resolve("unknown", code) == "INVALID"
        else:
            assert resolve("unknown", code) == "UNSUPPORTED"
    assert resolve("unknown", 256) == "INVALID"
    for m, f in uses("RequestedQosRules"):
        assert recover(fact(m, f), 6, 7, select(b"\xfe\x01", 2, 2)[0]) == ("UNSUPPORTED", None)

    # The fourth path is stopped earlier. Never specialize this list with the
    # unrelated QoS rule count. QFI truncation, when present, precedes PFPI.
    delay = "Non3gppDelayBudgetEntry"
    qfi = boolean_guard(delay, "number_of_qfis", "qfi_present")
    pf = boolean_guard(delay, "packet_filters", "packet_filter_present")
    assert (pf, qfi) == (1, 2)
    item = rules["R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT"]
    order = list(item.element_layout.steps)
    assert item.readiness == rc.NAS_RULE_READINESS_INCOMPLETE
    assert [s.id for s in order] == ["delay-budget-value", "packet-filter-present", "qfi-present",
                                     "qfi-block", "packet-filter-block", "end"]
    assert order[3].steps[1].count_rule_id == fact(delay, "number_of_qfis").count_rule_id
    assert not order[4].steps[0].count_rule_id and order[4].steps[0].field == "packet_filters"

    def prefix(buf):
        if len(buf) < 3:
            return "SHORT", len(buf)
        end = 3
        if buf[2] & qfi:
            if end == len(buf) or end+1+buf[end] > len(buf):
                return "SHORT_QFI", len(buf)
            end += 1+buf[end]
        return ("UNSUPPORTED" if buf[2] & pf else "NEXT"), end

    for h, result in (("000100", ("NEXT", 3)), ("00010101", ("UNSUPPORTED", 3)),
                      ("0001020101", ("NEXT", 5)), ("000103", ("SHORT_QFI", 3)),
                      ("0001030201", ("SHORT_QFI", 5)), ("0001030101fe01", ("UNSUPPORTED", 5))):
        assert prefix(bytes.fromhex(h)) == result
    print("Components: 25 typed selectors, 231 reserved, no opaque-tail consumption."
          " Three QoS uses and the earlier PFPI stop with QFI precedence checked.")


def prefix_cuts():
    # A1 expectations for four mandatory message rows. Actual carriers come
    # from the compiled RC1 extensions, never the pinned CSV or this fixture.
    relay = "RelayKeyRequest.relay_key_request_parameters"
    qos = "PduSessionEstablishmentAccept.authorized_qos_rules"
    aa = ("ServiceLevelAuthenticationCommand.service_level_aa_container",
          "ServiceLevelAuthenticationComplete.service_level_aa_container")
    # field, table, direction, IE clause, LI width, min V, max V
    sites = {relay: (6, "8.2.34", "UE to network", "9.11.3.89", 1, 21, 255),
             qos: (7, "8.3.2", "network to UE", "9.11.4.13", 2, 4, 65535),
             aa[0]: (5, "8.3.17", "network to UE", "9.11.2.10", 2, 1, 65535),
             aa[1]: (5, "8.3.18", "UE to network", "9.11.2.10", 2, 1, 65535)}
    rows = {r["field_path"]:r for r in prior("schema-fields-v8.csv") if "PREFIX_CAPACITY" in r["review"]}
    assert rows.keys() == sites.keys()
    paths = {(r["origin"], r["rule_id"]) for r in prior("schema-paths-v8.csv")}
    uses_by_path = {}

    def encode(a, data):
        n = len(data)
        if not a.value_min_octets <= n <= a.value_max_octets:
            return None
        return n.to_bytes(a.length_indicator, "big") + data

    def cut(a, buf, end):
        width = a.length_indicator
        if not width <= end <= len(buf):
            return "SHORT_PREFIX"
        n = int.from_bytes(buf[:width], "big")
        if not a.value_min_octets <= n <= a.value_max_octets:
            return "BAD_LENGTH"
        return width+n if n <= end-width else "SHORT_VALUE"

    successor = bytes.fromhex("06010001010001")
    for path, (num, section, direction, clause, w, lo, hi) in sites.items():
        m, f = path.split(".")
        d, a = field(m, f), fact(m, f)
        uses_by_path[path] = a
        ie = ies[d.type_name]
        meta = messages[m].options.Extensions[rc.MESSAGE]
        assert (d.number, meta.table, meta.direction, ie.clause) == (num, section+".1.1", direction, clause)
        assert a.presence == 1 and not a.HasField("iei") and a.repetition == 1
        assert (a.format, a.category, a.length_indicator) == ((4, 4, 1) if w == 1 else (6, 6, 2))
        assert (a.value_min_octets, a.value_max_octets) == (lo, hi)
        src = trace["ca.protocol.nas.v1."+path]["prefix_source"]
        assert src["value_max_octets"] == int(rows[path]["value_max_octets"]) == 65536
        assert src["conflict"] in {c.id for c in ie.spec_conflicts}
        explicit = d.options.Extensions[rc.M].HasField("value_max_octets")
        assert explicit == (path == relay)
        assert hi == min(ie.value_max_octets, int(rows[path]["length_capacity"]))
        if path in aa:
            assert src["value_min_octets"] == int(rows[path]["value_min_octets"]) == 3
            assert not d.options.Extensions[rc.M].HasField("value_min_octets")
            assert ie.value_min_octets == 1 and (path, ie.value_layout_rule_id) in paths
        # Invalid lower bound, carry into the next byte, short LI and parent.
        assert encode(a, bytes(lo-1)) is None and encode(a, bytes(hi+1)) is None
        assert cut(a, bytes(w-1), w-1) == "SHORT_PREFIX"
        assert cut(a, (lo-1).to_bytes(w, "big")+bytes(lo), w+lo) == "BAD_LENGTH"
        for n in {lo, 255, hi} | ({256} if w == 2 else set()):
            value = bytes(n)
            raw = encode(a, value)
            assert raw == n.to_bytes(w, "big")+value
            packet = raw+successor
            assert cut(a, packet, len(packet)) == w+n
            assert cut(a, packet, w+n-1) == "SHORT_VALUE"
            if path == qos:
                next_ie = fact(m, "session_ambr")
                assert next_ie.encoding_order == a.encoding_order+1
                assert cut(next_ie, packet[w+n:], len(successor)) == len(successor)

    # S's alternative is a counterfactual only. Never attempt it on RC1 failure.
    a = uses_by_path[relay]
    alt = type(a).FromString(a.SerializeToString())
    alt.format, alt.category, alt.length_indicator, alt.value_max_octets = 6, 6, 2, 65535
    for head, n, lv, lve in (("0100", 258, "BAD_LENGTH", 258),
                             ("1500", 22, 22, "SHORT_VALUE"),
                             ("1500", 5378, 22, 5378)):
        blob = bytes.fromhex(head)+bytes(n-2)
        assert cut(a, blob, n) == lv and cut(alt, blob, n) == lve

    owner = "RelayKeyRequestParameters"
    assert [(fact(owner, k).bit_octet, fact(owner, k).bit_width)
            for k in ("relay_service_code", "nonce_1", "ue_id_type")] == [(1, 24), (4, 128), (20, 1)]
    assert fact(owner, "ue_id_type").bit_msb == 1
    for arm, code in (("suci", 0), ("cp_pruk_id", 1)):
        op = condition(owner, arm).operand
        assert op.field.field == "ue_id_type" and [enums["RelayKeyUeIdType"][k] for k in op.enum_values] == [code]
    inner = fact("RelayKeySuciUeId", "length")
    assert inner.bit_width == 16 and inner.length_derivation_rule_id == "R-5GMM-RELAYKEY-REQUEST-SUCI-LENGTH"
    assert rules[fact(owner, "cp_pruk_id").delegation_rule_id].delegated.boundary == (
        rc.NAS_DELEGATION_BOUNDARY_ENCLOSING_REMAINING)

    # Use lengths only. The synthetic body is not a valid-identity assertion.
    def identity(v):
        if len(v) <= 20:
            return False
        if v[19] & 1:
            return len(v)-20 <= 254
        return (len(v) >= 23 and int.from_bytes(v[20:22], "big") == len(v)-22
                and v[22] & 7 == 1)

    assert not identity(bytes(20)) and not identity(bytes(22))
    for use, max_suci, max_cp in ((a, 233, 235), (alt, 65513, 254)):
        for size in (max_suci, max_suci+1):
            v = bytes(20)+size.to_bytes(2, "big")+b"\x01"+bytes(size-1)
            assert (identity(v) and encode(use, v) is not None) == (size == max_suci)
            assert not identity(v[:-1]) and not identity(v+b"\x01")
        for size in (max_cp, max_cp+1):
            v = bytes(19)+b"\x01"+bytes(size)
            assert (identity(v) and encode(use, v) is not None) == (size == max_cp)

    # Only two single-payload shapes. Outer minimum 1 is not a payload witness.
    width = rules[fact("ServiceLevelAaParameter", "length").length_width_rule_id].length_width
    cases = {row.when_value:row.width for row in width.cases}
    assert (cases[0x70], cases[0x40]) == (2, 1)
    assert ies[".ca.protocol.nas.v1.ServiceLevelAaPayload"].value_min_octets == 1
    for path in aa:
        for prefix, limit in ((b"", 65532), (bytes.fromhex("400101"), 65529)):
            for n in (1, limit, limit+1):
                v = prefix+b"\x70"+n.to_bytes(cases[0x70], "big")+bytes(n)
                assert (encode(uses_by_path[path], v) is not None) == (n <= limit)
    print("Prefixes: four source joins, 14 mutations in closure check, exact and truncated parents,"
          " Session-AMBR successor, Relay LV vs isolated LV-E and two AA payload shapes.")


prefix_cuts()
checked_pairs = a4_scope.run(sys.modules[__name__])
checked_sites = a4_prose.run(sys.modules[__name__])
a4_lengths.run(sys.modules[__name__])
container_oracle = a4_acceptance.run(sys.modules[__name__])
delegated()
sor_shapes()
restricted_components()
boundary_paths()
reverse()
abba()
endpoint_delta()
ce18()
qos()

import plan_witness
plan_witness.nas(sys.modules[__name__])
import scope_review
scope_review.scan(sys.modules[__name__], True)
