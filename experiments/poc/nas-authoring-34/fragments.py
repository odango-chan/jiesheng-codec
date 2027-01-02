"""#68 finite protocol witnesses, isolated from Load and all runtime packages.

Only the structural diff reads the pre-repair snapshot. Wire probes below read
the candidate descriptor plus independently stated clause-level expectations.
No output from this experiment is a codec input.
"""
from collections import Counter
from pathlib import Path
import csv
import json
import re
import sys

out = Path(sys.argv[1])
sys.path.insert(0, str(out/'candidate/gen'))
from google.protobuf.descriptor_pb2 import FileDescriptorSet
import nas_rc1_pb2 as nas
import nas_5gsm_ies_pb2 as sm
import nas_5gmm_ies_pb2 as mm

dest = out/'candidate/review'
dest.mkdir(exist_ok=True)
scores = Counter()


def catalog(mode):
    files = FileDescriptorSet.FromString((out/mode/'gen/all.pb').read_bytes()).file
    return {m.name: m for f in files if f.options.HasExtension(nas.MODULE) for m in f.message_type}


def graph(types):
    def walk(k, parents):
        assert k not in parents
        owners.add(k)
        length = len(types[k].field)
        for f in types[k].field:
            child = f.type_name.split('.')[-1]
            if child in types:
                length += walk(child, parents | {k})
        return length

    roots = {k for k, m in types.items() if m.options.HasExtension(nas.MESSAGE)}
    seeds = set(types) - roots - {f.type_name.split('.')[-1] for m in types.values() for f in m.field}
    assert len(roots) == 58 and len(seeds) == 6
    assert all(types[k].options.HasExtension(nas.IE) for k in seeds)
    paths = {}
    used = set()
    for k in sorted(roots | seeds):
        owners = set()
        paths[k] = walk(k, set()), owners
        used.update(owners)
    assert used == types.keys(), set(types)-used
    return paths, roots


types = catalog('candidate')
before = catalog('native')
old, roots = graph(before)
new, current = graph(types)
assert roots == current and old.keys() == new.keys()
assert sum(x[0] for x in old.values()) == 5955
changed = {n for n in types.keys() | before.keys() if types.get(n) != before.get(n)}
# Entry changes may only retarget the ePCO IE, preserving all occurrence options.
epco = {}
for k in sorted(roots):
    prior = type(before[k])()
    prior.CopyFrom(before[k])
    for f in prior.field:
        if f.type_name.endswith('.ExtendedProtocolConfigurationOptions'):
            direction = prior.options.Extensions[nas.MESSAGE].direction
            prefix = {'UE to network': 'Uplink', 'network to UE': 'Downlink'}[direction]
            f.type_name = f.type_name.replace('.ExtendedProtocol', '.'+prefix+'ExtendedProtocol')
            epco[k] = (prefix, f.type_name.split('.')[-1])
    assert prior == types[k], k
assert len(epco) == 15
with (dest/'roots.csv').open('w') as stream:
    csvout = csv.writer(stream)
    csvout.writerow(['root', 'old_paths', 'new_paths', 'changed_types'])
    for k, (n, owners) in new.items():
        touched = changed & (owners | old[k][1])
        if not touched:
            assert old[k] == new[k]
        scores['affected' if touched else 'unchanged'] += 1
        scores['candidate_paths'] += n
        csvout.writerow([k, old[k][0], n, '|'.join(sorted(touched))])
scores['identical_types'] = len(types.keys() - changed)
print('Candidate closure', scores, 'changed types', sorted(changed), flush=True)
assert scores['affected'] == 17
assert scores['candidate_paths'] == 9238 and scores['identical_types'] == 436
assert {n for n in changed if n in roots} == set(epco)
assert all(old[k] == new[k] for k in new.keys()-roots)
# No legacy registry references in module, file, message or nested options.
for path in (out/'candidate/src').rglob('*.proto'):
    if path.name not in ('nas_rc1.proto', 'nas_format.proto', 'options.proto'):
        assert not re.search(r'\b\w*rule_ids?\s*:|\bR-[A-Z0-9]+-|nas_rules\.proto|^\s*rules\s*\{',
                             path.read_text(), re.M), path
assert not any('rule_id:' in str(m.options) for m in types.values())
for m in types.values():
    for f in m.field:
        for ext in (nas.COMPONENT, nas.M, nas.C, nas.O):
            if f.options.HasExtension(ext):
                assert not any(x.name.endswith('rule_id') for x, _ in f.options.Extensions[ext].ListFields())


def pb(obj):
    copy = type(obj).FromString(obj.SerializeToString())
    assert obj == copy
    return copy


def opt(f, role=nas.COMPONENT):
    assert f.GetOptions().HasExtension(role)
    return f.GetOptions().Extensions[role]


def field(d, name):
    return d.fields_by_name[name]


def reject(fn, *args):
    try:
        fn(*args)
    except ValueError:
        scores['rejected_probes'] += 1
    else:
        raise AssertionError((fn, args))


def take(raw, n):
    if len(raw) < n:
        raise ValueError('truncated local region')
    return raw[:n], raw[n:]


def branches(desc, source):
    table = {}
    assert opt(field(desc, source)).value_source == 'derived'
    for f in desc.oneofs[0].fields:
        p = opt(f)
        assert p.discriminator_source_field == source and p.discriminator_source_kind == nas.SIBLING
        assert p.HasField('discriminator') and p.discriminator not in table
        table[p.discriminator] = f
    return table


# Figures 9.11.4.13.7 and .8. Model the disputed affirmative sentence
# using the figure. Presence bitmap directly precedes the fixed slots.
vlan = sm.ExtendedVlanPcpDeiComponent.DESCRIPTOR
spare, = vlan.GetOptions().Extensions[nas.STRUCTURE].fixed_bit_regions
assert (spare.bit_msb, spare.bit_width, spare.value) == (8, 2, 0)
slots = []
for i, f in enumerate(vlan.fields):
    width = {'UInt3': 3, 'Boolean': 1}[f.message_type.name]
    slots.append((f.name, 7-spare.bit_width-i, opt(f, nas.C).bit_msb-width, (1 << width)-1))
assert len(slots) == 2


def encode_vlan(obj):
    result = 0
    for name, flag, shift, mask in slots:
        if obj.HasField(name):
            child = getattr(obj, name)
            if not child.HasField('value') or child.value > mask:
                raise ValueError('missing or oversized slot')
            result |= (1 << flag) | (child.value << shift)
    return result


unique = set()
for b in range(256):
    obj = sm.ExtendedVlanPcpDeiComponent()
    for name, flag, shift, mask in slots:
        if b & (1 << flag):
            value = (b >> shift) & mask
            getattr(obj, name).value = bool(value) if mask == 1 else value
    canonical = (b & 48) | (b & 14 if b & 32 else 0) | (b & 1 if b & 16 else 0)
    assert encode_vlan(pb(obj)) == canonical
    unique.add(canonical)
    scores['vlan_bytes'] += 1
assert len(unique) == 27
bad = sm.ExtendedVlanPcpDeiComponent()
bad.pcp.SetInParent()
reject(encode_vlan, bad)
bad.pcp.value = 8
reject(encode_vlan, bad)

# TS 23.032 table 2a and section 7.3. Boundary probes, no geometry claim.
shapes = branches(mm.SorGeographicalAreaDescription.DESCRIPTOR, 'type_of_shape')
fixed = {0: 6, 1: 7, 3: 10, 8: 8, 9: 13, 10: 12, 11: 12, 12: 17, 13: 12, 14: 17}
assert set(shapes) == fixed.keys() | {5}
polygon = shapes[5].message_type
count = opt(polygon.fields[0])
assert opt(polygon.fields[1]).count_source_field == polygon.fields[0].name
coords = opt(polygon.fields[1].message_type.fields[0])
assert coords.value_max_octets == coords.value_min_octets == 6
assert count.bit_width == 4


def shape_size(b):
    arm = shapes.get(b >> 4)
    if arm is None:
        return None
    p = opt(arm)
    if arm.message_type:
        return (b & 15)*coords.value_max_octets if count.value_min <= b & 15 <= count.value_max else None
    assert p.bit_octet == 2 and p.value_min_octets == p.value_max_octets
    return p.value_min_octets


def area(raw):
    header, raw = take(raw, 1)
    result = mm.SorGeographicalAreaDescriptions()
    for _ in range(header[0]):
        h, raw = take(raw, 1)
        size = shape_size(h[0])
        if size is None:
            raise ValueError('no proven boundary')
        body, raw = take(raw, size)
        f = shapes[h[0] >> 4]
        item = result.descriptions.add()
        if f.message_type:
            for pos in range(0, size, 6):
                item.polygon.points.add(coordinates=body[pos:pos+6])
        else:
            setattr(item, f.name, body)
    return pb(result), raw


def encode_area(obj):
    buf = bytearray([len(obj.descriptions)])
    for item in obj.descriptions:
        name = item.WhichOneof('shape')
        if not name:
            raise ValueError('absent choice')
        f = field(item.DESCRIPTOR, name)
        head = opt(f).discriminator << 4
        if item.type_of_shape and item.type_of_shape != head >> 4:
            raise ValueError('contradictory shape code')
        data = getattr(item, name)
        if f.message_type:
            if not count.value_min <= len(data.points) <= count.value_max:
                raise ValueError('polygon count')
            if data.point_count and data.point_count != len(data.points):
                raise ValueError('contradictory point count')
            head |= len(data.points)
            if any(len(pt.coordinates) != 6 for pt in data.points):
                raise ValueError('coordinate size')
            data = b''.join(pt.coordinates for pt in data.points)
        if len(data) != shape_size(head):
            raise ValueError('wrong shape size')
        buf.append(head)
        buf.extend(data)
    return bytes(buf)


vectors = []
for b in range(256):
    size = fixed.get(b >> 4, 6*(b & 15) if 0x53 <= b <= 0x5f else None)
    assert shape_size(b) == size
    if size is None:
        reject(area, bytes([1, b])+bytes(96))
    elif b >> 4 == 5 or not b & 15:
        vectors.append(bytes([b])+bytes(range(size)))
for a in vectors:
    for b in vectors:
        wire = bytes([2])+a+b
        result, rest = area(wire+b'next')
        assert rest == b'next' and encode_area(result) == wire
        reject(area, wire[:-1])
        scores['shape_pairs'] += 1
bad_area = mm.SorGeographicalAreaDescriptions()
bad_area.descriptions.add(point=bytes(7))
reject(encode_area, bad_area)
wrong_shape, _ = area(b'\x01\x00'+bytes(6))
wrong_shape.descriptions[0].type_of_shape = 3
reject(encode_area, pb(wrong_shape))

# Table 9.11.4.13.1. One concrete bidirectional match-all filter per
# element for framing tests. No policy claim about repeated match-all.
ops = branches(sm.QosRule.DESCRIPTOR, 'rule_operation_code')
assert set(ops) == set(range(1, 7))
assert opt(field(sm.QosRule.DESCRIPTOR, 'rule_operation_code')).bit_width == 3
assert opt(field(sm.QosRule.DESCRIPTOR, 'length_of_qos_rule')).bit_width == 16
match_tag = opt(field(sm.PacketFilterComponent.DESCRIPTOR, 'match_all')).discriminator
assert match_tag == 1
for code, arm in ops.items():
    body = arm.message_type
    length = opt(body.fields[0])
    assert length.bit_width == 4 and length.value_source == 'derived'
    lists = [f for f in body.fields if f.is_repeated]
    if lists:
        assert opt(lists[0]).count_source_field == body.fields[0].name
    for n in range(16):
        allowed = n == 0 if code in (2, 6) else n > 0 if code in (3, 5) else True
        assert (length.value_min <= n <= length.value_max) == allowed
        scores['count_shapes'] += 1
    for first in (False, True):
        for second in (False, True):
            valid = first and second if code == 1 else not (first or second) if code == 2 else first or not second
            fields = body.fields_by_name
            if 'tail' in fields:
                tail = fields['tail'].message_type
                assert [f.name for f in tail.fields] == ['precedence', 'flow']
                assert fields['tail'].GetOptions().HasExtension(nas.C)
                assert tail.fields[1].GetOptions().HasExtension(nas.C)
                assert not tail.fields[0].GetOptions().HasExtension(nas.C)
                possible = first or not second
            else:
                possible = (first == ('precedence' in fields) and second == ('flow' in fields))
            assert valid == possible
            scores['tail_shapes'] += 1


def parse_rule(data, uplink):
    prefix, rest = take(data, 3)
    local, rest = take(rest, int.from_bytes(prefix[1:], 'big'))
    octet, local = take(local, 1)
    code, dqr, n = octet[0] >> 5, bool(octet[0] & 16), octet[0] & 15
    if code not in ops:
        raise ValueError('reserved')
    obj = sm.QosRule()
    obj.qos_rule_identifier.value = prefix[0]
    obj.dqr.value = dqr
    body = getattr(obj, ops[code].name)
    body.SetInParent()
    limit = opt(body.DESCRIPTOR.fields[0])
    if not limit.value_min <= n <= limit.value_max:
        raise ValueError('operation count')
    for _ in range(n):
        if hasattr(body, 'identifiers'):
            ident, local = take(local, 1)
            body.identifiers.add().identifier.value = ident[0] & 15
        else:
            raw, local = take(local, 3)
            assert raw[1:] == bytes([1, match_tag])
            f = body.filters.add(direction=raw[0] >> 4)
            f.identifier.value = raw[0] & 15
            f.components.add().match_all.SetInParent()
    if hasattr(body, 'tail'):
        if not local:
            return pb(obj), rest
        tail = body.tail
    else:
        tail = body
    if hasattr(tail, 'precedence'):
        prec, local = take(local, 1)
        tail.precedence.value = prec[0]
        if local or not field(tail.DESCRIPTOR, 'flow').GetOptions().HasExtension(nas.C):
            raw, local = take(local, 1)
            tail.flow.qos_flow_identifier = raw[0] & 63
            if uplink:
                tail.flow.segregation.value = bool(raw[0] & 64)
    if local:
        raise ValueError('excess trailer')
    return pb(obj), rest


def emit_rule(obj, uplink):
    name = obj.WhichOneof('operation')
    if not name or not obj.dqr.HasField('value') or not obj.qos_rule_identifier.HasField('value'):
        raise ValueError('missing input')
    code = opt(field(obj.DESCRIPTOR, name)).discriminator
    body = getattr(obj, name)
    items = next((getattr(body, f.name) for f in body.DESCRIPTOR.fields if f.is_repeated), [])
    n = len(items)
    if obj.rule_operation_code and obj.rule_operation_code != code:
        raise ValueError('contradictory operation')
    if body.count and body.count != n:
        raise ValueError('contradictory filter count')
    bounds = opt(body.DESCRIPTOR.fields[0])
    if not bounds.value_min <= n <= bounds.value_max:
        raise ValueError('count')
    buf = bytearray([(code << 5) | (obj.dqr.value << 4) | n])
    for f in items:
        if hasattr(f, 'direction'):
            assert f.components[0].WhichOneof('component') == 'match_all'
            buf.extend([(f.direction << 4) | f.identifier.value, 1, match_tag])
        else:
            buf.append(f.identifier.value)
    tail = body
    if hasattr(body, 'tail'):
        tail = body.tail if body.HasField('tail') else None
    if tail is not None and hasattr(tail, 'precedence'):
        if not tail.precedence.HasField('value') or tail.precedence.value == 80:
            raise ValueError('missing or reserved precedence')
        buf.append(tail.precedence.value)
        if tail.HasField('flow'):
            f = tail.flow
            qfi = f.qos_flow_identifier
            if not f.HasField('qos_flow_identifier') or not int(not uplink) <= qfi <= 63:
                raise ValueError('invalid QFI for sender')
            if uplink != f.segregation.HasField('value'):
                raise ValueError('direction')
            buf.append(qfi | (int(f.segregation.value) << 6))
        elif not field(tail.DESCRIPTOR, 'flow').GetOptions().HasExtension(nas.C):
            raise ValueError('missing mandatory binding')
    if obj.length_of_qos_rule and obj.length_of_qos_rule != len(buf):
        raise ValueError('contradictory rule length')
    return bytes([obj.qos_rule_identifier.value])+len(buf).to_bytes(2, 'big')+buf


def frame(body):
    return b'\x01'+len(body).to_bytes(2, 'big')+body


delete = bytes.fromhex('01 00 01 40')
for ul in (False, True):
    for code in range(8):
        for n in range(16):
            filters = bytes(range(n)) if code == 5 else b''.join(bytes([48+i, 1, 1]) for i in range(n))
            for length in range(4):
                trailer = bytes([0, 64 if ul else 1, 0])[:length]
                wire = frame(bytes([code*32+n])+filters+trailer)
                ok = (code in (1, 4) or (code in (3, 5) and n > 0) or (code in (2, 6) and n == 0))
                ok &= length == 2 if code == 1 else length == 0 if code == 2 else length < 3
                if ok:
                    obj, rest = parse_rule(wire+delete, ul)
                    assert rest == delete and emit_rule(obj, ul) == wire
                    reject(parse_rule, wire[:-1], ul)
                    scores['qos_frame_pass'] += 1
                else:
                    reject(parse_rule, wire+delete, ul)
                    scores['qos_frame_reject'] += 1
reject(parse_rule, frame(bytes.fromhex('21 30 01'))+delete, True)
for supplied in ('length_of_qos_rule', 'rule_operation_code'):
    wrong, _ = parse_rule(delete, True)
    setattr(wrong, supplied, 4)
    reject(emit_rule, pb(wrong), True)
wrong, _ = parse_rule(delete, True)
wrong.delete_rule.count = 1
reject(emit_rule, pb(wrong), True)
for value in (0, 1, 63):
    for ul in (False, True):
        wire = frame(bytes([32, 0, value]))
        obj, _ = parse_rule(wire, ul)
        if ul or value:
            assert emit_rule(obj, ul) == wire
        else:
            reject(emit_rule, obj, ul)
        obj.create.precedence.value = 80
        reject(emit_rule, obj, ul)
dl_spare, _ = parse_rule(frame(bytes([32, 1, 65])), False)
assert emit_rule(dl_spare, False) == frame(bytes([32, 1, 1]))

# TS 24.008 fig. 10.5.136 & table 10.5.154. Project the tag sets
# independently of the clause oracle. The exact tag wins over an open arm.
def tags(desc):
    table = {}
    default = None
    for f in desc.oneofs[0].fields:
        if f.GetOptions().HasExtension(nas.COMPONENT):
            p = opt(f)
            assert p.iei_width_bits == 16 and p.format in (nas.TLV, nas.TLV_E)
            assert p.iei not in table
            table[p.iei] = ((f.name,), 1+int(p.format == nas.TLV_E), f)
        elif f.message_type.oneofs:
            child, default = tags(f.message_type)
            assert not table.keys() & child.keys()
            for tag, (path, width, attr) in child.items():
                table[tag] = ((f.name,)+path, width, attr)
            default = (f.name,)+default
        else:
            assert opt(f.message_type.fields[0]).bit_width == 16
            assert opt(f.message_type.fields[1]).format == nas.LV
            default = (f.name,)
    return table, default


def reach(obj, path):
    for name in path:
        obj = getattr(obj, name)
    return obj


def parse_epco(cls, raw):
    msg = cls()
    head, raw = take(raw, 1)
    msg.header.configuration_protocol.value = head[0] & 7
    while raw:
        tag, raw = take(raw, 2)
        key = int.from_bytes(tag, 'big')
        if key in protocols:
            if msg.additional_parameters:
                raise ValueError('protocol after container')
            size, raw = take(raw, 1)
            content, raw = take(raw, size[0])
            msg.protocol_options.add(protocol_identifier=key, contents=content)
            continue
        path, width, f = table.get(key, (fallback, 1, None))
        length, raw = take(raw, width)
        content, raw = take(raw, int.from_bytes(length, 'big'))
        if f and f.message_type == sm.EpcoSupportIndicator.DESCRIPTOR and content:
            content = b''  # discard only the contents after bounding this unit
        unit = msg.additional_parameters.add()
        owner = reach(unit, path[:-1])
        if f is None:
            unknown = getattr(owner, path[-1])
            unknown.container_identifier = key
            unknown.contents = content
        elif not f.message_type:
            setattr(owner, path[-1], content)
        elif f.message_type == sm.EpcoSupportIndicator.DESCRIPTOR:
            reach(unit, path).SetInParent()
        elif f.message_type == sm.RequestedQosRules.DESCRIPTOR:
            target = reach(unit, path)
            while content:
                obj, content = parse_rule(content, False)
                target.qos_rules.add().CopyFrom(obj)
        else:
            raise ValueError('outside the typed content sample')
    return pb(msg)


def emit_epco(msg):
    buf = bytearray([128 | msg.header.configuration_protocol.value])
    for item in msg.protocol_options:
        if item.protocol_identifier not in protocols:
            raise ValueError('not a known protocol')
        buf.extend(item.protocol_identifier.to_bytes(2, 'big')+len(item.contents).to_bytes(1, 'big')+item.contents)
    for unit in msg.additional_parameters:
        node = unit
        while True:
            arm = node.WhichOneof('value')
            if not arm:
                raise ValueError('missing unit')
            f = field(node.DESCRIPTOR, arm)
            val = getattr(node, arm)
            if f.GetOptions().HasExtension(nas.COMPONENT):
                p = opt(f)
                key, width = p.iei, 1+int(p.format == nas.TLV_E)
                if f.message_type == sm.EpcoSupportIndicator.DESCRIPTOR:
                    content = b''
                elif f.message_type == sm.RequestedQosRules.DESCRIPTOR:
                    content = b''.join(emit_rule(r, False) for r in val.qos_rules)
                else:
                    content = val
                if p.HasField('value_max_octets') and not p.value_min_octets <= len(content) <= p.value_max_octets:
                    raise ValueError('content size')
                break
            if f.message_type.oneofs:
                node = val
                continue
            key, width, content = val.container_identifier, 1, val.contents
            if key in table or key in protocols:
                raise ValueError('shadowed tag')
            break
        buf.extend(key.to_bytes(2, 'big')+len(content).to_bytes(width, 'big')+content)
    return bytes(buf)


for root, (direction, type_name) in epco.items():
    cls = getattr(sm, type_name)
    desc = cls.DESCRIPTOR
    protocol = field(desc, 'protocol_options').message_type
    protocols = set(protocol.fields[0].enum_type.values_by_number)-{0}
    assert protocols == {0xc021, 0xc023, 0xc223, 0x8021}
    assert opt(protocol.fields[1]).format == nas.LV
    table, fallback = tags(field(desc, 'additional_parameters').message_type)
    ul = direction == 'Uplink'
    wide = {0x41, 0x51, 0x56} | (set() if ul else {0x23, 0x24, 0x30, 0x31, 0x32})
    assert {key for key, (_, width, _) in table.items() if width == 2} == wide
    for key in (0x23, 0x24, 0x30, 0x31, 0x32, 0x41, 0x51, 0x56):
        width = table[key][1] if key in table else 1
        assert width == 1+int(key in wide)
        for n in (0, 1, 255, 256, 65535, 65536):
            assert (n < 1 << (8*width)) == (n <= (65535 if key in wide else 255))
        scores['epco_width_sites'] += 1
    # Table data gives the DNS, indicator and QoS fragments. Synthetic
    # protocol contents below exercise boundaries only.
    dns = bytes.fromhex('00 0d 00' if ul else '00 0d 04 c0 00 02 01')
    payload = bytes.fromhex('00 23 00 00 24 00') if ul else bytes.fromhex('00 23 00 04')+delete
    for lead in (b'', bytes.fromhex('c0 21 01 00')):
        frame_bytes = b'\x80'+lead+dns+payload+bytes.fromhex('00 51 00 01 55')
        msg = parse_epco(cls, frame_bytes)
        assert len(msg.protocol_options) == bool(lead)
        assert emit_epco(msg) == frame_bytes
        reject(parse_epco, cls, frame_bytes[:-1])
        reject(parse_epco, cls, frame_bytes+bytes.fromhex('c0 21 00'))
        scores['epco_roundtrips'] += 1
    if ul:
        assert emit_epco(parse_epco(cls, bytes.fromhex('80 00 23 01 ff')+dns)) == bytes.fromhex('80 00 23 00')+dns
    bad = cls()
    reach(bad.additional_parameters.add(), fallback).container_identifier = 0x23
    reject(emit_epco, bad)
    wrong = cls()
    wrong.protocol_options.add(protocol_identifier=0x0d)
    reject(emit_epco, wrong)

print('Candidate scoped witnesses', dict(scores), flush=True)
(dest/'results.json').write_text(json.dumps(dict(
    scope='NAS fragment comparisons and full descriptor graph only',
    full_equivalence='not established', tested=scores, changed_types=sorted(changed),
    assumptions=['VLAN figure over conflicting text', 'only the four named protocol IDs',
                 'conditional tail by bounded remainder', 'direction and reserved-value checks in tests only']),
    indent=2, sort_keys=True))

# Share the compiled descriptors and local probes with the incremental audit.
from factoring import audit
audit(dest, before, types, new, parse_rule, emit_rule)

from component_audit import audit as check_components
check_components(out, dest, before, types, new)

from residual import audit as check_remaining
check_remaining(out, dest, new)
