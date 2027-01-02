"""Review-only reachability and differential witnesses. Never an input to Load."""
import csv
import json
import os
import shutil
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict
from pathlib import Path

out = Path(sys.argv[1])
sys.path.insert(0, str(out/'native/gen'))
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from core import options_pb2 as core
import nas_rc1_pb2 as nas
from nas_5gmm_ies_pb2 import SorGeographicalAreaDescriptions
from nas_5gsm_ies_pb2 import ExtendedProtocolConfigurationOptions, QosRule, ServiceLevelAaContainer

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
slots = Counter()


def expand(k, root, parents):
    assert k not in parents
    from_roots[k].add(root)
    if k not in types:
        return
    for field in types[k].field:
        paths[root] += 1
        slots[root, k] += 1
        if field.type_name:
            expand(field.type_name.lstrip('.'), root, parents | {k})


for k in sorted(roots | seeds):
    expand(k, k, set())
assert all(from_roots[n] for n in types)
direct = {n for n in types if from_roots[n] & roots}
print('Closure', len(direct), len(types)-len(direct), sum(paths[k] for k in roots), sum(paths[k] for k in seeds))
assert (len(direct), sum(paths.values())) == (435, 5955)
assert (sum(paths[k] for k in roots), sum(paths[k] for k in seeds)) == (5866, 89)
# phase3/scope_review.py attributes by declaring type across all calls.
shared = [(r, k, n) for (r, k), n in slots.items() if r in seeds and k in direct]
print('Standalone paths through message-reachable types', shared)
assert sum(n for _, _, n in shared) == 7
assert sum(n for (_, k), n in slots.items() if k in direct) == 5873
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
assert exposure == {'message': 795, 'independent': 38}
print('Prior effects by potential type reach', exposure)
save('prior-exposure.csv', report)


# Local protocol fragments. These are observations, not a decoder.
finite = json.loads((dest/'results.json').read_text())['cases']
assert finite['epco_width_delta'] == 11 and finite['epco_equal'] == 5
prefix = 'ca.protocol.nas.v1.'


def member(t, name):
    return next(f for f in t.field if f.name == name)


width = member(types[prefix+'AdditionalParameter'], 'length').options.Extensions[nas.M].bit_width // 8
# TS 24.008 figure 10.5.136, two-octet keys in each direction.
epco = reg['R-EPCO-CONTAINER-LENGTH-WIDTH'].length_width
assert epco.default_width == nas.NAS_LENGTH_INDICATOR_ONE_OCTET
for direction, ids in [(nas.NAS_MESSAGE_DIRECTION_MS_TO_NETWORK, {0x41, 0x51, 0x56}),
                       (nas.NAS_MESSAGE_DIRECTION_NETWORK_TO_MS, {0x23, 0x24, 0x30, 0x31, 0x32, 0x41, 0x51, 0x56})]:
    assert {c.when_value for c in epco.cases if c.direction == direction and
            c.width == nas.NAS_LENGTH_INDICATOR_TWO_OCTETS} == ids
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
assert member(shape, 'shape_description').type == member(shape, 'shape_description').TYPE_BYTES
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

# Negative controls in a disposable copy, never fall back to the official tree.
sources = out/'native/src'
entries = sorted(sources.glob('entry/*.proto'))
support = {'core/options.proto', 'nas_rc1.proto', 'nas_format.proto'}
shared_files = {str(p.relative_to(sources)) for p in sources.rglob('*.proto') if p not in entries} - support
assert len(entries) == len(roots) and len(shared_files) == 8
assert {row['file'] for row in inventory if row['message_roots']} == shared_files
with tempfile.TemporaryDirectory() as temp:
    base = Path(temp)/'isolated'
    shutil.copytree(sources, base)
    cmd = ['protoc', '-I.', '-I'+os.environ['RUNNER_TEMP']+'/pb/include',
           '--descriptor_set_out=entry.pb', 'entry/RegistrationRequest.proto']
    subprocess.run(cmd, cwd=base, check=True)
    for path in sorted(shared_files):
        copy = base/path
        copy.rename(base/'omitted')
        p = subprocess.run(cmd, cwd=base, capture_output=True, text=True)
        assert p.returncode and f'Import "{path}" was not found' in p.stderr, (path, p.stderr[:500])
        (base/'omitted').rename(copy)
print('Removed each of eight non-entry sources in isolation, all eight imports failed as expected')
unused = [r['symbol'] for r in inventory if not r['message_roots'] and not r['independent']]
assert unused == [prefix+'PacketFilterComponentType']
codes = {v.number for f in business for e in f.enum_type if qualify(f, e) in unused for v in e.value}
arms = types[prefix+'PacketFilterComponent'].field
labels = [f.options.Extensions[nas.COMPONENT].discriminator for f in arms if f.name != 'unknown']
assert len(labels) == len(set(labels)) == 25 and set(labels) == codes - {0}
print('No field type edge to', unused, '25 distinct nonzero numbers match 25 explicit arm keys')


# Two *PB* partitions, same projected NAS octets. Only the first meets the
# polygon boundary. All-zero coordinates test framing, not geometry.
def partition(first):
    obj = SorGeographicalAreaDescriptions()
    for header, n in [(0x53, first), (0, 24-first)]:
        item = obj.descriptions.add(shape_description=bytes(n))
        item.type_of_shape.value = header
    copy = type(obj).FromString(obj.SerializeToString())
    assert obj == copy
    return bytes([len(copy.descriptions)]) + b''.join(
        bytes([e.type_of_shape.value])+e.shape_description for e in copy.descriptions)


assert partition(18) == partition(17) and spans(partition(18)) == [20, 27]
# Clause-level presence, irrespective of actual procedure, direction or QFI value.
tail_rows = []
for code in range(1, 7):
    for first in (False, True):
        for second in (False, True):
            msg = QosRule(rule_operation_code=code)
            if first:
                msg.qos_rule_precedence = 0
            if second:
                msg.qos_flow_identifier = 1
                msg.segregation.value = False
            copy = QosRule.FromString(msg.SerializeToString())
            assert (copy.HasField('qos_rule_precedence'), copy.HasField('qos_flow_identifier')) == (first, second)
            valid = first and second if code == 1 else not (first or second) if code == 2 else first or not second
            tail_rows.append(dict(operation=code, precedence=first, qfi_octet=second, clause_shape=valid))
assert sum(x['clause_shape'] for x in tail_rows) == 14
save('qos-tail.csv', tail_rows)
# Compare the current oracle (not the older pre-correction modification policy).
def trailers(expr):
    if expr.HasField('operand'):
        if expr.operand.kind == nas.NAS_CONDITION_OPERAND_KIND_TRAILER_OCTETS:
            yield tuple(expr.operand.integer_values)
    for part in [expr.all_of, expr.any_of]:
        for child in part.operands:
            yield from trailers(child)


for suffix, expected in [('PRECEDENCE', [(1, 2)]), ('QFI-OCTET', [(2,), (2,)])]:
    bindings = reg['R-QOSRULE-'+suffix].condition.bindings
    assert [v for b in bindings for v in trailers(b.expression)] == expected

# Historical service-level AA pairing is directional. Repeated preserves
# order, including orders that missed the historical adjacency constraint.
aa_width = reg['R-SERVICE-LEVEL-AA-PARAMETER-LENGTH-WIDTH'].length_width
assert {c.when_value: c.width for c in aa_width.cases} == {
    10: nas.NAS_LENGTH_INDICATOR_NONE, 112: nas.NAS_LENGTH_INDICATOR_TWO_OCTETS,
    **{i: nas.NAS_LENGTH_INDICATOR_ONE_OCTET for i in (16, 32, 48, 64, 80)}}
pairing = reg['R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING'].consistency.sequence_pairing
assert pairing.adjacent and not pairing.one_to_one
assert list(pairing.first_values) == [64] and list(pairing.second_values) == [112]
for tags in [[64, 112], [112, 64], [112], [64]]:
    msg = ServiceLevelAaContainer()
    for tag in tags:
        msg.parameters.add(parameter_type=tag)
    assert [e.parameter_type for e in type(msg).FromString(msg.SerializeToString()).parameters] == tags
print('SOR two splits, QoS 14/24 clause shapes, AA four tag orders (PB representability only)')

# TS 24.008 table 10.5.154. A one-octet-length DNS IPv4 request (000D)
# can start the additional list, before any of the eight old marker values.
markers, = (s.terminator_values for s in reg['R-EPCO-CONTAINER-LAYOUT'].element_layout.steps
            if s.field == 'protocol_options')
assert len(markers) == 8 and 0x0d not in markers
units = bytes.fromhex('00 0d 00 00 23 00')
assert int.from_bytes(units[:2], 'big') not in markers and int.from_bytes(units[3:5], 'big') in markers
a, b = ExtendedProtocolConfigurationOptions(), ExtendedProtocolConfigurationOptions()
a.additional_parameters.add(container_identifier=13).unknown.contents = b''
b.protocol_options.add(protocol_identifier=13, contents=b'')
for obj in (a, b):
    obj.additional_parameters.add(container_identifier=35).qos_rules_two_octet_length_support.SetInParent()
    assert type(obj).FromString(obj.SerializeToString()) == obj
    ids = [x.protocol_identifier for x in obj.protocol_options] + [
        x.container_identifier for x in obj.additional_parameters]
    assert b''.join(i.to_bytes(2, 'big') + b'\0' for i in ids) == units
assert a != b
# New occurrence-level tuples still carry all eight old aliases, including
# the message context. Check multiplicity, no reliance on a deleted ID.
before = Counter((x.primary_iei, x.alternate_iei, x.iei_width_bits, x.message_type_code, x.message_name)
                 for r in reg.values() if r.HasField('alternate_iei') for x in [r.alternate_iei])
after = Counter()
for k in roots:
    meta = types[k].options.Extensions[nas.MESSAGE]
    for f in types[k].field:
        if f.options.HasExtension(nas.O):
            opt = f.options.Extensions[nas.O]
            for alt in opt.alternate_iei:
                after[opt.iei, alt.iei, alt.iei_width_bits, meta.message_type_code, meta.name] += 1
assert before == after and sum(before.values()) == 8
print('DNS 000D is outside old markers, two PB partitions of', units.hex(), 'and eight scoped IEI aliases retained')
