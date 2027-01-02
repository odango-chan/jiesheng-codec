"""Descriptor-only audit of the direct Editions source. No production dependencies."""
from collections import Counter
import csv
import json
from pathlib import Path
import re
import sys

from google.protobuf import descriptor_pb2, message_factory

root=Path(sys.argv[1])
report=root/'review'
sys.path.insert(0,str(root/'bindings'))
import nas_pb2 as messages
import nas_ies_pb2 as ies
import nas_types_pb2 as public
import nas_numbers_pb2 as numbers
import nas_options_pb2 as opt

s=Counter()
all_types={m.name:m for mod in (messages,ies) for m in mod.DESCRIPTOR.message_types_by_name.values()}


def kind(f):
    return (f.message_type or f.enum_type).name if f.message_type or f.enum_type else (
        'bytes' if f.type==f.TYPE_BYTES else 'string')


def frame(m):
    """Recognize frames by their complete structure, not a type name or IEI."""
    if len(m.fields) not in (2,3) or m.fields[-1].name!='value' or m.oneofs:
        return None
    prefix=tuple(map(kind,m.fields[:-1]))
    return {('Length8',):'LV',('Selector4',):'TV4',('Selector8','Length8'):'TLV',
            ('Selector8','Length16'):'TLV-E',('Selector16','Length8'):'WideTLV',
            ('Selector16','Length16'):'WideTLV-E'}.get(prefix)


frames={k:frame(m) for k,m in all_types.items() if frame(m)}
products={k:m for k,m in all_types.items() if k not in frames}
roots={k for k,m in products.items() if m.GetOptions().HasExtension(opt.MESSAGE)}


def upper(name):
    return re.sub('([a-z])([A-Z])',r'\1_\2',name).upper()


def keymap(m,group):
    # An explicit numeric symbol must match the full canonical group + arm.
    # Never zip arms with enum order or reuse PB field numbers.
    name=''.join(t.capitalize() for t in group.name.split('_'))+'Key'
    candidates=[]
    if name in m.enum_types_by_name:
        candidates.append(('',m.enum_types_by_name[name]))
    else:
        for member in m.fields:
            if member.enum_type and not member.containing_oneof:
                e=member.enum_type
                candidates.append((upper(e.name)+'_',e))
    found=[]
    for prefix,e in candidates:
        symbols=e.values_by_name
        result={}
        for a in group.fields:
            symbol=prefix+group.name.upper()+'_'+a.name.upper()
            if symbol in symbols:
                result[a.name]=symbols[symbol].number
        if result:
            assert len(set(result.values()))==len(result)
            found.append(result)
    assert len(found)<=1,(m.name,group.name)
    return found[0] if found else {}


def basic(f):
    t=kind(f)
    a={'type':t,'name':f.name}
    if f.enum_type:
        scope=f.enum_type.containing_type.name
        assert re.fullmatch('Code[0-9]+',scope)
        a['bits']=int(scope[4:])
    elif t=='Boolean':
        a['bits']=1
    elif t=='Digit':
        a['bits']=4
    elif t.startswith('Octets'):
        n=int(t[6:])
        a.update(type='OCTET STRING',size=(n,n),bits=8*n)
    elif t=='bytes':
        a['type']='OCTET STRING'
    elif t in public.DESCRIPTOR.message_types_by_name:
        a['bits']={'Fixed30':5}.get(t,int(re.search(r'(\d+)$',t)[1]))
        if t.startswith(('Zero','Spare')):
            a['restricted-to']=(0,0)
    return a


def study(trial=False):
    ds=descriptor_pb2.FileDescriptorSet.FromString((root/'bindings/nas.pb').read_bytes())
    local=[fd for fd in ds.file if fd.package=='nas.study']
    assert len(local)==5
    assert {e.name for fd in local for e in fd.extension}=={'IE','MESSAGE','M','O','C','SEND'}
    assert not any(fd.source_code_info.location for fd in local)
    assert not any(re.search(r'\bCOMPONENT\b',p.read_text()) for p in (root/'source').glob('*.proto'))
    s.update(products=len(products),roots=len(roots),frames=len(frames),
             public_types=len(public.DESCRIPTOR.message_types_by_name),
             named_domains=sum(len(m.enum_types) for m in numbers.DESCRIPTOR.message_types_by_name.values()))
    types={}
    for k,m in products.items():
        meta=m.GetOptions()
        target=types[k]={'members':[]}
        seq=target['members']
        keys={g.name:keymap(m,g) for g in m.oneofs}
        s['choices']+=len(keys)
        if meta.HasExtension(opt.IE):
            s['ies']+=1
        pending=None
        for f in m.fields:
            s['slots']+=1
            options=f.GetOptions()
            a=basic(f)
            if kind(f) in frames:
                a.update(type=frames[kind(f)])
                a['actual-parameters']=[basic(f.message_type.fields[-1])]
            roles=[e for e in (opt.M,opt.O,opt.C) if options.HasExtension(e)]
            if roles:
                role,=roles
                p=options.Extensions[role]
                a['optional']=role!=opt.M
                s['occurrences']+=1
                if p.HasField('iei'):
                    a['tag']={'number':p.iei}
                if p.format and p.format!=opt.V:
                    a.update(type=opt.NasIeFormat.Name(p.format).replace('_','-'))
                    a['actual-parameters']=[basic(f)]
                if p.wire_role in (opt.EPD,opt.MESSAGE_CODE,opt.SPARE,opt.PLAIN):
                    head=meta.Extensions[opt.MESSAGE]
                    const={opt.EPD:head.extended_protocol_discriminator,
                           opt.MESSAGE_CODE:head.message_type_code,opt.SPARE:0,opt.PLAIN:0}[p.wire_role]
                    a['restricted-to']=(const,const)
            if len(m.fields)==1 and meta.HasExtension(opt.IE) and kind(f)=='bytes':
                ie=meta.Extensions[opt.IE]
                if ie.HasField('value_min_octets') and ie.HasField('value_max_octets'):
                    a['size']=(ie.value_min_octets,ie.value_max_octets)
            if re.fullmatch(r'(Positive|Min3)?Count\d+',kind(f)):
                assert pending is None
                lo=3 if kind(f).startswith('Min3') else int(kind(f).startswith('Positive'))
                pending=(f.name,lo,2**a['bits']-1)
            if f.is_repeated:
                s['lists']+=1
                a={'type':'SEQUENCE OF','name':f.name,'element':a}
                if pending:
                    a['source'],lo,hi=pending
                    a['size']=(lo,hi)
                    s['bindings']+=1
                    pending=None
            if f.containing_oneof:
                g=f.containing_oneof
                if f==g.fields[0]:
                    seq.append({'type':'CHOICE','name':g.name,'members':[]})
                s['arms']+=1
                if f.name in keys[g.name]:
                    a['tag']={'number':keys[g.name][f.name]}
                    s['keyed']+=1
                seq[-1]['members'].append(a)
            else:
                seq.append(a)
        assert pending is None,k
        if len(seq)==1 and seq[0]['type']=='CHOICE':
            types[k]=seq[0]
    assert all(m.GetOptions().Extensions[opt.MESSAGE].extended_protocol_discriminator in (46,126)
               for k,m in products.items() if k in roots)
    assert sum(m.GetOptions().Extensions[opt.MESSAGE].message_type_code>0
               for k,m in products.items() if k in roots)==57
    print('PB graph',dict(s),flush=True)
    if trial:
        return types
    assert (len(products),len(roots),s['ies'],s['lists'],s['choices'],s['arms'],s['bindings'])==(474,58,178,100,39,183,32)
    return types


def probe_values():
    for m in all_types.values():
        cls=message_factory.GetMessageClass(m)
        assert cls.FromString(cls().SerializeToString())==cls()
        for f in m.fields:
            x=cls()
            if f.is_repeated:
                getattr(x,f.name).add()
            else:
                assert f.has_presence and not x.HasField(f.name)
                if f.message_type:
                    item=getattr(x,f.name)
                    item.SetInParent()
                    if f.message_type.file==public.DESCRIPTOR and f.message_type.fields:
                        inner=f.message_type.fields[0]
                        assert not item.HasField(inner.name)
                        setattr(item,inner.name,inner.default_value)
                        assert item.HasField(inner.name)
                        s['explicit_inner']+=1
                else:
                    setattr(x,f.name,f.default_value)
            y=cls.FromString(x.SerializeToString())
            assert y==x
            if f.is_repeated:
                assert len(getattr(y,f.name))==1
            else:
                assert y.HasField(f.name)
            if f.containing_oneof:
                assert y.WhichOneof(f.containing_oneof.name)==f.name
                s['python_arms']+=1
            s['python_fields']+=1
    print('PB classes',dict(s),flush=True)


def save(name,rows):
    with (report/(name+'.csv')).open('w',newline='') as stream:
        w=csv.DictWriter(stream,fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


def flat(t):
    if t.get('type')=='CHOICE':
        return t['members']
    return [a for x in t['members'] for a in x.get('members',[x])]



def sensitivity():
    """Can the new file descriptors distinguish the four earlier erasures?"""
    from google.protobuf import descriptor_pool
    raw=(root/'bindings/nas.pb').read_bytes()
    def snapshot(edit):
        ds=descriptor_pb2.FileDescriptorSet.FromString(raw)
        files={fd.name:fd for fd in ds.file}
        index={m.name:m for fd in ds.file for m in fd.message_type}
        if edit=='count':
            index['QosAddFilters'].field[0].type_name='.nas.study.Count4'
        elif edit=='length':
            index['QosRule'].field[1].type_name='.nas.study.Length8'
        elif edit=='epco':
            index['WideTLVERequestedQosRules'].field[1].type_name='.nas.study.Length8'
        elif edit=='key':
            domain=next(e for e in index['Code8'].enum_type if e.name=='QosFlowParameterIdentifier')
            for v in domain.value:
                if v.number in (2,3):
                    v.number=5-v.number
        elif edit=='pb_number':
            for f in index['QosFlowParameter'].field:
                f.number+=100
        pool=descriptor_pool.DescriptorPool()
        for fd in files.values():
            pool.Add(fd)
        def find(n):
            return pool.FindMessageTypeByName('nas.study.'+n)
        m=find('QosFlowParameter')
        return (kind(find('QosAddFilters').fields[0]),kind(find('QosRule').fields[1]),
                frame(find('WideTLVERequestedQosRules')),keymap(m,m.oneofs[0])['gfbr_uplink'])
    ref=snapshot('')
    assert ref==('PositiveCount4','Length16','WideTLV-E',2)
    assert snapshot('pb_number')==ref
    for i,(edit,expected) in enumerate(zip(('count','length','epco','key'),('Count4','Length8','WideTLV',3))):
        other=snapshot(edit)
        assert other==(*ref[:i],expected,*ref[i+1:])
        s['distinguished_mutations']+=1



def audit_choices(types):
    # Read-only linkage AFTER all descriptor interpretation. None of the
    # following data is passed to the fragment checks or the compiler.
    with open('docs/archive/through-m/choices-v8.csv') as stream:
        old={(r['choice'].split('.')[0],r['member']):r for r in csv.DictReader(stream)}
    rows=[]
    for k,m in products.items():
        by_name={a['name']:a for a in flat(types[k])}
        for g in m.oneofs:
            for f in g.fields:
                prev=old.get((k,f.name),{})
                code=by_name[f.name].get('tag',{}).get('number')
                simple=re.fullmatch(r'\w+=(\d+)',prev.get('predicate',''))
                if simple and code is not None:
                    assert code==int(simple[1]),(k,f.name,code,prev)
                    s['archive_simple_keys']+=1
                rows.append(dict(owner=k,group=g.name,arm=f.name,number=f.number,key=code,
                                 evidence='single code' if code is not None else 'no unique local code',
                                 historical_predicate=prev.get('predicate','')))
    assert sum(r['key'] is None for r in rows)==19
    save('choices',rows)

    # Index human notes for review. The descriptor was built without source
    # locations. Only record what is visible and where another limit exists.
    notes=[]
    for file in ('nas.proto','nas_ies.proto'):
        owner=''
        for n,line in enumerate((root/'source'/file).read_text().splitlines(),1):
            if line.startswith('message '):
                owner=line.split()[1]
            if ';  //' not in line:
                continue
            decl,note=line.split(';  //',1)
            name=decl.split(' = ')[0].split()[-1]
            m=products[owner]
            info=next(a for a in flat(types[owner]) if a['name']==name)
            has_size='size' in info
            notes.append(dict(file=file,line=n,owner=owner,field=name,note=note.strip(),
                              descriptor_extent=info.get('size','') if has_size else '',
                              review='check tighter limit' if has_size else 'review independent evidence'))
    save('notes',notes)
    s['review_notes']=len(notes)


def compare(types):
    # These snapshots share extension numbers. Keep the oracle in a private pool.
    from google.protobuf import descriptor_pool
    from google.protobuf.json_format import MessageToDict
    pool=descriptor_pool.DescriptorPool()
    data=(root/'previous/all.pb').read_bytes()
    for fd in descriptor_pb2.FileDescriptorSet.FromString(data).file:
        pool.Add(fd)
    cl=message_factory.GetMessageClass(pool.FindMessageTypeByName('google.protobuf.FileDescriptorSet'))
    ex={n:pool.FindExtensionByName('ca.protocol.nas.'+n) for n in
        ['M','C','O','SEND','IE','MESSAGE','MODULE','COMPONENT']}
    old={m.name:m for fd in cl.FromString(data).file if fd.options.HasExtension(ex['MODULE'])
         for m in fd.message_type}
    assert set(old)==set(products)
    assert roots=={k for k,m in old.items() if m.options.HasExtension(ex['MESSAGE'])}
    def plain(obj):
        return MessageToDict(obj,preserving_proto_field_name=True,use_integers_for_enums=True)
    rows=[]
    audit=[]
    graph={}
    for k,m in old.items():
        current=products[k]
        if k in roots:
            prior=plain(m.options.Extensions[ex['MESSAGE']])
            now=plain(current.GetOptions().Extensions[opt.MESSAGE])
            assert all(now.get(n)==prior.get(n) for n in ('extended_protocol_discriminator','message_type_code','direction')),(k,now,prior)
        if m.options.HasExtension(ex['IE']):
            old_ie=plain(m.options.Extensions[ex['IE']])
            new_ie=plain(current.GetOptions().Extensions[opt.IE])
            for n in ['clause','value_min_octets','value_max_octets']:
                assert old_ie.get(n)==new_ie.get(n),(k,n,old_ie.get(n),new_ie.get(n))
        actual={a['name']:a for a in flat(types[k])}
        added={n for n in actual if n.startswith('spare_region_')}
        if k=='UnknownServiceLevelAaParameter':
            added.add('parameter_type')
        moved={'parameter_type','length'} if k=='ServiceLevelAaParameter' else set()
        assert set(actual)-added=={f.name for f in m.field}-moved,k
        graph[k]=[]
        for f in m.field:
            name=f.name
            comp=f.options.HasExtension(ex['COMPONENT'])
            role=next((z for z in ('M','C','O','COMPONENT') if f.options.HasExtension(ex[z])),None)
            p=plain(f.options.Extensions[ex[role]]) if role else {}
            rec=dict(owner=k,field=name,old_number=f.number,old_role=role or '',new_number='',new_type='',
                     evidence='',unproven='')
            rows.append(rec)
            s['historical']+=1
            s['annotations']+=int(comp)
            if 'bit_width' in p:
                s['width_inputs']+=1
            if name in moved:
                if name=='parameter_type':
                    assert p['bit_width']==8 and kind(products['UnknownServiceLevelAaParameter'].fields[0])=='ServiceLevelAaParameterType'
                    s['branch_specific_width']+=1
                rec.update(evidence='framed choice',unproven='unknown or invalid envelope')
                continue
            a=actual[name]
            f2=current.fields_by_name[name]
            rec.update(new_number=f2.number,new_type=kind(f2))
            tests=['identity']
            if k in roots:
                assert role in ('M','C','O')
                opts=f2.GetOptions()
                attr=getattr(opt,role)
                assert opts.HasExtension(attr)
                assert p==plain(opts.Extensions[attr]),(k,name,p,plain(opts.Extensions[attr]))
                assert list(map(plain,f.options.Extensions[ex['SEND']]))==list(map(plain,opts.Extensions[opt.SEND]))
                s['root_roles']+=1
                s['send']+=len(opts.Extensions[opt.SEND])
                tests.append('full occurrence')
            elif comp:
                assert not f2.GetOptions().ListFields(),(k,name)
            assert f2.is_repeated==(f.label==3)
            assert bool(f2.containing_oneof)==f.HasField('oneof_index')
            if f2.containing_oneof:
                names={v.name for v in m.field if v.HasField('oneof_index') and v.oneof_index==f.oneof_index}
                assert names=={v.name for v in f2.containing_oneof.fields}
                tests.append('choice peers')
            old_type=f.type_name.split('.')[-1]
            base=a.get('element',a.get('actual-parameters',[a])[0])
            if old_type in old:
                assert base['type']==old_type,(k,name,base,old_type)
                graph[k].append(old_type)
            if 'count_source_field' in p:
                assert a['source']==p['count_source_field'],(k,name)
                tests.append('count source')
                s['count_match']+=1
            if 'bit_width' in p:
                if (k,name)==('FiveGsmCapability','spare_octets'):
                    assert p['bit_width']==80 and base['type']=='OCTET STRING'
                    s['variable_spare']+=1
                    tests.append('variable spare exception')
                else:
                    assert base.get('bits')==p['bit_width'],(k,name,p['bit_width'],base)
                    s['widths']+=1
                    tests.append('width')
            if 'iei' in p:
                assert a['tag']['number']==p['iei'],(k,name)
                s['iei']+=1
                tests.append('iei')
            if 'discriminator' in p:
                assert a.get('tag',{}).get('number')==p['discriminator'],(k,name,p,a)
                s['explicit_keys']+=1
                tests.append('key')
            if p.get('format'):
                family=opt.NasIeFormat.Name(p['format']).replace('_','-')
                if family!='V':
                    expected=('Wide' if p.get('iei_width_bits')==16 else '')+family
                    assert a['type']==expected,(k,name,a,expected)
                tests.append('format')
                s['formats']+=1
            # Test coverage only. Do not claim equivalence for unchecked properties.
            rec['evidence']=' | '.join(tests)
            rec['unproven']=' | '.join(sorted(set(p)-{'bit_width','iei','format','count_source_field',
                                                        'discriminator','iei_width_bits'})) if k not in roots else ''
            if rec['unproven']:
                audit.append(dict(owner=k,field=name,old_role=role,old_number=f.number,properties=p,
                                  unchecked=rec['unproven'].split(' | ')))
            if comp and rec['unproven']:
                s['annotations_with_unchecked_properties']+=1
    (report/'attribute-input.json').write_text(json.dumps(audit,sort_keys=True,indent=2))
    print('PB comparison',dict(s),flush=True)
    assert (s['historical'],s['annotations'],s['widths'],s['count_match'])==(1973,553,370,32)
    assert (s['width_inputs'],s['branch_specific_width'],s['variable_spare'])==(372,1,1)
    assert (s['formats'],s['iei'],s['explicit_keys'])==(683,377,77)
    starts=roots|(set(graph)-{n for children in graph.values() for n in children})
    def walk(k,parents):
        assert k not in parents
        out=Counter(previous=len(old[k].field),slots=len(products[k].fields),
                    logical=sum(not a.name.startswith('spare_region_') for a in products[k].fields))
        for n in graph[k]:
            out.update(walk(n,parents|{k}))
        return out
    paths=[dict(entry=k,**walk(k,set())) for k in sorted(starts)]
    assert len(paths)==64
    for n in ('previous','slots','logical'):
        s[n+'_paths']=sum(r[n] for r in paths)
    assert s['previous_paths']==9238 and s['logical_paths']==9212
    save('roots',paths)
    save('members',rows)
    with open('docs/archive/through-m/length-boundary-v8.csv') as stream:
        for row in csv.DictReader(stream):
            k=row['owner']
            if k not in products:
                continue
            seq=types[k]['members']
            ix=next((i for i,g in enumerate(seq) if g['name']==row['prefix']),None)
            if ix is None or row['source']!='derived':
                continue
            named=row['measure']=='NAMED_FIELD_OCTETS'
            assert seq[ix]['type']==('Size' if named else 'Length')+row['effective_bits'],(k,row)
            assert ix+1<len(seq)
            if named:
                assert seq[ix+1]['name']==row['target'],(k,row)
            s['single_measure' if named else 'suffix_measure']+=1
    assert s['single_measure']+s['suffix_measure']==78
    with open('docs/archive/through-m/choices-v8.csv') as stream:
        for row in csv.DictReader(stream):
            if row['choice']=='N3qaiParameter.contents':
                alt=next(a for a in flat(types['N3qaiParameter']) if a['name']==row['member'])
                if row['predicate']=='otherwise':
                    assert 'tag' not in alt
                else:
                    assert alt['tag']['number']==int(row['predicate'].split('=')[1])
                s['n3qai_arms']+=1
    assert s['n3qai_arms']==16
    audit_choices(types)
    print('PB evidence',dict(s),flush=True)
    (report/'comparison.json').write_text(json.dumps(s,indent=2,sort_keys=True))

if __name__=='__main__':
    types=study()
    if '--compare' in sys.argv:
        compare(types)
    else:
        from pb_witnesses import fragments
        probe_values()
        sensitivity()
        fragments(types,s)
        print('PB witnesses',dict(s),flush=True)
        (report/'witnesses.json').write_text(json.dumps(s,indent=2,sort_keys=True))
