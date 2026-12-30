"""Directional policy witness. Preserve the reserved-precedence numeric value on
structural receive. Keep the sender exclusion. This is not a decision about
the upper-layer procedure or the receiver's response to the reserved value.
"""
import json
from pathlib import Path
gen=Path('../T/gen').resolve()
overlay=json.loads((gen/'cap.json').read_text())
key=str(Path('decode.go').resolve())
s=Path(overlay['Replace'][key]).read_text()
needle='if step.Field=="qos_rule_precedence" && v==80 {'
assert s.count(needle)==1
i=s.index(needle)
j=s.index('\n',i)
assert 'ErrInvalidLength' in s[i:j] and s[i:j].endswith('}')
s=s[:i]+s[j:]
out=gen/'o_decode.go'
out.write_text(s)
overlay['Replace'][key]=str(out)
(gen/'o.json').write_text(json.dumps(overlay))
