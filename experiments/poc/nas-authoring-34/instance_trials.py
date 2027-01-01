"""Draft 68. Compare a fixed public module and two author views, outside Load."""
from collections import Counter, defaultdict
import json
from pathlib import Path
import re
import subprocess
import sys
from types import SimpleNamespace

from google.protobuf import descriptor_pb2 as pb, descriptor_pool, message_factory
import parameter_trials as prior
import protobuf_author as b
from protobuf_author import root, report, kind, opt, save

catalog=Path('examples/NAS-Protobuf/nas_types.proto')


def compile_source(dst,include):
    src=dst/'source'
    source=sorted(f.name for f in src.glob('*.proto'))
    assert len(source)==5
    subprocess.run(['protoc','-I.',include,'--python_out=../bindings','--pyi_out=../bindings',
                    '--descriptor_set_out=../bindings/nas.pb','--include_imports',*source],
                   check=True,cwd=src)


def grammar(include):
    # Syntax probes are isolated from the five NAS inputs.
    examples=['SEQUENCE Entry { uint32 id = 1; }',
              'message Entry { CHOICE operation { uint32 a = 1; bytes b = 2; } }',
              'message Entry { SEQUENCE OF uint32 items = 1; }',
              'message Entry { oneof CHOICE { uint32 a = 1; } oneof CHOICE { uint32 b = 2; } }']
    fixture=report/'grammar.proto'
    def check(example):
        fixture.write_text('edition = "2023";\n'+example+'\n')
        return subprocess.run(['protoc','-I.',include,'--descriptor_set_out=grammar.pb',fixture.name],
                              cwd=report,capture_output=True,text=True)
    for example in examples:
        result=check(example)
        print('Native syntax',example,result.stderr.splitlines()[0],flush=True)
        assert result.returncode and 'grammar.proto:' in result.stderr
        if example==examples[-1]:
            assert 'already defined' in result.stderr
    good=check('message SEQUENCE { oneof CHOICE { uint32 a = 1; bytes b = 2; } '
               'repeated uint32 SEQUENCE_OF = 3; }\n'
               'message CHOICE { uint32 a = 1; bytes b = 2; }')
    assert good.returncode==0,good.stderr
    pool=descriptor_pool.DescriptorPool()
    pool.Add(pb.FileDescriptorSet.FromString((report/'grammar.pb').read_bytes()).file[0])
    x=message_factory.GetMessageClass(pool.FindMessageTypeByName('SEQUENCE'))()
    x.a=0
    x.b=b''
    x.SEQUENCE_OF.extend([1,1])
    assert x.WhichOneof('CHOICE')=='b' and not x.HasField('a') and list(x.SEQUENCE_OF)==[1,1]
    y=message_factory.GetMessageClass(pool.FindMessageTypeByName('CHOICE'))(a=0,b=b'')
    assert y.HasField('a') and y.HasField('b')
    print('Native identifiers accepted. Only oneof excludes the first arm.',flush=True)
    fixture.unlink()
    (report/'grammar.pb').unlink()


def annotate(text):
    # Reading copy only. No grammar preprocessing, no executable comments.
    lines=[]
    for line in text.splitlines(keepends=True):
        if line.startswith('message '):
            owner=line.split()[1]
            m=b.all_types[owner]
            wrapped=(len(m.oneofs)==1 and len(m.fields)==len(m.oneofs[0].fields))
            lines.append('// '+('CHOICE wrapper' if wrapped else 'SEQUENCE')+' · '+owner+'\n')
        elif line.startswith('  oneof '):
            lines.append('  // CHOICE · '+line.split()[1]+'\n')
        elif line.startswith('  repeated '):
            lines.append('  // SEQUENCE OF '+line.split()[1]+'\n')
        lines.append(line)
    return ''.join(lines)


def comments(view,include):
    source=view/'source'
    subprocess.run(['protoc','-I.',include,'--include_source_info','--descriptor_set_out=../review/source.pb',
                    *sorted(p.name for p in source.glob('*.proto'))],check=True,cwd=source)
    ds=pb.FileDescriptorSet.FromString((view/'review'/'source.pb').read_bytes())
    stats=Counter()
    for fd in ds.file:
        if fd.name not in ('nas.proto','nas_ies.proto'):
            continue
        loc={tuple(v.path):v.leading_comments.strip() for v in fd.source_code_info.location}
        for i,m in enumerate(fd.message_type):
            doc=loc[4,i]
            assert m.name in doc and ('SEQUENCE' in doc or 'CHOICE wrapper' in doc),(m.name,doc)
            stats['wrappers' if 'CHOICE wrapper' in doc else 'sequences']+=1
            for j,g in enumerate(m.oneof_decl):
                assert 'CHOICE · '+g.name in loc[4,i,8,j]
                stats['choices']+=1
            for j,f in enumerate(m.field):
                if f.label==f.LABEL_REPEATED:
                    assert 'SEQUENCE OF '+f.type_name.rsplit('.',1)[-1] in loc[4,i,2,j]
                    stats['lists']+=1
    print('Native docs',dict(stats),flush=True)
    assert stats['sequences']+stats['wrappers']==488 and stats['choices']==39 and stats['lists']==100


def exchange():
    # Cross-build witnesses include explicitly empty markers, every oneof
    # arm and one item per repeated field. They are PB states, not NAS PDUs.
    cases={}
    for k,m in b.all_types.items():
        cls=message_factory.GetMessageClass(m)
        for f in m.fields:
            x=cls()
            if f.is_repeated:
                getattr(x,f.name).add()
            elif f.message_type:
                getattr(x,f.name).SetInParent()
            else:
                setattr(x,f.name,f.default_value)
            raw=x.SerializeToString(deterministic=True)
            y=cls.FromString(raw)
            assert x==y
            if not f.is_repeated:
                assert y.HasField(f.name)
            cases[k+'.'+f.name]=[raw.hex(),y.WhichOneof(f.containing_oneof.name) if f.containing_oneof else None]
    assert len(cases)==sum(len(m.fields) for m in b.all_types.values())
    return cases


def signature(m):
    # No catalog key, clause, field name, tag number or owner in the key.
    roles={e.name:{v.name:v.number for v in e.value} for e in m.enum_type}
    (role,)=set(roles)&set(prior.families)
    width=roles[role]['BITS']
    assert width>0 and set(roles[role])=={'UNSET','BITS'}
    assert set(roles)<={role,'Constant','Size'} and not m.field
    value=roles.get('Constant',{}).get('VALUE')
    assert (role=='Fixed')==(value is not None)
    if value is not None:
        assert 0<=value<1<<width
    limits=roles.get('Size')
    assert not limits or role=='Count'
    lo,hi=None,None
    if role=='Count':
        lo,hi=(limits['MIN'],limits['MAX']) if limits else (0,2**width-1)
        assert 0<=lo<=hi<1<<width
    return role,width,lo,hi,value


def analyze(sites=264,paths=1911):
    ds=pb.FileDescriptorSet.FromString((root/'bindings'/'nas.pb').read_bytes())
    module=next(fd for fd in ds.file if fd.name=='nas_types.proto')
    meanings={m.name:signature(m) for m in module.message_type if not m.field}
    assert len(meanings)==len(set(meanings.values()))==29
    # Counts of direct declarations, distinct owners and transitive uses.
    used=defaultdict(list)
    for k,m in b.all_types.items():
        for f in m.fields:
            used[kind(f)].append((k,f))
    starts=sorted(b.roots|{k for k in b.products if not used[k]})
    byroot={}
    byie={}
    def visit(k,stack=()):
        assert k not in stack
        bag=Counter()
        for f in b.all_types[k].fields:
            t=kind(f)
            if t in meanings:
                bag[t]+=1
            elif t in b.all_types:
                bag.update(visit(t,stack+(k,)))
        return bag
    for k in starts:
        byroot[k]=visit(k)
    for k,m in b.products.items():
        if m.GetOptions().HasExtension(opt.IE):
            byie[k]=visit(k)
    assert len(byroot)==64 and len(byie)==178
    def union(sets):
        return set().union(*sets)
    groups=defaultdict(set)
    for k,v in byroot.items():
        group=str(b.products[k].GetOptions().Extensions[opt.MESSAGE].extended_protocol_discriminator) if k in b.roots else 'seeds'
        groups[group].update(v)
    print('Instance groups',[(k,len(v),sorted(set(meanings)-v)) for k,v in sorted(groups.items())],flush=True)
    print('Instance common',len(groups['46']&groups['126']),flush=True)
    counts=Counter()
    rows=[]
    for name,(role,bits,lo,hi,val) in sorted(meanings.items()):
        refs=used[name]
        owners={k for k,_ in refs}
        reach=[k for k,v in byroot.items() if name in v]
        ie=[k for k,v in byie.items() if name in v]
        counts[role]+=len(refs)
        rows.append(dict(instance=name,role=role,width=bits,minimum=lo,maximum=hi,fixed=val,
                         sites=len(refs),owners=len(owners),roots=len(reach),ies=len(ie),
                         expanded=sum(v[name] for v in byroot.values()),root_names=' '.join(reach),
                         ie_names=' '.join(ie)))
    save('instances',rows)
    print('Instance use',[(r['instance'],r['sites'],r['owners'],r['roots'],r['ies']) for r in rows],flush=True)
    print('Instance totals',dict(counts),sum(r['expanded'] for r in rows),flush=True)
    assert sum(counts.values())==sites and sum(r['expanded'] for r in rows)==paths
    for key,sets in [('roots',byroot),('ies',byie)]:
        full=union(sets.values())
        missed={k:sorted(set(v)-union(x for other,x in sets.items() if k!=other)) for k,v in sets.items()}
        save('instance-'+key,[dict(entry=k,uses=len(v),paths=sum(v.values()),
             unseen=' '.join(missed[k])) for k,v in sets.items()])
        print('Instance held-out',key,len(full),{k:v for k,v in missed.items() if v},flush=True)
    negative=[('Length',12,None,None,None),('Count',16,1,300,None),
              ('Fixed',5,None,None,1),('Spare',9,None,None,None)]
    assert not set(negative)&set(meanings.values())
    # Independent sensitivity of each application to a one-bit width change.
    for m in module.message_type:
        if m.name not in meanings:
            continue
        role=meanings[m.name][0]
        changed=pb.DescriptorProto()
        changed.CopyFrom(m)
        for e in changed.enum_type:
            if e.name==role:
                next(v for v in e.value if v.name=='BITS').number+=1
        assert signature(changed)!=meanings[m.name]
    print('Instance width mutations 29. Unavailable exact applications 4.',flush=True)



def spelling_control(fixed,dst,include):
    # Erase every width and role hint from *public type identifiers*,
    # then recompile all files. Constructor constants remain untouched.
    names=sorted(k for k,m in b.public.DESCRIPTOR.message_types_by_name.items() if not m.fields)
    replace={k:'Marker'+str(i) for i,k in enumerate(reversed(names))}
    assert len(replace)==29
    for child in ('source','bindings','review'):
        (dst/child).mkdir(exist_ok=True,parents=True)
    for f in (fixed/'source').glob('*.proto'):
        src=re.sub(r'\b\w+\b',lambda m:replace.get(m[0],m[0]),f.read_text())
        (dst/'source'/f.name).write_text(src)
    compile_source(dst,include)
    # Separate control: replace only the oneof group name supplied to the
    # existing key resolver. No changes to enum symbols or field names.
    rows=[]
    for k,m in b.all_types.items():
        for g in m.oneofs:
            before=b.keymap(m,g)
            after=b.keymap(m,SimpleNamespace(name='CHOICE',fields=g.fields))
            rows.append(dict(owner=k,group=g.name,arms=len(g.fields),before=len(before),
                             after=len(after),other_groups=len(m.oneofs)-1))
    save('choice-spelling',rows)
    print('Native key lookup',len(rows),sum(r['before'] for r in rows),sum(r['after'] for r in rows),
          'multiple groups',sorted({r['owner'] for r in rows if r['other_groups']}),flush=True)
    assert len(rows)==39 and sum(r['before'] for r in rows)==164


def run():
    include=sys.argv[3]
    baseline=exchange()
    if sys.argv[2]=='public':
        if root.name=='instances':
            analyze()
        prior.host_checks()
        prior.type_check()
        projection,domains,stats=prior.project()
        assert len(domains)==13 and stats['domain_types']==0
        assert domains['SnssaiLocationValidityNsAos.nr_cgis']==[1,65535]
        witnesses=prior.wire_checks(projection)
        (report/'exchange.json').write_text(json.dumps(baseline,sort_keys=True))
        (report/'witnesses.json').write_text(json.dumps(witnesses))
        return
    grammar(include)
    trials=root/'trials'
    fixed=trials/'instances'
    guide=trials/'asn-reading'
    for dst in [fixed,guide]:
        for name in ['source','bindings','review']:
            (dst/name).mkdir(exist_ok=True,parents=True)
        for src in (root/'source').glob('*.proto'):
            text=(catalog if src.name=='nas_types.proto' else src).read_text()
            if dst==guide and src.name in ('nas_ies.proto','nas.proto'):
                text=annotate(text)
            (dst/'source'/src.name).write_text(text)
        compile_source(dst,include)
    comments(guide,include)
    assert (fixed/'bindings'/'nas.pb').read_bytes()==(guide/'bindings'/'nas.pb').read_bytes()
    raw=pb.FileDescriptorSet.FromString((root/'bindings'/'nas.pb').read_bytes())
    update=pb.FileDescriptorSet.FromString((fixed/'bindings'/'nas.pb').read_bytes())
    changes=[y.name for x,y in zip(raw.file,update.file,strict=True) if x!=y]
    assert changes==['nas_types.proto']
    for ext in ['.py','.pyi']:
        files=sorted((root/'bindings').glob('*_pb2'+ext))
        assert len(files)==5
        delta=[f.name for f in files if f.read_bytes()!=(fixed/'bindings'/f.name).read_bytes()]
        docs=[f.name for f in files if (fixed/'bindings'/f.name).read_bytes()!=(guide/'bindings'/f.name).read_bytes()]
        print('Instance files',ext,'library change',delta,'comments change',docs,flush=True)
        assert delta==['nas_types_pb2'+ext] and not docs
    blind=trials/'neutral-names'
    spelling_control(fixed,blind,include)
    for candidate in (fixed,blind):
        subprocess.run([sys.executable,'-B',__file__,str(candidate),'public',include],check=True)
        check=candidate/'review'
        assert (report/'projection.pb').read_bytes()==(check/'projection.pb').read_bytes()
        assert json.loads((check/'exchange.json').read_text())==baseline
        assert json.loads((check/'witnesses.json').read_text())==json.loads((report/'parameters.json').read_text())['witness']
        print('Instance verified',candidate.name,flush=True)
    for dst in (root,fixed,guide):
        print('Instance bytes',dst.name,[(dirname,sum(f.stat().st_size for f in (dst/dirname).glob(pattern)))
              for dirname,pattern in [('source','*.proto'),('bindings','nas.pb'),('bindings','*.pyi')]],flush=True)
    print('Instance agreement',len(baseline),'PB field states and normalized schema and NAS witnesses',flush=True)


if __name__=='__main__':
    run()
