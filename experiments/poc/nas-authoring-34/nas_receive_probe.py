"""Isolated PB experiment. Keep framing, constraint evidence and NAS decisions separate."""
import json
import sys
from collections import Counter
from pathlib import Path
from google.protobuf import message_factory,text_format
from direct_probe import (bind,ie,o,attribute,ordinary,permitted,measure,require,framed,root,
                          product_write,product_read,shared,parse_plain)

def syntax_error(f):
    opts=f.GetOptions()
    if opts.HasExtension(o.O):
        return 'absent'
    if opts.HasExtension(o.M):
        return 'mandatory-error'
    require(opts.HasExtension(o.C))
    return 'conditional-error'

def bounded(f,buf):
    a=attribute(f)
    width={o.TLV:1,o.TLV_E:2}[a.format]
    start=1+width
    require(len(buf)>=start and buf[0]==a.iei)
    end=start+int.from_bytes(buf[1:start],'big')
    require(end<=len(buf))
    return buf[start:end],end

def wrap(f,v):
    a=attribute(f)
    width={o.TLV:1,o.TLV_E:2}[a.format]
    raw=bytes([a.iei])+len(v).to_bytes(width,'big')+v
    buf=raw+b'!'
    data,end=bounded(f,buf)
    require(data==v and buf[end:]==b'!')
    for cut in range(len(raw)):
        try:
            bounded(f,raw[:cut])
        except ValueError:
            continue
        raise AssertionError('accepted truncation')
    return raw.hex()

def list_read(f,v,cap=...):
    # Restricted to a single repeated product of Length8 and a fixed-width product IE.
    items,=f.message_type.fields
    length,body=items.message_type.fields
    require(items.is_repeated and length.message_type.name=='Length8')
    a=attribute(f)
    pos=0
    kept=[]
    limit=(a.receive_keep_items if a.HasField('receive_keep_items') else None) if cap is ... else cap
    while pos<len(v):
        if limit is not None and len(kept)==limit:
            break
        end=pos+1+v[pos]
        if end>len(v):
            return [syntax_error(f),0,len(v)]
        try:
            x=product_read(body.message_type,v[pos+1:end],shared)
        except ValueError:
            return [syntax_error(f),0,len(v)]
        require(product_write(x)==v[pos+1:end])
        kept.append(x)
        pos=end
    return ['prefix' if pos<len(v) else 'complete',len(kept),len(v)]

def focal(rules,fixtures):
    valid,errors=fixtures
    rows=[]
    for line in valid.splitlines():
        raw,span,expected,pb=line.split(maxsplit=3)
        v=bytes.fromhex(raw)
        group=text_format.Parse(pb,ie.Constraint.Components())
        (_,x),=group.ListFields()
        d=next(d for d in x.DESCRIPTOR.fields if d.enum_type)
        bits=int(d.enum_type.containing_type.name.removeprefix('Code'))
        require(x.HasField(d.name) and getattr(x,d.name)==(v[0]&((1<<bits)-1)))
        used=0
        for f in rules:
            if f.message_type is not x.DESCRIPTOR or not ordinary(f,len(v)):
                continue
            a=attribute(f)
            if not (a.size.single_value or any(r.HasField('max') for r in a.size.range)):
                continue
            full=wrap(f,v)
            require(0<int(span)<=len(v))
            ok=permitted(f,x,len(v),rules)
            require(ok==bool(int(expected)))
            rows.append([f.full_name,full,int(span),ok,'matches' if ok else 'usage-mismatch'])
            used+=1
        require(used)
    for line in errors.splitlines():
        raw,needed,alias=line.split()
        # The concrete type comes from a fixture, never from a dispatch table.
        group=text_format.Parse(alias+' {}',ie.Constraint.Components())
        (_,x),=group.ListFields()
        f,=[f for f in rules if f.message_type is x.DESCRIPTOR]
        v=bytes.fromhex(raw)
        invalid=not int(needed) or len(v)<int(needed)
        rows.append([f.full_name,wrap(f,v),int(needed),None,
                     syntax_error(f) if invalid else 'check-usage'])
    return rows

def plain(owners,rules,raw):
    head,parts=parse_plain(owners,raw)
    out=bytearray(head)
    issues=[]
    for f,n,x in parts:
        # Report facts only. A failed usage predicate does not diagnose syntax.
        v=product_write(x)
        if not permitted(f,x,len(v),rules):
            issues.append(f.full_name)
        y=type(x).FromString(x.SerializeToString())
        data=product_write(y)
        if not permitted(f,y,len(data),rules):
            require(f.full_name in issues)
        if n:
            out.extend(len(data).to_bytes(n,'big'))
        out.extend(data)
    require(out==raw)
    return [issues,None if issues else out.hex(' ')]

def run():
    path=Path(sys.argv[2])
    samples,bounds,vectors,fixtures=json.loads(path.read_text())
    owners,rules,meta=bind()
    require('exception' not in ie.Constraint.DESCRIPTOR.fields_by_name)
    results=[]
    issues=Counter()
    lists={}
    for owner,number,_,payload,raw in samples:
        f=owners[owner].fields_by_number[number]
        x=message_factory.GetMessageClass(f.message_type).FromString(bytes.fromhex(payload))
        require(x.SerializeToString().hex()==payload)
        v=bytes.fromhex(raw) if raw is not None else None
        ok=permitted(f,x,len(v) if v is not None else None,rules)
        frame=framed(f,v,ok) if v is not None else None
        if frame and ordinary(f,len(v)):
            if not ok:
                issues[f.full_name]+=1
            if f in rules and rules[f].HasField('sequence_of'):
                row=list_read(f,v)
                require(row[2]==len(v))
                if not ok:
                    lists.setdefault(f.full_name,[]).append(row)
        results.append([ok,frame])
    policy=[]
    for owner,number,size,count in bounds:
        f=owners[owner].fields_by_number[number]
        policy.append(measure(f,rules[f],size,count))
    messages=[]
    cuts=0
    for h in vectors:
        raw=bytes.fromhex(h)
        messages.append(plain(owners,rules,raw))
        for t in [raw[:i] for i in range(len(raw))]+[raw+b'!']:
            try:
                parse_plain(owners,t)
            except ValueError:
                cuts+=1
            else:
                raise AssertionError('bad frame')
    rows=focal(rules,fixtures)
    # Only unread suffixes beyond an explicit receive limit may be skipped here.
    tails={}
    for f in rules:
        a=attribute(f)
        if not rules[f].HasField('sequence_of') or a.HasField('receive_prefix_octets'):
            continue
        count=rules[f].sequence_of.size.range[0].max
        data=b''.join(bytes([1,i]) for i in range(1,count+1))+b'\xff'
        wrap(f,data)
        tails[f.full_name]=list_read(f,data)
    report=dict(roots=len(owners),sites=len(rules),issues=issues,lists=lists,tails=tails,
                focal=rows,plain=messages,cuts=cuts)
    print('NAS observation',len(rules),sum(issues.values()),cuts,tails,flush=True)
    (path.parent/'obs.json').write_text(json.dumps([results,policy,meta,report]))

if __name__=='__main__':
    run()
