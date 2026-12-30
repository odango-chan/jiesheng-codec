"""Isolated Go experiment for directional repeat quota; no production code.
The test data supplies a fully qualified occurrence key, not a core NAS branch.
"""
from pathlib import Path
import json

gen = Path("../T/gen").resolve()
overlay = json.loads((gen / "policy.json").read_text())
for mode in ("decode", "encode"):
    key = str(Path(mode + ".go").resolve())
    source = Path(overlay["Replace"][key]).read_text()
    at = source.index("func (s *Schema) " + mode + "RepeatedElement(")
    if mode == "decode":
        target = "\tfor {\n"
        pos = source.index(target, at) + len(target)
        code = '''        if cap, ok := map[string]int{"ca.protocol.nas.v1.ExtendedLadnInformation.ladns": 8}[string(md.FullName())+"."+step.Field]; ok && list.Len()>=cap {
            if step.Termination!=layoutTerminationContainerEnd || (!terminal && !haveLength) || count>=0 {
                return &Error{Code:ErrUnsupportedRule,Field:step.Field,Offset:d.cursor,Message:"receive quota lacks an independent remainder"}
            }
            d.cursor=d.limit
            break
        }
'''
    else:
        target = "\tlist := msg.Get(f.Desc).List()\n"
        pos = source.index(target, at) + len(target)
        code = '''    if cap, ok := map[string]int{"ca.protocol.nas.v1.ExtendedLadnInformation.ladns": 8}[string(md.FullName())+"."+step.Field]; ok && list.Len()>cap {
        return &Error{Code:ErrInvalidLength,Field:step.Field,Offset:-1,Message:"sender quota exceeded"}
    }
'''
    output = gen / ("cap_" + mode + ".go")
    output.write_text(source[:pos] + code + source[pos:])
    overlay["Replace"][key] = str(output)
(gen / "cap.json").write_text(json.dumps(overlay))
