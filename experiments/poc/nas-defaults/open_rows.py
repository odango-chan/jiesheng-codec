"""Independent receive models and isolated v8 wire probes for residual rows."""
from collections import Counter
from pathlib import Path
import csv,sys
root=Path(sys.argv[1])
out=root/'H/gen'
B=bytes.fromhex
def byte(*xs):return bytes(xs)
def number(i,w=2):return i.to_bytes(w,'big')
def unit(k,b,w=2,keysize=1):return number(k,keysize)+number(len(b),w)+b
ra=B('7e00420101');mo=B('2e0101c9');mt=B('2e0100cb')
rows=[]
def add(group,k,b):rows.append([group,str(k),b.hex()])
# TS 24.008 10.5.6.3.1, table 10.5.154. Independently declared directional rows.
codes={"U":{"ids":[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,48,49,50,53,54,55,56,57,58,59,60,61,62,63,64,65,71,72,73,74,80,81,82,86,87,88],"reserved":[6,27,28,29,30,31,37,38,40,41,42,43,53,55,56,59,60,61,62,63,64,72,73]},"D":{"ids":[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,48,49,50,53,54,55,56,57,58,59,60,61,62,63,64,65,71,72,73,74,80,81,82,86,87,88],"reserved":[6,10,11,18,26,34,57,71,80,82,88]}}
def epclass(d,k):
    if k>=0xff00:return 'operator'
    if k not in codes[d]['ids']: return 'protocol' if k in {0xc021,0xc023,0xc223,0x8021} else 'unlisted'
    if k in codes[d]['reserved']:return 'reserved'
    if k==4 and d=='U':return 'not-supported'
    if k in (35,36):return 'indicator' if d=='U' else 'value'
    return 'AA' if k==65 else 'assigned-other'
def width(f,k):
    if f=='T6':return 2
    if f=='AA':return 0 if k>=128 else 2 if k>=112 else 1
    if f in ('QFD','N3QAI'):return 1
    if f in ('U','D'):return 2 if k in {65,81,86} or f=='D' and k in {35,36,48,49,50} else 1
    raise ValueError('no independent component extent')
def framed(f,v,cap):
    n=2 if f in ('U','D') else 1
    if cap>len(v) or cap<n:raise EOFError
    k=int.from_bytes(v[:n],'big')
    w=width(f,k)
    if cap-n<w:raise EOFError
    size=int.from_bytes(v[n:n+w],'big')
    if size>cap-n-w:raise EOFError
    return k,n+w+size
def bounds(f,k,v):
    # Sibling is physically available, but outside the supplied end on every cut.
    after=b'\x03\x00\x00' if f=='T6' else b'\xa1' if f=='AA' else B('00410001a1') if f in ('U','D') else B('010109')
    buf=v+after
    assert framed(f,buf,len(buf))==(k,len(v))
    assert framed(f,after,len(after))[1]==len(after)
    stats['pairs']+=1
    for end in range(len(v)):
        try:framed(f,buf,end)
        except EOFError:stats['cuts']+=1
        else:raise AssertionError((f,k,end))
stats=Counter()
for d,head in [('U',mo),('D',mt)]:
    counts=Counter()
    add('ep-ctrl-'+d,'A1',head+unit(123,B('8000410001a1')))
    add('ep-ctrl-'+d,'A0',head+unit(123,B('8000410001a0')))
    for k in range(65536):
        counts[epclass(d,k)]+=1
        part=unit(k,b'x',width(d,k),2)
        bounds(d,k,part)
        # Force additional-parameter context with a known first container.
        if k in codes[d]['ids'] or k in (0x8021,0xc021,0xc023,0xc223,0xff00,0xffff,0x1234):
            add('ep-'+d,k,head+unit(123,b'\x80'+B('00410001a1')+part+B('00410001a1')))
    print('H-EPCO',d,counts)
with (root/'G/gen/choices.csv').open() as fp:choices=list(csv.DictReader(fp))
residual={r['choice']:int(r['hits']) for r in choices if r['predicate']=='otherwise'}
print('H-RESIDUAL',residual)
assert len(residual)==5 and sum(residual.values())==66503
pf={1,16,17,33,35,48,64,65,80,81,96,112,128,*range(129,140),145}
assert pf=={int(r['discriminator']) for r in choices if r['choice'].startswith('PacketFilterComponent.') and r['discriminator']}
for k in range(256):
    if k not in pf:
        try:width('PF',k)
        except ValueError:stats['no_component_end']+=1
        else:raise AssertionError
        # One reserved identifier followed by what could look like a known port.
        v=byte(33,49,4,k,64,0,1,1,1)
        add('pf-next',k,mo+unit(122,unit(1,v)))
    if k not in (1,2,3,4):
        action='required' if k&254==126 else 'ignored'
        stats['T6-'+action]+=1
        v=unit(k,b'x')
        bounds('T6',k,v)
        add('t6-'+action,k,ra+unit(125,v+unit(3,b'')))
    if k not in range(1,8):
        v=unit(k,b'x',1)
        bounds('QFD',k,v)
        add('qfd',k,mo+unit(121,B('012042')+v+B('010109')))
    if k not in range(1,16):
        v=unit(k,b'x',1)
        bounds('N3QAI',k,v)
        add('n3qai',k,mt+unit(112,B('010102')+v+B('010109')))
    if k in (16,32,48,64,80,112) or k>>4==10:continue
    w=width('AA',k)
    stats['AA-width-'+str(w)]+=1
    v=unit(k,b'x',w) if w else byte(k)
    bounds('AA',k,v)
    add('aa-'+str(w),k,mo+unit(114,v+B('a1')))
for b in [B('030000'),B('040000'),B('030000040000'),B('030000030000'),B('040000030000'),B('80000201'),B('7e0000'),B('7f0000'),B('010000040000')]:
    add('t6-control',b.hex(),ra+unit(125,b))
for k in range(160,176):add('aa-inline',k,mo+unit(114,byte(k)))
assert stats['no_component_end']==231 and stats['T6-required']==2 and stats['T6-ignored']==250
print('H-BOUNDS',stats)
with (out/'open.csv').open('w',newline='') as fp:
    w=csv.writer(fp);w.writerow(['group','key','wire']);w.writerows(rows)
# Fixtures for RX disposition vs TX rejection. A second, valid IE checks locality.
with (root/'disposition.csv').open() as fp: cases=[r for r in csv.DictReader(fp) if r['outcome']=='exact']
assert len(cases)==15
with (out/'policy.csv').open('w',newline='') as fp:
    w=csv.writer(fp);w.writerow(['owner','key','wire','input_with_sibling','expected','field'])
    for r in cases:
        v=B(r['probe_wire']);name=r['owner']
        if name=='QosRule':field='requested_qos_rules';sibling=unit(121,B('012041010109'))
        elif name=='Ipv4v6ConnectionInformation':field='non_3gpp_device_information';sibling=unit(121,B('012041010109'))
        else:field='remote_ue_context_connected';sibling=unit(112,B('010b0108614065782e6e657400'))
        combined=v[:4]+sibling+v[4:] if name=='Ipv4v6ConnectionInformation' else v+sibling
        w.writerow([name,r['key'],v.hex(),combined.hex(),(v[:4]+sibling).hex(),field])

# Exercise the policies with neighbouring defined keys and other outer roles.
controls=[('op-delete',mo+unit(122,B('01000140'))),('op-keep',mo+unit(122,B('010001c0')))]
controls.append(('op-keep-tail',mo+unit(122,B('010003c00101'))))
for code,addr in [(0,b''),(4,b''),(1,bytes(4)),(2,bytes(8)),(5,bytes(6))]:
    payload=B('0108614065782e6e6574')+byte(code)+addr
    controls.append(('remote-'+str(code),B('2e0100da')+unit(118,byte(1,len(payload))+payload)))
for v,tail in [(0,b''),(1,bytes(16)),(2,bytes(17))]:
    controls.append(('ip-'+str(v),mo+unit(124,byte(3,3+len(tail),1,97,v<<3)+tail)))
with (out/'neighbours.csv').open('w',newline='') as fp:
    w=csv.writer(fp);w.writerow(['key','wire'])
    for name,v in controls:w.writerow([name,v.hex()])

# Per received raw octet, normalized logical key 0x0A is a high nibble only.
# TS 24.501 9.11.2.17: the low bit is SLAPI, bits 2..4 spare.
aa=Counter()
for v in range(256):
    if v>>4==10:aa['defined-bit' if v&1 else 'reserved-bit']+=1
    elif v in {16,32,48,64,80,112}:aa['other-known']+=1
    else:aa['unlisted']+=1
assert aa=={'defined-bit':8,'reserved-bit':8,'unlisted':234,'other-known':6}
print('H-AA',aa)
# Exercise a bounded receiver after the type 6 namespace has been established.
def embedded(buf):
    staged=[];seen=set();last=0
    while buf:
        k,n=framed('T6',buf,len(buf))
        if k&254==126:return 'required',[]
        if k in {1,2,3,4} and k not in seen and k>=last:
            last=k;seen.add(k)
            lo,hi={1:(15,1787),2:(17,38611),3:(3,808),4:(3,808)}[k]
            if lo<=n<=hi:staged.append((k,buf[3:n]))
        buf=buf[n:]
    return 'ok',staged
ctrl=unit(3,b'')
for k in range(256):
    if k in (1,2,3,4):continue
    assert embedded(unit(k,b'x')+ctrl)==(('required',[]) if k in {126,127} else ('ok',[(3,b'')]))
assert embedded(ctrl+ctrl)==embedded(ctrl)
assert embedded(unit(4,b'')+ctrl)==embedded(unit(4,b''))
assert embedded(unit(1,b'')+ctrl)==embedded(ctrl)
try:embedded(ctrl+B('ff000201'))
except EOFError:pass
else:raise AssertionError
print('H-T6 projected=252 controls=4')
