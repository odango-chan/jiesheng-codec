"""Issue actual definition requests, then check the target token and location."""
import ast, json, os, re, shutil, subprocess, sys
from pathlib import Path
from collections import Counter
from urllib.parse import urlsplit, unquote
from compare import files, fields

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
    assert len(queries)==2390,len(queries)
    shim=path/'access.py'
    shim.write_text('from nas_5gmm_ies_pb2 import FiveGsRegistrationType\ndef get_for(x: FiveGsRegistrationType) -> bool:\n    return getattr(x, "for")\n')
    cache[shim]=shim.read_text().splitlines()
    subprocess.run([sys.executable,'-c','from access import *; x=FiveGsRegistrationType(); assert get_for(x) is False; setattr(x,"for",True); assert get_for(x) is True'],check=True,cwd=path)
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
    print('LSP',root.name,'pyright',dict(counts),flush=True)
    assert counts['class-hit']==461 and counts['field-hit']==1929 and counts['shim-hit']==1

def buf(root,k):
    path=root/'buf-work'
    shutil.copytree(root/'schema',path)
    shutil.copytree(root/'nascodec',path/'nascodec')
    (path/'buf.yaml').write_text('version: v2\nmodules:\n  - path: .\n')
    types={}
    for p in path.glob('*.proto'):
        cache[p]=p.read_text().splitlines()
        for i,line in enumerate(cache[p]):
            m=re.match(r'message (\w+) \{',line)
            if m: types[m[1]]=(p,i)
    c=Client(path,['buf','lsp','serve'])
    counts=Counter()
    for n in files:
        print("BUF",k,n,flush=True)
        p=path/n
        c.opens(p,'protobuf')
        def test(group,col,sym,tgt=path/'nas_compact.proto',idx=None):
            result=c.check(p,i,col,tgt,sym,idx)
            counts[group+'-'+result]+=1
        for i,line in enumerate(cache[p]):
            m=re.match(r'^\s+(?:optional |repeated )?(\w+) \w+ = \d+(?: \[|;)',line)
            if m and m[1] in types:
                tgt,idx=types[m[1]]
                test('site' if re.search(r'form: |\(NAS\.[MCO]\)(?:\.| = )(?!INNER)[A-Z]',line) else 'type',m.start(1),m[1],tgt,idx)
            if k in 'XYZKGHIJLM':
                lib=path/'nas_compact.proto'
                def exact(group,match,src,marker):
                    first=cache[src].index(marker)
                    row=next(j for j,ln in enumerate(cache[src]) if j>first and ' '+match[1]+' = ' in ln)
                    test(group,match.start(1),match[1],src,row)
                for hit in re.finditer(r'\b([LD]_[A-Z0-9_]+)\b',line):
                    exact('symbol',hit,lib,'  enum Key {')
                for hit in re.finditer(r'\(NAS.DEFAULTS\)\.(\w+)',line):
                    exact('default',hit,lib,'message Defaults {')
                if k=='Z' and '(NAS.BIND)' in line:
                    for hit in re.finditer(r'(?:\.| )((?:key|source))(?:: | = )',line):
                        exact('binding',hit,lib,'message Binding {')
            for option in re.finditer(r'\(wirep\.(\w+)\)',line):
                target=path/'wire_p.proto'
                idx,=[j for j,ln in enumerate(cache[target]) if ' '+option[1]+' = 583' in ln]
                test('wirep',option.start(1),option[1],target,idx)
            public=re.search(r'\((BITS|WIRE|SIZE)\)',line)
            if public:
                lib=path/'nas_scalar.proto'
                test('public',public.start(1),public[1],lib)
                if k in 'XYZKGHIJLM':
                    for param in re.compile(r'(?:\.| )([a-z]\w*)(?:: | = )').finditer(line.split(', (NAS.')[0].split(', (wirep.')[0],public.end()):
                        exact('parameter',param,lib,'message Size {' if public[1]=='SIZE' else 'message WireSpec {')
                else:
                    for param in re.finditer(r'\b([a-z]\w*): ',line):
                        test('parameter',param.start(1),param[1],lib)
            if '(NAS.' not in line: continue
            if '(NAS.SELECT)' in line:
                for a in re.finditer(r'\b([a-z]\w*): ',line):
                    lib=path/'nas_compact.proto'
                    start=cache[lib].index('message Selection {')
                    idx=next(j for j,ln in enumerate(cache[lib]) if j>start and ' '+a[1]+' = ' in ln)
                    test('select',a.start(1),a[1],lib,idx)
            anchor=re.search(r'\(NAS.PACK\) = (LOW|HIGH)',line)
            if anchor: test('pack',anchor.start(1),anchor[1])
            for ext in re.finditer(r'\(NAS\.(\w+)\)',line):
                test('extension',ext.start(1),ext[1])
            if '(NAS.F)' in line or any(t in line for t in ('(NAS.M)', '(NAS.O)', '(NAS.C)')):
                for a in re.finditer(r'(?:\)\.|\s)([a-z]\w*)(?:: |\s+= )',line.split('[(NAS.')[1].split(', (SIZE)')[0] if '[(NAS.' in line else ''):
                    test('key',line.index('[(NAS.')+6+a.start(1),a[1])
            form=re.search(r'(?:form: |\(NAS\.[MCO]\)(?:\.| = ))([A-Z][A-Z_4]+|V)\b',line)
            if form and form[1]!='INNER': test('form',form.start(1),form[1])
    if k in 'GHIJLM':
        p=path/'nas_links.proto'
        c.opens(p,'protobuf')
        lib=path/'nas_compact.proto'
        for i,line in enumerate(cache[p]):
            m=re.search(r'key: ([A-Za-z_]\w*)',line)
            if m: exact('row',m,lib,'  enum Key {')
        assert counts['row-hit']==(618 if k=='M' else 823 if k=='L' else 833) and counts['symbol-hit']==0
    c.close()
    print('LSP',root.name,'buf',dict(counts),flush=True)
    if root.name=='typed-p':assert counts['wirep-hit']==17,counts
    if k=='K': assert counts['symbol-hit']==119 and counts['default-hit']==4
    if k in 'YZ': assert counts['symbol-hit']==101 and counts['default-hit']==4
    if k=='V': assert counts['public-hit']==446 and counts['select-hit']>0
    if k in 'US': assert counts['public-hit']==344
    assert counts['pack-hit']==55 and counts['site-hit']==427 and all(x.endswith('-hit') for x in counts)
if __name__=='__main__':
    for k in (sys.argv[3] if len(sys.argv)>3 else ('RABC' if sys.argv[2]=='py' else 'ABC')):
        globals()[sys.argv[2]](Path(sys.argv[1]).resolve()/k,k)
        if k=='M':
            globals()[sys.argv[2]](Path(sys.argv[1]).resolve()/'typed-p',k)
