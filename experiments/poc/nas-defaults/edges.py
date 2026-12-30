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
# Relative origin after a bounded variable block. Distinct from an absolute field coordinate.
for name in ('encode.go','decode.go'):
    source=Path(changes[str(Path(name).resolve())]).read_text()
    token='octet := int(*f.Meta.BitOctet)'+(' + d.baseOctet' if name=='decode.go' else '')
    i=source.index(token,source.index('case layoutStepField:'))+len(token)
    pos='d.cursor+1' if name=='decode.go' else 'e.cursor+1-e.baseOctet'
    source=source[:i]+'\n if md.Name()=="NsagEntry" && step.Field=="nsag_priority" {octet='+pos+'}'+source[i:]
    target=gen/('relative_'+name)
    target.write_text(source)
    changes[str(Path(name).resolve())]=str(target)
(gen/'relative.json').write_text(json.dumps({'Replace':changes}))
for fd in ds.file:
    for m in fd.message_type:
        for f in m.field:
            akey=(m.name,f.name)
            if akey==('N3qaiEntry','number_of_n3qai_parameters'):
                a=f.options.Extensions[n.nas]
                a.bit_width=8
            if akey in [('PduAddress','smf_ipv6_link_local_address'),('CipheringDataSet','ciphering_key')]:
                a=f.options.Extensions[n.nas]
                a.value_min_octets=a.value_max_octets=16
(gen/'relative.pb').write_bytes(ds.SerializeToString())
# Compare named octet bounds against fixed bit coordinates for the two parent paths.
for fd in ds.file:
    for m in fd.message_type:
        for f in m.field:
            if (m.name,f.name) in [('PduAddress','smf_ipv6_link_local_address'),('CipheringDataSet','ciphering_key')]:
                a=f.options.Extensions[n.nas]
                a.bit_octet=1 if m.name=='PduAddress' else 3
                a.bit_msb=8
                a.bit_width=128
(gen/'fixed.pb').write_bytes(ds.SerializeToString())
file=Path('layout_nested.go')
source=file.read_text()
i=source.index('case layoutStepField:',source.index('func (s *Schema) layoutStepsMayConsumeRemaining'))+len('case layoutStepField:')
source=source[:i]+'''
            if md.Name()=="LadnInformationEntry" && ((step.Field=="dnn_value" && step.LengthFromField=="length_of_dnn_value") ||
                (step.Field=="tracking_area_identity_list" && step.LengthFromField=="length_of_tracking_area_identity_list")) {
                continue
            }
'''+source[i:]
target=gen/'named.go'
target.write_text(source)
changes[str(file.resolve())]=str(target)
(gen/'named.json').write_text(json.dumps({'Replace':changes}))
