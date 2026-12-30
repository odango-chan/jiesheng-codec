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
    assert len(names) in (618,823,833,836)
    rank=sorted(names.values(),key=lambda x:(not x.startswith(('D_','L_')),x))
    return names,{k:i for i,k in enumerate(rank,1)}

def strip_types(tree,raw):
    roles=defaultdict(list)
    removed=0
    for file in base.files:
        p=tree/'schema'/file
        def record(m):
            nonlocal removed
            removed+=len(m[0].encode())
            roles[m[2]].append('IE' if m[1] else 'WIRE')
            return ''
        bare=re.sub(r'^    (value_)?layout_rule_id: "([^"]+)"\n',record,p.read_text(),flags=re.M)
        (tree/(file+'.in')).write_text(bare)
    assert len(roles)==150 and sum(map(len,roles.values()))==151
    def annotate(m):
        tag=roles.get(m[1])
        return m[0]+('\n    publish: '+('_'.join(sorted(tag))) if tag else '')
    result=re.sub(r'^    id: "([^"]+)"(?:\n    target: "[^"]+")*\n    kind: NAS_RULE_KIND_ELEMENT_LAYOUT$',annotate,raw,flags=re.M)
    print('PUBLISH',removed,len(result)-len(raw))
    return result

def publish(src,root):
    by_owner={}
    for block in re.findall(r'^  rules \{([\s\S]*?)^  \}',src,flags=re.M):
        role=re.search(r'^    publish: (\w+)$',block,re.M)
        if not role: continue
        owner=re.search(r'element_message: "ca\.protocol\.nas\.v1\.(\w+)"',block)[1]
        assert owner not in by_owner and role[1] in ('IE','WIRE','IE_WIRE')
        by_owner[owner]=(re.search(r'^    id: "([^"]+)"',block,re.M)[1],role[1])
    assert len(by_owner)==150 if root.parent.name!='T' else len(by_owner)==199
    for file in base.files:
        def fill(m):
            body=m[0]
            if m[1] in by_owner:
                rid,role=by_owner.pop(m[1])
                for tag in role.split('_'):
                    token='option (nascodec.v1.nas_'+tag.lower()+') = {'
                    assert body.count(token)==1
                    prop='value_layout_rule_id' if tag=='IE' else 'layout_rule_id'
                    body=body.replace(token,token+'\n    '+prop+': "'+rid+'"')
            return body
        (root/file).write_text(re.sub(r'^message (\w+) \{[\s\S]*?^\}',fill,(root.parent/(file+'.in')).read_text(),flags=re.M))
    assert not by_owner
    return re.sub(r'^    publish: \w+\n','',src,flags=re.M)

def generate(src,root):
    if root.parent.name=='M':
        for file in base.files:shutil.copyfile(root.parent/(file+'.in'),root/file)
    else:src=publish(src,root)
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
    src=strip_types(tree,src)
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
    bare=out.parent.name in ('L','T')
    trial=out.parent.name=='T'
    total=len(labels) if trial else 823 if bare else 833
    assert len(rules)==len(labels)==total
    assert dict(c.Rules.Key.items())==dict(rank,NO_RULE=0)
    fields={m.name+'#'+str(f.number):f for fn in base.files
            for m in importlib.import_module(fn[:-6]+'_pb2').DESCRIPTOR.message_types_by_name.values() for f in m.fields}
    assert len(fields)==1930
    table={v:k for k,v in names.items()}
    rows=l.DESCRIPTOR.GetOptions().Extensions[l.ROW]
    assert len(rows)==total and {r.key for r in rows}==set(rank.values())
    sites={}
    for row in rows:
        for t in row.target:
            assert t not in sites and (t in fields or t.endswith('#*') and t[:-1]+'1' in fields)
            sites[t]=row.key
    assert len(sites)==(117 if trial else 118)
    domains=None
    if out.parent.name=='H':
        from domains import derive
        domains=derive(fields,rules,l,c,n,out)
    if out.parent.name in ('I','J','L','T'):
        from objects import derive
        domains=derive(fields,rules,l,c,n,out)
    class Resolve(b.Resolve):
        def __init__(self):
            super().__init__(out,'X')
            self.k='K'
            self.flag='G'
            if domains is not None:self.plan=domains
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
            role,u=super().__call__(opt,c,f)
            if domains is not None and key in domains:
                assert not set(u).intersection(domains[key])
                u.update(domains[key])
            return role,u
    res=Resolve()
    if bare:
        res.rule_total=total
        base.inspect(out,True,res)
        norm={}
        for key,v in json.loads((out/'result.json').read_text())[3].items():
            a=n.NasFieldMetadata.FromString(bytes.fromhex(v))
            if a.HasField('bit_octet') and a.HasField('bit_width') and not a.HasField('bit_msb'):a.bit_msb=8
            assert not a.placement_rule_id and not a.variable_position
            norm[key]=a.SerializeToString(deterministic=True).hex()
        (out/'norm.json').write_text(json.dumps(norm))
    else:packed.inspect(out,'G',res)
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
    owners=defaultdict(list)
    from google.protobuf import message_factory as mf
    probes=0
    for f in fields.values():
        m=f.containing_type
        if f.index==0:
            o=m.GetOptions()
            for ext,prop in ((n.nas_wire,'layout_rule_id'),(n.nas_ie,'value_layout_rule_id')):
                if o.HasExtension(ext) and (rid:=getattr(o.Extensions[ext],prop)):
                    assert res.layouts[m.full_name]==rid
                    owners[rid].append(m.name+'@'+prop)
        if f.label==f.LABEL_REPEATED:
            assert f.message_type
            meta=n.NasFieldMetadata.FromString(bytes.fromhex(norm[f.full_name]))
            assert (meta.repetition==n.NAS_IE_REPETITION_REPEATED_REQUIRED)==f.GetOptions().HasExtension(res.common.SIZE)
            print('REPEATED',f.full_name,meta.repetition,meta.element_layout_rule_id,meta.count_source_field)
            cls=mf.GetMessageClass(m) if hasattr(mf,"GetMessageClass") else mf.MessageFactory().GetPrototype(m)
            for length in (0,1,2):
                x=cls()
                xs=getattr(x,f.name)
                for _ in range(length): xs.add()
                try: x.HasField(f.name)
                except ValueError: pass
                else: raise AssertionError(f.full_name)
                y=cls.FromString(x.SerializeToString())
                assert len(getattr(y,f.name))==length
                probes+=1
    assert probes==282 and (trial or (len(owners)==150 and sum(map(len,owners.values()))==151))
    print('LIST-PB',probes)
    print('TYPE-JOINS',len(owners),sum(map(len,owners.values())))
    edges=[]
    with (out/'registry.csv').open('w') as fp:
        w=csv.writer(fp,lineterminator='\n')
        w.writerow(['id','kind','readiness','key','v8_number','extra_targets','element_message','publish','field_metadata','outgoing'])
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
                 '|'.join(t for t,v in sites.items() if v==rank[key]),r.element_layout.element_message,'|'.join(owners[r.id]),'|'.join(sorted(direct[r.id])),'|'.join(p+'='+a for p,a in refs)]
            w.writerow(rec)
            if domains is None: print('REGROW',','.join(map(str,rec)))
    print('REGISTRY',len(names),len(edges),len(set((a,z) for a,p,z in edges)),sum(map(len,direct.values())),Counter(labels[r] for r in names if not direct[r]))
    if trial:
        (out/'keymap.json').write_text(json.dumps(rank,sort_keys=True))
        return
    assert len(edges)==300 and len(set((a,z) for a,p,z in edges))==291
    roots={rid for rid in names if direct[rid] or owners[rid]}
    assert len(roots)==total-14 and roots|{t for r,p,t in edges if r in roots}==set(names)
    for rid in names:
        reduced=set(names)-{rid}
        assert not roots.issubset(reduced) or any(r in reduced and t not in reduced for r,p,t in edges)
    assert sum(len(x) for x in direct.values())==(831 if bare else 858)
    print('CLOSURE missing-row witnesses',len(names))
    # Same PB type and same kind cannot detect a misplaced external contract.
    field=fields['Abba#1']
    r=Resolve()
    original=sites['Abba#1']
    sites['Abba#1']=rank['D_TMGI']
    _,wrong=r(field.GetOptions(),c,field)
    sites['Abba#1']=original
    assert wrong['delegate']!=n.NasFieldMetadata.FromString(bytes.fromhex(norm[field.full_name])).delegation_rule_id
    print('SWAP Abba#1',wrong['delegate'])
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
        def meta(variant):
            # Load each descriptor pool separately. The two owner defaults
            # moved to Registry targets. All remaining owner metadata must agree.
            return subprocess.check_output([sys.executable,'-c',"""
import sys,json,importlib
sys.path.insert(0,sys.argv[1])
import nas_compact_pb2 as c
from nascodec.v1 import nas_options_pb2
result={}
moved=[]
for fn in sys.argv[2:]:
    for m in importlib.import_module(fn[:-6]+'_pb2').DESCRIPTOR.message_types_by_name.values():
        opts=m.GetOptions()
        if opts.HasExtension(c.DEFAULTS) and opts.Extensions[c.DEFAULTS].HasField('bind'):
            assert len(opts.Extensions[c.DEFAULTS].ListFields())==1
            moved.append(m.name)
            opts.ClearExtension(c.DEFAULTS)
        result[m.full_name]=opts.SerializeToString(deterministic=True).hex()
assert sorted(moved)==(['PlmnIdentity','RegistrationWaitRange'] if sys.argv[1].endswith('/K/gen') else [])
assert len(result)==461
print(json.dumps(result,sort_keys=True))
""",str(path/variant/'gen'),*base.files])
        assert meta('K')==meta(k)
        print('OWNER-METADATA 461')
        assert data('K','keymap.json').items()<=data(k,'keymap.json').items()
if __name__=='__main__':
    path=Path(sys.argv[1]).resolve()
    if len(sys.argv)>2: inspect(path)
    else: main(path)
