"""H: no OneofOptions SELECT or member selector. Compile from the H Registry and message inputs."""
import sys,csv,json,re,shutil,subprocess,importlib,ast
from collections import Counter,defaultdict
from pathlib import Path
import registry as reg
from compare import files
P='ca.protocol.nas.v1.'
def migrate(path):
    g=path/'G';h=path/'H';root=h/'schema'
    shutil.copytree(g/'schema',root);shutil.copytree(g/'nascodec',h/'nascodec')
    # Typed enum associations are Profile inputs. Never infer roles from field names.
    types={'QosFlowParameter':'QosFlowParameterIdentifier','MulticastMbsSessionInformation':'MulticastMbsSessionIdType',
           'Non3gppDevice':'Non3gppPduSessionType','ServiceLevelAaServerAddress':'ServerAddressType'}
    annotations=[];cost=Counter()
    def msg(m):
        def remove(q):
            owner=m[1]
            ann='domain '+owner+'.'+q[1]
            if owner in types:ann+=' type='+types.pop(owner)
            for attr,val in re.findall(r'(code_kind|otherwise): (\w+)',q[2]):
                ann+=' '+attr+'='+val.removeprefix('NAS_DISCRIMINATOR_KIND_')
            annotations.append(ann)
            cost['select']+=len(q[2].encode())
            return q[0][:-len(q[2])]
        return re.sub(r'oneof (\w+) \{(\n    option \(NAS.SELECT\) = .*?;)',remove,m[0])
    def strip(s):
        cost['attrs']+=1;cost['inline']+=len(s[0])
        return ''
    for file in files:
        raw=(g/(file+'.in')).read_text()
        z=re.sub(r'^message (\w+) \{[\s\S]*?^\}',msg,raw,flags=re.M)
        z=re.sub(r' (?:selector|origin|ancestor): (?:"[^"]+"|\w+)',strip,z)
        assert '(NAS.SELECT)' not in z and 'selector:' not in z
        (h/(file+'.in')).write_text(z)
    assert not types and len(annotations)==10
    annotations.append('domain Type6IeContainerEntry.value embedded=true')
    src=(g/'registry.in').read_text()
    (h/'registry.in').write_text(src.rstrip('\n')+'\n'+'\n'.join(sorted(annotations))+'\n')
    p=root/'nas_compact.proto'
    z=re.sub(r'message Selection \{[\s\S]*?optional Selection SELECT = 58007;\s*\}', '',p.read_text())
    for attr,num in [('selector',21),('origin',24),('ancestor',25)]:
        z=re.sub(r'optional [\w.]+ '+attr+r' = \d+;',f'reserved {num};',z)
    assert not re.search(r'\bSELECT\b',z)
    p.write_text(z)
    # No G or v8 metadata reads from here through resolution.
    src=(h/'registry.in').read_text()
    domains=re.findall(r'^domain (.*)$',src,re.M)
    reg.generate(re.sub(r'^domain .*\n','',src,flags=re.M),root)
    with (root/'nas_links.proto').open('a') as fp:
        fp.write('''message Domain {
  required string group = 1;
  optional string type = 2;
  optional string code_kind = 3;
  optional uint32 otherwise = 4;
  optional bool embedded = 5;
}
extend google.protobuf.FileOptions { repeated Domain DOMAIN = 58207; }
''')
        for expr in domains:
            name,*props=expr.split()
            row='option (DOMAIN) = { group: "'+name+'"'
            for prop in props:
                k,v=prop.split('=')
                row+=' '+k+': '+(json.dumps(v) if k in ('type','code_kind') else v)
            fp.write(row+' };\n')
    out=h/'gen';out.mkdir()
    inputs=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
    subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
                    '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*inputs],cwd=root,check=True)
    def sizes(t):
        sources=sum((t/(f+'.in')).stat().st_size for f in files)
        return sources,(t/'registry.in').stat().st_size,sources+(t/'registry.in').stat().st_size,sum(p.stat().st_size for p in (t/'schema').glob('*.proto')),(t/'gen/all.pb').stat().st_size
    print('H-COST',cost,sizes(g),sizes(h),flush=True)
    print('H-DOMAINS',domains)
    subprocess.run([sys.executable,'-u',str(Path(__file__).with_name('registry.py')),str(out),'H'],check=True)
    def data(k,f):return json.loads((path/k/'gen'/f).read_text())
    def stubs(k):
        return {(n,node.name):ast.dump(node) for n in files for node in ast.parse((path/k/'gen'/(n[:-6]+'_pb2.pyi')).read_text()).body if isinstance(node,ast.ClassDef)}
    assert data('R','norm.json')==data('H','norm.json')
    a,b,c=[data(x,'result.json') for x in 'HGR']
    assert a[:3]==c[:3] and a[4]==c[4] and a[3:]==b[3:]
    assert sum(v!=b[2][k] for k,v in a[2].items())==10
    assert data('G','bits.json')==data('H','bits.json')
    assert stubs('R')==stubs('H')
    print('H-EQUAL',len(stubs('H')),len(data('H','norm.json')))
def single(values):
    if len(values)!=1:raise ValueError(str(values))
    return next(iter(values))
def derive(fields,rules,lib,c,n,out,check=True):
    by={f.containing_type.full_name:f.containing_type for f in fields.values()}
    groups={m.name+'.'+g.name:g for m in by.values() for g in m.oneofs if len(g.fields)>1}
    domain={}
    for a in lib.DESCRIPTOR.GetOptions().Extensions[lib.DOMAIN]:
        assert a.group in groups and a.group not in domain
        domain[a.group]=a
    assert len(domain)==11 and len(groups)==35
    parents=defaultdict(set)
    for f in fields.values():
        if f.message_type:parents[f.message_type.full_name].add(f.containing_type.full_name)
    reads={};width=defaultdict(set);octets=set()
    for r in rules:
        for b in r.condition.bindings:
            key=(b.field.message,b.field.field)
            assert key not in reads
            e=b.expression
            if e.WhichOneof('node')=='operand':parts=[e]
            elif e.WhichOneof('node')=='all_of':parts=list(e.all_of.operands)
            else:continue
            reads[key]={(x.operand.field.message or key[0],x.operand.field.field) for x in parts if x.WhichOneof('node')=='operand' and x.operand.kind==n.NAS_CONDITION_OPERAND_KIND_FIELD_VALUE}
        if r.HasField('length_derivation'):
            q=r.length_derivation
            if q.length_width_rule_id:
                rec=single([v for v in rules if v.id==q.length_width_rule_id])
                width[q.length_field.message].update(x.discriminator_field for x in rec.length_width.cases)
        if r.HasField('element_layout'):
            lay=r.element_layout
            for i,s in enumerate(lay.steps):
                if s.kind==n.NAS_LAYOUT_STEP_KIND_DISCRIMINATOR_OCTET:
                    v=lay.steps[i+1]
                    assert s.octets==1 and v.kind==n.NAS_LAYOUT_STEP_KIND_ONE_OF_VARIANT and v.field==s.field
                    octets.add((lay.element_message,s.field))
    plan={};proof=[];counts=Counter()
    for name,g in sorted(groups.items()):
        a=domain.get(name,lib.Domain())
        m=g.containing_type;owner=m.full_name
        parts=[reads[owner,f.name] for f in g.fields if (owner,f.name) in reads and reads[owner,f.name]]
        methods={};src={}
        if parts:methods['guard']=single(set.intersection(*parts))
        if owner in width and len([x for x in m.oneofs if len(x.fields)>1])==1:methods['width']=(owner,single(width[owner]))
        if (owner,g.name) in octets:methods['wire']=(owner,'$octet')
        if a.type:
            types={f.enum_type.full_name for f in fields.values() if f.enum_type and f.enum_type.name==a.type}
            enum=single(types)
            cand={(u,f.name) for u in {owner}|parents[owner] for f in by[u].fields if f.enum_type and f.enum_type.full_name==enum and not f.containing_oneof}
            methods['enum']=single(cand)
        source,key=single(set(methods.values()))
        if key=='$octet':src['origin']=n.NAS_DISCRIMINATOR_SOURCE_KIND_WIRE_TYPE_OCTET
        else:
            src['selector']=key
            assert key in by[source].fields_by_name
            if source!=owner:
                assert parents[owner]=={source},(name,source,parents[owner])
                src.update(origin=n.NAS_DISCRIMINATOR_SOURCE_KIND_ANCESTOR_FIELD,ancestor=source)
            elif a.embedded:
                assert by[source].fields_by_name[key].enum_type
                src['origin']=n.NAS_DISCRIMINATOR_SOURCE_KIND_EMBEDDED_IEI
        reason='+'.join(methods)
        kinds=n.NasDiscriminatorKind.Value('NAS_DISCRIMINATOR_KIND_'+a.code_kind) if a.code_kind else None
        codes=set();other=[]
        for f in g.fields:
            k=(owner,f.name);props=src.copy()
            if f.GetOptions().HasExtension(c.CASE):
                code=f.GetOptions().Extensions[c.CASE]
                assert code not in codes and kinds is not None
                codes.add(code);props['code_kind']=kinds
            elif k not in reads or not reads[k]:
                assert f.number==a.otherwise and not f.GetOptions().HasExtension(c.C)
                other.append(f.number)
            plan[k]=props
        assert bool(codes)==bool(kinds) and other==([a.otherwise] if a.otherwise else []),(name,other)
        counts[reason]+=1
        proof.append([name,reason,source.removeprefix(P)+'.'+key,a.type,a.code_kind,a.otherwise or '',int(a.embedded),len(g.fields),len(codes)])
    assert len(plan)==154
    if not check:return plan
    print('H-PLAN',counts,len(plan))
    from types import SimpleNamespace
    for fault in ['enum','residual','guard','width','wire','duplicate','missing','code-kind']:
        rows=[lib.Domain.FromString(x.SerializeToString()) for x in domain.values()]
        v={a.group.split('.')[0]:a for a in rows}
        rr=[type(r).FromString(r.SerializeToString()) for r in rules]
        if fault=='enum':v['Non3gppDevice'].type='QosFlowParameterIdentifier'
        if fault=='residual':v['QosFlowParameter'].otherwise=3
        if fault=='duplicate':rows.append(rows[0])
        if fault=='missing':rows.remove(v['N3qaiParameter'])
        if fault=='code-kind':v['AdditionalParameter'].code_kind='MISSING_DOMAIN'
        for r in rr:
            if fault=='wire' and r.element_layout.element_message==P+'PacketFilterComponent':
                r.element_layout.steps[0].octets=2
            if fault=='width' and r.id=='R-EPCO-CONTAINER-LENGTH-WIDTH':
                r.length_width.cases[0].discriminator_field='length'
            if fault=='guard' and r.id=='R-TYPE-6-IE-CONTAINER-VARIANT':
                r.condition.bindings[0].expression.operand.field.field='length'
        fake=SimpleNamespace(Domain=lib.Domain,DOMAIN=lib.DOMAIN,DESCRIPTOR=SimpleNamespace(GetOptions=lambda:SimpleNamespace(Extensions={lib.DOMAIN:rows})))
        try:derive(fields,rr,fake,c,n,out,False)
        except (AssertionError,ValueError) as e:print('H-NEG',fault,type(e).__name__)
        else:raise RuntimeError(fault)
    # Distinguish a valid but wrong assignment from a malformed contract.
    bad=[lib.Domain.FromString(x.SerializeToString()) for x in domain.values()]
    next(a for a in bad if a.group.startswith('MulticastMbsSessionInformation.')).type='MbsOperation'
    fake.DESCRIPTOR.GetOptions=lambda:SimpleNamespace(Extensions={lib.DOMAIN:bad})
    swapped=derive(fields,rules,fake,c,n,out,False)
    diff=[k for k in plan if plan[k]!=swapped[k]]
    assert len(diff)==3
    print('H-WRONG-ENUM',len(diff))
    rows=[['choice','evidence','resolved','enum_contract','v8_kind','fallback_tag','embedded','members','case_options']]+proof
    with (out/'sources.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
    for row in rows:print('H-SOURCE',','.join(map(str,row)))
    return plan
if __name__=='__main__':migrate(Path(sys.argv[1]).resolve())
