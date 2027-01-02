"""Inspect candidate bindings in a fresh process. No source-name protocol dispatch."""
import csv
from nested_probe import (ie,api,o,sys,json,root,stats,write,take,width,attribute,intervals,
                          shared,shapes,product_read,product_write,require,rejects,Path,
                          message_factory,product)
plan=json.loads((root.parent/'plan.json').read_text())
owners=ie.DESCRIPTOR.message_types_by_name
fields={m.name+'.'+f.name:f for m in owners.values() for f in m.fields}
factor=root.name=='shared'


def inspect():
    frames=set()
    for k,f in fields.items():
        t=f.message_type
        if t and not t.fields:
            stats['lengths']+=int(any(e in t.enum_types_by_name for e in ('Length','ItemLength')))
            stats['counts']+=int('Count' in t.enum_types_by_name)
        if f.is_repeated and any(f.GetOptions().HasExtension(e) for e in (o.M,o.C,o.O)):
            if attribute(f).HasField('format'):
                frames.add(k)
    assert frames==set(plan['item']),(frames^set(plan['item']))
    assert stats['lengths']==18 and stats['counts']==(29 if factor else 32),stats
    assert not any(n in owners for n in plan['removed'])
    for k,(parent,fmt) in plan['outer'].items():
        f=fields[k]
        p=fields[parent]
        assert p.message_type==f.containing_type and not p.is_repeated
        assert width(p)=={'LV':1,'LV_E':2}[fmt]
        stats['outer']+=1
    for k,(_,fmt) in plan['single'].items():
        f=fields[k]
        assert not f.is_repeated and width(f)==1
        for length in shapes(f.message_type,shared):
            v=bytes(range(length))
            parent=message_factory.GetMessageClass(f.containing_type)()
            getattr(parent,f.name).CopyFrom(product_read(f.message_type,v,shared))
            y=type(parent).FromString(parent.SerializeToString())
            assert write(width(f),product_write(getattr(y,f.name)))==bytes([length])+v
            stats['single']+=1
    assert stats['single']==30


def replay(f,r,member,raw):
    a=attribute(f)
    require(a.format==o.TLV and raw[0]==a.iei)
    v,end=take(1,raw+b'!',1,len(raw))
    require(end==len(raw))
    (low,k),=intervals(r.GetOptions().Extensions[ie.CONSTRAINT].size)
    logical=f.GetOptions().HasExtension(ie.CONSTRAINT)
    if logical or a.HasField('sequence_of'):
        c=f.GetOptions().Extensions[ie.CONSTRAINT] if logical else a
        (lo,hi),=intervals(c.sequence_of.size)
        low,k=max(low,lo),min(k,hi)
    n=width(member)
    sizes=shapes(member.message_type,shared)
    ordinary=low*(n+min(sizes))<=len(v)<=k*(n+max(sizes))
    msg=message_factory.GetMessageClass(f.message_type)()
    items=getattr(msg,r.name)
    pos=0
    while pos<len(v) and (logical or len(items)<k):
        try:
            body,pos=take(n,v,pos,len(v))
            child=product_read(member.message_type,body,shared)
        except ValueError:
            return [ordinary,['absent',0,len(v),None,None]]
        items.add().CopyFrom(child)
    restored=type(msg).FromString(msg.SerializeToString())
    rows=getattr(restored,r.name)
    data=b''.join(write(n,product_write(x)) for x in rows)
    assert data==v[:pos]
    result=bytes([a.iei])+write(1,data) if low<=len(rows)<=k else None
    return [ordinary,['prefix' if pos<len(v) else 'complete',len(rows),len(v),data.hex(),
                      result.hex() if result is not None else None]]


def lists(oracle):
    for owner in api.DESCRIPTOR.message_types_by_name.values():
        for f in owner.fields:
            m=f.message_type
            if m is None or len(m.fields)!=1 or not m.fields[0].is_repeated:
                continue
            r=m.fields[0]
            if not r.GetOptions().HasExtension(ie.CONSTRAINT) or r.message_type is None:
                continue
            member=r
            if member.message_type is None or not member.message_type.GetOptions().HasExtension(ie.TYPE_CONSTRAINT):
                continue
            if not stats['scope_collision']:
                parts=[bytes.fromhex(v) for v in ['01','02 00 00 00']]
                t=member.message_type
                framed=b''.join(write(width(member),product_write(product_read(t,v,shared))) for v in parts)
                wrong=write(1,b''.join(parts))
                assert framed.hex()=='01010402000000' and wrong.hex()=='050102000000'
                v,end=take(1,wrong,0,len(wrong))
                assert product_write(product_read(t,v,shared))==v and end==len(wrong)
                stats['scope_collision']+=1
            samples=oracle.pop(f.full_name)['samples']
            for label,(raw,old_domain,expected) in samples.items():
                actual=replay(f,r,member,bytes.fromhex(raw))
                assert actual==[old_domain,expected],(f.full_name,label,actual,expected)
                stats['list_samples']+=1
            stats['list_uses']+=1
    assert not oracle and stats['list_samples']==3186



if __name__=='__main__':
    inspect()
    lists(json.loads((Path(sys.argv[2])/'extent.json').read_text())['lists'])
    print('List scope probe',root.name,stats,flush=True)
    (root/'result.json').write_text(json.dumps(stats,indent=2))
