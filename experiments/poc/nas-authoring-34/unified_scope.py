"""Standalone preview audit. Input = compiled descriptors, never NAS field-name dispatch."""
import csv
import json
import sys
from collections import Counter
from pathlib import Path

import combined_probe as old
from combined_probe import (root, fields, stats, ie, api, o, core, require, rejects,
                            write, take, read_items, body_wire)
from google.protobuf import descriptor_pb2 as pb

out = root.parent
widths = {o.LV: 1, o.TLV: 1, o.LV_E: 2, o.TLV_E: 2}


def envelope(a):
    if not a.HasField('format'):
        require(not a.HasField('iei'))
        return b'', 0
    require(a.format in widths)
    tagged = a.format in (o.TLV, o.TLV_E)
    require(tagged == a.HasField('iei'))
    return (bytes([a.iei]) if tagged else b''), widths[a.format]


def inspect(a):
    roles = [a.Extensions[x] for x in (o.M, o.C, o.O) if a.HasExtension(x)]
    require(len(roles) <= 1)
    r = roles[0] if roles else o.Occurrence()
    s = a.Extensions[core.SEQUENCE_OF] if a.HasExtension(core.SEQUENCE_OF) else core.SequenceOfOptions()
    require(s.WhichOneof('termination') in (None, 'COUNT'))
    require(all(k.name in ('COUNT','SIZE','format','iei') for k, _ in s.ListFields()))
    item, table = envelope(r), envelope(s)
    b = table[1] * 8
    if a.HasExtension(core.FRAME):
        frame = a.Extensions[core.FRAME]
        require(not b and frame.PREFIX_BITS > 0 and frame.PREFIX_BITS % 8 == 0)
        require(frame == core.Frame(PREFIX_BITS=frame.PREFIX_BITS))
        b = frame.PREFIX_BITS
    c = 0
    if s.HasField('COUNT'):
        require(s.COUNT.WhichOneof('source') == 'PREFIX_BITS')
        c = s.COUNT.PREFIX_BITS
        require(1 <= c <= 64)
    lo, hi = 0, (1 << (c or 64)) - 1
    if s.HasField("SIZE"):
        require(s.SIZE.WhichOneof("constraint") == "RANGE")
        lo = s.SIZE.RANGE.MIN
        if s.SIZE.RANGE.HasField("MAX"):
            hi = min(hi, s.SIZE.RANGE.MAX)
    for bounds in ([a.Extensions[ie.CONSTRAINT].size]
                               if a.HasExtension(ie.CONSTRAINT) else []):
        if bounds.ListFields():
            v, = bounds.range
            require(not bounds.single_value)
            lo = max(lo, v.min)
            if v.HasField('max'):
                hi = min(hi, v.max)
    require(lo <= hi)
    # Only local, exclusive V regions imply exact consumption. An unframed
    # repeated field needs a separate proof (e.g. an enclosing IE).
    return (b, c, lo, hi, item[1]), item[0], table[0]


def axes(f):
    a, it, outer = inspect(f.GetOptions())
    require(f.is_repeated and not it and not outer)
    return a


def fds(path):
    v = pb.FileDescriptorSet.FromString(path.read_bytes())
    by_name = {d.name: d for d in v.file}
    assert len(v.file) == len(by_name)
    return by_name


def closure():
    base = fds(Path(sys.argv[3]))
    new = fds(root/'bindings'/'nas.pb')
    assert base.keys() == new.keys()
    opts = new['core/options.proto']
    seq, = [m for m in opts.message_type if m.name == 'SequenceOfOptions']
    assert [(f.name, f.number) for f in seq.field[-2:]] == [('format',10), ('iei',11)]
    del seq.field[-2:]
    opts.dependency.remove('nas_options.proto')
    def index(fd):
        return {m.name+'.'+f.name: f for m in fd.message_type for f in m.field}
    before = index(base['nas_ies.proto'])
    after = index(new['nas_ies.proto'])
    totals = Counter()
    ledger = []
    sites = set()
    for key, f in fields.items():
        if not f.is_repeated or f.containing_type is ie.Constraint.DESCRIPTOR:
            continue
        a = after[key].options
        orig = before[key].options
        b, c, low, high, n = axes(f)
        kind = 'COUNT' if c else 'local end' if b else 'no local inference'
        totals[kind] += 1
        totals['items'] += bool(n)
        totals['item+count'] += bool(c and n)
        totals['item+frame'] += bool(b and n)
        following = len(f.containing_type.fields)-1-f.index
        ledger.append([key, n*8, b, c, low, high, kind, following])
        if not b and not c:
            continue
        sites.add(key)
        if a.HasExtension(core.SEQUENCE_OF):
            s = a.Extensions[core.SEQUENCE_OF]
            if s.HasField('format'):
                assert s.format == o.LV and b == 8
                a.Extensions[core.FRAME].PREFIX_BITS = b
                s.ClearField('format')
                totals['outer LV'] += 1
        if b and not c:
            a.Extensions[core.SEQUENCE_OF].END = True
        assert a == orig, key
    # Cost of the competing single-role spelling: all these fields
    # would acquire a previously absent M. Do not normalize it away.
    added = sorted(k for k in sites if not before[k].options.HasExtension(o.M)
                   and axes(fields[k])[0] != 24)
    assert len(added) == 22
    (out/'added-roles.json').write_text(json.dumps(added, indent=2))
    assert sites == set(old.info['many'])
    assert len(ledger) == 100 and totals['outer LV'] == 4
    assert totals['local end'] == 5 and totals['COUNT'] == 26
    assert totals['items'] == 25 and totals['item+count'] == 5 and totals['item+frame'] == 2
    for name in new:
        assert new[name] == base[name], name
    assert len(api.DESCRIPTOR.message_types_by_name) == 58
    assert sum(m.GetOptions().HasExtension(o.IE) for m in ie.DESCRIPTOR.message_types_by_name.values()) == 178
    with (out/'lists.csv').open('w') as fp:
        w = csv.writer(fp)
        w.writerow(['field','item L bits','outer L bits','count bits','low','high (local only)','stop','later fields'])
        w.writerows(sorted(ledger))
    print('Unified closure', dict(totals), flush=True)
    (out/'inventory.json').write_text(json.dumps(totals, indent=2))


def boundary():
    # Known payload slices are opaque here. Keep the previous and next
    # fields outside the tested region. Compare two independent readers.
    for k, (bits, item) in old.info['old_widths'].items():
        b, c, _, _, n = axes(fields[k])
        assert b == bits and not c
        size = bits // 8
        step = {'': 0, 'LV': 1, 'LV_E': 2}[item]
        members = [b'\1', b'\2\0\0\0']
        body = b''.join(len(x).to_bytes(step,'big')+x if step else x for x in members)
        suffix = b'\x7e\x01\x02'
        for length in sorted(set(range(256)) | {256**size-1} |
                             ({256,65535,65536} if size == 3 else set())):
            raw = b'\xff'+length.to_bytes(size,'big')+body+suffix
            # Independent upper bound with a protected successor.
            limit = len(raw)-len(suffix)
            def decode():
                value, end = take(b//8, raw, 1, limit)
                if n:
                    read_items(n, value, len(value))
                return value, raw[end:]
            allowed = length <= len(body)
            if step:
                allowed &= length in (0, step+1, len(body))
            if allowed:
                assert decode() == (body[:length], body[length:]+suffix)
                stats['boundary_ok'] += 1
            else:
                rejects(decode)
                stats['boundary_rejected'] += 1
        # An empty decoder violates the loop invariant even if V is bounded.
        def advance(pos, stop, next_pos):
            require(pos < next_pos <= stop)
        rejects(advance, 1, 2, 1)
        rejects(advance, 1, 2, 3)
        stats['progress_controls'] += 2
    assert stats['boundary_ok'] + stats['boundary_rejected'] == 1284


def no_end():
    # No changes to option definitions. Restore only an implied local END.
    base = fds(Path(sys.argv[3]))
    simple = fds(out/'no-end'/'nas.pb')
    restored = 0
    for m in simple['nas_ies.proto'].message_type:
        for f in m.field:
            a = f.options
            if a.HasExtension(core.FRAME) and f.label == f.LABEL_REPEATED:
                assert not a.HasExtension(core.SEQUENCE_OF)
                assert a.Extensions[core.FRAME] == core.Frame(PREFIX_BITS=a.Extensions[core.FRAME].PREFIX_BITS)
                a.Extensions[core.SEQUENCE_OF].END = True
                restored += 1
    assert restored == 5 and base == simple
    print('Unified unchanged definitions, implied END', restored, flush=True)


def controls():
    # Opaque values. The vectors fix both tag positions, wire widths and
    # independent length/count units outside the descriptor interpreter.
    example, = pb.FileDescriptorSet.FromString((out/'evidence.pb').read_bytes()).file
    cases = example.message_type[0].field
    gold = ['0701010402000000', '150701010402000000', '09300101300402000000',
            '02000b0100010101000402000000', '080201010402000000',
            '80000a02000101000402000000']
    for f, expected in zip(cases[:6], gold, strict=True):
        (b, c, lo, hi, n), it, outer = inspect(f.options)
        def pack(items):
            require(lo <= len(items) <= hi)
            body = (bytes([len(items)]) if c else b'') + b''.join(it+write(n,x) for x in items)
            return outer+write(b//8,body)
        def unpack(data, limit):
            require(data.startswith(outer))
            body, end = take(b//8, data, len(outer), limit)
            require(not c or len(body) >= 1)
            pos, items = c//8, []
            while (len(items) < body[0] if c else pos < len(body)):
                start = pos
                require(body.startswith(it, pos))
                item, pos = take(n, body, pos+len(it), len(body))
                require(pos > start)
                items.append(item)
            require(pos == len(body))
            return items, end
        values = [b'\1', b'\2\0\0\0']
        raw = bytes.fromhex(expected)
        assert pack(values) == raw
        for parts in ([], [b''], [b'', b''], values):
            wire = pack(parts)
            assert unpack(wire+b'NEXT', len(wire)+4) == (parts, len(wire))
            stats['format_roundtrip'] += 1
            for i in range(len(wire)):
                rejects(unpack, wire+b'NEXT', i)
                stats['format_cut'] += 1
        # Mutate framing bytes, leaving values alone. A shorter valid
        # frame may leave a suffix, so only reject it under exact input.
        def exact(raw):
            _, stop = unpack(raw, len(raw))
            require(stop == len(raw))
        p = len(outer)+b//8+c//8+len(it)+n
        for i in set(range(len(raw))) - {p} - set(range(len(raw)-4, len(raw))):
            for v in range(256):
                if raw[i] != v:
                    test = raw[:i]+bytes([v])+raw[i+1:]
                    try:
                        exact(test)
                    except ValueError:
                        stats['format_rejected'] += 1
                    else:
                        items, _ = unpack(test, len(test))
                        assert items != values and pack(items) == test
                        stats['format_repartition'] += 1
                    stats['format_mutation'] += 1
        stats['format_examples'] += 1
    for f in cases[6:]:
        if f.name == 'no_stop':
            assert inspect(f.options)[0][:2] == (0,0)
            # Ambiguous split if a following optional LV is stolen.
            raw = bytes.fromhex('01010102')
            assert read_items(1, raw, 4) == [b'\1',b'\2']
            assert read_items(1, raw, 2) == [b'\1'] and take(1, raw, 2, 4) == (b'\2',4)
        else:
            rejects(inspect, f.options)
        stats['negative_controls'] += 1



def costs():
    import re
    def count(path):
        src = (path/'nas_ies.proto').read_text()
        rows = re.findall(r'^  repeated [^;]+;', src, re.M)
        rows = [r for r in rows if not r.startswith('  repeated WithComponents ')]
        assert len(rows) == 100
        flat = re.sub(r'\s+', '', ''.join(rows))
        return [len(flat), len(re.findall(r'\([\w.]+\)', flat))]
    table = {key: count(d) for key, d in [
        ('scoped', Path(sys.argv[3]).parent.parent),
        ('omit END', out/'no-end'), ('unified',root)]}
    assert list(table.values()) == [[6482,64], [6327,59], [6219,59]], table
    (out/'cost.json').write_text(json.dumps(table, indent=2))
    print('Unified cost', table, flush=True)

if __name__ == '__main__':
    costs()
    no_end()
    closure()
    controls()
    boundary()
    # Reuse the old value, byte, truncation and bit oracles against new
    # generated classes. Only the descriptor reader differs.
    old.axes = axes
    old.paired()
    old.frame_cases()
    old.counter_cases()
    old.presence()
    old.values()
    old.lists(json.loads((Path(sys.argv[2])/'extent.json').read_text())['lists'])
    old.conditional()
    previous = json.loads((Path(sys.argv[4])/'result.json').read_text())
    for k, v in previous.items():
        if k not in ('frames','prefix_counts','both_lengths','count_and_item','counts','lengths') and not k.startswith('triple'):
            assert stats[k] == v, (k, stats[k], v)
    assert stats['format_mutation'] == 8415 and stats['format_repartition'] == 24
    assert stats['format_rejected'] == 8391 and stats['format_cut'] == 132
    print('Unified replay', dict(stats), flush=True)
    (out/'replay.json').write_text(json.dumps(stats, indent=2))
