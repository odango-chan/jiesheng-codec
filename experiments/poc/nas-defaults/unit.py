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

# Receiver-only bounded experiment. Never map an isolated ignored list to a
# clear request on Encode. Raw and retained counts are reported separately.
p=Path('layout_nested.go').resolve()
h=p.read_text()
site='consumed, err = s.decodeLayout(elementRule, childMD, child, d.data[d.cursor:d.limit], ctx)'
assert h.count(site)==1
pre="""
                if !known && childMD.FullName()=="ca.protocol.nas.v1.SorCmciRule" && d.limit-d.cursor>=4 {
                    b:=d.data[d.cursor:d.limit]
                    n:=int(b[0])*256+int(b[1])
                    if n>=2 && n<=len(b)-2 && (b[3]==0 || (b[3]>=9 && b[3]<255)) {
                        d.cursor+=n+2
                        continue
                    }
                }
"""
rep=Path('../ignore.go').resolve()
rep.write_text(h.replace(site,pre+site))
overlay['Replace'][str(p)]=str(rep)
# Advance only after a successful known variant within its own length.
needle='func (s *Schema) decodeOneofVariant('
aa,bb=code.split(needle)
defn,bb=bb.split(') error {',1)
post="""
    if md.FullName()=="ca.protocol.nas.v1.SorCmciRule" && step.Field=="criterion_value" {
        defer func(){
            if result==nil && d.cursor<=d.limit {
                d.cursor=d.limit
                d.maxEnd=d.limit
            }
        }()
    }
"""
extra=Path('../tail.go').resolve()
extra.write_text(aa+needle+defn+') (result error) {'+post+bb)
overlay['Replace'][str(path)]=str(extra)
Path('../receive.json').write_text(json.dumps(overlay))
