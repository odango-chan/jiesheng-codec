"""PR 68 reverse audit. Never writes an input to production Load or the repo."""
from collections import Counter
import csv
import json
from pathlib import Path
import re
import sys
import tempfile
from google.protobuf.descriptor_pb2 import FileDescriptorSet
import protobuf_author as b
from protobuf_author import opt, root, report, save, kind
from boundary_audit import span, occurrence, field_row
from instance_trials import compile_source
from reverse_cases import check_all, duplicate, selector, classify

def read(name):
    with (report/(name+'.csv')).open() as stream:
        return list(csv.DictReader(stream))

fixed={r['ie'] for r in read('boundary-ie') if r['bounds']=='exact'}
inherited={(r['owner'],r['field'],r['endpoint']):r['basis']
           for r in read('domain-uses') if r['basis']!='local'}
history={(r['owner'],r['field'],int(r['order'])):r for r in read('domain-send')}
assert (len(fixed),len(inherited),len(history))==(60,3,20)
roles={'ExtendedProtocolDiscriminator':opt.EPD,
       'Nas5gmmMessageType':opt.MESSAGE_CODE,'NasMessageType':opt.MESSAGE_CODE}
sources={p.name:p.read_text() for p in (root/'source').glob('*.proto')}
assert len(sources)==5
params=Counter()
stats=Counter()
sites=[]
sends=[]
hits=Counter()

def record(k,f,e,x):
    region='message' if k in b.roots else 'internal'
    stats[region+'.'+e.name]+=1
    detail=[]
    for d,v in x.ListFields():
        params[e.name,d.name]+=1
        if d.name=='alternate_iei':
            for alt in v:
                for prop,_ in alt.ListFields():
                    params[e.name,'alternate_iei.'+prop.name]+=1
        detail.append(d.name)
    sites.append(dict(scope=region,owner=k,field=f.name if f else '',extension=e.name,
                      arguments=' '.join(detail),paths=field_row(f)['paths'] if f else ''))

def inventory():
    for k,m in sorted(b.all_types.items()):
        for e in (opt.MESSAGE,opt.IE):
            if m.GetOptions().HasExtension(e):
                record(k,None,e,m.GetOptions().Extensions[e])
        for f in m.fields:
            name,fmt=occurrence(f)
            if name:
                e=getattr(opt,name)
                a=f.GetOptions().Extensions[e]
                record(k,f,e,a)
                if k in b.roots:
                    assert (name=='M')==(fmt in ('V','LV','LV_E'))
                    if kind(f) in roles:
                        assert a.HasField('wire_role') and roles[kind(f)]==a.wire_role and name=='M'
                    if fmt=='TV':
                        if span(kind(f))==(4,4):
                            assert a.HasField('value_bits') and a.value_bits==4
                        elif a.HasField('value_bits'):
                            assert a.value_bits==4 and span(kind(f))==(8,8)
                            assert len(f.message_type.fields)==1 and kind(f.message_type.fields[0])=='Octets1'
                            hits['keep TV4.'+kind(f)]+=1
                    if a.HasField('wire_role'):
                        hits['role.'+opt.NasWireRole.Name(a.wire_role)]+=1
                else:
                    assert not a.ListFields()
            elif k in b.roots:
                raise AssertionError(f.full_name)
            for i,s in enumerate(f.GetOptions().Extensions[opt.SEND]):
                record(k,f,opt.SEND,s)
                assert (k,f.name,i) in history
                code=selector(f,s)
                sends.append(dict(**field_row(f),row=i,form=classify(f,s),duplicate=duplicate(f,s),
                                  inferred_code='' if code is None else code,
                                  original=str(s).strip().replace('\n',' ')))
    assert len(sends)==20 and len({(r['owner'],r['field']) for r in sends})==19
    assert {x['extension'] for x in sites}==set(opt.DESCRIPTOR.extensions_by_name)
    save('reverse-sites',sites)
    save('reverse-send',sends)
    # Include declarations with zero uses, such as specification.
    rows=[]
    for name,e in opt.DESCRIPTOR.extensions_by_name.items():
        for d in e.message_type.fields:
            rows.append(dict(extension=name,argument=d.name,instances=params[name,d.name]))
            if d.name=='alternate_iei':
                for p in d.message_type.fields:
                    a=d.name+'.'+p.name
                    rows.append(dict(extension=name,argument=a,instances=params[name,a]))
    save('reverse-arguments',rows)
    print('Reverse inventory',dict(stats),dict(hits),len(sites),flush=True)

def measure(src):
    return sum(len(v.encode()) for v in src.values())

def compare():
    # Each trial removes tokens only, with no replacement syntax.
    # Original text and trial text stay in memory except for disposable protoc input.
    cost=Counter()
    count=Counter()
    result=[]
    current=dict(sources)
    def cut(label,line,pattern):
        new,n=re.subn(pattern,'',line)
        cost[label]+=len(line.encode())-len(new.encode())
        count[label]+=n
        return new
    def compile_and_measure(stage):
        with tempfile.TemporaryDirectory() as t:
            folder=Path(t)
            for sub in ('source','bindings'):
                (folder/sub).mkdir()
            for filename,body in current.items():
                (folder/'source'/filename).write_text(body)
            compile_source(folder,sys.argv[2])
            for path in (folder/'bindings').glob('*.pyi'):
                assert path.read_bytes()==(root/'bindings'/path.name).read_bytes()
            raw=(folder/'bindings'/'nas.pb').read_bytes()
        data=FileDescriptorSet.FromString(raw)
        restored=restore(data,stage)
        original=FileDescriptorSet.FromString((root/'bindings'/'nas.pb').read_bytes())
        if data!=original:
            for x,y in zip(data.file,original.file):
                if x!=y:
                    print('File mismatch',x.name,y.name,flush=True)
                    for r,s in zip(x.message_type,y.message_type):
                        if r!=s:
                            print(r.name,str(r.options)[:260],[(u.name,str(u.options)[:180],str(v.options)[:180])
                                  for u,v in zip(r.field,s.field) if u!=v][:2],flush=True)
                            break
            raise AssertionError(stage)
        delta=measure(sources)-measure(current)
        assert delta==sum(cost.values())
        result.append(dict(stage=stage,source=measure(current),saved=delta,descriptor=len(raw),
                           restored=restored))
        print('Reverse measured',result[-1],flush=True)

    for phase in ('prior','derived','external'):
        for filename in ('nas.proto','nas_ies.proto'):
            lines=[]
            k=''
            for line in current[filename].splitlines(keepends=True):
                if line.startswith('message '):
                    k=line.split()[1]
                if 'option (IE)' in line and phase=='prior':
                    ie=b.all_types[k].GetOptions().Extensions[opt.IE]
                    if ie.table==ie.clause+'.1':
                        line=cut('IE table',line,r' table: "[^"]+"')
                    if k in fixed:
                        line=cut('fixed IE bounds',line,r' value_(?:min|max)_octets: \d+')
                if filename=='nas.proto' and 'option (MESSAGE)' in line and phase=='derived':
                    line=cut('MESSAGE table',line,r' table: "[^"]+"')
                m=re.match(r'  \S+ (\w+) = \d+ \[\(',line)
                if filename=='nas.proto' and m:
                    f=b.all_types[k].fields_by_name[m[1]]
                    if phase=='prior':
                        for a in ('value_min_octets','value_max_octets'):
                            if (k,f.name,a) in inherited:
                                line=cut('occurrence bounds',line,' '+a+r': \d+')
                    if phase=='derived':
                        if kind(f) in roles:
                            line=cut('typed header roles',line,r' wire_role: (?:EPD|MESSAGE_CODE)')
                        if occurrence(f)[1]=='TV' and span(kind(f))==(4,4):
                            line=cut('TV widths',line,r' value_bits: 4')
                        for s in f.GetOptions().Extensions[opt.SEND]:
                            if duplicate(f,s):
                                line=cut('same V minimum',line,r', \(SEND\) = \{[^{}]+\}')
                            elif selector(f,s) is not None:
                                line=cut('arm code',line,r' code:'+str(s.code)+r'\b')
                    if phase=='external':
                        line=cut('remaining SEND',line,r', \(SEND\) = \{[^{}]+\}')
                        line=cut('direction arguments',line,r' (?:send_min_octets|send_max_octets|receive_prefix_octets|send_max_items|receive_keep_items): \d+')
                        line=cut('list member',line,r' list_member: "[^"]+"')
                lines.append(line)
            current[filename]=''.join(lines)
        compile_and_measure(phase)
    assert count=={'IE table':175,'fixed IE bounds':120,'occurrence bounds':3,
                   'MESSAGE table':58,'typed header roles':115,'TV widths':31,'same V minimum':4,
                   'arm code':8,'remaining SEND':16,'direction arguments':6,'list member':1},count
    save('reverse-costs',[dict(item=k,units=count[k],bytes=n) for k,n in cost.items()])
    save('reverse-results',result)
    print('Reverse savings',dict(cost),flush=True)
    # Keep gross relocation separate from inference. Do not count it twice.
    gross=Counter()
    for l in sources['nas.proto'].splitlines():
        for token in re.findall(r', \(SEND\) = \{[^{}]+\}',l):
            gross['SEND']+=len(token.encode())
    gross['policies']=cost['direction arguments']+cost['list member']
    assert gross['SEND']==sum(cost[k] for k in ('same V minimum','arm code','remaining SEND'))
    print('Reverse gross relocation',dict(gross),flush=True)

def restore(data,stage):
    from reverse_cases import profiles, policy
    restored=0
    for fd in data.file:
        if fd.name not in ('nas.proto','nas_ies.proto'):
            continue
        for m in fd.message_type:
            k=m.name
            if m.options.HasExtension(opt.IE):
                a=m.options.Extensions[opt.IE]
                if not a.HasField('table'):
                    a.table=a.clause+'.1'
                    restored+=1
                if not a.HasField('value_min_octets'):
                    lo,hi=span(k)
                    assert lo==hi and not lo%8
                    a.value_min_octets=a.value_max_octets=lo//8
                    restored+=2
            if not m.options.HasExtension(opt.MESSAGE):
                continue
            meta=m.options.Extensions[opt.MESSAGE]
            if not meta.HasField('table'):
                meta.table=meta.clause+'.1.1'
                restored+=1
            for field in m.field:
                f=b.all_types[k].fields_by_name[field.name]
                tag,fmt=occurrence(f)
                a=field.options.Extensions[getattr(opt,tag)]
                for p in ('value_min_octets','value_max_octets'):
                    basis=inherited.get((k,f.name,p))
                    if basis:
                        assert not a.HasField(p)
                        if basis=='capacity':
                            assert fmt=='LV' and p=='value_max_octets'
                            n=255
                        else:
                            assert kind(f).startswith('Octets')
                            n=b.basic(f)['bits']//8
                        setattr(a,p,n)
                        restored+=1
                if stage=='prior':
                    continue
                if kind(f) in roles:
                    assert not a.HasField('wire_role')
                    a.wire_role=roles[kind(f)]
                    restored+=1
                if fmt=='TV' and span(kind(f))==(4,4):
                    assert not a.HasField('value_bits')
                    a.value_bits=4
                    restored+=1
                rules=field.options.Extensions[opt.SEND]
                if kind(f)=='AccessTechnologyUtilizationControl' and a.HasField('value_min_octets'):
                    member,=f.message_type.fields
                    assert not rules and kind(member)=='bytes' and not member.is_repeated
                    rules.add(member=member.name,min_size=a.value_min_octets)
                    restored+=1
                elif stage=='external':
                    assert not rules
                    for row in profiles.get((k,f.name),[]):
                        rules.add(**row)
                        restored+=1
                    for prop,v in policy.get((k,f.name),{}).items():
                        assert not a.HasField(prop)
                        setattr(a,prop,v)
                        restored+=1
                for rule in rules:
                    if rule.HasField('selector') and not rule.HasField('code'):
                        rule.code=selector(f,rule)
                        restored+=1
    return restored


if __name__=='__main__':
    inventory()
    compare()
    checks=check_all()
    (report/'reverse-checks.json').write_text(json.dumps(checks,indent=2,sort_keys=True))
    print('Reverse comparisons',dict(checks),flush=True)
