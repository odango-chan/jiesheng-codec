"""Isolated #68 experiment. Read the compiled direct closure, never the runtime."""
import csv
import json
import re
import subprocess
import sys
from collections import Counter, defaultdict
from pathlib import Path

base=Path(sys.argv[1])
old=base/'trials'/'list-scope'/'direct'
out=base/'trials'/'combined'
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


import shutil
from google.protobuf import descriptor_pb2 as pb

core=Path('examples/NAS/core/options.proto')
previous=json.loads((old.parent/'plan.json').read_text())
shutil.copyfile(old.parent/'plan.json',out/'plan.json')
business=[m for m in types.values() if not m.extension_ranges and m.name!='Constraint']
lookup={key(f):f for m in business for f in m.fields}


def guard(f):
    return next((x.name for x in (o.C,o.O,o.M) if f.GetOptions().HasExtension(x)),'')


def item_type(f):
    if f.message_type:
        return f.message_type.name
    assert f.type==f.TYPE_BYTES
    return 'bytes'


def replace_field(text,f,new):
    return sub(text,f.containing_type,r'^ +(?:repeated )?[\w.]+ '+f.name+' = '+str(f.number)+r'\b[^;]*;[^\n]*$',
               lambda match:('    ' if f.containing_oneof else '  ')+new)


def remove(text,f):
    return replace_field(text,f,'reserved '+str(f.number)+';')


def compile_variant(name,text):
    dest=out/name
    work=dest/'source'
    (work/'core').mkdir(parents=True)
    (dest/'bindings').mkdir()
    shutil.copyfile(core,work/'core/options.proto')
    names=['core/options.proto']
    for p in sorted((old/'source').glob('*.proto')):
        names.append(p.name)
        (work/p.name).write_text(text if p.name=='nas_ies.proto' else p.read_text())
    subprocess.run(['protoc','-I.',sys.argv[2],'--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    '--python_out=../bindings','--pyi_out=../bindings',*names],cwd=work,check=True)
    return [sum((work/n).stat().st_size for n in names[1:]),core.stat().st_size,
            (dest/'bindings'/'nas.pb').stat().st_size]


def plan_variant(mode):
    compact=mode=='compact'
    text=src.replace('import "nas_numbers.proto";','import "nas_numbers.proto";\nimport "core/options.proto";')
    counters={}
    frames={}
    markers={}
    reduce={}
    single={}
    transfers={}
    audit={}
    wrappers={}
    many={}
    for m in business:
        for f in m.fields:
            kind,bits=role(f)
            if not kind:
                continue
            role_c=guard(f)
            after=m.fields[f.index+1:]
            if kind=='Count':
                r=next(z for z in after if z.is_repeated)
                size=f.message_type.enum_types_by_name.get('Size')
                minimum=size.values_by_name['MIN'].number if size else 0
                if r.index!=f.index+1:
                    action='retain intervening field'
                elif role_c and not compact:
                    action='retain separate condition'
                else:
                    action='COUNT'
                    counters[r]=(bits,minimum,role_c)
            elif kind=='Length' and len(after)==1 and after[0].is_repeated and not role_c:
                r=after[0]
                frames[r]=bits
                action='FRAME'
            elif compact and kind=='Length' and bits in (8,16) and f.index==0 and not role_c and refs[m] and all(
                    not z.is_repeated and z.file==ie.DESCRIPTOR and not fmt(z) for z in refs[m]):
                action='singular LV'
                for z in refs[m]:
                    transfers[z]='LV' if bits==8 else 'LV_E'
            else:
                action=('retain guard' if role_c else 'retain packed' if bits==4 else
                        'retain wide item' if bits==24 else 'retain suffix' if f.index else 'retain shared or guarded')
            audit[key(f)]=[kind,bits,action]
            if not action.startswith('retain'):
                markers[f]=action
    assert len(audit)==48 and len(counters)==(31 if compact else 26)
    assert len(frames)==2
    # Consider all direct list wrappers, including products with an owned prefix.
    for m in business:
        value=[f for f in m.fields if not role(f)[0]]
        if len(value)!=1:
            continue
        r,=value
        if not r.is_repeated and not (fmt(r) in ('LV','LV_E') and len(m.fields)==1):
            continue
        uses=refs[m]
        why=''
        if m.GetOptions().ListFields() or m.oneofs or m.enum_types or not uses or any(z.file!=ie.DESCRIPTOR for z in uses):
            why='type metadata, root or choice'
        elif any(role(f)[0] and f not in markers for f in m.fields):
            why='independent prefix'
        elif any(z.is_repeated or (r.is_repeated and z.containing_oneof) for z in uses):
            why='repeated of repeated or repeated in oneof'
        elif any(fmt(z) not in ('','LV','LV_E') for z in uses):
            why='other format'
        elif r.is_repeated and len(uses)>1:
            why='avoid copying prefix'
        elif r.is_repeated and any(guard(z) in ('C','O') for z in uses) and not compact:
            why='preserve presence'
        elif r.is_repeated and r not in counters and r not in frames and not all(fmt(z) for z in uses):
            why='no local termination'
        elif not r.is_repeated and any(fmt(z) for z in uses):
            why='two scalar frames'
        elif not r.is_repeated and guard(r)!='M':
            why='independent presence'
        if not why:
            if r.is_repeated:
                z,=uses
                if fmt(z):
                    assert r not in frames and r not in counters
                    frames[r]={'LV':8,'LV_E':16}[fmt(z)]
                reduce[r]=z
            else:
                for z in uses:
                    single[z]=r
        wrappers[m.name]=[why or ('flatten list' if r.is_repeated else 'flatten value'),[key(z) for z in uses]]
    for f in markers:
        text=remove(text,f)
    for r in set(counters)|set(frames):
        z=reduce.get(r,r)
        c,b=0,frames.get(r,0)
        attrs=[]
        lower=0
        cond=guard(z) or guard(r)
        if r in counters:
            c,lower,from_count=counters[r]
            cond=from_count or cond
        assert not (b and c)
        if fmt(r) or cond:
            attrs.append('('+(cond or 'M')+') = {'+('format: '+fmt(r) if fmt(r) else '')+'}')
        if b:
            attrs.append('(codec.FRAME) = {PREFIX_BITS: '+str(b)+'}')
        has_size=r.GetOptions().HasExtension(ie.CONSTRAINT)
        if has_size:
            value=r.GetOptions().Extensions[ie.CONSTRAINT]
            interval,=value.size.range
            assert interval.min>=lower and interval.HasField('max')
            attrs.append('(CONSTRAINT) = {size: {range: {min: '+str(interval.min)+' max: '+str(interval.max)+'}}}')
        term='END: true' if b else 'COUNT: {PREFIX_BITS: '+str(c)+'}'
        if lower and not has_size:
            term+=' SIZE: {RANGE: {MIN: '+str(lower)+'}}'
        attrs.append('(codec.SEQUENCE_OF) = {'+term+'}')
        new='repeated '+item_type(r)+' '+z.name+' = '+str(z.number)+' ['+', '.join(attrs)+'];'
        text=replace_field(text,z,new)
        many[key(z)]=[key(r),b,c,lower,fmt(r),cond]
    for z in list(single)+list(transfers):
        inner=single.get(z)
        typ=item_type(inner or z)
        code=fmt(inner) if inner else transfers[z]
        opts=' [('+ (guard(z) or 'M') +') = {format: '+code+'}];'
        text=replace_field(text,z,typ+' '+z.name+' = '+str(z.number)+opts)
    dropped={r.containing_type for r in list(reduce)+list(single.values())}
    for m in dropped:
        text=text.replace(block(text,m),'')
    info=dict(many=many,markers=audit,wrappers=wrappers,dropped=sorted(m.name for m in dropped),
              single={key(z):[key(r),fmt(r)] for z,r in single.items()},
              transfer={key(z):code for z,code in transfers.items()})
    info['old_widths']={}
    for dest,(source,b,*_) in many.items():
        if b:
            r=lookup[source]
            if r.index>0 and role(r.containing_type.fields[r.index-1])[0]=='Length':
                prior=r.containing_type.fields[r.index-1]
                assert source==dest or not fmt(lookup[dest])
                physical=role(prior)[1]
            else:
                assert dest!=source
                physical={'LV':8,'LV_E':16}[fmt(lookup[dest])]
            info['old_widths'][dest]=[physical,fmt(r)]
    info['cost']=compile_variant(mode,text)
    print('Combined',mode,'cost',info['cost'],'lists',len(reduce),'values',len(single),'dropped',info['dropped'],flush=True)
    return info


def controls():
    # No fields in the candidates depend on this synthetic test file.
    d=out/'controls'
    d.mkdir()
    pre='edition = "2023";\npackage nas.study;\nimport "nas_options.proto";\nimport "core/options.proto";\n'
    head='message Example { repeated bytes values = 1 ['
    tail=']; }\n'
    controls=[
        '(M) = {format: LV format: LV}',
        '(M) = {format: LV sequence_of: {format: LV}}',
        '(codec.SEQUENCE_OF) = {END:true COUNT:{PREFIX_BITS:8}}',
        '(M) = {format:LV}, (codec.FRAME) = {PREFIX_BITS:8}, (codec.SEQUENCE_OF) = {COUNT:{PREFIX_BITS:8}}']
    results=[]
    for i,opts in enumerate(controls):
        file=d/'example.proto'
        file.write_text(pre+head+opts+tail)
        run=subprocess.run(['protoc','-I'+str(d),'-I'+str(out/'scoped'/'source'),sys.argv[2],
                            '--descriptor_set_out='+str(d/'test.pb'),str(file)],capture_output=True,text=True)
        results.append([opts,run.returncode,run.stderr])
        assert (run.returncode==0)==(i==3),results
    print('Combined native controls',[(x[1],x[2][:120]) for x in results],flush=True)
    (d/'compilation.json').write_text(json.dumps(results,indent=2))


if __name__=='__main__':
    variants={name:plan_variant(name) for name in ['scoped','compact']}
    controls()
    for table in ('markers','wrappers','many'):
        with (out/(table+'.csv')).open('w',newline='') as fp:
            w=csv.writer(fp)
            w.writerow(['direct or candidate site','scoped','compact'])
            for k in sorted(set().union(*(v[table] for v in variants.values()))):
                w.writerow([k,*[json.dumps(v[table].get(k)) for v in variants.values()]])
    (out/'index.json').write_text(json.dumps(variants,indent=2))
    for name in variants:
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('combined_probe.py')),str(out/name),
                        str(base/'trials'/'extent'/'F')],check=True,timeout=100)
