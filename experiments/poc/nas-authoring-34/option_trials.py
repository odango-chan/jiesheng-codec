"""PR #68 only. Disposable Editions variants in the Actions output directory.

Never write to examples. No rule from this experiment is imported by Load.
Each worker sees only its own generated bindings and the independent controls.
"""
import csv
import json
from pathlib import Path
import re
import subprocess
import sys

from google.protobuf import descriptor_pb2 as pb
import protobuf_author as b
from protobuf_author import opt, root, report, kind, ies
from instance_trials import compile_source, exchange
from option_navigation import navigate

modes = ('control','keep','one','split','derived')
moved = ('one','split')
limits = {
    ('SnssaiLocationValidityNsAos','nr_cgis'):('size',1,300),
    ('MaxNumberOfSupportedPacketFilters','maximum_number_of_supported_packet_filters'):('range',17,1024)}
members = ('sst','sd','mapped_hplmn_sst','mapped_hplmn_sd')
# X.680 50, 51.2, 51.4, 51.5 and 51.8. A repeated set represents
# union. Component constraints are partial specifications (ellipsis).
common = """
message ValueRange {
  uint64 min = 1;
  uint64 max = 2;
}
message ElementSet {
  repeated uint64 single_value = 1;
  repeated ValueRange value_range = 2;
}
message WithComponents {
  repeated string present = 1;
  repeated string absent = 2;
}
"""
single = """
message SubtypeConstraint {
  ElementSet size = 1;
  repeated uint64 single_value = 2;
  repeated ValueRange value_range = 3;
}
extend google.protobuf.FieldOptions {
  SubtypeConstraint CONSTRAINT = 53301;
}
"""
separate = """
extend google.protobuf.FieldOptions {
  ElementSet SIZE = 53302;
  ElementSet ELEMENT_SET = 53303;
}
extend google.protobuf.MessageOptions {
  repeated WithComponents WITH_COMPONENTS = 53304;
}
"""
alternatives = ('{absent: "mapped_hplmn_sd"}',
                '{present: ["sd", "mapped_hplmn_sst", "mapped_hplmn_sd"]}')


def data(folder, name):
    with (folder/'review'/(name+'.csv')).open() as stream:
        return list(csv.DictReader(stream))


def dump(name, obj):
    (report/(name+'.json')).write_text(json.dumps(obj,sort_keys=True,indent=2))


def historical(base):
    return {(r['owner'],r['field']):('range',int(r['lower']),int(r['upper']))
            for r in data(base,'domain-scalars')}


def trial_limits(base):
    return {**historical(base),('NssrgValuesForSnssai','nssrg_values'):('size',None,16)}


def render(mode,axis,lo,hi):
    bounds=(f'min: {lo} ' if lo is not None else '')+f'max: {hi}'
    inner='value_range: {'+bounds+'}'
    if mode=='split':
        return ('(SIZE)' if axis=='size' else '(ELEMENT_SET)')+' = {'+inner+'}'
    if axis=='size':
        inner='size: {'+inner+'}'
    return '(CONSTRAINT) = {'+inner+'}'


def append_option(line, token):
    code, sep, rest=line.partition(';')
    assert sep and not code.endswith(' ')
    if code.endswith(']'):
        code=code[:-1]+', '+token+']'
    else:
        code+=' ['+token+']'
    return code+sep+rest


def build(dst, mode, include):
    fixed={r['ie'] for r in data(root,'boundary-ie') if r['bounds']=='exact'}
    assert len(fixed)==60
    rules=trial_limits(root)
    assert len(rules)==15
    if mode in moved:
        rules.update(limits)
    hits=set()
    for src in sorted((root/'source').glob('*.proto')):
        text=src.read_text()
        if src.name=='nas_options.proto':
            old='  uint32 value_min_octets = 5;\n  uint32 value_max_octets = 6;'
            assert text.count(old)==1
            meta='  reserved 5, 6;\n  ElementSet size = 7;'
            if mode!='split':
                meta+='\n  repeated WithComponents with_components = 8;'
            text=text.replace(old,meta)+common+(separate if mode=='split' else single)
        if src.name=='nas_ies.proto':
            lines=[]
            owner=''
            for line in text.splitlines(keepends=True):
                if line.startswith('message '):
                    owner=line.split()[1]
                if 'option (IE)' in line:
                    def replace(match):
                        lo,hi=map(int,match.groups())
                        if owner in fixed:
                            assert lo==hi
                            return ''
                        if owner=='Snssai':
                            suffix='' if mode=='derived' else ' size: {single_value: [1, 2, 4, 5, 8]}'
                            if mode!='split':
                                suffix+=''.join(' with_components: '+a for a in alternatives)
                            return suffix
                        if lo==hi:
                            return f' size: {{single_value: {lo}}}'
                        return f' size: {{value_range: {{min: {lo} max: {hi}}}}}'
                    line,n=re.subn(r' value_min_octets: (\d+) value_max_octets: (\d+)',replace,line)
                    assert n==1
                    if owner=='Snssai' and mode=='split':
                        line+=''.join('  option (WITH_COMPONENTS) = '+x+';\n' for x in alternatives)
                if mode in moved and re.match(r'  enum (Size|Range) ',line):
                    continue
                match=re.match(r'\s*(?:repeated )?[\w.]+ (\w+) = \d+',line)
                if match:
                    key=(owner,match[1])
                    if key in rules:
                        line=append_option(line,render(mode,*rules[key]))
                        hits.add(key)
                lines.append(line)
            text=''.join(lines)
        (dst/'source'/src.name).write_text(text)
    assert hits==set(rules)
    compile_source(dst,include)


def valid(cond):
    if not cond:
        raise ValueError('invalid constraint')


def normalize(x,cap):
    # Union interpreted as a set, including repeated or overlapping values.
    pairs=[(n,n) for n in x.single_value]
    for v in x.value_range:
        valid(v.HasField('min') or v.HasField('max'))
        pairs.append((v.min if v.HasField('min') else 0,v.max if v.HasField('max') else cap))
    valid(pairs)
    result=[]
    for a,z in sorted(pairs):
        valid(0<=a<=z<=cap)
        if result and result[-1][1]+1>=a:
            result[-1]=(result[-1][0],max(result[-1][1],z))
        else:
            result.append((a,z))
    return result


def reject(fn,*args):
    try:
        fn(*args)
    except ValueError:
        return
    raise AssertionError(args)


def bind(m,clauses):
    shapes=[]
    for c in clauses:
        p,a=list(c.present),list(c.absent)
        valid(p or a)
        valid(len(set(p+a))==len(p+a))
        valid(all(k in m.fields_by_name and m.fields_by_name[k].has_presence for k in p+a))
        groups=[m.fields_by_name[k].containing_oneof for k in p if m.fields_by_name[k].containing_oneof]
        valid(len(groups)==len(set(groups)))
        shapes.append((p,a))
    valid(shapes)
    return shapes


def read_field(f,mode):
    o=f.GetOptions()
    if mode=='split':
        pairs=[(axis,o.Extensions[ext]) for axis,ext in
               [('range',opt.ELEMENT_SET),('size',opt.SIZE)] if o.HasExtension(ext)]
        valid(len(pairs)<=1)
        return pairs
    if not o.HasExtension(opt.CONSTRAINT):
        return []
    c=o.Extensions[opt.CONSTRAINT]
    if c.HasField('size'):
        valid(not c.single_value and not c.value_range)
        return [('size',c.size)]
    return [('range',c)]


def validate_axis(f,name):
    if name=='size':
        valid(f.is_repeated or kind(f)=='bytes' or kind(f).startswith(('Bit','Octets')))
        return (1<<64)-1
    valid(not f.is_repeated and re.fullmatch(r'UInt\d+',kind(f)))
    return (1<<int(kind(f)[4:]))-1


def controls():
    def parse(**kw):
        d=opt.ElementSet(**kw)
        return opt.ElementSet.FromString(d.SerializeToString())
    zero=parse(value_range=[dict(min=0,max=0)])
    assert zero.value_range[0].HasField('min') and zero.value_range[0].HasField('max')
    assert not parse(value_range=[dict(max=0)]).value_range[0].HasField('min')
    assert normalize(zero,255)==normalize(parse(single_value=[0]),255)==[(0,0)]
    assert normalize(parse(value_range=[dict(min=0)]),255)==[(0,255)]
    assert normalize(parse(single_value=[0,7],value_range=[dict(min=2,max=4)]),7)==[(0,0),(2,4),(7,7)]
    assert normalize(parse(single_value=[1,1,2],value_range=[dict(min=2,max=4)]),7)==[(1,4)]
    assert normalize(parse(single_value=[(1<<64)-1]),(1<<64)-1)==[((1<<64)-1,)*2]
    for x in (parse(),parse(value_range=[dict(min=3,max=2)]),parse(single_value=[256]),
              parse(value_range=[{}])):
        reject(normalize,x,255)
    m=b.all_types['Snssai']
    for kw in (dict(present=['wrong']),dict(present=['sd'],absent=['sd']),dict(present=['sd','sd']),{}):
        reject(bind,m,[opt.WithComponents(**kw)])
    reject(validate_axis,m.fields_by_name['sd'],'size')
    reject(validate_axis,b.all_types['SnssaiLocationValidityNsAos'].fields_by_name['nr_cgis'],'range')
    reject(bind,b.all_types['QosRule'],[opt.WithComponents(present=['add_filters','delete_filters'])])
    return 11


def fixed_width(m):
    valid(not m.oneofs and m.fields)
    bits=0
    for f in m.fields:
        # Value checks do not make a mandatory scalar conditional.
        valid(not f.is_repeated and not f.GetOptions().HasExtension(opt.C)
              and not f.GetOptions().HasExtension(opt.O))
        bits+=fixed_width(f.message_type) if kind(f) in b.all_types else b.basic(f)['bits']
    return bits


def extract(mode,base):
    from itertools import product
    m=b.all_types['Snssai']
    opts=m.GetOptions()
    clauses=bind(m,opts.Extensions[opt.WITH_COMPONENTS] if mode=='split'
                 else opts.Extensions[opt.IE].with_components)
    assert tuple(f.name for f in m.fields)==members
    sizes=set()
    for flags in product((0,1),repeat=3):
        present={'sst'}|{k for k,on in zip(members[1:],flags) if on}
        if any(set(p)<=present and not set(a)&present for p,a in clauses):
            bits=sum(b.basic(f)['bits'] for f in m.fields if f.name in present)
            valid(bits%8==0)
            sizes.add(bits//8)
    assert sizes=={1,2,4,5,8}
    found={}
    sends={}
    ie_sizes={}
    for k,m in b.all_types.items():
        if m.GetOptions().HasExtension(opt.IE):
            ie=m.GetOptions().Extensions[opt.IE]
            if ie.HasField('size'):
                ie_sizes[k]=normalize(ie.size,(1<<64)-1)
            elif k=='Snssai':
                assert mode=='derived'
                ie_sizes[k]=normalize(opt.ElementSet(single_value=sorted(sizes)),(1<<64)-1)
            else:
                n=fixed_width(m)
                valid(n%8==0)
                ie_sizes[k]=[(n//8,n//8)]
        for f in m.fields:
            key=(k,f.name)
            for axis,d in read_field(f,mode):
                assert key not in found
                found[key]=(axis,normalize(d,validate_axis(f,axis)))
            for s in f.GetOptions().Extensions[opt.SEND]:
                if s.HasField('max_size') and s.member:
                    target=f.message_type.fields_by_name[s.member]
                    valid(target.is_repeated)
                    sends[key]=(s.member,s.min_size,s.max_size)
    if mode not in moved:
        for key,(axis,lo,hi) in limits.items():
            m=b.all_types[key[0]]
            field,=[f for f in m.fields if (f.is_repeated if axis=='size' else
                    re.fullmatch(r'UInt\d+',kind(f)) and not f.containing_oneof)]
            assert field.name==key[1] and key not in found
            e=m.enum_types_by_name[axis.title()].values_by_name
            found[key]=(axis,[(e['MIN'].number,e['MAX'].number)])
    expected={**trial_limits(base),**limits}
    assert set(found)==set(expected) and len(ie_sizes)==178 and len(sends)==3
    for key,(axis,lo,hi) in expected.items():
        assert found[key]==(axis,[(lo or 0,hi)] ),key
    for r in data(base,'boundary-ie'):
        k=r['ie']
        want=[(1,2),(4,5),(8,8)] if k=='Snssai' else [(int(r['minimum']),int(r['maximum']))]
        assert ie_sizes[k]==want,(k,ie_sizes[k],want)
    for key,(member,lo,hi) in sends.items():
        assert (member,lo,hi)==('snssai_values',1,8)
    dump('normalized',dict(ie=ie_sizes,fields={'.'.join(k):v for k,v in found.items()},
                           sends={'.'.join(k):v for k,v in sends.items()},clauses=clauses))
    return found,ie_sizes,sends,clauses


def snapshot(mode):
    # Compare every business descriptor after removing only the trial deltas.
    # Project the previous IE endpoints separately in extract().
    ds=pb.FileDescriptorSet.FromString((root/'bindings'/'nas.pb').read_bytes())
    keep=pb.FileDescriptorSet()
    for fd in ds.file:
        if fd.name=='nas_options.proto':
            continue
        g=keep.file.add()
        g.CopyFrom(fd)
        if fd.name not in ('nas.proto','nas_ies.proto'):
            continue
        for m in g.message_type:
            for j in reversed(range(len(m.enum_type))):
                if m.enum_type[j].name in ('Size','Range'):
                    del m.enum_type[j]
            if m.options.HasExtension(opt.IE):
                x=m.options.Extensions[opt.IE]
                if mode=='control':
                    x.ClearField('value_min_octets')
                    x.ClearField('value_max_octets')
                else:
                    x.ClearField('size')
                    if mode=='split':
                        m.options.ClearExtension(opt.WITH_COMPONENTS)
                    else:
                        x.ClearField('with_components')
            for f in m.field:
                for name in ('CONSTRAINT','SIZE','ELEMENT_SET'):
                    ext=getattr(opt,name,None)
                    if ext is not None:
                        f.options.ClearExtension(ext)
                if not f.options.ListFields():
                    f.ClearField('options')
    return keep.SerializeToString(deterministic=True)



def send_alternatives(mode):
    # Two complete alternatives in one occurrence. Never combine the
    # presence predicate of one case with the code of another.
    f=b.all_types['SecurityModeComplete'].fields_by_name['non_imeisv_pei']
    rules=f.GetOptions().Extensions[opt.SEND]
    assert [(r.code,list(r.present)) for r in rules]==[(6,['mac_address']),(7,['eui64'])]
    checked=ok=0
    for arm in (None,*(a.name for a in f.message_type.oneofs_by_name['identity'].fields)):
        for code in (None,*range(8)):
            x=ies.FiveGsMobileIdentity()
            if arm is not None:
                getattr(x,arm).SetInParent()
            if code is not None:
                x.type_of_identity=code
            z=ies.FiveGsMobileIdentity.FromString(x.SerializeToString())
            got=any(z.HasField(r.selector) and getattr(z,r.selector)==r.code
                    and all(z.HasField(k) for k in r.present)
                    and not any(z.HasField(k) for k in r.absent) for r in rules)
            assert got==((arm,code) in (('mac_address',6),('eui64',7)))
            checked+=1
            ok+=int(got)
    assert (checked,ok)==(72,2)
    assert opt.SEND.number==53220
    assert sum(len(f.GetOptions().Extensions[opt.SEND])
               for m in b.all_types.values() for f in m.fields)==20
    assert hasattr(ies.SnssaiLocationValidityNsAos,'Size')==(mode not in moved)
    assert hasattr(ies.MaxNumberOfSupportedPacketFilters,'Range')==(mode not in moved)
    return checked

def worker(mode,base):
    from parameter_trials import type_check
    report.mkdir(exist_ok=True)
    print('Carrier',mode,flush=True)
    b.probe_values()
    dump('exchange',exchange())
    (report/'business.pb').write_bytes(snapshot(mode))
    files=sorted((root/'source').glob('*.proto'))
    row=dict(mode=mode,invalid_controls=0,guard_cases=send_alternatives(mode),extensions=len(opt.DESCRIPTOR.extensions_by_name),
             source=sum(p.stat().st_size for p in files),
             options=(root/'source'/'nas_options.proto').stat().st_size,
             stubs=sum(p.stat().st_size for p in (root/'bindings').glob('*.pyi')),
             descriptor=(root/'bindings'/'nas.pb').stat().st_size)
    if mode!='control':
        row['invalid_controls']=controls()
        found,ie_sizes,sends,clauses=extract(mode,base)
        from option_wire import run
        stats=run(base,found,ie_sizes,sends,clauses)
        print('Carrier wire',mode,stats,flush=True)
        dump('option-wire',stats)
    type_check()
    hits=navigate(root)
    assert all(hits[:12]) and hits[12:]==[mode not in moved]*2,hits
    row['definitions']=sum(hits)
    print('Carrier results',row,flush=True)
    dump('carrier',row)


def main():
    from option_wire import reference
    reference(report)
    base=root.resolve()
    tmp=base/'trials'/'native-options'
    summary=[]
    failures=[]
    for mode in modes:
        try:
            compare_one(mode,base,tmp,summary)
        except Exception:
            import traceback
            traceback.print_exc()
            failures.append(mode)
    assert not failures,failures
    for name in ('normalized.json','option-wire.json'):
        assert len({(tmp/m/'review'/name).read_bytes() for m in modes[1:]})==1
    for row in summary:
        row['saved_source']=summary[0]['source']-row['source']
        row['delta_descriptor']=row['descriptor']-summary[0]['descriptor']
        row['delta_stubs']=row['stubs']-summary[0]['stubs']
    b.save('option-results',summary)


def compare_one(mode,base,tmp,summary):
    dst=base if mode=='control' else tmp/mode
    if dst!=base:
        for name in ('bindings','source','review'):
            (dst/name).mkdir(parents=True,exist_ok=True)
        build(dst,mode,sys.argv[2])
    subprocess.run([sys.executable,'-B',str(Path(__file__).resolve()),str(dst),
                    'worker',mode,str(base)],check=True,timeout=120)
    result=dst/'review'
    for name in ('exchange.json','business.pb'):
        if (result/name).read_bytes()!=(report/name).read_bytes():
            if name=='business.pb':
                a,z=[pb.FileDescriptorSet.FromString((folder/name).read_bytes()) for folder in (report,result)]
                for x,y in zip(a.file,z.file):
                    for aa,zz in zip(x.message_type,y.message_type):
                        if aa!=zz:
                            print('First mismatch',x.name,aa.name,[(str(s)[:300],str(t)[:300])
                                  for s,t in zip(aa.field,zz.field) if s!=t][:1],flush=True)
                            break
            raise AssertionError((mode,name))
    row=json.loads((result/'carrier.json').read_text())
    row['changed_stubs']=' '.join(p.name for p in sorted((dst/'bindings').glob('*.pyi'))
                                if p.read_bytes()!=(base/'bindings'/p.name).read_bytes())
    print('Compared',row,flush=True)
    summary.append(row)


if __name__=='__main__':
    if sys.argv[2]=='worker':
        worker(sys.argv[3],Path(sys.argv[4]))
    else:
        main()
