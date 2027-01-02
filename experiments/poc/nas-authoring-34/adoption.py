"""PR 68 review only. No production Load, no generated NAS input or dispatch table."""
import json
import sys

from google.protobuf import descriptor_pb2 as pb

import instance_trials as it
import parameter_trials as p
import protobuf_author as b
from protobuf_author import ies, root, report, kind, save

control = root/'baseline'
fixed = control/'trials'/'instances'
nr = 'SnssaiLocationValidityNsAos.nr_cgis'
filters = 'MaxNumberOfSupportedPacketFilters.maximum_number_of_supported_packet_filters'
uas = 'ServiceLevelAaServiceStatusIndication'


def read(path):
    return json.loads(path.read_text())


def source_view():
    dst = root/'trials'/'asn-reading'
    for name in ('source', 'bindings', 'review'):
        (dst/name).mkdir(exist_ok=True, parents=True)
    for src in (root/'source').glob('*.proto'):
        text = src.read_text()
        if src.name in ('nas.proto', 'nas_ies.proto'):
            text = it.annotate(text)
        (dst/'source'/src.name).write_text(text)
    it.compile_source(dst, sys.argv[3])
    it.comments(dst, sys.argv[3])
    for f in (root/'bindings').iterdir():
        if f.suffix in ('.pb', '.py', '.pyi'):
            assert f.read_bytes() == (dst/'bindings'/f.name).read_bytes(), f.name


def paths(ds):
    types = {m.name: m for d in ds.file if d.name in ('nas.proto', 'nas_ies.proto')
             for m in d.message_type}
    def walk(k, parents=()):
        assert k not in parents
        for f in types[k].field:
            yield k+'.'+f.name
            child = p.field_type(f)
            if child in types:
                yield from walk(child, parents+(k,))
    linked = {p.field_type(f) for m in types.values() for f in m.field}
    starts = sorted(b.roots | (set(types)-linked))
    assert len(starts) == 64
    return {k: list(walk(k)) for k in starts}


def compare(ds, domains):
    # Verify new information before projecting it out for the equality check.
    old = pb.FileDescriptorSet.FromString((control/'review'/'projection.pb').read_bytes())
    before = read(fixed/'review'/'domains.json')
    assert before[nr] == [1, 65535] and filters not in before
    assert domains == {**before, nr: [1, 300], filters: [17, 1024]}
    a, z = paths(old), paths(ds)
    extra = uas+'.spare_region_1'
    rows = []
    for k in a:
        assert [x for x in z[k] if x != extra] == a[k]
        rows.append(dict(root=k, previous=len(a[k]), current=len(z[k]), spare=z[k].count(extra),
                         size=z[k].count(nr), integer=z[k].count(filters)))
    assert set(a) == set(z)
    save('path-delta', rows)
    totals = {key: sum(r[key] for r in rows) for key in rows[0] if key != 'root'}
    print('Adopt full paths', totals, flush=True)
    assert totals == dict(previous=10924, current=10950, spare=26, size=2, integer=2)
    check = pb.FileDescriptorSet()
    check.CopyFrom(ds)
    owner, = [m for d in check.file for m in d.message_type if m.name == uas]
    f = owner.field[0]
    assert (f.name, f.type_name, f.number) == ('spare_region_1', '.nas.study.Spare7', 2)
    assert f.label == f.LABEL_OPTIONAL and f.type == f.TYPE_MESSAGE
    assert not f.HasField('oneof_index') and not f.options.ListFields()
    del owner.field[0]
    assert check == old
    current = it.exchange()
    assert len(current) == 2134
    (report/'exchange.json').write_text(json.dumps(current, sort_keys=True))
    assert current.pop(extra) == ['1200', None]
    assert current == read(fixed/'review'/'exchange.json')
    return totals


def mutations():
    # Reject ambiguous, unbound, empty, widened and mislabelled local domains.
    for cls, upper in [(ies.SnssaiLocationValidityNsAos, 65536),
                       (ies.MaxNumberOfSupportedPacketFilters, 2048)]:
        original = pb.DescriptorProto()
        cls.DESCRIPTOR.CopyToProto(original)
        target, _, _ = p.read_domain(original.enum_type[0], original)
        for edit in ('two', 'none', 'inverted', 'overflow', 'sentinel'):
            m = pb.DescriptorProto()
            m.CopyFrom(original)
            i = next(i for i, f in enumerate(m.field) if f.name == target)
            e = m.enum_type[0]
            if edit == 'two':
                duplicate = m.field.add()
                duplicate.CopyFrom(m.field[i])
                duplicate.name = 'another'
                duplicate.number = 77
            elif edit == 'none':
                del m.field[i]
            elif edit == 'inverted':
                e.value[1].number = e.value[2].number+1
            elif edit == 'overflow':
                e.value[2].number = upper
            else:
                e.value[0].name = 'UNRELATED'
            try:
                p.read_domain(e, m)
            except (ValueError, AssertionError):
                continue
            raise AssertionError((cls.__name__, edit))
    print('Adopt rejected 10 domain mutations', flush=True)


def layout(cls):
    result = []
    for f in cls.DESCRIPTOR.fields:
        t = kind(f)
        if not f.message_type.fields:
            width = f.message_type.enum_types_by_name['Spare'].values_by_name['BITS'].number
            result.append((None, width))
        else:
            width = {'Boolean': 1, 'Digit': 4}.get(t)
            if width is None:
                assert t.startswith('UInt')
                width = int(t[4:])
            result.append((f.name, width))
    return result


def pack(x, spec):
    value = 0
    for name, width in spec:
        if name:
            assert x.HasField(name) and getattr(x, name).HasField('value')
        n = getattr(x, name).value if name else 0
        assert 0 <= n < 1 << width
        value = value << width | n
    bits = sum(n for _, n in spec)
    assert bits % 8 == 0
    return value.to_bytes(bits//8, 'big')


def unpack(cls, raw, spec):
    x = cls()
    n = int.from_bytes(raw, 'big')
    assert len(raw)*8 == sum(w for _, w in spec)
    for name, width in reversed(spec):
        value = n & ((1 << width)-1)
        if name:
            slot = getattr(x, name)
            slot.value = bool(value) if slot.DESCRIPTOR.name == 'Boolean' else value
        n >>= width
    return x


def octets(domains):
    # TS 24.501 V19.6.2 9.11.2.18 and 9.11.4.9. Observe data before
    # any receiver disposition. Spare input is not a second writable value.
    cls = ies.ServiceLevelAaServiceStatusIndication
    spec = layout(cls)
    assert spec == [(None, 7), ('uas_services_enabled', 1)]
    outer = ies.ServiceLevelAaParameter.DESCRIPTOR
    arm = 'service_level_aa_service_status_indication'
    tag = b.keymap(outer, outer.oneofs[0])[arm]
    assert tag == 80 and b.frame(outer.fields_by_name[arm].message_type) == 'TLV'
    assert not cls().HasField('uas_services_enabled')
    for n in range(256):
        x = unpack(cls, bytes([n]), spec)
        wrapper = ies.ServiceLevelAaParameter()
        getattr(wrapper, arm).value.CopyFrom(x)
        y = type(wrapper).FromString(wrapper.SerializeToString())
        assert y.WhichOneof('value') == arm
        field = getattr(y, arm).value
        assert field.uas_services_enabled.HasField('value')
        assert field.uas_services_enabled.value == bool(n & 1)
        v = pack(field, spec)
        assert bytes([tag, len(v)])+v == bytes([0x50, 1, n & 1])
    cls = ies.MaxNumberOfSupportedPacketFilters
    spec = layout(cls)
    field = filters.split('.')[1]
    assert spec == [(field, 11), (None, 5)]
    lo, hi = domains[filters]
    for n in range(65536):
        x = unpack(cls, n.to_bytes(2, 'big'), spec)
        value = getattr(x, field).value
        assert value == n >> 5
        assert (lo <= value <= hi) == (17 <= (n >> 5) <= 1024)
        if lo <= value <= hi:
            assert pack(x, spec) == (n & 0xffe0).to_bytes(2, 'big')
    return dict(uas_octets=256, filter_words=65536)


def counts(domains):
    # Table 9.11.3.100.1, figures 3 and 4. Only the bounded NS-AoS
    # region belongs to this witness. Never borrow bytes past its fence.
    cls = ies.SnssaiLocationValidityNsAos
    element = ies.SnssaiLocationValidityNrCgi
    counter, items = cls.DESCRIPTOR.fields
    assert items.is_repeated and items.message_type == element.DESCRIPTOR
    bits = counter.message_type.enum_types_by_name['Count'].values_by_name['BITS'].number
    lo, hi = domains[nr]
    spec = layout(element)
    size = sum(w for _, w in spec)//8
    assert (bits, size) == (16, 8)
    prefix = bits//8

    def valid(n):
        return lo <= n <= hi

    def encode(x):
        n = len(x.nr_cgis)
        if not valid(n):
            return None
        return n.to_bytes(prefix, 'big')+b''.join(pack(item, spec) for item in x.nr_cgis)

    def decode(raw):
        if len(raw) < prefix:
            return None
        n = int.from_bytes(raw[:prefix], 'big')
        if not valid(n) or len(raw)-prefix != n*size:
            return None
        x = cls()
        for i in range(prefix, len(raw), size):
            x.nr_cgis.add().CopyFrom(unpack(element, raw[i:i+size], spec))
        return x

    for n in range(65536):
        assert valid(n) == (1 <= n <= 300)
    source = cls()
    assert encode(source) is None and decode(b'\0\0') is None
    payload = bytearray()
    for n in range(1, 302):
        item = source.nr_cgis.add()
        cell = (0x123456789+n-1) if n % 2 else 0xfffffffff
        item.nr_cell_id.value = cell
        item.mcc_digit_1.value, item.mcc_digit_2.value, item.mcc_digit_3.value = 4, 6, 0
        item.mnc_digit_1.value, item.mnc_digit_2.value = 0, 1
        item.mnc_digit_3.value = 15 if n % 2 else 2
        payload.extend((cell << 4).to_bytes(5, 'big'))
        payload.extend(bytes.fromhex('64 f0 10' if n % 2 else '64 20 10'))
        raw = n.to_bytes(2, 'big')+payload
        if n == 301:
            assert encode(source) is None and decode(raw) is None
            break
        assert encode(source) == raw
        result = decode(raw)
        assert result == source and encode(result) == raw
        assert not result.HasField(counter.name)
        assert decode(raw[:-1]) is None and decode(raw+b'\0') is None
    assert decode(b'\xff\xff') is None
    assert all(decode(raw[:i]) is None for i in (0, 1, 2))
    return dict(count_codes=65536, valid_sizes=300, truncated_or_extra=600,
                bytes_at_300=2+300*8)


def run():
    source_view()
    it.analyze(265, 1937)
    b.probe_values()
    mutations()
    p.type_check()
    ds, domains, stats = p.project(265)
    assert stats['domain_types'] == 2 and stats['narrower_size'] == 1
    results = dict(paths=compare(ds, domains), instances=stats)
    results.update(octets(domains))
    results.update(counts(domains))
    w = p.wire_checks(ds)
    assert w == read(control/'review'/'parameters.json')['witness']
    assert (b.s['roots'], b.s['ies'], b.s['lists'], b.s['choices'], b.s['arms'],
            b.s['bindings'], b.s['slots']) == (58, 178, 100, 39, 183, 32, 2094)
    results.update(graph=b.s, witnesses=w)
    (report/'adoption.json').write_text(json.dumps(results, indent=2))
    print('Adopt descriptor, PB states, bounded protocol tests and prior witnesses PASS', results, flush=True)


if __name__ == '__main__':
    run()
