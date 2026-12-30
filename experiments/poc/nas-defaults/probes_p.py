"""Directional framing controls. Run in the temporary Go checkout."""
import csv,sys
from pathlib import Path
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from google.protobuf import text_format
import json
g=Path('../T/gen').resolve()
sys.path.insert(0,str(g))
from nascodec.v1 import nas_options_pb2 as n
ds=FileDescriptorSet.FromString((g/'policy.pb').read_bytes())
rules=[r for fd in ds.file if fd.options.HasExtension(n.nas_file) for r in fd.options.Extensions[n.nas_file].rules]
r,=[r for r in rules if r.element_layout.element_message.endswith('.RemoteUeContext')]
length,=[x for x in rules if x.length_derivation.length_field.field=='length_of_remote_ue_id']
assert length.length_derivation.measured_field.field=='remote_ue_id'
steps={s.field:s for s in r.element_layout.steps}
c=steps[length.length_derivation.length_field.field]
c.kind=n.NAS_LAYOUT_STEP_KIND_LENGTH_FIELD
c.length_derivation_rule_id=length.id
c.length_width=n.NAS_LENGTH_INDICATOR_ONE_OCTET
steps['remote_ue_id'].length_from_field=c.field
actual=text_format.Parse(json.loads(Path('../typed-p/gen/rules.json').read_text())['RemoteUeContext'],n.NasRuleDefinition())
# Compare the independent adapter against the actual typed lowering.
for field in ('length_of_remote_ue_id','remote_ue_id'):
    proposed,=[s for s in actual.element_layout.steps if s.field==field]
    print('P-BOUND',text_format.MessageToString(proposed,as_one_line=True))
    assert proposed.kind==steps[field].kind and proposed.length_from_field==steps[field].length_from_field
    assert proposed.length_width==steps[field].length_width
    if proposed.length_derivation_rule_id:assert proposed.length_derivation_rule_id==length.id
    steps[field].CopyFrom(proposed)
(g/'p-bound.pb').write_bytes(ds.SerializeToString())
def lv(value,width=1):return len(value).to_bytes(width,'big')+value
B=bytes.fromhex
def context(tag,value,proto=b'\x04',delta=0):
    return lv(bytes([tag,len(value)+delta])+value+proto+(B('00f110') if tag==9 else b''))
ids={1:b'ue@example.com',2:'ü@example.com'.encode(),3:B('1b32547698103254'),4:B('1532547698103254f6'),9:bytes(range(8))}
def report(items,tag=0x76):return bytes([tag])+lv(bytes([len(items)])+b''.join(items),2)
rows=[]
for tag,value in ids.items():
    for delta in (0,-1,1):
        first=context(tag,value,delta=delta)
        second=context(9,ids[9],B('01c0000201'))
        for case,wire in [('one',report([first])),('two',report([first,second])),('ie',report([first])+report([second],0x70))]:
            rows.append(('remote',f'{tag}-{case}-{delta}',(B('2e0101da')+wire).hex()))
for d,h in [('up','2e0101c9'),('down','2e0100cb')]:
    for k in (1,0x23,0x24,0x30,0x31,0x32,0x41,0x51,0x56,0xff01,0x7ffe):
        width=2 if k in (0x41,0x51,0x56) or d=='down' and k in (0x23,0x24,0x30,0x31,0x32) else 1
        for size in (0,1):
            unit=k.to_bytes(2,'big')+lv(b'x'*size,width)
            rows.append(('epco',f'{d}-{k:04x}-{size}',(B(h+'7b')+lv(b'\x80'+unit+B('000100'),2)).hex()))
with (g/'p.csv').open('w') as f:
    w=csv.writer(f);w.writerow(['family','id','wire']);w.writerows(rows)
