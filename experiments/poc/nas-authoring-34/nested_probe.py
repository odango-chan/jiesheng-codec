"""New PB only. Old control observations are checked after decisions, never used as dispatch."""
import json
import sys
from collections import Counter
from itertools import product
from pathlib import Path
from google.protobuf import message_factory
from direct_probe import (ie,o,api,root,require,attribute,intervals,product_read,
                          product_write,shared,shapes,fits)

stats=Counter()


def width(f):
    return {o.LV:1,o.LV_E:2}[attribute(f).format]


def write(n,v):
    return len(v).to_bytes(n,'big')+v


def take(n,data,pos,end):
    require(0<=pos<=end<=len(data) and n<=end-pos)
    start=pos+n
    stop=start+int.from_bytes(data[pos:start],'big')
    require(stop<=end)
    return data[start:stop],stop


def rejects(fn,*args):
    try:
        fn(*args)
    except (ValueError,OverflowError):
        return
    raise AssertionError('bad boundary accepted')


def envelopes(control):
    sites={}
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        for f in m.fields:
            if f.GetOptions().HasExtension(o.M) and attribute(f).HasField('format'):
                sites[m.name,f.number]=width(f)
    for owner,_,_,_,number,fmt in control['examples']:
        n=sites.pop((owner,number))
        assert n=={'LV':1,'LV_E':2}[fmt]
        top=256**n-1
        for v in sorted({0,1,2,7,8,127,128,254,255,top-1,top} | ({256,257} if n==2 else set())):
            payload=bytes(i%251 for i in range(v))
            expected=(bytes([v]) if n==1 else bytes([v>>8,v&255]))+payload
            raw=write(n,payload)
            assert raw==expected
            buf=b'X'+raw+b'!'
            stop=1+len(raw)
            assert take(n,buf,1,stop)==(payload,stop)
            assert take(n,buf,1,stop+1)==(payload,stop)
            for cut in sorted({1,n,stop-1}):
                rejects(take,n,buf,1,cut)
                stats['short']+=1
            stats['frames']+=1
        rejects(write,n,bytes(top+1))
        stats['overflow']+=1
    return sites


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
        getattr(items.add(),member.name).CopyFrom(child)
    restored=type(msg).FromString(msg.SerializeToString())
    rows=getattr(restored,r.name)
    data=b''.join(write(n,product_write(getattr(x,member.name))) for x in rows)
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
            fields=r.message_type.fields
            if len(fields)!=1 or not fields[0].GetOptions().HasExtension(o.M):
                continue
            member,=fields
            if member.message_type is None or not member.message_type.GetOptions().HasExtension(ie.TYPE_CONSTRAINT):
                continue
            samples=oracle.pop(f.full_name)['samples']
            for label,(raw,old_domain,expected) in samples.items():
                actual=replay(f,r,member,bytes.fromhex(raw))
                assert actual==[old_domain,expected],(f.full_name,label,actual,expected)
                stats['list_samples']+=1
            stats['list_uses']+=1
    assert not oracle and stats['list_samples']==3186


def grouped(extra):
    # Structural test for the two ways the enclosing list ends.
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        for r in m.fields:
            if not r.is_repeated or r.message_type is None or len(r.message_type.fields)!=1:
                continue
            member,=r.message_type.fields
            opts=member.GetOptions()
            if not opts.HasExtension(ie.CONSTRAINT) or not opts.HasExtension(o.M):
                continue
            c=opts.Extensions[ie.CONSTRAINT]
            if not c.with_components:
                continue
            n=extra.pop((r.message_type.name,member.number))
            body=member.message_type
            counted=r.index>0
            if counted:
                marker=m.fields[r.index-1].message_type
                bits=marker.enum_types_by_name['Count'].values_by_name['BITS'].number
                assert bits==8
            else:
                assert width(r)==1
            variants=[]
            for size in shapes(body,shared):
                raw=bytes(size)
                x=product_read(body,raw,shared)
                if fits(c,x,size):
                    variants.append(size)
                else:
                    stats['excluded_mapped']+=1
            assert sorted(variants)==[1,4]
            vectors=[bytes([s])+d for s in [0,1,255] for d in [b'',bytes(3),b'\x01\x02\x03',b'\xff'*3]]
            for values in [(v,) for v in vectors]+list(product(vectors,repeat=2))+[(b'\x01',)*(255 if counted else 40)]:
                msg=message_factory.GetMessageClass(m)()
                rows=getattr(msg,r.name)
                for v in values:
                    child=product_read(body,v,shared)
                    assert fits(c,child,len(v))
                    getattr(rows.add(),member.name).CopyFrom(child)
                obj=type(msg).FromString(msg.SerializeToString())
                restored=getattr(obj,r.name)
                data=b''.join(write(n,product_write(getattr(x,member.name))) for x in restored)
                raw=bytes([len(restored)])+data if counted else write(width(r),data)
                ref=b''.join(bytes([len(v)])+v for v in values)
                assert raw==bytes([len(values) if counted else len(ref)])+ref
                if counted:
                    pos,end=1,len(raw)
                    assert raw[0]==len(values)
                else:
                    _,end=take(width(r),raw+b'!',0,len(raw))
                    pos=width(r)
                read=[]
                while pos<end:
                    v,pos=take(n,raw,pos,end)
                    x=product_read(body,v,shared)
                    assert fits(c,x,len(v))
                    read.append(product_write(x))
                assert tuple(read)==values and pos==end==len(raw)
                stats['products']+=1
    assert not extra and stats['products']==314


def main():
    control=json.loads((root.parent/'summary.json').read_text())
    extra=envelopes(control)
    lists(json.loads((Path(sys.argv[2])/'extent.json').read_text())['lists'])
    if extra:
        grouped(extra)
    stats['variant']=root.name
    print('Nested replay',dict(stats),flush=True)
    (root/'result.json').write_text(json.dumps(stats,indent=2))


if __name__=='__main__':
    main()
