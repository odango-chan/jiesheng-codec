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
import itertools,csv
from hashlib import sha256
target=base/variant/'gen'
s=dp.FileDescriptorSet.FromString((target/'relax.pb').read_bytes())
edits=0
for fd in s.file:
    for m in fd.message_type:
        if m.name!='SorCmciRule': continue
        for f in m.field:
            if f.name!='snssai_sst': continue
            opt=f.options.Extensions[n.nas]
            assert not opt.HasField('bit_octet') and not opt.HasField('bit_width')
            opt.bit_octet,opt.bit_msb,opt.bit_width=5,8,8
            edits+=1
assert edits==1
(target/'sst.pb').write_bytes(s.SerializeToString(deterministic=True))
units={'NoIdentity','MatchAllComponent','EpcoSupportIndicator'}
def clause(owner,op):
    key=(op.field.message or owner)+'.'+op.field.field
    assert op.kind==n.NAS_CONDITION_OPERAND_KIND_FIELD_VALUE
    sel=field(key)
    vals=set(op.integer_values)|{sel.enum_type.values_by_name[v].number for v in op.enum_values}
    assert vals and op.operator in (n.NAS_CONDITION_OPERATOR_EQUALS,n.NAS_CONDITION_OPERATOR_IN,n.NAS_CONDITION_OPERATOR_NOT_IN)
    assert op.operator!=n.NAS_CONDITION_OPERATOR_EQUALS or len(vals)==1
    return key,vals,op.operator==n.NAS_CONDITION_OPERATOR_NOT_IN
tables={}
records=[]
counts=Counter()
# Reversible grouping of the raw source triple (including field presence).
keys=['discriminator_source_kind','discriminator_source_field','discriminator_source_message']
def source(u):
    return {k:getattr(u,k) for k in keys if k==keys[0] or u.HasField(k)}
def sig(u):
    return u.SerializeToString(deterministic=True)
for name,cls in sorted(classes.items()):
    for g in cls.DESCRIPTOR.oneofs:
        if len(g.fields)<2: continue
        assert cls().WhichOneof(g.name) is None
        which=cls.DESCRIPTOR.name+'.'+g.name
        common=source(ref[g.fields[0].full_name])
        counts['attributes']+=len(common)*len(g.fields)
        counts['grouped']+=len(common)
        counts['already_G_SELECT' if g.GetOptions().HasExtension(c.SELECT) else 'other_groups']+=1
        terms={};dims={};default=None; tags=[];detail=[]
        for a in g.fields:
            k=a.full_name
            u=ref[k]
            copy=n.NasFieldMetadata.FromString(sig(got[k]))
            assert source(u)==common
            for key in keys: copy.ClearField(key)
            for key,val in common.items(): setattr(copy,key,val)
            assert sig(copy)==sig(u)
            typ=a.message_type.name if a.message_type else a.type
            unit=typ in units
            obj=cls()
            if a.message_type: getattr(obj,a.name).SetInParent()
            else: setattr(obj,a.name,a.default_value)
            buf=obj.SerializeToString(deterministic=True)
            assert buf and cls.FromString(buf).WhichOneof(g.name)==a.name
            if unit:
                assert not a.message_type.fields
                assert buf[-1]==0
            obj.ClearField(a.name)
            assert obj.WhichOneof(g.name) is None
            if tags:
                assert cls.FromString(prev+buf).WhichOneof(g.name)==a.name
            prev=buf
            tags.append(a.number)
            counts['pb']+=1
            counts['unit']+=int(unit)
            direct=u.HasField('discriminator')
            cond=k in rg
            counts['both' if direct and cond else 'direct' if direct else 'condition' if cond else 'other']+=1
            sel=(u.discriminator_source_message or name)+'.'+u.discriminator_source_field if u.discriminator_source_field else '$octet'
            dims[sel]=ref[sel].bit_width if sel!='$octet' else 8
            expr=[]
            if cond:
                b=rg[k]
                if u.condition_rule_id=='R-QFD-EPS-BEARER-IDENTITY-MO':
                    assert direct
                else:
                    e=b.expression
                    assert b.scope==n.NAS_CONDITION_SCOPE_BOTH and b.presence_relation==n.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL,k
                    parts=[e] if e.WhichOneof('node')=='operand' else e.all_of.operands
                    assert parts,k
                    for part in parts:
                        test=clause(name,part.operand)
                        dims[test[0]]=ref[test[0]].bit_width
                        expr.append(test)
            if direct:
                d=(sel,{u.discriminator},False)
                if expr: assert expr==[d],(k,expr,d)
                expr=[d]
            if not expr:
                assert default==None and a.name.startswith('unknown')
                default=a.number
            else: terms[a.number]=expr
            detail.append((a,typ,unit,sel,u,expr))
        assert all(0<x<=16 for x in dims.values()),(which,dims)
        # Compile independent per-member Cartesian products into a partial table.
        # Keep NOT_IN explicit. A residual member is only a structural candidate.
        compiled={}
        for tag,tests in terms.items():
            domains={k:set(range(1<<v)) for k,v in dims.items()}
            for key,vals,inv in tests:
                assert vals<=set(range(1<<dims[key]))
                if inv: domains[key]-=vals
                else: domains[key]&=vals
            for row in itertools.product(*domains.values()):
                assert row not in compiled
                compiled[row]=tag
        tables[which]=(dims,compiled,default)
        freq=Counter()
        for xs in itertools.product(*(range(1<<x) for x in dims.values())):
            env=dict(zip(dims,xs))
            selected=[tag for tag,tests in terms.items() if all((env[key] in vals)!=rev for key,vals,rev in tests)]
            assert len(selected)<=1,(which,env,selected)
            winner=selected[0] if selected else default
            freq[winner]+=1
            counts['points']+=1
            counts['miss' if winner==None else 'fallback' if not selected else 'hit']+=1
            counts['encode_pairs']+=len(tags)+1
            # Enumerate supplied oneof alternatives including unset. Structural test only.
            lookup=compiled.get(xs,default)
            assert lookup==winner
            for tag in [None,*tags]:
                passes=tag is not None and lookup==tag
                expected=(tag in selected) if selected else (tag is not None and tag==default)
                assert passes==expected
        assert all(freq[t]>0 for t in tags),(which,freq)
        counts['groups']+=1
        print('GROUP',which,'+'.join(i.split('.')[-1]+'='+str(w) for i,w in dims.items()),len(tags),sum(freq.values()),freq[None],freq[default] if default else 0)
        for a,typ,unit,sel,u,expr in detail:
            rule='&'.join(x.split('.')[-1]+('!' if inv else '=')+'|'.join(map(str,sorted(v))) for x,v,inv in expr) or 'otherwise'
            records.append([which,a.number,a.name,a.message_type.name if a.message_type else dp.FieldDescriptorProto.Type.Name(a.type),int(unit),sel.removeprefix('ca.protocol.nas.v1.'),u.condition_rule_id,str(u.discriminator) if u.HasField('discriminator') else '',rule,freq[a.number],freq[None]])
assert len(records)==154 and counts['groups']==35 and counts['unit']==4
p=target/'choices.csv'
with p.open('w',newline='') as f:
    w=csv.writer(f,lineterminator='\n')
    w.writerow('choice tag member type empty selector condition discriminator predicate hits group_misses'.split())
    w.writerows(records)
print('CHOICES',counts,sha256(p.read_bytes()).hexdigest())
for r in records: print('MEMBER',','.join(map(str,r)))
