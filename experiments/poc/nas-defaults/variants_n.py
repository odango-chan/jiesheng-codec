"""N scheduling controls. Only candidate descriptors are read."""
import sys,json
from pathlib import Path
from google.protobuf.descriptor_pb2 import FileDescriptorSet
g=Path('../T/gen').resolve()
sys.path.insert(0,str(g))
from nascodec.v1 import nas_options_pb2 as n
def load():return FileDescriptorSet.FromString((g/'width.pb').read_bytes())
def messages(ds):return {m.name:m for fd in ds.file for m in fd.message_type}
def rules(ds):return [r for fd in ds.file if fd.options.HasExtension(n.nas_file) for r in fd.options.Extensions[n.nas_file].rules]
for mode in ['fold','suffix','both']:
    ds=load()
    ms=messages(ds);changes=[]
    if mode in ('fold','both'):
        for m in ms.values():
            if len(m.field)==1 and m.field[0].label==3 and m.options.HasExtension(n.nas_ie):
                if any(f.type_name.endswith('.'+m.name) and not a.options.HasExtension(n.nas_message) for a in ms.values() for f in a.field):continue
                m.options.Extensions[n.nas_ie].ClearField('value_layout_rule_id')
                changes.append(m.name)
    if mode in ('suffix','both'):
        ls={r.id:r.length_derivation for r in rules(ds) if r.HasField('length_derivation')}
        for r in rules(ds):
            if not r.HasField('element_layout'):continue
            a=r.element_layout
            if len(a.steps)<3:continue
            l,s=a.steps[-3:-1]
            if l.length_derivation_rule_id and s.kind==n.NAS_LAYOUT_STEP_KIND_FIELD and not ls[l.length_derivation_rule_id].measured_field.field:
                s.length_from_field=l.field;changes.append(a.element_message.split('.')[-1])
    print('N-VARIANT',mode,changes)
    (g/(mode+'.pb')).write_bytes(ds.SerializeToString())
ds=load()
widths={'source_ipv4_address':4,'destination_ipv4_address':4,'source_ipv6_address':16,'destination_ipv6_address':16,'mbs_start_time':6,'mbs_backoff_timer':1}
for f in messages(ds)['ReceivedMbsInformation'].field:
    if f.name in widths:
        a=f.options.Extensions[n.nas]
        a.value_min_octets=a.value_max_octets=widths.pop(f.name)
assert not widths
(g/'mbs.pb').write_bytes(ds.SerializeToString())
c=json.loads((g/'rel.json').read_text())
key=str(Path('layout_nested.go').resolve())
src=Path(c['Replace'].get(key,key)).read_text()
needle='if f.Desc.Kind() == protoreflect.BytesKind && f.Meta.BitOctet == nil && f.Meta.BitWidth == nil {'
assert src.count(needle)==1
src=src.replace(needle,needle+'\n                if _,fixed:=sequentialBytesFieldOctets(f);fixed {continue}')
(g/'mbs.go').write_text(src)
c['Replace'][key]=str(g/'mbs.go')
(g/'mbs.json').write_text(json.dumps(c))
