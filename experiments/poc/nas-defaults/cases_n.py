"""N. Local object sets and independent region tests. No runtime implementation."""
from pathlib import Path
from collections import Counter
import csv,sys
out=Path(sys.argv[1])/'M/gen'
B=bytes.fromhex
def lv(x,n=1):return len(x).to_bytes(n,'big')+x
rows=[['family','case','wire','hypothesis']]
def add(direction,case,data,want):
    head={'U':'2e0101c970','D':'2e0100cb71'}[direction]
    rows.append(['tmgi',direction+'-'+case,head+lv(data,2).hex(),want])
def parse(data,d):
    results=[]
    while data:
        h=1 if d=='U' else 2
        if len(data)<=h:raise ValueError('header')
        count=data[h]
        if count not in (3,6):raise ValueError('extent')
        flags=data[1] if d=='D' else 0
        width=(16 if flags&16 else 4) if flags&1 else 0
        end=h+1+count+2*width
        if end>len(data):raise ValueError('parent')
        results.append((count,width))
        data=data[end:]
    return results
for d in 'UD':
    head=B('05' if d=='U' else '0200')
    for n in range(256):
        v=head+bytes([n])+B('01020321f35400')[:n]
        try:x=parse(v,d)
        except ValueError:assert n not in (3,6)
        else:assert x==[(n,0)] and n in (3,6)
        add(d,str(n),v,'valid' if n in (3,6) else 'invalid')
    for n in (3,6):
        v=head+lv(B('01020321f354')[:n])
        z=head+lv(B('010203'))
        assert parse(v+z,d)==[(n,0),(3,0)]
        add(d,str(n)+'-pair',v+z,'valid')
        if d=='D':
            for flag,width in ((1,4),(16,0),(17,16)):
                addr=(B('01020304e1010203') if width==4 else B('2001')+bytes(14)+B('ff02')+bytes(14) if width else b'')
                w=bytes([2,flag])+v[2:]+addr
                assert parse(w+z,d)==[(n,width),(3,0)]
                add(d,str(n)+'-'+str(flag),w+z,'valid')
                if width:
                    try:parse(w[:-1],d)
                    except ValueError:pass
                    else:raise AssertionError('overread')
                    add(d,str(n)+'-'+str(flag)+'-cut',w[:-1],'invalid')
with (out/'tmgi.csv').open('w') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
print('N-TMGI',len(rows)-1,Counter(x[-1] for x in rows[1:]))
# 24.008 10.5.6.3.1 figure and table. Width does not imply membership.
ep=list(csv.DictReader(Path(__file__).with_name('epco_n.csv').open()))
assert len(ep)==len({r['key'] for r in ep})==69
known={int(r['key'],16):r for r in ep}
proto={0xc021,0xc023,0xc223,0x8021}
assert not proto & set(known)
def units(buf,dir):
    container=False;out=[]
    while buf:
        if len(buf)<2:raise ValueError('key')
        k=int.from_bytes(buf[:2],'big')
        if k in known or k>=0xff00:container=True
        elif k in proto and container:raise ValueError('phase')
        width=int(known[k][dir+'_octets']) if k in known else 1
        if len(buf)<2+width:raise ValueError('length')
        end=2+width+int.from_bytes(buf[2:2+width],'big')
        if len(buf)<end:raise ValueError('value')
        # For unspecified open keys only the independently bounded skip is known.
        route=known[k][dir] if k in known else 'operator' if k>=0xff00 else 'protocol' if k in proto else 'unknown'
        out.append((route,end))
        buf=buf[end:]
    return out
for dir,wide in [('up',{0x41,0x51,0x56}),('down',{0x23,0x24,0x30,0x31,0x32,0x41,0x51,0x56})]:
    assert {k for k,r in known.items() if r[dir+'_octets']=='2'}==wide
    hist=Counter()
    for k in range(65536):
        v=k.to_bytes(2,'big')+lv(b'',1+(k in wide))
        label,size=units(v,dir)[0];hist[label]+=1
        assert size==len(v)
        if k not in proto:
            assert units(B('c02100')+v+B('000100'),dir)[-1]==('assigned',3)
        try:units(v[:-1],dir)
        except ValueError:pass
        else:raise AssertionError(k)
    print('N-EPCO',dir,hist,'wide',len(wide))
    try:units(B('000100c02100'),dir)
    except ValueError:pass
    else:raise AssertionError('order')
# Scope of the QoS count. The non-3GPP caller supplies no count.
def domain(op,n):return n==0 if op in (2,6) else 0<=n<=15 if op in (1,4) else 1<=n<=15 if op in (3,5) else False
assert [sum(domain(op,n) for n in range(16)) for op in range(8)]==[0,16,1,15,16,15,1,0]
print('N-COUNT',64,128)

# Independent 9.11.3.96 partial receiver. The next IE must survive.
def ladn(raw):
    end=3+int.from_bytes(raw[1:3],'big')
    if end>len(raw):raise ValueError('parent')
    cursor=3;count=0
    while cursor<end and count<8:
        for lo,hi in [(1,100),(1,8),(7,112)]:
            if cursor+1>end:raise ValueError('header')
            k=raw[cursor];cursor+=1
            if not lo<=k<=hi or k>end-cursor:raise ValueError('child')
            cursor+=k
        count+=1
    return [str(count),str(end-cursor),raw[end:].hex()]
vectors=list(csv.reader(Path(__file__).with_name('ladn_n.csv').open()))[1:]
for _,case,w,*expected in vectors:
    try:actual=ladn(B(w))
    except ValueError as e:actual=['reject',str(e),'uncommitted']
    assert actual==expected,(case,actual,expected)
print('N-LADN',len(vectors))
