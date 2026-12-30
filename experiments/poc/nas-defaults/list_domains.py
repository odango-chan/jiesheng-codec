"""Finite contract tests, not a replacement NAS implementation.
The CSV is a clause-review input, not inferred from Go acceptance.
"""
import sys,json,csv,re
from pathlib import Path
from collections import Counter
from google.protobuf import descriptor_pb2 as dp
out=Path(sys.argv[1]).resolve()/'G/gen'
sys.path.insert(0,str(out))
from nascodec.v1 import nas_options_pb2 as n
import nas_compact_pb2,nas_links_pb2,nas_scalar_pb2,nas_rules_pb2
from compare import files
ds=dp.FileDescriptorSet.FromString((out/'go.pb').read_bytes())
with Path(__file__).with_name('repeated-v8.csv').open() as fp:
    rows=list(csv.DictReader(fp))
lookup={(r['owner'],r['field']):r for r in rows}
assert len(lookup)==len(rows)==94
rc=Counter()
rules=nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules
edges={}
steps={}
def descend(owner,steps_in):
    for st in steps_in:
        if st.kind==n.NAS_LAYOUT_STEP_KIND_REPEATED_ELEMENT:
            key=owner,st.field
            assert key not in steps
            steps[key]=n.NasLayoutTermination.Name(st.termination).removeprefix('NAS_LAYOUT_TERMINATION_')
        descend(owner,st.steps)
for rule in rules:
    if rule.HasField('element_layout'):
        descend(rule.element_layout.element_message.split('.')[-1],rule.element_layout.steps)
    if rule.HasField('count'):
        for part in [rule.count,*rule.count.cases]:
            if part.list_field.field:
                edges[part.list_field.message.split('.')[-1],part.list_field.field]=rule.id
assert len(edges)==29 and len(set(edges.values()))==28
for fd in ds.file:
    if fd.name not in files: continue
    for owner in fd.message_type:
        for f in owner.field:
            if f.label!=f.LABEL_REPEATED: continue
            key=owner.name,f.name
            row=lookup.pop(key)
            opt=f.options.Extensions[n.nas]
            assert row['tag']==str(f.number) and row['element']==f.type_name.split('.')[-1]
            assert row['v8_repetition']==n.NasIeRepetition.Name(opt.repetition).split('_')[-1]
            assert row['layout']==opt.element_layout_rule_id
            assert row['local_alias']==opt.count_source_field
            assert row['condition']==opt.condition_rule_id
            assert row['count_rule']==edges.get(key,'')
            way=steps.get(key,'EVIDENCE' if opt.decoder_only else 'DIRECT_COUNT' if opt.count_source_field else 'DIRECT_END')
            assert way==row['framing'],(key,way)
            rc[way]+=1
assert not lookup and len(steps)==80
print('LIST-CROSSCHECK',rc)
print('LIST-CLASSES',Counter((r['v8_repetition'],r['class']) for r in rows))
# Compile reviewed intervals to decision predicates. Test only local count
# after an independently verified frame. Do not decide deferred cases.
def classify(row,active,k,rx):
    if row['class']=='E': return 'evidence' if rx else 'omit'
    if not active: return 'inactive' if k==0 else 'residue'
    if row['class'] in ('B','U'): return 'defer'
    if row['class']=='D' and k==0 and rx: return 'ignore-ie'
    lo,hi=row['active_items'].split('..')
    return 'allow' if k>=int(lo) and (hi=='*' or k<=int(hi)) else 'reject'
observed=Counter()
for r in rows:
    c=r['class']
    if c=='E':
        assert classify(r,True,1,False)=='omit' and classify(r,True,1,True)=='evidence'
        continue
    for rx in (False,True):
        assert classify(r,False,0,rx)=='inactive'
        assert classify(r,False,1,rx)=='residue'
        for k in range(302):
            verdict=classify(r,True,k,rx)
            observed[verdict]+=1
            if c in ('B','U'): assert verdict=='defer'
            elif k==0:
                assert verdict==('allow' if c=='Z' else 'ignore-ie' if c=='D' and rx else 'reject')
            else:
                end=r['active_items'].partition('..')[2]
                assert (verdict=='allow')==(end=='*' or k in range(1,int(end)+1))
assert observed['ignore-ie']==1
print('ACTIVE-GRID',sum(observed.values()),observed)

# TS 24.501 9.11.3.51 table 3. Parse the bounded rule body after its
# two-octet length. Empty carried list, zero-width criterion, ignored item
# and missing value are separate states. Test local structure only.
def criterion(body):
    if len(body)<2: return 'short'
    kind=body[1]
    if kind in (4,5,6,7,8,255): return 'unit'
    if kind not in (1,2,3): return 'skip-rule'
    if len(body)<3: return 'short'
    width={1:1+body[2],2:1,3:4}[kind]
    return 'value' if len(body)-2>=width else 'short'
states=Counter(criterion(bytes([1,i])) for i in range(256))
assert states==Counter(unit=6,short=3,**{'skip-rule':247})
for i,x in [(1,b'\x02\x01a'),(2,b'\x01'),(3,b'\x01\x02\x03\x04')]:
    base=bytes([1,i])
    assert criterion(base+x)=='value'
    assert all(criterion(base+x[:j])=='short' for j in range(len(x)))
def inner(data):
    values=[]
    if not data: return 'empty'
    while data:
        if len(data)<2: return 'truncated'
        nbytes=int.from_bytes(data[:2],'big')
        if len(data)<2+nbytes: return 'truncated'
        result=criterion(data[2:2+nbytes])
        if result=='short': return 'short'
        if result!='skip-rule': values.append(result)
        data=data[2+nbytes:]
    return values
assert inner(b'')=='empty'
assert inner(bytes.fromhex('00020109'))==[]
assert inner(bytes.fromhex('0002010900020104'))==['unit']
assert inner(bytes.fromhex('00030104aa0003010201'))==['unit','value']
assert inner(bytes.fromhex('0002010200020104'))=='short'
assert inner(bytes.fromhex('00030104'))=='truncated'
print('CMCI-LOCAL',states)
