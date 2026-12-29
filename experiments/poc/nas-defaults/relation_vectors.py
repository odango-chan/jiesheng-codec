"""Independent projections of direct R links and V target joins. No codec imports."""
import sys,importlib,json
from pathlib import Path
from collections import Counter
from google.protobuf import descriptor_pb2 as dp
from compare import files,observe
base=Path(sys.argv[1]).resolve()
variant=sys.argv[2] if len(sys.argv)>2 else 'V'
sys.path.insert(0,str(base/variant/'gen'))
from nascodec.v1 import nas_options_pb2 as n
import nas_compact_pb2 as c, nas_scalar_pb2, nas_rules_pb2
def read(k):
    ds=dp.FileDescriptorSet.FromString((base/k/'gen/all.pb').read_bytes())
    file=next(p for p in ds.file if p.name=='nas_rules.proto')
    data=json.loads((base/k/'gen/norm.json').read_text())
    return file,{a:n.NasFieldMetadata.FromString(bytes.fromhex(x)) for a,x in data.items()}
r,ref=read('R')
v,got=read(variant)
assert r.SerializeToString(deterministic=True)==v.SerializeToString(deterministic=True)
assert got==ref and len(ref)==1930
def registry(p): return {x.id:x for x in p.options.Extensions[n.nas_file].rules}
R,V=registry(r),registry(v)
assert len(R)==len(V)==833
classes={}
for name in files:
    m=importlib.import_module(name[:-6]+'_pb2')
    for d in m.DESCRIPTOR.message_types_by_name.values(): classes[d.full_name]=getattr(m,d.name)
def field(k):
    owner,name=k.rsplit('.',1)
    return classes[owner].DESCRIPTOR.fields_by_name[name]
def path(x): return x.message+'.'+x.field
def unique(pairs):
    result={}
    for k,val in pairs:
        if k in result: raise ValueError(k)
        result[k]=val
    return result
def guards(lib):
    return unique((path(b.field),b) for rule in lib.values() for b in rule.condition.bindings)
rg,vg=guards(R),guards(V)
assert len(rg)==len(vg)==489
def pred(k,index,sel):
    b=index[k]
    op=b.expression.operand
    assert op.field.field==sel.name and b.scope==n.NAS_CONDITION_SCOPE_BOTH
    assert b.presence_relation==n.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
    assert op.operator==n.NAS_CONDITION_OPERATOR_IN and len(op.enum_values)==1 and not op.integer_values
    return sel.enum_type.values_by_name[op.enum_values[0]].number
tot=Counter()
for name,cls in classes.items():
    for g in cls.DESCRIPTOR.oneofs:
        if not g.GetOptions().HasExtension(c.SELECT): continue
        spec=g.GetOptions().Extensions[c.SELECT]
        tot['sets']+=1
        rows=list(g.fields)
        sel=field((spec.ancestor or name)+'.'+spec.selector) if spec.selector else None
        width=ref[sel.full_name].bit_width if sel else 8
        assert 0<width<=16
        native=[];compact=[];fallback=None
        for a in rows:
            k=a.full_name
            u=ref[k]
            opts=a.GetOptions()
            raw=u.discriminator if u.HasField('discriminator') else (pred(k,rg,sel) if k in rg else None)
            if raw is None:
                assert fallback is None
                fallback=a.number
            else: native.append((raw,a.number))
            if a.number!=spec.otherwise:
                if spec.guarded: code=pred(k,vg,sel)
                elif opts.HasExtension(c.CASE): code=opts.Extensions[c.CASE]
                else:
                    slot=opts.Extensions[c.F]
                    assert slot.HasField('code')
                    code=slot.code
                compact.append((code,a.number))
            obj=cls()
            if a.message_type: getattr(obj,a.name).SetInParent()
            else: setattr(obj,a.name,b'')
            assert cls.FromString(obj.SerializeToString()).WhichOneof(g.name)==a.name
            tot['oneof']+=1
        table=unique(compact)
        assert all(0<=x<2**width for x in table)
        assert fallback==(spec.otherwise or None)
        for x in range(1<<width):
            want=next((tag for code,tag in native if x==code),fallback)
            actual=table.get(x,spec.otherwise or None)
            assert want==actual
            tot['decode']+=1
            tot['direct' if x in table else ('fallback' if actual else 'unmapped')]+=1
            # Encode compatibility for each selected arm, preserving the unknown code.
            for a in rows:
                assert (a.number==want)==(a.number==actual)
                tot['encode']+=1
            tot['tag-as-code-diff']+=int(want!=next((a.number for a in rows if a.number==x),fallback))
        try: unique(compact+compact[:1])
        except ValueError: tot['ambiguous']+=1
        else: raise AssertionError()
        print('SET',g.full_name,width,len(table),fallback)
assert tot['sets']==10 and tot['oneof']==77 and tot['direct']==72
print('VECTORS selector',dict(tot))

# Derive the right side by targets. Read explicit reference IDs on the left.
counts=Counter()
def joins(kind):
    return unique((path(getattr(getattr(row,kind),('count' if kind=='count' else 'length')+'_field')),row)
                  for row in V.values() if row.HasField(kind))
def variants(rule):
    if not rule.cases: return [None]
    typ=field(path(rule.discriminator_field)).enum_type
    return sorted(set(typ.values_by_name)|{x for c in rule.cases for x in c.when_enum_value})
def profiles(row,kind):
    # Pre-index the alternative's measurement expressions.
    cases={}
    for cse in row.cases:
        for code in cse.when_enum_value:
            assert code not in cases
            if kind=='count':
                cases[code]=('constant',cse.constant) if cse.source==1 else ('list',path(cse.list_field))
            else:
                assert cse.measure==3
                cases[code]=('constant',cse.constant_octets)
    if kind=='count':
        assert row.default_source==2
        fallback=('list',path(row.list_field))
    else:
        assert row.default_measure in (1,2) and not row.includes_length_field_itself
        fallback=('following','') if row.default_measure==1 else ('named',path(row.measured_field))
    return lambda x: cases.get(x,fallback)
def reference(row,op,kind):
    case=next((cse for cse in row.cases if op in list(cse.when_enum_value)),None) if op is not None else None
    if kind=='count':
        if case and case.source==n.NAS_COUNT_SOURCE_CONSTANT: return 'constant',case.constant
        return 'list',path(case.list_field if case and case.HasField('list_field') else row.list_field)
    if case: return 'constant',case.constant_octets
    if row.default_measure==n.NAS_LENGTH_MEASURE_NAMED_FIELD_OCTETS: return 'named',path(row.measured_field)
    return 'following',''
def limits(meta,row,kind,bits):
    low=meta.value_min if meta.HasField('value_min') else 0
    high=meta.value_max if meta.HasField('value_max') else (1<<32)-1
    if bits: high=min(high,(1<<bits)-1)
    if kind=='count': low=max(low,row.min_count);high=min(high,row.max_count)
    assert low<=high
    return low,high
def event(kind,mode,expr,bounds,sample,supplied,parent):
    value=expr[1] if expr[0]=='constant' else sample
    lo,hi=bounds
    err='range' if not lo<=value<=hi else ('conflict' if supplied is not None and supplied!=value else '')
    # Bounded local model. Parent capacity in measured units. No consumption inferred from count.
    if mode=='D':
        events=[('field',0,''),('parent',0,'short' if value>parent else ''),('check',0,err)]
    else:
        events=[('measure',0,''),('check',0,err),('parent',0,'short' if value>parent else '')]
    events.append(('stage',int(kind!='count' and value!=0),''))
    return value,events
for kind,prop in [('length_derivation','length_derivation_rule_id'),('count','count_rule_id')]:
    idx=joins(kind)
    assert len(idx)==(28 if kind=='count' else 82)
    assert set(idx)=={k for k,x in ref.items() if getattr(x,prop)}
    for k,item in idx.items():
        m=ref[k]; other=got[k]
        assert item.id==getattr(m,prop)
        left=getattr(R[getattr(m,prop)],kind)
        right=getattr(item,kind)
        compiled=profiles(right,kind)
        counts[kind]+=1
        widths={m.bit_width}
        if m.length_width_rule_id:
            assert left.length_width_rule_id==right.length_width_rule_id==m.length_width_rule_id
            w=R[m.length_width_rule_id].length_width
            y=V[right.length_width_rule_id].length_width
            widths=set()
            by=unique(((c.direction,c.when_value),c.width) for c in y.cases)
            for direction in (1,2):
                for code in {c.when_value for c in w.cases}|{-1}:
                    l=next((c.width for c in w.cases if c.direction in (0,direction) and c.when_value==code),w.default_width)
                    alt=by.get((direction,code),by.get((0,code),y.default_width))
                    assert l==alt
                    widths.add(l*8)
                    counts['width-cases']+=1
        for op in variants(left):
            lp=reference(left,op,kind); rp=compiled(op)
            assert lp==rp
            if lp[0] in ('list','named'): assert field(lp[1])
            counts['paths']+=1
            for width in widths:
                bl=limits(m,left,kind,width);br=limits(other,right,kind,width)
                assert bl==br
                lo,hi=bl
                for sample in {0,1,max(0,lo-1),lo,hi,hi+1}:
                    for mode in ('D','E'):
                        for parent,supplied in [(sample,None),(max(0,sample-1),sample),(sample,sample+1)]:
                            lv,le=event(kind,mode,lp,bl,sample,supplied,parent)
                            rv,re=event(kind,mode,rp,br,sample,supplied,parent)
                            assert (lv,le)==(rv,re)
                            counts[mode]+=1
                            for work in range(5):
                                for octets in (0,1):
                                    assert observe(le,work,octets)==observe(re,work,octets)
                                    counts['cuts']+=1
assert counts['D']==counts['E']
print('VECTORS extent',dict(counts))

# A structural octet oracle separate from the normalized descriptor walkers.
# Covers only parameter shells and fixed payloads, with opaque unknowns.
from struct import pack,unpack
qname='ca.protocol.nas.v1.QosFlowParameter'
q=classes[qname]
group=q.DESCRIPTOR.oneofs_by_name['value']
select=group.GetOptions().Extensions[c.SELECT]
assert select.selector=='identifier'
table=unique((a.GetOptions().Extensions[c.CASE],a) for a in group.fields if a.GetOptions().HasExtension(c.CASE))
unknown=q.DESCRIPTOR.fields_by_number[select.otherwise]
assert joins('length_derivation')[qname+'.length'].length_derivation.default_measure==1
def oracle(code,v):
    if code==1: return 'five_qi',(v[0],)
    if 2<=code<=5:
        return ['gfbr_uplink','gfbr_downlink','mfbr_uplink','mfbr_downlink'][code-2],unpack('>BH',v)
    if code==6: return 'averaging_window',unpack('>H',v)
    if code==7: return 'eps_bearer_identity',(v[0]>>4,)
    return 'unknown',(v,)
def decode(b,limit):
    if limit<1: return 'missing-id',0
    if limit<2: return 'missing-length',0
    code,nbytes=b[0],b[1]
    end=2+nbytes
    if end>limit: return 'parent',0
    a=table.get(code,unknown)
    obj=q(identifier=code,length=nbytes)
    child=getattr(obj,a.name)
    for f in a.message_type.fields:
        md=got[f.full_name]
        if f.type==f.TYPE_BYTES: val=b[2:end]
        else:
            start=1+md.bit_octet
            stop=start+(md.bit_width+7)//8
            if stop>end: return 'child',0
            val=int.from_bytes(b[start:stop],'big')>>((stop-start)*8-md.bit_width)
        setattr(child,f.name,val)
    return obj,end
def encode(obj):
    arm=table.get(obj.identifier,unknown)
    if obj.WhichOneof('value')!=arm.name: return 'arm'
    buf=bytearray()
    for f in arm.message_type.fields:
        md=got[f.full_name]
        x=getattr(getattr(obj,arm.name),f.name)
        if f.type==f.TYPE_BYTES: buf.extend(x)
        else:
            size=(md.bit_width+7)//8
            if not 0<=x<1<<md.bit_width: return 'overflow'
            assert md.bit_octet==len(buf)+1 and md.bit_msb==8
            buf.extend((x<<(size*8-md.bit_width)).to_bytes(size,'big'))
    if len(buf)>255: return 'overflow'
    if len(buf)!=obj.length: return 'conflict'
    return bytes([obj.identifier,len(buf)])+buf
wire=Counter()
for code in range(256):
    samples=([bytes([v]) for v in range(1,256)] if code==1 else
             [pack('>BH',1,v) for v in (1,255,256,65535)] if 2<=code<=5 else
             [pack('>H',v) for v in (0,1,255,256,65535)] if code==6 else
             [bytes([i<<4]) for i in range(16)] if code==7 else
             [b'',b'\xaa',bytes(range(255))])
    for v in samples:
        data=bytes([code,len(v)])+v
        arm,values=oracle(code,v)
        obj,end=decode(data+b'\xde\xad',len(data)+2)
        assert end==len(data) and obj.identifier==code and obj.length==len(v) and obj.WhichOneof('value')==arm
        child=getattr(obj,arm)
        assert tuple(getattr(child,f.name) for f in child.DESCRIPTOR.fields)==values
        assert encode(obj)==data
        wire['decode']+=1
        obj.length+=1
        assert encode(obj)=='conflict'
        wire['conflict']+=1
        # Build an Encode input from the independent tuple, never the Decode result.
        inp=q(identifier=code,length=len(v))
        payload=getattr(inp,arm)
        for f,x in zip(payload.DESCRIPTOR.fields,values): setattr(payload,f.name,x)
        assert encode(inp)==data
        wire['encode']+=1
        for limit in range(len(data)):
            expected=('missing-id' if limit==0 else 'missing-length' if limit==1 else 'parent')
            assert decode(data+b'\xff',limit)==(expected,0)
            wire['cuts']+=1
        if code in table:
            assert decode(bytes([code,len(v)-1])+v,len(data))==('child',0)
            wire['short-child']+=1
        else:
            inp.unknown.value=bytes(256)
            assert encode(inp)=='overflow'
            wire['overflow']+=1
print('VECTORS wire',dict(wire))
# Failure controls for migration. Bare declarations can lose their incoming edge.
for kind,prop in [('length_derivation','length_derivation_rule_id'),('count','count_rule_id')]:
    index=joins(kind)
    for key,item in index.items():
        assert ref[key].HasField(prop)
        copy=dict(index)
        del copy[key]
        assert key not in copy and getattr(ref[key],prop)==item.id
        try: unique(list(index.items())+[(key,item)])
        except ValueError: pass
        else: raise AssertionError()
        counts['lost-or-duplicate']+=2
assert counts['lost-or-duplicate']==220
print('CHECK migration',counts['lost-or-duplicate'])
