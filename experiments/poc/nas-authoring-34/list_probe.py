"""Inspect candidate bindings in a fresh process. No source-name protocol dispatch."""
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
    assert stats['lengths']==16 and stats['counts']==(29 if factor else 32),stats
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



def body_wire(n,parts):
    return b''.join(write(n,p) for p in parts)


def read_items(n,data,end,count=None):
    pos=0
    parts=[]
    while (pos<end if count is None else len(parts)<count):
        piece,pos=take(n,data,pos,end)
        parts.append(piece)
    require(pos==end)
    return parts


def opaque():
    # Compare the old independent lengths and candidate scope placement. A
    # supplied V is opaque here, including zero-length samples outside its domain.
    for k,(source,mode) in plan['item'].items():
        r=fields[k]
        n=width(r)
        before={'LV':1,'LV_E':2}[mode]
        assert n==before
        for parts in [[],[b''],[b'a'],[b'',b'b'],[b'a',bytes(4)],[bytes(255)],[bytes(256**n-1)]]:
            expected=b''.join((bytes([len(p)]) if before==1 else bytes(divmod(len(p),256)))+p for p in parts)
            wire=body_wire(n,parts)
            assert wire==expected
            assert read_items(n,wire+b'!',len(wire))==parts
            assert read_items(n,wire+b'!',len(wire),len(parts))==parts
            for end in range(min(len(wire),10)):
                rejects(read_items,n,wire+b'!',end,len(parts))
                stats['item_cut']+=1
            if len(parts)>1:
                rejects(read_items,n,wire+b'!',len(wire),len(parts)-1)
            if r.message_type is None:
                msg=message_factory.GetMessageClass(r.containing_type)()
                getattr(msg,r.name).extend(parts)
                assert list(getattr(type(msg).FromString(msg.SerializeToString()),r.name))==parts
                stats['bytes_rows']+=1
            stats['item_frames']+=1
        rejects(write,n,bytes(256**n))
        stats['item_overflow']+=1
    for k,(parent,mode) in plan['outer'].items():
        p=fields[parent]
        n=width(p)
        for v in [b'',b'a',bytes(7),bytes(255),bytes(256**n-1)]:
            raw=write(n,v)
            assert raw==len(v).to_bytes(1 if mode=='LV' else 2,'big')+v
            assert take(n,raw+b'!',0,len(raw))==(v,len(raw))
            for end in {0,n-1,len(raw)-1}:
                rejects(take,n,raw+b'!',0,end)
                stats['outer_cut']+=1
            stats['outer_frames']+=1
        if k in plan['item']:
            inner=width(fields[k])
            parts=[b'a',b'bc']
            v=body_wire(inner,parts)
            raw=write(n,v)
            payload,end=take(n,raw+b'!',0,len(raw))
            assert read_items(inner,payload,len(payload))==parts
            assert end==len(raw)
            # An inner L that needs one byte beyond the outer V cannot borrow a suffix.
            bad=write(n,v[:-1])+v[-1:]
            payload,end=take(n,bad,0,len(bad))
            rejects(read_items,inner,payload,len(payload))
            stats['both']+=1
        rejects(write,n,bytes(256**n))
    assert stats['both']==5
    for k,mode in plan['restored'].items():
        f=fields[k]
        marker=f.containing_type.fields[f.index-1].message_type
        n=marker.enum_types_by_name['Length'].values_by_name['BITS'].number//8
        assert mode=='LV' and n==1
        v=b'\x12\x34'
        for shared_header in range(256):
            head=bytes([shared_header])
            wire=head+write(n,v)
            assert wire==head+b'\2'+v and take(1,wire+b'!',1,len(wire))==(v,len(wire))
            stats['packet_prefix']+=1


def paired():
    # Match the previous two-component domain, independent of names.
    for k in plan['item']:
        r=fields[k]
        t=r.message_type
        if not t or t.name!=plan['restricted'][1]:
            continue
        assert sorted(shapes(t,shared))==[1,4]
        n=width(r)
        counted=k not in plan['outer']
        if counted:
            marker=r.containing_type.fields[r.index-1].message_type
            assert marker.enum_types_by_name['Count'].values_by_name['BITS'].number==8
        else:
            top=width(fields[plan['outer'][k][0]])
            assert top==1
        vectors=[bytes([a])+d for a in (0,1,255) for d in (b'',bytes(3),b'\1\2\3',b'\xff'*3)]
        for values in [(v,) for v in vectors]+list(product(vectors,repeat=2))+[(b'\1',)*(255 if counted else 40)]:
            msg=message_factory.GetMessageClass(r.containing_type)()
            rows=getattr(msg,r.name)
            for v in values:
                rows.add().CopyFrom(product_read(t,v,shared))
            restored=getattr(type(msg).FromString(msg.SerializeToString()),r.name)
            data=body_wire(n,[product_write(x) for x in restored])
            wire=bytes([len(restored)])+data if counted else write(top,data)
            ref=b''.join(bytes([len(v)])+v for v in values)
            assert wire==bytes([len(values) if counted else len(ref)])+ref
            def decode(raw,end):
                require(end>=1)
                if counted:
                    require(raw[0]>0)
                    parts=read_items(n,raw[1:],end-1,raw[0])
                else:
                    data,stop=take(top,raw,0,end)
                    require(stop==end)
                    parts=read_items(n,data,len(data))
                return tuple(product_write(product_read(t,v,shared)) for v in parts)
            assert decode(wire+b'!',len(wire))==values
            for end in range(len(wire)):
                rejects(decode,wire+b'!',end)
                stats['paired_cut']+=1
            stats['paired']+=1
        for size in (2,3,5,8):
            rejects(product_read,t,bytes(size),shared)
            stats['excluded']+=1
        wire=bytes([2 if counted else 7])+bytes.fromhex('01010402000000')
        for i in (0,1,3):
            for b in range(256):
                if b!=wire[i]:
                    rejects(decode,wire[:i]+bytes([b])+wire[i+1:],len(wire))
                    stats['mutations']+=1
    assert stats['paired']==314 and stats['mutations']==1530


def conditional():
    pair=[fields[k] for k in plan['conditional_lv'].values()]
    assert pair[0].containing_type==pair[1].containing_type
    cls=message_factory.GetMessageClass(pair[0].containing_type)
    # The two flags are supplied by the enclosing test vector. This checks
    # branches after selection, not inference of a flag/target relation.
    for values in product([None,b'',b'\0',b'abc',bytes(32)],repeat=2):
        obj=cls()
        expected=b''
        for f,v in zip(pair,values):
            assert f.GetOptions().HasExtension(o.C)
            if v is not None:
                setattr(obj,f.name,v)
                expected+=bytes([len(v)])+v
        x=cls.FromString(obj.SerializeToString())
        assert [x.HasField(f.name) for f in pair]==[v is not None for v in values]
        raw=b''.join(write(width(f),getattr(x,f.name)) for f in pair if x.HasField(f.name))
        assert raw==expected
        def decode(end):
            pos=0
            y=cls()
            for f,v in zip(pair,values):
                if v is not None:
                    body,pos=take(width(f),raw+b'!',pos,end)
                    setattr(y,f.name,body)
            require(pos==end)
            return y
        assert decode(len(raw))==obj
        for end in range(len(raw)):
            rejects(decode,end)
            stats['conditional_short']+=1
        stats['conditional']+=1


def counts():
    # Verify the original 32 physical positions even if a type is reused.
    for k,(dest,bits,kind,type_name) in plan['count'].items():
        bind=fields[dest]
        grouped=factor and dest in plan['factored']
        if grouped:
            assert bind.GetOptions().HasExtension(o.C) and not bind.is_repeated
            prefix,r=bind.message_type.fields
        else:
            prefix,r=fields[k],bind
            assert prefix.GetOptions().HasExtension(o.C)==(kind=='conditional')
            assert next(z for z in r.containing_type.fields[prefix.index+1:] if z.is_repeated)==r
        marker=prefix.message_type
        assert marker.name==type_name and marker.enum_types_by_name['Count'].values_by_name['BITS'].number==bits
        assert r.is_repeated
        enum=marker.enum_types_by_name.get('Size')
        lo,hi=(enum.values_by_name[x].number for x in ['MIN','MAX']) if enum else (0,2**bits-1)
        if r.GetOptions().HasExtension(ie.CONSTRAINT):
            (a,b),=intervals(r.GetOptions().Extensions[ie.CONSTRAINT].size)
            lo,hi=max(lo,a),min(hi,b)
        cls=message_factory.GetMessageClass(bind.containing_type)
        for n in {0,lo,max(0,lo-1),max(0,hi-1),hi,hi+1}:
            msg=cls()
            parent=getattr(msg,bind.name) if grouped else msg
            if grouped:
                parent.SetInParent()
            rows=getattr(parent,r.name)
            if r.message_type:
                for _ in range(n):
                    rows.add()
            else:
                rows.extend([b'']*n)
            restored=cls.FromString(msg.SerializeToString())
            target=getattr(restored,bind.name) if grouped else restored
            value=len(getattr(target,r.name))
            assert n==value and not target.HasField(prefix.name)
            stats['count_in' if lo<=value<=hi else 'count_out']+=1
        if dest not in plan['factored']:
            continue
        left,right=r.message_type.fields
        assert left.message_type==right.message_type and bits==8
        # Presence is an input of the surrounding process, never inferred from retained rows.
        for count in [None,0,1,2,255,256]:
            obj=cls()
            if count is None:
                assert not getattr(obj,bind.name) if not grouped else not obj.HasField(bind.name)
                stats['omitted']+=1
                continue
            parent=getattr(obj,bind.name) if grouped else obj
            if grouped:
                parent.SetInParent()
            values=getattr(parent,r.name)
            ref=bytearray()
            for i in range(count):
                x=values.add()
                getattr(x,left.name).value=i
                getattr(x,right.name).value=65535-i
                ref.extend(i.to_bytes(2,'big')+(65535-i).to_bytes(2,'big'))
            back=cls.FromString(obj.SerializeToString())
            if grouped:
                assert back.HasField(bind.name)
            items=getattr(getattr(back,bind.name) if grouped else back,r.name)
            if count==256:
                rejects(bytes,[len(items)])
                stats['port_overflow']+=1
                continue
            raw=bytes([len(items)])+b''.join(product_write(x) for x in items)
            assert raw==bytes([count])+ref
            def read(end):
                require(end>=1 and 1+raw[0]*4==end)
                return [product_read(r.message_type,raw[i:i+4],shared) for i in range(1,end,4)]
            assert read(len(raw))==list(items)
            for end in range(len(raw)):
                rejects(read,end)
                stats['port_cut']+=1
            stats['port_cases']+=1
    assert (stats['count_in'],stats['count_out'])==(96,46)
    assert (stats['omitted'],stats['port_cases'],stats['port_overflow'])==(4,16,4)


if __name__=='__main__':
    inspect()
    paired()
    opaque()
    conditional()
    counts()
    lists(json.loads((Path(sys.argv[2])/'extent.json').read_text())['lists'])
    print('List scope probe',root.name,stats,flush=True)
    (root/'result.json').write_text(json.dumps(stats,indent=2))
