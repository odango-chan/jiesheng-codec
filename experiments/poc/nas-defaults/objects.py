"""I. Run migration once, then load standalone typed object sets."""
import sys,csv,json,re,shutil,subprocess,importlib,ast
from collections import Counter,defaultdict
from pathlib import Path
import registry as reg
from compare import files
P='ca.protocol.nas.v1.'
def migrate(path):
    g=path/'H';h=path/'I';root=h/'schema'
    shutil.copytree(g/'schema',root);shutil.copytree(g/'nascodec',h/'nascodec')
    rows=defaultdict(list)
    def msg(m):
        def strip(q):
            tag=int(q[2])
            opts=q[3].split(', ')
            code=single([o.split(' = ')[1] for o in opts if o.startswith('(NAS.CASE)')])
            opts=[o for o in opts if not o.startswith('(NAS.CASE)')]
            rows[m[1]].append((tag,int(code,0)))
            return q[1]+(' ['+', '.join(opts)+']' if opts else '')+';'
        return re.sub(r'^([ \t]+[\w.]+ \w+ = (\d+)) \[(.*\(NAS\.CASE\).*?)\];',strip,m[0],flags=re.M)
    for file in files:
        z=re.sub(r'^message (\w+) \{[\s\S]*?^\}',msg,(g/(file+'.in')).read_text(),flags=re.M)
        assert '(NAS.CASE)' not in z,file
        (h/(file+'.in')).write_text(z)
    assert sum(map(len,rows.values()))==57,rows
    def domain(m):
        group,*props=m[1].split()
        owner=group.split('.')[0]
        props=[a for a in props if not a.startswith('code_kind=')]
        pairs=rows.pop(owner,[])
        if owner not in ('Ipv6ConnectionInformation','Ipv4v6ConnectionInformation') and pairs:
            props+=['map='+','.join(f'{t}:{v}' for t,v in sorted(pairs))]
        return 'domain '+group+' '+' '.join(props)+'\n' if props else ''
    src=re.sub(r'^domain (.*)\n',domain,(g/'registry.in').read_text(),flags=re.M)
    assert not rows and 'code_kind=' not in src
    (h/'registry.in').write_text(src)
    p=root/'nas_compact.proto'
    z=re.sub(r'extend google.protobuf.FieldOptions \{\s*optional uint32 CASE = 58008;\s*\}', '',p.read_text())
    z=re.sub(r'optional [\w.]+ code_kind = (\d+);',r'reserved \1;',z)
    assert not re.search(r'\b(CASE|code_kind)\b',z),[line for line in z.splitlines() if 'CASE' in line or 'code_kind' in line]
    p.write_text(z)
    compile_i(h)
def compile_i(h):
    root=h/'schema';path=h.parent;g=path/'H'
    src=(h/'registry.in').read_text()
    domains=re.findall(r'^domain (.*)$',src,re.M)
    reg.generate(re.sub(r'^domain .*\n','',src,flags=re.M),root)
    with (root/'nas_links.proto').open('a') as fp:
        fp.write('''message ObjectRow { required uint32 member = 1; required uint32 key = 2; }
message Domain {
  required string group = 1;
  optional string type = 2;
  repeated ObjectRow rows = 3;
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
                if k=='map':
                    for item in v.split(','):
                        t,code=item.split(':')
                        row+=f' rows: {{ member: {t} key: {code} }}'
                else:row+=' '+k+': '+(json.dumps(v) if k=='type' else v)
            fp.write(row+' };\n')
    out=h/'gen';out.mkdir()
    inputs=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
    subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
                    '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*inputs],cwd=root,check=True)
    def sizes(t):
        sources=sum((t/(f+'.in')).stat().st_size for f in files)
        return sources,(t/'registry.in').stat().st_size,sources+(t/'registry.in').stat().st_size,sum(p.stat().st_size for p in (t/'schema').glob('*.proto')),(t/'gen/all.pb').stat().st_size
    print('I-COST',sizes(g),sizes(h),flush=True)
    print('I-DOMAINS',domains)
    subprocess.run([sys.executable,'-u',str(Path(__file__).with_name('registry.py')),str(out),'I'],check=True)
    def data(k,f):return json.loads((path/k/'gen'/f).read_text())
    def stubs(k):
        return {(n,node.name):ast.dump(node) for n in files for node in ast.parse((path/k/'gen'/(n[:-6]+'_pb2.pyi')).read_text()).body if isinstance(node,ast.ClassDef)}
    for item in ('bits.json','norm.json','result.json'):
        assert data('I',item)==data('H',item),item
    assert stubs('R')==stubs('I')
    print('I-EQUAL',len(stubs('I')),len(data('I','norm.json')))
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
    unified=out.parent.name in ('J','L','M','T')
    assert len(domain)==(13 if unified else 9) and len(groups)==35
    parents=defaultdict(set)
    for f in fields.values():
        if f.message_type:parents[f.message_type.full_name].add(f.containing_type.full_name)
    reads={};equal={};width=defaultdict(set);octets=set()
    for r in rules:
        for b in r.condition.bindings:
            key=(b.field.message,b.field.field)
            assert key not in reads
            e=b.expression
            if e.WhichOneof('node')=='operand':
                parts=[e];op=e.operand
                if (op.operator==n.NAS_CONDITION_OPERATOR_EQUALS and len(op.integer_values)==1
                    and b.presence_relation==n.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
                    and b.scope==n.NAS_CONDITION_SCOPE_BOTH):
                    equal[key]=op.integer_values[0]
                if (unified and op.operator==n.NAS_CONDITION_OPERATOR_IN and len(op.enum_values)==1
                    and not op.integer_values and op.kind==n.NAS_CONDITION_OPERAND_KIND_FIELD_VALUE
                    and b.presence_relation==n.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
                    and b.scope==n.NAS_CONDITION_SCOPE_BOTH and key[0] in by
                    and key[0] in (P+'Type6IeContainerEntry',P+'LpWuspsAssistanceInformationType')):
                    t=by[op.field.message or key[0]].fields_by_name[op.field.field].enum_type
                    equal[key]=t.values_by_name[op.enum_values[0]].number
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
    if out.parent.name=='M':
        for line in (out.parent/'facts.in').read_text().splitlines():
            if line.endswith(' tag8'):
                owner,key=line.split()[0].split('.')
                octets.add((P+owner,key))
    plan={};keys={};facts=[];proof=[];counts=Counter()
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
        members={f.number for f in g.fields}
        rows={r.member:r.key for r in a.rows}
        assert set(rows)<=members and len(rows)==len(a.rows)==len(set(rows.values()))
        if rows:
            bits=8 if key=='$octet' else 16 if name=='AdditionalParameter.value' else 8
            assert all(x<1<<bits for x in rows.values())
        if a.type:
            assert set(rows.values())<=set(by[source].fields_by_name[key].enum_type.values_by_number)
        codes=set();other=[]
        for f in g.fields:
            k=(owner,f.name);props=src.copy()
            if f.number in rows:
                assert k not in reads and f.number!=a.otherwise
                v=rows[f.number];origin='set'
            elif k in reads and reads[k]:
                if k in equal and reads[k]=={(source,key)}:
                    v=equal[k];origin='guard'
                else:v=None
            else:
                assert f.number==a.otherwise and not f.GetOptions().HasExtension(c.C)
                other.append(f.number);v=None
            if v is not None:
                assert v not in codes
                keys[k]=v;codes.add(v)
                facts.append([name,f.number,f.name,source.removeprefix(P)+'.'+key,v,origin])
            plan[k]=props
        assert other==([a.otherwise] if a.otherwise else []),(name,other)
        counts[reason]+=1
        proof.append([name,reason,source.removeprefix(P)+'.'+key,a.type,a.otherwise or '',int(a.embedded),len(g.fields),len(rows)])
    assert len(plan)==154
    if not check:return keys
    from types import SimpleNamespace
    for fault in ['duplicate-key','wrong-tag','lost','duplicate-tag','otherwise','overflow','enum','swap']:
        rows=[lib.Domain.FromString(x.SerializeToString()) for x in domain.values()]
        v={a.group.split('.')[0]:a for a in rows}
        t=v['PacketFilterComponent'].rows
        if fault=='duplicate-key':t[0].key=t[1].key
        if fault=='wrong-tag':t[0].member=100
        if fault=='lost':del t[0]
        if fault=='duplicate-tag':t[0].member=t[1].member
        if fault=='otherwise':t[0].member=99
        if fault=='overflow':t[0].key=256
        if fault=='enum':v['QosFlowParameter'].rows[0].key=222
        if fault=='swap':t[0].key,t[1].key=t[1].key,t[0].key
        fake=SimpleNamespace(Domain=lib.Domain,DOMAIN=lib.DOMAIN,DESCRIPTOR=SimpleNamespace(GetOptions=lambda:SimpleNamespace(Extensions={lib.DOMAIN:rows})))
        try:changed=derive(fields,rules,fake,c,n,out,False)
        except (AssertionError,ValueError):
            assert fault!='swap'
            print('I-NEG',fault)
        else:
            assert fault=='swap' and sum(changed[k]!=keys[k] for k in keys)==2
            print('I-SWAP two differences')
    with (out/'sources.csv').open('w',newline='') as fp:
        csv.writer(fp,lineterminator='\n').writerows([['choice','evidence','resolved','enum_contract','fallback_tag','embedded','members','rows']]+proof)
    if unified:
        from unified import verify
        verify(groups,domain,fields,keys,facts,plan,out)
    from legacy_v8 import project,KIND
    audit=[['choice','tag','member','selector','wire_key','source','v8_kind']]+[r+[KIND[r[0]]] for r in facts if r[0] in KIND]
    assert len(audit)==58 and sum(r[5]=='set' for r in facts)==53
    for r in audit:print('I-CASE',','.join(map(str,r)))
    with (out/'cases.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(audit)
    return project(groups,plan,keys,n)
if __name__=='__main__':migrate(Path(sys.argv[1]).resolve())
