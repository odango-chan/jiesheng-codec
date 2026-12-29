"""Independent projections of direct R links and V target joins. No codec imports."""
import sys,importlib,json
from pathlib import Path
from collections import Counter
from google.protobuf import descriptor_pb2 as dp
from compare import files,observe
base=Path(sys.argv[1]).resolve()
sys.path.insert(0,str(base/'V/gen'))
from nascodec.v1 import nas_options_pb2 as n
import nas_compact_pb2 as c, nas_scalar_pb2, nas_rules_pb2
def read(k):
    ds=dp.FileDescriptorSet.FromString((base/k/'gen/all.pb').read_bytes())
    file=next(p for p in ds.file if p.name=='nas_rules.proto')
    data=json.loads((base/k/'gen/norm.json').read_text())
    return file,{a:n.NasFieldMetadata.FromString(bytes.fromhex(x)) for a,x in data.items()}
r,ref=read('R')
v,got=read('V')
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
