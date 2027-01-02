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
            if root.name in ('L','review') and any(row[:2]==[m.name,f.number] for row in control['singular']):
                continue
            if not f.containing_oneof and f.GetOptions().HasExtension(o.M) and attribute(f).HasField('format'):
                sites[m.name,f.number]=width(f)
    for owner,_,_,_,number,fmt in control['examples']:
        if (owner,number) not in sites:
            # The driver has verified the descriptor quotient for J.
            require(root.name in ('J','K','L','review'))
            stats['folded']+=1
            continue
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
    assert stats['folded']=={'K':7,'L':7,'review':7,'J':1}.get(root.name,0)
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


def grouped(extra):
    used=set()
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
            key=(r.message_type.name,member.number)
            n=extra[key]
            used.add(key)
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
    assert used==set(extra) and stats['products']==314


def check_headers():
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        for f in m.fields:
            t=f.message_type
            if t is None or t.fields:
                continue
            if 'Count' in t.enum_types_by_name:
                bits=t.enum_types_by_name['Count'].values_by_name['BITS'].number
                enum=t.enum_types_by_name.get('Size')
                low,high=(enum.values_by_name[x].number for x in ['MIN','MAX']) if enum else (0,(1<<bits)-1)
                target=next(x for x in m.fields[f.index+1:] if x.is_repeated)
                if target.GetOptions().HasExtension(ie.CONSTRAINT):
                    (a,b),=intervals(target.GetOptions().Extensions[ie.CONSTRAINT].size)
                    low,high=max(low,a),min(high,b)
                for n in {0,low,max(0,low-1),max(0,high-1),high,high+1}:
                    # Physical list shapes. Empty item placeholders test cardinality only.
                    obj=message_factory.GetMessageClass(m)()
                    rows=getattr(obj,target.name)
                    assert target.message_type is not None
                    for _ in range(n):
                        rows.add()
                    value=type(obj).FromString(obj.SerializeToString())
                    count=len(getattr(value,target.name))
                    assert count==n and not value.HasField(f.name)
                    if low<=count<=high:
                        assert count<1<<bits
                        assert ((count<<3)|5)>>3==n
                        stats['count_in']+=1
                    else:
                        stats['count_out']+=1
                stats['counts']+=1
            if f.index!=0 or len(m.fields)!=2 or not m.fields[1].GetOptions().HasExtension(o.M):
                continue
            if 'Selector' not in t.enum_types_by_name:
                continue
            tagbits=t.enum_types_by_name['Selector'].values_by_name['BITS'].number
            assert tagbits in (8,16)
            size=width(m.fields[1])
            for key in range(1<<tagbits):
                tag=key.to_bytes(tagbits//8,'big')
                payload=bytes([key&255])
                actual=tag+write(size,payload)
                before=bytes([key>>8,key&255] if tagbits==16 else [key])+bytes(size-1)+b'\1'+payload
                assert actual==before
                assert int.from_bytes(actual[:len(tag)],'big')==key
                assert take(size,actual+b'!',len(tag),len(actual))==(payload,len(actual))
                stats['tag_headers']+=1
            stats['tag_sites']+=1
    assert stats['counts']==32 and stats['tag_sites']==(6 if root.name in ('K','L','review') else 12)


def embedded():
    # All singular references to a shared, ordinary LV product, including siblings.
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        for f in m.fields:
            row=f.message_type
            if f.is_repeated or row is None or len(row.fields)!=1:
                continue
            member,=row.fields
            t=member.message_type
            if not member.GetOptions().HasExtension(o.M) or t is None:
                continue
            if not t.GetOptions().HasExtension(ie.TYPE_CONSTRAINT):
                continue
            n=width(member)
            for size in shapes(t,shared):
                v=bytes(range(size))
                x=message_factory.GetMessageClass(m)()
                child=getattr(getattr(x,f.name),member.name)
                child.CopyFrom(product_read(t,v,shared))
                y=type(x).FromString(x.SerializeToString())
                actual=product_write(getattr(getattr(y,f.name),member.name))
                assert write(n,actual)==bytes([size])+v
                assert take(n,bytes([size])+v+b'!',0,size+1)==(v,size+1)
                stats['embedded']+=1
    assert stats['embedded']==30


def direct_tags(oracle):
    arms=[]
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        for f in m.fields:
            if not f.containing_oneof or not f.GetOptions().HasExtension(o.M):
                continue
            a=attribute(f)
            if not a.HasField('iei'):
                continue
            n={o.TV:0,o.TLV:1,o.TLV_E:2}[a.format]
            bits=8-a.value_bits if not n else 8
            assert 0<=a.iei<(1<<bits)
            arms.append([f.name,a.iei,bits,n,f.message_type.full_name])
            obj=message_factory.GetMessageClass(m)()
            getattr(obj,f.name).SetInParent()
            assert type(obj).FromString(obj.SerializeToString()).WhichOneof(f.containing_oneof.name)==f.name
            stats['direct_arms']+=1
    assert len(arms)==7
    for head in range(256):
        matches=[row for row in arms if head>>(8-row[2])==row[1]]
        expected=[row for row in oracle if (head if row[2]==8 else head//16)==row[1]]
        assert matches==expected and len(matches)<=1
        if not matches:
            stats['unknown']+=1
            continue
        _,tag,bits,n,_=matches[0]
        if not n:
            assert bits==4 and (tag<<4 | head&15)==head
            stats['tv']+=1
            continue
        for length in sorted({0,1,255,256**n-1}):
            v=bytes(length)
            raw=bytes([tag])+write(n,v)
            assert raw==bytes([head])+length.to_bytes(expected[0][3],'big')+v
            assert take(n,raw+b'!',1,len(raw))==(v,len(raw))
            rejects(take,n,raw+b'!',1,len(raw)-1)
            rejects(take,n,raw+b'!',1,n)
            stats['direct_frames']+=1
    assert stats['unknown']==234 and stats['tv']==16


def singular(rows):
    for name,num,kind,_,marker,fmt in rows:
        m=ie.DESCRIPTOR.message_types_by_name[name]
        f=m.fields_by_number[num]
        assert f.message_type.name==kind and not f.is_repeated
        assert f.GetOptions().HasExtension(getattr(o,marker))
        n=width(f)
        assert n=={'LV':1,'LV_E':2}[fmt]
        def emit(x,v):
            if not x.HasField(f.name):
                require(f.containing_oneof is not None or f.GetOptions().HasExtension(o.C))
                return b''
            return write(width(f),v)
        obj=message_factory.GetMessageClass(m)()
        if f.containing_oneof:
            other=next(a for a in f.containing_oneof.fields if a!=f)
            getattr(obj,other.name).SetInParent()
        if f.containing_oneof or marker=='C':
            assert emit(obj,b'')==b''
            stats['unselected']+=1
        else:
            rejects(emit,obj,b'')
            stats['required_missing']+=1
        getattr(obj,f.name).SetInParent()
        obj=type(obj).FromString(obj.SerializeToString())
        if f.containing_oneof:
            assert obj.WhichOneof(f.containing_oneof.name)==f.name
        for size in ([3,6] if n==1 else [1,12,255,256,65535]):
            v=bytes(size)
            expected=(bytes([size]) if fmt=='LV' else bytes([size//256,size%256]))+v
            raw=emit(obj,v)
            assert raw==expected and take(n,raw+b'!',0,len(raw))==(v,len(raw))
            for end in {0,n-1,len(raw)-1}:
                rejects(take,n,raw+b'!',0,end)
                stats['lift_short']+=1
            stats['lift_frames']+=1
    assert (stats['unselected'],stats['required_missing'])==((2,0) if root.name=='review' else (3,1))


def main():
    control=json.loads((root.parent/'summary.json').read_text())
    if root.name=='review':
        singular(control['single_use'])
    if root.name=='L':
        singular(control['singular'])
    if root.name in ('K','L','review'):
        direct_tags(control['tag_oracle'])
    check_headers()
    embedded()
    extra=envelopes(control)
    lists(json.loads((Path(sys.argv[2])/'extent.json').read_text())['lists'])
    if extra:
        grouped(extra)
    stats['variant']=root.name
    print('Nested replay',dict(stats),flush=True)
    (root/'result.json').write_text(json.dumps(stats,indent=2))


if __name__=='__main__':
    main()
