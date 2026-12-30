"""Generated source index. Test exact definition locations in actual Python stubs."""
import sys,ast,csv
from pathlib import Path
from collections import Counter
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from relation_lsp import Client,cache,files
out=Path(sys.argv[1]).resolve()/'I/gen'
models={};lines=[];requests=[]
for fd in FileDescriptorSet.FromString((out/'all.pb').read_bytes()).file:
    if fd.name not in files:continue
    mod=fd.name[:-6]+'_pb2'
    stub=out/(mod+'.pyi')
    cache[stub]=stub.read_text().splitlines()
    lines.append('import '+mod)
    classes={x.name:x for x in ast.parse(stub.read_text()).body if isinstance(x,ast.ClassDef)}
    for msg in fd.message_type:
        fields={x.target.id:x.lineno-1 for x in classes[msg.name].body if isinstance(x,ast.AnnAssign) and isinstance(x.target,ast.Name)}
        models[msg.name]=(mod,stub,msg,fields)
def link(group,owner,field):
    mod,stub,msg,fields=models[owner]
    s=mod+'.'+owner+'().'
    requests.append((group,len(lines),len(s),stub,field,fields[field]))
    lines.append(s+field)
with (out/'sources.csv').open() as fp:
    for row in csv.DictReader(fp):
        owner,group=row['choice'].split('.')
        lines.append('# '+row['choice']+' via '+row['evidence'])
        src,k=row['resolved'].split('.')
        if k!='$octet':link('source',src,k)
        msg=models[owner][2]
        for f in msg.field:
            if f.HasField('oneof_index') and msg.oneof_decl[f.oneof_index].name==group:
                link('residual' if str(f.number)==row['fallback_tag'] else 'member',owner,f.name)
p=out/'open_navigation.py'
p.write_text('\n'.join(lines)+'\n')
cli=Client(out,['pyright-langserver','--stdio']);cli.opens(p,'python')
hits=Counter()
for t,*q in requests:
    ret=cli.check(p,*q)
    if ret!='hit':print('MISS-H',t,q,ret)
    hits[t+'-'+ret]+=1
cli.close()
print('I-NAV',hits)
assert hits=={'source-hit':34,'member-hit':149,'residual-hit':5}
