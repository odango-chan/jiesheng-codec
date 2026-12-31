"""RC1 length projections on compiled NAS occurrences, not a production codec."""


def bind(a, owner, name, ie):
    d = a.field(owner, name)
    assert d.type_name == ".ca.protocol.nas.v1."+ie
    assert a.uses(ie) == {(owner, name)}
    return a.fact(owner, name), d.options.Extensions[a.rc.O]


def frame(x, value):
    return bytes([x.iei])+len(value).to_bytes(x.length_indicator, "big")+value


def receive(x, policy, buf, parent, parse):
    # Parent containment precedes any local disposition, including ignore.
    start = 1+x.length_indicator
    if not start <= parent <= len(buf) or buf[0] != x.iei:
        return "Stop", None
    n = int.from_bytes(buf[1:start], "big")
    end = start+n
    if end > parent:
        return "Stop", None
    if n < x.value_min_octets:
        return "Omit", end
    limit = policy.receive_prefix_octets if policy.HasField("receive_prefix_octets") else x.value_max_octets
    state, used, count = parse(buf[start:start+min(limit, n)], True)
    if state == "Incomplete":
        return state, None
    if state == "Invalid":
        return "Omit", end
    # Ignore only suffixes after a complete supported prefix. Keep the raw
    # extent for observations. The successor starts after the original LI.
    return (state, count, used, n-used), end


def send(x, policy, v, parse):
    state, used, count = parse(v, False)
    if state != "OK":
        return state
    assert used == len(v)
    hi = policy.send_max_octets if policy.HasField("send_max_octets") else x.value_max_octets
    if not policy.send_min_octets <= used <= hi:
        return "Length"
    if policy.HasField("send_max_items") and count > policy.send_max_items:
        return "Count"
    return "OK"


def cipher(a):
    x, p = bind(a, "RegistrationAccept", "ciphering_key_data", "CipheringKeyData")
    assert (x.iei, x.value_min_octets, x.value_max_octets) == (0x74, 30, 65535)
    assert (p.send_min_octets, p.send_max_octets, p.receive_prefix_octets) == (31, 2672, 2672)
    assert (p.list_member, p.send_max_items, p.receive_keep_items) == ("ciphering_data_sets", 16, 16)
    d = a.field("CipheringKeyData", p.list_member)
    assert d.label == d.LABEL_REPEATED and d.type_name.endswith(".CipheringDataSet")
    keys = ("c0_length", "eutra_pos_sib_length", "nr_pos_sib_length", "length_of_tais_list")
    fields = [a.fact("CipheringDataSet", k) for k in keys]
    assert [(f.bit_width, f.value_max) for f in fields] == [(5, 16), (4, 15), (4, 15), (8, 112)]
    assert a.fact("CipheringDataSet", "validity_duration").bit_width == 16
    assert a.fact("CipheringDataSet", "validity_start_time").delegation_rule_id.endswith("VALIDITY-START-TIME")

    def parse(v, rx):
        i = count = 0
        while i < len(v):
            if rx and count == p.receive_keep_items:
                break
            start = i
            i += 18
            spans = []
            for j, f in enumerate(fields):
                if j == 3:
                    i += 5+2  # Fixed delegated time and local duration.
                if i >= len(v):
                    return "Invalid", start, count
                n = v[i] & ((1 << f.bit_width)-1)
                i += 1
                if n > f.value_max or i+n > len(v):
                    return "Invalid", start, count
                spans.append(v[i:i+n])
                i += n
            if not any(spans[1]+spans[2]):
                return "Invalid", start, count
            count += 1
        return ("OK" if count else "Invalid"), i, count

    # TS 24.501 9.11.3.9. 16 single-TAI partial lists, distinct TACs.
    areas = b"".join(bytes.fromhex("0000f110")+i.to_bytes(3, "big") for i in range(1, 17))
    assert len(areas) == 112

    def group(c, e, nr, tais=b"", number=1):
        def sized(blob):
            return bytes([len(blob)])+blob
        def mask(n):
            return sized(b"\x80"+bytes(n-1) if n else b"")
        return (number.to_bytes(2, "big")+bytes(16)+sized(bytes(c))+mask(e)+mask(nr)
                +bytes.fromhex("62101000000001")+sized(tais))

    def tx(v):
        return send(x, p, v, parse)

    tail = bytes.fromhex("750000")
    def rx(v):
        b = frame(x, v)+tail
        result, end = receive(x, p, b, len(b), parse)
        assert end == len(v)+3 and b[end:] == tail
        for stop in (0, 1, 2, end-1):
            assert receive(x, p, b, stop, parse) == ("Stop", None)
        return result

    short, normal = group(0, 1, 0), group(0, 1, 1)
    assert len(short) == 30 and len(normal) == 31
    assert tx(short) == "Length" and rx(short) == ("OK", 1, 30, 0)
    assert tx(short*2) == tx(normal) == "OK"
    assert rx(group(0, 0, 1)) == ("OK", 1, 30, 0)
    for c in (0, 1, 2, 16):
        v = group(c, 1, 1)
        assert rx(v) == ("OK", 1, 31+c, 0) and tx(v) == "OK"
    for v in (group(17, 1, 1), group(2, 0, 0), normal[:-1], normal+b"\x01", group(0, 1, 1, bytes(113))):
        assert tx(v) == "Invalid" and rx(v) == "Omit"
    full = b"".join(group(16, 5, 5, areas, i) for i in range(1, 17))
    assert len(full) == 2672 and tx(full) == "OK" and rx(full) == ("OK", 16, 2672, 0)
    for extra in (b"\x75", normal, bytes(65535-len(full))):
        assert tx(full+extra) != "OK" and rx(full+extra) == ("OK", 16, 2672, len(extra))
    over = full[:-167]+group(16, 6, 5, areas, 16)
    assert len(over) == 2673 and tx(over) == "Length"
    # Crossing the supported prefix inside a required group is not a complete prefix.
    assert rx(over) == "Omit"
    assert tx(normal*17) == "Count" and rx(normal*17) == ("OK", 16, 496, 31)
    assert rx(normal*16+b"\x75") == ("OK", 16, 496, 1)
    print("A4 Ciphering: 30/31, c0=0/1/2/16, 16/17 groups, 2672/2673/65535, suffix vs cut and 75")


def delay(a):
    x, p = bind(a, "PduSessionModificationRequest", "non_3gpp_delay_budget", "Non3gppDelayBudget")
    assert (x.iei, x.value_min_octets, x.value_max_octets, p.send_min_octets) == (0x73, 3, 65535, 5)
    assert not p.HasField("receive_prefix_octets") and not p.HasField("send_max_octets")
    owner = "Non3gppDelayBudgetEntry"
    pf = a.boolean_guard(owner, "packet_filters", "packet_filter_present")
    qfi = a.boolean_guard(owner, "number_of_qfis", "qfi_present")
    assert (pf, qfi) == (1, 2)
    assert a.fact(owner, "number_of_qfis").bit_width == 8
    nxt, = [a.fact("PduSessionModificationRequest", f.name)
            for f in a.messages["PduSessionModificationRequest"].field
            if a.fact("PduSessionModificationRequest", f.name).iei == 0x36]
    assert (nxt.encoding_order, nxt.length_indicator) == (x.encoding_order+1, 1)

    def parse(v, rx):
        i = count = 0
        while i < len(v):
            if len(v)-i < 3:
                return "Invalid", i, count
            flags = v[i+2]
            i += 3
            if flags & qfi:
                if i == len(v) or v[i]+1 > len(v)-i:
                    return "Invalid", i, count
                n = v[i]
                i += 1
                if 0 in v[i:i+n] or (not rx and any(k > 63 for k in v[i:i+n])):
                    return "Invalid", i, count
                i += n
            if flags & pf:
                return "Incomplete", i, count
            count += 1
        return ("OK" if count else "Invalid"), i, count

    tail = bytes.fromhex("3603010203")
    for h, tx, rx in (
        ("000100", "Length", ("OK", 1, 3, 0)),
        ("00010000", "Invalid", "Omit"),
        ("00010200", "Length", ("OK", 1, 4, 0)),
        ("0001020101", "OK", ("OK", 1, 5, 0)),
        ("000100000200", "OK", ("OK", 2, 6, 0)),
        ("0001020100", "Invalid", "Omit"),
        ("0001030201", "Invalid", "Omit"),
        ("000101", "Incomplete", "Incomplete"),
        ("0001030101", "Incomplete", "Incomplete"),
    ):
        v = bytes.fromhex(h)
        b = frame(x, v)+tail
        assert send(x, p, v, parse) == tx
        result, end = receive(x, p, b, len(b), parse)
        assert result == rx and (end is None if result == "Incomplete" else b[end:] == tail)
        assert receive(x, p, b, 2+len(v), parse) == ("Stop", None)
    v = bytes.fromhex("000100")*21845
    assert len(v) == 65535 and send(x, p, v, parse) == "OK"
    assert send(x, p, v+v[:3], parse) == "Length"
    print("A4 Delay: 3/4/5/6 and 65535, 36 successor, count before PFPI, list rather than entry minimum")


def run(a):
    relay = a.fact("RelayKeyRequest", "relay_key_request_parameters")
    ie = a.ies[a.field("RelayKeyRequest", "relay_key_request_parameters").type_name]
    assert (ie.value_max_octets, relay.value_max_octets, relay.length_indicator) == (65535, 255, 1)
    # Only the mandatory LV occurrence is supported, not an inferred standalone root.
    assert a.uses("RelayKeyRequestParameters") == {("RelayKeyRequest", "relay_key_request_parameters")}
    cipher(a)
    delay(a)
