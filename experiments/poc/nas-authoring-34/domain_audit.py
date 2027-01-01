"""#68 review only: compare typed constraints, structural envelopes and witnesses.

No descriptor edits. CSVs are evidence only. The structural projection deliberately
forgets predicates. It can rule out sizes, never authorize a branch or recovery.
"""
from collections import Counter
from functools import cache
from itertools import product
import re

import protobuf_author as b
from protobuf_author import kind, opt, ies, report, save
from boundary_audit import (types, field_row, show, occurrence, position,
                            frame, take, check, accept)
from convergence import role, domains
from choice_witnesses import read_rows


def rows(s):
    return read_rows(report/(s+'.csv'))


def runs(values):
    out = []
    for v in sorted(set(values)):
        if out and v == out[-1][1]+1:
            out[-1][1] = v
        else:
            out.append([v,v])
    return out


def short(values):
    return '|'.join(str(a) if a==z else f'{a}..{z}' for a,z in runs(values))


def belongs(intervals, n):
    return any(a<=n<=z for a,z in intervals)


def intersect(left, right):
    return [(max(a,c),min(b,d)) for a,b in left for c,d in right if max(a,c)<=min(b,d)]


def surface(f):
    t = kind(f)
    if f.is_repeated:
        return 'items','list'
    if f.enum_type:
        return 'code',str(b.basic(f)['bits'])+' bits, open dispatch'
    if t in types:
        return 'product',t
    family,w = role(f)
    if family:
        return family,str(w)+' bits'
    if t=='string':
        return 'text','encoding required'
    if t=='bytes':
        return 'octets','open'
    if t.startswith('Octets'):
        return 'octets',t[6:]
    if t.startswith('Bit'):
        return 'bits',t[3:]
    if t=='Boolean':
        return 'bool','0..1'
    if t=='Digit':
        return 'integer','0..9'
    assert re.fullmatch(r'(Positive)?UInt\d+',t), t
    return 'integer',f'{int(t.startswith("Positive"))}..{(1<<b.basic(f)["bits"])-1}'


def fields():
    index, lists, raw, bindings = [], [], [], []
    counts = {(r['owner'],r['target']):r for r in rows('boundary-counts')}
    scalar = {(r['owner'],r['field']):r for r in rows('scalar-controls')}
    for k,m in types.items():
        for f in m.fields:
            axis, host = surface(f)
            key = k+'.'+f.name
            local = domains.get(key)
            idx = field_row(f)
            index.append(dict(**idx,axis=axis,carrier=host,local=local or '',
                              alternative=f.containing_oneof.name if f.containing_oneof else '',
                              presence=occurrence(f)[0]))
            if f.is_repeated:
                c = counts.get(position(f))
                if c:
                    bits = int(c['bits'])
                    typ = types[k].fields_by_name[c['field']].message_type
                    e = typ.enum_types_by_name.get('Size')
                    lower = e.values_by_name['MIN'].number if e else 0
                    inherited = [lower, (1<<bits)-1]
                    if e:
                        assert e.values_by_name['MAX'].number==inherited[1]
                    actual = local or inherited
                    assert inherited[0]<=actual[0]<=actual[1]<=inherited[1]
                    basis = 'narrower' if list(actual)!=inherited else 'shared' if e else 'capacity'
                else:
                    basis,actual = 'no-count',None
                lists.append(dict(**idx,basis=basis,limits=actual or '',item_bits=short(shape(kind(f)) or [])))
            if position(f) in scalar:
                r = scalar[position(f)]
                # Reuse the previous exhaustive PB trial. Here check whether
                # shorthand could bind and which domain would be lost.
                lo,hi = int(r['lower']),int(r['upper'])
                candidates = [a for a in m.fields if not a.is_repeated and
                              not a.containing_oneof and re.fullmatch(r'UInt\d+', kind(a))]
                reason = ('choice' if f.containing_oneof else 'ambiguous' if len(candidates)!=1
                          else 'zero-min' if not lo else 'eligible')
                raw.append(dict(**idx,lower=lo,upper=hi,carrier=host,
                                basis='table' if k=='RtpPayloadType' else r['basis'],
                                enum_range=reason,zero_min=lo==0,extra=r['outside']))
            if axis in ('integer','items','octets','bits'):
                bindings.append((k,axis,f))
    assert len(index)==2134 and sum(r['paths'] for r in index)==10950
    assert len(lists)==100 and len(raw)==14
    save('domain-fields',index)
    save('domain-lists',lists)
    save('domain-scalars',raw)
    show('carriers',Counter(r['axis'] for r in index))
    show('list limits',Counter(r['basis'] for r in lists))
    show('scalar limits',dict(binding=Counter(r['enum_range'] for r in raw),
         zero=sum(r['zero_min'] for r in raw),outside=sum(int(r['extra']) for r in raw),
         eligible=[r['owner']+'.'+r['field'] for r in raw if r['enum_range']=='eligible']))
    groups=Counter((k,a) for k,a,f in bindings if not f.containing_oneof)
    show('multiple targets',Counter(a for (k,a),v in groups.items() if v>1))


def sums(a,b):
    return {x+y for x in a for y in b}


def component(f):
    if f.is_repeated or kind(f) in ('bytes','string'):
        return None
    if kind(f) in types:
        s = shape(kind(f))
    else:
        family,w = role(f)
        if family in ('Count','Length','ItemLength','Selector'):
            return None
        w = w or b.basic(f).get('bits')
        s = {w} if w else None
    if s and occurrence(f)[0] in ('O','C'):
        return s | {0}
    return s


def sequence(fs):
    sizes = {0}
    for f in fs:
        if f.containing_oneof:
            if f!=f.containing_oneof.fields[0]:
                continue
            arms = [component(a) for a in f.containing_oneof.fields]
            if not all(arms):
                return None
            domain = set().union(*arms)
        else:
            domain = component(f)
        if not domain:
            return None
        sizes = sums(sizes,domain)
    return sizes


@cache
def shape(k):
    # No implied padding. No projection through another dynamic header.
    if k not in types or not types[k].fields:
        return None
    return sequence(types[k].fields)


def octets(bits):
    return {n//8 for n in bits if n%8==0} if bits else set()


def projections():
    ieset, lengths = [], []
    gaps = [r for n in ('attribute','occurrence') for r in rows(n+'-gaps')
            if r['attribute'].startswith('value_')]
    for r in rows('boundary-ie'):
        k = r['ie']
        s = shape(k)
        v = octets(s)
        lo,hi = int(r['minimum']),int(r['maximum'])
        hits = {n for n in v if lo<=n<=hi}
        status = ('fixed' if r['bounds']=='exact' else 'open' if not s else
                  'alignment' if len(s)!=len(v) else 'disjoint' if not hits else
                  'outside' if v!=hits else 'holes' if len(hits)<hi-lo+1 else 'envelope')
        ieset.append(dict(ie=k,minimum=lo,maximum=hi,status=status,shape_bits=short(s or []),
                          whole_octets=short(v),intersection=short(hits)))
    for r in rows('boundary-lengths'):
        k = r['owner']
        m = types[k]
        fs = [m.fields_by_name[x] for x in r['target'].split()]
        bits = sequence(fs)
        v = octets(bits)
        ends = [a for a in gaps if (a['owner'],a['field'])==(k,r['field'])]
        predicate = r['prefix_guard'] or any(occurrence(a)[0] for a in fs)
        status = ('open' if not v or len(v)!=len(bits) else
                  'guarded' if predicate else 'choice' if any(a.containing_oneof for a in fs)
                  else 'finite')
        restored = [a['attribute'] for a in ends if v and
                    int(a['value'])==(min(v) if a['attribute'].startswith('value_min') else max(v))]
        lengths.append(dict(owner=k,field=r['field'],status=status,possible_octets=short(v),
                            gaps=len(ends),end_matches=len(restored),compared=' '.join(restored)))
    save('domain-ie',ieset)
    save('domain-lengths',lengths)
    show('IE shape', Counter(r['status'] for r in ieset))
    show('IE discrete',[(r['ie'],r['intersection']) for r in ieset if r['status']=='holes'])
    show('length shape',Counter(r['status'] for r in lengths))
    show('prefix endpoints',dict(gaps=sum(r['gaps'] for r in lengths),
         coincident=sum(r['end_matches'] for r in lengths),
         cases=[(r['owner'],r['possible_octets'],r['end_matches']) for r in lengths if r['end_matches']]))
    show('length sets',[(r['owner'],r['possible_octets']) for r in lengths if r['possible_octets']])


def metadata():
    costs = Counter()
    for r in rows('boundary-ie'):
        a,z = int(r['minimum']),int(r['maximum'])
        old = f' value_min_octets: {a} value_max_octets: {z}'
        new = f' SIZE: {{exact: {a}}}' if a==z else f' SIZE: {{min: {a} max: {z}}}'
        costs['original'] += len(old)
        costs['rewrite_all'] += len(new)
        if r['bounds']!='exact':
            costs['after_fixed'] += len(old)
            costs['after_both'] += len(new)
        else:
            assert a==z
    show('IE tokens',costs)
    return costs


def uses():
    sites, policies, sends = [], [], []
    cost = Counter()
    for k in sorted(b.roots):
        for f in types[k].fields:
            tag,fmt = occurrence(f)
            opts = f.GetOptions()
            occ = opts.Extensions[getattr(opt,tag)]
            lo,hi = 0,None
            if f.message_type and f.message_type.GetOptions().HasExtension(opt.IE):
                meta = f.message_type.GetOptions().Extensions[opt.IE]
                lo,hi = meta.value_min_octets, meta.value_max_octets
            elif kind(f).startswith('Octets'):
                lo=hi=int(kind(f)[6:])
            cap = {'LV':255,'TLV':255,'LV_E':65535,'TLV_E':65535}.get(fmt)
            for name in ('value_min_octets','value_max_octets'):
                if not occ.HasField(name):
                    continue
                bound = getattr(occ,name)
                base = lo if name=='value_min_octets' else hi
                why = ('inherited' if bound==base else 'capacity' if name=='value_max_octets'
                       and bound==cap and (hi is None or hi>cap) else 'local')
                if why!='local':
                    cost[why]+=len(' '+name+': '+str(bound))
                sites.append(dict(**field_row(f),format=fmt,endpoint=name,value=bound,ie=base,
                                  capacity=cap,basis=why))
            for name in ('send_min_octets','send_max_octets','send_max_items',
                         'receive_prefix_octets','receive_keep_items'):
                if occ.HasField(name):
                    policies.append(dict(**field_row(f),policy=name,value=getattr(occ,name)))
            for i,send in enumerate(opts.Extensions[opt.SEND]):
                measure = 'predicate'
                if send.HasField('min_size') or send.HasField('max_size'):
                    target = f.message_type.fields_by_name[send.member]
                    measure = surface(target)[0]
                sends.append(dict(**field_row(f),order=i,measure=measure,guard=str(send).strip()))
    for name,items in [('uses',sites),('policies',policies),('send',sends)]:
        save('domain-'+name,items)
    show('local constraints',dict(endpoints=Counter(r['basis'] for r in sites),
         fields=len({(r['owner'],r['field']) for r in sites}),send=Counter(r['measure'] for r in sends),
         policy=Counter(r['policy'] for r in policies),cost=cost,
         matches=[(r['owner'],r['field'],r['endpoint']) for r in sites if r['basis']!='local']))

# TS 24.501 V19.6.2 Table 9.11.2.8.1: independent transfer rows.
layout = {1:(0,),2:(0,2),4:(0,1),5:(0,1,2),8:(0,1,2,3)}
members = ('sst','sd','mapped_hplmn_sst','mapped_hplmn_sd')
widths = (1,3,1,3)
allowed = [(1,2),(4,5),(8,8)]


def source_encode(x):
    active = tuple(i for i,v in enumerate(x) if v is not None)
    n = next((n for n,indices in layout.items() if indices==active),None)
    check(n is not None)
    data = bytearray([n])
    for i in active:
        v = x[i]
        for off in reversed(range(widths[i])):
            data.append((v>>(off*8))&255)
    return bytes(data)


def source_decode(raw,end):
    check(0<end<=len(raw) and end==raw[0]+1 and raw[0] in layout)
    x = [None]*4
    pos = 1
    for i in layout[raw[0]]:
        v = 0
        for _ in range(widths[i]):
            v = v*256+raw[pos]
            pos+=1
        x[i]=v
    check(pos==end)
    return tuple(x)


def components(mask):
    s,d,m,t = mask
    return s and (not t or (d and m))


def normalized_encode(x):
    check(components(tuple(v is not None for v in x)))
    v = b''.join(n.to_bytes(w,'big') for n,w in zip(x,widths) if n is not None)
    check(belongs(allowed,len(v)))
    return frame('LV',v)


def normalized_decode(raw,end):
    v,pos = take('LV',raw,0,end)
    check(pos==end and belongs(allowed,len(v)))
    # Enumerate structural alternatives, never try consuming each arm.
    mask, = [m for m in product((False,True),repeat=4) if components(m) and
             sum(w for w,on in zip(widths,m) if on)==len(v)]
    result = []
    i = 0
    for w,on in zip(widths,mask):
        result.append(int.from_bytes(v[i:i+w],'big') if on else None)
        if on:
            i+=w
    check(i==len(v))
    return tuple(result)


def discrete():
    assert tuple(f.name for f in types['Snssai'].fields)==members
    assert tuple(b.basic(f)['bits']//8 for f in types['Snssai'].fields)==widths
    assert runs(layout)==[list(x) for x in allowed]
    assert octets(shape('Snssai'))=={1,2,4,5,7,8}
    assert intersect(allowed,[(1,4)])==[(1,2),(4,4)]
    stats=Counter()
    evidence=[]
    for mask in product((False,True),repeat=4):
        n = sum(w for w,on in zip(widths,mask) if on)
        explicit = tuple(i for i,on in enumerate(mask) if on) in layout.values()
        assert components(mask)==explicit
        evidence.append(dict(mask=''.join(str(int(t)) for t in mask),size=n,
                             size_only=belongs(allowed,n),with_sst=mask[0] and belongs(allowed,n),
                             legal_shape=explicit))
        for values in product((0,1,255), (0,0x010203,0xffffff), (0,127,255), (0,0x123456,0xffffff)):
            x = tuple(v if on else None for v,on in zip(values,mask))
            msg = ies.Snssai()
            for key,val in zip(members,x):
                if val is not None:
                    getattr(msg,key).value=val
            y = ies.Snssai.FromString(msg.SerializeToString())
            assert x==tuple(getattr(y,k).value if y.HasField(k) else None for k in members)
            a,z = accept(source_encode,x),accept(normalized_encode,x)
            assert a==z and (a is not None)==explicit
            if a is not None:
                assert source_decode(a,len(a))==normalized_decode(z,len(z))==x
            stats['encode_ok' if explicit else 'encode_reject']+=1
    assert sum(r['with_sst'] and not r['legal_shape'] for r in evidence)==2
    save('domain-snssai',evidence)
    for n in range(256):
        for tail in (bytes(n), bytes(range(n)), b'\xff'*n):
            buf = bytes([n])+tail+b'ZZ'
            for end in (0,n,n+1,n+2):
                a,z=[accept(fn,buf,end) for fn in (source_decode,normalized_decode)]
                assert a==z
                if z is not None:
                    assert normalized_encode(z)==buf[:end]
                stats['read_ok' if a is not None else 'read_reject']+=1
    # The three restricted LV uses forbid both mapped fields on SEND.
    restricted = []
    for k in b.roots:
        for f in types[k].fields:
            if kind(f)=='Snssai' and f.GetOptions().Extensions[opt.SEND]:
                g, = f.GetOptions().Extensions[opt.SEND]
                assert set(g.absent)==set(members[2:])
                assert f.GetOptions().Extensions[opt.M].value_max_octets==4
                restricted.append(k)
    assert len(restricted)==3
    assert {n for n,ids in layout.items() if set(ids)<={0,1}}=={1,4}
    show('discrete S-NSSAI',stats)


def totals():
    # Length witnesses only. Values have no procedure semantics here.
    table=[]
    for name,sizes,limit,ceiling in [
            ('requested/allowed',{1+n for n in layout},8,72),
            ('configured/pending',{1+n for n in layout},16,144),
            ('requested mapped',{2,5},8,40)]:
        possible={0}
        pairs=set()
        for count in range(1,ceiling//min(sizes)+1):
            possible = {n for n in sums(possible,sizes) if n<=ceiling}
            pairs.update((count,n) for n in possible)
        valid = {(c,n) for c,n in pairs if c<=limit}
        lengths = {n for c,n in valid}
        same_length = {n for c,n in pairs-valid}&lengths
        assert (limit+1,2*(limit+1)) in pairs-valid
        assert min(same_length)==2*(limit+1)
        entry=dict(context=name,cap=ceiling,limit=limit,reachable=short(lengths),
                   pairs=len(pairs),bounded=len(valid),over_count=len(pairs-valid),
                   ambiguous_sizes=len(same_length),witness=min(same_length))
        table.append(entry)
    save('domain-totals',table)
    show('list domains',table)
    # Valid byte length with illegal count, and a valid count at the same
    # length. Check both through generated messages and the element codec.
    for cap in (8,16):
        for count in (cap,cap+1):
            m=ies.Nssai()
            chunks=[]
            for i in range(count):
                z=m.snssai_values.add().snssai
                z.sst.value=1
                mapped = i<2 and count==cap
                if mapped:
                    z.mapped_hplmn_sst.value=2
                chunks.append(normalized_encode((1,None,2 if mapped else None,None)))
            raw=frame('TLV',b''.join(chunks),b'\x15' if cap==8 else b'\x31')
            v,end=take('TLV',raw,0,len(raw),raw[:1])
            assert len(v)==2*(cap+1) and end==len(raw)
            pos=0
            result=[]
            while pos<len(v):
                after=pos+v[pos]+1
                result.append(source_decode(v[pos:after],after-pos))
                pos=after
            restored=ies.Nssai.FromString(m.SerializeToString())
            assert len(result)==len(restored.snssai_values)==count
            assert belongs([(1,cap)],len(result))==(count==cap)
            # UE retention for Allowed and Configured, NOT Requested.
            pos,stored=0,[]
            while pos<len(v) and len(stored)<cap:
                val,pos=take('LV',v,pos,len(v))
                stored.append(normalized_decode(frame('LV',val),1+len(val)))
            assert stored==result[:cap] and len(v)-pos==2*(count-cap)
            assert b''.join(normalized_encode(t) for t in result)==v
            assert (b''.join(normalized_encode(t) for t in stored)==v)==(count==cap)


def policy():
    # Distinguish physical consumption from a receive projection. Deliberately
    # use complete items, without deciding what a malformed suffix would do.
    x=ies.RtpPayloadInformation()
    for n in range(256):
        y=x.rtp_payload_types.add()
        y.rtp_payload_type.value=n
    decoded=ies.RtpPayloadInformation.FromString(x.SerializeToString())
    values=[p.rtp_payload_type.value for p in decoded.rtp_payload_types]
    assert values==list(range(256))  # PB carrier only, too many for Count8
    assert not belongs([(0,255)],len(values))
    stats=Counter()
    for n in values:
        raw=bytes([3,0,n,127])
        kept=[v for v in raw[1:1+raw[0]] if belongs([(0,127)],v)]
        assert kept==([0,n,127] if n<128 else [0,127])
        stats['rtp_ignored' if len(kept)<3 else 'rtp_kept']+=1
    for size in (7,8,9):
        data=bytes([0x10,1])*size  # high nibble L=1, opaque cause in low nibble
        wire=frame('TLV',data,b'\x11')+b'!'
        body,end=take('TLV',wire,0,len(wire),b'\x11')
        assert wire[end:]==b'!' and 2<=len(body)<=40
        pos,kept=0,[]
        while pos<len(body) and len(kept)<8:
            w=body[pos]>>4
            check(w==1 and pos+1+w<=len(body))
            kept.append(body[pos:pos+1+w])
            pos+=1+w
        assert len(kept)==min(size,8)
        assert len(body)-pos==max(0,size-8)*2
    show('receive controls',stats)


if __name__=='__main__':
    fields()
    projections()
    metadata()
    uses()
    discrete()
    totals()
    policy()
