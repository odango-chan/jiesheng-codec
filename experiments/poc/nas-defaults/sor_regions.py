"""Local rule framing model, independent of Go and of the PB condition walker."""
from collections import Counter
from pathlib import Path
import sys
root=Path(sys.argv[1]).resolve()/'G'/'gen'
sys.path.insert(0,str(root))
from nas_5gmm_ies_pb2 import SorCmciRule as Rule
units={4,5,6,7,8,255}
def send(m):
    t=m.criterion_type
    member=m.WhichOneof('criterion_value')
    if t in units and member is None: v=b''
    elif t==1 and member=='dnn':
        d=m.dnn.dnn_value
        v=bytes([len(d)])+d
    elif t==2 and member=='snssai_sst':
        v=bytes([m.snssai_sst])
    elif t==3 and member=='snssai_sst_and_sd':
        x=m.snssai_sst_and_sd
        v=bytes([x.sst])+x.sd.to_bytes(3,'big')
    else: raise ValueError
    return (2+len(v)).to_bytes(2,'big')+bytes([m.tsor_cm_timer_value,t])+v
def recv(b):
    staged=[];raw=ignored=tail=i=0
    while i<len(b):
        if len(b)-i<2: raise EOFError
        n=int.from_bytes(b[i:i+2],'big')
        if n<2 or n>len(b)-i-2: raise EOFError
        end=i+2+n
        timer,t=b[i+2:i+4]
        v=b[i+4:end]
        raw+=1;i=end
        if t==0 or 9<=t<=254:
            ignored+=1
            continue
        k=0
        if t==1:
            if not v: raise EOFError
            k=1+v[0]
        elif t==2: k=1
        elif t==3: k=4
        if len(v)<k: raise EOFError
        staged.append((timer,t,v[:k]))
        tail+=len(v)-k
    return raw,staged,ignored,tail
def wire(t,v=b''):
    return (len(v)+2).to_bytes(2,'big')+bytes([1,t])+v
stats=Counter()
sentinel=bytes.fromhex('00020104')
for t in range(256):
    for idx in range(4):
        m=Rule(criterion_type=t,tsor_cm_timer_value=1)
        if idx==1: m.dnn.dnn_value=b'\x01a'
        if idx==2: m.snssai_sst=0
        if idx==3:
            m.snssai_sst_and_sd.sst=1
            m.snssai_sst_and_sd.sd=0x20304
        m=Rule.FromString(m.SerializeToString())
        try: out=send(m)
        except ValueError:
            assert not (t in units and idx==0 or t in (1,2,3) and idx==t)
            stats['reject']+=1
        else:
            assert t in units and idx==0 or t in (1,2,3) and idx==t
            assert out==wire(t,[b'',b'\x02\x01a',b'\0',bytes.fromhex('01020304')][idx])
            stats['send']+=1
    v={1:b'\x02\x01a',2:b'\0',3:bytes.fromhex('01020304')}.get(t,b'')
    for rest in (b'',b'\xa5',b'\xff\x00'):
        b=wire(t,v+rest)
        ignored=int(t not in units and t not in (1,2,3))
        want=[] if ignored else [(1,t,v)]
        assert recv(b+sentinel)==(2,want+[(1,4,b'')],ignored,0 if ignored else len(rest))
        stats['siblings']+=1
        for cut in range(1,len(b)):
            try: recv(sentinel+b[:cut])
            except EOFError: stats['truncated']+=1
            else: raise AssertionError()
    for cut in range(len(v)):
        try: recv(wire(t,v[:cut])+sentinel)
        except EOFError: stats['short-before-next']+=1
        else: raise AssertionError()
assert recv(b'')==(0,[],0,0)
assert recv(wire(9))==(1,[],1,0)
assert recv(sentinel)==(1,[(1,4,b'')],0,0)
print('REGIONS',stats)
