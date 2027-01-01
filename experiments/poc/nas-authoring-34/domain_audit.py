"""#68 review only: compare typed constraints, structural envelopes and witnesses.

No descriptor edits. CSVs are evidence only. The structural projection deliberately
forgets predicates. It can rule out sizes, never authorize a branch or recovery.
"""
from collections import Counter
from functools import cache
from itertools import product
import json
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
    if f.is_repeated or kind(f)=='bytes':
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


if __name__=='__main__':
    fields()
    projections()
    metadata()
    uses()
