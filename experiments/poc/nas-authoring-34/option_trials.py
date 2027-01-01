"""PR #68 only. Disposable Editions variants in the Actions output directory.

Never write to examples. No rule from this experiment is imported by Load.
Each worker sees only its own generated bindings and the independent controls.
"""
from collections import Counter
import csv
import json
from pathlib import Path
import re
import subprocess
import sys

from google.protobuf import descriptor_pb2 as pb, message_factory
import protobuf_author as b
from protobuf_author import opt, root, report, kind, ies
from instance_trials import compile_source, exchange
from option_navigation import navigate

modes = ('control','reuse','keep','one','split','fold')
moved = ('one','split')
limits = {
    ('SnssaiLocationValidityNsAos','nr_cgis'):('size',1,300),
    ('MaxNumberOfSupportedPacketFilters','maximum_number_of_supported_packet_filters'):('range',17,1024)}
relation = ('Snssai','mapped_hplmn_sd')
members = ('sst','sd','mapped_hplmn_sst','mapped_hplmn_sd')
common = """
message Interval {
  uint64 min = 1;
  uint64 max = 2;
}
message Domain {
  uint64 min = 1;
  uint64 max = 2;
  repeated uint64 values = 3;
  repeated Interval intervals = 4;
  bool send_only = 5;
}
"""
single = """
message FieldLimit {
  Domain size = 1;
  Domain range = 2;
  repeated uint32 needs = 3;
}
extend google.protobuf.FieldOptions {
  FieldLimit LIMIT = 53301;
}
"""
separate = """
extend google.protobuf.FieldOptions {
  Domain SIZE = 53302;
  Domain RANGE = 53303;
  repeated uint32 REQUIRES = 53304;
}
"""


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


def render(mode, axis, lo, hi, send):
    if axis=='needs':
        if mode=='split':
            return '(REQUIRES) = 2, (REQUIRES) = 3'
        expr='needs: [2, 3]'
    else:
        bounds=(f'min: {lo} ' if lo is not None else '')+f'max: {hi}'
        if send and mode!='reuse':
            bounds+=' send_only: true'
        if mode=='split':
            return '('+axis.upper()+') = {'+bounds+'}'
        expr=axis+': {'+bounds+'}'
    return ('(SEND)' if mode=='reuse' else '(LIMIT)')+' = {'+expr+'}'


def append_option(line, token):
    code, sep, rest=line.partition(';')
    assert sep and not code.endswith(' ')
    if code.endswith(']'):
        code=code[:-1]+', '+token+']'
    else:
        code+=' ['+token+']'
    return code+sep+rest


# Consolidate ordinary and send-only use-site intervals too. Receive
# projection, selector, member identity and clear actions keep their own roles.
def unify_options(text):
    changes = [
        ('  uint32 value_min_octets = 8;\n  uint32 value_max_octets = 9;',
         '  reserved 8, 9;\n  Domain value_size = 48;'),
        ('  uint32 send_min_octets = 42;\n  uint32 send_max_octets = 43;',
         '  reserved 42, 43;\n  Domain send_size = 49;'),
        ('  uint32 send_max_items = 46;', '  reserved 46;\n  Domain send_items = 50;'),
        ('  uint32 min_size = 7;\n  uint32 max_size = 8;',
         '  reserved 7, 8;\n  Domain member_size = 13;')]
    for a,z in changes:
        assert text.count(a)==1
        text=text.replace(a,z)
    return text


axes = [('value_size','value_min_octets','value_max_octets'),
        ('send_size','send_min_octets','send_max_octets'),
        ('send_items',None,'send_max_items'),
        ('member_size','min_size','max_size')]


def unify_line(line):
    for name,lo,hi in axes:
        a=re.search(r'\b'+lo+r':\s*(\d+)',line) if lo else None
        z=re.search(r'\b'+hi+r':\s*(\d+)',line)
        if not (a or z):
            continue
        if a and z:
            assert not line[a.end():z.start()].strip()
        inner=[]
        if a and z and a[1]==z[1]:
            inner=['values: '+a[1]]
        else:
            if a:
                inner.append('min: '+a[1])
            if z:
                inner.append('max: '+z[1])
        line=line[:(a or z).start()]+name+': {'+' '.join(inner)+'}'+line[(z or a).end():]
    return line


def extract_use(record,axis,control):
    # Preserve explicit endpoint presence as well as equal bounds.
    name,lo,hi=axis
    if control:
        ends=[getattr(record,k) if k and record.HasField(k) else None for k in (lo,hi)]
        for k in (lo,hi):
            if k:
                record.ClearField(k)
        return ends
    if not record.HasField(name):
        return [None,None]
    d=getattr(record,name)
    valid(not d.send_only)
    a,z=normalize(d,(1<<64)-1)[0]
    ends=[a if d.values or d.HasField('min') else None,z if d.values or d.HasField('max') else None]
    record.ClearField(name)
    return ends


def guards_for(options,mode):
    if mode!='fold':
        return options.Extensions[opt.SEND]
    for key in (opt.M,opt.C,opt.O):
        if options.HasExtension(key):
            return options.Extensions[key].send
    return []


def project_uses(f, mode, name, observed):
    for key in (opt.M,opt.C,opt.O):
        if f.options.HasExtension(key):
            for axis in axes[:3]:
                ends=extract_use(f.options.Extensions[key],axis,mode=='control')
                if ends!=[None,None]:
                    observed[name+'.'+axis[0]]=ends
    for i,guard in enumerate(guards_for(f.options,mode)):
        ends=extract_use(guard,axes[3],mode=='control')
        if ends!=[None,None]:
            observed[name+'.member_size.'+str(i)]=ends
        # Keep every predicate, its owner and relative order, even when the
        # constraint moves from a field extension into an occurrence.
        observed[name+'.guard.'+str(i)]=guard.SerializeToString(deterministic=True).hex()
    if mode!='fold':
        f.options.ClearExtension(opt.SEND)
    else:
        for k in (opt.M,opt.C,opt.O):
            if f.options.HasExtension(k):
                f.options.Extensions[k].ClearField('send')


def build(dst, mode, include):
    fixed={r['ie'] for r in data(root,'boundary-ie') if r['bounds']=='exact'}
    assert len(fixed)==60
    rules = trial_limits(root)
    assert len(rules)==15
    if mode in moved:
        rules.update(limits)
    hits=set()
    for src in sorted((root/'source').glob('*.proto')):
        text=src.read_text()
        if src.name=='nas_options.proto':
            old='  uint32 value_min_octets = 5;\n  uint32 value_max_octets = 6;'
            assert text.count(old)==1
            text=unify_options(text).replace(old,'  reserved 5, 6;\n  Domain size = 7;')+common
            if mode=='reuse':
                text=text.replace('message SendCondition {','''message SendCondition {
  Domain size = 10;
  Domain range = 11;
  repeated uint32 needs = 12;''')
            else:
                text+=separate if mode=='split' else single
            if mode=='fold':
                text=text.replace('  repeated SendCondition SEND = 53220;\n','')
                text=text.replace('message Occurrence {','message Occurrence {\n  repeated SendCondition send = 51;')
        if src.name in ('nas.proto','nas_ies.proto'):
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
                            return ' size: {values: [1, 2, 4, 5, 8]}'
                        if lo==hi:
                            return f' size: {{values: {lo}}}'
                        return f' size: {{min: {lo} max: {hi}}}'
                    line,n=re.subn(r' value_min_octets: (\d+) value_max_octets: (\d+)',replace,line)
                    assert n==1
                if mode in moved and re.match(r'  enum (Size|Range) ',line):
                    continue
                match=re.match(r'\s*(?:repeated )?[\w.]+ (\w+) = \d+',line)
                if match:
                    key=(owner,match[1])
                    if key in rules:
                        line=append_option(line,render(mode,*rules[key],key not in limits))
                        hits.add(key)
                    if key==relation:
                        line=append_option(line,render(mode,'needs',None,None,True))
                    if src.name=='nas.proto' and match[1] in (
                            'configured_nssai','pending_nssai','requested_mapped_nssai'):
                        mapped=match[1]=='requested_mapped_nssai'
                        member='mapped_snssai_contents' if mapped else 'snssai_values'
                        line=append_option(line,'(SEND) = {member:"'+member+
                                           '" min_size:1 max_size:'+('8' if mapped else '16')+'}')
                if mode=='fold' and '(SEND)' in line:
                    first,*extras=line.split('}, (SEND) = {')
                    assert extras and extras[-1].endswith('}];\n')
                    line=first+''.join(' send: {'+v+'}' for v in extras[:-1])+' send: {'+extras[-1][:-3]+'}];\n'
                lines.append(unify_line(line) if src.name=='nas.proto' else line)
            text=''.join(lines)
        (dst/'source'/src.name).write_text(text)
    assert hits==set(rules)
    compile_source(dst,include)


def valid(cond):
    if not cond:
        raise ValueError('invalid constraint')


def normalize(x, cap):
    # Canonical disjoint intervals. A missing endpoint is different from
    # a present zero. Empty or overlapping alternatives fail closed.
    simple=x.HasField('min') or x.HasField('max')
    valid(not (simple and (x.values or x.intervals)))
    def pair(v):
        valid(v.HasField('min') or v.HasField('max'))
        return (v.min if v.HasField('min') else 0, v.max if v.HasField('max') else cap)
    result=([pair(x)] if simple else [(v,v) for v in x.values]+[pair(v) for v in x.intervals])
    valid(result)
    merged=[]
    for a,z in sorted(result):
        valid(0<=a<=z<=cap and (not merged or merged[-1][1]<a))
        if merged and merged[-1][1]+1==a:
            merged[-1]=(merged[-1][0],z)
        else:
            merged.append((a,z))
    return merged


def domain_ok(d,n):
    return any(a<=n<=z for a,z in d)


def reject(fn,*args):
    try:
        fn(*args)
    except ValueError:
        return
    raise AssertionError(args)


def bind(m, f, tags):
    valid(tags and len(tags)==len(set(tags)) and f.has_presence)
    peers=[]
    for tag in tags:
        a=m.fields_by_number.get(tag)
        valid(a and a!=f and a.has_presence)
        valid(not a.containing_oneof or a.containing_oneof!=f.containing_oneof)
        valid(not a.containing_oneof or all(a.containing_oneof!=p.containing_oneof for p in peers))
        peers.append(a)
    return [p.name for p in peers]


def read_field(f, mode):
    opts=f.GetOptions()
    if mode=='reuse':
        records=[r for r in opts.Extensions[opt.SEND]
                 if r.HasField('size') or r.HasField('range') or r.needs]
        if not records:
            return [],[]
        r,=records
    elif mode=='split':
        return ([(name.lower(),opts.Extensions[getattr(opt,name)]) for name in ('RANGE','SIZE')
                 if opts.HasExtension(getattr(opt,name))],list(opts.Extensions[opt.REQUIRES]))
    else:
        if not opts.HasExtension(opt.LIMIT):
            return [],[]
        r=opts.Extensions[opt.LIMIT]
    return [(name,getattr(r,name)) for name in ('range','size') if r.HasField(name)],list(r.needs)


def validate_axis(f,name):
    if name=='size':
        valid(f.is_repeated or kind(f)=='bytes' or kind(f).startswith(('Bit','Octets')))
        return (1<<64)-1
    valid(not f.is_repeated and re.fullmatch(r'UInt\d+',kind(f)))
    return (1<<int(kind(f)[4:]))-1


def controls():
    def parse(**kw):
        d=opt.Domain(**kw)
        return opt.Domain.FromString(d.SerializeToString())
    zero=parse(min=0,max=0)
    assert zero.HasField('min') and zero.HasField('max') and not parse(max=0).HasField('min')
    assert normalize(zero,255)==normalize(parse(values=[0]),255)==[(0,0)]
    assert normalize(parse(min=0),255)==[(0,255)]
    assert normalize(parse(values=[0,7],intervals=[{'min':2,'max':4}]),7)==[(0,0),(2,4),(7,7)]
    assert normalize(parse(values=[(1<<64)-1]),(1<<64)-1)==[((1<<64)-1,)*2]
    for x in (parse(),parse(min=3,max=2),parse(values=[256]),parse(values=[0,0]),
              parse(min=0,values=[0]),parse(intervals=[{}]),
              parse(intervals=[{'min':1,'max':5}],values=[4])):
        reject(normalize,x,255)
    m=b.all_types['Snssai']
    f=m.fields_by_name['mapped_hplmn_sd']
    for tags in ([4],[99],[2,2],[]):
        reject(bind,m,f,tags)
    reject(validate_axis,f,'size')
    reject(validate_axis,b.all_types['SnssaiLocationValidityNsAos'].fields_by_name['nr_cgis'],'range')
    q=b.all_types['QosRule']
    reject(bind,q,q.fields_by_name['add_filters'],[8])
    reject(bind,q,q.fields_by_name['dqr'],[7,8])
    return 15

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
    found={}
    sends={}
    ie_sizes={}
    for k,m in b.all_types.items():
        if m.GetOptions().HasExtension(opt.IE):
            ie=m.GetOptions().Extensions[opt.IE]
            if ie.HasField('size'):
                valid(not ie.size.send_only)
                ie_sizes[k]=normalize(ie.size,(1<<64)-1)
            else:
                n=fixed_width(m)
                valid(n%8==0)
                ie_sizes[k]=[(n//8,n//8)]
        for f in m.fields:
            key=(k,f.name)
            axes,tags=read_field(f,mode)
            for axis,d in axes:
                assert key not in found
                found[key]=(axis,normalize(d,validate_axis(f,axis)),mode=='reuse' or d.send_only)
            if tags:
                assert key not in found
                found[key]=('needs',bind(m,f,tags),True)
            for s in guards_for(f.GetOptions(),mode):
                if s.HasField('member_size') and s.member:
                    target=f.message_type.fields_by_name[s.member]
                    valid(target.is_repeated or kind(target)=='bytes')
                    if target.is_repeated:
                        sends[key]=(s.member,s.member_size.min,s.member_size.max)
    if mode not in moved:
        for key,(axis,lo,hi) in limits.items():
            m=b.all_types[key[0]]
            field,=[f for f in m.fields if (f.is_repeated if axis=='size' else
                    re.fullmatch(r'UInt\d+',kind(f)) and not f.containing_oneof)]
            assert field.name==key[1] and key not in found
            e=m.enum_types_by_name[axis.title()].values_by_name
            found[key]=(axis,[(e['MIN'].number,e['MAX'].number)],False)
    expected={**trial_limits(base),**limits}
    assert set(found)==set(expected)|{relation} and len(ie_sizes)==178 and len(sends)==7
    for key,(axis,lo,hi) in expected.items():
        assert found[key]==(axis,[(lo or 0,hi)],key not in limits),key
    assert found[relation]==('needs',['sd','mapped_hplmn_sst'],True)
    for r in data(base,'boundary-ie'):
        k=r['ie']
        want=[(1,2),(4,5),(8,8)] if k=='Snssai' else [(int(r['minimum']),int(r['maximum']))]
        assert ie_sizes[k]==want,(k,ie_sizes[k],want)
    for key,(member,lo,hi) in sends.items():
        assert (lo,hi)==(1,16 if key[1] in ('configured_nssai','pending_nssai') else 8)
    dump('normalized',dict(ie=ie_sizes,fields={'.'.join(k):v for k,v in found.items()},
                           sends={'.'.join(k):v for k,v in sends.items()}))
    return found,ie_sizes,sends


def snapshot(mode):
    # Compare every business descriptor after removing only the trial deltas.
    # Project the previous IE endpoints separately in extract().
    ds=pb.FileDescriptorSet.FromString((root/'bindings'/'nas.pb').read_bytes())
    keep=pb.FileDescriptorSet()
    observed={}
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
            for f in m.field:
                for name in ('LIMIT','SIZE','RANGE','REQUIRES'):
                    ext=getattr(opt,name,None)
                    if ext is not None:
                        f.options.ClearExtension(ext)
                if mode!='control':
                    guards=guards_for(f.options,mode)
                    for j in reversed(range(len(guards))):
                        if (f.name in ('requested_mapped_nssai','configured_nssai','pending_nssai')
                            or mode=='reuse' and (guards[j].HasField('range') or
                               guards[j].HasField('size') or guards[j].needs)):
                            del guards[j]
                project_uses(f,mode,m.name+'.'+f.name,observed)
                if not f.options.ListFields():
                    f.ClearField('options')
    assert len(observed)==49+2+1+7+20,len(observed)
    dump('projected-uses',observed)
    return keep.SerializeToString(deterministic=True)



def send_alternatives(mode):
    # Two complete alternatives in one occurrence. Never combine the
    # presence predicate of one case with the code of another.
    f=b.all_types['SecurityModeComplete'].fields_by_name['non_imeisv_pei']
    rules=guards_for(f.GetOptions(),mode)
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
    assert hasattr(opt,'SEND')==(mode!='fold')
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
        found,ie_sizes,sends=extract(mode,base)
        from option_wire import run
        stats=run(base,found,ie_sizes,sends)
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
    for name in ('exchange.json','business.pb','projected-uses.json'):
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
