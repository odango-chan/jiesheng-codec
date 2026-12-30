from pathlib import Path
import sys,json
from google.protobuf.descriptor_pb2 import FileDescriptorSet
gen=Path('../L/gen').resolve()
sys.path.insert(0,str(gen))
from nascodec.v1 import nas_options_pb2 as n
ds=FileDescriptorSet.FromString((gen/'native.pb').read_bytes())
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
(gen/'width.pb').write_bytes(ds.SerializeToString())

changes=json.loads(Path('../J/gen/named.json').read_text())
key=str(Path('decode.go').resolve())
src=Path(changes['Replace'][key]).read_text()
idx=src.index('switch step.Kind',src.index('func (s *Schema) decodeLayoutStepsMode'))
src=src[:idx]+'''if md.Name()=="CipheringDataSet" { fmt.Printf("L-TRACE %s %d %d %d %d %d %t\\n",step.Field,d.cursor,d.limit,d.baseOctet,d.maxEnd,len(d.data),placementSegmentMode) }
'''+src[idx:]
target=gen/'trace.go'
target.write_text(src)
changes['Replace'][key]=str(target)
(gen/'trace.json').write_text(json.dumps(changes))
