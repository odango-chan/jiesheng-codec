from pathlib import Path
import sys,json
from google.protobuf.descriptor_pb2 import FileDescriptorSet
gen=Path('../'+sys.argv[1]+'/gen').resolve() if len(sys.argv)>1 else Path('../L/gen').resolve()
sys.path.insert(0,str(gen))
from nascodec.v1 import nas_options_pb2 as n
ds=FileDescriptorSet.FromString((gen/'native.pb').read_bytes())
facts={k:int(v) for k,v in [ln.split() for ln in Path(__file__).with_name("widths.in").read_text().splitlines()]}
assert len(facts)==5
print('L-WIDTH',Path(__file__).with_name("widths.in").stat().st_size)
for fd in ds.file:
    for m in fd.message_type:
        for f in m.field:
            akey=(m.name,f.name)
            if akey in [('NsagEntry','nsag_priority'),('QosRule','qos_rule_precedence')]:
                a=f.options.Extensions[n.nas]
                a.bit_octet,a.bit_msb,a.bit_width=1,8,8*facts.pop('.'.join(akey))
            if akey==('N3qaiEntry','number_of_n3qai_parameters'):
                a=f.options.Extensions[n.nas]
                a.bit_width=8*facts.pop('.'.join(akey))
            if akey in [('PduAddress','smf_ipv6_link_local_address'),('CipheringDataSet','ciphering_key')]:
                a=f.options.Extensions[n.nas]
                a.value_min_octets=a.value_max_octets=facts.pop(".".join(akey))
assert not facts
(gen/'relative.pb').write_bytes(ds.SerializeToString())
# Compare named octet bounds against fixed bit coordinates for the two parent paths.
for fd in ds.file:
    for m in fd.message_type:
        for f in m.field:
            if (m.name,f.name)==('CipheringDataSet','ciphering_key'):
                a=f.options.Extensions[n.nas]
                a.bit_octet=3
                a.bit_msb=8
                a.bit_width=a.value_max_octets*8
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

# Verify the identified coordinate aliases by local carrier before the loader experiment.
units=json.loads((gen/'streams.json').read_text())
owners={'CipheringDataSet','NsagEntry','QosRule','LadnInformationEntry'}
def check_origins(desc):
    checked=set()
    for fd in desc.file:
        for m in fd.message_type:
            if m.name not in owners:continue
            checked.add(m.name)
            origin={k:i for i,u in enumerate(units[m.name]) for k in u.split('|')}
            used=set()
            for f in m.field:
                a=f.options.Extensions[n.nas]
                if not a.bit_width:continue
                assert a.bit_octet and 1<=a.bit_msb<=8
                start=8*(a.bit_octet-1)+8-a.bit_msb
                for i in range(start,start+a.bit_width):
                    key=(origin.get(f.name,'prefix'),i)
                    assert key not in used,(m.name,f.name,key)
                    used.add(key)
    assert checked==owners
for file in ('native.pb','width.pb'):check_origins(FileDescriptorSet.FromString((gen/file).read_bytes()))
print('L-ORIGINS',len(owners))
# Only for the diagnostic engine. The original validator treats every origin as absolute.
path=Path('schema.go')
s=path.read_text()
mark='if err := s.validateValueCoordinates(md); err != nil {'
assert s.count(mark)==1
s=s.replace(mark,mark[:-1]+'&& md.Name()!="CipheringDataSet" && md.Name()!="QosRule" && md.Name()!="NsagEntry" && md.Name()!="LadnInformationEntry" {')
(gen/'schema.go').write_text(s)
loader={str(path.resolve()):str(gen/'schema.go')}
(gen/'load.json').write_text(json.dumps({'Replace':loader}))
changes['Replace'].update(loader)
for file in ('decode.go','encode.go'):
    key=str(Path(file).resolve())
    s=Path(changes['Replace'][key]).read_text()
    if file=='decode.go':
        mark='if applies && !satisfied {'
        ix=s.index(mark,s.index('processedOneofs'))+len(mark)
        s=s[:ix]+'\n if md.Name()=="PduAddress" && fd.Name()=="smf_ipv6_link_local_address" {continue}\n'+s[ix:]
    else:
        mark='fd := f.Desc'
        ix=s.index(mark,s.index('processedOneofs'))+len(mark)
        s=s[:ix]+'\n if md.Name()=="PduAddress" && fd.Name()=="smf_ipv6_link_local_address" && !msg.Has(fd) && !msg.Get(md.Fields().ByName("si6lla")).Bool() {continue}\n'+s[ix:]
    i=s.index('if md.Name()=="NsagEntry" && step.Field=="nsag_priority"')
    pos='d.cursor+1' if file=='decode.go' else 'e.cursor+1-e.baseOctet'
    s=s[:i]+'''
    if !placementSegmentMode && md.Name()=="CipheringDataSet" {
        switch step.Field {
        case "eutra_pos_sib_length_spare_bits","nr_pos_sib_length_spare_bits","validity_duration":octet=POS
        case "eutra_pos_sib_length","nr_pos_sib_length":octet=POS-1
        }
    }
    if !placementSegmentMode && md.Name()=="QosRule" {
        switch step.Field {
        case "qos_rule_precedence","segregation":octet=POS
        case "qos_flow_identifier":octet=POS-1
        }
    }
    '''.replace('POS',pos)+s[i:]
    target=gen/('rel_'+file);target.write_text(s);changes['Replace'][key]=str(target)
key=str(Path('layout_nested.go').resolve())
s=Path(changes['Replace'][key]).read_text()
ix=s.index('if md.Name()=="LadnInformationEntry"')
s=s[:ix]+'''
    if md.Name()=="CipheringDataSet" && (
       (step.Field=="c0" && step.LengthFromField=="c0_length") ||
       (step.Field=="eutra_pos_sib_applicability" && step.LengthFromField=="eutra_pos_sib_length") ||
       (step.Field=="nr_pos_sib_applicability" && step.LengthFromField=="nr_pos_sib_length") ||
       (step.Field=="tais_list" && step.LengthFromField=="length_of_tais_list") ||
       step.Field=="validity_start_time") {continue}
    '''+s[ix:]
target=gen/'nested.go';target.write_text(s);changes['Replace'][key]=str(target)
(gen/'rel.json').write_text(json.dumps(changes))
