"""Project a candidate into the Go v8 input format. No R field options or side tables."""
import json, sys
from pathlib import Path
from google.protobuf import descriptor_pb2 as dp
from compare import files
out=Path(sys.argv[1]).resolve()/(sys.argv[2] if len(sys.argv)>2 else 'W')/'gen'
sys.path.insert(0,str(out))
from nascodec.v1 import nas_options_pb2 as n
import nas_compact_pb2, nas_scalar_pb2
ds=dp.FileDescriptorSet.FromString((out/'all.pb').read_bytes())
fields=json.loads((out/'norm.json').read_text())
assert len(fields)==1930
for fd in ds.file:
    if fd.name not in files: continue
    for m in fd.message_type:
        for f in m.field:
            k=fd.package+'.'+m.name+'.'+f.name
            f.ClearField('options')
            f.options.Extensions[n.nas].ParseFromString(bytes.fromhex(fields.pop(k)))
assert not fields
(out/'go.pb').write_bytes(ds.SerializeToString(deterministic=True))

# Independent counterfactual. Never feed this descriptor back to the G equality test.
if sys.argv[-1]=='G':
    changed=set()
    for fd in ds.file:
        if fd.name not in files: continue
        for m in fd.message_type:
            for fld in m.field:
                key=m.name+'.'+fld.name
                if key not in ('AlternativeNssai.entries','SorCmci.rules'): continue
                opt=fld.options.Extensions[n.nas]
                assert opt.repetition==n.NAS_IE_REPETITION_REPEATED_REQUIRED
                opt.repetition=n.NAS_IE_REPETITION_REPEATED_OPTIONAL
                changed.add(key)
    assert len(changed)==2
    (out/'relax.pb').write_bytes(ds.SerializeToString(deterministic=True))
