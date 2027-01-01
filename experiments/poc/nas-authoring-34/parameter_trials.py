"""Disposable parameterisation experiments for PR 68. Never imported by Load."""
from collections import Counter
import json
from pathlib import Path
import re
import subprocess
import sys
from types import SimpleNamespace

from google.protobuf import descriptor_pb2 as pb, descriptor_pool, message_factory

import protobuf_author as b
from protobuf_author import root, save, opt
from pb_witnesses import fragments

mode=sys.argv[2]
families=('Length','Size','Count','Selector','Fixed','Spare')
graph=b.all_types
public=b.public.DESCRIPTOR
out=root/'review'


def lower(t):
    if t.startswith('PositiveCount'):
        return t[8:]
    if t.startswith('Min3Count'):
        return t[4:]
    return t


def parameters(t):
    fixed={'Zero4':(4,0),'One1':(1,1),'Ones4':(4,15),'Fixed30':(5,30)}
    if t in fixed:
        w,v=fixed[t]
        return 'Fixed',f'b{w}_v{v}_'
    m=re.fullmatch('(Length|Size|Count|Selector|Spare)([0-9]+)',t)
    assert m,t
    return m[1],f'b{m[2]}_'


def recover(t,name):
    if t not in families:
        return t,name
    match=re.fullmatch(r'b([1-9][0-9]*)_(?:v([0-9]+)_)?(.+)',name)
    if not match or (t=='Fixed')!=(match[2] is not None):
        raise ValueError(name)
    w,v,n=match.groups()
    if t=='Fixed':
        bits=int(w)
        number=int(v)
        assert 0<=number<1<<bits
        if number==0:
            return 'Zero'+w,n
        if number==(1<<bits)-1:
            return ('One' if bits==1 else 'Ones')+w,n
        assert number.bit_length()==bits
        return 'Fixed'+v,n
    return t+w,n


def evidence(m,f):
    # Existing exact evidence only. Do not conflate an enclosing boundary
    # with the size of a member, or a u16 counter with SIZE(1..300).
    if f.is_repeated:
        return None
    if f.type==f.TYPE_BYTES:
        meta=m.GetOptions()
        if len(m.fields)==1 and meta.HasExtension(opt.IE):
            p=meta.Extensions[opt.IE]
        elif f.GetOptions().HasExtension(opt.M):
            p=f.GetOptions().Extensions[opt.M]
        else:
            return None
        if p.HasField('value_min_octets') and p.HasField('value_max_octets'):
            return (p.value_min_octets,p.value_max_octets)
    if re.fullmatch(r'(UInt|Length|Size)\d+',b.kind(f)):
        return 0,(1<<int(re.search(r'\d+


def inventory():
    assert mode=='reference'
    rows={}
    for file in (root/'source'/'nas.proto',root/'source'/'nas_ies.proto'):
        owner=None
        for i,line in enumerate(file.read_text().splitlines(),1):
            if line.startswith('message '):
                owner=line.split()[1]
            if '//' not in line or '..' not in line.split('//',1)[1]:
                continue
            m=graph[owner]
            name=line.split(' = ')[0].split()[-1]
            f=m.fields_by_name[name]
            lo,hi=re.search(r'(\d+)\.\.(MAX|\d+)',line).groups()
            lo,hi=int(lo),None if hi=='MAX' else int(hi)
            category='items' if f.is_repeated else 'octets' if f.type==f.TYPE_BYTES else (
                'measure' if b.kind(f).startswith(('Length','Size')) else 'integer')
            old=evidence(m,f)
            rows[owner,name]=dict(owner=owner,field=name,category=category,lo=lo,hi=hi,
                file=file.name,line=i,covered=old==(lo,hi),other=old)
    assert len(rows)==149
    save('parameter-ranges',list(rows.values()))
    print('Parameters range inventory',Counter((v['category'],v['covered']) for v in rows.values()),
          'distinct',len({(v['lo'],v['hi']) for v in rows.values()}),flush=True)
    return rows


def domain_decl(row,field):
    low,high=row['lo'],row['hi']
    tag='Size' if row['category'] in ('octets','items') else 'Range'
    pairs=([('UNSET',0)] if low else [])+[('MIN',low)]
    if high is not None:
        pairs.append(('MAX',high))
    values=' '.join(f'{field.upper()}_{suffix} = {v};' for suffix,v in pairs)
    return f'  enum {tag}_{field} {{ {values} }}'



def declaration(t):
    # Six constructor names. Each application is declared once. In this
    # variant the type spelling is immaterial to reconstruction.
    family,prefix=parameters(lower(t))
    bits=int(prefix.split('_')[0][1:])
    value=int(prefix.split('_')[1][1:]) if family=='Fixed' else None
    body=f'enum {family} {{ UNSET = 0; BITS = {bits}; }}'
    if value is not None:
        v=('VALUE_UNSET = 0; ' if value else '')+f'VALUE = {value};'
        body+=' enum Constant { '+v+' }'
    if lower(t)!=t:
        lo=3 if t.startswith('Min3') else 1
        body+=f' enum Size {{ SIZE_UNSET = 0; MIN = {lo}; MAX = {2**bits-1}; }}'
    return 'message '+t+' { '+body+' }\n'


def application(m):
    assert not m.field
    args={e.name:{v.name:v.number for v in e.value} for e in m.enum_type}
    family,=set(args)&set(families)
    bits=args[family]['BITS']
    fixed=args.get('Constant',{}).get('VALUE')
    assert (fixed is not None)==(family=='Fixed')
    if family=='Fixed':
        assert 0<=fixed<2**bits
        return recover(family,f'b{bits}_v{fixed}_value')[0],None
    size=args.get('Size')
    t=family+str(bits)
    if size:
        assert family=='Count' and size['MIN'] in (1,3) and size['MAX']==2**bits-1
        return ('Positive' if size['MIN']==1 else 'Min3')+t,(size['MIN'],size['MAX'])
    return t,None


def apply_public(label,k,field,limits):
    # A use may narrow a shared size but cannot enlarge it.
    if label!='public':
        return False
    fs=graph[k].fields
    f=graph[k].fields_by_name[field]
    if not f.is_repeated or f.index==0:
        return False
    t=b.kind(fs[f.index-1])
    if lower(t)==t:
        return False
    low=3 if t.startswith('Min3') else 1
    return (limits['lo'],limits['hi'])==(low,(1<<int(lower(t)[5:]))-1)


def write_trial(label,rows):
    path=root/'trials'/label
    for part in ('source','bindings','review'):
        (path/part).mkdir(exist_ok=True,parents=True)
    slots={k for k,m in public.message_types_by_name.items() if not m.fields}
    carriers=sorted(set(map(lower,slots)))
    assert len(carriers)==26
    for source in (root/'source').glob('*.proto'):
        data=source.read_text()
        if source.name=='nas_types.proto':
            data=re.sub(r'(?m)^message \w+ \{\}\n','',data)
            if label=='public':
                data+=''.join(declaration(t) for t in sorted(slots))
                (path/'source'/source.name).write_text(data)
                continue
            for t in (families if label=='six' else carriers):
                data+=(f'enum {t} {{ {t.upper()}_DERIVED = 0; }}\n' if label=='symbols'
                       else f'message {t} {{}}\n')
        elif source.name in ('nas.proto','nas_ies.proto'):
            def transform(chunk):
                k=chunk[1]
                text=chunk[0]
                replacements={}
                def convert(hit):
                    t,name=hit[1],hit[2]
                    if t not in slots or label=='public':
                        return hit[0]
                    t=lower(t)
                    if label=='six':
                        t,prefix=parameters(t)
                        replacements[name]=prefix+name
                        name=prefix+name
                    return t+' '+name+' = '
                text=re.sub(r'\b(\w+) (\w+) = (?=\d+)',convert,text)
                lines=[]
                for (owner,field),row in rows.items():
                    if owner!=k:
                        continue
                    if not row['covered'] and not apply_public(label,k,field,row):
                        lines.append(domain_decl(row,replacements.get(field,field)))
                text=re.sub(r'(?m)  // (?:zero octets, )?(?:SIZE \()?\d+\.\.(?:MAX|\d+)\)?$','',text)
                if lines:
                    front,tail=text.split('\n',1)
                    text=front+'\n'+'\n'.join(lines)+'\n'+tail
                return text
            data=re.sub(r'^message (\w+) \{.*?(?=^message |\Z)',transform,data,flags=re.M|re.S)
        (path/'source'/source.name).write_text(data)
    subprocess.run(['protoc','-I.',sys.argv[3],'--python_out=../bindings','--pyi_out=../bindings',
                    '--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    *sorted(p.name for p in (path/'source').glob('*.proto'))],cwd=path/'source',check=True)
    subprocess.run([sys.executable,'-B',__file__,str(path),label],check=True)
    return path


def field_type(f):
    return f.type_name.rsplit('.',1)[-1]


def read_domain(e,m):
    tag,name=e.name.split('_',1)
    fields={f.name:f for f in m.field}
    if name not in fields:
        raise ValueError('unbound '+e.name)
    f=fields[name]
    is_size=f.label==f.LABEL_REPEATED or f.type==f.TYPE_BYTES
    assert is_size==(tag=='Size')
    assert all(v.name.startswith(name.upper()+'_') for v in e.value)
    limits={v.name.rsplit('_',1)[1]:v.number for v in e.value}
    assert set(limits)<={'MIN','MAX','UNSET'}
    low,high=limits['MIN'],limits.get('MAX')
    if low<0 or (high is not None and low>high):
        raise ValueError('empty domain')
    return name,low,high


def project():
    # Normalize independently to the previous public vocabulary, retaining
    # all remaining descriptor data, including numeric oneof identities.
    ds=pb.FileDescriptorSet.FromString((root/'bindings'/'nas.pb').read_bytes())
    files={d.name:d for d in ds.file}
    types=files['nas_types.proto']
    slots={m.name for m in types.message_type if not m.field}|{e.name for e in types.enum_type}
    stats=Counter(messages=sum(not m.field for m in types.message_type),symbols=len(types.enum_type))
    instances={}
    if mode=='public':
        for m in types.message_type:
            if m.field:
                continue
            instances[m.name]=application(m)
            neutral=pb.DescriptorProto()
            neutral.CopyFrom(m)
            neutral.name='Anonymous'
            assert application(neutral)==instances[m.name]
            stats['public_enums']+=len(m.enum_type)
            stats['public_constants']+=sum(len(e.value) for e in m.enum_type)
        assert len(instances)==29
    observed={}
    changed=set()
    old=set()
    for file in [files['nas_ies.proto'],files['nas.proto']]:
        assert not file.source_code_info.location
        for m in file.message_type:
            limits={}
            for i in reversed(range(len(m.enum_type))):
                e=m.enum_type[i]
                if not e.name.startswith(('Size_','Range_')):
                    continue
                name,a,z=read_domain(e,m)
                assert name not in limits
                limits[name]=(a,z)
                stats['domain_constants']+=len(e.value)
                stats['domain_types']+=1
                del m.enum_type[i]
            for i,f in enumerate(m.field):
                t=field_type(f)
                actual=f.name
                if t in slots:
                    stats['positions']+=1
                    if mode=='public':
                        t,bounds=instances[t]
                        f.type_name='.nas.study.'+t
                        if bounds:
                            target=next(x for x in m.field[i+1:] if x.label==x.LABEL_REPEATED)
                            if target.name not in limits:
                                limits[target.name]=bounds
                                stats['shared_size']+=1
                            else:
                                lo,hi=limits[target.name]
                                assert bounds[0]<=lo<=hi<=bounds[1]
                                stats['narrower_size']+=1
                    elif mode!='reference':
                        t,new_name=recover(t,actual)
                        if actual!=new_name:
                            stats['renamed']+=1
                            f.name=new_name
                            f.json_name=re.sub(r'_([a-z0-9])',lambda x:x[1].upper(),new_name)
                            try:
                                recover(field_type(f),'neutral')
                            except ValueError:
                                stats['lost_on_rename']+=1
                        if t.startswith('Count'):
                            target=next(x for x in m.field[i+1:] if x.label==x.LABEL_REPEATED)
                            lo,hi=limits.get(target.name,(0,None))
                            if lo:
                                assert lo in (1,3)
                                t=('Positive' if lo==1 else 'Min3')+t
                                stats['min_from_size']+=1
                        f.type=f.TYPE_MESSAGE
                        f.type_name='.nas.study.'+t
                    old.add(t)
                if actual in limits:
                    observed[m.name+'.'+f.name]=list(limits[actual])
                elif mode!='reference':
                    prior=evidence(graph[m.name],graph[m.name].fields_by_name[actual])
                    if prior:
                        changed.add((m.name+'.'+f.name,prior))
    for i in reversed(range(len(types.message_type))):
        if not types.message_type[i].field:
            del types.message_type[i]
    del types.enum_type[:]
    for name in sorted(old):
        types.message_type.add(name=name)
    assert len(old)==29 and stats['positions']==264
    (out/'projection.pb').write_bytes(ds.SerializeToString(deterministic=True))
    (out/'domains.json').write_text(json.dumps(observed,sort_keys=True))
    (out/'independent.json').write_text(json.dumps(sorted(changed)))
    print('Parameters projection',mode,dict(stats),flush=True)
    return ds,observed,stats


def host_checks():
    b.probe_values()
    stats=Counter()
    for m in graph.values():
        for f in m.fields:
            t=f.message_type or f.enum_type
            if not t or t.file!=public or (f.message_type and t.fields):
                continue
            cls=message_factory.GetMessageClass(m)
            value=cls()
            assert not value.HasField(f.name)
            if f.enum_type:
                setattr(value,f.name,137)
                stats['unknown_enum']+=1
            else:
                getattr(value,f.name).SetInParent()
            y=cls.FromString(value.SerializeToString())
            assert y.HasField(f.name)
            if f.enum_type:
                assert getattr(y,f.name)==137
            stats['presence']+=1
    assert stats['presence']==264
    assert stats['unknown_enum']==(264 if mode=='symbols' else 0)
    print('Parameters host',mode,dict(stats),flush=True)


def type_check():
    folder=root/'bindings'
    lines=['import nas_ies_pb2 as m','from typing import assert_type',
           'rule = m.QosRule()','rule.dqr.value = False',
           'assert_type(rule.add_filters.filters.add(), m.PacketFilter)',
           'assert_type(rule.delete_filters.identifiers.add(), m.PacketFilterIdentifier)',
           'assert_type(m.SnssaiLocationValidityNsAos().nr_cgis.add(), m.SnssaiLocationValidityNrCgi)',
           'rule.WhichOneof("operation")','rule.dqr.HasField("value")',
           'assert_type(rule.qos_rule_identifier.value, int)']
    for k,m in graph.items():
        for f in m.fields:
            if f.is_repeated:
                lines.append(f'assert_type(m.{k}().{f.name}.add(), m.{b.kind(f)})')
            if f.containing_oneof and f.message_type and f.message_type.file==b.ies.DESCRIPTOR:
                lines.append(f'assert_type(m.{k}().{f.name}, m.{b.kind(f)})')
    lines+=['rule.add_filters.filters.add().no_such_identifier = 1',
            'rule.delete_filters.identifiers.add().identifier.value = "bad"']
    (out/'typing.py.txt').write_text('\n'.join(lines)+'\n')
    script=folder/'probe.py'
    script.write_text('\n'.join(lines)+'\n')
    proc=subprocess.run(['pyright','--outputjson',script.name],cwd=folder,stdout=subprocess.PIPE,text=True)
    result=json.loads(proc.stdout)
    (out/'pyright.json').write_text(proc.stdout)
    errors=[d for d in result['generalDiagnostics'] if d['severity']=='error']
    print('Parameters pyright',mode,len(lines),result['summary']['errorCount'],
          [e['message'][:145] for e in errors[:3]],flush=True)
    script.unlink()
    assert proc.returncode==1 and [x['range']['start']['line'] for x in errors]==[len(lines)-2,len(lines)-1]


def wire_checks(ds):
    # Descriptor-only NAS projection. Leave generated Python classes untouched
    # for the round trips. Use the same old witness suite and no alternate codec.
    pool=descriptor_pool.DescriptorPool()
    for d in ds.file:
        pool.Add(d)
    b.public=SimpleNamespace(DESCRIPTOR=pool.FindFileByName('nas_types.proto'))
    b.all_types={k:pool.FindMessageTypeByName(m.full_name) for k,m in graph.items()}
    b.frames={k:b.frame(m) for k,m in b.all_types.items() if b.frame(m)}
    b.products={k:m for k,m in b.all_types.items() if k not in b.frames}
    assert len(b.frames)==14 and len(b.products)==474
    types=b.study(trial=True)
    w=Counter()
    fragments(types,w,prefix='b16_' if mode=='six' else '')
    print('Parameters witnesses',mode,dict(w),flush=True)
    return w


def trials():
    host_checks()
    ds,domains,stats=project()
    w=wire_checks(ds)
    type_check()
    stats.update(source=sum(p.stat().st_size for p in (root/'source').glob('*.proto')),
                 descriptor=(root/'bindings'/'nas.pb').stat().st_size,
                 stub=sum(p.stat().st_size for p in (root/'bindings').glob('*.pyi')))
    print('Parameters results',mode,dict(stats),flush=True)
    (out/'parameters.json').write_text(json.dumps(dict(stats=stats,witness=w),indent=2))
    if mode!='reference':
        return
    raw=inventory()
    expected={k+'.'+f:[r['lo'],r['hi']] for (k,f),r in raw.items()}
    ref=(out/'projection.pb').read_bytes()
    for label in ('bounds','symbols','six','public'):
        candidate=write_trial(label,raw)
        check=candidate/'review'
        assert json.loads((check/'parameters.json').read_text())['witness']==w
        observed=json.loads((check/'domains.json').read_text())
        independent=dict(json.loads((check/'independent.json').read_text()))
        for key,limits in expected.items():
            assert observed.get(key,independent.get(key))==limits,(key,limits)
        assert set(observed)=={k+'.'+f for (k,f),r in raw.items() if not r['covered']}
        projection=(check/'projection.pb').read_bytes()
        if ref!=projection:
            left=pb.FileDescriptorSet.FromString(ref)
            right=pb.FileDescriptorSet.FromString(projection)
            for a,c in zip(left.file,right.file):
                if a!=c:
                    print('Parameters unequal',a.name,[x.name for x,y in zip(a.message_type,c.message_type) if x!=y][:10])
                    for x,y in zip(a.message_type,c.message_type):
                        if x!=y:
                            for u,v in zip(x.field,y.field):
                                if u!=v:
                                    print('Parameters first mismatch',u,v)
                                    break
                            break
        assert ref==projection
        print('Parameters equal',label,'5 files',len(expected),'ranges',flush=True)


if __name__=='__main__':
    trials()
,b.kind(f))[0]))-1


def inventory():
    assert mode=='reference'
    rows={}
    for file in (root/'source'/'nas.proto',root/'source'/'nas_ies.proto'):
        owner=None
        for i,line in enumerate(file.read_text().splitlines(),1):
            if line.startswith('message '):
                owner=line.split()[1]
            if '//' not in line or '..' not in line.split('//',1)[1]:
                continue
            m=graph[owner]
            name=line.split(' = ')[0].split()[-1]
            f=m.fields_by_name[name]
            lo,hi=re.search(r'(\d+)\.\.(MAX|\d+)',line).groups()
            lo,hi=int(lo),None if hi=='MAX' else int(hi)
            category='items' if f.is_repeated else 'octets' if f.type==f.TYPE_BYTES else (
                'measure' if b.kind(f).startswith(('Length','Size')) else 'integer')
            old=evidence(m,f)
            rows[owner,name]=dict(owner=owner,field=name,category=category,lo=lo,hi=hi,
                file=file.name,line=i,covered=old==(lo,hi),other=old)
    assert len(rows)==149
    save('parameter-ranges',list(rows.values()))
    print('Parameters range inventory',Counter((v['category'],v['covered']) for v in rows.values()),
          'distinct',len({(v['lo'],v['hi']) for v in rows.values()}),flush=True)
    return rows


def domain_decl(row,field):
    low,high=row['lo'],row['hi']
    tag='Size' if row['category'] in ('octets','items') else 'Range'
    pairs=([('UNSET',0)] if low else [])+[('MIN',low)]
    if high is not None:
        pairs.append(('MAX',high))
    values=' '.join(f'{field.upper()}_{suffix} = {v};' for suffix,v in pairs)
    return f'  enum {tag}_{field} {{ {values} }}'


def write_trial(label,rows):
    path=root/'trials'/label
    for part in ('source','bindings','review'):
        (path/part).mkdir(exist_ok=True,parents=True)
    slots={k for k,m in public.message_types_by_name.items() if not m.fields}
    carriers=sorted(set(map(lower,slots)))
    assert len(carriers)==26
    for source in (root/'source').glob('*.proto'):
        data=source.read_text()
        if source.name=='nas_types.proto':
            data=re.sub(r'(?m)^message \w+ \{\}\n','',data)
            for t in (families if label=='six' else carriers):
                data+=(f'enum {t} {{ {t.upper()}_DERIVED = 0; }}\n' if label=='symbols'
                       else f'message {t} {{}}\n')
        elif source.name in ('nas.proto','nas_ies.proto'):
            def transform(chunk):
                k=chunk[1]
                text=chunk[0]
                replacements={}
                def convert(hit):
                    t,name=hit[1],hit[2]
                    if t not in slots:
                        return hit[0]
                    t=lower(t)
                    if label=='six':
                        t,prefix=parameters(t)
                        replacements[name]=prefix+name
                        name=prefix+name
                    return t+' '+name+' = '
                text=re.sub(r'\b(\w+) (\w+) = (?=\d+)',convert,text)
                lines=[]
                for (owner,field),row in rows.items():
                    if owner!=k:
                        continue
                    if not row['covered']:
                        lines.append(domain_decl(row,replacements.get(field,field)))
                text=re.sub(r'(?m)  // (?:zero octets, )?(?:SIZE \()?\d+\.\.(?:MAX|\d+)\)?$','',text)
                if lines:
                    front,tail=text.split('\n',1)
                    text=front+'\n'+'\n'.join(lines)+'\n'+tail
                return text
            data=re.sub(r'^message (\w+) \{.*?(?=^message |\Z)',transform,data,flags=re.M|re.S)
        (path/'source'/source.name).write_text(data)
    subprocess.run(['protoc','-I.',sys.argv[3],'--python_out=../bindings','--pyi_out=../bindings',
                    '--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    *sorted(p.name for p in (path/'source').glob('*.proto'))],cwd=path/'source',check=True)
    subprocess.run([sys.executable,'-B',__file__,str(path),label],check=True)
    return path


def field_type(f):
    return f.type_name.rsplit('.',1)[-1]


def read_domain(e,m):
    tag,name=e.name.split('_',1)
    fields={f.name:f for f in m.field}
    if name not in fields:
        raise ValueError('unbound '+e.name)
    f=fields[name]
    is_size=f.label==f.LABEL_REPEATED or f.type==f.TYPE_BYTES
    assert is_size==(tag=='Size')
    assert all(v.name.startswith(name.upper()+'_') for v in e.value)
    limits={v.name.rsplit('_',1)[1]:v.number for v in e.value}
    assert set(limits)<={'MIN','MAX','UNSET'}
    low,high=limits['MIN'],limits.get('MAX')
    if low<0 or (high is not None and low>high):
        raise ValueError('empty domain')
    return name,low,high


def project():
    # Normalize independently to the previous public vocabulary, retaining
    # all remaining descriptor data, including numeric oneof identities.
    ds=pb.FileDescriptorSet.FromString((root/'bindings'/'nas.pb').read_bytes())
    files={d.name:d for d in ds.file}
    types=files['nas_types.proto']
    slots={m.name for m in types.message_type if not m.field}|{e.name for e in types.enum_type}
    stats=Counter(messages=sum(not m.field for m in types.message_type),symbols=len(types.enum_type))
    observed={}
    changed=set()
    old=set()
    for file in [files['nas_ies.proto'],files['nas.proto']]:
        assert not file.source_code_info.location
        for m in file.message_type:
            limits={}
            for i in reversed(range(len(m.enum_type))):
                e=m.enum_type[i]
                if not e.name.startswith(('Size_','Range_')):
                    continue
                name,a,z=read_domain(e,m)
                assert name not in limits
                limits[name]=(a,z)
                stats['domain_constants']+=len(e.value)
                stats['domain_types']+=1
                del m.enum_type[i]
            for i,f in enumerate(m.field):
                t=field_type(f)
                actual=f.name
                if t in slots:
                    stats['positions']+=1
                    if mode!='reference':
                        t,new_name=recover(t,actual)
                        if actual!=new_name:
                            stats['renamed']+=1
                            f.name=new_name
                            f.json_name=re.sub(r'_([a-z0-9])',lambda x:x[1].upper(),new_name)
                            try:
                                recover(field_type(f),'neutral')
                            except ValueError:
                                stats['lost_on_rename']+=1
                        if t.startswith('Count'):
                            target=next(x for x in m.field[i+1:] if x.label==x.LABEL_REPEATED)
                            lo,hi=limits.get(target.name,(0,None))
                            if lo:
                                assert lo in (1,3)
                                t=('Positive' if lo==1 else 'Min3')+t
                                stats['min_from_size']+=1
                        f.type=f.TYPE_MESSAGE
                        f.type_name='.nas.study.'+t
                    old.add(t)
                if actual in limits:
                    observed[m.name+'.'+f.name]=list(limits[actual])
                elif mode!='reference':
                    prior=evidence(graph[m.name],graph[m.name].fields_by_name[actual])
                    if prior:
                        changed.add((m.name+'.'+f.name,prior))
    for i in reversed(range(len(types.message_type))):
        if not types.message_type[i].field:
            del types.message_type[i]
    del types.enum_type[:]
    for name in sorted(old):
        types.message_type.add(name=name)
    assert len(old)==29 and stats['positions']==264
    (out/'projection.pb').write_bytes(ds.SerializeToString(deterministic=True))
    (out/'domains.json').write_text(json.dumps(observed,sort_keys=True))
    (out/'independent.json').write_text(json.dumps(sorted(changed)))
    print('Parameters projection',mode,dict(stats),flush=True)
    return ds,observed,stats


def host_checks():
    b.probe_values()
    stats=Counter()
    for m in graph.values():
        for f in m.fields:
            t=f.message_type or f.enum_type
            if not t or t.file!=public or (f.message_type and t.fields):
                continue
            cls=message_factory.GetMessageClass(m)
            value=cls()
            assert not value.HasField(f.name)
            if f.enum_type:
                setattr(value,f.name,137)
                stats['unknown_enum']+=1
            else:
                getattr(value,f.name).SetInParent()
            y=cls.FromString(value.SerializeToString())
            assert y.HasField(f.name)
            if f.enum_type:
                assert getattr(y,f.name)==137
            stats['presence']+=1
    assert stats['presence']==264
    assert stats['unknown_enum']==(264 if mode=='symbols' else 0)
    print('Parameters host',mode,dict(stats),flush=True)


def type_check():
    folder=root/'bindings'
    lines=['import nas_ies_pb2 as m','from typing import assert_type',
           'rule = m.QosRule()','rule.dqr.value = False',
           'assert_type(rule.add_filters.filters.add(), m.PacketFilter)',
           'assert_type(rule.delete_filters.identifiers.add(), m.PacketFilterIdentifier)',
           'assert_type(m.SnssaiLocationValidityNsAos().nr_cgis.add(), m.SnssaiLocationValidityNrCgi)',
           'rule.WhichOneof("operation")','rule.dqr.HasField("value")',
           'assert_type(rule.qos_rule_identifier.value, int)']
    for k,m in graph.items():
        for f in m.fields:
            if f.is_repeated:
                lines.append(f'assert_type(m.{k}().{f.name}.add(), m.{b.kind(f)})')
            if f.containing_oneof and f.message_type and f.message_type.file==b.ies.DESCRIPTOR:
                lines.append(f'assert_type(m.{k}().{f.name}, m.{b.kind(f)})')
    lines+=['rule.add_filters.filters.add().no_such_identifier = 1',
            'rule.delete_filters.identifiers.add().identifier.value = "bad"']
    (out/'typing.py.txt').write_text('\n'.join(lines)+'\n')
    script=folder/'probe.py'
    script.write_text('\n'.join(lines)+'\n')
    proc=subprocess.run(['pyright','--outputjson',script.name],cwd=folder,stdout=subprocess.PIPE,text=True)
    result=json.loads(proc.stdout)
    (out/'pyright.json').write_text(proc.stdout)
    errors=[d for d in result['generalDiagnostics'] if d['severity']=='error']
    print('Parameters pyright',mode,len(lines),result['summary']['errorCount'],
          [e['message'][:145] for e in errors[:3]],flush=True)
    script.unlink()
    assert proc.returncode==1 and [x['range']['start']['line'] for x in errors]==[len(lines)-2,len(lines)-1]


def wire_checks(ds):
    # Descriptor-only NAS projection. Leave generated Python classes untouched
    # for the round trips. Use the same old witness suite and no alternate codec.
    pool=descriptor_pool.DescriptorPool()
    for d in ds.file:
        pool.Add(d)
    b.public=SimpleNamespace(DESCRIPTOR=pool.FindFileByName('nas_types.proto'))
    b.all_types={k:pool.FindMessageTypeByName(m.full_name) for k,m in graph.items()}
    b.frames={k:b.frame(m) for k,m in b.all_types.items() if b.frame(m)}
    b.products={k:m for k,m in b.all_types.items() if k not in b.frames}
    assert len(b.frames)==14 and len(b.products)==474
    types=b.study(trial=True)
    w=Counter()
    fragments(types,w,prefix='b16_' if mode=='six' else '')
    print('Parameters witnesses',mode,dict(w),flush=True)
    return w


def trials():
    host_checks()
    ds,domains,stats=project()
    w=wire_checks(ds)
    type_check()
    stats.update(source=sum(p.stat().st_size for p in (root/'source').glob('*.proto')),
                 descriptor=(root/'bindings'/'nas.pb').stat().st_size,
                 stub=sum(p.stat().st_size for p in (root/'bindings').glob('*.pyi')))
    print('Parameters results',mode,dict(stats),flush=True)
    (out/'parameters.json').write_text(json.dumps(dict(stats=stats,witness=w),indent=2))
    if mode!='reference':
        return
    raw=inventory()
    expected={k+'.'+f:[r['lo'],r['hi']] for (k,f),r in raw.items()}
    ref=(out/'projection.pb').read_bytes()
    for label in ('bounds','symbols','six'):
        candidate=write_trial(label,raw)
        check=candidate/'review'
        assert json.loads((check/'parameters.json').read_text())['witness']==w
        observed=json.loads((check/'domains.json').read_text())
        independent=dict(json.loads((check/'independent.json').read_text()))
        for key,limits in expected.items():
            assert observed.get(key,independent.get(key))==limits,(key,limits)
        assert set(observed)=={k+'.'+f for (k,f),r in raw.items() if not r['covered']}
        projection=(check/'projection.pb').read_bytes()
        if ref!=projection:
            left=pb.FileDescriptorSet.FromString(ref)
            right=pb.FileDescriptorSet.FromString(projection)
            for a,c in zip(left.file,right.file):
                if a!=c:
                    print('Parameters unequal',a.name,[x.name for x,y in zip(a.message_type,c.message_type) if x!=y][:10])
                    for x,y in zip(a.message_type,c.message_type):
                        if x!=y:
                            for u,v in zip(x.field,y.field):
                                if u!=v:
                                    print('Parameters first mismatch',u,v)
                                    break
                            break
        assert ref==projection
        print('Parameters equal',label,'5 files',len(expected),'ranges',flush=True)


if __name__=='__main__':
    trials()
