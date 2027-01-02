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


if __name__=='__main__':
    inventory()
    lists(json.loads((Path(sys.argv[2])/'extent.json').read_text())['lists'])
    conditional()
    print('Combined replay',root.name,dict(stats),flush=True)
    (root/'result.json').write_text(json.dumps(stats,indent=2))
