"""Isolate the optional AA payload type experiment from all length changes."""
from pathlib import Path
import json
gen=Path('../T/gen').resolve()
overlay=json.loads((gen/'r.json').read_text())
key=str(Path('consistency.go').resolve())
s=Path(overlay['Replace'].get(key,key)).read_text()
needle='if i == 0 || kindOf(i-1) != 1 {'
assert s.count(needle)==1
s=s.replace(needle,'if rule.ID == "R-SERVICE-LEVEL-AA-PAYLOAD-PAIRING" {continue}\n            '+needle)
(gen/'directed.go').write_text(s)
overlay['Replace'][key]=str(gen/'directed.go')
(gen/'directed.json').write_text(json.dumps(overlay))
