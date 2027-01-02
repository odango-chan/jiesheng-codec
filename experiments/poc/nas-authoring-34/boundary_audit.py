"""#68 descriptor audit only. No transformed schema or input to production Load."""
from collections import Counter, defaultdict
from functools import cache
import json
import re

import protobuf_author as b
from protobuf_author import kind, opt, report, save
from convergence import paths, role, width, uses
from choice_witnesses import read_rows

coverage = paths()
types = b.all_types
prior = {(r['owner'], r['field']): r['status'] for name in ('attribute', 'occurrence')
         for r in read_rows(report/(name+'-sites.csv'))}
assert len(prior) == 371 + 125


def show(key, value):
    print(key, json.dumps(value, sort_keys=True), flush=True)


def position(f):
    return f.containing_type.name, f.name


def occurrence(f):
    opts = f.GetOptions()
    keys = [k for k in (opt.M, opt.C, opt.O) if opts.HasExtension(k)]
    if not keys:
        return '', ''
    k, = keys
    v = opts.Extensions[k]
    return k.name, opt.NasIeFormat.Name(v.format) if v.HasField('format') else ''


def field_row(f):
    k, n = position(f)
    return dict(owner=k, field=n, type=kind(f), paths=coverage[k, n],
                old_check=prior.get((k, n), 'outside-ledger'))


def lengths(f):
    owner = f.containing_type
    fields = list(owner.fields)
    k, i = owner.name, f.index
    family, bits = role(f)
    following = fields[i+1:]
    assert following
    span = following[:1] if family == 'ItemLength' else following
    if bits == 4:
        assert width(span[0]) == 4
        span = span[1:]  # low half of the prefix octet is a cause, outside L
    first = span[0]
    guarded = bool(occurrence(f)[0])
    # A leading length on the element itself can cover its complete V.
    each = i == 0 and len(span) == len(following) and bool(uses[k]) and all(
        a.is_repeated for _, a in uses[k])
    whole = len(span) == 1 and first.is_repeated
    fmt = {8: 'LV', 16: 'LV_E'}.get(bits, 'nonstandard')
    if bits not in (8, 16):
        cls = 'packed' if bits == 4 else 'three-byte'
    elif guarded or (len(span) == 1 and occurrence(first)[0]):
        cls = 'guard'
    elif i == 1 and role(fields[0])[0] == 'Selector':
        cls = 'wide-tag' if role(fields[0])[1] == 16 else 'fixed-tag'
        if cls == 'fixed-tag':
            fmt = 'T'+fmt
    elif i == 1 and fields[0].enum_type and width(fields[0]) == 8:
        cls = 'value-tag'  # keep the actual tag incl. unknown values
    elif whole:
        cls = 'whole-list'
    elif each:
        cls = 'each-item'
    elif len(span) == 1 and not first.containing_oneof:
        cls = 'one-field'
    else:
        cls = 'suffix'
    return dict(**field_row(f), family=family, bits=bits, scope=cls, format=fmt,
                each=each, whole=whole, prefix_guard=occurrence(f)[0],
                target=' '.join(a.name for a in span),
                targets=len(span), first=first.name,
                parents=' '.join(p+'.'+a.name for p,a in uses[k]),
                first_check=prior.get(position(first), 'outside-ledger'))


def inventory():
    messages, lens, counts, tags, lists, scalars = [], [], [], [], [], []
    count_for = {}
    for k, m in types.items():
        for f in m.fields:
            guard, fmt = occurrence(f)
            if k in b.roots:
                assert guard
                if not fmt:
                    assert f.GetOptions().Extensions[opt.O].decoder_only
                messages.append(dict(**field_row(f), role=guard, format=fmt or 'receive-only'))
                continue
            family, bits = role(f)
            if family in ('Length', 'ItemLength'):
                lens.append(lengths(f))
            elif family == 'Count':
                a = next(a for a in m.fields[f.index+1:] if a.is_repeated)
                assert position(a) not in count_for
                count_for[position(a)] = f.name
                scope = ('guard' if guard else 'separated' if a.index != f.index+1 else
                         'packed' if bits % 8 else 'adjacent')
                counts.append(dict(**field_row(f), bits=bits, scope=scope,
                                   target=a.name, guard=guard, distance=a.index-f.index))
            elif family == 'Selector':
                tags.append(dict(**field_row(f), bits=bits, frame=b.frames.get(k, 'local')))
            elif re.fullmatch(r'UInt[0-9]+', kind(f)) and re.search(
                    r'length|number_of|_count$', f.name):
                scalars.append(field_row(f))  # review index only, never infer from a name
    by_owner = defaultdict(list)
    for r in lens:
        by_owner[r['owner']].append(r)
    for k, m in types.items():
        for f in m.fields:
            if not f.is_repeated:
                continue
            item = [r for r in by_owner[kind(f)] if r['each']]
            table = [r for r in by_owner[k] if r['whole'] and r['first']==f.name]
            enclosing = [r for r in by_owner[k] if not r['whole'] and f.name in r['target'].split()]
            count = count_for.get(position(f), '')
            scopes = [label for label, group in [('count', count), ('items', item),
                      ('table', table), ('in-suffix', enclosing)] if group]
            lists.append(dict(**field_row(f), count=count, scope='+'.join(scopes) or 'other',
                              table=' '.join(r['field'] for r in table),
                              items=' '.join(r['field'] for r in item),
                              enclosing=' '.join(r['field'] for r in enclosing),
                              internal=' '.join(r['field'] for r in by_owner[kind(f)] if not r['each'])))
    for name, rows, attr in [('messages', messages, 'format'), ('lengths', lens, 'scope'),
                             ('counts', counts, 'scope'), ('selectors', tags, 'frame'),
                             ('lists', lists, 'scope'), ('review-numeric', scalars, 'type')]:
        save('boundary-'+name, rows)
        show(name, {label:[len(group),sum(r['paths'] for r in group)]
              for label in sorted({r[attr] for r in rows})
              for group in [[r for r in rows if r[attr]==label]]})
    assert (len(messages), len(lens), len(counts), len(tags)) == (670,91,32,15)
    assert sum(r['paths'] for r in messages)==670
    assert [sum(r['paths'] for r in g) for g in (lens, counts, tags, lists)] == [629,166,311,476]
    assert (len(lists),sum(bool(r['items']) for r in lists),
            sum(bool(r['table']) for r in lists),
            sum(bool(r['items'] and r['table']) for r in lists),
            sum(bool(r['count'] and r['items']) for r in lists)) == (100,26,16,7,5)
    assert sum(r['scope']=='other' for r in lists)==36
    assert sum(r['old_check']=='not-established' for r in lens)==48
    show('length guards', [r['owner']+'.'+r['field'] for r in lens if r['scope']=='guard'])
    show('unresolved prefix facts', Counter(r['old_check'] for r in lens))
    return lens, counts


@cache
def span(k):
    # Send-side upper/lower bounds for plain products only. No IE metadata,
    # no comments, no inference through open bytes, repetition or CHOICE.
    m = types[k]
    if m.oneofs or not m.fields:
        return None
    lo = hi = 0
    for f in m.fields:
        if f.is_repeated or role(f)[0] in ('Count','Selector','Length','ItemLength'):
            return None
        if kind(f) in types:
            s = span(kind(f))
        else:
            bits = b.basic(f).get('bits')
            s = (bits,bits) if bits else None
        if not s:
            return None
        guard, _ = occurrence(f)
        lo += 0 if guard in ('C','O') else s[0]
        hi += s[1]
    return lo,hi


def metadata():
    rows, saved, costs = [], Counter(), Counter()
    source = (b.root/'source'/'nas_ies.proto').read_text()
    for k,m in types.items():
        if not m.GetOptions().HasExtension(opt.IE):
            continue
        ie = m.GetOptions().Extensions[opt.IE]
        present = {d.name:v for d,v in ie.ListFields()}
        assert set(present)=={'name','table','clause','value_min_octets','value_max_octets'}
        lo, hi = ie.value_min_octets, ie.value_max_octets
        s = span(k)
        exact = s is not None and s[0]==s[1] and s[0]%8==0
        eq = exact and s[0]==8*lo==8*hi
        label = ('exact' if eq else 'fixed-check' if exact else 'guarded' if s and
                 s==(lo*8,hi*8) else 'other')
        table = ie.table==ie.clause+'.1'
        # Roundtrip the reduced metadata with explicit defaults in an
        # isolated message. The generated descriptor remains unchanged.
        copy = opt.NasIeMetadata()
        copy.CopyFrom(ie)
        if table:
            copy.ClearField('table')
        if eq:
            copy.ClearField('value_min_octets')
            copy.ClearField('value_max_octets')
        copy.ParseFromString(copy.SerializeToString())
        if not copy.HasField('table'):
            copy.table = copy.clause+'.1'
        for attr in ('value_min_octets','value_max_octets'):
            if not copy.HasField(attr):
                assert exact
                setattr(copy,attr,s[0]//8)
        assert copy==ie
        refs = [occurrence(f)[1] for _,f in uses[k]]
        cap = bool(refs) and all(t in ('LV','TLV','LV_E','TLV_E') for t in refs) and (
            max(65535 if t.endswith('_E') else 255 for t in refs)==hi)
        # Counterfactual token costs in this file, including one leading space.
        line = source.split('message '+k+' {',1)[1].split('};',1)[0]
        for name,value in present.items():
            token = ' '+name+': '+(json.dumps(value,ensure_ascii=False) if isinstance(value,str) else str(value))
            assert line.count(token)==1, (k,token)
            costs[name] += len(token.encode())
            if table and name=='table':
                saved['table'] += len(token.encode())
            if eq and name.startswith('value_'):
                saved['pair'] += len(token.encode())
        rows.append(dict(ie=k, clause=ie.clause, table=ie.table, default_table=table,
                         minimum=lo, maximum=hi, bits=str(s), bounds=label,
                         min_zero=lo==0, all_uses_same_ceiling=cap,
                         uses=' '.join(x or 'inner' for x in refs) or 'seed'))
    assert len(rows)==178
    assert (sum(r['default_table'] for r in rows), sum(r['bounds']=='exact' for r in rows))==(175,60)
    assert saved=={'table':3680, 'pair':2408}
    assert sum(costs.values())==20366
    save('boundary-ie', rows)
    show('guarded match',[r['ie'] for r in rows if r['bounds']=='guarded'])
    show('metadata', dict(table=sum(r['default_table'] for r in rows),
         exceptions=[r['ie'] for r in rows if not r['default_table']],
         bounds=Counter(r['bounds'] for r in rows), costs=costs, saved=saved,
         fixed_check=[r['ie'] for r in rows if r['bounds']=='fixed-check'],
         zero=sum(r['min_zero'] for r in rows), ceilings=sum(r['all_uses_same_ceiling'] for r in rows)))

def economics(lens):
    # Charge hypothetical format tokens at every target. No new field number,
    # wrapper, comment or shared definition is credited. Alternative policies
    # for repeated fields are intentionally evaluated separately.
    totals = defaultdict(Counter)
    targets = defaultdict(list)
    for r in lens:
        cls = r['scope']
        if cls not in ('each-item','whole-list','one-field'):
            continue
        k = r['owner']
        f = types[k].fields_by_name[r['field']]
        group = [a for _,a in uses[k]] if cls=='each-item' else [types[k].fields_by_name[r['first']]]
        assert group
        blockers = [a for a in group if a.GetOptions().ListFields() or a.containing_oneof]
        if blockers:
            show('target already bound', [position(a) for a in blockers])
            continue
        token = ' [(M) = {format: '+r['format']+'}]'
        old = f'{kind(f)} {f.name} = {f.number};'
        for a in group:
            targets[position(a)].append(cls)
        totals[cls].update(dict(removed=1, added=len(group), old=len(old), new=len(token)*len(group),
                               paths=r['paths']))
    assert sum(len(v)>1 for v in targets.values())==5
    assert {k:v['old']-v['new'] for k,v in totals.items()}=={
        'one-field':200,'each-item':231,'whole-list':217}
    show('cost', totals)
    show('legacy by scope',{c:Counter(r['old_check'] for r in lens if r['scope']==c)
                             for c in sorted({r['scope'] for r in lens})})
    show('dual targets', {'.'.join(k):v for k,v in targets.items() if len(v)>1})


def accept(call, *args):
    try:
        return call(*args)
    except ValueError:
        return None


def check(value):
    if not value:
        raise ValueError


def frame(fmt, value, tag=b''):
    # Ordinary octet-aligned formats. No generic interpretation of 16-bit T.
    check(bool(tag)==fmt.startswith('T') and len(tag)<=1)
    n = {'V':0,'TV':0,'LV':1,'TLV':1,'LV_E':2,'TLV_E':2}[fmt]
    if not n:
        return tag+value
    check(len(value)<1<<(8*n))
    return tag+len(value).to_bytes(n,'big')+value


def take(fmt, raw, start, end, tag=b''):
    check(0 <= start <= end <= len(raw))
    if fmt.startswith('T'):
        check(start < end and raw[start:start+1] == tag)
        start += 1
    if 'L' not in fmt:
        return raw[start:end],end
    n = 2 if fmt.endswith('_E') else 1
    check(n<=end-start)
    size = int.from_bytes(raw[start:start+n],'big')
    start += n
    check(size<=end-start)
    return raw[start:start+size], start+size


def envelopes(lens, counts):
    import struct
    stats = Counter()
    for r in lens:
        if r['scope'] in ('packed','wide-tag','three-byte'):
            continue
        k = r['owner']
        tag = b''
        if r['scope']=='fixed-tag':
            parent, a = uses[k][0]
            tag = bytes([b.keymap(types[parent],a.containing_oneof)[a.name]])
        fmt = r['format']
        n = r['bits']//8
        cap = (1<<(8*n))-1
        stats['sites'] += 1
        for size in sorted({0,1,2,4,127,128,254,255,256,cap-1,cap,cap+1}):
            body = b'\x96'*size
            candidate = accept(frame,fmt,body,tag)
            if size>cap:
                assert candidate is None
                stats['overflow'] += 1
                continue
            fmt0 = '>B' if n==1 else '>H'
            original = tag+struct.pack(fmt0,size)+body
            assert candidate == original
            start = 1
            raw = b'X'+original+b'\x00\x01'
            end = start+len(original)
            assert take(fmt,raw,start,end+2,tag)==(body,end)
            stats['exact'] += 1
            for stop in sorted({start,start+len(tag)+n-1,end-1}):
                assert accept(take,fmt,raw,start,stop,tag) is None
                stats['truncated'] += 1
        if tag:
            assert accept(take,fmt,b'\x00\x00\x00',0,3,tag) is None
    for r in counts:
        bits = r['bits']
        desc = types[r['owner']].fields_by_name[r['field']].message_type
        size = desc.enum_types_by_name.get('Size')
        lower = size.values_by_name['MIN'].number if size else 0
        cap = (1<<bits)-1
        for v in range(cap+1):
            # Only the isolated physical count, not the local list domain.
            # Independent bit string vs a masked integer in a mixed header.
            wire = '101' + format(v, f'0{bits}b') + '01101'
            packed = (5<<(bits+5)) | (v<<5) | 13
            assert int(wire,2)==packed and ((packed>>5)&cap)==v
            assert (packed>>(bits+5), packed&31)==(5,13)
            stats['count_codes'] += 1
            if v<lower:
                stats['below_public_min'] += 1
    assert frame('V',b'X')==b'X' and frame('TV',b'X',b'T')==b'TX'
    assert take('TV',b'TXY',0,2,b'T')==(b'X',2)
    assert accept(take,'TV',b'TXY',0,2,b'Y') is None
    assert stats['sites']==81 and stats['count_codes']==71600
    show('opaque frame tests', stats)


def lists():
    from itertools import product
    # Independent explicit layout and a composed LV model, both restricted to
    # SST plus optional SD. A sentinel is outside the parent region.
    def original(values, counted):
        result = bytearray([0])
        for s,d in values:
            result.extend([1 if d is None else 4, s])
            if d is not None:
                result.extend([d>>16,(d>>8)&255,d&255])
        result[0] = len(values) if counted else len(result)-1
        return bytes(result)

    def read_explicit(raw, end, counted):
        check(end>0 and raw[0]>0)
        if not counted:
            check(raw[0]==end-1 and 2<=raw[0]<=80)
        pos, result = 1, []
        while pos<end:
            n = raw[pos]
            check(n in (1,4) and n+1<=end-pos)
            s = raw[pos+1]
            d = None if n==1 else (raw[pos+2]<<16)+(raw[pos+3]<<8)+raw[pos+4]
            result.append((s,d))
            pos += n+1
        check(not counted or len(result)==raw[0])
        return result

    def encode(values, counted):
        payload = b''.join(frame('LV',bytes([s])+(b'' if d is None else d.to_bytes(3,'big')))
                           for s,d in values)
        if counted:
            check(1<=len(values)<=255)
            return bytes([len(values)])+payload
        check(2<=len(payload)<=80)
        return frame('LV',payload)

    def decode(raw,end,counted):
        if counted:
            check(end>=1 and raw[0])
            left, pos = raw[0],1
        else:
            table, after = take('LV',raw,0,end)
            check(after==end and 2<=len(table)<=80)
            raw, end, pos = table,len(table),0
        values = []
        while (left>0 if counted else pos<end):
            item,pos = take('LV',raw,pos,end)
            check(len(item) in (1,4))
            values.append((item[0],None if len(item)==1 else int.from_bytes(item[1:],'big')))
            if counted:
                left -= 1
        check(pos==end)
        return values

    stats = Counter()
    for counted in (False,True):
        cls, key = ((b.ies.OperatorDefinedSnssaiCriteria,'snssai_pairs') if counted
                    else (b.ies.NsagSnssaiList,'snssais'))
        assert [kind(f) for f in cls.DESCRIPTOR.fields][:1]==['PositiveCount8' if counted else 'Length8']
        assert [kind(f) for f in cls.DESCRIPTOR.fields[1].message_type.fields]==['Length8','UInt8','UInt24']
        samples = [(s,d) for s in (0,1,255) for d in (None,0,0x010203,0xffffff)]
        limit = 255 if counted else 40
        for values in [[v] for v in samples]+[list(v) for v in product(samples,repeat=2)]+[[(1,None)]*limit]:
            msg = cls()
            for s,d in values:
                elt = getattr(msg,key).add()
                elt.sst.value = s
                if d is not None:
                    elt.sd.value = d
            restored = cls.FromString(msg.SerializeToString())
            recovered = [(x.sst.value,x.sd.value if x.HasField('sd') else None)
                         for x in getattr(restored,key)]
            assert recovered==values
            raw = original(values,counted)
            assert encode(recovered,counted)==raw
            for fn in (read_explicit,decode):
                assert fn(raw+b'ZZ',len(raw),counted)==values
            stats['pb_and_wire'] += 1
            for end in range(len(raw)):
                assert accept(read_explicit,raw,end,counted) is accept(decode,raw,end,counted) is None
                stats['truncated'] += 1
        assert accept(encode,[(1,None)]*(limit+1),counted) is None
        pair = original([(1,None),(2,0)],counted)
        assert accept(decode,pair,len(pair),not counted) is None
        for offset in (0,1,3):
            for v in range(256):
                a = pair[:offset]+bytes([v])+pair[offset+1:]
                x,y = [accept(fn,a+b'ZZ',len(a),counted) for fn in (read_explicit,decode)]
                assert x==y
                if x is not None:
                    assert encode(y,counted)==a
                stats['mutations_ok' if x is not None else 'mutations_reject'] += 1
    assert stats==dict(pb_and_wire=314,truncated=3454,mutations_ok=6,mutations_reject=1530)
    show('S-NSSAI', stats)


def message_formats():
    # Differential on framing only. Abstract V is supplied with an independent
    # extent for V/TV. It is not a claim that every test body is admissible.
    import struct
    stats = Counter()
    for name in sorted(b.roots):
        for f in types[name].fields:
            guard, fmt = occurrence(f)
            if not fmt:
                continue
            attr = f.GetOptions().Extensions[getattr(opt,guard)]
            if fmt == 'TV' and attr.value_bits == 4:
                check(0<=attr.iei<16)
                for x in range(16):
                    packed = (attr.iei<<4)|x
                    assert bytes.fromhex(f'{attr.iei:x}{x:x}')==bytes([packed])
                    assert divmod(packed,16)==(attr.iei,x)
                    stats['tv4'] += 1
                continue
            tag = bytes([attr.iei]) if fmt.startswith('T') else b''
            for n in (0,1,2,127,128,255,256):
                payload = b'X'*n
                if fmt in ('TLV','LV') and n>255:
                    assert accept(frame,fmt,payload,tag) is None
                    stats['overflow'] += 1
                    continue
                length = (struct.pack('>H',n) if fmt.endswith('_E') else
                          struct.pack('B',n) if fmt.endswith('LV') else b'')
                raw = tag+length+payload
                assert raw == frame(fmt,payload,tag)
                assert take(fmt,raw+b'Y',0,len(raw),tag)==(payload,len(raw))
                stats[fmt] += 1
    show('message format probes',stats)


def nested_controls():
    # Each adjacent Size8 owns exactly one child even if siblings follow.
    # These are framing probes, without DNN, S-NSSAI or TAI content validation.
    fields = types['ExtendedLadnEntry'].fields
    assert [kind(f) for f in fields[::2]]==['Size8']*3
    data = [b'\x01x', b'\x01', bytes(range(7))]
    raw = bytes.fromhex('02 01 78 01 01 07 00 01 02 03 04 05 06')
    assert b''.join(frame('LV',a) for a in data)==raw
    def three(w,end):
        pos = 0
        parts = []
        for _ in range(3):
            v,pos = take('LV',w,pos,end)
            parts.append(v)
        check(pos==end)
        return parts
    assert three(raw+b'xx',len(raw))==data
    for n in range(len(raw)):
        assert accept(three,raw,n) is None
    assert frame('LV',b''.join(data))!=raw

    # Mixed-width TLV and dynamically carried T. Do not collapse unknown
    # codes to the default enum member or infer L width from payload size.
    for t in range(256):
        v = bytes([t])
        assert frame('TLV',v,v)==bytes([t,1,t])
        assert frame('TLV_E',v,v)==bytes([t,0,1,t])
        for fmt in ('TLV','TLV_E'):
            buf = frame(fmt,v,v)
            assert take(fmt,buf+b'!',0,len(buf),v)==(v,len(buf))
            assert accept(take,fmt,buf,0,len(buf),bytes([t^1])) is None
    # Physical count remains a consumption bound when policy drops an item.
    # Synthetic skip predicate, not a decision about a particular NAS code.
    def scan(w,end):
        check(end>=1)
        pos, kept = 1,[]
        for _ in range(w[0]):
            v,pos = take('LV',w,pos,end)
            if v!=b'x':
                kept.append(v)
        check(pos==end)
        return kept
    body = bytes.fromhex('02 01 78 01 79')
    assert scan(body+b'!',5)==scan(bytes.fromhex('01 01 79'),3)==[b'y']
    assert accept(scan,b'\x01'+body[1:],5) is None
    assert accept(scan,body,4) is None
    # Check both count positions in a generated N3QAI value, with different
    # lengths. Counted physical items are independent of content byte sizes.
    entry = b.ies.N3qaiEntry()
    for i in (1,2):
        entry.qfis.add().qos_flow_identifier.value = i
    entry.parameters.add().identifier = 1
    assert (len(entry.qfis),len(entry.parameters))==(2,1)
    show('controls',dict(ladn_cuts=len(raw),dynamic_headers=512,skip=True))


if __name__=='__main__':
    ls, cs = inventory()
    metadata()
    envelopes(ls,cs)
    lists()
    message_formats()
    nested_controls()
    economics(ls)
