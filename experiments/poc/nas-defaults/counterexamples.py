"""Clause-level tests. Structural hypotheses are separate from release policy."""
import csv,json,sys
from pathlib import Path
import bounded as b
root=Path(sys.argv[1]);gen=root/'M/gen'
B=bytes.fromhex
def splits(wire):
    # Witness subset of 9.11.4.37: QFIPI 0, PFPI 1.
    if not wire:return [()]
    if len(wire)<3 or wire[2]!=1:return []
    p=3;results=[]
    while p+2<=len(wire):
        kind=wire[p];length=wire[p+1]
        if not 1<=kind>>4<=3 or p+2+length>len(wire):break
        body=wire[p+2:p+2+length]
        if not (body==b'\x01' and kind>>4!=1 or len(body)==2 and body[0]==48 or len(body)==3 and body[0]==64):break
        p+=2+length
        for rem in splits(wire[p:]):results.append((p,)+rem)
    return results
w=B('000101310230113201013303400050')
assert sorted(splits(w))==[(7,8),(15,)]
print('M-AMBIG',w.hex(),splits(w))
# Count before receive filtering. Assert exact sibling alignment.
def qfi(r):
    head=r.take(3)
    if head[2]&1:raise ValueError('ambiguous')
    if not head[2]&2:return []
    count=r.num();v=r.take(count)
    if 0 in v:raise ValueError('reserved')
    return [x for x in v if x<=63]
for x in range(256):
    r=b.Region(B('00010202')+bytes([1,x])+B('000200'))
    if x:
        assert qfi(r)==([1,x] if x<=63 else [1])
    else:
        try:qfi(r);raise AssertionError()
        except ValueError as err:assert str(err)=='reserved'
    assert qfi(r)==[] and not r
print('M-QFI',256)
# 9.11.4.13 legal suffixes when represented as independently present carriers.
legal=[]
for op in range(1,7):
    for pr in range(2):
        for q in range(2):
            ok=not (q and not pr) and (pr==q==1 if op==1 else pr==q==0 if op==2 else True)
            if ok:legal.append((op,pr,q))
assert len(legal)==14
print('M-QOS',24,len(legal))
# Project already bounded RTP and NSSRG without changing raw framing.
cases=list(csv.DictReader((root/'J/gen/frames.csv').open()))
rows=[['family','case','wire','outcome']]
for row in cases:
    family,key,raw,expected=row.values()
    wire=B(raw)
    if family not in ('rtp','nssrg','cag'):continue
    r=b.Region(wire[5 if family=='rtp' else 6:]);body=r.child();r.end()
    result=[]
    try:
        while body:
            if family=='rtp':
                value=b.rtp(body)
                if value=='size':raise ValueError('size')
            elif family=='nssrg':value=b.nssrg(body)
            else:value=b.cag(body)
            result.append(value)
        if family=='cag' and key.startswith('4-0-'):raise ValueError('no-ids')
    except ValueError as e:result=['invalid-'+str(e)]
    s='|'.join(result)
    if family=='rtp':
        assert s.startswith('invalid-')==(expected!='valid')
        if expected=='size':assert s=='invalid-size'
    if family=='nssrg' and key=='17':assert s==bytes(range(1,17)).hex()
    if family=='cag':
        assert s.startswith('invalid-')==key.startswith(('4-0-','8-'))
    rows.append([family,key,raw,s])
assert len(rows)==59
for row in rows:print('M-RX',','.join(row))
with (gen/'rx.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)

# NSSRG association by HPLMN key, with a separate namespace for unmapped values.
def resolve(key):
    if len(key) in (1,4):return ('local',key)
    if len(key)==2:return ('mapped',key[1:])
    if len(key) in (5,8):return ('mapped',key[4:])
    raise ValueError('reserved')
def quotas(wire):
    r=b.Region(wire);seen={}
    while r:
        rec=r.child(1)
        key=resolve(rec.child(1).rest())
        if not rec:raise ValueError('empty')
        old=seen.get(key,b'')
        seen[key]=old+rec.take(min(len(rec),16-len(old)))
        rec.rest()
    return seen
def pair(k,v):return b.lv(b.lv(B(k))+v)
v=quotas(pair('0102',bytes(range(15)))+pair('0304050602',B('eeff'))+pair('02',B('22'))+pair('0102030402010203',B('33'))+pair('02010203',B('44')))
assert v=={('mapped',B('02')):bytes(range(15))+B('ee'),('local',B('02')):B('22'),('mapped',B('02010203')):B('33'),('local',B('02010203')):B('44')}
for n in range(256):
    try:resolve(bytes(n))
    except ValueError:assert n not in (1,2,4,5,8)
    else:assert n in (1,2,4,5,8)
print('M-MAPPED',len(v),256)
# PCO framing. Wide-length membership does not decide list membership.
wide={35,36,48,49,50,65,81,86};up={65,81,86}
def widths(x,u):return 2 if x in (up if u else wide) else 1
assert widths(1,True)==1 and 1 not in wide
assert sum(widths(k,True)!=widths(k,False) for k in range(65536))==5
for uplink in [False,True]:
    r=b.Region(B('0001000023')+bytes(widths(35,uplink))+B('00410000'))
    for expected in [1,35,65]:
        assert r.num(2)==expected
        assert not r.child(widths(expected,uplink))
    r.end()
print('M-PCO',65536,5)

# 9.11.4.38: zero has a specific whole-IE action. Look only inside a verified parent.
def reports(r):
    ie=r.child(1);items=[]
    while ie:
        count=ie.num()
        if count==0:ie.rest();return 'ignore-ie'
        items.append(ie.take(count))
    return items
for body,result in [('0104',[B('04')]),('0104000105','ignore-ie'),('000104','ignore-ie'),('0204050106',[B('0405'),B('06')])]:
    r=b.Region(b.lv(B(body))+B('77'))
    assert reports(r)==result and r.rest()==B('77')
b.expect(reports,B('020204'),'boundary')
print('M-URSP',5)
