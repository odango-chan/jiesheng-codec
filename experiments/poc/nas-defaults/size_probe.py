"""Separate option fixture and registry-aware presence checks. No production module imports."""
from pathlib import Path
import csv,json,subprocess,sys
from itertools import product
from collections import Counter
from google.protobuf import descriptor_pb2 as dp
from scalars import infer
from compare import files

path=Path(sys.argv[1]).resolve()
probe=path/'units'
probe.mkdir()
(probe/'units.proto').write_text('''syntax="proto3";
package ca.protocol;
import "google/protobuf/descriptor.proto";
message Size {
  oneof unit {
    uint32 bits = 1;
    uint32 octets = 2;
    uint32 elements = 3;
  }
}
extend google.protobuf.FieldOptions { optional Size SIZE = 58103; }
''')
(probe/'sample.proto').write_text('''syntax="proto3";
package ca.protocol.examples;
import "units.proto";
message Sample {
  bytes token = 1 [(SIZE) = { octets: 4 }];
  repeated uint32 ids = 2 [(SIZE) = { elements: 4 }];
  bytes flags = 3 [(SIZE) = { bits: 9 }];
  bytes empty = 4 [(SIZE) = { octets: 0 }];
  uint32 integer = 5 [(SIZE) = { bits: 3 }];
  repeated uint32 bad_list = 6 [(SIZE) = { octets: 4 }];
  bytes unspecified = 7 [(SIZE) = {}];
}
''')
subprocess.run(['protoc','-I.','-I/usr/include','--python_out=.','--pyi_out=.','units.proto','sample.proto'],cwd=probe,check=True)
sys.path.insert(0,str(probe))
from units_pb2 import SIZE
from sample_pb2 import Sample
accepted=[]
# A bytes field needs a separately declared abstract type. This small fixture supplies it.
abstract=['octets','elements','bits','octets',None,'elements','octets']
for field,expect in zip(Sample.DESCRIPTOR.fields,abstract):
    value=field.GetOptions().Extensions[SIZE]
    unit=value.WhichOneof('unit')
    if unit and unit==expect: accepted.append((field.name,unit,getattr(value,unit)))
assert accepted==[('token','octets',4),('ids','elements',4),('flags','bits',9),('empty','octets',0)]
x=Sample(token=b'abcd',ids=[300]*4,flags=b'\xff\x80')
assert len(x.token)==len(x.ids)==4 and len(x.flags)==2
assert Sample.FromString(x.SerializeToString())==x
assert len(Sample(token=b'ab').token)==2  # PB accepts it, SIZE needs a separate check
print('PROBE SIZE',accepted,'three application-level rejections')

def check(k):
    sys.path.insert(0,str(path/k/'gen'))
    import importlib, nas_rules_pb2
    from nascodec.v1 import nas_options_pb2 as n
    schema=dp.FileDescriptorSet.FromString((path/k/'gen/all.pb').read_bytes())
    modules={file:importlib.import_module(file[:-6]+'_pb2') for file in files}
    roles=json.loads((path/k/'gen/norm.json').read_text())
    table={ (r['owner'],r['field']):r for r in csv.DictReader((path/'P/decl.csv').open()) }
    counts=Counter()
    candidates=set()
    for file in schema.file:
        if file.name not in files: continue
        for owner in file.message_type:
            full=file.package+'.'+owner.name
            cls=getattr(modules[file.name],owner.name)
            for field in owner.field:
                row=table[owner.name,field.name]
                key=full+'.'+field.name
                meta=n.NasFieldMetadata.FromString(bytes.fromhex(roles[key]))
                if field.proto3_optional:
                    counts['native']+=1
                    counts['optional-not-O']+=int(meta.presence!=n.NAS_IE_PRESENCE_OPTIONAL)
                if meta.condition_rule_id:
                    counts['bound']+=1
                    counts['bound-not-C']+=int(meta.presence!=n.NAS_IE_PRESENCE_CONDITIONAL)
                if not row['decl'].endswith(' = {}];'): continue
                assert field.proto3_optional
                candidates.add((full,field.name))
                if '(NAS.O)' in row['decl']:
                    assert meta.presence==n.NAS_IE_PRESENCE_OPTIONAL and not meta.condition_rule_id
                    for val in (None,False,True):
                        obj=cls()
                        if val!=None: setattr(obj,field.name,val)
                        parsed=cls.FromString(obj.SerializeToString())
                        assert parsed.HasField(field.name)==(val!=None)
                        assert getattr(parsed,field.name)==bool(val)
                        counts['O-states']+=1
                else:
                    assert meta.presence==n.NAS_IE_PRESENCE_CONDITIONAL and meta.condition_rule_id
                    for present in (False,True):
                        obj=cls()
                        if present: getattr(obj,field.name).SetInParent()
                        assert cls.FromString(obj.SerializeToString()).HasField(field.name)==present
                        counts['C-states']+=1
    # Compare the compiled registry payloads, including nested condition expressions.
    reference=None
    for variant in 'RPUS':
        ds=dp.FileDescriptorSet.FromString((path/variant/'gen/all.pb').read_bytes())
        fd=next(f for f in ds.file if f.name=='nas_rules.proto')
        blob=fd.SerializeToString(deterministic=True)
        if reference is None: reference=blob
        assert reference==blob
    print('PROBE invariant rule file descriptor',len(reference))
    rules=nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules
    for rule in rules:
        for binding in rule.condition.bindings:
            key=(binding.field.message,binding.field.field)
            if key not in candidates: continue
            assert binding.presence_relation==n.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
            assert binding.scope==n.NAS_CONDITION_SCOPE_BOTH
            for enc,guard,present in product((False,True),repeat=3):
                permitted=guard==present
                meta=n.NasFieldMetadata.FromString(bytes.fromhex(roles['.'.join(key)]))
                assert meta.condition_rule_id==rule.id
                predicted=(not guard or present) and (not present or guard)
                assert predicted==permitted
                counts['truth']+=1
                counts['as-optional-diff']+=int(not permitted)
            for links in ([],[(True,True,True)]*2,[(True,True,False)],[(False,True,True)]):
                try: infer('message',False,links)
                except ValueError: counts['lost-proof']+=1
                else: raise AssertionError(key)
    assert len(candidates)==118 and counts['O-states']==324 and counts['C-states']==20
    assert counts['truth']==80 and counts['lost-proof']==40
    print('PROBE roles',k,dict(counts))
check('U')

def sweep():
    from nascodec.v1 import nas_options_pb2 as n
    import importlib
    fieldtypes={}
    for src in files:
        for d in importlib.import_module(src[:-6]+'_pb2').DESCRIPTOR.message_types_by_name.values():
            for f in d.fields: fieldtypes[d.full_name,f.name]=f
    def compiled(k):
        ds=dp.FileDescriptorSet.FromString((path/k/'gen/all.pb').read_bytes())
        rules=next(f for f in ds.file if f.name=='nas_rules.proto').options.Extensions[n.nas_file].rules
        meta=json.loads((path/k/'gen/norm.json').read_text())
        table={(b.field.message,b.field.field,r.id):b for r in rules for b in r.condition.bindings}
        assert len(table)==489
        def get(owner,field):
            opt=n.NasFieldMetadata.FromString(bytes.fromhex(meta[owner+'.'+field]))
            assert opt.presence==n.NAS_IE_PRESENCE_CONDITIONAL
            return table[owner,field,opt.condition_rule_id],meta
        return get
    readers=[compiled(k) for k in 'RPUS']
    def build(expr,owner,meta,dimensions):
        if expr.HasField('operand'):
            op=expr.operand
            name=(op.field.message or owner,op.field.field)
            kind=op.DESCRIPTOR.fields_by_name['operator'].enum_type.values_by_number[op.operator].name.split('_OPERATOR_')[-1]
            if kind=='PRESENT':
                dimensions[name]=2
                return lambda env:bool(env[name])
            spec=n.NasFieldMetadata.FromString(bytes.fromhex(meta['.'.join(name)]))
            assert 1<=spec.bit_width<=4
            dimensions[name]=1<<spec.bit_width
            values=set(op.integer_values)
            for value in op.enum_values:
                values.add(fieldtypes[name].enum_type.values_by_name[value].number)
            assert values and kind in ('IN','EQUALS','NOT_EQUALS')
            return lambda env:(env[name] in values)!=(kind=='NOT_EQUALS')
        assert expr.HasField('all_of') or expr.HasField('any_of')
        joint=expr.HasField('all_of')
        sub=expr.all_of if joint else expr.any_of
        children=[build(x,owner,meta,dimensions) for x in sub.operands]
        assert children
        return lambda env:(all if joint else any)(x(env) for x in children)
    totals=Counter()
    for row in csv.DictReader((path/'P/decl.csv').open()):
        if not row['decl'].endswith(' [(NAS.C) = {}];'): continue
        owner='ca.protocol.nas.v1.'+row['owner']
        guards=[]
        for reader in readers:
            binding,meta=reader(owner,row['field'])
            assert binding.scope==n.NAS_CONDITION_SCOPE_BOTH
            assert binding.presence_relation==n.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
            dims={}
            fn=build(binding.expression,owner,meta,dims)
            if guards: assert dims==domain
            domain=dims
            guards.append(fn)
        counts=Counter()
        for vector in product(*(range(dim) for dim in domain.values())):
            env=dict(zip(domain,vector))
            values=[fn(env) for fn in guards]
            assert len(set(values))==1
            counts['inputs']+=1
            counts['true']+=int(values[0])
            for direction,present in product(('E','D'),(False,True)):
                allowed=[v==present for v in values]
                assert len(set(allowed))==1
                counts['cells']+=1
                counts['if-dropped']+=int(not allowed[0])
        print('GUARD',row['owner'],row['field'],dict(counts))
        totals.update(counts)
    print('PROBE guards',dict(totals))
    assert totals['inputs']==908 and totals['cells']==3632
sweep()
