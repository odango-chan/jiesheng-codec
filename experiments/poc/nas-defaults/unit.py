"""SOR intervention on top of the measured GAD preflight overlay only."""
from pathlib import Path
import json
overlay=json.loads(Path('../overlay.json').read_text())
path=Path('layout_oneof.go').resolve()
code=path.read_text()
test='''
    if md.FullName()=="ca.protocol.nas.v1.SorCmciRule" && step.Field=="criterion_value" && msg.WhichOneof(oneof)==nil {
        switch msg.Get(md.Fields().ByName("criterion_type")).Enum() {
        case 4,5,6,7,8,255: return nil
        }
    }
'''
before='f, err := s.selectedOneofMemberForEncode(oneof, md, msg, ctx, e, step)'
assert code.count(before)==1
code=code.replace(before,test+before)
needle='func (s *Schema) decodeOneofVariant('
a,b=code.split(needle)
code=a+needle+b.replace('if selected == nil {','if selected == nil {'+test,1)
patch=Path('../unit.go').resolve()
patch.write_text(code)
overlay['Replace'][str(path)]=str(patch)
Path('../unit.json').write_text(json.dumps(overlay))
