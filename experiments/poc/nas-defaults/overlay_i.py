"""Intervention only. Run in trial/reference. Keep Go checkout untouched."""
from pathlib import Path
import json,sys
from google.protobuf.descriptor_pb2 import FileDescriptorSet
gen=Path('../I/gen').resolve()
sys.path.insert(0,str(gen))
from nascodec.v1 import nas_options_pb2 as n
ds=FileDescriptorSet.FromString((gen/'go.pb').read_bytes())
changed=[]
for fd in ds.file:
    if fd.name!='nas_rules.proto':continue
    for r in fd.options.Extensions[n.nas_file].rules:
        if r.id in ('R-QOSRULE-PRECEDENCE','R-QOSRULE-QFI-OCTET'):
            for b in r.condition.bindings:
                b.presence_relation=n.NAS_CONDITION_PRESENCE_RELATION_NECESSARY_ONLY
                changed.append(b.field.field)
assert len(changed)==3,changed
(gen/'necessary6.pb').write_bytes(ds.SerializeToString())
change={}
def replace(file,src):
    target=gen/file
    target.write_text(src)
    change[str(Path(file).resolve())]=str(target)
guard='md.Name()=="QosRule" && msg.Get(md.Fields().ByName("rule_operation_code")).Enum()==6'
for mode in ('decode','encode'):
    file=mode+'.go';src=Path(file).read_text()
    token='if placementFields[f.Desc.Name()] {'
    assert src.count(token)==1
    call='s.decodePlacementAfterLayoutAnchor(md,"","packet_filter_list",msg,d,ctx)' if mode=='decode' else 's.encodePlacementAfterLayoutAnchor(md,"","packet_filter_list",msg,ctx,e)'
    src=src.replace(token,token+'\n if step.Field=="qos_rule_precedence" && '+guard+' { if err:='+call+'; err!=nil { return '+('false,' if mode=='encode' else '')+'err } }')
    replace(file,src)
def snapshot(name):(gen/(name+'.json')).write_text(json.dumps({'Replace':change}))
snapshot('anchor')
file='placement_segment.go';src=Path(file).read_text()
for mode in ('decode','encode'):
    i=src.index('func (s *Schema) '+mode+'PlacementAfterLayoutAnchor(md')
    j=src.index('for _, segment := range plan.segments {',i)+len('for _, segment := range plan.segments {')
    clause='d.cursor==d.limit' if mode=='decode' else '!msg.Has(segment.fields[0].Desc)'
    src=src[:j]+'\n if '+guard+' && '+clause+' { continue }\n'+src[j:]
replace(file,src)
snapshot('prefix')
# Independently supply the missing coordinates in the first trailer segment.
for mode in ['go','necessary6']:
    ds=FileDescriptorSet.FromString((gen/(mode+'.pb')).read_bytes())
    field,=[f for fd in ds.file for m in fd.message_type if m.name=='QosRule' for f in m.field if f.name=='qos_rule_precedence']
    meta=field.options.Extensions[n.nas]
    assert not meta.HasField('bit_width')
    meta.bit_octet,meta.bit_msb,meta.bit_width=1,8,8
    (gen/(mode+'Coord.pb')).write_bytes(ds.SerializeToString())
# Figure 9.11.4.13.2 reserves the high bit of the second relative octet as spare.
# Only add an occupancy fact for the exact pair and verified 1+6 footprint.
token='plan.octets = (maxEnd + 7) / 8'
src=src.replace(token,'''if segment.number==2 && len(plan.fields)==2 &&
    plan.fields[0].field.Desc.FullName()=="ca.protocol.nas.v1.QosRule.segregation" &&
    plan.fields[1].field.Desc.FullName()=="ca.protocol.nas.v1.QosRule.qos_flow_identifier" &&
    maxEnd==8 && !occupied[0] && len(occupied)==7 { occupied[0]=true }
    '''+token,1)
target=gen/'spare.go'
target.write_text(src)
change[str(Path(file).resolve())]=str(target)
snapshot('spare')
