"""Audit only. No generated rule tables. Author examples are literal Protobuf in the review."""
import json
import re
import sys
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory
from collections import Counter
import protobuf_author as b
from protobuf_author import root,opt
from without_send import reference,boundaries

target=root/'trials'/'inline'
doc=Path('examples/NAS-Protobuf/inline-example.md').read_text()
declaration,replacements,positions=re.findall(r'^~~~protobuf\n(.*?)\n~~~',doc,re.M|re.S)

def author():
    for name in ('source','review','bindings'):
        (target/name).mkdir(parents=True,exist_ok=True)
    src=target/'source'
    for file in (root/'trials'/'declarative'/'source').glob('*.proto'):
        if file.name=='contract.proto':
            continue
        text=file.read_text()
        if file.name=='nas_options.proto':
            text=text.split('message ValueRange {')[0]+declaration+'\n'
            text=text.replace('import "google/protobuf/descriptor.proto";',
                              'import "google/protobuf/descriptor.proto";\nimport "nas_types.proto";')
            text=text.replace('message Occurrence {','message Occurrence {\n  ComponentConstraint subtype = 49;')
            text=text.replace('string list_member = 45;','reserved 45;')
        if file.name=='nas_ies.proto':
            for block in replacements.split('\n\n'):
                name=block.split()[1]
                text,n=re.subn(r'(?ms)^message '+re.escape(name)+r' \{.*?^\}',lambda m:block,text)
                assert n==1
        if file.name=='nas.proto':
            for partial in positions.split('\n\n'):
                name=partial.split()[1]
                old,=re.findall(r'(?ms)^message '+re.escape(name)+r' \{.*?^\}',text)
                changed=old
                for field in partial.splitlines()[1:-1]:
                    head=field.split(' [')[0]
                    changed,n=re.subn(r'(?m)^'+re.escape(head)+r' \[.*re.findall(r'^```protobuf\n(.*?)\n```',doc,re.M|re.S)
    assert excerpt in (src/'nas.proto').read_text()
    files=sorted(p.name for p in src.glob('*.proto'))
    subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings','--pyi_out=../bindings',
                    '--include_imports','--descriptor_set_out=../bindings/nas.pb',*files],cwd=src,check=True)
    print('Candidate source',sum(p.stat().st_size for p in src.glob('*.proto')),
          'descriptor',(target/'bindings'/'nas.pb').stat().st_size,flush=True)

def old_limits():
    result={}
    for name in b.roots:
        for f in b.all_types[name].fields:
            opts=f.GetOptions()
            a,=[opts.Extensions[e] for e in (opt.M,opt.O,opt.C) if opts.HasExtension(e)]
            if a.HasField('value_min_octets') or a.HasField('value_max_octets'):
                result[f.full_name]=[[a.value_min_octets,a.value_max_octets
                                     if a.HasField('value_max_octets') else 2**64-1]]
    return result

def compare_shapes():
    from google.protobuf.descriptor_pb2 import FileDescriptorSet
    from option_navigation import navigate
    def shape(folder):
        ds=FileDescriptorSet.FromString((folder/'bindings'/'nas.pb').read_bytes())
        rows={}
        for fd in ds.file:
            if fd.name not in ('nas.proto','nas_ies.proto'):
                continue
            for m in fd.message_type:
                for f in m.field:
                    f.ClearField('options')
                rows[m.name]=(tuple(r.SerializeToString() for r in m.oneof_decl),
                              tuple(r.SerializeToString() for r in m.field))
        return rows
    old,new=shape(root),shape(target)
    assert old==new
    hits=navigate(target)
    assert all(hits[:12]) and hits[12:]==[False,False]
    print('Business shapes',len(new),sum(len(t) for _,t in new.values()),flush=True)

def main():
    author()
    compare_shapes()
    samples,expected,original_sites=reference()
    bounds,policy=boundaries()
    examples=json.loads((root/'trials'/'without-send'/'review'/'examples.json').read_text())
    with TemporaryDirectory() as temp:
        file=Path(temp)/'data.json'
        file.write_text(json.dumps([samples,bounds,[e['input'] for e in examples]]))
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('inline_probe.py')),
                        str(target),str(file)],check=True,timeout=90)
        observed,result,limits,active,messages,ie=json.loads((file.parent/'actual.json').read_text())
        assert messages==[e['output'] for e in examples]
        assert len(ie)==178
        for k,pairs in ie.items():
            m=b.all_types[k].GetOptions().Extensions[opt.IE]
            assert pairs==[[m.value_min_octets,m.value_max_octets]]
        # Change only the literal singleton values in a separate synthetic PB copy.
        # No new API, rule names, expected outcomes or dispatcher for the worker.
        import shutil
        mutant=Path(temp)/'mutant'
        shutil.copytree(target,mutant)
        p=mutant/'source'/'nas_options.proto'
        contract=p.read_text()
        files=sorted(x.name for x in p.parent.glob('*.proto'))
        altered,n=re.subn(r'value: \{single_value: (\d+)\}',
                          lambda x:'value: {single_value: '+str(int(x[1])^1)+'}',p.read_text())
        assert n>0
        p.write_text(altered)
        subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings',*files],
                       cwd=p.parent,check=True)
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('inline_probe.py')),
                        str(mutant),str(file)],check=True,timeout=90)
        perturbed,z,ls,ac,other,meta=json.loads((file.parent/'actual.json').read_text())
        assert z==result and ls==limits and set(ac)==set(active) and meta==ie
        assert len(perturbed)==len(observed)
        diff=sum(x[0]!=y[0] for x,y in zip(observed,perturbed))
        changes=sum(x!=y for x,y in zip(other,messages))
        assert diff and changes
        for (_,x),(_,y) in zip(observed,perturbed):
            assert (x is None and y is None) or x[1:]==y[1:]
        print('Changed declarations, checks, plain outputs',n,diff,changes,flush=True)
        (target/'review'/'plain.json').write_text(json.dumps(
            dict(inputs=[e['input'] for e in examples],outputs=messages,mutant=other,
                 edited=n,changed=diff),indent=2))
        # Move the constrained component one octet later without changing its
        # type, predicate or the interpreter. This detects a fixed offset shortcut.
        shifted,n=re.subn(r'(?m)^(  UInt8 \w+ = 1 \[\(CONSTRAINT\))',
                          r'  UInt8 padding = 999;\n\1',contract)
        assert n==1
        p.write_text(shifted)
        subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings',*files],
                       cwd=p.parent,check=True)
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('inline_probe.py')),
                        str(mutant),str(file)],check=True,timeout=90)
        shifted,z,ls,ac,other,meta=json.loads((file.parent/'actual.json').read_text())
        assert z==result and ls==limits and set(ac)==set(active) and meta==ie
        delta=sum(x[0]!=y[0] for x,y in zip(observed,shifted))
        assert delta and other!=messages
        assert all((x is None and y is None) or x[1:]==y[1:]
                   for (_,x),(_,y) in zip(observed,shifted))
        print('Moved component, outcomes changed',delta,flush=True)
        p.write_text(contract)
        fields=p.parent/'nas.proto'
        token=re.search(r'(\w+): ABSENT',fields.read_text())[1]
        fields.write_text(fields.read_text().replace(token+': ABSENT','no_such_component: ABSENT',1))
        r=subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings',*files],
                         cwd=p.parent,text=True,capture_output=True)
        assert r.returncode and 'no_such_component' in r.stderr,r.stderr
        shutil.copy(target/'source'/fields.name,fields)
        model=p.parent/'nas_ies.proto'
        data,n=re.subn(r'(?m)^(  \w+ )'+re.escape(token)+r' =',r'\1renamed_component =',model.read_text())
        assert n
        model.write_text(data)
        subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings',*files],
                       cwd=p.parent,check=True)
        r=subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('inline_probe.py')),
                          str(mutant),str(file)],text=True,capture_output=True,timeout=90)
        assert r.returncode and 'KeyError' in r.stderr and token in r.stderr,r.stderr
        print('Unknown token rejected by protoc, renamed target rejected at bind',flush=True)
    assert result==policy and limits==old_limits()
    assert len(expected)==len(observed)
    stats=Counter()
    removed=set(original_sites)-set(active)
    assert len(removed)==4
    for i,(row,before,after) in enumerate(zip(samples,expected,observed)):
        k,num,role,payload,v=row
        f=b.all_types[k].fields_by_number[num]
        if f.full_name in removed:
            # The original single bytes lower bound is now the ordinary V minimum.
            assert v is not None
            minimum=f.GetOptions().Extensions[opt.O].value_min_octets
            assert before[0]==(len(bytes.fromhex(v))>=minimum)
            stats['coalesced']+=1
        else:
            assert before[0]==after[0],(i,k,num)
        assert before[1]==after[1],(i,k,num)
        stats[role]+=1
        if v is not None:
            stats['frames']+=1
            stats['encoded' if before[1][0] is not None else 'rejected']+=1
    stats.update(dict(policy=len(policy),positions=len(limits),bindings=len(active)))
    print('Inline results',dict(stats),flush=True)
    (target/'review'/'results.json').write_text(json.dumps(stats,indent=2))

if __name__=='__main__':
    main()
,lambda m:field,changed)
                    assert n==1 and 'subtype:' in field and '"' not in field
                text=text.replace(old,changed)
        assert not re.search(r'(?m)^\s*(?:service|rpc)\s|\b(?:Originating|SEND|SendCondition|list_member|send_\w+)\b',text)
        (src/file.name).write_text(text)
    assert len(list(src.glob('*.proto')))==5
    excerpt,=re.findall(r'^```protobuf\n(.*?)\n```',doc,re.M|re.S)
    assert excerpt in (src/'nas.proto').read_text()
    files=sorted(p.name for p in src.glob('*.proto'))
    subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings','--pyi_out=../bindings',
                    '--include_imports','--descriptor_set_out=../bindings/nas.pb',*files],cwd=src,check=True)
    print('Candidate source',sum(p.stat().st_size for p in src.glob('*.proto')),
          'descriptor',(target/'bindings'/'nas.pb').stat().st_size,flush=True)

def old_limits():
    result={}
    for name in b.roots:
        for f in b.all_types[name].fields:
            opts=f.GetOptions()
            a,=[opts.Extensions[e] for e in (opt.M,opt.O,opt.C) if opts.HasExtension(e)]
            if a.HasField('value_min_octets') or a.HasField('value_max_octets'):
                result[f.full_name]=[[a.value_min_octets,a.value_max_octets
                                     if a.HasField('value_max_octets') else 2**64-1]]
    return result

def compare_shapes():
    from google.protobuf.descriptor_pb2 import FileDescriptorSet
    from option_navigation import navigate
    def shape(folder):
        ds=FileDescriptorSet.FromString((folder/'bindings'/'nas.pb').read_bytes())
        rows={}
        for fd in ds.file:
            if fd.name not in ('nas.proto','nas_ies.proto'):
                continue
            for m in fd.message_type:
                for f in m.field:
                    f.ClearField('options')
                rows[m.name]=(tuple(r.SerializeToString() for r in m.oneof_decl),
                              tuple(r.SerializeToString() for r in m.field))
        return rows
    old,new=shape(root),shape(target)
    assert old==new
    hits=navigate(target)
    assert all(hits[:12]) and hits[12:]==[False,False]
    print('Business shapes',len(new),sum(len(t) for _,t in new.values()),flush=True)

def main():
    author()
    compare_shapes()
    samples,expected,original_sites=reference()
    bounds,policy=boundaries()
    examples=json.loads((root/'trials'/'without-send'/'review'/'examples.json').read_text())
    with TemporaryDirectory() as temp:
        file=Path(temp)/'data.json'
        file.write_text(json.dumps([samples,bounds,[e['input'] for e in examples]]))
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('inline_probe.py')),
                        str(target),str(file)],check=True,timeout=90)
        observed,result,limits,active,messages,ie=json.loads((file.parent/'actual.json').read_text())
        assert messages==[e['output'] for e in examples]
        assert len(ie)==178
        for k,pairs in ie.items():
            m=b.all_types[k].GetOptions().Extensions[opt.IE]
            assert pairs==[[m.value_min_octets,m.value_max_octets]]
        # Change only the literal singleton values in a separate synthetic PB copy.
        # No new API, rule names, expected outcomes or dispatcher for the worker.
        import shutil
        mutant=Path(temp)/'mutant'
        shutil.copytree(target,mutant)
        p=mutant/'source'/'contract.proto'
        altered,n=re.subn(r'value: \{single_value: (\d+)\}',
                          lambda x:'value: {single_value: '+str(int(x[1])^1)+'}',p.read_text())
        assert n>0
        p.write_text(altered)
        subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings',*files],
                       cwd=p.parent,check=True)
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('inline_probe.py')),
                        str(mutant),str(file)],check=True,timeout=90)
        perturbed,z,ls,ac,other,meta=json.loads((file.parent/'actual.json').read_text())
        assert z==result and ls==limits and set(ac)==set(active) and meta==ie
        assert len(perturbed)==len(observed)
        diff=sum(x[0]!=y[0] for x,y in zip(observed,perturbed))
        changes=sum(x!=y for x,y in zip(other,messages))
        assert diff and changes
        for (_,x),(_,y) in zip(observed,perturbed):
            assert (x is None and y is None) or x[1:]==y[1:]
        print('Changed declarations, checks, plain outputs',n,diff,changes,flush=True)
        (target/'review'/'plain.json').write_text(json.dumps(
            dict(inputs=[e['input'] for e in examples],outputs=messages,mutant=other,
                 edited=n,changed=diff),indent=2))
        # Move the constrained component one octet later without changing its
        # type, predicate or the interpreter. This detects a fixed offset shortcut.
        shifted,n=re.subn(r'(?m)^(  UInt8 \w+ = 1 \[\(CONSTRAINT\))',
                          r'  UInt8 padding = 999;\n\1',contract)
        assert n==1
        p.write_text(shifted)
        subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings',*files],
                       cwd=p.parent,check=True)
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('inline_probe.py')),
                        str(mutant),str(file)],check=True,timeout=90)
        shifted,z,ls,ac,other,meta=json.loads((file.parent/'actual.json').read_text())
        assert z==result and ls==limits and set(ac)==set(active) and meta==ie
        delta=sum(x[0]!=y[0] for x,y in zip(observed,shifted))
        assert delta and other!=messages
        assert all((x is None and y is None) or x[1:]==y[1:]
                   for (_,x),(_,y) in zip(observed,shifted))
        print('Moved component, outcomes changed',delta,flush=True)
    assert result==policy and limits==old_limits()
    assert len(expected)==len(observed)
    stats=Counter()
    removed=set(original_sites)-set(active)
    assert len(removed)==4
    for i,(row,before,after) in enumerate(zip(samples,expected,observed)):
        k,num,role,payload,v=row
        f=b.all_types[k].fields_by_number[num]
        if f.full_name in removed:
            # The original single bytes lower bound is now the ordinary V minimum.
            assert v is not None
            minimum=f.GetOptions().Extensions[opt.O].value_min_octets
            assert before[0]==(len(bytes.fromhex(v))>=minimum)
            stats['coalesced']+=1
        else:
            assert before[0]==after[0],(i,k,num)
        assert before[1]==after[1],(i,k,num)
        stats[role]+=1
        if v is not None:
            stats['frames']+=1
            stats['encoded' if before[1][0] is not None else 'rejected']+=1
    stats.update(dict(policy=len(policy),positions=len(limits),bindings=len(active)))
    print('Declarative results',dict(stats),flush=True)
    (target/'review'/'results.json').write_text(json.dumps(stats,indent=2))

if __name__=='__main__':
    main()
