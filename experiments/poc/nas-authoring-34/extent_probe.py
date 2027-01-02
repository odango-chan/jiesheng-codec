"""Private generated classes only. Recover envelopes before replaying the earlier probe."""
import json
import sys
from collections import Counter
from pathlib import Path
from google.protobuf import message_factory
import bounds_probe as prior
from direct_probe import ie,o,api,require,attribute,intervals,shapes,shared,fits,product_read,product_write
from nas_receive_probe import wrap,list_read
from inline_probe import ordinary


def interval(e):
    pair,=intervals(e)
    return pair


def set_interval(e,lo,hi):
    require(0<=lo<=hi)
    e.Clear()
    e.range.add(min=lo,max=hi)


def sums(widths,k):
    # Keep one ordered witness per reachable sum, not all value permutations.
    require(widths and min(widths)>0 and 0<k<=255)
    levels=[{0:()}]
    for _ in range(k):
        levels.append({n+w:seq+(w,) for n,seq in levels[-1].items() for w in widths})
    return levels


def flat_layout(m,extra=None):
    # Reject projecting arbitrary scalar predicates onto a zero/default witness.
    for c in (m.GetOptions().Extensions[ie.TYPE_CONSTRAINT],extra):
        if c is None:
            continue
        require(c.with_components and len(c.ListFields())==1)
        for branch in c.with_components:
            for _,g in branch.ListFields():
                (_,p),=g.ListFields()
                require(all(d.message_type and not v.ListFields() for d,v in p.ListFields()))
    return shapes(m,lambda x,n: shared(x,n) and (extra is None or fits(extra,x,n)))


def derive():
    structs={}
    lists={}
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        opts=m.GetOptions()
        if not opts.HasExtension(ie.TYPE_CONSTRAINT):
            continue
        widths=sorted(flat_layout(m))
        structs[m]=widths
        meta=opts.Extensions[o.IE]
        if not meta.HasField('size'):
            set_interval(meta.size,min(widths),max(widths))
        require(interval(meta.size)==(min(widths),max(widths)))
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        if len(m.fields)!=1 or not m.fields[0].is_repeated:
            continue
        r=m.fields[0]
        entry=r.message_type
        if entry is None or len(entry.fields)!=2:
            continue
        length,body=entry.fields
        if body.message_type not in structs:
            continue
        require(not length.is_repeated and not body.is_repeated)
        # LengthN is a primitive in the shared type library. The unit is octets.
        length_type=length.message_type
        require(length_type.name.startswith('Length'))
        bits=length_type.enum_types_by_name['Length'].values_by_name['BITS'].number
        require(bits==8 and max(structs[body.message_type])<(1<<bits))
        widths=[bits//8+n for n in structs[body.message_type]]
        base=None
        options=r.GetOptions()
        if options.HasExtension(ie.CONSTRAINT):
            base=interval(options.Extensions[ie.CONSTRAINT].size)
            require(base[0]>0 and base[1]<=255)
            meta=m.GetOptions().Extensions[o.IE]
            require(not meta.HasField('size'))
            set_interval(meta.size,base[0]*min(widths),base[1]*max(widths))
        lists[m]=(body.message_type,widths,base)

    plans={}
    simple={}
    for owner in api.DESCRIPTOR.message_types_by_name.values():
        if not owner.GetOptions().HasExtension(o.MESSAGE):
            continue
        for f in owner.fields:
            m=f.message_type
            if m not in structs and m not in lists:
                continue
            opts=f.GetOptions()
            a=attribute(f)
            c=opts.Extensions[ie.CONSTRAINT] if opts.HasExtension(ie.CONSTRAINT) else None
            lo,hi=interval(m.GetOptions().Extensions[o.IE].size)
            if m in structs:
                lengths=sorted(flat_layout(m,c))
                simple[f.full_name]=lengths
                extent=max(lengths)
            else:
                body,widths,base=lists[m]
                require(a.format==o.TLV)
                if c is not None:
                    require(c.HasField('sequence_of') and not a.HasField('sequence_of'))
                    size=c.sequence_of.size
                else:
                    size=a.sequence_of.size
                if size.ListFields():
                    low,k=interval(size)
                    if base:
                        low,k=max(low,base[0]),min(k,base[1])
                else:
                    require(base is not None)
                    low,k=base
                require(0<low<=k<=255 and lo==low*min(widths))
                # This child process alone exposes normalized options to the old reader.
                if base:
                    set_interval(size,low,k)
                extent=k*max(widths)
                require(extent<=hi<=255)
                plans[f]=(body,widths,low,k,None if c is not None else k)
            if a.HasField('size'):
                require(interval(a.size)==(0,extent))
            elif extent<hi:
                require(sys.argv[4]!='control')
                a.size.range.add(max=extent)
            require(ordinary(f,extent) and not ordinary(f,extent+1))
    embedded={}
    for owner in ie.DESCRIPTOR.message_types_by_name.values():
        for f in owner.fields:
            if f.message_type in lists:
                body,widths,base=lists[f.message_type]
                if base:
                    embedded[f.full_name]=[base,min(widths)*base[0],max(widths)*base[1]]
    return plans,simple,embedded


def check(f,body,widths,low,k,limit):
    levels=sums(widths,k)
    possible={n:s for row in levels[low:] for n,s in row.items()}
    top=max(possible)
    require(top==k*max(widths))
    def wire(seq):
        return b''.join(bytes([w-1,i])+bytes(w-2) for i,w in enumerate(seq,1))
    def parse(v):
        x=message_factory.GetMessageClass(f.message_type)()
        r,=x.DESCRIPTOR.fields
        _,member=r.message_type.fields
        pos=0
        while pos<len(v) and (limit is None or len(getattr(x,r.name))<limit):
            end=pos+1+v[pos]
            if end>len(v):
                return ['absent',0,len(v),None,None]
            try:
                child=product_read(body,v[pos+1:end],shared)
            except ValueError:
                return ['absent',0,len(v),None,None]
            row=getattr(x,r.name).add()
            getattr(row,member.name).CopyFrom(child)
            pos=end
        y=type(x).FromString(x.SerializeToString())
        items=getattr(y,r.name)
        pieces=[product_write(getattr(t,member.name)) for t in items]
        data=b''.join(bytes([len(t)])+t for t in pieces)
        require(data==v[:pos])
        allowed=low<=len(items)<=k and ordinary(f,len(data))
        return ['prefix' if pos<len(v) else 'complete',len(items),len(v),data.hex(),
                wrap(f,data) if allowed else None]

    samples={}
    stats=Counter()
    def test(label,v):
        raw=wrap(f,v)
        result=parse(v)
        require(result[:3]==list_read(f,v,limit))
        samples[label]=[raw,ordinary(f,len(v)),result]
        stats[result[0]]+=1
        if result[-1]==raw:
            stats['exact']+=1
        return result

    for n in range(256):
        v=wire(possible[n]) if n in possible else bytes(n)
        require(len(v)==n)
        result=test('outer-'+str(n),v)
        require((result[-1] is not None)==(n in possible))
        if n in possible:
            require(result[-1]==samples['outer-'+str(n)][0])
        # All possible inner L octets, with a complete body when it fits.
        v=bytes([n])+bytes(min(n,254))
        result=test('inner-'+str(n),v)
        require((result[0]=='complete')==(n+1 in widths))
    for index in range(k+1):
        prefix=wire([min(widths)]*index)
        result=test('bad-'+str(index),prefix+b'\xff')
        require(result[0]==('prefix' if index==limit else 'absent'))
    large=wire([max(widths)]*k)
    for name,v in [('wide-tail',large+b'\xff'),('next',large+wire([min(widths)])),
                   ('short-next',wire([min(widths)]*(k+1))),
                   ('mixed',wire([max(widths)]*(k-1)+[max(widths)-1])+b'\xff')]:
        if len(v)>255:
            continue
        result=test(name,v)
        if name=='mixed':
            continue
        if limit is not None:
            require(result[0]=='prefix' and result[1]==k and result[-1] is not None)
        elif name=='wide-tail':
            require(result[0]=='absent')
        else:
            require(result[0]=='complete' and result[1]==k+1 and result[-1] is None)
    # A one-octet overshoot can also be a complete (K+1)-item list.
    more=sums(widths,k+1)[-1]
    if top+1 in more:
        result=test('over-by-one',wire(more[top+1]))
        require(result[0]==('prefix' if limit is not None else 'complete'))
    return dict(widths=widths,k=k,low=low,limit=limit,totals=sorted(possible),
                by_count=[sorted(level) for level in levels],stats=stats,samples=samples)


def main():
    plans,simple,embedded=derive()
    out=Path(sys.argv[3])
    report={f.full_name:check(f,*p) for f,p in plans.items()}
    (out/'extent.json').write_text(json.dumps(dict(lists=report,simple=simple,embedded=embedded)))
    if sys.argv[4]!='control':
        prior.main()


if __name__=='__main__':
    main()
