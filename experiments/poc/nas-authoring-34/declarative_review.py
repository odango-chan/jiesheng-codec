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

target=root/'trials'/'declarative'
doc=Path('examples/NAS-Protobuf/declarative-example.md').read_text()
declaration,replacements,contract=re.findall(r'^~~~protobuf\n(.*?)\n~~~',doc,re.M|re.S)

def size(m):
    lo,hi=re.search(r'min_octets: (\d+)',m[0]),re.search(r'max_octets: (\d+)',m[0])
    if lo and hi and lo[1]==hi[1]:
        return ' size: {single_value: '+lo[1]+'}'
    s=' '.join(k+': '+x[1] for k,x in [('min',lo),('max',hi)] if x)
    return ' size: {range: {'+s+'}}'

def author():
    for name in ('source','review','bindings'):
        (target/name).mkdir(parents=True,exist_ok=True)
    src=target/'source'
    for file in (root/'source').glob('*.proto'):
        text=file.read_text()
        if file.name=='nas_options.proto':
            text=re.sub(r'message SendCondition \{[^}]+\}\n\n','',text)
            text=re.sub(r'  repeated SendCondition SEND = \d+;\n','',text)
            text=re.sub(r'  uint32 send_\w+ = \d+;\n','',text)
            text=re.sub(r'  // NAS occurrence refinements.*','  reserved 42, 43, 46;',text)
            text=re.sub(r'  uint32 value_min_octets = (\d+);\n  uint32 value_max_octets = (\d+);',
                        r'  reserved \1, \2;\n  ElementSet size = 48;',text)
            text+='\n'+declaration+'\n'
        if file.name in ('nas_ies.proto','nas.proto'):
            text=re.sub(r', \(SEND\) = \{[^{}]+\}','',text)
            text=re.sub(r' send_\w+: \d+','',text)
            text=re.sub(r'(?: value_(?:min|max)_octets: \d+)+',size,text)
        if file.name=='nas_ies.proto':
            for block in replacements.split('\n\n'):
                name=block.split()[1]
                text,n=re.subn(r'(?ms)^message '+re.escape(name)+r' \{.*?^\}',lambda m:block,text)
                assert n==1
        assert 'SEND' not in text and 'SendCondition' not in text and 'send_' not in text
        (src/file.name).write_text(text)
    (src/'contract.proto').write_text(contract+'\n')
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

def main():
    author()
    samples,expected,original_sites=reference()
    bounds,policy=boundaries()
    with TemporaryDirectory() as temp:
        file=Path(temp)/'data.json'
        file.write_text(json.dumps([samples,bounds]))
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('subtype_probe.py')),
                        str(target),str(file)],check=True,timeout=90)
        observed,result,limits,active=json.loads((file.parent/'actual.json').read_text())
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
