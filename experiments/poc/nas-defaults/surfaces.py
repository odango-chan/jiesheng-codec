"""From repo root: /usr/bin/python3 experiments/poc/nas-defaults/surfaces.py output_dir
The output directory must not exist. Each version has its own descriptor pool.
"""
import ast, csv, json, re, shutil, sys, subprocess, statistics
from pathlib import Path
from collections import Counter
import compare as base

forms='V TV TV4 LV LV_E TLV TLV_E'.split()
def prelude(k):
    s=(base.HERE/'nas_compact.proto').read_text()
    slot,ex=s.split('extend google.protobuf.FieldOptions {')
    ex,suffix=ex.split('}',1)
    params=re.findall(r'^  optional (\S+) (\w+) = (\d+);',slot,re.M)[1:]
    def typ(t):
        return 'Slot.'+t if t in ['Role','Multiplicity','Source'] else t
    if k=='A': return s
    if k=='B':
        slot=slot.split('  optional Form')[0]+'}\n'
        for name in ['Body','Tagged']:
            slot+='message '+name+' {\n'+''.join(f'  optional {typ(t)} {n} = {i};\n' for t,n,i in params if name=='Tagged' or n!='iei')+'}\n'
        slot+='message Framing {\n  oneof kind {\n'
        for i,f in enumerate(['INNER']+forms,1):
            slot+='    '+('Tagged' if f.startswith('T') else 'Body')+f' {f} = {i};\n'
        slot+='  }\n}\n'
        return slot+'extend google.protobuf.FieldOptions {'+ex.replace('Slot','Framing').replace('Framing F =','Body F =')+'}'+suffix
    slot=slot.split('  optional Form')[0].replace('TLV_E = 7;', 'TLV_E = 7; INNER = 8;')+'}\n'
    return slot+'extend google.protobuf.FieldOptions {\n'+''.join(f'  optional Slot.Form {m} = {58001+i};\n' for i,m in enumerate('MCO'))+''.join(f'  optional {typ(t)} {n.upper()} = {58100+int(i)};\n' for t,n,i in params)+'}'+suffix

def lower(d,k):
    x=re.fullmatch(r'(.*) \[\(NAS\.([MCOF])\) = \{(.*)\}\];',d)
    if not x or k=='A': return d
    head,m,raw=x.groups()
    ps=re.findall(r'(\w+): ("(?:\\.|[^"\\])*"|[^\s]+)',raw)
    assert ' '.join(a+': '+b for a,b in ps)==raw.strip() and len(dict(ps))==len(ps)
    p=dict(ps)
    f=p.pop('form','INNER')
    if k=='B':
        path='(NAS.'+m+')'
        if m!='F': path+='.'+f
        if m=='F' and len(p)==1:
            name,v=p.popitem()
            return head+' ['+path+'.'+name+' = '+v+'];'
        return head+' ['+path+' = {'+(' '+' '.join(a+': '+b for a,b in p.items())+' ' if p else '')+'}];'
    items=[] if m=='F' else ['(NAS.'+m+') = '+f]
    return head+' ['+', '.join(items+['(NAS.'+a.upper()+') = '+b for a,b in p.items()])+'];'

def extract(k,opts,c):
    found=[(d.name,v) for d,v in opts.ListFields() if d.is_extension]
    if not found: return '',{}
    if k=='C':
        p={n.lower():v for n,v in found if len(n)>1}
        modes=[(n,v) for n,v in found if len(n)==1]
        assert len(modes)<=1
        m,f=modes[0] if modes else ('F',c.Slot.INNER)
        if f!=c.Slot.INNER: p['form']=f
        return m,p
    assert len(found)==1
    m,v=found[0]
    if k=='B' and m!='F':
        kind=v.WhichOneof('kind')
        assert kind
        p={d.name:x for d,x in getattr(v,kind).ListFields()}
        if kind!='INNER': p['form']=c.Slot.Form.Value(kind)
    else: p={d.name:x for d,x in v.ListFields()}
    return m,p

def runner(out,k):
    base.inspect(out,k!='R',lambda opts,c: extract(k,opts,c))

def negatives(path,k):
    valid='uint32 test = 1 [(NAS.O) = { form: TLV iei: 33 }];'
    good=lower(valid,k)
    loc='(NAS.IEI) = ' if k=='C' else 'iei: '
    bad={'type':good.replace('uint32','Missing'), 'tag':good.replace('= 1 [','= 0 ['),
         'extension':good.replace('NAS.O','NAS.X'),'format':good.replace('TLV','TLX'),
         'property':good.replace('iei','iix').replace('IEI','IIX'),
         'numeric':good.replace('33','"oops"'),'duplicate':good.replace('33','33'+(', ' if k=='C' else ' ')+loc+'34'),
         'untagged':good.replace('TLV','LV'),'missing':lower(valid.replace(' iei: 33',''),k),
         'overflow':good.replace('33','256'),'roles':good.replace('];',', '+lower(valid.replace('NAS.O','NAS.M').replace('TLV iei: 33','LV'),k).split('[')[1]),
         'width':lower('uint32 test = 1 [(NAS.F) = { bits: 0 }];',k)}
    bad['two_forms']={'A':'uint32 test = 1 [(NAS.O) = { form: TLV form: TV iei: 33 }];','B':'uint32 test = 1 [(NAS.O).TLV = { iei: 33 }, (NAS.O).TV = { iei: 33 }];','C':'uint32 test = 1 [(NAS.O) = TLV, (NAS.O) = TV, (NAS.IEI) = 33];'}[k]
    for name,d in dict(control=good,**bad).items():
        (path/'mut.proto').write_text('syntax="proto3";\nimport "nas_compact.proto";\nmessage T {\n'+d+'\n}\n')
        r=subprocess.run(['protoc','-I.','-I..','-I/usr/include','--descriptor_set_out=/dev/null','mut.proto'],cwd=path,capture_output=True,text=True)
        assert name!='control' or not r.returncode,(d,r.stderr,prelude(k))
        if name=='control': continue
        msg=next((s for s in r.stderr.splitlines() if s.startswith('mut.proto:')),'')
        if name=='two_forms' and k=='B' and not r.returncode:
            subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out=../gen','nascodec/v1/nas_options.proto','nas_compact.proto','mut.proto'],cwd=path,check=True)
            subprocess.run([sys.executable,'-c','import mut_pb2 as m,nas_compact_pb2 as c; print("RETAINED",m.T.DESCRIPTOR.fields[0].GetOptions().Extensions[c.O].WhichOneof("kind"))'],cwd=path.parent/'gen',check=True)
        print('NEG',k,name,r.returncode,msg[:220])
        yield (k,name,d,r.returncode,msg)
    (path/'mut.proto').unlink()

def metrics(k,rows,path):
    lines=[r['decl'] for r in rows]
    lens=sorted(map(len,lines))
    print('SIZE',k,sum(lens),statistics.median(lens),lens[1833],max(lens),sum(n>100 for n in lens),sum(n>120 for n in lens),sum(d.count('(NAS.') for d in lines),sum(d.count('(NAS.')>1 for d in lines),sum(len(re.findall(r'"[^"]*"|\w+|[^\s]',d)) for d in lines),sum(p.stat().st_size for p in path.glob('*.proto')),(path/'nas_compact.proto').stat().st_size)
    for t in ['framed','other']:
        print('PART',k,t,sum(len(r['decl']) for r,o in zip(rows,original) if ('form:' in o['decl'])==(t=='framed')))

def main(target):
    target.mkdir()
    results=[]; stubs=[]; errors=[]; variants=[]
    for k in 'RABC':
        path=target/k
        shutil.copytree('examples/NAS',path)
        root=path/'schema'
        out=path/'gen'
        out.mkdir()
        if k!='R':
            base.fields=[dict(r,decl=lower(r['decl'],k)) for r in original]
            base.lookup={(r['owner'],r['field']):r for r in base.fields}
            variants.append([r['decl'] for r in base.fields])
            base.prepare(root)
            (root/'nas_compact.proto').write_text(prelude(k))
            metrics(k,base.fields,root)
            errors.extend(negatives(root,k))
        inputs=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
        subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
            '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*inputs],cwd=root,check=True)
        subprocess.run([sys.executable,__file__,str(out),k],check=True)
        results.append(json.loads((out/'result.json').read_text()))
        stub={}
        for n in base.files:
            fp=out/(n[:-6]+'_pb2.pyi')
            for m in ast.parse(fp.read_text()).body:
                if isinstance(m,ast.ClassDef): stub[n,m.name]=ast.dump(m)
        stubs.append(stub)
        print('STUB',k,len(stub),sum(v!=stub.get(n) for n,v in stubs[0].items()),(out/'all.pb').stat().st_size)
        assert len(stub)>=461 and stubs[0]==stub
        for label,a,b in zip(['class','api','shape','meta','site'],results[0],results[-1]):
            assert a==b,(k,label)
        if k!='R': base.boundaries(results[0][-1],results[-1][-1])
    with (target/'errors.csv').open('w') as f:
        w=csv.writer(f);w.writerow(['variant','mutation','declaration','protoc_status','first_message']);w.writerows(errors)
    with (target/'forms.csv').open('w') as f:
        w=csv.writer(f);w.writerow(['owner','field','tag','A','B','C'])
        for r,a,b,c in zip(original,*variants): w.writerow([r['owner'],r['field'],r['tag'],a,b,c])
    base.host_negative(target)
    print('PASS R A B C')
original=base.fields
if __name__=='__main__':
    if len(sys.argv)>2: runner(Path(sys.argv[1]),sys.argv[2])
    else: main(Path(sys.argv[1]).resolve())
