"""Issue actual definition requests, then check the target token and location."""
import ast, json, os, re, shutil, subprocess, sys
from pathlib import Path
from collections import Counter
from urllib.parse import urlsplit, unquote
from google.protobuf.descriptor_pb2 import FileDescriptorSet

# Definition client adapted from nas-defaults/navigate.py at 989bdcee45.

class Client:
    def __init__(self,path,cmd):
        self.p=subprocess.Popen(cmd,cwd=path,stdin=subprocess.PIPE,stdout=subprocess.PIPE)
        self.n=0
        self.ask('initialize',dict(processId=os.getpid(),rootUri=path.as_uri(),rootPath=str(path),workspaceFolders=[dict(uri=path.as_uri(),name='audit')],capabilities={'textDocument':{'definition':{'linkSupport':True}}}))
        self.send(method='initialized',params={})
    def send(self,**obj):
        body=json.dumps(dict(jsonrpc='2.0',**obj)).encode()
        self.p.stdin.write(('Content-Length: %d\r\n\r\n'%len(body)).encode()+body)
        self.p.stdin.flush()
    def ask(self,m,p):
        self.n+=1
        self.send(method=m,params=p,id=self.n)
        while True:
            size=0
            while True:
                h=self.p.stdout.readline()
                assert h
                if not h.strip(): break
                if h.lower().startswith(b'content-length:'): size=int(h.split(b':')[1])
            r=json.loads(self.p.stdout.read(size))
            if 'method' in r:
                if 'id' in r: self.send(id=r['id'],result=[{}]*len(r['params']['items']) if r['method']=='workspace/configuration' else None)
                continue
            assert r['id']==self.n
            return r
    def opens(self,path,lang):
        self.send(method='textDocument/didOpen',params={'textDocument':dict(uri=path.as_uri(),languageId=lang,version=1,text=path.read_text())})
    def check(self,path,line,col,target,symbol,row):
        v=self.ask('textDocument/definition',dict(textDocument=dict(uri=path.as_uri()),position=dict(line=line,character=col)))
        if 'error' in v: return 'error'
        found=v['result']
        if not found: return 'none'
        for r in found if isinstance(found,list) else [found]:
            loc=r.get('targetSelectionRange',r.get('range'))['start']
            p=Path(unquote(urlsplit(r.get('targetUri',r.get('uri'))).path))
            if target!=p: continue
            i=loc['line']
            if row!=None and i!=row: continue
            if re.match(r'\b'+symbol+r'\b',cache[p][i][loc['character']:]): return 'hit'
        return 'other'
    def close(self):
        self.ask('shutdown',None)
        self.send(method='exit',params=None)
        self.p.stdin.close()
        try: self.p.wait(timeout=5)
        except subprocess.TimeoutExpired:
            self.p.terminate()
            self.p.wait(timeout=10)

cache={}
def py(root,k):
    path=root/'gen'
    from google.protobuf.descriptor_pb2 import FileDescriptorSet
    owners={(fd.name,m.name) for fd in FileDescriptorSet.FromString((path/'all.pb').read_bytes()).file for m in fd.message_type}
    lines=[]; queries=[]
    for n in files:
        mod=n[:-6]+'_pb2'
        stub=path/(mod+'.pyi')
        cache[stub]=stub.read_text().splitlines()
        lines.append('import '+mod)
        for obj in ast.parse(stub.read_text()).body:
            if not isinstance(obj,ast.ClassDef): continue
            owner=obj.name
            names={d.target.id:d.lineno-1 for d in obj.body if isinstance(d,ast.AnnAssign) and isinstance(d.target,ast.Name)}
            members=[r['field'] for r in fields if r['owner']==owner]
            if (n,owner) not in owners: continue
            line='v'+str(len(lines))+' = '+mod+'.'+owner+'()'
            queries.append(('class',len(lines),line.index('.'+owner)+1,stub,owner,obj.lineno-1))
            lines.append(line)
            for f in members:
                if f=='for':
                    assert owner=='FiveGsRegistrationType' and f not in names
                    continue
                expr=line.split()[0]+'.'+f
                queries.append(('field',len(lines),expr.index('.')+1,stub,f,names[f]))
                lines.append(expr)
    shared=path/'common/types_pb2.pyi'
    cache[shared]=shared.read_text().splitlines()
    rows={obj.name:next(d.lineno-1 for d in obj.body if isinstance(d,ast.AnnAssign) and d.target.id=='value')
          for obj in ast.parse(shared.read_text()).body if isinstance(obj,ast.ClassDef)}
    for fd in files.values():
        for msg in fd.message_type:
            for f in msg.field:
                wrapper=f.type_name.split('.')[-1]
                if wrapper not in rows or f.name=='for': continue
                expr=fd.name[:-6]+'_pb2.'+msg.name+'().'+f.name+'.value'
                queries.append(('value',len(lines),expr.rindex('.')+1,shared,'value',rows[wrapper]))
                lines.append(expr)
    assert len(queries)==474+1972+462,len(queries)
    shim=path/'access.py'
    shim.write_text('from nas_5gmm_ies_pb2 import FiveGsRegistrationType\ndef get_for(x: FiveGsRegistrationType) -> bool:\n    return getattr(x, "for").value\n')
    cache[shim]=shim.read_text().splitlines()
    subprocess.run([sys.executable,'-c','from access import *; x=FiveGsRegistrationType(); assert get_for(x) is False; getattr(x,"for").value=True; assert get_for(x) is True'],check=True,cwd=path)
    try: compile("x.for","probe.py","exec")
    except SyntaxError: pass
    else: raise AssertionError()
    lines.append('import access')
    queries.append(('shim',len(lines),7,shim,'get_for',1))
    lines.append('access.get_for(nas_5gmm_ies_pb2.FiveGsRegistrationType())')
    q=path/'probe.py'
    q.write_text('\n'.join(lines)+'\n')
    c=Client(path,['pyright-langserver','--stdio'])
    c.opens(q,'python')
    counts=Counter()
    for typ,*v in queries:
        result=c.check(q,*v)
        if result!='hit' and counts[typ+'-'+result]<2: print('MISS',k,typ,v,result)
        counts[typ+'-'+result]+=1
    c.close()
    print('LSP',k,'pyright',dict(counts),flush=True)
    assert counts['class-hit']==474 and counts['field-hit']==1972 and counts['shim-hit']==1 and counts['value-hit']==462

def buf(root,k):
    path=root/'buf-work'
    shutil.copytree(root/'src',path)
    (path/'buf.yaml').write_text('version: v2\nmodules:\n  - path: .\n')
    types={}
    enums=set()
    for p in path.rglob('*.proto'):
        if str(p.relative_to(path)) not in files and p.name not in ('types.proto','nas_rc1.proto'):
            continue
        cache[p]=p.read_text().splitlines()
        for i,line in enumerate(cache[p]):
            m=re.match(r'\s*(?:message|enum) (\w+) \{',line)
            if m and 'enum ' in line: enums.add(m[1])
            if m: types[m[1]]=(p,i)
    c=Client(path,['buf','lsp','serve'])
    counts=Counter()
    for n in files:
        print("BUF",k,n,flush=True)
        p=path/n
        c.opens(p,'protobuf')
        def test(group,col,sym,tgt=path/'nas_rc1.proto',idx=None):
            result=c.check(p,i,col,tgt,sym,idx)
            counts[group+'-'+result]+=1
        for i,line in enumerate(cache[p]):
            m=re.match(r'^\s+(?:optional |repeated )?(\w+) \w+ = \d+\b',line)
            if m and m[1] in types:
                tgt,idx=types[m[1]]
                test('wrapper' if tgt.parent.name == 'common' else 'enum' if m[1] in enums else 'type',m.start(1),m[1],tgt,idx)
            for ext in re.finditer(r'\((M|O|C|SEND|COMPONENT)\)',line):
                test('extension',ext.start(1),ext[1])
    c.close()
    print('LSP',k,'buf',dict(counts),flush=True)
    assert counts['wrapper-hit']==463 and counts['type-hit']==761 and counts['extension-hit']==1536 and counts['enum-hit']==258
    assert all(x.endswith('-hit') for x in counts)


if __name__ == '__main__':
    root=Path(sys.argv[1]).resolve()
    files={}
    fields=[]
    for fd in FileDescriptorSet.FromString((root/'gen/all.pb').read_bytes()).file:
        if not fd.name.startswith('nas_') or fd.name in ('nas_rc1.proto','nas_format.proto','nas_rules.proto'):
            continue
        files[fd.name]=fd
        for m in fd.message_type:
            fields.extend(dict(owner=m.name,field=f.name) for f in m.field)
    assert len(fields)==1973
    py(root,root.name)
    buf(root,root.name)
