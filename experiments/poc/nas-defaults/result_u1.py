"""Expand the compiled U1 length view against the same S test harness."""
from collections import Counter
import csv
import os
from pathlib import Path
import subprocess
import sys

sys.path.insert(0,str(Path('../typed-u1/gen').resolve()))
from google.protobuf import descriptor_pb2 as dp
from nascodec.v1 import nas_options_pb2 as n
def load(path):
    ds=dp.FileDescriptorSet.FromString(Path(path).read_bytes())
    return ds,{m.name:m for f in ds.file if f.package=='ca.protocol.nas.v1' for m in f.message_type}

def table(path):
    with open(path) as fh:
        return list(csv.DictReader(fh))

def lookup(m,name):
    return next(f for f in m.field if f.name==name)

def slot(f):
    return next(f.options.Extensions[k] for k in (c.M,c.C,c.O) if f.options.HasExtension(k))

ds,active=load('../s-t-seven.pb')
assert ds.IsInitialized()
# Register typed extensions only after decoding the unrelated expanded dialect.
import nas_compact_pb2 as c
import nas_scalar_pb2 as scalar, nas_links_pb2, wire_p_pb2

_,native=load('../typed-u1/gen/all.pb')
_,restored=load('../typed-s/gen/restored.pb')
sites=table('../s-sites.csv')
assert len(sites)==427
w=wire_p_pb2
def width(name, key=None):
    msg=active[name]
    fields=[lookup(msg,key)] if key else msg.field
    bits=sum(f.options.Extensions[n.nas].bit_width for f in fields)
    assert bits>0 and bits%8==0
    return bits//8

sst=width('Snssai','sst')
sd=width('Snssai','sd')
max_item=1+native['Snssai'].options.Extensions[n.nas_ie].value_max_octets
digits=lookup(active['ImeiOrImeisvIdentity'],'identity_digits').options.Extensions[n.nas]
domains={
    'GUTI':{1+width('FiveGsGutiIdentity')},
    'STMSI':{1+width('FiveGsSTmsiIdentity')},
    'IMEISV':{1+digits.value_max},
    'HOME':{sst,sst+sd},
    'IID':{1+width('PduAddressIpv6Information','interface_identifier')},
    'ACK':{1+width('SorAcknowledgementData','sor_mac_iue')},
    'RESTRICTION':{2,3},
    'PEI':{1+lookup(active[k],f).options.Extensions[n.nas].value_max
           for k,f in [('MacAddressIdentity','mac_address'),('Eui64Identity','eui64')]},
    'EAP_REQ':range(4+1,1501),
}
# Optional mapped components. Generate all non-empty ordered sums up to SIZE.
items={1+k for k in (sst,2*sst,sst+sd,2*sst+sd,2*(sst+sd))}
step={0}
sums=set()
for _ in range(8):
    step={x+y for x in step for y in items}
    sums |= step
domains['REQUESTED']=domains['ALLOWED']=sums
assert max(sums)==8*max_item
# The expanded reference can only carry intervals. Check the exact branch
# guards independently, including equal-length counterexamples.
arms={'GUTI':{2:11},'STMSI':{4:7},'IMEISV':{5:9},'PEI':{6:7,7:9}}
def valid(role,selector,length):
    if role in arms:return arms[role].get(selector)==length
    if role=='HOME':return not selector and length in (1,4)
    if role=='ACK':return selector==1 and length==17
    if role=='IID':return selector==2 and length==9
    if role=='RESTRICTION':return selector==1 and length in (2,3)
    if role=='EAP_REQ':return selector==1 and 5<=length<=1500
    raise AssertionError(role)
checks=0
for role,allowed in domains.items():
    if role in ('REQUESTED','ALLOWED'):continue
    domain=set()
    for selector in range(8):
        for length in range(max(allowed)+2):
            if valid(role,selector,length):domain.add(length)
            checks+=1
    assert domain==set(allowed)
assert not valid('PEI',5,9) and not valid('PEI',6,9) and not valid('PEI',7,8)
assert not valid('HOME',1,2) and not valid('ACK',0,17)
print('U1-guards',checks)
changes=[]
rows=[]
for r in sites:
    owner,key,ty=r['owner'],r['field'],r['type']
    t=native[ty].options.Extensions[n.nas_ie]
    f=lookup(native[owner],key)
    a=slot(f)
    b=lookup(active[owner],key).options.Extensions[n.nas]
    role=w.Use.Name(f.options.Extensions[w.use]) if f.options.HasExtension(w.use) else ''
    pair=[]
    for side,func in [('min',min),('max',max)]:
        attr=side+'_octets'
        name='value_'+attr
        source=t if t.HasField(name) else restored[ty].options.Extensions[n.nas_ie]
        value=getattr(a,attr) if a.HasField(attr) else getattr(source,name)
        if role:
            assert not a.HasField(attr)
            value=func(domains[role])
        pair.append(value)
        if getattr(b,name)!=value:
            changes.append((owner,key,side,getattr(b,name),value))
            setattr(b,name,value)
    rows.append((owner,key,role,*pair))
print('U1-roles',Counter(r[2] for r in rows),changes)
assert changes==[('SecurityModeComplete','non_imeisv_pei','min',4,7),
                 ('SecurityModeComplete','non_imeisv_pei','max',65535,9)]
with open('../u1-sites.csv','w') as fh:
    out=csv.writer(fh)
    out.writerow(['owner','field','use','min','max'])
    out.writerows(rows)
ledger=table('../../docs/validation/nas/t-u1-endpoints.csv')
previous=table('../../docs/validation/nas/s-t-endpoints.csv')
actual={(owner+'.'+key):role or 'EXPLICIT' for owner,key,role,*_ in rows}
assert len(ledger)==28 and all(actual[r['path']]==r['role'] for r in ledger)
assert {(r['path'],r['side'],r['T']) for r in ledger}=={
    (r['path'],r['side'],r['S_site']) for r in previous if r['decision'] not in ('inherit','widen')}
# Reconstruct the nonempty wire guard before reception policies are applied.
rep=lookup(active['SorCmci'],'rules').options.Extensions[n.nas].DESCRIPTOR.fields_by_name['repetition'].enum_type.values_by_name
required=rep['NAS_IE_REPETITION_REPEATED_REQUIRED'].number
optional=rep['NAS_IE_REPETITION_REPEATED_OPTIONAL'].number
inferred=[]
for j in table('../s-t-lists.csv'):
    owner,key=j['field'].split('.')
    m=native[owner]
    item=lookup(m,key)
    if not (j['SIZE']=='True' and not item.options.HasExtension(scalar.SIZE)):continue
    if owner in ('AlternativeNssai','SorCmci'):continue
    assert len(m.field)==1 and j['termination'] in ('CONTAINER_END','DIRECT_END')
    assert m.options.Extensions[n.nas_ie].value_min_octets>0
    assert lookup(active[owner],key).options.Extensions[n.nas].repetition==required
    inferred.append(int(j['id']))
print('U1-inferred',inferred)
assert len(inferred)==11
pb='../u1-projected.pb'
Path(pb).write_bytes(ds.SerializeToString())
def compare(cmd,label):
    with open('../u1-'+label+'.log','w') as output:
        subprocess.run([*cmd,*sys.argv[1:]],env=dict(os.environ,ACTIVE_Q='1',DELTA='compare'),stdout=output,check=True)
    old,new=[Counter(Path('../'+s+'.log').read_text().splitlines()) for s in ('s-t-seven','u1-'+label)]
    print('U1-replay',label,sum(new.values()),sum((old-new).values()),sum((new-old).values()))
    for line in sorted(new-old)[:10]:print('U1-change',line[:180])
    return old==new
assert compare(['../s',pb,pb],'projected')

# Allow the entire type window on receive. Encode tests cardinality separately.
for row in rows:
    if row[2]=='ALLOWED':
        lookup(active[row[0]],row[1]).options.Extensions[n.nas].value_max_octets=144
rx='../u1-directional.pb'
Path(rx).write_bytes(ds.SerializeToString())
cmd=['../u1',rx,rx]
subprocess.run(cmd,env=dict(os.environ,RX_S='u1'),check=True)
after=table('../s-u1.csv')
cases={(r['case'],int(r['length'])):r for r in after}
before=table('../s-t-seven.csv')
changed=[]
for r in before:
    new=cases[r['case'],int(r['length'])]
    if new!=r:
        print('U1-directed',r['case'],r['length'],r['status'][:24],new['status'][:50])
        changed.append((r['case'],int(r['length'])))
print('U1-directed-total',len(after),len(changed))
for r in after[:8]:print('U1-growth',*r.values())
assert len(cases)==len(after)==83
expected={('definitions',264),('definitions',8200),('reg-6400',2)}
expected.update(('device',k) for k in (1,63,64,127))
expected.update(('nssai-21-'+str(s),k) for s in (1,8) for k in (9,16))
assert len(changed)==11 and set(changed)==expected
for key in changed:
    assert cases[key]['status']==('exact' if key[0] in ('device','reg-6400') else 'changed')
assert all(r['grown'].startswith('E-INVALID_LENGTH') for r in after[:7])
assert compare(cmd,'directional')


for k,f in [('AlternativeNssai','entries'),('SorCmci','rules')]:
    assert not lookup(native[k],f).options.HasExtension(scalar.SIZE)
    item=lookup(active[k],f).options.Extensions[n.nas]
    assert item.repetition==required
    item.repetition=optional
clear='../u1-clear.pb'
Path(clear).write_bytes(ds.SerializeToString())
for label,path in [('clear-t',rx),('clear-u',clear)]:
    subprocess.run(['../u1',path,path],env=dict(os.environ,RX_S=label),check=True)
    results=table('../s-'+label+'.csv')
    assert len(results)==9
    for row in results:print('U1-zero',label,row['case'],row['status'][:90])
    status={row['case']:row['status'] for row in results}
    assert status['alt-absent']==status['alt-one']=='exact'
    assert status['alt-half'].startswith('D-TRUNCATED')
    for key in ('alt-empty','alt-reg'):
        assert status[key].startswith('D-MISSING_MANDATORY' if label=='clear-t' else 'exact')
    assert all('R-5GMM-SOR-GAD-SHAPE-DESCRIPTION' in status[k] for k in status if k.startswith('cmci-'))
assert compare(['../u1',clear,clear],'clear')
