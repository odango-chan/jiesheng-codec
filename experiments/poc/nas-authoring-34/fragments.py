"""#68 finite protocol witnesses, isolated from Load and all runtime packages.

Only the structural diff reads the pre-repair snapshot. Wire probes below read
the candidate descriptor plus independently stated clause-level expectations.
No output from this experiment is a codec input.
"""
from collections import Counter
from pathlib import Path
import csv
import json
import sys

out = Path(sys.argv[1])
sys.path.insert(0, str(out/'candidate/gen'))
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from google.protobuf import message_factory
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
        data = getattr(item, name)
        if f.message_type:
            if not count.value_min <= len(data.points) <= count.value_max:
                raise ValueError('polygon count')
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
print('Candidate initial finite cases', scores)
