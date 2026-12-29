"""Re-select compact declarations independently from A and compare the checked-in fixture."""
from collections import defaultdict,Counter
from pathlib import Path
import csv,re,sys
from google.protobuf import descriptor_pb2 as dp
import compare

path=Path(sys.argv[1])
tree=dp.FileDescriptorSet.FromString((path/'A/gen/all.pb').read_bytes())
choices={m.name for f in tree.file if f.name in compare.files for m in f.message_type
         if any(d.HasField('oneof_index') and not d.proto3_optional for d in m.field)}
blocks=defaultdict(list)
for r in compare.fields: blocks[r['owner']].append(r)
counts=Counter()
def trial(rows,mode):
    output=[]
    cost=len('option (NAS.PACK) = '+mode+';') if mode else 0
    next_octet=1
    free=8
    for r in rows:
        src=r['decl']
        args={k:int(v) for k,v in re.findall(r' (bits|msb|at): (\d+)',src)}
        at=args.get('at')
        msb=args.get('msb',8)
        width=args.get('bits')
        d=src
        if width and at and re.match(r'^(?:optional )?bool ',src):
            assert width==1
            d=d.replace(' bits: 1','')
        if at and msb==8: d=d.replace(' msb: 8','')
        if mode:
            assert at and width
            predicted=free if mode=='HIGH' else 8-free+width
            if next_octet==at and predicted==msb:
                d=re.sub(r' (at|msb): \d+','',d)
                d=d.replace(' [(NAS.F) = { }];',';').replace(' = { }];',' = {}];')
            if mode=='LOW':
                next_octet=at+(msb==8) if width<=msb else None
                free=8-msb if msb!=8 else 8
            else:
                offset=8-msb+width
                next_octet=at+offset//8
                free=8-offset%8
        output.append(dict(r,pack=mode,decl=d))
        cost+=len(d)
    return cost,output
recovered={}
for owner,rows in blocks.items():
    modes=['']
    if owner not in choices and all(' at: ' in r['decl'] and ' bits: ' in r['decl']
        and not re.search(r' (?:order|tail|length|count|delegate|source|selector|form|width):|^repeated ',r['decl']) for r in rows):
        counts['eligible']+=1
        modes+=['LOW','HIGH']
    price,winner=min((trial(rows,m) for m in modes), key=lambda row:row[0])
    counts['cost']+=price
    counts[winner[0]['pack'] or 'no-pack']+=1
    for r in winner: recovered[r['owner'],r['field']]=r
with (compare.HERE/'packed.csv').open() as stream:
    expected=list(csv.DictReader(stream))
assert len(expected)==len(recovered)==1930
for r in expected:
    assert r==recovered[r['owner'],r['field']],r
print('REBUILD',dict(counts))

# Compare complete packed owners. A mask is fixed before the local presence pattern.
import json
def load(k): return json.loads((path/k/'gen/bits.json').read_text())
a,af=load('A')
p,pf=load('P')
def reference(v):
    at,m,w,_=v
    b=(at-1)*8+8-m
    return [1<<j for j in range(b,b+w)]
def compact(v):
    at,m,w,_=v
    return ((1<<w)-1)<<((at-1)*8+8-m)
tests=Counter()
for owner,rows in blocks.items():
    if not recovered[owner,rows[0]['field']]['pack']: continue
    tests['owners']+=1
    n='ca.protocol.nas.v1.'+owner
    keys=[n+'.'+r['field'] for r in rows]
    anchors=[(at,m,w,val) for parent,idx,at,m,w,val in af if parent==n]
    stop=max([a[key][0]-1+(8-a[key][1]+a[key][2]+7)//8 for key in keys]+[o for o,_,_,_ in anchors])
    optional=[i for i,r in enumerate(rows) if '(NAS.O)' in r['decl'] or '(NAS.C)' in r['decl']]
    tests['optional']+=len(optional)
    patterns={frozenset(),frozenset(optional),*(frozenset([i]) for i in optional)}
    for omitted in patterns:
        ref=set()
        mask=0
        for at,m,w,val in anchors:
            ref.update(reference([at,m,w,False]))
            mask|=compact([at,m,w,False])
        for i,key in enumerate(keys):
            if i in omitted: continue
            field=compact(p[key])
            assert not mask&field
            mask|=field
            ref.update(reference(a[key]))
        assert sum(ref)==mask
        tests['patterns']+=1
        for end in range(stop+1):
            allowed=(1<<(8*end))-1
            assert sum(bit for bit in ref if bit<=allowed)==mask&allowed
            tests['ends']+=1
    for i in optional:
        if i+1<len(keys) and compact(p[keys[i+1]])!=compact(p[keys[i]]):
            tests['shift-next']+=1
print('CARRIERS',dict(tests))
