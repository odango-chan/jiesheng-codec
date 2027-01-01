"""Review-only reachability and differential witnesses. Never an input to Load."""
import csv
import json
import sys
from collections import Counter, defaultdict
from pathlib import Path

out = Path(sys.argv[1])
sys.path.insert(0, str(out/'native/gen'))
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from core import options_pb2 as core
import nas_rc1_pb2 as nas

dest = out/'comparison'
dest.mkdir(exist_ok=True)


def read(mode):
    return {f.name: f for f in FileDescriptorSet.FromString((out/mode/'gen/all.pb').read_bytes()).file}


def save(name, rows):
    with (dest/name).open('w', newline='') as dst:
        writer = csv.DictWriter(dst, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def join(names):
    return '|'.join(sorted(names))


def qualify(f, m):
    return f.package + '.' + m.name


files = read('native')
business = [f for f in files.values() if f.options.HasExtension(nas.MODULE)]
types = {qualify(f, m): m for f in business for m in f.message_type}
enums = {qualify(f, e): f.name for f in business for e in f.enum_type}
enums.update({qualify(f, m)+'.'+e.name: f.name for f in business for m in f.message_type for e in m.enum_type})
roots = {f.options.Extensions[core.PROFILE].ROOT.lstrip('.') for f in files.values()
         if f.options.HasExtension(core.PROFILE)}
assert roots == {k for k, m in types.items() if m.options.HasExtension(nas.MESSAGE)}
incoming = defaultdict(list)
for n, m in types.items():
    for f in m.field:
        incoming[f.type_name.lstrip('.')].append(n+'.'+f.name)

seeds = set(types) - roots - set(incoming)
assert len(roots) == 58 and len(seeds) == 6
assert all(types[k].options.HasExtension(nas.IE) for k in seeds)
print('Standalone', join(x.split('.')[-1] for x in seeds))
from_roots = defaultdict(set)
paths = Counter()


def expand(k, root, parents):
    assert k not in parents
    from_roots[k].add(root)
    if k not in types:
        return
    for field in types[k].field:
        paths[root] += 1
        if field.type_name:
            expand(field.type_name.lstrip('.'), root, parents | {k})


for k in sorted(roots | seeds):
    expand(k, k, set())
assert all(from_roots[n] for n in types)
direct = {n for n in types if from_roots[n] & roots}
print('Closure', len(direct), len(types)-len(direct), sum(paths[k] for k in roots), sum(paths[k] for k in seeds))
assert (len(direct), sum(paths.values())) == (435, 5955)
inventory = []
for fd in business + [files['common/types.proto']]:
    definitions = [qualify(fd, m) for m in fd.message_type] + [n for n, path in enums.items() if path == fd.name]
    if not definitions:
        continue
    owners = set().union(*(from_roots[n] for n in definitions))
    print('File', fd.name, 'types', len(definitions), 'message roots', len(owners & roots),
          'seeds', len(owners & seeds), 'unused', [n for n in definitions if not from_roots[n]])
    for n in definitions:
        inventory.append(dict(file=fd.name, symbol=n, kind='enum' if n in enums else 'message',
                              references=len(incoming[n]), message_roots=join(from_roots[n] & roots),
                              independent=join(from_roots[n] & seeds)))
save('dependencies.csv', inventory)
save('entry-paths.csv', [dict(root=k, origin='message' if k in roots else 'standalone', paths=paths[k])
                         for k in sorted(roots | seeds)])
for item in ['AdditionalParameter', 'ExtendedVlanPcpDeiComponent', 'SorGeographicalAreaDescription',
             'QosRule', 'ServiceLevelAaParameter', 'Non3gppDelayBudgetEntry', 'PayloadContainer']:
    reaches = from_roots['ca.protocol.nas.v1.'+item]
    print('Reach', item, len(reaches & roots), len(reaches & seeds))

# Archived bindings identify the old effect's exposure. Use the new graph
# for reachability, never for deciding a valid direction or packet.
prior = read('draft')
reg = {r.id: r for r in prior['nas_rules.proto'].options.Extensions[nas.MODULE].rules}
history = {row['id']: row for row in csv.DictReader((out/'rule-audit/rules.csv').open())}
assert len(reg) == 833 and reg.keys() == history.keys()
owner_sets = defaultdict(set)


def keys(msg):
    for field, value in msg.ListFields():
        for v in value if field.is_repeated else [value]:
            if field.message_type:
                yield from keys(v)
            elif field.name.endswith('rule_id') and v:
                yield v


for fd in prior.values():
    for m in fd.message_type:
        k = qualify(fd, m)
        if k not in types:
            continue
        for opt in [m.options, *(f.options for f in m.field)]:
            for rid in keys(opt):
                owner_sets[rid].add(k)
for rid, row in reg.items():
    if row.HasField('element_layout'):
        owner_sets[rid].add(row.element_layout.element_message)
    for binding in row.condition.bindings:
        owner_sets[rid].add(binding.field.message)
    for ref in row.consistency.fields:
        owner_sets[rid].add(ref.message)
    if row.consistency.sequence_pairing.list_field.message:
        owner_sets[rid].add(row.consistency.sequence_pairing.list_field.message)
assert not set(owner_sets) - set(reg)
while True:
    size = sum(map(len, owner_sets.values()))
    for rid, row in reg.items():
        for child in keys(row):
            owner_sets[child].update(owner_sets[rid])
    if size == sum(map(len, owner_sets.values())):
        break

exposure = Counter()
report = []
for rid, record in history.items():
    owners = owner_sets[rid]
    assert owners <= types.keys()
    hits = set().union(*(from_roots[k] for k in owners))
    role = 'message' if hits & roots else 'independent' if hits else 'unresolved'
    exposure[role] += 1
    report.append(dict(rule=rid, family=record['kind'], prior_status=record['status'],
                       prior_action=record['action'], potential=role, structural_owners=join(owners),
                       roots=join(hits & roots), independent=join(hits & seeds)))
print('Prior effects by potential type reach', exposure)
save('prior-exposure.csv', report)


# Local protocol fragments. These are observations, not a decoder.
finite = json.loads((dest/'results.json').read_text())['cases']
assert finite['epco_width_delta'] == 11 and finite['epco_equal'] == 5
prefix = 'ca.protocol.nas.v1.'


def member(t, name):
    return next(f for f in t.field if f.name == name)


width = member(types[prefix+'AdditionalParameter'], 'length').options.Extensions[nas.M].bit_width // 8
ul = bytes.fromhex('00 23 00 00 24 00')
dl = bytes.fromhex('00 23 00 04 01 00 01 40')
assert width == 1 and ul[2] == 0 and ul[2+width:] == bytes.fromhex('00 24 00')
assert int.from_bytes(dl[2:4], 'big') == len(dl)-4 and dl[2:2+width] == b'\0'
# TS 24.501 figures 9.11.4.13.7/8 vs conflicting affirmative wording.
vlan = types[prefix+'ExtendedVlanPcpDeiComponent']
assert [f.name for f in vlan.field] == ['pcp_present', 'dei_present', 'pcp', 'dei']
projection = set()
conflict = []
for b in range(256):
    p, d = bool(b & 32), bool(b & 16)
    if p != d:
        conflict.append(b)
    if b < 64:
        projection.add(((b >> 1) & 7 if p else None, b & 1 if d else None))
assert len(projection) == 27 and len(conflict) == 128 and sum(b < 64 for b in conflict) == 32

# TS 23.032 table 2a, sizes only. No geometric or reserved-bit validation.
boundary = prior['nas_rules.proto'].options.Extensions[nas.BOUNDARY]
fixed = {r.code: r.fixed for r in boundary.rows if r.fixed}
assert fixed == {0: 6, 1: 7, 3: 10, 8: 8, 9: 13, 10: 12, 11: 12, 12: 17, 13: 12, 14: 17}
assert [(r.code, r.per_point) for r in boundary.rows if r.per_point] == [(5, 6)]
assert (boundary.min_points, boundary.max_points) == (3, 15)
shape = types[prefix+'SorGeographicalAreaDescription']
assert member(shape, 'shape_description').type == 12  # TYPE_BYTES
sizes = {b: fixed.get(b >> 4, 6*(b & 15) if 0x53 <= b <= 0x5f else None) for b in range(256)}
assert sum(n is None for n in sizes.values()) == 83


def spans(data):
    pos = 1
    ends = []
    for _ in range(data[0]):
        if pos >= len(data) or sizes[data[pos]] is None:
            return None
        pos += 1 + sizes[data[pos]]
        ends.append(pos)
    return ends if pos == len(data) else None


for n in range(3, 16):
    pair = bytes([2, 0x50+n]) + bytes(6*n) + bytes(7)
    assert spans(pair) == [2+6*n, len(pair)]
    assert spans(pair[:-1]) is None and spans(pair+b'\0') is None
assert spans(bytes.fromhex('01 52') + bytes(12)) is None
assert spans(bytes.fromhex('01 f0')) is None

# TS 24.501 table 9.11.4.13.1. Reserved operations 0/7 excluded.
qos = types[prefix+'QosRule']
op = member(qos, 'rule_operation_code').type_name.lstrip('.')
values = {v.name: v.number for f in business for e in f.enum_type if qualify(f, e) == op for v in e.value}
count = reg['R-COUNT-QOSRULE-PACKET-FILTERS'].count
cases = {values[name]: c for c in count.cases for name in c.when_enum_value}
local = member(qos, 'number_of_packet_filters').options.Extensions[nas.COMPONENT]
checks = []
for code in range(1, 7):
    case = cases.get(code)
    for n in range(16):
        valid = n == 0 if code in (2, 6) else n >= 1 if code in (3, 5) else True
        if case and case.source == nas.NAS_COUNT_SOURCE_CONSTANT:
            old = n == case.constant
        else:
            old = (case.min_count if case else count.min_count) <= n <= count.max_count
        assert valid == old and local.value_min <= n <= local.value_max
        checks.append(dict(operation=code, count=n, valid_count=valid, local_range=True))
assert sum(c['valid_count'] for c in checks) == 64
save('qos-counts.csv', checks)
for m in (qos, next(m for fd in prior.values() for m in fd.message_type if m.name == 'QosRule')):
    qfi = member(m, 'qos_flow_identifier').options.Extensions[nas.C]
    precedence = member(m, 'qos_rule_precedence').options.Extensions[nas.C]
    assert (qfi.value_min, qfi.value_max) == (1, 63) and precedence.value_min <= 80 <= precedence.value_max

summary = dict(equivalent=False, scope='structural potential and local fragments only',
               historical_exposure=exposure, roots=len(roots), seeds=len(seeds),
               reachable=len(direct), standalone_only=len(types)-len(direct),
               epco_ul=ul.hex(), epco_dl=dl.hex(), vlan_flag_disagreement=conflict,
               vlan_high_spares_zero_projections=len(projection), shape_body_octets=sizes,
               qos_valid_counts=64, qos_local_range_only=32)
(dest/'review-summary.json').write_text(json.dumps(summary, indent=2))
print('ePCO UL/DL fragments, VLAN 128/256 flag differences, SOR 13 adjacent pairs, QoS 64/96 counts')
