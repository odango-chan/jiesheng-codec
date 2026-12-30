"""Run with /usr/bin/python3 experiments/poc/nas-defaults/compare.py from the checkout.
A failed assertion is a descriptor, API or fixture difference, not a NAS codec verdict.
"""
import csv
import importlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import google.protobuf
from google.protobuf import descriptor_pb2 as dp

HERE = Path(__file__).resolve().parent
with (HERE / 'fields.csv').open() as f:
    fields = list(csv.DictReader(f))
lookup = {(r['owner'], r['field']): r for r in fields}
files = sorted(set(r['source'] for r in fields))
assert len(lookup) == len(fields) == 1930

def prepare(root):
    shutil.copy(HERE / 'nas_compact.proto', root)
    matches = set()
    for source in files:
        p = root / source
        def block(m):
            owner, body = m[1], m[2]
            def replace(x):
                field = x[2]
                r = lookup[owner, field]
                assert r['source'] == source and r['tag'] == x[3]
                matches.add((owner, field))
                return x[1] + r['decl']
            fixed = re.sub(r'^([ \t]+)(?:(?:optional|repeated) )?[\w.]+ (\w+) = (\d+) \[\(nascodec\.v1\.nas\) = \{(?:[^"]|"(?:\\.|[^"\\])*")*?\}\];', replace, body, flags=re.M)
            family = next((r['header'] for r in fields if r['owner']==owner and r['header']), '')
            link = '\n  option (NAS.PREFIX) = '+family+';' if family else ''
            return 'message '+owner+' {'+link+fixed+'}'
        s = re.sub(r'^message (\w+) \{([\s\S]*?)^\}', block, p.read_text(), flags=re.M)
        ref = 'import "nascodec/v1/nas_options.proto";'
        assert ref in s
        p.write_text(s.replace(ref, ref+'\nimport "nas_compact.proto";', 1))
    assert len(matches) == 1930, len(matches)

def generate(root, out, candidate):
    out.mkdir()
    if candidate:
        prepare(root)
    inputs = sorted(p.name for p in root.glob('nas_*.proto'))
    subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),
        '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',
        'nascodec/v1/nas_options.proto',*inputs], cwd=root, check=True)

FIELD_MAP={"iei":"iei","value_min_octets":"min_octets","value_max_octets":"max_octets","bit_octet":"at","bit_msb":"msb","bit_width":"bits","value_min":"lo","value_max":"hi","element_layout_rule_id":"layout","count_rule_id":"count","count_source_field":"counted_by","length_derivation_rule_id":"length","length_width_rule_id":"width","placement_rule_id":"tail","delegation_rule_id":"delegate","consistency_rule_id":"check","discriminator_source_field":"selector","discriminator":"code","discriminator_kind":"code_kind"}
def observations(candidate, files, adapter=None):
    from nascodec.v1 import nas_options_pb2 as n
    import nas_rules_pb2
    rules = nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules
    targets, alias = {}, {}
    for r in rules:
        for b in r.condition.bindings:
            key=(b.field.message,b.field.field)
            assert key not in targets
            targets[key]=r.id
        if r.HasField('alternate_iei'):
            a=r.alternate_iei
            key=(a.message_type_code,a.message_name,a.primary_iei,a.iei_width_bits)
            assert key not in alias
            alias[key]=(a.alternate_iei,r.id)
    assert (len(rules),len(targets),len(alias))==(getattr(adapter,'rule_total',833),489,8)
    projection, sites = {}, {}
    if candidate:
        import nas_compact_pb2 as c
    for source in files:
        m = importlib.import_module(source[:-6]+'_pb2')
        for name,desc in m.DESCRIPTOR.message_types_by_name.items():
            opt = desc.GetOptions()
            msg = opt.Extensions[n.nas_message] if opt.HasExtension(n.nas_message) else None
            groups=set()
            ordinal=0
            if candidate:
                family=c.Prefix.Name(opt.Extensions[c.PREFIX]) if opt.HasExtension(c.PREFIX) else ''
                assert bool(family)==(msg is not None)
            for i,f in enumerate(desc.fields,1):
                opts=f.GetOptions()
                key=desc.full_name+'.'+f.name
                g=f.containing_oneof
                if g is None or g.name not in groups: ordinal+=1
                if g is not None: groups.add(g.name)
                direct=msg is not None and f.message_type is not None and f.message_type.GetOptions().HasExtension(n.nas_ie)
                if direct:
                    ie=f.message_type.GetOptions().Extensions[n.nas_ie]
                out=n.NasFieldMetadata()
                if not candidate:
                    out.CopyFrom(opts.Extensions[n.nas])
                    for prop in ['spec_clause','spec_table','spec_delegation','notes','condition_spec_ref']:
                        out.ClearField(prop)
                    for a in out.alternate_iei: a.ClearField('spec_ref')
                else:
                    if adapter:
                        mode,u=adapter(opts,c,f) if getattr(adapter,'field_aware',False) else adapter(opts,c)
                    else:
                        found=[(d.name,v) for d,v in opts.ListFields() if d.is_extension]
                        assert len(found)<=1
                        mode,s=found[0] if found else ('',c.Slot())
                        u={d.name:v for d,v in s.ListFields()}
                    prefix_size={'MM':4,'SM':4,'PROTECTED':5}.get(family,0)
                    if i<=prefix_size:
                        assert mode in ('','F') and f.number==i
                        signature={'MM':['extended_protocol_discriminator','security_header_type','spare_half_octet','message_type'],'SM':['extended_protocol_discriminator','pdu_session_identity','procedure_transaction_identity','message_type'],'PROTECTED':['extended_protocol_discriminator','security_header_type','spare_half_octet','message_authentication_code','sequence_number']}
                        assert f.name==signature[family][i-1]
                        mode='M'
                        width=4 if family=='PROTECTED' and i==4 else 1
                        u.update(form=c.Slot.V, min_octets=width, max_octets=width,role=c.Slot.HEADER,source=c.Slot.WIRE)
                        if family!='SM' and i in (2,3):
                            u.update(at=2, msb=4 if i==2 else 8, bits=4)
                            if i==3: u.update(role=c.Slot.SPARE)
                    if direct:
                        assert ie.HasField('value_min_octets') and ie.HasField('value_max_octets')
                        u.setdefault('min_octets',ie.value_min_octets)
                        u.setdefault('max_octets',ie.value_max_octets)
                    for dest,src in FIELD_MAP.items():
                        if src in u: setattr(out,dest,u[src])
                    out.encoding_order=u.get('order',ordinal)
                    if mode in ('M','C','O'):
                        out.presence={'M':n.NAS_IE_PRESENCE_MANDATORY,'C':n.NAS_IE_PRESENCE_CONDITIONAL,'O':n.NAS_IE_PRESENCE_OPTIONAL}[mode]
                    if (desc.full_name,f.name) in targets: out.condition_rule_id=targets[desc.full_name,f.name]
                    if 'length' in u or 'count' in u: out.value_source='derived'
                    elif 'bits' in u and 'form' not in u: out.value_source='wire'
                    if 'source' in u:
                        if u['source']==c.Slot.ABSENT: out.ClearField('value_source')
                        else: out.value_source=c.Slot.Source.Name(u['source']).lower()
                    if 'selector' in u and 'origin' not in u:
                        out.discriminator_source_kind=n.NAS_DISCRIMINATOR_SOURCE_KIND_SIBLING_FIELD
                        out.discriminator_source_message=desc.full_name
                    if 'origin' in u: out.discriminator_source_kind=u['origin']
                    if 'ancestor' in u: out.discriminator_source_message=u['ancestor']
                    if 'tail' in u: out.variable_position=True
                    if f.label==f.LABEL_REPEATED: out.repetition=n.NAS_IE_REPETITION_REPEATED_OPTIONAL
                    if 'form' in u:
                        form=c.Slot.Form.Name(u['form'])
                        cat=6 if form.endswith('_E') else 4 if form.endswith('LV') else 1 if form=='TV4' or (form=='V' and u.get('bits')==4) else 3
                        out.format=getattr(n,'NAS_IE_FORMAT_'+('TV' if form=='TV4' else form))
                        out.category=getattr(n,'NAS_IE_CATEGORY_TYPE_'+str(cat))
                        out.repetition=n.NAS_IE_REPETITION_NOT_REPEATED
                        role={c.Slot.HEADER:'HEADER',c.Slot.SPARE:'SPARE_HALF_OCTET'}.get(u.get('role'),'MANDATORY_IE' if mode=='M' else 'OPTIONAL_IE')
                        out.wire_role=getattr(n,'NAS_WIRE_ROLE_'+role)
                        if cat==1: out.value_bits=4
                        if cat==4: out.length_indicator=n.NAS_LENGTH_INDICATOR_ONE_OCTET
                        if cat==6: out.length_indicator=n.NAS_LENGTH_INDICATOR_TWO_OCTETS
                        if 'iei' in u:
                            out.iei_width_bits=4 if form=='TV4' else 8
                            a=alias.get((msg.message_type_code,msg.name,out.iei,out.iei_width_bits))
                            if a: out.alternate_iei.add(iei=a[0],iei_width_bits=out.iei_width_bits,condition_rule_id=a[1])
                    if 'multiplicity' in u:
                        out.repetition={c.Slot.UNSET:0,c.Slot.REQUIRED_LIST:n.NAS_IE_REPETITION_REPEATED_REQUIRED,c.Slot.OPTIONAL_LIST:n.NAS_IE_REPETITION_REPEATED_OPTIONAL}[u['multiplicity']]
                    if 'decode_only' in u: out.decoder_only=u['decode_only']
                    if 'value_bits' in u: out.value_bits=u['value_bits']
                projection[key]=out.SerializeToString(deterministic=True).hex()
                if direct:
                    sites[key]=[n.NasIeFormat.Name(out.format),out.iei_width_bits,out.iei,out.length_indicator,out.value_min_octets,out.value_max_octets,out.bit_octet,out.bit_msb,out.bit_width,out.condition_rule_id]
    print('PROJECT',candidate,len(projection),len(sites),len(targets),len(alias))
    assert len(sites)==427 and len(projection)==1930
    return projection,sites

def inspect(out, candidate, adapter=None):
    sys.path.insert(0,str(out))
    api, classes, seen, bytes_cases = [], [], 0, 0
    if candidate:
        compact = importlib.import_module('nas_compact_pb2')
    for source in files:
        mod = importlib.import_module(source[:-6]+'_pb2')
        for name, desc in mod.DESCRIPTOR.message_types_by_name.items():
            cls = getattr(mod, name)
            assert cls.DESCRIPTOR.full_name == 'ca.protocol.nas.v1.'+name
            assert cls().SerializeToString() == b''
            classes.append((cls.__module__, cls.__qualname__, desc.full_name))
            if candidate:
                opt = desc.GetOptions()
                family = compact.Prefix.Name(opt.Extensions[compact.PREFIX]) if opt.HasExtension(compact.PREFIX) else ''
                assert family == next((r['header'] for r in fields if r['owner']==name and r['header']), '')
            for f in desc.fields:
                row = lookup[name,f.name]
                assert f.number == int(row['tag'])
                if candidate and not adapter:
                    exts = [d.name for d,v in f.GetOptions().ListFields() if d.is_extension]
                    assert exts == re.findall(r'\(NAS\.([MCOF])\)', row['decl']), (name, f.name, exts)
                obj = cls()
                val = getattr(obj, f.name)
                try:
                    has = obj.HasField(f.name)
                except ValueError:
                    has = 'implicit-or-list'
                rep = f.label == f.LABEL_REPEATED
                if f.message_type is not None:
                    if rep: val.add().SetInParent()
                    else: val.SetInParent()
                else:
                    sample = {f.TYPE_BOOL: True, f.TYPE_STRING:'x', f.TYPE_BYTES:b'\x01'}.get(f.type,1)
                    if f.enum_type is not None: sample = f.enum_type.values[-1].number
                    if rep: val.append(sample)
                    else: setattr(obj, f.name, sample)
                payload = obj.SerializeToString(deterministic=True)
                assert cls.FromString(payload) == obj
                bytes_cases += 1
                group = f.containing_oneof
                arm = obj.WhichOneof(group.name) if group else None
                if group: assert arm == f.name
                obj.ClearField(f.name)
                assert obj == cls()
                api.append([name,f.name,f.number,f.type,f.label,f.json_name,has,arm,payload.hex()])
                seen += 1
    assert (len(classes),seen)==(461,1930)
    raw = dp.FileDescriptorSet.FromString((out/'all.pb').read_bytes())
    shape = {}
    for fd in raw.file:
        if fd.name not in files: continue
        for msg in fd.message_type:
            for field in msg.field:
                field.ClearField('options')
            msg.ClearField('options')
            shape[msg.name] = msg.SerializeToString(deterministic=True).hex()
    assert len(shape)==461
    (out/'result.json').write_text(json.dumps([classes,api,shape,*observations(candidate,files,adapter)]))
    print('PYTHON',candidate,sys.version.split()[0],google.protobuf.__version__,len(classes),seen,bytes_cases,flush=True)

def envelope(site, size, avail, encode):
    """Boundary-only slice. For shared nibbles test a single carrier in isolation."""
    fmt,tagbits,tag,li,lo,hi,octet,msb,bits,condition = site
    events=[]
    def add(k,n=0,err=''):
        events.append((k,n,err))
    if encode:
        if li and size >= 1 << (li*8):
            add('measure',0,'overflow')
            return events
        if size<lo or size>hi:
            add('range',0,'range')
            return events
        add('range')
    if tagbits==8: add('T',1)
    if li: add('L',li)
    if not encode:
        if size<lo or size>hi:
            add('range',0,'range')
            return events
        add('range')
        if size>avail:
            add('end',0,'truncated')
            return events
    add('carrier' if tagbits==4 or bits==4 else 'V',size)
    return events

def observe(events, work, octets, reverse=False):
    w=x=0
    for k,count,fault in events:
        if reverse and w>=work: return k,'work',w,x,0,False
        if x+count>octets: return k,'octets',w,x,0,False
        if w>=work: return k,'work',w,x,0,False
        w+=1
        x+=count
        if fault: return k,fault,w,x,0,False
    return 'done','ok',w,x,x,True

def boundaries(old,new):
    from collections import Counter
    counts=Counter()
    for key,s in old.items():
        fmt,tagbits,tag,li,lo,hi,*_=s
        cap=(1<<(li*8))-1 if li else hi
        values={0,lo-1,lo,lo+1,hi-1,hi,hi+1,cap,cap+1}
        for n in sorted(values):
            if n<0: continue
            for encode in (False,True):
                if not encode and (n>cap or (not li and n!=hi)): continue
                for avail in ([n,n-1] if not encode and n>0 else [n]):
                    a,b=[envelope(t,n,avail,encode) for t in (s,new[key])]
                    assert a==b
                    counts['E' if encode else 'D']+=1
                    for suffix in ([[],[('sibling',1,'')],[('parent',0,'fault')]] if not a[-1][2] else [[]]):
                        m=a+suffix
                        spent=0
                        limits={0}
                        for _,cost,_ in m:
                            spent+=cost
                            limits.update([max(0,spent-1),spent])
                        for w in range(len(m)+1):
                            for x in limits:
                                u=observe(m,w,x)
                                assert u==observe(b+suffix,w,x)
                                counts['grid']+=1
                                counts[u[1]]+=1
                                counts['priority']+=int(u!=observe(m,w,x,True))
    assert counts['priority'] and counts['overflow'] and counts['truncated']
    print('BOUNDARIES', len(old), dict(counts))

def host_negative(root):
    path=root/'negative.proto'
    path.write_text('syntax="proto3"; message Bit4 { uint32 value=1; } '
                    'message Plain { uint32 spare=3; } message Wrapped { Bit4 spare=3; }')
    subprocess.run(['protoc','-I.', '--python_out=.',path.name],cwd=root,check=True)
    sys.path.insert(0,str(root))
    from negative_pb2 import Plain, Wrapped
    a=Plain(spare=1)
    b=Wrapped()
    b.spare.value=1
    assert a.SerializeToString()!=b.SerializeToString()
    print('WRAPPER', a.SerializeToString().hex(),b.SerializeToString().hex())

if __name__ == '__main__':
    if len(sys.argv)>1:
        inspect(Path(sys.argv[1]),sys.argv[2]=='1')
    else:
        with tempfile.TemporaryDirectory() as tmp:
            tmp=Path(tmp)
            results=[]
            for i in range(2):
                root=tmp/str(i)
                shutil.copytree('examples/NAS',root)
                out=root/'gen'
                generate(root/'schema',out,i)
                subprocess.run([sys.executable,__file__,str(out),str(i)],check=True)
                results.append(json.loads((out/'result.json').read_text()))
            for k, label in enumerate(['classes','api','shapes','metadata','sites']):
                if results[0][k]!=results[1][k] and k>=3:
                    diffs=[(s,v,results[1][k][s]) for s,v in results[0][k].items() if v!=results[1][k][s]]
                    print('DIFFERENCES',len(diffs),diffs[:3])
                assert results[0][k]==results[1][k],label
            boundaries(results[0][-1],results[1][-1])
            host_negative(tmp)
            print('PASS 461 generated classes, 1930 field probes, option-stripped message shapes, PB payloads, field options and IE sites')
