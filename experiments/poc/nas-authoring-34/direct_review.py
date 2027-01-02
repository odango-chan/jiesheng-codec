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

target=root/'trials'/'direct'
doc=Path('examples/NAS-Protobuf/direct-example.md').read_text()
declaration,replacements,positions=re.findall(r'^~~~protobuf\n(.*?)\n~~~',doc,re.M|re.S)

def author(target=target,declaration=declaration,replacements=replacements,positions=positions,doc=doc):
    for name in ('source','review','bindings'):
        (target/name).mkdir(parents=True,exist_ok=True)
    src=target/'source'
    for file in (root/'trials'/'inline'/'source').glob('*.proto'):
        text=file.read_text()
        if file.name=='nas_options.proto':
            text=text.split('enum Presence {')[0]
            text=text.replace('  ComponentConstraint subtype = 49;\n','')
            text=text.replace('import "nas_types.proto";\n','')
        if file.name=='nas_ies.proto':
            text=text.replace('import "nas_options.proto";',
                              'import "google/protobuf/descriptor.proto";\nimport "nas_options.proto";')
            text+='\n'+declaration+'\n'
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
                    changed,n=re.subn(r'(?m)^'+re.escape(head)+r' \[.*$',lambda m:field,changed)
                    assert n==1 and '(CONSTRAINT)' in field and '"' not in field
                text=text.replace(old,changed)
        assert not re.search(r'(?m)^\s*(?:service|rpc)\s|\b(?:subtype|Originating|SEND|SendCondition|list_member|send_\w+)\b',text)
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

def compare_shapes(target=target):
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
    assert set(new)-set(old)=={'Constraint'}
    del new['Constraint']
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
        def probe(folder,fail=None):
            r=subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('direct_probe.py')),
                              str(folder),str(file)],check=not fail,timeout=90,capture_output=bool(fail),text=True)
            if fail:
                assert r.returncode and fail in r.stderr,r.stderr
                return
            return json.loads((file.parent/'actual.json').read_text())
        base=probe(target)
        observed,result,limits,active,messages,ie,recovery,denied=base
        assert not denied and sum(recovery.values())==735
        assert [x[1] for x in messages]==[e['output'] for e in examples]
        assert Counter(x[0] for x in messages)=={'parent':2,'valid':3}
        assert len(ie)==178
        for k,pairs in ie.items():
            m=b.all_types[k].GetOptions().Extensions[opt.IE]
            assert pairs==[[m.value_min_octets,m.value_max_octets]]
        import shutil
        folder=Path(temp)/'variant'
        shutil.copytree(target,folder)
        fields=folder/'source'/'nas.proto'
        model=fields.parent/'nas_ies.proto'
        source=fields.read_text()
        definitions=model.read_text()
        files=sorted(x.name for x in fields.parent.glob('*.proto'))
        def compile_copy(data=source,types=definitions,bad=None):
            fields.write_text(data)
            model.write_text(types)
            r=subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings',*files],
                             cwd=fields.parent,check=bad is None,capture_output=bad is not None,text=True)
            if bad:
                assert r.returncode and bad in r.stderr,r.stderr
        # Eliminate the exception alone. No changes to admissible values.
        strict,n=re.subn(r' exception: RETAIN_PARENT','',source)
        assert n==len(active)==17
        compile_copy(strict)
        alt,meas,lim,acts,plain,types,kept,rejected=probe(folder)
        assert not kept and rejected==recovery and lim==limits and acts==active and types==ie
        assert len(alt)==len(observed)
        assert all(a[0]==b[0] and (a[1] is None or
                   (a[1][0]==b[1][0] and a[1][2]==b[1][2])) for a,b in zip(alt,observed))
        assert all(a[0]==b[0] and a[3]==b[3] for a,b in zip(result,meas))
        assert plain==[['rejected',None] if a=='parent' else [a,b] for a,b in messages]
        reports=dict(recovered=recovery,strict=rejected,plain=messages,strict_plain=plain,
                     boundary_changes=sum(a!=b for a,b in zip(meas,result)))
        # Move each occurrence separately to strict mode, without changing membership.
        by_site={}
        owner=None
        for line in source.splitlines():
            if line.startswith('message '):
                owner=line.split()[1]
            if ' exception: RETAIN_PARENT' not in line:
                continue
            f=b.all_types[owner].fields_by_name[line.split()[1]]
            once=source
            start=once.index('message '+owner+' {')
            once=once[:start]+once[start:].replace(line,line.replace(' exception: RETAIN_PARENT',''),1)
            compile_copy(once)
            data,measure,ls,sites,msgs,metadata,other,failed=probe(folder)
            assert ls==limits and sites==active and metadata==ie
            assert Counter(other)+Counter(failed)==Counter(recovery)
            assert set(failed)<={f.full_name}
            assert all(x[0]==y[0] and (x[1] is None or
                       (x[1][0]==y[1][0] and x[1][2]==y[1][2])) for x,y in zip(data,observed))
            affected=[(owner,num) for (owner,num,_,_),x,y in zip(bounds,result,measure) if x!=y]
            assert all(b.all_types[k].fields_by_number[num].full_name==f.full_name for k,num in affected)
            assert [x[1] for x in msgs]==[x[1] for x in messages]
            by_site[f.full_name]=[sum(failed.values()),len(affected),sum(x!=y for x,y in zip(msgs,messages))]
        assert sorted(by_site)==active
        assert [sum(col) for col in zip(*by_site.values())]==[735,21,2]
        reports['per_site']=by_site
        print('Individual exception controls',len(by_site),sum(any(v) for v in by_site.values()),flush=True)
        # Mutate contents, not any exception or the interpreter.
        changed,n=re.subn(r'value: \{single_value: (\d+)\}',
                          lambda x:'value: {single_value: '+str(int(x[1])^1)+'}',definitions)
        assert n>0
        compile_copy(types=changed)
        mutated=probe(folder)
        reports['modified_checks']=sum(x[0]!=y[0] for x,y in zip(observed,mutated[0]))
        assert reports['modified_checks'] and mutated[4]!=messages
        assert all(a is None or a[1:]==b[1:] for (_,a),(_,b) in zip(observed,mutated[0]))
        # A PB compiler checks actual IE members. A synchronized rename keeps PB field numbers.
        token=re.search(r'absent: \{\w+: \{(\w+):',source)[1]
        renamed,n=re.subn(r'(?m)^(  \w+ )'+re.escape(token)+r' =',r'\1renamed_member =',definitions)
        assert n
        compile_copy(types=renamed,bad=token)
        compile_copy(source.replace(token+':','renamed_member:'),
                     renamed.replace(token+':','renamed_member:'))
        assert probe(folder)==base
        # Alias spelling cannot select semantics. Only descriptor identity can.
        alias=re.search(r'absent: \{(\w+):',source)[1]
        ren,n=re.subn(r'(?m)^(      \w+ )'+alias+r' =',r'\1other_alias =',definitions)
        assert n==1
        compile_copy(source.replace('{'+alias+':','{other_alias:'),ren.replace('{'+alias+':','{other_alias:'))
        assert probe(folder)==base
        # A different but well-formed concrete type is still invalid at this use.
        wrong=re.search(r'present: (\{\w+: \{\w+: \d+ \w+: \{\}\}\})',source)[1]
        misplaced,n=re.subn(r'absent: \{\w+: \{\w+: \{\} \w+: \{\}\}\}', 'present: '+wrong,source,count=1)
        assert n==1
        compile_copy(misplaced)
        probe(folder,fail='in template')
        # Test ambiguous inference using the first list-bearing use in the proposal.
        target_type=re.search(r'(?m)^  (\w+) \w+ = .*sequence_of:',source)[1]
        with_extra,n=re.subn(r'(?m)^message '+re.escape(target_type)+r' \{',
                             lambda x:x[0]+'\n  repeated bytes more = 999;',definitions)
        assert n==1
        compile_copy(types=with_extra)
        probe(folder,fail='in validate')
        print('Controls',reports,flush=True)
        (target/'review'/'comparison.json').write_text(json.dumps(reports,indent=2))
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
    print('Direct results',dict(stats),flush=True)
    (target/'review'/'results.json').write_text(json.dumps(stats,indent=2))

if __name__=='__main__':
    main()
