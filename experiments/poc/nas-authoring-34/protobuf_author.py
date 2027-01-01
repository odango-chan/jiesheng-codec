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


def study():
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
    print('PB graph',dict(s),flush=True)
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

types=study()
if '--compare' in sys.argv:
    compare(types)
else:
    from pb_witnesses import fragments
    probe_values()
    fragments(types,s)
    print('PB witnesses',dict(s),flush=True)
    (report/'witnesses.json').write_text(json.dumps(s,indent=2,sort_keys=True))
