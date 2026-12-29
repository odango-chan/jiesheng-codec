"""Independent R field options vs W declarations. No migration table in resolution."""
import csv, json, sys
from collections import Counter
from pathlib import Path
from google.protobuf import descriptor_pb2 as dp
from compare import files

root=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(root/'W/gen'))
from nascodec.v1 import nas_options_pb2 as n
import nas_compact_pb2 as c
import nas_scalar_pb2 as common
from orthogonal import NoF
assert not hasattr(c,'F')
def load(k):
    ds=dp.FileDescriptorSet.FromString((root/k/'gen/all.pb').read_bytes())
    return {m.name+'.'+f.name:(m,f) for p in ds.file if p.name in files for m in p.message_type for f in m.field}, \
           {r.id:r for p in ds.file if p.name=='nas_rules.proto' for r in p.options.Extensions[n.nas_file].rules}
R,rules=load('R')
W,lib=load('W')
assert rules==lib and len(rules)==833 and R.keys()==W.keys()
def raw(k): return R[k][1].options.Extensions[n.nas]
def rows(v):
    with (root/v/'decl.csv').open() as stream:
        return {r['owner']+'.'+r['field']:r['decl'] for r in csv.DictReader(stream)}
before,after=rows('V'),rows('W')
changed={k for k in before if before[k]!=after[k]}
assert changed=={k for k in before if '(NAS.F)' in before[k]} and len(changed)==230
counts={r.count.list_field.message.split('.')[-1]+'.'+r.count.list_field.field:r.count
        for r in rules.values() if r.HasField('count')}
t=Counter()
for k in sorted(changed):
    print('FIELD',k,after[k])
    m,f=W[k]
    o=f.options
    x=raw(k)
    if x.delegation_rule_id:
        rid=o.Extensions[c.BIND] if o.HasExtension(c.BIND) else m.options.Extensions[c.DEFAULT_BIND]
        assert x.delegation_rule_id==rid
        d=lib[rid].delegated
        t['delegation']+=1
        t[n.NasDelegationBoundary.Name(d.boundary)]+=1
        default='delegated' if f.type==f.TYPE_BYTES else 'wire'
        eff=c.Slot.Source.Name(o.Extensions[c.SOURCE]).lower() if o.HasExtension(c.SOURCE) else default
        assert x.value_source==eff
        if eff!=default:
            t['override']+=1
            if x.bit_width and eff=='wire': t['regression']+=1
        if not d.boundary_known:
            assert lib[rid].readiness==n.NAS_RULE_READINESS_INCOMPLETE
            t['blocked']+=1
        if d.fixed_octets and x.bit_width and d.fixed_octets*8!=x.bit_width:
            t['width']+=1
    if o.HasExtension(c.MIN_ITEMS):
        assert x.repetition==n.NAS_IE_REPETITION_REPEATED_REQUIRED
        assert f.label==f.LABEL_REPEATED
        t['required']+=1
        for size in (0,1,2,255,256,300,301):
            # Active list only. Model a required list as nonempty, conditional on this interpretation.
            for direction in ('encode','decode'):
                for avail in (0,1,size,max(0,size-1),size+1):
                    def trace(minimum):
                        if size<minimum: return ('minimum',0)
                        if k in counts and size>counts[k].max_count: return ('maximum',0)
                        if size>avail: return ('short',0)
                        return ('ok',size)
                    assert trace(1)==trace(o.Extensions[c.MIN_ITEMS])
                    t[direction]+=1
    if o.HasExtension(c.LOCAL_COUNTER):
        assert k in counts and not o.Extensions[c.LOCAL_COUNTER] and not x.count_source_field
        t['no_alias']+=1
    if o.HasExtension(c.SOURCE) and not x.delegation_rule_id: t['other_override']+=1
    if o.HasExtension(c.SOURCE):
        # Mutation: remove this occurrence's explicit source and re-resolve.
        import importlib
        module=next(importlib.import_module(p[:-6]+'_pb2') for p in files
                    if hasattr(importlib.import_module(p[:-6]+'_pb2'),m.name))
        fd=getattr(module,m.name).DESCRIPTOR.fields_by_name[f.name]
        copy=dp.FieldOptions()
        copy.CopyFrom(o)
        copy.ClearExtension(c.SOURCE)
        _,u=NoF(root/'W/gen')(copy,c,fd)
        fallback=c.Slot.Source.Name(u['source']).lower() if 'source' in u else (
            'derived' if 'length' in u or 'count' in u else 'wire' if 'bits' in u else '')
        assert fallback!=x.value_source,k
        t['source_mutation']+=1
assert (t['required'],t['delegation'],t['blocked'],t['no_alias'],t['width'])==(33,106,2,5,7)
assert (t['override'],t['regression'],t['source_mutation'])==(17,5,20)
bad=[k for k,b in counts.items() if b.min_count>0 and raw(k).repetition!=n.NAS_IE_REPETITION_REPEATED_REQUIRED]
assert len(counts)==28 and len(bad)==2
print('COUNT COUNTEREXAMPLES',bad)
# Two independently oriented bit implementations. Success retains all untouched bits.
def get(b,start,width):
    return int(''.join(format(v,'08b') for v in b)[start:start+width],2)
def put(b,start,width,v):
    s=''.join(format(t,'08b') for t in b)
    return int(s[:start]+format(v,'0%db'%width)+s[start+width:],2).to_bytes(len(b),'big')
for k in sorted(changed):
    x=raw(k)
    if not x.delegation_rule_id or not x.bit_width: continue
    wire=W[k][1].options.Extensions[common.WIRE]
    start=(x.bit_octet-1)*8+8-(x.bit_msb or 8)
    pos=(wire.at-1)*8+8-(wire.msb or 8)
    width=wire.bits
    nbytes=(start+x.bit_width+7)//8
    mask=(1<<width)-1
    for b in (bytes(nbytes),b'\xff'*nbytes,bytes(range(nbytes)),b'\xa5'*nbytes):
        for limit in range(nbytes+1):
            if limit*8<start+x.bit_width:
                assert limit*8<pos+width
                t['short']+=1
                continue
            shift=limit*8-pos-width
            num=int.from_bytes(b,'big')
            assert get(b,start,x.bit_width)==(num>>shift)&mask
            t['read']+=1
            for value in (0,1,mask//2,mask):
                want=put(b,start,x.bit_width,value)
                got=((num&~(mask<<shift))|(value<<shift)).to_bytes(nbytes,'big')
                assert want==got
                t['write']+=1
# Cross-field witnesses. Build and read independently of the other direction.
def location(key):
    w=W[key][1].options.Extensions[common.WIRE]
    return (w.at-1)*8+8-(w.msb or 8),w.bits
for owner,values,vector in [
        ('PlmnIdentity',dict(mcc_digit_1=3,mcc_digit_2=1,mcc_digit_3=0,mnc_digit_1=2,mnc_digit_2=6,mnc_digit_3=0),'130062'),
        ('RegistrationWaitRange',dict(minimum_registration_wait_time=1,maximum_registration_wait_time=3),'0103'),
        ('NrCgi',dict(nr_cell_id=0x123456789),'1234567890')]:
    src=bytes.fromhex(vector)
    out=bytes(len(src))
    for name,val in values.items():
        a,w=location(owner+'.'+name)
        assert get(src,a,w)==val
        out=put(out,a,w,val)
    assert out==src
print('ORTHOGONAL PASS',dict(t))
