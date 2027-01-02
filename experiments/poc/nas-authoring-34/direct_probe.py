"""Isolated descriptor experiment. No rule tables, source paths or protocol field dispatch."""
import json
import sys
from collections import Counter
from pathlib import Path
from google.protobuf import message_factory
from inline_probe import (root,api,o,require,intervals,admits,attribute,ordinary,framed,
                          content,contained,prefix,product_read,product_write,shapes)
import nas_ies_pb2 as ie

def template(group,m):
    (arm,pattern),=group.ListFields()
    require(arm.message_type is m and pattern.DESCRIPTOR is m and pattern.ListFields())
    return pattern

def check_pattern(p,negative=False):
    for d,v in p.ListFields():
        require(d.has_presence and not d.is_repeated)
        if d.message_type:
            if negative:
                require(not v.ListFields())
            check_pattern(v)
        else:
            require(not negative)
            if d.enum_type:
                require(v in d.enum_type.values_by_number)

def validate(m,c):
    if 'exception' in c.DESCRIPTOR.fields_by_name:
        require(c.exception in (ie.Constraint.REJECT,ie.Constraint.RETAIN_PARENT))
    require(not c.HasField('value') and any(d.name!='exception' for d,_ in c.ListFields()))
    if c.HasField('size'):
        intervals(c.size)
    if c.HasField('sequence_of'):
        item,=m.fields
        require(item.is_repeated)
        intervals(c.sequence_of.size)
    if c.HasField('containing'):
        field,=m.fields
        require(field.type==field.TYPE_BYTES and not field.is_repeated)
        content(c.containing,ie.CONSTRAINT)
    for branch in c.with_components:
        require(branch.ListFields())
        seen=set()
        for prop,group in branch.ListFields():
            p=template(group,m)
            check_pattern(p,prop.name=='absent')
            for d,_ in p.ListFields():
                require(d not in seen)
                seen.add(d)

def match(x,p,negative=False):
    require(x.DESCRIPTOR is p.DESCRIPTOR)
    for d,v in p.ListFields():
        if x.HasField(d.name)==negative:
            return False
        if negative:
            continue
        actual=getattr(x,d.name)
        if d.message_type:
            if not match(actual,v):
                return False
        elif actual!=v:
            return False
    return True

def fits(c,x,n):
    if c.HasField('size') and not admits(c.size,n):
        return False
    if c.HasField('sequence_of'):
        item,=x.DESCRIPTOR.fields
        if not admits(c.sequence_of.size,len(getattr(x,item.name))):
            return False
    if c.HasField('containing'):
        f,=x.DESCRIPTOR.fields
        if not x.HasField(f.name) or not contained(c.containing,getattr(x,f.name),ie.CONSTRAINT):
            return False
    return not c.with_components or any(
        all(match(x,template(group,x.DESCRIPTOR),prop.name=='absent')
            for prop,group in branch.ListFields()) for branch in c.with_components)

def shared(x,n):
    opts=x.DESCRIPTOR.GetOptions()
    return not opts.HasExtension(ie.TYPE_CONSTRAINT) or fits(opts.Extensions[ie.TYPE_CONSTRAINT],x,n)

def bind():
    owners={m.name:m for m in api.DESCRIPTOR.message_types_by_name.values()
            if m.GetOptions().HasExtension(o.MESSAGE)}
    rules={}
    for m in owners.values():
        for f in m.fields:
            if f.GetOptions().HasExtension(ie.CONSTRAINT):
                c=f.GetOptions().Extensions[ie.CONSTRAINT]
                validate(f.message_type,c)
                rules[f]=c
    meta={}
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        opts=m.GetOptions()
        if opts.HasExtension(o.IE):
            meta[m.name]=intervals(opts.Extensions[o.IE].size)
        if opts.HasExtension(ie.TYPE_CONSTRAINT):
            c=opts.Extensions[ie.TYPE_CONSTRAINT]
            validate(m,c)
            if 'exception' in c.DESCRIPTOR.fields_by_name:
                require(c.exception==ie.Constraint.REJECT)
            print('Shared extents',sorted(shapes(m,shared)),flush=True)
        for f in m.fields:
            if not f.GetOptions().HasExtension(ie.CONSTRAINT):
                continue
            c=f.GetOptions().Extensions[ie.CONSTRAINT]
            key='size' if f.is_repeated else 'value'
            require(len(c.ListFields())==1 and c.HasField(key))
            domain=getattr(c,key)
            for lo,hi in intervals(domain):
                for n in (lo-1,lo,hi,hi+1):
                    require(admits(domain,n)==(lo<=n<=hi))
            print('Direct local constraint',f.full_name,intervals(domain),flush=True)
    return owners,rules,meta

def permitted(f,x,n,rules):
    return f not in rules or fits(rules[f],x,n)

def receive(f,member,rules):
    # Only after successful parsing inside the parent domain.
    return member or (f in rules and rules[f].exception==ie.Constraint.RETAIN_PARENT)

def measure(f,c,size,count):
    a=attribute(f)
    ok=admits(c.size,size)
    if c.HasField('sequence_of'):
        ok=ok and admits(c.sequence_of.size,count)
    if a.HasField('receive_keep_items'):
        require(c.HasField('sequence_of') and a.HasField('receive_prefix_octets'))
        return [ok,min(size,a.receive_prefix_octets),min(count,a.receive_keep_items),size]
    return [ok,size,count,size]

def parse_plain(owners,raw):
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
        parts.append((f,n,product_read(f.message_type,raw[i:i+size],shared)))
        i+=size
    require(i==len(raw))
    return head,parts

def plain(owners,rules,raw):
    head,parts=parse_plain(owners,raw)
    verdicts=[permitted(f,x,len(product_write(x)),rules) for f,n,x in parts]
    if not all(receive(f,v,rules) for (f,_,_),v in zip(parts,verdicts)):
        return ['rejected',None]
    # Re-materialize the decoded value and recheck on a fresh encoding path.
    result=bytearray(head)
    for f,n,x in parts:
        x=type(x).FromString(x.SerializeToString())
        v=product_write(x)
        if not permitted(f,x,len(v),rules):
            require(not all(verdicts))
            return ['parent',None]
        if n:
            result.extend(len(v).to_bytes(n,'big'))
        result.extend(v)
    require(all(verdicts))
    return ['valid',bytes(result).hex(' ')]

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


def run():
    owners,rules,meta=bind()
    path=Path(sys.argv[2])
    samples,bounds,vectors=json.loads(path.read_text())
    out=[]
    recovered=Counter()
    denied=Counter()
    for owner,number,_,payload,raw in samples:
        f=owners[owner].fields_by_number[number]
        x=message_factory.GetMessageClass(f.message_type).FromString(bytes.fromhex(payload))
        require(x.SerializeToString().hex()==payload)
        v=bytes.fromhex(raw) if raw is not None else None
        ok=permitted(f,x,len(v) if v is not None else None,rules)
        frame=framed(f,v,ok) if v is not None else None
        if frame and ordinary(f,len(v)):
            received=type(x).FromString(bytes.fromhex(payload))
            verdict=permitted(f,received,len(bytes.fromhex(frame[1])),rules)
            require(verdict==ok)
            if not receive(f,verdict,rules):
                denied[f.full_name]+=1
                frame[1]=None
            elif not verdict:
                recovered[f.full_name]+=1
        out.append([ok,frame])
    policy=[]
    for owner,number,size,count in bounds:
        f=owners[owner].fields_by_number[number]
        row=measure(f,rules[f],size,count)
        if ordinary(f,size) and not receive(f,row[0],rules):
            row[1:3]=[None,None]
        policy.append(row)
    limits={f.full_name:intervals(attribute(f).size) for m in owners.values()
            for f in m.fields if attribute(f).HasField('size')}
    messages=roundtrips(owners,rules,vectors)
    print('Direct domains',len(owners),sum(len(m.fields) for m in owners.values()),len(rules),
          sum(recovered.values()),sum(denied.values()),[x[0] for x in messages],flush=True)
    (path.parent/'actual.json').write_text(json.dumps([out,policy,limits,sorted(f.full_name for f in rules),
                                                       messages,meta,recovered,denied]))

if __name__=='__main__':
    run()
