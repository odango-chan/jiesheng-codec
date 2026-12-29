"""From repository root run /usr/bin/python3 experiments/poc/nas-defaults/packed.py trial.
R = pinned input, A = aggregate, P = packed. Each has an isolated interpreter.
The decoder for P below receives compiled descriptors only.
"""
import ast, csv, json, re, shutil, subprocess, sys
from pathlib import Path
from collections import Counter
import compare as base
from google.protobuf import descriptor_pb2 as dp

PACK='''
enum Packing { OFF = 0; LOW = 1; HIGH = 2; }
extend google.protobuf.MessageOptions {
  optional Packing PACK = 58006;
}
'''

class Resolve:
    field_aware=True
    def __init__(self):
        self.owner=None
        self.pos=0
        self.used=0
    def __call__(self,opts,c,f):
        from nascodec.v1 import nas_options_pb2 as n
        parent=f.containing_type
        options=parent.GetOptions()
        mode=c.Packing.Name(options.Extensions[c.PACK]) if options.HasExtension(c.PACK) else 'OFF'
        found=[(d.name,v) for d,v in opts.ListFields() if d.is_extension]
        assert len(found)<=1
        role,s=found[0] if found else ('',c.Slot())
        u={d.name:v for d,v in s.ListFields()}
        return self.resolve(f,c,role,u)

    def resolve(self,f,c,role,u):
        from nascodec.v1 import nas_options_pb2 as n
        parent=f.containing_type
        options=parent.GetOptions()
        mode=c.Packing.Name(options.Extensions[c.PACK]) if options.HasExtension(c.PACK) else 'OFF'
        if f.type==f.TYPE_BOOL and ('at' in u or mode!='OFF'):
            u.setdefault('bits',1)
        if 'at' in u and 'bits' in u:
            u.setdefault('msb',8)
        if mode=='OFF': return role,u
        if self.owner!=parent.full_name:
            self.owner=parent.full_name
            self.pos=self.used=0
            for reg in options.Extensions[n.nas_wire].fixed_bit_regions:
                start=(reg.bit_octet-1)*8+8-reg.bit_msb
                self.claim(start,reg.bit_width)
        assert not options.HasExtension(c.PREFIX)
        assert not (set(u)&set('form order tail length count delegate source selector width'.split()))
        assert f.label!=f.LABEL_REPEATED
        width=u['bits']
        if 'at' in u:
            at=u['at']
            msb=u.get('msb',8)
        else:
            assert 'msb' not in u and self.pos>=0
            at,offset=divmod(self.pos,8)
            at+=1
            msb=offset+width if mode=='LOW' else 8-offset
            u.update(at=at,msb=msb)
        assert at>0 and 1<=msb<=8
        start=(at-1)*8+8-msb
        self.claim(start,width)
        self.pos=start+width if mode=='HIGH' else (8*(at-1)+msb if width<=msb else -1)
        return role,u
    def claim(self,start,width):
        assert 0<=start and 1<=width<=256 and start+width<=65536*8
        mask=((1<<width)-1)<<start
        assert not mask&self.used
        self.used|=mask

def inspect(out,k,adapter=None):
    sys.path.insert(0,str(out))
    base.inspect(out,k!='R',adapter or (Resolve() if k=='P' else None))
    from nascodec.v1 import nas_options_pb2 as n
    result=json.loads((out/'result.json').read_text())
    norm={}
    # Keep the 13 unlocated slots unlocated. Only canonicalize bit 8 where an octet exists.
    for key,h in result[3].items():
        u=n.NasFieldMetadata.FromString(bytes.fromhex(h))
        if u.HasField('bit_octet') and u.HasField('bit_width') and not u.HasField('bit_msb'):
            u.bit_msb=8
        norm[key]=u.SerializeToString(deterministic=True).hex()
    (out/'norm.json').write_text(json.dumps(norm))
    if k=='R': return
    import nas_compact_pb2 as c
    import nas_rules_pb2 as rules
    from importlib import import_module
    bindings={(b.field.message,b.field.field):b for r in rules.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules for b in r.condition.bindings}
    schema=dp.FileDescriptorSet.FromString((out/'all.pb').read_bytes())
    enums={}
    for file in schema.file:
        for e in file.enum_type: enums[file.package+'.'+e.name]=e
        for m in file.message_type:
            for e in m.enum_type: enums[file.package+'.'+m.name+'.'+e.name]=e
    positions={}; fixed=[]; counts=Counter()
    for file in base.files:
        mod=import_module(file[:-6]+'_pb2')
        for desc in mod.DESCRIPTOR.message_types_by_name.values():
            ref=desc.full_name
            options=desc.GetOptions()
            for i,r in enumerate(options.Extensions[n.nas_wire].fixed_bit_regions):
                fixed.append([ref,i,r.bit_octet,r.bit_msb,r.bit_width,r.value])
            for f in desc.fields:
                key=ref+'.'+f.name
                u=n.NasFieldMetadata.FromString(bytes.fromhex(norm[key]))
                if not u.HasField('bit_width'): continue
                if options.HasExtension(n.nas_message) and f.number<=(5 if c.Prefix.Name(options.Extensions[c.PREFIX])=='PROTECTED' else 4): continue
                counts['fields']+=1
                if f.type==f.TYPE_BOOL:
                    assert u.bit_width==1
                    counts['bool']+=1
                if f.enum_type:
                    e=enums[f.enum_type.full_name]
                    m=max(v.number for v in e.value)
                    h=max([m]+[r.end for r in e.reserved_range])
                    assert all(v.number>=0 for v in e.value) and h < 1<<u.bit_width
                    counts['enum']+=1
                    counts['named-short']+=int(max(1,m.bit_length())<u.bit_width)
                    counts['reserved-short']+=int(max(1,h.bit_length())<u.bit_width)
                if not u.HasField('bit_octet'):
                    counts['floating']+=1
                    continue
                positions[key]=[u.bit_octet,u.bit_msb,u.bit_width,u.variable_position]
                counts['cross']+=int(u.bit_width>u.bit_msb)
                if u.variable_position: continue
                for g in desc.fields[:f.index]:
                    prev=positions.get(ref+'.'+g.name)
                    if not prev or prev[3]: continue
                    a=(u.bit_octet-1)*8+8-u.bit_msb
                    b=(prev[0]-1)*8+8-prev[1]
                    if max(a,b)>=min(a+u.bit_width,b+prev[2]): continue
                    def guard(field):
                        rule=bindings[ref,field.name]
                        operand=rule.expression.operand
                        assert rule.DESCRIPTOR.fields_by_name['presence_relation'].enum_type.values_by_number[rule.presence_relation].name.endswith('_BICONDITIONAL')
                        assert operand.DESCRIPTOR.fields_by_name['operator'].enum_type.values_by_number[operand.operator].name.split('_')[-1] in ('EQUALS','IN')
                        selector=desc.fields_by_name[operand.field.field]
                        vals={selector.enum_type.values_by_name[x].number for x in operand.enum_values}
                        assert vals
                        return selector.name,vals
                    left,x=guard(f)
                    right,y=guard(g)
                    assert left==right and x.isdisjoint(y)
                    width=positions[ref+'.'+left][2]
                    assert max(x|y)<1<<width
                    for v in range(1<<width):
                        assert not(v in x and v in y)
                        counts['codes']+=1
                    counts['aliases']+=1
    print('INVENTORY',k,dict(counts),len(fixed),len(positions),flush=True)
    assert len(fixed)==250 and len(positions)==841 and counts['aliases']==39 and counts['fields']==854
    (out/'bits.json').write_text(json.dumps([positions,fixed]))

def main(path):
    path.mkdir()
    original=base.fields
    inputs=[]
    for k in 'RAP':
        tree=path/k
        shutil.copytree('examples/NAS',tree)
        root=tree/'schema'
        out=tree/'gen'
        out.mkdir()
        if k=='P':
            with (base.HERE/'packed.csv').open() as stream:
                base.fields=list(csv.DictReader(stream))
            base.lookup={(r['owner'],r['field']):r for r in base.fields}
        if k!='R':
            base.prepare(root)
            markers={r['owner']:r['pack'] for r in base.fields if r.get('pack')}
            if k=='P':
                with (root/'nas_compact.proto').open('a') as stream: stream.write(PACK)
                for name in base.files:
                    p=root/name
                    p.write_text(re.sub(r'^message (\w+) \{',lambda m:m[0]+('\n  option (NAS.PACK) = '+markers[m[1]]+';' if m[1] in markers else ''),p.read_text(),flags=re.M))
            lens=[len(r['decl']) for r in base.fields]
            print('COST',k,len(markers),sum(lens),sum(len('option (NAS.PACK) = '+v+';') for v in markers.values()),sum(p.stat().st_size for p in root.glob('*.proto')))
        names=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
        subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
            '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*names],cwd=root,check=True)
        subprocess.run([sys.executable,__file__,str(out),k],check=True)
        raw=json.loads((out/'result.json').read_text())
        if k=='R': baseline=raw[3]
        changed=[key for key,x in raw[3].items() if baseline[key]!=x]
        print('RAW',k,len(changed))
        assert len(changed)==(28 if k=='P' else 0)
        raw[3]=json.loads((out/'norm.json').read_text())
        stub={}
        for n in base.files:
            for node in ast.parse((out/(n[:-6]+'_pb2.pyi')).read_text()).body:
                if isinstance(node,ast.ClassDef): stub[n,node.name]=ast.dump(node)
        raw.append(stub)
        print('STUB',k,len(stub),(out/'all.pb').stat().st_size)
        inputs.append(raw)
        for label,a,b in zip(['classes','api','shapes','effective','sites','stubs'],inputs[0],raw):
            if a!=b and isinstance(a,dict): print('DIFF',label,[key for key in a if a[key]!=b.get(key)][:10])
            assert a==b,(label,k)
    base.boundaries(inputs[0][4],inputs[2][4])
    assert (path/'A/gen/bits.json').read_bytes()==(path/'P/gen/bits.json').read_bytes()
    print('PASS packed declarations')
if __name__=='__main__':
    if len(sys.argv)>2: inspect(Path(sys.argv[1]),sys.argv[2])
    else: main(Path(sys.argv[1]).resolve())
