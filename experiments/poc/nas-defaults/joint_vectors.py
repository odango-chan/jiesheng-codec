"""Small structured messages. Only shape is asserted for external octets."""
from pathlib import Path
import sys,csv
from collections import Counter
from itertools import product
B=bytes.fromhex
def byte(*a): return bytes(a)
def length(v,n=1): return len(v).to_bytes(n,'big')+v
def tlv(tag,v,n=1): return byte(tag)+length(v,n)
def tlve(tag,v): return tlv(tag,v,2)
ra=B('7e00420101')
mod=B('2e0101c9')
accept=B('2e0101c211000901000631310101010106010001010001')
est=B('2e0101c1ffff')
cmd=B('2e0100cb')
rows=[];reserved=[]
def add(family,k,v):
    rows.append([family,str(k),v.hex()])
def reserve(n,owner,key,v):
    c='9.11.'+n
    reserved.append([c,owner,str(key),'IE' if n=='3.53A' else 'message',v.hex()])
    if n=='3.53A': add('upu-wrapper',key,B('7e006806')+length(v,2))
    else: add('res-'+n+'-'+owner,str(key),v)
def suci(fmt=0,scheme=0):
    v=byte((fmt<<4)|1)+B('00f110f0ff')+byte(scheme,0)+B('21436587f9')
    return B('7e005c')+length(v,2)
def remote(i,p,ident=b'a@ex.net',addr=None,ie=118,num=1,delta=0):
    if addr is None:
        addr={1:B('01020304')+(B('00010002') if p&16 else b'')+(B('00030004') if p&8 else b''),2:bytes(8),5:bytes(6)}.get(p&7,b'')
    h=B('00f110') if i in (9,10) else b''
    v=byte(i)+length(ident)+byte(p)+addr+h
    return B('2e0100da')+tlve(ie,byte(num,len(v)+delta)+v)
def odac(v):return ra+tlve(118,length(byte(1,0)+length(v)))
def tai(k):return ra+tlv(84,byte(k<<5)+B('00f110000001'))
def n3(k):return B('7e00440b')+tlv(62,byte(k,1,2,3,4))
def non(k,h):return mod+tlve(124,byte(k)+length(length(b'a')+byte(h)))
def qr(k):return mod+tlve(122,byte(1,0,1,k<<5))
def pdu(k):return est+tlv(41,byte(k)+bytes(8))
for t in range(3,12): reserve('3.4','SuciImsiContent',t,suci(0,t))
reserve('3.9','PartialTrackingAreaIdentityList',3,tai(3))
for t in range(3,256): reserve('3.38','OperatorDefinedAccessCategoryCriteriaComponent',t,odac(byte(t)))
for t in [0,*range(6,16)]: reserve('3.53A','UeParametersUpdateDataSet',t,bytes(19)+byte(t,0,1,0))
for t in range(2,8):
    reserve('3.80','PeipsAssistanceInformationTypeParameter',t,ra+tlv(51,byte(t<<5)))
    reserve('3.111','LpWuspsAssistanceInformationType',t,ra+tlv(100,byte(t<<5)))
for t in [0,*range(5,256)]: reserve('3.93','N3iwfIdentifier',t,n3(t))
for t in [0,4,5,6,7]: reserve('4.10','PduAddress',t,pdu(t))
for t in [0,7]: reserve('4.13','QosRule',t,qr(t))
for t,f in product([0,5,6,7],range(2)): reserve('4.29','RemoteUeId',f'{t}|{f}',remote(t+8*f,1))
for t,u,b in product([3,6,7],range(2),range(2)): reserve('4.29','RemoteUeProtocolAndAddressInformation',f'{t}|{u}|{b}',remote(1,t+16*u+8*b))
reserve('4.30','MulticastMbsSessionInformation',0,mod+tlve(112,byte(4)+bytes(8)))
for t in [0,4,6,7]: reserve('4.41','Non3gppDevice',t,non(t,0))
reserve('4.41','Ipv4v6ConnectionInformation',3,non(3,24))
assert len(reserved)==571
for j,v in enumerate([suci(),tai(0),odac(B('0001020161')),ra+tlv(51,byte(0)),ra+tlv(100,byte(0)),n3(1),pdu(2),qr(2),remote(1,1),mod+tlve(112,byte(6)+bytes(8)),non(3,0)]):add('control',j,v)
for fmt in (0,4,5,6,7):
    for s in (0,1,3):add('suci',f'{fmt}-{s}',suci(fmt,s))
for i,p in product(range(16),range(32)):
    ident={3:B('1b21436587092143'),4:B('1521436587092143f5')}.get(i&7,b'a@ex.net')
    add('remote',f'{i}-{p}',remote(i,p,ident))
for ie in (112,118):
    for num,delta in ((0,0),(1,0),(2,0),(1,-1),(1,1)):
        add('count',f'{ie}-{num}-{delta}',remote(1,25,ie=ie,num=num,delta=delta))
for d,root in [('U',mod),('D',cmd)]:
    for k in (35,36,48,49,50,65,81,86):
        for w in [1,2]:
            for payload in (b'',B('01000140') if k==35 else B('012000')):
                body=byte(128,0,k)+length(payload,w)
                add('epco',f'{d}-{k}-{w}-{len(payload)}',root+tlve(123,body))
for n in (0,1,2,3,4,5,6,7):
    for count in (0,1,2,15):
        for tail in [b'',B('0101')]:
            v=byte(n*32+count)+(byte(1) if n==5 else B('310101'))*count+tail
            add('qos',f'{n}-{count}-{len(tail)}',mod+tlve(122,byte(1)+length(v,2)))
for t in range(256):
    if t not in {1,16,17,33,35,48,64,65,80,81,96,112,128,*range(129,140),145}:
        add('pf-reserved',t,mod+tlve(122,byte(1)+length(byte(33,49,1,t,1,1),2)))
for root,lab in [(mod,'U'),(cmd,'D'),(accept,'A')]:
    add('frame',lab,root)
    for k in [1,7]:
        add('flow',f'{lab}-{k}',root+tlve(121,byte(1,32,65,k,1,80 if k==7 else 9)))
    for op in (0,7):
        add('op',f'{lab}-{op}',root+tlve(122,byte(1,0,1,op<<5)) if lab!='A' else root[:5]+length(byte(1,0,1,op<<5),2)+root[-7:])
    for k,value in [(35,B('010006313101010101')),(36,B('012041010109')),(50,B('000001020304'))]:
        add('content',f'{lab}-{k}',root+tlve(123,byte(128,0,k)+length(value,2 if lab!='U' else 1)))
for fmt in range(4,8):
    for scheme in range(16):
        raw=suci(fmt,scheme)
        assert raw[5]&7==1 and raw[5]&0x88==0
        view=raw[:5]+byte(raw[5]&0x8f)+raw[6:]
        assert view==suci(0,scheme)
        add('normalized',f'{fmt}-{scheme}',view)
        add('original',f'{fmt}-{scheme}',raw)
for label,op in [('no-packet',B('010003300101')),('del',B('01000140')),('zero',B('01000100')),('seven',B('010001e0'))]:
    header=accept[:5]+length(op,2)+accept[-7:]+B('29050101020304')
    add('accept',label,header)
    for k in (1,7):add('accept-flow',label+'-'+str(k),header+tlve(121,byte(1,32,65,k,1,80 if k==7 else 9)))
small=byte(1)+length(b'a@b')+byte(0)
big=byte(1)+length(b'a@ex.net')+byte(0)
for a,b in [(small,big),(big,small),(big,big)]:
    add('list',f'{len(a)}-{len(b)}',B('2e0100da')+tlve(118,byte(2)+length(a)+length(b)))
for d,code in product((103,104),(4,6)):
    for t in range(2):
        v=byte(t)+bytes(16 if t else 18)
        add('transport',f'{d}-{code}-{t}',byte(126,0,d,code)+length(v,2))
base=Path(sys.argv[1])/'G'/'gen'
for name,head,data in [('joint-probes',['family','key','wire'],rows),('reserved',['clause','owner','key','scope','wire'],reserved)]:
    with (base/(name+'.csv')).open('w',newline='') as out:
        w=csv.writer(out,lineterminator='\n')
        w.writerow(head)
        w.writerows(data)
print('VECTORS',len(rows),len(reserved))
