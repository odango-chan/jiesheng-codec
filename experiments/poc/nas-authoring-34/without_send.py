"""Build a throwaway five-file proposal. Only the control process imports old SEND."""
from itertools import product
import json
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
from google.protobuf.descriptor_pb2 import FileDescriptorSet
import protobuf_author as b
from protobuf_author import root, opt, kind
from instance_trials import compile_source
from reverse_cases import original, values, from_headers

dst=root/'trials'/'without-send'
removed=('send_min_octets','send_max_octets','send_max_items','receive_prefix_octets',
         'receive_keep_items','list_member')

def build():
    for name in ('source','bindings','review'):
        (dst/name).mkdir(parents=True,exist_ok=True)
    costs={}
    for src in sorted((root/'source').glob('*.proto')):
        body=src.read_text()
        if src.name=='nas.proto':
            body,n=re.subn(r', \(SEND\) = \{[^{}]+\}','',body)
            assert n==20
            body,n=re.subn(r' (?:'+'|'.join(removed)+r'): (?:"[^"]+"|\d+)','',body)
            assert n==7
        if src.name=='nas_options.proto':
            body,n=re.subn(r'message SendCondition \{[^}]+\}\n\n','',body)
            assert n==1
            body,n=re.subn(r'  repeated SendCondition SEND = 53220;\n','',body)
            assert n==1
            body,n=re.subn(r'  // NAS occurrence refinements[^\n]*\n(?:  [^\n]+\n){6}',
                           '  reserved 42 to 47;\n',body)
            assert n==1
        assert 'SEND' not in body and 'SendCondition' not in body
        p=dst/'source'/src.name
        p.write_text(body)
        costs[src.name]=src.stat().st_size-p.stat().st_size
    compile_source(dst,sys.argv[2])
    before,after=[FileDescriptorSet.FromString((where/'bindings'/'nas.pb').read_bytes())
                  for where in (root,dst)]
    # Compare without reconstituting any removed information.
    def business(ds):
        return {f.name:f for f in ds.file if f.name!='nas_options.proto'}
    for m in business(before)['nas.proto'].message_type:
        for f in m.field:
            f.options.ClearExtension(opt.SEND)
            for role in (opt.M,opt.O,opt.C):
                if f.options.HasExtension(role):
                    for p in removed:
                        f.options.Extensions[role].ClearField(p)
    assert business(before)==business(after)
    changed=[p.name for p in (dst/'bindings').glob('*.pyi')
             if p.read_bytes()!=(root/'bindings'/p.name).read_bytes()]
    assert changed==['nas_options_pb2.pyi']
    print('Without SEND source savings',costs,'remaining',sum(p.stat().st_size
          for p in (dst/'source').glob('*.proto')),'FDS',len(after.SerializeToString()),flush=True)
    return costs

def reference():
    samples=[]
    expect=[]
    occupied={}
    for k in sorted(b.roots):
        for f in b.all_types[k].fields:
            rules=f.GetOptions().Extensions[opt.SEND]
            if not rules:
                continue
            occupied[f.full_name]=len(rules)
            for group,gen in [('value',values),('wire',lambda f: from_headers(f,{}))]:
                for x,v in gen(f):
                    samples.append([k,f.number,group,x.SerializeToString().hex(),
                                    v.hex() if v is not None else None])
                    ok=any(original(x,s) for s in rules)
                    wire=None
                    if v is not None:
                        o=f.GetOptions()
                        a=o.Extensions[opt.O if o.HasExtension(opt.O) else opt.M]
                        ie=f.message_type.GetOptions().Extensions[opt.IE]
                        tag=bytes([a.iei]) if a.HasField('iei') else b''
                        n=2 if a.format in (opt.LV_E,opt.TLV_E) else 1
                        lo=max(a.value_min_octets,ie.value_min_octets)
                        hi=min(a.value_max_octets if a.HasField('value_max_octets') else 65535,
                               ie.value_max_octets)
                        raw=tag+len(v).to_bytes(n,'big')+v
                        wire=[raw.hex() if ok and lo<=len(v)<=hi else None,v.hex(),len(raw)]
                    expect.append([ok,wire])
    assert len(occupied)==19 and sum(occupied.values())==20
    return samples,expect,occupied

def boundaries():
    tests=[]
    expected=[]
    for k,m in b.all_types.items():
        if k not in b.roots:
            continue
        for f in m.fields:
            o=f.GetOptions()
            if not o.HasExtension(opt.O):
                continue
            a=o.Extensions[opt.O]
            if not a.HasField('send_min_octets'):
                continue
            multi=a.HasField('list_member')
            if multi:
                assert a.list_member=='ciphering_data_sets'
            for size,n in (product((29,30,31,32,2671,2672,2673,65535),(0,1,15,16,17))
                           if multi else product(range(2,7),[0])):
                tests.append([k,f.number,size,n])
                good=size>=a.send_min_octets
                if multi:
                    good=good and size<=a.send_max_octets and n<=a.send_max_items
                expected.append([good,min(size,a.receive_prefix_octets) if multi else size,
                                 min(n,a.receive_keep_items) if multi else n,size])
    assert len(expected)==45
    return tests,expected

def main():
    costs=build()
    samples,expected,sites=reference()
    tests,policy=boundaries()
    with TemporaryDirectory() as temp:
        probe=Path(temp)/'samples.json'
        probe.write_text(json.dumps([samples,tests]))
        # Send only values and bytes. The expected outcomes and legacy FDS stay here.
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('without_send_probe.py')),
                        str(dst),str(probe)],check=True,timeout=90)
        observed,positions,results=json.loads((Path(temp)/'observations.json').read_text())
    assert set(positions)==set(sites) and len(positions)==19
    assert results==policy
    assert len(observed)==len(expected)
    for i,(a,z) in enumerate(zip(observed,expected)):
        assert a==z,(i,samples[i][:3],str(a)[:90],str(z)[:90])
    stats=dict(states=sum(row[2]=='value' for row in samples),
               envelopes=sum(w is not None for _,w in observed),
               published=sum(w is not None and w[0] is not None for _,w in observed),
               policy=len(policy),uses=sites,source_savings=costs)
    assert (stats['states'],stats['envelopes'],stats['published'])==(1936,2526,290)
    (dst/'review'/'comparison.json').write_text(json.dumps(stats,indent=2))
    print('Without SEND matched',stats,flush=True)

if __name__=='__main__':
    main()
