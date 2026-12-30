"""Layer R over Q only in the throwaway checkout."""
import json
from pathlib import Path
gen=Path('../T/gen').resolve()
root=Path(__file__).resolve().parent
overlay=json.loads((gen/'q.json').read_text())
table=overlay['Replace']
key=str(Path('audit_q.go').resolve())
q=Path(table[key]).read_text()
needle='case h[0]==0x71 && start==5:'
assert q.count(needle)==1
q=q.replace(needle,'''case h[0]==0x7d && start==5 && w[0]==126 && w[2]==66:
        if e=q.type6R(w,end);e!=nil{return e}
    '''+needle)
(gen/'qr.go').write_text(q)
table[key]=str(gen/'qr.go')
table[str(Path('audit_r.go').resolve())]=str(root/'audit_r.go')
(gen/'r.json').write_text(json.dumps(overlay))
f=Path('cmd/q/main.go')
s=f.read_text()
key='if path:=os.Getenv("RX_Q")'
assert s.count(key)==1
f.write_text(s.replace(key,'if os.Getenv("RX_R")=="1"{auditR(a);return}\n '+key))
f=Path('cmd/q/driver_q.go')
s=f.read_text()
s=s.replace('if w[h]==0x7b{suffix=bytesQ("7a0004010001c0")}', '''if w[h]==0x71&&h==4{suffix=bytesQ("5a0101")}
        if w[h]==0x7b{suffix=bytesQ("74000101")}''')
f.write_text(s)
