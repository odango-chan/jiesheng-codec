"""Read the native candidate and both expanded descriptor sets in isolation."""
from collections import Counter,defaultdict
from pathlib import Path
import sys,csv
from google.protobuf import descriptor_pb2 as dp
from google.protobuf import text_format
sys.path.insert(0,str(Path('../typed-p/gen').resolve()))
import nas_compact_pb2 as c,nas_links_pb2 as links,nas_scalar_pb2 as scalar,wire_p_pb2
from nascodec.v1 import nas_options_pb2 as n
def read(path):
    ds=dp.FileDescriptorSet.FromString(Path(path).read_bytes())
    ms={m.name:m for f in ds.file if f.package=='ca.protocol.nas.v1' for m in f.message_type}
    rr={r.id:r for f in ds.file if f.options.HasExtension(n.nas_file) for r in f.options.Extensions[n.nas_file].rules}
    return ds,ms,rr

def enum(m,k):
    return m.DESCRIPTOR.fields_by_name[k].enum_type.values_by_number[getattr(m,k)].name

def fields(m):
    return {a.name:v for a,v in m.ListFields()}
def short(s):return s.split('.')[-1]
def val(m,k):return getattr(m,k) if m.HasField(k) else None
def opts(m):
    return [val(m,'value_'+k+'_octets') for k in ('min','max')]
def text(m):return text_format.MessageToString(m,as_one_line=True)
def write(name,columns,rows):
    with open('../s-'+name+'.csv','w',newline='') as fh:
        out=csv.writer(fh);out.writerow(columns.split());out.writerows(rows)
orig,base,registry=read('../R/gen/all.pb')
ds,ms,plan=read('../T/gen/p-bound.pb')
typed,native,_=read('../typed-p/gen/all.pb')
for name,D,R in [('source',base,registry),('active',ms,plan),('typed',native,{})]:
    print('S-inventory',name,len(D),sum(len(m.field) for m in D.values()),len(R),Counter(enum(r,'kind') for r in R.values()))
    print('S-extensions',name,Counter(a.full_name for m in D.values() for f in m.field for a,v in f.options.ListFields()))
    print('S-types',name,Counter(a.full_name for m in D.values() for a,v in m.options.ListFields()))
    for k in ('PduSessionEstablishmentAccept','PduSessionModificationCommand','RelayKeyRequest'):
        for f in D[k].field:
            if f.name in ('authorized_qos_rules','relay_key_request_parameters'):
                print('S-example',name,k,text(f.options)[:260])
    if not R:continue
    H=Counter()
    for m in D.values():
        for f in m.field:
            if not f.options.HasExtension(n.nas):continue
            a=f.options.Extensions[n.nas];t=D.get(short(f.type_name))
            cat='site' if m.options.HasExtension(n.nas_message) and t and t.options.HasExtension(n.nas_ie) else 'other'
            for i,x in enumerate(opts(a)):
                if x is None:continue
                y=opts(t.options.Extensions[n.nas_ie])[i] if t and t.options.HasExtension(n.nas_ie) else None
                H[cat,i,'type' if x==y else 'no-type' if y is None else 'override']+=1
    print('S-site',name,H)
    print('S-measure',name,Counter(enum(r.length_derivation,'default_measure') for r in R.values() if r.HasField('length_derivation')))
