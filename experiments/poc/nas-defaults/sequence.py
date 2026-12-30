"""M. Extract facts once. Generate a fresh plan without reading any old layout.
The T backend is an isolated instrument for executing M's plan in reference Go."""
import ast,csv,json,sys,re,shutil,importlib,subprocess
from pathlib import Path
from collections import Counter,defaultdict
from google.protobuf import descriptor_pb2 as dp,text_format
from compare import files
from unified import compile_j
root=Path(sys.argv[1]).resolve()
L,M,T=[root/name for name in 'LMT']
P='ca.protocol.nas.v1.'
mode=sys.argv[2]
def copy(src,dst):
    for sub in ('schema','nascodec'):shutil.copytree(src/sub,dst/sub)
    for f in files:shutil.copyfile(src/(f+'.in'),dst/(f+'.in'))
def read_registry(dir):return (dir/'registry.in').read_text()
def write_registry(dir,s):(dir/'registry.in').write_text(s)
def desc(dir,name='all'):return dp.FileDescriptorSet.FromString((dir/'gen'/(name+'.pb')).read_bytes())
def rules(ds):
    return [r for f in ds.file if f.options.HasExtension(n.nas_file) for r in f.options.Extensions[n.nas_file].rules]
def stubs(dir):
    return {(f,x.name):ast.dump(x) for f in files for x in ast.parse((dir/'gen'/(f[:-6]+'_pb2.pyi')).read_text()).body if isinstance(x,ast.ClassDef)}
def dump(name,rows):
    with (M/'gen'/(name+'.csv')).open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
    for row in rows:print('M-'+name,','.join(map(str,row)))
def short(x):return x.split('.')[-1]
def kind(s):return n.NasLayoutStepKind.Name(s.kind).split('_KIND_')[-1]
def flat(steps,parent=''):
    for s in steps:
        yield s,parent
        yield from flat(s.steps,s.condition_rule_id)
def ref(x):return short(x.message),x.field
if mode=='migrate':
    copy(L,M)
    removed=[]
    def strip(m):
        if 'kind: NAS_RULE_KIND_ELEMENT_LAYOUT' not in m[0]:return m[0]
        removed.append(m[0]);return ''
    write_registry(M,re.sub(r'^  rules \{\n[\s\S]*?^  \}\n',strip,read_registry(L),flags=re.M))
    assert len(removed)==205
    print('M-PROSE',sum(len(l.encode()) for b in removed for l in b.splitlines(keepends=True) if re.match(r'^\s*(summary|spec_ref|notes|readiness_note):',l)))
    compile_j(M)
sys.path.insert(0,str((T if mode=='verify' else M)/'gen'))
from nascodec.v1 import nas_options_pb2 as n
import nas_compact_pb2 as c,nas_links_pb2 as links,nas_scalar_pb2 as scalar
ds=desc(M)
rr=rules(ds)
assert len(rr)==618 and not any(r.HasField('element_layout') or r.HasField('placement') for r in rr)
msgs={m.name:m for f in ds.file if f.name in files for m in f.message_type}
assert len(msgs)==461
fields={(o,f.name):f for o,m in msgs.items() for f in m.field}
assert len(fields)==1930
lens={ref(r.length_derivation.length_field):r for r in rr if r.HasField('length_derivation')}
counts={ref(r.count.list_field):r.id for r in rr if r.HasField('count')}
guards={ref(b.field):r.id for r in rr for b in r.condition.bindings}
pred={ref(b.field):(b.scope,b.presence_relation,b.expression.SerializeToString(deterministic=True)) for r in rr for b in r.condition.bindings}
def predkey(o,k):return pred.get((o,k),('choice',k))
def group(o,f):
    return msgs[o].oneof_decl[f.oneof_index].name if f.HasField('oneof_index') and not f.proto3_optional else ''
def roles(o):
    opts=msgs[o].options
    if o not in base_roots():return ''
    return '_'.join(k for k,v in [('IE',n.nas_ie),('WIRE',n.nas_wire)] if opts.HasExtension(v))
def bit(f):
    for d,v in f.options.ListFields():
        if d.name=='BITS':return v
        if hasattr(v,'bits') and v.bits:return v.bits
    return 0
def id_for(o):return 'R-SEQUENCE-'+re.sub('([a-z0-9])([A-Z])',r'\1-\2',o).upper()
def seq(o,split):
    seen=set()
    for f in msgs[o].field:
        g=group(o,f)
        if g and g not in split:
            if g not in seen:
                seen.add(g);yield g,None
        else:yield f.name,f
def default_guard(o,key,f):
    if f is not None:return '' if group(o,f) else guards.get((o,key),'')
    ids={guards.get((o,m.name),'') for m in msgs[o].field if group(o,m)==key}
    if len(ids)!=1 or '' in ids:return ''
    rid=ids.pop()
    return rid if any(a==o and v==rid and group(o,fields[a,k])!=key for (a,k),v in guards.items() if (a,k) in fields) else ''
def default_length(o,k):
    v=lens.get((o,k))
    if not v:return ''
    if v.length_derivation.length_width_rule_id:return ''
    return {8:'ONE_OCTET',16:'TWO_OCTETS'}.get(bit(fields[o,k]),'')
def default_source(o,key):
    return next((s for (a,s),r in lens.items() if a==o and ref(r.length_derivation.measured_field)==(o,key)),'')
def repeat(f):return f is not None and f.label==f.LABEL_REPEATED
def base_roots():
    return {short(f.type_name) for f in fields.values() if repeat(f) and f.type_name and not any(getattr(v,'decode_only',False) for d,v in f.options.ListFields())}
def emit(lines):
    return ''.join(l+'\n' for l in sorted(set(lines)))
def migrate():
    old=rules(desc(L))
    layout={short(r.element_layout.element_message):r for r in old if r.HasField('element_layout')}
    names={r.id:o for o,r in layout.items()}
    publish={};facts=[];seen=Counter()
    for block in removed:
        o=names[re.search(r'id: "([^"]+)"',block)[1]]
        role=re.search(r'publish: (\w+)',block)
        if role:publish[o]=role[1]
        for site in re.findall(r'target: "([^"]+)"',block):
            u,tag=site.split('#')
            f,=[f for f in msgs[u].field if str(f.number)==tag]
            assert short(f.type_name)==o
            facts.append(u+'.'+f.name+' bind')
    # Establish role coverage without guessing from any identifier spelling.
    candidates={o:roles(o) for o in msgs if roles(o)}
    print('M-ROLES',Counter(candidates.values()),Counter(publish.values()),len(set(publish)-set(candidates)))
    roots=base_roots()
    for o in msgs:
        if publish.get(o,'')!=candidates.get(o,''):facts.append(o+' role '+publish.get(o,'-'))
    for o,r in layout.items():
        if o not in roots|set(publish):facts.append(o+' entry')
        if r.readiness!=n.NAS_RULE_READINESS_EXECUTABLE:
            facts.append(o+' status '+n.NasRuleReadiness.Name(r.readiness).split('READINESS_')[-1])
        items=list(flat(r.element_layout.steps))
        keys={s.field for s,g in items}
        split={group(o,f) for f in msgs[o].field if group(o,f) and f.name in keys}
        for g in split:facts.append(o+'.'+g+' expand')
        assert [k for k,f in seq(o,split)]==[s.field for s,g in items if s.field and kind(s)!='DISCRIMINATOR_OCTET'],o
        prev=None
        for s,g in items:
            if kind(s)=='CONDITIONAL_BLOCK':
                pending=True;continue
            k=s.field
            if not k:continue
            site=o+'.'+k+' '
            t=kind(s)
            if t=='DISCRIMINATOR_OCTET':facts.append(site+'tag8');continue
            f=fields.get((o,k))
            if g and prev and prev[0]==g and (prev[1]==predkey(o,k))==pending:
                facts.append(site+('separate' if pending else 'joint'))
            pending=False;prev=(g,predkey(o,k))
            if s.shares_discriminator_octet:facts.append(site+'shared')
            if s.octets:facts.append(site+'size '+str(s.octets))
            if default_guard(o,k,f)!=g:facts.append(site+'guard '+(g or '-'))
            if s.length_from_field!=default_source(o,k):facts.append(site+'from '+(s.length_from_field or '-'))
            if t=='LENGTH_FIELD':
                v=n.NasLengthIndicator.Name(s.length_width).removeprefix('NAS_LENGTH_INDICATOR_') if s.length_width else ''
                if v and v!=default_length(o,k):facts.append(site+'width '+(v or '-'))
            elif (o,k) in lens:facts.append(site+'scalar')
            if f and f.type_name and not repeat(f) and f.type==f.TYPE_MESSAGE:
                default=short(f.type_name) in layout
                if bool(s.element_layout_rule_id)!=default:facts.append(site+('inline' if not default else 'atomic'))
            if repeat(f) and t!='REPEATED_ELEMENT':facts.append(site+'collection')
            if t=='REPEATED_ELEMENT':
                if s.terminator_values:facts.append(site+'lookahead '+str(s.terminator_width_octets)+' '+','.join(map(str,s.terminator_values)))
                if s.count_rule_id!=counts.get((o,k),''):facts.append(site+'counter '+(s.count_rule_id or '-'))
    from roles import grouping
    schedule_edits=grouping(n,msgs,rr,short,group)
    def keep(x):
        site,k,*v=x.split()
        if (site,k) in schedule_edits:return False
        if k in ('role','entry','bind','atomic','counter'):return False
        if k=='scalar' and 0<bit(fields[tuple(site.split('.'))])<8:return False
        if k=='width' and lens[tuple(site.split('.'))].length_derivation.length_width_rule_id:return False
        if k=='from':
            o,key=site.split('.')
            if repeat(fields[o,key]):return False
            if v!=['-'] and (o,v[0]) in lens and [f.name for f in msgs[o].field[-2:]]==[v[0],key]:return False
        return True
    kept=list(filter(keep,facts))
    (M/'facts-o.in').write_text(emit(l for l in kept if l.split()[1]!='size'))
    (M/'facts.in').write_text(emit(kept))
    print('N-FACTS',len(emit(filter(keep,facts)).splitlines()),(M/'facts.in').stat().st_size)
    for l in sorted(facts):print('N-ROW',int(keep(l)),l)
    print('M-FACTS',len(facts),Counter(x.split()[1] for x in facts),len(emit(facts).encode()))
    for x in sorted(facts):print('M-FACT',x)
if mode=='migrate':
    migrate();sys.exit()
def facts(name='facts.in'):
    props={}
    for line in (M/name).read_text().splitlines():
        site,k,*v=line.split()
        assert (site,k) not in props
        props[site,k]=' '.join(v) if v and v!=['-'] else '' if v else True
    return props
def generate(props):
    def get(site,k,d=''):return props.get((site,k),d)
    from roles import schedule
    roots,publish,extra=schedule((n,msgs,fields,base_roots,repeat,group,short,bit,lens,counts,rr),props)
    print('N-SCHEDULE',len(roots),len(publish),len(extra),sorted(extra.items()))
    assert not any(k in ('bind','role','entry','atomic') for site,k in props)
    props={**props,**extra}
    plan={};tags=defaultdict(list)
    for o in sorted(roots):
        rule=n.NasRuleDefinition(id=id_for(o),kind=n.NAS_RULE_KIND_ELEMENT_LAYOUT,
             spec_ref='Generated structural plan',summary='Sequential traversal for '+o,
             readiness=n.NasRuleReadiness.Value('NAS_RULE_READINESS_'+get(o,'status','EXECUTABLE')))
        if get(o,'status'):rule.readiness_note='Respect delegated or unavailable framing.'
        el=rule.element_layout;el.element_message=P+o
        split={g.name for g in msgs[o].oneof_decl if get(o+'.'+g.name,'expand')}
        def add(out,t,k=''):
            return out.add(kind=n.NasLayoutStepKind.Value('NAS_LAYOUT_STEP_KIND_'+t),field=k,id=t.lower().replace('_','-')+'-'+str(len(out)+1))
        last='';nested=None
        for key,f in seq(o,split):
            site=o+'.'+key
            g=get(site,'guard',default_guard(o,key,f))
            sig=(g,predkey(o,key))
            if g and (not last or g!=last[0] or get(site,'separate') or (sig!=last and not get(site,'joint'))):
                b=add(el.steps,'CONDITIONAL_BLOCK');b.condition_rule_id=g;nested=b.steps
            last=sig
            dest=nested if g else el.steps
            if f is None:
                if get(site,'tag8'):add(dest,'DISCRIMINATOR_OCTET',key).octets=1
                s=add(dest,'ONE_OF_VARIANT',key)
                if get(site,'shared'):s.shares_discriminator_octet=True
            elif (o,key) in lens and not get(site,'scalar'):
                s=add(dest,'LENGTH_FIELD',key);s.length_derivation_rule_id=lens[o,key].id
                width=get(site,'width',default_length(o,key))
                if width:s.length_width=n.NasLengthIndicator.Value('NAS_LENGTH_INDICATOR_'+width)
            elif repeat(f) and not get(site,'collection'):
                s=add(dest,'REPEATED_ELEMENT',key)
                s.element_layout_rule_id=id_for(short(f.type_name))
                s.count_rule_id=get(site,'counter',counts.get((o,key),''))
                marker=get(site,'lookahead')
                if marker:
                    width,values=marker.split()
                    s.termination=n.NAS_LAYOUT_TERMINATION_NEXT_MARKER
                    s.terminator_width_octets=int(width)
                    s.terminator_values.extend(map(int,values.split(',')))
                else:s.termination=n.NAS_LAYOUT_TERMINATION_ELEMENT_COUNT if s.count_rule_id else n.NAS_LAYOUT_TERMINATION_CONTAINER_END
            else:
                s=add(dest,'FIELD',key)
                if f.type==f.TYPE_MESSAGE and short(f.type_name) in roots and not get(site,'atomic'):
                    s.element_layout_rule_id=id_for(short(f.type_name))
                if get(site,'size'):s.octets=int(get(site,'size'))
            source=get(site,'from',default_source(o,key))
            if source:s.length_from_field=source
        add(el.steps,'END')
        plan[o]=rule
    return plan,publish,tags
def body(r):return text_format.MessageToString(r)
def test_backend(plan,publish,tags):
    copy(M,T)
    blocks=[]
    for o,r in plan.items():
        # Only the Go harness needs a named object per program.
        lines=body(r).splitlines()
        i=next(i for i,line in enumerate(lines) if line.startswith('kind:'))
        lines[i:i]=['target: "'+t+'"' for t in tags[o]]
        if o in publish:lines.insert(lines.index('kind: NAS_RULE_KIND_ELEMENT_LAYOUT')+1,'publish: '+publish[o])
        blocks.append('  rules {\n'+''.join('    '+line+'\n' for line in lines)+'  }\n')
    s=read_registry(M)
    i=s.index('  rules {\n')
    write_registry(T,s[:i]+''.join(blocks)+s[i:])
    compile_j(T)
def shapes(plan):
    return {o:[(kind(s),s.field,g,s.length_width or (n.NasLengthIndicator.Value('NAS_LENGTH_INDICATOR_'+default_length(o,s.field)) if s.length_derivation_rule_id and default_length(o,s.field) else 0),s.length_derivation_rule_id,s.element_layout_rule_id,
            s.count_rule_id,s.termination,list(s.terminator_values),s.terminator_width_octets,
            s.length_from_field,s.shares_discriminator_octet,s.octets,s.delegation_rule_id) for s,g in flat(r.element_layout.steps)]
        for o,r in plan.items()}
if mode=='build':
    # O witness: eliminate only duplicate fixed extent. Recover it from the
    # independently bound delegation rule, not from the removed layout fact.
    from registry import catalog
    names,rank=catalog((r.id,n.NasRuleKind.Name(r.kind).removeprefix('NAS_RULE_KIND_')) for r in rr)
    rules_by_key={rank[names[r.id]]:r for r in rr}
    rows=links.DESCRIPTOR.GetOptions().Extensions[links.ROW]
    candidate=facts('facts-o.in')
    def fixed_extent(bindings):
        if not bindings:return None
        if len(bindings)!=1:raise ValueError("ambiguous delegation")
        d=bindings[0].delegated
        if d.boundary!=n.NAS_DELEGATION_BOUNDARY_FIXED_OCTETS:return None
        if not d.boundary_known or d.fixed_octets<=0:raise ValueError("invalid fixed extent")
        return str(d.fixed_octets)
    derived={}
    # Discover the site from the element type and rule targets alone.
    for o in sorted(base_roots()):
        if len(msgs[o].field)!=1:continue
        field=msgs[o].field[0]
        if field.type!=field.TYPE_BYTES or repeat(field) or bit(field):continue
        site,k=o+'.'+field.name,'size'
        targets={o+'#'+str(field.number),o+'#*'}
        matches=[rules_by_key[row.key] for row in rows if targets.intersection(row.target)
                 and rules_by_key[row.key].HasField('delegated')]
        size=fixed_extent(matches)
        if size is None:continue
        assert (site,k) not in candidate
        derived[site,k]=size
        print('O-DERIVE',site,matches[0].id,size)
        # Negative and changed-source controls use copies of the actual linked rule.
        from copy import deepcopy
        alt=deepcopy(matches[0])
        alt.delegated.fixed_octets+=1
        assert fixed_extent([alt])==str(int(size)+1)
        assert fixed_extent([]) is None
        for case,bad in enumerate(([alt,matches[0]], [deepcopy(alt)], [deepcopy(alt)])):
            if case==1:bad[0].delegated.boundary_known=False
            if case==2:bad[0].delegated.fixed_octets=0
            try:fixed_extent(bad)
            except ValueError:pass
            else:raise AssertionError('unproved bound accepted')
        alt.delegated.boundary=0
        assert fixed_extent([alt]) is None
    plan,publish,tags=generate({**candidate,**derived})
    original=facts()
    assert len(original)==24 and len(candidate)==23 and len(derived)==1
    assert original=={**candidate,**derived},derived
    baseline,base_publish,base_tags=generate(original)
    assert shapes(plan)==shapes(baseline) and publish==base_publish and tags==base_tags
    assert plan==baseline
    from contextlib import redirect_stdout
    from io import StringIO
    def altered(remove):
        props={**candidate,**derived}
        for key in remove:del props[key]
        with redirect_stdout(StringIO()):
            other,pub,tag=generate(props)
        changed=sorted(o for o in plan.keys()|other.keys() if plan.get(o)!=other.get(o))
        if pub!=publish or tag!=tags:changed.append('bindings')
        return changed
    affected=0
    for key in sorted(candidate):
        changes=altered([key])
        print('O-DROP',*key,changes)
        affected+=bool(changes)
    assert affected==len(candidate)
    print('O-ABLATION',len(candidate),affected)
    remote=[key for key in candidate if key[0].startswith('RemoteUeContext.')]
    assert len(remote)==2
    for (site,k),v in sorted(candidate.items()):
        o,_,name=site.partition('.')
        field=fields.get((o,name))
        print('P-INPUT',site,k,v,bit(field) if field else '',guards.get((o,name)),(text_format.MessageToString(lens[o,name].length_derivation,as_one_line=True) if (o,name) in lens else ''),default_source(o,name))
    for o in ('CipheringDataSet','RemoteUeContext','ExtendedProtocolConfigurationOptions','QosRule','SorTransparentContainer','UeParametersUpdateTransparentContainer','ServiceLevelAaParameter','CiotSmallDataContainer','TnanInformation','ExtendedLadnEntry','ExtendedCagInformationListEntry'):
        print('P-MEMBERS',o,[(f.name,bit(f),group(o,f),f.number) for f in msgs[o].field])
    paired=altered(remote)
    assert paired==['RemoteUeContext']
    print('O-PAIRED-REMOVAL',remote,paired)
    print('O-FACTS',len(candidate),(M/'facts-o.in').stat().st_size,'PLAN-EQUAL',len(plan))
    t=shapes(plan);print('M-STEPS',len(plan),sum(map(len,t.values())))
    (M/'gen/plan.json').write_text(json.dumps(t,sort_keys=True))
    from objects import derive
    by={m.name+'#'+str(f.number):f for file in files for m in importlib.import_module(file[:-6]+'_pb2').DESCRIPTOR.message_types_by_name.values() for f in m.fields}
    derive(by,rr,links,c,n,M/'gen')
    test_backend(plan,publish,tags)
    sys.exit()
def verify():
    a=desc(L,'native');b=desc(T)
    def programs(ds):
        p={short(r.element_layout.element_message):r for r in rules(ds) if r.HasField('element_layout')}
        alias={r.id:id_for(o) for o,r in p.items()}
        for r in p.values():
            for s,g in flat(r.element_layout.steps):
                if s.element_layout_rule_id:s.element_layout_rule_id=alias[s.element_layout_rule_id]
        return p,alias
    old,aliases=programs(a);new,_=programs(b)
    x,y=shapes(old),shapes(new)
    for k in sorted(x.keys()|y.keys()):
        if x.get(k)!=y.get(k):
            print('M-DIFFSTEP',k,str([v for v in x.get(k,[]) if v not in y.get(k,[])])[:450],str([v for v in y.get(k,[]) if v not in x.get(k,[])])[:450])
    print('N-EXTRA',sorted(y.keys()-x.keys()),'MISSING',sorted(x.keys()-y.keys()))
    assert x.keys()<=y.keys() and len(x)==205 and sum(map(len,x.values()))==905
    # Compare effective call edges, not the presence of a link at a given tier.
    def canonical(ds,p):
        pub=set()
        for fd in ds.file:
            for m in fd.message_type:
                for e,k in ((n.nas_wire,'layout_rule_id'),(n.nas_ie,'value_layout_rule_id')):
                    if m.options.HasExtension(e) and getattr(m.options.Extensions[e],k):pub.add(m.name)
        for o in x:
            for step,g in flat(p[o].element_layout.steps):
                f=fields.get((o,step.field))
                if f and kind(step)=='FIELD' and short(f.type_name) in pub and not step.element_layout_rule_id:
                    step.element_layout_rule_id=id_for(short(f.type_name))
                if step.length_from_field and (o,step.length_from_field) in lens and [f.name for f in msgs[o].field[-2:]]==[step.length_from_field,step.field] and not lens[o,step.length_from_field].length_derivation.measured_field.field:
                    step.ClearField('length_from_field')
        return shapes({o:p[o] for o in x})
    left,right=canonical(a,old),canonical(b,new)
    assert left==right,[(k,left[k],right[k]) for k in x if left[k]!=right[k]][:2]
    def tree(steps):
        return [(kind(s),s.field,s.condition_rule_id,tree(s.steps)) for s in steps]
    assert all(tree(old[k].element_layout.steps)==tree(new[k].element_layout.steps) for k in x)
    assert all(old[k].readiness==new[k].readiness for k in x)
    def get(d,k):return json.loads((d/'gen'/k).read_text())
    norm=get(T,'norm.json')
    for file in b.file:
        if file.name not in files:continue
        for m in file.message_type:
            for f in m.field:
                f.ClearField('options')
                f.options.Extensions[n.nas].ParseFromString(bytes.fromhex(norm[P+m.name+'.'+f.name]))
    assert b.IsInitialized()
    (T/'gen/native.pb').write_bytes(b.SerializeToString())
    def meta(ds):
        out={}
        for file in ds.file:
            if file.name not in files:continue
            for m in file.message_type:
                for e,k in ((n.nas_wire,'layout_rule_id'),(n.nas_ie,'value_layout_rule_id')):
                    if m.options.HasExtension(e):
                        name=getattr(m.options.Extensions[e],k)
                        out[m.name,k]=aliases.get(name,name)
                for f in m.field:
                    a=f.options.Extensions[n.nas]
                    if a.element_layout_rule_id:a.element_layout_rule_id=aliases.get(a.element_layout_rule_id,a.element_layout_rule_id)
                    out[m.name,f.name]=a.SerializeToString(deterministic=True)
        return out
    p,q=meta(a),meta(b)
    delta=[k for k in p if p[k]!=q.get(k)]
    print('N-META',delta)
    for k in delta:
        if k[1] in ('layout_rule_id','value_layout_rule_id'):continue
        ff=fields[k]
        m=n.NasFieldMetadata.FromString(p[k])
        assert m.element_layout_rule_id==id_for(short(ff.type_name))
        m.ClearField('element_layout_rule_id')
        val=n.NasFieldMetadata.FromString(q[k])
        print('N-TMGI-META',str(m),str(val))
        assert not m.value_source and val.value_source=='wire'
        m.value_source=val.value_source
        assert m.SerializeToString(deterministic=True)==q[k]
    assert stubs(M)==stubs(L)==stubs(T)
    print('M-EQUAL',len(stubs(M)),len(norm),len(x),sum(map(len,x.values())))
    tm={P+m.name:m for fd in b.file if fd.name in files for m in fd.message_type}
    layouts={P+o:[s.field for s,g in flat(r.element_layout.steps) if s.field] for o,r in new.items()}
    out=T/'gen'
    def stream(owner,m):
        fs={f.name:f for f in m.field}
        seq=layouts.get(owner,list(fs))
        prev=None;unit=[]
        for key in seq:
            if key not in fs:prev=None;unit.append([key]);continue
            f=fs[key];a=f.options.Extensions[n.nas]
            if f.HasField('oneof_index') and not f.proto3_optional:
                group=m.oneof_decl[f.oneof_index].name
                if not unit or unit[-1]!=[group]:unit.append([group])
                prev=None;continue
            start=(a.bit_octet-1)*8+8-a.bit_msb if a.bit_octet and a.bit_width else None
            if start is not None and start==prev and start%8:unit[-1].append(key)
            else:unit.append([key])
            prev=start+a.bit_width if start is not None else None
        return ['|'.join(x) for x in unit]
    streams={name.split('.')[-1]:stream(name,m) for name,m in tm.items()}
    (out/'streams.json').write_text(json.dumps(streams))
    rows=[['owner','status','steps','clause','sequence']]
    for o,r in old.items():
        clause=re.search(r'clause ([0-9A-Za-z.]+)',r.spec_ref)[1]
        rows.append([o,n.NasRuleReadiness.Name(r.readiness).split('READINESS_')[-1],len(x[o]),clause,'|'.join(s[1] or s[0] for s in x[o])])
    dump('inventory',rows)
verify()
