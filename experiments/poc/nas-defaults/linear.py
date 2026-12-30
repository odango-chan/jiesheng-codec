"""L. Author and compile without Placement. Export legacy identifiers separately."""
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
    old=[];ordinal=0
    def prune(m):
        nonlocal ordinal
        pos=ordinal;ordinal+=1
        if 'kind: NAS_RULE_KIND_PLACEMENT' not in m[0]:return m[0]
        stub,body=m[1].split('    placement {')
        owner=re.search(r'message: "([^"]+)"',body)[1]
        anchor=re.search(r'after_block: "([^"]+)"',body)[1]
        note=re.findall(r'notes: "([^"]+)"',body)
        assert len(note)<=1 and 'target: ' not in stub
        old.append([pos,owner,anchor,stub.strip(),note])
        return ''
    src=re.sub(r'^  rules \{\n([\s\S]*?)^  \}\n',prune,src,flags=re.M)
    assert ordinal==833 and len(old)==10,(ordinal,len(old))
    assert 'NAS_RULE_KIND_PLACEMENT' not in src
    (h/'registry.in').write_text(src)
    # Frozen export-only metadata. No tail members, segment boundaries or lengths.
    (h/'legacy.json').write_text(json.dumps(old,separators=(',',':')))
    print('L-MANIFEST',(h/'legacy.json').stat().st_size)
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
rules,=[f.options.Extensions[n.nas_file].rules for f in ds.file if f.options.HasExtension(n.nas_file)]
msgs={fd.package+'.'+m.name:m for fd in ds.file if fd.name in files for m in fd.message_type}
norm=get(h,'norm.json')
for name,m in msgs.items():
    for f in m.field:
        f.ClearField('options')
        f.options.Extensions[n.nas].ParseFromString(bytes.fromhex(norm.pop(name+'.'+f.name)))
assert not norm and len(rules)==823 and not any(r.HasField('placement') for r in rules)
(out/'native.pb').write_bytes(ds.SerializeToString(deterministic=True))
def flatten(steps):
    for s in steps:
        if s.steps:yield from flatten(s.steps)
        elif s.field:yield s.field
layouts={r.element_layout.element_message:list(flatten(r.element_layout.steps)) for r in rules if r.HasField('element_layout')}
def blocks(owner):
    m=msgs[owner];names={f.name:f for f in m.field}
    seq=layouts.get(owner,list(names));result=[]
    for key in seq:
        f=names[key]
        block=m.oneof_decl[f.oneof_index].name if f.HasField('oneof_index') and not f.proto3_optional else key
        if result and result[-1][0]==block:result[-1][1].append(f)
        else:result.append((block,[f]))
    return result
def split(seq):
    chunks=[];end=None
    for name,group in seq:
        assert len(group)==1
        f=group[0];a=f.options.Extensions[n.nas]
        start=(a.bit_octet-1)*8+8-a.bit_msb if a.bit_octet and a.bit_width else None
        if start is not None and end==start and start%8:chunks[-1].append(f)
        else:chunks.append([f])
        end=start+a.bit_width if start is not None else None
    return chunks
def export():
    rows=[['owner','order','anchor','segment','fields','tags','prefix_bits','legacy_rule']]
    norm=get(h,'norm.json')
    for pos,owner,anchor,header,notes in json.loads((h/'legacy.json').read_text()):
        r=text_format.Parse(header,n.NasRuleDefinition())
        p=r.placement;p.kind=n.NAS_PLACEMENT_KIND_TRAILER_AFTER_BLOCK;p.after_block=anchor
        seq=blocks(owner)
        at,=[i for i,(b,_) in enumerate(seq) if b==anchor]
        chunks=split(seq[at+1:])
        assert chunks
        if notes:assert len(chunks)==1
        for i,chunk in enumerate(chunks,1):
            s=p.segments.add(segment=i)
            if notes:s.notes=notes[0]
            for f in chunk:
                a=f.options.Extensions[n.nas]
                assert not a.placement_rule_id
                s.fields.add(message=owner,field=f.name)
                a.variable_position=True;a.placement_rule_id=r.id
                norm[owner+'.'+f.name]=a.SerializeToString(deterministic=True).hex()
            rows.append([owner.split('.')[-1],'layout' if owner in layouts else 'declaration',anchor,i,'|'.join(f.name for f in chunk),
                         '|'.join(str(f.number) for f in chunk),sum(f.options.Extensions[n.nas].bit_width for f in chunk),r.id])
        rules.insert(pos,r)
    assert len(rows)==25 and len(rules)==833
    with (out/'recovery.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
    for row in rows:print('L-ROW',','.join(map(str,row)))
    (out/'go.pb').write_bytes(ds.SerializeToString(deterministic=True))
    return norm
norm=export()
# The next reads are oracles only.
base=dp.FileDescriptorSet.FromString((j/'gen/go.pb').read_bytes())
ref,=[f.options.Extensions[n.nas_file].rules for f in base.file if f.options.HasExtension(n.nas_file)]
assert list(ref)==list(rules),[(a.id,b.id) for a,b in zip(ref,rules) if a!=b][:10]
assert norm==get(j,'norm.json'),[k for k,v in get(j,'norm.json').items() if norm[k]!=v][:15]
a,b=[get(p,'result.json') for p in (h,j)]
assert a[:3]==b[:3] and a[4:]==b[4:]
assert stubs(h)==stubs(root/'R')
print('L-EQUAL',len(stubs(h)),len(norm),len(rules),sum(x!=get(j,'norm.json')[k] for k,x in []))
