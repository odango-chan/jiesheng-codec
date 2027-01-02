"""Only tests use the previous authored conditions as an oracle."""
import json
import re
import shutil
import subprocess
import sys
from collections import Counter
from pathlib import Path
from tempfile import TemporaryDirectory
from direct_review import author,compare_shapes,root,b,opt,reference,boundaries

doc=Path('examples/NAS-Protobuf/nas-receive-example.md').read_text()
blocks=re.findall(r'^~~~protobuf\n(.*?)\n~~~',doc,re.M|re.S)
fixtures=re.findall(r'^~~~text\n(.*?)\n~~~',doc,re.M|re.S)
target=root/'trials'/'nas-receive'

def main():
    author(target,*blocks,doc)
    compare_shapes(target)
    for p in (target/'source').glob('*.proto'):
        assert not re.search(r'\b(?:RETAIN_PARENT|Exception|exception|SEND|subtype|list_member)\b',p.read_text())
    samples,expected,_=reference()
    bounds,policy=boundaries()
    examples=json.loads((root/'trials'/'without-send'/'review'/'examples.json').read_text())
    with TemporaryDirectory() as temp:
        file=Path(temp)/'inputs.json'
        file.write_text(json.dumps([samples,bounds,[e['input'] for e in examples],fixtures]))
        def probe(folder):
            subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('nas_receive_probe.py')),
                            str(folder),str(file)],check=True,timeout=90)
            return json.loads((file.parent/'obs.json').read_text())
        observed,result,meta,report=probe(target)
        assert len(meta)==178 and len(observed)==len(expected) and result==policy
        for name,pairs in meta.items():
            m=b.all_types[name].GetOptions().Extensions[opt.IE]
            assert pairs==[[m.value_min_octets,m.value_max_octets]]
        stats=Counter()
        prior=json.loads((root/'trials'/'direct'/'review'/'comparison.json').read_text())
        for row,before,after in zip(samples,expected,observed):
            m,num,role,_,raw=row
            f=b.all_types[m].fields_by_number[num]
            if f.full_name in prior['per_site']:
                assert before[0]==after[0]
            elif before[0]!=after[0]:
                assert raw is not None
                optn=f.GetOptions().Extensions[opt.O]
                assert before[0]==(len(bytes.fromhex(raw))>=optn.value_min_octets)
                stats['merged_predicate_delta']+=1
            assert before[1]==after[1]
            stats[role]+=1
            if raw is not None:
                stats['encoded' if after[1][0] is not None else 'rejected']+=1
        assert report['issues']==prior['recovered']
        assert [x[1] for x in report['plain']]==[e['output'] for e in examples]
        assert sum(bool(x[0]) for x in report['plain'])==2 and report['cuts']==67
        assert len(report['focal'])==15 and len({r[0] for r in report['focal']})==5
        assert Counter(r[-1] for r in report['focal'])==dict(matches=6,**{'usage-mismatch':4},
                                                              absent=4,**{'check-usage':1})
        assert Counter(v[0] for v in report['tails'].values())=={'absent':1,'prefix':2}
        assert Counter(v[0] for rows in report['lists'].values() for v in rows)=={'complete':10,'prefix':20}
        # Remove only the two independently declared list retention facts.
        variant=Path(temp)/'variant'
        shutil.copytree(target,variant)
        src=variant/'source'
        p=src/'nas.proto'
        body,n=re.subn(r' receive_keep_items: \d+(?= size:)', '',p.read_text())
        assert n==2
        p.write_text(body)
        subprocess.run(['protoc','-I.',sys.argv[2],'--python_out=../bindings',
                        *sorted(x.name for x in src.glob('*.proto'))],cwd=src,check=True)
        alt,other,ie,delta=probe(variant)
        assert alt==observed and other==result and ie==meta
        assert all(v[0]=='complete' for rows in delta['lists'].values() for v in rows)
        assert all(v[0]=='absent' for v in delta['tails'].values())
        report.update(stats=stats,without_caps=delta['tails'])
        (target/'review'/'reception.json').write_text(json.dumps(report,indent=2))
        print('NAS evidence',dict(stats),len(result),len(report['focal']),report['plain'],flush=True)

if __name__=='__main__':
    main()
