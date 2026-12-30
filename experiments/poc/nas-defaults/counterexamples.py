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
