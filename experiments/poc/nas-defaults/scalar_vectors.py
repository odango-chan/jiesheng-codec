"""Finite physical tests. Run after packed.py. Protocol acceptance is out of scope."""
import json,sys,csv
from collections import Counter
from pathlib import Path
from compare import observe
root=Path(sys.argv[1])
def read(k): return json.loads((root/k/'gen/bits.json').read_text())
a,af=read('P')
p,pf=read(sys.argv[2])
assert af==pf and a.keys()==p.keys()
cnt=Counter()

def masks(v):
    at,m,w,rel=v
    result={}
    for i in range(w):
        j=(at-1)*8+8-m+i
        result[j//8]=result.get(j//8,0)|(128>>(j%8))
    return result

def chunks(v):
    at,m,w,rel=v
    d={}
    while w:
        take=min(w,m)
        d[at-1]=((1<<take)-1)<<(m-take)
        w-=take
        m=8
        at+=1
    return d

def wire(v,z):
    _,msb,w,_=v
    skip=8-msb
    n=(skip+w+7)//8
    s=n*8-skip-w
    mask=(1<<w)-1
    binary=bin(z)[2:].zfill(n*8)
    assert int(binary[skip:skip+w],2)==(z>>s)&mask
    cnt['decode']+=1

def put(v,other,val):
    _,msb,w,_=v
    b=8-msb
    n=(b+w+7)//8
    initial=bytearray([other]*n)
    for i in range(w):
        j=i+b
        mask=128>>(j%8)
        initial[j//8]=(initial[j//8]&~mask)|(mask if val&(1<<(w-i-1)) else 0)
    big=int.from_bytes(bytes([other])*n,'big')
    shift=8*n-b-w
    new=(big&~(((1<<w)-1)<<shift))|(val<<shift)
    assert new.to_bytes(n,'big')==initial
    cnt['encode']+=1

def compare(x,y):
    assert x==y
    spent=0
    cuts={0}
    for _,c,_ in x:
        spent+=c
        cuts.update([spent,max(0,spent-1)])
    for w in range(len(x)+1):
        for end in cuts:
            r=observe(x,w,end)
            assert r==observe(y,w,end)
            cnt['grid']+=1
            cnt['out-'+r[1]]+=1
            cnt['reverse']+=int(r!=observe(y,w,end,True))
            if r[1]!='ok': assert not r[-1] and not r[-2]

def events(mask,limit,direction,overflow=False,late=False):
    out=[]
    if direction=='E':
        out.append(('fit',0,'range' if overflow else ''))
        if overflow: return out
    for offset in mask:
        out.append(('bound'+str(offset),0,'end' if offset>=limit else ''))
        if offset>=limit: return out
        out.append((direction+str(offset),1,''))
    out.append(('parent',0,'late' if late else ''))
    return out

def test(v,t):
    l,r=masks(v),chunks(t)
    assert l==r
    width=v[2]
    for k in range(len(l)):
        for b in range(256): wire(t,b<<(k*8))
    for val in {0,1,(1<<width)-1,(1<<width)//2}:
        for seed in (0,85,170,255): put(v,seed,val)
    if v[1]!=8: cnt['wrong-msb']+=int(l!=chunks([t[0],8,*t[2:]]))
    for op in 'DE':
        # Boundary failure before each newly touched octet, successful end, late parent fault.
        for limit in [*l,max(l)+1]:
            compare(events(l,limit,op),events(r,limit,op))
            cnt[op]+=1
        compare(events(l,max(l)+1,op,late=True),events(r,max(r)+1,op,late=True))
        cnt[op]+=1
    compare(events(l,0,'E',True),events(r,0,'E',True))
    cnt['E']+=1

for key,v in a.items():
    test(v,p[key])
for (owner,i,o,m,w,val),(_,_,j,n,z,con) in zip(af,pf):
    assert val==con
    test([o,m,w,False],[j,n,z,False])
    mask=next(iter(masks([o,m,w,False]).values()))
    for b in range(256):
        assert ((b>>(m-w))&((1<<w)-1)==val)==((b&mask)==con<<(n-z))
        cnt['fixed-byte']+=1

def dynamic(k):
    from google.protobuf import descriptor_pb2
    sys.path.insert(0,str((root/'R/gen').resolve()))
    from nascodec.v1.nas_options_pb2 import NasFieldMetadata
    meta=json.loads((root/k/'gen/norm.json').read_text())
    fields={}
    for key,h in meta.items():
        x=NasFieldMetadata.FromString(bytes.fromhex(h))
        if x.HasField('bit_width') and not x.HasField('bit_octet'):
            assert not x.HasField('bit_msb')
            fields[key]=x.bit_width
    return fields
u,v=dynamic('R'),dynamic(sys.argv[2])
assert len(u)==13 and u==v
for key in u:
    for start in (1,2,17): test([start,8,u[key],True],[start,8,v[key],True])

# Pairwise composition only where the carrier and the distinct masks are known.
def group(pos,fixed):
    g={}
    for key,z in pos.items():
        if not z[3]: g.setdefault(key.rsplit('.',1)[0],[]).append(z)
    for owner,i,o,m,w,val in fixed: g.setdefault(owner,[]).append([o,m,w,False])
    return g
ga,gp=group(a,af),group(p,pf)
for owner,items in ga.items():
    for i,item in enumerate(items):
        for j in range(i):
            l,r=masks(item),masks(items[j])
            common=l.keys()&r.keys()
            if not common or any(l[k]&r[k] for k in common): continue
            cnt['pairs']+=1
            x,y=chunks(gp[owner][i]),chunks(gp[owner][j])
            for k in common:
                for octet in range(256):
                    ref=(octet&~l[k])|l[k]
                    ref=ref&~r[k]
                    alt=(octet&~(x[k]|y[k]))|x[k]
                    assert ref==alt
                    cnt['pair-bytes']+=1
                for op in 'DE':
                    # Two masked operations, one carrier, then a parent failure.
                    path=[(op,1,''),('second',0,''),('parent',0,'late')]
                    new=[(op,1,''),('second',int(k not in x or k not in y),''),('parent',0,'late')]
                    compare(path,new)
                    cnt['double-charge']+=int(observe(path,3,1)!=observe([(op,1,''),('second',1,''),('parent',0,'late')],3,1))
assert cnt['reverse']>0 and cnt['wrong-msb']>0 and cnt['double-charge']>0
print('BITS',dict(cnt))
