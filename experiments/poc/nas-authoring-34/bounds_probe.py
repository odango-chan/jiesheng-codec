"""Isolated bounded-list trial. All decisions use PB descriptors, never NAS identities."""
import json
import re
import sys
from pathlib import Path
from google.protobuf import message_factory
from nas_receive_probe import (o,ie,root,bind,require,attribute,ordinary,permitted,framed,
                               wrap,list_read,plain,parse_plain,focal)
from direct_probe import validate,intervals,admits


def bind_lists(owners,rules):
    for m in owners.values():
        for f in m.fields:
            a=attribute(f)
            if a.HasField('sequence_of'):
                require(f not in rules and a.format in (o.TLV,o.TLV_E))
                c=ie.Constraint()
                c.sequence_of.CopyFrom(a.sequence_of)
                validate(f.message_type,c)
                rules[f]=c


def cap(f):
    a=attribute(f)
    if a.HasField('sequence_of'):
        (_,hi),=intervals(a.sequence_of.size)
        return hi
    return None


def domain(f,local,types):
    a=attribute(f)
    if f.type==f.TYPE_BYTES:
        base=(0,2**64-1)
    elif f.message_type.name in types:
        base,=types[f.message_type.name]
    else:
        w=int(re.fullmatch(r'Octets(\d+)',f.message_type.name)[1])
        base=(w,w)
    top={o.V:2**64-1,o.LV:255,o.TLV:255,o.LV_E:65535,o.TLV_E:65535}[a.format]
    return [max(base[0],local[0]),min(base[1],local[1],top)]


def audit(owners,meta,ledger,original):
    rows={}
    for m,num,lo,hi in ledger:
        f=owners[m].fields_by_number[num]
        a=attribute(f)
        new,=intervals(a.size) if a.HasField('size') else [(0,2**64-1)]
        old=domain(f,(lo,hi),original)
        now=domain(f,new,meta)
        added=removed=0
        for n in range(65537):
            before=old[0]<=n<=old[1]
            after=now[0]<=n<=now[1]
            added+=after and not before
            removed+=before and not after
        rows[f.full_name]=dict(old=old,new=now,added=added,removed=removed,
                              local=new if a.HasField('size') else None)
    return rows


def read_lists(rules):
    tests={}
    for f,c in rules.items():
        if not c.HasField('sequence_of') or attribute(f).format!=o.TLV:
            continue
        (_,k),=intervals(c.sequence_of.size)
        rows=[]
        for count in (k-1,k,k+1,2*k):
            values=b''.join(bytes([1,i]) for i in range(1,count+1))
            for tail in (b'',b'\xff'):
                data=values+tail
                wrap(f,data)
                actual=list_read(f,data,cap(f))
                forced=list_read(f,data,k)
                unlimited=list_read(f,data,None)
                require(actual==(unlimited if cap(f) is None else forced))
                require(forced[0]==('absent' if tail and count<k else
                                    'prefix' if count>k or (tail and count==k) else 'complete'))
                require(unlimited[0]==('absent' if tail else 'complete'))
                rows.append([data.hex(),actual,forced,unlimited])
        tests[f.full_name]=rows
    return tests


def main():
    samples,bounds,vectors,fixtures,ledger,original=json.loads(Path(sys.argv[2]).read_text())
    owners,rules,meta=bind()
    bind_lists(owners,rules)
    rows=audit(owners,meta,ledger,original)
    frames=[]
    lists={}
    for m,num,_,payload,raw in samples:
        f=owners[m].fields_by_number[num]
        x=message_factory.GetMessageClass(f.message_type).FromString(bytes.fromhex(payload))
        require(x.SerializeToString().hex()==payload)
        v=bytes.fromhex(raw) if raw is not None else None
        ok=permitted(f,x,len(v) if v is not None else None,rules)
        frame=framed(f,v,ok) if v is not None else None
        frames.append(frame)
        if frame and not ok and ordinary(f,len(v)) and f in rules and rules[f].HasField('sequence_of'):
            lists.setdefault(f.full_name,[]).append(list_read(f,v,cap(f)))
    measures=[]
    for m,num,size,count in bounds:
        f=owners[m].fields_by_number[num]
        c=rules[f]
        k=cap(f)
        byte_set=attribute(f).size if k is not None else c.size
        (_,upper),=intervals(byte_set)
        ok=admits(byte_set,size)
        if c.HasField('sequence_of'):
            ok=ok and admits(c.sequence_of.size,count)
        measures.append([ok,min(size,upper) if k is not None else size,
                         min(count,k) if k is not None else count,size])
    cuts=0
    messages=[]
    for h in vectors:
        raw=bytes.fromhex(h)
        messages.append(plain(owners,rules,raw))
        for bad in [raw[:n] for n in range(len(raw))]+[raw+b'!']:
            try:
                parse_plain(owners,bad)
            except ValueError:
                cuts+=1
            else:
                raise AssertionError('accepted bad boundary')
    observations=dict(rows=rows,frames=frames,lists=lists,controls=read_lists(rules),
                      measures=measures,plain=messages,cuts=cuts,focal=focal(rules,fixtures))
    (root/'observations.json').write_text(json.dumps(observations,indent=2))


if __name__=='__main__':
    main()
