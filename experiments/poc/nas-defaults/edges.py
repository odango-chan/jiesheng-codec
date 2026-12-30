"""Isolated diagnostic overlays. A differential control is not a production patch."""
from pathlib import Path
import sys,json
from google.protobuf.descriptor_pb2 import FileDescriptorSet
gen=Path('../J/gen').resolve()
sys.path.insert(0,str(gen))
from nascodec.v1 import nas_options_pb2 as n
ds=FileDescriptorSet.FromString((gen/'go.pb').read_bytes())
f,=[f for fd in ds.file for m in fd.message_type if m.name=='NsagEntry' for f in m.field if f.name=='nsag_priority']
a=f.options.Extensions[n.nas]
a.bit_octet,a.bit_msb,a.bit_width=1,8,8
(gen/'nsag.pb').write_bytes(ds.SerializeToString())
changes={}
guard='md.Name()=="ExtendedCagInformationListEntry" && step.Field=="cag_ids" && !msg.Get(md.Fields().ByName("lci")).Bool() && !msg.Get(md.Fields().ByName("caili")).Bool()'
for name in ('encode.go','decode.go'):
    src=Path(name).read_text()
    token='step.Termination == layoutTerminationContainerEnd && !terminal'
    assert src.count(token)==1
    src=src.replace(token,token+' && !('+guard+')')
    target=gen/name
    target.write_text(src)
    changes[str(Path(name).resolve())]=str(target)
(gen/'edges.json').write_text(json.dumps({'Replace':changes}))
