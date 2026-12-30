"""L. Author and compile without Placement. Check the remaining independent field facts."""
from pathlib import Path
import json,sys,ast,re,shutil,subprocess,csv
from google.protobuf import descriptor_pb2 as dp
from google.protobuf import text_format
from unified import compile_j
from compare import files
root=Path(sys.argv[1]).resolve();j=root/'J';h=root/'L';out=h/'gen'
def migrate():
    for sub in ('schema','nascodec'):shutil.copytree(j/sub,h/sub)
    for f in files:shutil.copyfile(j/(f+'.in'),h/(f+'.in'))
    src=(j/'registry.in').read_text()
    src,count=re.subn(r'^  rules \{\n(?:(?!^  \}).)*?kind: NAS_RULE_KIND_PLACEMENT.*?^  \}\n','',src,flags=re.M|re.S)
    assert count==10 and 'NAS_RULE_KIND_PLACEMENT' not in src
    src=src.replace(' and by the placement rule R-5GMM-CIPHERING-DATA-SET-TRAILER','')
    (h/'registry.in').write_text(src)
    p=h/'schema/nas_compact.proto'
    p.write_text(re.sub(r'optional string tail = (\d+);',r'reserved \1;',p.read_text()))
migrate()
compile_j(h)
sys.path.insert(0,str(out))
from nascodec.v1 import nas_options_pb2 as n
def stubs(p):
    return {(f,x.name):ast.dump(x) for f in files for x in ast.parse((p/'gen'/(f[:-6]+'_pb2.pyi')).read_text()).body if isinstance(x,ast.ClassDef)}
def get(p,k):return json.loads((p/'gen'/k).read_text())
ds=dp.FileDescriptorSet.FromString((out/'all.pb').read_bytes())
rules=[r for fd in ds.file if fd.options.HasExtension(n.nas_file) for r in fd.options.Extensions[n.nas_file].rules]
msgs={fd.package+'.'+m.name:m for fd in ds.file if fd.name in files for m in fd.message_type}
norm=get(h,'norm.json')
for name,m in msgs.items():
    for f in m.field:
        f.ClearField('options')
        f.options.Extensions[n.nas].ParseFromString(bytes.fromhex(norm.pop(name+'.'+f.name)))
assert not norm and len(rules)==823 and not any(r.HasField('placement') for r in rules)
(out/'native.pb').write_bytes(ds.SerializeToString(deterministic=True))
norm=get(h,'norm.json')
base=get(j,'norm.json')
changed=[k for k,v in norm.items() if v!=base[k]]
for key in changed:
    a=n.NasFieldMetadata.FromString(bytes.fromhex(base[key]))
    a.ClearField("placement_rule_id");a.ClearField("variable_position")
    assert a.SerializeToString(deterministic=True).hex()==norm[key],key
assert len(changed)==27
a,b=[get(p,'result.json') for p in (h,j)]
assert a[:3]==b[:3] and a[4:]==b[4:]
print('L-RESULT',[x==y for x,y in zip(a,b)])
assert stubs(h)==stubs(root/'R')
print('L-EQUAL',len(stubs(h)),len(norm),len(rules),len(changed))
# Build whole streams before examining former segment membership.
def flatten(seq):
    for s in seq:
        if s.steps:yield from flatten(s.steps)
        elif s.field:yield s.field
layouts={r.element_layout.element_message:list(flatten(r.element_layout.steps)) for r in rules if r.HasField('element_layout')}
assert len(layouts)==205
def stream(owner,m):
    fs={f.name:f for f in m.field}
    seq=layouts.get(owner,list(fs))
    prev=None;unit=[]
    for key in seq:
        if key not in fs:prev=None;unit.append([key]);continue
        f=fs[key];a=f.options.Extensions[n.nas]
        if f.HasField('oneof_index') and not f.proto3_optional:
            group=m.oneof_decl[f.oneof_index].name
            if not unit or unit[-1]!=[group]:unit.append([group])
            prev=None;continue
        start=(a.bit_octet-1)*8+8-a.bit_msb if a.bit_octet and a.bit_width else None
        if start is not None and start==prev and start%8:unit[-1].append(key)
        else:unit.append([key])
        prev=start+a.bit_width if start is not None else None
    return ['|'.join(x) for x in unit]
streams={name.split('.')[-1]:stream(name,m) for name,m in msgs.items()}
(out/'streams.json').write_text(json.dumps(streams))
rows=[['owner','order','stream_position','previous_block','members','next_block','old_segment','evidence']]
for r in csv.DictReader((j/'gen/placements.csv').open()):
    name=r['owner'];seq=streams[name];key=r['members']
    assert seq.count(key)==1,(seq,key)
    i=seq.index(key)
    if int(r['segment'])==1:assert seq[i-1]==r['anchor'],(name,seq)
    else:assert seq[i-1]==rows[-1][4] and name==rows[-1][0]
    rows.append([name,'layout' if any(o.split('.')[-1]==name for o in layouts) else 'declaration',str(i+1),seq[i-1],key,(seq+['END'])[i+1],r['segment'],r['evidence']])
assert len(rows)==25
for row in rows:print('L-STREAM',','.join(row))
with (out/'recovery.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
