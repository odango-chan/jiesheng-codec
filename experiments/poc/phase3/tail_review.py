"""Receive-only shape deltas for TS 24.501 V19.6.2, 9.11.4.24 and 9.11.4.34.

Evaluate predicates from the actual declaration image. All lengths below
refer to independently bounded value bytes. No delegated content validation.
"""
from collections import Counter
from copy import deepcopy
from prefix_review import get_fields as unpack, arguments


def run(a, plan):
    lib = a.rc
    rules = dict(plan["auxiliary"]["rules"])
    args = arguments(plan)
    stats = Counter()
    ip = "IpHeaderCompressionConfiguration"
    ecs = "EcsAddress"
    typ, body = ("additional_context_parameters_type", "additional_context_parameters_container")
    ind, auth, plmns = ("information_indicators", "ecs_authentication_methods",
                        "ecs_supported_plmns_information_list")
    address = "type_of_ecs_address"
    flags = (auth+"_indicator",plmns+"_indicator")

    def compile_fields(owner, layout, names):
        # Follow the plan's field -> condition edges. A single guard on the
        # old joint block would hide a legal prefix of this sequence.
        steps = unpack(unpack(rules[layout])["element_layout"])["steps"]
        leaves = [unpack(s) for s in steps[-1-len(names):-1]]
        assert [s["field"] for s in leaves] == names
        result = {}
        for leaf in leaves:
            key = leaf["field"]
            assert leaf["kind"] == lib.NAS_LAYOUT_STEP_KIND_FIELD
            rid = args[owner+"."+key]["condition_rule_id"]
            condition = unpack(unpack(rules[rid])["condition"])
            for direction in (1,2):
                b, = [x for item in condition["bindings"] if (x := unpack(item))["scope"] & direction
                      and unpack(x["field"])["field"] == key
                      and unpack(x["field"])["message"] == "ca.protocol.nas.v1."+owner]
                assert b["presence_relation"] == lib.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
                result[key,direction] = b["expression"]
        return result

    def test(expr, env, remaining=None):
        node = unpack(expr)
        for key, fold in (("all_of",all),("any_of",any)):
            if key in node:
                return fold(test(e,env,remaining) for e in unpack(node[key])["operands"])
        op = unpack(node["operand"])
        if op["kind"] == lib.NAS_CONDITION_OPERAND_KIND_TRAILER_OCTETS:
            assert remaining is not None and remaining >= 0 and "field" not in op
            assert op["operator"] == lib.NAS_CONDITION_OPERATOR_NOT_IN
            return remaining not in op["integer_values"]
        f = unpack(op["field"])["field"]
        if op["kind"] == lib.NAS_CONDITION_OPERAND_KIND_FIELD_PRESENCE:
            assert op["operator"] == lib.NAS_CONDITION_OPERATOR_PRESENT
            return f in env
        assert op["kind"] == lib.NAS_CONDITION_OPERAND_KIND_FIELD_VALUE
        value = env[f]  # Absent flags have no value, even zero.
        if f == address:
            domain = {a.enums["EcsAddressType"][v] for v in op["enum_values"]}
            if op["operator"] == lib.NAS_CONDITION_OPERATOR_IN:
                return value in domain
            assert op["operator"] == lib.NAS_CONDITION_OPERATOR_NOT_EQUALS
            return value not in domain
        assert op["operator"] == lib.NAS_CONDITION_OPERATOR_EQUALS
        return value in op["integer_values"]

    def rx_ip(table, raw, n):
        if n > len(raw) or not 3 <= n <= 255:
            return None
        cur, env = 3, {}
        if test(table[typ,2],env,n-cur):
            env[typ] = raw[cur]
            cur += 1
        if test(table[body,2],env,n-cur):
            env[body] = raw[cur:n]
            cur = n
        assert cur == n
        return env

    def tx(table, names, env):
        return all((key in env) == test(table[key,1],env) for key in names)

    pair = compile_fields(ip,a.delta.IPHC_LAYOUT,[typ,body])
    extent = args[ip+"."+body]
    lo, hi = extent["value_min_octets"], extent["value_max_octets"]
    assert (lo,hi) == (1,251)
    fixed = bytes.fromhex("000001")
    suffix = bytes.fromhex("6603000001")
    assert len(a.uses(ip)) == 4
    for owner, field in sorted(a.uses(ip)):
        site = args[owner+"."+field]
        assert (site["iei"],site["value_min_octets"],site["value_max_octets"]) == (102,3,255)
        for n in range(256):
            value = (fixed+bytes(252))[:n]
            env = rx_ip(pair,value+suffix,n)
            if n < 3:
                assert env is None
            else:
                assert (typ in env,body in env) == (n >= 4,n >= 5)
                if n > 3:
                    assert env[typ] == 0
                if n > 4:
                    assert env[body] == bytes(n-4)
                assert tx(pair,[typ,body],env) == (n != 4)
                assert rx_ip(pair,value[:-1],n) is None
                stats["iphc_bounded"] += 1
            stats["iphc_lengths"] += 1
    for present in (False,True):
        for n in (None,0,1,251,252):
            env = {typ:0} if present else {}
            if n is not None:
                env[body] = bytes(n)
            ok = tx(pair,[typ,body],env) and (body not in env or lo <= n <= hi)
            assert ok == ((not present and n is None) or (present and n in (1,251)))
            stats["iphc_send"] += 1

    group = compile_fields(ecs,a.delta.ECS_LAYOUT,[ind,auth,plmns])
    assert not a.uses(ecs)
    for i, f in enumerate(flags,1):
        meta = args["EcsInformationIndicators."+f]
        assert (meta["bit_msb"],meta["bit_width"]) == (i,1)
    width = args["EcsSupportedPlmnsInformationList.length_of_ecs_supported_plmns_information_list_contents"]
    assert width["bit_width"] == 24
    # Cursor follows a previously validated address and optional spatial
    # validity prefix. Contents of the PLMN list are outside this projection.
    def rx_ecs(table, code, raw, pos, end):
        if not 0 <= pos <= end <= len(raw):
            return None
        env = {address:code}
        if test(table[ind,2],env,end-pos):
            octet = raw[pos]
            pos += 1
            env[ind] = octet
            for j,f in enumerate(flags):
                env[f] = (octet >> j) & 1
        if test(table[auth,2],env,end-pos):
            if pos >= end:
                return None
            env[auth] = raw[pos]
            pos += 1
        if test(table[plmns,2],env,end-pos):
            if end-pos < 3:
                return None
            n = int.from_bytes(raw[pos:pos+3],"big")
            pos += 3
            if n > end-pos:
                return None
            env[plmns] = raw[pos:pos+n]
            pos += n
        return env if pos == end else None

    for code in range(16):
        for n in (0,1):
            assert test(group[ind,2],{address:code},n) == (n == 1 and code in (0,1,2))
            stats["ecs_dispatch"] += 1
    for code, prefix in [(0,bytes.fromhex("00c0000201")), (1,b"\x01"+bytes(16)),
                         (2,b"\x02\x04\x03ecs")]:
        p = len(prefix)
        for mask in (None,0,1,2,3):
            tail = b"" if mask is None else bytes([mask])
            if mask and mask & 1:
                tail += b"\x01"
            if mask and mask & 2:
                tail += bytes.fromhex("00000600000300f110")
            value = prefix+tail
            env = rx_ecs(group,code,value+suffix,p,len(value))
            assert (ind in env,auth in env,plmns in env) == (
                mask is not None,bool(mask and mask&1),bool(mask and mask&2))
            assert tx(group,[ind,auth,plmns],env) == (mask != 0)
            stats["ecs_valid"] += 1
            for k in range(1,len(tail)):
                assert rx_ecs(group,code,value+suffix,p,p+k) is None
                stats["ecs_short"] += 1
            assert rx_ecs(group,code,value[:-1],p,len(value)) is None
        assert rx_ecs(group,code,prefix+b"\x00\x01",p,p+2) is None
        assert rx_ecs(group,code,prefix+b"\x00",p+2,p+1) is None
    for table,key in [(pair,typ),(pair,body),(group,ind)]:
        bad = deepcopy(table)
        bad[key,2] = table[key,1]
        if table is pair:
            # At length 4 the historical type guard leaves a byte behind.
            # The old container guard would consume even an empty remainder.
            if key == typ:
                assert not test(bad[key,2],{},1)
            else:
                assert test(bad[key,2],{typ:0},0)
        else:
            assert not test(bad[ind,2],{address:0},1)
        stats["old_guards_detected"] += 1
    print("Tail review",dict(stats),flush=True)
    return stats
