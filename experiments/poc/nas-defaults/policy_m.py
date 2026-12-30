"""Separately test specification deltas. Not part of stream equivalence."""
from pathlib import Path
from google.protobuf.descriptor_pb2 import FileDescriptorSet
import sys,csv,json
gen=Path('../T/gen').resolve()
sys.path.insert(0,str(gen))
from nascodec.v1 import nas_options_pb2 as n
ds=FileDescriptorSet.FromString((gen/'width.pb').read_bytes())
changes=json.loads((gen/'rel.json').read_text())
changed=[]
for fd in ds.file:
    for m in fd.message_type:
        for f in m.field:
            if (m.name,f.name)==('QosRule','qos_flow_identifier'):
                a=f.options.Extensions[n.nas]
                assert a.value_min==1
                a.value_min=0
                changed.append(f.name)
            if (m.name,f.name)==('ExtendedCagInformationListEntry','length_of_cag_id_list'):
                a=f.options.Extensions[n.nas]
                assert a.value_min==4
                a.value_min=0
                changed.append(f.name)
    if fd.options.HasExtension(n.nas_file):
        for r in fd.options.Extensions[n.nas_file].rules:
            if r.id in ('R-QOSRULE-PRECEDENCE','R-QOSRULE-QFI-OCTET'):
                for b in r.condition.bindings:
                    b.presence_relation=n.NAS_CONDITION_PRESENCE_RELATION_NECESSARY_ONLY
                    changed.append(b.field.field)
assert len(changed)==5
(gen/'policy.pb').write_bytes(ds.SerializeToString())
for mode in ('decode','encode'):
    name=mode+'.go'
    k=str(Path(name).resolve())
    s=Path(changes['Replace'][k]).read_text()
    token='if placementFields[f.Desc.Name()] {'
    assert s.count(token)==1
    i=s.index(token)
    # Only modifications can omit a suffix. Group the two slices of the QFI carrier.
    guard='''
            if md.Name()=="QosRule" {
                op:=msg.Get(md.Fields().ByName("rule_operation_code")).Enum()
                if op>=3 && op<=6 {
                    switch step.Field {
                    case "qos_rule_precedence","segregation","qos_flow_identifier":
                        TEST
                    }
                }
            }
    '''
    if mode=='decode':
        test='''if d.cursor==d.limit && (step.Field!="qos_flow_identifier" || !msg.Has(md.Fields().ByName("segregation"))) {continue}'''
    else:
        test='''prec:=msg.Has(md.Fields().ByName("qos_rule_precedence"))
                        seg:=msg.Has(md.Fields().ByName("segregation"))
                        qfi:=msg.Has(md.Fields().ByName("qos_flow_identifier"))
                        if seg!=qfi || (qfi && !prec) {return false,&Error{Code:ErrInvalidLength,Field:step.Field,Offset:-1,Message:"invalid tail prefix"}}
                        if !msg.Has(f.Desc) {continue}'''
    s=s[:i]+guard.replace('TEST',test)+s[i:]
    if mode=='decode':
        ix=s.index('if err := s.setScalar(msg, f.Desc, l)',s.index('case layoutStepLengthField:',s.index('func (s *Schema) decodeLayoutStepsMode')))
        ix=s.rfind('\n',0,ix)
        s=s[:ix]+'''
            if md.Name()=="ExtendedCagInformationListEntry" && step.Field=="length_of_cag_id_list" && (l%4!=0 || (l==0 && !msg.Get(md.Fields().ByName("caili")).Bool())) {
                return &Error{Code:ErrInvalidLength,Field:step.Field,Offset:d.cursor,Message:"ordinary CAG stride or empty entry"}
            }
'''+s[ix:]
    # Numeric direction enum verified against the loaded schema below.
    assert n.NAS_MESSAGE_DIRECTION_NETWORK_TO_MS==2 and n.NAS_MESSAGE_DIRECTION_MS_TO_NETWORK==1
    token='if err := s.setScalar(msg, f.Desc, v)' if mode=='decode' else 'if err := validateScalarRange(f, v)'
    begin=s.index('case layoutStepField:',s.index('func (s *Schema) '+mode+'LayoutStepsMode'))
    if mode=='decode':begin=s.index('v, err := readBits(d.data, octet, msb, width)',begin)
    ix=s.index(token,begin,s.index('case layoutStepLengthField:',begin))
    deny='return '+('false,' if mode=='encode' else '')+'&Error{Code:ErrInvalidLength,Field:step.Field,Offset:-1,Message:"invalid QoS value"}'
    check='''
        if md.Name()=="QosRule" {
            if step.Field=="qos_rule_precedence" && v==80 {DENY}
            if ctx.direction==2 {
                if step.Field=="segregation" {v=0}
                TX
            }
        }
    '''.replace('TX','if (step.Field=="qos_rule_identifier" || step.Field=="qos_flow_identifier") && v==0 {DENY}' if mode=='encode' else '').replace('DENY',deny)
    if mode=='decode':check=check.replace('Offset:-1','Offset:start/8')
    s=s[:ix]+check+s[ix:]
    target=gen/('policy_'+name);target.write_text(s)
    changes['Replace'][k]=str(target)
(gen/'policy.json').write_text(json.dumps(changes))
