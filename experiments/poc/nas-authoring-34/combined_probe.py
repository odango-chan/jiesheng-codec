"""Probe the isolated PB classes with the unmodified core option descriptors."""
import sys
import json
from pathlib import Path
from list_probe import (root,fields,owners,stats,plan,ie,o,api,attribute,width,write,take,
                        rejects,require,product,product_read,product_write,shared,shapes,
                        message_factory,lists,body_wire,read_items,conditional)
from core import options_pb2 as core
info=json.loads((root.parent/'index.json').read_text())[root.name]


def axes(r):
    a=r.GetOptions()
    seq=a.Extensions[core.SEQUENCE_OF]
    b=a.Extensions[core.FRAME].PREFIX_BITS if a.HasExtension(core.FRAME) else 0
    term=seq.WhichOneof('termination')
    require(term=='COUNT' or (term=='END' and seq.END and b))
    c=seq.COUNT.PREFIX_BITS if term=='COUNT' else 0
    low=seq.SIZE.RANGE.MIN if seq.HasField('SIZE') else 0
    high=2**c-1 if c else 2**64-1
    if a.HasExtension(ie.CONSTRAINT):
        x,=a.Extensions[ie.CONSTRAINT].size.range
        low,high=max(low,x.min),min(high,x.max)
    n=0
    if any(a.HasExtension(e) for e in (o.C,o.M,o.O)) and attribute(r).HasField('format'):
        n=width(r)
    return b,c,low,high,n


def inventory():
    oldsites=set()
    for k,f in fields.items():
        t=f.message_type
        if t and not t.fields:
            stats['counts']+=int('Count' in t.enum_types_by_name)
            stats['lengths']+=int(any(x in t.enum_types_by_name for x in ['Length','ItemLength']))
        if not f.GetOptions().HasExtension(core.SEQUENCE_OF):
            continue
        assert f.is_repeated
        old,bits,count,lower,fmt,cond=info['many'][k]
        b,c,lo,hi,n=axes(f)
        assert (b,c,n)==(bits,count,{'LV':1,'LV_E':2,'':0}[fmt]) and lo>=lower
        if cond:
            assert f.GetOptions().HasExtension(getattr(o,cond))
        oldsites.add(old)
        stats['frames' if b else 'prefix_counts']+=1
        if n:
            stats['both_lengths' if b else 'count_and_item']+=1
    assert len(oldsites)==len(info['many'])
    assert stats['counts']==(6 if root.name=='scoped' else 1)
    assert stats['lengths']==(14 if root.name=='scoped' else 13)
    for m in info['dropped']:
        assert m not in owners
    print('Combined inventory',root.name,dict(stats),flush=True)


def paired():
    # Match the previous two-component domain, independent of names.
    for k in info['many']:
        r=fields[k]
        t=r.message_type
        if not t or t.name!=plan['restricted'][1]:
            continue
        assert sorted(shapes(t,shared))==[1,4]
        b,c,lo,hi,n=axes(r)
        counted=bool(c)
        top=b//8
        assert n==1 and ((top==1 and not c) or (c==8 and not b and lo==1))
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
                    require(lo<=raw[0]<=hi)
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


def frame_cases():
    for k,(source,*_) in info['many'].items():
        f=fields[k]
        b,c,lo,hi,n=axes(f)
        if not b:
            continue
        # Old isolated source: enclosing format or local prefix, then complete items.
        earlier=plan['outer'].get(source,[None,plan['restored'].get(source)])[1]
        bits={'LV':8,'LV_E':16,None:24}[earlier]
        step={'LV':1,'LV_E':2,'':0}[plan['item'].get(source,[None,''])[1]]
        assert (b,n)==(bits,step)
        for parts in [[],[b'a'],[b'ab',b'xyz'],[bytes(8),bytes(7),b'!']]:
            value=b''.join(len(x).to_bytes(step,'big')+x if step else x for x in parts)
            wire=write(b//8,body_wire(n,parts) if n else b''.join(parts))
            assert wire==len(value).to_bytes(bits//8,'big')+value
            # The next field is outside the frame even when in the same input.
            raw=b'P'+wire+b'NEXT'
            v,end=take(b//8,raw,1,len(raw))
            assert v==value and raw[end:]==b'NEXT'
            if n:
                assert read_items(n,v,len(v))==parts
                if v:
                    rejects(read_items,n,v,len(v)-1)
                    stats['nested_cross']+=1
            for stop in range(1,end):
                rejects(take,b//8,raw,1,stop)
                stats['short_frame']+=1
            stats['whole_cases']+=1
        for L in (0,1,2**b-1):
            assert int.from_bytes(L.to_bytes(b//8,'big'),'big')==L
        rejects(int.to_bytes,2**b,b//8,'big')


def counter_cases():
    changed={entry[0]:k for k,entry in info['many'].items() if entry[2]}
    for source,(target,bits,kind,typ) in plan['count'].items():
        if target not in changed:
            marker=fields[source]
            t=marker.message_type
            assert t.name==typ and t.enum_types_by_name['Count'].values_by_name['BITS'].number==bits
            width_bits=bits
            r=fields[target]
            assert r.index-marker.index==(2 if kind=='separated' else 1)
            enum=t.enum_types_by_name.get('Size')
            lo=enum.values_by_name['MIN'].number if enum else 0
            hi=(1<<bits)-1
            step=0
        else:
            r=fields[changed[target]]
            _,width_bits,lo,hi,step=axes(r)
            assert width_bits==bits
            if kind=='conditional':
                assert r.GetOptions().HasExtension(o.C)
        # The legacy carrier's width, limits and target come from the direct descriptor.
        import nas_types_pb2 as lib
        e=lib.DESCRIPTOR.message_types_by_name[typ].enum_types_by_name.get('Size')
        low=e.values_by_name['MIN'].number if e else 0
        top=(1<<bits)-1
        if r.GetOptions().HasExtension(ie.CONSTRAINT):
            v,=r.GetOptions().Extensions[ie.CONSTRAINT].size.range
            low,top=max(low,v.min),min(top,v.max)
        assert (lo,hi)==(low,top)
        for count in range(1<<bits):
            expected='101'+format(count,'0'+str(bits)+'b')+'01101'
            actual=(5<<(width_bits+5))|(count<<5)|13
            assert int(expected,2)==actual
            assert ((actual>>5)&((1<<width_bits)-1))==count
            assert low<=top and (low<=count<=top)==(lo<=count<=hi)
            stats['count_codes']+=1
        for length in {0,lo,max(0,lo-1),max(0,hi-1),hi,hi+1}:
            msg=message_factory.GetMessageClass(r.containing_type)()
            rows=getattr(msg,r.name)
            if r.message_type:
                for _ in range(length):
                    rows.add()
            else:
                rows.extend([b'']*length)
            obj=type(msg).FromString(msg.SerializeToString())
            count=len(getattr(obj,r.name))
            assert count==length
            stats['count_in' if lo<=count<=hi else 'count_out']+=1
        if step:
            parts=[b'a',b'xyz']
            assert width_bits==8
            actual=bytes([len(parts)])+body_wire(step,parts)
            before={'LV':1,'LV_E':2}[plan['item'][target][1]]
            assert actual==b'\2'+b''.join(len(v).to_bytes(before,'big')+v for v in parts)
            assert read_items(step,actual[1:]+b'!',len(actual)-1,actual[0])==parts
            stats['count_item_pairs']+=1
        if kind=='separated':
            for count,tag in product(range(16),repeat=2):
                correct=(count<<4)|tag
                moved=(tag<<4)|count
                stats['swapped' if correct!=moved else 'same']+=1
    assert stats['count_codes']==71600 and stats['swapped']==240
    assert (stats['count_in'],stats['count_out'])==(96,46)


def presence():
    # Absence and a transmitted empty list have different bytes and equal
    # repeated slots unless an independent parent condition supplies presence.
    for k,(source,b,c,_,_,cond) in info['many'].items():
        if cond not in ('C','O'):
            continue
        r=fields[k]
        cls=message_factory.GetMessageClass(r.containing_type)
        x,y=cls(),cls()
        getattr(y,r.name).extend([])
        assert x==y and not r.has_presence
        rejects(x.HasField,r.name)
        if axes(r)[2]==0:
            assert (b or c)>0 and (0).to_bytes((b or c)//8,'big')!=b''
            stats['needs_guard']+=1
        else:
            stats['guard_min']+=1
    # No formula may substitute the retained count for the physical count.
    raw=bytes.fromhex('02 01 00 01 ff 7e')
    vals=read_items(1,raw[1:],4,raw[0])
    assert len(vals)==2 and len([v for v in vals if v!=b'\xff'])==1 and raw[5]==126
    # A positive physical count can even coexist with zero retained items.
    assert raw[0]>0 and not [v for v in vals if v==b'']
    stats['projection_controls']=2


def values():
    for k,(old,fmt) in info['single'].items():
        f=fields[k]
        cls=message_factory.GetMessageClass(f.containing_type)
        obj=cls()
        assert not obj.HasField(f.name)
        if f.message_type:
            getattr(obj,f.name).SetInParent()
        else:
            setattr(obj,f.name,b'')
        restored=cls.FromString(obj.SerializeToString())
        assert restored.HasField(f.name)
        if f.containing_oneof:
            assert restored.WhichOneof(f.containing_oneof.name)==f.name
        for v in (b'',b'x',bytes(255)):
            wire=write(width(f),v)
            assert wire==len(v).to_bytes({'LV':1,'LV_E':2}[fmt],'big')+v
            assert take(width(f),wire+b'!',0,len(wire))==(v,len(wire))
            stats['values']+=1
    for k,fmt in info['transfer'].items():
        for size in (3,6):
            assert write(width(fields[k]),bytes(size))==bytes([size])+bytes(size)
            stats['extra']+=1


def triple():
    # Read the successful syntax control, not a NAS business field.
    from google.protobuf import descriptor_pb2 as pb
    fds=pb.FileDescriptorSet.FromString((root.parent/'controls'/'test.pb').read_bytes())
    f=fds.file[0].message_type[0].field[0]
    b=f.options.Extensions[core.FRAME].PREFIX_BITS//8
    c=f.options.Extensions[core.SEQUENCE_OF].COUNT.PREFIX_BITS//8
    n={o.LV:1,o.LV_E:2}[f.options.Extensions[o.M].format]
    assert (b,c,n)==(1,1,1)
    def pack(items):
        return write(b,len(items).to_bytes(c,'big')+body_wire(n,items))
    def unpack(raw,end):
        v,stop=take(b,raw,0,end)
        require(len(v)>=c)
        count=int.from_bytes(v[:c],'big')
        return read_items(n,v[c:],len(v)-c,count),stop
    for items in [[],[b''],[b'\1',b'\2\0\0\0'],[b'']*254,[bytes(253)]]:
        body=bytes([len(items)])+b''.join(bytes([len(p)])+p for p in items)
        raw=pack(items)
        assert raw==bytes([len(body)])+body
        assert unpack(raw+b'!',len(raw)+1)==(items,len(raw))
        for cut in range(len(raw)):
            rejects(unpack,raw+b'!',cut)
            stats['triple_short']+=1
        stats['triple']+=1
    rejects(pack,[b'']*255)
    rejects(pack,[bytes(254)])
    wire=pack([b'\1',b'\2\0\0\0'])
    assert wire.hex()=='080201010402000000'
    for i in (0,1,2,4):
        for x in range(256):
            if x!=wire[i]:
                test=wire[:i]+bytes([x])+wire[i+1:]
                def exact():
                    parts,end=unpack(test,len(test))
                    require(end==len(test))
                    require(all(len(v) in (1,4) for v in parts))
                rejects(exact)
                stats['triple_mutated']+=1
    assert stats['triple_mutated']==1020


if __name__=='__main__':
    inventory()
    paired()
    frame_cases()
    counter_cases()
    presence()
    values()
    triple()
    lists(json.loads((Path(sys.argv[2])/'extent.json').read_text())['lists'])
    conditional()
    print('Combined replay',root.name,dict(stats),flush=True)
    (root/'result.json').write_text(json.dumps(stats,indent=2))
