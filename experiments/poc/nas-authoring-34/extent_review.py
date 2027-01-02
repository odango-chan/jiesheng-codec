"""Audit driver. Literal PB edits come from the review, expected data from prior control C."""
import json
import re
import subprocess
import sys
from pathlib import Path
from direct_review import root,compare_shapes

doc=Path('examples/NAS-Protobuf/extent-review.md').read_text()
first,second,flat,collection,third=re.findall(r'^~~~protobuf\n(.*?)\n~~~',doc,re.M|re.S)


def build(control,target,variant,apply_fields):
    src=target/'source'
    src.mkdir(parents=True)
    (target/'review').mkdir()
    (target/'bindings').mkdir()
    for p in (control/'source').glob('*.proto'):
        text=p.read_text()
        if p.name=='nas.proto':
            text=apply_fields(text,first)
            if variant in ('E','F'):
                text=apply_fields(text,second)
            if variant=='F':
                text=apply_fields(text,third)
            if variant=='mutation':
                text,n=re.subn(r'(format: TLV sequence_of: .*?max: )8\b',r'\g<1>7',text,count=1)
                assert n==1
        if p.name=='nas_ies.proto' and variant in ('E','F'):
            for block in ([flat,collection] if variant=='F' else [flat]):
                key=block.split()[1]
                text,n=re.subn(r'(?ms)^message '+re.escape(key)+r' \{.*?^\}',lambda _:block,text)
                assert n==1
        (src/p.name).write_text(text)
    files=sorted(src.glob('*.proto'))
    assert len(files)==5
    subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings','--pyi_out=../bindings',
                    '--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    *[x.name for x in files]],cwd=src,check=True)
    if variant!='mutation':
        compare_shapes(target)
    return [sum(p.stat().st_size for p in files),(target/'bindings'/'nas.pb').stat().st_size]


def review(data,control,apply_fields):
    out=root/'trials'/'extent'
    out.mkdir()
    def run(src,folder,kind):
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('extent_probe.py')),
                        str(src),str(data),str(folder),kind],check=True,timeout=110)
        return json.loads((folder/'extent.json').read_text())
    baseline=run(control,out,'control')
    observations=json.loads((control/'observations.json').read_text())
    assert len(baseline['lists'])==6
    assert len(baseline['simple'])==8
    assert sum(v==[1,4] for v in baseline['simple'].values())==3
    summary={}
    for name,x in baseline['lists'].items():
        k=x['k']
        assert k in (8,16) and x['widths']==[2,3,5,6,9]
        assert set(range(2,9*k+1))-set(x['totals'])=={9*k-5,9*k-2,9*k-1}
        summary[name]=[k,x['limit'],len(x['totals']),len(x['samples']),x['stats']]
    print('Envelope controls',summary,flush=True)
    costs={}
    for kind in ['D','E','F','mutation']:
        folder=out/kind
        costs[kind]=build(control,folder,kind,apply_fields)
        print('Compiling extent trial',kind,costs[kind],flush=True)
        actual=run(folder,folder,kind)
        obs=json.loads((folder/'observations.json').read_text())
        if kind=='mutation':
            changed=[name for name,x in actual['lists'].items() if x!=baseline['lists'][name]]
            name,=changed
            x=actual['lists'][name]
            assert x['k']==7 and max(x['totals'])==63 and x['limit']==7
            assert obs['witnesses'][name]==[None,['prefix',7,16]]
            assert obs['rows'][name]['new']==[2,63]
            print('Single edit',name,x['k'],max(x['totals']),flush=True)
            continue
        assert actual['lists']==baseline['lists'] and actual['simple']==baseline['simple']
        if obs['rows']!=observations['rows']:
            print('Changed intervals',[(k,v,observations['rows'][k]) for k,v in obs['rows'].items()
                                       if observations['rows'][k]!=v],flush=True)
        assert obs==observations,[key for key in obs if obs[key]!=observations[key]]
        if kind=='F':
            entry,=actual['embedded'].values()
            assert entry[:3]==[[1,16],2,144] and len(entry[3])==12
            assert sum(x[3]=='invalid' for x in entry[3])==2
    stats=dict(costs=costs,sites=summary,frames=sum(x is not None for x in observations['frames']),
               extra=sum(x[3] for x in summary.values()),simple=baseline['simple'])
    print('Extent comparison',stats,flush=True)
    (out/'summary.json').write_text(json.dumps(stats,indent=2))
