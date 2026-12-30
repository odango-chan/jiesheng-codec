"""Expand the compiled T length view against the same S test harness."""
from collections import Counter
import csv
import os
from pathlib import Path
import subprocess
import sys

sys.path.insert(0,str(Path('../typed-p/gen').resolve()))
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

ds,active=load('../s-wide.pb')
assert ds.IsInitialized()
# Register typed extensions only after decoding the unrelated expanded dialect.
import nas_compact_pb2 as c
import nas_scalar_pb2, nas_links_pb2, wire_p_pb2

_,native=load('../typed-t/gen/all.pb')
_,restored=load('../typed-s/gen/restored.pb')
sites=table('../s-sites.csv')
assert len(sites)==427
changes=Counter()
for r in sites:
    owner,key,ty=r['owner'],r['field'],r['type']
    t=native[ty].options.Extensions[n.nas_ie]
    a=slot(lookup(native[owner],key))
    b=lookup(active[owner],key).options.Extensions[n.nas]
    for side in ('min','max'):
        attr=side+'_octets'
        name='value_'+attr
        source=t if t.HasField(name) else restored[ty].options.Extensions[n.nas_ie]
        value=getattr(a,attr) if a.HasField(attr) else getattr(source,name)
        assert getattr(b,name)==int(r['S_site_'+side])
        if getattr(b,name)!=value:
            changes[ty,side]+=1
            setattr(b,name,value)
        r['T_'+side]=value
print('T-expanded',changes)
assert changes=={('EapMessage','max'):1,('ServiceLevelAaContainer','min'):2,
                 ('LpWuspsAssistanceInformation','min'):2,('LadnInformation','min'):1}
active['EapMessage'].options.Extensions[n.nas_ie].value_max_octets=1500
Path('../s-t.pb').write_bytes(ds.SerializeToString())
for arm,pb in [('t-wide','../s-wide.pb'),('t-projected','../s-t.pb')]:
    subprocess.run(['../s',pb,pb],env=dict(os.environ,RX_S=arm),check=True)
    rows=table('../s-'+arm+'.csv')
    assert len(rows)==69
    cases={(r['case'],int(r['length'])):r for r in rows}
    assert len(cases)==len(rows)
    def exact(k,n):return cases[k,n]['status']=='exact'
    wide=arm=='t-wide'
    assert exact('eap-7e006c01',1501)==wide
    assert exact('eap-7e006c01',1500)
    assert cases['eap-7e006c01',1500]['grown'].startswith('emitted-' if wide else 'E-INVALID_LENGTH')
    assert not exact('eap-7e005878',1501)
    assert exact('reg-790000',3)!=wide
    assert not exact('reg-6400',2)
    for h in ('2e0100d8','2e0100d9'):
        assert exact('aa-'+h+'-a1',1)!=wide
        assert exact('aa-'+h+'-a1a1',2)!=wide
    assert exact('nssai-21-1',9) and not exact('nssai-21-8',9)
    print('T-probes',arm,Counter(r['status'].split('/')[0] for r in rows))
    for r in rows:
        print('T-result',arm,*r.values())
args=sys.argv[1:]
assert len(args)==8
with open('../s-t.log','w') as output:
    subprocess.run(['../s','../s-t.pb','../s-t.pb',*args],env=dict(os.environ,ACTIVE_Q='1',DELTA='compare'),stdout=output,check=True)
def lines(name):
    return Counter(Path('../s-'+name+'.log').read_text().splitlines())
old,new=lines('directed'),lines('t')
for sign,delta in [('-',old-new),('+',new-old)]:
    print('T-delta',sign,sum(delta.values()))
    for line in sorted(delta)[:10]:
        print('T-observation',sign,line[:240])
print('T-replay',sum(new.values()),sum(l.startswith('RX-identity ') for l in new.elements()))
