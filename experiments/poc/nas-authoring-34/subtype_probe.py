"""Read only isolated candidate bindings. No baseline imports, field map or protocol dispatch."""
from pathlib import Path
import sys
import json
from collections import Counter
from google.protobuf import message_factory
root=Path(sys.argv[1])
sys.path.insert(0,str(root/'bindings'))
import contract_pb2 as api
import nas_options_pb2 as o

def require(condition):
    if not condition:
        raise ValueError('invalid contract or value')

def intervals(e):
    r=[(n,n) for n in e.single_value]
    for segment in e.range:
        require(segment.HasField('min') or segment.HasField('max'))
        r.append((segment.min,segment.max if segment.HasField('max') else 2**64-1))
    require(r and all(x<=y for x,y in r))
    return r

def admits(e,n):
    return any(x<=n<=y for x,y in intervals(e))

def attribute(f):
    opts=f.GetOptions()
    a,=[opts.Extensions[k] for k in (o.M,o.C,o.O) if opts.HasExtension(k)]
    return a

def constraint(f):
    return f.GetOptions().Extensions[o.CONSTRAINT]

def content(name):
    m=api.DESCRIPTOR.pool.FindMessageTypeByName(name)
    head,tail=m.fields
    require(head.message_type.name=='UInt8' and tail.type==tail.TYPE_BYTES)
    require(not head.is_repeated and not tail.is_repeated and not m.oneofs)
    require(head.GetOptions().HasExtension(o.CONSTRAINT))
    return constraint(head).value

def validate(m,c):
    require(any(d.name!='name' for d,_ in c.ListFields()))
    names=list(c.present)+list(c.absent)+[s.name for s in c.with_components]
    require(len(set(names))==len(names))
    groups=set()
    for n in list(c.present)+list(c.absent):
        f=m.fields_by_name[n]
        require(f.has_presence)
        if n in c.present and f.containing_oneof:
            require(f.containing_oneof not in groups)
            groups.add(f.containing_oneof)
    for key in ('size','value'):
        if c.HasField(key):
            intervals(getattr(c,key))
    if c.HasField('containing'):
        intervals(content(c.containing))
    for child in c.with_components:
        f=m.fields_by_name[child.name]
        if child.HasField('containing'):
            require(f.type==f.TYPE_BYTES and not f.is_repeated)
        if child.HasField('value'):
            require(not f.is_repeated and (f.enum_type or
                    (f.message_type and len(f.message_type.fields)==1)))
        if child.HasField('size'):
            require(f.is_repeated or f.type==f.TYPE_BYTES or
                    (f.message_type and f.message_type.GetOptions().HasExtension(o.IE)))
        validate(f.message_type,child)
    for option in c.union:
        require(not option.HasField('name'))
        validate(m,option)

def bind(argument,base):
    member,=argument.fields
    require(member.message_type==base and member.GetOptions().HasExtension(o.CONSTRAINT))
    c=constraint(member)
    validate(base,c)
    choices,=base.oneofs
    owners=[f.message_type for f in choices.fields]
    require(len(owners)==len(set(owners)) and all(x.GetOptions().HasExtension(o.MESSAGE) for x in owners))
    rules={}
    for alt in c.with_components:
        m=base.fields_by_name[alt.name].message_type
        for sub in alt.with_components:
            f=m.fields_by_name[sub.name]
            require(f not in rules)
            rules[f]=sub
    return {m.name:m for m in owners},rules

def scalar(x):
    if isinstance(x,int):
        return int(x)
    inner,=x.DESCRIPTOR.fields
    return getattr(x,inner.name) if x.HasField(inner.name) else None

def test(c,x,span=None):
    if c.HasField('size'):
        if span is None and hasattr(x,'DESCRIPTOR'):
            raise ValueError('missing extent')
        if not admits(c.size,len(x) if span is None else span):
            return False
    if c.HasField('value'):
        n=scalar(x)
        if n is None or not admits(c.value,n):
            return False
    if c.HasField('containing') and (not x or not admits(content(c.containing),x[0])):
        return False
    if any(not x.HasField(n) for n in c.present) or any(x.HasField(n) for n in c.absent):
        return False
    for sub in c.with_components:
        f=x.DESCRIPTOR.fields_by_name[sub.name]
        if f.has_presence and not x.HasField(f.name):
            return False
        if not test(sub,getattr(x,f.name)):
            return False
    return not c.union or any(test(option,x,span) for option in c.union)

def applicable(f,x,rules,n):
    if f not in rules:
        return True
    c=rules[f]
    if n is None and c.HasField('size'):
        # Isolate a component predicate on malformed masks that have no wire image.
        view=type(c)()
        view.CopyFrom(c)
        view.ClearField('size')
        return test(view,x)
    return test(c,x,n)

def ordinary(f,n):
    a=attribute(f)
    meta=f.message_type.GetOptions().Extensions[o.IE]
    return admits(meta.size,n) and (not a.HasField('size') or admits(a.size,n))

def framed(f,v,good):
    a=attribute(f)
    length={o.LV:1,o.LV_E:2,o.TLV:1,o.TLV_E:2}[a.format]
    tag=bytes([a.iei]) if a.format in (o.TLV,o.TLV_E) else b''
    raw=tag+len(v).to_bytes(length,'big')+v
    buf=raw+b'!'
    i=len(tag)+length
    end=i+int.from_bytes(buf[len(tag):i],'big')
    require(buf[end:]==b'!' and buf[:len(tag)]==tag)
    return [raw.hex() if good and ordinary(f,len(v)) else None,buf[i:end].hex(),end]

def measure(f,c,size,count):
    a=attribute(f)
    ok=admits(c.size,size)
    if c.with_components:
        sub,=c.with_components
        require(f.message_type.fields_by_name[sub.name].is_repeated)
        ok=ok and admits(sub.size,count)
    if a.HasField('receive_keep_items'):
        require(f.message_type.fields_by_name[a.list_member].is_repeated)
        return [ok,min(size,a.receive_prefix_octets),min(count,a.receive_keep_items),size]
    return [ok,size,count,size]

def run():
    service,=api.DESCRIPTOR.services_by_name.values()
    encode=service.methods_by_name['Encode']
    decode=service.methods_by_name['Decode']
    require(encode.output_type==decode.input_type)
    owners,rules=bind(encode.input_type,decode.output_type)
    print('Bindings',len(owners),sum(len(m.fields) for m in owners.values()),len(rules),flush=True)
    path=Path(sys.argv[2])
    samples,bounds=json.loads(path.read_text())
    out=[]
    active=set()
    for owner,number,_,payload,raw in samples:
        f=owners[owner].fields_by_number[number]
        x=message_factory.GetMessageClass(f.message_type).FromString(bytes.fromhex(payload))
        v=bytes.fromhex(raw) if raw is not None else None
        ok=applicable(f,x,rules,len(v) if v is not None else None)
        require(x.SerializeToString().hex()==payload)
        if f in rules:
            active.add(f)
        out.append([ok,framed(f,v,ok) if v is not None else None])
    policy=[]
    for owner,number,size,count in bounds:
        f=owners[owner].fields_by_number[number]
        active.add(f)
        policy.append(measure(f,rules[f],size,count))
    require(set(rules)==active)
    measured={}
    for m in owners.values():
        for f in m.fields:
            a=attribute(f)
            if a.HasField('size'):
                measured[f.full_name]=intervals(a.size)
    for f in decode.output_type.oneofs[0].fields:
        require(f not in rules and not f.GetOptions().HasExtension(o.CONSTRAINT))
    probe(path,owners,rules)
    (path.parent/'actual.json').write_text(json.dumps([out,policy,measured,[f.full_name for f in active]]))


def probe(path,owners,rules):
    # Hold the interpreter fixed and change only copies of typed option messages.
    rows=[]
    changed=Counter()
    for f,c in rules.items():
        validate(f.message_type,c)
        bad=type(c)()
        bad.CopyFrom(c)
        bad.present.append('__not_a_field__')
        try:
            validate(f.message_type,bad)
        except (KeyError,ValueError):
            changed['bad_reference']+=1
        else:
            raise AssertionError('unknown component accepted')
        if c.HasField('size'):
            for lo,hi in intervals(c.size):
                require(admits(c.size,lo) and admits(c.size,hi))
            if len(c.size.single_value)>1:
                lo,hi=min(c.size.single_value),max(c.size.single_value)
                changed['holes']+=sum(not admits(c.size,n) for n in range(lo,hi+1))
        rows.append(dict(owner=f.full_name,contract=str(c)))
    (root/'review'/'bindings.json').write_text(json.dumps(rows,indent=2))
    print('Descriptor controls',dict(changed),flush=True)

if __name__=='__main__':
    run()
