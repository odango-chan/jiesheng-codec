"""Isolated #68 experiment. Read the compiled review closure, never the runtime."""
import csv
import json
import re
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path

base=Path(sys.argv[1])
old=base/'trials'/'nested'/'review'
out=base/'trials'/'list-scope'
out.mkdir()
sys.path.insert(0,str(old/'bindings'))
import nas_ies_pb2 as ie
import nas_pb2 as api
import nas_options_pb2 as o

src=(old/'source'/'nas_ies.proto').read_text()
types=ie.DESCRIPTOR.message_types_by_name
refs=defaultdict(list)
for mod in (ie,api):
    for m in mod.DESCRIPTOR.message_types_by_name.values():
        for f in m.fields:
            if f.message_type:
                refs[f.message_type].append(f)


def role(f):
    t=f.message_type
    if t and not t.fields:
        for k in ('Length','ItemLength','Count'):
            if k in t.enum_types_by_name:
                return k,t.enum_types_by_name[k].values_by_name['BITS'].number
    return '',0


def fmt(f):
    opts=f.GetOptions()
    for x in (o.M,o.C,o.O):
        if opts.HasExtension(x):
            a=opts.Extensions[x]
            return o.NasIeFormat.Name(a.format) if a.HasField('format') else ''
    return ''


def key(f):
    return f.containing_type.name+'.'+f.name


def block(text,m):
    return re.search(r'(?ms)^message '+m.name+r' \{.*?^\}\n',text)[0]


def sub(text,m,pat,fn):
    b=block(text,m)
    repl,n=re.subn(pat,fn,b,flags=re.M)
    assert n==1,(m.name,pat,n)
    return text.replace(b,repl)


def annotate(text,f,mode,new_type=None):
    # Preserve M/C/O and independent constraints. No name-based wire decisions.
    def replace(match):
        left,right=match.groups()
        if new_type:
            left=re.sub(r'(\w+) '+f.name+' = ',new_type+' '+f.name+' = ',left)
        assert 'format:' not in right
        if right.startswith(' [(C) = {}]') or right.startswith(' [(O) = {}]'):
            return left+right.replace('{}','{format: '+mode+'}',1)
        attr='(M) = {format: '+mode+'}'
        if right.startswith(' ['):
            return left+' ['+attr+', '+right[2:]
        assert right.startswith(';'),right
        return left+' ['+attr+']'+right
    return sub(text,f.containing_type,r'^(  (?:repeated )?\w+ '+f.name+' = '+str(f.number)+r')([ ;].*)$',replace)


def prepare():
    text=src
    plan={'outer':{},'item':{},'single':{},'restored':{},'count':{},'removed':[],'conditional_lv':{}}
    actions={}
    groups=defaultdict(list)
    # In the original review candidate every LV directly on repeated is whole-list.
    for m in types.values():
        for f in m.fields:
            if not f.is_repeated or not fmt(f):
                continue
            mode=fmt(f)
            assert mode in ('LV','LV_E')
            pat=r'^(  repeated \w+ '+f.name+' = '+str(f.number)+r') \[\(M\) = \{format: '+mode+r'\}\];'
            text=sub(text,m,pat,r'\1;')
            if len(m.fields)==1 and len(refs[m])==1 and not refs[m][0].is_repeated:
                parent,=refs[m]
                text=annotate(text,parent,mode)
                plan['outer'][key(f)]=[key(parent),mode]
            else:
                # Keep a local prefix before this suffix. Do not cover previous siblings.
                num=f.number-1
                before='Length'+('8' if mode=='LV' else '16')
                text=sub(text,m,r'^  reserved '+str(num)+';.*$',
                         '  '+before+' length_of_'+f.name+' = '+str(num)+';')
                assert m.fields[-1]==f
                plan['restored'][key(f)]=mode
    assert len(plan['outer'])==11 and len(plan['restored'])==1
    for m in types.values():
        for f in m.fields:
            family,bits=role(f)
            if not family:
                continue
            opts=f.GetOptions()
            if family=='Count':
                target=next(z for z in m.fields[f.index+1:] if z.is_repeated)
                guard=opts.HasExtension(o.C)
                kind=('conditional' if guard else 'separated' if target.index!=f.index+1 else
                      'packed' if bits%8 else 'adjacent')
                actions[f]=(kind,key(target))
                plan['count'][key(f)]=[key(target),bits,kind,f.message_type.name]
                if guard and target.index==f.index+1 and not target.GetOptions().ListFields():
                    groups[f.message_type,target.message_type].append((f,target))
            elif bits not in (8,16):
                actions[f]=('special-width','')
            elif (family=='ItemLength' and opts.HasExtension(o.C) and
                  m.fields[f.index+1].type==f.TYPE_BYTES and m.fields[f.index+1].GetOptions().HasExtension(o.C)):
                # Only the two pairs cross-checked against 9.11.3.94.
                # Identical option spelling alone does not prove shared guards.
                value=m.fields[f.index+1]
                assert bits==8
                text=sub(text,m,r'^  \w+ '+f.name+r' = .*=='ItemLength' or (f.index and m.fields[f.index+1].GetOptions().HasExtension(o.C)):
                actions[f]=('independent-presence','')
            elif f.index:
                actions[f]=('partial-suffix','')
            elif refs[m] and all(r.is_repeated and r.file==ie.DESCRIPTOR for r in refs[m]):
                mode='LV' if bits==8 else 'LV_E'
                text=sub(text,m,r'^  \w+ '+f.name+r' = 1;.*$', '  reserved 1;')
                for r in refs[m]:
                    text=annotate(text,r,mode)
                    plan['item'][key(r)]=[key(f),mode]
                actions[f]=('item',' '.join(key(r) for r in refs[m]))
            else:
                actions[f]=('shared-singular',' '.join(key(r) for r in refs[m]))
    # Erase value-only LV wrappers used by lists. Do not absorb tagged wrappers.
    for m in types.values():
        if len(m.fields)!=1 or not any(r.is_repeated for r in refs[m]):
            continue
        inner,=m.fields
        if inner.is_repeated or fmt(inner) not in ('LV','LV_E'):
            continue
        assert all(r.file==ie.DESCRIPTOR for r in refs[m])
        b=block(text,m)
        if inner.GetOptions().HasExtension(ie.CONSTRAINT):
            # A separate two-component product preserves the original restricted
            # domain once for both uses. Check this projection against the old PB.
            c=inner.GetOptions().Extensions[ie.CONSTRAINT]
            clause,=c.with_components
            (_,absent),=clause.absent.ListFields()
            assert absent.DESCRIPTOR==inner.message_type and not clause.HasField('present')
            forbidden={f.number for f,_ in absent.ListFields()}
            allowed=[f for f in inner.message_type.fields if f.number not in forbidden]
            assert len(allowed)==2 and len(forbidden)==2
            name=m.name.removesuffix('Value')
            body=block(src,inner.message_type).splitlines()
            keep=[next(l for l in body if l.startswith('  '+z.message_type.name+' '+z.name+' = ')) for z in allowed]
            text=text.replace(b,'message '+name+' {'+chr(10)+chr(10).join(keep)+'\n}\n')
            plan['restricted']=[m.name,name,sorted(forbidden)]
        else:
            name=inner.message_type.name if inner.message_type else 'bytes'
            assert inner.message_type or inner.type==inner.TYPE_BYTES
            text=text.replace(b+'\n','')
            plan['removed'].append(m.name)
        for r in refs[m]:
            text=annotate(text,r,fmt(inner),name)
            plan['item' if r.is_repeated else 'single'][key(r)]=[key(inner),fmt(inner)]
    assert len(plan['conditional_lv'])==2
    counts=Counter(k for k,_ in actions.values())
    assert len(actions)==67 and len(plan['count'])==32 and len(plan['single'])==6
    assert counts['item']==18 and len(plan['item'])==25,counts
    with (out/'positions.csv').open('w',newline='') as fp:
        w=csv.writer(fp)
        w.writerow(['owner.field','type','role','bits','action','targets'])
        for f,(action,target) in actions.items():
            w.writerow([key(f),f.message_type.name,*role(f),action,target])
    # Optional contrast only. Factor identical adjacent conditional count+list pairs.
    group,=[g for g in groups.values() if len(g)>1]
    assert len(group)==4
    first,row=group[0]
    name=row.message_type.name+'List'
    assert name not in types
    extra='message '+name+' {\n  '+first.message_type.name+' count = 1;\n  repeated '+row.message_type.name+' ranges = 2;\n}\n\n'
    shared=text.replace('message '+first.containing_type.name+' {',extra+'message '+first.containing_type.name+' {')
    plan['factored']=[]
    for prefix,r in group:
        m=prefix.containing_type
        num=1+max(x.number for x in m.fields)+sum(k.split('.')[0]==m.name for k in plan['factored'])
        shared=sub(shared,m,r'^  \w+ '+prefix.name+r' = .*;\n  repeated \w+ '+r.name+r' = .*;$',
                   '  reserved '+str(prefix.number)+', '+str(r.number)+';\n  '+name+' '+r.name+' = '+str(num)+' [(C) = {}];')
        plan['factored'].append(key(r))
    plan['classes']=dict(counts)
    print('List scope classes',counts,plan['removed'],plan['factored'],flush=True)
    return plan,text,shared


def build(name,body):
    work=out/name/'source'
    work.mkdir(parents=True)
    (work.parent/'bindings').mkdir()
    inputs=sorted((old/'source').glob('*.proto'))
    for p in inputs:
        (work/p.name).write_text(body if p.name=='nas_ies.proto' else p.read_text())
    subprocess.run(['protoc','-I.',sys.argv[2],'--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    '--python_out=../bindings','--pyi_out=../bindings',*[p.name for p in inputs]],cwd=work,check=True)
    return [sum(p.stat().st_size for p in work.glob('*.proto')),(work.parent/'bindings'/'nas.pb').stat().st_size]


if __name__=='__main__':
    plan,direct,shared=prepare()
    plan['bytes']={k:build(k,v) for k,v in [('direct',direct),('shared',shared)]}
    print('List scope costs',plan['bytes'],flush=True)
    (out/'plan.json').write_text(json.dumps(plan,indent=2))
    for variant in ('direct','shared'):
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('list_probe.py')),str(out/variant),
                        str(base/'trials'/'extent'/'F')],check=True,timeout=120)
, '  reserved '+str(f.number)+';')
                text=annotate(text,value,'LV')
                plan['conditional_lv'][key(f)]=key(value)
                actions[f]=('verified-conditional-pair',key(value))
            elif opts.ListFields() or family=='ItemLength' or (f.index and m.fields[f.index+1].GetOptions().HasExtension(o.C)):
                actions[f]=('independent-presence','')
            elif f.index:
                actions[f]=('partial-suffix','')
            elif refs[m] and all(r.is_repeated and r.file==ie.DESCRIPTOR for r in refs[m]):
                mode='LV' if bits==8 else 'LV_E'
                text=sub(text,m,r'^  \w+ '+f.name+r' = 1;.*$', '  reserved 1;')
                for r in refs[m]:
                    text=annotate(text,r,mode)
                    plan['item'][key(r)]=[key(f),mode]
                actions[f]=('item',' '.join(key(r) for r in refs[m]))
            else:
                actions[f]=('shared-singular',' '.join(key(r) for r in refs[m]))
    # Erase value-only LV wrappers used by lists. Do not absorb tagged wrappers.
    for m in types.values():
        if len(m.fields)!=1 or not any(r.is_repeated for r in refs[m]):
            continue
        inner,=m.fields
        if inner.is_repeated or fmt(inner) not in ('LV','LV_E'):
            continue
        assert all(r.file==ie.DESCRIPTOR for r in refs[m])
        b=block(text,m)
        if inner.GetOptions().HasExtension(ie.CONSTRAINT):
            # A separate two-component product preserves the original restricted
            # domain once for both uses. Check this projection against the old PB.
            c=inner.GetOptions().Extensions[ie.CONSTRAINT]
            clause,=c.with_components
            (_,absent),=clause.absent.ListFields()
            assert absent.DESCRIPTOR==inner.message_type and not clause.HasField('present')
            forbidden={f.number for f,_ in absent.ListFields()}
            allowed=[f for f in inner.message_type.fields if f.number not in forbidden]
            assert len(allowed)==2 and len(forbidden)==2
            name=m.name.removesuffix('Value')
            body=block(src,inner.message_type).splitlines()
            keep=[next(l for l in body if l.startswith('  '+z.message_type.name+' '+z.name+' = ')) for z in allowed]
            text=text.replace(b,'message '+name+' {'+chr(10)+chr(10).join(keep)+'\n}\n')
            plan['restricted']=[m.name,name,sorted(forbidden)]
        else:
            name=inner.message_type.name if inner.message_type else 'bytes'
            assert inner.message_type or inner.type==inner.TYPE_BYTES
            text=text.replace(b+'\n','')
            plan['removed'].append(m.name)
        for r in refs[m]:
            text=annotate(text,r,fmt(inner),name)
            plan['item' if r.is_repeated else 'single'][key(r)]=[key(inner),fmt(inner)]
    counts=Counter(k for k,_ in actions.values())
    assert len(actions)==67 and len(plan['count'])==32 and len(plan['single'])==6
    assert counts['item']==18 and len(plan['item'])==25,counts
    with (out/'positions.csv').open('w',newline='') as fp:
        w=csv.writer(fp)
        w.writerow(['owner.field','type','role','bits','action','targets'])
        for f,(action,target) in actions.items():
            w.writerow([key(f),f.message_type.name,*role(f),action,target])
    # Optional contrast only. Factor identical adjacent conditional count+list pairs.
    group,=[g for g in groups.values() if len(g)>1]
    assert len(group)==4
    first,row=group[0]
    name=row.message_type.name+'List'
    assert name not in types
    extra='message '+name+' {\n  '+first.message_type.name+' count = 1;\n  repeated '+row.message_type.name+' ranges = 2;\n}\n\n'
    shared=text.replace('message '+first.containing_type.name+' {',extra+'message '+first.containing_type.name+' {')
    plan['factored']=[]
    for prefix,r in group:
        m=prefix.containing_type
        num=1+max(x.number for x in m.fields)+sum(k.split('.')[0]==m.name for k in plan['factored'])
        shared=sub(shared,m,r'^  \w+ '+prefix.name+r' = .*;\n  repeated \w+ '+r.name+r' = .*;$',
                   '  reserved '+str(prefix.number)+', '+str(r.number)+';\n  '+name+' '+r.name+' = '+str(num)+' [(C) = {}];')
        plan['factored'].append(key(r))
    plan['classes']=dict(counts)
    print('List scope classes',counts,plan['removed'],plan['factored'],flush=True)
    return plan,text,shared


def build(name,body):
    work=out/name/'source'
    work.mkdir(parents=True)
    (work.parent/'bindings').mkdir()
    inputs=sorted((old/'source').glob('*.proto'))
    for p in inputs:
        (work/p.name).write_text(body if p.name=='nas_ies.proto' else p.read_text())
    subprocess.run(['protoc','-I.',sys.argv[2],'--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    '--python_out=../bindings','--pyi_out=../bindings',*[p.name for p in inputs]],cwd=work,check=True)
    return [sum(p.stat().st_size for p in work.glob('*.proto')),(work.parent/'bindings'/'nas.pb').stat().st_size]


if __name__=='__main__':
    plan,direct,shared=prepare()
    plan['bytes']={k:build(k,v) for k,v in [('direct',direct),('shared',shared)]}
    print('List scope costs',plan['bytes'],flush=True)
    (out/'plan.json').write_text(json.dumps(plan,indent=2))
    for variant in ('direct','shared'):
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('list_probe.py')),str(out/variant),
                        str(base/'trials'/'extent'/'F')],check=True,timeout=120)
