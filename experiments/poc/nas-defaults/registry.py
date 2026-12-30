"""Migrate K once. Regenerate the index from a single annotated Registry input.
Resolve G using compiled descriptors only. Never use summaries as evidence.
"""
import re,sys,csv,json,shutil,subprocess,ast,importlib
from pathlib import Path
from collections import Counter,defaultdict
import bindings as b
import compare as base
import packed

def symbol(rid,kind):
    if kind in ('DELEGATED_STRUCTURE','ELEMENT_LAYOUT'):
        return b.symbol(rid,kind=='ELEMENT_LAYOUT')
    return kind+'_'+rid[2:].replace('-','_')

def catalog(pairs):
    names={}
    for rid,kind in pairs:
        key=symbol(rid,kind)
        if rid in names or key in names.values(): raise ValueError(rid)
        names[rid]=key
    assert len(names)==833
    rank=sorted(names.values(),key=lambda x:(not x.startswith(('D_','L_')),x))
    return names,{k:i for i,k in enumerate(rank,1)}

def generate(src,root):
    # "target" is an authoring-only extension of a Registry row in .in.
    uses=defaultdict(list)
    def take(m):
        uses[m[1]].extend(re.findall(r'target: "([^"]+)"',m[2]))
        return '    id: "'+m[1]+'"'
    raw=re.sub(r'^    id: "([^"]+)"((?:\n    target: "[^"]+")*)$',take,src,flags=re.M)
    (root/'nas_rules.proto').write_text(raw)
    pairs=re.findall(r'^    id: "([^"]+)"\n    kind: NAS_RULE_KIND_(\w+)$',raw,flags=re.M)
    names,rank=catalog(pairs)
    assert set(uses)==set(names)
    compact=root/'nas_compact.proto'
    block='  enum Key {\n    NO_RULE = 0;\n'+''.join(f'    {k} = {v};\n' for k,v in rank.items())+'  }'
    compact.write_text(re.sub(r'  enum Key \{[\s\S]*?\n  \}',lambda m:block,compact.read_text(),count=1))
    links='''syntax = "proto2";
package NAS;
import "google/protobuf/descriptor.proto";
import "nas_compact.proto";
message RuleRow {
  required Rules.Key key = 1;
  repeated string target = 2;
}
extend google.protobuf.FileOptions {
  repeated RuleRow ROW = 58206;
}
'''
    for rid,key in names.items():
        links+='option (ROW) = { key: '+key+''.join(' target: "'+t+'"' for t in uses[rid])+' };\n'
    (root/'nas_links.proto').write_text(links)

def migrate(path):
    tree=path/'G'
    tree.mkdir()
    for name in ('schema','nascodec'): shutil.copytree(path/'K'/name,tree/name)
    root=tree/'schema'
    raw=(root/'nas_rules.proto').read_text()
    ids={symbol(r,k):r for r,k in re.findall(r'^    id: "([^"]+)"\n    kind: NAS_RULE_KIND_(\w+)$',raw,flags=re.M)}
    targets=defaultdict(list)
    removed=Counter()
    with (path/'K/decl.csv').open() as fp: rows=list(csv.DictReader(fp))
    lookup={}
    for row in rows:
        old=row['decl']
        def peel(m):
            if m[1]:
                if m[1].startswith('L_') and old.startswith('repeated '):
                    removed['repeat']+=1
                else:
                    targets[ids[m[1]]].append(row['owner']+'#'+str(row['tag']))
                return ''
            removed[m[2]]+=1
            return ''
        s=re.sub(r'(?:,? \(NAS.BIND\) = | bind: |\(NAS.BIND\) = )([DL]_\w+)| (length|tail|check|width|count): "R-[^"]+"',peel,old)
        s=s.replace(' [, ',' [').replace(' []','').replace('{ }','{}')
        if s!=old:
            lookup[row['owner'],row['field']]=(old,s)
            row['decl']=s
    print('PEEL',len(lookup),removed)
    with (tree/'decl.csv').open('w') as fp:
        writer=csv.DictWriter(fp,fieldnames=rows[0])
        writer.writeheader()
        writer.writerows(rows)
    for file in base.files:
        p=root/file
        def rewrite(m):
            body=m[0]
            for site in list(lookup):
                if site[0]!=m[1]: continue
                a,z=lookup.pop(site)
                assert body.count(a)==1
                body=body.replace(a,z)
            def default(t):
                targets[ids[t[1]]].append(m[1]+'#*')
                return ''
            return re.sub(r'^  option \(NAS.DEFAULTS\).bind = (\w+);\n',default,body,flags=re.M)
        p.write_text(re.sub(r'^message (\w+) \{[\s\S]*?^\}',rewrite,p.read_text(),flags=re.M))
    assert not lookup and sum(map(len,targets.values()))==118
    src=re.sub(r'^    id: "([^"]+)"$',lambda m:m[0]+''.join('\n    target: "'+v+'"' for v in targets.get(m[1],[])),raw,flags=re.M)
    (tree/'registry.in').write_text(src)
    generate(src,root)
    assert raw==(root/'nas_rules.proto').read_text()
    lens=sorted(len(r['decl']) for r in rows)
    defaults=sum(len(x.strip()) for file in base.files for x in (root/file).read_text().splitlines() if 'option (NAS.DEFAULTS)' in x)
    added=len(src.encode())-len(raw.encode())
    print('COSTS G',sum(lens),defaults,sum(lens)+defaults+2674,added,sum(lens)+defaults+2674+added,
          sum(p.stat().st_size for p in root.glob('*.proto')),lens[(95*len(rows)+99)//100-1],
          sum(n>120 for n in lens),sum(' [' not in r['decl'] for r in rows),
          sum(len(re.findall(r'\([\w.]+\)',r['decl'])) for r in rows))

def inspect(out):
    sys.path.insert(0,str(out))
    import nas_compact_pb2 as c,nas_rules_pb2,nas_links_pb2 as l
    from nascodec.v1 import nas_options_pb2 as n
    rules=nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules
    labels={r.id:n.NasRuleKind.Name(r.kind).removeprefix('NAS_RULE_KIND_') for r in rules}
    names,rank=catalog(labels.items())
    assert len(rules)==len(labels)==833
    assert dict(c.Rules.Key.items())==dict(rank,NO_RULE=0)
    fields={m.name+'#'+str(f.number):f for fn in base.files
            for m in importlib.import_module(fn[:-6]+'_pb2').DESCRIPTOR.message_types_by_name.values() for f in m.fields}
    assert len(fields)==1930
    table={v:k for k,v in names.items()}
    rows=l.DESCRIPTOR.GetOptions().Extensions[l.ROW]
    assert len(rows)==833 and {r.key for r in rows}==set(rank.values())
    sites={}
    for row in rows:
        for t in row.target:
            assert t not in sites and (t in fields or t.endswith('#*') and t[:-1]+'1' in fields)
            sites[t]=row.key
    assert len(sites)==118
    class Resolve(b.Resolve):
        def __init__(self):
            super().__init__(out,'X')
            self.k='K'
            self.flag='G'
            self.targets_seen=set()
            self.added=Counter()
        def __call__(self,o,c,f):
            key=f.containing_type.full_name,f.name
            owner=f.containing_type.name+'#'
            t=owner+str(f.number)
            if t not in sites: t=owner+'*'
            opt=b.dp.FieldOptions()
            opt.CopyFrom(o)
            slot=next((opt.Extensions[e] for e in (c.M,c.C,c.O) if o.HasExtension(e)),None)
            assert not o.HasExtension(c.BIND)
            if slot is not None:
                assert not slot.HasField('bind')
                for p,v in self.idx.get(key,{}).items():
                    assert not slot.HasField(p)
                    setattr(slot,p,v)
                    self.added[p]+=1
                if f.label==f.LABEL_REPEATED and f.message_type and not getattr(slot,'decode_only',False):
                    slot.bind=rank[names[self.layouts[f.message_type.full_name]]]
                    self.added['repeat']+=1
            if t in sites:
                self.targets_seen.add(t)
                if slot is None: opt.Extensions[c.BIND]=sites[t]
                else:
                    assert not slot.HasField('bind')
                    slot.bind=sites[t]
            return super().__call__(opt,c,f)
    res=Resolve()
    packed.inspect(out,'G',res)
    assert res.targets_seen==set(sites)
    print('JOINED G',res.audit,res.added)
    norm=json.loads((out/'norm.json').read_text())
    direct=defaultdict(list)
    def walk(x,dest):
        for d,v in x.ListFields():
            vals=v if d.label==d.LABEL_REPEATED else [v]
            for a in vals:
                if d.message_type: walk(a,dest)
                elif d.name.endswith('_rule_id') and a:
                    assert a in names,a
                    dest.append((d.name.removesuffix('_rule_id'),a))
    for fn,h in norm.items():
        refs=[]
        walk(n.NasFieldMetadata.FromString(bytes.fromhex(h)),refs)
        for p,rid in refs: direct[rid].append(fn.split('v1.')[-1]+'@'+p)
    edges=[]
    with (out/'registry.csv').open('w') as fp:
        w=csv.writer(fp,lineterminator='\n')
        w.writerow(['id','kind','readiness','key','v8_number','extra_targets','field_metadata','outgoing'])
        for r in rules:
            k=labels[r.id].lower()
            prop={'conditional':'condition','delegated_structure':'delegated'}.get(k,k)
            assert r.HasField(prop)
            refs=[]
            walk(r,refs)
            edges.extend((r.id,p,t) for p,t in refs)
            for p,t in refs: assert labels[t]==('CONDITIONAL' if p=='condition' else p.upper())
            key=names[r.id]
            rec=[r.id,labels[r.id],n.NasRuleReadiness.Name(r.readiness).removeprefix('NAS_RULE_READINESS_'),key,rank[key],
                 '|'.join(t for t,v in sites.items() if v==rank[key]),'|'.join(sorted(direct[r.id])),'|'.join(p+'='+a for p,a in refs)]
            w.writerow(rec)
            print('REGROW',','.join(map(str,rec)))
    print('REGISTRY',len(names),len(edges),len(set((a,z) for a,p,z in edges)),sum(map(len,direct.values())),Counter(labels[r] for r in names if not direct[r]))
    assert len(edges)==300
    (out/'keymap.json').write_text(json.dumps(rank,sort_keys=True))

def main(path):
    def data(k,file): return json.loads((path/k/'gen'/file).read_text())
    def stubs(k):
        return {(n,node.name):ast.dump(node) for n in base.files
                for node in ast.parse((path/k/'gen'/(n[:-6]+'_pb2.pyi')).read_text()).body
                if isinstance(node,ast.ClassDef)}
    migrate(path)
    for k in 'G':
        tree=path/k
        out=tree/'gen'
        out.mkdir()
        root=tree/'schema'
        inputs=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
        subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
                        '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*inputs],cwd=root,check=True)
        subprocess.run([sys.executable,'-u',__file__,str(out),k],check=True)
        raw=data(k,'result.json')
        ref=data('W','result.json')
        for i,label in enumerate(['classes','python','shape','raw','sites']):
            if raw[i]!=ref[i] and isinstance(ref[i],dict):
                print(label,[(j,ref[i][j],raw[i].get(j)) for j in ref[i] if ref[i][j]!=raw[i].get(j)][:6])
            assert raw[i]==ref[i],label
        assert data('R','norm.json')==data(k,'norm.json')
        assert data('P','bits.json')==data(k,'bits.json')
        assert stubs('R')==stubs(k)
        print('EQUAL',k,len(stubs(k)),(out/'all.pb').stat().st_size)
        base.boundaries(data('R','result.json')[4],raw[4])
        assert data('K','keymap.json').items()<=data(k,'keymap.json').items()
if __name__=='__main__':
    path=Path(sys.argv[1]).resolve()
    if len(sys.argv)>2: inspect(path)
    else: main(path)
