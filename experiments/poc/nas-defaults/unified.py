"""One author input for scoped member mappings and dispositions."""
import sys,csv,json,re,shutil,subprocess,importlib,ast
from collections import Counter,defaultdict
from pathlib import Path
import registry as reg
from compare import files
P='ca.protocol.nas.v1.'
def migrate(path):
    g=path/'I';h=path/'J';root=h/'schema'
    shutil.copytree(g/'schema',root);shutil.copytree(g/'nascodec',h/'nascodec')
    removed=0
    for file in files:
        z,n=re.subn(r' code: (?:0x[\da-fA-F]+|\d+)\b','',(g/(file+'.in')).read_text())
        removed+=n
        (h/(file+'.in')).write_text(z)
    assert removed==6,removed
    p=root/'nas_compact.proto'
    z=re.sub(r'optional uint32 code = (\d+);',r'reserved \1;',p.read_text())
    assert not re.search(r'\bcode\s*=',z)
    p.write_text(z)
    # Migration reads I's two inputs. Subsequent load reads J only.
    src=(g/'registry.in').read_text()
    groups=defaultdict(list)
    for r in csv.DictReader((g/'gen/sources.csv').open()):
        groups[r['choice'].split('.')[0]].append(r['choice'])
    tables={}
    for line in re.findall(r'^domain (.*)$',src,re.M):
        name,*props=line.split()
        tables[name]=props
    for row in list(csv.reader(Path(__file__).with_name('actions.csv').open()))[1:]:
        name=single(groups[row[0]])
        tables.setdefault(name,[]).append('on='+':'.join(row[1:]))
    print('J-SHAPE',len(tables),sum(map(len,tables.values())),flush=True)
    body=re.sub(r'^domain .*\n','',src,flags=re.M)
    def write(compact):
        return body+''.join('domain '+name+' '+' '.join(pack(p) if compact else p for p in props)+'\n' for name,props in sorted(tables.items()))
    (h/'registry.in').write_text(write(True))
    print('J-RANGE',len(write(False).encode())-len(write(True).encode()))
    compile_j(h)
    old=list(csv.reader(Path(__file__).with_name('actions.csv').open()))
    new=list(csv.reader((h/'gen/actions.csv').open()))
    assert old[0]==new[0] and sorted(old[1:])==sorted(new[1:])
    print('J-ACTION-EQUAL',len(new)-1)
def pack(p):
    if not p.startswith('map='):return p
    items=[tuple(map(int,x.split(':'))) for x in p[4:].split(',')]
    groups=[]
    for t,k in items:
        if groups and groups[-1][-1]==(t-1,k-1):groups[-1].append((t,k))
        else:groups.append([(t,k)])
    parts=[]
    for g in groups:
        if len(g)>=3:parts.append(f'{g[0][0]}-{g[-1][0]}:{g[0][1]}')
        else:parts.extend(f'{t}:{k}' for t,k in g)
    return 'map='+','.join(parts)
def expand(v):
    for x in v.split(','):
        t,k=x.split(':')
        lo,sep,hi=t.partition('-')
        a=int(lo);b=int(hi) if sep else a
        if not 0<a<=b or b-a>255:raise ValueError(t)
        for tag in range(a,b+1):yield tag,int(k)+tag-a
def compile_j(h):
    root=h/'schema';path=h.parent;g=path/'I'
    src=(h/'registry.in').read_text()
    domains=re.findall(r'^domain (.*)$',src,re.M)
    reg.generate(re.sub(r'^domain .*\n','',src,flags=re.M),root)
    with (root/'nas_links.proto').open('a') as fp:
        fp.write('''message ObjectRow { required uint32 member = 1; required uint32 key = 2; }
message Disposition {
  required string predicate = 1;
  required string classification = 2;
  required string boundary = 3;
  required string send = 4;
  required string receive = 5;
  required string clause = 6;
}
message Domain {
  required string group = 1;
  optional string type = 2;
  repeated ObjectRow rows = 3;
  optional uint32 otherwise = 4;
  optional bool embedded = 5;
  repeated Disposition actions = 6;
}
extend google.protobuf.FileOptions { repeated Domain DOMAIN = 58207; }
''')
        for expr in domains:
            name,*props=expr.split()
            row='option (DOMAIN) = { group: "'+name+'"'
            for prop in props:
                k,v=prop.split('=')
                if k=='map':
                    for t,code in expand(v):
                        row+=f' rows: {{ member: {t} key: {code} }}'
                elif k=='on':
                    a=v.split(':')
                    assert len(a)==6
                    row+=' actions: { '+' '.join(label+': '+json.dumps(x) for label,x in zip('predicate classification boundary send receive clause'.split(),a))+' }'
                else:row+=' '+k+': '+(json.dumps(v) if k=='type' else v)
            fp.write(row+' };\n')
    out=h/'gen';out.mkdir()
    inputs=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
    subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
                    '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*inputs],cwd=root,check=True)
    def sizes(t):
        sources=sum((t/(f+'.in')).stat().st_size for f in files)
        return sources,(t/'registry.in').stat().st_size,sources+(t/'registry.in').stat().st_size,sum(p.stat().st_size for p in (t/'schema').glob('*.proto')),(t/'gen/all.pb').stat().st_size
    if h.name=='M':
        print('M-COST',sizes(path/'L'),sizes(h),flush=True)
        return
    if h.name in ('L','T'):
        print('L-COST',sizes(path/'J'),sizes(h),flush=True)
        subprocess.run([sys.executable,'-u',str(Path(__file__).with_name('registry.py')),str(out),'L'],check=True)
        return
    print('J-COST',sizes(g),sizes(h),flush=True)
    print('J-DOMAINS',domains)
    subprocess.run([sys.executable,'-u',str(Path(__file__).with_name('registry.py')),str(out),'J'],check=True)
    def data(k,f):return json.loads((path/k/'gen'/f).read_text())
    def stubs(k):
        return {(n,node.name):ast.dump(node) for n in files for node in ast.parse((path/k/'gen'/(n[:-6]+'_pb2.pyi')).read_text()).body if isinstance(node,ast.ClassDef)}
    for item in ('bits.json','norm.json','result.json'):
        assert data('J',item)==data('I',item),item
    assert stubs('R')==stubs('J')
    print('J-EQUAL',len(stubs('J')),len(data('J','norm.json')))
def single(values):
    if len(values)!=1:raise ValueError(str(values))
    return next(iter(values))
def verify(groups,domain,fields,keys,facts,plan,out):
    rows=[['group','domain','class','bound','send','receive','clause']]
    seen=set()
    for name,a in sorted(domain.items()):
        for r in a.actions:
            assert (name,r.predicate) not in seen
            seen.add((name,r.predicate))
            assert all((r.predicate,r.classification,r.boundary,r.send,r.receive,r.clause))
            if r.receive=='skip':assert r.boundary in ('shape','octet','L8','L16','directional','parameter','rule')
            if r.classification=='reserved':assert r.send=='deny'
            rows.append([name.split('.')[0],r.predicate,r.classification,r.boundary,r.send,r.receive,r.clause])
    with (out/'actions.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
    typed=defaultdict(list);audit=[]
    for name,t,field,selector,v,origin in facts:
        owner=name.split('.')[0]
        f=groups[name].containing_type.fields_by_name[field]
        if owner in ('LpWuspsAssistanceInformationType','Type6IeContainerEntry'):
            plan[(P+owner,field)]['code']=v
            print('J-SINGLE',owner,t,field,v)
        elif origin!='set':continue
        typ=f.message_type.full_name if f.message_type else f.enum_type.full_name if f.enum_type else 'scalar'+str(f.type)
        if origin=='set':typed[typ].append(v)
        audit.append((name,t,field,v,origin,typ))
    assert len(audit)==59
    counts=Counter(len(v) for v in typed.values())
    print('J-TYPE',counts,len(typed))
    lines=[['choice','tag','field','key','origin','type','type_keys','all_type_uses']]
    usages=Counter(f.message_type.full_name if f.message_type else f.enum_type.full_name if f.enum_type else 'scalar'+str(f.type) for f in fields.values())
    for name,t,field,v,origin,typ in audit:
        lines.append([name,t,field,v,origin,typ.removeprefix(P),'|'.join(map(str,typed[typ])) if origin=='set' else '',usages[typ]])
    for line in lines:print('J-MAP',','.join(map(str,line)))
    with (out/'maps.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(lines)
    for bad in ['5-3:1','0:1','1-999:1']:
        try:list(expand(bad))
        except ValueError:pass
        else:raise AssertionError(bad)
if __name__=='__main__':migrate(Path(sys.argv[1]).resolve())
