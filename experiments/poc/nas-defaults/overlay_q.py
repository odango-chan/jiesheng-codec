"""Build a temporary opt-in occurrence hook. Preserve ordinary reference decoding."""
import json
from pathlib import Path

gen = Path('../T/gen').resolve()
overlay = json.loads((gen/'o.json').read_text())
key = str(Path('decode.go').resolve())
s = Path(overlay['Replace'][key]).read_text()
def replace(before, after):
    global s
    assert s.count(before)==1, before
    s=s.replace(before,after)

replace('type DecodeOptions struct {','type DecodeOptions struct {\n trial *qTrial')
replace('s.beginParse(nas, opts.Context, hooks.observer)',
        's.qParse(nas, opts.Context, hooks.observer, opts.trial)')
sig='func (s *Schema) beginParse(nas []byte, context map[string]bool, observer phase2eObserver) (sess *parseSession, err error) {'
replace(sig,sig+'''
    return s.qParse(nas,context,observer,nil)
}
func (s *Schema) qParse(nas []byte, context map[string]bool, observer phase2eObserver, trial *qTrial) (sess *parseSession, err error) {''')
replace('b := nas[offset]', '''
        if trial!=nil && offset==trial.start {
            trial.At=offset
            if _,err:=trial.take(nas,len(nas),3,1);err!=nil{return nil,err}
        }
        b := nas[offset]''')
needle='seenIEI[f.Desc.Name()] = struct{}{}'
replace(needle,needle+'''
        if trial!=nil && offset==trial.start {
            if err:=trial.run(nas,offset);err!=nil{return nil,err}
            if _,err:=r.readBytes(trial.Resume-offset);err!=nil{return nil,err}
            if r.posOr0()!=trial.Resume{panic("Q resume")}
            continue
        }''')
out=gen/'q_decode.go'
out.write_text(s)
overlay['Replace'][key]=str(out)
overlay['Replace'][str(Path('audit_q.go').resolve())]=str(Path(__file__).resolve().with_name('audit_q.go'))
(gen/'q.json').write_text(json.dumps(overlay))
main=Path('cmd/comparew/main.go').read_text()
# gofmt has already run on the temporary reference command.
needle='a, b := load(os.Args[1]), load(os.Args[2])'
assert main.count(needle)==1
main=main.replace(needle,needle+'\n if path:=os.Getenv("RX_Q");path!=""{auditQ(a,path);return}')
needle='x, p := a.Decode(wire, nas.DecodeOptions{})'
prefix, sep, main=main.partition('delta := func(wire []byte, mode string) {')
assert sep
assert main.count(needle)==1
main=main.replace(needle,'x,p:=campaignQ(a,wire)')
Path('cmd/q/main.go').write_text(prefix+sep+main)
