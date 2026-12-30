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
for mode in ['pairs']:
    ds=load()
    ms=messages(ds);changes=[]
    if mode=='pairs':
        named={(r.length_derivation.length_field.message.split('.')[-1],r.length_derivation.length_field.field):r.length_derivation.measured_field.field for r in rules(ds) if r.HasField('length_derivation') and r.length_derivation.measured_field.field}
        for m in ms.values():
            if len(m.field)==1 and m.field[0].label==3 and m.options.HasExtension(n.nas_ie):
                target=ms[m.field[0].type_name.split('.')[-1]]
                items=target.field
                if len(items)<4 or len(items)%2 or not all(named.get((target.name,x.name))==v.name for x,v in zip(items[::2],items[1::2])):continue
                m.options.Extensions[n.nas_ie].ClearField('value_layout_rule_id')
                changes.append(m.name)
    assert len(changes)==1,changes
    print('N-VARIANT',mode,changes)
    (g/(mode+'.pb')).write_bytes(ds.SerializeToString())
ds=load()
widths={key.split('.')[1]:int(value) for key,value in (line.split() for line in Path(__file__).with_name('widths_n.in').read_text().splitlines())}
assert len(widths)==6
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
# Use validated adjacent named lengths in the boundedness preflight.
needle='case layoutStepField:\n'
pos=src.index(needle,src.index('func (s *Schema) layoutStepsMayConsumeRemaining'))+len(needle)
src=src[:pos]+'''            if step.LengthFromField!="" && i>0 && steps[i-1].Kind==layoutStepLengthField && steps[i-1].Field==step.LengthFromField {continue}
'''+src[pos:]
(g/'mbs.go').write_text(src)
c['Replace'][key]=str(g/'mbs.go')
(g/'mbs.json').write_text(json.dumps(c))
