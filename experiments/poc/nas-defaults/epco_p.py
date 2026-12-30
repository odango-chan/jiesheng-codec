"""Execute the P list relation on bounded ePCO unit spans, without Go marker dispatch.
Content types not covered by the field checks remain opaque in this experiment.
"""
import csv,sys
from pathlib import Path
from collections import Counter
gen=Path(sys.argv[1]).resolve()/'typed-p'/'gen'
sys.path.insert(0,str(gen))
import wire_p_pb2 as w
a=w.Lists.FromString((gen/'table.pb').read_bytes())
def unique(seq):
    assert len(seq)==len(set(seq)) and all(0<=k<=65535 for k in seq)
    return set(seq)
protocol=unique(a.protocol)
known=unique([i for span in a.domain for i in range(span.lo,span.hi+1)])
assert all(x.lo<=x.hi<a.operator_start for x in a.domain)
assert not protocol & known and max(protocol)<a.operator_start<=65535
class Framing(Exception):pass
class Profile:
    def __init__(self,d):
        t=getattr(a,d)
        self.wide=unique(t.wide)
        self.reserved=unique(t.reserved)
        self.empty=unique(t.empty)
        self.unsupported=unique(t.unsupported)
        assert self.reserved|self.wide|self.empty|self.unsupported<=known
        assert not (self.reserved|self.unsupported)&(self.wide|self.empty)
    def route(self,k,phase):
        if k in protocol:
            if phase:raise Framing('order')
            return False,'protocol'
        if k>=a.operator_start:return True,'operator'
        if k not in known:return phase,'opaque'
        if k in self.reserved:return True,'reserved'
        if k in self.unsupported:return True,'unsupported'
        return True,'container'
    def scan(self,buf,limit):
        if not 0<=limit<=len(buf):raise Framing('parent')
        i=0
        phase=False
        out=[]
        while i<limit:
            if limit-i<2:raise Framing('key')
            k=int.from_bytes(buf[i:i+2],'big')
            phase,kind=self.route(k,phase)
            n=i+3+(k in self.wide)
            if n>limit:raise Framing('length')
            end=n+int.from_bytes(buf[i+2:n],'big')
            if end>limit:raise Framing('value')
            # Keep evidence for unsupported units. Never infer phase from unknown data.
            disposition={'opaque':'skip','operator':'skip','unsupported':'skip','reserved':'fault'}.get(kind,'raw')
            if k in self.empty and n!=end:disposition='ignore-content'
            out.append((k,kind,i,n,end,disposition))
            i=end
        return out
    def emit(self,units):
        parts=[]
        phase=False
        for k,value in units:
            phase,kind=self.route(k,phase)
            if kind not in ('protocol','container') or (k in self.empty and value):raise Framing('send')
            width=1+(k in self.wide)
            if len(value)>=1<<(8*width):raise Framing('width')
            parts.append(k.to_bytes(2,'big')+len(value).to_bytes(width,'big')+value)
        result=b''.join(parts)
        if len(result)>65534:raise Framing('parent')
        return result
def fails(fn,*args):
    try:fn(*args)
    except Framing as err:return str(err)
    raise AssertionError('expected failure')
B=bytes.fromhex
profiles={d:Profile(d) for d in ('up','down')}
# Independent expectations from TS 24.008 figure 10.5.136 and table 10.5.154.
expected={*range(1,44),48,49,50,*range(53,66),*range(71,75),80,81,82,86,87,88}
assert known==expected and len(known)==69
assert protocol=={0xc021,0xc023,0xc223,0x8021}
for d,t in profiles.items():
    wide={0x41,0x51,0x56}|({0x23,0x24,0x30,0x31,0x32} if d=='down' else set())
    assert t.wide==wide
    counts=Counter()
    tail=B('000100')
    for k in range(65536):
        unit=k.to_bytes(2,'big')+bytes(2 if k in wide else 1)
        end=len(unit)
        rows=t.scan(unit+tail,end+3)
        assert len(rows)==2 and rows[0][4]==end and rows[1][:3]==(1,'container',end)
        counts[rows[0][1]]+=1
        assert fails(t.scan,unit+tail,end-1)=='length'
        assert fails(t.scan,unit+tail,1)=='key'
        if rows[0][1] in ('container','protocol'):assert t.emit([(k,b'')])==unit
        else:assert fails(t.emit,[(k,b'')])=='send'
    assert fails(t.scan,B('000100c02100'),6)=='order'
    assert t.scan(B('7ffe00c02100000100'),9)[1][1]=='protocol'
    assert fails(t.scan,B('0001007ffe00c02100'),9)=='order'
    for k in wide:
        body=t.emit([(k,bytes(256)),(1,b'')])
        assert t.scan(body,len(body))[1][2]==260 and fails(t.scan,body,259)=='value'
    assert fails(t.emit,[(0xc021,bytes(256))])=='width'
    assert fails(t.emit,[(0x41,bytes(65531))])=='parent'
    print('P-DOMAIN',d,counts,'wide',len(wide))
for k in [1,0x23,0x24,0x31,0x32]:
    prefix=k.to_bytes(2,'big')
    t=profiles['up']
    assert t.emit([(k,b'')])==prefix+B('00')
    assert fails(t.emit,[(k,b'x')])=='send'
    r=t.scan(prefix+B('0178000100'),7)
    assert r[0][-1]=='ignore-content' and r[1][2]==4
print('P-EPCO all keys, two directions, 5 asymmetric indicators')
if len(sys.argv)>2:
    root=Path(sys.argv[1])
    csvfile=root/'T/gen/p.csv'
    def read(name):
        return {(s[1],s[2]):s[3] for line in (root/name).read_text().splitlines() if (s:=line.split()) and s[0]=='OBS'}
    before,after=map(read,['policy-p.log','p-bound-p.log'])
    assert before==after and len(after)==89
    for path in ('policy-p.log','p-bound-p.log'):
        tx=Counter(tuple(line.split()[2:4]) for line in (root/path).read_text().splitlines() if line.startswith('P-TX '))
        assert tx=={('absent','derived'):15,('conflict','derived'):15}
        checked=Counter(tuple(line.split()[2:]) for line in (root/path).read_text().splitlines() if line.startswith('P-PREFLIGHT '))
        assert checked=={('absent',):15,('conflict','conflict'):15,('exact',):15,('zero','conflict'):15}
        print('P-PREFLIGHT-CHECK',path,checked)
        print('P-SENDER',path,tx)
    totals=Counter()
    with (gen/'checks.csv').open('w') as out:
        dst=csv.writer(out)
        dst.writerow(['family','case','wire','O','P_backend','P_boundary'])
        for family,case,raw in list(csv.reader(csvfile.open()))[1:]:
            val=after[family,case]
            if family=='remote':
                valid=case.endswith('-0')
                assert (val=='exact') if valid else val.startswith('D-')
                result='exact' if valid else 'reject witness'
            else:
                b=bytes.fromhex(raw)
                d,key,n=case.split('-')
                assert int.from_bytes(b[5:7],'big')==len(b)-7 and b[7]==128
                items=profiles[d].scan(b[8:],len(b)-8)
                assert len(items)==2 and items[0][0]==int(key,16) and items[1][2]==len(b)-11
                assert items[0][4]-items[0][3]==int(n)
                result=items[0][-1]
            totals[family,val=='exact']+=1
            dst.writerow([family,case,raw,before[family,case],val,result])
    print('P-CHECK',totals)
