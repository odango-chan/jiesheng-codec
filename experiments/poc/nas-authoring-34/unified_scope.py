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
    require(len(roles) <= 1 and not a.HasExtension(core.SEQUENCE_OF))
    r = roles[0] if roles else o.Occurrence()
    s = r.sequence_of
    item, table = envelope(r), envelope(s)
    b = table[1] * 8
    if a.HasExtension(core.FRAME):
        frame = a.Extensions[core.FRAME]
        require(not b and frame.PREFIX_BITS > 0 and frame.PREFIX_BITS % 8 == 0)
        require(frame == core.Frame(PREFIX_BITS=frame.PREFIX_BITS))
        b = frame.PREFIX_BITS
    c = 0
    if s.HasField('count'):
        require(s.count.WhichOneof('source') == 'PREFIX_BITS')
        c = s.count.PREFIX_BITS
        require(1 <= c <= 64)
    lo, hi = 0, (1 << (c or 64)) - 1
    for bounds in [s.size] + ([a.Extensions[ie.CONSTRAINT].size]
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
    opts = new['nas_options.proto']
    seq, = [m for m in opts.message_type if m.name == 'SequenceOf']
    assert [(f.name, f.number) for f in seq.field] == [
        ('size', 1), ('format', 2), ('iei', 3), ('count', 4)]
    del seq.field[1:]
    opts.dependency.remove('core/options.proto')
    # Comparing the two descriptors modulo the non-executable distinction
    # between an implicit mandatory list and an empty M on an already
    # explicitly framed, mandatory repeated slot. Never erase C/O.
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
        if a.HasExtension(o.M):
            r = a.Extensions[o.M]
            s = r.sequence_of
            if s.HasField('format'):
                assert s.format == o.LV and b == 8
                a.Extensions[core.FRAME].PREFIX_BITS = b
                s.ClearField('format')
                totals['outer LV'] += 1
            if c:
                term = a.Extensions[core.SEQUENCE_OF]
                term.COUNT.CopyFrom(s.count)
                s.ClearField('count')
                if s.HasField('size'):
                    v, = s.size.range
                    assert v.HasField('min') and not v.HasField('max')
                    term.SIZE.RANGE.MIN = v.min
                    s.ClearField('size')
            assert not s.ListFields()
            r.ClearField('sequence_of')
            if not r.ListFields():
                totals['implicit M made explicit'] += not orig.HasExtension(o.M)
                a.ClearExtension(o.M)
                if orig.HasExtension(o.M):
                    assert not orig.Extensions[o.M].ListFields()
                    orig.ClearExtension(o.M)
        if b and not c:
            a.Extensions[core.SEQUENCE_OF].END = True
        assert a == orig, key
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


if __name__ == '__main__':
    no_end()
    closure()
    controls()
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
    print('Unified replay', dict(stats), flush=True)
    (out/'replay.json').write_text(json.dumps(stats, indent=2))
