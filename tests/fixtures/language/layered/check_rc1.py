"""Finite design witnesses. No codec, admission engine or protocol mapping."""
import sys
from itertools import product
from pathlib import Path
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from core import options_pb2 as o
import packet_pb2 as pb

files = FileDescriptorSet.FromString(Path(sys.argv[1]).read_bytes()).file
packet = next(f for f in files if f.name == 'packet.proto')
profile = packet.options.Extensions[o.PROFILE]
assert (profile.VERSION, profile.ROOT) == ('RC1', '.demo.Packet')
rows = profile.SET[0].ROW
assert [r.ID for r in rows] == ['alpha', 'beta', 'alias', 'pair', 'other']
assert [r.MEMBER for r in rows[:3]] == [4, 5, 5]
assert rows[2].RECEIVE_ONLY and rows[4].OTHERWISE and rows[4].ACTION == o.Row.SKIP
assert all(r.FRAME.PREFIX_BITS == 8 for r in rows)
defs = {d.name: d for d in packet.message_type}
p = defs['Packet']
assert [f.number for f in p.field] == [9, 2, 3, 4, 5]
assert p.field[0].options.Extensions[o.LAYOUT].GROUP_BITS == 8
assert p.field[2].proto3_optional and not defs['Item'].field[0].proto3_optional
assert defs['Item'].oneof_decl[0].options.Extensions[o.CHOICE].TABLE == profile.SET[0].NAME
assert p.field[3].options.Extensions[o.FRAME].PREFIX_BITS == 8
assert [a.REF for a in p.options.Extensions[o.CHECK][0].TEST_EXPR.ARG] == ['kind', 'echo']
assert p.field[2].options.Extensions[o.WHEN].SEND.ARG[1].U == 3
assert defs['Body'].field[0].options.Extensions[o.SEQUENCE_OF].MAX_PHYSICAL == 8
assert defs['Shared'].oneof_decl[0].options.Extensions[o.CHOICE].HasField('BIT_OFFSET')
x = pb.Packet()
assert not x.HasField('extra')
x.extra = 0
assert x.HasField('extra')
x.body.SetInParent()
assert x.HasField('body') and not x.body.items
assert pb.Item(alpha=b'').WhichOneof('body') == 'alpha'
print('DescriptorSet and real PB observations OK')

def unique(rows):
    keys = [tuple(r.KEY) for r in rows if not r.OTHERWISE]
    return len(set(keys)) == len(keys) and sum(r.OTHERWISE for r in rows) <= 1

assert unique(rows) and not unique([*rows, rows[0]])
assert (3 + 5 == 8) and (3 + 4 != 8) and (3 + 6 != 8)
# Independent octet partitions for the worked example, offsets in octets.
wire = bytes.fromhex('A3 00 0E 04 01 01 41 02 01 00 03 01 06 EE 01 F0 FF 05')
assert (wire[0] >> 5, wire[0] & 31, wire[1]) == (5, 3, 0)
assert 3 + wire[2] == len(wire)-1 == 17 and wire[17] == wire[0] >> 5
assert 3 + 13 < 17 and 3 + 16 > len(wire)
assert wire[3] == 4 and wire[16] == 255
spans = [(4,7), (7,10), (10,13), (13,16)]
assert all(s+2+wire[s+1] == e for s,e in spans)
assert [wire[s] for s,e in spans] == [1,2,3,238]
assert 2 + sum(e-s for s,e in spans[:2]) == 8
assert wire[9] <= 7 and 8 > defs['Beta'].field[0].options.Extensions[o.INTEGER].UNSIGNED_RANGE.MAX
# First(1) uses rank before value checks. A malformed first cannot promote its alias.
for first in range(256):
    for second in range(256):
        kept = [v for i,v in enumerate([first,second]) if i < rows[1].LIMIT and v <= 7]
        assert kept == ([first] if first < 8 else [])
assert [v for v in (8,6) if v <= 7][:1] != []
# Projection preserves sibling and consumes selector exactly once.
for code in range(256):
    assert ((code >> 4) in [10,11]) == (160 <= code < 192)
    assert (code >> 5) * 32 + (code & 31) == code
print('Finite design checks OK: 65536 rank pairs, 256 shared octets, boundary and collision controls')

# Focused corrections from independent review.
edge = defs['EdgeCases'].field
frame = edge[2].options.Extensions[o.FRAME]
assert (frame.PREFIX_BITS, frame.INCLUDED_BITS) == (8,8)
sample = bytes.fromhex('02 AA FF')
start = frame.PREFIX_BITS
origin = start - frame.INCLUDED_BITS
end = origin + 8 * sample[0]
assert start <= end == 16 and (end-origin)//8 == 2
assert sample[end//8] == 0xff and start + 8 * sample[0] != end
assert origin + 0 * 8 < start
assert len(spans) == 4 and len([s for s,e in spans if wire[s] in (1,2)]) == 2
assert rows[3].SKIP_ON_CHECK[0] == defs['Pair'].options.Extensions[o.CHECK][0].ID
failed_pair = bytes.fromhex('04 02 01 02 01 01 41')
assert failed_pair[2] != failed_pair[3] and failed_pair[2+failed_pair[1]:] == bytes.fromhex('01 01 41')
child = defs['Empty']
test = child.options.Extensions[o.CHECK][0].TEST_EXPR
assert not child.field and test.ARG[0].REF == '../flag' and test.ARG[1].U == 1
assert [flag == test.ARG[1].U for flag in (0,1)] == [False, True]
assert edge[4].options.Extensions[o.BIT_STRING].SIZE.RANGE.MAX == 65
assert edge[5].options.Extensions[o.BITS] == 7
assert 65 + 7 == 9 * 8 and ((65+7)//8)*8+7 != 72
assert all(((128 | low) & 127) == low for low in range(128))
assert 3 % 8 != 0 and (3 + 5) % 8 == 0
choice = defs['Item'].oneof_decl[0].options.Extensions[o.CHOICE]
assert list(profile.SET[0].WIDTH) == [choice.PREFIX_BITS] != [4]
print('RC1 targeted controls OK: included length, projection, local check, empty product, bit slice, root, key width')

# R1. A local singleton has a key but no payload. Keep absence distinct from zero.
units = profile.SET[1]
selector = defs['UnitCase'].oneof_decl[0].options.Extensions[o.CHOICE]
assert selector.TABLE == units.NAME == 'units' and selector.KEY[0].REF == 'key'
assert defs['UnitCase'].field[0].proto3_optional
assert all(not r.WhichOneof('target') and not r.HasField('FRAME')
           for r in units.ROW if r.ACTION == o.Row.EMPTY)


# Success relation only. Payload width is checked on its child edge below.
def unit_success_keys(obj):
    if not obj.HasField('key'):
        return set()
    arm = obj.WhichOneof('body')
    return {r.KEY[0] for r in units.ROW
            if not r.RECEIVE_ONLY and r.KEY[0] == obj.key
            and ((r.ACTION == o.Row.EMPTY and arm is None)
                 or (r.ACTION == o.Row.VALUE and arm == 'value'
                     and r.MEMBER == 2 and obj.value < 256))}


expected = {(0, None): {0}, (1, 0): {1}, (1, 255): {1}}
for tag in [None, *range(256)]:
    for payload in [None, 0, 255, 256]:
        obj = pb.UnitCase()
        if tag is not None:
            obj.key = tag
        if payload is not None:
            obj.value = payload
        restored = pb.UnitCase.FromString(obj.SerializeToString())
        assert unit_success_keys(restored) == expected.get((tag, payload), set())
received_units = {r.KEY[0]: pb.UnitCase(key=r.KEY[0]) for r in units.ROW if r.ACTION == o.Row.EMPTY}
assert set(received_units) == {0, 2}
assert all(y.HasField('key') and y.WhichOneof('body') is None for y in received_units.values())
assert unit_success_keys(received_units[0]) == {0} and not unit_success_keys(received_units[2])
assert not any(r.ACTION == o.Row.VALUE and r.KEY[0] == 0 for r in units.ROW)  # old inverse
print('R1 OK: 1028 key/arm cases, writable and receive-only singletons')

# R2. Compare a source walk with a direct index that remembers logical hit depth.
# Budgets here are remaining evaluation steps after acquiring the complete key.
def walk(order, fallback, key, budget):
    paid = []
    for rule in order:
        if len(paid) == budget:
            return paid, rule.ID, None
        paid.append(rule.ID)
        mask = rule.MASK[0] if rule.MASK else 255
        if key & mask == rule.KEY[0]:
            return paid, None, rule.ID
    return paid, None, fallback


def indexed(events, outcome, budget):
    if budget < len(events):
        return events[:budget], events[budget], None
    return events, None, outcome


def check_table(table):
    ordinary = [r for r in table if not r.OTHERWISE]
    fallback = next((r.ID for r in table if r.OTHERWISE), None)
    priority = any(r.HasField('PRIORITY') for r in ordinary)
    order = sorted(ordinary, key=lambda r: r.PRIORITY) if priority else ordinary
    ids = [r.ID for r in order]
    index = {}
    for depth, rule in enumerate(order, 1):
        mask = rule.MASK[0] if rule.MASK else 255
        for key in range(256):
            if ((key ^ rule.KEY[0]) & mask) == 0:
                assert priority or key not in index
                index.setdefault(key, (rule.ID, depth))
    for key in range(256):
        hit, depth = index.get(key, (fallback, len(ids)))
        for q in range(len(ids) + 2):
            assert walk(order, fallback, key, q) == indexed(ids[:depth], hit, q)
    return index


lookup = check_table(rows)
unit_index = check_table(units.ROW)
overlap = [o.Row(ID='wide', KEY=[160], MASK=[240], PRIORITY=20),
           o.Row(ID='exact', KEY=[163], PRIORITY=10)]
overlap_index = check_table(overlap)
assert overlap_index[163] == ('exact', 1) and overlap_index[164] == ('wide', 2)
case = bytes.fromhex('A0 05 01 02 01 00 FF 05')
assert case[0] & 31 == 0 and case[0] >> 5 == case[-1] and case[1] == len(case)-3
assert case[2] == case[4] == 1 and case[5:7] == bytes([0, 255])
assert lookup[case[3]] == ('beta', 2)
assert walk(rows[:4], 'other', 2, 1) == (['alpha'], 'beta', None)
assert indexed(['beta'], 'beta', 1) != walk(rows[:4], 'other', 2, 1)  # shortcut
assert walk(rows[:4], 'other', 238, 4) == (['alpha', 'beta', 'alias', 'pair'], None, 'other')
for obj, expected_row in [(received_units[0], 'zero'), (received_units[2], 'reject'),
                          (pb.UnitCase(key=1, value=0), 'data'), (pb.UnitCase(key=0, value=0), 'reject')]:
    writable = unit_success_keys(obj)
    events = ['inverse']
    outcome = 'reject'
    if writable:
        outcome, depth = unit_index[obj.key]
        events += [r.ID for r in units.ROW[:depth]]
    assert outcome == expected_row
    for q in range(6):
        if q == 0:
            reference = ([], 'inverse', None)
        elif expected_row == 'reject':
            reference = (['inverse'], None, 'reject')
        else:
            paid, denied, result = walk(units.ROW, None, obj.key, q-1)
            reference = (['inverse'] + paid, denied, result)
        assert indexed(events, outcome, q) == reference
print('R2 OK: 3 tables x 256 keys, all probe cuts, Priority, miss and inverse')

# R3. Window predicate on staged bits versus an independent first-stop walk.
def early(items, marker):
    bits = ''.join(items) + marker
    start = 0
    for item in items:
        if bits.startswith(marker, start):
            return start
        start += len(item)
    return None


def stop(bits, step, width, marker_value, limit, parent):
    pos = count = 0
    while True:
        if len(bits) - pos < width:
            return 'short', pos
        if int(bits[pos:pos+width], 2) == marker_value:
            return count, pos if parent else pos + width
        if count == limit:
            return 'limit', pos
        if len(bits) - pos < step:
            return 'short-item', pos
        count += 1
        pos += step


for parent, owner in enumerate(('MarkerCase', 'ParentMarkerCase')):
    fields = defs[owner].field
    opts = fields[0].options.Extensions[o.SEQUENCE_OF]
    marker, cap = opts.MARKER, opts.MAX_PHYSICAL
    assert (marker.WIDTH, marker.VALUE, marker.PARENT, cap) == (16, 65535, bool(parent), 3)
    assert fields[0].options.Extensions[o.BITS] == 8
    if parent:
        assert fields[1].options.Extensions[o.INTEGER].UNSIGNED_VALUE == marker.VALUE
        assert fields[1].options.Extensions[o.BITS] == marker.WIDTH
    for values, collision in [([], None), ([0], None), ([255], 0), ([255, 0], None),
                              ([0, 255], 8), ([255, 255, 0], 0), ([1, 2, 3], None)]:
        items = [format(v, '08b') for v in values]
        bits = ''.join(items) + '1'*16
        assert early(items, '1'*16) == collision
        n, end = stop(bits, 8, 16, 65535, cap, parent)
        assert n * 8 == (collision if collision is not None else 8 * len(items))
        assert end + 16 * parent == n * 8 + 16
        assert (end + 16 * parent == len(bits)) == (collision is None)
    assert stop('1'*15, 8, 16, 65535, cap, parent) == ('short', 0)
    assert stop('0'*32+'1'*16, 8, 16, 65535, cap, parent) == ('limit', 24)
    assert stop('0'*24+'1'*15, 8, 16, 65535, cap, parent) == ('short', 24)

assert early(['0', '11', '1'], '11111') == 1  # crosses variable items into T
assert early(['0110'], '11') is None  # interior match is irrelevant
trials = 0
for step in range(1, 4):
    alphabet = [format(i, f'0{step}b') for i in range(1 << step)]
    for size in range(4):
        for items in product(alphabet, repeat=size):
            for width in range(1, 7):
                for code in range(1 << width):
                    marker_bits = format(code, f'0{width}b')
                    wire_bits = ''.join(items) + marker_bits
                    first = early(items, marker_bits)
                    for parent in (False, True):
                        n, end = stop(wire_bits, step, width, code, 3, parent)
                        assert n == (size if first is None else first // step)
                        assert end == n * step + (0 if parent else width)
                        trials += 1
print('R3 OK:', trials, 'bit-level trials, both owners, short and limit cases')

# #10 A-F1. Selection/child event projection. Other costs are funded.
# These are finite logical witnesses, not a compiler or production execution.
eq, = defs['Pair'].options.Extensions[o.CHECK]
assert eq.ID == 'equal' and eq.TEST_EXPR.OP == o.Expr.EQ
assert [a.REF for a in eq.TEST_EXPR.ARG] == ['a', 'b']
beta_max = defs['Beta'].field[0].options.Extensions[o.INTEGER].UNSIGNED_RANGE.MAX
assert beta_max == 7 and rows[3].MEMBER == 6 and rows[3].KEY[0] == 4


def cut(trace, terminal, funds):
    if funds < len(trace):
        return trace[:funds], ('denied', trace[funds]), False
    return trace, terminal, terminal == 'ok'


def projected(obj, layer):
    unit = isinstance(obj, pb.UnitCase)
    table, index = (units.ROW, unit_index) if unit else (rows[:4], lookup)
    if unit and not obj.HasField('key'):
        return [], 'missing'
    if unit and obj.key > 255:
        return [], 'key range'
    arm = obj.WhichOneof('body')
    member = obj.DESCRIPTOR.fields_by_name[arm].number if arm else None
    events = ['inverse']
    candidates = [r for r in table if not r.RECEIVE_ONLY
                  and (not unit or obj.key == r.KEY[0])
                  and ((r.ACTION == o.Row.EMPTY and member is None)
                       or (r.ACTION == o.Row.VALUE and r.MEMBER == member))]
    if not candidates:
        return events, 'conflict'
    chosen, = candidates
    key, = chosen.KEY
    if layer == 'source':
        paid, denied, hit = walk(table, None, key, len(table))
        assert denied is None and hit == chosen.ID
        events += paid
    elif layer == 'ir':
        for name, code in [(r.ID, r.KEY[0]) for r in table]:
            events.append(name)
            if code == key:
                break
    else:
        hit, depth = index[key]
        assert hit == chosen.ID
        events += [r.ID for r in table[:depth]]
    assert events[-1] == chosen.ID
    if arm == 'pair':
        events += ['a', 'b', 'equal']
        if obj.pair.a != obj.pair.b:
            return events, 'equal'
    elif arm == 'beta':
        events.append('beta.value')
        if obj.beta.value > beta_max:
            return events, 'range'
    elif arm == 'value':
        events.append('value')
        if obj.value >= 256:
            return events, 'width'
    return events + ['commit'], 'ok'


pair_path = 'inverse alpha beta alias pair a b equal'
vectors = [
    (pb.Item(pair=pb.Pair(a=1, b=1)), pair_path+' commit', 'ok'),
    (pb.Item(pair=pb.Pair(a=1, b=2)), pair_path, 'equal'),
    (pb.Item(beta=pb.Beta(value=8)), 'inverse alpha beta beta.value', 'range'),
    (pb.UnitCase(), '', 'missing'),
    (pb.UnitCase(key=256), '', 'key range'),
    (pb.UnitCase(key=0), 'inverse zero commit', 'ok'),
    (pb.UnitCase(key=0, value=0), 'inverse', 'conflict'),
    (pb.UnitCase(key=1), 'inverse', 'conflict'),
    (pb.UnitCase(key=1, value=0), 'inverse zero data value commit', 'ok'),
    (pb.UnitCase(key=1, value=256), 'inverse zero data value', 'width'),
    (pb.UnitCase(key=2), 'inverse', 'conflict'),
]
cuts = 0
for obj, path, terminal in vectors:
    expected_path = path.split()
    for layer in ('source', 'ir', 'plan'):
        trace, result = projected(obj, layer)
        assert (trace, result) == (expected_path, terminal)
        for q in range(len(expected_path)+1):
            paid, fault, published = cut(trace, result, q)
            assert paid == expected_path[:q]
            assert fault == (terminal if q == len(expected_path) else ('denied', expected_path[q]))
            assert published == (terminal == 'ok' and q == len(expected_path))
            cuts += 1
assert cut(pair_path.split(), 'equal', 1) == (['inverse'], ('denied', 'alpha'), False)
assert cut(['inverse'], 'conflict', 1) != cut(pair_path.split(), 'equal', 1)
print('A-F1 OK', len(vectors), 'vectors, projected cuts across source/IR/plan', cuts)


# A-F2. Physical interval versus surviving projection.
carrier, body = defs['SpanCase'].field
frame = body.options.Extensions[o.FRAME]
assert carrier.proto3_optional and carrier.options.Extensions[o.BITS] == 8
assert carrier.options.Extensions[o.DERIVE].MEASURE_OCTETS == body.name == 'body'
assert body.options.Extensions[o.BITS] == frame.PREFIX_BITS == 8 and frame.IGNORE_SUFFIX


def extent_ok(start, end, n, unit):
    return end >= start and divmod(end-start, unit) == (n, 0)


def span_trace(data, allow=True):
    events = ['carrier']
    if len(data) < 2:
        return events, 'short prefix', None
    events += ['prefix']
    limit = 16 + data[1]*8
    if limit > len(data)*8 or limit < 24:
        return events, 'child bound', None
    events.append('body')
    if limit > 24:
        if not allow:
            return events, 'tail error', None
        events.append('tail')
    events.append('compare')
    # Owned intervals, endpoint and cached frame length.
    spans = (8 + 8 + len(data[3:limit//8])*8, limit-8, (1+data[1])*8)
    assert len(set(spans)) == 1
    if not extent_ok(8, limit, data[0], 8):
        return events, 'InvalidLength@0', None
    return events + ['commit'], 'ok', (limit, data[0], data[2], data[3:limit//8])


for raw, permit, expected, evidence in [
    ('03 02 07 FF', True, 'ok', (32, 3, 7, b'\xff')),
    ('02 02 07 FF', True, 'InvalidLength@0', None),
    ('02 01 07', True, 'ok', (24, 2, 7, b'')),
    ('03', True, 'short prefix', None),
    ('02 02 07', True, 'child bound', None),
    ('02 02 07 FF', False, 'tail error', None),
]:
    trace, result, observed = span_trace(bytes.fromhex(raw), permit)
    assert (result, observed) == (expected, evidence)
    assert ('compare' in trace) == (expected in ('ok', 'InvalidLength@0'))
    for q, site in enumerate(trace):
        assert cut(trace, result, q) == (trace[:q], ('denied', site), False)
    if 'tail' in trace:
        assert cut(trace, result, 3) == (['carrier', 'prefix', 'body'], ('denied', 'tail'), False)
    assert cut(trace, result, len(trace))[2] == (expected == 'ok')
assert extent_ok(8, 23, 15, 1) and not extent_ok(8, 23, 1, 8)
for n in (None, 2, 3):
    obj = pb.SpanCase(body=7)
    if n is not None:
        obj.n = n
    content = bytes([1, obj.body])
    emitted = (bytes([len(content)]) + content
               if not obj.HasField('n') or obj.n == len(content) else None)
    assert emitted == (None if n == 3 else bytes.fromhex('02 01 07'))
print('A-F2 OK: physical extent, tail cuts, no remeasurement, checked retransmission')

# A-F3. Inject a nested unknown in a known option on an unselected path.
unknown = b'\x98\x06\x01'  # field 99, varint 1
assert 99 not in frame.DESCRIPTOR.fields_by_number
for restricted in (False, True):
    source = type(packet)()
    source.CopyFrom(packet)
    source.options.Extensions[o.PROFILE].RESTRICTED = restricted
    slot = next(m for m in source.message_type if m.name == 'SpanCase').field[1]
    slot.options.Extensions[o.FRAME].MergeFromString(unknown)
    raw = source.SerializeToString()
    restored = type(packet).FromString(raw)
    nested = next(m for m in restored.message_type if m.name == 'SpanCase').field[1]
    option = nested.options.Extensions[o.FRAME]
    assert unknown in option.SerializeToString()
    option.DiscardUnknownFields()
    assert option == frame and raw != restored.SerializeToString()
    assert restored.options.Extensions[o.PROFILE].ROOT == '.demo.Packet'
    for position in ('before', 'after', 'none'):
        conflict = type(packet).FromString(raw)
        host = next(m for m in conflict.message_type if m.name == 'SpanCase')
        if position == 'before':
            host.field[0].options.Extensions[o.BITS] = 0
        elif position == 'after':
            last = host.field.add(name='bad', number=3, type=carrier.type, label=carrier.label)
            last.options.Extensions[o.BITS] = 0
        probe = type(packet).FromString(conflict.SerializeToString())
        fields = next(m for m in probe.message_type if m.name == 'SpanCase').field
        failures = []
        for field in fields:
            opts = field.options
            if opts.HasExtension(o.BITS) and not opts.Extensions[o.BITS]:
                failures.append((field.name, 'width'))
            if opts.HasExtension(o.FRAME) and unknown in opts.Extensions[o.FRAME].SerializeToString():
                failures.append((field.name, 'Frame.99'))
        assert failures == ([('n', 'width')] if position == 'before' else []) + [
            ('body', 'Frame.99')] + ([('bad', 'width')] if position == 'after' else [])
        assert failures[0][0] == ('n' if position == 'before' else 'body')
print('A-F3 OK: nested Frame.99 retained, loss detectable against original, 6 ordered source controls')
