"""Compile independent PB copies. Only this harness sees baseline data and expectations."""
import json
import re
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from direct_review import compare_shapes,root,b,opt,reference,boundaries,old_limits

docs=Path('examples/NAS-Protobuf')
trial=root/'trials'/'bounds'
previous=root/'trials'/'nas-receive'
patch,common,extra,extended=re.findall(r'^~~~protobuf\n(.*?)\n~~~',(docs/'bounds-example.md').read_text(),re.M|re.S)


def apply_fields(text,positions):
    for block in positions.split('\n\n'):
        name=block.split()[1]
        old,=re.findall(r'(?ms)^message '+re.escape(name)+r' \{.*?^\}',text)
        changed=old
        for line in block.splitlines()[1:-1]:
            assert '"' not in line
            head=line.split(' [')[0]
            changed,n=re.subn(r'(?m)^'+re.escape(head)+r' \[.*$',lambda m:line,changed)
            assert n==1,(name,line)
        text=text.replace(old,changed)
    return text


def compile_copy(folder,variant):
    src=folder/'source'
    src.mkdir(parents=True)
    (folder/'bindings').mkdir()
    (folder/'review').mkdir()
    sequence='message SequenceOf { ElementSet size = 1; }'
    for file in (previous/'source').glob('*.proto'):
        text=file.read_text()
        if file.name=='nas_options.proto':
            text,n=re.subn(r'(?m)^  uint32 receive_(?:keep_items|prefix_octets) = (?:44|47);\n','',text)
            assert n==2
            text=text.replace('message Occurrence {',sequence+'\nmessage Occurrence {\n'
                              '  reserved 44, 47;\n  SequenceOf sequence_of = 50;')
        if file.name=='nas_ies.proto':
            text=text.replace('  '+sequence+'\n','')
            if variant=='B':
                text,n=re.subn(r'(?ms)^message '+common.split()[1]+r' \{.*?^\}',lambda _:common,text)
                assert n==1
        if file.name=='nas.proto':
            text=apply_fields(text,patch)
            if variant=='B':
                text=apply_fields(text,extra)
            if variant=='C':
                text=apply_fields(text,extended)
            if variant=='mutation':
                text,n=re.subn(r'(format: TLV size: .*? sequence_of: .*?max: )8\b',r'\g<1>7',text,count=1)
                assert n==1
        assert not re.search(r'\b(?:receive_\w+|SEND|RETAIN_PARENT|list_member|subtype|Originating|rpc|service)\b',
                             re.sub(r'//.*|".*?"','',text))
        (src/file.name).write_text(text)
    files=sorted(src.glob('*.proto'))
    assert len(files)==5
    subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings','--pyi_out=../bindings',
                    '--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    *[x.name for x in files]],cwd=src,check=True)
    if variant!='mutation':
        compare_shapes(folder)
    return [sum(x.stat().st_size for x in files),(folder/'bindings'/'nas.pb').stat().st_size]


def main():
    samples,expected,_=reference()
    bounds,policy=boundaries()
    examples=json.loads((root/'trials'/'without-send'/'review'/'examples.json').read_text())
    fixtures=re.findall(r'^~~~text\n(.*?)\n~~~',(docs/'nas-receive-example.md').read_text(),re.M|re.S)
    old=old_limits()
    ledger=[]
    original={}
    sites=set()
    for m in b.roots:
        for f in b.all_types[m].fields:
            if f.full_name not in old:
                continue
            (lo,hi),=old[f.full_name]
            ledger.append([m,f.number,lo,hi])
            sites.add((m+'.'+f.name,'' if lo==0 else str(lo),'' if hi==2**64-1 else str(hi)))
            if f.message_type and f.message_type.GetOptions().HasExtension(opt.IE):
                a=f.message_type.GetOptions().Extensions[opt.IE]
                original[f.message_type.name]=[[a.value_min_octets,a.value_max_octets]]
    table=re.findall(r'^\|[0-9]{2}\|[^|]+\|([^|]+)\|[^|]+\|(\d*)\|(\d*)\|',
                     (docs/'bounds-review.md').read_text(),re.M)
    assert len(sites)==len(table)==49 and sites==set(table),sites.symmetric_difference(table)
    prefix,=re.findall(r'^~~~text\n(.*?)\n~~~',(docs/'bounds-example.md').read_text(),re.M|re.S)
    segments,=re.findall(r'^~~~hex\n(.*?)\n~~~',(docs/'bounds-example.md').read_text(),re.M|re.S)
    prior=json.loads((previous/'review'/'reception.json').read_text())
    with TemporaryDirectory() as tmp:
        data=Path(tmp)/'input.json'
        data.write_text(json.dumps([samples,bounds,[e['input'] for e in examples],fixtures,ledger,original,prefix,segments.splitlines()]))
        def run(variant):
            folder=trial/variant if variant!='mutation' else Path(tmp)/variant
            cost=compile_copy(folder,variant)
            subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('bounds_probe.py')),
                            str(folder),str(data)],check=True,timeout=90)
            x=json.loads((folder/'observations.json').read_text())
            assert len(x['frames'])==len(expected)
            delta=[i for i,(r,s) in enumerate(zip(x['frames'],expected)) if r!=s[1]]
            rows=x['rows']
            assert len(rows)==49
            changes={k:v for k,v in rows.items() if v['added'] or v['removed']}
            print('Bounds',variant,cost,len(delta),delta[:8],changes,flush=True)
            assert x['measures']==policy and len(policy)==45
            assert x['plain']==prior['plain'] and x['cuts']==prior['cuts']==67
            assert x['focal']==prior['focal']
            x['delta']=delta
            x['cost']=cost
            return x
        a=run('A')
        assert not a['delta'] and a['lists']==prior['lists']
        assert sum(v['local'] is not None for v in a['rows'].values())==47
        assert all(v['new']==v['old'] for v in a['rows'].values())
        assert len(a['controls'])==3
        tails={name:rows[3][1] for name,rows in a['controls'].items()}
        assert tails==prior['tails']
        assert {name:rows[3][3] for name,rows in a['controls'].items()}==prior['without_caps']
        assert sum(rows[3][1]!=rows[3][2] for rows in a['controls'].values())==1
        alt=run('B')
        assert sum(v['added'] for v in alt['rows'].values())==228
        assert sum(v['removed'] for v in alt['rows'].values())==1
        assert alt['controls']==a['controls']
        assert sum(v['local'] is not None for v in alt['rows'].values())==20
        assert len(alt['delta'])==1 and expected[alt['delta'][0]][1][0] is not None
        assert alt['frames'][alt['delta'][0]][0] is None
        expanded=run('C')
        assert expanded['rows']==a['rows'] and not expanded['delta']
        more={k:v for k,v in expanded['controls'].items() if k not in a['controls']}
        assert len(more)==3 and all(v[3][1]==['prefix',16,33] for v in more.values())
        groups=expanded['segments']
        assert len(groups)==3 and sum(v[0][3] for v in groups.values())==2
        for v in groups.values():
            assert v[4][3] and not v[6][3] and v[5][1][:2]==['prefix',8] and v[5][2][0]=='invalid'
        mutation=run('mutation')
        changed=[k for k,v in mutation['controls'].items() if a['controls'][k]!=v]
        assert len(changed)==1
        k,=changed
        assert a['witnesses'][k][0] and a['witnesses'][k][1]==['complete',8,16]
        assert mutation['witnesses'][k]==[None,['prefix',7,16]]
        assert [n for n,v in a['witnesses'].items() if v!=mutation['witnesses'][n]]==changed
        special,=[n for n,v in a['witnesses'].items() if v!=alt['witnesses'][n]]
        assert a['witnesses'][special]==[True,1501,1503]
        assert alt['witnesses'][special]==[False,1501,1503]
        for x in [a,alt]:
            assert all(u is None or u[1:]==v[1][1:] for u,v in zip(x['frames'],expected))
        stats=dict(length_checks_per_variant=49*65537,measurements=len(policy),
                   frames=sum(t is not None for t in a['frames']),
                   encoded=sum(t is not None and t[0] is not None for t in a['frames']),
                   extra_controls=sum(map(len,more.values()))+sum(map(len,groups.values())),
                   controls=sum(map(len,a['controls'].values())),mutation=changed,
                   mutation_delta=mutation['delta'],sizes=[a['cost'],alt['cost'],expanded['cost']],B_delta=alt['delta'])
        (trial/'review.json').write_text(json.dumps(stats,indent=2))
        print('Bounds review',stats,flush=True)
        from extent_review import review
        review(data,trial/'C',apply_fields)


if __name__=='__main__':
    main()
