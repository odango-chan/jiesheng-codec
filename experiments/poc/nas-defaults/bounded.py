"""Independent bounded wire models for L. No legacy anchors or segment tables."""
import csv,sys,itertools
from pathlib import Path
out=Path(sys.argv[1])/'L/gen'
B=bytes.fromhex
def lv(x,n=1):return len(x).to_bytes(n,'big')+x
def L(x):return lv(x,2)
class Region:
    def __init__(self,b):self.b=b;self.p=0
    def __len__(self):return len(self.b)-self.p
    def take(self,n):
        if n>len(self):raise ValueError('boundary')
        self.p+=n
        return self.b[self.p-n:self.p]
    def num(self,n=1):return int.from_bytes(self.take(n),'big')
    def child(self,n=2):return Region(self.take(self.num(n)))
    def rest(self):return self.take(len(self))
    def end(self):
        if self:raise ValueError('residue')
def check(ok,msg):
    if not ok:raise ValueError(msg)
def expect(fun,x,want):
    try:got=fun(Region(x))
    except ValueError as e:got=str(e)
    assert got==want,(fun.__name__,x.hex(),want,got)
def pdu(r):
    h=r.num();k=h&7
    check(k in (1,2,3),'reserved')
    v=r.take({1:4,2:8,3:12}[k])
    s=r.take(16) if h&8 else b''
    r.end()
    return bytes([h])+v+s
def dataset(r):
    ident=r.num(2);opaque=r.take(16)
    k=r.num()&31;check(k<=16,'size')
    a=r.take(k);e=r.take(r.num()&15);n=r.take(r.num()&15)
    t=r.take(5);d=r.num(2);tai=r.child(1).rest()
    return ident.to_bytes(2,'big')+opaque+lv(a)+lv(e)+lv(n)+t+d.to_bytes(2,'big')+lv(tai)
def unit(k,e,n,t):
    return B('0001')+bytes(range(16))+lv(bytes(range(k)))+lv(B('80')*e)+lv(B('80')*n)+B('62101000000001')+lv(t)
def rtp(r):
    a=r.child();q=a.num()
    if not a:return 'delete'
    h=a.num()
    if (h&15) not in (1,2):a.rest();return 'skip-description'
    if h&16:a.take(2)
    if not h&32:return 'no-list'
    body=a.child()
    if not body:return 'size'
    fmt=body.num();count=body.num();values=body.take(count)
    check(count>0,'count')
    if body:return 'size'
    if fmt not in (1,2):return 'skip-format'
    return 'types-'+bytes(x for x in values if x<128).hex()
def nssrg(r):
    seen={}
    while r:
        a=r.child(1);key=a.child(1).rest()
        check(key and a,'size')
        v=seen.setdefault(key,bytearray())
        v.extend(a.take(min(len(a),16-len(v))))
        a.rest()
    return '|'.join(v.hex() for v in seen.values())
def cag(r):
    a=r.child();a.take(3);h=a.num()
    check(h&4 or not h&8,'flags')
    ids=a.child() if h&4 else a
    if h&4:check(len(ids)%4==0,'stride')
    m=len(ids)//4;ids.take(4*m)
    seen=[];ext=0
    if h&8:
        items=a.child()
        check(items,'size')
        while items:
            x=items.child();v=x.num(4);f=x.num()
            if f&126:x.rest();continue
            if f&1:
                n=x.num();check(n,'count');x.take(16*n)
            ext+=len(x.rest());seen.append(str(v))
    return f'{m}/{".".join(seen)}/{ext}/{len(a.rest())}'
rows=[['family','case','value_hex','result','following_checked']]
def probe(fun,label,wire,want,after=b''):
    def test(r):
        try:return fun(r)
        finally:assert r.rest()==after,(label,after)
    expect(test,wire+after,want)
    rows.append([fun.__name__,label,wire.hex(),want,after.hex()])
sibling=L(B('02'))
for name,val,res in [('delete','01','delete'),('absent','0101','no-list'),('skip','0123ff','skip-description'),('noext','01210003010160','types-60'),('both','0132010100040202007f','types-007f'),('spare','01210003030160','skip-format'),('filter','012100060104007f80ff','types-007f'),('zero','01210000','size'),('two','01210006010160020161','size'),('count0','012100020100','count'),('over','01210003010260','boundary'),('short','012100030101','boundary')]:
    probe(rtp,name,L(B(val)),res,sibling)
for k in (0,1,15,16,17,253):
    v=bytes(range(k))
    probe(nssrg,str(k),lv(B('0101')+v)+lv(B('01027f')),v[:16].hex()+'|7f') if k else probe(nssrg,'0',lv(B('0101')),'size')
probe(nssrg,'same',lv(B('0101')+bytes(15))+lv(B('0101feff'))+lv(B('0102ab')),'00'*15+'fe|ab')
def item(v,h,tail=b''):return L(v.to_bytes(4,'big')+bytes([h])+tail)
one=B('00000001');two=item(2,0)
for name,h,body,want in [('none',0,b'','0//0/0'),('implicit',0,one*2,'2//0/0'),('implicit-extra',0,one+b'z','1//0/1'),('explicit',4,L(one)+one,'1//0/4'),('bad',8,one,'flags'),('odd',4,L(b'z'),'stride'),('long',4,B('0005')+one,'boundary'),('only-more',12,L(b'')+L(two),'0/2/0/0'),('empty-more',12,L(one)+L(b''),'size'),('svii',12,L(one)+L(item(1,3)+two),'1/2/0/0'),('extra',12,L(one)+L(item(1,0,b'zz')+two)+b'z','1/1.2/2/1'),('count0',12,L(one)+L(item(1,1,b'\x00')),'count'),('period',12,L(one)+L(item(1,1,b'\x01'+bytes(16))),'1/1/0/0'),('over',12,L(one)+L(item(1,1,b'\x02'+bytes(16))+two),'boundary')]:
    probe(cag,name,L(B('00f110')+bytes([h])+body),want,L(B('00f12000')))
with (out/'quota.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
for row in rows:print('L-QUOTA',','.join(row))
cnt=bad=0
for k,h,n in itertools.product(range(8),(0,8),range(30)):
    wire=bytes([h+k])+bytes(range(n))
    target='reserved' if k not in (1,2,3) else 'boundary' if n<4*k+2*h else 'residue' if n>4*k+2*h else wire
    expect(pdu,wire,target);cnt+=1;bad+=target!=wire
print('L-PDU',cnt,bad)
tail=B('0002')+unit(1,1,0,b'')[2:];tests=cuts=0
for k,e,n,t in itertools.product(range(17),range(16),range(16),(b'',B('0000f110000001'))):
    wire=unit(k,e,n,t)
    assert len(wire)==29+k+e+n+len(t)
    r=Region(wire+tail);assert dataset(r)==wire and dataset(r)==tail and not r
    tests+=1
    for i in range(len(wire)):
        expect(dataset,wire[:i],'boundary');cuts+=1
expect(dataset,unit(17,1,1,b''),'size')
print('L-SETS',tests,cuts)

with (out/'extra.csv').open('w',newline='') as fp:
    w=csv.writer(fp);w.writerow(['family','case','wire','scope'])
    for k,e,n in [(1,1,0),(0,1,1),(2,0,1),(16,1,1)]:
        for t in [b'',B('0000f110000001')]:
            for j in (0,1):
                w.writerow(['set',f'{k}-{e}-{n}-{len(t)}-{j}',(B('7e0042010174')+L(unit(k,e,n,t)+tail*j)).hex(),'structure'])
