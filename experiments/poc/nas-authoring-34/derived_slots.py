"""#68: disposable descriptor experiment. No generated input to Load."""
import json
import re
import sys
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

import protobuf_author as b
from protobuf_author import all_types as graph, kind, root, report, save, opt
from pb_witnesses import fragments

mode=sys.argv[2]
empty={k for k,m in b.public.DESCRIPTOR.message_types_by_name.items() if not m.fields}
uses=defaultdict(list)
for k,m in graph.items():
    for f in m.fields:
        uses[kind(f)].append((k,f))


def family(t):
    if 'Count' in t:
        return 'count'
    if t.startswith(('Length','Size')):
        return 'length'
    return 'selector' if t.startswith('Selector') else 'constant'


def width(f):
    if f.is_repeated or f.containing_oneof or f.GetOptions().ListFields():
        return 0
    return b.basic(f).get('bits',0)


def code(f,n):
    return bool(f.enum_type and width(f)==n)


def constrained(f):
    return kind(f).startswith(('PositiveCount','Min3Count'))


def plan(named):
    # Look for free positions in the *surviving* shapes. No clause, owner
    # allowlist, previous PB numbers, comments, spare names or old layout.
    insert=defaultdict(list)
    def add(k,i,t,why):
        insert[k,i].append((t,why))

    for k,m in graph.items():
        fs=list(m.fields)
        n=len(fs)
        if not fs or not uses[k] or m.GetOptions().HasExtension(opt.IE):
            continue
        if named and n==1 and not m.oneofs and not fs[0].is_repeated:
            # This variant deliberately depends on SIX nominal conventions.
            # Require a capitalized payload suffix. E.g. TLVEpco vs TLVEBytes.
            fmt=re.match(r'^(Wide)?(TV4|TLVE|TLV|LV)(?=[A-Z])',k)
            if fmt:
                wide,form=fmt.groups()
                if form!='LV':
                    assert all(f.containing_oneof for _,f in uses[k])
                    add(k,0,'Selector'+('16' if wide else '4' if form=='TV4' else '8'),'named-frame')
                if form!='TV4':
                    add(k,0,'Length16' if form=='TLVE' else 'Length8','named-frame')
        if not all(f.is_repeated for _,f in uses[k]):
            continue

        # A record composed exclusively of adjacent lists: test one octet
        # per cardinality. This is a profile hypothesis, not ASN.1 syntax.
        if n>=2 and all(f.is_repeated and not f.GetOptions().ListFields() for f in fs):
            for i in range(n):
                add(k,i,'Count8','adjacent-lists')

        # Packed low discriminator after a free high nibble. The measure
        # starts on the following octet for a length, NOT at bit 5.
        j=1 if kind(fs[0]) in ('Length8','Length16','Length24') else 0
        if n>j+1 and code(fs[j],4):
            if fs[j+1].is_repeated:
                add(k,j,'Count4','high-count')
            elif width(fs[j+1])==8 and not any(f.is_repeated for f in fs):
                add(k,j,'Length4','high-length')

        # Partial-octet flag header with a final parameter list.
        if n>1 and fs[-1].is_repeated and kind(fs[-2])=='Boolean' and all(map(width,fs[:-1])):
            gap=-sum(map(width,fs[:-1]))%8
            if gap:
                add(k,n-1,'Count'+str(gap),'low-count')

        # Tagged raw records, or a parameter CHOICE in a record with
        # preceding fields. Keep explicit long frames and uncounted sums.
        if n>=2 and code(fs[0],8) and not fs[1].is_repeated:
            raw=n==2 and kind(fs[1])=='bytes'
            union=fs[1].containing_oneof and all(f.containing_oneof==fs[1].containing_oneof for f in fs[1:])
            if raw or (union and all(f.index>0 for _,f in uses[k])):
                add(k,1,'Length8','parameter')

        if len(m.oneofs)!=1:
            continue
        g=m.oneofs[0]
        keys=b.keymap(m,g)
        if len(keys)!=len(g.fields) or not m.enum_types or g.fields[-1]!=fs[-1]:
            continue
        before=fs[:g.fields[0].index]
        arms=[list(f.message_type.fields) for f in g.fields if f.message_type]
        if len(arms)!=len(g.fields):
            continue
        heads=[a[0] for a in arms if a and constrained(a[0])]
        if not heads or len({width(a) for a in heads})!=1:
            continue
        count_bits=width(heads[0])
        # Tagged CHOICE occupying an octet together with flags and a count.
        # An independently retained constrained arm anchors the low width.
        if before and kind(before[-1])=='Boolean':
            p=len(before)
            while p and kind(before[p-1])=='Boolean':
                p-=1
            if not p or not kind(before[p-1]).startswith('Length'):
                continue
            w=8-count_bits-(len(before)-p)
            if w<=0 or not 0<=min(keys.values())<=max(keys.values())<(1<<w):
                continue
            add(k,p,'Selector'+str(w),'key-flags-count')
            for arm,fields in zip(g.fields,arms):
                if fields and constrained(fields[0]):
                    assert len(fields)>1 and fields[1].is_repeated
                    continue
                if fields and (kind(fields[0]).startswith(('Count','Zero'))):
                    continue
                assert len(uses[kind(arm)])==1
                if fields and fields[0].is_repeated:
                    add(kind(arm),0,'Count'+str(count_bits),'arm-count')
                elif not any(f.is_repeated for f in fields):
                    add(kind(arm),0,'Zero'+str(count_bits),'empty-arm')
        # Fixed octet alternatives with one or more constrained lists.
        elif not before and all(kind(a).startswith('Octets') or
                                 (len(fields)==2 and constrained(fields[0]) and fields[1].is_repeated)
                                 for a,fields in zip(g.fields,arms)):
            w=8-count_bits
            if 0<=min(keys.values())<=max(keys.values())<(1<<w):
                add(k,0,'Selector'+str(w),'key-count')
    return insert


def semantic_rows(proposed):
    # Ordered NAS projection. Original field identities of projected-away
    # slots are intentionally outside this comparison. Keep ALL host options.
    result={}
    for k,m in graph.items():
        fields=[]
        for i in range(len(m.fields)+1):
            for t,_ in proposed.get((k,i),[]):
                fields.append(['slot',t,''])
            if i==len(m.fields):
                break
            f=m.fields[i]
            options=f.GetOptions().SerializeToString(deterministic=True).hex()
            if kind(f) in empty:
                fields.append(['slot',kind(f),options])
            else:
                fields.append([f.name,kind(f),f.type,f.is_repeated,f.has_presence,
                               f.containing_oneof.name if f.containing_oneof else '',options])
        result[k]=[m.GetOptions().SerializeToString(deterministic=True).hex(),
                   [[e.name,[(v.name,v.number) for v in e.values]] for e in m.enum_types],
                   [b.keymap(m,g) for g in m.oneofs],fields]
    return result


def trial_types(predictions):
    # Rebuild only the NAS view for the existing wire probes. Host probes
    # below continue to use actual reduced classes.
    for (k,i),values in predictions.items():
        if values[0][1]=='named-frame':
            prefix=tuple(t for t,_ in values)
            b.frames[k]={('Length8',):'LV',('Selector4',):'TV4',('Selector8','Length8'):'TLV',
                         ('Selector8','Length16'):'TLV-E',('Selector16','Length8'):'WideTLV',
                         ('Selector16','Length16'):'WideTLV-E'}[prefix]
            b.products.pop(k)
    ts=b.study(trial=True)
    for (k,i),values in sorted(predictions.items(),reverse=True):
        if k in b.frames:
            continue
        if ts[k].get('type')=='CHOICE':
            ts[k]={'members':[ts[k]]}
        seq=ts[k]['members']
        assert not any(f.containing_oneof for f in list(graph[k].fields)[:i])
        for t,_ in reversed(values):
            w=int(re.search(r'\d+$',t)[0])
            slot=dict(type=t,bits=w,name='derived')
            if t.startswith('Zero'):
                slot['restricted-to']=(0,0)
            if t.startswith('Count'):
                target=next(x for x in seq[i:] if x['type']=='SEQUENCE OF')
                target.update(size=(0,2**w-1),source='derived')
            seq.insert(i,slot)
    assert len(ts)==474 and len(b.frames)==14
    return ts


def drop(k,f,variant):
    t=kind(f)
    if t not in empty:
        return False
    if variant=='no-prefix':
        return family(t)!='constant'
    if f.GetOptions().ListFields():
        return False
    if k in b.frames:
        return variant=='frames'
    fs=graph[k].fields
    if t in ('Count4','Count6','Zero4','Length4','Selector3','Selector4'):
        return True
    if t=='Length8' and f.index==1 and code(fs[0],8):
        return True
    return t=='Count8' and sum(a.is_repeated for a in fs)>1 and all(
        a.is_repeated or kind(a)=='Count8' for a in fs)


def inventory():
    users=Counter()
    clauses=defaultdict(set)
    anchors=b.roots|{k for k in graph if not uses[k]}
    assert len(anchors)==64
    def walk(k,clause,weight):
        m=graph[k]
        if m.GetOptions().HasExtension(opt.IE):
            clause=m.GetOptions().Extensions[opt.IE].clause
        users[k]+=weight
        clauses[k].add(clause)
        for f in m.fields:
            if kind(f) in graph:
                walk(kind(f),clause,weight)
    for k in sorted(anchors):
        walk(k,'',1)
    lines=[]
    lists=[]
    stats=Counter()
    sites=Counter()
    for k,m in graph.items():
        pending=None
        for i,f in enumerate(m.fields):
            t=kind(f)
            if f.is_repeated:
                lists.append(dict(owner=k,member=f.name,element=t,
                    count=pending or '-',previous=kind(m.fields[i-1]) if i else '-',paths=users[k]))
                pending=None
            if t not in empty:
                continue
            if family(t)=='count':
                pending=t
            target=''
            if pending:
                target=next(g.name for g in m.fields[i+1:] if g.is_repeated)
            elif t.startswith('Size'):
                target=m.fields[i+1].name
            elif t.startswith('Length'):
                target='next octet to local end' if t=='Length4' else 'local suffix'
            elif t.startswith('Selector'):
                target='local CHOICE' if m.oneofs else 'outer CHOICE'
            cond=f.GetOptions().HasExtension(opt.C)
            decision=('shape' if drop(k,f,'shape') else 'nominal' if drop(k,f,'frames') else
                      'presence' if cond else 'fixed' if family(t)=='constant' else
                      'domain' if constrained(f) else 'keep')
            assert '' not in clauses[k],k
            lines.append(dict(owner=k,member=f.name,position=i+1,slot=t,family=family(t),
                target=target,conditional=cond,decision=decision,paths=users[k],
                clauses=' '.join(sorted(clauses[k]))))
            sites[t]+=1
            stats[decision]+=1
            stats[decision+'-paths']+=users[k]
            stats[decision+'-'+family(t)]+=1
    assert len(lines)==264 and len(sites)==29 and sum(r['paths'] for r in lines)==1911
    assert len(lists)==100 and sum(x['count']!='-' for x in lists)==32
    print('Derived ledger',dict(stats),dict(sites),flush=True)
    print('Derived lists',dict(Counter(x['count'] for x in lists)),flush=True)
    print('Derived owners',[(r['owner'],r['slot']) for r in lines if r['decision']=='shape'],flush=True)
    save('derived-slots',lines)
    save('derived-lists',lists)
    save('derived-types',[dict(slot=t,**{a:sum(r['slot']==t and r['decision']==a for r in lines)
         for a in ('shape','nominal','presence','fixed','domain','keep')},total=sites[t],
         paths=sum(r['paths'] for r in lines if r['slot']==t)) for t in sorted(sites)])
    return lines


def compile_trial(label):
    path=root/'trials'/label
    for d in ('source','bindings','review'):
        (path/d).mkdir(exist_ok=True,parents=True)
    to_drop={(k,f.name) for k,m in graph.items() for f in m.fields if drop(k,f,label)}
    unused={t for t in empty if all((k,f.name) in to_drop for k,f in uses[t])}
    remaining=set(to_drop)
    for p in (root/'source').glob('*.proto'):
        src=p.read_text()
        if p.name=='nas_types.proto':
            for t in unused:
                src=src.replace('message '+t+' {}\n','')
        if p.name=='nas_ies.proto':
            def edit(chunk):
                k=chunk[1]
                def omit(match):
                    if (k,match[2]) in remaining:
                        remaining.remove((k,match[2]))
                        return ''
                    return match[0]
                return re.sub(r'(?:^  )?\b(\w+) (\w+) = \d+(?: \[.*?\])?;(?:  //[^\n]*)?(?:\n| )?',
                              omit,chunk[0],flags=re.M)
            src=re.sub(r'^message (\w+) \{.*?(?=^message |\Z)',edit,src,flags=re.M|re.S)
        (path/'source'/p.name).write_text(src)
    assert not remaining,remaining
    print('Derived compiling',label,len(to_drop),sorted(unused),flush=True)
    subprocess.run(['protoc','-I.',sys.argv[3],'--python_out=../bindings','--pyi_out=../bindings',
        '--include_imports','--descriptor_set_out=../bindings/nas.pb',
        *sorted(p.name for p in (path/'source').glob('*.proto'))],cwd=path/'source',check=True)
    subprocess.run([sys.executable,'-B',__file__,str(path),label],check=True)
    return json.loads((path/'review'/'derived.json').read_text())


def controls():
    # Pairs with the same public shape after erasure. The raw 00 header
    # distinguishes an empty prefixed sequence from no octets at all.
    assert not any(family(t)!='constant' for t in empty)
    groups=defaultdict(list)
    for k,m in graph.items():
        fields=m.fields
        if len(fields)==1 and kind(fields[0])=='bytes' and not m.GetOptions().ListFields():
            groups['octets'].append(k)
        if len(fields)==1 and fields[0].is_repeated:
            groups['list'].append(k)
        if len(fields)>1 and code(fields[0],8) and all(f.containing_oneof for f in fields[1:]):
            groups['code-choice'].append(k)
    print('Derived collisions',dict(groups),flush=True)
    return groups


def vectors(ts):
    totals=Counter()
    # Independent TS 24.501 fragment vectors. Check prefix widths read
    # from each reconstructed schema. A following sentinel is not payload.
    for name,low in (('MappedEpsBearerContext',4),('QosFlowDescription',6)):
        fs=ts[name]['members']
        prefix=fs[-2]
        assert prefix['type']=='Count'+str(low) and fs[-1]['size']==(0,(1<<low)-1)
        w=prefix['bits']
        for x in range(256):
            n=x&((1<<w)-1)
            high=x>>w
            assert n==x%2**low and high*2**low+n==x
            totals['packed-count']+=1
    for name in ('RejectedNssaiEntry','ExtendedRejectedNssaiRejectedSnssai'):
        head,cause,*_=ts[name]['members']
        assert (head['type'],cause['bits'])==('Length4',4)
        for x in range(256):
            n=x>>cause['bits']
            raw=bytes([x])+bytes(n)+b'\xff'
            assert raw[1+(raw[0]>>(8-head['bits'])):]==b'\xff'
            assert (n<<4|x%16)==x
            totals['packed-length']+=1
    fs=ts['PayloadContainerEntry']['members']
    assert [f.get('bits') for f in fs[:3]]==[16,4,4] and fs[1]['type']=='Count4'
    for x in range(256):
        assert (x>>fs[2]['bits'],x%16)==divmod(x,16)
        totals['high-count']+=1
    for k in ('PayloadContainerEventNotificationIndicator','PayloadContainerOptionalIe',
              'EpsParameter','N3qaiParameter','QosFlowParameter'):
        tag,l,_=ts[k]['members']
        assert (tag['bits'],l['type'],l['bits'])==(8,'Length8',8)
        for n in range(256):
            raw=bytes([1,n])+bytes(n)+b'\xfd'
            end=(tag['bits']+l['bits'])//8+raw[1]
            assert raw[end:]==b'\xfd' and raw[:end]==bytes([1,len(raw[2:end])])+raw[2:end]
            for stop in {0,1,end-1}:
                assert stop<2 or stop-2<raw[1]
                totals['parameter-cut']+=1
            totals['parameter-length']+=1
    for a in (0,1,2,254,255):
        for n in (0,1,2,254,255):
            f=ts['N3qaiEntry']['members']
            assert f[0]['type']==f[2]['type']=='Count8'
            raw=bytes([a])+bytes(a)+bytes([n])+b'\x01\x01\x09'*n+b'\xfa'
            pos=1+raw[0]
            assert raw[pos]==n and raw[pos+1+raw[pos]*3:]==b'\xfa'
            totals['two-counts']+=1
    print('Derived fragments',mode,dict(totals),flush=True)
    return totals


if mode=='no-prefix':
    b.probe_values()
    (report/'derived.json').write_text(json.dumps(controls()))
else:
    z={} if mode=='baseline' else plan(mode=='frames')
    print('Derived rules',mode,dict(Counter(why for a in z.values() for _,why in a)),flush=True)
    if z:
        print('Derived inferred',[(k,i,v) for (k,i),v in z.items()],flush=True)
        save('derived-inferred',[dict(owner=k,before_index=i,type=t,rule=why)
                                for (k,i),a in z.items() for t,why in a])
    rows=semantic_rows(z)
    b.probe_values()
    ts=trial_types(z)
    tests=vectors(ts)
    fragments(ts,tests)
    result=dict(projection=rows,tests=tests,slots=sum(len(uses[t]) for t in empty),empty=len(empty),
          source=sum(p.stat().st_size for p in (root/'source').glob('*.proto')),
          pyi=sum(p.stat().st_size for p in (root/'bindings').glob('*.pyi')))
    (report/'derived.json').write_text(json.dumps(result,sort_keys=True))
    print('Derived metrics',mode,{k:v for k,v in result.items() if k!='projection'},flush=True)
    if mode=='baseline':
        lines=inventory()
        groups=compile_trial('no-prefix')
        for group,members in groups.items():
            print('Derived erased signatures',group,dict(Counter(
                '+'.join(kind(f) for f in graph[k].fields if kind(f) in empty) or 'none'
                for k in members)),flush=True)
        for label in ('shape','frames'):
            check=compile_trial(label)
            truth=json.loads(json.dumps(rows))
            diff=[k for k in truth if truth[k]!=check['projection'][k]]
            assert check['projection']==truth,diff
            assert check['tests']==tests
            print('Derived match',label,len(rows),flush=True)
