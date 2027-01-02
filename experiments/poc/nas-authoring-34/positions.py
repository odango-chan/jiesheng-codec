"""Isolated #68 differential. The old side constructs independent TS layout vectors.
The second side reads the generated descriptors. No production loader imports this.
"""
from collections import Counter
from functools import lru_cache
from pathlib import Path
import json
import re
import sys

from google.protobuf import descriptor_pb2, json_format, message_factory

out, mode = Path(sys.argv[1]), sys.argv[2]
here = out / mode
sys.path.insert(0, str(here / 'bindings'))
import nas_ies_pb2 as ie
import nas_pb2 as api
import nas_options_pb2 as opt
from core import options_pb2 as core

stat = Counter()
ops = ('create', 'delete_rule', 'add_filters', 'replace_filters',
       'delete_filters', 'modify_without_filters')
ds = descriptor_pb2.FileDescriptorSet.FromString((here/'bindings/nas.pb').read_bytes())
docs = {d.name: json_format.MessageToDict(d, preserving_proto_field_name=True)
        for d in ds.file if not d.name.startswith('google/')}
(here/'docs.json').write_text(json.dumps(docs, sort_keys=True))


def pb(x):
    y = type(x).FromString(x.SerializeToString())
    assert x == y
    return y


def census():
    assert len(api.DESCRIPTOR.message_types_by_name) == 58
    assert sum(m.GetOptions().HasExtension(opt.IE)
               for m in ie.DESCRIPTOR.message_types_by_name.values()) == 178
    for mod in (api, ie):
        for m in mod.DESCRIPTOR.message_types_by_name.values():
            if m is ie.Constraint.DESCRIPTOR:
                continue
            stat['types'] += 1
            stat['groups'] += len(m.oneofs)
            for f in m.fields:
                x = message_factory.GetMessageClass(m)()
                if f.is_repeated:
                    stat['lists'] += 1
                    if f.message_type:
                        getattr(x, f.name).add()
                    else:
                        getattr(x, f.name).append(b'')
                elif f.message_type:
                    getattr(x, f.name).SetInParent()
                else:
                    setattr(x, f.name, f.default_value)
                y = pb(x)
                if f.has_presence:
                    assert y.HasField(f.name)
                if f.containing_oneof:
                    stat['arms'] += 1
                    assert y.WhichOneof(f.containing_oneof.name) == f.name
                y.ClearField(f.name)
                assert y == type(y)()
                stat['fields'] += 1
    for filename in ('nas.proto','nas_ies.proto'):
        src = (here/filename).read_text().split('\nmessage Constraint {')[0]
        stat['chars'] += len(re.sub(r'\s+', '', re.sub(r'//[^\n]*', '', src)))
    print('Positions', mode, dict(stat), flush=True)


def lv(data):
    return len(data).to_bytes(2, 'big') + data


def plain(x):
    return json_format.MessageToDict(x, preserving_proto_field_name=True,
                                    use_integers_for_enums=True)


def oracle():
    # Old projections carry no derived markers. Build expected NAS independently.
    rows = []
    def sample(x, wire):
        rows.append([type(x).__name__, wire.hex(), plain(pb(x))])
    for h in range(256):
        count, code = divmod(h, 16)
        for trailer in (b'', b'\x12\x01\x37\xff'):
            x = ie.PayloadContainerMultiplePayloads()
            wire = b'\x02'
            for header, data in ((h, trailer), (0x01, b'Z')):
                e = x.entries.add()
                e.payload_container_type = header & 15
                v = bytes([header])
                for i in range(header >> 4):
                    item = e.optional_ies.add()
                    item.type_of_optional_ie = (0x12, 0x24, 0xab)[i % 3]
                    item.ie_value = bytes(range(i % 4))
                    v += bytes([item.type_of_optional_ie, len(item.ie_value)]) + item.ie_value
                e.payload_container_entry_contents = data
                wire += lv(v + data)
            sample(x, wire)

    # TS 24.501 9.11.4.13. Structural samples include non-sending combinations.
    for op, name in enumerate(ops, 1):
        for dqr in (0, 1):
            for n in range(16):
                if (op in (2, 6) and n) or (op in (3, 5) and n == 0):
                    continue
                for tail in ([2] if op == 1 else [0] if op == 2 else [0, 1, 2]):
                    q = ie.QosRule()
                    q.qos_rule_identifier.value = 7
                    q.contents.dqr.value = bool(dqr)
                    body = getattr(q.contents, name)
                    body.SetInParent()
                    w = bytes([op << 5 | dqr << 4 | n])
                    for i in range(n):
                        if op == 5:
                            body.identifiers.add().identifier.value = i
                            w += bytes([i])
                        else:
                            p = body.filters.add()
                            p.direction = 3
                            p.identifier.value = i
                            p.components.add().match_all.SetInParent()
                            w += bytes([48+i, 1, 1])
                    if tail:
                        t = body if op == 1 else body.tail
                        t.precedence.value = 0
                        w += b'\0'
                        if tail == 2:
                            t.flow.segregation.value = True
                            t.flow.qos_flow_identifier.value = 5
                            w += b'\x45'
                    sample(q, b'\x07' + lv(w))

    # SOR header, Table 9.11.3.51.1 and figures 1..6. Keep raw spares outside PB.
    for h in range(256):
        ack, ap, lt, li = h & 1, h & 16, h & 4, h & 2
        if not ack and ap and not lt:
            continue
        for n in (range(17) if not ack and lt and li else [0]):
            for cmci in ([False, True] if not ack and ap else [False]):
                s = ie.SorTransparentContainer()
                s.sor_data_type = ack
                flags = (('msssnpnsils', 'mssnpnsi', 'mssi') if ack else
                         ('ack', 'list_type', 'list_indication'))
                for name, bit in zip(flags, (8, 4, 2)):
                    getattr(s, name).value = bool(h & bit)
                w = bytes([h]) + bytes(range(16))
                if ack:
                    s.acknowledgement_data.sor_mac_iue.value = bytes(range(16))
                else:
                    s.ap.value = bool(ap)
                    u = s.update_data
                    u.sor_mac_iausf.value = bytes(range(16))
                    u.counter_sor.value = b'\x01\x02'
                    w += b'\x01\x02'
                    if not lt:
                        u.secured_packet = b'\x01\x00\xff'
                        w += u.secured_packet
                    elif li:
                        ls = u.plmn_id_and_access_technology_list
                        ls.SetInParent()
                        if ap:
                            w += bytes([n * 5])
                        for i in range(n):
                            e = ls.entries.add()
                            e.plmn_id.value = bytes([0x21, 0xf3, i])
                            e.access_technology_identifier.value = b'\x40\x00'
                            w += e.plmn_id.value + e.access_technology_identifier.value
                    if ap:
                        a = u.additional_parameters
                        a.sssli.value = a.sssi.value = a.si.value = False
                        a.sscmi.value = cmci
                        if cmci:
                            a.sor_cmci.SetInParent()
                        w += b'\x02\0\0' if cmci else b'\x00'
                sample(s, b'\x73' + lv(w))
    (out/'vectors.json').write_text(json.dumps(rows))


census()
if mode == 'widths':
    oracle()
    sys.exit(0)


class Reject(Exception):
    pass


def need(test):
    if not test:
        raise Reject


def reject(fn, *args):
    try:
        fn(*args)
    except Reject:
        return
    raise AssertionError((fn.__name__, str(args)[:150]))


@lru_cache(None)
def choice(g):
    # Same symbol lookup as protobuf_author.keymap. No enum-order or PB-tag keys.
    m = g.containing_type
    e = m.enum_types_by_name[''.join(t.capitalize() for t in g.name.split('_'))+'Key']
    w = g.GetOptions().Extensions[core.CHOICE].BIT_WIDTH
    # Only external child fixture is the already-delimited match-all component.
    if not w:
        assert m is ie.PacketFilterComponent.DESCRIPTOR
        w = 8
    names = {f.name: e.values_by_name[(g.name+'_'+f.name).upper()].number
             for f in g.fields if (g.name+'_'+f.name).upper() in e.values_by_name}
    by_code = {v:k for k,v in names.items()}
    assert len(names) == len(by_code) and all(0 <= k < 2**w for k in by_code)
    return w, names, by_code


@lru_cache(None)
def fields(m):
    return tuple(f for f in m.fields if not f.containing_oneof or
                 f is f.containing_oneof.fields[0])


@lru_cache(None)
def meta(f):
    o = f.GetOptions()
    seq = o.Extensions[core.SEQUENCE_OF]
    fmt = o.Extensions[opt.M].format or o.Extensions[opt.C].format
    fixed = list(o.Extensions[ie.CONSTRAINT].size.single_value)
    assert len(fixed) <= 1
    return (o.HasExtension(opt.C), {0:0, opt.LV:o.Extensions[opt.M].PREFIX_BITS, opt.LV_E:16}[fmt],
            8 if seq.format == opt.LV else 0,
            seq.COUNT.PREFIX_BITS if seq.HasField('COUNT') else 0,
            fixed[0] if fixed else None, seq.size.range.min)


def bits(n, w):
    need(0 <= n < 1 << w)
    return format(int(n), '0%db' % w)


def binary(raw):
    return ''.join(format(b, '08b') for b in raw)


def octets(s):
    need(len(s) % 8 == 0)
    return int(s or '0', 2).to_bytes(len(s)//8, 'big')


def frame(s, w, shared=False):
    if not w:
        return s
    n = len(s) - (4 if shared else 0)
    need(n >= 0 and n % 8 == 0)
    return bits(n//8, w) + s


class Cursor:
    def __init__(self, data):
        self.s = data

    def take(self, n):
        need(0 <= n <= len(self.s))
        a, self.s = self.s[:n], self.s[n:]
        return a

    def num(self, w):
        return int(self.take(w), 2)

    def region(self, w, shared=False):
        return Cursor(self.take(8*self.num(w)+(4 if shared else 0))) if w else self


def atom(f, x, c):
    # Decoding has a cursor, encoding has the PB member.
    read = c is not None
    if f.enum_type:
        w = int(f.enum_type.containing_type.name[4:])
        return c.num(w) if read else bits(x, w)
    if not f.message_type:
        return octets(c.take(len(c.s))) if read else binary(x)
    m = f.message_type
    if read:
        x = message_factory.GetMessageClass(m)()
    t = m.name
    if t.startswith(('Zero','Spare')):
        w = m.enum_types[0].values_by_name['BITS'].number
        if read:
            need(c.num(w) == 0 or t.startswith('Spare'))
            return None
        return '0'*w
    if t == 'Boolean' or re.fullmatch(r'UInt\d+', t):
        w = 1 if t == 'Boolean' else int(t[4:])
        if not read:
            need(x.HasField('value'))
            return bits(x.value, w)
        x.value = bool(c.num(w)) if t == 'Boolean' else c.num(w)
    elif re.fullmatch(r'Octets\d+', t):
        n = int(t[6:])
        if not read:
            need(len(x.value) == n)
            return binary(x.value)
        x.value = octets(c.take(8*n))
    else:
        if not read:
            return visit(x, None)
        visit(x, c)
    return x


def size_bound(f, v):
    if not f.message_type and not f.enum_type:
        for r in f.GetOptions().Extensions[opt.M].size.range:
            need((not r.HasField('min') or len(v)>=r.min) and
                 (not r.HasField('max') or len(v)<=r.max))


projection = None


def visit(x, c):
    if projection is not None:
        return projection(x, c)
    return walk(x, c)


def walk(x, c, members=None, sizes=None):
    read = c is not None
    wire = ''
    for f in fields(x.DESCRIPTOR) if members is None else members:
        g = f.containing_oneof
        if g:
            w, forward, reverse = choice(g)
            if read:
                name = reverse.get(c.num(w))
                need(name is not None)
            else:
                name = x.WhichOneof(g.name)
                need(name in forward)
                wire += bits(forward[name], w)
            f = x.DESCRIPTOR.fields_by_name[name]
        conditional, inner, outer, cw, fixed, lower = meta(f)
        if sizes and f in sizes:
            assert fixed is None and not cw and f.is_repeated
            fixed = sizes[f]
        # Fixtures only use tail presence and the first optional empty LV_E.
        # Their presence is cross-checked against the independent old projection.
        shared = bool(inner==4 and f.message_type and f.message_type.fields[0].enum_type
                      and f.message_type.fields[0].enum_type.containing_type.name=='Code4')
        if conditional and not (c.s if read else x.HasField(f.name)):
            continue
        if read:
            region = c.region(outer)
            count = region.num(cw) if cw else fixed if f.is_repeated else 1
            n = 0
            while (bool(region.s) if count is None else n < count):
                left = len(region.s)
                item = region.region(inner, shared)
                v = atom(f, None, item)
                size_bound(f, v)
                need(not inner or not item.s)
                if f.is_repeated:
                    need(len(region.s) < left)
                    getattr(x, f.name).append(v)
                elif v is not None:
                    if f.message_type:
                        getattr(x, f.name).CopyFrom(v)
                    else:
                        setattr(x, f.name, v)
                n += 1
            need(n >= lower and (not outer or not region.s))
        else:
            v = getattr(x, f.name)
            items = v if f.is_repeated else [v]
            for value in items:
                size_bound(f, value)
            if not f.is_repeated and not (f.message_type and f.message_type.name.startswith(('Zero','Spare'))):
                need(x.HasField(f.name))
            need(len(items) >= lower and (fixed is None or fixed == len(items)))
            body = bits(len(items), cw) if cw else ''
            body += ''.join(frame(atom(f, it, None), inner, shared) for it in items)
            wire += frame(body, outer)
    return wire


def decode(cls, raw):
    x = cls()
    c = Cursor(binary(raw))
    visit(x, c)
    need(not c.s)
    return pb(x)


def encode(x):
    return octets(visit(pb(x), None))


def key(x):
    g, = x.DESCRIPTOR.oneofs
    a = x.WhichOneof(g.name)
    return choice(g)[1][a], getattr(x,a)


def project(x):
    if isinstance(x, ie.PayloadContainerMultiplePayloads):
        return {'entries':[plain(key(e)[1]) for e in x.entries]}
    if isinstance(x, ie.QosRule):
        data = plain(x)
        a = x.contents.WhichOneof('operation')
        data['contents']['dqr'] = data['contents'][a].pop('dqr')
        return data
    h, arm = key(x)
    result = {'sor_data_type':h & 1}
    names = ('msssnpnsils','mssnpnsi','mssi') if h & 1 else ('ack','list_type','list_indication')
    for name, mask in zip(names, (8,4,2)):
        result[name] = {'value':bool(h & mask)}
    if h & 1:
        result['acknowledgement_data'] = plain(arm)
    else:
        result['ap'] = {'value':bool(h & 16)}
        u = plain(arm)
        result['update_data'] = {**u.pop('update',{}), **u}
    return result


def closure():
    old = json.loads((out/'widths/docs.json').read_text())
    for file in ('nas_numbers.proto', 'nas_options.proto', 'core/options.proto'):
        assert old[file] == docs[file]
    def index(doc, filename):
        return {m['name']:m for m in doc[filename]['message_type']}
    for file in ('nas.proto', 'nas_ies.proto', 'nas_types.proto'):
        a, b = index(old,file), index(docs,file)
        gone = a.keys()-b.keys()
        new = b.keys()-a.keys()
        assert gone == ({'Count4','Selector3','Length8'} if file=='nas_types.proto' else set())
        assert new == ({'SorListWithParameters','SorParametersOnly','SorSecuredUpdate','SorListUpdate'} |
                       {'PayloadWith%dOptionalIes'%i for i in range(16)} |
                       {'ConsecutiveTacListByCode', 'ServiceAreaListConsecutiveTacListByCode',
                        'ServiceAreaListAllTaisByCode','RejectionsByCode','TimedRejectionsByCode'} |
                       {s+str(i+1) for s in ('NonConsecutiveTacList','DifferentPlmnTaiList',
                        'ServiceAreaListPlmnTacs','ServiceAreaListDifferentPlmnTais',
                        'Rejections','TimedRejections') for i in range(8 if 'Rejections' in s else 16)} if file=='nas_ies.proto' else set())
        changed = {k for k in a.keys() & b.keys() if a[k] != b[k]}
        if file=='nas.proto':
            assert changed == {'RegistrationComplete'}
            left, right = [obj['RegistrationComplete'] for obj in (a,b)]
            for z in (left,right):
                z['field'][4]['options'].pop('[nas.study.CONSTRAINT]')
            assert left == right
        elif file=='nas_ies.proto':
            types = [f.message_type.name for f in ie.QosRuleContents.DESCRIPTOR.fields]
            assert changed == set(types) | {'SorTransparentContainer','SorUpdateData',
                       'SorPlmnAccessTechnologyList','PayloadContainerEntry','QosRuleContents','CipheringDataSet','Non3gppDevice',
                       'NonConsecutiveTacList','DifferentPlmnTaiList','PartialTrackingAreaIdentityList',
                       'ServiceAreaListPlmnTacs','ServiceAreaListDifferentPlmnTais',
                       'ServiceAreaListPartialList','ExtendedRejectedNssaiPartialList'}, changed
            for t in types:
                assert b[t]['field'][0]['name']=='dqr'
                assert a[t]['field'] == b[t]['field'][1:]
            assert a['QosRuleContents']['field'][2:] == b['QosRuleContents']['field']
            assert a['QosRuleContents']['enum_type'] == b['QosRuleContents']['enum_type']
        else:
            assert not changed
        stat['identical business types'] += len(a.keys() & b.keys())-len(changed) if file!='nas_types.proto' else 0
    for cls, assigned, w in [(ie.PayloadContainerEntry, set(range(16)),4),
                             (ie.QosRuleContents,set(range(1,7)),3),
                             (ie.SorTransparentContainer,set(range(32))-{16,18,24,26},5)]:
        g, = cls.DESCRIPTOR.oneofs
        size, _, by_code = choice(g)
        assert size == w and set(by_code) == assigned
        if cls is ie.PayloadContainerEntry:
            for n, name in by_code.items():
                f = cls.DESCRIPTOR.fields_by_name[name].message_type.fields[1]
                assert meta(f)[4] == n
    field = api.RegistrationComplete.DESCRIPTOR.fields_by_name['sor_transparent_container']
    alternatives = field.GetOptions().Extensions[ie.CONSTRAINT].with_components
    assert len(alternatives)==16
    assert {key(a.present.sor)[0] for a in alternatives} == set(range(1,32,2))
    return field.GetOptions().Extensions[opt.O]


def sor_frame(raw):
    need(len(raw)>=3 and raw[0]==occ.iei and int.from_bytes(raw[1:3],'big')==len(raw)-3)
    return decode(ie.SorTransparentContainer, raw[3:])



def low_bits():
    # Direct physical lengths at the end of a shared octet. In each old
    # vector, the numeric source must equal the size of its byte string.
    for k in range(17):
        for e in range(16):
            for r in range(16):
                v = (bytes(18)+bytes([k])+b'a'*k+bytes([e])+b'b'*e+
                     bytes([r])+b'c'*r+bytes(7)+b'\x00')
                x = decode(ie.CipheringDataSet, v)
                assert (x.c0, x.eutra_pos_sib_applicability, x.nr_pos_sib_applicability) == (
                    b'a'*k, b'b'*e, b'c'*r)
                assert encode(x) == v
                stat['three low lengths'] += 1
                if e == r == 15:
                    for cut in range(len(v)):
                        reject(decode,ie.CipheringDataSet,v[:cut])
                        stat['low length cuts'] += 1
    for k in range(17,32):
        reject(decode,ie.CipheringDataSet, bytes(18)+bytes([k])+bytes(k+10))
        x.c0 = bytes(k)
        reject(encode,x)
        stat['C0 outside SIZE'] += 1
    # Logical counts. In TS 24.501 the last valid code and unused codes
    # collapse at reception, and a range can be represented by one TAC.
    for limit in (16,16,8):
        values = [min(i+1,limit) for i in range(limit*2)]
        assert len(set(values)) == limit and values.count(limit)==limit+1
        stat['count code aliases'] += len(values)-len(set(values))
        stat['logical count codes'] += len(values)



area_vectors = []


def more_vectors():
    # Non-3GPP identity only, followed by an independent sentinel (no attempt
    # to parse the connection information selected by the enclosing IE).
    spare, ident = ie.Non3gppDevice.DESCRIPTOR.fields[:2]
    w = meta(ident)[1]
    z = spare.message_type.enum_types[0].values_by_name['BITS'].number
    assert (z,w)==(1,7)
    for h in range(256):
        n = h & 127
        data = bytes(range(n))
        c = Cursor(binary(bytes([h])+data+b'!'))
        atom(spare, None, c)
        part = c.region(w)
        v = atom(ident, None, part)
        assert v == data and not part.s and octets(c.s)==b'!'
        assert octets(bits(0,z)+frame(binary(v),w)) == bytes([n])+data
        stat['device header cases'] += 1
        if n != (h & 63):
            stat['device boundary changes'] += 1
        if n:
            reject(Cursor(binary(data[:-1])).take, 8*n)
    # The first octet selects both variant and coded multiplicity.
    # Produce the oracle without consulting new arm names or SIZE values.
    plmn = bytes.fromhex('21f354')
    for cls, nt, flags in ((ie.PartialTrackingAreaIdentityList,3,1),
                           (ie.ServiceAreaListPartialList,4,2)):
        for flag in range(flags):
            for t in range(nt):
                for code in range(32):
                    n = min(16,code+1)
                    header = bytes([flag << 7 | t << 5 | code])
                    tacs = [(i+100).to_bytes(3,'big') for i in range(n)]
                    tail = (plmn+b''.join(tacs),plmn+tacs[0],
                            b''.join(plmn+s for s in tacs),plmn)[t]
                    x = decode(cls,header+tail)
                    kind, group = key(x)
                    raw, body = key(group)
                    assert (kind,raw) == (t,code) and encode(x)==header+tail
                    if t in (0,2):
                        assert len(getattr(body,body.DESCRIPTOR.fields[-1].name))==n
                    reject(decode,cls,header+tail[:-1])
                    area_vectors.append([cls.__name__, (header+tail).hex(), t, code, n, plain(body)])
                    stat['area cases'] += 1
    for timed in (0,1):
        for code in range(16):
            n = min(code+1,8)
            buf = bytes([timed<<4|code])+(b'\xb1' if timed else b'')
            buf += b''.join(bytes([0x11,i+1]) for i in range(n))
            x = decode(ie.ExtendedRejectedNssaiPartialList,buf)
            t, group = key(x)
            raw, body = key(group)
            assert (t,raw,len(body.rejected_snssais)) == (timed,code,n)
            assert encode(x)==buf
            reject(decode, type(x), buf[:-1])
            area_vectors.append([type(x).__name__, buf.hex(), t, code, n, plain(body)])
            stat['extended rejection cases'] += 1


if mode == 'lists':
    from list_projection import verify
    verify(sys.modules[__name__])
    sys.exit(0)

occ = closure()
low_bits()
more_vectors()
assert occ.format == opt.TLV_E and occ.iei == 0x73
headers = {t:set() for t in ('qos','payload','sor')}
for clsname, hx, expected in json.loads((out/'vectors.json').read_text()):
    cls = getattr(ie,clsname)
    wire = bytes.fromhex(hx)
    try:
        if cls is ie.SorTransparentContainer:
            family = 'sor'
            x = sor_frame(wire)
            # High spare bits are outside the typed value. Canonicalize only these.
            canonical = wire[:3]+bytes([wire[3]&31])+wire[4:]
            assert bytes([occ.iei])+lv(encode(x)) == canonical
            if wire[3]&17 == 17:
                # Acknowledgement bit 5 is spare. Test the projection as well.
                z = decode(cls, bytes([wire[3]&15])+wire[4:])
                assert project(z) == expected
                stat['ack spare pairs'] += 1
        else:
            family = 'qos' if cls is ie.QosRule else 'payload'
            x = decode(cls, wire)
            assert encode(x)==wire
        assert project(x)==expected, (project(x),expected)
        headers[family].add(wire[3])
        stat[family+' pairs'] += 1
        for k in range(len(wire)):
            if family=='sor':
                reject(sor_frame, wire[:k])
            else:
                reject(decode, cls, wire[:k])
            stat[family+' cuts'] += 1
    except Exception:
        print('Position failure', clsname, hx, flush=True)
        raise

assert len(headers['payload'])==256 and len(headers['sor'])==224
for h in range(256):
    if h not in headers['sor']:
        reject(decode, ie.SorTransparentContainer, bytes([h])+bytes(20))
        stat['unassigned SOR heads'] += 1
    if h not in headers['qos']:
        reject(decode, ie.QosRuleContents, bytes([h]))
        stat['other QoS heads'] += 1
    # These QoS negatives also test the count field itself, with no truncation.
    if h>>5 in (2,6) and h&15:
        reject(decode, ie.QosRuleContents, bytes([h])+bytes(h&15))
    if h>>5 in (3,5) and not h&15:
        reject(decode, ie.QosRuleContents, bytes([h])+b'\x01\x01')
assert len(headers['qos'])==128, len(headers['qos'])
for n in range(16):
    raw = bytes([n<<4 | 1])+b'\x12\x01\x03'*n
    obj = decode(ie.PayloadContainerEntry,raw)
    body = key(obj)[1]
    body.optional_ies.add(type_of_optional_ie=18,ie_value=b'')
    reject(encode,obj)
    stat['wrong count on write'] += 1
    if n:
        reject(decode, ie.PayloadContainerEntry, raw[:-1])
        stat['short option'] += 1
# A real inner overrun must not consume the following entry.
reject(decode, ie.PayloadContainerMultiplePayloads, b'\x02'+lv(b'\x11\x12\x02\x00')+lv(b'\x01z'))
for k in range(1,81):
    if k%5:
        reject(decode,ie.SorTransparentContainer,b'\x16'+bytes(18)+bytes([k])+bytes(k+1))
        stat['partial PLMN'] += 1
reject(decode,ie.SorTransparentContainer,b'\x16'+bytes(18)+b'\x05'+bytes(5)) # no AP header
reject(encode,ie.QosRuleContents())
reject(encode,ie.PayloadContainerEntry())
reject(encode,ie.SorTransparentContainer())
(out/'areas.json').write_text(json.dumps(area_vectors))
print('Positions verified', dict(stat),flush=True)
(out/'results.json').write_text(json.dumps(dict(stat),indent=2))
