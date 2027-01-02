"""Read only isolated candidate bindings. No baseline imports, field map or protocol dispatch."""
from pathlib import Path
import sys
import json
from collections import Counter
from google.protobuf import message_factory
root=Path(sys.argv[1])
sys.path.insert(0,str(root/'bindings'))
import nas_pb2 as api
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

def content(spec,extension=None):
    if extension is None:
        extension=o.CONSTRAINT
    m=spec.DESCRIPTOR
    require(not spec.ListFields())
    require(m.fields and not m.oneofs)
    result=[]
    for f in m.fields:
        require(not f.is_repeated)
        if f.type==f.TYPE_BYTES:
            require(f.index==len(m.fields)-1)
            octets=None
        else:
            require(f.message_type and width(f)%8==0)
            octets=width(f)//8
        c=f.GetOptions().Extensions[extension] if f.GetOptions().HasExtension(extension) else None
        if c is not None:
            key='size' if octets is None else 'value'
            require(c.HasField(key) and len(c.ListFields())==1)
            intervals(getattr(c,key))
        result.append((octets,c))
    return result

def contained(spec,data,extension=None):
    pos=0
    for n,c in content(spec,extension):
        end=len(data) if n is None else pos+n
        if end>len(data):
            return False
        raw=data[pos:end]
        value=raw if n is None else int.from_bytes(raw,'big')
        if c is not None and not test(c,value):
            return False
        pos=end
    return pos==len(data)

def validate(m,c):
    require(c.ListFields() and not c.HasField('value'))
    if c.HasField('size'):
        intervals(c.size)
    if c.HasField('containing'):
        f,=m.fields
        require(f.type==f.TYPE_BYTES and not f.is_repeated)
        content(c.containing)
    for a in c.with_components:
        require(a.ListFields())
        groups=set()
        for d,val in a.ListFields():
            f=m.fields_by_name[d.name]
            if d.enum_type:
                require(f.has_presence and val in (o.PRESENT,o.ABSENT))
                if val==o.PRESENT and f.containing_oneof:
                    require(f.containing_oneof not in groups)
                    groups.add(f.containing_oneof)
            elif d.message_type:
                require(f.is_repeated and val.HasField('size') and len(val.ListFields())==1)
                intervals(val.size)
            elif d.type==d.TYPE_BOOL:
                require(f.has_presence and f.message_type)
                inner,=f.message_type.fields
                require(inner.type==inner.TYPE_BOOL and inner.has_presence)
            else:
                require(f.has_presence and f.enum_type and val in f.enum_type.values_by_number)

def bind():
    require(not api.DESCRIPTOR.services_by_name)
    owners={m.name:m for m in api.DESCRIPTOR.message_types_by_name.values()
            if m.GetOptions().HasExtension(o.MESSAGE)}
    rules={}
    for m in owners.values():
        for f in m.fields:
            a=attribute(f)
            if a.HasField('subtype'):
                validate(f.message_type,a.subtype)
                rules[f]=a.subtype
            if a.HasField('receive_keep_items'):
                member,=[x for x in f.message_type.fields if x.is_repeated]
                require(a.HasField('receive_prefix_octets'))
    return owners,rules

def component(x,d,val):
    if d.enum_type:
        return x.HasField(d.name)==(val==o.PRESENT)
    if d.message_type:
        return test(val,getattr(x,d.name))
    return x.HasField(d.name) and scalar(getattr(x,d.name))==val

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
    if c.HasField('containing'):
        member,=x.DESCRIPTOR.fields
        if not x.HasField(member.name) or not contained(c.containing,getattr(x,member.name)):
            return False
    return not c.with_components or any(
        all(component(x,d,v) for d,v in branch.ListFields()) for branch in c.with_components)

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
        (d,entry),=sub.ListFields()
        member,=[x for x in f.message_type.fields if x.is_repeated]
        require(member.name==d.name)
        ok=ok and admits(entry.size,count)
    if a.HasField('receive_keep_items'):
        return [ok,min(size,a.receive_prefix_octets),min(count,a.receive_keep_items),size]
    return [ok,size,count,size]

def run():
    owners,rules=bind()
    symmetric=Counter()
    print('Bindings',len(owners),sum(len(m.fields) for m in owners.values()),len(rules),flush=True)
    path=Path(sys.argv[2])
    samples,bounds,vectors=json.loads(path.read_text())
    out=[]
    active=set()
    for owner,number,_,payload,raw in samples:
        f=owners[owner].fields_by_number[number]
        x=message_factory.GetMessageClass(f.message_type).FromString(bytes.fromhex(payload))
        v=bytes.fromhex(raw) if raw is not None else None
        ok=applicable(f,x,rules,len(v) if v is not None else None)
        if v is not None and not ok and ordinary(f,len(v)):
            symmetric[f.full_name]+=1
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
    print('Symmetric extra denials under ordinary frame bounds',dict(symmetric),sum(symmetric.values()),flush=True)
    (root/'review'/'symmetric.json').write_text(json.dumps(symmetric,indent=2))
    probe(path,owners,rules)
    messages=roundtrips(owners,rules,vectors)
    all_sizes={}
    modules={owner.file for owner in owners.values()}
    files=modules | {dep for module in modules for dep in module.dependencies}
    for m in (item for module in files for item in module.message_types_by_name.values()):
        opts=m.GetOptions()
        if opts.HasExtension(o.IE):
            meta=opts.Extensions[o.IE]
            all_sizes[m.name]=intervals(meta.size)
            if meta.HasField('subtype'):
                validate(m,meta.subtype)
                print('Product extents',sorted(shapes(m)),flush=True)
        for f in m.fields:
            if f.GetOptions().HasExtension(o.CONSTRAINT):
                c=constraint(f)
                e=c.size if c.HasField('size') else c.value
                for lo,hi in intervals(e):
                    for n in (lo-1,lo,hi,hi+1):
                        v=range(n) if c.HasField('size') else n
                        require(test(c,v)==(lo<=n<=hi))
                print('Local bounds',f.full_name,intervals(e),flush=True)
    (path.parent/'actual.json').write_text(json.dumps([out,policy,measured,[f.full_name for f in active],messages,all_sizes]))


# Deliberately small transfer domain: constant octet-aligned plain headers,
# mandatory V/LV/LV-E and bounded products of UIntN or one opaque byte string.
# No message or business field names. Reject unsupported structures.
def width(f):
    import re
    t=f.enum_type.containing_type if f.enum_type else f.message_type
    m=re.fullmatch(r'(?:Code|UInt)(\d+)',t.name)
    require(m is not None)
    return int(m[1])

def prefix(m):
    meta=m.GetOptions().Extensions[o.MESSAGE]
    n=bits=0
    for i,f in enumerate(m.fields):
        a=attribute(f)
        if not a.HasField('wire_role'):
            break
        if a.wire_role not in (o.EPD,o.PLAIN,o.SPARE,o.MESSAGE_CODE):
            return None
        k=width(f)
        val={o.EPD:meta.extended_protocol_discriminator,o.MESSAGE_CODE:meta.message_type_code,
             o.SPARE:0,o.PLAIN:0}[a.wire_role]
        require(val<1<<k)
        bits+=k
        n=n<<k | val
        if a.wire_role==o.MESSAGE_CODE:
            require(bits%8==0)
            return n.to_bytes(bits//8,'big'),i+1

def shapes(m,check=None):
    from itertools import product
    require(not m.oneofs and m.fields and not any(f.is_repeated for f in m.fields))
    meta=m.GetOptions().Extensions[o.IE]
    fields=list(m.fields)
    require(all(not f.GetOptions().HasExtension(o.C) for f in fields))
    cls=message_factory.GetMessageClass(m)
    options=[[False,True] if f.GetOptions().HasExtension(o.O) else [True] for f in fields]
    require(sum(len(x)>1 for x in options)<=8)
    answer={}
    for mask in product(*options):
        z=cls()
        sizes=[]
        for f,on in zip(fields,mask):
            if on:
                bits=width(f)
                require(bits%8==0)
                sizes.append((f,bits//8))
                getattr(z,f.name).SetInParent()
        n=sum(w for f,w in sizes)
        if check is not None:
            if not check(z,n):
                continue
        elif meta.HasField('subtype') and not test(meta.subtype,z,n):
            continue
        require(n not in answer)
        answer[n]=sizes
    return answer

def product_read(m,raw,check=None):
    x=message_factory.GetMessageClass(m)()
    if len(m.fields)==1 and m.fields[0].type==m.fields[0].TYPE_BYTES:
        setattr(x,m.fields[0].name,raw)
    else:
        layouts=shapes(m,check)
        require(len(raw) in layouts)
        pos=0
        for f,n in layouts[len(raw)]:
            wrapper=getattr(x,f.name)
            member,=f.message_type.fields
            setattr(wrapper,member.name,int.from_bytes(raw[pos:pos+n],'big'))
            pos+=n
    return type(x).FromString(x.SerializeToString())

def product_write(x):
    data=bytearray()
    for f in x.DESCRIPTOR.fields:
        if not x.HasField(f.name):
            require(f.GetOptions().HasExtension(o.O))
            continue
        child=getattr(x,f.name)
        if f.type==f.TYPE_BYTES:
            data.extend(child)
        else:
            require(scalar(child) is not None)
            data.extend(scalar(child).to_bytes(width(f)//8,'big'))
    return bytes(data)

def plain(owners,rules,raw):
    choices=[(p[0],m,p[1]) for m in owners.values()
             if (p:=prefix(m)) is not None and raw.startswith(p[0])]
    require(len(choices)==1)
    head,m,skip=choices[0]
    i=len(head)
    parts=[]
    for f in list(m.fields)[skip:]:
        require(f.GetOptions().HasExtension(o.M))
        a=attribute(f)
        n={o.V:0,o.LV:1,o.LV_E:2}[a.format]
        require(i+n<=len(raw))
        if n:
            size=int.from_bytes(raw[i:i+n],'big')
        else:
            lo,hi=intervals(f.message_type.GetOptions().Extensions[o.IE].size)[0]
            require(lo==hi)
            size=lo
        i+=n
        require(i+size<=len(raw) and ordinary(f,size))
        parts.append((f,n,product_read(f.message_type,raw[i:i+size])))
        i+=size
    require(i==len(raw))
    result=bytearray(head)
    for f,n,x in parts:
        v=product_write(x)
        if not applicable(f,x,rules,len(v)):
            return None
        if n:
            result.extend(len(v).to_bytes(n,'big'))
        result.extend(v)
    return bytes(result).hex(' ')

def roundtrips(owners,rules,vectors):
    outputs=[]
    cuts=0
    for h in vectors:
        raw=bytes.fromhex(h)
        outputs.append(plain(owners,rules,raw))
        for v in [raw[:i] for i in range(len(raw))]+[raw+b'\0']:
            try:
                plain(owners,rules,v)
            except ValueError:
                cuts+=1
            else:
                raise AssertionError(v.hex())
    print('Plain checks',len(outputs),cuts,flush=True)
    return outputs


def probe(path,owners,rules):
    # Hold the interpreter fixed and change only copies of typed option messages.
    rows=[]
    changed=Counter()
    for f,c in rules.items():
        validate(f.message_type,c)
        bad=type(c)()
        bad.CopyFrom(c)
        unused=next(d for d in o.Components.DESCRIPTOR.fields
                    if d.enum_type and d.name not in f.message_type.fields_by_name)
        setattr(bad.with_components.add(),unused.name,o.PRESENT)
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
                view=type(c)()
                view.CopyFrom(c)
                view.ClearField('size')
                legal=[]
                for n,layout in shapes(f.message_type).items():
                    x=message_factory.GetMessageClass(f.message_type)()
                    for field,_ in layout:
                        getattr(x,field.name).SetInParent()
                    if ordinary(f,n) and test(view,x,n):
                        legal.append(n)
                require(sorted(legal)==sorted(c.size.single_value))
                changed['derived_sets']+=1
                print('Derived without explicit discrete size',f.full_name,sorted(legal),flush=True)
                changed['holes']+=sum(not admits(c.size,n) for n in range(lo,hi+1))
        rows.append(dict(owner=f.full_name,contract=str(c)))
    (root/'review'/'bindings.json').write_text(json.dumps(rows,indent=2))
    print('Descriptor controls',dict(changed),flush=True)

if __name__=='__main__':
    run()
